class_name Hud extends Node2D
## Scores, vagues, annonces et mots. Lit la simulation à travers la vue.

const CENTER := Arena.W * 0.5

var view: GameView
var banner := ["", Color.WHITE, 0.0]   # texte, couleur, vie


const ROMAN := [[50, "L"], [40, "XL"], [10, "X"], [9, "IX"], [5, "V"], [4, "IV"], [1, "I"]]


## Chiffres à empattements : dans la police du jeu, un I n'est qu'une barre.
const DIGITS := {
	"I": ["####", ".##.", ".##.", ".##.", ".##.", ".##.", ".##.", ".##.", "####"],
	"V": ["###.###", ".#...#.", ".#...#.", ".##.##.", "..#.#..", "..#.#..", "..###..", "...#...", "...#..."],
	"X": ["###.###", ".##.##.", "..#.#..", "..###..", "...#...", "..###..", "..#.#..", ".##.##.", "###.###"],
	"L": ["####..", ".##...", ".##...", ".##...", ".##...", ".##...", ".##..#", ".##..#", "######"],
}


static func roman(n: int) -> String:
	var out := ""
	for step: Array in ROMAN:
		while n >= step[0]:
			out += step[1]
			n -= step[0]
	return out


static func _roman_width(n: int) -> float:
	var w := -1.0
	for c in roman(n):
		w += DIGITS[c][0].length() + 1.0
	return w


## Nombre romain, coin haut gauche en at.
func _roman(at: Vector2, n: int, color: Color) -> void:
	at = at.round()
	for pass_no in 2:   # contour, puis chiffre
		var x := at.x
		for c in roman(n):
			var rows: Array = DIGITS[c]
			for y in rows.size():
				var row: String = rows[y]
				for k in row.length():
					if row[k] == "#":
						var dot := Rect2(x + k, at.y + y, 1, 1)
						draw_rect(dot.grow(1) if pass_no == 0 else dot, Color(0.03, 0.02, 0.08, color.a) if pass_no == 0 else color)
			x += rows[0].length() + 1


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
	if sim.points_to_win <= 0:
		return
	if sim.melee():
		_kills(sim)
		if sim.locked:
			return
		var left := maxi(0, sim.t.melee_limit - sim.phase_t) / 60
		if left < 60 and sim.phase == MatchSim.Phase.PLAY:
			UI.text(self, Vector2(CENTER, 34), "%d" % left if left > 0 else "Mort subite", 9, UI.GOLD, 0)
		return
	var sides := 2 if sim.team_play() else sim.players
	for i in sides:
		var x := _slot(i, sides)
		var c := SkinLib.TEAM_COLORS[i] if sim.team_play() else view.color(i)
		var w := sim.points_to_win * 6
		if sim.team_play():
			UI.text(self, Vector2(x - w * 0.5 - 3, 9), SkinLib.TEAM_NAMES[i], 7, c, 1)
		else:
			UI.text(self, Vector2(x - w * 0.5 - 3, 9), "J%d" % (i + 1), 7, c if sim.wizards[i].alive else Color(c.lightened(0.25), 0.6), 1)
		for k in sim.points_to_win:
			var r := Rect2(x - w * 0.5 + k * 6, 4, 4, 4)
			draw_rect(r.grow(1), Color(0, 0, 0, 0.6))
			draw_rect(r, c if k < sim.scores[i] else Color(1, 1, 1, 0.15))


func _kills(sim: MatchSim) -> void:
	for i in sim.players:
		var score := "%d / %d" % [sim.scores[i], sim.points_to_win] if sim.melee() else str(sim.kills[i])
		var c := view.color(i)
		UI.text(self, Vector2(_slot(i, sim.players), 10), "J%d  %s" % [i + 1, score], 7, c if sim.wizards[i].alive else Color(c.lightened(0.25), 0.6), 0)


func _survival(sim: MatchSim) -> void:
	_kills(sim)
	# Le numéro de vague et le médaillon d'arène forment un seul groupe centré.
	# Pendant l'annonce, c'est la carte qui porte le numéro.
	var shown := not sim.survival.announced(sim) and sim.survival.wave > 0
	var w0 := _roman_width(sim.survival.wave) if shown else 0.0
	var badge := 21.0 if sim.arena_mod != "" else 0.0
	var gap := 5.0 if shown and badge > 0.0 else 0.0
	var left := CENTER - (w0 + gap + badge) * 0.5
	if shown:
		_roman(Vector2(left, 7), sim.survival.wave, UI.GOLD)
	_arena_mod(sim, left + w0 + gap + badge * 0.5)
	for w in sim.wizards:
		if w.max_lives > 1 and w.alive:
			for k in w.max_lives:
				var r := Rect2(CENTER + (k - w.max_lives * 0.5) * 16, 206, 14, 4)
				draw_rect(r.grow(1), Color(0, 0, 0, 0.7))
				draw_rect(r, SkinLib.RIVAL_COLOR if k < w.lives else Color(1, 1, 1, 0.15))
	if sim.phase == MatchSim.Phase.PLAY and sim.survival.announced(sim):
		_card(sim)
	elif banner[2] > 0.0:
		UI.text(self, Vector2(CENTER, 92), banner[0], 11, Color(banner[1], minf(1.0, banner[2] * 3.0)), 0)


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
	var w := maxf(80.0, kinds.size() * 50.0 + 16.0)
	var box := Rect2(CENTER - w * 0.5, 34 - (1.0 - a) * 8.0, w, 74)
	draw_rect(box, Color(UI.PANEL, 0.82 * a))
	draw_rect(box, Color(edge, a), false, 1.0)
	_roman(Vector2(CENTER - _roman_width(s.wave + 1) * 0.5, box.position.y + 6), s.wave + 1, Color(edge, a))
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
	var head := "Manche %d" % sim.round_no if not sim.melee() else "Mêlée"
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
	if sim.melee():
		return
	var left := (sim.t.round_limit - sim.phase_t) / 60 + 1
	if left <= 10:
		UI.text(self, Vector2(CENTER, 40), str(left), 18, UI.GOLD, 0)


func _round_end(sim: MatchSim) -> void:
	if sim.locked:
		var tie := sim.winner < 0
		UI.text(self, Vector2(CENTER, 100), "Égalité" if tie else ("%s remporte la manche" if not sim.melee() else "%s !") % view.winner_name(), 18, UI.INK if tie else view.winner_color(), 0)
