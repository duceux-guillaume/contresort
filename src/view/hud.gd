class_name Hud extends Node2D
## Scores, vagues, annonces et mots. Lit la simulation à travers la vue.

const CENTER := Arena.W * 0.5

var view: GameView
var banner := ["", Color.WHITE, 0.0]   # texte, couleur, vie


func _init(p_view: GameView) -> void:
	view = p_view


func announce(s: String, c: Color) -> void:
	banner = [s, c, 1.0]


func advance(delta: float) -> void:
	banner[2] = maxf(0.0, banner[2] - delta * 0.55)
	queue_redraw()


func _draw() -> void:
	var sim := view.sim
	if sim == null:
		return
	if sim.survival:
		_survival(sim)
	else:
		_scores(sim)
	match sim.phase:
		MatchSim.Phase.INTRO: _intro(sim)
		MatchSim.Phase.PLAY: _play(sim)
		MatchSim.Phase.ROUND_END: _round_end(sim)
	if sim.time_rate() < 1.0:
		draw_rect(Rect2(0, 0, Arena.W, Arena.H), Color(1.0, 0.75, 0.35, 0.10))
		UI.text(self, Vector2(CENTER, 52), "CHRONOS", 14, Mods.color("chronos"), 0)
	view.fx.draw_words(self)


## Le milieu reste toujours libre, pour la vague et le médaillon d'arène.
func _slot(i: int, n: int) -> float:
	if n <= 2:
		return [84.0, Arena.W - 84.0][i]
	return [48.0, 132.0, Arena.W - 132.0, Arena.W - 48.0][i]


## Modificateur de l'arène en cours : un médaillon au sommet, toujours au même endroit.
func _arena_mod(sim: MatchSim, x: float) -> void:
	if sim.arena_mod != "" and sim.phase != MatchSim.Phase.INTRO:
		var beat := 1.0 + 0.05 * sin(view.clock * 3.0)
		Icons.medal(self, Vector2(x, 12), sim.arena_mod, beat)


func _scores(sim: MatchSim) -> void:
	_arena_mod(sim, CENTER)
	for i in sim.players:
		var x := _slot(i, sim.players)
		var c := view.color(i)
		var w := sim.points_to_win * 6
		if sim.points_to_win <= 0:
			continue
		UI.text(self, Vector2(x - w * 0.5 - 3, 9), "J%d" % (i + 1), 7, c if sim.wizards[i].alive else Color(c, 0.4), 1)
		for k in sim.points_to_win:
			var r := Rect2(x - w * 0.5 + k * 6, 4, 4, 4)
			draw_rect(r.grow(1), Color(0, 0, 0, 0.6))
			draw_rect(r, c if k < sim.scores[i] else Color(1, 1, 1, 0.15))


func _survival(sim: MatchSim) -> void:
	for i in sim.players:
		var c := view.color(i)
		UI.text(self, Vector2(_slot(i, sim.players), 10), "J%d  %d" % [i + 1, sim.kills[i]], 7, c if sim.wizards[i].alive else Color(c, 0.4), 0)
	var shift := 14.0 if sim.arena_mod != "" else 0.0
	UI.text(self, Vector2(CENTER - shift, 11), "Vague %d" % maxi(1, sim.survival.wave), 8, UI.GOLD, 0)
	_arena_mod(sim, CENTER + 24)
	for w in sim.wizards:
		if w.max_lives > 1 and w.alive:
			for k in w.max_lives:
				var r := Rect2(CENTER + (k - w.max_lives * 0.5) * 16, 206, 14, 4)
				draw_rect(r.grow(1), Color(0, 0, 0, 0.7))
				draw_rect(r, SkinLib.RIVAL_COLOR if k < w.lives else Color(1, 1, 1, 0.15))
	if sim.phase == MatchSim.Phase.PLAY and sim.survival.announced(sim):
		_card(sim)
	elif banner[2] > 0.0:
		UI.text(self, Vector2(CENTER, 92), banner[0], 20, Color(banner[1], minf(1.0, banner[2] * 3.0)), 0)


## Annonce de la prochaine vague : qui arrive, combien, et le temps qui reste pour souffler.
func _card(sim: MatchSim) -> void:
	var s := sim.survival
	var total := float(sim.t.wave_card)
	var a := minf(1.0, minf((total - s.pause_t) / 18.0, s.pause_t / 14.0))
	var counts := {}
	for kind in s.queue:
		counts[kind] = counts.get(kind, 0) + 1
	var kinds: Array = Rivals.ALL.keys().filter(func(k: String) -> bool: return counts.has(k))
	var boss := kinds.has("archimage")
	var edge := SkinLib.RIVAL_COLOR if boss else UI.GOLD
	var w := maxf(176.0 if boss else 130.0, kinds.size() * 50.0 + 16.0)
	var box := Rect2(CENTER - w * 0.5, 34 - (1.0 - a) * 8.0, w, 74)
	draw_rect(box, Color(UI.PANEL, 0.82 * a))
	draw_rect(box, Color(edge, a), false, 1.0)
	UI.text(self, Vector2(CENTER, box.position.y + 14), ("VAGUE %d  ·  L'ARCHIMAGE" if boss else "VAGUE %d") % (s.wave + 1), 12, Color(edge, a), 0)
	for i in kinds.size():
		var kind: String = kinds[i]
		var x := CENTER + (i - (kinds.size() - 1) * 0.5) * 50.0
		var anim := SkinLib.anim(SkinLib.rival(kind, s.wave), "repos", 0)
		UI.sprite(self, anim, SkinLib.frame_at(anim, view.clock), Vector2(x, box.position.y + 50), 1, Vector2.ONE, Color(1, 1, 1, a))
		if counts[kind] > 1:
			UI.text(self, Vector2(x + 13, box.position.y + 48), "×%d" % counts[kind], 8, Color(UI.INK, a), 0)
		var fresh: bool = Rivals.ALL[kind].des == s.wave + 1
		UI.text(self, Vector2(x, box.position.y + 60), Rivals.ALL[kind].nom, 6, Color(UI.GOLD if fresh else UI.INK, a), 0)
		if fresh:
			UI.text(self, Vector2(x, box.position.y + 25), "NOUVEAU", 5, Color(UI.GOLD, a), 0)
	draw_rect(Rect2(box.position + Vector2(8, 67), Vector2((w - 16) * s.pause_t / total, 2)), Color(edge, a * 0.8))


func _intro(sim: MatchSim) -> void:
	for i in sim.players:
		UI.text(self, sim.wizards[i].foot() + Vector2(0, -30), "J%d" % (i + 1), 8, view.color(i), 0)
	var head := "Manche %d" % sim.round_no
	if sim.survival:
		head = "Nouvelle arène" if sim.round_no > 1 else "Survivez !"
	UI.text(self, Vector2(CENTER, 92), head, 20, UI.INK, 0)
	if sim.arena_mod != "":
		var info: Dictionary = Mods.ALL[sim.arena_mod]
		Icons.medal(self, Vector2(CENTER, 114), sim.arena_mod, 1.4)
		UI.text(self, Vector2(CENTER, 142), "%s : %s" % [info.nom, info.texte], 11, Mods.color(sim.arena_mod), 0)


func _play(sim: MatchSim) -> void:
	if sim.training or sim.survival:
		return
	if sim.phase_t < 30:
		UI.text(self, Vector2(CENTER, 104), "DUEL !", 28, UI.GOLD, 0)
	var left := (sim.t.round_limit - sim.phase_t) / 60 + 1
	if left <= 10:
		UI.text(self, Vector2(CENTER, 40), str(left), 18, UI.GOLD, 0)


func _round_end(sim: MatchSim) -> void:
	if sim.locked:
		var tie := sim.winner < 0
		UI.text(self, Vector2(CENTER, 100), "Égalité" if tie else "J%d remporte la manche" % (sim.winner + 1), 18, UI.INK if tie else view.color(sim.winner), 0)
