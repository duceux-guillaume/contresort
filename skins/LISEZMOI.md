# Retoucher les dessins

1. Ouvre `skins/mage.aseprite`. Un groupe par couche, un calque par pièce (affiche ceux que tu veux voir ensemble),
   une étiquette par animation.
2. Dessine, enregistre, puis lance `./contresort.sh exporter-skins`. Seules les images modifiées sont réécrites.
3. Regarde le résultat dans Test > Animations, qui se recharge tout seul.

Un nouveau calque dans un groupe devient une nouvelle pièce. Garde les étiquettes : leur nom est celui de l'animation.
Le mage est vu de **profil**, vers la droite : un œil, la cape au dos, bras et jambe proches clairs, lointains sombres.
La cape s'arrête au-dessus des bottes. Cape et chapeau sont en gris, le jeu leur donne la couleur du joueur.

# Ajouter un skin

1. Crée `skins/<mon_skin>/skin.json` (copie celui de `dandy`). Il apparaît tout seul dans le salon et le menu de test.
2. Choisis ses pièces dans `pieces` : une variante de `skins/pieces/<couche>/`, ou `""` pour ne rien mettre.
3. Pour dessiner toi-même : `skins/<mon_skin>/<couche>/<animation>.png` passe avant la pièce choisie.
   Un nouveau dossier dans `skins/pieces/<couche>/` devient une pièce utilisable par tous.

- **Couches**, de l'arrière vers l'avant : `cape`, `corps`, `cape_devant` (col et épaule, suit la cape choisie), `tete` (cheveux, barbe, masque), `chapeau`, `baguette`.
- **Animations** : repos, course, saut, chute, mur, rebord, baisse, glissade, dash, dash_haut, dash_bas, vise (adversaires), mortel, nuisance, protection, renvoi, fige, repousse, mort, victoire, releve (jouée selon l'avancée de la réanimation).
- **Format** : bande horizontale de cases 32×32, mage tourné vers la droite, pieds en bas de la ligne 29.
  La hitbox (8×14, de x=12 à 19 et de y=16 à 29 ; 8×6 baissé, y=24 à 29) ne dépend jamais du skin.
  Toutes les couches d'une même animation doivent avoir le même nombre de cases.
- **Contour noir** : ajouté automatiquement.

`skin.json` :
- `palette` : remplace une couleur par une autre dans toutes les images.
- `teinte` : couche dessinée en gris et colorée, par `"joueur"` ou une couleur fixe comme `"#cc3344"`.
- `animations` : `fps` et `boucle` pour chaque mouvement.

Pour itérer : Menu Test > Animations. Les images se rechargent dès que tu enregistres le fichier.

Les adversaires de la survie combinent les mêmes pièces : voir `RIVAL_PIECES` dans `src/view/skin_lib.gd`.
