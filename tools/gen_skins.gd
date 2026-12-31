extends SceneTree
## Dessine les skins provisoires. Ne touche pas aux images existantes, sauf avec --tout.
## Lancement : ./contresort.sh dessiner-skins

const S := 32
var img: Dictionary   # couche -> Image
var ox := 0           # décalage de la case courante

const SKIN := Color("f2c9a0")
const EYE := Color("1b1630")
const SUIT := Color("3a3f5c")
const SUIT_L := Color("565d80")
const BOOT := Color("241f33")
const WOOD := Color("a86b3c")
const TIP := Color("fff6c8")
# Couches teintées : niveaux de gris.
const G1 := Color("ffffff")
const G2 := Color("c4c4c4")
const G3 := Color("8a8a8a")

const COUNTS := {"repos": 4, "course": 6, "saut": 2, "chute": 2, "mur": 2, "dash": 3, "mortel": 4,
	"nuisance": 3, "protection": 3, "renvoi": 4, "fige": 1, "repousse": 2, "rebord": 2, "baisse": 2, "glissade": 2, "dash_haut": 2, "dash_bas": 2, "mort": 5, "victoire": 4}


func _init() -> void:
	for hat: String in ["apprenti", "encapuchonne", "dandy", "punk"]:
		for move: String in COUNTS:
			_strip(hat, move)
	quit()


func _strip(skin: String, move: String) -> void:
	var n: int = COUNTS[move]
	img = {}
	for layer in ["cape", "corps", "chapeau", "baguette"]:
		img[layer] = Image.create(S * n, S, false, Image.FORMAT_RGBA8)
	for i in n:
		ox = i * S
		_figure(skin, _pose(move, i, n))
	for layer: String in img:
		if skin != "apprenti" and layer != "chapeau":
			continue
		var dir := "res://skins/%s/%s" % [skin, layer]
		DirAccess.make_dir_recursive_absolute(dir)
		var path := "%s/%s.png" % [dir, move]
		if "--tout" in OS.get_cmdline_user_args() or not FileAccess.file_exists(path):
			(img[layer] as Image).save_png(path)


## Pose tournée vers la droite. tail : bout de la cape, relatif au cou.
func _pose(move: String, i: int, n: int) -> Dictionary:
	var p := {"bob": 0, "lean": 0, "f1": Vector2(13, 29), "f2": Vector2(18, 29),
		"arm": Vector2(4, 3), "wand": Vector2(3, -3), "tail": Vector2(-5, 11), "flip": 0.0, "shut": false, "low": false}
	var ph := TAU * i / n
	match move:
		"repos":
			p.bob = [0, 0, 1, 1][i]
			p.tail = Vector2(-5 - [0, 1, 1, 0][i], 11)
		"course":
			p.bob = [0, -1, 0, 0, -1, 0][i]
			p.lean = 2
			p.f1 = Vector2(15.5 + cos(ph) * 5.0, 29 - maxf(0.0, sin(ph)) * 4.0)
			p.f2 = Vector2(15.5 - cos(ph) * 5.0, 29 - maxf(0.0, -sin(ph)) * 4.0)
			p.tail = Vector2(-10, 6 + sin(ph) * 2.0)
		"saut":
			p.f1 = Vector2(12, 27)
			p.f2 = Vector2(18, 25)
			p.tail = Vector2(-5 - i, 13)
			p.arm = Vector2(4, 0)
		"chute":
			p.f1 = Vector2(12, 28)
			p.f2 = Vector2(19, 27)
			p.tail = Vector2(-8, -3 - i * 2)
			p.arm = Vector2(5, -1)
		"mur":
			p.f1 = Vector2(17, 25)
			p.f2 = Vector2(18, 29)
			p.arm = Vector2(4, -3)
			p.wand = Vector2(-2, -4)
			p.tail = Vector2(-6, 3 - i * 2)
			p.lean = 1
		"dash":
			p.bob = 2
			p.lean = 4
			p.f1 = Vector2(8, 27 - i)
			p.f2 = Vector2(10, 29 - i)
			p.arm = Vector2(6, 0)
			p.wand = Vector2(4, 0)
			p.tail = Vector2(-13, 2 + i)
		"rebord":
			p.lean = 1
			p.arm = Vector2(4, -5)
			p.wand = Vector2(-3, 3)
			p.f1 = Vector2(14, 30)
			p.f2 = Vector2(17, 29)
			p.tail = Vector2(-5 - i, 11)
		"baisse":
			p.low = true
			p.f1 = Vector2(11, 29)
			p.f2 = Vector2(20, 29)
			p.arm = Vector2(5, 1)
			p.tail = Vector2(-7 - i, 5)
		"glissade":
			p.low = true
			p.lean = -3
			p.f1 = Vector2(24, 29)
			p.f2 = Vector2(22, 27)
			p.arm = Vector2(5, 0)
			p.wand = Vector2(4, -1)
			p.tail = Vector2(-9, 2 - i * 2)
		"dash_haut":
			p.bob = -1
			p.arm = Vector2(2, -9)
			p.wand = Vector2(0, -5)
			p.f1 = Vector2(14, 30)
			p.f2 = Vector2(16, 31)
			p.tail = Vector2(-3 - i, 13)
		"dash_bas":
			p.arm = Vector2(5, -5)
			p.wand = Vector2(2, -4)
			p.f1 = Vector2(15, 30)
			p.f2 = Vector2(16, 30)
			p.tail = Vector2(-5 - i * 2, -8)
			p.shut = false
		"mortel":
			p.lean = [-2, 3, 3, 1][i]
			p.arm = [Vector2(-3, -4), Vector2(7, -1), Vector2(7, -1), Vector2(6, 0)][i]
			p.wand = [Vector2(-3, -4), Vector2(6, 0), Vector2(6, 0), Vector2(5, -1)][i]
			p.f1 = Vector2(11, 29)
			p.f2 = Vector2(20, 29)
			p.tail = [Vector2(-3, 11), Vector2(-12, 3), Vector2(-11, 6), Vector2(-8, 9)][i]
		"nuisance":
			p.lean = 1
			p.arm = [Vector2(3, -3), Vector2(6, 1), Vector2(5, 2)][i]
			p.wand = [Vector2(1, -5), Vector2(4, 2), Vector2(4, 0)][i]
			p.tail = Vector2(-7, 9)
		"protection":
			p.bob = 1
			p.arm = Vector2(4, -3)
			p.wand = Vector2(0, -6)
			p.f1 = Vector2(11, 29)
			p.f2 = Vector2(20, 29)
			p.tail = Vector2(-7 - i, 8)
		"renvoi":
			p.lean = [-1, 2, 3, 1][i]
			p.arm = [Vector2(0, -6), Vector2(5, -5), Vector2(7, 1), Vector2(5, 3)][i]
			p.wand = [Vector2(-4, -3), Vector2(3, -5), Vector2(6, 2), Vector2(3, 5)][i]
			p.f1 = Vector2(10, 29)
			p.f2 = Vector2(20, 29)
			p.tail = [Vector2(-5, 9), Vector2(-9, 2), Vector2(-13, 0), Vector2(-10, 6)][i]
		"fige":
			p.arm = Vector2(5, -4)
			p.wand = Vector2(2, -4)
			p.f1 = Vector2(12, 27)
			p.f2 = Vector2(19, 26)
			p.tail = Vector2(-8, 1)
		"repousse":
			p.lean = -3
			p.arm = Vector2(5, -3)
			p.f1 = Vector2(18, 28)
			p.f2 = Vector2(21, 26 + i)
			p.tail = Vector2(6, 9 - i)
			p.shut = true
		"mort":
			p.flip = -minf(i / 3.0, 1.0) * PI / 2.0
			p.shut = true
			p.arm = Vector2(3, -4)
			p.f1 = Vector2(14, 29)
			p.f2 = Vector2(17, 29)
			p.tail = Vector2(-6, 9)
		"victoire":
			p.bob = [0, -2, -2, 0][i]
			p.arm = Vector2(3, -8)
			p.wand = Vector2(1, -6)
			p.f1 = Vector2(13, 29 - [0, 2, 2, 0][i])
			p.f2 = Vector2(18, 29 - [0, 2, 2, 0][i])
			p.tail = Vector2(-7, 9 - i % 2)
	return p


var _flip := 0.0


func _figure(skin: String, p: Dictionary) -> void:
	_flip = p.flip
	var b := Vector2(0, p.bob)
	var lean := Vector2(p.lean, 0)
	var hip := Vector2(15.5, 25) + b
	var neck := Vector2(15.5, 20) + b + lean * 0.6
	var head := Vector2(16, 17) + b + lean
	if p.low:
		hip = Vector2(15.5, 27)
		neck = Vector2(15.5, 24) + lean * 0.6
		head = Vector2(16, 21) + lean
	var hand: Vector2 = neck + Vector2(1, 1) + p.arm

	# Cape : épaules, puis un pan qui s'évase vers le bout.
	var tail: Vector2 = neck + p.tail
	var side: Vector2 = (tail - neck).normalized().orthogonal()
	_poly("cape", [neck + Vector2(2, -1), neck + Vector2(-3, -1), tail - side * 3.5, tail + side * 3.0], G2)
	_poly("cape", [neck + Vector2(-1, 0), neck + Vector2(-3, 0), tail - side * 3.5, tail - side * 1.0], G3)

	_line("corps", hip + Vector2(-1, 0), p.f1, 2, BOOT)
	_line("corps", hip + Vector2(1, 0), p.f2, 2, BOOT)
	_poly("corps", [neck + Vector2(-2.5, 0), neck + Vector2(3, 0), hip + Vector2(3, 1.5), hip + Vector2(-2.5, 1.5)], SUIT)
	_line("corps", neck + Vector2(1, 0), hip + Vector2(1, 0), 1, SUIT_L)
	_disc("corps", head, 3.2, SKIN)
	if p.shut:
		_line("corps", head + Vector2(0, 0), head + Vector2(2, 0), 1, EYE)
	else:
		_dot("corps", head + Vector2(2, 0), EYE)
		_dot("corps", head + Vector2(2, -1), EYE)
	# Col de la cape, par-dessus le buste.
	_line("chapeau", neck + Vector2(-3, 0), neck + Vector2(3, 0), 1, G1)

	_line("corps", neck + Vector2(0, 1), hand, 2, SUIT_L)
	_disc("corps", hand, 1.0, SKIN)
	_line("baguette", hand, hand + p.wand, 1, WOOD)
	_dot("baguette", hand + p.wand, TIP)

	match skin:
		"apprenti":
			_poly("chapeau", [head + Vector2(-3, -2), head + Vector2(4, -2), head + Vector2(-1, -10), head + Vector2(-4, -9)], G2)
			_line("chapeau", head + Vector2(-5, -2), head + Vector2(6, -2), 1, G1)
			_line("chapeau", head + Vector2(-3, -3), head + Vector2(3, -3), 1, G3)
		"encapuchonne":
			_poly("chapeau", [head + Vector2(3, -4), head + Vector2(-1, -5.5), head + Vector2(-6, -3), head + Vector2(-5, 3), head + Vector2(-1, 4), head + Vector2(-1, -2), head + Vector2(3, -2)], G2)
			_line("chapeau", head + Vector2(-1, -2), head + Vector2(3, -3), 1, G1)
		"dandy":
			_poly("chapeau", [head + Vector2(-3, -2), head + Vector2(3.5, -2), head + Vector2(3.5, -9), head + Vector2(-3, -9)], G3)
			_line("chapeau", head + Vector2(-3, -4), head + Vector2(3, -4), 1, G1)
			_line("chapeau", head + Vector2(-5, -2), head + Vector2(5, -2), 1, G2)
		"punk":
			for k in 4:
				_line("chapeau", head + Vector2(-3 + k * 2, -2), head + Vector2(-5 + k * 2, -7 - (k % 2)), 1, G1)
				_line("chapeau", head + Vector2(-2 + k * 2, -2), head + Vector2(-4 + k * 2, -6), 1, G2)


func _dot(layer: String, v: Vector2, c: Color) -> void:
	if _flip != 0.0:
		var pivot := Vector2(16, 28)
		v = pivot + (v - pivot).rotated(_flip) + Vector2(5, 0) * absf(_flip)
	var q := Vector2i(roundi(v.x), roundi(v.y))
	if q.x >= 0 and q.y >= 0 and q.x < S and q.y < S:
		(img[layer] as Image).set_pixel(ox + q.x, q.y, c)


func _line(layer: String, a: Vector2, b: Vector2, width: int, c: Color) -> void:
	var n := maxi(1, ceili(a.distance_to(b) * 2.0))
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		for w in width:
			_dot(layer, p + Vector2(w, 0), c)


func _disc(layer: String, o: Vector2, r: float, c: Color) -> void:
	for y in range(-4, 5):
		for x in range(-4, 5):
			if Vector2(x, y).length() <= r:
				_dot(layer, o + Vector2(x, y), c)


func _poly(layer: String, pts: Array, c: Color) -> void:
	var poly := PackedVector2Array(pts)
	for y2 in S * 2:
		for x2 in S * 2:
			var v := Vector2(x2, y2) * 0.5
			if Geometry2D.is_point_in_polygon(v, poly):
				_dot(layer, v, c)
