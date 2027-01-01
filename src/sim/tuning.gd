class_name Tuning extends RefCounted
## TOUTES les valeurs de gameplay. Unités : pixels et ticks (60 ticks = 1 seconde).
## Le log de combat en garde une copie : un vieux combat se rejoue avec ses réglages d'origine.

# --- Déplacements ---
var run_speed := 1.6
var ground_accel := 0.3
var ground_friction := 0.3
var air_accel := 0.18
var gravity := 0.2
var jump_speed := 4.2          ## hauteur = vitesse² / (2 × gravité), soit ~44 px (3,6 cases)
var jump_cut := 0.5            ## vitesse gardée si on relâche le saut tôt
var max_fall := 3.2
var fast_fall := 4.4           ## en tenant bas
var coyote_ticks := 5
var jump_buffer_ticks := 6
var wall_slide_speed := 1.0
var wall_jump_x := 2.3
var wall_jump_y := 3.9
var wall_jump_lock := 8
var stomp_bounce := 3.3

# --- Dash ---
var dash_speed := 4.6
var dash_ticks := 10
var dash_cooldown := 32
var dash_exit := 0.45
var dash_up_exit := 0.8        ## vers le haut, l'élan continue
var dive_speed := 6.0          ## vers le bas, on plonge jusqu'au sol
var slide_speed := 4.4         ## dash baissé
var slide_ticks := 12          ## à peine plus loin qu'un dash debout
var dash_jump := 3.9           ## vitesse d'un saut lancé par un dash au sol, debout ou baissé
var dash_jump_grace := 6       ## ticks après le dash où le saut en garde encore l'élan
var air_drag := 0.05           ## en l'air, l'élan au-delà de la course s'use doucement tant qu'on pousse dans son sens

# --- Accroupi et rebords ---
var crouch_friction := 0.12
var crawl_speed := 0.6
var ledge_cooldown := 14

# --- Keravnos : sort mortel ---
var lethal_cooldown := 150
var lethal_speed := 5.5
var lethal_life := 130
var lethal_radius := 3.0

# --- Nuisance : Othisi (au sol) / Pagos (en l'air) ---
var nuisance_cooldown := 30
var nuisance_speed := 6.5
var nuisance_life := 130        ## file jusqu'au premier obstacle
var nuisance_radius := 2.5
var nuisance_chain := 6        ## sort faible réussi : le mortel est prêt, après ce court délai
var push_speed := 3.6
var push_lift := 1.6
var push_stun := 26            ## glissade puis étourdissement
var slam_stun := 44            ## assommé contre un mur ou après une chute : plus long que le gel
var slam_speed := 1.2          ## élan minimal pour s'assommer contre un mur
var slam_drop := 30.0          ## hauteur de chute, en pixels
var fall_stun := 75            ## projeté dans le vide, il se reprend en l'air après ce délai
var stun_friction := 0.2       ## au sol ; en l'air 0,08
var stun_immunity := 60        ## après avoir été sonné : repoussé, mais à peine sonné
var push_stun_short := 10
var freeze_ticks := 36
var freeze_immunity := 60      ## après un gel, on est repoussé au lieu d'être regelé

# --- Aide à la visée ---
var assist_cone := 24.0        ## degrés autour de la direction choisie
var assist_range := 230.0
var homing_turn := 2.2         ## degrés par tick, en vol
var homing_cone := 55.0
var homing_range := 150.0
var assist_levels := [0.0, 0.5, 1.0, 1.6]   ## aide choisie dans les règles : aucune, légère, normale, forte

# --- Aspida (protection) / Nemesis (renvoi parfait) ---
var shield_ticks := 16
var parry_window := 5          ## + ~2 ticks de grâce quand le sort touche déjà le bouclier = 0,12 s
var shield_radius := 13.0
var shield_miss_cooldown := 48
var shield_block_cooldown := 20
var block_recoil := 2.6
var reflect_boost := 1.25
var reflect_max_speed := 12.0

var guard_grace := 8           ## la protection couvre encore les tirs groupés après un premier impact

# --- Contacts entre mages ---
var bump_speed := 1.9
var bump_lock := 6
var steal_cooldown := 60      ## un sort volé ne se reprend pas dans la même bousculade
var steal_speed := 0.8         ## élan minimal vers l'allié
var body_parry_window := 7     ## contre parfait d'un dash ou d'un écrasement
var repel_speed := 3.2
var repel_stun := 12
var repel_perfect_speed := 5.6
var repel_perfect_stun := 22

# --- Coffres ---
var chest_first := 240
var chest_every := 360
var chest_max := 2

# --- Modificateurs de sort ---
var spell_charges := 3         ## Keravnos modifiés par coffre
var ekrixi_radius := 40.0      ## tue à découvert
var ekrixi_wave := 76.0        ## l'onde repousse et sonne, même à travers un mur, lanceur compris
var ekrixi_push := 4.6
var ekrixi_self_stun := true   ## le lanceur est sonné lui aussi
var logchi_walls := 1
var echo_bounces := 3
var triaina_shots := 3
var triaina_gap := 3            ## ticks entre deux tirs
var kynigos_speed := 3.2
var kynigos_turn := 5.0
var kynigos_corner := 24.0     ## degrés par tick pour contourner un mur
var kynigos_life := 400

# --- Modificateurs de joueur ---
var skia_reveal := 70          ## après un tir ; moitié moins après un dash
var hermes_speed := 1.45
var aigis_grace := 40
var hermes_flap := 3.4         ## élan d'un coup d'ailes, soit ~29 px ; un saut en vaut 44
var hermes_flap_every := 12    ## entre deux coups d'ailes
var seismos_wave := 52.0       ## l'onde repousse et sonne, sans tuer
var seismos_push := 3.8
var seismos_recoil := 1.2
var phygi_grace := 8           ## après le dash qui sauve
var durable_delay := 1200      ## banc d'essai : retour d'un bonus de sorcier perdu

# --- Modificateurs d'arène ---
var arena_mod_chance := 0.4    ## à partir de la 2e manche
var selene_gravity := 0.5
var aiolos_force := 0.14
var aiolos_period := 300
var portal_radius := 9.0
var portal_cooldown := 20
var chronos_period := 600
var chronos_ticks := 240       ## soit 9 s à l'écran, au ralenti
var chronos_rate := 0.45

# --- Tuiles spéciales ---
var ice_grip := 0.13           ## part de l'adhérence normale sur la glace
var fragile_ticks := 40        ## temps avant qu'une dalle fissurée cède
var fragile_back := 420        ## puis avant qu'elle se reforme

# --- Réanimation (survie, équipes) ---
var revive_ticks := 90         ## 1,5 s : debout à côté d'un allié tombé, ou seul en fin de vague
var revive_lift := 16.0        ## hauteur de lévitation du corps
var revive_reach := 18.0
var revive_grace := 75

# --- Mêlée ---
var respawn_ticks := 100
var melee_limit := 18000       ## 5 min, puis la première avance gagne

# --- Survie ---
var survival_cooldown := 0.5   ## recharge du sort mortel, par rapport au duel
var ward_recovery := 75        ## Gardien : sans bouclier après un blocage
var boss_grace := 70           ## Archimage : invulnérable après une vie perdue
var spawn_ticks := 50
var wave_pause := 480          ## répit entre deux vagues (8 s)
var wave_card := 270           ## dont l'annonce de la suivante, à la fin
var wave_patience := 1200     ## après 20 s, même les novices viennent chercher les joueurs

# --- Collision de deux Keravnos ---
var clash_distance := 8.0
var clash_radius := 64.0
var clash_push := 4.2

# --- Manche ---
var intro_ticks := 70
var round_limit := 5400        ## 90 s puis égalité
var settle_ticks := 45         ## délai où le survivant peut encore mourir
var round_end_ticks := 140


func to_dict() -> Dictionary:
	var out := {}
	for p: Dictionary in get_script().get_script_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			out[p.name] = get(p.name)
	return out


static func from_dict(d: Dictionary) -> Tuning:
	var t := Tuning.new()
	for key: String in t.to_dict():
		if d.has(key):
			# Le JSON transforme les entiers en flottants : on rétablit le type.
			t.set(key, type_convert(d[key], typeof(t.get(key))))
	return t
