@tool
extends EditorExportPlugin
# Export Windows seulement : ajoute orbmeka_demarrage.dll à côté d'OrbMeka.exe, et dit à Godot de la charger au tout début.
# Pourquoi cette DLL : orbmeka_demarrage.c (arrêt brutal au premier lancement). OrbMeka Bureau (0.1.3.9, #237) n'en a pas besoin : il dessine en OpenGL, sans arrêt
# sur 154 premiers lancements, et reste ainsi un seul fichier. Pas de fichier .gdextension dans le projet : Godot
# le chercherait aussi sous Linux (tests GitHub) et sur le Web, avec une erreur à chaque fois.
# Lancé depuis Godot (F5, 0.1.4.1, #532) : depuis_godot/, que Godot ne regarde pas (.gdignore) ; le premier script du jeu la charge (scripts/menus/first_window.gd : protect).
const LIBRARY := "res://addons/demarrage_windows/orbmeka_demarrage.dll"
const EXTENSION := "res://addons/demarrage_windows/orbmeka_demarrage.gdextension"
# La liste que Godot lit avant la carte graphique. Une vraie extension ajoutée un jour au projet a la sienne : la compléter alors ici.
const LIST := "res://.godot/extension_list.cfg"

func _get_name() -> String:
	return "OrbMekaStart"

static func extension_text() -> String:
	return "[configuration]\nentry_symbol = \"orbmeka_demarrage\"\ncompatibility_minimum = \"4.7\"\n\n[libraries]\nwindows.x86_64 = \"%s\"\n" % LIBRARY

func _export_begin(features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
	if not features.has("windows") or features.has("bureau"):
		return
	if not FileAccess.file_exists(LIBRARY) or FileAccess.file_exists(LIST):
		push_error("Démarrage de Windows : %s." % ("une autre extension a déjà sa liste, à compléter" if FileAccess.file_exists(LIST) else "DLL absente"))
		return
	add_shared_object(LIBRARY, PackedStringArray(), "")
	add_file(EXTENSION, extension_text().to_utf8_buffer(), false)
	add_file(LIST, (EXTENSION + "\n").to_utf8_buffer(), false)
