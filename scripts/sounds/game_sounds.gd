extends Node
# 0.0.8.69 (demande de l'utilisateur : des sons pour tout le jeu, premier lot) : les sons du jeu.
# - Quatre bus de son, chacun avec son volume (Paramètres → Son) : « Musique », « Effets » (actions du joueur : pas, terrain,
#   coups), « Ambiance » (nature, eau, feu, grottes) et « Animaux » (0.1.2.2, #290). Les sons des menus et des personnages gardent
#   leur propre volume ; le bus principal (Master) porte le volume général.
# - Chaque son a plusieurs variantes, tirées au hasard, jouées à une hauteur un peu différente à chaque fois : deux pas
#   ne sonnent jamais pareil. Peu de voix à la fois (VOICES) : léger, aussi sur le Web.
# - D'où viennent les sons : des fichiers assets/sounds/effets/<thème>/<nom>_<n>.ogg (mono ; licences dans
#   assets/sounds/CREDITS.txt) quand ils existent ; sinon le son est fabriqué ici (bruit filtré, petit choc sourd,
#   grains), sans aucun fichier : rien d'un autre jeu.
# Les pas : selon le sol (herbe, terre, sable, pierre, neige, gravier, aiguilles, eau). Les coups de hache et de pioche :
# joués au moment exact de l'impact du geste (world_survival.gd _on_strike, gesture_clock.gd).
const FOLDER := "res://assets/sounds/effets/"
# 0.0.9.43 (#392) : les fichiers rangés par thème, un sous-dossier chacun. Un nouveau son : son nom ici, son fichier dans le
# sous-dossier (sinon il serait fabriqué ; tests/sons_test.gd le vérifie).
const FOLDERS := {
	"pas": ["pas_aiguilles", "pas_eau", "pas_gravier", "pas_herbe", "pas_neige", "pas_pierre", "pas_sable", "pas_terre", "atterrir"],
	"terrain": ["creuser_terre", "casser_pierre", "frapper_pierre", "coup_pioche", "poser_pierre", "poser_terre"],
	"bois": ["arbre_craque", "arbre_tombe", "branche_tombe", "casser_bois", "chute_feuillage", "coup_hache", "ecorcer", "fendre", "feuillage", "feuilles", "tronc_tombe"],
	"eau": ["bulles", "eau_lac", "eau_riviere", "emerger", "nage", "plonger", "plouf", "sortir_eau", "sous_eau"],
	"feu": ["feu_allume", "feu_boucle", "feu_eteint", "feu_nourrir", "torche_boucle"],
	"nature": ["chouette", "grillon", "grillons_nuit", "grotte", "goutte", "oiseau_chant", "oiseau_envol", "rossignol"],
	"animaux": ["brioche_feule", "brioche_miaou", "brioche_ronron", "ecureuil_content", "grignoter", "pic_cri", "pic_tambour", "rat_couine", "rat_cri"],
	"objets": ["arracher", "arracher_liane", "tirer_tiges", "assembler", "ficelle", "tresser", "serrer_lien", "casser_coque", "carnet_fermer", "carnet_ouvrir", "carnet_page", "inventaire_fermer", "inventaire_ouvrir", "objet_jeter", "objet_poser", "objet_prendre", "outil_casse", "sac_casse"],
	"combat": ["epieu_pierre", "epieu_plante", "lancer", "souffle_arme"],
	"corps": ["croquer", "mal", "piqure"],
	"menus": ["menu_survol", "menu_clic", "menu_retour"],
}
# Sons des animaux sans fichier (ceux du dossier « animaux » en sont aussi) : joués sur le bus « Animaux ».
const MADE_ANIMALS := ["ecureuil_cri", "renard_glapit", "renard_content", "renifler", "morsure", "piranha_morsure", "piranha_battu", "sphere_choc", "sphere_content", "sphere_eclate", "celeste_couronne", "celeste_baton", "celeste_aura", "celeste_eclair", "celeste_depart"]
static var _folder_of := {}

# Le début du chemin d'un son : dossier, sous-dossier et nom, sans numéro ni « .ogg ».
static func path_of(sound: String) -> String:
	if _folder_of.is_empty():
		var made := {}
		for folder: String in FOLDERS:
			for name: String in FOLDERS[folder]:
				made[name] = FOLDER + folder + "/" + name
		# D'un coup : les sons se préparent aussi dans un fil de calcul (prepare).
		_folder_of = made
	return _folder_of.get(sound, FOLDER + sound)
const BUSES := ["Musique", "Effets", "Ambiance", "Animaux"]
const RATE := 22050
const VARIANTS := 4
const VOICES := 10
# Sons fabriqués : durée (s), montée (s), chute (plus grand : plus court), bruit gardé entre « grave » et « aigu » (Hz),
# choc sourd [Hz, force], résonance [Hz, force], grains (petits craquements), force.
const MADE := {
	"pas_herbe": {"s": 0.17, "montee": 0.012, "chute": 22.0, "grave": 500.0, "aigu": 2600.0, "choc": [85.0, 0.25], "force": 0.5},
	"pas_terre": {"s": 0.14, "montee": 0.004, "chute": 30.0, "grave": 140.0, "aigu": 1300.0, "choc": [75.0, 0.55], "force": 0.6},
	"pas_sable": {"s": 0.22, "montee": 0.03, "chute": 16.0, "grave": 1600.0, "aigu": 5200.0, "force": 0.45},
	"pas_pierre": {"s": 0.08, "montee": 0.001, "chute": 55.0, "grave": 500.0, "aigu": 3600.0, "choc": [170.0, 0.6], "force": 0.6},
	"pas_neige": {"s": 0.24, "montee": 0.02, "chute": 14.0, "grave": 700.0, "aigu": 3000.0, "grains": 16, "force": 0.5},
	"pas_gravier": {"s": 0.2, "montee": 0.006, "chute": 18.0, "grave": 1300.0, "aigu": 6500.0, "grains": 26, "force": 0.55},
	"pas_aiguilles": {"s": 0.17, "montee": 0.008, "chute": 22.0, "grave": 900.0, "aigu": 4600.0, "grains": 9, "force": 0.4},
	"pas_eau": {"s": 0.32, "montee": 0.01, "chute": 11.0, "grave": 300.0, "aigu": 2400.0, "bulles": 3, "force": 0.6},
	"saut": {"s": 0.13, "montee": 0.05, "chute": 26.0, "grave": 300.0, "aigu": 1700.0, "force": 0.3},
	"atterrir": {"s": 0.2, "montee": 0.002, "chute": 24.0, "grave": 100.0, "aigu": 900.0, "choc": [65.0, 0.9], "force": 0.7},
	"plouf": {"s": 0.55, "montee": 0.008, "chute": 7.0, "grave": 200.0, "aigu": 3200.0, "bulles": 6, "force": 0.7},
	"creuser_terre": {"s": 0.26, "montee": 0.02, "chute": 15.0, "grave": 200.0, "aigu": 1900.0, "grains": 8, "choc": [70.0, 0.3], "force": 0.6},
	"creuser_sable": {"s": 0.3, "montee": 0.05, "chute": 12.0, "grave": 1500.0, "aigu": 6000.0, "force": 0.5},
	"creuser_gravier": {"s": 0.28, "montee": 0.015, "chute": 13.0, "grave": 1200.0, "aigu": 6500.0, "grains": 34, "force": 0.6},
	"creuser_neige": {"s": 0.28, "montee": 0.03, "chute": 13.0, "grave": 700.0, "aigu": 3200.0, "grains": 20, "force": 0.5},
	"casser_pierre": {"s": 0.3, "montee": 0.001, "chute": 16.0, "grave": 900.0, "aigu": 7000.0, "choc": [210.0, 0.6], "grains": 14, "force": 0.7},
	"poser_terre": {"s": 0.13, "montee": 0.003, "chute": 34.0, "grave": 120.0, "aigu": 1000.0, "choc": [95.0, 0.6], "force": 0.6},
	"poser_sable": {"s": 0.17, "montee": 0.02, "chute": 22.0, "grave": 1100.0, "aigu": 4200.0, "force": 0.45},
	"poser_pierre": {"s": 0.07, "montee": 0.001, "chute": 60.0, "grave": 1200.0, "aigu": 6000.0, "choc": [420.0, 0.7], "force": 0.6},
	"coup_hache": {"s": 0.2, "montee": 0.001, "chute": 28.0, "grave": 500.0, "aigu": 3600.0, "choc": [170.0, 0.8], "note": [520.0, 0.3], "force": 0.8},
	"casser_bois": {"s": 0.22, "montee": 0.001, "chute": 22.0, "grave": 800.0, "aigu": 4200.0, "grains": 6, "note": [390.0, 0.25], "force": 0.7},
	"coup_pioche": {"s": 0.16, "montee": 0.001, "chute": 34.0, "grave": 900.0, "aigu": 7000.0, "choc": [190.0, 0.5], "note": [1300.0, 0.25], "force": 0.75},
	"frapper_pierre": {"s": 0.09, "montee": 0.001, "chute": 50.0, "grave": 700.0, "aigu": 4000.0, "choc": [240.0, 0.7], "force": 0.55},
	"gratter_terre": {"s": 0.2, "montee": 0.015, "chute": 20.0, "grave": 250.0, "aigu": 2200.0, "grains": 7, "force": 0.5},
	# 0.0.8.70 : arbres et feu. « glisse » : une note qui glisse d'une hauteur à une autre [Hz, Hz, force].
	"arbre_craque": {"s": 1.1, "montee": 0.05, "chute": 2.2, "grave": 500.0, "aigu": 3200.0, "grains": 22, "glisse": [190.0, 85.0, 0.3], "force": 0.6},
	"arbre_tombe": {"s": 1.2, "montee": 0.004, "chute": 4.5, "grave": 120.0, "aigu": 3400.0, "choc": [48.0, 1.0], "grains": 30, "force": 0.85},
	"tronc_tombe": {"s": 0.45, "montee": 0.003, "chute": 11.0, "grave": 110.0, "aigu": 1400.0, "choc": [58.0, 0.9], "grains": 4, "force": 0.75},
	"branche_tombe": {"s": 0.3, "montee": 0.004, "chute": 14.0, "grave": 400.0, "aigu": 3800.0, "choc": [110.0, 0.4], "grains": 9, "force": 0.55},
	"feuilles": {"s": 0.5, "montee": 0.05, "chute": 6.5, "grave": 1500.0, "aigu": 7000.0, "grains": 18, "force": 0.4},
	"feu_allume": {"s": 0.7, "montee": 0.16, "chute": 5.0, "grave": 180.0, "aigu": 2600.0, "grains": 10, "glisse": [90.0, 160.0, 0.2], "force": 0.6},
	"feu_eteint": {"s": 0.9, "montee": 0.02, "chute": 4.5, "grave": 2200.0, "aigu": 8000.0, "grains": 5, "force": 0.4},
	"feu_nourrir": {"s": 0.4, "montee": 0.003, "chute": 9.0, "grave": 300.0, "aigu": 3600.0, "choc": [120.0, 0.5], "grains": 12, "force": 0.6},
	# 0.0.8.72 : inventaire, carnet, barre d'objets (joués sans position : play_ui, volume des menus).
	"inventaire_ouvrir": {"s": 0.35, "montee": 0.06, "chute": 9.0, "grave": 500.0, "aigu": 3000.0, "force": 0.35},
	"inventaire_fermer": {"s": 0.3, "montee": 0.03, "chute": 11.0, "grave": 400.0, "aigu": 2400.0, "force": 0.35},
	"objet_prendre": {"s": 0.14, "montee": 0.01, "chute": 24.0, "grave": 600.0, "aigu": 3200.0, "grains": 3, "force": 0.4},
	"objet_poser": {"s": 0.12, "montee": 0.002, "chute": 34.0, "grave": 150.0, "aigu": 1400.0, "choc": [130.0, 0.5], "force": 0.45},
	"objet_jeter": {"s": 0.3, "montee": 0.08, "chute": 10.0, "grave": 700.0, "aigu": 3600.0, "force": 0.35},
	"carnet_ouvrir": {"s": 0.3, "montee": 0.04, "chute": 12.0, "grave": 800.0, "aigu": 5000.0, "grains": 4, "force": 0.35},
	"carnet_fermer": {"s": 0.16, "montee": 0.003, "chute": 26.0, "grave": 200.0, "aigu": 1800.0, "choc": [110.0, 0.5], "force": 0.4},
	"carnet_page": {"s": 0.28, "montee": 0.05, "chute": 13.0, "grave": 1200.0, "aigu": 6500.0, "grains": 5, "force": 0.3},
	# Le refus, discret : une petite note grave qui descend. La barre d'objets : un tout petit tic.
	"refus": {"s": 0.17, "montee": 0.006, "chute": 16.0, "grave": 100.0, "aigu": 300.0, "glisse": [230.0, 150.0, 0.55], "force": 0.4},
	"barre": {"s": 0.05, "montee": 0.001, "chute": 85.0, "grave": 1400.0, "aigu": 5200.0, "choc": [820.0, 0.3], "force": 0.3},
	# 0.0.8.76 : les gestes (manger, ranger dans une poche ou le sac) et la fabrication, calés sur le moment noté de chaque
	# geste (crafting_ui.gd gesture_impact, first_person_hand.gd impact).
	"croquer": {"s": 0.18, "montee": 0.002, "chute": 20.0, "grave": 1200.0, "aigu": 6500.0, "grains": 12, "force": 0.5},
	# 0.0.9.4 (demande de l'utilisateur) : un écureuil qui grignote, et son petit cri content quand on lui donne ce qu'il aime
	# (recettes de secours : les enregistrements CC0 grignoter_<n>.ogg et ecureuil_content_<n>.ogg passent avant).
	"grignoter": {"s": 0.32, "montee": 0.004, "chute": 12.0, "grave": 1800.0, "aigu": 7500.0, "grains": 16, "force": 0.4},
	# 0.0.9.7 (#249) : l'écureuil râle (petits cris secs en rafale) ; remplacé par un enregistrement s'il y en a un.
	"ecureuil_cri": {"s": 0.45, "montee": 0.004, "chute": 7.0, "grave": 2200.0, "aigu": 7000.0, "grains": 9, "glisse": [3000.0, 2400.0, 0.5], "force": 0.35},
	# 0.0.9.7 (#249) : nature vivante (enregistrements CC0 de BigSoundBank ; ces recettes : secours seulement).
	"oiseau_chant": {"s": 0.5, "montee": 0.01, "chute": 6.0, "grave": 2500.0, "aigu": 7000.0, "glisse": [3200.0, 4200.0, 0.3], "force": 0.25},
	"chouette": {"s": 0.8, "montee": 0.05, "chute": 3.0, "grave": 300.0, "aigu": 1200.0, "glisse": [520.0, 470.0, 0.5], "force": 0.3},
	"rossignol": {"s": 0.6, "montee": 0.01, "chute": 5.0, "grave": 2000.0, "aigu": 6500.0, "glisse": [2600.0, 3600.0, 0.25], "force": 0.25},
	"grillon": {"s": 0.3, "montee": 0.005, "chute": 10.0, "grave": 3800.0, "aigu": 6000.0, "grains": 6, "force": 0.2},
	"oiseau_envol": {"s": 0.5, "montee": 0.01, "chute": 7.0, "grave": 300.0, "aigu": 3000.0, "grains": 10, "force": 0.35},
	"ecureuil_content": {"s": 0.16, "montee": 0.01, "chute": 18.0, "grave": 2500.0, "aigu": 6000.0, "glisse": [2600.0, 3500.0, 0.5], "force": 0.35},
	# 0.0.9.5 : combat (un coup sourd, sans rien de gore), renard et sphères.
	"coup_animal": {"s": 0.16, "montee": 0.002, "chute": 30.0, "grave": 150.0, "aigu": 1500.0, "choc": [95.0, 0.7], "force": 0.6},
	"morsure": {"s": 0.12, "montee": 0.002, "chute": 36.0, "grave": 900.0, "aigu": 4200.0, "grains": 3, "choc": [140.0, 0.4], "force": 0.55},
	"renard_glapit": {"s": 0.22, "montee": 0.01, "chute": 13.0, "grave": 900.0, "aigu": 4000.0, "glisse": [1250.0, 820.0, 0.5], "force": 0.4},
	"renard_content": {"s": 0.24, "montee": 0.03, "chute": 11.0, "grave": 600.0, "aigu": 2400.0, "glisse": [700.0, 900.0, 0.35], "force": 0.3},
	"renifler": {"s": 0.3, "montee": 0.04, "chute": 10.0, "grave": 1600.0, "aigu": 5200.0, "grains": 5, "force": 0.3},
	"sphere_choc": {"s": 0.32, "montee": 0.002, "chute": 10.0, "grave": 400.0, "aigu": 2400.0, "note": [660.0, 0.45], "force": 0.55},
	"sphere_content": {"s": 0.5, "montee": 0.02, "chute": 6.0, "grave": 900.0, "aigu": 3200.0, "glisse": [880.0, 1320.0, 0.4], "force": 0.3},
	# 0.0.9.6 (#326) : rats démons (petit cri aigu qui monte quand ils voient le joueur, couinement en partant), piranhas
	# (morsure mouillée, éclaboussure quand ils sont battus), viande qui grésille sur le feu. Fabriqués ici (aucun fichier) ; le grésillement court (0,6 s, 8 grains) : vite fabriqué au démarrage.
	"rat_cri": {"s": 0.26, "montee": 0.01, "chute": 11.0, "grave": 1400.0, "aigu": 5200.0, "glisse": [1500.0, 2300.0, 0.45], "force": 0.4},
	"rat_couine": {"s": 0.32, "montee": 0.02, "chute": 9.0, "grave": 1300.0, "aigu": 4800.0, "glisse": [2100.0, 1200.0, 0.4], "force": 0.35},
	"piranha_morsure": {"s": 0.18, "montee": 0.002, "chute": 24.0, "grave": 500.0, "aigu": 3800.0, "grains": 4, "bulles": 2, "choc": [160.0, 0.4], "force": 0.55},
	"piranha_battu": {"s": 0.5, "montee": 0.01, "chute": 7.0, "grave": 300.0, "aigu": 3000.0, "bulles": 4, "force": 0.45},
	"griller": {"s": 0.6, "montee": 0.1, "chute": 5.0, "grave": 2400.0, "aigu": 9000.0, "grains": 8, "force": 0.35},
	"sphere_eclate": {"s": 0.9, "montee": 0.05, "chute": 4.0, "grave": 1200.0, "aigu": 7000.0, "grains": 14, "glisse": [990.0, 1760.0, 0.35], "force": 0.4},
	"ranger": {"s": 0.22, "montee": 0.04, "chute": 12.0, "grave": 600.0, "aigu": 3800.0, "force": 0.35},
	"tailler": {"s": 0.1, "montee": 0.001, "chute": 45.0, "grave": 1500.0, "aigu": 8000.0, "choc": [600.0, 0.5], "note": [2200.0, 0.3], "grains": 4, "force": 0.6},
	"fendre": {"s": 0.3, "montee": 0.002, "chute": 14.0, "grave": 500.0, "aigu": 4500.0, "choc": [140.0, 0.6], "grains": 14, "force": 0.65},
	"ecorcer": {"s": 0.35, "montee": 0.06, "chute": 8.0, "grave": 900.0, "aigu": 5500.0, "grains": 10, "force": 0.4},
	"casser_coque": {"s": 0.12, "montee": 0.001, "chute": 40.0, "grave": 900.0, "aigu": 5500.0, "choc": [300.0, 0.5], "grains": 5, "force": 0.55},
	# 0.0.9.26 (#382) : une fine ficelle qu'on noue (enregistrée : ficelle_1 à 3 ; ceci en secours).
	"ficelle": {"s": 0.18, "montee": 0.02, "chute": 16.0, "grave": 1800.0, "aigu": 6500.0, "grains": 10, "force": 0.25},
	"serrer_lien": {"s": 0.2, "montee": 0.03, "chute": 14.0, "grave": 700.0, "aigu": 3500.0, "glisse": [300.0, 420.0, 0.15], "force": 0.35},
	"tresser": {"s": 0.25, "montee": 0.04, "chute": 12.0, "grave": 1200.0, "aigu": 5000.0, "grains": 6, "force": 0.3},
	"assembler": {"s": 0.12, "montee": 0.001, "chute": 34.0, "grave": 500.0, "aigu": 4000.0, "choc": [220.0, 0.4], "note": [700.0, 0.2], "force": 0.5},
	# 0.0.8.77 : nager (une brasse), plonger (la tête passe sous l'eau), émerger, sortir de l'eau (ruissellement), bulles
	# sous l'eau, gouttes dans les grottes.
	"nage": {"s": 0.45, "montee": 0.05, "chute": 8.0, "grave": 250.0, "aigu": 2600.0, "bulles": 3, "force": 0.45},
	"plonger": {"s": 0.5, "montee": 0.01, "chute": 7.0, "grave": 150.0, "aigu": 1500.0, "bulles": 5, "force": 0.55},
	"emerger": {"s": 0.45, "montee": 0.01, "chute": 8.0, "grave": 400.0, "aigu": 3600.0, "bulles": 3, "force": 0.5},
	"sortir_eau": {"s": 0.8, "montee": 0.02, "chute": 4.5, "grave": 900.0, "aigu": 5000.0, "grains": 14, "force": 0.4},
	"bulles": {"s": 0.5, "montee": 0.01, "chute": 6.0, "grave": 100.0, "aigu": 600.0, "bulles": 6, "force": 0.5},
	"goutte": {"s": 0.22, "montee": 0.001, "chute": 30.0, "grave": 800.0, "aigu": 3000.0, "bulles": 1, "force": 0.45},
	# 0.0.8.80 (#282, #284) : feuillage des arbres et récolte (enregistrés ; ceux-ci seulement si les fichiers manquent).
	"feuillage": {"s": 0.5, "montee": 0.06, "chute": 6.0, "grave": 1500.0, "aigu": 7000.0, "grains": 14, "force": 0.35},
	"chute_feuillage": {"s": 0.8, "montee": 0.02, "chute": 4.0, "grave": 1200.0, "aigu": 7000.0, "grains": 30, "force": 0.5},
	"tirer_tiges": {"s": 0.3, "montee": 0.02, "chute": 10.0, "grave": 1800.0, "aigu": 6500.0, "grains": 8, "force": 0.3},
	"arracher": {"s": 0.25, "montee": 0.005, "chute": 14.0, "grave": 900.0, "aigu": 5000.0, "grains": 10, "force": 0.45},
	"arracher_liane": {"s": 0.6, "montee": 0.01, "chute": 6.0, "grave": 600.0, "aigu": 4500.0, "grains": 16, "force": 0.45},
	# 0.0.8.83 : une arme fend l'air (estoc, coup de gourdin) ; 0.0.8.84 : l'épieu lancé file, se plante (bois, terre),
	# tombe sur la pierre. 0.0.8.86 : enregistrements CC0 (fichiers souffle_arme_1… ; ceux-ci ne servent plus que s'ils
	# manquent).
	"souffle_arme": {"s": 0.32, "montee": 0.13, "chute": 11.0, "grave": 300.0, "aigu": 1600.0, "glisse": [170.0, 120.0, 0.06], "force": 0.45},
	"lancer": {"s": 0.5, "montee": 0.16, "chute": 7.0, "grave": 250.0, "aigu": 1300.0, "glisse": [150.0, 100.0, 0.05], "force": 0.45},
	"epieu_plante": {"s": 0.22, "montee": 0.001, "chute": 24.0, "grave": 180.0, "aigu": 1800.0, "choc": [95.0, 0.8], "note": [260.0, 0.25], "force": 0.7},
	"epieu_pierre": {"s": 0.18, "montee": 0.001, "chute": 30.0, "grave": 700.0, "aigu": 4500.0, "choc": [260.0, 0.6], "note": [900.0, 0.2], "force": 0.6},
	# 0.0.8.89 (#291, #292) : enregistrés (BigSoundBank, CC0) ; ceux-ci seulement en secours.
	"mal": {"s": 0.2, "montee": 0.004, "chute": 20.0, "grave": 120.0, "aigu": 900.0, "choc": [80.0, 0.7], "force": 0.6},
	"piqure": {"s": 0.15, "montee": 0.002, "chute": 26.0, "grave": 2500.0, "aigu": 7000.0, "grains": 8, "force": 0.35},
	"outil_casse": {"s": 0.3, "montee": 0.001, "chute": 16.0, "grave": 700.0, "aigu": 4000.0, "grains": 5, "note": [330.0, 0.25], "force": 0.7},
	"sac_casse": {"s": 0.3, "montee": 0.01, "chute": 12.0, "grave": 1500.0, "aigu": 6000.0, "grains": 12, "force": 0.4},
	# 0.0.9.8 (#60) : Brioche (enregistrements CC0 brioche_miaou_<n>.ogg et brioche_feule_<n>.ogg ; ceux-ci en secours).
	"brioche_miaou": {"s": 0.5, "montee": 0.04, "chute": 6.0, "grave": 500.0, "aigu": 2500.0, "glisse": [700.0, 520.0, 0.4], "force": 0.3},
	"brioche_feule": {"s": 0.7, "montee": 0.03, "chute": 5.0, "grave": 2200.0, "aigu": 8000.0, "force": 0.35},
	# 0.0.9.10 (#60) : Brioche céleste (fabriqués ici, aucun fichier) : la couronne qui scintille, le bâton qui frappe le sol,
	# l'aura qui monte, l'éclair (un claquement clair, puis un grondement doux, pas effrayant) et son départ.
	"celeste_couronne": {"s": 0.6, "montee": 0.02, "chute": 6.0, "grave": 2500.0, "aigu": 9000.0, "grains": 6, "glisse": [1760.0, 2640.0, 0.3], "force": 0.3},
	"celeste_baton": {"s": 0.35, "montee": 0.001, "chute": 16.0, "grave": 200.0, "aigu": 2400.0, "choc": [90.0, 0.8], "note": [880.0, 0.25], "force": 0.65},
	"celeste_aura": {"s": 1.0, "montee": 0.3, "chute": 3.0, "grave": 600.0, "aigu": 5000.0, "glisse": [440.0, 880.0, 0.35], "force": 0.35},
	"celeste_eclair": {"s": 0.9, "montee": 0.001, "chute": 4.0, "grave": 150.0, "aigu": 7000.0, "choc": [55.0, 0.8], "grains": 18, "force": 0.7},
	# 0.0.9.11 (#189) : le pic : son tambour (une rafale rapide de petits coups secs sur l'écorce) et son petit cri.
	"pic_tambour": {"s": 0.75, "montee": 0.001, "chute": 2.5, "grave": 500.0, "aigu": 3200.0, "grains": 16, "choc": [420.0, 0.5], "force": 0.45},
	"pic_cri": {"s": 0.22, "montee": 0.004, "chute": 14.0, "grave": 2400.0, "aigu": 7000.0, "glisse": [3600.0, 2900.0, 0.4], "force": 0.3},
	# 0.1.2.2 (#293) : boutons des menus (enregistrés, CC0 : dossier « menus » ; ceux-ci seulement en secours).
	"menu_survol": {"s": 0.05, "montee": 0.001, "chute": 90.0, "grave": 400.0, "aigu": 2500.0, "choc": [700.0, 0.4], "force": 0.25},
	"menu_clic": {"s": 0.08, "montee": 0.001, "chute": 60.0, "grave": 500.0, "aigu": 4000.0, "choc": [1100.0, 0.6], "force": 0.5},
	"menu_retour": {"s": 0.12, "montee": 0.001, "chute": 45.0, "grave": 300.0, "aigu": 2800.0, "choc": [750.0, 0.6], "force": 0.5},
	"celeste_depart": {"s": 0.6, "montee": 0.05, "chute": 5.0, "grave": 1500.0, "aigu": 8000.0, "glisse": [1320.0, 2640.0, 0.3], "force": 0.3},
}
# 0.0.8.70 : sons en boucle (bus « Ambiance »), fabriqués quand il n'y a pas de fichier <nom>.ogg : durée (s), bruit
# gardé entre « grave » et « aigu » (Hz), houle (variations lentes du volume : [nombre par boucle, part]), pétillements
# par seconde (feu) ou clapotis par seconde (eau), force.
# 0.0.9.7 : chants entiers (quelques secondes), plus longs que les autres clips.
# 0.0.9.8 : le grognement de Brioche (1,5 à 2,2 s).
# 0.0.9.26 (#376) : la rafale de tambour du pic (1,3 à 2,1 s) et son cri entier (1,75 s).
const LONG_CALLS := ["oiseau_chant", "chouette", "rossignol", "brioche_feule", "pic_tambour", "pic_cri"]

const MADE_LOOPS := {
	"feu_boucle": {"s": 5.0, "grave": 60.0, "aigu": 700.0, "houle": [7, 0.35], "petille": 9.0, "force": 0.55},
	"torche_boucle": {"s": 4.0, "grave": 120.0, "aigu": 1100.0, "houle": [36, 0.3], "petille": 2.0, "force": 0.4},
	"eau_riviere": {"s": 6.0, "grave": 350.0, "aigu": 5200.0, "houle": [5, 0.25], "clapote": 7.0, "force": 0.5},
	"eau_lac": {"s": 8.0, "grave": 200.0, "aigu": 1600.0, "houle": [3, 0.7], "clapote": 1.2, "force": 0.4},
	# 0.0.8.77 : autour de soi (set_bed) : sous l'eau (grondement sourd) et dans une grotte (souffle sourd).
	"sous_eau": {"s": 6.0, "grave": 40.0, "aigu": 400.0, "houle": [3, 0.4], "clapote": 0.5, "force": 0.5},
	"grotte": {"s": 8.0, "grave": 50.0, "aigu": 500.0, "houle": [2, 0.5], "force": 0.35},
	# 0.0.9.7 (#249) : grillons la nuit (secours : un bruissement aigu qui pulse ; l'enregistrement CC0 passe avant).
	"grillons_nuit": {"s": 6.0, "grave": 3800.0, "aigu": 6500.0, "houle": [30, 0.6], "force": 0.25},
	# 0.0.9.8 (#60) : le ronron de Brioche (secours : un grondement grave qui va et vient ; l'enregistrement CC0 passe avant).
	"brioche_ronron": {"s": 4.0, "grave": 30.0, "aigu": 260.0, "houle": [8, 0.6], "force": 0.35},
}
const LOOP_VOICES := 3
static var _streams := {}
static var _loop_streams := {}

var _voices: Array = []
var _next := 0
# Derniers sons joués (pour les tests), du plus ancien au plus récent.
var played: Array = []

# Les quatre bus (créés une fois, sous le bus principal).
static func setup_buses() -> void:
	for bus: String in BUSES:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			var index := AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, bus)
			AudioServer.set_bus_send(index, "Master")

# Volumes en pour cent (0 : muet) ; master : le volume général, par-dessus tous les autres.
static func set_volumes(music: float, effects: float, ambience: float, animals := 80.0, master := 100.0) -> void:
	setup_buses()
	# Le bus principal n'est jamais « coupé » (mute) : à 0, il descend à −80 dB (les mesures, tools/, le coupent elles-mêmes).
	AudioServer.set_bus_volume_db(0, linear_to_db(clampf(master, 0.01, 100.0) / 100.0))
	var levels := [music, effects, ambience, animals]
	for index in range(BUSES.size()):
		var bus := AudioServer.get_bus_index(BUSES[index])
		AudioServer.set_bus_mute(bus, float(levels[index]) <= 0.0)
		AudioServer.set_bus_volume_db(bus, linear_to_db(clampf(float(levels[index]), 1.0, 100.0) / 100.0))

static func volume_of(bus_name: String) -> float:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus < 0 or AudioServer.is_bus_mute(bus):
		return 0.0
	return db_to_linear(AudioServer.get_bus_volume_db(bus)) * 100.0

# Le bus d'un son : « Animaux » pour ceux des animaux, sinon celui demandé.
static func bus_of(sound: String, bus: String) -> String:
	return "Animaux" if sound in FOLDERS.animaux or sound in MADE_ANIMALS else bus

static func has(sound: String) -> bool:
	return MADE.has(sound) or ResourceLoader.exists(path_of(sound) + "_1.ogg")

# Vrai : ce son vient de fichiers (sinon il est fabriqué ici).
static func from_files(sound: String) -> bool:
	return ResourceLoader.exists(path_of(sound) + "_1.ogg")

# Les variantes d'un son : ses fichiers (<nom>_1.ogg, <nom>_2.ogg…) s'ils existent, sinon fabriquées.
static func variants(sound: String) -> Array:
	if _streams.has(sound):
		return _streams[sound]
	var early := _take_prepared(sound)
	if early.is_empty():
		early = _take_files(sound)
	if not early.is_empty():
		_streams[sound] = early
		return early
	var made := _read_files(sound)
	if made.is_empty() and MADE.has(sound):
		for index in range(VARIANTS):
			made.append(make(MADE[sound], hash(sound) + index * 7919))
	_streams[sound] = made
	return made

static func _read_files(sound: String) -> Array:
	var made := []
	for index in range(1, 9):
		var path := "%s_%d.ogg" % [path_of(sound), index]
		if not ResourceLoader.exists(path):
			break
		made.append(load(path))
	return made

# La boucle d'un son, si elle a un fichier.
static func _read_loop(sound: String) -> AudioStream:
	var path := path_of(sound) + ".ogg"
	if not ResourceLoader.exists(path):
		return null
	var stream: AudioStream = load(path)
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	return stream

# --- 0.0.8.96 (#307, S6) : sons fabriqués prêts d'avance ---
# Fabriquer un son prend 5 à 80 ms (69 à 82 ms mesurés pour « creuser_sable » sur un PC bon marché) : à l'ouverture d'un
# monde, tous les sons sans fichier (et les boucles) sont fabriqués par un fil de calcul (un autre cœur). Mêmes sons au
# point près (même graine). Pas encore prêt quand il faut le jouer : fabriqué ici comme avant. Sans fils de calcul (Web
# sans « threads ») : un son par image (prepare_step).
# 0.0.9.54 (optimisation : le premier son en fichiers de chaque sorte se lisait en plein jeu, 5 à 26 ms) : le même fil lit ensuite
# les fichiers (_prepared_files : à part, leur nombre de variantes change d'un son à l'autre) et leurs boucles.
static var _prepared := {}
static var _prepared_files := {}
static var _prepared_loops := {}
static var _prepare_lock := Mutex.new()
static var _prepare_task := -1
# 0.1.3.9 (#486) : un fil à lui, plus une tâche du moteur (WorkerThreadPool) : load() y laissait d'autres tâches en attente, réveillées à la fermeture du jeu, et le moteur
# plantait en s'arrêtant (PC à 4 fils de calcul ou moins). Le Web ne se ferme pas, et ses fils sont comptés : il garde la tâche.
static var _prepare_thread: Thread = null
static var _prepare_queue: Array = []

# Les sons qui seront fabriqués (pas de fichier, pas encore faits).
static func to_prepare() -> Array:
	var list := []
	for sound: String in MADE:
		if not _streams.has(sound) and not from_files(sound):
			list.append(sound)
	for sound: String in MADE_LOOPS:
		if not _loop_streams.has(sound) and not ResourceLoader.exists(path_of(sound) + ".ogg"):
			list.append("@" + sound)
	return list

static func prepare() -> void:
	if _prepare_task >= 0 or _prepare_thread != null or not _prepare_queue.is_empty():
		return
	if OS.has_feature("threads"):
		# La liste aussi (recherche des fichiers : 8 ms) est faite par le fil de calcul.
		if OS.has_feature("web"):
			_prepare_task = WorkerThreadPool.add_task(_prepare_all, false, "Sons prêts d'avance")
		else:
			_prepare_thread = Thread.new()
			_prepare_thread.start(_prepare_all, Thread.PRIORITY_LOW)
		return
	var list := to_prepare()
	# Sans fils de calcul : une variante (ou une boucle) par image, jamais plus de quelques ms d'un coup.
	for name: String in list:
		if name.begins_with("@"):
			_prepare_queue.append(name)
		else:
			for index in range(VARIANTS):
				_prepare_queue.append("%s|%d" % [name, index])

static func _prepare_all() -> void:
	# Sans lire _streams (tenu par le jeu) : un son déjà fait est fabriqué une 2e fois pour rien, sans effet.
	for sound: String in MADE:
		if _prepare_stopping():
			return
		if not from_files(sound):
			_prepare_one(sound)
	for sound: String in MADE_LOOPS:
		if _prepare_stopping():
			return
		if not ResourceLoader.exists(path_of(sound) + ".ogg"):
			_prepare_one("@" + sound)
	for folder: String in FOLDERS:
		for sound: String in FOLDERS[folder]:
			if _prepare_stopping():
				return
			_prepare_files(sound)

# 0.0.9.21 : un monde fermé tout de suite après l'ouverture n'attend plus la préparation de tous les sons (0,7 s) :
# elle s'arrête au son en cours ; le monde suivant refait ce qui manque.
static var _prepare_stop := false

static func _prepare_stopping() -> bool:
	_prepare_lock.lock()
	var stopping := _prepare_stop
	_prepare_lock.unlock()
	return stopping

static func stop_preparing() -> void:
	if _prepare_task < 0 and _prepare_thread == null:
		return
	_prepare_lock.lock()
	_prepare_stop = true
	_prepare_lock.unlock()
	wait_prepared()
	_prepare_lock.lock()
	_prepare_stop = false
	_prepare_lock.unlock()

static func _prepare_one(name: String) -> void:
	if name.contains("|"):
		var parts := name.split("|")
		var variant := make(MADE[parts[0]], hash(parts[0]) + int(parts[1]) * 7919)
		_prepare_lock.lock()
		var list: Array = _prepared.get(parts[0], [])
		list.append(variant)
		_prepared[parts[0]] = list
		_prepare_lock.unlock()
		return
	if name.begins_with("@"):
		var sound := name.substr(1)
		var stream := make_loop(MADE_LOOPS[sound], hash(sound))
		_prepare_lock.lock()
		_prepared_loops[sound] = stream
		_prepare_lock.unlock()
		return
	var made := []
	for index in range(VARIANTS):
		made.append(make(MADE[name], hash(name) + index * 7919))
	_prepare_lock.lock()
	_prepared[name] = made
	_prepare_lock.unlock()

static func _prepare_files(sound: String) -> void:
	var made := _read_files(sound)
	var loop := _read_loop(sound)
	_prepare_lock.lock()
	if not made.is_empty():
		_prepared_files[sound] = made
	if loop != null:
		_prepared_loops[sound] = loop
	_prepare_lock.unlock()

static func _take_files(sound: String) -> Array:
	_prepare_lock.lock()
	var list: Array = _prepared_files.get(sound, [])
	_prepared_files.erase(sound)
	_prepare_lock.unlock()
	return list

# Web sans fils de calcul : un son de plus à chaque image (appelé par _process).
static func prepare_step() -> void:
	if _prepare_queue.is_empty():
		return
	var name: String = _prepare_queue.pop_front()
	var key := name.substr(1) if name.begins_with("@") else name.get_slice("|", 0)
	if (name.begins_with("@") and _loop_streams.has(key)) or (not name.begins_with("@") and _streams.has(key)):
		return
	_prepare_one(name)

# Vrai : tout est prêt (pour les tests et les mesures).
static func prepared_done() -> bool:
	if (_prepare_task >= 0 and not WorkerThreadPool.is_task_completed(_prepare_task)) or (_prepare_thread != null and _prepare_thread.is_alive()):
		return false
	return _prepare_queue.is_empty()

static func wait_prepared() -> void:
	if _prepare_thread != null:
		_prepare_thread.wait_to_finish()
		_prepare_thread = null
	if _prepare_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_prepare_task)
		_prepare_task = -1

static func _take_prepared(sound: String) -> Array:
	_prepare_lock.lock()
	var list: Array = _prepared.get(sound, [])
	_prepared.erase(sound)
	_prepare_lock.unlock()
	# Variantes pas toutes prêtes (Web, une par image) : le son est fabriqué en entier, comme avant.
	return list if list.size() == VARIANTS else []

static func _take_prepared_loop(sound: String) -> AudioStream:
	_prepare_lock.lock()
	var stream: AudioStream = _prepared_loops.get(sound)
	_prepared_loops.erase(sound)
	_prepare_lock.unlock()
	return stream

# Un son fabriqué : du bruit gardé entre deux hauteurs, qui monte vite et retombe ; un choc sourd, une résonance, des
# grains (craquements) ou des bulles (eau) selon la matière.
static func make(spec: Dictionary, seed_value: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var seconds: float = float(spec.s) * rng.randf_range(0.9, 1.12)
	var length := int(RATE * seconds)
	var data := PackedByteArray()
	data.resize(length * 2)
	var rise: float = maxf(float(spec.get("montee", 0.002)), 0.0005)
	var fall: float = float(spec.get("chute", 20.0)) * rng.randf_range(0.9, 1.1)
	var keep_low := 1.0 - exp(-TAU * float(spec.get("aigu", 4000.0)) * rng.randf_range(0.9, 1.1) / RATE)
	var cut_low := 1.0 - exp(-TAU * float(spec.get("grave", 200.0)) / RATE)
	var thump: Array = spec.get("choc", [0.0, 0.0])
	var ring: Array = spec.get("note", [0.0, 0.0])
	var thump_hz: float = float(thump[0]) * rng.randf_range(0.92, 1.08)
	var ring_hz: float = float(ring[0]) * rng.randf_range(0.94, 1.06)
	var glide: Array = spec.get("glisse", [0.0, 0.0, 0.0])
	var glide_turn := 0.0
	var grains := []
	for index in range(int(spec.get("grains", 0))):
		grains.append([rng.randf_range(0.0, seconds * 0.8), rng.randf_range(0.3, 1.0), rng.randf_range(250.0, 700.0)])
	var bubbles := []
	for index in range(int(spec.get("bulles", 0))):
		bubbles.append([rng.randf_range(0.0, seconds * 0.6), rng.randf_range(300.0, 800.0), rng.randf_range(0.2, 0.5)])
	var smooth := 0.0
	var slow := 0.0
	for index in range(length):
		var t := float(index) / RATE
		var shape := minf(t / rise, 1.0) * exp(-maxf(t - rise, 0.0) * fall)
		var noise := rng.randf_range(-1.0, 1.0)
		smooth += keep_low * (noise - smooth)
		slow += cut_low * (smooth - slow)
		var sample := (smooth - slow) * shape * 1.6
		if thump_hz > 0.0:
			sample += sin(TAU * thump_hz * t * (1.0 - t * 1.5)) * float(thump[1]) * exp(-t * 34.0)
		if ring_hz > 0.0:
			sample += sin(TAU * ring_hz * t) * float(ring[1]) * exp(-t * 55.0)
		if float(glide[2]) > 0.0:
			glide_turn += TAU * lerpf(float(glide[0]), float(glide[1]), t / seconds) / RATE
			sample += sin(glide_turn) * float(glide[2]) * shape
		for grain: Array in grains:
			var since: float = t - float(grain[0])
			if since >= 0.0 and since < 0.02:
				sample += rng.randf_range(-1.0, 1.0) * float(grain[1]) * exp(-since * float(grain[2])) * 0.7
		for bubble: Array in bubbles:
			var since: float = t - float(bubble[0])
			if since >= 0.0 and since < 0.09:
				sample += sin(TAU * float(bubble[1]) * since * (1.0 + since * 9.0)) * float(bubble[2]) * sin(PI * since / 0.09)
		data.encode_s16(index * 2, int(clampf(sample * float(spec.get("force", 0.6)), -1.0, 1.0) * 30000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream

# --- 0.0.8.70 : sons en boucle (feu, torche, rivière, lac) ---
static func has_loop(sound: String) -> bool:
	return MADE_LOOPS.has(sound) or ResourceLoader.exists(path_of(sound) + ".ogg")

# Le son en boucle : son fichier <nom>.ogg s'il existe, sinon fabriqué (sa fin se fond dans son début : pas de couture).
static func loop_stream(sound: String) -> AudioStream:
	if _loop_streams.has(sound):
		return _loop_streams[sound]
	var stream: AudioStream = _take_prepared_loop(sound)
	if stream != null:
		_loop_streams[sound] = stream
		return stream
	stream = _read_loop(sound)
	if stream == null and MADE_LOOPS.has(sound):
		stream = make_loop(MADE_LOOPS[sound], hash(sound))
	_loop_streams[sound] = stream
	return stream

static func make_loop(spec: Dictionary, seed_value: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var seconds := float(spec.s)
	var blend := int(RATE * 0.4)
	var length := int(RATE * seconds)
	var total := length + blend
	var keep_low := 1.0 - exp(-TAU * float(spec.get("aigu", 3000.0)) / RATE)
	var cut_low := 1.0 - exp(-TAU * float(spec.get("grave", 100.0)) / RATE)
	var swell: Array = spec.get("houle", [1, 0.0])
	var swell_shift := rng.randf() * TAU
	# Pétillements (feu) et clapotis (eau) : de petits événements au hasard.
	var pops := []
	for index in range(int(float(spec.get("petille", 0.0)) * seconds)):
		pops.append([rng.randf_range(0.0, seconds), rng.randf_range(0.25, 1.0), rng.randf_range(300.0, 900.0), 0.0])
	for index in range(int(float(spec.get("clapote", 0.0)) * seconds)):
		pops.append([rng.randf_range(0.0, seconds), rng.randf_range(0.15, 0.45), rng.randf_range(350.0, 900.0), 1.0])
	var samples := PackedFloat32Array()
	samples.resize(total)
	var smooth := 0.0
	var slow := 0.0
	for index in range(total):
		var t := float(index) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		smooth += keep_low * (noise - smooth)
		slow += cut_low * (smooth - slow)
		var level := 1.0 - float(swell[1]) * (0.5 + 0.5 * sin(TAU * float(swell[0]) * t / seconds + swell_shift)) - float(swell[1]) * 0.3 * (0.5 + 0.5 * sin(TAU * (float(swell[0]) * 2.0 + 1.0) * t / seconds))
		samples[index] = (smooth - slow) * 2.2 * level
	for pop: Array in pops:
		var start := int(float(pop[0]) * RATE)
		if float(pop[3]) < 0.5:
			# Un pétillement : un petit éclat de bruit très bref.
			for step in range(int(RATE * 0.012)):
				var at := (start + step) % total
				samples[at] += rng.randf_range(-1.0, 1.0) * float(pop[1]) * exp(-float(step) / RATE * float(pop[2]))
		else:
			# Un clapotis : une petite note qui monte.
			var span := int(RATE * 0.07)
			for step in range(span):
				var at := (start + step) % total
				var since := float(step) / RATE
				samples[at] += sin(TAU * float(pop[2]) * since * (1.0 + since * 8.0)) * float(pop[1]) * sin(PI * float(step) / span)
	# La fin se fond dans le début.
	var data := PackedByteArray()
	data.resize(length * 2)
	for index in range(length):
		var sample := samples[index]
		if index < blend:
			var share := float(index) / blend
			sample = sample * share + samples[length + index] * (1.0 - share)
		data.encode_s16(index * 2, int(clampf(sample * float(spec.get("force", 0.5)), -1.0, 1.0) * 30000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = length
	return stream

var _loops := {}

# Où ce son en boucle doit s'entendre maintenant (places : au plus LOOP_VOICES endroits, les plus proches d'abord ;
# aucune : il s'éteint en douceur). volume_db : plus fort ou plus faible ; reach : distance où il se perd (m).
func set_loop(sound: String, places: Array, volume_db: float = 0.0, reach: float = 30.0) -> void:
	if not has_loop(sound):
		return
	if not _loops.has(sound):
		if places.is_empty():
			return
		_loops[sound] = []
	var voices: Array = _loops[sound]
	while voices.size() < mini(places.size(), LOOP_VOICES):
		var voice := AudioStreamPlayer3D.new()
		voice.bus = bus_of(sound, "Ambiance")
		voice.stream = loop_stream(sound)
		voice.unit_size = 4.0
		voice.volume_db = -60.0
		voice.set_meta("gain", 0.0)
		add_child(voice)
		voices.append(voice)
	for index in range(voices.size()):
		var voice: AudioStreamPlayer3D = voices[index]
		if index < places.size():
			voice.global_position = places[index]
			voice.max_distance = reach
			voice.set_meta("wanted", db_to_linear(volume_db))
			if not voice.playing:
				voice.play(randf() * maxf(voice.stream.get_length() - 0.1, 0.0) if voice.stream != null else 0.0)
		else:
			voice.set_meta("wanted", 0.0)

# Nombre d'endroits où ce son en boucle s'entend en ce moment (pour les tests).
func loop_count(sound: String) -> int:
	var count := 0
	for voice: AudioStreamPlayer3D in _loops.get(sound, []):
		if float(voice.get_meta("wanted", 0.0)) > 0.0:
			count += 1
	return count

# --- 0.0.8.77 : sons tout autour de soi (sous l'eau, dans une grotte), sans position, bus « Ambiance » ---
var _beds := {}

# Ce son en boucle s'entend tout autour de soi à ce volume (0 : il s'éteint en douceur).
func set_bed(sound: String, gain: float) -> void:
	if not has_loop(sound):
		return
	if not _beds.has(sound):
		if gain <= 0.0 or not is_inside_tree():
			return
		var voice := AudioStreamPlayer.new()
		voice.bus = "Ambiance"
		voice.stream = loop_stream(sound)
		voice.volume_db = -60.0
		voice.set_meta("gain", 0.0)
		add_child(voice)
		_beds[sound] = voice
	(_beds[sound] as AudioStreamPlayer).set_meta("wanted", maxf(gain, 0.0))

# Son volume voulu maintenant (pour les tests).
func bed_gain(sound: String) -> float:
	return float((_beds[sound] as AudioStreamPlayer).get_meta("wanted", 0.0)) if _beds.has(sound) else 0.0

# Sous l'eau (amount 0 à 1) : les effets et l'ambiance sont étouffés (les aigus coupés) ; la musique et les menus non.
const MUFFLE_BUSES := ["Effets", "Ambiance", "Animaux"]
const MUFFLE_LOW_HZ := 650.0
static var muffle := 0.0
# 0.1.2.2 (#290) : interrupteurs de Paramètres → Son.
static var water_muffle := true
static var cave_echo := true

static func set_muffle(amount: float) -> void:
	setup_buses()
	muffle = clampf(amount, 0.0, 1.0)
	var heard := muffle if water_muffle else 0.0
	for name: String in MUFFLE_BUSES:
		var bus := AudioServer.get_bus_index(name)
		var filter: AudioEffectLowPassFilter = null
		for index in range(AudioServer.get_bus_effect_count(bus)):
			if AudioServer.get_bus_effect(bus, index) is AudioEffectLowPassFilter:
				filter = AudioServer.get_bus_effect(bus, index)
		if filter == null:
			if heard <= 0.0:
				continue
			filter = AudioEffectLowPassFilter.new()
			AudioServer.add_bus_effect(bus, filter)
		filter.cutoff_hz = lerpf(20000.0, MUFFLE_LOW_HZ, pow(heard, 0.5))
		AudioServer.set_bus_effect_enabled(bus, _effect_index(bus, filter), heard > 0.0)

static func _effect_index(bus: int, effect: AudioEffect) -> int:
	for index in range(AudioServer.get_bus_effect_count(bus)):
		if AudioServer.get_bus_effect(bus, index) == effect:
			return index
	return 0

# --- 0.1.2.2 (#290) : son étouffé sous l'eau et écho des grottes, à garder ou non ---
# Dans un navigateur, Godot joue les sons en « samples », qui n'ont aucun effet : les interrupteurs n'y sont pas montrés.
static func has_effects() -> bool:
	return not OS.has_feature("web") or int(ProjectSettings.get_setting("audio/general/default_playback_type.web", 1)) != 1

static func set_effects(under_water: bool, in_caves: bool) -> void:
	water_muffle = under_water
	cave_echo = in_caves
	set_muffle(muffle)
	for bus_name: String in MUFFLE_BUSES:
		var bus := AudioServer.get_bus_index(bus_name)
		for index in range(AudioServer.get_bus_effect_count(bus)):
			if AudioServer.get_bus_effect(bus, index) is AudioEffectReverb:
				AudioServer.set_bus_effect_enabled(bus, index, cave_echo)

# La réverbération des grottes est posée par la partie sur « Effets » et « Ambiance » (world_survival.gd, _update_cave_sound) :
# dès qu'elle est là, les animaux l'ont aussi, et elle suit l'interrupteur. Retirée avec la partie (_exit_tree).
var _echo: AudioEffectReverb

func _find_echo() -> void:
	var from := AudioServer.get_bus_index("Effets")
	for index in range(AudioServer.get_bus_effect_count(from)):
		_echo = AudioServer.get_bus_effect(from, index) as AudioEffectReverb
		if _echo != null:
			AudioServer.add_bus_effect(AudioServer.get_bus_index("Animaux"), _echo)
			set_effects(water_muffle, cave_echo)
			return

func _remove_echo() -> void:
	var bus := AudioServer.get_bus_index("Animaux")
	for index in range(AudioServer.get_bus_effect_count(bus) - 1, -1, -1):
		if AudioServer.get_bus_effect(bus, index) == _echo:
			AudioServer.remove_bus_effect(bus, index)
	_echo = null

func _process(delta: float) -> void:
	prepare_step()
	if _echo == null:
		_find_echo()
	for sound: String in _beds:
		var bed: AudioStreamPlayer = _beds[sound]
		var level := move_toward(float(bed.get_meta("gain", 0.0)), float(bed.get_meta("wanted", 0.0)), delta * 1.2)
		bed.set_meta("gain", level)
		bed.volume_db = linear_to_db(maxf(level, 0.001))
		if level <= 0.0 and bed.playing:
			bed.stop()
		elif level > 0.0 and not bed.playing:
			bed.play(randf() * maxf(bed.stream.get_length() - 0.1, 0.0) if bed.stream != null else 0.0)
	# Les boucles montent et s'éteignent en douceur (jamais de coupure nette).
	for sound: String in _loops:
		for voice: AudioStreamPlayer3D in _loops[sound]:
			var gain := move_toward(float(voice.get_meta("gain", 0.0)), float(voice.get_meta("wanted", 0.0)), delta * 1.6)
			voice.set_meta("gain", gain)
			voice.volume_db = linear_to_db(maxf(gain, 0.001))
			if gain <= 0.0 and voice.playing:
				voice.stop()

# --- 0.0.8.72 : sons de l'inventaire, du carnet et de la barre d'objets ---
# Sans position (on les entend toujours pareil), au volume des menus (Paramètres → Son → Volume des menus), même pendant
# la pause. Peu de voix : un son d'interface en chasse un autre.
const UI_VOICES := 4
static var ui_gain := 0.6
var _ui_voices: Array = []
var _ui_next := 0

# Volume des menus, en pour cent (0 : muet).
static func set_ui_volume(percent: float) -> void:
	ui_gain = clampf(percent, 0.0, 100.0) / 100.0

func play_ui(sound: String, volume_db: float = 0.0) -> void:
	if not has(sound):
		return
	played.append(sound)
	if played.size() > 60:
		played.pop_front()
	var list := variants(sound)
	if list.is_empty() or _ui_voices.is_empty() or ui_gain <= 0.0 or not is_inside_tree():
		return
	var voice: AudioStreamPlayer = _ui_voices[_ui_next]
	_ui_next = (_ui_next + 1) % _ui_voices.size()
	voice.stream = list[randi() % list.size()]
	voice.pitch_scale = randf_range(0.96, 1.05)
	voice.volume_db = volume_db + linear_to_db(ui_gain)
	voice.play()

func _exit_tree() -> void:
	stop_preparing()
	if _echo != null:
		_remove_echo()

func _ready() -> void:
	name = "Sons"
	setup_buses()
	# 0.0.8.96 : les sons fabriqués, prêts avant d'être joués.
	prepare()
	# Les sons d'interface et les boucles continuent pendant la pause.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for index in range(UI_VOICES):
		var ui_voice := AudioStreamPlayer.new()
		add_child(ui_voice)
		_ui_voices.append(ui_voice)
	for index in range(NEAR_VOICES):
		var near_voice := AudioStreamPlayer.new()
		near_voice.bus = "Effets"
		add_child(near_voice)
		_near_voices.append(near_voice)
	for index in range(VOICES):
		var voice := AudioStreamPlayer3D.new()
		voice.bus = "Effets"
		voice.unit_size = 5.0
		voice.max_distance = 45.0
		add_child(voice)
		_voices.append(voice)

# --- 0.0.8.76 : sons tout près de soi (dans ses mains : la fabrication), sans position, au volume des effets ---
const NEAR_VOICES := 3
var _near_voices: Array = []
var _near_next := 0

func play_near(sound: String, volume_db: float = 0.0) -> void:
	if not has(sound):
		return
	played.append(sound)
	if played.size() > 60:
		played.pop_front()
	var list := variants(sound)
	if list.is_empty() or _near_voices.is_empty() or not is_inside_tree():
		return
	var voice: AudioStreamPlayer = _near_voices[_near_next]
	_near_next = (_near_next + 1) % _near_voices.size()
	voice.stream = list[randi() % list.size()]
	voice.pitch_scale = randf_range(0.93, 1.08)
	voice.volume_db = volume_db
	voice.play()

# Joue un son là (at), un peu plus fort ou plus faible (volume_db), tout de suite ou après un délai (s) : un coup déclenché
# par un clic s'entend au moment où l'outil touche.
# 0.0.8.77 : bus « Ambiance » pour les sons d'ambiance (gouttes des grottes).
# 0.0.9.19 (#351) : « reach » : distance (m) où le son garde tout son volume (5 m sinon) : un chant d'oiseau porte loin.
func play(sound: String, at: Vector3, volume_db: float = 0.0, delay: float = 0.0, bus: String = "Effets", reach: float = 0.0) -> void:
	if not has(sound):
		return
	played.append(sound)
	if played.size() > 60:
		played.pop_front()
	if delay > 0.0 and is_inside_tree():
		get_tree().create_timer(delay).timeout.connect(_play_now.bind(sound, at, volume_db, bus, reach))
	else:
		_play_now(sound, at, volume_db, bus, reach)

func _play_now(sound: String, at: Vector3, volume_db: float, bus: String = "Effets", reach: float = 0.0) -> void:
	var list := variants(sound)
	if list.is_empty() or _voices.is_empty() or not is_inside_tree():
		return
	# Une voix libre, sinon la plus ancienne.
	var voice: AudioStreamPlayer3D = null
	for step in range(_voices.size()):
		var candidate: AudioStreamPlayer3D = _voices[(_next + step) % _voices.size()]
		if not candidate.playing:
			voice = candidate
			_next = (_next + step + 1) % _voices.size()
			break
	if voice == null:
		voice = _voices[_next]
		_next = (_next + 1) % _voices.size()
	voice.stream = list[randi() % list.size()]
	voice.pitch_scale = randf_range(0.93, 1.08)
	voice.volume_db = volume_db
	voice.bus = bus_of(sound, bus)
	voice.unit_size = reach if reach > 0.0 else 5.0
	voice.max_distance = maxf(45.0, reach * 8.0)
	voice.global_position = at
	voice.play()
