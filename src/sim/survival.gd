class_name Survival extends RefCounted
## Vagues de sorciers adverses. Les joueurs tombés reviennent à la vague suivante ; tous à terre = fin.
## Les adversaires sont de vrais mages, placés après les joueurs dans sim.wizards et dirigés ici par des bots.

const WAVES_PER_ARENA := 3
const BOSS_EVERY := 5
const TEAM := 1
const MOST := 6                ## adversaires présents en même temps
const BOSS_SPELLS := ["triaina", "ekrixi", "echo", "kynigos"]

var wave := 0
var queue: Array[String] = []
var pause_t := 0               ## répit entre deux vagues
var next_t := 0
var age := 0                   ## ticks depuis le début de la vague
var _brains := {}              ## numéro de mage -> Bot
var _turns := {}               ## numéro de mage -> tick où il rend son tour d'attaque
var _gone := {}                ## numéro de mage -> ticks depuis sa mort
var _spawned := 0


func step(sim: MatchSim) -> void:
	for i in range(sim.players, sim.wizards.size()):
		_gone[i] = 0 if sim.wizards[i].alive else _gone.get(i, 0) + 1
	if pause_t > 0:
		pause_t -= 1
		if pause_t == sim.t.wave_card and _moves_on():
			# On découvre l'arène avant l'annonce, pas au milieu des tirs.
			sim.change_arena()
			_brains.clear()
			_turns.clear()
			_gone.clear()
			_reward(sim)
			if sim.players == 1:   # seul, personne ne te relève
				sim.wizards[0].give(sim, "aigis")
		elif pause_t == 0:
			_start(sim)
		return
	age += 1
	if age % 60 == 0 and age >= sim.t.wave_patience and queue.is_empty():
		for i: int in _brains:   # personne ne se cache : les derniers viennent au contact
			_brains[i].p.floor = false
			_brains[i].p.press = maxf(_brains[i].p.press, 2.0)
	next_t -= 1
	var n := foes(sim).size()
	if next_t <= 0 and not queue.is_empty() and n < mini(MOST, 2 + sim.players + wave / 4):
		next_t = maxi(25, 75 - wave * 3)
		spawn(sim, queue.pop_back())
		return
	if queue.is_empty() and n == 0:
		pause_t = sim.t.wave_pause
		queue = compose(wave + 1, sim.players, sim.foe_rng)
		sim.emit("vague_finie", {"numero": wave})
		for i in sim.players:
			if not sim.wizards[i].alive:
				sim.respawn(i)
				sim.wizards[i].invuln_t = 90
				sim.emit("retour", {"joueur": i, "pos": sim.wizards[i].center()})
		if not _moves_on():
			_reward(sim)


## Première annonce, avant la vague 1.
func open(sim: MatchSim) -> void:
	pause_t = sim.t.wave_card
	queue = compose(1, sim.players, sim.foe_rng)


## L'annonce de la prochaine vague est-elle à l'écran ? Sa composition est déjà dans queue.
func announced(sim: MatchSim) -> bool:
	return pause_t > 0 and pause_t <= sim.t.wave_card


func _moves_on() -> bool:
	return wave > 0 and wave % WAVES_PER_ARENA == 0


func _reward(sim: MatchSim) -> void:
	for i in 1 + int(sim.players > 2):
		if sim.chests.size() < 3:
			sim.spawn_chest()


static func foes(sim: MatchSim) -> Array[Wizard]:
	var out: Array[Wizard] = []
	for i in range(sim.players, sim.wizards.size()):
		if sim.wizards[i].alive:
			out.append(sim.wizards[i])
	return out


func _start(sim: MatchSim) -> void:
	wave += 1
	next_t = 20
	age = 0
	sim.emit("vague", {"numero": wave, "ennemis": queue.size(), "chef": wave % BOSS_EVERY == 0})


## Composition d'une vague : un budget dépensé en profils débloqués au fil des vagues.
static func compose(n: int, players: int, rng: RandomNumberGenerator) -> Array[String]:
	var out: Array[String] = []
	var budget := int(1.5 + n * 1.0 + (players - 1) * (1.0 + n * 0.6))
	var boss_wave := n % BOSS_EVERY == 0
	if boss_wave:
		budget = budget / 3
	while budget > 0:
		var pool: Array[String] = []
		for k: String in Rivals.ALL:
			var info: Dictionary = Rivals.ALL[k]
			if info.cout > 0 and info.des <= n and info.cout <= budget:
				pool.append(k)
				if info.des == n:
					pool.append(k)   # un nouveau profil se montre dès sa première vague
		var pick := pool[rng.randi() % pool.size()]
		out.append(pick)
		budget -= Rivals.ALL[pick].cout
	if boss_wave:
		out.append("archimage")   # la file se vide par la fin : le chef arrive en premier
	return out


## Peu d'adversaires attaquent à la fois : les autres se placent. C'est ce qui garde le combat lisible.
func max_attackers(sim: MatchSim) -> int:
	return mini(1 + sim.players / 2 + (wave + 2) / 4, 5)


func may_attack(sim: MatchSim, w: Wizard) -> bool:
	if w.index < sim.players:
		return true
	var busy := 0
	for i: int in _turns:
		busy += int(i != w.index and _turns[i] > sim.tick and sim.wizards[i].alive)
	if busy >= max_attackers(sim):
		return false
	_turns[w.index] = sim.tick + w.windup + 45
	return true


## Commandes d'un adversaire pour ce tick.
func mask(sim: MatchSim, w: Wizard) -> int:
	if not _brains.has(w.index):
		return 0
	if w.kind == "archimage" and w.alive and w.lethal_cd == 1 and w.spell_mod == "":
		w.spell_mod = BOSS_SPELLS[sim.foe_rng.randi() % BOSS_SPELLS.size()]
	return (_brains[w.index] as Bot).decide(sim)


func spawn(sim: MatchSim, kind: String) -> Wizard:
	var info: Dictionary = Rivals.ALL[kind]
	var w := Wizard.new()
	w.team = TEAM
	w.kind = kind
	w.windup = info.windup
	w.assisted = info.get("assisted", true)
	w.ward = info.get("ward", false)
	w.lives = info.get("lives", 1)
	if w.lives > 1:
		w.lives += sim.players / 2 + wave / BOSS_EVERY - 1
	w.max_lives = maxi(1, w.lives)
	w.lethal_cd = 30
	w.spawn_t = sim.t.spawn_ticks
	w.invuln_t = sim.t.spawn_ticks
	# Loin des joueurs, et si possible hors de leur vue.
	var spots: Array[Vector2i] = []
	var hidden: Array[Vector2i] = []
	for cell in ArenaGen.standables(sim.arena):
		var far := true
		var seen := false
		for p in sim.players:
			var o := sim.wizards[p]
			if not o.alive:
				continue
			var d := Arena.delta(Vector2((cell.x + 0.5) * Arena.TILE, cell.y * Arena.TILE), o.center())
			far = far and d.length() > 80.0
			seen = seen or sim.arena.ray_clear(o.center(), -d)
		if far:
			spots.append(cell)
			if not seen:
				hidden.append(cell)
	if not hidden.is_empty():
		spots = hidden
	if spots.is_empty():
		spots = ArenaGen.standables(sim.arena)
	w.place(spots[sim.foe_rng.randi() % spots.size()])
	w.on_ground = true
	# Reprend la place d'un adversaire tombé, une fois son corps disparu.
	w.index = sim.wizards.size()
	for i in range(sim.players, sim.wizards.size()):
		if not sim.wizards[i].alive and _gone.get(i, 0) > 80 and not sim.spells.any(func(s: Spell) -> bool: return s.owner == i):
			w.index = i
			break
	if w.index < sim.wizards.size():
		sim.wizards[w.index] = w
	else:
		sim.wizards.append(w)
	_gone[w.index] = 0
	_spawned += 1
	w.look = sim.foe_rng.randi() % 1000
	_brains[w.index] = Bot.new(w.index, hash([sim.seed_value, _spawned]), info.bot)
	sim.emit("ennemi", {"joueur": w.index, "genre": kind, "pos": w.center()})
	return w
