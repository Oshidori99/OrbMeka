# OrbMeka™ — prototype 0.1.2.6

Godot 4.7 / GDScript. Formes et couleurs simples ; assets externes seulement sous licence vérifiée (sons CC0, assets/sounds/CREDITS.txt).

D'abord la série en cours, version par version ; puis le guide (« Lancer et choisir un monde »). Séries d'avant : [0.1.1](anciennes-versions/0.1.1.md) · [0.0.9](anciennes-versions/0.0.9.md) · [0.0.8](anciennes-versions/0.0.8.md) · [0.0.7](anciennes-versions/0.0.7.md) · [0.0.6](anciennes-versions/0.0.6.md) · [0.0.5](anciennes-versions/0.0.5.md) · [0.0.4](anciennes-versions/0.0.4.md) · [0.0.3](anciennes-versions/0.0.3.md) · [0.0.2](anciennes-versions/0.0.2.md). En deux lignes par version : [HISTORIQUE.txt](HISTORIQUE.txt).

## 0.1.2.6 — Le pinceau, et les Contrôles en images
Demandes de l'utilisateur. Le terrain et les animaux des mondes ne changent pas. Détail point par point : HISTORIQUE.txt.
- **Pinceau** (#370) : règles seules dans scripts/player/brush.gd (Auto, cases, formes, limites, place, sens, Restant, dossiers), gardées dans `user://parametres/pinceaux.json` ;
  panneau : scripts/items/brush_menu.gd ; formes : scripts/terrain/gesture_shapes.gd, les mêmes pour le geste, sa durée, le contour et le dessin du panneau.
- **À la souris** : la zone (`start_corners`) et le sens (`start_direction`, `Brush.set_direction`).
- **Contrôles** (#275) : une image par action, liste `IMAGES` de scripts/menus/settings/control_images.gd ; une nouvelle action a besoin de sa ligne.
- **Terrain** : au-delà de 16 sous-cellules, les zones se calculent sur plusieurs images (world_terrain.gd, `_spread_step`) ; terre nue au fond des trous (surface_job.gd, `_bare_earth`).
  Contour : une petite image de 32 × 32 × 32 lue par les shaders (`aim_map`). RTX 4070 : 128 sous-cellules, 9 à 11 ms au lieu de 28 à 57 ; encore quelques images isolées jusqu'à 47 ms.
- **Eau** : une colonne sèche au bord d'un trou n'est plus recalculée (water.gd, `_substep`) : 318 cases au lieu de 795 après 30 gros gestes, même écoulement.
- **Nouveaux tests** : pinceau_regles, pinceau_formes, pinceau_gestes, pinceau_menu, pinceau_passage, touches_images. L'ancien action_menu est enlevé avec son menu.
- **Tests réussis** : 65 en local (tout ce qui a changé), captures regardées ; tous les tests sur GitHub.
- **Limites** : petits angles, pentes, et poser avec les formes : #439, en 0.1.6. Pas mesuré sur la Radeon 610M ni sur le Web ; décalage sous un lac pas essayé.
- **À tester** : Alt + B dans une vraie partie ; la zone et le sens à la souris ; Alt + molette et B + molette.

## 0.1.2.5 — Un temps pour chaque outil, et l'usure
Demandes de l'utilisateur. Le terrain et les animaux des mondes ne changent pas. Détail point par point : HISTORIQUE.txt.
- **Temps par outil** (#435) : une ligne avec outil (`Rules.tool_seconds`) suit le temps de la main tant qu'elle n'est pas réglée (`Rules.tool_time`). Les pages naissent des tableaux
  du jeu (`Inventory.TOOL_SPEEDS`, `BLADE_KINDS`, `HARVEST_RULES`, `TIME_RULES`…) : un nouvel outil a sa page tout seul.
- **Récolter, manger, feu, usure** (#274) : `Fibers.harvest_seconds`, `Health.eat_seconds`, `Fire.FIRE_RULES` et `BURN_RULES`, `Inventory.wear_factor` et `worn_uses`. L'usure se compte
  toujours sur le temps d'origine.
- **Panneau** : `leave_button` (et Échap) quitte, `up_button` recule d'un dossier.
- **Carnet** (#433) : branche « Créatif et développeur » (`CREATIVE_HEAD`, carnet.gd).
- **Jour figé** (#432) : `jour_fige` tient compte d'un changement fait en pause (world.gd).
- **Nouveaux tests** : regles_creuser, regles_fabriquer, regles_manger_feu, regles_recolte_usure.
- **Tests réussis** : 46 en local (tout ce qui a changé), captures regardées ; tous les tests sur GitHub.
- **Limites** : les détails d'un outil comptent toujours ses usages d'origine, même avec une usure réglée ; régler le nombre de choses récoltées : #436.
- **À tester** : Alt + C → « ← », « ‹ » et Échap ; manger une pomme.

## 0.1.2.4 — Temps, dangers et accueil à ta façon
Demandes de l'utilisateur. Le terrain et les animaux des mondes ne changent pas. Détail point par point : HISTORIQUE.txt.
- **Base des réglages** (#199, #274) : une ligne = un réglage, dans deux listes (scripts/world/rules_world.gd et rules_player.gd) ; moteur : rules.gd ;
  une seule page les dessine (scripts/menus/commands/command_rules.gd). « Tout voir » : le chevron d'un dossier (`has_all`, command_panel.gd). Ajouter un réglage : une ligne, et sa lecture par `Rules`.
- **Gardés par monde** : « regles » dans monde.json, seulement ce qui a changé ; actifs en mode développeur ou dès que le monde est passé une fois en Créatif (`rules_open`, `creative_used`, avec avertissement et mention définitive), sinon endormis ; copie : command_copy.gd.
- **Temps** : creuser, bois, fabriquer, un facteur par groupe et un pour tout. L'usure et les piqûres suivent le temps d'origine.
- **Attributs du monde** : durée d'une journée, heure figée (`time_held`, « heure_figee » dans joueur.json), dangers et invincible (`hurt`, world_survival.gd).
- **Dupliquer un monde** (#431) : tout est copié, sauf `monde.json` et `statistiques.json`, que la copie garde à elle.
- **Panneau** : colonne de gauche sur deux niveaux, chevron « Tout voir », deux crans de chaque côté ; dégâts par coup de chaque animal (`animal_points`).
- **Accueil** (#425) : frise enlevée ; le décor est le monde de test, lu dans test_terrain.gd (menu_showcase.gd). Construit en 1,7 à 2,2 s au lieu de 5,2 ;
  268 000 triangles au lieu de 543 000 ; Radeon 610M : 20 à 21 ms par image au lieu de 23 à 27.
- **Nouveaux tests** : regles, regles_joueur, regles_monde. Derniers tests de ce qui a changé : 34, puis 22 (passage en Créatif), tous réussis ; captures regardées.
- **Limites** : à la hache, un coup dure au moins 0,28 s, même réglé plus court ; #274 : restent récolter, manger, le feu et l'usure.
- **À tester** : l'accueil (le fond te plaît-il ?) ; Alt + C → Réglages du joueur, le chevron « › » ; Attributs du monde → Règles du monde → Dangers → Animaux ;
  un monde de Survie : Paramètres → Monde → Créatif, l'avertissement.

## 0.1.2.3 — Panneau de commandes et boutons bien visibles
Demandes de l'utilisateur. Les mondes ne changent pas. Détail : HISTORIQUE.txt.
- **Panneau de commandes** (#199, première partie) : scripts/menus/commands/ : command_panel.gd (dossiers, chemin, retour), un fichier par premier
  dossier (folder_world, folder_player, folder_open), command_time.gd (heure et jour). « Réglages du joueur » reste caché tant qu'il est vide.
- **Temps d'origine** : un seul nombre gardé, `time_shift` (world_base.gd ; `temps_decale` dans joueur.json). Ce qui se voit suit le temps affiché,
  ce qui se compte en jours (retours, nids, souvenirs) suit le temps d'origine.
- **Carnet sur C** : une seule conversion des anciens réglages (user_settings.gd).
- **Boutons** (#375) : une seule règle, `_choice` dans scripts/menus/ui_theme.gd ; en partie : `game_theme()` et `game_box()`. Captures : tools/capture_boutons.gd.
- **Trait du carnet** (#422), **dossier Son** (#429 : settings/settings_sound.gd).
- **Aide et info** (#428) : docs/ORGANISATION-DES-VERSIONS.md, dans les exports aussi ; liens : `PROJECT_LINKS` (app_base.gd).
- **Nouveaux tests** : commandes, temps_regle, aide_liens. **Tests réussis** : 77 en local (tout ce qui a changé) ; captures regardées en rendu PC et Web.
- **Suite** : l'arbre complet du panneau est dans docs/idees/panneau-de-commandes/ (à choisir avec l'utilisateur) ; copie d'un monde incomplète : #431.
- **À tester** : Alt + C → Attributs du monde → Temps ; Paramètres → Commandes, puis la flèche ; Aide et info → Versions et projet (les liens, aussi
  sur la page Web).

## 0.1.2.2 — Son complet, FPS à tester et vieux défauts
Les mondes ne changent pas. Détail point par point : HISTORIQUE.txt.
- **Son** (#290) : volume général et six types, haut-parleur pour couper ou remettre, exemple en lâchant une barre, choix de l'appareil (PC), deux interrupteurs (sous l'eau,
  grottes ; PC seulement). Quatre bus de son dans scripts/sounds/game_sounds.gd (« Animaux » est nouveau).
- **Boutons** (#293) : trois sons CC0 tirés de clips déjà dans le jeu (assets/sounds/effets/menus/ ; recette : tools/sons/decouper_sons.py, lot « menus »).
- **« Tester » les images par seconde** (#426) : scripts/menus/fps_trial.gd.
- **Réglages gardés, cadeau et page quittée sur le Web** (#420, #427) : `_autosave` n'enregistre que ce que le joueur vient de changer.
- **Vieux défauts** (#427) : point de départ, balle de fibres, caillou sur un rocher, morceau d'arbre, rappel du carnet, animal contre le mur.
- **Nouveaux tests** : sound_menu, fps_trial, reglages_gardes, vieux_defauts.
- **À tester** : Paramètres → Son (haut-parleurs, exemples, à l'oreille) ; survol, clic et Retour dans les menus ; Vidéo → Images par
  seconde → « Tester » ; en Créatif, construire sur le départ puis H ; sur le Web, le cadeau de Nekoshi (la pause ne s'ouvre pas).

## 0.1.2.1 — Paramètres refaits, avec des sous-menus
Début de la série 0.1.2 — Paramètres 4 : Menus et réglages. Demandes de l'utilisateur. Les mondes ne changent pas. Sur `dev` seulement, sans
Release (elle n'est pas dans le launcher).
- **Sous-menus** (#424) : dans Paramètres, un clic sur un dossier remplace la colonne de gauche par « ← Retour », le nom du dossier, puis ses
  sous-menus en images ; le premier s'ouvre tout seul. Échap fait comme Retour.
- **Toujours visibles** : le titre, « ← Retour », le nom du dossier et « Fermer les Paramètres » ; les sous-menus et les réglages défilent.
- **Vidéo** : « Jeu » coupé en Qualité, Distances, Herbe et ombres, Images par seconde ; Menus regroupe Panneaux, Zones, Texte et Apparence.
- **Contrôles** : Souris, Toutes les touches (recherche et conflits), un sous-menu par partie, Modes.
- **Enlevé** : « Tout réduire » et « Tout développer ».
- **Code** : un fichier par dossier dans scripts/menus/settings/ ; images : sources_blender/menus/generer_images_reglages.py ; captures :
  tools/capture_parametres.gd.
- **Tests réussis** : 96 en local (menus, commandes, touches, personnage, attributs, mondes, pause, aide, accueil, sauvegarde…) ; captures regardées en rendu PC
  et Web, petite fenêtre et grand texte.
- **À tester** (dans Godot, F5) : Paramètres → Vidéo, puis chaque sous-menu, « ← Retour » et Échap ; Contrôles → Toutes les touches, tout en
  bas : « ← Retour » reste en haut ; changer une touche dans Mouvements ; la même chose dans un monde, avec Échap → Paramètres → Monde ;
  Vidéo → Menus : un grand texte, puis « Appliquer la taille des menus ».

## Lancer et choisir un monde
1. Dans Godot : **F5** (scenes/main.tscn). En jeu exporté : OrbMeka.exe, ou le launcher.
2. L'accueil : **Jouer** (Mes mondes), **Paramètres** (généraux, vidéo, contrôles, personnage, attributs, aide et info), **Aide et info**,
   **Historique des versions**, **Launcher** (Windows).
3. **Créer un monde** : son nom, une graine si l'on veut (sinon au hasard), Survie ou Créatif, la difficulté, puis **Créer**.
4. Un monde existant : double-clic, Entrée ou **Ouvrir**. On peut le renommer, le copier, le supprimer (confirmation demandée).
5. En jeu, la souris est prise ; **Échap** ouvre la pause et la libère (interrupteur « Le jeu continue pendant la pause » : non par défaut) ; **F1** ou « Retour aux mondes » quitte la partie.

Les menus marchent aussi au clavier : Tab, flèches, Entrée, Espace ; Échap revient en arrière.

**Sans rien créer** : « Tester le clavier et monde de test » (accueil → Aide et info) vérifie quelques touches, puis ouvre le **monde de test** : 64 × 64 m, en
Créatif, un exemple de chaque arbre, plante, rocher, matière du sol et animal, entouré d'un mur invisible ; tout neuf à chaque entrée, rien n'y est enregistré.

## Mondes sauvegardés
Un dossier par monde : user://mondes/<nom du monde>/ (détail des fichiers : CLAUDE.md, « Données joueur »). Seulement les
changements par rapport à la graine. Sauvegarde : pause, retour aux mondes, fermeture (navigateur compris) et toutes les 45 s.
Un nom : 48 caractères au plus, jamais deux fois le même. Un fichier illisible est gardé, jamais remplacé par du vide.
Les mondes d'une ancienne génération vont dans « Versions sécurisées » : ils s'ouvrent toujours et ne changent jamais.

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
- scenes/main.tscn / scripts/menus/app.gd : accueil, navigation, liste, création, retour de partie.
- scripts/world/world_catalog.gd : liste des mondes (worlds.json) ; scripts/world/world_store.gd : dossier de chaque monde.
- scenes/world.tscn / scripts/world/ : scène de jeu, en huit parties (détail : ORGANISATION.txt).
- scripts/terrain/terrain_generator.gd : profils et cellules déterministes, séparés de l'affichage.
- scripts/player/player.gd : caméra, déplacements, collisions et commandes.
- scripts/player/action_timing.gd : délais de casse/pose et tolérances de saut.
- tests/ : tests sans fenêtre, sans injection d'entrée système.

Les objets 3D sont construits au lancement : world.tscn semble vide dans l'éditeur.
Pour le parcours complet, F5 lance scenes/main.tscn.
