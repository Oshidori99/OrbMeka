extends SceneTree
# OrbMeka Bureau 0.3 (#451) : les raccourcis de mondes à l'écran, avec les vrais menus et le vrai écran de départ. Dans « Mes mondes » : leur ligne, l'aller dans
# l'instance du vrai monde et le retour, ce qui l'empêche, ranger, supprimer ; dans le bureau : « Copier » ou « Raccourci ». Aucun monde n'est jamais ouvert deux fois,
# refait vide ni changé d'ailleurs. Les petits fichiers eux-mêmes : raccourcis_test.gd. Tout dans un dossier d'essai ; sous Windows seulement, comme les instances.
const Essais = preload("res://tools/essais.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Shortcuts = preload("res://scripts/launcher/world_shortcuts.gd")
const Questions = preload("res://scripts/launcher/launcher_worlds.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const OLDER := "0.1.3.5"
const NEWER := "0.1.3.99"
var checks := 0
var failures := 0
var trial := ""
var trial_name := "rm%d" % OS.get_process_id()
# L'instance où sont les raccourcis, puis celle du vrai monde, une plus ancienne et une plus récente.
var here := ""
var there := ""
var past := ""
var next := ""
var ids := {}

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func wait_for(done: Callable, most := 40000) -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < most:
		if done.call():
			return true
		await process_frame
	return false

# {chemin: empreinte} ; jamais à travers un lien.
func photo(place: String, below := "") -> Dictionary:
	var result := {}
	var dir := DirAccess.open(place.path_join(below))
	if dir != null:
		dir.include_hidden = true
		for name in dir.get_files():
			result[below.path_join(name)] = FileAccess.get_md5(place.path_join(below).path_join(name))
		for name in dir.get_directories():
			if not dir.is_link(name):
				result.merge(photo(place, below.path_join(name)))
	return result

func copy(from: String, to: String) -> void:
	assert(Essais.dedans(to, trial))
	DirAccess.make_dir_recursive_absolute(to)
	for name in DirAccess.get_files_at(from):
		DirAccess.copy_absolute(from.path_join(name), to.path_join(name))
	for name in DirAccess.get_directories_at(from):
		if not name in ["launcher", "shader_cache"]:
			copy(from.path_join(name), to.path_join(name))

func move(from: String, to: String) -> bool:
	assert(Essais.dedans(from, trial) and Essais.dedans(to, trial))
	return DirAccess.rename_absolute(from, to) == OK

func screen() -> Node:
	return root.get_node_or_null("StartScreen")

func game() -> Control:
	var at := screen()
	return at.app if at != null and at.app != null and is_instance_valid(at.app) else null

func settled(page: String) -> bool:
	return game() != null and not screen().layer.visible and game().page == page

func world_open() -> bool:
	return game() != null and is_instance_valid(game().active_world) and game().page == "playing"

func home_again() -> bool:
	return await wait_for(func() -> bool: return Instances.here == here and Instances.going.is_empty() and settled("worlds"))

func make_world(path: String, name: String, graine: String) -> String:
	return load("res://scripts/world/world_tree.gd").new(path.path_join("worlds.json")).create_world(name, graine).get("id", "")

# Le fichier du raccourci vers ce monde.
func link_to(id: String) -> String:
	for each: Dictionary in Shortcuts.list(here):
		if each.id == id:
			return each.file
	return ""

func select(entry: String) -> int:
	for index in range(game().world_list.item_count):
		if game().world_list.get_item_metadata(index) == entry:
			game().world_list.select(index)
			game()._update_world_actions()
			return index
	return -1

func select_link(id: String) -> int:
	return select("raccourci:" + link_to(id))

func answers() -> Array:
	return game().question_choices.get_children().filter(func(button: Node) -> bool: return not button.is_queued_for_deletion()).map(func(button: Button) -> String: return button.text)

func answer(words: String) -> void:
	for button: Button in game().question_choices.get_children():
		if button.text.contains(words):
			button.pressed.emit()
			return
	check(false, "answer « %s » offered in %s" % [words, answers()])

func put_in(path: String) -> void:
	for row in game().arrange_list.get_children():
		if row.get_child(1).tooltip_text.get_slice("\n", 0) == game().path_text(path):
			row.get_child(1).pressed.emit()
			game().arrange_button.pressed.emit()
			return
	check(false, "place « %s » offered" % path)

func kept_choice() -> String:
	return str(Folders.read(Instances.root.path_join(Instances.CHOICE)).get("choisie", ""))

func _run() -> void:
	root.size = Vector2i(1280, 720)
	await _check_questions()
	if OS.has_feature("windows"):
		var real := OS.get_environment("APPDATA")
		trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
		OS.set_environment("APPDATA", trial.replace("/", "\\"))
		if not (OS.get_user_data_dir().replace("\\", "/") + "/").begins_with(trial + "/"):
			push_error("FAIL: not in the trial folder, nothing is written")
			quit(1)
			return
		load("res://scripts/diagnostic/crash_sign.gd").forced = false
		Desk.forced = false
		Instances.begin()
		await _in_the_game()
		await _in_the_desk()
		Instances._stay_in("")
		OS.set_environment("APPDATA", real)
		Essais.effacer(trial_name)
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "verification never captures pointer")
	print("RESULT: %d shortcut menu checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# --- Dans le jeu ---

func _in_the_game() -> void:
	here = Instances.here
	var now := Launcher.current_version()
	there = Instances.create(Instances.root, "Aventure", now)
	past = Instances.create(Instances.root, "Avant", OLDER)
	next = Instances.create(Instances.root, "Après", NEWER)
	ids = {"lac": make_world(there, "Lac", "42"), "vallee": make_world(there, "Vallée", "43"), "vieux": make_world(past, "Vieux", "5"), "futur": make_world(next, "Futur", "6"), "maison": make_world(here, "Maison", "7")}
	check([here, there, past, next].all(func(path: String) -> bool: return not path.is_empty()) and ids.values().all(func(id: String) -> bool: return not id.is_empty()), "four instances, one world in each")
	check(not Shortcuts.make(here, there, ids.lac).is_empty() and not Shortcuts.make(here, past, ids.vieux).is_empty() and not Shortcuts.make(here, next, ids.futur).is_empty(), "three shortcuts here: " + Shortcuts.last_error)
	check(not Shortcuts.make(there, here, ids.maison).is_empty(), "and one, over there, to a world of here")
	check(load("res://scripts/world/world_metadata.gd").write_stats(past.path_join("mondes/Vieux"), {"version_creation": "0.1.2", "version_ouverture": OLDER}), "« Vieux », made in one version of the game, played in another")
	root.add_child(load("res://scenes/start.tscn").instantiate())
	check(await wait_for(func() -> bool: return settled("home")), "the game opens")
	game()._world_asked = true
	game().show_page("worlds")
	_check_lines()
	_check_refused()
	await _check_there_and_back()
	await _check_other_versions()
	_check_arrange()
	_check_which()
	_check_delete()
	screen().free()
	await process_frame

func _check_lines() -> void:
	var app := game()
	var texts := range(app.world_list.item_count).map(func(index: int) -> String: return app.world_list.get_item_text(index))
	check(app.world_list.item_count == 4 and texts[0].begins_with("Maison"), "the worlds of here first, then the shortcuts: %s" % [texts])
	var index := select_link(ids.lac)
	check(index > 0 and app.world_marks[index].place == "Aventure" and app.world_marks[index].text == Launcher.current_version() and app.world_list.get_item_icon(index) == MenuImages.texture("launcher_monde_raccourci") and app.world_list.get_item_tooltip(index).contains("Dans « Aventure »"), "its picture, and where the world is")
	check(not app.open_button.disabled and not app.move_button.disabled and not app.delete_button.disabled and app.world_line.text == "Dans « Aventure »", "it opens, moves, and can be removed")
	check([app.rename_button, app.duplicate_button, app.copy_button, app.copies_button, app.world_settings_button].all(func(button: Button) -> bool: return button.disabled), "the rest is done where the world is")
	check(app.delete_button.icon == MenuImages.texture("launcher_corbeille") and app._selected_world_id().is_empty() and app.selected_place().is_empty(), "the bin of a shortcut; never taken for a world of here")
	select(ids.maison)
	check(app.delete_button.icon == MenuImages.texture("launcher_corbeille_original") and not app.rename_button.disabled, "a true world: the other bin")
	check(app.world_marks[select_link(ids.vieux)].text == "0.1.2 → " + OLDER and app.world_marks[select_link(ids.vieux)].place == "Avant", "both versions of the true world, like the others; its instance apart, on the left")
	check([[ids.vieux, OLDER], [ids.futur, NEWER]].all(func(each: Array) -> bool: return app.world_list.get_item_tooltip(select_link(each[0])).ends_with(", version du jeu " + each[1])), "an instance in another version of the game: said below, and on hover")

# Déjà ouverte ailleurs, ou partie depuis l'affichage : rien ne s'ouvre, et rien n'est refait.
func _check_refused() -> void:
	var before := [photo(here.path_join("mondes")), photo(there.path_join("mondes"))]
	var place := there.path_join("launcher/ouverte-1.txt")
	assert(Essais.dedans(place, trial))
	DirAccess.make_dir_recursive_absolute(place.get_base_dir())
	FileAccess.open(place, FileAccess.WRITE).close()
	var window := FileAccess.open(place, FileAccess.READ)
	select_link(ids.lac)
	game().open_selected_world()
	check(game().page == "worlds" and Instances.going.is_empty() and game().list_message.text.contains("ouverte"), "open in another window: it stays here, and says so: " + game().list_message.text)
	window.close()
	Instances.held(there)
	var away := trial.path_join("ailleurs")
	select_link(ids.lac)
	check(move(there, away), "(gone)")
	game().open_selected_world()
	check(game().page == "worlds" and Instances.here == here and not DirAccess.dir_exists_absolute(there) and game().list_message.text.contains("Supprimé"), "gone since: said, nothing made again: " + game().list_message.text)
	var index := select_link(ids.lac)
	check(game().world_marks[index].text == "introuvable" and game().open_button.disabled and not game().delete_button.disabled, "its line says it, and can be removed")
	move(away, there)
	game().read_folders_again()
	check(game().world_marks[select_link(ids.lac)].place == "Aventure", "back: the shortcut finds it again, on its own")
	check(before == [photo(here.path_join("mondes")), photo(there.path_join("mondes"))], "no world has changed")

func _check_there_and_back() -> void:
	select_link(ids.lac)
	game().open_selected_world()
	check(game().page == "copies_question" and game().question_message.text == "Tu joues dans « Aventure », avec ses réglages et son personnage.", "the first time, one sentence")
	game().leave_question()
	check(game().page == "worlds" and game()._selected_shortcut().get("shortcut", {}).get("id") == ids.lac and not Instances.visit_told(), "cancelled: back on its line, and it will be said again")
	var mine := photo(here.path_join("mondes"))
	for time in range(2):
		select_link(ids.lac)
		game().open_selected_world()
		if time == 0:
			answer("Ouvrir")
		check(await wait_for(world_open, 90000), "the world opens" if time == 0 else "the second time, no question")
		if not world_open():
			return
		check(Instances.here == there and game().active_world.terrain_seed == 42 and kept_choice() == here.trim_prefix(Instances.root + "/"), "the true one, with its instance; stopped now, the game would open again where we were")
		game().active_world.player.global_position = Vector3(40 + time, 30, 5)
		game().pause_game()
		game().return_to_worlds()
		check(await home_again(), "left: back where we were")
		check(game()._selected_shortcut().get("shortcut", {}).get("id") == ids.lac, "on the line of the shortcut")
		check(str(Folders.read(there.path_join("mondes/Lac/joueur.json")).get("position")).contains(str(40 + time)), "what was played is saved there")
	check(mine == photo(here.path_join("mondes")), "and nothing has changed in the worlds of here")
	# Un autre programme tient la position du joueur : elle ne s'enregistre pas, et la liste d'ici le dit.
	select_link(ids.lac)
	game().open_selected_world()
	if not await wait_for(world_open, 90000):
		check(false, "opened a third time")
		return
	var held := there.path_join("mondes/Lac/joueur.json")
	assert(Essais.dedans(held, trial))
	var sign := trial.path_join("tenu.txt")
	var pid := OS.create_process("powershell.exe", ["-NoProfile", "-Command", "$f=[IO.File]::Open('%s','Open','Read','None'); Set-Content -LiteralPath '%s' oui; Start-Sleep 60" % [held.replace("/", "\\"), sign.replace("/", "\\")]])
	check(await wait_for(func() -> bool: return FileAccess.file_exists(sign)), "(held)")
	game().active_world.player.global_position = Vector3(60, 30, 5)
	game().pause_game()
	game().return_to_worlds()
	check(await home_again() and game().list_message.text.contains("Lac") and game().list_message.text.contains("pas enregistré"), "not saved: said once back: " + game().list_message.text)
	OS.kill(pid)
	# Il ne rend le fichier qu'une fois vraiment arrêté.
	check(await wait_for(func() -> bool: return FileAccess.open(held, FileAccess.READ) != null), "(free again)")
	check(str(Folders.read(held).get("position")).contains("41"), "and what was saved before is still there")

func _check_other_versions() -> void:
	var before := photo(past.path_join("mondes"))
	select_link(ids.vieux)
	game().open_selected_world()
	check(game().page == "copies_question" and game().question_message.text.contains(OLDER) and answers().has("Le copier ici") and Instances.going.is_empty(), "never opened with another version of the game: it says where it is")
	answer("Le copier ici")
	check(game().page == "worlds" and game()._tree().worlds.any(func(item: Dictionary) -> bool: return item.name == "Vieux") and photo(past.path_join("mondes")) == before, "or a copy here; the true one does not change: " + game().list_message.text)
	select_link(ids.futur)
	game().open_selected_world()
	check(game().page == "copies_question" and not answers().has("Le copier ici"), "from a newer version: no copy offered, it would lose things: %s" % [answers()])
	game().leave_question()
	await process_frame

func _check_arrange() -> void:
	var app := game()
	var tree: RefCounted = app._tree()
	check(not tree.create_folder("", "Vacances").is_empty() and not tree.create_folder("", "Autre").is_empty(), "two folders")
	app.refresh_world_list()
	var world := photo(there.path_join("mondes"))
	select_link(ids.lac)
	app.arrange_selected()
	check(app.page == "arrange" and app.arrange_message.text.contains("raccourci"), "a shortcut is put away like a world")
	put_in("Vacances")
	check(app.page == "worlds" and select_link(ids.lac) < 0 and app.list_message.text.contains("Vacances"), "it is not here any more")
	var index := select("dossier:Vacances") if app.FOLDER_ENTRY == "dossier:" else select(app.FOLDER_ENTRY + "Vacances")
	check(app.world_marks[index].text == "1 raccourci", "the folder does not say « vide »: " + app.world_marks[index].text)
	app.enter_folder("Vacances")
	check(select_link(ids.lac) == 0, "it is in there")
	app.arrange_folder("Vacances")
	app.arrange_name.text = "Été"
	app.confirm_arrange()
	app.enter_folder("Été")
	check(select_link(ids.lac) == 0, "the folder changes its name: it follows")
	app.enter_folder("", app.FOLDER_ENTRY + "Été")
	app.request_delete()
	check(not app._tree().folders.any(func(folder: Dictionary) -> bool: return folder.path == "Été") and select_link(ids.lac) > 0, "the folder deleted: the shortcut comes up, never lost")
	check(world == photo(there.path_join("mondes")), "the true world never moves")

# Son instance copiée dans l'explorateur, puis l'original déplacé : le joueur dit laquelle.
func _check_which() -> void:
	var twin := Instances.root.path_join("Aventure copie")
	var moved := Instances.root.path_join("Aventure déplacée")
	copy(there, twin)
	check(move(there, moved), "(copied, then moved)")
	game().read_folders_again()
	var index := select_link(ids.lac)
	check(game().world_marks[index].text == "en double" and game().open_button.text == "Dire lequel" and not game().open_button.disabled, "two may be the right one: nothing is guessed")
	game().open_selected_world()
	check(answers().size() == 2, "the choice: %s" % [answers()])
	answer("déplacée")
	check(game().page == "worlds" and game().world_marks[select_link(ids.lac)].place == "Aventure déplacée", "chosen: the shortcut leads there from now on")
	there = moved

func _check_delete() -> void:
	var app := game()
	select(ids.maison)
	app.request_delete()
	check(app.page == "delete" and app.delete_message.text.contains("raccourcis") and app.delete_message.text.contains("Aventure déplacée"), "before a true world goes, where its shortcuts are: " + app.delete_message.text)
	app.cancel_world_action()
	check(not app._tree().find_world(ids.maison).is_empty(), "cancelled: it is still here")
	var world := photo(there.path_join("mondes"))
	var file := link_to(ids.lac)
	select_link(ids.lac)
	app.request_delete()
	check(app.page == "copies_question" and app.question_message.text.contains("Seulement le raccourci") and app.question_choices.get_child(0).icon == MenuImages.texture("launcher_corbeille"), "the question before removing a shortcut")
	answer("Enlever")
	check(not FileAccess.file_exists(file) and link_to(ids.lac).is_empty() and world == photo(there.path_join("mondes")) and app.page == "worlds", "only its small file is gone, never the world")

# --- Dans OrbMeka Bureau ---

func tile(asked: ColorRect, index: int) -> Button:
	return asked.pair.get_child(index)

func fake(id: String, name: String) -> Dictionary:
	return {"id": id, "name": name, "place": "Mes mondes", "version": "0.1.3.10", "made": "0.1.3.10", "versions": "0.1.3.10", "lost": false}

func place(path: String, name: String, version: String) -> Dictionary:
	return {"path": path, "name": name, "version": version, "image": "launcher_instance", "shows": Shortcuts.shown_in(version)}

func before_old() -> Dictionary:
	return place("c", "Très ancienne", "0.1.3.3")

func tab(asked: ColorRect, start: String) -> void:
	var button: Button = asked.rows.find_children("*", "Button", true, false).filter(func(each: Button) -> bool: return each.text.begins_with(start) and not each.is_queued_for_deletion())[0]
	button.button_pressed = true
	button.pressed.emit()

# D'où → vers où, tel qu'écrit entre les deux images.
func ends(asked: ColorRect) -> Array:
	return asked.rows.find_children("*", "Label", true, false).filter(func(label: Label) -> bool: return not label.is_queued_for_deletion() and label.get_parent() is VBoxContainer and not asked._world_panel.is_ancestor_of(label)).map(func(label: Label) -> String: return label.text)

func _check_questions() -> void:
	var asked: ColorRect = Questions.new()
	root.add_child(asked)
	var done := []
	var worlds := {"a": [fake("1", "Lac")], "b": [fake("2", "Mer"), fake("3", "Port")], "vide": [], "": [fake("9", "Vieux")], "c": [fake("4", "Pont")]}
	var a := place("a", "A", Shortcuts.SHOWN_SINCE)
	var b := place("b", "B", "0.1.3.10")
	var old := place("", Instances.MAIN, "0.1.3.5")
	var before := place("c", "C", "0.1.3.1")
	var ask := func(here: Dictionary, others: Array) -> void: asked.ask_copy(here, others, func(path: String) -> Array: return worlds[path], func(from: String, to: String, picked: Dictionary, link: bool) -> void: done.append([from, to, picked.keys(), link]))
	ask.call(b, [old, a])
	check(asked.title.text == "Copier des mondes : « B » → « A »" and ends(asked) == ["B", "version du jeu 0.1.3.10", "A", "version du jeu " + Shortcuts.SHOWN_SINCE], "which way it goes, and the version of the game of each one; the old versions of the game are not chosen first: %s" % [ends(asked)])
	check(tile(asked, 0).accessibility_name.begins_with("Copier") and tile(asked, 1).accessibility_name.begins_with("Raccourci") and asked.pair.visible and not asked.buttons.get_child(0).visible, "two pictures: a copy, or a shortcut")
	tile(asked, 1).pressed.emit()
	check(done.is_empty() and asked.visible and asked.message.text == "Cocher d'abord un monde.", "nothing ticked: said, and nothing is done")
	asked._shown[1][0].button_pressed = true
	tile(asked, 1).pressed.emit()
	ask.call(b, [a, old])
	asked._shown[0][0].button_pressed = true
	tile(asked, 0).pressed.emit()
	check(done == [["b", "a", ["3"], true], ["b", "a", ["2"], false]] and not asked.visible, "each one does its own thing: %s" % [done])
	# Dans l'autre sens.
	ask.call(b, [a, old])
	tab(asked, "Apporter des mondes dans « B »")
	await process_frame
	check(asked.title.text == "Copier des mondes : « A » → « B »" and asked._shown.size() == 1 and asked._shown[0][1].id == "1", "the other way: the worlds of the other one, brought here")
	tile(asked, 1).pressed.emit()
	check(done.back() == ["a", "b", ["1"], true], "brought here: %s" % [done.back()])
	ask.call(place("vide", "Neuve", "0.1.3.10"), [place("vide", "Autre", "0.1.3.10"), b, old])
	check(asked.title.text == "Copier des mondes : « B » → « Neuve »" and asked._shown.size() == 2, "an empty one: straight to « Apporter », from the first one that has worlds")
	asked._shown[0][0].button_pressed = true
	tab(asked, Instances.MAIN)
	check(asked._ticked.keys() == [""] and not asked.pair.visible and asked.buttons.get_child(0).text == "Copier dans « Neuve »" and asked.text.text.contains("seulement des copies"), "from the old versions of the game: only copies, and it is said; what was ticked elsewhere is not taken along")
	asked.buttons.get_child(0).pressed.emit()
	check(done.back() == ["", "vide", ["9"], false], "which copies")
	# Vers une instance trop ancienne : c'est elle qui est nommée, pas le monde.
	ask.call(b, [before, old])
	check(ends(asked)[3] == "▲ version du jeu 0.1.3.1" and asked.pair.visible, "too old: its version stands out")
	asked._shown[0][0].button_pressed = true
	check(asked._warning.visible and asked._warning.text.contains("« C » est dans la version du jeu 0.1.3.1, trop ancienne pour « Mer »") and asked._shown[0][0].tooltip_text.contains("« C » est dans la version du jeu 0.1.3.1, trop ancienne pour ce monde"), "the instance is too old, not the world too new: " + asked._warning.text)
	ask.call(before, [b, old])
	check(not asked.pair.visible and asked.text.text.contains("« C » doit être en version du jeu " + Folders.SINCE), "its own worlds: only copies, and why")
	# Des statistiques illisibles : ce n'est pas la version de l'instance.
	worlds.b[0].lost = true
	ask.call(b, [a])
	asked._shown.filter(func(each: Array) -> bool: return each[1].id == "2")[0][0].button_pressed = true
	check(asked._warning.visible and asked._warning.text.contains("« Mer » : ses statistiques ne se lisent pas") and not asked._warning.text.contains("trop ancienne"), "unreadable statistics: said, and no version is blamed: " + asked._warning.text)
	check(asked._shown.filter(func(each: Array) -> bool: return each[1].id == "2")[0][0].tooltip_text.contains("statistiques"), "under the mouse too")
	worlds.b[0].lost = false
	# Où un raccourci se verra.
	ask.call(b, [a])
	check(not asked.text.text.contains("Instances"), "a version of the game that shows them: nothing more to say")
	ask.call(a, [b])
	check(asked.pair.visible and asked.text.text.contains("0.1.3.10") and asked.text.text.contains("dans « Instances »"), "one that does not: where they will be seen: " + asked.text.text)
	ask.call(b, [])
	check(not asked.pair.visible if is_instance_valid(asked.pair) and not asked.pair.is_queued_for_deletion() else true, "no other instance: nothing to choose")
	asked.close()
	check(["0.1.3.4", "0.1.3.9", "0.1.3.10", "", "?"].all(func(version: String) -> bool: return not Shortcuts.shown_in(version)) and [Shortcuts.SHOWN_SINCE, "0.1.3.12", "0.1.4", "0.2"].all(func(version: String) -> bool: return Shortcuts.shown_in(version)), "the versions of the game that show them")
	asked.free()

func _in_the_desk() -> void:
	# Un autre programme que le jeu : il n'est dans aucune instance.
	Instances._stay_in("")
	Desk.forced = true
	root.add_child(load("res://scenes/start.tscn").instantiate())
	await process_frame
	screen().open("instances")
	await process_frame
	var page: Control = screen().instances_page
	var launcher: Control = screen().launcher_page
	check(page != null and launcher != null, "OrbMeka Bureau, on « Instances »")
	await _desk_older(page, launcher)
	await _desk_shown(page, launcher)
	_desk_plays()
	var at := screen()
	root.remove_child(at)
	at.free()
	await process_frame
	Instances.leave_desk()
	Desk.forced = null

func texts(node: Node) -> Array:
	return node.find_children("*", "", true, false).filter(func(part: Node) -> bool: return (part is Button or part is Label or part is RichTextLabel) and part.is_visible_in_tree()).map(func(part: Node) -> String: return part.text)

# Cocher « Lac » dans la question « Nouvelle instance ».
func tick_lake(asked: ColorRect) -> void:
	var from: Array = asked.rows.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button.text == Instances.name_of(there))
	from.back().button_pressed = true
	from.back().pressed.emit()
	asked._shown.filter(func(each: Array) -> bool: return each[1].id == ids.lac)[0][0].button_pressed = true

# 1. Une instance dans une version du jeu qui ne les montre pas : le bureau les montre lui-même, sous elle (choix de l'utilisateur, 28.12).
func _desk_older(page: Control, launcher: Control) -> void:
	Instances.trash(next)
	var asked: ColorRect = page.questions
	var world := photo(there)
	launcher.ask_new_instance("0.1.3.10", "instances", asked)
	asked.name_field.text = "Comme avant"
	tick_lake(asked)
	check(asked.pair.visible and tile(asked, 0).button_pressed and not asked.text.visible, "a new instance in 0.1.3.10: the same choice, a copy unless the other is chosen")
	tile(asked, 1).pressed.emit()
	check(asked.text.text.contains("dans « Instances »"), "a shortcut: where it will be seen: " + asked.text.text)
	tile(asked, 0).pressed.emit()
	asked.buttons.get_child(0).pressed.emit()
	await wait_for(func() -> bool: return not launcher.busy())
	await process_frame
	var made := Instances.root.path_join("Comme avant")
	check(Folders.scan(made).worlds.size() == 1 and Shortcuts.list(made).is_empty() and not DirAccess.dir_exists_absolute(Shortcuts.folder(made)), "it gets a copy")
	check(page.link_rows.values().all(func(row: Dictionary) -> bool: return not row.line.is_queued_for_deletion()) and not page.link_rows.keys().any(func(file: String) -> bool: return file.begins_with(made + "/")), "no shortcut: no line under it")
	# Un raccourci, depuis la page.
	page.copy_worlds(made)
	tab(asked, "Apporter des mondes dans « Comme avant »")
	await process_frame
	tab(asked, "%s · " % Instances.name_of(there))
	for each: Array in asked._shown:
		each[0].button_pressed = each[1].id == ids.vallee
	tile(asked, 1).pressed.emit()
	var links := Shortcuts.list(made)
	check(links.size() == 1 and page.status.text.contains("1 raccourci") and page.link_rows.has(links[0].file), "brought in as a shortcut, and its line is right there: " + page.status.text)
	var row: Dictionary = page.link_rows[links[0].file]
	var said := texts(row.line)
	check(said == ["Vallée", "raccourci · dans « %s »" % Instances.name_of(there)] or said[1] == "raccourci · dans « %s »" % Instances.name_of(there), "its name, and where the true world is: %s" % [said])
	check(row.line.get_parent().get_parent().get_index() == page.rows[made].row.get_parent().get_index() + 1, "just under its instance")
	# Jouer : l'instance du vrai monde, et elle seule.
	var went := []
	page.launcher_page.instance_chosen.connect(func(_moved: bool, then: String) -> void: went.append([Instances.chosen, then]), CONNECT_ONE_SHOT)
	var chosen := Instances.chosen
	row.play.pressed.emit()
	check(asked.visible and asked.text.text.contains("« %s »" % Instances.name_of(there)) and asked.text.text.contains("Mes mondes") and went.is_empty(), "before playing: which instance opens, and where to find the world in the game: " + asked.text.text)
	asked.close()
	check(Instances.chosen == chosen, "nothing changes when closed")
	# Renommé depuis : la question dit le nom que montre la ligne.
	var kept: String = links[0].name
	Folders.write(links[0].file, Folders.read(links[0].file).merged({"nom": "Son nom d'avant"}, true))
	page.fill()
	page.link_rows[links[0].file].remove.pressed.emit()
	check(asked.title.text == "Enlever le raccourci « %s » ?" % kept, "the name of the line, not the one noted long ago: " + asked.title.text)
	asked.close()
	Folders.write(links[0].file, Folders.read(links[0].file).merged({"nom": kept}, true))
	# Déplier un dossier ne relit pas tout ; un vrai changement, si.
	page._links_read.essai = true
	page.fill("", true)
	check(page._links_read.has("essai"), "unfolding: nothing is read again")
	page.fill()
	check(not page._links_read.has("essai"), "anything else: read again")
	# Introuvable, puis enlevé : le vrai monde ne bouge jamais.
	var away := there + " ailleurs"
	check(move(there, away) or true, "(its instance is renamed in the explorer)")
	page.fill()
	check(page.link_rows.has(links[0].file) and not page.link_rows[links[0].file].play.disabled, "renamed in the explorer: still found")
	move(away, there)
	page.fill()
	page.link_rows[links[0].file].remove.pressed.emit()
	check(asked.visible and asked.text.text.contains("Seulement le raccourci"), "asked first: " + asked.title.text)
	asked.buttons.get_child(0).pressed.emit()
	check(Shortcuts.list(made).is_empty() and page.status.text == "Raccourci enlevé." and page.link_rows.keys().all(func(file: String) -> bool: return not file.begins_with(made + "/")), "gone, and its line too: " + page.status.text)
	check(world == photo(there), "nothing is written in the instance of the true world")
	# Une instance d'avant la 0.1.3.4 : aucun raccourci ne peut y mener ; son monde est copié, jamais oublié.
	var version := Instances.version_of(there)
	Instances._note(there, {"version": "0.1.3.3"})
	launcher.ask_new_instance("0.1.3.10", "instances", asked)
	asked.name_field.text = "D'une ancienne"
	asked.linked = true
	tick_lake(asked)
	check(not asked.pair.visible, "only worlds from before 0.1.3.4: no choice, they are copied")
	asked.buttons.get_child(0).pressed.emit()
	await wait_for(func() -> bool: return not launcher.busy())
	await process_frame
	var second := Instances.root.path_join("D'une ancienne")
	check(Folders.scan(second).worlds.size() == 1 and Shortcuts.list(second).is_empty(), "its world is there, copied: " + Instances.news)
	Instances._note(there, {"version": version})
	Instances.trash(second)
	asked.ask_instance("0.1.3.10", "Neuve", 40, [], "", [], "", [place("a", "A", "0.1.3.10"), before_old()], func(path: String) -> Array: return [fake("1", "Lac")] if path == "a" else [fake("4", "Pont")], func(_a: String, _b: String, _c: Array, _d: String, _e: bool) -> String: return "")
	asked._shown[0][0].button_pressed = true
	check(asked.pair.visible, "from another one: the choice is there")
	tile(asked, 1).pressed.emit()
	tab(asked, "Très ancienne")
	asked._shown[0][0].button_pressed = true
	check(asked.pair.visible and asked.text.text.contains("Les mondes de « Très ancienne » seront copiés"), "both: which ones will be copied is said: " + asked.text.text)
	asked.close()
	# Beaucoup : repliés, pour que la page reste lisible.
	for index in range(6):
		Folders.write(Shortcuts.folder(made).path_join("n%d%s" % [index, Shortcuts.ENDING]), {"format": 1, "monde": "inconnu%d" % index, "instance": "2020-01-01T00:00:00", "nom": "Monde %d" % index, "instance_nom": "?", "vient_de": "?", "place": "?", "dossier": ""})
	page.fill()
	var under := func() -> int: return page.link_rows.keys().filter(func(file: String) -> bool: return file.begins_with(made + "/")).size()
	var fold: Button = page.list.get_child(page.rows[made].row.get_parent().get_index() + 1).get_child(0)
	check(under.call() == 0 and fold.accessibility_name == "6 raccourcis de mondes", "six of them: one line, folded")
	fold.pressed.emit()
	check(under.call() == 6 and page.link_rows.values().filter(func(each: Dictionary) -> bool: return each.play.disabled).size() >= 6, "unfolded; their worlds are nowhere: nothing to play, only to remove")
	for link: Dictionary in Shortcuts.list(made):
		Shortcuts.remove(link)
	page.fill()

# 2. Une instance dans la première version du jeu qui les montre, plus récente que ce programme : pareil, sans rien d'autre à installer.
func _desk_shown(page: Control, launcher: Control) -> void:
	check(Launcher.older(Launcher.current_version(), Shortcuts.SHOWN_SINCE) or Launcher.current_version() == Shortcuts.SHOWN_SINCE or Shortcuts.shown_in(Launcher.current_version()), "(this program: %s)" % Launcher.current_version())
	var asked: ColorRect = page.questions
	var world := photo(there)
	var target := Instances.create(Instances.root, "Famille", Shortcuts.SHOWN_SINCE)
	var before := photo(target)
	page.fill()
	page.copy_worlds(there)
	for button: Button in asked.rows.find_children("*", "Button", true, false):
		if button.text.begins_with("Famille · "):
			button.pressed.emit()
	for each: Array in asked._shown:
		each[0].button_pressed = each[1].id == ids.lac
	check(asked.pair.visible and not asked.buttons.get_child(0).visible, "an instance that shows them: the choice appears on its own")
	tile(asked, 1).pressed.emit()
	check(Shortcuts.list(target).size() == 1 and Folders.scan(target).worlds.is_empty() and page.status.text.contains("1 raccourci"), "a shortcut instead of a copy: " + page.status.text)
	var after := photo(target)
	after.erase(Shortcuts.list(target)[0].file.trim_prefix(target + "/"))
	check(after == before, "one small file more in that instance, and nothing else")
	page.remove(there)
	check(asked.text.text.contains("Famille") and asked.text.text.contains("raccourcis"), "before an instance goes, where the shortcuts to it are: " + asked.text.text)
	asked.close()
	launcher.ask_new_instance(Shortcuts.SHOWN_SINCE, "instances", asked)
	check(not asked.pair.visible, "nothing ticked: no choice to make")
	asked.name_field.text = "Toute neuve"
	tick_lake(asked)
	check(asked.pair.visible and tile(asked, 0).button_pressed and not tile(asked, 1).button_pressed, "a world ticked: a copy, unless the other is chosen")
	tile(asked, 1).pressed.emit()
	check(tile(asked, 1).button_pressed and not tile(asked, 0).button_pressed, "a shortcut, then")
	asked.buttons.get_child(0).pressed.emit()
	check(await wait_for(func() -> bool: return not launcher.busy()), "made")
	await process_frame
	var made := Instances.root.path_join("Toute neuve")
	check(Instances.is_instance(made) and Shortcuts.list(made).size() == 1 and Folders.scan(made).worlds.is_empty(), "a new instance, with a shortcut and no copy")
	check(world == photo(there), "nothing is written in the instance of the true world")

# 3. Les jeux déjà publiés ne connaissent ni les visites ni de nouveaux mots : le bureau les lance comme avant, et le raccourci ne les gêne pas.
func _desk_plays() -> void:
	check(Instances.going.is_empty() and Instances.here.is_empty(), "the desk never visits: that is only for the game")
	var words := FileAccess.get_file_as_string("res://scripts/launcher/instances.gd").get_slice("static func launch(", 1).get_slice("\nstatic func ", 0)
	check(words.contains("engine + [\"--\", PLAY])") and not words.contains("going") and not words.contains("visit") and Instances.PLAY == "--jouer", "the games are launched with the same single word")
	# Un raccourci laissé dans une instance en 0.1.3.10 (revenue d'une version plus récente) : elle se lit pareil, un monde en moins ni en plus.
	var old := Instances.root.path_join("Comme avant")
	var worlds := photo(old.path_join("mondes"))
	var index := FileAccess.get_md5(old.path_join("worlds.json"))
	check(not Shortcuts.make(old, there, ids.vallee).is_empty(), "(a shortcut in 0.1.3.10) " + Shortcuts.last_error)
	check(Folders.scan(old).worlds.size() == 1 and photo(old.path_join("mondes")) == worlds and FileAccess.get_md5(old.path_join("worlds.json")) == index and Instances.version_of(old) == "0.1.3.10" and Instances.worlds_settled(old, "0.1.3.10"), "nothing of what that version reads has changed")
