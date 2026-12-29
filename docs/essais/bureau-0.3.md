# OrbMeka Bureau 0.3 : ce qui a déjà été essayé

**Pour le prochain Claude qui relit, essaie ou change OrbMeka Bureau : lire ceci d'abord. Ce qui est dans « Sûr » ne se refait pas.**
La vitesse est à part : [bureau-0.3-optimisation.md](bureau-0.3-optimisation.md).

## Quand refaire quelque chose

1. **Rien n'a changé depuis** : ne rien refaire. Pour le savoir : `git diff --stat 03973f8 -- scripts tests tools .github` (l'état exact essayé les 28 et 29.12.2026, celui du commit de la 0.3 sur `dev`).
2. **Un fichier a changé** : relire seulement ce qui a changé, et relancer seulement les essais de sa ligne dans « Sûr », avec la partie du banc écrite au bout.
3. **Nouveau numéro du bureau à publier** : les parties 8 et 9 du banc, toujours, avec les programmes qui viennent d'être fabriqués (règle du projet).
   Pour la 0.3, publiée le 29.12.2026 : partie 8 refaite juste avant, avec le programme final (10 essais, 0 échec). Partie 9 verte le 28.12, pas refaite : la Poubelle et la suppression des anciens mondes n'ont pas changé depuis (choix de l'utilisateur).
4. **Plus utile que de refaire** : « Jamais essayé », plus bas.

Un essai vert une fois suffit. Rouge une fois : le relancer seul, PC calme, avant de chercher (« Échecs vus »).

## Sûr

Le chiffre : le nombre de vérifications, toutes réussies. Un essai s'appelle tests/<nom>_test.gd. Les fichiers sont dans scripts/launcher/, sauf quand c'est dit. « Banc » : la partie à refaire si ces fichiers changent.

| Sujet | Fichiers | Essais | Banc |
|---|---|---|---|
| Joueurs, codes (#271) | players, players_page, instances | joueurs 150, joueurs_page 25, poubelle_joueurs 137 | |
| Instances, « Mon jeu » | instances, launcher_instances | instances 225, mon_jeu 209, versions_instance 145, jeu_direct 102, anciens_fichiers 83, bureau_mon_jeu 37 | 3, 4, 7 |
| Listes et dossiers des mondes | world_folders, scripts/world/ : world_tree, world_layout, world_store | rangement_mondes 342, dossiers_mondes 536, dossiers_mondes_abimes 420, rangement_coupures 45, rangement_ensemble 29, exception_dossiers 295, petits_defauts 128 | 2 à 5 |
| Copies de sécurité, retour d'une ancienne version | scripts/world/world_copies, safe_files, launcher_page (`read_return`) | copies_mondes 196, launcher_dossiers 132, deux_programmes 43, menu_copies 38, fichiers_surs 25 | 2 à 4 |
| Poubelle (#492) | trash_bin, trash_page, old_worlds | poubelle 198, poubelle_anciens 175, poubelle_anciens_coupures 14, poubelle_coupures 12, poubelle_refus 8, poubelle_joueurs 137, poubelle_recente 69 | 4, 9 |
| Stockage (#491) | storage, storage_page | stockage 81, stockage_supprimer 103 | 9 |
| « Réparer » | repair, repair_elsewhere, repair_page, repair_versions, file_rules | reparer 334, reparer_fichiers 348, reparer_reprises 329, reparer_surete 125, reparer_places 367, reparer_pannes 197, reparer_zip 61, reparer_page 133, reparer_ailleurs 174, reparer_a_part 105, rangement_bureau 30 | 4, 6 |
| Instance plus récente que le bureau (#495) | known_layout, et tout ce qui demande `too_new` | reparer_recente 292, version_plus_recente 129, version_future 67 | |
| Un seul .exe, version à l'ouverture (#496) | desk_versions, desk_versions_page, desk_door, desk_guard, desk_options | bureau_versions 214, bureau_porte 59, bureau_porte_ratee 25, gardien 91, bureau_jouer 96, bureau_apart 130, raccourci 54 | 8 |
| Raccourcis de mondes (#451) | world_shortcuts, scripts/menus/app* | raccourcis 215, raccourcis_menu 100, raccourcis_dangers 55, dossiers_menu 147 | |
| Launcher | launcher_page, launcher_worlds, launcher_library, launcher_notes | launcher 137, launcher_panneaux 43, launcher_zip 134, launcher_dossiers 132 | 1, 2 |
| Rapport de plantage | crash_report, crash_page | plantage 185 | |
| « Tout sauvegarder » | backup, zip_backup | sauvegarde_complete 109, sauvegarde_zip 161 | 6 |
| Écrans, apparence, sons | start_screen, desk_header, scripts/menus/look | bureau_ecran 247, bureau_pages 62, ecran_depart 74, bureau_sons 43, apparence_auto 23 | |
| Fabriquer et sortir seul | tools/exporter_bureau.py, tools/publier_bureau.py, .github/workflows/bureau.yml | bureau_export 36, bureau_seul 14, public_launcher 9, `tools/publier_bureau_essai.py` 26 (faux GitHub) | 8 |

## Avec les vraies anciennes versions (le banc)

`py -3.13 -X utf8 tools/essais_versions/essais.py --partie N`. Aucun monde perdu, dans aucune partie. Faites le 28.12 sur le code final, sauf une petite correction de desk_guard (`_pass_on`), ajoutée après les parties 2 à 7 et 9, qui ne s'en servent pas.
Refaites le 28.12 au soir, après les demandes de l'utilisateur, avec le nouveau programme : 4, 6, 8 et 9, 0 échec.

| Partie | Ce qu'elle fait | Résultat |
|---|---|---|
| 1 | Ce que font les anciennes versions, seules : à ne plus jamais refaire, elles ne changent pas | 33 essais, 0 échec |
| 2 | Allers et retours d'un même dossier entre anciennes versions et aujourd'hui | 27 essais, 2 031 vérifications, 0 échec |
| 3 | Une instance devant les vraies 0.1.3.3 et 0.1.3.4 | 28 essais, 1 149 vérifications, 0 échec |
| 4 | « Mon jeu », les dossiers « Non », la Poubelle et « Réparer » devant les vraies anciennes versions | 25 essais, 3 594 vérifications, 0 échec (et les 9 sur d'anciennes versions seules : 0 échec) |
| 5 | La vraie 0.1.3.6, la vraie 0.1.3.7 et aujourd'hui, dans les deux sens | 4 essais, 400 vérifications, 0 échec |
| 6 | Le zip de tout OrbMeka, puis « Réparer » sur un PC vide | 3 essais, 219 vérifications, 0 échec |
| 7 | Le bureau sur un PC où de vraies versions publiées jouent encore | 4 essais, 436 vérifications, 0 échec |
| 8 | Retour aux bureaux 0.1 et 0.2, puis de nouveau la 0.3, avec les vrais programmes | 10 essais, 839 vérifications, 0 échec ; refaite deux fois avec un programme plus récent : 1 échec, qui n'est pas revenu (« Échecs vus »), puis 0 |
| 9 | Mondes des « Anciennes versions du jeu » à la Poubelle et retour, programme tué en plein travail | 23 essais, 738 vérifications, 0 échec |

## Essayé à part (aucun test gardé : ne pas le refaire sans raison)

Leurs outils (joueur au hasard, vieux bureaux, mesures) ne sont pas dans le dépôt ; ils sont gardés sur le PC, et la mémoire de Claude dit où.
Faits pendant la journée, avant les dernières corrections sur les fichiers tenus, sauf le vrai programme ouvert et fermé.

- **Au hasard** : 125 manches, 940 gestes, programme tué 239 fois, de 1 à 3 programmes à la fois, plusieurs joueurs. Aucun monde perdu, vidé ni caché. 11 dégâts faits exprès, pour vérifier l'essai lui-même : tous vus.
- **Programme tué pendant une suppression depuis « Stockage »** (versions, copies, « Mon jeu », Poubelle) : 106 fois. Rien de perdu.
- **Plusieurs joueurs, avec le vrai code des bureaux 0.1 et 0.2 entre deux passages de la 0.3** : « Mon jeu » d'un joueur jeté là-bas, repris ou non ; annonce d'effacement faite là-bas avec un autre joueur devant ; monde puis instance
  jetés là-bas. Tout reste à son joueur.
- **Un monde seul d'une version du jeu plus récente, dans « Réparer »** : dossier, zip, zip dans un dossier, 12 états, intacts ou abîmés. L'original ne change jamais.
- **Un fichier tenu par un autre programme au pire moment** (antivirus) : listes, fiches, copies, notes, liste des joueurs. C'est de là que venaient les défauts les plus sérieux (plus bas).
- **Un vrai .exe coupé**, de la moitié à 12 octets manquants : Windows refuse toujours de l'ouvrir, et rien n'est remplacé.
- **Le vrai programme ouvert puis fermé par sa croix** : 0.2 et 0.3, quatre fois chacun : code 0 à chaque fois. Pareil pour son gardien (le petit programme sans fenêtre qui attend la fin d'une partie), même quand une autre version prend sa place pendant la partie.
- **Écrans** : toutes les pages du bureau en sombre et en clair, fenêtre de 800 × 450, texte le plus grand et le plus petit, quatre joueurs. Rien d'inaccessible. Le fond clair derrière les menus du jeu, sur d'anciennes captures : photo prise
  trop tôt, pas un défaut.
- **Relecture** : chaque fichier de scripts/launcher/, world_copies, world_tree, world_layout, world_store, publier_bureau.py et bureau.yml, par un œil neuf. Cherché partout : monde perdu ou caché, fichier à moitié écrit, lien Windows
  traversé, adresse vide, deux programmes à la fois, code de joueur en clair. Les liens, les adresses vides et les codes : rien trouvé.

## Les tests vérifient-ils vraiment ? (28.12 au soir)

Dans des copies du projet, chaque condition du code était sabotée seule (une garde qui ne se déclenche plus, un geste qui n'est plus fait) : le test doit échouer. 1 095 sabotages, 740 vus par les tests essayés.

| Fichier | Sabotées | Vues | Avec quels tests |
|---|---|---|---|
| players | 37 | 34 | joueurs, joueurs_page, poubelle_joueurs |
| trash_bin, old_worlds | 358 | 243 | poubelle et sa famille, joueurs |
| storage, storage_page | 157 | 104 | stockage, stockage_supprimer |
| world_shortcuts | 83 | 70 | raccourcis, raccourcis_dangers |
| world_copies | 250 | 171 | copies_mondes, version_plus_recente |
| launcher_page (retour et lancement), desk_guard, safe_files | 204 | 117 | launcher_dossiers, gardien, version_plus_recente |

- **Aucun défaut du programme trouvé.** Cinq vérifications manquaient dans les tests, ajoutées et prouvées (elles échouent sur le code saboté) : la liste des joueurs abîmée ne se récrit pas, même demandée directement ; la ligne d'un ancien monde ne
  revient jamais sans son dossier, ni vers le dossier d'un autre ; les copies d'un monde qui attendent leur instance ne s'effacent pas au bout de leurs jours ; une version du jeu entière n'est jamais prise pour un téléchargement coupé.
- Les sabotages pas vus ont été relus dans le code, pas prouvés un à un : une deuxième garde fait déjà le travail, c'est de l'affichage, ou un autre test, pas essayé ici, s'en occupe (launcher, instances, bureau_jouer…).
- Pas fait : instances, world_folders, known_layout, et l'écran du launcher. À reprendre là, si besoin ; l'outil est avec les notes de la relecture, hors du dépôt (« sabotage »).

## Trouvé et corrigé le 28.12, avant la publication

Chaque correction a sa vérification, vue échouer sur le code d'avant. Aucun de ces défauts ne perdait un monde avec un seul joueur et sans antivirus.

| Défaut | Où |
|---|---|
| Fichier tenu plus de 0,2 s par un autre programme, pris pour vide : liste récrite sans ses mondes, classement en sous-dossiers perdu, ancienne version lancée sans copie de sécurité, copie incomplète gardée comme bonne. Maintenant : rien n'est écrit, et c'est dit (`only_held`) | safe_files, world_layout, world_copies, world_tree, world_folders, launcher_page |
| Pareil pour la liste des joueurs : toutes les instances données au premier | instances (`add_player`) |
| « Tout vider » effaçait aussi ce qui était arrivé dans la Poubelle après la question | trash_bin, trash_page |
| Annoncée par un ancien programme devant un autre joueur, une chose s'effaçait sans que son joueur l'ait su | trash_bin (`annonce_sue`) |
| Copie de sécurité coupée pendant sa suppression : restait dans la liste, à moitié | world_copies (`remove`) |
| « Mon jeu » d'un joueur remplacé par un vide après un passage par le bureau 0.1 ou 0.2 | instances (`_noted_his`) |
| Instance rangée par une version plus récente : pouvait être renommée ou déplacée | instances (`_newer_inside`) |
| Fiche d'instance abîmée réparée sans sa version ni son joueur ; statistiques illisibles : fichiers d'un monde plus récent remplacés | repair |
| « Réparer un autre dossier » : sauvegarde entière refusée pour un seul monde plus récent ; instances d'un sous-dossier oubliées ; instance invisible car à un autre joueur | repair_elsewhere |
| « Plus tard » après « Attention », ou gardien encore là : version du bureau notée ratée pour un jour | start_screen, desk_versions |
| Programme remplacé pendant une partie : son gardien ne pouvait plus finir, le bureau ne revenait pas. Le nouveau, encore tenu par un antivirus : réessayé 60 s | desk_guard (`_replaced`, `_pass_on`) |
| Mondes ou versions du joueur d'avant montrés un instant dans « Stockage » et le launcher | storage_page, launcher_page |
| Noms invisibles quand Windows change d'apparence, bureau ouvert | start_screen, launcher_instances, launcher_worlds, players_page |
| Petites phrases inexactes ou cachées, pseudos coupés, code collé avec un espace invisible | players, players_page, desk_versions_page, launcher_notes, LISEZ-MOI.txt |

## Échecs vus, et ce qu'on en sait

- **À ne pas prendre pour un défaut du code** : le même test lancé deux fois en même temps (même dossier d'essai) ; un test qui lit un fichier à l'instant où il est remplacé ; un script du projet lu pendant qu'il s'écrit.
- launcher_dossiers, « closed: read again, the setting is back » : raté une fois, puis 150 passages sans échec. Le signe d'un programme fermé se voit encore un instant : la note attend, le réglage revient la fois d'après. Le test le fait exprès.
- « damaged (cut) », dans bureau_versions : Windows montre 1 ou 2 ms un fichier déjà effacé ; 30 réussites sur 30 depuis.
- Partie 8, vrais-bureaux 0.1.3.9 : une fois, le vieux programme 0.1, déjà publié, n'était pas fermé 20 s après sa croix. Refait 3 fois sans échec, et sa croix appuyée à 11 moments différents : 0 échec. Cause inconnue ; aucun fichier abîmé.
- animaux, « aiming at an animal within reach gives its name » (un test du jeu) : raté une fois avec cinq autres tests à côté, réussi ensuite seul. Rien à voir avec le bureau.
- gardien, « the note is read » : la note est absente ou vide un instant pendant son remplacement ; le test attend maintenant une note entière.
- raccourcis_test.gd, le 29.12 : « Réparer » finds nothing more, rouge une fois, PC chargé, puis vert huit fois, chargé ou non. Cause très probable, refaite le même jour : un vrai OrbMeka.exe (d'un autre essai) qui s'ouvre entre les deux regards ajoute une ligne. L'essai ne regarde plus les programmes du PC ; un deuxième faux échec, « (held) », est corrigé aussi. Depuis : 44 passages sur 44.
- Vus une seule fois, jamais refaits, cause inconnue : instances (« gone: « Mon jeu » instead »), launcher_dossiers (« launcher opened again while playing »), bureau_sons (« closed during a sound »).
- Arrêt brutal de Godot 0xC0000374, 3 fois ce jour-là pendant des tests ou des captures (40 depuis le 23.12) : jamais avec le vrai programme, jamais au même endroit, cause inconnue.

## Raccourcis de mondes avec les vrais programmes (29.12, version du jeu 0.1.3.11)

`py -3.13 tools/essais_versions/fabriquer_jeu.py`, puis `py -3.13 -X utf8 tools/essais_versions/essais.py --partie 10` (raccourcis.py, environ 10 min) : 4 essais, 264 vérifications, 0 échec.

- Programmes : OrbMeka Bureau 0.3 publié ; jeu 0.1.3.10 refait depuis son tag ; jeu 0.1.3.11 fait depuis le dossier de travail, avant de monter son numéro. Un script appuie sur leurs vrais boutons : pas une vraie souris.
- Fait : créer, voir après le passage en 0.1.3.11, ouvrir, quitter, revenir, enlever ; la croix de Windows et le programme tué à 7 moments ; le vrai monde renommé, jeté, repris, introuvable ; deux versions du jeu différentes ;
  une instance déjà ouverte ; retour en 0.1.3.10, puis de nouveau en 0.1.3.11. Seul le monde visité change, à l'octet près.
- Pas fait : le vrai téléchargement de la 0.1.3.11 par le launcher (seulement une fois publiée) ; la croix rouge du plein écran pendant une visite.

## Jamais essayé

- Un disque vraiment plein (seulement des écritures refusées une à une) ; une vraie coupure de courant.
- Un raccourci avec plusieurs joueurs et un code, ou pendant qu'un vrai antivirus tient un fichier.
- Télécharger et remplacer la 0.3 depuis la vraie Release : seulement une fois publiée.
- Coller un code depuis un vrai gestionnaire de mots de passe ; un vrai changement d'apparence de Windows (il est imité).
- Une vraie souris et un vrai joueur : les essais appuient sur les boutons par le code.
- Un vrai antivirus : il est imité par un programme qui tient le fichier. Un fichier tenu plus de 1,65 s pendant son remplacement : seulement lu dans le code.
- Au hasard : pas avec une ancienne version ouverte en même temps, ni avec de très gros mondes.
- « Réparer » : une reprise de copie arrêtée en route, dans un monde dont les statistiques sont aussi illisibles.

## À regarder

- `Folders.still` (« seulement regarder ») est partagé entre les fils : deux regards croisés pourraient le laisser à « vrai » jusqu'à la fermeture. Un .tmp se lirait encore, mais ne serait pas remis à sa place. Jamais vu ; lu dans le code.
- « Joueurs » : la corbeille sous un joueur est la grise, alors qu'ailleurs la grise veut dire « d'ici seulement ».
- Dans le jeu, « Mes mondes » montre comme « abîmé » un monde dont la fiche est tenue par un autre programme ; le message au-dessus dit la vraie raison (scripts/menus/app_folders.gd).
- world_copies.gd, `keep_last` : une copie dont la note (copie.json) est tenue plus de 0,2 s passe pour la plus vieille. Tant qu'elle est tenue, Windows refuse de l'effacer ; rendue dans les 20 ms qui suivent, la plus récente partirait
  à la place de la plus vieille. Le monde et les autres copies restent. Le jour où ce fichier change : ne jamais effacer une copie sans date dont la note est `only_held`.

## Demandé par l'utilisateur pendant son essai (28.12) : codé et essayé

- « Tout sauvegarder » dit aussi pendant la sauvegarde dans quel dossier va le zip (launcher_page.gd, `_make_zip`).
- « Copier des mondes » : on ne savait pas dans quel sens ça allait. « Envoyer » ou « Apporter », d'où → vers où avec les images et les versions du jeu, puis deux étapes (launcher_worlds.gd `ask_copy`, launcher_instances.gd `copy_worlds`).
  « Anciennes versions du jeu » à la fin, jamais choisi d'avance ; une instance sans monde s'ouvre sur « Apporter ».
- Les avertissements disent que c'est l'**instance** qui est dans une version du jeu trop ancienne, et laquelle (`TOO_OLD`, storage.gd `why_not_worlds`).
- Raccourcis de mondes dès maintenant, vers une instance de n'importe quelle version du jeu ; « Stockage » les montre, « Instances » non (#502, son choix du 29.12). « Mes mondes », dans le jeu, seulement à partir de la 0.1.3.11 (#497). Un monde des « Anciennes versions
  du jeu », ou d'une instance d'avant la 0.1.3.4, se copie seulement.
- Le premier joueur, déjà entré, va chez un autre joueur sans son code et sans l'enlever (players.gd `leads`). Il pouvait déjà enlever ce code : rien de plus ne lui est ouvert.
- « Réparer OrbMeka », le raccourci, s'ouvre sans code (start_screen.gd `_only_repairs`) ; toute autre page demande le code. Une instance réparée ainsi, sans joueur connu, va au premier joueur.
- Relu ensuite par un œil neuf, puis corrigé : « Réparer » sans code ne change pas la version du jeu d'une instance ; « Nouvelle instance » copie toujours un monde d'une instance d'avant la 0.1.3.4 (un raccourci y était promis, et le monde n'arrivait
  pas) ; un raccourci porte partout le nom que montre sa ligne ; des statistiques illisibles ne sont plus prises pour une instance trop ancienne. Un raccourci cassé : 11 ms pour 144 mondes, gardé en mémoire tant que rien ne change.
- La croix qui ferme tout est la seule en bleu foncé (launcher_theme.gd `CROSS_CLOSES`) : l'accueil, et « Joueurs » quand un code est attendu. Elle ne répond pas pendant 500 ms après l'arrivée sur la page (start_screen.gd `_just_came`, #499) :
  le deuxième clic d'un double-clic sur la croix d'une page tombait dessus. Celle de Windows ferme toujours tout de suite. Essayé dans bureau_ecran_test.gd, avec de vrais clics sur sept pages.
- 29.12 : son de survol après 150 ms sur le même bouton (desk_sounds.gd `HOVER_S`, #501) ; corbeille rouge d'un raccourci : l'original à la Poubelle et tous ses raccourcis enlevés, refusé d'un bloc si l'une de ces instances est ouverte (storage.gd
  `remove_original`, #502) ; code gardé après une partie (`Desk.ENTERED`, jamais dans un fichier) et l'option « Redemander le code du joueur après une partie » (desk_options.gd `ASKS`, #503). Essayé : 17 essais de ce qui a changé. Pas essayé : une
  vraie partie avec le vrai programme et un vrai code (le gardien, lui, est un vrai programme à part dans gardien_test.gd).
- Pour plus tard : niveaux des joueurs (administrateur…), bureau 1.0 (#498) ; dans le jeu, seulement les réglages propres à chacun (#460).

## À décider par l'utilisateur

- Une version plus récente du bureau, seulement téléchargée, s'ouvre à la place de l'autre avec « La dernière utilisée ».

## Limites connues, gardées exprès

- Les jeux 0.1.3.6 à 0.1.3.10 et les bureaux 0.1 et 0.2 ne connaissent pas les joueurs : ils montrent tout à tous, et vident la Poubelle de tous après 60 jours. Une instance faite par eux n'est à personne : tous la voient.
- Bureaux 0.1 et 0.2 : ils ne reprennent pas un ancien monde jeté avec la 0.3, et peuvent perdre des valeurs inconnues en changeant la version d'une instance plus récente qu'eux (ils font une copie avant). « Mon jeu » renommée là-bas, puis
  une autre créée sous ce nom : la nouvelle passe pour « Mon jeu », l'ancienne reste dans la liste.
- Ancienne version du jeu ouverte à l'instant exact où sa liste de mondes est remplacée : elle peut la croire vide. Les dossiers restent, « Réparer » remet les lignes.
- Un code protège dans OrbMeka, pas dans Windows. « Tout sauvegarder » emporte les mondes de tous les joueurs. « Réparer » montre les noms des instances et des mondes de tous, même sans code par son raccourci.
- Reprendre une copie est refusé si le monde contient un sous-dossier de terrain inconnu ; la phrase affichée n'est pas tout à fait juste, rien ne bouge.
- « Bientôt effacé » attend le joueur à qui c'est : s'il ne revient jamais, ses éléments restent.
- Une copie de monde arrêtée au milieu laisse un dossier « .en-cours-… », enlevé à la prochaine copie au même endroit.
- Un monde ou une liste tenus par un autre programme : une version plus ancienne du jeu ne se lance pas, et le monde est nommé. Pareil pour une copie reprise qui n'arrive jamais à se finir.
- « Réparer » : un monde aux statistiques coupées, avec une zone abîmée elle aussi, ne se répare plus seul (c'est dit, ses copies sont là). Un monde d'une version plus récente qui n'a plus du tout ses statistiques est pris pour un vieux monde :
  ses fichiers peuvent revenir d'une vieille copie (ce qui est remplacé est mis de côté d'abord).
- Une instance copiée dans l'explorateur, puis l'originale emportée ailleurs : un monde jeté de l'originale revient dans la copie.
- Mémoire (#493) : arrêtée par l'utilisateur, ne pas la reprendre. Mesures : docs/mesures/bureau-0.2_memoire.txt.

## Aller vite, sans danger

- Tests : `.\tests\run_all.ps1 -Only a,b` (6 à la fois, un seul lancement sur tout le PC). Tous ceux de « Sûr », avec les tests du jeu qui chargent ces fichiers (116) : 11 min. « Réparer » est le plus long : `-TimeoutSeconds 300`.
- Banc : un seul lancement à la fois, rien d'autre dans `.godot/essais/v` et `anciennes`. Plusieurs parties d'un coup, six programmes à la fois : `$env:ESSAIS_ENSEMBLE=6; py -3.13 -X utf8 tools/essais_versions/essais.py --seulement nom,nom`
  (15 min pour les parties 2 à 7, 9 min pour les 8 et 9). Il s'arrête seul au-delà de 80 % de mémoire. Dans la partie 4, `mj-vieux`, `non-vieux` et `bac-vieux` n'essaient que d'anciennes versions : inutile de les refaire.
- Prouver un défaut : garder une copie de `scripts/` d'avant, et lancer le même test sur elle (`--path <copie>`), pour le voir échouer.
- Un vrai programme tué n'a pas encore rendu ses fichiers quand Windows le dit arrêté : attendre qu'ils se rouvrent.
