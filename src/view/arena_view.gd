class_name ArenaView extends Node2D
## Murs et tuiles spéciales : glace, dalles fragiles, auvents. Un matériau par arène.
## Seuls les bords sont détaillés. Le cœur des blocs reste presque uni, pour laisser la vedette à l'action.
## Les briques ne sont redessinées que si l'arène change ; les tuiles vivantes ont leur propre couche.

const T := Arena.TILE
## coeur : fond uni ; face : bords ; joint : traits ; haut, arete : dessus éclairé ; clair, ombre : côtés.
const STYLES := [
	{"motif": "brique", "coeur": "332c4d", "face": "4a4068", "joint": "2a2440", "haut": "8f86b8", "arete": "cfc6f2", "clair": "776ca0", "ombre": "1f1a35"},
	{"motif": "pierre", "coeur": "2c3547", "face": "46546b", "joint": "28303f", "haut": "8da0b5", "arete": "d3e2ea", "clair": "6f8299", "ombre": "1a202d"},
	{"motif": "planche", "coeur": "3a2a2c", "face": "5e4238", "joint": "352423", "haut": "a87a52", "arete": "e6bd85", "clair": "80604a", "ombre": "241719"},
	{"motif": "ardoise", "coeur": "223a40", "face": "35565a", "joint": "1c3036", "haut": "6fa39a", "arete": "b9e6d2", "clair": "51807c", "ombre": "142429"},
	{"motif": "metal", "coeur": "37303a", "face": "54474f", "joint": "2b242c", "haut": "b5785a", "arete": "f0b88c", "clair": "85655f", "ombre": "1d181f"},
]

var arena: Arena
var style: Dictionary = STYLES[0]
var _version := -1
var _live := Node2D.new()
var _springs := {}             # case -> compression du ressort
var _clock := 0.0


func _init() -> void:
	add_child(_live)
	_live.draw.connect(_draw_live)


func setup(a: Arena, look := 0) -> void:
	arena = a
	style = STYLES[posmod(look, STYLES.size())]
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
				_wall(x, y)
				if arena.kind(x, y) == Arena.ICE:
					_ice(x, y)


func _inside(x: int, y: int) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if not arena.solid(x + dx, y + dy):
				return false
	return true


func _wall(x: int, y: int) -> void:
	var p := Vector2(x * T, y * T)
	var n := posmod(hash([x, y]), 12)
	if _inside(x, y):
		var core := Color(style.coeur)
		draw_rect(Rect2(p, Vector2(T, T)), core)
		if n == 0:   # une marque à peine visible, de loin en loin
			draw_rect(Rect2(p + Vector2(3, 5), Vector2(5, 1)), core.lightened(0.07))
		return
	draw_rect(Rect2(p, Vector2(T, T)), Color(style.face))
	_pattern(p, x, y, n)
	if not arena.solid(x, y + 1):
		draw_rect(Rect2(p + Vector2(0, T - 2), Vector2(T, 2)), Color(style.ombre))
	if not arena.solid(x - 1, y):
		draw_rect(Rect2(p, Vector2(1, T)), Color(style.clair))
	if not arena.solid(x + 1, y):
		draw_rect(Rect2(p + Vector2(T - 1, 0), Vector2(1, T)), Color(style.ombre))
	if not arena.solid(x, y - 1):
		draw_rect(Rect2(p, Vector2(T, 3)), Color(style.haut))
		draw_rect(Rect2(p, Vector2(T, 1)), Color(style.arete))
		draw_rect(Rect2(p + Vector2(0, 3), Vector2(T, 1)), Color(style.joint))


## Traits du matériau, seulement sur les tuiles de bord.
func _pattern(p: Vector2, x: int, y: int, n: int) -> void:
	var joint := Color(style.joint)
	var face := Color(style.face)
	match style.motif:
		"brique":
			for row in 2:
				draw_rect(Rect2(p + Vector2(0, 5 + row * 6), Vector2(T, 1)), joint)
				draw_rect(Rect2(p + Vector2(2 if (row + x) % 2 == 0 else 8, row * 6), Vector2(1, 5)), joint)
			if n < 3:
				draw_rect(Rect2(p + Vector2(3, 7), Vector2(5, 4)), face.lightened(0.07))
		"pierre":   # gros blocs, deux tuiles de large
			draw_rect(Rect2(p + Vector2(0, T - 1), Vector2(T, 1)), joint)
			if (x + y) % 2 == 0:
				draw_rect(Rect2(p, Vector2(1, T)), joint)
			elif n < 4:
				draw_rect(Rect2(p + Vector2(4, 6), Vector2(2, 1)), face.darkened(0.15))
		"planche":
			draw_rect(Rect2(p + Vector2(0, 6), Vector2(T, 1)), joint)
			if n < 4:
				draw_rect(Rect2(p + Vector2(5, 0), Vector2(1, 6)), joint)
			draw_rect(Rect2(p + Vector2(n % 6, 9), Vector2(5, 1)), face.darkened(0.12))
		"ardoise":
			for k in 2:
				draw_arc(p + Vector2(3 + k * 6, 4), 3.0, 0, PI, 6, joint, 1.0)
				draw_arc(p + Vector2(k * 6, 9), 3.0, 0, PI, 6, joint, 1.0)
		"metal":
			if x % 2 == 0:
				draw_rect(Rect2(p, Vector2(1, T)), joint)
				draw_rect(Rect2(p + Vector2(3, 5), Vector2(1, 1)), Color(style.clair))
				draw_rect(Rect2(p + Vector2(3, 9), Vector2(1, 1)), Color(style.clair))
			if n < 2:
				draw_rect(Rect2(p + Vector2(6, 5), Vector2(2, 5)), Color(style.haut).darkened(0.45))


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
