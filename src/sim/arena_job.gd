class_name ArenaJob extends RefCounted
## Fabrique une arène par petites étapes. Voir ArenaGen.

const CANDIDATES := 2          ## arènes correctes comparées avant de choisir
const ATTEMPTS := 400
const MOVES := [Nav.OFF, Nav.JUMP, Nav.HOP, Nav.JUMP_LATE]
const LONGEST := 90

var arena: Arena = null
var done := false
var attempts := 0
var special := false
var exits_min := 0             ## moins bon nombre de sorties parmi les plateformes de l'arène retenue
var _rng := RandomNumberGenerator.new()
var _best := -INF
var _found := 0
var _ghost: MatchSim

# Arène en cours d'examen.
var _trial: Arena
var _floor := {}               # case -> n° de plateforme
var _runs: Array = []          # plateforme -> cases
var _ways := {}                # plateforme -> {plateformes accessibles en un saut simple}
var _todo: Array = []
var _judged: Arena             # correcte, en attente de places de départ
var _placing := 0
var _note := 0.0
var _exits := 0
var _decorating := 0           # essais de tuiles spéciales restants


func _init(seed_value: int, p_special: bool) -> void:
	_rng.seed = seed_value
	special = p_special
	_ghost = MatchSim.new(0, 0, 1, null, {"mode": "fantome"})


func step() -> void:
	if done:
		return
	if _placing > 0:
		_place()
		return
	if _trial:
		if not _todo.is_empty():
			_test(_todo.pop_back())
			return
		_judge()
		return
	attempts += 1
	if attempts > ATTEMPTS:
		_choose()
		return
	var a := ArenaGen._attempt(_rng)
	if ArenaGen.tidy(a) and ArenaGen.validate(a):
		_examine(a)


# --- Essais de sauts ---

func _examine(a: Arena) -> void:
	_trial = a
	_ghost.arena = a
	_floor.clear()
	_runs.clear()
	_ways.clear()
	_todo.clear()
	for c in ArenaGen.standables(a):
		if _floor.has(c):
			continue
		var run := [c]
		_floor[c] = _runs.size()
		for side: int in [-1, 1]:   # une plateforme peut continuer de l'autre côté de l'écran
			var n := Vector2i(posmod(c.x + side, Arena.COLS), c.y)
			while ArenaGen.standable(a, n.x, n.y) and not _floor.has(n):
				_floor[n] = _runs.size()
				run.append(n)
				n.x = posmod(n.x + side, Arena.COLS)
		_ways[_runs.size()] = {}
		_runs.append(run)
	for c: Vector2i in _floor:
		if c.x >= ArenaGen.HALF:
			continue   # l'arène est symétrique : une moitié suffit
		for side: int in [-1, 1]:
			var edge := not _floor.has(Vector2i(posmod(c.x + side, Arena.COLS), c.y))
			for m: int in MOVES:
				if edge or (m in [Nav.JUMP, Nav.JUMP_LATE] and _above(c, side)):
					_todo.append([c, m, side])


## Un autre étage à portée de saut de ce côté ? Sinon, inutile d'essayer depuis le milieu d'une plateforme.
func _above(c: Vector2i, side: int) -> bool:
	for dy in range(1, 4):
		for dx in range(1, 4):
			var f: int = _floor.get(Vector2i(posmod(c.x + side * dx, Arena.COLS), c.y - dy), -1)
			if f >= 0 and f != _floor[c]:
				return dx > 1 or not _floor.has(Vector2i(posmod(c.x + side, Arena.COLS), c.y))
	return false


## Un geste ne compte que s'il réussit arrêté comme lancé : c'est ce qui le rend facile.
func _test(job: Array) -> void:
	if _todo.size() % 8 == 0 and _hopeless():
		_todo.clear()
		return
	var first := _land(job[0], job[1], job[2], 0.0)
	if first < 0 or first == _floor[job[0]]:
		return
	if _land(job[0], job[1], job[2], _ghost.t.run_speed) != first:
		return
	_ways[_floor[job[0]]][first] = true
	_ways[_mirror(_floor[job[0]])][_mirror(first)] = true


## Une plateforme déjà entièrement essayée et sans assez de sorties : inutile de finir l'examen.
func _hopeless() -> bool:
	var left := {}
	for job: Array in _todo:
		left[_floor[job[0]]] = true
		left[_mirror(_floor[job[0]])] = true
	for f: int in _ways:
		if not left.has(f) and _ways[f].size() < mini(2, _runs.size() - 1):
			return true
	return false


func _mirror(f: int) -> int:
	var c: Vector2i = _runs[f][0]
	return _floor[Vector2i(Arena.COLS - 1 - c.x, c.y)]


func _land(from: Vector2i, move: int, side: int, speed: float) -> int:
	_ghost.events.clear()
	var w := Wizard.new()
	w.place(from)
	w.on_ground = true
	w.vx = side * speed
	w.facing = side
	var left := false
	for k in LONGEST:
		w.step(_ghost, Nav.control(move, side, w, k))
		left = left or not w.on_ground
		if not left and k > 14:
			return -1
		if left and w.on_ground:
			var foot := w.foot()
			for dx: float in [0.0, -3.0, 3.0]:
				var c := Vector2i(posmod(floori((foot.x + dx) / Arena.TILE), Arena.COLS), posmod(floori((foot.y - 1.0) / Arena.TILE), Arena.ROWS))
				if _floor.has(c):
					return _floor[c]
			return -1
	return -1


# --- Jugement ---

func _judge() -> void:
	var a := _trial
	_trial = null
	var fewest := 99
	var total := 0
	for f: int in _ways:
		fewest = mini(fewest, _ways[f].size())
		total += _ways[f].size()
	if _runs.size() < 4 or fewest < mini(2, _runs.size() - 1) or not _all_linked():
		_refuse()
		return
	# Beaucoup de chemins, des plateformes variées, pas trop de détours.
	var lengths := {}
	for r: Array in _runs:
		lengths[r.size()] = true
	_note = float(total) / _runs.size() + _runs.size() * 0.12 + lengths.size() * 0.25 - _farthest() * 0.35
	_exits = fewest
	_judged = a
	_placing = 8


func _refuse() -> void:
	if _decorating > 0:
		_decorating -= 1
		_decorate()


## Cherche les places de départ, un essai par étape.
func _place() -> void:
	_placing -= 1
	if not ArenaGen._place_spawns(_judged, _rng):
		if _placing == 0:
			_refuse()
		return
	_placing = 0
	if _decorating > 0:
		arena = _judged
		exits_min = _exits
		done = true
		return
	_found += 1
	if _note > _best:
		_best = _note
		arena = _judged
		exits_min = _exits
	if _found >= CANDIDATES:
		_choose()


func _reach(from: int, ways: Dictionary) -> Dictionary:
	var seen := {from: 0}
	var open := [from]
	while not open.is_empty():
		var f: int = open.pop_front()
		for n: int in ways[f]:
			if not seen.has(n):
				seen[n] = seen[f] + 1
				open.append(n)
	return seen


func _all_linked() -> bool:
	var back := {}
	for f: int in _ways:
		back[f] = {}
	for f: int in _ways:
		for n: int in _ways[f]:
			back[n][f] = true
	return _reach(0, _ways).size() == _runs.size() and _reach(0, back).size() == _runs.size()


func _farthest() -> int:
	var out := 0
	for d: int in _reach(0, _ways).values():
		out = maxi(out, d)
	return out


# --- Tuiles spéciales ---

func _choose() -> void:
	if arena == null:
		arena = ArenaGen.fallback()
		done = true
		return
	_base = arena
	if not special or _rng.randf() < 0.25:
		done = true
		return
	_decorating = 8
	_decorate()


var _base: Arena


func _decorate() -> void:
	if _decorating <= 0:
		arena = _base
		done = true
		return
	var a := _base.copy()
	var kinds := [Arena.ICE, Arena.FRAGILE, Arena.SPRING]
	var pick: int = kinds.pop_at(_rng.randi() % 3)
	_add(a, pick)
	if _rng.randf() < 0.45:
		_add(a, kinds[_rng.randi() % 2])
	if not a.special() or not ArenaGen.tidy(a):
		_decorating -= 1
		_decorate()
		return
	_examine(a)


func _both(a: Arena, x: int, y: int, k: int) -> void:
	a.set_kind(x, y, k)
	a.set_kind(Arena.COLS - 1 - x, y, k)


func _add(a: Arena, kind: int) -> void:
	# Étages de la moitié gauche, hors bords d'écran.
	var rows := []
	for y in range(3, Arena.ROWS):
		var x := 1
		while x < ArenaGen.HALF:
			var x0 := x
			while x < ArenaGen.HALF and ArenaGen.standable(a, x, y - 1) and a.kind(x, y) == Arena.NORMAL:
				x += 1
			if x - x0 >= 3:
				rows.append([x0, x - 1, y])
			x = maxi(x, x0 + 1)
	match kind:
		Arena.ICE:
			for i in mini(rows.size(), _rng.randi_range(1, 2)):
				var row: Array = rows.pop_at(_rng.randi() % rows.size())
				for x in range(row[0], row[1] + 1):
					_both(a, x, row[2], Arena.ICE)
		Arena.SPRING:
			for i in rows.size():
				var row: Array = rows.pop_at(_rng.randi() % rows.size())
				var x: int = _rng.randi_range(row[0], row[1] - 1)
				var free := true
				for k in range(1, 7):
					free = free and not a.solid(x, row[2] - k) and not a.solid(x + 1, row[2] - k)
				if free:
					_both(a, x, row[2], Arena.SPRING)
					_both(a, x + 1, row[2], Arena.SPRING)
					return
		Arena.FRAGILE:
			# Une passerelle en plus, dans un espace dégagé : l'arène reste bonne quand elle casse.
			for tries in 60:
				var n := _rng.randi_range(3, 5)
				var x := _rng.randi_range(2, ArenaGen.HALF - n)
				var y := _rng.randi_range(4, Arena.ROWS - 4)
				var free := true
				for dy in range(-3, 4):
					for dx in range(-2 if absi(dy) < 2 else 0, n + (2 if absi(dy) < 2 else 0)):
						free = free and not a.solid(x + dx, y + dy)
				if x + n < ArenaGen.HALF and x + n >= ArenaGen.HALF - 1:
					free = false   # pas de trou d'une case au milieu
				if free:
					for dx in n:
						ArenaGen._fill(a, x + dx, x + dx, y)
						_both(a, x + dx, y, Arena.FRAGILE)
					return
