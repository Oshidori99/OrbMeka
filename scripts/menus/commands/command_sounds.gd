extends VBoxContainer
# 0.1.2.3 (#199) : panneau de commandes : Ouvrir › Sons › un thème : un bouton par son, faits seulement quand on ouvre le thème.
# Le son passe par le même bus que dans le jeu, donc au volume choisi par le joueur ; joué ici (pas par le monde), il s'entend
# aussi quand le monde est arrêté.
const GameSounds = preload("res://scripts/sounds/game_sounds.gd")
const MenuSounds = preload("res://scripts/menus/menu_sounds.gd")
# Un son en boucle : un extrait.
const LOOP_SECONDS := 5.0
# Les thèmes de FOLDERS (game_sounds.gd) : nom et image de leur dossier.
const THEMES := {
	"pas": ["Pas", "reglage_marche"],
	"terrain": ["Terrain", "creuser"],
	"bois": ["Bois", "fendre"],
	"eau": ["Eau", "boussole_piranha"],
	"feu": ["Feu", "feu"],
	"nature": ["Nature", "reglage_herbe_ombres"],
	"animaux": ["Animaux", "reglage_animaux"],
	"objets": ["Objets", "reglage_inventaire"],
	"combat": ["Combat", "gourdin"],
	"corps": ["Corps", "manger"],
	"menus": ["Boutons", "reglage_souris"],
}
# Sons sans fichier, fabriqués par le jeu (MADE) : pas dans FOLDERS, qui dit où est le fichier ; ici, leur thème.
const MADE_ONLY := {
	"saut": "pas", "creuser_sable": "terrain", "creuser_gravier": "terrain", "creuser_neige": "terrain", "poser_sable": "terrain",
	"gratter_terre": "terrain", "tailler": "objets", "refus": "objets", "barre": "objets", "ranger": "objets", "griller": "feu",
	"coup_animal": "combat",
}
# Joués au volume des menus (play_ui).
const UI_SOUNDS := ["refus", "barre"]
const NAMES := {
	"saut": "Sauter", "creuser_sable": "Creuser le sable", "creuser_gravier": "Creuser le gravier", "creuser_neige": "Creuser la neige",
	"poser_sable": "Poser du sable", "gratter_terre": "Gratter la terre", "tailler": "Tailler", "refus": "Refus", "barre": "Changer de case",
	"ranger": "Ranger", "griller": "Griller", "coup_animal": "Coup sur un animal",
	"pas_aiguilles": "Aiguilles de pin", "pas_eau": "Eau", "pas_gravier": "Gravier", "pas_herbe": "Herbe", "pas_neige": "Neige",
	"pas_pierre": "Pierre", "pas_sable": "Sable", "pas_terre": "Terre", "atterrir": "Atterrir",
	"creuser_terre": "Creuser la terre", "casser_pierre": "Casser la pierre", "frapper_pierre": "Frapper la pierre",
	"coup_pioche": "Coup de pioche", "poser_pierre": "Poser de la pierre", "poser_terre": "Poser de la terre",
	"arbre_craque": "Arbre qui craque", "arbre_tombe": "Arbre qui tombe", "branche_tombe": "Branche qui tombe", "casser_bois": "Casser du bois",
	"chute_feuillage": "Chute du feuillage", "coup_hache": "Coup de hache", "ecorcer": "Écorcer", "fendre": "Fendre",
	"feuillage": "Feuillage", "feuilles": "Feuilles", "tronc_tombe": "Tronc qui tombe",
	"bulles": "Bulles", "eau_lac": "Lac", "eau_riviere": "Rivière", "emerger": "Sortir la tête de l'eau", "nage": "Nager",
	"plonger": "Plonger", "plouf": "Plouf", "sortir_eau": "Sortir de l'eau", "sous_eau": "Sous l'eau",
	"feu_allume": "Feu qui s'allume", "feu_boucle": "Feu de camp", "feu_eteint": "Feu qui s'éteint", "feu_nourrir": "Nourrir le feu", "torche_boucle": "Torche",
	"chouette": "Chouette", "grillon": "Grillon", "grillons_nuit": "Grillons, la nuit", "grotte": "Grotte", "goutte": "Goutte",
	"oiseau_chant": "Chant d'oiseau", "oiseau_envol": "Envol d'oiseau", "rossignol": "Rossignol",
	"brioche_feule": "Nekoshi feule", "brioche_miaou": "Nekoshi miaule", "brioche_ronron": "Nekoshi ronronne", "ecureuil_content": "Écureuil content",
	"grignoter": "Grignoter", "pic_cri": "Cri du pic", "pic_tambour": "Tambour du pic", "rat_couine": "Rat qui couine", "rat_cri": "Cri du rat",
	"ecureuil_cri": "Cri de l'écureuil", "renard_glapit": "Renard qui glapit", "renard_content": "Renard content", "renifler": "Renifler",
	"morsure": "Morsure", "piranha_morsure": "Morsure du piranha", "piranha_battu": "Piranha battu", "sphere_choc": "Choc d'une sphère",
	"sphere_content": "Sphère contente", "sphere_eclate": "Sphère qui éclate", "celeste_couronne": "Couronne céleste", "celeste_baton": "Bâton céleste",
	"celeste_aura": "Aura céleste", "celeste_eclair": "Éclair céleste", "celeste_depart": "Départ céleste",
	"arracher": "Arracher", "arracher_liane": "Arracher une liane", "tirer_tiges": "Tirer des tiges", "assembler": "Assembler", "ficelle": "Ficelle",
	"tresser": "Tresser", "serrer_lien": "Serrer un lien", "casser_coque": "Casser une coque", "carnet_fermer": "Fermer le carnet",
	"carnet_ouvrir": "Ouvrir le carnet", "carnet_page": "Page du carnet", "inventaire_fermer": "Fermer l'inventaire", "inventaire_ouvrir": "Ouvrir l'inventaire",
	"objet_jeter": "Jeter un objet", "objet_poser": "Poser un objet", "objet_prendre": "Prendre un objet", "outil_casse": "Outil qui casse", "sac_casse": "Sac qui casse",
	"epieu_pierre": "Épieu sur la pierre", "epieu_plante": "Épieu planté", "lancer": "Lancer", "souffle_arme": "Souffle d'une arme",
	"croquer": "Croquer", "mal": "Avoir mal", "piqure": "Piqûre",
	"menu_survol": "Survol", "menu_clic": "Clic", "menu_retour": "Retour",
}

var group := ""
var buttons := {}
var player: AudioStreamPlayer
# Le dernier son joué et son bus (pour les tests).
var last := []
var _end: Tween

# Les sons d'un thème, aussi ceux que le jeu fabrique.
static func sounds_of(theme_name: String) -> Array:
	return GameSounds.FOLDERS[theme_name] + (GameSounds.MADE_ANIMALS if theme_name == "animaux" else []) + MADE_ONLY.keys().filter(func(sound: String) -> bool: return MADE_ONLY[sound] == theme_name)

# Comme dans le jeu : les boutons, le carnet et l'inventaire suivent le volume des menus (« Master », voir play) ; la nature et
# les sons en boucle, l'ambiance ; le reste, les effets ou les animaux.
static func bus_for(theme_name: String, sound: String) -> String:
	if theme_name == "menus" or sound in UI_SOUNDS or ["carnet_", "inventaire_", "objet_"].any(func(start: String) -> bool: return sound.begins_with(start)):
		return "Master"
	return GameSounds.bus_of(sound, "Ambiance" if theme_name == "nature" or not GameSounds.has(sound) else "Effets")

func setup(panel: Control, theme_name: String) -> void:
	group = theme_name
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	player = AudioStreamPlayer.new()
	add_child(player)
	var flow: HFlowContainer = panel.tile_flow(self)
	for sound: String in sounds_of(group):
		# Sans le son des boutons : on n'entend que celui qu'on a choisi.
		buttons[sound] = panel.picture_button(NAMES[sound], "reglage_son", flow, play.bind(sound), false)

func play(sound: String) -> void:
	if _end != null:
		_end.kill()
	var looped := not GameSounds.has(sound)
	var list: Array = [GameSounds.loop_stream(sound)] if looped else GameSounds.variants(sound)
	if list.is_empty() or list[0] == null:
		return
	player.stream = list.pick_random()
	player.bus = bus_for(group, sound)
	player.volume_db = linear_to_db(maxf(GameSounds.ui_gain, 0.0001)) if player.bus == "Master" else MenuSounds.EXAMPLE_DB
	last = [sound, str(player.bus)]
	player.play()
	if looped:
		_end = create_tween()
		_end.tween_interval(LOOP_SECONDS)
		_end.tween_property(player, "volume_db", -60.0, MenuSounds.EXAMPLE_FADE)
		_end.tween_callback(player.stop)
