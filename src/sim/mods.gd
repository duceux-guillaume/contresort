class_name Mods
## Catalogue des modificateurs. type : "sort" (prochain Keravnos), "joueur" ou "arene" (une manche).

const ALL := {
	"ekrixi": {"type": "sort", "nom": "Ekrixi", "texte": "explose, toi compris", "couleur": "ff7a3c",
		"icone": ["#..#..#", ".#.#.#.", "..###..", "#######", "..###..", ".#.#.#.", "#..#..#"]},
	"logchi": {"type": "sort", "nom": "Logchi", "texte": "traverse un mur", "couleur": "c8d4ff",
		"icone": ["....###", ".....##", "....#.#", "...#...", "..#....", ".#.....", "#......"]},
	"echo": {"type": "sort", "nom": "Echo", "texte": "3 rebonds", "couleur": "7dffb0",
		"icone": ["......#", "#....#.", ".#..#..", "..##...", ".......", "#######", "......."]},
	"triaina": {"type": "sort", "nom": "Triaina", "texte": "3 tirs, portée courte", "couleur": "ffd76a",
		"icone": ["#..#..#", "#..#..#", "#..#..#", ".#####.", "...#...", "...#...", "...#..."]},
	"kynigos": {"type": "sort", "nom": "Kynigos", "texte": "guidé mais lent", "couleur": "ff6fa8",
		"icone": ["..###..", ".#...#.", "#..#..#", "#.###.#", "#..#..#", ".#...#.", "..###.."]},
	"skia": {"type": "joueur", "nom": "Skia", "texte": "invisible, révélé en tirant", "couleur": "9b8cff",
		"icone": ["..###..", ".#####.", "##.#.##", "#######", "#######", "#######", "#.#.#.#"]},
	"hermes": {"type": "joueur", "nom": "Hermes", "texte": "vitesse", "couleur": "5cf2ff",
		"icone": ["#..#...", ".#..#..", "..#..#.", "...#..#", "..#..#.", ".#..#..", "#..#..."]},
	"aigis": {"type": "joueur", "nom": "Aigis", "texte": "absorbe un coup mortel", "couleur": "fff2b0",
		"icone": ["#######", "#..#..#", "#..#..#", "#######", "#..#..#", ".#.#.#.", "..###.."]},
	"ikaros": {"type": "joueur", "nom": "Ikaros", "texte": "vol en tenant le saut", "couleur": "ffffff",
		"icone": ["#.....#", "##...##", "###.###", ".#####.", "..###..", "...#...", "......."]},
	"metathesi": {"type": "joueur", "nom": "Metathesi", "texte": "ton prochain dash t'échange avec un rival", "couleur": "ff8cff",
		"icone": ["..#....", ".#.....", "#######", ".......", "#######", ".....#.", "....#.."]},
	"nyx": {"type": "arene", "nom": "Nyx", "texte": "obscurité", "couleur": "8a7dff",
		"icone": ["..###..", ".##....", "##.....", "##.....", "##.....", ".##....", "..###.."]},
	"selene": {"type": "arene", "nom": "Selene", "texte": "faible gravité", "couleur": "e6e2f5",
		"icone": ["...#...", "..###..", ".#.#.#.", "...#...", "...#...", ".......", "#######"]},
	"aiolos": {"type": "arene", "nom": "Aiolos", "texte": "le vent dévie les sorts", "couleur": "9fe8ff",
		"icone": ["..##...", "....#..", "####...", ".......", "######.", "......#", "....##."]},
	"hekate": {"type": "arene", "nom": "Hekate", "texte": "portails", "couleur": "b06cff",
		"icone": ["..###..", ".#...#.", "#.....#", "#..#..#", "#.....#", ".#...#.", "..###.."]},
	"chronos": {"type": "arene", "nom": "Chronos", "texte": "ralentis soudains", "couleur": "ffcf7a",
		"icone": ["#######", ".#...#.", "..#.#..", "...#...", "..#.#..", ".#####.", "#######"]},
}


static func of_type(kind: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in ALL:
		if ALL[id].type == kind:
			out.append(id)
	return out


static func color(id: String) -> Color:
	return Color(ALL[id].couleur)
