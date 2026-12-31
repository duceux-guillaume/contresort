class_name AnimScreen extends Screen
## Un écran par mouvement, par couleur et par skin, pour itérer sur les animations.
## Les images se rechargent dès qu'un fichier du dossier skins/ change.

const SPEEDS := [0.1, 0.25, 0.5, 1.0, 2.0]
const ROWS := ["Mouvement", "Couleur", "Skin", "Lecture", "Image", "Vitesse", "Hitbox", "Sens", "Boucle", "Recharger", "Retour"]

var row := 0
var tint := 0
var skin := 0
var move := 0
var playing := true
var time := 0.0
var speed := 3
var hitbox := false
var facing := 1
var force_loop := true

var _signature := 0
var _poll := 0.0
var _notice := 0.0


func _ready() -> void:
	_signature = SkinLib.signature()


## Skins des joueurs, puis toutes les variantes d'adversaires.
func looks() -> PackedStringArray:
	var out := SkinLib.ids()
	for kind: String in Rivals.ALL:
		for n in SkinLib.VARIANTS:
			out.append(SkinLib.rival(kind, n))
	return out


func anim() -> Dictionary:
	return SkinLib.anim(looks()[skin], SkinLib.ANIMS[move], tint)


func frame() -> int:
	var a := anim()
	var f := int(time * a.fps + 0.001)
	if a.loop:
		return f % int(a.frames)
	# Une animation jouée une fois marque une pause sur sa dernière image avant de reprendre.
	return mini(f % (int(a.frames) + int(ceil(a.fps * 0.5))) if force_loop else f, a.frames - 1)


func reload() -> void:
	SkinLib.reload()
	skin = mini(skin, looks().size() - 1)
	_signature = SkinLib.signature()
	_notice = 1.5


func _process(delta: float) -> void:
	if playing:
		time += delta * SPEEDS[speed]
	_notice = maxf(0.0, _notice - delta)
	_poll += delta
	if _poll > 0.5:
		_poll = 0.0
		if SkinLib.signature() != _signature:
			reload()
	queue_redraw()


func on_press(_device: String, mask: int) -> void:
	if mask & Intent.PROTECT:
		on_pause()
		return
	if mask & Intent.UP:
		row = posmod(row - 1, ROWS.size())
	if mask & Intent.DOWN:
		row = posmod(row + 1, ROWS.size())
	if mask & Intent.SPELL:
		playing = not playing
	if mask & Intent.DASH:
		_change("Image", 1)
	var d := int(mask & (Intent.RIGHT | Intent.JUMP) != 0) - int(mask & Intent.LEFT != 0)
	if d != 0:
		_change(ROWS[row], d)


func _change(what: String, d: int) -> void:
	match what:
		"Mouvement":
			move = posmod(move + d, SkinLib.ANIMS.size())
			time = 0.0
		"Couleur":
			tint = posmod(tint + d, SkinLib.COLORS.size())
		"Skin":
			skin = posmod(skin + d, looks().size())
		"Lecture":
			playing = not playing
		"Image":
			var a := anim()
			time = posmod(frame() + d, a.frames) / float(a.fps)
			playing = false
		"Vitesse":
			speed = clampi(speed + d, 0, SPEEDS.size() - 1)
		"Hitbox":
			hitbox = not hitbox
		"Sens":
			facing = -facing
		"Boucle":
			force_loop = not force_loop
			time = 0.0
		"Recharger":
			reload()
		"Retour":
			on_pause()


func on_pause() -> void:
	main.go(TestScreen.new())


func _value(what: String) -> String:
	match what:
		"Mouvement": return SkinLib.ANIM_LABELS[SkinLib.ANIMS[move]]
		"Couleur": return SkinLib.COLOR_NAMES[tint]
		"Skin": return SkinLib.label(looks()[skin]) + (" %d" % (int(looks()[skin].get_slice("/", 1)) + 1) if looks()[skin].begins_with("@") else "")
		"Lecture": return "en cours" if playing else "pause"
		"Image": return "%d / %d" % [frame() + 1, anim().frames]
		"Vitesse": return "×%s" % SPEEDS[speed]
		"Hitbox": return "visible" if hitbox else "cachée"
		"Sens": return "droite" if facing == 1 else "gauche"
		"Boucle": return "oui" if force_loop else "non"
	return ""


func _draw() -> void:
	draw_rect(Rect2(0, 0, 384, 216), Color("16132a"))
	var a := anim()
	UI.text(self, Vector2(10, 16), "ANIMATIONS", 12, UI.GOLD)
	for i in ROWS.size():
		var y := 34 + i * 12
		var c := UI.INK if i == row else UI.DIM
		UI.text(self, Vector2(12, y), ("› " if i == row else "") + ROWS[i], 8, c)
		var v := _value(ROWS[i])
		if v != "":
			UI.text(self, Vector2(72, y), ("‹ %s ›" if i == row else "%s") % v, 8, c)
	# Grand aperçu ×4.
	var foot := Vector2(275, 140)
	draw_rect(Rect2(195, 8, 160, 134), Color("211d3d"))
	draw_rect(Rect2(195, 140, 160, 2), Color("8f86b8"))
	UI.sprite(self, a, frame(), foot, facing, Vector2.ONE * 4)
	if hitbox:
		var h := 24 if SkinLib.ANIMS[move] in ["baisse", "glissade"] else 56
		draw_rect(Rect2(foot + Vector2(-16, -h), Vector2(32, h)), Color.LIME, false, 1.0)
	# Taille réelle, et toutes les cases de la bande.
	UI.sprite(self, a, frame(), Vector2(340, 138), facing)
	for i in int(a.frames):
		var r := Rect2(12 + i * 34, 172, 32, 32)
		draw_rect(r, Color("211d3d"))
		UI.sprite(self, a, i, r.position + Vector2(16, 30), 1)
		draw_rect(r, UI.GOLD if i == frame() else Color(UI.DIM, 0.3), false, 1.0)
	UI.text(self, Vector2(355, 180), "%d images/s, %s" % [a.fps, "en boucle" if a.loop else "jouée une fois"], 7, UI.DIM, 1)
	if _notice > 0.0:
		UI.text(self, Vector2(355, 192), "Skins rechargés", 8, UI.GOLD, 1)
	UI.text(self, Vector2(12, 213), "Haut/bas : ligne   ‹ › : changer   Sort : pause   Dash : image suivante   Protection : retour", 6, UI.DIM)
