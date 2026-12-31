extends TestCase


func test_every_skin_has_every_animation() -> void:
	check(SkinLib.ids().size() >= 12, "au moins 12 skins")
	var all := SkinLib.ids()
	for kind: String in Rivals.ALL:
		for n in SkinLib.VARIANTS:
			all.append(SkinLib.rival(kind, n))
	for id in all:
		check(SkinLib.def(id).has("nom"), id + " a un nom")
		for layer: String in SkinLib.LAYERS:
			var piece := SkinLib.piece_of(id, layer)
			if piece != "" and piece != "?":
				equal(SkinLib.find_layer(id, layer), layer + "/" + piece, "%s : pièce dessinée" % id)
	var f := SkinLib.drawings()
	equal(f.error, "", "mage.aseprite lisible")
	equal(f.size, Vector2i.ONE * SkinLib.FRAME, "cases de 32×32")
	for move: String in SkinLib.ANIMS:
		check(f.tags.has(move), "étiquette " + move)
		check(not f.strip("corps/costume", move).is_invisible(), move + " est dessiné")


func test_face_and_sleeve_are_shared() -> void:
	for id in SkinLib.ids():
		equal(SkinLib.find_layer(id, "visage"), "visage/profil", id + " : visage commun")
		equal(SkinLib.find_layer(id, "bras"), "bras/armure" if SkinLib.find_layer(id, "corps") == "corps/armure" else "bras/manche", id + " : manche")
	for n in SkinLib.VARIANTS:
		equal(SkinLib.find_layer(SkinLib.rival("gardien", n), "bras"), "bras/armure", "épaulière du gardien")


func test_unreadable_file_is_reported() -> void:
	var data := FileAccess.get_file_as_bytes(SkinLib.DRAWINGS)
	for n: int in [0, 50, 5000, data.size() - 1]:
		var f := AsepriteFile.new()
		f._read(data.slice(0, n))
		check(f.error != "", "coupé à %d octets : signalé" % n)
	data.encode_u16(12, 8)
	var indexed := AsepriteFile.new()
	indexed._read(data)
	check(indexed.error.contains("RGB"), "couleurs indexées : dit quoi faire")


func test_rivals_look_varied() -> void:
	for kind: String in Rivals.ALL:
		var looks := {}
		for n in SkinLib.VARIANTS:
			looks[hash((SkinLib.anim(SkinLib.rival(kind, n), "repos", 0).texture as Texture2D).get_image().get_data())] = true
		check(looks.size() >= 6, "%s : %d apparences différentes" % [kind, looks.size()])


func test_missing_images_come_from_base() -> void:
	equal(SkinLib.find_layer("dandy", "corps"), "corps/costume", "corps assemblé")
	equal(SkinLib.find_layer("dandy", "chapeau"), "chapeau/haut", "chapeau propre au skin")


func test_player_color_and_palette_change_image() -> void:
	var a: Image = SkinLib.anim("apprenti", "repos", 0).texture.get_image()
	check(a.get_data() != (SkinLib.anim("apprenti", "repos", 1).texture as Texture2D).get_image().get_data(), "couleur du joueur")
	check(a.get_data() != (SkinLib.anim("dandy", "repos", 0).texture as Texture2D).get_image().get_data(), "skin différent")
