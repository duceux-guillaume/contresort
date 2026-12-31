class_name Contacts
## Ce qui se passe quand sorts, corps et ondes de choc se rencontrent. Aucun état : tout est dans la simulation.


## Deux Keravnos rivaux s'annulent et repoussent ceux qui sont tout près.
static func clashes(sim: MatchSim) -> void:
	for i in sim.spells.size():
		for j in range(i + 1, sim.spells.size()):
			var a := sim.spells[i]
			var b := sim.spells[j]
			if a.dead or b.dead or not a.lethal or not b.lethal or a.owner == b.owner or sim.allies(a.owner, b.owner) \
					or (a.salvo != 0 and a.salvo == b.salvo):   # une salve renvoyée ne se heurte pas elle-même
				continue
			var d := Arena.delta(a.pos, b.pos)
			# Face à face, deux sorts rapides pourraient se croiser entre deux ticks.
			var reach := sim.t.clash_distance
			if a.dir.dot(b.dir) < -0.5:
				reach = maxf(reach, (a.speed + b.speed) * 0.5 + 1.0)
			if d.length() > reach:
				continue
			a.dead = true
			b.dead = true
			var mid := Arena.wrap(a.pos + d * 0.5)
			sim.emit("collision", {"pos": mid, "sorts": [a.id, b.id]})
			for w in sim.wizards:
				var away := Arena.delta(mid, w.center())
				if w.alive and w.frozen_t == 0 and w.dash_t == 0 and away.length() < sim.t.clash_radius:
					var dir := away.normalized() if away.length() > 1.0 else Vector2.UP
					w.vx = dir.x * sim.t.clash_push
					w.vy = dir.y * sim.t.clash_push - 1.0
					w.on_ground = false
					w.stun_t = 10


## Contacts entre mages : contres au bouclier, écrasements, chocs.
static func bodies(sim: MatchSim) -> void:
	for a in sim.wizards:
		for b in sim.wizards:
			if a == b or not a.alive or not b.alive:
				continue
			if b.frozen_t > 0 and not sim.locked and not sim.allies(a.index, b.index) and a.overlaps(b, -1):
				b.shatter(sim, a.index)
			elif a.dash_t > 0:
				_dash_into(sim, a, b)
				if a.diving() and not sim.locked:
					_stomp(sim, a, b)
			elif not sim.locked:
				_stomp(sim, a, b)
	for i in sim.wizards.size():
		for j in range(i + 1, sim.wizards.size()):
			_bump(sim, sim.wizards[i], sim.wizards[j])


## Un dash traverse un mage, sauf s'il a levé sa protection.
static func _dash_into(sim: MatchSim, a: Wizard, b: Wizard) -> void:
	if b.shield_age < 0 or sim.allies(a.index, b.index):
		return
	var d := Arena.delta(b.center(), a.center())
	if a.distance_to(b.center()) > sim.t.shield_radius or a.dash_dir.dot(-d) < 0.0:
		return
	_repel(sim, a, b, "dash", d.normalized() if d.length() > 1.0 else -a.dash_dir)


static func _stomp(sim: MatchSim, a: Wizard, b: Wizard) -> void:
	if b.dash_t > 0 or b.invuln_t > 0 or not a.lands_on(b):
		return
	var d := Arena.delta(Vector2(b.x, b.y), Vector2(a.x, a.y + a.height))
	a.dash_t = 0
	a.dive = false
	if sim.allies(a.index, b.index):   # entre alliés, la tête sert de tremplin
		a.vy = -sim.t.stomp_bounce
		a.can_dash = true
		return
	if b.shield_age >= 0:
		_repel(sim, a, b, "ecrasement", Vector2(signf(d.x) * 0.5 if d.x != 0.0 else a.facing * -0.5, -1.0).normalized())
		return
	b.strike(sim, a.index, "ecrasement", Vector2.ZERO)
	a.vy = -sim.t.stomp_bounce
	a.can_dash = true


## b contre le contact de a. Un contre parfait repousse beaucoup plus loin.
static func _repel(sim: MatchSim, a: Wizard, b: Wizard, what: String, away: Vector2) -> void:
	a.dive = false
	a.sliding = false
	var perfect := b.shield_age < sim.t.body_parry_window
	var power := sim.t.repel_perfect_speed if perfect else sim.t.repel_speed
	sim.emit("contre", {"joueur": b.index, "sur": a.index, "geste": what, "parfait": perfect,
		"ecart": b.shield_age, "pos": Arena.wrap(b.center() + away * 8.0)})
	a.dash_t = 0
	a.vx = away.x * power
	a.vy = minf(away.y * power, -1.6)
	a.on_ground = false
	a.stun_t = sim.t.repel_perfect_stun if perfect else sim.t.repel_stun
	b.shield_age = -1
	b.shield_cd = 0 if perfect else sim.t.shield_block_cooldown
	b.guard_t = sim.t.guard_grace
	b.guard_perfect = perfect
	if perfect:
		b.parry_anim = 18


## Deux mages qui se touchent rebondissent l'un sur l'autre.
static func _bump(sim: MatchSim, a: Wizard, b: Wizard) -> void:
	if not a.alive or not b.alive or a.frozen_t > 0 or b.frozen_t > 0 or a.dash_t > 0 or b.dash_t > 0 or a.invuln_t > 0 or b.invuln_t > 0:
		return
	var d := Arena.delta(a.center(), b.center())
	if absf(d.x) >= Wizard.WIDTH or absf(d.y) >= (a.height + b.height) * 0.5:
		return
	_steal(sim, a, b, d)
	var side := signf(d.x) if d.x != 0.0 else 1.0
	var push_a := maxf(sim.t.bump_speed, absf(b.vx) * 0.8)
	var push_b := maxf(sim.t.bump_speed, absf(a.vx) * 0.8)
	a.vx = -side * push_a
	a.move_lock = sim.t.bump_lock
	b.vx = side * push_b
	b.move_lock = sim.t.bump_lock
	if a.bump_cd == 0 or b.bump_cd == 0:
		sim.emit("choc", {"joueur": a.index, "avec": b.index, "pos": Arena.wrap(a.center() + d * 0.5)})
	a.bump_cd = 12
	b.bump_cd = 12


## Entre alliés, celui qui bouscule prend le sort de coffre de l'autre. S'il en portait un, ils échangent.
static func _steal(sim: MatchSim, a: Wizard, b: Wizard, d: Vector2) -> void:
	if not sim.options.get("vol_sort", false) or not sim.allies(a.index, b.index) or a.index >= sim.players or a.steal_cd > 0 or b.steal_cd > 0:
		return
	var way := d.normalized()
	var rush_a := Vector2(a.vx, a.vy).dot(way)
	var rush_b := -Vector2(b.vx, b.vy).dot(way)
	var thief := a if rush_a > rush_b else b
	var victim := b if thief == a else a
	if rush_a == rush_b or maxf(rush_a, rush_b) < sim.t.steal_speed or victim.spell_mod() == "":
		return
	var loot := victim.spell_mod()
	var shots := victim.charges
	var own := thief.spell_mod()
	var left := thief.charges
	victim.drop_mod(loot)
	thief.give(sim, loot, shots)
	if own != "":
		victim.give(sim, own, left)
	a.steal_cd = sim.t.steal_cooldown
	b.steal_cd = sim.t.steal_cooldown
	sim.emit("vol", {"joueur": thief.index, "a": victim.index, "bonus": loot, "pos": thief.center()})


## Tue à découvert et de près ; plus loin ou derrière un mur, l'onde de choc repousse. Le lanceur est toujours repoussé.
static func explode(sim: MatchSim, pos: Vector2, by: int) -> void:
	sim.emit("explosion", {"joueur": by, "pos": pos})
	for w in _in_wave(sim, pos, by, sim.t.ekrixi_wave):
		var d := Arena.delta(pos, w.center())
		var away := d.normalized() if d.length() > 1.0 else Vector2.UP
		var covered := w.shield_age >= 0 or w.guard_t > 0
		if w.index != by and not covered and d.length() <= sim.t.ekrixi_radius + 5.0 and sim.arena.ray_clear(pos, d):
			w.strike(sim, by, "ekrixi", away)
		else:
			w.blast(sim, by, away, sim.t.ekrixi_push)


## Seismos : l'onde sonne sans tuer, et traverse les murs. Si elle touche un rival, le sort mortel est rechargé.
static func quake(sim: MatchSim, pos: Vector2, by: int) -> void:
	sim.emit("seisme", {"joueur": by, "pos": pos})
	for w in _in_wave(sim, pos, by, sim.t.seismos_wave):
		var d := Arena.delta(pos, w.center())
		if w.index != by and w.blast(sim, by, d.normalized() if d.length() > 1.0 else Vector2.UP, sim.t.seismos_push):
			sim.reward(by, w.index)


## Mages qu'une onde de choc peut atteindre, son auteur compris.
static func _in_wave(sim: MatchSim, pos: Vector2, by: int, reach: float) -> Array[Wizard]:
	return sim.wizards.filter(func(w: Wizard) -> bool:
		return not sim.locked and w.alive and w.dash_t == 0 and w.invuln_t == 0 and not sim.spares(by, w.index) and Arena.delta(pos, w.center()).length() <= reach)
