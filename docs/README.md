# OrbMeka™ — prototype 0.0.9.61

Godot 4.7 / GDScript. Formes et couleurs simples ; assets externes seulement sous licence vérifiée (sons CC0, assets/sounds/CREDITS.txt).

D'abord la série en cours, version par version ; puis le guide (« Lancer et choisir un monde »). Séries d'avant : [0.0.8](anciennes-versions/0.0.8.md) · [0.0.7](anciennes-versions/0.0.7.md) · [0.0.6](anciennes-versions/0.0.6.md) · [0.0.5](anciennes-versions/0.0.5.md) · [0.0.4](anciennes-versions/0.0.4.md) · [0.0.3](anciennes-versions/0.0.3.md) · [0.0.2](anciennes-versions/0.0.2.md). En deux lignes par version : [HISTORIQUE.txt](HISTORIQUE.txt).

## 0.0.9.61 — F2 et torches qui brûlent
Demandes de l'utilisateur (23.12).
- **F2 change de vue** (#416) : première personne, de dos, de face (avant : F4). L'ancien F4 enregistré passe à F2 une seule fois ; une autre
  touche choisie par le joueur reste, et rien ne bouge si F2 sert déjà à autre chose.
- **Torche allumée**, plantée ou au sol : toucher sa flamme brûle (Survie) : 1 point par seconde (feu de camp : 3), selon la difficulté, avec
  un petit recul. Éteinte ou tenue en main : rien ; en Créatif et en Céleste : rien.
- **Tests** réussis : vues, touches, menus, carnet, feu, rats et feu, mains ; les deux tests juridiques.
- **À tester** : F2 trois fois de suite ; planter une torche allumée en Survie et marcher dessus.

## 0.0.9.60 — Feu et torche bien tenus
Signalé par l'utilisateur (23.12) : on voyait le feu sous la main (#412). Et ses choix après la relecture de toutes les issues.
- **Feu de camp en main** : droit, posé sur les deux mains rapprochées ; dans une seule main, sur la paume. En F4 : droit et à la taille des
  bras (avant : énorme, debout comme un bouclier), quel que soit le geste.
- **Torche** : tenue debout, la main vers le bas du bâton ; on voit sa tête et sa flamme (avant : couchée, la flamme hors de l'écran).
- **Feu et torches éteints** : noircis, sans braises, en main et au sol (avant : comme des neufs).
- **Difficulté Céleste** : aucun dégât (chute, orties, feu, arbre, noisette avec sa coque). Paix : toujours la moitié.
- **Textes** : « Au sol : Terre », « Supprimé : Terre » (avant : « Terre jeté au sol ») ; « Branche fine » pour l'archet.
- **Issues** : textes et séries mis à jour ; trois séries de gameplay (0.1.4, 0.1.5, 0.1.6), celles du monde avancent d'un numéro.
- **Tests** réussis : mains, feu, difficulté, inventaire, animations, squelette, armes, combats, vie, fabrication, menus ; les deux tests juridiques.
- **À tester** : tenir un feu de camp, puis prendre autre chose (il passe dans la main droite) ; F4 ; une torche allumée, puis éteinte ;
  tomber de haut en Céleste.

## 0.0.9.59 — Feu et sphères
Choix de l'utilisateur (23.12) après le grand test : le feu et les sphères changent ; crevasses, première hache, gourdin et épieu restent.
- **Feu de camp allumé** : les rats démons n'approchent pas à moins de 4 m. Le joueur près du feu, ils attendent autour, à plus de 3 m de lui ;
  il en sort, ou le feu s'éteint : ils attaquent. Un feu allumé près d'un rat calme le fait partir.
- **Torches** (en main ou posées) : elles ne les éloignent pas ; posées, ils les contournent au lieu de foncer dessus.
- **Brûlure** (Survie) : dans un feu allumé, 3 points par seconde (selon la difficulté) et un petit recul ; rien en Créatif.
- **Sphères** : 40 vies au lieu de 20 (4 coups de gourdin), 8,5 m/s au lieu de 7, elles visent là où le joueur va. Chocs : toujours 6 points,
  aussi rares.
- **Mesuré** (robot au rythme d'un joueur, monde 31, 5 à 6 familles) : un combat de sphères dure 12 s au lieu de 5 et coûte 12 points de vie au
  lieu de 2. Près du feu : 7 familles de rats dans 4 mondes, aucune morsure en 25 s ; il s'éteint : ils mordent en général 1 à 3 s après.
- **Tests** réussis : nouveau feu_rats, et ceux des animaux, des combats, du feu, du carnet et des menus ; les deux tests juridiques.
- **À tester** : la nuit dans une pinède, rester près d'un feu puis le laisser s'éteindre ; une torche posée entre un rat et vous ; marcher dans
  le feu ; frapper une sphère, courir tout droit, puis changer de direction.

## 0.0.9.58 — Corrections après un grand test
Demande de l'utilisateur (23.12) : des robots ont joué (docs/idees/test-du-jeu-0.0.9.57.md), puis « tu peux corriger tout ça ».
- **Rats** : arrêtés par un tronc, ils en font le tour au lieu de pousser contre lui (tous les animaux fâchés).
- **Hache** : coupe refusée (trop près d'une coupe ou du bout) : dit tout de suite, aucun coup donné, aucune usure. Aussi au sol.
- **Arbre** : il tombe toujours vers le joueur ; des éclats sautent à la coupe et des feuilles se détachent quand il part. Pas de message
  (choix de l'utilisateur). Le coup donné de côté et l'arbre qui tombe du côté de l'entaille : 0.1.4, #411.
- **Mains prises** : ce message quand l'objet tiendrait dans une main vide (avant : « Trop encombrant »).
- **Épieu** : un bâton de 4 à 4,5 cm convient aussi.
- **Vol** (Créatif) : gardé dans la sauvegarde.
- **Fabrication** : ce qui est tombé à vos pieds est redit en fermant l'écran.
- **Textes** : dégâts des armes, orbe de retour, carte, vue, repousse des plantes, sac, archet, manche, générations 29 à 35.
- **Détails** des objets : vie rendue, dégâts. **Créatif** : charbon, éclats, outils à ficeler, herbe, feuilles, sac cassé.
- **Feu** : l'herbe arrachée, les feuilles et un sac cassé le nourrissent un peu (ils ne servaient à rien).
- **Feu de camp** pris avec R : il s'éteint (avant : allumé en main, il ne brûlait plus). **Sac plein** : se prend à deux mains, son vrai poids
  est affiché.
- **3 000 objets au sol** : les débris de pierre disparaissent d'abord, ce que le joueur a fabriqué en dernier.
- **Rats et arbres** : 24 combats rejoués dans 12 mondes, 23 finis en 7 à 14 s ; un seul reste bloqué, par une marche de roche de 1 m.
- **Animal battu** : quitter pendant qu'il s'éteint ne le ressuscite plus, sa viande est gardée. **Œuf** jeté au mauvais endroit : bon message.
- **Pas changé** (choix à faire) : crevasses près du départ, première hache très rapide, gourdin et épieu aux mêmes dégâts, feu qui
  n'éloigne pas les rats et ne brûle pas, sphères faciles.
- **Tests** réussis : nouveau essai_du_jeu, et ceux de tout ce qui a changé (rats, animaux, combat, arbres, bois, feu, inventaire, sacs, carnet,
  fabrication, détecteurs, sauvegardes PC et Web, menus, gravité), avec les deux tests juridiques. Tous les tests : sur GitHub (Action Dev).
- **À tester** : rats avec un arbre entre vous ; éclats, feuilles et craquement quand l'arbre part ; hache trop près du bout d'un arbre ;
  feu de camp pris avec R puis reposé ; sac plein pris à deux mains ; quitter en vol en Créatif, puis rouvrir.

## 0.0.9.57 — Menus immédiats
#409 (chaque page s'ouvre tout de suite, la préparation en arrière-plan attend). Demande de l'utilisateur (23.12).
- **Historique des versions** : les plus récentes d'abord ; la suite s'ajoute dessous quand on descend. Avant, les 350 versions étaient mises
  en forme d'un coup.
- **Launcher** : la liste repliée de toutes les versions se remplit peu à peu ; dépliée (▼) avant la fin, le reste est fait tout de suite.
- **Une seule garde** (`app.gd quiet`) pour ce que les menus préparent d'avance (petit monde de l'accueil, modèles d'arbres, plantes,
  personnages, lignes du launcher) : arrêt dès un clic, une touche, la molette ou une page qui s'ouvre ; reprise après une seconde sans
  rien. Ce qui manque est préparé quand on en a besoin. Le code du monde, lu par un fil à part, n'attend pas. En jeu, rien ne change.
- **Gain** (PC rapide, calcul du processeur seulement, sans fenêtre, un passage) : du clic à la page, Historique 1 570 → **85 ms** juste après le
  lancement, 365 → **25 ms** ensuite ; arrêt après le launcher 649 → **17 ms**. Jouer, Paramètres, Informations, Launcher et Nouveau monde
  prenaient déjà 9 à 39 ms : 3 à 33 ms maintenant. Pas mesuré : la carte graphique et le petit PC.
- **Tests** réussis : optimisation, history_resume, settings_walk, launcher, security_cleanup, layout_lines, mouse_settings, window_resize, display_settings, menu_style, menu et les deux tests juridiques (licences, public_launcher).
- **À tester** : au lancement, cliquer aussitôt sur Jouer, Paramètres, Informations, Launcher ; Historique des versions jusqu'en bas (molette et
  barre) ; launcher, ▼ tout de suite ; à l'accueil sans rien toucher, le petit monde finit bien de se construire.

## 0.0.9.56 — Accueil au repos sur un petit PC
#407 (accueil figé en Équilibré, seulement sur une carte graphique lente). Choix de l'utilisateur (23.12).
- **En Équilibré**, une fois le petit monde de l'accueil construit, le jeu mesure le temps de la carte graphique sur 30 images. Au-delà de
  20 ms (moins de 50 images par seconde), l'accueil devient une image fixe, environ 2 s plus tard, et le reste jusqu'à la fermeture du jeu.
  Déjà le cas en Ultra rapide, en Performance et sur le Web (0.0.9.20) ; Beauté, Magnifique et Personnalisé : toujours vivant.
- **Gain** (Radeon 610M, ancien et nouveau code en alternance, deux passages de chaque) : carte graphique 32,7 et 32,6 → **1,0 ms** par image.
  Rien ne change en jeu. Carte rapide (1,9 ms) : l'accueil reste vivant.
- **Corrigé** : cette image fixe était dessinée en 1280 × 720 puis agrandie (un peu floue, aussi en Performance) ; elle a maintenant la taille
  de la fenêtre.
- **Tests** réussis : optimisation, menu_style, loading_screen, display_settings et les deux tests juridiques.
- **À tester** : petit PC, qualité Équilibré : les personnages de l'accueil s'arrêtent après quelques secondes, sans clignoter ; changer la
  taille de la fenêtre, entrer dans un monde et revenir. PC rapide : ils bougent toujours.

## 0.0.9.55 — Sol encore plus rapide sur un petit PC
#406 (sol plus rapide : le grain lu dans une petite image). Choix de l'utilisateur (23.12) : l'aspect du sol change un peu.
- **Petits grains et cailloux plats du gravier** : lus dans deux petites images de hasard (1 Mo en tout, faites une fois à l'accueil) au lieu
  d'être calculés pour chaque point de l'écran. Même style, mêmes couleurs, autre dessin de chaque grain. Les grandes taches, les mondes et
  les sauvegardes ne changent pas.
- **Gain** (Radeon 610M, Équilibré, ancien et nouveau sol à tour de rôle dans la même partie, deux passages) : forêt 61,2 → **54,9** et
  41,2 → **35,4 ms** par image (−10 et −14 %) ; départ −12 et −2 % ; tas de toutes les matières −8 et −7 %. Un seul passage : lac
  −8 %, montagne −7 %, rivière −4 %.
- **Répétitions** : aucune vue de haut. De très près, les grains sombres du sable revenaient tous les 34 cm : l'image est maintenant lue de
  biais pour eux ; ils sont un peu moins nombreux qu'avant sur le sable tout plat.
- **PC et Web** : comparés en captures (départ, forêt, toutes les matières) : même changement des deux côtés.
- **Tests** réussis : optimisation, contour_visee, mesure, smooth_terrain, menu_style et les deux tests juridiques.
- **À tester** : marcher en forêt et sur du gravier, regarder le sable, la terre et un rocher de près, puis de haut (voler) : rien qui se
  répète ni qui scintille.

## 0.0.9.54 — Mémoire et premières ouvertures
#405. Optimisation « sans compromis » : même monde, même image, mêmes sauvegardes. Mesures sur la carte rapide, avant → après.
- **Mémoire** : un monde rouvert prenait 370 Mo de trop (le plan de la graine, relu sur le disque, recopiait plusieurs fois les mêmes
  objets) : 1 071 → **703 Mo** ; après avoir joué, 1 132 → **747 Mo**. À l'accueil : + 15 Mo (modèles lus d'avance).
- **Première ouverture**, calcul dans l'image en cours : carnet 117 à 139 → **7 ms** (image la plus longue : PC bon marché 164 → 46 ms,
  PC rapide 135 → 19 ms), fabrication 8 à 12 → **2 ms**, inventaire 5 à 21 → **3 ms**. Tout est préparé derrière l'écran de chargement ou
  en arrière-plan ; les premières plantes et les premiers sons aussi.
- **Pas réglé** : la toute première fois sur un PC, la carte graphique prépare elle-même ses programmes : le premier arbre coupé fige encore
  l'image environ 160 ms, une seule fois (piste notée dans docs/idees/optimisation.md, 8.5).
- **Écran de chargement** : son plus long arrêt passe de 335 à **151 ms** (314 à 143 en rouvrant) ; il dure à peine moins (3,6 → 3,4 s).
- **Même monde** : plans de 4 graines et 1 440 surfaces de zones comparés à l'ancien code : 0 différence. 120 modèles d'arbres dessinés
  avec l'ancien et le nouveau code : 0 point différent. La première ouverture de chaque monde après la mise à jour refait son plan une
  fois (comme pour un monde neuf).
- **Corrigé** : dans les tout premiers mondes (0.0.5.15 et avant), l'herbe près des déserts avait un peu bougé en 0.0.9.53. Elle est de
  nouveau comme avant ; les 35 générations suivantes n'ont jamais été touchées (comparées une par une : 0 différence).
- **Vrais mondes** : des copies de 22 mondes du joueur, ouvertes par la 0.0.9.48 et par la 0.0.9.54 : même terrain, mêmes arbres,
  rochers, herbe et eau, mêmes zones sauvegardées. Seuls bougent les oiseaux, les grillons et, de quelques centimètres, des branches
  mortes et des cailloux : autant qu'en ouvrant deux fois la même version.
- **Bilan des versions 0.0.9.49 à 0.0.9.54** sur un PC bon marché (Radeon 610M, Équilibré) : en marchant 28,2 → **31,9** images par
  seconde, un tiers d'images trop lentes en moins (plus de 33 ms : 1 290 → 841) ; quand l'heure avance, départ
  31 → **39**, lac 22 → **29**, forêt 20 → **23**, rivière 26 → **29**. Tableau complet et choix qui restent :
  [optimisation.md](idees/optimisation.md), partie 8.
- **À tester** : ouvrir un monde, revenir au menu, le rouvrir ; dès l'arrivée, ouvrir le carnet, l'inventaire et la fabrication (aucun
  à-coup, rien de transparent ne reste à l'écran) ; couper un arbre ; pas, hache, eau et feu : mêmes sons ; quitter pendant un chargement.

## 0.0.9.53 — Herbe et cailloux en arrière-plan
#404. Optimisation « sans compromis » : même herbe, mêmes cailloux, même image, mêmes mondes.
- **Herbe et cailloux** : calculés par les fils de calcul (les autres cœurs du processeur) avec le terrain de la zone, au lieu de l'image en
  cours : 2,64 → **0,03 ms** par zone de 8 m. Tout ce que le joueur a changé (creusé, posé, herbe arrachée, gazon) est refait comme avant.
  Version Web sans fils : comme avant. Tri des cailloux : 0,55 → 0,29 ms par zone.
- **Même monde** : 2 313 colonnes de 7 mondes comparées à l'ancien code (241 268 carrés d'herbe, 19 380 cailloux) : 0 différence.
- **Objets au sol** (branches, cailloux, fruits…) : à chaque zone traversée en forêt, tout leur dessin était recalculé jusqu'à 8 fois ; il est
  maintenant gardé avec chaque objet : 7 à 8 → **0,6 à 0,7 ms** à chaque fois (environ 700 objets).
- **Carte et terrain au loin** : un carré de la carte déjà relevé pour le lointain est repris (11,4 → 2,8 ms par carré) ; les trous du
  lointain sous le terrain proche sont trouvés plus vite (0,25 → 0,03 ms par morceau). Mêmes images, octet par octet.
- **En marchant** (carte rapide, deux paires de mesures) : travail de fond 1,15 → **0,5 ms** par image ; images de plus de 17 ms : 53 → 36 et
  66 → 22 sur 2 279. Ouvrir un monde dure pareil.
- **Corrigé** : quand on arrivait dans une nouvelle zone pendant que la carte se dessinait, un carré pouvait garder pour toujours quelques
  rangées d'un autre (fines bandes fausses). Les carrés déjà faux se corrigent en rouvrant le monde.
- **À tester** : marcher vite tout droit dans un nouvel endroit (herbe et cailloux bien là, à leur place) ; arracher de l'herbe, creuser, poser
  un bloc, s'éloigner et revenir ; ouvrir la carte (O + M) après une longue marche.

## 0.0.9.52 — Arbres au loin et rochers plus légers
#403. Optimisation « sans compromis » : même image, même jeu, mêmes mondes. Mesures : Radeon 610M, qualité Équilibré.
- **Feuilles au loin et ombres des arbres** : l'effacement des feuilles collées à la caméra (à moins de 40 cm) était calculé pour chaque
  point de feuille, même à 150 m et dans la carte des ombres. Il ne reste que sur les arbres proches. Forêt −0,6 ms, rivière −0,4 ms ;
  aucun point de l'image ne change.
- **Rochers et cailloux** : chaque sommet est calculé une fois, au lieu de 5 à 6 fois. Forêt −0,6 ms, rivière −0,4 ms ; au plus 3 points sur
  2 millions changent de plus d'un niveau (sur 255).
- **Musique** : ses fichiers étaient cherchés sur le disque à chaque image (0,1 ms près de l'eau, jusqu'à 0,3 ms avant qu'un morceau
  commence) ; maintenant une seule fois.
- **Branches mortes au sol** : celles des zones qui s'éloignent sont retirées en un seul passage (à chaque zone de 8 m traversée :
  1,6 à 1,9 → 0,3 à 0,4 ms).
- **À tester** : en forêt, les arbres de près puis de loin et leurs ombres ; casser un rocher, ramasser un caillou ; marcher et ramasser des
  branches mortes ; la musique qui change selon le lieu.

## 0.0.9.51 — Animaux sans à-coups
#402. Optimisation « sans compromis » : mêmes animaux, même comportement, mêmes mondes, mêmes sauvegardes.
- **Trouvé** : la première fois qu'une sorte d'animal arrivait près du joueur, son fichier, ses matières et son modèle étaient tous
  préparés dans la même image ; une famille d'écureuils ou de pics lisait tous les arbres de son territoire à sa naissance.
- **Maintenant** : les fichiers sont lus en arrière-plan dès l'ouverture du monde, puis une chose est préparée par image, derrière
  l'écran de chargement et quand rien d'autre ne se construit ; le territoire des familles proches est lu un peu à chaque image.
  Un animal posé ne fait plus que compter son temps, et un modèle déjà prêt est repris au lieu d'en créer un autre.
- **Radeon 610M, en marchant** : à-coup le plus long des animaux 12 → **5 à 7 ms**, calcul 0,80 → **0,70 à 0,72 ms** par image.
- **Même comportement** : nouvel outil `.\tools\mesurer.ps1 -Animaux <ancien scripts\animals>` : l'ancien et le nouveau code vivent
  dans le même monde, avec le même hasard ; marche, nuit, coups, sol creusé, longs sauts, bord des lacs : 3 830 images comparées
  (place, but, vie, humeur… de chaque animal), 0 écart.
- **À tester** : se promener en forêt puis près d'un lac, le jour et la nuit : écureuils, pics, renards, rats et piranhas comme avant ;
  frapper un rat ; sortir du monde et y revenir.

## 0.0.9.50 — Ciel plus léger
#401. Optimisation « sans compromis » : même image, même jeu, mêmes mondes.
- **Trouvé** : le jour, tant que l'heure avance, Godot refaisait sans fin la carte des reflets du ciel (environ 4 ms par image sur
  la Radeon 610M), parce que le soleil dessiné dans le ciel était une lumière. Aucune mesure ne l'avait vu : elles figent toutes le jour.
- **Maintenant** : notre propre ciel (`shaders/sky.gdshader`, `scripts/nature/sky.gd` ; mêmes formules que celui de Godot).
  Le soleil qu'on voit avance toujours à chaque image ; ses reflets sont refaits chaque fois qu'il a avancé de 0,3 degré (toutes les
  secondes au lever, toutes les 3 s à midi), tout de suite au lever et au coucher, jamais quand le jour est figé.
- **Radeon 610M, qualité Équilibré, l'heure qui avance** : lac 24,4 → **26,3 images par seconde** (39,9 → 37,2 ms), forêt 22,7 → **24,1**
  (43,2 → 40,5 ms). La nuit et en « Toujours le jour » : pas de changement notable.
- **Même image** : à la même heure, au plus 1 point sur 4 000 change (presque tous d'un niveau sur 255), PC et Web, au bord du lac face
  au soleil. Quand l'heure avance, l'image est aussi proche de l'image exacte qu'avant, et plus proche au lever et au coucher.
- `mesurer.ps1` mesure aussi chaque endroit avec le jour qui avance (`endroit.<nom>.jour_qui_avance`).
- **À tester** : au bord d'un lac vers 7 h, à midi et vers 21 h 30 : le soleil et son reflet dans l'eau, comme avant ; sous l'eau,
  regarder vers le haut.

## 0.0.9.49 — Sol dessiné plus vite
#400. Première version d'optimisation « sans compromis » : **exactement la même image**, le même jeu, les mêmes mondes.
- Le shader du sol (`shaders/terrain_surface.gdshader`) ne calcule plus : le bord de la petite plage du départ pour tout le
  sol du monde, les cases de gravier trop loin pour compter, l'argile là où il n'y a que de la boue (et l'inverse), les taches
  de l'herbe sur la pierre nue, ni les petits détails des seuils quand ils ne peuvent plus rien changer.
- **En marchant** (trajet départ → forêt → lac, Radeon 610M, qualité Équilibré, deux mesures de chaque version en alternance) :
  28,9 → **31,5 images par seconde** ; images de plus de 50 ms : 7 → 0.
- **Temps d'une image** sur la Radeon 610M (le « PC bon marché »), qualité Équilibré : départ 25,9 → 23,6 ms (9 % de moins),
  forêt 44,9 → 40,5 (10 %), lac 38,9 → 32,4 (17 %), montagne 36,6 → 34,0 (7 %), rivière 33,5 → 32,1 (4 %). Qualité
  Performance : de 4 à 10 % de moins. Rendu Web : de 2 à 12 % de moins (mesuré sur une NVIDIA).
- **Même image** prouvée point par point (24 vues, deux cartes graphiques) : 3 points sur 8 millions changent d'un niveau sur 255.
- Nouvel outil : `.\tools\mesurer.ps1 -Sol essai.gdshader -Carte 1` compare deux versions du sol dans la même partie
  (`tools/mesure_sol.gd`).
- **À tester** : rien ne doit avoir changé ; regarder le gravier, un bord de lac et la plage du départ.

## 0.0.9.48 — Fin des Animaux : mesures et tests
Clôture de la série (choix de l'utilisateur, 23.12) : **rien ne change dans le jeu**. Les optimisations viennent dans les versions suivantes.
- **Tous les tests** passent sur GitHub.
- **Vitesse sur la Radeon 610M** (le « PC bon marché »), qualité Équilibré : mêmes images par seconde qu'en 0.0.9.21 (28 en
  marchant, 21 en jeu à l'arrêt), même mémoire (environ 1,2 Go en jeu). La carte graphique limite toujours, pas les calculs.
- **Animaux** : 1,2 à 1,4 ms par image, contre 0,7 en 0.0.9.21, avec environ deux fois plus de familles proches (25 contre 13).
- Le reste semblait 30 % plus lent que le 13.12 : la 0.0.9.21, remesurée le même jour, l'est tout autant. C'est le PC, pas le jeu.
- Détail et pistes : [optimisation.md](idees/optimisation.md), partie 7.

## 0.0.9.47 — Frapper les rats partout
Publiée. #398 (impossible de frapper des rats démons, en Survie comme en Créatif) et le mode « Frapper » (B + T).
- **Cause** (retrouvée dans le monde de l'utilisateur) : un animal n'était visé que si **sa famille** habitait à moins de 30 m
  environ. Les rats nous suivent bien plus loin (là, à 50 m de chez eux) : le clic creusait au lieu de frapper. Maintenant,
  seule compte la distance de l'animal lui-même.
- Une famille en chasse reste simulée de près tant qu'elle poursuit le joueur (avant : elle pouvait se figer très loin de chez elle).
- **Mode « Frapper »** : 5e case du clic gauche dans B + T, avec son image. À mains nues ou avec ce qu'on tient : seulement des
  coups sur les animaux ; rien ne se creuse, ne se casse, ne se coupe ni ne s'arrache. En Survie et en Créatif.
- Tous les mondes en profitent.
- Tests réussis : hostiles (12 nouveaux points), menu des actions, combat, armes, contour de visée, animaux, version.
- À tester : B + T → Frapper (l'image, les cinq cases) ; attirer des rats loin de chez eux et les frapper, à mains nues et au
  gourdin ; en « Frapper », cliquer sur le sol, un arbre, l'herbe : rien ne bouge.

## 0.0.9.46 — Rats démons plus faciles
Publiée. #397 (trop rapides, trop sautillants, durs à viser : de premiers ennemis, faciles à battre).
- **Le coup touche l'animal visé au moment du clic**, même s'il a bougé pendant le geste (0,37 à 0,52 s), s'il est encore à
  portée, devant nous et sans rien de solide entre les deux ; sinon, celui qu'on vise à l'impact, comme avant. Pour tous les
  animaux qu'on peut frapper (pas l'épieu lancé, qui vole vraiment).
- **Rats** : 2 m/s en chasse (avant : 3,1), environ 1,6 bond par seconde (avant : 2,75), une pause d'une seconde après une morsure
  ou un coup reçu, zone à viser de 27 cm (avant : 20).
- Vies (15), dégâts (1 ou 2) et nombre de mordeurs inchangés. Tous les mondes en profitent, mêmes familles.
- Tests réussis : hostiles (10 nouveaux points), combat, armes, animaux, gestes, difficulté, version.
- À tester : un groupe de rats la nuit dans une pinède, à mains nues, au gourdin, à l'épieu ; leur galop (les pattes glissent-elles ?).

## 0.0.9.45 — Au lit dans leur nid
Publiée. #395 (la nuit, l'écureuil et le pic restaient accrochés au tronc, dehors).
- **Cause** (reproduite dans un test) : ils n'entraient que dans un trou **fini** (3 jours de jeu pour la loge du pic, 2 pour le nid
  de l'écureuil), et le travail ne commençait qu'à notre première visite.
- **Maintenant** : ils y dorment dès que le trou ou le nid se voit ; le reste du travail l'agrandit. À la première rencontre, il
  est déjà commencé : même en arrivant en pleine nuit dans un coin nouveau, ils sont dedans.
- **Animaux posés avec un œuf** : eux aussi, s'il y a un arbre à moins de 8 m ; plusieurs au même endroit partagent le même nid.
  Gardé avec le monde.
- L'arbre du nid coupé : ils le refont ailleurs depuis le début (dehors en attendant qu'il se voie).
- Le trou et le nid commencent plus grands (l'animal y tient). Tous les mondes en profitent, mêmes familles.
- Tests réussis : nids_nuit (nouveau), pics, écureuils, animaux, fiche, sauvegarde, version.
- À tester : T87, la nuit, au gros tilleul (X 130, Z 320) ; un coin jamais visité, la nuit ; un œuf d'écureuil et un de pic posés
  le jour près d'un arbre, puis attendre la nuit.

## 0.0.9.44 — Anciens mondes rangés
Publiée. #396 (« Versions sécurisées » regarde aussi les animaux ; règle de l'utilisateur, 22.12).
- **Un monde est ancien** si son terrain **ou une de ses espèces d'animaux** est d'une version plus ancienne que celle du jeu.
  Une espèce absente ne compte pas : elle prend la version actuelle à l'ouverture.
- Tout suit : rangement dans « Versions sécurisées », « ! » jaune, « Cacher les anciens mondes », et le message à l'ouverture,
  qui dit maintenant ce qui est ancien (le terrain, ou quels animaux).
- **Un ancien monde ramené dans « Par défaut » y reste visible**, même avec « Cacher les anciens mondes » (avant : caché).
- Rien ne change dans les mondes : seul leur dossier est déplacé.
- Tests réussis : listes de mondes, gestion des mondes, menus, réglages, sauvegarde, version.
- À tester : Mes mondes (T75 à T77 et T79 à T85 partent dans « Versions sécurisées », T86 à T88 restent) ; ouvrir T84 et lire le
  message ; le ramener dans « Par défaut » : il y reste.

## 0.0.9.43 — Dossiers rangés
Publiée. #392, seconde moitié (finie). **Rien ne change dans le jeu.**
- **Scripts** : 93 fichiers sortis de `scripts/` et rangés en neuf sous-dossiers (menus, player, animals, items, terrain, nature,
  world, sounds, diagnostic) ; les 1 078 chemins écrits ailleurs (code, tests, outils, scripts Blender, docs) suivent.
- **Sons** : les 273 fichiers de `assets/sounds/effets/` rangés en dix thèmes (pas, terrain, bois, eau, feu, nature, animaux, objets,
  combat, corps) ; la liste est dans FOLDERS de game_sounds.gd, et un test vérifie qu'aucun fichier n'est oublié ou mal rangé.
- **Guide** : ce fichier garde la série 0.0.9 et le guide (535 Ko → 90 Ko) ; le détail des séries 0.0.2 à 0.0.8 est dans
  `docs/anciennes-versions/`, un fichier par série, sans rien perdre.
- Le cache de Python (`__pycache__`) n'est plus proposé à l'envoi.
- Trois tests des menus (launcher, sliders, layout_lines) ne lisent plus le monde en arrière-plan : fermés pendant cette lecture,
  le premier échouait sur GitHub (0.0.9.42), les deux autres y affichaient une erreur. Le jeu n'est pas touché : menus fermés 154 fois à des moments différents, aucun blocage.
- Vérifié : chaque script, scène et son se charge, chaque chemin écrit dans le code existe ; les 144 tests.
- À tester : les sons (pas sur chaque sol, hache, pioche, eau, feu, animaux), et un monde existant.

## 0.0.9.42 — Le code du monde découpé
Publiée. #392, première moitié. **Rien ne change dans le jeu** : mêmes mondes, mêmes sauvegardes, même génération.
- `scripts/world.gd` (12 976 lignes, 613 fonctions) devient huit fichiers par thème dans `scripts/world/` : base et lumière,
  terrain et eau, rochers et décor, arbres et bois, objets, animaux, survie (vie, feu, armes, sons), partie (écran, viser,
  sauvegarde). Chacun s'appuie sur le précédent, comme les menus (app.gd) ; détail dans ORGANISATION.txt.
- Vérifié par un outil : les 1 314 morceaux de l'ancien fichier (fonctions, constantes, variables) et tous les commentaires y
  sont, mot pour mot ; seuls s'ajoutent 62 « relais » (une partie d'avant qui appelle une partie d'après).
- Vitesse mesurée avant et après (trajet et jeu, PC et réglages Web) : les mêmes (60 images par seconde aux
  deux passages sur la RTX 4070 ; ouverture en réglages Web : 0,99 s de travail avant, 1,01 s après, en moyenne de trois).
- Tests : les 144 tests ; un nouveau (monde_parties) surveille les relais ; trois tests des menus ne se ferment plus pendant
  que le monde se lit en arrière-plan ; le test des animaux ne rate plus par hasard (un écureuil saisi en plein saut).
- À tester : jouer normalement quelques minutes (creuser, couper un arbre, ramasser, animaux, feu, sauvegarder et rouvrir).

## 0.0.9.41 — Ombres au loin
Publiée. #393 (taches noires et floues dans le feuillage, surtout en marchant, avec les ombres « Loin » et « Très loin »).
- **Cause** : l'assombrissement des coins (occlusion à l'écran) prenait les couches de feuilles superposées pour des creux
  profonds et les noircissait ; calculé d'après l'image, il changeait à chaque pas. Les ombres du soleil n'y étaient pour rien.
- **Correction** : il s'efface maintenant de 8 à 25 m (avant : de 50 à 300 m), avec un rayon et une force plus petits. De près,
  les coins, les galeries, le pied des arbres et des rochers restent assombris (comparé : presque pareil).
- Mesuré au même endroit que la capture de l'utilisateur, sur 14 pas : 0,37 % de l'image noircie avant, 0,02 % après
  (tools/capture_feuillages.gd).
- Tests réussis : coins sombres, menus, version.
- À tester : marcher vers une forêt, à la même heure (20h39), en regardant les arbres à gauche et à droite.

## 0.0.9.40 — Boussoles des animaux
Publiée. #391 (boussoles des animaux, aspect « bois et ambre », cercle et aiguille en laiton : choix de l'utilisateur, 22.12).
- **La boussole des animaux** remplace le détecteur (les mondes gardent le leur, il change seulement d'aspect et de nom). En main,
  elle s'affiche en haut de l'écran et montre **tous les animaux en même temps** (demande de l'utilisateur) : une aiguille par
  espèce, vers le plus proche de chacune, sa petite image au bout ; les aiguilles tournent aussi dans la main.
- **Tab : tous (la patte), ou un animal**, pris en compte aussitôt : son image au centre, sa distance dessous. Les autres restent
  visibles ; si deux aiguilles sont au même endroit, celui qu'on a choisi passe devant (tous : le plus proche devant).
  La liste en images se montre 2,5 s, avec les distances ; en gris : absent de ce monde. **Clic droit** : elle reste ouverte,
  molette ou Tab, un clic la ferme. Touche modifiable dans Contrôles ; le choix est gardé avec le monde.
- **Une boussole pour chaque animal** (sept), qui ne montre que lui. Créatif, onglet Animaux : une seule case ; son « + » met
  les sept boussoles à la place des œufs.
- Partout : images, détails, carnet, en main, au sol, à ramasser. Un seul modèle 3D pour les huit (3 000 triangles, fait dans
  Blender : sources_blender/boussole/), seule l'image du centre change. En Survie : plus tard, en laiton (0.1.5).
- Tests réussis : detecteur_animaux (41), inventaire, carnet, contrôles, mains, animaux, menus.
- À tester : Créatif, onglet Animaux, la boussole au bout ; tourner sur soi ; Tab plusieurs fois ; clic droit puis molette ;
  le « + ».

## 0.0.9.39 — Arriver chez Nekoshi
Publiée. #394 (l'œuf de Nekoshi nous déposait trop près), signalé par l'utilisateur le 22.12.
- **L'œuf de Nekoshi** (clic droit, puis clic droit encore) nous dépose à **12 m** de lui, le regard vers lui. Avant : 2 m, alors
  qu'il fuit à 3 m ; sa première rencontre, comptée une seule fois à moins de 10 m, était gâchée (20 % au lieu de 50 %).
- **Une place libre** : ni dans l'eau, ni dans un trou, un rocher, un arbre ou un bloc, ni en pente raide ; de préférence d'où on
  le voit. Sinon un peu plus loin (17 m au plus), jamais plus près. C'est sa vraie place du moment, même s'il était très loin.
- **La Ronronnelle** : il la voit à **7 m** (avant 4,8 m), et vient s'il nous accepte (certains jours, non).
- Les mondes où la rencontre est déjà faite restent tels quels (choix de l'utilisateur).
- Tests réussis : brioche (54, dont l'arrivée, la rencontre et les 7 m), et ceux des animaux.
- À tester : Créatif, œuf de Nekoshi dans un nouveau monde, deux clics droits ; s'accroupir et avancer (O + A : 50 %), puis
  prendre la Ronronnelle et attendre à 6 ou 7 m.

## 0.0.9.38 — Créatif : le clic droit pose un seul objet
Publiée. Signalé par l'utilisateur le 22.12.
- **Un objet pris dans une sorte du « + »** (bois, cailloux, pommes) : le clic droit en posait 99. Il en pose **un seul**, comme les
  autres objets du catalogue ; clic droit directement sur une sorte : un de plus dans l'inventaire (avant : 99).
- **Pas de « 99 »** sur un objet pris dans le catalogue. Il ne s'épuise pas : après des clics droits, un clic gauche pose
  toujours 99. Un tas repris dans une case de l'inventaire montre son nombre, comme avant.
- **Lâché hors de la fenêtre** : un seul tombe au sol (avant : les 99).
- Les anciens objets « illimités » déjà rangés deviennent de vraies piles de 99 à l'ouverture de l'inventaire.
- Tests réussis : inventory_more (de vrais clics sur les cases, catalogue et « + »), inventory, et ceux qui touchent à l'inventaire.
- À tester : Créatif, onglet Bois, « + » d'une branche, prendre une sorte, clics droits puis clic gauche dans la grille.

## 0.0.9.37 — Les écureuils dans leur arbre
Publiée. #371 (écureuils au trou), avec d'autres animations (choix de l'utilisateur du 22.12).
- **Leur trou** (la loge finie d'un pic, ou leur nid de feuilles) : le soir, ils grimpent en tournant autour du tronc
  jusqu'au bon côté et à la bonne hauteur, y entrent et y dorment. Le matin : la tête sort, puis ils redescendent la tête en
  bas et s'étirent. Aucun arbre n'est creusé.
- **En fuite** : dans leur trou s'il est à moins de 11 m ; ils sortent la tête pour regarder, et redescendent quand on
  s'éloigne. Un arbre coupé : ils en tombent, sans mal.
- **Noisettes** : ils grattent la terre, en trouvent une, la portent dans la gueule et la rentrent, ou l'enterrent plus loin.
- **Autres gestes** : toilette du museau, étirement, se poursuivre à deux puis jouer, la queue qui fouette (avec un cri) pour
  prévenir les autres quand on approche. Pour descendre d'un arbre, ils ont toujours la tête en bas.
- Rien de tout cela n'est enregistré ; les mondes et les familles ne changent pas.
- Tests réussis : ecureuils (nouveau, 27, avec six tirages différents), animaux, pics, brioche, brioche_celeste, balle,
  gestes, difficulte, hostiles, detecteur_animaux, modeles_gardes, sons, optimisation, menu, prototype, history_resume,
  public_launcher ; tous les tests sur GitHub (cette version). Images regardées : trou, nid, noisette, gestes.
- À tester : le soir, près d'un arbre à écureuils (nid ou trou de pic) ; le matin au même endroit ; s'approcher vite d'eux
  près de leur arbre ; les regarder de loin le jour (noisettes, poursuites) ; couper leur arbre.

## 0.0.9.36 — Vrais gestes avec les animaux
Publiée. #364 (vraies animations, tous les gestes), choix de l'utilisateur du 21 et du 22.12.
- **Caresser** (clic droit, main vide) : la main se tend, l'animal vient s'y mettre de profil, elle se pose sur sa tête et
  suit vraiment son dos, plusieurs fois ; il ferme les yeux. La vue se baisse un peu, doucement, puis revient ; elle suit
  l'animal, sauf si la souris bouge. Marcher ou regarder ailleurs arrête le geste. Vu de dos : le corps se penche, le bras
  va au même endroit, la vue passe un peu sur le côté.
- **Le renard** : on voit toujours la main essayer. Peu en confiance, il la regarde venir et s'en va ; en très grande
  confiance (70 %), il reste et se laisse caresser (nouvelle animation).
- **Donner à manger** : la nourriture dans la paume, tendue ; il vient la prendre dans la main (avant : elle disparaissait).
- **Agiter la pelote** : le bras l'agite vraiment ; **poser un animal** (Créatif) : les deux mains s'ouvrent, il grandit.
- L'effet (confiance, son, repas) tombe quand la main le touche ; un cadeau de Nekoshi s'ouvre après la caresse. Un animal
  caressé n'est plus dérangé quand un autre de sa famille s'enfuit.
- Première personne : un vrai bras (avant-bras et bras), le poignet plie. Écureuil et renard : de vraies paupières (ils
  clignent des yeux).
- Tests réussis : gestes (nouveau), animations, animaux, armes, balle, bras, brioche, brioche_celeste,
  detecteur_animaux, difficulte, fixes_089, history_resume, hostiles, mains, menu, modeles_gardes, pics, prototype,
  public_launcher, sac, squelette, views.
- À tester : clic droit, main vide, sur Nekoshi, un écureuil, un renard (peu, puis très en confiance), en première personne
  et de dos ; tendre une noisette, une pomme, la Ronronnelle ; agiter la pelote ; poser un animal du Créatif.

## 0.0.9.35 — Nekoshi tout refait
Publiée. #388 (apparence de Nekoshi), piste 1 choisie par l'utilisateur le 22.12 (docs/idees/animaux/nekoshi-3-pistes.png).
- **Son allure** : petit céleste blanc à grosse tête, petites touffes aux joues, grands yeux ambre, étoile d'or au front,
  petit corps rond, vraies pattes courtes avec leurs coussinets, touffes grises au bout des oreilles, bout de queue gris, une
  tache brune et une grise. Environ 46 cm au bout des oreilles.
- **Fourrure** : de vrais poils courts, en quatre couches (85 000 triangles en tout, choix de l'utilisateur : vers 80 000), de
  près seulement (9 m ; Web : 5 m) ; au loin, un modèle simple de 3 500 triangles, couronne comprise.
- **Couronne** : la même, plus large, plus d'or (bandeau plus haut, bords, arceaux et fleurons plus épais). La vraie : #368.
- **15 animations refaites** : couché, assis, debout, marche, course, manger, dormir, se frotter, sursauter, feuler, trois
  caresses (il pétrit le sol, s'étire en bâillant, roule sur le côté), jouer (il se tapit, bondit, tapote la balle, roule :
  tout content, jamais fâché) et le bâton céleste.
- **Personnage jouable** : le même Nekoshi (avant : un vieux modèle couché, sans animation, et un dessin dans le menu) : il
  se tient debout, marche, court en petits bonds, se couche quand on se baisse. Un fichier de moins.
- Mesuré (Radeon 610M, tout près) : 0,35 ms de plus par image avec la fourrure, PC et Web. Web : le blanc est un peu adouci (le
  soleil l'y brûlait).
- Tests réussis : animaux, animations, balle, brioche, brioche_celeste, carnet, character, character_voices, history_resume,
  mains, menu, menu_style, modeles_gardes, optimisation, prototype, squelette.
- À tester : aller voir Nekoshi de près (fourrure, yeux, couronne) ; le caresser trois fois ; lui lancer la balle ; le regarder
  dormir la nuit ; Paramètres → Personnage → Nekoshi, puis vue de dos (marcher, courir, se baisser) ; l'accueil.

## 0.0.9.34 — Balle de fibres
Publiée. #380 (balle de fibres lancée ; écureuils et renard jouent), choix de l'utilisateur du 21 et du 22.12.
- **Fabriquer** : O + F → Assembler → Balle de fibres : 5 fibres du même type et 1 ficelle (Créatif : onglet Équipement ;
  carnet de route : case « Balle », à côté de la pelote).
- **Lancer** : en main, clic droit : un clic court, 5 m ; maintenu, l'anneau se remplit et elle va plus loin, au plus fort en
  6 s (environ 25 m sur du plat). Elle vole, rebondit, roule dans l'herbe et s'arrête ; dans l'eau, elle flotte. R : la
  ramasser ; J : la poser sans la lancer.
- **Nekoshi** court après, l'attrape, joue avec, la pousse et recourt après, ou la rapporte aux pieds de qui il aime bien.
- **Écureuils et renards** jouent aussi, avec la balle et devant la pelote agitée, jamais l'air fâché (nouvelles
  animations). Sans confiance, ils n'osent venir que si la balle est loin du joueur. Un renard très en confiance la
  rapporte aussi. Trois animaux au plus à la fois ; pas les sphères, le pic, ni les hostiles.
- **Cadeau de Nekoshi** (demande de l'utilisateur) : toutes les 12 heures réelles au plus, donc deux par vrai jour (avant :
  un par journée de jeu, toutes les 24 minutes) ; toujours très grande confiance et 50 objets au plus.
- Code : scripts/animals/thrown_ball.gd (vol calculé, un seul objet dessiné), « La balle de fibres » dans animals.gd et world.gd ;
  rien de nouveau dans les sauvegardes (la balle est un objet au sol, même en l'air ou tenue par un animal).
- Tests réussis : balle (nouveau), animaux, animations, armes, brioche, brioche_celeste, carnet, crafting, detecteur,
  detecteur_animaux, difficulte, history_resume, hostiles, inventory, mains, modeles_gardes, pics, prototype, sons, squelette.
- À tester : lancer court puis 6 s ; Nekoshi qui la rapporte ; un écureuil et un renard ; la balle dans l'eau.

## 0.0.9.33 — Sphères plus fortes, chocs plus rares
Publiée. Suite de #383 (sphères), demande de l'utilisateur du 22.12.
- **Dégâts** : 6 points par choc au lieu de 2 (3 en facile, 9 en difficile ; en paix et céleste, elle ne se fâche pas).
- **Moins souvent** : une charge toutes les 3,5 s environ au lieu de 1,8 s. Elle dépasse le joueur de 7 m au lieu de 3
  (moins si l'eau, un trou, un rocher ou une pente l'en empêche) et roule un peu plus vite (7 m/s au lieu de 6).
- **Élan** : frappée de tout près, elle roule d'abord en arrière (6 m du joueur), marque un temps, puis charge.
- Mêmes familles, mêmes mondes : seul le combat change.
- Tests réussis : combat, animaux, detecteur_animaux, prototype, history_resume.
- À tester : Survie, frapper une sphère : elle recule, s'arrête, fonce ; un pas de côté suffit à l'éviter ; touché : 6
  points de vie en moins (difficulté moyenne) et elle continue loin derrière nous avant de revenir.

## 0.0.9.32 — Grandes sphères
Publiée. #383 (sphères bien plus grosses et plus nombreuses). Tous les tests sur GitHub ([tests]).
- **Taille (choix de l'utilisateur)** : 1,5 m de haut (3 fois plus ; les petites à proportion), dans tous les mondes
  (dessin et taille seulement : mêmes familles). Visée, portée de « roule » (comptée depuis son bord), marches, chute et
  fuite suivent la taille.
- **On ne la traverse plus** : calme, une sphère repousse le joueur à son bord (glisse contre les pentes et les murs) ;
  fâchée, sa charge nous roule toujours dessus.
- **Nombre** : environ 2 fois plus de familles (63 au lieu de 30 dans le monde d'essai), plus serrées, seulement dans les nouveaux mondes (sphere version 2) ; les mondes
  existants gardent leurs sphères.
- Tests réussis : combat, animaux, contour_visee, detecteur_animaux, perf_guard, puis tous sur GitHub.
- À tester : nouveau monde (Créatif), onglet Animaux, poser un œuf de sphère : elle fait 1,5 m, lisible et pas effrayante ;
  marcher dedans : on est repoussé ; Survie, la frapper : elle fonce et roule sur nous ; dans un pré, plusieurs sphères.

## 0.0.9.31 — Touches et barres d'Attributs
Publiée. #384 (touches de vitesse et zone rouge), refait à la demande de l'utilisateur (« vraiment lié »).
- **Une seule valeur** : ↑ ↓ + A (ou seules) font bouger toutes les barres de déplacement de Paramètres → Attributs
  (Marche, Courir, Se baisser, Voler) ; + W : Marche et Se baisser ; + Ctrl : Courir et voler vite ; + clic : intervalles
  de casse et de pose (mode développeur). Champ et curseur bougent en direct ; enregistrées avec le monde.
- **Limites** : chaque barre s'arrête net au bord du rouge dans un monde par défaut (Voler n'y bouge pas : pas de partie
  blanche), au bout de la barre en mode développeur. ⌫ + touche : ces barres par défaut ; ⌫ deux fois : toutes.
- Plus de multiplicateurs à part : « Vitesses actuelles », « Vitesse maximale » et « Vitesse minimale » enlevées (anciennes
  valeurs ignorées ; un monde développeur qui avait des vitesses actuelles repart des barres). La nage suit la barre Avancer.
- Tests réussis : speed_change, speed_targets, current_speeds, fly, controls_groups, eye_height, settings_walk,
  attributes, attributs_mondes, web_speed, swim, settings_files, controls.
- À tester : monde par défaut, Échap → Paramètres → Attributs ouvert, puis en jeu ↑ + W tenu : la barre Avancer monte
  et s'arrête net au bord du rouge ; ↓ + Ctrl : Courir descend jusqu'à l'autre bord ; ⌫ deux fois : tout revient.

## 0.0.9.30 — Vitesses et gros bois
Publiée. #384 (touches de vitesse et zone rouge), #390 (grande branche cassée à la main).
- **Vitesses (#384, demande de l'utilisateur)** : les touches de vitesse (↑ ↓ + A, W, Ctrl) sont reliées aux barres de
  Paramètres → Attributs : la vitesse réelle (attribut × réglages des touches) s'arrête au bord du rouge de sa barre
  (±10 % du défaut) hors mode développeur, au bout de la barre en mode développeur. Baissé et en vol : bornés de même
  (en vol, hors mode développeur : la vitesse par défaut). En partie, en mode développeur : plus de rouge sur les barres.
- **Gros bois à mains nues (#390, choix de l'utilisateur)** : en Survie, sans hache, casser un bois de 15 cm ou plus fait
  un peu mal aux mains (1 à 3 points, petit mot), en plus des dégâts d'une chute de bois.
- **Petite branche (#390)** : une branche de moins de 15 cm qu'on coupe se pose à côté du joueur (0,9 m au moins), jamais
  sur lui ; les grosses branches, les arbres entiers et les tiges de noisetier tombent toujours comme avant.
- Tests réussis : speed_targets, speed_change, current_speeds, web_speed, tools, tree_fall, attributes,
  attributs_mondes, controls.
- À tester : monde par défaut, ↑ + A, puis ↑ + W et ↑ + Ctrl tenus longtemps : la vitesse plafonne vite (Paramètres →
  Attributs : jamais au-delà du blanc) ; mode développeur : barres sans rouge, on va beaucoup plus vite. Survie, mains
  vides : couper une branche de 15 à 40 cm (petit mot, un peu de vie en moins) ; une fine branche au-dessus de soi : elle
  tombe à côté.

## 0.0.9.29 — Détecteur d'animaux
Publiée. #377 (détecteur d'animaux).
- **Détecteur (#377, choix de l'utilisateur)** : un orbe ambre au bout de l'onglet Animaux du Créatif, après les œufs
  (même forme que l'orbe de retour). En main : une boussole en haut de l'écran, avec l'image de l'espèce la plus
  proche (nom au survol), une flèche qui suit le regard et la distance en mètres. Clic droit : l'espèce suivante, un
  peu plus loin, autant de fois qu'on veut, puis on revient à la plus proche ; jamais posé (J : le poser).
- Léger : la recherche 4 fois par seconde (animaux déjà simulés à leur vraie place, sinon le centre de leur
  territoire), seule la flèche tourne à chaque image (scripts/animals/animal_detector.gd).
- Aussi : détails de l'objet, case du carnet sous la fiche d'animal, en main et au sol.
- Tests réussis : detecteur_animaux (nouveau), detecteur, animaux, inventory, inventory_more, carnet, mains,
  return_orb, menu_style.
- À tester : Créatif → onglet Animaux → l'orbe ambre au bout ; en main, tourner sur soi (la flèche suit) ; clic droit
  plusieurs fois (image et distance changent) ; le poser (J) et le ramasser.

## 0.0.9.28 — Plus d'animaux
Publiée. #378 (animaux 2 à 3 fois plus nombreux).
- **Nouvelles versions d'apparition** (seulement les nouveaux mondes ; les mondes existants gardent leurs animaux) :
  écureuil 3, pic 2, renard 2, rat démon 2, piranha 2. Version légère : 2,5 fois plus de familles (surface par famille
  ÷ 2,5, bornes par monde × 2,5), écart entre deux familles ÷ 1,6, groupes inchangés (animal_species.gd,
  density_info). Sphères : plus tard, avec leur nouvelle taille (lot élevé) ; Nekoshi : toujours un seul.
- Mesuré sur 3 graines : écureuils × 1,85 à 2,25 (les noisetiers limitent), pics et renards × 2,5, rats démons × 2,5 à
  2,6, piranhas × 1,9 à 2,7 (les lacs limitent). Simulation proche : 0,23 ms par image (10 familles, 31 animaux) ;
  tirage à l'ouverture : 0,16 s ; animaux.bin : environ 46 octets par famille simulée.
- Tests réussis : animaux, pics, combat, brioche, brioche_celeste, difficulte, world_mode, web_save.
- À tester : créer un **nouveau** monde et se promener en forêt, au bord des forêts, dans les pinèdes et près des lacs ;
  un ancien monde : autant d'animaux qu'avant. Images par seconde sur le PC bon marché : à mesurer.

## 0.0.9.27 — Nekoshi, les œufs, le gland et les vitesses
Publiée. #388 (le nom), #389 (gland), #384 (attributs) ; aussi les tests GitHub de 0.0.9.26 corrigés.
- **Nekoshi (#388)** : Brioche s'appelle Nekoshi dans tous les textes du jeu (« Nekoshi céleste » compris). Le nom
  interne `brioche` reste (code, sauvegardes, sons, modèle) : rien ne change dans les mondes. Son apparence : plus tard.
- **Œufs (choix de l'utilisateur, 21.12)** : les animaux de l'onglet Animaux du Créatif s'appellent « Œuf de … »
  (même dessin rond) ; ceux des célestes (écureuil, pic, Nekoshi) ont un anneau et une lueur dorés
  (sources_blender/animaux/portraits.py).
- **Gland (#389)** : vert dessous, cupule brune, dans l'œuf de l'écureuil et sur le personnage Écureuil (jeu et menu).
- **Vitesses (#384)** : hors mode développeur, « Tout plus vite » × « Marche / Course plus vite » reste à 150 % au
  plus (avant : jusqu'à 225 %) ; en quittant le mode développeur, tout revient aussitôt dans 75 à 150 %.
- Test des animaux : chaque espèce comparée à sa propre marche (le renard monte 45 cm) ; il échouait parfois sur GitHub.
- Tests réussis : animaux, speed_targets, current_speeds, speed_change, brioche, brioche_celeste, character,
  inventory, menu_style.
- À tester : Créatif → onglet Animaux (noms « Œuf de … », anneaux dorés, gland vert) ; près de Nekoshi (messages) ;
  ↑ + A puis ↑ + W tenus longtemps : on ne va pas plus vite qu'avant ↑ + W seul.

## 0.0.9.26 — Vrais sons du pic et de la ficelle
Publiée. #376 (sons du pic), #382 (son de fabrication du sac). Sons CC0 de Freesound, téléchargés par l'utilisateur.
- **Pic (#376)** : 3 rafales de tambour (oiseaux du fond et grondement retirés) et 3 cris (grand pic) ; avant : fabriqués
  par le jeu.
- **Ficelle (#382)** : une fine ficelle qu'on noue (« ficelle_1 à 3 ») pour Ficeler, Relier, Nouer et la pelote, à la
  place des grosses cordes (« serrer_lien », gardé pour rien d'autre aujourd'hui).
- Crédits : assets/sounds/CREDITS.txt ; découpe : tools/sons/decouper_sons.py, lot « pic_ficelle ».
- Tests réussis : sons, sons_prets, pics, crafting, brioche_celeste ; tous les tests sur GitHub ([tests]).
- À écouter : près d'un pic (forêt, le jour) ; un pic tapé (son cri) ; O + F → Nouer (sac en filet), Ficeler, la pelote.

## 0.0.9.25 — Mieux voir Brioche de près
Publiée. #367 (mieux voir Brioche).
- **Se baisser encore (#367)** : baissé, Maj + Y + ↓ descend les yeux jusqu'à 75 cm de plus (0,8 m par seconde),
  Maj + Y + ↑ les remonte ; en se relevant, c'est oublié. Deux nouvelles actions dans Paramètres → Contrôles →
  Mouvements (« Baissé : descendre encore », « Baissé : remonter »), Y par lettre comme « Se baisser ».
- Pas encore : le corps vu de dos ne s'assied pas (les animations viendront avec #364).
- Tests réussis : crouch_mode, key_combos, controls, controls_groups, run, crouch, speed_change, views, et les tests qui
  lisent la liste des touches. launcher et layout_lines : tous leurs contrôles passent, mais une erreur de shader
  s'affiche en fermant le test (le monde chargé en arrière-plan coupé à la sortie ; pas lié à cette version).
- À tester : près de Brioche, Y (baissé) puis Maj + Y + ↓ maintenu, puis Maj + Y + ↑ ; relâcher Y : debout.

## 0.0.9.24 — Fiche d'un animal entière à l'écran
Publiée. #372 (fiche O + A coupée).
- **Fiche (#372)** : placée à droite, dans les bords de l'écran (plus jamais dehors), et réduite si elle est plus
  grande que lui (grand texte, petite fenêtre). Mesurée sans fenêtre en 1280 × 720 et en 1280 × 800 (un écran de
  2000 × 1250 donne 1280 × 800 dans le jeu), texte de 1 à 3 fois : toujours entière.
- Pas fait : les sons du pic (#376) et de la ficelle (#382) : aucun son libre (CC0) trouvé sur BigSoundBank ;
  OpenGameArt refuse les robots, Wikimedia surchargé : à chercher autrement.
- Tests réussis : animaux (nouveau contrôle : fiche entière), prototype, history_resume.
- À tester : O + A sur un animal, en plein écran et dans une petite fenêtre : la fiche se voit en entier.

## 0.0.9.23 — Animaux : le temps de manger ; la pelote
Publiée. #381 (temps entre deux bouchées), #380 (1re partie : la pelote), #371 (grignotement en rafales).
- **Nourrir (#381)** : l'animal mange ce qu'on lui donne pendant 3,5 à 5 s (réglable par espèce, « eat_time ») ; un
  clic droit avec sa nourriture pendant ce temps ne donne rien et ne pose rien : « Écureuil mange encore. »
- **Grignoter (#371)** : tous les animaux qui ont un son « mange » (écureuil, Brioche, renard, rat démon) grignotent
  par petites rafales tant qu'ils mangent (les 2 plus proches, à moins de 9 m), plus seulement une fois au début.
- **Pelote (#380)** : en main, un clic droit ne la pose plus jamais (poser : J) ; Brioche est visé largement (devant
  soi, à moins de 3,5 m) ; sans lui : « Agitez la pelote devant Brioche ».
- Tests réussis : animaux, brioche, brioche_celeste, prototype, history_resume.
- À tester : donner une noisette à un écureuil puis cliquer de nouveau tout de suite ; écouter un animal qui mange ;
  pelote en main, clic droit à côté de Brioche ou sur le sol.

## 0.0.9.22 — Windows : nom de l'auteur dans le programme
Publiée. Demande de l'utilisateur (un ami ne pouvait pas lancer le jeu).
- **Programme Windows** : éditeur « Oshidori99 », description et copyright (export_presets.cfg) ; l'icône OrbMeka y
  était déjà. Windows peut encore bloquer le jeu : seule une signature l'évite.
- **Faire accepter le jeu** : docs/idees/windows-confiance.md (signalement gratuit à Microsoft à chaque version ;
  signature Microsoft impossible pour un particulier en Suisse ; certificat classique payant).
- **Web** : le message « Cross-Origin Isolation / SharedArrayBuffer » vient d'une page sans l'option itch.io, d'un
  index.html ouvert sur le PC ou de Safari : jouer sur la page itch.io avec Chrome, Edge ou Firefox.
- Tests réussis : prototype, history_resume, menu, web_fixes.
- À tester : clic droit sur OrbMeka.exe → Propriétés → Détails (« Oshidori99 », copyright).

## 0.0.9.21 — Plus rapide (optimisation, 2e partie) ; fin de la série Animaux
Publiée. #327 (2e partie : D2, F3, F9, F4, S7, F6, F8) ; milestone 0.0.9 fermée.
- **Rouvrir un monde (D2)** : l'état de la graine préparée (montagnes, lacs, rivières, crevasses, grottes) est gardé
  dans un cache à part (user://cache/graines/, 1,7 Mo, 4 au plus, jamais dans le dossier du monde) et relu en 0,2 s au
  lieu de 1,3 s. Radeon : rouvrir 3,52 → 2,04 s. Il ne remplace jamais la graine : même état au bit près, ignoré s'il
  est abîmé ou d'une autre graine (tout recalculé). Reste : l'écran de chargement s'arrête environ 0,3 s en l'écrivant
  ou en le relisant.
- **Création du monde** : les familles d'animaux de tout le monde sont tirées pendant l'écran de chargement, une espèce
  par image (avant : 160 ms d'un coup) : 0,26 → 0,13 s.
- **Fermer un monde juste ouvert** : 0,7 → 0,05 s (la préparation des sons s'arrête au son en cours).
- **En vol** : le gel de 630 ms de la 0.0.9.20 a disparu (40 ms au plus). En marchant : image la plus longue 64 → 53 ms
  (objets reposés 1,5 ms par image au plus, cailloux et arbres plus légers, S7).
- **Petits calculs gardés** (F3, F4, F6, F8, F9) : arbres et rochers d'une zone, hauteurs et « zone plate » par
  colonne, surfaces par colonne, file du lointain, formes des arbres. Gains réels dans docs/idees/optimisation.md
  (F6 et F9 : aucun gain mesurable).
- **Mesures** : l'outil note maintenant chaque image gelée (plus de 150 ms) et les shaders préparés pendant elle
  (« gel_N ») ; docs/mesures/0.0.9.21_radeon-610m_pc_balanced_bilan.txt.
- Corrigé : la barre « Trouver » est aussi chronométrée (mesure_test). Corrigé aussi (tests GitHub) : un écureuil qui grimpe se
  pose au sol au pied du tronc (il redescendait jusqu'à 21 cm au-dessus sur une pente) ; le corps montre le geste de la
  main dès sa première image (0.0.9.20, joueur à l'arrêt).
- Tests réussis (PC, sans fenêtre) : plan_graine (nouveau), loading_screen, workers, surface_job, trees, tree_fall,
  world_consistency, smooth_terrain, forests, carte, fly, gravite, cliff_fall, optimisation, sticks, plants,
  loaded_edge, animaux, settings_files, security_cleanup, world_save, mesure, rock_place, breaking, detecteur, sons,
  sons_prets, musique ; tous les tests sur GitHub ([tests]).
- À tester en jouant : rouvrir un monde déjà ouvert (plus rapide, même monde) ; voler loin (pas d'à-coup) ; fermer
  un monde tout de suite après l'avoir ouvert.

## 0.0.9.20 — Plus rapide (optimisation, 1re partie) ; Ronronnelle et « Casser / Arracher »
Publiée. #327 (1re partie : D1, S5, S8, P2, F7, D3, mesures avec les animaux), #362 (Ronronnelle), #363 (Casser / Arracher).
- **Mesures avec les animaux** (docs/mesures/0.0.9.20_*) : Radeon 610M en Équilibré, comparée au bilan de 0.0.8.99 : en
  jeu 21,7 ips (21,7 avant les animaux), en marchant 28,3 (28,6) : les animaux ne coûtent presque rien (1 à 1,3 ms de
  scripts). Carte rapide : RTX 4070, 60 ips en jeu, en marchant et près des animaux (premier menu 1,52 s). Une image de 250 ms à la 1re ouverture d'un monde (120 ms en 0.0.9.2) : déjà
  là en 0.0.9.19, à regarder en 0.0.9.21.
- **Démarrage (D1)** : le code du monde (1,4 s) est lu en arrière-plan après les premières images de l'accueil ;
  première image 2,85 → 1,51 s sur la Radeon ; la mise en forme des menus faite une fois (deux avant).
- **Fabrication et pause (S5)** : le fond flou fait dans la carte graphique (plus de relecture de l'écran) : ouvrir la
  fabrication, image la plus longue 116 → 50 à 70 ms ; même flou (captures comparées).
- **Sauvegarde automatique (S8)** : 12 → 4 ms. **Carte (F7)** : envoyée seulement si elle change (13 → 4 ms au plus).
  **Joueur à l'arrêt (P2)** : ses squelettes une fois sur deux (même mouvement).
- **Accueil figé (D3)**, en qualité Performance (et Ultra performance) et sur le Web seulement : le petit monde
  derrière les menus est dessiné une fois, puis seule l'interface se redessine (Radeon, Performance : accueil au calme 30 à 40 ips → plus de 500 sans limite, la carte graphique ne fait presque plus rien). Ailleurs, il reste vivant.
- **Ronronnelle (#362)** : en main, Brioche visible tout près mais pas à portée : elle ne se plante plus ; un mot à la
  place (« Brioche a peur : accroupi, doucement, ou J pour la poser par terre »). Loin de lui : elle se plante.
- **« Casser / Arracher » (#363)** : jamais un coup sur un animal (mains nues ou arme) ; le clic arrache l'herbe ou la
  plante du sol visé, même sous lui. Carnet : une ligne.
- Tests réussis (PC, sans fenêtre) : optimisation, menu, menu_style, appearance, pause, pause_settings, crafting,
  carte, web_speed, web_save, world_save, catalog_restart, custom_world_menu, menu_sounds, prototype, fly,
  action_menu, brioche, armes, carnet, animaux ; captures (flou, accueil vivant et figé).
- À tester en jouant : le lancement du jeu (menu plus tôt) ; O + F et Échap (fond flou) ; qualité Performance à
  l'accueil ; la Ronronnelle près de Brioche qui s'éloigne ; mode « Casser / Arracher » sur un animal dans l'herbe.

## 0.0.9.19 — Animaux qu'on voit, qu'on entend, et leur fiche
Publiée. #351 (écureuils, pics, oiseaux, grillons), #354 (fiche d'un animal), #360 (Créatif : animaux comme des objets),
#361 (loupe « Trouver »), #324 fermée ; couronne de Brioche céleste (demande de l'utilisateur).
- **Fiche d'un animal (O + A)** en visant un animal (jusqu'à 25 m) : portrait, nom, céleste / neutre / hostile, jeune
  ou adulte, vie, **confiance** (barre) et **pourquoi** en images : départ, première rencontre, caresses, repas (et
  quoi), jeux, coups, peur, Brioche céleste, avec combien de fois et ce que chaque chose a changé (+ vert, - rouge) ;
  ce qu'il aime ; où il vit (nid, loge, terrier…), à combien de mètres et dans quelle direction. Se ferme seule s'il
  s'en va (30 m). Chaque animal garde ses souvenirs dans animaux.bin (partie « fiches », versionnée ; les anciennes
  sauvegardes s'ouvrent). Carnet : case « Fiche d'animal » sous les cachettes ; Contrôles : O + A.
- **Écureuils qui grimpent** : ils s'arrêtaient au pied du tronc (le tronc comptait comme obstacle) ; maintenant ils y
  montent quand on les poursuit, et parfois d'eux-mêmes, calmes (une fois sur huit environ de leurs choix, près de
  vous). Sonde : poursuivi, montée de 1,5 m ; calme, 3 familles sur 4 grimpent en 90 s.
- **Oiseaux et grillons qu'on entend** : chants plus forts (de -9 à -3 dB) et portés plus loin (14 m sans baisse),
  arbres écoutés jusqu'à 60 m (36 avant : chez vous, les chants venaient de 32 m, trop bas) ; grillons la nuit plus
  forts dans l'herbe.
- Familles d'écureuils et de pics près du joueur : vérifiées dans votre monde (T78, copie) : ils existent, mais les
  écureuils sont rares autour de votre base (le plus proche à 41 m, pic à 20 m). Le sol creusé ou la terre posée :
  les animaux suivent le vrai sol (test animaux) ; le petit monticule d'une cachette est une image, pas du terrain.
- **Créatif, onglet Animaux** comme les objets : clic gauche, l'animal à la souris (un de plus à chaque clic) ;
  clic droit, un de plus dans l'inventaire ; l'inventaire reste ouvert. Onglet Plantes : une fleur de lin bleue.
- **Loupe « Trouver »** : de retour en jeu, un court texte en bas tant que dure la recherche (où le trouver ou comment
  le faire, « O + D : arrêter ») ; O + D l'arrête.
- **Couronne de Brioche céleste** refaite dans Blender : ronde, droite, au milieu de la tête, plus grosse et plus
  haute ; bandeau d'or aux bords roulés, pierres turquoise et rouges, huit fleurons à perles, deux arceaux, globe et
  croix, **coussin de velours rouge**.
- Tests réussis (PC, sans fenêtre) : animaux, nature, pics, inventory, carnet, controls, key_combos, detecteur,
  brioche, brioche_celeste, menu, prototype, history_resume ; captures (fiche, aperçus Blender de la couronne).
- À tester en jouant : O + A sur un animal ; un écureuil poursuivi ; chants le matin, grillons la nuit ; onglet
  Animaux (clics gauche et droit) ; la loupe et O + D ; Brioche céleste (couronne).

## 0.0.9.18 — La queue de Brioche, comme un vrai chat
Publiée. #355 rouverte (« quand elle bouge, elle va sur le côté ; comme un vrai chat, un peu en l'air »).
- La queue du personnage (9 boules reliées par des tubes, enroulée sur le flanc) est **refaite** : remise en ligne,
  **au milieu, derrière**, sortant du bas du dos ; un peu plus courte (elle montait à près d'1 m redressée, 0,65 m
  maintenant pour un chat de 0,56 m) ; un os par boule (9 au lieu de 4) : elle se courbe en douceur.
- Ses mouvements : **de haut en bas**, presque rien de côté (1 cm au plus, contrôlé à chaque image de chaque
  animation dans sources_blender/animaux/brioche.py) ; elle ne suit plus le roulis du corps (il se frotte, se dandine :
  la queue reste droite). Couché, assis, il mange, il dort : **posée derrière**, le bout un peu levé ; il marche ou
  trotte : **levée et courbée vers le haut** ; il se frotte, une caresse, Brioche céleste : **dressée**, le bout
  recourbé ; il sursaute ou feule : dressée et **gonflée** (plus épaisse, pas plus longue) ; il joue : basse, le bout
  qui frétille ; il se roule : elle retombe vers le sol.
- Aperçus Blender (de face, de côté, de derrière, de dessus) et captures dans Godot : vérifiés. Portrait refait.
- Tests réussis (PC, sans fenêtre) : animaux, brioche, brioche_celeste, modeles_gardes, pics, difficulte, prototype,
  history_resume, menu ; tous les tests sur GitHub ([tests]).
- À tester en jouant : Brioche couché, qui marche vers vous, qui se frotte (caresse), qui feule (deux coups).

## 0.0.9.17 — La queue de Brioche
Publiée. #355, remarque de l'utilisateur en jouant (« la queue est mal placée, comme sur le côté »).
- La queue de Brioche (celle du personnage, couchée en arc sur son flanc gauche) part maintenant **derrière, un peu
  levée** : tournée autour de sa base et posée au bas du dos, dans Blender (sources_blender/animaux/brioche.py) ; ses
  mouvements (levée quand il marche, joue, feule) suivent. Aussi pour Brioche céleste et le Brioche vu de loin.
- Son portrait (onglet Animaux, carnet) refait : sans le bâton céleste, qui s'y voyait depuis 0.0.9.10.
- Le personnage Brioche du menu ne change pas.
- Tests réussis (PC, sans fenêtre) : brioche, brioche_celeste, animaux, modeles_gardes ; aperçus Blender (couché,
  marche) avant et après.
- À tester en jouant : Brioche couché, qui marche, qui feule (queue derrière, un peu au-dessus).

## 0.0.9.16 — Animaux en objets
Publiée. #352, demande de l'utilisateur (réponses du 13.12).
- Les animaux de l'onglet Animaux du Créatif sont de **vrais objets** : ils s'**empilent** (chaque clic sur un portrait en
  ajoute un : 1, 2, 3…), pèsent **1 kg** chacun (et 1 L), passent en **Survie** comme tout objet.
- En main, **clic droit sur le sol** : l'animal apparaît ; en Survie, la pile baisse de 1 (en Créatif, elle reste).
  **Jeté** (J, ou hors de l'inventaire) : il est **lâché vivant** à côté de nous, jamais posé comme un objet ; s'il ne
  peut pas vivre là (piranha hors de l'eau…), il revient dans l'inventaire.
- **Brioche** (un seul par monde) : en Survie, son objet **dit où il vit** et propose d'y aller : **clic droit encore
  dans les 6 s** : on y est ; l'objet est utilisé dès qu'on a vu où il vit. En Créatif, comme avant.
- Carnet de route (Brioche) : tout cela, en quelques lignes.
- Tests réussis (PC, sans fenêtre) : animaux, brioche, brioche_celeste, inventory, inventory_more, sac, game_mode,
  hostiles, carnet, prototype, history_resume.
- À tester en jouant : prendre 3 écureuils en Créatif, passer en Survie, les poser un par un ; jeter un renard (J) ;
  l'objet Brioche en Survie (clic droit, puis encore).

## 0.0.9.15 — Détecteur : trouver l'objet qui manque
Publiée. #353, demande de l'utilisateur.
- Dans O + F, sous chaque **objet qui manque** (rien ne convient), une petite **loupe « Trouver »** : un clic ferme la
  fabrication et allume le détecteur **pour cet objet-là seulement** (ex. la longue branche droite de l'épieu : coche
  verte ou croix rouge avec la raison, « trop court : 50 cm, il faut 90 cm »). Le message dit ce qu'il cherche
  (« Détecteur : Épieu : longue branche ») ; choisir une autre fabrication : il juge de nouveau tous ses objets.
- Chaque ligne de O + F dit maintenant **ce qu'il faut, avec les détails** (« Une longue branche droite (2 à 4,5 cm, 90 cm
  à 2,5 m) ») au lieu du seul mot court. Enregistré (joueur.json « detecteur » « role »). Carnet de route : Détecteur.
- Tests réussis (PC, sans fenêtre) : detecteur, crafting, carnet, prototype, history_resume ; capture (fenêtre hors
  écran) : O + F, l'épieu sans rien en main.
- À tester en jouant : O + F → Tailler → Épieu sans branche : la loupe, puis viser des branches et des rejets.

## 0.0.9.14 — Créatif comme la Survie, cadeaux au choix, Brioche qu'on entend
Publiée. Trois demandes de l'utilisateur (#356 à #358).
- **Créatif rangé comme la Survie** (#356) : les mêmes cases qu'en Survie (deux mains, poches, cases des sacs seulement
  avec un sac porté), sans limite de poids ; en plus, une **grille de 5 × 10** toujours visible, juste au-dessus des mains
  et des poches (cases un peu plus petites, le nom au survol). Plus d'onglet « Inventaire » ni de barre de 10 cases ;
  l'équipement du Créatif : seulement les deux places des sacs ; « Jeter » et « Supprimer » côte à côte. En passant en
  Survie, seuls les objets de la grille cherchent une autre place. Mondes d'avant : ce qui était dans les cases 7 à 10 du
  Créatif sans sac passe dans la grille (rien ne se perd).
- **Cadeau de Brioche : combien** (#357) : après l'objet, son image entre − et +, le nombre dessous (50 au départ, de 1 à
  50), une glissière ; ✔ (ou Entrée) le donne, ← revient aux objets ; flèches et − / + du clavier aussi.
- **Sons de Brioche** (#358) : il **grignote** sa Ronronnelle (à l'arrivée, puis toutes les 1,5 s tant qu'il mange près
  de nous, plus fort qu'avant) ; il **ronronne** aussi en mangeant et au repos près de nous quand il a très confiance ;
  ronron plus fort, entendu à 10 m (avant : 7 m).
- Tests réussis (PC, sans fenêtre) : inventory, inventory_more, sac, barre_sacs, game_mode, mains, brioche,
  brioche_celeste, animaux et les autres tests qui utilisent l'inventaire ; captures (fenêtre hors écran, 1280 × 720) :
  inventaire du Créatif, choix du cadeau, combien.
- À tester en jouant : ranger en Créatif (mains, poches, grille), porter un sac en Créatif, passer en Survie ; un cadeau
  de Brioche avec un petit nombre ; l'entendre manger et ronronner (au repos près de vous).

## 0.0.9.13 — Corrections après la 0.0.9.8
Publiée. Lot de corrections notées en jouant (#338 à #350), plus le renard plus grand.
- **Un seul inventaire** (#349, choix de l'utilisateur) : Créatif et Survie partagent le même inventaire (avant : une
  copie par mode, d'où des objets qui disparaissaient ou apparaissaient après avoir jeté et ramassé). Vers la Survie,
  chaque objet reste à sa place si les règles l'y acceptent, sinon il va ailleurs ; seul ce qui ne tient nulle part tombe
  au sol, avec un message. Les mondes enregistrés en plein aller-retour gardent leur retour d'avant, une fois.
- **Sacs en Créatif** (#345) : sous la barre du Créatif, les deux places des sacs (posez-y un sac tenu par la souris) et
  les 4 cases du 2e sac ; le 1er sac : cases 7 à 10. En passant en Survie, on les retrouve portés, pleins.
- **Créatif : chaque clic en ajoute un** (#338) : sacs, outils, armes, torches… ; les objets **neufs** s'empilent ; dès
  qu'un objet a servi (barre d'usure, sac usé ou plein, feu ou torche allumé ou éteint), il prend sa propre case.
- **Feu et torches qui ont servi** (#344) : « Feu de camp éteint », « Torche éteinte », « Torche forte éteinte », avec leur
  image (Blender). Une torche allumée rangée (poche, sac, grille) s'éteint et garde ce qu'il lui reste à brûler ; elle se
  rallume au feu. L'**archet à feu s'use** (20 feux, barre d'usure ; à la fin il casse).
- **Cuire la viande** (#350) : clic droit maintenu sur un feu allumé : elle cuit (avant : elle était mangée, l'action
  « cuire » manquait au clic maintenu) ; feu éteint : « Allumez d'abord le feu pour cuire », rien n'est mangé.
- **Feu de camp en main** (#343) : moitié plus petit (16 cm) et plus bas.
- **Branche cassée** (#347) : quand la visée ne tombait sur aucune pièce précise, tout le bois partait au sol sous le tas
  de feuilles (on ne le voyait plus) : la pièce principale vient maintenant en main ; mains pleines ou trop lourd : elle
  reste au sol avec un message. Carnet (Épieu) : comment avoir la branche, pas à pas.
- **Désherber** (#346) : en « Casser / Arracher » ou « Casser / Récupérer », viser le bas d'une tige de noisetier (sous
  60 cm) arrache l'herbe derrière, la tige ne casse plus ; désherber plus vite (0,35 s) et plus large (80 cm).
- **Plage de sable** (#342) : la petite plage dessinée près de l'apparition (depuis 0.0.5.5) se vise maintenant « Sable »
  (avant : « Motte de gazon ») ; creusée, elle donne du sable. Rien ne change dans la génération (mondes existants justes).
- **Ciel** (#348) : un **soleil rond et net**, blanc et un peu éblouissant le jour, plus chaud bas sur l'horizon, avec un
  halo serré (avant : sa taille suivait le réglage des ombres, souvent sans disque, seulement une grande tache floue) ;
  **ciel plus bleu**. Même réglage sur PC et Web. Le grand ciel reste #269.
- **Renard** un peu plus grand (0,42 → 0,55 m), demande de l'utilisateur.
- **Prendre dans l'inventaire** (signalé en jouant) : poser un objet puis recliquer vite sur la même case faisait un double
  clic (« rassembler ») : rien n'était pris. Juste après une pose, ce clic reprend l'objet.
- **Brioche** (demandes de l'utilisateur) : sa **couronne d'or** toujours sur la tête (or poli, brillant) ; **deux fois
  plus rapide** quand il nous suit ou vient vers la Ronronnelle (sa fuite ne change pas). Créatif : prendre son portrait
  quand il vit déjà ici dit où il est et propose d'y aller : **clic droit encore dans les 6 s** : on y est ; sinon rien.
- Notés pour plus tard : #351 (écureuils et pics qu'on ne voit pas, oiseaux et grillons muets), #352 (animaux en
  objets, aussi en Survie), #353 (bouton « Trouver » du détecteur sous chaque objet manquant), #354 (fiche d'un animal), #355 (queue de Brioche).
- Tests réussis (PC, sans fenêtre) : inventory, inventory_more, sac, barre_sacs, hostiles, feu, mains, fibers, herbe,
  sable_vu, jour_nuit, nourriture_bois, animaux, brioche, brioche_celeste, pics, combat, difficulte, armes, carnet,
  detecteur, crafting, menu, prototype, history_resume, modeles_gardes… ; tous sur GitHub ([tests]).
- À tester en jouant : aller-retour Créatif ↔ Survie avec un sac et des objets ; sacs sous la barre du Créatif ; viande
  sur feu allumé / éteint ; torche rangée ; soleil et ciel (PC et Web) ; couronne de Brioche ; Brioche qui suit ;
  clic droit deux fois avec son portrait.
## 0.0.9.12 — Difficulté du monde
Publiée. #333 difficulté : Céleste, Paix, Facile, Moyen, Difficile.
- **Réglage du monde** : choisi à la création (**Moyen** par défaut, mondes d'avant compris), modifiable dans
  Paramètres → Monde ; gardé avec le monde (monde.json « difficulte »). Bulle d'aide sur chaque bouton.
- **Facile / Moyen / Difficile** : **tous les dégâts reçus** ×0,5 / ×1 / ×1,5 (chute, arbre, ortie, animaux…) ; animaux
  qui mordent en même temps : 2 / 3 / 4 ; éclair de Brioche céleste : 50 puis la mort / 70 puis la mort / la mort tout de suite.
- **Paix** : personne ne vous attaque (les rats démons, piranhas et sphères vous laissent tranquille, un renard frappé ne
  riposte pas) ; vous pouvez toujours attaquer.
- **Céleste** : comme Paix, et **un coup sur un céleste devient une caresse** ; les célestes vous font **toujours
  confiance** (ils ne fuient plus, acceptent toujours la caresse ; cadeau de Brioche une fois par journée de jeu).
- Choix de Claude, à confirmer : en Paix et Céleste, les dégâts restants (chute, arbre, ortie) sont ×0,5 comme en Facile,
  et l'éclair de Brioche céleste tombe à côté. Créatif : rien ne change (aucun dégât).
- Tests réussis : difficulte (20 vérifications : réglage, menus, dégâts, mordeurs, éclair, Paix, Céleste, Créatif) et
  ceux des animaux, de la vie et des mondes.
- À tester en jouant : les boutons à la création et dans Paramètres → Monde ; en Paix, la nuit près des rats démons ; en
  Céleste, frapper Brioche ou un écureuil (caresse) ; en Difficile, une chute (plus de dégâts).

## 0.0.9.11 — Pics et écureuils qui changent le monde
Publiée. #189 animaux qui modifient le monde : pics et écureuils.
- **Le pic** (céleste, nouveau) : environ 10 à 18 couples par monde, dans les forêts de feuillus et les vergers. Petit et
  rond (21 cm), dos noir, ventre crème, **calotte rouge**, grands yeux. Il vit **accroché aux troncs**, **frappe l'écorce**
  par rafales (on entend son tambour de loin) et **vole d'arbre en arbre**. Le joueur tout près, ou une petite tape : il
  s'envole plus loin (la tape compte pour Brioche céleste). Dessiné en série (frappe et ailes par la carte graphique).
  Partout : Créatif (Animaux), portrait (Blender), nom visé.
- **Sa loge** : chaque couple la creuse dans le **plus gros arbre** de son territoire, en **trois jours de jeu** (un trou
  sombre ovale qui grandit sur l'écorce) ; la nuit, ils y dorment (finie : dedans).
- **L'écureuil** fait son **nid de feuilles et de brindilles** dans un arbre près de chez lui (deux jours de jeu), ou
  s'installe dans la **loge finie d'un pic** tout proche ; la nuit, il dort dedans. Il **cache des noisettes** : une
  cachette par jour de jeu (un petit monticule de terre remuée, 2 à 5 noisettes ; dans le tronc s'il vit dans une loge),
  six au plus. **R** sur une cachette : ses noisettes (ce qui ne tient pas tombe au sol).
- Tout avance **même loin du joueur** (le temps de jeu compte) ; un arbre coupé ou abattu : loge ou nid perdu, le travail
  recommence ailleurs. Gardé dans animaux.bin (même format, une clé de plus). Les cachettes ne creusent pas le terrain
  (les petits cubes de 50 cm sont trop gros pour elles) : un monticule dessiné.
- Carnet : case « Cachettes » (sous la pelote). Sons du pic (tambour, petit cri) fabriqués par le jeu, en attendant des
  enregistrements CC0.
- Tests réussis en local : pics (nouveau, 38 vérifications), animaux, brioche, brioche_celeste, carnet, combat,
  hostiles, modeles_gardes, sons, sons_prets, inventory, armes, carte, prototype, history_resume ; juridiques.
- À tester : voir la liste « À tester » de la version.

## 0.0.9.10 — Brioche céleste et pelote
Publiée. #60 Brioche (2e partie) et #329 pelote de fibres.
- **Caresses** (clic droit, main vide) sur **tous les célestes** : Brioche **se dandine**, **s'étire** (il bâille) ou
  **se roule sur le côté** (une autre caresse à chaque fois), et ronronne ; l'écureuil **penche la tête** contre la main,
  la queue qui frémit. Leur confiance monte un peu (une fois par minute). Animations faites dans Blender.
- **Petite tape** (clic gauche) sur un céleste : il n'a jamais mal ; l'écureuil **râle** (il tape du pied), Brioche
  sursaute puis feule. À la **3e tape d'une journée de jeu** (la 4e si Brioche a bien confiance en vous),
  **Brioche céleste** apparaît devant vous : couronne sur la tête, **bâton céleste** à la patte ; il frappe le sol, une
  aura dorée monte autour de vous et **l'éclair** tombe : **70 points** de vie la première fois, **fatal** ensuite dans la
  même journée de jeu ; **rien en Créatif**. Puis il repart dans des lueurs ; le vrai Brioche s'absente un moment et vous
  fait un peu moins confiance. Rien de gore ni d'effrayant. Gardé dans joueur.json (« brioche »).
- **Cadeau de Brioche** : très grande confiance, une fois par journée de jeu, une caresse lui fait offrir un cadeau :
  un écran d'**images de tous les objets** ; on choisit une sorte, on en reçoit **jusqu'à 50** (ce qui tient dans
  l'inventaire, 3 de plus au sol au pire). Échap : pas maintenant (il reste prêt).
- **Pelote de fibres** (#329) : O + F → Assembler → **Pelote de fibres** : un bâton fin (1 à 3 cm, 40 cm à 1,2 m),
  3 fibres du même type et une ficelle. En main, la pelote **pend au bout de sa ficelle et se balance** ; agitée devant
  Brioche (à moins de 3 m) ou clic droit sur lui : **il joue** (tapi, il bondit et donne des coups de patte), sa confiance
  monte (une fois par minute). Partout : Créatif (Équipement), carnet (case sous Brioche), image (Blender), détails, au sol.
- Sons : Brioche céleste (couronne, bâton, aura, éclair, départ) fabriqués par le jeu ; caresses, râler et jouer : en
  attendant les enregistrements CC0 (liste dans assets/sounds/CREDITS.txt), un son proche (les miaous de Brioche, les
  cris de l'écureuil).
- Tests réussis en local : brioche_celeste (nouveau, 42 vérifications), brioche, animaux, combat, crafting, carnet,
  inventory, inventory_more, feu, detecteur, sons, sons_prets, animations, hands_eat, modeles_gardes, prototype,
  history_resume ; juridiques.
- À tester : voir la liste « À tester » de la version.

## 0.0.9.9 — Détecteur d'objets
Publiée. #335 détecteur d'objets, et les infos des bois et des outils mieux faites.
- **Détecteur d'objets** (#335) : **O + D** l'allume ou l'éteint (Contrôles → Inventaire, modifiable). Il juge selon la
  **dernière fabrication choisie dans O + F** (retenue après la fermeture et dans la sauvegarde) ; sans fabrication
  choisie : « Choisissez d'abord une fabrication (O + F) ». En visant un **bâton au sol**, un **rejet de noisetier** ou
  une **branche d'arbre** (le bois qu'on aurait en la cassant là où l'on vise) : une **petite coche verte** ou une
  **croix rouge**, dessinée juste à gauche du nom, et la raison courte de la croix (« trop court : 70 cm, il faut
  90 cm », « tordu : il faut une branche droite », « pourri »…). Il juge aussi les cailloux (pierre à tailler : taille
  3 à 5, ou 2 à 5 pour un éclat) et les fibres (mèche de la torche). Mêmes règles que la fabrication (crafting_rules.gd).
- **Infos de ce qu'on vise** (en haut à droite) : sous le nom d'un bois, sa **longueur, son épaisseur, sa souplesse,
  son âge et son état** (« 120 cm · 4 → 1,2 cm · très souple · adulte · vert »), même sans le détecteur.
- **Détails (D + T)** : un bois dit ce qu'il peut faire (« Bon pour : épieu, torche ») ; l'épieu, le gourdin, la torche,
  l'archet et la navette disent leur bois, sa souplesse et son âge (comme les outils).
- Carnet de route : case « Détecteur » sous la Fabrication.
- Test inventory : un pas de côté si quelque chose cache le sol sous les pieds (échec sur l'Action GitHub de la 0.0.9.8).
- Tests réussis en local : detecteur (nouveau, 30 vérifications), inventory, inventory_more, crafting, controls,
  controls_groups, key_combos, carnet, window_resize, sticks, interface_info ; juridiques. Tous les tests sur GitHub ([tests]).
- À tester : voir la liste « À tester » de la version.
## 0.0.9.8 — Brioche
Publiée. #60 Brioche (1re partie), et les corrections demandées par l'utilisateur en jouant la 0.0.9.7 (#337 à #341).
- **Brioche** (#60) : petit chat céleste, **un seul par monde**, dans son coin à côté de la première touffe de
  Ronronnelle (génération 35 ; les mondes plus anciens n'en ont pas). Modèle Blender avec squelette et 9 animations
  (couché, assis, marche, trot, mange, dort, se frotte, sursaute, feule), version légère au loin, portrait. Il ne mange
  que la Ronronnelle (il va à sa touffe). **C'est lui qui décide** si on peut approcher : sa confiance (la première
  rencontre compte double), son **humeur du jour** (certains jours généreux, d'autres grognons), la Ronronnelle en main
  (clic droit : la lui donner). S'il accepte : il vient **se frotter** à vous et **ronronne** ; clic droit main vide :
  une **caresse** (sa confiance monte un peu) ; très en confiance, il vous **suit** un peu autour de chez lui. Frappé :
  1 coup, il **sursaute** ; 2 coups, il **feule** (dos rond, crocs) tant qu'on reste près ; **jamais blessé** ; il en
  veut un moment (oublié en moins d'une journée). Sa couronne est déjà dans le modèle, cachée (Brioche céleste : 0.0.9.10).
  Créatif : onglet Animaux ; celui du monde ne se déplace ni ne se retire ; dans un monde sans lui, un seul posé.
  Carnet de route : case « Brioche » sous la Ronronnelle. Sons CC0 : ronron et grognements (BigSoundBank).
- **Épieu** (#341) : une branche droite de **90 cm** suffit (au lieu de 1,2 m) ; le carnet dit où la trouver (un rejet
  de noisetier long et épais : environ un noisetier sur deux en a un). Les bâtons des armes sont revenus comme avant la
  0.0.9.7 (épieu : branche droite de 2 à 4,5 cm ; gourdin : 4 à 10 cm, 40 cm à 1 m).
- **Rejets de noisetier** (#340) : un rejet visé tout près du pied est bien celui qui casse (avant : le tronc) ; son
  nom s'affiche au viseur.
- **Feu de camp** (#337) : seulement dans les mains (jamais en poche, dans un sac ni dans la grille du Créatif) ; on le
  voit maintenant à la première personne.
- **Créatif** (#338) : un sac, un outil, une arme, une torche… : un seul par case (un nouveau clic ne s'empile plus).
- **Images** (#339) : torche, torche forte (et allumées, avec leur flamme) et archet à feu : leurs images Blender dans
  l'inventaire, au lieu d'un bâton.
- Tests réussis en local : brioche (nouveau, 35 vérifications), sticks, mains, inventory, nourriture_bois, armes,
  animaux, et les autres touchés ; juridiques. Tous les tests sur GitHub ([tests]).
- À tester : voir la liste « À tester » de la version.
## 0.0.9.7 — Nature vivante
Publiée. #328 Ronronnelle, #249 nature vivante, et des corrections demandées par l'utilisateur en jouant.
- **Ronronnelle** (génération 35, nouveaux mondes seulement) : 30 touffes de 3 à 5 plantes au bord des forêts de
  feuillus, au soleil ; boules dorées et rosées qui frémissent (image Blender). Se cueille entière (R), se replante ;
  Créatif (onglet Plantes), carnet de route. La première touffe marque le coin de Brioche (pour 0.0.9.8). Brioche ne
  mange **que** la Ronronnelle (pas de viande : décision du 13.12, #60).
- **Oiseaux** (modèle Blender, 10 au plus, 6 sur le Web) : le jour près des arbres, surtout le matin ; ils sautillent,
  chantent et s'envolent quand on approche (moins vite si on est accroupi). **Chouette** une nuit sur deux, posée là où
  partent les branches, la tête tournée vers le joueur ; elle s'envole si on vient trop près. **Rossignol** la nuit.
  **Grillons** surtout la nuit dans l'herbe (quelques-uns sautent près de soi), un peu le jour dans les prairies. Rien
  sous terre ni sous l'eau. Sons : vrais enregistrements CC0 (BigSoundBank). L'écureuil râle quand on essaie de le frapper.
- **Bâtons pour les armes plus simples** : épieu : branche ou bûche de 1,5 à 6 cm, 1 m au moins, droite ou tordue ;
  gourdin : 3 à 12 cm, 30 cm au moins. Plus long : le gros bout devient l'arme (2 m, 80 cm), le reste est rendu.
  Un bout de noisetier sans feuilles de moins de 8 cm s'appelle « Bâton de noisetier » (et non plus « Tronc »).
- **Rats démons** : 35 cm au lieu de 55, course 2,8 m/s au lieu de 4 (on les distance en marchant), ils tournent moins
  autour (au pas, puis attendent 1,5 à 3 s), recul de 15 cm par morsure au lieu de 70 ; la nuit, ils s'éloignent bien
  plus de leur nid (3,5 fois leur territoire) : plus faciles à croiser. Dégâts inchangés.
- **Viandes plus grosses** : 20 cm (rat), 22 cm (piranha), au lieu de 13 et 15 ; poids et vie rendue inchangés.
- Tests réussis en local : nature (nouveau, 15 vérifications), plants (16), armes (3 nouvelles), plantes_inventaire,
  custom_generation, workers, animaux, hostiles, combat, crafting, bois, sticks, carnet, inventory, sons, sons_prets,
  feu, jour_nuit, prototype, history_resume ; juridiques.
- À tester : voir la liste « À tester » de la version.
## 0.0.9.6.3 — Premier jour plus long
Publiée. Demande de l'utilisateur (avoir le temps de tout faire le premier jour).
- Un nouveau monde commence à **6 h 30** (avant 8 h), au lever du soleil.
- **Premier jour seulement** : la nuit commence à tomber à **minuit** (coucher 0 h 45, nuit noire vers 1 h 30), puis lever
  normal à 6 h 30 ; les jours suivants, comme d'habitude (21 h 15). Lumière, ciel, lune, musique et animaux suivent.
  Les mondes déjà commencés ne changent pas (« premier_jour_long » dans joueur.json). Après une mort, l'heure ne change pas.
- Tests réussis en local : jour_nuit (5 nouvelles vérifications), musique, animaux, feu, combat, prototype ; juridiques.
- À tester : nouveau monde : horloge à 06h30 ; vers 23 h encore grand jour ; nuit vers 1 h ; jour 2 : nuit vers 21 h 15.

## 0.0.9.6.2 — Contrôles : prévenir avant de retirer une touche
Publiée. Demande de l'utilisateur (des actions « perdaient » leur touche sans qu'on le voie).
- Choisir une touche déjà prise par une autre action ouvre une question : « … sert déjà à … La retirer pour la donner
  à … ? » (Retirer / Annuler). Annuler ne change rien. Courir et Ramasser peuvent toujours partager R sans question.
- Tests réussis en local : controls (2 nouvelles vérifications), key_combos, controls_groups, run, settings_files,
  crouch_mode, speed_change, prototype, history_resume ; juridiques.
- À tester : Paramètres → Contrôles, donner à Sauter la touche W : la question apparaît ; Annuler, puis Retirer.

## 0.0.9.6.1 — Correction des touches
Publiée. Bug signalé par l'utilisateur : avec Courir sur R, R ne ramassait plus rien.
- **Courir et Ramasser peuvent partager une touche** : donner R à Courir ne la retire plus à Ramasser (d'habitude, une
  touche donnée à une action est retirée de celle qui l'avait).
- **Le choix du joueur reste** : la conversion de la 0.0.9.1 (Courir de R vers Ctrl) ne se fait plus qu'une fois ;
  controles.json porte maintenant sa version (« version » : 2).
- Ramasser sans aucune touche reprend R à l'ouverture.
- Tests réussis en local : run (3 nouvelles vérifications), run_mode, controls, controls_groups, key_combos,
  settings_files, crouch_mode, speed_change, fly, inventory ; juridiques.
- À tester : R sur un objet au sol (il se ramasse) ; Contrôles → mettre Courir sur R : Ramasser garde R ; rouvrir le jeu.
## 0.0.9.6 — Premiers hostiles
Publiée. Génération inchangée (version 34), menus version 20 ; animaux : rat démon version 1, piranha 1 (ils apparaissent
aussi dans les mondes existants). Issue #326 (rats démons et piranhas, viandes, cuisson).
- **Rats démons (hostiles)** : environ 20 groupes de 4 à 7 dans les pinèdes, dont un tiers aux abords des entrées de
  grottes. Actifs la nuit ; le jour ils dorment en tas et ne réagissent qu'à 3 m. Ils voient le joueur à 8 m (5 m
  accroupi) : cri, toute la famille se fâche et le poursuit (25 m au plus) ; morsure 1 à 2 toutes les 1,5 s ; **3
  mordeurs au plus à la fois**, les autres tournent autour. 15 de vie ; battus, ils reviennent un par jour. Modèle fait dans
  Blender : une vraie forme de rat, pelage violet lisse (pas de poils), petites cornes, yeux jaunes ; 55 cm de haut
  (au-dessus de l'herbe).
- **Piranhas (hostiles)** : bancs de 8 à 12 dans certains lacs assez grands et profonds ; toujours dans l'eau. Ils
  mordent (2) le joueur qui nage dans leur lac. 10 de vie ; battus, ils se retournent et remontent. Dessinés en série,
  queue qui ondule.
- **Créatif** : les hostiles ignorent le joueur ; frappés, ils le poursuivent sans faire de dégâts.
- **Coups visibles (demande de l'utilisateur)** : tout animal frappé s'éclaire en rouge un instant et recule d'un petit
  bond (un piranha recule dans l'eau) ; l'animal frappé est toujours dessiné en détail.
- **Viandes et cuisson** : un rat battu laisse une « Viande de rat démon », un piranha un « Filet de piranha » qui
  remonte et flotte. Crue : 25 de vie ; cuite : 40 (une pomme : 15). Cuisson : viande en main, clic droit maintenu sur un
  feu allumé, 6 s par morceau. Partout : onglet **Nourriture** du Créatif (ancien onglet Fruits), carnet (Viandes, Cuire
  au feu), images faites dans Blender, au sol, en main, ramassables.
- **Renards ralentis** (demande de l'utilisateur) : trot 3,2 m/s (avant 4,2), fuite 4,5 (avant 6) ; animations moins
  pressées.
- Sons fabriqués par le jeu (aucun fichier) : cri et couinement du rat, morsure et éclaboussure du piranha, viande qui
  grésille. Messages de mort pour chaque hostile. Rats et piranhas dans l'onglet Animaux du Créatif (portraits Blender).
- Tests réussis en local : hostiles (nouveau), combat, animaux, inventory, carnet, workers, gravite et d'autres ;
  juridiques.
- À tester : la nuit dans une pinède ou près d'une grotte, approcher un groupe de rats (cri, poursuite, 3 mordeurs) ;
  le jour, les voir dormir en tas ; nager dans un lac à piranhas ; frapper un animal (éclat rouge, recul) ; ramasser
  une viande, la cuire au feu (6 s), la manger ; écouter les nouveaux sons ; regarder un renard courir (moins vite).
## 0.0.9.5 — Combat et animaux neutres
Publiée. Génération inchangée (version 34), menus version 20 ; animaux : écureuil version 2 (près des noisetiers), renard 1,
sphère 1 (les mondes existants gardent leurs écureuils d'avant). Issues #330 renard, #59 sphères, #150 écureuils
grimpeurs, #318 musiques.
- **Combat** : clic gauche en visant un animal neutre : mains 5, gourdin et épieu 10, épieu durci 15 ; l'épieu lancé touche
  aussi. Un animal frappé se fâche et riposte (le joueur perd de la vie, recul) ; ses vies remontent peu à peu (une toutes
  les 20 s, 8 s après le dernier coup). Mort douce : il se couche et s'éteint en petites lueurs, rien de gore. Les animaux
  battus reviennent, un par jour de jeu. **Célestes** : impossible de les frapper (message) ; en Créatif, un animal fâché
  ne mord pas. Messages de mort selon la cause (« Mordu par un renard. », « Une sphère vous a roulé dessus. »…).
- **Renard (#330), neutre** : environ 8 familles de 2 à 4 au bord des forêts ; actif la nuit, le jour il dort en boule
  devant son terrier (dessiné, le terrain ne change pas) ; il aime les pommes. Frappé, il mord une ou deux fois puis
  s'éloigne ; coincé tout près, il mord une fois ; il ne meurt jamais : à bout de forces, il s'enfuit au terrier. Modèle
  du monde fait dans Blender (sources_blender/animaux/renard.py) : un peu moins mignon que le personnage (tête plus
  petite, museau plus long, oreilles pointues, yeux plus petits), 1948 triangles, et un modèle loin de 508 triangles.
- **Sphères (#59), neutres** : boules lumineuses de 50 cm, couleurs tirées de la graine, qui roulent dans les prairies et
  aux lisières ; frappées, elles foncent et roulent sur le joueur ; elles aiment les noisettes. Dessinées en série (une
  seule passe pour toutes).
- **Écureuils (#150)** : ils vivent près des noisetiers et grimpent aux arbres pour fuir (nouvelle animation « grimpe »),
  puis redescendent d'un saut.
- **Célestes rassurés** : un céleste qui voit un des siens nourri par le joueur a moins peur un moment ; un céleste
  tranquille près du joueur rassure les autres.
- Partout : onglet Animaux du Créatif (portraits du renard et de la sphère faits dans Blender), F3, enregistrement
  (animaux.bin format 3 : vies et animaux battus), rencontres (combattus, battus).
- **Musiques (#318)** : pinède, feuillus, et grotte 2 (en alternance avec la grotte), générées par l'outil de musique de
  DeepAI à partir des indications de l'auteur du jeu (crédits : assets/sounds/CREDITS.txt, README.md, écran des licences).
- Tests réussis en local : combat, animaux, armes, musique, sons, sons_prets, licences, trees, fly,
  modeles_gardes et d'autres ; juridiques.
- À tester : frapper un renard (mains, gourdin, épieu lancé) ; une sphère (elle fonce) ; un écureuil (il grimpe) ; essayer
  un céleste ; regarder un renard dormir de jour devant son terrier ; écouter les musiques en forêt et dans une grotte.
## 0.0.9.4 — Écureuils gourmands
Publiée. Génération inchangée (version 34), menus version 20. Corrections de la 0.0.9.3 demandées par l'utilisateur
(issue #324, animaux : la base, reste ouverte).
- **Animal dans la case** : cliquer sur un portrait de l'onglet Animaux (Créatif) met l'animal dans la case de la main
  (un objet « Écureuil », son portrait comme image) ; ce qu'elle tenait part dans une case libre. En main : clic droit
  sur le sol pour le poser, clic gauche sur un animal pour le retirer ; la main reste vide à l'écran. Une autre case :
  plus d'animal en main. Il ne tombe jamais au sol et ne passe pas en Survie. Le portrait au-dessus de la barre est retiré.
- **Noisettes 1,5 fois plus grandes**, dans l'arbre, en main et au sol (aussi celles déjà ramassées) ; leur diamètre
  enregistré et leur poids ne changent pas.
- **Noisette posée par terre** : un écureuil qui fait assez confiance au joueur (comme pour la prendre dans la main) vient
  la manger : comptée « nourri », sa confiance monte. Recherche légère : une fois toutes les 2 s, seulement près du
  joueur, seulement les objets posés par lui.
- **Sons** : un écureuil qui mange grignote (deux fois, à moins de 9 m) ; nourri par le joueur, il pousse en plus un petit
  cri content. Sons CC0 de BigSoundBank (n° 185 et 672), découpés par tools/sons/decouper_sons.py (lot « ecureuils »).
- Tests réussis en local : animaux (118 vérifications : animal dans la case, noisette au sol, sons, noisette plus
  grande, rien en Survie), inventory, inventory_more, sons, sons_prets, licences, carnet, trees, hands_eat,
  nourriture_bois, game_mode, world_save et d'autres tests de l'inventaire et des personnages ; juridiques.
- À tester : Créatif → onglet Animaux → l'écureuil (il va dans la case, la noisette dans une case libre) ; noisettes au
  sol et en main (taille) ; Survie, poser une noisette devant un écureuil confiant ; écouter le grignotement et le petit
  cri.
## 0.0.9.3 — Caractère des animaux
Publiée. Génération inchangée (version 34), menus version 19. Issue #324 (animaux : la base, suite ; elle reste ouverte).
- **Caractère** : chaque écureuil a sa **confiance** (de départ 0,15 ± 0,1, tirée de sa graine, puis enregistrée) et
  son **humeur** (change au fil du jour et d'un jour à l'autre, différente pour chacun, jamais enregistrée). Il accepte le
  joueur si confiance + humeur + ce qu'il tient (noisette : +0,35) + accroupi (+0,1) − joueur qui lui fonce dessus (−0,15)
  atteint 0,6. La première rencontre compte (accroupi ou noisette en main : +0,15 ; en courant : −0,1).
- **Ce qu'ils aiment** : noisettes (entières ou décortiquées) ; pas de glands pour l'instant. Noisette en main, un écureuil
  qui accepte le joueur vient attendre tout près ; **clic droit** en le visant : il la prend et la mange (confiance +0,15
  la première fois, +0,08 ensuite). Un écureuil méfiant refuse et s'en va.
- **Créatif → onglet Animaux** (portrait de l'écureuil fait dans Blender par script : sources_blender/animaux/portraits.py,
  cadre rond façon orbe, assets/ui/animaux/ecureuil.png) : choisir le portrait (il s'affiche au-dessus de la barre), puis
  **clic droit** sur le sol pour poser un écureuil, **clic gauche** sur un animal pour le retirer (petit nuage ; ce n'est
  pas une attaque). Changer de case de la barre range le portrait. Posés et retirés sont enregistrés (200 posés au plus).
- **Paramètres → Vidéo → Animaux** : Simulation proche (0 à 12 zones ; Web 6) et Simulation lointaine (+0 à +10 ; Web +4),
  barres à deux poignées ; Animation des animaux Peu / Équilibré / Beaucoup (8 / 16 / 24 animés ; Web 6 / 12 / 16).
  Mode développeur seulement : la poignée du début et la Distance d'apparition (3 à 20 zones ; Web 10) : une famille
  jamais vue n'apparaît pas sous le nez du joueur (à l'ouverture d'un monde ou après un saut d'orbe : partout).
- **Rencontres** (joueur.json, « animaux ») : par espèce, premier jour et heure, vus, approchés, nourris ; touchés et
  caressés déjà là (à 0) pour plus tard. Viser un animal montre son portrait.
- **Sauvegarde** : animaux.bin format 2 (2 octets de plus par animal : confiance, rencontré, vu, nourri) ; le format 1
  (0.0.9.2) se relit toujours.
- Tests réussis en local : animaux (110 vérifications, dont 31 nouvelles : caractère, nourrir, Créatif, réglages,
  rencontres, distance d'apparition, sauvegarde format 2), inventory, inventory_more, interface_info, attributes, sliders,
  quality, display_settings, settings_files, pause_settings, hands_eat, carnet, world_save, game_mode, breaking, armes,
  menu, modeles_gardes, web_save et d'autres tests des menus et des réglages ; juridiques.
- À tester : Créatif → onglet Animaux, poser des écureuils (clic droit) et en retirer (clic gauche) ; Survie, noisette en
  main, s'accroupir près d'un écureuil : il vient ; clic droit en le visant ; Paramètres → Vidéo → Animaux (les barres) ;
  aspect du portrait (onglet, au-dessus de la barre, en visant un animal).
## 0.0.9.2 — Écureuils et monde vivant
Publiée. Génération inchangée (version 34). Issues #324 (animaux : la base ; elle reste ouverte pour la suite) et #159
(monde vivant : simulation par niveaux), faites ensemble à la demande de l'utilisateur.
- **Écureuils** : environ 40 familles par monde (3 ou 4 membres, dont des jeunes : environ 140 animaux), tirées de la
  graine, dans les forêts de feuillus et les vergers (monde sans forêt : dans l'herbe), à 16 m au moins les unes des
  autres. Ils mesurent 35 cm (le personnage Écureuil du menu ne change pas). Célestes : on ne peut pas les attaquer.
- **Leur vie** : repos, guet, quelques pas, bonds, manger (un gland brun entre les mains), dormir au nid la nuit, serrés.
  Ils fuient le joueur à 5 m (3 m s'il est accroupi), les autres se dressent ; puis ils reviennent sur leur territoire.
- **Sol réel** : ils marchent sur le terrain sculpté, les rochers bas, les cailloux et les blocs, et évitent l'eau, les
  pentes raides, les grottes, les crevasses, les rochers hauts et les troncs. Sol creusé sous un écureuil : il tombe, puis
  ressort d'un grand bond ; terre posée sur lui : il remonte dessus. Acculé, il reste aux aguets, face au joueur.
- **Monde vivant (#159)**, trois niveaux selon la distance : proche (12 zones ; 6 sur le Web) : chaque image ; lointain
  (+10 zones ; +4 sur le Web) : chaque famille une fois par seconde ; loin : rien ne tourne. Au retour, le temps passé
  est rattrapé : réglage du monde **« Rattraper le temps »** (Oui par défaut), à la création d'un monde et dans
  Paramètres → Monde ; sur Non, la famille est retrouvée telle qu'on l'a quittée. Vaut aussi d'une partie à l'autre.
- **Dessin** : les 16 plus proches animés avec leur squelette (12 sur le Web), les autres en série (2 dessins), jusqu'à
  70 m (40 m sur le Web). Modèles faits dans Blender par script (sources_blender/animaux/ecureuil.py, sans asset externe) :
  1 997 triangles, 10 os, six animations ; modèles du lointain : 512 triangles.
- **Sauvegarde** : animaux.bin dans le dossier du monde (compressé, seulement les familles déjà simulées, 31 octets par
  famille). Version d'apparition de chaque espèce notée dans monde.json (« animaux ») à la création, ou à la première
  ouverture d'un monde d'avant (la liste des mondes est alors enregistrée une fois) ; le terrain ne change pas.
- **Informations** : F3 → ligne « Animaux » (familles, la plus proche, sa distance et sa direction) ; viser un écureuil à
  portée de main affiche son nom (« Écureuil », « Jeune écureuil »).
- **Plusieurs cœurs** : non retenus pour les animaux, après mesure : leur vie coûte 0,2 ms par image en forêt ; l'envoyer
  aux fils de calcul du terrain coûterait plus qu'elle et retarderait le sol. Le travail est étalé : 4 réflexions et 1 choix
  de chemin par image, une naissance lointaine par passage, avance une image sur 2 ou 4 au loin.
- **Mesures** (Radeon 610M, 1920 × 1080, Équilibré : docs/mesures/0.0.9.2_radeon-610m_pc_balanced_animaux.txt) : 20
  écureuils devant le joueur (16 animés, 4 en série) : scripts 0,23 ms par image, dessin 0,52 ms de carte graphique
  (35 dessins, 33 000 triangles) ; en forêt 21,1 images par seconde (21,7 en 0.0.8.99) ; mémoire du jeu
  1,9 Go au plus. Outils : sorte « animaux » du diagnostic (scripts/diagnostic/diagnostic.gd), étape des animaux de
  tools/mesure_tout.gd, captures dans le jeu par tools/capture_ecureuils.gd.
- Tests réussis en local (47) : animaux (nouveau, 77 vérifications : tirage par la graine, sol réel, fuite, gravité,
  nuit, niveaux de simulation, rattrapage du temps, dessin, sauvegarde), menu, menu_style, interface_info, world_info,
  window_resize (leur liste d'essai repart de zéro), world_save, world_management, world_consistency, world_mode,
  world_options, world_stats, world_shelves, game_mode, death, jour_nuit, attributs_mondes, custom_generation,
  custom_world_menu, developer_return, loading_screen, optimisation, modeles_gardes, outils_ranges, gravite, mesure,
  perf_guard, prototype, history_resume et les autres tests des mondes et des réglages ; juridiques.
- À tester : F3 → « Animaux » pour trouver la famille la plus proche ; s'approcher debout (fuite à 5 m), puis accroupi
  (3 m) ; viser un écureuil (son nom) ; creuser sous lui (il ressort d'un bond) ; la nuit : ils dorment au nid ; quitter et
  rouvrir (chacun à sa place) ; « Rattraper le temps » à la création d'un monde et dans Paramètres → Monde ; aspect des
  animations et du gland ; herbe haute (elle les cache en partie) ; sur le Web : fluidité.
- Reste (suite de #324) : caractère, onglet Animaux du Créatif, réglages Vidéo des distances de simulation. À revoir si
  besoin : bras fins de l'écureuil, yeux ouverts quand il dort.

## 0.0.9.1 — Courir avec Ctrl
Publiée. Génération inchangée (version 34). Issue #332 (demande de l'utilisateur). Début de la série 0.0.9 — Animaux
(plan : docs/idees/0.0.9-animaux.md).
- **Courir : Ctrl par défaut** (avant : R) ; **sur le Web : Maj**, car Ctrl + W y ferme l'onglet du navigateur (impossible
  à bloquer). Les réglages de vitesse de course suivent : ↑ + Ctrl, ↓ + Ctrl, ⌫ + Ctrl (Maj sur le Web).
- **Joueurs existants** : si Courir était encore sur R (jamais changé), il passe à Ctrl ; une touche choisie par le
  joueur reste.
- **Ctrl + J** (tout le tas) : en pleine course, Ctrl + J ne jette qu'un objet ; à l'arrêt, tout le tas comme avant.
- R reste pour Ramasser, R + I pour Récupérer une poignée, M + R pour un point de repère. Textes d'aide, carnet et
  Attributs mis à jour.
- Tests réussis en local : run (Ctrl par défaut, Maj sur le Web, ancien R → Ctrl, touche choisie gardée), key_combos,
  speed_targets, run_mode, controls, controls_groups, inventory_more, fly, carte, history_resume ; juridiques.
- À tester : courir avec Ctrl (Maintenir, Basculer) ; ↑ / ↓ + Ctrl : vitesse de course ; Paramètres → Contrôles :
  Courir affiche « Ctrl » ; Ctrl + J à l'arrêt : tout le tas, en courant : un seul objet ; sur le Web : Maj pour courir.

## Lancer et choisir un monde
1. Dans Godot : **F5** (scenes/main.tscn). En jeu exporté : OrbMeka.exe, ou le launcher.
2. L'accueil : **Jouer** (Mes mondes), **Paramètres** (généraux, vidéo, contrôles, personnage, attributs), **Informations**,
   **Historique des versions**, **Launcher** (Windows).
3. **Créer un monde** : son nom, une graine si l'on veut (sinon au hasard), Survie ou Créatif, la difficulté, puis **Créer**.
4. Un monde existant : double-clic, Entrée ou **Ouvrir**. On peut le renommer, le copier, le supprimer (confirmation demandée).
5. En jeu, la souris est prise ; **Échap** ouvre la pause et la libère ; **F1** ou « Retour aux mondes » quitte la partie.

Les menus marchent aussi au clavier : Tab, flèches, Entrée, Espace ; Échap revient en arrière.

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
Toutes se changent dans Paramètres → Contrôles ; l'aide complète est dans le jeu : **Carnet de route (O + C)**.
- **Bouger** : Z Q S D ; Espace : sauter ; Ctrl : courir (Maj sur le Web) ; Y : se baisser ; Espace deux fois : voler (Créatif).
- **Agir** : clic gauche : creuser, casser, couper, frapper ; clic droit : poser, manger, utiliser ; B + T : menu des actions ;
  B + molette : taille du geste ; R : ramasser (maintenu : récolter) ; R + I : prendre une poignée de terre, de sable… ; J : jeter.
- **Ouvrir** : O + I : inventaire ; O + F : fabrication ; O + D : détecteur ; O + A : fiche de l'animal visé ; O + C : carnet ;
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
