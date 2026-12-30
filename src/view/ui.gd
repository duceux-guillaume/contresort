class_name UI
## Petits outils de dessin partagés par tous les écrans.

const INK := Color("f4efff")
const DIM := Color("8f88b5")
const GOLD := Color("ffd76a")
const PANEL := Color(0.07, 0.06, 0.15, 0.92)

const LABELS := {
	"clavier1": {Intent.JUMP: "Espace", Intent.SPELL: "J", Intent.PROTECT: "K", Intent.DASH: "L"},
	"clavier2": {Intent.JUMP: "Pavé 0", Intent.SPELL: "Pavé 1", Intent.PROTECT: "Pavé 2", Intent.DASH: "Pavé 3"},
	"manette": {Intent.JUMP: "A", Intent.SPELL: "X", Intent.PROTECT: "B", Intent.DASH: "Y"},
}

static var _glow: Texture2D


static func key(device: String, action: int) -> String:
	return LABELS["manette" if device.begins_with("manette") else device][action]


## align : -1 gauche, 0 centré sur pos, 1 droite.
static func text(ci: CanvasItem, pos: Vector2, s: String, size := 8, color := INK, align := -1) -> void:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	pos.x -= w * (align + 1) * 0.5
	ci.draw_string_outline(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(2, size / 4), Color(0.03, 0.02, 0.08, color.a))
	ci.draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


static func panel(ci: CanvasItem, r: Rect2, border := DIM) -> void:
	ci.draw_rect(r, PANEL)
	ci.draw_rect(r, border, false, 1.0)


static func glow_texture() -> Texture2D:
	if _glow == null:
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.4, Color(1, 1, 1, 0.3))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_glow = t
	return _glow


static func glow(ci: CanvasItem, pos: Vector2, radius: float, color: Color) -> void:
	ci.draw_texture_rect(glow_texture(), Rect2(pos - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, color)


## Petite icône 7×7 d'un modificateur, centrée sur pos.
static func icon(ci: CanvasItem, pos: Vector2, id: String, px := 1.0, alpha := 1.0) -> void:
	var c := Color(Mods.color(id), alpha)
	var o := pos - Vector2.ONE * 3.5 * px
	ci.draw_rect(Rect2(o - Vector2.ONE * px, Vector2.ONE * 9 * px), Color(0.04, 0.03, 0.1, 0.75 * alpha))
	for y in 7:
		var row: String = Mods.ALL[id].icone[y]
		for x in 7:
			if row[x] == "#":
				ci.draw_rect(Rect2(o + Vector2(x, y) * px, Vector2.ONE * px), c)


static func sprite(ci: CanvasItem, a: Dictionary, frame: int, foot: Vector2, facing := 1, scale := Vector2.ONE, tint := Color.WHITE) -> void:
	ci.draw_set_transform(foot, 0.0, Vector2(facing * scale.x, scale.y))
	ci.draw_texture_rect_region(a.texture, Rect2(-16, -30, 32, 32), Rect2(frame * 32, 0, 32, 32), tint)
	ci.draw_set_transform(Vector2.ZERO)
