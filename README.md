# Contresort

Duels de mages en arène, 2 à 4 joueurs sur le même écran (Godot 4.8).

    ./contresort.sh                  jouer
    ./contresort.sh test             pyramide de tests (ou : test unit | scene | match)
    ./contresort.sh verifier         analyse statique, aucun avertissement toléré (lancée aussi par test)
    ./contresort.sh banc [duels]     bots contre bots, bonus seuls, par deux et par trois (écrit banc.json)
    ./contresort.sh voir <log>       regarder un combat enregistré
    ./contresort.sh rejouer <log>    refaire un combat sans affichage et vérifier qu'il est identique

| | Déplacement | Saut | Sort | Protection | Dash |
|---|---|---|---|---|---|
| Manette | stick ou croix | A | X | B, LB, LT | Y, RB, RT |
| Clavier 1 | ZQSD | Espace | J | K | L, Maj |
| Clavier 2 | flèches | Pavé 0, Entrée | Pavé 1 | Pavé 2 | Pavé 3 |

Échap / Start : pause. **F9 / Select : capture d'écran** (`logs/captures`, ou un téléchargement dans un navigateur) ; l'instant est noté dans le log.
Tab / stick droit enfoncé : commande en plus des écrans de test. F11 : plein écran.

- **Mouvements** : bas au sol pour se baisser (les tirs horizontaux passent au-dessus), dash baissé pour glisser ; un saut
  pendant un dash au sol, debout ou baissé, en garde l'élan. Dash vers le bas en l'air pour plonger et écraser. En tombant contre un coin de
  plateforme, pousser vers le mur pour s'y accrocher : saut pour monter, bas pour lâcher.
- **Contacts** : les mages rebondissent l'un sur l'autre. Un dash traverse, un écrasement tue, sauf si la cible a levé
  sa protection : l'attaquant est repoussé, et bien plus loin si le timing est parfait.
- **Sort faible** : en l'air il change la cible en statue de glace, que tout contact ou sort brise ; au sol il la repousse
  et la sonne ; un mur ou une chute l'assomme plus longtemps que le gel. Il chasse aussi les bonus de sorcier, qui
  durent sinon jusqu'à la mort. S'il touche, le sort mortel est rechargé aussitôt.
- **Survie** (1 à 4 joueurs) : vagues sans fin, chef toutes les 5 vagues, nouvelle arène toutes les 3. Rester à côté
  d'un allié tombé le relève en 1,5 s : son corps lévite, puis reprend vie sur place. À la fin de la vague, tous les morts se
  relèvent ainsi, sans aide. Les adversaires sont de vrais mages, avec les mêmes règles que les
  joueurs : profils dans `src/sim/rivals.gd`, vagues dans `src/sim/survival.gd`, essais dans Test > Adversaires.
  Chacun annonce son tir en levant sa baguette. Peu d'entre eux attaquent en même temps.
- **Versus** : dernier debout, mêlée (retours sans fin, au nombre d'éliminations) ou équipes (Soleil en jaune contre Lune en bleu, avec
  réanimation). Test > Combats de bots montre chaque mode, logs dans `logs/bots`.
- **Règles** : écran entre le salon et le combat (`src/screens/rules_screen.gd`). Coffres, arènes, force de l'aide à la visée,
  liste des modificateurs, et entre alliés : tir allié, vol de sort (bousculer un allié prend son sort de coffre), réanimation.
  On n'écrase jamais un allié : sa tête sert de tremplin.
- **Badges** : trois par joueur à la fin d'une partie, d'après sa façon de jouer ; ceux des humains rejoignent la collection
  (menu Badges, gardée dans `user://badges.cfg`). Comptes dans `src/sim/stats.gd`, badges et seuils dans `src/io/badges.gd`.
- **Bots** : trois niveaux au salon (facile, moyen, difficile). Cerveau et réglages dans `src/sim/bot.gd`, carte des sauts
  dans `src/sim/nav.gd`. Un bot appuie sur les mêmes boutons qu'un joueur et voit l'écran avec du retard.
- **Modificateurs** : trois au plus par joueur, le plus ancien laisse sa place au nouveau. Un seul de sort à la fois, pour trois
  Keravnos (tirets sous les pieds). Hermes : vitesse, et un coup d'ailes à chaque appui sur saut en l'air. Seismos : un dash contre un
  mur, le sol ou le plafond sonne les voisins, chasse leurs bonus comme un sort faible, et recharge le sort mortel. Aigis remplace la protection : seul un dash évite de le perdre.
- **Coffres et arènes modifiées** : catalogue dans `src/sim/mods.gd`, à essayer dans Test > Modificateurs, icônes dans
  `icones/`. Équilibre entre bonus : Test > Banc d'essai des bonus, à recalculer (`banc`) après un réglage. Ses trois tableaux montrent
  un bonus contre un autre, les synergies de chaque paire, et le classement des trios.
- **Effets et décors** : Test > Effets et décors joue en boucle, avec le vrai moteur, chaque modificateur, effet, tuile, décor
  et 40 arènes. Zoom, pause, image par image, repères (cases, hitbox, points d'attache, position des événements), matériau et ciel.
  Pour ajouter une scène : `src/screens/scenes.gd`.
- **Arènes** : `src/sim/arena_gen.gd` tire et nettoie, `src/sim/arena_job.gd` essaie de vrais sauts et rejette toute arène
  où une plateforme a moins de deux sorties faciles. Tuiles spéciales : glace, dalles fragiles.
  Cinq matériaux, dans `src/view/arena_view.gd` : bords détaillés, cœur des blocs presque uni.
  La suivante se prépare pendant la manche en cours. Décor de premier plan, sans effet sur le jeu : `src/view/decor.gd`.
- **Son** : volumes dans Options ou en pause. `./contresort.sh dessiner-sons` resynthétise tout depuis `tools/gen_audio.gd`.
  Un fichier du même nom dans `assets/sons` ou `assets/musique` remplace un son.
- **Réglages de gameplay** : `src/sim/tuning.gd`, tout est là.
- **Dessins** : mages dans `skins/mage.aseprite`, icônes et badges dans `icones/*.aseprite`. Le jeu lit ces fichiers directement
  (`src/view/aseprite_file.gd`) : enregistrer suffit. Voir `skins/LISEZMOI.md`. Le décor et les effets sont dessinés par le code.
- **Logs de combat** : `logs/` (un rejeu n'est exact qu'avec la version du jeu qui l'a enregistré), les 20 derniers et tous ceux où une capture a été prise.
- **Architecture** : `src/sim` est la simulation, déterministe et sans affichage ; `src/view` la dessine sans la modifier ;
  `src/io` gère commandes, log et rejeu ; `src/screens` contient les écrans.
  Ne jamais utiliser `randf()`, l'horloge ou un nœud Godot dans `src/sim` : le rejeu ne serait plus exact.

## Version web (itch.io)

`./contresort.sh publier` fabrique la version web et l'envoie sur https://papadork.itch.io/contresort (butler, déjà connecté).
Textes, réglages et images de la page : `publication/page.md`. `./contresort.sh web` fait seulement le zip, sans rien envoyer.

Dans un navigateur : P met en pause (Échap quitte aussi le plein écran), et le menu pause permet de télécharger le log.
`-- --demo` lance deux bots contre une grosse vague et affiche les images par seconde dans la console.
