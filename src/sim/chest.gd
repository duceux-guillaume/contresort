class_name Chest extends RefCounted
## Coffre posé au sol. On l'ouvre en le touchant.

const WIDTH := 12
const HEIGHT := 9

var pos := Vector2.ZERO    ## milieu du bas
var bonus := ""


func _init(cell: Vector2i, p_bonus: String) -> void:
	pos = Vector2((cell.x + 0.5) * Arena.TILE, (cell.y + 1) * Arena.TILE)
	bonus = p_bonus


func touches(w: Wizard) -> bool:
	var d := Arena.delta(pos - Vector2(0, HEIGHT * 0.5), w.center())
	return absf(d.x) < (WIDTH + Wizard.WIDTH) * 0.5 and absf(d.y) < (HEIGHT + Wizard.HEIGHT) * 0.5
