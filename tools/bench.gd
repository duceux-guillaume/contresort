extends SceneTree
## Calcule une part du banc d'essai, ou réunit les parts. Lancé par ./contresort.sh banc.
##   part <k> <sur> <duels par opposition> <fichier>      réunir <dossier>


func _init() -> void:
	var arg := OS.get_cmdline_user_args()
	if arg[0] == "part":
		_part(int(arg[1]), int(arg[2]), int(arg[3]), arg[4])
	else:
		_gather(arg[1])
	quit()


func _part(k: int, of: int, each: int, path: String) -> void:
	var bench := Bench.new()
	var causes := {}
	for n in each:
		if n % of != k:
			continue
		for pair: Array in Bench.pairs():
			var swap := n / of % 2 == 1   # chacun joue des deux côtés
			var a: String = pair[1] if swap else pair[0]
			var b: String = pair[0] if swap else pair[1]
			var d := Bench.duel(a, b, n + 1)
			var sim: MatchSim = d[0]
			while not Bench.over(sim):
				Bench.tick(sim, d[1])
				for e in sim.events:
					if e.e == "mort":
						var who: String = [a, b][e.par] if e.par != e.joueur else [a, b][e.joueur] + " (soi-même)"
						var key: String = "%s : %s" % [who, e.cause]
						causes[key] = causes.get(key, 0) + 1
			bench.record(a, b, sim.winner)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"table": bench.table, "causes": causes}))


func _gather(dir: String) -> void:
	var bench := Bench.new()
	var causes := {}
	for file in DirAccess.get_files_at(dir):
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(file)))
		bench.merge(d.table)
		for c: String in d.causes:
			causes[c] = causes.get(c, 0) + int(d.causes[c])
	if bench.table.is_empty():
		print("ECHEC : aucun duel calculé, tableau inchangé")
		return
	var f := FileAccess.open(Bench.FILE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": ProjectSettings.get_setting("application/config/version"), "table": bench.table}, "\t"))
	var all := Bench.ids()
	all.sort_custom(func(x: String, y: String) -> bool: return bench.overall(x) > bench.overall(y))
	print("%-12s moy. | " % "% victoires" + " ".join(all.map(func(id: String) -> String: return Bench.label(id).substr(0, 4))))
	for a in all:
		var line := "%-12s %3d%% | " % [Bench.label(a), roundi(bench.overall(a) * 100)]
		for b in all:
			line += "  .  " if a == b else "%3d  " % roundi(bench.rate(a, b) * 100)
		print(line)
	var keys := causes.keys()
	keys.sort_custom(func(x: String, y: String) -> bool: return causes[x] > causes[y])
	print("Causes : ", ", ".join(keys.map(func(c: String) -> String: return "%s %d" % [c, causes[c]])))
