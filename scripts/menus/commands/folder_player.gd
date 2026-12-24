extends RefCounted
# 0.1.2.3 (#199) : panneau de commandes : le dossier « Réglages du joueur ». Ses pages et leurs réglages : scripts/world/rules_player.gd
# (0.1.2.4). Comment ajouter une page d'un autre genre : command_panel.gd (FILES).
const CommandPanel = preload("res://scripts/menus/commands/command_panel.gd")
const FOLDER := {"name": "Réglages du joueur", "image": "reglage_personnage", "rule": CommandPanel.BUILDER}

var panel: CommandPanel

func pages() -> Dictionary:
	return CommandPanel.rule_pages("joueur", panel.build_rules)
