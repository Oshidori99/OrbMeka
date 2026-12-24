extends SceneTree
# 0.1.2.6 (#275) : Paramètres → Contrôles, bouton Images / Texte : une case par action (image, nom court, touches dessinées) ;
# un clic ouvre la fiche, qui est la ligne de la vue Texte : un seul code pour changer une touche. Le choix de la vue est gardé.
const Settings = preload("res://scripts/menus/user_settings.gd")
const Controls = preload("res://scripts/menus/controls.gd")
const ControlCards = preload("res://scripts/menus/settings/control_cards.gd")
const KeyboardLayout = preload("res://scripts/menus/keyboard_layout.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const Essais = preload("res://tools/essais.gd")
var checks := 0
var failures := 0
var app: Control

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func settle() -> void:
	for index in range(4):
		await process_frame

func press(code: int) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = down
		root.push_input(event)
		await process_frame

func shown_cards() -> Array:
	return app.control_cards.cards.keys().filter(func(action: String) -> bool: return app.control_cards.cards[action].is_visible_in_tree())

# Ce qui est dessiné sur les touches d'une case, dans l'ordre.
func drawn(action: String) -> Array:
	return app.control_cards.cards[action].keys.map(func(entry: Array) -> Variant: return entry[2])

func _run() -> void:
	root.size = Vector2i(1280, 720)
	# Chaque action a sa case et son image, aucune case en trop.
	var missing := Controls.ACTIONS.keys().filter(func(action: String) -> bool: return not ControlCards.CARDS.has(action))
	check(missing.is_empty() and ControlCards.CARDS.size() == Controls.ACTIONS.size(), "a card for every action, none left over (missing: %s)" % str(missing))
	var without := []
	for spec: Array in ControlCards.CARDS.values() + ControlCards.MENU_CARDS.values():
		if MenuImages.texture(spec[0]) == null or (spec.size() > 1 and not spec[1].is_empty() and not ControlCards.Card.BADGES.has(spec[1])):
			without.append(spec[0])
	check(without.is_empty(), "every picture and badge exists %s" % str(without))
	var looks := {}
	for spec: Array in ControlCards.CARDS.values():
		looks[[spec[0], spec[1] if spec.size() > 1 else ""]] = true
	check(looks.size() == ControlCards.CARDS.size(), "no two actions with the same picture and badge")
	check(ControlCards.MENU_CARDS.keys() == Controls.MENU_KEYS.map(func(entry: Array) -> String: return entry[0]), "the reserved key has its card too")
	# Choix de la vue dans menus.json ; un vieux fichier : Texte, le reste gardé.
	var trial := Essais.dossier("touches-images")
	var path := trial.path_join("essai.json")
	var settings := Settings.new(path)
	check(settings.controls_view == "text", "Texte by default")
	var old := FileAccess.open(settings.menus_path(), FileAccess.WRITE)
	old.store_string('{"open_mode": "last", "folded": ["information:news"], "qualite_conseillee": true, "sortie_son": "Casque"}')
	old.close()
	settings = Settings.new(path)
	check(settings.controls_view == "text" and settings.sound_output == "Casque", "old menus.json without the choice: Texte")
	app = load("res://scenes/main.tscn").instantiate()
	app.settings = settings
	app.catalog = load("res://scripts/world/world_catalog.gd").new(trial.path_join("mondes.json"))
	app._world_asked = true
	root.add_child(app)
	current_scene = app
	app.show_page("settings")
	app.show_settings_section("controls")
	await settle()
	check(app.settings_page == "Souris" and not app.control_view_buttons.images.is_visible_in_tree(), "no Images / Texte button in Souris")
	app.show_settings_page("Mouvements")
	await settle()
	check(app.control_view_buttons.text.button_pressed and app.control_buttons.jump.is_visible_in_tree() and app.control_cards.cards.is_empty(), "Texte: the list as before, no card made")
	# Vue Images : seulement la partie ouverte.
	app.control_view_buttons.images.pressed.emit()
	await settle()
	check(app.control_view_buttons.images.button_pressed and not app.control_view_buttons.text.button_pressed and app.control_view_buttons.images.theme_type_variation == "OrbTab", "Images is shown as chosen")
	check(shown_cards() == Controls.GROUPS.Mouvements and app.control_cards.cards.size() == Controls.GROUPS.Mouvements.size() and not app.control_buttons.jump.is_visible_in_tree(), "Mouvements: its cards only, the list hidden, the other parts not made")
	var kept := Settings.new(path)
	check(kept.controls_view == "images" and kept.sound_output == "Casque" and kept.menu_folded == ["information:news"] and kept.quality_hint_done, "the choice is kept in menus.json, with the rest")
	# Une case : touches dessinées.
	check(drawn("jump") == ["Espace"] and drawn("fly") == ["Espace", "→", "Espace"] and drawn("crouch_lower").size() == 5 and drawn("crouch_lower").count("+") == 2, "keys drawn: one, twice, together")
	check(app.control_cards.cards.jump.tooltip_text == "Sauter : Espace" and app.control_cards.cards.jump.accessibility_name == "Sauter : Espace", "full name and key on hover")
	# La fiche : la ligne de la vue Texte, seule.
	app.control_cards.cards.jump.pressed.emit()
	await settle()
	check(app.control_sheet == "jump" and app.control_buttons.jump.is_visible_in_tree() and not app.control_buttons.fly.is_visible_in_tree() and shown_cards().is_empty(), "a click opens the sheet: only this action's row")
	check(app.control_resets.jump.is_visible_in_tree() and app.control_more_buttons.jump.is_visible_in_tree() and app.control_buttons.jump.has_focus(), "sheet: ↻, + and the key, ready for the keyboard")
	# Changer la touche, au clavier.
	await press(KEY_ENTER)
	check(app.capturing_action == "jump", "Enter waits for the new key")
	await press(KEY_K)
	check(settings.controls.jump == Controls.normalize({"key": KEY_K}) and app.control_buttons.jump.has_focus() and app.control_sheet == "jump", "new key taken, the keyboard stays on it")
	check(app.control_buttons.jump.text == "K" and drawn("jump") == ["K"] and app.control_sheet_card.keys[0][2] == "K", "list, card and sheet agree")
	# Conflit : la même question ; ↻ : le même défaut.
	app.start_control_capture("jump")
	await press(KEY_F1)
	check(app.control_steal_dialog != null and app.control_steal_dialog.visible, "a key used elsewhere: the same question")
	app.confirm_control_steal()
	check(settings.controls.jump == Controls.normalize({"key": KEY_F1}) and settings.controls.worlds_menu == Controls.normalize({}), "taken from the other action")
	app.control_resets.jump.grab_focus()
	app.control_resets.jump.pressed.emit()
	check(Controls.same(settings.controls.jump, Controls.default_for("jump")) and app.control_resets.jump.has_focus(), "↻ of the sheet, and the keyboard stays on ↻")
	# Échap : pendant le choix, annule ; puis ferme la fiche ; puis la colonne normale.
	app.start_control_capture("jump")
	await press(KEY_ESCAPE)
	check(app.capturing_action.is_empty() and app.control_sheet == "jump", "Escape cancels the choice first")
	await press(KEY_ESCAPE)
	await settle()
	check(app.control_sheet.is_empty() and app.control_cards.cards.jump.has_focus() and shown_cards() == Controls.GROUPS.Mouvements, "Escape closes the sheet, back on its card")
	await press(KEY_ESCAPE)
	check(app.settings_main.visible and app.page == "settings", "Escape again: like Retour")
	# Au clavier : d'une case à l'autre, Entrée ouvre.
	app.show_settings_section("controls")
	app.show_settings_page("Mouvements")
	await settle()
	app.control_cards.cards.move_forward.grab_focus()
	await press(KEY_RIGHT)
	check(app.control_cards.cards.move_back.has_focus(), "right goes to the next card")
	await press(KEY_ENTER)
	check(app.control_sheet == "move_back", "Enter opens it")
	app.show_settings_page("Souris")
	await press(KEY_ESCAPE)
	check(app.settings_main.visible, "a sheet left open under another sub-menu does not hold Escape")
	app.show_settings_section("controls")
	app.show_settings_page("Raccourcis")
	await settle()
	check(app.control_sheet.is_empty() and shown_cards() == Controls.GROUPS.Raccourcis + ["Pause"] and app.control_cards.cards.Pause.disabled and drawn("Pause") == ["Échap"], "another part: its cards, and Échap, not editable")
	check(drawn("worlds_menu") == ["Aucune"], "no key: Aucune")
	# Recherche et conflits : les mêmes dans les deux vues.
	app.show_settings_page("Toutes les touches")
	await settle()
	check(shown_cards().size() == Controls.ACTIONS.size() + 1, "Toutes les touches: every card")
	for search: Array in [[app.controls_search, "avancer"], [app.controls_search_keys, "Espace"], [app.controls_search_group, "Blocs"]]:
		search[0].text = search[1]
		search[0].text_changed.emit(search[1])
		await settle()
		var found := shown_cards()
		app.set_control_view("text")
		var listed := Controls.ACTIONS.keys().filter(func(action: String) -> bool: return app.control_buttons[action].is_visible_in_tree())
		app.set_control_view("images")
		found.sort()
		listed.sort()
		check(not found.is_empty() and found.size() < 20 and found == listed, "search « %s »: the same actions in both views (%d)" % [search[1], found.size()])
		search[0].text = ""
		search[0].text_changed.emit("")
	settings.set_control("map", {"key": KEY_SPACE})
	settings.controls.jump = Controls.normalize({"key": KEY_SPACE})
	app._refresh_controls()
	app.controls_conflicts_button.button_pressed = true
	app.controls_conflicts_button.pressed.emit()
	check("map" in shown_cards() and "jump" in shown_cards() and not "inventory" in shown_cards(), "Conflits: only the cards in conflict")
	app.controls_conflicts_button.button_pressed = false
	app.reset_all_controls()
	check(drawn("map") == ["O", "+", "M"], "↻ Tout réinitialiser: the cards follow")
	# Souris dessinée, et clavier du joueur.
	var wheel: Array = app.control_cards.cards.size_up.keys
	check(wheel[0][0] == "key" and wheel[2][0] == "mouse" and wheel[2][2] == MOUSE_BUTTON_WHEEL_UP, "B + wheel: a key, then the mouse drawn")
	for layout: Array in [["qwertz", "W", "A"], ["azerty", "Z", "Q"], ["qwerty", "W", "A"]]:
		app.choose_keyboard(layout[0])
		check(drawn("move_forward") == [layout[1]] and drawn("move_left") == [layout[2]] and drawn("crouch") == ["Y"], "%s: the names of its keys" % layout[0])
	app.choose_keyboard(KeyboardLayout.AUTO)
	# Rien ne déborde : texte normal et très grand, combinaison la plus longue.
	settings.set_control("jump", {"options": [{"steps": [[{"key": KEY_CTRL}, {"key": KEY_BACKSPACE}], [{"key": KEY_PAGEDOWN}, {"mouse": MOUSE_BUTTON_XBUTTON2}]]}, {"steps": [[{"key": KEY_F12}]]}]})
	app._refresh_controls()
	for look: Array in [[Vector2i(1280, 720), 13.0, 100.0], [Vector2i(1280, 720), 27.0, 100.0], [Vector2i(800, 450), 27.0, 50.0], [Vector2i(1280, 720), 7.0, 150.0]]:
		root.size = look[0]
		settings.values.text_px = look[1]
		settings.values.element_scale = look[2]
		app.apply_layout()
		app.show_page("settings")
		app.show_settings_section("controls")
		app.show_settings_page("Toutes les touches")
		await settle()
		var outside := []
		for action: String in app.control_cards.cards:
			var card: ControlCards.Card = app.control_cards.cards[action]
			var room := Rect2(Vector2.ZERO, card.custom_minimum_size).grow(0.5)
			var above := card.title.get_size().y + card.picture_side
			if card.keys.any(func(entry: Array) -> bool: return not room.encloses(entry[1]) or entry[1].position.y < above) or card.title.get_size().x > card.title.width + 0.5 or card.size.x < card.custom_minimum_size.x - 0.5:
				outside.append(action)
		check(outside.is_empty(), "%s, text %d, zones %d %%: nothing out of its card %s" % [look[0], look[1], look[2], outside])
		app.open_control_sheet("jump")
		await settle()
		check(app.control_buttons.jump.is_visible_in_tree() and app.control_sheet_back.text == "← Toutes les touches", "the sheet opens there too")
		app.close_control_sheet()
		await settle()
	# Retour où l'on en était.
	app.settings_scroll.scroll_vertical = 300
	app.control_cards.cards.size_up.pressed.emit()
	await settle()
	app.control_sheet_back.pressed.emit()
	await settle()
	check(app.settings_scroll.scroll_vertical == 300, "back to the cards, at the same place (%d)" % app.settings_scroll.scroll_vertical)
	root.remove_child(app)
	app.queue_free()
	await process_frame
	Essais.effacer("touches-images")
	print("RESULT: %d image keys checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
