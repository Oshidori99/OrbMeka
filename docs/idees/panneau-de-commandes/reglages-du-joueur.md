# Dossier « Réglages du joueur » (panneau de commandes, Alt + C), pour la 0.1.2.4

Inventaire en lecture seule, fait pendant que d'autres agents codaient la 0.1.2.3 : **les numéros de ligne peuvent avoir bougé**, le nom entre parenthèses ou la constante voisine permet de retrouver l'endroit. Rien n'a été lancé (ni Godot, ni test).

## 1. L'arbre

Trois niveaux : Réglages du joueur › dossier › page. L'image est entre parenthèses (assets/ui/menus). Celles marquées * suivent la couleur de peau : le code écrit le nom court (« creuser »), le fichier est creuser_light, creuser_brown ou creuser_dark. « + » : page ou réglage à créer.

```
Réglages du joueur (reglage_personnage)
├─ Mes changements (reglage_generaux)
│    + Liste de ce que j'ai changé
│    + Tout remettre d'origine
│    + Tous mes temps
│    + Copier vers un autre monde
├─ Pouvoirs (reglage_modes)
│    + Invincible
│    + Me soigner
│    + Voler en Survie
│    + Rien ne s'use
│    + Matières illimitées
│    + Fabriquer sans matières
│    + Porter sans limite
│    + Traverser le sol en volant
│    + Voir dans le noir
├─ Se déplacer (reglage_mouvements)
│    ├─ Marcher et courir (reglage_marche) : 8 réglages
│    ├─ Sauter (reglage_saut) : 5 réglages
│    ├─ Se baisser (reglage_baisser) : 7 réglages
│    ├─ Voler (reglage_voler) : 9 réglages
│    ├─ Nager (reglage_vitesses) : 9 réglages
│    ├─ Pentes et obstacles (reglage_distances) : 6 réglages
│    ├─ Vue (reglage_vue) : 2 réglages
│    + Tous mes déplacements
│    + Taille du joueur
├─ Vie et dégâts (reglage_survie)
│    ├─ Vie et récupération (reglage_survie) : 4 réglages
│    ├─ Chutes et chocs (reglage_saut) : 8 réglages
│    ├─ Ce qui pique et brûle (feu) : 11 réglages
│    ├─ Temps pour manger (manger) : 8 réglages
│    ├─ Vie rendue en mangeant (viande_rat_demon_cuite) : 10 réglages
│    ├─ Mort et retour (boussole_sphere) : 2 réglages
│    + Tous les dégâts reçus
│    + Point de retour
│    + Souffle sous l'eau
│    + Faim
├─ Creuser et poser (creuser*)
│    ├─ Terre, sable, neige (creuser*) : 7 réglages
│    ├─ Pierres et cailloux (tailler*) : 7 réglages
│    ├─ Geste et ramassage (recuperer_materiaux*) : 2 réglages
│    ├─ Poser et façonner (poser) : 5 réglages
│    ├─ En Créatif (reglage_blocs) : 4 réglages
│    + Temps de creusage
│    + Geste géant
│    + Poignées par morceau creusé
├─ Bois (fendre)
│    ├─ Abattre et couper (casser_objets*) : 5 réglages
│    ├─ Bois au sol et rejets (recuperer_materiaux*) : 5 réglages
│    ├─ Écorce de pin (ecorcer) : 2 réglages
│    + Temps pour le bois
├─ Récolter (arracher*)
│    ├─ Herbe et fibres (arracher*) : 7 réglages
│    ├─ Plantes et fruits (reglage_herbe_ombres) : 3 réglages
│    ├─ Ramasser et jeter (main*) : 2 réglages
│    + Temps de récolte
│    + Quantité récoltée
│    + Tout ramasser autour
├─ Fabriquer (assembler)
│    ├─ Tresser et nouer (tresser) : 4 réglages
│    ├─ Tailler la pierre (tailler*) : 4 réglages
│    ├─ Travailler le bois (ecorcer) : 6 réglages
│    ├─ Ficeler (ficeler) : 4 réglages
│    ├─ Quantités des recettes (reglage_inventaire) : 5 réglages
│    + Temps de fabrication
├─ Outils et usure (relier)
│    ├─ Force des outils (casser_objets*) : 3 réglages
│    ├─ Solidité des outils (relier) : 3 réglages
│    ├─ Éclats et aides (archet) : 10 réglages
│    ├─ Sacs (sac_filet) : 2 réglages
│    + Toute l'usure
├─ Feu et lumière (feu)
│    ├─ Allumer et cuire (archet) : 4 réglages
│    ├─ Durée des flammes (torche_allumee) : 4 réglages
│    ├─ Ce qui brûle (feu_camp_eteint) : 9 réglages
│    ├─ Lumière (reglage_lumiere) : 6 réglages
│    + Durée de toutes les flammes
├─ Porter (sac_filet)
│    ├─ Mains (main*) : 7 réglages
│    ├─ Poches (poche) : 3 réglages
│    ├─ Sac (sac_filet) : 2 réglages
│    + Tout ce que je porte
├─ Combattre et lancer (frapper*)
│    ├─ Coups (gourdin) : 5 réglages
│    ├─ Épieu lancé (epieu) : 4 réglages
│    ├─ Balle de Nekoshi (balle_fibres) : 3 réglages
│    + Force de mes coups
```

Pas d’image vraiment faite pour nager ni pour les pentes : reglage_vitesses et reglage_distances en attendant (à refaire dans Blender si l’utilisateur le veut).

Dans chaque dossier : le facteur du dossier tout en haut (× 0,5, × 1, × 2…), puis les pages. Sur chaque ligne : l'image, le nom, − valeur +, et toujours la valeur d'origine à côté (même sans changement), avec son bouton pour y revenir, comme la page « Temps » (command_time.gd).

| Dossier | Pages | Réglages dans le code | simples | moyens | difficiles | dont déjà réglables | À créer (simples / moyens / difficiles) |
|---|---|---|---|---|---|---|---|
| Mes changements | 0 | 0 | 0 | 0 | 0 | 0 | 4 (3 / 1 / 0) |
| Pouvoirs | 0 | 0 | 0 | 0 | 0 | 0 | 9 (2 / 5 / 2) |
| Se déplacer | 7 | 46 | 41 | 5 | 0 | 24 | 2 (0 / 1 / 1) |
| Vie et dégâts | 6 | 43 | 28 | 15 | 0 | 1 | 4 (1 / 1 / 2) |
| Creuser et poser | 5 | 25 | 23 | 2 | 0 | 4 | 3 (1 / 1 / 1) |
| Bois | 3 | 12 | 8 | 4 | 0 | 0 | 1 (0 / 1 / 0) |
| Récolter | 3 | 12 | 7 | 4 | 1 | 0 | 3 (0 / 3 / 0) |
| Fabriquer | 5 | 23 | 15 | 7 | 1 | 0 | 1 (0 / 1 / 0) |
| Outils et usure | 4 | 18 | 10 | 8 | 0 | 0 | 1 (0 / 1 / 0) |
| Feu et lumière | 4 | 23 | 15 | 8 | 0 | 0 | 1 (1 / 0 / 0) |
| Porter | 3 | 12 | 5 | 5 | 2 | 0 | 1 (0 / 0 / 1) |
| Combattre et lancer | 3 | 12 | 7 | 4 | 1 | 0 | 1 (1 / 0 / 0) |
| **Total** | 43 | **226** | **159** | **62** | **5** | **29** | **31** (9 / 15 / 7) |

Une ligne = un réglage. Une table du code qui se règle d'un seul facteur (nombre d'objets par main, coups par taille de caillou) compte pour un.

## 2. Les 10 plus utiles, dans l'ordre

1. **Temps de creusage par matière, avec un facteur pour tout** (Creuser et poser). C'est la demande de départ ; tout passe par une seule fonction, dig_seconds : 12 réglages simples d'un coup.
2. **Temps pour le bois** (Bois, à créer pour le facteur). L'autre longue attente en Survie.
3. **Temps de fabrication** (Fabriquer, à créer pour le facteur). Un seul réglage remplace une quinzaine de lignes ; le détail reste dessous.
4. **Invincible** (Pouvoirs, à créer). Le plus pratique pour construire ou essayer en Survie ; tous les dégâts passent par la même fonction, hurt, sauf la noisette croquée avec sa coque.
5. **Voler en Survie** (Pouvoirs, à créer). Une seule ligne l'interdit aujourd'hui.
6. **Liste de ce que j'ai changé + tout remettre d'origine** (Mes changements, à créer). Avec autant de réglages, c'est ce qui évite de se perdre.
7. **Toute l'usure, jusqu'à 0** (Outils et usure, à créer). Un curseur au lieu d’une douzaine.
8. **Durée de toutes les flammes** (Feu et lumière, à créer). Une seule ligne de code, et ça marche aussi sur une torche déjà allumée.
9. **Chutes : hauteur sans mal et dégâts par mètre** (Vie et dégâts). Deux valeurs simples, effet immédiat.
10. **Geste géant** (Creuser et poser, à créer). Le plus utile en Créatif, mais le plus risqué pour les performances : à faire à part, avec des mesures.

## 3. Les réglages, dossier par dossier

Permission : **tout le dossier est en « Créatif ou mode développeur »** (règle BUILDER de folder_player.gd). « Mes changements » pourrait être lisible partout, sans rien pouvoir changer. « Risque » : « aucun trouvé » veut dire qu'aucun test ni texte n'a été trouvé qui dépende de la valeur, pas que c'est garanti. Les tests cités vérifient la valeur d'origine : ils restent bons si l'origine ne change pas.

Difficulté : simple = une valeur lue à un seul endroit ; moyen = plusieurs endroits, un texte ou une partie enregistrée à suivre ; difficile = animation, collisions, ou nouveau morceau de jeu.

### Mes changements

**À créer** (n'existe pas aujourd'hui)

| Réglage | Ce qu'il fait | Bornes | Où le brancher | Difficulté | Risque |
|---|---|---|---|---|---|
| Liste de ce que j'ai changé | Seulement les réglages qui ne sont plus d'origine : valeur d'origine, valeur actuelle, bouton « d'origine » | — | page de folder_player.gd, lit la liste des valeurs changées | simple | aucun |
| Tout remettre d'origine | Un bouton pour tout le dossier, avec confirmation | — | même page | simple | aucun |
| Tous mes temps | Un seul facteur sur creuser, couper, récolter, fabriquer, manger et le feu | × 0,25 à × 4 | player_rules.gd (à créer) | simple | se multiplie avec le facteur de chaque dossier : afficher le résultat en secondes |
| Copier vers un autre monde | Reprend mes réglages dans un monde choisi | — | world_catalog.gd | moyen | écrit dans un autre monde : confirmation |

### Pouvoirs

**À créer** (n'existe pas aujourd'hui)

| Réglage | Ce qu'il fait | Bornes | Où le brancher | Difficulté | Risque |
|---|---|---|---|---|---|
| Invincible | Plus aucun dégât en Survie | oui / non | world_survival.gd:419 (hurt) et 947 (noisette avec sa coque) | moyen | deux endroits ; l'éclair de Nekoshi passe aussi par hurt : dire s'il compte |
| Me soigner | Bouton : vie pleine tout de suite | — | health.gd:106 (reset) | simple | aucun |
| Voler en Survie | La touche Voler marche aussi en Survie | oui / non | player.gd:1415 (update_fly) | simple | voir aussi ce qui coupe le vol en passant en Survie (pas suivi) |
| Rien ne s'use | Outils, éclats, navette et sacs gardent leur solidité | oui / non | world_items.gd:609, crafting_ui.gd:661, inventory.gd:1197 | moyen | trois endroits ; un facteur 0 ne suffit pas : l'usure est d'au moins 1 par travail (world_items.gd:613) |
| Matières illimitées | En Survie, poser ne vide plus la main | oui / non | world.gd:1178-1188 (place_target) | moyen | les plantes, le gazon et les objets posés ont leur propre chemin |
| Fabriquer sans matières | Toutes les recettes possibles, rien n'est pris | oui / non | crafting_rules.gd (choix « creative », déjà prévus pour le Créatif) | moyen | beaucoup de fonctions lisent ce choix ; rien ne doit se dupliquer |
| Porter sans limite | Ni poids ni place dans les mains, les poches et le sac | oui / non | inventory.gd:908-947, 1298-1341, 2402 | difficile | que faire du trop-plein quand on le coupe |
| Traverser le sol en volant | Passer dans la terre et la pierre pour regarder dessous | oui / non | player.gd (step_flight, collisions du corps) | difficile | arrêter le vol sous terre : il faut un endroit libre ; zones pas construites |
| Voir dans le noir | Une lumière douce autour de soi, sans torche | 0 à 100 % | lumière ambiante : endroit pas cherché | moyen | grottes trop claires, différence PC et Web |

### Se déplacer

**Marcher et courir**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Avancer | 5,5 m/s | 1 à 12 | user_settings.gd:17 ; player.gd:1582 | Paramètres → Attributs | simple | rien à refaire : même valeur, même enregistrement |
| De côté | 5,5 m/s | 1 à 12 | user_settings.gd:18 ; player.gd:1582 | Paramètres → Attributs | simple | rien à refaire : même valeur, même enregistrement |
| Reculer | 5,5 m/s | 1 à 12 | user_settings.gd:19 ; player.gd:1582 | Paramètres → Attributs | simple | rien à refaire : même valeur, même enregistrement |
| Avancer en courant | 8,5 m/s | 1 à 20 | user_settings.gd:26 ; player.gd:1582 | Paramètres → Attributs | simple | rien à refaire : même valeur, même enregistrement |
| De côté en courant | 8,5 m/s | 1 à 20 | user_settings.gd:27 ; player.gd:1582 | Paramètres → Attributs | simple | rien à refaire : même valeur, même enregistrement |
| Reculer en courant | 8,5 m/s | 1 à 20 | user_settings.gd:28 ; player.gd:1582 | Paramètres → Attributs | simple | rien à refaire : même valeur, même enregistrement |
| Rapidité pour accélérer (↑) | 40 %/s | 1 à 300 | user_settings.gd:42 ; player.gd:726 | Paramètres → Attributs | simple | rien à refaire : même valeur, même enregistrement |
| Rapidité pour ralentir (↓) | 40 %/s | 1 à 300 | user_settings.gd:43 ; player.gd:727 | Paramètres → Attributs | simple | rien à refaire : même valeur, même enregistrement |

**Sauter**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Hauteur du saut | 2,52 m | 1,1 à 8 | user_settings.gd:9 ; player.gd:702 | Paramètres → Attributs | simple | rien à refaire : même valeur, même enregistrement |
| Vitesse de montée | 8,4 m/s | 3 à 16 | user_settings.gd:10 ; player.gd:703 | Paramètres → Attributs | simple | rien à refaire : même valeur, même enregistrement |
| Gravité de descente | 14 m/s² | 4 à 40 | user_settings.gd:11 ; player.gd:705 | Paramètres → Attributs | simple | rien à refaire : même valeur, même enregistrement |
| Sauter juste après un bord | 0,1 s | 0 à 0,5 | action_timing.gd:71 | non | simple | aucun trouvé |
| Saut demandé un peu trop tôt | 0,12 s | 0 à 0,5 | action_timing.gd:72 | non | simple | aucun trouvé |

**Se baisser**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Avancer baissé | 1,5 m/s | 0,5 à 12 | user_settings.gd:21 ; player.gd:711 | Paramètres → Attributs | simple | rien à refaire : même valeur, même enregistrement |
| De côté baissé | 1,5 m/s | 0,5 à 12 | user_settings.gd:22 ; player.gd:712 | Paramètres → Attributs | simple | rien à refaire : même valeur, même enregistrement |
| Reculer baissé | 1,5 m/s | 0,5 à 12 | user_settings.gd:23 ; player.gd:713 | Paramètres → Attributs | simple | rien à refaire : même valeur, même enregistrement |
| Gravité baissé | 28 m/s² | 4 à 80 | user_settings.gd:24 ; player.gd:714 | Paramètres → Attributs | simple | rien à refaire : même valeur, même enregistrement |
| Yeux plus bas en se baissant | 0,32 m | 0 à 1 | player.gd:1267 et 1584 | non | moyen | deux endroits ; crouch_mode_test ; la vue ne doit pas entrer dans le sol |
| Descendre encore les yeux | 0,75 m de plus | 0 à 1,2 | player.gd:1267 | non | simple | crouch_mode_test |
| Vitesse pour descendre les yeux | 0,8 m/s | 0,1 à 3 | player.gd:1268 | non | simple | aucun trouvé |

**Voler**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Avancer en volant | 10 m/s | 1 à 30 | user_settings.gd:33 ; player.gd:718 | Paramètres → Attributs | simple | rien à refaire : même valeur, même enregistrement |
| De côté en volant | 10 m/s | 1 à 30 | user_settings.gd:34 ; player.gd:719 | Paramètres → Attributs | simple | rien à refaire : même valeur, même enregistrement |
| Reculer en volant | 10 m/s | 1 à 30 | user_settings.gd:35 ; player.gd:720 | Paramètres → Attributs | simple | rien à refaire : même valeur, même enregistrement |
| Avancer en volant vite | 15 m/s | 1 à 40 | user_settings.gd:37 ; player.gd:721 | Paramètres → Attributs | simple | rien à refaire : même valeur, même enregistrement |
| De côté en volant vite | 15 m/s | 1 à 40 | user_settings.gd:38 ; player.gd:722 | Paramètres → Attributs | simple | rien à refaire : même valeur, même enregistrement |
| Reculer en volant vite | 15 m/s | 1 à 40 | user_settings.gd:39 ; player.gd:723 | Paramètres → Attributs | simple | rien à refaire : même valeur, même enregistrement |
| Monter en volant | 7 m/s | 1 à 30 | user_settings.gd:40 ; player.gd:724 | Paramètres → Attributs | simple | rien à refaire : même valeur, même enregistrement |
| Descendre en volant | 7 m/s | 1 à 30 | user_settings.gd:41 ; player.gd:725 | Paramètres → Attributs | simple | rien à refaire : même valeur, même enregistrement |
| Hauteur maximale en vol | 60 m | 20 à 200 | player.gd:1444 (changée en monde de test : world.gd:46) | non | moyen | plus haut : on voit plus loin (performance) ; fly_test |

**Nager**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Nager | 2,6 m/s | 0,5 à 10 | player.gd:1017 | non | simple | suit déjà la barre « Avancer » : à dire à côté |
| Nager vite | 4,2 m/s | 0,5 à 15 | player.gd:1017 | non | simple | suit déjà la barre « Avancer en courant » |
| Remonter | 2,5 m/s | 0,5 à 10 | player.gd:1030 | non | simple | swim_test (défaut) |
| Plonger | 2,5 m/s | 0,5 à 10 | player.gd:1032 | non | simple | swim_test (défaut) |
| Flotter vers la surface | 1 m/s | 0 à 5 | player.gd:1026 | non | simple | 0 : on ne remonte plus tout seul |
| Freinage dans l'eau | 10 | 2 à 30 | player.gd:1035 et 1037 | non | moyen | deux endroits (montée, et à plat × 1,5) |
| Bond pour sortir de l'eau | 80 % du saut | 0,3 à 1,5 | player.gd:1042 | non | simple | trop bas : coincé dans l'eau au bord |
| Marcher dans l'eau peu profonde | × 0,7 | 0,2 à 1 | player.gd:780 | non | simple | aucun trouvé |
| Force du courant en marchant | × 0,6 | 0 à 2 | player.gd:1600 (chiffre dans le code) | non | simple | aucun trouvé |

**Pentes et obstacles**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Pente la plus raide | 52° | 30 à 80 | player.gd:193 et 1474 | non | moyen | lu au départ : à remettre quand on le change ; escalader les falaises |
| Ralentir à partir de | 12° | 0 à 50 | player.gd:1474 | non | simple | doit rester sous la pente la plus raide |
| Vitesse au plus raide | × 0,5 | 0,1 à 1 | player.gd:1477 | non | simple | aucun trouvé |
| Hauteur passée sans sauter | 0,45 m | 0 à 1 | player.gd:1493 | non | simple | step_over_test ; trop haut : on monte les murs |
| Glisser sur la boue | 4 m/s | 0 à 10 | player.gd:1462 | non | simple | la même table garde aussi l'adhérence (10) |
| Glisser sur l'argile | 1,8 m/s | 0 à 10 | player.gd:1462 | non | simple | la même table garde aussi l'adhérence (16) |

**Vue**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Hauteur des yeux | 1,62 bloc | 0,3 à 3 | user_settings.gd:47 ; player.gd:738 | Paramètres → Attributs | simple | rien à refaire : même valeur, même enregistrement |
| Distance de la caméra (F2) | 4 m | 1,5 à 12 | player.gd:1076 et 1080 | non | moyen | deux endroits ; views_test |

**À créer** (n'existe pas aujourd'hui)

| Réglage | Ce qu'il fait | Bornes | Où le brancher | Difficulté | Risque |
|---|---|---|---|---|---|
| Tous mes déplacements | Un facteur sur marcher, courir, se baisser, nager et voler | × 0,25 à × 4 | player.gd:1017, 1424 et 1582 | moyen | ne pas le mélanger avec ↑ ↓, qui changent les barres elles-mêmes |
| Taille du joueur | Plus petit ou plus grand : corps, yeux, portée | × 0,5 à × 2 | player.gd (corps, collisions, yeux), mains, animations | difficile | se coincer en grandissant dans une grotte ; toutes les hauteurs changent |

### Vie et dégâts

**Vie et récupération**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Vie maximale | 100 points | 10 à 500 | health.gd:85, 102, 107, 114, 127 ; world.gd:705 ; world_animals.gd:952 | non | moyen | sept endroits ; vie enregistrée dans joueur.json (relue entre 1 et 100) ; barre de vie ; brioche_celeste et difficulte (tests) |
| Attente avant de récupérer | 6 s | 0 à 60 | health.gd:114 | non | simple | health_test (défaut) |
| Temps par récupération | 3 s | 0,2 à 60 | health.gd:118 et 120 | non | simple | health_test (défaut) |
| Points par récupération | 1 | 0 à 20 | health.gd:121 | non | simple | 0 : jamais |

**Chutes et chocs**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Chute sans mal | 4 m | 0 à 50 | health.gd:28-30 | non | simple | health_test (défaut) |
| Dégâts par mètre | 8 points | 0 à 50 | health.gd:30 | non | simple | health_test (défaut) |
| Chute sur le sable | × 0,75 | 0 à 1 | health.gd:30 | non | simple | health_test (défaut) |
| Petit arbre qui tombe sur soi | 15 points | 0 à 100 | health.gd:48 | non | simple | aucun trouvé |
| Très gros arbre | 80 points | 0 à 200 | health.gd:48 | non | simple | aucun trouvé |
| Branche : chute sans mal | 0,3 m | 0 à 5 | world_trees.gd:934 | non | simple | doit rester sous la ligne d'après |
| Branche : dégâts entiers dès | 1,5 m | 0,5 à 10 | world_trees.gd:934 | non | simple | aucun trouvé |
| Recul après un arbre | 0,6 m | 0 à 3 | world_trees.gd:963 et 1682 | non | moyen | deux endroits ; le recul s'arrête déjà avant un vide |

**Ce qui pique et brûle**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Ortie arrachée à la main | 10 points | 0 à 50 | world_items.gd:1121 et 1166 | non | moyen | deux endroits ; fibers_test |
| Ortie coupée à l'éclat | 3 points | 0 à 50 | world_items.gd:1121 et 1166 | non | moyen | deux endroits ; fibers_test |
| Marcher dans les orties | 1 point | 0 à 20 | world_survival.gd:635 | non | simple | aucun trouvé |
| Ortie : toutes les | 0,5 s | 0,2 à 10 | world_survival.gd:631 | non | simple | aucun trouvé |
| Tresser des orties | 1 point/s | 0 à 10 | crafting_ui.gd:999 | non | simple | aucun trouvé |
| Debout dans un feu | 3 points | 0 à 50 | world_survival.gd:659 | non | simple | aucun trouvé |
| Feu : toutes les | 1 s | 0,2 à 10 | world_survival.gd:668 | non | simple | aucun trouvé |
| Toucher une torche | 1 point | 0 à 50 | world_survival.gd:664 | non | simple | aucun trouvé |
| Mains : bois trop gros dès | 15 cm | 5 à 40 | world_trees.gd:444-446 | non | simple | sous l'épaisseur maximale à la main |
| Mains : dégâts au plus | 3 points | 0 à 20 | world_trees.gd:447 | non | simple | aucun trouvé |
| Recul (ortie et feu) | 0,3 m | 0 à 2 | world_items.gd:1121, 1166 ; world_survival.gd:635, 671 | non | moyen | quatre endroits ; health_test |

**Temps pour manger**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Pomme | 1 s | 0,2 à 10 | health.gd:130 (eat_seconds) | non | simple | sous 0,25 s, un clic court mange déjà ; la main suit |
| Pomme épluchée | 1 s | 0,2 à 10 | health.gd:130 (eat_seconds) | non | simple | sous 0,25 s, un clic court mange déjà ; la main suit |
| Noisette | 0,5 s | 0,2 à 10 | health.gd:130 (eat_seconds) | non | simple | sous 0,25 s, un clic court mange déjà ; la main suit |
| Noisette décortiquée | 0,5 s | 0,2 à 10 | health.gd:130 (eat_seconds) | non | simple | sous 0,25 s, un clic court mange déjà ; la main suit |
| Viande crue | 1,6 s | 0,2 à 10 | health.gd:130 (eat_seconds) | non | simple | sous 0,25 s, un clic court mange déjà ; la main suit |
| Viande cuite | 1,4 s | 0,2 à 10 | health.gd:130 (eat_seconds) | non | simple | sous 0,25 s, un clic court mange déjà ; la main suit |
| Filet de piranha | 1,2 s | 0,2 à 10 | health.gd:130 (eat_seconds) | non | simple | sous 0,25 s, un clic court mange déjà ; la main suit |
| Filet cuit | 1 s | 0,2 à 10 | health.gd:130 (eat_seconds) | non | simple | sous 0,25 s, un clic court mange déjà ; la main suit |

**Vie rendue en mangeant**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Pomme | 15 points | −50 à 100 | health.gd:76-82 (food_points) | non | moyen | aussi lu à part pour les textes (world_survival.gd:1159) ; health_test |
| Pomme brune | 5 points | −50 à 100 | health.gd:76-82 (food_points) | non | moyen | aussi lu à part pour les textes (world_survival.gd:1159) ; health_test |
| Pomme épluchée | 20 points | −50 à 100 | health.gd:76-82 (food_points) | non | moyen | aussi lu à part pour les textes (world_survival.gd:1159) ; health_test |
| Pomme épluchée brune | 8 points | −50 à 100 | health.gd:76-82 (food_points) | non | moyen | aussi lu à part pour les textes (world_survival.gd:1159) ; health_test |
| Noisette avec coque | −2 points | −50 à 100 | health.gd:76-82 (food_points) | non | moyen | aussi lu à part pour les textes (world_survival.gd:1159) ; health_test |
| Noisette décortiquée | 4 points | −50 à 100 | health.gd:76-82 (food_points) | non | moyen | aussi lu à part pour les textes (world_survival.gd:1159) ; health_test |
| Viande crue | 25 points | −50 à 100 | health.gd:76-82 (food_points) | non | moyen | aussi lu à part pour les textes (world_survival.gd:1159) ; health_test |
| Viande cuite | 40 points | −50 à 100 | health.gd:76-82 (food_points) | non | moyen | aussi lu à part pour les textes (world_survival.gd:1159) ; health_test |
| Filet de piranha | 25 points | −50 à 100 | health.gd:76-82 (food_points) | non | moyen | aussi lu à part pour les textes (world_survival.gd:1159) ; health_test |
| Filet cuit | 40 points | −50 à 100 | health.gd:76-82 (food_points) | non | moyen | aussi lu à part pour les textes (world_survival.gd:1159) ; health_test |

**Mort et retour**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Objets à la mort | tombent | tombent / gardés | world_survival.gd:508 | réglages du monde | simple | même réglage, pas de copie ; peut aussi rester dans « Attributs du monde » |
| Temps pour utiliser l'orbe | 1 s | 0 à 10 | world_survival.gd:875 | non | simple | 0 : un clic court part tout de suite |

**À créer** (n'existe pas aujourd'hui)

| Réglage | Ce qu'il fait | Bornes | Où le brancher | Difficulté | Risque |
|---|---|---|---|---|---|
| Tous les dégâts reçus | Un facteur sur tout ce qui fait mal | × 0 à × 5 | world_animals.gd:110-114 (scaled_damage) | simple | se multiplie avec la difficulté du monde ; aujourd'hui 1 point au moins ; la noisette avec sa coque (world_survival.gd:947) n'y passe pas |
| Point de retour | « Revenir ici » : l'endroit où l'on revient après la mort et avec l'orbe | un endroit | world.gd:742 (_go_to_start) et joueur.json | moyen | l'endroit a pu être creusé ou inondé ; le code prévoit déjà un lit plus tard |
| Souffle sous l'eau | Temps avant de se noyer | 5 à 300 s, ou jamais | rien n'existe : ni souffle ni noyade | difficile | un vrai morceau de jeu (barre, son, dégâts) : pas en 0.1.2.4 |
| Faim | Vitesse de la faim | — | rien n'existe : #240 (faim), série 0.1.7 | difficile | à brancher quand la faim existera |

### Creuser et poser

**Terre, sable, neige**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Neige | 0,3 s | 0,1 à 60 | world_terrain.gd:1319 (dig_seconds) | non | simple | smooth_terrain_test (ordre des matières) ; pioche ÷ 2 |
| Sable | 0,4 s | 0,1 à 60 | world_terrain.gd:1319 (dig_seconds) | non | simple | smooth_terrain_test (ordre des matières) ; pioche ÷ 2 |
| Aiguilles de pin | 0,4 s | 0,1 à 60 | world_terrain.gd:1319 (dig_seconds) | non | simple | smooth_terrain_test (ordre des matières) ; pioche ÷ 2 |
| Boue | 0,5 s | 0,1 à 60 | world_terrain.gd:1319 (dig_seconds) | non | simple | smooth_terrain_test (ordre des matières) ; pioche ÷ 2 |
| Terre | 0,6 s | 0,1 à 60 | world_terrain.gd:1319 (dig_seconds) | non | simple | smooth_terrain_test (ordre des matières) ; pioche ÷ 2 |
| Gravier | 0,8 s | 0,1 à 60 | world_terrain.gd:1319 (dig_seconds) | non | simple | smooth_terrain_test (ordre des matières) ; pioche ÷ 2 |
| Argile | 1 s | 0,1 à 60 | world_terrain.gd:1319 (dig_seconds) | non | simple | smooth_terrain_test (ordre des matières) ; pioche ÷ 2 |

**Pierres et cailloux**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Calcaire | 7,5 s | 0,1 à 120 | world_terrain.gd:1319 (dig_seconds) | non | simple | smooth_terrain_test ; aussi le temps des rochers ; pioche ÷ 4 |
| Pierre | 10 s | 0,1 à 120 | world_terrain.gd:1319 (dig_seconds) | non | simple | smooth_terrain_test ; aussi le temps des rochers ; pioche ÷ 4 |
| Charbon | 10 s | 0,1 à 120 | world_terrain.gd:1319 (dig_seconds) | non | simple | smooth_terrain_test ; pioche ÷ 4 |
| Pierre sombre | 15 s | 0,1 à 120 | world_terrain.gd:1319 (dig_seconds) | non | simple | smooth_terrain_test ; pioche ÷ 4 |
| Silex | 15 s | 0,1 à 120 | world_terrain.gd:1319 (dig_seconds) | non | simple | smooth_terrain_test ; pioche ÷ 4 |
| Caillou cassé à la main | 5 s | 0,1 à 60 | world_terrain.gd:1451 | non | simple | aucun trouvé |
| Éclat en plus | 25 % | 0 à 100 | world_items.gd:487 | non | simple | aucun trouvé |

**Geste et ramassage**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Remise pour un grand geste | × 0,8 | 0,3 à 1 | world_terrain.gd:1442 | non | simple | creuser et ramasser ; smooth_terrain_test |
| Ramasser une poignée | 1 s | 0,1 à 10 | world_terrain.gd:1101 | non | simple | aucun trouvé |

**Poser et façonner**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Rythme de la pose | 300 ms | 100 à 2000 | user_settings.gd:12 ; player.gd:706 | Paramètres → Attributs | simple | rien à refaire : même valeur, même enregistrement |
| Portée de pose | 5 blocs | 1 à 20 | user_settings.gd:16 ; player.gd:741 | Paramètres → Attributs | simple | rien à refaire : même valeur, même enregistrement |
| Aplanir : largeur | 50 cm, 1 m, 1,5 m | 50 cm à 4 m | world_terrain.gd:1664 | non | moyen | performance : le terrain est refait d'un coup |
| Aplanir : hauteur prise | 1,5 m dessus et dessous | 0,5 à 4 m | world_terrain.gd:1670 | non | simple | performance |
| Lisser : largeur | 50 cm, 1 m, 1,5 m | 50 cm à 3 m | world_terrain.gd:1687 | non | moyen | performance : volume (largeur au cube) |

**En Créatif**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Rythme de la casse | 300 ms | 100 à 2000 | user_settings.gd:13 ; player.gd:707 | Paramètres → Attributs | simple | rien à refaire : même valeur, même enregistrement |
| Portée de casse | 5 blocs | 1 à 20 | user_settings.gd:15 ; player.gd:740 | Paramètres → Attributs | simple | sert aussi en Survie, et à la portée des coups |
| Coups pour la pierre | 1 ou 2 selon la pierre | 1 à 10 | world_rocks.gd:750 | non | simple | table de 5 ; smooth_terrain_test |
| Coups pour un caillou | 1 à 3 selon la taille | 1 à 10 | world_rocks.gd:705 | non | simple | table de 7 ; coups déjà donnés gardés par caillou |

**À créer** (n'existe pas aujourd'hui)

| Réglage | Ce qu'il fait | Bornes | Où le brancher | Difficulté | Risque |
|---|---|---|---|---|---|
| Temps de creusage | Un facteur pour toutes les matières | × 0,1 à × 4 | world_terrain.gd:1319 | simple | jamais 0 : un temps de 0 empêche de creuser (step_dig rend faux) |
| Geste géant | 1, 2 ou 4 blocs d'un coup (aujourd'hui 1/2 bloc au plus) | 1/8 de bloc à 4 blocs | world_base.gd:700 (SIZE_CELLS), world_items.gd:5, world_terrain.gd:1664, 1687 | difficile | performance, gravité et eau sur un grand trou ; à mesurer sur le PC bon marché ; Créatif seulement |
| Poignées par morceau creusé | Combien de matière on récolte | 0 à 10 | aujourd'hui 1, sans constante | moyen | mains vite pleines ; creuser et reposer donnerait de la matière |

### Bois

**Abattre et couper**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Couper 10 cm de bois | 2,5 s | 0,1 à 30 | world_trees.gd:69, 414 et 518 | non | moyen | trois endroits ; tree_fall_test ; hache ÷ 3 |
| Couper en Créatif | 0,3 s | 0,1 à 5 | world_trees.gd:73, 423, 496 et 538 | non | moyen | quatre endroits |
| Plus gros tronc à la main | 40 cm | 10 à 200 | world_trees.gd:446, 2678 et 2683 | non | moyen | sert aussi à la douleur et au temps des gros troncs ; tree_fall_test |
| Plus gros tronc à la hache | 80 cm | 10 à 300 | world_trees.gd:2678 | non | simple | aucun trouvé |
| Durée de la chute | 1,6 s | 0,8 à 4 | world_trees.gd:1029 et 1623 | non | moyen | animation, son et dégâts calés dessus |

**Bois au sol et rejets**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Bois pourri | × 0,3 | 0,1 à 3 | world_trees.gd:513 | non | simple | sticks_test |
| Bois mort | × 0,4 | 0,1 à 3 | world_trees.gd:515 | non | simple | sticks_test |
| Rejet vert au sol | × 1,5 | 0,1 à 5 | world_trees.gd:517 | non | simple | sticks_test |
| Casser un rejet sur pied | 2 s | 0,1 à 20 | world_trees.gd:281 | non | simple | la hache ne l'accélère pas |
| Rejet en Créatif | 0,3 s | 0,1 à 5 | world_trees.gd:281 | non | simple | aucun trouvé |

**Écorce de pin**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| À la hache | 3 s | 0,1 à 30 | world_trees.gd:2912 | non | simple | aucun trouvé |
| À l'éclat | × 2 | 1 à 5 | world_trees.gd:2912 (chiffre dans le code) | non | simple | aucun trouvé |

**À créer** (n'existe pas aujourd'hui)

| Réglage | Ce qu'il fait | Bornes | Où le brancher | Difficulté | Risque |
|---|---|---|---|---|---|
| Temps pour le bois | Un facteur pour tout ce dossier | × 0,1 à × 4 | world_trees.gd:69, 281, 414, 518, 2912 | moyen | l'usure de la hache suit le temps |

### Récolter

**Herbe et fibres**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Fibres à la main | 2 s | 0,1 à 20 | world_items.gd:995 | non | simple | fibers et reequilibrage (tests) |
| Fibres à l'éclat | 1 s | 0,1 à 20 | world_items.gd:995 | non | simple | fibers_test ; texte « deux fois plus vite » (world_items.gd:973) |
| Fibres en Créatif | 0,3 s | 0,1 à 5 | world_items.gd:995 et 1063 | non | moyen | deux endroits |
| Arracher l'herbe | 0,35 s | 0,1 à 5 | world_items.gd:997 et 1063 | non | moyen | deux endroits ; fibers_test |
| Largeur d'herbe arrachée | 80 cm | 0,3 à 3 m | world_rocks.gd:52 et 58 | non | moyen | deux endroits ; performance ; fibers_test |
| Fibres par plante | 2 à 4 | 0 à 20 | fibers.gd:57-61 | non | moyen | le hasard dépend de la plante : garder le tirage, changer la quantité après |
| Morceaux par liane | 3 | 1 à 10 | world_rocks.gd:76-89 et 286-291 ; world_trees.gd:2809 | non | difficile | partie enregistrée (lianes déjà coupées) et dessin de la liane |

**Plantes et fruits**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Arracher une plante entière | 1,2 s | 0,1 à 20 | world_items.gd:1063 | non | simple | aucun trouvé |
| Repousse d'une plante plantée | 600 s de jeu | 10 à 36000 | world_items.gd:1118 | non | simple | l'heure de repousse est enregistrée : seulement les prochaines ; plantes_inventaire_test |
| Facilité pour viser un fruit | × 1,5 | 1 à 4 | world_items.gd:684 | non | simple | aucun trouvé |

**Ramasser et jeter**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Plus gros caillou ramassé | taille 6 sur 7 | 1 à 7 | world_items.gd:823 | non | simple | le poids des mains bloque ensuite |
| Distance où l'on jette (J) | 0,9 m | 0,5 à 5 | world_items.gd:548 (chiffre dans le code) | non | simple | peut tomber derrière un mur : pas de contrôle vu |

**À créer** (n'existe pas aujourd'hui)

| Réglage | Ce qu'il fait | Bornes | Où le brancher | Difficulté | Risque |
|---|---|---|---|---|---|
| Temps de récolte | Un facteur pour tout ce dossier | × 0,1 à × 4 | world_items.gd:995, 997, 1063 | moyen | aucun |
| Quantité récoltée | Plus ou moins à chaque récolte | × 0 à × 10 | fibers.gd:53 et là où chaque récolte est donnée | moyen | mains vite pleines : le reste tombe au sol |
| Tout ramasser autour | R ramasse aussi ce qui est tout près | 0 à 3 m | world_items.gd (ramassage) | moyen | mains pleines ; beaucoup d'objets d'un coup |

### Fabriquer

**Tresser et nouer**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Tresser une ficelle | 2 s | 0,2 à 30 | crafting_rules.gd:74 | non | simple | crafting et reequilibrage (tests) |
| Avec un éclat | × 0,5 | 0,1 à 1 | crafting_rules.gd:74 | non | simple | textes « deux fois plus vite » (crafting_ui.gd:649 et 759) |
| Une rangée du sac | 0,6 s | 0,1 à 10 | crafting_ui.gd:963, 1693, 1694 et 1697 | non | moyen | quatre endroits ; geste calé dessus ; sac_test |
| Détresser | 2 s | 0,2 à 30 | crafting_ui.gd:1183 | non | simple | aucun trouvé |

**Tailler la pierre**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Petite tête | 13 coups | 1 à 60 | crafting_rules.gd:177 | non | simple | crafting_test |
| Tête moyenne | 15 coups | 1 à 60 | crafting_rules.gd:177 | non | simple | crafting_test |
| Grande tête | 20 coups | 1 à 60 | crafting_rules.gd:177 | non | simple | crafting_test |
| Éclat tranchant | 8 coups | 1 à 60 | crafting_rules.gd:176 | non | simple | crafting_test |

**Travailler le bois**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Fendre une branche | 3 s | 0,2 à 30 | crafting_ui.gd:1532 et 1546 | non | moyen | deux endroits ; reequilibrage_test |
| Écorcer | 2 s | 0,2 à 30 | crafting_ui.gd:1189 | non | simple | reequilibrage_test |
| Décortiquer une noisette | 1 s | 0,2 à 30 | crafting_ui.gd:1188 | non | simple | aucun trouvé |
| Éplucher une pomme | 2 s | 0,2 à 30 | crafting_ui.gd:1188 | non | simple | aucun trouvé |
| Tailler un épieu | 4 s | 0,2 à 30 | crafting_ui.gd:1191 | non | simple | aucun trouvé |
| Faire un gourdin | 3 s | 0,2 à 30 | crafting_ui.gd:1193 | non | simple | aucun trouvé |

**Ficeler**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Un tour de ficelle | 0,6 s | 0,1 à 10 | crafting_rules.gd:530 | non | simple | crafting_test ; geste calé sur le tour |
| Avec une navette | × 0,5 | 0,1 à 1 | crafting_rules.gd:530 | non | simple | crafting_test ; textes (carnet.gd:58, crafting_ui.gd:793) |
| Refaire un lien | 3 s | 0,2 à 30 | crafting_ui.gd:1185 | non | simple | reequilibrage_test |
| Tours possibles | 4 à 8 | 1 à 8 | crafting_ui.gd:961, 1620-1648 ; crafting_rules.gd:711 ; inventory.gd:1829 et 1839 | non | difficile | les tours donnent la qualité et la solidité, sont enregistrés et dessinés |

**Quantités des recettes**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Fibres pour une ficelle | 3 | 1 à 10 | crafting_rules.gd:125, 236, 395 et 848 | non | moyen | torche et pelote aussi ; détresser rend le même nombre ; textes |
| Fibres pour une balle | 5 | 1 à 20 | crafting_rules.gd:788 et 854 ; crafting_ui.gd:1104 | non | moyen | textes « 5 fibres » |
| Ficelles pour un outil | 3 | 1 à 10 | crafting_rules.gd:408, 548 et 712 ; crafting_ui.gd:1351 et 1663 | non | moyen | textes « 3 ficelles » |
| Cordelettes pour un sac | 3 | 1 à 10 | crafting_rules.gd:737, 755 et 764 | non | moyen | reequilibrage_test |
| Cailloux pour un feu | 4 | 0 à 12 | crafting_rules.gd:799, 824 et 826 | non | moyen | textes « 4 cailloux » ; le feu est dessiné avec ses pierres |

**À créer** (n'existe pas aujourd'hui)

| Réglage | Ce qu'il fait | Bornes | Où le brancher | Difficulté | Risque |
|---|---|---|---|---|---|
| Temps de fabrication | Un facteur pour tout ce dossier, coups compris | × 0,1 à × 4 | crafting_rules.gd:74, 176, 530 ; crafting_ui.gd:1180 | moyen | jamais 0 (division dans l'anneau) ; marche aussi en Créatif |

### Outils et usure

**Force des outils**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Hache dans le bois | × 3 | 1,1 à 20 | inventory.gd:1883 | non | simple | à × 1 ou moins, l'outil ne compte plus : ni usure ni gros troncs |
| Pioche dans la pierre | × 4 | 1,1 à 20 | inventory.gd:1883 | non | simple | même piège ; texte « 4 fois » (carnet.gd:54) |
| Pioche dans la terre | × 2 | 1,1 à 20 | inventory.gd:1883 | non | simple | même piège ; texte « 2 fois » (carnet.gd:54) |

**Solidité des outils**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Usure par seconde de travail | 2 coups | 0 à 20 | world_items.gd:613 | non | simple | au moins 1 par travail, même à 0 |
| Solidité de base | 150 coups (50 à 300) | 10 à 2000 | inventory.gd:1840 | non | moyen | un outil jamais utilisé suit tout de suite ; un outil entamé garde ses coups ; crafting, fiche_outil et tools (tests) |
| Lien refait : solidité rendue | 60 % | 0 à 100 | crafting_rules.gd:451 | non | simple | aucun trouvé |

**Éclats et aides**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Archet à feu | 20 usages | 1 à 500 | inventory.gd:1858 (helper_uses) | non | moyen | ce qui reste est enregistré ; reequilibrage_test |
| Épieu | 30 usages | 1 à 500 | inventory.gd:1858 (helper_uses) | non | moyen | enregistré |
| Navette | 48 usages | 1 à 500 | inventory.gd:1858 (helper_uses) | non | moyen | enregistré ; texte « 48 tours » (carnet.gd:58) |
| Éclat de silex | 40 usages | 1 à 500 | inventory.gd:1858 (helper_uses) | non | moyen | enregistré |
| Éclat de calcaire | 20 usages | 1 à 500 | inventory.gd:1858 (helper_uses) | non | moyen | enregistré |
| Éclat de pierre sombre | 14 usages | 1 à 500 | inventory.gd:1858 (helper_uses) | non | moyen | enregistré |
| Éclat de pierre | 12 usages | 1 à 500 | inventory.gd:1858 (helper_uses) | non | moyen | enregistré |
| Épieu durci | × 2 | 1 à 10 | inventory.gd:1859 | non | simple | aucun trouvé |
| Éclat usé par un épieu | 2 usages | 0 à 20 | crafting_ui.gd:1240 | non | simple | aucun trouvé |
| Éclat usé par un gourdin | 1 usage | 0 à 20 | crafting_ui.gd:1240 | non | simple | aucun trouvé |

**Sacs**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Usure, sac à moitié plein | 1 % par minute | 0 à 20 | inventory.gd:1191-1193 | non | simple | 0 : ne s'use plus |
| Usure, sac bien plein | 2 % par minute | 0 à 20 | inventory.gd:1191-1193 | non | simple | au-delà de 55 % de remplissage |

**À créer** (n'existe pas aujourd'hui)

| Réglage | Ce qu'il fait | Bornes | Où le brancher | Difficulté | Risque |
|---|---|---|---|---|---|
| Toute l'usure | Un facteur sur outils, aides et sacs | × 0 à × 5 | world_items.gd:613 ; crafting_rules.gd (wear_helper) ; inventory.gd:1197 | moyen | à 0 : enlever aussi le minimum de 1 |

### Feu et lumière

**Allumer et cuire**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Allumer un feu | 3,5 s | 0 à 30 | world_survival.gd:1084 | non | simple | Créatif : déjà tout de suite ; texte « 3,5 s » (carnet.gd:46) ; reequilibrage_test |
| Allumer une torche | 1 s | 0 à 30 | world_survival.gd:1086 | non | simple | aucun trouvé |
| Durcir un épieu | 5 s | 0,2 à 60 | world_survival.gd:1088 | non | simple | armes_test |
| Cuire un morceau | 6 s | 0,2 à 120 | world_survival.gd:1090 | non | simple | hostiles_test |

**Durée des flammes**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Torche | 10 min | 1 à 600 | world_survival.gd:1126 | non | simple | enregistrée à l'allumage : seulement les prochaines ; feu_test |
| Torche forte | 5 min | 1 à 600 | world_survival.gd:1126 | non | simple | même chose |
| Feu neuf | 2 min | 0,5 à 60 | crafting_rules.gd:893 | non | moyen | la valeur est écrite deux fois (fire.gd:17 et crafting_rules.gd:777) : n'en garder qu'une |
| Feu : réserve maximale | 24 min | 1 à 600 | world_survival.gd:1165 et 1169 | non | moyen | deux endroits ; nourriture_bois_test |

**Ce qui brûle**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Charbon | 4 min | 0,1 à 60 | inventory.gd:2445 | non | simple | aucun trouvé |
| Écorce | 15 s | 1 à 600 | inventory.gd:2445 | non | simple | aucun trouvé |
| Écorce de pin | 20 s | 1 à 600 | inventory.gd:2445 | non | simple | aucun trouvé |
| Sac cassé | 10 s | 1 à 600 | inventory.gd:2445 | non | simple | aucun trouvé |
| Herbe | 2 s | 1 à 600 | inventory.gd:2445 | non | simple | aucun trouvé |
| Feuilles | 1 s | 1 à 600 | inventory.gd:2445 | non | simple | aucun trouvé |
| Bois | 1 min pour 500 g | 0,1 à 30 | inventory.gd:2448 | non | simple | 5 s au moins par morceau |
| Bois mort | × 1,25 | 0,1 à 5 | inventory.gd:2452 | non | simple | aucun trouvé |
| Bois pourri | × 0,6 | 0,1 à 5 | inventory.gd:2450 | non | simple | aucun trouvé |

**Lumière**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Portée d'une torche | 8 m | 2 à 30 | fire.gd:45-49 (light_spec) | non | moyen | lumières déjà allumées à refaire ; performance (ombres) ; feu_test |
| Portée d'une torche forte | 16 m | 2 à 40 | fire.gd:45-49 (light_spec) | non | moyen | lumières déjà allumées à refaire ; performance (ombres) ; feu_test |
| Portée d'un feu | 14 m | 2 à 40 | fire.gd:45-49 (light_spec) | non | moyen | lumières déjà allumées à refaire ; performance (ombres) ; feu_test ; texte « 14 m » (carnet.gd:46) |
| Force d'une torche | 1,6 | 0,2 à 8 | fire.gd:45-49 (light_spec) | non | moyen | lumières déjà allumées à refaire ; performance (ombres) ; feu_test |
| Force d'une torche forte | 3,2 | 0,2 à 8 | fire.gd:45-49 (light_spec) | non | moyen | lumières déjà allumées à refaire ; performance (ombres) ; feu_test |
| Force d'un feu | 3 | 0,2 à 8 | fire.gd:45-49 (light_spec) | non | moyen | lumières déjà allumées à refaire ; performance (ombres) ; feu_test |

**À créer** (n'existe pas aujourd'hui)

| Réglage | Ce qu'il fait | Bornes | Où le brancher | Difficulté | Risque |
|---|---|---|---|---|---|
| Durée de toutes les flammes | Un facteur sur torches, feux et combustibles | × 0,25 à × 10, ou jamais finies | world_survival.gd:1310 (minutes brûlées) | simple | une seule ligne ; marche aussi sur ce qui brûle déjà |

### Porter

**Mains**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Poids à deux mains | 5 kg | 1 à 100 | inventory.gd:921, 945, 978, 1006 et 1333 ; world.gd:436 ; inventory_ui.gd:1082 | non | difficile | sept endroits ; trop chargé quand on baisse ; inventory et mains (tests) |
| Poids par main | 2,5 kg | 0,5 à 50 | inventory.gd:803, 804, 908, 935 et 1338 | non | difficile | décide aussi si on tient à deux mains (animation) ; mêmes tests |
| Place par main | 1,5 L | 0,5 à 50 | inventory.gd:804, 916 et 935 | non | moyen | trois endroits |
| Place à deux mains | 3 L | 1 à 100 | inventory.gd:926 et 1006 | non | moyen | aussi inventory_ui.gd |
| Nombre par main | 2 à 10 selon l'objet | × 1 à × 20 | inventory.gd:792-794 | non | simple | table de 11 : un facteur, pas 11 lignes ; hands_eat_test |
| Nombre à deux mains | 3 à 10 selon l'objet | × 1 à × 20 | inventory.gd:808 | non | simple | table de 8 : le même facteur |
| Ralentir par kilo porté | 6 % | 0 à 20 | inventory.gd:978 | non | simple | 0 : jamais ralenti ; bloquer avant une vitesse nulle |

**Poches**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Poids par poche | 1 kg | 0,1 à 50 | inventory.gd:947, 1007, 1298 et 1341 | non | moyen | aussi inventory_ui.gd:1082 ; hands_eat_test |
| Place par poche | 0,5 L | 0,1 à 50 | inventory.gd:1007 et 1300 | non | moyen | aussi inventory_ui.gd |
| Noisettes par poche | 15 | 1 à 200 | inventory.gd:812 | non | simple | reequilibrage_test |

**Sac**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Charge du sac | 4,3 kg (3,45 à 5) | 1 à 100 | inventory.gd:1101 | non | simple | la fonction borne entre 3,45 et 5 kg : multiplier après ; un sac trop chargé |
| Place du sac | 10 L | 1 à 200 | inventory.gd:1004, 1124, 1175 et 2402 | non | moyen | aussi inventory_ui.gd:1052 |

**À créer** (n'existe pas aujourd'hui)

| Réglage | Ce qu'il fait | Bornes | Où le brancher | Difficulté | Risque |
|---|---|---|---|---|---|
| Tout ce que je porte | Un facteur sur poids et place : mains, poches, sac | × 1 à × 20 | les lignes ci-dessus | difficile | au-dessous de × 1 : objets en trop ; d'où × 1 au minimum |

### Combattre et lancer

**Coups**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Mains nues | 5 points | 0 à 100 | world_animals.gd:217 | non | simple | aucun trouvé |
| Épieu et gourdin | 10 points | 0 à 200 | world_animals.gd:214 et 216 ; inventory.gd:2128 | non | moyen | affiché dans la fiche de l'arme ; feu_rats_test |
| Épieu durci | 15 points | 0 à 200 | world_animals.gd:214 ; inventory.gd:2128 | non | moyen | affiché dans la fiche |
| Portée des coups en plus | 0,4 m | 0 à 5 | world_animals.gd:244 et 251 | non | moyen | s'ajoute à la portée de casse ; frapper à travers un mur mince |
| Rythme des armes | 92 % du geste | 50 à 300 | player.gd:647 | non | difficile | tenu par l'animation : plus vite, le bras saute |

**Épieu lancé**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Élan complet | 1 s | 0,1 à 5 | world_survival.gd:861 et 1198 | non | moyen | animation du bras calée dessus |
| Vitesse la plus faible | 8 m/s | 1 à 40 | world_survival.gd:1212 | non | simple | aucun trouvé |
| Vitesse la plus forte | 22 m/s | 5 à 60 | world_survival.gd:1212 | non | simple | très vite : peut traverser un mur mince (pas vérifié) |
| Gravité de l'épieu | 9,8 m/s² | 0 à 30 | thrown_spear.gd:53 | non | simple | s'arrête de voler après 8 s |

**Balle de Nekoshi**

| Réglage | Aujourd'hui | Bornes | Où la valeur sert | Déjà réglable | Difficulté | Risque |
|---|---|---|---|---|---|---|
| Élan complet | 6 s | 0,2 à 10 | world_survival.gd:1198 | non | simple | aucun trouvé |
| Vitesse la plus faible | 3,5 m/s | 1 à 20 | world_animals.gd:1123 | non | simple | aucun trouvé |
| Vitesse la plus forte | 15 m/s | 2 à 40 | world_animals.gd:1123 | non | simple | Nekoshi doit pouvoir aller la chercher |

**À créer** (n'existe pas aujourd'hui)

| Réglage | Ce qu'il fait | Bornes | Où le brancher | Difficulté | Risque |
|---|---|---|---|---|---|
| Force de mes coups | Un facteur sur mains et armes | × 0 à × 10 | world_animals.gd:211 (strike_damage) | simple | les célestes restent impossibles à attaquer, toujours |

### Pièges trouvés dans le code

- **Un temps de 0 bloque.** step_dig (world_terrain.gd, vers 1473) ne fait rien si la durée est de 0 : creuser deviendrait impossible. Minimum conseillé : 0,1 s.
- **Un coup a une durée minimale.** Creuser et couper se font en coups entiers (gesture_clock.gd:79, plan) ; d'après les gestes, on ne descend pas sous environ 0,14 s à mains nues dans le sol, 0,26 s à la pioche, 0,28 s sur le bois. Un réglage plus bas serait affiché mais pas tenu.
- **L'usure suit le temps.** Un travail deux fois plus long use deux fois plus l'outil (world_items.gd:613). À garder, ou calculer l'usure sur le temps d'origine : je conseille le temps d'origine.
- **La hache et la pioche à × 1** ne sont plus reconnues comme outils (world_items.gd:609, world_trees.gd:2678).
- **Des textes écrivent les chiffres en dur** : carnet.gd:46, 54 et 58, crafting_ui.gd:649, 759 et 793, world_items.gd:973. Après un réglage ils mentiraient : les faire lire la valeur, ou les laisser sans chiffre.
- **La même valeur écrite deux fois** : FIRE_START, dans fire.gd:17 et crafting_rules.gd:777. À réunir avant d'en faire un réglage.

### À laisser fixe

Roche-mère (incassable, règle du jeu) ; profondeurs où l'on nage et où l'on flotte (collées à l'animation, et à la chute dans l'eau) ; plus petit morceau de bois (5 cm) ; nombre de lumières à la fois (performance) ; distance où se pose une petite branche ; clic court ou long ; « nourrir le feu 0,5 s » (fire.gd:26) : lue par le code, mais nourrir se fait en réalité d'un clic (world_survival.gd, eat_press), la régler ne changerait rien de visible.

## 4. Où garder les valeurs

- **Par monde**, comme les Attributs, et **seulement les valeurs changées** : rien dans le fichier = valeur d'origine. Une nouvelle entrée « regles_joueur » à côté de « attributs », dans worlds.json et monde.json (world_catalog.gd:212 et 527, world_store.gd:72), avec le même nettoyage que clean_attributes : un nom et un nombre, rien d'autre.
- **Pas dans « attributs »** : à chaque ouverture, app.gd:1103-1104 (enter_world_attributes, puis set_attributes) réécrit cette entrée avec les seuls réglages connus d'Attributs ; les nouveaux seraient effacés.
- **Les 28 réglages déjà dans Attributs ne sont pas recopiés** : leur ligne du panneau change la même valeur (settings.values), avec le même enregistrement (_store_world_attributes). Une barre bougée d'un côté bouge de l'autre. « Objets à la mort » : pareil, le réglage du monde.
- **La valeur d'origine reste la constante du code.** Un petit fichier scripts/player/player_rules.gd garde seulement ce qui a changé et les facteurs ; à l'endroit où la valeur sert : `Regles.valeur("creuser/terre", DIG_SECONDS[kind])`. Pas de deuxième liste de défauts, et les tests actuels restent vrais.
- **À vider en quittant le monde** (comme leave_world_attributes), sinon le monde suivant, la vitrine de l'accueil et les tests garderaient les réglages.
- **Ancienne version du launcher** : le catalogue ne recopie que ce qu'il connaît (world_catalog.gd:205-216). Un monde ouvert dans une version d'avant perdrait donc ces réglages et reviendrait à l'origine, sans autre dégât. Lu dans le code d'aujourd'hui, pas essayé avec une ancienne version.

## 5. Lots de travail

**Lot 0, seul et d'abord** (tous les autres en dépendent) : player_rules.gd, l'enregistrement (world_catalog.gd, world_store.gd, app.gd), folder_player.gd avec ses dossiers, une ligne de réglage réutilisable (aussi pour « Attributs du monde »), « Mes changements », et un test regles_joueur_test.gd. Pour que les agents ne se gênent pas : folder_player.gd ne liste que les dossiers, et chaque dossier a son petit fichier de lignes dans scripts/menus/commands/joueur/.

| Lot | Dossiers | Fichiers du jeu | Version conseillée |
|---|---|---|---|
| A | Creuser et poser | world_terrain.gd, world_rocks.gd | 0.1.2.4 |
| B | Bois | world_trees.gd | 0.1.2.4 |
| C | Fabriquer | crafting_rules.gd, crafting_ui.gd | 0.1.2.4 |
| D | Vie et dégâts, Feu et lumière, Combattre et lancer, Invincible | health.gd, fire.gd, meat.gd, thrown_spear.gd, world_survival.gd, world_animals.gd | 0.1.2.4 pour Invincible et les chutes, le reste en 0.1.2.5 |
| E | Se déplacer, Voler en Survie | player.gd, action_timing.gd | 0.1.2.5 |
| F | Récolter, Outils et usure, Porter | world_items.gd, fibers.gd, inventory.gd, inventory_ui.gd, carnet.gd, world.gd | 0.1.2.5 ; Porter ensuite |

A à F en même temps, un agent chacun. Trois réglages touchent le fichier d'un autre lot, à donner à celui qui a le fichier : orties en tressant (C), branches et mal aux mains (B), herbe arrachée (A). Geste géant, Taille du joueur, Traverser le sol, Souffle : chacun à part, plus tard.

## 6. Questions pour l'utilisateur

1. **Créatif sans mode développeur : tout réglable ?** Aujourd'hui le panneau s'ouvre en Créatif *ou* en développeur, mais Attributs reste bloqué hors développeur (± 10 %). *Conseil : la même règle partout, Créatif ou développeur ; sinon la moitié de « Se déplacer » serait grise en Créatif.*
2. **Un monde Créatif réglé puis passé en Survie : on garde les réglages ?** *Conseil : ils s'endorment (valeurs d'origine en Survie par défaut) et reviennent en Créatif ou en développeur.*
3. **Par monde, ou les mêmes partout ?** *Conseil : par monde, comme Attributs, avec le bouton « Copier vers un autre monde ».*
4. **Le dossier « Pouvoirs »** (invincible, voler en Survie, rien ne s'use…) : d'accord pour l'ajouter, alors que la Survie interdit le vol exprès depuis la 0.0.7.9 ? *Conseil : oui, en Survie seulement avec le mode développeur, qui laisse déjà sa mention dans le monde.*
5. **Se noyer** n'existe pas du tout aujourd'hui (faim, soif et fatigue non plus). Une issue pour le souffle ? *Conseil : oui, dans la série de l'eau (0.1.10) ; ici, seulement le réglage quand il existera.*

## 7. Mieux dans un autre premier dossier

- **Attributs du monde** : difficulté, objets à la mort (un lien ici suffit), rattraper le temps, durée du jour ; vitesse à laquelle la terre et le sable tombent (world_terrain.gd:1812) ; repousse des plantes, si elle doit valoir pour tout le monde.
- **Attributs du monde › Animaux** : dégâts et nombre des animaux qui mordent, éclair, cadeaux et confiance de Nekoshi (world_animals.gd:93-95 et 960-963).
- **Ouvrir** : sensibilité de la souris, champ de vision et volume, qui restent dans Paramètres (valables pour tous les mondes).
- **Un dossier d'actions, s'il est créé** : aller à un endroit, se donner un objet, « Me soigner ».
