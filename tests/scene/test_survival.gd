extends TestCase
## Règles de la survie : adversaires, alliés, vagues. Et un test de comportement par profil.


## Mini-arène : joueurs à gauche, un adversaire. Sans cerveau, il reste immobile.
func _arena(kind: String, players := 1, cell := Vector2i(14, 16), thinking := false) -> MatchSim:
	var cells := []
	for i in players:
		cells.append(Vector2i(5 + i * 3, 16))
	var sim := MatchSim.sandbox(box(), cells)
	sim.survival = Survival.new()
	sim.survival.wave = 5
	sim.survival.next_t = 1 << 30
	for w in sim.wizards:
		w.team = 0
	var f := sim.survival.spawn(sim, kind)
	f.place(cell)
	f.facing = -1
	f.spawn_t = 0
	f.invuln_t = 0
	f.lethal_cd = 0
	if not thinking:
		sim.survival._brains.clear()
	return sim


func test_every_rival_eventually_kills_an_idle_player() -> void:
	for kind: String in Rivals.ALL:
		var sim := _arena(kind, 1, Vector2i(14, 16), true)
		var ev: Array[Dictionary] = []
		for i in 3600:
			ev.append_array(run(sim, 1))
			if not sim.wizards[0].alive:
				break
		check(not sim.wizards[0].alive, kind + " finit par tuer un joueur immobile")
		equal(first(ev, "mort").get("par", -1), 1, kind + " est bien l'auteur")


func test_one_hit_kills_except_archmage() -> void:
	for kind: String in Rivals.ALL:
		if kind == "gardien":
			continue
		var sim := _arena(kind, 1, Vector2i(10, 16))
		var ev := run(sim, 40, {0: Intent.SPELL | Intent.RIGHT})
		if kind == "archimage":
			equal(first(ev, "touche").get("vies"), 1, "l'Archimage perd une vie")
			check(sim.wizards[1].alive, "et continue")
		else:
			equal(first(ev, "mort").get("par"), 0, kind + " tué d'un Keravnos")
			equal(sim.kills[0], 1, "victime comptée")


func test_aiming_gesture_is_visible_and_can_be_interrupted() -> void:
	for kind: String in Rivals.ALL:
		var sim := _arena(kind, 1, Vector2i(14, 16), true)
		var shown := 0
		sim.survival._brains[1].p.stomp = 0.0   # qu'il tire au lieu de sauter
		for i in 3600:
			sim.wizards[0].give(sim, "aigis")   # il encaisse sans mourir
			run(sim, 1)
			if not first(sim.events, "vise").is_empty():
				shown = sim.tick
			if not first(sim.events, "tir").is_empty():
				break
		equal(sim.tick - shown, Rivals.ALL[kind].windup, kind + " : geste avant le tir")
	var other := _arena("novice", 1, Vector2i(12, 16))
	var f := other.wizards[1]
	f.cast_t = 30
	f.cast_dir = Vector2i.LEFT
	f.harass(other, 0, Vector2.RIGHT)
	var after := run(other, 60)
	check(first(after, "tir").is_empty(), "sonné, il perd son sort")


func test_novice_stays_on_its_platform() -> void:
	for s in 6:
		var sim := MatchSim.new(60 + s, 1, 1, null, {"mode": "survie"})
		while sim.survival.wave < 1:
			run(sim, 1)
		sim.survival.queue.clear()
		var f := sim.survival.spawn(sim, "novice")
		var y := f.y
		for i in 900:
			sim.wizards[0].invuln_t = 5
			run(sim, 1)
		equal(f.y, y, "graine %d : il ne quitte pas son étage" % s)


func test_brawler_stomps() -> void:
	var stomps := 0
	for i in 8:
		var sim := _arena("bagarreur", 1, Vector2i(12 + i, 16), true)
		sim.survival._brains[1].rng.seed = i
		var ev := run(sim, 1500)
		stomps += int(first(ev, "mort").get("cause", "") == "ecrasement")
	check(stomps >= 5, "le bagarreur écrase (%d fois sur 8)" % stomps)


func test_shooter_keeps_away() -> void:
	var far := 0
	var total := 0
	for i in 6:
		var sim := _arena("tireur", 1, Vector2i(9, 16), true)
		sim.survival._brains[1].rng.seed = i
		for k in 900:
			sim.wizards[0].invuln_t = 5
			run(sim, 1)
			if k > 240:
				total += 1
				far += int(Arena.delta(sim.wizards[0].center(), sim.wizards[1].center()).length() > 80.0)
	check(far > total * 0.7, "le tireur garde ses distances (%d %%)" % (100 * far / total))


func test_guardian_blocks_once_then_falls() -> void:
	var sim := _arena("gardien", 1, Vector2i(10, 16))
	var ev := run(sim, 30, {0: Intent.SPELL | Intent.RIGHT})
	equal(first(ev, "blocage").get("joueur"), 1, "premier sort bloqué de face")
	check(sim.wizards[1].alive, "il tient")
	sim.wizards[0].lethal_cd = 0
	sim.wizards[0].nuisance_cd = 0
	run(sim, 1)
	ev = run(sim, 30, {0: Intent.SPELL | Intent.RIGHT})
	equal(first(ev, "mort").get("joueur"), 1, "garde ouverte : le second passe")
	sim = _arena("gardien", 1, Vector2i(10, 16))
	sim.wizards[1].facing = 1
	ev = run(sim, 30, {0: Intent.SPELL | Intent.RIGHT})
	equal(first(ev, "mort").get("joueur"), 1, "touché dans le dos")


func test_duelist_defends_itself() -> void:
	var saved := 0
	for i in 12:
		var sim := _arena("duelliste", 1, Vector2i(26, 16), true)
		sim.survival._brains[1].rng.seed = i
		sim.wizards[1].nuisance_cd = 1000   # il ne peut que se défendre
		run(sim, 30)
		var ev := run(sim, 60, {0: Intent.SPELL | Intent.RIGHT})
		saved += int(sim.wizards[1].alive)
		if not first(ev, "tir").is_empty() and sim.wizards[1].alive:
			check(true, "")
	check(saved >= 5, "le duelliste survit souvent à un tir lointain (%d sur 12)" % saved)
	check(saved <= 11, "mais pas toujours (%d sur 12)" % saved)


func test_returned_spell_kills_its_owner() -> void:
	var sim := _arena("novice", 1, Vector2i(14, 16))
	sim.wizards[1].cast_t = 2
	sim.wizards[1].cast_dir = Vector2i.LEFT
	var ev: Array[Dictionary] = []
	for i in 120:
		var close := false
		for s in sim.spells:
			close = close or (s.owner == 1 and Arena.delta(s.pos, sim.wizards[0].center()).length() < s.speed * 3.0 + 16.0)
		ev.append_array(run(sim, 1, {0: Intent.PROTECT if close else 0}))
	equal(first(ev, "renvoi").get("de"), 1, "sort renvoyé")
	equal(first(ev, "mort").get("joueur"), 1, "il meurt de son propre sort")


func test_teams() -> void:
	var sim := _arena("novice", 2, Vector2i(24, 16))
	run(sim, 12, {0: Intent.SPELL | Intent.RIGHT})
	check(sim.wizards[1].alive, "le sort traverse l'allié")
	sim.wizards[0].x = sim.wizards[1].x
	sim.wizards[0].y = 120
	run(sim, 60)
	check(sim.wizards[1].alive, "la tête d'un allié sert de tremplin")
	sim.wizards[1].frozen_t = 30
	sim.wizards[0].x = sim.wizards[1].x
	sim.wizards[0].y = sim.wizards[1].y
	run(sim, 5)
	check(sim.wizards[1].alive, "toucher un allié figé ne le brise pas")
	equal(sim.lethal_cooldown(0), sim.t.lethal_cooldown / 2, "les joueurs rechargent deux fois plus vite")
	equal(sim.lethal_cooldown(2), sim.t.lethal_cooldown, "pas les adversaires")
	# Deux adversaires alignés : le sort du premier traverse le second.
	sim = _arena("novice", 1, Vector2i(20, 16))
	var mate := sim.survival.spawn(sim, "novice")
	mate.place(Vector2i(14, 16))
	mate.spawn_t = 0
	mate.invuln_t = 0
	sim.survival._brains.clear()
	sim.wizards[1].cast_t = 1
	sim.wizards[1].cast_dir = Vector2i.LEFT
	var ev := run(sim, 60)
	check(mate.alive, "ils ne se blessent pas entre eux")
	equal(first(ev, "mort").get("joueur"), 0, "le sort continue jusqu'au joueur")


func test_few_attack_at_once() -> void:
	for wave: int in [1, 6]:
		var sim := _arena("tireur", 1, Vector2i(20, 16), true)
		sim.survival.wave = wave
		for i in 4:
			var f := sim.survival.spawn(sim, "tireur")
			f.place(Vector2i(16 + i * 3, 16))
		var most := 0
		for i in 1500:
			sim.wizards[0].give(sim, "aigis")
			run(sim, 1)
			var n := 0
			for w in sim.wizards:
				n += int(w.cast_t > 0)
			most = maxi(most, n)
		check(most >= 1 and most <= sim.survival.max_attackers(sim), "vague %d : %d gestes à la fois au plus" % [wave, most])


func test_waves_grow_and_boss_returns() -> void:
	var rng := RandomNumberGenerator.new()
	for players in range(1, 5):
		var kinds := {}
		for n in range(1, 21):
			var w := Survival.compose(n, players, rng)
			check(not w.is_empty(), "vague non vide")
			equal(w.count("archimage"), int(n % 5 == 0), "chef toutes les 5 vagues")
			for k in w:
				kinds[k] = true
				check(Rivals.ALL[k].des <= n, "%s pas avant la vague %d" % [k, Rivals.ALL[k].des])
		equal(kinds.size(), Rivals.ALL.size(), "tous les profils apparaissent")
	check(Survival.compose(9, 4, rng).size() > Survival.compose(9, 1, rng).size(), "plus de joueurs, plus d'adversaires")


func test_wave_clear_revives_and_changes_arena() -> void:
	var sim := MatchSim.new(5, 2, 1, null, {"mode": "survie"})
	var arenas := {}
	var back := 0
	for i in 15000:
		run(sim, 1)
		for p in 2:
			sim.wizards[p].invuln_t = 5   # on ne teste que le déroulé
		if sim.survival.wave > 0 and sim.wizards[1].alive and sim.survival.queue.size() == 1:
			sim.wizards[1].kill(sim, 0, "test", Vector2.ZERO)
		for f in Survival.foes(sim):
			if f.spawn_t == 0:
				f.kill(sim, 0, "test", Vector2.ZERO)
		back += int(not first(sim.events, "retour").is_empty())
		arenas[hash(sim.arena.cells)] = true
		if sim.survival.wave >= 7:
			break
	check(sim.survival.wave >= 7, "les vagues s'enchaînent (%d)" % sim.survival.wave)
	equal(arenas.size(), 3, "nouvelle arène toutes les 3 vagues")
	check(back >= 3, "les morts reviennent à la vague suivante (%d)" % back)


func test_break_between_waves() -> void:
	var sim := MatchSim.new(8, 1, 1, null, {"mode": "survie"})
	var rest := 0
	var card := 0
	var first_arena := sim.arena
	while sim.survival.wave < 4 and sim.tick < 30000:
		sim.wizards[0].invuln_t = 5
		for f in Survival.foes(sim):
			f.lives = 1
			f.kill(sim, 0, "test", Vector2.ZERO)
		var coming := sim.survival.queue.duplicate()
		var was := sim.survival.wave
		run(sim, 1)
		if sim.survival.wave == 1 and sim.survival.pause_t > 0:
			rest += 1
			card += int(sim.survival.announced(sim))
		if sim.survival.wave > was:
			equal(sim.survival.queue, coming, "la vague annoncée est celle qui arrive")
	check(rest >= 470, "8 s de répit : %d ticks" % rest)
	check(card >= 260, "dont plus de 4 s d'annonce : %d ticks" % card)
	check(sim.arena != first_arena and sim.wizards[0].has("aigis"), "nouvelle arène après 3 vagues, et un Aigis en solo")
