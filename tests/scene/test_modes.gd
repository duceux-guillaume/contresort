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
