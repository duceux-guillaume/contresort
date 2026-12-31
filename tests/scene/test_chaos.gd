extends TestCase
## Des joueurs qui appuient n'importe où, avec tous les modificateurs à la fois : l'état doit rester cohérent.

const MODES := [
	{"coffres": true, "arenes": true},
	{"coffres": true, "arenes": true, "regle": "equipes", "equipes": [0, 1, 0, 1], "tir_allie": true, "vol_sort": true},
	{"coffres": true, "arenes": true, "regle": "melee"},
	{"mode": "survie", "arenes": true, "tir_allie": true, "vol_sort": true},
]


func test_random_inputs_never_break_the_rules() -> void:
	var seen := {}
	for s in 16:
		var sim := _play(s, seen)
		equal(_play(s, {}).checksum(), sim.checksum(), "partie %d : même graine, même résultat" % s)
	for kind: String in ["battement", "seisme", "souffle", "bonus_chasse", "protection_vaine", "vol", "bonus_perdu", "aigis_brise", "evasion"]:
		check(seen.has(kind), "rencontré : " + kind)


func _play(s: int, seen: Dictionary) -> MatchSim:
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	var sim := MatchSim.new(700 + s, 4, 50, null, MODES[s % MODES.size()])
	var pool := Mods.of_type("sort") + Mods.of_type("joueur")
	var masks := PackedInt32Array([0, 0, 0, 0])
	for k in 1500:
		for i in 4:
			if rng.randf() < 0.2:
				masks[i] = rng.randi() % 256
			if sim.wizards[i].alive and rng.randf() < 0.01:
				sim.wizards[i].give(sim, pool[rng.randi() % pool.size()])
		for e in sim.events:   # ceux des dons, avant que le tick ne les efface
			seen[e.e] = true
		sim.step(masks)
		for e in sim.events:
			seen[e.e] = true
		for w in sim.wizards:
			var why := _wrong(sim, w)
			if why != "":
				check(false, "graine %d, tick %d, mage %d : %s" % [s, sim.tick, w.index, why])
				return sim
	return sim


func _wrong(sim: MatchSim, w: Wizard) -> String:
	var spells := w.mods.filter(func(id: String) -> bool: return Mods.is_spell(id)).size()
	if w.mods.size() > Wizard.MOST_MODS: return "trop de modificateurs"
	if spells > 1: return "deux sorts à la fois"
	if (w.charges > 0) != (spells == 1): return "%d charges pour %s" % [w.charges, w.mods]
	if w.has("aigis") and w.shield_age >= 0: return "protection levée sous Aigis"
	if sim.arena.rect_hits(w.x, w.y, w.width, w.height): return "dans un mur"
	if not (is_finite(w.vx) and is_finite(w.vy)): return "vitesse invalide"
	return ""
