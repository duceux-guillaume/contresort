class_name BadgesScreen extends Screen
## Collection de badges : ceux qui manquent restent dans l'ombre, avec la façon de les obtenir.

const COLUMNS := 9

var index := 0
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
	var d := Intent.dir(mask)
	if d == Vector2i.ZERO:
		return
	var n := Badges.ALL.size()
	index = posmod(index + d.x + d.y * COLUMNS, n) if d.y == 0 or index + d.y * COLUMNS in range(n) else index
	Sound.play("menu")
	queue_redraw()


func on_pause() -> void:
	Sound.play("retour")
	main.go(TitleScreen.new())


func _draw() -> void:
	draw_rect(Rect2(0, 0, Arena.W, Arena.H), Color(0.04, 0.03, 0.1, 0.6))
	var ids := Badges.ALL.keys()
	UI.text(self, Vector2(192, 26), "BADGES", 16, UI.GOLD, 0)
	UI.text(self, Vector2(192, 40), "%d / %d" % [_owned.size(), ids.size()], 8, UI.INK, 0)
	for i in ids.size():
		var p := Vector2(192 + (i % COLUMNS - (COLUMNS - 1) * 0.5) * 36, 62 + i / COLUMNS * 29)
		if i == index:
			draw_rect(Rect2(p - Vector2(15, 13), Vector2(30, 26)), Color(UI.PANEL, 0.9))
			draw_rect(Rect2(p - Vector2(15, 13), Vector2(30, 26)), UI.GOLD, false, 1.0)
		if _owned.has(ids[i]):
			Icons.medal(self, p, ids[i])
		else:
			draw_circle(p, 9.0, Color(0.02, 0.02, 0.06, 0.9))
			UI.text(self, p + Vector2(0, 4), "?", 9, Color(UI.DIM, 0.7), 0)
	var id: String = ids[index]
	var got := _owned.has(id)
	UI.text(self, Vector2(192, 186), Badges.ALL[id].nom if got else "???", 12, Badges.color(id) if got else UI.DIM, 0)
	UI.text(self, Vector2(192, 200), Badges.ALL[id].texte + ("   ×%d" % _owned[id] if got else ""), 8, UI.INK, 0)
