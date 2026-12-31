class_name GameScreen extends Screen
## Match en direct. L'affichage peut ralentir ou se figer ; la simulation, elle, avance
## toujours par ticks entiers, ce qui garde le rejeu exact.

var players: Array
var sim: MatchSim
var view := GameView.new()
var log_file: CombatLog
var paused := false
var time_scale_now := 1.0

var _robots := {}
var _masks := PackedInt32Array()
var _debt := 0.0        # fraction de tick à rattraper
var _freeze := 0        # images figées à l'impact
var _slow := 0          # images au ralenti
var _bug_notice := 0.0
var _choice := 0
var _points := 5
var _help: HelpScreen
var _overlay := Node2D.new()
var _record := false
var on_quit: Callable          ## vide : retour au salon


func _init(p_players: Array, points: int, seed_value: int, options := {}) -> void:
	players = p_players
	_points = points
	sim = MatchSim.new(seed_value, players.size(), points, null, options)
	_masks.resize(players.size())
	for i in players.size():
		if players[i].device == "robot":
			_robots[i] = Bot.new(i, seed_value, str(players[i].get("niveau", "moyen")))


func _ready() -> void:
	add_child(view)
	add_child(_overlay)
	_overlay.draw.connect(_draw_overlay)
	view.setup(sim, players)
	log_file = CombatLog.new(sim, players.map(func(p: Dictionary) -> Dictionary: return {"skin": p.skin, "couleur": p.couleur, "appareil": p.device, "niveau": p.get("niveau", "")}),
		CombatLog.folder().path_join("bots") if _robots.size() == players.size() else "")   # les combats de bots n'effacent pas les tiens
	for p: Dictionary in players:   # l'appui qui a lancé le match ne doit pas compter
		main.hub.sample(p.device)
	Input.joy_connection_changed.connect(_joy_changed)


func _exit_tree() -> void:
	log_file.close(sim)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and sim.phase != MatchSim.Phase.OVER:
		paused = true


func _joy_changed(id: int, connected: bool) -> void:
	if not connected and players.any(func(p: Dictionary) -> bool: return p.device == InputHub.joy_name(id)):
		paused = true


func _physics_process(delta: float) -> void:
	_bug_notice = maxf(0.0, _bug_notice - delta)
	_overlay.queue_redraw()
	if paused:
		return
	time_scale_now = 1.0
	if _freeze > 0:
		_freeze -= 1
		time_scale_now = 0.0
	elif _slow > 0:
		_slow -= 1
		time_scale_now = 0.35
	time_scale_now *= sim.time_rate()
	Sound.music_rate(0.8 if time_scale_now < 1.0 and (_slow > 12 or sim.time_rate() < 1.0) else 1.0)
	if sim.phase != MatchSim.Phase.OVER:
		_debt += time_scale_now
		if _debt >= 1.0:
			_debt -= 1.0
			tick()
	if sim.phase == MatchSim.Phase.OVER:   # une revanche ?
		ArenaGen.prepare(hash([main.next_seed, 1]), sim.special_tiles(), 3000)
	else:   # surtout quand rien ne se passe à l'écran
		sim.prepare_next(2000 if sim.phase == MatchSim.Phase.PLAY else 8000)
	view.advance(delta * maxf(time_scale_now, 0.15))


func tick() -> void:
	for i in players.size():
		_masks[i] = _robots[i].decide(sim) if _robots.has(i) else main.hub.sample(players[i].device)
	sim.step(_masks)
	log_file.record(sim, _masks)
	view.consume()
	for e in sim.events:
		match e.e:
			"mort":
				if e.joueur < players.size():
					_freeze = 6
					_slow = 28
				else:   # les adversaires tombent sans casser le rythme
					_freeze = maxi(_freeze, 3)
			"renvoi":
				_freeze = maxi(_freeze, 4)
				_slow = maxi(_slow, 8)
			"contre":
				if e.parfait:
					_freeze = maxi(_freeze, 4)
					_slow = maxi(_slow, 8)
			"explosion":
				_freeze = maxi(_freeze, 4)
			"collision":
				_freeze = maxi(_freeze, 5)
				_slow = maxi(_slow, 14)
			"bris":
				_freeze = maxi(_freeze, 5)
			"touche":
				_freeze = 6
				_slow = maxi(_slow, 16)
			"victoire":
				log_file.close(sim)
			"defaite":
				# Un record se gagne entre humains.
				if _robots.is_empty():
					_record = Records.submit(players.size(), e.vague)
				log_file.close(sim)


func on_bug() -> void:
	log_file.mark_bug(sim)
	_bug_notice = 2.5
	Sound.play("bug")


func on_pause() -> void:
	if _help:
		_help.on_pause()
	elif sim.phase != MatchSim.Phase.OVER:
		paused = not paused
		_choice = 0


func on_press(device: String, mask: int) -> void:
	if _help:
		_help.on_press(device, mask)
	elif sim.phase == MatchSim.Phase.OVER:
		var lines := end_lines()
		if mask & Intent.PROTECT:
			_to_lobby()
		elif mask & (Intent.UP | Intent.DOWN):
			_choice = posmod(_choice + (1 if mask & Intent.DOWN else -1), lines.size())
			Sound.play("menu")
		elif mask & Intent.JUMP:
			Sound.play("valider")
			lines[_choice][1].call()
	elif paused:
		var lines := pause_lines()
		if mask & Intent.PROTECT:
			_resume()
		elif mask & (Intent.UP | Intent.DOWN):
			_choice = posmod(_choice + (1 if mask & Intent.DOWN else -1), lines.size())
			Sound.play("menu")
		elif mask & Intent.JUMP and lines[_choice][1]:
			lines[_choice][1].call()
		elif mask & (Intent.LEFT | Intent.RIGHT) and lines[_choice].size() > 2:
			main.sound.change_volume(lines[_choice][2], 1 if mask & Intent.RIGHT else -1)


func _to_lobby() -> void:
	if on_quit.is_valid():
		on_quit.call()
		return
	main.go(LobbyScreen.new("survie" if sim.survival else "versus"))


func _again() -> void:
	var again := GameScreen.new(players, _points, main.take_seed(), sim.options)
	again.on_quit = on_quit
	main.go(again)


func _resume() -> void:
	paused = false
	_choice = 0   # le menu de fin part toujours de sa première ligne
	for p: Dictionary in players:   # l'appui du menu ne doit pas compter
		main.hub.sample(p.device)


func _open_help() -> void:
	_help = HelpScreen.new(func() -> void:
		_help.queue_free()
		_help = null)
	add_child(_help)


## [texte, action, volume réglable]
func pause_lines() -> Array:
	var out := [["Reprendre", _resume]]
	for bus: String in main.sound.volumes:
		out.append(["%s   ‹ %d ›" % [bus, main.sound.volumes[bus]], null, bus])
	out.append(["Aide", _open_help])
	out.append(["Retour au menu" if on_quit.is_valid() else "Retour au salon", _to_lobby])
	if OS.has_feature("web"):   # dans un navigateur, le dossier des logs n'est pas accessible
		out.append(["Télécharger le log du combat", log_file.download])
	return out


## Menu de fin de partie : [texte, action]
func end_lines() -> Array:
	return [["Recommencer" if sim.survival else "Revanche", _again], ["Menu" if on_quit.is_valid() else "Salon", _to_lobby]]


func _draw_end_lines(top: float) -> void:
	var lines := end_lines()
	for i in lines.size():
		UI.text(_overlay, Vector2(192, top + i * 15), ("›  %s  ‹" if i == _choice else "%s") % lines[i][0], 11, UI.INK if i == _choice else UI.DIM, 0)


func _draw_overlay() -> void:
	if _bug_notice > 0.0:
		UI.text(_overlay, Vector2(380, 210), "Bug marqué : %s, tick %d" % [log_file.path.get_file(), log_file.last_mark], 7, UI.GOLD, 1)
	if sim.phase == MatchSim.Phase.OVER and sim.survival:
		UI.panel(_overlay, Rect2(82, 50, 220, 116), UI.GOLD)
		UI.text(_overlay, Vector2(192, 76), "VAGUE %d" % sim.survival.wave, 16, UI.GOLD, 0)
		UI.text(_overlay, Vector2(192, 92), "Nouveau record !" if _record else "Record : %d" % Records.best(players.size()), 9, UI.INK, 0)
		for i in players.size():
			UI.text(_overlay, Vector2(192 + (i - (players.size() - 1) * 0.5) * 50, 112), "J%d : %d" % [i + 1, sim.kills[i]], 10, view.color(i), 0)
		_draw_end_lines(136)
	elif sim.phase == MatchSim.Phase.OVER:
		UI.panel(_overlay, Rect2(92, 60, 200, 96), view.winner_color())
		UI.text(_overlay, Vector2(192, 90), view.winner_name() + " gagne !", 16, view.winner_color(), 0)
		_draw_end_lines(120)
	elif paused:
		_overlay.draw_rect(Rect2(0, 0, 384, 216), Color(0, 0, 0, 0.55))
		UI.text(_overlay, Vector2(192, 80), "PAUSE", 24, UI.GOLD, 0)
		var lines := pause_lines()
		for i in lines.size():
			UI.text(_overlay, Vector2(192, 102 + i * 14), lines[i][0], 11, UI.INK if i == _choice else UI.DIM, 0)
		UI.text(_overlay, Vector2(192, 190), "F9 ou Select : signaler un bug à cet instant", 8, UI.DIM, 0)
