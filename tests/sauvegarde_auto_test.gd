extends SceneTree
# 0.1.4 (#197, #196) : par les vrais menus, dans une instance d'essai. Ce que chaque choix de sauvegarde automatique enregistre (menu Échap, panneau de commandes, autre
# fenêtre, temps écoulé, F1), et les trois boutons du menu Échap. Les sauvegardes elles-mêmes : quitter_sans_test.gd.
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const Store = preload("res://scripts/world/world_store.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Tree_ = preload("res://scripts/world/world_tree.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Saves = preload("res://scripts/world/session_saves.gd")
const TrashBin = preload("res://scripts/launcher/trash_bin.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const GONE := "1234567890"
var place := ""
var data := ""
var app: Control
var id := ""
var folder := ""
var checks := 0
var failures := 0
var _mark := 0.0

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var real := [Instances.common, Instances.root, Launcher.root]
	for part: Callable in [_choices, _buttons, _before_the_menu, _main_game]:
		print("--- %s (%d s)" % [part.get_method(), Time.get_ticks_msec() / 1000])
		await _fresh(part != _main_game)
		await part.call()
		app.queue_free()
		await process_frame
		await process_frame
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "the pointer is never taken")
	Essais.du_test("sauvegarde-auto")
	Instances.common = real[0]
	Instances.root = real[1]
	Launcher.root = real[2]
	print("RESULT: %d autosave checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# --- Outils ---

func _fresh(instance: bool) -> void:
	place = ProjectSettings.globalize_path(Essais.du_test("sauvegarde-auto"))
	Instances.common = place.path_join("Godot/app_userdata/OrbMeka")
	Instances.root = Instances.common.get_base_dir().path_join(Instances.FOLDER)
	Instances.here = ""
	Launcher.root = Instances.common.path_join("launcher")
	data = Instances.root.path_join("Essai") if instance else Instances.common
	if instance:
		_write(data.path_join(Folders.INSTANCE), JSON.stringify({"nom": "Essai", "version": "0.1.4", "rangement": 1}))
	app = load("res://scenes/main.tscn").instantiate()
	app.settings = load("res://scripts/menus/user_settings.gd").new(place.path_join("reglages.json"))
	app.catalog = Tree_.new(data.path_join(Folders.LIST)) if instance else Catalog.new(data.path_join(Folders.LIST))
	var item: Dictionary = app.catalog.create_world("Lac", "42", Catalog.MODE_DEFAULT, false, Generation.defaults())
	id = item.id
	folder = app.catalog.world_folder(id)
	# Les sauvegardes de partie de ce monde, et celles d'un monde qui n'est plus là.
	for each: String in [id, GONE]:
		_write(data.path_join(Saves.FOLDER).path_join(each).path_join("1").path_join(Saves.NOTE), "{}")
	root.add_child(app)
	current_scene = app
	await process_frame
	await process_frame
	var there := Array(DirAccess.get_directories_at(data.path_join(Saves.FOLDER)))
	check(there == [id] if instance else there.size() == 2, "at the start: only the saves of a world that left go away, and nothing is touched in the old organisation (%d there)" % there.size())
	if not instance:
		Store.delete_folder(data.path_join(Saves.FOLDER))

func _write(path: String, text: String) -> void:
	if not Essais.dedans(path, place):
		return
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func _open(mode: String) -> void:
	app.settings.values.autosave = mode
	app.open_world(id)
	app.active_world.set_process(false)
	await process_frame

# Quelque chose de nouveau à enregistrer ; puis : est-ce sur le disque ?
func _change() -> void:
	_mark += 1.0
	app.active_world.day_time = 600.0 + _mark

func _hour() -> float:
	return float(Folders.read(folder.path_join("joueur.json")).get("heure", -1.0))

func _written() -> bool:
	return _hour() == 600.0 + _mark

func _files(at: String, inside := "") -> Dictionary:
	var result := {}
	for name in DirAccess.get_files_at(at.path_join(inside)):
		result[inside.path_join(name)] = FileAccess.get_file_as_bytes(at.path_join(inside).path_join(name))
	for name in DirAccess.get_directories_at(at.path_join(inside)):
		result.merge(_files(at, inside.path_join(name)))
	return result

func _kinds() -> Array:
	app.active_world.saves.settle()
	return app.active_world.saves.saves.map(func(each: Dictionary) -> String: return each.genre)

func _until_page(page: String) -> void:
	for turn in range(600):
		if app.page == page:
			return
		await process_frame

# --- Les parties ---

func _choices() -> void:
	# [ouvrir le menu Échap, le panneau de commandes → Informations, une autre fenêtre, le temps écoulé]
	var wanted := {"on": [true, true, true, true], "no_pause": [false, false, true, true], "off": [false, false, false, false]}
	for mode: String in wanted:
		await _open(mode)
		var world: Node3D = app.active_world
		check(world.autosave_mode == mode and _kinds() == [Saves.OPENING], "« %s »: the opening save is there" % mode)
		var got := []
		_change()
		app.pause_game()
		got.append(_written())
		check(app.page == "pause" and app.pause_saves.last_label.text == ("Dernière sauvegarde : " + Saves.ago(world.saved_instant) if wanted[mode][0] else "Pas encore sauvegardé dans cette partie"), "« %s »: the menu says: %s" % [mode, app.pause_saves.last_label.text])
		app.resume_game()
		_change()
		app.open_commands()
		app.open_from_commands("world_info")
		got.append(_written())
		app.show_page("pause")
		app.resume_game()
		_change()
		app._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		got.append(_written())
		if app.page != "playing":
			app.resume_game()
		_change()
		world.autosave_time = world.autosave_seconds() + world.FALL_SAVE_WAIT + 1.0
		world._point_time = world.autosave_time
		_kinds()
		var due: bool = world._save_due(0.016)
		if due:
			world.save_now(world._due_kind())
		got.append(due and _written())
		check(got == wanted[mode], "« %s »: menu, commands, other window, time: %s" % [mode, got])
		var kinds := _kinds()
		check(kinds == ([Saves.OPENING] if mode == "off" else [Saves.OPENING, Saves.PASSING, Saves.AUTO]), "« %s »: the saves one can go back to: %s" % [mode, kinds])
		# Le Web : un changement s'enregistre toujours, sans être une sauvegarde où revenir.
		_change()
		world.web_save_test = true
		world.inventory_unsaved = true
		world._save_due(0.3)
		check(world._save_due(0.3), "« %s », on the Web: a change is always saved" % mode)
		world.save_now(world._due_kind())
		check(_written() and _kinds() == kinds, "« %s », on the Web: without one more save to go back to" % mode)
		world.web_save_test = false
		# F1 : toujours enregistré.
		_change()
		app.return_to_worlds()
		check(_written() and app.page == "worlds", "« %s »: F1 always saves, and leads to the worlds" % mode)
		await process_frame

func _buttons() -> void:
	await _open("off")
	var opening := _files(folder)
	_change()
	app.pause_game()
	var menu: Node = app.pause_saves
	menu.save_button.pressed.emit()
	check(_written() and _kinds() == [Saves.OPENING, Saves.ASKED] and menu.last_label.text == "Dernière sauvegarde : " + Saves.ago(app.active_world.saved_instant), "« Sauvegarder »: saved, and said: " + menu.last_label.text)
	check(app.page == "pause" and is_instance_valid(app.active_world), "one stays in the menu")
	var first := _files(folder)
	var hour := _hour()
	_change()
	menu.save_button.pressed.emit()
	_kinds()
	var second := _files(folder)
	_change()
	# Le monde change encore, puis la page ; annuler ne fait rien.
	menu.leave_button.pressed.emit()
	check(app.page == "quit_unsaved" and menu.rows.visible and menu.rows.get_child_count() == 3 and not menu.note.visible, "« Quitter sans sauvegarder »: three saves to choose from, the last one chosen: " + menu.message.text)
	check(root.gui_get_focus_owner() == menu.cancel_button, "« Annuler » has the focus")
	menu.rows.get_child(1).pressed.emit()
	check(menu.note.visible and menu.note.text.begins_with("1 sauvegarde supprimée.") and menu.chosen.genre == Saves.ASKED, "the one before: what goes is said: " + menu.note.text)
	menu.rows.get_child(2).pressed.emit()
	check(menu.note.text.begins_with("2 sauvegardes supprimées.") and menu.chosen.genre == Saves.OPENING, "the opening: " + menu.message.text)
	app._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	app.active_world.autosave_mode = "on"
	app.active_world.autosave_time = 99999.0
	app.active_world._point_time = 99999.0
	check(not app.active_world._save_due(0.1), "no autosave while one chooses, even if the game goes on behind")
	app._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(_files(folder) == second, "nothing is written meanwhile")
	app._cancel_page()
	check(app.page == "pause" and _files(folder) == second and not app.active_world.saves_wait, "Escape: back to the menu, nothing changed")
	menu.leave_button.pressed.emit()
	menu.rows.get_child(1).pressed.emit()
	menu.confirm_button.pressed.emit()
	check(not is_instance_valid(app.active_world) and app.page == "quit_unsaved" and not menu.confirm_button.visible, "the world is closed first: " + menu.message.text)
	app._cancel_page()
	check(app.page == "quit_unsaved", "Escape does nothing while it goes back")
	await _until_page("home")
	check(app.page == "home" and _files(folder) == first, "then the home page, and the world is as it was at the first save")
	check(DirAccess.get_directories_at(TrashBin.game_folder()).size() == 1, "the newer save is in the bin")
	check(app.catalog.worlds.size() == 1 and app.catalog.find_world(id).get("name") == "Lac", "the list knows it")
	# Rouvert : à la bonne heure, une seule sauvegarde. Puis « Quitter sans sauvegarder » sans rien avoir enregistré : pas de liste.
	await _open("off")
	check(app.active_world.day_time == hour and _kinds() == [Saves.OPENING], "opened again, at that very time: %s" % app.active_world.day_time)
	_change()
	app.pause_game()
	menu.leave_button.pressed.emit()
	check(not menu.rows.visible and not menu.back_to.visible and not menu.note.visible and menu.message.text.contains("toute cette partie"), "only the opening: no list, only what is lost: " + menu.message.text)
	menu.confirm_button.pressed.emit()
	await _until_page("home")
	check(_files(folder) == first and app.page == "home" and DirAccess.get_directories_at(TrashBin.game_folder()).size() == 1, "nothing was saved, nothing more in the bin")
	# « Sauvegarder et quitter ».
	await _open("off")
	_change()
	app.pause_game()
	menu.save_leave_button.pressed.emit()
	check(_written() and app.page == "home" and not is_instance_valid(app.active_world), "« Sauvegarder et quitter »: saved, back home")
	await process_frame
	check(opening.has("monde.json") and app.catalog.worlds.size() == 1, "still one world")

# Réglé sur « Oui » : ouvrir le menu enregistre, et « Quitter sans sauvegarder » annule vraiment (choix de l'utilisateur) ; « Oui, sauf dans le menu Échap ».
func _before_the_menu() -> void:
	await _open("on")
	var menu: Node = app.pause_saves
	var world: Node3D = app.active_world
	world.played = 600.0
	_change()
	world.save_now(Saves.AUTO)
	_kinds()
	var before := _files(folder)
	world.played = 850.0
	_change()
	app.pause_game()
	check(_written() and _kinds() == [Saves.OPENING, Saves.AUTO, Saves.PASSING], "the menu saves, as chosen")
	app._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	world._process(5.0)
	check(_kinds() == [Saves.OPENING, Saves.AUTO, Saves.PASSING] and world.played == 850.0, "another window meanwhile: no more of them; the time in the menu is not play")
	menu.leave_button.pressed.emit()
	check(menu.chosen.genre == Saves.AUTO and menu.rows.get_child(1).button_pressed and menu.message.text == "Tu perds 4 min de jeu, depuis %s." % Saves.hour(menu.chosen), "the one before the menu is chosen, and what is lost is said: " + menu.message.text)
	check(menu.rows.get_child(0).text.ends_with("en ouvrant ce menu"), "the menu's own comes first: " + menu.rows.get_child(0).text)
	menu.rows.get_child(0).pressed.emit()
	check(menu.message.text == "Tu ne perds rien de ce que tu as joué." and not menu.note.visible, "one click to lose nothing: " + menu.message.text)
	menu.cancel_button.pressed.emit()
	menu.save_button.pressed.emit()
	menu.leave_button.pressed.emit()
	check(menu.chosen.genre == Saves.ASKED and menu.message.text == "Tu ne perds rien de ce que tu as joué.", "saved in this menu by the player: that one")
	var asked: Dictionary = menu.chosen
	menu.cancel_button.pressed.emit()
	app._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(_kinds().back() == Saves.PASSING and world.saves.thrown(asked).is_empty(), "another window after it: the very same world, nothing for the bin")
	# Reprendre, jouer 40 s, Échap : celle d'avant est encore là.
	app.resume_game()
	world.played = 890.0
	_change()
	app.pause_game()
	menu.leave_button.pressed.emit()
	check(menu.chosen.genre == Saves.PASSING and not world.saves.by_menu(menu.chosen) and menu.message.text.begins_with("Tu perds moins d'une minute de jeu"), "40 s later: " + menu.message.text)
	menu.cancel_button.pressed.emit()
	app.resume_game()
	world.played = 920.0
	_change()
	app.pause_game()
	menu.leave_button.pressed.emit()
	check(menu.chosen.genre == Saves.PASSING and not world.saves.by_menu(menu.chosen) and menu.message.text.begins_with("Tu perds moins d'une minute de jeu"), "and again: the one of the menu before: " + menu.message.text)
	for index in range(menu.rows.get_child_count()):
		if world.saves.saves[-1 - index].genre == Saves.AUTO:
			menu.rows.get_child(index).pressed.emit()
	check(menu.message.text.begins_with("Tu perds 5 min de jeu"), "further back: " + menu.message.text)
	menu.confirm_button.pressed.emit()
	await _until_page("home")
	check(_files(folder) == before, "it is really undone")
	# « Oui, sauf dans le menu Échap » : la dernière, d'office ; une autre fenêtre pendant le menu n'y change rien.
	await _open("no_pause")
	world = app.active_world
	world.played = 100.0
	_change()
	world.save_now(Saves.AUTO)
	world.played = 220.0
	_change()
	app.pause_game()
	menu.leave_button.pressed.emit()
	check(menu.rows.get_child_count() == 2 and menu.chosen.genre == Saves.AUTO and menu.rows.get_child(0).button_pressed and menu.message.text.begins_with("Tu perds 2 min de jeu"), "« no_pause »: the last one: " + menu.message.text)
	menu.cancel_button.pressed.emit()
	app._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	menu.leave_button.pressed.emit()
	check(menu.rows.get_child_count() == 3 and menu.chosen.genre == Saves.AUTO and menu.message.text.begins_with("Tu perds 2 min de jeu"), "« no_pause », another window meanwhile: the same one: " + menu.message.text)
	menu.cancel_button.pressed.emit()
	app.return_to_worlds()
	await process_frame

# Les mondes du dossier OrbMeka : pas de sauvegardes de la partie, jamais un dossier de plus chez lui ; on revient à ce qui est enregistré.
func _main_game() -> void:
	await _open("off")
	check(app.active_world.saves == null, "no saves of the game in the old organisation")
	_change()
	app.pause_game()
	app.pause_saves.save_button.pressed.emit()
	var saved := _files(folder)
	check(_written(), "saved")
	_change()
	app.pause_saves.leave_button.pressed.emit()
	check(app.page == "quit_unsaved" and not app.pause_saves.rows.visible and not app.pause_saves.confirm_button.disabled, "no list: " + app.pause_saves.message.text + " " + app.pause_saves.note.text)
	app.pause_saves.confirm_button.pressed.emit()
	check(app.page == "home" and _files(folder) == saved, "back to what was saved")
	check(not DirAccess.dir_exists_absolute(data.path_join(Saves.FOLDER)), "no new folder there")
	await process_frame
