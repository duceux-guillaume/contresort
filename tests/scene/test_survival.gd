extends TestCase
## Règles de la survie : créatures, alliés, vagues.


func _arena(kind: String, players := 1, foe_cell := Vector2i(14, 16)) -> MatchSim:
	var cells := []
	for i in players:
		cells.append(Vector2i(5 + i * 3, 16))
	var sim := MatchSim.sandbox(box(), cells)
	sim.kills.resize(players)
	sim.survival = Survival.new()
	var f := Foe.new(kind)
	f.id = 1
	f.spawn_t = 0
	f.place(foe_cell)
	f.on_ground = not f.flies()
	sim.foes.append(f)
	return sim


func test_every_foe_kills_an_idle_player() -> void:
	for kind: String in Foe.KINDS:
		var sim := _arena(kind)
		var ev: Array[Dictionary] = []
		for i in 3000:
			ev.append_array(run(sim, 1))
			if not sim.wizards[0].alive:
				break
		check(not sim.wizards[0].alive, kind + " finit par tuer un joueur immobile")
		check(first(ev, "mort").get("par", 0) < 0, kind + " est bien l'auteur")


func test_spell_and_stomp_kill() -> void:
	for kind: String in ["pontiki", "nychterida", "magissa", "fantasma"]:
		var sim := _arena(kind, 1, Vector2i(9, 16))
		var ev := run(sim, 40, {0: Intent.SPELL | Intent.RIGHT})
		equal(first(ev, "ennemi_mort").get("par"), 0, kind + " tué d'un Keravnos")
		equal(sim.kills[0], 1, "victime comptée")
	var sim := _arena("magissa", 1, Vector2i(5, 16))
	sim.foes[0].stun_t = 100
	sim.wizards[0].y = 100
	var ev := run(sim, 60)
	equal(first(ev, "ennemi_mort").get("cause"), "ecrasement", "écrasement")
	check(sim.wizards[0].alive, "l'écraseur survit")


func test_nuisance_on_foes() -> void:
	var sim := _arena("nychterida", 1, Vector2i(9, 16))
	sim.wizards[0].lethal_cd = 1000
	var ev := run(sim, 20, {0: Intent.SPELL | Intent.RIGHT})
	check(not first(ev, "pagos").is_empty(), "chauve-souris figée")
	ev = run(sim, 60, {0: Intent.RIGHT})
	equal(first(ev, "ennemi_mort").get("cause"), "statue", "brisée au toucher, sans danger")
	check(sim.wizards[0].alive, "le joueur est indemne")
	sim = _arena("pontiki", 1, Vector2i(9, 16))
	sim.wizards[0].lethal_cd = 1000
	var f := sim.foes[0]
	ev = run(sim, 25, {0: Intent.SPELL | Intent.RIGHT})
	check(not first(ev, "othisi").is_empty() and f.stun_t > 0, "rat repoussé et sonné")
	check(not f.harmful(), "sonné, il est inoffensif")


func test_witch_bolt_can_be_returned() -> void:
	var sim := _arena("magissa", 1, Vector2i(16, 16))
	var ev: Array[Dictionary] = []
	for i in 600:
		var mask := 0
		for s in sim.spells:
			if s.owner < 0 and Arena.delta(s.pos, sim.wizards[0].center()).length() < s.speed * 3.0 + 16.0:
				mask = Intent.PROTECT
		ev.append_array(run(sim, 1, {0: mask}))
	check(first(ev, "renvoi").get("de", 0) < 0, "sort de sorcière renvoyé")
	equal(first(ev, "ennemi_mort").get("par"), 0, "elle meurt de son propre sort")
	check(sim.wizards[0].alive, "le joueur survit")


func test_shield_repels_foe() -> void:
	var sim := _arena("pontiki", 1, Vector2i(9, 16))
	sim.foes[0].facing = -1
	var ev: Array[Dictionary] = []
	for i in 120:
		var close := sim.foes.size() > 0 and Arena.delta(sim.foes[0].center(), sim.wizards[0].center()).length() < 26.0
		ev.append_array(run(sim, 1, {0: Intent.PROTECT if close else 0}))
	check(not first(ev, "contre").is_empty(), "contact contré au bouclier")
	check(sim.wizards[0].alive, "le joueur survit")


func test_allies_do_not_hurt_each_other() -> void:
	var sim := _arena("pontiki", 2)
	sim.foes.clear()
	run(sim, 60, {0: Intent.SPELL | Intent.RIGHT})
	check(sim.wizards[1].alive, "le sort traverse l'allié")
	sim.wizards[0].x = sim.wizards[1].x
	sim.wizards[0].y = 120
	run(sim, 60)
	check(sim.wizards[1].alive, "la tête d'un allié sert de tremplin")
	equal(sim.lethal_cooldown(), sim.t.lethal_cooldown / 2, "recharge deux fois plus rapide")


func test_waves_grow_and_boss_returns() -> void:
	var rng := RandomNumberGenerator.new()
	for players in range(1, 5):
		var kinds := {}
		for n in range(1, 21):
			var w := Survival.compose(n, players, rng)
			check(not w.is_empty(), "vague non vide")
			equal(w.count("kerveros"), int(n % 5 == 0), "chef toutes les 5 vagues")
			for k in w:
				kinds[k] = true
				check(Foe.KINDS[k].des <= n, "%s pas avant la vague %d" % [k, Foe.KINDS[k].des])
		equal(kinds.size(), Foe.KINDS.size(), "tout le bestiaire apparaît")
	check(Survival.compose(9, 4, rng).size() > Survival.compose(9, 1, rng).size(), "plus de joueurs, plus de créatures")


func test_wave_clear_revives_and_changes_arena() -> void:
	var sim := MatchSim.new(5, 2, 1, null, {"mode": "survie"})
	var arenas := {}
	var back := 0
	for i in 12000:
		run(sim, 1)
		for w in sim.wizards:
			w.invuln_t = 5   # on ne teste que le déroulé
		if sim.survival.wave > 0 and sim.wizards[1].alive and sim.survival.queue.size() == 1:
			sim.wizards[1].kill(sim, -2, "test", Vector2.ZERO)
		for f in sim.foes.duplicate():
			if f.spawn_t == 0:
				f.hurt_t = 0
				f.hurt(sim, 0, 99, "test")
		back += int(not first(sim.events, "retour").is_empty())
		arenas[hash(sim.arena.cells)] = true
		if sim.survival.wave >= 7:
			break
	check(sim.survival.wave >= 7, "les vagues s'enchaînent (%d)" % sim.survival.wave)
	equal(arenas.size(), 3, "nouvelle arène toutes les 3 vagues")
	check(back >= 3, "les morts reviennent à la vague suivante (%d)" % back)
