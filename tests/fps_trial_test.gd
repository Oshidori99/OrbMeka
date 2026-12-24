extends SceneTree
# 0.1.2.2 (#426) : Images par seconde, bouton « Tester » : aucune limite, puis retour exact au nombre réglé ; rien d'enregistré.
const Settings = preload("res://scripts/menus/user_settings.gd")
const Essais = preload("res://tools/essais.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _run() -> void:
	var name := "fps-trial-test-%d" % OS.get_process_id()
	var folder := Essais.dossier(name)
	var settings := Settings.new(folder.path_join("reglages.json"))
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = settings
	app.catalog = load("res://scripts/world/world_catalog.gd").new(folder.path_join("mondes.json"))
	app._world_asked = true
	root.add_child(app)
	current_scene = app
	await process_frame
	app.show_page("settings")
	app.show_settings_section("video")
	app.show_settings_page("Images par seconde")
	app.setting_fields.max_fps.text = "90"
	app.setting_fields.max_fps.text_changed.emit("90")
	var button: Button = app.fps_trial_button
	var saved := FileAccess.get_file_as_string(settings.file_path("video"))
	check(Engine.max_fps == 90 and button.is_visible_in_tree() and button.text == "Tester" and button.icon != null and button.get_index() == app.setting_sliders.max_fps.get_index() + 1, "« Tester », with its image, right of the bar")
	button.pressed.emit()
	check(app.fps_trial.running and app.fps_trial.visible and Engine.max_fps == 0 and button.button_pressed and button.text == "Arrêter", "first press: no limit, the button stays lit")
	check(not app.setting_sliders.max_fps.editable and app.setting_sliders.max_fps.value == 90.0 and not app.setting_fields.max_fps.editable and app.setting_resets.max_fps.disabled, "the bar is greyed on its value")
	app._choose("shadows", "none" if Settings.CHOICES.shadows.options.has("none") else Settings.CHOICES.shadows.options.keys()[0])
	check(Engine.max_fps == 0 and settings.values.max_fps == 90.0, "another setting changed during the trial: still no limit")
	app.show_page("home")
	await process_frame
	check(app.fps_trial.running and app.fps_trial.visible and Engine.max_fps == 0, "the trial goes on with the settings closed")
	# Le compte : 1,5 s d'attente, puis 200 images/s, puis 100.
	app.fps_trial.set_process(false)
	app.fps_trial.restart()
	for index in range(16):
		app.fps_trial.count(0.1)
	for index in range(1010):
		app.fps_trial.count(0.005)
	for index in range(505):
		app.fps_trial.count(0.01)
	check(absf(app.fps_trial.lowest - 100.0) < 3.0 and absf(app.fps_trial.average - 150.0) < 6.0 and app.fps_trial.label.text.contains("moyenne") and app.fps_trial.label.text.contains("minimum"), "current, average and lowest (%s)" % app.fps_trial.label.text)
	app.show_page("settings")
	button.pressed.emit()
	check(not app.fps_trial.running and not app.fps_trial.visible and Engine.max_fps == 90 and button.text == "Tester" and not button.button_pressed and app.setting_sliders.max_fps.editable and app.setting_fields.max_fps.editable and not app.setting_resets.max_fps.disabled, "second press: back to 90 exactly")
	check(JSON.parse_string(FileAccess.get_file_as_string(settings.file_path("video"))).max_fps == JSON.parse_string(saved).max_fps, "the trial is never saved")
	root.remove_child(app)
	app.queue_free()
	await process_frame
	Essais.effacer(name)
	print("RESULT: %d fps trial checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
