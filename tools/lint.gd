extends SceneTree
## Charge tous les scripts du projet, avec les avertissements de project.godot traités en erreurs.
## Lancé par ./contresort.sh verifier.


func _init() -> void:
	var count := 0
	var dirs: Array[String] = ["res://src", "res://tests", "res://tools"]
	while not dirs.is_empty():
		var dir: String = dirs.pop_back()
		for sub in DirAccess.get_directories_at(dir):
			dirs.append(dir.path_join(sub))
		for file in DirAccess.get_files_at(dir):
			if file.ends_with(".gd"):
				load(dir.path_join(file))
				count += 1
	print("%d scripts relus" % count)
	quit()
