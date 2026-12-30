class_name TestScreen extends MenuScreen


func _ready() -> void:
	super()
	title = "TEST"
	items = [
		["Animations", func() -> void: main.go(AnimScreen.new())],
		["Modificateurs", func() -> void: main.go(ModsScreen.new())],
		["Bestiaire", func() -> void: main.go(FoesScreen.new())],
		["Revoir un combat", func() -> void: main.go(LogsScreen.new())],
		["Retour", back],
	]


func back() -> void:
	main.go(TitleScreen.new())
