class_name Bench extends RefCounted
## Banc d'essai : deux bots de même niveau, chacun avec ses bonus (ou aucun).
## Sert à l'écran de test comme au calcul complet (./contresort.sh banc).
## Une combinaison s'écrit "skia+hermes" ; "" veut dire sans bonus.

const FILE := "res://banc.json"
const ARENAS := 24             ## arènes réutilisées, pour aller vite

var table := {}                ## "a|b", a avant b dans l'alphabet -> [victoires de a, victoires de b, nuls]
var version := ""


static func ids() -> Array[String]:
	var out: Array[String] = [""]
	return out + Mods.of_type("sort") + Mods.of_type("joueur")


static func parts(combo: String) -> PackedStringArray:
	return combo.split("+", false)


## Réunit deux bonus. Une combinaison ne s'écrit que d'une façon : dans l'ordre du catalogue.
static func combine(a: String, b: String) -> String:
	var both := parts(a) + parts(b)
	return "+".join(ids().filter(func(id: String) -> bool: return id != "" and id in both))


## Toutes les paires possibles, un seul sort à la fois.
static func duos() -> Array[String]:
	var out: Array[String] = []
	for a in Mods.of_type("joueur"):
		for b in ids():
			var combo := combine(a, b)
			if parts(combo).size() == 2 and combo not in out:
				out.append(combo)
	return out


static func trios() -> Array[String]:
	var out: Array[String] = []
	for a in duos():
		for b in Mods.of_type("joueur"):
			var combo := combine(a, b)
			if parts(combo).size() == 3 and combo not in out:
				out.append(combo)
	return out


## Oppositions de bonus seuls.
static func pairs() -> Array:
	var out := []
	var all := ids()
	for i in all.size():
		for j in range(i + 1, all.size()):
			out.append([all[i], all[j]])
	return out


static func label(combo: String) -> String:
	if combo == "":
		return "Sans bonus"
	return " + ".join(Array(parts(combo)).map(func(id: String) -> String: return Mods.ALL[id].nom))


## Un duel en une manche. Renvoie [simulation, bots].
static func duel(a: String, b: String, n: int) -> Array:
	var sim := MatchSim.new(n, 2, 1, null, {"durables": [parts(a), parts(b)], "reserve": ARENAS})
	return [sim, [Bot.new(0, n, "difficile"), Bot.new(1, n, "difficile")]]


static func tick(sim: MatchSim, bots: Array) -> void:
	sim.step(PackedInt32Array([bots[0].decide(sim), bots[1].decide(sim)]))


static func over(sim: MatchSim) -> bool:
	return sim.locked


## winner : 0 pour a, 1 pour b, -1 si personne ne gagne.
func record(a: String, b: String, winner: int) -> void:
	if b < a:
		record(b, a, 1 - winner if winner >= 0 else -1)
		return
	var key := a + "|" + b
	if not table.has(key):
		table[key] = [0, 0, 0]
	table[key][winner if winner >= 0 else 2] += 1


## [victoires de a, victoires de b, nuls]
func score(a: String, b: String) -> Array:
	if b < a:
		var t := score(b, a)
		return [t[1], t[0], t[2]]
	return table.get(a + "|" + b, [0, 0, 0])


## Part de victoires de a contre b, un nul comptant pour moitié. -1 si aucun duel.
func rate(a: String, b: String) -> float:
	return _share(score(a, b))


func duels(a: String, b: String) -> int:
	var t := score(a, b)
	return int(t[0] + t[1] + t[2])


## Part de victoires de a contre tous ces rivaux réunis.
func overall(a: String, rivals := ids()) -> float:
	var sum := [0, 0, 0]
	for b in rivals:
		if b != a:
			var t := score(a, b)
			for k in 3:
				sum[k] += t[k]
	return _share(sum)


static func _share(t: Array) -> float:
	var n: float = t[0] + t[1] + t[2]
	return -1.0 if n == 0.0 else (t[0] + t[2] * 0.5) / n


## Ce qu'une paire gagne contre un mage nu, au-delà de ce que ses deux bonus laissent attendre.
## 0 : ils s'ajoutent simplement. +0,1 : dix victoires de plus sur cent. NAN si un duel manque.
func synergy(a: String, b: String) -> float:
	var both := rate(combine(a, b), "")
	var one := rate(a, "")
	var two := rate(b, "")
	if a == b or minf(both, minf(one, two)) < 0.0:
		return NAN
	return both - 1.0 / (1.0 + exp(-_odds(one) - _odds(two)))


static func _odds(share: float) -> float:
	var p := clampf(share, 0.01, 0.99)
	return log(p / (1.0 - p))


func merge(other: Dictionary) -> void:
	for key: String in other:
		var t: Array = table.get(key, [0, 0, 0])
		table[key] = [t[0] + int(other[key][0]), t[1] + int(other[key][1]), t[2] + int(other[key][2])]


static func load_reference() -> Bench:
	var b := Bench.new()
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else null
	if d is Dictionary and d.has_all(["version", "table"]):
		b.version = d.version
		b.merge(d.table)
	return b
