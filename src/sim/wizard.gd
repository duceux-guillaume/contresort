class_name Wizard extends Body
## Un mage : déplacements au pixel près, sorts, protection. Aucun lien avec l'affichage.

const WIDTH := 8
const HEIGHT := 14
const LOW_HEIGHT := 6     ## accroupi : les tirs horizontaux passent au-dessus
const MOST_MODS := 3      ## un modificateur de plus chasse le plus ancien

var index := 0
var team := 0         ## même numéro = alliés
var kind := ""        ## adversaire de survie (voir Rivals)
var look := 0         ## variante d'apparence, sans effet sur le jeu
var lives := 1
var max_lives := 1
var windup := 0       ## adversaires : ticks de geste avant que le sort ne parte
var cast_t := 0
var pushed := false    ## projeté par Othisi : un mur ou une chute l'assomme
var push_t := 0       ## ticks depuis la poussée
var drop := 0.0        ## hauteur de chute depuis la poussée
var revive_t := 0      ## tombé : progrès de la réanimation
var rising := false    ## fin de vague : il se relève sans aide
var down_t := 0        ## tombé : depuis combien de ticks
var ground := Vector2i.ZERO   ## dernier appui (coin gauche des pieds)
var cast_dir := Vector2i.ZERO
var assisted := true  ## aide à la visée et guidage
var ward := false     ## Gardien : bouclier levé en marchant, brisé par le premier sort
var ward_cd := 0
var spawn_t := 0      ## apparition : ni touchable, ni dangereux
var wall := 0         ## côté du mur contre lequel on glisse
var low := false      ## accroupi ou en glissade
var sliding := false
var dive := false     ## plongeon après un dash vers le bas
var ledge := 0        ## côté du rebord auquel on est accroché
var ledge_cd := 0
var prev := 0         ## commandes du tick précédent

var coyote := 0
var jump_buf := 0
var jump_held := false
var move_lock := 0
var dash_t := 0
var dash_cd := 0
var can_dash := true
var dash_dir := Vector2.RIGHT
var rush_t := 0       ## élan d'un dash au sol qui vient de finir
var stun_immune := 0
var freeze_immune := 0
var lethal_cd := 0
var nuisance_cd := 0
var shield_age := -1  ## -1 : pas de protection, sinon ticks depuis l'appui
var shield_cd := 0

var guard_t := 0      ## courte couverture après un blocage ou un renvoi
var guard_perfect := false
var steal_cd := 0     ## vient de voler un sort ou de s'en faire voler un
var bump_cd := 0      ## évite de répéter le bruit d'un choc
var portal_cd := 0
var invuln_t := 0

# Modificateurs ramassés, du plus ancien au plus récent. Un seul de type "sort" à la fois.
var mods: Array[String] = []
var charges := 0      ## Keravnos modifiés qui restent
var flap_cd := 0      ## Hermes : avant le prochain battement d'ailes
var reveal_t := 0     ## Skia : encore visible
var salvo: Spell = null     ## Triaina : premier tir de la salve en cours
var salvo_dir := Vector2.ZERO
var salvo_left := 0
var salvo_t := 0
var aigis_salvo := 0  ## salve qui a brisé Aigis

# Pour choisir l'animation.
var lethal_anim := 0
var nuisance_anim := 0
var parry_anim := 0


## Hauteur de poitrine : c'est de là que partent les sorts et c'est là que vise l'aide.
func chest() -> Vector2:
	return foot() - Vector2(0, 4 if low else 10)


## Point visé par les tirs debout : un mage accroupi est donc manqué.
func target_point() -> Vector2:
	return foot() - Vector2(0, 10)


func crouch() -> void:
	if not low:
		low = true
		height = LOW_HEIGHT
		y += HEIGHT - LOW_HEIGHT


## Se redresse si le plafond le permet.
func stand(a: Arena) -> void:
	if low and not a.rect_hits(x, y - (HEIGHT - LOW_HEIGHT), WIDTH, HEIGHT):
		low = false
		height = HEIGHT
		y = posmod(y - (HEIGHT - LOW_HEIGHT), Arena.H)


## Plongeon : dash vers le bas, puis chute rapide jusqu'au sol. Écrase ce qu'il touche.
func diving() -> bool:
	return dive or (dash_t > 0 and dash_dir.y > 0.9)


func lethal_ready() -> bool:
	return lethal_cd <= 0


func is_visible() -> bool:
	return reveal_t > 0 or not has("skia")


## Le Gardien arrête-t-il ce qui vient de cette direction ?
func wards(from: Vector2) -> bool:
	return ward and ward_cd == 0 and cast_t == 0 and stun_t == 0 and frozen_t == 0 and from.x * facing > 0.3


func ward_hit(sim: MatchSim, s: Spell) -> void:
	ward_cd = sim.t.ward_recovery
	vx = s.dir.x * sim.t.block_recoil * 0.6
	move_lock = 8
	sim.emit("blocage", {"joueur": index, "de": s.owner, "sort": s.id, "pos": s.pos, "mortel": s.lethal, "ecart": 0})


func has(id: String) -> bool:
	return id in mods


## Modificateur du prochain Keravnos, ou "".
func spell_mod() -> String:
	for id in mods:
		if Mods.is_spell(id):
			return id
	return ""


## Retire un modificateur. Sans sort, plus de charges.
func drop_mod(id: String) -> void:
	mods.erase(id)
	if Mods.is_spell(id):
		charges = 0


## Ajoute un modificateur. Un sort remplace le précédent ; sinon, au-delà de trois, le plus ancien part.
func give(sim: MatchSim, id: String, shots := 0) -> void:
	mods.erase(id)
	if Mods.is_spell(id):
		mods.erase(spell_mod())
		charges = shots if shots > 0 else sim.t.spell_charges
	elif id == "aigis":   # Aigis prend la place de la protection, même levée
		shield_age = -1
		guard_t = 0
	mods.append(id)
	if mods.size() > MOST_MODS:
		var oldest := mods[0]
		drop_mod(oldest)
		sim.emit("bonus_chasse", {"joueur": index, "bonus": oldest, "pos": center()})


func step(sim: MatchSim, mask: int) -> void:
	var t := sim.t
	var pressed := mask & ~prev
	prev = mask
	_timers(sim)
	if not alive:
		down_t += 1
		if down_t % 90 == 0 and not on_ground:
			put(sim.arena, ground)   # tombé dans le vide sans fin : on doit pouvoir le relever
			vx = 0.0
		vx = move_toward(vx, 0.0, 0.05)
		vy = minf(vy + sim.gravity(), t.max_fall)
		_move(sim)
		return
	if frozen_t > 0:
		salvo_left = 0
		frozen_t -= 1
		vx = 0.0
		vy = 0.0
		if frozen_t == 0:
			freeze_immune = t.freeze_immunity
			sim.emit("degel", {"joueur": index})
		return

	_follow_up(sim)
	var d := Intent.dir(mask)
	if cast_t > 0:
		cast_t -= 1
		mask &= ~(Intent.JUMP | Intent.DASH | Intent.PROTECT | Intent.SPELL)
		pressed = 0
		if on_ground:
			d.x = 0
		if cast_t == 0 and stun_t == 0:
			_cast(sim, cast_dir)
	if pressed & Intent.JUMP:
		jump_buf = t.jump_buffer_ticks
	if stun_t > 0:
		cast_t = 0   # sonné, le geste est perdu
		ledge = 0
		dive = false
		sliding = false
		stand(sim.arena)
		push_t += 1
		if stun_t > 1 or on_ground or not pushed or push_t >= t.fall_stun:   # projeté en l'air, il se reprend au sol, ou au bout d'un moment
			stun_t -= 1
		if stun_t == 0:
			stun_immune = t.stun_immunity
			pushed = false
		vx = move_toward(vx, 0.0, t.stun_friction * _grip(sim) if on_ground else 0.08)
		vy = minf(vy + sim.gravity(), t.max_fall)
		var speed := vx
		drop = maxf(0.0, drop + vy)
		_move(sim)
		if pushed and vx == 0.0 and absf(speed) >= t.slam_speed and sim.arena.rect_hits(x + int(signf(speed)), y, WIDTH, height):
			_slam(sim, "mur", speed)
		elif pushed and on_ground and drop >= t.slam_drop:
			_slam(sim, "sol", speed)
		elif on_ground:
			drop = 0.0
		return

	if ledge != 0 and (vx != 0.0 or vy != 0.0):
		ledge = 0   # délogé par un choc
	if d.x != 0 and dash_t == 0 and ledge == 0:
		facing = d.x
	if jump_buf > 0 and (on_ground or coyote > 0) and (dash_t > 0 or rush_t > 0) and absf(dash_dir.x) > 0.5 and d.x != -int(signf(dash_dir.x)):
		# Saut pendant un dash au sol, ou juste après : l'élan est conservé.
		dash_t = 0
		rush_t = 0
		sliding = false
		vx = signf(dash_dir.x) * t.dash_jump
		stand(sim.arena)
		move_lock = 6
	if pressed & Intent.DASH and dash_cd <= 0 and can_dash:
		_start_dash(sim, d)
	if pressed & Intent.PROTECT and shield_age < 0 and shield_cd <= 0 and dash_t == 0:
		if has("aigis"):   # c'est lui qui encaisse : pour le garder, il faut dasher
			shield_cd = t.shield_block_cooldown
			sim.emit("protection_vaine", {"joueur": index, "pos": center()})
		else:
			shield_age = 0
			sim.emit("protection", {"joueur": index})
	if pressed & Intent.SPELL and nuisance_cd <= 0 and shield_age < 0:
		if windup > 0:
			cast_t = windup
			cast_dir = d if d != Vector2i.ZERO else Vector2i(facing, 0)
			sim.emit("vise", {"joueur": index, "pos": chest(), "mortel": lethal_ready()})
		else:
			_cast(sim, d)

	if dash_t > 0:
		dash_t -= 1
		vx = dash_dir.x * (t.slide_speed if sliding else t.dash_speed)
		vy = dash_dir.y * t.dash_speed
		if sliding and not on_ground:
			vy = 1.5   # la glissade suit le vide au lieu de flotter
		_move(sim)
		if _crashed(sim):
			_quake(sim)
			return
		if dash_t == 0:
			vx *= t.dash_exit
			if dash_dir.y > 0.9 and not on_ground:
				dive = true
				vy = t.dive_speed
			else:
				vy *= t.dash_up_exit if dash_dir.y < -0.9 else t.dash_exit
			rush_t = t.dash_jump_grace if on_ground else 0
			sliding = false
		return
	if ledge != 0:
		_hang(sim, pressed)
		return
	if on_ground and d.y > 0:
		crouch()
	else:
		stand(sim.arena)
	_walk_and_jump(sim, mask, d)
	if jump_buf > 0:
		_try_jump(sim)
	var plunging := dive
	_move(sim)
	if plunging and on_ground and has("seismos"):
		_quake(sim)


func _timers(sim: MatchSim) -> void:
	ward_cd = maxi(ward_cd - 1, 0)
	spawn_t = maxi(spawn_t - 1, 0)
	coyote = maxi(coyote - 1, 0)
	jump_buf = maxi(jump_buf - 1, 0)
	ledge_cd = maxi(ledge_cd - 1, 0)
	move_lock = maxi(move_lock - 1, 0)
	dash_cd = maxi(dash_cd - 1, 0)
	freeze_immune = maxi(freeze_immune - 1, 0)
	stun_immune = maxi(stun_immune - 1, 0)
	nuisance_cd = maxi(nuisance_cd - 1, 0)
	shield_cd = maxi(shield_cd - 1, 0)
	lethal_anim = maxi(lethal_anim - 1, 0)
	nuisance_anim = maxi(nuisance_anim - 1, 0)
	parry_anim = maxi(parry_anim - 1, 0)
	guard_t = maxi(guard_t - 1, 0)
	bump_cd = maxi(bump_cd - 1, 0)
	steal_cd = maxi(steal_cd - 1, 0)
	portal_cd = maxi(portal_cd - 1, 0)
	invuln_t = maxi(invuln_t - 1, 0)
	reveal_t = maxi(reveal_t - 1, 0)
	flap_cd = maxi(flap_cd - 1, 0)
	rush_t = maxi(rush_t - 1, 0)
	if lethal_cd > 0:
		lethal_cd -= 1
		if lethal_cd == 0 and alive:
			sim.emit("recharge", {"joueur": index})
	if shield_age >= 0:
		shield_age += 1
		if shield_age >= sim.t.shield_ticks:
			shield_age = -1
			shield_cd = sim.t.shield_miss_cooldown
			sim.emit("protection_ratee", {"joueur": index})


## Accroché à un rebord : on vise librement ; saut pour monter, bas pour lâcher.
func _hang(sim: MatchSim, pressed: int) -> void:
	facing = ledge
	can_dash = true
	if not sim.arena.rect_hits(x + ledge, y, WIDTH, height):   # la dalle a cédé
		ledge = 0
		return
	if jump_buf > 0:
		ledge = 0
		ledge_cd = sim.t.ledge_cooldown
		vy = -sim.t.jump_speed
		jump_held = true
		jump_buf = 0
		sim.emit("saut", {"joueur": index})
		_move(sim)
	elif pressed & Intent.DOWN:
		ledge = 0
		ledge_cd = sim.t.ledge_cooldown


## Attrape le coin d'une plateforme quand la tête arrive à sa hauteur en tombant.
func _try_ledge(sim: MatchSim, side: int) -> void:
	if vy <= 0.0 or ledge_cd > 0 or dive or low:
		return
	var a := sim.arena
	var px := x + WIDTH if side > 0 else x - 1
	var top := roundi((y + 1.0) / Arena.TILE) * Arena.TILE
	if absi(y - top) > maxi(3, ceili(vy)) or a.rect_hits(x, top, WIDTH, HEIGHT):
		return
	if a.solid_at(Vector2(px, top + 1)) and not a.solid_at(Vector2(px, top - 1)):
		y = posmod(top, Arena.H)
		vx = 0.0
		vy = 0.0
		rx = 0.0
		ry = 0.0
		ledge = side
		wall = 0
		sim.emit("rebord", {"joueur": index, "pos": center()})


func _start_dash(sim: MatchSim, d: Vector2i) -> void:
	dash_dir = Vector2(facing, 0) if d == Vector2i.ZERO else Vector2(d).normalized()
	dash_t = sim.t.dash_ticks
	ledge = 0
	dive = false
	sliding = on_ground and d.y > 0
	if sliding:
		dash_dir = Vector2(facing, 0)
		dash_t = sim.t.slide_ticks
		crouch()
	else:
		stand(sim.arena)
	dash_cd = sim.t.dash_cooldown
	can_dash = false
	shield_age = -1
	reveal_t = maxi(reveal_t, sim.t.skia_reveal / 2)
	rx = 0.0
	ry = 0.0
	sim.emit("dash", {"joueur": index, "dir": dash_dir, "glissade": sliding})


## Seismos : ce dash vient-il de heurter un mur, le sol ou le plafond ?
func _crashed(sim: MatchSim) -> bool:
	if not has("seismos"):
		return false
	return dash_dir.y > 0.3 and on_ground or _bumps_ceiling(sim) or absf(dash_dir.x) > 0.3 and sim.arena.rect_hits(x + int(signf(dash_dir.x)), y, WIDTH, height)


func _bumps_ceiling(sim: MatchSim) -> bool:
	return dash_dir.y < -0.3 and sim.arena.rect_hits(x, y - 1, WIDTH, height)


## L'onde part du point d'impact, et le mage rebondit un peu.
func _quake(sim: MatchSim) -> void:
	var at := center() + Vector2(signf(dash_dir.x) * WIDTH * 0.5, 0)
	if on_ground and dash_dir.y > 0.3:
		at = foot()
	elif _bumps_ceiling(sim):
		at = center() - Vector2(0, height * 0.5)
	dash_t = 0
	dive = false
	sliding = false
	vx = -signf(dash_dir.x) * sim.t.seismos_recoil
	vy = 0.0
	Contacts.quake(sim, at, index)


## Choc violent après une poussée : assommé, à la merci du tir suivant.
func _slam(sim: MatchSim, against: String, speed: float) -> void:
	pushed = false
	drop = 0.0
	stun_t = sim.t.slam_stun
	vx = -signf(speed) * 0.9 if against == "mur" else 0.0
	vy = -1.3
	on_ground = false
	sim.emit("assomme", {"joueur": index, "contre": against, "pos": center() + Vector2(signf(speed) * 5.0, 0) if against == "mur" else foot()})


## Pose les pieds à cet endroit (x du coin gauche, y du sol), accroupi si c'est trop bas pour tenir debout.
func put(a: Arena, at: Vector2i) -> void:
	x = at.x
	low = a.rect_hits(at.x, at.y - HEIGHT, WIDTH, HEIGHT)
	height = LOW_HEIGHT if low else HEIGHT
	y = posmod(at.y - height, Arena.H)


func _walk_and_jump(sim: MatchSim, mask: int, d: Vector2i) -> void:
	var t := sim.t
	var g := sim.gravity()
	var boost := t.hermes_speed if has("hermes") else 1.0
	if move_lock == 0:
		var target := d.x * t.run_speed * boost
		if low and on_ground:
			# Accroupi on ne marche pas ; sous un plafond trop bas, on rampe.
			target = d.x * t.crawl_speed if d.y <= 0 else 0.0
		var rate := t.air_accel
		if on_ground:
			rate = t.ground_accel if d.x != 0 else t.ground_friction
			if low:
				rate = t.crouch_friction
			rate *= _grip(sim)
		elif d.x != 0 and vx * d.x > absf(target):
			rate = t.air_drag
		vx = move_toward(vx, target, rate * boost)
	if jump_held and not (mask & Intent.JUMP):
		jump_held = false
		if vy < 0.0:
			vy *= t.jump_cut
	if vy >= 0.0:
		jump_held = false
	if dive and d.y < 0:
		dive = false
	if dive:
		vy = minf(vy + g, t.dive_speed)
	elif wall != 0 and d.x == wall and vy > 0.0 and d.y <= 0:
		vy = minf(vy + g, t.wall_slide_speed)
	else:
		vy = minf(vy + g, t.fast_fall if d.y > 0 else t.max_fall)


func _grip(sim: MatchSim) -> float:
	return sim.t.ice_grip if sim.arena.floor_kind(foot()) == Arena.ICE else 1.0


func _try_jump(sim: MatchSim) -> void:
	var t := sim.t
	if on_ground or coyote > 0:
		vy = -t.jump_speed
		sim.emit("saut", {"joueur": index})
	else:
		var side := 0
		if sim.arena.rect_hits(x - 2, y, WIDTH, height):
			side = -1
		elif sim.arena.rect_hits(x + 2, y, WIDTH, height):
			side = 1
		if side == 0:
			if has("hermes") and flap_cd == 0:
				_flap(sim)
			return
		vx = -side * t.wall_jump_x
		vy = -t.wall_jump_y
		facing = -side
		move_lock = t.wall_jump_lock
		sim.emit("saut_mural", {"joueur": index})
	stand(sim.arena)
	dive = false
	jump_held = true
	jump_buf = 0
	coyote = 0
	on_ground = false


## Hermes : chaque appui en l'air donne un coup d'ailes. Garder le bouton enfoncé ne fait rien.
func _flap(sim: MatchSim) -> void:
	vy = minf(vy, -sim.t.hermes_flap)
	flap_cd = sim.t.hermes_flap_every
	dive = false
	jump_held = false   # relâcher le bouton ne coupe pas l'élan
	jump_buf = 0
	sim.emit("battement", {"joueur": index, "pos": center()})


func _move(sim: MatchSim) -> void:
	var a := sim.arena
	slide(a)
	if portal_cd == 0 and alive:
		var exit := sim.portal_exit(center())
		if exit != Vector2.INF:
			x = posmod(roundi(exit.x) - WIDTH / 2, Arena.W)
			y = posmod(roundi(exit.y) - height / 2, Arena.H)
			portal_cd = sim.t.portal_cooldown
			sim.emit("portail", {"joueur": index, "pos": exit})

	var was := on_ground
	on_ground = vy >= 0.0 and a.rect_hits(x, y + 1, WIDTH, height)
	if on_ground:
		ground = Vector2i(x, y + height)
		if not was and alive:
			sim.emit("plongeon" if diving() else "atterrit", {"joueur": index})
		dive = false
		can_dash = true
	elif was and vy >= 0.0:
		coyote = sim.t.coyote_ticks
	wall = 0
	if alive and not on_ground:
		var dx := Intent.dir(prev).x
		if dx != 0 and a.rect_hits(x + dx, y, WIDTH, height):
			wall = dx
			can_dash = true
			if dash_t == 0 and stun_t == 0 and Intent.dir(prev).y <= 0:
				_try_ledge(sim, dx)


func _cast(sim: MatchSim, d: Vector2i) -> void:
	var t := sim.t
	var s := Spell.new()
	s.lethal = lethal_ready()
	s.owner = index
	s.pos = Arena.wrap(chest())
	s.low = low
	var wanted := Vector2(facing, 0) if d == Vector2i.ZERO else Vector2(d).normalized()
	if ledge != 0 and d == Vector2i.ZERO:
		wanted = Vector2(-ledge, 0)   # accroché, on tire dos au mur
	if low and (d.x == 0 or not sim.arena.ray_clear(chest(), wanted * 18.0)):
		wanted = Vector2(facing, 0)   # accroupi, bas ne veut pas dire viser le sol
	s.dir = aim(sim, wanted) if assisted else wanted
	s.homing = assisted
	if s.lethal:
		s.speed = t.lethal_speed
		s.radius = t.lethal_radius
		s.life = t.lethal_life
		lethal_cd = sim.lethal_cooldown(index)
		lethal_anim = 18
		nuisance_anim = 0
	else:
		s.speed = t.nuisance_speed
		s.radius = t.nuisance_radius
		s.life = t.nuisance_life
		nuisance_anim = 14
		lethal_anim = 0
	nuisance_cd = t.nuisance_cooldown
	reveal_t = t.skia_reveal
	if s.lethal and spell_mod() != "":
		s.mod = spell_mod()
		charges -= 1
		if charges <= 0:
			drop_mod(s.mod)
		match s.mod:
			"logchi": s.pierce = t.logchi_walls
			"echo": s.bounces = t.echo_bounces
			"kynigos":
				s.speed = t.kynigos_speed
				s.life = t.kynigos_life
	s.max_life = s.life
	sim.add_spell(s)
	sim.emit("tir", {"joueur": index, "sort": s.id, "mortel": s.lethal, "pos": s.pos,
		"dir": s.dir, "aide": rad_to_deg(wanted.angle_to(s.dir)), "mod": s.mod})
	if s.mod == "triaina":
		s.salvo = s.id
		salvo = s
		salvo_dir = s.dir
		salvo_left = t.triaina_shots - 1
		salvo_t = t.triaina_gap


## Triaina : les tirs suivants partent d'où se trouve le mage, dans la direction du premier.
func _follow_up(sim: MatchSim) -> void:
	if salvo_left <= 0:
		return
	if stun_t > 0:   # frappé, il lâche sa salve
		salvo_left = 0
		return
	salvo_t -= 1
	if salvo_t > 0:
		return
	salvo_t = sim.t.triaina_gap
	salvo_left -= 1
	var s := Spell.new()
	s.owner = index
	s.mod = salvo.mod
	s.salvo = salvo.id
	s.pos = Arena.wrap(chest())
	s.dir = salvo_dir
	s.speed = sim.t.lethal_speed
	s.radius = salvo.radius
	s.homing = salvo.homing
	s.low = salvo.low
	s.life = salvo.max_life
	s.max_life = s.life
	sim.add_spell(s)
	sim.emit("salve", {"joueur": index, "sort": s.id, "pos": s.pos, "dir": s.dir})


## Forte aide à la visée : si un rival visible est dans le secteur visé, on tire pile dessus.
func aim(sim: MatchSim, wanted: Vector2) -> Vector2:
	var best := INF
	var out := wanted
	var cone := sim.t.assist_cone * sim.assist(index)
	if cone <= 0.0:
		return wanted
	var through := lethal_ready() and has("logchi")
	for target in sim.targets(index, low):
		for d in Arena.paths(chest(), target):
			var a := absf(rad_to_deg(wanted.angle_to(d)))
			if a > cone or d.length() > sim.t.assist_range or d.length() < 1.0:
				continue
			var score := d.length() + a * 3.0
			if score < best and (through or sim.arena.ray_clear(chest(), d)):
				best = score
				out = d.normalized()
	return out


func blocked(sim: MatchSim, s: Spell) -> void:
	sim.emit("blocage", {"joueur": index, "de": s.owner, "sort": s.id, "pos": s.pos,
		"mortel": s.lethal, "ecart": shield_age})
	shield_age = -1
	shield_cd = sim.t.shield_block_cooldown
	guard_t = sim.t.guard_grace
	guard_perfect = false
	vx = s.dir.x * sim.t.block_recoil
	vy = minf(vy, -1.0)
	move_lock = 8


func parried() -> void:
	guard_t = 8
	guard_perfect = true
	shield_age = -1
	shield_cd = 0
	lethal_cd = 0
	nuisance_cd = 0
	parry_anim = 18


## Un choc interrompt tout : prise, plongeon, glissade, incantation.
func _let_go() -> void:
	ledge = 0
	dive = false
	sliding = false
	cast_t = 0


## Projeté et sonné. Déjà sonné, on ne peut pas l'être indéfiniment.
func _daze(sim: MatchSim) -> void:
	if stun_t == 0:
		pushed = stun_immune == 0
		push_t = 0
		drop = 0.0
		stun_t = sim.t.push_stun if pushed else sim.t.push_stun_short


## Sort faible : fige en l'air, repousse et sonne au sol. Une statue de glace se brise.
func harass(sim: MatchSim, by: int, dir: Vector2) -> void:
	_let_go()
	sim.reward(by, index)
	if has("aigis"):
		_break_aigis(sim, by, "sort_faible", dir)
		return
	_lose_bonuses(sim, by)
	if frozen_t > 0:
		shatter(sim, by)
		return
	shield_age = -1
	if on_ground or stun_t > 0 or freeze_immune > 0 or stun_immune > 0:
		var side := signf(dir.x) if absf(dir.x) > 0.1 else float(-facing)
		vx = side * sim.t.push_speed
		vy = -sim.t.push_lift
		on_ground = false
		_daze(sim)
		sim.emit("othisi", {"joueur": index, "par": by, "pos": center()})
	else:
		frozen_t = sim.t.freeze_ticks
		sim.emit("pagos", {"joueur": index, "par": by, "pos": center()})


## Protection levée, ou qui vient de servir.
func covered() -> bool:
	return shield_age >= 0 or guard_t > 0


## Onde de choc : projette et sonne comme Othisi, mais loin de l'impact, et sans toucher aux bonus.
func blast(sim: MatchSim, by: int, away: Vector2, push: float) -> void:
	if frozen_t > 0:
		shatter(sim, by)
		return
	_let_go()
	vx = away.x * push
	vy = minf(away.y * push, -sim.t.push_lift)
	on_ground = false
	if covered():   # protégé : repoussé, mais pas sonné
		move_lock = 8
	elif by != index or sim.t.ekrixi_self_stun:
		_daze(sim)
	else:
		can_dash = true
		move_lock = 14
	sim.emit("souffle", {"joueur": index, "par": by, "pos": center()})


## Seismos : le même souffle, qui emporte aussi les bonus comme un sort faible. Aigis encaisse à leur place.
func tremor(sim: MatchSim, by: int, away: Vector2, push: float) -> void:
	if not covered():
		sim.reward(by, index)
		if has("aigis"):
			_let_go()
			_break_aigis(sim, by, "seisme", away)
			return
		_lose_bonuses(sim, by)
	blast(sim, by, away, push)


## Figé, le moindre contact ou sort brise le mage comme une statue de glace.
func shatter(sim: MatchSim, by: int) -> void:
	strike(sim, by, "statue", Vector2.ZERO)


## Un sort faible ou l'onde de Seismos chasse les bonus durables. C'est la seule façon de les perdre en vie.
func _lose_bonuses(sim: MatchSim, by: int) -> void:
	var lost := mods.filter(func(id: String) -> bool: return not Mods.is_spell(id) and id != "aigis")
	for id: String in lost:
		drop_mod(id)
	if not lost.is_empty():
		sim.emit("bonus_perdu", {"joueur": index, "par": by, "bonus": lost, "pos": center()})


func _break_aigis(sim: MatchSim, by: int, cause: String, dir: Vector2) -> void:
	drop_mod("aigis")
	lethal_cd = maxi(lethal_cd, sim.lethal_cooldown(index))
	if frozen_t > 0:
		frozen_t = 0
		freeze_immune = sim.t.freeze_immunity
	invuln_t = sim.t.aigis_grace
	vx = dir.x * 2.0
	vy = -1.5
	sim.emit("aigis_brise", {"joueur": index, "par": by, "cause": cause, "pos": center()})


## Phygi : un dash part tout seul, dans la direction tenue, sinon à travers l'attaque.
func _escape(sim: MatchSim, by: int, dir: Vector2) -> void:
	drop_mod("phygi")
	var held := Intent.dir(prev)
	dash_dir = Vector2(held).normalized() if held != Vector2i.ZERO else Vector2(-signf(dir.x) if dir.x != 0.0 else float(facing), 0)
	if sim.arena.rect_hits(x + roundi(dash_dir.x * 12.0), y + roundi(dash_dir.y * 12.0), WIDTH, height):
		dash_dir = -dash_dir if held != Vector2i.ZERO else Vector2.UP
	dash_t = sim.t.dash_ticks
	invuln_t = sim.t.dash_ticks + sim.t.phygi_grace
	_let_go()
	shield_age = -1
	sim.emit("evasion", {"joueur": index, "par": by, "pos": center(), "dir": dash_dir})


## Coup mortel. Phygi l'esquive si le mage est libre de ses mouvements ; Aigis arrête tout sauf un écrasement.
func strike(sim: MatchSim, by: int, cause: String, dir: Vector2) -> void:
	if frozen_t > 0:   # la glace éclate, quel que soit le coup
		sim.emit("bris", {"joueur": index, "par": by, "pos": center()})
	if has("phygi") and frozen_t == 0 and stun_t == 0:
		_escape(sim, by, dir)
	elif has("aigis") and cause != "ecrasement":
		_break_aigis(sim, by, cause, dir)
	elif lives > 1:
		lives -= 1
		if frozen_t > 0:
			frozen_t = 0
			freeze_immune = sim.t.freeze_immunity
		stun_t = 0
		cast_t = 0
		lethal_cd = maxi(lethal_cd, 60)
		invuln_t = sim.t.boss_grace
		vx = dir.x * 2.5
		vy = -2.6
		sim.emit("touche", {"joueur": index, "par": by, "cause": cause, "pos": center(), "vies": lives})
	else:
		kill(sim, by, cause, dir)


func kill(sim: MatchSim, by: int, cause: String, dir: Vector2) -> void:
	alive = false
	_let_go()
	pushed = false
	revive_t = 0
	rising = false
	down_t = 0
	sim.count_kill(by, index)
	frozen_t = 0
	dash_t = 0
	stun_t = 0
	shield_age = -1
	wall = 0
	vx = dir.x * 2.5
	vy = -2.4
	sim.emit("mort", {"joueur": index, "par": by, "cause": cause, "pos": center(), "adversaire": index >= sim.players})


func state() -> Array:
	return [team, kind, lives, cast_t, ward_cd, spawn_t, height, ledge, dive, sliding, x, y, rx, ry, vx, vy, alive, facing, lethal_cd, nuisance_cd, shield_age, shield_cd,
		dash_t, dash_cd, frozen_t, stun_t, guard_t, portal_cd, invuln_t, stun_immune, pushed, push_t, rush_t, revive_t, salvo_left, salvo_t, aigis_salvo, reveal_t, flap_cd, charges, mods]
