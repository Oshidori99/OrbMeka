# OrbMeka Bureau 0.3 : rapport d'optimisation

**Pour le prochain Claude : lire ceci avant d'accélérer le bureau.** Ce qui est mesuré ici ne se remesure que si ses fichiers ont changé. Ce qui est écarté l'est pour une raison : ne pas le refaire
sans en avoir une nouvelle. Essais et sécurité : [bureau-0.3.md](bureau-0.3.md). Idées pour le jeu lui-même : [docs/idees/optimisation.md](../idees/optimisation.md).

## En bref (28.12.2026)

- **Départ** : avec le vrai programme, la 0.3 avait 0,12 s de plus que la 0.2 ; il en reste 0,04 s (tableau plus bas).
- **Écrans** : tout s'ouvre en moins de 0,2 s, même avec 200 mondes, sauf « Réparer » la première fois (0,37 s, puis 0,33 s au premier regard).
- **Au repos** : rien ne tourne en boucle, pareil que la 0.2.
- **Ce qui coûte encore** : charger un script à la première ouverture d'une page. Le reste se compte en millisecondes.

## Comment c'est mesuré

- « Figé » : le plus long moment sans nouvelle image pendant un geste ; c'est ce que le joueur sent. On garde le minimum et la médiane : le PC faisait d'autres essais en même temps.
- **Lourd** : 20 instances, 200 mondes, 300 copies, 4 joueurs, 15 versions du jeu. **Réaliste** : 4 instances, 20 mondes, 30 copies, 2 joueurs.
- **Depuis les sources**, chaque script est compilé au départ : plus lent que le vrai programme, bon seulement pour comparer deux codes. **Paquet exporté** (`--main-pack`) : comme le vrai programme.
- Comparer deux codes : un passage de chacun à tour de rôle, au moins 5 fois, jamais pendant le banc des anciennes versions ni les tests.

## Le départ

Médiane, PC calme, un passage de chacun à tour de rôle, sans fenêtre, du premier script à la première image de l'accueil (le temps que Windows met à ouvrir le programme n'y est pas).

| | Vrai programme (9 passages) | Depuis les sources (7 passages) |
|---|---|---|
| OrbMeka Bureau 0.2 | 491 ms | 727 ms |
| 0.3, avant ces corrections | 616 ms | 893 ms |
| 0.3, maintenant | 528 ms | 803 ms |

Où va le temps, vrai programme de maintenant : scripts des versions du bureau 119 ms ; finish_first.gd 39 ; la porte 4 ; instances.begin 80 ; scripts de l'écran 172 ; première image 114, dont les notes de l'accueil (la plus grosse part).
Par rapport à la 0.2, il ne reste que deux scripts de plus : `players.gd` et `look.gd`, tous les deux nécessaires.

## Chaque écran, joueur « lourd », paquet exporté

Figé, minimum / médiane en ms, 7 passages. « 1 » : la première fois ; « 2 » : ensuite. Mesuré avant les dernières corrections de sécurité, et pas remesuré depuis : elles ne lisent un fichier de plus que quand une lecture n'a rien donné.
« Maintenant » : ce que gagnent les corrections de vitesse, mesuré sur une copie.

| Geste | 1 | 2 |
|---|---|---|
| Ouverture jusqu'à l'accueil | 429 / 541 | |
| Launcher | 64 / 109 | 81 / 103 |
| Instances | 107 / 130 | 84 / 100 |
| Poubelle | 130 / 158 | 54 / 59, maintenant 42 / 45 |
| « Réparer », ouvrir | 378 / 427 | 6 / 7 |
| « Réparer », premier regard | 432 / 482, maintenant 331 / 385 | 0 / 1 |
| Stockage | 192 / 212 | 4 / 5 |
| Rapport de plantage | 99 / 113 | 52 / 82 |
| Paramètres | 31 / 37 | 6 / 6 |
| Versions d'OrbMeka Bureau | 101 / 113 | 7 / 8 |
| Mods | 8 / 10 | 4 / 5 |
| Joueurs | 82 / 93 | 10 / 11 |
| Changer de joueur | 91 / 118 | 88 / 104 |
| Choisir une instance | 113 / 132 | 98 / 115 |
| Launcher des « Anciennes versions du jeu », dernière version jouée pas notée | 141 / 164 | 136 / 146 |
| Jouer | 112 / 142 | 106 / 119 |

## Ce qui a été accéléré

| Quoi | Avant | Maintenant | Où |
|---|---|---|---|
| Départ : l'apparence se lit sans charger les paramètres du bureau ni les raccourcis Windows | 616 ms | 528 ms, avec la ligne d'après | scripts/menus/look.gd (`of_desk`), start_screen.gd (`_follow_look`), desk_door.gd |
| Départ : known_layout.gd, old_worlds.gd et world_shortcuts.gd chargés seulement quand ils servent | | | instances.gd (`too_new`), trash_bin.gd, launcher_page.gd et launcher_instances.gd (`SHORTCUTS`) |
| « Réparer », premier regard : world_tree.gd chargé d'abord, il emmène les deux autres | 432 ms | 331 ms | repair.gd et repair_elsewhere.gd (`ready`) |
| Poubelle lue une seule fois par page | 54 ms | 42 ms | trash_bin.gd (`looked`), trash_page.gd (`fill`) |
| Poubelle de 202 choses, liste | 270 à 380 ms (après une correction de sécurité) | 120 ms, comme avant elle | trash_bin.gd (`_is_mine`, `_binned`) |
| Poubelle de 202 choses, « Tout vider » | 6,7 à 7,9 s | 3,8 à 4,5 s | trash_bin.gd (`erase_all`) |
| « Stockage » tout rempli, lourd | 4,87 s | 2,74 s, dans un fil, le total monte à l'écran | storage.gd |
| « Instances », un raccourci de monde cassé cherché parmi 144 mondes, à chaque ligne ouverte | 79 ms à chaque fois | 79 ms la première fois, puis 11 ms | launcher_instances.gd (`_links_read`) |

## Étudié, puis écarté

- **Garder les versions du jeu déjà lues par le launcher** (`main_version(on_pc)`) : 136 → 41 ms en entrant dans les « Anciennes versions du jeu ». Écarté : la réponse peut dater d'avant ce qu'un autre programme vient de changer, pour un
  geste rare. À reprendre seulement si l'on relit au moment de lancer.
- **Une seule question à Windows au lieu de deux** dans `Instances._is_link` et `Folders.names_in` : quelques millisecondes. Écarté : ces deux fonctions décident de ce qui s'efface ; leur double question est voulue.
- **Charger les pages dans un fil, à l'avance** : enlèverait 0,1 à 0,4 s à la première ouverture. Pas essayé : de la mémoire en plus pour des pages peut-être jamais ouvertes, et un fil encore là quand le programme se ferme.
- **Mémoire** (#493) : arrêtée par l'utilisateur, ne pas la reprendre. Mesures : docs/mesures/bureau-0.2_memoire.txt.

## Pistes pas commencées

- « Réparer », ouvrir la première fois : 0,37 s, repair_page.gd et ce qu'il charge ; le lire au calme dans un autre fil, avec la précaution de start_screen.gd (`_finish_reading`).
- « Stockage » : `_walk_files` pose deux questions à Windows par fichier (lien ? taille ?), environ 0,3 ms par fichier, dans un fil ; les copies d'un monde cherchées deux fois, environ 0,2 s à gagner sur 9 000 fichiers.
- Retour d'une partie : Windows interrogé trois fois (`tasklist`), 0,18 s sur 1,5 à 1,9 s, dans un code qui protège les mondes.
- Programme ouvert depuis Téléchargements : quatre empreintes à chaque départ, 0,17 s, dans un fil, invisible.
- Web : lu dans le code, jamais mesuré pour ces pages.

## Pièges

- Des dizaines d'arrêts brutaux de Godot **en quittant** (c0000005) sont apparus en mesurant depuis les sources, avec les pages ouvertes à toute vitesse ; plus aucun avec un paquet exporté. Le vrai programme, ouvert puis fermé par sa croix
  à chaque version fabriquée : toujours le code 0. Mesurer avec un paquet exporté.
- Un premier passage est toujours plus lent (Windows lit le disque) : le jeter.
- Une correction de sécurité peut coûter du temps (la Poubelle, plus haut) : remesurer ce qu'elle touche.
