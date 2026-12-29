extends RefCounted
# 0.0.8.16 (#208, demande de l'utilisateur) : Carnet de route (C, ou le menu Échap). Écran : carnet_ui.gd.
# 0.1.1.1 (#272, demande de l'utilisateur) : en onglets (TABS) : Fabrication, Commandes, Récupérer, Animaux. Les trois
# premiers sont chacun un petit arbre qui se lit de gauche à droite depuis « Départ », à-côtés dessous : une case (une image, deux ou trois
# mots dessous) puis ses suites, dans l'ordre où l'on doit faire les choses ; les places sont calculées (place_of), aucune
# à donner. L'onglet Animaux est une page à part (carnet_animaux.gd). Un clic sur une case : ses détails, courts : ce que
# le jeu montre déjà (quels objets pour fabriquer quoi) n'y est pas répété.
# Les cases se cochent quand on les a faites (une fois, par monde : joueur.json « carnet ») : une action faite
# (world.notebook_mark), ou un objet qu'on a sur soi (Survie : « objets ») ; « Réinitialiser » efface tout.
# image : « menu:nom » (images des menus, menu_images.gd) ou « objet:id » (images des objets, item_icons.gd).
const Inventory = preload("res://scripts/items/inventory.gd")

signal changed(id: String)

# 0.1.2.5 (#433, demande de l'utilisateur) : la tête de la branche « Créatif et développeur » (onglet Commandes). Elle se coche avec la première
# case qui en dépend, en ouvrant le carnet en Créatif, ou avec le panneau de commandes quand tous ses réglages sont ouverts.
const CREATIVE_HEAD := "creatif"

# Onglets : id, nom, image. Le premier s'ouvre d'abord (choix de l'utilisateur).
const ANIMALS_TAB := "animaux"
const TABS := [
	{"id": "fabrication", "nom": "Fabrication", "image": "menu:tailler"},
	{"id": "commandes", "nom": "Commandes", "image": "menu:creuser"},
	{"id": "recuperer", "nom": "Récupérer", "image": "menu:recuperer_materiaux"},
	{"id": ANIMALS_TAB, "nom": "Animaux", "image": "objet:animal_renard"},
]

# Cases : id, nom court (sous la case), onglet, parent (case d'avant), touches, image, détails ; « objets » : avoir l'un
# d'eux sur soi la coche. L'ordre des suites d'une même case : la première à sa droite, les autres sous elle
# (« dessous » : elle aussi sous elle ; « plus_bas » : autant de lignes laissées à d'autres cases, son trait, gris, passe tout droit derrière elles). « apres » : la case à faire avant, si ce n'est pas « parent ».
# « au_choix » : jamais « À faire maintenant » ; « petit » : la taille du nom, s'il a un mot large (sinon 14, ou 12).
const NODES := [
	{"id": "depart", "nom": "Départ", "onglet": "", "parent": "", "image": "objet:orbe_retour", "touches": "C : ce carnet",
		"details": "De gauche à droite : du plus facile au plus difficile. Un clic sur une case : ses détails ; elle se coche toute seule quand c'est fait.\n\nL'ORBE DE RETOUR (Survie) : une dans une poche dès le début. En main, clic droit maintenu : retour au point de départ, et elle disparaît. Gardez-la pour sortir d'une grotte."},
	# --- Fabrication ---
	{"id": "tresser", "nom": "Ficelle", "onglet": "fabrication", "parent": "depart", "image": "menu:tresser", "touches": "F → Tresser", "objets": ["ficelle_ortie", "ficelle_lin", "ficelle_herbe"],
		"details": "Pour toute la fabrication : F, choisir l'action et ses objets, puis garder le clic gauche appuyé (Tailler et Assembler : des clics).\n\nLe lin donne la ficelle la plus solide. L'ortie pique un peu."},
	{"id": "eclat", "nom": "Tailler", "onglet": "fabrication", "parent": "tresser", "image": "menu:tailler", "touches": "F → Tailler", "objets": ["eclat_silex", "eclat_calcaire"],
		"details": "Tailler la pierre donne un éclat tranchant. Avec lui, on travaille aussi le bois : gourdin, épieu, écorcer, fendre.\nEn main, on récolte les fibres PLUS VITE, surtout en silex, et l'ortie pique moins.\nIl s'use : 40 usages en silex, 20 en calcaire."},
	{"id": "tete", "nom": "Tête taillée", "onglet": "fabrication", "parent": "eclat", "image": "objet:tete_hache", "touches": "F → Tailler", "objets": ["tete_hache", "tete_pioche"],
		"details": "Plus la pierre est grande (taille 5 au mieux), meilleure est la tête. Le silex est le plus dur."},
	{"id": "fendre", "nom": "Fendre", "onglet": "fabrication", "parent": "tete", "image": "menu:fendre", "touches": "F → Fendre", "objets": ["branche_fendue"],
		"details": "Le bout fendu d'une branche reçoit la tête. Une branche fine donne une navette."},
	{"id": "assembler", "nom": "Assembler", "onglet": "fabrication", "parent": "fendre", "image": "menu:assembler", "touches": "F → Assembler", "objets": ["hache_a_ficeler", "pioche_a_ficeler"],
		"details": "La tête dans la fente. Il reste à ficeler."},
	{"id": "hache", "nom": "Hache", "onglet": "fabrication", "parent": "assembler", "dessous": true, "image": "menu:ficeler", "touches": "F → Ficeler", "objets": ["hache_pierre"],
		"details": "Coupe le bois 3 fois plus vite et abat les arbres jusqu'à 80 cm d'épaisseur.\n8 tours de ficelle : le plus solide."},
	{"id": "relier", "nom": "Refaire le lien", "onglet": "fabrication", "parent": "hache", "dessous": true, "image": "menu:relier", "touches": "F → Refaire le lien",
		"details": "Une hache ou une pioche usée retrouve une bonne part de ses coups. Une seule fois par outil."},
	{"id": "feu", "nom": "Allumer le feu", "onglet": "fabrication", "parent": "assembler", "apres": "archet", "image": "menu:feu", "touches": "archet en main : clic droit maintenu",
		"details": "Visez le feu de camp posé. Il éclaire à 14 m.\nIl tient les rats démons à 4 m tant qu'il brûle (pas une torche). Debout dedans, on se brûle."},
	{"id": "torche", "nom": "Torche", "onglet": "fabrication", "parent": "feu", "image": "objet:torche", "touches": "F → Assembler → Torche", "objets": ["torche", "torche_forte"],
		"details": "L'allumer : en main, clic droit maintenu sur un feu allumé.\nTorche : 10 min, 8 m. Torche forte (avec de l'écorce de pin) : 5 min, 16 m.\nClic droit sur le sol : elle se plante ; R : la reprendre, allumée. Sa flamme brûle un peu."},
	{"id": "cuire", "nom": "Cuire au feu", "onglet": "fabrication", "parent": "torche", "apres": "feu", "image": "objet:viande_rat_demon_cuite", "touches": "viande en main : clic droit maintenu", "objets": ["viande_rat_demon_cuite", "filet_piranha_cuit"],
		"details": "Sur un feu allumé, morceau par morceau : 40 de vie au lieu de 25."},
	{"id": "durcir", "nom": "Durcir au feu", "onglet": "fabrication", "parent": "cuire", "apres": "feu", "image": "menu:epieu_durci", "touches": "épieu en main : clic droit maintenu",
		"details": "Sur un feu allumé : 15 de dégâts au lieu de 10, et il dure deux fois plus longtemps."},
	{"id": "pioche", "nom": "Pioche", "onglet": "fabrication", "parent": "assembler", "image": "objet:pioche_pierre", "touches": "F → Ficeler", "objets": ["pioche_pierre"],
		"details": "Casse la pierre 4 fois plus vite, creuse la terre 2 fois plus vite.\nLa pierre cassée se garde et se repose ; parfois, un éclat en plus."},
	{"id": "defaire", "nom": "Défaire un outil", "onglet": "fabrication", "parent": "pioche", "dessous": true, "image": "menu:defaire", "touches": "F → Défaire un outil",
		"details": "Rend la tête, le manche et une ficelle usée (rien pour une liane). La tête garde son usure."},
	{"id": "navette", "nom": "Navette", "onglet": "fabrication", "parent": "fendre", "image": "objet:navette", "touches": "F → Fendre", "objets": ["navette"],
		"details": "Choisie pour Ficeler : plus vite. Elle casse après 48 tours."},
	{"id": "gourdin", "nom": "Gourdin", "onglet": "fabrication", "parent": "eclat", "plus_bas": 1, "image": "objet:gourdin", "touches": "F → Tailler → Gourdin · clic gauche", "objets": ["gourdin"],
		"details": "10 de dégâts (à mains nues : 5)."},
	{"id": "feu_monte", "nom": "Feu de camp", "onglet": "fabrication", "parent": "eclat", "image": "objet:feu_camp", "touches": "F → Monter un feu", "objets": ["feu_camp"],
		"details": "Posez-le au sol (clic droit). Il a 2 heures de bois ; une heure de feu = une minute réelle. Ramassé, il s'éteint.\n\nNOURRIR LE FEU : du bois ou du charbon en main, clic droit sur le feu.\n• bois : 1 h pour 500 g (mieux s'il est sec) ;\n• charbon : 4 h (filons noirs dans la pierre et les grottes) ;\n• herbe, feuilles : 1 à 2 min.\n24 h au plus."},
	{"id": "archet", "nom": "Archet à feu", "onglet": "fabrication", "parent": "feu_monte", "image": "objet:archet", "touches": "F → Assembler → Archet à feu", "objets": ["archet"],
		"details": "Il fait tourner un bâton très vite : le frottement donne une braise."},
	{"id": "epieu", "nom": "Épieu", "onglet": "fabrication", "parent": "eclat", "image": "objet:epieu", "touches": "F → Tailler → Épieu · clic gauche", "objets": ["epieu"],
		"details": "10 de dégâts.\nLe plus dur est de trouver la branche, droite et longue (90 cm au moins) : cassez une des tiges droites au pied d'un noisetier. O + D (détecteur) dit si elle convient. Trop longue : recoupez-la au sol."},
	{"id": "lancer", "nom": "Lancer l'épieu", "onglet": "fabrication", "parent": "epieu", "image": "objet:epieu", "touches": "clic droit maintenu, puis relâché",
		"details": "1 s d'élan : pleine force. Il se plante dans la terre ou un tronc ; R : le reprendre.\nUn clic court le pose. Il casse après 30 lancers (60 s'il est durci)."},
	{"id": "ecorcer", "nom": "Écorcer / Éplucher", "onglet": "fabrication", "parent": "eclat", "image": "menu:ecorcer", "touches": "F → Écorcer / Éplucher",
		"details": "Avec un éclat, le bois donne son écorce et devient plus léger. Plus il est gros, plus il faut de fois (1 à 5) ; la barre brune montre ce qui reste."},
	{"id": "eplucher", "nom": "Éplucher", "onglet": "fabrication", "parent": "ecorcer", "image": "objet:pomme_epluchee", "touches": "F → Écorcer / Éplucher", "objets": ["noisette_decortiquee", "pomme_epluchee", "coquilles_noisette", "epluchures_pomme"],
		"details": "Pomme (avec un éclat) : 20 de vie au lieu de 15.\nNoisette (avec un caillou) : +4 de vie, au lieu de -2 avec sa coque."},
	{"id": "cordelette", "nom": "Cordelette", "onglet": "fabrication", "parent": "tresser", "image": "objet:cordelette_lin", "touches": "F → Tresser", "objets": ["cordelette_ortie", "cordelette_lin", "cordelette_herbe"],
		"details": "3 ficelles ensemble. Il en faut 4 pour un sac, soit 36 fibres : récoltez avec un éclat en main."},
	{"id": "sac", "nom": "Sac en filet", "onglet": "fabrication", "parent": "cordelette", "image": "objet:sac_filet", "touches": "F → Nouer", "objets": ["sac_filet"],
		"details": "Sur l'épaule : 4 cases de plus (7 à 10), environ 4,3 kg et 10 L. Un deuxième sac : ses cases sont dans l'inventaire (I).\nTerre, sable et fibres passent entre les mailles.\nPlus il est plein, plus il s'use (50 à 100 min). Cassé, son contenu tombe au sol : rien n'est perdu."},
	{"id": "sac_sol", "nom": "Sac au sol", "onglet": "fabrication", "parent": "sac", "image": "objet:sac_filet", "touches": "J · O + V · R",
		"details": "Un sac se pose même plein (J). En le visant : O + V l'ouvre, R le reprend."},
	{"id": "detresser", "nom": "Détresser", "onglet": "fabrication", "parent": "tresser", "image": "menu:detresser", "touches": "F → Détresser",
		"details": "Rend les fibres d'une ficelle, ou les ficelles d'une cordelette."},
	{"id": "pelote", "nom": "Pelote", "onglet": "fabrication", "parent": "tresser", "image": "objet:pelote", "touches": "F → Assembler → Pelote de fibres", "objets": ["pelote"],
		"details": "En main, bougez la souris à moins de 3 m de Nekoshi, d'un écureuil ou d'un renard qui vous laisse approcher : il joue, et sa confiance monte (une fois par minute)."},
	{"id": "balle", "nom": "Balle", "onglet": "fabrication", "parent": "tresser", "image": "objet:balle_fibres", "touches": "F → Tresser → Balle de fibres", "objets": ["balle_fibres"],
		"details": "En main, clic droit maintenu puis relâché : elle part. Plus on maintient (6 s au plus), plus elle va loin.\nNekoshi, les écureuils et les renards jouent avec ; très en confiance, Nekoshi et les renards la rapportent. Un animal farouche ne vient que si elle tombe loin de vous."},
	# --- Commandes ---
	{"id": "deplacer", "nom": "Se déplacer", "onglet": "commandes", "parent": "depart", "image": "objet:orbe_retour", "touches": "Z Q S D · Espace · souris",
		"details": "Espace : sauter. Y : se baisser. Ctrl : courir (Maj sur le Web).\n↑ ou ↓ avec A : plus ou moins vite ; ⌫ ⌫ : vitesse normale.\nF2 : changer de vue. O + M : la carte. M + R : un repère ici.\nF1 : retour aux mondes. F3 : informations du monde.\n\nTout se change dans Paramètres → Contrôles."},
	{"id": "inventaire", "nom": "Inventaire", "onglet": "commandes", "parent": "deplacer", "image": "menu:poche", "touches": "I",
		"details": "Molette, ou 1 à 0 : la case en main.\nClic gauche : prendre, poser (glisser : partager). Clic droit : en poser un, ou prendre la moitié. Double clic : tout rassembler. « + » : les détails.\nD + T : détails de l'objet en main.\nS + E, puis la molette : la case où vont les objets récupérés. S + H : le 2e sac dans la barre.\n\nSurvie : deux mains (5 kg et 3 L), quatre poches (1 kg et 0,5 L), et 4 cases de plus avec un sac."},
	{"id": "actions", "nom": "Pinceau", "onglet": "commandes", "parent": "inventaire", "image": "menu:touche_pinceau", "touches": "Alt + B · Alt + molette",
		"details": "En AUTO (au départ), le clic gauche fait le geste évident, selon ce que vous visez et ce que vous tenez.\n\nAlt + B : choisir quoi faire (Oui / Non), une forme (cube, pavé, escalier) et sa taille. On peut la décaler, la tourner, ou tout montrer à la souris.\n« Garder » : ce pinceau reste sous un nom, dans un dossier si vous voulez.\nAlt + molette : Auto, puis vos 3 favoris.\nB + molette : plus grand ou plus petit.\n\nD'un coup : 2 petits cubes à la main, 8 avec une pioche ou une hache, 2048 en Créatif.\nClic droit : poser, aplanir, lisser, manger."},
	{"id": "manger", "nom": "Manger", "onglet": "commandes", "parent": "actions", "image": "menu:manger", "touches": "clic droit maintenu",
		"details": "De la nourriture en main : la vie remonte. « Manger » (Alt + B, clic droit) : il ne pose plus rien."},
	{"id": "fabrication", "nom": "Fabrication", "onglet": "commandes", "parent": "inventaire", "image": "menu:tresser", "touches": "F",
		"details": "Choisissez une action, puis ses objets. Tout ce qu'on peut faire : l'onglet Fabrication du carnet."},
	{"id": "detecteur", "nom": "Détecteur", "onglet": "commandes", "parent": "fabrication", "image": "objet:branche", "touches": "O + D",
		"details": "Choisissez une fabrication (F), puis O + D ; ou la petite loupe sous l'objet qui manque.\nVisez du bois, un caillou ou une plante : coche verte, il convient ; croix rouge, non, avec la raison. En haut à droite : la longueur, l'épaisseur, l'âge du bois."},
	{"id": "jeter", "nom": "Jeter", "onglet": "commandes", "parent": "inventaire", "image": "objet:caillou", "touches": "J · Ctrl + J",
		"details": "J : un objet au sol. Ctrl + J : tout le tas."},
	{"id": "fiche_animal", "nom": "Fiche d'animal", "onglet": "commandes", "parent": "deplacer", "image": "objet:animal_ecureuil", "touches": "O + A (en visant un animal)",
		"details": "Jusqu'à 25 m : sa vie, sa confiance et pourquoi, ce qu'il aime, où il vit.\nTous vos souvenirs, par espèce : l'onglet Animaux du carnet."},
	# 0.1.2.5 (#433) : à part, tout en bas : pas pour la Survie.
	{"id": CREATIVE_HEAD, "nom": "Créatif et développeur", "onglet": "commandes", "parent": "depart", "au_choix": true, "petit": 11, "image": "menu:reglage_modes", "touches": "Échap → Paramètres",
		"details": "Pour construire et essayer librement.\n\nCRÉATIF (Monde → Partie → Mode de jeu) : tous les objets, sans limite, et le vol.\nH : retour au départ. D + E : supprimer le tas en main.\n\nMODE DÉVELOPPEUR (Attributs → Passer ce monde en mode développeur) : tous les attributs du joueur se règlent, même dans le rouge.\n\nLes deux ouvrent tous les réglages du panneau de commandes. On peut revenir en arrière, mais les informations du monde (F3) le diront pour toujours."},
	{"id": "panneau", "nom": "Panneau de commandes", "onglet": "commandes", "parent": CREATIVE_HEAD, "apres": "depart", "petit": 12, "image": "menu:reglage_vitesses", "touches": "Alt + C",
		"details": "Il se parcourt comme des dossiers, rien à taper : l'heure, les temps (à la main et avec chaque outil), l'usure, les dangers et chaque animal.\nLa petite flèche › d'un dossier : tous ses réglages sur une page.\n\nTout est ouvert en Créatif, en mode développeur, ou si le monde est déjà passé en Créatif. Sinon, seulement « Ouvrir » : les menus et les sons."},
	{"id": "voler", "nom": "Voler", "onglet": "commandes", "parent": "panneau", "apres": CREATIVE_HEAD, "image": "menu:reglage_voler", "touches": "Espace deux fois",
		"details": "En Créatif seulement. Espace monte, Y descend, Ctrl : plus vite (Maj sur le Web).\nPour arrêter : encore Espace deux fois, ou descendre jusqu'au sol."},
	{"id": "detecteur_animaux", "nom": "Boussoles", "onglet": "commandes", "parent": "voler", "apres": CREATIVE_HEAD, "image": "objet:detecteur_animaux", "touches": "Tab · clic droit : la liste", "objets": ["detecteur_animaux", "boussole_ecureuil", "boussole_pic", "boussole_renard", "boussole_brioche", "boussole_sphere", "boussole_piranha", "boussole_rat_demon"],
		"details": "Créatif, au bout de l'onglet Animaux. En main : une aiguille par animal, et la distance de celui entouré d'ambre.\nTab : le suivant (la patte : tous). En gris : absent de ce monde.\n« + » : une boussole pour un seul animal."},
	# --- Récupérer ---
	{"id": "cailloux", "nom": "Cailloux", "onglet": "recuperer", "parent": "depart", "image": "objet:caillou_silex", "touches": "R · clic de la molette", "objets": ["caillou", "caillou_calcaire", "caillou_silex"],
		"details": "Un caillou pour frapper, et un silex ou un calcaire (taille 3 à 5) à tailler."},
	{"id": "fibres", "nom": "Fibres", "onglet": "recuperer", "parent": "cailloux", "image": "objet:fibre_lin", "touches": "R maintenu sur une plante", "objets": ["fibre_ortie", "fibre_lin", "fibre_herbe"],
		"details": "Ortie (elle pique), lin ou herbes longues : 2 à 4 fibres. Plus vite avec un éclat en main, surtout en silex.\nSur le tronc d'un tilleul à liane : une liane (3 par arbre)."},
	{"id": "branche", "nom": "Branche", "onglet": "recuperer", "parent": "fibres", "image": "objet:branche", "touches": "R · clic gauche maintenu", "objets": ["branche"],
		"details": "Au sol, ou cassée sur un arbre (meilleur manche que le bois mort).\nPour un manche : 2 à 5 cm d'épaisseur, 40 cm à 1 m."},
	{"id": "ecorce", "nom": "Écorce", "onglet": "recuperer", "parent": "branche", "image": "objet:ecorce_pin", "touches": "F → Écorcer · clic gauche sur un pin", "objets": ["ecorce", "ecorce_pin"],
		"details": "Sur un pin debout : clic gauche maintenu avec un éclat (le silex est le meilleur). Avec une hache, plus vite : R + I.\nCelle de pin fait la torche forte ; toutes servent à monter un feu."},
	{"id": "defeuiller", "nom": "Défeuiller", "onglet": "recuperer", "parent": "branche", "image": "objet:feuilles", "touches": "R sur une branche couchée",
		"details": "R : ses feuilles tombent en tas. R encore : son bois, en bâtons et en bûches. Marche aussi sur un arbre couché."},
	{"id": "cachette", "nom": "Cachettes", "onglet": "recuperer", "parent": "depart", "image": "objet:animal_pic", "touches": "R (sur une cachette)",
		"details": "Un petit monticule de terre remuée : des noisettes cachées par un écureuil, une fois par jour, près de son nid.\nLe pic creuse sa loge dans un gros arbre ; un écureuil s'y installe parfois. Arbre coupé : loge ou nid perdu."},
	{"id": "recuperer", "nom": "Terre, sable", "onglet": "recuperer", "parent": "depart", "image": "menu:recuperer_materiaux", "touches": "R + I maintenus",
		"details": "Une poignée de ce qu'on vise. Sur l'herbe : d'abord une motte de gazon.\nClic droit : la poser."},
	{"id": "planter", "nom": "Plantes", "onglet": "recuperer", "parent": "recuperer", "image": "objet:plante_lin", "touches": "clic gauche maintenu · clic droit",
		"details": "Clic gauche, sans éclat en main : arrachée entière. Clic droit : replantée, dans la terre ou l'herbe.\nReplantée puis coupée, elle repousse en 10 min ; une plante sauvage, non. Une motte de gazon fait repousser l'herbe."},
	{"id": "ronronnelle", "nom": "Ronronnelle", "onglet": "recuperer", "parent": "planter", "image": "objet:ronronnelle", "touches": "R maintenu", "objets": ["ronronnelle"],
		"details": "Rare : de petites touffes dorées et rosées au bord des forêts de feuillus. La plante préférée de Nekoshi : il y en a toujours une près de chez lui."},
	{"id": "brioche", "nom": "Nekoshi", "onglet": "recuperer", "parent": "ronronnelle", "image": "objet:animal_brioche", "touches": "clic droit : caresser, nourrir",
		"details": "Un petit chat tout rond, au bord d'une forêt de feuillus. Approchez doucement, accroupi, une Ronronnelle en main.\nMain vide, clic droit : une caresse. Très grande confiance : il offre un cadeau, toutes les 12 heures.\nNe le frappez pas : à la troisième tape sur un céleste, Nekoshi céleste arrive avec son éclair.\n\nSon œuf : clic droit, où il vit ; encore clic droit : on y va. Les autres œufs font apparaître leur animal."},
	{"id": "viande", "nom": "Viandes", "onglet": "recuperer", "parent": "depart", "image": "objet:viande_rat_demon", "touches": "clic gauche (frapper) · R", "objets": ["viande_rat_demon", "filet_piranha"],
		"details": "Laissées par les rats démons (pinèdes et grottes, surtout la nuit) et les piranhas (certains lacs).\nCrue : 25 de vie ; cuite : 40."},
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

static var _places_of := {}

static func children(id: String, tab: String) -> Array:
	return NODES.filter(func(entry: Dictionary) -> bool: return entry.parent == id and entry.onglet == tab)

# Place d'une case, en cases depuis « Départ » : x (colonne) vers la droite, y (ligne) vers le bas.
static func place_of(entry: Dictionary) -> Vector2:
	if _places_of.is_empty():
		for tab: Dictionary in TABS:
			for cell: Array in _shape("depart", tab.id)[0]:
				_places_of[cell[0]] = Vector2(cell[1])
			_spread(tab.id)
	return _places_of.get(entry.get("id", ""), Vector2.ZERO)

# 0.1.1.1 (demande de l'utilisateur) : pas de grand trou dans une colonne : les cases sans suite au-dessus d'une case qui a dû
# descendre s'écartent, à la même distance les unes des autres.
static func _spread(tab: String) -> void:
	for entry: Dictionary in NODES:
		if entry.onglet != tab and entry.id != "depart":
			continue
		var above: float = _places_of[entry.id].y
		var loose := []
		for child: Dictionary in children(entry.id, tab):
			if _places_of[child.id].x != _places_of[entry.id].x:
				continue
			if children(child.id, tab).is_empty() and not child.has("plus_bas"):
				loose.append(child.id)
				continue
			var step: float = (_places_of[child.id].y - above) / (loose.size() + 1)
			for index in range(loose.size()):
				_places_of[loose[index]].y = above + step * (index + 1)
			above = _bottom(child.id, tab)
			loose.clear()

# La ligne de la dernière case sous celle-ci, dans sa colonne.
static func _bottom(id: String, tab: String) -> float:
	var last: float = _places_of[id].y
	for child: Dictionary in children(id, tab):
		if _places_of[child.id].x == _places_of[id].x:
			last = maxf(last, _bottom(child.id, tab))
	return last

# Un arbre rangé, sa première case en (0, 0) : [[id, place]…] et les cellules prises. 0.1.1.1 (demande de l'utilisateur) :
# la première suite, la principale, à droite sur la même ligne ; toutes les autres juste sous la case, dans sa colonne,
# chacune à la première ligne où tout son arbre tient sans rien toucher.
static func _shape(id: String, tab: String) -> Array:
	var cells := [[id, Vector2i.ZERO]]
	var taken := {Vector2i.ZERO: true}
	var row := 0
	var left_free := {}
	for child: Dictionary in children(id, tab):
		var shape := _shape(child.id, tab)
		var at := Vector2i(1, 0)
		if cells.size() > 1 or child.get("dessous", false):
			for skipped in range(int(child.get("plus_bas", 0))):
				row += 1
				left_free[row] = true
			row += 1
			while shape[1].keys().any(func(cell: Vector2i) -> bool: return taken.has(cell + Vector2i(0, row))):
				row += 1
			at = Vector2i(0, row)
			# Toute la colonne jusqu'à elle : sa ligne y passe.
			for between in range(row):
				if left_free.has(between):
					continue
				taken[Vector2i(0, between)] = true
		for cell: Vector2i in shape[1]:
			taken[cell + at] = true
		for cell: Array in shape[0]:
			cells.append([cell[0], cell[1] + at])
	return [cells, taken]

# La case d'où part la ligne d'une suite : celle d'avant, ou, sous elle, la case juste au-dessus dans la colonne.
static func line_from(entry: Dictionary) -> Dictionary:
	var from := node(entry.parent)
	var place := place_of(entry)
	if place.x != place_of(from).x:
		return from
	for other: Dictionary in NODES:
		var there := place_of(other)
		if other.onglet == entry.onglet and there.x == place.x and there.y < place.y and there.y > place_of(from).y and _comes_from(other, entry.parent):
			from = other
	return from

static func _comes_from(entry: Dictionary, id: String) -> bool:
	var above: String = entry.parent
	while above != id and not above.is_empty():
		above = node(above).parent
	return above == id

static func is_below(entry: Dictionary) -> bool:
	return place_of(entry).x == place_of(node(entry.parent)).x

# Coche une case ; vrai si c'est nouveau. La case « Départ » est toujours faite.
func mark(id: String) -> bool:
	if done.has(id) or node(id).is_empty() or id == "depart":
		return false
	_tick(id)
	changed.emit(id)
	return true

# Une case qui dépend du Créatif : la tête de sa branche se coche avec elle.
func _tick(id: String) -> void:
	done[id] = true
	if before(node(id)) == CREATIVE_HEAD:
		done[CREATIVE_HEAD] = true

func is_done(id: String) -> bool:
	return id == "depart" or done.has(id)

# La case à faire avant celle-ci.
static func before(entry: Dictionary) -> String:
	return entry.get("apres", entry.get("parent", ""))

# La vraie case d'avant est ailleurs dans l'arbre (Archet à feu → Allumer le feu) : un trait de plus à dessiner.
static func has_extra_line(entry: Dictionary) -> bool:
	var above: String = entry.get("parent", "")
	while not above.is_empty():
		if above == before(entry):
			return false
		above = node(above).parent
	return entry.has("apres")

# Une case qu'on peut faire maintenant : celle d'avant est faite.
func is_open(id: String) -> bool:
	var entry := node(id)
	return entry.is_empty() or before(entry).is_empty() or is_done(before(entry))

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
				_tick(str(id))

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
