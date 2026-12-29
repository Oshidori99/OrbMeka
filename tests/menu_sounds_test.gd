extends SceneTree
# 0.0.4.11 (#96) : sons des menus (enregistrés depuis la 0.1.2.2, #293) ; survol, clic, retour ; volume dans
# Paramètres → Son (0 = muet), enregistré dans parametres-generaux.json.
const Essais = preload("res://tools/essais.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const MenuSounds = preload("res://scripts/menus/menu_sounds.gd")
const GameSounds = preload("res://scripts/sounds/game_sounds.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	Essais.du_test("menu_sounds")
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
	# Sons enregistrés (0.1.2.2, #293 ; avant : des bips fabriqués).
	for sound in MenuSounds.SOUNDS:
		var clip: String = MenuSounds.SOUNDS[sound]
		var stream: AudioStream = GameSounds.variants(clip)[0]
		check(GameSounds.from_files(clip) and stream is AudioStreamOggVorbis and stream.get_length() > 0.03 and stream.get_length() < 0.2, "%s: very short recorded sound (%.2f s)" % [sound, stream.get_length()])
	check(FileAccess.get_file_as_string("res://assets/sounds/CREDITS.txt").contains("menu_retour_1"), "their source is credited")
	# Réglage.
	check(Settings.SPECS.menu_volume.default == 60.0 and Settings.SPECS.menu_volume.min == 0.0 and "menu_volume" in Settings.GENERAL_KEYS and Settings.menu_of("menu_volume") == "general", "Volume des menus: 60 %, 0 to 100, general settings")
	var fixture := "res://.godot/essais/tests/menu_sounds/menu-sounds.json"
	var blank := Settings.new(fixture)
	var file := FileAccess.open(blank.file_path("general"), FileAccess.WRITE)
	file.store_string('{"mouse_sensitivity": 120.0}')
	file.close()
	var legacy := Settings.new(fixture)
	check(legacy.values.menu_volume == 60.0 and legacy.values.mouse_sensitivity == 120.0 and legacy.load_notice.is_empty(), "old parametres-generaux.json: volume by default, no warning")
	# Menus.
	var settings := Settings.new(fixture + ".app")
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = settings
	app.catalog = load("res://scripts/world/world_catalog.gd").new(fixture + ".worlds")
	root.add_child(app)
	current_scene = app
	await process_frame
	var sounds: Node = app.menu_sounds
	check(is_instance_valid(sounds) and sounds.players.size() == 3 and is_equal_approx(sounds.volume, 60.0), "sounds ready, at the saved volume")
	sounds.played.clear()
	app.play_button.mouse_entered.emit()
	app.settings_button.pressed.emit()
	check(sounds.played == ["hover", "click"], "hover then click on a home button (%s)" % str(sounds.played))
	sounds.played.clear()
	app.settings_back_button.pressed.emit()
	check(sounds.played.has("back"), "Retour: back sound")
	app.show_page("settings")
	check(app.setting_fields.has("menu_volume") and app.setting_sliders.has("menu_volume"), "volume field and slider in Paramètres généraux")
	app.setting_fields.menu_volume.text = "0"
	app._autosave()
	check(settings.values.menu_volume == 0.0 and sounds.volume == 0.0, "volume 0 saved and applied")
	sounds.played.clear()
	app.settings_back_button.pressed.emit()
	check(sounds.played.is_empty(), "volume 0: silent")
	check(Settings.new(fixture + ".app").values.menu_volume == 0.0, "volume reloads")
	root.remove_child(app)
	app.queue_free()
	await process_frame
	for menu in Settings.FILES:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(legacy.file_path(menu)))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(settings.file_path(menu)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture + ".worlds"))
	print("RESULT: %d menu sound checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
