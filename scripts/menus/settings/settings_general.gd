extends "res://scripts/menus/settings/settings_world.gd"
# Paramètres → Paramètres généraux : communs à tous les mondes. Un sous-menu par catégorie (0.1.2.1, #424).

const GENERAL_PAGES := {
	"Son": ["reglage_son", {
		"Son": {"keys": ["music_volume", "effects_volume", "ambience_volume", "menu_volume", "character_volume"], "help": ["", "Volumes de la musique, des effets, de l'ambiance, des menus et des personnages.", "Musique ; effets : pas, terrain creusé ou posé, coups de hache et de pioche ; ambiance : eau, feu, grottes. Volume des petits sons des menus (survol, clic, retour), et des voix et cris des personnages quand on les choisit ; 0 = muet. Voix : synthèse vocale de l'ordinateur (rien n'est enregistré)."]},
	}],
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

func _build_general_section(parent: Node) -> void:
	_build_category_pages("general", GENERAL_PAGES)
	_common_note(parent)

# Sous les réglages communs à tous les mondes (Paramètres généraux, Vidéo).
func _common_note(parent: Node) -> void:
	_explanation(parent, ["", "Commun à tous les mondes.", "Commun à tous les mondes. Champ vide : défaut."])
	parent.get_child(-1).theme_type_variation = "OrbNote"
