class_name MenuScreen extends Screen
## Menu vertical : haut/bas, saut pour valider, protection pour revenir.

var title := ""
var items: Array = []     ## [[texte, action], ...]
var index := 0
var _backdrop := Backdrop.new()


func _ready() -> void:
	add_child(_backdrop)
	_backdrop.setup(4)
	_backdrop.show_behind_parent = true


func on_press(_device: String, mask: int) -> void:
	if mask & Intent.PROTECT:
		Sound.play("retour")
		back()
		return
	if items.is_empty():
		return
	if mask & Intent.UP:
		index = posmod(index - 1, items.size())
	if mask & Intent.DOWN:
		index = posmod(index + 1, items.size())
	if mask & (Intent.UP | Intent.DOWN):
		Sound.play("menu")
	if mask & (Intent.LEFT | Intent.RIGHT):
		adjust(1 if mask & Intent.RIGHT else -1)
	if mask & (Intent.JUMP | Intent.SPELL):
		Sound.play("valider")
		(items[index][1] as Callable).call()
	queue_redraw()


## Gauche / droite sur la ligne choisie.
func adjust(_step: int) -> void:
	pass


func on_pause() -> void:
	back()


func back() -> void:
	pass


func _draw() -> void:
	UI.text(self, Vector2(192, 62), title, 34 if items.size() < 6 else 20, UI.GOLD, 0)
	var first := clampi(index - 4, 0, maxi(0, items.size() - 8))
	for i in range(first, mini(first + 8, items.size())):
		var y := 108 + (i - first) * 13
		UI.text(self, Vector2(192, y), ("›  %s  ‹" if i == index else "%s") % items[i][0], 11, UI.INK if i == index else UI.DIM, 0)
	UI.text(self, Vector2(192, 212), "Valider : Espace / A      Retour : K / B      Plein écran : F11", 6, UI.DIM, 0)
