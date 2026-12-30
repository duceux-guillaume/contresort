class_name ArenaView extends Node2D
## Murs : briques sombres, corniche éclairée sur le dessus.

var arena: Arena


func setup(a: Arena) -> void:
	arena = a
	queue_redraw()


func _draw() -> void:
	if arena == null:
		return
	var t := Arena.TILE
	for y in Arena.ROWS:
		for x in Arena.COLS:
			if not arena.solid(x, y):
				continue
			var p := Vector2(x * t, y * t)
			var n := posmod(hash([x, y]), 5)
			draw_rect(Rect2(p, Vector2(t, t)), Color("2a2440"))
			for row in 3:
				var shift := 0 if (row + y) % 2 == 0 else 6
				var c := Color("4a4068") if (n + row) % 3 else Color("554a75")
				draw_rect(Rect2(p + Vector2(shift, row * 4), Vector2(5, 3)), c)
				draw_rect(Rect2(p + Vector2(6 - shift, row * 4), Vector2(5, 3)), c.darkened(0.12))
			if not arena.solid(x, y - 1):
				draw_rect(Rect2(p, Vector2(t, 3)), Color("8f86b8"))
				draw_rect(Rect2(p, Vector2(t, 1)), Color("cfc6f2"))
			if not arena.solid(x, y + 1):
				draw_rect(Rect2(p + Vector2(0, t - 2), Vector2(t, 2)), Color("1a1630"))
			if not arena.solid(x - 1, y):
				draw_rect(Rect2(p, Vector2(1, t)), Color("776ca0"))
			if not arena.solid(x + 1, y):
				draw_rect(Rect2(p + Vector2(t - 1, 0), Vector2(1, t)), Color("1f1a35"))
