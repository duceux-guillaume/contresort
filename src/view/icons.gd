class_name Icons
## Icônes des sorts, des modificateurs et des badges, dessinées dans icones/*.aseprite : une image par icône, son nom en étiquette.
## Le contour sombre est ajouté ici.

const DRAWINGS := {
	"sorts": "res://icones/sorts.aseprite",     ## 11×11
	"badges": "res://icones/badges.aseprite",   ## 11×11
	"mini": "res://icones/mini.aseprite",       ## 7×7, au-dessus des têtes, pour ne pas cacher l'action
}
const SPELL_COLORS := {"keravnos": "ffd76a", "othisi": "e6c8ff", "pagos": "8fe0ff", "aspida": "8fb8ff", "nemesis": "ffffff"}

static var _cache := {}
static var _files := {}


static func drawings(sheet: String) -> AsepriteFile:
	if not _files.has(sheet):
		_files[sheet] = AsepriteFile.open(DRAWINGS[sheet])
	return _files[sheet]


static func color(id: String) -> Color:
	if Badges.ALL.has(id):
		return Badges.color(id)
	return Color(SPELL_COLORS[id]) if SPELL_COLORS.has(id) else Mods.color(id)


## Version réduite (9×9 avec son contour).
static func mini(ci: CanvasItem, pos: Vector2, id: String, scale := 1.0, alpha := 1.0) -> void:
	_draw(ci, pos, id, false, scale, alpha, true)


## Dessin seul, avec un contour sombre (13×13).
static func small(ci: CanvasItem, pos: Vector2, id: String, scale := 1.0, alpha := 1.0) -> void:
	_draw(ci, pos, id, false, scale, alpha)


## Dessin dans un médaillon cerclé (21×21).
static func medal(ci: CanvasItem, pos: Vector2, id: String, scale := 1.0, alpha := 1.0) -> void:
	_draw(ci, pos, id, true, scale, alpha)


static func _draw(ci: CanvasItem, pos: Vector2, id: String, framed: bool, scale: float, alpha: float, tiny := false) -> void:
	var key := id + ("*" if framed else "") + ("-" if tiny else "")
	if not _cache.has(key):
		_cache[key] = ImageTexture.create_from_image(_image(id, framed, tiny))
	var size := Vector2((_cache[key] as Texture2D).get_size()) * scale
	ci.draw_texture_rect(_cache[key], Rect2(pos - size * 0.5, size), false, Color(1, 1, 1, alpha))


static func _image(id: String, framed: bool, tiny := false) -> Image:
	var art := drawings("mini" if tiny else ("badges" if Badges.ALL.has(id) else "sorts")).picture(id)
	var c := color(id)
	var side := art.get_width()
	var n := 21 if framed else side + 2
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	if framed:
		for y in n:
			for x in n:
				var d := Vector2(x - 10, y - 10).length()
				if d <= 10.4:
					var shade := c.lightened(0.35) if y < 7 else (c.darkened(0.45) if y > 13 else c)
					img.set_pixel(x, y, SkinLib.OUTLINE if d > 9.5 else (shade if d > 8.4 else Color("1a1533").lerp(c.darkened(0.6), 0.35)))
	var o := (n - side) / 2
	for y in side:
		for x in side:
			if art.get_pixel(x, y).a == 0.0:
				continue
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var q := Vector2i(x, y) + d
				if not Rect2i(0, 0, side, side).has_point(q) or art.get_pixelv(q).a == 0.0:
					img.set_pixel(o + q.x, o + q.y, SkinLib.OUTLINE)
	img.blend_rect(art, Rect2i(0, 0, side, side), Vector2i(o, o))
	return img
