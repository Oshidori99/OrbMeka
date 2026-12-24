extends "res://scripts/menus/settings/settings_column.gd"
# Paramètres → Contrôles (touches, options, en même temps, après, recherche, Conflits) et touches à combinaisons envoyées au jeu.
# Sous-menus (0.1.2.1, #424) : Souris, Toutes les touches (avec la recherche), un par partie, puis Modes. Une seule liste de
# touches, partagée : chaque sous-menu n'en montre que ses parties (_show_control_groups).
# 0.1.2.6 (#275) : une petite image à gauche de chaque action (settings/control_images.gd).

const ControlImage = preload("res://scripts/menus/settings/control_images.gd")

const MOUSE_CATEGORY := {"keys": ["mouse_sensitivity", "scroll_speed"], "help": ["", "Rotation de la vue et molette.", "Sensibilité : vitesse de rotation de la vue en jeu. Vitesse de défilement : distance parcourue à chaque cran de la molette dans les menus, les listes et l'inventaire (100 % : vitesse d'origine)."]}
# Nom → [image, parties de Controls.GROUPS montrées]. Aucune partie : toutes, avec la recherche.
const CONTROLS_PAGES := {
	"Toutes les touches": ["reglage_touches", []],
	"Mouvements": ["reglage_mouvements", ["Mouvements"]],
	"Blocs": ["reglage_blocs", ["Blocs"]],
	"Inventaire": ["reglage_inventaire", ["Inventaire"]],
	"Vitesses": ["reglage_vitesses", ["Vitesses", "Vitesses — réinitialiser"]],
	"Raccourcis": ["reglage_raccourcis", ["Raccourcis", "Menus"]],
}
var control_groups_shown: Array = []
var controls_bars: VBoxContainer
# Petites images : à 18 px de texte (30 px pour le texte normal, 13 px). Action → une par ligne (vide pour les options suivantes).
const CONTROL_IMAGE := 42.0
const NAME_LINES := 3
var control_images: Dictionary = {}

# Onglet Contrôles (0.0.3.12), entre Vidéo et Attributs : une touche par action,
# Échap pendant le choix = aucune touche, ↻ par action et pour tout.
func _build_controls_section(parent: Node) -> void:
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_END
	parent.add_child(top)
	_add_adapt_button(top)
	controls_reset_all_button = _button("↻ Tout réinitialiser", top, reset_all_controls)
	controls_reset_all_button.tooltip_text = "Rétablir toutes les touches par défaut"
	# 0.0.7.35 (demande de l'utilisateur) : Souris tout en haut (sensibilité, vitesse de défilement).
	_add_setting_category(_settings_page("controls", "Souris", "reglage_souris"), "Souris", MOUSE_CATEGORY)
	var box: VBoxContainer = null
	for page_name in CONTROLS_PAGES:
		box = _settings_page("controls", page_name, CONTROLS_PAGES[page_name][0], box, _show_control_groups.bind(CONTROLS_PAGES[page_name][1]))
	_build_controls_search(box)
	var inset := PanelContainer.new()
	inset.theme_type_variation = "OrbInsetDeep"
	box.add_child(inset)
	var list := VBoxContainer.new()
	_sep(list, 10)
	inset.add_child(list)
	_explanation(list, ["", "Cliquez une touche puis appuyez sur la nouvelle. Échap : annuler. ✕ : aucune. + : options et combinaisons.", "Cliquez une touche, puis appuyez sur la touche voulue, ou cliquez sur la case avec le bouton de souris voulu (molette comprise). Échap ou un clic ailleurs : annuler, la touche reste. + : Nouvelle option (une autre façon de faire l'action), Simultanément (accolade sous les touches), Appuyer après (→ ; 0,5 s au plus entre deux, la même touche deux fois = double appui) ; 4 touches et 3 options au plus. ✕ retire une touche ou une option ; sur une touche seule, la désactive (Aucune). Les flèches ← → restent toujours actives pour aller de côté. Seule Échap (Menus) est réservée ; F1 à F2 se changent dans Raccourcis."])
	# Parties (0.0.4.8) : Mouvements, Blocs, Vitesses, puis Menus (touches réservées).
	for group in Controls.GROUPS:
		_explanation(list, group)
		list.get_child(-1).theme_type_variation = "OrbSection"
		control_group_labels[group] = list.get_child(-1)
		_add_group_reset(list.get_child(-1), group)
		var group_body := _fold_body(list)
		control_group_bodies[group] = group_body
		for action in Controls.GROUPS[group]:
			_add_control_row(group_body, action)
	_explanation(list, "Menus")
	list.get_child(-1).theme_type_variation = "OrbSection"
	control_group_labels.Menus = list.get_child(-1)
	var menus_body := _fold_body(list)
	control_group_bodies.Menus = menus_body
	for entry in Controls.MENU_KEYS:
		_row_line(menus_body)
		var menu_row := HBoxContainer.new()
		_sep(menu_row, 6)
		menus_body.add_child(menu_row)
		var menu_label := _text_label()
		menu_label.text = entry[0]
		menu_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var menu_image := ControlImage.new(entry[0])
		menu_row.add_child(menu_image)
		menu_row.add_child(menu_label)
		var fixed := _button(entry[1], menu_row, func(): pass)
		_min_size(fixed, Vector2(170, 0))
		fixed.disabled = true
		fixed.tooltip_text = "Touche réservée, non modifiable"
		control_menu_buttons[entry[0]] = fixed
		control_images[entry[0]] = [menu_image]
	_build_control_options(_settings_page("controls", "Modes", "reglage_modes"))

# Montre seulement ces parties de la liste des touches (aucune : toutes, avec la recherche).
func _show_control_groups(groups: Array) -> void:
	control_groups_shown = groups
	controls_bars.visible = groups.is_empty()
	_filter_controls()

# Une action de Contrôles (0.0.4.20) : un bloc, refait à chaque changement, avec une ligne par option
# (Avancer, Avancer (2)…). Sur chaque ligne : les touches (accolade sous celles simultanées, → entre deux
# étapes, ✕ sur chaque touche ajoutée), ↻ (première ligne), puis + : Nouvelle option, Simultanément,
# Appuyer après. Un clic sur le nom replie ou déplie les options suivantes.
# 0.0.4.22 : ↻ à droite du titre d'une partie (le titre passe dans une ligne avec le bouton).
func _add_group_reset(title: Control, group: String) -> void:
	var list := title.get_parent()
	var line := HBoxContainer.new()
	list.add_child(line)
	list.move_child(line, title.get_index())
	list.remove_child(title)
	line.add_child(title)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var reset := _button("↻", line, func(): reset_control_group(group))
	_min_size(reset, Vector2(42, 0))
	reset.tooltip_text = "Rétablir les touches de « %s » par défaut" % group
	control_group_resets[group] = reset

func _add_control_row(list: Node, action: String) -> void:
	_row_line(list)
	var block := VBoxContainer.new()
	_sep(block, 4)
	list.add_child(block)
	control_action_boxes[action] = block
	_build_control_action(action)

func _control_binding(action: String) -> Dictionary:
	return control_pending.get(action, Controls.normalize(settings.controls[action]))

# filter = false : l'appelant applique la recherche une seule fois après avoir refait plusieurs actions.
func _build_control_action(action: String, filter: bool = true) -> void:
	var block: VBoxContainer = control_action_boxes[action]
	var focused := _control_focus(action, block)
	for child in block.get_children():
		for node in [child] + child.find_children("*", "Control", true, false):
			scaled_sizes.erase(node)
			scaled_separations.erase(node)
			font_sizes.erase(node)
		block.remove_child(child)
		child.queue_free()
	var binding := _control_binding(action)
	var all: Array = binding.options
	var action_name: String = Controls.ACTIONS[action].label
	control_slot_buttons[action] = []
	control_images[action] = []
	for index in range(maxi(1, all.size())):
		var combo: Dictionary = all[index] if index < all.size() else {"steps": [[{}]]}
		var row := HBoxContainer.new()
		_sep(row, 6)
		row.visible = index == 0 or control_expanded.get(action, true)
		block.add_child(row)
		var image := ControlImage.new(action if index == 0 else "")
		row.add_child(image)
		control_images[action].append(image)
		var label := _text_label()
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		if index == 0:
			control_labels[action] = label
			if all.size() > 1:
				label.text = ("▾ " if control_expanded.get(action, true) else "▸ ") + action_name
				label.mouse_filter = Control.MOUSE_FILTER_STOP
				label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
				label.tooltip_text = "Cliquer pour montrer ou cacher les autres options"
				label.gui_input.connect(func(event: InputEvent):
					if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
						toggle_control_options(action))
			else:
				label.text = action_name
		else:
			label.text = "%s (%d)" % [action_name, index + 1]
		var keys := HBoxContainer.new()
		_sep(keys, 4)
		row.add_child(keys)
		var steps: Array = combo.steps if not combo.steps.is_empty() else [[{}]]
		for step in range(steps.size()):
			if step > 0:
				var arrow := _text_label()
				arrow.text = "→"
				arrow.autowrap_mode = TextServer.AUTOWRAP_OFF
				arrow.tooltip_text = "Puis, juste après (%s s au plus)" % str(Controls.SEQUENCE_MS / 1000.0).replace(".", ",")
				keys.add_child(arrow)
			var chord_box := VBoxContainer.new()
			_sep(chord_box, 0)
			keys.add_child(chord_box)
			var chord_row := HBoxContainer.new()
			_sep(chord_row, 2)
			chord_box.add_child(chord_row)
			var chord: Array = steps[step]
			var chord_keys := []
			for part_index in range(chord.size()):
				var slot := [index, step, part_index]
				var part: Dictionary = chord[part_index]
				var waiting: bool = capturing_action == action and capturing_slot == slot
				var text := "Appuyez…" if waiting else Controls.part_label(part)
				var key_button := _button(text, chord_row, func(): start_control_capture(action, slot))
				_min_size(key_button, Vector2(110 if index == 0 and step == 0 and part_index == 0 else 90, 0))
				key_button.tooltip_text = "Changer la touche : " + label.text
				control_slot_buttons[action].append([slot, key_button])
				chord_keys.append(key_button)
				# Première touche d'une option : pas de ✕ (celui de l'option, à droite, la retire).
				if step == 0 and part_index == 0:
					if index == 0:
						control_buttons[action] = key_button
				else:
					var remove := _button("✕", chord_row, func(): remove_control_part(action, slot))
					remove.theme_type_variation = "OrbFold"
					_min_size(remove, Vector2(22, 0))
					remove.tooltip_text = "Retirer cette touche"
			if chord.size() > 1:
				_add_chord_brace(chord_box, chord_keys)
		if index == 0:
			# 0.0.6 : ✕ aussi sur la première option : une touche seule peut être désactivée (plus aucune touche).
			var remove_first := _button("✕", row, func(): remove_control_option(action, 0))
			_min_size(remove_first, Vector2(42, 0))
			remove_first.tooltip_text = "Désactiver cette touche" if all.size() <= 1 else "Retirer cette option"
			remove_first.disabled = all.is_empty()
			control_removes[action] = remove_first
			var reset := _button("↻", row, func(): reset_control(action))
			_min_size(reset, Vector2(42, 0))
			reset.tooltip_text = "Rétablir : " + Controls.label(Controls.default_for(action))
			control_resets[action] = reset
		else:
			var remove_option := _button("✕", row, func(): remove_control_option(action, index))
			_min_size(remove_option, Vector2(42, 0))
			remove_option.tooltip_text = "Retirer cette option"
		var more := MenuButton.new()
		more.text = "+"
		more.flat = false
		_min_size(more, Vector2(42, 0))
		more.tooltip_text = "Nouvelle option, simultanément, appuyer après"
		row.add_child(more)
		var popup := more.get_popup()
		var parts_count := Controls.combo_parts(combo).size()
		popup.add_item("Nouvelle option", 0)
		popup.set_item_disabled(0, all.size() >= Controls.MAX_OPTIONS)
		popup.add_item("Simultanément", 1)
		popup.set_item_disabled(1, parts_count >= Controls.MAX_KEYS or all.is_empty())
		popup.add_item("Appuyer après", 2)
		popup.set_item_disabled(2, parts_count >= Controls.MAX_KEYS or all.is_empty())
		popup.id_pressed.connect(func(id: int): control_more(action, index, id))
		if index == 0:
			control_more_buttons[action] = more
	_fit_control_rows([action])
	if not focused.is_null():
		focused.call()
	if filter:
		_filter_controls()

func apply_appearance() -> void:
	super()
	_fit_control_rows(control_images.keys())
	_fit_control_list()

# La liste garde la largeur de sa ligne la plus large, cachée ou non : le panneau ne bouge pas d'une partie à l'autre.
func _fit_control_list() -> void:
	if control_group_labels.has("Menus"):
		control_group_labels.Menus.get_parent().custom_minimum_size.x = control_action_boxes.values().map(func(box: Control) -> float: return box.get_combined_minimum_size().x).max()

# 0.1.2.6 (#275) : les images suivent la taille du texte, jamais plus hautes que les boutons de la ligne. Les noms ont un peu
# moins de place : lignes plus serrées, aucun mot coupé, NAME_LINES lignes au plus (le panneau s'élargit s'il le faut).
func _fit_control_rows(actions: Array) -> void:
	if controls_reset_all_button == null:
		return
	var side := roundf(minf(CONTROL_IMAGE * _text_scale(), controls_reset_all_button.get_combined_minimum_size().y))
	for action: String in actions:
		for image: ControlImage in control_images[action]:
			image.custom_minimum_size.x = side
			var label: RichTextLabel = image.get_parent().get_child(1)
			var font := label.get_theme_font("normal_font")
			var font_size := label.get_theme_font_size("normal_font_size")
			var line := font.get_height(font_size)
			var width := 0.0
			for word in label.text.split(" "):
				width = maxf(width, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
			while font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size).y > line * (NAME_LINES + 0.5):
				width += font_size
			label.custom_minimum_size.x = ceilf(width) + 1.0
			label.add_theme_constant_override("line_separation", -roundi(font_size * 0.22))

# 0.1.2.6 (#275) : au clavier, refaire la ligne perdait la place : la remettre sur le même bouton (✕, ↻, +), sinon sur la touche.
func _control_focus(action: String, block: Control) -> Callable:
	var before := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if before == null or not block.is_ancestor_of(before):
		return Callable()
	var place := control_buttons
	for buttons: Dictionary in [control_removes, control_resets, control_more_buttons]:
		if buttons.get(action) == before:
			place = buttons
	var hidden := not before.has_focus(true)
	return func() -> void: place[action].grab_focus(hidden)

# 0.0.4.22 : accolade dessinée sous les touches simultanées, du début de la première touche à la fin
# de la dernière (les ✕ à côté ne comptent pas).
func _add_chord_brace(chord_box: Node, keys: Array) -> void:
	var brace := Control.new()
	brace.name = "Brace"
	brace.mouse_filter = Control.MOUSE_FILTER_PASS
	brace.tooltip_text = "Simultanément"
	_min_size(brace, Vector2(0, 9))
	chord_box.add_child(brace)
	brace.draw.connect(func():
		var first: Control = keys[0]
		var last: Control = keys[-1]
		var left := first.position.x + 2.0
		var right := last.position.x + last.size.x - 2.0
		var middle := (left + right) / 2.0
		var h := brace.size.y
		var points := PackedVector2Array([Vector2(left, 0), Vector2(left + 3, h * 0.5), Vector2(middle - 4, h * 0.5), Vector2(middle, h - 1), Vector2(middle + 4, h * 0.5), Vector2(right - 3, h * 0.5), Vector2(right, 0)])
		brace.draw_polyline(points, brace.get_theme_color("font_color", "Label"), 1.5, true))
	for key in keys:
		key.item_rect_changed.connect(brace.queue_redraw)

# Menu + : 0 nouvelle option, 1 une touche de plus en même temps (dernière étape), 2 une étape après.
func control_more(action: String, option: int, choice: int) -> void:
	var binding := _control_binding(action).duplicate(true)
	var all: Array = binding.options
	if all.is_empty():
		all.append({"steps": [[{}]]})
	match choice:
		0:
			if all.size() >= Controls.MAX_OPTIONS:
				return
			all.append({"steps": [[{}]]})
			control_expanded[action] = true
			control_pending[action] = binding
			start_control_capture(action, [all.size() - 1, 0, 0])
		1, 2:
			var combo: Dictionary = all[option]
			if Controls.combo_parts(combo).size() >= Controls.MAX_KEYS:
				return
			if choice == 1:
				combo.steps[-1].append({})
				control_pending[action] = binding
				start_control_capture(action, [option, combo.steps.size() - 1, combo.steps[-1].size() - 1])
			else:
				combo.steps.append([{}])
				control_pending[action] = binding
				start_control_capture(action, [option, combo.steps.size() - 1, 0])

# Textes des cases de touches de la première option (pour lire le menu, et les tests).
func control_slot_texts(action: String) -> Array:
	return control_slot_buttons.get(action, []).filter(func(entry): return entry[0][0] == 0).map(func(entry): return entry[1].text)

func toggle_control_options(action: String) -> void:
	control_expanded[action] = not control_expanded.get(action, true)
	_build_control_action(action)

func remove_control_part(action: String, slot: Array) -> void:
	var binding := _control_binding(action).duplicate(true)
	var chord: Array = binding.options[slot[0]].steps[slot[1]]
	chord.remove_at(slot[2])
	set_control(action, _tidy_binding(binding))

func remove_control_option(action: String, option: int) -> void:
	var binding := _control_binding(action).duplicate(true)
	binding.options.remove_at(option)
	set_control(action, _tidy_binding(binding))

# Sans touches vides, étapes vides ni options vides (après Échap ou ✕).
func _tidy_binding(binding: Dictionary) -> Dictionary:
	var all := []
	for combo in binding.options:
		var steps := []
		for chord in combo.steps:
			var kept: Array = chord.filter(func(part): return not part.is_empty())
			if not kept.is_empty():
				steps.append(kept)
		if not steps.is_empty():
			all.append({"steps": steps})
	return {"options": all}

# --- Recherche et conflits (0.0.4.20) ---

# Trois barres fines, qui se combinent : la partie (et Conflits à droite), le nom, puis la touche.

func _build_controls_search(box: Node) -> void:
	var bars := VBoxContainer.new()
	controls_bars = bars
	_sep(bars, 3)
	box.add_child(bars)
	var top_bar := HBoxContainer.new()
	_sep(top_bar, 6)
	bars.add_child(top_bar)
	controls_search_group = LineEdit.new()
	controls_search_group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls_search_group.clear_button_enabled = true
	controls_search_group.placeholder_text = "Partie : Mouvements, Blocs, Vitesses…"
	controls_search_group.text_changed.connect(func(_text): _filter_controls())
	_min_size(controls_search_group, Vector2(0, 30))
	top_bar.add_child(controls_search_group)
	controls_conflicts_button = _button("Conflits", top_bar, func(): _filter_controls())
	controls_conflicts_button.toggle_mode = true
	controls_conflicts_button.theme_type_variation = "OrbFold"
	_min_size(controls_conflicts_button, Vector2(0, 30))
	controls_conflicts_button.tooltip_text = "Montrer seulement les touches en conflit"
	controls_search = _search_bar(bars, "Nom : Avancer, Voler… (ou premières lettres : tpv, mar pl)")
	controls_search_keys = _search_bar(bars, "Touche : Espace ; « Z, X » = Z puis X ; « ↑ A » = en même temps")
	controls_conflicts_text = _text_label()
	controls_conflicts_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls_conflicts_text.theme_type_variation = "OrbNote"
	controls_conflicts_text.visible = false
	box.add_child(controls_conflicts_text)

func _search_bar(box: Node, hint: String) -> LineEdit:
	var field := LineEdit.new()
	field.clear_button_enabled = true
	field.placeholder_text = hint
	field.text_changed.connect(func(_text): _filter_controls())
	_min_size(field, Vector2(0, 30))
	box.add_child(field)
	return field

# Montre seulement les actions qui correspondent à la recherche (et aux conflits si demandé).
func _filter_controls() -> void:
	if controls_search == null or control_action_boxes.size() < Controls.ACTIONS.size() or not control_group_bodies.has("Menus"):
		return
	# La recherche et les conflits ne servent que dans « Toutes les touches ».
	var whole := control_groups_shown.is_empty()
	var text := controls_search.text.strip_edges() if whole else ""
	var group_text := controls_search_group.text.strip_edges() if whole else ""
	var key_text := controls_search_keys.text.strip_edges() if whole else ""
	var only_conflicts := whole and controls_conflicts_button.button_pressed
	var conflict_actions := {}
	var conflicts: Array = Controls.conflicts(settings.controls) if only_conflicts else []
	for conflict in conflicts:
		for action in conflict.actions:
			conflict_actions[action] = true
	# Conflits : seulement les lignes en conflit ; s'il n'y en a aucun, rien que ce texte.
	controls_conflicts_text.visible = only_conflicts and conflicts.is_empty()
	controls_conflicts_text.text = "Aucun conflit."
	var query := Controls.parse_key_query(key_text)
	for group in Controls.GROUPS:
		var shown := 0
		var group_ok: bool = (whole or group in control_groups_shown) and Controls.text_matches(group, group_text)
		for action in Controls.GROUPS[group]:
			var match_text := group_ok and Controls.text_matches(Controls.ACTIONS[action].label, text)
			if match_text and not query.is_empty():
				match_text = Controls.options(settings.controls[action]).any(func(combo): return Controls.combo_matches_keys(combo, query))
			var visible := match_text and (not only_conflicts or conflict_actions.has(action))
			control_action_boxes[action].visible = visible
			var line_index: int = control_action_boxes[action].get_index() - 1
			var parent: Node = control_action_boxes[action].get_parent()
			if line_index >= 0 and parent.get_child(line_index) is HSeparator:
				parent.get_child(line_index).visible = visible
			if visible:
				shown += 1
		control_group_labels[group].visible = shown > 0
		# Sa ligne aussi : sinon le ↻ de la partie restait seul.
		control_group_labels[group].get_parent().visible = shown > 0
		control_group_bodies[group].visible = shown > 0
	var searching := not text.is_empty() or not group_text.is_empty() or not key_text.is_empty() or only_conflicts
	var menus_shown := not searching if whole else "Menus" in control_groups_shown
	control_group_labels.Menus.visible = menus_shown
	control_group_bodies.Menus.visible = menus_shown
	_fit_control_list()

# Choix des Contrôles : le sous-menu Modes.
func _build_control_options(box: Node) -> void:
	# Catégories « Se baisser » (0.0.3.18) et « Courir » (0.0.3.25) : mode de la touche.
	for option in Controls.OPTIONS:
		var spec: Dictionary = Controls.OPTIONS[option]
		if box.get_child_count() > 0:
			var gap := Control.new()
			_min_size(gap, Vector2(0, CATEGORY_GAP))
			box.add_child(gap)
		var options_inset := PanelContainer.new()
		options_inset.theme_type_variation = "OrbInsetDeep"
		box.add_child(options_inset)
		var options := VBoxContainer.new()
		_sep(options, 10)
		options_inset.add_child(options)
		_explanation(options, spec.category)
		options.get_child(-1).theme_type_variation = "OrbSection"
		var option_body := _fold_body(options)
		_explanation(option_body, spec.help)
		var row := HBoxContainer.new()
		_sep(row, 10)
		option_body.add_child(row)
		var label := _text_label()
		label.text = spec.label
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var group := ButtonGroup.new()
		control_option_buttons[option] = {}
		for choice in spec.options:
			var button := _button(spec.options[choice], row, func(): set_control_option(option, choice))
			button.theme_type_variation = "OrbTab"
			button.toggle_mode = true
			button.button_group = group
			_min_size(button, Vector2(52, 0))
			control_option_buttons[option][choice] = button
		var reset := _button("↻", row, func(): set_control_option(option, spec.default))
		_min_size(reset, Vector2(42, 0))
		reset.tooltip_text = "Rétablir le défaut : " + spec.options[spec.default]
		control_resets[option] = reset
	# Les lignes viennent d'être faites (_add_control_row) : pas de _refresh_controls(), qui les referait toutes.
	_refresh_control_options()
	_filter_controls()
	_refresh_adapt()

func set_control_option(option: String, choice: String) -> void:
	if not settings.set_control_option(option, choice):
		settings_message.text = settings.last_error
		return
	settings_message.text = "%s : %s." % [Controls.OPTIONS[option].label, Controls.OPTIONS[option].options[choice]]
	# 0.0.4.22 : seulement les boutons de choix (les touches ne changent pas).
	_refresh_control_options()
	_apply_to_game()

func _refresh_controls() -> void:
	_rebuild_control_actions(control_action_boxes.keys())
	_refresh_control_options()

func _refresh_control_options() -> void:
	for option in control_option_buttons:
		for choice in control_option_buttons[option]:
			control_option_buttons[option][choice].set_pressed_no_signal(settings.control_options[option] == choice)

# Choisir la touche d'une case [option, étape, touche] (par défaut : la première de la première option).
func start_control_capture(action: String, slot: Array = [0, 0, 0]) -> void:
	var previous := capturing_action
	if not previous.is_empty() and previous != action:
		control_pending.erase(previous)
		_build_control_action(previous)
	capturing_action = action
	capturing_slot = slot
	_build_control_action(action)
	settings_message.text = "%s : appuyez sur une touche, ou cliquez sur la case avec le bouton de souris voulu. Échap : annuler." % Controls.ACTIONS[action].label

func _capture_control(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed)
	if not pressed:
		return
	# 0.0.6 : un clic ailleurs que sur la case « Appuyez… » annule (il n'est plus pris comme touche, ni retiré
	# d'une autre action sans le vouloir) ; il agit ensuite normalement (autre case, onglet…).
	if event is InputEventMouseButton and not _waiting_slot_rect().has_point(event.position):
		_cancel_control_capture("Annulé : pour un bouton de souris, cliquez avec lui sur la case « Appuyez… ».")
		return
	get_viewport().set_input_as_handled()
	# 0.0.6 : Échap annule, la touche reste (avant : plus aucune touche, sans le vouloir). Retirer : ✕.
	if event is InputEventKey and event.keycode == KEY_ESCAPE:
		_cancel_control_capture("Annulé : touche inchangée.")
		return
	var part := Controls.from_event(event)
	if part.is_empty():
		settings_message.text = "Touche réservée (Échap) : choisissez-en une autre."
		return
	# 0.0.4.20 : la touche va dans la case choisie. Les autres touches restent.
	var binding := _control_binding(capturing_action).duplicate(true)
	if binding.options.is_empty():
		binding.options.append({"steps": [[{}]]})
	binding.options[capturing_slot[0]].steps[capturing_slot[1]][capturing_slot[2]] = part
	_ask_then_set(capturing_action, _tidy_binding(binding))

# 0.0.9.6.2 (demande de l'utilisateur : des actions « perdaient » leur touche sans qu'on le voie) : une touche déjà prise
# par une autre action : on demande d'abord (Retirer / Annuler) ; Courir et Ramasser peuvent la partager (SHARED_KEYS).
var control_steal_dialog: ConfirmationDialog
var _control_steal := []

func control_losers(action: String, binding: Dictionary) -> Array:
	var losers := []
	for other in Controls.ACTIONS:
		if other == action or Controls.SHARED_KEYS.has([action, other]) or Controls.SHARED_KEYS.has([other, action]):
			continue
		for combo in Controls.options(settings.controls.get(other, {"options": []})):
			if binding.options.any(func(mine): return Controls.same_combo(mine, combo)):
				losers.append([other, combo])
	return losers

func _ask_then_set(action: String, binding: Dictionary) -> void:
	var losers := control_losers(action, binding)
	if losers.is_empty():
		set_control(action, binding)
		return
	capturing_action = ""
	capturing_slot = []
	_control_steal = [action, binding]
	if control_steal_dialog == null:
		control_steal_dialog = ConfirmationDialog.new()
		control_steal_dialog.title = "Touche déjà utilisée"
		control_steal_dialog.ok_button_text = "Retirer"
		control_steal_dialog.cancel_button_text = "Annuler"
		control_steal_dialog.confirmed.connect(confirm_control_steal)
		control_steal_dialog.canceled.connect(cancel_control_steal)
		add_child(control_steal_dialog)
	var lines := []
	for loser: Array in losers:
		lines.append("« %s » sert déjà à %s." % [Controls.combo_label(loser[1]), Controls.ACTIONS[loser[0]].label])
	control_steal_dialog.dialog_text = "%s\nLa retirer pour la donner à %s ?" % ["\n".join(lines), Controls.ACTIONS[action].label]
	settings_message.text = "\n".join(lines)
	control_steal_dialog.popup_centered()

func confirm_control_steal() -> void:
	if control_steal_dialog != null:
		control_steal_dialog.hide()
	if _control_steal.is_empty():
		return
	var chosen: Array = _control_steal
	_control_steal = []
	set_control(chosen[0], chosen[1])

func cancel_control_steal() -> void:
	if control_steal_dialog != null:
		control_steal_dialog.hide()
	if _control_steal.is_empty():
		return
	var action: String = _control_steal[0]
	_control_steal = []
	control_pending.erase(action)
	_build_control_action(action)
	settings_message.text = "Annulé : touches inchangées."

func _waiting_slot_rect() -> Rect2:
	for entry in control_slot_buttons.get(capturing_action, []):
		if entry[0] == capturing_slot and is_instance_valid(entry[1]):
			return entry[1].get_global_rect()
	return Rect2()

func _cancel_control_capture(message: String) -> void:
	var action := capturing_action
	capturing_action = ""
	capturing_slot = []
	control_pending.erase(action)
	_build_control_action(action)
	settings_message.text = message

func set_control(action: String, binding: Dictionary, by_player := true) -> void:
	capturing_action = ""
	capturing_slot = []
	control_pending.erase(action)
	var before: Dictionary = settings.controls.duplicate(true)
	var freed: String = settings.set_control(action, binding, by_player)
	if not settings.last_error.is_empty():
		settings_message.text = settings.last_error
	elif not freed.is_empty():
		settings_message.text = "%s : %s (retirée de %s)." % [Controls.ACTIONS[action].label, Controls.label(binding), freed]
	else:
		settings_message.text = "%s : %s." % [Controls.ACTIONS[action].label, Controls.label(binding)]
	# Une touche seule qui fait partie d'une combinaison déclenche les deux actions : avertir.
	var overlaps: Array = Controls.overlaps(settings.controls, action)
	if settings.last_error.is_empty() and not overlaps.is_empty():
		settings_message.text += " Attention : déclenche aussi %s." % ", ".join(overlaps)
	_apply_controls()
	# 0.0.4.22 : seulement les actions changées (celle-ci, et celle qui a perdu la combinaison).
	_rebuild_control_actions(control_action_boxes.keys().filter(func(other): return other == action or before.get(other) != settings.controls.get(other)))

func _rebuild_control_actions(actions: Array) -> void:
	for action in actions:
		_build_control_action(action, false)
	_filter_controls()
	_refresh_adapt()

# 0.1.1.3 (#139) : le clavier a changé, mais des touches « par lettre » que le joueur n'a jamais choisies sont restées à
# leur ancienne place : ce bouton les remet, sans toucher à celles qu'il a choisies.
func _add_adapt_button(parent: Node) -> void:
	var button := _button("Adapter mes touches", parent, adapt_controls)
	button.visible = false
	adapt_buttons.append(button)

func _refresh_adapt() -> void:
	var misplaced: Dictionary = settings.misplaced_controls()
	for button in adapt_buttons:
		button.visible = not misplaced.is_empty()
		button.tooltip_text = "\n".join(misplaced.keys().map(func(action: String) -> String: return "%s : %s" % [Controls.ACTIONS[action].label, Controls.label(misplaced[action])]))

func adapt_controls() -> void:
	var misplaced: Dictionary = settings.misplaced_controls()
	settings.set_controls(misplaced, {}, false)
	if not settings.last_error.is_empty():
		settings_message.text = settings.last_error
		return
	_apply_controls()
	_rebuild_control_actions(misplaced.keys())
	settings_message.text = "Touches adaptées à votre clavier : %s." % ", ".join(misplaced.keys().map(func(action: String) -> String: return "%s (%s)" % [Controls.ACTIONS[action].label, Controls.label(misplaced[action])]))

# Touches dans le jeu (InputMap) et suivi des actions à deux touches.
func _apply_controls() -> void:
	Controls.apply(settings.controls)
	_send_combos(key_combos.set_bindings(settings.controls))
	if is_instance_valid(active_world):
		active_world.player.click_modifiers = Controls.click_modifiers(settings.controls)
		active_world.player.move_blocks = Controls.blocked_moves(settings.controls)
		active_world.player.wheel_modifiers = Controls.wheel_modifiers(settings.controls)

# Changements des actions à deux touches, lus par le jeu comme les autres touches.
func _send_combos(changes: Array) -> void:
	for change in changes:
		var event := InputEventAction.new()
		event.action = change[0]
		event.pressed = change[1]
		event.strength = 1.0 if change[1] else 0.0
		Input.parse_input_event(event)

func reset_control(action: String) -> void:
	set_control(action, Controls.default_for(action), false)

# 0.0.4.22 : tout d'un coup (un fichier écrit, une page refaite), avant c'était action par action (lent).
func reset_all_controls() -> void:
	var options := {}
	for option in Controls.OPTIONS:
		options[option] = Controls.OPTIONS[option].default
	if _reset_controls(Controls.ACTIONS.keys(), options):
		settings_message.text = "Toutes les touches par défaut."

# ↻ à côté du titre d'une partie (Mouvements, Blocs…) : ses actions par défaut.
func reset_control_group(group: String) -> void:
	if _reset_controls(Controls.GROUPS[group], {}):
		settings_message.text = "%s : touches par défaut." % group

func _reset_controls(actions: Array, options: Dictionary) -> bool:
	capturing_action = ""
	capturing_slot = []
	var changes := {}
	for action in actions:
		control_pending.erase(action)
		changes[action] = Controls.default_for(action)
	settings.set_controls(changes, options, false)
	if not settings.last_error.is_empty():
		settings_message.text = settings.last_error
		return false
	_apply_controls()
	_refresh_controls()
	_apply_to_game()
	return true
