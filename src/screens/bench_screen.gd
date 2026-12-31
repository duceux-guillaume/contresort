class_name BenchScreen extends Screen
## Banc d'essai des bonus : un tableau des victoires, et les duels de bots à regarder.
## Le tableau part du calcul de référence (banc.json) et compte aussi les duels vus ici.

const SPEEDS := [1, 2, 4, 16]
const BUDGET_US := 11000       ## temps de calcul par image, en accéléré
const CELL := Vector2(21, 13)
const ORIGIN := Vector2(94, 46)

var bench := Bench.load_reference()
var ids := Bench.ids()
var row := 0
var col := 1
var watching := false
var tour := false              ## enchaîne toutes les oppositions
var speed := 0
var sim: MatchSim
var _bots: Array = []
var _sides: Array[String] = ["", ""]
var _seen := 0
var _tally := [0, 0]
var _end := 0
var _view: GameView
var _top := Node2D.new()
var _backdrop := Backdrop.new()


func _ready() -> void:
	add_child(_backdrop)
	_backdrop.setup(4)
	add_child(_top)
	_top.draw.connect(_draw_top)


func _physics_process(delta: float) -> void:
	_top.queue_redraw()
	if not watching:
		return
	var rate: int = SPEEDS[speed]
	var until := Time.get_ticks_usec() + BUDGET_US
	for k in rate:
		if k > 0 and Time.get_ticks_usec() > until:
			break
		if _end > 0:   # on laisse voir la fin du duel
			_end -= 1
			if _end == 0:
				_next()
				return
		Bench.tick(sim, _bots)
		_view.consume()
		if _end == 0 and Bench.over(sim):
			bench.record(_sides[0], _sides[1], sim.winner)
			if sim.winner >= 0:
				_tally[sim.winner if _sides[0] == ids[row] else 1 - sim.winner] += 1
			_end = 60
	_view.advance(delta * rate)


func _watch() -> void:
	_tally = [0, 0]
	watching = true
	_backdrop.visible = false
	_duel()


func _duel() -> void:
	_seen += 1
	_sides = [ids[row], ids[col]]
	if _seen % 2 == 0:
		_sides.reverse()
	var d := Bench.duel(_sides[0], _sides[1], randi() % 100000)
	sim = d[0]
	_bots = d[1]
	_end = 0
	if _view:
		_view.queue_free()
	_view = GameView.new()
	_view.mute = speed > 1
	add_child(_view)
	move_child(_view, 1)
	# La couleur suit le bonus, pas le côté : c'est lui qu'on compare.
	_view.setup(sim, _sides.map(func(id: String) -> Dictionary:
		return {"skin": SkinLib.ids()[0 if id == ids[row] else 1], "couleur": 0 if id == ids[row] else 1}))


func _next() -> void:
	if tour:
		var all := Bench.pairs()
		var at := all.find([ids[mini(row, col)], ids[maxi(row, col)]])
		var pair: Array = all[(at + 1) % all.size()]
		row = ids.find(pair[0])
		col = ids.find(pair[1])
		_tally = [0, 0]
	_duel()


func _stop() -> void:
	watching = false
	tour = false
	_view.queue_free()
	_view = null
	_backdrop.visible = true


func on_press(_device: String, mask: int) -> void:
	if mask & Intent.PROTECT:
		on_pause()
	elif watching:
		var d := int(mask & Intent.RIGHT != 0) - int(mask & Intent.LEFT != 0)
		speed = clampi(speed + d, 0, SPEEDS.size() - 1)
		_view.mute = speed > 1
		if mask & Intent.JUMP:
			_next()
	elif mask & Intent.DASH:
		tour = true
		_watch()
	elif mask & Intent.JUMP:
		_watch()
	else:
		var n := ids.size()
		var dx := int(mask & Intent.RIGHT != 0) - int(mask & Intent.LEFT != 0)
		var dy := int(mask & Intent.DOWN != 0) - int(mask & Intent.UP != 0)
		row = posmod(row + dy, n)
		col = posmod(col + dx, n)
		if row == col:   # pas de duel contre soi-même
			if dy != 0:
				row = posmod(row + dy, n)
			else:
				col = posmod(col + (dx if dx != 0 else 1), n)
		Sound.play("menu")


func on_pause() -> void:
	Sound.play("retour")
	if watching:
		_stop()
	else:
		main.go(TestScreen.new())


func _icon(at: Vector2, id: String, big := false) -> void:
	if id == "":
		_top.draw_arc(at, 7.0 if big else 4.0, 0, TAU, 16, UI.DIM, 1.0)
	elif big:
		Icons.medal(_top, at, id)
	else:
		Icons.small(_top, at, id)


func _draw_top() -> void:
	if watching:
		_draw_duel()
	else:
		_draw_table()


func _draw_duel() -> void:
	var names := [ids[row], ids[col]]
	for i in 2:
		var x: float = [100.0, 284.0][i]
		_icon(Vector2(x, 26), names[i], true)
		UI.text(_top, Vector2(x + [-16, 16][i], 25), Bench.label(names[i]), 9, SkinLib.COLORS[i], [1, -1][i])
		UI.text(_top, Vector2(x + [16, -16][i], 31), str(_tally[i]), 14, UI.INK, [-1, 1][i])
	var r := bench.rate(names[0], names[1])
	UI.text(_top, Vector2(192, 206), "%s : %d %% de victoires sur %d duels" % [Bench.label(names[0]), roundi(maxf(r, 0.0) * 100), bench.duels(names[0], names[1])], 7, UI.GOLD, 0)
	UI.text(_top, Vector2(192, 214), "‹ › : vitesse ×%d      Saut : duel suivant      Protection : tableau%s" % [SPEEDS[speed], "      Tournée complète" if tour else ""], 6, UI.INK, 0)


func _draw_table() -> void:
	_top.draw_rect(Rect2(0, 0, Arena.W, Arena.H), Color(0.04, 0.03, 0.1, 0.6))
	UI.text(_top, Vector2(192, 17), "BANC D'ESSAI DES BONUS", 13, UI.GOLD, 0)
	for i in ids.size():
		_icon(ORIGIN + Vector2((i + 0.5) * CELL.x, -10), ids[i])
		var y := ORIGIN.y + (i + 0.5) * CELL.y
		_icon(Vector2(ORIGIN.x - 9, y), ids[i])
		UI.text(_top, Vector2(ORIGIN.x - 18, y + 3), Bench.label(ids[i]), 7, UI.INK if i == row else UI.DIM, 1)
		for j in ids.size():
			var box := Rect2(ORIGIN + Vector2(j, i) * CELL, CELL - Vector2.ONE)
			var r := bench.rate(ids[i], ids[j]) if i != j else -1.0
			_top.draw_rect(box, _heat(r))
			if r >= 0.0:
				UI.text(_top, box.get_center() + Vector2(0, 3), str(roundi(r * 100)), 7, UI.INK, 0)
		var all := bench.overall(ids[i])
		if all >= 0.0:
			UI.text(_top, Vector2(ORIGIN.x + ids.size() * CELL.x + 26, y + 3), "%d %%" % roundi(all * 100), 8, UI.GOLD, 1)
	UI.text(_top, ORIGIN + Vector2(ids.size() * CELL.x + 26, -7), "moy.", 6, UI.DIM, 1)
	_top.draw_rect(Rect2(ORIGIN + Vector2(col, row) * CELL - Vector2.ONE, CELL + Vector2.ONE), UI.INK, false, 1.0)
	UI.text(_top, Vector2(192, 200), "%s contre %s : %d duels. Une ligne donne les victoires de son bonus, en %%." % [Bench.label(ids[row]), Bench.label(ids[col]), bench.duels(ids[row], ids[col])], 7, UI.INK, 0)
	UI.text(_top, Vector2(192, 211), "Flèches : choisir      Saut : regarder ce duel      Dash : tout enchaîner      Protection : retour", 6, UI.DIM, 0)


## Bleu : la ligne gagne. Orange : elle perd. Sombre : équilibré.
func _heat(r: float) -> Color:
	if r < 0.0:
		return Color(1, 1, 1, 0.04)
	var c := Color("2f7fb8") if r > 0.5 else Color("b8602f")
	return Color("231d3d").lerp(c, minf(1.0, absf(r - 0.5) * 3.0))
