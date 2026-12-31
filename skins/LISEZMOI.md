# Retoucher les dessins

Le jeu lit les fichiers `.aseprite` directement : on dessine, on enregistre, c'est tout. Aucun export, et Aseprite n'est
nécessaire que pour dessiner, pas pour jouer.

- `skins/mage.aseprite` : tous les mages. Un groupe par couche, un calque par pièce, une étiquette par animation.
- `icones/sorts.aseprite` et `icones/badges.aseprite` (11×11) : une image par icône, son nom en étiquette.
- `icones/mini.aseprite` (7×7) : les petites icônes au-dessus des têtes.

1. Ouvre le fichier et, pour les mages, affiche les calques que tu veux voir ensemble. Un calque de mage masqué sert quand même
   au jeu ; dans les icônes, seuls les calques visibles comptent.
2. Dessine et enregistre. Test > Animations recharge les mages tout seul ; pour les icônes, relance le jeu.

Le calque `fond` de `mage.aseprite`, vert et verrouillé, sert seulement à mieux voir les gris : le jeu l'ignore. Tu peux le
masquer ou changer sa couleur.

Reste en couleurs **RGB** (Sprite > Color Mode) et garde la taille du document. L'opacité des calques et les modes de fusion
sont ignorés : seuls comptent les pixels.

Un nouveau calque dans un groupe devient une nouvelle pièce. Garde les étiquettes : leur nom est celui de l'animation.
Le mage est vu de **profil**, vers la droite : un œil, la cape au dos, bras et jambe proches clairs, lointains sombres.
La cape s'arrête au-dessus des bottes. Cape et chapeau sont en gris, le jeu leur donne la couleur du joueur.

# Ajouter un skin

1. Crée `skins/<mon_skin>/skin.json` (copie celui de `dandy`). Il apparaît tout seul dans le salon et le menu de test.
2. Choisis ses pièces dans `pieces` : le nom d'un calque du groupe de cette couche, ou `""` pour ne rien mettre.
3. Pour dessiner une pièce à toi, ajoute un calque dans le groupe de `mage.aseprite` : tous les skins peuvent s'en servir.

- **Couches**, de l'arrière vers l'avant : `cape`, `corps`, `visage` (`profil`, commun à tous), `bras` (le bras proche), `cape_devant` (col et épaule, suit la cape choisie), `tete` (cheveux, barbe, masque), `chapeau`, `baguette`.
- **Bras** : il suit le corps choisi si le groupe `bras` a un calque du même nom (`armure`), sinon c'est `manche`, commun à tous.
  Ajoute par exemple un calque `robe` dans `bras` pour donner sa propre manche à la robe.
- **Animations** : repos, course, saut, chute, mur, rebord, baisse, glissade, dash, dash_haut, dash_bas, vise (adversaires), mortel, nuisance, protection, renvoi, fige, repousse, mort, victoire, releve (jouée selon l'avancée de la réanimation).
- **Format** : cases de 32×32, mage tourné vers la droite, pieds en bas de la ligne 29.
  La hitbox (8×14, de x=12 à 19 et de y=16 à 29 ; 8×6 baissé, y=24 à 29) ne dépend jamais du skin.
  Une animation peut gagner ou perdre des images : son étiquette dit où elle commence et finit.
- **Contour noir** : ajouté automatiquement.

`skin.json` :
- `palette` : remplace une couleur par une autre dans toutes les images.
- `teinte` : couche dessinée en gris et colorée, par `"joueur"` ou une couleur fixe comme `"#cc3344"`.
- `animations` : `fps` et `boucle` pour chaque mouvement.

Les adversaires de la survie combinent les mêmes pièces : voir `RIVAL_PIECES` dans `src/view/skin_lib.gd`.
