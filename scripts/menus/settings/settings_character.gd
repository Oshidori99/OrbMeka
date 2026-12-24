extends "res://scripts/menus/settings/settings_video.gd"
# Paramètres → Personnage : une seule page, sans sous-menus.

# Onglet Personnage (0.0.3.16), entre Contrôles et Attributs : quatre personnages simples,
# un aperçu et un bouton chacun. Le choix est enregistré aussitôt et vaut pour la partie.
var animal_warning: RichTextLabel

func _build_character_section(box: Node) -> void:
	var top := HBoxContainer.new()
	_sep(top, 10)
	box.add_child(top)
	_explanation(top, ["", "Choisissez votre personnage et sa peau.", "Choisissez votre personnage : peau claire en haut, brune au milieu, foncée en bas, animaux tout en bas. Vous le serez dans la partie, même si on ne peut pas encore se voir."])
	top.get_child(-1).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var reset := _button("↻", top, reset_character)
	_min_size(reset, Vector2(42, 0))
	reset.tooltip_text = "Rétablir le défaut : " + UserSettings.CHOICES.character.options[UserSettings.CHOICES.character.default] + ", " + UserSettings.CHOICES.skin.options[UserSettings.CHOICES.skin.default].to_lower()
	setting_resets["character"] = reset
	setting_resets["skin"] = reset
	# 0.0.8.54 (lot C1, demande de l'utilisateur) : un animal choisi : avertissement en rouge (pas encore de squelette :
	# pas d'animations avec les sacs, beaucoup d'autres manquent).
	animal_warning = _text_label()
	# 0.0.8.60 (lot X3) : ses pattes, ses mains et sa queue bougent maintenant ; il ne tient rien et ne fait pas les gestes.
	animal_warning.text = "Attention : avec un animal, pas d'animations avec les sacs ni d'objet tenu, et des animations manquent encore (gestes des mains, se baisser, enjamber)."
	animal_warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	animal_warning.add_theme_color_override("default_color", Color("#ff6b6b"))
	animal_warning.visible = false
	box.add_child(animal_warning)
	# 0.0.3.22 : une rangée par ton de peau (claire, brune, foncée), puis les animaux tout en bas (0.0.3.23 : six par rangée).
	# Carte « boy9:light » : personnage et ton choisis ensemble ; un animal garde le ton enregistré.
	var cards := GridContainer.new()
	cards.add_theme_constant_override("h_separation", 10)
	cards.add_theme_constant_override("v_separation", 8)
	box.add_child(cards)
	var group := ButtonGroup.new()
	choice_buttons["character"] = {}
	choice_buttons["skin"] = {}
	var rows: Array = []
	for skin in CharacterPreview.SKINS:
		rows.append([CharacterPreview.SKINS[skin].name, skin, CharacterPreview.CHARACTERS.keys().filter(func(id): return CharacterPreview.is_human(id))])
	rows.append(["Animaux", "", CharacterPreview.CHARACTERS.keys().filter(func(id): return not CharacterPreview.is_human(id))])
	var per_row := 0
	for row in rows:
		per_row = maxi(per_row, row[2].size())
	cards.columns = per_row + 1
	for row in rows:
		var heading := _text_label()
		heading.text = row[0]
		heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cards.add_child(heading)
		for column_index in range(per_row):
			if column_index >= row[2].size():
				cards.add_child(Control.new())
				continue
			var id: String = row[2][column_index]
			var skin: String = row[1]
			var card_id := id + (":" + skin if not skin.is_empty() else "")
			var data: Dictionary = CharacterPreview.CHARACTERS[id]
			var card := PanelContainer.new()
			card.theme_type_variation = "OrbInsetDeep"
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cards.add_child(card)
			var column := VBoxContainer.new()
			_sep(column, 4)
			card.add_child(column)
			var preview := CharacterPreview.new()
			preview.character = id
			if not skin.is_empty():
				preview.skin = skin
			_min_size(preview, Vector2(60, 96))
			column.add_child(preview)
			character_previews[card_id] = preview
			var button := _button(data.name, column, func(): _choose_character(id, skin))
			button.theme_type_variation = "OrbTab"
			button.toggle_mode = true
			button.button_group = group
			button.tooltip_text = "%s (%s)" % [data.name, data.age] if skin.is_empty() else "%s, %s (%s)" % [data.name, CharacterPreview.SKINS[skin].name.to_lower(), data.age]
			character_buttons[card_id] = button
			# 0.0.3.27 : un clic sur l'aperçu (ou le cadre) choisit aussi le personnage.
			preview.mouse_filter = Control.MOUSE_FILTER_PASS
			column.mouse_filter = Control.MOUSE_FILTER_PASS
			card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			card.tooltip_text = button.tooltip_text
			card.gui_input.connect(func(event: InputEvent): _click_character_card(event, button, id, skin))

# Clic gauche sur une carte : comme son bouton, qui prend aussi le focus (clavier).
func _click_character_card(event: InputEvent, button: Button, id: String, skin: String) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		button.grab_focus()
		_choose_character(id, skin)
		get_viewport().set_input_as_handled()

# ↻ du menu Personnage : Garçon 14 ans, peau claire.
func reset_character() -> void:
	_set_default("skin")
	reset_setting("character")

func _choose_character(id: String, skin: String) -> void:
	choice_values["character"] = id
	if not skin.is_empty():
		choice_values["skin"] = skin
	_refresh_character_cards()
	_autosave()
	# 0.0.4.12 : le personnage choisi parle (humain) ou pousse son cri (animal).
	_voices().speak(id, CharacterPreview.CHARACTERS.get(id, {}).get("age", "adulte"))

func _refresh_character_cards() -> void:
	var id: String = choice_values.get("character", UserSettings.CHOICES.character.default)
	var skin: String = choice_values.get("skin", UserSettings.CHOICES.skin.default)
	var selected := id + ":" + skin if CharacterPreview.is_human(id) else id
	for card_id in character_buttons:
		character_buttons[card_id].set_pressed_no_signal(card_id == selected)
	if is_instance_valid(animal_warning):
		animal_warning.visible = CharacterPreview.CHARACTERS.has(id) and not CharacterPreview.is_human(id)
