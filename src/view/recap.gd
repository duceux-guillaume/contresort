class_name Recap
## Récapitulatifs : un petit tableau entre deux vagues, une carte par joueur à la fin d'une partie.

const CARD := Vector2(88, 146)
const NAME_X := 9.0     ## nom du badge, à droite de son dessin
const NAME_SIZE := 6


static func _value(d: Dictionary, key: String) -> String:
	return str(int(d.get(key, 0)))


## Fin de vague. alpha : apparition et disparition.
static func wave(ci: CanvasItem, view: GameView, stats: Stats, allies: bool, alpha: float) -> void:
	var rows := Stats.rows(allies)
	var count := stats.wave.size()
	var box := Rect2(Arena.W * 0.5 - 40 - count * 14, 30, 80 + count * 28, 20 + rows.size() * 11)
	ci.draw_rect(box, Color(UI.PANEL, 0.8 * alpha))
	ci.draw_rect(box, Color(UI.GOLD, alpha), false, 1.0)
	for i in count:
		var x := box.position.x + 80 + i * 28
		ci.draw_rect(Rect2(x - 3, box.position.y + 6, 6, 3), Color(view.color(i), alpha))
		for k in rows.size():
			UI.text(ci, Vector2(x, box.position.y + 22 + k * 11), _value(stats.wave[i], rows[k][0]), 8, Color(view.color(i), alpha), 0)
	for k in rows.size():
		UI.text(ci, box.position + Vector2(10, 22 + k * 11), rows[k][1], 8, Color(UI.INK, alpha))


## Fin de partie. badges : trois identifiants par joueur ; fresh : ceux qui entrent dans la collection ; age : secondes depuis l'ouverture.
static func finale(ci: CanvasItem, view: GameView, stats: Stats, badges: Array, fresh: Array, allies: bool, age: float) -> void:
	var rows := Stats.rows(allies)
	var count := stats.players.size()
	for i in count:
		var c := view.color(i)
		var at := Vector2(Arena.W * 0.5 + (i - count * 0.5) * (CARD.x + 6) + 3, 32)
		var won := view.sim.survival == null and view.sim.winner == view.sim.wizards[i].team
		UI.panel(ci, Rect2(at, CARD), UI.GOLD if won else c)
		var a := view.anim_of(i, "victoire" if won or view.sim.survival else "repos")
		UI.sprite(ci, a, SkinLib.frame_at(a, view.clock), at + Vector2(CARD.x * 0.5, 37))
		UI.text(ci, at + Vector2(6, 11), "J%d" % (i + 1), 8, c)
		for k in rows.size():
			var y := at.y + 47 + k * 9
			UI.text(ci, Vector2(at.x + 7, y), rows[k][1], 7, UI.DIM)
			UI.text(ci, Vector2(at.x + CARD.x - 7, y), _value(stats.players[i], rows[k][0]), 8, UI.INK, 1)
		for k: int in badges[i].size():
			var id: String = badges[i][k]
			var pop := clampf((age - 0.5 - k * 0.45) * 5.0, 0.0, 1.0)   # ils arrivent un par un
			if pop <= 0.0:
				continue
			var p := at + Vector2(12, 93 + k * 19)
			Icons.small(ci, p, id, 1.0 + 0.6 * (1.0 - pop), pop)
			UI.text(ci, p + Vector2(NAME_X, 2.5), Badges.ALL[id].nom, NAME_SIZE, Color(Badges.color(id), pop))
			if id in fresh[i]:
				ci.draw_rect(Rect2(p - Vector2(8, 8), Vector2(CARD.x - 8, 17)), Color(UI.GOLD, pop * (0.5 + 0.5 * sin(age * 6.0))), false, 1.0)
