# ZIP — jeu de logique

Recréation en Flutter du jeu ZIP de LinkedIn, jouable sur Android, le Web et Linux.

## Jouer

Depuis la racine du projet :

```sh
flutter run -d chrome
flutter run -d linux
```

Reliez les cases en partant du chiffre 1, en suivant les chiffres dans l’ordre
et sans repasser sur une case. Il faut remplir toute la grille pour terminer le
niveau. Un mauvais chiffre réinitialise le parcours, mais pas le chronomètre ;
le bouton de réinitialisation permet également de recommencer.

Les niveaux sont générés à la demande : la grille grandit tous les trois
niveaux et le nombre de chiffres augmente progressivement. Après une réussite,
le temps est enregistré, une confirmation s’affiche pendant cinq secondes,
puis le niveau suivant démarre.

Le bouton « Temps réalisés » affiche toutes les réussites et le record de
chaque niveau. Les temps sont conservés localement avec `shared_preferences`.

## Vérifications

```sh
flutter analyze
flutter test
```
