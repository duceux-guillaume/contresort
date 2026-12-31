class_name GameView extends Node2D
## Affiche une simulation. Ne la modifie jamais.


var skins: Array = []          ## identifiant de skin par joueur
var shake := 0.0
var show_hitboxes := false
var mute := false
var _to_build: Array = []      # animations à préparer, une par image affichée

var _backdrop := Backdrop.new()
var _world := Node2D.new()
var _arena := ArenaView.new()
var _actors := Node2D.new()
var _lights := Node2D.new()
var _night := ColorRect.new()
var _hud := Node2D.new()
var _sim: MatchSim
var _round := -1
var _clock := 0.0
var _moves := {}               # joueur -> [mouvement, tick de début]
var _squash := {}              # joueur -> échelle
var _trails := {}              # sort -> positions
var _bits: Array[Dictionary] = []     # particules
var _rings: Array[Dictionary] = []
var _ghosts: Array[Dictionary] = []
var _words: Array[Dictionary] = []
var _flash := 0.0
var _banner := ["", Color.WHITE, 0.0]   # texte, couleur, vie


func _init() -> void:
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_lights.material = add
	add_child(_backdrop)
	add_child(_world)
	_world.add_child(_arena)
	_world.add_child(_actors)
	_night.size = Arena.SIZE
	_night.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_night.material = ShaderMaterial.new()
	(_night.material as ShaderMaterial).shader = preload("res://src/view/night.gdshader")
	_world.add_child(_night)
	_world.add_child(_lights)
	add_child(_hud)
	_actors.draw.connect(_draw_actors)
	_lights.draw.connect(_draw_lights)
	_hud.draw.connect(_draw_hud)


func setup(sim: MatchSim, p_skins: Array) -> void:
	_sim = sim
	skins = p_skins
	for i in skins.size():
		for m: String in SkinLib.ANIMS:
			_to_build.append([skins[i], m, i])
	if sim.survival:
		for kind: String in Rivals.ALL:
			for n in SkinLib.VARIANTS:
				for m: String in SkinLib.ANIMS:
					_to_build.append([SkinLib.rival(kind, n), m, 0])
	_to_build.reverse()
	_new_round()


func color(i: int) -> Color:
	if i >= skins.size():
		return SkinLib.RIVAL_COLOR
	return SkinLib.effect_color(skins[i], i)


## Image d'un mage, joueur ou adversaire.
func anim_of(i: int, move: String) -> Dictionary:
	if i < skins.size():
		return SkinLib.anim(skins[i], move, i)
	return SkinLib.anim(SkinLib.rival(_sim.wizards[i].kind, _sim.wizards[i].look), move, 0)


func _build_ahead() -> void:
	while not _to_build.is_empty():
		var a: Array = _to_build.pop_back()
		if not SkinLib.has_anim(a[0], a[1], a[2]):
			SkinLib.anim(a[0], a[1], a[2])
			return


## Oublie les effets en cours, après un saut dans un rejeu.
func reset() -> void:
	_bits.clear()
	_rings.clear()
	_ghosts.clear()
	_words.clear()
	_moves.clear()
	_trails.clear()
	_new_round()


func _new_round() -> void:
	_round = _sim.round_no
	_arena.setup(_sim.arena)
	_backdrop.setup(absi(hash([_sim.seed_value, _round])))
	_trails.clear()
	_ghosts.clear()


## À appeler après chaque sim.step().
func consume() -> void:
	if _round != _sim.round_no:
		_new_round()
	for e in _sim.events:
		_react(e)
	for s in _sim.spells:
		if not _trails.has(s.id):
			_trails[s.id] = PackedVector2Array()
		var tr: PackedVector2Array = _trails[s.id]
		tr.append(s.pos)
		if tr.size() > (12 if s.lethal else 6):
			tr = tr.slice(1)
		_trails[s.id] = tr
		if s.lethal and _sim.tick % 2 == 0:
			_burst(s.pos, 1, color(s.owner), 0.5, 0.35)
	for w in _sim.wizards:
		var m := move_of(w)
		if not _moves.has(w.index) or _moves[w.index][0] != m:
			_moves[w.index] = [m, _sim.tick]
		if (w.dash_t > 0 or w.dive) and _sim.tick % 2 == 0:
			_ghosts.append({"i": w.index, "m": move_of(w), "pos": _foot(w), "f": w.facing, "life": 1.0})


func move_of(w: Wizard) -> String:
	if not w.alive: return "mort"
	if w.frozen_t > 0: return "fige"
	if w.stun_t > 0: return "repousse"
	if w.parry_anim > 0: return "renvoi"
	if w.shield_age >= 0: return "protection"
	if w.cast_t > 0: return "vise"
	if w.sliding: return "glissade"
	if w.diving(): return "dash_bas"
	if w.dash_t > 0: return "dash_haut" if w.dash_dir.y < -0.9 else "dash"
	if w.lethal_anim > 0: return "mortel"
	if w.nuisance_anim > 0: return "nuisance"
	if w.ledge != 0: return "rebord"
	if w.low: return "baisse"
	if w.wall != 0 and w.vy > 0.0: return "mur"
	if not w.on_ground: return "saut" if w.vy < 0.0 else "chute"
	if _sim.locked and _sim.winner == w.index: return "victoire"
	if absf(w.vx) > 0.4: return "course"
	return "repos"


func _react(e: Dictionary) -> void:
	if not mute:
		Sound.event(e)
	match e.e:
		"bris":
			_shatter(e.pos)
			_word(e.pos, "Brisé !", Color("bdf3ff"), 9)
		"ennemi":
			_moves.erase(e.joueur)
			_squash.erase(e.joueur)
			_ghosts = _ghosts.filter(func(g: Dictionary) -> bool: return g.i != e.joueur)
			_ring(e.pos, 20, SkinLib.RIVAL_COLOR)
			_burst(e.pos, 14, Color("a05cff"), 1.4, 0.7)
		"vise":
			_ring(e.pos + Vector2(0, -6), 10, SkinLib.RIVAL_COLOR if e.mortel else Color("f3e6ff"))
		"touche":
			_burst(e.pos, 40, UI.GOLD, 3.2, 0.6)
			_ring(e.pos, 34, Color.WHITE)
			_word(e.pos, "Encore %d !" % e.vies, UI.GOLD, 9)
			shake = maxf(shake, 5.0)
		"vague_finie":
			_banner = ["Vague %d repoussée" % e.numero, UI.GOLD, 1.0]
		"vague":
			_banner = ["L'ARCHIMAGE !" if e.chef else "Vague %d" % e.numero, SkinLib.RIVAL_COLOR if e.chef else UI.INK, 1.0]
			if e.chef:
				shake = maxf(shake, 5.0)
		"retour":
			_burst(e.pos, 20, color(e.joueur), 1.8, 0.6)
			_ring(e.pos, 24, color(e.joueur))
		"choc":
			_burst(e.pos, 8, Color("fff2c0"), 1.4, 0.25)
			_squash[e.joueur] = Vector2(0.7, 1.15)
			_squash[e.avec] = Vector2(0.7, 1.15)
			shake = maxf(shake, 1.0)
		"contre":
			var c := color(e.joueur)
			_burst(e.pos, 34 if e.parfait else 14, Color.WHITE if e.parfait else c, 3.2 if e.parfait else 1.8, 0.4)
			_ring(e.pos, 32 if e.parfait else 16, c)
			shake = maxf(shake, 5.0 if e.parfait else 2.0)
			if e.parfait:
				_ring(e.pos, 20, Color.WHITE)
				_word(e.pos, "ANTEPITHESI !", c, 9)
		"explosion":
			_burst(e.pos, 60, Color("ff9a4a"), 4.0, 0.6)
			_burst(e.pos, 20, Color.WHITE, 2.5, 0.35)
			_ring(e.pos, _sim.t.ekrixi_radius, Color("ff7a3c"))
			_ring(e.pos, _sim.t.ekrixi_radius * 0.6, Color.WHITE)
			shake = maxf(shake, 7.0)
			_flash = maxf(_flash, 0.25)
		"aigis_brise":
			_burst(e.pos, 40, Mods.color("aigis"), 3.0, 0.6)
			_ring(e.pos, 24, Mods.color("aigis"))
			_word(e.pos, "Aigis brisé", Mods.color("aigis"), 8)
			shake = maxf(shake, 4.0)
		"echange":
			for p: Vector2 in [e.pos, e.vers]:
				_burst(p, 24, Mods.color("metathesi"), 2.2, 0.5)
				_ring(p, 22, Mods.color("metathesi"))
		"portail":
			_burst(e.pos, 14, Mods.color("hekate"), 1.8, 0.4)
			_ring(e.pos, 16, Mods.color("hekate"))
		"rebond":
			_burst(e.pos, 8, Mods.color("echo"), 1.6, 0.3)
		"coffre":
			_burst(e.pos - Vector2(0, 5), 16, UI.GOLD, 1.4, 0.6)
			_ring(e.pos - Vector2(0, 5), 18, UI.GOLD)
		"coffre_ouvert":
			var info: Dictionary = Mods.ALL[e.bonus]
			_burst(e.pos - Vector2(0, 5), 30, Mods.color(e.bonus), 2.4, 0.7)
			_ring(e.pos - Vector2(0, 5), 22, Mods.color(e.bonus))
			_word(e.pos - Vector2(0, 8), info.nom, Mods.color(e.bonus), 11)
			_word(e.pos + Vector2(0, 1), info.texte, UI.INK, 6)
		"tir":
			var c := color(e.joueur)
			_burst(e.pos + e.dir * 8.0, 14 if e.mortel else 5, c, 2.2 if e.mortel else 1.2, 0.35, e.dir)
			if e.mortel:
				shake = maxf(shake, 2.0)
				_ring(e.pos + e.dir * 8.0, 14, c)
		"impact":
			_burst(e.pos, 16 if e.mortel else 5, Color("ffe9b8"), 1.8, 0.4)
			if e.mortel:
				shake = maxf(shake, 2.5)
				_ring(e.pos, 16, Color("ffe9b8"))
		"renvoi":
			var c := color(e.joueur)
			_burst(e.pos, 30, Color.WHITE, 3.2, 0.45)
			_burst(e.pos, 20, c, 2.2, 0.6)
			_ring(e.pos, 34, Color.WHITE)
			_ring(e.pos, 22, c)
			_word(e.pos, "NEMESIS !" if e.echange < 2 else "NEMESIS x%d !" % e.echange, c, 9 + mini(e.echange, 5))
			shake = maxf(shake, 4.0)
			_flash = maxf(_flash, 0.18)
		"blocage":
			_burst(e.pos, 10, color(e.joueur), 1.6, 0.3)
			_ring(e.pos, 14, color(e.joueur))
			shake = maxf(shake, 1.5)
		"collision":
			_burst(e.pos, 60, Color("fff2c0"), 4.0, 0.7)
			_ring(e.pos, _sim.t.clash_radius, Color("fff2c0"))
			_ring(e.pos, _sim.t.clash_radius * 0.6, Color.WHITE)
			shake = maxf(shake, 7.0)
			_flash = maxf(_flash, 0.35)
		"mort":
			var c := color(e.joueur)
			_burst(e.pos, 45, c, 3.4, 0.8)
			_burst(e.pos, 14, Color.WHITE, 2.0, 0.4)
			_ring(e.pos, 30, c)
			var mine: bool = e.joueur < skins.size()
			shake = maxf(shake, 6.0 if mine else 3.0)
			_flash = maxf(_flash, 0.25 if mine else 0.08)
		"pagos":
			_burst(e.pos, 14, Color("bdf3ff"), 1.4, 0.5)
			_word(e.pos, "Pagos", Color("bdf3ff"), 7)
		"othisi":
			_burst(e.pos, 10, Color("f3e6ff"), 1.8, 0.35)
			_word(e.pos, "Othisi", Color("f3e6ff"), 7)
		"degel":
			_burst(_sim.wizards[e.joueur].center(), 12, Color("bdf3ff"), 1.8, 0.4)
		"recharge":
			_ring(_sim.wizards[e.joueur].center(), 12, color(e.joueur))
			_burst(_sim.wizards[e.joueur].center(), 6, color(e.joueur), 1.0, 0.4)
		"saut", "saut_mural":
			_squash[e.joueur] = Vector2(0.75, 1.25)
			_burst(_foot(_sim.wizards[e.joueur]), 4, Color(0.8, 0.8, 0.9, 0.6), 0.7, 0.3)
		"atterrit":
			_squash[e.joueur] = Vector2(1.25, 0.8)
			_burst(_foot(_sim.wizards[e.joueur]), 4, Color(0.8, 0.8, 0.9, 0.6), 0.7, 0.3)
		"plongeon":
			_squash[e.joueur] = Vector2(1.45, 0.6)
			_burst(_foot(_sim.wizards[e.joueur]), 14, Color(0.85, 0.85, 0.95, 0.8), 1.8, 0.35)
			shake = maxf(shake, 2.0)
		"rebord":
			_burst(e.pos + Vector2(0, -6), 3, Color(0.8, 0.8, 0.9, 0.6), 0.6, 0.25)
		"dash":
			_burst(_sim.wizards[e.joueur].center(), 8, color(e.joueur), 1.4, 0.35, -e.dir)


func _shatter(pos: Vector2) -> void:
	_burst(pos, 26, Color("e8fbff"), 3.0, 0.6)
	_burst(pos, 14, Color("7fd4f5"), 1.8, 0.8)
	_ring(pos, 20, Color("bdf3ff"))
	shake = maxf(shake, 4.0)


func _burst(pos: Vector2, n: int, c: Color, speed: float, life: float, dir := Vector2.ZERO) -> void:
	for i in n:
		var v := Vector2.from_angle(randf() * TAU) * randf_range(0.2, 1.0)
		if dir != Vector2.ZERO:
			v = dir.rotated(randf_range(-0.5, 0.5)) * randf_range(0.3, 1.2)
		_bits.append({"p": pos, "v": v * speed * 60.0, "l": life * randf_range(0.6, 1.2), "m": life, "c": c})


func _ring(pos: Vector2, r: float, c: Color) -> void:
	_rings.append({"p": pos, "r": r, "c": c, "l": 1.0})


func _word(pos: Vector2, s: String, c: Color, size: int) -> void:
	_words.append({"p": Vector2(clampf(pos.x, 30, Arena.W - 30), maxf(pos.y - 14, 24)), "s": s, "c": c, "z": size, "l": 1.0})


## delta : temps écoulé à l'écran, déjà ralenti s'il y a un ralenti.
func advance(delta: float) -> void:
	_clock += delta
	_build_ahead()
	shake = move_toward(shake, 0.0, delta * 18.0)
	_banner[2] = maxf(0.0, _banner[2] - delta * 0.55)
	_flash = move_toward(_flash, 0.0, delta * 1.6)
	_world.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake
	for b in _bits:
		b.l -= delta
		b.p += b.v * delta
		b.v *= pow(0.02, delta)
	_bits = _bits.filter(func(b: Dictionary) -> bool: return b.l > 0.0)
	for r in _rings:
		r.l -= delta * 3.5
	_rings = _rings.filter(func(r: Dictionary) -> bool: return r.l > 0.0)
	for g in _ghosts:
		g.life -= delta * 5.0
	_ghosts = _ghosts.filter(func(g: Dictionary) -> bool: return g.life > 0.0)
	for w in _words:
		w.l -= delta * 1.3
		w.p.y -= delta * 14.0
	_words = _words.filter(func(w: Dictionary) -> bool: return w.l > 0.0)
	for i: int in _squash:
		_squash[i] = (_squash[i] as Vector2).move_toward(Vector2.ONE, delta * 3.0)
	_update_night()
	_actors.queue_redraw()
	_lights.queue_redraw()
	_hud.queue_redraw()


func _foot(w: Wizard) -> Vector2:
	return w.foot()


## Un mage à cheval sur un bord est dessiné des deux côtés.
func _copies(p: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = [p]
	if p.x < 20: out.append(p + Vector2(Arena.W, 0))
	if p.x > Arena.W - 20: out.append(p - Vector2(Arena.W, 0))
	for q in out.duplicate():
		if q.y < 8: out.append(q + Vector2(0, Arena.H))
		if q.y > Arena.H - 8: out.append(q - Vector2(0, Arena.H))
	return out


## Petit coffre de bois cerclé d'or.
func _draw_chest(p: Vector2) -> void:
	var o := p + Vector2(-6, -9)
	_actors.draw_rect(Rect2(o - Vector2.ONE, Vector2(14, 10)), SkinLib.OUTLINE)
	_actors.draw_rect(Rect2(o, Vector2(12, 9)), Color("7a4526"))
	_actors.draw_rect(Rect2(o, Vector2(12, 3)), Color("a8683a"))
	for x: int in [0, 11]:
		_actors.draw_rect(Rect2(o + Vector2(x, 0), Vector2(1, 9)), UI.GOLD)
	_actors.draw_rect(Rect2(o + Vector2(0, 3), Vector2(12, 1)), UI.GOLD)
	_actors.draw_rect(Rect2(o + Vector2(5, 3), Vector2(2, 3)), Color.WHITE)


func _update_night() -> void:
	_night.visible = _sim.arena_mod == "nyx"
	if not _night.visible:
		return
	var l := PackedVector3Array()
	for w in _sim.wizards:
		if w.alive and w.is_visible():
			l.append(Vector3(w.center().x, w.center().y, 46.0 if w.lethal_ready() else 32.0))
	for s in _sim.spells:
		l.append(Vector3(s.pos.x, s.pos.y, 78.0 if s.lethal else 40.0))
	for r in _rings:
		l.append(Vector3(r.p.x, r.p.y, r.r * 2.5 * r.l + 1.0))
	for c in _sim.chests:
		l.append(Vector3(c.pos.x, c.pos.y, 22.0))
	l = l.slice(0, 32)
	var m := _night.material as ShaderMaterial
	m.set_shader_parameter("count", l.size())
	l.resize(32)
	m.set_shader_parameter("lights", l)


## Bloc de glace autour d'un corps figé.
func _draw_ice(p: Vector2, w: float, h: float, left: int) -> void:
	var o := Vector2(randf_range(-1, 1), 0) if left < 14 else Vector2.ZERO   # tremble avant de céder
	var q := Rect2(p + o + Vector2(-w * 0.5 - 4, -h - 5), Vector2(w + 8, h + 7))
	_actors.draw_rect(q, Color(0.55, 0.85, 1.0, 0.5))
	_actors.draw_rect(q, Color("e8fbff"), false, 1.0)
	_actors.draw_line(q.position + Vector2(3, 6), q.position + Vector2(8, 2), Color(1, 1, 1, 0.9), 1.0)
	_actors.draw_line(q.position + Vector2(3, 10), q.position + Vector2(5, 8), Color(1, 1, 1, 0.7), 1.0)


## Étoiles au-dessus d'un corps sonné.
func _draw_daze(p: Vector2) -> void:
	for k in 3:
		var a := _clock * 7.0 + k * TAU / 3.0
		var q := p + Vector2(cos(a) * 8.0, sin(a) * 2.5)
		_actors.draw_rect(Rect2(q - Vector2(1, 0), Vector2(3, 1)), UI.GOLD)
		_actors.draw_rect(Rect2(q - Vector2(0, 1), Vector2(1, 3)), UI.GOLD)


func _draw_actors() -> void:
	for c in _sim.chests:
		for p in _copies(c.pos):
			_draw_chest(p)
	for g in _ghosts:
		var c := color(g.i)
		UI.sprite(_actors, anim_of(g.i, g.m), 0, g.pos, g.f, Vector2.ONE, Color(c.r, c.g, c.b, g.life * 0.5))
	for w in _sim.wizards:
		var mv: Array = _moves.get(w.index, ["repos", _sim.tick])
		var a := anim_of(w.index, mv[0])
		var f := SkinLib.frame_at(a, (_sim.tick - mv[1]) / 60.0)
		var tint := Color.WHITE if w.alive else Color(0.65, 0.6, 0.75)
		if w.alive and not w.is_visible():
			tint.a = 0.05   # un frémissement, pour qui regarde bien
		var rival := w.index >= skins.size()
		if w.alive and w.spawn_t > 0:
			tint.a = 1.0 - float(w.spawn_t) / _sim.t.spawn_ticks
		elif w.alive and w.invuln_t > 0 and w.invuln_t % 6 < 3:
			tint.a = 0.4
		elif w.cast_t > 0 and w.cast_t % 8 > 3:
			tint = Color(1.7, 1.2, 1.2)
		if rival and not w.alive:   # le corps d'un adversaire s'efface
			tint.a = clampf(1.0 - (_sim.tick - mv[1] - 40) / 35.0, 0.0, 1.0)
			if tint.a == 0.0:
				continue
		for p in _copies(_foot(w)):
			UI.sprite(_actors, a, f, p, w.facing, _squash.get(w.index, Vector2.ONE), tint)
			if w.frozen_t > 0:
				_draw_ice(p, 11, 17, w.frozen_t)
			elif w.stun_t > 0 and w.is_visible():
				_draw_daze(p - Vector2(0, 27))
			if w.alive and w.ikaros_t > 0 and w.is_visible() and (w.ikaros_t > 60 or w.ikaros_t % 10 < 5):
				var flap := sin(_clock * 22.0) * 4.0
				for side: int in [-1, 1]:
					_actors.draw_colored_polygon(PackedVector2Array([p + Vector2(side * 2, -10), p + Vector2(side * 14, -17 - flap),
						p + Vector2(side * 11, -9 - flap * 0.4), p + Vector2(side * 3, -6)]), Color(1, 1, 1, 0.75))
			if w.alive and w.is_visible():
				var icons := w.bonuses()
				for k in icons.size():
					UI.icon(_actors, p + Vector2((k - (icons.size() - 1) * 0.5) * 10, -32), icons[k])
			if w.alive and w.lethal_cd > 0 and w.is_visible() and not rival:
				var k := 1.0 - float(w.lethal_cd) / _sim.lethal_cooldown(w.index)
				_actors.draw_rect(Rect2(p + Vector2(-6, 2), Vector2(12, 2)), Color(0, 0, 0, 0.6))
				_actors.draw_rect(Rect2(p + Vector2(-6, 2), Vector2(12 * k, 2)), color(w.index))
		if show_hitboxes:
			_actors.draw_rect(Rect2(w.x, w.y, w.width, w.height), Color.LIME, false, 1.0)
	if show_hitboxes:
		for s in _sim.spells:
			_actors.draw_arc(s.pos, s.radius, 0, TAU, 12, Color.LIME, 1.0)
	for i in 70:   # pluie
		var x := fposmod(i * 73.7 - _clock * 70.0, Arena.W + 20.0) - 10.0
		var y := fposmod(i * 41.3 + _clock * (330.0 + i % 5 * 30.0), Arena.H + 20.0) - 10.0
		_actors.draw_line(Vector2(x, y), Vector2(x - 1.5, y + 7), Color(0.7, 0.8, 1.0, 0.16), 1.0)


func _draw_lights() -> void:
	for w in _sim.wizards:
		if not w.alive or w.spawn_t > 0:
			continue
		var c := color(w.index)
		if w.cast_t > 0:   # le danger grandit au bout de la baguette
			var k := 1.0 - float(w.cast_t) / w.windup
			var at := _foot(w) + Vector2(w.facing * 9, -21)
			UI.glow(_lights, at, 8.0 + k * 14.0, Color(c, 0.9))
			UI.glow(_lights, at, 3.0 + k * 4.0, Color.WHITE)
		if w.ward and w.ward_cd == 0 and w.stun_t == 0 and w.frozen_t == 0:
			var mid := 0.0 if w.facing > 0 else PI
			_lights.draw_arc(w.center(), 13.0, mid - 1.1, mid + 1.1, 14, Color(Color("9fd0ff"), 0.4 if w.cast_t > 0 else 0.95), 2.0)
		if w.aigis and w.is_visible():
			_lights.draw_arc(w.center(), 11.0, _clock * 3.0, _clock * 3.0 + 4.5, 20, Color(Mods.color("aigis"), 0.7), 1.0)
		if w.hermes_t > 0 and w.is_visible() and absf(w.vx) > 1.0:
			for k in 3:
				var y := w.y + 3 + k * 4
				_lights.draw_line(Vector2(w.center().x - w.facing * 7, y), Vector2(w.center().x - w.facing * (14 + (k * 7 + _sim.tick) % 9), y), Color(Mods.color("hermes"), 0.6), 1.0)
		if w.lethal_ready() and w.frozen_t == 0 and w.cast_t == 0 and w.is_visible():
			var tip := _foot(w) + Vector2(w.facing * 8, -5 if w.low else -11)
			UI.glow(_lights, tip, 11.0 + sin(_clock * 8.0) * 2.0, Color(c, 0.8))
			UI.glow(_lights, tip, 4.0, Color.WHITE)
		if w.shield_age >= 0:
			var hot := w.shield_age < _sim.t.parry_window
			var sc := Color.WHITE if hot else c
			UI.glow(_lights, w.center(), _sim.t.shield_radius * 1.6, Color(c, 0.7 if hot else 0.35))
			_lights.draw_arc(w.center(), _sim.t.shield_radius, 0, TAU, 28, Color(sc, 0.95 if hot else 0.5), 2.0 if hot else 1.0)
	for c in _sim.chests:
		UI.glow(_lights, c.pos - Vector2(0, 5), 14.0 + sin(_clock * 4.0) * 2.0, Color(UI.GOLD, 0.45))
	for i in _sim.portals.size():
		var pc := Mods.color("hekate") if i == 0 else Color("6cd8ff")
		UI.glow(_lights, _sim.portals[i], 22.0, Color(pc, 0.7))
		for k in 3:
			var a := _clock * (3.0 + k) * (1 if i == 0 else -1)
			_lights.draw_arc(_sim.portals[i], 5.0 + k * 2.5, a, a + 4.2, 16, Color(pc.lightened(0.3), 0.9), 1.5)
	if _sim.wind() != 0.0:
		var push := signf(_sim.wind())
		for i in 26:
			var x := fposmod(i * 61.7 + push * _clock * (190.0 + i % 4 * 40.0), Arena.W + 60.0) - 30.0
			var y := fposmod(i * 37.1, Arena.H)
			_lights.draw_line(Vector2(x, y), Vector2(x - push * 22.0, y), Color(Mods.color("aiolos"), 0.22), 1.0)
	for s in _sim.spells:
		var c := color(s.owner)
		var tr: PackedVector2Array = _trails.get(s.id, PackedVector2Array())
		for i in range(1, tr.size()):
			if tr[i].distance_to(tr[i - 1]) > 40.0:
				continue   # le sort vient de passer un bord
			var k := float(i) / tr.size()
			if s.lethal:
				var j := Vector2(randf_range(-3, 3), randf_range(-3, 3)) * (1.0 - k * 0.6)
				_lights.draw_line(tr[i - 1], tr[i] + j, Color(c, k), 1.0 + k * 3.0)
				_lights.draw_line(tr[i - 1] - j, tr[i], Color(1, 1, 1, k * 0.8), 1.0)
			else:
				_lights.draw_line(tr[i - 1], tr[i], Color(c, k * 0.6), 1.0)
		if s.lethal:
			UI.glow(_lights, s.pos, 20.0 + s.reflects * 3.0, Color(c, 0.9))
			UI.glow(_lights, s.pos, 8.0, Color.WHITE)
			_lights.draw_circle(s.pos, s.radius, Color.WHITE)
			if s.mod != "":
				_lights.draw_arc(s.pos, 7.0, _clock * 12.0, _clock * 12.0 + 4.0, 12, Mods.color(s.mod), 1.5)
		else:
			UI.glow(_lights, s.pos, 8.0, Color(c, 0.6))
			_lights.draw_arc(s.pos, 3.0, _clock * 20.0, _clock * 20.0 + 4.0, 8, Color(1, 1, 1, 0.8), 1.0)
	for b in _bits:
		var k := clampf(b.l / b.m, 0.0, 1.0)
		_lights.draw_rect(Rect2(b.p - Vector2.ONE * k, Vector2.ONE * (1.0 + k)), Color(b.c, b.c.a * k))
	for r in _rings:
		_lights.draw_arc(r.p, r.r * (1.0 - r.l * r.l * 0.8), 0, TAU, 36, Color(r.c, r.l), 1.0 + r.l * 2.0)
	if _flash > 0.0:
		_lights.draw_rect(Rect2(-10, -10, Arena.W + 20, Arena.H + 20), Color(1, 1, 1, _flash))


func _draw_survival_hud() -> void:
	var n := _sim.players
	for i in n:
		var c := SkinLib.PLAYER_COLORS[i]
		UI.text(_hud, Vector2(46 + i * 292.0 / maxi(1, n - 1) if n > 1 else 46.0, 9), "J%d  %d" % [i + 1, _sim.kills[i]], 7,
			c if _sim.wizards[i].alive else Color(c, 0.4), 0)
	UI.text(_hud, Vector2(Arena.W * 0.5, 9), "Vague %d" % maxi(1, _sim.survival.wave), 8, UI.GOLD, 0)
	for w in _sim.wizards:
		if w.max_lives > 1 and w.alive:
			for k in w.max_lives:
				var r := Rect2(Arena.W * 0.5 + (k - w.max_lives * 0.5) * 16, 206, 14, 4)
				_hud.draw_rect(r.grow(1), Color(0, 0, 0, 0.7))
				_hud.draw_rect(r, SkinLib.RIVAL_COLOR if k < w.lives else Color(1, 1, 1, 0.15))
	if _banner[2] > 0.0:
		UI.text(_hud, Vector2(Arena.W * 0.5, 92), _banner[0], 20, Color(_banner[1], minf(1.0, _banner[2] * 3.0)), 0)
	if _sim.arena_mod != "":
		UI.icon(_hud, Vector2(Arena.W * 0.5, 18), _sim.arena_mod)


func _draw_hud() -> void:
	if _sim.survival:
		_draw_survival_hud()
	var n := 0 if _sim.survival else _sim.players
	for i in n:
		var x := Arena.W * (i + 0.5) / n
		var c := SkinLib.PLAYER_COLORS[i]
		var w := _sim.points_to_win * 6
		UI.text(_hud, Vector2(x - w * 0.5 - 3, 9), "J%d" % (i + 1), 7, c if _sim.wizards[i].alive else Color(c, 0.4), 1)
		for k in _sim.points_to_win:
			var r := Rect2(x - w * 0.5 + k * 6, 4, 4, 4)
			_hud.draw_rect(r.grow(1), Color(0, 0, 0, 0.6))
			_hud.draw_rect(r, c if k < _sim.scores[i] else Color(1, 1, 1, 0.15))
	if _sim.phase == MatchSim.Phase.INTRO:
		for w in _sim.wizards:
			UI.text(_hud, _foot(w) + Vector2(0, -28), "J%d" % (w.index + 1), 8, SkinLib.PLAYER_COLORS[w.index], 0)
		UI.text(_hud, Vector2(Arena.W * 0.5, 100), ("Nouvelle arène" if _sim.round_no > 1 else "Survivez !") if _sim.survival else "Manche %d" % _sim.round_no, 20, UI.INK, 0)
		if _sim.arena_mod != "":
			var info: Dictionary = Mods.ALL[_sim.arena_mod]
			UI.text(_hud, Vector2(Arena.W * 0.5, 122), "%s : %s" % [info.nom, info.texte], 12, Mods.color(_sim.arena_mod), 0)
	elif _sim.phase == MatchSim.Phase.PLAY and not _sim.training and not _sim.survival:
		if _sim.phase_t < 30:
			UI.text(_hud, Vector2(Arena.W * 0.5, 104), "DUEL !", 28, UI.GOLD, 0)
		var left := (_sim.t.round_limit - _sim.phase_t) / 60 + 1
		if left <= 10:
			UI.text(_hud, Vector2(Arena.W * 0.5, 32), str(left), 18, UI.GOLD, 0)
	elif _sim.phase == MatchSim.Phase.ROUND_END and _sim.locked:
		var msg := "Égalité" if _sim.winner < 0 else "J%d remporte la manche" % (_sim.winner + 1)
		UI.text(_hud, Vector2(Arena.W * 0.5, 100), msg, 18, UI.INK if _sim.winner < 0 else SkinLib.PLAYER_COLORS[_sim.winner], 0)
	if _sim.phase == MatchSim.Phase.PLAY and _sim.arena_mod != "" and not _sim.survival:
		UI.icon(_hud, Vector2(Arena.W * 0.5, 7), _sim.arena_mod)
	if _sim.time_rate() < 1.0:
		_hud.draw_rect(Rect2(0, 0, Arena.W, Arena.H), Color(1.0, 0.75, 0.35, 0.10))
		UI.text(_hud, Vector2(Arena.W * 0.5, 46), "CHRONOS", 14, Mods.color("chronos"), 0)
	for w in _words:
		UI.text(_hud, w.p, w.s, w.z, Color(w.c, minf(1.0, w.l * 2.0)), 0)
