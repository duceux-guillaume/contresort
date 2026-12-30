class_name LogsScreen extends MenuScreen


func _ready() -> void:
	super()
	title = "COMBATS ENREGISTRÉS"
	for p in CombatLog.list():
		var label := p.get_file().trim_suffix(".jsonl")
		if CombatLog.has_mark(p):
			label += "   [BUG]"
		items.append([label, func() -> void: main.go(ReplayScreen.new(p))])
	if items.is_empty():
		items.append(["Aucun combat pour l'instant", back])


func back() -> void:
	main.go(TestScreen.new())
