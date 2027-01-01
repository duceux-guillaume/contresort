extends TestCase
## Un test robot par modificateur.


func _two(ca: Vector2i, cb: Vector2i, a: Arena = null) -> MatchSim:
	return MatchSim.sandbox(a if a else box(), [ca, cb])


func _fire(sim: MatchSim, mod: String, ticks := 60, dir := Intent.RIGHT) -> Array[Dictionary]:
	sim.wizards[0].give(sim, mod)
	var ev := run(sim, ticks, {0: Intent.SPELL | dir})
	equal(sim.wizards[0].charges, sim.t.spell_charges - 1, mod + " : une charge consommée par le tir")
	return ev


func test_catalogue() -> void:
	for kind: String in ["sort", "joueur", "arene"]:
		equal(Mods.of_type(kind).size(), 5, "5 modificateurs de type " + kind)
	for id: String in Mods.ALL:
		check(not Icons.drawings("sorts").picture(id).is_invisible(), "icône de " + id)
	for id: String in Mods.of_type("sort") + Mods.of_type("joueur") + Mods.of_type("arene"):
		check(not Icons.drawings("mini").picture(id).is_invisible(), "petite icône de " + id)
		check(ThemeDB.fallback_font.get_string_size(Mods.ALL[id].texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 6).x <= 156 or Mods.ALL[id].type == "arene", "texte trop long : " + id)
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


func test_echo_aims_at_a_rival_after_a_bounce() -> void:
	for cell: Vector2i in [Vector2i(5, 3), Vector2i(12, 8), Vector2i(3, 12)]:
		var sim := _two(Vector2i(20, 16), cell)
		sim.t.assist_cone = 0.0
		sim.t.homing_turn = 0.0
		sim.wizards[1].frozen_t = 1000
		var ev := _fire(sim, "echo", 100)   # tiré à l'opposé, contre le mur de droite
		check(not first(ev, "rebond").is_empty(), "il rebondit")
		equal(first(ev, "mort").get("joueur"), 1, "et trouve le rival en %s" % cell)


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
		sim.wizards[1].give(sim, "aigis")
		var ev := _fire(sim, mod, 40)
		check(not first(ev, "aigis_brise").is_empty(), "Aigis brisé par " + mod)
		equal(sim.wizards[1].alive, mod != "triaina", "le deuxième tir de la salve tue, pas un tir seul")


func test_protection_stops_two_shots_not_three() -> void:
	var stopped := {}
	for wait in 14:
		var sim := _two(Vector2i(5, 16), Vector2i(12, 16))
		sim.wizards[0].invuln_t = 200
		sim.wizards[0].give(sim, "triaina")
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
		sim.wizards[0].give(sim, "triaina")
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
		sim.options = {"durables": [[mod], []]}
		run(sim, 2)
		check(mod in sim.wizards[0].mods, mod + " donné")
		run(sim, 900)
		check(mod in sim.wizards[0].mods, mod + " toujours là après 15 s")
		check(sim.wizards[1].mods.is_empty(), "rien pour l'autre")


func test_skia_hides_until_cast() -> void:
	var sim := _two(Vector2i(5, 16), Vector2i(12, 16))
	var w := sim.wizards[0]
	w.give(sim, "skia")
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
		sim.wizards[0].give(sim, mod)
	var x := sim.wizards[0].x
	run(sim, 60, {0: Intent.RIGHT})
	return sim.wizards[0].x - x


func test_hermes_is_faster() -> void:
	check(_distance("hermes") > _distance("") * 1.35, "plus rapide")


func test_aigis_does_not_stop_a_stomp() -> void:
	var sim := _two(Vector2i(5, 16), Vector2i(12, 16))
	sim.wizards[1].give(sim, "aigis")
	sim.wizards[1].strike(sim, 0, "ecrasement", Vector2.ZERO)
	check(not sim.wizards[1].alive, "un écrasement passe")


func test_aigis_absorbs_exactly_one_hit() -> void:
	var sim := _two(Vector2i(5, 16), Vector2i(12, 16))
	sim.wizards[1].give(sim, "aigis")
	var ev := run(sim, 100, {0: Intent.SPELL | Intent.RIGHT})
	check(not first(ev, "aigis_brise").is_empty() and sim.wizards[1].alive, "premier coup absorbé")
	sim.wizards[0].lethal_cd = 0
	run(sim, 1)
	run(sim, 60, {0: Intent.SPELL | Intent.RIGHT})
	check(not sim.wizards[1].alive, "le second tue")


func test_spell_mod_lasts_three_shots() -> void:
	var sim := _two(Vector2i(5, 16), Vector2i(29, 3))
	sim.wizards[1].alive = false
	var w := sim.wizards[0]
	w.give(sim, "logchi")
	for left: int in [2, 1, 0]:
		w.lethal_cd = 0
		w.nuisance_cd = 0
		run(sim, 1)
		equal(first(run(sim, 1, {0: Intent.SPELL}), "tir").get("mod"), "logchi", "tir modifié")
		equal(w.charges, left, "charges restantes")
		equal(w.has("logchi"), left > 0, "perdu après le dernier tir")
		w.nuisance_cd = 0
		run(sim, 1)
		equal(first(run(sim, 1, {0: Intent.SPELL}), "tir").get("mod"), "", "un sort faible ne coûte rien")
		equal(w.charges, left, "charges intactes")
	w.lethal_cd = 0
	w.nuisance_cd = 0
	run(sim, 1)
	equal(first(run(sim, 1, {0: Intent.SPELL}), "tir").get("mod"), "", "le quatrième est un Keravnos ordinaire")


func test_at_most_three_mods_first_in_first_out() -> void:
	var sim := _two(Vector2i(5, 16), Vector2i(12, 16))
	var w := sim.wizards[0]
	for id: String in ["skia", "ekrixi", "aigis"]:
		w.give(sim, id)
	sim.events.clear()
	w.give(sim, "phygi")
	equal(w.mods, ["ekrixi", "aigis", "phygi"] as Array[String], "le plus ancien part")
	equal(first(sim.events, "bonus_chasse").get("bonus"), "skia", "événement pour l'affichage")
	w.charges = 1
	sim.events.clear()
	w.give(sim, "echo")
	equal(w.mods, ["aigis", "phygi", "echo"] as Array[String], "un sort remplace le sort")
	equal(w.charges, sim.t.spell_charges, "charges neuves")
	check(sim.events.is_empty(), "personne d'autre n'est chassé")
	w.give(sim, "aigis")
	equal(w.mods, ["phygi", "echo", "aigis"] as Array[String], "repris, il redevient le plus récent")


func test_hermes_flaps_once_per_press() -> void:
	var sim := _two(Vector2i(5, 16), Vector2i(29, 16))
	var w := sim.wizards[0]
	var top := func(mask: Callable) -> int:
		sim.respawn(0, Vector2i(5, 16))
		sim.wizards[0].on_ground = true
		sim.wizards[0].give(sim, "hermes")
		var best := 999
		for i in 120:
			run(sim, 1, {0: mask.call(i)})
			best = mini(best, sim.wizards[0].y)
		return best
	var held: int = top.call(func(_i: int) -> int: return Intent.JUMP)
	var again: int = top.call(func(i: int) -> int: return 0 if i == 20 else (Intent.JUMP if i < 24 else 0))
	var many: int = top.call(func(i: int) -> int: return Intent.JUMP if i % 16 < 8 else 0)
	sim.respawn(0, Vector2i(5, 16))
	w = sim.wizards[0]
	w.on_ground = true
	var plain := 999
	for i in 60:
		run(sim, 1, {0: Intent.JUMP})
		plain = mini(plain, w.y)
	equal(held, plain, "garder le bouton enfoncé ne donne rien de plus")
	check(again < held - 15, "un appui en l'air fait remonter (%d contre %d)" % [again, held])
	check(many < again - 30, "et on peut recommencer (%d)" % many)


func test_aigis_replaces_the_protection() -> void:
	var sim := _two(Vector2i(5, 16), Vector2i(12, 16))
	var w := sim.wizards[1]
	w.give(sim, "aigis")
	run(sim, 1, {0: Intent.SPELL | Intent.RIGHT})
	var ev := run(sim, 1, {1: Intent.PROTECT})
	check(w.shield_age < 0 and not first(ev, "protection_vaine").is_empty(), "la protection ne se lève pas")
	ev = run(sim, 40)
	check(not first(ev, "aigis_brise").is_empty() and w.alive, "Aigis absorbe le tir")
	sim = _two(Vector2i(5, 16), Vector2i(12, 16))
	w = sim.wizards[1]
	run(sim, 1, {1: Intent.PROTECT})
	check(w.shield_age >= 0, "protection levée")
	w.give(sim, "aigis")
	check(w.shield_age < 0, "baissée en recevant Aigis")
	var kept := 0
	for wait in 14:
		sim = _two(Vector2i(5, 16), Vector2i(12, 16))
		sim.wizards[1].give(sim, "aigis")
		run(sim, 1, {0: Intent.SPELL | Intent.RIGHT})
		run(sim, wait)
		run(sim, 1, {1: Intent.DASH | Intent.LEFT})
		run(sim, 40)
		kept += int(sim.wizards[1].has("aigis"))
	check(kept > 0, "un dash le préserve")


func _quake(mask: int, me: Vector2i, foe: Vector2i, a: Arena, prepare := Callable()) -> Array:
	var sim := _two(me, foe, a)
	sim.wizards[0].give(sim, "seismos")
	sim.wizards[0].lethal_cd = 100
	if prepare.is_valid():
		prepare.call(sim)
	return [sim, run(sim, 25, {0: mask | Intent.DASH})]


func test_seismos_on_walls_and_ground() -> void:
	var a := box()
	for y in range(10, 17):
		a.set_cell(12, y, true)
	var hit := _quake(Intent.RIGHT, Vector2i(9, 16), Vector2i(14, 16), a)
	var foe: Wizard = hit[0].wizards[1]
	check(not first(hit[1], "seisme").is_empty(), "l'onde part du mur")
	check(foe.alive and foe.stun_t > 0, "le rival est sonné à travers le mur, pas tué")
	equal(hit[0].wizards[0].lethal_cd, 0, "sort mortel rechargé")
	equal(hit[0].wizards[0].stun_t, 0, "le lanceur n'est pas sonné")
	hit = _quake(Intent.DOWN, Vector2i(5, 8), Vector2i(7, 16), box())
	equal(hit[1].filter(func(e: Dictionary) -> bool: return e.e == "seisme").size(), 1, "une seule onde en touchant le sol")
	check(hit[0].wizards[1].stun_t > 0 and hit[0].wizards[0].lethal_cd == 0, "sonné par le plongeon")
	hit = _quake(Intent.RIGHT, Vector2i(5, 16), Vector2i(25, 16), box())
	check(first(hit[1], "seisme").is_empty(), "un dash qui ne heurte rien n'a pas d'onde")
	hit = _quake(Intent.RIGHT, Vector2i(9, 16), Vector2i(25, 16), a)
	check(hit[0].wizards[0].lethal_cd > 0 and not first(hit[1], "seisme").is_empty(), "personne de touché : pas de recharge")
	hit = _quake(Intent.RIGHT, Vector2i(9, 16), Vector2i(14, 16), a, func(sim: MatchSim) -> void:
		sim.options = {"regle": "equipes"}
		sim.wizards[1].team = 0)
	check(hit[0].wizards[1].stun_t == 0 and hit[0].wizards[0].lethal_cd > 0, "un allié n'est ni sonné ni compté")


func test_seismos_on_the_ceiling() -> void:
	var a := box()
	for x in range(3, 12):
		a.set_cell(x, 12, true)
	var hit := _quake(Intent.UP, Vector2i(5, 16), Vector2i(7, 16), a)
	equal(hit[1].filter(func(e: Dictionary) -> bool: return e.e == "seisme").size(), 1, "une onde au plafond")
	check(first(hit[1], "seisme").pos.y < hit[0].wizards[1].y, "elle part d'en haut")
	check(first(hit[1], "souffle").get("joueur") == 1, "le voisin est soufflé")


func test_seismos_takes_bonuses_like_a_weak_spell() -> void:
	var a := box()
	for y in range(10, 17):
		a.set_cell(12, y, true)
	var hit := _quake(Intent.RIGHT, Vector2i(9, 16), Vector2i(14, 16), a, func(sim: MatchSim) -> void:
		for id: String in ["skia", "hermes", "echo"]:
			sim.wizards[1].give(sim, id))
	equal(hit[0].wizards[1].mods, ["echo"] as Array[String], "bonus de sorcier perdus, sort de coffre gardé")
	hit = _quake(Intent.RIGHT, Vector2i(9, 16), Vector2i(14, 16), a, func(sim: MatchSim) -> void:
		for id: String in ["hermes", "aigis"]:
			sim.wizards[1].give(sim, id))
	var foe: Wizard = hit[0].wizards[1]
	equal(foe.mods, ["hermes"] as Array[String], "Aigis encaisse à la place des autres")
	check(foe.stun_t == 0 and hit[0].wizards[0].lethal_cd == 0, "il n'est pas sonné, mais le lanceur recharge")
	hit = _quake(Intent.RIGHT, Vector2i(9, 16), Vector2i(14, 16), a, func(sim: MatchSim) -> void:
		sim.wizards[1].give(sim, "hermes")
		sim.wizards[1].shield_age = 0)
	check(hit[0].wizards[1].has("hermes") and hit[0].wizards[0].lethal_cd > 0, "une protection levée préserve tout")


func test_arena_change_keeps_mods_and_charges() -> void:
	var sim := MatchSim.new(3, 1, 1, null, {"mode": "survie"})
	for id: String in ["skia", "echo", "hermes"]:
		sim.wizards[0].give(sim, id)
	sim.wizards[0].charges = 1
	sim.change_arena()
	equal(sim.wizards[0].mods, ["skia", "echo", "hermes"] as Array[String], "mêmes modificateurs, même ordre")
	equal(sim.wizards[0].charges, 1, "mêmes charges")


func test_phygi_dashes_away_once() -> void:
	var sim := _two(Vector2i(5, 16), Vector2i(14, 16))
	var w := sim.wizards[1]
	w.give(sim, "phygi")
	var x := w.x
	w.strike(sim, 0, "keravnos", Vector2.RIGHT)
	check(w.alive and not w.has("phygi") and w.dash_t > 0 and w.invuln_t > 0, "le coup déclenche un dash")
	run(sim, 20)
	check(absi(w.x - x) > 20, "il s'est écarté")
	run(sim, 20)
	w.strike(sim, 0, "keravnos", Vector2.RIGHT)
	check(not w.alive, "une seule fois")


func test_phygi_needs_free_hands() -> void:
	var sim := _two(Vector2i(5, 16), Vector2i(14, 16))
	var w := sim.wizards[1]
	w.give(sim, "phygi")
	w.frozen_t = 20
	w.strike(sim, 0, "keravnos", Vector2.RIGHT)
	check(not w.alive, "gelé, il ne peut pas esquiver")


func test_weak_spell_takes_bonuses() -> void:
	for mod: String in ["skia", "hermes", "seismos", "phygi"]:
		var sim := _two(Vector2i(5, 16), Vector2i(14, 16))
		var w := sim.wizards[1]
		w.give(sim, mod)
		run(sim, 1500)
		check(mod in w.mods, mod + " ne s'use pas avec le temps")
		w.harass(sim, 0, Vector2.RIGHT)
		check(not mod in w.mods, mod + " perdu sur un sort faible")
		check(not first(sim.events, "bonus_perdu").is_empty(), "événement pour l'affichage")


func test_weak_spell_breaks_aigis() -> void:
	var sim := _two(Vector2i(5, 16), Vector2i(14, 16))
	var w := sim.wizards[1]
	w.give(sim, "aigis")
	w.give(sim, "hermes")
	w.harass(sim, 0, Vector2.RIGHT)
	check(not w.has("aigis") and w.has("hermes") and w.stun_t == 0, "Aigis encaisse et protège le reste")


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
	check(sim.wizards[0].has("aigis") and sim.chests.is_empty(), "bonus reçu, coffre disparu")
	sim.wizards[0].give(sim, "echo")
	sim.wizards[0].give(sim, "logchi")
	equal(sim.wizards[0].spell_mod(), "logchi", "un seul modificateur de sort")


func test_options_off_means_no_bonus() -> void:
	var sim := MatchSim.new(3, 2)
	for i in 900:
		run(sim, 1)
	check(sim.chests.is_empty() and sim.arena_mod == "", "options coupées")
