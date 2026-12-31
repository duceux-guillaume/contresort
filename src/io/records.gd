class_name Records
## Meilleure vague atteinte en survie, par nombre de joueurs.

static var file := "user://records.cfg"


static func best(players: int) -> int:
	var c := ConfigFile.new()
	c.load(file)
	return c.get_value("sorciers", str(players), 0)


## Renvoie vrai si c'est un nouveau record.
static func submit(players: int, wave: int) -> bool:
	if wave <= best(players):
		return false
	var c := ConfigFile.new()
	c.load(file)
	c.set_value("sorciers", str(players), wave)
	c.save(file)
	return true
