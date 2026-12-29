extends SceneTree
const Essais = preload("res://tools/essais.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Store = preload("res://scripts/world/world_store.gd")
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)
func _initialize() -> void:
	Essais.du_test("custom_world_menu")
	call_deferred("_run")
func _run() -> void:
	root.size = Vector2i(1280,720)
	var path := "res://.godot/essais/tests/custom_world_menu/custom-menu.json"
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = Settings.new(path.get_basename()+"-settings.json")
	app.settings.values.grass_density = "low"
	app.settings.values.view_distance = 1
	app.catalog = Catalog.new(path)
	root.add_child(app)
	app.show_page("create")
	app.name_field.text = "Personnalisé"
	app.seed_field.text = "123"
	app.custom_world_button.pressed.emit()
	check(app.page == "custom_world" and app.custom_sliders.size() == 25 and app.custom_sliders.has("mountains") and app.custom_sliders.has("steep_mountains"), "custom menu offers the twenty-five settings of version 28, with both kinds of mountains")
	for size in [Vector2i(1280,720),Vector2i(800,600)]:
		root.size = size
		app.fit_menus_to_window()
		await process_frame
		await process_frame
		var bounds: Rect2 = app.menu_panel.get_global_rect()
		var view: Vector2 = root.get_visible_rect().size
		check(bounds.position.x >= 0 and bounds.position.y >= 0 and bounds.end.x <= view.x+1 and bounds.end.y <= view.y+1, "custom menu stays inside window %s : %s" % [str(size),str(bounds)])
	root.size = Vector2i(1280,720)
	var slider: HSlider = app.custom_sliders.large_deserts
	check(slider.get_parent().get_child(1).size.x > 20 and slider.get_parent().get_child(3).size.x > 15, "frequency endpoint labels are visible")
	check(app.custom_draft.large_deserts == 340 and int(slider.value) == 3661, "slider starts at the standard 1/340 chance per zone")
	check(app.custom_labels.large_deserts.text.contains("Valeur par défaut : 1 chance sur 340 par zone") and app.custom_labels.large_deserts.text.contains("% du sol"), "default and estimated share of the ground shown")
	slider.value = 1
	check(app.custom_draft.large_deserts == 4000 and app.custom_labels.large_deserts.text.contains("4000"), "left endpoint is 1/4000")
	slider.value = 4000
	check(app.custom_draft.large_deserts == 1 and app.custom_labels.large_deserts.text.begins_with("Dans chaque zone"), "right endpoint is 1/1")
	app.reset_custom_option("large_deserts")
	check(app.custom_draft.large_deserts == 340 and int(slider.value) == 3661, "per-slider reset restores the standard value")
	check(not app.custom_sliders.deep_holes.editable and app.custom_labels.deep_holes.text.contains("jamais dans le monde standard"), "absent category has no invented active frequency")
	app.custom_enabled.deep_holes.button_pressed = true
	check(app.custom_sliders.deep_holes.editable and app.custom_draft.deep_holes == 4000, "absent category can be enabled at 1/4000")
	app.reset_custom_option("deep_holes")
	check(app.custom_draft.deep_holes == 0 and not app.custom_sliders.deep_holes.editable, "reset disables a category absent from the standard world")
	slider.value = 3970
	check(app.custom_draft.large_deserts == 31, "slider supports every intermediate integer")
	app.custom_apply_button.pressed.emit()
	check(app.page == "create" and app.name_field.text == "Personnalisé" and app.seed_field.text == "123", "applying preserves name and seed")
	check(app.create_more.visible and app.custom_world_button.has_focus(), "back where the custom world was opened, unfolded")
	check(app.custom_generation.large_deserts == 31, "applying retains chosen settings")
	app.open_custom_world()
	slider.value = 4000
	app._cancel_page()
	check(app.page == "create" and app.custom_generation.large_deserts == 31, "Escape cancels draft without discarding applied options")
	check(app.VIDEO_PAGES["Herbe et ombres"][1]["Herbe et ombres"].keys.has("grass_zones") and app.VIDEO_PAGES.Distances[1].Distances.keys.has("view_distance"), "grass and view distances are under Vidéo")
	check(Settings.SPECS.grass_zones.default == 4 and Settings.SPECS.grass_zones.unit == "zones de 8 m" and Settings.SPECS.view_distance.default == 8 and Settings.SPECS.view_distance.max == 32, "grass distance in zones (4); view distance 8, from 1 to 32")
	app.create_named_world()
	app.finish_loading()
	var world: Node3D = app.active_world
	check(app.page == "playing" and world.generation_options == app.custom_generation, "creation supplies chosen generation to the actual world")
	check(world.grass_distance == 32, "actual world receives the grass distance (4 zones = 32 m)")
	world.finish_terrain()
	app.setting_sliders.grass_zones.value = 6
	check(Settings.new(path.get_basename()+"-settings.json").values.grass_zones == 6, "grass distance saved through the real video slider")
	var patches := world.find_children("GrassDetail","MultiMeshInstance3D",true,false)
	check(not patches.is_empty() and patches.all(func(patch): return patch.visibility_range_end == 48), "grass distance changes actual patch culling")
	# FPS : lecture directe de la mesure moteur existante, aucune modification d'apparence.
	world._update_fps(0.5)
	check(world.fps_label.text == "FPS : %d" % Engine.get_frames_per_second(), "FPS display uses current engine measurement")
	app.return_to_worlds()
	root.remove_child(app)
	var settings_path: String = app.settings.storage_path
	var settings_files: Array = []
	for menu in Settings.FILES:
		settings_files.append(app.settings.file_path(menu))
	app.free()
	for file in settings_files:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(settings_path))
	Store.delete_folder(path.get_basename()+"-mondes")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "headless menu verification never captures mouse")
	print("RESULT: %d custom menu checks, %d failures" % [checks,failures])
	quit(failures)
