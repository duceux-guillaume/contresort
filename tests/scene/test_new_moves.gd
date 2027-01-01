extends TestCase
## S'accroupir, glisser, plonger, s'accrocher. Refait pour chacun des 4 joueurs.


func _solo(p: int, cell: Vector2i, arena: Arena = null) -> MatchSim:
	var sim := MatchSim.sandbox(arena if arena else box(), [cell, cell, cell, cell])
	for w in sim.wizards:
		w.alive = w.index == p
	return sim


func test_crouch_and_stand() -> void:
	for p in 4:
		var sim := _solo(p, Vector2i(6, 16))
		var w := sim.wizards[p]
		var ground := w.foot().y
		run(sim, 5, {p: Intent.DOWN})
		check(w.low and w.height == Wizard.LOW_HEIGHT, "J%d se baisse" % (p + 1))
		equal(w.foot().y, ground, "les pieds ne bougent pas")
		var x := w.x
		run(sim, 20, {p: Intent.DOWN | Intent.RIGHT})
		equal(w.x, x, "baissé, on ne marche pas")
		equal(w.facing, 1, "mais on se tourne")
		run(sim, 2)
		check(not w.low and w.foot().y == ground, "J%d se relève" % (p + 1))


func test_crouch_dodges_level_shots() -> void:
	for crouched: bool in [false, true]:
		var sim := MatchSim.sandbox(box(), [Vector2i(4, 16), Vector2i(16, 16)])
		var down := Intent.DOWN if crouched else 0
		run(sim, 5, {1: down})
		run(sim, 60, {0: Intent.SPELL | Intent.RIGHT, 1: down})
		equal(sim.wizards[1].alive, crouched, "tir horizontal, cible baissée : %s" % crouched)
	# Un tireur baissé touche une cible baissée.
	var other := MatchSim.sandbox(box(), [Vector2i(4, 16), Vector2i(16, 16)])
	run(other, 5, {0: Intent.DOWN | Intent.RIGHT, 1: Intent.DOWN})
	run(other, 60, {0: Intent.DOWN | Intent.SPELL, 1: Intent.DOWN})
	check(not other.wizards[1].alive, "tir bas contre cible baissée")


func test_slide() -> void:
	for p in 4:
		for side: int in [Intent.RIGHT, Intent.LEFT]:
			var sim := _solo(p, Vector2i(15, 16))
			var w := sim.wizards[p]
			w.facing = 1 if side == Intent.RIGHT else -1
			var x := w.x
			run(sim, 3, {p: Intent.DOWN})
			var ev := run(sim, sim.t.slide_ticks, {p: Intent.DOWN | Intent.DASH})
			check(first(ev, "dash").get("glissade", false), "J%d glisse" % (p + 1))
			check((w.x - x) * w.facing > 45 and w.low, "loin et bas (%d px)" % (w.x - x))


func test_slide_under_low_ceiling() -> void:
	var a := box()
	for x in range(10, 14):
		a.set_cell(x, 15, true)   # tunnel d'une seule case de haut
	var sim := _solo(0, Vector2i(7, 16), a)
	var w := sim.wizards[0]
	run(sim, 3, {0: Intent.DOWN | Intent.RIGHT})
	run(sim, 20, {0: Intent.DOWN | Intent.DASH | Intent.RIGHT})
	check(w.x > 9 * 12, "entre dans le tunnel")
	for i in 200:
		run(sim, 1, {0: Intent.RIGHT})
		if a.rect_hits(w.x, w.y, w.width, w.height):
			check(false, "coincé dans le plafond")
			return
	check(w.x > 14 * 12 and not w.low, "ressort en rampant et se relève")


func test_slide_jump_keeps_speed() -> void:
	var sim := _solo(0, Vector2i(5, 16))
	var w := sim.wizards[0]
	run(sim, 3, {0: Intent.DOWN | Intent.RIGHT})
	run(sim, 6, {0: Intent.DOWN | Intent.DASH})
	run(sim, 3, {0: Intent.JUMP | Intent.RIGHT})
	check(w.vy < 0.0 and w.vx > sim.t.run_speed * 1.8, "saut lancé (vx=%.1f)" % w.vx)


func _reach(steps: Array) -> int:
	var sim := _solo(0, Vector2i(3, 16))
	var w := sim.wizards[0]
	w.facing = 1
	for s: Array in steps:
		run(sim, s[0], {0: s[1]})
	return w.x - 3 * 12


func test_standing_dash_goes_almost_as_far_as_a_slide() -> void:
	var dash := _reach([[1, Intent.RIGHT | Intent.DASH], [30, 0]])
	var slide := _reach([[1, Intent.DOWN], [1, Intent.DOWN | Intent.RIGHT | Intent.DASH], [30, 0]])
	check(absi(slide - dash) < 14, "debout %d px, baissé %d px" % [dash, slide])


func test_dash_chains_into_a_jump() -> void:
	var go := Intent.RIGHT
	var plain := _reach([[1, go], [42, go | Intent.JUMP]])
	for wait: int in [3, 8, 12]:   # pendant le dash, puis juste après
		var far := _reach([[1, go | Intent.DASH], [wait, go], [42, go | Intent.JUMP]])
		check(far > plain + 45, "saut à %d ticks du dash : %d px, contre %d sans dash" % [wait, far, plain])
	var back := _solo(0, Vector2i(15, 16))
	run(back, 1, {0: go | Intent.DASH})
	run(back, 4, {0: go})
	run(back, 12, {0: Intent.LEFT | Intent.JUMP})
	check(back.wizards[0].vx < back.t.dash_jump * 0.5, "pousser à l'opposé ne lance pas le saut")


func test_dash_up_gains_height() -> void:
	for p in 4:
		var sim := _solo(p, Vector2i(6, 14))
		var w := sim.wizards[p]
		var y0 := w.y
		var top := y0
		for i in 60:
			run(sim, 1, {p: Intent.UP | Intent.DASH})
			top = mini(top, w.y)
		check(y0 - top > 65, "J%d : dash vers le haut de %d px" % [p + 1, y0 - top])


func test_dive_is_faster_than_falling() -> void:
	for p in 4:
		var times := []
		for mask: int in [Intent.DOWN, Intent.DOWN | Intent.DASH]:
			var sim := _solo(p, Vector2i(6, 3))
			var n := 0
			var ev: Array[Dictionary] = []
			while not sim.wizards[p].on_ground and n < 200:
				ev.append_array(run(sim, 1, {p: mask}))
				n += 1
			times.append(n)
			if mask & Intent.DASH:
				check(not first(ev, "plongeon").is_empty(), "J%d atterrit en plongeon" % (p + 1))
		check(times[1] < times[0] * 0.8, "J%d : plongeon %d ticks contre %d" % [p + 1, times[1], times[0]])


func test_dive_crushes_unless_countered() -> void:
	var sim := MatchSim.sandbox(box(), [Vector2i(8, 6), Vector2i(8, 16)])
	var ev := run(sim, 40, {0: Intent.DASH | Intent.DOWN})
	equal(first(ev, "mort").get("cause"), "ecrasement", "le plongeon écrase")
	sim = MatchSim.sandbox(box(), [Vector2i(8, 6), Vector2i(8, 16)])
	ev = []
	for i in 60:
		var near := Arena.delta(sim.wizards[0].center(), sim.wizards[1].center()).length() < 36.0
		ev.append_array(run(sim, 1, {0: Intent.DASH | Intent.DOWN, 1: Intent.PROTECT if near else 0}))
	check(not first(ev, "contre").is_empty() and sim.wizards[1].alive, "le bouclier contre le plongeon")


func test_ledge() -> void:
	for p in 4:
		for side: int in [1, -1]:
			var a := box()
			for x: int in (range(12, 22) if side == 1 else range(1, 8)):
				a.set_cell(x, 10, true)
			var sim := _solo(p, Vector2i(11 if side == 1 else 8, 6), a)
			var w := sim.wizards[p]
			var toward := Intent.RIGHT if side == 1 else Intent.LEFT
			w.x = 12 * 12 - 8 if side == 1 else 8 * 12
			while w.y < 108:   # tomber à côté, puis pousser vers le mur
				run(sim, 1)
			var ev := run(sim, 30, {p: toward})
			check(not first(ev, "rebord").is_empty() and w.ledge == side, "J%d s'accroche (%d)" % [p + 1, side])
			equal(w.y, 120, "à hauteur du rebord")
			run(sim, 60)
			equal(w.y, 120, "il tient sans rien toucher")
			run(sim, 1, {p: Intent.SPELL})
			check(sim.spells.size() == 1 and sim.spells[0].dir.x * side < 0.0, "il tire dos au mur")
			run(sim, 45, {p: Intent.JUMP | toward})
			check(w.on_ground and w.foot().y == 120.0, "J%d remonte sur la plateforme" % (p + 1))


func test_ledge_drop_and_knock() -> void:
	var a := box()
	for x in range(12, 16):
		a.set_cell(x, 10, true)
	for how: String in ["bas", "sort"]:
		var sim := _solo(0, Vector2i(11, 8), a)
		var w := sim.wizards[0]
		w.x = 12 * 12 - 8
		while w.y < 108:
			run(sim, 1)
		run(sim, 30, {0: Intent.RIGHT})
		equal(w.ledge, 1, "accroché")
		if how == "bas":
			run(sim, 20, {0: Intent.DOWN})
			check(w.ledge == 0 and w.y > 130, "bas lâche le rebord")
		else:
			w.harass(sim, 1, Vector2.RIGHT)
			check(w.ledge == 0 and w.frozen_t > 0, "un sort faible l'en déloge, figé")


func test_nuisance_success_recharges_lethal() -> void:
	for airborne: bool in [false, true]:
		var sim := MatchSim.sandbox(box(), [Vector2i(5, 16 if not airborne else 9), Vector2i(9, 16 if not airborne else 9)])
		sim.wizards[0].lethal_cd = 140
		var ev := run(sim, 1, {0: Intent.SPELL | Intent.RIGHT})
		equal(first(ev, "tir").get("mortel"), false, "sort faible")
		while sim.wizards[0].lethal_cd > 0 and sim.tick < 40:
			ev = run(sim, 1)
		check(sim.tick < 20, "touché : mortel rechargé aussitôt")
		run(sim, sim.t.nuisance_chain)
		ev = run(sim, 1, {0: Intent.SPELL | Intent.RIGHT})
		equal(first(ev, "tir").get("mortel"), true, "tir mortel juste après")
	# Bloqué ou manqué : pas de récompense.
	var other := MatchSim.sandbox(box(), [Vector2i(5, 16), Vector2i(9, 16)])
	other.wizards[0].lethal_cd = 140
	run(other, 1, {1: Intent.PROTECT})
	run(other, 4)
	run(other, 20, {0: Intent.SPELL | Intent.RIGHT})
	check(other.wizards[0].lethal_cd > 100, "sort paré : pas de recharge")
