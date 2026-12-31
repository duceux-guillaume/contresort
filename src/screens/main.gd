class_name Main extends Node2D

var hub := InputHub.new()
var screen: Screen
var lobby_players: Array = []   ## composition du dernier salon
var lobby_options := {"regle": "dernier", "points": 5, "cible": 10, "coffres": true, "arenes": true, "reanimer": true, "tir_allie": true, "vol_sort": true,
	"visee": 2, "sans": []}
var next_seed := randi()      ## le prochain match : son arène se prépare dès le salon
var sound := Sound.new()
var last_capture := ""
var _flash := ColorRect.new()


func _ready() -> void:
	randomize()
	next_seed = randi()
	hub.name = "Commandes"
	add_child(hub)
	add_child(sound)
	var top := CanvasLayer.new()
	add_child(top)
	_flash.size = Arena.SIZE
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_flash)
	hub.pressed.connect(func(d: String, m: int) -> void: screen.on_press(d, m))
	hub.pause_pressed.connect(func() -> void: screen.on_pause())
	hub.capture_pressed.connect(capture)
	hub.extra_pressed.connect(func() -> void: screen.on_extra())
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--voir="):
			go(ReplayScreen.new(arg.trim_prefix("--voir=")))
			return
		if arg == "--demo":
			await _demo()
			return
	go(TitleScreen.new())


## Capture d'écran : dans logs/captures (en développement) ou le dossier du jeu ; dans un navigateur, en téléchargement.
func capture() -> void:
	screen.on_capture()
	var file := "contresort_%s_v%s.png" % [Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_"), ProjectSettings.get_setting("application/config/version")]
	var img := Image.create(4, 4, false, Image.FORMAT_RGB8)   # les tests n'ont pas d'écran
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		img = get_viewport().get_texture().get_image()
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(img.save_png_to_buffer(), file, "image/png")
	else:
		var dir := CombatLog.folder().path_join("captures")
		DirAccess.make_dir_recursive_absolute(dir)
		if not FileAccess.file_exists(dir.path_join(".gdignore")):
			FileAccess.open(dir.path_join(".gdignore"), FileAccess.WRITE).close()   # Godot ne doit pas importer ces images
		last_capture = dir.path_join(file)
		img.save_png(last_capture)
	Sound.play("bug")
	_flash.color.a = 0.6
	create_tween().tween_property(_flash, "color:a", 0.0, 0.25)


## Mesure de fluidité : deux bots contre une grosse vague, images par seconde dans la console.
func _demo() -> void:
	var start := Time.get_ticks_msec()
	for i in 6:
		ArenaGen.generate(i, true)
	print("demo arène : %d ms en moyenne" % ((Time.get_ticks_msec() - start) / 6))
	var ids := SkinLib.ids()
	var g := GameScreen.new([0, 1].map(func(i: int) -> Dictionary: return {"device": "robot", "skin": ids[i], "couleur": i, "ready": true, "niveau": "difficile"}), 1, 5, {"mode": "survie", "arenes": false})
	g.sim.survival.wave = 11
	go(g)
	var worst := 0.0
	var total := 0.0
	var frames := 0
	var t0 := Time.get_ticks_usec()
	while is_instance_valid(g):
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var dt := (now - t0) / 1000.0
		t0 = now
		worst = maxf(worst, dt)
		total += dt
		frames += 1
		if total >= 1000.0:
			var out := 0
			for w in g.sim.wizards:
				out += int(w.alive)
			print("demo tick %d vague %d mages %d : %.0f img/s, pire image %.0f ms, calcul %.1f ms" % [g.sim.tick, g.sim.survival.wave, out, frames * 1000.0 / total,
				worst, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
			worst = 0.0
			total = 0.0
			frames = 0
		if g.sim.phase == MatchSim.Phase.OVER:
			print("demo finie")
			return


## Graine du match à lancer, et tirage de la suivante.
func take_seed() -> int:
	var s := next_seed
	next_seed = randi()
	return s


func go(next: Screen) -> void:
	if screen:
		screen.queue_free()
	screen = next
	Sound.music("combat" if next is GameScreen or next is ReplayScreen or next is TrainingScreen else "menu")
	Sound.music_rate(1.0)
	screen.main = self
	add_child(screen)
