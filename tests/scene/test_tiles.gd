extends TestCase
## Tuiles spéciales : glace, dalles fragiles, auvents.


func _floor_of(kind: int) -> Arena:
	var a := box()
	for x in range(1, 31):
		a.set_kind(x, 17, kind)
	return a


func test_ice_is_slippery() -> void:
	var slide := {}
	for kind: int in [Arena.NORMAL, Arena.ICE]:
		var sim := MatchSim.sandbox(_floor_of(kind), [Vector2i(5, 16)])
		run(sim, 60, {0: Intent.RIGHT})
		var from := sim.wizards[0].x
		run(sim, 60)
		slide[kind] = sim.wizards[0].x - from
	check(slide[Arena.ICE] > slide[Arena.NORMAL] + 15, "glisse : %d px contre %d" % [slide[Arena.ICE], slide[Arena.NORMAL]])


func test_fragile_breaks_and_comes_back() -> void:
	var a := box()
	for x in range(10, 14):
		a.set_cell(x, 10, true)
		a.set_kind(x, 10, Arena.FRAGILE)
	var sim := MatchSim.sandbox(a, [Vector2i(11, 9)])
	var ev := run(sim, sim.t.fragile_ticks + 60)
	check(not first(ev, "fissure").is_empty() and not first(ev, "casse").is_empty(), "elle fissure puis cède")
	check(sim.wizards[0].y > 150, "le mage tombe")
	check(not a.solid(11, 10), "trou ouvert")
	run(sim, sim.t.fragile_back)
	check(a.solid(11, 10), "elle se reforme")


func test_fragile_never_closes_on_someone() -> void:
	var a := box()
	a.set_cell(11, 16, true)
	a.set_kind(11, 16, Arena.FRAGILE)
	var sim := MatchSim.sandbox(a, [Vector2i(11, 15)])
	run(sim, sim.t.fragile_ticks + sim.t.fragile_back + 120)
	check(not a.rect_hits(sim.wizards[0].x, sim.wizards[0].y, Wizard.WIDTH, sim.wizards[0].height), "jamais coincé dans une dalle")


func test_lethal_shot_breaks_slab() -> void:
	var a := box()
	a.set_cell(12, 16, true)
	a.set_kind(12, 16, Arena.FRAGILE)
	var sim := MatchSim.sandbox(a, [Vector2i(5, 16)])
	var ev := run(sim, 30, {0: Intent.SPELL | Intent.RIGHT})
	check(not first(ev, "casse").is_empty(), "un Keravnos brise la dalle")


func test_awning_launches() -> void:
	var sim := MatchSim.sandbox(_floor_of(Arena.SPRING), [Vector2i(5, 14)])
	var ev := run(sim, 60)
	check(not first(ev, "ressort").is_empty(), "rebond")
	var top := 999
	for i in 60:
		run(sim, 1)
		top = mini(top, sim.wizards[0].y)
	check(204 - 14 - top > 60, "bien plus haut qu'un saut : %d px" % (204 - 14 - top))
