class_name Replay extends RefCounted
## Relit un log et refait le match tick par tick, en vérifiant les empreintes.

var sim: MatchSim
var players: Array = []
var last_tick := 0
var marks: Array[int] = []
var version := ""
var error := ""
var diverged_at := -1
var _inputs := {}
var _hashes := {}
var _current := PackedInt32Array()
var _source := {}


static func open(path: String) -> Replay:
	var r := Replay.new()
	for line in FileAccess.get_file_as_string(path).split("\n", false):
		var d: Variant = JSON.parse_string(line)
		if not d is Dictionary:
			continue   # dernière ligne coupée par un plantage
		match d.get("k"):
			"debut":
				r._source = d
			"c":
				r._inputs[int(d.t)] = PackedInt32Array(d.c)
			"h", "fin":
				r._hashes[int(d.t)] = int(d.h)
			"capture", "bug":
				r.marks.append(int(d.t))
		if d.has("t"):
			r.last_tick = maxi(r.last_tick, int(d.t))
	if not r._source.has_all(["graine", "points", "joueurs", "reglages", "version"]):
		r.error = "Log illisible ou vide"
		return r
	r.players = r._source.joueurs
	r.version = r._source.version
	r.restart()
	return r


func restart() -> void:
	diverged_at = -1
	sim = MatchSim.new(int(_source.graine), players.size(), int(_source.points),
		Tuning.from_dict(_source.reglages), _source.get("options", {}))
	_current = PackedInt32Array()
	_current.resize(players.size())


func done() -> bool:
	return sim.tick >= last_tick


func step() -> void:
	_current = _inputs.get(sim.tick + 1, _current)
	sim.step(_current)
	if diverged_at < 0 and _hashes.has(sim.tick) and _hashes[sim.tick] != sim.checksum():
		diverged_at = sim.tick


func seek(target: int) -> void:
	if target < sim.tick:
		restart()
	while sim.tick < target and not done():
		step()
