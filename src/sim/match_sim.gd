class_name MatchSim extends RefCounted
## Un match complet, déterministe : même graine + mêmes commandes = même résultat.

enum Phase { INTRO, PLAY, ROUND_END, OVER }

const NAV_STEPS := 420         ## ticks de physique essayés par tick de jeu

var t: Tuning
var seed_value := 0
var points_to_win := 5
var training := false          ## tests : la manche ne se termine jamais

var tick := 0
var phase := Phase.INTRO
var phase_t := 0
var round_no := 0
var locked := false            ## résultat de manche figé : plus de dégâts
var winner := -1               ## équipe gagnante de la dernière manche, ou du match. Hors équipes, équipe = joueur
var scores := PackedInt32Array()   ## par équipe
var wizards: Array[Wizard] = []
var spells: Array[Spell] = []
var arena: Arena
var events: Array[Dictionary] = []   ## événements du dernier tick
var options := {}              ## coffres, arenes : bool. regle : "dernier" (défaut), "melee" ou "equipes".
							   ## equipes : [équipe par joueur], reanimer, tir_allie et vol_sort : bool. durables : [bonus par joueur]
							   ## visee : 0 à 3 (voir Tuning.assist_levels). sans : [modificateurs retirés]
var chests: Array[Chest] = []
var arena_mod := ""            ## modificateur de cette manche (voir Mods)
var portals: Array[Vector2] = []
var survival: Survival = null  ## présent en mode survie : pas de duel, des vagues de sorciers
var players := 0               ## les mages suivants (survie) sont dirigés par la simulation
var nav: Nav = null            ## carte des déplacements, si un bot la demande
var history: Array[Dictionary] = []   ## derniers ticks : un bot voit le jeu avec du retard
var kills := PackedInt32Array()
var foe_rng := RandomNumberGenerator.new()
var _next_spell := 1
var _spare := {}               ## joueur -> attente avant de retrouver son bonus permanent
var _rng := RandomNumberGenerator.new()


func _init(p_seed: int, count: int, points := 5, tuning: Tuning = null, p_options := {}) -> void:
	options = p_options
	players = count
	t = tuning if tuning else Tuning.new()
	seed_value = p_seed
	points_to_win = points
	scores.resize(count)
	kills.resize(count)
	foe_rng.seed = hash([p_seed, "adversaires"])
	if options.get("mode", "") == "fantome":
		return
	if options.get("mode", "") == "survie":
		survival = Survival.new()
		survival.open(self)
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


## Copie vide de la même arène, où Nav essaie ses sauts.
static func ghost(of: MatchSim) -> MatchSim:
	var s := MatchSim.new(0, 0, 1, of.t, {"mode": "fantome"})
	s.arena = of.arena.copy()
	s.arena_mod = of.arena_mod
	s.portals = of.portals
	return s


func emit(kind: String, data := {}) -> void:
	var e := {"t": tick, "e": kind}
	e.merge(data)
	events.append(e)


func add_spell(s: Spell) -> void:
	s.id = _next_spell
	_next_spell += 1
	spells.append(s)


func arena_seed(n: int) -> int:
	var pool: int = options.get("reserve", 0)
	if pool > 0:   # tests et banc d'essai : quelques arènes réutilisées
		return hash(["reserve", posmod(seed_value + n, pool)])
	return hash([seed_value, n])


## Prépare la prochaine arène pendant que celle-ci se joue. Sans effet sur le résultat.
func prepare_next(budget_us: int) -> void:
	if points_to_win > 0 and not melee():
		ArenaGen.prepare(arena_seed(round_no + 1), special_tiles(), budget_us)


func special_tiles() -> bool:
	return options.get("arenes", false)


func rule() -> String:
	return options.get("regle", "dernier")


func melee() -> bool:
	return rule() == "melee" and survival == null


func team_play() -> bool:
	return rule() == "equipes" and survival == null


## Un allié debout à côté d'un corps peut-il le relever ?
func can_revive() -> bool:
	return (players > 1 if survival else team_play()) and options.get("reanimer", true)


## Équipes encore debout.
func teams_alive() -> Array[int]:
	var out: Array[int] = []
	for i in players:
		if wizards[i].alive and not wizards[i].team in out:
			out.append(wizards[i].team)
	return out


func count_kill(by: int, victim: int) -> void:
	if survival:
		if victim >= players and by < players:
			kills[by] += 1
	elif by != victim and not allies(by, victim):
		kills[by] += 1
	if melee():
		scores[by] = maxi(0, scores[by] + (1 if by != victim else -1))


func alive_count() -> int:
	var n := 0
	for i in players:
		n += int(wizards[i].alive)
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
	nav = null
	history.clear()
	_spare.clear()
	arena = ArenaGen.generate(arena_seed(round_no), special_tiles())
	_rng.seed = hash([seed_value, round_no, "bonus"])
	var mod := ""
	if options.get("arenes", false) and (round_no > 1 or melee()) and _rng.randf() < t.arena_mod_chance:
		var pool := allowed("arene")
		if not pool.is_empty():
			mod = pool[_rng.randi() % pool.size()]
	set_arena_mod(mod)
	var teams: Array = options.get("equipes", [])
	for i in players:
		var w := Wizard.new()
		w.index = i
		w.team = 0 if survival else (int(teams[i]) if team_play() else i)
		w.on_ground = true
		wizards.append(w)
	for i in players:
		wizards[i].place(arena.spawns[_start_slot(i)])
		wizards[i].ground = Vector2i(wizards[i].x, wizards[i].y + wizards[i].height)
	emit("manche", {"numero": round_no, "arene": arena_mod})


## Départ : les places 0 et 1 sont à gauche, 2 et 3 à droite. Une équipe par côté.
func _start_slot(i: int) -> int:
	if team_play():
		var rank := 0
		for k in i:
			rank += int(wizards[k].team == wizards[i].team)
		return ((rank if wizards[i].team == 0 else 3 - rank) + 2 * (round_no - 1)) % 4
	return (i * (2 if players == 2 else 1) + round_no - 1) % 4


func step(intents: PackedInt32Array) -> void:
	events.clear()
	tick += 1
	phase_t += 1
	if survival:
		navigation()   # dès le premier tick, pour qu'un rejeu retrouve la même carte au même moment
	if nav:
		nav.build(NAV_STEPS)
		history.append(_snapshot())
		if history.size() > 45:
			history.pop_front()
	match phase:
		Phase.INTRO:
			for i in players:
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
				if alive_count() == 0 and not wizards.slice(0, players).any(func(w: Wizard) -> bool: return w.rising):
					phase = Phase.ROUND_END
					phase_t = 0
				return
			if melee():
				_melee()
			elif teams_alive().size() <= 1:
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
			if phase_t == t.settle_ticks and not melee():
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
	var left := teams_alive()
	if left.size() == 1:
		winner = left[0]
		scores[winner] += 1
	emit("fin_manche", {"gagnant": winner, "scores": Array(scores)})


## Mêlée : on revient sans cesse ; le premier au compte gagne, ou le meneur une fois le temps écoulé.
func _melee() -> void:
	for w in wizards:
		if not w.alive and w.down_t >= t.respawn_ticks:
			respawn(w.index, quiet_cell(w.team, _rng))
			wizards[w.index].invuln_t = t.revive_grace
			emit("retour", {"joueur": w.index, "pos": wizards[w.index].center()})
	var top := -1
	var tie := false
	for i in players:
		if top < 0 or scores[i] > scores[top]:
			top = i
			tie = false
		elif scores[i] == scores[top]:
			tie = true
	if not tie and (scores[top] >= points_to_win or phase_t >= t.melee_limit):
		winner = top
		locked = true
		points_to_win = scores[top]
		phase = Phase.ROUND_END
		phase_t = 0
		emit("fin_manche", {"gagnant": winner, "scores": Array(scores)})


## Un allié debout à côté d'un corps le relève. S'il s'écarte, le progrès retombe. En fin de vague, plus besoin d'aide.
func _revive() -> void:
	if locked:
		return
	for i in players:
		var body := wizards[i]
		if body.alive or not (body.rising or can_revive()):
			continue
		var helper := helper_of(body)
		var before := body.revive_t
		body.revive_t = before + 1 if body.rising or helper >= 0 else maxi(0, before - 2)
		if before == 0 and body.revive_t == 1:
			emit("levitation", {"joueur": i, "pos": body.center()})
		if body.revive_t < t.revive_ticks:
			continue
		var w := Wizard.new()
		w.index = i
		w.team = body.team
		w.put(arena, Vector2i(body.x, body.y + body.height))
		w.y = posmod(w.y - lift_room(body), Arena.H)   # il reprend vie en l'air, puis se pose
		w.ground = body.ground
		w.facing = body.facing
		w.invuln_t = t.revive_grace
		wizards[i] = w
		var back := {"joueur": i, "pos": w.center()}
		if helper >= 0:
			back.par = helper
		emit("retour", back)


## Allié en état de relever ce corps, ou -1.
func helper_of(body: Wizard) -> int:
	if not can_revive():
		return -1
	var out := -1
	for w in wizards:
		var d := Arena.delta(body.foot(), w.foot())
		if w.alive and w.index < players and w.team == body.team and w.stun_t == 0 and w.frozen_t == 0 and absf(d.x) < t.revive_reach and absf(d.y) < 14.0:
			out = w.index
	return out


## Hauteur libre au-dessus d'un corps, jusqu'à celle de la lévitation.
func lift_room(body: Wizard) -> int:
	var top := body.y + body.height - Wizard.HEIGHT
	var n := 0
	while n < int(t.revive_lift) and not arena.rect_hits(body.x, top - n - 1, Wizard.WIDTH, Wizard.HEIGHT):
		n += 1
	return n


func _world(intents: PackedInt32Array) -> void:
	_durables()
	for w in wizards:
		w.step(self, intents[w.index] if w.index < players else survival.mask(self, w))
	for s in spells:
		if not s.dead:
			s.step(self)
	_tiles()
	_clashes()
	_contacts()
	_revive()
	_chests()
	spells = spells.filter(func(s: Spell) -> bool: return not s.dead)


## Essais et banc d'essai : un bonus de sort ne s'épuise pas, un bonus de sorcier perdu revient après un délai.
func _durables() -> void:
	var given: Array = options.get("durables", [])
	for i in given.size():
		var w := wizards[i]
		if given[i] == "" or not w.alive or given[i] in w.bonuses():
			_spare[i] = 0
			continue
		_spare[i] = _spare.get(i, t.durable_delay) + 1
		if Mods.ALL[given[i]].type == "sort" or _spare[i] > t.durable_delay:
			w.give(given[i])



## Dalles fragiles : on les fissure en marchant dessus, elles cèdent, puis se reforment.
func _tiles() -> void:
	for w in wizards:
		if w.alive and w.on_ground and w.spawn_t == 0:
			for dx: int in [0, w.width - 1]:
				crack(Vector2i(posmod(w.x + dx, Arena.W) / Arena.TILE, posmod(w.y + w.height, Arena.H) / Arena.TILE), t.fragile_ticks)
	for c: Vector2i in arena.cracks.keys():
		arena.cracks[c] -= 1
		if arena.cracks[c] <= 0:
			arena.cracks.erase(c)
			arena.set_cell(c.x, c.y, false)
			arena.broken[c] = t.fragile_back
			arena.version += 1
			emit("casse", {"case": [c.x, c.y], "pos": Vector2(c) * Arena.TILE + Vector2(6, 6)})
	for c: Vector2i in arena.broken.keys():
		arena.broken[c] -= 1
		if arena.broken[c] <= 0 and _cell_free(c):
			arena.broken.erase(c)
			arena.set_cell(c.x, c.y, true)
			arena.version += 1
			emit("reforme", {"case": [c.x, c.y], "pos": Vector2(c) * Arena.TILE + Vector2(6, 6)})


func crack(c: Vector2i, ticks: int) -> void:
	if arena.kind(c.x, c.y) != Arena.FRAGILE or arena.broken.has(c):
		return
	if not arena.cracks.has(c):
		arena.cracks[c] = ticks
		emit("fissure", {"case": [c.x, c.y], "pos": Vector2(c) * Arena.TILE + Vector2(6, 6)})
	arena.cracks[c] = mini(arena.cracks[c], ticks)


func _cell_free(c: Vector2i) -> bool:
	for w in wizards:
		var d := Arena.delta(Vector2(c) * Arena.TILE + Vector2(6, 6), w.center())
		if absf(d.x) < 11.0 and absf(d.y) < 6.0 + w.height * 0.5:
			return false
	return true


func _clashes() -> void:
	for i in spells.size():
		for j in range(i + 1, spells.size()):
			var a := spells[i]
			var b := spells[j]
			if a.dead or b.dead or not a.lethal or not b.lethal or a.owner == b.owner or allies(a.owner, b.owner):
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
			if b.frozen_t > 0 and not locked and not allies(a.index, b.index) and a.overlaps(b, -1):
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
	if b.shield_age < 0 or allies(a.index, b.index):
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
	if allies(a.index, b.index):   # entre alliés, la tête sert de tremplin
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


## Deux mages qui se touchent rebondissent l'un sur l'autre.
func _bump(a: Wizard, b: Wizard) -> void:
	if not a.alive or not b.alive or a.frozen_t > 0 or b.frozen_t > 0 or a.dash_t > 0 or b.dash_t > 0 or a.invuln_t > 0 or b.invuln_t > 0:
		return
	var d := Arena.delta(a.center(), b.center())
	if absf(d.x) >= Wizard.WIDTH or absf(d.y) >= (a.height + b.height) * 0.5:
		return
	_steal(a, b, d)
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


## Entre alliés, celui qui bouscule prend le sort de coffre de l'autre. S'il en portait un, ils échangent.
func _steal(a: Wizard, b: Wizard, d: Vector2) -> void:
	if not options.get("vol_sort", false) or not allies(a.index, b.index) or a.index >= players or a.steal_cd > 0 or b.steal_cd > 0:
		return
	var way := d.normalized()
	var rush_a := Vector2(a.vx, a.vy).dot(way)
	var rush_b := -Vector2(b.vx, b.vy).dot(way)
	var thief := a if rush_a > rush_b else b
	var victim := b if thief == a else a
	if rush_a == rush_b or maxf(rush_a, rush_b) < t.steal_speed or victim.spell_mod == "":
		return
	var loot := victim.spell_mod
	victim.spell_mod = thief.spell_mod
	thief.spell_mod = loot
	a.steal_cd = t.steal_cooldown
	b.steal_cd = t.steal_cooldown
	emit("vol", {"joueur": thief.index, "a": victim.index, "bonus": loot, "pos": thief.center()})


func explode(pos: Vector2, by: int) -> void:
	emit("explosion", {"joueur": by, "pos": pos})
	for w in wizards:
		var d := Arena.delta(pos, w.center())
		if spares(by, w.index):
			continue
		if w.index == by and w.alive and d.length() <= t.ekrixi_radius + 5.0:
			# Son propre souffle propulse le lanceur : de quoi s'envoler, pas mourir.
			var lift := d.normalized() if d.length() > 1.0 else Vector2.UP
			w.vx = lift.x * t.ekrixi_jump
			w.vy = minf(lift.y * t.ekrixi_jump, -t.ekrixi_jump * 0.6)
			w.on_ground = false
			w.can_dash = true
			w.move_lock = 8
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

func allies(owner: int, index: int) -> bool:
	return owner != index and wizards[owner].team == wizards[index].team


## Les sorts d'un mage traversent ses alliés, sauf si le tir allié est permis.
func spares(owner: int, index: int) -> bool:
	return allies(owner, index) and (owner >= players or not options.get("tir_allie", false))


## Force de l'aide à la visée. Le réglage ne concerne que les joueurs : les adversaires de survie gardent la leur.
func assist(index: int) -> float:
	return t.assist_levels[int(options.get("visee", 2))] if index < players else 1.0


## Modificateurs de ce type que les règles autorisent.
func allowed(kind: String) -> Array[String]:
	var without: Array = options.get("sans", [])
	return Mods.of_type(kind).filter(func(id: String) -> bool: return id not in without)


## Centres des cibles visibles pour ce lanceur : aide à la visée et guidage.
func targets(owner: int, low := false) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for w in wizards:
		if w.alive and w.index != owner and not allies(owner, w.index) and w.is_visible() and w.spawn_t == 0:
			out.append(w.center() if low else w.target_point())
	return out


## Sort faible réussi : le mortel du lanceur est prêt aussitôt.
func reward(by: int, victim: int) -> void:
	if by == victim or allies(by, victim) or not wizards[by].alive:
		return
	var w := wizards[by]
	w.nuisance_cd = mini(w.nuisance_cd, t.nuisance_chain)
	if w.lethal_cd > 0:
		w.lethal_cd = 0
		emit("recharge", {"joueur": by, "cause": "sort_faible"})


## En survie, les joueurs (seuls contre beaucoup) rechargent plus vite.
func lethal_cooldown(index := 0) -> int:
	return int(t.lethal_cooldown * (t.survival_cooldown if survival and index < players else 1.0))


## Survie : nouvelle arène, en gardant les bonus.
func change_arena() -> void:
	var old := wizards.slice(0, players)
	_start_round()
	for w: Wizard in old:
		if w.alive:
			for b in w.bonuses():
				wizards[w.index].give(b)


# --- Pour les bots ---

func navigation() -> Nav:
	if nav == null:
		nav = Nav.new(self)
	return nav


## Ce que l'écran montrait il y a `delay` ticks.
func seen(delay: int) -> Dictionary:
	if history.is_empty():
		history.append(_snapshot())
	return history[maxi(0, history.size() - 1 - delay)]


func _snapshot() -> Dictionary:
	var ws := []
	for w in wizards:
		ws.append({"i": w.index, "pos": w.center(), "at": w.target_point(), "v": Vector2(w.vx, w.vy), "alive": w.alive and w.spawn_t == 0,
			"visible": w.is_visible(), "helpless": w.frozen_t > 0 or w.stun_t > 12, "frozen": w.frozen_t > 0, "shield": w.shield_age >= 0,
			"spent": w.shield_cd > 12, "dash": w.dash_t > 0 or w.invuln_t > 0, "ground": w.on_ground, "low": w.low, "armed": w.lethal_ready(), "casting": w.cast_t > 0})
	var ss := []
	for s in spells:
		ss.append({"id": s.id, "pos": s.pos, "dir": s.dir, "speed": s.speed, "owner": s.owner, "lethal": s.lethal, "n": s.reflects, "low": s.low})
	return {"w": ws, "s": ss}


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
	nav = null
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


## Remet un mage en jeu, à cette case ou à sa place de départ.
func respawn(i: int, cell := Vector2i(-1, -1)) -> void:
	var w := Wizard.new()
	w.index = i
	w.team = wizards[i].team
	w.place(cell if cell.x >= 0 else arena.spawns[(i * 2 if players == 2 else i) % 4])
	w.ground = Vector2i(w.x, w.y + w.height)
	wizards[i] = w


## Case loin des rivaux de cette équipe, et si possible hors de leur vue.
func quiet_cell(team: int, rng: RandomNumberGenerator) -> Vector2i:
	var far: Array[Vector2i] = []
	var hidden: Array[Vector2i] = []
	for cell in ArenaGen.standables(arena):
		var close := false
		var watched := false
		for o in wizards:
			if not o.alive or o.team == team:
				continue
			var d := Arena.delta(Vector2((cell.x + 0.5) * Arena.TILE, cell.y * Arena.TILE), o.center())
			close = close or d.length() <= 80.0
			watched = watched or arena.ray_clear(o.center(), -d)
		if not close:
			far.append(cell)
			if not watched:
				hidden.append(cell)
	var spots := hidden if not hidden.is_empty() else far
	if spots.is_empty():
		spots = ArenaGen.standables(arena)
	return spots[rng.randi() % spots.size()]


# --- Coffres ---

func _chests() -> void:
	if survival == null and options.get("coffres", false) and phase == Phase.PLAY and phase_t >= t.chest_first \
			and (phase_t - t.chest_first) % t.chest_every == 0 and chests.size() < t.chest_max:
		spawn_chest()
	for c: Chest in chests.duplicate():
		for w in wizards:
			if w.alive and w.index < players and c.touches(w):
				chests.erase(c)
				w.give(c.bonus)
				emit("coffre_ouvert", {"joueur": w.index, "bonus": c.bonus, "pos": c.pos})
				break


func spawn_chest() -> void:
	var spots: Array[Vector2i] = []
	for cell in ArenaGen.standables(arena):
		var p := Vector2((cell.x + 0.5) * Arena.TILE, (cell.y + 0.5) * Arena.TILE)
		var ok := cell.y > 1 and cell.y < Arena.ROWS - 1 and arena.kind(cell.x, cell.y + 1) != Arena.FRAGILE
		for w in wizards:
			ok = ok and (not w.alive or Arena.delta(p, w.center()).length() > 60.0)
		for c in chests:
			ok = ok and Arena.delta(p, c.pos).length() > 60.0
		if ok:
			spots.append(cell)
	if spots.is_empty():
		return
	var pool := allowed("sort") + allowed("joueur")
	if pool.is_empty():
		return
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
	all.append([arena.cracks, arena.broken, Array(kills)])
	if survival:
		all.append([survival.wave, survival.pause_t, survival.queue.size(), Array(kills)])
	return hash(all)
