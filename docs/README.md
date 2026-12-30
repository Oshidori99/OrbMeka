# OrbMeka™ — prototype 0.1.3.11

Godot 4.7 / GDScript. Formes et couleurs simples ; assets externes seulement sous licence vérifiée (sons CC0, assets/sounds/CREDITS.txt).

D'abord la série en cours, version par version ; puis le guide (« Lancer et choisir un monde »). Séries d'avant : [0.1.3, jusqu'à la 0.1.3.10](anciennes-versions/0.1.3.md) · [0.1.2](anciennes-versions/0.1.2.md) · [0.1.1](anciennes-versions/0.1.1.md) · [0.0.9](anciennes-versions/0.0.9.md) · [0.0.8](anciennes-versions/0.0.8.md) · [0.0.7](anciennes-versions/0.0.7.md) · [0.0.6](anciennes-versions/0.0.6.md) · [0.0.5](anciennes-versions/0.0.5.md) · [0.0.4](anciennes-versions/0.0.4.md) · [0.0.3](anciennes-versions/0.0.3.md) · [0.0.2](anciennes-versions/0.0.2.md). En deux lignes par version : [HISTORIQUE.txt](HISTORIQUE.txt).

## 0.1.3.11 — Plein écran, clic droit du pinceau, et fin de la série
Demandes de l'utilisateur (#504, #505, #494, #489, #506, #451, #497, #485). Dernière version de la série 0.1.3. La génération du terrain et les animaux ne changent pas. Aucun fichier du joueur ne change de place : pas de panneau
d'attention, et les numéros d'organisation restent les mêmes. OrbMeka Bureau reste en 0.3 : rien ne change pour lui. Point par point : HISTORIQUE.txt ; plan de la série : ORGANISATION-0.1.3.md ; détail technique : ORGANISATION.txt.
- **Plein écran** (menus/full_screen.gd) : Windows seulement, `window_mode` dans le fichier vidéo. Le réglage est comment le jeu s'ouvre ; « Basculer », F11 et Échap n'enregistrent rien. En plein écran, Échap est retenu, puis rejoué au relâchement
  s'il a duré moins d'une seconde.
- **Croix rouge** (menus/leave_cross.gd) : en plein écran seulement, dans la pause et à bout de forces. Même chemin que la croix de la fenêtre (leaving.gd).
- **« Personnalisé »** : `qualite_personnalisee`, une clé de plus dans le fichier vidéo ; pas de nouveau fichier.
- **Pinceau** (brush.gd, brush_menu.gd, gesture_shapes.gd, world_terrain.gd) : les réglages du clic droit sont rangés à l'intérieur de chaque pinceau. « Matières différentes » suit les cases visibles de la barre (inventory.gd, `matter_slots`),
  une fois chacune, et remplit la forme du bas vers le haut. L'onglet du clic droit reprend les groupes de l'onglet gauche.
- **Escaliers** (gesture_shapes.gd) : tournés, décalés, hauteur et longueur d'une marche de 1 à 4 ; au départ, exactement les mêmes sous-cellules qu'avant (24 000 cas comparés à l'ancien calcul). Leur place est à part de celle du cube et du pavé :
  un ancien pinceau décalé ne déplace pas ses escaliers. Zone, sens et place se règlent aussi à la souris (player.gd).
- **Droit devant** (gesture_shapes.gd, `_lane`, `_carried` ; signalé par l'utilisateur en l'essayant, 29.12) : la rangée d'un escalier ou d'un passage aux pieds est celle du joueur, plus celle de la visée : dans le passage, viser son mur
  prenait la rangée voisine (jusqu'à 47 % des visées essayées). Au bord d'une marche, c'est elle qui compte, pas le vide d'à côté. Posé : une marche déjà faite que le joueur touchait n'était pas comptée, la suite était une marche trop bas.
  Creusé en visant tout droit : exactement les mêmes sous-cellules qu'avant. Un passage arrêté par une autre matière (« Même matière ») le dit.
- **Enlever un escalier posé** (terrain/placed_steps.gd ; signalé par l'utilisateur en l'essayant, 29.12) : un passage creuse au-dessus des marches ; dehors, il n'y a là que de l'air, donc rien ne partait. Avec une forme d'escalier, viser une marche
  posée prend maintenant son escalier : reconnu à son profil (marches de la même longueur, chacune plus haute d'autant), d'où qu'on le regarde, quelles que soient la marche et la largeur réglées. Le sol d'origine ne part jamais, ni la terrasse, le
  mur ou le palier posés qu'il touche. L'air d'avant revient : le monde ne garde plus rien de cet endroit, et l'herbe repousse. Un clic maintenu finit ce qu'il a commencé : après l'escalier, il ne creuse pas le sol derrière.
- **« Inverser »** (brush.gd, `inverse` ; demande de l'utilisateur, 30.12), un réglage par clic, à part pour les escaliers ; écrit seulement s'il est allumé. Clic droit : l'autre escalier, devant soi (`run`). Clic gauche : les marches posées à partir des pieds, sans
  les reconnaître (placed_steps.gd, `forced`), avec les tailles du pinceau ; jamais le sol d'origine ; entre deux murs aussi. Cube et pavé : la profondeur vient vers soi. Contrepartie : laissé allumé, les formes suivantes partent aussi à l'envers. Test : tests/pinceau_inverser_test.gd.
- **Escaliers à la visée** (brush.gd, `starts_at_feet` ; demandes de l'utilisateur, 30.12) : « Aux pieds » s'éteint pour les escaliers, un réglage par clic, écrit seulement s'il est éteint ; l'escalier part alors de la sous-cellule visée, au milieu de sa largeur
  (gesture_shapes.gd, `steps_cells`), et une suite en plusieurs gestes attend à sa place (player.gd, `hold_shape`). « Placer à la souris » l'éteint et revient au jeu, sans glisser. Contrepartie : sans « Aux pieds », un escalier ne continue plus d'un clic à l'autre.
  30 marches (`STEPS_MOST`) : l'image de la surbrillance fait 64 × 64 points (aim_contour.gdshaderinc), 128 sous-cellules de haut.
- **« Figer »** (player.gd, `frozen` ; demande de l'utilisateur, 30.12) : garde ce qu'on visait et d'où (world_terrain.gd, `frozen_from`), et la forme calculée là (`frozen_shape`), refaite seulement si un réglage change. Le clic la fait d'où qu'on regarde (`gesture_target`), à portée de
  son point le plus proche ; un arbre ou un objet visé garde son geste au clic gauche. Finie, elle se libère et le clic tenu s'arrête. Casser la pierre avec une pioche n'oublie plus un passage montré à la souris avant sa fin (world_rocks.gd). Test : tests/pinceau_figer_test.gd.
- **« Par défaut »** (brush.gd, `is_fixed`, `_aside` ; demande de l'utilisateur, 30.12) : un pinceau à part, une sous-cellule à chaque clic ; ses fonctions de forme, de taille et de place ne font rien. Celui d'avant attend derrière, avec ce qui n'était pas gardé. Dans le fichier : une clé
  « defaut » dans le pinceau du moment, écrite seulement s'il a servi ; une version d'avant retrouve le pinceau d'avant. Un nouveau joueur commence toujours en Auto. Encore un clic dessus : toutes ses actions reviennent. **Copier et coller** (`copy_shape`, `paste_shape`) : la forme montrée,
  ses tailles et sa place, en mémoire seulement ; une forme déplacée collée dans Auto en fait un pinceau sans nom. Test : tests/pinceau_defaut_test.gd.
- **« Survie »** (brush.gd, `as_survival` ; world_terrain.gd, `tight` ; demande de l'utilisateur, 30.12) : un interrupteur, pas un pinceau, pour essayer n'importe quel pinceau en Créatif avec les limites de la Survie : taille d'un geste et décalage, rien d'autre (vitesse, matière et pierre à la main
  restent celles du Créatif). Écrit seulement allumé (clé « survie » du pinceau du moment). Test : tests/pinceau_defaut_test.gd.
- **Pinceaux temporaires** (brush.gd, `temps`, `temp`, `_follow` ; demandes de l'utilisateur, 30.12) : tout pinceau réglé sans être gardé, à la place de « Sans nom ». La liste se tient seule, à chaque changement ; elle n'est jamais écrite (à la place : Auto, tel qu'on l'a laissé, `_auto`), sauf le
  pinceau d'une liste pleine relue trop tard (#484). Noms : `_own_name`, `_free_name` ; durée : `minutes`, clé « temporaires » du pinceau du moment, écrite seulement si ce n'est pas « Jamais », et comptée par player.gd (`spend`, temps du jeu, pause non comprise). Un « Sans nom » laissé par la 0.1.3.10
  s'ouvre comme temporaire. Aller-retour avec le vrai code de la 0.1.3.10 : rien de perdu. Test : tests/pinceau_temporaires_test.gd.
- **Ligne du haut du pinceau** (brush_menu.gd, `_build_fixed`, `_refresh_fixed`, `FIXED` ; demande de l'utilisateur, 30.12) : les pinceaux et les dossiers défilent (`_strip`) ; le reste est construit une seule fois, à droite, et devient pâle quand il ne sert pas.
  Un temporaire se renomme (`rename_temp`, « named » : son nom ne suit plus les réglages). Un dossier se sélectionne (`held`, `_take`, `_let_go`) : l'encadré gris sert alors pour lui, jusqu'à ce qu'on prenne un pinceau ou change un réglage.
- **Gros tas de sable ou de gravier** (bug trouvé par l'utilisateur, 30.12 : le jeu se figeait) : la surface d'une zone se calcule sur plusieurs images (surface_job.gd) ; un point qui tombait entre deux étapes et rendait la place au sol d'origine n'était plus dans `terrain.changes`, et le
  calcul recommençait sans fin. Il garde maintenant densités et matières de son début. Une chute de 512 points ou plus se range par nombres et avance tant qu'il reste du temps (`settle_step`, budget_usec). Mesuré, 1950 sous-cellules de sable : 18 s pour tomber, 64 ms la plus longue image ;
  enregistrer pendant la chute la finit d'un coup, 3 à 4 s d'arrêt (avant : 5 à 8 s, sans la finir). Test : tests/chute_sable_test.gd.
- **Surbrillance** (world.gd, `_aim_blocked`, `aims_right`) : une forme sans place se voit en rouge (`wished_cells`), avec la raison, dite une fois par réglage ; celle du dernier onglet d'Alt + B.
- **2048 sous-cellules par geste en Créatif** (brush.gd, `CREATIVE_LIMIT`), **40 000 points sculptés par monde** (smooth_terrain.gd, `MAX_CHANGES`) : mesures dans docs/mesures/0.1.3.11_points-sculptes.txt. La chute et le calcul des surfaces
  se partagent le temps de l'image (world_terrain.gd) ; l'enregistrement automatique attend la fin d'une chute, 45 s de plus au maximum (world.gd, `FALL_SAVE_WAIT`). Suite : #508 (0.1.5).
- **Souris** (player/mouse.gd) : un seul endroit la prend, et jamais un programme lancé avec --script : un essai ne prend plus celle de l'utilisateur.
- **Matières posées** (smooth_terrain.gd, `KEPT`) : toutes celles qui se posent sont relues. Le fichier d'un monde les a toujours gardées ; seule la relecture les oubliait.
- **Tests** : chacun écrit dans `.godot/essais/tests/<test>/` (tools/essais.gd, `du_test`) ; tests/outils_ranges_test.gd refuse tout autre endroit.
- **Contreparties** : en plein écran, la pause s'ouvre au relâchement d'Échap. Une action mise sur F11 ne marche plus sur Windows. Une version du jeu jusqu'à la 0.1.3.5 efface les réglages « Personnalisé » gardés et ceux du clic droit.
  Dans une petite fenêtre, la colonne de Vidéo défile un peu. Un geste de 2048 dans la pierre arrête l'image 66 à 88 ms (RTX 4070). Un mur de sable de 2048 met environ 28 s à tomber ; enregistrer ou quitter pendant ce temps arrête le jeu
  environ 6 s (rien n'est perdu). Un monde de 40 000 points s'ouvre 1 à 1,5 s plus lentement qu'à 20 000. Retour en 0.1.3.10 : une hauteur de passage sous 5 y revient à 5, et un monde de plus de 20 000 points ne s'y sculpte plus.
- **Limites** : un escalier posé s'enlève 30 marches à la fois au plus, comme il se pose ; sur une pente, il faut parfois plusieurs clics ; entre deux murs de la même matière, des marches passent pour un passage creusé : « Inverser » ou un pavé les enlève. Posé debout tout au bout de la dernière marche, un escalier commence une marche plus loin (jamais sur le joueur) : reculer d'un pas ; le contour le montre. La terre ne tient droite que sur 1 m, donc un escalier en terre de 3 marches ou plus s'affaisse sur les côtés ; la pierre tient. Le terrain est lisse : un escalier posé ressemble plutôt à une rampe.
- **Tests réussis** : les 80 tests de ce qui a changé (plantage_test.gd attendait l'ancien numéro du jeu, écrit en dur : corrigé) ; puis, après les corrections « Droit devant » et « Enlever un escalier posé », les 23 du pinceau, du creusage, de la récupération et du terrain, sur le code final (tests/enlever_escaliers_test.gd est nouveau) ; après « Inverser » et « Escaliers à la visée » (30.12), les 26 du pinceau, du creusage et du terrain, et l'herbe ; après « Figer », les mêmes et le sien ; après « Par défaut », copier / coller et « Survie », les 21 du pinceau, du creusage et des réglages ; après les temporaires, les 23 du pinceau, des réglages et des menus ; après la ligne du haut et les dossiers, les 18 des mêmes. Sur une copie du monde de l'utilisateur, ses vrais escaliers : partis en deux clics, 0 sous-cellule du sol d'origine changée. Raccourcis avec les vrais programmes, dont OrbMeka Bureau 0.3 publié :
  264 vérifications, 0 échec (tools/essais_versions, partie 10 ; essais/bureau-0.3.md). Aller-retour des pinceaux et des réglages « Personnalisé » avec le vrai code de la 0.1.3.10 : rien de perdu.
- **Pas vérifié** : le plein écran sur un vrai écran (une fausse fenêtre dans les tests), avec deux écrans aussi ; le pinceau avec une vraie souris, et 2048 sur le Web ou avec un processeur lent (la Radeon 610M, dans le même PC : clic de 64 ms) ; la souris prise en entrant dans un monde, en vrai jeu ; le launcher qui télécharge la 0.1.3.11.
- **À tester** : poser un escalier au clic droit, puis viser une de ses marches et cliquer à gauche, d'en bas puis d'en haut ; creuser un escalier montant, monter, viser un peu de côté, creuser encore : droit devant ; F11 en partie, puis encore F11 ; Alt + B, clic droit, un escalier avec « Zone à la souris » puis « Placer à la souris » (la forme suit la visée) ; « Figer », puis tourner autour et cliquer ; « Par défaut », puis revenir à son pinceau ; copier un escalier du clic droit et le coller au clic gauche ; un escalier descendant posé sur du plat : en rouge, avec la raison ; B + molette en Créatif jusqu'à 12 × 12 × 12 ; tenir Échap une seconde en plein écran.

## Lancer et choisir un monde
1. Dans Godot : **F5** (scenes/start.tscn). En jeu exporté : OrbMeka.exe. L'écran de départ, ou bureau : **Instances** (Windows), **Launcher**, **Jouer** (l'accueil du jeu), **Rapport de plantage**, **Poubelle** (Windows).
2. L'accueil : **Jouer** (Mes mondes), **Paramètres** (généraux, vidéo, contrôles, personnage, attributs, aide et info), **Aide et info**,
   **Historique des versions**, **Aller au launcher**.
3. **Créer un monde** : son nom, une graine si l'on veut (sinon au hasard), Survie ou Créatif, la difficulté, puis **Créer**.
4. Un monde existant : double-clic, Entrée ou **Ouvrir**. On peut le renommer, le dupliquer, le supprimer (confirmation demandée ; dans une instance, il va à la Poubelle), et en faire
   des **copies de sécurité**. À droite de son nom : la version du jeu qui l'a ouvert (vert : celle-ci, bleu : plus ancienne, ▲ : plus récente).
   Dans une instance en 0.1.3.4 ou plus : de vrais dossiers, avec leur chemin en haut, à la place des trois onglets.
5. En jeu, la souris est prise ; **Échap** ouvre la pause et la libère (interrupteur « Le jeu continue pendant la pause » : non par défaut) ; **F1** ou « Retour aux mondes » quitte la partie.

Les menus marchent aussi au clavier : Tab, flèches, Entrée, Espace ; Échap revient en arrière.

**Sans rien créer** : « Tester le clavier et monde de test » (accueil → Aide et info) vérifie quelques touches, puis ouvre le **monde de test** : 64 × 64 m, en
Créatif, un exemple de chaque arbre, plante, rocher, matière du sol et animal, entouré d'un mur invisible ; tout neuf à chaque entrée, rien n'y est enregistré.

## Mondes sauvegardés
Un dossier par monde : user://mondes/<nom du monde>/ (détail des fichiers : CLAUDE.md, « Données joueur »). Seulement les
changements par rapport à la graine. Sauvegarde : pause, retour aux mondes, fermeture (navigateur compris) et toutes les 45 s.
Un nom : 48 caractères au plus, jamais deux fois le même (dans une instance, l'explorateur de Windows peut en faire deux, dans deux dossiers). Un fichier illisible est gardé, jamais remplacé par du vide.
Les mondes d'une ancienne génération vont dans « Versions sécurisées » : ils s'ouvrent toujours et ne changent jamais.
Copies de sécurité : dans le dossier du monde, copies/<date> <heure> - version <X.Y.Z>/ (scripts/world/world_copies.gd).
Dans une instance (0.1.3.4 ou plus) : de vrais dossiers dans mondes/, autant qu'on veut, et les copies à part, dans copie-des-mondes/<monde>/ (mondes-copies/ en 0.1.3.4 et 0.1.3.5).

## Mode du monde
- **Survie** ou **Créatif** : choisi à la création, on peut en changer dans la pause.
- **Options du monde** : « Par défaut », ou « Mode développeur » (les réglages de Paramètres → Attributs s'appliquent). Une fois
  utilisé, la mention reste dans Informations du monde (F3).

## Terrain
Monde de 96 × 96 zones de 8 m (768 m de côté), fait à partir de la graine : même graine, même monde. Terrain lisse, creusé et posé par
morceaux de 50 cm (1/8 de bloc). Sous-sol : 5 m de terre, 20 m de pierre, 20 m de pierre sombre, puis la Roche-mère incassable.
Génération actuelle : 35 (détail : scripts/terrain/world_generation.gd).

## Commandes en partie
Toutes se changent dans Paramètres → Contrôles ; l'aide complète est dans le jeu : **Carnet de route (C)**.
- **Bouger** : Z Q S D ; Espace : sauter ; Ctrl : courir (Maj sur le Web) ; Y : se baisser ; Espace deux fois : voler (Créatif).
- **Agir** : clic gauche : creuser, casser, couper, frapper ; clic droit : poser, manger, utiliser ; Alt + B : le pinceau (quoi faire, forme, taille) ;
  Alt + molette : Auto et les pinceaux favoris ; B + molette : taille du geste ; R : ramasser (maintenu : récolter) ; R + I : prendre une poignée de terre, de sable… ; J : jeter.
- **Ouvrir** : I : inventaire ; F : fabrication ; O + D : détecteur ; O + A : fiche de l'animal visé ; C : carnet ; Alt + C : panneau de commandes ;
  O + M : carte ; M + R : point de repère ; O + V : sac posé au sol.
- **Autres** : molette ou 1 à 0 : barre d'objets ; F1 : mondes ; F2 : changer de vue ; F3 : informations du monde ;
  H : retour au départ (Créatif ; en Survie : l'orbe de retour).

## Organisation
- scenes/start.tscn / scripts/launcher/ : écran de départ et launcher.
- scenes/main.tscn / scripts/menus/app.gd : accueil, navigation, liste, création, retour de partie.
- scripts/world/world_catalog.gd : liste des mondes (worlds.json) ; scripts/world/world_store.gd : dossier de chaque monde ; scripts/world/world_tree.gd : les mondes d'une instance, dans leurs dossiers.
- scenes/world.tscn / scripts/world/ : scène de jeu, en huit parties (détail : ORGANISATION.txt).
- scripts/terrain/terrain_generator.gd : profils et cellules déterministes, séparés de l'affichage.
- scripts/player/player.gd : caméra, déplacements, collisions et commandes.
- scripts/player/action_timing.gd : délais de casse/pose et tolérances de saut.
- tests/ : tests sans fenêtre, sans injection d'entrée système.

Les objets 3D sont construits au lancement : world.tscn semble vide dans l'éditeur.
Pour le parcours complet, F5 lance scenes/start.tscn.
