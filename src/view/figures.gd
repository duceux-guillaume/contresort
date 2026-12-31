class_name Figures
## Petits dessins posés autour des mages : coffre, glace, ailes, étoiles, tirets, réanimation. ci : la toile où dessiner.


## Petit coffre de bois cerclé d'or.
static func chest(ci: CanvasItem, p: Vector2) -> void:
	var o := p + Vector2(-6, -9)
	ci.draw_rect(Rect2(o - Vector2.ONE, Vector2(14, 11)), SkinLib.OUTLINE)   # le contour mord d'un pixel sur le sol, comme les bottes
	ci.draw_rect(Rect2(o, Vector2(12, 9)), Color("7a4526"))
	ci.draw_rect(Rect2(o, Vector2(12, 3)), Color("a8683a"))
	for x: int in [0, 11]:
		ci.draw_rect(Rect2(o + Vector2(x, 0), Vector2(1, 9)), UI.GOLD)
	ci.draw_rect(Rect2(o + Vector2(0, 3), Vector2(12, 1)), UI.GOLD)
	ci.draw_rect(Rect2(o + Vector2(5, 3), Vector2(2, 3)), Color.WHITE)


## Bloc de glace autour d'un corps figé.
static func ice(ci: CanvasItem, p: Vector2, w: float, h: float, left: int) -> void:
	var o := Vector2(randf_range(-1, 1), 0) if left < 14 else Vector2.ZERO   # tremble avant de céder
	var q := Rect2(p + o + Vector2(-w * 0.5 - 4, -h - 5), Vector2(w + 8, h + 7))
	ci.draw_rect(q, Color(0.55, 0.85, 1.0, 0.5))
	ci.draw_rect(q, Color("e8fbff"), false, 1.0)
	ci.draw_line(q.position + Vector2(3, 6), q.position + Vector2(8, 2), Color(1, 1, 1, 0.9), 1.0)
	ci.draw_line(q.position + Vector2(3, 10), q.position + Vector2(5, 8), Color(1, 1, 1, 0.7), 1.0)


## Aile d'Hermes, attachée au dos. last : instant du dernier battement. De profil, l'aile lointaine passe derrière le corps et dépasse un peu.
static func wing(ci: CanvasItem, p: Vector2, w: Wizard, far: bool, clock: float, last: float, seen: float) -> void:
	var back := -w.facing
	var beat := clampf((clock - last) / 0.28, 0.0, 1.0)   # un appui, un battement ; sinon elle frémit
	var flap := sin(beat * TAU - (0.4 if far else 0.0)) * -9.0 * (1.0 - beat) + sin(clock * 5.0) * 1.0
	var root := p + Vector2(back * (0 if far else 2), -5 if w.low else -11)
	var tip := root + Vector2(back * (9 if far else 14), (-12 if far else -7) - flap)
	var c := Color("b9b6d6") if far else Color.WHITE
	ci.draw_colored_polygon(PackedVector2Array([root + Vector2(0, -1), tip, root.lerp(tip, 0.75) + Vector2(back * 1.0, 5.0), root.lerp(tip, 0.4) + Vector2(0, 6.0), root + Vector2(0, 3)]), Color(c, 0.9 * seen))
	for k: float in [0.45, 0.75]:   # plumes
		ci.draw_line(root.lerp(tip, k), root.lerp(tip, k) + Vector2(back * 0.5, 5.0), Color(Color("8f8cb8"), seen), 1.0)


## Étoiles au-dessus d'un corps sonné.
static func daze(ci: CanvasItem, p: Vector2, clock: float) -> void:
	for k in 3:
		var a := clock * 7.0 + k * TAU / 3.0
		var q := p + Vector2(cos(a) * 8.0, sin(a) * 2.5)
		ci.draw_rect(Rect2(q - Vector2(1, 0), Vector2(3, 1)), UI.GOLD)
		ci.draw_rect(Rect2(q - Vector2(0, 1), Vector2(1, 3)), UI.GOLD)


## Petite rangée de tirets : pleins pour ce qui reste, gris pour ce qui est dépensé.
static func pips(ci: CanvasItem, at: Vector2, left: int, total: int, wide: int, c: Color, seen: float) -> void:
	for k in total:
		var r := Rect2((at + Vector2((k - total * 0.5) * (wide + 1) + 0.5, 0)).round(), Vector2(wide, 2))
		ci.draw_rect(r.grow(1), Color(0, 0, 0, 0.6 * seen))
		ci.draw_rect(r, Color(c if k < left else Color(0.45, 0.42, 0.55), seen))


## Réanimation, la même par un allié ou en fin de vague : cercle de runes au sol, colonne de lumière, étincelles en spirale.
static func rising(ci: CanvasItem, w: Wizard, k: float, lift: float, c: Color, clock: float) -> void:
	var foot := w.foot()
	var open := smoothstep(0.0, 0.12, k)
	var body := foot + Vector2(0, lift - 8.0)
	var wide := 15.0
	var disc := func(a: float, r: float) -> Vector2: return foot + Vector2(cos(a) * r, sin(a) * r * 0.28 - 0.5)
	# Colonne : large et pâle, puis étroite et vive.
	for beam: Array in [[wide, 0.14], [wide * 0.55, 0.1]]:
		var half: float = beam[0] * open
		var top := body.y - 26.0
		var glow := Color(c.lightened(0.3), beam[1] * (0.6 + k) * (0.85 + 0.15 * sin(clock * 9.0)))
		ci.draw_polygon(PackedVector2Array([Vector2(foot.x - half, foot.y), Vector2(foot.x + half, foot.y), Vector2(foot.x + half * 0.7, top), Vector2(foot.x - half * 0.7, top)]),
			PackedColorArray([glow, glow, Color(glow, 0.0), Color(glow, 0.0)]))
	# Cercle au sol, runes qui tournent. Avec un allié, le trait blanc sert de jauge : il doit savoir combien de temps rester.
	for i in 32:
		var a := TAU * i / 32.0
		var done := not w.rising and i < k * 32.0
		ci.draw_line(disc.call(a - PI / 2, wide * open), disc.call(a + TAU / 32.0 - PI / 2, wide * open), Color.WHITE if done else Color(c, 0.5), 1.5 if done else 1.0)
	for i in 6:
		var a := clock * 1.2 + TAU * i / 6.0
		var at: Vector2 = disc.call(a, wide * 0.68 * open)
		ci.draw_line(at, at - Vector2(0, 2.0 + 2.0 * absf(sin(clock * 3.0 + i))), Color(c.lightened(0.5), 0.9), 1.0)
	# Étincelles qui montent en spirale autour du corps, de plus en plus vite.
	for i in 14:
		var u := fposmod(i / 14.0 + clock * (0.35 + k * 0.5), 1.0)
		var a := i * 2.4 + clock * (3.0 + k * 4.0)
		var at := Vector2(foot.x + cos(a) * (12.0 - u * 6.0), lerpf(foot.y, body.y - 14.0, u) + sin(a) * 2.0)
		var size := 2.0 if sin(a) > 0.0 else 1.0   # plus grosses devant
		ci.draw_rect(Rect2(at.round(), Vector2(size, size)), Color(Color.WHITE if i % 3 == 0 else c.lightened(0.3), open * sin(u * PI)))
	UI.glow(ci, body, 20.0 + k * 10.0 + sin(clock * 5.0) * 1.5, Color(c, 0.14 + k * 0.14))   # discret : le corps doit rester lisible


## Allié à terre : une croix à sa couleur.
static func fallen(ci: CanvasItem, w: Wizard, c: Color, clock: float) -> void:
	var at := w.foot() + Vector2(0, -22 + sin(clock * 4.0) * 1.5)
	ci.draw_circle(at, 7.0, Color(0.04, 0.03, 0.1, 0.8))
	for arm: Rect2 in [Rect2(-1, -3, 2, 6), Rect2(-3, -1, 6, 2)]:
		ci.draw_rect(Rect2(at + arm.position, arm.size), c)
	ci.draw_arc(at, 7.0, 0, TAU, 24, Color(1, 1, 1, 0.25), 1.0)
