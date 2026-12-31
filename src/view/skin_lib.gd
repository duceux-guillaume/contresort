class_name SkinLib
## Charge les skins. Un skin = skins/<id>/skin.json, qui assemble des pièces de skins/pieces/<couche>/<variante>/,
## et au besoin ses propres images <couche>/<animation>.png.
## Chaque image est une bande horizontale de cases 32×32. Voir skins/LISEZMOI.md.

const FRAME := 32
const ROOT := "res://skins"
const DEFAULT := "apprenti"
const LAYERS := ["cape", "corps", "cape_devant", "tete", "chapeau", "baguette"]
const ANIMS := ["repos", "course", "saut", "chute", "mur", "rebord", "baisse", "glissade", "dash", "dash_haut", "dash_bas", "vise", "mortel", "nuisance",
	"protection", "renvoi", "fige", "repousse", "mort", "victoire", "releve"]
const ANIM_LABELS := {"repos": "Repos", "course": "Course", "saut": "Saut", "chute": "Chute",
	"mur": "Glisse au mur", "dash": "Dash", "dash_haut": "Dash vers le haut", "dash_bas": "Plongeon",
	"rebord": "Accroché au rebord", "baisse": "Baissé", "glissade": "Dash baissé", "vise": "Prépare son tir (adversaires)", "mortel": "Keravnos (mortel)", "nuisance": "Nuisance",
	"protection": "Aspida (protection)", "renvoi": "Nemesis (renvoi)", "fige": "Figé (Pagos)",
	"repousse": "Repoussé (Othisi)", "mort": "Mort", "victoire": "Victoire", "releve": "Réanimation"}
## Couleurs au choix. Pas de rouge : c'est celui des adversaires.
const COLORS: Array[Color] = [Color("35d0e8"), Color("ff8a3c"), Color("b06cff"), Color("8be04e"), Color("ffe14a"), Color("ff8ad8"), Color("5b86ff"), Color("f0f0ff")]
const COLOR_NAMES := ["Turquoise", "Orange", "Violet", "Vert", "Jaune", "Rose", "Bleu", "Blanc"]
const TEAM_COLORS: Array[Color] = [Color("ffcf4a"), Color("6fb4ff")]
const TEAM_NAMES := ["Soleil", "Lune"]
const OUTLINE := Color("0b0a18")
const RIVAL_OUTLINE := Color("4a0f1e")   ## un liseré sang : on repère un adversaire d'un coup d'œil

## Adversaires : la silhouette dit le profil, les teintes sourdes laissent les couleurs vives aux joueurs.
const RIVAL_PIECES := {
	"novice": {"cape": ["courte"], "corps": ["costume", "manteau"], "tete": ["court", "long", ""], "chapeau": ["casquette", "melon"], "baguette": ["droite"]},
	"bagarreur": {"cape": ["dechiree", "echarpe"], "corps": ["costume"], "tete": ["", "barbe"], "chapeau": ["crete"], "baguette": ["tordue"]},
	"tireur": {"cape": ["longue", "echarpe"], "corps": ["manteau", "robe"], "tete": ["masque", "long"], "chapeau": ["sorciere"], "baguette": ["baton"]},
	"gardien": {"cape": ["courte"], "corps": ["armure"], "tete": ["barbe", "masque"], "chapeau": ["cornes"], "baguette": ["droite"]},
	"duelliste": {"cape": ["longue"], "corps": ["costume", "manteau"], "tete": ["court", "masque"], "chapeau": ["haut"], "baguette": ["droite"]},
	"archimage": {"cape": ["dechiree"], "corps": ["robe"], "tete": ["barbe"], "chapeau": ["couronne"], "baguette": ["baton"]},
}
const RIVAL_TINTS := ["b87a88", "9a90ba", "8fa79c", "bda684", "a87660", "8496b8"]
const RIVAL_SUITS := [["4a4658", "7d778f", "302d3a"], ["57483c", "8f7a66", "392e26"], ["40524e", "72897f", "2a3634"], ["5e4654", "967a8a", "3d2d36"]]
const RIVAL_SKINS := [["d9b594", "b88f70"], ["8a5a3c", "6d432b"], ["c9c2b4", "a29a8c"], ["b07a55", "8f5f40"]]
const RIVAL_HAIRS := [["2a2226", "443a40"], ["8f8b88", "bdb8b2"], ["5c2f24", "7d4636"]]
const VARIANTS := 8
const RIVAL_COLOR := Color("ff4a5a")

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


## Identifiant de skin d'un adversaire : 8 variantes par profil.
static func rival(kind: String, n: int) -> String:
	return "@%s/%d" % [kind, posmod(n, VARIANTS)]


static func _rival_def(id: String) -> Dictionary:
	var kind := id.substr(1).get_slice("/", 0)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var pick := func(a: Array) -> Variant: return a[rng.randi() % a.size()]
	var pieces := {}
	for layer: String in RIVAL_PIECES[kind]:
		pieces[layer] = pick.call(RIVAL_PIECES[kind][layer])
	var pal := {}
	for swap: Array in [[["3a3f5c", "565d80", "272b42"], pick.call(RIVAL_SUITS)], [["f2c9a0", "d39a72"], pick.call(RIVAL_SKINS)], [["5a3a28", "7d5638"], pick.call(RIVAL_HAIRS)]]:
		for i: int in swap[0].size():
			pal["#" + swap[0][i]] = "#" + swap[1][i]
	var tint: String = "#e0b040" if kind == "archimage" else "#" + RIVAL_TINTS[(id.hash() + rng.randi() % 3) % RIVAL_TINTS.size()]
	return {"nom": Rivals.ALL[kind].nom, "base": DEFAULT, "pieces": pieces, "palette": pal,
		"teinte": {"cape": "#7a2030" if kind == "archimage" else tint, "chapeau": tint}}


static func def(id: String) -> Dictionary:
	if id.begins_with("@") and not _defs.has(id):
		_defs[id] = _rival_def(id)
	if not _defs.has(id):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("%s/%s/skin.json" % [ROOT, id]))
		if not d is Dictionary:
			push_warning("skin.json illisible : " + id)
			d = {}
		_defs[id] = d
	return _defs[id]


static func label(id: String) -> String:
	return def(id).get("nom", id)


static func reload() -> void:
	_defs.clear()
	_anims.clear()


## Change dès qu'un fichier de skin est modifié : sert au rechargement à chaud.
static func signature() -> int:
	var parts := []
	var dirs := [ROOT + "/pieces"]
	for id in ids():
		parts.append(FileAccess.get_modified_time("%s/%s/skin.json" % [ROOT, id]))
		dirs.append("%s/%s" % [ROOT, id])
	while not dirs.is_empty():
		var dir: String = dirs.pop_back()
		for d in DirAccess.get_directories_at(dir):
			dirs.append(dir + "/" + d)
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".png"):
				parts.append([f, FileAccess.get_modified_time(dir + "/" + f)])
	return hash(parts)


## {texture, frames, fps, loop} pour ce skin, ce mouvement et ce numéro de couleur. En équipe, le contour prend sa couleur.
static func anim(id: String, move: String, tint: int, team := -1) -> Dictionary:
	var key := "%s/%s/%d/%d" % [id, move, tint, team]
	if not _anims.has(key):
		_anims[key] = _build(id, move, tint, team)
	return _anims[key]


## Reste-t-il cette animation à préparer ? Sert à les construire d'avance, sans à-coup en plein combat.
static func has_anim(id: String, move: String, tint: int, team := -1) -> bool:
	return _anims.has("%s/%s/%d/%d" % [id, move, tint, team])


static func frame_at(a: Dictionary, seconds: float) -> int:
	var f := int(seconds * a.fps)
	return f % int(a.frames) if a.loop else mini(f, a.frames - 1)


## Le col et l'épaule de la cape se dessinent devant le corps, mais suivent la cape choisie.
static func _choice(layer: String) -> String:
	return "cape" if layer == "cape_devant" else layer


## Variante choisie par ce skin pour cette couche. "" = rien, "?" = non précisé.
static func piece_of(id: String, layer: String) -> String:
	return str(def(id).get("pieces", {}).get(_choice(layer), "?"))


## Image propre au skin, sinon sa pièce, sinon celle du skin de base. "" = rien à dessiner.
static func find_image(id: String, layer: String, move: String) -> String:
	var seen := {}
	while id != "" and not seen.has(id):
		seen[id] = true
		var p := "%s/%s/%s/%s.png" % [ROOT, id, layer, move]
		if FileAccess.file_exists(p):
			return p
		var piece := piece_of(id, layer)
		if piece != "?":
			if piece == "":
				return ""
			p = "%s/pieces/%s/%s/%s.png" % [ROOT, layer, piece, move]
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


static func _build(id: String, move: String, tint: int, team: int) -> Dictionary:
	var out: Image = null
	for layer: String in LAYERS:
		var img := _load(find_image(id, layer, move))
		if img == null:
			continue
		_recolor(img, def(id).get("palette", {}), str(_setting(id, "teinte", _choice(layer), "")), tint)
		if out == null:
			out = Image.create(img.get_width(), FRAME, false, Image.FORMAT_RGBA8)
		out.blend_rect(img, Rect2i(0, 0, img.get_width(), FRAME), Vector2i.ZERO)
	if out == null:
		out = Image.create(FRAME, FRAME, false, Image.FORMAT_RGBA8)
		out.fill_rect(Rect2i(12, 16, 8, 14), Color.MAGENTA)
	var info: Dictionary = _setting(id, "animations", move, {})
	var line := RIVAL_OUTLINE if id.begins_with("@") else (TEAM_COLORS[team] if team >= 0 else OUTLINE)
	return {"texture": ImageTexture.create_from_image(_outlined(out, line)),
		"frames": maxi(1, out.get_width() / FRAME),
		"fps": float(info.get("fps", 8)), "loop": bool(info.get("boucle", true))}


static func _recolor(img: Image, palette: Dictionary, layer_tint: String, tint: int) -> void:
	var t := Color.WHITE
	if layer_tint == "joueur":
		t = COLORS[tint]
	elif layer_tint != "":
		t = Color(layer_tint)
	var swaps := {}
	for k: String in palette:
		swaps[Color(k).to_abgr32()] = Color(str(palette[k]))
	# Une image a très peu de couleurs : chacune n'est calculée qu'une fois.
	var px := img.get_data().to_int32_array()
	var done := {}
	for i in px.size():
		var v := px[i]
		if v == 0:
			continue
		if not done.has(v):
			var key := v & 0xffffffff
			var c := Color.from_rgba8(key & 255, key >> 8 & 255, key >> 16 & 255, key >> 24 & 255)
			c = (swaps.get(key, c) as Color) * t
			done[v] = c.to_abgr32()
		px[i] = done[v]
	img.set_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, px.to_byte_array())


static func _outlined(src: Image, line: Color) -> Image:
	var out := Image.create(src.get_width(), FRAME, false, Image.FORMAT_RGBA8)
	var ink := Image.create(FRAME, FRAME, false, Image.FORMAT_RGBA8)
	ink.fill(line)
	var box := Rect2i(0, 0, FRAME, FRAME)
	for i in src.get_width() / FRAME:   # case par case, pour ne pas déborder sur la voisine
		var cell := src.get_region(Rect2i(i * FRAME, 0, FRAME, FRAME))
		var o := Image.create(FRAME, FRAME, false, Image.FORMAT_RGBA8)
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			o.blend_rect_mask(ink, cell, box, d)
		o.blend_rect(cell, box, Vector2i.ZERO)
		out.blit_rect(o, box, Vector2i(i * FRAME, 0))
	return out
