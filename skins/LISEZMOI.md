# Ajouter un skin

1. Crée `skins/<mon_skin>/skin.json` (copie celui de `dandy`). Il apparaît tout seul dans le salon et le menu de test.
2. Ajoute seulement les images que tu veux changer : `skins/<mon_skin>/<couche>/<animation>.png`.
   Tout ce qui manque est repris du skin indiqué par `base`.

- **Couches**, de l'arrière vers l'avant : `cape`, `corps`, `chapeau`, `baguette`.
- **Animations** : repos, course, saut, chute, mur, rebord, baisse, glissade, dash, dash_haut, dash_bas, mortel, nuisance, protection, renvoi, fige, repousse, mort, victoire.
- **Format** : bande horizontale de cases 32×32, mage tourné vers la droite, pieds en bas de la ligne 29.
  La hitbox (8×14, de x=12 à 19 et de y=16 à 29 ; 8×6 baissé, y=24 à 29) ne dépend jamais du skin.
  Les quatre couches d'une même animation doivent avoir le même nombre de cases.
- **Contour noir** : ajouté automatiquement.

`skin.json` :
- `palette` : remplace une couleur par une autre dans toutes les images.
- `teinte` : couche dessinée en gris et colorée, par `"joueur"` ou une couleur fixe comme `"#cc3344"`.
- `effet` : couleur des sorts, `"joueur"` ou une couleur fixe.
- `animations` : `fps` et `boucle` pour chaque mouvement.

Pour itérer : Menu Test > Animations. Les images se rechargent dès que tu enregistres le fichier.
