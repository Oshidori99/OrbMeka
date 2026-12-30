extends "res://scripts/menus/app_settings.gd"
# Paramètres → Monde (0.0.7 ; en partie seulement) : les réglages du monde ouvert, enregistrés aussitôt avec lui.
# Sous-menus (0.1.2.1, #424) : Partie, Jour et nuit.

# Réglages du temps (Catalog.TIME_OPTIONS) du sous-menu Jour et nuit ; les autres vont dans Partie.
const DAY_KEYS := ["day_cycle", "day_length", "moon_cycle"]

# 0.1.2.4 (demande de l'utilisateur) : avant le premier passage en Créatif, un avertissement.
const CREATIVE_NOTE := "Les statistiques du monde diront pour toujours qu'il est passé en Créatif."

var creative_gate: VBoxContainer
var creative_confirm: Button
var creative_cancel: Button
var game_mode_buttons: Dictionary = {}
var death_items_buttons: Dictionary = {}
var time_buttons: Dictionary = {}

func _build_world_section(parent: Node) -> void:
	var play := _settings_page("world", "Partie", "reglage_partie")
	# Survie à gauche, Créatif à droite.
	game_mode_buttons = _world_choice(play, "Mode de jeu", {Catalog.GAME_SURVIVAL: Catalog.GAME_MODES[Catalog.GAME_SURVIVAL], Catalog.GAME_CREATIVE: Catalog.GAME_MODES[Catalog.GAME_CREATIVE]}, ask_world_game_mode)
	creative_gate = VBoxContainer.new()
	_sep(creative_gate, 6)
	play.add_child(creative_gate)
	var warning := _text_label()
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warning.text = "Passer en Créatif ? " + CREATIVE_NOTE + "\nLe retour en Survie reste possible, mais pas d'effacer cette mention."
	creative_gate.add_child(warning)
	creative_confirm = _button("Confirmer : passer en Créatif", creative_gate, set_world_game_mode.bind(Catalog.GAME_CREATIVE))
	creative_cancel = _button("Annuler", creative_gate, _refresh_world_section)
	creative_gate.visible = false
	# 0.0.8.1 (#205, demande de l'utilisateur) : objets à la mort (Survie), propre à ce monde.
	death_items_buttons = _world_choice(play, "Objets à la mort", Catalog.DEATH_ITEMS, set_world_death_items)
	var day := _settings_page("world", "Jour et nuit", "reglage_jour_nuit")
	for key in Catalog.TIME_OPTIONS:
		var spec: Dictionary = Catalog.TIME_OPTIONS[key]
		time_buttons[key] = _world_choice(day if key in DAY_KEYS else play, spec.label, spec.options, func(choice: String): set_world_time_option(key, choice))
	_explanation(parent, ["", "Propre à ce monde.", "Propre à ce monde, enregistré avec lui. Jour et nuit : la durée d'une journée et la pleine lune (0.0.8.43). Objets à la mort (Survie) : ils tombent sur place, à récupérer (ils restent au sol), ou on les garde. Rattraper le temps (0.0.9.2) : au retour dans un endroit quitté, les animaux ont continué leur vie (Oui) ou sont retrouvés tels quels (Non). Difficulté (0.0.9.12) : Céleste et Paix, personne ne vous attaque (Céleste : aucun dégât, un coup sur un céleste devient une caresse, ils vous font toujours confiance ; Paix : dégâts ×0,5) ; Facile, Moyen, Difficile : dégâts reçus ×0,5, ×1, ×1,5, 2, 3 ou 4 animaux qui mordent en même temps, éclair de Nekoshi céleste 50, 70 ou fatal."])
	parent.get_child(-1).theme_type_variation = "OrbNote"

# Une ligne : le nom, puis un bouton par choix. Rend choix → bouton.
func _world_choice(parent: Node, text: String, options: Dictionary, action: Callable) -> Dictionary:
	_row_line(parent)
	var row := HBoxContainer.new()
	_sep(row, 10)
	parent.add_child(row)
	var label := _text_label()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var group := ButtonGroup.new()
	var buttons := {}
	for choice in options:
		var button := _button(options[choice], row, action.bind(choice))
		button.theme_type_variation = "OrbTab"
		button.toggle_mode = true
		button.button_group = group
		_min_size(button, Vector2(52, 0))
		buttons[choice] = button
	return buttons

func _refresh_world_section() -> void:
	var item: Dictionary = catalog.find_world(current_world_id)
	creative_gate.visible = false
	var current: String = item.get("game_mode", Catalog.GAME_CREATIVE)
	for game_mode in game_mode_buttons:
		game_mode_buttons[game_mode].set_pressed_no_signal(game_mode == current)
	var death: String = item.get("death_items", Catalog.DEATH_DROP)
	for key in time_buttons:
		var chosen: String = item.get(key, Catalog.TIME_OPTIONS[key].default)
		for choice in time_buttons[key]:
			time_buttons[key][choice].set_pressed_no_signal(choice == chosen)
	for choice in death_items_buttons:
		death_items_buttons[choice].set_pressed_no_signal(choice == death)

# Définie dans settings_attributes.gd : la distance de modification dépend du mode (0.1.4, #129).
func _game_mode_changed() -> void:
	pass

func set_world_time_option(key: String, choice: String) -> void:
	if current_world_id.is_empty():
		return
	if catalog.set_time_option(current_world_id, key, choice):
		settings_message.text = "%s : %s." % [Catalog.TIME_OPTIONS[key].label, Catalog.option_text(key, choice).to_lower()]
		if is_instance_valid(active_world):
			var item: Dictionary = catalog.find_world(current_world_id)
			active_world.set_world_time_options(item.get("day_cycle", "cycle"), int(item.get("day_length", "24")), int(item.get("moon_cycle", "28")))
			active_world.set_world_catch_up(item.get("catch_up", "yes") == "yes")
			active_world.set_world_difficulty(str(item.get("difficulty", "moyen")))
	else:
		settings_message.text = catalog.last_error
	_refresh_world_section()

func set_world_death_items(choice: String) -> void:
	if current_world_id.is_empty():
		return
	if catalog.set_death_items(current_world_id, choice):
		settings_message.text = "Objets à la mort : %s." % Catalog.DEATH_ITEMS[choice].to_lower()
		if is_instance_valid(active_world):
			active_world.death_items = choice
	else:
		settings_message.text = catalog.last_error
	_refresh_world_section()

# Le bouton Créatif : la première fois, l'avertissement d'abord (le monde reste en Survie jusqu'à « Confirmer »).
func ask_world_game_mode(game_mode: String) -> void:
	if game_mode == Catalog.GAME_CREATIVE and not Catalog.creative_used(catalog.find_world(current_world_id)):
		_refresh_world_section()
		creative_gate.visible = true
		creative_cancel.grab_focus()
		return
	set_world_game_mode(game_mode)

func set_world_game_mode(game_mode: String) -> void:
	if current_world_id.is_empty():
		return
	if catalog.set_game_mode(current_world_id, game_mode):
		settings_message.text = "Mode de jeu : %s." % Catalog.GAME_MODES[game_mode]
		# 0.0.7.2 : l'inventaire du mode choisi, tout de suite. 0.0.8.25 : le même inventaire, rangé selon ce mode.
		if is_instance_valid(active_world):
			active_world.creative_used = Catalog.creative_used(catalog.find_world(current_world_id))
			active_world.set_game_mode(game_mode, true)
			_game_mode_changed()
	else:
		settings_message.text = catalog.last_error
	_refresh_world_section()
