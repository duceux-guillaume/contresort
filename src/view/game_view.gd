class_name GameView extends Node2D
## Affiche une simulation. Ne la modifie jamais.


var sim: MatchSim
var skins: Array = []          ## identifiant de skin par joueur
var tints: Array = []          ## couleur par joueur (voir SkinLib.COLORS)
var fx := Effects.new()
var clock := 0.0
var show_hitboxes := false
var mute := false
var _to_build: Array = []      # animations à préparer, une par image affichée

var _backdrop := Backdrop.new()
var _world := Node2D.new()
var _arena := ArenaView.new()
var _actors := Node2D.new()
var _lights := Node2D.new()
var _night := ColorRect.new()
var _decor := Decor.new()
var _hud := Hud.new(self)
var _round := -1
var _moves := {}               # joueur -> [mouvement, tick de début]
var _squash := {}              # joueur -> échelle
var _trails := {}              # sort -> positions
var _ghosts: Array[Dictionary] = []
var _veil := {}                # joueur -> 0 invisible (Skia), 1 visible


func _init() -> void:
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_lights.material = add
	add_child(_backdrop)
	add_child(_world)
	_world.add_child(_arena)
	_world.add_child(_actors)
	_world.add_child(_decor)
	_night.size = Arena.SIZE
	_night.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_night.material = ShaderMaterial.new()
	(_night.material as ShaderMaterial).shader = preload("res://src/view/night.gdshader")
	_world.add_child(_night)
	_world.add_child(_lights)
	add_child(_hud)
	_actors.draw.connect(_draw_actors)
	_lights.draw.connect(_draw_lights)


## players : {"skin", "couleur"} par joueur. Un vieux log n'a pas de couleur : chacun prend celle de son numéro.
## En équipes, chacun porte la couleur de la sienne : on se reconnaît à son skin.
func setup(psim: MatchSim, players: Array) -> void:
	sim = psim
	for i in players.size():
		skins.append(players[i].skin)
		tints.append(SkinLib.TEAM_TINTS[sim.wizards[i].team] if sim.team_play() else int(players[i].get("couleur", i)))
	for i in skins.size():
		for m: String in SkinLib.ANIMS:
			_to_build.append([skins[i], m, tints[i]])
	if sim.survival:
		for kind: String in Rivals.ALL:
			for n in SkinLib.VARIANTS:
				for m: String in SkinLib.ANIMS:
					_to_build.append([SkinLib.rival(kind, n), m, 0])
	_to_build.reverse()
	_new_round()


func color(i: int) -> Color:
	return SkinLib.COLORS[tints[i]] if i < tints.size() else SkinLib.RIVAL_COLOR


## Le gagnant : un joueur, ou une équipe.
func winner_color() -> Color:
	return SkinLib.team_color(sim.winner) if sim.team_play() else color(sim.winner)


func winner_name() -> String:
	return "Équipe " + SkinLib.TEAM_NAMES[sim.winner] if sim.team_play() else "J%d" % (sim.winner + 1)


## Image d'un mage, joueur ou adversaire.
func anim_of(i: int, move: String) -> Dictionary:
	if i < skins.size():
		return SkinLib.anim(skins[i], move, tints[i])
	return SkinLib.anim(SkinLib.rival(sim.wizards[i].kind, sim.wizards[i].look), move, 0)


func _build_ahead() -> void:
	while not _to_build.is_empty():
		var a: Array = _to_build.pop_back()
		if not SkinLib.has_anim(a[0], a[1], a[2]):
			SkinLib.anim(a[0], a[1], a[2])
			return


## Part visible d'un mage, de 0 à 1.
func shown(w: Wizard) -> float:
	return _veil.get(w.index, 1.0 if w.is_visible() else 0.0)


## Oublie les effets en cours, après un saut dans un rejeu.
func reset() -> void:
	fx.clear()
	_ghosts.clear()
	_moves.clear()
	_trails.clear()
	_veil.clear()
	_new_round()


func _new_round() -> void:
	_round = sim.round_no
	var look := absi(hash([sim.seed_value, _round]))
	_arena.setup(sim.arena, look / 7)
	_backdrop.setup(look)
	_decor.setup(sim.arena, look)
	_trails.clear()
	_ghosts.clear()


## Écran d'essai : impose le matériau, le ciel et les décors. props_seed < 0 : aucun décor tiré au sort.
func dress(style: int, sky: int, props_seed: int, props := []) -> void:
	_arena.setup(sim.arena, style)
	_backdrop.setup(sky)
	_decor.props.clear()
	if props_seed >= 0:
		_decor.setup(sim.arena, props_seed)
	for p: Array in props:
		_decor.add(p[0], p[1], p[2])


## Points d'attache des décors, coffres et portails.
func anchors() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p in _decor.props:
		out.append(p.pos)
	for c in sim.chests:
		out.append(c.pos)
	out.append_array(sim.portals)
	return out


## À appeler après chaque sim.step().
func consume() -> void:
	if _round != sim.round_no:
		_new_round()
	for e in sim.events:
		_react(e)
	for s in sim.spells:
		if not _trails.has(s.id):
			_trails[s.id] = PackedVector2Array()
		var path: PackedVector2Array = _trails[s.id]
		path.append(s.pos)
		if path.size() > (12 if s.lethal else 6):
			path = path.slice(1)
		_trails[s.id] = path
		if s.lethal and sim.tick % 2 == 0:
			fx.burst(s.pos, 1, color(s.owner), 0.5, 0.35)
	for w in sim.wizards:
		var m := move_of(w)
		if not _moves.has(w.index) or _moves[w.index][0] != m:
			_moves[w.index] = [m, sim.tick]
		if (w.dash_t > 0 or w.dive) and sim.tick % 2 == 0:
			_ghosts.append({"i": w.index, "m": move_of(w), "pos": w.foot(), "f": w.facing, "life": 1.0})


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
	if sim.locked and sim.winner == w.team: return "victoire"
	if absf(w.vx) > 0.4: return "course"
	return "repos"


func _react(e: Dictionary) -> void:
	if not mute:
		Sound.event(e)
	match e.e:
		"bris":
			fx.shatter(e.pos)
		"ennemi":
			_moves.erase(e.joueur)
			_squash.erase(e.joueur)
			_ghosts = _ghosts.filter(func(g: Dictionary) -> bool: return g.i != e.joueur)
			fx.ring(e.pos, 20, SkinLib.RIVAL_COLOR)
			fx.burst(e.pos, 14, Color("a05cff"), 1.4, 0.7)
		"vise":
			fx.ring(e.pos + Vector2(0, -6), 10, SkinLib.RIVAL_COLOR if e.mortel else Color("f3e6ff"))
		"touche":
			fx.burst(e.pos, 40, UI.GOLD, 3.2, 0.6)
			fx.ring(e.pos, 34, Color.WHITE)
			fx.jolt(5.0)
		"vague":
			if e.chef:
				fx.jolt(5.0)
		"retour":
			fx.burst(e.pos, 46, color(e.joueur), 3.0, 0.7)
			fx.burst(e.pos, 20, Color.WHITE, 1.8, 0.6)
			fx.ring(e.pos, 40, color(e.joueur))
			fx.ring(e.pos, 22, Color.WHITE)
			fx.jolt(2.0)
		"levitation":
			fx.ring(e.pos, 26, color(e.joueur))
			fx.burst(e.pos, 16, Color.WHITE, 0.8, 0.8, Vector2.UP)
		"choc":
			fx.burst(e.pos, 8, Color("fff2c0"), 1.4, 0.25)
			_squash[e.joueur] = Vector2(0.7, 1.15)
			_squash[e.avec] = Vector2(0.7, 1.15)
			fx.jolt(1.0)
		"contre":
			var c := color(e.joueur)
			fx.burst(e.pos, 34 if e.parfait else 14, Color.WHITE if e.parfait else c, 3.2 if e.parfait else 1.8, 0.4)
			fx.ring(e.pos, 32 if e.parfait else 16, c)
			fx.jolt(5.0 if e.parfait else 2.0)
			if e.parfait:
				fx.ring(e.pos, 20, Color.WHITE)
		"explosion":
			fx.burst(e.pos, 60, Color("ff9a4a"), 4.0, 0.6)
			fx.burst(e.pos, 20, Color.WHITE, 2.5, 0.35)
			fx.ring(e.pos, sim.t.ekrixi_wave, Color("ffd0a8"))   # portée de l'onde
			fx.ring(e.pos, sim.t.ekrixi_radius, Color("ff7a3c"))
			fx.ring(e.pos, sim.t.ekrixi_radius * 0.6, Color.WHITE)
			fx.jolt(7.0)
			fx.blink(0.25)
		"aigis_brise":
			fx.burst(e.pos, 40, Mods.color("aigis"), 3.0, 0.6)
			fx.ring(e.pos, 24, Mods.color("aigis"))
			fx.jolt(4.0)
		"evasion":
			fx.burst(e.pos, 30, Mods.color("phygi"), 2.6, 0.5, -e.dir)
			fx.ring(e.pos, 26, Mods.color("phygi"))
			fx.ring(e.pos, 14, Color.WHITE)
			fx.jolt(3.0)
		"vol":
			fx.burst(e.pos, 18, Mods.color(e.bonus), 2.0, 0.5)
			fx.ring(e.pos, 18, color(e.joueur))
			fx.pop(e.pos - Vector2(0, 26), e.bonus)
		"bonus_perdu":
			for b: String in e.bonus:
				fx.lose(e.pos - Vector2(0, 20), b)
		"assomme":
			var up := Vector2.UP if e.contre == "sol" else Vector2.ZERO
			fx.burst(e.pos, 26, Color("e8e2f5"), 2.4, 0.5, up)
			fx.burst(e.pos, 12, UI.GOLD, 1.8, 0.6)
			fx.ring(e.pos, 26, Color.WHITE)
			fx.ring(e.pos, 15, UI.GOLD)
			fx.jolt(5.0)
			_squash[e.joueur] = Vector2(0.55, 1.3) if e.contre == "mur" else Vector2(1.6, 0.5)
		"portail":
			fx.burst(e.pos, 14, Mods.color("hekate"), 1.8, 0.4)
			fx.ring(e.pos, 16, Mods.color("hekate"))
		"rebond":
			fx.burst(e.pos, 8, Mods.color("echo"), 1.6, 0.3)
		"coffre":
			fx.burst(e.pos - Vector2(0, 5), 16, UI.GOLD, 1.4, 0.6)
			fx.ring(e.pos - Vector2(0, 5), 18, UI.GOLD)
		"coffre_ouvert":
			fx.burst(e.pos - Vector2(0, 5), 30, Mods.color(e.bonus), 2.4, 0.7)
			fx.ring(e.pos - Vector2(0, 5), 22, Mods.color(e.bonus))
			fx.pop(e.pos - Vector2(0, 26), e.bonus)
		"ressort":
			_arena.bounce(e.pos)
			fx.burst(e.pos, 8, Color("f6ead8"), 1.6, 0.35, Vector2.UP)
			_squash[e.joueur] = Vector2(0.65, 1.4)
		"fissure":
			fx.burst(e.pos, 4, Color("d9a873"), 0.8, 0.4)
		"casse":
			fx.burst(e.pos, 12, Color("a8683a"), 1.5, 0.6)
			fx.jolt(1.0)
		"reforme":
			fx.ring(e.pos, 8, Color("d9a873"))
		"tir":
			var c := color(e.joueur)
			fx.burst(e.pos + e.dir * 8.0, 14 if e.mortel else 5, c, 2.2 if e.mortel else 1.2, 0.35, e.dir)
			if e.mortel:
				fx.jolt(2.0)
				fx.ring(e.pos + e.dir * 8.0, 14, c)
		"salve":
			fx.burst(e.pos + e.dir * 8.0, 10, color(e.joueur), 2.0, 0.3, e.dir)
			fx.ring(e.pos + e.dir * 8.0, 10, color(e.joueur))
		"impact":
			fx.burst(e.pos, 16 if e.mortel else 5, Color("ffe9b8"), 1.8, 0.4)
			if e.mortel:
				fx.jolt(2.5)
				fx.ring(e.pos, 16, Color("ffe9b8"))
		"extinction":
			fx.fizzle(e.pos, e.dir, color(e.joueur), e.mortel)
		"renvoi":
			var c := color(e.joueur)
			fx.burst(e.pos, 30, Color.WHITE, 3.2, 0.45)
			fx.burst(e.pos, 20, c, 2.2, 0.6)
			fx.ring(e.pos, 34, Color.WHITE)
			fx.ring(e.pos, 22, c)
			fx.jolt(4.0)
			fx.blink(0.18)
		"blocage":
			fx.burst(e.pos, 10, color(e.joueur), 1.6, 0.3)
			fx.ring(e.pos, 14, color(e.joueur))
			fx.jolt(1.5)
		"collision":
			fx.burst(e.pos, 60, Color("fff2c0"), 4.0, 0.7)
			fx.ring(e.pos, sim.t.clash_radius, Color("fff2c0"))
			fx.ring(e.pos, sim.t.clash_radius * 0.6, Color.WHITE)
			fx.jolt(7.0)
			fx.blink(0.35)
		"mort":
			var c := color(e.joueur)
			fx.burst(e.pos, 45, c, 3.4, 0.8)
			fx.burst(e.pos, 14, Color.WHITE, 2.0, 0.4)
			fx.ring(e.pos, 30, c)
			var mine: bool = e.joueur < skins.size()
			fx.jolt(6.0 if mine else 3.0)
			fx.blink(0.25 if mine else 0.08)
		"pagos":
			fx.burst(e.pos, 14, Color("bdf3ff"), 1.4, 0.5)
		"othisi":
			fx.burst(e.pos, 10, Color("f3e6ff"), 1.8, 0.35)
		"souffle":
			fx.burst(e.pos, 10, Color("ffd0a8"), 1.8, 0.35)
		"degel":
			fx.burst(sim.wizards[e.joueur].center(), 12, Color("bdf3ff"), 1.8, 0.4)
		"recharge":
			fx.ring(sim.wizards[e.joueur].center(), 12, color(e.joueur))
			fx.burst(sim.wizards[e.joueur].center(), 6, color(e.joueur), 1.0, 0.4)
		"saut", "saut_mural":
			_squash[e.joueur] = Vector2(0.75, 1.25)
			fx.burst(sim.wizards[e.joueur].foot(), 4, Color(0.8, 0.8, 0.9, 0.6), 0.7, 0.3)
		"atterrit":
			_squash[e.joueur] = Vector2(1.25, 0.8)
			fx.burst(sim.wizards[e.joueur].foot(), 4, Color(0.8, 0.8, 0.9, 0.6), 0.7, 0.3)
		"plongeon":
			_squash[e.joueur] = Vector2(1.45, 0.6)
			fx.burst(sim.wizards[e.joueur].foot(), 14, Color(0.85, 0.85, 0.95, 0.8), 1.8, 0.35)
			fx.jolt(2.0)
		"rebord":
			fx.burst(e.pos + Vector2(0, -6), 3, Color(0.8, 0.8, 0.9, 0.6), 0.6, 0.25)
		"dash":
			fx.burst(sim.wizards[e.joueur].center(), 8, color(e.joueur), 1.4, 0.35, -e.dir)


## delta : temps écoulé à l'écran, déjà ralenti s'il y a un ralenti.
func advance(delta: float) -> void:
	clock += delta
	_build_ahead()
	fx.advance(delta)
	_world.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * fx.shake
	for g in _ghosts:
		g.life -= delta * 5.0
	_ghosts = _ghosts.filter(func(g: Dictionary) -> bool: return g.life > 0.0)
	for i: int in _squash:
		_squash[i] = (_squash[i] as Vector2).move_toward(Vector2.ONE, delta * 3.0)
	for w in sim.wizards:   # Skia : on apparaît vite, on s'efface en douceur
		_veil[w.index] = move_toward(shown(w), 1.0 if w.is_visible() or not w.alive else 0.0, delta * (7.0 if w.is_visible() else 3.0))
	_update_night()
	_arena.advance(delta)
	_decor.advance(delta, sim, fx.shake)
	_hud.advance()
	_actors.queue_redraw()
	_lights.queue_redraw()


## Un mage à cheval sur un bord est dessiné des deux côtés.
func _copies(p: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = [p]
	if p.x < 20: out.append(p + Vector2(Arena.W, 0))
	if p.x > Arena.W - 20: out.append(p - Vector2(Arena.W, 0))
	for q: Vector2 in out.duplicate():
		if q.y < 8: out.append(q + Vector2(0, Arena.H))
		if q.y > Arena.H - 8: out.append(q - Vector2(0, Arena.H))
	return out


## Petit coffre de bois cerclé d'or.
func _draw_chest(p: Vector2) -> void:
	var o := p + Vector2(-6, -9)
	_actors.draw_rect(Rect2(o - Vector2.ONE, Vector2(14, 11)), SkinLib.OUTLINE)   # le contour mord d'un pixel sur le sol, comme les bottes
	_actors.draw_rect(Rect2(o, Vector2(12, 9)), Color("7a4526"))
	_actors.draw_rect(Rect2(o, Vector2(12, 3)), Color("a8683a"))
	for x: int in [0, 11]:
		_actors.draw_rect(Rect2(o + Vector2(x, 0), Vector2(1, 9)), UI.GOLD)
	_actors.draw_rect(Rect2(o + Vector2(0, 3), Vector2(12, 1)), UI.GOLD)
	_actors.draw_rect(Rect2(o + Vector2(5, 3), Vector2(2, 3)), Color.WHITE)


func _update_night() -> void:
	_night.visible = sim.arena_mod == "nyx"
	if not _night.visible:
		return
	var l := PackedVector3Array()
	for w in sim.wizards:
		if w.alive and shown(w) > 0.0:
			l.append(Vector3(w.center().x, w.center().y, (46.0 if w.lethal_ready() else 32.0) * shown(w)))
	for s in sim.spells:
		l.append(Vector3(s.pos.x, s.pos.y, 78.0 if s.lethal else 40.0))
	for w: Wizard in sim.wizards.slice(0, sim.players):
		if not w.alive and (sim.can_revive() or w.rising):   # un allié à terre se voit même la nuit
			l.append(Vector3(w.center().x, w.center().y - 6.0, 34.0))
	for r in fx.lights():
		l.append(r)
	for c in sim.chests:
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


## Aile d'Ikaros, attachée au dos. De profil, l'aile lointaine passe derrière le corps et dépasse un peu.
func _draw_wing(p: Vector2, w: Wizard, far: bool, seen: float) -> void:
	var back := -w.facing
	var flap := sin(clock * 22.0 - (0.5 if far else 0.0)) * 4.0
	var root := p + Vector2(back * (0 if far else 2), -5 if w.low else -11)
	var tip := root + Vector2(back * (9 if far else 14), (-12 if far else -7) - flap)
	var c := Color("b9b6d6") if far else Color.WHITE
	_actors.draw_colored_polygon(PackedVector2Array([root + Vector2(0, -1), tip, root.lerp(tip, 0.75) + Vector2(back * 1.0, 5.0), root.lerp(tip, 0.4) + Vector2(0, 6.0), root + Vector2(0, 3)]), Color(c, 0.9 * seen))
	for k: float in [0.45, 0.75]:   # plumes
		_actors.draw_line(root.lerp(tip, k), root.lerp(tip, k) + Vector2(back * 0.5, 5.0), Color(Color("8f8cb8"), seen), 1.0)


## Étoiles au-dessus d'un corps sonné.
func _draw_daze(p: Vector2) -> void:
	for k in 3:
		var a := clock * 7.0 + k * TAU / 3.0
		var q := p + Vector2(cos(a) * 8.0, sin(a) * 2.5)
		_actors.draw_rect(Rect2(q - Vector2(1, 0), Vector2(3, 1)), UI.GOLD)
		_actors.draw_rect(Rect2(q - Vector2(0, 1), Vector2(1, 3)), UI.GOLD)


## Ce corps est-il en train d'être relevé ?
func _floats(w: Wizard) -> bool:
	return not w.alive and w.index < sim.players and w.revive_t > 0


## Hauteur du corps : il s'élève doucement, flotte, et oscille un peu.
func _lift(w: Wizard) -> float:
	var k := float(w.revive_t) / sim.t.revive_ticks
	return -sim.lift_room(w) * smoothstep(0.0, 0.5, k) + sin(clock * 3.0) * 1.2 * smoothstep(0.1, 0.4, k) * (1.0 - smoothstep(0.85, 1.0, k))


## Réanimation, la même par un allié ou en fin de vague : cercle de runes au sol, colonne de lumière, étincelles en spirale.
func _draw_rising(w: Wizard) -> void:
	var c := color(w.index)
	var k := float(w.revive_t) / sim.t.revive_ticks
	var foot := w.foot()
	var open := smoothstep(0.0, 0.12, k)
	var body := foot + Vector2(0, _lift(w) - 8.0)
	var wide := 15.0
	var disc := func(a: float, r: float) -> Vector2: return foot + Vector2(cos(a) * r, sin(a) * r * 0.28 - 0.5)
	# Colonne : large et pâle, puis étroite et vive.
	for beam: Array in [[wide, 0.14], [wide * 0.55, 0.1]]:
		var half: float = beam[0] * open
		var top := body.y - 26.0
		var glow := Color(c.lightened(0.3), beam[1] * (0.6 + k) * (0.85 + 0.15 * sin(clock * 9.0)))
		_lights.draw_polygon(PackedVector2Array([Vector2(foot.x - half, foot.y), Vector2(foot.x + half, foot.y), Vector2(foot.x + half * 0.7, top), Vector2(foot.x - half * 0.7, top)]),
			PackedColorArray([glow, glow, Color(glow, 0.0), Color(glow, 0.0)]))
	# Cercle au sol, runes qui tournent. Avec un allié, le trait blanc sert de jauge : il doit savoir combien de temps rester.
	for i in 32:
		var a := TAU * i / 32.0
		var done := not w.rising and i < k * 32.0
		_lights.draw_line(disc.call(a - PI / 2, wide * open), disc.call(a + TAU / 32.0 - PI / 2, wide * open), Color.WHITE if done else Color(c, 0.5), 1.5 if done else 1.0)
	for i in 6:
		var a := clock * 1.2 + TAU * i / 6.0
		var at: Vector2 = disc.call(a, wide * 0.68 * open)
		_lights.draw_line(at, at - Vector2(0, 2.0 + 2.0 * absf(sin(clock * 3.0 + i))), Color(c.lightened(0.5), 0.9), 1.0)
	# Étincelles qui montent en spirale autour du corps, de plus en plus vite.
	for i in 14:
		var u := fposmod(i / 14.0 + clock * (0.35 + k * 0.5), 1.0)
		var a := i * 2.4 + clock * (3.0 + k * 4.0)
		var at := Vector2(foot.x + cos(a) * (12.0 - u * 6.0), lerpf(foot.y, body.y - 14.0, u) + sin(a) * 2.0)
		var size := 2.0 if sin(a) > 0.0 else 1.0   # plus grosses devant
		_lights.draw_rect(Rect2(at.round(), Vector2(size, size)), Color(Color.WHITE if i % 3 == 0 else c.lightened(0.3), open * sin(u * PI)))
	UI.glow(_lights, body, 20.0 + k * 10.0 + sin(clock * 5.0) * 1.5, Color(c, 0.14 + k * 0.14))   # discret : le corps doit rester lisible


## Allié à terre : une croix à sa couleur.
func _draw_fallen(w: Wizard) -> void:
	var at := w.foot() + Vector2(0, -22 + sin(clock * 4.0) * 1.5)
	_actors.draw_circle(at, 7.0, Color(0.04, 0.03, 0.1, 0.8))
	for arm: Rect2 in [Rect2(-1, -3, 2, 6), Rect2(-3, -1, 6, 2)]:
		_actors.draw_rect(Rect2(at + arm.position, arm.size), color(w.index))
	_actors.draw_arc(at, 7.0, 0, TAU, 24, Color(1, 1, 1, 0.25), 1.0)


func _draw_actors() -> void:
	for c in sim.chests:
		for p in _copies(c.pos):
			_draw_chest(p)
	for g in _ghosts:
		var c := color(g.i)
		UI.sprite(_actors, anim_of(g.i, g.m), 0, g.pos, g.f, Vector2.ONE, Color(c.r, c.g, c.b, g.life * 0.5))
	for w in sim.wizards:
		var mv: Array = _moves.get(w.index, ["repos", sim.tick])
		var a := anim_of(w.index, mv[0])
		var f := SkinLib.frame_at(a, (sim.tick - mv[1]) / 60.0)
		var tint := Color.WHITE if w.alive else Color(0.65, 0.6, 0.75)
		var lift := Vector2.ZERO
		if _floats(w):
			var k := float(w.revive_t) / sim.t.revive_ticks
			a = anim_of(w.index, "releve")
			f = mini(int(k * a.frames), a.frames - 1)
			lift.y = _lift(w)
			tint = tint.lerp(Color(1.15, 1.15, 1.2), k)
		var seen := shown(w)
		if w.alive and seen < 1.0:
			tint.a = lerpf(0.05, 1.0, seen)   # un frémissement, pour qui regarde bien
		var rival := w.index >= skins.size()
		if w.alive and w.spawn_t > 0:
			tint.a = 1.0 - float(w.spawn_t) / sim.t.spawn_ticks
		elif w.alive and w.invuln_t > 0 and w.invuln_t % 6 < 3:
			tint.a = 0.4
		elif w.cast_t > 0 and w.cast_t % 8 > 3:
			tint = Color(1.7, 1.2, 1.2)
		if rival and not w.alive:   # le corps d'un adversaire s'efface
			tint.a = clampf(1.0 - (sim.tick - mv[1] - 40) / 35.0, 0.0, 1.0)
			if tint.a == 0.0:
				continue
		for p in _copies(w.foot()):
			var winged := w.alive and w.ikaros and seen > 0.0
			if winged:
				_draw_wing(p, w, true, seen)
			UI.sprite(_actors, a, f, p + lift, w.facing, _squash.get(w.index, Vector2.ONE), tint)
			if winged:
				_draw_wing(p, w, false, seen)
			if w.frozen_t > 0:
				_draw_ice(p, 11, 17, w.frozen_t)
			elif w.stun_t > 0 and seen > 0.0:
				_draw_daze(p - Vector2(0, 27))
			if w.alive and seen > 0.0:
				var icons := w.bonuses()
				for k in icons.size():
					Icons.mini(_actors, p + Vector2((k - (icons.size() - 1) * 0.5) * 9, -33), icons[k], 1.0, seen)
			if w.alive and w.lethal_cd > 0 and seen > 0.0 and not rival:
				var k := 1.0 - float(w.lethal_cd) / sim.lethal_cooldown(w.index)
				_actors.draw_rect(Rect2(p + Vector2(-6, 2), Vector2(12, 2)), Color(0, 0, 0, 0.6 * seen))
				_actors.draw_rect(Rect2(p + Vector2(-6, 2), Vector2(12 * k, 2)), Color(color(w.index), seen))
			if w.alive and w.max_lives > 1 and seen > 0.0:   # les vies d'un chef, sous ses pieds
				for k in w.max_lives:
					var r := Rect2((p + Vector2(k * 5 - w.max_lives * 2.5 + 0.5, 3)).round(), Vector2(4, 2))
					_actors.draw_rect(r.grow(1), Color(0, 0, 0, 0.6 * seen))
					_actors.draw_rect(r, Color(SkinLib.RIVAL_COLOR if k < w.lives else Color(0.45, 0.42, 0.55), seen))
		if not w.alive and not rival and sim.can_revive() and not sim.locked and not _floats(w):
			_draw_fallen(w)
		if show_hitboxes:
			_actors.draw_rect(Rect2(w.x, w.y, w.width, w.height), Color.LIME, false, 1.0)
	if show_hitboxes:
		for s in sim.spells:
			_actors.draw_arc(s.pos, s.radius, 0, TAU, 12, Color.LIME, 1.0)
	for i in 70:   # pluie
		var x := fposmod(i * 73.7 - clock * 70.0, Arena.W + 20.0) - 10.0
		var y := fposmod(i * 41.3 + clock * (330.0 + i % 5 * 30.0), Arena.H + 20.0) - 10.0
		_actors.draw_line(Vector2(x, y), Vector2(x - 1.5, y + 7), Color(0.7, 0.8, 1.0, 0.16), 1.0)


func _draw_lights() -> void:
	for w in sim.wizards:
		if _floats(w):
			_draw_rising(w)
		if not w.alive or w.spawn_t > 0:
			continue
		var c := color(w.index)
		if w.cast_t > 0:   # le danger grandit au bout de la baguette
			var k := 1.0 - float(w.cast_t) / w.windup
			var at := w.foot() + Vector2(w.facing * 9, -21)
			UI.glow(_lights, at, 8.0 + k * 14.0, Color(c, 0.9))
			UI.glow(_lights, at, 3.0 + k * 4.0, Color.WHITE)
		if w.ward and w.ward_cd == 0 and w.stun_t == 0 and w.frozen_t == 0:
			var mid := 0.0 if w.facing > 0 else PI
			_lights.draw_arc(w.center(), 13.0, mid - 1.1, mid + 1.1, 14, Color(Color("9fd0ff"), 0.4 if w.cast_t > 0 else 0.95), 2.0)
		if w.aigis and shown(w) > 0.0:
			_lights.draw_arc(w.center(), 11.0, clock * 3.0, clock * 3.0 + 4.5, 20, Color(Mods.color("aigis"), 0.7 * shown(w)), 1.0)
		if w.hermes and shown(w) > 0.0 and absf(w.vx) > 1.0:
			for k in 3:
				var y := w.y + 3 + k * 4
				_lights.draw_line(Vector2(w.center().x - w.facing * 7, y), Vector2(w.center().x - w.facing * (14 + (k * 7 + sim.tick) % 9), y), Color(Mods.color("hermes"), 0.6 * shown(w)), 1.0)
		if w.lethal_ready() and w.frozen_t == 0 and w.cast_t == 0 and shown(w) > 0.0:
			var tip := w.foot() + Vector2(w.facing * 8, -5 if w.low else -11)
			UI.glow(_lights, tip, 11.0 + sin(clock * 8.0) * 2.0, Color(c, 0.8 * shown(w)))
			UI.glow(_lights, tip, 4.0, Color(Color.WHITE, shown(w)))
		if w.shield_age >= 0:
			var hot := w.shield_age < sim.t.parry_window
			var sc := Color.WHITE if hot else c
			UI.glow(_lights, w.center(), sim.t.shield_radius * 1.6, Color(c, 0.7 if hot else 0.35))
			_lights.draw_arc(w.center(), sim.t.shield_radius, 0, TAU, 28, Color(sc, 0.95 if hot else 0.5), 2.0 if hot else 1.0)
	for c in sim.chests:
		UI.glow(_lights, c.pos - Vector2(0, 5), 14.0 + sin(clock * 4.0) * 2.0, Color(UI.GOLD, 0.45))
	for i in sim.portals.size():
		var pc := Mods.color("hekate") if i == 0 else Color("6cd8ff")
		UI.glow(_lights, sim.portals[i], 22.0, Color(pc, 0.7))
		for k in 3:
			var a := clock * (3.0 + k) * (1 if i == 0 else -1)
			_lights.draw_arc(sim.portals[i], 5.0 + k * 2.5, a, a + 4.2, 16, Color(pc.lightened(0.3), 0.9), 1.5)
	if sim.wind() != 0.0:
		var push := signf(sim.wind())
		for i in 26:
			var x := fposmod(i * 61.7 + push * clock * (190.0 + i % 4 * 40.0), Arena.W + 60.0) - 30.0
			var y := fposmod(i * 37.1, Arena.H)
			_lights.draw_line(Vector2(x, y), Vector2(x - push * 22.0, y), Color(Mods.color("aiolos"), 0.22), 1.0)
	for s in sim.spells:
		var c := color(s.owner)
		var path: PackedVector2Array = _trails.get(s.id, PackedVector2Array())
		for i in range(1, path.size()):
			if path[i].distance_to(path[i - 1]) > 40.0:
				continue   # le sort vient de passer un bord
			var k := float(i) / path.size()
			if s.lethal:
				var j := Vector2(randf_range(-3, 3), randf_range(-3, 3)) * (1.0 - k * 0.6)
				_lights.draw_line(path[i - 1], path[i] + j, Color(c, k), 1.0 + k * 3.0)
				_lights.draw_line(path[i - 1] - j, path[i], Color(1, 1, 1, k * 0.8), 1.0)
			else:
				_lights.draw_line(path[i - 1], path[i], Color(c, k * 0.6), 1.0)
		var force := clampf(s.life / 16.0, 0.35, 1.0)   # il faiblit avant de se dissiper
		if s.lethal:
			UI.glow(_lights, s.pos, (20.0 + s.reflects * 3.0) * force, Color(c, 0.9))
			UI.glow(_lights, s.pos, 8.0 * force, Color.WHITE)
			_lights.draw_circle(s.pos, s.radius * force, Color.WHITE)
			if s.mod != "":
				_lights.draw_arc(s.pos, 7.0, clock * 12.0, clock * 12.0 + 4.0, 12, Mods.color(s.mod), 1.5)
		else:
			UI.glow(_lights, s.pos, 8.0 * force, Color(c, 0.6))
			_lights.draw_arc(s.pos, 3.0, clock * 20.0, clock * 20.0 + 4.0, 8, Color(1, 1, 1, 0.8), 1.0)
	_decor.draw_lights(_lights)
	fx.draw_lights(_lights)
