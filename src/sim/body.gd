class_name Body extends RefCounted
## Corps rectangulaire déplacé au pixel près : mages et créatures.

var width := 8
var height := 14
var alive := true
var x := 0            ## coin haut-gauche de la hitbox
var y := 0
var rx := 0.0         ## fraction de pixel en attente
var ry := 0.0
var vx := 0.0
var vy := 0.0
var facing := 1
var on_ground := false
var stun_t := 0
var frozen_t := 0


func center() -> Vector2:
	return Vector2(x + width * 0.5, y + height * 0.5)


func foot() -> Vector2:
	return Vector2(x + width * 0.5, y + height)


## Pose le corps debout sur une case.
func place(cell: Vector2i) -> void:
	x = cell.x * Arena.TILE + (Arena.TILE - width) / 2
	y = (cell.y + 1) * Arena.TILE - height
	facing = 1 if x < Arena.W / 2 else -1


## Avance selon la vitesse. Renvoie les axes bloqués par un mur.
func slide(a: Arena) -> Vector2i:
	var hit := Vector2i.ZERO
	rx += vx
	var n := roundi(rx)
	rx -= n
	for i in absi(n):
		if a.rect_hits(x + signi(n), y, width, height):
			hit.x = signi(n)
			vx = 0.0
			rx = 0.0
			break
		x += signi(n)
	ry += vy
	n = roundi(ry)
	ry -= n
	for i in absi(n):
		if a.rect_hits(x, y + signi(n), width, height):
			hit.y = signi(n)
			vy = 0.0
			ry = 0.0
			break
		y += signi(n)
	x = posmod(x, Arena.W)
	y = posmod(y, Arena.H)
	return hit


## Distance d'un point au rectangle (0 à l'intérieur).
func distance_to(p: Vector2) -> float:
	var d := Arena.delta(center(), p)
	return Vector2(maxf(0.0, absf(d.x) - width * 0.5), maxf(0.0, absf(d.y) - height * 0.5)).length()


func overlaps(b: Body, margin := 0) -> bool:
	var d := Arena.delta(center(), b.center())
	return absf(d.x) < (width + b.width) * 0.5 - margin and absf(d.y) < (height + b.height) * 0.5 - margin


## Tombe-t-il sur la tête de b à ce tick ?
func lands_on(b: Body) -> bool:
	if vy <= 0.0 or on_ground or frozen_t > 0 or vy <= b.vy:
		return false
	var d := Arena.delta(Vector2(b.center().x, b.y), foot())
	return absf(d.x) < (width + b.width) * 0.5 and d.y >= 0.0 and d.y <= 6.0
