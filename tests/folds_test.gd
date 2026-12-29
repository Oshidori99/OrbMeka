extends SceneTree
# Titres repliables (0.0.4.14) ; depuis 0.1.2.1 (#424), seulement les longs textes (Informations du jeu, Informations du monde).
const Essais = preload("res://tools/essais.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	Essais.du_test("folds")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func click(label: Control) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	label.gui_input.emit(event)

func open_app(fixture: String) -> Control:
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = Settings.new(fixture)
	app.catalog = load("res://scripts/world/world_catalog.gd").new(fixture + ".worlds")
	root.add_child(app)
	current_scene = app
	return app

func close_app(app: Control) -> void:
	root.remove_child(app)
	app.queue_free()

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var fixture := "res://.godot/essais/tests/folds/folds.json"
	var app := open_app(fixture)
	await process_frame
	app.show_page("settings")
	# 0.1.2.1 (#424) : chaque catégorie a son sous-menu : plus de titre à réduire dans les réglages, ni « Tout réduire ».
	check(app.fold_entries.keys().all(func(key): return key.begins_with("information:") or key.begins_with("world_info:")) and app.fold_entries.size() == 3, "only the long texts fold (%d titles)" % app.fold_entries.size())
	check(not app.pages.settings.find_children("*", "Button", true, false).any(func(button): return button.text.begins_with("Tout ")), "no Tout réduire nor Tout développer")
	check(app.fold_entries.keys().all(func(key): return not app.is_folded(key) and app.fold_entries[key].title.text.begins_with("▾ ")), "all developed at first, ▾")
	var news: Dictionary = app.fold_entries["information:news"]
	click(news.title)
	check(app.is_folded("information:news") and not news.body.visible and news.title.text == "▸ Mises à jour" and not app.is_folded("information:generation"), "click: only this title folds")
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(app.settings.menus_path()))
	check(saved.folded == ["information:news"], "folds saved in menus.json")
	close_app(app)
	await process_frame
	# Anciens réglages (avant 0.1.2.1) : des catégories réduites, et « tout réduit » à l'ouverture : plus aucun effet.
	var old := FileAccess.open(Settings.new(fixture).menus_path(), FileAccess.WRITE)
	old.store_string('{"open_mode": "collapsed", "folded": ["cat:Son", "controls:Blocs", "information:news"]}')
	old.close()
	app = open_app(fixture)
	await process_frame
	app.show_page("settings")
	check(app.is_folded("information:news") and not app.is_folded("information:generation"), "kept after restarting the game")
	app.show_settings_section("sound")
	check(app.setting_fields.music_volume.is_visible_in_tree(), "a category folded before 0.1.2.1 is shown")
	app.show_settings_section("controls")
	app.show_settings_page("Blocs")
	check(app.control_buttons.break_block.is_visible_in_tree(), "keys folded before 0.1.2.1 are shown")
	close_app(app)
	await process_frame
	# Fichier abîmé : valeurs par défaut.
	var file := FileAccess.open(Settings.new(fixture).menus_path(), FileAccess.WRITE)
	file.store_string("{abîmé")
	file.close()
	var broken := Settings.new(fixture)
	check(broken.menu_folded.is_empty(), "unreadable menus.json: defaults")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture + ".worlds"))
	print("RESULT: %d fold checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
