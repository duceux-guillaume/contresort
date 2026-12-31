class_name LobbyScreen extends Screen

var mode := "versus"
var players: Array = []   ## {device, skin, couleur, ready} ; device "robot" pour un robot
var options := {}
var line := 0             ## bot dont on règle le niveau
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
	ArenaGen.prepare(hash([main.next_seed, 1]), options.arenes, 6000)
	queue_redraw()


func _find(device: String) -> int:
	for i in players.size():
		if players[i].device == device:
			return i
	return -1


func _add(device: String) -> void:
	if players.size() < 4:
		players.append({"device": device, "skin": _free_skin("", 1), "couleur": _free_color(-1, 1), "equipe": _small_team(), "ready": device == "robot", "niveau": "moyen" if device == "robot" else ""})


## Équipe la moins fournie.
func _small_team() -> int:
	var n := 0
	for p: Dictionary in players:
		n += 1 if p.equipe == 0 else -1
	return int(n > 0)


## Prochaine couleur que personne ne porte. Il y en a deux fois plus que de joueurs.
func _free_color(from: int, step: int) -> int:
	var c := posmod(from + step, SkinLib.COLORS.size())
	while players.any(func(p: Dictionary) -> bool: return p.couleur == c):
		c = posmod(c + step, SkinLib.COLORS.size())
	return c


## Prochain skin que personne ne porte : en équipes, c'est lui qui distingue deux alliés.
func _free_skin(from: String, step: int) -> String:
	var ids := SkinLib.ids()
	var k := posmod(ids.find(from) + step, ids.size())
	while players.any(func(p: Dictionary) -> bool: return p.skin == ids[k]):
		k = posmod(k + step, ids.size())
	return ids[k]


## Places tenues par des bots.
func rows() -> Array:
	return range(players.size()).filter(func(i: int) -> bool: return players[i].device == "robot")


func can_start() -> bool:
	return players.size() >= (1 if mode == "survie" else 2) and players.all(func(p: Dictionary) -> bool: return p.ready)


## Options données à la simulation.
static func options_for(p_mode: String, o: Dictionary, who: Array) -> Dictionary:
	var out := {"mode": p_mode, "coffres": o.coffres, "arenes": o.arenes, "visee": o.visee, "sans": o.sans.duplicate()}
	if p_mode == "versus" and o.regle != "dernier":
		out.regle = o.regle
	if p_mode == "survie" or o.regle == "equipes":
		out.merge({"reanimer": o.reanimer, "tir_allie": o.tir_allie, "vol_sort": o.vol_sort})
	if p_mode == "versus" and o.regle == "equipes":
		out.equipes = who.map(func(p: Dictionary) -> int: return p.equipe)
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
	if mask & Intent.DASH and not rows().is_empty():
		players.remove_at(rows()[-1])
	line = clampi(line, 0, maxi(0, rows().size() - 1))
	if mask & (Intent.UP | Intent.DOWN):
		var way := 1 if mask & Intent.DOWN else -1
		if p.ready:
			line = posmod(line + way, maxi(1, rows().size()))
		else:
			p.couleur = _free_color(p.couleur, way)
	if mask & ~(Intent.SPELL | Intent.JUMP):
		Sound.play("menu")
	var step := 1 if mask & Intent.RIGHT else -1
	if p.ready and rows().is_empty():
		pass
	elif p.ready and mask & (Intent.LEFT | Intent.RIGHT):
		# Une fois prêt, gauche/droite change le niveau du bot choisi.
		var levels := Bot.LEVELS.keys()
		var b: Dictionary = players[rows()[line]]
		b.niveau = levels[clampi(levels.find(b.niveau) + step, 0, levels.size() - 1)]
	elif mask & (Intent.LEFT | Intent.RIGHT):
		p.skin = _free_skin(p.skin, step)
	if mask & Intent.JUMP:
		Sound.play("valider")
		if not p.ready:
			p.ready = true
		elif can_start():
			main.lobby_players = players
			main.go(RulesScreen.new(mode))


func on_pause() -> void:
	main.lobby_players = players
	main.go(TitleScreen.new())


func _draw() -> void:
	UI.text(self, Vector2(192, 20), "SURVIE" if mode == "survie" else "VERSUS", 16, UI.GOLD, 0)
	line = clampi(line, 0, maxi(0, rows().size() - 1))
	var chosen: int = -1 if rows().is_empty() else rows()[line]
	if mode == "survie":
		UI.text(self, Vector2(192, 38), "Record à %d : vague %d" % [maxi(1, players.size()), Records.best(maxi(1, players.size()))], 8, UI.GOLD, 0)
	for i in 4:
		var r := Rect2(14 + i * 91, 50, 83, 112)
		if i >= players.size():
			UI.panel(self, r, Color(UI.DIM, 0.5))
			if i == players.size():   # la prochaine place libre : un joueur ou un bot
				_offer(r.get_center() - Vector2(0, 18), "A", "Joueur", "Espace, Pavé 0")
				if i > 0:
					_offer(r.get_center() + Vector2(0, 18), "X", "Bot", "J, Pavé 1")
			continue
		var p: Dictionary = players[i]
		var c := SkinLib.COLORS[p.couleur]
		UI.panel(self, r, c)
		UI.text(self, Vector2(r.get_center().x, 62), "J%d  %s" % [i + 1, "bot" if p.device == "robot" else p.device], 7, c, 0)
		var a := SkinLib.anim(p.skin, "victoire" if p.ready else "repos", p.couleur)
		UI.sprite(self, a, SkinLib.frame_at(a, _clock), Vector2(r.get_center().x, 131), 1, Vector2.ONE * 2)
		UI.text(self, Vector2(r.get_center().x, 146), ("%s" if p.ready else "‹ %s ›") % SkinLib.label(p.skin), 7, UI.INK, 0)
		if p.device == "robot":
			var on := chosen == i
			UI.text(self, Vector2(r.get_center().x, 157), ("‹ %s ›" if on else "%s") % str(p.niveau).to_upper(), 8, UI.INK if on else UI.GOLD, 0)
			if i == rows()[-1]:
				_offer(Vector2(r.get_center().x, 76), "Y", "Retirer")
		elif p.ready:
			UI.text(self, Vector2(r.get_center().x, 157), "PRÊT", 8, UI.GOLD, 0)
		else:
			for k in SkinLib.COLORS.size():   # pastilles : la sienne, les libres, celles déjà prises
				var dot := Rect2(r.position + Vector2(74, 24 + k * 8), Vector2(5, 5))
				var taken := players.any(func(o: Dictionary) -> bool: return o != p and o.couleur == k)
				draw_rect(dot, Color(SkinLib.COLORS[k], 0.2 if taken else 1.0))
				if k == p.couleur:
					draw_rect(dot.grow(1.5), UI.INK, false, 1.0)
	if can_start():
		UI.text(self, Vector2(192, 174), "Saut pour continuer", 12, UI.GOLD, 0)


## Bouton de manette, ce qu'il fait, et les touches qui font pareil.
func _offer(at: Vector2, pad: String, what: String, keys := "") -> void:
	draw_circle(at + Vector2(-17, -3), 6.0, Color(UI.DIM, 0.35))
	UI.text(self, at + Vector2(-17, 0), pad, 8, UI.INK, 0)
	UI.text(self, at + Vector2(-7, 0), what, 8, UI.GOLD)
	UI.text(self, at + Vector2(0, 12), keys, 7, UI.DIM, 0)
