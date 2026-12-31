class_name Badges
## Badges remis à la fin d'une partie, trois par joueur, d'après sa façon de jouer.
## Un badge reçu par un humain rejoint la collection, gardée sur la machine.

const PER_PLAYER := 3
## nom, texte (pour rire), regle (comment l'obtenir : mêmes chiffres que merit, un test le vérifie), couleur. Dessins : icones/badges.aseprite.
const ALL := {
	"serie": {"nom": "Tueur en série", "texte": "La pitié ? Connais pas.", "regle": "3 éliminations sans mourir (8 en survie).", "couleur": "ff5a6e"},
	"rancunier": {"nom": "Rancunier", "texte": "La vengeance est un plat qui se mange tiède.", "regle": "Tuer 2 fois celui qui t'a tué en dernier.", "couleur": "ff8a4a"},
	"rafale": {"nom": "Coup double", "texte": "Deux pour le prix d'un.", "regle": "2 éliminations à moins de 3 s d'écart (3 en survie).", "couleur": "ffb45a"},
	"premier": {"nom": "Premier sang", "texte": "Il fallait bien que quelqu'un commence.", "regle": "Faire la première élimination de la partie.", "couleur": "ff5a6e"},
	"gachette": {"nom": "Doigt qui gratte", "texte": "Viser, c'est pour les autres.", "regle": "20 sorts par minute de vie, 10 au minimum.", "couleur": "ffd76a"},
	"elite": {"nom": "Tireur d'élite", "texte": "Un sort, un mort. Enfin, presque.", "regle": "1 élimination pour 2 sorts mortels, dès 4 lancés.", "couleur": "7dffb0"},
	"petard": {"nom": "Pétard mouillé", "texte": "Beaucoup de bruit pour rien.", "regle": "Au moins 6 sorts mortels, et presque aucune victime.", "couleur": "9fb4c8"},
	"mouches": {"nom": "Tue-mouches", "texte": "Les mouches ont eu très peur.", "regle": "2 tirs sur 3 dans le vide, dès 12 tirs.", "couleur": "b8c46a"},
	"mille": {"nom": "Dans le mille", "texte": "Ils n'avaient qu'à bouger.", "regle": "1 tir sur 2 qui touche, dès 12 tirs.", "couleur": "ff7a7a"},
	"doublette": {"nom": "Une-deux", "texte": "D'abord la gifle, ensuite la foudre.", "regle": "Tuer 2 fois juste après ton sort faible (3 en survie).", "couleur": "a8b8ff"},
	"peste": {"nom": "La peste", "texte": "Ça ne tue pas, mais qu'est-ce que ça agace.", "regle": "Toucher 4 fois au sort faible (10 en survie).", "couleur": "b6e05a"},
	"miroir": {"nom": "Miroir, miroir", "texte": "Retour à l'envoyeur.", "regle": "Renvoyer 2 sorts.", "couleur": "ffffff"},
	"mur": {"nom": "Mur porteur", "texte": "Ils ont tiré. Tu n'as pas bougé.", "regle": "Bloquer 4 sorts.", "couleur": "8fb8ff"},
	"mousse": {"nom": "Bouclier en mousse", "texte": "Bien protégé. Contre rien du tout.", "regle": "7 protections ratées par minute de vie, 6 au minimum.", "couleur": "ffb0d8"},
	"talon": {"nom": "Talon d'acier", "texte": "Attention à la marche.", "regle": "Écraser 2 sorciers (5 en survie).", "couleur": "d9a873"},
	"paillasson": {"nom": "Paillasson", "texte": "Essuyez vos pieds, merci.", "regle": "Mourir écrasé 2 fois.", "couleur": "b98a5a"},
	"artificier": {"nom": "Artificier", "texte": "À ouvrir loin des enfants.", "regle": "2 éliminations au sort de coffre (5 en survie).", "couleur": "ff7a3c"},
	"tresor": {"nom": "Chasseur de trésor", "texte": "Le combat ? Quel combat ?", "regle": "Ouvrir 3 coffres.", "couleur": "ffd76a"},
	"pickpocket": {"nom": "Pickpocket", "texte": "Entre amis, on partage. Surtout eux.", "regle": "Voler 2 sorts à tes alliés.", "couleur": "c08cff"},
	"erreur": {"nom": "Erreur de cible", "texte": "Il n'avait qu'à pas être là.", "regle": "Tuer un allié.", "couleur": "ff6fa8"},
	"ange": {"nom": "Ange gardien", "texte": "Debout, on n'a pas fini.", "regle": "Relever 2 alliés.", "couleur": "fff2b0"},
	"boomerang": {"nom": "Auto-allumé", "texte": "Le pire ennemi, c'est toi.", "regle": "Mourir de ton propre sort.", "couleur": "ff9a4a"},
	"intouchable": {"nom": "Intouchable", "texte": "Même pas mal.", "regle": "Ne jamais mourir, en plus de 20 s de jeu.", "couleur": "ffd76a"},
	"chair": {"nom": "Chair à canon", "texte": "Volontaire désigné d'office.", "regle": "Mourir 5 fois.", "couleur": "a9a4c4"},
	"brise": {"nom": "Brise-glace", "texte": "Un glaçon ? Non, un collègue.", "regle": "Briser 2 sorciers gelés.", "couleur": "8fe0ff"},
	"glacon": {"nom": "Glaçon", "texte": "Servi bien frais.", "regle": "Finir gelé 3 fois.", "couleur": "8fe0ff"},
	"etoiles": {"nom": "Trente-six étoiles", "texte": "Le mur va bien, merci.", "regle": "Se faire assommer 3 fois.", "couleur": "ffe07a"},
	"anguille": {"nom": "Anguille", "texte": "Raté. Encore raté.", "regle": "Traverser 3 sorts en plein dash.", "couleur": "6cf0d0"},
	"courant": {"nom": "Courant d'air", "texte": "Fermez la porte !", "regle": "24 dashs par minute de vie, 8 au minimum.", "couleur": "5cf2ff"},
	"puce": {"nom": "Puce savante", "texte": "Le sol, c'est surfait.", "regle": "45 sauts par minute de vie, 15 au minimum.", "couleur": "b6e05a"},
	"gecko": {"nom": "Gecko", "texte": "L'escalier, c'est pour les humains.", "regle": "Sauter 6 fois en prenant appui sur un mur.", "couleur": "7dff7a"},
	"suspendu": {"nom": "Suspendu", "texte": "Lâcher prise ? Jamais.", "regle": "S'accrocher 8 fois à un rebord.", "couleur": "c8d4ff"},
	"plante": {"nom": "Plante verte", "texte": "À arroser deux fois par semaine.", "regle": "Rester immobile la moitié de ta vie.", "couleur": "6fd06a"},
	"paquerette": {"nom": "Ras des pâquerettes", "texte": "D'en bas, la vue est imprenable.", "regle": "Passer 12 % de ta vie accroupi.", "couleur": "ffffff"},
	"tamponneuse": {"nom": "Auto-tamponneuse", "texte": "Pardon. Pardon. Pardon.", "regle": "Se cogner 10 fois à quelqu'un.", "couleur": "ff8ad0"},
	"voyageur": {"nom": "Grand voyageur", "texte": "Un aller-retour, s'il vous plaît.", "regle": "Passer 6 fois par un portail.", "couleur": "b06cff"},
	"figurant": {"nom": "Figurant", "texte": "On t'a vu. De loin.", "regle": "Lot de consolation, quand il manque des badges.", "couleur": "a9a4c4"},
	"touriste": {"nom": "Touriste", "texte": "Tu as pris des photos, au moins ?", "regle": "Lot de consolation, quand il manque des badges.", "couleur": "9fe8ff"},
	"sieste": {"nom": "Sieste", "texte": "Chut. Ne le réveillez pas.", "regle": "Lot de consolation, quand il manque des badges.", "couleur": "b0a8e0"},
}
const CONSOLATION := ["figurant", "touriste", "sieste"]

static var file := "user://badges.cfg"


static func color(id: String) -> Color:
	return Color(ALL[id].couleur)


## À quel point ce joueur mérite ce badge : à partir de 1, il est gagné.
static func merit(id: String, s: Dictionary, survival: bool) -> float:
	var n := func(key: String) -> float: return s.get(key, 0)
	var minutes := maxf(n.call("vivant") / 3600.0, 0.25)
	var many := 2.5 if survival else 1.0   # en survie, les victimes ne manquent pas
	var by_spell: float = n.call("tues") - n.call("ecrasements")
	match id:
		"serie": return n.call("meilleure_serie") / (3.0 * many)
		"rancunier": return n.call("vengeances") / 2.0
		"rafale": return n.call("meilleure_rafale") / (2.0 if not survival else 3.0)
		"premier": return n.call("premier")
		"gachette": return n.call("tirs") / minutes / 20.0 if n.call("tirs") >= 10 else 0.0
		"elite": return by_spell / maxf(1.0, n.call("mortels")) / 0.5 if n.call("mortels") >= 4 else 0.0
		"petard": return n.call("mortels") / 6.0 if by_spell <= n.call("mortels") * 0.12 else 0.0
		"mouches": return n.call("vide") / maxf(1.0, n.call("tirs")) * 1.5 if n.call("tirs") >= 12 else 0.0
		"mille": return n.call("au_but") / maxf(1.0, n.call("tirs")) * 2.0 if n.call("tirs") >= 12 else 0.0
		"doublette": return n.call("enchaines") / (2.0 if not survival else 3.0)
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
