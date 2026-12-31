class_name TrainingScreen extends Screen
## Bac à sable : essayer un modificateur contre un novice qui tire, un bot complet ou une cible immobile.

const RIVALS := ["novice qui tire", "bot complet", "immobile"]

var mod := ""
var device := ""
var rival := 0              ## voir RIVALS
var rival_kind := ""         ## cet adversaire de survie remplace le rival
var sim: MatchSim
var view := GameView.new()

var _robot: Bot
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
	_set_rival()
	if mod != "" and Mods.ALL[mod].type == "arene":
		sim.set_arena_mod(mod)
	elif mod != "":
		sim.t.durable_delay = 90
		sim.options = {"durables": [[mod], [mod]].slice(0, sim.players)}   # l'adversaire a le même


## Le novice vient à portée, montre son geste, puis tire : de quoi travailler l'esquive et le renvoi.
func _set_rival() -> void:
	if rival_kind != "":
		return
	var novice: Dictionary = Rivals.ALL.novice
	_robot = Bot.new(1, 1, novice.bot.merged({"floor": false, "press": 1.2, "patrol": 0.1, "distance": 80.0}, true) if rival == 0 else "moyen")
	sim.wizards[1].windup = novice.windup if rival == 0 else 0
	sim.wizards[1].assisted = rival != 0


func _ready() -> void:
	add_child(view)
	add_child(_overlay)
	_overlay.draw.connect(_draw_overlay)
	view.setup(sim, [{"skin": SkinLib.ids()[0]}, {"skin": SkinLib.rival("novice", 0)}].slice(0, sim.wizards.size()))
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
	if sim.wizards[0].spell_mod() != "":
		sim.wizards[0].lethal_cd = mini(sim.wizards[0].lethal_cd, 45)
	sim.phase_t += 1   # le bac à sable n'a pas de manche, mais Chronos suit cette horloge
	var masks := PackedInt32Array([main.hub.sample(device)])
	if rival_kind == "":
		masks.append(_robot.decide(sim) if rival < 2 else 0)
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
			_set_rival()


func on_extra() -> void:
	if rival_kind != "":
		sim.survival.spawn(sim, rival_kind)
		return
	rival = (rival + 1) % RIVALS.size()
	_set_rival()


func on_pause() -> void:
	main.go(ModsScreen.new() if rival_kind == "" else RivalsScreen.new())


func _draw_overlay() -> void:
	var label := "Entraînement libre" if mod == "" else "%s : %s" % [Mods.ALL[mod].nom, Mods.ALL[mod].texte]
	var hint := "Tab / stick droit : rival %s" % RIVALS[rival]
	if rival_kind != "":
		label = "%s : %s" % [Rivals.ALL[rival_kind].nom, Rivals.ALL[rival_kind].texte]
		hint = "Tab / stick droit : en appeler un de plus"
	UI.text(_overlay, Vector2(192, 26), label, 10, UI.GOLD if mod == "" else Mods.color(mod), 0)
	UI.text(_overlay, Vector2(192, 213), hint + "      Échap / Start : retour", 7, UI.INK, 0)
