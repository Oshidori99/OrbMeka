extends "res://scripts/menus/settings/settings_world.gd"
# Paramètres → Paramètres généraux : communs à tous les mondes. Un sous-menu par catégorie (0.1.2.1, #424).
# Le son a son propre dossier depuis la 0.1.2.3 (#429, settings_sound.gd).

const GENERAL_PAGES := {
	"Textes": ["reglage_textes", {
		"Textes": {"keys": ["text_detail"], "help": ["", "Détail des explications.", "Quantité de détails dans les explications : − l'essentiel, + tout."]},
	}],
	# 0.0.8.1 (#205) : choix proposé à la création d'un monde ; chaque monde garde le sien (Paramètres → Monde).
	"Survie": ["reglage_survie", {
		"Survie": {"keys": ["death_items"], "help": ["", "Objets à la mort, pour les nouveaux mondes.", "En Survie, quand la vie tombe à 0 : les objets portés tombent sur place (à récupérer, ils restent au sol) ou on les garde. Ce choix est proposé à la création d'un monde ; chaque monde garde ensuite le sien, modifiable dans Paramètres → Monde en partie."]},
	}],
	"Mondes": ["reglage_mondes", {
		"Mondes": {"keys": ["hide_old_worlds", "world_shelves", "auto_secure_old"], "help": ["", "Liste des mondes : anciens mondes, dossiers sécurisés.", "Ancien monde : son terrain ou ses animaux sont d'une version plus ancienne que ceux du jeu. Cacher : ils n'apparaissent plus dans « Par défaut », sauf ceux que vous y ramenez. Dossiers sécurisés : trois listes dans Mes mondes (Par défaut, Sécurisés, Versions sécurisées) et des sous-dossiers ; les mondes mis en sécurité sont rangés à part, hors de portée des anciennes versions du jeu. Ranger : avec les dossiers, les anciens mondes vont tout seuls dans « Versions sécurisées », sauf ceux ramenés dans « Par défaut » (exceptions)."]},
	}],
}

# 0.1.3.4 (#441) : dans une instance, les propriétés des dossiers remplacent « Dossiers sécurisés » et « Ranger les anciens mondes ».
const INSTANCE_WORLDS := ["reglage_mondes", {
	"Mondes": {"keys": ["hide_old_worlds"], "help": ["", "Liste des mondes : anciens mondes.", "Ancien monde : son terrain ou ses animaux sont d'une version plus ancienne que ceux du jeu. Il se range tout seul dans le dossier « Versions sécurisées principale » (propriétés d'un dossier, dans Mes mondes). Cacher : les anciens mondes de ce dossier n'apparaissent plus ; ceux des autres dossiers restent toujours visibles."]},
}]

func _build_general_section(parent: Node) -> void:
	_build_category_pages("general", GENERAL_PAGES.merged({"Mondes": INSTANCE_WORLDS}, true) if real_folders else GENERAL_PAGES)
	_common_note(parent)

# Sous les réglages communs à tous les mondes (Paramètres généraux, Son, Vidéo).
func _common_note(parent: Node) -> void:
	_explanation(parent, ["", "Commun à tous les mondes.", "Commun à tous les mondes. Champ vide : défaut."])
	parent.get_child(-1).theme_type_variation = "OrbNote"
