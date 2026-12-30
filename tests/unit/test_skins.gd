extends TestCase


func test_every_skin_has_every_animation() -> void:
	check(SkinLib.ids().size() >= 4, "au moins 4 skins")
	for id in SkinLib.ids():
		check(SkinLib.def(id).has("nom"), id + " a un nom")
		for move: String in SkinLib.ANIMS:
			var frames := {}
			for layer: String in SkinLib.LAYERS:
				var p := SkinLib.find_image(id, layer, move)
				check(p != "", "%s/%s/%s trouvé" % [id, layer, move])
				var img := Image.new()
				equal(img.load_png_from_buffer(FileAccess.get_file_as_bytes(p)), OK, p)
				equal(img.get_height(), SkinLib.FRAME, p + " hauteur")
				equal(img.get_width() % SkinLib.FRAME, 0, p + " largeur multiple de 32")
				frames[img.get_width()] = true
			equal(frames.size(), 1, "%s/%s : même nombre de cases par couche" % [id, move])


func test_foe_images() -> void:
	for kind: String in Foe.KINDS:
		var alive: WeakRef = weakref(GameView.foe_texture(kind))
		check(alive.get_ref() != null, kind + " : image gardée en mémoire")
		var tex := GameView.foe_texture(kind)
		equal(tex.get_width() % 2, 0, kind + " : 2 images")
		check(tex.get_height() >= Foe.KINDS[kind].h, kind + " : assez haute pour sa hitbox")
		check(tex.get_image().detect_alpha() != Image.ALPHA_NONE, kind + " : fond transparent")


func test_missing_images_come_from_base() -> void:
	check(SkinLib.find_image("dandy", "corps", "course").contains("/apprenti/"), "corps repris de la base")
	check(SkinLib.find_image("dandy", "chapeau", "course").contains("/dandy/"), "chapeau propre au skin")


func test_player_color_and_palette_change_image() -> void:
	var a: Image = SkinLib.anim("apprenti", "repos", 0).texture.get_image()
	check(a.get_data() != (SkinLib.anim("apprenti", "repos", 1).texture as Texture2D).get_image().get_data(), "couleur du joueur")
	check(a.get_data() != (SkinLib.anim("dandy", "repos", 0).texture as Texture2D).get_image().get_data(), "skin différent")
