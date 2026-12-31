class_name MatchSim extends RefCounted
## Un match complet, déterministe : même graine + mêmes commandes = même résultat.

enum Phase { INTRO, PLAY, ROUND_END, OVER }

var t: Tuning
var seed_value := 0
var points_to_win := 5
var training := false          ## tests : la manche ne se termine jamais

var tick := 0
var phase := Phase.INTRO
var phase_t := 0
var round_no := 0
var locked := false            ## résultat de manche figé : plus de dégâts
var winner := -1               ## vainqueur de la dernière manche, ou du match
var scores := PackedInt32Array()
var wizards: Array[Wizard] = []
var spells: Array[Spell] = []
var arena: Arena
var events: Array[Dictionary] = []   ## événements du dernier tick
var options := {}              ## {"coffres": bool, "arenes": bool}
var chests: Array[Chest] = []
var arena_mod := ""            ## modificateur de cette manche (voir Mods)
var portals: Array[Vector2] = []
var survival: Survival = null  ## présent en mode survie : pas de duel, des vagues de créatures
var foes: Array[Foe] = []
var kills := PackedInt32Array()
var foe_rng := RandomNumberGenerator.new()
var _next_spell := 1
var _rng := RandomNumberGenerator.new()


func _init(p_seed: int, count: int, points := 5, tuning: Tuning = null, p_options := {}) -> void:
	options = p_options
	t = tuning if tuning else Tuning.new()
	seed_value = p_seed
	points_to_win = points
	scores.resize(count)
	kills.resize(count)
	foe_rng.seed = hash([p_seed, "creatures"])
	if options.get("mode", "") == "survie":
		survival = Survival.new()
		survival.pause_t = 60
	_start_round()


## Mini-arène de test : pas d'intro, pas de fin de manche.
static func sandbox(p_arena: Arena, cells: Array) -> MatchSim:
	var s := MatchSim.new(1, cells.size())
	s.training = true
	s.arena = p_arena
	s.phase = Phase.PLAY
	for i in cells.size():
		s.wizards[i].place(cells[i])
		s.wizards[i].on_ground = p_arena.solid(cells[i].x, cells[i].y + 1)
	s.events.clear()
	return s


func emit(kind: String, data := {}) -> void:
	var e := {"t": tick, "e": kind}
	e.merge(data)
	events.append(e)


func add_spell(s: Spell) -> void:
	s.id = _next_spell
	_next_spell += 1
	spells.append(s)


func alive_count() -> int:
	var n := 0
	for w in wizards:
		n += int(w.alive)
	return n


func _start_round() -> void:
	round_no += 1
	phase = Phase.INTRO
	phase_t = 0
	locked = false
	winner = -1
	spells.clear()
	wizards.clear()
	chests.clear()
	foes.clear()
	arena = ArenaGen.generate(hash([seed_value, round_no]))
	_rng.seed = hash([seed_value, round_no, "bonus"])
	var mod := ""
	if options.get("arenes", false) and round_no > 1 and _rng.randf() < t.arena_mod_chance:
		var pool := Mods.of_type("arene")
		mod = pool[_rng.randi() % pool.size()]
	set_arena_mod(mod)
	var count := scores.size()
	for i in count:
		var w := Wizard.new()
		w.index = i
		var stride := 2 if count == 2 else 1
		w.place(arena.spawns[(i * stride + round_no - 1) % 4])
		w.on_ground = true
		wizards.append(w)
	emit("manche", {"numero": round_no, "arene": arena_mod})


func step(intents: PackedInt32Array) -> void:
	events.clear()
	tick += 1
	phase_t += 1
	match phase:
		Phase.INTRO:
			for i in wizards.size():
				wizards[i].prev = intents[i]
			if phase_t >= t.intro_ticks:
				phase = Phase.PLAY
				phase_t = 0
				emit("debut")
		Phase.PLAY:
			_world(intents)
			if training:
				return
			if survival:
				survival.step(self)
				if alive_count() == 0:
					phase = Phase.ROUND_END
					phase_t = 0
				return
			if alive_count() <= 1:
				phase = Phase.ROUND_END
				phase_t = 0
			elif phase_t >= t.round_limit:
				emit("temps_ecoule")
				phase = Phase.ROUND_END
				phase_t = t.settle_ticks - 1
		Phase.ROUND_END:
			_world(intents)
			if survival:
				if phase_t >= 110:
					phase = Phase.OVER
					emit("defaite", {"vague": survival.wave, "victimes": Array(kills)})
				return
			if phase_t == t.settle_ticks:
				_settle()
			elif phase_t >= t.round_end_ticks:
				if winner >= 0 and scores[winner] >= points_to_win:
					phase = Phase.OVER
					phase_t = 0
					emit("victoire", {"joueur": winner})
				else:
					_start_round()


func _settle() -> void:
	locked = true
	if alive_count() == 1:
		for w in wizards:
			if w.alive:
				winner = w.index
		scores[winner] += 1
	emit("fin_manche", {"gagnant": winner, "scores": Array(scores)})


func _world(intents: PackedInt32Array) -> void:
	for w in wizards:
		w.step(self, intents[w.index])
	for f in foes:
		f.step(self)
	for s in spells:
		if not s.dead:
			s.step(self)
	_clashes()
	_contacts()
	_foe_contacts()
	foes = foes.filter(func(f: Foe) -> bool: return f.alive)
	_chests()
	spells = spells.filter(func(s: Spell) -> bool: return not s.dead)


func _clashes() -> void:
	for i in spells.size():
		for j in range(i + 1, spells.size()):
			var a := spells[i]
			var b := spells[j]
			if a.dead or b.dead or not a.lethal or not b.lethal or a.owner == b.owner or (survival and (a.owner >= 0) == (b.owner >= 0)):
				continue
			var d := Arena.delta(a.pos, b.pos)
			# Face à face, deux sorts rapides pourraient se croiser entre deux ticks.
			var reach := t.clash_distance
			if a.dir.dot(b.dir) < -0.5:
				reach = maxf(reach, (a.speed + b.speed) * 0.5 + 1.0)
			if d.length() > reach:
				continue
			a.dead = true
			b.dead = true
			var mid := Arena.wrap(a.pos + d * 0.5)
			emit("collision", {"pos": mid, "sorts": [a.id, b.id]})
			for w in wizards:
				var away := Arena.delta(mid, w.center())
				if w.alive and w.frozen_t == 0 and w.dash_t == 0 and away.length() < t.clash_radius:
					var dir := away.normalized() if away.length() > 1.0 else Vector2.UP
					w.vx = dir.x * t.clash_push
					w.vy = dir.y * t.clash_push - 1.0
					w.on_ground = false
					w.stun_t = 10


## Contacts entre mages : contres au bouclier, écrasements, chocs.
func _contacts() -> void:
	for a in wizards:
		for b in wizards:
			if a == b or not a.alive or not b.alive:
				continue
			if b.frozen_t > 0 and not locked and a.overlaps(b, -1):
				b.shatter(self, a.index)
			elif a.dash_t > 0:
				_dash_into(a, b)
				if a.diving() and not locked:
					_stomp(a, b)
			elif not locked:
				_stomp(a, b)
	for i in wizards.size():
		for j in range(i + 1, wizards.size()):
			_bump(wizards[i], wizards[j])


## Un dash traverse un mage, sauf s'il a levé sa protection.
func _dash_into(a: Wizard, b: Wizard) -> void:
	if b.shield_age < 0:
		return
	var d := Arena.delta(b.center(), a.center())
	if a.distance_to(b.center()) > t.shield_radius or a.dash_dir.dot(-d) < 0.0:
		return
	_repel(a, b, "dash", d.normalized() if d.length() > 1.0 else -a.dash_dir)


func _stomp(a: Wizard, b: Wizard) -> void:
	if b.dash_t > 0 or b.invuln_t > 0 or not a.lands_on(b):
		return
	var d := Arena.delta(Vector2(b.x, b.y), Vector2(a.x, a.y + a.height))
	a.dash_t = 0
	a.dive = false
	if survival:   # entre alliés, la tête sert de tremplin
		a.vy = -t.stomp_bounce
		a.can_dash = true
		return
	if b.shield_age >= 0:
		_repel(a, b, "ecrasement", Vector2(signf(d.x) * 0.5 if d.x != 0.0 else a.facing * -0.5, -1.0).normalized())
		return
	b.strike(self, a.index, "ecrasement", Vector2.ZERO)
	a.vy = -t.stomp_bounce
	a.can_dash = true


## b contre le contact de a. Un contre parfait repousse beaucoup plus loin.
func _repel(a: Wizard, b: Wizard, what: String, away: Vector2) -> void:
	a.dive = false
	a.sliding = false
	var perfect := b.shield_age < t.body_parry_window
	var power := t.repel_perfect_speed if perfect else t.repel_speed
	emit("contre", {"joueur": b.index, "sur": a.index, "geste": what, "parfait": perfect,
		"ecart": b.shield_age, "pos": Arena.wrap(b.center() + away * 8.0)})
	a.dash_t = 0
	a.vx = away.x * power
	a.vy = minf(away.y * power, -1.6)
	a.on_ground = false
	a.stun_t = t.repel_perfect_stun if perfect else t.repel_stun
	b.shield_age = -1
	b.shield_cd = 0 if perfect else t.shield_block_cooldown
	b.guard_t = t.guard_grace
	b.guard_perfect = perfect
	if perfect:
		b.parry_anim = 18


## Créatures : le contact tue, le bouclier repousse, l'écrasement tue, une créature figée se brise.
func _foe_contacts() -> void:
	for f in foes:
		for w in wizards:
			if not f.alive or f.spawn_t > 0 or not w.alive or locked:
				continue
			if f.frozen_t > 0:
				if f.overlaps(w, -1):
					f.hurt(self, w.index, 1, "statue")
				continue
			if (w.dash_t == 0 or w.diving()) and w.lands_on(f):
				w.dash_t = 0
				w.dive = false
				f.hurt(self, w.index, 1, "ecrasement")
				w.vy = -t.stomp_bounce
				w.can_dash = true
				w.invuln_t = maxi(w.invuln_t, 6)
				continue
			if w.shield_age >= 0 and f.harmful() and f.distance_to(w.center()) <= t.shield_radius:
				_repel_foe(f, w)
				continue
			if w.dash_t > 0 or w.invuln_t > 0 or w.guard_t > 0 or not f.harmful() or not f.overlaps(w, 2):
				continue
			w.strike(self, f.owner_id(), f.kind, Vector2(signf(Arena.delta(f.center(), w.center()).x), 0))


func _repel_foe(f: Foe, w: Wizard) -> void:
	var perfect := w.shield_age < t.body_parry_window
	var away := Arena.delta(w.center(), f.center())
	emit("contre", {"joueur": w.index, "ennemi": f.id, "geste": "contact", "parfait": perfect,
		"ecart": w.shield_age, "pos": Arena.wrap(w.center() + away.normalized() * 8.0)})
	w.shield_age = -1
	w.shield_cd = 0 if perfect else t.shield_block_cooldown
	w.guard_t = t.guard_grace
	w.guard_perfect = perfect
	if perfect:
		w.parry_anim = 18
	var speed := (t.repel_perfect_speed if perfect else t.repel_speed) * (0.6 if f.boss() else 1.0)
	f.push(self, signf(away.x) if away.x != 0.0 else 1.0, speed, (t.foe_stun if perfect else t.foe_stun / 2) / (2 if f.boss() else 1))


## Deux mages qui se touchent rebondissent l'un sur l'autre.
func _bump(a: Wizard, b: Wizard) -> void:
	if not a.alive or not b.alive or a.frozen_t > 0 or b.frozen_t > 0 or a.dash_t > 0 or b.dash_t > 0 or a.invuln_t > 0 or b.invuln_t > 0:
		return
	var d := Arena.delta(a.center(), b.center())
	if absf(d.x) >= Wizard.WIDTH or absf(d.y) >= (a.height + b.height) * 0.5:
		return
	var side := signf(d.x) if d.x != 0.0 else 1.0
	var push_a := maxf(t.bump_speed, absf(b.vx) * 0.8)
	var push_b := maxf(t.bump_speed, absf(a.vx) * 0.8)
	a.vx = -side * push_a
	a.move_lock = t.bump_lock
	b.vx = side * push_b
	b.move_lock = t.bump_lock
	if a.bump_cd == 0 or b.bump_cd == 0:
		emit("choc", {"joueur": a.index, "avec": b.index, "pos": Arena.wrap(a.center() + d * 0.5)})
	a.bump_cd = 12
	b.bump_cd = 12


func explode(pos: Vector2, by: int) -> void:
	emit("explosion", {"joueur": by, "pos": pos})
	for f in foes:
		var to := Arena.delta(pos, f.center())
		if by >= 0 and to.length() < t.ekrixi_radius + f.width * 0.5 and arena.ray_clear(pos, to):
			f.hurt(self, by, 1, "ekrixi")
	for w in wizards:
		var d := Arena.delta(pos, w.center())
		if allies(by, w.index):
			continue
		if not w.alive or w.dash_t > 0 or w.invuln_t > 0 or d.length() > t.ekrixi_radius + 5.0 \
				or not arena.ray_clear(pos, d):
			continue
		var away := d.normalized() if d.length() > 1.0 else Vector2.UP
		if w.shield_age >= 0 or w.guard_t > 0:
			w.vx = away.x * t.repel_speed
			w.vy = -1.6
			w.move_lock = 8
		elif not locked:
			w.strike(self, by, "ekrixi", away)


# --- Camps ---

## En survie, les sorts d'un joueur traversent ses alliés (mais pas lui-même).
func allies(owner: int, index: int) -> bool:
	return survival != null and owner >= 0 and owner != index


## Centres des cibles visibles pour ce lanceur : aide à la visée et guidage.
func targets(owner: int, low := false) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for f in foes:
		if f.alive and f.spawn_t == 0:
			out.append(f.center())
	if survival == null:
		for w in wizards:
			if w.alive and w.index != owner and w.is_visible():
				out.append(w.center() if low else w.target_point())
	return out


## Mage (numéro positif) ou créature (négatif) derrière un sort.
func body_of(owner: int) -> Body:
	if owner >= 0:
		return wizards[owner]
	for f in foes:
		if f.owner_id() == owner:
			return f
	return null


## Sort faible réussi : le mortel du lanceur est prêt aussitôt.
func reward(by: int, victim: int) -> void:
	if by < 0 or by == victim or not wizards[by].alive:
		return
	var w := wizards[by]
	w.nuisance_cd = mini(w.nuisance_cd, t.nuisance_chain)
	if w.lethal_cd > 0:
		w.lethal_cd = 0
		emit("recharge", {"joueur": by, "cause": "sort_faible"})


func lethal_cooldown() -> int:
	return int(t.lethal_cooldown * (t.survival_cooldown if survival else 1.0))


## Survie : nouvelle arène, en gardant les bonus.
func change_arena() -> void:
	var old := wizards.duplicate()
	_start_round()
	for w: Wizard in old:
		wizards[w.index].spell_mod = w.spell_mod
		wizards[w.index].aigis = w.aigis


# --- Modificateurs d'arène ---

func gravity() -> float:
	return t.gravity * (t.selene_gravity if arena_mod == "selene" else 1.0)


## Aiolos : le vent change de sens régulièrement.
func wind() -> float:
	if arena_mod != "aiolos":
		return 0.0
	return t.aiolos_force * (1.0 if (tick / t.aiolos_period) % 2 == 0 else -1.0)


## Chronos : vitesse du temps. L'écran joue moins de ticks par seconde, la simulation reste exacte.
func time_rate() -> float:
	if arena_mod == "chronos" and phase == Phase.PLAY and phase_t % t.chronos_period >= t.chronos_period - t.chronos_ticks:
		return t.chronos_rate
	return 1.0


func set_arena_mod(id: String) -> void:
	arena_mod = id
	portals.clear()
	if id != "hekate":
		return
	# Un portail dans la moitié gauche, l'autre en miroir, dans des espaces dégagés.
	var spots: Array[Vector2i] = []
	for y in range(2, Arena.ROWS - 2):
		for x in range(2, Arena.COLS / 2 - 3):
			var free := true
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					free = free and not arena.solid(x + dx, y + dy)
			for s in arena.spawns:
				free = free and Vector2(s - Vector2i(x, y)).length() > 3.0
			if free:
				spots.append(Vector2i(x, y))
	if spots.is_empty():
		arena_mod = ""
		return
	var c := spots[_rng.randi() % spots.size()]
	portals = [Vector2((c.x + 0.5) * Arena.TILE, (c.y + 0.5) * Arena.TILE),
		Vector2((Arena.COLS - c.x - 0.5) * Arena.TILE, (c.y + 0.5) * Arena.TILE)]


## Sortie du portail touché, ou Vector2.INF.
func portal_exit(p: Vector2) -> Vector2:
	for i in portals.size():
		if Arena.delta(p, portals[i]).length() <= t.portal_radius:
			return portals[1 - i]
	return Vector2.INF


## Entraînement et survie : remet un mage en jeu à sa place de départ.
func respawn(i: int) -> void:
	var w := Wizard.new()
	w.index = i
	w.place(arena.spawns[(i * 2 if wizards.size() == 2 else i) % 4])
	wizards[i] = w


# --- Coffres ---

func _chests() -> void:
	if survival == null and options.get("coffres", false) and phase == Phase.PLAY and phase_t >= t.chest_first \
			and (phase_t - t.chest_first) % t.chest_every == 0 and chests.size() < t.chest_max:
		spawn_chest()
	for c in chests.duplicate():
		for w in wizards:
			if w.alive and c.touches(w):
				chests.erase(c)
				w.give(self, c.bonus)
				emit("coffre_ouvert", {"joueur": w.index, "bonus": c.bonus, "pos": c.pos})
				break


func spawn_chest() -> void:
	var spots: Array[Vector2i] = []
	for cell in ArenaGen.standables(arena):
		var p := Vector2((cell.x + 0.5) * Arena.TILE, (cell.y + 0.5) * Arena.TILE)
		var ok := cell.y > 1 and cell.y < Arena.ROWS - 1
		for w in wizards:
			ok = ok and (not w.alive or Arena.delta(p, w.center()).length() > 60.0)
		for c in chests:
			ok = ok and Arena.delta(p, c.pos).length() > 60.0
		if ok:
			spots.append(cell)
	if spots.is_empty():
		return
	var pool := Mods.of_type("sort") + Mods.of_type("joueur")
	if survival:
		pool.erase("metathesi")   # pas de rival avec qui échanger
	var chest := Chest.new(spots[_rng.randi() % spots.size()], pool[_rng.randi() % pool.size()])
	chests.append(chest)
	emit("coffre", {"pos": chest.pos, "bonus": chest.bonus})


## Empreinte de l'état, pour détecter la moindre divergence pendant un rejeu.
func checksum() -> int:
	var all := [tick, phase, phase_t, round_no, Array(scores)]
	for w in wizards:
		all.append(w.state())
	for s in spells:
		all.append([s.id, s.owner, s.pos.x, s.pos.y, s.dir.x, s.dir.y, s.speed, s.life])
	for c in chests:
		all.append([c.pos.x, c.pos.y, c.bonus])
	all.append(arena_mod)
	for f in foes:
		all.append(f.state())
	if survival:
		all.append([survival.wave, survival.pause_t, survival.queue.size(), Array(kills)])
	return hash(all)
