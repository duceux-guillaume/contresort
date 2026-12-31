class_name CombatLog extends RefCounted
## Journal d'un match, une ligne JSON par information (k = nature de la ligne) :
##   debut : version, graine, joueurs, réglages    c : commandes, écrites quand elles changent
##   e : événement                                 h : empreinte de contrôle, une fois par seconde
##   capture : capture d'écran prise               fin : résultat
## Reste sur la machine. On garde les 20 derniers, plus tous ceux qui portent un marqueur.

const KEEP := 20

var path := ""
var last_mark := -1
var _file: FileAccess
var _prev := PackedInt32Array()


## Les tests écrivent ailleurs, pour ne jamais toucher aux combats des joueurs.
static var folder_override := ""


static func folder() -> String:
	if folder_override != "":
		return folder_override
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://logs")
	return ProjectSettings.globalize_path("user://logs")


func _init(sim: MatchSim, players: Array, dir := "") -> void:
	if dir == "":
		dir = folder()
	DirAccess.make_dir_recursive_absolute(dir)
	_purge(dir)
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	path = dir.path_join(stamp + ".jsonl")
	var n := 2
	while FileAccess.file_exists(path):
		path = dir.path_join("%s_%d.jsonl" % [stamp, n])
		n += 1
	_file = FileAccess.open(path, FileAccess.WRITE)
	if _file == null:
		push_warning("Log de combat impossible à créer : " + path)
		return
	_line({"k": "debut", "version": ProjectSettings.get_setting("application/config/version"),
		"godot": Engine.get_version_info().string, "graine": str(sim.seed_value),
		"points": sim.points_to_win, "options": sim.options, "joueurs": players, "reglages": sim.t.to_dict()})


## À appeler juste après sim.step(intents).
func record(sim: MatchSim, intents: PackedInt32Array) -> void:
	if intents != _prev:
		_line({"k": "c", "t": sim.tick, "c": Array(intents)})
		_prev = intents.duplicate()
	for e in sim.events:
		var line := {"k": "e"}
		for key: String in e:
			var v: Variant = e[key]
			line[key] = [snappedf(v.x, 0.01), snappedf(v.y, 0.01)] if v is Vector2 else v
		_line(line)
	if sim.tick % 60 == 0:
		_line({"k": "h", "t": sim.tick, "h": sim.checksum()})
		if _file:
			_file.flush()


func mark(sim: MatchSim) -> void:
	last_mark = sim.tick
	var state := []
	for w in sim.wizards:
		state.append(w.state())
	_line({"k": "capture", "t": sim.tick, "manche": sim.round_no, "mages": state})
	if _file:
		_file.flush()


## Version web : le navigateur enregistre le log dans les téléchargements du joueur.
func download() -> void:
	if _file:
		_file.flush()
	JavaScriptBridge.download_buffer(FileAccess.get_file_as_bytes(path), path.get_file(), "application/json")


func close(sim: MatchSim) -> void:
	if _file:
		_line({"k": "fin", "t": sim.tick, "scores": Array(sim.scores), "h": sim.checksum(),
			"termine": sim.phase == MatchSim.Phase.OVER})
		_file.close()
		_file = null


func _line(d: Dictionary) -> void:
	if _file:
		_file.store_line(JSON.stringify(d, "", false, true))


static func list(dir := "") -> PackedStringArray:
	if dir == "":
		dir = folder()
	var out := PackedStringArray()
	if DirAccess.dir_exists_absolute(dir):
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".jsonl"):
				out.append(dir.path_join(f))
	out.sort()
	out.reverse()
	return out


static func has_mark(p: String) -> bool:
	var text := FileAccess.get_file_as_string(p)
	return text.contains("\"k\":\"capture\"") or text.contains("\"k\":\"bug\"")   # bug : avant la 0.9.0


static func _purge(dir: String) -> void:
	var plain := 0
	for p in list(dir):
		if has_mark(p):
			continue
		plain += 1
		if plain >= KEEP:   # laisse la place au nouveau
			DirAccess.remove_absolute(p)
