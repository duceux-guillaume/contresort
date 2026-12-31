class_name LobbyScreen extends Screen

var mode := "versus"
var players: Array = []   ## {device, skin, couleur, ready} ; device "robot" pour un robot
var options := {}
var line := 0             ## réglage choisi : manches, coffres, arènes
var _clock := 0.0
var _backdrop := Backdrop.new()


const RULES := {"dernier": "Dernier debout", "melee": "Mêlée", "equipes": "Équipes"}


func _init(p_mode := "versus") -> void:
	mode = p_mode


func _ready() -> void:
	add_child(_backdrop)
	_backdrop.setup(1)
	_backdrop.show_behind_parent = true
	options = main.lobby_options
	players = main.lobby_players
	for p: Dictionary in players:
		p.ready = p.device == "robot"


func _process(delta: float) -> void:
	_clock += delta
	ArenaGen.prepare(hash([main.next_seed, 1]), options.arenes, 6000)
	queue_redraw()


func _find(device: String) -> int:
	for i in players.size():
		if players[i].device == device:
			return i
	return -1


func _add(device: String) -> void:
	if players.size() < 4:
		var ids := SkinLib.ids()
		players.append({"device": device, "skin": ids[players.size() % ids.size()], "couleur": _free_color(-1, 1), "equipe": _small_team(), "ready": device == "robot", "niveau": "moyen" if device == "robot" else ""})


## Équipe la moins fournie.
func _small_team() -> int:
	var n := 0
	for p: Dictionary in players:
		n += 1 if p.equipe == 0 else -1
	return int(n > 0)


func teams_on() -> bool:
	return mode == "versus" and options.regle == "equipes"


## Prochaine couleur que personne ne porte. Il y en a deux fois plus que de joueurs.
func _free_color(from: int, step: int) -> int:
	var c := posmod(from + step, SkinLib.COLORS.size())
	while players.any(func(p: Dictionary) -> bool: return p.couleur == c):
		c = posmod(c + step, SkinLib.COLORS.size())
	return c


## Réglages proposés dans ce mode.
func rows() -> Array:
	var out := []
	if mode == "survie":
		out.append("arenes")
	else:
		out.append_array(["regle", "cible" if options.regle == "melee" else "points", "coffres", "arenes"])
		if teams_on():
			out.append_array(["reanimer", "tir_allie"])
	for i in players.size():
		if teams_on():
			out.append("equipe%d" % i)
		if players[i].device == "robot":
			out.append("bot%d" % i)
	return out


func can_start() -> bool:
	if not players.all(func(p: Dictionary) -> bool: return p.ready):
		return false
	if teams_on() and not (players.any(func(p: Dictionary) -> bool: return p.equipe == 0) and players.any(func(p: Dictionary) -> bool: return p.equipe == 1)):
		return false
	return players.size() >= (1 if mode == "survie" else 2)


## Options données à la simulation.
func match_options() -> Dictionary:
	var out := {"mode": mode, "coffres": options.coffres, "arenes": options.arenes}
	if mode == "versus" and options.regle != "dernier":
		out.regle = options.regle
	if teams_on():
		out.merge({"equipes": players.map(func(p: Dictionary) -> int: return p.equipe), "reanimer": options.reanimer, "tir_allie": options.tir_allie})
	return out


func on_press(device: String, mask: int) -> void:
	var i := _find(device)
	if i < 0:
		if mask & Intent.JUMP:
			# Un humain prend la place d'un robot si le salon est plein.
			if players.size() == 4 and _find("robot") >= 0:
				players.remove_at(_find("robot"))
			_add(device)
		elif mask & Intent.PROTECT:
			on_pause()
		return
	var p: Dictionary = players[i]
	if mask & Intent.PROTECT:
		if p.ready:
			p.ready = false
		else:
			players.remove_at(i)
		return
	if mask & Intent.SPELL:
		_add("robot")
	if mask & Intent.DASH and _find("robot") >= 0:
		players.remove_at(_find("robot"))
	line = mini(line, rows().size() - 1)
	if mask & (Intent.UP | Intent.DOWN):
		var way := 1 if mask & Intent.DOWN else -1
		if p.ready:
			line = posmod(line + way, rows().size())
		else:
			p.couleur = _free_color(p.couleur, way)
	if mask & ~(Intent.SPELL | Intent.JUMP):
		Sound.play("menu")
	var step := 1 if mask & Intent.RIGHT else -1
	if p.ready and mask & (Intent.LEFT | Intent.RIGHT):
		# Une fois prêt, gauche/droite change le réglage choisi.
		var row: String = rows()[line]
		if row.begins_with("bot"):
			var levels := Bot.LEVELS.keys()
			var b: Dictionary = players[int(row.trim_prefix("bot"))]
			b.niveau = levels[clampi(levels.find(b.niveau) + step, 0, levels.size() - 1)]
		elif row.begins_with("equipe"):
			var m: Dictionary = players[int(row.trim_prefix("equipe"))]
			m.equipe = 1 - m.equipe
		elif row == "regle":
			options.regle = RULES.keys()[posmod(RULES.keys().find(options.regle) + step, RULES.size())]
		elif options[row] is bool:
			options[row] = not options[row]
		else:
			options[row] = clampi(options[row] + step, 1, 30 if row == "cible" else 10)
	elif mask & (Intent.LEFT | Intent.RIGHT):
		var ids := SkinLib.ids()
		p.skin = ids[posmod(ids.find(p.skin) + step, ids.size())]
	if mask & Intent.JUMP:
		Sound.play("valider")
		if not p.ready:
			p.ready = true
		elif can_start():
			main.lobby_players = players
			main.go(GameScreen.new(players, options.cible if mode == "versus" and options.regle == "melee" else options.points, main.take_seed(), match_options()))


func on_pause() -> void:
	main.lobby_players = players
	main.go(TitleScreen.new())


func _draw() -> void:
	UI.text(self, Vector2(192, 20), "SURVIE" if mode == "survie" else "VERSUS", 16, UI.GOLD, 0)
	var yes := func(b: bool) -> String: return "oui" if b else "non"
	var labels := {"regle": RULES[options.regle], "points": "Manches à gagner : %d" % options.points, "cible": "Éliminations : %d" % options.cible,
		"coffres": "Coffres : " + yes.call(options.coffres), "arenes": "Arènes spéciales : " + yes.call(options.arenes),
		"reanimer": "Relever un allié : " + yes.call(options.reanimer), "tir_allie": "Tir allié : " + yes.call(options.tir_allie)}
	line = mini(line, rows().size() - 1)
	var chosen: String = rows()[line]
	if mode == "survie":
		UI.text(self, Vector2(310, 38), "Record à %d : vague %d" % [maxi(1, players.size()), Records.best(maxi(1, players.size()))], 8, UI.GOLD, 0)
	var shown := rows().filter(func(k: String) -> bool: return labels.has(k))
	for i in shown.size():   # une ou deux lignes de trois réglages
		var at := Vector2(74 + i % 3 * 118, 38) if shown.size() <= 3 else Vector2(74 + i % 3 * 118, 33 + i / 3 * 11)
		UI.text(self, at, ("‹ %s ›" if shown[i] == chosen else "%s") % labels[shown[i]], 8, UI.INK if shown[i] == chosen else UI.DIM, 0)
	for i in 4:
		var r := Rect2(14 + i * 91, 50, 83, 112)
		if i >= players.size():
			UI.panel(self, r, Color(UI.DIM, 0.5))
			UI.text(self, r.get_center() - Vector2(0, 6), "Espace, Pavé 0", 7, UI.DIM, 0)
			UI.text(self, r.get_center() + Vector2(0, 5), "ou A pour entrer", 7, UI.DIM, 0)
			continue
		var p: Dictionary = players[i]
		var c := SkinLib.COLORS[p.couleur]
		UI.panel(self, r, c)
		if teams_on():
			var pick := chosen == "equipe%d" % i
			var team: String = SkinLib.TEAM_NAMES[p.equipe]
			UI.text(self, Vector2(r.get_center().x, 73), "‹ %s ›" % team if pick else team, 8, UI.INK if pick else SkinLib.TEAM_COLORS[p.equipe], 0)
		UI.text(self, Vector2(r.get_center().x, 62), "J%d  %s" % [i + 1, "bot" if p.device == "robot" else p.device], 7, c, 0)
		var a := SkinLib.anim(p.skin, "victoire" if p.ready else "repos", p.couleur, p.equipe if teams_on() else -1)
		UI.sprite(self, a, SkinLib.frame_at(a, _clock), Vector2(r.get_center().x, 131), 1, Vector2.ONE * 2)
		UI.text(self, Vector2(r.get_center().x, 146), ("%s" if p.ready else "‹ %s ›") % SkinLib.label(p.skin), 7, UI.INK, 0)
		if p.device == "robot":
			var on := chosen == "bot%d" % i
			UI.text(self, Vector2(r.get_center().x, 157), ("‹ %s ›" if on else "%s") % str(p.niveau).to_upper(), 8, UI.INK if on else UI.GOLD, 0)
		elif p.ready:
			UI.text(self, Vector2(r.get_center().x, 157), "PRÊT", 8, UI.GOLD, 0)
		else:
			for k in SkinLib.COLORS.size():   # pastilles : la sienne, les libres, celles déjà prises
				var dot := Rect2(r.position + Vector2(74, 24 + k * 8), Vector2(5, 5))
				var taken := players.any(func(o: Dictionary) -> bool: return o != p and o.couleur == k)
				draw_rect(dot, Color(SkinLib.COLORS[k], 0.2 if taken else 1.0))
				if k == p.couleur:
					draw_rect(dot.grow(1.5), UI.INK, false, 1.0)
			UI.text(self, Vector2(r.get_center().x, 157), UI.key(p.device, Intent.JUMP) + " : prêt", 7, UI.DIM, 0)
	if can_start():
		UI.text(self, Vector2(192, 174), "Saut pour commencer !", 12, UI.GOLD, 0)
	UI.text(self, Vector2(192, 194), "Sort : ajouter un bot     Dash : en retirer un     Protection : retour", 7, UI.DIM, 0)
	UI.text(self, Vector2(192, 184), "Gauche / droite : skin     Haut / bas : couleur     Une fois prêt, les mêmes touches changent les réglages", 7, UI.DIM, 0)
