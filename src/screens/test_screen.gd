class_name TestScreen extends MenuScreen


func _ready() -> void:
	super()
	title = "TEST"
	items = [
		["Animations", func() -> void: main.go(AnimScreen.new())],
		["Effets et décors", func() -> void: main.go(SceneScreen.new())],
		["Modificateurs", func() -> void: main.go(ModsScreen.new())],
		["Adversaires", func() -> void: main.go(RivalsScreen.new())],
		["Combats de bots", func() -> void: main.go(BotsScreen.new())],
		["Banc d'essai des bonus", func() -> void: main.go(BenchScreen.new())],
		["Revoir un combat", func() -> void: main.go(LogsScreen.new())],
		["Retour", back],
	]


func back() -> void:
	main.go(TitleScreen.new())
