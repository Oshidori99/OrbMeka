# Premier dossier « Ouvrir » (panneau de commandes, #199)

Lecture seule du code le 24.12 : ni Godot ni tests lancés. Les numéros de ligne peuvent bouger de quelques lignes (d'autres agents codent).
Règle du dossier : permis partout, même en Survie. **Rien ici ne donne, ne pose, ne soigne ni ne déplace.** On montre et on écoute.

## 1. L'arbre

```
Ouvrir                               reglage_raccourcis
├─ Menus                             reglage_menus            [en cours : 7 cases]
│   Inventaire · Fabrication · Carnet de route · Grande carte · Menu des actions · Paramètres · Informations du monde
├─ Carnet de route                   reglage_textes
│  ├─ Fabrication                    tailler                  (≈ 23 cases de l'arbre)
│  ├─ Commandes                      creuser                  (≈ 12 cases)
│  ├─ Récupérer                      recuperer_materiaux      (≈ 12 cases)
│  └─ Animaux                        reglage_animaux          7 fiches : boussole_brioche (Nekoshi), boussole_ecureuil, boussole_pic,
│                                                             boussole_renard, boussole_sphere, boussole_rat_demon, boussole_piranha
├─ Fabrication                       assembler                11 actions (image du même nom) : tresser, tailler, fendre, assembler,
│                                                             ficeler, nouer, detresser, defaire, relier, ecorcer, feu
│  ├─ Tresser                        tresser                  Ficelle · Balle de fibres (balle_fibres)
│  ├─ Tailler                        tailler                  Éclat · Tête de hache · Tête de pioche · Épieu (epieu) · Gourdin (gourdin)
│  └─ Assembler                      assembler                Hache ou pioche · Torche (torche) · Archet à feu (archet) · Pelote (pelote)
├─ Ce que je vise ou tiens           main
│   Fiche de l'animal visé (reglage_animaux) · Sac au sol visé (sac_filet) · Détails de l'objet en main (main)
│   · Fiche de fabrication de l'outil tenu (ficeler) · Détecteur d'objets (reglage_vue)
├─ Paramètres                        reglage_generaux
│  ├─ Monde                          reglage_monde            Partie · Jour et nuit
│  ├─ Paramètres généraux            reglage_generaux         Textes · Survie · Mondes
│  ├─ Vidéo                          reglage_video            Qualité · Distances · Herbe et ombres · Images par seconde · Animaux
│  │                                                          · Lumière · Carte · Menus
│  ├─ Son                            reglage_son              Volumes · Appareil (PC) · Sous l'eau et en grotte
│  ├─ Contrôles                      reglage_controles        Souris · Toutes les touches · Mouvements · Blocs · Inventaire · Vitesses
│  │                                                          · Raccourcis · Modes
│  ├─ Personnage                     reglage_personnage       (une seule page)
│  └─ Attributs                      reglage_attributs        Saut · Blocs · Marche · Courir · Se baisser · Voler · Changer de vitesse · Vue
├─ Aide et info                      reglage_aide             Informations du jeu (infos_jeu) · Organisation des versions (reglage_menus)
│                                                             · Versions et projet (reglage_mondes) · Problème clavier (clavier)
│                                                             · Détecter les problèmes (clavier_verifie) · Licences (licences)
├─ Sons                              reglage_son              12 thèmes
│  ├─ Pas  reglage_marche  10        ├─ Terrain  creuser  11            ├─ Bois  fendre  11
│  ├─ Eau  boussole_piranha  9       ├─ Feu  feu  6                     ├─ Nature  reglage_herbe_ombres  8
│  ├─ Animaux  reglage_animaux  25   ├─ Objets  reglage_inventaire  11  ├─ Fabrication  assembler  6
│  └─ Combat  gourdin  4             ├─ Corps  manger  3                └─ Menus  reglage_menus  8
├─ Musiques                          reglage_jour_nuit (*)
│   Accueil (reglage_monde) · Jour (reglage_jour_nuit) · Nuit (reglage_lumiere) · Grotte (torche_allumee)
│   · Pinède (reglage_distances) · Feuillus (reglage_herbe_ombres)
└─ Voix                              reglage_personnage
   ├─ Personnes                      reglage_personnage       Garçon 9 ans · Fille 9 ans · Garçon 14 ans · Fille 14 ans · Homme · Femme
   └─ Animaux                        reglage_animaux          Chat · Nekoshi · Écureuil · Renard · Tortue · Lapin bleu
```

9 dossiers. (*) **Il n'existe aucune image de note de musique** dans assets/ui/menus : image provisoire, une « musique » est à faire dans Blender
(avec « nuit » et « grotte » si on les veut propres).

Dans « Sons › Animaux » (25 sons), pas un niveau de plus : des titres par animal dans la page. Nekoshi 8, Écureuil 2, Pic 2, Renard 2, Rat démon 2,
Piranha 2, Sphère 3, Communs 4.

**La colonne de gauche** ne montre que les premiers dossiers et les entrées du dossier ouvert (command_panel.gd `_show_column`) : les 3 niveaux marchent
déjà, sans changer le panneau.

## 2. Les 10 préférés

1. **Une page précise des Paramètres** (ex. Vidéo › Distances) : 2 clics au lieu de 4, et **toutes les fonctions existent**.
2. **Retour dans le panneau** en fermant Paramètres, Informations ou Aide. Aujourd'hui on retombe sur le menu Échap : c'est le vrai défaut du dossier.
3. **La fiche d'un animal du carnet** : belle page, cachée derrière un onglet ; la règle « ? » de la Survie existe déjà.
4. **Une fabrication précise** (ex. Tailler › Épieu) : l'écran s'ouvre prêt.
5. **Les 12 sons oubliés** : joués par le jeu, absents du panneau (saut, refus, creuser le sable…).
6. **Musiques** : écouter les 9 morceaux, un seul à la fois, avec Arrêter. Impossible aujourd'hui.
7. **Sons des animaux rangés par animal** : 25 boutons mélangés, sinon.
8. **Écouter chaque variante** (1 à 6 par son, au hasard aujourd'hui) : utile pour juger les sons à l'oreille.
9. **Ce que je vise ou tiens** : fiche, sac, détails : 3 raccourcis difficiles à retenir (O + A, O + V, D + T).
10. **Voix** : les 12 personnages, sans changer le sien.

## 3. Chaque entrée

Ce dossier contient surtout des **actions** : « valeur » n'a de sens que pour 3.7. Tout est permis partout.
« Aujourd'hui » : oui = la fonction existe et peut être appelée sans danger.

### 3.1 Menus (fait par l'autre agent : scripts/menus/commands/folder_open.gd, MENUS)

| Nom | Fonction | Aujourd'hui | À savoir |
|---|---|---|---|
| Inventaire | world_items.gd:127 `open_inventory` | oui | en Créatif, montre le catalogue comme avec la touche ; en Survie, non |
| Fabrication | world_items.gd:239 `open_crafting` | oui | ne fabrique et ne donne rien ; refuse si mort ou autre écran ouvert |
| Carnet de route | world_items.gd:161 `open_notebook` | oui | |
| Grande carte | world_base.gd:267 `open_map` | oui | son bouton « Tout voir » (big_map_ui.gd:153) est déjà permis à tous |
| Menu des actions | world.gd:1443 `open_action_menu` | oui | se referme seul après 2,5 s (action_menu.gd:20) : court, venant d'un clic |
| Paramètres | app.gd `open_from_commands` | oui | ferme vers le menu Échap, pas vers le panneau |
| Informations du monde | app.gd `open_world_info` | oui | position et graine : la même chose que F3, donc pas un avantage |

Ces écrans **font repartir le monde** (`resume_game`) : en Survie un hostile peut attaquer, exactement comme avec la touche. Ils cochent aussi les cases du
carnet (inventaire, fabrication, actions…), comme la touche.

### 3.2 Carnet de route

| Nom | Fait quoi | Code | Difficulté, risque |
|---|---|---|---|
| Un onglet | ouvre Fabrication, Commandes, Récupérer ou Animaux | carnet_ui.gd:152 `choose_tab`, à appeler **avant** `open_notebook` (sinon le son de page joue en double). TABS : carnet.gd:17 | simple |
| Une case | ouvre l'arbre, la case choisie, ses détails à droite | mettre `notebook_ui.chosen` après `choose_tab` (qui le remet à « depart ») ; `refresh` (l.391) le garde | moyen : **centrer la vue sur une case : pas trouvé** (`fit` l.398 seulement ; zoom mini 0,62 : dans le grand arbre la case peut être hors de l'écran). Petite fonction à créer avec `center_of` (l.209) |
| Fiche d'un animal | ouvre sa page | mettre `animals_page.chosen` avant d'ouvrir ; carnet_animaux.gd:113 `refresh` le garde si `known()` (l.110) | simple. **Survie : seulement les animaux déjà rencontrés**, sinon « ? » : le panneau doit suivre la même règle |

Ne jamais proposer ici « Réinitialiser » le carnet (carnet_ui.gd:433) : cela efface des progrès.

### 3.3 Fabrication

| Nom | Fait quoi | Code | Difficulté, risque |
|---|---|---|---|
| Une des 11 actions | l'écran s'ouvre dessus | `_prepare_crafting()` (world_items.gd:252), puis `crafting_ui.action` et `.head`, puis `open_crafting()`. Listes : crafting_rules.gd:80 SHOWN_ACTIONS | simple |
| Un choix (Épieu, Torche…) | l'écran s'ouvre sur ce choix | GROUP_CHOICES (l.84) donne déjà [id, action, tête], CHOICE_NAMES (l.87) les noms | simple |

Il manque toujours les matières : aucun avantage. Le détecteur ne retient le choix que sur un clic dans l'écran (`_remember`, crafting_ui.gd:502).

### 3.4 Ce que je vise ou tiens

L'état se lit **à l'ouverture de la page** (le joueur ne bouge pas sous le panneau). Rien de visé ou en main : case grise avec la raison.
Si « Le jeu continue pendant la pause » est allumé, l'animal a pu partir : le jeu affiche alors déjà son message.

| Nom | Code | Écran sans objet visé | Difficulté |
|---|---|---|---|
| Fiche de l'animal visé (25 m) | world_animals.gd:25 `toggle_animal_card`, visée : `aimed_animal_far` l.12 | message « Visez un animal… », sans danger. Attention : **déjà ouverte, il la ferme** | simple |
| Sac au sol visé | world_items.gd:1223 `open_aimed_bag(player.get_target())` | rend faux, rien ne s'ouvre et **aucun message** (il est dans player.gd) ; trop loin : message | simple |
| Détails de l'objet en main | world_items.gd:576 `show_held_details` | « Rien en main. », mais l'inventaire s'ouvre quand même : griser | simple |
| Fiche de fabrication de l'outil tenu | inventory_ui.gd:2058 `open_tool_card(value)` | à n'appeler qu'avec un outil fabriqué, inventaire ouvert | moyen |
| Détecteur d'objets | world_items.gd:276 `toggle_detector` | « Choisissez d'abord une fabrication (F). » | simple. C'est un interrupteur : montrer allumé ou éteint |

### 3.5 Paramètres et Aide et info

| Nom | Code | Difficulté, risque |
|---|---|---|
| Un dossier | settings_column.gd:200 `show_settings_section(section)` | simple. **Sauter « commands »**, ajouté aujourd'hui dans SETTINGS_SECTIONS (l.14) : il rouvrirait le panneau |
| Un sous-menu | settings_column.gd:213 `show_settings_page(nom)` ; noms lus dans `settings_pages` (l.22) | simple. « Appareil » n'existe que sur PC, « Sous l'eau et en grotte » que si les effets marchent : lire la liste, ne pas la recopier |
| Un sujet d'aide | settings_help.gd:211 `open_help_topic(sujet)` ; liste : app_base.gd:76 HELP_TOPICS | simple. **Sauter « keyboard_play »** (Tester le clavier et monde de test) : caché en partie, il ferait quitter le monde |
| Revenir où l'on était | settings_column.gd:264 `return_to_settings({section, page, topic})` existe **dans l'autre sens** : le même dictionnaire peut servir à ouvrir | moyen : app.gd |

Survie : aucun avantage. Attributs reste verrouillé hors du mode développeur par sa propre page (settings_attributes.gd). « Versions et projet » ouvre le
navigateur seulement au clic sur ses boutons.

### 3.6 Sons, musiques, voix

| Nom | Fait quoi | Code | Difficulté, risque |
|---|---|---|---|
| Sons par thème | joue un son, sans position | command_sounds.gd `play` | fait |
| 12 sons oubliés | saut ; creuser_sable, creuser_gravier, creuser_neige, poser_sable, gratter_terre ; refus, barre, ranger ; tailler ; griller ; coup_animal | dans MADE (game_sounds.gd:49), mais dans aucune liste (FOLDERS l.16, MADE_ANIMALS l.30) | simple. Ne pas les mettre dans FOLDERS (il dit aussi où est le fichier) : une petite liste dans command_sounds.gd |
| Objets coupé | Objets 11, Fabrication 6, et carnet + inventaire + boutons dans « Menus » 8 | THEMES, command_sounds.gd | simple. tests/commandes_test.gd:123 veut THEMES = FOLDERS : à remplacer par « chaque son du jeu est dans un seul thème » |
| Sons par animal | titres dans la page | ANIMAL_SOUNDS, world_animals.gd:186 | moyen (sons communs à plusieurs) |
| Musiques | écoute un morceau entier | GameMusic : `pieces(moment)` game_music.gd:105 donne les fichiers. **Choisir un fichier précis : pas trouvé** ; `ask()` (l.73) ne prend qu'un moment et la partie redemande le sien dès que le monde tourne (world_survival.gd:225). À créer : `listen(fichier)` et `stop_listening()` | moyen |
| Voix | dit une phrase ou crie | `app._voices().speak(id, âge)` character_voices.gd:92 ; noms : character_preview.gd:7 | simple. Ne change pas le personnage. Rien si le volume « Personnages » est à 0 ou s'il n'y a pas de voix française sur le PC : le dire dans la page. En sortant : `DisplayServer.tts_stop()` |

À ne pas montrer : 6 sons attendus mais sans fichier (brioche_mrrp, brioche_baille, brioche_miaou_doux, brioche_joue, ecureuil_caresse, ecureuil_rale) : le jeu
joue un remplaçant (SOUND_FALLBACKS, world_base.gd:783). Le moment « eau » n'a pas de morceau (il joue « jour ») ; musiques des lieux : #318.

**Un son attire-t-il les animaux ?** Non : le panneau joue sans position, et aucune écoute n'a été trouvée dans animals.gd.

**Mémoire** (mesurée sur les fichiers) :
- Effets : 276 fichiers, 2,6 Mo (12 Mo décodés), **déjà tous préparés** à l'ouverture du monde (`prepare`, game_sounds.gd:308). Aucun problème.
- Musiques : 9 fichiers, 13,5 Mo sur le disque. Lues en continu sur PC. Entièrement décodées, 22 à 59 Mo chacune, environ 415 Mo en tout :
  **une à la fois, et relâchée après**. `_streams` (game_music.gd:35) n'est jamais vidé : `listen` ne doit pas y ranger ses morceaux.
- Web : Godot y décode sans doute tout le morceau (jusqu'à 59 Mo) : **à vérifier**, pas mesuré.

### 3.7 Les vrais réglages du dossier

| Nom | Fait quoi | Actuel | Bornes | Code | Ailleurs ? | Difficulté |
|---|---|---|---|---|---|---|
| Extrait d'une boucle | durée d'écoute de Lac, Rivière, Feu de camp… | 5 s | 2 à 30 s | LOOP_SECONDS, command_sounds.gd | non | simple |
| En continu | la boucle joue jusqu'à Arrêter | non | oui / non | à créer | non | simple |
| Variante | laquelle jouer | au hasard | au hasard, 1 à 6 | `variants`, game_sounds.gd:248 ; choix à créer | non | simple |
| Musique : extrait ou entière | combien de temps on écoute | rien (à créer) | extrait 10 s / entière | à créer | extrait de 2,5 s dans Paramètres › Son | simple |

Volumes : déjà dans Paramètres › Son. Pas de copie ici, juste un bouton « Volumes » qui y mène.

### 3.8 À ne jamais mettre dans « Ouvrir »

| Écran | Pourquoi |
|---|---|
| Cadeau d'un céleste (`open_gift`, world_animals.gd:987) | donne jusqu'à 50 objets et remet son attente à zéro : **avantage** |
| Catalogue du Créatif | donne des objets |
| Écran de mort (world_survival.gd:536) | il suit la perte des objets |
| Mes mondes, F1, launcher, créer / supprimer / renommer un monde | quittent la partie, ou leur retour mène à la liste des mondes |
| Historique des versions (app.gd:1454) | refuse en partie, et son retour va à l'accueil : possible plus tard |
| Tester le clavier et monde de test | quitte le monde |
| Revenir au départ, point de repère (M + R) | ce sont des actions, pas des écrans |

### 3.9 Autres risques

- **Mort** : le panneau ne s'ouvre pas si l'écran de mort est là, et une mort sous le panneau est déjà suivie (`_watch_death`, app.gd). Les écrans du jeu
  refusent si `death_open`, sauf le menu des actions (pas de garde trouvée dans la fonction).
- **Chargement** : impossible, le panneau demande `page == "playing"` ou `"settings"` et un monde valide.
- **Fermer le panneau** doit arrêter son, musique et voix. Les sons s'arrêtent déjà (leur lecteur est effacé avec la page) ; musique et voix, non : à faire.
- **Sans monde** (Paramètres ouverts depuis l'accueil) : Commandes est caché. Si on l'y montrait un jour : `allowed()` lit le monde, et les sons fabriqués ne
  seraient pas préparés (5 à 80 ms au premier clic, estimé).

### 3.10 Idées pour plus tard

| Idée | Difficulté |
|---|---|
| Voir un animal en 3D, avec ses animations | difficile : rien de prêt trouvé pour les animaux du monde ; character_preview.gd montre les personnages |
| Voir un objet en grand | moyen à difficile |
| Mélanger des ambiances (feu + grillons + pluie…) | moyen ; joli, peu utile |
| Rechercher par nom dans tout le panneau | moyen ; utile dès que les autres dossiers sont pleins (command_panel.gd) |
| Favoris et derniers ouverts | moyen ; menus.json |

## 4. Où garder les valeurs

- **Presque rien à garder** : ce sont des actions. Rien dans le monde, donc aucun risque pour les parties enregistrées.
- **Les listes se lisent, ne se recopient pas** : `settings_pages`, SETTINGS_SECTIONS, HELP_TOPICS, Carnet.TABS et NODES, SHOWN_ACTIONS et GROUP_CHOICES, SPECIES,
  GameSounds.FOLDERS et MADE_ANIMALS, GameMusic.`pieces`, CHARACTERS. Un sous-menu ajouté aux Paramètres apparaît alors tout seul ici.
- Seules nouvelles listes : les 12 sons oubliés et leur thème (command_sounds.gd), les noms des moments de musique.
- « Extrait » et « En continu » : le temps du panneau. Si l'utilisateur veut les garder : user://parametres/menus.json.

## 5. Lots de travail (fichiers différents)

| Lot | Contenu | Fichiers | Effort |
|---|---|---|---|
| A | Pages précises de Paramètres et Aide, retour dans le panneau. **Seul lot à toucher app.gd et folder_open.gd** ; il y branche aussi les pages des autres | app.gd (`open_from_commands`), folder_open.gd, nouveau open_settings.gd | élevé |
| B | 12 sons oubliés, thèmes recoupés, sons par animal, variantes, en continu | command_sounds.gd, tests/commandes_test.gd (partie sons) | moyen |
| C | Musiques | nouveau command_music.gd, game_music.gd, tests/musique_test.gd | moyen |
| D | Voix | nouveau command_voices.gd | faible |
| E | Carnet et fabrication ouverts au bon endroit, Ce que je vise ou tiens | world_items.gd (`open_notebook_at`, `open_crafting_at`), carnet_ui.gd (centrer une case), nouveau command_aimed.gd | élevé |
| F | Images : musique, nuit, grotte | Blender, assets/ui/menus | faible |

B, C, D, E et F peuvent aller ensemble. A finit en dernier (il branche les pages), ou pose d'abord des pages vides.
tests/commandes_test.gd:294 attend 7 menus : à revoir par A, après B.
Ordre conseillé : **A + B** dans une version, puis **C + D + E**.

## 6. Questions pour l'utilisateur

1. **Fermer un menu ouvert depuis le panneau : où revenir ?** Conseil : Paramètres, Aide et Informations → le panneau ; les écrans du jeu (inventaire, carte…) → le jeu.
2. **En Survie, les animaux jamais rencontrés** : cacher aussi leurs sons ? Conseil : fiches « ? » comme dans le carnet, mais sons tous visibles (aujourd'hui ils le sont).
3. **Musiques** : morceau entier ou extrait ? Conseil : entier, un seul à la fois, arrêté en quittant le panneau, puis la musique du jeu revient en douceur.
4. **Aller jusqu'à chaque case du carnet** (≈ 47), ou s'arrêter aux onglets et aux animaux ? Conseil : s'arrêter là ; les cases seulement avec une recherche.
5. **Commandes dans les Paramètres de l'accueil, sans monde** : montrer « Ouvrir » (sons, musiques, voix) ? Conseil : non pour l'instant, seulement en partie.

## 7. Mieux dans un autre premier dossier

| Chose | Où |
|---|---|
| Changer de vue (F2, player.gd:1052 `cycle_view`) | Réglages du joueur |
| Revenir au départ, se déplacer, points de repère | Réglages du joueur (Créatif et développeur) |
| Recevoir un objet, faire apparaître un animal, cadeau | un dossier « Objets et animaux » (Créatif et développeur) |
| Heure, jour, durée | Attributs du monde › Temps (déjà là) ; calendriers : #430 |
| Volumes, effets sous l'eau et en grotte | restent dans Paramètres › Son |
