extends SceneTree
# 0.1.3.11 (#489) : les derniers réglages « Personnalisé » de Vidéo reviennent quand on choisit « Personnalisé », même après avoir fermé le jeu, sur PC et sur le Web ;
# jamais remplacés par une qualité toute faite, les réglages légers d'après un plantage ou une valeur abîmée.
const Settings = preload("res://scripts/menus/user_settings.gd")
const Essais = preload("res://tools/essais.gd")
var checks := 0
var failures := 0
var folder := ""

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func json(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}

func put(path: String, data: Dictionary) -> void:
	if Essais.dedans(path, folder):
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(JSON.stringify(data, "\t"))
		file.close()

# Ce que font les Paramètres : une qualité choisie, ou un réglage changé à la main.
func choose(settings: RefCounted, quality: String) -> bool:
	return settings.apply_texts(settings.values.merged({"quality": quality, "quality_chosen": true}, true))

func change(settings: RefCounted, changes: Dictionary) -> bool:
	return settings.apply_texts(settings.values.merged(changes, true))

func quality_of(settings: RefCounted) -> Dictionary:
	return Settings._quality_part(settings.values)

func _run() -> void:
	folder = Essais.du_test("qualite_personnalisee")
	_check_kept(Settings, "pc")
	# Le même code, comme s'il tournait dans un navigateur.
	var web := GDScript.new()
	web.source_code = FileAccess.get_file_as_string("res://scripts/menus/user_settings.gd").replace("OS.has_feature(\"web\")", "true")
	check(web.reload() == OK and web.choice_default("quality") == "performance", "the same code, as in a browser")
	_check_kept(web, "web")
	_check_web_75(web)
	_check_damaged()
	_check_light()
	await _check_menu()
	print("RESULT: %d custom quality checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _check_kept(script: GDScript, name: String) -> void:
	var path := folder.path_join(name + ".json")
	var settings: RefCounted = script.new(path)
	var first: String = settings.values.quality
	check(not settings.has_custom() and choose(settings, "custom") and settings.values.quality == first, name + ": none yet, choosing it changes nothing")
	check(settings.save_values() and not json(settings.file_path("video")).has(Settings.CUSTOM_KEY), name + ": nothing about it in the file")
	change(settings, {"view_distance": 11.0, "shadows": "far", "resolution_3d": 90.0, "fov": 80.0})
	var mine := quality_of(settings)
	check(settings.values.quality == "custom" and settings.has_custom(), name + ": three settings changed by hand")
	for quality: String in ["beauty", "ultra", "magnificent"]:
		choose(settings, quality)
	check(settings.values.quality == "magnificent" and settings.custom_quality == mine, name + ": other qualities, mine are kept")
	settings = script.new(path)
	check(settings.values.quality == "magnificent" and settings.custom_quality == mine, name + ": the game closed and opened again")
	change(settings, {"fov": 85.0})
	settings.save_values()
	check(choose(settings, "custom") and quality_of(settings) == mine and settings.values.quality == "custom" and settings.values.fov == 85.0, name + ": « Personnalisé » puts them back exactly, and nothing else")
	settings = script.new(path)
	check(quality_of(settings) == mine and settings.values.quality == "custom", name + ": still there after another opening")
	change(settings, {"shadows": "near"})
	choose(settings, first)
	choose(settings, "custom")
	check(settings.values.shadows == "near" and settings.values.view_distance == 11.0, name + ": changed again, the latest come back")
	# Un fichier d'avant la 0.1.3.11, déjà en « Personnalisé ».
	var data := json(settings.file_path("video"))
	data.erase(Settings.CUSTOM_KEY)
	put(settings.file_path("video"), data)
	settings = script.new(path)
	check(settings.has_custom(), name + ": an older file, already custom")
	choose(settings, first)
	choose(settings, "custom")
	check(settings.values.shadows == "near" and settings.values.view_distance == 11.0, name + ": they come back too")

# « Équilibré » à 75 %, réglé à la main dans un navigateur : ce n'est plus l'ancien préréglage de la 0.0.7.24.
func _check_web_75(web: GDScript) -> void:
	var path := folder.path_join("web75.json")
	var settings: RefCounted = web.new(path)
	choose(settings, "balanced")
	change(settings, {"resolution_3d": 75.0})
	settings = web.new(path)
	check(settings.values.quality == "custom" and settings.values.resolution_3d == 75.0, "web: Équilibré at 75 % by hand stays custom")

func _check_damaged() -> void:
	var path := folder.path_join("abime.json")
	var settings := Settings.new(path)
	change(settings, {"view_distance": 11.0, "shadows": "far"})
	choose(settings, "beauty")
	var video: String = settings.file_path("video")
	var good := json(video)
	for bad: Variant in [null, 3.0, "abc", [], {}, {"shadows": 4.0, "view_distance": "loin", "inconnu": true}]:
		var data := good.duplicate(true)
		data[Settings.CUSTOM_KEY] = bad
		put(video, data)
		var read := Settings.new(path)
		check(read.values.quality == "beauty" and not read.has_custom() and choose(read, "custom") and read.values.quality == "beauty", "damaged (%s): none, and nothing changes" % str(bad))
	var partly := good.duplicate(true)
	partly[Settings.CUSTOM_KEY].merge({"view_distance": 900.0, "shadows": "enormes", "grass_zones": "abc"}, true)
	put(video, partly)
	settings = Settings.new(path)
	choose(settings, "custom")
	check(settings.values.view_distance == Settings.SPECS.view_distance.max and settings.values.shadows == "far" and settings.values.grass_zones == 4.0 and settings.values.grass_density == "reduced", "partly damaged: a number stays in its range, an unknown choice replaces nothing")
	# Une valeur abîmée dans les réglages du moment fait passer la qualité à « Personnalisé » : ce n'est pas un choix du joueur.
	var spoiled := good.duplicate(true)
	spoiled.shadows = "zzz"
	put(video, spoiled)
	settings = Settings.new(path)
	check(settings.values.quality == "custom" and settings.custom_quality.view_distance == 11.0, "a damaged setting never replaces the kept ones")
	change(settings, {"fov": 77.0})
	check(json(video)[Settings.CUSTOM_KEY].view_distance == 11.0, "nor when something else is saved")

func _check_light() -> void:
	var path := folder.path_join("leger.json")
	var settings := Settings.new(path)
	change(settings, {"view_distance": 11.0, "shadows": "far"})
	var mine := quality_of(settings)
	choose(settings, "beauty")
	Settings.light = true
	var light := Settings.new(path)
	check(light.values.quality == "ultra" and light.custom_quality == mine, "after a crash: light settings, mine are kept")
	change(light, {"fov": 70.0})
	light.save_values()
	check(json(light.file_path("video")).quality == "beauty" and light.custom_quality == mine and json(light.file_path("video"))[Settings.CUSTOM_KEY].view_distance == 11.0, "the light quality is never saved as the player's")
	choose(light, "custom")
	check(quality_of(light) == mine and light.values.quality == "custom", "« Personnalisé » chosen there: mine")
	# Déjà en « Personnalisé » avant le plantage, et une partie abîmée : jamais une valeur légère à la place.
	light = Settings.new(path)
	check(light.values.quality == "ultra" and light.custom_quality == mine, "custom before the crash: mine again")
	light.custom_quality.erase("shadows")
	choose(light, "custom")
	Settings.light = false
	check(quality_of(Settings.new(path)) == mine, "a missing one: the player's own value, not the light one")

func _check_menu() -> void:
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = Settings.new(folder.path_join("menu.json"))
	app.catalog = load("res://scripts/world/world_catalog.gd").new(folder.path_join("mondes.json"))
	app._world_asked = true
	root.add_child(app)
	current_scene = app
	await process_frame
	app.show_page("settings")
	app.show_settings_section("video")
	await process_frame
	var button: Button = app.choice_buttons.quality.custom
	check(button.disabled and button.tooltip_text == app.NO_CUSTOM, "« Personnalisé » greyed, and why")
	app._choose("shadows", "far")
	check(not button.disabled and button.button_pressed and button.tooltip_text == app.CUSTOM_BACK, "a setting changed by hand: chosen")
	app._choose("quality", "ultra")
	check(not button.disabled and not button.button_pressed, "another quality: it can be chosen again")
	app._choose("quality", "custom")
	check(app.settings.values.shadows == "far" and app.choice_buttons.shadows.far.button_pressed and button.button_pressed, "chosen: the page shows my settings")
	var mine := quality_of(app.settings)
	app.reset_setting("quality")
	check(app.settings.values.quality == Settings.choice_default("quality") and app.settings.custom_quality == mine, "↻ on the quality: the default one, mine are kept")
	app._choose("quality", "custom")
	app.reset_category("Qualité")
	check(app.settings.values.quality == Settings.choice_default("quality") and app.settings.custom_quality == mine, "↻ on the whole category: the same")
	app.queue_free()
	await process_frame
