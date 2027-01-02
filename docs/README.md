# OrbMeka™ — prototype 0.1.4.1

Godot 4.7 / GDScript. Formes et couleurs simples ; assets externes seulement sous licence vérifiée (sons CC0, assets/sounds/CREDITS.txt).

D'abord la série en cours, version par version ; puis le guide (« Lancer et choisir un monde »). Séries d'avant : [0.1.3](anciennes-versions/0.1.3.md) · [0.1.2](anciennes-versions/0.1.2.md) · [0.1.1](anciennes-versions/0.1.1.md) · [0.0.9](anciennes-versions/0.0.9.md) · [0.0.8](anciennes-versions/0.0.8.md) · [0.0.7](anciennes-versions/0.0.7.md) · [0.0.6](anciennes-versions/0.0.6.md) · [0.0.5](anciennes-versions/0.0.5.md) · [0.0.4](anciennes-versions/0.0.4.md) · [0.0.3](anciennes-versions/0.0.3.md) · [0.0.2](anciennes-versions/0.0.2.md). En deux lignes par version : [HISTORIQUE.txt](HISTORIQUE.txt).

## 0.1.4.1 — Entrer plus vite, trier tes mondes, et des réglages pour chacun
Demandes de l'utilisateur (#373, #408, #460, #527, #528, #529, #530, #531, #532). La génération du terrain ne change pas. Aucun fichier du joueur ne change de place : pas de panneau d'attention, et les numéros d'organisation
restent les mêmes. Publiée le 02.01.2027 avec OrbMeka Bureau 0.4, sorti seul le 01.01.2027. Ranger dans un dossier les mondes trouvés : version suivante (#533). Point par point : HISTORIQUE.txt ; fichiers ajoutés : ORGANISATION.txt, partie 0.1.4.1.
- **Chargement** (world/arrival.gd, world/world.gd `step_opening`, menus/loading_progress.gd ; #373, #408) : l'arbre est en pause pendant la barre ; `NEAR_REVEAL_ZONES` passe de 4 à 2. Mesuré au calme, avant et après : RTX 4070, monde neuf 3,60 → 2,83 s,
  rouvert 1,77 → 0,71 s ; Radeon 610M 3,84 → 2,80 s et 1,88 → 0,82 s. Toute la vue est là 0,1 à 0,3 s plus tard qu'avant, comptée depuis le clic. Plus grand saut de la barre : 28 → 4,4 points (neuf), 70 → 9,8 (rouvert). Web : la barre attend
  toujours toute la vue ; la copie des sauvegardes n'y commence qu'après la graine, et la barre avance aussi pendant ce temps.
- **« Mes réglages »** (menus/people.gd, menus/people_page.gd, launcher/start_screen.gd `change_person` ; #460) : la première personne garde les fichiers d'aujourd'hui, à leur place ; les autres vont dans parametres/personnes/. Changer de personne refait le
  jeu en entier avec ses réglages, sans fermer le programme. Les réglages qui agissent sur les mondes de tous (ranger les anciens mondes, sauvegarde automatique, attributs) partent de ceux de la personne qui joue.
- **Trier, filtrer, « Tous les dossiers »** (menus/world_sort.gd, menus/world_sort_bar.gd ; #529) : seulement l'affichage ; « Tous les dossiers » dans une instance seulement. La liste se lit une fois ; changer le tri ne relit pas le disque.
- **Distances à part en Survie et en Créatif, et « Entités »** (menus/settings/settings_attributes.gd, animals/ ; #528) : gardées dans attributs.json, avec le monde.
- **Poches pleines : du vrai terrain** (world/world_terrain.gd, `_ground_behind` ; #527) : la place de « Jeter », sinon la place libre la plus proche derrière lui ; seulement là où la matière tient toute seule (sable à 34°). Un geste ne refait
  tout de suite que les zones dont la forme change ; l'ombre des coins des voisines suit environ 5 images après (poches pleines, PC chargé : 51 → 29 ms en plein air, 83 → 46 ms dans un passage).
- **Orbes et cadeau d'un monde mis à jour** (world/world_update.gd ; #530), **« Ouvrir le dossier »** (launcher/safe_files.gd ; #531).
- **F5 dans Godot** (menus/first_window.gd ; #532) : la protection contre l'arrêt brutal au premier lancement (0.1.3) ne servait qu'au jeu exporté. Entrer dans un monde, effets pas encore prêts : 6 arrêts sur 19 sans, 0 sur 18 avec.

Limites connues : seulement avec OrbMeka Bureau 0.3 (corrigé dans la 0.4), les réglages d'une personne supprimée sont gardés sans être montrés, « Réparer » et le rapport de plantage ne connaissent que la première personne, et une nouvelle instance ne reprend que ses réglages à elle ; une personne ne se crée pas
dans une instance rangée trop profond pour Windows ; dans un monde très creusé (essai extrême, 200 zones creusées autour du départ), on entre 1,5 s plus tôt, mais la brume reste environ 14 s : tout est là 15 s après le clic, contre 11 avant ; un monde enregistré ensuite avec une version d'avant oublie ses distances de Survie et d'« Entités » (elles reviennent au départ), et 5 m choisis en Créatif y redeviennent 20 m ; un monde en mode développeur en Survie repart
à 5 m ; la matière reposée derrière soi compte dans la limite du terrain sculpté (40 000 points par monde), et le charbon reposé redevient du sol ordinaire dans une version d'avant ; F5 : le tout premier instant du lancement n'est pas protégé (aucun monde n'est ouvert).

Tests réussis : tous ceux de GitHub ; sur le PC, ceux de ce qui a changé ; et le banc avec le vrai OrbMeka Bureau 0.3, la vraie 0.1.3.11, et la 0.1.4 et la 0.1.3.10 refaites depuis leurs tags (partie 13 : 111 vérifications, aucun réglage ni monde perdu, même en tuant le programme pendant un changement).
- **Essayé par l'utilisateur** (F5, 31.12 et 01.01) : chargement, qualités vidéo, « Qui joue ? », « Entités » et distances, poches pleines (terre et pierre), cadeaux de Nekoshi. Ses retours : #535 à #538, dans la 0.1.5.
- **Pas vérifié** : un vrai navigateur ; un vrai PC bon marché ; les orbes de retour d'un monde mis à jour, en jouant ; le jeu 0.1.4.1 ouvert par le vrai OrbMeka Bureau 0.4 (essayé avec la 0.3).
- **À tester manuellement** : trier et filtrer les mondes (#529) ; mettre à jour un ancien monde de Survie et compter les orbes de retour (#530).

## 0.1.4 — Sauvegarder quand tu veux, et mettre à jour un monde
Demandes de l'utilisateur (#196, #197, #260, #488, #129, #156, #515, #516, #507, #521, #456). Première version de la série 0.1.4. La génération du terrain et les animaux ne changent pas. Aucun fichier du joueur ne change de place :
pas de panneau d'attention, et les numéros d'organisation restent les mêmes. OrbMeka Bureau reste en 0.3 ; ce qui est prêt pour le prochain est noté dans #521. Point par point : HISTORIQUE.txt ; fichiers ajoutés : ORGANISATION.txt, partie 0.1.4.
- **Sauvegardes de la partie** (world/session_saves.gd, menus/pause_saves.gd ; #196) : l'ouverture et les 5 dernières, chaque fichier gardé une seule fois. « Quitter sans sauvegarder » propose celle d'avant le menu Échap (choix de l'utilisateur,
  30.12), ou celle qu'on vient d'y demander. Le retour vise l'adresse où la partie s'enregistre, jamais un autre dossier au même identifiant : tout est préparé à côté, ce qui part va à la Poubelle, le monde change en dernier. Fermer le jeu pendant ce
  temps : le retour finit d'abord. 200 Mo restent toujours libres sur le disque. Durée du retour : 0,7 à 4 s pour 70 zones, 37 s pour 2000.
- **Sauvegarde automatique** (#197) : `autosave` et `autosave_minutes`, dans les réglages généraux. « Non » garde les boutons, F1, la croix et « à bout de forces ». Web : chaque changement s'enregistre toujours.
- **Mettre à jour ce monde** (world/world_update.gd ; #260) : l'inventaire, le carnet et la fiche des animaux attendent dans inventaire-repris.json, donnés une seule fois à la première ouverture. Survie : mains, poches et sacs ; Créatif : la grille aussi.
  « vient_de » garde l'ancien monde (#522). Essayé avec les inventaires de 17 anciennes versions.
- **L'heure à part du joueur** (world/world_time_file.gd ; #456) : temps.json ; joueur.json la garde aussi pour les anciennes versions.
- **Qualités vidéo** (menus/video_qualities.gd, settings/settings_qualities.gd ; #488) : un fichier par qualité, dans de vrais dossiers, relus à chaque fois.
- **Inventaire plein** (items/ground_items.gd, world/world_terrain.gd ; #515) : un tas par matière compte pour un seul objet au sol. Écrit en poignées ordinaires pour la 0.1.3.11, 1000 au plus, le reste dans « tas_au_sol ».
- **Portée jusqu'à 20 m** (#129) : trois zones solides autour du joueur au-delà de 16 m, deux sinon. On ne vise plus jamais à travers un sol visible (avant, le mode développeur pouvait creuser 8 m plus bas).
- **Distance du terrain** (terrain/smooth_terrain.gd ; #156) : au loin, ce qui devrait tomber attend, 8192 endroits au plus, gardés dans objets.json (« sable_en_attente », 34 Ko au pire).
- **Pierre 20 % plus rapide** (#516) : `STONE_WEAR` garde l'usure d'avant.
- **La fenêtre à sa place** (scenes/first.tscn, menus/first_window.gd, menus/window_place.gd ; #507) : une première scène minuscule place la fenêtre avant de lire le jeu, puis ouvre start.tscn ; sans elle, on la verrait sauter.
- **Poubelle du jeu** (launcher/trash_bin.gd ; #521) : pinceaux, qualités vidéo et sauvegardes de partie vont dans contenu-du-jeu/, à part : OrbMeka Bureau 0.3 prendrait une sauvegarde de partie pour un monde.

Limites connues : un inventaire repris peut arriver en double (jamais se perdre) si son fichier ne peut pas s'effacer, puis que la 0.1.3.11 enregistre ce monde ; un très gros tas ne se ramasse qu'en partie dans la 0.1.3.11 ; branches, fruits et petits
cailloux ne se visent pas au-delà de 8 à 16 m ; la distance du terrain ne concerne pas l'eau ; OrbMeka Bureau 0.3 ne montre pas ce qu'on supprime en jouant.

Tests réussis : 128 sur le PC (tout ce qui a changé), tous ceux de GitHub, et le banc avec la vraie 0.1.3.11 et le vrai OrbMeka Bureau 0.3 (parties 10, 11 et 12 : aller-retour, aucun monde perdu ni abîmé).
- **Pas vérifié** : un vrai navigateur, un PC bon marché, un disque vraiment plein ; F5 dans l'éditeur avec la nouvelle première scène (seulement lancé en ligne de commande).
- **À tester manuellement** : Échap, « Quitter sans sauvegarder », puis rouvrir le monde ; « Mettre à jour ce monde » sur un ancien monde (poches, onglet Animaux du carnet) ; en Survie, poches pleines, si les tas derrière soi se voient assez.

## Lancer et choisir un monde
1. Dans Godot : **F5** (scenes/first.tscn, puis scenes/start.tscn). En jeu exporté : OrbMeka.exe. L'écran de départ, ou bureau : **Instances** (Windows), **Launcher**, **Jouer** (l'accueil du jeu), **Rapport de plantage**, **Poubelle** (Windows).
2. L'accueil : **Jouer** (Mes mondes), **Paramètres** (généraux, vidéo, contrôles, personnage, attributs, aide et info), **Aide et info**,
   **Historique des versions**, **Aller au launcher**.
3. **Créer un monde** : son nom, une graine si l'on veut (sinon au hasard), Survie ou Créatif, la difficulté, puis **Créer**.
4. Un monde existant : double-clic, Entrée ou **Ouvrir**. On peut le renommer, le dupliquer, le supprimer (confirmation demandée ; dans une instance, il va à la Poubelle), et en faire
   des **copies de sécurité**. À droite de son nom : la version du jeu qui l'a ouvert (vert : celle-ci, bleu : plus ancienne, ▲ : plus récente).
   Dans une instance en 0.1.3.4 ou plus : de vrais dossiers, avec leur chemin en haut, à la place des trois onglets.
   Un monde d'une génération plus ancienne : **Mettre à jour ce monde** (0.1.4) en crée un nouveau, avec son inventaire, son carnet et sa fiche des animaux ; l'ancien ne change pas.
5. En jeu, la souris est prise ; **Échap** ouvre la pause et la libère (interrupteur « Le jeu continue pendant la pause » : non par défaut) : Sauvegarder, Sauvegarder et quitter, Quitter sans sauvegarder ; **F1** quitte aussi la partie.

Les menus marchent aussi au clavier : Tab, flèches, Entrée, Espace ; Échap revient en arrière.

**Sans rien créer** : « Tester le clavier et monde de test » (accueil → Aide et info) vérifie quelques touches, puis ouvre le **monde de test** : 64 × 64 m, en
Créatif, un exemple de chaque arbre, plante, rocher, matière du sol et animal, entouré d'un mur invisible ; tout neuf à chaque entrée, rien n'y est enregistré.

## Mondes sauvegardés
Un dossier par monde : user://mondes/<nom du monde>/ (détail des fichiers : CLAUDE.md, « Données joueur »). Seulement les
changements par rapport à la graine. Sauvegarde automatique : pause, fermeture (navigateur compris) et toutes les minutes ; Paramètres → Paramètres généraux
change ce temps (1 à 60 min), l'enlève du menu Échap ou l'éteint. « Quitter sans sauvegarder » revient à une sauvegarde de la partie : celle de l'ouverture ou une des 5 dernières (scripts/world/session_saves.gd).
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
- scenes/first.tscn (la fenêtre à sa place, sur PC), puis scenes/start.tscn / scripts/launcher/ : écran de départ et launcher.
- scenes/main.tscn / scripts/menus/app.gd : accueil, navigation, liste, création, retour de partie.
- scripts/world/world_catalog.gd : liste des mondes (worlds.json) ; scripts/world/world_store.gd : dossier de chaque monde ; scripts/world/world_tree.gd : les mondes d'une instance, dans leurs dossiers.
- scenes/world.tscn / scripts/world/ : scène de jeu, en huit parties (détail : ORGANISATION.txt).
- scripts/terrain/terrain_generator.gd : profils et cellules déterministes, séparés de l'affichage.
- scripts/player/player.gd : caméra, déplacements, collisions et commandes.
- scripts/player/action_timing.gd : délais de casse/pose et tolérances de saut.
- tests/ : tests sans fenêtre, sans injection d'entrée système.

Les objets 3D sont construits au lancement : world.tscn semble vide dans l'éditeur.
Pour le parcours complet, F5 lance scenes/first.tscn, qui ouvre aussitôt scenes/start.tscn.
