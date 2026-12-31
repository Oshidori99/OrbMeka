extends SceneTree
# 0.1.4.1 (#529) : « Mes mondes », trier et filtrer (scripts/menus/world_sort.gd, world_sort_bar.gd) : chaque critère dans les deux sens, plusieurs niveaux, ce qui
# manque, les filtres, « Tous les dossiers », le réglage gardé, 500 mondes. Et surtout : aucun fichier ne change. Tout dans un dossier d'essai.
const Essais = preload("res://tools/essais.gd")
const Sort = preload("res://scripts/menus/world_sort.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Shelves = preload("res://scripts/world/world_shelves.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const HERE := "0.1.4"
var checks := 0
var failures := 0
var app: Control
var bar: RefCounted
var trial := ""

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
	root.size = Vector2i(1280, 720)
	trial = ProjectSettings.globalize_path(Essais.du_test("tri_mondes"))
	_check_rules()
	_check_levels()
	_check_filter()
	_check_kept()
	await _check_page()
	await _check_main_game()
	await _check_many()
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "verification never captures pointer")
	print("RESULT: %d world sorting checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# --- Les règles, sans rien à l'écran ---

func world(name: String, played := "", created := "", seconds: Variant = null, version := "", mode := Catalog.GAME_CREATIVE) -> Dictionary:
	var stats := {}
	for each: Array in [["derniere_ouverture", played], ["version_creation", version]]:
		if not each[1].is_empty():
			stats[each[0]] = each[1]
	if seconds != null:
		stats.temps_de_jeu = seconds
	return Sort.facts(name, mode, created, stats)

# levels : ["nom", "partie-"…] (« - » : descendant). Rend l'ordre des mondes, en lettres.
func sorted(worlds: Array, levels: Array) -> String:
	var sort := Sort.new()
	sort.state.tri = Sort.levels_from(levels.map(func(each: String) -> Dictionary: return {"par": each.trim_suffix("-"), "sens": Sort.DOWN if each.ends_with("-") else Sort.UP}))
	return "".join(sort.order(worlds).map(func(index: int) -> String: return char(97 + index)))

func _check_rules() -> void:
	var names := ["Monde 10", "monde 2", "Été", "zèbre", "eau", "Œuf", "Monde 2 bis", "Abri"].map(func(name: String) -> Dictionary: return world(name))
	check(sorted(names, ["nom"]) == "hecbgafd", "names: no capitals nor accents, 2 before 10: " + sorted(names, ["nom"]))
	check(sorted(names, ["nom-"]) == "dfagbceh", "names, Z to A: " + sorted(names, ["nom-"]))
	var dates := ["2026-12-24T18:05:00", "", "2026-12-24T09:00:00", "2025-01-31T23:59:59", "abîmé", "2026-12-30T00:00:00", "2026-13-45T00:00:00"]
	for each: Array in [["partie", dates.map(func(date: String) -> Dictionary: return world("m", date))], ["creation", dates.map(func(date: String) -> Dictionary: return world("m", "", date))]]:
		check(sorted(each[1], [each[0]]) == "dcafbeg" and sorted(each[1], [each[0] + "-"]) == "facdbeg", "%s: both ways, an unknown or damaged date last each time" % each[0])
	var times := [3600.0, 60, null, 0.0, 7200.5, "deux heures", -5.0, NAN].map(func(seconds: Variant) -> Dictionary: return world("m", "", "", seconds))
	check(sorted(times, ["temps"]) == "dbaecfgh" and sorted(times, ["temps-"]) == "eabdcfgh", "time played: both ways, never played is 0, unknown is last")
	var versions := ["0.1.10", "0.1.9", "", "0.1.3", "0.1.3.10", "0.1.3.9", "bizarre", "0.0.9.61"].map(func(version: String) -> Dictionary: return world("m", "", "", null, version))
	check(sorted(versions, ["version"]) == "hdfebacg" and sorted(versions, ["version-"]) == "abefdhcg", "versions compared by numbers, both ways, unknown last")
	check(world("m", "", "", null, "0.1.4").version == "0.1.4" and Sort.facts("m", "", "", {"version_ouverture": "0.1.4", "version_monde": "0.1.4"}).version.is_empty(), "the version is the one which made the world, never guessed from the last one which opened it")
	check(sorted([world("b"), world("a"), world("b")], []) == "abc" and sorted([world("Été"), world("ete"), world("ÉTÉ")], ["nom"]) == "abc" and sorted([world("Été"), world("ete"), world("ÉTÉ")], ["nom-"]) == "abc", "no level: the same order; the same everywhere: the order of before, both ways")
	check(Sort.new().order([]).is_empty(), "no world, no trouble")

func _check_levels() -> void:
	# a et b : le même jour, à une autre heure ; c un autre jour.
	var days := [world("Zoo", "2026-12-24T08:00:00", "", 100.0, "0.1.4"), world("Abri", "2026-12-24T20:00:00", "", 110.0, "0.1.3.9"), world("Lac", "2026-12-20T10:00:00", "", 500.0, "0.1.4")]
	check(sorted(days, ["partie-"]) == "bac" and sorted(days, ["partie-", "nom"]) == "bac" and sorted(days, ["partie-", "nom-"]) == "abc", "a date alone: to the second; followed by a level: by day")
	check(sorted(days, ["temps", "nom"]) == "bac" and sorted(days, ["temps"]) == "abc", "the time played, followed by a level: by minute, as it is shown")
	check(sorted(days, ["version-", "partie-", "nom"]) == "acb" and sorted(days, ["version", "partie", "nom"]) == "bca", "three levels")
	var six := [world("b", "2026-01-01T10:00:00", "2025-01-01T10:00:00", 60.0, "0.1.4"), world("a", "2026-01-01T11:00:00", "2025-01-01T11:00:00", 61.0, "0.1.4"), world("c", "", "2025-01-01T09:00:00", 62.0, "0.1.4"), world("a", "2026-01-01T09:00:00", "2025-01-01T12:00:00", 63.0, "0.1.4")]
	check(sorted(six, ["version", "creation", "temps", "partie", "nom"]) == "bdac", "five levels, all of them the same but the last; one unknown date is last of its group: " + sorted(six, ["version", "creation", "temps", "partie", "nom"]))
	check(sorted(six, ["version", "creation-", "temps-", "partie-", "nom-"]) == "abdc", "each its own way; unknown still last: " + sorted(six, ["version", "creation-", "temps-", "partie-", "nom-"]))
	var sort := Sort.new()
	for i in range(7):
		sort.add_level()
	check(sort.state.tri.map(func(level: Dictionary) -> String: return level.par) == Sort.CRITERIA.keys() and sort.free_criteria().is_empty(), "each criterion once at most")
	sort.move_level(3, 1)
	check(sort.state.tri[1].par == "temps" and sort.state.tri[2].par == "partie", "a level goes before another")
	sort.remove_level(0)
	check(sort.state.tri.size() == 4 and sort.state.tri[0].par == "temps", "a level goes away")
	sort.turn(0)
	check(sort.state.tri[0].sens == Sort.UP and sort.state.tri[1].sens == Sort.DOWN, "one turns, the others do not")
	sort.choose(0, "version")
	check(sort.state.tri[0].par == "version" and sort.state.tri[3] == {"par": "temps", "sens": Sort.UP} and sort.state.tri.size() == 4, "a criterion already taken: they swap, each keeps its way")
	sort.choose(1, "nom")
	check(sort.state.tri[1] == {"par": "nom", "sens": Sort.UP}, "a free one: its usual way")

func _check_filter() -> void:
	var now := "2027-01-01T12:00:00"
	var sort := Sort.new()
	var finds := func(facts: Dictionary) -> bool: return sort.suits(facts, now)
	check(not sort.filtering() and finds.call(world("x")), "no filter at first: everything")
	sort.set_filter("nom", " ETE ")
	check(finds.call(world("Mon été")) and not finds.call(world("Hiver")) and sort.filters() == 1, "a part of the name, no capitals nor accents")
	sort.set_filter("mode", Catalog.GAME_SURVIVAL)
	check(not finds.call(world("Été")) and finds.call(world("Été", "", "", null, "", Catalog.GAME_SURVIVAL)) and sort.filters() == 2, "filters add up")
	sort.clear_filter()
	sort.set_filter("version", "0.1.4")
	check(finds.call(world("m", "", "", null, "0.1.4")) and not finds.call(world("m", "", "", null, "0.1.4.1")) and not finds.call(world("m")), "one version")
	sort.set_filter("version", Sort.UNKNOWN)
	check(finds.call(world("m")) and not finds.call(world("m", "", "", null, "0.1.4")), "the worlds whose version is unknown")
	sort.clear_filter()
	check(not sort.filtering(), "all of them removed at once")
	sort.set_filter("nom", "   ")
	check(not sort.filtering() and sort.filters() == 0, "only spaces: no filter")
	var cases := {"2027-01-01T00:00:01": ["jour", "semaine", "mois"], "2026-12-31T23:59:00": ["semaine", "mois"], "2026-12-25T12:00:01": ["semaine", "mois"], "2026-12-25T11:00:00": ["mois"],
		"2026-12-02T12:00:00": ["mois"], "2026-12-02T11:59:00": ["ancien"], "2020-02-29T00:00:00": ["ancien"], "2027-05-05T00:00:00": ["semaine", "mois"], "": [Sort.UNKNOWN]}
	for played: String in cases:
		var fits: Array = (Sort.PLAYED.keys() + [Sort.UNKNOWN]).filter(func(wanted: String) -> bool: return Sort.suits_played(played, wanted, now))
		check(fits == cases[played], "last played « %s », on January 1st: %s" % [played, str(fits)])
	check(Sort.versions_in(["0.1.9", "0.1.10", "", "0.1.9"].map(func(version: String) -> Dictionary: return world("m", "", "", null, version))) == ["0.1.10", "0.1.9", Sort.UNKNOWN], "the versions there are, the latest first, then the unknown")

func _check_kept() -> void:
	var settings := Settings.new(trial.path_join("garde/reglages.json"))
	var sort := Sort.new()
	sort.read(settings)
	check(sort.state.tri.is_empty() and not FileAccess.file_exists(Sort.path_of(settings)), "nothing kept yet: the order of before, and no file")
	sort.add_level()
	sort.add_level()
	sort.turn(1)
	sort.set_filter("nom", "lac")
	sort.state.partout = true
	check(sort.keep(settings), "kept")
	var again := Sort.new()
	again.read(Settings.new(trial.path_join("garde/reglages.json")))
	check(again.state.tri == sort.state.tri and not again.filtering() and not again.state.partout, "the next time: the sorting is there, never a filter nor « all the folders »")
	var path := Sort.path_of(settings)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	data.merge({"plus_tard": 3}, true)
	data.tri.append_array([{"par": "couleur", "sens": "montant"}, "quoi ?", {"par": "nom"}, {"par": "temps", "sens": 12}])
	write(path, JSON.stringify(data))
	again.read(settings)
	check(again.state.tri.map(func(level: Dictionary) -> String: return level.par) == ["nom", "partie", "temps"] and again.state.tri[2].sens == Sort.DOWN, "what this version does not know is passed over")
	again.keep(settings)
	check(JSON.parse_string(FileAccess.get_file_as_string(path)).plus_tard == 3.0, "and what a later version added stays")
	write(path, "{ abîmé")
	again.read(settings)
	check(again.state.tri.is_empty(), "a damaged file: the order of before")
	check(Sort.path_of(Settings.new()).ends_with("/tri-des-mondes.json") and Sort.path_of(Settings.new()).begins_with("user://parametres/"), "the player's: a file of its own, with the other settings")

# --- La page ---

func write(path: String, words: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(words)
	file.close()

func file_prints(folder: String, inside := "", result := {}) -> Dictionary:
	for name in DirAccess.get_files_at(folder.path_join(inside)):
		result[inside.path_join(name)] = FileAccess.get_md5(folder.path_join(inside).path_join(name)) + str(FileAccess.get_modified_time(folder.path_join(inside).path_join(name)))
	for name in DirAccess.get_directories_at(folder.path_join(inside)):
		result[inside.path_join(name) + "/"] = ""
		file_prints(folder, inside.path_join(name), result)
	return result

func start(catalog: RefCounted, settings: String) -> void:
	app = load("res://scenes/main.tscn").instantiate()
	app.settings = Settings.new(trial.path_join(settings))
	app.catalog = catalog
	root.add_child(app)
	current_scene = app
	app._world_asked = true
	await process_frame
	app.show_page("worlds")
	bar = app.world_sorter

func stop() -> void:
	root.remove_child(app)
	app.free()
	await process_frame

func names() -> Array:
	return app.world_names.duplicate()

func press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)
	await process_frame

func choose_in(menu: MenuButton, words: String) -> void:
	menu.about_to_popup.emit()
	var popup := menu.get_popup()
	for index in range(popup.item_count):
		if popup.get_item_text(index) == words:
			popup.index_pressed.emit(index)
			return
	check(false, "« %s » offered in %s" % [words, str(items_of(menu))])

func items_of(menu: MenuButton) -> Array:
	menu.about_to_popup.emit()
	return range(menu.get_popup().item_count).map(func(index: int) -> String: return menu.get_popup().get_item_text(index))

func ago(days: float) -> String:
	return Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_datetime_string(Time.get_datetime_string_from_system()) - days * 86400.0))

# stats : ce que dit statistiques.json ; {} : pas de fichier (un très vieux monde).
func make(tree: RefCounted, place: String, name: String, mode: String, stats: Dictionary, old := false) -> String:
	var options := Generation.defaults()
	if old:
		options.version = Generation.VERSION - 1
	tree.create_in = place
	var id: String = tree.create_world(name, "123", Catalog.MODE_DEFAULT, false, options).id
	tree.create_in = ""
	tree.set_game_mode(id, mode)
	var folder: String = tree.world_folder(id)
	if stats.is_empty():
		DirAccess.remove_absolute(folder.path_join("statistiques.json"))
	else:
		Catalog.WorldMetadata.write_stats(folder, stats)
	return id

func stats(version: String, days: float, minutes: float) -> Dictionary:
	return {"version_creation": version, "version_ouverture": HERE, "version_monde": HERE, "derniere_ouverture": ago(days), "ouvertures": 1, "temps_de_jeu": minutes * 60.0}

func _check_page() -> void:
	var data := trial.path_join("Instance")
	write(data.path_join("instance.json"), "{\"version\": \"0.1.4\", \"rangement\": 1}")
	var tree: RefCounted = Shelves.open(data.path_join("worlds.json"))
	for path: String in ["Souvenirs", "Souvenirs/Été", "Souvenirs/Été/Plage", "Vide", "Vieux"]:
		tree.create_folder(Folders.parent_of(path), path.get_file())
	tree.set_old("Vieux", Folders.MAIN)
	var survival := Catalog.GAME_SURVIVAL
	var creative := Catalog.GAME_CREATIVE
	var lake := make(tree, "", "Lac", creative, stats("0.1.4", 0.0, 10))
	make(tree, "", "Monde 10", survival, stats("0.1.3.9", 3.0, 200))
	var two := make(tree, "", "monde 2", survival, stats("0.1.3.10", 20.0, 5))
	make(tree, "", "Très vieux", creative, {})
	make(tree, "Souvenirs", "Château", creative, stats("0.1.3.9", 90.0, 1000))
	var beach := make(tree, "Souvenirs/Été/Plage", "Île", survival, stats("0.1.2.4", 1.0, 30))
	make(tree, "Vieux", "Ancien", creative, stats("0.0.9.8", 200.0, 3), true)
	write(data.path_join("mondes/Souvenirs/Cassé/monde.json"), "{ abîmé")
	write(data.path_join("mondes/Souvenirs/Cassé/joueur.json"), "{}")
	tree.reload()
	await start(tree, "page/reglages.json")
	# Ce que l'affichage écrit de lui-même une première fois (la liste des mondes) l'est maintenant.
	app.show_page("worlds")
	var before := file_prints(data)
	var usual := ["Souvenirs", "Vide", "Vieux", "Lac", "Monde 10", "monde 2", "Très vieux"]
	check(names() == usual and not bar.strip.visible and not bar.panels.trier.visible and not bar.panels.filtrer.visible, "at first, exactly the usual order, and nothing more on the page: " + str(names()))
	check(bar.sort_button.is_visible_in_tree() and bar.filter_button.is_visible_in_tree() and bar.sort_button.icon != null and bar.sort_button.tooltip_text == "Trier" and bar.filter_button.tooltip_text == "Filtrer" and bar.sort_button.text.is_empty(), "two buttons, each a picture, its name when hovered")

	# Trier, à la souris.
	bar.sort_button.pressed.emit()
	check(bar.panels.trier.visible and not bar.panels.filtrer.visible and bar.levels.is_empty() and bar.add_button.has_focus() and bar.add_button.icon != null, "« Trier »: only the button that adds a level")
	bar.add_button.pressed.emit()
	check(names() == ["Souvenirs", "Vide", "Vieux", "Lac", "monde 2", "Monde 10", "Très vieux"] and bar.levels.size() == 1 and bar.sort_button.text == "1", "a first level, by name: folders stay first, worlds follow: " + str(names()))
	bar.levels[0].sens.pressed.emit()
	check(names().slice(3) == ["Très vieux", "Monde 10", "monde 2", "Lac"] and bar.levels[0].sens.tooltip_text == "De Z à A" and bar.levels[0].sens.has_focus(), "a click turns it, and the keyboard stays there")
	choose_in(bar.levels[0].par, "Dernière partie")
	check(names().slice(3) == ["Lac", "Monde 10", "monde 2", "Très vieux"], "the last played first; unknown last")
	bar.levels[0].sens.pressed.emit()
	check(names().slice(3) == ["monde 2", "Monde 10", "Lac", "Très vieux"], "and unknown is still last the other way")
	choose_in(bar.levels[0].par, "Version de création")
	check(names().slice(3) == ["Lac", "monde 2", "Monde 10", "Très vieux"], "0.1.3.10 after 0.1.3.9: " + str(names()))
	bar.add_button.pressed.emit()
	bar.add_button.pressed.emit()
	choose_in(bar.levels[2].par, "Temps de jeu")
	check(bar.sort.state.tri.map(func(level: Dictionary) -> String: return level.par) == ["version", "nom", "temps"] and bar.sort_button.text == "3", "three levels")
	bar.levels[1].avant.pressed.emit()
	check(bar.sort.state.tri.map(func(level: Dictionary) -> String: return level.par) == ["nom", "version", "temps"] and bar.levels[0].avant.disabled and names().slice(3) == ["Lac", "monde 2", "Monde 10", "Très vieux"], "one goes before the other; the first has nowhere to go")
	bar.levels[0].enlever.pressed.emit()
	check(bar.levels.size() == 2 and bar.levels[0].enlever.has_focus(), "one goes away")
	check(app._selected_world_id() == "" or not app.open_button.disabled, "the line stays chosen")
	app.world_list.select(names().find("monde 2"))
	app._update_world_actions()
	bar.levels[0].sens.pressed.emit()
	check(app._selected_world_id() == two, "the world chosen stays chosen, wherever it goes")

	# Le réglage gardé ; tout enlever.
	await stop()
	check(FileAccess.file_exists(trial.path_join("page/reglages-tri-des-mondes.json")), "the sorting is kept in its own file")
	tree = Shelves.open(data.path_join("worlds.json"))
	await start(tree, "page/reglages.json")
	check(bar.sort.state.tri.map(func(level: Dictionary) -> String: return level.par) == ["version", "temps"] and names().slice(3) == ["Monde 10", "monde 2", "Lac", "Très vieux"], "the next time the game opens: sorted the same way: " + str(names()))
	bar.sort_button.pressed.emit()
	bar.clear_sort_button.pressed.emit()
	check(names() == usual and bar.levels.is_empty() and bar.sort_button.text.is_empty(), "all of it removed at once: the usual order again")

	# Filtrer.
	bar.filter_button.pressed.emit()
	check(bar.panels.filtrer.visible and not bar.panels.trier.visible and bar.name_field.has_focus() and bar.count_label.text == "4 mondes", "« Filtrer »: another panel, the first one closes")
	bar.name_field.text = "MONDE"
	bar.name_field.text_changed.emit("MONDE")
	check(names() == ["Monde 10", "monde 2"] and bar.count_label.text == "2 mondes sur 4" and bar.clear_filter_button.is_visible_in_tree() and bar.filter_button.text == "1", "typing: what matches, and it says how many: " + bar.count_label.text)
	bar.name_field.text_changed.emit("été")
	check(names() == ["Vide"].slice(1) and app.list_message.text.begins_with("Aucun monde ne correspond"), "nothing found: said simply: " + str(names()) + app.list_message.text)
	check(app.open_button.disabled and app.delete_button.disabled, "and nothing can be done to a line that is not there")
	bar.name_field.text_changed.emit("ile")
	check(names() == ["Souvenirs"] and app.world_marks[0].text == "1 trouvé" and app.list_message.text.begins_with("Rien ici") and bar.count_label.text == "0 monde sur 4", "in a folder inside a folder: the folder is shown, with how many")
	bar.name_field.text_changed.emit("vieux")
	check(names() == ["Vieux", "Très vieux"], "a name finds the folders too")
	await press(KEY_ESCAPE)
	check(app.page == "worlds" and names() == usual and bar.name_field.text.is_empty() and bar.panels.filtrer.visible, "Escape first erases what is written")
	await press(KEY_ESCAPE)
	check(app.page == "worlds" and not bar.panels.filtrer.visible and bar.filter_button.has_focus(), "then it closes the panel")
	bar.filter_button.pressed.emit()
	bar.mode_buttons[survival].pressed.emit()
	check(names() == ["Souvenirs", "Monde 10", "monde 2"] and bar.mode_buttons[survival].button_pressed, "Survival only: " + str(names()))
	bar.mode_buttons[creative].pressed.emit()
	check(names() == ["Souvenirs", "Vieux", "Lac", "Très vieux"] and not bar.mode_buttons[survival].button_pressed, "Creative only: " + str(names()))
	bar.mode_buttons[creative].pressed.emit()
	check(names() == usual, "a second click: both")
	check(items_of(bar.version_button) == ["Toutes", "0.1.4", "0.1.3.10", "0.1.3.9", "0.1.2.4", "0.0.9.8", "Inconnue"], "only the versions which are here: " + str(items_of(bar.version_button)))
	choose_in(bar.version_button, "0.1.3.9")
	check(names() == ["Souvenirs", "Monde 10"] and bar.version_button.text.contains("0.1.3.9"), "one version: " + str(names()))
	choose_in(bar.version_button, "Inconnue")
	check(names() == ["Souvenirs", "Très vieux"] and app.world_marks[0].text == "1 trouvé", "the version unknown (the damaged one too, in its folder)")
	choose_in(bar.version_button, "Toutes")
	check(items_of(bar.played_button) == ["Toutes", "Aujourd'hui", "7 jours", "30 jours", "Plus ancien", "Inconnue"], "when it was last played")
	for each: Array in [["Aujourd'hui", ["Lac"]], ["7 jours", ["Souvenirs", "Lac", "Monde 10"]], ["30 jours", ["Souvenirs", "Lac", "Monde 10", "monde 2"]], ["Plus ancien", ["Souvenirs", "Vieux"]], ["Inconnue", ["Souvenirs", "Très vieux"]]]:
		choose_in(bar.played_button, each[0])
		check(names() == each[1], "« %s »: %s" % [each[0], str(names())])
	choose_in(bar.played_button, "30 jours")
	bar.mode_buttons[survival].pressed.emit()
	bar.name_field.text_changed.emit("2")
	check(names() == ["monde 2"] and bar.filter_button.text == "3", "three filters together")

	# L'un ne touche jamais l'autre.
	var filter: Dictionary = bar.sort.state.filtre.duplicate()
	bar.sort_button.pressed.emit()
	bar.add_button.pressed.emit()
	check(bar.sort.state.filtre == filter and names() == ["monde 2"] and bar.strip.visible and bar.count_label.text == "1 monde sur 4", "sorting does not touch the filter, which still shows")
	var levels: Array = bar.sort.state.tri.duplicate(true)
	bar.clear_filter_button.pressed.emit()
	check(bar.sort.state.tri == levels and not bar.sort.filtering() and names().slice(3) == ["Lac", "monde 2", "Monde 10", "Très vieux"], "removing the filter does not touch the sorting")
	bar.clear_sort_button.pressed.emit()

	# Tous les dossiers.
	bar.everywhere_button.pressed.emit()
	check(names() == ["Lac", "Monde 10", "monde 2", "Très vieux", "Château", "Île", "Ancien", "Cassé"] and bar.count_label.text == "8 mondes" and bar.everywhere_button.button_pressed, "all the folders: one flat list, the safe versions too: " + str(names()))
	check(app.line_places[beach] == "Souvenirs/Été/Plage" and app.world_list.get_item_text(5) == "Île", "each with its folder")
	bar.sort_button.pressed.emit()
	bar.sort_button.pressed.emit()
	bar.add_button.pressed.emit()
	choose_in(bar.levels[0].par, "Temps de jeu")
	check(names() == ["Château", "Monde 10", "Île", "Lac", "monde 2", "Ancien", "Très vieux", "Cassé"], "the sorting goes through all of them: " + str(names()))
	bar.filter_button.pressed.emit()
	bar.mode_buttons[survival].pressed.emit()
	check(names() == ["Monde 10", "Île", "monde 2"] and bar.count_label.text == "3 mondes sur 8", "the filter too, and the count follows")
	app.world_list.select(1)
	app._update_world_actions()
	check(app._selected_world_id() == beach and not app.open_button.disabled and not app.move_button.disabled, "a world from another folder is opened or put away as from its own")
	bar.clear_filter_button.pressed.emit()
	app.world_list.select(names().find("Cassé"))
	app._update_world_actions()
	check(app.open_button.disabled and app.duplicate_button.disabled, "one that cannot be opened there cannot be opened from here either")
	app.path_box.get_child(0).pressed.emit()
	check(not bar.sort.state.partout and names().size() == 7, "a click on the path: this folder again")
	bar.clear_sort_button.pressed.emit()
	app.enter_folder("Souvenirs")
	bar.everywhere_button.pressed.emit()
	check(names().size() == 8, "from a folder: still all of them")
	app.open_button.grab_focus()
	app.leave_worlds()
	check(app.page == "home", "« Retour » from there: home")
	app.show_page("worlds")
	check(names().size() == 8 and bar.strip.visible, "coming back: it still says so")
	bar.everywhere_button.pressed.emit()
	check(names() == ["Été", "Château", "Cassé"], "this folder again: " + str(names()))
	check(file_prints(data) == before, "sorted, filtered, flat: not one file, folder nor date changed")

	# Une ligne qui doit se voir n'est jamais cachée par le filtre.
	app.enter_folder("")
	bar.choose_filter("nom", "lac")
	app.request_new_folder()
	app.folder_name_field.text = "Tout neuf"
	app.confirm_new_folder()
	check(app._selected_folder() == "Tout neuf" and not bar.sort.filtering() and bar.name_field.text.is_empty(), "a folder just made shows, and the filter goes")
	bar.choose_filter("nom", "lac")
	app.refresh_world_list(lake)
	check(names() == ["Lac"] and app._selected_world_id() == lake, "a world the filter shows: the filter stays")
	bar.clear_filter()
	bar.set_everywhere(true)
	app.request_new_folder()
	app.folder_name_field.text = "Un autre"
	app.confirm_new_folder()
	check(app._selected_folder() == "Un autre" and not bar.sort.state.partout, "a folder made from « all the folders »: back to where it is")
	# Un monde rangé pendant un tri : lui seul bouge, et là où l'on a dit.
	bar.sort.state.tri = Sort.levels_from([{"par": "temps", "sens": Sort.UP}, {"par": "nom", "sens": Sort.UP}])
	bar.show()
	var places: Dictionary = tree.places.duplicate()
	app.refresh_world_list(two)
	app.arrange_selected()
	app.arrange_to = "Vide"
	app.confirm_arrange()
	places[two] = "Vide"
	check(tree.places == places and app._selected_world_id() == "" or tree.places == places, "putting a world away with a sorting on: only that one moves")
	# Un réglage qui ne s'écrit pas : dit, et rien d'autre ne casse.
	var held := FileAccess.open(trial.path_join("page/reglages-tri-des-mondes.json"), FileAccess.READ)
	bar.toggle("trier")
	bar.add_button.pressed.emit()
	held = null
	check(bar.sort.state.tri.size() == 3, "another program holds the file: sorted all the same")
	await _check_looks()
	await stop()

# Très grand texte, petite fenêtre, sombre et clair : tout reste dans la page.
func _check_looks() -> void:
	for theme: String in ["dark", "light"]:
		app.settings.values.theme_mode = theme
		for size: Vector2i in [Vector2i(1280, 720), Vector2i(800, 600)]:
			root.size = size
			for text: float in [18.0, 32.0]:
				app.settings.values.text_px = text
				app.apply_appearance()
				for name: String in ["trier", "filtrer"]:
					bar.opened = name
					bar.show()
					for i in 4:
						await process_frame
					var wide: float = app.world_list.get_global_rect().end.x
					var outside: Array = bar.panels[name].find_children("*", "Control", true, false).filter(func(control: Control) -> bool: return control.is_visible_in_tree() and control.get_global_rect().end.x > wide + 1.0)
					check(outside.is_empty() and app.world_list.size.y >= app.SCROLL_MIN_HEIGHT - 1.0, "« %s », %s, %d × %d, text %d: all of it in the page" % [name, theme, size.x, size.y, text])
	root.size = Vector2i(1280, 720)

# Le jeu principal, le Web : une liste sans vrais dossiers.
func _check_main_game() -> void:
	var catalog := Catalog.new(trial.path_join("principal/worlds.json"), trial.path_join("principal/mondes"))
	for each: Array in [["Beta", 5.0], ["alpha", 50.0], ["Gamma", 1.0]]:
		var id: String = catalog.create_world(each[0], "1").id
		Catalog.WorldMetadata.write_stats(catalog.world_folder(id), stats("0.1.4", each[1], each[1]))
	await start(catalog, "principal/reglages.json")
	app.show_page("worlds")
	var before := file_prints(trial.path_join("principal/mondes"))
	var usual := names()
	check(not app.real_folders and usual.size() == 3 and bar.sort_button.is_visible_in_tree(), "the main game and the Web: the same two buttons")
	bar.sort_button.pressed.emit()
	bar.add_button.pressed.emit()
	check(names() == ["alpha", "Beta", "Gamma"] and not bar.everywhere_button.is_visible_in_tree(), "sorted there too, without folders to go through: " + str(names()))
	bar.choose_filter("nom", "ga")
	check(names() == ["Gamma"] and not app.open_button.disabled, "and filtered")
	bar.clear_filter()
	bar.clear_sort_button.pressed.emit()
	check(names() == usual and file_prints(trial.path_join("principal/mondes")) == before, "the usual order again, and no file changed")
	await stop()
	# Un seul monde : rien à trier.
	catalog = Catalog.new(trial.path_join("un/worlds.json"), trial.path_join("un/mondes"))
	catalog.create_world("Seul", "1")
	await start(catalog, "un/reglages.json")
	check(names() == ["Seul"] and not bar.sort_button.visible and not bar.filter_button.visible, "only one world: no button")
	await stop()

# --- 500 mondes ---

func took(words: String, action: Callable, times := 5) -> float:
	var best := INF
	for i in times:
		var start_at := Time.get_ticks_usec()
		action.call()
		best = minf(best, (Time.get_ticks_usec() - start_at) / 1000.0)
	print("MESURE %s : %.1f ms" % [words, best])
	return best

func _check_many() -> void:
	var data := trial.path_join("Beaucoup")
	write(data.path_join("instance.json"), "{\"version\": \"0.1.4\", \"rangement\": 1}")
	for number in range(500):
		var name := "Monde %d" % ((number * 37) % 500)
		var place := data.path_join("mondes").path_join(["", "Un", "Un/Deux", "Trois"][number % 4]).path_join(name)
		var item := {"id": str(1000 + number), "name": name, "seed": number, "created": ago(number), "game_mode": Catalog.GAME_SURVIVAL if number % 3 == 0 else Catalog.GAME_CREATIVE, "generation": Generation.defaults()}
		write(place.path_join("monde.json"), JSON.stringify(Catalog.Store.base_data(item)))
		if number % 10 != 0:
			write(place.path_join("statistiques.json"), JSON.stringify(stats("0.1.%d" % (number % 12), number % 90, (number * 7) % 300)))
	var tree: RefCounted = Shelves.open(data.path_join("worlds.json"))
	await start(tree, "beaucoup/reglages.json")
	app.show_page("worlds")
	check(tree.worlds.size() == 500 and names().size() == 127, "500 worlds in four folders")
	var before := file_prints(data)
	took("500 mondes, la liste de ce dossier (125)", func() -> void: app.refresh_world_list(""))
	bar.sort.state.partout = true
	took("500 mondes, tous les dossiers, sans tri", func() -> void: app.refresh_world_list(""))
	bar.sort.state.tri = Sort.levels_from([{"par": "version", "sens": Sort.DOWN}, {"par": "partie", "sens": Sort.DOWN}, {"par": "nom", "sens": Sort.UP}])
	took("500 mondes, tous les dossiers, trois niveaux", func() -> void: app.refresh_world_list(""))
	check(names().size() == 500, "all of them")
	var again := took("changer un niveau (rien n'est relu)", func() -> void:
		bar.sort.turn(0)
		bar.show())
	var letter := took("taper une lettre (rien n'est relu)", func() -> void:
		bar.choose_filter("nom", "mond" if bar.sort.state.filtre.nom != "mond" else "monde"))
	check(names().size() == 500, "all of them have it in their name")
	took("taper un nom qui en trouve peu", func() -> void:
		bar.choose_filter("nom", "monde 49" if bar.sort.state.filtre.nom != "monde 49" else "monde 48"))
	check(names().size() == 11, "« monde 48 », « monde 480 »…: " + str(names().size()))
	bar.clear_filter()
	bar.sort.state.partout = false
	app.refresh_world_list("")
	took("dans ce dossier, chercher aussi dans ses dossiers", func() -> void:
		bar._known = {}
		bar._inside = {}
		app._shelves().forget_versions()
		bar.choose_filter("version", "0.1.5" if bar.sort.state.filtre.version != "0.1.5" else "0.1.7"), 2)
	check(file_prints(data) == before, "500 worlds sorted and filtered: not one file changed")
	# Le PC de l'utilisateur seulement : l'Action GitHub est bien plus lente.
	if not OS.has_environment("GITHUB_ACTIONS"):
		check(again < 250.0 and letter < 250.0, "with 500 worlds, a letter or a level is quick")
	await stop()
