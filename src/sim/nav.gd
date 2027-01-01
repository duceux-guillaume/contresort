class_name Nav extends RefCounted
## Carte des déplacements d'une arène : quelle case mène où, et par quel geste.
## Chaque saut est essayé avec la vraie physique d'un mage, modificateurs d'arène compris.
## Construite petit à petit pendant l'annonce de la manche. Identique à chaque rejeu.

enum { WALK, OFF, OFF_BACK, JUMP, HOP, JUMP_LATE, JUMP_BACK, JUMP_DASH, JUMP_DASH_UP, JUMP_DASH_DIAG, WALL, FLAP, FLAP_UP, FLAP_LONG }

const FLAPS := [FLAP, FLAP_UP, FLAP_LONG]
const LONGEST := 110           ## ticks avant d'abandonner un essai
const BUCKETS := 2048
const FAIL_COST := 45          ## un geste raté coûte plus cher la fois suivante

var nodes: Array[Vector2i] = []
var links: Array = []          ## par case : [[arrivée, coût, geste, côté], ...]
var ready := false
var steps := 0                 ## ticks de physique simulés, pour mesurer
var _id := PackedInt32Array()
var _back: Array = []          ## par case : [[départ, n° du lien], ...]
var _fields := {}
var _ghost: MatchSim
var _todo: Array = []
var _extended := false
var _winged := false           ## carte d'un mage sous Hermes : plus rapide, avec des coups d'ailes


func _init(sim: MatchSim, winged := false) -> void:
	_winged = winged
	_ghost = MatchSim.ghost(sim)
	_id.resize(Arena.COLS * Arena.ROWS)
	_id.fill(-1)
	nodes = ArenaGen.standables(sim.arena)
	for i in nodes.size():
		_id[nodes[i].y * Arena.COLS + nodes[i].x] = i
		links.append([])
		_back.append([])
	for i in nodes.size():
		for side: int in [-1, 1]:
			var n := id_at(nodes[i] + Vector2i(side, 0))
			if n >= 0:
				_link(i, n, 6 if winged else 8, WALK, side)
	# Les bords de plateforme d'abord : ce sont eux qui relient les étages.
	var inner := []
	for i in nodes.size():
		for side: int in [-1, 1]:
			if winged:
				for m: int in FLAPS:
					(_todo if id_at(nodes[i] + Vector2i(side, 0)) < 0 else inner).append([i, m, side])
			if id_at(nodes[i] + Vector2i(side, 0)) < 0:
				for m: int in [OFF, OFF_BACK, JUMP, JUMP_LATE, JUMP_DASH, JUMP_DASH_DIAG, JUMP_DASH_UP, WALL, JUMP_BACK, HOP]:
					_todo.append([i, m, side])
				for m: int in [JUMP_BACK, JUMP_LATE, JUMP]:
					_todo.append([i, m, -side])
			elif (nodes[i].x + side) % 2 == 0:
				for m: int in [JUMP, JUMP_LATE, JUMP_DASH_UP]:
					inner.append([i, m, side])
	_todo.append_array(inner)
	_todo.reverse()


func id_at(c: Vector2i) -> int:
	return _id[posmod(c.y, Arena.ROWS) * Arena.COLS + posmod(c.x, Arena.COLS)]


## Case où se tient ce mage, ou -1. À cheval sur un bord, la case d'à côté compte.
func node_of(w: Wizard) -> int:
	return node_near(w.foot())


func node_near(foot: Vector2) -> int:
	var c := Vector2i(floori(foot.x / Arena.TILE), floori((foot.y - 1.0) / Arena.TILE))
	var n := id_at(c)
	if n < 0:
		var side := 1 if fposmod(foot.x, Arena.TILE) > Arena.TILE * 0.5 else -1
		n = id_at(c + Vector2i(side, 0))
		if n < 0:
			n = id_at(c - Vector2i(side, 0))
	return n


## Case située sous un point : là où tomberait quelqu'un en l'air.
func node_below(p: Vector2) -> int:
	var c := Vector2i(floori(p.x / Arena.TILE), floori(p.y / Arena.TILE))
	for y in Arena.ROWS:
		for dx: int in [0, -1, 1]:
			var n := id_at(c + Vector2i(dx, y))
			if n >= 0:
				return n
	return -1


func center_x(n: int) -> float:
	return (nodes[n].x + 0.5) * Arena.TILE


func foot_of(n: int) -> Vector2:
	return Vector2(center_x(n), (nodes[n].y + 1) * Arena.TILE)


func _link(from: int, to: int, cost: int, move: int, side: int) -> void:
	for l: Array in links[from]:
		if l[0] == to:
			if l[1] > cost:   # un geste plus rapide remplace l'ancien
				l[1] = cost
				l[2] = move
				l[3] = side
			return
	_back[to].append([from, links[from].size()])
	links[from].append([to, cost, move, side])


## Poursuit la construction pendant ce nombre de ticks simulés.
func build(budget: int) -> void:
	if ready:
		return
	while budget > 0 and not _todo.is_empty():
		var job: Array = _todo.pop_back()
		budget -= _try(job[0], job[1], job[2])
	_fields.clear()
	if _todo.is_empty() and not _extended:
		_extended = true
		if not _connected():   # rare : une plateforme n'a pas été atteinte, on essaie tout
			for i in nodes.size():
				for side: int in [-1, 1]:
					for m: int in [OFF_BACK, JUMP, HOP, JUMP_LATE, JUMP_BACK, JUMP_DASH, JUMP_DASH_UP, JUMP_DASH_DIAG, WALL]:
						_todo.append([i, m, side])
	ready = _todo.is_empty()


## Toutes les cases mènent-elles à la première, et la première à toutes ?
func _connected() -> bool:
	for list: Array in [links, _back]:
		var seen := {0: true}
		var open := [0]
		while not open.is_empty():
			for l: Array in list[open.pop_back()]:
				if not seen.has(l[0]):
					seen[l[0]] = true
					open.append(l[0])
		if seen.size() < nodes.size():
			return false
	return true


func _try(from: int, move: int, side: int) -> int:
	_ghost.events.clear()
	var w := Wizard.new()
	w.place(nodes[from])
	w.on_ground = true
	w.vx = side * 0.8
	w.facing = side
	if _winged:
		w.mods.append("hermes")
	var left := false
	for k in LONGEST:
		w.step(_ghost, control(move, side, w, k))
		steps += 1
		left = left or not w.on_ground
		if not left and k > 14:
			return k
		if left and w.on_ground:
			var to := node_of(w)
			# Inutile de garder un saut sur place ou plus lent que la marche.
			if to >= 0 and to != from and not (nodes[to].y == nodes[from].y and _same_floor(from, to)):
				_link(from, to, k + 6, move, side)
			return k
	return LONGEST


func _same_floor(a: int, b: int) -> bool:
	var x0 := mini(nodes[a].x, nodes[b].x)
	for x in range(x0, maxi(nodes[a].x, nodes[b].x)):
		if id_at(Vector2i(x, nodes[a].y)) < 0:
			return false
	return true


## Commandes d'un geste au tick k. Les bots rejouent exactement ce que l'essai a fait.
static func control(move: int, side: int, w: Wizard, k: int) -> int:
	var go := Intent.RIGHT if side > 0 else Intent.LEFT
	var back := Intent.LEFT if side > 0 else Intent.RIGHT
	if w.ledge != 0:
		return (go if w.ledge == side else back) | (Intent.JUMP if w.prev & Intent.JUMP == 0 else 0)
	match move:
		OFF: return go
		OFF_BACK: return go if w.on_ground or k < 12 else back
		JUMP: return go | Intent.JUMP
		HOP: return go | (Intent.JUMP if k < 5 else 0)
		JUMP_LATE: return Intent.JUMP | (go if k > 13 else 0)
		JUMP_BACK: return Intent.JUMP | (go if k < 20 else back)
		JUMP_DASH: return go | Intent.JUMP | (Intent.DASH if k == 15 else 0)
		JUMP_DASH_UP: return Intent.JUMP | ((Intent.UP | Intent.DASH) if k == 17 else (go if k > 29 else 0))
		JUMP_DASH_DIAG: return go | Intent.JUMP | ((Intent.UP | Intent.DASH) if k == 17 else 0)
		WALL: return go | (0 if w.wall != 0 and w.prev & Intent.JUMP else Intent.JUMP)
		FLAP: return go | (Intent.JUMP if k < 16 or k in [22, 23] else 0)
		FLAP_UP: return (Intent.JUMP if k < 18 or k in [22, 23, 38, 39] else 0) | (go if k > 34 else 0)
		FLAP_LONG: return go | (Intent.JUMP if k < 16 or k in [30, 31, 52, 53] else 0)
	return go


## Pour chaque case, le premier lien à suivre vers le but : {"d": distances, "n": n° de lien}.
func field(goal: int) -> Dictionary:
	if _fields.has(goal):
		return _fields[goal]
	var dist := PackedInt32Array()
	var next := PackedInt32Array()
	dist.resize(nodes.size())
	next.resize(nodes.size())
	dist.fill(1 << 20)
	next.fill(-1)
	dist[goal] = 0
	var buckets := {0: [goal]}
	var far := 0
	var at := 0
	while at <= far and at < BUCKETS:
		if buckets.has(at):
			for n: int in buckets[at]:
				if dist[n] != at:
					continue
				for b: Array in _back[n]:
					var c: int = at + links[b[0]][b[1]][1]
					if c < dist[b[0]]:
						dist[b[0]] = c
						next[b[0]] = b[1]
						if not buckets.has(c):
							buckets[c] = []
						buckets[c].append(b[0])
						far = maxi(far, c)
		at += 1
	var f := {"d": dist, "n": next}
	if _fields.size() > 40:
		_fields.clear()
	_fields[goal] = f
	return f


## Un geste n'a pas mené où il devait : on l'évitera.
func blame(from: int, link: int) -> void:
	links[from][link][1] = mini(links[from][link][1] + FAIL_COST, 400)
	_fields.clear()
