class_name SkinLib
## Charge les skins. Un skin = skins/<id>/skin.json + des images <couche>/<animation>.png.
## Chaque image est une bande horizontale de cases 32×32. Voir skins/LISEZMOI.md.

const FRAME := 32
const ROOT := "res://skins"
const DEFAULT := "apprenti"
const LAYERS := ["cape", "corps", "chapeau", "baguette"]
const ANIMS := ["repos", "course", "saut", "chute", "mur", "rebord", "baisse", "glissade", "dash", "dash_haut", "dash_bas", "mortel", "nuisance",
	"protection", "renvoi", "fige", "repousse", "mort", "victoire"]
const ANIM_LABELS := {"repos": "Repos", "course": "Course", "saut": "Saut", "chute": "Chute",
	"mur": "Glisse au mur", "dash": "Dash", "dash_haut": "Dash vers le haut", "dash_bas": "Plongeon",
	"rebord": "Accroché au rebord", "baisse": "Baissé", "glissade": "Dash baissé", "mortel": "Keravnos (mortel)", "nuisance": "Nuisance",
	"protection": "Aspida (protection)", "renvoi": "Nemesis (renvoi)", "fige": "Figé (Pagos)",
	"repousse": "Repoussé (Othisi)", "mort": "Mort", "victoire": "Victoire"}
const PLAYER_COLORS: Array[Color] = [Color("35d0e8"), Color("ff8a3c"), Color("b06cff"), Color("8be04e")]
const OUTLINE := Color("0b0a18")

static var _defs := {}
static var _anims := {}


static func ids() -> PackedStringArray:
	var out := PackedStringArray([DEFAULT])
	var dirs := DirAccess.get_directories_at(ROOT)
	dirs.sort()
	for d in dirs:
		if d != DEFAULT and FileAccess.file_exists("%s/%s/skin.json" % [ROOT, d]):
			out.append(d)
	return out


static func def(id: String) -> Dictionary:
	if not _defs.has(id):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("%s/%s/skin.json" % [ROOT, id]))
		if not d is Dictionary:
			push_warning("skin.json illisible : " + id)
			d = {}
		_defs[id] = d
	return _defs[id]


static func label(id: String) -> String:
	return def(id).get("nom", id)


static func effect_color(id: String, player: int) -> Color:
	var c: String = def(id).get("effet", "joueur")
	return PLAYER_COLORS[player] if c == "joueur" else Color(c)


static func reload() -> void:
	_defs.clear()
	_anims.clear()


## Change dès qu'un fichier de skin est modifié : sert au rechargement à chaud.
static func signature() -> int:
	var parts := []
	for id in ids():
		var base := "%s/%s" % [ROOT, id]
		parts.append(FileAccess.get_modified_time(base + "/skin.json"))
		for layer: String in LAYERS:
			var dir := base + "/" + layer
			if DirAccess.dir_exists_absolute(dir):
				for f in DirAccess.get_files_at(dir):
					if f.ends_with(".png"):
						parts.append([f, FileAccess.get_modified_time(dir + "/" + f)])
	return hash(parts)


## {texture, frames, fps, loop} pour ce skin, ce mouvement et cette couleur de joueur.
static func anim(id: String, move: String, player: int) -> Dictionary:
	var key := "%s/%s/%d" % [id, move, player]
	if not _anims.has(key):
		_anims[key] = _build(id, move, player)
	return _anims[key]


static func frame_at(a: Dictionary, seconds: float) -> int:
	var f := int(seconds * a.fps)
	return f % int(a.frames) if a.loop else mini(f, a.frames - 1)


## Remonte la chaîne des skins de base jusqu'à trouver l'image.
static func find_image(id: String, layer: String, move: String) -> String:
	var seen := {}
	while id != "" and not seen.has(id):
		seen[id] = true
		var p := "%s/%s/%s/%s.png" % [ROOT, id, layer, move]
		if FileAccess.file_exists(p):
			return p
		id = def(id).get("base", DEFAULT if id != DEFAULT else "")
	return ""


static func _setting(id: String, section: String, key: String, fallback: Variant) -> Variant:
	var seen := {}
	while id != "" and not seen.has(id):
		seen[id] = true
		var s: Dictionary = def(id).get(section, {})
		if s.has(key):
			return s[key]
		id = def(id).get("base", DEFAULT if id != DEFAULT else "")
	return fallback


static func _load(path: String) -> Image:
	var img := Image.new()
	if path == "" or img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		return null
	img.convert(Image.FORMAT_RGBA8)
	return img


static func _build(id: String, move: String, player: int) -> Dictionary:
	var out: Image = null
	for layer: String in LAYERS:
		var img := _load(find_image(id, layer, move))
		if img == null:
			continue
		_recolor(img, def(id).get("palette", {}), str(_setting(id, "teinte", layer, "")), player)
		if out == null:
			out = Image.create(img.get_width(), FRAME, false, Image.FORMAT_RGBA8)
		out.blend_rect(img, Rect2i(0, 0, img.get_width(), FRAME), Vector2i.ZERO)
	if out == null:
		out = Image.create(FRAME, FRAME, false, Image.FORMAT_RGBA8)
		out.fill_rect(Rect2i(12, 16, 8, 14), Color.MAGENTA)
	var info: Dictionary = _setting(id, "animations", move, {})
	return {"texture": ImageTexture.create_from_image(_outlined(out)),
		"frames": maxi(1, out.get_width() / FRAME),
		"fps": float(info.get("fps", 8)), "loop": bool(info.get("boucle", true))}


static func _recolor(img: Image, palette: Dictionary, tint: String, player: int) -> void:
	var swaps := {}
	for k: String in palette:
		swaps[Color(k).to_rgba32()] = Color(str(palette[k]))
	var t := Color.WHITE
	if tint == "joueur":
		t = PLAYER_COLORS[player]
	elif tint != "":
		t = Color(tint)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.0:
				c = swaps.get(c.to_rgba32(), c)
				img.set_pixel(x, y, c * t)


static func _outlined(src: Image) -> Image:
	var out := src.duplicate() as Image
	for y in src.get_height():
		for x in src.get_width():
			if src.get_pixel(x, y).a > 0.0:
				continue
			for o: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var p := Vector2i(x, y) + o
				# Reste dans la même case de la bande.
				if p.x >= 0 and p.y >= 0 and p.x < src.get_width() and p.y < src.get_height() \
						and p.x / FRAME == x / FRAME and src.get_pixelv(p).a > 0.0:
					out.set_pixel(x, y, OUTLINE)
					break
	return out
