class_name Robot extends RefCounted
## Adversaire simple. Il ne fait que produire des commandes, comme une vraie manette.

var index := 0
var skill := 0.6               ## chance de réagir à un sort qui arrive
var rng := RandomNumberGenerator.new()

var _wander := 0
var _wander_t := 0
var _hold_jump := 0
var _last := Vector2.ZERO
var _still := 0
var _judged := {}              ## sorts déjà évalués, pour ne tirer les dés qu'une fois
var _duck := 0
var _was_action := false


func _init(p_index: int, seed_value: int, p_skill := 0.6) -> void:
	index = p_index
	skill = p_skill
	rng.seed = hash([seed_value, p_index, "robot"])


func decide(sim: MatchSim) -> int:
	var me := sim.wizards[index]
	if not me.alive or sim.phase == MatchSim.Phase.INTRO:
		return 0
	var foe := _nearest(sim, me)
	# Sans rival visible, il erre.
	var d := Arena.delta(me.center(), foe.center()) if foe else Vector2.ZERO
	var goal := d
	for c in sim.chests:
		var to := Arena.delta(me.center(), c.pos - Vector2(0, 5))
		if to.length() < 130.0 and (to.length() < goal.length() or foe == null):
			goal = to
	var move := Vector2i(signi(int(goal.x)) if absf(goal.x) > (24.0 if goal == d else 3.0) else 0, 0)
	_wander_t -= 1
	if _wander_t <= 0:
		_wander_t = rng.randi_range(25, 90)
		_wander = rng.randi_range(-1, 1) if rng.randf() < 0.55 else 0
	if _wander != 0:
		move.x = _wander
	_still = _still + 1 if me.center().distance_to(_last) < 0.5 else 0
	_last = me.center()
	if _still > 30:
		_wander = 1 if rng.randf() < 0.5 else -1
		_wander_t = 40
		_still = 0

	var out := 0
	var action := 0
	# Saut : cible plus haute, obstacle devant, ou simple envie de bouger.
	if _hold_jump > 0:
		_hold_jump -= 1
		out |= Intent.JUMP
	elif me.ledge != 0:
		if rng.randf() < 0.1:
			_hold_jump = 16
	elif me.on_ground or me.wall != 0:
		var ahead := move.x != 0 and sim.arena.rect_hits(me.x + move.x * 4, me.y, Wizard.WIDTH, me.height)
		if ahead or (goal.y < -20.0 and rng.randf() < 0.08) or rng.randf() < 0.012:
			_hold_jump = rng.randi_range(10, 24)

	# Défense.
	for s in sim.spells:
		if s.owner == index and s.owner_safe or sim.allies(s.owner, index):
			continue
		var to_me := Arena.delta(s.pos, me.center())
		var eta := to_me.length() / s.speed
		if eta < 6.0 and absf(s.dir.angle_to(to_me)) < 0.6 and not _judged.has([s.id, s.reflects]):
			_judged[[s.id, s.reflects]] = true
			var roll := rng.randf()
			if roll < skill * 0.6:
				action = Intent.PROTECT
			elif roll < skill:
				action = Intent.DASH
			elif roll < skill + 0.15 and me.on_ground:
				_duck = 14   # le sort passera au-dessus

	# Créature au contact : se protéger, esquiver, ou lui sauter dessus.
	if sim.survival and foe and action == 0 and d.length() < 30.0 and rng.randf() < skill * 0.35:
		action = [Intent.PROTECT, Intent.DASH, Intent.JUMP][rng.randi() % 3]

	# Attaque : seulement si le rival est dans une des 8 directions et visible.
	var sight := 90.0 if sim.arena_mod == "nyx" else 210.0
	if foe and action == 0 and d.length() < sight and rng.randf() < 0.1:
		var o := roundi(d.angle() / (PI / 4.0))
		var snapped := Vector2.from_angle(o * PI / 4.0)
		if absf(snapped.angle_to(d)) < deg_to_rad(20.0) and sim.arena.ray_clear(me.center(), d):
			action = Intent.SPELL
			move = Vector2i(roundi(snapped.x), roundi(snapped.y))
	if action == 0 and rng.randf() < 0.006:
		action = Intent.DASH
		if me.on_ground:
			move.y = int(rng.randf() < 0.5)       # glissade
		elif d.y > 30.0 and absf(d.x) < 14.0 or rng.randf() < 0.2:
			move = Vector2i(0, 1)                 # plongeon
	if _duck > 0:
		_duck -= 1
		move = Vector2i(0, 1)

	# Un bouton doit être relâché avant d'être pressé à nouveau.
	if _was_action:
		action = 0
	_was_action = action != 0
	return out | action | Intent.from_dir(move)


func _nearest(sim: MatchSim, me: Wizard) -> Body:
	var best: Body = null
	var dist := INF
	var rivals: Array[Body] = []
	rivals.assign(sim.foes if sim.survival else sim.wizards)
	for b in rivals:
		if b == me or not b.alive or (b is Wizard and not (b as Wizard).is_visible()):
			continue
		var l := Arena.delta(me.center(), b.center()).length()
		if l < dist:
			dist = l
			best = b
	return best
