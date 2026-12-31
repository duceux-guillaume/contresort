extends TestCase
## Carte des déplacements, et bots qui l'utilisent vraiment.


func _ready_nav(sim: MatchSim) -> Nav:
	var nav := sim.navigation()
	while not nav.ready:
		nav.build(MatchSim.NAV_STEPS)
	return nav


func test_every_cell_is_reachable() -> void:
	var slowest := 0
	for s in 25:
		var sim := MatchSim.new(700 + s, 2)
		var nav := _ready_nav(sim)
		slowest = maxi(slowest, nav.steps / MatchSim.NAV_STEPS)
		for goal in nav.nodes.size():
			var worst := 0
			for d: int in nav.field(goal).d:
				worst = maxi(worst, d)
			check(worst < 1 << 20, "graine %d : case %s accessible de partout" % [s, nav.nodes[goal]])
	check(slowest < 400, "carte la plus lente prête en %.1f s" % (slowest / 60.0))


## Le bot va où on lui dit, avec ses propres gestes.
func test_bots_really_get_there() -> void:
	var reached := 0
	var tries := 0
	var slow := []
	for s in 20:
		var sim := MatchSim.new(800 + s, 1, 1)
		sim.training = true
		sim.phase = MatchSim.Phase.PLAY
		var nav := _ready_nav(sim)
		var bot := Bot.new(0, s, "moyen")
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		for k in 6:
			var goal := rng.randi() % nav.nodes.size()
			tries += 1
			for i in 900:
				bot._cell = goal
				bot._think_t = 100
				bot.goal = "place"
				sim.step(PackedInt32Array([bot.decide(sim)]))
				if sim.wizards[0].on_ground and nav.node_of(sim.wizards[0]) == goal:
					reached += 1
					break
				if i == 899:
					slow.append([s, nav.nodes[goal]])
	check(reached >= tries * 0.98, "buts atteints : %d sur %d, manqués %s" % [reached, tries, slow])


## Un bot ne reste jamais planté loin de son but.
func test_bots_do_not_get_stuck() -> void:
	var worst := 0
	for s in 8:
		var sim := MatchSim.new(900 + s, 4, 3, null, {"coffres": true, "arenes": true})
		var bots := range(4).map(func(i: int) -> Bot: return Bot.new(i, s, Bot.LEVELS.keys()[i % 3]))
		var still := [0, 0, 0, 0]
		var at := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
		while sim.phase != MatchSim.Phase.OVER and sim.tick < 40000:
			sim.step(PackedInt32Array(bots.map(func(b: Bot) -> int: return b.decide(sim))))
			for i in 4:
				var w := sim.wizards[i]
				if not w.alive or sim.phase != MatchSim.Phase.PLAY or Arena.delta(at[i], w.center()).length() > 14.0:
					at[i] = w.center()
					still[i] = 0
				still[i] += 1
				worst = maxi(worst, still[i])
	check(worst < 600, "immobile au plus %.1f s" % (worst / 60.0))


## Il réagit à ce que l'écran montrait il y a `delay` ticks, jamais plus tôt.
func test_reaction_is_never_instant() -> void:
	for level: String in Bot.LEVELS:
		var quickest := 999
		for s in 40:
			var sim := MatchSim.sandbox(box(), [Vector2i(4, 16), Vector2i(24, 16)])
			var bot := Bot.new(1, s, level)
			bot.p.nerve = 0.0
			sim.wizards[1].nuisance_cd = 1000
			for i in 60:
				sim.step(PackedInt32Array([0, bot.decide(sim) & 0]))
			var t0 := sim.tick
			for i in 50:
				var m := bot.decide(sim)
				if m & Intent.PROTECT:
					quickest = mini(quickest, sim.tick - t0)
					break
				sim.step(PackedInt32Array([Intent.SPELL | Intent.RIGHT, 0]))
		check(quickest >= bot_delay(level), "%s : première parade après %d ticks" % [level, quickest])


func bot_delay(level: String) -> int:
	var p := Bot.BASE.duplicate()
	p.merge(Bot.LEVELS[level], true)
	return p.delay


func test_invisible_rival_is_not_seen() -> void:
	var sim := MatchSim.sandbox(box(), [Vector2i(4, 16), Vector2i(14, 16)])
	var bot := Bot.new(1, 1, "difficile")
	sim.wizards[0].give(sim, "skia")
	var shots := 0
	for i in 600:
		var m := bot.decide(sim)
		var far := Arena.delta(sim.wizards[0].center(), sim.wizards[1].center()).length() > Bot.SHIMMER + 30.0
		shots += int(m & Intent.SPELL != 0 and far)
		sim.step(PackedInt32Array([0, m]))
	equal(shots, 0, "aucun tir sur un joueur invisible, sauf de tout près")
