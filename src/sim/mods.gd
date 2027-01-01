class_name Mods
## Catalogue des modificateurs. type : "sort" (quelques Keravnos), "joueur" (gardé jusqu'à un sort faible reçu)
## ou "arene" (une manche).

const ALL := {
	"ekrixi": {"type": "sort", "nom": "Ekrixi", "texte": "explose ; l'onde passe les murs", "couleur": "ff7a3c"},
	"logchi": {"type": "sort", "nom": "Logchi", "texte": "traverse un mur", "couleur": "c8d4ff"},
	"echo": {"type": "sort", "nom": "Echo", "texte": "3 rebonds qui cherchent un rival", "couleur": "7dffb0"},
	"triaina": {"type": "sort", "nom": "Triaina", "texte": "3 tirs coup sur coup, perce Aigis", "couleur": "ffd76a"},
	"kynigos": {"type": "sort", "nom": "Kynigos", "texte": "lent, mais contourne les murs", "couleur": "ff6fa8"},
	"skia": {"type": "joueur", "nom": "Skia", "texte": "invisible, révélé par un tir ou un dash", "couleur": "9b8cff"},
	"hermes": {"type": "joueur", "nom": "Hermes", "texte": "vitesse et ailes : sauter encore, en l'air", "couleur": "5cf2ff"},
	"aigis": {"type": "joueur", "nom": "Aigis", "texte": "absorbe un sort à la place de ta protection", "couleur": "fff2b0"},
	"seismos": {"type": "joueur", "nom": "Seismos", "texte": "dash contre une paroi : l'onde ôte les bonus", "couleur": "b6d94c"},
	"phygi": {"type": "joueur", "nom": "Phygi", "texte": "un dash automatique te sauve d'un coup mortel", "couleur": "ff8cff"},
	"nyx": {"type": "arene", "nom": "Nyx", "texte": "obscurité", "couleur": "8a7dff"},
	"selene": {"type": "arene", "nom": "Selene", "texte": "faible gravité", "couleur": "e6e2f5"},
	"aiolos": {"type": "arene", "nom": "Aiolos", "texte": "le vent dévie les sorts", "couleur": "9fe8ff"},
	"hekate": {"type": "arene", "nom": "Hekate", "texte": "portails", "couleur": "b06cff"},
	"chronos": {"type": "arene", "nom": "Chronos", "texte": "le temps ralentit par moments", "couleur": "ffcf7a"},
}


static func of_type(kind: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in ALL:
		if ALL[id].type == kind:
			out.append(id)
	return out


static func is_spell(id: String) -> bool:
	return ALL[id].type == "sort"


static func color(id: String) -> Color:
	return Color(ALL[id].couleur)
