extends TestCase
## Statistiques et badges, à partir d'événements écrits à la main.


func _read(sim: MatchSim, stats: Stats, list: Array) -> void:
	sim.events.clear()
	for e: Dictionary in list:
		sim.events.append(e)
	stats.read(sim)


func _death(who: int, by: int, cause := "keravnos") -> Dictionary:
	return {"e": "mort", "joueur": who, "par": by, "cause": cause}


func test_kills_deaths_friends_and_revivals() -> void:
	var sim := MatchSim.new(1, 3, 5, null, {"regle": "equipes", "equipes": [0, 0, 1]})
	var s := Stats.new(3)
	_read(sim, s, [_death(2, 0), _death(1, 0), _death(0, 0), {"e": "retour", "joueur": 1, "par": 0}, {"e": "retour", "joueur": 2}])
	equal([s.of(0, "tues"), s.of(0, "allies_tues"), s.of(0, "morts"), s.of(0, "suicides"), s.of(0, "releves")], [1.0, 1.0, 1.0, 1.0, 1.0], "chaque chose à sa place")
	equal([s.of(1, "tues"), s.of(1, "morts"), s.of(2, "morts")], [0.0, 1.0, 1.0], "les victimes")


func test_revenge_and_series() -> void:
	var sim := MatchSim.new(1, 2)
	var s := Stats.new(2)
	_read(sim, s, [_death(0, 1)])
	_read(sim, s, [_death(1, 0), _death(1, 0)])
	equal(s.of(0, "vengeances"), 1.0, "une seule vengeance")
	equal(s.of(0, "meilleure_serie"), 2.0, "deux de suite")
	equal(s.of(1, "premier"), 1.0, "premier sang")
	equal(s.of(0, "premier"), 0.0, "un seul premier sang")


func test_wave_count_starts_over() -> void:
	var sim := MatchSim.new(1, 1, 1, null, {"mode": "survie"})
	sim.survival.spawn(sim, Rivals.ALL.keys()[0])
	var s := Stats.new(1)
	_read(sim, s, [_death(1, 0)])
	_read(sim, s, [{"e": "vague", "numero": 2}, _death(1, 0)])
	equal([s.wave[0].tues, s.players[0].tues], [1, 2], "la vague repart de zéro, pas la partie")


func test_three_different_badges_each() -> void:
	var s := Stats.new(4)
	s.players[0] = {"saut_mural": 30, "vengeances": 4, "vivant": 6000, "morts": 2, "renvoi": 6}
	s.players[1] = {"saut_mural": 12, "vivant": 6000, "morts": 9}
	for survival: bool in [false, true]:
		var got := Badges.award(s, survival)
		equal(got.size(), 4, "un lot par joueur")
		for l: Array in got:
			equal(l.size(), 3, "trois badges")
			check(l[0] != l[1] and l[1] != l[2] and l[0] != l[2], "tous différents")
		check("gecko" in got[0] and "chair" in got[1], "les plus mérités")
	equal(Badges.award(s, false), Badges.award(s, false), "toujours le même résultat")


func test_every_badge_can_be_won_and_drawn() -> void:
	var best := {}
	for key: String in ["meilleure_serie", "vengeances", "meilleure_rafale", "premier", "tirs", "faibles", "renvoi", "blocage", "protection_ratee", "ecrasements", "ecrase", "magie",
			"coffre_ouvert", "vols", "allies_tues", "releves", "suicides", "statues", "gele", "assomme", "esquive", "dash", "saut", "saut_mural", "rebord", "immobile", "accroupi", "chocs", "portails"]:
		best[key] = 200
	best.merge({"vivant": 3600, "immobile": 3600, "accroupi": 3600}, true)
	for id: String in Badges.ALL:
		var s := best.duplicate()
		s.merge({"petard": {"mortels": 20, "tues": 0}, "elite": {"mortels": 20, "tues": 20}, "chair": {"morts": 20}}.get(id, {}))
		check(id in Badges.CONSOLATION or Badges.merit(id, s, false) >= 1.0, id + " peut être gagné")
		var art := Badges.art(id)
		check(art.size() == 11 and art.all(func(l: String) -> bool: return l.length() == 11), id + " est dessiné")
