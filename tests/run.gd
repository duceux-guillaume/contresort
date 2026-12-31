extends SceneTree
## Lance la pyramide de tests : unit, scene, match.

func _initialize() -> void:
	await _run()


func _run() -> void:
	InputHub.robot_only = true
	CombatLog.folder_override = ProjectSettings.globalize_path("user://tests_logs")
	Records.file = "user://tests_records.cfg"
	Badges.file = "user://tests_badges.cfg"
	await process_frame
	var levels := OS.get_cmdline_user_args()
	if levels.is_empty():
		levels = PackedStringArray(["unit", "scene", "match"])
	var failed := 0
	for level in levels:
		var start := Time.get_ticks_msec()
		var count := 0
		var checks := 0
		var dir := "res://tests/" + level
		for f in DirAccess.get_files_at(dir):
			if not f.ends_with(".gd"):
				continue
			var script: GDScript = load(dir + "/" + f)
			if script == null or not script.can_instantiate():
				print("  ECHEC %s ne compile pas" % f)
				failed += 1
				continue
			for m in script.get_script_method_list():
				var name: String = m.name
				if not name.begins_with("test_"):
					continue
				var t: TestCase = script.new()
				t.tree = self
				await t.call(name)
				count += 1
				checks += t.checks
				if t.checks == 0:
					t.failures.append("aucune vérification exécutée")
				if not t.failures.is_empty():
					failed += 1
					print("  ECHEC %s %s" % [f, name])
					for msg in t.failures.slice(0, 5):
						print("        ", msg)
		print("%-6s %d tests, %d vérifications, %.1f s" % [level, count, checks, (Time.get_ticks_msec() - start) / 1000.0])
	print("TOUT EST VERT" if failed == 0 else "%d TEST(S) EN ECHEC" % failed)
	quit(1 if failed else 0)
