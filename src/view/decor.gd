class_name Decor extends Node2D
## Décor posé devant les sorciers : lierre, grilles, lampadaires, lanternes, caisses.
## Tout est posé comme les mages : l'objet s'arrête sur le dernier pixel d'air, son contour ou son pied mord d'un pixel
## sur la première ligne du sol (GROUND). Sans effet sur le jeu. Il s'efface quand quelqu'un passe derrière, et bouge avec l'action.

const INK := Color("0d0a1c")
const DARK := Color("241d3a")
const IRON := Color("4d4668")
const LEAF := Color("2f6b57")
const LEAF_L := Color("4f9a76")
const FADED := 0.3
const GROUND := 1.0   ## épaisseur de sol recouverte par le contour des bottes, donc par le pied de chaque objet
const WIDTHS := {"lierre": 10, "grille": 34, "lampadaire": 8, "lanterne": 4, "caisses": 12}

var props: Array[Dictionary] = []   # {genre, pos, largeur, alpha, v (balancement), a (angle), n}
var clock := 0.0


func setup(a: Arena, seed_value: int) -> void:
	props.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for y in range(2, Arena.ROWS):
		var x := 0
		while x < Arena.COLS:
			var x0 := x
			while x < Arena.COLS and ArenaGen.standable(a, x, y - 1) and a.kind(x, y) == Arena.NORMAL:
				x += 1
			if x - x0 >= 3:
				_dress(rng, x0, x - 1, y)
			x = maxi(x, x0 + 1)
	for y in range(1, Arena.ROWS - 4):
		for x in range(1, Arena.COLS - 1):
			var free := a.solid(x, y) and a.kind(x, y) == Arena.NORMAL
			for k in range(1, 4):
				free = free and not a.solid(x, y + k)
			if free and rng.randf() < 0.09 and not props.any(func(p: Dictionary) -> bool: return p.genre == "lanterne" and p.pos.distance_to(Vector2(x * 12 + 6, y * 12 + 12)) < 70.0):
				add("lanterne", Vector2(x * 12 + 6, y * 12 + 12), rng.randi_range(7, 15))
	queue_redraw()


func _dress(rng: RandomNumberGenerator, x0: int, x1: int, y: int) -> void:
	var top := y * 12.0
	var roll := rng.randf()
	if roll < 0.22:
		add("grille", Vector2((x0 + 0.5 + rng.randi_range(0, maxi(0, x1 - x0 - 2))) * 12.0 + 12.0, top), 3)
	elif roll < 0.38:
		add("lampadaire", Vector2(rng.randi_range(x0, x1) * 12.0 + 6.0, top), 0)
	elif roll < 0.52:
		add("caisses", Vector2((x0 if rng.randf() < 0.5 else x1) * 12.0 + 6.0, top), rng.randi_range(1, 2))
	for x in range(x0, x1 + 1):
		if rng.randf() < 0.28:
			add("lierre", Vector2(x * 12.0 + 6.0, top), rng.randi_range(0, 99))


func add(genre: String, pos: Vector2, n: int) -> void:
	props.append({"genre": genre, "pos": pos, "w": WIDTHS[genre], "n": n, "alpha": 1.0, "a": 0.0, "v": 0.0})


## jolt : force d'une secousse, qui fait danser les lanternes.
func advance(delta: float, sim: MatchSim, jolt: float) -> void:
	clock += delta
	for p in props:
		var tall: float = {"lanterne": -float(p.n) - 6.0, "lampadaire": 34.0, "grille": 12.0, "caisses": 10.0 * p.n, "lierre": 5.0}[p.genre]
		var behind := false
		for w in sim.wizards:
			if not w.alive:
				continue
			var d := Arena.delta(p.pos, w.foot())
			var near: bool = absf(d.x) < p.w * 0.5 + 6.0 and (d.y > -tall - 2.0 and d.y < 16.0 if tall > 0.0 else d.y > 0.0 and d.y < -tall + 18.0)
			behind = behind or near
			if near and p.genre in ["lanterne", "lierre"]:
				p.v += clampf(w.vx, -4.0, 4.0) * delta * 6.0
		var goal := FADED if behind and p.genre != "lierre" else 1.0
		p.alpha = move_toward(p.alpha, goal, delta * 5.0)
		if p.genre in ["lanterne", "lierre"]:
			p.v += jolt * delta * randf_range(-2.0, 2.0) - (p.a * 28.0 + p.v * 1.6) * delta
			p.a = clampf(p.a + p.v * delta, -1.1, 1.1)
	queue_redraw()


## Halos des lampes, dessinés dans la couche lumineuse.
func draw_lights(ci: CanvasItem) -> void:
	for p in props:
		if p.genre == "lanterne":
			UI.glow(ci, _bulb(p), 20.0 + sin(clock * 5.0 + p.pos.x) * 1.5, Color(1.0, 0.72, 0.35, 0.35 * p.alpha))
		elif p.genre == "lampadaire":
			UI.glow(ci, p.pos + Vector2(0, -31), 24.0 + sin(clock * 4.0 + p.pos.x), Color(1.0, 0.8, 0.45, 0.4 * p.alpha))


func _bulb(p: Dictionary) -> Vector2:
	return p.pos + Vector2(sin(p.a), cos(p.a)) * (p.n + 3.0)


func _draw() -> void:
	for p in props:
		var o: Vector2 = p.pos
		var fade := Color(1, 1, 1, p.alpha)
		match p.genre:
			"lierre":
				var rng := RandomNumberGenerator.new()
				rng.seed = p.n
				for k in 4:
					var x := -5.0 + k * 3.0 + rng.randf()
					var h := rng.randf_range(2.0, 5.0)
					_blade(o + Vector2(x, GROUND), roundi(h + GROUND), -1, p.a * 5.0 + rng.randf_range(-1, 1))
				if p.n % 3 == 0:   # une tige qui retombe
					_blade(o + Vector2(2, 0), 8, 1, 1.0 + p.a * 2.0)
			"grille":
				for k in 12:
					draw_rect(Rect2(o + Vector2(-17 + k * 3, -9), Vector2(1, 9)), INK * fade)
				draw_rect(Rect2(o + Vector2(-18, -9), Vector2(35, 1)), IRON * fade)
				draw_rect(Rect2(o + Vector2(-18, -3), Vector2(35, 1)), INK * fade)
				for k: int in [-18, 17]:
					draw_rect(Rect2(o + Vector2(k - 1, -11), Vector2(2, 11 + GROUND)), INK * fade)
					draw_rect(Rect2(o + Vector2(k - 1, -13), Vector2(2, 2)), IRON * fade)
			"lampadaire":
				draw_rect(Rect2(o + Vector2(-1, -27), Vector2(2, 27)), INK * fade)
				draw_rect(Rect2(o + Vector2(-1, -27), Vector2(1, 25)), IRON * fade)
				draw_rect(Rect2(o + Vector2(-3, -2), Vector2(6, 2 + GROUND)), INK * fade)
				draw_rect(Rect2(o + Vector2(-3, -34), Vector2(6, 7)), INK * fade)
				draw_rect(Rect2(o + Vector2(-2, -33), Vector2(4, 5)), Color("ffd98a") * fade)
				draw_colored_polygon(PackedVector2Array([o + Vector2(-4, -34), o + Vector2(4, -34), o + Vector2(0, -38)]), INK * fade)
			"lanterne":
				var b := _bulb(p)
				draw_line(o, b, IRON * fade, 1.0)
				draw_rect(Rect2(b + Vector2(-3, 0), Vector2(6, 7)), INK * fade)
				draw_rect(Rect2(b + Vector2(-2, 1), Vector2(4, 5)), Color("ffb45a") * fade)
				draw_rect(Rect2(b + Vector2(-0.5, 1), Vector2(1, 5)), INK * fade)
			"caisses":
				for k: int in p.n:
					var q := Rect2(o + Vector2(-6 + k * 2, -9 - k * 9), Vector2(10 - k * 2, 9))
					draw_rect(q.grow(1), INK * fade)
					draw_rect(q, Color("5b3b2a") * fade)
					draw_line(q.position, q.end, Color("7d553b") * fade, 1.0)
					draw_rect(q, Color("7d553b") * fade, false, 1.0)


## Une tige au pixel près, de la racine à sa feuille. way : -1 monte, 1 descend ; lean : décalage de la pointe.
func _blade(root: Vector2, length: int, way: int, lean: float) -> void:
	root = root.floor()
	for k in length:
		var at := root + Vector2(roundf(lean * k / maxf(1.0, length - 1)), way * k - int(way < 0))
		draw_rect(Rect2(at, Vector2.ONE), LEAF)
		if k == length - 1:
			draw_rect(Rect2(at, Vector2(2, 2) if way < 0 else Vector2(2, 1)), LEAF_L)
