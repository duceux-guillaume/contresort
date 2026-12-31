extends SceneTree
## Calcule une part du banc d'essai, ou réunit les parts. Lancé par ./contresort.sh banc.
##   part <k> <sur> <duels par opposition> <fichier>      réunir <dossier>

var bench := Bench.new()
var causes := {}


func _init() -> void:
	var arg := OS.get_cmdline_user_args()
	if arg[0] == "part":
		_part(int(arg[1]), int(arg[2]), int(arg[3]), arg[4])
	else:
		_gather(arg[1])
	quit()


func _part(k: int, of: int, each: int, path: String) -> void:
	var duos := Bench.duos()
	for n in each * 2:   # contre un mage nu : deux fois plus de duels, la synergie se lit sur de petits écarts
		if n % of == k:
			for combo: String in Bench.ids().slice(1) + duos:
				_duel(combo, "", n)
	for n in each:
		if n % of == k:
			for pair: Array in Bench.pairs():
				if pair[0] != "":
					_duel(pair[0], pair[1], n)
	for n in each * 2:   # trois bonus contre trois bonus, adversaires tirés au sort
		if n % of == k:
			var all := Bench.trios()
			var rng := RandomNumberGenerator.new()
			rng.seed = n
			for i in range(all.size() - 1, 0, -1):
				var j := rng.randi_range(0, i)
				var swapped := all[i]
				all[i] = all[j]
				all[j] = swapped
			for i in range(0, all.size() - 1, 2):
				_duel(all[i], all[i + 1], n)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"table": bench.table, "causes": causes}))


func _duel(first: String, second: String, n: int) -> void:
	var swap := hash([n, "côté"]) % 2 == 1   # chacun joue des deux côtés
	var a := second if swap else first
	var b := first if swap else second
	var d := Bench.duel(a, b, n + 1)
	var sim: MatchSim = d[0]
	while not Bench.over(sim):
		Bench.tick(sim, d[1])
		for e in sim.events:
			if e.e == "mort":
				var key: String = e.cause + (" (soi-même)" if e.par == e.joueur else "")
				causes[key] = causes.get(key, 0) + 1
	bench.record(a, b, sim.winner)


func _gather(dir: String) -> void:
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
	_print_singles()
	_print_duos()
	_print_trios()
	var keys := causes.keys()
	keys.sort_custom(func(x: String, y: String) -> bool: return causes[x] > causes[y])
	print("\nCauses de mort : ", ", ".join(keys.map(func(c: String) -> String: return "%s %d" % [c, causes[c]])))


func _print_singles() -> void:
	var all := Bench.ids()
	all.sort_custom(func(x: String, y: String) -> bool: return bench.overall(x) > bench.overall(y))
	print("UN BONUS, % de victoires de la ligne")
	print("%-12s moy. | " % "" + " ".join(all.map(func(id: String) -> String: return Bench.label(id).substr(0, 4))))
	for a in all:
		var line := "%-12s %3d%% | " % [Bench.label(a), roundi(bench.overall(a) * 100)]
		for b in all:
			line += "  .  " if a == b else "%3d  " % roundi(bench.rate(a, b) * 100)
		print(line)


func _print_duos() -> void:
	print("\nDEUX BONUS contre un mage nu : % de victoires (synergie en points)")
	var duos := Bench.duos()
	var gain := func(combo: String) -> float: return bench.synergy(Bench.parts(combo)[0], Bench.parts(combo)[1])
	duos.sort_custom(func(x: String, y: String) -> bool: return gain.call(x) > gain.call(y))
	for combo in duos:
		print("%-20s %3d%%  %+d" % [Bench.label(combo), roundi(bench.rate(combo, "") * 100), roundi(gain.call(combo) * 100)])


func _print_trios() -> void:
	print("\nTROIS BONUS contre trois bonus")
	var all := Bench.trios()
	var rate := {}
	for combo in all:
		rate[combo] = bench.overall(combo, all)
	all.sort_custom(func(x: String, y: String) -> bool: return rate[x] > rate[y])
	for combo: String in all.slice(0, 10) + all.slice(-10):
		print("%-30s %3d%%" % [Bench.label(combo), roundi(rate[combo] * 100)])
