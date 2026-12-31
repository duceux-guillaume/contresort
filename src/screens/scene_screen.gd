class_name SceneScreen extends Screen
## Effets et décors : chaque modificateur, effet, tuile, décor ou arène, joué en boucle par le vrai jeu,
## avec zoom, pause, image par image et repères. Les scènes sont dans Scenes.

const SPEEDS := [0.1, 0.25, 0.5, 1.0, 2.0]
const SKIES := ["violet", "bleu", "rouge"]
const ROWS := ["Catégorie", "Élément", "Lecture", "Image", "Vitesse", "Zoom", "Horizontal", "Vertical", "Repères", "Matériau", "Ciel", "Décors", "Mage", "Son", "Retour"]
const PANEL := 132.0

var row := 0
var kind := 0
var item := 0
var playing := true
var speed := 3
var zoom := 2
var pan := Vector2i.ZERO       ## en cases
var marks := false
var material_no := -1          ## -1 : celui de l'arène
var sky := -1
var props := false             ## habiller le lieu de décors
var mage := true
var sound := false
var panel := true

var sim: MatchSim
var tick := 0
var view: GameView
var _list: Array[Dictionary] = []
var _debt := 0.0
var _seen: Array[Dictionary] = []   # derniers événements situés : {nom, pos, t}
var _over := Node2D.new()


func _ready() -> void:
	_over.draw.connect(_draw_over)
	add_child(_over)
	_open_kind()


func _exit_tree() -> void:
	randomize()   # les scènes figent le hasard, pour se répéter à l'identique


func scene() -> Dictionary:
	return _list[item]


func _open_kind() -> void:
	_list = Scenes.all(Scenes.KINDS[kind])
	item = 0
	zoom = Scenes.ZOOMS[kind]
	pan = Vector2i.ZERO
	props = Scenes.KINDS[kind] == "Arènes"
	_open()


func _open() -> void:
	if view:
		view.queue_free()
	view = GameView.new()
	add_child(view)
	move_child(view, 0)
	sim = Scenes.build(scene(), mage)
	var ids := SkinLib.ids()
	view.setup(sim, range(sim.players).map(func(i: int) -> Dictionary: return {"skin": ids[i % ids.size()], "couleur": i}))
	restart()


func restart() -> void:
	seed(7)
	sim = Scenes.build(scene(), mage)
	tick = 0
	_seen.clear()
	view.sim = sim
	view.mute = not sound
	view.reset()
	_dress()
	view.advance(0.0)
	_frame_view()


func look() -> int:
	return absi(hash([scene().get("graine", 0), 1]))


func material_shown() -> int:
	return material_no if material_no >= 0 else (look() / 7 % ArenaView.STYLES.size() if scene().has("graine") else 0)


func sky_shown() -> int:
	return sky if sky >= 0 else (look() % SKIES.size() if scene().has("graine") else 0)


func _dress() -> void:
	# Le ciel dépend du reste de la division de la graine par le nombre de ciels.
	view.dress(material_shown(), look() / SKIES.size() * SKIES.size() + sky_shown(), look() if props else -1, scene().get("decors", []))


func center() -> Vector2:
	return Vector2(PANEL + (Arena.W - PANEL) * 0.5, 104) if panel and zoom > 1 else Arena.SIZE * 0.5


func _frame_view() -> void:
	var focus: Vector2 = (Arena.SIZE * 0.5 if zoom == 1 else Scenes.FOCUS[kind]) + Vector2(pan) * Arena.TILE
	view.scale = Vector2.ONE * zoom
	view.position = (center() - focus * zoom).round()
	view.show_hitboxes = marks
	_over.queue_redraw()


func _physics_process(_delta: float) -> void:
	if playing:
		_debt += SPEEDS[speed] * sim.time_rate()
		while _debt >= 1.0:
			_debt -= 1.0
			advance()
	if scene().has("graine"):   # la suivante se prépare pendant qu'on regarde celle-ci
		ArenaGen.prepare(_list[(item + 1) % _list.size()].graine, true, 6000)
	_over.queue_redraw()


## Un tick de la scène, qui reprend au début une fois finie.
func advance() -> void:
	if tick >= scene().duree:
		restart()
	Scenes.step(scene(), sim, tick, mage)
	tick += 1
	for e in sim.events:
		if e.has("pos"):
			_seen.append({"nom": e.e, "pos": e.pos, "t": tick})
	_seen = _seen.filter(func(s: Dictionary) -> bool: return tick - s.t < 45)
	view.consume()
	view.advance(1.0 / 60.0)


## Image par image. En arrière, la scène est rejouée depuis le début : elle est toujours la même.
func jump_to(n: int) -> void:
	playing = false
	var goal := posmod(n, scene().duree + 1)
	if goal < tick:
		restart()
	view.mute = true
	while tick < goal:
		advance()
	view.mute = not sound


func on_press(_device: String, mask: int) -> void:
	if mask & Intent.PROTECT:
		on_pause()
		return
	if mask & Intent.UP:
		row = posmod(row - 1, ROWS.size())
	if mask & Intent.DOWN:
		row = posmod(row + 1, ROWS.size())
	if mask & Intent.SPELL:
		playing = not playing
	if mask & Intent.DASH:
		jump_to(tick + 1)
	var d := int(mask & (Intent.RIGHT | Intent.JUMP) != 0) - int(mask & Intent.LEFT != 0)
	if d != 0:
		change(ROWS[row], d)


func change(what: String, d: int) -> void:
	match what:
		"Catégorie":
			kind = posmod(kind + d, Scenes.KINDS.size())
			_open_kind()
		"Élément":
			item = posmod(item + d, _list.size())
			_open()
		"Lecture":
			playing = not playing
		"Image":
			jump_to(tick + d)
		"Vitesse":
			speed = clampi(speed + d, 0, SPEEDS.size() - 1)
		"Zoom":
			zoom = clampi(zoom + d, 1, 6)
		"Horizontal":
			pan.x = clampi(pan.x + d, -16, 16)
		"Vertical":
			pan.y = clampi(pan.y + d, -9, 9)
		"Repères":
			marks = not marks
		"Matériau":
			material_no = posmod(material_no + 1 + d, ArenaView.STYLES.size() + 1) - 1
			_dress()
		"Ciel":
			sky = posmod(sky + 1 + d, SKIES.size() + 1) - 1
			_dress()
		"Décors":
			props = not props
			_dress()
		"Mage":
			mage = not mage
			_open()
		"Son":
			sound = not sound
			view.mute = not sound
		"Retour":
			on_pause()
			return
	view.advance(0.0)
	_frame_view()


func on_pause() -> void:
	main.go(TestScreen.new())


## Cache ou montre le panneau.
func on_extra() -> void:
	panel = not panel
	_frame_view()


func _value(what: String) -> String:
	match what:
		"Catégorie": return Scenes.KINDS[kind]
		"Élément": return "%d / %d" % [item + 1, _list.size()]
		"Lecture": return "en cours" if playing else "pause"
		"Image": return "%d / %d" % [tick, scene().duree]
		"Vitesse": return "×%s" % SPEEDS[speed]
		"Zoom": return "×%d" % zoom
		"Horizontal": return "%+d" % pan.x if pan.x else "0"
		"Vertical": return "%+d" % pan.y if pan.y else "0"
		"Repères": return "visibles" if marks else "cachés"
		"Matériau": return ArenaView.STYLES[material_shown()].motif + (" (auto)" if material_no < 0 else "")
		"Ciel": return SKIES[sky_shown()] + (" (auto)" if sky < 0 else "")
		"Décors": return "oui" if props else "non"
		"Mage": return "présent" if mage else "absent"
		"Son": return "oui" if sound else "non"
	return ""


func _draw() -> void:
	draw_rect(Rect2(0, 0, Arena.W, Arena.H), Color("16132a"))


func _on_screen(p: Vector2) -> Vector2:
	return view.position + p * zoom


func _draw_marks() -> void:
	for x in Arena.COLS + 1:
		_over.draw_line(_on_screen(Vector2(x * 12, 0)), _on_screen(Vector2(x * 12, Arena.H)), Color(1, 1, 1, 0.12), 1.0)
	for y in Arena.ROWS + 1:
		_over.draw_line(_on_screen(Vector2(0, y * 12)), _on_screen(Vector2(Arena.W, y * 12)), Color(1, 1, 1, 0.12), 1.0)
	for p in view.anchors():
		_cross(_on_screen(p), Color.CYAN)
	for w in sim.wizards:
		_cross(_on_screen(w.foot()), Color.LIME)
	for i in _seen.size():
		var at := _on_screen(_seen[i].pos)
		var fade: float = 1.0 - (tick - _seen[i].t) / 45.0
		_cross(at, Color(1.0, 0.4, 0.9, fade))
		UI.text(_over, at + Vector2(6, -4 - i % 4 * 8), "%s  %d, %d" % [_seen[i].nom, _seen[i].pos.x, _seen[i].pos.y], 7, Color(1.0, 0.7, 0.95, fade))


func _cross(at: Vector2, c: Color) -> void:
	_over.draw_line(at - Vector2(4, 0), at + Vector2(4, 0), c, 1.0)
	_over.draw_line(at - Vector2(0, 4), at + Vector2(0, 4), c, 1.0)


func _draw_over() -> void:
	if view == null:
		return
	if marks:
		_draw_marks()
	if not panel:
		return
	_over.draw_rect(Rect2(0, 0, PANEL, Arena.H), Color(UI.PANEL, 0.94))
	UI.text(_over, Vector2(10, 16), "EFFETS ET DÉCORS", 11, UI.GOLD)
	for i in ROWS.size():
		var y := 31 + i * 11
		var c := UI.INK if i == row else UI.DIM
		UI.text(_over, Vector2(6, y), ("› " if i == row else "") + ROWS[i], 7, c)
		var v := _value(ROWS[i])
		if v != "":
			UI.text(_over, Vector2(PANEL - 5, y), ("‹ %s ›" if i == row else "%s") % v, 7, c, 1)
	UI.text(_over, Vector2(6, 199), "Sort : pause   Dash : image suivante", 6, UI.DIM)
	UI.text(_over, Vector2(6, 208), "Tab / stick droit : cacher le panneau", 6, UI.DIM)
	var mid := PANEL + (Arena.W - PANEL) * 0.5
	UI.text(_over, Vector2(mid, 15), scene().nom, 11, UI.GOLD, 0)
	if scene().get("texte", "") != "":
		UI.text(_over, Vector2(mid, 26), scene().texte, 7, UI.INK, 0)
