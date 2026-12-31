class_name Rivals
## Les sorciers adverses de la survie. Même corps et mêmes règles que les joueurs ; seuls changent
## les réglages du cerveau (voir Bot.BASE), le temps du geste avant un tir, et quelques traits.
##   cout : prix dans le budget d'une vague     des : première vague où il apparaît

const ALL := {
	"novice": {"nom": "Novice", "texte": "garde son étage et tire vite, mais tout droit", "cout": 1, "des": 1,
		"windup": 30, "assisted": false,
		"bot": {"delay": 18, "think": 24, "noise": 0.1, "lead": 0.3, "line": 4, "fire": 0.45, "level": true, "harass": 0.0, "chain": 0.0,
			"parry": 0.0, "dodge": 0.0, "duck": 0.0, "hop": 0.0, "hurry": 0.0, "nerve": 0.0,
			"press": 0.0, "range": 0.0, "flee": 0.0, "stomp": 0.0, "finish": 0.0, "patrol": 1.0, "floor": true}},
	"bagarreur": {"nom": "Bagarreur", "texte": "fonce et cherche à t'écraser", "cout": 2, "des": 2,
		"windup": 36, "assisted": false,
		"bot": {"delay": 22, "think": 16, "noise": 0.2, "lead": 0.5, "line": 40, "fire": 0.04, "level": true, "harass": 0.0, "chain": 0.0,
			"parry": 0.0, "dodge": 0.08, "duck": 0.0, "hop": 0.25, "hurry": 0.3, "nerve": 0.0,
			"press": 0.8, "range": 0.0, "flee": 0.0, "stomp": 1.6, "finish": 1.0, "patrol": 0.0, "distance": 10.0}},
	"tireur": {"nom": "Tireur", "texte": "garde ses distances et cherche l'angle", "cout": 2, "des": 3,
		"windup": 30,
		"bot": {"delay": 22, "think": 26, "noise": 0.2, "lead": 0.6, "aim": 0.85, "line": 10, "fire": 0.35, "harass": 0.25, "chain": 0.0,
			"parry": 0.0, "dodge": 0.15, "duck": 0.1, "hop": 0.15, "hurry": 0.1, "nerve": 0.0,
			"press": 0.1, "range": 1.4, "flee": 0.7, "stomp": 0.0, "finish": 0.0, "patrol": 0.1, "distance": 135.0}},
	"gardien": {"nom": "Gardien", "texte": "bloque de face : un premier sort ouvre sa garde", "cout": 3, "des": 4,
		"windup": 32, "ward": true,
		"bot": {"delay": 24, "think": 24, "noise": 0.1, "lead": 0.4, "aim": 0.8, "line": 20, "fire": 0.15, "harass": 0.0, "chain": 0.0,
			"parry": 0.0, "dodge": 0.0, "duck": 0.0, "hop": 0.0, "hurry": 0.0, "nerve": 0.0,
			"press": 1.4, "range": 0.0, "flee": 0.0, "stomp": 0.0, "finish": 0.5, "patrol": 0.0, "distance": 55.0}},
	"duelliste": {"nom": "Duelliste", "texte": "esquive, enchaîne, renvoie parfois", "cout": 4, "des": 6,
		"windup": 14,
		"bot": {"delay": 17, "think": 16, "aim": 0.9, "line": 8, "fire": 0.25, "harass": 0.6, "chain": 0.6,
			"parry": 0.25, "dodge": 0.35, "timing": 2.5, "hurry": 0.3, "flee": 0.7}},
	"archimage": {"nom": "Archimage", "texte": "plusieurs vies et des sorts de coffre", "cout": 0, "des": 5,
		"windup": 22, "lives": 2,
		"bot": {"delay": 16, "think": 16, "noise": 0.25, "lead": 0.8, "aim": 0.88, "line": 14, "fire": 0.18, "harass": 0.5, "chain": 0.5,
			"parry": 0.25, "dodge": 0.3, "timing": 2.5, "hurry": 0.3, "flee": 0.7, "stomp": 0.5}},
}
