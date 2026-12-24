extends RefCounted
# 0.1.2.3 (#199) : panneau de commandes : le dossier « Attributs du monde ». Ses pages de réglages : scripts/world/rules_world.gd
# (0.1.2.4). Comment ajouter une page d'un autre genre : command_panel.gd (FILES).
const CommandPanel = preload("res://scripts/menus/commands/command_panel.gd")
const FOLDER := {"name": "Attributs du monde", "image": "reglage_monde", "rule": CommandPanel.BUILDER}

var panel: CommandPanel
# La page du temps, quand elle est ouverte ; et celle de la copie.
var time_page: Control
var copy_page: Control

func pages() -> Dictionary:
	var list := {
		"temps": {"name": "Temps", "image": "reglage_jour_nuit", "rule": CommandPanel.BUILDER},
		"temps/heure": {"name": "Heure et jour", "image": "reglage_jour_nuit", "rule": CommandPanel.BUILDER, "build": _build_time, "settings": []},
	}
	list.merge(CommandPanel.rule_pages("monde", panel.build_rules))
	list.copier = {"name": "Copier vers un autre monde", "image": "reglage_mondes", "rule": CommandPanel.BUILDER, "build": _build_copy}
	return list

func _build_time(parent: Node) -> void:
	time_page = load("res://scripts/menus/commands/command_time.gd").new()
	time_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(time_page)
	time_page.setup(panel.world, panel.text_scale())

func _build_copy(parent: Node) -> void:
	copy_page = load("res://scripts/menus/commands/command_copy.gd").new()
	parent.add_child(copy_page)
	copy_page.setup(panel)
