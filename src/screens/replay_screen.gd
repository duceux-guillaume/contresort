class_name ReplayScreen extends Screen
## Revoir un combat enregistré, image par image si besoin.

var replay: Replay
var playing := true
var speed_index := 2
const SPEEDS := [0.1, 0.25, 1.0, 2.0, 4.0]

var _view: GameView
var _debt := 0.0
var _overlay := Node2D.new()
var _history: PackedStringArray = []


func _init(path: String) -> void:
	replay = Replay.open(path)


func _ready() -> void:
	if replay.error == "":
		_attach()
	add_child(_overlay)
	_overlay.draw.connect(_draw_overlay)


func _attach() -> void:
	if _view:
		_view.queue_free()
	_view = GameView.new()
	_view.show_hitboxes = true
	add_child(_view)
	move_child(_view, 0)
	for p: Dictionary in replay.players:
		if not p.skin in SkinLib.ids():
			p.skin = SkinLib.DEFAULT
	_view.setup(replay.sim, replay.players)


func _step() -> void:
	if replay.done():
		playing = false
		return
	replay.step()
	_view.consume()
	for e in replay.sim.events:
		var line := "%d  %s" % [e.t, e.e]
		if e.has("joueur"): line += " J%d" % (e.joueur + 1)
		if e.has("ecart"): line += " (écart %d)" % e.ecart
		if e.has("cause"): line += " (%s)" % e.cause
		_history.append(line)
	_history = _history.slice(maxi(0, _history.size() - 9))


func _physics_process(delta: float) -> void:
	_overlay.queue_redraw()
	if _view == null:
		return
	if playing:
		_debt += SPEEDS[speed_index] * replay.sim.time_rate()
		while _debt >= 1.0:
			_debt -= 1.0
			_step()
	_view.mute = SPEEDS[speed_index] > 2.0
	_view.advance(delta * (SPEEDS[speed_index] if playing else 0.0))


func seek(target: int) -> void:
	replay.seek(clampi(target, 0, replay.last_tick))
	_history.clear()
	_attach()   # la simulation a pu être recréée
	_view.consume()


func on_press(_device: String, mask: int) -> void:
	if mask & Intent.PROTECT:
		on_pause()
	elif _view == null:
		return
	elif mask & Intent.JUMP:
		playing = not playing
	elif mask & Intent.DASH:
		playing = false
		_step()
	elif mask & Intent.LEFT:
		seek(replay.sim.tick - 120)
	elif mask & Intent.RIGHT:
		seek(replay.sim.tick + 120)
	elif mask & Intent.UP:
		speed_index = mini(speed_index + 1, SPEEDS.size() - 1)
	elif mask & Intent.DOWN:
		speed_index = maxi(speed_index - 1, 0)
	elif mask & Intent.SPELL:
		# Deux secondes avant la prochaine capture.
		for m in replay.marks:
			if m > replay.sim.tick + 121:
				seek(m - 120)
				return
		if not replay.marks.is_empty():
			seek(replay.marks[0] - 120)


func on_pause() -> void:
	main.go(LogsScreen.new())


func _draw_overlay() -> void:
	if replay.error != "":
		UI.text(_overlay, Vector2(192, 100), replay.error, 12, UI.INK, 0)
		return
	for i in _history.size():
		UI.text(_overlay, Vector2(4, 24 + i * 8), _history[i], 6, UI.INK)
	var state := "tick %d / %d   ×%s%s" % [replay.sim.tick, replay.last_tick, SPEEDS[speed_index], "" if playing else "   PAUSE"]
	if replay.marks:
		state += "   captures : %s" % ", ".join(replay.marks.map(func(m: int) -> String: return str(m)))
	UI.text(_overlay, Vector2(4, 203), state, 7, UI.GOLD)
	UI.text(_overlay, Vector2(4, 212), "Saut : lecture   Dash : image suivante   ‹ › : 2 s   Haut/bas : vitesse   Sort : aller à la capture   Protection : retour", 5, UI.DIM)
	if replay.diverged_at >= 0:
		UI.text(_overlay, Vector2(192, 60), "Combat joué en version %s : rejeu inexact à partir du tick %d" % [replay.version, replay.diverged_at], 8, Color("ff7a7a"), 0)
