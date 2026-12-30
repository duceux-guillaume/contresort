class_name ArenaGen
## Arènes symétriques générées depuis une graine. Une arène n'est acceptée que si
## chaque plateforme peut être atteinte, et quittée, sans saut mural.

const C := Arena.COLS
const R := Arena.ROWS
const HALF := C / 2
const RISE := 3        # cases gagnées par un saut (3,6 en réalité)
const MODES := 5       # 1..3 : montée restante, 0 : chute, 4 : chute après un pas de côté


static func generate(seed_value: int) -> Arena:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in 300:
		var a := _attempt(rng)
		if validate(a) and _place_spawns(a, rng):
			return a
	return fallback()


static func fallback() -> Arena:
	var a := Arena.new()
	for x in C:
		if x < 5 or x > 26 or (x > 7 and x < 24):
			a.set_cell(x, 0, true)
			a.set_cell(x, R - 1, true)
	for y in R:
		if y < 5 or (y > 7 and y < 11) or y > 13:
			a.set_cell(0, y, true)
			a.set_cell(C - 1, y, true)
	for x in C:
		if (x > 3 and x < 11) or (x > 20 and x < 28):
			a.set_cell(x, 14, true)
			a.set_cell(x, 8, true)
			a.set_cell(x, 9, true)
		if x > 11 and x < 20:
			a.set_cell(x, 11, true)
			a.set_cell(x, 5, true)
	a.spawns = [Vector2i(6, 13), Vector2i(8, 7), Vector2i(25, 7), Vector2i(23, 13)]
	return a


static func _fill(a: Arena, x0: int, x1: int, y: int, v := true) -> void:
	for x in range(maxi(x0, 0), mini(x1, HALF - 1) + 1):
		a.set_cell(x, y, v)
		a.set_cell(C - 1 - x, y, v)


static func _attempt(rng: RandomNumberGenerator) -> Arena:
	var a := Arena.new()
	_fill(a, 0, HALF - 1, 0)
	_fill(a, 0, HALF - 1, R - 1)
	for y in R:
		_fill(a, 0, 0, y)

	# Plateformes, étage par étage.
	# Un étage toutes les 3 cases (la hauteur d'un saut), avec un peu d'irrégularité.
	for base: int in [5, 8, 11, 14]:
		for s in rng.randi_range(1, 2):
			var y := base + (rng.randi_range(-1, 1) if rng.randf() < 0.25 else 0)
			var x0 := rng.randi_range(1, 14)
			var len := rng.randi_range(3, 6)
			_fill(a, x0, x0 + len - 1, y)
			if rng.randf() < 0.3:
				_fill(a, x0 + 1, x0 + len - 2, y + 1)

	# Passages gauche <-> droite, avec un rebord pour s'y tenir.
	var floors: Array[int] = [rng.randi_range(6, 8), rng.randi_range(12, 15)]
	var style := rng.randi_range(0, 2)
	for i in 2:
		if style == 2 or style == i:
			var f := floors[i]
			for k in range(1, 4):
				_fill(a, 0, 1, f - k, false)
			_fill(a, 0, 2, f)

	# Passages haut <-> bas.
	if rng.randf() < 0.75:
		var gx := rng.randi_range(3, 11)
		_fill(a, gx, gx + 2, 0, false)
		_fill(a, gx, gx + 2, R - 1, false)
	else:
		_fill(a, 14, 15, 0, false)
		_fill(a, 14, 15, R - 1, false)

	# Un vide d'une seule case de haut serait une zone inaccessible : on le bouche.
	for pass_no in 2:
		for y in range(1, R - 1):
			for x in HALF:
				if not a.solid(x, y) and a.solid(x, y - 1) and a.solid(x, y + 1):
					_fill(a, x, x, y)
	return a


static func fits(a: Arena, x: int, y: int) -> bool:
	return not a.solid(x, y) and not a.solid(x, y - 1)


static func standable(a: Arena, x: int, y: int) -> bool:
	return fits(a, x, y) and a.solid(x, y + 1)


static func standables(a: Arena) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in R:
		for x in C:
			if standable(a, x, y):
				out.append(Vector2i(x, y))
	return out


static func validate(a: Arena) -> bool:
	var filled := 0
	for c in a.cells:
		filled += c
	var ratio := float(filled) / a.cells.size()
	if ratio < 0.2 or ratio > 0.45:
		return false
	var spots := standables(a)
	if spots.size() < 30:
		return false
	return _open_air(a, spots[0]) and _fully_connected(a, spots)


static func _id(x: int, y: int, m: int) -> int:
	return (posmod(y, R) * C + posmod(x, C)) * MODES + m


static func _fully_connected(a: Arena, spots: Array[Vector2i]) -> bool:
	var start := _id(spots[0].x, spots[0].y, 0)
	var seen := {start: true}
	var back := {}   # arêtes inverses, pour vérifier aussi le chemin retour
	var queue: Array[int] = [start]
	var head := 0
	while head < queue.size():
		var s := queue[head]
		head += 1
		for n in _next(a, s):
			if not back.has(n):
				back[n] = []
			back[n].append(s)
			if not seen.has(n):
				seen[n] = true
				queue.append(n)
	var returns := {start: true}
	queue = [start]
	head = 0
	while head < queue.size():
		var s := queue[head]
		head += 1
		for p: int in back.get(s, []):
			if not returns.has(p):
				returns[p] = true
				queue.append(p)
	for spot in spots:
		var id := _id(spot.x, spot.y, 0)
		if not seen.has(id) or not returns.has(id):
			return false
	return true


## Aucune poche d'air isolée du reste (salle fermée, trou bouché).
static func _open_air(a: Arena, from: Vector2i) -> bool:
	var seen := {from: true}
	var stack: Array[Vector2i] = [from]
	while not stack.is_empty():
		var c: Vector2i = stack.pop_back()
		for o: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := Vector2i(posmod(c.x + o.x, C), posmod(c.y + o.y, R))
			if not seen.has(n) and not a.solid(n.x, n.y):
				seen[n] = true
				stack.append(n)
	return seen.size() == a.cells.count(0)


static func _next(a: Arena, s: int) -> Array[int]:
	var m := s % MODES
	var cell := s / MODES
	var x := cell % C
	var y := cell / C
	var out: Array[int] = []
	if standable(a, x, y):
		if m != RISE:
			out.append(_id(x, y, RISE))
		if m != 0:
			out.append(_id(x, y, 0))
		for dx: int in [-1, 1]:
			if fits(a, x + dx, y):
				out.append(_id(x + dx, y, 0))
	if m >= 1 and m <= RISE:
		out.append(_id(x, y, 0))
		if fits(a, x, y - 1):
			out.append(_id(x, y - 1, m - 1))
			for dx: int in [-1, 1]:
				if fits(a, x + dx, y - 1):
					out.append(_id(x + dx, y - 1, m - 1))
	elif m == 0 or m == 4:
		if fits(a, x, y + 1):
			out.append(_id(x, y + 1, 0))
		if m == 0:
			for dx: int in [-1, 1]:
				if fits(a, x + dx, y):
					out.append(_id(x + dx, y, 4))
	return out


const SPAWN_GAP := 96.0


## Quatre places cachées les unes des autres et éloignées, deux par moitié d'écran.
static func _place_spawns(a: Arena, rng: RandomNumberGenerator) -> bool:
	var left: Array[Vector2i] = []
	var right: Array[Vector2i] = []
	for s in standables(a):
		if s.y >= 2 and s.y <= R - 2:
			(left if s.x < HALF else right).append(s)
	for attempt in 8:
		var picked: Array[Vector2i] = []
		for side: Array[Vector2i] in [left, right, left, right]:
			for tries in 14:
				var c := side[rng.randi() % side.size()]
				if picked.all(func(o: Vector2i) -> bool: return hidden(a, c, o)):
					picked.append(c)
					break
		if picked.size() == 4:
			# À 2 joueurs on prend les places 0 et 2, ou 1 et 3 : toujours gauche contre droite.
			a.spawns = [picked[0], picked[2], picked[1], picked[3]]
			return true
	return false


## Vrai si deux mages debout sur ces cases sont éloignés et ne se voient pas, même par les bords.
static func hidden(a: Arena, p: Vector2i, q: Vector2i) -> bool:
	var from := Vector2(p.x * Arena.TILE + 6, p.y * Arena.TILE + 5)
	var to := Vector2(q.x * Arena.TILE + 6, q.y * Arena.TILE + 5)
	if Arena.delta(from, to).length() < SPAWN_GAP:
		return false
	for d in Arena.paths(from, to):
		for k: Vector2 in [Vector2.ZERO, Vector2(0, -6), Vector2(0, 5)]:
			if a.ray_clear(from, d + k) or a.ray_clear(from + k, d - k) or a.ray_clear(from + k, d):
				return false
	return true
