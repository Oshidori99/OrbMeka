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
# Un vrai deuxième programme, qui se ferme pour de bon : … -- --ferme chargement
const CLOSES := "--ferme"
var name_ := "sauvegarde-auto"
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
	var args := OS.get_cmdline_user_args()
	if CLOSES in args:
		await _really_close(args[1])
		return
	var real := [Instances.common, Instances.root, Launcher.root]
	for part: Callable in [_choices, _buttons, _before_the_menu, _moved, _big_world, _closed, _main_game]:
		if not args.is_empty() and not part.get_method() in args:
			continue
		print("--- %s (%d s)" % [part.get_method(), Time.get_ticks_msec() / 1000])
		await _fresh(part != _main_game)
		await part.call()
		app.queue_free()
		await process_frame
		await process_frame
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "the pointer is never taken")
	Essais.du_test(name_)
	Instances.common = real[0]
	Instances.root = real[1]
	Launcher.root = real[2]
	print("RESULT: %d autosave checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# --- Outils ---

func _fresh(instance: bool) -> void:
	place = ProjectSettings.globalize_path(Essais.du_test(name_))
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

# La première ouverture d'un gros monde : l'écran de chargement attend la copie sans se figer, sur PC (dans un fil) comme sur le Web (par petits bouts).
func _big_world() -> void:
	for web: bool in [false, true]:
		Store.delete_folder(data.path_join(Saves.FOLDER))
		_many("w" if web else "v", 3000)
		var files: int = Saves.files_of(folder).size()
		Saves.as_web = web
		app.open_world_loading(id)
		var saves: RefCounted = app.loading_saves
		var waits := 0
		var longest := 0
		var slow := 0
		var bar := -1.0
		var from := 0.0
		var jump := 0.0
		var goes_on := true
		# Une copie courte après une longue graine : la barre avance d'autant moins.
		var least := 5.0
		var opened := Time.get_ticks_usec()
		var copied := 0
		var at := opened
		while not app.loading_id.is_empty():
			var waited: bool = app.loading_ready and saves.busy()
			await process_frame
			var now := Time.get_ticks_usec()
			if waited and not app.loading_id.is_empty():
				waits += 1
				copied += now - at
				longest = maxi(longest, now - at)
				slow += int(now - at > 50000)
				goes_on = goes_on and app.loading_bar.value >= bar
				if bar < 0.0:
					from = app.loading_bar.value
				else:
					jump = maxf(jump, app.loading_bar.value - bar)
				bar = app.loading_bar.value
				least = minf(5.0, 15.0 * copied / (now - opened))
			at = now
		print("MESURE : %s, %d fichiers : %d images en attendant la copie, la plus longue %.1f ms ; la barre va de %.1f à %.1f, %.1f au plus d'un coup" % ["façon Web" if web else "PC", files, waits, longest / 1000.0, from, bar, jump])
		# Un disque très rapide peut avoir fini avant la graine.
		# 0.1.4.1 (#408) : la copie n'a plus une part fixe de la barre (avant : de 70 à 80) : elle avance vraiment, sans recul ni saut, et garde de la place pour la suite.
		check((waits > 3 and goes_on and bar - from > least and jump <= 5.0 and bar < 99.0) or (not web and OS.get_environment("GITHUB_ACTIONS") == "true"), "the loading screen goes on meanwhile (%d frames, bar from %.1f to %.1f, at most %.1f at once)" % [waits, from, bar, jump])
		# Une machine partagée peut s'arrêter toute seule : jugé sur ce PC seulement.
		# Façon Web, les copies se font ici sur le disque du PC : un antivirus retient parfois un fichier 30 ms ; dans un vrai navigateur, tout est en mémoire.
		check(slow <= (waits / 50 if web else 0) or OS.get_environment("GITHUB_ACTIONS") == "true", "no frame longer than 50 ms (%d of %d, %.1f at most)" % [slow, waits, longest / 1000.0])
		check(is_instance_valid(app.active_world) and app.active_world.saves == saves and not saves.failed and saves.saves.size() == 1 and saves.saves[0].fichiers.size() == files, "then it opens, with the whole save of the opening")
		Saves.as_web = false
		app.finish_loading()
		app.return_to_worlds()
		await process_frame
	# Elle rate : le monde s'ouvre quand même.
	Store.delete_folder(data.path_join(Saves.FOLDER))
	var kept := Saves.spare
	Saves.spare = 1 << 60
	app.open_world_loading(id)
	var start := Time.get_ticks_msec()
	while not is_instance_valid(app.active_world) and Time.get_ticks_msec() - start < 30000:
		await process_frame
	check(is_instance_valid(app.active_world) and app.active_world.saves.failed, "it fails: the world opens as usual")
	Saves.spare = kept
	app.finish_loading()
	app.return_to_worlds()
	await process_frame

# Le dossier du monde bougé dans l'explorateur pendant la partie, avec des copies faites par le joueur : la partie suit le sien, et n'écrit jamais dans une copie.
func _moved() -> void:
	await _open("off")
	var world: Node3D = app.active_world
	var worlds := data.path_join("mondes")
	_change()
	check(world.save_now(Saves.ASKED), "saved")
	_kinds()
	var older := worlds.path_join("Archives/Lac")
	_copy_tree(folder, older)
	var kept := _files(older)
	_change()
	check(world.save_now(Saves.ASKED) and _files(older) == kept, "a copy beside: the game goes on in its own folder")
	_kinds()
	# Bougé, et une copie d'avant ailleurs : le sien se reconnaît.
	var away := worlds.path_join("Ailleurs/Étang")
	DirAccess.make_dir_recursive_absolute(away.get_base_dir())
	DirAccess.rename_absolute(folder, away)
	_change()
	check(world.save_now(Saves.ASKED) and world.save_folder == away and _files(older) == kept, "moved: followed, the older copy did not change: " + world.save_folder.get_file())
	_kinds()
	check(world.saves.folder == away and world.saves.doubt(app.worlds_index(), world.saves.saves[0]).is_empty(), "and it can still go back")
	# Deux dossiers pareils, aucun à sa place : rien ne s'écrit, et c'est dit.
	var same := [worlds.path_join("Un"), worlds.path_join("Deux")]
	_copy_tree(away, same[0])
	DirAccess.rename_absolute(away, same[1])
	kept = _files(same[0])
	_change()
	check(not world.save_now(Saves.ASKED) and world.save_error.contains("Deux dossiers") and _files(same[0]) == kept and _files(same[1]) == kept and not DirAccess.dir_exists_absolute(away), "moved and copied alike: nothing is written: " + world.save_error)
	# Le sien sorti de « mondes » : jamais la copie d'avant à sa place.
	Store.delete_folder(same[0])
	DirAccess.rename_absolute(same[1], place.path_join("dehors"))
	kept = _files(older)
	check(not world.save_now(Saves.ASKED) and world.save_error.contains("introuvable") and _files(older) == kept, "taken out of the worlds folder: the older copy is not used instead")
	DirAccess.rename_absolute(place.path_join("dehors"), away)
	check(world.save_now(Saves.ASKED) and float(Folders.read(away.path_join("joueur.json")).get("heure", -1.0)) == 600.0 + _mark, "put back: saved")
	app.return_to_worlds()
	await process_frame

func _copy_tree(from: String, to: String) -> void:
	for file: String in _files(from):
		if Essais.dedans(to.path_join(file), place):
			DirAccess.make_dir_recursive_absolute(to.path_join(file).get_base_dir())
			DirAccess.copy_absolute(from.path_join(file), to.path_join(file))

# --- Fermer le jeu pendant une copie ---

# Assez de fichiers pour que rien ne soit fini à l'image suivante.
func _many(words: String, count := 400) -> void:
	for index in range(count):
		_write(folder.path_join("copie/fichier_%d.txt" % index), words.repeat(4000) + str(index))

# « Un instant… » : le monde revient à son ouverture, et rien n'est encore fini.
func _going_back() -> Dictionary:
	_many("x")
	var opening := _files(folder)
	await _open("off")
	app.active_world.saves.settle()
	_many("y")
	app.pause_game()
	app.pause_saves.save_button.pressed.emit()
	app.pause_saves.leave_button.pressed.emit()
	app.pause_saves._choose(app.active_world.saves.saves[0])
	app.pause_saves.confirm_button.pressed.emit()
	return opening

func _closed() -> void:
	var leaving: Node = app.leaving
	check(leaving != null, "the game closes by itself here")
	if leaving == null:
		return
	var closed := [0]
	leaving.close = func() -> void: closed[0] += 1
	leaving.from_godot = true
	# La croix pendant « Un instant… » : le retour finit, puis le jeu se ferme.
	var opening := await _going_back()
	# Comme ouvert par un raccourci d'une autre instance.
	Instances.going = {"back": place.path_join("ailleurs")}
	leaving.begin()
	check(app.pause_saves.working != null and closed[0] == 0 and leaving.on, "the cross while it goes back: the game waits")
	for turn in range(3000):
		if closed[0] > 0:
			break
		await process_frame
	var now := _files(folder)
	# monde.json : la liste y a noté les animaux de cette version, en l'ouvrant.
	for each: Dictionary in [now, opening]:
		each.erase("monde.json")
	check(closed[0] == 1 and app.pause_saves.working == null and now == opening and not opening.is_empty(), "the world is as asked, then the game closes")
	check(not app.passing and app.page == "home", "and it does not go to another instance")
	Instances.going = {}
	leaving.on = false
	leaving._back_to_game()
	leaving.set_process(true)
	leaving.questions.close()
	AudioServer.set_bus_mute(0, false)
	await process_frame
	# Le retour rate : le jeu ne se ferme pas sans le dire.
	await _going_back()
	var last := _files(folder)
	Store.delete_folder(TrashBin.game_folder())
	_write(TrashBin.game_folder(), "plein")
	leaving.begin()
	for turn in range(3000):
		if not leaving.on:
			break
		await process_frame
	check(closed[0] == 1 and leaving.questions.visible and leaving.questions.text.text.contains(app.pause_saves.went_wrong) and not app.pause_saves.went_wrong.is_empty() and _files(folder) == last, "it fails: the window comes back and says it, the world is whole: " + leaving.questions.text.text)
	leaving.questions.close()
	DirAccess.remove_absolute(TrashBin.game_folder())
	# Le monde bougé dans l'explorateur, une copie d'avant à sa place : dit tant qu'il est ouvert ; remis à sa place, il revient. Une copie ailleurs ne gêne pas.
	_many("x", 5)
	await _open("off")
	_change()
	app.pause_game()
	app.pause_saves.save_button.pressed.emit()
	app.pause_saves.leave_button.pressed.emit()
	app.pause_saves._choose(app.active_world.saves.saves[0])
	var away := data.path_join("mondes/Archives/Lac")
	DirAccess.make_dir_recursive_absolute(away.get_base_dir())
	DirAccess.rename_absolute(folder, away)
	_write(folder.path_join("monde.json"), FileAccess.get_file_as_string(away.path_join("monde.json")))
	app.pause_saves.confirm_button.pressed.emit()
	check(is_instance_valid(app.active_world) and app.page == "quit_unsaved" and app.pause_saves.message.text == Saves.NOT_MINE, "an older copy in its place: said, and the world stays open: " + app.pause_saves.message.text)
	DirAccess.rename_absolute(folder, data.path_join("mondes/Copie"))
	DirAccess.rename_absolute(away, folder)
	app.pause_saves.confirm_button.pressed.emit()
	await _until_page("home")
	check(app.page == "home" and not _written() and DirAccess.get_files_at(data.path_join("mondes/Copie")).size() > 0, "put back: it goes back, the copy beside stays")
	# Une sauvegarde abîmée pendant la partie : la page s'ouvre tout de suite, puis elle s'en va, et c'est dit ; les autres marchent.
	await _open("off")
	var before := _files(folder)
	for turn in range(2):
		_change()
		app.pause_game()
		app.pause_saves.save_button.pressed.emit()
		app.resume_game()
	_kinds()
	var saves: RefCounted = app.active_world.saves
	_write(saves.root.path_join(Saves.CONTENTS).path_join(saves.saves[1].fichiers["joueur.json"][0]), "abîmé")
	app.pause_game()
	app.pause_saves.leave_button.pressed.emit()
	check(app.page == "quit_unsaved" and app.pause_saves.rows.get_child_count() == 3, "the page opens at once")
	for turn in range(600):
		if app.pause_saves.rows.get_child_count() == 2:
			break
		await process_frame
	check(app.pause_saves.rows.get_child_count() == 2 and app.pause_saves.message.text.begins_with("Une sauvegarde abîmée a été enlevée."), "the damaged one leaves the list, and it is said: " + app.pause_saves.message.text)
	app.pause_saves.rows.get_child(1).pressed.emit()
	app.pause_saves.confirm_button.pressed.emit()
	await _until_page("home")
	check(app.page == "home" and _files(folder).get("joueur.json") == before.get("joueur.json"), "the others still work")
	# Pendant l'écran de chargement : plus aucune copie en route une fois le jeu fermé, ni quand ces menus s'en vont.
	_many("z")
	app._open_saves(id)
	var first: RefCounted = app.loading_saves
	app._open_saves(id)
	check(not first.busy(), "another world opens instead: the first copy is over")
	first = app.loading_saves
	leaving._finish()
	check(closed[0] == 2 and not first.busy() and app.loading_saves == null, "closed while loading: no copy is left running")
	leaving.on = false
	app._open_saves(id)
	first = app.loading_saves
	root.remove_child(app)
	check(not first.busy(), "the menus leave: none either")
	root.add_child(app)
	# Et pour de vrai : le programme s'arrête sans planter.
	for how: String in ["chargement", "retour"]:
		var said := []
		var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/sauvegarde_auto_test.gd", "--", CLOSES, how], said, true)
		check(code == 0 and str(said).contains("en route : true"), "a true program closed meanwhile (%s) ends well: %d" % [how, code])
	Essais.du_test(name_ + "-ferme")

func _really_close(how: String) -> void:
	name_ = "sauvegarde-auto-ferme"
	await _fresh(true)
	app.leaving.from_godot = true
	if how == "retour":
		await _going_back()
		print("en route : ", app.pause_saves.working != null)
	else:
		_many("x", 2000)
		app.open_world_loading(id)
		# Une machine rapide a déjà tout copié : la copie repart, pour fermer pendant qu'elle se fait.
		app._open_saves(id)
		print("en route : ", app.loading_saves != null and app.loading_saves.busy())
	app.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)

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
