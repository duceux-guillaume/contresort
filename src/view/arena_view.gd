class_name ArenaView extends Node2D
## Murs de briques, corniche éclairée, et tuiles spéciales : glace, dalles fragiles, auvents.
## Les briques ne sont redessinées que si l'arène change ; les tuiles vivantes ont leur propre couche.

const T := Arena.TILE

var arena: Arena
var _version := -1
var _live := Node2D.new()
var _springs := {}             # case -> compression du ressort
var _clock := 0.0


func _init() -> void:
	add_child(_live)
	_live.draw.connect(_draw_live)


func setup(a: Arena) -> void:
	arena = a
	_version = -1
	_springs.clear()


func advance(delta: float) -> void:
	_clock += delta
	if arena == null:
		return
	if arena.version != _version:
		_version = arena.version
		queue_redraw()
	for c: Vector2i in _springs.keys():
		_springs[c] = move_toward(_springs[c], 0.0, delta * 4.0)
	_live.visible = arena.special()
	_live.queue_redraw()


func bounce(foot: Vector2) -> void:
	var c := Vector2i(foot / T)
	for dx in range(-1, 2):
		if arena.kind(c.x + dx, c.y) == Arena.SPRING:
			_springs[Vector2i(posmod(c.x + dx, Arena.COLS), c.y)] = 1.0


func _draw() -> void:
	if arena == null:
		return
	for y in Arena.ROWS:
		for x in Arena.COLS:
			if arena.solid(x, y) and arena.kind(x, y) != Arena.FRAGILE:
				_brick(x, y)
				if arena.kind(x, y) == Arena.ICE:
					_ice(x, y)


func _brick(x: int, y: int) -> void:
	var p := Vector2(x * T, y * T)
	var n := posmod(hash([x, y]), 5)
	draw_rect(Rect2(p, Vector2(T, T)), Color("2a2440"))
	for row in 3:
		var shift := 0 if (row + y) % 2 == 0 else 6
		var c := Color("4a4068") if (n + row) % 3 else Color("554a75")
		draw_rect(Rect2(p + Vector2(shift, row * 4), Vector2(5, 3)), c)
		draw_rect(Rect2(p + Vector2(6 - shift, row * 4), Vector2(5, 3)), c.darkened(0.12))
	if not arena.solid(x, y - 1):
		draw_rect(Rect2(p, Vector2(T, 3)), Color("8f86b8"))
		draw_rect(Rect2(p, Vector2(T, 1)), Color("cfc6f2"))
	if not arena.solid(x, y + 1):
		draw_rect(Rect2(p + Vector2(0, T - 2), Vector2(T, 2)), Color("1a1630"))
	if not arena.solid(x - 1, y):
		draw_rect(Rect2(p, Vector2(1, T)), Color("776ca0"))
	if not arena.solid(x + 1, y):
		draw_rect(Rect2(p + Vector2(T - 1, 0), Vector2(1, T)), Color("1f1a35"))


func _ice(x: int, y: int) -> void:
	var p := Vector2(x * T, y * T)
	draw_rect(Rect2(p, Vector2(T, 5)), Color("7cc8ec"))
	draw_rect(Rect2(p, Vector2(T, 2)), Color("e4f8ff"))
	draw_line(p + Vector2(3, 4), p + Vector2(6, 2), Color.WHITE, 1.0)
	if arena.solid(x, y + 1) or posmod(hash([x, y]), 2) == 0:
		draw_rect(Rect2(p + Vector2(posmod(x * 5, 8), 5), Vector2(2, 2 + posmod(x * 3, 4))), Color("a9e2f8"))
	else:
		for k in 3:   # stalactites
			draw_rect(Rect2(p + Vector2(1 + k * 4, 5), Vector2(2, 3 + posmod(x + k * 2, 4))), Color("a9e2f8"))


func _draw_live() -> void:
	if arena == null:
		return
	for i in arena.kinds.size():
		if arena.kinds[i] == Arena.NORMAL or arena.kinds[i] == Arena.ICE:
			continue
		var c := Vector2i(i % Arena.COLS, i / Arena.COLS)
		var p := Vector2(c * T)
		if arena.kinds[i] == Arena.SPRING:
			_awning(c, p)
		elif arena.broken.has(c):   # le fantôme de la dalle, pour savoir où elle reviendra
			_live.draw_rect(Rect2(p, Vector2(T, 6)), Color(0.85, 0.7, 0.5, 0.35 if arena.broken[c] < 50 and arena.broken[c] % 10 < 5 else 0.1), false, 1.0)
		else:
			_slab(c, p)


func _slab(c: Vector2i, p: Vector2) -> void:
	var worn: bool = arena.cracks.has(c)
	if worn:
		p += Vector2(randf_range(-0.8, 0.8), randf_range(-0.4, 0.6))
	_live.draw_rect(Rect2(p, Vector2(T, 7)), Color("6d4a34"))
	_live.draw_rect(Rect2(p, Vector2(T, 2)), Color("d9a873"))
	_live.draw_rect(Rect2(p + Vector2(0, 6), Vector2(T, 1)), Color("3a251d"))
	_live.draw_line(p + Vector2(T - 0.5, 1), p + Vector2(T - 0.5, 7), Color("3a251d"), 1.0)
	var ink := Color("2a1812")
	_live.draw_line(p + Vector2(3, 1), p + Vector2(5, 4), ink, 1.0)
	if worn:
		_live.draw_line(p + Vector2(5, 4), p + Vector2(4, 7), ink, 1.0)
		_live.draw_line(p + Vector2(8, 0), p + Vector2(7, 3), ink, 1.0)
		_live.draw_line(p + Vector2(7, 3), p + Vector2(10, 6), ink, 1.0)


## Auvent de boutique : toile rayée qui s'enfonce puis renvoie.
func _awning(c: Vector2i, p: Vector2) -> void:
	var dip: float = 4.0 * sin(_springs.get(c, 0.0) * PI)
	var hover := sin(_clock * 3.0) * 0.4
	for k in 3:
		_live.draw_rect(Rect2(p + Vector2(k * 4, dip - 2 + hover), Vector2(4, 6)), Color("e0506a") if (k + c.x) % 2 == 0 else Color("f6ead8"))
		_live.draw_rect(Rect2(p + Vector2(k * 4 + 1, dip + 4 + hover), Vector2(2, 1)), Color("e0506a") if (k + c.x) % 2 == 0 else Color("f6ead8"))
	_live.draw_rect(Rect2(p + Vector2(0, dip - 3 + hover), Vector2(T, 1)), Color.WHITE)
