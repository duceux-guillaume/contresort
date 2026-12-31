extends TestCase
## Interactions entre un lanceur et une cible, pour chaque paire des 4 joueurs.


func _duel(a: int, b: int, ca := Vector2i(5, 16), cb := Vector2i(12, 16), arena: Arena = null) -> MatchSim:
	var cells := []
	for i in 4:
		cells.append(ca if i == a else cb)
	var sim := MatchSim.sandbox(arena if arena else box(), cells)
	for w in sim.wizards:
		w.alive = w.index == a or w.index == b
	return sim


func _pairs(f: Callable) -> void:
	for a in 4:
		for b in 4:
			if a != b:
				f.call(a, b)


func test_lethal_kills() -> void:
	_pairs(func(a: int, b: int) -> void:
		var sim := _duel(a, b)
		var ev := run(sim, 40, {a: Intent.SPELL | Intent.RIGHT, b: 0})
		var dead := first(ev, "mort")
		check(dead.get("joueur") == b and dead.get("par") == a and dead.get("cause") == "keravnos", "J%d tue J%d" % [a + 1, b + 1]))


func test_push_on_ground() -> void:
	_pairs(func(a: int, b: int) -> void:
		var sim := _duel(a, b)
		sim.wizards[a].lethal_cd = 100
		var x := sim.wizards[b].x
		var ev := run(sim, 40, {a: Intent.SPELL | Intent.RIGHT})
		check(not first(ev, "othisi").is_empty() and sim.wizards[b].x > x + 40 and sim.wizards[b].alive,
			"J%d repousse J%d au sol" % [a + 1, b + 1]))


func test_freeze_in_air() -> void:
	_pairs(func(a: int, b: int) -> void:
		var sim := _duel(a, b, Vector2i(5, 9), Vector2i(9, 9))
		sim.wizards[a].lethal_cd = 100
		var ev := run(sim, 14, {a: Intent.SPELL | Intent.RIGHT})
		check(not first(ev, "pagos").is_empty(), "J%d fige J%d en l'air" % [a + 1, b + 1])
		var w := sim.wizards[b]
		var at := w.center()
		run(sim, 10, {b: Intent.LEFT | Intent.JUMP | Intent.PROTECT})
		equal(w.center(), at, "figé : aucune commande ne passe")
		run(sim, sim.t.freeze_ticks)
		check(w.center() != at, "J%d dégèle" % (b + 1)))


func test_push_stuns_but_not_forever() -> void:
	var sim := _duel(0, 1)
	sim.wizards[0].lethal_cd = 1000
	var w := sim.wizards[1]
	while w.stun_t == 0:
		run(sim, 1, {0: Intent.SPELL | Intent.RIGHT})
	var stunned := 0
	for i in 60:
		run(sim, 1, {1: Intent.LEFT | Intent.JUMP | Intent.PROTECT})
		stunned += int(w.stun_t > 0)
	equal(stunned, sim.t.push_stun - 1, "sonné toute la durée prévue")
	check(sim.t.slam_stun >= sim.t.freeze_ticks, "assommé au moins aussi longtemps que gelé")
	# Harcelé sans arrêt, il retrouve quand même la main.
	var free := 0
	for i in 300:
		if i % 30 == 0:
			w.harass(sim, 0, Vector2.RIGHT)
		if w.frozen_t > 0:
			w.frozen_t = 0
		run(sim, 1)
		free += int(w.stun_t == 0)
	check(free > 100, "pas d'étourdissement sans fin (%d ticks libres sur 300)" % free)


## Une statue de glace meurt au moindre contact ou sort.
func _frozen_target() -> MatchSim:
	var sim := _duel(0, 1, Vector2i(5, 16), Vector2i(9, 16))
	sim.wizards[1].frozen_t = 500
	return sim


func test_statue_breaks_on_any_contact() -> void:
	for how: Array in [["marche", Intent.RIGHT], ["dash", Intent.RIGHT | Intent.DASH]]:
		var sim := _frozen_target()
		var ev := run(sim, 60, {0: how[1]})
		equal(first(ev, "mort").get("cause"), "statue", "brisé par contact : " + how[0])
	var other := _frozen_target()
	other.wizards[0].lethal_cd = 200
	var after := run(other, 40, {0: Intent.SPELL | Intent.RIGHT})
	equal(first(after, "mort").get("cause"), "statue", "brisé par un sort faible")
	other = _frozen_target()
	other.wizards[1].give(other, "aigis")
	run(other, 60, {0: Intent.RIGHT})
	check(other.wizards[1].alive and other.wizards[1].frozen_t == 0, "Aigis sauve la statue et la libère")


func test_dash_goes_through_spell() -> void:
	_pairs(func(a: int, b: int) -> void:
		var sim := _duel(a, b)
		var ev := run(sim, 9, {a: Intent.SPELL | Intent.RIGHT})
		ev.append_array(run(sim, 30, {b: Intent.DASH | Intent.LEFT}))
		check(not first(ev, "esquive").is_empty() and sim.wizards[b].alive, "J%d traverse le sort de J%d" % [b + 1, a + 1])
		equal(sim.wizards[b].lethal_cd, 0, "aucun effet sur la recharge"))


func test_perfect_parry_recharges() -> void:
	_pairs(func(a: int, b: int) -> void:
		var sim := _duel(a, b)
		sim.wizards[b].lethal_cd = 140
		run(sim, 11, {a: Intent.SPELL | Intent.RIGHT})
		var ev := run(sim, 30, {b: Intent.PROTECT})
		check(not first(ev, "renvoi").is_empty(), "J%d renvoie" % (b + 1))
		equal(sim.wizards[b].lethal_cd, 0, "J%d rechargé" % (b + 1))
		check(not sim.wizards[a].alive and sim.wizards[b].alive, "J%d tué par son propre sort" % (a + 1)))


func test_rally_gets_faster() -> void:
	var sim := _duel(0, 1, Vector2i(4, 16), Vector2i(24, 16))
	run(sim, 1, {0: Intent.SPELL | Intent.RIGHT})
	var speeds := []
	for i in 400:
		var masks := {}
		for s in sim.spells:
			var target := 1 - s.owner
			var d := Arena.delta(s.pos, sim.wizards[target].center()).length()
			if d < s.speed * 4.0 + 16.0:
				masks[target] = Intent.PROTECT
		run(sim, 1, masks)
		var r := first(sim.events, "renvoi")
		if not r.is_empty():
			speeds.append(r.vitesse)
	check(speeds.size() >= 4, "au moins 4 renvois d'affilée (%d)" % speeds.size())
	for i in range(1, speeds.size()):
		check(speeds[i] >= speeds[i - 1] and speeds[i] <= sim.t.reflect_max_speed, "vitesse croissante et plafonnée")


func test_clash_repels_without_killing() -> void:
	_pairs(func(a: int, b: int) -> void:
		for gap in range(6, 16):
			var sim := _duel(a, b, Vector2i(5, 16), Vector2i(5 + gap, 16))
			var ev := run(sim, 40, {a: Intent.SPELL | Intent.RIGHT, b: Intent.SPELL | Intent.LEFT})
			check(not first(ev, "collision").is_empty(), "J%d contre J%d à %d cases : collision" % [a + 1, b + 1, gap])
			check(sim.wizards[a].alive and sim.wizards[b].alive, "personne ne meurt"))


func test_stomp() -> void:
	_pairs(func(a: int, b: int) -> void:
		var sim := _duel(a, b, Vector2i(8, 10), Vector2i(8, 16))
		var ev := run(sim, 60)
		var dead := first(ev, "mort")
		check(dead.get("joueur") == b and dead.get("cause") == "ecrasement", "J%d écrase J%d" % [a + 1, b + 1])
		check(sim.wizards[a].alive, "l'écraseur survit"))


func test_walls_stop_spells() -> void:
	var a := box()
	for y in range(1, 17):
		a.set_cell(9, y, true)
	var sim := _duel(0, 1, Vector2i(5, 16), Vector2i(12, 16), a)
	var ev := run(sim, 60, {0: Intent.SPELL | Intent.RIGHT})
	check(not first(ev, "impact").is_empty() and sim.wizards[1].alive, "le mur arrête le sort")


func test_spell_wraps_and_can_hit_caster() -> void:
	var a := Arena.new()
	for x in Arena.COLS:
		a.set_cell(x, 12, true)
	var sim := _duel(0, 1, Vector2i(5, 11), Vector2i(5, 11), a)
	sim.wizards[1].alive = false
	var ev := run(sim, 120, {0: Intent.SPELL | Intent.RIGHT})
	equal(first(ev, "mort").get("joueur"), 0, "le sort fait le tour et tue son lanceur")


func test_lethal_spell_shatters_a_statue_once() -> void:
	var sim := MatchSim.sandbox(box(), [Vector2i(5, 16), Vector2i(9, 16)])
	sim.wizards[1].frozen_t = 30
	var ev := run(sim, 20, {0: Intent.SPELL})
	equal(ev.filter(func(e: Dictionary) -> bool: return e.e == "bris").size(), 1, "la glace éclate une fois")
	equal(first(ev, "mort").get("cause"), "keravnos", "tué par le sort")
