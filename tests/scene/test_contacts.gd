extends TestCase
## Chocs entre mages, et contres au bouclier d'un dash ou d'un écrasement.


func _two(ca: Vector2i, cb: Vector2i) -> MatchSim:
	return MatchSim.sandbox(box(), [ca, cb])


func test_walkers_bump_apart() -> void:
	var sim := _two(Vector2i(8, 16), Vector2i(12, 16))
	var a := sim.wizards[0]
	var b := sim.wizards[1]
	var hits := 0
	var last := 0
	for i in 200:
		run(sim, 1, {0: Intent.RIGHT, 1: Intent.LEFT})
		check(a.x < b.x, "ils ne se traversent jamais")
		if not first(sim.events, "choc").is_empty():
			hits += 1
			last = i
		elif hits > 0 and i == last + 5:
			check(b.x - a.x > Wizard.WIDTH + 4, "ils rebondissent")
	check(hits >= 2, "chocs répétés (%d)" % hits)
	check(a.alive and b.alive, "un choc ne tue pas")


func test_dash_crosses_a_player() -> void:
	var sim := _two(Vector2i(8, 16), Vector2i(10, 16))
	var ev := run(sim, 10, {0: Intent.DASH | Intent.RIGHT})
	check(sim.wizards[0].x > sim.wizards[1].x, "le dash traverse")
	equal(first(ev, "contre"), {}, "aucun contre")


## Distance à laquelle l'attaquant est repoussé quand la protection est levée `early` ticks avant son dash.
func _countered(early: int) -> Dictionary:
	var sim := _two(Vector2i(8, 16), Vector2i(11, 16))
	var a := sim.wizards[0]
	run(sim, 1, {1: Intent.PROTECT})
	run(sim, early)
	var ev := run(sim, 1, {0: Intent.DASH | Intent.RIGHT})
	ev.append_array(run(sim, 14))
	var c := first(ev, "contre")
	var from := a.x
	run(sim, 40)
	return {"contre": c, "recul": from - a.x, "x": a.x, "vivants": sim.alive_count()}


func test_shield_repels_dash_and_perfect_goes_further() -> void:
	var perfect := _countered(0)
	var plain := _countered(7)
	equal(perfect.contre.get("parfait"), true, "timing parfait")
	equal(plain.contre.get("parfait"), false, "timing ordinaire")
	check(perfect.x < plain.x - 15, "parfait repousse plus loin (%d contre %d)" % [perfect.x, plain.x])
	equal(perfect.vivants, 2, "personne ne meurt")


func _stomp_with_shield(before: int) -> Dictionary:
	for start in range(1, 60):
		var sim := _two(Vector2i(8, 9), Vector2i(8, 16))
		run(sim, start)
		var ev := run(sim, 1, {1: Intent.PROTECT})
		ev.append_array(run(sim, 20))
		var c := first(ev, "contre")
		if c.get("ecart", -1) == before:
			var top := sim.wizards[0].y
			for i in 40:
				run(sim, 1)
				top = mini(top, sim.wizards[0].y)
			return {"parfait": c.parfait, "haut": top, "vivants": sim.alive_count(), "geste": c.geste}
	return {}


func test_shield_repels_stomp() -> void:
	var perfect := _stomp_with_shield(2)
	var plain := _stomp_with_shield(12)
	equal(perfect.get("geste"), "ecrasement", "écrasement contré")
	equal(perfect.get("parfait"), true, "contre parfait")
	equal(plain.get("parfait"), false, "contre ordinaire")
	equal(perfect.get("vivants"), 2, "tout le monde survit (parfait)")
	equal(plain.get("vivants"), 2, "tout le monde survit (ordinaire)")


func test_nuisance_flies_to_first_obstacle() -> void:
	var sim := _two(Vector2i(2, 16), Vector2i(29, 3))
	sim.wizards[1].alive = false
	sim.wizards[0].lethal_cd = 100
	var ev := run(sim, 80, {0: Intent.SPELL | Intent.RIGHT})
	check(first(ev, "impact").get("pos", Vector2.ZERO).x > 365, "la nuisance va jusqu'au mur d'en face")


func test_spells_curve_in_flight() -> void:
	# La cible saute après le tir : le sort doit s'incurver nettement vers elle.
	var sim := _two(Vector2i(4, 12), Vector2i(16, 12))
	for w in sim.wizards:
		w.frozen_t = 100
	var s := Spell.new()
	s.pos = sim.wizards[0].center()
	s.dir = Vector2.RIGHT
	s.speed = sim.t.lethal_speed
	sim.wizards[1].y -= 34
	sim.add_spell(s)
	var ev := run(sim, 40)
	equal(first(ev, "mort").get("joueur"), 1, "rattrape une cible décalée de 34 px")
