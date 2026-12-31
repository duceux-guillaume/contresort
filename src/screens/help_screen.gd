class_name HelpScreen extends Screen
## Commandes, sorts, bonus et arènes. S'ouvre depuis le titre ou la pause : on revient d'où l'on vient.

const PAGES := ["COMMANDES", "SORTS", "BONUS DES COFFRES", "ARÈNES", "MODES DE JEU"]
const CONTROLS := [
	["", "Clavier 1", "Clavier 2", "Manette"],
	["Bouger, viser", "ZQSD", "Flèches", "Stick / croix"],
	["Sauter", "Espace", "Pavé 0", "A"],
	["Sort", "J", "Pavé 1", "X"],
	["Protection", "K", "Pavé 2", "B"],
	["Dash", "L", "Pavé 3", "Y, gâchette"],
	["Pause", "Échap, P", "Échap, P", "Start"],
	["Capture d'écran", "F9", "F9", "Select"],
]
const MOVES := [
	["Bas", "se baisser : les tirs droits passent au-dessus"],
	["Bas + dash", "glissade ; en l'air, plongeon qui écrase"],
	["Contre un mur", "sauter à nouveau ; près d'un coin, on s'y accroche"],
	["Dash", "traverse les sorts et les sorciers sans protection"],
]
const SPELLS := [
	["keravnos", "Keravnos", ["Le sort mortel, quand la baguette brille.", "Il se recharge avec le temps, ou d'un coup", "dès qu'un sort faible touche."]],
	["othisi", "Othisi", ["Baguette éteinte, cible au sol :", "projetée. Un mur ou une chute l'assomme."]],
	["pagos", "Pagos", ["Baguette éteinte, cible en l'air : gelée.", "Le moindre contact brise la statue."]],
	["aspida", "Aspida", ["La protection arrête un sort de près ou de loin,", "un dash ou un écrasement."]],
	["nemesis", "Nemesis", ["Protection au dernier instant : le sort repart", "plus vite, et ta baguette est prête."]],
]
const TILES := [
	[Arena.ICE, "Glace", "on y glisse"], [Arena.FRAGILE, "Dalle", "cède sous les pas, puis revient"], [Arena.SPRING, "Auvent", "renvoie très haut"],
]

const MODES := [
	["Dernier debout", "Le dernier sorcier en vie gagne la manche."],
	["Mêlée", "On revient sans cesse. Le premier au nombre d'éliminations gagne. Se tuer soi-même en retire une."],
	["Équipes", "Soleil contre Lune : la dernière équipe debout gagne la manche."],
	["Survie", "Des vagues sans fin, de 1 à 4 joueurs. Toutes les 5 vagues, un Archimage."],
	["Relever un allié", "En survie et en équipes : reste à côté de lui, le temps qu'il lévite et reprenne vie."],
	["Entre alliés", "Les sorts blessent, pas les écrasements. Bouscule un allié pour lui prendre son sort de coffre."],
]

var page := 0
var on_close: Callable        ## vide : retour au titre
var _backdrop := Backdrop.new()
var _tiles := ArenaView.new()


func _init(p_on_close := Callable()) -> void:
	on_close = p_on_close


func _ready() -> void:
	add_child(_backdrop)
	_backdrop.setup(4)
	_backdrop.show_behind_parent = true
	# Les vraies tuiles du jeu, posées dans une petite arène vide.
	var a := Arena.new()
	for i in TILES.size():
		for k in 3:
			a.set_cell(3 + i * 10 + k, 13, true)
			a.set_kind(3 + i * 10 + k, 13, TILES[i][0])
	_tiles.setup(a)
	add_child(_tiles)


func _process(delta: float) -> void:
	_tiles.visible = page == 3
	_tiles.advance(delta)


func on_press(_device: String, mask: int) -> void:
	if mask & Intent.PROTECT:
		on_pause()
		return
	if mask & (Intent.LEFT | Intent.RIGHT | Intent.JUMP):
		page = posmod(page + (-1 if mask & Intent.LEFT else 1), PAGES.size())
		Sound.play("menu")
	queue_redraw()


func on_pause() -> void:
	Sound.play("retour")
	if on_close.is_valid():
		on_close.call()
	else:
		main.go(TitleScreen.new())


func _draw() -> void:
	draw_rect(Rect2(0, 0, Arena.W, Arena.H), Color(0.04, 0.03, 0.1, 0.6))
	UI.text(self, Vector2(192, 24), "‹  %s  ›" % PAGES[page], 16, UI.GOLD, 0)
	for i in PAGES.size():
		draw_rect(Rect2(192 + (i - PAGES.size() * 0.5) * 10 + 3, 30, 4, 2), UI.GOLD if i == page else UI.DIM)
	match page:
		0: _controls()
		1: _spells()
		2:
			UI.text(self, Vector2(100, 48), "Tes 3 prochains Keravnos", 9, UI.GOLD, 0)
			UI.text(self, Vector2(286, 48), "Ton sorcier", 9, UI.GOLD, 0)
			UI.text(self, Vector2(192, 201), "Un sort faible ou Seismos fait perdre ceux du sorcier. Trois bonus au plus : le plus ancien s'en va.", 7, UI.INK, 0)
			_mods("sort", 14, 66, 26)
			_mods("joueur", 200, 66, 26)
		3:
			for i in 5:
				var id: String = Mods.of_type("arene")[i]
				_mod(id, Vector2(24 + (i % 2) * 186, 52 + (i / 2) * 26))
			for i in TILES.size():
				UI.text(self, Vector2(54 + i * 120, 182), TILES[i][1], 9, UI.INK, 0)
				UI.text(self, Vector2(54 + i * 120, 192), TILES[i][2], 6, UI.DIM, 0)
		4:
			for i in MODES.size():
				UI.text(self, Vector2(24, 60 + i * 24), MODES[i][0], 9, UI.GOLD)
				UI.text(self, Vector2(24, 70 + i * 24), MODES[i][1], 7)
	UI.text(self, Vector2(192, 212), "‹ › : page      Protection : retour", 6, UI.DIM, 0)


func _controls() -> void:
	for y in CONTROLS.size():
		for x in 4:
			UI.text(self, Vector2([24, 150, 238, 330][x], 50 + y * 13), CONTROLS[y][x], 8, UI.GOLD if y == 0 or x == 0 else UI.INK, -1 if x == 0 else 0)
	draw_line(Vector2(24, 140), Vector2(360, 140), Color(UI.DIM, 0.5), 1.0)
	for i in MOVES.size():
		UI.text(self, Vector2(24, 155 + i * 13), MOVES[i][0], 8, UI.GOLD)
		UI.text(self, Vector2(108, 155 + i * 13), MOVES[i][1], 8)


func _spells() -> void:
	for i in SPELLS.size():
		var y := 54 + i * 32
		Icons.medal(self, Vector2(40, y), SPELLS[i][0], 1.2)
		UI.text(self, Vector2(62, y + 3), SPELLS[i][1], 11, Icons.color(SPELLS[i][0]))
		var lines: Array = SPELLS[i][2]
		for k in lines.size():
			UI.text(self, Vector2(134, y + 3 + (k - (lines.size() - 1) * 0.5) * 9), lines[k], 8)


func _mods(kind: String, x: float, y: float, step: float) -> void:
	var ids := Mods.of_type(kind)
	for i in ids.size():
		_mod(ids[i], Vector2(x + 12, y + i * step))


func _mod(id: String, at: Vector2) -> void:
	Icons.medal(self, at, id)
	UI.text(self, at + Vector2(16, 0), Mods.ALL[id].nom, 9, Mods.color(id))
	UI.text(self, at + Vector2(16, 9), Mods.ALL[id].texte, 6)
