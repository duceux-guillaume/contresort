extends SceneTree
## Refait un combat depuis son log : ./contresort.sh rejouer <log> [tick]
## Avec un tick, affiche l'état des mages à ce moment-là.

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var r := Replay.open(args[0])
	if r.error != "":
		print(r.error)
		quit(2)
		return
	print("Version %s, %d joueurs, %d ticks, marqueurs de bug : %s" % [r.version, r.players.size(), r.last_tick, r.marks])
	r.seek(int(args[1]) if args.size() > 1 else r.last_tick)
	print("Tick %d, manche %d, scores %s" % [r.sim.tick, r.sim.round_no, r.sim.scores])
	for w in r.sim.wizards:
		print("  J%d vivant=%s pos=(%d,%d) v=(%.2f,%.2f) sol=%s mur=%d mortel=%d protection=%d dash=%d gel=%d" % [
			w.index + 1, w.alive, w.x, w.y, w.vx, w.vy, w.on_ground, w.wall, w.lethal_cd, w.shield_age, w.dash_t, w.frozen_t])
	if r.diverged_at >= 0:
		print("DIVERGENCE au tick %d : la simulation a changé depuis ce log" % r.diverged_at)
	else:
		print("Rejeu fidèle")
	quit(1 if r.diverged_at >= 0 else 0)
