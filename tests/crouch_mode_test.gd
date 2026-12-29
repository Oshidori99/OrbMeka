extends SceneTree
# 0.0.3.18 : Contrôles → Se baisser : Maintenir ou Basculer ; défaut = touche marquée Y.
const Essais = preload("res://tools/essais.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const Controls = preload("res://scripts/menus/controls.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	Essais.du_test("crouch_mode")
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
	check(Controls.OPTIONS.crouch_mode.options.keys() == ["hold", "toggle"] and Controls.OPTIONS.crouch_mode.default == "hold", "Maintenir by default, or Basculer")
	check(Controls.ACTIONS.crouch.get("by_letter", false) and Controls.default_for("crouch") == Controls.single({"key": KEY_Y}), "crouch default follows the letter Y")
	var fixture := "res://.godot/essais/tests/crouch_mode/crouch-mode.json"
	var settings := Settings.new(fixture)
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = settings
	app.catalog = load("res://scripts/world/world_catalog.gd").new(fixture + ".worlds")
	var item: Dictionary = app.catalog.create_world("Basculer", "9")
	root.add_child(app)
	current_scene = app
	await process_frame
	app.show_page("settings")
	app.settings_tabs.controls.pressed.emit()
	var buttons: Dictionary = app.control_option_buttons.crouch_mode
	check(app.settings_sections.controls.is_ancestor_of(buttons.hold) and buttons.hold.text == "Maintenir" and buttons.toggle.text == "Basculer" and buttons.hold.button_pressed, "Se baisser category in Contrôles, Maintenir selected")
	buttons.toggle.pressed.emit()
	check(settings.control_options.crouch_mode == "toggle" and buttons.toggle.button_pressed and not buttons.hold.button_pressed, "Basculer saved at once")
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(settings.controls_path()))
	check(saved.crouch_mode == "toggle" and saved.has("jump"), "saved in controles.json with the keys")
	check(Settings.new(fixture).control_options.crouch_mode == "toggle", "mode reloads")
	# En partie.
	app.open_world(item.id)
	var player: CharacterBody3D = app.active_world.player
	check(player.crouch_toggle, "game uses Basculer")
	player.update_crouch(true, true, true)
	player.update_crouch(true, false, false)
	check(player.crouching, "Basculer: one press keeps crouching after release")
	player.update_crouch(true, true, true)
	player.update_crouch(true, false, false)
	check(not player.crouching, "Basculer: second press stands up")
	app.pause_game()
	app.pause_settings_button.pressed.emit()
	app.settings_tabs.controls.pressed.emit()
	app.control_resets.crouch_mode.pressed.emit()
	check(settings.control_options.crouch_mode == "hold" and not player.crouch_toggle, "↻ back to Maintenir, applied in game")
	player.update_crouch(true, true, true)
	check(player.crouching, "Maintenir: crouching while held")
	player.update_crouch(true, false, false)
	check(not player.crouching, "Maintenir: standing when released")
	# 0.0.9.25 (#367) : baissé, Maj + Y + ↓ descend encore les yeux, Maj + Y + ↑ les remonte ; oublié en se relevant.
	var lower_keys: Array = Controls.default_for("crouch_lower").options[0].steps[0].map(func(part): return int(part.key))
	check(lower_keys.size() == 3 and lower_keys.has(KEY_SHIFT) and lower_keys.has(KEY_DOWN) and lower_keys.has(KEY_Y) and Controls.default_for("crouch_higher").options[0].steps[0].any(func(part): return int(part.key) == KEY_UP), "#367: Maj + Y + ↓ (lower), Maj + Y + ↑ (higher) by default")
	player.update_crouch(true, true, true)
	player.update_crouch_extra(true, false, 0.5)
	var half: float = player.crouch_extra
	player.update_crouch_extra(true, false, 5.0)
	var deepest: float = player.crouch_extra
	player.update_crouch_extra(false, true, 0.5)
	var back_up: float = player.crouch_extra
	check(is_equal_approx(half, 0.4) and is_equal_approx(deepest, player.CROUCH_EXTRA_MAX) and is_equal_approx(back_up, player.CROUCH_EXTRA_MAX - 0.4), "#367: crouched, the eyes go down further (%.2f, at most %.2f m) and back up (%.2f)" % [half, deepest, back_up])
	player.update_crouch(true, false, false)
	player.update_crouch_extra(false, false, 0.1)
	check(not player.crouching and player.crouch_extra == 0.0, "#367: standing up forgets it")
	app.control_option_buttons.crouch_mode.toggle.pressed.emit()
	app.controls_reset_all_button.pressed.emit()
	check(settings.control_options.crouch_mode == "hold", "↻ Tout réinitialiser restores Maintenir")
	app.return_to_worlds()
	var bad := fixture + ".bad.json"
	var file := FileAccess.open(Settings.new(bad).controls_path(), FileAccess.WRITE)
	file.store_string('{"crouch_mode": "sometimes"}')
	file.close()
	var loaded := Settings.new(bad)
	check(loaded.control_options.crouch_mode == "hold" and not loaded.load_notice.is_empty(), "unknown mode falls back to Maintenir")
	root.remove_child(app)
	app.queue_free()
	await process_frame
	for path in [settings.controls_path(), Settings.new(bad).controls_path(), fixture + ".worlds"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("RESULT: %d crouch mode checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
