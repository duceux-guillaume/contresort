class_name RulesScreen extends MenuScreen
## Règles de la partie, entre le choix des personnages et le combat.

const AIM := ["aucune", "légère", "normale", "forte"]
const RULES := {"dernier": "Dernier debout", "melee": "Mêlée", "equipes": "Équipes"}
const LABELS := {"regle": "Mode", "points": "Manches à gagner", "cible": "Éliminations", "coffres": "Coffres", "arenes": "Arènes spéciales",
	"visee": "Aide à la visée", "tir_allie": "Tir allié", "vol_sort": "Vol de sort entre alliés", "reanimer": "Relever un allié"}

var mode := "versus"
var picker: ModPicker


func _init(p_mode := "versus") -> void:
	mode = p_mode


func _ready() -> void:
	super()
	title = "RÈGLES"
	_fill()


## Les lignes dépendent du mode choisi.
func _fill() -> void:
	items = [["Choisir les équipes" if teams_on() else "Commencer", start]]
	for key in rows():
		items.append([key, adjust.bind(1)])
	items.append(["Modificateurs", _pick])


func teams_on() -> bool:
	return mode == "versus" and main.lobby_options.regle == "equipes"


## Réglages utiles pour cette partie : ceux entre alliés n'apparaissent que s'il y a des alliés.
func rows() -> Array[String]:
	var o: Dictionary = main.lobby_options
	var out: Array[String] = []
	if mode == "versus":
		out.append("regle")
		out.append("cible" if o.regle == "melee" else "points")
	out.append_array(["coffres", "arenes", "visee"])
	if main.lobby_players.size() > 1 if mode == "survie" else teams_on():
		out.append_array(["tir_allie", "vol_sort", "reanimer"])
	return out


func value(key: String) -> String:
	var v: Variant = main.lobby_options[key]
	if key == "regle":
		return RULES[v]
	if key == "visee":
		return AIM[v]
	return ("oui" if v else "non") if v is bool else str(v)


func adjust(step: int) -> void:
	var key: String = items[index][0]
	var o: Dictionary = main.lobby_options
	if not LABELS.has(key):
		return
	if key == "regle":
		o.regle = RULES.keys()[posmod(RULES.keys().find(o.regle) + step, RULES.size())]
		_fill()
	elif key == "visee":
		o.visee = posmod(o.visee + step, AIM.size())
	elif o[key] is bool:
		o[key] = not o[key]
	else:
		o[key] = clampi(o[key] + step, 1, 30 if key == "cible" else 10)
	Sound.play("menu")


func start() -> void:
	if teams_on():
		main.go(TeamScreen.new())
	else:
		launch(main, mode)


static func launch(m: Main, p_mode: String) -> void:
	var o: Dictionary = m.lobby_options
	m.go(GameScreen.new(m.lobby_players, o.cible if p_mode == "versus" and o.regle == "melee" else o.points, m.take_seed(),
		LobbyScreen.options_for(p_mode, o, m.lobby_players)))


func _process(_delta: float) -> void:
	ArenaGen.prepare(hash([main.next_seed, 1]), main.lobby_options.arenes, 6000)


func _pick() -> void:
	picker = ModPicker.new(main.lobby_options.sans, func() -> void:
		picker.queue_free()
		picker = null
		queue_redraw())
	add_child(picker)
	queue_redraw()


func on_press(device: String, mask: int) -> void:
	if picker:
		picker.on_press(device, mask)
	else:
		super(device, mask)


func back() -> void:
	if picker:
		picker.close()
	else:
		main.go(LobbyScreen.new(mode))


func _draw() -> void:
	if picker:
		return
	UI.text(self, Vector2(192, 34), title, 20, UI.GOLD, 0)
	for i in items.size():
		var key: String = items[i][0]
		var y := 62 + i * 15 + (6 if i > 0 else 0)
		var c := UI.INK if i == index else UI.DIM
		if i == 0:
			UI.text(self, Vector2(192, y), ("›  %s  ‹" if i == index else "%s") % key, 13, UI.GOLD if i == index else UI.DIM, 0)
			continue
		var v := value(key) if LABELS.has(key) else "%d / %d" % [Mods.ALL.size() - main.lobby_options.sans.size(), Mods.ALL.size()]
		UI.text(self, Vector2(92, y), LABELS.get(key, key), 10, c)
		UI.text(self, Vector2(282, y), ("‹ %s ›" if i == index and LABELS.has(key) else "%s") % v, 10, c, 0)
