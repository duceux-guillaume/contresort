class_name Screen extends Node2D
## Base des écrans. Main transmet les appuis des menus.

var main: Main


func on_press(_device: String, _mask: int) -> void:
	pass


func on_pause() -> void:
	pass


func on_capture() -> void:
	pass


## Tab ou stick droit : réservé aux écrans de test.
func on_extra() -> void:
	pass
