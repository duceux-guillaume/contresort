class_name ModsScreen extends MenuScreen
## Un écran d'essai par modificateur.

var _device := "clavier1"


func _ready() -> void:
	super()
	title = "MODIFICATEURS"
	items = [["Entraînement libre", func() -> void: main.go(TrainingScreen.new("", _device))]]
	for id: String in Mods.ALL:
		var m: Dictionary = Mods.ALL[id]
		items.append(["%s : %s" % [m.nom, m.texte], func() -> void: main.go(TrainingScreen.new(id, _device))])


func on_press(device: String, mask: int) -> void:
	_device = device
	super(device, mask)


func back() -> void:
	main.go(TestScreen.new())
