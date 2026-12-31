extends TestCase
## Vrais événements clavier et manette, à travers les vrais écrans du jeu.


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	e.set_meta("robot", true)
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _button(device: int, b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = device
	e.button_index = b
	e.pressed = down
	e.set_meta("robot", true)
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _axis(device: int, a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = device
	e.axis = a
	e.axis_value = v
	e.set_meta("robot", true)
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _tap(code: Key) -> void:
	_key(code, true)
	_key(code, false)
	await tree.process_frame


func _tap_button(device: int, b: JoyButton) -> void:
	_button(device, b, true)
	_button(device, b, false)
	await tree.process_frame


func _hub() -> InputHub:
	var hub := InputHub.new()
	tree.root.add_child(hub)
	return hub


func test_every_key() -> void:
	var hub := _hub()
	for device: String in InputHub.KEYS:
		for code: Key in InputHub.KEYS[device]:
			var bit: int = InputHub.KEYS[device][code]
			_key(code, true)
			equal(hub.sample(device), bit, "%s touche %s" % [device, OS.get_keycode_string(code)])
			_key(code, false)
			equal(hub.sample(device), 0, "touche relâchée")
	hub.free()


func test_every_button_on_four_pads() -> void:
	var hub := _hub()
	for id in 4:
		var name := InputHub.joy_name(id)
		for b: JoyButton in InputHub.BUTTONS:
			_button(id, b, true)
			equal(hub.sample(name), InputHub.BUTTONS[b], "%s bouton %d" % [name, b])
			for other in 4:
				if other != id:
					equal(hub.sample(InputHub.joy_name(other)), 0, "les autres manettes ne bougent pas")
			_button(id, b, false)
			equal(hub.sample(name), 0, "bouton relâché")
		_axis(id, JOY_AXIS_LEFT_X, 0.8)
		_axis(id, JOY_AXIS_LEFT_Y, -0.8)
		equal(hub.sample(name), Intent.RIGHT | Intent.UP, "stick en diagonale")
		_axis(id, JOY_AXIS_LEFT_X, 0.0)
		_axis(id, JOY_AXIS_LEFT_Y, 0.0)
		hub.sample(name)
		_axis(id, JOY_AXIS_TRIGGER_RIGHT, 1.0)
		equal(hub.sample(name), Intent.DASH, "gâchette droite = dash")
		_axis(id, JOY_AXIS_TRIGGER_RIGHT, 0.0)
		equal(hub.sample(name), 0, "tout relâché")
	hub.free()


func test_ignores_pads_without_focus() -> void:
	var hub := _hub()
	hub.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_button(0, JOY_BUTTON_A, true)
	equal(hub.sample("manette1"), 0, "fenêtre en arrière-plan : manette ignorée")
	_button(0, JOY_BUTTON_A, false)
	hub.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_button(0, JOY_BUTTON_A, true)
	equal(hub.sample("manette1"), Intent.JUMP, "de retour au premier plan")
	_button(0, JOY_BUTTON_A, false)
	hub.free()


func test_very_short_press_is_not_lost() -> void:
	var hub := _hub()
	_key(KEY_J, true)
	_key(KEY_J, false)
	equal(hub.sample("clavier1"), Intent.SPELL, "appui entre deux ticks")
	equal(hub.sample("clavier1"), 0, "compté une seule fois")
	hub.free()


func _boot() -> Main:
	var main: Main = load("res://main.tscn").instantiate()
	tree.root.add_child(main)
	await tree.process_frame
	return main


func test_full_path_from_title_to_match() -> void:
	var main := await _boot()
	check(main.screen is TitleScreen, "écran titre")
	await _tap(KEY_SPACE)
	check(main.screen is LobbyScreen, "salon")
	# Deux claviers et deux manettes entrent, puis se déclarent prêts.
	for i in 2:
		await _tap(KEY_SPACE)
		await _tap(KEY_KP_0)
		await _tap_button(0, JOY_BUTTON_A)
		await _tap_button(1, JOY_BUTTON_A)
	var lobby := main.screen as LobbyScreen
	equal(lobby.players.size(), 4, "4 joueurs")
	check(lobby.can_start(), "tout le monde est prêt")
	await _tap(KEY_SPACE)
	check(main.screen is RulesScreen, "écran des règles")
	await _tap(KEY_SPACE)
	check(main.screen is GameScreen, "match lancé")
	var game := main.screen as GameScreen
	game.set_physics_process(false)
	while game.sim.phase == MatchSim.Phase.INTRO:
		game.tick()

	# Chaque appareil dirige son mage, et seulement le sien.
	var press := [
		func(d: bool) -> void: _key(KEY_J, d),
		func(d: bool) -> void: _key(KEY_KP_1, d),
		func(d: bool) -> void: _button(0, JOY_BUTTON_X, d),
		func(d: bool) -> void: _button(1, JOY_BUTTON_X, d)]
	for i in 4:
		for w in game.sim.wizards:   # personne ne doit mourir pendant le test
			w.alive = true
			w.stun_t = 0
			w.frozen_t = 0
			w.nuisance_cd = 0
			w.lethal_cd = 0
		game.sim.spells.clear()
		press[i].call(true)
		game.tick()
		press[i].call(false)
		var who := game.sim.events.filter(func(e: Dictionary) -> bool: return e.e == "tir").map(func(e: Dictionary) -> int: return e.joueur)
		equal(who, [i], "l'appareil %d lance le sort de J%d" % [i + 1, i + 1])
		game.tick()

	var path := game.log_file.path
	await _tap(KEY_F9)
	check(game.log_file.last_mark > 0, "F9 marque un bug")
	await _tap(KEY_ESCAPE)
	check(game.paused, "Échap met en pause")
	var v: int = main.sound.volumes.Musique
	await _tap(KEY_DOWN)
	await _tap(KEY_LEFT)
	equal(main.sound.volumes.Musique, v - 1, "volume de la musique réglable en pause")
	await _tap(KEY_RIGHT)
	await _tap(KEY_DOWN)
	await _tap(KEY_DOWN)
	await _tap(KEY_SPACE)
	check(game._help != null, "aide depuis la pause")
	await _tap(KEY_ESCAPE)
	check(game._help == null and game.paused, "retour à la pause")
	await _tap(KEY_DOWN)
	await _tap(KEY_SPACE)
	check(main.screen is LobbyScreen, "retour au salon")
	await tree.process_frame
	check(CombatLog.has_mark(path), "log écrit avec son marqueur")
	DirAccess.remove_absolute(path)
	main.queue_free()
	await tree.process_frame


func test_animation_screens() -> void:
	var main := await _boot()
	for i in 3:
		await _tap(KEY_S)
	await _tap(KEY_SPACE)
	check(main.screen is TestScreen, "menu Test")
	await _tap(KEY_SPACE)
	check(main.screen is AnimScreen, "écran d'animations")
	var s := main.screen as AnimScreen
	var seen := {}
	equal(s.looks().size(), SkinLib.ids().size() + Rivals.ALL.size() * SkinLib.VARIANTS, "adversaires visibles aussi")
	for skin in SkinLib.ids().size():
		for p in SkinLib.COLORS.size():
			for m in SkinLib.ANIMS.size():
				seen["%d/%d/%d" % [s.skin, s.tint, s.move]] = true
				check(s.anim().frames >= 1, "animation affichable")
				await _tap(KEY_D)
			s._change("Couleur", 1)
		s._change("Skin", 1)
	equal(seen.size(), SkinLib.ids().size() * SkinLib.COLORS.size() * SkinLib.ANIMS.size(), "tous les écrans couleur × skin × mouvement")
	await _tap(KEY_J)
	check(not s.playing, "pause")
	var f := s.frame()
	await _tap(KEY_L)
	equal(s.frame(), (f + 1) % int(s.anim().frames), "image suivante")
	s.reload()
	check(s.anim().frames >= 1, "rechargement à chaud")
	await _tap(KEY_K)
	check(main.screen is TestScreen, "retour")
	main.queue_free()
	await tree.process_frame


func test_lobby_options() -> void:
	var main := await _boot()
	await _tap(KEY_SPACE)
	await _tap(KEY_SPACE)
	await _tap(KEY_SPACE)   # prêt
	var o: Dictionary = main.lobby_options
	await _tap(KEY_J)
	await _tap(KEY_S)
	equal(main.lobby_players[1].niveau, "moyen", "niveau de départ du bot")
	await _tap(KEY_D)
	equal(main.lobby_players[1].niveau, "difficile", "niveau réglable place par place")
	await _tap(KEY_SPACE)
	var rules := main.screen as RulesScreen
	equal(rules.rows(), ["points", "coffres", "arenes", "visee"] as Array[String], "sans allié, pas de règle entre alliés")
	for key: String in ["points", "coffres", "arenes", "visee"]:
		await _tap(KEY_S)
		await _tap(KEY_D)
	equal([o.points, o.coffres, o.arenes, o.visee], [6, false, false, 3], "chaque ligne règle sa valeur")
	await _tap(KEY_S)
	await _tap(KEY_SPACE)
	check(rules.picker != null, "liste des modificateurs")
	await _tap(KEY_D)
	await _tap(KEY_SPACE)
	equal(o.sans, ["logchi"], "un modificateur retiré")
	await _tap(KEY_K)
	check(rules.picker == null and main.screen == rules, "retour aux règles")
	await _tap(KEY_S)
	await _tap(KEY_SPACE)
	var game := main.screen as GameScreen
	equal(game.sim.options, {"mode": "versus", "coffres": false, "arenes": false, "visee": 3, "sans": ["logchi"]}, "réglages transmis au match")
	var path := game.log_file.path
	main.queue_free()
	await tree.process_frame
	DirAccess.remove_absolute(path)


func test_lobby_teams() -> void:
	var main := await _boot()
	await _tap(KEY_SPACE)
	await _tap(KEY_SPACE)
	await _tap(KEY_SPACE)   # prêt
	await _tap(KEY_D)
	equal(main.lobby_options.regle, "melee", "mêlée")
	await _tap(KEY_D)
	equal(main.lobby_options.regle, "equipes", "équipes")
	await _tap(KEY_J)
	var lobby := main.screen as LobbyScreen
	equal(main.lobby_players.map(func(p: Dictionary) -> int: return p.equipe), [0, 1], "un de chaque côté")
	check(lobby.can_start(), "prêts")
	main.lobby_players[1].equipe = 0
	check(not lobby.can_start(), "pas de départ sans adversaire")
	main.lobby_players[1].equipe = 1
	equal(lobby.match_options().get("equipes"), [0, 1], "équipes transmises")
	await tree.process_frame
	main.queue_free()
	await tree.process_frame


func test_bot_fights_screen() -> void:
	var main := await _boot()
	for i in BotsScreen.FIGHTS.size():
		var screen := BotsScreen.new()
		main.go(screen)
		await tree.process_frame
		(screen.items[i][1] as Callable).call()
		await tree.process_frame
		var game := main.screen as GameScreen
		check(game != null and game.log_file.path.contains("bots"), "combat %d lancé, log à part" % i)
		game.set_physics_process(false)
		for k in 200:
			game._physics_process(1.0 / 60.0)
		await tree.process_frame
		var path := game.log_file.path
		game._to_lobby()
		await tree.process_frame
		check(main.screen is BotsScreen, "retour au menu des combats")
		DirAccess.remove_absolute(path)
	main.queue_free()
	await tree.process_frame


func test_every_modifier_screen() -> void:
	var main := await _boot()
	main.go(ModsScreen.new())
	await tree.process_frame
	for i in Mods.ALL.size() + 1:
		main.go(ModsScreen.new())
		await tree.process_frame
		for k in i:
			await _tap(KEY_S)
		await _tap(KEY_SPACE)
		var t := main.screen as TrainingScreen
		check(t != null, "écran d'essai %d" % i)
		equal(t.mod, "" if i == 0 else Mods.ALL.keys()[i - 1], "bon modificateur")
		t.set_physics_process(false)
		for k in 60:
			t.tick()
		if t.mod != "" and Mods.ALL[t.mod].type != "arene":
			check(t.mod in t.sim.wizards[0].bonuses(), t.mod + " donné au joueur")
		check(t.sim.wizards[1].windup > 0, "un novice en face")
		await _tap(KEY_F9)
		check(t.rival == 1 and t.sim.wizards[1].windup == 0, "puis un bot complet")
		for k in 200:
			t.tick()
			t.view.advance(1.0 / 60.0)
		await tree.process_frame
		await _tap(KEY_ESCAPE)
		check(main.screen is ModsScreen, "retour à la liste")
	main.queue_free()
	await tree.process_frame


func test_every_rival_screen() -> void:
	var main := await _boot()
	for kind: String in Rivals.ALL:
		main.go(TrainingScreen.new("", "clavier1", kind))
		await tree.process_frame
		var t := main.screen as TrainingScreen
		t.set_physics_process(false)
		for k in 300:
			t.tick()
			t.view.advance(1.0 / 60.0)
			if k == 150:
				await tree.process_frame
		check(Survival.foes(t.sim).any(func(f: Wizard) -> bool: return f.kind == kind), kind + " présent")
	main.queue_free()
	await tree.process_frame


func test_survival_from_title_to_defeat() -> void:
	var main := await _boot()
	await _tap(KEY_S)
	await _tap(KEY_SPACE)
	equal((main.screen as LobbyScreen).mode, "survie", "salon de survie")
	await _tap(KEY_SPACE)
	await _tap(KEY_SPACE)
	check((main.screen as LobbyScreen).can_start(), "jouable seul")
	await _tap(KEY_SPACE)
	await _tap(KEY_SPACE)
	var g := main.screen as GameScreen
	check(g != null and g.sim.survival != null, "partie de survie lancée")
	g.set_physics_process(false)
	var n := 0
	while g.sim.phase != MatchSim.Phase.OVER and n < 60000:
		g.tick()   # personne aux commandes : il finit par tomber
		n += 1
	equal(g.sim.phase, MatchSim.Phase.OVER, "la partie se termine")
	check(Records.best(1) >= g.sim.survival.wave, "record enregistré")
	await tree.process_frame
	equal(g._choice, 0, "le menu de fin commence sur Recommencer")
	await _tap(KEY_SPACE)
	var again := main.screen as GameScreen
	check(again != null and again != g and again.sim.survival != null, "recommencer relance une survie")
	again.set_physics_process(false)
	var second := again.log_file.path
	n = 0
	while again.sim.phase != MatchSim.Phase.OVER and n < 60000:
		again.tick()
		n += 1
	var quits := []
	again.on_quit = func() -> void: quits.append(1)
	await _tap(KEY_K)
	equal(quits.size(), 1, "Protection reste le retour")
	again.on_quit = Callable()
	await _tap(KEY_S)
	equal(again._choice, 1, "bas choisit Salon")
	await _tap(KEY_SPACE)
	equal((main.screen as LobbyScreen).mode, "survie", "retour au salon de survie par le menu")
	DirAccess.remove_absolute(second)
	var path := g.log_file.path if is_instance_valid(g) else ""
	main.queue_free()
	await tree.process_frame
	if path != "":
		DirAccess.remove_absolute(path)


func test_every_sound_exists_and_plays() -> void:
	var main := await _boot()
	for kind: String in Sound.EVENTS:
		var name: String = Sound.EVENTS[kind][0]
		Sound.play(name)
		equal(main.sound.played.get(name, 0) > 0, true, "son " + name)
	for e: Dictionary in [{"e": "contre", "parfait": true}, {"e": "contre", "parfait": false}, {"e": "impact", "mortel": true},
			{"e": "impact", "mortel": false}, {"e": "tir", "mortel": true}, {"e": "renvoi", "echange": 3}]:
		Sound.event(e)
	for n: String in ["contre", "contre_parfait", "impact", "impact_leger", "menu", "valider", "retour", "bug"]:
		Sound.play(n)
		check(main.sound.played.has(n), "son " + n)
	for track: String in ["menu", "combat"]:
		Sound.music("")
		Sound.music(track)
		check(main.sound._music.stream is AudioStreamOggVorbis and main.sound._music.stream.loop, "musique en boucle : " + track)
	main.queue_free()
	await tree.process_frame


func test_replay_screen() -> void:
	var sim := MatchSim.new(3, 2, 1)
	var log_file := CombatLog.new(sim, [{"skin": "dandy", "appareil": "robot"}, {"skin": "skin_disparu", "appareil": "robot"}], ProjectSettings.globalize_path("user://tests_logs"))
	var bots := [Bot.new(0, 3), Bot.new(1, 3)]
	for i in 500:
		var m := PackedInt32Array([bots[0].decide(sim), bots[1].decide(sim)])
		sim.step(m)
		log_file.record(sim, m)
		if i == 300:
			log_file.mark_bug(sim)
	log_file.close(sim)
	var main := await _boot()
	main.go(ReplayScreen.new(log_file.path))
	await tree.process_frame
	var s := main.screen as ReplayScreen
	s.set_physics_process(false)
	await _tap(KEY_J)
	equal(s.replay.sim.tick, 181, "saut 2 s avant le bug")
	await _tap(KEY_L)
	equal(s.replay.sim.tick, 182, "image par image")
	await _tap(KEY_A)
	equal(s.replay.sim.tick, 62, "retour de 2 s")
	s.seek(500)
	equal(s.replay.diverged_at, -1, "rejeu fidèle")
	main.queue_free()
	await tree.process_frame
	DirAccess.remove_absolute(log_file.path)


func test_colors_are_never_shared() -> void:
	var main := await _boot()
	await _tap(KEY_SPACE)
	await _tap(KEY_SPACE)
	await _tap(KEY_KP_0)
	await _tap(KEY_J)   # un bot
	var p: Array = main.lobby_players
	for i in 20:
		await _tap(KEY_S if i < 12 else KEY_W)
		await _tap(KEY_DOWN)
		var used := {}
		for q: Dictionary in p:
			used[q.couleur] = true
		equal(used.size(), 3, "trois joueurs, trois couleurs")
	var before: int = p[0].couleur
	for i in SkinLib.COLORS.size() - 2:
		await _tap(KEY_S)
	equal(p[0].couleur, before, "le tour des couleurs libres ramène à la sienne")
	main.queue_free()
	await tree.process_frame


func test_help_pages() -> void:
	var main := await _boot()
	await _tap(KEY_S)
	await _tap(KEY_S)
	await _tap(KEY_SPACE)
	var h := main.screen as HelpScreen
	check(h != null, "écran d'aide")
	for i in HelpScreen.PAGES.size():
		equal(h.page, i, "page %d" % i)
		await _tap(KEY_D)
	equal(h.page, 0, "retour à la première page")
	await _tap(KEY_K)
	check(main.screen is TitleScreen, "retour au titre")
	main.queue_free()
	await tree.process_frame


func test_bench_screen() -> void:
	var main := await _boot()
	main.go(BenchScreen.new())
	await tree.process_frame
	var b := main.screen as BenchScreen
	for i in 30:   # jamais un bonus contre lui-même
		await _tap([KEY_S, KEY_D, KEY_D, KEY_W, KEY_A][i % 5])
		check(b.row != b.col, "deux bonus différents")
	b.set_physics_process(false)
	await _tap(KEY_L)
	check(b.watching and b.tour, "tournée lancée")
	b.speed = BenchScreen.SPEEDS.size() - 1
	var pair := [b.row, b.col]
	for i in 3000:
		b._physics_process(1.0 / 60.0)
		if [b.row, b.col] != pair:
			break
	check([b.row, b.col] != pair, "passe à l'opposition suivante")
	await _tap(KEY_K)
	check(not b.watching, "retour au tableau")
	await _tap(KEY_K)
	check(main.screen is TestScreen, "retour au menu")
	main.queue_free()
	await tree.process_frame


func test_scenes_show_what_they_announce() -> void:
	for kind: String in Scenes.KINDS.slice(0, 4):
		for scene in Scenes.all(kind):
			var sim := Scenes.build(scene)
			var seen := {}
			for i in int(scene.duree):
				Scenes.step(scene, sim, i)
				for e in sim.events:
					seen[e.e] = true
			for want: String in scene.get("voir", []):
				check(seen.has(want), "%s / %s : pas de « %s », mais %s" % [kind, scene.nom, want, seen.keys()])


func test_scene_screen() -> void:
	var main := await _boot()
	main.go(SceneScreen.new())
	await tree.process_frame
	var s := main.screen as SceneScreen
	s.set_physics_process(false)
	for k in Scenes.KINDS.size():
		equal(s.kind, k, "catégorie")
		for i in mini(s._list.size(), 40 if k < 4 else 3):
			for n in 70:
				s.advance()
			if i % 5 == 0:
				s.marks = not s.marks
				s._frame_view()
				await tree.process_frame
			s.change("Élément", 1)
		s.change("Catégorie", 1)
	s.jump_to(60)
	var state := s.sim.checksum()
	await _tap(KEY_L)
	equal(s.tick, 61, "image suivante")
	s.change("Image", -1)
	equal(s.tick, 60, "image précédente")
	equal(s.sim.checksum(), state, "la même image qu'à l'aller")
	for what: String in ["Zoom", "Horizontal", "Vertical", "Matériau", "Ciel", "Décors", "Mage", "Son", "Son", "Vitesse"]:
		s.change(what, 1)
		s.advance()
	await _tap(KEY_F9)
	check(not s.panel, "panneau caché")
	await _tap(KEY_K)
	check(main.screen is TestScreen, "retour")
	main.queue_free()
	await tree.process_frame
