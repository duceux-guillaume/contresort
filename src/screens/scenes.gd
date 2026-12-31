class_name Scenes
## Petites scènes jouées en boucle par l'écran « Effets et décors ».
## Ce sont de vraies parties : l'effet apparaît exactement là où il apparaît en jeu.
##
## nom, texte ; places : cases des mages ; murs, vide : rectangles de cases ; touches : [mage, début, fin, commandes] ;
## regle(sim) : réglages de départ ; a : {tick: action(sim)} ; duree, en ticks ; decors : [genre, position, variante] ;
## voir : événements qui doivent se produire (vérifié par les tests).

const KINDS := ["Modificateurs", "Effets", "Tuiles", "Décors", "Arènes"]
const ZOOMS := [2, 2, 3, 3, 1]     ## zoom de départ de chaque catégorie
const ARENAS := 40
const FOCUS := [Vector2(198, 118), Vector2(198, 118), Vector2(198, 146), Vector2(198, 122), Vector2(192, 108)]   ## point centré
const FLOOR := 12                  ## rangée du sol
const L := Intent.LEFT
const R := Intent.RIGHT
const U := Intent.UP
const D := Intent.DOWN
const JUMP := Intent.JUMP
const DASH := Intent.DASH
const SPELL := Intent.SPELL
const GUARD := Intent.PROTECT
## Aller et retour devant ce qu'on examine.
const STROLL := [[0, 20, 80, R], [0, 110, 170, L]]


static func all(kind: String) -> Array[Dictionary]:
	match kind:
		"Modificateurs": return _mods()
		"Effets": return _effects()
		"Tuiles": return _tiles()
		"Décors": return _props()
	var out: Array[Dictionary] = []
	for i in ARENAS:
		out.append({"nom": "Arène %d" % (i + 1), "graine": i + 1, "duree": 600})
	return out


static func arena(scene: Dictionary) -> Arena:
	if scene.has("graine"):
		return ArenaGen.generate(scene.graine, true)
	var a := Arena.new()
	_fill(a, Rect2i(3, FLOOR, 26, 2), true)
	_fill(a, Rect2i(0, 16, 32, 1), true)
	for r: Rect2i in scene.get("vide", []):
		_fill(a, r, false)
	for r: Rect2i in scene.get("murs", []):
		_fill(a, r, true)
	for k: Array in scene.get("tuiles", []):   # [rectangle, matière]
		_fill(a, k[0], true)
		for y in range(k[0].position.y, k[0].end.y):
			for x in range(k[0].position.x, k[0].end.x):
				a.set_kind(x, y, k[1])
	a.spawns = [Vector2i(5, 11), Vector2i(8, 11), Vector2i(23, 11), Vector2i(26, 11)]
	return a


static func _fill(a: Arena, r: Rect2i, solid: bool) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			a.set_cell(x, y, solid)


## with_mage : faux pour voir le lieu seul.
static func build(scene: Dictionary, with_mage := true) -> MatchSim:
	var a := arena(scene)
	var cells: Array = scene.get("places", [a.spawns[0] if scene.has("graine") else Vector2i(12, 11)])
	var sim := MatchSim.sandbox(a, cells if with_mage else [Vector2i(4, 11)])
	sim.points_to_win = 0   # pas de score à l'écran
	if with_mage and scene.has("regle"):
		(scene.regle as Callable).call(sim)
	sim.events.clear()
	return sim


static func masks(scene: Dictionary, sim: MatchSim, tick: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(sim.players)
	for k: Array in scene.get("touches", []):
		if k[0] < out.size() and tick >= k[1] and tick < k[2]:
			out[k[0]] |= k[3]
	return out


## Un tick. Les actions prévues passent après la simulation, pour que l'affichage reçoive leurs événements.
static func step(scene: Dictionary, sim: MatchSim, tick: int, with_mage := true) -> void:
	var still := PackedInt32Array()
	still.resize(sim.players)
	sim.step(masks(scene, sim, tick) if with_mage else still)
	var acts: Dictionary = scene.get("a", {})
	if with_mage and acts.has(tick):
		(acts[tick] as Callable).call(sim)


# --- Modificateurs ---

static func _mods() -> Array[Dictionary]:
	var give := func(id: String, who := 0) -> Callable: return func(s: MatchSim) -> void: s.wizards[who].give(s, id)
	var weather := func(id: String) -> Callable: return func(s: MatchSim) -> void: s.set_arena_mod(id)
	var duel := [Vector2i(12, 11), Vector2i(19, 11)]
	var plays := {
		"ekrixi": {"places": duel, "touches": [[0, 50, 52, SPELL]], "voir": ["tir", "explosion", "mort"]},
		"logchi": {"places": duel, "murs": [Rect2i(15, 8, 2, 4)], "touches": [[0, 50, 52, SPELL]], "voir": ["tir", "mort"]},
		"echo": {"murs": [Rect2i(21, 5, 2, 7), Rect2i(11, 5, 10, 1)], "touches": [[0, 50, 52, SPELL | R | U]], "voir": ["tir", "rebond"]},
		"triaina": {"murs": [Rect2i(21, 7, 2, 5)], "touches": [[0, 50, 52, SPELL]], "voir": ["tir", "salve", "impact"]},
		"kynigos": {"places": duel, "murs": [Rect2i(15, 8, 2, 4)], "touches": [[0, 50, 52, SPELL]], "duree": 260, "voir": ["tir", "mort"]},
		"skia": {"murs": [Rect2i(22, 7, 2, 5)], "touches": STROLL + [[0, 60, 62, SPELL]], "duree": 240, "voir": ["tir"]},
		"hermes": {"touches": [[0, 20, 74, R], [0, 30, 40, JUMP], [0, 52, 54, JUMP], [0, 66, 68, JUMP], [0, 110, 150, L]], "voir": ["saut", "battement"]},
		"aigis": {"places": duel, "touches": [[1, 50, 52, SPELL]], "voir": ["tir", "aigis_brise"]},
		"seismos": {"places": [Vector2i(17, 11), Vector2i(19, 11)], "murs": [Rect2i(21, 7, 2, 5)], "touches": [[0, 50, 52, DASH | R]], "voir": ["dash", "seisme", "souffle"]},
		"phygi": {"places": duel, "touches": [[1, 50, 52, SPELL]], "voir": ["tir", "evasion"]},
		"nyx": {"murs": [Rect2i(22, 7, 2, 5)], "touches": STROLL + [[0, 95, 97, SPELL]], "duree": 240, "voir": ["tir"]},
		"selene": {"touches": [[0, 30, 90, JUMP | R]], "voir": ["saut"]},
		"aiolos": {"touches": [[0, 50, 52, SPELL | U]], "voir": ["tir"]},
		"hekate": {"touches": [[0, 40, 90, R]], "voir": ["portail"]},
		"chronos": {"murs": [Rect2i(22, 7, 2, 5)], "touches": STROLL + [[0, 95, 97, SPELL]], "duree": 240, "voir": ["tir"]},
	}
	var out: Array[Dictionary] = []
	for id: String in Mods.ALL:
		var scene: Dictionary = {"nom": Mods.ALL[id].nom, "texte": Mods.ALL[id].texte, "duree": 200}
		scene.merge(plays[id], true)
		match id:
			"hekate":
				scene.regle = func(s: MatchSim) -> void:
					s.arena_mod = "hekate"
					s.portals = [Vector2(174, 132), Vector2(234, 132)] as Array[Vector2]
			"chronos":
				scene.regle = func(s: MatchSim) -> void:
					s.arena_mod = "chronos"
					s.phase_t = s.t.chronos_period - s.t.chronos_ticks - 40
			_:
				scene.regle = weather.call(id) if Mods.ALL[id].type == "arene" else give.call(id)
		out.append(scene)
	return out


# --- Effets ---

static func _effects() -> Array[Dictionary]:
	var duel := [Vector2i(12, 11), Vector2i(19, 11)]
	var wall := [Rect2i(21, 7, 2, 5)]
	var shot := [[0, 50, 52, SPELL]]
	var weak := func(s: MatchSim) -> void: s.wizards[0].lethal_cd = 400
	var team := func(s: MatchSim) -> void:
		s.options = {"regle": "equipes", "vol_sort": true}
		s.wizards[1].team = 0
	var fall := func(s: MatchSim) -> void: s.wizards[1].kill(s, 0, "test", Vector2.ZERO)
	var out: Array[Dictionary] = [
		{"nom": "Saut et réception", "touches": [[0, 30, 50, JUMP]], "voir": ["saut", "atterrit"]},
		{"nom": "Saut mural", "places": [Vector2i(18, 11)], "murs": [Rect2i(21, 4, 2, 8)], "touches": [[0, 30, 62, R], [0, 40, 52, JUMP], [0, 58, 72, JUMP]], "voir": ["saut_mural"]},
		{"nom": "Rebord", "places": [Vector2i(16, 11)], "murs": [Rect2i(19, 8, 3, 4)], "touches": [[0, 30, 100, R], [0, 40, 62, JUMP]], "voir": ["rebord"]},
		{"nom": "Dash", "touches": [[0, 30, 32, DASH | R]], "voir": ["dash"]},
		{"nom": "Glissade", "touches": [[0, 20, 60, D], [0, 30, 32, DASH]], "voir": ["dash"]},
		{"nom": "Plongeon", "places": [Vector2i(16, 5)], "touches": [[0, 10, 40, D], [0, 10, 12, DASH]], "voir": ["dash", "plongeon"]},
		{"nom": "Keravnos : départ, vol, impact", "murs": wall, "touches": shot, "voir": ["tir", "impact"]},
		{"nom": "Keravnos : fin de portée", "touches": shot, "regle": func(s: MatchSim) -> void: s.t.lethal_life = 14, "voir": ["tir", "extinction"]},
		{"nom": "Recharge", "regle": func(s: MatchSim) -> void: s.wizards[0].lethal_cd = 60, "voir": ["recharge"]},
		{"nom": "Mort", "places": duel, "touches": shot, "voir": ["mort"]},
		{"nom": "Collision de Keravnos", "places": duel, "touches": shot + [[1, 50, 52, SPELL]], "voir": ["collision"]},
		{"nom": "Othisi : repoussé et sonné", "places": [Vector2i(12, 11), Vector2i(16, 11)], "touches": shot, "regle": weak, "voir": ["othisi"]},
		{"nom": "Assommé contre un mur", "places": duel, "murs": wall, "touches": shot, "regle": weak, "voir": ["othisi", "assomme"]},
		{"nom": "Pagos : statue de glace", "places": duel, "touches": [[0, 46, 48, SPELL], [1, 30, 50, JUMP]], "regle": weak, "voir": ["pagos", "degel"]},
		{"nom": "Statue brisée", "places": [Vector2i(14, 11), Vector2i(17, 11)], "touches": [[0, 46, 48, SPELL | R | U], [0, 51, 84, R], [0, 51, 72, JUMP], [1, 30, 50, JUMP]], "regle": weak, "voir": ["pagos", "bris"]},
		{"nom": "Statue brisée par Keravnos", "places": duel, "touches": [[0, 46, 48, SPELL], [0, 78, 80, SPELL | R | U], [1, 30, 50, JUMP]], "regle": weak, "voir": ["pagos", "bris", "mort"]},
		{"nom": "Aspida dans le vide", "touches": [[0, 40, 42, GUARD]], "voir": ["protection", "protection_ratee"]},
		{"nom": "Aspida : blocage", "places": duel, "touches": [[1, 50, 52, SPELL], [0, 53, 55, GUARD]], "voir": ["blocage"]},
		{"nom": "Nemesis : renvoi parfait", "places": duel, "touches": [[1, 50, 52, SPELL], [0, 60, 62, GUARD]], "voir": ["renvoi"]},
		{"nom": "Dash contré", "places": [Vector2i(14, 11), Vector2i(18, 11)], "touches": [[1, 50, 52, DASH | L], [0, 44, 46, GUARD]], "voir": ["contre"]},
		{"nom": "Dash contré, parfait", "places": [Vector2i(14, 11), Vector2i(18, 11)], "touches": [[1, 50, 52, DASH | L], [0, 54, 56, GUARD]], "voir": ["contre"]},
		{"nom": "Écrasement", "places": [Vector2i(16, 6), Vector2i(16, 11)], "voir": ["mort"]},
		{"nom": "Choc", "places": duel, "touches": [[0, 30, 90, R], [1, 30, 90, L]], "voir": ["choc"]},
		{"nom": "Coffre : apparition et ouverture", "touches": [[0, 80, 125, R]], "a": {30: func(s: MatchSim) -> void:
			var c := Chest.new(Vector2i(17, 11), "hermes")
			s.chests.append(c)
			s.emit("coffre", {"pos": c.pos, "bonus": c.bonus})}, "voir": ["coffre", "coffre_ouvert"]},
		{"nom": "Ekrixi : l'onde à travers un mur", "places": [Vector2i(12, 11), Vector2i(17, 11)], "murs": [Rect2i(15, 8, 1, 4)], "touches": shot,
			"regle": func(s: MatchSim) -> void: s.wizards[0].give(s, "ekrixi"), "voir": ["explosion", "souffle"]},
		{"nom": "Triaina contre une protection", "places": duel, "touches": shot + [[1, 58, 60, GUARD]], "regle": func(s: MatchSim) -> void: s.wizards[0].give(s, "triaina"), "voir": ["renvoi", "mort"]},
		{"nom": "Triaina contre Aigis", "places": duel, "touches": shot, "regle": func(s: MatchSim) -> void:
			s.wizards[0].give(s, "triaina")
			s.wizards[1].give(s, "aigis"), "voir": ["salve", "aigis_brise", "mort"]},
		{"nom": "Seismos : plongeon", "places": [Vector2i(15, 6), Vector2i(18, 11)], "touches": [[0, 10, 40, D], [0, 10, 12, DASH]], "regle": func(s: MatchSim) -> void:
			s.wizards[0].lethal_cd = 400
			s.wizards[0].give(s, "seismos"), "voir": ["seisme", "souffle", "recharge"]},
		{"nom": "Seismos : au plafond, contre un rival chargé de bonus", "places": [Vector2i(15, 11), Vector2i(17, 11)], "murs": [Rect2i(13, 7, 7, 1)], "touches": [[0, 40, 42, DASH | U], [0, 30, 38, JUMP]], "regle": func(s: MatchSim) -> void:
			s.wizards[0].give(s, "seismos")
			s.wizards[1].give(s, "hermes"), "voir": ["seisme", "bonus_perdu", "souffle"]},
		{"nom": "Protection sous Aigis", "places": duel, "touches": [[1, 50, 52, SPELL], [0, 56, 58, GUARD]], "regle": func(s: MatchSim) -> void: s.wizards[0].give(s, "aigis"), "voir": ["protection_vaine", "aigis_brise"]},
		{"nom": "Trois modificateurs, puis un de plus", "touches": [[0, 40, 75, R]], "regle": func(s: MatchSim) -> void:
			for id: String in ["hermes", "ekrixi", "aigis"]:
				s.wizards[0].give(s, id)
			s.chests.append(Chest.new(Vector2i(16, 11), "phygi")), "voir": ["coffre_ouvert", "bonus_chasse"]},
		{"nom": "Bonus perdu", "places": duel, "touches": [[1, 50, 52, SPELL]], "regle": func(s: MatchSim) -> void:
			s.wizards[1].lethal_cd = 400
			s.wizards[0].give(s, "hermes"), "voir": ["bonus_perdu"]},
		{"nom": "Sort volé à un allié", "places": [Vector2i(12, 11), Vector2i(17, 11)], "touches": [[0, 30, 90, R]], "regle": func(s: MatchSim) -> void:
			team.call(s)
			s.wizards[1].give(s, "ekrixi"), "voir": ["vol"]},
		{"nom": "Allié à terre", "places": duel, "regle": team, "a": {20: fall}, "voir": ["mort"]},
		{"nom": "Réanimation par un allié", "places": [Vector2i(16, 11), Vector2i(17, 11)], "regle": team, "a": {20: fall}, "duree": 320, "voir": ["levitation", "retour"]},
		{"nom": "Réanimation en fin de vague", "places": duel, "regle": team, "a": {20: fall, 60: func(s: MatchSim) -> void: s.wizards[1].rising = true}, "duree": 340, "voir": ["levitation", "retour"]},
	]
	for kind: String in Rivals.ALL:   # apparition, incantation et tir de chaque adversaire
		out.append({"nom": "Adversaire : " + Rivals.ALL[kind].nom, "texte": Rivals.ALL[kind].texte, "duree": 420,
			"regle": func(s: MatchSim) -> void:
				s.survival = Survival.new()
				s.wizards[0].team = 0
				s.wizards[0].invuln_t = 0,
			"a": {20: func(s: MatchSim) -> void:
				s.survival.spawn(s, kind)
				s.wizards[-1].place(Vector2i(20, 11))
				for e in s.events:
					if e.e == "ennemi":
						e.pos = s.wizards[-1].center()}, "voir": ["ennemi"]})
	for scene in out:
		if not scene.has("duree"):
			scene.duree = 170
	return out


# --- Tuiles ---

static func _tiles() -> Array[Dictionary]:
	var pit := [Rect2i(13, FLOOR, 7, 2)]
	var walk := {"touches": STROLL, "duree": 200}
	var out: Array[Dictionary] = [
		{"nom": "Mur : bords et cœur", "murs": [Rect2i(14, 12, 6, 4)]},
		{"nom": "Mur : plateforme mince", "vide": pit, "murs": [Rect2i(13, FLOOR, 7, 1)]},
		{"nom": "Mur : marches et angles", "murs": [Rect2i(17, 11, 3, 1), Rect2i(19, 10, 3, 2), Rect2i(14, 7, 3, 1)], "touches": []},
		{"nom": "Glace", "vide": pit, "murs": [Rect2i(13, FLOOR, 3, 2)], "tuiles": [[Rect2i(13, FLOOR, 7, 1), Arena.ICE]]},
		{"nom": "Dalle fragile : fissure, chute, retour", "vide": pit, "tuiles": [[Rect2i(14, FLOOR, 5, 1), Arena.FRAGILE]], "murs": [Rect2i(13, FLOOR, 7, 1)],
			"regle": func(s: MatchSim) -> void: s.t.fragile_back = 110, "touches": [[0, 20, 80, R]], "duree": 260, "voir": ["fissure", "casse", "reforme"]},
		{"nom": "Auvent", "vide": pit, "murs": [Rect2i(13, FLOOR, 7, 1)], "tuiles": [[Rect2i(15, FLOOR, 3, 1), Arena.SPRING]], "voir": ["ressort"]},
		{"nom": "Portails", "touches": [[0, 40, 90, R]], "regle": func(s: MatchSim) -> void:
			s.arena_mod = "hekate"
			s.portals = [Vector2(174, 132), Vector2(222, 132)] as Array[Vector2], "voir": ["portail"]},
	]
	for scene in out:
		scene.merge(walk)
	return out


# --- Décors ---

static func _props() -> Array[Dictionary]:
	var ground := Vector2(198, FLOOR * 12)
	var beam := [Rect2i(13, 8, 7, 1)]
	var roof := Vector2(198, 9 * 12)
	var out: Array[Dictionary] = [
		{"nom": "Lierre", "decors": [["lierre", ground, 1]]},
		{"nom": "Lierre et sa tige", "decors": [["lierre", ground, 3]]},
		{"nom": "Lierre, en rangée", "decors": range(5).map(func(i: int) -> Array: return ["lierre", ground + Vector2((i - 2) * 12, 0), i + 4])},
		{"nom": "Grille", "decors": [["grille", ground, 3]]},
		{"nom": "Lampadaire", "decors": [["lampadaire", ground, 0]]},
		{"nom": "Lanterne, chaîne courte", "murs": beam, "decors": [["lanterne", roof, 7]]},
		{"nom": "Lanterne, chaîne longue", "murs": beam, "decors": [["lanterne", roof, 15]]},
		{"nom": "Une caisse", "decors": [["caisses", ground, 1]]},
		{"nom": "Deux caisses", "decors": [["caisses", ground, 2]]},
		{"nom": "Coffre", "touches": [], "regle": func(s: MatchSim) -> void: s.chests.append(Chest.new(Vector2i(16, 11), "hermes"))},
		{"nom": "Tous ensemble", "murs": beam, "decors": [["lanterne", roof + Vector2(-24, 0), 9], ["grille", ground + Vector2(-24, 0), 3], ["lampadaire", ground, 0],
			["caisses", ground + Vector2(24, 0), 2], ["lierre", ground + Vector2(12, 0), 3], ["lierre", ground + Vector2(36, 0), 5]]},
	]
	for scene in out:
		scene.merge({"touches": STROLL, "duree": 200})
	return out
