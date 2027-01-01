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
var salvo := 0                 ## Triaina : numéro commun aux tirs d'une même salve
var pierce := 0                ## murs encore traversables
var in_wall := false
var bounces := 0
var low := false              ## tiré accroupi : suit aussi les cibles accroupies
var homing := true             ## les adversaires les plus simples tirent tout droit
var portal_cd := 0
var way := Vector2.INF         ## Kynigos : point à rejoindre pour contourner un mur


func step(sim: MatchSim) -> void:
	life -= 1
	if life <= 0:
		dead = true
		sim.emit("extinction", {"joueur": owner, "sort": id, "pos": pos, "dir": dir, "mortel": lethal})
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
			if lethal:
				sim.crack(Vector2i(next / Arena.TILE), 1)
			sim.emit("impact", {"sort": id, "pos": next, "mortel": lethal})
			if mod == "ekrixi":
				Contacts.explode(sim, pos, owner)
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


## Echo : repart droit sur le rival le plus proche en vue, sinon vers le passage qui y mène. Sans rival, selon l'angle.
func _bounce(sim: MatchSim) -> void:
	bounces -= 1
	owner_safe = false
	sim.emit("rebond", {"sort": id, "pos": pos})
	var best := Vector2.INF
	var rivals := sim.targets(owner, low)
	for target in rivals:
		for d in Arena.paths(pos, target):
			if d.length() < best.length() and sim.arena.ray_clear(pos, d):
				best = d
	if best == Vector2.INF:
		var next := sim.arena.way(pos, rivals)
		if next != Vector2.INF:
			best = Arena.delta(pos, next)
	if best != Vector2.INF and best.length() > 1.0:
		dir = best.normalized()
		return
	var hx := sim.arena.solid_at(pos + Vector2(dir.x * 2.0, 0))
	var hy := sim.arena.solid_at(pos + Vector2(0, dir.y * 2.0))
	if hx or not hy:
		dir.x = -dir.x
	if hy or not hx:
		dir.y = -dir.y


func _home(sim: MatchSim) -> void:
	if in_wall or not homing:
		return
	var t := sim.t
	var guided := mod == "kynigos"
	var cone := PI if guided else deg_to_rad(t.homing_cone)
	var reach := 500.0 if guided else t.homing_range
	var best := INF
	var turn := 0.0
	for target in sim.targets(owner, low):
		for d in Arena.paths(pos, target):
			var a := dir.angle_to(d)
			if d.length() < minf(reach, best) and absf(a) <= cone and sim.arena.ray_clear(pos, d):
				best = d.length()
				turn = a
	var limit := deg_to_rad(t.kynigos_turn if guided else t.homing_turn * sim.assist(owner))
	if guided and best == INF:   # personne en vue : il fait le tour
		if life % 4 == 0 or way == Vector2.INF:
			way = sim.arena.way(pos, sim.targets(owner, low))
		if way != Vector2.INF:
			turn = dir.angle_to(Arena.delta(pos, way))
			limit = deg_to_rad(t.kynigos_corner)
	dir = dir.rotated(clampf(turn, -limit, limit)).normalized()


## Vrai si le sort s'arrête ici (détruit ou renvoyé).
func _touch(sim: MatchSim, w: Wizard) -> bool:
	var d := Arena.delta(w.center(), pos)
	if w.index == owner and owner_safe:
		if d.length() > 20.0:
			owner_safe = false
		return false
	if sim.spares(owner, w.index):
		return false
	if w.wards(-dir) and d.length() <= sim.t.shield_radius + radius:
		dead = true
		w.ward_hit(sim, self)
		return true
	if w.shield_age >= 0 and d.length() <= sim.t.shield_radius + radius:
		if w.shield_age < sim.t.parry_window:
			_reflect(sim, w)
		else:
			dead = true
			w.blocked(sim, self)
		return true
	# Tirs groupés : la protection qui vient de servir en couvre un deuxième, presque simultané. Pas un troisième.
	if w.guard_t > 0 and reflects == 0 and d.length() <= sim.t.shield_radius + radius:
		w.guard_t = 0
		if w.guard_perfect:
			_reflect(sim, w)
			w.guard_t = 0
		else:
			dead = true
		return true
	if w.distance_to(pos) > radius or sim.locked:
		return false
	# La salve qui vient de briser Aigis passe au travers du répit : le deuxième tir tue.
	var safe := w.invuln_t > 0 and (salvo == 0 or salvo != w.aigis_salvo)
	if w.dash_t > 0 or safe:
		if not dodged.has(w.index):
			dodged[w.index] = true
			sim.emit("esquive", {"joueur": w.index, "sort": id, "pos": pos})
		return false
	dead = true
	if lethal:
		if mod == "ekrixi":
			Contacts.explode(sim, pos, owner)
		if w.alive:
			w.aigis_salvo = salvo if w.has("aigis") else 0
			w.strike(sim, owner, mod if mod != "" else "keravnos", dir)
	else:
		w.harass(sim, owner, dir)
	return true


func _reflect(sim: MatchSim, w: Wizard) -> void:
	var from := owner
	var back := -dir
	var foe := sim.wizards[from]
	if from != w.index and foe.alive:
		var d := Arena.delta(w.chest(), foe.center())
		if d.length() > 1.0 and sim.arena.ray_clear(w.chest(), d):
			back = d.normalized()
	pos = Arena.wrap(w.chest())
	dir = back
	speed = minf(speed * sim.t.reflect_boost, sim.t.reflect_max_speed)
	owner = w.index
	homing = true
	low = w.low
	owner_safe = true
	life = max_life
	reflects += 1
	dodged.clear()
	var age := w.shield_age
	w.parried()
	sim.emit("renvoi", {"joueur": w.index, "de": from, "sort": id, "pos": pos,
		"mortel": lethal, "ecart": age, "vitesse": speed, "echange": reflects})
