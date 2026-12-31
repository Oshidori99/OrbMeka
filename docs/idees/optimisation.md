# Optimisation : ce qui coûte cher, et les idées

Chantier d'optimisation (0.0.8.90 et suivantes, avant la série 0.0.9 — Animaux). Ce fichier est le **temps 1 : détecter**,
fait le 09.12.2026 sur la 0.0.8.89 : rien ne change dans le jeu. Il resservira à la fin de la 0.0.9 (les idées non
retenues y restent). Suivi : issue #300 « Optimisation, temps 1 : mesurer ce qui coûte cher ».

**Choix du 10.12.2026** (cases cochées) : G1 (#301, 0.0.8.90), S1 (#302), S2 (#303), S3 (#304), F2 (#305), F1 (#306),
S6 (#307), un lot par version. Sacrifices demandés pour la suite (temps 3) : anticrénelage à plus de 2 niveaux,
résolution 3D à plus de 3 choix, qualité « Magnifique » au-dessus de Beauté.

## 1. Comment s'en servir

1. Lire le résumé (partie 2), puis les idées (partie 3) et les images (partie 4).
2. **Cocher** ce qu'on veut : un `x` dans la case (`[x]`), ou donner les numéros à Claude (« G1, S2, F1 »).
3. Claude fait alors le plan par effort (modèle et effort pour chaque lot). Rien n'est codé avant « vas-y ».
4. Après chaque lot, la mesure est refaite et le **gain réel** est écrit à côté du gain espéré.

- **pure** : rien ne change à l'image ni au jeu, c'est seulement plus rapide (temps 2).
- **sacrifice** : quelque chose change à l'image (temps 3) ; à juger sur les images de la partie 4.
- **à étudier** : pas encore de solution sûre ; le lot commence par des essais.
- ★ à ★★★ : ce que Claude conseille (★★★ : le plus utile). Les gains espérés sont des estimations.

Refaire la mesure (jeu fermé ; 3 min sur la carte rapide, 8 à 15 min sur la Radeon) :

    .\tools\mesurer.ps1 -Carte 0                                   # carte rapide (RTX 4070), qualité Équilibré
    .\tools\mesurer.ps1 -Carte 1 -Images 40                        # Radeon 610M : le « PC bon marché »
    .\tools\mesurer.ps1 -Carte 1 -Images 40 -Qualite performance
    .\tools\mesurer.ps1 -Comparer avant.txt,apres.txt              # deux résultats, ligne à ligne
    .\tools\mesurer.ps1 -Carte 0 -Etapes images -Nom images        # images avant / après (dans docs/mesures/images/)

Résultats : docs/mesures/, un fichier par carte et par qualité (des lignes « nom = nombre »).

## 2. Ce que disent les mesures

Toujours le même monde (graine 3463503054), le même trajet (228 m : départ → forêt → lac), fenêtre de 1920 × 1080.
« ips » = images par seconde (le jeu en fait 60 au plus) ; 1 image à 60 ips = 16,7 ms.

| | Carte rapide (RTX 4070), Équilibré | Carte rapide, Beauté | Radeon 610M, Équilibré | Radeon 610M, Performance |
|---|---|---|---|---|
| En marchant | **60 ips** | **60 ips** | **21 ips** | **42 ips** |
| À l'arrêt : forêt / lac | 60 / 60 ips | 60 / 60 ips | 17 / 16 ips | 38 / 33 ips |
| Carte graphique, par image | 4,3 ms | 5,3 ms | 46,7 ms | 22,9 ms |
| Calcul du jeu (processeur), par image | 3,9 ms | 5,3 ms | 4,2 ms | 3,4 ms |
| Démarrage : première image du menu | 2,6 s | 2,5 s | 2,4 s | 2,4 s |
| Accueil, une fois tout prêt | 357 ips | 333 ips | 22 ips | 28 ips |
| Ouverture d'un monde | 3,1 s | 4,1 s | 3,9 s | 3,0 s |
| Tout le paysage construit | 6,1 s | 16,8 s | 10,9 s | 4,9 s |
| Relire un modèle dans la carte graphique | 1 ms | 1 ms | 60 ms | 25 ms |
| Arbre coupé : la coupe, puis la pose | 27 ms, puis 144 ms | 31 ms, puis 193 ms | 87 ms, puis 201 ms | 49 ms, puis 164 ms |
| Creuser ou poser : un geste / le plus long (un son fabriqué sur le moment) | 11 ms / 85 ms | 12 ms / 93 ms | 11 ms / 79 ms | 11 ms / 81 ms |
| Carnet de route, première ouverture | 61 ms | 60 ms | 106 ms | 71 ms |
| Fabrication, à chaque ouverture | + 23 ms | + 23 ms | + 80 ms | + 49 ms |
| Mémoire utilisée au plus | 1,6 Go | 2,1 Go | 2,4 Go | 2,0 Go |

**En clair :**

1. **PC rapide** : 60 images par seconde partout. Il reste des **saccades** (arbre coupé, creuser, carnet, fabrication)
   et le **démarrage**.
2. **PC bon marché** : c'est la **carte graphique** qui limite, pas le processeur. Le **sol** prend à lui seul 30 à
   69 % de chaque image. Viennent ensuite l'anticrénelage (en Équilibré), le ciel et l'eau du lac. Ombres, arbres,
   herbe, lointain et interface coûtent peu.
3. Chaque fois que le jeu **relit un modèle** dans la carte graphique (un rocher d'une nouvelle forme, un arbre coupé, la
   fenêtre de fabrication), il attend une image entière : 1 ms sur la carte rapide, **25 à 60 ms sur la Radeon**.
4. Creuser ou poser : 11 ms par geste. Mais **10 sons sont encore fabriqués par le jeu la première fois qu'ils
   jouent** (saut, refus, ranger, creuser le sable…) : 70 à 80 ms d'arrêt mesurés en creusant le sable.
5. En marchant, la moitié du travail de fond sert aux **grottes** (jamais finies tant qu'on marche) et un quart à
   **l'herbe**.
6. **Qualité Beauté** (on voit 2 fois plus loin) : toujours 60 ips sur la carte rapide, mais le paysage met 16,8 s à
   se construire, dont 3,8 s d'herbe.
7. **Mémoire** : 1,6 à 2,4 Go utilisés (3,7 Go réservés au plus, en Beauté), pour une limite de 5 à 5,5 Go. Rien à faire.
8. Le processeur de ce PC est bien plus rapide que celui d'un PC bon marché : là-bas, les temps de calcul seront 2 à
   3 fois plus longs (estimation, pas mesuré).

### Où va le temps de la carte graphique (Radeon 610M, ms par image, à l'arrêt)

Chaque sorte de chose est cachée à tour de rôle : ce que l'image gagne est son coût (précis à 1 ms près).

| | Départ | Forêt | Lac | Rivière |
|---|---|---|---|---|
| **Équilibré : l'image entière** | **39,5** | **58,8** | **60,5** | **44,6** |
| Sol | 20,7 | 29,3 | 41,7 | 15,9 |
| … dont ses détails fins (grains, fibres, relief) | 10,3 | 24,6 | 20,7 | 9,6 |
| Anticrénelage | 3,8 | 6,0 | 8,8 | 10,1 |
| Arbres | 4,0 | 2,5 | 2,3 | 2,5 |
| Ombres | 2,2 | 3,6 | 3,3 | 3,1 |
| Ciel | 1,9 | 1,5 | 3,1 | 2,9 |
| Rochers et cailloux | 1,1 | 4,8 | 2,0 | 2,0 |
| Herbe | 1,2 | 1,0 | 0,8 | 4,3 |
| Eau | 0,1 | 0 | 5,1 | 0,5 |
| **Performance : l'image entière** | **21,6** | **25,6** | **29,9** | **21,9** |
| Sol | 10,4 | 13,2 | 19,1 | 6,6 |
| Ombres | 0,6 | 2,1 | 2,5 | 1,5 |
| Ciel | 0,9 | 1,9 | 2,8 | 1,3 |
| Arbres | 2,6 | 0 | 0,9 | 0,9 |
| Rochers et cailloux | 0 | 2,4 | 0,2 | 0 |
| Herbe | 0 | 0,9 | 0 | 1,8 |
| Eau | 0 | 0 | 4,6 | 0 |

Lointain, plantes, objets au sol, joueur, interface, brume, couleurs : moins de 1 ms chacun.

Réglages plus légers essayés (ce que l'image gagne, en ms) :

| Essai | Équilibré | Performance |
|---|---|---|
| Sol d'une seule couleur (le plafond de G1 + G2) | 14 à 35 | 5 à 13 |
| Sans anticrénelage | 4 à 10 | déjà sans |
| Anticrénelage léger | 2 à 8 | coûte 1 à 2 de plus que sans |
| Résolution 3D à 75 % | 13 à 22 | 7 à 10 |
| Résolution 3D à 75 %, agrandie nette | 11 à 19 | 4,5 à 7 |
| Ombres plus petites, sur un seul niveau, ou sans celles des arbres | 0 à 1,5 | 0 à 1,4 |
| Terrain dans les ombres du soleil (0.0.8.111, « Ombre sous terre » : Ombres du terrain) | coûte 0,2 à 0,9 | coûte 0 à 0,7 |
| Ombres douces (0.0.8.111, bords flous) | coûte environ 9 (28,8 → 21,3 images/s) | non mesuré |
| Arbres détaillés jusqu'à 28 m seulement | 0 à 0,3 | 0 à 0,8 |

### Où va le temps du processeur (carte rapide, en marchant : 3,9 ms par image)

| Tâche | ms par image | La plus longue d'un coup |
|---|---|---|
| Grottes | 1,53 | 8,3 ms |
| Herbe | 0,67 | 6,8 ms |
| Lointain | 0,22 | 6,3 ms |
| Objets d'une colonne (cailloux, rochers, arbres) | 0,20 | 4,4 ms |
| Jour et nuit | 0,15 | 1,3 ms |
| Carte | 0,13 | 4,8 ms |
| Cacher ce qui sort de la vue | 0,13 | 2,2 ms |
| Morceaux de terrain | 0,11 | 1,4 ms |
| Créer les arbres | 0,04 | 6,8 ms |
| Changer de colonne : la vue du terrain | 0,02 | 6,8 ms |

À l'arrêt : 0,5 ms par image (joueur 0,28, jour et nuit 0,12). De l'ouverture d'un monde au paysage construit (6,1 s) :
la graine 1,7 s ; puis, sur le fil principal, l'herbe 0,86 s, les objets des colonnes 0,35 s, la carte 0,26 s, les
morceaux de terrain 0,23 s (le reste du terrain est fait par deux fils de calcul).

## 3. Les idées

### A. Carte graphique : plus d'images par seconde sur un PC bon marché

Sur la carte rapide il n'y a rien à gagner ici (déjà 60 ips). Ensemble (estimation) : Performance de 42 à 55-60 ips,
Équilibré de 21 à 28-40 ips sur la Radeon.

| Choix | N° | Idée | Coût mesuré | Gain espéré | Gain réel | Type | Risque | Modèle, effort |
|---|---|---|---|---|---|---|---|---|
| [x] | **G1** ★★★ | Sol : ne plus calculer ce qui ne se voit pas (la terre sous l'herbe, l'herbe sous la terre posée, les taches de Roche-mère ailleurs que sur elle) | Sol : 16 à 42 ms sur 40 à 61 (Équilibré), 7 à 19 sur 22 à 30 (Performance) | − 4 à − 10 ms (Équilibré), − 2 à − 5 ms (Performance) | **0.0.8.90** : − 2 à − 13,5 ms (Équilibré : 21 → 25 ips en marchant), 0 à − 4 ms (Performance : 42 → 46 ips) ; image identique au point près | pure | faible : images comparées point par point | Fable, élevé |
| [x] | **G2** ★★ | Sol : le grain lu dans une petite image, au lieu d'être calculé pour chaque point | comme G1 | − 6 à − 15 ms (Équilibré), − 3 à − 5 ms (Performance), en plus de G1 ; l'essai le dira | **0.0.9.55** : forêt − 6 ms, ailleurs − 0,4 à − 5 ms (Équilibré) ; voir 8.1 | sacrifice : le dessin du grain change un peu (mêmes couleurs) ; image à faire avec l'essai | moyen (aspect, Web) | Fable, élevé |
| [x] | **G3** ★★ | (0.0.8.97) Anticrénelage : un choix « Léger » en plus de Oui / Non ; la qualité Équilibré le prendrait | celui d'aujourd'hui : 4 à 10 ms (Équilibré) | − 2 à − 8 ms (mesuré) | | sacrifice : images 4.1 | faible | Opus, moyen |
| [x] | **G4** ★★ | (0.0.8.97) Résolution 3D à 75 %, agrandie nette, pour la qualité Performance | — | − 4,5 à − 7 ms (mesuré) : 42 → environ 52 ips | | sacrifice : images 4.2 | faible | Opus, moyen |
| [ ] | **G5** ★ | Ciel moins cher (mêmes couleurs) | 1 à 3 ms | − 1 à − 2 ms | | à étudier | moyen (lune, reflets de l'eau) | Fable, moyen |
| [ ] | **G6** | Eau du lac | 5 ms quand le lac remplit l'écran | ? | | à étudier | moyen | Fable, moyen |
| [ ] | **G7** | Rochers et cailloux (jusqu'à 164 000 triangles à l'écran en Équilibré, 98 000 en Performance : plus que le terrain) | 2 à 5 ms en forêt | − 1 à − 2 ms | | à étudier | moyen | Fable, moyen |

### B. Saccades : les images ratées, sur tous les PC

| Choix | N° | Idée | Coût mesuré | Gain espéré | Gain réel | Type | Risque | Modèle, effort |
|---|---|---|---|---|---|---|---|---|
| [x] | **S1** ★★★ | Ne plus relire les modèles dans la carte graphique (rochers, arbres coupés, outils, feu, icônes) : en garder une copie | par relecture : 1 ms (rapide), 25 à 60 ms (Radeon). Rocher d'une nouvelle forme : 27 à 52 ms ; ouverture d'un monde : + 0,2 à + 0,7 s | ces à-coups disparaissent sur PC bon marché | **0.0.8.91** (Radeon) : rochers à l'ouverture 279 → 52 ms, premier rocher d'une forme 26 → 4 ms (plus aucun à-coup de plus de 20 ms) ; couper un arbre 55 → 22 ms ; mémoire + 35 Mo ; 541 modèles : mêmes formes | pure | moyen : un peu de mémoire en plus (à mesurer) | Fable, élevé |
| [x] | **S2** ★★★ | Arbre coupé : la coupe et la pose sans à-coup | coupe : 27 ms (rapide), 49 à 87 ms (Radeon). Pose : une image de 144 à 201 ms (sonder le sol 70, plier 40, ligne d'appui 25) | coupe sous 15 ms ; pose étalée, aucune image de plus de 33 ms | **0.0.8.92** (Radeon) : la coupe 22 → 14 ms ; image la plus longue après la coupe 136 → 27 ms, plus aucune de plus de 33 ms ; poser 93 → 7 ms, plier 35 → 7 ms ; carte rapide : coupe 22 → 15 ms, image la plus longue 151 → 18 ms ; première recoupe d'un tronc couché 100 → 23 ms (processeur seul) ; 98 gestes et 541 modèles : identiques au point près | pure (même pose au millimètre) | moyen : physique des arbres (tests de gravité) | Fable, élevé |
| [x] | **S3** ★★★ | Creuser et poser : enlever les calculs faits en double (herbe, cailloux, valeurs jetées, double passage en Survie) | 10 à 11 ms par geste (surfaces 8, herbe 1,5, cailloux 0,6), puis 3 à 5 ms de chute et d'eau aux images suivantes | environ 8 ms | **0.0.8.93** (Radeon) : creuser 9,9 → 8,4 ms par geste, poser 10,1 → 7,5 ms, chute 11 → 8 ms au plus ; ½ bloc en Survie 40 → 28 ms (61 → 32 au plus, processeur seul) ; zone très creusée 8,7 → 4,1 ms ; **bien moins que prévu** : le reste (6 à 7 ms) est le calcul des 3 zones refaites par geste, pas un doublon (voir S9) ; 187 zones et 24 gestes : identiques au point près | pure | moyen : terrain, gravité | Fable, élevé |
| [ ] | **S9** ★ | Creuser et poser : ne refaire que le morceau de zone touché (suite de S3) | les 8 ms de surfaces | environ 4 ms par geste | | pure | élevé : cœur du terrain | Fable, max |
| [x] | **S6** ★★★ | Sons prêts d'avance : 10 sons sont encore fabriqués par le jeu la première fois qu'ils jouent (saut, refus, ranger, tailler, creuser le sable ou le gravier…) | 69 à 82 ms mesurés (creuser le sable) ; 10 à 70 ms pour les autres, selon leur durée (estimé) ; un son en fichiers : 5 ms | plus d'arrêt | | pure (mêmes sons) | faible | Opus, faible |
| [x] | **S4** ★★ | (0.0.8.99) Carnet de route et inventaire prêts d'avance, derrière l'écran de chargement | carnet, 1re ouverture : 61 ms (rapide), 71 à 106 ms (Radeon) ; inventaire, 1re : + 19 à + 34 ms | comme les ouvertures suivantes (5 ms) | | pure | faible | Opus, faible |
| [x] | **S5** ★★ | Fabrication et pause : le fond flou sans relire l'écran | à chaque ouverture : + 23 ms (rapide), + 49 à + 80 ms (Radeon) | plus d'image ratée | **0.0.9.20** (Radeon, Équilibré) : ouvrir la fabrication, image la plus longue 116 → 70 ms la 1re fois, 117 → 50 ms ensuite ; plus aucune relecture de l'écran (photo floutée dans la carte graphique, frozen_shot.gd ; même flou à la capture) ; pause : pareil | pure si le flou reste le même (à comparer) | faible | Opus, moyen |
| [x] | **S7** ★★ | Changer de colonne (tous les 8 m) : étaler ce qui se fait d'un coup | carte rapide : 44 images sur 2 279 dépassent 17 ms (la pire : 31 ms) ; tâches de 4 à 11 ms d'un coup | plus d'image ratée en marchant | **0.0.9.21** (Radeon) : objets reposés 1,5 ms par image au plus (avant : toutes les colonnes d'un coup), boules des cailloux partagées, arbres debout écartés d'abord : image la plus longue en marchant 63,6 → 53,1 ms, images de plus de 50 ms 9 → 7 | pure | moyen | Fable, moyen |
| [x] | **S8** | Sauvegarde automatique | 12 à 13 ms d'un coup | 2 à 3 ms | **0.0.9.20** (Radeon) : 12,0 → 4,2 ms (plus de copies profondes avant l'écriture) | pure | faible | Opus, moyen |

### C. Travail de fond (processeur) : compte surtout sur un PC lent, et à l'ouverture d'un monde

| Choix | N° | Idée | Coût mesuré | Gain espéré | Gain réel | Type | Risque | Modèle, effort |
|---|---|---|---|---|---|---|---|---|
| [x] | **F1** ★★★ | Grottes calculées par les fils de calcul, comme le reste du terrain | 1,5 ms par image en marchant ; file jamais vidée (105 zones en attente) ; à l'arrêt, 3 à 9 s pour finir | − 1,5 ms par image ; grottes et leurs ombres prêtes plus tôt | **0.0.8.95** (Radeon, Performance) : en marchant, grottes 1,5 → 0,07 ms par image, scripts 3,0 → 1,6 ms ; en vol 0,83 → 0,15 ; ouverture 74 → 22 ms ; carte rapide (Équilibré) : scripts 3,35 → 1,9 ms ; **− 1,4 ms par image** ; images par seconde inchangées sur la Radeon (la carte graphique limite) ; file en fin de trajet 105 → 53 ; 133 zones : identiques | pure (mêmes grottes au point près) | moyen : fils de calcul | Fable, élevé |
| [x] | **F2** ★★★ | Herbe : ne plus tout recalculer pour chaque dalle | 0,67 ms par image en marchant (1,7 en vol) ; 0,5 à 0,86 s à l'ouverture d'un monde. En Beauté : 1,5 ms par image, 3,8 s à l'ouverture | 2 à 3 fois moins | **0.0.8.94** (Radeon, Performance) : en marchant 0,48 → 0,28 ms par image, en vol 1,32 → 0,74, ouverture 443 → 260 ms ; carte rapide (Équilibré) : 0,65 → 0,37 ms, ouverture 837 → 486 ms ; **1,7 fois moins** (montagnes et lacs : les questions restent à poser colonne par colonne) ; 1,5 million de carrés d'herbe : identiques | pure (même herbe au brin près) | moyen | Fable, élevé |
| [x] | **F3** ★★ | Listes de la graine (cailloux, rochers, arbres, plantes) gardées au lieu d'être recalculées | 0,2 ms par image ; 0,3 s à l'ouverture (1,2 s en Beauté) | 2 fois moins | **0.0.9.21** (Radeon) : arbres et rochers d'une zone gardés (aussi pour la carte) : liste des arbres 13,9 → 7,6 ms à l'ouverture, 19,7 → 3,3 ms en marchant ; carte − 3 % | pure | faible | Fable, moyen |
| [x] | **F9** ★ | Arbres : formes de collision partagées | jusqu'à 7 ms d'un coup ; 0,2 s à l'ouverture (0,35 s en Beauté) | 2 fois moins | **0.0.9.21** : formes partagées par modèle, mais aucun gain mesurable (203 ms à l'ouverture, avant comme après) : le coût est ailleurs (créer les nœuds) | pure | faible | Fable, moyen |
| [x] | **F4** ★ | Terrain : hauteurs et petits calculs refaits plusieurs fois | environ 0,3 s à l'ouverture (pas mesuré à part) | à mesurer | **0.0.9.21** : hauteurs et « zone plate » gardées par colonne : terrain en marchant 946 → 849 ms (− 10 %) | pure | moyen | Fable, moyen |
| [ ] | **F5** ★ | Carte graphique lente : donner au travail de fond le temps où le processeur attend | paysage construit en 10,9 s (Radeon, Équilibré) contre 6,1 s (carte rapide), même processeur | environ 7 s | | pure | moyen : ne pas ralentir un PC au processeur lent | Fable, moyen |
| [x] | **F7** | Carte | 0,13 ms par image ; 0,26 s à l'ouverture (0,85 s en Beauté) | 2 fois moins (avec F3) | **0.0.9.20** (Radeon) : chaque image de la carte envoyée seulement si elle a changé : tâche la plus longue 13,3 → 4,0 ms, total à l'ouverture 241 → 208 ms ; par image 0,85 → 0,73 ms | pure | faible | Opus, moyen |
| [x] | **F6** | Cacher ce qui sort de la vue | 0,1 ms par image (0,3 en vol) | 2 fois moins | **0.0.9.21** : index par colonne, sans gain mesurable (le coût de « cacher » est d'effacer les nœuds) | pure | faible | Fable, faible |
| [x] | **F8** | Lointain : seulement le facile (le reste : issue #191 « Terrain au loin », série 0.1.8) | 0,2 ms par image (0,6 en vol) ; jusqu'à 6,5 ms d'un coup | petit | **0.0.9.21** : dictionnaire des carrés en file : lointain en marchant 390 → 376 ms (− 3 %) | pure | faible | Fable, faible |

### D. Démarrage et ouverture

| Choix | N° | Idée | Coût mesuré | Gain espéré | Gain réel | Type | Risque | Modèle, effort |
|---|---|---|---|---|---|---|---|---|
| [x] | **D1** ★★ | Démarrage : le premier menu plus tôt | 2,4 à 2,6 s avant la première image (lire le code 1,3 à 1,4 s, construire tous les menus 0,85 à 0,9 s) | environ 1 s | **0.0.9.20** (Radeon, comparé à la 0.0.9.19) : première image 2,85 → 1,51 s (code lu 1,68 → 0,49 s : le monde lu en arrière-plan, world_basics.gd ; une seule préparation de l'apparence) ; pages construites à leur 1re ouverture : pas fait (gain restant 0,3 à 0,5 s) | pure | moyen : ordre de chargement | Opus, élevé |
| [x] | **D2** ★★ | Rouvrir un monde : garder le plan de la graine dans un fichier | ouverture 3,1 s, dont 1,7 s pour la graine | environ 1,5 s à la réouverture | **0.0.9.21** (Radeon) : rouvrir un monde 3,52 → 2,04 s (graine 1,75 → 0,40 s) ; plan de 1,7 Mo dans user://cache/graines/ (4 au plus, jamais dans le monde) ; même état au bit près (plan_graine_test) ; reste : l'écran de chargement s'arrête 0,3 s en écrivant ou relisant le plan. Aussi : familles d'animaux tirées pendant le chargement (monde créé 0,26 → 0,13 s), fermer un monde juste ouvert 0,7 → 0,05 s (sons) | pure | moyen : fichier périmé, poids du monde | Fable, élevé |
| [x] | **D3** ★ | Vitrine de l'accueil plus légère en qualité Performance | Radeon, Performance : 28 ips à l'accueil, contre 42 dans le jeu (la vitrine ne suit pas la qualité choisie : 553 000 triangles) | 40 ips et plus | **0.0.9.20** : choix de l'utilisateur : image figée (pas moins de pins), en Performance et sur le Web seulement ; la 3D ne se dessine plus à l'accueil (seuls les menus) ; Radeon, Performance : accueil au calme 30 à 40 ips → plus de 500 (sans limite) | sacrifice : moins de pins et d'herbe derrière le menu | faible | Opus, moyen |

### E. Petites choses faites à chaque image

Peu à gagner : à l'arrêt, tout le calcul du jeu fait 0,5 à 1,4 ms par image.

| Choix | N° | Idée | Coût mesuré | Gain espéré | Gain réel | Type | Risque | Modèle, effort |
|---|---|---|---|---|---|---|---|---|
| [x] | **P1** | (0.0.8.99) Jour et nuit : seulement quand quelque chose change | 0,12 à 0,22 ms | − 0,1 ms | | pure | faible | Opus, faible |
| [x] | **P2** | Joueur à l'arrêt (squelettes, mains) | 0,3 à 0,7 ms | − 0,1 à − 0,3 ms | **0.0.9.20** (Radeon) : à l'arrêt, squelettes une fois sur deux : le joueur sort de la liste des scripts coûteux (0,61 ms avant) | pure | faible | Opus, moyen |
| [~] | **P3** | Ménage (visée, carte, textes, boucles jamais éteintes, 305 nœuds orphelins) — 0.0.8.99 : carte, coordonnées et conseil de qualité faits ; restent la visée, les boucles de musique et de sons, les nœuds orphelins (passe de fin de 0.0.9) | moins de 0,2 ms | − 0,1 ms | | pure | faible | Opus, faible |

### Mesuré : rien à gagner (on n'y touche pas)

- **Ombres** : 2 à 3,6 ms en Équilibré, 0,6 à 2,5 en Performance ; plus petites, sur un niveau ou sans celles des arbres :
  1,5 ms au plus. On les garde.
- **Arbres** détaillés moins loin (28 m) : 0,8 ms au plus. **Herbe** : 1 à 2 ms (4,3 à la rivière), déjà un réglage.
- **Lointain, plantes, objets au sol, joueur, interface, brume, couleurs** : moins de 1 ms chacun.
- **Nombre de dessins** (240 à 510 ; 1 100 à 1 290 en Beauté) : 0,3 à 1,1 ms de processeur (2 ms au plus en Beauté).
  Les rassembler ne gagnerait presque rien.
- **Séries d'arbres refaites, rivière** (soupçonnées à la relecture) : 0,01 ms par image.
- **Un 3e fil de calcul** : plus lent que 2 (mesuré en 0.0.8.13).
- **Mémoire** : 1,6 à 2,4 Go utilisés.

### Pas mesuré

- **Le rendu du Web** : `.\tools\mesurer.ps1 -Rendu web -Qualite performance` (12 min). Les idées G1 et G2 y comptent aussi.
- **Un processeur lent** : impossible sur ce PC. Avec un vieux PC, la même commande suffit.
- **Le ciel qui change avec l'heure** : le jour est figé pendant la mesure (pour comparer la même lumière).
- **La pause** (même photo de l'écran que la fabrication).


## 4. Images avant / après (sacrifices)

Prises sur la carte rapide, sans l'interface. Chaque image montre la même bande du milieu de l'écran, à sa vraie taille :
**en haut, aujourd'hui ; en bas, avec le réglage**. À ouvrir en grand pour juger (les écarts sont petits).

### 4.1 Anticrénelage (idée G3), en qualité Équilibré

Vues entières d'aujourd'hui : [départ](images/optimisation/equilibre_depart_vue.jpg),
[forêt](images/optimisation/equilibre_foret_vue.jpg).

Sans anticrénelage du tout (pour comparer ; c'est déjà le cas en qualité Performance) :

![Départ : aujourd'hui en haut, sans anticrénelage en bas](images/optimisation/equilibre_depart_sans_anticrenelage.jpg)

Anticrénelage léger (ce que prendrait la qualité Équilibré) :

![Départ : aujourd'hui en haut, anticrénelage léger en bas](images/optimisation/equilibre_depart_anticrenelage_leger.jpg)

![Forêt : aujourd'hui en haut, anticrénelage léger en bas](images/optimisation/equilibre_foret_anticrenelage_leger.jpg)

### 4.2 Résolution 3D à 75 % (idée G4), en qualité Performance

Vue entière d'aujourd'hui : [forêt](images/optimisation/performance_foret_vue.jpg).

Agrandie nette (ce que prendrait la qualité Performance) :

![Forêt : aujourd'hui en haut, résolution 75 % nette en bas](images/optimisation/performance_foret_resolution_75_nette.jpg)

![Départ : aujourd'hui en haut, résolution 75 % nette en bas](images/optimisation/performance_depart_resolution_75_nette.jpg)

Agrandie simplement (pour comparer : plus floue, mais 2 à 3 ms de moins encore) :

![Forêt : aujourd'hui en haut, résolution 75 % en bas](images/optimisation/performance_foret_resolution_75.jpg)

### 4.3 Grain du sol (G2) et vitrine de l'accueil (D3)

Grain du sol : images en 8.3 (fait en 0.0.9.55).

Les autres essais (sans ombres, ombres plus petites, sol simple, arbres à 28 m) et les autres endroits se refont avec
`.\tools\mesurer.ps1 -Carte 0 -Etapes images -Nom images` (ajouter `-Qualite performance` au besoin) : une image par
essai et par endroit dans docs/mesures/images/ (dossier qui n'est pas envoyé sur GitHub).

## 5. Mesures de référence (0.0.8.89, le 09.12.2026)

| Fichier dans docs/mesures/ | Carte, qualité | Durée de la mesure |
|---|---|---|
| 0.0.8.89_rtx-4070_pc_balanced.txt | carte rapide, Équilibré | 3 min |
| 0.0.8.89_rtx-4070_pc_beauty.txt | carte rapide, Beauté | 5 min |
| 0.0.8.89_radeon-610m_pc_balanced.txt | Radeon 610M, Équilibré (`-Images 40`) | 15 min |
| 0.0.8.89_radeon-610m_pc_performance.txt | Radeon 610M, Performance (`-Images 40`) | 8 min |

Le fichier de la Radeon en Performance a été fait juste avant les derniers ajouts à l'outil : il lui manque quelques
lignes (`premier_appel_ms`, `geste_son`, `pose_rigide_*`, `construit_s`). À refaire avant le premier lot.
PC de la mesure : Ryzen 9 7945HX, 31 Go de mémoire ; RTX 4070 Laptop (carte n° 0) et Radeon 610M intégrée (carte n° 1).

## 6. Annexe technique (pour celui qui fera chaque lot)

« Vérifié » : lu dans le code ou mesuré pendant le temps 1. « À vérifier » : trouvé à la relecture seulement, à mesurer
avant de s'y fier. Les numéros de ligne bougent : chercher le nom de la fonction. Les noms entre `…` dans « mesuré » sont
des lignes des fichiers de docs/mesures/.

### Carte graphique

**G1 — Sol : mêmes images, moins de calculs.** `shaders/terrain_surface.gdshader`, `fragment()`. Un « bruit » (`noise3`)
= 8 tirages (`hash3`). Sol d'herbe vu de près : 14 bruits par point (8 au-delà de 24 m, 4 en qualité Performance) ;
pierre nue de près : 30. Ordre de grandeur mesuré sur la Radeon à 1080p : 1 à 3 ms par bruit et par image
(`gain_sol_uni`, `cout_sol_detaille`). Calculés pour rien (vérifié à la lecture) :
- `lip` (1 bruit) : jeté quand `ground_surface` est vrai (`cover` est remplacé à la ligne suivante) ;
- quand `cover` vaut 1 (herbe sur un sol peu penché, le cas le plus courant à l'écran) : la terre dessous (`clods` :
  3 bruits de près, 1 au loin ; `crumbs` : 1) ne se voit pas (`mix(soil, grass, 1.0)`) : 14 → 9 de près, 8 → 6 au loin,
  4 → 2 en Performance ;
- quand `cover` vaut 0 (terre posée, pente raide, pierre) : c'est l'herbe (`fibers` : 2, `fbm(p*1.8)` : 3,
  `zone_shade`) qui ne se voit pas : 14 → 8 ;
- pierre (`stone` = 1) : toute la partie terre et herbe est remplacée par la roche ; hors Roche-mère
  (`mother_rock` = 0), les 6 bruits de `warped` ne servent pas : 30 → 11 ;
- en Performance (`simple_look`), `height` ne sert pas (pas de relief fin) : ce qui ne nourrit que lui est inutile.

Des `if` autour de ces calculs ne changent aucun point (`mix(a, b, 1.0)` vaut exactement `b`). À vérifier : que `cover`
vaut bien exactement 1 sur le sol naturel (couleurs des sommets) — sinon un seuil à 0,9995, écart d'au plus 1 niveau
sur 255 ; que la carte graphique saute vraiment ces calculs (mesure `endroits` : `cout_terrain`, `gain_sol_uni`) ; le
rendu Web. Preuve : étape `images` avant et après, comparées point par point. Le shader du lointain
(`far_terrain.gdshader`) : même relecture, petit gain (`cout_lointain` : moins de 1 ms).

**Fait en 0.0.8.90 (#301).** En plus : une couche du dessus entière (sable, argile, boue, gravier, neige, minerais,
aiguilles) cache la terre et l'herbe, qui ne sont plus calculées. Les tests sont des égalités strictes (`cover != 1.0`,
`beach == 1.0`) : avec l'anticrénelage, une part dépasse 1 au bord d'un triangle et l'ancien calcul y mélangeait encore
les deux couleurs (avec `>=`, quelques centaines de points changeaient). Sur le sol naturel, `cover` vaut bien exactement
1 (le gain est là). Preuve : `-Etapes preuve` avant et après, `tools/compare_images.gd` : 0 point différent sur
10 images ; rendu Web : au plus 23 points d'un niveau sur 255. Reste pour G2 : le coût du sol qui se voit vraiment
(`cout_terrain` : 14 à 28 ms en Équilibré, 8 à 15 en Performance).

**G2 — Sol : le grain lu dans une image.** Même shader : `hash3` (un calcul) remplacé par une petite image de bruit qui
se répète : une lecture au lieu de 8 calculs par bruit. Le dessin exact du grain change, pas les couleurs ni la taille
des taches. Commencer par un essai derrière un réglage de `scripts/diagnostic/diagnostic.gd`, le mesurer (`endroits`) et le montrer
(`images`) avant de toucher au jeu. Plafond du gain : `gain_sol_uni` (le sol d'une seule couleur, sans aucun calcul).
Le rendu Web lit les images de bruit autrement (précision, filtrage) : comparer aussi une capture Web.

**G3 — Anticrénelage.** `app_base.gd` (ligne 408) : `msaa_3d` 2× si le réglage « antialiasing » vaut « on » (Équilibré,
Beauté). Essais déjà dans l'outil : `sans_anticrenelage`, `anticrenelage_leger` (`screen_space_aa` FXAA). Le réglage
deviendrait un choix à trois valeurs (Aucun, Léger, Net) ; le Web reste sans (WEB_CHOICES).

**G4 — Résolution 3D.** Réglage « resolution_3d » déjà là (100 % dans les trois qualités, `user_settings.gd` PRESETS,
`app_base.gd` ligne 411) ; manque le mode d'agrandissement net (`scaling_3d_mode` FSR). Essais dans l'outil :
`resolution_75` (flou), `resolution_75_nette`. PC seulement (sur le Web, 75 % était plus lent que 100 % : 0.0.7.25).
Le joueur garde le réglage en main (remettre 100 % dans Vidéo).

**G5 — Ciel.** `world_base.gd` `_setup_environment()` : `ProceduralSkyMaterial`, lumière ambiante déjà d'une seule couleur ;
les reflets viennent du ciel (réglage par défaut). `apply_day_sky()` change ses couleurs toutes les 2 s (`SKY_EVERY`) :
la carte des reflets est alors recalculée par morceaux. Pendant la mesure le jour est figé : ce recalcul en jeu
normal n'est pas mesuré (`gain_ciel_fixe` ne dit rien). Pistes, à mesurer une par une avec un réglage d'essai : carte
des reflets plus petite (`radiance_size`), couleurs changées seulement quand elles ont vraiment bougé, reflets du ciel
gardés pour l'eau seulement. Attention à la lune (`_make_moon`) et à l'eau, qui reflète le ciel.

**G6 — Eau du lac.** `shaders/water.gdshader` (transparent, reflets, pas de lecture de l'écran). Coût seulement quand
le lac couvre l'écran (`endroit.lac.cout_eau`). Pas de piste sûre : à étudier (reflets plus simples au loin ?).

**G7 — Rochers et cailloux.** En Performance, 44 000 à 98 000 triangles à l'écran (le terrain : 34 000 à 65 000) ; en
Équilibré, jusqu'à 164 000 (le terrain : 103 000) (`cout_rochers.triangles`). Surtout les cailloux dessinés en série ;
un rocher = 320 triangles. Pas de piste sûre : à étudier (cailloux plus simples ou sans
ombre au loin ?). Les rassembler en moins de dessins ne gagnerait rien : 240 à 340 dessins ne coûtent que 0,3 à 0,9 ms
au processeur (`rendu_processeur_ms`).

### Saccades

**S1 — Relire un modèle depuis la carte graphique.** `surface_get_arrays()`, `create_convex_shape()`, `get_faces()`,
`Texture.get_image()` : le jeu attend que la carte graphique ait fini son image en cours. Mesuré (`jeu.relire_un_modele`,
`jeu.relire_l_ecran`) : 1 ms sur la carte rapide, une image entière sur la Radeon. Déduit des mesures (pas prouvé) :
seule la première relecture d'une image attend, les suivantes dans la même image ne coûtent presque rien. Endroits
(vérifié par recherche dans scripts/) :
- `rocks.gd` `rock_body()` : `create_convex_shape` la première fois pour chaque (taille, forme), 49 en tout ; les points
  sont déjà connus (`rock_mesh()` les calcule) : faire la forme à partir d'eux (`objets_rochers` : la plus longue) ;
- `trees.gd` `_load()` et `mesh_range` et voisins ; `tree_parts.gd` `part_mesh()`, `_bark`, `_leaf_centers`, `_index` ;
  `world_trees.gd` `_branch_supports`, `_bend_into_ground`, `_strip_leaves` ; `fire.gd` ; `tool_models.gd` ;
- images : `item_icons.gd` (icônes fabriquées à partir d'une image relue), `crafting_ui.gd` `open()` et `app.gd`
  `_freeze_world()` (photo de l'écran : voir S5).

Remède : garder en mémoire les tableaux lus la première fois (par modèle : espèce, taille, forme, surface) et s'en
servir partout ; pour un morceau plié (`_bend_into_ground`), garder ses points à côté de son nœud. Coût : de la mémoire,
à mesurer avec l'outil (le jeu est à 1,6 Go sur 5 à 5,5 permis). Ne pas toucher à `generate_lods` des arbres (il
réordonne les triangles et casse les coupes enregistrées).

**Fait en 0.0.8.91 (#302).** `scripts/terrain/mesh_arrays.gd` : `keep` (à la fabrication) et `of` (lu une fois), tableaux rangés sur le
modèle. Plus aucune relecture dans `scripts/` sauf la lecture du fichier d'un arbre (`trees.gd` `_load`, une fois par
modèle) ; `tests/modeles_gardes_test.gd` le garde. Rochers : `MeshArrays.Points` (un modèle côté processeur) donné à
`create_convex_shape` : mêmes points qu'avant. Outils : `commit_to_arrays` (un outil neuf faisait 5 relectures, à chaque
tour de ficelle). Preuve : `tools/empreinte_modeles.gd`, 541 modèles, formes identiques ; les normales ne repassent plus
par la carte graphique (elle les arrondit à chaque relecture) : écart au plus 0,0002, invisible. Reste pour S2 : la
pose du morceau (`pose_rigide` 91 ms, `pose_plier` 35 ms : du calcul, plus de la relecture) ; non fait ici : les photos
de l'écran (`crafting_ui.gd`, `app.gd` : idée S5).

**S2 — Arbre coupé.** `world.gd`. La coupe (`cut_wood`) : `_show_part` (la souche) puis `_fall_part` → `_part_node` (le
morceau) : deux `TreeParts.part_mesh()` (relecture du modèle entier, boucles par triangle) et `TreeParts.assignment()`
(recalculé à chaque nouvelle coupe : clé `str(cuts)`, cache vidé au-delà de 64). La pose, 1,6 s plus tard, dans une
seule image : `_rest_pose` → `_rest_rigid` → `_part_collision` → `_bend_into_ground`. Vérifié :
- `_rest_pose` calcule `Trees.wood_thickness()` (tous les triangles d'écorce) puis jette le résultat quand un rayon est
  donné (toujours le cas ici) ;
- `_rest_rigid` : 2 à 3 passes ; à chacune `_ground_grid()` (un rayon de physique tous les 50 cm sous le morceau, chacun
  avec sa requête et ses tableaux neufs), l'épaisseur du bois tous les 25 cm (`true_thickness_at`) et `_support_line()`
  deux fois (toutes les lignes possibles entre deux appuis, chacune comparée à tous les points) ;
- `_bend_into_ground` : encore une grille du sol, puis tous les sommets des modèles « Detail » et « Loin » relus,
  déplacés un par un (une fonction appelée par sommet) et renvoyés à la carte graphique ; « Loin » est caché pour un
  morceau coupé ; la plupart des sommets (la couronne) sont bien au-dessus du sol.

Mesuré (`action.couper.tache.*`), sur la carte rapide : la pose, 144 ms = `pose_rigide` 97 (dont `pose_rigide_sol` 70 :
les rayons de `_ground_grid` ; `pose_rigide_ligne` 25 : `_support_line` ; `pose_rigide_bois` 2) + `pose_plier` 40 +
`pose_appuis` 3 (26 à 59 sur la Radeon : une relecture du modèle) ; la coupe, 27 ms = `coupe_morceau` 16 + `coupe_reste`
9 (31 à 65 sur la Radeon : une relecture). Remèdes sans rien changer au résultat : ne plus calculer
ce qui est jeté ; garder les épaisseurs par pièce ; une seule requête de rayon réutilisée ; ne plier que ce qui est
visible et près du sol ; préparer pendant la chute (1,6 s) ce qui ne dépend pas de la pose ; au besoin étaler la pose
sur 2 à 4 images. Tests : gravite, cliff_fall, tous les tests d'arbres ; captures avant / après d'un arbre couché
(même pose au millimètre).

**Fait en 0.0.8.92 (#303).** Sans étaler la pose ni rien préparer pendant la chute (plus besoin). `_ground_grid` ne lance
plus aucun rayon d'avance : `_grid_value` mesure une hauteur à la première demande (même point, même rayon) ; un arbre
lourd ne regarde le sol que sous sa pièce principale. `_support_line` : mêmes lignes dans le même ordre, mais une ligne
qui ne ferait pas mieux que la meilleure n'est plus comparée aux points, et les points les plus hauts sont comparés
d'abord ; arbre lourd : une seule recherche (ses contraintes sont celles de sa pièce principale). `_rest_pose` : plus
d'épaisseur calculée puis jetée, même recherche allégée. `_bend_into_ground` : calcul écrit sur place (plus d'appel par
point), points placés dans le monde en une fois, un point au-dessus du plus haut coin de sa case n'est pas calculé,
« Loin » caché non plié. `TreeParts.part_mesh` : triangles et sommets qui se suivent recopiés par blocs (10 → 4,4 ms
pour le haut d'un arbre) ; `assignment` : 2,5 → 1,0 ms. `_cut_to_wood` : les bois du bout coupé comptés
(`_part_wood_count`) au lieu d'être fabriqués (25 à 45 ms la première fois par modèle). Preuves :
`tools/empreinte_poses.gd` (98 gestes, identiques) et `tools/empreinte_modeles.gd` (541 modèles, identiques, normales
comprises) ; gardes dans `tests/tree_stress_test.gd`. Non fait (pas nécessaire pour l'instant) : requête de rayon
réutilisée (un rayon : 5 µs), premier profil d'épaisseur de chaque modèle préparé d'avance (7 ms, une fois par modèle
de noisetier). La recoupe d'un tronc couché n'est pas mesurée par `mesurer.ps1` (chiffres sans fenêtre).

**S3 — Creuser et poser.** `world_terrain.gd` `sculpt()` → `_apply_terrain()` → `_refresh_terrain()`. Par geste (1 à 4 points) :
`terrain.dug()` écrit 125 cases par point dans deux dictionnaires ; chaque zone qui lit un point changé (1 à 8) est
refaite en entier tout de suite (`rebuild_terrain_piece` → `zone_surface` : 16 × 16 × 16 sous-cellules, collision
comprise) ; les dalles d'herbe autour sont refaites en entier (1 à 4) ; les cailloux de la colonne recalculés depuis la
graine et leur dessin en série refait ; puis, aux images suivantes, la chute (`natural_fall_size`, `settle_step` qui
trie tous les points réveillés). En Survie, la matière rejetée derrière soi (`_throw_behind`) refait tout une deuxième
fois. Vérifié : `SmoothTerrain.density()` calcule toujours le sol de la graine (`changes.get(point,
base_density(point))` : la valeur par défaut est calculée même quand elle ne sert pas) ; pareil pour `is_stone()`.
Mesuré : `action.creuser.tache.*` et `action.poser.tache.*` (`geste_viser`, `geste_points`, `geste_terrain`,
`geste_surfaces`, `geste_objets`, `geste_herbe`, `geste_son`, `geste_rejet`, puis `gravite` et `eau`).
Remèdes purs : valeurs par défaut calculées seulement si besoin ; `dug()` sans doublons ; herbe refaite seulement si
une colonne devient creusée ou ne l'est plus ; liste des cailloux gardée par colonne ; un seul rafraîchissement par
image en Survie ; ne jeter que les calculs en cours des zones touchées (`surface_jobs.clear()` les jette tous).
Tests : gravite, cliff_fall, terrain, « même graine = même monde ».

**Fait en 0.0.8.93 (#304).** Trois parties gardées. (1) `SurfaceJob._tables` : dans une zone qui a un point changé à
côté, la bande de sous-cellules examinées par colonne n'est plus toute la hauteur (`free` faux) : c'est la bande du sol
de la graine et des grottes, élargie aux 8 sous-cellules dont chaque point changé est un coin (`SurfaceJob.full_scan`,
pour les tests seulement, remet l'examen complet). (2) `SmoothTerrain.flipped_columns` : colonnes de 50 cm passées de
« jamais changée » à « changée » ou l'inverse ; `_refresh_terrain` ne refait les dalles d'herbe qu'autour d'elles
(`_grass_skipped` ne lit le terrain sculpté que par `column_changed`). (3) `sculpt` en Survie : `_refresh_held` retient
zones et herbe pendant le trou puis le rejet (`_throw_behind`), `_release_refresh` les refait une fois ; les objets
posés (`_objects_follow`) suivent tout de suite, comme avant. Preuves : `tests/surface_job_test.gd` (187 zones, bande =
examen complet), `tests/geste_terrain_test.gd` (ce qui est montré = ce qu'on aurait en refaisant tout), ancien et
nouveau code sur 24 gestes et la chute (mêmes points, pièces et herbe).
Mesuré ensuite, et pourquoi le gain est loin des 8 ms espérés : sur 40 gestes au hasard, un geste refait la zone du
point (4,9 ms), 1,6 zone voisine avec surface (5,4 ms chacune) et 0,5 zone voisine vide (1,5 ms) : les voisines, qui
lisent le point pour leurs bords (1 point) et leurs ombres (2 points de plus), font 60 % du temps. Ce ne sont pas des
doublons : c'est S9, à élargir aux voisines (souvent seule leur ombre des creux peut changer).
Annulé (sans gain mesuré) : valeurs par défaut calculées seulement si besoin dans `density()` et `is_stone()` (2,2 →
0,45 µs par lecture d'un point changé ; rien de mesurable sur un geste ni sur la chute d'un puits). Non fait : `dug()`
sans doublons (`geste_points` : 0,06 ms), cailloux gardés par colonne (`geste_objets` : 0,6 ms, et leurs collisions
sont refaites avec), `surface_jobs.clear()` (ne coûte que pendant le chargement du terrain autour).

**S9 — Ne refaire que le morceau de zone touché.** Suite de S3, à ne faire qu'après lui. Mesuré en 0.0.8.93 : un geste
refait en moyenne 3 zones (la sienne et 2 voisines) pour 6 à 7 ms ; les voisines font 60 % de ce temps. Aujourd'hui un point changé
refait toute sa zone (16 × 16 × 16 sous-cellules, surface et collision) : 8 des 11 ms d'un geste (`geste_surfaces`).
Un geste ne change que 125 cases par point : refaire seulement les sous-cellules autour et recoller le reste demande
de garder la surface par tranche ou par bloc (mémoire, raccords sans trou entre morceaux, collision par morceau). C'est
le cœur du terrain : preuve par comparaison point par point de la surface avant / après sur un monde creusé.
En partie fait (0.1.4.1, #527) : un geste refait 3,6 zones en moyenne (le trou, puis ce qui est posé derrière) ; pour la moitié, seule l'ombre des coins change.
Celles-là se refont aux images suivantes (`_spread_step`, 6 ms par image), les autres tout de suite. Mesuré (31.12, PC chargé, poches pleines, médianes) : l'image du
geste, 51 → 29 ms en plein air, 83 → 46 ms dans un passage ; puis environ 5 images de 7 à 14 ms. Choisir la place derrière lui ne prend que 0,3 ms (1,2 ms dans un passage) : rien à y gagner.

**S4 — Carnet de route.** `world_items.gd` `open_notebook()` crée `CarnetUI` à la première ouverture ; `_step_ui_prewarm()` ne
prépare que l'inventaire et la fabrication derrière l'écran de chargement. L'y ajouter, et fabriquer ses icônes
(`item_icons.gd`) une par image. Même traitement pour la première ouverture de l'inventaire.

**S5 — Fabrication et pause.** `crafting_ui.gd` `open()` : attend 2 images, relit l'image de l'écran
(`get_viewport().get_texture().get_image()`), la floute sur le processeur (`soft_blur`) et coupe la 3D ; à chaque
ouverture. Même photo dans `app.gd` `_freeze_world()` (pause). Remède : garder la photo dans la carte graphique (flou
fait par un shader sur l'image figée) : plus de relecture. L'aspect du flou doit rester le même : captures avant / après.

**S6 — Sons.** `game_sounds.gd` `variants(sound)` : la première fois qu'un son joue, ses fichiers sont lus
(`<nom>_1.ogg`… : 5 ms mesurés pour les 5 fichiers de « poser_terre ») ; s'il n'a pas de fichier, il est fabriqué par
`make()`, échantillon par échantillon en GDScript, en 4 variantes (`VARIANTS`) : 69 à 82 ms mesurés pour
« creuser_sable » (0,3 s de son ; `action.creuser.tache.geste_son.la_plus_longue_ms`). Vérifié : 10 sons de `MADE` n'ont
pas de fichier : barre, creuser_gravier, creuser_neige, creuser_sable, gratter_terre, poser_sable, ranger, refus, saut,
tailler (1,9 s de son en tout, soit environ 0,5 s de calcul pour les 4 variantes de chacun, estimé). Remède pur (mêmes
sons, même hasard : la graine de chaque variante ne change pas) : les fabriquer d'avance dans un fil de calcul (`make()`
ne touche à rien d'autre), ou une variante par image derrière l'écran de chargement là où il n'y a pas de fil (Web) ; un
son demandé avant d'être prêt est fabriqué sur le moment, comme aujourd'hui. Les sons en fichiers : les lire d'avance de
la même façon. Mémoire à mesurer (peu : 1,9 s × 4 variantes à 22 kHz = 0,3 Mo).

**S7 — Passage d'une colonne à l'autre.** Tous les 8 m, dans la même image : `_update_collisions()` crée les corps des
cailloux de 3 colonnes et en détruit 3 (`_build_pebble_bodies` : un corps, une forme neuve et 5 `set_meta` par caillou) ;
puis `_settle_objects()` : `_snap_pebbles` (un rayon par caillou), `_rest_items_again` (parcourt tous les objets au sol
du monde pour chaque colonne), `_rest_trees_again` (parcourt tous les arbres pour chaque colonne) ; la vue du terrain
(`terrain_vue`), les grottes (`_update_caves`), la carte (`world_map.explore`). Mesuré : `trajet.tache.*.la_plus_longue`
et `trajet.image_lente_*`. Remèdes purs : formes partagées par rayon, un seul passage pour toutes les colonnes, sortie
immédiate sans arbre couché, étalement sur quelques images.

**S8 — Sauvegarde automatique.** `world.gd` `save_now()` / `_save_objects()` : copie profonde des coupes et des arbres
tombés, liste de tous les objets au sol refaite, écriture. Mesuré : `trajet.tache.sauvegarde`. Remède : ne refaire que
ce qui a changé, étaler la préparation.

### Travail de fond

**F1 — Grottes.** `world_terrain.gd` `_process_terrain_queue()` : une étape de 1,5 ms par image (`SURFACE_STEP_USEC`) sur le fil
principal tant que `cave_queue` n'est pas vide ; `_update_caves()` la remplit à chaque passage de zone (25 colonnes en
surface, 81 sous terre) : en marchant elle ne se vide jamais (`trajet.file_grottes_a_la_fin`). `surface_job.gd`
`_occlusion_prepare()` (une étape d'un seul bloc) : pour chaque boule de grotte, tous les points de son cube sont
calculés (`distance_to`), même hors de la boule (à vérifier : 48 % pour rien, résultat inchangé). Remèdes purs :
(a) sauter les points hors de la boule ; (b) un travail « grotte » pour les fils de calcul (`terrain_workers.gd` : leur
copie du terrain connaît déjà les grottes), repris par le fil principal comme une colonne, valable seulement si rien
n'a été creusé autour (`zone_column_changed`), annulé si la zone sort de la liste, sans 3e fil (mesuré en 0.0.8.13 :
3 fils plus lents que 2) ; le calcul sur le fil principal reste pour les tests sans fenêtre. Lancer `workers_test`.

**Fait en 0.0.8.95 (#306).** Mesuré d'abord (sans fenêtre, 411 zones de grotte) : une zone = 8,3 ms, dont 4,4 pour les
coins sombres (préparation 1,9, sommes 1,4, sommets 1,0), sous-cellules 1,7, boules 0,7, faces 0,8, hauteurs 0,5.
(b) `terrain_workers.gd` : travail « grotte » = les zones de grotte d'une colonne, toutes d'un coup (`add_caves`,
`cancel_caves`, `caves_first` sous terre ; ordre : colonnes, grottes, lointain) ; `world_terrain.gd` `_caves_by_workers()` :
une surface reçue montée par image, zone en tête faite ici si la colonne est changée (`zone_column_changed`) ou attend
plus de `WORKER_PATIENCE_MSEC`, envoi des prochaines colonnes (2 par fil prêt, parmi les 16 premières zones de la
file) ; `_update_caves()` retire ce qui n'est plus voulu. Sans fil de calcul : `_cave_step()`, le calcul d'avant.
(a) `_occlusion_prepare()` : points hors de la boule sautés (marge de 0,05 point : au-delà, la valeur est 1 et ne
changeait rien) : 2,1 → 1,6 ms. Preuve : `tests/workers_test.gd` (133 zones, tous les tableaux), empreinte de 411
zones pour (a). Annulé : envoyer les grottes aux fils pendant que la file du terrain n'est pas vide (aucun gain
mesuré : en marchant, la file du terrain est vide presque à chaque image). Vu en passant : au bord d'un lac bas
(joueur sous − 2 m), le jeu se croit « sous terre » et demande 81 colonnes de grottes au lieu de 25 (c'est ce qui
reste dans la file en fin de trajet) ; pas touché (changerait ce qui est affiché). Pistes restantes : les sommes des
coins sombres sur toute la grille (1,4 ms par zone), dans les fils désormais.

**F2 — Herbe.** `world_terrain.gd` `_rebuild_lawn_tile()` → `terrain_materials.gd` `lawn_points()` puis `grass_instance()` : pour
une dalle de 8 × 8 m, 256 points ; pour chacun : sable, désert, boue, aiguilles, hauteur du sol, creusé ou non
(`_grass_skipped`), puis 3 tirages au hasard et 16 écritures. Tout sauf « creusé », « herbe arrachée » et « mottes » ne
dépend que de la graine. Appelé une fois par colonne construite, et à chaque geste de terrain pour 1 à 4 dalles.
Remèdes purs : garder par dalle la part qui ne dépend que de la graine (ou la calculer dans les fils de calcul avec la
colonne) ; ne refaire une dalle après un geste que si son herbe change ; remplir le dessin en série d'un seul tableau.
L'ordre des points doit rester le même (le hasard des brins en dépend).

**Fait en 0.0.8.94 (#305).** Mesuré d'abord (ouverture d'un monde, sans fenêtre) : sur 600 ms d'herbe, 500 sont le tri
« herbe ou pas » (`_grass_skipped` par carré : désert 214, boue 125, sol changé 57, grotte et crevasse 43), 57 les
hauteurs, 16 les places des carrés ; le dessin en série ne coûte presque rien. D'où : `SmoothTerrain.grass_checks(dalle)`
dit quelles questions peuvent avoir « oui » dans la dalle (listes par zone que ces questions lisent, puis distance de
la dalle à chaque montagne, lac, tache et trou de boue, pinède, boule de grotte ; les bruits qui déforment les bords
sont comptés jusqu'à 1,5 fois leur maximum) ; `grass_blocked` ne pose que celles-là ; `world_terrain.gd` `_lawn_skip` ajoute
« sol changé » (`zone_column_changed`) et ne donne aucun tri si rien n'est à demander ; `GRASS_NONE` : dalle en plein
désert. `lawn_points` : plage triée seulement près d'elle, boucles sur place. `_soil` : régions lues une fois, lac
lointain écarté avant le bruit (5,4 → 4,7 µs par colonne à froid ; sert aussi aux fils de calcul). Preuve :
`tests/herbe_test.gd`. Pourquoi 1,7 fois et pas 2 à 3 : 55 % des dalles du monde sont sur une montagne de pierre et
56 % ont vraiment de la boue ou du gravier quelque part (éboulis, rives) : là, `_soil` et `mountain_stone` restent à
calculer colonne par colonne (4,7 et 2 µs à froid). Par dalle (sans fenêtre) : sans question 2,9 → 0,6 ms, avec
questions 3,0 → 2,1 ms. Pistes restantes : ce tri fait par les fils de calcul avec la
colonne (ils ont déjà ces valeurs), hauteurs lues dans une grille par dalle (0,15 ms par dalle).

**F3 — Listes de la graine.** `smooth_terrain.gd` : `trees_in_zone()` est appelée 3 fois par colonne (arbres, branches
mortes, rejets de noisetier) et 16 fois par carré de la carte (`world_map.gd`) ; chaque essai d'arbre
(`_tree_spot_ok`) recalcule `rocks_in_zone()` (pas de cache) ; `plants_in_zone()` 2 fois ; `pebbles_in_zone()` à chaque
geste de terrain. Mesuré : `objets_cailloux`, `objets_rochers`, `objets_arbres_liste`, `plantes`, `batons`, `carte`.
Remèdes purs : garder ces listes par colonne tant qu'elle est affichée (attention : `_show_column_plants` écrit
`coupee` dans la liste : garder l'originale et en donner une copie), ou les faire calculer par les fils de calcul.

**F4 — Zone plate, hauteurs, petits calculs du terrain.** `smooth_terrain.gd` `is_flat()` → `zone_heights()` : 361
hauteurs par appel, les mêmes pour toutes les zones d'une colonne, 2 à 3 fois par zone (`_terrain_step`,
`rebuild_terrain_piece`, `SurfaceJob._prepare`), même quand la surface arrive toute faite d'un fil de calcul.
`int(generation_options.get("version", 0))` relu à chaque point ; `_custom_height` calcule un bruit avant de tester la
distance ; `surface_job.gd` relit `t.STEP`, `t.POINTS` à chaque point ; `natural_kind()` recalculé pour chaque coin de
surface. Même résultat avec moins de calculs, sur le fil principal comme dans les fils. Non mesuré à part : environ
300 ms de `terrain_file` à l'ouverture ne sont pas attribués (à mesurer zone par zone, `tools/mesure_ouverture.gd`).

**F5 — Travail de fond sur une carte lente.** `world.gd` `work_budget()` : au-delà de 33 ms par image, un quart de la
durée de l'image (30 ms au plus) ; sinon 8 ms au plus. Sur la Radeon en Équilibré (47 ms par image) : 12 ms × 21 images
= 250 ms de travail par seconde, contre 480 sur la carte rapide, alors que le processeur attend la carte graphique. Les
grottes : 1,5 ms par image quelle que soit sa durée. Remède pur : mesurer l'attente réelle du processeur et lui en
donner la moitié. Risque : sur un vrai PC bon marché le processeur est lent aussi ; ne rien prendre s'il n'attend pas.

**F6 — Colonnes cachées.** `world_terrain.gd` `_hide_column()` parcourt toutes les clés de `worker_surfaces` et `surface_jobs`
pour chaque colonne cachée ; `_hide_column_objects()` filtre toute la file des arbres ; `forget_column()` efface 2 400
cases. Mesuré : `cacher`. Remède pur : un index par colonne.

**F7 — Carte.** `world_base.gd` `_update_map()` → `world_map.gd` `step()` (1,5 ms par image au plus) et `explore()` au
changement de carré ; `_finish_tile` recalcule les arbres de 16 zones par carré (voir F3). Mesuré : `carte`.

**F8 — Lointain.** Refait dans la série 0.1.8 (issue #191 « Terrain au loin : plus de détails, plus loin ») : ici
seulement le facile : `_update_far()` cherche chaque carré dans la file (`in far_queue`, jusqu'à 169 × 169
comparaisons par passage de zone) puis trie : un dictionnaire des carrés en file suffit. Mesuré : `lointain`.
Pour #191 : les triangles du terrain proche restent de 50 cm jusqu'au bout de la vue (48 à 128 m) ; au loin ils font
moins d'un point d'écran de haut, ce qui multiplie le travail de la carte graphique : à mesurer à ce moment-là.

**F9 — Arbres créés.** `world_trees.gd` `_make_column_tree()` → `Trees.tree_body()` + `_add_stem_collisions()` : pour chaque
arbre, le squelette est copié et trié, une forme de collision neuve par tige (12 au plus) alors qu'elles ne dépendent
que du modèle (espèce, taille, forme). Mesuré : `arbres_creer`. Remède pur : tiges et formes gardées par modèle.
(Les séries d'arbres refaites à chaque image, soupçonnées à la relecture, ne coûtent rien : `arbres_series`.)

### Démarrage et ouverture

**D1 — Démarrage.** `app_base.gd` lignes 6 à 29 : `preload` de `world.gd` (10 000 lignes) et de `world.tscn` ; par
ricochet une quarantaine de scripts (dont `character_animations.gd`, 558 Ko) sont lus avant le premier menu
(`accueil.scene_lue_ms`). `app.gd` `_build_interface()` construit toutes les pages (commandes, aperçus des personnages,
licences) puis appelle `apply_appearance()` deux fois de suite (`accueil.creation_ms`). Remèdes purs : lire le code du
monde après la première image, construire chaque page à sa première ouverture, un seul `apply_appearance()`.
À vérifier : ce qui lit un réglage dans une page pas encore construite ; le jeu exporté (mesuré ici depuis les sources).

**D2 — Réouverture d'un monde.** Phase « graine » (`ouverture_a_froid.graine_s`) : montagnes, lacs, rivières et grottes
de tout le monde, recalculés à chaque ouverture, et une fois de plus dans chaque fil de calcul. Piste déjà notée
(0.0.7.34) : les garder dans un fichier du monde (clé : graine, version de génération, options), relu en un instant.
Le fichier ne remplace jamais la graine : s'il manque ou ne correspond pas, on recalcule. Poids du fichier à mesurer
(les mondes doivent rester légers).

**0.1.2.4** : l'accueil montre le monde de test (plus de graine ni de forêt de pins) : 1,7 à 2,2 s au lieu de 5,2, 268 000 triangles au lieu de 543 000. Avant :
**D3 — Vitrine de l'accueil.** `menu_showcase.gd` : un vrai morceau de monde derrière le menu : 120 pins
(`PINE_COUNT`), herbe, lointain : 553 000 triangles quelle que soit la qualité choisie (le jeu : 128 000 à 345 000 en
Performance, 217 000 à 671 000 en Équilibré). Sur la Radeon en Performance : 28 ips à l'accueil, 42 en jeu. Mesuré :
`accueil_au_calme.*`. Pistes : moins de pins et d'herbe en qualité Performance, ou image figée.

### À chaque image

**P1 — Jour et nuit.** `world_base.gd` `_update_day()` : ciel ouvert, sons de grotte, d'eau, de feuillage, musique, lune,
lumière (`apply_day_light`) et texte de l'horloge, à chaque image, même quand le jour est figé. Mesuré : `jour_nuit`.
Remède : la lumière et l'horloge quand la minute change, les sons 5 à 10 fois par seconde.

**P2 — Joueur.** `player.gd` `_physics_process` / `_update_rigs()` : les deux squelettes (corps et ombre) recalculés à
chaque pas même à l'arrêt ; `has_method(...)` 6 fois par pas ; `first_person_hand.gd` cherche chaque forme par son nom
à chaque image. Mesuré : `jeu.script.player`, `jeu.script.first_person_hand`. À vérifier (relecture seulement).

**P3 — Ménage.** `player.get_target()` (un rayon) appelé plusieurs fois par image ; `map_ui.gd` redessinée 10 fois par
seconde sans changement ; `_update_coordinates` refait son texte à chaque image ; `find_child("Crosshair")` ; boucles
`_process` jamais éteintes (`quality_hint.gd`, `game_music.gd`, `game_sounds.gd`) ; 305 nœuds orphelins en jeu
(`memoire.fin_en_jeu.noeuds_orphelins`, nombre stable). Mesuré ensemble : `jeu.scripts_ms`.


## 7. Fin de la 0.0.9 — Animaux (0.0.9.48, le 23.12.2026)

Seulement des mesures, rien de changé dans le jeu. Radeon 610M, qualité Équilibré ; résultat complet :
`docs/mesures/0.0.9.47_radeon-610m_pc_balanced_cloture.txt`.

**Contre-épreuve.** Comparé au bilan du 13.12, tous les calculs semblaient 30 % plus lents, même ceux dont le code n'a pas
changé. La 0.0.9.21 remesurée le 23.12, en alternance avec la 0.0.9.47 (fichiers `temoin-23-12`), est aussi lente : c'est le PC. Pour
comparer une prochaine version, **toujours remesurer l'ancienne le même jour**.

| | 0.0.9.21 (23.12) | 0.0.9.47 (23.12) |
|---|---|---|
| En marchant, images par seconde | 28,6 et 28,8 | 28,0 et 28,8 |
| Ouverture à froid, tout construit | 9,9 et 10,9 s | 9,4 et 11,0 s |
| Animaux, ms par image en marchant | 0,70 et 0,71 | 1,19 et 1,40 |

Familles d'animaux proches : 25 (13 en 0.0.9.21), lointaines 38 (15).

**Où va le temps de la carte graphique** (ms par image, à l'arrêt) :

| | Départ | Forêt | Lac | Rivière |
|---|---|---|---|---|
| **L'image entière** | **26,6** | **45,5** | **39,7** | **34,9** |
| Sol | 13,0 | 26,4 | 24,3 | 13,9 |
| … dont ses détails fins | 4,3 | 17,0 | 9,2 | 6,8 |
| Arbres | 4,7 | 3,2 | 2,9 | 4,2 |
| Ombres | 1,6 | 5,0 | 3,9 | 3,7 |
| Eau | 0,2 | 0,9 | 4,1 | 0,2 |

**Pistes pour la suite**, dans l'ordre :

1. **Le sol** : 40 à 61 % de l'image. C'est de loin le plus gros gain possible sur un PC bon marché.
2. **Les animaux** : environ deux fois plus de calcul qu'en 0.0.9.21 ; compte surtout avec un processeur lent (la Radeon est limitée
   par sa carte graphique).
3. **P3** (ménage) : petit gain.

## 8. Optimisations sans compromis (0.0.9.49 et suivantes, décembre 2026)

Demande de l'utilisateur (23.12) : regarder **tous** les coûts, puis faire seulement ce qui ne change ni l'image, ni le jeu, ni les
mondes, ni les sauvegardes. Ce qui demande un choix n'est pas fait : voir 8.3, avec le gain et un conseil.

**Façon de mesurer.** La Radeon change de vitesse d'elle-même (jusqu'à 1,5 fois d'une heure à l'autre) : l'ancien et le nouveau code
sont toujours mesurés dans la même partie, à tour de rôle, et leurs images comparées point par point (écart sur 255).

### 8.0 En bref : avant et après

0.0.9.48 (avant) et 0.0.9.54 (après), le 23.12, deux passages de chaque dans l'ordre avant, après, après, avant ; moyennes. Fichiers :
`docs/mesures/0.0.9.48_*_avant-optimisation*.txt` et `docs/mesures/0.0.9.54_*_apres-optimisation*.txt`.

| PC bon marché (Radeon 610M, Équilibré, 1920 × 1080) | Avant | Après | |
|---|---|---|---|
| En marchant, images par seconde | 28,2 | **31,9** | +13 % |
| … images trop lentes (plus de 33 ms), sur 2 279 | 1 290 | 841 | −35 % |
| … calcul du processeur par image | 2,9 ms | 2,1 ms | −28 % |
| Départ, l'heure qui avance, images par seconde | 31,4 | 39,4 | +25 % |
| Forêt | 20,0 | 23,2 | +16 % |
| Lac | 22,5 | 29,3 | +30 % |
| Rivière | 25,7 | 28,5 | +11 % |
| Accueil | 26,7 | 29,2 | +9 % |
| Ouvrir un monde neuf | 3,8 s | 3,8 s | −1 % |
| … tout le paysage construit | 8,7 s | 6,6 s | −25 % |
| … plus long arrêt de l'écran de chargement | 326 ms | 170 ms | −48 % |
| Premier carnet, image la plus longue | 164 ms | 46 ms | −72 % |

Forêt, lac et rivière : l'heure qui avance aussi.

| PC rapide (RTX 4070) : pendant les lots 0.0.9.53 et 0.0.9.54, code juste avant et juste après | Avant | Après |
|---|---|---|
| Mémoire, un monde rouvert | 1 071 Mo | **703 Mo** |
| … après avoir joué | 1 132 Mo | 747 Mo |
| Plus long arrêt de l'écran de chargement, monde neuf puis rouvert | 335 et 314 ms | 151 et 143 ms |
| Premier carnet, image la plus longue | 135 ms | 19 ms |
| En marchant, images de plus de 17 ms sur 2 279 (deux passages) | 53 et 66 | 36 et 22 |

| Réglages du Web (même façon de dessiner que dans un navigateur, mesurée sur le PC, RTX 4070, un seul passage) | Avant | Après |
|---|---|---|
| En marchant, calcul du processeur par image | 2,24 ms | **1,35 ms** |
| … images de plus de 17 ms, sur 2 279 | 27 | 11 |
| Départ, carte graphique, l'heure qui avance | 0,71 ms | 0,60 ms |
| Forêt, carte graphique, l'heure qui avance | 0,85 ms | 0,69 ms |
| Lac, carte graphique, l'heure qui avance | 0,85 ms | 0,67 ms |
| Rivière, carte graphique, l'heure qui avance | 0,83 ms | 0,76 ms |
| Plus long arrêt de l'écran de chargement | 353 ms | 184 ms |

**Où va le temps de la carte graphique maintenant** (Radeon, ms par image à l'arrêt, un seul passage ; entre parenthèses, la 0.0.9.47
mesurée le matin, partie 7 : à comparer seulement à peu près) :

| | Départ | Forêt | Lac | Rivière |
|---|---|---|---|---|
| **L'image entière** | **25,7** (26,6) | **40,0** (45,5) | **32,4** (39,7) | **32,2** (34,9) |
| Sol | 11,3 (13,0) | 23,9 (26,4) | 19,0 (24,3) | 12,0 (13,9) |
| … dont ses détails fins | 3,1 (4,3) | 13,9 (17,0) | 5,6 (9,2) | 6,3 (6,8) |
| Arbres | 4,1 (4,7) | 2,3 (3,2) | 2,8 (2,9) | 3,4 (4,2) |
| Ombres | 2,1 (1,6) | 4,0 (5,0) | 3,2 (3,9) | 3,2 (3,7) |
| Eau | 0,2 (0,2) | 0 (0,9) | 4,9 (4,1) | 0,5 (0,2) |

Le sol reste de loin le plus lourd (37 à 60 % de l'image) : c'est lui que vise la première idée de 8.3.

**Preuves que rien n'a changé** (0.0.9.48 contre 0.0.9.54) :

- Images : 5 vues de 2 millions de points ; 2 à 4 points changent, d'un seul niveau sur 255 (deux images de la même version : 0 à 143).
- 22 vrais mondes du joueur (des copies), ouverts par les deux versions, chaque chose comparée (forme, place, collision) : même terrain, mêmes
  arbres, rochers, herbe, eau ; mêmes zones sauvegardées. Seuls bougent les oiseaux, les grillons, l'heure et, de quelques
  centimètres, des branches mortes et des cailloux (l'ordre de construction varie à chaque ouverture) : autant qu'en ouvrant deux fois la 0.0.9.48.
- Cette comparaison a trouvé un défaut de la 0.0.9.53, corrigé dans la 0.0.9.54 : voir 8.1.

### 8.1 Faits

**0.0.9.49 (#400) — Sol.** Calculés seulement là où ils comptent : bord de la plage du départ, cases du gravier, argile et boue,
taches de l'herbe, petits détails des seuils. En marchant : 28,9 → 31,5 images par seconde. Par endroit : départ −9 %, forêt −10 %,
lac −17 %, montagne −7 %, rivière −4 % (temps de la carte graphique).

**0.0.9.50 (#401) — Ciel.** Godot refait la carte des reflets du ciel (une image du ciel, puis sept couches de plus en plus floues, une par
image) dès qu'une lumière lue par le ciel ou un réglage de sa matière change. Le soleil du ciel était une lumière, déplacée à chaque
image : tout le jour, chaque image payait 4 ms (passe « Setup Sky » : 3,8 à 4,0 ms). Jamais vu, car toutes les mesures figent le
jour ; elles en montraient pourtant la trace : une image sur dix à +4 ms (les couleurs du ciel réécrites toutes les 2 s, même
pareilles). Lac 24,4 → 26,3 images par seconde, forêt 22,7 → 24,1, l'heure qui avance.

**0.0.9.51 (#402) — Animaux.** Leurs fichiers sont lus en arrière-plan dès l'ouverture du monde, puis leurs matières, dessins en série et
modèles animés sont préparés un par image, derrière l'écran de chargement et aux images calmes ; le territoire des familles proches est
lu un peu à chaque image avant leur naissance. Un animal posé ne fait plus que compter son temps. À-coup le plus long des animaux en
marchant : 12 → 5 à 7 ms (Radeon), 20 → 6 ms (carte rapide) ; calcul par image : 0,80 → 0,70 à 0,72 ms en marchant, −11 à −13 % au bord
des lacs. Ouvrir un monde dure pareil (3,7 s ; 5,1 à 5,6 s au tout premier lancement, quand les shaders sont à préparer). Après un très long saut (téléportation), quelques images coûtent 0,1 ms de plus : les familles s'y préparent. Comparé image par
image avec l'ancien code (`mesurer.ps1 -Animaux`) : 0 écart sur 3 830 images. Seule chose qui peut différer : un modèle déjà prêt, repris
par un autre animal, peut commencer son geste un instant plus tôt ou plus tard.

**0.0.9.52 (#403) — Arbres au loin, rochers, musique, branches mortes.** L'effacement des feuilles collées à la caméra était calculé pour chaque
point de feuille, même à 150 m et dans les ombres : gardé de près seulement (forêt −0,6 ms, rivière −0,4 ms, aucun point changé). Les
rochers et cailloux ne partageaient aucun sommet : 960 → 162 et 240 → 42 (forêt −0,6 ms, rivière −0,4 ms, au plus 3 points sur 2 millions
changés de plus d'un niveau). La musique cherchait ses fichiers à chaque image (0,1 ms près de l'eau, jusqu'à 0,3 ms avant un morceau → 0). Les branches mortes des zones qui
s'éloignent sont retirées en un seul passage (1,6 à 1,9 → 0,3 à 0,4 ms par zone traversée).

**0.0.9.53 (#404) — Herbe, cailloux, objets au sol, carte, lointain.** L'herbe et les cailloux d'une colonne sont calculés par le fil qui
calcule déjà son terrain (2,64 → 0,03 ms par colonne ; ce que le joueur a changé est refait comme avant). Le dessin des objets au sol est
gardé avec chaque objet (6,9 à 8,1 → 0,6 à 0,7 ms, jusqu'à 8 fois par zone en forêt). Un carré de la carte déjà relevé pour le lointain
est repris (11,4 → 2,8 ms). Trous du lointain trouvés par rangées (0,25 → 0,03 ms par morceau). En marchant (carte rapide) : travail de
fond 1,15 → 0,5 ms par image, images de plus de 17 ms 53 → 36 et 66 → 22 sur 2 279. Tout comparé à l'ancien code : 0 différence. Défaut
corrigé en passant : des rangées de deux carrés mélangées sur la carte.

**0.0.9.54 (#405) — Mémoire et premières ouvertures.** Le plan de la graine relu sur le disque recopiait plusieurs fois les mêmes objets :
un monde rouvert prenait 370 Mo de trop (1 071 → 703 Mo ; après avoir joué, 1 132 → 747 Mo). Le plan est lu et écrit par un fil : plus
long arrêt de l'écran de chargement 335 → 151 ms (314 → 143 en rouvrant). Inventaire, fabrication et carnet préparés derrière cet écran :
premier carnet 117 à 139 → 7 ms de calcul (image la plus longue 164 → 46 ms sur la Radeon, 135 → 19 ms sur la carte rapide), première
fabrication 8 à 12 → 2 ms, premier inventaire 5 à 21 → 3 ms. Squelettes d'arbres, plantes et sons lus d'avance. Le premier arbre coupé n'y
gagne rien : son arrêt vient des programmes que la carte graphique prépare la toute première fois (8.5). En échange, + 15 Mo à l'accueil. Couleurs et tangentes des arbres, jamais lues, plus gardées. La durée
d'ouverture baisse peu (3,6 → 3,4 s ; 1,8 → 1,7 en rouvrant).
Défaut de la 0.0.9.53 corrigé : dans les tout premiers mondes (0.0.5.15 et avant, sans réglages de génération), le bord des déserts est gardé
par carré de 50 cm, avec la réponse du premier point demandé ; l'herbe calculée par un fil, après le sol, n'était plus la même (plus
des trois quarts des dalles). Le fil principal la fait de nouveau, et leur carte ne reprend pas les relevés du lointain. Vérifié sur un monde de
chaque génération : les 35 suivantes n'ont jamais été touchées.

**0.0.9.55 (#406) — Grain du sol lu dans une petite image** (choisi par l'utilisateur le 23.12 : l'aspect change un peu). Petits bruits et
cailloux plats du gravier lus dans deux images de hasard (32³ et 64³, 1 Mo) ; les grandes taches restent calculées. Ancien et nouveau
shader à tour de rôle, deux passages sur la Radeon (`docs/mesures/0.0.9.55_*_grain-du-sol*.txt`) : forêt 61,2 → 54,9 puis 41,2 → 35,4 ms (−10 et
−14 %), départ −12 et −2 %, toutes les matières −8 et −7 % ; un seul passage : lac −8 %, montagne −7 %, rivière −4 %. Les points isolés
(grains sombres du sable, miettes) sont lus de biais dans l'image : sinon ils revenaient tous les 34 cm. Ajouté entre les deux passages.

**0.0.9.56 (#407) — Accueil figé en Équilibré sur une carte graphique lente** (choisi par l'utilisateur le 23.12 : la vitrine n'y bouge
plus). Vitrine finie, `app.gd _measure_home` prend le temps de la carte graphique sur 30 images ; médiane au-delà de 20 ms : figé, sans retour
jusqu'à la fermeture du jeu. Radeon, avant, après, après, avant : 32,7 et 32,6 → 1,0 et 1,0 ms par image ; figé 2,3 s après la fin de la
vitrine. Carte rapide (1,9 ms) : toujours vivant. L'image figée, dessinée en 1280 × 720 puis agrandie, a maintenant la taille de la fenêtre.

**0.0.9.57 (#409) — Menus immédiats** (demande de l'utilisateur, 23.12). Sans fenêtre, processeur du PC rapide, un passage, du clic à la fin
de l'image où la page est là : Historique 1 570 → 85 ms juste après le lancement, 365 → 25 ms ensuite (350 versions mises en forme d'un coup :
maintenant par morceaux, en descendant) ; arrêt après l'ouverture du launcher 649 → 17 ms (350 lignes faites d'un coup dans une liste
repliée). Les autres pages prenaient déjà 9 à 39 ms. Une seule garde (`app.gd quiet`) arrête ce qui est préparé d'avance dès que le joueur
agit, pendant une seconde. Pas mesuré : la carte graphique et la Radeon (il faut une fenêtre).

### 8.2 Essayé, pas gardé

Mesuré et retiré : pas de gain, ou une image qui change.

- **Sol** : comparer des distances au carré, bruit des cailloux et de la pierre séparés, saut par rangée de cases : 0 ms. Sans le test
  des cases proches : +3,8 ms. Produits du bruit partagés : 0,65 ms, mais 2,8 % des points changent.
- **Carte graphique** : les ombres d'arbres trop lointaines, le cœur de silex caché dans son rocher, les feuilles dessinées en dernier :
  moins de 0,3 ms attendu, pas fait. L'eau, l'herbe, la brume, le lointain, l'interface : rien à gagner.
- **Feuilles taillées** au contour de leur image, pour celles qu'on voit : pas de gain de plus que sur leurs ombres (8.3), et jusqu'à
  1,7 % des points changent.
- **Animaux** : lire deux fois moins souvent la vue, l'ordre des places, la pente et la lumière : moins de 0,1 ms chacun, pas fait.
- **Pilote Vulkan** au lieu de Direct3D 12 (réglage de Godot) : même vitesse en marchant (30,7 contre 31,3 ms), rien changé.

### 8.3 À choisir (rien n'est fait)

Gains sur la Radeon 610M en qualité Équilibré. ★ : conseillé.

| | Idée | Ce qui change | Gain | Conseil |
|---|---|---|---|---|
| ★ | **Shaders préparés à l'export** (« Shader Baker » de Godot) | Rien à l'écran ; l'export doit se faire sous Windows, avec une fenêtre (aujourd'hui sur GitHub, sous Linux) | Premier lancement plus court et, sans doute, plus d'arrêt brutal (8.4) | À essayer dans une version à part |
| ★ | **Terrain au loin avec moins de triangles** (#191, déjà dans la 0.1.8) | Relief un peu plus simple au loin | à mesurer | Oui, en 0.1.8 |
| | Garder 10 mondes préparés (`cache/graines`) au lieu de 4 | Un peu de disque en plus | Ouverture 2 fois plus rapide pour qui a plus de 4 mondes (1,7 s au lieu de 3,4) | Oui, si tu en ouvres souvent plus de 4 |
| | Feuilles taillées dans les ombres des arbres seulement | Au plus 0,04 % des points, dans les ombres | Forêt −0,9 ms (2 %), presque rien ailleurs (mesuré) | Possible, sans rien voir ; petit gain |
| | Reflets du ciel seulement sur l'eau | Sol, arbres et rochers un peu moins brillants (2 à 8 niveaux sur 255) | 0,5 à 1,5 ms (estimé) | À voir en images d'abord |
| | Animaux simulés de près jusqu'à 70 m et leur territoire, au lieu de 96 m | Rien à l'écran, mais les animaux ne sont plus aux mêmes endroits | 0,06 à 0,09 ms de calcul (estimé) | Non : trop peu |
| | Ombres en un seul niveau, carte des ombres deux fois plus petite, bords durs, reflets de l'eau plus petits | Ombres ou reflets nettement moins beaux | 0,2 à 2,5 ms | Non |

Le grain du sol, **fait en 0.0.9.55** (8.1), forêt puis départ (en haut, avant ; en bas, après) :

![Forêt : avant en haut, grain lu dans une image en bas](images/optimisation/equilibre_foret_grain_dans_une_image.jpg)

![Départ : avant en haut, grain lu dans une image en bas](images/optimisation/equilibre_depart_grain_dans_une_image.jpg)

**Shaders préparés à l'export : premier essai (23.12), pas fini.** Export Windows depuis le PC, avec une fenêtre de l'éditeur (Godot ne les
prépare pas sans fenêtre) : le jeu passe de 46,7 à 59,7 Mo. Deux exports essayés, un réussi, un arrêté brutalement (code `c0000374`, voir
8.4). Le gain au premier lancement n'est **pas mesuré** : il faut les modèles d'export Windows de Godot, absents du PC. L'éditeur s'ouvre en
grand devant tout le reste : à refaire seulement quand l'utilisateur n'est pas devant son PC. `build.yml` n'a pas changé.

### 8.4 Vu en passant : arrêts brutaux de Godot

Windows note de temps en temps un arrêt brutal (code `c0000374`) : 3 fois le jeu lui-même (0.0.7.20 et 0.0.7.21, le 17.11, juste après leur
téléchargement ; aucun depuis), 12 fois Godot pendant des essais. Cinq traces du 23.12 relues : toujours au même endroit, dans la partie
de Godot qui prépare les shaders (glslang), sur les deux cartes graphiques, quand un shader est préparé pour la toute première fois.
Ce n'est pas le code du jeu, et relancer suffit. C'est un défaut connu de Godot sous Windows (rapport public godotengine/godot#124928,
ouvert) : plusieurs fils lisent en même temps les nombres à virgule des shaders, avec une fonction de Windows qui ne le supporte pas.
Aucun arrêt quand les shaders sont déjà préparés. Parade à essayer : les préparer à l'export (8.3).

### 8.5 Encore possible sans rien changer (pas commencé)

L'utilisateur a choisi (23.12) de finir les lots commencés et de s'arrêter là. Ces pistes ne changent ni l'image, ni le jeu, ni les mondes ;
gains **estimés**, à mesurer avant de coder.

| Piste | Gain | Effort |
|---|---|---|
| **Plan de la graine gardé d'une version à l'autre** : sa clé contient le numéro du jeu ; y mettre l'empreinte du code du terrain (`smooth_terrain.gd _plan_key`) | Après chaque mise à jour, la première ouverture de chaque monde : 3,4 → 1,7 s | faible |
| **Accueil** : graine de la vitrine préparée par un fil, puis oubliée (`menu_showcase.gd`) ; sans objet depuis la 0.1.2.4 : monde de test, sans graine | Petit monde visible 2 à 5 s plus tôt ; 60 à 90 Mo de moins en jeu | moyen |
| **Ce qu'on regarde** : le même objet visé est cherché 2 à 4 fois, 7 fois par seconde (`world.gd _update_looked`, `world_trees.gd aimed_wood`) | En forêt, 2 à 3 → moins de 1 ms à chaque fois ; jamais mesuré | moyen |
| **Mains et corps du joueur** : réécrits à chaque image même sans bouger (`first_person_hand.gd`, `character_rig.gd`, `player.gd update_speed`) | Jamais mesuré | faible à moyen |
| **Premier arbre coupé** : la toute première fois sur un PC, la carte graphique prépare les programmes du morceau qui tombe (`world.gd _warm_shaders` ne le fait d'avance que sur le Web) | Un arrêt de 155 à 175 ms (mesuré), une seule fois par PC et par version du pilote ; les shaders préparés à l'export (8.3) y aideraient sans doute aussi | moyen |
| **Menus** : une page construite par image au démarrage (`app.gd _build_interface`) | 0,3 à 0,5 s avant la première image ; à faire avec la série des menus (0.1.2) | moyen |
| **Conflits de touches** : les options de chaque action recalculées pour chaque paire (`controls.gd conflicts`) ; les préparer une fois avant la double boucle | 57 ms par recherche (mesuré le 24.12) : bouton « Conflits » et premier rapport de « Détecter les problèmes » | faible |
| **Mes mondes d'une instance** : tous les dossiers relus à chaque retour de la fenêtre (`world_tree.gd reload`) ; garder les dates des dossiers et des `monde.json`, ne relire que si l'une a changé (dates à la seconde : relire quand même si la plus récente a moins de 2 s) | 100 mondes : 260 → 20 ms (mesuré le 25.12, PC chargé) | moyen |
| Petites choses : sons fabriqués refaits à chaque ouverture ; inventaire caché refait à chaque objet pris ; croix de visée cherchée parmi tous les nœuds | 1 à 3 ms, au cas par cas | faible |
| **Launcher, numéros de version** : `launcher.gd valid_version` recompile son modèle à chaque appel, plusieurs centaines de fois par ouverture ; le garder dans une `static var`, comme `_with_version` d'`instances.gd` | 2 à 5 ms par ouverture (estimé) | faible |
| **Launcher, « Ajouter »** : `launcher_page.gd _fill_all` relit tout HISTORIQUE.txt (168 Ko) à chaque lettre cherchée ; `toggle_series` et `toggle_folder` remesurent toutes les versions installées (`fill(true)` suffirait) | 2 à 5 ms par lettre, 15 à 30 ms par clic avec 30 versions (estimé) | faible |
| **Liens des instances** : après le déplacement d'un dossier plein d'instances, un cmd.exe par instance (`instances.gd _link`) ; un seul pour toutes, comme `launcher.gd _same_files` | 20 instances : 0,5 à 1 s, une fois par déplacement (estimé) | moyen |
| **Page Instances, 60 mondes** (mesuré le 26.12, 0.1.3.6) : « Copier des mondes » lit tout sur le fil principal (`launcher_instances.gd copy_worlds` ; l'attendre comme `launcher_page.gd ask_old_worlds`) ; la question avant de jeter une instance les recompte (`worlds_in`) | 390 à 550 ms et 205 à 260 ms d'écran figé | faible |
| **Retour d'une partie, gardien d'OrbMeka Bureau** (mesuré le 27.12, 0.1.3.9) : Windows est interrogé trois fois (`tasklist`) avant de rouvrir le bureau (`desk_guard.gd _read`, `launcher_page.gd read_return`) ; une réponse gardée par programme pour `read_return` seulement, jamais pour `_over`, qui demande exprès deux fois avant de toucher aux mondes | 0,18 s sur 1,5 à 1,9 s | faible, mais dans un code qui protège les mondes |
| **« Réparer », première ouverture** (mesuré le 27.12) : `repair_page.gd` se lit sur le fil principal ; le lire au calme sur un autre fil, avec la précaution de `start_screen.gd _finish_reading` | 0,3 s d'image figée, une fois par ouverture du programme ; à remesurer sur le programme exporté | faible |
| **« Stockage », beaucoup de fichiers** (mesuré le 28.12, OrbMeka Bureau 0.3) : `storage.gd _walk_files` pose deux questions à Windows par fichier (lien ? taille ?) ; et `_add_copies` cherche deux fois où sont les copies d'un monde | 9 000 fichiers : 2,5 s, dans un fil, déjà avec le total qui monte à l'écran ; environ 0,2 s à gagner sur les copies | faible |
| **Petite pose** (mesuré le 29.12, 0.1.3.11) : 16 sous-cellules ou moins se calculent dans l'image du clic, une grande forme sur plusieurs (`world_terrain.gd _rebuild_changed`, `SPREAD_CELLS`) ; étaler aussi les petites | Clic de 4 sous-cellules : 16 à 20 ms, contre 4 à 5 ms pour 128 ; mais le sol changerait quelques images après le clic : à juger en jouant | faible |
| **Arrivée dans un monde, vue de 32 zones** (mesuré le 31.12, 0.1.4.1) : en tournant la tête, tout ce qui manque est rangé de nouveau (`arrival.gd _sort`), les colonnes deux fois (sa liste et la file du terrain) | 5,4 ms, au plus trois fois par seconde, le temps que tout arrive ; 0,6 ms à la vue d'origine (8) | faible |
| **OrbMeka Bureau ouvert depuis Téléchargements** : quatre empreintes du programme à chaque départ (`desk_versions.gd _damaged`) ; garder la sienne | 0,17 s, dans un fil : invisible | faible |
| **Poubelle, 200 pinceaux ou qualités jetés** (mesuré le 30.12, 0.1.4) : tout est relu avant la question (`trash_bin.gd _oldest_small`) ; et en jetant, `_new_place` essaie chaque numéro déjà pris | 0,2 à 0,3 s à la question, seulement à partir de 200 ; 30 à 90 ms au clic, contre 8 à 18 quand il y en a peu | faible |
| **Sauvegardes de partie, très gros monde** (mesuré le 30.12, 0.1.4) : la taille et la date de chaque fichier redemandées à Windows à chaque sauvegarde (`session_saves.gd _take`) ; le monde pourrait dire lesquels il vient d'écrire | 1000 zones modifiées : 0,36 s, 3000 : 0,8 s, dans un fil : invisible, sauf si le joueur enregistre encore pendant ce temps | moyen, dans un code qui protège les mondes |

**OrbMeka Bureau** : ses mesures écran par écran, ce qui a été accéléré et ce qui a été écarté (et pourquoi) sont dans docs/essais/bureau-0.3-optimisation.md (28.12.2026).

**À ajouter à l'outil de mesure** : il ne voit pas la visée (souris jamais prise), le joueur qui marche vraiment (sa physique est coupée) ni la
version exportée.
