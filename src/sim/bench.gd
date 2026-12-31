class_name Bench extends RefCounted
## Banc d'essai : deux bots de même niveau, chacun avec un bonus permanent (ou aucun).
## Sert à l'écran de test comme au calcul complet (./contresort.sh banc).

const FILE := "res://banc.json"
const ARENAS := 24             ## arènes réutilisées, pour aller vite

var table := {}                ## "a|b", a avant b dans ids() -> [victoires de a, victoires de b, nuls]
var version := ""


static func ids() -> Array[String]:
	var out: Array[String] = [""]
	return out + Mods.of_type("sort") + Mods.of_type("joueur")


static func pairs() -> Array:
	var out := []
	var all := ids()
	for i in all.size():
		for j in range(i + 1, all.size()):
			out.append([all[i], all[j]])
	return out


static func label(id: String) -> String:
	return "Sans bonus" if id == "" else Mods.ALL[id].nom


## Un duel en une manche. Renvoie [simulation, bots].
static func duel(a: String, b: String, n: int) -> Array:
	var sim := MatchSim.new(n, 2, 1, null, {"durables": [a, b], "reserve": ARENAS})
	return [sim, [Bot.new(0, n, "difficile"), Bot.new(1, n, "difficile")]]


static func tick(sim: MatchSim, bots: Array) -> void:
	sim.step(PackedInt32Array([bots[0].decide(sim), bots[1].decide(sim)]))


static func over(sim: MatchSim) -> bool:
	return sim.locked


## winner : 0 pour a, 1 pour b, -1 si personne ne gagne.
func record(a: String, b: String, winner: int) -> void:
	var all := ids()
	if all.find(a) > all.find(b):
		record(b, a, 1 - winner if winner >= 0 else -1)
		return
	var key := a + "|" + b
	if not table.has(key):
		table[key] = [0, 0, 0]
	table[key][winner if winner >= 0 else 2] += 1


## Part de victoires de a contre b, un nul comptant pour moitié. -1 si aucun duel.
func rate(a: String, b: String) -> float:
	var direct := table.has(a + "|" + b)
	var t: Array = table.get(a + "|" + b if direct else b + "|" + a, [0, 0, 0])
	var n: float = t[0] + t[1] + t[2]
	return -1.0 if n == 0.0 else (t[0 if direct else 1] + t[2] * 0.5) / n


func duels(a: String, b: String) -> int:
	var t: Array = table.get(a + "|" + b, table.get(b + "|" + a, [0, 0, 0]))
	return int(t[0] + t[1] + t[2])


## Moyenne contre tous les autres.
func overall(a: String) -> float:
	var sum := 0.0
	var n := 0
	for b in ids():
		var r := rate(a, b) if b != a else -1.0
		if r >= 0.0:
			sum += r
			n += 1
	return sum / n if n else -1.0


func merge(other: Dictionary) -> void:
	for key: String in other:
		var t: Array = table.get(key, [0, 0, 0])
		table[key] = [t[0] + int(other[key][0]), t[1] + int(other[key][1]), t[2] + int(other[key][2])]


static func load_reference() -> Bench:
	var b := Bench.new()
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else null
	if d is Dictionary:
		b.version = d.version
		b.merge(d.table)
	return b
