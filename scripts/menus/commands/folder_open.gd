extends RefCounted
# 0.1.2.3 (#199) : panneau de commandes : le dossier « Ouvrir » : les menus du jeu, et ses sons (un dossier par thème, page
# command_sounds.gd). Permis partout, aussi en Survie. Comment ajouter une page : command_panel.gd (FILES).
const CommandPanel = preload("res://scripts/menus/commands/command_panel.gd")
const CommandSounds = preload("res://scripts/menus/commands/command_sounds.gd")
const Controls = preload("res://scripts/menus/controls.gd")
const FOLDER := {"name": "Ouvrir", "image": "reglage_raccourcis", "rule": CommandPanel.EVERYWHERE}
# « opens » : la fonction du monde qui l'ouvre, ou une page du menu Échap (settings, world_info) ; « key » : son action dans
# Contrôles (sa touche au survol).
const MENUS := {
	"inventaire": {"name": "Inventaire", "image": "reglage_inventaire", "opens": "open_inventory", "key": "inventory", "rule": CommandPanel.EVERYWHERE},
	"fabrication": {"name": "Fabrication", "image": "assembler", "opens": "open_crafting", "key": "crafting", "rule": CommandPanel.EVERYWHERE},
	"carnet": {"name": "Carnet de route", "image": "reglage_textes", "opens": "open_notebook", "key": "notebook", "rule": CommandPanel.EVERYWHERE},
	"carte": {"name": "Grande carte", "image": "reglage_carte", "opens": "open_map", "key": "map", "rule": CommandPanel.EVERYWHERE},
	"actions": {"name": "Menu des actions", "image": "creuser", "opens": "open_action_menu", "key": "brush_next", "rule": CommandPanel.EVERYWHERE},
	"parametres": {"name": "Paramètres", "image": "reglage_generaux", "opens": "settings", "rule": CommandPanel.EVERYWHERE},
	"informations": {"name": "Informations du monde", "image": "infos_jeu", "opens": "world_info", "key": "world_info_page", "rule": CommandPanel.EVERYWHERE},
}

var panel: CommandPanel
var menu_buttons := {}
# La page de sons ouverte.
var sounds_page: CommandSounds

func pages() -> Dictionary:
	var list := {
		"menus": {"name": "Menus", "image": "reglage_menus", "rule": CommandPanel.EVERYWHERE, "build": _build_menus},
		"sons": {"name": "Sons", "image": "reglage_son", "rule": CommandPanel.EVERYWHERE},
	}
	for group: String in CommandSounds.THEMES:
		list["sons/" + group] = {"name": CommandSounds.THEMES[group][0], "image": CommandSounds.THEMES[group][1], "rule": CommandPanel.EVERYWHERE, "build": _build_sounds.bind(group)}
	return list

func _build_menus(parent: Node) -> void:
	var flow := panel.tile_flow(parent)
	menu_buttons = {}
	for id: String in MENUS:
		var entry: Dictionary = MENUS[id]
		var tile := panel.tile(flow, entry.name, entry.image, entry.rule, open_menu.bind(id))
		if entry.has("key") and not tile.disabled:
			tile.tooltip_text = Controls.label(panel.app.settings.controls[entry.key])
		menu_buttons[id] = tile

# Le panneau se ferme et le menu s'ouvre comme avec sa touche (app.gd).
func open_menu(id: String) -> void:
	if panel.allowed(MENUS[id].rule):
		panel.app.open_from_commands(MENUS[id].opens)

func _build_sounds(parent: Node, group: String) -> void:
	sounds_page = CommandSounds.new()
	parent.add_child(sounds_page)
	sounds_page.setup(panel, group)
