class_name BenchScreen extends Screen
## Banc d'essai des bonus : trois tableaux, et les duels de bots à regarder.
##   un bonus contre un autre ; deux bonus contre un mage nu, pour voir les synergies ; trois bonus contre trois.
## Les tableaux partent du calcul de référence (banc.json) et comptent aussi les duels vus ici.

enum { SINGLES, DUOS, TRIOS }

const TITLES := ["UN BONUS CONTRE UN AUTRE", "DEUX BONUS CONTRE UN MAGE NU", "TROIS BONUS CONTRE TROIS"]
const SPEEDS := [1, 2, 4, 16]
const BUDGET_US := 11000       ## temps de calcul par image, en accéléré
const CELL := Vector2(21, 13)
const ORIGIN := Vector2(94, 46)
const LIST_ROWS := 15          ## trios : classement en colonnes
const LIST_CELL := Vector2(88, 10)

var bench := Bench.load_reference()
var page: int = SINGLES
var ids := Bench.ids()
var partners: Array[String] = [""]   ## lignes du tableau des paires
var ranking := Bench.trios()   ## du meilleur au moins bon
var row := 0
var col := 1
var watching := false
var tour := false              ## enchaîne toutes les oppositions
var speed := 0
var sim: MatchSim
var _bots: Array = []
var _pair: Array[String] = ["", ""]    ## opposition regardée : la ligne, puis son rival
var _sides: Array[String] = ["", ""]   ## la même, par joueur
var _seen := 0
var _tally := [0, 0]
var _end := 0
var _view: GameView
var _top := Node2D.new()
var _backdrop := Backdrop.new()


func _ready() -> void:
	partners.append_array(Mods.of_type("joueur"))
	_rank()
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
				_tally[sim.winner if _sides[0] == _pair[0] else 1 - sim.winner] += 1
			_end = 60
	_view.advance(delta * rate)


func _rank() -> void:
	var rate := {}
	for combo in ranking:
		rate[combo] = bench.overall(combo, ranking)
	ranking.sort_custom(func(a: String, b: String) -> bool: return rate[a] > rate[b])


## Lignes et colonnes du tableau affiché.
func _grid() -> Vector2i:
	match page:
		SINGLES: return Vector2i(ids.size(), ids.size())
		DUOS: return Vector2i(ids.size() - 1, partners.size())
	return Vector2i(ceili(float(ranking.size()) / LIST_ROWS), LIST_ROWS)


## Pas de duel d'un bonus contre lui-même.
func _playable() -> bool:
	return page != SINGLES or row != col


## L'opposition choisie. Un trio joue contre un autre, tiré au sort.
func _chosen() -> Array[String]:
	match page:
		SINGLES: return [ids[row], ids[col]]
		DUOS: return [Bench.combine(partners[row], ids[col + 1]), ""]
	var at := col * LIST_ROWS + row
	return [ranking[at], ranking[(at + 1 + randi() % (ranking.size() - 1)) % ranking.size()]]


func _watch() -> void:
	watching = true
	_backdrop.visible = false
	_choose()


func _choose() -> void:
	_tally = [0, 0]
	_pair = _chosen()
	_duel()


func _duel() -> void:
	_seen += 1
	_sides = _pair.duplicate()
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
	_view.setup(sim, _sides.map(func(combo: String) -> Dictionary:
		var k := _pair.find(combo)
		return {"skin": SkinLib.ids()[k], "couleur": k}))


func _next() -> void:
	if tour:
		_step(1, 0)
		if col == 0:
			_step(0, 1)
		_choose()
	else:
		_duel()


## Déplace le choix, en sautant les cases sans duel.
func _step(dx: int, dy: int) -> void:
	var size := _grid()
	col = posmod(col + dx, size.x)
	row = posmod(row + dy, size.y)
	if not _playable():
		_step(dx if dy == 0 else 0, dy)


func _stop() -> void:
	watching = false
	tour = false
	_view.queue_free()
	_view = null
	_rank()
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
		var dx := int(mask & Intent.RIGHT != 0) - int(mask & Intent.LEFT != 0)
		var dy := int(mask & Intent.DOWN != 0) - int(mask & Intent.UP != 0)
		if dx != 0 or dy != 0:
			_step(dx, dy if dx == 0 else 0)
		Sound.play("menu")


func on_extra() -> void:
	if watching:
		return
	page = (page + 1) % TITLES.size()
	row = 0
	col = 1 if page == SINGLES else 0
	Sound.play("menu")


func on_pause() -> void:
	Sound.play("retour")
	if watching:
		_stop()
	else:
		main.go(TestScreen.new())


func _icons(at: Vector2, combo: String, big := false) -> void:
	var parts := Bench.parts(combo)
	if parts.is_empty():
		_top.draw_arc(at, 7.0 if big else 4.0, 0, TAU, 16, UI.DIM, 1.0)
	for k in parts.size():
		var p := at + Vector2((k - (parts.size() - 1) * 0.5) * (22.0 if big else 11.0), 0)
		if big:
			Icons.medal(_top, p, parts[k])
		elif parts.size() > 1:
			Icons.mini(_top, p, parts[k])
		else:
			Icons.small(_top, p, parts[k])


func _draw_top() -> void:
	if watching:
		_draw_duel()
		return
	_top.draw_rect(Rect2(0, 0, Arena.W, Arena.H), Color(0.04, 0.03, 0.1, 0.6))
	UI.text(_top, Vector2(192, 17), TITLES[page], 13, UI.GOLD, 0)
	match page:
		SINGLES: _draw_singles()
		DUOS: _draw_duos()
		TRIOS: _draw_trios()
	UI.text(_top, Vector2(192, 211), "Flèches : choisir      Tab / stick droit : autre tableau      Saut : regarder      Dash : tout enchaîner      Protection : retour", 6, UI.DIM, 0)


func _draw_duel() -> void:
	for i in 2:
		var x: float = [100.0, 284.0][i]
		_icons(Vector2(x, 26), _pair[i], true)
		UI.text(_top, Vector2([170, 214][i], 31), str(_tally[i]), 14, SkinLib.COLORS[i], 0)
	var line := "%s contre %s" % [Bench.label(_pair[0]), Bench.label(_pair[1])]
	if bench.duels(_pair[0], _pair[1]) > 0:
		line += " : %d %% sur %d duels" % [roundi(bench.rate(_pair[0], _pair[1]) * 100), bench.duels(_pair[0], _pair[1])]
	UI.text(_top, Vector2(192, 206), line, 7, UI.GOLD, 0)
	UI.text(_top, Vector2(192, 214), "‹ › : vitesse ×%d      Saut : duel suivant      Protection : tableau%s" % [SPEEDS[speed], "      Tournée complète" if tour else ""], 6, UI.INK, 0)


func _cell(at: Vector2i, text: String, tone: Color) -> void:
	var box := Rect2(ORIGIN + Vector2(at) * CELL, CELL - Vector2.ONE)
	_top.draw_rect(box, tone)
	UI.text(_top, box.get_center() + Vector2(0, 3), text, 7, UI.INK, 0)


func _headers(cols: Array[String], rows: Array[String], alone: String) -> void:
	for j in cols.size():
		_icons(ORIGIN + Vector2((j + 0.5) * CELL.x, -10), cols[j])
	for i in rows.size():
		var y := ORIGIN.y + (i + 0.5) * CELL.y
		_icons(Vector2(ORIGIN.x - 9, y), rows[i])
		UI.text(_top, Vector2(ORIGIN.x - 18, y + 3), alone if rows[i] == "" else Bench.label(rows[i]), 7, UI.INK if i == row else UI.DIM, 1)
	_top.draw_rect(Rect2(ORIGIN + Vector2(col, row) * CELL - Vector2.ONE, CELL + Vector2.ONE), UI.INK, false, 1.0)


func _draw_singles() -> void:
	var right := ORIGIN.x + ids.size() * CELL.x + 26
	for i in ids.size():
		for j in ids.size():
			var r := bench.rate(ids[i], ids[j]) if i != j else -1.0
			_cell(Vector2i(j, i), "" if r < 0.0 else str(roundi(r * 100)), _heat(r - 0.5 if r >= 0.0 else NAN))
		var all := bench.overall(ids[i])
		if all >= 0.0:
			UI.text(_top, Vector2(right, ORIGIN.y + (i + 0.5) * CELL.y + 3), "%d %%" % roundi(all * 100), 8, UI.GOLD, 1)
	UI.text(_top, Vector2(right, ORIGIN.y - 7), "moy.", 6, UI.DIM, 1)
	_headers(ids, ids, "Sans bonus")
	UI.text(_top, Vector2(192, 200), "%s contre %s : %d duels. Une ligne donne les victoires de son bonus, en %%." % [Bench.label(ids[row]), Bench.label(ids[col]), bench.duels(ids[row], ids[col])], 7, UI.INK, 0)


func _draw_duos() -> void:
	var cols := ids.slice(1)
	for i in partners.size():
		for j in cols.size():
			var r := bench.rate(Bench.combine(partners[i], cols[j]), "")
			_cell(Vector2i(j, i), "" if r < 0.0 else str(roundi(r * 100)), _heat(bench.synergy(partners[i], cols[j]) * 2.0 if partners[i] != "" else NAN))
	_headers(cols, partners, "Seul")
	var combo := Bench.combine(partners[row], cols[col])
	var gain := bench.synergy(partners[row], cols[col]) * 100.0
	UI.text(_top, Vector2(192, 150), "%s : %d %% de victoires" % [Bench.label(combo), roundi(maxf(bench.rate(combo, ""), 0.0) * 100)], 9, UI.GOLD, 0)
	if partners[row] != "" and not is_nan(gain):
		UI.text(_top, Vector2(192, 164), "%d point%s de %s que la somme des deux bonus" % [absi(roundi(gain)), "" if absi(roundi(gain)) < 2 else "s", "plus" if gain >= 0.0 else "moins"], 8, UI.INK, 0)
	UI.text(_top, Vector2(192, 190), "Bleu : les deux bonus se renforcent. Orange : ils se gênent.", 7, UI.DIM, 0)


func _draw_trios() -> void:
	for k in ranking.size():
		var at := Vector2(20, 30) + Vector2(k / LIST_ROWS, k % LIST_ROWS) * LIST_CELL
		var r := bench.overall(ranking[k], ranking)
		_top.draw_rect(Rect2(at, LIST_CELL - Vector2(4, 1)), _heat(r - 0.5 if r >= 0.0 else NAN))
		_icons(at + Vector2(22, 4.5), ranking[k])
		if r >= 0.0:
			UI.text(_top, at + Vector2(LIST_CELL.x - 9, 7), "%d %%" % roundi(r * 100), 7, UI.INK, 1)
		if k == col * LIST_ROWS + row:
			_top.draw_rect(Rect2(at - Vector2.ONE, LIST_CELL - Vector2(2, -1)), UI.INK, false, 1.0)
	UI.text(_top, Vector2(192, 196), Bench.label(ranking[col * LIST_ROWS + row]), 9, UI.GOLD, 0)


## Bleu : mieux que l'équilibre. Orange : moins bien. Sombre : équilibré.
func _heat(gap: float) -> Color:
	if is_nan(gap):
		return Color(1, 1, 1, 0.04)
	var c := Color("2f7fb8") if gap > 0.0 else Color("b8602f")
	return Color("231d3d").lerp(c, minf(1.0, absf(gap) * 3.0))
