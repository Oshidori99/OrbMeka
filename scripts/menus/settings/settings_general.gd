extends "res://scripts/menus/settings/settings_world.gd"
# Paramètres → Paramètres généraux : communs à tous les mondes. Un sous-menu par catégorie (0.1.2.1, #424).
# Le son a son propre dossier depuis la 0.1.2.3 (#429, settings_sound.gd).

const GENERAL_PAGES := {
	"Textes": ["reglage_textes", {
		"Textes": {"keys": ["text_detail"], "help": ["", "Détail des explications.", "Quantité de détails dans les explications : − l'essentiel, + tout."]},
	}],
	# 0.1.4 (#197)
	"Sauvegarde": ["reglage_sauvegarde", {
		"Sauvegarde": {"keys": ["autosave", "autosave_minutes"], "help": ["", "Le monde ouvert s'enregistre tout seul, ou non.", "Oui : régulièrement, en ouvrant le menu Échap et en changeant de fenêtre. Oui, sauf dans le menu Échap : ouvrir ce menu n'enregistre rien. Non : seulement avec les boutons du menu Échap, et en quittant le monde (F1, croix de la fenêtre, à bout de forces)."]},
	}],
	# 0.0.8.1 (#205) : choix proposé à la création d'un monde ; chaque monde garde le sien (Paramètres → Monde).
	"Survie": ["reglage_survie", {
		"Survie": {"keys": ["death_items"], "help": ["", "Objets à la mort, pour les nouveaux mondes.", "En Survie, quand la vie tombe à 0 : les objets portés tombent sur place (à récupérer, ils restent au sol) ou on les garde. Ce choix est proposé à la création d'un monde ; chaque monde garde ensuite le sien, modifiable dans Paramètres → Monde en partie."]},
	}],
	"Mondes": ["reglage_mondes", {
		"Mondes": {"keys": ["hide_old_worlds", "world_shelves", "auto_secure_old"], "help": ["", "Liste des mondes : anciens mondes, dossiers sécurisés.", "Ancien monde : son terrain ou ses animaux sont d'une version plus ancienne que ceux du jeu. Cacher : ils n'apparaissent plus dans « Par défaut », sauf ceux que vous y ramenez. Dossiers sécurisés : trois listes dans Mes mondes (Par défaut, Sécurisés, Versions sécurisées) et des sous-dossiers ; les mondes mis en sécurité sont rangés à part, hors de portée des anciennes versions du jeu. Ranger : avec les dossiers, les anciens mondes vont tout seuls dans « Versions sécurisées », sauf ceux ramenés dans « Par défaut » (exceptions)."]},
	}],
}

# 0.1.4 (#197, choix de l'utilisateur) : les minutes, seulement si le monde s'enregistre tout seul ; sinon, ce qu'on risque.
const AUTOSAVE_OFF := "Rien ne s'enregistre tout seul : un plantage fait perdre tout depuis ta dernière sauvegarde (menu Échap).\nFermer le jeu avec la croix de la fenêtre enregistre quand même."
const AUTOSAVE_WEB := "Dans un navigateur, chaque changement s'enregistre toujours aussitôt, quel que soit ce choix : un onglet se ferme sans prévenir."
var autosave_note: Control

func _build_autosave() -> void:
	autosave_note = _setting_note("autosave", AUTOSAVE_WEB if OS.has_feature("web") else AUTOSAVE_OFF, "launcher_info" if OS.has_feature("web") else "launcher_panneau_orange")
	_refresh_autosave()

func _refresh_autosave() -> void:
	if autosave_note == null:
		return
	var off: bool = choice_values.get("autosave", settings.values.autosave) == "off"
	autosave_note.visible = off or OS.has_feature("web")
	# Le trait au-dessus de la ligne aussi.
	var line: Control = setting_resets.autosave_minutes.get_parent()
	line.visible = not off
	line.get_parent().get_child(line.get_index() - 1).visible = not off

# 0.1.3.4 (#441) : dans une instance, les propriétés des dossiers remplacent « Dossiers sécurisés » et « Ranger les anciens mondes ».
const INSTANCE_WORLDS := ["reglage_mondes", {
	"Mondes": {"keys": ["hide_old_worlds"], "help": ["", "Liste des mondes : anciens mondes.", "Ancien monde : son terrain ou ses animaux sont d'une version plus ancienne que ceux du jeu. Il se range tout seul dans le dossier « Versions sécurisées principale » (propriétés d'un dossier, dans Mes mondes). Cacher : les anciens mondes de ce dossier n'apparaissent plus ; ceux des autres dossiers restent toujours visibles."]},
}]

# 0.1.3.9 (#237, demande de l'utilisateur), sur Windows : revenir à OrbMeka Bureau en quittant le jeu, ou non. Un seul réglage pour tout le PC : il est dans ceux du
# bureau (desk_options.gd), qui le montre aussi ; il ne dépend donc pas de l'instance.
const DESK_PAGE := "OrbMeka Bureau"
const DESK_LABEL := "Revenir à OrbMeka Bureau quand je quitte le jeu"
const DESK_HELP := ["", "Le jeu enregistre d'abord ton monde.", "Le jeu enregistre d'abord ton monde, puis se ferme, et OrbMeka Bureau s'ouvre s'il est sur ce PC. Le même réglage est dans OrbMeka Bureau."]
var desk_return: CheckButton

func _build_desk_page() -> void:
	var box := _settings_page("general", DESK_PAGE, "launcher_bureau", null, _read_desk_return)
	_add_setting_category(box, DESK_PAGE, {"keys": [], "help": DESK_HELP})
	# ↻ → titre → catégorie, dont le contenu est le dernier. Un seul réglage : le ↻ du titre suffit.
	var header: Node = category_resets[DESK_PAGE].get_parent()
	category_resets[DESK_PAGE].pressed.connect(func() -> void: _want_desk_return(true))
	var row := HBoxContainer.new()
	_sep(row, 10)
	header.get_parent().get_child(-1).add_child(row)
	var label := _text_label()
	label.text = DESK_LABEL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	desk_return = CheckButton.new()
	desk_return.tooltip_text = DESK_LABEL
	desk_return.accessibility_name = DESK_LABEL
	desk_return.toggled.connect(_want_desk_return)
	_sounds().attach(desk_return)
	row.add_child(desk_return)

# Relu à chaque ouverture de la page : il a pu changer dans OrbMeka Bureau.
func _read_desk_return() -> void:
	desk_return.set_pressed_no_signal(GameDoor.returns_wanted())

func _want_desk_return(on: bool) -> void:
	if not GameDoor.want_return(on):
		settings_message.text = "Ce réglage n'a pas pu être enregistré : ferme OrbMeka Bureau, puis réessaie."
	_read_desk_return()

func _build_general_section(parent: Node) -> void:
	_build_category_pages("general", GENERAL_PAGES.merged({"Mondes": INSTANCE_WORLDS}, true) if real_folders else GENERAL_PAGES)
	_build_autosave()
	if GameDoor.on():
		_build_desk_page()
	_common_note(parent)

# Sous les réglages communs à tous les mondes (Paramètres généraux, Son, Vidéo).
func _common_note(parent: Node) -> void:
	_explanation(parent, ["", "Commun à tous les mondes.", "Commun à tous les mondes. Champ vide : défaut."])
	parent.get_child(-1).theme_type_variation = "OrbNote"
