extends SceneTree
# 0.1.2.2 (#420, #427) : trois bugs des menus. « Passer en Performance » garde tous les autres réglages, et les attributs du monde ;
# Web (imité avec app.on_web) : la souris libérée par un écran du jeu, dont le cadeau d'un animal, n'ouvre pas la pause ; l'onglet
# quitté enregistre la partie, une seule fois.
const Settings = preload("res://scripts/menus/user_settings.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Essais = preload("res://tools/essais.gd")
var checks := 0
var failures := 0
var app: Control
var settings: RefCounted

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

# Réglages (hors qualité d'affichage) différents de « before ».
func changed(before: Dictionary, now: Dictionary) -> Array:
	return before.keys().filter(func(key: String) -> bool: return key != "quality" and not key in Settings.QUALITY_KEYS and now[key] != before[key])

# La souris était prise, elle ne l'est plus : ce que le Web prend pour Échap. Vrai si la pause s'est ouverte.
func pause_opens() -> bool:
	app.was_captured = true
	app._watch_capture()
	return app.page == "pause"

func _run() -> void:
	var name := "reglages-gardes-%d" % OS.get_process_id()
	var folder := Essais.dossier(name)
	var path := folder.path_join("reglages.json")
	settings = Settings.new(path)
	settings.values.merge({"mouse_sensitivity": 150.0, "fov": 90.0, "scroll_speed": 200.0, "show_coords": "off", "character": "fox", "walk_forward": 9.0}, true)
	settings.save_values()
	settings = Settings.new(path)
	app = load("res://scenes/main.tscn").instantiate()
	app.settings = settings
	app.catalog = Catalog.new(folder.path_join("mondes.json"))
	app._world_asked = true
	var first: String = app.catalog.create_world("Un", "8", Catalog.MODE_DEVELOPER).id
	var second: String = app.catalog.create_world("Deux", "8", Catalog.MODE_DEVELOPER).id
	app.catalog.set_attributes(first, {"walk_forward": 7.0, "jump_height": 2.5})
	app.catalog.set_attributes(second, {"walk_forward": 4.0})
	root.add_child(app)
	current_scene = app
	await process_frame

	# 1. Réglages gardés (#420). Paramètres jamais ouverts.
	var before: Dictionary = settings.values.duplicate()
	app.open_world(first)
	await process_frame
	app.quality_hint.choose(true)
	check(settings.values.quality == "performance", "hint accepted: Performance")
	var lost := changed(before, Settings.new(path).values)
	check(lost.is_empty(), "Settings never opened: every other setting kept (lost: %s)" % [lost])
	var kept: Dictionary = app.catalog.find_world(first).attributes
	check(kept.size() == 2 and kept.get("walk_forward") == 7.0 and kept.get("jump_height") == 2.5 and app.active_world.player.walk_forward == 7.0, "the open world keeps its attributes (%s)" % [kept])
	# ↑ ↓ en jeu écrit dans les champs ; le monde suivant n'en hérite pas.
	app.active_world.player.walk_forward = 8.0
	app._on_player_speeds()
	app.return_to_worlds()
	check(changed(before, settings.values).is_empty(), "out of the world: the player's own values again")
	app._choose("quality", "balanced")
	check(changed(before, Settings.new(path).values).is_empty(), "the fields of the world left behind change nothing")
	# Paramètres ouverts à l'accueil, puis un monde : les champs montrent encore les attributs de l'accueil.
	app.show_page("settings")
	app.show_page("home")
	app.open_world(second)
	await process_frame
	app.quality_hint.choose(true)
	kept = app.catalog.find_world(second).attributes
	check(kept.size() == 1 and kept.get("walk_forward") == 4.0, "Settings opened before the world: its attributes kept (%s)" % [kept])
	# Rétablir un réglage ou une catégorie : le reste ne bouge pas.
	app.return_to_worlds()
	app.reset_setting("fov")
	lost = changed(before, Settings.new(path).values)
	check(lost == ["fov"], "↻ on one setting: only this one (%s)" % [lost])
	# Ce que le joueur écrit compte toujours ; une saisie refusée, laissée en quittant, ne bloque plus rien.
	app.show_page("settings")
	app.setting_fields.fov.text = "85"
	app.setting_fields.fov.text_changed.emit("85")
	check(settings.values.fov == 85.0, "a typed value is saved")
	app.setting_fields.fov.text = ""
	app.setting_fields.fov.text_changed.emit("")
	check(settings.values.fov == Settings.default_of("fov"), "an emptied field: the default, as before")
	app.setting_fields.fov.text = "abc"
	app.setting_fields.fov.text_changed.emit("abc")
	app.show_page("home")
	app._choose("quality", "beauty")
	check(settings.values.quality == "beauty" and settings.values.mouse_sensitivity == 150.0, "a refused text left behind blocks nothing")

	# 2. Souris libérée par le jeu, sur le Web (#420).
	app.open_world(first)
	await process_frame
	app.on_web = true
	var world: Node3D = app.active_world
	world.open_gift()
	check(world.gift_open and not pause_opens(), "Web: an animal's gift does not open the pause")
	if app.page == "pause":
		app.resume_game()
	world.close_gift()
	for screen: Array in [["open_inventory", "close_inventory"], ["open_crafting", "close_crafting"], ["open_notebook", "close_notebook"], ["toggle_map", "close_map"]]:
		world.call(screen[0])
		check(not pause_opens(), "Web: %s does not open the pause" % screen[0])
		world.call(screen[1])
	app.quality_hint.shown = false
	settings.quality_hint_done = false
	check(app.quality_hint.decide(5.0) and not pause_opens() and not app.click_hint.visible, "Web: the quality hint does not open the pause")
	# Échap y répond « Garder », sans ouvrir la pause.
	for down in [true, false]:
		var escape := InputEventKey.new()
		escape.keycode = KEY_ESCAPE
		escape.physical_keycode = KEY_ESCAPE
		escape.pressed = down
		root.push_input(escape)
	check(not app.quality_hint.visible and app.page == "playing" and not paused, "Escape on the quality hint: kept, the game goes on, no pause")
	check(app.page == "playing" and pause_opens(), "Web: mouse freed by the player (Échap): the pause opens")
	app.resume_game()

	# 3. Onglet quitté, sur le Web (#427).
	var file: String = world.save_folder.path_join(world.Store.PLAYER_FILE)
	await process_frame
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	app.on_web = false
	app.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check(not FileAccess.file_exists(file), "on PC: this event saves nothing (APPLICATION_FOCUS_OUT does)")
	app.on_web = true
	app.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check(FileAccess.file_exists(file), "Web: leaving the tab saves the game")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	app.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check(not FileAccess.file_exists(file), "nothing played since: not saved a second time")
	world.save_error = "disque plein"
	app.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check(FileAccess.file_exists(file) and world.save_error.is_empty(), "the last save had failed: tried again")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	await process_frame
	await process_frame
	app.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check(FileAccess.file_exists(file), "played again: saved again")

	app.on_web = false
	app.return_to_worlds()
	root.remove_child(app)
	app.queue_free()
	await process_frame
	Essais.effacer(name)
	print("RESULT: %d kept settings checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
