class_name Main extends Node2D

var hub := InputHub.new()
var screen: Screen
var lobby_players: Array = []   ## composition du dernier salon
var lobby_options := {"points": 5, "coffres": true, "arenes": true}
var sound := Sound.new()


func _ready() -> void:
	randomize()
	hub.name = "Commandes"
	add_child(hub)
	add_child(sound)
	hub.pressed.connect(func(d: String, m: int) -> void: screen.on_press(d, m))
	hub.pause_pressed.connect(func() -> void: screen.on_pause())
	hub.bug_pressed.connect(func() -> void: screen.on_bug())
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--voir="):
			go(ReplayScreen.new(arg.trim_prefix("--voir=")))
			return
	go(TitleScreen.new())


func go(next: Screen) -> void:
	if screen:
		screen.queue_free()
	screen = next
	Sound.music("combat" if next is GameScreen or next is ReplayScreen or next is TrainingScreen else "menu")
	Sound.music_rate(1.0)
	screen.main = self
	add_child(screen)
