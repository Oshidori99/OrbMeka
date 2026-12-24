# Première page du panneau : les autres premiers dossiers

Lecture seule du code le 24.12.2026 : ni Godot ni test lancés. D'autres agents codaient en même temps : se fier au **nom** cité, puis à la ligne.
Les trois autres fichiers ont été lus : les doublons sont réglés en partie 7.

## 1. L'arbre

### La première page idéale : 8 dossiers, dans cet ordre

| | Dossier | Image | On y va pour… | État |
|---|---|---|---|---|
| 1 | **Retrouver** | reglage_qualite (étoile) | chercher un réglage, revoir ses favoris, voir ce qu'on a changé | nouveau |
| 2 | **Attributs du monde** | reglage_monde | l'heure, les dangers, la nature | existe |
| 3 | **Réglages du joueur** | reglage_personnage | ma vitesse, mes temps, mes pouvoirs | existe (vide, donc caché) |
| 4 | **Animaux** | reglage_animaux | en faire venir, les trouver, choisir s'ils attaquent | nouveau |
| 5 | **Objets** | reglage_inventaire | recevoir, réparer, vider, nettoyer le sol | nouveau |
| 6 | **Aller à** | reglage_carte | être ailleurs tout de suite | nouveau |
| 7 | **Essais et mesures** | reglage_images_seconde | cacher des choses, mesurer | nouveau |
| 8 | **Ouvrir** | reglage_raccourcis | les menus, les sons | existe |

- L'ordre : ce qui aide à se repérer, le monde, moi, ce qui vit, ce que je porte, où je vais, la technique, les menus.
- L'ordre ne change **jamais** (ni par mode, ni par usage) : on retrouve un dossier par sa place. En Survie, seuls Retrouver et Ouvrir sont sans cadenas ; `focus_first` choisit déjà la première case permise.
- Un dossier vide ne se montre pas (`_filled`) : on peut donc les livrer un par un, sans page « bientôt ».
- « **Aller à** » et non « Se déplacer » : ce nom est déjà pris par un sous-dossier de Réglages du joueur (vitesses, saut, vol).

### Les cinq nouveaux dossiers

Image entre crochets ; * = suit la couleur de peau (le code écrit le nom court). « → » = une action, « = » = une valeur.

```
Retrouver [reglage_qualite]
├─ Chercher [reglage_vue]                  un mot, puis la liste des réglages trouvés, avec leur chemin
├─ Mes favoris [reglage_qualite]           les lignes marquées d'une étoile
├─ Derniers utilisés [reglage_vitesses]    les 8 derniers
└─ Ce que j'ai changé [defaire]            = tout ce qui n'est plus d'origine ; → d'origine, un par un ou tout

Animaux [reglage_animaux]
├─ Faire apparaître [recuperer_materiaux*] → 7 espèces (boussole_ecureuil, _pic, _brioche, _renard, _sphere, _rat_demon, _piranha)
│                                          = combien, à quelle distance
├─ Les trouver [detecteur_animaux]         → aller près du plus proche de chaque espèce, chez Nekoshi ; combien il y en a
├─ Celui que je vise [reglage_vue]         → venir, calmer, soigner, retirer ; = sa confiance
├─ Ceux qui sont près [reglage_courir]     = jusqu'où ; → venir, calmer, soigner, faire revenir les battus
├─ Ceux que j'ai posés [main*]             = combien sur 200 ; → tous les retirer
└─ Règles [reglage_partie]                 les 5 pages déjà écrites dans attributs-du-monde.md
   ├─ Attaques [boussole_rat_demon]
   ├─ Présence [boussole_renard]
   ├─ Confiance [boussole_ecureuil]
   ├─ Nekoshi [boussole_brioche]
   └─ Travaux [boussole_pic]

Objets [reglage_inventaire]
├─ Se donner [recuperer_materiaux*]        = combien (1 à 99)
│  ├─ Kits [sac_filet]                     → Premiers outils, Feu, Repas, Chasse, Voyage, Jardin
│  └─ les 8 onglets du catalogue           → un objet (Matériaux naturels, Cailloux, Nourriture, Outils, Bois, Plantes, Objets transformés, Équipement)
├─ Réparer [relier]                        → l'objet en main, tout ce que je porte, mes sacs, mes feux et torches
├─ Vider [poche]                           → mains, poches, sacs, grille du Créatif, tout ; tout poser au sol ; reprendre
└─ Au sol [arracher*]                      = jusqu'où ; → ramasser autour, effacer autour, effacer tout, reprendre ; = limites

Aller à [reglage_carte]
├─ Mes repères [reglage_carte]             → un bouton par repère, dans sa couleur ; en poser un ici
├─ Point de départ [reglage_partie]        → y aller ; le mettre ici ; celui d'origine
├─ Lieux du monde [reglage_distances]      → grotte, lac, rivière, forêt de feuillus, pinède, verger, montagne, montagne de sable, crevasse
├─ Un point précis [reglage_mouvements]    = X et Z, par boutons ; → un clic sur la grande carte
└─ Revenir [defaire]                       → d'où je viens, là où je suis tombé, à la surface

Essais et mesures [reglage_images_seconde]
├─ Belle image [reglage_video]             → cacher l'interface, le personnage, la brume
├─ Cacher et montrer [reglage_modes]       = terrain, herbe, lointain, eau, arbres, plantes, rochers, objets, animaux ; → tout remontrer
├─ Effets [reglage_lumiere]                = ciel, brume, ombres, couleurs vives, sol détaillé ; → tout remettre
└─ Mesures [reglage_images_seconde]        = images par seconde, temps d'une image, dessins, triangles, mémoire, zones, limites ; → essai sans limite, copier
```

### Pourquoi chacun mérite la première page

| Dossier | Pourquoi | Ce que le joueur en fait vraiment |
|---|---|---|
| **Retrouver** | reglages-du-joueur.md compte à lui seul 226 réglages et 31 à créer. Sans ce dossier, on ne retrouve rien. | « C'était où, la durée d'une torche ? » ; « qu'est-ce que j'ai changé dans ce monde ? » |
| **Animaux** | Le sujet le plus vivant du jeu, et deux besoins mêlés : agir (appeler, trouver) et régler (attaquer ou non). Rangé sous « monde », personne ne l'y cherche. | Trouver un écureuil sans marcher 10 minutes, calmer un renard fâché, tester une rencontre |
| **Objets** | Demandé dès la première idée du panneau. Aucun « tout réparer » ni « tout vider » trouvé dans le jeu. | Partir équipé en un clic, réparer sa hache, nettoyer un chantier |
| **Aller à** | Les repères existent (64) mais **on ne peut pas y aller**. Le plus gros manque du Créatif dans un monde de 768 m. | Passer de sa maison à la grotte, puis revenir |
| **Essais et mesures** | Le plus faible des cinq, et je le dis : à faire en dernier. Il tient par « Belle image » (aucune touche pour cacher l'interface n'a été trouvée) et parce que presque tout le code existe (diagnostic.gd). | Une capture propre ; savoir ce qui ralentit son PC |

### Écartés de la première page

| Idée | Pourquoi | Où elle va |
|---|---|---|
| Construire | #370 (menu du pinceau, Alt + B) a déjà modes, formes, taille et limite ; #317 (formes) et #215 (constructions) aussi. Deux menus du pinceau se contrediraient. Remplir un volume et annuler un geste : **pas trouvés** dans le code | #370. À rejuger quand « remplir » existera |
| Favoris, Récents, chacun son dossier | Deux cases pour une seule idée, vides au début | Retrouver |
| Tout remettre d'origine | Un bouton qui défait tout n'a pas sa place à côté des dossiers qu'on ouvre toute la journée | Retrouver › Ce que j'ai changé, et un bouton dans chaque dossier |
| Vie, vol, vitesses, pouvoirs | Ils parlent de moi | Réglages du joueur |
| Météo, saisons, repousse | Ils parlent du monde ; #162 (météo), #161 (saisons) | Attributs du monde |
| Sauvegarder, revenir en arrière | #196, #197, #260 (sauvegarde), série 0.1.4 | Paramètres |
| Sons et musiques | Déjà faits | Ouvrir |

## 2. Les 10 préférés

1. **Aller à un repère** : tout existe (liste, couleurs, arrivée sûre), sauf le bouton.
2. **Revenir d'où je viens** : sans lui, on n'ose pas essayer les autres.
3. **Chercher** : devient indispensable dès que Réglages du joueur est rempli.
4. **Ce que j'ai changé** : une seule liste pour tout le panneau, avec le retour à l'origine.
5. **Tout réparer** : un clic, aucun équivalent trouvé.
6. **Un kit complet** : ce que le catalogue ne fait pas (il donne un objet à la fois).
7. **Aller près de l'animal le plus proche d'une espèce** : `go_near` et `nearest_family` existent déjà.
8. **Faire venir celui que je vise** : `call_over` existe déjà.
9. **Cacher l'interface** : très simple, pour de belles images.
10. **Effacer les objets au sol autour** : nettoie un chantier et allège le monde.

« Faire apparaître » n'est **pas** dans la liste : les œufs du Créatif le font déjà. Il apporte seulement le nombre et le mode développeur en Survie.

## 3. Chaque réglage ou action

- **Permission** : tout est « Créatif ou mode développeur » (C/D), sauf Retrouver, ouvert partout ; un résultat réservé y garde son cadenas.
- Une **action** n'a pas de valeur d'origine ; une **valeur** montre toujours « D'origine : … ». Les bornes sont proposées, sauf « dans le code ».
- **Difficulté** : S simple, M moyen, D difficile.
- **Après une action** : on reste dans le panneau pour Objets ; on revient au jeu pour Aller à et Animaux (sinon le monde est en pause et rien ne bouge). Modèle : `open_from_commands` (app.gd), qui ferme puis appelle le monde.

### Retrouver

| Nom | Ce qu'il fait | Aujourd'hui ; bornes | Dans le code | Ailleurs ? | Difficulté et risque |
|---|---|---|---|---|---|
| Chercher | Un mot → les lignes trouvées, avec image et chemin ; un clic ouvre la bonne page sur la bonne ligne | à créer | comparaison déjà faite pour les touches : controls.gd `plain` et `text_matches` (sans accents, morceaux, premières lettres) | Contrôles → Toutes les touches, pour les touches seulement | M. Dépend de la liste des réglages (partie 4) |
| Étoile | Met une ligne dans Mes favoris | à créer ; 24 au plus | à créer | non | S. Un favori ne contourne jamais la règle : vérifier celle de la ligne d'origine |
| Derniers utilisés | Les 8 dernières lignes changées ou actions faites | à créer | à créer | non | S |
| Ce que j'ai changé | Valeur actuelle, valeur d'origine, bouton pour y revenir | à créer | compare chaque ligne à son origine | non | S une fois la liste faite |
| Tout remettre d'origine | Tout le monde ouvert, ou un seul dossier | à créer | idem | non | M. Demander confirmation en disant combien de réglages. Ne touche ni aux objets, ni aux animaux, ni au terrain |

### Animaux

Règles tenues partout : un **céleste** ne peut être ni attaqué ni fâché, donc « soigner » ne le concerne pas ; le **Nekoshi de la graine** n'est ni retiré ni déplacé (`from_seed`, animals.gd 3324) ; aucun petit n'est créé (#366, « jamais forcés »).

| Nom | Ce qu'il fait | Aujourd'hui ; bornes | Dans le code | Ailleurs ? | Difficulté et risque |
|---|---|---|---|---|---|
| Faire apparaître une espèce | Un adulte ou plusieurs, devant moi | – | animals.gd `place_animal` 3402 ; refuse eau et pentes, le piranha veut une eau profonde | œufs du Créatif, un à la fois | S. Dire pourquoi c'est refusé. Nekoshi : grisé s'il vit déjà dans ce monde |
| Combien | Nombre d'un coup | 1 ; 1 à 10 | à créer ; `PLACED_MAX` 200 (181) | non | S. Chaque animal posé est une famille : s'arrêter à 200 |
| À quelle distance | Où ils apparaissent | 6 m ; 3 à 20 | à créer ; place libre : `_arrival_free` (world_animals.gd 513) | non | M. Rat démon : proposer 12 m (il voit à 8 m) |
| Aller près du plus proche | Par espèce | – | `nearest_family` 4374, puis `go_near` (world_animals.gd 474), à 12 m (`ARRIVAL`) | boussoles : elles montrent, sans emmener | M. `nearest_family` donne le **coin** de la famille, pas l'animal ; une famille vide ou battue est à sauter |
| Aller chez Nekoshi | Idem | – | `wake_unique` 3273, puis `go_near` | son œuf, clic droit | S |
| Combien il y en a | Par espèce, et posés | lecture | `animal_count` 4367, `placed_count` 3390 | F3 : `info_text` 4390 | S |
| Le faire venir | Celui que je visais en ouvrant le panneau | – | `aimed_animal_far` (world_animals.gd 12, 25 m), `call_over` (animals.gd 2524) | main tendue, de près | S. Rend faux s'il est fâché, sur un arbre, ou sans chemin : le dire |
| Sa confiance | De 0 à 100 %, **60 % = il accepte** | la sienne ; d'origine : `first_trust` 2447 | `animal.trust`, seuil `ACCEPT` 0,6 (161) | seulement en jouant | M. Noter le changement sous une cause nouvelle (« réglage »), à ajouter à `NOTE_CAUSES` 4242 **et** à la fiche (animal_card.gd) : une cause inconnue est effacée à la lecture. En Survie, à 75 % Nekoshi donne ses cadeaux |
| Le calmer | Il n'est plus fâché | – | `angry`, `charging`, et la liste `_biters` ; à créer | difficulté Paix, pour tous | M |
| Le soigner | Vies pleines | – | `health` = `most_health` ; −1 : l'espèce n'en a pas | non | S |
| Le retirer | Il disparaît | – | `animal_brush_break` (world_animals.gd 621) fait déjà tout, sauf la visée de loin | œuf en main, en Créatif | S. Un animal de la graine retiré **ne revient pas** : confirmation |
| Jusqu'où | Rayon de « ceux qui sont près » | 25 m ; 5 à 50 | à créer | non | S. Seulement les familles éveillées (`near`) |
| Tous : venir, calmer, soigner | Les mêmes actions, en boucle | – | `near` | non | S après les précédentes. Venir : 12 au plus, sinon ils se bousculent |
| Faire revenir les battus | Sans attendre un jour chacun | un par jour de jeu | `_return_one` 2239, `family.beaten` ; à créer sans la règle du jour | non | M |
| Retirer tous ceux que j'ai posés | Bouton | n sur 200 | à créer, avec `family.placed` et `remove_animal` 3462 | non | M. Confirmation. Le Nekoshi posé compte aussi |
| Règles (5 pages) | Attaques, Présence, Confiance, Nekoshi, Travaux | voir attributs-du-monde.md, « Animaux » | idem | idem | idem : rien à réécrire, seulement un autre endroit |

### Objets

| Nom | Ce qu'il fait | Aujourd'hui ; bornes | Dans le code | Ailleurs ? | Difficulté et risque |
|---|---|---|---|---|---|
| Un kit | Plusieurs objets d'un coup | – | modèle : `receive_gift` (world_animals.gd 1022) : ranger, puis le reste au sol | non | M. **Ne pas appeler** `receive_gift` : il remet l'attente du cadeau à zéro et dit « Cadeau de Nekoshi ». En sortir une fonction `give_items` |
| Un objet, combien | Images du catalogue | 1 ; 1 à 99 | inventory.gd `CATEGORIES` 279, `catalog_item` 389, `add` 1503 | catalogue du Créatif (I) | M. Utile surtout en Survie avec le mode développeur. Le reste au sol compte dans les 3000 |
| Réparer l'objet en main | Comme neuf | usure restante | champ « usure » à enlever ; `tool_durability` 1832, `helper_uses` 1857 | non | S |
| Réparer tout ce que je porte | Outils, éclats, navette, archet, épieu | – | `carried_places` 1493 | non | S. Sacs **au sol** : pas touchés |
| Réparer mes sacs | Solidité à 100, un sac cassé redevient un sac | 100 | « solidite » 1183 ; « sac_casse » | non | M. Un sac cassé est un autre objet, dans une case : le remettre porté ou l'y laisser |
| Remplir mes feux et torches | Durée pleine | 10 min (forte : 5) | « brule », « servi » ; fire.gd | non | S. Les laisser éteints |
| Vider mains, poches, sacs, grille, tout | Les objets disparaissent | – | `remove` 1458, `take_off_bag` 1150 | D + E : l'objet en main, en Créatif | S. « Reprendre » plutôt qu'une confirmation (question 4) |
| Tout poser au sol | Rien n'est perdu | – | world_survival.gd `drop_all_items` 515 : **existe déjà** | à la mort | S |
| Reprendre | Rend ce qu'on vient de vider ou d'effacer | à créer | une copie gardée en mémoire | non | M. Jusqu'à la fermeture du monde ; ne va dans aucun fichier |
| Jusqu'où (au sol) | Rayon des deux lignes suivantes | 10 m ; 2 à 50 | à créer | non | S |
| Ramasser autour | Tout ce qui tient | – | à créer, avec `add` | R : un par un | M. Doublon évité : « R ramasse aussi autour » reste un **réglage** du joueur |
| Effacer autour | Ils disparaissent | – | ground_items.gd ; modèle en un seul passage : `remove_columns_seeds` 257 | non | M. `remove` 281 renumérote tout à chaque objet : lent pour 3000. Laisser les objets **de la graine** (« graine ») : les prendre s'enregistre pour toujours |
| Effacer tout ce que j'ai laissé | Dans tout le monde | n sur 3000 | idem | non | M. Confirmation, en disant le nombre. Un sac au sol part avec son contenu |
| Limites : objets, tas de feuilles | Au plus | 3000 et 600 ; 500 à 3000, 0 à 600 | `MAX_ITEMS` 23, `MAX_LEAF_PILES` 51 | non | M. Baisser **supprime** : dire combien. Jamais plus haut : performance |

Kits proposés, avec des objets qui existent :
- **Premiers outils** : hache_pierre, pioche_pierre, sac_filet.
- **Feu** : archet, 4 torches, feu_camp (il se porte à la main : au sol si elle est prise).
- **Repas** : pommes, noisettes décortiquées, viande_rat_demon_cuite.
- **Chasse** : epieu, gourdin.
- **Voyage** : 2 orbe_retour, detecteur_animaux, torche_forte.
- **Jardin** : plante_ortie, plante_lin, plante_herbe, gazon.

### Aller à

Une seule fonction à créer, `arrive_at(x, z)`, sert à tout le dossier : la place libre la plus proche (`_arrival_free` 513, `_arrival_ground` 510), puis `_build_around_now` (world.gd 756). `go_near` arrive exprès à **12 m** : bon pour un animal, pas pour un repère.

| Nom | Ce qu'il fait | Aujourd'hui ; bornes | Dans le code | Ailleurs ? | Difficulté et risque |
|---|---|---|---|---|---|
| Mes repères | Y aller | 64 au plus | world_map.gd `waypoints` | la carte les montre, sans y emmener | M. Un repère n'a que X et Z : dans une grotte, on arrive **au-dessus**. À dire |
| Poser un repère ici | Comme M + R | – | world_base.gd `add_waypoint_here` 251 | M + R | S. Renommer et effacer restent sur la carte |
| Aller au départ | – | – | `_go_to_start` 742 | H et menu Échap, en Créatif | S. `go_home` 785 refuse en Survie : appeler `_go_to_start` pour le mode développeur |
| Mettre le départ ici, celui d'origine | Aussi après la mort et avec l'orbe | X 0, Z 0 | `spawn_position` 663 | non | M. Toujours recalculer la hauteur (trou, eau, construction : #427) |
| Grotte | L'entrée la plus proche | – | smooth_terrain.gd `cave_entrances` 532 | non | S. Vide avant la génération 14 : cacher la case |
| Lac, rivière | Au bord, jamais dedans | – | `all_lakes` 1465, `rivers` 2319 ; modèle : diagnostic.gd `spot_target` 300 | non | S |
| Feuillus, pinède, verger | Le centre de la plus proche | – | `forests` 3179 (`kind` 0, 1, 2) | non | S |
| Montagne, montagne de sable | Le sommet, sinon le pied | – | `_all_mountains` 2088 (« sand ») | non | M. Pente : place libre rare au sommet. Désert lui-même : **pas de liste trouvée** (`is_desert` 223 ne répond que point par point) |
| Crevasse | Le bord | – | `_crevasse_zones`, `in_crevasse` 737 | non | M. Privé : ajouter une petite fonction qui rend les places |
| Un autre du même genre | Le suivant, en s'éloignant | – | trier par distance | non | S |
| X et Z | Boutons ± 1, ± 10, ± 100 m | là où je suis ; ± 380 m | à créer ; monde de ± 384 m | non | S. Anciens mondes plus petits : lire `half_zones` |
| Un clic sur la grande carte | Y aller | – | big_map_ui.gd : seul le clic gauche sert (180) | non | M. Clic droit → « Y aller ». Le plus agréable, à faire juste après |
| D'où je viens | Annule le dernier voyage ; encore un clic : on repart | à créer | position et regard gardés avant chaque voyage | non | S. En mémoire seulement |
| Là où je suis tombé | Retrouver ses objets | à créer (place **pas gardée** aujourd'hui) | world_survival.gd, avant `drop_all_items` | non | S |
| À la surface | Sortir d'un trou ou d'une grotte | – | `column_top` 299 | non | S |

Risque commun : arriver loin fait construire 3 × 3 colonnes d'un coup, donc un court gel, plus long sur le Web (**pas mesuré**).
#263 (repères visibles dans le monde, et objet pour en poser en Survie) reste à part : ici, seulement y aller.

### Essais et mesures

Rien ne s'enregistre : tout revient à l'origine en quittant le monde.

| Nom | Ce qu'il fait | Aujourd'hui ; bornes | Dans le code | Ailleurs ? | Difficulté et risque |
|---|---|---|---|---|---|
| Cacher l'interface | Écran vide pour une capture | montrée | diagnostic.gd `show_sort(« interface »)` 61, ou world.gd `_set_hud_visible` 2147 | pas trouvé | S. Garder un moyen évident de la remettre (Échap). L'inventaire la remontre déjà en se fermant |
| Cacher le personnage | Vue de dos sans lui | montré | `show_sort(« joueur »)` | F2 change la vue | S |
| 9 sortes de choses | Oui ou non, chacune | toutes montrées | `SORTS` 8 | console du Web | M. `show_sort` ne cache que ce qui est **déjà** construit : en marchant, le reste réapparaît. À refaire deux fois par seconde |
| 5 effets | Ciel, brume, ombres, couleurs, sol | tous | `EFFECTS` 9, `set_effect` 83 | en partie : Vidéo | S. Les 13 `VARIANTS` restent aux outils : illisibles pour un joueur |
| Tout remontrer | – | – | `restore_all` 278 | non | S. **À appeler aussi en quittant le monde** : aucun appel n'a été trouvé en partie, et ses listes sont partagées entre les mondes |
| Images par seconde, sans limite | Le vrai maximum du PC | limite réglée | scripts/menus/fps_trial.gd `start` 46, `stop` 56 | **Vidéo → Tester** (#426) | S : même fonction. Pas sur le Web |
| Mesures en direct | Temps d'une image, dessins, triangles, zones | lecture | web_diagnostic.gd `_process` ; world.gd `zones_text` 2058 | F3, en partie | S. À montrer **en jeu**, pas dans le panneau : en pause, les chiffres ne veulent rien dire |
| Mémoire | Ce que prend le jeu | lecture | `Performance.MEMORY_STATIC` | non | M. De mémoire, Godot ne la donne pas dans les versions exportées : **à vérifier** ; sinon montrer celle de la carte graphique |
| Limites du monde | Terrain sculpté, objets au sol, animaux posés, repères | n sur 20 000, 3000, 200, 64 | `MAX_CHANGES` (smooth_terrain.gd 43), etc. | non | S. **Vraiment utile** : aujourd'hui on découvre la limite en la touchant |
| Copier le rapport | Pour l'envoyer | – | app_keyboard.gd `copy_check_report` (PC et Web) | clavier | S. Ni nom de monde, ni nom de session dedans |

## 4. Où garder les valeurs, et ce qui manque pour bien retrouver

| Quoi | Où |
|---|---|
| Favoris, derniers utilisés | user://parametres/menus.json : ils suivent le joueur, pas le monde |
| Règles des animaux, limites au sol, point de départ | le dictionnaire de règles **du monde** prévu par attributs-du-monde.md (monde.json, seulement ce qui a changé) |
| Confiance, objets, repères | où ils sont déjà : animaux.bin, joueur.json, objets.json |
| Combien, jusqu'où, D'où je viens, Reprendre, tout Essais et mesures | en mémoire, le temps de la partie |

### Ce qui manque pour chercher ou retrouver

Le vrai manque : **le panneau connaît ses pages, pas les réglages qui sont dedans** (`pages()` donne nom, image, règle et `build`). Sans cela, ni recherche, ni favoris, ni « ce que j'ai changé ».

1. **Une seule forme de ligne pour tout le panneau**, écrite avant tout le reste : clé, nom, image, **mots voisins**, page, règle, genre (nombre, choix, oui ou non, action), unité, bornes, origine, lire, écrire. Attention : attributs-du-monde.md propose world_rules.gd et command_rules.gd, reglages-du-joueur.md propose player_rules.gd et sa propre ligne. **Une forme et une page communes**, deux listes de données ; sinon il faudra tout reprendre pour chercher.
2. **Des mots voisins** : « nuit » trouve l'heure, « voyager » trouve Aller à, « casser » trouve creuser.
3. **Ouvrir une page sur une ligne** : `open_folder(id, ligne)`, qui fait défiler et éclaire la ligne. La flèche ramène à la recherche, pas au dossier du dessus.
4. **Une pastille** sur chaque dossier qui contient un changement, avec le nombre.
5. **Revenir où l'on était** : le panneau est recréé à chaque ouverture (app.gd, `open_commands`) et repart de la première page. Garder le dernier dossier dans app.gd, le temps de la partie.
6. **Des clés qui ne changent pas** : un favori suit la clé, pas le nom. Clé inconnue : ignorée, sans message.
7. **Un nom = un endroit** : aujourd'hui « Se déplacer », « Feu », « Objets à la mort » ou « Repousse » se retrouvent dans plusieurs fichiers (partie 7).
8. **Images à faire dans Blender** : loupe, étoile vide, flèche « d'origine », corbeille. En attendant : la loupe dessinée par le code (`FindButton`, crafting_ui.gd), reglage_qualite et defaire.

## 5. Lots de travail

**Lot 0, seul, avant tout** : la forme de ligne commune et la page qui la dessine. C'est **le même** que le lot A d'attributs-du-monde.md et le lot 0 de reglages-du-joueur.md : un seul agent pour les trois.

Puis en même temps, un agent chacun :

| Lot | Contenu | Fichiers | Effort |
|---|---|---|---|
| 1 | Aller à | nouveaux folder_travel.gd et scripts/world/world_places.gd ; world.gd, world_survival.gd (place de la mort), smooth_terrain.gd (crevasses) | élevé |
| 2 | Objets | nouveau folder_items.gd ; world_items.gd (`give_items`), inventory.gd (réparer), ground_items.gd | moyen |
| 3 | Animaux : actions | nouveau folder_animals.gd ; animals.gd, world_animals.gd, animal_card.gd | élevé |
| 4 | Essais et mesures | nouveau folder_tests.gd ; diagnostic.gd | faible |
| 5 | Retrouver | nouveau folder_find.gd ; command_panel.gd, app.gd, user_settings.gd | élevé |

- **command_panel.gd** : une ligne par dossier dans `FILES`. Le lot 0 les pose toutes d'un coup, avec cinq fichiers vides (donc cachés) : plus personne n'y touche ensuite, sauf le lot 5.
- **Mêmes fichiers que d'autres lots** : animals.gd (règles des animaux), world_survival.gd et smooth_terrain.gd (dangers, chutes de terre), inventory.gd (porter, usure). Ne pas les lancer en même temps.
- `receive_gift` (lot 3) appelle `give_items` (lot 2) : lot 2 d'abord, ou garder l'ancien chemin en attendant.
- **Tests** : un fichier par dossier, au lieu de grossir tests/commandes_test.gd que tout le monde toucherait. Voisins à relancer : animaux, inventory, carte, monde_parties, licences.
- **Ordre conseillé** : lot 0, puis **1 et 2** (le plus utile, le moins risqué), puis 3, puis **5 avant que Réglages du joueur soit plein**, et 4 en dernier.

## 6. Questions pour l'utilisateur

1. **La première page à 8 dossiers** (Retrouver, Attributs du monde, Réglages du joueur, Animaux, Objets, Aller à, Essais et mesures, Ouvrir) : d'accord ? *Conseil : oui, et plus jamais un neuvième ; un nouveau sujet entre dans un dossier existant.*
2. **Animaux : un seul dossier pour agir et pour régler** (apparaître, appeler, **et** s'ils attaquent ou non) ? *Conseil : oui. « Attributs du monde » passe alors de 10 à 7 sous-dossiers.*
3. **Un champ où écrire, dans « Chercher » ?** Le panneau était voulu sans rien à taper. *Conseil : oui, là seulement ; tout reste accessible en cliquant.*
4. **Vider ou effacer : demander avant, ou pouvoir reprendre après ?** *Conseil : un bouton « Reprendre », et une confirmation seulement pour « tout le monde ».*
5. **Aller à un lieu jamais exploré** (grotte, montagne…) : permis ? *Conseil : oui, puisque c'est réservé au Créatif et au mode développeur.*

## 7. Mieux dans un autre premier dossier

### Doublons entre les quatre fichiers, et où je les mettrais

| Sujet | Trouvé dans | Une seule place conseillée |
|---|---|---|
| Animaux (5 pages de règles) | Attributs du monde | **Animaux › Règles** |
| Lieux, point de départ, point de retour | Attributs du monde, Réglages du joueur, Ouvrir (partie 7) | **Aller à** |
| Se donner, objets au sol, limites | Attributs du monde | **Objets** |
| Mes changements, tout remettre d'origine | Réglages du joueur, et ici | **Retrouver** ; dans chaque dossier, seulement son bouton |
| Dégâts de chute, ortie, feu | Attributs du monde **et** Réglages du joueur | **Réglages du joueur** : c'est moi qui les reçois. Dégâts des animaux : Animaux › Règles |
| Durée et lumière des feux et torches | Attributs du monde **et** Réglages du joueur | **Attributs du monde** : ils brûlent aussi sans moi. Temps pour **allumer** : joueur |
| Objets à la mort, difficulté | Attributs du monde **et** Réglages du joueur | **Attributs du monde › Partie** (même réglage que Paramètres → Monde) |
| Repousse des plantes | Attributs du monde **et** Réglages du joueur | **Attributs du monde › Nature** |
| Changer de vue (F2) | Ouvrir (partie 7) | **Réglages du joueur › Se déplacer › Vue** |

« Attributs du monde » garde alors 7 sous-dossiers : Temps, Règles du monde, Nature, Terrain et eau, Ciel et lumière, Feux et torches, Sons du monde.

### De mes propres idées

- **Me soigner, invincible, rien ne s'use, porter sans limite** : Réglages du joueur › Pouvoirs, déjà écrits.
- **R ramasse aussi autour** : réglage du joueur ; ici, seulement l'action.
- **Fiche de l'animal visé, détails de l'objet en main** : Ouvrir. On y regarde ; dans Animaux et Objets, on agit.
- **Distances et nombre d'animaux dessinés** : restent dans Paramètres → Vidéo.
- **Remplir, copier, annuler un geste de terrain** : #370 (menu du pinceau).
- **Copier un monde** oublie des réglages : #431. Point de départ et règles des animaux en dépendent aussi.
