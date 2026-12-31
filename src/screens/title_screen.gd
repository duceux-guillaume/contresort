class_name TitleScreen extends MenuScreen


func _ready() -> void:
	super()
	title = "CONTRESORT"
	items = [
		["Versus", func() -> void: main.go(LobbyScreen.new())],
		["Survie", func() -> void: main.go(LobbyScreen.new("survie"))],
		["Badges", func() -> void: main.go(BadgesScreen.new())],
		["Aide", func() -> void: main.go(HelpScreen.new())],
		["Test", func() -> void: main.go(TestScreen.new())],
		["Options", func() -> void: main.go(OptionsScreen.new())],
	]
	if not OS.has_feature("web"):   # dans un navigateur, on ferme l'onglet
		items.append(["Quitter", func() -> void: get_tree().quit()])
