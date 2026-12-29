extends SceneTree
# 0.1.2.3 (#428) : Aide et info : « Organisation des versions » (texte du dépôt, lu sans Internet) et « Versions et projet »
# (un bouton par page Internet). Aucune page ne s'ouvre ici : open_address est remplacée.
const Essais = preload("res://tools/essais.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const HelpPages = preload("res://scripts/menus/settings/settings_help.gd")
const ADDRESSES := ["https://github.com/Oshidori99/OrbMeka", "https://oshidori.itch.io/orbmeka", "https://github.com/users/Oshidori99/projects/10"]
var checks := 0
var failures := 0
var opened := []
var answer := OK

func _initialize() -> void:
	Essais.du_test("aide_liens")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func press(keycode: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = down
		root.push_input(event)
	await settle()

func settle() -> void:
	for index in range(6):
		await process_frame

func shown_text(box: Node) -> String:
	return "\n".join(box.find_children("*", "RichTextLabel", true, false).map(func(label: RichTextLabel) -> String: return label.get_parsed_text()))

func _run() -> void:
	# Le Markdown, seul.
	check(HelpPages.markdown_blocks("# Titre\n\nUn texte\ncoupé.\n\n## Partie\n- **Mot** : un\n  deux\n- [lien](https://a.b) et `code`\n") == [["title", "Titre"], ["text", "Un texte coupé."], ["section", "Partie"], ["point", "**Mot** : un deux"], ["point", "lien et code"]], "Markdown read: titles, texts, lists, links")
	root.size = Vector2i(1280, 720)
	var fixture := "res://.godot/essais/tests/aide_liens/aide-liens.json"
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = Settings.new(fixture)
	app.catalog = load("res://scripts/world/world_catalog.gd").new(fixture + ".worlds")
	app.catalog.worlds.append({"id": "essai", "name": "Essai", "seed": 123, "generation": load("res://scripts/terrain/world_generation.gd").defaults()})
	app._world_asked = true
	app.open_address = func(address: String) -> Error:
		opened.append(address)
		return answer
	root.add_child(app)
	current_scene = app
	await settle()
	check(app.help_pages.versions.get_child_count() == 0 and app.help_pages.links.get_child_count() == 0, "nothing built before the cases are opened")
	# Depuis l'accueil.
	app.information_button.pressed.emit()
	await _versions(app, "home")
	await _links(app, "home")
	await press(KEY_ESCAPE)
	check(app.page == "home", "home: Escape from the cases goes home")
	# Depuis Paramètres, en partie.
	app.open_world("essai")
	app.finish_loading()
	app.pause_game()
	app.pause_settings_button.pressed.emit()
	app.settings_tabs.help.pressed.emit()
	await _versions(app, "in game")
	await _links(app, "in game")
	check(is_instance_valid(app.active_world) and paused, "in game: the world is still there, paused")
	app.return_to_worlds()
	# Les adresses ne sont écrites que dans app_base.gd.
	var twice := []
	for path in ["res://scripts/menus/app.gd", "res://scripts/menus/settings/settings_help.gd", "res://scripts/menus/app_keyboard.gd"]:
		for address: String in ADDRESSES:
			if FileAccess.get_file_as_string(path).contains(address):
				twice.append(path)
	var base := FileAccess.get_file_as_string("res://scripts/menus/app_base.gd")
	check(twice.is_empty() and ADDRESSES.all(func(address: String) -> bool: return base.count("\"%s\"" % address) == 1), "each address written once")
	root.remove_child(app)
	app.queue_free()
	await process_frame
	for path in [fixture, fixture + ".worlds"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("RESULT: %d help link checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _versions(app: Control, from: String) -> void:
	await settle()
	app.help_buttons.versions.grab_focus()
	await press(KEY_ENTER)
	var page: Control = app.help_pages.versions
	var text := shown_text(page)
	check(page.is_visible_in_tree() and not app.help_cards.visible and text.contains("Organisation des versions") and text.contains("À partir de la 0.0.8.23") and text.contains("bug grave"), from + ": the whole text is shown")
	check(not text.contains("#") and not text.contains("**") and not text.contains("\n- "), from + ": no raw Markdown sign")
	check(app.settings_scroll.has_focus() and app.settings_scroll.get_v_scroll_bar().max_value > app.settings_scroll.size.y and app.get_viewport_rect().encloses(app.settings_back_button.get_global_rect()), from + ": the text scrolls, Retour stays visible")
	await press(KEY_DOWN)
	check(app.settings_scroll.scroll_vertical > 0 and app.settings_scroll.has_focus(), from + ": arrow down scrolls the text")
	await press(KEY_END)
	var bottom: int = app.settings_scroll.scroll_vertical
	await press(KEY_DOWN)
	check(bottom >= int(app.settings_scroll.get_v_scroll_bar().max_value - app.settings_scroll.size.y) - 1 and app.settings_back_button.has_focus(), from + ": at the very end, arrow down goes to Retour")
	var count := page.get_child_count()
	await press(KEY_ESCAPE)
	check(app.page == "settings" and app.help_cards.is_visible_in_tree() and app.help_buttons.versions.has_focus(), from + ": Escape, back to the cases")
	app.help_buttons.versions.pressed.emit()
	check(page.get_child_count() == count, from + ": opened again, the text is not doubled")
	app.settings_back_button.pressed.emit()
	check(app.help_cards.is_visible_in_tree() and app.help_buttons.versions.has_focus(), from + ": Retour too")

func _links(app: Control, from: String) -> void:
	opened.clear()
	answer = OK
	await settle()
	await press(KEY_RIGHT)
	check(app.help_buttons.links.has_focus(), from + ": arrow right goes to « Versions et projet »")
	await press(KEY_ENTER)
	var page: Control = app.help_pages.links
	var text := shown_text(page)
	check(page.is_visible_in_tree() and app.link_buttons.values().map(func(button: Button) -> String: return button.text) == ["GitHub", "Jouer", "Projet"] and app.link_buttons.values().all(func(button: Button) -> bool: return button.icon != null), from + ": three buttons with their image")
	check(text.contains("quittent le jeu pour une page Internet") and text.contains("versions à télécharger") and text.contains("itch.io") and text.contains("Les idées peuvent changer."), from + ": a sentence for each, and leaving the game is said")
	check(opened.is_empty() and app.link_buttons.github.has_focus(), from + ": nothing opened by itself, first button ready")
	for index in range(3):
		if index > 0:
			await press(KEY_DOWN)
		await press(KEY_ENTER)
	check(opened == ADDRESSES, from + ": keyboard, each button opens its page (%s)" % str(opened))
	check(app.settings_message.text.contains(ADDRESSES[2]), from + ": the address can be copied")
	answer = ERR_CANT_OPEN
	app.link_buttons.play.pressed.emit()
	check(app.settings_message.text.contains("ne s'ouvre pas") and app.settings_message.text.contains(ADDRESSES[1]), from + ": a refused page is said, with its address")
	await press(KEY_ESCAPE)
	check(app.help_cards.is_visible_in_tree() and app.help_buttons.links.has_focus() and app.settings_message.text.is_empty(), from + ": Escape, back to the cases")
	app.help_buttons.links.pressed.emit()
	check(page.find_children("*", "Button", true, false).size() == 3, from + ": opened again, three buttons")
	app.settings_back_button.pressed.emit()
	check(app.help_cards.is_visible_in_tree(), from + ": Retour too")
