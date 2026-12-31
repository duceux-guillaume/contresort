class_name TeamScreen extends Screen
## Choix des équipes : chacun glisse son mage vers le Soleil ou la Lune, et en prend la couleur. Haut et bas prennent en main un bot.

var _held := {}                ## appareil -> ligne qu'il déplace
var _slide: Array[float] = []  ## position affichée, -1 à gauche, 1 à droite
var _clock := 0.0
var _backdrop := Backdrop.new()


func _ready() -> void:
	add_child(_backdrop)
	_backdrop.setup(1)
	_backdrop.show_behind_parent = true
	for p: Dictionary in main.lobby_players:
		_slide.append(0.0)


func _process(delta: float) -> void:
	_clock += delta
	for i in _slide.size():
		_slide[i] = move_toward(_slide[i], 1.0 if main.lobby_players[i].equipe == 1 else -1.0, delta * 9.0)
	ArenaGen.prepare(hash([main.next_seed, 1]), main.lobby_options.arenes, 6000)
	queue_redraw()


func can_start() -> bool:
	var teams: Array = main.lobby_players.map(func(p: Dictionary) -> int: return p.equipe)
	return 0 in teams and 1 in teams


## Lignes que cet appareil peut déplacer : la sienne, puis les bots.
func _rows(device: String) -> Array[int]:
	var out: Array[int] = []
	for i in main.lobby_players.size():
		if main.lobby_players[i].device == device:
			out.push_front(i)
		elif main.lobby_players[i].device == "robot":
			out.append(i)
	return out


func held(device: String) -> int:
	var rows := _rows(device)
	return -1 if rows.is_empty() else rows[clampi(_held.get(device, 0), 0, rows.size() - 1)]


func on_press(device: String, mask: int) -> void:
	if mask & Intent.PROTECT:
		on_pause()
		return
	var i := held(device)
	if i >= 0:
		if mask & (Intent.UP | Intent.DOWN):
			_held[device] = posmod(_held.get(device, 0) + (1 if mask & Intent.DOWN else -1), _rows(device).size())
			Sound.play("menu")
		elif mask & (Intent.LEFT | Intent.RIGHT):
			main.lobby_players[i].equipe = 1 if mask & Intent.RIGHT else 0
			Sound.play("menu")
	if mask & Intent.JUMP and can_start():
		Sound.play("valider")
		RulesScreen.launch(main, "versus")


func on_pause() -> void:
	Sound.play("retour")
	main.go(RulesScreen.new("versus"))


func _draw() -> void:
	UI.text(self, Vector2(192, 24), "ÉQUIPES", 16, UI.GOLD, 0)
	for side in 2:
		var x := 40.0 + side * 164.0
		var c := SkinLib.team_color(side)
		draw_rect(Rect2(x, 36, 140, 152), Color(UI.PANEL, 0.75))
		draw_rect(Rect2(x, 36, 140, 152), c, false, 1.0)
		UI.text(self, Vector2(x + 70, 50), SkinLib.TEAM_NAMES[side], 11, c, 0)
	var hands := {}
	for d: String in main.lobby_players.map(func(p: Dictionary) -> String: return p.device):
		if d != "robot":
			hands[held(d)] = true
	for i in main.lobby_players.size():
		var p: Dictionary = main.lobby_players[i]
		var foot := Vector2(192 + _slide[i] * 82.0, 84 + i * 31)
		var c := SkinLib.team_color(p.equipe)
		var a := SkinLib.anim(p.skin, "repos" if absf(_slide[i]) == 1.0 else "course", SkinLib.TEAM_TINTS[p.equipe])
		UI.sprite(self, a, SkinLib.frame_at(a, _clock), foot, 1 if p.equipe == 1 else -1)
		UI.text(self, foot + Vector2(18, -8), "J%d" % (i + 1) if p.device != "robot" else "bot", 8, c)
		if hands.has(i):
			for way: int in [-1, 1]:   # flèches : c'est cette ligne qu'on déplace
				var t := foot + Vector2(way * 42.0 + way * sin(_clock * 5.0) * 1.5, -11)
				draw_colored_polygon(PackedVector2Array([t + Vector2(way * 5, 0), t + Vector2(0, -4), t + Vector2(0, 4)]), UI.INK)
	if can_start():
		UI.text(self, Vector2(192, 205), "Commencer", 12, UI.GOLD, 0)
