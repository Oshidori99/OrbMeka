extends SceneTree
# 0.0.3.24 : courir (touche R par défaut, maintenue) : plus rapide dans chaque direction ;
# vitesses réglables dans Attributs → Courir ; se baisser l'emporte sur courir.
const Essais = preload("res://tools/essais.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const Controls = preload("res://scripts/menus/controls.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	Essais.du_test("run")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func walk(player: CharacterBody3D, direction: Vector2, steps: int) -> float:
	player.position = Vector3(0.5, 0.02, 8.5)
	player.rotation = Vector3.ZERO
	player.velocity = Vector3.ZERO
	for index in range(5):
		await physics_frame
		player.step_movement(1.0 / 60.0, Vector2.ZERO, false)
	var start := player.position
	for index in range(steps):
		await physics_frame
		player.step_movement(1.0 / 60.0, direction, false)
	# Vitesse moyenne en m/s (pas trop loin : collines et blocs de démonstration).
	return Vector2(player.position.x - start.x, player.position.z - start.z).length() * 60.0 / steps


func _run() -> void:
	root.size = Vector2i(1280, 720)
	check(Controls.ACTIONS.has("sprint") and Controls.ACTIONS.sprint.label == "Courir" and Controls.ACTIONS.sprint.default == {"key": KEY_CTRL} and not Controls.ACTIONS.sprint.get("by_letter", false), "Courir in Contrôles, Ctrl by default (0.0.9.1, #332)")
	# 0.0.9.1 (#332) : ↑ ↓ ⌫ + Courir suivent ; sur le Web, Maj à la place de Ctrl (Ctrl + W y ferme l'onglet).
	check(Controls.default_for("run_up") == Controls.normalize({"key": KEY_UP, "second": {"key": KEY_CTRL}}) and Controls.default_for("run_reset") == Controls.normalize({"key": KEY_BACKSPACE, "second": {"key": KEY_CTRL}}), "↑ + Ctrl, ⌫ + Ctrl: run speed")
	check(Controls._replace_key(Controls.default_for("sprint"), KEY_CTRL, KEY_SHIFT) == Controls.normalize({"key": KEY_SHIFT}) and Controls._replace_key(Controls.default_for("run_down"), KEY_CTRL, KEY_SHIFT) == Controls.normalize({"key": KEY_DOWN, "second": {"key": KEY_SHIFT}}), "Web: Maj instead of Ctrl")
	check(Controls.RUN_KEY_ACTIONS == ["sprint", "run_up", "run_down", "run_reset"], "run key actions")
	check(Controls.ACTIONS.keys().find("sprint") == Controls.ACTIONS.keys().find("crouch") + 1, "Courir listed after Se baisser")
	for key in ["run_forward", "run_side", "run_back"]:
		check(key in Settings.ATTRIBUTE_KEYS and is_equal_approx(Settings.SPECS[key].default, 8.5), "run attribute, 8.5 m/s by default: " + key)
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var player: CharacterBody3D = world.player
	player.set_physics_process(false)
	player.apply_settings(Settings.default_values())
	var normal_forward: float = await walk(player, Vector2(0, -1), 30)
	player.running = true
	var run_forward: float = await walk(player, Vector2(0, -1), 30)
	# Reculer : trajet court (un relief commence à 2 m derrière le départ).
	var run_back: float = await walk(player, Vector2(0, 1), 12)
	var run_side: float = await walk(player, Vector2(1, 0), 30)
	check(run_forward > normal_forward * 1.4, "running is faster than walking (%.2f > %.2f)" % [run_forward, normal_forward])
	check(absf(run_forward - 8.5) < 0.3 and absf(run_back - 8.5) < 0.3 and absf(run_side - 8.5) < 0.3, "default run speed 8.5 m/s in every direction (%.2f, %.2f, %.2f)" % [run_forward, run_back, run_side])
	player.crouching = true
	var crouch_run: float = await walk(player, Vector2(0, -1), 30)
	check(absf(crouch_run - 1.5) < 0.15, "crouching wins over running (%.2f m/s)" % crouch_run)
	player.crouching = false
	var values := Settings.default_values()
	values.run_forward = 12.0
	player.apply_settings(values)
	var tuned: float = await walk(player, Vector2(0, -1), 30)
	check(absf(tuned - 12.0) < 0.4, "run speed follows the attributes (%.2f m/s)" % tuned)
	player.running = false
	var walked: float = await walk(player, Vector2(0, -1), 30)
	check(absf(walked - normal_forward) < 0.1, "releasing the key walks again")
	root.remove_child(world)
	world.queue_free()
	# Paramètres : catégorie Courir sous Marche, touche dans Contrôles.
	var fixture := "res://.godot/essais/tests/run/run-test.json"
	var settings := Settings.new(fixture)
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = settings
	app.catalog = load("res://scripts/world/world_catalog.gd").new(fixture + ".worlds")
	root.add_child(app)
	await process_frame
	var categories: Array = app.ATTRIBUTE_CATEGORIES.keys()
	check(categories.find("Courir") == categories.find("Marche") + 1, "Courir category just under Marche")
	check(app.setting_fields.has("run_forward") and app.setting_sliders.has("run_back"), "run fields with sliders")
	check(app.control_buttons.has("sprint") and app.control_buttons.sprint.text == "Ctrl", "Courir key shown as Ctrl")
	# 0.0.9.1 (#332) : un ancien controles.json avec R (jamais changé) passe à Ctrl ; une touche choisie reste.
	var old_fixture := fixture + ".old"
	var blank := Settings.new(old_fixture)
	var old_file := FileAccess.open(blank.controls_path(), FileAccess.WRITE)
	old_file.store_string(JSON.stringify({"sprint": Controls.normalize({"key": KEY_R}), "run_up": Controls.normalize({"key": KEY_UP, "second": {"key": KEY_R}}), "run_reset": Controls.normalize({"key": KEY_BACKSPACE, "second": {"key": KEY_R}}), "run_down": Controls.normalize({"key": KEY_DOWN, "second": {"key": KEY_T}})}))
	old_file.close()
	var legacy := Settings.new(old_fixture)
	check(legacy.controls.sprint == Controls.default_for("sprint") and legacy.controls.run_up == Controls.default_for("run_up") and legacy.controls.run_reset == Controls.default_for("run_reset"), "old default R becomes Ctrl")
	check(legacy.controls.run_down == Controls.normalize({"key": KEY_DOWN, "second": {"key": KEY_T}}) and legacy.load_notice.is_empty(), "a key chosen by the player is kept")
	# 0.0.9.7 (bug signalé par l'utilisateur) : Courir remis sur R par le joueur reste sur R (fichier de version 2) ;
	# le donner à Courir ne retire pas R à Ramasser ; Ramasser vide reprend R.
	check(legacy.set_control("sprint", {"key": KEY_R}) == "" and legacy.controls.pick_up == Controls.default_for("pick_up"), "R for Courir: Ramasser keeps R")
	var again := Settings.new(old_fixture)
	check(again.controls.sprint == Controls.normalize({"key": KEY_R}), "Courir chosen on R stays on R when the game opens again")
	again.set_control("pick_up", {"options": []})
	check(Settings.new(old_fixture).controls.pick_up == Controls.default_for("pick_up"), "Ramasser without any key gets R back")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(blank.controls_path()))
	root.remove_child(app)
	app.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture + ".worlds"))
	print("RESULT: %d run checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
