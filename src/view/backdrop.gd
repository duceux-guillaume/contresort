class_name Backdrop extends Node2D
## Décor provisoire : toits d'une ville la nuit, sous la pluie. Dessiné une fois par manche.

const SKIES := [
	[Color("11102b"), Color("3a2a5c"), Color("241c44"), Color("171330")],
	[Color("0a1a2e"), Color("1f4a5e"), Color("16324a"), Color("0e2134")],
	[Color("1e0f2a"), Color("6a2f4f"), Color("3d1f42"), Color("26142e")],
]
var seed_value := 0


func setup(s: int) -> void:
	seed_value = s
	queue_redraw()


func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var sky: Array = SKIES[posmod(seed_value, SKIES.size())]
	for i in 27:
		draw_rect(Rect2(-8, i * 8, Arena.W + 16, 8), (sky[0] as Color).lerp(sky[1], i / 26.0))
	for i in 50:
		draw_rect(Rect2(rng.randi_range(0, Arena.W), rng.randi_range(0, 110), 1, 1), Color(1, 1, 1, rng.randf_range(0.1, 0.5)))
	var moon := Vector2(rng.randi_range(60, 320), rng.randi_range(30, 60))
	UI.glow(self, moon, 60, Color(0.8, 0.8, 1.0, 0.25))
	draw_circle(moon, 13, Color("e6e2f5"))
	draw_circle(moon + Vector2(5, -3), 11, (sky[0] as Color).lerp(sky[1], 0.25))
	for depth in 2:
		var x := -10
		while x < Arena.W:
			var w := rng.randi_range(18, 40)
			var top := rng.randi_range(80, 140) + depth * 35
			var c: Color = sky[2 + depth]
			draw_rect(Rect2(x, top, w, Arena.H - top + 8), c)
			match rng.randi_range(0, 3):
				0: # toit pointu
					draw_colored_polygon(PackedVector2Array([Vector2(x - 2, top), Vector2(x + w + 2, top), Vector2(x + w * 0.5, top - w * 0.6)]), c)
				1: # réservoir d'eau
					draw_rect(Rect2(x + 5, top - 12, 10, 9), c)
					draw_rect(Rect2(x + 6, top - 3, 1, 3), c)
					draw_rect(Rect2(x + 13, top - 3, 1, 3), c)
				2: # cheminée
					draw_rect(Rect2(x + w - 8, top - 7, 4, 7), c)
			for wy in range(top + 5, Arena.H, 9):
				for wx in range(x + 4, x + w - 4, 7):
					if rng.randf() < 0.16:
						var warm := Color("ffcf7a") if rng.randf() < 0.85 else Color("7affd9")
						draw_rect(Rect2(wx, wy, 2, 4), Color(warm, 0.35 + depth * 0.25))
			x += w + rng.randi_range(0, 6)
