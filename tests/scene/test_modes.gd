extends TestCase
## Assommer, relever, mêlée, équipes.


func _teams(rules := {}) -> MatchSim:
	var sim := MatchSim.new(3, 4, 3, null, {"regle": "equipes", "equipes": [0, 0, 1, 1]}.merged(rules))
	run(sim, sim.t.intro_ticks + 1)
	return sim


func test_push_into_wall_knocks_out() -> void:
	var sim := MatchSim.sandbox(box(), [Vector2i(20, 16), Vector2i(28, 16)])
	sim.wizards[1].harass(sim, 0, Vector2.RIGHT)
	var ev := run(sim, 40)
	equal(first(ev, "assomme").get("contre"), "mur", "assommé contre le mur")
	check(sim.wizards[1].stun_t > 0, "encore au sol")


func test_push_off_ledge_knocks_out() -> void:
	var a := box()
	for x in range(1, 12):
		a.set_cell(x, 8, true)
	var sim := MatchSim.sandbox(a, [Vector2i(6, 7), Vector2i(10, 7)])
	sim.wizards[1].harass(sim, 0, Vector2.RIGHT)
	var ev := run(sim, 90)
	equal(first(ev, "assomme").get("contre"), "sol", "assommé par la chute")


func test_push_in_the_open_only_slides() -> void:
	var sim := MatchSim.sandbox(box(), [Vector2i(5, 16), Vector2i(10, 16)])
	var x := sim.wizards[1].x
	sim.wizards[1].harass(sim, 0, Vector2.RIGHT)
	check(first(run(sim, 90), "assomme").is_empty(), "rien ne l'arrête : pas assommé")
	var gone := sim.wizards[1].x - x
	check(gone > 24 and gone < 100, "poussé, mais à portée (%d px)" % gone)


func test_endless_fall_wakes_up() -> void:
	var a := Arena.new()   # aucun sol : l'arène boucle
	a.set_cell(30, 5, true)
	var sim := MatchSim.sandbox(a, [Vector2i(5, 5), Vector2i(10, 5)])
	var w := sim.wizards[1]
	w.on_ground = true
	w.harass(sim, 0, Vector2.RIGHT)
	check(w.stun_t > 0 and w.pushed, "projeté")
	run(sim, sim.t.fall_stun + 2)
	check(w.stun_t == 0 and not w.pushed, "il se reprend en pleine chute")


func test_ally_revives() -> void:
	var sim := _teams()
	var body := sim.wizards[1]
	body.kill(sim, 2, "keravnos", Vector2.ZERO)
	run(sim, 30)
	body = sim.wizards[1]
	sim.wizards[0].put(sim.arena, Vector2i(body.x, body.y + body.height))
	var ev := run(sim, sim.t.revive_ticks + 5)
	equal(first(ev, "retour").get("par"), 0, "relevé par son allié")
	check(sim.wizards[1].alive and sim.wizards[1].team == 0, "debout, même équipe")
	equal(sim.phase, MatchSim.Phase.PLAY, "la manche continue")


func test_no_revive_when_off() -> void:
	check(not _teams({"reanimer": false}).can_revive(), "option respectée")
	check(not MatchSim.new(1, 1, 1, null, {"mode": "survie"}).can_revive(), "seul en survie, personne ne relève")
	check(MatchSim.new(1, 2, 1, null, {"mode": "survie"}).can_revive(), "à deux, oui")


func test_team_round_goes_to_the_team() -> void:
	var sim := _teams()
	for i: int in [2, 3]:
		sim.wizards[i].kill(sim, 0, "keravnos", Vector2.ZERO)
	run(sim, sim.t.settle_ticks + 5)
	equal(Array(sim.scores).slice(0, 2), [1, 0], "un point d'équipe")
	equal(sim.winner, 0, "Soleil gagne")


func test_friendly_fire_is_optional() -> void:
	check(_teams().spares(0, 1), "les sorts traversent l'allié")
	var hot := _teams({"tir_allie": true})
	check(not hot.spares(0, 1), "tir allié : l'allié est touché")
	check(hot.allies(0, 1), "il reste un allié")


func test_melee_respawns_and_counts() -> void:
	var sim := MatchSim.new(5, 3, 2, null, {"regle": "melee"})
	run(sim, sim.t.intro_ticks + 1)
	sim.wizards[1].kill(sim, 0, "keravnos", Vector2.ZERO)
	equal(Array(sim.scores), [1, 0, 0], "une élimination, un point")
	run(sim, sim.t.respawn_ticks + 5)
	check(sim.wizards[1].alive, "de retour")
	sim.wizards[2].kill(sim, 2, "keravnos", Vector2.ZERO)
	equal(sim.scores[2], 0, "se tuer ne descend pas sous zéro")
	sim.wizards[1].kill(sim, 0, "keravnos", Vector2.ZERO)
	run(sim, sim.t.round_end_ticks + 5)
	equal(sim.phase, MatchSim.Phase.OVER, "partie finie à 2")
	equal(sim.winner, 0, "vainqueur")


func _duo(rules := {}) -> MatchSim:
	var sim := MatchSim.sandbox(box(), [Vector2i(10, 16), Vector2i(12, 16)])
	sim.options = {"regle": "equipes", "tir_allie": true, "vol_sort": true}.merged(rules, true)
	for w in sim.wizards:
		w.team = 0
	return sim


func test_bumping_an_ally_steals_his_spell() -> void:
	var sim := _duo()
	sim.wizards[1].give(sim, "echo")
	var ev := run(sim, 40, {0: Intent.RIGHT})
	equal(first(ev, "vol").get("joueur"), 0, "celui qui fonce vole")
	equal([sim.wizards[0].spell_mod(), sim.wizards[1].spell_mod()], ["echo", ""], "le sort change de main une seule fois")
	sim = _duo()
	sim.wizards[0].give(sim, "echo")
	run(sim, 40, {0: Intent.RIGHT})
	equal(sim.wizards[0].spell_mod(), "echo", "on ne perd pas son sort en bousculant")
	sim = _duo()
	for id: String in ["skia", "hermes", "phygi"]:
		sim.wizards[0].give(sim, id)
	sim.wizards[1].give(sim, "echo")
	sim.wizards[1].charges = 2
	run(sim, 40, {0: Intent.RIGHT})
	equal([sim.wizards[0].mods, sim.wizards[0].charges], [["hermes", "phygi", "echo"] as Array[String], 2], "le sort volé garde ses charges et chasse le plus ancien")
	sim = _duo()
	sim.wizards[0].give(sim, "logchi")
	sim.wizards[1].give(sim, "echo")
	run(sim, 40, {0: Intent.RIGHT})
	equal([sim.wizards[0].spell_mod(), sim.wizards[1].spell_mod()], ["echo", "logchi"], "échange si les deux en portent")


func test_no_theft_when_off_or_between_rivals() -> void:
	var sim := _duo({"vol_sort": false})
	sim.wizards[1].give(sim, "echo")
	run(sim, 40, {0: Intent.RIGHT})
	equal(sim.wizards[1].spell_mod(), "echo", "option coupée")
	sim = _duo()
	sim.wizards[1].team = 1
	sim.wizards[1].give(sim, "echo")
	run(sim, 40, {0: Intent.RIGHT})
	equal(sim.wizards[1].spell_mod(), "echo", "on ne vole pas un adversaire")


func test_ally_is_never_stomped() -> void:
	var sim := _duo()
	sim.wizards[0].put(sim.arena, Vector2i(sim.wizards[1].x, sim.wizards[1].y - 30))
	sim.wizards[0].on_ground = false
	var ev := run(sim, 40)
	check(sim.wizards[1].alive and first(ev, "mort").is_empty(), "tir allié actif, mais pas d'écrasement")


func test_survival_friendly_fire() -> void:
	var sim := MatchSim.new(3, 2, 1, null, {"mode": "survie", "tir_allie": true})
	sim.survival.spawn(sim, "novice")
	sim.survival.spawn(sim, "novice")
	check(not sim.spares(0, 1), "les joueurs peuvent se toucher")
	check(sim.spares(2, 3), "les adversaires ne se blessent pas entre eux")
	check(not MatchSim.new(1, 2, 1, null, {"mode": "survie", "reanimer": false}).can_revive(), "réanimation coupée")


func test_removed_mods_never_show_up() -> void:
	var sim := MatchSim.new(4, 2, 5, null, {"coffres": true, "sans": Mods.of_type("joueur") + ["echo"]})
	for i in 40:
		sim.chests.clear()
		sim.spawn_chest()
		check(sim.chests[0].bonus in ["ekrixi", "logchi", "triaina", "kynigos"], "bonus permis : " + sim.chests[0].bonus)
	sim.options.sans = Mods.ALL.keys()
	sim.chests.clear()
	sim.spawn_chest()
	check(sim.chests.is_empty(), "tout retiré : pas de coffre")


func test_aim_assist_strength() -> void:
	var bends := []
	for level in 4:
		var sim := MatchSim.sandbox(box(), [Vector2i(5, 16), Vector2i(20, 12)])
		sim.options = {"visee": level}
		bends.append(absf(sim.wizards[0].aim(sim, Vector2.RIGHT).angle()))
		sim.wizards[1].y -= 40
		bends.append(absf(sim.wizards[0].aim(sim, Vector2.RIGHT).angle()))
	equal(bends[0], 0.0, "aucune aide : tout droit")
	check(bends[4] > 0.1, "normale : corrige vers la cible")
	check(bends[5] == 0.0 and bends[7] > 0.1, "forte : corrige plus loin")


func test_revival_floats_in_place_and_takes_time() -> void:
	var sim := MatchSim.new(5, 2, 1, null, {"mode": "survie"})
	run(sim, sim.t.intro_ticks + 1)
	sim.wizards[1].kill(sim, 0, "test", Vector2.ZERO)
	run(sim, 60)
	var body := sim.wizards[1]
	var foot := body.foot()
	var room := sim.lift_room(body)
	body.rising = true
	var ev := run(sim, sim.t.revive_ticks - 1)
	check(not first(ev, "levitation").is_empty(), "la lévitation commence")
	check(not sim.wizards[1].alive, "pas encore debout")
	run(sim, 1)
	var w := sim.wizards[1]
	check(w.alive, "debout après %d ticks" % sim.t.revive_ticks)
	equal(w.foot().x, foot.x, "là où il est tombé")
	check(absf(w.foot().y - (foot.y - room)) <= 1.0, "il reprend vie en l'air")


func test_alone_wave_end_still_revives() -> void:
	var sim := MatchSim.new(5, 1, 1, null, {"mode": "survie"})
	run(sim, sim.t.intro_ticks + 1)
	sim.wizards[0].kill(sim, 0, "test", Vector2.ZERO)
	sim.wizards[0].rising = true
	run(sim, sim.t.revive_ticks + 2)
	check(sim.wizards[0].alive and sim.phase == MatchSim.Phase.PLAY, "mort avec le dernier adversaire : la partie continue")
