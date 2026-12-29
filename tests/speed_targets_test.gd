extends SceneTree
# 0.0.4.6 (#105) : ↑ ↓ + W (marche), + R (course, Ctrl depuis 0.0.9.1), + clic gauche (casse), + clic droit (pose) ;
# ⌫ + la même touche : cette valeur par défaut ; ⌫ deux fois : tout. ↑ ↓ seules : tout le déplacement.
# Monde par défaut : bord du rouge des barres, casse et pose fixes ; mode développeur : toute la barre. 0.0.9.31 (#384) : les barres elles-mêmes.
# 0.0.4.7 : tout le déplacement avec ↑ / ↓ + A ; ⌫ + A le remet par défaut ; A ou W tenus avec ↑, ↓ ou ⌫
# ne font pas bouger.
const Essais = preload("res://tools/essais.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const Controls = preload("res://scripts/menus/controls.gd")
const KeyCombos = preload("res://scripts/menus/key_combos.gd")
const DELTA := 1.0 / 60.0
var checks := 0
var failures := 0

func _initialize() -> void:
	Essais.du_test("speed_targets")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func hold(player: CharacterBody3D, count: int, changes: Dictionary, resets: Array = []) -> void:
	for index in range(count):
		player.update_speed(DELTA, true, false, false, false, changes, resets)

func walk(player: CharacterBody3D, steps: int) -> float:
	player.position = Vector3(0.5, 0.02, 8.5)
	player.rotation = Vector3.ZERO
	player.velocity = Vector3.ZERO
	for index in range(5):
		await physics_frame
		player.step_movement(DELTA, Vector2.ZERO, false)
	var start := player.position
	for index in range(steps):
		await physics_frame
		player.step_movement(DELTA, Vector2(0, -1), false)
	return Vector2(player.position.x - start.x, player.position.z - start.z).length() * 60.0 / steps

func key(code: int, pressed: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	return event

func _run() -> void:
	root.size = Vector2i(1280, 720)
	# Contrôles.
	var expected := {
		"walk_up": "↑ + W", "walk_down": "↓ + W", "run_up": "↑ + Ctrl", "run_down": "↓ + Ctrl",
		"break_up": "↑ + Clic gauche", "break_down": "↓ + Clic gauche", "place_up": "↑ + Clic droit", "place_down": "↓ + Clic droit",
		"walk_reset": "⌫ + W", "run_reset": "⌫ + Ctrl", "break_reset": "⌫ + Clic gauche", "place_reset": "⌫ + Clic droit", "speed_reset_all": "⌫ → ⌫",
		"speed_up": "↑ + A", "speed_down": "↓ + A", "move_reset": "⌫ + A",
	}
	for action in expected:
		check(Controls.ACTIONS.has(action) and Controls.label(Controls.default_for(action)) == expected[action], "%s: %s" % [action, expected[action]])
	check(Controls.ACTIONS.walk_up.label == "Marche plus vite" and Controls.ACTIONS.break_reset.label == "Casse par défaut" and Controls.ACTIONS.speed_reset_all.label == "Tout par défaut", "labels")
	var modifiers: Array = Controls.click_modifiers(Controls.defaults())
	check(modifiers.has(KEY_UP) and modifiers.has(KEY_DOWN) and modifiers.has(KEY_BACKSPACE) and modifiers.size() == 3, "↑, ↓ and ⌫ turn a click into a setting")
	var blocks: Dictionary = Controls.blocked_moves(Controls.defaults())
	check(blocks.keys().size() == 2 and blocks.move_left.size() == 3 and blocks.move_left.has(KEY_UP) and blocks.move_left.has(KEY_BACKSPACE) and blocks.move_forward.has(KEY_DOWN), "A (left) and W (forward) blocked while ↑, ↓ or ⌫ is held")
	var combos := KeyCombos.new()
	combos.set_bindings(Controls.defaults())
	combos.feed(key(KEY_UP, true), 0)
	check(combos.feed(key(KEY_W, true), 50) == [["walk_up", true]], "↑ then W: Marche plus vite")
	combos.release_all()
	combos.feed(key(KEY_BACKSPACE, true), 0)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	check(combos.feed(click, 50) == [["break_reset", true]], "⌫ then left click: Casse par défaut")
	# Monde par défaut.
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var player: CharacterBody3D = world.player
	player.set_physics_process(false)
	player.apply_settings(Settings.default_values())
	# 0.0.9.31 (#384) : les touches changent les barres d'Attributs elles-mêmes ; chacune s'arrête au bord du rouge.
	var walk_top: float = Settings.normal_range("walk_forward").y
	var run_top: float = Settings.normal_range("run_forward").y
	var run_low: float = Settings.normal_range("run_forward").x
	var crouch_top: float = Settings.normal_range("crouch_forward").y
	hold(player, 60, {"walk": 1.0})
	check(is_equal_approx(player.walk_forward, walk_top) and is_equal_approx(player.walk_back, Settings.normal_range("walk_back").y) and player.run_forward == 8.5, "#384: ↑ + W: the Marche bars, stopped at the edge of the red (%.2f), Courir untouched" % player.walk_forward)
	check(is_equal_approx(player.crouch_forward, crouch_top), "↑ + W: Se baisser follows the walk, also stopped at its red edge")
	var walked: float = await walk(player, 30)
	check(absf(walked - walk_top) < 0.3, "walking at the edge of the red (%.2f m/s)" % walked)
	player.running = true
	var ran: float = await walk(player, 20)
	check(absf(ran - 8.5) < 0.3, "running unchanged by the walk (%.2f)" % ran)
	hold(player, 60, {"run": 1.0})
	var ran_fast: float = await walk(player, 20)
	check(is_equal_approx(player.run_forward, run_top) and absf(ran_fast - run_top) < 0.4 and player.fly_run_forward == 15.0, "#384: ↑ + Ctrl: the Courir bars, stopped at the edge of the red (%.2f); flying fast stays" % ran_fast)
	player.running = false
	hold(player, 600, {"run": -1.0})
	check(is_equal_approx(player.run_forward, run_low), "#384: ↓ + Ctrl: stops at the other edge of the red (%.2f)" % player.run_forward)
	hold(player, 60, {"break": 1.0, "place": -1.0})
	check(is_equal_approx(player.actions.break_interval, 0.3) and is_equal_approx(player.actions.place_interval, 0.3), "default world: breaking and placing unchanged")
	hold(player, 1, {}, ["walk"])
	check(player.walk_forward == 5.5 and player.crouch_forward == 1.5 and is_equal_approx(player.run_forward, run_low), "⌫ + W: walk back to its default, run kept")
	player.update_speed(DELTA * 300, true, true, false)
	check(is_equal_approx(player.walk_forward, walk_top) and is_equal_approx(player.run_forward, run_top) and player.fly_forward == 10.0 and player.fly_up == 7.0, "#384: ↑ alone: all movement, each bar at its red edge; Voler stays (no white part)")
	player.update_speed(DELTA, true, true, false, false, {"walk": -1.0})
	check(player.walk_forward < walk_top and is_equal_approx(player.run_forward, run_top), "↑ with W held: the arrow alone does not count")
	player.update_speed(DELTA, true, false, false, true)
	# Mode développeur : toute la barre, casse et pose réglables (plus vite = intervalle plus court).
	world.developer_mode = true
	player.apply_settings(Settings.default_values())
	hold(player, 600, {"walk": 1.0, "break": 1.0})
	hold(player, 900, {"place": -1.0})
	check(player.walk_forward == 12.0 and is_equal_approx(player.actions.break_interval, 0.1) and is_equal_approx(player.actions.place_interval, 2.0), "developer world: to the ends of the bars (walk 12 m/s, casse 100 ms, pose 2000 ms)")
	player.update_speed(DELTA * 600, true, true, false)
	check(player.fly_forward == 30.0 and player.fly_up == 30.0 and player.run_forward == 20.0, "#384: developer world: flying faster too, up to the end of each bar")
	hold(player, 1, {}, ["break"])
	check(is_equal_approx(player.actions.break_interval, 0.3) and is_equal_approx(player.actions.place_interval, 2.0), "⌫ + left click: breaking back to normal only")
	player.update_speed(DELTA, true, false, false, true)
	check(player.walk_forward == 5.5 and player.run_forward == 8.5 and player.fly_forward == 10.0 and is_equal_approx(player.actions.place_interval, 0.3), "⌫ twice: everything back to normal")
	# Un clic avec ↑ ou ⌫ ne casse ni ne pose.
	Input.parse_input_event(key(KEY_UP, true))
	Input.flush_buffered_events()
	check(player.click_modified(), "↑ held: a click is a setting")
	Input.parse_input_event(key(KEY_UP, false))
	Input.flush_buffered_events()
	check(not player.click_modified(), "nothing held: a click breaks or places")
	# A tenu avec ↑ : réglage de vitesse, pas un pas à gauche.
	Controls.apply(Controls.defaults())
	Input.parse_input_event(key(KEY_A, true))
	Input.flush_buffered_events()
	check(player.move_strength("move_left") == 1.0, "A alone: goes left")
	Input.parse_input_event(key(KEY_UP, true))
	Input.flush_buffered_events()
	check(player.move_strength("move_left") == 0.0 and player.move_strength("move_right") == 0.0, "↑ + A: does not go left")
	Input.parse_input_event(key(KEY_UP, false))
	Input.parse_input_event(key(KEY_A, false))
	Input.flush_buffered_events()
	# ⌫ + A : tout le déplacement par défaut, casse gardée.
	hold(player, 60, {"break": 1.0})
	player.update_speed(DELTA * 60, true, true, false)
	hold(player, 1, {}, ["speed"])
	check(player.walk_forward == 5.5 and player.fly_run_forward == 15.0 and player.actions.break_interval < 0.3, "⌫ + A: all movement back to its defaults, breaking kept")
	world.developer_mode = false
	root.remove_child(world)
	world.queue_free()
	# Ancien controles.json (0.0.4.5) : R + ↓ (speed_reset) ignoré.
	var fixture := "res://.godot/essais/tests/speed_targets/speed-targets.json"
	var blank := Settings.new(fixture)
	var file := FileAccess.open(blank.controls_path(), FileAccess.WRITE)
	file.store_string('{"speed_reset": {"key": %d, "second": {"key": %d}}, "speed_up": {"key": %d}}' % [KEY_R, KEY_DOWN, KEY_UP])
	file.close()
	var legacy := Settings.new(fixture)
	check(legacy.controls.speed_up == Controls.default_for("speed_up"), "old controles.json: ↑ alone (former default) becomes ↑ + A")
	check(not legacy.controls.has("speed_reset") and legacy.controls.speed_reset_all == Controls.default_for("speed_reset_all") and legacy.controls.run_down == Controls.default_for("run_down") and legacy.load_notice.is_empty(), "old controles.json: R + ↓ ignored, new keys by default")
	# Menus.
	var settings := Settings.new(fixture + ".app")
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = settings
	app.catalog = load("res://scripts/world/world_catalog.gd").new(fixture + ".worlds")
	root.add_child(app)
	await process_frame
	check(app.control_buttons.walk_up.text == "↑" and app.control_slot_texts("walk_up")[1] == "W" and app.control_slot_texts("break_up")[1] == "Clic gauche" and app.control_buttons.speed_reset_all.text == "⌫", "new actions in Contrôles")
	var help: String = load("res://scripts/world/world.gd").get_help_text(2)
	check(help.contains("avec W : la marche seule") and help.contains("⌫ deux fois") and help.contains("barres de Paramètres → Attributs elles-mêmes") and help.contains("bord du rouge") and help.contains("Portée : 5 blocs"), "Comment jouer explains the combinations")
	root.remove_child(app)
	app.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture + ".worlds"))
	print("RESULT: %d speed target checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
