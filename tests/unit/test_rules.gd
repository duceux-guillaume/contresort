extends TestCase


func test_wrap_and_delta() -> void:
	equal(Arena.wrap(Vector2(-3, 220)), Vector2(381, 4), "passage des bords")
	equal(Arena.delta(Vector2(380, 100), Vector2(4, 100)), Vector2(8, 0), "écart à travers le bord droit")
	equal(Arena.delta(Vector2(10, 2), Vector2(10, 214)), Vector2(0, -4), "écart à travers le haut")


func test_stick_gives_eight_directions() -> void:
	equal(Intent.from_stick(Vector2(0.2, 0.1)), 0, "zone morte")
	for o in 8:
		var v := Vector2.from_angle(o * PI / 4.0 + 0.2)
		var d := Intent.dir(Intent.from_stick(v))
		equal(Vector2(d).normalized().snapped(Vector2(0.1, 0.1)),
			Vector2.from_angle(o * PI / 4.0).snapped(Vector2(0.1, 0.1)), "secteur %d" % o)


func test_tuning_survives_json() -> void:
	var t := Tuning.new()
	t.run_speed = 1.2345678901
	t.dash_ticks = 13
	var back := Tuning.from_dict(JSON.parse_string(JSON.stringify(t.to_dict(), "", false, true)))
	equal(back.to_dict(), t.to_dict(), "réglages relus")
	equal(typeof(back.dash_ticks), TYPE_INT, "type entier conservé")
	check(t.to_dict().size() > 40, "tous les réglages sont exportés")


func test_lethal_cooldown_then_nuisance() -> void:
	var sim := MatchSim.sandbox(box(), [Vector2i(3, 16)])
	var t := sim.t
	check(first(run(sim, 1, {0: Intent.SPELL}), "tir").mortel, "premier tir mortel")
	equal(first(run(sim, 10, {0: 0}), "tir"), {}, "pas de tir sans appui")
	equal(first(run(sim, 1, {0: Intent.SPELL}), "tir"), {}, "délai entre deux tirs respecté")
	run(sim, t.nuisance_cooldown)
	equal(first(run(sim, 1, {0: Intent.SPELL}), "tir").get("mortel"), false, "nuisance pendant la recharge")
	var ev := run(sim, t.lethal_cooldown)
	check(not first(ev, "recharge").is_empty(), "recharge annoncée")
	equal(first(ev, "recharge").get("t"), 1 + t.lethal_cooldown, "recharge au bon tick")
	check(first(run(sim, 1, {0: Intent.SPELL}), "tir").mortel, "mortel à nouveau")


func test_holding_button_casts_once() -> void:
	var sim := MatchSim.sandbox(box(), [Vector2i(3, 16)])
	var n := 0
	for e in run(sim, 200, {0: Intent.SPELL}):
		n += int(e.e == "tir")
	equal(n, 1, "bouton maintenu = un seul tir")


## Balaye chaque instant d'appui possible : la fenêtre parfaite réelle dure 7 ticks (0,12 s).
func test_parry_window() -> void:
	var perfect := 0
	var blocks := 0
	var deaths := 0
	for press_at in range(1, 45):
		var sim := MatchSim.sandbox(box(), [Vector2i(5, 16), Vector2i(15, 16)])
		var ev := run(sim, 1, {0: Intent.SPELL | Intent.RIGHT})
		ev.append_array(run(sim, press_at))
		ev.append_array(run(sim, 1, {1: Intent.PROTECT}))
		ev.append_array(run(sim, 60))
		var by_foe := first(ev, "renvoi")
		if not by_foe.is_empty():
			perfect += 1
			check(by_foe.ecart < sim.t.parry_window, "écart dans la fenêtre")
			check(is_equal_approx(by_foe.vitesse, sim.t.lethal_speed * sim.t.reflect_boost), "renvoi plus rapide")
			equal(first(ev, "mort").get("joueur"), 0, "le renvoi tue le lanceur")
		elif not first(ev, "blocage").is_empty():
			blocks += 1
			check(sim.wizards[1].alive, "blocage = survie")
		else:
			deaths += 1
			equal(first(ev, "mort").get("joueur"), 1, "sans protection à temps = mort")
	equal(perfect, 7, "nombre de ticks parfaits")
	equal(blocks, Tuning.new().shield_ticks - Tuning.new().parry_window, "nombre de ticks de blocage simple")
	check(deaths > 5, "trop tôt ou trop tard = mort")


func test_aim_assist() -> void:
	var sim := MatchSim.sandbox(box(), [Vector2i(5, 10), Vector2i(15, 13)])
	var d := Arena.delta(sim.wizards[0].chest(), sim.wizards[1].target_point()).normalized()
	check(sim.wizards[0].aim(sim, Vector2.RIGHT).is_equal_approx(d), "vise pile le rival dans le secteur")
	equal(sim.wizards[0].aim(sim, Vector2.UP), Vector2.UP, "n'aide pas hors secteur")
	for y in range(9, 17):
		sim.arena.set_cell(10, y, true)
	equal(sim.wizards[0].aim(sim, Vector2.RIGHT), Vector2.RIGHT, "n'aide pas à travers un mur")


func test_aim_sees_far_vertical_targets() -> void:
	# Plus d'un demi-écran de haut : le trajet le plus court passe par le sol, le direct est libre.
	var sim := MatchSim.sandbox(box(), [Vector2i(5, 16), Vector2i(8, 4)])
	var wanted := Vector2.UP
	check(sim.wizards[0].aim(sim, wanted) != wanted, "vise par le trajet direct")


func test_score_and_match_end() -> void:
	var sim := MatchSim.new(4, 2, 2)
	var wins := 0
	for i in 5000:
		run(sim, 1)
		if sim.phase == MatchSim.Phase.PLAY:
			sim.wizards[1].kill(sim, 0, "test", Vector2.ZERO)
		wins += int(not first(sim.events, "fin_manche").is_empty())
		if sim.phase == MatchSim.Phase.OVER:
			break
	equal(sim.phase, MatchSim.Phase.OVER, "match terminé")
	equal(Array(sim.scores), [2, 0], "score")
	equal(wins, 2, "nombre de manches")
	equal(sim.winner, 0, "vainqueur")


func test_double_death_is_draw() -> void:
	var sim := MatchSim.new(4, 2, 2)
	run(sim, sim.t.intro_ticks + 1)
	sim.wizards[0].kill(sim, 1, "test", Vector2.ZERO)
	run(sim, 20)
	sim.wizards[1].kill(sim, 0, "test", Vector2.ZERO)
	var ev := run(sim, 60)
	equal(first(ev, "fin_manche").get("gagnant"), -1, "égalité")
	equal(Array(sim.scores), [0, 0], "aucun point")


func test_round_time_limit() -> void:
	var sim := MatchSim.new(4, 2, 2)
	sim.t.round_limit = 100
	var ev := run(sim, sim.t.intro_ticks + 110)
	check(not first(ev, "temps_ecoule").is_empty(), "temps écoulé")
	equal(first(ev, "fin_manche").get("gagnant"), -1, "égalité au temps")
