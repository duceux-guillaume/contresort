class_name FoesScreen extends ModsScreen
## Un écran d'entraînement par créature de la survie.


func _ready() -> void:
	super()
	title = "BESTIAIRE"
	items = []
	for id: String in Foe.KINDS:
		var k: Dictionary = Foe.KINDS[id]
		items.append(["%s : %s" % [k.nom, k.texte], func() -> void: main.go(TrainingScreen.new("", _device, id))])
