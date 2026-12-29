extends SceneTree
const Essais = preload("res://tools/essais.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Terrain = preload("res://scripts/terrain/terrain_generator.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	Essais.du_test("world_options")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _run() -> void:
	root.size = Vector2i(1280,720)
	var path := "res://.godot/essais/tests/world_options/options-test.json"
	var catalog := Catalog.new(path)
	var zero: Dictionary = catalog.create_world("Zéro", "0")
	var maximum: Dictionary = catalog.create_world("Maximum", "4294967295")
	check(zero.seed == 0 and maximum.seed == 4294967295, "seed endpoints are accepted exactly")
	var random_world: Dictionary = catalog.create_world("Aléatoire")
	check(not random_world.is_empty() and random_world.seed >= 0 and random_world.seed <= Catalog.MAX_SEED, "blank seed retains automatic generation")
	var count: int = catalog.worlds.size()
	for invalid in ["-1", "4294967296", "1.2", "abc", "99999999999999999999"]:
		check(catalog.create_world("Invalide", invalid).is_empty(), "invalid seed rejected: " + invalid)
	check(catalog.worlds.size() == count, "invalid seeds leave catalog unchanged")
	var app: Control = load("res://scenes/main.tscn").instantiate()
	# Réglages par défaut isolés : jamais ceux du joueur (user://settings.json).
	app.settings = load("res://scripts/menus/user_settings.gd").new("res://.godot/essais/tests/world_options/test-default-settings.json")
	app.catalog = catalog
	root.add_child(app)
	current_scene = app
	app.show_page("create")
	check(app.world_options_title.text == "Options du monde", "creation shows empty world-options heading")
	check(app.pages.create.find_children("*", "LineEdit", true, false).size() == 2, "creation contains name and optional seed")
	await process_frame
	await process_frame
	var panel: Control = app.menu_panel
	print("FORM_BOUNDS: ", panel.get_global_rect())
	check(panel.get_global_rect().position.y >= 0 and panel.get_global_rect().end.y <= 720, "creation form fits 1280 by 720")
	# 0.1.3.4 : créer sans descendre ; le mode juste au-dessus, les attributs et le monde personnalisé dessous, repliés ; la flèche en haut à gauche.
	var shown: Rect2 = app.menu_scroll.get_global_rect()
	check(app.menu_scroll.scroll_vertical == 0 and shown.encloses(app.create_button.get_global_rect()) and shown.encloses(app.create_more_button.get_global_rect()), "Créer is on screen without scrolling (%s in %s)" % [app.create_more_button.get_global_rect(), shown])
	check(app.create_developer_button.is_visible_in_tree() and not app.create_more.visible and not app.custom_world_button.is_visible_in_tree() and not app.form_error.visible, "attributes and the custom world are folded, not the mode")
	app.create_more_button.pressed.emit()
	for wait in 4:
		await process_frame
	shown = app.menu_scroll.get_global_rect()
	check(app.create_more.visible and shown.encloses(app.create_button.get_global_rect()) and shown.encloses(app.create_attribute_bars.walk_forward.get_global_rect()), "unfolded: Créer and the attributes on screen (%s in %s)" % [app.create_button.get_global_rect(), shown])
	var arrow: Rect2 = app.menu_back.get_global_rect()
	check(app.menu_back.is_visible_in_tree() and arrow.end.y <= shown.position.y and arrow.position.x < shown.position.x + 60.0 and panel.get_global_rect().encloses(arrow), "the arrow stays at the top left, above what scrolls (%s)" % arrow)
	app.create_more_button.pressed.emit()
	check(not app.create_more.visible and app.create_more_button.text == "▸ Plus de paramètres", "and folded again")
	app.menu_back.pressed.emit()
	check(app.page == "worlds" and not app.menu_back.is_visible_in_tree(), "the arrow goes back to the worlds; other pages keep their own way back")
	app.show_page("create")
	app.name_field.text = "Mon monde"
	app.seed_field.text = " 12345 "
	app.create_button.pressed.emit()
	app.finish_loading()
	check(app.page == "playing" and app.active_world.terrain_seed == 12345, "form creates gameplay with exact chosen seed")
	var original_id: String = app.current_world_id
	app.return_to_worlds()
	app.refresh_world_list(original_id)
	app.duplicate_button.pressed.emit()
	var selection: PackedInt32Array = app.world_list.get_selected_items()
	var copy_id: String = str(app.world_list.get_item_metadata(selection[0]))
	var copy: Dictionary = catalog.find_world(copy_id)
	check(app.page == "worlds" and copy_id != original_id and copy.seed == 12345, "duplicate has new identity, same seed and stays in list")
	check(copy.name == "Mon monde (copie)", "duplicate receives readable unique name")
	check(Terrain.generate_cells(copy.seed) == Terrain.generate_cells(catalog.find_world(original_id).seed), "copy regenerates same original terrain")
	app.refresh_world_list(original_id)
	app.duplicate_button.pressed.emit()
	var copy2: Dictionary = catalog.find_world(str(app.world_list.get_item_metadata(app.world_list.get_selected_items()[0])))
	check(copy2.name == "Mon monde (copie 2)" and copy2.id != copy_id, "repeated duplication uses another unique name and identity")
	app.refresh_world_list(copy_id)
	await process_frame
	await process_frame
	check(panel.get_global_rect().position.y >= 0 and panel.get_global_rect().end.y <= 720, "world list with additional actions fits 1280 by 720")
	app.world_settings_button.pressed.emit()
	check(app.page == "world_settings" and app.world_settings_text.text.contains(copy.name), "world settings refers to selected world")
	check(app.world_settings_text.text.contains("Mode : Par défaut") and app.pages.world_settings.find_children("*", "LineEdit", true, false).is_empty(), "world settings shows the world mode without text fields")
	app.world_settings_back_button.pressed.emit()
	check(app.page == "worlds" and str(app.world_list.get_item_metadata(app.world_list.get_selected_items()[0])) == copy_id, "settings Return preserves world selection")
	app.open_world_settings()
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	check(app.page == "worlds", "Escape exits world settings to list")
	var restored := Catalog.new(path)
	check(restored.find_world(original_id).seed == 12345 and restored.find_world(copy_id).seed == 12345 and restored.find_world(copy_id).name == copy.name, "chosen seed and duplicate persist through reload")
	check(restored.rename_world(copy_id, "Copie renommée") and restored.find_world(original_id).name == "Mon monde", "renaming copy leaves original intact")
	check(restored.delete_world(copy_id) and not restored.find_world(original_id).is_empty(), "deleting copy leaves original intact")
	var long_world: Dictionary = restored.create_world("x".repeat(48), "12345")
	var long_copy: Dictionary = restored.duplicate_world(long_world.id)
	check(not long_copy.is_empty() and long_copy.name.length() <= 48, "long names can be duplicated within length limit")
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "verification never captures pointer")
	root.remove_child(app)
	app.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("RESULT: %d seed/duplication/options checks, %d failures" % [checks,failures])
	quit(0 if failures == 0 else 1)
