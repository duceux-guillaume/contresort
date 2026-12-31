class_name BotsScreen extends MenuScreen
## Des bots jouent chaque mode : pour regarder, et vérifier que les règles tiennent.

const FIGHTS := [
	["Équipes, 2 contre 2", 4, 3, {"regle": "equipes", "equipes": [0, 0, 1, 1], "reanimer": true}],
	["Équipes, 2 contre 2, tir allié", 4, 3, {"regle": "equipes", "equipes": [0, 0, 1, 1], "reanimer": true, "tir_allie": true}],
	["Mêlée à 4", 4, 10, {"regle": "melee"}],
	["Dernier debout à 4", 4, 3, {}],
	["Survie, seul", 1, 1, {"mode": "survie"}],
	["Survie, à deux", 2, 1, {"mode": "survie"}],
]


func _ready() -> void:
	super()
	title = "COMBATS DE BOTS"
	for f: Array in FIGHTS:
		items.append([f[0], func() -> void: _watch(f[1], f[2], f[3])])
	items.append(["Retour", back])


func _watch(count: int, points: int, rules: Dictionary) -> void:
	var ids := SkinLib.ids()
	var players := range(count).map(func(i: int) -> Dictionary:
		return {"device": "robot", "skin": ids[(i * 3 + 1) % ids.size()], "couleur": i, "ready": true, "niveau": "difficile"})
	var game := GameScreen.new(players, points, main.take_seed(), rules.merged({"coffres": true, "arenes": true}))
	var m := main   # cet écran aura disparu à la fin du combat
	game.on_quit = func() -> void: m.go(BotsScreen.new())
	main.go(game)


func back() -> void:
	main.go(TestScreen.new())
