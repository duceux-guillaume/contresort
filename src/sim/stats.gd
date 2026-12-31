class_name Stats extends RefCounted
## Compte ce que fait chaque joueur, en lisant les événements de la simulation sans jamais la modifier.
## Deux comptes : la partie entière, et la vague en cours.

## Lignes montrées aux joueurs. Les deux dernières n'ont de sens qu'avec des alliés.
const SHOWN := [["tues", "Tués"], ["morts", "Morts"], ["allies_tues", "Alliés tués"], ["releves", "Relevés"]]
const RUSH := 180               ## ticks entre deux éliminations pour qu'elles s'enchaînent

const COMBO := 120              ## ticks après son sort faible pour qu'une mort compte comme un enchaînement

var players: Array[Dictionary] = []
var wave: Array[Dictionary] = []
var _killer := {}               # joueur -> dernier à l'avoir tué, tant qu'il n'est pas vengé
var _weak := {}                 # victime -> [auteur du dernier sort faible reçu, tick]
var _shots := {}                # sort en vol -> joueur qui l'a tiré ; un sort renvoyé n'est plus à personne


func _init(count: int) -> void:
	for i in count:
		players.append({})
		wave.append({})


func of(i: int, key: String) -> float:
	return players[i].get(key, 0)


## Lignes utiles dans cette partie.
static func rows(allies: bool) -> Array:
	return SHOWN if allies else SHOWN.slice(0, 2)


func _add(i: int, key: String, n := 1) -> void:
	if i < 0 or i >= players.size():
		return
	players[i][key] = players[i].get(key, 0) + n
	wave[i][key] = wave[i].get(key, 0) + n


## À appeler après chaque sim.step().
func read(sim: MatchSim) -> void:
	for e in sim.events:
		_read_event(sim, e)
	if sim.phase != MatchSim.Phase.PLAY:
		return
	for i in players.size():
		var w := sim.wizards[i]
		if w.alive:
			_add(i, "vivant")
			_add(i, "immobile", int(w.on_ground and absf(w.vx) < 0.1 and w.stun_t == 0 and w.frozen_t == 0))
			_add(i, "accroupi", int(w.low))


func _read_event(sim: MatchSim, e: Dictionary) -> void:
	var who: int = e.get("joueur", -1)
	match e.e:
		"mort":
			_death(sim, who, e.par, e.cause)
		"touche":
			_add(e.par, "touches")
			_hit(sim, who, e.par, e.cause)
		"retour":
			_add(e.get("par", -1), "releves")
		"tir":
			_add(who, "tirs")
			_add(who, "mortels", int(e.mortel))
			_shots[e.sort] = who
		"impact", "extinction":   # mur ou bout de course : personne n'a été touché
			_add(_shots.get(e.sort, -1), "vide")
			_shots.erase(e.sort)
		"aigis_brise":
			_hit(sim, who, e.par, e.cause)
		"evasion":
			_hit(sim, who, e.par, "")
		"manche":
			_shots.clear()
			_weak.clear()
		"othisi":
			_add(who, "sonne")
			_slap(sim, who, e.par)
		"pagos":
			_add(who, "gele")
			_slap(sim, who, e.par)
		"bris":
			_add(e.par, "statues")
		"vol":
			_add(who, "vols")
		"choc":
			_add(who, "chocs")
			_add(e.avec, "chocs")
		"vague":
			for d in wave:
				d.clear()
		"renvoi", "blocage", "protection_ratee", "dash", "saut", "saut_mural", "esquive", "coffre_ouvert", "assomme", "plongeon", "ressort", "rebord", "contre":
			_add(who, e.e)
			if e.e == "renvoi":
				_shots.erase(e.sort)
		"portail":
			_add(who, "portails")   # un sort qui passe n'a pas de joueur


## Un sort qui a trouvé un adversaire.
func _hit(sim: MatchSim, who: int, by: int, cause: String) -> void:
	if by != who and cause not in ["ecrasement", "seisme"] and not sim.allies(by, who):
		_add(by, "au_but")


func _slap(sim: MatchSim, who: int, by: int) -> void:
	_add(by, "faibles")
	_hit(sim, who, by, "")
	_weak[who] = [by, sim.tick]


func _death(sim: MatchSim, who: int, by: int, cause: String) -> void:
	if who < players.size():
		_add(who, "morts")
		_add(who, "ecrase", int(cause == "ecrasement"))
		players[who].serie = 0
	if by == who:
		_add(who, "suicides")
		return
	if by < players.size() and sim.allies(by, who):
		_add(by, "allies_tues")
		return
	_hit(sim, who, by, cause)
	if who < players.size():
		_killer[who] = by
	if by >= players.size():
		return
	if players.all(func(q: Dictionary) -> bool: return not q.has("premier")):
		players[by].premier = 1
	_add(by, "tues")
	_add(by, "ecrasements", int(cause == "ecrasement"))
	var slap: Array = _weak.get(who, [-1, 0])
	_add(by, "enchaines", int(slap[0] == by and sim.tick - int(slap[1]) <= COMBO))
	_add(by, "magie", int(Mods.ALL.has(cause)))
	if _killer.get(by, -1) == who:
		_add(by, "vengeances")
		_killer.erase(by)
	var p := players[by]
	p.serie = p.get("serie", 0) + 1
	p.meilleure_serie = maxi(p.get("meilleure_serie", 0), p.serie)
	p.rafale = p.get("rafale", 0) + 1 if sim.tick - int(p.get("dernier", -1000)) < RUSH else 1
	p.meilleure_rafale = maxi(p.get("meilleure_rafale", 0), p.rafale)
	p.dernier = sim.tick
