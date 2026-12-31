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


func test_hits_misses_and_combos() -> void:
	var sim := MatchSim.new(1, 2)
	var s := Stats.new(2)
	var shot := func(id: int) -> Dictionary: return {"e": "tir", "joueur": 0, "sort": id, "mortel": false}
	_read(sim, s, [shot.call(1), {"e": "impact", "sort": 1}, shot.call(2), {"e": "extinction", "joueur": 0, "sort": 2}])
	equal(s.of(0, "vide"), 2.0, "un mur, un bout de course")
	_read(sim, s, [shot.call(3), {"e": "renvoi", "joueur": 1, "sort": 3}, {"e": "impact", "sort": 3}])
	equal([s.of(0, "vide"), s.of(1, "vide")], [2.0, 0.0], "un sort renvoyé n'est raté par personne")
	_read(sim, s, [shot.call(4), {"e": "othisi", "joueur": 1, "par": 0}])
	sim.tick += Stats.COMBO
	_read(sim, s, [_death(1, 0)])
	equal([s.of(0, "au_but"), s.of(0, "enchaines")], [2.0, 1.0], "gifle puis foudre")
	_read(sim, s, [{"e": "pagos", "joueur": 1, "par": 0}])
	sim.tick += Stats.COMBO + 1
	_read(sim, s, [_death(1, 0, "ecrasement")])
	equal([s.of(0, "au_but"), s.of(0, "enchaines")], [3.0, 1.0], "trop tard, et un écrasement n'est pas un tir")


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
			"coffre_ouvert", "vols", "allies_tues", "releves", "suicides", "statues", "gele", "assomme", "esquive", "dash", "saut", "saut_mural", "rebord", "immobile", "accroupi", "chocs", "portails", "vide", "au_but", "enchaines"]:
		best[key] = 200
	best.merge({"vivant": 3600, "immobile": 3600, "accroupi": 3600}, true)
	for id: String in Badges.ALL:
		var s := best.duplicate()
		s.merge({"petard": {"mortels": 20, "tues": 0}, "elite": {"mortels": 20, "tues": 20, "ecrasements": 0}, "chair": {"morts": 20}}.get(id, {}), true)
		check(id in Badges.CONSOLATION or Badges.merit(id, s, false) >= 1.0, id + " peut être gagné")
		check(not Icons.drawings("badges").picture(id).is_invisible(), id + " est dessiné")


## Les chiffres écrits dans "regle" sont les vrais seuils : gagné pile dessus, perdu juste en dessous.
func test_badge_rules_tell_the_truth() -> void:
	var minute := {"vivant": 3600}
	# identifiant -> compteur, seuil, seuil en survie, et ce qu'il faut à côté
	var limits := {
		"serie": ["meilleure_serie", 3, 8], "rancunier": ["vengeances", 2, 2], "rafale": ["meilleure_rafale", 2, 3], "premier": ["premier", 1, 1],
		"gachette": ["tirs", 20, 20], "elite": ["tues", 2, 2, {"mortels": 4}], "petard": ["mortels", 6, 6], "mouches": ["vide", 8, 8, {"tirs": 12}], "mille": ["au_but", 6, 6, {"tirs": 12}], "doublette": ["enchaines", 2, 3], "peste": ["faibles", 4, 10], "miroir": ["renvoi", 2, 2],
		"mur": ["blocage", 4, 4], "mousse": ["protection_ratee", 7, 7], "talon": ["ecrasements", 2, 5], "paillasson": ["ecrase", 2, 2], "artificier": ["magie", 2, 5],
		"tresor": ["coffre_ouvert", 3, 3], "pickpocket": ["vols", 2, 2], "erreur": ["allies_tues", 1, 1], "ange": ["releves", 2, 2], "boomerang": ["suicides", 1, 1],
		"chair": ["morts", 5, 5], "brise": ["statues", 2, 2], "glacon": ["gele", 3, 3], "etoiles": ["assomme", 3, 3], "anguille": ["esquive", 3, 3], "courant": ["dash", 24, 24],
		"puce": ["saut", 45, 45], "gecko": ["saut_mural", 6, 6], "suspendu": ["rebord", 8, 8], "plante": ["immobile", 1800, 1800], "paquerette": ["accroupi", 432, 432],
		"tamponneuse": ["chocs", 10, 10], "voyageur": ["portails", 6, 6],
	}
	for id: String in Badges.ALL:
		if id in Badges.CONSOLATION or id == "intouchable":
			continue
		check(limits.has(id), id + " : seuil connu")
		var l: Array = limits[id]
		for survival: bool in [false, true]:
			var n: int = l[2] if survival else l[1]
			var s := minute.duplicate()
			if l.size() > 3:
				s.merge(l[3])
			s[l[0]] = n
			check(Badges.merit(id, s, survival) >= 1.0, "%s : gagné à %d" % [id, n])
			s[l[0]] = n - 1
			check(Badges.merit(id, s, survival) < 1.0, "%s : pas encore à %d" % [id, n - 1])
			if l[0] not in ["immobile", "accroupi", "tues", "mortels", "vide", "au_but"] and n > 1:
				check(str(Badges.ALL[id].regle).contains(str(n)), "%s : la règle annonce %d" % [id, n])
	# Seuls minimums, sur une vie très courte.
	for c: Array in [["gachette", "tirs", 10], ["mousse", "protection_ratee", 6], ["courant", "dash", 8], ["puce", "saut", 15]]:
		check(Badges.merit(c[0], {"vivant": 600, c[1]: c[2] - 1}, false) < 1.0, c[0] + " : minimum")
		check(str(Badges.ALL[c[0]].regle).contains("%d au minimum" % c[2]), c[0] + " : minimum annoncé")
	check(Badges.merit("intouchable", {"vivant": 1201}, false) >= 1.0 and Badges.merit("intouchable", {"vivant": 1200}, false) < 1.0, "intouchable : 20 s")
	check(Badges.merit("intouchable", {"vivant": 5000, "morts": 1}, false) < 1.0, "intouchable : sans mourir")
