class_name Foe extends Body
## Créature de la survie. Le contact tue, sauf si elle est figée ou sonnée.

const KINDS := {
	"pontiki": {"nom": "Pontiki", "texte": "rat, court et saute", "w": 12, "h": 7, "pv": 1, "cout": 1, "des": 1},
	"nychterida": {"nom": "Nychterida", "texte": "chauve-souris, te poursuit", "w": 10, "h": 7, "pv": 1, "cout": 1, "des": 2},
	"magissa": {"nom": "Magissa", "texte": "sorcière, ses sorts se renvoient", "w": 8, "h": 14, "pv": 1, "cout": 3, "des": 3},
	"fantasma": {"nom": "Fantasma", "texte": "fantôme, traverse les murs", "w": 10, "h": 12, "pv": 1, "cout": 2, "des": 4},
	"kerveros": {"nom": "Kerveros", "texte": "chien à trois têtes, toutes les 5 vagues", "w": 26, "h": 19, "pv": 4, "cout": 0, "des": 5},
}

var id := 0
var kind := "pontiki"
var hp := 1
var max_hp := 1
var spawn_t := 50      ## apparition : inoffensif et intouchable
var warn_t := 0        ## prépare une attaque
var act_t := 0
var hurt_t := 0
var age := 0
var pace := 1.0
var drift := Vector2.ZERO


func _init(p_kind: String, p_pace := 1.0) -> void:
	kind = p_kind
	pace = p_pace
	var k: Dictionary = KINDS[kind]
	width = k.w
	height = k.h
	hp = k.pv
	max_hp = hp


## Propriétaire de ses sorts : un nombre négatif, pour le distinguer des joueurs.
func owner_id() -> int:
	return -1 - id


## Les sorts partent de la même hauteur que ceux des mages : s'accroupir les évite.
func chest() -> Vector2:
	return foot() - Vector2(0, minf(10.0, height * 0.7))


func boss() -> bool:
	return kind == "kerveros"


func flies() -> bool:
	return kind == "nychterida" or kind == "fantasma"


func harmful() -> bool:
	return alive and spawn_t == 0 and frozen_t == 0 and stun_t == 0


func step(sim: MatchSim) -> void:
	age += 1
	hurt_t = maxi(hurt_t - 1, 0)
	if spawn_t > 0:
		spawn_t -= 1
		return
	if frozen_t > 0:
		frozen_t -= 1
		vx = 0.0
		vy = 0.0
		return
	if stun_t > 0:
		stun_t -= 1
		vx = move_toward(vx, 0.0, sim.t.stun_friction if on_ground else 0.08)
		if flies():
			vy = move_toward(vy, 0.0, 0.08)
		else:
			vy = minf(vy + sim.gravity(), sim.t.max_fall)
		_move(sim)
		return
	var prey := _prey(sim)
	match kind:
		"pontiki": _rat(sim, prey)
		"nychterida": _bat(sim, prey)
		"fantasma": _ghost(sim, prey)
		"magissa": _witch(sim, prey)
		"kerveros": _dog(sim, prey)


func _prey(sim: MatchSim) -> Wizard:
	var best: Wizard = null
	var dist := INF
	for w in sim.wizards:
		if w.alive and w.is_visible():
			var l := Arena.delta(center(), w.center()).length()
			if l < dist:
				dist = l
				best = w
	return best


func _move(sim: MatchSim) -> Vector2i:
	var hit := slide(sim.arena)
	on_ground = not flies() and vy >= 0.0 and sim.arena.rect_hits(x, y + 1, width, height)
	return hit


func _edge_ahead(sim: MatchSim) -> bool:
	var px := x + (width + 2 if facing > 0 else -3)
	return on_ground and not sim.arena.solid_at(Vector2(px, y + height + 2))


func _rat(sim: MatchSim, prey: Wizard) -> void:
	vy = minf(vy + sim.gravity(), sim.t.max_fall)
	if on_ground:
		vx = facing * 0.85 * pace
		if _edge_ahead(sim) and sim.foe_rng.randf() < 0.12:
			facing = -facing
		elif prey and sim.foe_rng.randf() < 0.02:
			var d := Arena.delta(center(), prey.center())
			facing = 1 if d.x > 0.0 else -1
			if d.y < 10.0:
				vy = -3.7
				vx = facing * 1.3 * pace
	if _move(sim).x != 0:
		if sim.foe_rng.randf() < 0.4 and on_ground:
			vy = -3.7
		else:
			facing = -facing


func _bat(sim: MatchSim, prey: Wizard) -> void:
	act_t = maxi(act_t - 1, 0)
	var want := drift
	if act_t == 0 and prey:
		want = Arena.delta(center(), prey.center()).normalized()
	want += Vector2(0, sin(age * 0.13) * 0.7)
	vx = move_toward(vx, want.x * 1.05 * pace, 0.05)
	vy = move_toward(vy, want.y * 1.05 * pace, 0.05)
	if absf(vx) > 0.1:
		facing = 1 if vx > 0.0 else -1
	var hit := _move(sim)
	if hit != Vector2i.ZERO and act_t == 0:
		# Bloquée par un mur : elle le longe un moment.
		act_t = 45
		var side := 1.0 if sim.foe_rng.randf() < 0.5 else -1.0
		drift = Vector2(side, 0) if hit.y != 0 else Vector2(0, side)


func _ghost(_sim: MatchSim, prey: Wizard) -> void:
	if prey:
		var d := Arena.delta(center(), prey.center())
		vx = move_toward(vx, d.normalized().x * 0.62 * pace, 0.02)
		vy = move_toward(vy, d.normalized().y * 0.62 * pace, 0.02)
		facing = 1 if d.x > 0.0 else -1
	rx += vx
	ry += vy
	x = posmod(x + roundi(rx), Arena.W)
	y = posmod(y + roundi(ry), Arena.H)
	rx -= roundi(rx)
	ry -= roundi(ry)


func _shoot(sim: MatchSim, d: Vector2, speed: float) -> void:
	var s := Spell.new()
	s.owner = owner_id()
	s.homing = false
	s.pos = Arena.wrap(chest())
	s.dir = d
	s.speed = speed
	s.radius = sim.t.lethal_radius
	s.life = 150
	s.max_life = s.life
	sim.add_spell(s)
	sim.emit("ennemi_tir", {"ennemi": id, "sort": s.id, "pos": s.pos, "dir": d})


func _witch(sim: MatchSim, prey: Wizard) -> void:
	vy = minf(vy + sim.gravity(), sim.t.max_fall)
	act_t += 1
	if warn_t > 0:
		vx = 0.0
		warn_t -= 1
		if prey:
			var d := Arena.delta(chest(), prey.target_point())
			facing = 1 if d.x > 0.0 else -1
			if warn_t == 0:
				_shoot(sim, d.normalized(), 3.4 * minf(pace, 1.3))
	else:
		vx = facing * 0.45
		if on_ground and _edge_ahead(sim):
			facing = -facing
			vx = 0.0
		if prey and act_t > 110:
			var d := Arena.delta(center(), prey.center())
			if d.length() < 230.0 and sim.arena.ray_clear(center(), d):
				act_t = 0
				warn_t = 38
				sim.emit("ennemi_vise", {"ennemi": id, "pos": center()})
	if _move(sim).x != 0:
		facing = -facing


func _dog(sim: MatchSim, prey: Wizard) -> void:
	vy = minf(vy + sim.gravity(), sim.t.max_fall)
	act_t += 1
	if warn_t > 0:
		vx = 0.0
		warn_t -= 1
		if warn_t == 0 and prey:
			var d := Arena.delta(center(), prey.center())
			facing = 1 if d.x > 0.0 else -1
			if sim.arena.ray_clear(center(), d) and sim.foe_rng.randf() < 0.55:
				for k in 3:   # une boule de feu par tête
					_shoot(sim, d.normalized().rotated((k - 1) * 0.3), 3.2)
			else:
				vy = -4.6
				vx = facing * 2.6
	elif on_ground:
		vx = move_toward(vx, facing * 0.9 * pace, 0.2)
		if prey and age % 40 == 0:
			facing = 1 if Arena.delta(center(), prey.center()).x > 0.0 else -1
		if act_t > 120:
			act_t = 0
			warn_t = 40
			sim.emit("ennemi_vise", {"ennemi": id, "pos": center()})
	if _move(sim).x != 0:
		facing = -facing
		if on_ground:
			vy = -4.4
			vx = facing * -1.5


## Renvoie vrai si le coup a porté.
func hurt(sim: MatchSim, by: int, damage: int, cause: String) -> bool:
	if not alive or spawn_t > 0 or hurt_t > 0:
		return false
	hp -= damage
	hurt_t = 24 if boss() else 0
	if hp > 0:
		sim.emit("ennemi_touche", {"ennemi": id, "par": by, "pos": center()})
		return true
	alive = false
	var ice := frozen_t > 0
	if by >= 0:
		sim.kills[by] += 1
	sim.emit("ennemi_mort", {"ennemi": id, "genre": kind, "par": by, "cause": cause, "pos": center(), "glace": ice})
	return true


## Sort faible : repousse au sol, fige en l'air, brise ce qui est déjà figé.
func harass(sim: MatchSim, by: int, dir: Vector2) -> void:
	if spawn_t > 0:
		return
	sim.reward(by, -1)
	if frozen_t > 0:
		hurt(sim, by, 1, "statue")
	elif boss():
		vx = signf(dir.x) * 1.5
		warn_t = 0   # son attaque est interrompue
	elif on_ground:
		push(sim, signf(dir.x) if absf(dir.x) > 0.1 else float(-facing), sim.t.push_speed, sim.t.foe_stun)
		sim.emit("othisi", {"ennemi": id, "par": by, "pos": center()})
	else:
		frozen_t = sim.t.foe_freeze
		warn_t = 0
		sim.emit("pagos", {"ennemi": id, "par": by, "pos": center()})


func push(sim: MatchSim, side: float, speed: float, ticks: int) -> void:
	vx = side * speed
	vy = -sim.t.push_lift
	on_ground = false
	warn_t = 0
	stun_t = ticks


func state() -> Array:
	return [id, kind, x, y, rx, ry, vx, vy, hp, facing, spawn_t, frozen_t, stun_t, warn_t, act_t]
