class_name Bot extends RefCounted
## Un joueur artificiel. Il ne produit que des commandes, comme une vraie manette, et ne triche pas :
##   percevoir : il lit l'écran avec du retard (seen) et complète de tête ;
##   décider   : il note chaque intention quelques fois par seconde et garde la meilleure ;
##   se déplacer : il suit la carte des sauts (Nav) ;
##   exécuter  : sa visée et son timing ont une marge d'erreur.
## Tous les bots partagent ce code. Seuls les réglages ci-dessous changent.

const BASE := {
	"delay": 16,        ## retard de perception, en ticks
	"think": 20,        ## ticks entre deux décisions
	"noise": 0.35,      ## hésitation sur la note de chaque intention
	"lead": 0.7,        ## part du retard compensée en anticipant
	"aim": 0.85,        ## chance de choisir la bonne direction de tir
	"line": 20,         ## ticks de ligne dégagée avant d'oser tirer
	"fire": 0.1,        ## envie de tirer, à chaque occasion (15 fois par seconde)
	"level": false,     ## ne tire qu'à l'horizontale
	"harass": 0.5,      ## envie d'utiliser le sort faible
	"chain": 0.5,       ## chance d'enchaîner sur une cible figée ou sonnée
	"parry": 0.3, "dodge": 0.2, "duck": 0.1, "hop": 0.1,   ## réactions à un sort
	"timing": 3.0,      ## erreur de timing, en ticks
	"nerve": 0.012,      ## chance de se couvrir d'avance devant une baguette chargée
	"hurry": 0.1,       ## envie de dasher en chemin
	"press": 1.0, "range": 0.6, "flee": 0.5, "chest": 0.8, "stomp": 0.3, "patrol": 0.2, "finish": 0.8,
	"distance": 90.0,   ## distance préférée
	"heal": 1.2,        ## envie de relever un allié tombé
	"floor": false,     ## reste sur sa plateforme
}
const LEVELS := {
	"facile": {"delay": 27, "think": 34, "noise": 0.7, "lead": 0.3, "aim": 0.62, "line": 34, "fire": 0.055, "harass": 0.2, "chain": 0.25,
		"parry": 0.12, "dodge": 0.1, "duck": 0.06, "hop": 0.1, "timing": 5.0, "nerve": 0.003, "hurry": 0.03, "patrol": 0.6, "stomp": 0.15, "heal": 0.8},
	"moyen": {},
	"difficile": {"delay": 12, "think": 11, "noise": 0.15, "lead": 1.0, "aim": 0.97, "line": 10, "fire": 0.22, "harass": 0.85, "chain": 0.95,
		"parry": 0.52, "dodge": 0.3, "duck": 0.08, "hop": 0.05, "timing": 1.4, "nerve": 0.028, "hurry": 0.25, "flee": 0.9, "finish": 1.3, "patrol": 0.05, "heal": 2.2},
}
## En versus, le tempérament est tiré au sort : deux bots de même niveau ne jouent pas pareil.
const MOODS := {
	"agressif": {"press": 1.5, "distance": 60.0, "flee": 0.5, "stomp": 2.0},
	"prudent": {"press": 0.6, "range": 1.8, "distance": 130.0, "flee": 1.6},
	"opportuniste": {"chest": 1.7, "finish": 1.6, "press": 0.8},
}

const SHIMMER := 55.0

var index := 0
var p := {}
var mood := ""
var rng := RandomNumberGenerator.new()

# Intention en cours.
var goal := ""
var _target := -1
var _cell := -1
var _body := -1
var _think_t := 0

# Geste en cours : [départ, n° du lien, arrivée, geste, côté].
var _move := []
var _k := 0
var _left := false
var _pounce := 0
var _drift := 0
var _idle := 0
var _idle_at := Vector2.ZERO

var _me: Wizard
var _threats := {}             ## sorts déjà jugés : une seule décision par sort
var _sight := {}               ## cible -> depuis combien de temps la ligne est dégagée
var _duck := 0
var _hop := 0
var _last := 0
var _coop := false


func _init(p_index: int, seed_value: int, level: Variant = "moyen") -> void:
	index = p_index
	rng.seed = hash([seed_value, p_index, "bot"])
	p = BASE.duplicate()
	if level is Dictionary:
		p.merge(level, true)
		return
	p.merge(LEVELS[level], true)
	mood = MOODS.keys()[rng.randi() % MOODS.size()]
	for k: String in MOODS[mood]:
		p[k] = MOODS[mood][k] if k == "distance" else p[k] * MOODS[mood][k]


func decide(sim: MatchSim) -> int:
	var me := sim.wizards[index]
	if me != _me:
		_reset(me)
	_coop = sim.survival != null and index < sim.players
	var nav := sim.navigation()
	if not me.alive or me.spawn_t > 0 or sim.phase == MatchSim.Phase.INTRO:
		_last = 0
		return 0
	if me.frozen_t > 0 or me.stun_t > 0:
		_move = []
		_last = 0
		return 0
	var now := sim.seen(p.delay)
	_think_t -= 1
	if _think_t <= 0:
		_think_t = p.think + rng.randi_range(0, 6)
		_think(sim, me, nav, now)

	var out := _defend(sim, me, now)
	if out & (Intent.PROTECT | Intent.DASH) == 0 and me.shield_age < 0:
		var shot := _attack(sim, me, now)
		if shot:
			out = shot | (out | _last) & Intent.JUMP
	if out == 0 and me.has("seismos"):
		out = _slam(sim, me, now)
	if out == 0:
		out = _travel(sim, me, nav, now)
	# Un bouton doit être relâché avant d'être pressé à nouveau.
	var again := out & _last & (Intent.DASH | Intent.SPELL | Intent.PROTECT)
	out &= ~again
	_last = out
	return out


## Les adversaires de survie apprennent des ratés. Les bots de l'équipe non : un rejeu, qui ne les
## fait pas tourner, doit retrouver exactement la même carte.
func _blame(nav: Nav, from: int, link: int) -> void:
	if not _coop:
		nav.blame(from, link)


func _reset(me: Wizard) -> void:
	_me = me
	_move = []
	_pounce = 0
	_think_t = 0
	_cell = -1
	_target = -1
	_threats.clear()
	_sight.clear()
	_duck = 0
	_hop = 0
	_last = 0


# --- Percevoir ---

## Un rival invisible reste perceptible de tout près : l'air frémit.
func _hostile(sim: MatchSim, o: Dictionary) -> bool:
	return o.i != index and o.alive and o.i < sim.wizards.size() and sim.wizards[o.i].team != sim.wizards[index].team \
			and (o.visible or Arena.delta(o.pos, sim.wizards[index].center()).length() < SHIMMER)


## Où la cible doit être maintenant, vu où elle était.
func _guess(sim: MatchSim, o: Dictionary) -> Vector2:
	if o.helpless:
		return o.at
	var ahead: Vector2 = Vector2(o.v.x, 0.0 if o.ground else o.v.y * 0.6) * float(p.delay) * float(p.lead)
	return o.at + (ahead if sim.arena.ray_clear(o.at, ahead) else Vector2.ZERO)


func _find(now: Dictionary, i: int) -> Dictionary:
	return now.w[i] if i >= 0 and i < now.w.size() else {}


# --- Décider ---

func _think(sim: MatchSim, me: Wizard, nav: Nav, now: Dictionary) -> void:
	# Cible : la plus proche, avec un peu de fidélité, et de préférence sans défense.
	var best := -INF
	var before := _target
	_target = -1
	for o: Dictionary in now.w:
		if not _hostile(sim, o):
			continue
		var s: float = -Arena.delta(me.center(), o.at).length() + (40.0 if o.i == before else 0.0) + (80.0 * p.finish if o.helpless else 0.0)
		if s > best:
			best = s
			_target = o.i
	var o := _find(now, _target)
	var here := nav.node_of(me)
	_body = _fallen(sim, me)
	var notes := {"patrouille": 0.4 * p.patrol + 0.15}
	var chest := _best_chest(sim, me)
	if chest >= 0:
		notes.coffre = p.chest * (1.0 - Arena.delta(me.foot(), nav.foot_of(chest)).length() / 320.0)
	if _body >= 0:
		var gap := Arena.delta(me.foot(), sim.wizards[_body].foot()).length()
		var danger: bool = not o.is_empty() and Arena.delta(me.center(), o.at).length() < 70.0
		notes.soin = p.heal * (1.0 - gap / 500.0) * (0.55 if danger else 1.0) + (0.4 if gap < 30.0 else 0.0)
	if not o.is_empty():
		var at := _guess(sim, o)
		var d := Arena.delta(me.chest(), at)
		var clear := d.length() < 230.0 and sim.arena.ray_clear(me.chest(), d)
		var armed := me.lethal_ready()
		notes.presse = p.press * (0.45 + (0.3 if armed else 0.0) + (0.25 if d.length() > p.distance else -0.15))
		notes.place = p.range * (0.55 + (0.25 if not clear else 0.0) + (0.2 if d.length() < p.distance * 0.7 else 0.0))
		notes.fuite = p.flee * ((0.9 if o.armed and clear else 0.3) if not armed else 0.1)
		notes.saute = p.stomp * (0.9 if d.length() < 110.0 and not o.shield else 0.3)
		if o.helpless:
			notes.acheve = p.finish * (1.3 if d.length() < 100.0 else 0.4)
	var pick := ""
	var top := -INF
	for k: String in notes:
		var n: float = notes[k] + rng.randf() * p.noise + (0.15 if k == goal else 0.0)
		if n > top:
			top = n
			pick = k
	var changed := pick != goal
	goal = pick
	match goal:
		"coffre": _cell = chest
		"soin": _cell = nav.node_below(sim.wizards[_body].center())
		"presse", "acheve", "saute": _cell = nav.node_below(o.pos)
		"place":
			if changed or _cell < 0 or rng.randf() < 0.25:
				_cell = _spot(sim, me, nav, _guess(sim, o), true)
		"fuite":
			if changed or _cell < 0 or rng.randf() < 0.25:
				_cell = _spot(sim, me, nav, _guess(sim, o), false)
		"patrouille":
			if changed or _cell < 0 or _cell == here:
				_cell = _stroll(nav, here)
	if p.floor and here >= 0 and _cell >= 0 and not nav._same_floor(here, _cell):
		_cell = _stroll(nav, here)
	elif p.floor and here >= 0 and _cell >= 0 and nav.nodes[_cell].y != nav.nodes[here].y:
		_cell = _stroll(nav, here)


## L'allié tombé le plus proche, ou -1.
func _fallen(sim: MatchSim, me: Wizard) -> int:
	if index >= sim.players or not sim.can_revive():
		return -1
	var out := -1
	var best := INF
	for i in sim.players:
		var w := sim.wizards[i]
		var l := Arena.delta(me.foot(), w.foot()).length()
		if not w.alive and w.team == me.team and l < best:
			best = l
			out = i
	return out


func _best_chest(sim: MatchSim, me: Wizard) -> int:
	if index >= sim.players:
		return -1
	var best := INF
	var out := -1
	for c in sim.chests:
		var l := Arena.delta(me.foot(), c.pos).length()
		var n := sim.nav.node_near(c.pos)
		if l < best and n >= 0:
			best = l
			out = n
	return out


## Parmi quelques cases au hasard, la meilleure pour tirer (ou pour se cacher).
func _spot(sim: MatchSim, me: Wizard, nav: Nav, foe: Vector2, to_shoot: bool) -> int:
	var best := -INF
	var out := -1
	for i in 9:
		var n := rng.randi() % nav.nodes.size()
		var at := nav.foot_of(n) - Vector2(0, 10)
		var d := Arena.delta(at, foe)
		var clear := d.length() < 230.0 and sim.arena.ray_clear(at, d)
		var s := -Arena.delta(me.foot(), nav.foot_of(n)).length() / 160.0
		if to_shoot:
			s += (1.0 if clear else 0.0) - absf(d.length() - p.distance) / 70.0
		else:
			s += (0.0 if clear else 1.2) + minf(d.length(), 160.0) / 160.0
		if s > best:
			best = s
			out = n
	return out


func _stroll(nav: Nav, here: int) -> int:
	if here < 0:
		return -1
	var side := 1 if rng.randf() < 0.5 else -1
	var n := here
	for i in rng.randi_range(2, 7):
		var next := nav.id_at(nav.nodes[n] + Vector2i(side, 0))
		if next < 0:
			break
		n = next
	return n


# --- Se défendre ---

func _defend(sim: MatchSim, me: Wizard, now: Dictionary) -> int:
	if me.shield_age >= 0 or me.dash_t > 0:
		return 0
	if _duck > 0:
		_duck -= 1
		return Intent.DOWN
	if _hop > 0:
		_hop -= 1
		return Intent.JUMP | _last & (Intent.LEFT | Intent.RIGHT)
	var alive := {}
	for s: Dictionary in now.s:
		var key := [s.id, s.n]
		alive[key] = true
		if s.owner == index or sim.spares(s.owner, index):
			continue
		var travel: Vector2 = s.dir * s.speed * float(p.delay)
		var at: Vector2 = s.pos + travel
		var to := Arena.delta(at, me.center())
		var eta: float = (to.length() - 15.0) / s.speed
		if eta > 40.0 or absf(s.dir.angle_to(to)) > (0.4 if to.length() > 40.0 else 0.9) or not sim.arena.ray_clear(s.pos, travel) \
				or not sim.arena.ray_clear(at, to):
			continue
		if not _threats.has(key):
			_threats[key] = _reaction(me, s)
		var r: Array = _threats[key]
		var error: float = r[1]
		match r[0]:
			"pare":
				if eta <= 2.0 + error and me.shield_cd == 0:
					r[0] = ""
					return Intent.PROTECT
			"dash":
				if eta <= 3.0 + error and me.dash_cd == 0 and me.can_dash:
					r[0] = ""
					# À travers le sort : c'est lui qu'on dépasse, pas l'inverse.
					return Intent.DASH | (Intent.RIGHT if to.x < 0.0 else Intent.LEFT)
			"baisse":
				if eta <= 7.0 + error and me.on_ground:
					r[0] = ""
					_duck = 16
					return Intent.DOWN
			"saute":
				if eta <= 9.0 + error and (me.on_ground or me.has("hermes") and _last & Intent.JUMP == 0):
					r[0] = ""
					_hop = 14
					return Intent.JUMP
	for key: Array in _threats.keys():
		if not alive.has(key):
			_threats.erase(key)
	return _guard(sim, me, now)


func _reaction(me: Wizard, s: Dictionary) -> Array:
	var error := rng.randfn(0.0, p.timing)
	var roll := rng.randf()
	var parry: float = 0.0 if me.has("aigis") else p.parry   # sous Aigis, seul un dash évite le tir
	for r: Array in [["pare", parry], ["dash", p.dodge + p.parry - parry], ["baisse", p.duck], ["saute", p.hop]]:
		roll -= r[1]
		if roll < 0.0:
			if r[0] == "baisse" and (not me.on_ground or absf(s.dir.y) > 0.25 or s.low):
				return ["dash", error]
			return [r[0], error]
	return ["", 0.0]


## Menaces proches : un plongeon au-dessus de la tête, une baguette chargée à bout portant.
func _guard(sim: MatchSim, me: Wizard, now: Dictionary) -> int:
	if me.shield_cd > 0:
		return 0
	var bare := me.has("aigis")   # sans protection : il ne lui reste que le dash
	for o: Dictionary in now.w:
		if not _hostile(sim, o) or o.helpless:
			continue
		var d := Arena.delta(me.center(), _guess(sim, o))
		if o.v.y > 1.0 and d.y < -12.0 and d.y > -44.0 and absf(d.x) < 14.0 and not bare and rng.randf() < p.parry * 0.3:
			return Intent.PROTECT
		if p.nerve > 0.0 and o.armed and d.length() < 130.0 and rng.randf() < p.nerve and sim.arena.ray_clear(me.center(), d):
			# Sentir venir le tir : se couvrir, ou bouger au dernier moment.
			if not bare and rng.randf() < 0.5:
				return Intent.PROTECT
			if me.can_dash and me.dash_cd == 0:
				return Intent.DASH | (Intent.RIGHT if rng.randf() < 0.5 else Intent.LEFT) | (Intent.UP if rng.randf() < 0.4 else 0)
	return 0


# --- Attaquer ---

func _attack(sim: MatchSim, me: Wizard, now: Dictionary) -> int:
	if me.nuisance_cd > 0 or me.cast_t > 0 or (sim.tick + index) % 4 != 0:
		return 0
	var lethal := me.lethal_ready()
	var mod := me.spell_mod() if lethal else ""
	var reach := 110.0 if sim.arena_mod == "nyx" else 225.0
	var best := INF
	var aim := Vector2.ZERO
	var eager := false
	for o: Dictionary in now.w:
		if not _hostile(sim, o):
			_sight.erase(o.i)
			continue
		var d := Arena.delta(me.chest(), _guess(sim, o))
		var l := d.length()
		var clear: bool = l < reach and l > 4.0 and (not p.level or absf(d.y) < 13.0) \
				and (sim.arena.ray_clear(me.chest(), d) or mod == "logchi" and _one_wall(sim.arena, me.chest(), d))
		_sight[o.i] = _sight.get(o.i, 0) + 4 if clear else 0
		if not clear or o.dash or (o.shield and rng.randf() < p.aim):
			continue
		# Une cible sans défense ou qui vient de rater sa protection se tire tout de suite.
		var open: bool = o.helpless or o.spent
		if not open and _sight[o.i] < p.line:
			continue
		if l - (90.0 if open else 0.0) < best:
			best = l - (90.0 if open else 0.0)
			aim = d
			eager = open
	if aim == Vector2.ZERO and mod == "echo" and not p.level and rng.randf() < p.fire:
		aim = _bank_shot(sim, me, now)
	if aim == Vector2.ZERO or not _line_free(sim, me, aim):
		return 0
	var want: float = maxf(p.fire, p.chain) if eager else p.fire
	if not lethal:
		want *= p.harass
	if rng.randf() > want or (sim.survival and not sim.survival.may_attack(sim, me)):
		return 0
	var o := roundi(aim.angle() / (PI / 4.0))
	if rng.randf() > p.aim:
		o += 1 if rng.randf() < 0.5 else -1
	if p.level:
		o = 0 if aim.x > 0.0 else 4
	return Intent.SPELL | Intent.from_dir(Vector2i(Vector2.from_angle(o * PI / 4.0).round()))


## Avec le tir allié, on ne tire pas à travers un coéquipier.
func _line_free(sim: MatchSim, me: Wizard, aim: Vector2) -> bool:
	for w in sim.wizards:
		if w.alive and sim.allies(index, w.index) and not sim.spares(index, w.index):
			var d := Arena.delta(me.chest(), w.center())
			var along := d.dot(aim.normalized())
			if along > 0.0 and along < aim.length() + 40.0 and absf(d.cross(aim.normalized())) < 14.0:
				return false
	return true


## Logchi : un seul mur entre le lanceur et sa cible ?
func _one_wall(a: Arena, from: Vector2, d: Vector2) -> bool:
	var walls := 0
	var inside := false
	var n := ceili(d.length() / 4.0)
	for i in range(1, n):
		var solid := a.solid_at(from + d * (float(i) / n))
		walls += int(solid and not inside)
		inside = solid
	return walls <= 1


## Echo : une des 8 directions touche-t-elle un rival caché après rebond ?
func _bank_shot(sim: MatchSim, me: Wizard, now: Dictionary) -> Vector2:
	var foes: Array = now.w.filter(func(o: Dictionary) -> bool: return _hostile(sim, o) and not o.dash)
	for o in 8:
		var dir := Vector2.from_angle(o * PI / 4.0)
		var at := me.chest()
		var left: int = sim.t.echo_bounces
		for k in 80:
			var next := Arena.wrap(at + dir * 4.0)
			if sim.arena.solid_at(next):
				left -= 1
				if left < 0:
					break
				var hx := sim.arena.solid_at(at + Vector2(dir.x * 5.0, 0))
				var hy := sim.arena.solid_at(at + Vector2(0, dir.y * 5.0))
				if hx or not hy:
					dir.x = -dir.x
				if hy or not hx:
					dir.y = -dir.y
				continue
			at = next
			if left < sim.t.echo_bounces and foes.any(func(f: Dictionary) -> bool: return Arena.delta(at, f.at).length() < 14.0):
				return Vector2.from_angle(o * PI / 4.0)
	return Vector2.ZERO


## Seismos : un dash vers un mur, le sol ou le plafond, si l'onde doit atteindre un rival.
func _slam(sim: MatchSim, me: Wizard, now: Dictionary) -> int:
	if me.dash_cd > 0 or not me.can_dash or (sim.tick + index) % 4 != 2 or rng.randf() > p.harass:
		return 0
	var ways := {Intent.LEFT: [Vector2.LEFT, 40], Intent.RIGHT: [Vector2.RIGHT, 40], Intent.UP: [Vector2.UP, 40]}
	if not me.on_ground:
		ways[Intent.DOWN] = [Vector2.DOWN, 80]
	for way: int in ways:
		var at := me.center()
		for step in range(4, int(ways[way][1]), 4):
			at = Arena.wrap(me.center() + ways[way][0] * step)
			if sim.arena.solid_at(at):
				break
		if not sim.arena.solid_at(at):
			continue
		for o: Dictionary in now.w:
			if _hostile(sim, o) and not o.helpless and not o.dash and Arena.delta(at, _guess(sim, o)).length() < sim.t.seismos_wave * 0.85:
				return way | Intent.DASH
	return 0


# --- Se déplacer ---

func _travel(sim: MatchSim, me: Wizard, nav: Nav, now: Dictionary) -> int:
	if _pounce > 0:
		return _pouncing(sim, me, now)
	if me.has("hermes") and _cell >= 0:
		var wing := _fly(sim, me, nav)
		if wing >= 0:
			_move = []
			return wing
	if not _move.is_empty():
		return _continue(me, nav)
	var here := nav.node_of(me)
	if not me.on_ground:
		return _fall(me, nav)
	if here < 0:
		return Intent.RIGHT if me.facing > 0 else Intent.LEFT
	_unstick(me, nav, here)
	if goal == "soin" and _body >= 0 and not sim.wizards[_body].alive:
		var gap := Arena.delta(me.foot(), sim.wizards[_body].foot())
		if absf(gap.x) < sim.t.revive_reach - 6.0 and absf(gap.y) < 12.0:
			return 0   # il reste à côté, le temps qu'il se relève
	if goal == "saute" and _start_pounce(sim, me, now):
		return Intent.JUMP
	if _cell < 0 or _cell == here:
		return _fidget(me, nav, now, here)
	var next: int = nav.field(_cell).n[here]
	if next < 0:
		_cell = _stroll(nav, here)
		return 0
	var l: Array = nav.links[here][next]
	var side := Intent.RIGHT if l[3] > 0 else Intent.LEFT
	if l[2] == Nav.WALK:
		if me.dash_cd == 0 and me.can_dash and rng.randf() < p.hurry * 0.12 and _runway(nav, here, l[3]) >= 5:
			return side | Intent.DASH | (Intent.DOWN if rng.randf() < 0.6 else 0)
		return side
	var off := nav.center_x(here) - me.foot().x
	if absf(off) > 3.0:
		return Intent.RIGHT if off > 0.0 else Intent.LEFT
	if _last & (Intent.JUMP | Intent.DASH):
		return 0
	_move = [here, next, l[0], l[2], l[3]]
	_k = 0
	_left = false
	return Nav.control(l[2], l[3], me, 0)


## Hermes : tout droit vers un but en vue et plus haut, un coup d'ailes à la fois. Ailleurs, planer ferait de lui
## une cible facile. -1 : suivre la carte des sauts.
func _fly(sim: MatchSim, me: Wizard, nav: Nav) -> int:
	var d := Arena.delta(me.foot(), nav.foot_of(_cell))
	if d.y > -20.0 or not sim.arena.ray_clear(me.center(), d + Vector2(0, -4)):
		return -1
	var out := 0
	if absf(d.x) > 4.0:
		out = Intent.RIGHT if d.x > 0.0 else Intent.LEFT
	if me.vy > -0.5 and _last & Intent.JUMP == 0:
		out |= Intent.JUMP
	return out


func _continue(me: Wizard, nav: Nav) -> int:
	_k += 1
	_left = _left or not me.on_ground
	var landed := _left and me.on_ground
	if landed or _k > Nav.LONGEST or (not _left and _k > 14):
		if not landed or nav.node_of(me) != _move[2]:
			# Raté. S'il est quand même arrivé au bon étage, ce n'est pas la faute du geste.
			var n := nav.node_of(me)
			if n < 0 or nav.nodes[n].y != nav.nodes[_move[2]].y:
				_blame(nav, _move[0], _move[1])
		_move = []
		return 0
	return Nav.control(_move[3], _move[4], me, _k)


## En l'air sans plan (après un choc, un dash) : viser la case du but, sinon le sol le plus proche.
func _fall(me: Wizard, nav: Nav) -> int:
	if me.ledge != 0:
		return (Intent.RIGHT if me.ledge > 0 else Intent.LEFT) | (0 if _last & Intent.JUMP else Intent.JUMP)
	if _cell < 0:
		return 0
	var d := Arena.delta(me.foot(), nav.foot_of(_cell))
	return 0 if absf(d.x) < 4.0 else (Intent.RIGHT if d.x > 0.0 else Intent.LEFT)


func _runway(nav: Nav, here: int, side: int) -> int:
	var n := 0
	var at := here
	while n < 8:
		at = nav.id_at(nav.nodes[at] + Vector2i(side, 0))
		if at < 0:
			break
		n += 1
	return n


## Arrivé : il ne reste pas planté. Petits pas, et de temps en temps un saut.
func _fidget(me: Wizard, nav: Nav, now: Dictionary, here: int) -> int:
	_drift -= 1
	if _drift < -20:
		_drift = rng.randi_range(8, 40)
	if _drift < 0 or p.floor:
		return 0
	var o := _find(now, _target)
	var side := 1 if (index + _drift / 9) % 2 == 0 else -1
	if not o.is_empty() and Arena.delta(me.center(), o.at).length() > p.distance:
		side = 1 if Arena.delta(me.center(), o.at).x > 0.0 else -1
	if _runway(nav, here, side) < 1:
		return Intent.JUMP if rng.randf() < 0.04 or _last & Intent.JUMP and rng.randf() < 0.9 else 0
	return Intent.RIGHT if side > 0 else Intent.LEFT


func _unstick(me: Wizard, nav: Nav, here: int) -> void:
	if Arena.delta(_idle_at, me.center()).length() > 14.0 or _cell == here:
		_idle_at = me.center()
		_idle = 0
		return
	_idle += 1
	if _idle > 80:
		_idle = 0
		if _cell >= 0 and nav.field(_cell).n[here] >= 0:
			_blame(nav, here, nav.field(_cell).n[here])
		_cell = _stroll(nav, here)


## Bond sur une cible proche : un saut au-dessus d'elle, puis un plongeon.
func _start_pounce(sim: MatchSim, me: Wizard, now: Dictionary) -> bool:
	var o := _find(now, _target)
	if o.is_empty() or _last & Intent.JUMP:
		return false
	var d := Arena.delta(me.center(), _guess(sim, o))
	if absf(d.x) > 62.0 or d.y < -26.0 or d.y > 60.0 or not sim.arena.ray_clear(me.center(), d) or not sim.arena.ray_clear(me.center(), Vector2(d.x * 0.6, -34)):
		return false
	_pounce = 70
	return true


func _pouncing(sim: MatchSim, me: Wizard, now: Dictionary) -> int:
	_pounce -= 1
	var o := _find(now, _target)
	if o.is_empty() or not o.alive or (me.on_ground and _pounce < 62):
		_pounce = 0
		return 0
	var d := Arena.delta(me.center(), _guess(sim, o))
	if me.dash_t == 0 and me.can_dash and me.dash_cd == 0 and me.vy > -1.5 and absf(d.x) < (sim.t.seismos_wave * 0.6 if me.has("seismos") else 8.0) and d.y > 20.0 and d.y < 110.0:
		_pounce = 0
		return Intent.DOWN | Intent.DASH
	var out := Intent.JUMP if me.vy < 0.0 or _pounce > 62 else 0
	if absf(d.x) > 3.0:
		out |= Intent.RIGHT if d.x > 0.0 else Intent.LEFT
	return out
