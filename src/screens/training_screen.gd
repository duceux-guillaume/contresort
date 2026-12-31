class_name TrainingScreen extends Screen
## Bac à sable : essayer un modificateur contre un rival immobile ou actif.

var mod := ""
var device := ""
var rival_active := false
var rival_kind := ""         ## cet adversaire de survie remplace le rival
var sim: MatchSim
var view := GameView.new()

var _robot := Bot.new(1, 1)
var _dead := [0, 0]
var _wait := 0
var _debt := 0.0
var _overlay := Node2D.new()


func _init(p_mod: String, p_device: String, p_foe := "") -> void:
	rival_kind = p_foe
	mod = p_mod
	device = p_device
	var arena := ArenaGen.fallback()
	sim = MatchSim.sandbox(arena, [arena.spawns[0], arena.spawns[2]] if rival_kind == "" else [arena.spawns[0]])
	if rival_kind != "":
		sim.survival = Survival.new()
		sim.wizards[0].team = 0
	if mod != "" and Mods.ALL[mod].type == "arene":
		sim.set_arena_mod(mod)


func _ready() -> void:
	add_child(view)
	add_child(_overlay)
	_overlay.draw.connect(_draw_overlay)
	view.setup(sim, [SkinLib.ids()[0], SkinLib.ids()[1]].slice(0, sim.wizards.size()))
	main.hub.sample(device)


func _physics_process(delta: float) -> void:
	_debt += sim.time_rate()
	if _debt >= 1.0:
		_debt -= 1.0
		tick()
	Sound.music_rate(0.8 if sim.time_rate() < 1.0 else 1.0)
	view.advance(delta * sim.time_rate())
	_overlay.queue_redraw()


func tick() -> void:
	_refill()
	sim.phase_t += 1   # le bac à sable n'a pas de manche, mais Chronos suit cette horloge
	var masks := PackedInt32Array([main.hub.sample(device)])
	if rival_kind == "":
		masks.append(_robot.decide(sim) if rival_active else 0)
	elif Survival.foes(sim).is_empty():
		_wait += 1
		if _wait > 50:
			_wait = 0
			sim.survival.spawn(sim, rival_kind)
	sim.step(masks)
	view.consume()
	for i in sim.players:
		_dead[i] = 0 if sim.wizards[i].alive else _dead[i] + 1
		if _dead[i] > 60:
			sim.respawn(i)


## Redonne le bonus dès qu'il est consommé.
func _refill() -> void:
	var w := sim.wizards[0]
	if mod == "" or not w.alive:
		return
	if Mods.ALL[mod].type == "sort":
		w.lethal_cd = mini(w.lethal_cd, 45)
		if w.spell_mod == "":
			w.give(sim, mod)
	elif Mods.ALL[mod].type == "joueur" and not mod in w.bonuses():
		_wait += 1
		if _wait > 45:
			_wait = 0
			w.give(sim, mod)


func on_bug() -> void:
	if rival_kind != "":
		sim.survival.spawn(sim, rival_kind)
		return
	rival_active = not rival_active


func on_pause() -> void:
	main.go(ModsScreen.new() if rival_kind == "" else RivalsScreen.new())


func _draw_overlay() -> void:
	var label := "Entraînement libre" if mod == "" else "%s : %s" % [Mods.ALL[mod].nom, Mods.ALL[mod].texte]
	var hint := "F9 / Select : rival %s" % ("actif" if rival_active else "immobile")
	if rival_kind != "":
		label = "%s : %s" % [Rivals.ALL[rival_kind].nom, Rivals.ALL[rival_kind].texte]
		hint = "F9 / Select : en appeler un de plus"
	UI.text(_overlay, Vector2(192, 26), label, 10, UI.GOLD if mod == "" else Mods.color(mod), 0)
	UI.text(_overlay, Vector2(192, 213), hint + "      Échap / Start : retour", 7, UI.INK, 0)
