extends SceneTree
# 0.1.2.6 (#275) : Paramètres → Contrôles : la même liste qu'avant, avec une petite image à gauche de chaque action ; au clavier,
# changer une touche ne fait plus perdre sa place.
const Settings = preload("res://scripts/menus/user_settings.gd")
const Controls = preload("res://scripts/menus/controls.gd")
const ControlImage = preload("res://scripts/menus/settings/control_images.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const Essais = preload("res://tools/essais.gd")
# Actions du pinceau (#370) : leurs images sont prêtes, qu'elles soient déjà dans Controls.ACTIONS ou non.
const EXPECTED := ["brush_favorite_next", "brush_favorite_previous"]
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

func lines(action: String) -> Array:
	return app.control_action_boxes[action].get_children()

func shown() -> Array:
	return Controls.ACTIONS.keys().filter(func(action: String) -> bool: return app.control_buttons[action].is_visible_in_tree())

func _run() -> void:
	root.size = Vector2i(1280, 720)
	# Chaque action a son image ; aucune en trop.
	var reserved: Array = Controls.MENU_KEYS.map(func(entry: Array) -> String: return entry[0])
	var missing: Array = (Controls.ACTIONS.keys() + reserved).filter(func(action: String) -> bool: return not ControlImage.IMAGES.has(action))
	check(missing.is_empty(), "a picture for every action and the reserved key %s" % str(missing))
	var extra: Array = ControlImage.IMAGES.keys().filter(func(action: String) -> bool: return not Controls.ACTIONS.has(action) and not action in reserved + EXPECTED)
	check(extra.is_empty(), "no picture left over %s" % str(extra))
	var wrong := []
	var looks := {}
	for action: String in ControlImage.IMAGES:
		var spec: Array = ControlImage.IMAGES[action]
		if MenuImages.texture(spec[0]) == null or (spec.size() > 1 and not ControlImage.BADGES.has(spec[1])):
			wrong.append(action)
		looks[spec] = true
	check(wrong.is_empty(), "every file and badge exists %s" % str(wrong))
	check(looks.size() == ControlImage.IMAGES.size(), "no two actions with the same picture and badge")
	var trial := Essais.dossier("touches-images")
	var settings := Settings.new(trial.path_join("essai.json"))
	app = load("res://scenes/main.tscn").instantiate()
	app.settings = settings
	app.catalog = load("res://scripts/world/world_catalog.gd").new(trial.path_join("mondes.json"))
	app._world_asked = true
	root.add_child(app)
	current_scene = app
	settings.set_control("move_forward", {"options": [{"steps": [[{"key": KEY_W}]]}, {"steps": [[{"key": KEY_K}]]}]})
	app._refresh_controls()
	app.show_page("settings")
	app.show_settings_section("controls")
	app.show_settings_page("Toutes les touches")
	await settle()
	# Une image par ligne, la première de la ligne ; les options suivantes gardent la place vide.
	var unlike := []
	for action: String in Controls.ACTIONS:
		var first: Control = lines(action)[0].get_child(0)
		if not first is ControlImage or first.image != ControlImage.IMAGES[action][0] or lines(action)[0].get_child(1) != app.control_labels[action]:
			unlike.append(action)
	check(unlike.is_empty(), "each row: its picture, then the name %s" % str(unlike))
	check(lines("move_forward").size() == 2 and lines("move_forward")[1].get_child(0).image.is_empty() and lines("move_forward")[1].get_child(1).text == "Avancer (2)", "« Avancer (2) »: an empty place")
	var pause: Control = app.control_menu_buttons.Pause.get_parent()
	check(pause.get_child(0) is ControlImage and pause.get_child(0).image == "touche_pause" and app.control_menu_buttons.Pause.disabled, "Échap (Pause) has one too")
	# Toutes les tailles : noms alignés, images dans leur ligne, aucun mot coupé, le panneau de la même largeur partout.
	for look: Array in [[13.0, 100.0], [27.0, 100.0], [7.0, 150.0], [27.0, 50.0], [20.0, 150.0]]:
		settings.values.text_px = look[0]
		settings.values.element_scale = look[1]
		app.apply_layout()
		app.show_page("settings")
		app.show_settings_section("controls")
		app.show_settings_page("Toutes les touches")
		await settle()
		var starts := {}
		var outside := []
		var taller := []
		var cut := []
		for action: String in Controls.ACTIONS:
			for line: Control in lines(action):
				var image: ControlImage = line.get_child(0)
				var label: RichTextLabel = line.get_child(1)
				starts[snappedf(label.global_position.x, 0.5)] = true
				if image.size.x > line.size.y + 0.5 or image.global_position.x < app.control_group_labels.Mouvements.global_position.x - 0.5:
					outside.append(action)
				var room := 0.0
				for index in range(2, line.get_child_count()):
					room = maxf(room, line.get_child(index).get_combined_minimum_size().y)
				if line.size.y > room + 0.5:
					taller.append(action)
				var font := label.get_theme_font("normal_font")
				for word in label.text.split(" "):
					if font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("normal_font_size")).x > label.size.x:
						cut.append(word)
				if label.get_line_count() > app.NAME_LINES:
					cut.append(label.text)
		starts[snappedf(pause.get_child(1).global_position.x, 0.5)] = true
		var tag := "text %d, zones %d %%" % look
		check(starts.size() == 1, "%s: names aligned %s" % [tag, starts.keys()])
		check(outside.is_empty(), "%s: pictures no taller than their row %s" % [tag, outside])
		check(cut.is_empty(), "%s: no word cut, %d lines at most %s" % [tag, app.NAME_LINES, cut])
		if look == [13.0, 100.0]:
			check(lines("jump")[0].get_child(0).size.x == 30.0, "normal text: 30 px")
			check(taller.is_empty(), "normal text: rows as high as their buttons, like before %s" % str(taller))
		var widths := {}
		for page_name: String in app.CONTROLS_PAGES:
			app.show_settings_page(page_name)
			await settle()
			widths[snappedf(app.menu_panel.size.x, 0.5)] = true
		check(widths.size() == 1, "%s: the panel keeps its width from one part to another %s" % [tag, widths.keys()])
	settings.values.text_px = 13.0
	settings.values.element_scale = 100.0
	app.apply_layout()
	app.show_page("settings")
	app.show_settings_section("controls")
	app.show_settings_page("Toutes les touches")
	await settle()
	# La recherche et « + », comme avant.
	app.controls_search.text = "avancer"
	app.controls_search.text_changed.emit("avancer")
	check(shown() == ["move_forward"], "search by name")
	app.controls_search.text = ""
	app.controls_search_keys.text = "Espace"
	app.controls_search_keys.text_changed.emit("Espace")
	check(shown() == ["jump", "fly"], "search by key %s" % str(shown()))
	app.controls_search_keys.text = ""
	app.controls_search_keys.text_changed.emit("")
	app.control_more("jump", 0, 0)
	await press(KEY_F9)
	check(settings.controls.jump.options.size() == 2 and lines("jump").size() == 2 and lines("jump")[1].get_child(0).image.is_empty() and lines("jump")[1].get_child(0).size.x == 30.0, "+ → Nouvelle option: a second row, its place empty")
	app.control_more("jump", 0, 1)
	await press(KEY_F10)
	check(settings.controls.jump.options[0].steps == [[{"key": KEY_SPACE}, {"key": KEY_F10}]] and lines("jump")[0].get_child(0).image == "reglage_saut", "+ → Simultanément: the picture stays")
	# Au clavier : la place est gardée après un changement.
	app.control_resets.jump.grab_focus()
	app.control_resets.jump.pressed.emit()
	check(Controls.same(settings.controls.jump, Controls.default_for("jump")) and app.control_resets.jump.has_focus(), "keyboard: stays on ↻")
	app.control_buttons.jump.grab_focus()
	await press(KEY_ENTER)
	check(app.capturing_action == "jump", "Enter waits for the new key")
	await press(KEY_K)
	app.confirm_control_steal()
	check(settings.controls.jump == Controls.normalize({"key": KEY_K}) and app.control_buttons.jump.has_focus(), "new key taken, the keyboard stays on it")
	await press(KEY_ENTER)
	await press(KEY_ESCAPE)
	check(app.capturing_action.is_empty() and app.page == "settings" and app.control_buttons.jump.has_focus(), "Escape cancels the choice, same place")
	root.remove_child(app)
	app.queue_free()
	await process_frame
	Essais.effacer("touches-images")
	print("RESULT: %d control pictures checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
