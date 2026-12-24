extends RefCounted
# 0.1.2.3 (#199) : panneau de commandes : le dossier « Réglages du joueur ». Comment ajouter une page : command_panel.gd (FILES).
# Encore vide : il ne se montre pas. Rempli en 0.1.2.4 (temps de casse, temps de creusage…).
const CommandPanel = preload("res://scripts/menus/commands/command_panel.gd")
const FOLDER := {"name": "Réglages du joueur", "image": "reglage_personnage", "rule": CommandPanel.BUILDER}

var panel: CommandPanel

func pages() -> Dictionary:
	return {}
