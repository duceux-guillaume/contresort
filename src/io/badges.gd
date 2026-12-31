class_name Badges
## Badges remis à la fin d'une partie, trois par joueur, d'après sa façon de jouer.
## Un badge reçu par un humain rejoint la collection, gardée sur la machine.

const PER_PLAYER := 3
## nom, texte (comment l'obtenir), couleur. icone : dessin d'Icons ; sinon, voir ART.
const ALL := {
	"serie": {"nom": "Tueur en série", "texte": "éliminer sans mourir", "couleur": "ff5a6e"},
	"rancunier": {"nom": "Rancunier", "texte": "tuer celui qui t'a tué", "couleur": "ff8a4a"},
	"rafale": {"nom": "Coup double", "texte": "deux morts en trois secondes", "couleur": "ffb45a"},
	"premier": {"nom": "Premier sang", "texte": "ouvrir le score", "couleur": "ff5a6e"},
	"gachette": {"nom": "Doigt qui gratte", "texte": "tirer sans arrêt", "couleur": "ffd76a"},
	"elite": {"nom": "Tireur d'élite", "texte": "ne presque jamais rater", "couleur": "7dffb0", "icone": "kynigos"},
	"petard": {"nom": "Pétard mouillé", "texte": "beaucoup de sorts, peu de morts", "couleur": "9fb4c8"},
	"peste": {"nom": "La peste", "texte": "harceler aux sorts faibles", "couleur": "b6e05a", "icone": "othisi"},
	"miroir": {"nom": "Miroir, miroir", "texte": "renvoyer des sorts", "couleur": "ffffff", "icone": "nemesis"},
	"mur": {"nom": "Mur porteur", "texte": "bloquer des sorts", "couleur": "8fb8ff", "icone": "aspida"},
	"mousse": {"nom": "Bouclier en mousse", "texte": "se protéger pour rien", "couleur": "ffb0d8"},
	"talon": {"nom": "Talon d'acier", "texte": "écraser des sorciers", "couleur": "d9a873"},
	"paillasson": {"nom": "Paillasson", "texte": "se faire écraser", "couleur": "b98a5a"},
	"artificier": {"nom": "Artificier", "texte": "tuer avec des sorts de coffre", "couleur": "ff7a3c", "icone": "ekrixi"},
	"tresor": {"nom": "Chasseur de trésor", "texte": "ouvrir des coffres", "couleur": "ffd76a"},
	"pickpocket": {"nom": "Pickpocket", "texte": "voler des sorts à un allié", "couleur": "c08cff"},
	"erreur": {"nom": "Erreur de cible", "texte": "tuer un allié", "couleur": "ff6fa8"},
	"ange": {"nom": "Ange gardien", "texte": "relever des alliés", "couleur": "fff2b0"},
	"boomerang": {"nom": "Auto-allumé", "texte": "mourir de son propre sort", "couleur": "ff9a4a"},
	"intouchable": {"nom": "Intouchable", "texte": "finir sans mourir", "couleur": "ffd76a"},
	"chair": {"nom": "Chair à canon", "texte": "mourir souvent", "couleur": "a9a4c4"},
	"brise": {"nom": "Brise-glace", "texte": "briser des statues", "couleur": "8fe0ff"},
	"glacon": {"nom": "Glaçon", "texte": "finir gelé", "couleur": "8fe0ff", "icone": "pagos"},
	"etoiles": {"nom": "Trente-six étoiles", "texte": "se faire assommer", "couleur": "ffe07a"},
	"anguille": {"nom": "Anguille", "texte": "traverser les sorts en dash", "couleur": "6cf0d0"},
	"courant": {"nom": "Courant d'air", "texte": "dasher sans arrêt", "couleur": "5cf2ff", "icone": "hermes"},
	"puce": {"nom": "Puce savante", "texte": "sauter sans arrêt", "couleur": "b6e05a"},
	"gecko": {"nom": "Gecko", "texte": "sauter de mur en mur", "couleur": "7dff7a"},
	"suspendu": {"nom": "Suspendu", "texte": "s'accrocher aux rebords", "couleur": "c8d4ff"},
	"plante": {"nom": "Plante verte", "texte": "rester sans bouger", "couleur": "6fd06a"},
	"paquerette": {"nom": "Ras des pâquerettes", "texte": "vivre accroupi", "couleur": "ffffff"},
	"tamponneuse": {"nom": "Auto-tamponneuse", "texte": "rentrer dans les gens", "couleur": "ff8ad0"},
	"voyageur": {"nom": "Grand voyageur", "texte": "abuser des portails", "couleur": "b06cff", "icone": "hekate"},
	"figurant": {"nom": "Figurant", "texte": "être venu", "couleur": "a9a4c4"},
	"touriste": {"nom": "Touriste", "texte": "profiter de la vue", "couleur": "9fe8ff"},
	"sieste": {"nom": "Sieste", "texte": "ne pas se faire remarquer", "couleur": "b0a8e0"},
}
const CONSOLATION := ["figurant", "touriste", "sieste"]

## Mêmes signes que Icons.ART.
const ART := {
	"serie": ["..#######..", ".#+++++++#.", "#+++++++++#", "#+--+++--+#", "#+--+++--+#", "#++++-++++#", ".#+++++++#.", "..#+#+#+#..", "..#+#+#+#..", "...#.#.#...", "..........."],
	"rancunier": ["o.........o", "+o.......o+", ".+o.....o+.", "..+o...o+..", "...+o.o+...", "....+o+....", "...o+.+o...", "-#o+...+o#-", ".##.....##.", "#-#.....#-#", "#.........#"],
	"rafale": ["..#....#...", ".##...##...", "##...##....", "####.####..", "..##...##..", ".##...##...", "##...##....", "#....#.....", "...........", "...........", "..........."],
	"premier": [".....#.....", ".....#.....", "....##+....", "....#++....", "...##+++...", "..##++++#..", "..#+++++#..", "..#+o+++#..", "..#++o++#..", "...#####...", "..........."],
	"gachette": ["#...#...#..", ".#..#..#...", "..#.#.#....", "...........", "###.oo.###.", "...oooo....", "###.oo.###.", "...........", "..#.#.#....", ".#..#..#...", "#...#...#.."],
	"petard": ["......-.-..", ".....-.-...", "......-....", ".....#.....", "...#####...", "..#++###-..", ".#++####-#.", ".#+#####-#.", ".#######-#.", "..###---#..", "...#####..."],
	"mousse": [".####.####.", ".#++#.#++#.", ".#+++#+++#.", ".#++++#++#.", ".#+++#+++#.", ".#++#++++#.", "..#++#++#..", "..#+#+++#..", "...#+#+#...", "....#.#....", "..........."],
	"talon": ["...####....", "...#++#....", "...#++#....", "...#++#....", "...#++##...", "...#++++##.", "..#+++++++#", "..#########", "..##....###", "...........", ".o..o..o..o"],
	"paillasson": ["...........", "...........", "...........", "...........", "#.#.#.#.#.#", "###########", "#+-+-+-+-+#", "#-+-+-+-+-#", "###########", "#.#.#.#.#.#", "..........."],
	"tresor": ["...........", "..#######..", ".#+++++++#.", "#+++++++++#", "###########", "#---ooo---#", "#---o#o---#", "#---ooo---#", "#---------#", "###########", "..........."],
	"pickpocket": ["....###....", ".....#.....", "....###....", "...#+++#...", "..#+++++#..", ".#++ooo++#.", ".#++o++++#.", ".#+++o+++#.", ".#+ooo+++#.", "..#######..", "..........."],
	"erreur": [".##.....##.", "#++#...#++#", "#+++#.#+++#", "#++++o++++#", "#+++o+++++#", ".#+++o+++#.", "..#+o+++#..", "...#+o+#...", "....#+#....", ".....#.....", "..........."],
	"ange": ["...ooooo...", "..o.....o..", "...ooooo...", "...........", "..##...##..", ".#++#.#++#.", ".#+++#+++#.", ".#+++++++#.", "..#+++++#..", "...#+++#...", "....###...."],
	"boomerang": [".......#...", "......#o#..", ".....#.#...", "....-......", "...####....", "..#++###...", ".#++#####..", ".#+######..", ".########..", "..######...", "...####...."],
	"intouchable": ["...........", "o....o....o", "#....#....#", "##..###..##", "#+#.#+#.#+#", "#++#+++#++#", "#+++++++++#", "#+++++++++#", "###########", "#-#-#o#-#-#", "###########"],
	"chair": ["...#####...", "..#+++++#..", ".#+++#+++#.", ".#+#####+#.", ".#+++#+++#.", ".#+++#+++#.", ".#+++++++#.", ".#+++++++#.", ".#-------#.", "###########", "..........."],
	"brise": ["..#####....", ".#ooooo##..", "#o##+##o##.", "....+#...#.", "....+#.....", "....+#.....", "....+#.....", ".-..+#..-..", "---.+#.---.", "-----------", "..........."],
	"etoiles": [".....#.....", ".....#.....", "....#+#....", "####+++####", ".#+++o+++#.", "..#++o++#..", "..#+++++#..", ".#+++#+++#.", ".#+##.##+#.", "##.......##", "..........."],
	"anguille": ["..####.....", ".#++++#....", "#o+###+#...", "#++#..#+#..", ".##...#+#..", ".....#+#...", "....#+#....", "...#+#...#.", "...#++###+#", "....#++++#.", ".....####.."],
	"puce": ["..##...##..", ".#+#...#+#.", ".#+#...#+#.", ".#+#...#+#.", ".#++###++#.", ".#+++++++#.", ".#+o+++o+#.", ".#+++-+++#.", "..#+++++#..", "...#####...", "..........."],
	"gecko": ["....###....", "...#o#o#...", "#..#+++#..#", ".##+++++##.", "...#+++#...", "...#+++#...", ".##+++++##.", "#..#+++#..#", "....#+#....", "....#+.....", ".....##...."],
	"suspendu": ["###########", "-----#-----", ".....#.....", "....#.#....", ".....#.....", ".....#.....", ".....##....", "......##...", ".#.....#...", ".##...##...", "..#####...."],
	"plante": ["...##.##...", "..#++#++#..", ".##+###+##.", "#++##+##++#", ".##.#+#.##.", ".....#.....", "..-------..", "..-ooooo-..", "...-ooo-...", "...-ooo-...", "...-----..."],
	"paquerette": ["....##.....", ".##.##.##..", ".########..", "...#oo#....", "####oo####.", "...####....", ".##.##.##..", ".##.-..##..", "....-..--..", "..--.---...", "....-......"],
	"tamponneuse": ["...........", "..o..o..o..", "...o.o.o...", "...........", "##...o...##", ".###.o.###.", "+++##o##+++", ".###.o.###.", "##...o...##", "...........", "...o.o.o..."],
	"figurant": ["...........", "###########", "#+++++++++#", "#+oo+++oo+#", "#+##+++##+#", "#+++++++++#", ".#+#+++#+#.", ".#++###++#.", "..#+++++#..", "...#####...", "..........."],
	"touriste": ["...........", "...###.....", "..#+++##...", "###########", "#+++###++o#", "#++#ooo#++#", "#++#o+o#++#", "#++#ooo#++#", "#+++###+++#", "###########", "..........."],
	"sieste": ["......#####", ".........#.", "........#..", ".......#...", "......#####", ".####......", "....#......", "...#.......", "..#...###..", ".####...#..", ".......###."],
}

static var file := "user://badges.cfg"


static func color(id: String) -> Color:
	return Color(ALL[id].couleur)


## Dessin du badge, sur 11 × 11.
static func art(id: String) -> Array:
	return Icons.ART[ALL[id].icone] if ALL[id].has("icone") else ART[id]


## À quel point ce joueur mérite ce badge : à partir de 1, il est gagné.
static func merit(id: String, s: Dictionary, survival: bool) -> float:
	var n := func(key: String) -> float: return s.get(key, 0)
	var minutes := maxf(n.call("vivant") / 3600.0, 0.25)
	var many := 2.5 if survival else 1.0   # en survie, les victimes ne manquent pas
	match id:
		"serie": return n.call("meilleure_serie") / (3.0 * many)
		"rancunier": return n.call("vengeances") / 2.0
		"rafale": return n.call("meilleure_rafale") / (2.0 if not survival else 3.0)
		"premier": return n.call("premier")
		"gachette": return n.call("tirs") / minutes / 32.0 if n.call("tirs") >= 10 else 0.0
		"elite": return n.call("tues") / maxf(1.0, n.call("mortels")) / 0.5 if n.call("mortels") >= 4 else 0.0
		"petard": return n.call("mortels") / 6.0 if n.call("tues") <= n.call("mortels") * 0.12 else 0.0
		"peste": return n.call("faibles") / (4.0 * many)
		"miroir": return n.call("renvoi") / 2.0
		"mur": return n.call("blocage") / 4.0
		"mousse": return n.call("protection_ratee") / minutes / 7.0 if n.call("protection_ratee") >= 6 else 0.0
		"talon": return n.call("ecrasements") / (2.0 * many)
		"paillasson": return n.call("ecrase") / 2.0
		"artificier": return n.call("magie") / (2.0 * many)
		"tresor": return n.call("coffre_ouvert") / 3.0
		"pickpocket": return n.call("vols") / 2.0
		"erreur": return n.call("allies_tues") * 1.5
		"ange": return n.call("releves") / 2.0
		"boomerang": return n.call("suicides") * 1.2
		"intouchable": return 2.5 if n.call("morts") == 0 and n.call("vivant") > 1200 else 0.0
		"chair": return n.call("morts") / 5.0
		"brise": return n.call("statues") / 2.0
		"glacon": return n.call("gele") / 3.0
		"etoiles": return n.call("assomme") / 3.0
		"anguille": return n.call("esquive") / 3.0
		"courant": return n.call("dash") / minutes / 24.0 if n.call("dash") >= 8 else 0.0
		"puce": return n.call("saut") / minutes / 45.0 if n.call("saut") >= 15 else 0.0
		"gecko": return n.call("saut_mural") / 6.0
		"suspendu": return n.call("rebord") / 8.0
		"plante": return n.call("immobile") / maxf(1.0, n.call("vivant")) / 0.5
		"paquerette": return n.call("accroupi") / maxf(1.0, n.call("vivant")) / 0.12
		"tamponneuse": return n.call("chocs") / 10.0
		"voyageur": return n.call("portails") / 6.0
	return 0.0


## Trois badges par joueur. Les plus mérités partent en premier ; un même badge n'est donné deux fois que s'il manque de quoi faire.
static func award(stats: Stats, survival: bool) -> Array:
	var out := []
	var claims := []
	for i in stats.players.size():
		out.append([])
		for id: String in ALL:
			var m := merit(id, stats.players[i], survival)
			if m >= 1.0:
				claims.append([m, i, id])
	claims.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])
	var taken := {}
	for c: Array in claims:
		if out[c[1]].size() < PER_PLAYER and not taken.has(c[2]):
			out[c[1]].append(c[2])
			taken[c[2]] = true
	for c: Array in claims:
		if out[c[1]].size() < PER_PLAYER and not c[2] in out[c[1]]:
			out[c[1]].append(c[2])
	for i in out.size():
		for k in CONSOLATION.size():
			if out[i].size() < PER_PLAYER:
				out[i].append(CONSOLATION[(i + k) % CONSOLATION.size()])
	return out


## Badges de la collection : identifiant -> nombre de fois reçu.
static func owned() -> Dictionary:
	var c := ConfigFile.new()
	c.load(file)
	var out := {}
	for id: String in ALL:
		if int(c.get_value("badges", id, 0)) > 0:
			out[id] = int(c.get_value("badges", id))
	return out


## Ajoute à la collection. Renvoie ceux qui sont nouveaux.
static func unlock(ids: Array) -> Array[String]:
	var c := ConfigFile.new()
	c.load(file)
	var fresh: Array[String] = []
	for id: String in ids:
		var n := int(c.get_value("badges", id, 0))
		if n == 0:
			fresh.append(id)
		c.set_value("badges", id, n + 1)
	c.save(file)
	return fresh
