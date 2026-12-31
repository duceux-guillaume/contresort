class_name RivalsScreen extends ModsScreen
## Un écran d'entraînement par profil d'adversaire de la survie.


func _ready() -> void:
	super()
	title = "ADVERSAIRES"
	items = []
	for id: String in Rivals.ALL:
		var k: Dictionary = Rivals.ALL[id]
		items.append(["%s : %s" % [k.nom, k.texte], func() -> void: main.go(TrainingScreen.new("", _device, id))])
