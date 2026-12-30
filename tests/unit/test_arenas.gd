extends TestCase


func test_generated_arenas() -> void:
	var different := {}
	for s in 60:
		var a := ArenaGen.generate(s)
		different[hash(a.cells)] = true
		check(ArenaGen.validate(a), "graine %d : arène entièrement accessible" % s)
		for y in Arena.ROWS:
			for x in Arena.COLS / 2:
				if a.solid(x, y) != a.solid(Arena.COLS - 1 - x, y):
					check(false, "graine %d : asymétrie en %d,%d" % [s, x, y])
		equal(a.spawns.size(), 4, "4 départs")
		for i in 4:
			for j in range(i + 1, 4):
				check(ArenaGen.hidden(a, a.spawns[i], a.spawns[j]), "graine %d : départs %d et %d cachés et éloignés" % [s, i, j])
		for p in a.spawns:
			check(ArenaGen.standable(a, p.x, p.y), "graine %d : départ au sol" % s)
		equal(a.cells, ArenaGen.generate(s).cells, "même graine, même arène")
	check(different.size() > 55, "arènes variées (%d sur 60)" % different.size())


func test_fallback_is_valid() -> void:
	check(ArenaGen.validate(ArenaGen.fallback()), "arène de secours valide")


func test_rejects_closed_room() -> void:
	var a := box()
	for x in range(4, 9):
		a.set_cell(x, 12, true)
	for y in range(13, 17):
		a.set_cell(4, y, true)
		a.set_cell(8, y, true)
	check(not ArenaGen._fully_connected(a, ArenaGen.standables(a)), "salle fermée rejetée")
