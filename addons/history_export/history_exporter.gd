@tool
extends EditorExportPlugin

# Textes du dépôt lus par le jeu, que Godot n'exporte pas de lui-même. Mêmes chemins que HISTORY_PATH et VERSIONS_PATH dans
# scripts/menus/app_base.gd.
const TEXTS := [
	"res://docs/HISTORIQUE.txt",
	# 0.1.2.3 (#428) : Aide et info → Organisation des versions.
	"res://docs/ORGANISATION-DES-VERSIONS.md",
]

# OrbMeka Bureau (0.1.3.9, #237) : les notes du jeu, pour les versions du launcher, et les siennes.
const DESK_TEXTS := ["res://docs/HISTORIQUE.txt", "res://docs/BUREAU-HISTORIQUE.txt"]

func _get_name() -> String:
	return "OrbMekaHistory"

func _export_begin(features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
	for path: String in (DESK_TEXTS if features.has("bureau") else TEXTS):
		var file := FileAccess.open(path, FileAccess.READ)
		if file != null:
			add_file(path, file.get_buffer(file.get_length()), false)
		else:
			push_warning("%s indisponible pour l'export." % path.get_file())
