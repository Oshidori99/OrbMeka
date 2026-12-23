extends RefCounted
# 0.0.8.16 (#208, demande de l'utilisateur) : Carnet de route (O + C, ou le menu Échap). Écran : carnet_ui.gd.
# 0.0.8.19 (demande de l'utilisateur) : en arbre : des cases (une image, deux ou trois mots dessous) reliées par des
# lignes, à partir d'une case « Départ » au centre. Trois branches, chacune dans l'ordre où l'on doit faire les choses (la
# plus facile près du centre) : à gauche les commandes, en haut ce qu'on récupère, à droite ce qu'on fabrique ; plus c'est
# avancé, plus c'est loin du centre. En bas : rien pour l'instant. Un clic sur une case : tous ses détails.
# Les cases se cochent quand on les a faites (une fois, par monde : joueur.json « carnet ») : une action faite
# (world.notebook_mark), ou un objet qu'on a sur soi (Survie : « objets ») ; « Réinitialiser » efface tout.
# image : « menu:nom » (images des menus, menu_images.gd) ou « objet:id » (images des objets, item_icons.gd).
const Inventory = preload("res://scripts/items/inventory.gd")

signal changed(id: String)

const BRANCHES := ["gauche", "haut", "droite"]
const BRANCH_NAMES := {"gauche": "Commandes", "haut": "Récupérer", "droite": "Fabriquer"}

# Cases : id, nom court (sous la case), branche et rang (1 : près du centre), parent (case d'avant), décalage (embranchement,
# en cases : vers le haut si négatif, pour la branche de droite), touches, image, détails ; « objets » : avoir l'un d'eux sur soi la coche.
const NODES := [
	{"id": "depart", "nom": "Départ", "branche": "", "rang": 0, "parent": "", "image": "objet:orbe_retour", "touches": "O + C : ce carnet",
		"details": "Bienvenue ! Ce carnet montre tout ce qu'on peut faire, dans l'ordre, du plus facile au plus difficile :\n• à gauche, les commandes du jeu ;\n• en haut, ce qu'on récupère dans la nature ;\n• à droite, ce qu'on fabrique, jusqu'à la hache et la pioche.\nUn clic sur une case : ses détails. Les cases se cochent toutes seules quand c'est fait. On déplace la vue en glissant avec la souris ; la molette rapproche ou éloigne.\nL'ORBE DE RETOUR (Survie) : une dans une poche dès le début, une autre au sol près du départ. En main, clic droit maintenu 1 seconde : vous revenez au point de départ, et elle disparaît. Gardez-la pour sortir d'une grotte ou d'une crevasse."},
	# --- À gauche : les commandes ---
	{"id": "deplacer", "nom": "Se déplacer", "branche": "gauche", "rang": 1, "parent": "depart", "image": "objet:orbe_retour", "touches": "Z Q S D · Espace · souris",
		"details": "Z Q S D : marcher (← → : aller de côté). La souris : regarder. Espace : sauter ; en Créatif, deux fois de suite : voler (Espace monte, Y descend) ; encore deux fois : se poser.\nY : se baisser. Ctrl : courir (Maj sur le Web).\n↑ ou ↓ avec A : tout le déplacement plus ou moins vite ; avec Z : la marche ; avec Ctrl : la course. ⌫ avec la même touche : par défaut ; ⌫ deux fois : tout par défaut.\nO + M : la grande carte. M + R : un point de repère là où vous êtes (à renommer sur la carte). F2 : changer de vue (se voir de dos ou de face).\nToutes les touches se changent dans Paramètres → Contrôles."},
	{"id": "inventaire", "nom": "Inventaire", "branche": "gauche", "rang": 2, "parent": "deplacer", "image": "menu:poche", "touches": "O + I",
		"details": "O + I ouvre et ferme l'inventaire (Échap le ferme aussi).\nClic gauche : prendre ou poser (glisser : partager le tas entre les cases). Clic droit avec un objet tenu : en poser un (glisser : un par case) ; la main vide : prendre la moitié de la pile. Double clic : les objets pareils se rassemblent dans la case (jusqu'à 99). En Créatif, « Supprimer » (sous « Jeter ») fait disparaître l'objet tenu. « + » : les détails (et les variantes, en Créatif). D + T : détails de l'objet en main. Jeter au sol : la croix, hors de la fenêtre, ou J (Ctrl + J : tout le tas). S + E puis la molette (ou S + E sur une case de l'inventaire) : la case où vont les objets récupérés quand la case en main ne les prend pas, entourée en turquoise ; la croix à gauche de la barre : « automatique » (une place libre, n'importe où). S + H, la souris sur le 2e sac : il va dans la barre du bas à la place des poches (de nouveau : les poches reviennent) ; ce qui est dans la barre a un cadre orange.\nSurvie : deux mains : la droite porte les deux cases « main » (2,5 kg et 1,5 L chacune, 5 kg et 3 L à deux : plus lourd, il faut le couper), la gauche prend l'objet choisi (molette) ; et quatre poches (1 kg et 0,5 L en tout) ; avec un sac en filet, 4 cases de plus (7 à 10, environ 4,3 kg et 10 L).\nCréatif : tout est illimité, rangé par onglets ; les mêmes mains, poches et sacs qu'en Survie (sans limite de poids), plus une grille de 5 × 10 juste au-dessus ; clic droit sur un objet du haut : dans la première case libre ; D + E : supprimer le tas."},
	{"id": "actions", "nom": "Actions", "branche": "gauche", "rang": 3, "parent": "inventaire", "image": "menu:creuser", "touches": "B + T",
		"details": "B + T ouvre le menu des actions ; la molette choisit, T passe à l'autre ligne.\nClic gauche : Creuser / Casser (creuse, coupe le bois), Casser / Récupérer des objets (clic court : ramasser ; maintenu : récolter les fibres d'une plante ou d'une liane, comme R, et arracher l'herbe), Récupérer des matériaux (une poignée de terre, de sable… ; sur l'herbe : une motte de gazon), Casser / Arracher (la plante ou l'herbe arrachée reste au sol ; jamais un coup sur un animal, même sous lui), Frapper (à mains nues ou avec ce qu'on tient : seulement des coups sur les animaux, rien ne se casse).\nClic droit : Poser (la matière, la plante ou le gazon en main), Aplanir, Lisser, Manger.\nB + molette : taille du geste."},
	{"id": "fabrication", "nom": "Fabrication", "branche": "gauche", "rang": 4, "parent": "actions", "image": "menu:tresser", "touches": "O + F",
		"details": "O + F ouvre et ferme la fabrication. On choisit l'action, puis ses objets (mains et poches en Survie), qui viennent dans les deux mains :\n• Tresser : 3 fibres du même type, clic gauche maintenu : une ficelle.\n• Tailler : un caillou pour frapper et un silex ou un calcaire (taille 3 à 5) : un clic par coup ; une tête de hache, de pioche, ou un éclat tranchant.\n• Fendre : une branche (2 à 5 cm, 40 cm à 1 m) et un éclat, clic gauche maintenu : le bout est fendu.\n• Assembler : la branche fendue et une tête, un clic.\n• Ficeler : l'outil assemblé et 3 ficelles (ou une liane), clic gauche maintenu : un tour à la fois.\n• Tresser 3 ficelles : une cordelette ; Nouer : 4 cordelettes (ou 3 et une liane), clic gauche maintenu : un sac en filet.\nChaque outil a sa fiche de fabrication (« + » ou D + T, puis « Fiche de fabrication »)."},
	# 0.0.9.9 (#335) : le détecteur d'objets, sous la fabrication (coché quand on l'allume).
	{"id": "detecteur", "nom": "Détecteur", "branche": "gauche", "dessous": true, "parent": "fabrication", "image": "objet:branche", "touches": "O + D",
		"details": "Le détecteur d'objets aide à trouver le bon bâton ou la bonne pierre. Choisissez d'abord une fabrication dans O + F (par exemple Tailler → Épieu), puis O + D l'allume (encore O + D : il s'éteint). Dans O + F, sous un objet qui manque, la petite loupe « Trouver » allume le détecteur pour cet objet-là seulement (par exemple la longue branche droite de l'épieu).\nEn visant un bâton au sol, un rejet de noisetier ou une branche d'arbre (le bois qu'on aurait en la cassant), une petite coche verte : il convient ; une croix rouge : il ne convient pas, avec la raison (« trop court : 70 cm, il faut 90 cm »). Il juge aussi les cailloux et les fibres quand la fabrication en demande.\nEn haut à droite, sous le nom d'un bois visé : sa longueur, son épaisseur, sa souplesse, son âge et son état."},
	{"id": "manger", "nom": "Manger", "branche": "gauche", "rang": 5, "parent": "fabrication", "image": "menu:manger", "touches": "clic droit maintenu",
		"details": "Un fruit en main (pomme, noisette), clic droit maintenu : on le mange, la vie remonte. Une pomme rend 15 points, épluchée 20 ; une noisette avec sa coque fait perdre 2 points, décortiquée elle en rend 4 (O + F → Écorcer / Éplucher). Choisir « Manger » dans le menu des actions (B + T) pour que le clic droit ne pose rien."},
	{"id": "jeter", "nom": "Jeter", "branche": "gauche", "rang": 6, "parent": "manger", "image": "objet:caillou", "touches": "J · Ctrl + J",
		"details": "J : l'objet en main tombe au sol devant soi, un à la fois ; Ctrl + J : tout le tas. En Créatif, D + E le supprime (rien ne tombe)."},
	# --- En haut : récupérer ---
	{"id": "cailloux", "nom": "Cailloux", "branche": "haut", "rang": 1, "parent": "depart", "image": "objet:caillou_silex", "touches": "R · clic de la molette", "objets": ["caillou", "caillou_calcaire", "caillou_silex"],
		"details": "Ramasser des cailloux : R en visant un caillou au sol (ou le clic de la molette) ; il va dans la main choisie, sinon l'autre main ou une poche, s'il reste de la place.\nIl en faut un pour frapper, et un silex ou un calcaire (taille 3 à 5) à tailler."},
	{"id": "fibres", "nom": "Fibres", "branche": "haut", "rang": 2, "parent": "cailloux", "image": "objet:fibre_lin", "touches": "R maintenu sur une plante", "objets": ["fibre_ortie", "fibre_lin", "fibre_herbe"],
		"details": "R maintenu 2 secondes sur une ortie, du lin ou des herbes longues : 2 à 4 fibres (3 le plus souvent) ; la plante reste, coupée. Avec un éclat tranchant en main : deux fois plus vite.\nL'ortie pique : à mains nues, beaucoup ; avec un éclat, un peu.\nSur le tronc d'un tilleul à liane : un morceau de liane (3 par arbre)."},
	{"id": "branche", "nom": "Branche", "branche": "haut", "rang": 3, "parent": "fibres", "image": "objet:branche", "touches": "R · couper un arbre", "objets": ["branche"],
		"details": "Une branche pour le manche : 2 à 5 cm d'épaisseur, 40 cm à 1 m de long. On en trouve au sol (branches mortes : moins bon manche) ou on la coupe sur un arbre (clic gauche maintenu sur une branche)."},
	{"id": "recuperer", "nom": "Terre, sable", "branche": "haut", "rang": 4, "parent": "branche", "image": "menu:recuperer_materiaux", "touches": "R + I maintenus",
		"details": "R + I maintenus en visant le sol (ou le mode « Récupérer des matériaux » du clic gauche) : une poignée de terre, de sable, d'argile, de boue ou de gravier. Sur l'herbe : d'abord une motte de gazon.\nPoser (clic droit) utilise ce qu'on tient : une poignée par petit cube."},
	{"id": "planter", "nom": "Plantes", "branche": "haut", "rang": 5, "parent": "recuperer", "image": "objet:plante_lin", "touches": "clic gauche maintenu · clic droit",
		"details": "Une plante s'arrache entière (clic gauche maintenu, modes « Casser / Arracher » ou « Casser / Récupérer des objets ») et se replante avec le clic droit, dans la terre ou l'herbe. Coupée, une plante que vous avez replantée repousse après 10 minutes de jeu ; une plante sauvage ne repousse pas.\nUne motte de gazon posée sur la terre : l'herbe y repousse."},
	# 0.0.9.7 (#328) : la Ronronnelle (génération 35), plante préférée de Brioche.
	{"id": "ronronnelle", "nom": "Ronronnelle", "branche": "haut", "dessous": true, "parent": "planter", "image": "objet:ronronnelle", "touches": "R · clic gauche maintenu", "objets": ["ronronnelle"],
		"details": "La Ronronnelle pousse en petites touffes au bord des forêts de feuillus, au soleil, et elle est rare : ses boules dorées et rosées frémissent comme un ronron. Cueillez-la (R maintenu) ou arrachez-la (clic gauche maintenu) ; elle se replante (clic droit).\nC'est la plante préférée de Nekoshi : une touffe pousse toujours près de chez lui."},
	# 0.0.9.8 (#60) : Brioche, sous la Ronronnelle (cochée quand on l'a caressé).
	{"id": "brioche", "nom": "Nekoshi", "branche": "haut", "dessous": true, "parent": "ronronnelle", "image": "objet:animal_brioche", "touches": "clic droit (main vide) · Ronronnelle en main",
		"details": "Nekoshi, petit chat tout rond, vit dans chaque monde récent, à côté d'une touffe de Ronronnelle, au bord d'une forêt de feuillus. Il ne mange que la Ronronnelle.\nC'est lui qui décide si l'on peut s'approcher : selon sa confiance (la première rencontre compte beaucoup : approchez doucement, accroupi), son humeur du jour, et ce qu'on tient : avec de la Ronronnelle en main, il vient plus volontiers (clic droit : la lui donner).\nS'il vous accepte, il vient se frotter à vous ; clic droit, main vide : une caresse, il ronronne. Très en confiance, il vous suit un peu.\nNe le frappez pas : au premier coup il sursaute, au second il feule. Il n'est jamais blessé, mais il vous en voudra un moment.\nCaresses (clic droit, main vide) : il se dandine, s'étire ou se roule sur le côté ; l'écureuil aussi se laisse caresser. Une petite tape (clic gauche) sur un céleste : il râle. À la troisième, Nekoshi céleste arrive, avec sa couronne et son bâton, et vous frappe de son éclair (rien en Créatif).\nTrès grande confiance : toutes les 12 heures (au plus deux fois par vrai jour), une caresse lui fait offrir un cadeau : choisissez une sorte d'objet, puis combien (1 à 50).\nSon œuf (onglet Animaux du Créatif), aussi en Survie : clic droit, il dit où Nekoshi vit ; clic droit encore dans les 6 s : on y va (l'œuf est utilisé). Les autres animaux en œufs (1 kg chacun, ils s'empilent) : clic droit sur le sol, l'animal apparaît ; J : il est lâché."},
	# 0.0.9.10 (#329) : la pelote de fibres, sous Brioche.
	{"id": "pelote", "nom": "Pelote", "branche": "haut", "dessous": true, "parent": "brioche", "image": "objet:pelote", "touches": "O + F → Assembler → Pelote de fibres", "objets": ["pelote"],
		"details": "La pelote de fibres (O + F → Assembler → Pelote de fibres) : un bâton fin (1 à 3 cm, 40 cm à 1,2 m), 3 fibres du même type (la pelote) et une ficelle qui l'attache au bout du bâton.\nEn main, agitez-la devant Nekoshi, un écureuil ou un renard qui vous laisse approcher (bougez la souris, à moins de 3 m) : il joue, chacun à sa façon, et sa confiance monte (une fois par minute)."},
	# 0.0.9.34 (#380) : la balle de fibres, à côté de la pelote (cochée quand on l'a faite ou lancée).
	{"id": "balle", "nom": "Balle", "branche": "haut", "rang": 2, "decalage": 1, "parent": "pelote", "image": "objet:balle_fibres", "touches": "clic droit maintenu, puis relâché", "objets": ["balle_fibres"],
		"details": "La balle de fibres (O + F → Assembler → Balle de fibres) : 5 fibres du même type roulées en boule et une ficelle enroulée autour.\nEn main, clic droit : elle part ; maintenu, l'anneau se remplit et elle va plus loin (6 s : au plus loin). Elle rebondit et roule.\nNekoshi court après : il joue avec, ou vous la rapporte s'il vous aime bien. Les écureuils la tapotent et la font rouler ; les renards sautent dessus, et vous la ramènent s'ils ont très confiance. Un animal farouche n'ose venir que si elle tombe loin de vous. Jouer avec eux les apprivoise un peu (une fois par minute).\nR : la ramasser ; J : la poser par terre."},
	# 0.0.9.11 (#189) : pics et écureuils qui modifient le monde, sous la pelote (cochée en prenant une cachette).
	{"id": "cachette", "nom": "Cachettes", "branche": "haut", "dessous": true, "parent": "pelote", "image": "objet:animal_pic", "touches": "R (sur une cachette)",
		"details": "Les animaux changent le monde, lentement, même loin de vous.\nLe pic, céleste, vit accroché aux troncs des forêts de feuillus et des vergers : il frappe l'écorce par rafales (on l'entend de loin) et vole d'arbre en arbre. Chaque couple creuse sa loge dans le plus gros arbre de son territoire (trois jours de jeu) et y dort la nuit.\nL'écureuil fait son nid de feuilles et de brindilles dans un arbre (deux jours de jeu), ou s'installe dans une loge de pic toute proche. Il cache des noisettes : une cachette par jour, un petit monticule de terre remuée près de chez lui (dans le tronc, s'il vit dans une loge). R sur une cachette : ses noisettes.\nUn arbre coupé : la loge ou le nid est perdu, le travail recommence ailleurs."},
	# 0.0.9.19 (#354) : la fiche d'un animal, sous les cachettes (cochée en l'ouvrant).
	{"id": "fiche_animal", "nom": "Fiche d'animal", "branche": "haut", "dessous": true, "parent": "cachette", "image": "objet:animal_ecureuil", "touches": "O + A (en visant un animal)",
		"details": "Visez un animal (jusqu'à 25 m) et faites O + A : sa fiche s'ouvre à droite de l'écran (encore O + A : fermée ; elle se ferme seule s'il s'en va).\nSon portrait, sa famille (céleste, neutre ou hostile), jeune ou adulte, sa vie, et sa confiance en vous, avec pourquoi : caresses, repas donnés (et quoi), jeux, coups reçus, peur, combien de fois, et ce que chaque chose a changé (+ en vert, - en rouge). Puis ce qu'il aime manger, et où il vit (nid, loge, terrier…), à combien de mètres et dans quelle direction.\nUn neutre (renard, sphère…) n'attaque jamais le premier, mais frappé, il riposte : la sphère prend de l'élan et vise là où vous allez : changez de direction pour l'éviter.\nChaque animal garde ses souvenirs dans la sauvegarde du monde."},
	# 0.0.9.29 (#377), 0.0.9.40 (#391) : les boussoles des animaux, sous la fiche (cochées en en prenant une).
	{"id": "detecteur_animaux", "nom": "Boussoles des animaux", "branche": "haut", "dessous": true, "parent": "fiche_animal", "image": "objet:detecteur_animaux", "touches": "Tab : tous, ou un animal · clic droit : la liste", "objets": ["detecteur_animaux", "boussole_ecureuil", "boussole_pic", "boussole_renard", "boussole_brioche", "boussole_sphere", "boussole_piranha", "boussole_rat_demon"],
		"details": "Une boussole de bois et d'ambre, au bout de l'onglet Animaux du Créatif, après les œufs.\nEn main, elle s'affiche en haut de l'écran : une aiguille pour chaque animal, son image au bout. Dessous, la distance en mètres de celui entouré d'ambre.\nAvec la patte au centre, elle les montre tous, le plus proche devant. Tab : un animal, puis le suivant, aussitôt ; les autres restent visibles, mais celui que vous avez choisi passe devant. Après le dernier, on revient à tous. Clic droit : la liste reste ouverte (molette ou Tab ; un clic la ferme). En gris : absent de ce monde.\nDans son « + » : une boussole pour chaque animal, qui ne montre que lui."},
	# --- À droite : fabriquer ---
	{"id": "tresser", "nom": "Ficelle", "branche": "droite", "rang": 1, "parent": "depart", "image": "menu:tresser", "touches": "O + F → Tresser", "objets": ["ficelle_ortie", "ficelle_lin", "ficelle_herbe"],
		"details": "Tresser une ficelle : 3 fibres du même type (O + F → Tresser, clic gauche maintenu). Les fibres de lin donnent la ficelle la plus solide. Tresser des fibres d'ortie pique un peu."},
	{"id": "eclat", "nom": "Éclat", "branche": "droite", "rang": 2, "parent": "tresser", "image": "menu:tailler", "touches": "O + F → Tailler", "objets": ["eclat_silex", "eclat_calcaire"],
		"details": "Tailler un éclat tranchant : un caillou pour frapper dans une main, un silex ou un calcaire dans l'autre (O + F → Tailler, un clic par coup).\nAvec l'éclat en main, on récolte les fibres DEUX FOIS PLUS VITE (1 s au lieu de 2 s) et l'ortie pique moins : à faire avant les cordelettes du sac. Il sert aussi à fendre une branche.
Il s'use (Survie) : un usage pour chaque branche fendue, écorce enlevée, ficelle tressée ou plante et liane récoltées avec lui ; le silex tient 40 usages, le calcaire 20. Usé, il s'émousse et ne coupe plus."},
		# 0.0.8.21 (#207, demandes de l'utilisateur) : l'éclat (récolte plus rapide), puis la cordelette, puis le sac en filet.
		{"id": "cordelette", "nom": "Cordelette", "branche": "droite", "dessous": true, "parent": "eclat", "image": "objet:cordelette_lin", "touches": "O + F → Tresser", "objets": ["cordelette_ortie", "cordelette_lin", "cordelette_herbe"],
			"details": "Une cordelette : 3 ficelles du même type tressées ensemble (O + F → Tresser, clic gauche maintenu) ; plus épaisse et solide qu'une ficelle. Il en faut 4 pour un sac en filet, soit 12 ficelles (36 fibres) : récoltez avec un éclat tranchant en main, c'est deux fois plus rapide."},
		{"id": "sac", "nom": "Sac en filet", "branche": "droite", "dessous": true, "parent": "cordelette", "image": "objet:sac_filet", "touches": "O + F → Nouer", "objets": ["sac_filet"],
			"details": "Nouer un sac en filet (O + F → Nouer) : 3 cordelettes du même type pour les mailles, 1 cordelette ou 1 liane pour la bretelle ; clic gauche maintenu, une rangée de mailles à la fois (6 à 10 : plus il y en a, plus les mailles sont serrées).\nIl va sur l'épaule : ses 4 cases sont les cases 7 à 10 de la barre ; il porte environ 4,3 kg (lin et 10 rangées : 5 kg) et 10 L. On se sert d'un objet du sac directement, même la main pleine.\nUn deuxième sac : ses 4 cases sont dans l'inventaire (O + I), au-dessus des mains. Les poignées de terre, de sable… et les fibres passent entre les mailles. Un sac s'enlève dans l'inventaire (Équipement), même plein.\nUSURE : porté, un sac s'use selon son remplissage (presque vide : pas d'usure ; jusqu'à la moitié : environ 100 minutes ; plus plein : environ 50 minutes ; barre verte à rouge). Usé jusqu'au bout, il devient un « Sac cassé » et son contenu tombe au sol (rien n'est perdu)."},
	# 0.0.8.41 (#210, demande de l'utilisateur) : le sac posé au sol avec ses objets.
		{"id": "sac_sol", "nom": "Sac au sol", "branche": "droite", "dessous": true, "parent": "sac", "image": "objet:sac_filet", "touches": "J · O + V · R",
			"details": "Un sac en filet s'enlève même plein (cliquer sur sa place dans l'inventaire) et se pose au sol avec ses objets (J, ou lâché hors de la fenêtre). En le visant : O + V l'ouvre (ses 4 cases en haut de l'inventaire), R le reprend (il pèse son poids et celui de son contenu). Reposé sur l'épaule, il retrouve ses objets."},
	{"id": "tete", "nom": "Tête taillée", "branche": "droite", "rang": 3, "parent": "eclat", "image": "objet:tete_hache", "touches": "O + F → Tailler", "objets": ["tete_hache", "tete_pioche"],
		"details": "Tailler une tête de hache ou de pioche (O + F → Tailler) : plus la pierre est grande (taille 5), meilleure est la tête ; le silex est le plus dur."},
	{"id": "fendre", "nom": "Fendre", "branche": "droite", "rang": 4, "parent": "tete", "image": "menu:fendre", "touches": "O + F → Fendre", "objets": ["branche_fendue"],
		"details": "Fendre le bout de la branche avec l'éclat (O + F → Fendre, clic gauche maintenu) : la fente recevra la tête.
Une branche fine (1 à 2,5 cm, 15 à 40 cm) fendue devient une navette (sa case, juste en dessous)."},
		# 0.0.8.36 (demande de l'utilisateur) : la navette, sa propre case, sous Fendre.
		{"id": "navette", "nom": "Navette", "branche": "droite", "dessous": true, "parent": "fendre", "image": "objet:navette", "touches": "O + F → Fendre", "objets": ["navette"],
			"details": "Une navette : une branche fine (1 à 2,5 cm d'épaisseur, 15 à 40 cm de long) fendue au bout (O + F → Fendre, avec un éclat). La ficelle s'enroule dessus. Elle s'use (Survie) d'un tour à chaque tour de ficelage et se casse après 48 tours.
Choisie pour Ficeler (dans la barre : mains, poches ou sac), on ficelle deux fois plus vite. Elle s'use un peu à chaque outil ficelé."},
	{"id": "assembler", "nom": "Assembler", "branche": "droite", "rang": 5, "parent": "fendre", "image": "menu:assembler", "touches": "O + F → Assembler", "objets": ["hache_a_ficeler", "pioche_a_ficeler"],
		"details": "Assembler : la tête dans la fente de la branche (O + F → Assembler, un clic). L'outil est à ficeler."},
	{"id": "hache", "nom": "Hache", "branche": "droite", "rang": 6, "decalage": -0.7, "parent": "assembler", "image": "menu:ficeler", "touches": "O + F → Ficeler", "objets": ["hache_pierre"],
		"details": "Ficeler une hache : 3 ficelles (ou une liane), clic gauche maintenu, un tour à la fois (8 tours : le plus solide). La hache coupe le bois 3 fois plus vite et abat les arbres jusqu'à 80 cm d'épaisseur (au-delà de 40 cm, c'est plus long et elle s'use plus ; les plus gros arbres restent trop gros)."},
	{"id": "pioche", "nom": "Pioche", "branche": "droite", "rang": 6, "decalage": 0.7, "parent": "assembler", "image": "objet:pioche_pierre", "touches": "O + F → Ficeler", "objets": ["pioche_pierre"],
		"details": "Ficeler une pioche, comme la hache. La pioche casse la pierre 4 fois plus vite et creuse la terre 2 fois plus vite. La pierre cassée donne sa matière (une poignée de pierre, de calcaire, de pierre sombre ou de silex, à reposer comme la terre), et parfois un éclat."},
	# 0.0.8.44 (#214, #209) : écorce, feu de camp, archet à feu, allumer le feu, torches. Images provisoires.
	{"id": "ecorce", "nom": "Écorce", "branche": "haut", "rang": 4, "decalage": 1.0, "parent": "branche", "image": "objet:ecorce_pin", "touches": "O + F → Écorcer · B + T sur un pin", "objets": ["ecorce", "ecorce_pin"],
		"details": "De l'écorce : en écorçant un bâton ou une bûche (O + F → Écorcer, avec un éclat), ou sur un pin debout : menu des actions (B + T) → « Récupérer des matériaux », clic gauche maintenu sur le tronc avec une hache (3 s) ou un éclat (6 s).\nL'écorce de pin est résineuse : elle fait la torche forte. Toute écorce sert aussi d'amadou pour le feu."},
	{"id": "feu_monte", "nom": "Feu de camp", "branche": "droite", "rang": 3, "decalage": -1.0, "parent": "eclat", "image": "objet:feu_camp", "touches": "O + F → Monter un feu", "objets": ["feu_camp"],
		"details": "Monter un feu (O + F → Monter un feu) : 4 cailloux, un bâton ou une bûche, et de l'amadou (3 fibres ou un morceau d'écorce). Posez-le au sol (clic droit). Il a 2 heures de bois.
NOURRIR LE FEU : un bâton, une bûche ou du charbon en main, visez le feu et faites un clic droit : il le brûle (le bois selon son poids : 1 h pour 500 g, un peu plus s'il est mort et sec, moins s'il est pourri ; du charbon +4 h : filons noirs dans la pierre, dès 5 m sous l'herbe et dans les grottes ; de l'herbe, des feuilles : 1 à 2 min ; 24 h au plus ; « Au feu » dans ses détails). Une heure de feu = une minute réelle. Ramassé (R), il s'éteint."},
	{"id": "archet", "nom": "Archet à feu", "branche": "droite", "rang": 3, "decalage": -2.0, "parent": "feu_monte", "image": "objet:archet", "touches": "O + F → Assembler → Archet à feu", "objets": ["archet"],
		"details": "L'archet à feu (O + F → Assembler → Archet à feu) : une branche fine (1 à 3 cm, 40 cm à 1,2 m) et une cordelette. On enroule sa corde autour d'un bâton qu'on fait tourner vite sur une planchette : le frottement fait une braise."},
	{"id": "feu", "nom": "Allumer le feu", "branche": "droite", "rang": 3, "decalage": -3.0, "parent": "archet", "image": "objet:feu_camp", "touches": "clic droit maintenu (archet en main)",
		"details": "L'archet à feu en main, visez le feu de camp posé et maintenez le clic droit 3,5 s : le feu prend (tout de suite en Créatif). Il éclaire autour de lui (14 m, plus qu'une torche simple) et s'éteint quand il n'a plus rien à brûler (nourrissez-le et rallumez-le).
Allumé, il tient les rats démons à 4 m : ils attendent autour et reviennent dès qu'il s'éteint. Une torche ne les éloigne pas. Debout dans le feu, on se brûle."},
	{"id": "torche", "nom": "Torche", "branche": "droite", "rang": 3, "decalage": -4.0, "parent": "feu", "image": "objet:torche", "touches": "O + F → Assembler → Torche · clic droit sur le feu", "objets": ["torche", "torche_forte"],
		"details": "Une torche (O + F → Assembler → Torche) : un bâton (2 à 5 cm, 30 cm à 1,2 m) et 3 fibres du même type pour la mèche. Allumez-la à un feu de camp allumé : visez-le, torche en main, clic droit maintenu 1 s.\nTorche : 10 minutes de lumière (8 m). Torche forte (avec de l'écorce de pin en plus) : 2 fois plus de lumière et 2 fois plus loin (16 m), mais 5 minutes. En temps réel, quelle que soit la durée de la journée. Finie, elle devient un bâton brûlé.
Posée (clic droit) sur la terre, l'herbe ou le sable, elle se plante debout et éclaire autour d'elle ; un clic court ou R la reprend, allumée. Sa flamme brûle un peu si on marche dessus. Elle éclaire aussi dans l'autre main."},
	# 0.0.8.40 (demandes de l'utilisateur : toutes les actions qu'on peut faire, dans le carnet) : Défeuiller, Détresser,
	# Écorcer, Refaire le lien, Défaire un outil. Images provisoires (celles de Blender viendront plus tard).
	{"id": "defeuiller", "nom": "Défeuiller", "branche": "haut", "rang": 3, "decalage": 1.0, "parent": "fibres", "image": "objet:feuilles", "touches": "R sur une branche couchée",
		"details": "Défeuiller : R sur une branche, une tige ou un arbre couché fait tomber ses feuilles en tas (à ramasser avec R) ; R encore : son bois au sol, des bâtons et des bûches à leur vraie taille.\nUne petite branche feuillue coupée donne aussi un bâton, ses feuilles à part."},
	{"id": "detresser", "nom": "Détresser", "branche": "droite", "dessous": true, "parent": "tresser", "image": "menu:tresser", "touches": "O + F → Détresser",
		"details": "Détresser (O + F → Détresser, clic gauche maintenu 2 s) : une ficelle redonne ses 3 fibres, une cordelette ses 3 ficelles. Utile si on s'est trompé de type."},
	{"id": "ecorcer", "nom": "Écorcer / Éplucher", "branche": "droite", "dessous": true, "parent": "navette", "image": "menu:ecorcer", "touches": "O + F → Écorcer / Éplucher",
		"details": "Écorcer un bâton ou une bûche (O + F → Écorcer / Éplucher, avec un éclat tranchant, clic gauche maintenu 2 s) : une écorce part, le bois est plus léger. Un bâton (moins de 4 cm) s'écorce en 1 fois, une petite bûche en 2, une moyenne (10 à 20 cm) en 3, une grosse (20 cm et plus) en 5 ; son nom dit « en partie écorcé » ou « écorcé », la barre brune de son image montre l'écorce qui reste."},
	# 0.0.8.65 (demande de l'utilisateur) : éplucher les fruits, sous Écorcer.
	{"id": "eplucher", "nom": "Éplucher", "branche": "droite", "dessous": true, "parent": "ecorcer", "image": "objet:pomme_epluchee", "touches": "O + F → Écorcer / Éplucher", "objets": ["noisette_decortiquee", "pomme_epluchee", "coquilles_noisette", "epluchures_pomme"],
		"details": "Décortiquer une noisette avec un caillou dans l'autre main (1 s) : une noisette décortiquée (+4 de vie, au lieu de -2 avec sa coque) et ses coquilles.
Éplucher une pomme avec un éclat tranchant (2 s) : une pomme épluchée (+20 de vie au lieu de 15) et ses épluchures.
Les coquilles et les épluchures ne servent pas encore : jetez-les (J) ou posez-les."},
	{"id": "relier", "nom": "Refaire le lien", "branche": "droite", "rang": 7, "decalage": -0.7, "parent": "hache", "image": "menu:ficeler", "touches": "O + F → Refaire le lien",
		"details": "Refaire le lien d'une hache ou d'une pioche usée (O + F → Refaire le lien) : 3 ficelles du même type ou une liane, clic gauche maintenu 3 s. L'outil retrouve une bonne part de ses coups (la tête et le manche s'usent quand même)."},
	{"id": "defaire", "nom": "Défaire un outil", "branche": "droite", "rang": 7, "decalage": 0.7, "parent": "pioche", "image": "menu:assembler", "touches": "O + F → Défaire un outil",
		"details": "Défaire une hache ou une pioche (O + F → Défaire un outil, un clic) : on récupère la tête, le manche (branche fendue) et une ficelle usée (rien pour une liane)."},
	# 0.0.8.83 (demande de l'utilisateur : les premières armes) : épieu, durcir au feu, gourdin ; à côté du feu de camp.
	{"id": "epieu", "nom": "Épieu", "branche": "droite", "rang": 4, "decalage": -1.0, "parent": "feu_monte", "image": "objet:epieu", "touches": "O + F → Tailler → Épieu · clic gauche", "objets": ["epieu"],
		"details": "Tailler un épieu (O + F → Tailler → Épieu) : une branche droite (2 à 4,5 cm d'épaisseur, 90 cm à 2,5 m) et un éclat tranchant, clic gauche maintenu 4 s ; l'éclat taille la pointe en facettes (il perd 2 usages).\nOù trouver la branche : le plus simple, un rejet de noisetier (les tiges droites au pied des noisetiers : clic gauche maintenu pour le casser) ; prenez un des plus longs et des plus épais, il y en a un à peu près dans un noisetier sur deux. Sinon, une branche d'arbre : cassez-la (clic gauche maintenu sur la branche), puis R : ses feuilles tombent en tas ; R encore : le bâton vient en main (mains pleines : il reste au sol, sous les feuilles) ; trop long, recoupez-le au sol à la bonne longueur (clic gauche maintenu). O + D (détecteur) dit s'il convient.
En main, clic gauche : un coup d'estoc (10 de dégâts ; durci au feu : 15). Il se porte en main ou se range comme un long bâton."},
	{"id": "durcir", "nom": "Durcir au feu", "branche": "droite", "rang": 5, "decalage": -1.0, "parent": "epieu", "image": "menu:epieu_durci", "touches": "clic droit maintenu sur le feu (épieu en main)",
		"details": "L'épieu en main, visez un feu de camp allumé et maintenez le clic droit 5 s : la pointe sèche et noircit au-dessus des braises. Un épieu durci au feu frappe plus fort (15 au lieu de 10) et dure deux fois plus longtemps."},
	{"id": "gourdin", "nom": "Gourdin", "branche": "droite", "rang": 4, "decalage": -2.0, "parent": "epieu", "image": "objet:gourdin", "touches": "O + F → Tailler → Gourdin · clic gauche", "objets": ["gourdin"],
		"details": "Faire un gourdin (O + F → Tailler → Gourdin) : une branche épaisse ou une petite bûche (4 à 10 cm, 40 cm à 1 m) et un éclat tranchant, clic gauche maintenu 3 s : l'éclat écorce la poignée (il perd 1 usage).
En main, clic gauche : un grand coup par-dessus l'épaule (10 de dégâts ; à mains nues : 5)."},
	# 0.0.8.84 (demande de l'utilisateur) : lancer l'épieu.
	{"id": "lancer", "nom": "Lancer l'épieu", "branche": "droite", "rang": 5, "decalage": -2.0, "parent": "epieu", "image": "objet:epieu", "touches": "clic droit maintenu puis relâché (épieu en main)",
		"details": "L'épieu en main (mode Poser), maintenez le clic droit : le bras prend son élan (1 s pour la pleine force) ; relâchez : il part. Il retombe avec la gravité et se plante dans la terre, le sable, l'herbe ou un tronc debout ; sur la pierre, ou s'il arrive trop à plat, il tombe. Reprenez-le avec R.
Chaque lancer l'use d'un usage (30, 60 s'il est durci au feu) ; usé, sa pointe casse et il reste une branche. Un clic court le pose, comme avant."},
	# 0.0.9.6 (#326) : les viandes des premiers hostiles, et les cuire au feu (sous Lancer l'épieu).
	{"id": "viande", "nom": "Viandes", "branche": "droite", "dessous": true, "parent": "lancer", "image": "objet:viande_rat_demon", "touches": "clic gauche (frapper) · R", "objets": ["viande_rat_demon", "filet_piranha"],
		"details": "Les rats démons (pinèdes et abords des grottes, surtout la nuit) et les piranhas (certains lacs) attaquent. Battus, ils laissent leur viande : un morceau de viande de rat démon au sol, un filet de piranha qui remonte et flotte. Ramassez-la (R).
Crue, elle redonne 25 de vie ; cuite au feu, 40."},
	{"id": "cuire", "nom": "Cuire au feu", "branche": "droite", "dessous": true, "parent": "viande", "image": "objet:viande_rat_demon_cuite", "touches": "clic droit maintenu sur le feu (viande en main)", "objets": ["viande_rat_demon_cuite", "filet_piranha_cuit"],
		"details": "La viande crue en main, visez un feu de camp allumé et maintenez le clic droit 6 s : un morceau cuit (40 de vie au lieu de 25). Maintenez encore pour cuire le suivant."},
]

var done: Dictionary = {}

static func node(id: String) -> Dictionary:
	for entry: Dictionary in NODES:
		if entry.id == id:
			return entry
	return {}

static func name_of(id: String) -> String:
	var entry := node(id)
	return entry.nom if not entry.is_empty() else id

# Place d'une case, en cases depuis le centre : x vers la droite, y vers le bas (la branche du haut monte).
# 0.0.8.36 (demande de l'utilisateur) : « dessous » : une suite d'une case, pile en dessous d'elle, dans la même colonne
# (Éclat → Cordelette → Sac en filet, Fendre → Navette).
static func place_of(entry: Dictionary) -> Vector2:
	if entry.get("dessous", false):
		return place_of(node(str(entry.get("parent", "")))) + Vector2(0.0, 1.0)
	return _own_place(entry)

static func _own_place(entry: Dictionary) -> Vector2:
	var rank := float(entry.get("rang", 0))
	var side := float(entry.get("decalage", 0.0))
	match entry.get("branche", ""):
		"gauche":
			return Vector2(-rank, side)
		"droite":
			return Vector2(rank, side)
		"bas":
			return Vector2(side, rank)
		"haut":
			return Vector2(side, -rank)
	return Vector2.ZERO

# Coche une case ; vrai si c'est nouveau. La case « Départ » est toujours faite.
func mark(id: String) -> bool:
	if done.has(id) or node(id).is_empty() or id == "depart":
		return false
	done[id] = true
	changed.emit(id)
	return true

func is_done(id: String) -> bool:
	return id == "depart" or done.has(id)

# Une case qu'on peut faire maintenant : celle d'avant est faite.
func is_open(id: String) -> bool:
	var entry := node(id)
	return entry.is_empty() or str(entry.get("parent", "")).is_empty() or is_done(entry.parent)

func reset() -> void:
	done.clear()
	changed.emit("")

func to_array() -> Array:
	return done.keys()

func from_array(saved: Variant) -> void:
	done.clear()
	if saved is Array:
		for id in saved:
			if not node(str(id)).is_empty() and str(id) != "depart":
				done[str(id)] = true

# Cases cochées par ce qu'on a sur soi (Survie : mains et poches). Rend les cases nouvellement cochées.
func check_inventory(inventory: Inventory) -> Array:
	var have := {}
	# 0.0.8.21 (#207) : un sac porté sur l'épaule compte.
	if inventory.bag_worn(0) or inventory.bag_worn(1):
		have[Inventory.BAG_ID] = true
	for place in _places(inventory):
		var there: Dictionary = inventory.item(place[0], place[1])
		if there.is_empty():
			continue
		have[str(there.get("objet", ""))] = true
		if there.get("objet") == "branche":
			for unit in Inventory.units(there):
				if int(unit.get("fendue", 0)) == 1:
					have["branche_fendue"] = true
	var fresh := []
	for entry: Dictionary in NODES:
		if not done.has(entry.id) and entry.get("objets", []).any(func(id): return have.has(id)):
			mark(entry.id)
			fresh.append(entry.id)
	return fresh

static func _places(inventory: Inventory) -> Array:
	if inventory.mode == Inventory.SURVIVAL:
		return inventory.carried_places()
	return inventory.bar_slots().map(func(index): return ["bar", index])
