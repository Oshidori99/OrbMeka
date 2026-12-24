# Attributs du monde : dossiers et réglages possibles

Lecture seule du code, le 24.12.2026. Rien n'a été lancé ni testé. Les lignes viennent du code de 14 h 35 : d'autres agents y travaillaient, donc se fier d'abord au **nom** cité, puis à la ligne.

## 1. L'arbre

Entre crochets : l'image de assets/ui/menus. 10 dossiers, 27 pages, plus 2 pages pour plus tard.

```
Attributs du monde [reglage_monde]
├─ Temps [reglage_jour_nuit]
│  ├─ Heure et jour [reglage_jour_nuit]        existe déjà (0.1.2.3)
│  ├─ Journées [reglage_vitesses]              durée d'une journée, heure figée, lever, coucher
│  └─ Lune [reglage_lumiere]                   cycle, lune de ce soir
├─ Règles du monde [reglage_partie]
│  ├─ Partie [reglage_modes]                   mode, difficulté, objets à la mort, rattraper le temps
│  ├─ Dangers [reglage_survie]                 dégâts, cause par cause
│  └─ Permis ou non [casser_objets]            creuser, poser, couper, cueillir, allumer
├─ Animaux [reglage_animaux]
│  ├─ Attaques [boussole_rat_demon]            qui attaque, de quelle distance, à combien
│  ├─ Présence [boussole_renard]               quelles espèces, retour des battus, animaux posés
│  ├─ Confiance [boussole_ecureuil]            vitesse, rancune, oubli
│  ├─ Nekoshi [boussole_brioche]               cadeaux, tapes avant l'éclair
│  └─ Travaux [boussole_pic]                   loges, nids, cachettes
├─ Nature [reglage_herbe_ombres]
│  ├─ Repousse [arracher]                      plantes, fruits, arbres, herbe
│  ├─ Arbres [ecorcer]                         chute, glissade, feuilles
│  └─ Oiseaux et grillons [boussole_pic]       combien
├─ Terrain et eau [reglage_blocs]
│  ├─ Chutes de terre [creuser]                terre et sable qui tombent ou non
│  ├─ Eau [reglage_mouvements]                 eau qui coule, courant
│  └─ Fiche du monde [infos_jeu]               graine, génération, limites (à lire seulement)
├─ Ciel et lumière [reglage_lumiere]
│  ├─ Nuit et grottes [torche_allumee]         clarté de la lune, noir des grottes
│  ├─ Soleil et lune [reglage_vue]             taille, hauteur
│  ├─ Météo                                    plus tard, #162 (météo) : caché tant que c'est vide
│  └─ Saisons                                  plus tard, #161 (saisons) : caché tant que c'est vide
├─ Feux et torches [feu]
│  ├─ Feux de camp [feu_camp_eteint]           durée, lumière
│  └─ Torches [torche]                         durée, lumière
├─ Sons du monde [reglage_son]
│  ├─ Animaux et nuit [boussole_ecureuil]      chants, chouette, grillons
│  └─ Musique et grottes [reglage_son]         silences, gouttes
├─ Lieux [reglage_carte]
│  ├─ Aller à [reglage_courir]                 départ, repère, coordonnées, chez Nekoshi
│  └─ Point de départ [reglage_distances]      le voir, le mettre ici, celui d'origine
└─ Objets [reglage_inventaire]
   ├─ Se donner [recuperer_materiaux]          n'importe quel objet, combien
   └─ Au sol [poche]                           limite, tout enlever
```

- « Règles du monde » est le nom déjà choisi dans #199 (panneau de commandes) : je le garde.
- **Images absentes** : pas de lune, d'eau, de soleil, de météo ni d'arbre. J'ai mis la plus proche ; 5 images Blender seraient mieux.
- command_panel.gd sait déjà montrer ces 3 niveaux et cache un dossier vide. **Piège** : une entrée avec `build` montre sa page, jamais ses enfants. « Temps », page aujourd'hui, doit perdre son `build` et devenir « Temps › Heure et jour ».

## 2. Les 10 réglages préférés

1. **Durée d'une journée** : le plus demandé après l'heure ; le code accepte déjà 6 à 120 min.
2. **Figer l'heure** : garder un coucher de soleil ou une nuit pour construire. Aujourd'hui, seul « Toujours le jour » existe.
3. **Dégâts par cause** : chute, arbre, ortie, feu, animaux. Un seul endroit du code à toucher (`hurt`).
4. **Les hostiles attaquent** : explorer en paix sans changer toute la difficulté.
5. **Terre et sable qui tombent** : creuser et construire librement.
6. **Repousse** : fruits et plantes sauvages ne reviennent jamais aujourd'hui.
7. **Aller à un repère ou au départ** : les repères et l'arrivée sûre existent déjà.
8. **Mettre le point de départ ici** : le départ est fixé à X 0, Z 0.
9. **Se donner un objet** : demandé dès la première idée du panneau.
10. **Lune de ce soir** : voir une pleine lune sans attendre ni changer le jour.

## 3. Tous les réglages

**Pour tous** : règle « Créatif ou mode développeur » (C/D), car le dossier entier est réservé (`FOLDER.rule` = BUILDER, et `can_open` vérifie chaque étage). Quand un réglage est permis partout **ailleurs**, c'est écrit. Chaque ligne montre : maintenant, voulu, **« D'origine : … » toujours écrit**, et un bouton par défaut.
**Difficulté** : S simple, M moyen, D difficile. « × » : multiplicateur, d'origine × 1. Les bornes sont des propositions, sauf « dans le code ».

### Temps

| Réglage | Ce qu'il fait | Aujourd'hui ; bornes | Dans le code | Ailleurs ? | Difficulté et risque |
|---|---|---|---|---|---|
| Heure, jour | Change l'horloge | origine gardée ; jour 1 à 9999 | world_base.gd `set_clock` 382, `set_day` 390, `reset_time` 397 | non | fait |
| Durée d'une journée | Temps réel d'un jour complet | 24 min ; 6 à 120 (dans le code) | `day_minutes` 996, bornes dans `set_world_time_options` 1020 | **Monde → Jour et nuit** (12, 24, 48), permis partout | S. Ajouter les choix dans `TIME_OPTIONS`, sinon `set_time_option` refuse. Risque : jour_nuit_test |
| Jour et nuit | Cycle, ou toujours le jour | cycle | `day_cycle` 995 | **Monde → Jour et nuit**, permis partout | S : mêmes fonctions |
| Figer l'heure | Arrête l'horloge à l'heure choisie | non | à créer ; modèle : le gel de « Toujours le jour » (`_leave_frozen`) | non | M. Le temps d'origine doit continuer pour les animaux |
| Lever, coucher | Nuits plus courtes ou plus longues | 6 h 30 et 22 h ; à ± 3 h | day_night.gd `SUNRISE` 11, `SUNSET` 12 | non | D. Constantes lues partout (ciel, animaux, chants). À faire avec #161 (saisons) |
| Cycle de la lune | Jours entre deux pleines lunes | 28 ; 2 à 60 (dans le code) | `moon_days` 997 | **Monde → Jour et nuit** (28, 8), permis partout | S. La lune saute quand on le change (déjà le cas) |
| Lune de ce soir | Choisit la phase | calculée du jour ; 8 phases | à créer : un décalage dans `moon_phase` (day_night.gd 155), lu en deux endroits (world_base.gd 1030 et 1174) | non | S. Changer le jour change aussi la lune : le dire |

Calendriers, année, décalage horaire : dans #430, pas repris ici.

### Règles du monde

| Réglage | Ce qu'il fait | Aujourd'hui ; bornes | Dans le code | Ailleurs ? | Difficulté et risque |
|---|---|---|---|---|---|
| Mode de jeu | Survie ou Créatif | selon le monde | settings_world.gd `set_world_game_mode` 85 | **Monde → Partie**, permis partout | S. En passant en Survie sans mode développeur, le panneau se verrouille : le dire avant |
| Difficulté | Céleste, Paix, Facile, Moyen, Difficile | Moyen | world_animals.gd `set_world_difficulty` 98 ; dégâts × 0 / 0,5 / 0,5 / 1 / 1,5 (ligne 93) | **Monde → Partie**, permis partout | S : même fonction |
| Objets à la mort | Tombent ou gardés | tombent | world_survival.gd `death_items` 467 ; `set_world_death_items` 74 | **Monde → Partie**, permis partout | S : même fonction |
| Rattraper le temps | Les animaux ont vécu en notre absence | oui | world_animals.gd `set_world_catch_up` 78 | **Monde → Partie**, permis partout | S : même fonction |
| Dégâts de chute | × des dégâts, 0 = aucun | × 1 ; 0 à 3 | cause « chute », `_on_landed` 404 | non | S : filtre dans `hurt()` 419 |
| Dégâts des arbres et branches | × | × 1 ; 0 à 3 | cause « arbre », world_trees.gd 963 et 1682 | non | S : même filtre |
| Dégâts des orties | × | × 1 ; 0 à 3 | cause « ortie » (4 appels) | non | S |
| Dégâts du feu | × | × 1 ; 0 à 3 | cause « feu », `_step_campfire` 650 (feu 3 points, torche 1) | non | S |
| Gros bois à mains nues | × | × 1 ; 0 à 3 | cause « mains », world_trees.gd `hand_pain` 443 | non | S |
| Dégâts des animaux | × | × 1 ; 0 à 3 | cause = l'espèce, world_animals.gd 302 | non | S. S'ajoute à la difficulté : montrer le total |
| Permis : creuser | Oui ou non | oui | world_terrain.gd `sculpt` 1529 et `dig_plan` 1414 | non | M : plusieurs chemins (clic, maintenu, pioche) |
| Permis : poser et construire | Oui ou non | oui | `sculpt` (add), `flatten`, `smooth`, `put_down_held` | non | M |
| Permis : couper les arbres | Oui ou non | oui | world_trees.gd `_step_chop_parts` 398, `_step_chop_ground` 476 | non | M |
| Permis : cueillir et arracher | Oui ou non | oui | world_items.gd `harvest` 1102 | non | S |
| Permis : allumer un feu | Oui ou non | oui | world_survival.gd, usages « allumer », vers 1080 | non | M |
| Permis : retour au départ en Survie | Touche H aussi en Survie | non | world.gd `go_home` 785 | non | S. Rend l'orbe de retour moins utile |

- Les dangers ne comptent **qu'en Survie** : `hurt()` ne fait rien en Créatif.
- L'éclair de Nekoshi céleste passe à part (`exact`) : je ne propose pas de le couper, la difficulté s'en charge.
- La noisette avec sa coque enlève 2 points sans passer par `hurt()` (vers 947) : dossier du joueur.

### Animaux

| Réglage | Ce qu'il fait | Aujourd'hui ; bornes | Dans le code | Ailleurs ? | Difficulté et risque |
|---|---|---|---|---|---|
| Les hostiles attaquent | Oui ou non | oui en Survie | animals.gd `peaceful` 2000, lu dans `observer_vulnerable` 697 | en partie : difficulté Paix ou Céleste | M. `peaceful` calme aussi les neutres : séparer les deux |
| Les neutres ripostent | Oui ou non | oui | idem | idem | M |
| Distance de vue des hostiles | × | rat démon 8 m, 5 accroupi, 3 endormi ; piranha 9 m ; × 0,25 à 2 | `sight_of` 2009 | non | S. Risque : animaux_test |
| Poursuite | × de la distance d'abandon | rat 25 m, piranha 30 m ; × 0,25 à 2 | `_think` 1067, `chase` | non | S |
| Combien mordent à la fois | Nombre au plus | 3 (Facile 2, Difficile 4) ; 1 à 8 | `max_biters` 1996 | par la difficulté | S. D'origine = celui de la difficulté |
| Espèces présentes | Coche chaque espèce | toutes | à créer : un masque dans `_update_levels` 715 | non | M. Nekoshi jamais coché : il est unique. Voir la règle dessous |
| Nombre d'animaux | Moins de familles éveillées | 100 % ; 0 à 100 | à créer : le même masque | non | M. **Jamais plus de 100 %** |
| Retour des battus | Jours avant qu'un battu revienne | 1 par jour de jeu ; 0 (jamais) à 10 | `_return_one` 2239 | non | S. Suit les jours d'origine |
| Animaux posés au plus | Limite du Créatif | 200 ; 0 à 200 | `PLACED_MAX` 181, lu aussi à la lecture du monde (4175) | non | S. Au-dessus de 200 : lent. Baisser ne doit rien effacer |
| Enlever les animaux posés | Bouton | sans valeur | à créer, modèle `remove_animal` | non | M. Sans retour : demander confirmation |
| Vitesse de la confiance | × | repas + 0,08 (premier 0,15) ; × 0,25 à 5 | `FEED_TRUST` 167, 2565 | non | S |
| Rancune oubliée | Temps | 900 s ; 0 à 3600 | `GRUDGE_FORGET` 199, 2681 | non | S |
| Coups oubliés | Temps entre deux coups comptés | 300 s ; 0 à 3600 | `HITS_FORGET` 200, 2705 | non | S |
| Attente entre deux cadeaux | Heures réelles | 12 h ; 0 à 48 | world_animals.gd `GIFT_EVERY` 961, `gift_ready` 969 | non | S. En Survie, donne beaucoup d'objets |
| Objets par cadeau | Au plus | 50 ; 1 à 99 | `GIFT_MAX` 962 | non | S |
| Tapes avant l'éclair | Nombre | 3 (4 s'il a confiance) ; 1 à 10 | `CELESTE_TAPS` 889, 890 | non | S. Ne permet jamais de blesser un céleste |
| Loge du pic | Jours pour la creuser | 3 ; 0,5 à 10 | animals.gd `LOGE_DAYS` 3501 | non | M. Le progrès est recalculé : une loge finie pourrait redevenir en cours |
| Nid d'écureuil | Jours pour le faire | 2 ; 0,5 à 10 | `NEST_DAYS` 3502 | non | M : idem |
| Cachettes de noisettes | Nombre gardé | 6 ; 0 à 12 | `CACHE_KEEP` 3508 | non | M |

**Règles tenues** : les familles sont tirées de la graine et de la version d'apparition, donc jamais retirées au sort dans un monde existant. Présence et nombre **cachent** des familles, qui restent enregistrées et reviennent telles quelles. Aucun réglage ne permet d'attaquer un céleste ni de le faire manger.

### Nature

| Réglage | Ce qu'il fait | Aujourd'hui ; bornes | Dans le code | Ailleurs ? | Difficulté et risque |
|---|---|---|---|---|---|
| Repousse des plantes plantées | Temps | 600 s de jeu ; 10 s à 24 h, ou jamais | world_items.gd `PLANT_REGROW_SECONDS` 1152, world_rocks.gd `_step_regrow` 146 | non | S |
| Repousse des plantes sauvages | Oui ou non, et temps | jamais | à créer (rien trouvé) : il faut noter **quand** elle a été cueillie | non | M. objets.json un peu plus gros |
| Repousse des fruits | idem | jamais (`picked_fruits`, world_rocks.gd 536) | à créer | non | M : idem |
| Repousse des arbres coupés | idem | jamais (`cut_trees`) | à créer | non | D. Une construction peut être sur la souche |
| Repousse de l'herbe | idem | pas trouvée | à créer | non | D |
| Durée de chute d'un arbre | Temps | 1,6 s ; 0,5 à 5 | world_trees.gd `TREE_FALL_SECONDS` 12 | non | S. Son et dégâts à la fin : à vérifier |
| Pente où un tronc glisse | Degrés | 25° ; 10 à 90 (jamais) | `SLIDE_DEGREES` 1696 | non | S. Risque : gravite_test |
| Feuilles qui tombent | Nombre | 36 ; 0 à 100 | `FALLING_LEAVES` 1631 | non | S. Seulement joli ; performance sur le Web |
| Oiseaux | Combien à la fois | 10 (Web 6) ; 0 à 10 | nature_life.gd `BIRDS_MAX` 22, `_wanted_birds` 185 | non | S. Au-dessus de 10 : refaire la série (ligne 92) |
| Grillons | Combien à la fois | 8 ; 0 à 8 | `CRICKETS_MAX` 37, ligne 361 | non | S : idem |

### Terrain et eau

| Réglage | Ce qu'il fait | Aujourd'hui ; bornes | Dans le code | Ailleurs ? | Difficulté et risque |
|---|---|---|---|---|---|
| Terre et sable tombent | Oui ou non | oui | smooth_terrain.gd `wake` 948 et `dug` 969 ; world_terrain.gd `_settle_terrain` 1827 | non | M. Ne pas seulement arrêter `_settle_terrain` : `unstable` se remplirait et tout tomberait en rallumant, et la sauvegarde Web attend qu'il soit vide (world.gd 1004). Ne rien marquer à la place |
| Vitesse des grosses chutes | Temps entre deux crans | 0,15 s ; 0,05 à 1 | `FALL_SECONDS` 1812 | non | S |
| Plafond de terre qui tient | Distance d'un mur | 1 m ; 0,5 à 3 | smooth_terrain.gd `CEILING_REACH` 954 | non | D. Règle de CLAUDE.md (1 m) et gravite_test |
| L'eau coule | Oui ou non | oui | world_terrain.gd `_update_water` 701 | non | S. L'eau reste où elle est ; repart en rallumant |
| Courant des rivières | × | 1,2 m/s ; × 0 à 3 | `RIVER_CURRENT` 757, `water_current` 759 | non | S. À accorder avec #321 et #248 (courant des rivières) |
| Vitesse dessinée de la rivière | Suit le courant | 1,4 | shaders/river.gdshader, `speed` ligne 9 | non | S : pas un réglage à part |
| Fiche du monde | Graine, génération, taille, hauteur de construction (25 m) | lecture seule | world.gd `get_world_info_text` 2039, world_base.gd `MAX_BUILD_HEIGHT` 37 | Informations du monde | S. **Jamais modifiable** : la génération d'un monde existant ne change pas |

### Ciel et lumière

| Réglage | Ce qu'il fait | Aujourd'hui ; bornes | Dans le code | Ailleurs ? | Difficulté et risque |
|---|---|---|---|---|---|
| Clarté de la pleine lune | × | 0,18 ; × 0 à 3 | day_night.gd `NIGHT_SUN_FULL` 26, lu ligne 119 | proche de Vidéo → Lumière (`night_light`), mais autre chose : ici le monde, là-bas l'écran | M |
| Noir des grottes | Lumière restante | 0,02 ; 0 à 0,5 | world_base.gd `CAVE_LIGHT` 1008, lu ligne 1096 | idem | S |
| S'habituer au noir | Temps | 5,5 s ; 0 à 15 | `CAVE_DARKEN_SECONDS` 1075 | non | S |
| Taille de la lune | × | 34 m à 700 m de distance ; × 0,5 à 4 | `MOON_SIZE` 1101 | non | S |
| Taille du soleil | × | 1,5° ; × 0,5 à 4 | `SUN_DISC_ANGLE` 1140 | non | M. Lu aussi par les reflets (480, 1156) |
| Hauteur du soleil à midi | Degrés | 62° ; 20 à 85 | day_night.gd `SUN_TOP` 14 | non | M. Ombres plus longues ; à garder pour #161 (saisons) |
| Vent dans l'herbe | × | 0,06 ; × 0 à 4 | shaders/grass_blades.gdshader, `wind_strength` ligne 6 (aucun script ne la règle) | non | S. À ranger dans Météo avec #162 |
| Pluie, neige, nuages | | pas trouvés | à créer avec #162 (météo) | non | D |

### Feux et torches

| Réglage | Ce qu'il fait | Aujourd'hui ; bornes | Dans le code | Ailleurs ? | Difficulté et risque |
|---|---|---|---|---|---|
| Ils brûlent sans s'éteindre | Oui ou non | non | world_survival.gd `_update_fire` 1304 (`minutes` = 0) | non | S. Garder l'extinction d'une torche rangée |
| Durée des torches | × | 10 min réelles, forte 5 ; × 0,25 à 10 | fire.gd `TORCH_MINUTES` 10 | non ; #312 (torches plus solides), #274 (durées) | S : ralentir `minutes`, sans toucher aux objets |
| Durée des feux de camp | × | 2 min à l'allumage, 24 au plus ; × 0,25 à 10 | crafting_rules.gd `FIRE_START` 777, fire.gd `FIRE_MAX` 21 | non ; #274 | S : idem |
| Lumière d'un feu | × | 14 m ; × 0,5 à 2 | fire.gd `FIRE_RANGE` 14 | non | S. Performance : ombres |
| Lumière des torches | × | 8 m, forte 16 ; × 0,5 à 2 | `TORCH_RANGE` 11 | non | S : idem |
| Les rats démons craignent le feu | Distance | 4 m ; 0 à 12 | animals.gd `FIRE_FEAR` 1781 | non | S. Risque : feu_rats_test |

`FIRE_START` existe **deux fois** (fire.gd 17 et crafting_rules.gd 777), et seule la seconde sert : à réunir.

### Sons du monde

Les volumes restent dans Paramètres → Son. Ici, seulement « à quelle fréquence ».

| Réglage | Ce qu'il fait | Aujourd'hui ; bornes | Dans le code | Ailleurs ? | Difficulté et risque |
|---|---|---|---|---|---|
| Chants d'oiseaux | × | 1,5 à 4 s le matin, 4 à 10 s le jour ; × 0 à 3 | nature_life.gd 40, 41, lu 406 | non | S |
| Chouette | × | 14 à 38 s ; × 0 à 3 | `OWL_EVERY` 42, lu 413 | non | S |
| Rossignol | × | 35 à 110 s ; × 0 à 3 | `NIGHTINGALE_EVERY` 43 | non | S |
| Silence entre deux musiques | Temps | 60 à 120 s ; 0 à 600 | game_music.gd `PAUSE` 17, lu 159 | non | S. Lecteur partagé avec l'accueil : le remettre en quittant |
| Musique selon le lieu | Oui ou non | oui | world_survival.gd `music_moment` 204 | non | S |
| Gouttes des grottes | × | 1,8 à 6 s ; × 0 à 3 | `CAVE_DRIP_WAIT` 968 | non | S |

### Lieux

| Réglage | Ce qu'il fait | Aujourd'hui ; bornes | Dans le code | Ailleurs ? | Difficulté et risque |
|---|---|---|---|---|---|
| Aller au départ | Bouton | touche H, Créatif seulement | world.gd `go_home` 785, `_go_to_start` 742 | touche H | S. En Survie et mode développeur : appeler `_go_to_start` |
| Aller à un repère | Liste des repères de la carte | 64 repères au plus | world_map.gd `waypoints` 218 ; arrivée : `_go_to_start` comme modèle | non | M. Arriver sur un sol libre (`_arrival_free`), monde construit autour (`_build_around_now`) |
| Aller à des coordonnées | X et Z ; hauteur calculée | à créer ; bornes ± 380 m | world_animals.gd `arrival_near` 489 : arrive à **12 m** du point, à adapter | non | M. Grottes et eau évitées |
| Aller chez Nekoshi | Bouton | par son œuf, clic droit | `go_near` 474, animals.gd `unique_at` 3264 | l'œuf du Créatif | S |
| Revenir d'où l'on vient | Annule le dernier déplacement | à créer | non | non | S. Le « D'origine » de cette page |
| Point de départ | Le mettre ici, ou celui d'origine | X 0, Z 0 | world.gd `spawn_position` 663 | non | M. Sert aussi à la mort, à l'orbe et à la réserve (world_survival.gd 929) |

### Objets

| Réglage | Ce qu'il fait | Aujourd'hui ; bornes | Dans le code | Ailleurs ? | Difficulté et risque |
|---|---|---|---|---|---|
| Se donner un objet | Images du catalogue, nombre 1 à 99 | à créer | modèle : `receive_gift` 1022 (range dans l'inventaire, le reste au sol) | catalogue du Créatif | M. Sortir le rangement de `receive_gift`, sinon il remet l'attente du cadeau et dit « Cadeau de Nekoshi ». Utile surtout en Survie avec mode développeur |
| Orbes de départ | Combien | 2, une fois par monde en Survie ; 0 à 10 | world_survival.gd `give_start_orbs` 911 | non | M. Ne sert qu'à un **nouveau** monde : plutôt à la création |
| Objets au sol au plus | Limite | 3000 ; 500 à 3000 | ground_items.gd `MAX_ITEMS` 23 | non | M. Baisser **supprime** les plus vieux |
| Tas de feuilles au plus | Limite | 600 ; 0 à 600 | `MAX_LEAF_PILES` 51 | non | M : idem |
| Enlever les objets au sol autour | Bouton, rayon | à créer | ground_items.gd | non | M. Sans retour : demander confirmation |

## 4. Où garder les valeurs

- **Ce qui existe reste où il est** : mode de jeu, difficulté, objets à la mort, rattraper le temps, durée d'une journée, jour et nuit, lune. Le panneau appelle les fonctions de settings_world.gd (`set_world_time_option`, `set_world_death_items`, `set_world_game_mode`) et lit `Catalog.TIME_OPTIONS`. Un choix en plus s'ajoute dans `TIME_OPTIONS`, et apparaît aux deux endroits.
- **Tout le reste : un seul nouveau dictionnaire par monde**, « rules » dans worlds.json et « regles » dans monde.json. Seulement ce qui **n'est pas** d'origine : un monde jamais réglé ne change pas.
- **Une seule liste** des réglages, dans un nouveau fichier (scripts/world/world_rules.gd) : clé, nom, image, unité, valeur d'origine, bornes, pas. Le monde, la page et l'enregistrement la lisent. « D'origine » vient de là, donc toujours affichable.
- La valeur d'origine doit **lire** la constante du jeu (ex. `Animals.FEED_TRUST`), pas la recopier.
- **Ne pas utiliser « attributes »** : settings_attributes.gd (`_store_world_attributes` 83, `clamp_stored_attributes` 107) le réécrit avec les seuls attributs du corps. Les règles y seraient effacées.
- Lecture tolérante : clé inconnue gardée, valeur hors bornes ramenée, aucun plantage.
- Point de départ : deux nombres (X et Z) dans ces règles ; la hauteur reste calculée par `spawn_position`.
- Vitesse : le monde garde les valeurs dans des variables mises à jour au changement ; pas de recherche dans le dictionnaire à chaque image.

**Vu en passant, pas testé** : `duplicate_world` (world_catalog.gd 440) ne copie ni le mode de jeu, ni les objets à la mort, ni les réglages du temps et la difficulté, ni objets.json, ni eau/. La copie d'un monde les perdrait. À vérifier, et y ajouter les règles.

## 5. Lots de travail

**Lot A d'abord, seul** : la base.
- world_rules.gd (nouveau), world_catalog.gd, world_store.gd, app.gd (ouverture du monde), world_base.gd (les règles et leur lecture), un test neuf (garder, rouvrir, copier un monde).
- scripts/menus/commands/command_rules.gd (nouveau) : **une page générale** qui dessine toute liste de réglages (maintenant, voulu, d'origine, par défaut). Presque toutes les pages deviennent alors de simples lignes.
- folder_world.gd : l'arbre entier. Tant qu'une page n'est pas branchée, elle reste cachée.

**Puis en même temps**, chacun ses fichiers :

| Lot | Contenu | Fichiers | Tests |
|---|---|---|---|
| B | Partie, Journées, Lune, Figer l'heure | command_time.gd, page neuve « Partie », settings_world.gd, day_night.gd | jour_nuit, temps_regle |
| C | Dangers, feux, sons des grottes, musique | world_survival.gd, crafting_rules.gd, fire.gd, game_music.gd | feu, feu_rats, musique |
| D | Animaux | animals.gd, world_animals.gd | animaux, detecteur_animaux |
| E | Repousse, permis de cueillir | world_items.gd, world_rocks.gd | plantes_inventaire, nature |
| F | Chutes de terre, eau, permis de creuser et de poser | smooth_terrain.gd, world_terrain.gd | gravite, cliff_fall |
| G | Lieux, objets | world.gd, ground_items.gd, pages neuves « Aller à » et « Se donner » | commandes, mesure |
| H | Arbres, oiseaux, grillons, chants | world_trees.gd, nature_life.gd | nature, feuilles |

- Points de contact : « Se donner » a besoin du rangement sorti de `receive_gift` (lot D) ; « Lune » et « Ciel » touchent world_base.gd (lot A, ou après lui).
- Tout nouvel appel à chaque image doit être **aussi** dans `_process_measured` (world.gd 1898), sinon mesure_test échoue. monde_parties_test passe avec chaque lot.
- **Conseil** : 0.1.2.4 = lot A, puis B, C et les préférés faciles de D et F. Le reste ensuite.

## 6. Questions pour l'utilisateur

1. **Le dossier « Partie » (mode, difficulté, objets à la mort) dans le panneau aussi ?** Ces réglages sont déjà dans Paramètres → Monde, même en Survie. Conseil : oui, les mêmes réglages aux deux endroits, jamais une copie.
2. **Un monde en Survie doit-il pouvoir changer ses dangers ?** Le panneau y est fermé, alors que les dangers ne comptent qu'en Survie. Conseil : garder fermé ; on passe en Créatif ou en mode développeur pour régler.
3. **Repousse des fruits et des plantes sauvages : allumée d'office ?** Conseil : éteinte dans les mondes existants, allumée dans les nouveaux.
4. **Nombre d'animaux : seulement moins, jamais plus ?** Plus demanderait de retirer les familles au sort, ce qui est interdit dans un monde existant. Conseil : oui, seulement moins.
5. **Durée des feux et des torches : ici, ou avec toutes les durées (#274) ?** Conseil : ici, car elle vaut pour tout le monde ; le temps pour **allumer** un feu va au joueur.

## 7. Mieux ailleurs

- **Réglages du joueur** : vie, régénération, nourriture (health.gd), hauteur de chute sans mal, temps pour allumer un feu, casser, creuser, récolter, usure des outils et des sacs, recul.
- **Paramètres → Vidéo** : distances des animaux et des arbres, luminosité la nuit, ombres, brume au loin (`_update_fog` suit la distance de vue).
- **Paramètres → Son** : volumes, écho des grottes, son sous l'eau.
- **Paramètres** : sauvegarde automatique (45 s), avec #196 et #197.
- **Ouvrir** : jouer un son, ouvrir la carte.
- **Création d'un monde** : orbes de départ, et plus tard un choix de règles tout prêt.
- **Lieux et Objets** sont des **actions** plus que des attributs : ils pourraient devenir deux premiers dossiers (#199 les cite sous « Autres dossiers »). Chacun aurait alors son fichier.
