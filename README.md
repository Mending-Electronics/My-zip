# ZIP — jeu de logique

Recréation en Flutter du jeu ZIP de LinkedIn, joyable sur Android, Web et Linux.
BONUS : le jeu "Color Link" (issu de la finale de la saison 3 de *The Devil's Plan: Dead Again*), en mode 1 joueur contre l'appareil.

![Dart](https://img.shields.io/badge/Dart-0175C2?logo=dart&logoColor=white)
![Flutter](https://img.shields.io/badge/Flutter-02569B?logo=flutter&logoColor=white)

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
