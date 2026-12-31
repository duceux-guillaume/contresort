class_name LobbyScreen extends Screen

var mode := "versus"
var players: Array = []   ## {device, skin, ready} ; device "robot" pour un robot
var options := {}
var line := 0             ## réglage choisi : manches, coffres, arènes
var _clock := 0.0
var _backdrop := Backdrop.new()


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
	queue_redraw()


func _find(device: String) -> int:
	for i in players.size():
		if players[i].device == device:
			return i
	return -1


func _add(device: String) -> void:
	if players.size() < 4:
		var ids := SkinLib.ids()
		players.append({"device": device, "skin": ids[players.size() % ids.size()], "ready": device == "robot", "niveau": "moyen" if device == "robot" else ""})


## Réglages proposés dans ce mode.
func rows() -> Array:
	var out := ["arenes"] if mode == "survie" else ["points", "coffres", "arenes"]
	for i in players.size():
		if players[i].device == "robot":
			out.append("bot%d" % i)
	return out


func can_start() -> bool:
	return players.size() >= (1 if mode == "survie" else 2) and players.all(func(p: Dictionary) -> bool: return p.ready)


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
	if mask & Intent.UP:
		line = posmod(line - 1, rows().size())
	if mask & Intent.DOWN:
		line = posmod(line + 1, rows().size())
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
		match row:
			"points": options.points = clampi(options.points + step, 1, 10)
			"coffres": options.coffres = not options.coffres
			"arenes": options.arenes = not options.arenes
	elif mask & (Intent.LEFT | Intent.RIGHT):
		var ids := SkinLib.ids()
		p.skin = ids[posmod(ids.find(p.skin) + step, ids.size())]
	if mask & Intent.JUMP:
		Sound.play("valider")
		if not p.ready:
			p.ready = true
		elif can_start():
			main.lobby_players = players
			main.go(GameScreen.new(players, options.points, randi(), {"mode": mode, "coffres": options.coffres, "arenes": options.arenes}))


func on_pause() -> void:
	main.lobby_players = players
	main.go(TitleScreen.new())


func _draw() -> void:
	UI.text(self, Vector2(192, 24), "SURVIE" if mode == "survie" else "VERSUS", 18, UI.GOLD, 0)
	var labels := {"points": "Manches à gagner : %d" % options.points, "coffres": "Coffres : %s" % ("oui" if options.coffres else "non"),
		"arenes": "Arènes modifiées : %s" % ("oui" if options.arenes else "non")}
	line = mini(line, rows().size() - 1)
	var chosen: String = rows()[line]
	var shown := rows().filter(func(k: String) -> bool: return not k.begins_with("bot"))
	if mode == "survie":
		UI.text(self, Vector2(310, 38), "Record à %d : vague %d" % [maxi(1, players.size()), Records.best(maxi(1, players.size()))], 8, UI.GOLD, 0)
	for i in shown.size():
		UI.text(self, Vector2(74 + i * 118, 38), ("‹ %s ›" if shown[i] == chosen else "%s") % labels[shown[i]], 8, UI.INK if shown[i] == chosen else UI.DIM, 0)
	for i in 4:
		var r := Rect2(14 + i * 91, 48, 83, 112)
		var c := SkinLib.PLAYER_COLORS[i]
		if i >= players.size():
			UI.panel(self, r, Color(UI.DIM, 0.5))
			UI.text(self, r.get_center() - Vector2(0, 6), "Espace, Pavé 0", 7, UI.DIM, 0)
			UI.text(self, r.get_center() + Vector2(0, 5), "ou A pour entrer", 7, UI.DIM, 0)
			continue
		var p: Dictionary = players[i]
		UI.panel(self, r, c)
		UI.text(self, Vector2(r.get_center().x, 60), "J%d  %s" % [i + 1, "bot" if p.device == "robot" else p.device], 7, c, 0)
		var a := SkinLib.anim(p.skin, "victoire" if p.ready else "repos", i)
		UI.sprite(self, a, SkinLib.frame_at(a, _clock), Vector2(r.get_center().x, 128), 1, Vector2.ONE * 2)
		UI.text(self, Vector2(r.get_center().x, 144), ("%s" if p.ready else "‹ %s ›") % SkinLib.label(p.skin), 7, UI.INK, 0)
		if p.device == "robot":
			var on := chosen == "bot%d" % i
			UI.text(self, Vector2(r.get_center().x, 155), ("‹ %s ›" if on else "%s") % str(p.niveau).to_upper(), 8, UI.INK if on else UI.GOLD, 0)
		elif p.ready:
			UI.text(self, Vector2(r.get_center().x, 155), "PRÊT", 8, UI.GOLD, 0)
		else:
			UI.text(self, Vector2(r.get_center().x, 155), UI.key(p.device, Intent.JUMP) + " : prêt", 7, UI.DIM, 0)
	if can_start():
		UI.text(self, Vector2(192, 174), "Saut pour commencer !", 12, UI.GOLD, 0)
	UI.text(self, Vector2(192, 194), "Sort : ajouter un bot     Dash : en retirer un     Protection : retour", 7, UI.DIM, 0)
	UI.text(self, Vector2(192, 184), "Une fois prêt : haut / bas choisit un réglage ou un bot, gauche / droite le change", 7, UI.DIM, 0)
	UI.text(self, Vector2(192, 206), "Clavier 1 : ZQSD, Espace saut, J sort, K protection, L dash     Clavier 2 : flèches, pavé 0 saut, 1 sort, 2 protection, 3 dash", 5, UI.DIM, 0)
