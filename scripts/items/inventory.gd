extends RefCounted
# 0.0.7.2 : inventaire du joueur (données seules ; l'affichage est dans inventory_ui.gd).
# Un inventaire par mode de jeu, gardés tous les deux.
# - Créatif : grille de 5 lignes × 10 colonnes et barre d'objets de 10 cases ; objets pris dans les catégories, illimités.
# - Survie (0.0.7.3, décision du 15.11.2026, issue #40) : presque pas d'inventaire. Seulement deux mains (case 1 : main
#   gauche, case 2 : main droite, 1 kg à elles deux) et quatre poches (cases 3 à 6, 500 g en tout ; 0.0.7.4). Plus tard,
#   sacs et paniers ajouteront des cases (10 au plus dans la barre). Le reste se pose au sol.
#   0.0.8.57 : les cases 1 et 2 sont celles de la main droite (2,5 kg chacune) ; la main gauche prend l'objet choisi.
# - 0.0.8.21 (#207, demandes de l'utilisateur) : sac en filet sur l'épaule : ses 4 cases sont les cases 7 à 10 de la barre
#   (BAG) ; un deuxième sac : ses 4 cases dans l'inventaire (zone « sac »), au-dessus des mains. On se sert d'un objet du
#   sac comme d'une poche (case choisie), même la main pleine. Les sacs portés : « sacs » (2 places).
# Contenu d'une case :
# - matière (poignées, toutes pareilles) : {"objet": id, "nombre": n} ;
# - objet unique (caillou, éclat, fruit ; 0.0.7.5) : {"objet": id, "pile": [objet, …]} : chacun garde TOUTES ses
#   caractéristiques (taille, poids, forme, orientation, couleur, coups reçus), ramassé, porté, reposé ou sauvegardé ;
#   des objets du même type mais de tailles différentes vont dans la même case ; le dernier pris est le premier reposé ;
# - illimité (Créatif) : sans « nombre » ni « pile » ({"objet": id} + modèle, par exemple « taille » pour un caillou).
# Case vide : {}. Sauvegarde dans joueur.json (« inventaire »).
const COLUMNS := 10
const ROWS := 5
const GRID_SIZE := COLUMNS * ROWS
const BAR_SIZE := 10
const SURVIVAL := "survival"
const CREATIVE := "creative"
# 0.0.8.21 : format 4 (sacs portés et cases du deuxième sac).
const FORMAT := 4
# Survie : mains et poches (cases de la barre), limites en grammes.
const HANDS := [0, 1]
const POCKETS := [2, 3, 4, 5]
# 0.0.8.21 (#207) : cases du premier sac dans la barre ; le deuxième sac a sa propre zone (« sac », BAG_SLOTS cases).
const BAG := [6, 7, 8, 9]
const BAG_SLOTS := 4
const BAG_ID := "sac_filet"
# Charge d'un sac en filet : environ 4,3 kg (3,45 à 5 kg selon sa fabrication, bag_capacity) et BAG_VOLUME litres.
# 0.0.8.24 (demande de l'utilisateur : « jusqu'à 5 kilos ») : avant 2,5 à 3,5 kg.
const BAG_LOAD := 4300.0
const BAG_VOLUME := 10.0
# Fil des cordelettes (lien) : 0 ortie, 1 lin, 2 herbe ; bretelle : 0 cordelette, 1 liane.
const BAG_CORD_FACTORS := [1.0, 1.1, 0.9]
const BAG_ROWS := Vector2i(6, 10)
# 0.0.7.4 (demande de l'utilisateur) : 1 kg pour les deux mains ensemble (0.0.7.6 : 1,4 kg), 500 g pour les quatre poches.
# 0.0.7.19 (demande de l'utilisateur) : 4 kg par main, 8 kg à deux mains ; et un volume : 1,5 L par main, 3 L à deux
# mains, 0,5 L pour les poches (instance_volume : le bois compte par sa longueur, 1 L par mètre). Au-delà de ce que tient
# une main (poids, volume ou nombre), l'objet se porte à deux mains (l'autre main ne prend plus rien) et on marche plus
# lentement (carry_factor). Petits objets qui tomberaient : un nombre au plus par main (HAND_COUNTS).
# 0.0.8.57 (décisions de l'utilisateur) : les deux cases « main » de la barre sont celles de la main droite, qui porte :
# 2,5 kg par case ; un objet de plus de 2,5 kg prend les deux cases, 5 kg au plus (avant : 4 kg par main, 8 kg à deux) ;
# au-delà, il faut le couper. L'objet choisi (molette, touches), où qu'il soit, est pris dans la main gauche (world.gd).
const HANDS_LIMIT := 5000.0
const BAG_TARE := 150.0
const TWO_HANDS := 2500.0
# 0.0.8.57 : porter ralentit toujours un peu, selon le poids des deux cases des mains : 6 % par kg (30 % à 5 kg).
const CARRY_SLOW_PER_KG := 0.06
const HAND_VOLUME := 1.5
const HANDS_VOLUME := 3.0
# 0.0.8.7 (demande de l'utilisateur) : poches 1 kg (avant 500 g), cailloux plus lourds.
const POCKETS_LIMIT := 1000.0
const POCKETS_VOLUME := 0.5
const HAND_COUNTS := {"noisette": 5, "noisette_decortiquee": 5, "pomme": 2, "pomme_epluchee": 2, "caillou": 4, "eclat": 4, "coquilles_noisette": 10, "viande_rat_demon": 2, "viande_rat_demon_cuite": 2, "filet_piranha": 3, "filet_piranha_cuit": 3}
# 0.0.8.3 (demandes de l'utilisateur) : dans les mains, les objets comptés (HAND_COUNTS) ne comptent plus en litres, seulement
# en nombre : 2 pommes par main, 3 pommes en tout pour les deux mains ; 5 noisettes par main, 10 avec les deux
# (BOTH_HANDS_COUNTS : total des deux mains, une pile tenue à deux mains comprise). Les poches gardent poids et volume,
# avec en plus un nombre au plus par poche (POCKET_COUNTS : 15 noisettes, plus faciles à garder en poche qu'en main).
const BOTH_HANDS_COUNTS := {"pomme": 3, "pomme_epluchee": 3, "noisette": 10, "noisette_decortiquee": 10, "viande_rat_demon": 4, "viande_rat_demon_cuite": 4, "filet_piranha": 6, "filet_piranha_cuit": 6}
const POCKET_COUNTS := {"noisette": 15, "noisette_decortiquee": 15}
# 0.0.8.65 : une pomme épluchée garde 90 % de son poids (le reste : les épluchures).
const PEEL_SHARE := 0.9
# Volume d'une noisette (litres) : une boule de 2 cm.
const FIBER_VOLUME := 0.01
const LIANE_VOLUME := 0.4
# 0.0.8.6 (#145) : liens des outils (« lien ») : ficelles puis liane.
const BIND_NAMES := ["ficelle d'ortie", "ficelle de lin", "ficelle d'herbe", "liane"]
# 0.0.8.5 (#211) : têtes taillées : pierre (0 calcaire, 1 silex) et taille (3 petite, 4 moyenne, 5 grande).
const HEAD_STONES := ["calcaire", "silex"]
const HEAD_SIZE_NAMES := {3: "petite (moins bonne)", 4: "moyenne", 5: "grande (la meilleure)"}
const HAZELNUT_VOLUME := 4.0 / 3.0 * PI * 0.01 * 0.01 * 0.01 * 1000.0
const HANDFUL_VOLUME := 0.25
const WOOD_LITERS_PER_METER := 1.0
# Valeur d'outil de la pioche (même valeur que world_base.gd PICKAXE) ; -1 : main vide ou objet sans usage.
const PICKAXE := 3
# Poids d'un caillou selon sa taille (1 à 7, comme rocks.gd), en grammes. 0.0.7.6 : la taille 6 (1,1 kg) se ramasse ; la 7, non.
# 0.0.8.7 (demande de l'utilisateur) : 2,5 fois plus lourds (avant 50 g à 2 kg), plus proches de leur taille.
const PEBBLE_WEIGHTS := [125.0, 300.0, 625.0, 1000.0, 1750.0, 2750.0, 5000.0]
const PICKABLE_SIZE := 6
# 0.0.7.5 : pommes en trois tailles (taille 2 : la normale) et cinq couleurs, comme les vraies.
const APPLE_WEIGHTS := [130.0, 200.0, 300.0]
# 0.0.9.4 (demande de l'utilisateur : « un tout petit peu plus grand ») : les noisettes dessinées 1,5 fois plus grandes
# (dans l'arbre, en main, au sol) ; leur diamètre enregistré et leur poids ne changent pas.
const HAZELNUT_LOOK := 1.5
const APPLE_SIZES := [0.075, 0.105, 0.13]
const APPLE_COLORS := [Color("#6aa531"), Color("#b5281c"), Color("#dcbb2c"), Color("#7a4a26"), Color("#c9452a")]
const APPLE_COLOR_NAMES := ["verte", "rouge", "jaune", "brune", "rouge et jaune"]
# Caractéristiques gardées pour chaque objet unique (et leur type).
const INSTANCE_FIELDS := {"taille": TYPE_INT, "poids": TYPE_FLOAT, "forme": TYPE_INT, "rotation": TYPE_FLOAT, "couleur": TYPE_INT, "coups": TYPE_INT, "sac_id": TYPE_INT, "diametre": TYPE_FLOAT,
	# 0.0.7.8 : bâtons et troncs : longueur (m), épaisseur (cm), essence (espèce d'arbre), âge et souplesse (1 à 5,
	# enregistrés dès maintenant ; leurs effets viendront avec la fabrication, #228).
	"longueur": TYPE_FLOAT, "epaisseur": TYPE_FLOAT, "fin": TYPE_FLOAT, "essence": TYPE_INT, "age": TYPE_INT, "souplesse": TYPE_INT,
	# 0.0.7.26 (#212) : bois mort (1), tordu (1), pourri (1), rejet de noisetier (1) ; 0 ou absent : non.
	"morte": TYPE_INT, "tordue": TYPE_INT, "pourrie": TYPE_INT, "rejet": TYPE_INT,
	# 0.0.8.5 (#211) : tête taillée : sa pierre (0 calcaire, 1 silex) ; sa taille (3 petite, 4 moyenne, 5 grande).
	"pierre": TYPE_INT,
	# 0.0.8.6 (#211, #145) : bâton fendu (1) ; outil ficelé : son lien (0 ortie, 1 lin, 2 herbe : ficelles ; 3 liane) et son
	# nombre de tours.
	"fendue": TYPE_INT, "lien": TYPE_INT, "tours": TYPE_INT,
	# 0.0.8.21 (#207) : sac en filet : rangées de mailles (6 lâches à 10 serrées) et bretelle (0 cordelette, 1 liane).
	"rangees": TYPE_INT, "bretelle": TYPE_INT,
	# 0.0.8.23 : tas de feuilles au sol : son nombre de feuilles (1 à LEAF_PILE).
	"tas": TYPE_INT,
	# 0.0.8.10 : coups restants d'un outil (absent : neuf).
	"usure": TYPE_INT, "ecorce": TYPE_INT,
	# 0.1.1.1 (choix de l'utilisateur) : lien déjà refait (1), une seule fois par outil ; tête d'un outil défait : % de coups
	# qu'il lui restait (absent : neuve).
	"relie": TYPE_INT, "reste": TYPE_INT,
	# 0.0.8.83 : épieu durci au feu (1).
	"durci": TYPE_INT,
	# 0.0.8.65 : écorces déjà enlevées d'un bois en partie écorcé (ecorce = 1 : toutes).
	"ecorcage": TYPE_INT,
	# 0.0.8.65 : torche plantée debout au sol (seulement au sol). 0.0.8.84 : épieu lancé planté dans le sol (1) ou dans
	# un tronc (2), « penche » : son inclinaison (radians depuis la verticale, sa pointe en bas au-delà de PI / 2).
	"plantee": TYPE_INT, "penche": TYPE_FLOAT,
	# 0.0.8.44 : torche ou feu allumé (1), minutes de jeu qu'il brûle encore ; bâton brûlé (une torche finie).
	"allume": TYPE_INT, "brule": TYPE_FLOAT, "brulee": TYPE_INT,
	# 0.0.9.13 (#344) : feu de camp ou torche qui a déjà brûlé (1) : éteint, il devient « Feu de camp éteint », « Torche éteinte ».
	"servi": TYPE_INT,
	# 0.0.8.48 : solidité d'un sac porté, en % (absent : neuf, 100).
	"solidite": TYPE_FLOAT}
# Matières : valeurs de smooth_terrain.gd (SAND 0, STONE 1, DIRT 2, CLAY 4, MUD 5, DARK_STONE 6, GRAVEL 8, LIMESTONE 9,
# FLINT 11). Poids : une poignée. 0.0.7.6 (plus réaliste, accepté par l'utilisateur) : une grosse poignée d'environ 0,25 L × la
# densité de la matière ; elle compte toujours pour une sous-cellule de 50 cm (règle de jeu).
# « forme » : objet unique (caillou, éclat, fruit) ; « aspect » : rendu des pierres (0 pierre, 1 calcaire, 2 silex).
const ITEMS := {
	"sable": {"nom": "Sable", "matiere": 0, "poids": 400.0, "couleur": Color("#c9a467")},
	"terre": {"nom": "Terre", "matiere": 2, "poids": 325.0, "couleur": Color("#6e4a2c")},
	"argile": {"nom": "Argile", "matiere": 4, "poids": 450.0, "couleur": Color("#8c8a84")},
	"boue": {"nom": "Boue", "matiere": 5, "poids": 400.0, "couleur": Color("#4b3b2b")},
	"gravier": {"nom": "Gravier", "matiere": 8, "poids": 440.0, "couleur": Color("#8a8276")},
	"pierre": {"nom": "Pierre", "matiere": 1, "poids": 650.0, "couleur": Color("#7d7a75")},
	"calcaire": {"nom": "Calcaire", "matiere": 9, "poids": 650.0, "couleur": Color("#c4bca8")},
	"pierre_sombre": {"nom": "Pierre sombre", "matiere": 6, "poids": 750.0, "couleur": Color("#4a4744")},
	"silex": {"nom": "Silex", "matiere": 11, "poids": 650.0, "couleur": Color("#2e2e33")},
	"pioche": {"nom": "Pioche", "outil": PICKAXE, "poids": 0.0, "couleur": Color("#8d9196")},
	# 0.0.7.3 : cailloux ramassés au sol (« taille » 1 à 7).
	"caillou": {"nom": "Caillou", "forme": "caillou", "aspect": 0, "couleur": Color("#7d7a75")},
	"caillou_calcaire": {"nom": "Caillou de calcaire", "forme": "caillou", "aspect": 1, "couleur": Color("#c4bca8")},
	"caillou_silex": {"nom": "Rognon de silex", "forme": "caillou", "aspect": 2, "couleur": Color("#2e2e33")},
	# 0.0.7.3 : morceaux de pierre cassée à la pioche (« poids » propre à chacun).
	"eclat_pierre": {"nom": "Éclat de pierre", "forme": "eclat", "aspect": 0, "couleur": Color("#7d7a75")},
	"eclat_pierre_sombre": {"nom": "Éclat de pierre sombre", "forme": "eclat", "couleur": Color("#4a4744")},
	"eclat_calcaire": {"nom": "Éclat de calcaire", "forme": "eclat", "aspect": 1, "couleur": Color("#c4bca8")},
	"eclat_silex": {"nom": "Éclat de silex", "forme": "eclat", "aspect": 2, "couleur": Color("#2e2e33")},
	"charbon": {"nom": "Morceau de charbon", "forme": "eclat", "couleur": Color("#18181b")},
	# 0.0.7.5 : fruits (onglet Fruits en Créatif).
	"pomme": {"nom": "Pomme", "forme": "fruit", "couleur": Color("#b5281c")},
	"noisette": {"nom": "Noisette", "forme": "fruit", "poids": 3.0, "couleur": Color("#8a5a2b")},
	# 0.0.8.65 (demande de l'utilisateur) : Écorcer / Éplucher : la noisette décortiquée au caillou, la pomme épluchée à
	# l'éclat ; leurs coquilles et épluchures restent (à jeter ou à poser).
	"noisette_decortiquee": {"nom": "Noisette décortiquée", "forme": "fruit", "poids": 1.5, "couleur": Color("#d8b47e")},
	"pomme_epluchee": {"nom": "Pomme épluchée", "forme": "fruit", "couleur": Color("#efe0a8")},
	"coquilles_noisette": {"nom": "Coquilles de noisette", "forme": "eclat", "poids": 1.5, "couleur": Color("#7a4f28")},
	"epluchures_pomme": {"nom": "Épluchures de pomme", "forme": "eclat", "poids": 15.0, "couleur": Color("#b5281c")},
	# 0.0.8.2 (#231) : orbe de retour (return_orb.gd), 200 g, 2 dl (volume : poids / 1 kg par L).
	"orbe_retour": {"nom": "Orbe de retour", "forme": "orbe", "poids": 200.0, "couleur": Color("#3fd6c8")},
	# 0.0.9.4 (demande de l'utilisateur) : un animal choisi dans l'onglet Animaux du Créatif, dans une case de la barre :
	# en main, clic droit sur le sol pour le poser, clic gauche sur un animal pour le retirer (world.gd). 0.0.9.16 (#352) :
	# aussi en Survie (1 kg chacun) ; jamais au sol (jeté : l'animal est lâché). Image : le portrait de l'espèce (« espece »).
	# 0.0.9.27 (choix de l'utilisateur, 21.12) : ils s'appellent « œufs » (même dessin rond ; dorés pour les célestes).
	"animal_ecureuil": {"nom": "Œuf d'écureuil", "forme": "animal", "espece": "ecureuil", "poids": 1000.0, "couleur": Color("#b0643a")},
	# 0.0.9.5 (#330, #59) : le renard et la sphère.
	"animal_renard": {"nom": "Œuf de renard", "forme": "animal", "espece": "renard", "poids": 1000.0, "couleur": Color("#de6a1a")},
	"animal_sphere": {"nom": "Œuf de sphère", "forme": "animal", "espece": "sphere", "poids": 1000.0, "couleur": Color("#b48cff")},
	# 0.0.9.6 (#326) : les premiers hostiles, et leurs viandes (scripts/items/meat.gd) : crues ou cuites au feu (onglet
	# Nourriture du Créatif) ; le filet flotte. Poids : un morceau ; cuit, il a perdu un peu d'eau.
	"animal_rat_demon": {"nom": "Œuf de rat démon", "forme": "animal", "espece": "rat_demon", "poids": 1000.0, "couleur": Color("#8a4fc9")},
	"animal_piranha": {"nom": "Œuf de piranha", "forme": "animal", "espece": "piranha", "poids": 1000.0, "couleur": Color("#c8582e")},
	# 0.0.9.8 (#60) : Brioche (un seul par monde : le poser déplace celui qu'on a posé ; celui du monde reste chez lui).
	"animal_brioche": {"nom": "Œuf de Nekoshi", "forme": "animal", "espece": "brioche", "poids": 1000.0, "couleur": Color("#f2efe9")},
	# 0.0.9.11 (#189) : le pic (posé au sol, il s'envole sur un arbre proche).
	"animal_pic": {"nom": "Œuf de pic", "forme": "animal", "espece": "pic", "poids": 1000.0, "couleur": Color("#d8262a")},
	# 0.0.9.29 (#377), 0.0.9.40 (#391) : les boussoles des animaux (scripts/animals/animal_detector.gd), au bout de l'onglet Animaux du
	# Créatif : celle de tous les animaux (l'ancien détecteur), et une par espèce (dans son « + »).
	"detecteur_animaux": {"nom": "Boussole des animaux", "forme": "boussole", "poids": 200.0, "couleur": Color("#f2a93b")},
	"boussole_ecureuil": {"nom": "Boussole à écureuils", "forme": "boussole", "poids": 200.0, "couleur": Color("#f2a93b")},
	"boussole_pic": {"nom": "Boussole à pics", "forme": "boussole", "poids": 200.0, "couleur": Color("#f2a93b")},
	"boussole_renard": {"nom": "Boussole à renards", "forme": "boussole", "poids": 200.0, "couleur": Color("#f2a93b")},
	"boussole_brioche": {"nom": "Boussole de Nekoshi", "forme": "boussole", "poids": 200.0, "couleur": Color("#f2a93b")},
	"boussole_sphere": {"nom": "Boussole à sphères", "forme": "boussole", "poids": 200.0, "couleur": Color("#f2a93b")},
	"boussole_piranha": {"nom": "Boussole à piranhas", "forme": "boussole", "poids": 200.0, "couleur": Color("#f2a93b")},
	"boussole_rat_demon": {"nom": "Boussole à rats démons", "forme": "boussole", "poids": 200.0, "couleur": Color("#f2a93b")},
	"viande_rat_demon": {"nom": "Viande de rat démon", "forme": "viande", "poids": 220.0, "couleur": Color("#a8455c")},
	"viande_rat_demon_cuite": {"nom": "Viande de rat démon cuite", "forme": "viande", "poids": 170.0, "couleur": Color("#7a4225")},
	"filet_piranha": {"nom": "Filet de piranha", "forme": "viande", "poids": 110.0, "couleur": Color("#eda58a")},
	"filet_piranha_cuit": {"nom": "Filet de piranha cuit", "forme": "viande", "poids": 85.0, "couleur": Color("#d39550")},
	# 0.0.8.4 (#213) : fibres récoltées (R maintenu) sur les orties, le lin et les herbes longues, 1 à 3 par plante ;
	# liane récoltée sur un tilleul (lien grossier). Pour tresser la ficelle et ficeler (0.0.8.5, 0.0.8.6).
	"fibre_ortie": {"nom": "Fibre d'ortie", "forme": "fibre", "poids": 2.0, "couleur": Color("#7f8f5a")},
	"fibre_lin": {"nom": "Fibre de lin", "forme": "fibre", "poids": 2.0, "couleur": Color("#cdbf8e")},
	"fibre_herbe": {"nom": "Fibre d'herbe", "forme": "fibre", "poids": 2.0, "couleur": Color("#9fae5e")},
	# 0.0.8.6 (demande de l'utilisateur) : une vraie liane, environ 3 m enroulés en boucles : 300 g, 0,4 L.
	"liane": {"nom": "Liane", "forme": "liane", "poids": 300.0, "couleur": Color("#5d6b34")},
	# 0.0.8.8 (demande de l'utilisateur) : herbe arrachée du sol (pour voir ce qui est tombé dans l'herbe) : reste au sol,
	# ramassable ; pas encore d'usage.
	"herbe_arrachee": {"nom": "Herbe arrachée", "forme": "fibre", "poids": 15.0, "couleur": Color("#6f9a3c")},
	# 0.0.8.15 (#239, demandes de l'utilisateur) : plantes entières (arrachées avec leurs racines, à replanter) et motte de
	# gazon (prise sur l'herbe, à poser sur la terre : l'herbe y repousse). « plante » : sorte de plants.gd.
	"plante_ortie": {"nom": "Plant d'ortie", "forme": "plante", "plante": 0, "poids": 120.0, "couleur": Color("#5f7a34")},
	"plante_lin": {"nom": "Plant de lin", "forme": "plante", "plante": 1, "poids": 60.0, "couleur": Color("#8fa05a")},
	"plante_herbe": {"nom": "Plant d'herbes longues", "forme": "plante", "plante": 2, "poids": 90.0, "couleur": Color("#7d9a45")},
	# 0.0.9.7 (#328) : la Ronronnelle (génération 35), plante préférée de Brioche : se cueille ou s'arrache entière, se replante.
	"ronronnelle": {"nom": "Ronronnelle", "forme": "plante", "plante": 3, "poids": 50.0, "couleur": Color("#e8b878")},
	"gazon": {"nom": "Motte de gazon", "forme": "gazon", "poids": 450.0, "couleur": Color("#5e8a2f")},
	# 0.0.8.5 (#213, #211) : ficelle tressée (3 fibres du même type, 33 cm ; elle garde son type) ; têtes taillées dans un
	# silex ou un calcaire (crafting_rules.gd).
	"ficelle_ortie": {"nom": "Ficelle d'ortie", "forme": "ficelle", "poids": 6.0, "couleur": Color("#6f7d4c")},
	"ficelle_lin": {"nom": "Ficelle de lin", "forme": "ficelle", "poids": 6.0, "couleur": Color("#c2b27c")},
	"ficelle_herbe": {"nom": "Ficelle d'herbe", "forme": "ficelle", "poids": 6.0, "couleur": Color("#8e9c52")},
	# 0.0.8.21 (#207, demande de l'utilisateur : une ficelle seule est trop fine) : cordelette, 3 ficelles du même type
	# tressées ensemble (plus épaisse) ; sac en filet noué avec 4 cordelettes (3 pour les mailles, 1 pour la bretelle ; 5 avant 0.0.8.66).
	"cordelette_ortie": {"nom": "Cordelette d'ortie", "forme": "ficelle", "poids": 18.0, "couleur": Color("#64713f")},
	"cordelette_lin": {"nom": "Cordelette de lin", "forme": "ficelle", "poids": 18.0, "couleur": Color("#b9a66c")},
	"cordelette_herbe": {"nom": "Cordelette d'herbe", "forme": "ficelle", "poids": 18.0, "couleur": Color("#7f8d45")},
	"sac_filet": {"nom": "Sac en filet", "forme": "sac", "poids": 90.0, "couleur": Color("#b9a66c")},
	# 0.0.8.48 : sac usé jusqu'au bout : il ne porte plus rien (réparer : plus tard).
	"sac_casse": {"nom": "Sac cassé", "forme": "sac", "poids": 90.0, "couleur": Color("#7d7258")},
	"tete_hache": {"nom": "Tête de hache", "forme": "tete", "couleur": Color("#2e2e33")},
	"tete_pioche": {"nom": "Tête de pioche", "forme": "tete", "couleur": Color("#2e2e33")},
	# 0.0.8.6 (#211) : tête glissée dans un bâton fendu (à ficeler), puis outil ficelé (#145 : pierre et taille de la tête,
	# bois du manche, lien, tours). Ils ne servent pas encore (0.0.8.8).
	"hache_a_ficeler": {"nom": "Hache à ficeler", "forme": "outil_brut", "couleur": Color("#7a5634")},
	"pioche_a_ficeler": {"nom": "Pioche à ficeler", "forme": "outil_brut", "couleur": Color("#7a5634")},
	"hache_pierre": {"nom": "Hache en pierre", "forme": "outil_pierre", "couleur": Color("#7a5634")},
	"pioche_pierre": {"nom": "Pioche en pierre", "forme": "outil_pierre", "couleur": Color("#7a5634")},
	# 0.0.7.8 : bois d'un arbre coupé (#212) : tronc et branches, chacun unique.
	"tronc": {"nom": "Tronc", "forme": "bois", "couleur": Color("#6b4a2e")},
	"branche": {"nom": "Branche", "forme": "bois", "couleur": Color("#7a5634")},
	# 0.0.7.12 (demande de l'utilisateur) : branche cassée avec ses feuilles (« Tige de noisetier », « Rameau de
	# pommier »…) ; seule la taille compte : un même petit feuillage pour tous (icône, au sol).
	"rameau": {"nom": "Rameau", "forme": "bois", "feuilles": true, "couleur": Color("#7a5634")},
	# 0.0.8.25 (idée validée par l'utilisateur) : navette : une branche fine (1 à 2,5 cm, 15 à 40 cm) fendue au bout, sur
	# laquelle la ficelle est enroulée d'avance : choisie pour Ficeler, deux fois plus vite (crafting_ui).
	"navette": {"nom": "Navette", "forme": "bois", "couleur": Color("#8a6440")},
	# 0.0.8.44 (#214, #209, demandes de l'utilisateur) : écorce (Écorcer), écorce de pin (résineuse : la torche forte),
	# archet à feu (allume le feu), feu de camp (posé au sol), torche et torche forte (allumées au feu).
	"ecorce": {"nom": "Écorce", "forme": "eclat", "poids": 30.0, "couleur": Color("#6b4f37")},
	"ecorce_pin": {"nom": "Écorce de pin", "forme": "eclat", "poids": 30.0, "couleur": Color("#8a4b2a")},
	"archet": {"nom": "Archet à feu", "forme": "bois", "poids": 250.0, "couleur": Color("#8a6440")},
	# 0.0.9.8 (#337, demande de l'utilisateur) : « mains » : se porte seulement dans les mains (hands_only).
	"feu_camp": {"nom": "Feu de camp", "forme": "feu", "poids": 3000.0, "couleur": Color("#7d7a75"), "mains": true},
	"torche": {"nom": "Torche", "forme": "bois", "couleur": Color("#7a5634")},
	"torche_forte": {"nom": "Torche forte", "forme": "bois", "couleur": Color("#5e3a22")},
	# 0.0.9.10 (#329, idée de l'utilisateur du 13.12) : la pelote de fibres de Brioche, attachée par une ficelle au bout
	# d'un bâton (pelote.gd) : agitée devant Brioche, il joue (sa confiance monte).
	"pelote": {"nom": "Pelote de fibres", "forme": "pelote", "poids": 150.0, "couleur": Color("#c7a866")},
	# 0.0.9.34 (#380, choix de l'utilisateur) : la balle de fibres, sans bâton (5 fibres et une ficelle) : elle se lance (clic
	# droit maintenu : plus loin) ; Nekoshi, les écureuils et les renards courent après (animals.gd, « La balle de fibres »).
	"balle_fibres": {"nom": "Balle de fibres", "forme": "balle", "poids": 12.0, "couleur": Color("#c7a866")},
	# 0.0.8.83 (demande de l'utilisateur : une première arme, de la préhistoire) : épieu (une longue branche droite, la
	# pointe taillée à l'éclat ; durcie au feu, elle dure plus) et gourdin (une branche épaisse, la poignée écorcée).
	# Pas encore de dégâts : on les tient, on frappe dans le vide ; l'épieu se lance (0.0.8.84).
	"epieu": {"nom": "Épieu", "forme": "bois", "arme": true, "couleur": Color("#9a7a50")},
	"gourdin": {"nom": "Gourdin", "forme": "bois", "arme": true, "couleur": Color("#6f5034")},
	# 0.0.8.23 (demandes de l'utilisateur : « il faut qu'on enlève nous-mêmes les feuilles », « elles restent de la même
	# taille », tas de 20 feuilles) : feuilles tombées d'une branche ou d'un arbre couché (R), au sol en tas de LEAF_PILE
	# feuilles au plus, ramassées tas par tas ; nommées selon leur arbre. Une feuille : une plaque du feuillage des arbres
	# (environ 190 pour une tige de noisetier). Légères mais encombrantes : 1,5 g, 25 ml. Pas encore d'usage.
	"feuilles": {"nom": "Feuilles", "forme": "feuilles", "poids": 1.5, "couleur": Color("#5b8a36")},
}
const LEAFY_NAMES := ["Rameau de pommier", "Tige de noisetier", "Rameau de pin", "Rameau de tilleul"]
const LEAF_NAMES := ["Feuilles de pommier", "Feuilles de noisetier", "Aiguilles de pin", "Feuilles de tilleul"]
const LEAF_PILE := 20
const LEAF_VOLUME := 0.025
const PELOTE_VOLUME := 0.35
# 0.0.9.34 (#380) : la balle de fibres : une boule de 11 cm, qui se tasse un peu.
const BALLE_VOLUME := 0.45
# 0.0.7.18 : bois du Créatif : tronc (gros bout, petit bout) puis branche (cm), 1 m de long.
const CATALOG_WOOD := [20.0, 18.0, 4.0, 3.4]
const ESSENCE_NAMES := ["pommier", "noisetier", "pin", "tilleul"]
# Catégories de l'inventaire en Créatif, dans l'ordre des onglets (0.0.7.5 : Cailloux et Fruits ; l'onglet Inventaire,
# tout à droite, est dans inventory_ui.gd). Objets illimités : identifiant, avec leur modèle (CATALOG_MODELS).
const CATEGORIES := [
	{"id": "natural", "nom": "Matériaux naturels", "objets": ["sable", "terre", "argile", "boue", "gravier", "pierre", "calcaire", "pierre_sombre", "silex"]},
	{"id": "pebbles", "nom": "Cailloux", "objets": ["caillou", "caillou_calcaire", "caillou_silex", "charbon"]},
	# 0.0.9.6 (#326, choix de l'utilisateur) : l'onglet Fruits devient Nourriture, avec les viandes crues et cuites.
	{"id": "fruits", "nom": "Nourriture", "objets": ["pomme", "noisette", "pomme_epluchee", "noisette_decortiquee", "epluchures_pomme", "coquilles_noisette", "viande_rat_demon", "viande_rat_demon_cuite", "filet_piranha", "filet_piranha_cuit"]},
	# 0.0.9.58 : charbon, éclats de calcaire et de pierre sombre, outils à ficeler, herbe et feuilles : ils y manquaient.
	# 0.0.8.5 : têtes de hache et de pioche taillées (silex, grandes).
	# 0.0.8.26 (demande de l'utilisateur) : les éclats tranchants aussi.
	# 0.0.8.37 (demande de l'utilisateur) : la navette aussi.
	# 0.0.8.83 (demande de l'utilisateur) : épieu (et durci au feu) et gourdin.
	{"id": "tools", "nom": "Outils", "objets": ["tete_hache", "tete_pioche", "hache_a_ficeler", "pioche_a_ficeler", "hache_pierre", "pioche_pierre", "eclat_silex", "eclat_calcaire", "eclat_pierre", "eclat_pierre_sombre", "navette", "epieu", "epieu:durci", "gourdin"]},
	# 0.0.7.18 (demande de l'utilisateur) : pour chaque espèce, un tronc (20 cm × 1 m) et une branche (4 cm × 1 m),
	# séparés ; « objet:essence » (catalog_item).
	{"id": "wood", "nom": "Bois", "objets": ["tronc:0", "branche:0", "tronc:1", "branche:1", "tronc:2", "branche:2", "tronc:3", "branche:3"]},
	# 0.0.8.4 : fibres et liane (onglet Plantes, après Bois).
	# 0.0.8.15 (#239) : plantes entières et motte de gazon, à planter ou poser.
	# 0.0.8.26 (demande de l'utilisateur) : ficelles et cordelettes aussi.
	# 0.0.8.37 (demande de l'utilisateur) : ficelles et cordelettes dans « Objets transformés ».
	{"id": "plants", "nom": "Plantes", "objets": ["plante_ortie", "plante_lin", "plante_herbe", "ronronnelle", "gazon", "fibre_ortie", "fibre_lin", "fibre_herbe", "liane", "herbe_arrachee", "feuilles"]},
	{"id": "made", "nom": "Objets transformés", "objets": ["ficelle_ortie", "ficelle_lin", "ficelle_herbe", "cordelette_ortie", "cordelette_lin", "cordelette_herbe", "ecorce", "ecorce_pin", "sac_casse"]},
	# 0.0.8.26 (demande de l'utilisateur) : équipement : le sac en filet, la navette.
	# 0.0.8.37 (demandes de l'utilisateur) : l'orbe de retour ; la navette passe dans Outils.
	# 0.0.8.44 : archet à feu, feu de camp, torches.
	{"id": "equipment", "nom": "Équipement", "objets": ["sac_filet", "orbe_retour", "archet", "feu_camp", "torche", "torche_forte", "torche:allumee", "torche_forte:allumee", "pelote", "balle_fibres"]},
]
# Pour l'instant une seule version par objet : cailloux de taille 4, pomme rouge de taille 2.
const CATALOG_MODELS := {"epieu": {"essence": 1, "age": 3, "souplesse": 3, "epaisseur": 3.0, "fin": 2.4, "longueur": 1.6, "poids": 640.0}, "gourdin": {"essence": 0, "age": 4, "epaisseur": 8.0, "fin": 4.4, "longueur": 0.6, "poids": 1400.0}, "archet": {"essence": 1, "age": 3, "souplesse": 4, "epaisseur": 2.0, "fin": 1.6, "longueur": 0.7, "poids": 250.0}, "torche": {"essence": 1, "epaisseur": 3.0, "fin": 2.6, "longueur": 0.55, "poids": 260.0}, "torche_forte": {"essence": 1, "epaisseur": 3.4, "fin": 2.8, "longueur": 0.55, "poids": 300.0}, "feu_camp": {"brule": 120.0}, "eclat_silex": {"poids": 40.0}, "eclat_pierre": {"poids": 40.0}, "sac_filet": {"lien": 1, "rangees": 10, "bretelle": 0, "poids": 90.0}, "navette": {"essence": 1, "age": 3, "souplesse": 3, "epaisseur": 1.8, "fin": 1.5, "longueur": 0.3, "poids": 60.0}, "caillou": {"taille": 4}, "caillou_calcaire": {"taille": 4}, "caillou_silex": {"taille": 4}, "pomme": {"taille": 2, "couleur": 1}, "tete_hache": {"pierre": 1, "taille": 5, "poids": 420.0}, "tete_pioche": {"pierre": 1, "taille": 5, "poids": 420.0}, "eclat_calcaire": {"poids": 40.0}, "eclat_pierre_sombre": {"poids": 40.0}, "charbon": {"poids": 150.0}, "feuilles": {"essence": 0, "tas": 20}, "hache_a_ficeler": {"pierre": 1, "taille": 5, "essence": 1, "age": 3, "souplesse": 3, "epaisseur": 3.5, "longueur": 0.6, "poids": 690.0}, "pioche_a_ficeler": {"pierre": 1, "taille": 5, "essence": 1, "age": 3, "souplesse": 3, "epaisseur": 3.5, "longueur": 0.6, "poids": 690.0}, "hache_pierre": {"pierre": 1, "taille": 5, "essence": 1, "age": 3, "souplesse": 3, "epaisseur": 3.5, "longueur": 0.6, "lien": 1, "tours": 8, "poids": 700.0}, "pioche_pierre": {"pierre": 1, "taille": 5, "essence": 1, "age": 3, "souplesse": 3, "epaisseur": 3.5, "longueur": 0.6, "lien": 1, "tours": 8, "poids": 700.0}}

signal changed

var mode := CREATIVE
var _stores := {SURVIVAL: _empty_store(), CREATIVE: _empty_store()}

static func _empty_store() -> Dictionary:
	var grid := []
	grid.resize(GRID_SIZE)
	grid.fill({})
	var bar := []
	bar.resize(BAR_SIZE)
	bar.fill({})
	var bag := []
	bag.resize(BAG_SLOTS)
	bag.fill({})
	return {"grid": grid, "bar": bar, "selected": 0, "sacs": [{}, {}], "sac": bag}

func _store() -> Dictionary:
	return _stores[mode]

func set_mode(new_mode: String) -> void:
	mode = new_mode if new_mode in [SURVIVAL, CREATIVE] else CREATIVE
	current_mode = mode
	var store := _store()
	if mode == CREATIVE:
		_tidy_creative()
	if not usable("bar", store.selected):
		store.selected = 0
	changed.emit()

# 0.0.9.14 (#356) : en Créatif, une case de la barre qui n'existe plus (cases du sac sans sac porté ; monde d'avant, où
# toute la barre servait) : son objet va dans la grille (première case libre), rien ne se perd.
func _tidy_creative() -> void:
	var store := _store()
	for index in range(BAR_SIZE):
		var value: Dictionary = store.bar[index]
		if value.is_empty() or usable("bar", index):
			continue
		var free: int = store.grid.find({})
		if free < 0:
			return
		store.grid[free] = value
		store.bar[index] = {}

# area : « grid » (grille de 5 × 10), « bar » (barre d'objets) ou « sac » (deuxième sac, 0.0.8.21).
func size_of(area: String) -> int:
	if area == "sol":
		return BAG_SLOTS
	return BAR_SIZE if area == "bar" else (BAG_SLOTS if area == "sac" else GRID_SIZE)

func item(area: String, index: int) -> Dictionary:
	if area == "sol" and not _store().has("sol"):
		return {}
	if index < 0 or index >= size_of(area):
		return {}
	return _store()[area][index]

# Survie : seulement les mains, les poches et les sacs portés (pas de grille). 0.0.9.14 (#356, demande de l'utilisateur) :
# le Créatif rangé pareil (mains, poches, cases des sacs seulement avec un sac porté), plus sa grille de 5 × 10.
func usable(area: String, index: int) -> bool:
	if index < 0 or index >= size_of(area):
		return false
	if area == "sol":
		return not ground_bag.is_empty() and _store().has("sol")
	if area == "sac":
		# 0.0.9.13 (#345) : le 2e sac porté en Créatif aussi.
		return bag_worn(1) or bag2_in_bar()
	if mode == CREATIVE and area == "grid":
		return true
	return area == "bar" and (index in HANDS or (index in POCKETS and (not bag2_in_bar() or bag_worn(1))) or (index in BAG and bag_worn(0)))

# Cases de la barre montrées : les mains, les poches et le sac porté (0.0.9.14 : Créatif aussi). 0.0.7.10 : objet lourd porté à
# deux mains : une seule case pour les deux mains (l'autre main n'est plus une case : une de moins dans la barre).
func bar_slots() -> Array:
	var heavy := two_handed()
	return range(BAR_SIZE).filter(func(index): return usable("bar", index) and not (heavy >= 0 and index in HANDS and index != heavy))

# --- Objets ---

static func is_object(value: Dictionary) -> bool:
	return ITEMS.get(value.get("objet", ""), {}).has("forme")

static func catalog_item(id: String) -> Dictionary:
	# 0.0.8.65 (demande de l'utilisateur) : torches allumées à part dans le Créatif (« torche:allumee »), avec toute leur
	# durée (10 h, torche forte 5 h).
	if id.ends_with(":allumee"):
		var lit := catalog_item(id.get_slice(":", 0))
		lit.allume = 1
		lit.servi = 1
		lit.brule = Fire.torch_minutes(lit.objet)
		return lit
	# 0.0.8.83 : épieu durci au feu (« epieu:durci »).
	if id.ends_with(":durci"):
		var hard := catalog_item(id.get_slice(":", 0))
		hard.durci = 1
		return hard
	# 0.0.7.18 : bois du Créatif : « tronc:2 » = un tronc de pin, toujours le même (graine fixe), illimité.
	if id.contains(":"):
		var parts := id.split(":")
		var essence := int(parts[1])
		var trunk: bool = parts[0] == "tronc"
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(id)
		var wood := wood_piece(parts[0], essence, CATALOG_WOOD[0] if trunk else CATALOG_WOOD[2], 1.0, rng)
		wood.epaisseur = CATALOG_WOOD[0] if trunk else CATALOG_WOOD[2]
		wood.fin = CATALOG_WOOD[1] if trunk else CATALOG_WOOD[3]
		wood.age = 2
		wood.forme = 1
		return wood
	var value := {"objet": id}
	value.merge(CATALOG_MODELS.get(id, {}))
	if id == "feu_camp":
		value.brule = Fire.start_minutes()
	return value

# Caractéristiques d'un objet (sans son identifiant) / objet complet à plat {"objet": id, …} (au sol, illimité).
static func traits(value: Dictionary) -> Dictionary:
	var kept := {}
	for field in INSTANCE_FIELDS:
		if value.has(field):
			kept[field] = value[field]
	return kept

static func flat(id: String, instance: Dictionary) -> Dictionary:
	var value := {"objet": id}
	value.merge(traits(instance))
	return value

# Un seul objet (ou une poignée) prêt à mettre dans une case.
static func single(flat_value: Dictionary) -> Dictionary:
	if is_object(flat_value):
		return {"objet": flat_value.objet, "pile": [traits(flat_value)]}
	return {"objet": flat_value.objet, "nombre": 1}

# --- Poids et piles ---

static func instance_weight(id: String, instance: Dictionary) -> float:
	# 0.0.8.41 : un sac posé plein pèse aussi son contenu.
	if id == BAG_ID and instance.has("sac_id"):
		return float(instance.get("poids", ITEMS.get(id, {}).get("poids", 0.0))) + bag_contents_weight(instance)
	if instance.has("poids"):
		return float(instance.poids)
	var spec: Dictionary = ITEMS.get(id, {})
	if instance.has("taille"):
		var size := int(instance.taille)
		if id == "pomme":
			return APPLE_WEIGHTS[clampi(size, 1, APPLE_WEIGHTS.size()) - 1]
		if spec.get("forme", "") == "caillou":
			return PEBBLE_WEIGHTS[clampi(size, 1, PEBBLE_WEIGHTS.size()) - 1]
	if id == "pomme":
		return APPLE_WEIGHTS[1]
	if id == "pomme_epluchee":
		return snappedf(APPLE_WEIGHTS[1] * PEEL_SHARE, 1.0)
	return float(spec.get("poids", 0.0))

# Poids d'une unité : le dernier objet d'une pile (celui qui sortira en premier), une poignée, ou le modèle illimité.
static func unit_weight(value: Dictionary) -> float:
	var id: String = value.get("objet", "")
	if value.has("pile") and not value.pile.is_empty():
		return instance_weight(id, value.pile[-1])
	return instance_weight(id, value)

static func count(value: Dictionary) -> int:
	if value.has("pile"):
		return value.pile.size()
	return int(value.get("nombre", 0))

static func unlimited(value: Dictionary) -> bool:
	return not value.is_empty() and not value.has("nombre") and not value.has("pile")

# 0.0.8.24 (demandes de l'utilisateur) : en Créatif, un objet pris dans le catalogue (illimité) compte pour CREATIVE_STACK
# (99, et il reste 99 : il ne diminue pas) ; un outil, toujours un seul à la fois.
const CREATIVE_STACK := 99
static var current_mode := CREATIVE

# 0.0.9.8 (#337, demande de l'utilisateur) : objet qui se porte seulement dans les mains (les deux premières cases de la
# barre), jamais en poche, dans un sac ni dans la grille du Créatif : le feu de camp.
static func hands_only(id: String) -> bool:
	return bool(ITEMS.get(id, {}).get("mains", false))

static func hand_place(area: String, index: int) -> bool:
	return area == "bar" and index in HANDS

# 0.0.8.37 (demande de l'utilisateur) : en Créatif, un sac se pose un par un, comme un outil (pas de pile de 99).
static func one_at_a_time(id: String) -> bool:
	# 0.0.8.44 : archet, feu de camp et torches aussi (chacun son état : allumé, ce qu'il lui reste à brûler).
	# 0.0.8.83 : les armes aussi.
	return is_tool(id) or ITEMS.get(id, {}).get("forme", "") in ["sac", "feu", "pelote", "balle", "boussole"] or id in ["archet", "torche", "torche_forte"] or is_weapon(id)

# 0.0.8.83 : épieu et gourdin.
static func is_weapon(id: String) -> bool:
	return bool(ITEMS.get(id, {}).get("arme", false))

# 0.0.9.4 : l'espèce d'un animal du Créatif (« animal_ecureuil » : « ecureuil ») ; "" pour tout autre objet.
# 0.0.9.16 (#352, demande de l'utilisateur) : de vrais objets, empilables, 1 kg chacun, gardés et utilisés aussi en Survie
# (clic droit sur le sol : l'animal apparaît, le nombre baisse de 1 ; jeté : il est lâché là). Brioche : un seul par
# monde ; en Survie, son objet dit où il vit et y emmène (world.gd), une fois.
static func animal_of(value: Dictionary) -> String:
	return str(ITEMS.get(value.get("objet", ""), {}).get("espece", ""))

static func animal_item(species: String) -> Dictionary:
	for id: String in ITEMS:
		if str(ITEMS[id].get("espece", "")) == species:
			# 0.0.9.16 (#352) : un seul (ils s'empilent : 1, 2, 3…).
			return {"objet": id, "pile": [{}]}
	return {}

static func is_tool(id: String) -> bool:
	var spec: Dictionary = ITEMS.get(id, {})
	return spec.has("outil") or spec.get("forme", "") in ["outil_brut", "outil_pierre"]

# 0.0.8.25 : une case du Créatif devenue une vraie pile : 99 (un outil : 1), avec les caractéristiques du modèle.
static func real_stack(value: Dictionary) -> Dictionary:
	if not unlimited(value):
		return value.duplicate(true)
	var amount := 1 if one_at_a_time(value.get("objet", "")) else CREATIVE_STACK
	if is_object(value):
		var pile := []
		for unit in range(amount):
			pile.append(traits(value))
		return {"objet": value.objet, "pile": pile}
	return {"objet": value.objet, "nombre": amount}

# 0.0.9.38 : objets « illimités » restés dans les cases du Créatif (pris au « + » avant 0.0.9.38) : de vraies piles de 99.
func make_real() -> void:
	if mode != CREATIVE:
		return
	var made := false
	for place: Array in _places():
		if unlimited(item(place[0], place[1])):
			_store()[place[0]][place[1]] = real_stack(item(place[0], place[1]))
			made = true
	if made:
		changed.emit()

# 0.0.8.25 (choix de l'utilisateur) : changer de mode en jouant garde le même inventaire : tout ce qu'on a (cases, sacs
# portés) passe dans l'autre mode, rangé selon ses règles (Survie : mains, poches, sacs ; poids, volume, nombre). Une case
# du Créatif devient une vraie pile (real_stack : 99). Rend ce qui ne tient pas : [[objet, nombre déjà rangé], …] (à
# poser au sol).
func carry_to(new_mode: String) -> Array:
	if not new_mode in [SURVIVAL, CREATIVE] or new_mode == mode:
		return []
	# 0.0.9.13 (#349, choix confirmé par l'utilisateur : un seul inventaire ; des objets disparaissaient ou apparaissaient,
	# surtout après avoir jeté et ramassé, car chaque mode gardait sa copie) : le même inventaire passe d'un mode à
	# l'autre, rien n'est copié. Vers le Créatif : tout reste à sa place (sacs portés compris, #345). Vers la Survie :
	# chaque objet reste à sa place si les règles de la Survie l'y acceptent, sinon il va ailleurs (un sac : sur l'épaule
	# s'il reste une place) ; seul ce qui ne tient nulle part est rendu (posé au sol).
	# Monde enregistré avant 0.0.9.13 au milieu d'un aller-retour Survie → Créatif (#266) : son retour d'avant, une fois.
	if mode == CREATIVE and new_mode == SURVIVAL and survival_kept:
		return _back_to_survival()
	var store: Dictionary = _store()
	_stores[new_mode] = store
	_stores[mode] = _empty_store()
	survival_kept = false
	creative_entry = {}
	set_mode(new_mode)
	if new_mode == CREATIVE:
		changed.emit()
		return []
	var values := []
	for area in ["bar", "sac", "grid"]:
		for index in range(store[area].size()):
			var value: Dictionary = store[area][index]
			if value.is_empty():
				continue
			store[area][index] = {}
			value = real_stack(value)
			var fits := fit_count(area, index, value)
			if fits >= count(value):
				store[area][index] = value
				continue
			var parts := _split(value, fits)
			if fits > 0:
				store[area][index] = parts[0]
			values.append(parts[1])
	var left := []
	for value in values:
		if wear_bag(value) >= 0:
			continue
		var added := add(value)
		if added < count(value):
			left.append([value, added])
	changed.emit()
	return left

# --- 0.0.8.62 (demande de l'utilisateur) : où vont les objets récupérés ---
# Une case choisie (S + E puis la molette, ou une case de l'inventaire sous la souris) reçoit ce qu'on récupère
# (ramasser, récupérer une poignée, récolter, la pierre cassée…) quand la case en main ne le prend pas (0.0.8.82 : avant,
# elle passait en premier) ; vide : automatique (l'autre main, puis une place libre n'importe où). Une par mode de jeu,
# enregistrée (« rangement »).
var destination_missed := false
var destination_reason := ""
var destination_item := {}

# 0.0.8.64 : pourquoi la case choisie n'a pas pris l'objet (message du jeu).
func destination_refusal_text() -> String:
	var name := plural_name(destination_item) if count(destination_item) > 1 else item_name(destination_item).to_lower()
	match destination_reason:
		"mailles":
			return "les %s passent entre les mailles du sac" % plural_name(destination_item)
		"lourd":
			return "trop lourd pour elle (%s)" % name
		"encombrant":
			return "plus assez de place pour %s" % name
		"nombre":
			return "elle en tient déjà assez (%s)" % name
		"occupee":
			return "elle tient déjà autre chose"
		"mains":
			return "%s se porte seulement dans les mains" % item_name(destination_item).to_lower()
	return "elle est pleine"

func destination() -> Array:
	var target: Array = _store().get("rangement", [])
	if target.size() == 2 and usable(target[0], int(target[1])):
		return [target[0], int(target[1])]
	return []

func set_destination(area: String, index: int) -> void:
	_store()["rangement"] = [area, index] if usable(area, index) else []
	changed.emit()

func clear_destination() -> void:
	_store()["rangement"] = []
	changed.emit()

# Choix à la molette : automatique, puis chaque case de la barre (Survie : mains, poches, sac), puis les cases du 2e sac.
func destination_choices() -> Array:
	var choices: Array = [[]]
	for index in bar_slots():
		choices.append(["bar", index])
	for index in range(BAG_SLOTS):
		if usable("sac", index):
			choices.append(["sac", index])
	var target := destination()
	if not target.is_empty() and not target in choices:
		choices.append(target)
	return choices

func cycle_destination(direction: int) -> void:
	var choices := destination_choices()
	var at: int = maxi(choices.find(destination()), 0)
	var next: Array = choices[wrapi(at + direction, 0, choices.size())]
	if next.is_empty():
		clear_destination()
	else:
		set_destination(next[0], next[1])

# Nom de la case choisie (« automatique » sinon).
func destination_name() -> String:
	var target := destination()
	if target.is_empty():
		return "automatique"
	var area: String = target[0]
	var index: int = target[1]
	if area == "grid":
		return "inventaire, case %d" % (index + 1)
	if mode == CREATIVE:
		return "barre, case %d" % (index + 1)
	if area == "bar" and index in HANDS:
		return "main droite, case %d" % (HANDS.find(index) + 1)
	# 0.0.8.64 : selon la barre (S + H).
	if is_pocket(area, index):
		return "poche %d" % (pocket_places().find([area, index]) + 1)
	var which := bag_of(area, index)
	return ("sac, case %d" if which == 0 else "2e sac, case %d") % (places_of_bag(maxi(which, 0)).find([area, index]) + 1)

# 0.0.8.61 (#266) : aller-retour Survie → Créatif → Survie, chaque mode avec sa copie (« survival_kept », « creative_entry ») ;
# remplacé en 0.0.9.13 par un seul inventaire (#349). Gardé seulement pour relire un monde enregistré en Créatif avant.
var survival_kept := false
var creative_entry := {}

func _back_to_survival() -> Array:
	var store: Dictionary = _store()
	var taken := []
	for area in ["bar", "grid"]:
		var before: Array = creative_entry.get(area, [])
		for index in range(store[area].size()):
			var value: Dictionary = store[area][index]
			if value.is_empty():
				continue
			if index < before.size() and str(before[index]) == str(value):
				continue
			taken.append(real_stack(value))
	_stores[CREATIVE] = _empty_store()
	set_mode(SURVIVAL)
	survival_kept = false
	creative_entry = {}
	var left := []
	for value in taken:
		if wear_bag(value) >= 0:
			continue
		var added := add(value)
		if added < count(value):
			left.append([value, added])
	changed.emit()
	return left

# Sacs à montrer sur le personnage : ceux qu'on porte (0.0.9.13, #345 : en Créatif aussi) ; un monde enregistré avant
# en Créatif après un passage de la Survie : ceux de la Survie.
func shown_bag(which: int) -> Dictionary:
	if mode == SURVIVAL or not bag(which).is_empty() or not survival_kept:
		return bag(which)
	var bags: Array = _stores[SURVIVAL].get("sacs", [{}, {}])
	return bags[which] if which < bags.size() else {}

# Ce que contient un sac montré (cases de la Survie).
func shown_bag_contents(which: int) -> Array:
	if shown_bag(which).is_empty():
		return []
	var store: Dictionary = _stores[SURVIVAL] if mode == CREATIVE and bag(which).is_empty() else _store()
	var places: Array = bag_places(which)
	if which == 1 and bool(store.get("sac2_barre", false)):
		places = POCKETS.map(func(index): return ["bar", index])
	return places.map(func(place: Array) -> Dictionary: return store[place[0]][place[1]])

# Nombre montré dans une case : celui de la pile ; illimité (Créatif) : 99, un outil 1.
static func shown_count(value: Dictionary) -> int:
	if value.is_empty():
		return 0
	if unlimited(value):
		return 1 if one_at_a_time(value.get("objet", "")) else CREATIVE_STACK
	return count(value)

static func stack_weight(value: Dictionary) -> float:
	if unlimited(value):
		return 0.0
	if value.has("pile"):
		var total := 0.0
		for instance: Dictionary in value.pile:
			total += instance_weight(value.objet, instance)
		return total
	return unit_weight(value) * count(value)

# 0.0.7.19 : volume (litres) d'un objet ou d'une poignée : poignée 0,25 L ; bois : sa longueur (1 L par mètre : une bûche
# se tient dans les bras, c'est son poids qui la limite) ; fruit : sa boule ; caillou, éclat : son poids / 2,6 kg par L.
static func instance_volume(id: String, instance: Dictionary) -> float:
	var spec: Dictionary = ITEMS.get(id, {})
	if spec.has("matiere"):
		return HANDFUL_VOLUME
	if spec.has("outil"):
		return 0.0
	match spec.get("forme", ""):
		"bois":
			# 0.0.8.83 : une arme se tient d'une main (un épieu de 1,6 m : 0,8 L ; il se porte comme un bâton plus court).
			if is_weapon(id):
				return float(instance.get("longueur", 1.0)) * WOOD_LITERS_PER_METER * 0.5
			return float(instance.get("longueur", 1.0)) * WOOD_LITERS_PER_METER
		# 0.0.8.4 (demande de l'utilisateur) : une fibre, légère mais encombrante : 10 ml.
		# 0.0.8.6 : une liane enroulée (environ 3 m) : 0,4 L.
		"liane":
			return LIANE_VOLUME
		# 0.0.9.10 (#329) : la pelote et son bâton de 60 cm (comme un bâton fin).
		"pelote":
			return PELOTE_VOLUME
		"balle":
			return BALLE_VOLUME
		"fibre":
			return FIBER_VOLUME
		# 0.0.8.23 : une feuille (un tas de 20 : 0,5 L).
		"feuilles":
			return LEAF_VOLUME
		"fruit":
			# 0.0.8.3 (demande de l'utilisateur) : une noisette compte comme une vraie (2 cm, environ 4 ml), quelle que soit sa
			# taille dessinée dans l'arbre (plus grosse pour qu'on la voie) : 15 tiennent en poche.
			if id == "noisette":
				return HAZELNUT_VOLUME
			if id == "noisette_decortiquee":
				return HAZELNUT_VOLUME * 0.5
			var diameter: float = float(instance.get("diametre", APPLE_SIZES[1]))
			return 4.0 / 3.0 * PI * pow(diameter * 0.5, 3.0) * 1000.0
		"caillou", "eclat":
			return instance_weight(id, instance) / 2600.0
	return instance_weight(id, instance) / 1000.0

static func stack_volume(value: Dictionary) -> float:
	if unlimited(value) or value.is_empty():
		return 0.0
	if value.has("pile"):
		var total := 0.0
		for instance: Dictionary in value.pile:
			total += instance_volume(value.objet, instance)
		return total
	return instance_volume(value.objet, value) * count(value)

# Combien au plus dans une main (petits objets qui tomberaient) ; 0 : pas de limite.
static func hand_count(id: String) -> int:
	if HAND_COUNTS.has(id):
		return HAND_COUNTS[id]
	return HAND_COUNTS.get(ITEMS.get(id, {}).get("forme", ""), 0)

# Une main ne suffit pas : trop lourd, trop encombrant ou trop nombreux pour une main.
static func needs_both_hands(value: Dictionary) -> bool:
	if value.is_empty() or unlimited(value):
		return false
	var limit := hand_count(value.objet)
	# 0.0.8.3 : objet compté : son nombre seulement (pas ses litres).
	if limit > 0:
		return stack_weight(value) > TWO_HANDS + 0.001 or count(value) > limit
	return stack_weight(value) > TWO_HANDS + 0.001 or stack_volume(value) > HAND_VOLUME + 0.0001

# 0.0.8.3 : nombre au plus pour les deux mains ensemble (défaut : deux fois celui d'une main) ; 0 : pas de limite.
static func both_hands_count(id: String) -> int:
	return int(BOTH_HANDS_COUNTS.get(id, hand_count(id) * 2))

# 0.0.8.3 : nombre au plus dans une poche ; 0 : pas de limite (poids et volume seulement).
static func pocket_count(id: String) -> int:
	return int(POCKET_COUNTS.get(id, 0))

# 0.0.8.3 : message du refus « nombre » : par main, à deux mains, et par poche s'il y a une limite.
static func count_rule(value: Dictionary) -> String:
	var id: String = value.get("objet", "")
	var text := "%d %s au plus dans une main, %d à deux mains" % [hand_count(id), plural_name(value), both_hands_count(id)]
	if pocket_count(id) > 0:
		text += ", %d par poche" % pocket_count(id)
	return text + "."

# Nom au pluriel, en minuscules (« noisettes », « cailloux », « éclats de silex »).
static func plural_name(value: Dictionary) -> String:
	var name := item_name(value).to_lower()
	var words := name.split(" ")
	var first: String = words[0]
	if first.ends_with("au") or first.ends_with("ou") and first in ["caillou", "bijou", "genou"]:
		first += "x"
	elif not first.ends_with("s") and not first.ends_with("x"):
		first += "s"
	words[0] = first
	return " ".join(words)

static func format_volume(liters: float) -> String:
	return (("%.2f" if liters < 0.995 else "%.1f") % maxf(liters, 0.0)).replace(".", ",") + " L"

# Même type d'objet : il s'empile dans la même case (0.0.7.5 : même de tailles différentes, chacun gardé à part).
# Illimités : seulement s'ils ont le même modèle.
static func same_kind(a: Dictionary, b: Dictionary) -> bool:
	if a.is_empty() or b.is_empty() or a.get("objet") != b.get("objet") or unlimited(a) != unlimited(b):
		return false
	if unlimited(a):
		return traits(a) == traits(b)
	# 0.0.9.13 (#338, #344, demandes de l'utilisateur) : sacs, outils, armes, torches, feu de camp… neufs s'empilent ;
	# dès qu'un a servi (barre d'usure, sac usé ou plein, feu ou torche allumé ou éteint), il prend sa propre case.
	if one_at_a_time(str(a.get("objet", ""))):
		return units(a).all(is_fresh) and units(b).all(is_fresh)
	return true

# 0.0.9.13 (#338) : un objet pris un par un encore neuf (jamais servi).
static func is_fresh(unit: Dictionary) -> bool:
	for field in ["usure", "solidite", "sac_id", "servi", "coups"]:
		if unit.has(field):
			return false
	return int(unit.get("allume", 0)) == 0

# 0.0.9.13 (#344) : feu de camp ou torche qui a brûlé, puis s'est éteint.
static func spent_fire(value: Dictionary) -> bool:
	var unit: Dictionary = value.pile[-1] if value.has("pile") and value.pile is Array and not value.pile.is_empty() else value
	return value.get("objet", "") in ["feu_camp", "torche", "torche_forte"] and int(unit.get("servi", 0)) == 1 and int(unit.get("allume", 0)) == 0

func _weight_of(indexes: Array, except: int) -> float:
	var total := 0.0
	for index in indexes:
		if index != except:
			total += stack_weight(item("bar", index))
	return total

func pockets_weight(except: int = -1) -> float:
	var total := 0.0
	for place in pocket_places():
		if place[1] != except:
			total += stack_weight(_store()[place[0]][place[1]])
	return total

func hands_weight(except: int = -1) -> float:
	return _weight_of(HANDS, except)

func _volume_of(indexes: Array, except: int) -> float:
	var total := 0.0
	for index in indexes:
		if index != except:
			total += stack_volume(item("bar", index))
	return total

func hands_volume(except: int = -1) -> float:
	return _volume_of(HANDS, except)

func pockets_volume(except: int = -1) -> float:
	var total := 0.0
	for place in pocket_places():
		if place[1] != except:
			total += stack_volume(_store()[place[0]][place[1]])
	return total

# 0.0.7.19 : pourquoi le dernier objet n'a pas tenu (fit_count) : "lourd", "encombrant" ou "nombre".
var last_refusal := ""

# Une case de main peut-elle tenir ce poids, ce volume et ce nombre (l'autre main étant ce qu'elle est) ?
func _hand_holds(index: int, id: String, weight: float, volume: float, amount: int) -> String:
	var other: int = HANDS[1] if index == HANDS[0] else HANDS[0]
	var other_value := item("bar", other)
	var limit := hand_count(id)
	if not other_value.is_empty():
		if needs_both_hands(other_value):
			return "lourd"
		# Une seule main libre.
		if weight > TWO_HANDS + 0.001:
			return "lourd"
		# 0.0.8.3 : objet compté : son nombre dans cette main, et le total des deux mains (pas ses litres).
		if limit > 0:
			var same := count(other_value) if other_value.get("objet", "") == id else 0
			if amount > limit or amount + same > both_hands_count(id):
				return "nombre"
			return ""
		if volume > HAND_VOLUME + 0.0001:
			return "encombrant"
		return ""
	# Les deux mains libres : une main, ou les deux pour un seul objet (ou une seule pile).
	# 0.0.9.58 : un sac en filet plein (5 kg) se prend à deux mains : son propre poids (72 g et plus) ne compte pas.
	if weight > HANDS_LIMIT + (BAG_TARE if id == BAG_ID else 0.0) + 0.001:
		return "lourd"
	if limit > 0:
		return "nombre" if amount > both_hands_count(id) else ""
	# 0.0.9.58 : un sac plein se porte par sa bretelle : ses litres ne comptent pas (il en porte 10).
	if volume > HANDS_VOLUME + 0.0001 and id != BAG_ID:
		return "encombrant"
	return ""

# 0.0.9.58 : les deux mains sont prises, et un de ces objets tiendrait dans l'une d'elles, vide.
func _fits_free_hand(value: Dictionary) -> bool:
	if mode != SURVIVAL or HANDS.any(func(index): return item("bar", index).is_empty()):
		return false
	var first: Dictionary = value.pile[-1] if value.has("pile") and not value.pile.is_empty() else value
	return instance_weight(value.objet, first) <= TWO_HANDS and instance_volume(value.objet, first) <= HAND_VOLUME

# Poids encore permis pour une case entière (Survie) : ce que laissent les autres cases du même groupe ;
# sans limite en Créatif.
func room(area: String, index: int) -> float:
	if mode == CREATIVE:
		return INF
	if area == "sol":
		return bag_capacity(ground_bag) - _ground_load(index)
	if area == "bar" and index in HANDS:
		return maxf(HANDS_LIMIT - hands_weight(index), 0.0)
	if is_pocket(area, index):
		return POCKETS_LIMIT - pockets_weight(index)
	var which := bag_of(area, index)
	if which >= 0:
		return bag_limit(which) - bag_weight(which, index)
	return 0.0

# Sépare les « amount » premiers objets d'une pile (ou poignées) du reste : [début, reste].
static func _split(value: Dictionary, amount: int) -> Array:
	var first := value.duplicate(true)
	var rest := value.duplicate(true)
	if value.has("pile"):
		first.pile = value.pile.slice(0, amount)
		rest.pile = value.pile.slice(amount)
	else:
		first.nombre = amount
		rest.nombre = count(value) - amount
	return [first if count(first) > 0 else {}, rest if count(rest) > 0 else {}]

# 0.0.7.8 : porté à deux mains (une main au-delà de TWO_HANDS) ; vitesse de marche selon le poids dans les mains.
# 0.0.8.57 : 6 % plus lent par kg (CARRY_SLOW_PER_KG ; avant : rien jusqu'à 4 kg, puis jusqu'à 0,6 à 8 kg).
func two_handed() -> int:
	if mode != SURVIVAL:
		return -1
	for index in HANDS:
		if needs_both_hands(item("bar", index)):
			return index
	return -1

func carry_factor() -> float:
	if mode != SURVIVAL:
		return 1.0
	return 1.0 - CARRY_SLOW_PER_KG * clampf(hands_weight(), 0.0, HANDS_LIMIT) / 1000.0

# 0.0.8.57 : règles des mains plus strictes (2,5 kg par case, 5 kg à deux) : dans une partie d'avant, ce qui ne tient
# plus dans les mains en sort (rangé de nouveau case après case, autant que les règles le permettent). Rend ce qui reste
# (piles à poser au sol).
func hands_overflow() -> Array:
	if mode != SURVIVAL:
		return []
	var values := []
	for index in HANDS:
		values.append(item("bar", index))
		_store().bar[index] = {}
	var left := []
	for at in range(HANDS.size()):
		if values[at].is_empty():
			continue
		var rest := _merge_into("bar", HANDS[at], values[at])
		if not rest.is_empty():
			left.append(rest)
	changed.emit()
	return left

# 0.0.7.19 : remplissage (0 à 1) des mains et des poches : poids et volume (barres de l'inventaire et du jeu).
func fill(group: String) -> Dictionary:
	if group in ["sac", "sac2"]:
		var which := 0 if group == "sac" else 1
		return {"poids": bag_weight(which) / maxf(bag_limit(which), 1.0), "volume": bag_volume(which) / BAG_VOLUME}
	if group == "mains":
		return {"poids": hands_weight() / HANDS_LIMIT, "volume": hands_volume() / HANDS_VOLUME}
	return {"poids": pockets_weight() / POCKETS_LIMIT, "volume": pockets_volume() / POCKETS_VOLUME}

# --- 0.0.8.21 (#207, demandes de l'utilisateur) : sacs en filet ---
# Deux places : le premier sac (ses cases : BAG, dans la barre), le deuxième (zone « sac », dans l'inventaire). Un sac
# s'enlève seulement vide. Il ne garde pas ce qui passe entre les mailles : poignées de terre, sable… et fibres.
func bag(which: int) -> Dictionary:
	var bags: Array = _store().get("sacs", [{}, {}])
	return bags[which] if which >= 0 and which < bags.size() else {}

func bag_worn(which: int) -> bool:
	return not bag(which).is_empty()

static func is_bag(value: Dictionary) -> bool:
	return value.get("objet", "") == BAG_ID

# Cases d'un sac : [zone, numéro].
static func bag_places(which: int) -> Array:
	if which == 0:
		return BAG.map(func(index): return ["bar", index])
	return range(BAG_SLOTS).map(func(index): return ["sac", index])

# --- 0.0.8.64 (demande de l'utilisateur) : S + H dans l'inventaire : le 2e sac dans la barre du bas, à la place des
# poches (ses objets passent dans les cases 3 à 6, ceux des poches dans la ligne du 2e sac) ; S + H de nouveau : les
# poches reviennent. « sac2_barre » (enregistré) ; le 2e sac enlevé ou cassé : les poches reviennent d'abord.
func bag2_in_bar() -> bool:
	return bool(_store().get("sac2_barre", false))

func swap_bag2_bar() -> bool:
	if mode != SURVIVAL or (not bag2_in_bar() and not bag_worn(1)):
		return false
	var store := _store()
	for at in range(POCKETS.size()):
		var kept: Dictionary = store.bar[POCKETS[at]]
		store.bar[POCKETS[at]] = store.sac[at]
		store.sac[at] = kept
	store["sac2_barre"] = not bag2_in_bar()
	if selected() in POCKETS and item("bar", selected()).is_empty():
		store.selected = HANDS[0]
	changed.emit()
	return true

# Cases d'un sac porté, selon la barre (2e sac à la place des poches : cases 3 à 6).
func places_of_bag(which: int) -> Array:
	if which == 1 and bag2_in_bar():
		return POCKETS.map(func(index): return ["bar", index])
	return bag_places(which)

func pocket_places() -> Array:
	if bag2_in_bar():
		return range(BAG_SLOTS).map(func(index): return ["sac", index])
	return POCKETS.map(func(index): return ["bar", index])

func is_pocket(area: String, index: int) -> bool:
	return [area, index] in pocket_places()

# Le sac (0 ou 1) d'une case, -1 : ce n'est pas une case de sac.
func bag_of(area: String, index: int) -> int:
	for which in range(2):
		if [area, index] in places_of_bag(which):
			return which
	return -1

# Ce qu'est une case de la barre (Survie) : « main », « poche » ou « sac ».
func bar_kind(index: int) -> String:
	if index in HANDS:
		return "main"
	return "poche" if is_pocket("bar", index) else "sac"

func bag_weight(which: int, except: int = -1) -> float:
	var total := 0.0
	for place in places_of_bag(which):
		if place[1] != except:
			total += stack_weight(_store()[place[0]][place[1]])
	return total

func bag_volume(which: int, except: int = -1) -> float:
	var total := 0.0
	for place in places_of_bag(which):
		if place[1] != except:
			total += stack_volume(_store()[place[0]][place[1]])
	return total

func bag_empty(which: int) -> bool:
	return places_of_bag(which).all(func(place): return _store()[place[0]][place[1]].is_empty())

func bag_limit(which: int) -> float:
	return bag_capacity(bag(which)) if bag_worn(which) else 0.0

# Charge d'un sac selon sa fabrication : lin plus solide, mailles serrées (plus de rangées), bretelle en liane un peu
# moins bonne ; de 3,45 à 5 kg (0.0.8.24 ; avant 2,5 à 3,5 kg).
static func bag_capacity(value: Dictionary) -> float:
	var cord: float = BAG_CORD_FACTORS[clampi(int(value.get("lien", 0)), 0, BAG_CORD_FACTORS.size() - 1)]
	var rows := 0.92 + 0.035 * (clampi(int(value.get("rangees", 8)), BAG_ROWS.x, BAG_ROWS.y) - BAG_ROWS.x)
	var strap := 0.97 if int(value.get("bretelle", 0)) == 1 else 1.0
	return clampf(snappedf(BAG_LOAD * cord * rows * strap, 10.0), 3450.0, 5000.0)

# Ce qui passe entre les mailles : une poignée de matière (terre, sable…), une fibre ; un sac dans un sac : non plus.
# 0.0.8.108 (signalé par l'utilisateur) : la pierre (pierre, pierre sombre, calcaire, silex) reste dans le sac, et les
# cailloux à partir de la taille 4 ; les cailloux de taille 1 à 3 et les éclats passent entre les mailles.
const BAG_MATTERS := ["pierre", "pierre_sombre", "calcaire", "silex"]
const BAG_PEBBLE_SIZE := 4
static func bag_accepts(id: String, instance: Dictionary = {}) -> bool:
	var spec: Dictionary = ITEMS.get(id, {})
	var form: String = spec.get("forme", "")
	if form == "caillou":
		return int(instance.get("taille", BAG_PEBBLE_SIZE)) >= BAG_PEBBLE_SIZE
	if spec.has("matiere"):
		return id in BAG_MATTERS
	return not spec.has("outil") and not form in ["fibre", "sac", "eclat"]

func _bag_holds(which: int, index: int, id: String, weight: float, volume: float, instance: Dictionary = {}) -> String:
	if not bag_worn(which):
		return "lourd"
	if not bag_accepts(id, instance):
		return "mailles"
	if bag_weight(which, index) + weight > bag_limit(which) + 0.001:
		return "lourd"
	if bag_volume(which, index) + volume > BAG_VOLUME + 0.0001:
		return "encombrant"
	return ""

# Met un sac sur l'épaule (Survie) : la première place libre (ou seulement « place ») ; rend la place (0, 1) ou -1.
# value : une case (un seul sac) ou à plat.
func wear_bag(value: Dictionary, place: int = -1) -> int:
	# 0.0.9.13 (#345, demande de l'utilisateur) : aussi en Créatif, pour retrouver ses sacs en passant en Survie.
	if not is_bag(value) or (value.has("pile") and value.pile.size() != 1) or value.has("nombre"):
		return -1
	var flat_value: Dictionary = flat(value.objet, value.pile[0]) if value.has("pile") else value.duplicate(true)
	for which in ([place] if place in [0, 1] else [0, 1]):
		if not bag_worn(which):
			# 0.0.8.41 : un sac posé plein retrouve ses objets.
			var kept: Array = stored_bags.get(int(flat_value.get("sac_id", -1)), [])
			stored_bags.erase(int(flat_value.get("sac_id", -1)))
			flat_value.erase("sac_id")
			_store().sacs[which] = flat_value
			var places := places_of_bag(which)
			for index in range(mini(kept.size(), places.size())):
				_store()[places[index][0]][places[index][1]] = kept[index]
			changed.emit()
			return which
	return -1

# Enlève un sac ; 0.0.8.41 : avec ses objets (rangés à part, son « sac_id »). Rend le sac (à plat) ou {} s'il n'y en a pas.
func take_off_bag(which: int) -> Dictionary:
	if not bag_worn(which):
		return {}
	# 0.0.8.64 : le 2e sac était dans la barre (S + H) : les poches y reviennent d'abord.
	if which == 1 and bag2_in_bar():
		swap_bag2_bar()
	var taken := bag(which).duplicate(true)
	if not bag_empty(which):
		var slots := []
		for place in places_of_bag(which):
			slots.append(_store()[place[0]][place[1]].duplicate(true))
			_store()[place[0]][place[1]] = {}
		taken.sac_id = new_bag_id()
		stored_bags[int(taken.sac_id)] = slots
	_store().sacs[which] = {}
	if which == 0 and selected() in BAG:
		_store().selected = HANDS[0]
	changed.emit()
	return taken

# Lignes des détails d'un sac : mailles, bretelle, charge.
static func bag_lines(value: Dictionary) -> Array:
	var cord: String = ["d'ortie", "de lin", "d'herbe"][clampi(int(value.get("lien", 0)), 0, 2)]
	var lines := ["Mailles : cordelettes %s, %d rangées" % [cord, clampi(int(value.get("rangees", 8)), BAG_ROWS.x, BAG_ROWS.y)],
		"Bretelle : %s" % ("liane" if int(value.get("bretelle", 0)) == 1 else "cordelette"),
		"Porte : %s et %s" % [format_weight(bag_capacity(value)), format_volume(BAG_VOLUME)]]
	if wear_factor(BAG_ID) > 0.0:
		lines.append("Solidité : %d %%" % ceili(bag_solidity(value)))
	return lines

# --- 0.0.8.48 (#262, demande de l'utilisateur) : usure des sacs selon leur remplissage, en minutes réelles (Survie) ---
# Remplissage (le plus haut du poids et du volume) : moins de 5 % : aucune usure ; 5 à 55 % : 1 % de sa solidité par
# minute (environ 100 min) ; plus de 55 % : 2 % par minute (environ 50 min). À 0 : « Sac cassé », son contenu au sol.
const BAG_WEAR_STEPS := [[0.05, 0.0], [0.55, 1.0], [INF, 2.0]]

static func bag_solidity(value: Dictionary) -> float:
	return float(value.get("solidite", 100.0))

func bag_fill(which: int) -> float:
	var share := fill("sac" if which == 0 else "sac2")
	return maxf(float(share.poids), float(share.volume))

static func bag_wear_per_minute(share: float) -> float:
	for step in BAG_WEAR_STEPS:
		if share < float(step[0]):
			return float(step[1])
	return 0.0

# Use les sacs portés de « minutes » minutes réelles ; rend les places (0, 1) des sacs arrivés à 0 (à casser).
func wear_bags(minutes: float) -> Array:
	var broken := []
	if mode != SURVIVAL:
		return broken
	for which in range(2):
		if not bag_worn(which):
			continue
		var rate := bag_wear_per_minute(bag_fill(which)) * wear_factor(BAG_ID)
		if rate <= 0.0:
			continue
		var before := bag_solidity(bag(which))
		var left := before - rate * minutes
		_store().sacs[which].solidite = maxf(left, 0.0)
		# La barre d'usure redessinée à chaque pour cent perdu (pas à chaque fois : léger).
		if ceili(left) != ceili(before) and left > 0.0:
			changed.emit()
		if left <= 0.0:
			broken.append(which)
	return broken

# Casse un sac porté : rend son contenu (liste de cases) ; le sac devient un « Sac cassé » (rendu à plat, à ranger).
func break_bag(which: int) -> Dictionary:
	if which == 1 and bag2_in_bar():
		swap_bag2_bar()
	var contents := []
	for place in places_of_bag(which):
		var there: Dictionary = _store()[place[0]][place[1]]
		if not there.is_empty():
			contents.append(there.duplicate(true))
		_store()[place[0]][place[1]] = {}
	var broken := bag(which).duplicate(true)
	broken.objet = "sac_casse"
	broken.erase("solidite")
	_store().sacs[which] = {}
	if which == 0 and selected() in BAG:
		_store().selected = HANDS[0]
	changed.emit()
	return {"sac": broken, "contenu": contents}

# 0.0.7.8 : un tronc ou une branche (#212), à plat {"objet": …, caractéristiques} : épaisseur (cm), longueur (m),
# essence, âge (1 très jeune à 5 vieux, un peu pourri) et souplesse (1 cassant à 5 très souple : surtout le bois jeune ;
# noisetier plus souple, pin plus raide) ; taille 1 à 7 selon l'épaisseur ; poids : bois frais d'environ 0,75 kg/L.
const WOOD_SIZES := [2.0, 3.0, 4.0, 6.0, 8.0, 11.0, 15.0]

# 0.0.8.4 (#228, demande de l'utilisateur) : âge (1 très jeune à 5 vieux) et souplesse (1 cassant à 5 très souple) propres
# à chaque arbre (même graine : mêmes valeurs), gardés par tous ses bâtons et troncs. Comme dans la nature : bois jeune
# souple, vieux bois cassant ; le noisetier plus souple, le pin plus raide.
static func tree_wood(tree_id: String, essence: int) -> Vector2i:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(tree_id + "/bois")
	var age := clampi(int(round(rng.randfn(2.6, 1.0))), 1, 5)
	var supple := clampi(6 - age + (1 if essence == 1 else 0) - (1 if essence == 2 else 0) + rng.randi_range(-1, 1), 1, 5)
	return Vector2i(age, supple)

static func wood_piece(id: String, essence: int, thickness: float, length: float, rng: RandomNumberGenerator, traits := Vector2i(-1, -1)) -> Dictionary:
	var age := clampi(int(round(rng.randfn(2.6, 1.0))), 1, 5)
	var supple := clampi(6 - age + (1 if essence == 1 else 0) - (1 if essence == 2 else 0) + rng.randi_range(-1, 1), 1, 5)
	# 0.0.8.4 : bois d'un arbre : son âge et sa souplesse (tree_wood) ; les tirages restent faits pour garder la suite du hasard.
	if traits.x > 0:
		age = traits.x
		supple = traits.y
	var size := WOOD_SIZES.size()
	for index in range(WOOD_SIZES.size()):
		if thickness <= WOOD_SIZES[index]:
			size = index + 1
			break
	var radius := thickness / 200.0
	var weight := PI * radius * radius * length * 750000.0 * (0.7 if age == 5 else 1.0)
	return {"objet": id, "taille": size, "epaisseur": snappedf(thickness, 0.1), "longueur": snappedf(length, 0.01), "essence": essence, "age": age, "souplesse": supple, "poids": snappedf(weight, 1.0), "forme": rng.randi_range(1, 7)}

# Combien des premiers objets de « value » tiennent encore dans la case (en plus de ce qui y est, s'il est du même type).
func fit_count(area: String, index: int, value: Dictionary) -> int:
	if not usable(area, index) or value.is_empty() or (mode == SURVIVAL and unlimited(value)):
		return 0
	var there := item(area, index)
	if not there.is_empty() and not same_kind(there, value):
		return 0
	if hands_only(str(value.get("objet", ""))) and not hand_place(area, index):
		last_refusal = "mains"
		heavy_at = []
		return 0
	if unlimited(value):
		return 1 if there.is_empty() else 0
	if mode == CREATIVE:
		return count(value)
	# 0.0.7.19 : objet après objet : poids, volume et nombre (mains), poids et volume (poches).
	last_refusal = ""
	heavy_at = []
	var weight := stack_weight(there)
	var volume := stack_volume(there)
	var amount := count(there)
	var fits := 0
	for unit in range(count(value)):
		var instance: Dictionary = value.pile[unit] if value.has("pile") else value
		weight += instance_weight(value.objet, instance)
		volume += instance_volume(value.objet, instance)
		amount += 1
		var why := ""
		if area == "bar" and index in HANDS:
			why = _hand_holds(index, value.objet, weight, volume, amount)
		elif is_pocket(area, index):
			if pockets_weight(index) + weight > POCKETS_LIMIT + 0.001:
				why = "lourd"
			elif pockets_volume(index) + volume > POCKETS_VOLUME + 0.0001:
				why = "encombrant"
			elif pocket_count(value.objet) > 0 and amount > pocket_count(value.objet):
				why = "nombre"
		elif area == "sol":
			why = _ground_holds(index, value.objet, weight, volume, instance)
		elif bag_of(area, index) >= 0:
			why = _bag_holds(bag_of(area, index), index, value.objet, weight, volume, instance)
		else:
			why = "lourd"
		if not why.is_empty():
			last_refusal = why
			heavy_at = [area, index, false] if why == "lourd" else []
			break
		fits += 1
	return fits

# --- 0.0.8.78 (demande de l'utilisateur) : trop lourd : dire de combien, et ce que porte l'endroit ---
# heavy_at : la case du dernier refus pour le poids [zone, case, échange] ; heavy_text le dit : poids de l'objet, ce qui
# est de trop, ce que porte l'endroit (mains, une main, poches, ce sac) et ce qu'il porte déjà.
var heavy_at: Array = []

func heavy_text(value: Dictionary) -> String:
	if heavy_at.is_empty() or value.is_empty():
		return ""
	var area: String = heavy_at[0]
	var index: int = heavy_at[1]
	var already := 0.0 if bool(heavy_at[2]) else stack_weight(item(area, index))
	var limit := 0.0
	var rule := ""
	if area == "bar" and index in HANDS:
		var other := item("bar", HANDS[1] if index == HANDS[0] else HANDS[0])
		if other.is_empty():
			limit = HANDS_LIMIT
			rule = "Les mains portent %s au plus à deux (plus lourd : à couper)"
		elif needs_both_hands(other):
			return "Trop lourd : l'autre main porte déjà %s, qui prend les deux mains." % item_name(other).to_lower()
		else:
			limit = TWO_HANDS
			rule = "Une main porte %s au plus (l'autre main est prise)"
	elif is_pocket(area, index):
		limit = POCKETS_LIMIT
		already += pockets_weight(index)
		rule = "Les poches portent %s au plus"
	elif bag_of(area, index) >= 0 and bag_worn(bag_of(area, index)):
		limit = bag_limit(bag_of(area, index))
		already += bag_weight(bag_of(area, index), index)
		rule = "Ce sac porte %s au plus"
	else:
		return ""
	return weight_text(value, already, limit, rule)

# « Trop lourd (bûche, 10,00 kg) : 5,000 kg de trop. Ce sac porte 5,000 kg au plus (déjà 1,200 kg). »
static func weight_text(value: Dictionary, already: float, limit: float, rule: String) -> String:
	var weight := stack_weight(value)
	var over := maxf(weight + already - limit, 0.0)
	var what := "%d %s" % [count(value), plural_name(value)] if count(value) > 1 else item_name(value).to_lower()
	var text := "Trop lourd (%s, %s) : %s de trop. " % [what, format_weight(weight), format_weight(over)]
	text += rule % format_weight(limit)
	if already > 0.5:
		text += " (déjà %s)" % format_weight(already)
	return text + "."

# Ajoute ce qui tient de « value » dans la case (vide, ou du même type) ; rend ce qui reste.
func _merge_into(area: String, index: int, value: Dictionary) -> Dictionary:
	var moved := fit_count(area, index, value)
	if moved <= 0:
		return value
	var parts := _split(value, moved) if not unlimited(value) else [value, {}]
	var there := item(area, index)
	if there.is_empty():
		_store()[area][index] = parts[0].duplicate(true)
	else:
		var merged := there.duplicate(true)
		if merged.has("pile"):
			merged.pile.append_array(parts[0].pile.duplicate(true))
		else:
			merged.nombre = count(merged) + count(parts[0])
		_store()[area][index] = merged
	changed.emit()
	return parts[1]

# Met un objet (une pile) dans une case : s'il est du même type, s'empile autant que le poids le permet ; sinon échange,
# si l'objet tient dans la case. Rend ce qui reste à tenir (l'objet de la case, le reste de la pile, ou {}).
func put(area: String, index: int, value: Dictionary) -> Dictionary:
	if not usable(area, index):
		return value
	var there := item(area, index)
	if value.is_empty():
		_store()[area][index] = {}
		changed.emit()
		return there
	if not valid_item(value) or (mode == SURVIVAL and unlimited(value)):
		return value
	if there.is_empty() or (same_kind(there, value) and not unlimited(value)):
		return _merge_into(area, index, value)
	# Échange : l'objet doit tenir seul dans la case.
	if hands_only(str(value.get("objet", ""))) and not hand_place(area, index):
		last_refusal = "mains"
		return value
	if mode == SURVIVAL and stack_weight(value) > room(area, index) + 0.001:
		last_refusal = "lourd"
		heavy_at = [area, index, true]
		return value
	_store()[area][index] = value.duplicate(true)
	changed.emit()
	return there

# 0.0.8.37 (demande de l'utilisateur) : clic droit sur une case, la main vide : on prend la moitié de la pile (la plus
# grosse moitié : 91 → 46 pris, 45 restent) ; un seul objet : on le prend. Créatif et Survie.
func take_half(area: String, index: int) -> Dictionary:
	if not usable(area, index):
		return {}
	var there := item(area, index)
	if there.is_empty() or unlimited(there) or count(there) <= 1:
		return take(area, index)
	var total := count(there)
	var parts := _split(there, total / 2)
	_store()[area][index] = parts[0]
	changed.emit()
	return parts[1]

# 0.0.8.37 (demande de l'utilisateur) : double clic sur une case : les objets pareils des autres cases (celles qu'on
# porte en Survie ; barre et grille en Créatif) viennent dans celle-ci, jusqu'à GATHER_MAX (et ce que la case tient en
# Survie). Rend combien sont venus.
const GATHER_MAX := 99

func gather(area: String, index: int) -> int:
	var there := item(area, index)
	if not usable(area, index) or there.is_empty() or unlimited(there) or one_at_a_time(there.get("objet", "")):
		return 0
	var moved := 0
	for place: Array in _places():
		if place[0] == area and place[1] == index:
			continue
		var other := item(place[0], place[1])
		if other.is_empty() or unlimited(other) or not same_kind(other, item(area, index)):
			continue
		var room_left := GATHER_MAX - count(item(area, index))
		if room_left <= 0:
			break
		var parts: Array = _split(other, mini(room_left, count(other)))
		var rest: Dictionary = _merge_into(area, index, parts[0])
		var came := count(parts[0]) - (count(rest) if not rest.is_empty() else 0)
		if came <= 0:
			continue
		moved += came
		var left: Dictionary = _split(other, came)[1]
		_store()[place[0]][place[1]] = left if count(left) > 0 else {}
	if moved > 0:
		changed.emit()
	return moved

func take(area: String, index: int) -> Dictionary:
	return put(area, index, {}) if usable(area, index) else {}

# 0.0.7.30 (touche Jeter) : retire un seul objet d'une case (le dernier pris) ou tout le tas (all) ; un objet illimité
# (Créatif) vide la case. Rend ce qui est retiré, comme une case ({} si rien).
func remove(area: String, index: int, all: bool = false) -> Dictionary:
	if not usable(area, index):
		return {}
	var there := item(area, index)
	if there.is_empty():
		return {}
	if all or unlimited(there) or count(there) <= 1:
		_store()[area][index] = {}
		changed.emit()
		return there.duplicate(true)
	var parts := _split(there, count(there) - 1)
	_store()[area][index] = parts[0]
	changed.emit()
	return parts[1]

# Les objets d'une case, un par un, à plat (pour les poser au sol).
static func units(value: Dictionary) -> Array:
	if value.is_empty():
		return []
	if unlimited(value):
		return [value.duplicate(true)]
	if value.has("pile"):
		return value.pile.map(func(instance): return flat(value.objet, instance))
	var result := []
	for index in range(maxi(count(value), 1)):
		result.append({"objet": value.objet})
	return result

func _places() -> Array:
	if mode == SURVIVAL:
		return carried_places()
	# 0.0.9.14 (#356) : Créatif : comme la Survie (mains, poches, sacs portés), puis la grille.
	return carried_places() + range(GRID_SIZE).map(func(index): return ["grid", index])

# 0.0.8.21 : ce qu'on porte en Survie : mains, poches, puis les cases des sacs portés ([zone, numéro]).
func carried_places() -> Array:
	# 0.0.8.64 : selon la barre (S + H : le 2e sac à la place des poches) ; toujours mains, poches, puis sacs.
	var list: Array = HANDS.map(func(index): return ["bar", index]) + pocket_places()
	for which in range(2):
		if bag_worn(which):
			list.append_array(places_of_bag(which))
	return list

# Range des objets n'importe où (retour d'un objet tenu dans l'écran d'inventaire) : d'abord sur un même type, puis dans
# une case vide. Rend le nombre ajouté.
func add(value: Dictionary) -> int:
	if not valid_item(value) or unlimited(value):
		return 0
	var rest := value
	for pass_same in [true, false]:
		for place in _places():
			if rest.is_empty():
				break
			var there := item(place[0], place[1])
			if pass_same == there.is_empty():
				continue
			rest = _merge_into(place[0], place[1], rest)
	return count(value) - count(rest)

# 0.0.7.5 (demande de l'utilisateur) : ramasser ou récupérer va dans la case choisie de la barre ; si toute la barre est
# pleine, dans une case libre de l'inventaire. Rend {"added": nombre ajouté, "reason": "" | "occupee" | "lourd" | "plein"}.
func add_to_selected(value: Dictionary) -> Dictionary:
	if not valid_item(value) or unlimited(value):
		return {"added": 0, "reason": "plein"}
	# 0.0.8.21 (#207) : un sac en filet ramassé va sur l'épaule s'il reste une place.
	if mode == SURVIVAL and wear_bag(value) >= 0:
		return {"added": 1, "reason": ""}
	var rest := value
	# 0.0.8.82 (demande de l'utilisateur) : d'abord la case choisie dans la barre (molette) ; la case S + E seulement si
	# celle-ci ne le prend pas (pleine, autre chose, trop lourd) ; puis, automatiquement, n'importe quelle place libre.
	last_refusal = ""
	rest = _merge_into("bar", selected(), rest)
	# La raison dite si rien ne le prend : celle de la case en main (la plus parlante).
	var held_refusal := last_refusal
	if rest.is_empty():
		return {"added": count(value), "reason": ""}
	# 0.0.8.62 : la case choisie pour ce qu'on récupère (S + E) ; pleine ou trop lourde : ailleurs (destination_missed : le
	# jeu le dit).
	var target := destination()
	if not target.is_empty():
		var there_before := item(target[0], target[1])
		last_refusal = ""
		rest = _merge_into(target[0], target[1], rest)
		if rest.is_empty():
			return {"added": count(value), "reason": ""}
		destination_missed = true
		# 0.0.8.64 (signalé par l'utilisateur : fibres récoltées dans la main alors que la case du sac était choisie) : la
		# vraie raison, dite par le jeu (world.gd).
		destination_reason = last_refusal
		if destination_reason.is_empty():
			destination_reason = "occupee" if not there_before.is_empty() and not same_kind(there_before, value) else "plein"
		destination_item = value.duplicate(true)
	# 0.0.7.10 (Survie) : case choisie pleine : dans l'autre main libre (la droite d'abord), qu'on voit le tenir.
	if mode == SURVIVAL and not rest.is_empty():
		for index in [HANDS[1], HANDS[0]]:
			if not rest.is_empty() and index != selected() and index in bar_slots():
				rest = _merge_into("bar", index, rest)
	# 0.0.8.82 (demande de l'utilisateur) : automatique : ailleurs, n'importe où (sur un même objet, puis une case libre :
	# poches, sacs ; en Créatif la barre puis l'inventaire). Avant : refusé si la barre avait encore une case vide.
	for pass_same in [true, false]:
		for place in _places():
			if rest.is_empty():
				break
			var there := item(place[0], place[1])
			if pass_same == there.is_empty() or not usable(place[0], place[1]):
				continue
			rest = _merge_into(place[0], place[1], rest)
	var added := count(value) - count(rest)
	var reason := ""
	if added < count(value):
		var chosen := held()
		var other := not chosen.is_empty() and not same_kind(chosen, value)
		if mode == CREATIVE:
			reason = "plein"
		elif other:
			# Case en main prise par autre chose : la raison des autres places (trop lourd…), sinon tout est plein.
			reason = last_refusal if last_refusal in ["lourd", "encombrant", "nombre"] else "plein"
			# 0.0.9.58 : il tiendrait dans une main vide : c'est qu'elles sont prises (les poches, trop petites, n'y sont pour rien).
			if reason in ["encombrant", "lourd"] and _fits_free_hand(value):
				reason = "prises"
		else:
			reason = held_refusal if not held_refusal.is_empty() else (last_refusal if not last_refusal.is_empty() else "lourd")
	return {"added": added, "reason": reason}

# Retire des poignées de la case en main (poser une matière) ; illimité : rien ne change. Faux s'il n'y en a pas assez.
func use_held(amount: int = 1) -> bool:
	var there := held()
	if there.is_empty():
		return false
	# 0.0.8.26 : en Créatif, une pile ne diminue pas quand on s'en sert dans le monde (elle reste à 99).
	if unlimited(there) or mode == CREATIVE:
		return true
	if count(there) < amount:
		return false
	var parts := _split(there, count(there) - amount)
	_store().bar[held_index()] = parts[0]
	changed.emit()
	return true

# 0.1.3.11 (#504, demande de l'utilisateur) : « Matières différentes » du pinceau : les cases de la barre qui servent à poser, dans
# l'ordre : celle en main, celles à sa droite, puis la première et les suivantes, chacune une fois. Une case vide ou un objet est sauté.
func matter_slots() -> Array:
	var open := bar_slots()
	var at := maxi(open.find(held_index()), 0)
	return (open.slice(at) + open.slice(0, at)).filter(func(index: int) -> bool: return ITEMS.get(item("bar", index).get("objet", ""), {}).has("matiere"))

# Retire {case: poignées}. follow : la case en main épuisée, on tient la suivante : le prochain clic continue.
func use_slots(used: Dictionary, follow := false) -> void:
	if mode == CREATIVE or used.is_empty():
		return
	for index: int in used:
		var there := item("bar", index)
		_store().bar[index] = _split(there, maxi(count(there) - int(used[index]), 0))[0]
	if follow and held().is_empty():
		var next := matter_slots()
		if not next.is_empty():
			_store().selected = next[0]
	changed.emit()

# 0.0.8.21 (bug signalé par l'utilisateur : des troncs posés étaient dupliqués) : la case de l'objet en main. Un objet
# porté à deux mains est dans une seule des deux cases des mains ; la main choisie peut être l'autre (held() le
# trouve) : c'est de sa vraie case qu'il faut le retirer (avant : on écrivait dans la case choisie, il restait en double).
func held_index() -> int:
	var heavy := two_handed()
	return heavy if heavy >= 0 and selected() in HANDS else selected()

# 0.0.7.5 : prend en main un seul objet à reposer : le dernier pris (pile) ; illimité : une copie de son modèle.
# Rend l'objet à plat {"objet": id, …caractéristiques}, ou {}.
func pop_held() -> Dictionary:
	var there := held()
	if there.is_empty():
		return {}
	if unlimited(there):
		return there.duplicate(true)
	# 0.0.8.26 : en Créatif, la pile reste (un objet comme elle, posé ou jeté).
	if mode == CREATIVE:
		return flat(there.objet, there.pile[-1]) if there.has("pile") else {"objet": there.objet}
	if there.has("pile"):
		var kept := there.duplicate(true)
		var last: Dictionary = kept.pile.pop_back()
		_store().bar[held_index()] = kept if not kept.pile.is_empty() else {}
		changed.emit()
		return flat(there.objet, last)
	use_held(1)
	return {"objet": there.objet}


# 0.0.8.5 (#211) : prend un objet précis d'une case (le « unit »-ième de sa pile, ou une poignée) ; rend l'objet à plat,
# ou {} ; objet illimité (Créatif) : une copie, il reste.
func take_unit(area: String, index: int, unit: int = -1) -> Dictionary:
	var there := item(area, index)
	if there.is_empty():
		return {}
	if unlimited(there):
		return there.duplicate(true)
	if there.has("pile"):
		var kept := there.duplicate(true)
		var at := clampi(unit if unit >= 0 else kept.pile.size() - 1, 0, kept.pile.size() - 1)
		var instance: Dictionary = kept.pile[at]
		kept.pile.remove_at(at)
		_store()[area][index] = kept if not kept.pile.is_empty() else {}
		changed.emit()
		return flat(there.objet, instance)
	remove(area, index)
	return {"objet": there.objet}

# --- Objet en main ---

func selected() -> int:
	return _store().selected

func select(index: int) -> bool:
	if not usable("bar", index):
		return false
	# 0.0.7.10 : l'autre main tient aussi l'objet lourd : c'est la même case.
	var heavy := two_handed()
	if heavy >= 0 and index in HANDS:
		index = heavy
	_store().selected = index
	changed.emit()
	return true

# Molette : case suivante ou précédente de la barre, en boucle (en Survie : mains et poches).
func cycle(direction: int) -> void:
	var open := bar_slots()
	var at: int = maxi(open.find(selected()), 0)
	select(open[wrapi(at + direction, 0, open.size())])

func held() -> Dictionary:
	var heavy := two_handed()
	if heavy >= 0 and selected() in HANDS:
		return item("bar", heavy)
	return item("bar", selected())

# Valeur pour le monde : matière à poser, PICKAXE, ou -1 (main vide, caillou, éclat, fruit).
func held_kind() -> int:
	var id: String = held().get("objet", "")
	if not ITEMS.has(id):
		return -1
	return ITEMS[id].get("matiere", ITEMS[id].get("outil", -1))

# 0.0.7.26 (#212) : qualité d'un bâton comme manche d'outil. Bon manche : droit, sain, 40 à 70 cm, 2 à 4 cm d'épaisseur ;
# noisetier excellent (rejet : le meilleur), tilleul et pin moyens ; pourri : fragile. 0 mauvais, 1 moyen, 2 bon,
# 3 excellent (HANDLE_NAMES) ; -1 : pas un bâton.
const HANDLE_NAMES := ["mauvais", "moyen", "bon", "excellent"]

static func handle_quality(value: Dictionary) -> int:
	if not value.get("objet", "") in ["branche", "rameau"]:
		return -1
	if int(value.get("pourrie", 0)) == 1 or int(value.get("tordue", 0)) == 1:
		return 0
	var length := float(value.get("longueur", 0.0))
	var thickness := float(value.get("epaisseur", 0.0))
	if length < 0.4 or length > 0.7 or thickness < 2.0 or thickness > 4.0:
		return 0 if length < 0.25 or thickness < 1.2 or thickness > 6.0 else 1
	# 0.0.9.58 : bois mort : l'outil dure un quart de moins (tool_durability) : jamais mieux que moyen (avant : « excellent »).
	if int(value.get("morte", 0)) == 1:
		return 1
	var essence := int(value.get("essence", 0))
	if int(value.get("rejet", 0)) == 1 or essence == 1:
		return 3
	return 2 if essence == 0 else 1

# Détail d'un bâton (inventaire, au survol) : essence, longueur, épaisseur, droit ou tordu, sain ou pourri, mort, manche.
# 0.0.8.65 (demande de l'utilisateur) : un bois s'écorce en plusieurs fois selon son épaisseur moyenne : un bâton (moins
# de 4 cm) 1 fois, une petite bûche (4 à 10 cm) 2, une moyenne (10 à 20 cm) 3, une grosse (20 cm et plus) 5.
const BARK_STEPS := [[4.0, 1], [10.0, 2], [20.0, 3]]
const BARK_MOST := 5

static func bark_total(value: Dictionary) -> int:
	var thick := float(value.get("epaisseur", 0.0))
	if value.has("fin") and float(value.fin) > 0.0:
		thick = (thick + float(value.fin)) * 0.5
	for step in BARK_STEPS:
		if thick < float(step[0]):
			return int(step[1])
	return BARK_MOST

# Écorces déjà enlevées (un bois écorcé avant 0.0.8.65, ecorce = 1 : toutes).
static func bark_removed(value: Dictionary) -> int:
	var total := bark_total(value)
	if int(value.get("ecorce", 0)) == 1:
		return total
	return clampi(int(value.get("ecorcage", 0)), 0, total)

# Écorce qui reste, de 0 à 1 (la barre brune de l'image) ; -1 : ce n'est pas du bois à écorcer.
static func bark_left_share(value: Dictionary) -> float:
	if not value.get("objet", "") in ["tronc", "branche"] or int(value.get("brulee", 0)) == 1:
		return -1.0
	var total := bark_total(value)
	return float(total - bark_removed(value)) / float(total)

# 0.1.2.5 (#435, choix de l'utilisateur) : deux sortes d'éclats : le silex, le meilleur, et tous les autres (un nouvel éclat : « eclat »).
const BLADE_KINDS := {"silex": ["Silex", "eclat_silex"], "eclat": ["Autres éclats", "eclat_calcaire"]}

static func blade_kind(id: String) -> String:
	return "" if not is_blade(id) else ("silex" if id == "eclat_silex" else "eclat")

# Un vrai éclat tranchant (pas l'écorce, le charbon, les coquilles ni les épluchures, rangés avec les éclats).
static func is_blade(id: String) -> bool:
	return id.begins_with("eclat_")

static func wood_details(value: Dictionary) -> String:
	if not value.get("objet", "") in ["tronc", "branche", "rameau"]:
		return ""
	var parts := []
	parts.append("%s cm de long" % str(roundi(float(value.get("longueur", 0.0)) * 100.0)))
	parts.append("%s cm d'épaisseur" % str(snappedf(float(value.get("epaisseur", 0.0)), 0.1)).replace(".", ","))
	parts.append("tordu" if int(value.get("tordue", 0)) == 1 else "droit")
	# 0.0.8.40 (#255) : écorcé ; 0.0.8.65 : en partie.
	if bark_removed(value) > 0:
		parts.append("écorcé" if bark_removed(value) >= bark_total(value) else "en partie écorcé")
	parts.append("pourri" if int(value.get("pourrie", 0)) == 1 else ("mort" if int(value.get("morte", 0)) == 1 else "sain"))
	var quality := handle_quality(value)
	if quality >= 0:
		parts.append("manche %s" % HANDLE_NAMES[quality])
	return ", ".join(parts)

# --- 0.0.7.29 (demande de l'utilisateur) : sous-possibilités (bouton « + » des cases de l'inventaire) ---
const AGE_NAMES := ["très jeune", "jeune", "adulte", "vieux", "très vieux"]
const SUPPLE_NAMES := ["cassant", "raide", "moyen", "souple", "très souple"]
const APPLE_SIZE_NAMES := ["petite", "moyenne", "grosse"]
# États du bois en Créatif : [nom, âge, mort, pourri, facteur de poids].
const WOOD_STATES := [["jeune", 1, 0, 0, 1.0], ["adulte", 3, 0, 0, 1.0], ["vieux", 5, 0, 0, 0.7], ["mort", 4, 1, 0, 0.55], ["pourri", 5, 1, 1, 0.35]]

static func is_wood(value: Dictionary) -> bool:
	return value.get("objet", "") in ["tronc", "branche", "rameau"]

# Créatif : toutes les variantes d'un objet (illimitées, à plat) ; vide s'il n'en a qu'une. Bois : 7 tailles × 5 états
# (jeune, adulte, vieux, mort, pourri) × 5 souplesses, 1 m de long ; cailloux : 7 tailles ; pommes : 3 tailles × 5 couleurs.
static func variants(value: Dictionary) -> Array:
	var id: String = value.get("objet", "")
	var result := []
	if is_wood(value):
		var essence := int(value.get("essence", 0))
		for size in range(WOOD_SIZES.size()):
			var thick: float = WOOD_SIZES[size]
			for state in WOOD_STATES:
				for supple in range(1, 6):
					var radius := thick / 200.0
					var variant := {"objet": id, "essence": essence, "taille": size + 1, "epaisseur": thick, "fin": snappedf(thick * 0.85, 0.1), "longueur": 1.0, "age": state[1], "souplesse": supple, "forme": 1,
						"poids": maxf(snappedf(PI * radius * radius * 1.0 * 750000.0 * state[4], 1.0), 1.0)}
					if state[2] == 1:
						variant.morte = 1
					if state[3] == 1:
						variant.pourrie = 1
					result.append(variant)
	elif ITEMS.get(id, {}).get("forme", "") == "caillou":
		for size in range(1, PEBBLE_WEIGHTS.size() + 1):
			result.append({"objet": id, "taille": size})
	elif id == "pomme":
		for size in range(1, APPLE_WEIGHTS.size() + 1):
			for color in range(APPLE_COLORS.size()):
				result.append({"objet": id, "taille": size, "couleur": color})
	# 0.0.9.40 (#391) : la boussole des animaux : une boussole par espèce, dans l'ordre des portraits.
	elif id == "detecteur_animaux":
		for other: String in ITEMS:
			if other.begins_with("boussole_"):
				result.append({"objet": other})
	return result

# Deux lignes courtes sous une variante (taille, puis état).
static func variant_label(value: Dictionary) -> Array:
	if is_wood(value):
		# Court (sous une case) : jeune, adulte, vieux, mort ou pourri.
		var age := int(value.get("age", 3))
		var state: String = "pourri" if int(value.get("pourrie", 0)) == 1 else ("mort" if int(value.get("morte", 0)) == 1 else ("jeune" if age <= 2 else ("adulte" if age == 3 else "vieux")))
		return ["%s cm" % _number(float(value.get("epaisseur", 0.0))), "%s · s%d" % [state, int(value.get("souplesse", 3))]]
	if value.get("objet", "") == "pomme":
		return [APPLE_SIZE_NAMES[clampi(int(value.get("taille", 2)), 1, 3) - 1], APPLE_COLOR_NAMES[clampi(int(value.get("couleur", 1)), 0, APPLE_COLOR_NAMES.size() - 1)]]
	if value.has("taille"):
		return ["Taille %d" % int(value.taille), format_weight(instance_weight(value.get("objet", ""), value))]
	return [item_name(value), ""]

static func _number(value: float) -> String:
	return str(snappedf(value, 0.1)).replace(".", ",")

# Détails d'un objet, un par ligne, toujours dans le même ordre (accepté par l'utilisateur) : nom, longueur, épaisseur,
# forme, état, souplesse, âge, note de manche ; puis taille, couleur, diamètre, coups ; le poids toujours en dernier.


# --- 0.0.8.10 (#202, demandes de l'utilisateur) : outils utiles et usure ---
# Vitesse : hache : couper et abattre le bois 3 fois plus vite ; pioche : casser la pierre 4 fois plus vite (avec des
# éclats), creuser la terre, le sable et le gravier 2 fois plus vite. Qualité (0,8 à 1,25) : taille de la tête, silex ou
# calcaire, manche, tours. Usure : TOOL_WEAR_PER_SECOND coups par seconde de travail ; à 0 l'outil casse (la tête et le
# manche tombent au sol). Coups d'un outil neuf : de 50 (petite tête de calcaire, bois mort, liane, 4 tours) à 300.
const TOOL_SPEEDS := {"hache_pierre": {"bois": 3.0}, "pioche_pierre": {"pierre": 4.0, "terre": 2.0}}
const TOOL_WEAR_PER_SECOND := 2.0
const BIND_STRENGTH := [1.0, 1.2, 0.85, 0.75]

static func is_stone_tool(value: Dictionary) -> bool:
	return TOOL_SPEEDS.has(value.get("objet", ""))

static func tool_quality(value: Dictionary) -> float:
	var size: float = {3: 0.85, 4: 1.0, 5: 1.12}.get(int(value.get("taille", 4)), 1.0)
	var stone := 1.0 if int(value.get("pierre", 1)) == 1 else 0.9
	var handle := 0.92 if int(value.get("morte", 0)) == 1 else 1.0
	var turns := 0.96 + 0.02 * (clampi(int(value.get("tours", 4)), 4, 8) - 4)
	return clampf(size * stone * handle * turns, 0.8, 1.25)

static func tool_durability(value: Dictionary) -> int:
	var stone := 1.6 if int(value.get("pierre", 1)) == 1 else 1.0
	var size: float = {3: 0.75, 4: 1.0, 5: 1.25}.get(int(value.get("taille", 4)), 1.0)
	var wood := 0.75 if int(value.get("morte", 0)) == 1 else 1.0
	# Un bon manche : sain et peu souple (2 ou 3) ; trop souple ou cassant : moins.
	wood *= 1.05 if int(value.get("souplesse", 3)) in [2, 3] else 0.92
	var bind: float = BIND_STRENGTH[clampi(int(value.get("lien", 0)), 0, BIND_STRENGTH.size() - 1)]
	var turns := 0.8 + 0.06 * (clampi(int(value.get("tours", 4)), 4, 8) - 4)
	return clampi(roundi(150.0 * stone * size * wood * bind * turns), 50, 300)

static func tool_left(value: Dictionary) -> int:
	return int(value.get("usure", tool_durability(value)))

# 0.0.8.79 (#283, demande de l'utilisateur) : la navette et les éclats tranchants s'usent aussi (Survie seulement), comme la
# hache et la pioche : la navette d'un tour de ficelage, un éclat d'un usage (fendre une branche, enlever une écorce,
# éplucher, tresser une ficelle avec lui). Le silex tient plus longtemps que le calcaire ou la pierre. À 0, la navette se
# casse et l'éclat s'émousse (il ne coupe plus : on le jette). « usure » : usages restants (« Usure » en haut des détails,
# barre sur l'image comme pour les outils).
# 0.0.8.83 : l'épieu s'use (un usage par lancer, 0.0.8.84) ; durci au feu : deux fois plus (EPIEU_HARD).
# 0.0.9.13 (#344) : l'archet à feu aussi : 20 feux allumés.
const HELPER_USES := {"archet": 20, "epieu": 30, "navette": 48, "eclat_silex": 40, "eclat_calcaire": 20, "eclat_pierre_sombre": 14, "eclat_pierre": 12}

# 0.1.2.5 (#274) : l'usure du panneau de commandes, un facteur par objet qui s'use (100 % : d'origine ; 0 : il ne s'use plus, et sa barre
# disparaît). Le réglage de chacun : « usure/hache_pierre », « usure/navette » ; les éclats : « usure/silex », « usure/eclat » ; « usure/sacs ».
static func wear_key(id: String) -> String:
	return "usure/" + ("sacs" if is_bag({"objet": id}) else (blade_kind(id) if is_blade(id) else id))

static func wear_factor(id: String) -> float:
	return WorldRules.factor(wear_key(id)) * WorldRules.factor("usure/tout")

# Les usages à retirer pour « amount » usages, réglage compris. L'usure est un entier : à 50 %, un usage sur deux ; la part pas encore
# comptée attend ici, par réglage (en mémoire seulement).
static var _wear_rest := {}

static func worn_uses(id: String, amount: int) -> int:
	var factor := wear_factor(id)
	if is_equal_approx(factor, 1.0):
		return amount
	var key := wear_key(id)
	var total := float(_wear_rest.get(key, 0.0)) + amount * factor
	var uses := floori(total + 0.0001)
	_wear_rest[key] = maxf(total - uses, 0.0)
	return uses

# La barre d'usure d'une case, de 0 à 1 (outils : toujours ; navette, éclats, archet, épieu : une fois entamés, le plus usé de la pile ;
# sac porté) ; -1 : pas de barre (en Créatif, ou un objet qui ne s'use plus : elle revient où elle en était si on remet de l'usure).
static func wear_share(value: Dictionary) -> float:
	if current_mode == CREATIVE or not (is_stone_tool(value) or wears_out(value) or is_bag(value)) or wear_factor(value.objet) <= 0.0:
		return -1.0
	if is_stone_tool(value):
		var pile := units(value)
		var shown: Dictionary = pile[-1] if not pile.is_empty() else value
		return clampf(float(tool_left(shown)) / maxf(tool_durability(shown), 1.0), 0.0, 1.0)
	if wears_out(value) and value.has("pile") and value.pile.any(func(unit): return unit.has("usure")):
		var share := 1.0
		for unit: Dictionary in units(value):
			share = minf(share, clampf(float(helper_left(unit)) / maxf(helper_uses(value), 1.0), 0.0, 1.0))
		return share
	if is_bag(value) and value.has("solidite"):
		return clampf(bag_solidity(value) / 100.0, 0.0, 1.0)
	return -1.0

static func wears_out(value: Dictionary) -> bool:
	return HELPER_USES.has(value.get("objet", ""))

static func helper_uses(value: Dictionary) -> int:
	var uses := int(HELPER_USES.get(value.get("objet", ""), 0))
	return uses * EPIEU_HARD if value.get("objet", "") == "epieu" and int(value.get("durci", 0)) == 1 else uses

const EPIEU_HARD := 2

static func helper_left(value: Dictionary) -> int:
	return int(value.get("usure", helper_uses(value)))

# Use de « amount » la navette ou l'éclat à (area, index, unit) : rend l'objet usé (à plat), ou {} s'il est cassé (enlevé).
func wear_helper(area: String, index: int, unit: int, amount: int) -> Dictionary:
	var there := item(area, index)
	if not there.has("pile") or unit < 0 or unit >= there.pile.size() or not wears_out(there):
		return {}
	# 0.1.2.5 (#274) : selon l'usure réglée ; rien à retirer : l'objet reste tel quel (neuf s'il l'était).
	var used := worn_uses(there.objet, maxi(amount, 1))
	if used <= 0:
		return flat(there.objet, there.pile[unit])
	var kept := there.duplicate(true)
	var left := helper_left(flat(kept.objet, kept.pile[unit])) - used
	if left > 0:
		kept.pile[unit].usure = left
		_store()[area][index] = kept
		changed.emit()
		return flat(kept.objet, kept.pile[unit])
	take_unit(area, index, unit)
	return {}

# Vitesse d'un outil pour un travail (« bois », « pierre », « terre ») ; 1 : sans effet.
static func tool_speed(value: Dictionary, work: String) -> float:
	var base := float(TOOL_SPEEDS.get(value.get("objet", ""), {}).get(work, 1.0))
	return base * tool_quality(value) if base > 1.0 else 1.0
# 0.0.8.6 (#145) : fabrication d'un outil : tête (pierre, taille), manche (bois, état, épaisseur, longueur), lien, tours.
static func tool_lines(value: Dictionary) -> Array:
	var lines := []
	lines.append("Tête : %s, %s" % [HEAD_STONES[clampi(int(value.get("pierre", 1)), 0, 1)], HEAD_SIZE_NAMES.get(int(value.get("taille", 4)), "moyenne")])
	var wood := "Manche : %s" % ESSENCE_NAMES[clampi(int(value.get("essence", 0)), 0, ESSENCE_NAMES.size() - 1)]
	if int(value.get("morte", 0)) == 1:
		wood += ", bois mort"
	lines.append(wood)
	if value.has("epaisseur") and value.has("longueur"):
		lines.append("Manche : %s cm × %d cm" % [_number(float(value.epaisseur)), roundi(float(value.longueur) * 100.0)])
	if value.has("souplesse"):
		lines.append("Souplesse : %s (%d sur 5)" % [SUPPLE_NAMES[clampi(int(value.souplesse), 1, 5) - 1], int(value.souplesse)])
	if value.has("age"):
		lines.append("Âge du bois : %s (%d sur 5)" % [AGE_NAMES[clampi(int(value.age), 1, 5) - 1], int(value.age)])
	if value.has("lien"):
		lines.append("Lien : %s, %d tours" % [BIND_NAMES[clampi(int(value.lien), 0, BIND_NAMES.size() - 1)], int(value.get("tours", 0))])
		# 0.0.8.10 (demande de l'utilisateur) : coups restants sur ceux de l'outil neuf.
		if is_stone_tool(value) and wear_factor(value.objet) > 0.0:
			lines.append("Usure : %d coups restants sur %d" % [tool_left(value), tool_durability(value)])
	else:
		lines.append("Pas encore ficelée")
	return lines + wear_lines(value)

# 0.1.1.1 : ce qu'un outil, ou la tête d'un outil défait, garde de son passé.
static func wear_lines(value: Dictionary) -> Array:
	var lines := []
	if value.has("reste"):
		lines.append("Tête déjà servie : %d %% de ses coups" % int(value.reste))
	if int(value.get("relie", 0)) == 1:
		lines.append("Lien déjà refait (une seule fois par outil)")
	return lines

# --- 0.0.8.18 (#246, demande de l'utilisateur) : fiche de fabrication d'un outil (et d'une tête taillée) ---
# Chaque étape : [étape, ce qu'on a, note (« bien », « moyen », « à améliorer »), son effet] ; puis des conseils pour un
# meilleur outil, et un résumé (qualité, coups). Les effets sont ceux des règles ci-dessus (tool_quality,
# tool_durability) : rien d'inventé.
const RATINGS := ["bien", "moyen", "à améliorer"]

static func has_tool_report(value: Dictionary) -> bool:
	# 0.0.8.21 (demande de l'utilisateur) : la branche fendue aussi (fera-t-elle un bon manche ?).
	if value.get("objet", "") == "branche" and int(value.get("fendue", 0)) == 1:
		return true
	return ITEMS.get(value.get("objet", ""), {}).get("forme", "") in ["outil_brut", "outil_pierre", "tete", "sac"]

# 0.0.8.21 (demande de l'utilisateur) : fiche d'une branche fendue : le manche qu'elle fera (mêmes effets que les outils,
# tool_quality et tool_durability) ; ses mesures et son bois.
static func handle_report(value: Dictionary) -> Dictionary:
	var steps := []
	var tips := []
	var essence := clampi(int(value.get("essence", 0)), 0, ESSENCE_NAMES.size() - 1)
	var good_wood := essence == 1 or int(value.get("rejet", 0)) == 1
	steps.append(["Essence", ESSENCE_NAMES[essence], "bien" if good_wood else "moyen", "ne change rien à l'outil ; le noisetier donne des branches bien droites"])
	if int(value.get("morte", 0)) == 1:
		steps.append(["Bois", "mort", "à améliorer", "-8 % de vitesse, -25 % de coups"])
		tips.append("Couper une branche vivante sur un arbre plutôt qu'une branche morte ramassée.")
	else:
		steps.append(["Bois", "vivant", "bien", "solide"])
	var supple := clampi(int(value.get("souplesse", 3)), 1, 5)
	if supple in [2, 3]:
		steps.append(["Souplesse", "%s (%d sur 5)" % [SUPPLE_NAMES[supple - 1], supple], "bien", "+5 % de coups"])
	else:
		steps.append(["Souplesse", "%s (%d sur 5)" % [SUPPLE_NAMES[supple - 1], supple], "à améliorer", "-8 % de coups (trop souple ou trop cassant)"])
		tips.append("Une souplesse de 2 ou 3 (raide ou moyen) : ni trop souple, ni cassant.")
	var length := float(value.get("longueur", 0.0))
	var thick := float(value.get("epaisseur", 0.0))
	var fits := length >= 0.4 and length <= 0.7 and thick >= 2.0 and thick <= 4.0
	steps.append(["Mesures", "%d cm × %s cm" % [roundi(length * 100.0), _number(thick)], "bien" if fits else "moyen", "ne change rien à l'outil ; plus court et plus fin : moins lourd"])
	if tips.is_empty():
		tips.append("Rien à améliorer : c'est la meilleure branche possible pour un manche.")
	var quality := handle_quality(value)
	var summary := "Manche %s. Il reste à y glisser une tête (F → Assembler), puis à la ficeler." % (HANDLE_NAMES[quality] if quality >= 0 else "moyen")
	return {"etapes": steps, "conseils": tips, "resume": summary}

# 0.0.8.21 (#207) : fiche du sac en filet : cordelettes, rangées de mailles, bretelle ; effets : bag_capacity.
static func bag_report(value: Dictionary) -> Dictionary:
	var steps := []
	var tips := []
	var cord := clampi(int(value.get("lien", 0)), 0, 2)
	steps.append(["Cordelettes des mailles", ["ortie", "lin", "herbe"][cord], ["moyen", "bien", "à améliorer"][cord], ["normal", "+10 % de charge", "-10 % de charge"][cord]])
	if cord != 1:
		tips.append("Tresser les cordelettes en lin : +10 % de charge.")
	var rows := clampi(int(value.get("rangees", 8)), BAG_ROWS.x, BAG_ROWS.y)
	var rating := "bien" if rows == BAG_ROWS.y else ("moyen" if rows >= 8 else "à améliorer")
	steps.append(["Rangées de mailles", "%d rangées (%s)" % [rows, "serrées" if rows >= 9 else ("moyennes" if rows >= 8 else "lâches")], rating, "chaque rangée en plus : +3,5 %% de charge (%d au plus)" % BAG_ROWS.y])
	if rows < BAG_ROWS.y:
		tips.append("Nouer %d rangées (relâcher le clic plus tard) : des mailles plus serrées." % BAG_ROWS.y)
	if int(value.get("bretelle", 0)) == 1:
		steps.append(["Bretelle", "liane", "moyen", "-3 % de charge (plus grossière)"])
		tips.append("Une bretelle en cordelette plutôt qu'en liane : +3 % de charge.")
	else:
		steps.append(["Bretelle", "cordelette", "bien", "normale"])
	if tips.is_empty():
		tips.append("Rien à améliorer : c'est le meilleur sac possible.")
	var summary := "Il porte %s et %s (3,5 kg au mieux), en plus des mains et des poches. La pierre y reste ; les poignées de terre, de sable…, les fibres, les éclats et les petits cailloux passent entre les mailles." % [format_weight(bag_capacity(value)), format_volume(BAG_VOLUME)]
	return {"etapes": steps, "conseils": tips, "resume": summary}

static func tool_report(value: Dictionary) -> Dictionary:
	var form: String = ITEMS.get(value.get("objet", ""), {}).get("forme", "")
	if form == "sac":
		return bag_report(value)
	if value.get("objet", "") == "branche":
		return handle_report(value)
	var steps := []
	var tips := []
	if int(value.get("pierre", 1)) == 1:
		steps.append(["Pierre de la tête", "silex", "bien", "la plus dure : 60 % de coups en plus qu'en calcaire"])
	else:
		steps.append(["Pierre de la tête", "calcaire", "à améliorer", "plus tendre : 10 % plus lente, beaucoup moins de coups"])
		tips.append("Tailler la tête dans un silex (rognon de silex) plutôt que dans un calcaire.")
	match int(value.get("taille", 4)):
		5:
			steps.append(["Taille de la tête", "grande", "bien", "+12 % de vitesse, +25 % de coups"])
		3:
			steps.append(["Taille de la tête", "petite", "à améliorer", "-15 % de vitesse, -25 % de coups"])
			tips.append("Tailler une plus grande pierre (taille 5) : +12 % de vitesse et +25 % de coups.")
		_:
			steps.append(["Taille de la tête", "moyenne", "moyen", "normale"])
			tips.append("Tailler une grande pierre (taille 5) : +12 % de vitesse et +25 % de coups.")
	if form != "tete":
		if int(value.get("morte", 0)) == 1:
			steps.append(["Bois du manche", "bois mort", "à améliorer", "-8 % de vitesse, -25 % de coups"])
			tips.append("Prendre une branche vivante (coupée sur un arbre) plutôt qu'une branche morte ramassée.")
		else:
			steps.append(["Bois du manche", "bois vivant", "bien", "solide"])
		var supple := clampi(int(value.get("souplesse", 3)), 1, 5)
		if supple in [2, 3]:
			steps.append(["Souplesse du manche", "%s (%d sur 5)" % [SUPPLE_NAMES[supple - 1], supple], "bien", "+5 % de coups"])
		else:
			steps.append(["Souplesse du manche", "%s (%d sur 5)" % [SUPPLE_NAMES[supple - 1], supple], "à améliorer", "-8 % de coups (trop souple ou trop cassant)"])
			tips.append("Un manche de souplesse 2 ou 3 (raide ou moyen) : ni trop souple, ni cassant.")
		if not value.has("lien"):
			steps.append(["Ficelage", "pas encore ficelé", "à améliorer", "l'outil ne sert pas encore"])
			tips.append("Ficeler la tête (F → Ficeler) : 3 ficelles de lin et 8 tours, c'est le plus solide.")
		else:
			var bind := clampi(int(value.lien), 0, BIND_NAMES.size() - 1)
			var bind_effects := ["normal", "+20 % de coups", "-15 % de coups", "-25 % de coups (lien grossier)"]
			steps.append(["Lien", BIND_NAMES[bind], ["moyen", "bien", "à améliorer", "à améliorer"][bind], bind_effects[bind]])
			if bind != 1:
				tips.append("Ficeler avec de la ficelle de lin : le lien le plus solide (+20 % de coups).")
			var turns := clampi(int(value.get("tours", 4)), 4, 8)
			var rating := "bien" if turns == 8 else ("moyen" if turns >= 6 else "à améliorer")
			steps.append(["Tours de ficelle", "%d tours" % turns, rating, "chaque tour en plus : +2 % de vitesse, +6 % de coups (8 au plus)"])
			if turns < 8:
				tips.append("Faire 8 tours en ficelant (relâcher le clic plus tard).")
	var summary := ""
	if form == "outil_pierre":
		var work := "coupe le bois %s fois plus vite" % _number(3.0 * tool_quality(value)) if value.get("objet", "") == "hache_pierre" else "casse la pierre %s fois plus vite" % _number(4.0 * tool_quality(value))
		summary = "Elle %s. " % work + ("Neuve : %d coups (300 au mieux) ; il en reste %d." % [tool_durability(value), tool_left(value)] if wear_factor(value.objet) > 0.0 else "Elle ne s'use pas.")
	elif form == "outil_brut":
		summary = "Pas encore ficelée : elle ne sert pas encore."
	else:
		summary = "La tête décide d'une grande part de la qualité de l'outil."
	if tips.is_empty():
		tips.append("Rien à améliorer : c'est le meilleur outil possible.")
	return {"etapes": steps, "conseils": tips, "resume": summary}

# 0.0.9.9 (#335) : objets faits d'un bois, qui en gardent l'essence, la souplesse et l'âge.
const WOODEN_MADE := ["epieu", "gourdin", "torche", "torche_forte", "archet", "navette"]
static var _detector_script = null

# Le détecteur d'objets (chargé à la première fois : il se sert lui-même de ce script).
static func _detector():
	if _detector_script == null:
		_detector_script = load("res://scripts/items/object_detector.gd")
	return _detector_script

static func detail_lines(value: Dictionary) -> Array:
	var id: String = value.get("objet", "")
	var lines := [item_name(value)]
	# 0.0.8.6 (#211, #145) : outil (à ficeler ou ficelé) : sa fabrication.
	if ITEMS.get(id, {}).get("forme", "") in ["outil_brut", "outil_pierre"]:
		# 0.0.8.26 (signalé : avec le « + », on ne voyait pas l'usure) : l'usure en premier, sous le nom (elle était tout en
		# bas, coupée).
		var tool := tool_lines(value)
		var wear: Array = tool.filter(func(line): return str(line).begins_with("Usure"))
		return lines + wear + tool.filter(func(line): return not str(line).begins_with("Usure")) + (["Poids : %s" % format_weight(instance_weight(id, value))] if instance_weight(id, value) > 0.0 else [])
	# 0.0.8.79 (#283) : navette et éclats : l'usure en premier, sous le nom (pas en Créatif).
	if wears_out(value) and current_mode != CREATIVE and wear_factor(id) > 0.0:
		lines.append("Usure : %d %s restants sur %d" % [helper_left(value), "tours" if id == "navette" else "usages", helper_uses(value)])
	# 0.0.8.21 (#207) : sac en filet : sa fabrication et ce qu'il porte.
	if is_bag(value):
		return lines + bag_lines(value) + ["Poids : %s" % format_weight(instance_weight(id, value))]
	if value.has("longueur"):
		lines.append("Longueur : %d cm" % roundi(float(value.longueur) * 100.0))
	if value.has("epaisseur"):
		var thick := float(value.epaisseur)
		lines.append("Épaisseur : %s cm" % _number(thick) if not value.has("fin") else "Épaisseur : %s → %s cm" % [_number(thick), _number(float(value.fin))])
	if is_wood(value):
		lines.append("Forme : %s" % ("tordu" if int(value.get("tordue", 0)) == 1 else "droit"))
		lines.append("État : %s" % ("pourri" if int(value.get("pourrie", 0)) == 1 else ("mort" if int(value.get("morte", 0)) == 1 else "vert")))
		if bark_left_share(value) >= 0.0:
			lines.append("Écorce : %d sur %d" % [bark_total(value) - bark_removed(value), bark_total(value)])
		if value.has("souplesse"):
			lines.append("Souplesse : %s (%d sur 5)" % [SUPPLE_NAMES[clampi(int(value.souplesse), 1, 5) - 1], int(value.souplesse)])
		if value.has("age"):
			lines.append("Âge : %s (%d sur 5)" % [AGE_NAMES[clampi(int(value.age), 1, 5) - 1], int(value.age)])
		var quality := handle_quality(value)
		if quality >= 0:
			lines.append("Manche : %s" % HANDLE_NAMES[quality])
		# 0.0.9.9 (#335) : ce que ce bois peut faire (mêmes règles que la fabrication et le détecteur d'objets, O + D).
		var uses: String = _detector().uses_line(value)
		if not uses.is_empty():
			lines.append(uses)
	# 0.0.9.9 (#335) : une arme, une torche, un archet, une navette : le bois dont ils sont faits (comme les outils).
	elif id in WOODEN_MADE and value.has("essence"):
		lines.append("Bois : %s%s" % [ESSENCE_NAMES[clampi(int(value.essence), 0, ESSENCE_NAMES.size() - 1)], ", mort" if int(value.get("morte", 0)) == 1 else ""])
		if value.has("souplesse"):
			lines.append("Souplesse : %s (%d sur 5)" % [SUPPLE_NAMES[clampi(int(value.souplesse), 1, 5) - 1], int(value.souplesse)])
		if value.has("age"):
			lines.append("Âge : %s (%d sur 5)" % [AGE_NAMES[clampi(int(value.age), 1, 5) - 1], int(value.age)])
	# 0.0.9.10 (#329) : la pelote : à quoi elle sert.
	elif id == "pelote":
		lines.append("En main, agitez-la devant Nekoshi, un écureuil ou un renard : il joue")
	# 0.0.9.34 (#380) : la balle : à quoi elle sert, comment la lancer.
	elif id == "balle_fibres":
		lines.append("Clic droit : la lancer (maintenu, jusqu'à 6 s : plus loin)")
		lines.append("Nekoshi, les écureuils et les renards jouent avec")
	# 0.0.9.29 (#377), 0.0.9.40 (#391) : les boussoles des animaux : à quoi elles servent.
	elif id == "detecteur_animaux":
		lines.append("En main : une aiguille pour chaque animal")
		lines.append("Tab : tous, ou un animal ; clic droit : la liste")
	elif ITEMS.get(id, {}).get("forme", "") == "boussole":
		lines.append("En main : l'aiguille ne montre que cet animal")
	# 0.0.8.5 (#211) : tête taillée : sa taille (petite, moyenne, grande : moins bonne à meilleure).
	elif ITEMS.get(id, {}).get("forme", "") == "tete" and value.has("taille"):
		lines.append("Taille : %s" % HEAD_SIZE_NAMES.get(int(value.taille), "moyenne"))
		lines += wear_lines(value)
	elif value.has("taille"):
		if id == "pomme":
			lines.append("Taille : %s" % APPLE_SIZE_NAMES[clampi(int(value.taille), 1, 3) - 1])
		else:
			lines.append("Taille : %d sur %d" % [int(value.taille), PEBBLE_WEIGHTS.size()])
	if value.has("couleur") and id == "pomme":
		lines.append("Couleur : %s" % APPLE_COLOR_NAMES[clampi(int(value.couleur), 0, APPLE_COLOR_NAMES.size() - 1)])
	if value.has("diametre"):
		lines.append("Diamètre : %s cm" % _number(float(value.diametre) * 100.0))
	if int(value.get("coups", 0)) > 0:
		lines.append("Entamé : %d coup%s" % [int(value.coups), "s" if int(value.coups) > 1 else ""])
	# 0.0.9.58 : la vie qu'il rend, la force de ses coups, à quoi sert l'orbe.
	if Health.FOOD.has(id):
		var food: int = Health.food_points(value)
		lines.append("Mangé : %s%d de vie" % ["+" if food >= 0 else "−", absi(food)])
	if ITEMS.get(id, {}).get("arme", false):
		lines.append("Dégâts : %s" % ("%d (durci au feu)" % DAMAGE_HARD_SPEAR if int(value.get("durci", 0)) == 1 else str(DAMAGE_WEAPON)))
	if id == "orbe_retour":
		lines.append("Clic droit maintenu %s : retour au départ (une fois)" % (str(snappedf(ReturnOrb.use_seconds(), 0.01)).trim_suffix(".0").replace(".", ",") + " s"))
	# 0.0.8.65 : ce qu'il ajoute au feu.
	if fuel_minutes(value) > 0.0:
		lines.append("Au feu : %s" % burn_text(fuel_minutes(value)))
	var weight := instance_weight(id, value)
	if weight > 0.0:
		lines.append("Poids : %s" % format_weight(weight))
	return lines

static func item_name(value: Dictionary) -> String:
	var id: String = value.get("objet", "")
	# 0.0.8.21 (signalé par l'utilisateur : « Branche » au lieu de « Branche fendue », tête sans sa pierre) : une case (pile)
	# porte ses caractéristiques dans ses objets : le nom vient du dernier pris (celui qui sort en premier).
	if value.has("pile") and value.pile is Array and not value.pile.is_empty() and value.pile[-1] is Dictionary:
		value = flat(id, value.pile[-1])
	# 0.0.8.65 (demande de l'utilisateur) : le nom dit si le bois est écorcé (« Tronc de pin écorcé », « Branche de
	# noisetier en partie écorcée »).
	var title := _base_name(id, value)
	if id in ["tronc", "branche"] and int(value.get("brulee", 0)) == 0 and bark_removed(value) > 0:
		var feminine := id == "branche" and int(value.get("rejet", 0)) == 0
		title += (" écorcé" if bark_removed(value) >= bark_total(value) else " en partie écorcé") + ("e" if feminine else "")
	return title

static func _base_name(id: String, value: Dictionary) -> String:
	if id == "rameau" and value.has("essence"):
		return LEAFY_NAMES[clampi(int(value.essence), 0, LEAFY_NAMES.size() - 1)]
	# 0.0.8.44 : torche ou feu allumé, et combien de temps encore ; bâton brûlé.
	if id in ["torche", "torche_forte", "feu_camp"] and int(value.get("allume", 0)) == 1:
		return "%s allumé%s (%s)" % [ITEMS[id].nom, "e" if id != "feu_camp" else "", burn_text(float(value.get("brule", 0.0)))]
	# 0.0.9.13 (#344, demande de l'utilisateur) : un feu ou une torche qui a brûlé puis s'est éteint.
	if id in ["torche", "torche_forte", "feu_camp"] and int(value.get("servi", 0)) == 1 and int(value.get("allume", 0)) == 0:
		return "%s éteint%s" % [ITEMS[id].nom, "e" if id != "feu_camp" else ""]
	if id == "branche" and int(value.get("brulee", 0)) == 1:
		return "Bâton brûlé"
	# 0.0.8.83 : « Épieu durci au feu », « Gourdin de pommier ».
	if id == "epieu" and int(value.get("durci", 0)) == 1:
		return "Épieu durci au feu"
	if id == "gourdin" and value.has("essence"):
		return "Gourdin de %s" % ESSENCE_NAMES[clampi(int(value.essence), 0, ESSENCE_NAMES.size() - 1)]
	if id == "navette" and value.has("essence"):
		return "Navette de %s" % ESSENCE_NAMES[clampi(int(value.essence), 0, ESSENCE_NAMES.size() - 1)]
	if id == "feuilles" and value.has("essence"):
		return LEAF_NAMES[clampi(int(value.essence), 0, LEAF_NAMES.size() - 1)]
	# 0.0.7.26 (#212) : branche morte ramassée au sol, rejet de noisetier.
	if id == "branche" and int(value.get("rejet", 0)) == 1:
		return "Rejet de noisetier"
	if id == "branche" and int(value.get("morte", 0)) == 1 and value.has("essence"):
		return "Branche morte de %s" % ESSENCE_NAMES[clampi(int(value.essence), 0, ESSENCE_NAMES.size() - 1)]
	# 0.0.8.5 (#211) : tête taillée nommée selon sa pierre (« Tête de hache en silex »).
	if id in ["tete_hache", "tete_pioche"] and value.has("pierre"):
		return "%s en %s" % [ITEMS[id].nom, HEAD_STONES[clampi(int(value.pierre), 0, 1)]]
	# 0.0.7.18 : tronc et branche nommés selon leur arbre (« Tronc de pin », « Branche de noisetier »).
	# 0.0.8.6 (#211) : branche fendue (prête à recevoir une tête).
	if id == "branche" and int(value.get("fendue", 0)) == 1 and value.has("essence"):
		return "Branche fendue de %s" % ESSENCE_NAMES[clampi(int(value.essence), 0, ESSENCE_NAMES.size() - 1)]
	if id in ["tronc", "branche"] and value.has("essence"):
		return "%s de %s" % [ITEMS[id].nom, ESSENCE_NAMES[clampi(int(value.essence), 0, ESSENCE_NAMES.size() - 1)]]
	return ITEMS[id].nom if ITEMS.has(id) else ""

static func _valid_traits(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	for field in value:
		if not INSTANCE_FIELDS.has(field) or not (value[field] is int or value[field] is float):
			return false
	if value.has("taille") and (int(value.taille) < 1 or int(value.taille) > PEBBLE_WEIGHTS.size()):
		return false
	if value.has("couleur") and (int(value.couleur) < 0 or int(value.couleur) >= APPLE_COLORS.size()):
		return false
	return not value.has("poids") or float(value.poids) > 0.0

static func valid_item(value: Variant) -> bool:
	if not value is Dictionary or not ITEMS.has(value.get("objet")):
		return false
	if value.has("nombre") and not ((value.nombre is int or value.nombre is float) and int(value.nombre) > 0):
		return false
	if value.has("pile"):
		return value.pile is Array and not value.pile.is_empty() and is_object(value) and value.pile.all(_valid_traits)
	var rest: Dictionary = value.duplicate()
	rest.erase("objet")
	rest.erase("nombre")
	return _valid_traits(rest)

# Poids en 4 chiffres, chaque unité de 1,000 à 999,9 (décision du 14.11.2026) : mg, g, kg, Mg ; virgule française.
static func format_weight(grams: float) -> String:
	if grams <= 0.0:
		return "0,000 g"
	var units := ["mg", "g", "kg", "Mg"]
	var value := grams * 1000.0
	var unit := 0
	while unit < units.size() - 1:
		if snappedf(value, _step(value)) < 1000.0:
			break
		value /= 1000.0
		unit += 1
	var decimals := 3 if value < 9.9995 else (2 if value < 99.995 else (1 if value < 999.95 else 0))
	return (("%." + str(decimals) + "f") % value).replace(".", ",") + " " + units[unit]

static func _step(value: float) -> float:
	return 0.001 if value < 10.0 else (0.01 if value < 100.0 else 0.1)

# --- Sauvegarde (joueur.json) ---
const SAVE_NAMES := {SURVIVAL: "survie", CREATIVE: "creatif"}

func to_dict() -> Dictionary:
	var data := {"format": FORMAT}
	for key in SAVE_NAMES:
		var store: Dictionary = _stores[key]
		data[SAVE_NAMES[key]] = {"grille": store.grid.map(_saved), "barre": store.bar.map(_saved), "main": store.selected}
		# 0.0.8.64 : le 2e sac dans la barre (S + H).
		if bool(store.get("sac2_barre", false)):
			data[SAVE_NAMES[key]]["sac2_barre"] = true
		# 0.0.8.62 : la case choisie pour ce qu'on récupère.
		var target: Array = store.get("rangement", [])
		if target.size() == 2:
			data[SAVE_NAMES[key]]["rangement"] = target
		# 0.0.8.21 (#207) : sacs portés et cases du deuxième sac (seulement s'il y a un sac).
		if store.sacs.any(func(worn): return not worn.is_empty()):
			data[SAVE_NAMES[key]]["sacs"] = store.sacs.map(func(worn): return null if worn.is_empty() else _saved(worn))
			data[SAVE_NAMES[key]]["sac"] = store.sac.map(_saved)
	# 0.0.8.61 (#266) : passé de la Survie au Créatif : l'inventaire du Créatif à l'entrée (ce qui change ensuite est pris).
	if survival_kept:
		data["creatif_entree"] = {"grille": creative_entry.get("grid", []).map(_saved), "barre": creative_entry.get("bar", []).map(_saved)}
	return data

static func _saved(value: Dictionary) -> Variant:
	if not valid_item(value):
		return null
	var kept := {"objet": value.objet}
	# 0.0.8.30 : un rameau feuillu d'avant devient un bâton (les rameaux étaient refusés pour fabriquer ; plus aucun ne sort d'un arbre).
	if kept.objet == "rameau":
		var first: Variant = value.pile[0] if value.has("pile") and value.pile is Array and not value.pile.is_empty() else value
		kept.objet = "tronc" if first is Dictionary and float(first.get("epaisseur", 0.0)) >= 4.0 else "branche"
	if value.has("pile"):
		kept.pile = value.pile.map(func(instance): return traits(instance))
	elif value.has("nombre"):
		kept.nombre = int(value.nombre)
	else:
		kept.merge(traits(value))
	return kept

static func _clean_traits(value: Dictionary) -> Dictionary:
	var kept := {}
	for field in traits(value):
		kept[field] = int(value[field]) if INSTANCE_FIELDS[field] == TYPE_INT else float(value[field])
	return kept

# Lecture d'une case ; formats 1 et 2 (0.0.7.2 à 0.0.7.4) : un caillou ou un éclat avec « nombre » devient une pile.
static func _read(value: Variant) -> Dictionary:
	if not valid_item(value):
		return {}
	var kept := {"objet": value.objet}
	# 0.0.8.30 : un rameau feuillu d'avant devient un bâton (les rameaux étaient refusés pour fabriquer ; plus aucun ne sort d'un arbre).
	if kept.objet == "rameau":
		var first: Variant = value.pile[0] if value.has("pile") and value.pile is Array and not value.pile.is_empty() else value
		kept.objet = "tronc" if first is Dictionary and float(first.get("epaisseur", 0.0)) >= 4.0 else "branche"
	if value.has("pile"):
		kept.pile = value.pile.map(func(instance): return _clean_traits(instance))
	elif value.has("nombre") and is_object(value):
		var one := _clean_traits(value)
		kept.pile = []
		for index in range(int(value.nombre)):
			kept.pile.append(one.duplicate())
	elif value.has("nombre"):
		kept.nombre = int(value.nombre)
	else:
		kept.merge(_clean_traits(value))
	return kept

# Lecture tolérante : ancien monde sans inventaire, objet inconnu ou case en trop : ignorés, sans erreur.
func from_dict(data: Variant) -> void:
	_stores = {SURVIVAL: _empty_store(), CREATIVE: _empty_store()}
	if data is Dictionary:
		for key in SAVE_NAMES:
			var saved: Variant = data.get(SAVE_NAMES[key])
			if not saved is Dictionary:
				continue
			var store: Dictionary = _stores[key]
			# 0.0.8.21 : les sacs d'abord (leurs cases n'existent que s'ils sont portés) ; 0.0.9.13 (#345) : Créatif aussi.
			var worn: Variant = saved.get("sacs")
			if worn is Array:
				for which in range(mini(worn.size(), 2)):
					var one := _read(worn[which])
					if is_bag(one) and not one.has("pile") and not one.has("nombre"):
						store.sacs[which] = one
			for pair in [["grille", "grid"], ["barre", "bar"], ["sac", "sac"]]:
				var cells: Variant = saved.get(pair[0])
				if not cells is Array:
					continue
				for index in range(mini(cells.size(), store[pair[1]].size())):
					var value := _read(cells[index])
					# Survie : jamais d'objet illimité.
					if key == SURVIVAL and unlimited(value):
						continue
					store[pair[1]][index] = value
			var main: Variant = saved.get("main")
			if (main is int or main is float) and int(main) >= 0 and int(main) < BAR_SIZE:
				store.selected = int(main)
			if key == SURVIVAL and saved.get("sac2_barre", false) == true and not store.sacs[1].is_empty():
				store["sac2_barre"] = true
			var target: Variant = saved.get("rangement")
			if target is Array and target.size() == 2 and str(target[0]) in ["bar", "grid", "sac"] and (target[1] is int or target[1] is float):
				store["rangement"] = [str(target[0]), int(target[1])]
	survival_kept = false
	creative_entry = {}
	var entry: Variant = data.get("creatif_entree") if data is Dictionary else null
	if entry is Dictionary:
		survival_kept = true
		for pair in [["grille", "grid"], ["barre", "bar"]]:
			var cells: Variant = entry.get(pair[0])
			creative_entry[pair[1]] = cells.map(func(cell: Variant) -> Dictionary: return _read(cell)) if cells is Array else []
	set_mode(mode)

# --- 0.0.8.41 (#210, demandes de l'utilisateur) : un sac en filet s'enlève avec ses objets et se pose au sol plein ; au
# sol, O + V l'ouvre (zone « sol », ses 4 cases), R le reprend. Ce qu'il contient est rangé à part (stored_bags, par
# numéro « sac_id » du sac) et enregistré avec le monde (objets.json) ; le sac pèse son poids plus son contenu.
static var stored_bags: Dictionary = {}
static var next_bag_id := 1
# Le sac ouvert au sol (à plat) ; vide : aucun.
var ground_bag: Dictionary = {}

static func bag_contents_weight(instance: Dictionary) -> float:
	var total := 0.0
	for value: Dictionary in stored_bags.get(int(instance.get("sac_id", -1)), []):
		total += stack_weight(value)
	return total

static func new_bag_id() -> int:
	while stored_bags.has(next_bag_id):
		next_bag_id += 1
	next_bag_id += 1
	return next_bag_id - 1

# Ouvre un sac posé au sol (à plat) : ses cases deviennent la zone « sol ». Rend le sac (avec son sac_id).
func open_ground_bag(value: Dictionary) -> Dictionary:
	var opened := value.duplicate(true)
	if not opened.has("sac_id"):
		opened.sac_id = new_bag_id()
	var slots: Array = stored_bags.get(int(opened.sac_id), [])
	var shown := []
	for index in range(BAG_SLOTS):
		shown.append(slots[index].duplicate(true) if index < slots.size() else {})
	ground_bag = opened
	_store().sol = shown
	changed.emit()
	return opened

# Referme le sac au sol : son contenu est rangé (rien s'il est vide).
func close_ground_bag() -> void:
	if ground_bag.is_empty():
		return
	var id := int(ground_bag.sac_id)
	var slots: Array = _store().get("sol", [])
	if slots.all(func(value): return value.is_empty()):
		stored_bags.erase(id)
	else:
		stored_bags[id] = slots.duplicate(true)
	_store().erase("sol")
	ground_bag = {}
	changed.emit()

func _ground_holds(index: int, id: String, weight: float, volume: float, instance: Dictionary = {}) -> String:
	if not bag_accepts(id, instance):
		return "mailles"
	var load := 0.0
	var space := 0.0
	for at in range(BAG_SLOTS):
		if at != index:
			load += stack_weight(_store().sol[at])
			space += stack_volume(_store().sol[at])
	if load + weight > bag_capacity(ground_bag) + 0.001:
		return "lourd"
	if space + volume > BAG_VOLUME + 0.0001:
		return "encombrant"
	return ""

static func valid_stored(data: Variant) -> Dictionary:
	var result := {}
	if not data is Dictionary:
		return result
	for key in data:
		if not str(key).is_valid_int() or not data[key] is Array:
			continue
		var slots := []
		for value in data[key]:
			slots.append(_read(value) if value is Dictionary and not value.is_empty() else {})
		result[int(str(key))] = slots
	return result

func _ground_load(except: int) -> float:
	var total := 0.0
	for at in range(BAG_SLOTS):
		if at != except:
			total += stack_weight(_store().get("sol", [])[at] if _store().has("sol") else {})
	return total


# 0.0.9.5 : dégâts d'une arme (épieu, gourdin ; épieu durci au feu) : world_animals.gd s'en sert, les détails les disent.
const DAMAGE_WEAPON := 10
const DAMAGE_HARD_SPEAR := 15
const Health = preload("res://scripts/player/health.gd")
const WorldRules = preload("res://scripts/world/rules.gd")
const Fire = preload("res://scripts/items/fire.gd")
const ReturnOrb = preload("res://scripts/items/return_orb.gd")

# 0.0.8.65 (demande de l'utilisateur) : ce qu'un morceau ajoute au feu (minutes de jeu) : le bois selon son poids
# (1 h pour 500 g), le bois mort (sec) un quart de plus, le bois pourri un peu moins de la moitié ; charbon 4 h ;
# écorce 15 min, écorce de pin 20 min. 0 : ne brûle pas.
# 0.0.9.58 : herbe arrachée, feuilles et sac cassé ne servaient à rien : ils nourrissent un peu le feu.
const FUEL_FIXED := {"charbon": 240.0, "ecorce": 15.0, "ecorce_pin": 20.0, "sac_casse": 10.0, "herbe_arrachee": 2.0, "feuilles": 1.0}
const FUEL_PER_GRAM := 60.0 / 500.0
const FUEL_DEAD := 1.25
const FUEL_ROTTEN := 0.6
const FUEL_LEAST := 5.0

static func fuel_minutes(value: Dictionary) -> float:
	var id: String = value.get("objet", "")
	if FUEL_FIXED.has(id):
		return FUEL_FIXED[id]
	if not id in ["branche", "tronc"]:
		return 0.0
	var minutes := instance_weight(id, value) * FUEL_PER_GRAM
	if int(value.get("pourrie", 0)) == 1:
		minutes *= FUEL_ROTTEN
	elif int(value.get("morte", 0)) == 1:
		minutes *= FUEL_DEAD
	return maxf(roundf(minutes), FUEL_LEAST)
# 0.0.8.44 : temps qu'il reste à brûler (minutes de jeu) : « 8 h 20 », « 35 min ».
static func burn_text(minutes: float) -> String:
	var left := maxi(ceili(minutes), 0)
	if left >= 60:
		return "%d h %02d" % [left / 60, left % 60]
	return "%d min" % left
