extends RefCounted
# 0.0.6 : dernières mises à jour du jeu, des menus et de la génération du terrain (Accueil → Informations).
# Les versions de la génération sont celles enregistrées avec chaque monde (world_generation.gd) ; la version des menus
# compte les changements des menus depuis 0.0.6 (1 : menus de 0.0.5.37 et avant). À compléter à chaque version.
const Generation = preload("res://scripts/terrain/world_generation.gd")
const MENUS_VERSION := 26
const MENUS := [
	{"menu": "Panneau de commandes", "version": "0.1.2.3", "text": "nouveau (Alt + C, ou Paramètres → Commandes) : heure et jour du monde, ouvrir un menu, jouer un son"},
	{"menu": "Tous les menus", "version": "0.1.2.3", "text": "boutons violets bien visibles ; celui qui est choisi : fond ocre et bord sable"},
	{"menu": "Carnet de route", "version": "0.1.2.3", "text": "s'ouvre avec C (avant : O + C)"},
	{"menu": "Paramètres", "version": "0.1.2.3", "text": "« Son » a son dossier ; Aide et info : « Organisation des versions » et « Versions et projet »"},
	{"menu": "Accueil", "version": "0.1.1.3", "text": "bouton « Aide et info » à la place d'« Informations » : les mêmes cases que dans Paramètres, dont « Informations du jeu »"},
	{"menu": "Paramètres", "version": "0.1.1.3", "text": "Aide et info : « Tester le clavier et monde de test » (quelques touches, puis le monde de test), « Problème clavier » (QWERTZ, QWERTY ou AZERTY, reconnu ou choisi) et « Détecter les problèmes » (test guidé et rapport à copier)"},
	{"menu": "Contrôles", "version": "0.1.1.3", "text": "« Adapter mes touches » après un changement de clavier : seulement celles que vous n'avez pas choisies"},
	{"menu": "Paramètres", "version": "0.1.1.2", "text": "« Aide et info » remplace l'onglet Licences ; la page Licences est dedans, entière"},
	{"menu": "Pause", "version": "0.1.1.2", "text": "interrupteur « Le jeu continue pendant la pause » : le monde s'arrête (par défaut) ou continue derrière le menu"},
	{"menu": "Launcher", "version": "0.1.1.2", "text": "titres courts, et un « i » qui montre tout ce qu'une version a changé"},
	{"menu": "Carnet de route", "version": "0.1.1.2", "text": "case « Tailler » (avant : Pierre et bois) ; trait droit et gris vers Gourdin"},
	{"menu": "Carnet de route", "version": "0.1.1.1", "text": "en onglets (Fabrication, Commandes, Récupérer, Animaux), de gauche à droite, textes plus courts"},
	{"menu": "Carnet de route", "version": "0.1.1.1", "text": "page Animaux : souvenirs de chaque espèce (repas, caresses, balles, pelote, pire et meilleure confiance)"},
	{"menu": "Fabrication", "version": "0.1.1.1", "text": "la balle de fibres est dans « Tresser », avec la ficelle ; « Refaire le lien » : une seule fois par outil"},
	{"menu": "Contrôles", "version": "0.1.1.1", "text": "I : inventaire ; F : fabrication ; Alt + B : menu des actions ; boutons du pouce de la souris acceptés"},
	{"menu": "Accueil", "version": "0.1.1.1", "text": "« 0.1 » dans le décor et frise des séries"},
	{"menu": "Menu des actions", "version": "0.0.9.47", "text": "B + T, clic gauche : « Frapper » : seulement des coups sur les animaux, rien ne se casse"},
	{"menu": "Mes mondes", "version": "0.0.9.44", "text": "anciens mondes : aussi ceux dont les animaux sont d'une ancienne version ; le message à l'ouverture dit ce qui est ancien ; un monde ramené dans « Par défaut » reste visible"},
	{"menu": "Inventaire", "version": "0.0.9.4", "text": "Créatif : l'animal choisi dans l'onglet Animaux va dans la case de la main (ce qu'elle tenait part dans une case libre)"},
	{"menu": "Paramètres", "version": "0.0.9.3", "text": "Vidéo → Animaux : simulation proche et lointaine (barres à deux poignées), animation des animaux ; distance d'apparition en mode développeur"},
	{"menu": "Inventaire", "version": "0.0.9.3", "text": "Créatif : onglet Animaux (portraits) : choisir un animal, clic droit sur le sol pour le poser, clic gauche pour le retirer"},
	{"menu": "Mes mondes", "version": "0.0.9.2", "text": "nouveau monde : réglage « Rattraper le temps » (Oui ou Non)"},
	{"menu": "Paramètres du monde", "version": "0.0.9.2", "text": "« Rattraper le temps » : ce que les animaux ont fait pendant qu'on était loin"},
	{"menu": "Inventaire", "version": "0.0.8.21", "text": "Survie : sac en filet (cases 7 à 10), deuxième sac au-dessus des mains, places de sac dans Équipement"},
	{"menu": "Fabrication", "version": "0.0.8.21", "text": "O + F : cordelette (3 ficelles), Nouer un sac en filet ; tresser deux fois plus vite avec un éclat"},
	{"menu": "Carnet de route", "version": "0.0.8.21", "text": "Éclat (récolte deux fois plus rapide), Cordelette, Sac en filet"},
	{"menu": "Paramètres du monde", "version": "0.0.8.20", "text": "date de création et version, dernière ouverture, temps de jeu, mode de jeu, génération"},
	{"menu": "Carnet de route", "version": "0.0.8.19", "text": "en arbre : Départ au centre, commandes à gauche, récupérer en haut, fabriquer à droite"},
	{"menu": "Inventaire", "version": "0.0.8.18", "text": "fiche de fabrication d'un outil (notes et conseils), depuis ses détails"},
	{"menu": "Carnet de route", "version": "0.0.8.16", "text": "nouveau (O + C, menu Échap) : commandes, chemin des premiers outils, coches, Réinitialiser"},
	{"menu": "Pause", "version": "0.0.8.16", "text": "bouton Carnet de route"},
	{"menu": "Inventaire", "version": "0.0.8.16", "text": "l'aide complète passe dans le Carnet de route"},
	{"menu": "Inventaire", "version": "0.0.8.15", "text": "Créatif : onglet Plantes réparé, plantes entières et motte de gazon"},
	{"menu": "Contrôles", "version": "0.0.8.15", "text": "Inventaire : prendre l'objet visé en main (clic de la molette)"},
	{"menu": "Paramètres", "version": "0.0.8.14", "text": "Vidéo : taille de la carte des ombres (512 à 8192 ; Performance 1024, Équilibré 2048, Beauté 4096)"},
	{"menu": "Menu des actions", "version": "0.0.8.14", "text": "B + T : images faites dans Blender, avec la main du personnage, un peu plus grandes"},
	{"menu": "Fabrication", "version": "0.0.8.14", "text": "O + F : images des actions faites dans Blender"},
	{"menu": "Inventaire", "version": "0.0.8.14", "text": "nouvelles images de la main (couleur de peau du personnage) et de la poche"},
	{"menu": "Inventaire", "version": "0.0.7.7", "text": "Survie : équipement à venir (sacs, paniers, travois, chariots), cases grisées"},
	{"menu": "Contrôles", "version": "0.0.7.6", "text": "Arrêter de voler au sol : Exception (par défaut) ou Toujours"},
	{"menu": "Inventaire", "version": "0.0.7.5", "text": "Créatif : onglets Cailloux, Fruits et Inventaire (la grille), Matériaux naturels en un seul tas"},
	{"menu": "Inventaire", "version": "0.0.7.4", "text": "icônes en petits tas texturés, onglets en images, lignes des mains et des poches, nom et poids sous les cases"},
	{"menu": "Inventaire", "version": "0.0.7.3", "text": "Survie : deux mains et quatre poches, poids sous chaque case, icônes rondes"},
	{"menu": "Contrôles", "version": "0.0.7.3", "text": "Inventaire : Ramasser (R) et Récupérer une poignée (R + I)"},
	{"menu": "Inventaire", "version": "0.0.7.2", "text": "nouveau (O + I) : grille de 5 × 10, barre d'objets, catégories en Créatif"},
	{"menu": "Contrôles", "version": "0.0.7.2", "text": "partie Inventaire : O + I, case précédente et suivante de la barre"},
	{"menu": "Paramètres", "version": "0.0.7.1", "text": "onglet Monde en partie : mode de jeu Survie ou Créatif"},
	{"menu": "Contrôles", "version": "0.0.6.1", "text": "Échap et un clic ailleurs annulent, ✕ pour désactiver une touche seule (Aucune)"},
	{"menu": "Mes mondes", "version": "0.0.6", "text": "« ! » jaune des mondes d'anciennes générations, listes sécurisées en onglets, sous-dossiers, déplacement des mondes"},
	{"menu": "Paramètres", "version": "0.0.6", "text": "Paramètres généraux → Mondes : cacher les anciens mondes, dossiers sécurisés, rangement automatique"},
	{"menu": "Informations", "version": "0.0.6", "text": "mises à jour du jeu, des menus et de la génération"},
	{"menu": "Monde personnalisé", "version": "0.0.6", "text": "estimations pour un monde de 64 × 64 zones"},
	{"menu": "Accueil", "version": "0.0.5.37", "text": "menu disponible tout de suite, vitrine sur une crevasse"},
]
# Version de génération → version du jeu qui l'a apportée, et ce qu'elle change.
const GENERATIONS := [
	[35, "0.0.9.7", "Ronronnelle au bord des forêts de feuillus"],
	[34, "0.0.8.29", "plus aucun caillou caché sous un rocher"],
	[33, "0.0.7.26", "branches mortes au sol, rejets au pied des noisetiers"],
	[32, "0.0.6.24", "lacs en cuvette à pentes douces, plages de sable"],
	[31, "0.0.6.23", "rivières raccordées aux lacs, toujours en descente"],
	[30, "0.0.6.22", "rivières qui partent des lacs de montagne"],
	[29, "0.0.6.21", "arbres de trois formes, certains avec un trou"],
	[28, "0.0.6.17", "monde plus grand : 96 × 96 zones (768 m)"],
	[27, "0.0.6.16", "plantes à fibres et lianes"],
	[26, "0.0.6.15", "sol d'aiguilles sous les pinèdes, vergers sauvages"],
	[25, "0.0.6.14", "grandes montagnes aux pentes douces, pins plus haut"],
	[24, "0.0.6.13", "forêts : pinèdes et feuillus, lisières et clairières"],
	[23, "0.0.6.12", "pins sylvestres et tilleuls"],
	[22, "0.0.6.11", "arbres de cinq tailles, plus grands et plus réalistes"],
	[21, "0.0.6.9", "premiers arbres fruitiers : pommiers et noisetiers"],
	[20, "0.0.6.7", "rivières des montagnes jusqu'aux lacs"],
	[19, "0.0.6.5", "sous-sol plus profond, cailloux de calcaire et de silex"],
	[18, "0.0.6.4", "calcaire, charbon et silex"],
	[17, "0.0.6.3", "cailloux, lacs de montagne sans eau en l'air"],
	[16, "0.0.6", "neige sur 1 montagne sur 4, gravier"],
	[15, "0.0.6", "monde de 64 × 64 zones (512 m)"],
	[14, "0.0.5.37", "grottes et crevasses en éclair"],
	[13, "0.0.5.35", "grands lacs, chaînes de montagnes"],
	[12, "0.0.5.34", "lacs de montagne, moins de trous"],
	[11, "0.0.5.33", "très grands déserts, montagnes de sable"],
	[10, "0.0.5.32", "trous de boue"],
	[9, "0.0.5.26", "sous-sol plus profond"],
	[8, "0.0.5.24", "montagnes où l'on peut monter"],
	[7, "0.0.5.23", "montagnes, grands lacs et grands déserts"],
	[6, "0.0.5.21", "lacs irréguliers, boue et argile grise"],
	[5, "0.0.5.20", "monde de 48 × 48 zones, argile, boue"],
	[4, "0.0.5.19", "rochers et petits lacs"],
	[3, "0.0.5.18", "monde de 20 × 20 zones, déserts"],
	[2, "0.0.5.17", "relief moins plat"],
	[1, "0.0.5.16", "mondes personnalisés"],
]

static func text(game_version: String) -> String:
	var lines := ["Jeu : version %s." % game_version, "", "Génération du terrain : version %d (nouveaux mondes)." % Generation.VERSION]
	for entry in GENERATIONS.slice(0, 4):
		lines.append("· Version %d (%s) : %s." % entry)
	lines.append("")
	lines.append("Menus : version %d." % MENUS_VERSION)
	for entry in MENUS:
		lines.append("· %s (%s) : %s." % [entry.menu, entry.version, entry.text])
	return "\n".join(lines)
