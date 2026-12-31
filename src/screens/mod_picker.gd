class_name ModPicker extends Node2D
## Grille des modificateurs : une ligne par type, saut pour en retirer ou en remettre un.

const KINDS := {"sort": "Sorts", "joueur": "Sorciers", "arene": "Arènes"}

var without: Array            ## modificateurs retirés, modifié sur place
var on_close: Callable
var at := Vector2i.ZERO
var _grid: Array = []


func _init(p_without: Array, p_on_close: Callable) -> void:
	without = p_without
	on_close = p_on_close
	for kind: String in KINDS:
		_grid.append(Mods.of_type(kind))


func chosen() -> String:
	return _grid[at.y][at.x]


func on_press(_device: String, mask: int) -> void:
	if mask & Intent.PROTECT:
		Sound.play("retour")
		close()
		return
	var d := Intent.dir(mask)
	at.y = posmod(at.y + d.y, _grid.size())
	at.x = posmod(at.x + d.x, _grid[at.y].size())
	if mask & (Intent.JUMP | Intent.SPELL):
		if chosen() in without:
			without.erase(chosen())
		else:
			without.append(chosen())
		Sound.play("valider")
	elif d != Vector2i.ZERO:
		Sound.play("menu")
	queue_redraw()


func close() -> void:
	on_close.call()


func _draw() -> void:
	UI.text(self, Vector2(192, 34), "MODIFICATEURS", 18, UI.GOLD, 0)
	for y in _grid.size():
		UI.text(self, Vector2(20, 74 + y * 44), KINDS.values()[y], 9, UI.GOLD)
		for x: int in _grid[y].size():
			var id: String = _grid[y][x]
			var p := Vector2(100 + x * 60, 66 + y * 44)
			var on := id not in without
			if Vector2i(x, y) == at:
				UI.panel(self, Rect2(p - Vector2(28, 14), Vector2(56, 40)), UI.INK)
			Icons.medal(self, p, id, 1.0, 1.0 if on else 0.2)
			UI.text(self, p + Vector2(0, 21), Mods.ALL[id].nom, 8, Mods.color(id) if on else UI.DIM, 0)
			if not on:
				draw_line(p + Vector2(-10, 10), p + Vector2(10, -10), SkinLib.RIVAL_COLOR, 2.0)
	UI.text(self, Vector2(192, 200), Mods.ALL[chosen()].texte, 9, UI.INK, 0)
