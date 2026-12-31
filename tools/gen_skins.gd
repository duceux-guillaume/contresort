extends SceneTree
## Dessine les pièces de skins/pieces/<couche>/<variante>/<animation>.png.
## Ne touche pas aux images existantes, sauf avec --tout. Lancement : ./contresort.sh dessiner-skins
## Une pose par image, commune à toutes les pièces ; cape et pointe du chapeau suivent par ressorts.

const S := 32
const SKIN := Color("f2c9a0")
const SKIN_D := Color("d39a72")
const EYE := Color("1b1630")
const SUIT := Color("3a3f5c")
const SUIT_L := Color("565d80")
const SUIT_D := Color("272b42")
const BOOT := Color("241f33")
const HAIR := Color("5a3a28")
const HAIR_L := Color("7d5638")
const WOOD := Color("a86b3c")
const TIP := Color("fff6c8")
# Couches teintées : niveaux de gris.
const G1 := Color("ffffff")
const G2 := Color("c4c4c4")
const G3 := Color("8a8a8a")
const G4 := Color("5e5e5e")

const COUNTS := {"repos": 6, "course": 8, "saut": 4, "chute": 4, "mur": 3, "rebord": 4, "baisse": 4, "glissade": 3,
	"dash": 4, "dash_haut": 3, "dash_bas": 3, "vise": 4, "mortel": 6, "nuisance": 5, "protection": 4, "renvoi": 6,
	"fige": 1, "repousse": 4, "mort": 7, "victoire": 8}
const LOOPS := ["repos", "course", "chute", "mur", "rebord", "baisse", "glissade", "dash_haut", "dash_bas", "vise", "repousse", "victoire"]
const PIECES := {
	"cape": ["longue", "courte", "dechiree", "echarpe"],
	"corps": ["costume", "robe", "manteau", "armure"],
	"tete": ["court", "long", "barbe", "masque"],
	"chapeau": ["pointu", "capuche", "haut", "crete", "melon", "couronne", "casquette", "cornes", "turban", "sorciere"],
	"baguette": ["droite", "tordue", "baton"],
}

var _img: Image
var _ox := 0
var _flip := 0.0


func _init() -> void:
	var made := 0
	for move: String in COUNTS:
		var poses := _poses(move)
		for layer: String in PIECES:
			for piece: String in PIECES[layer]:
				var dir := "res://skins/pieces/%s/%s" % [layer, piece]
				var path := "%s/%s.png" % [dir, move]
				if FileAccess.file_exists(path) and not "--tout" in OS.get_cmdline_user_args():
					continue
				DirAccess.make_dir_recursive_absolute(dir)
				_img = Image.create(S * poses.size(), S, false, Image.FORMAT_RGBA8)
				for i in poses.size():
					_ox = i * S
					_flip = poses[i].flip
					call("_" + layer, piece, poses[i])
				_img.save_png(path)
				made += 1
	print(made, " images dessinées")
	quit()


# --- Poses ---

func _poses(move: String) -> Array:
	var n: int = COUNTS[move]
	var out := []
	for i in n:
		out.append(_joints(_pose(move, i, n)))
	# Ressorts : on joue l'animation en boucle jusqu'à ce que le tissu trouve son rythme.
	var rope := []
	for k in 6:
		rope.append(out[0].neck + Vector2(-2.0 - k * 0.6, k * 2.6))
	var speeds := []
	speeds.resize(6)
	speeds.fill(Vector2.ZERO)
	var tip: Vector2 = Vector2(-2, -8)
	var tip_v := Vector2.ZERO
	var turns := 6 if move in LOOPS else 1
	if turns == 1:
		_settle(out[0], rope, speeds, 40)
		tip = _tip_rest(out[0])
	for turn in turns:
		for i in n:
			var p: Dictionary = out[i]
			var last: Dictionary = out[posmod(i - 1, n)] if i > 0 or turn > 0 else p
			for sub in 6:
				var neck: Vector2 = last.neck.lerp(p.neck, (sub + 1) / 6.0)
				_cloth(neck, p, rope, speeds)
				var pull: Vector2 = _tip_rest(p) + p.wind * 0.55 - (p.head - last.head) * 0.8
				tip_v = (tip_v + (pull - tip) * 0.16) * 0.78
				tip += tip_v
			p.rope = rope.duplicate()
			p.tip = tip
	return out


func _tip_rest(p: Dictionary) -> Vector2:
	return Vector2(-3 - p.lean * 0.5, -8)


func _settle(p: Dictionary, rope: Array, speeds: Array, n: int) -> void:
	for i in n:
		_cloth(p.neck, p, rope, speeds)


## Un pas de tissu : gravité, vent, puis longueur constante entre les points.
func _cloth(neck: Vector2, p: Dictionary, rope: Array, speeds: Array) -> void:
	rope[0] = neck + Vector2(-1.5, 0)
	for k in range(1, 6):
		var before: Vector2 = rope[k]
		speeds[k] = (speeds[k] + Vector2(0, 0.16) + p.wind * (0.05 + k * 0.012)) * 0.82
		rope[k] += speeds[k]
		var link: Vector2 = rope[k] - rope[k - 1]
		rope[k] = rope[k - 1] + (link.normalized() if link.length() > 0.01 else Vector2.DOWN) * 2.5
		rope[k].y = minf(rope[k].y, 29.5)
		if p.wind.x <= 0.0:   # le tissu ne traverse pas le corps
			rope[k].x = minf(rope[k].x, neck.x - 1.0)
		speeds[k] = (rope[k] - before) * 0.9


func _joints(p: Dictionary) -> Dictionary:
	var b := Vector2(0, p.bob)
	var lean := Vector2(p.lean, 0)
	p.hip = Vector2(15.5, 25) + b
	p.neck = Vector2(15.5, 20) + b + lean * 0.6
	p.head = Vector2(16, 17) + b + lean
	if p.low:
		p.hip = Vector2(15.5, 27)
		p.neck = Vector2(15.5, 24) + lean * 0.6 + b
		p.head = Vector2(16, 21) + lean + b
	p.hand = p.neck + Vector2(1, 1) + p.arm
	return p


## Une pose, tournée vers la droite. wind : souffle ressenti par le tissu.
func _pose(move: String, i: int, n: int) -> Dictionary:
	var p := {"bob": 0.0, "lean": 0.0, "f1": Vector2(13, 29), "f2": Vector2(18, 29), "arm": Vector2(4, 3), "wand": Vector2(3, -3),
		"arm2": Vector2(-3, 4), "wind": Vector2(-0.6, 0), "flip": 0.0, "shut": false, "low": false, "smear": []}
	var u := float(i) / n
	var ph := TAU * u
	var k := float(i) / maxf(1.0, n - 1)
	match move:
		"repos":
			p.bob = roundf(0.5 - 0.5 * cos(ph))
			p.wind = Vector2(-1.2 - sin(ph) * 0.9, 0)
			p.arm = Vector2(4, 3 + p.bob * 0.5)
			p.shut = i == n - 1
		"course":
			p.bob = -absf(sin(ph)) * 1.6
			p.lean = 2.0
			p.f1 = _step(ph)
			p.f2 = _step(ph + PI)
			p.arm = Vector2(4 + sin(ph) * 1.5, 1.5)
			p.arm2 = Vector2(-3 - sin(ph) * 3.0, 3)
			p.wand = Vector2(3, -2 - sin(ph))
			p.wind = Vector2(-5.0, -0.8 + sin(ph * 2.0) * 1.2)
		"saut":
			p.bob = -k
			p.f1 = Vector2(12, lerpf(29, 26, k))
			p.f2 = Vector2(18, lerpf(28, 24.5, k))
			p.arm = Vector2(4, lerpf(3, -1, k))
			p.arm2 = Vector2(-4, lerpf(3, 0, k))
			p.wind = Vector2(-1.5, 3.0)
		"chute":
			p.f1 = Vector2(12 + sin(ph) * 0.7, 28)
			p.f2 = Vector2(19, 27 + cos(ph) * 0.7)
			p.arm = Vector2(5, -2 + sin(ph) * 0.8)
			p.arm2 = Vector2(-5, -2 - sin(ph) * 0.8)
			p.wind = Vector2(-1.6, -6.0 + sin(ph) * 1.5)
		"mur":
			p.lean = 1.0
			p.f1 = Vector2(17, 25 + sin(ph) * 0.6)
			p.f2 = Vector2(18, 29)
			p.arm = Vector2(4, -4)
			p.wand = Vector2(-2, -4)
			p.wind = Vector2(-2.0, -3.0 + sin(ph) * 1.4)
		"rebord":
			p.lean = 1.0
			p.arm = Vector2(4, -5)
			p.wand = Vector2(-3, 3)
			p.f1 = Vector2(14 + sin(ph) * 1.2, 30)
			p.f2 = Vector2(17 + sin(ph + 0.8) * 0.9, 29)
			p.wind = Vector2(-1.2 - sin(ph) * 1.0, 0)
		"baisse":
			p.low = true
			p.bob = roundf(0.5 - 0.5 * cos(ph)) * 0.5
			p.f1 = Vector2(11, 29)
			p.f2 = Vector2(20, 29)
			p.arm = Vector2(5, 1)
			p.wind = Vector2(-2.2 - sin(ph) * 0.7, 0)
		"glissade":
			p.low = true
			p.lean = -3.0
			p.f1 = Vector2(24, 29)
			p.f2 = Vector2(22, 27 - (i % 2) * 0.6)
			p.arm = Vector2(5, 0)
			p.wand = Vector2(4, -1)
			p.wind = Vector2(-7, -1.0 + sin(ph) * 2.0)
		"dash":
			p.bob = [1, 2, 2, 1][i]
			p.lean = [2, 5, 5, 3][i]
			p.f1 = [Vector2(10, 29), Vector2(7, 26), Vector2(6, 25), Vector2(9, 27)][i]
			p.f2 = [Vector2(19, 27), Vector2(9, 28), Vector2(9, 27), Vector2(12, 29)][i]
			p.arm = Vector2(6, 0)
			p.arm2 = Vector2(-5, 1)
			p.wand = Vector2(4, 0)
			p.wind = Vector2(-10, -0.5)
		"dash_haut":
			p.bob = -1.0
			p.arm = Vector2(2, -9)
			p.arm2 = Vector2(-2, 5)
			p.wand = Vector2(0, -5)
			p.f1 = Vector2(14, 30)
			p.f2 = Vector2(16, 31 - i % 2)
			p.wind = Vector2(-1.0 + sin(ph), 7)
		"dash_bas":
			p.arm = Vector2(5, -5)
			p.arm2 = Vector2(-5, -5)
			p.wand = Vector2(2, -4)
			p.f1 = Vector2(15, 30)
			p.f2 = Vector2(16, 30)
			p.wind = Vector2(-1.5 + sin(ph) * 1.5, -10)
		"vise":   # geste d'un adversaire avant son tir : baguette haute, bien visible
			p.lean = -1.5
			p.bob = (i % 2) * 0.6
			p.arm = Vector2(5, -8)
			p.arm2 = Vector2(5, 1)
			p.wand = [Vector2(2, -5), Vector2(1, -5), Vector2(2, -5), Vector2(3, -5)][i]
			p.f1 = Vector2(11, 29)
			p.f2 = Vector2(20, 29)
			p.wind = Vector2(-2.0 + sin(ph) * 2.0, -2.5)
		"mortel":
			p.lean = [-3, 1, 4, 4, 3, 1][i]
			p.bob = [0, 0, 1, 1, 0, 0][i]
			p.arm = [Vector2(-4, -5), Vector2(3, -7), Vector2(8, -1), Vector2(8, 0), Vector2(7, 0), Vector2(5, 2)][i]
			p.wand = [Vector2(-4, -3), Vector2(1, -6), Vector2(6, 0), Vector2(6, 0), Vector2(5, 0), Vector2(4, -2)][i]
			p.arm2 = [Vector2(4, 1), Vector2(0, 2), Vector2(-5, 0), Vector2(-5, 0), Vector2(-4, 2), Vector2(-3, 4)][i]
			p.f1 = Vector2([12, 11, 9, 9, 10, 12][i], 29)
			p.f2 = Vector2([18, 19, 22, 22, 21, 19][i], 29)
			p.wind = [Vector2(-1, 0), Vector2(-3, 0), Vector2(-10, -4), Vector2(-9, -3), Vector2(-5, -1), Vector2(-2, 0)][i]
			if i == 2:
				p.smear = [Vector2(-2, -13), Vector2(4, -13), Vector2(9, -9), Vector2(12, -3)]
			elif i == 3:
				p.smear = [Vector2(8, -9), Vector2(11, -5)]
		"nuisance":
			p.lean = [0, 1, 2, 1, 0][i]
			p.arm = [Vector2(3, -4), Vector2(5, -3), Vector2(7, 1), Vector2(6, 2), Vector2(5, 3)][i]
			p.wand = [Vector2(0, -5), Vector2(3, -4), Vector2(5, 1), Vector2(4, 1), Vector2(3, -2)][i]
			p.f1 = Vector2(12, 29)
			p.f2 = Vector2(19, 29)
			p.wind = [Vector2(-1, 0), Vector2(-3, 0), Vector2(-5, 0), Vector2(-3, 0), Vector2(-2, 0)][i]
		"protection":
			p.bob = [0, 1, 1, 1][i]
			p.lean = [0, 1, 1, 0][i]
			p.arm = [Vector2(4, 0), Vector2(5, -4), Vector2(5, -4), Vector2(5, -3)][i]
			p.wand = [Vector2(2, -4), Vector2(0, -6), Vector2(1, -6), Vector2(0, -6)][i]
			p.arm2 = Vector2(4, 1)
			p.f1 = Vector2(10, 29)
			p.f2 = Vector2(20, 29)
			p.wind = Vector2(-4 + i, -1.0)
		"renvoi":
			p.lean = [-2, 0, 3, 4, 2, 0][i]
			p.arm = [Vector2(-1, -6), Vector2(3, -7), Vector2(7, -3), Vector2(7, 2), Vector2(5, 4), Vector2(4, 3)][i]
			p.wand = [Vector2(-5, -2), Vector2(0, -6), Vector2(5, -4), Vector2(6, 2), Vector2(3, 5), Vector2(3, 0)][i]
			p.f1 = Vector2([11, 10, 9, 9, 10, 12][i], 29)
			p.f2 = Vector2([18, 19, 21, 22, 20, 19][i], 29)
			p.wind = [Vector2(2, 0), Vector2(-3, -2), Vector2(-9, -5), Vector2(-9, -3), Vector2(-5, 0), Vector2(-2, 0)][i]
			if i == 2:
				p.smear = [Vector2(-5, -9), Vector2(0, -13), Vector2(7, -11), Vector2(12, -6)]
			elif i == 3:
				p.smear = [Vector2(12, -7), Vector2(14, -1), Vector2(12, 5)]
		"fige":
			p.arm = Vector2(5, -4)
			p.arm2 = Vector2(-5, -3)
			p.wand = Vector2(2, -4)
			p.f1 = Vector2(12, 27)
			p.f2 = Vector2(19, 26)
			p.wind = Vector2(-4, -3)
		"repousse":
			p.lean = -3.0 + sin(ph)
			p.arm = Vector2(5, -3 + sin(ph) * 1.5)
			p.arm2 = Vector2(4, -2 - sin(ph) * 1.5)
			p.f1 = Vector2(17, 29)
			p.f2 = Vector2(20, 28 + sin(ph))
			p.wind = Vector2(5, -0.5)
			p.shut = true
		"mort":
			p.flip = -[0.0, 0.25, 0.6, 0.95, 1.08, 0.97, 1.0][i] * PI / 2.0
			p.shut = true
			p.arm = Vector2(3, [-6, -5, -4, -3, -3, -2, -2][i])
			p.arm2 = Vector2(-3, [-4, -4, -3, -2, 0, 1, 1][i])
			p.wand = Vector2(3, [-4, -3, -1, 1, 2, 2, 2][i])
			p.f1 = Vector2([13, 14, 15, 15, 14, 14, 14][i], [27, 27, 28, 28, 29, 29, 29][i])
			p.f2 = Vector2([19, 20, 20, 19, 18, 17, 17][i], [26, 26, 27, 28, 28, 29, 29][i])
			p.wind = Vector2(4.0 - i, -2)
		"victoire":
			var hop := maxf(0.0, sin(ph)) * 4.0
			p.bob = -hop
			p.arm = Vector2(3 + sin(ph * 2.0) * 1.5, -8)
			p.arm2 = Vector2(-4, -3 - hop)
			p.wand = Vector2(1 + sin(ph * 2.0) * 3.0, -5)
			p.f1 = Vector2(13 - hop * 0.3, 29 - hop * 0.8)
			p.f2 = Vector2(18 + hop * 0.3, 29 - hop)
			p.wind = Vector2(-1.5, -cos(ph) * 4.0)
	return p


## Pied d'une foulée : appui au sol vers l'arrière, retour levé vers l'avant.
func _step(ph: float) -> Vector2:
	var a := fposmod(ph, TAU)
	if a < PI:   # en l'air, vers l'avant
		return Vector2(15.5 - cos(a) * 6.0, 29 - sin(a) * 4.5)
	return Vector2(15.5 + cos(a - PI) * 6.0, 29)


# --- Pièces ---

func _cape(piece: String, p: Dictionary) -> void:
	var r: Array = p.rope
	match piece:
		"echarpe":
			for k in 5:
				_line(r[k], r[k + 1], 2, G1 if k % 2 == 0 else G3)
				if k < 4:
					_line(r[k] + Vector2(1, 1), r[k + 1] + Vector2(1.5, 0.5), 1, G2)
			return
	var last := 3 if piece == "courte" else 5
	var left := []
	var right := []
	for k in last + 1:
		var way: Vector2 = (r[mini(k + 1, last)] - r[maxi(k - 1, 0)]).normalized()
		var half := 1.6 + k * (0.75 if piece == "courte" else 0.55)
		var side := way.orthogonal() * half
		left.append(r[k] + side)
		right.append(r[k] - side)
	left[0] = p.neck + Vector2(3, -1)
	right[0] = p.neck + Vector2(-3, -1)
	for k in last:
		_poly([left[k], left[k + 1], right[k + 1], right[k]], G2)
		_poly([right[k], right[k + 1], right[k + 1].lerp(left[k + 1], 0.35), right[k].lerp(left[k], 0.35)], G3)
	_line(left[last], right[last], 1, G4)
	if piece == "dechiree":
		for q: float in [0.2, 0.55, 0.85]:
			var at: Vector2 = left[last].lerp(right[last], q)
			var up: Vector2 = (r[last - 1] - r[last]) * (1.3 if q == 0.55 else 0.8)
			_line(at, at + up, 1, Color.TRANSPARENT)


func _leg(from: Vector2, to: Vector2, c: Color) -> void:
	var mid: Vector2 = from.lerp(to, 0.5)
	var bend: float = maxf(0.0, 5.0 - from.distance_to(to)) * 0.7
	var knee := mid + Vector2(bend, -bend * 0.2)
	_line(from, knee, 2, c)
	_line(knee, to, 2, c)
	_line(to, to + Vector2(2, 0), 1, BOOT)
	_line(to + Vector2(0, -1), to + Vector2(1, -1), 1, BOOT)


func _corps(piece: String, p: Dictionary) -> void:
	var hip: Vector2 = p.hip
	var neck: Vector2 = p.neck
	# Bras arrière.
	_line(neck + Vector2(-1, 1), neck + Vector2(-1, 1) + p.arm2, 2, SUIT_D)
	_dot(neck + Vector2(-1, 1) + p.arm2, SKIN_D)
	_leg(hip + Vector2(-1, 0), p.f1, SUIT_D)
	_leg(hip + Vector2(1, 0), p.f2, SUIT_D if piece == "robe" else SUIT)
	match piece:
		"costume":
			_poly([neck + Vector2(-2.5, 0), neck + Vector2(3, 0), hip + Vector2(3, 1.5), hip + Vector2(-2.5, 1.5)], SUIT)
			_line(neck + Vector2(1, 0), hip + Vector2(1, 0), 1, SUIT_L)
		"robe":
			var sway: Vector2 = Vector2(clampf(p.wind.x * 0.35, -3, 2), 0)
			var hem: float = 27.5 if p.low else minf(28.0, maxf(p.f1.y, p.f2.y) - 0.5)
			var h: Vector2 = Vector2(hip.x, hem) + sway
			_poly([neck + Vector2(-2.5, 0), neck + Vector2(3, 0), h + Vector2(5, 0), h + Vector2(-4.5, 0)], SUIT)
			_line(neck + Vector2(1, 1), h + Vector2(2, 0), 1, SUIT_L)
			_line(h + Vector2(-4, 0), h + Vector2(4, 0), 1, SUIT_L)
			_line(hip + Vector2(-3, -1), hip + Vector2(3, -1), 1, SUIT_D)
		"manteau":
			var sway: Vector2 = Vector2(clampf(p.wind.x * 0.4, -4, 2), 0)
			var h: Vector2 = hip + Vector2(0, 0.5 if p.low else 2.5) + sway
			_poly([neck + Vector2(-3, 0), neck + Vector2(0, 0), h + Vector2(-0.5, 0), h + Vector2(-5, 0)], SUIT)
			_poly([neck + Vector2(0.5, 0), neck + Vector2(3.5, 0), hip + Vector2(4, 2), hip + Vector2(1.5, 2)], SUIT)
			_line(neck + Vector2(0.5, 0), hip + Vector2(0.5, 0), 1, SUIT_L)
			_dot(neck + Vector2(2, 2), SUIT_L)
			_dot(neck + Vector2(2, 4), SUIT_L)
		"armure":
			_poly([neck + Vector2(-3.5, 0), neck + Vector2(4, 0), hip + Vector2(3, 1.5), hip + Vector2(-2.5, 1.5)], SUIT)
			_disc(neck + Vector2(-3, 1), 1.8, SUIT_L)
			_disc(neck + Vector2(3.5, 1), 1.8, SUIT_L)
			_line(neck + Vector2(-1.5, 3), neck + Vector2(2.5, 3), 1, SUIT_L)
			_line(hip + Vector2(-2, 1), hip + Vector2(3, 1), 1, SUIT_D)
	# Tête.
	var head: Vector2 = p.head
	_disc(head, 3.2, SKIN)
	_line(head + Vector2(-2, 2), head + Vector2(1, 2), 1, SKIN_D)
	if p.shut:
		_line(head + Vector2(1, 0), head + Vector2(2, 0), 1, EYE)
	else:
		_dot(head + Vector2(2, 0), EYE)
		_dot(head + Vector2(2, -1), EYE)
	# Bras avant.
	_line(neck + Vector2(0, 1), p.hand, 2, SUIT_L)
	_disc(p.hand, 1.0, SKIN)


func _tete(piece: String, p: Dictionary) -> void:
	var head: Vector2 = p.head
	var drag := Vector2(clampf(p.wind.x * 0.3, -3, 1.5), clampf(p.wind.y * 0.3, -3, 1))
	match piece:
		"court":
			_line(head + Vector2(-3, -2), head + Vector2(2, -3), 1, HAIR)
			_line(head + Vector2(-3, -1), head + Vector2(-3, 1), 1, HAIR)
			_line(head + Vector2(-2, -1), head + Vector2(-1, -2), 1, HAIR_L)
		"long":
			_line(head + Vector2(-3, -2), head + Vector2(2, -3), 1, HAIR)
			_poly([head + Vector2(-1, -2), head + Vector2(-4, -2), head + Vector2(-5, 6) + drag, head + Vector2(-2, 6) + drag], HAIR)
			_line(head + Vector2(-3, -1), head + Vector2(-3, 5) + drag, 1, HAIR_L)
		"barbe":
			_line(head + Vector2(-3, -1), head + Vector2(-2, 2), 1, HAIR)
			_poly([head + Vector2(-2, 1.5), head + Vector2(3.5, 1), head + Vector2(3, 5) + drag * 0.5, head + Vector2(1, 7) + drag * 0.7], HAIR)
			_line(head + Vector2(1, 2), head + Vector2(1.5, 5) + drag * 0.5, 1, HAIR_L)
		"masque":
			_poly([head + Vector2(-0.5, -2), head + Vector2(3.8, -2), head + Vector2(3.8, 2), head + Vector2(1.5, 4), head + Vector2(-0.5, 2)], HAIR_L)
			_line(head + Vector2(1, 0), head + Vector2(3, 0), 1, TIP)
			_line(head + Vector2(-3, 0), head + Vector2(-1, 0), 1, HAIR)


func _chapeau(piece: String, p: Dictionary) -> void:
	var h: Vector2 = p.head
	var tip: Vector2 = h + p.tip
	# Col de la cape, par-dessus le buste.
	_line(p.neck + Vector2(-3, 0), p.neck + Vector2(3, 0), 1, G1)
	match piece:
		"pointu":
			var mid: Vector2 = h + Vector2(0, -5) + (p.tip + Vector2(3, 8)) * 0.3
			_poly([h + Vector2(-3, -2), h + Vector2(4, -2), mid + Vector2(2, 0), mid + Vector2(-2.5, 0)], G2)
			_poly([mid + Vector2(2, 0.5), mid + Vector2(-2.5, 0.5), tip + Vector2(-0.5, 0), tip + Vector2(1, 0)], G2)
			_line(mid + Vector2(-2, 0), tip, 1, G3)
			_line(h + Vector2(-5, -2), h + Vector2(6, -2), 1, G1)
			_line(h + Vector2(-3, -3), h + Vector2(3, -3), 1, G3)
		"sorciere":
			var mid: Vector2 = h + Vector2(-0.5, -6) + (p.tip + Vector2(3, 8)) * 0.3
			_poly([h + Vector2(-3.5, -2), h + Vector2(4, -2), mid + Vector2(1.5, 0), mid + Vector2(-2, 0)], G3)
			_line(mid, tip + Vector2(-1, 2), 2, G3)
			_line(tip + Vector2(-1, 2), tip + Vector2(-3, 4), 1, G2)
			_line(h + Vector2(-8, -1), h + Vector2(8, -2), 1, G2)
			_line(h + Vector2(-5, -2), h + Vector2(6, -3), 1, G2)
			_line(h + Vector2(-3, -4), h + Vector2(3, -4), 1, G1)
		"capuche":
			var back: Vector2 = h + Vector2(-6, 0) + (p.tip + Vector2(3, 8)) * 0.4
			_poly([h + Vector2(3, -4), h + Vector2(-1, -5.5), back + Vector2(0, -3), back + Vector2(1, 3), h + Vector2(-1, 4), h + Vector2(-1, -2), h + Vector2(3, -2)], G2)
			_line(h + Vector2(-1, -2), h + Vector2(3, -3), 1, G1)
			_line(back + Vector2(1, 0), h + Vector2(-2, 3), 1, G3)
		"haut":
			var sway: float = (p.tip as Vector2).x * 0.12 + 0.4
			_poly([h + Vector2(-3, -2), h + Vector2(3.5, -2), h + Vector2(4 + sway, -9), h + Vector2(-3.5 + sway, -9)], G3)
			_line(h + Vector2(-3, -4), h + Vector2(3, -4), 1, G1)
			_line(h + Vector2(-5, -2), h + Vector2(5, -2), 1, G2)
			_line(h + Vector2(-3 + sway, -9), h + Vector2(3.5 + sway, -9), 1, G2)
		"melon":
			_disc(h + Vector2(0, -3), 3.4, G3)
			_line(h + Vector2(-5, -2), h + Vector2(5, -2), 1, G2)
			_line(h + Vector2(-5, -3), h + Vector2(-4, -3), 1, G2)
			_line(h + Vector2(4, -3), h + Vector2(5, -3), 1, G2)
			_line(h + Vector2(-1, -6), h + Vector2(1, -6), 1, G1)
		"crete":
			for k in 4:
				var base: Vector2 = h + Vector2(-3 + k * 2, -2)
				var end: Vector2 = base + Vector2(-2, -5 - k % 2) + (p.tip + Vector2(3, 8)) * 0.35
				_line(base, end, 1, G1)
				_line(base + Vector2(1, 0), end + Vector2(1, 1), 1, G2)
		"couronne":
			_line(h + Vector2(-3, -3), h + Vector2(3, -3), 1, G2)
			_line(h + Vector2(-3, -4), h + Vector2(3, -4), 1, G3)
			for k: int in [-3, 0, 3]:
				_line(h + Vector2(k, -5), h + Vector2(k, -7), 1, G1)
			_dot(h + Vector2(-1.5, -5), G2)
			_dot(h + Vector2(1.5, -5), G2)
		"casquette":
			_poly([h + Vector2(-3.5, -2), h + Vector2(3.5, -2), h + Vector2(2, -5.5), h + Vector2(-3, -5)], G2)
			_line(h + Vector2(2, -2), h + Vector2(7, -1), 1, G1)
			_line(h + Vector2(-3, -2), h + Vector2(2, -2), 1, G3)
		"cornes":
			_line(h + Vector2(-3, -2), h + Vector2(3, -3), 1, G3)
			for side: int in [-1, 1]:
				_line(h + Vector2(side * 2.5, -3), h + Vector2(side * 5, -5), 2, G2)
				_line(h + Vector2(side * 5, -5), h + Vector2(side * 4.5, -8), 1, G1)
		"turban":
			_poly([h + Vector2(-4, -1.5), h + Vector2(4, -2), h + Vector2(3.5, -6), h + Vector2(0, -7), h + Vector2(-4, -5)], G2)
			_line(h + Vector2(-4, -3), h + Vector2(3, -5), 1, G3)
			_line(h + Vector2(-3, -5), h + Vector2(2, -7), 1, G1)
			_line(h + Vector2(-4, -2), h + Vector2(-6, 2) + p.wind * 0.3, 1, G2)


func _baguette(piece: String, p: Dictionary) -> void:
	var hand: Vector2 = p.hand
	var way: Vector2 = p.wand
	if p.smear.size() > 1:   # traînée du geste
		for k: int in p.smear.size() - 1:
			_line(p.neck + p.smear[k], p.neck + p.smear[k + 1], 1, TIP)
	match piece:
		"droite":
			_line(hand, hand + way, 1, WOOD)
		"tordue":
			var bend: Vector2 = hand + way * 0.5 + way.orthogonal().normalized()
			_line(hand, bend, 1, WOOD)
			_line(bend, hand + way, 1, WOOD)
		"baton":
			var w := way.normalized()
			_line(hand - w * 6.0, hand + way, 1, WOOD)
			_dot(hand + way + w.orthogonal(), WOOD)
			_dot(hand + way - w.orthogonal(), WOOD)
	_dot(hand + way, TIP)


# --- Dessin ---

func _dot(v: Vector2, c: Color) -> void:
	if _flip != 0.0:
		var pivot := Vector2(16, 28)
		v = pivot + (v - pivot).rotated(_flip) + Vector2(5, 0) * absf(_flip)
	var q := Vector2i(roundi(v.x), roundi(v.y))
	if q.x >= 0 and q.y >= 0 and q.x < S and q.y < S:
		_img.set_pixel(_ox + q.x, q.y, c)


func _line(a: Vector2, b: Vector2, width: int, c: Color) -> void:
	var n := maxi(1, ceili(a.distance_to(b) * 2.0))
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		for w in width:
			_dot(p + Vector2(w, 0), c)


func _disc(o: Vector2, r: float, c: Color) -> void:
	for y in range(-4, 5):
		for x in range(-4, 5):
			if Vector2(x, y).length() <= r:
				_dot(o + Vector2(x, y), c)


func _poly(pts: Array, c: Color) -> void:
	var poly := PackedVector2Array(pts)
	var box := Rect2(poly[0], Vector2.ZERO)
	for v in poly:
		box = box.expand(v)
	for y2 in range(floori(box.position.y * 2.0), ceili(box.end.y * 2.0) + 1):
		for x2 in range(floori(box.position.x * 2.0), ceili(box.end.x * 2.0) + 1):
			var v := Vector2(x2, y2) * 0.5
			if Geometry2D.is_point_in_polygon(v, poly):
				_dot(v, c)
