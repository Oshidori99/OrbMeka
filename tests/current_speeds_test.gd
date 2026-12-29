extends SceneTree
# 0.0.4.15 : vitesses changées en jeu (↑ ↓ + touche, ⌫) visibles en direct dans Attributs.
# 0.0.9.31 (#384, demande de l'utilisateur) : plus de « Vitesses actuelles » à part : les touches font bouger les barres
# d'Attributs elles-mêmes (Marche, Courir, Se baisser, Voler, Blocs), champ et curseur, dans tous les modes ; chaque
# barre s'arrête au bord du rouge (monde par défaut) ou au bout (mode développeur) ; enregistrées avec le monde.
const Essais = preload("res://tools/essais.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const DELTA := 1.0 / 60.0
var checks := 0
var failures := 0

func _initialize() -> void:
	Essais.du_test("current_speeds")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func hold(player: Node, count: int, changes: Dictionary, up := false, down := false) -> void:
	for index in range(count):
		player.update_speed(DELTA, true, up, down, false, changes)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	for key in ["current_speed", "current_walk", "current_run", "current_break", "current_place", "speed_max", "speed_min"]:
		check(not key in Settings.ATTRIBUTE_KEYS and not Settings.SPECS.has(key), "no separate speed setting any more: %s" % key)
	var fixture := "res://.godot/essais/tests/current_speeds/current-speeds.json"
	var settings := Settings.new(fixture)
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = settings
	app.catalog = Catalog.new(fixture + ".worlds")
	var dev: Dictionary = app.catalog.create_world("Dev", "1", Catalog.MODE_DEVELOPER)
	var plain: Dictionary = app.catalog.create_world("Simple", "2")
	root.add_child(app)
	current_scene = app
	await process_frame
	check(not app.ATTRIBUTE_CATEGORIES.has("Vitesses actuelles"), "Vitesses actuelles removed from Attributs")
	# Monde par défaut : la barre bouge et s'arrête net au bord du rouge.
	app.open_world(plain.id)
	await process_frame
	var player: Node = app.active_world.player
	player.set_physics_process(false)
	var walk_top := Settings.normal_range("walk_forward").y
	var run_top := Settings.normal_range("run_forward").y
	hold(player, 6, {"walk": 1.0})
	check(settings.values.walk_forward > 5.5 and settings.values.walk_forward < walk_top and app.setting_fields.walk_forward.text == Settings.number_text(settings.values.walk_forward) and absf(app.setting_sliders.walk_forward.value - settings.values.walk_forward) < 0.06, "default world: ↑ + W moves the Avancer bar itself, field and bar follow (%s)" % app.setting_fields.walk_forward.text)
	hold(player, 600, {"walk": 1.0})
	check(is_equal_approx(settings.values.walk_forward, walk_top) and is_equal_approx(player.walk_forward, walk_top) and settings.values.run_forward == 8.5, "↑ + W: stops right at the red edge (%.2f), Courir untouched" % player.walk_forward)
	hold(player, 600, {}, true)
	check(is_equal_approx(player.run_forward, run_top) and player.fly_forward == 10.0 and settings.values.fly_forward == 10.0, "↑ + A: Courir at its red edge too, Voler stays (no white part in a default world)")
	check(is_equal_approx(player.crouch_forward, Settings.normal_range("crouch_forward").y), "Se baisser at its red edge")
	hold(player, 600, {"run": -1.0})
	check(is_equal_approx(player.run_forward, Settings.normal_range("run_forward").x), "↓ + Ctrl: stops at the lower red edge")
	hold(player, 600, {"break": 1.0})
	check(settings.values.break_ms == 300.0, "default world: casse stays (Blocs not adjustable)")
	app.speed_save_timer.timeout.emit()
	var saved: Dictionary = app.catalog.find_world(plain.id).get("attributes", {})
	check(is_equal_approx(float(saved.get("walk_forward", 0.0)), walk_top), "saved with the world")
	# Une valeur dans le rouge (tapée en mode développeur, puis le mode changé) ne s'en éloigne pas.
	player.walk_forward = 7.0
	hold(player, 30, {"walk": 1.0})
	check(player.walk_forward == 7.0, "a value already beyond the edge never goes further")
	player.update_speed(DELTA, true, false, false, true)
	check(settings.values.walk_forward == 5.5 and settings.values.run_forward == 8.5 and app.setting_fields.walk_forward.text == Settings.number_text(5.5), "⌫ twice: every bar back to its default")
	app.return_to_worlds()
	# Monde développeur : jusqu'au bout de la barre, casse et pose aussi.
	app.open_world(dev.id)
	await process_frame
	player = app.active_world.player
	player.set_physics_process(false)
	hold(player, 60, {"walk": 1.0})
	check(absf(settings.values.walk_forward - 7.7) < 0.01 and absf(app.setting_sliders.walk_forward.value - 7.7) < 0.06, "developer: one second of ↑ + W: 7,7 m/s in the Attributs")
	hold(player, 900, {"walk": 1.0})
	check(settings.values.walk_forward == 12.0, "developer: up to the end of the bar")
	hold(player, 900, {"break": 1.0})
	check(settings.values.break_ms == 100.0 and is_equal_approx(player.actions.break_interval, 0.1), "developer: casse faster = shorter interval, down to 100 ms")
	app.speed_save_timer.timeout.emit()
	saved = app.catalog.find_world(dev.id).get("attributes", {})
	check(float(saved.get("walk_forward", 0.0)) == 12.0 and float(saved.get("break_ms", 0.0)) == 100.0, "developer: saved with the world")
	# Réglage à la main dans les Attributs : les touches repartent de là.
	app.setting_fields.run_forward.text = "15"
	app._autosave()
	check(is_equal_approx(player.run_forward, 15.0), "typing 15 sets the run speed in game")
	hold(player, 30, {"run": 1.0})
	check(absf(player.run_forward - 16.7) < 0.02, "and ↑ + Ctrl goes on from there")
	app.return_to_worlds()
	# Ancien attributs.json, ancien monde avec ses vitesses actuelles : ignorées, sans avertissement.
	var old := Settings.new(fixture + ".old")
	var file := FileAccess.open(old.file_path("attributes"), FileAccess.WRITE)
	file.store_string('{"walk_forward": 6.0, "current_walk": 140.0, "speed_max": 300.0}')
	file.close()
	var legacy := Settings.new(fixture + ".old")
	check(legacy.values.walk_forward == 6.0 and not legacy.values.has("current_walk") and legacy.load_notice.is_empty(), "old attributs.json: old speed settings ignored, no warning")
	root.remove_child(app)
	app.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture + ".worlds"))
	for path in [old.file_path("attributes")]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("RESULT: %d current speed checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
