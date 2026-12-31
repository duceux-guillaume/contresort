# Page itch.io de Contresort

À copier dans https://itch.io/dashboard > Contresort > Edit game.

## Réglages

| Champ | Valeur |
|---|---|
| Title | Contresort |
| Short description | Duels de mages en arène, de 1 à 4 sur le même écran. Un sort suffit. |
| Classification | Games |
| Kind of project | HTML |
| Release status | In development |
| Pricing | No payments |
| Uploads | fichier « html5 » envoyé par butler : cocher **This file will be played in the browser** |
| Embed options | Embed in page, 1152 × 648 |
| Frame options | Fullscreen button : oui. Mobile friendly : non. Automatically start on page load : non. Enable scrollbars : non. SharedArrayBuffer support : non |
| Genre | Platformer |
| Tags | local-multiplayer, pvp, co-op, pixel-art, magic, arena, 2d, wizards, godot, controller |
| AI generation disclosure | Oui : code, graphismes, sons, textes |
| Average session | About a half-hour |
| Languages | French |
| Inputs | Keyboard, Gamepad (any) |
| Multiplayer | Local multiplayer, 1 à 4 joueurs |
| Community | Comments |
| Visibility | Restricted, avec un mot de passe, pour rester entre amis. Public pour ouvrir à tous |

## Images

- Cover image (630 × 500) : `vignette.png`
- Screenshots, dans cet ordre : `animation.gif`, puis `capture-1.png` à `capture-6.png`
- Thème : fond `#16132a`, fond du texte `#1e1a38`, texte `#f4efff`, liens et boutons `#ffd76a`

## Description

**Un sort suffit. Encore faut-il toucher.**

Contresort est un jeu de duels de mages sur les toits d'une ville, la nuit, sous la pluie. Jusqu'à quatre joueurs sur le même écran, une baguette chacun, et des arènes qui bouclent d'un bord à l'autre.

**Se battre**

- **Keravnos**, le sort mortel, part quand ta baguette brille.
- Baguette éteinte, tes sorts faibles repoussent un rival au sol et changent en glace celui qui saute. Touche, et ton sort mortel est rechargé.
- Lève ta protection au dernier instant : le sort repart vers son lanceur, plus vite.
- Dash, glissades, plongeons, sauts sur les murs. Et oui, on peut écraser quelqu'un en lui tombant dessus.

**Jouer ensemble, ou contre**

- **Versus** : dernier debout, mêlée ou équipes, de 2 à 4, avec des bots de trois niveaux.
- **Survie** : des vagues de sorciers de plus en plus retors, seul ou jusqu'à quatre. Reste auprès d'un allié tombé pour le ramener à la vie.
- **Badges** : trois par joueur à la fin de chaque partie, selon ta façon de jouer. 39 à collectionner.
- **15 modificateurs** à trouver dans les coffres ou à subir dans l'arène : sorts qui explosent, rebondissent ou contournent les murs, invisibilité, ailes, dash sismique, obscurité, portails, temps ralenti...
- Des arènes toujours nouvelles, avec glace, dalles fragiles et auvents qui font rebondir.
- Chaque règle se modifie avant la partie.

**Commandes**

| | Bouger, viser | Saut | Sort | Protection | Dash |
|---|---|---|---|---|---|
| Manette | stick ou croix | A | X | B, LB, LT | Y, RB, RT |
| Clavier 1 | ZQSD | Espace | J | K | L, Maj |
| Clavier 2 | flèches | Pavé 0 | Pavé 1 | Pavé 2 | Pavé 3 |

Pause : P, Échap ou Start. Dans le navigateur, appuie sur un bouton de la manette pour qu'elle soit reconnue. Les manettes sont conseillées à partir de trois joueurs.

Le jeu est en développement. Un bug ? F9 (ou Select) télécharge une capture d'écran, et le menu pause permet de télécharger le journal du combat : joins les deux en commentaire.

*Fait avec Godot. Code, dessins, sons et textes réalisés avec l'aide d'une IA.*

## Envoyer une version

    ./contresort.sh publier
