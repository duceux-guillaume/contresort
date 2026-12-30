class_name TestCase extends RefCounted

var tree: SceneTree
var failures: PackedStringArray = []
var checks := 0


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)


func equal(got: Variant, want: Variant, message: String) -> void:
	check(got == want, "%s : attendu %s, obtenu %s" % [message, want, got])


## Arène fermée : sol tout en bas, murs latéraux, plafond.
static func box() -> Arena:
	var a := Arena.new()
	for x in Arena.COLS:
		a.set_cell(x, 0, true)
		a.set_cell(x, Arena.ROWS - 1, true)
	for y in Arena.ROWS:
		a.set_cell(0, y, true)
		a.set_cell(Arena.COLS - 1, y, true)
	return a


## Avance la simulation ; masks = {joueur: commandes}. Renvoie les événements survenus.
static func run(sim: MatchSim, ticks: int, masks := {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var v := PackedInt32Array()
	v.resize(sim.wizards.size())
	for i: int in masks:
		v[i] = masks[i]
	for i in ticks:
		sim.step(v)
		out.append_array(sim.events)
	return out


static func first(events: Array[Dictionary], kind: String) -> Dictionary:
	for e in events:
		if e.e == kind:
			return e
	return {}
