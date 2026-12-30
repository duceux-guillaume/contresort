extends SceneTree
## Dessine les créatures provisoires (2 images chacune) dans assets/ennemis.
## Lancement : ./contresort.sh dessiner-ennemis

const PAL := {"g": "7d7391", "G": "5a5170", "r": "ff4a5a", "p": "e59aa8", "v": "4b3a78", "V": "7a5fc0", "b": "2f2550",
	"w": "ffffff", "c": "cfe9ff", "C": "9fc4ee", "k": "1b1630", "h": "2c2338", "o": "c23b6b", "s": "9bbf7a", "d": "45285c", "D": "643b85", "W": "a86b3c"}

const ART := {
	"pontiki": [[
		"................",
		"..........gg.g..",
		"....ggggggggggg.",
		"...ggggggggggrg.",
		"p.gGggggggggggpp",
		".pGGGgggggggg...",
		"...G..g..G..g...",
		"..p..p...p.p...."], [
		"................",
		"..........gg.g..",
		"....ggggggggggg.",
		"p..ggggggggggrg.",
		".pgGggggggggggpp",
		"..GGGgggggggg...",
		"....Gg....Gg....",
		"....pp....pp...."]],
	"nychterida": [[
		"V......b..b......V",
		"VV.....bbbb.....VV",
		"vVVv..bbbbbb..vVVv",
		".vVVvvbrbbrbvvVVv.",
		"..vvvvbbbbbbvvvv..",
		".....v.bwwb.v.....",
		"........bb........",
		".................."], [
		".......b..b.......",
		".......bbbb.......",
		"......bbbbbb......",
		"..vvvvbrbbrbvvvv..",
		".vVVVvbbbbbbvVVVv.",
		"vVV.v..bwwb..v.VVv",
		"VV......bb......VV",
		"V................V"]],
	"fantasma": [[
		"....cccccc....",
		"..cccccccccc..",
		".cccccccccccc.",
		".cccckkccckkc.",
		"Cccccrkccckrcc",
		"CCcccccccccccc",
		"CCcccccckkkccc",
		".CCccccckkkcc.",
		".CCcccccccccc.",
		".CCcccccccccc.",
		"..CCccccccccc.",
		"..CC.cccc.ccc.",
		"...C..cc...c.."], [
		"....cccccc....",
		"..cccccccccc..",
		".cccccccccccc.",
		".cccckkccckkc.",
		"Cccccrkccckrcc",
		"CCcccccccccccc",
		"CCcccccckkkccc",
		".CCcccccccccc.",
		".CCcccccccccc.",
		".CCcccccccccc.",
		".CCccccccccc..",
		".CC.cccc.ccc..",
		"..C..cc...c..."]],
	"magissa": [[
		"......h.......",
		".....hhh......",
		"....hhhhh.....",
		"....ooooo.....",
		"..hhhhhhhhh...",
		"....ssssss....",
		"....sssrsr....",
		"....ssssss....",
		"...dddddd.....",
		"..DdddddddD.w.",
		"..DDdddddDDsW.",
		"..DDddddd..W..",
		"...Dddddd.....",
		"...Dddddd.....",
		"..DDddddddd...",
		"..DDddddddd..."], [
		"......h.......",
		".....hhh......",
		"....hhhhh.....",
		"....ooooo.....",
		"..hhhhhhhhh...",
		"....ssssss....",
		"....sssrsr.w..",
		"....ssssss.W..",
		"...dddddd..s..",
		"..DdddddddD...",
		"..DDdddddDD...",
		"..DDddddd.....",
		"...Dddddd.....",
		"...Dddddd.....",
		"..DDddddddd...",
		".DDDdddddddd.."]],
}


func _init() -> void:
	for kind: String in ART:
		var img := Image.create(64, 32, false, Image.FORMAT_RGBA8)
		for f in 2:
			var rows: Array = ART[kind][f]
			var w: int = rows[0].length()
			for y in rows.size():
				for x in w:
					var c: String = rows[y][x]
					if c != ".":
						img.set_pixel(f * 32 + 16 - w / 2 + x, 31 - rows.size() + y, Color(PAL[c]))
		_save(kind, img, 32)
	var dog := Image.create(96, 40, false, Image.FORMAT_RGBA8)
	for f in 2:
		_dog(dog, f)
	_save("kerveros", dog, 48)
	quit()


func _ellipse(img: Image, o: Vector2, r: Vector2, c: String) -> void:
	for y in range(int(o.y - r.y), int(o.y + r.y) + 1):
		for x in range(int(o.x - r.x), int(o.x + r.x) + 1):
			if ((Vector2(x, y) - o) / r).length() <= 1.0 and x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
				img.set_pixel(x, y, Color(c))


func _dog(img: Image, f: int) -> void:
	var o := f * 48
	var bob := f
	for leg: Array in [[14, -2], [19, 2], [27, 2], [32, -2]]:   # pattes
		var dx: int = leg[1] * (1 if f == 0 else -1)
		for y in range(28, 39):
			var x: int = o + leg[0] + int(dx * (y - 28) / 10.0)
			img.fill_rect(Rect2i(x, y, 3, 1), Color("241a30"))
	for i in 9:   # queue
		img.fill_rect(Rect2i(o + 9 - i, 22 - i + bob * (i / 4), 2, 2), Color("3a2a4a"))
	_ellipse(img, Vector2(o + 21, 25 + bob), Vector2(13, 7), "3a2a4a")
	_ellipse(img, Vector2(o + 20, 23 + bob), Vector2(10, 4), "54406a")
	for head: Array in [[27, 11, "2e2140"], [37, 23, "33254a"], [35, 14, "46345c"]]:
		var p := Vector2(o + head[0], head[1] + bob)
		_ellipse(img, p, Vector2(5.5, 4.5), head[2])
		img.fill_rect(Rect2i(int(p.x) + 3, int(p.y), 6, 3), Color(head[2]))              # museau
		img.fill_rect(Rect2i(int(p.x) - 3, int(p.y) - 7, 2, 4), Color(head[2]))          # oreille
		img.fill_rect(Rect2i(int(p.x) + 1, int(p.y) - 2, 2, 2), Color("ff4a3a"))          # oeil
		img.fill_rect(Rect2i(int(p.x) + 5, int(p.y) + 3, 1, 1 + f), Color("ffffff"))      # crocs
		img.fill_rect(Rect2i(int(p.x) + 7, int(p.y) + 3, 1, 1 + f), Color("ffffff"))
	img.fill_rect(Rect2i(o + 28, 19 + bob, 2, 8), Color("ffb03a"))   # collier


func _save(kind: String, src: Image, cell: int) -> void:
	var out := src.duplicate() as Image
	for y in src.get_height():
		for x in src.get_width():
			if src.get_pixel(x, y).a > 0.0:
				continue
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var p := Vector2i(x, y) + d
				if Rect2i(Vector2i.ZERO, src.get_size()).has_point(p) and p.x / cell == x / cell and src.get_pixelv(p).a > 0.0:
					out.set_pixel(x, y, Color("0b0a18"))
	out.save_png("res://assets/ennemis/%s.png" % kind)
	print(kind)
