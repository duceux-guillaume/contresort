class_name OptionsScreen extends MenuScreen


func _ready() -> void:
	super()
	title = "OPTIONS"
	_fill()


func _fill() -> void:
	items = []
	for bus: String in main.sound.volumes:
		items.append(["%s   ‹ %d ›" % [bus, main.sound.volumes[bus]], func() -> void: pass])
	items.append(["Retour", back])


func adjust(step: int) -> void:
	if index < 2:
		main.sound.change_volume(main.sound.volumes.keys()[index], step)
		_fill()


func back() -> void:
	main.go(TitleScreen.new())
