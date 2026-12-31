extends TestCase
## Un test robot par modificateur.


func _two(ca: Vector2i, cb: Vector2i, a: Arena = null) -> MatchSim:
	return MatchSim.sandbox(a if a else box(), [ca, cb])


func _fire(sim: MatchSim, mod: String, ticks := 60, dir := Intent.RIGHT) -> Array[Dictionary]:
	sim.wizards[0].give(mod)
	var ev := run(sim, ticks, {0: Intent.SPELL | dir})
	equal(sim.wizards[0].spell_mod, "", mod + " consommé par le tir")
	return ev


func test_catalogue() -> void:
	for kind: String in ["sort", "joueur", "arene"]:
		equal(Mods.of_type(kind).size(), 5, "5 modificateurs de type " + kind)
	for id: String in Mods.ALL:
		check(not Icons.drawings("sorts").picture(id).is_invisible(), "icône de " + id)
	for id: String in Mods.of_type("sort") + Mods.of_type("joueur") + Mods.of_type("arene"):
		check(not Icons.drawings("mini").picture(id).is_invisible(), "petite icône de " + id)
	for id: String in Icons.SPELL_COLORS:
		check(not Icons.drawings("sorts").picture(id).is_invisible(), "icône de " + id)
	for sheet: String in Icons.DRAWINGS:
		equal(Icons.drawings(sheet).size, Vector2i.ONE * (7 if sheet == "mini" else 11), "taille de " + sheet)


func test_ekrixi_kills_around_impact_and_lifts_caster() -> void:
	var sim := _two(Vector2i(20, 16), Vector2i(29, 16))
	sim.wizards[1].y -= 24   # hors de la ligne de tir, mais dans le souffle
	sim.wizards[1].frozen_t = 100
	sim.t.assist_cone = 0.0
	sim.t.homing_turn = 0.0
	var ev := _fire(sim, "ekrixi", 25)
	check(not first(ev, "explosion").is_empty(), "explosion au mur")
	equal(first(ev, "mort").get("cause"), "ekrixi", "tué par le souffle")
	sim = _two(Vector2i(28, 16), Vector2i(3, 16))
	ev = _fire(sim, "ekrixi", 20)
	check(first(ev, "mort").is_empty() and sim.wizards[0].alive, "le lanceur survit à son souffle")
	check(not first(ev, "souffle").is_empty(), "et il est projeté")


func test_logchi_crosses_one_wall() -> void:
	for walls: int in [1, 2]:
		var a := box()
		for k: int in walls:
			for y in range(1, 17):
				a.set_cell(9 + k * 4, y, true)
		var sim := _two(Vector2i(5, 16), Vector2i(20, 16), a)
		_fire(sim, "logchi")
		equal(sim.wizards[1].alive, walls == 2, "%d mur(s)" % walls)


func test_echo_bounces_three_times() -> void:
	var sim := _two(Vector2i(5, 8), Vector2i(5, 8))
	sim.wizards[1].alive = false
	sim.wizards[0].invuln_t = 1000
	var n := 0
	for e in _fire(sim, "echo", 129, Intent.RIGHT | Intent.UP):
		n += int(e.e == "rebond")
	equal(n, 3, "rebonds")


func test_triaina_three_shots_in_a_row() -> void:
	var sim := _two(Vector2i(4, 16), Vector2i(28, 16))
	var ev := _fire(sim, "triaina", 1 + 2 * sim.t.triaina_gap)
	equal(sim.spells.size(), 3, "3 sorts")
	equal(ev.filter(func(e: Dictionary) -> bool: return e.e == "salve").size(), 2, "deux tirs suivent le premier")
	for s in sim.spells:
		check(absf(s.dir.angle_to(sim.spells[0].dir)) < 0.05, "même direction")
	run(sim, 60)
	check(not sim.wizards[1].alive, "longue portée")


func test_triaina_pierces_aigis() -> void:
	for mod: String in ["triaina", "logchi"]:
		var sim := _two(Vector2i(5, 16), Vector2i(12, 16))
		sim.wizards[1].give("aigis")
		var ev := _fire(sim, mod, 40)
		check(not first(ev, "aigis_brise").is_empty(), "Aigis brisé par " + mod)
		equal(sim.wizards[1].alive, mod != "triaina", "le deuxième tir de la salve tue, pas un tir seul")


func test_protection_stops_two_shots_not_three() -> void:
	var stopped := {}
	for wait in 14:
		var sim := _two(Vector2i(5, 16), Vector2i(12, 16))
		sim.wizards[0].invuln_t = 200
		sim.wizards[0].give("triaina")
		run(sim, 1, {0: Intent.SPELL | Intent.RIGHT})
		run(sim, wait)
		var ev := run(sim, 1, {1: Intent.PROTECT})
		ev.append_array(run(sim, 50))
		for how: String in ["blocage", "renvoi"]:
			if not first(ev, how).is_empty():
				stopped[how] = true
				check(not sim.wizards[1].alive, "%s à %d ticks : le troisième tir passe" % [how, wait])
		check(first(ev, "collision").is_empty(), "la salve ne se heurte pas elle-même")
	equal(stopped.size(), 2, "blocage et renvoi essayés")


func test_dash_escapes_the_salvo() -> void:
	var safe := 0
	for wait in 14:
		var sim := _two(Vector2i(5, 16), Vector2i(12, 16))
		sim.wizards[0].give("triaina")
		run(sim, 1, {0: Intent.SPELL | Intent.RIGHT})
		run(sim, wait)
		run(sim, 1, {1: Intent.DASH | Intent.LEFT})
		run(sim, 50)
		safe += int(sim.wizards[1].alive)
	check(safe >= 2 and safe < 14, "un dash bien placé traverse les trois tirs (%d instants sur 14)" % safe)


func test_ekrixi_wave_pushes_through_walls() -> void:
	var a := box()
	for y in range(10, 17):
		a.set_cell(12, y, true)
	var sim := _two(Vector2i(9, 16), Vector2i(14, 16), a)
	var ev := _fire(sim, "ekrixi", 12)
	var hit := ev.filter(func(e: Dictionary) -> bool: return e.e == "souffle").map(func(e: Dictionary) -> int: return e.joueur)
	hit.sort()
	equal(hit, [0, 1], "l'onde touche le lanceur et l'autre côté du mur")
	check(sim.wizards[1].alive and sim.wizards[1].stun_t > 0 and sim.wizards[1].vx > 1.0, "repoussé et sonné, pas tué")
	check(sim.wizards[0].vx < -1.0, "le lanceur recule aussi")


func test_kynigos_hunts() -> void:
	var sim := _two(Vector2i(5, 16), Vector2i(20, 5))
	sim.wizards[1].frozen_t = 1000
	sim.t.assist_cone = 0.0
	_fire(sim, "kynigos", 200)
	check(not sim.wizards[1].alive, "retrouve sa cible hors de l'axe")


func test_kynigos_goes_around_walls() -> void:
	var a := box()
	for y in range(4, 17):   # un long mur, ouvert seulement tout en haut
		a.set_cell(14, y, true)
		a.set_cell(15, y, true)
	var sim := _two(Vector2i(6, 16), Vector2i(22, 16), a)
	sim.wizards[1].frozen_t = 1000
	var ev := _fire(sim, "kynigos", sim.t.kynigos_life)
	equal(first(ev, "mort").get("cause"), "kynigos", "contourne le mur et touche")


func test_spells_fade_out() -> void:
	var sim := _two(Vector2i(4, 16), Vector2i(29, 16))
	sim.wizards[1].alive = false
	sim.t.lethal_life = 20
	var e := first(_fire(sim, "logchi"), "extinction")
	check(e.has("dir") and e.mortel and e.joueur == 0, "dissipation décrite pour l'affichage")


func test_permanent_bonuses() -> void:
	for mod in Bench.ids():
		if mod == "":
			continue
		var sim := _two(Vector2i(5, 16), Vector2i(25, 16))
		sim.options = {"durables": [mod, ""]}
		run(sim, 2)
		check(mod in sim.wizards[0].bonuses(), mod + " donné")
		run(sim, 900)
		check(mod in sim.wizards[0].bonuses(), mod + " toujours là après 15 s")
		check(sim.wizards[1].bonuses().is_empty(), "rien pour l'autre")


func test_skia_hides_until_cast() -> void:
	var sim := _two(Vector2i(5, 16), Vector2i(12, 16))
	var w := sim.wizards[0]
	w.give("skia")
	check(not w.is_visible(), "invisible")
	equal(sim.wizards[1].aim(sim, Vector2(-0.95, -0.3).normalized()), Vector2(-0.95, -0.3).normalized(), "pas d'aide à la visée sur un invisible")
	run(sim, 2, {0: Intent.SPELL | Intent.LEFT})
	check(w.is_visible(), "révélé en tirant")
	run(sim, sim.t.skia_reveal + 1)
	check(not w.is_visible(), "de nouveau invisible")


func _distance(mod: String) -> int:
	var sim := _two(Vector2i(3, 16), Vector2i(29, 3))
	sim.wizards[1].alive = false
	if mod != "":
		sim.wizards[0].give(mod)
	var x := sim.wizards[0].x
	run(sim, 60, {0: Intent.RIGHT})
	return sim.wizards[0].x - x


func test_hermes_is_faster() -> void:
	check(_distance("hermes") > _distance("") * 1.35, "plus rapide")


func test_aigis_does_not_stop_a_stomp() -> void:
	var sim := _two(Vector2i(5, 16), Vector2i(12, 16))
	sim.wizards[1].give("aigis")
	sim.wizards[1].strike(sim, 0, "ecrasement", Vector2.ZERO)
	check(not sim.wizards[1].alive, "un écrasement passe")


func test_aigis_absorbs_exactly_one_hit() -> void:
	var sim := _two(Vector2i(5, 16), Vector2i(12, 16))
	sim.wizards[1].give("aigis")
	var ev := run(sim, 100, {0: Intent.SPELL | Intent.RIGHT})
	check(not first(ev, "aigis_brise").is_empty() and sim.wizards[1].alive, "premier coup absorbé")
	sim.wizards[0].lethal_cd = 0
	run(sim, 1)
	run(sim, 60, {0: Intent.SPELL | Intent.RIGHT})
	check(not sim.wizards[1].alive, "le second tue")


func test_ikaros_flies() -> void:
	var sim := _two(Vector2i(5, 16), Vector2i(29, 16))
	sim.wizards[0].give("ikaros")
	run(sim, 100, {0: Intent.JUMP})
	check(sim.wizards[0].y < 30, "vole jusqu'au plafond (y=%d)" % sim.wizards[0].y)


func test_phygi_dashes_away_once() -> void:
	var sim := _two(Vector2i(5, 16), Vector2i(14, 16))
	var w := sim.wizards[1]
	w.give("phygi")
	var x := w.x
	w.strike(sim, 0, "keravnos", Vector2.RIGHT)
	check(w.alive and not w.phygi and w.dash_t > 0 and w.invuln_t > 0, "le coup déclenche un dash")
	run(sim, 20)
	check(absi(w.x - x) > 20, "il s'est écarté")
	run(sim, 20)
	w.strike(sim, 0, "keravnos", Vector2.RIGHT)
	check(not w.alive, "une seule fois")


func test_phygi_needs_free_hands() -> void:
	var sim := _two(Vector2i(5, 16), Vector2i(14, 16))
	var w := sim.wizards[1]
	w.give("phygi")
	w.frozen_t = 20
	w.strike(sim, 0, "keravnos", Vector2.RIGHT)
	check(not w.alive, "gelé, il ne peut pas esquiver")


func test_weak_spell_takes_bonuses() -> void:
	for mod: String in ["skia", "hermes", "ikaros"]:
		var sim := _two(Vector2i(5, 16), Vector2i(14, 16))
		var w := sim.wizards[1]
		w.give(mod)
		run(sim, 1500)
		check(mod in w.bonuses(), mod + " ne s'use pas avec le temps")
		w.harass(sim, 0, Vector2.RIGHT)
		check(not mod in w.bonuses(), mod + " perdu sur un sort faible")
		check(not first(sim.events, "bonus_perdu").is_empty(), "événement pour l'affichage")


func test_weak_spell_breaks_aigis() -> void:
	var sim := _two(Vector2i(5, 16), Vector2i(14, 16))
	var w := sim.wizards[1]
	w.give("aigis")
	w.give("hermes")
	w.harass(sim, 0, Vector2.RIGHT)
	check(not w.aigis and w.hermes and w.stun_t == 0, "Aigis encaisse et protège le reste")


func test_selene_jumps_higher() -> void:
	var tops := []
	for mod: String in ["", "selene"]:
		var sim := _two(Vector2i(5, 16), Vector2i(29, 16))
		sim.set_arena_mod(mod)
		var top := 999
		for i in 60:
			run(sim, 1, {0: Intent.JUMP})
			top = mini(top, sim.wizards[0].y)
		tops.append(top)
	check(tops[1] < tops[0] - 30, "saut plus haut")


func test_aiolos_bends_spells() -> void:
	var sim := _two(Vector2i(5, 16), Vector2i(29, 3))
	sim.wizards[1].alive = false
	sim.set_arena_mod("aiolos")
	run(sim, 20, {0: Intent.SPELL | Intent.UP})
	check(absf(sim.spells[0].pos.x - sim.wizards[0].center().x) > 10.0, "sort dévié")


func test_hekate_moves_players_and_spells() -> void:
	var sim := _two(Vector2i(5, 16), Vector2i(29, 16))
	sim.wizards[1].alive = false
	sim.set_arena_mod("hekate")
	equal(sim.portals.size(), 2, "deux portails")
	sim.portals = [Vector2(120, 197), Vector2(300, 100)]
	var ev := run(sim, 60, {0: Intent.SPELL | Intent.RIGHT})
	var kinds := ev.filter(func(e: Dictionary) -> bool: return e.e == "portail")
	equal(kinds.size(), 2, "le sort puis le mage passent")
	check(sim.wizards[0].x > 250, "le mage est ressorti de l'autre côté")


func test_chronos_slows_time() -> void:
	var sim := MatchSim.new(3, 2)
	sim.set_arena_mod("chronos")
	var rates := {}
	for i in 600:
		run(sim, 1)
		rates[sim.time_rate()] = true
	equal(rates.size(), 2, "alternance de vitesse normale et de ralenti")


func test_nyx_is_only_visual() -> void:
	var sim := MatchSim.new(3, 2)
	sim.set_arena_mod("nyx")
	equal(sim.gravity(), sim.t.gravity, "gravité inchangée")
	equal(sim.wind(), 0.0, "pas de vent")


func test_chest_gives_bonus_and_death_removes_it() -> void:
	var sim := _two(Vector2i(5, 16), Vector2i(29, 16))
	sim.chests.append(Chest.new(Vector2i(8, 16), "aigis"))
	var ev := run(sim, 40, {0: Intent.RIGHT})
	equal(first(ev, "coffre_ouvert").get("bonus"), "aigis", "coffre ouvert")
	check(sim.wizards[0].aigis and sim.chests.is_empty(), "bonus reçu, coffre disparu")
	sim.wizards[0].give("echo")
	sim.wizards[0].give("logchi")
	equal(sim.wizards[0].spell_mod, "logchi", "un seul modificateur de sort")


func test_options_off_means_no_bonus() -> void:
	var sim := MatchSim.new(3, 2)
	for i in 900:
		run(sim, 1)
	check(sim.chests.is_empty() and sim.arena_mod == "", "options coupées")


func test_weak_spell_takes_phygi() -> void:
	var sim := MatchSim.new(1, 2)
	var w := sim.wizards[0]
	w.give("phygi")
	w._lose_bonuses(sim, 1)
	check(not w.phygi, "Phygi perdu sur un sort faible")
