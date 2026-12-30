extends TestCase
## Le robot envoie de vraies commandes. Chaque test est refait pour chacun des 4 joueurs.


## Les 4 mages sont écartés ; seul le joueur p reçoit des commandes.
func _solo(p: int, cell := Vector2i(6, 16), arena: Arena = null) -> MatchSim:
	var cells := []
	for i in 4:
		cells.append(cell)
	var sim := MatchSim.sandbox(arena if arena else box(), cells)
	for w in sim.wizards:
		w.alive = w.index == p
	return sim


func test_run_both_ways() -> void:
	for p in 4:
		var sim := _solo(p)
		var w := sim.wizards[p]
		var x0 := w.x
		run(sim, 30, {p: Intent.RIGHT})
		check(w.x > x0 + 35 and w.facing == 1, "J%d court à droite" % (p + 1))
		x0 = w.x
		run(sim, 30, {p: Intent.LEFT})
		check(w.x < x0 - 30 and w.facing == -1, "J%d court à gauche" % (p + 1))
		run(sim, 20)
		equal(w.vx, 0.0, "J%d s'arrête" % (p + 1))


func _jump_height(p: int, hold: int) -> int:
	var sim := _solo(p)
	var w := sim.wizards[p]
	var y0 := w.y
	var top := y0
	for i in 60:
		run(sim, 1, {p: Intent.JUMP if i < hold else 0})
		top = mini(top, w.y)
	equal(w.y, y0, "J%d retombe au sol" % (p + 1))
	return y0 - top


func test_jump() -> void:
	for p in 4:
		var high := _jump_height(p, 40)
		var low := _jump_height(p, 4)
		check(high >= ArenaGen.RISE * Arena.TILE + 4, "saut plein : %d px, assez pour 3 cases" % high)
		check(low < high - 12, "saut court (%d) sous saut plein (%d)" % [low, high])


func test_wall_slide_and_wall_jump() -> void:
	for p in 4:
		var sim := _solo(p, Vector2i(1, 6))
		var w := sim.wizards[p]
		run(sim, 25, {p: Intent.LEFT})
		equal(w.wall, -1, "J%d glisse au mur" % (p + 1))
		check(w.vy <= sim.t.wall_slide_speed, "chute ralentie")
		var y0 := w.y
		var ev := run(sim, 14, {p: Intent.LEFT | Intent.JUMP})
		check(not first(ev, "saut_mural").is_empty(), "J%d saute du mur" % (p + 1))
		check(w.x > 20 and w.y < y0 - 20, "J%d s'éloigne et monte" % (p + 1))


func test_dash_eight_directions() -> void:
	for p in 4:
		for o in 8:
			var d := Vector2i(roundi(cos(o * PI / 4)), roundi(sin(o * PI / 4)))
			var sim := _solo(p, Vector2i(15, 9))
			var w := sim.wizards[p]
			var c := w.center()
			run(sim, sim.t.dash_ticks, {p: Intent.DASH | Intent.from_dir(d)})
			var moved := w.center() - c
			check(moved.length() > 40 and absf(moved.angle_to(Vector2(d))) < 0.05,
				"J%d dash vers %s : %s" % [p + 1, d, moved])


func test_one_air_dash() -> void:
	for p in 4:
		var sim := _solo(p, Vector2i(15, 4))
		run(sim, 1, {p: Intent.DASH | Intent.UP})
		run(sim, 35)
		equal(first(run(sim, 1, {p: Intent.DASH}), "dash"), {}, "J%d : un seul dash en l'air" % (p + 1))
		run(sim, 120)
		check(not first(run(sim, 1, {p: Intent.DASH}), "dash").is_empty(), "J%d : dash rendu au sol" % (p + 1))


func test_screen_wrap() -> void:
	for p in 4:
		var a := Arena.new()
		for x in Arena.COLS:
			a.set_cell(x, 12, true)
		var sim := _solo(p, Vector2i(30, 11), a)
		run(sim, 40, {p: Intent.RIGHT})
		check(sim.wizards[p].x < 80, "J%d passe de droite à gauche" % (p + 1))
		sim = _solo(p, Vector2i(5, 14), Arena.new())
		var low := false
		for i in 60:
			run(sim, 1)
			low = low or sim.wizards[p].y < 60
		check(low, "J%d passe de bas en haut" % (p + 1))


func test_every_input_bit_is_used() -> void:
	for p in 4:
		var sim := _solo(p)
		check(not first(run(sim, 1, {p: Intent.PROTECT}), "protection").is_empty(), "J%d protection" % (p + 1))
		check(not first(run(sim, 30, {p: 0}), "protection_ratee").is_empty(), "J%d protection ratée" % (p + 1))
		check(not first(run(sim, 1, {p: Intent.SPELL}), "tir").is_empty(), "J%d sort" % (p + 1))
