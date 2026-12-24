extends Control
# Menus du jeu, partie 1 sur 6 (0.0.4.21 : app.gd découpé, chaque partie s'appuie sur la précédente) :
# constantes, variables, outils d'interface (boutons, textes, tailles), sons et voix, titres repliables,
# ajustement à la fenêtre. Suite : app_controls.gd, app_launcher.gd, app_settings.gd, app_keyboard.gd, app.gd.

const Catalog = preload("res://scripts/world/world_catalog.gd")
const WorldShelves = preload("res://scripts/world/world_shelves.gd")
const FrozenShot = preload("res://scripts/menus/frozen_shot.gd")
const VersionNews = preload("res://scripts/menus/version_news.gd")
const GameSounds = preload("res://scripts/sounds/game_sounds.gd")
const GameMusic = preload("res://scripts/sounds/game_music.gd")
# 0.0.9.20 (#327, D1) : le code du monde (world.tscn, world.gd et leurs scripts : 1,4 s sur les 1,8 s du démarrage) n'est
# plus lu avant le premier menu : demandé en arrière-plan après la première image (read_world_ahead), pris quand il faut.
const WorldBasics = preload("res://scripts/world/world_basics.gd")
const WORLD_SCENE_PATH := "res://scenes/world.tscn"

static func read_world_ahead() -> void:
	if ResourceLoader.load_threaded_get_status(WORLD_SCENE_PATH) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE and not ResourceLoader.has_cached(WORLD_SCENE_PATH):
		ResourceLoader.load_threaded_request(WORLD_SCENE_PATH)

# La scène du monde (et tout son code) est lue : la demander n'attend plus rien.
static func world_ready() -> bool:
	return ResourceLoader.load_threaded_get_status(WORLD_SCENE_PATH) == ResourceLoader.THREAD_LOAD_LOADED or ResourceLoader.has_cached(WORLD_SCENE_PATH)

static func world_scene() -> PackedScene:
	if ResourceLoader.load_threaded_get_status(WORLD_SCENE_PATH) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		var scene: PackedScene = ResourceLoader.load_threaded_get(WORLD_SCENE_PATH)
		if scene != null:
			return scene
	return load(WORLD_SCENE_PATH)

static func world_rules() -> GDScript:
	world_scene()
	return load("res://scripts/world/world.gd")
const UserSettings = preload("res://scripts/menus/user_settings.gd")
const Terrain = preload("res://scripts/terrain/terrain_generator.gd")
const UiTheme = preload("res://scripts/menus/ui_theme.gd")
const Controls = preload("res://scripts/menus/controls.gd")
const KeyCombos = preload("res://scripts/menus/key_combos.gd")
const CharacterPreview = preload("res://scripts/player/character_preview.gd")
const MenuShowcase = preload("res://scripts/menus/menu_showcase.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const BackdropShader = preload("res://scripts/menus/menu_backdrop.gdshader")
const VeilShader = preload("res://scripts/menus/menu_veil.gdshader")
const FrozenShader = preload("res://scripts/menus/menu_frozen.gdshader")
# 0.0.7.24 : image du jeu figée pendant la pause (menu_frozen.gdshader).
var frozen_texture: Texture2D
const Licences = preload("res://scripts/menus/licences.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const MenuSounds = preload("res://scripts/menus/menu_sounds.gd")
const CharacterVoices = preload("res://scripts/player/character_voices.gd")
const Trees = preload("res://scripts/nature/trees.gd")
const TreeParts = preload("res://scripts/nature/tree_parts.gd")
const MIN_WINDOW_SIZE := Vector2i(800, 450)
const MENU_BASE_SIZE := Vector2(1280, 720)
const MENU_BASE_WIDTH := 560.0
const MENU_MAX_WIDTH_RATIO := 0.7
# Pages de contenu (paramètres, listes, textes) : plus larges, pour moins de lignes et de défilement.
const COMPACT_PAGES := ["home", "pause", "delete", "developer_confirm", "old_world_confirm", "move", "new_folder"]
# Pages larges : réglage Vidéo → Taille des panneaux (72 % par défaut). Les pages compactes
# suivent dans la même proportion. Jamais plus de 95 % de la fenêtre.
const WIDE_MAX_RATIO := 0.95
const COMPACT_MIN_WIDTH := 400.0
const SCROLL_MIN_HEIGHT := 140.0
# Lu à chaque ouverture de l'écran Historique ; inclus dans les exports par addons/history_export.
const HISTORY_PATH := "res://docs/HISTORIQUE.txt"
# Textes à trois niveaux de détail (Paramètres généraux → Synthèse des textes) :
# [−, Par défaut, +] ; « + » garde les textes complets d'avant 0.0.3.3, « − » l'essentiel.
const DETAIL_LEVELS := ["minus", "default", "plus"]
# Catégories de l'écran Attributs, dans l'ordre d'affichage, avec leur texte d'aide.
const ATTRIBUTE_CATEGORIES := {
	"Saut": {"keys": ["jump_height", "jump_speed", "fall_gravity"], "help": ["", "Hauteur, vitesse de montée et retombée du saut.", "Hauteur : sommet visé (1 m = 1 bloc).
Vitesse : départ plus vif ou plus doux ; hauteur conservée.
Gravité de descente : retombée plus ou moins rapide."]},
	"Blocs": {"keys": ["place_ms", "break_ms", "break_reach", "place_reach"], "help": ["", "Rythme et portée de la casse et de la pose.", "Temps entre deux actions au maintien du clic, et distance maximale (en blocs) pour casser et pour poser.
Première action immédiate ; un délai plus court accélère la répétition."]},
	"Marche": {"keys": ["walk_forward", "walk_side", "walk_back"], "help": ["", "Vitesse au sol par direction.", "Vitesse au sol dans chaque direction (1 bloc = 1 m)."]},
	"Courir": {"keys": ["run_forward", "run_side", "run_back"], "help": ["", "Vitesse quand on court.", "En courant (touche de Contrôles maintenue, Ctrl par défaut) : vitesse au sol dans chaque direction (1 bloc = 1 m). Se baisser l'emporte sur courir."]},
	"Se baisser": {"keys": ["crouch_forward", "crouch_side", "crouch_back", "crouch_gravity"], "help": ["", "Vitesses et chute quand on se baisse.", "En se baissant (touche de Contrôles) : vitesse dans chaque direction, et gravité de chute, plus forte pour tomber plus vite."]},
	"Voler": {"keys": ["fly_forward", "fly_side", "fly_back", "fly_run_forward", "fly_run_side", "fly_run_back", "fly_up", "fly_down"], "groups": {"Normal": ["fly_forward", "fly_side", "fly_back"], "Rapide": ["fly_run_forward", "fly_run_side", "fly_run_back"], "Monter et descendre": ["fly_up", "fly_down"]}, "help": ["", "Vitesses en vol, et en volant vite.", "En vol (touche de Contrôles, Espace deux fois par défaut) : vitesse dans chaque direction, en volant vite (touche Courir, Ctrl par défaut (Maj sur le Web), avec son mode), et pour monter (touche Sauter) ou descendre (touche Se baisser). Pas de gravité en vol."]},
	"Changer de vitesse": {"keys": ["speed_up_rate", "speed_down_rate"], "help": ["", "↑ ↓ + touche : les barres ci-dessus bougent ; ⌫ : par défaut.", "↑ ou ↓ maintenue avec A (ou seule) : toutes les barres de déplacement (marche, course, baissé, vol) ; avec W : Marche et Se baisser ; avec Ctrl : Courir et voler vite ; avec clic gauche ou droit : les intervalles de casse ou de pose (mode développeur seulement). Les barres bougent en direct et restent comme ça. Chacune s'arrête au bord du rouge dans un monde par défaut, au bout en mode développeur. ⌫ + la même touche : ces barres par défaut ; ⌫ deux fois : toutes. Rapidités : % de la valeur par défaut gagnés ou perdus par seconde."]},
	"Vue": {"keys": ["eye_height"], "help": ["", "Hauteur de la vue, en blocs.", "Hauteur des yeux au-dessus des pieds, en blocs : 1 = vue à un bloc du sol, 2 = à deux blocs. Deux décimales possibles (ex. 1,9 ou 2,15)."]},
}
# Réglages généraux (tous les mondes, quel que soit leur mode), par section du menu latéral.
const GENERAL_CATEGORIES := {
	# 0.0.7.35 (demande de l'utilisateur) : Souris tout en haut de Contrôles (avant : Paramètres généraux), avec la vitesse de
	# défilement ; les valeurs restent dans parametres-generaux.json (rien à déplacer).
	"controls": {
		"Souris": {"keys": ["mouse_sensitivity", "scroll_speed"], "help": ["", "Rotation de la vue et molette.", "Sensibilité : vitesse de rotation de la vue en jeu. Vitesse de défilement : distance parcourue à chaque cran de la molette dans les menus, les listes et l'inventaire (100 % : vitesse d'origine)."]},
	},
	"general": {
		"Son": {"keys": ["music_volume", "effects_volume", "ambience_volume", "menu_volume", "character_volume"], "help": ["", "Volumes de la musique, des effets, de l'ambiance, des menus et des personnages.", "Musique ; effets : pas, terrain creusé ou posé, coups de hache et de pioche ; ambiance : eau, feu, grottes. Volume des petits sons des menus (survol, clic, retour), et des voix et cris des personnages quand on les choisit ; 0 = muet. Voix : synthèse vocale de l'ordinateur (rien n'est enregistré)."]},
		"Textes": {"keys": ["text_detail"], "help": ["", "Détail des explications.", "Quantité de détails dans les explications : − l'essentiel, + tout."]},
		# 0.0.8.1 (#205) : choix proposé à la création d'un monde ; chaque monde garde le sien (Paramètres → Monde).
		"Survie": {"keys": ["death_items"], "help": ["", "Objets à la mort, pour les nouveaux mondes.", "En Survie, quand la vie tombe à 0 : les objets portés tombent sur place (à récupérer, ils restent au sol) ou on les garde. Ce choix est proposé à la création d'un monde ; chaque monde garde ensuite le sien, modifiable dans Paramètres → Monde en partie."]},
		"Mondes": {"keys": ["hide_old_worlds", "world_shelves", "auto_secure_old"], "help": ["", "Liste des mondes : anciens mondes, dossiers sécurisés.", "Ancien monde : son terrain ou ses animaux sont d'une version plus ancienne que ceux du jeu. Cacher : ils n'apparaissent plus dans « Par défaut », sauf ceux que vous y ramenez. Dossiers sécurisés : trois listes dans Mes mondes (Par défaut, Sécurisés, Versions sécurisées) et des sous-dossiers ; les mondes mis en sécurité sont rangés à part, hors de portée des anciennes versions du jeu. Ranger : avec les dossiers, les anciens mondes vont tout seuls dans « Versions sécurisées », sauf ceux ramenés dans « Par défaut » (exceptions)."]},
	},
	"video": {
		# 0.0.5.8 : réglages du jeu en premier (demande de l'utilisateur).
		"Jeu": {"keys": ["quality", "fov", "view_distance", "far_extra", "grass_density", "grass_zones", "shadows", "shadow_size", "underground_shade", "antialiasing", "resolution_3d", "resolution_mode", "show_coords", "max_fps"], "help": ["", "Qualité d'affichage, champ de vision, distances, herbe, ombres et coordonnées en partie.", "Qualité d'affichage : Ultra rapide (pour les PC les plus faibles : vue à 5 zones, aucune ombre, rendu 3D à 65 %), Performance (rapide ; arbres simplifiés dès 28 m), Équilibré, Beauté (16 zones, lointain +24) ou Magnifique (le plus joli, pour un PC rapide ; 24 zones, lointain +40, arbres détaillés jusqu'à 64 m ; déconseillé sur le Web) règle d'un coup les distances, l'herbe, les ombres et l'anticrénelage ; Personnalisé dès qu'on en change un. Champ de vision de la caméra en partie, en degrés (60° par défaut : tailles proches du réel ; plus large, tout paraît plus petit et plus loin). Distance d’affichage : nombre de zones de 8 m affichées autour du joueur, comptées à l'horizontale (le sol reste visible même très haut ; moins = plus rapide, surtout sur le Web). Distance lointaine : relief simplifié (sans herbe) en plus de la distance d'affichage (+16 : jusqu'à 16 zones plus loin), pour voir loin sans ralentir (+0 : rien). Densité de l'herbe : nombre de brins (appliquée à la prochaine ouverture d'un monde). Distance d’affichage de l’herbe : en zones de 8 m, appliquée immédiatement. Coordonnées en blocs, en haut à droite : X largeur, Y hauteur des pieds (0 sur le sol plat), Z longueur. Ombres du soleil et de la lune : aucune, jusqu'à 32 m (Proches), 48 m (Moyennes), 64 m (Loin) ou 96 m (Très loin, Magnifique) ; la torche tenue et les feux en font aussi (la nuit et sous terre : leur lumière ne traverse plus la terre), les plus proches : 1 feu (Proches), 2 (Moyennes) ou 4 (Loin) ; Loin, sur PC : aussi les coins et le pied des objets un peu assombris (occlusion à l'écran, plus lent). Dans les grottes et là où on a creusé, les coins sont toujours assombris. Taille de la carte des ombres : plus grande = ombres plus nettes mais plus lent (1024 en Performance, 2048 en Équilibré, 4096 en Beauté ; 4096 au plus sur le Web). Ombre sous terre : dans un trou ou une grotte, Simple (noir très vite, le plus léger), Douce (un peu sombre à l'entrée, plus sombre en s'enfonçant), Ombres du terrain (en plus, les collines et les bords des trous font de l'ombre au soleil) ou Ombres douces (en plus, des bords d'ombre flous) ; sans ombres (Aucune) et sur le Web : Douce au plus. Anticrénelage : bords lisses ; Léger (Équilibré) presque gratuit, Moyen et Fort plus lisses mais plus lents. Résolution 3D : moins = plus rapide mais plus flou (l'interface reste nette) ; agrandie Nette : moins floue (75 % nette en Performance). Images par seconde au plus : limite pour les menus et le jeu (60 par défaut, ∞ : sans limite) ; plus haut = plus fluide, mais le PC chauffe plus et peut siffler."]},
		# 0.0.9.3 (#324) : les animaux : simulation proche et lointaine (barres à deux poignées), animation ; distance
		# d'apparition et débuts des barres : mode développeur seulement.
		"Animaux": {"keys": ["animals_near", "animals_far", "animal_animation", "animals_spawn_max"], "help": ["", "Jusqu'où les animaux vivent, et combien bougent vraiment.", "Simulation proche : jusqu'à cette distance (en zones de 8 m), les animaux vivent pleinement, à chaque image (12 par défaut, 6 sur le Web). Simulation lointaine : encore plus loin (+10 par défaut, +4 sur le Web), ils vivent plus simplement, une fois par seconde ; au-delà, leur vie est rattrapée quand on revient (réglage du monde « Rattraper le temps »). Moins = plus rapide. Animation des animaux : les plus proches bougent vraiment (pattes, queue, tête), les autres sont dessinés d'un bloc : Peu (8), Équilibré (16) ou Beaucoup (24) ; sur le Web 6, 12 ou 16. En mode développeur : le début des barres (plus près, les animaux se figent) et la distance d'apparition (jamais d'animal qui apparaît sous le nez du joueur)."]},
		# 0.0.8.28 (#154, demande de l'utilisateur) : un menu pour la carte.
		# 0.0.8.43 (demande de l'utilisateur) : la lumière la nuit et sous terre.
		"Lumière": {"keys": ["night_light"], "help": ["", "Luminosité la nuit et sous terre.", "0 % : réaliste, la nuit est noire (sauf à la pleine lune) et le fond des grottes aussi, il faut une torche. 100 % : on voit toujours bien, même la nuit et sous terre."]},
		"Carte": {"keys": ["map_show", "map_size", "map_zoom", "map_north"], "help": ["", "Mini-carte en haut à droite.", "Mini-carte : en haut à droite, les zones chargées autour de vous (l'heure et les coordonnées dessous). Taille : petite, moyenne ou grande. Zoom : Loin (plus de terrain), Moyen ou Près. Orientation : le nord en haut, ou la carte qui tourne avec le regard. La grande carte : O + M (bouton « Tout voir »)."]},
		"Panneaux": {"keys": ["panel_size", "nav_percent"], "help": ["", "Largeur des menus et de la colonne d'onglets.", "Largeur des menus ; le menu de gauche est la colonne d'onglets."]},
		"Zones": {"keys": ["element_scale"], "help": ["", "Boutons, champs, marges et espaces.", "Taille des boutons, des zones de saisie, des marges et des espaces des menus, sans changer le texte, qui reste toujours dans sa zone."]},
		"Texte": {"keys": ["text_px"], "help": ["", "Taille des textes.", "Taille de tous les textes, menus et jeu (13 px par défaut ; 18 px : taille d'avant 0.0.3.10)."]},
		"Apparence": {"keys": ["theme_mode", "menu_depth"], "help": ["", "Couleurs et encadrés des menus.", "Thème de couleurs des menus. Profondeur : contenu dans des encadrés creusés sous le titre."]},
	},
}
# Menu latéral de Paramètres : sections dans l'ordre des boutons ; la première s'ouvre par défaut.
# 0.0.7 : Monde (réglages du monde en cours, dont le mode de jeu) tout en haut, seulement en partie.
const SETTINGS_SECTIONS := {"world": "Monde", "general": "Paramètres généraux", "video": "Vidéo", "controls": "Contrôles", "character": "Personnage", "attributes": "Attributs", "help": "Aide et info"}
# 0.1.1.2 (#285) : « Aide et info » (avant : Licences) : une case en image par sujet, qui ouvre sa page. Un sujet de plus :
# une ligne ici (nom, image de assets/ui/menus), et son contenu dans app.gd (_build_help_topic).
const HELP_TOPICS := {
	# 0.1.1.3 (#423) : l'ancienne page « Informations » de l'accueil.
	"game_info": {"name": "Informations du jeu", "image": "infos_jeu"},
	# 0.1.1.3 (#286, #287, #288) : le clavier (app_keyboard.gd). « keyboard_play » ouvre sa propre page.
	"keyboard_play": {"name": "Tester le clavier et monde de test", "image": "clavier_jouer"},
	"keyboard": {"name": "Problème clavier", "image": "clavier"},
	"keyboard_check": {"name": "Détecter les problèmes", "image": "clavier_verifie"},
	"licences": {"name": "Licences", "image": "licences"},
}
# 0.0.4.16 : plus d'espace entre catégories, moins entre les lignes (séparées par un trait fin).
const CATEGORY_GAP := 30.0
const ROW_GAP := 4
const SLIDER_WIDTH := 150.0

var settings: RefCounted
var setting_fields: Dictionary = {}
var setting_resets: Dictionary = {}
var category_resets: Dictionary = {}
var settings_reset_all_button: Button
var settings_tabs: Dictionary = {}
var settings_sections: Dictionary = {}
var settings_section := "general"
var settings_nav: VBoxContainer
var font_sizes: Dictionary = {}
# Tailles et espaces de base des menus, mis à l'échelle par Taille des zones et boutons.
var scaled_sizes: Dictionary = {}
var scaled_separations: Dictionary = {}
# Réglages de taille des menus réellement affichés (0.0.3.11) : enregistrés aussitôt dans
# settings, mais appliqués seulement en quittant Paramètres ou avec le bouton Appliquer.
const LAYOUT_KEYS := ["panel_size", "nav_percent", "element_scale", "text_px"]
var layout_values: Dictionary = {}
var layout_apply_button: Button
# Contrôles (0.0.3.12) : bouton de touche et ↻ par action ; action en attente d'une touche.
var control_buttons: Dictionary = {}
var control_resets: Dictionary = {}
var control_removes: Dictionary = {}
var controls_reset_all_button: Button
# 0.1.1.3 (#139) : « Adapter mes touches » (Contrôles, Problème clavier, rapport), montrés seulement quand ils servent.
var adapt_buttons: Array[Button] = []
var capturing_action := ""
# 0.0.3.27 : deuxième touche (bouton et ✕ par action), choix de la deuxième touche en cours,
# nom de l'action avec « double appui » ou « en même temps », suivi des appuis à deux touches.
# 0.0.4.20 : bloc de chaque action, liaison en cours de modification, touches (case → bouton), +,
# options dépliées, parties, et la recherche (mode, texte, Conflits).
var control_action_boxes: Dictionary = {}
var control_pending: Dictionary = {}
var control_slot_buttons: Dictionary = {}
var control_more_buttons: Dictionary = {}
var control_expanded: Dictionary = {}
var control_group_bodies: Dictionary = {}
var capturing_slot: Array = []
var controls_search: LineEdit
var controls_search_keys: LineEdit
var controls_search_group: LineEdit
var controls_conflicts_button: Button
var controls_conflicts_text: RichTextLabel
# Parties de Contrôles (0.0.4.8) : titres, et touches réservées de la partie Menus.
var control_group_labels: Dictionary = {}
var control_group_resets: Dictionary = {}
var appearance_key: Array = []
var control_menu_buttons: Dictionary = {}
# Titres repliables de Paramètres (0.0.4.14) : clé → {"title", "body", "text"}.
var fold_entries: Dictionary = {}
var fold_collapse_button: Button
var fold_expand_button: Button
var fold_open_button: Button
const FOLD_OPEN_MODES := {"last": "À l'ouverture : comme la dernière fois", "expanded": "À l'ouverture : tout développé", "collapsed": "À l'ouverture : tout réduit"}
var control_labels: Dictionary = {}
var key_combos := KeyCombos.new()
var menu_sounds: Node
var character_voices: Node
var character_previews: Dictionary = {}
var characters_reading := false
var trees_read := false
var loading_text: RichTextLabel
var loading_bar: ProgressBar
# Cartes du menu Personnage (0.0.3.22) : « boy9:light »… pour les humains, « cat », « fox »… pour les animaux.
var character_buttons: Dictionary = {}
var control_option_buttons: Dictionary = {}
# Réglages à choix : boutons par option, et choix en cours (enregistré aussitôt).
var choice_buttons: Dictionary = {}
var choice_values: Dictionary = {}
# 0.0.3.7 : barres des réglages chiffrés, interrupteurs des choix Oui / Non.
var setting_sliders: Dictionary = {}
var choice_switches: Dictionary = {}
# Textes fixes à trois niveaux de détail : label → [−, Par défaut, +].
var detail_labels: Dictionary = {}
var menu_scroll: ScrollContainer
var menu_stack: VBoxContainer
var fit_queued := false
# Marge entre le panneau et les bords haut et bas de la fenêtre.
const WINDOW_MARGIN := 12.0
var settings_message: RichTextLabel

var catalog: RefCounted
var page := "home"
var active_world: Node3D
# Rappel JavaScript gardé en vie (version Web : sauvegarde quand la page est cachée ou fermée).
var web_hide_callback: JavaScriptObject
var current_world_id := ""
var menu_root: Control
var menu_panel: PanelContainer
var menu_reserved_heights: Dictionary = {}
var pages: Dictionary = {}
var world_list: ItemList
var open_button: Button
var list_message: RichTextLabel
var name_field: LineEdit
var seed_field: LineEdit
const Generation = preload("res://scripts/terrain/world_generation.gd")
var custom_generation: Dictionary = {}
var custom_draft: Dictionary = {}
var custom_sliders: Dictionary = {}
var custom_enabled: Dictionary = {}
var custom_labels: Dictionary = {}
var custom_world_button: Button
var custom_status: RichTextLabel
var custom_apply_button: Button
var world_options_title: RichTextLabel
var duplicate_button: Button
var world_settings_button: Button
var world_settings_text: RichTextLabel
var world_settings_back_button: Button
# Mode du monde : choix à la création, puis mode développeur ou retour au mode par défaut (0.0.4.10).
var create_mode: String = Catalog.MODE_DEFAULT
# 0.0.7.29 (demande de l'utilisateur) : mode de jeu choisi à la création d'un monde, Survie par défaut.
var create_game_mode: String = Catalog.GAME_SURVIVAL
var create_game_buttons: Dictionary = {}
# 0.0.8.1 (#205) : objets à la mort choisis à la création (le défaut de Paramètres → Survie).
var create_death_items: String = Catalog.DEATH_DROP
var create_death_buttons: Dictionary = {}
# 0.0.9.2 (#159) : « Rattraper le temps » choisi à la création (Oui par défaut).
var create_catch_up: String = "yes"
var create_catch_up_buttons: Dictionary = {}
var create_default_button: Button
var create_developer_button: Button
var create_mode_note: RichTextLabel
var world_developer_button: Button
var world_default_button: Button
var attributes_default_button: Button
var developer_confirm_message: RichTextLabel
var developer_confirm_button: Button
var developer_cancel_button: Button
var old_world_message: RichTextLabel
var old_world_cancel_button: Button
var pending_old_world := ""
# 0.0.6 : listes et sous-dossiers des mondes (world_shelves.gd), entrées spéciales de la liste.
const FOLDER_ENTRY := "dossier:"
const UP_ENTRY := "retour:"
var shelves: RefCounted
var world_list_name := "default"
var world_subfolder := ""
var list_tabs := {}
var list_tabs_row: HBoxContainer
var list_help: RichTextLabel
var new_folder_button: Button
var move_button: Button
var move_message: RichTextLabel
var move_choices: VBoxContainer
var move_cancel_button: Button
var new_folder_message: RichTextLabel
var folder_name_field: LineEdit
var form_error: RichTextLabel
var shortcut_hints: Label
var play_button: Button
var settings_button: Button
var keyboard_test_button: Button
var information_button: Button
var history_button: Button
# 0.1.1.2 (#285) : Aide et info : les cases, la page de chaque sujet, le sujet ouvert (« » : les cases).
var help_cards: HFlowContainer
var help_buttons: Dictionary = {}
var help_pages: Dictionary = {}
var help_topic := ""
var licences_scroll: ScrollContainer
var game_info_scroll: ScrollContainer
var licences_text: RichTextLabel
# Launcher (0.0.4) : bouton de l'accueil, page des versions, travail en fond (gh), version ouverte.
var launcher_button: Button
var quit_button: Button
var launcher := Launcher.new()
var launcher_status: RichTextLabel
var launcher_latest_button: Button
var launcher_arrow_button: Button
var launcher_played_title: RichTextLabel
var launcher_played: VBoxContainer
var launcher_played_buttons: Dictionary = {}
var launcher_screen: ColorRect
var launcher_list: VBoxContainer
var launcher_scroll: ScrollContainer
var launcher_box: VBoxContainer
# 0.0.4.16 : versions visibles à la fois dans la liste ▼ (moins si la fenêtre est petite).
const LAUNCHER_LIST_ROWS := 6
var launcher_back_button: Button
var launcher_play_buttons: Dictionary = {}
var launcher_remove_buttons: Dictionary = {}
var launcher_thread: Thread
var launcher_child := -1
# Faux : ne pas interroger GitHub (tests).
var launcher_online := true
var launcher_window_mode := Window.MODE_WINDOWED
var history_back_button: Button
var history_text: RichTextLabel
# 0.0.9.57 (#409) : l'historique en morceaux (app.gd open_history) : le texte lu, les morceaux affichés, ceux qui restent.
var history_box: VBoxContainer
var history_source := ""
var history_labels: Array[RichTextLabel] = []
var history_left: Array[String] = []
var history_scroll: ScrollContainer
var settings_back_button: Button
# 0.1.1.3 (#423) : Aide et info ouvert depuis l'accueil : ses cases seules (_show_help_alone).
var help_alone := false
var settings_fold_row: HBoxContainer
var generation_info: RichTextLabel
var home_generation_text: RichTextLabel
var world_generation_text: RichTextLabel
var create_button: Button
var new_world_button: Button
var rename_button: Button
var delete_button: Button
var rename_field: LineEdit
var rename_error: RichTextLabel
var delete_message: RichTextLabel
var cancel_delete_button: Button
var pending_world_id := ""
var resume_button: Button
var pause_settings_button: Button
# 0.1.1.2 (#415) : ce que fait l'interrupteur « Le jeu continue pendant la pause », en une phrase.
var pause_continues_note: RichTextLabel
# Le monde se voit en direct derrière le menu : voile simple, sans photo ni flou.
var live_backdrop := false
var attributes_gate: VBoxContainer
var attributes_gate_text: RichTextLabel
var attributes_gate_button: Button
var attributes_gate_confirm: Button
var attributes_gate_cancel: Button
var attributes_scroll: ScrollContainer
var home_version: RichTextLabel
var pause_version: RichTextLabel
var info_button: Button
# 0.0.8.1 (#188) : pause, Créatif : revenir au point de départ.
var home_button: Button
var info_back_button: Button
var info_text: RichTextLabel
var showcase: Node3D
var backdrop: ColorRect
var news_label: RichTextLabel

# Définies plus loin (app_settings.gd, app.gd) ; ici pour que les parties précédentes puissent les appeler.
func show_page(_next_page: String) -> void:
	pass

func _apply_to_game() -> void:
	pass

func _button(text: String, parent: Node, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	_min_size(button, Vector2(0, 40))
	parent.add_child(button)
	button.pressed.connect(action)
	_sounds().attach(button)
	return button

# Voix des personnages (0.0.4.12), créées à la première utilisation.
func _voices() -> Node:
	if character_voices == null:
		character_voices = CharacterVoices.new()
		character_voices.name = "CharacterVoices"
		add_child(character_voices)
	return character_voices

# 0.0.4.15 : les vitesses changées en jeu (↑ ↓, ⌫) s'affichent tout de suite dans Attributs (0.0.9.31 : leurs barres
# elles-mêmes, champ et curseur, dans tous les modes) ; enregistrées avec le monde peu après le dernier changement.
const SPEED_SAVE_DELAY := 0.6
var speed_save_timer: Timer

# Sons des menus (0.0.4.11), créés au premier bouton.
func _sounds() -> Node:
	if menu_sounds == null:
		menu_sounds = MenuSounds.new()
		menu_sounds.name = "MenuSounds"
		add_child(menu_sounds)
	return menu_sounds

func _icon_button(icon: String, label: String, parent: Node, action: Callable) -> Button:
	# Bouton compact à icône ; le nom de l'action reste dans l'infobulle et pour l'accessibilité.
	var button := _button(icon, parent, action)
	_min_size(button, Vector2(58, 0))
	button.tooltip_text = label
	button.accessibility_name = label
	_font_size(button, 22)
	return button

# Textes des menus : sélectionnables à la souris, copiables (Ctrl+C ou clic droit → Copier).
func _text_label() -> RichTextLabel:
	var label := RichTextLabel.new()
	label.fit_content = true
	label.scroll_active = false
	label.selection_enabled = true
	label.context_menu_enabled = true
	label.focus_mode = Control.FOCUS_CLICK
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	return label

# Tailles particulières : suivent le réglage Vidéo → Taille du texte.
func _font_size(control: Control, base: int) -> void:
	var item := "normal_font_size" if control is RichTextLabel else "font_size"
	font_sizes[control] = [item, base]
	control.add_theme_font_size_override(item, UiTheme.scaled(base, _text_scale()))

func _text_scale() -> float:
	return layout_values.text_px / UserSettings.BASE_TEXT_PX

func _build_theme() -> Theme:
	return UiTheme.build(_text_scale(), settings.values.theme_mode, settings.values.menu_depth == "on", _element_scale())

# Taille des zones et boutons (0.0.3.10) : marges, espaces, hauteurs et largeurs minimales,
# sans changer le texte. Les zones ne descendent jamais sous la taille de leur texte.
func _element_scale() -> float:
	return layout_values.element_scale / 100.0

func _min_size(control: Control, base: Vector2) -> void:
	# Une seule dimension donnée (0 pour l'autre) : l'autre déjà enregistrée est gardée.
	var previous: Vector2 = scaled_sizes.get(control, Vector2.ZERO)
	scaled_sizes[control] = Vector2(base.x if base.x > 0.0 else previous.x, base.y if base.y > 0.0 else previous.y)
	control.custom_minimum_size = scaled_sizes[control] * _element_scale()

func _sep(container: Control, base: int) -> void:
	scaled_separations[container] = base
	container.add_theme_constant_override("separation", roundi(base * _element_scale()))

# Taille du texte, thème, profondeur et taille des zones : appliqués à tous les menus, immédiatement.
func apply_appearance() -> void:
	appearance_key = _appearance_key()
	_sounds().set_volume(settings.values.get("menu_volume", 60.0))
	_voices().set_volume(settings.values.get("character_volume", 80.0))
	# 0.0.8.69 : musique, effets et ambiance du jeu (trois bus de son).
	GameSounds.set_volumes(settings.values.get("music_volume", 60.0), settings.values.get("effects_volume", 80.0), settings.values.get("ambience_volume", 70.0))
	# 0.0.8.72 : les sons de l'inventaire et du carnet suivent le volume des menus.
	GameSounds.set_ui_volume(settings.values.get("menu_volume", 60.0))
	# 0.0.8.71 : la musique de l'accueil, en boucle, tant qu'aucune partie n'est ouverte (la partie a les siennes).
	if not is_instance_valid(active_world):
		GameMusic.of(self).ask("accueil", true)
	# 0.0.6.12 : limite d'images par seconde (évite que le PC siffle en calculant des centaines d'images inutiles).
	Engine.max_fps = UserSettings.engine_max_fps(float(settings.values.get("max_fps", 60.0)))
	# 0.0.7.21 : anticrénelage (Paramètres → Vidéo), menus et jeu.
	# 0.0.8.97 (#308) : 4 niveaux : Non, Léger (FXAA), Moyen (MSAA 2×), Fort (MSAA 4×).
	var smoothing: String = settings.values.get("antialiasing", "light")
	get_viewport().msaa_3d = {"on": Viewport.MSAA_2X, "strong": Viewport.MSAA_4X}.get(smoothing, Viewport.MSAA_DISABLED)
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if smoothing == "light" else Viewport.SCREEN_SPACE_AA_DISABLED
	# 0.0.7.24 : résolution du rendu 3D (Paramètres → Vidéo) ; l'interface reste nette.
	# 0.0.8.11 (rapport Web, choix de l'utilisateur) : sur le Web, sans effet sous 100 % (mesuré : 75 % plus lent qu'à 100 %).
	get_viewport().scaling_3d_scale = 1.0 if OS.has_feature("web") else float(settings.values.get("resolution_3d", 100.0)) / 100.0
	# 0.0.8.97 (#308, G4) : rendu réduit agrandi lisse (comme avant) ou net (FSR : moins flou, même coût mesuré).
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if settings.values.get("resolution_mode", "smooth") == "sharp" and not OS.has_feature("web") else Viewport.SCALING_3D_MODE_BILINEAR
	# 0.0.8.14 : taille de la carte des ombres (Paramètres → Vidéo), pour tout le jeu, accueil compris.
	WorldBasics.apply_shadow_atlas(int(settings.values.get("shadow_size", "2048")))
	menu_root.theme = _build_theme()
	for control in scaled_sizes:
		control.custom_minimum_size = scaled_sizes[control] * _element_scale()
	for container in scaled_separations:
		container.add_theme_constant_override("separation", roundi(scaled_separations[container] * _element_scale()))
	for control in font_sizes:
		control.add_theme_font_size_override(font_sizes[control][0], UiTheme.scaled(font_sizes[control][1], _text_scale()))
	var colors := UiTheme.palette(settings.values.theme_mode)
	news_label.add_theme_color_override("default_color", colors.section)
	form_error.add_theme_color_override("default_color", colors.error)
	_refresh_details()

# 0.0.4.22 : en changeant de page, le thème n'est refait que si un de ces réglages a changé
# (avant : à chaque page, environ 0,15 s).
func _appearance_key() -> Array:
	return [_text_scale(), _element_scale(), settings.values.theme_mode, settings.values.menu_depth, settings.values.text_detail]

func _apply_appearance_if_changed() -> void:
	if appearance_key != _appearance_key():
		apply_appearance()

# Texte choisi selon Synthèse des textes ; « − » peut être vide (texte masqué).
func _detail(variants: Array) -> String:
	return variants[DETAIL_LEVELS.find(settings.values.text_detail)]

func _refresh_details() -> void:
	for label in detail_labels:
		label.text = _detail(detail_labels[label])
		label.visible = not label.text.is_empty()

func _explanation(parent: Node, text: Variant) -> void:
	# text : chaîne fixe, ou [−, Par défaut, +] selon Synthèse des textes.
	var label := _text_label()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	if text is Array:
		detail_labels[label] = text
		label.text = _detail(text)
		label.visible = not label.text.is_empty()
	else:
		label.text = text

# 0.0.4.16 : trait fin et discret entre deux lignes, pour suivre une ligne de gauche à droite.
func _row_line(parent: Node) -> void:
	if parent.get_children().any(func(child): return child is BoxContainer):
		var line := HSeparator.new()
		line.theme_type_variation = "OrbRowLine"
		parent.add_child(line)

# 0.0.4.14 : bloc sous un titre, caché quand le titre est réduit.
func _fold_body(parent: Node) -> VBoxContainer:
	var body := VBoxContainer.new()
	_sep(body, ROW_GAP)
	parent.add_child(body)
	return body

# Titre cliquable (▾ développé, ▸ réduit) ; l'état est enregistré dans menus.json.
func _make_foldable(title: Node, body: Control, key: String) -> void:
	var label := title as RichTextLabel
	fold_entries[key] = {"title": label, "body": body, "text": label.text}
	label.mouse_filter = Control.MOUSE_FILTER_STOP
	label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	label.tooltip_text = "Cliquer pour réduire ou développer"
	label.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			toggle_fold(key))
	set_folded(key, false)

func set_folded(key: String, folded: bool) -> void:
	var entry: Dictionary = fold_entries[key]
	entry.body.visible = not folded
	entry.title.text = ("▸ " if folded else "▾ ") + entry.text

func is_folded(key: String) -> bool:
	return not fold_entries[key].body.visible

func toggle_fold(key: String) -> void:
	set_folded(key, not is_folded(key))
	_sounds().play("click")
	_save_folds()

func fold_all(folded: bool) -> void:
	for key in fold_entries:
		set_folded(key, folded)
	_save_folds()

func _save_folds() -> void:
	settings.set_menu_folded(fold_entries.keys().filter(func(key): return is_folded(key)))

# Bouton d'ouverture : comme la dernière fois → tout développé → tout réduit → …
func cycle_fold_open_mode() -> void:
	var modes := FOLD_OPEN_MODES.keys()
	settings.set_menu_open_mode(modes[(modes.find(settings.menu_open_mode) + 1) % modes.size()])
	_refresh_fold_open_button()

func _refresh_fold_open_button() -> void:
	fold_open_button.text = FOLD_OPEN_MODES.get(settings.menu_open_mode, FOLD_OPEN_MODES.last)

# En ouvrant Paramètres : état d'avant, tout développé ou tout réduit, selon le choix.
func apply_fold_open() -> void:
	for key in fold_entries:
		match settings.menu_open_mode:
			"expanded":
				set_folded(key, false)
			"collapsed":
				set_folded(key, true)
			_:
				set_folded(key, key in settings.menu_folded)

# Page : titre sur le panneau, puis contenu « plus profond » dans un encadré creusé.
# Renvoie le contenu ; la page entière (titre compris) est _page_root(contenu).
func _page(parent: Node, heading: String) -> VBoxContainer:
	var root := VBoxContainer.new()
	_sep(root, 12)
	parent.add_child(root)
	var title := _text_label()
	title.text = heading
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.theme_type_variation = "OrbTitle"
	root.add_child(title)
	var inset := PanelContainer.new()
	inset.theme_type_variation = "OrbInset"
	root.add_child(inset)
	var box := VBoxContainer.new()
	_sep(box, 16)
	inset.add_child(box)
	box.set_meta("page_root", root)
	return box

func _page_root(content: VBoxContainer) -> VBoxContainer:
	return content.get_meta("page_root")

func fit_menus_to_window() -> void:
	if not is_inside_tree():
		return
	# Taille de base : 1280 × 720. Accueil et pause restent compacts ; les pages de contenu
	# prennent la plupart de la largeur, et leurs zones défilantes toute la hauteur libre
	# (hauteur de la fenêtre moins la place réservée au reste de la page).
	var view := get_viewport().get_visible_rect().size
	var grow := maxf(1.0, view.x / MENU_BASE_SIZE.x)
	var ratio: float = layout_values.panel_size / 100.0
	var limit := view.x * WIDE_MAX_RATIO
	if page in COMPACT_PAGES:
		var scale: float = layout_values.panel_size / UserSettings.SPECS.panel_size.default
		menu_panel.custom_minimum_size.x = minf(maxf(COMPACT_MIN_WIDTH, minf(MENU_BASE_WIDTH * grow, view.x * MENU_MAX_WIDTH_RATIO) * scale), limit)
	else:
		menu_panel.custom_minimum_size.x = minf(maxf(view.x * ratio, MENU_BASE_WIDTH), limit)
	settings_nav.custom_minimum_size.x = menu_panel.custom_minimum_size.x * layout_values.nav_percent / 100.0
	for control in menu_reserved_heights:
		control.custom_minimum_size.y = maxf(SCROLL_MIN_HEIGHT, view.y - menu_reserved_heights[control])
	_fit_height()

func _fit_height() -> void:
	# Hauteur du panneau : son contenu, sans dépasser la fenêtre ; au-delà, il défile.
	if not is_inside_tree():
		return
	var view := get_viewport().get_visible_rect().size
	var frame: float = menu_panel.get_theme_stylebox("panel").get_minimum_size().y
	var available := maxf(SCROLL_MIN_HEIGHT, view.y - frame - 2.0 * WINDOW_MARGIN)
	if page == "launcher" and is_instance_valid(launcher_box):
		_fit_launcher(available)
	menu_scroll.custom_minimum_size.y = minf(menu_stack.get_combined_minimum_size().y, available)

# 0.0.4.16 : launcher sur toute la hauteur de la fenêtre, Jouer tout en bas ; la liste ▼ montre
# LAUNCHER_LIST_ROWS versions au plus, et moins si la place manque : rien n'est coupé.
func _fit_launcher(available: float) -> void:
	launcher_scroll.custom_minimum_size.y = 0.0
	launcher_box.custom_minimum_size.y = 0.0
	# Versions jouées montrées, sauf si la liste ouverte manque de place (au moins 3 lignes).
	var has_played := launcher_played.get_child_count() > 0
	launcher_played.visible = true
	launcher_played_title.visible = has_played
	var overhead := menu_stack.get_combined_minimum_size().y - launcher_box.get_combined_minimum_size().y
	var inner := available - overhead
	if launcher_scroll.visible:
		var row_height := 46.0
		for child in launcher_list.get_children():
			if child is HBoxContainer:
				row_height = child.get_combined_minimum_size().y + float(launcher_list.get_theme_constant("separation"))
				break
		var free := inner - launcher_box.get_combined_minimum_size().y
		if free < row_height * 3.0 and has_played:
			launcher_played.visible = false
			launcher_played_title.visible = false
			free = inner - launcher_box.get_combined_minimum_size().y
		launcher_scroll.custom_minimum_size.y = clampf(free, row_height, row_height * LAUNCHER_LIST_ROWS)
	launcher_box.custom_minimum_size.y = maxf(inner, launcher_box.get_combined_minimum_size().y)

func _queue_fit() -> void:
	# Le contenu a changé de taille (texte replié, page changée) : réajuster une fois, plus tard.
	if fit_queued:
		return
	fit_queued = true
	(func():
		fit_queued = false
		_fit_height()).call_deferred()
