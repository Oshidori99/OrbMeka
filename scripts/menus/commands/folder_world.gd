extends RefCounted
# 0.1.2.3 (#199) : panneau de commandes : le dossier « Attributs du monde ». Comment ajouter une page : command_panel.gd (FILES).
# Prévu en 0.1.2.4 : « Règles du monde ».
const CommandPanel = preload("res://scripts/menus/commands/command_panel.gd")
const FOLDER := {"name": "Attributs du monde", "image": "reglage_monde", "rule": CommandPanel.BUILDER}

var panel: CommandPanel
# La page du temps, quand elle est ouverte.
var time_page: Control

func pages() -> Dictionary:
	return {
		"temps": {"name": "Temps", "image": "reglage_jour_nuit", "rule": CommandPanel.BUILDER, "build": _build_time},
	}

func _build_time(parent: Node) -> void:
	time_page = load("res://scripts/menus/commands/command_time.gd").new()
	time_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(time_page)
	time_page.setup(panel.world, panel.text_scale())
