class_name BadgesScreen extends Screen
## Collection de badges : ceux qui manquent restent dans l'ombre. Valider un badge ouvre un cadre avec son explication.

const COLUMNS := 10
const FRAME := Rect2(72, 48, 240, 120)

var index := 0
var opened := false   ## le cadre du badge choisi est affiché
var _owned := Badges.owned()
var _backdrop := Backdrop.new()


func _ready() -> void:
	add_child(_backdrop)
	_backdrop.setup(4)
	_backdrop.show_behind_parent = true


func on_press(_device: String, mask: int) -> void:
	if mask & Intent.PROTECT:
		on_pause()
		return
	if mask & (Intent.JUMP | Intent.SPELL):
		opened = not opened
		Sound.play("valider" if opened else "retour")
		queue_redraw()
		return
	var d := Intent.dir(mask)
	if d == Vector2i.ZERO:
		return
	var n := Badges.ALL.size()
	index = posmod(index + d.x + d.y * COLUMNS, n) if d.y == 0 or index + d.y * COLUMNS in range(n) else index
	Sound.play("menu")
	queue_redraw()


func on_pause() -> void:
	Sound.play("retour")
	if opened:
		opened = false
		queue_redraw()
		return
	main.go(TitleScreen.new())


func _draw() -> void:
	draw_rect(Rect2(0, 0, Arena.W, Arena.H), Color(0.04, 0.03, 0.1, 0.6))
	var ids := Badges.ALL.keys()
	UI.text(self, Vector2(192, 26), "BADGES", 16, UI.GOLD, 0)
	UI.text(self, Vector2(192, 40), "%d / %d" % [_owned.size(), ids.size()], 8, UI.INK, 0)
	for i in ids.size():
		var p := Vector2(192 + (i % COLUMNS - (COLUMNS - 1) * 0.5) * 35, 62 + i / COLUMNS * 29)
		if i == index:
			draw_rect(Rect2(p - Vector2(15, 13), Vector2(30, 26)), Color(UI.PANEL, 0.9))
			draw_rect(Rect2(p - Vector2(15, 13), Vector2(30, 26)), UI.GOLD, false, 1.0)
		_draw_badge(p, ids[i], 1.0)
	var id: String = ids[index]
	if opened:
		_draw_frame(id)
	else:
		UI.text(self, Vector2(192, 192), _name(id), 12, _color(id), 0)


func _name(id: String) -> String:
	return Badges.ALL[id].nom if _owned.has(id) else "???"


func _color(id: String) -> Color:
	return Badges.color(id) if _owned.has(id) else UI.DIM


func _draw_badge(p: Vector2, id: String, zoom: float) -> void:
	if _owned.has(id):
		Icons.medal(self, p, id, zoom)
	else:
		draw_circle(p, 9.0 * zoom, Color(0.02, 0.02, 0.06, 0.9))
		UI.text(self, p + Vector2(0, 4) * zoom, "?", int(9 * zoom), Color(UI.DIM, 0.7), 0)


func _draw_frame(id: String) -> void:
	draw_rect(Rect2(0, 0, Arena.W, Arena.H), Color(0.02, 0.02, 0.06, 0.6))
	draw_rect(FRAME, Color(UI.PANEL, 1.0))
	draw_rect(FRAME, _color(id), false, 1.0)
	var x := FRAME.get_center().x
	_draw_badge(Vector2(x, FRAME.position.y + 32), id, 2.0)
	UI.text(self, Vector2(x, FRAME.position.y + 72), _name(id), 12, _color(id), 0)
	UI.text(self, Vector2(x, FRAME.position.y + 86), Badges.ALL[id].texte, 8, UI.INK, 0)
	UI.text(self, Vector2(x, FRAME.position.y + 99), Badges.ALL[id].regle, 8, UI.GOLD, 0)
	if _owned.has(id):
		UI.text(self, Vector2(x, FRAME.position.y + 112), "Reçu %d fois" % _owned[id], 7, UI.DIM, 0)
