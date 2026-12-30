class_name Survival extends RefCounted
## Vagues de créatures. Les mages tombés reviennent à la vague suivante ; tous à terre = fin.

const WAVES_PER_ARENA := 3
const BOSS_EVERY := 5

var wave := 0
var queue: Array[String] = []
var pause_t := 0               ## répit entre deux vagues
var next_t := 0
var _next_id := 1


func step(sim: MatchSim) -> void:
	if pause_t > 0:
		pause_t -= 1
		if pause_t == 0:
			if wave > 0 and wave % WAVES_PER_ARENA == 0:
				sim.change_arena()
			_start(sim)
		return
	next_t -= 1
	var alive_max := 5 + sim.wizards.size() * 2
	if next_t <= 0 and not queue.is_empty() and sim.foes.size() < alive_max:
		next_t = maxi(18, 52 - wave * 2)
		spawn(sim, queue.pop_back())
	if queue.is_empty() and sim.foes.is_empty():
		pause_t = sim.t.wave_pause
		sim.emit("vague_finie", {"numero": wave})
		for w in sim.wizards:
			if not w.alive:
				sim.respawn(w.index)
				sim.wizards[w.index].invuln_t = 90
				sim.emit("retour", {"joueur": w.index, "pos": sim.wizards[w.index].center()})
		for i in 1 + int(sim.wizards.size() > 2):
			if sim.chests.size() < 3:
				sim.spawn_chest()


func _start(sim: MatchSim) -> void:
	wave += 1
	queue = compose(wave, sim.wizards.size(), sim.foe_rng)
	next_t = 20
	sim.emit("vague", {"numero": wave, "ennemis": queue.size(), "chef": wave % BOSS_EVERY == 0})


## Composition d'une vague : un budget dépensé en créatures débloquées au fil des vagues.
static func compose(n: int, players: int, rng: RandomNumberGenerator) -> Array[String]:
	var out: Array[String] = []
	var budget := int(2 + n * 1.7 + (players - 1) * (1.0 + n * 0.8))
	var boss_wave := n % BOSS_EVERY == 0
	if boss_wave:
		budget = budget / 2
	while budget > 0:
		var pool: Array[String] = []
		for k: String in Foe.KINDS:
			var info: Dictionary = Foe.KINDS[k]
			if info.cout > 0 and info.des <= n and info.cout <= budget:
				pool.append(k)
		var pick := pool[rng.randi() % pool.size()]
		out.append(pick)
		budget -= Foe.KINDS[pick].cout
	if boss_wave:
		out.append("kerveros")   # la file se vide par la fin : le chef arrive en premier
	return out


func pace() -> float:
	return minf(1.0 + wave * 0.03, 1.6)


func spawn(sim: MatchSim, kind: String) -> Foe:
	var f := Foe.new(kind, pace())
	f.id = _next_id
	_next_id += 1
	if f.boss():
		f.hp += 2 * (sim.wizards.size() - 1) + wave / BOSS_EVERY - 1
		f.max_hp = f.hp
	# Loin des joueurs, avec la place de tenir.
	var spots: Array[Vector2i] = []
	for cell in (_air_cells(sim.arena) if f.flies() else ArenaGen.standables(sim.arena)):
		f.place(cell)
		if sim.arena.rect_hits(f.x, f.y, f.width, f.height):
			continue
		var far := true
		for w in sim.wizards:
			far = far and (not w.alive or Arena.delta(f.center(), w.center()).length() > 75.0)
		if far:
			spots.append(cell)
	if spots.is_empty():
		f.kind = "fantasma"   # aucune place : il passera à travers les murs
		f = Foe.new("fantasma", pace())
		f.id = _next_id - 1
		f.place(Vector2i(sim.foe_rng.randi() % Arena.COLS, 1))
	else:
		f.place(spots[sim.foe_rng.randi() % spots.size()])
	sim.foes.append(f)
	sim.emit("ennemi", {"ennemi": f.id, "genre": f.kind, "pos": f.center()})
	return f


static func _air_cells(a: Arena) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in range(2, Arena.ROWS - 2):
		for x in range(1, Arena.COLS - 1):
			if not a.solid(x, y) and not a.solid(x, y - 1) and not a.solid(x, y + 1):
				out.append(Vector2i(x, y))
	return out
