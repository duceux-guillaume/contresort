class_name Spell extends RefCounted

var id := 0
var lethal := true
var owner := 0
var pos := Vector2.ZERO
var dir := Vector2.RIGHT
var speed := 5.0
var radius := 3.0
var life := 100
var max_life := 100
var reflects := 0
var owner_safe := true         ## faux dès que le sort s'est éloigné de son lanceur
var dodged := {}               ## joueurs qui l'ont déjà traversé en dash
var dead := false
var mod := ""                  ## modificateur de sort (voir Mods)
var pierce := 0                ## murs encore traversables
var in_wall := false
var bounces := 0
var homing := true             ## les sorts des créatures vont tout droit
var portal_cd := 0


func step(sim: MatchSim) -> void:
	life -= 1
	if life <= 0:
		dead = true
		sim.emit("extinction", {"sort": id, "pos": pos})
		return
	portal_cd = maxi(portal_cd - 1, 0)
	_home(sim)
	var wind := sim.wind()
	if wind != 0.0:
		var v := dir * speed + Vector2(wind, 0)
		dir = v.normalized()
		speed = clampf(v.length(), 2.5, sim.t.reflect_max_speed)
	var n := ceili(speed / 2.0)
	for i in n:
		var next := Arena.wrap(pos + dir * (speed / n))
		if sim.arena.solid_at(next):
			if pierce > 0:
				in_wall = true
				pos = next
				continue
			if bounces > 0:
				_bounce(sim)
				continue
			dead = true
			sim.emit("impact", {"sort": id, "pos": next, "mortel": lethal})
			if mod == "ekrixi":
				sim.explode(pos, owner)
			return
		pos = next
		if in_wall:
			in_wall = false
			pierce -= 1
		if portal_cd == 0:
			var exit := sim.portal_exit(pos)
			if exit != Vector2.INF:
				pos = exit
				portal_cd = sim.t.portal_cooldown
				owner_safe = false
				sim.emit("portail", {"pos": pos})
		for w in sim.wizards:
			if w.alive and _touch(sim, w):
				return
		for f in sim.foes:
			if owner >= 0 and _touch_foe(sim, f):
				return


func _touch_foe(sim: MatchSim, f: Foe) -> bool:
	if not f.alive or f.spawn_t > 0 or f.distance_to(pos) > radius + 1.0:
		return false
	dead = true
	if not lethal:
		f.harass(sim, owner, dir)
		return true
	f.hurt(sim, owner, 2 if reflects > 0 else 1, mod if mod != "" else "keravnos")
	sim.emit("impact", {"sort": id, "pos": pos, "mortel": true})
	if mod == "ekrixi":
		sim.explode(pos, owner)
	return true


func _bounce(sim: MatchSim) -> void:
	bounces -= 1
	owner_safe = false
	var hx := sim.arena.solid_at(pos + Vector2(dir.x * 2.0, 0))
	var hy := sim.arena.solid_at(pos + Vector2(0, dir.y * 2.0))
	if hx or not hy:
		dir.x = -dir.x
	if hy or not hx:
		dir.y = -dir.y
	sim.emit("rebond", {"sort": id, "pos": pos})


func _home(sim: MatchSim) -> void:
	if in_wall or not homing:
		return
	var t := sim.t
	var guided := mod == "kynigos"
	var cone := PI if guided else deg_to_rad(t.homing_cone)
	var reach := 500.0 if guided else t.homing_range
	var best := INF
	var turn := 0.0
	for target in sim.targets(owner):
		for d in Arena.paths(pos, target):
			var a := dir.angle_to(d)
			if d.length() < minf(reach, best) and absf(a) <= cone and sim.arena.ray_clear(pos, d):
				best = d.length()
				turn = a
	var limit := deg_to_rad(t.kynigos_turn if guided else t.homing_turn)
	dir = dir.rotated(clampf(turn, -limit, limit)).normalized()


## Vrai si le sort s'arrête ici (détruit ou renvoyé).
func _touch(sim: MatchSim, w: Wizard) -> bool:
	var d := Arena.delta(w.center(), pos)
	if w.index == owner and owner_safe:
		if d.length() > 20.0:
			owner_safe = false
		return false
	if sim.allies(owner, w.index):
		return false
	if w.shield_age >= 0 and d.length() <= sim.t.shield_radius + radius:
		if w.shield_age < sim.t.parry_window:
			_reflect(sim, w)
		else:
			dead = true
			w.blocked(sim, self)
		return true
	# Tirs groupés : la protection qui vient de servir couvre aussi les suivants.
	if w.guard_t > 0 and reflects == 0 and d.length() <= sim.t.shield_radius + radius:
		if w.guard_perfect:
			_reflect(sim, w)
		else:
			dead = true
		return true
	var nearest := Vector2(
		clampf(d.x, -Wizard.WIDTH * 0.5, Wizard.WIDTH * 0.5),
		clampf(d.y, -Wizard.HEIGHT * 0.5, Wizard.HEIGHT * 0.5))
	if d.distance_to(nearest) > radius or sim.locked:
		return false
	if w.dash_t > 0 or w.invuln_t > 0:
		if not dodged.has(w.index):
			dodged[w.index] = true
			sim.emit("esquive", {"joueur": w.index, "sort": id, "pos": pos})
		return false
	dead = true
	if lethal:
		if mod == "ekrixi":
			sim.explode(pos, owner)
		if w.alive and w.invuln_t == 0:
			w.strike(sim, owner, mod if mod != "" else "keravnos", dir)
	else:
		w.harass(sim, owner, dir)
	return true


func _reflect(sim: MatchSim, w: Wizard) -> void:
	var from := owner
	var back := -dir
	var foe := sim.body_of(from)
	if from != w.index and foe and foe.alive:
		var d := Arena.delta(w.center(), foe.center())
		if d.length() > 1.0 and sim.arena.ray_clear(w.center(), d):
			back = d.normalized()
	pos = Arena.wrap(w.center())
	dir = back
	speed = minf(speed * sim.t.reflect_boost, sim.t.reflect_max_speed)
	owner = w.index
	homing = true
	owner_safe = true
	life = max_life
	reflects += 1
	dodged.clear()
	var age := w.shield_age
	w.parried()
	sim.emit("renvoi", {"joueur": w.index, "de": from, "sort": id, "pos": pos,
		"mortel": lethal, "ecart": age, "vitesse": speed, "echange": reflects})
