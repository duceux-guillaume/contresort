extends TestCase
## Des robots jouent des matchs entiers.

var seen := {}   ## événements, bonus et arènes rencontrés

const DIR := "user://tests_logs"


func _play(seed_value: int, count: int, log_dir := "") -> MatchSim:
	var sim := MatchSim.new(seed_value, count, 3, null, {"coffres": true, "arenes": true})
	var bots: Array[Bot] = []
	for i in count:
		bots.append(Bot.new(i, seed_value, Bot.LEVELS.keys()[(i + seed_value) % 3]))
	var log_file: CombatLog = null
	if log_dir != "":
		log_file = CombatLog.new(sim, range(count).map(func(_i: int) -> Dictionary: return {"skin": "apprenti", "appareil": "robot"}), log_dir)
	var masks := PackedInt32Array()
	masks.resize(count)
	while sim.phase != MatchSim.Phase.OVER and sim.tick < 200000:
		for i in count:
			masks[i] = bots[i].decide(sim)
		sim.step(masks)
		for e in sim.events:
			seen[e.e] = seen.get(e.e, 0) + 1
			if e.e == "coffre_ouvert":
				seen[e.bonus] = true
			if e.e == "manche" and e.arene != "":
				seen[e.arene] = true
		if log_file:
			log_file.record(sim, masks)
			if sim.tick == 300:
				log_file.mark_bug(sim)
		for w in sim.wizards:
			if sim.arena.rect_hits(w.x, w.y, w.width, w.height):
				check(false, "graine %d tick %d : J%d dans un mur" % [seed_value, sim.tick, w.index + 1])
				return sim
			if not (is_finite(w.vx) and is_finite(w.vy)):
				check(false, "vitesse invalide")
				return sim
		if sim.spells.size() > 40:
			check(false, "trop de sorts")
			return sim
	if log_file:
		log_file.close(sim)
		set_meta("log", log_file.path)
	return sim


func test_full_matches() -> void:
	var draws := 0
	var rounds := 0
	var ticks := 0
	for s in 24:
		var sim := _play(s, 2 + s % 3)
		equal(sim.phase, MatchSim.Phase.OVER, "graine %d : match terminé" % s)
		rounds += sim.round_no
		ticks += sim.tick
		var total := 0
		for v in sim.scores:
			total += v
		draws += sim.round_no - total
	print("        %d manches, %.1f s en moyenne, %d égalités" % [rounds, ticks / 60.0 / rounds, draws])
	print("        événements : ", seen)
	for id: String in Mods.ALL:
		check(seen.has(id), "les robots ont rencontré " + id)
	for kind: String in ["rebord", "plongeon", "dash"]:
		check(seen.has(kind), "les robots ont utilisé : " + kind)
	check(draws < rounds * 0.35, "pas trop d'égalités (%d sur %d)" % [draws, rounds])


func test_replay_is_identical() -> void:
	for s in 4:
		var sim := _play(100 + s, 4, ProjectSettings.globalize_path(DIR))
		var r := Replay.open(get_meta("log"))
		equal(r.error, "", "log lisible")
		equal(r.marks, [300], "marqueur de bug retrouvé")
		r.seek(r.last_tick)
		equal(r.diverged_at, -1, "aucune divergence")
		equal(r.sim.checksum(), sim.checksum(), "même état final")
		r.seek(300)
		equal(r.sim.tick, 300, "retour au marqueur")
		equal(r.diverged_at, -1, "aucune divergence après retour")
		DirAccess.remove_absolute(get_meta("log"))


func test_survival_games_and_replay() -> void:
	var waves := []
	var worst := 0
	for s in 12:
		var count := 1 + s % 4
		var sim := MatchSim.new(500 + s, count, 1, null, {"mode": "survie", "arenes": true})
		var log_file := CombatLog.new(sim, range(count).map(func(_i: int) -> Dictionary: return {"skin": "apprenti", "appareil": "robot"}), ProjectSettings.globalize_path(DIR))
		var bots := range(count).map(func(i: int) -> Bot: return Bot.new(i, s, "difficile"))
		var masks := PackedInt32Array()
		masks.resize(count)
		while sim.phase != MatchSim.Phase.OVER and sim.tick < 60000:
			for i in count:
				masks[i] = bots[i].decide(sim)
			var t0 := Time.get_ticks_usec()
			sim.step(masks)
			if sim.events.filter(func(e: Dictionary) -> bool: return e.e == "manche").is_empty():
				worst = maxi(worst, Time.get_ticks_usec() - t0)
			log_file.record(sim, masks)
			if sim.wizards.size() > count + 12:
				check(false, "les places d'adversaires sont réutilisées")
				return
			for f in sim.wizards:
				if sim.arena.rect_hits(f.x, f.y, f.width, f.height):
					check(false, "graine %d tick %d : %s dans un mur" % [s, sim.tick, f.kind])
					return
		log_file.close(sim)
		waves.append(sim.survival.wave)
		equal(sim.phase, MatchSim.Phase.OVER, "partie %d terminée" % s)
		var r := Replay.open(log_file.path)
		r.seek(r.last_tick)
		equal(r.diverged_at, -1, "survie rejouée à l'identique")
		equal(r.sim.checksum(), sim.checksum(), "même état final")
		DirAccess.remove_absolute(log_file.path)
	print("        vagues atteintes par les robots (1, 2, 3, 4 joueurs...) : %s ; tick le plus long : %.1f ms" % [waves, worst / 1000.0])


## Un niveau doit se sentir : chacun bat nettement celui d'en dessous, sur 200 manches.
func test_bot_levels_are_ordered() -> void:
	for pair: Array in [["difficile", "moyen"], ["moyen", "facile"]]:
		var wins := [0, 0]
		var s := 0
		while wins[0] + wins[1] < 200:
			var sim := MatchSim.new(3000 + s, 2, 10, null, {"coffres": true, "arenes": true, "reserve": 24})
			var swap := s % 2   # chacun commence d'un côté puis de l'autre
			var bots := [Bot.new(0, s, pair[swap]), Bot.new(1, s, pair[1 - swap])]
			while sim.phase != MatchSim.Phase.OVER and sim.tick < 100000:
				sim.step(PackedInt32Array([bots[0].decide(sim), bots[1].decide(sim)]))
			wins[0] += sim.scores[swap]
			wins[1] += sim.scores[1 - swap]
			s += 1
		print("        %s contre %s : %d à %d" % [pair[0], pair[1], wins[0], wins[1]])
		check(wins[0] > wins[1] * 1.6, "%s bat %s (%s)" % [pair[0], pair[1], wins])


func test_tampered_log_is_detected() -> void:
	_play(7, 2, ProjectSettings.globalize_path(DIR))
	var path: String = get_meta("log")
	var r := Replay.open(path)
	r._inputs[71] = PackedInt32Array([Intent.PROTECT, Intent.PROTECT])
	r.seek(r.last_tick)
	check(r.diverged_at > 0, "une commande modifiée est détectée")
	DirAccess.remove_absolute(path)


func test_old_logs_are_purged_but_marked_ones_kept() -> void:
	var dir := ProjectSettings.globalize_path("user://tests_purge")
	DirAccess.make_dir_recursive_absolute(dir)
	for p in CombatLog.list(dir):
		DirAccess.remove_absolute(p)
	for i in 30:
		var f := FileAccess.open(dir.path_join("2020-01-01_%02d.jsonl" % i), FileAccess.WRITE)
		f.store_line("{\"k\":\"bug\",\"t\":1}" if i == 0 else "{\"k\":\"debut\"}")
		f.close()
	var sim := MatchSim.new(1, 2)
	CombatLog.new(sim, [], dir).close(sim)
	var left := CombatLog.list(dir)
	equal(left.size(), CombatLog.KEEP + 1, "20 logs plus celui qui est marqué")
	check(left[left.size() - 1].ends_with("_00.jsonl"), "le log marqué est gardé")


## Chaque mode, joué par des bots de bout en bout, puis rejoué à l'identique.
func test_every_mode_ends_and_replays() -> void:
	var modes := {
		"équipes": [4, 2, {"regle": "equipes", "equipes": [0, 0, 1, 1]}],
		"équipes, tir allié": [4, 2, {"regle": "equipes", "equipes": [0, 1, 1, 0], "tir_allie": true}],
		"mêlée": [4, 8, {"regle": "melee"}],
		"survie à 1": [1, 1, {"mode": "survie"}],
		"survie à 2": [2, 1, {"mode": "survie"}],
	}
	for title: String in modes:
		var mode: Array = modes[title]
		var count: int = mode[0]
		var stats := {"relevés": 0, "alliés tués": 0, "assommés": 0}
		var waves := []
		var length := 0
		for s in 6:
			var sim := MatchSim.new(900 + s, count, mode[1], null, {"coffres": true, "arenes": true, "reserve": 24}.merged(mode[2]))
			var log_file := CombatLog.new(sim, range(count).map(func(_i: int) -> Dictionary: return {"skin": "apprenti", "appareil": "robot"}), ProjectSettings.globalize_path(DIR))
			var bots := range(count).map(func(i: int) -> Bot: return Bot.new(i, s, "difficile"))
			var masks := PackedInt32Array()
			masks.resize(count)
			while sim.phase != MatchSim.Phase.OVER and sim.tick < 60000:
				for i in count:
					masks[i] = (bots[i] as Bot).decide(sim)
				sim.step(masks)
				log_file.record(sim, masks)
				for e in sim.events:
					stats["relevés"] += int(e.e == "retour" and e.has("par"))
					stats["assommés"] += int(e.e == "assomme")
					stats["alliés tués"] += int(e.e == "mort" and e.joueur < count and e.par != e.joueur and sim.allies(e.par, e.joueur))
			log_file.close(sim)
			length += sim.tick
			if sim.survival:
				waves.append(sim.survival.wave)
			equal(sim.phase, MatchSim.Phase.OVER, "%s, graine %d : terminé" % [title, s])
			var r := Replay.open(log_file.path)
			r.seek(r.last_tick)
			equal(r.diverged_at, -1, title + " rejoué à l'identique")
			DirAccess.remove_absolute(log_file.path)
		if count > 1 and title != "mêlée":
			check(stats["relevés"] > 0, title + " : les bots se relèvent")
		print("        %s : %d s en moyenne, %s %s" % [title, length / 360, stats, waves])
