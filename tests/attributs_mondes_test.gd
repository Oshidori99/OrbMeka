extends SceneTree
# 0.0.8.101 (demande de l'utilisateur) : attributs pour tous les mondes. Chaque monde garde ses attributs ; en mode par défaut,
# marcher, courir, se baisser et la hauteur des yeux se règlent à ±10 % du défaut (le centre), jamais dans le rouge ; en
# mode développeur, toute la barre ; repasser en mode par défaut ramène une valeur au bord ; un nouveau monde est au défaut.
const Essais = preload("res://tools/essais.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	Essais.du_test("attributs_mondes")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	# Règles.
	var walk := Settings.normal_range("walk_forward")
	check(is_equal_approx(walk.x, 5.0) and is_equal_approx(walk.y, 6.0), "walking: 10 % around the default, rounded inside to the bar step (5,0 to 6,0)")
	check(is_equal_approx(Settings.clamp_attribute("walk_forward", 9.0, false), 6.0), "default mode: a value in the red comes back to the edge")
	check(Settings.clamp_attribute("walk_forward", 9.0, true) == 9.0, "developer mode: the red is allowed")
	check(is_equal_approx(Settings.clamp_attribute("jump_height", 5.0, false), Settings.default_of("jump_height")), "default mode: jumping stays at its default (%s)" % Settings.clamp_attribute("jump_height", 5.0, false))
	check(is_equal_approx(Settings.clamp_attribute("eye_height", 2.5, false), 1.78), "eye height: 1,78 at most (step 0,01)")
	var fixture := "res://.godot/essais/tests/attributs_mondes/attributs-mondes.json"
	var settings := Settings.new(fixture)
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = settings
	app.catalog = Catalog.new(fixture + ".worlds")
	# Ancien monde développeur (sans attributs) : reprend attributs.json, une fois.
	var old_dev: Dictionary = app.catalog.create_world("Ancien dev", "4", Catalog.MODE_DEVELOPER)
	root.add_child(app)
	current_scene = app
	await process_frame
	settings.values.walk_forward = 9.0
	settings.values.jump_height = 3.0
	settings.save_values()
	app.open_world(old_dev.id)
	check(app.active_world.player.walk_forward == 9.0 and app.catalog.find_world(old_dev.id).attributes.get("walk_forward") == 9.0, "old developer world: takes attributs.json and keeps it")
	app.return_to_worlds()
	# 0.0.8.102 (option A) : un nouveau monde part des Paramètres de base ; en mode par défaut, ramenés au bord du blanc le
	# plus proche (maximum du rouge → maximum du blanc, minimum du rouge → minimum du blanc).
	settings.values.crouch_forward = Settings.SPECS.crouch_forward.min
	settings.save_values()
	app.show_page("create")
	check(is_equal_approx(app.create_attribute_bars.walk_forward.value, 6.0), "creation: base walk 9 (red) shown at the top of the white (6)")
	check(is_equal_approx(app.create_attribute_bars.crouch_forward.value, Settings.normal_range("crouch_forward").x), "creation: base crouch at its minimum shown at the bottom of the white")
	check(is_equal_approx(app.create_attribute_bars.run_forward.value, Settings.default_of("run_forward")), "creation: an attribute at its default stays in the centre")
	app.create_default_button.pressed.emit()
	check(is_equal_approx(app.create_attribute_bars.walk_forward.value, 6.0), "Par défaut pressed again: nothing moves")
	app.set_create_mode(Catalog.MODE_DEVELOPER)
	check(is_equal_approx(app.create_attribute_bars.walk_forward.value, 9.0), "creation, developer mode: base value as it is (red)")
	check(app.create_attribute_bars.values().all(func(bar: HSlider) -> bool: return bar.get_meta("no_red")), "creation, developer mode: no red left on the bars, as in a game")
	app.set_create_mode(Catalog.MODE_DEFAULT)
	check(app.create_attribute_bars.values().all(func(bar: HSlider) -> bool: return not bar.get_meta("no_red")), "back to default mode: red again")
	check(is_equal_approx(app.create_attribute_bars.walk_forward.value, 9.0) and app.create_mode_note.text.contains("en créant le monde"), "the points stay where they are, and the page says they come back at creation")
	app.set_create_mode(Catalog.MODE_DEVELOPER)
	check(is_equal_approx(app.create_attribute_bars.walk_forward.value, 9.0), "developer mode again: as it was")
	app.set_create_mode(Catalog.MODE_DEFAULT)
	app.create_attribute_bars.walk_forward.value = 12.0
	check(is_equal_approx(app.create_attribute_bars.walk_forward.value, 6.0), "creation, default mode: the bar stops at the red")
	app.set_create_mode(Catalog.MODE_DEVELOPER)
	app.create_attribute_bars.run_forward.value = 12.0
	check(app.create_attribute_bars.run_forward.value == 12.0, "creation, developer mode: the red is allowed")
	app.set_create_mode(Catalog.MODE_DEFAULT)
	check(is_equal_approx(app.create_attribute_bars.run_forward.value, 12.0) and is_equal_approx(app.create_world_attributes().run_forward, 9.3), "back to default mode: the point stays in the red, the world will get the edge")
	app.name_field.text = "Neuf"
	app.create_named_world()
	app.finish_loading()
	app.finish_loading()
	await process_frame
	var fresh: Dictionary = app.catalog.find_world(app.current_world_id)
	check(fresh.name == "Neuf" and is_equal_approx(float(fresh.attributes.get("walk_forward", 0.0)), 6.0), "the new world keeps its creation attributes")
	check(is_equal_approx(float(fresh.attributes.get("run_forward", 0.0)), 9.3) and is_equal_approx(app.active_world.player.run_forward, 9.3), "created in default mode: the red value came back to the edge of the white")
	var player = app.active_world.player
	check(is_equal_approx(player.walk_forward, 6.0) and is_equal_approx(player.jump_height, Settings.default_of("jump_height")), "the game uses them; jumping at its default")
	# Barres : piste rouge | blanc | rouge dessinée derrière, plus de piste ni de remplissage habituels (orange).
	var bar: HSlider = app.create_attribute_bars.walk_forward
	var track: Control = bar.get_node_or_null("AttributeTrack")
	var marks: Vector2 = app.attribute_track_marks(bar, "walk_forward")
	check(track != null and track.show_behind_parent and bar.get_theme_stylebox("grabber_area") is StyleBoxEmpty and bar.get_theme_stylebox("slider") is StyleBoxEmpty, "attribute bar: own track behind the grabber, no orange fill")
	check(marks.x > 0.0 and marks.x < marks.y and marks.y < bar.size.x, "attribute bar: red on both ends, white in the middle (%s, %s)" % [marks, bar.size.x])
	# En partie, mode par défaut : barres visibles, rouge interdit, saut grisé.
	app.pause_game()
	app.pause_settings_button.pressed.emit()
	app.settings_tabs.attributes.pressed.emit()
	check(app.settings_sections.attributes.visible and app.attributes_gate_button.visible, "default world: bars shown, with the way to developer mode")
	check(not app.setting_sliders.jump_height.editable and app.setting_sliders.walk_forward.editable, "jumping greyed, walking adjustable")
	app.setting_sliders.crouch_forward.value = 3.0
	check(is_equal_approx(app.setting_sliders.crouch_forward.value, 1.6) and is_equal_approx(player.crouch_forward, 1.6), "the slider stops at the red, applied at once")
	check(is_equal_approx(float(app.catalog.find_world(fresh.id).attributes.crouch_forward), 1.6), "saved with the world")
	check(not FileAccess.file_exists(settings.file_path("attributes")) or is_equal_approx(Settings.new(fixture).values.crouch_forward, Settings.SPECS.crouch_forward.min), "attributs.json untouched in a world (still its minimum)")
	# Mode développeur puis retour : la valeur dans le rouge revient au bord.
	app.attributes_gate_button.pressed.emit()
	app.attributes_gate_confirm.pressed.emit()
	app.setting_sliders.crouch_forward.value = 4.0
	check(player.crouch_forward == 4.0, "developer world: the red is allowed")
	# 0.0.9.30 (#384) : en mode développeur, plus de rouge sur les barres ; il revient en mode par défaut.
	check(app.setting_sliders.crouch_forward.get_meta("no_red", false), "#384: developer world: no red on the bars")
	app.attributes_default_button.pressed.emit()
	check(not app.setting_sliders.crouch_forward.get_meta("no_red", false), "#384: default mode: the red is back")
	check(is_equal_approx(player.crouch_forward, 1.6) and is_equal_approx(float(app.catalog.find_world(fresh.id).attributes.crouch_forward), 1.6), "back to default mode: right at the acceptable edge")
	app.return_to_worlds()
	check(settings.values.walk_forward == 9.0, "out of the world: attributs.json values again")
	# Paramètres du monde (menu des mondes) : mêmes barres.
	app.pending_world_id = fresh.id
	app.open_world_settings_for_pending()
	check(is_equal_approx(app.world_attribute_bars.crouch_forward.value, 1.6), "world settings show the world's attributes")
	app.world_attribute_bars.walk_back.value = 1.0
	check(is_equal_approx(float(app.catalog.find_world(fresh.id).attributes.walk_back), 5.0), "world settings: stops at the red and saves at once")
	check(Catalog.new(fixture + ".worlds").find_world(fresh.id).attributes.has("walk_back"), "saved in worlds.json")
	var copy: Dictionary = app.catalog.duplicate_world(fresh.id)
	check(copy.get("attributes", {}).has("walk_back"), "a copy keeps the attributes")
	root.remove_child(app)
	app.queue_free()
	await process_frame
	for menu in Settings.FILES:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(settings.file_path(menu)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture + ".worlds"))
	print("RESULT: %d world attribute checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
