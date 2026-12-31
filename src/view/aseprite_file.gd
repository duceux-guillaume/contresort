class_name AsepriteFile
## Lit un fichier .aseprite directement, sans export. Format : https://github.com/aseprite/aseprite/blob/main/docs/ase-file-specs.md
## Lit les calques, les groupes, les étiquettes et les images, en couleurs RVBA seulement.

const MAGIC := 0xA5E0
const FRAME_MAGIC := 0xF1FA
const CHUNK_LAYER := 0x2004
const CHUNK_CEL := 0x2005
const CHUNK_TAGS := 0x2018
const CEL_RAW := 0
const CEL_LINKED := 1
const CEL_ZLIB := 2

var error := ""            ## vide si le fichier a pu être lu
var size := Vector2i.ZERO
var frames := 0
var tags := {}             ## étiquette -> Vector2i(première image, dernière image)
var layers := {}           ## "groupe/calque", ou "calque" hors d'un groupe -> numéro
var _shown: Array[bool] = []   ## par calque : visible, et ses groupes aussi
var _cels := {}            ## Vector2i(calque, image) -> début et fin du bloc dans le fichier
var _data: PackedByteArray


static func open(path: String) -> AsepriteFile:
	var f := AsepriteFile.new()
	f._read(FileAccess.get_file_as_bytes(path))
	if f.error != "":
		push_warning("%s : %s" % [path, f.error])
	return f


func _read(data: PackedByteArray) -> void:
	_data = data
	if data.size() < 128 or data.decode_u16(4) != MAGIC or data.decode_u32(0) != data.size():
		error = "fichier absent, incomplet ou d'un autre format"
		return
	if data.decode_u16(12) != 32:
		error = "à repasser en couleurs RGB dans Aseprite (Sprite > Color Mode > RGB Color)"
		return
	frames = data.decode_u16(6)
	size = Vector2i(data.decode_u16(8), data.decode_u16(10))
	var parents: Array[String] = []      # nom et visibilité du calque ouvert à chaque niveau
	var parents_shown: Array[bool] = []
	var at := 128
	for f in frames:
		if at + 16 > data.size() or data.decode_u16(at + 4) != FRAME_MAGIC:
			error = "image %d illisible" % (f + 1)
			return
		var chunks := data.decode_u32(at + 12)
		if chunks == 0:
			chunks = data.decode_u16(at + 6)
		var p := at + 16
		for k in chunks:
			var length := data.decode_u32(p) if p + 6 <= data.size() else 0
			if length < 6 or p + length > data.size():
				error = "image %d illisible" % (f + 1)
				return
			var d := p + 6
			match data.decode_u16(p + 4):
				CHUNK_LAYER:
					var level := data.decode_u16(d + 4)
					parents.resize(level)
					parents_shown.resize(level)
					parents.append(_string(d + 16))
					parents_shown.append(data.decode_u16(d) & 1 != 0 and (level == 0 or parents_shown[level - 1]))
					if data.decode_u16(d + 2) == 0:   # ni groupe, ni grille de tuiles
						layers["/".join(parents)] = _shown.size()
					_shown.append(parents_shown[level])
				CHUNK_CEL:
					_cels[Vector2i(data.decode_u16(d), f)] = Vector2i(d, p + length)
				CHUNK_TAGS:
					var q := d + 10
					for i in data.decode_u16(d):
						tags[_string(q + 17)] = Vector2i(data.decode_u16(q), data.decode_u16(q + 2))
						q += 19 + data.decode_u16(q + 17)
			p += length
		at += data.decode_u32(at)


func _string(at: int) -> String:
	return _data.slice(at + 2, at + 2 + _data.decode_u16(at)).get_string_from_utf8()


## Un calque à une image donnée, à la taille du document. null si le calque y est vide.
func cel(layer: int, frame: int) -> Image:
	var block: Vector2i = _cels.get(Vector2i(layer, frame), Vector2i.ZERO)
	if block == Vector2i.ZERO:
		return null
	var d := block.x
	var kind := _data.decode_u16(d + 7)
	if kind == CEL_LINKED:
		var other := _data.decode_u16(d + 16)
		return cel(layer, other) if other != frame else null
	if kind != CEL_RAW and kind != CEL_ZLIB:
		return null
	var w := _data.decode_u16(d + 16)
	var h := _data.decode_u16(d + 18)
	var px := _data.slice(d + 20, block.y)
	if kind == CEL_ZLIB:
		px = px.decompress(w * h * 4, FileAccess.COMPRESSION_DEFLATE)
	if w * h == 0 or px.size() != w * h * 4:
		return null
	var out := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	out.blit_rect(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, px), Rect2i(0, 0, w, h), Vector2i(_data.decode_s16(d + 2), _data.decode_s16(d + 4)))
	return out


## Une animation d'un calque, en bande horizontale. Le calque peut être masqué dans Aseprite.
func strip(layer: String, tag: String) -> Image:
	if not layers.has(layer) or not tags.has(tag):
		return null
	var span: Vector2i = tags[tag]
	var out := Image.create(size.x * (span.y - span.x + 1), size.y, false, Image.FORMAT_RGBA8)
	for f in range(span.x, span.y + 1):
		var img := cel(layers[layer], f)
		if img:
			out.blit_rect(img, Rect2i(Vector2i.ZERO, size), Vector2i((f - span.x) * size.x, 0))
	return out


## La première image d'une étiquette, tous calques visibles réunis.
func picture(tag: String) -> Image:
	var out := Image.create(maxi(1, size.x), maxi(1, size.y), false, Image.FORMAT_RGBA8)
	if tags.has(tag):
		for layer: int in layers.values():
			var img := cel(layer, tags[tag].x) if _shown[layer] else null
			if img:
				out.blend_rect(img, Rect2i(Vector2i.ZERO, size), Vector2i.ZERO)
	return out
