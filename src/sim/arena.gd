class_name Arena extends RefCounted
## Grille de l'arène. L'écran boucle dans les deux sens.

const COLS := 32
const ROWS := 18
const TILE := 12
const W := COLS * TILE
const H := ROWS * TILE
const SIZE := Vector2(W, H)

var cells := PackedByteArray()
var spawns: Array[Vector2i] = []  ## cases où se tiennent les pieds, dans l'ordre d'attribution


func _init() -> void:
	cells.resize(COLS * ROWS)


## Construit une arène depuis un dessin : '#' = mur. Sert aux tests.
static func from_text(rows: Array) -> Arena:
	var a := Arena.new()
	for y in rows.size():
		var line: String = rows[y]
		for x in line.length():
			a.set_cell(x, y, line[x] == "#")
	return a


func set_cell(cx: int, cy: int, is_solid: bool) -> void:
	cells[posmod(cy, ROWS) * COLS + posmod(cx, COLS)] = int(is_solid)


func solid(cx: int, cy: int) -> bool:
	return cells[posmod(cy, ROWS) * COLS + posmod(cx, COLS)] != 0


func solid_at(p: Vector2) -> bool:
	return solid(floori(p.x / TILE), floori(p.y / TILE))


func rect_hits(x: int, y: int, w: int, h: int) -> bool:
	var x0 := floori(float(x) / TILE)
	var x1 := floori(float(x + w - 1) / TILE)
	var y1 := floori(float(y + h - 1) / TILE)
	for cy in range(floori(float(y) / TILE), y1 + 1):
		for cx in range(x0, x1 + 1):
			if solid(cx, cy):
				return true
	return false


## Écart le plus court de a vers b, en passant par les bords si c'est plus près.
static func delta(a: Vector2, b: Vector2) -> Vector2:
	return Vector2(
		fposmod(b.x - a.x + W * 0.5, W) - W * 0.5,
		fposmod(b.y - a.y + H * 0.5, H) - H * 0.5)


## Tous les trajets droits de a vers b : direct, ou par un bord.
static func paths(a: Vector2, b: Vector2) -> Array[Vector2]:
	var d := delta(a, b)
	var ox := d.x - W * (1.0 if d.x > 0.0 else -1.0)
	var oy := d.y - H * (1.0 if d.y > 0.0 else -1.0)
	return [d, Vector2(ox, d.y), Vector2(d.x, oy), Vector2(ox, oy)]


static func wrap(p: Vector2) -> Vector2:
	return Vector2(fposmod(p.x, W), fposmod(p.y, H))


func ray_clear(from: Vector2, d: Vector2) -> bool:
	var n := ceili(d.length() / 3.0)
	for i in range(1, n):
		if solid_at(from + d * (float(i) / n)):
			return false
	return true
