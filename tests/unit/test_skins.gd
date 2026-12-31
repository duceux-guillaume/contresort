extends TestCase


func test_every_skin_has_every_animation() -> void:
	check(SkinLib.ids().size() >= 12, "au moins 12 skins")
	var all := SkinLib.ids()
	for kind: String in Rivals.ALL:
		for n in SkinLib.VARIANTS:
			all.append(SkinLib.rival(kind, n))
	for id in all:
		check(SkinLib.def(id).has("nom"), id + " a un nom")
		for move: String in SkinLib.ANIMS:
			var frames := {}
			for layer: String in SkinLib.LAYERS:
				var p := SkinLib.find_image(id, layer, move)
				if p == "" and str(SkinLib.def(id).get("pieces", {}).get(layer, "?")) == "":
					continue   # pièce volontairement absente
				check(p != "", "%s/%s/%s trouvé" % [id, layer, move])
				var img := Image.new()
				equal(img.load_png_from_buffer(FileAccess.get_file_as_bytes(p)), OK, p)
				equal(img.get_height(), SkinLib.FRAME, p + " hauteur")
				equal(img.get_width() % SkinLib.FRAME, 0, p + " largeur multiple de 32")
				frames[img.get_width()] = true
			equal(frames.size(), 1, "%s/%s : même nombre de cases par couche" % [id, move])


func test_rivals_look_varied() -> void:
	for kind: String in Rivals.ALL:
		var looks := {}
		for n in SkinLib.VARIANTS:
			looks[hash((SkinLib.anim(SkinLib.rival(kind, n), "repos", 0).texture as Texture2D).get_image().get_data())] = true
		check(looks.size() >= 6, "%s : %d apparences différentes" % [kind, looks.size()])


func test_missing_images_come_from_base() -> void:
	check(SkinLib.find_image("dandy", "corps", "course").contains("/pieces/corps/costume/"), "corps assemblé")
	check(SkinLib.find_image("dandy", "chapeau", "course").contains("/pieces/chapeau/haut/"), "chapeau propre au skin")


func test_player_color_and_palette_change_image() -> void:
	var a: Image = SkinLib.anim("apprenti", "repos", 0).texture.get_image()
	check(a.get_data() != (SkinLib.anim("apprenti", "repos", 1).texture as Texture2D).get_image().get_data(), "couleur du joueur")
	check(a.get_data() != (SkinLib.anim("dandy", "repos", 0).texture as Texture2D).get_image().get_data(), "skin différent")
