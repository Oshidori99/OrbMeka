extends SceneTree
# 0.1.3.4 (#441) : « Mes mondes » dans une instance : de vrais dossiers (chemin, créer, ranger, propriétés, suppression refusée), l'ouverture d'un monde
# protégé, la copie qu'on joue à sa place, les mondes bloqués, l'explorateur ; et le jeu principal, exactement comme avant. Tout dans un dossier d'essai.
const Essais = preload("res://tools/essais.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Shelves = preload("res://scripts/world/world_shelves.gd")
const Copies = preload("res://scripts/world/world_copies.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
var checks := 0
var failures := 0
var app: Control
var trial := ""
var trial_name := "dossiers-menu-test-%d" % OS.get_process_id()
var here := Catalog.WorldMetadata.game_version()

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func write(path: String, words: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(words)
	file.close()

func set_version(folder: String, version: String) -> void:
	Catalog.WorldMetadata.write_stats(folder, {"version_creation": version, "version_monde": version, "version_ouverture": version, "derniere_ouverture": "2026-12-24T18:05:00", "ouvertures": 2, "temps_de_jeu": 60.0})

# {chemin: empreinte} de tous les fichiers d'un dossier.
func file_prints(folder: String, inside := "", result := {}) -> Dictionary:
	for name in DirAccess.get_files_at(folder.path_join(inside)):
		result[inside.path_join(name)] = FileAccess.get_md5(folder.path_join(inside).path_join(name))
	for name in DirAccess.get_directories_at(folder.path_join(inside)):
		file_prints(folder, inside.path_join(name), result)
	return result

func start(catalog: RefCounted, settings: String) -> void:
	app = load("res://scenes/main.tscn").instantiate()
	app.settings = load("res://scripts/menus/user_settings.gd").new(trial.path_join(settings))
	app.catalog = catalog
	root.add_child(app)
	current_scene = app
	app._world_asked = true
	await process_frame

func stop() -> void:
	root.remove_child(app)
	app.free()
	await process_frame

func rows() -> Array:
	return range(app.world_list.item_count).map(func(index: int) -> String: return app.world_list.get_item_text(index))

func pick(entry: String) -> void:
	for index in range(app.world_list.item_count):
		if app.world_list.get_item_metadata(index) == entry:
			app.world_list.select(index)
			app._update_world_actions()
			return
	check(false, "line « %s » in the list %s" % [entry, str(rows())])

func path_parts() -> Array:
	return app.path_box.find_children("*", "Button", true, false).map(func(button: Button) -> String: return button.text)

func answer(words: String) -> void:
	for button: Button in app.question_choices.get_children():
		if button.text.contains(words):
			button.pressed.emit()
			return
	check(false, "answer « %s » offered" % words)

# Choisir un dossier d'arrivée sur la page « Ranger », puis confirmer.
func put_in(path: String) -> void:
	var names: Array = []
	for row in app.arrange_list.get_children():
		var button: Button = row.get_child(1)
		names.append(button.tooltip_text.get_slice("\n", 0))
		if names.back() == app.path_text(path):
			button.button_pressed = true
			button.pressed.emit()
			app.arrange_button.pressed.emit()
			return
	check(false, "place « %s » offered in %s" % [path, str(names)])

func escape() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.physical_keycode = KEY_ESCAPE
	event.pressed = true
	root.push_input(event)
	await process_frame

func _run() -> void:
	root.size = Vector2i(1280, 720)
	trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
	await _check_instance()
	await _check_main_game()
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "verification never captures pointer")
	Essais.effacer(trial_name)
	print("RESULT: %d world folders menu checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _check_instance() -> void:
	var data := trial.path_join("Essai - 0.1.3.4")
	write(data.path_join("instance.json"), "{\"version\": \"0.1.3.4\", \"rangement\": 1}")
	var index := data.path_join("worlds.json")
	var tree: RefCounted = Shelves.open(index)
	check(tree.get("places") is Dictionary, "an instance has real folders")
	var lake: String = tree.create_world("Lac", "1").id
	var hill: String = tree.create_world("Colline", "2").id
	await start(tree, "reglages.json")
	check(app.real_folders and app.folder_row != null and not app.setting_resets.has("world_shelves") and not app.setting_resets.has("auto_secure_old") and app.setting_resets.has("hide_old_worlds"), "in an instance, two settings go: the folders' properties replace them")
	app.show_page("worlds")
	check(app.folder_row.visible and not app.list_tabs_row.visible and not app.list_help.visible and path_parts() == ["Mes mondes"] and rows() == ["Lac", "Colline"], "a path instead of the tabs, then the worlds")
	# Créer des dossiers, l'un dans l'autre.
	app.new_folder_button.pressed.emit()
	app.folder_name_field.text = "a:b"
	app.confirm_new_folder()
	check(app.page == "new_folder" and app.new_folder_message.text.contains("ne va pas"), "a name Windows refuses is explained")
	app.folder_name_field.text = "Souvenirs"
	app.confirm_new_folder()
	check(app.page == "worlds" and app._selected_folder() == "Souvenirs" and DirAccess.dir_exists_absolute(data.path_join("mondes/Souvenirs")), "a real folder, chosen in the list")
	check(app.world_list.get_item_icon(0) != null and app.world_marks[0].text == "vide" and app.open_button.text.contains("dossier") and app.copy_button.disabled and app.duplicate_button.disabled and not app.rename_button.disabled and not app.move_button.disabled and not app.delete_button.disabled, "a folder line: its picture, how many worlds, what can be done with it")
	app.open_selected_world()
	check(app.world_subfolder == "Souvenirs" and path_parts() == ["Mes mondes", "Souvenirs"] and app.world_list.item_count == 0 and app.list_message.text.contains("vide") and app.open_button.disabled, "opened: the path, and it says it is empty")
	app.request_new_folder()
	check(app.new_folder_message.text.contains("Mes mondes › Souvenirs"), "the new folder goes in the open one, and it is said")
	app.folder_name_field.text = "Été"
	app.confirm_new_folder()
	app.enter_folder("Souvenirs/Été")
	check(path_parts() == ["Mes mondes", "Souvenirs", "Été"], "as deep as wanted")
	check(app.worlds_folder() == data.path_join("mondes/Souvenirs/Été"), "« Ouvrir dans l'explorateur » opens the folder shown")
	# Remonter : Échap, le chemin, « Retour ».
	await escape()
	check(app.page == "worlds" and app.world_subfolder == "Souvenirs" and app._selected_folder() == "Souvenirs/Été", "Échap: one folder up, the one left stays chosen")
	app.path_box.get_child(0).pressed.emit()
	check(app.world_subfolder.is_empty() and app.page == "worlds", "a part of the path opens its folder")
	await escape()
	check(app.page == "home", "Échap at the top: home")
	# Ranger un monde ; un monde créé va dans le dossier ouvert.
	app.show_page("worlds")
	pick(lake)
	app.move_button.pressed.emit()
	check(app.page == "arrange" and app.arrange_list.get_child_count() == 3 and not app.arrange_name.visible, "every folder is offered, with its indent")
	put_in("Souvenirs/Été")
	check(app.page == "worlds" and tree.places[lake] == "Souvenirs/Été" and FileAccess.file_exists(data.path_join("mondes/Souvenirs/Été/Lac/monde.json")) and app.list_message.text.contains("Été") and not "Lac" in rows(), "the world is really there, and it is said")
	check(app.world_marks[0].text == "1 monde" and app.delete_button.disabled == true, "the folder counts it, and is not empty any more")
	app.enter_folder("Souvenirs")
	app.show_page("create")
	check(app.create_place.visible and app.create_place.text.contains("Mes mondes › Souvenirs"), "the page says where the new world goes")
	app.name_field.text = "Neuf"
	app.create_named_world()
	var fresh: String = app.loading_id
	check(tree.places.get(fresh) == "Souvenirs", "a new world goes in the open folder")
	app.finish_loading()
	app.return_to_worlds()
	await process_frame
	check(app.world_subfolder == "Souvenirs" and app._selected_world_id() == fresh, "back from a game: the same folder, the world just played is chosen")
	pick(fresh)
	app.duplicate_selected_world()
	var twin: String = app._selected_world_id()
	check(tree.places.get(twin) == "Souvenirs" and tree.find_world(twin).name == "Neuf (copie)", "a duplicate stays next to its original")
	# Renommer et ranger un dossier d'un coup.
	pick("dossier:Souvenirs/Été")
	app.rename_button.pressed.emit()
	check(app.page == "arrange" and app.arrange_name.visible and app.arrange_name.text == "Été" and app.arrange_list.get_child_count() == 2, "a folder: its name, and where it is; never in itself")
	app.arrange_name.text = "Hiver"
	put_in("")
	check(app.page == "worlds" and tree.places[lake] == "Hiver" and DirAccess.dir_exists_absolute(data.path_join("mondes/Hiver/Lac")) and app.list_message.text.contains("Hiver"), "renamed and moved, with its worlds")
	# Propriétés, et ce qui vient du dossier du dessus.
	app.enter_folder("")
	pick("dossier:Souvenirs")
	app.world_settings_button.pressed.emit()
	check(app.page == "folder_properties" and app.folder_choices.old.buttons[""].button_pressed and app.folder_choices.guard.buttons[false].button_pressed, "an ordinary folder")
	app.folder_choices.guard.buttons[true].pressed.emit()
	check(Folders.property(data, "Souvenirs").get("protege") == true and app.folder_choices.guard.buttons[true].button_pressed and app.folder_choices.guard.text.text.contains("supprimer") and app.folder_choices.guard.text.text.contains("avant chaque partie, si le monde a changé."), "protected, written in its dossier.json")
	app.folder_choices.old.buttons["oui"].pressed.emit()
	check(tree.old_of("Souvenirs").value == "oui" and app.folder_image("Souvenirs").resource_path.ends_with("mondes_dossier_versions_protege.png"), "its picture follows")
	await escape()
	check(app.page == "worlds" and app._selected_folder() == "Souvenirs" and app.world_line.text.contains("Protégé") and app.world_list.get_item_tooltip(app.world_list.get_selected_items()[0]).contains("Versions sécurisées"), "Échap: back to the list, which says it too")
	tree.create_folder("Souvenirs", "Printemps")
	app.show_folder_properties("Souvenirs/Printemps")
	check(app.folder_choices.guard.buttons[true].button_pressed and not app.folder_choices.guard.buttons[false].disabled and not app.folder_choices.old.buttons[""].disabled and app.folder_choices.guard.text.text.contains("« Souvenirs »") and app.folder_choices.old.text.text.contains("« Souvenirs »"), "what comes from the folder above is shown, with its name")
	app.folder_choices.guard.buttons[true].pressed.emit()
	check(Folders.property(data, "Souvenirs/Printemps").get("protege") == null, "nothing written for what is already given")
	app.leave_folder_page()
	await _check_exception(tree, data)
	# Supprimer un monde protégé : refusé, avec la façon de faire.
	app.enter_folder("Souvenirs")
	check(app.world_list.get_item_tooltip(0).contains("vient du dossier « Souvenirs »"), "over a folder: where its properties come from")
	pick(fresh)
	app.delete_button.pressed.emit()
	check(app.page == "copies_question" and app.question_message.text.contains("protégé") and not tree.find_world(fresh).is_empty(), "a protected world is not deleted, and it is explained")
	answer("Le ranger ailleurs")
	check(app.page == "arrange", "« Le ranger ailleurs » leads there")
	app.arrange_cancel.pressed.emit()
	check(app.page == "worlds" and app._selected_world_id() == fresh, "cancelled: same line")
	# Ouvrir un monde protégé : une copie d'abord, sans question, et toutes restent.
	var home: String = app.place_of(fresh).folder
	for turn in range(1, 5):
		pick(fresh)
		app.open_selected_world()
		check(app.loading_id == fresh and Copies.count(home) == turn, "protected: copy %d made, then it opens" % turn)
		app.finish_loading()
		app.return_to_worlds()
		await process_frame
	check(Copies.list(home, false)[0].why == app.PROTECT_WHY, "the copies say why")
	# La copie échoue : il ne s'ouvre pas.
	var base := FileAccess.get_file_as_string(home.path_join("monde.json"))
	DirAccess.remove_absolute(home.path_join("monde.json"))
	app.open_world_loading(fresh)
	check(app.loading_id.is_empty() and app.page == "worlds" and app.list_message.text.contains("ne s'ouvre pas"), "no copy, no game, and it is said")
	write(home.path_join("monde.json"), base)
	# Joué en dernier dans une autre version du jeu : seulement sur une copie, par tous les chemins.
	set_version(home, "0.0.9.8")
	app.show_page("worlds")
	pick(fresh)
	check(app.world_line.text.contains("on y joue sur une copie") and app.rename_button.disabled and app.world_settings_button.disabled and not app.move_button.disabled, "from another version: nothing changes it here")
	var before := file_prints(home)
	var count: int = tree.worlds.size()
	for way: Callable in [func() -> void: app.open_button.pressed.emit(), func() -> void: app.world_list.item_activated.emit(0), func() -> void: app.open_checked_world(fresh), func() -> void: app.open_world_loading(fresh)]:
		way.call()
		check(app.page == "copies_question" and app.question_message.text.contains("0.0.9.8") and app.question_message.text.contains(here) and app.loading_id.is_empty(), "opening it asks first, whatever the way")
		app.question_cancel.pressed.emit()
		check(app.page == "worlds" and app._selected_world_id() == fresh, "cancelled")
	app.open_selected_world()
	answer("Jouer sur une copie")
	var played: String = app.loading_id
	check(not played.is_empty() and played != fresh and tree.places[played].is_empty() and tree.worlds.size() == count + 1, "a copy, in « Mes mondes », opens instead")
	app.finish_loading()
	app.return_to_worlds()
	await process_frame
	check(app.world_subfolder.is_empty() and "Neuf (copie 2)" in rows(), "back from it: the copy is there")
	check(file_prints(home) == before, "the protected world has not changed by a single byte")
	# Jamais noté : pareil.
	DirAccess.remove_absolute(home.path_join("statistiques.json"))
	app.open_checked_world(fresh)
	check(app.page == "copies_question" and app.question_message.text.contains("On ne sait pas"), "version never written down: the same")
	app.question_cancel.pressed.emit()
	set_version(home, "99.0.0.1")
	app.open_checked_world(fresh)
	check(app.question_message.text.contains("manquera dans la copie"), "played in a newer version: what is lost in the copy is said")
	app.question_cancel.pressed.emit()
	set_version(home, here)
	await _check_old_worlds(tree, data)
	await _check_blocked(tree, data, hill)
	_check_moved(tree, data)
	# Un dossier vide se supprime ; jamais un dossier plein.
	app.enter_folder("")
	tree.create_folder("", "Vide")
	app.refresh_world_list("dossier:Vide")
	app.delete_button.pressed.emit()
	check(app.page == "worlds" and not DirAccess.dir_exists_absolute(data.path_join("mondes/Vide")) and app.list_message.text == "Le dossier vide « Vide » est supprimé.", "an empty folder goes")
	tree.create_folder("", "Vide")
	tree.create_folder("Vide", "Dedans")
	app.refresh_world_list("dossier:Vide")
	check(app.delete_button.tooltip_text.contains("sous-dossiers vides"), "a folder with empty ones inside: they go too, and it is said before")
	app.delete_button.pressed.emit()
	check(not DirAccess.dir_exists_absolute(data.path_join("mondes/Vide")) and app.list_message.text.contains("sous-dossiers vides"), "and after")
	pick("dossier:Souvenirs")
	app.request_delete()
	check(DirAccess.dir_exists_absolute(data.path_join("mondes/Souvenirs")) and app.list_message.text.contains("contient encore"), "never one with worlds")
	await stop()

# 0.1.3.6 (#449) : « Non » dans un dossier protégé : demandé d'abord ; annuler ne change rien ; l'image et les mots le disent partout.
func _check_exception(tree: RefCounted, data: String) -> void:
	tree.create_folder("Souvenirs", "Essais")
	tree.create_folder("Souvenirs/Essais", "Dedans")
	tree.create_in = "Souvenirs/Essais"
	var id: String = tree.create_world("À jeter", "7").id
	tree.create_in = ""
	var guard: Dictionary = app.folder_choices.guard
	var image := func(path: String) -> String: return app.folder_image(path).resource_path.get_file()
	app.show_folder_properties("Souvenirs/Essais")
	var before := file_prints(data)
	for cancel: Callable in [func() -> void: app.question_cancel.pressed.emit(), escape]:
		guard.buttons[false].pressed.emit()
		check(app.page == "copies_question" and app.question_message.text.contains("supprimer son monde") and app.question_message.text.contains("« Souvenirs », lui, reste protégé") and app.question_cancel.has_focus(), "« Non » asks first, and says what it changes")
		await cancel.call()
		check(app.page == "folder_properties" and guard.buttons[true].button_pressed and not guard.buttons[false].button_pressed and guard.buttons[true].has_focus() and image.call("Souvenirs/Essais") == "mondes_dossier_versions_protege.png", "cancelled: the page is as before")
		check(file_prints(data) == before and tree.guarded(id), "and nothing changed on the disk")
	guard.buttons[false].pressed.emit()
	answer("Ne plus protéger")
	check(app.page == "folder_properties" and guard.buttons[false].button_pressed and guard.buttons[false].has_focus() and guard.text.text.contains("« Souvenirs », lui, est protégé") and Folders.property(data, "Souvenirs/Essais").get("protege") == false and not tree.guarded(id), "confirmed: « Non », and it says it is an exception")
	check(image.call("Souvenirs/Essais") == "mondes_dossier_versions_exception.png" and app.folder_image_view.texture == app.folder_image("Souvenirs/Essais") and image.call("Souvenirs/Printemps") == "mondes_dossier_versions_protege.png", "an open padlock, only on this one")
	app.folder_choices.old.buttons[""].pressed.emit()
	check(app.page == "folder_properties" and tree.old_of("Souvenirs/Essais").is_empty() and app.folder_choices.old.text.text.contains("Fait exception") and image.call("Souvenirs/Essais") == "mondes_dossier_exception.png", "« Versions sécurisées »: « Non » without a question, nothing can be lost")
	check(app.folder_tip("Souvenirs/Essais", 1).contains("Pas protégé, même dans « Souvenirs »") and app.folder_tip("Souvenirs/Essais", 1).contains("Pas « Versions sécurisées »"), "said over the folder")
	app.show_folder_properties("Souvenirs/Essais/Dedans")
	check(guard.buttons[false].button_pressed and guard.text.text.contains("Vient du dossier « Essais »") and image.call("Souvenirs/Essais/Dedans") == "mondes_dossier_exception.png", "what is inside takes its « Non »")
	guard.buttons[true].pressed.emit()
	check(app.page == "folder_properties" and tree.guard_of("Souvenirs/Essais/Dedans").get("from") == "Souvenirs/Essais/Dedans" and image.call("Souvenirs/Essais/Dedans") == "mondes_dossier_protege.png", "and can be « Oui » again, without a question")
	app.show_folder_properties("Souvenirs")
	check(guard.text.text.contains("Sauf « Essais »."), "the folder above names its exception")
	app.leave_folder_page()
	# Le monde de l'exception se supprime ; pas celui d'à côté.
	app.enter_folder("Souvenirs/Essais")
	pick(id)
	app.delete_button.pressed.emit()
	check(app.page == "delete", "its world can be deleted")
	app.cancel_world_action()
	# Rangée dans un autre dossier protégé : protégée, et c'est dit.
	tree.create_folder("", "Coffre")
	tree.set_guard("Coffre", true)
	app.enter_folder("Souvenirs")
	pick("dossier:Souvenirs/Essais")
	app.move_button.pressed.emit()
	put_in("Coffre")
	check(app.list_message.text.contains("et protégé") and tree.guarded(id) and image.call("Coffre/Essais") == "mondes_dossier_protege.png", "put in another protected folder: protected again, and it is said")
	# « Oui » choisi pour ce dossier lui-même : la même question, sans dossier du dessus.
	app.show_folder_properties("Coffre")
	guard.buttons[false].pressed.emit()
	check(app.page == "copies_question" and not app.question_message.text.contains("reste protégé"), "a protected folder at the top: asked too")
	answer("Ne plus protéger")
	check(not tree.guarded(id) and image.call("Coffre/Essais") == "launcher_dossier.png", "nothing protected any more: ordinary folders")
	tree.delete_world(id)
	tree.delete_folder("Coffre")

func _check_old_worlds(tree: RefCounted, _data: String) -> void:
	var options := Generation.defaults()
	options.version = Generation.VERSION - 1
	tree.create_in = ""
	var old: String = tree.create_world("Ancien", "5", Catalog.MODE_DEFAULT, false, options).id
	app.world_subfolder = ""
	app.show_page("worlds")
	check(tree.places[old] == "Versions sécurisées" and app.list_message.text.contains("Un ancien monde s'est rangé") and app.list_message.text.contains("Versions sécurisées"), "an old world tidies itself, and it is said")
	await process_frame
	app.refresh_world_list()
	check(not app.list_message.text.contains("rangé"), "said once")
	app.enter_folder("Versions sécurisées")
	check(rows() == ["Ancien"], "it is there")
	app.settings.values.hide_old_worlds = "on"
	app.refresh_world_list()
	check(rows().is_empty() and app.list_message.text.contains("1 ancien monde caché"), "« Cacher les anciens mondes »: hidden in the main one, and it is said")
	# 0.1.3.6 (#449) : dans un sous-dossier « Non » de la principale : visible, et il y reste.
	tree.create_folder("Versions sécurisées", "À part")
	app.show_folder_properties("Versions sécurisées/À part")
	app.folder_choices.old.buttons[""].pressed.emit()
	tree.put(old, "Versions sécurisées/À part")
	app.enter_folder("Versions sécurisées/À part")
	check(rows() == ["Ancien"] and tree.places[old] == "Versions sécurisées/À part" and not app.list_message.text.contains("caché"), "in an exception to the main one: never hidden, and it does not move")
	# Déplacé par le joueur dans une « Versions sécurisées » simple : toujours visible.
	tree.create_folder("", "Vieux")
	tree.set_old("Vieux", Folders.YES)
	tree.put(old, "Vieux")
	app.enter_folder("Vieux")
	check(rows() == ["Ancien"], "never hidden in another one")
	app.settings.values.hide_old_worlds = "off"
	# Une seule principale.
	app.show_folder_properties("Vieux")
	app.folder_choices.old.buttons["principale"].pressed.emit()
	check(tree.main_folder() == "Vieux" and tree.old_of("Versions sécurisées").value == "oui" and app.folder_message.text.contains("Versions sécurisées") and app.folder_choices.old.buttons[""].disabled, "one main folder: choosing another says which one was")
	# Protégé et d'une autre version, l'avertissement d'ancien monde ne permet pas de l'ouvrir lui-même.
	tree.set_guard("Vieux", true)
	set_version(tree.world_folder(old), "0.0.9.8")
	app.enter_folder("Vieux")
	app.pending_old_world = old
	app.open_checked_world(old)
	check(app.page == "copies_question", "protected goes before the old world's warning")
	answer("Jouer sur une copie")
	var copy: String = app.loading_id
	app.finish_loading()
	app.return_to_worlds()
	await process_frame
	check(tree.places.get(copy) == "" and copy in tree.stays, "the copy of an old world stays where it was put")
	set_version(tree.world_folder(old), here)
	app.enter_folder("Vieux")
	pick(old)
	app.open_selected_world()
	check(app.page == "old_world_confirm" and Copies.count(tree.world_folder(old)) == 0, "same version: the usual warning")
	check(not app.old_world_bare_button.visible, "protected: no way to open it without a copy")
	app.pages.old_world_confirm.find_children("*", "Button", true, false)[0].pressed.emit()
	check(app.loading_id == old and Copies.count(tree.world_folder(old)) == 1, "« Ouvrir en faisant une sauvegarde »: one copy, not two")
	app.finish_loading()
	app.return_to_worlds()
	await process_frame

func _check_blocked(tree: RefCounted, data: String, hill: String) -> void:
	var worlds := data.path_join("mondes")
	# Fait dans l'explorateur pendant que le jeu est ouvert : relu quand la fenêtre reprend la main.
	app.enter_folder("Hiver")
	var chosen: String = app._selected_world_id()
	DirAccess.make_dir_recursive_absolute(worlds.path_join("Hiver/Neige"))
	app.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	check(rows() == ["Neige", "Lac"] and app.world_subfolder == "Hiver" and app._selected_world_id() == chosen, "a folder made in the explorer appears, same folder and same line chosen")
	app.list_message.text = "à lire"
	app.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	check(app.list_message.text == "à lire", "nothing moved: the page is left alone")
	DirAccess.rename_absolute(worlds.path_join("Hiver"), worlds.path_join("Froid"))
	app.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	check(app.world_subfolder.is_empty() and app._tree().places[chosen] == "Froid", "the open folder renamed there: the closest one left")
	# Quatre raisons de ne pas s'ouvrir.
	var future: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(tree.world_folder(hill).path_join("monde.json")))
	future.merge({"id": "777", "nom": "Demain"}, true)
	future.generation.version = Generation.VERSION + 1
	write(worlds.path_join("Demain/monde.json"), JSON.stringify(future))
	write(worlds.path_join("Demain/statistiques.json"), JSON.stringify({"version_creation": "0.1.2.4", "version_ouverture": "99.1.2"}))
	write(worlds.path_join("Froid/Cassé/monde.json"), "{ abîmé")
	write(worlds.path_join("Froid/Cassé/joueur.json"), "{}")
	var hidden := trial.path_join("Colline")
	DirAccess.rename_absolute(tree.world_folder(hill), hidden)
	app.show_page("worlds")
	var texts := rows()
	check("Demain" in texts and "Colline" in texts and not DirAccess.dir_exists_absolute(worlds.path_join("Colline")), "worlds that cannot open are shown, never made again")
	check(app.world_marks.any(func(mark: Dictionary) -> bool: return mark.text == "▲ version plus récente : 99.1.2" and mark.state == "newer"), "newer: which version, on its line")
	pick("bloque:" + worlds.path_join("Demain"))
	check(app.world_line.text.contains("99.1.2") and app.world_line.text.contains(Copies.WorldMetadata.game_version()), "and under the list, next to this one")
	check(app.newer_version(worlds.path_join("Froid/Cassé")).is_empty() and app.newer_text(worlds.path_join("Froid/Cassé")).contains("d'une version du jeu plus récente"), "never noted: said without a number")
	check(app.open_button.disabled and app.world_line.text.contains("plus récente") and not app.copy_button.disabled and not app.move_button.disabled and app.delete_button.disabled and app.rename_button.disabled, "newer: copy and move only, and it says why")
	app.open_selected_world()
	check(app.page == "worlds" and app.loading_id.is_empty(), "even with a double click")
	app.copy_button.pressed.emit()
	check(Copies.count(worlds.path_join("Demain")) == 1 and app.selected_place().get("blocked") == "future", "its copy, and the same line")
	app.move_button.pressed.emit()
	put_in("Froid")
	check(FileAccess.file_exists(worlds.path_join("Froid/Demain/monde.json")), "it can be put elsewhere")
	pick("bloque:" + hill)
	check(app.open_button.disabled and app.world_line.text.contains("explorateur") and app.move_button.disabled and app.copies_button.disabled, "not found: only its line can go")
	app.delete_button.pressed.emit()
	check(app.page == "copies_question" and app.question_message.text.contains("Rien n'est effacé"), "it asks first")
	app.question_cancel.pressed.emit()
	DirAccess.rename_absolute(hidden, worlds.path_join("Colline"))
	app.show_page("worlds")
	check(not tree.find_world(hill).is_empty(), "its folder comes back: so does the world")
	DirAccess.rename_absolute(worlds.path_join("Colline"), hidden)
	app.show_page("worlds")
	pick("bloque:" + hill)
	app.delete_button.pressed.emit()
	answer("Enlever la ligne")
	check(app.page == "worlds" and not "Colline" in rows(), "its line goes")
	app.enter_folder("Froid")
	pick("bloque:" + worlds.path_join("Froid/Cassé"))
	check(app.world_line.text.contains("monde.json") and app.open_button.disabled and app.copy_button.disabled, "damaged: said in plain words")
	# Un dossier nommé « copies ».
	app.enter_folder("")
	DirAccess.make_dir_recursive_absolute(worlds.path_join("Copies/Dedans"))
	app.show_page("worlds")
	check("Copies" in rows() and app.list_message.text.contains("à renommer"), "a folder named « copies »: shown, with a warning")
	pick("dossier:Copies")
	app.open_selected_world()
	check(app.page == "copies_question" and app.question_message.text.contains("réservé"), "opening it offers to rename it")
	answer("Le renommer")
	app.arrange_name.text = "Mes copies"
	app.arrange_button.pressed.emit()
	check(DirAccess.dir_exists_absolute(worlds.path_join("Mes copies/Dedans")) and not app.list_message.text.contains("à renommer"), "renamed, the warning goes")
	# Un monde supprimé dont on garde les copies, puis repris : il revient dans son dossier.
	app.enter_folder("Froid")
	var lake: String = app._tree().worlds_in("Froid")[0].id
	pick(lake)
	app.copy_button.pressed.emit()
	check(Copies.count(worlds.path_join("Froid/Lac")) == 1 and DirAccess.dir_exists_absolute(data.path_join("mondes-copies/Lac")), "copies are made for a world in a folder, outside its own")
	app.open_copies()
	check(app.page == "copies" and app.copies_list.get_child_count() == 1, "its page")
	app.copies_back.pressed.emit()
	pick(lake)
	app.request_delete()
	app.delete_keep_button.pressed.emit()
	app.enter_folder("")
	check("Lac" in rows() and app.world_marks.back().text.contains("supprimé"), "deleted, copies kept: a grey line at the top")
	pick("supprime:Lac")
	app.open_selected_world()
	check(app.page == "copies" and not app.copies_make.visible, "that line leads to its copies")
	app.ask_restore(Copies.list(app.copied.folder)[0])
	answer("Reprendre")
	check(app.page == "worlds" and app.world_subfolder == "Froid" and app._selected_world_id() == lake, "taken back: in its folder, chosen")
	app.request_delete()
	app.delete_keep_button.pressed.emit()
	app.enter_folder("")
	pick("supprime:Lac")
	app.open_selected_world()
	app.ask_remove_copy(Copies.list(app.copied.folder)[0])
	answer("Confirmer")
	check(app.page == "worlds" and not DirAccess.dir_exists_absolute(data.path_join("mondes-copies/Lac")) and not "Lac" in rows(), "its last copy removed: nothing left")

# Un monde déplacé dans l'explorateur sans que le jeu l'ait relu, ou un autre glissé dedans : rien n'est refait à l'ancienne place, la liste relue le
# montre là où il est, avec le message.
func _check_moved(tree: RefCounted, data: String) -> void:
	var worlds := data.path_join("mondes")
	for name: String in ["Départ", "Arrivée"]:
		tree.create_folder("", name)
	tree.create_in = "Départ"
	var world: String = tree.create_world("Nomade", "9").id
	tree.create_in = ""
	var ways := {
		"rename": func() -> void:
			app.request_rename()
			app.rename_field.text = "Autre nom"
			app.confirm_rename(),
		"duplicate": func() -> void: app.duplicate_selected_world(),
		"delete": func() -> void:
			app.request_delete()
			app.confirm_delete(),
		"put elsewhere": func() -> void:
			app.move_button.pressed.emit()
			put_in(""),
		"developer mode": func() -> void:
			app.open_world_settings()
			app.request_developer_mode()
			app.confirm_developer_mode(),
		"attributes": func() -> void:
			app.open_world_settings()
			for key: String in app.world_attribute_bars:
				app.world_attribute_bars[key].value = app.world_attribute_bars[key].max_value
			app.save_world_bar_attributes(),
		"open": func() -> void: app.open_checked_world(world),
	}
	var from := "Départ"
	var to := "Arrivée"
	for way: String in ways:
		app.enter_folder(from)
		pick(world)
		DirAccess.rename_absolute(worlds.path_join(from).path_join("Nomade"), worlds.path_join(to).path_join("Nomade"))
		ways[way].call()
		check(app.page == "worlds" and app.list_message.text.contains("a bougé") and app.world_subfolder == to and app._selected_world_id() == world and app.loading_id.is_empty(), "moved in the explorer, then « %s »: said, and shown where it is now (%s, %s)" % [way, app.page, app.list_message.text])
		check(not DirAccess.dir_exists_absolute(worlds.path_join(from).path_join("Nomade")) and tree.find_world(world).name == "Nomade", "« %s »: nothing made again at its old place" % way)
		var place := from
		from = to
		to = place
	app.refresh_world_list(world)
	check(not app.list_message.text.contains("ancien monde"), "that refusal is not said again as another one")
	# Sorti de « Mes mondes » : sa ligne « introuvable ».
	tree.put(world, "")
	app.enter_folder("", world)
	DirAccess.rename_absolute(worlds.path_join("Nomade"), trial.path_join("Nomade"))
	app.duplicate_selected_world()
	check(app.list_message.text.contains("a bougé") and app.selected_place().get("blocked") == "lost", "taken out of « Mes mondes »: its « not found » line")
	DirAccess.rename_absolute(trial.path_join("Nomade"), worlds.path_join(from).path_join("Nomade"))
	# Un autre monde glissé dans son dossier.
	tree.reload()
	tree.create_in = to
	var inner: String = tree.create_world("Passager", "9").id
	tree.create_in = ""
	app.enter_folder(from)
	DirAccess.rename_absolute(worlds.path_join(to).path_join("Passager"), worlds.path_join(from).path_join("Nomade/Passager"))
	for way: String in ["duplicate", "delete", "put elsewhere"]:
		app.enter_folder(from)
		pick(world)
		ways[way].call()
		check(app.page == "worlds" and app.list_message.text.contains("Un autre monde est dans le dossier de « Nomade »") and rows() == ["Nomade", "Passager"], "a world slid into its folder, then « %s »: said, and both are shown" % way)
	pick(inner)
	app.move_button.pressed.emit()
	put_in(to)
	check(tree.places[inner] == to and FileAccess.file_exists(worlds.path_join(to).path_join("Passager/monde.json")), "it can be taken out")
	# Un monde abîmé, repris depuis sa copie : on reste dans son dossier.
	app.enter_folder(to)
	pick(inner)
	app.copy_button.pressed.emit()
	write(worlds.path_join(to).path_join("Passager/monde.json"), "{ abîmé")
	app.show_page("worlds")
	pick("bloque:" + worlds.path_join(to).path_join("Passager"))
	app.copies_button.pressed.emit()
	app.restore_copy(Copies.list(app.copied.folder)[0].name)
	check(app.page == "worlds" and app.world_subfolder == to and rows() == ["Passager"] and not tree.find_world(inner).is_empty() and app.list_message.text.contains("revenu"), "a damaged world taken back from its copy: still in its folder (%s, %s)" % [app.world_subfolder, app.list_message.text])
	# Les copies d'un monde supprimé, effacées dans l'explorateur : sa ligne s'en va au retour de la fenêtre.
	app.enter_folder(from)
	pick(world)
	app.copy_button.pressed.emit()
	app.request_delete()
	app.confirm_delete(true)
	app.enter_folder("")
	check("Nomade" in rows(), "deleted, copies kept")
	Catalog.Store.delete_folder(data.path_join("mondes-copies/Nomade"))
	app.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	check(not "Nomade" in rows(), "its copies removed in the explorer: its line goes")

# Le jeu principal : trois listes, trois onglets, ses réglages ; regarder ses pages n'écrit rien.
func _check_main_game() -> void:
	var data := trial.path_join("Godot/app_userdata/OrbMeka")
	DirAccess.make_dir_recursive_absolute(data)
	var catalog: RefCounted = Shelves.open(data.path_join("worlds.json"))
	check(catalog.get_script() == Catalog and Shelves.of(catalog).get("tree") == null, "the main game keeps its catalogue")
	var ids := []
	for name: String in ["Maison", "Coffre", "Vieux", "Classé"]:
		ids.append(catalog.create_world(name, "3").id)
	var shelves: RefCounted = Shelves.of(catalog)
	shelves.move_world(ids[1], "secure")
	shelves.move_world(ids[2], "versions")
	shelves.create_folder("default", "Rangés")
	shelves.put_in_folder(ids[3], "Rangés")
	var before := file_prints(data)
	await start(Shelves.open(data.path_join("worlds.json")), "reglages-principal.json")
	app.show_page("worlds")
	check(not app.real_folders and app.folder_row == null and app.arrange_list == null and not app.pages.has("arrange") and not app.pages.has("folder_properties"), "none of the new pages exist there")
	check(app.list_tabs_row.visible and app.list_tabs.versions.text == "🕰️ Versions sécurisées (1)" and app.list_help.visible and app.list_help.text == Shelves.HELP.default and rows() == ["📁 Rangés (1)", "Maison"], "three tabs, its folders and its worlds, as before")
	check(app.new_folder_button.text.is_empty() and app.new_folder_button.tooltip_text == "Créer un sous-dossier" and app.new_folder_button.icon.resource_path.ends_with("pinceau_dossier_plus.png") and app.new_folder_button.get_parent() == app.list_message.get_parent() and app.worlds_folder_button.text == "📂" and app.world_settings_button.text == "⚙️" and app.world_list.fixed_icon_size == Vector2i.ZERO, "the same buttons, at the same place")
	check(["hide_old_worlds", "world_shelves", "auto_secure_old"].all(func(key: String) -> bool: return app.setting_resets.has(key)), "its three settings")
	check(app.worlds_folder() == data.path_join("mondes"), "its worlds folder")
	app.open_selected_world()
	check(app.world_subfolder == "Rangés" and rows()[0].begins_with("↩") and not app.new_folder_button.visible, "one level of folders")
	await escape()
	check(app.page == "home", "Échap leaves Mes mondes, even from a folder")
	app.show_page("worlds")
	app.show_world_list("secure")
	check(rows() == ["Coffre"], "the secure list")
	app.refresh_world_list(ids[1])
	app.request_move()
	check(app.page == "move" and app.move_choices.get_child_count() == 2, "the usual page to move a world")
	app.cancel_world_action()
	app.show_world_list("versions")
	app.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	check(file_prints(data) == before, "looking around wrote nothing: every file is the same")
	app.show_world_list("secure")
	pick(ids[1])
	app.open_selected_world()
	check(app.loading_id == ids[1] and Copies.count(app.place_of(ids[1]).folder) == 0, "« Sécurisés » opens as before, without a copy")
	app.finish_loading()
	app.return_to_worlds()
	await process_frame
	check(not DirAccess.dir_exists_absolute(data.path_join("mondes-copies")) and not FileAccess.file_exists(data.path_join("mondes/dossier.json")) and FileAccess.file_exists(data.path_join("mondes-dossiers.json")), "after a game: none of the new files")
	await stop()
