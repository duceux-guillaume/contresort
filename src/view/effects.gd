class_name Effects extends RefCounted
## Effets passagers : particules, ondes, mots, icônes qui s'envolent, secousse et éclair.

var shake := 0.0
var flash := 0.0
var _bits: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _words: Array[Dictionary] = []
var _pops: Array[Dictionary] = []
var _fades: Array[Dictionary] = []


func clear() -> void:
	for list: Array in [_bits, _rings, _words, _pops, _fades]:
		list.clear()


func jolt(power: float) -> void:
	shake = maxf(shake, power)


func blink(power: float) -> void:
	flash = maxf(flash, power)


func burst(pos: Vector2, n: int, c: Color, speed: float, life: float, dir := Vector2.ZERO) -> void:
	for i in n:
		var v := Vector2.from_angle(randf() * TAU) * randf_range(0.2, 1.0)
		if dir != Vector2.ZERO:
			v = dir.rotated(randf_range(-0.5, 0.5)) * randf_range(0.3, 1.2)
		_bits.append({"p": pos, "v": v * speed * 60.0, "l": life * randf_range(0.6, 1.2), "m": life, "c": c})


func ring(pos: Vector2, r: float, c: Color) -> void:
	_rings.append({"p": pos, "r": r, "c": c, "l": 1.0})


func word(pos: Vector2, s: String, c: Color, size: int) -> void:
	_words.append({"p": Vector2(clampf(pos.x, 30, Arena.W - 30), maxf(pos.y - 14, 24)), "s": s, "c": c, "z": size, "l": 1.0})


## Grande icône d'un bonus, qui jaillit puis monte.
func pop(pos: Vector2, id: String) -> void:
	_pops.append({"p": Vector2(clampf(pos.x, 20, Arena.W - 20), maxf(pos.y, 40)), "id": id, "l": 1.0})


## Bonus arraché : l'icône tombe et s'éteint.
func lose(pos: Vector2, id: String) -> void:
	burst(pos, 14, Icons.color(id), 1.6, 0.5)
	_pops.append({"p": pos, "id": id, "l": 0.8, "lost": true})


## Gerbe de glace d'une statue brisée.
func shatter(pos: Vector2) -> void:
	burst(pos, 26, Color("e8fbff"), 3.0, 0.6)
	burst(pos, 14, Color("7fd4f5"), 1.8, 0.8)
	ring(pos, 20, Color("bdf3ff"))
	jolt(4.0)


## Un sort à bout de course : le noyau s'éteint, son énergie continue sur sa lancée et se défait en filaments.
func fizzle(pos: Vector2, dir: Vector2, c: Color, big: bool) -> void:
	_fades.append({"p": pos, "d": dir, "c": c, "r": 12.0 if big else 6.0, "a": randf() * TAU, "l": 1.0})
	burst(pos, 18 if big else 7, c, 1.3 if big else 0.9, 0.7, dir)
	burst(pos, 10 if big else 4, Color.WHITE, 0.6, 0.5)


func advance(delta: float) -> void:
	shake = move_toward(shake, 0.0, delta * 18.0)
	flash = move_toward(flash, 0.0, delta * 1.6)
	for b in _bits:
		b.l -= delta
		b.p += b.v * delta
		b.v *= pow(0.02, delta)
	for r in _rings:
		r.l -= delta * 3.5
	for w in _words:
		w.l -= delta * 1.3
		w.p.y -= delta * 14.0
	for p in _pops:
		p.l -= delta * 0.8
	for f in _fades:
		f.l -= delta * 2.2
		f.p += f.d * delta * 60.0 * f.l
	var alive := func(e: Dictionary) -> bool: return e.l > 0.0
	_bits = _bits.filter(alive)
	_rings = _rings.filter(alive)
	_words = _words.filter(alive)
	_pops = _pops.filter(alive)
	_fades = _fades.filter(alive)


## Ondes lumineuses, pour éclairer l'obscurité de Nyx.
func lights() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for r in _rings:
		out.append(Vector3(r.p.x, r.p.y, r.r * 2.5 * r.l + 1.0))
	return out


func draw_lights(ci: CanvasItem) -> void:
	for b in _bits:
		var k := clampf(b.l / b.m, 0.0, 1.0)
		ci.draw_rect(Rect2(b.p - Vector2.ONE * k, Vector2.ONE * (1.0 + k)), Color(b.c, b.c.a * k))
	for r in _rings:
		ci.draw_arc(r.p, r.r * (1.0 - r.l * r.l * 0.8), 0, TAU, 36, Color(r.c, r.l), 1.0 + r.l * 2.0)
	for f in _fades:
		var open: float = 1.0 - f.l
		UI.glow(ci, f.p, f.r * (0.6 + f.l), Color(f.c, f.l * 0.8))
		UI.glow(ci, f.p, f.r * 0.5 * f.l, Color(1, 1, 1, f.l))
		for k in 4:   # filaments qui s'écartent en spirale
			var a: float = f.a + k * TAU / 4.0 + open * 2.5
			ci.draw_arc(f.p, f.r * (0.3 + open * 1.3), a, a + 0.9 * f.l, 6, Color((f.c as Color).lightened(0.4), f.l), 1.0)
	for p in _pops:
		if p.has("lost"):
			continue
		UI.glow(ci, _pop_at(p), 26.0, Color(Mods.color(p.id), minf(1.0, p.l * 2.0) * 0.8))
	if flash > 0.0:
		ci.draw_rect(Rect2(-10, -10, Arena.W + 20, Arena.H + 20), Color(1, 1, 1, flash))


func draw_words(ci: CanvasItem) -> void:
	for w in _words:
		UI.text(ci, w.p, w.s, w.z, Color(w.c, minf(1.0, w.l * 2.0)), 0)
	for p in _pops:
		if p.has("lost"):
			Icons.small(ci, p.p + Vector2(0, 40.0 * pow(0.8 - p.l, 2.0) * 2.0), p.id, 1.0, p.l if int(p.l * 24.0) % 2 else p.l * 0.4)
			continue
		# Jaillit un peu trop grand, puis se pose.
		var age: float = 1.0 - p.l
		var grow := minf(age * 9.0, 1.0) + 0.35 * maxf(0.0, sin(clampf(age * 7.0, 0.0, PI)))
		Icons.medal(ci, _pop_at(p), p.id, 1.4 * grow, minf(1.0, p.l * 3.0))


func _pop_at(p: Dictionary) -> Vector2:
	return p.p - Vector2(0, 10.0 + 14.0 * (1.0 - p.l * p.l))
