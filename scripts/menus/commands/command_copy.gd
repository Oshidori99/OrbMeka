extends VBoxContainer
# 0.1.2.4 (#199, choix de l'utilisateur) : panneau de commandes : copier tous les réglages de ce monde (Attributs du monde et Réglages du
# joueur) vers un autre. Ils remplacent les siens : on choisit le monde, puis on confirme.
const CommandPanel = preload("res://scripts/menus/commands/command_panel.gd")
const Rules = preload("res://scripts/world/rules.gd")

var panel: CommandPanel
var title: Label
var world_buttons := {}
var confirm_button: Button
var target := ""
var _worlds: HFlowContainer

func setup(owner_panel: CommandPanel) -> void:
	panel = owner_panel
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", panel.px(12))
	title = Label.new()
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(title)
	_worlds = panel.tile_flow(self)
	for item: Dictionary in panel.app.catalog.worlds:
		if item.id != panel.app.current_world_id:
			world_buttons[item.id] = panel.picture_button(item.name, "reglage_monde", _worlds, choose.bind(item.id))
	confirm_button = panel.button("", self, copy)
	confirm_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	confirm_button.hide()
	title.text = "Aucun autre monde." if world_buttons.is_empty() else "Vers quel monde ? (%s ici)" % count_text()

func count_text() -> String:
	var item: Dictionary = panel.app.catalog.find_world(panel.app.current_world_id)
	var count := Rules.stored.size()
	for key: String in CommandPanel.Catalog.RULE_OPTIONS:
		var origin: String = CommandPanel.Catalog.TIME_OPTIONS[key].default
		count += 1 if item.get(key, origin) != origin else 0
	return "aucun réglage changé" if count == 0 else ("1 réglage changé" if count == 1 else "%d réglages changés" % count)

func choose(id: String) -> void:
	target = id
	for other: String in world_buttons:
		panel._choose(world_buttons[other], other == id)
	confirm_button.text = "Remplacer les réglages de « %s »" % panel.app.catalog.find_world(id).name
	confirm_button.show()
	confirm_button.grab_focus()

func copy() -> void:
	var catalog: RefCounted = panel.app.catalog
	var done: bool = panel.app.store_rules() and catalog.copy_rules(panel.app.current_world_id, target)
	title.text = "Copié vers « %s »." % catalog.find_world(target).name if done else catalog.last_error
	confirm_button.hide()
	panel._choose(world_buttons[target], false)
	world_buttons[target].grab_focus()
