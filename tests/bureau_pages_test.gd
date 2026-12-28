extends "res://tests/bureau_ecran_test.gd"
# 0.1.3.10 (#458, #313) : « Stockage » et « Rapport de plantage » à leur place dans OrbMeka Bureau (start_screen.gd, desk_options.gd) : le bouton des paramètres, où mènent ses
# boutons, « Tout sauvegarder », la question en quittant (0.1.3.11, #492) ; l'apparence du bureau (#485) ; un plantage montré tout seul, une fois, à l'ouverture et au retour d'une partie ; « Relancer », et les réglages légers pour cette fois seulement.
# Les pages elles-mêmes : tests/stockage_test.gd et plantage_test.gd.
const Reports = preload("res://scripts/launcher/crash_report.gd")
const ZipBackup = preload("res://scripts/launcher/zip_backup.gd")

func _run() -> void:
	root.size = Vector2i(1280, 720)
	trial_name = "bp%d" % OS.get_process_id()
	trial = ProjectSettings.globalize_path(Essais.ROOT).path_join(trial_name)
	var real := OS.get_environment("APPDATA")
	Essais.dossier(trial_name)
	var usual := Start.settle
	Start.settle = func() -> String: return ""
	Reports.ask_windows = func(_journal: String, _query: String) -> String: return ""
	if Launcher.supported():
		await _check_storage()
		await _check_leaving()
		await _check_look()
		await _check_versions_wanted()
		await _check_crash_at_start()
		await _check_relaunch()
		await _check_crash_after_game()
	forget()
	Reports.ask_windows = Callable()
	Start.settle = usual
	Desk.forced = null
	Desk.words = PackedStringArray()
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	print("RESULT: %d desk page checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _check_storage() -> void:
	await open_program(pc("stockage"))
	var other := Instances.create("", "Souvenirs", current, Instances.FRESH)
	screen.open_options("start")
	check(not screen.option_pages.start.find_children("*", "Button", true, false).any(func(each: Button) -> bool: return each.text == "Stockage"), "« Stockage » is only on the desk, not in its settings")
	screen.open("start")
	screen.tiles.storage.pressed.emit()
	var page: Control = screen.storage_page
	check(screen.page == "storage" and page.is_visible_in_tree() and screen.header.words.text == "Stockage " + Desk.APPS.storage and root.title.ends_with("Stockage"), "the desk leads to « Stockage », an application of its own")
	check(await wait_for(func() -> bool: return not page.found.is_empty()), "measured")
	await key(KEY_ESCAPE)
	check(screen.page == "start", "Escape: the desk")
	screen.tiles.storage.pressed.emit()
	page.go.emit("trash", "")
	check(screen.page == "trash", "the Poubelle")
	screen.open("storage")
	page.go.emit("launcher", Instances.chosen)
	check(screen.page == "launcher" and screen.launcher_page.tab == "installed", "the launcher of this instance, on its installed versions")
	await wait_for(func() -> bool: return not screen.launcher_page.busy())
	screen.open("start")
	screen.open("launcher")
	screen.launcher_page.show_tab("play")
	screen.open("start")
	screen.open("launcher")
	check(screen.launcher_page.tab == "play", "only when « Stockage » leads there")
	await wait_for(func() -> bool: return not screen.launcher_page.busy())
	screen.open("storage")
	page.go.emit("launcher", other)
	await wait_for(func() -> bool: return Instances.chosen == other and is_instance_valid(current_scene) and current_scene.page == "launcher")
	screen = current_scene
	check(Instances.chosen == other and screen.page == "launcher" and screen.launcher_page.tab == "installed", "the launcher of another one: we go in, on the same tab")
	await wait_for(func() -> bool: return not screen.launcher_page.busy())
	screen.open("storage")
	screen.storage_page.back_up_wanted.emit()
	var launcher: Control = screen.launcher_page
	check(screen.page == "launcher" and await wait_for(func() -> bool: return launcher.worlds.is_visible_in_tree() and words_in(launcher.worlds).contains("Où ranger tes sauvegardes ?")), "« Tout sauvegarder »: the one of the launcher, which asks where, the first time")
	var box := trial.path_join("sauvegardes")
	DirAccess.make_dir_recursive_absolute(box)
	check(ZipBackup.set_place(box).is_empty(), "a place of this trial")
	screen.open("storage")
	screen.storage_page.back_up_wanted.emit()
	check(await wait_for(func() -> bool: return words_in(launcher.worlds).contains("Tout est sauvegardé"), 20000) and Folders.names_in(ZipBackup.place(), true).filter(func(file: String) -> bool: return file.ends_with(".zip")).size() == 1, "then the zip is there")
	launcher.worlds.close()

# En quittant « Stockage » après y avoir supprimé un monde : une question, une fois, par toutes les sorties.
func _check_leaving() -> void:
	await open_program(pc("quitter"))
	var names := ["Un", "Deux", "Trois", "Quatre", "Cinq"]
	var tree: RefCounted = load("res://scripts/world/world_tree.gd").new(Instances.index_of(Instances.chosen))
	for name: String in names:
		tree.create_world(name)
	screen.open("storage")
	var page: Control = screen.storage_page
	await _counted(page)
	page.choose("worlds")
	var bin: GDScript = load("res://scripts/launcher/trash_bin.gd")
	check(page.found.places.any(func(place: Dictionary) -> bool: return place.path == Instances.chosen and place["items"].worlds.size() == 5), "five worlds")
	# La flèche, puis « Garder ».
	await _throw(page, "Un")
	screen.storage_back.pressed.emit()
	check(screen.page == "storage" and page.questions.is_visible_in_tree() and words_in(page.questions).contains("est dans la Poubelle"), "the arrow: asked first: " + words_in(page.questions).left(120))
	press(page.questions, "Garder")
	check(screen.page == "start" and bin.items().size() == 1 and page.thrown.is_empty(), "« Garder »: the world stays in the Poubelle, and we leave")
	screen.open("storage")
	screen.open("start")
	check(screen.page == "start", "nothing more thrown: nothing asked")
	# Échap, puis « Vider » : seulement celui de cette visite.
	screen.open("storage")
	await _counted(page)
	await _throw(page, "Deux")
	await key(KEY_ESCAPE)
	check(screen.page == "storage" and page.questions.visible, "Escape: asked")
	press(page.questions, "Vider")
	check(screen.page == "start", "« Vider »: we leave at once")
	await wait_for(func() -> bool: return not page.busy)
	check(bin.items().map(func(item: Dictionary) -> String: return item.name) == ["Un"] and page.wrong.is_empty(), "only what was thrown during this visit is erased: " + str(bin.items().map(func(item: Dictionary) -> String: return item.name)))
	# Une autre page, puis la croix de la page et celle de Windows.
	screen.open("storage")
	await _counted(page)
	await _throw(page, "Trois")
	page.go.emit("trash", "")
	check(screen.page == "storage" and page.questions.visible, "to another page: asked")
	press(page.questions, "Garder")
	check(screen.page == "trash", "then there")
	screen.open("storage")
	await _counted(page)
	await _throw(page, "Quatre")
	screen.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(closed == 0 and page.questions.visible, "the cross of Windows: asked before it closes")
	press(page.questions, "Vider")
	check(await wait_for(func() -> bool: return closed == 1) and bin.items().size() == 2, "« Vider »: erased first, then closed")
	closed = 0
	await open_program(pc("quitter"))
	screen.open("storage")
	page = screen.storage_page
	page.choose("worlds")
	await _counted(page)
	# Demandé pendant que le monde s'en va encore.
	_ask(page, "Cinq")
	await wait_for(func() -> bool: return page.questions.visible)
	press(page.questions, "À la Poubelle")
	screen.open("start")
	check(screen.page == "storage" and not page.questions.visible, "while it is still going: we wait for it")
	check(await wait_for(func() -> bool: return page.questions.visible) and words_in(page.questions).contains("La vider maintenant"), "then the question")
	screen.quit()
	check(await wait_for(func() -> bool: return closed == 1) and bin.items().size() == 3, "closed again over the question: kept, never erased")

func _counted(page: Control) -> void:
	await wait_for(func() -> bool: return page._worker == null and not page.found.is_empty())

func _ask(page: Control, name: String) -> void:
	page.opened["worlds|" + Instances.chosen] = true
	page.choose("worlds")
	for key_of: String in page.rows:
		if page.rows[key_of].has("bin") and page.rows[key_of].bin.tooltip_text == "Supprimer : " + name:
			page.rows[key_of].bin.pressed.emit()
			return
	check(false, "« %s » has its bin" % name)

func _throw(page: Control, name: String) -> void:
	_ask(page, name)
	await wait_for(func() -> bool: return page.questions.visible)
	press(page.questions, "À la Poubelle")
	await _counted(page)
	check(page.thrown.size() == 1, "« %s » is in the Poubelle: %s" % [name, page.status.text])

# Sombre, clair, ou comme Windows (#485) : le choix du bureau ; la taille du texte suit toujours l'instance.
func _check_look() -> void:
	var Look: GDScript = load("res://scripts/menus/look.gd")
	Look.pretend("light")
	var home := pc("apparence")
	await open_program(home)
	var shown := func() -> Color: return screen.background.color
	var dark: Color = LauncherTheme.palette("dark").screen
	var light: Color = LauncherTheme.palette("light").screen
	check(Options.look() == "auto" and shown.call() == light and Options.LOOKS.keys() == Look.DESK_MODES, "« Automatique » at first: as Windows")
	put(Instances.data_of(Instances.chosen).path_join("parametres/video/affichage-et-qualite.json"), JSON.stringify({"theme_mode": "light", "text_px": 20}))
	screen.open("instances")
	# Les noms se lisent toujours : foncés sur clair, clairs sur foncé.
	var read := func() -> bool:
		var names: Array = screen.instances_page.list.find_children("*", "Label", true, false)
		return not names.is_empty() and names.all(func(label: Label) -> bool: return absf(label.get_theme_color("font_color").get_luminance() - shown.call().get_luminance()) > 0.3)
	var first: bool = read.call()
	Look.pretend("dark")
	check(shown.call() == dark and screen.settings.values.text_px == 20.0, "Windows changes: the screen follows, the size of the text is the instance's")
	check(first and read.call(), "the names of the instances on screen too")
	screen.open("start")
	screen.open_options("start")
	var page: Control = screen.option_pages.start
	check(page.look_buttons.auto.button_pressed and page.look_note.text == Options.LOOK_NOTES.auto, "said in its settings")
	page.look_buttons.light.pressed.emit()
	check(shown.call() == light and Folders.read(Options._file()).get(Options.LOOK) == "light" and screen.page == "options" and page.look_buttons.light.button_pressed, "« Clair »: at once, and kept")
	Look.pretend("light")
	Look.pretend("dark")
	check(shown.call() == light, "then Windows changes nothing")
	await open_program(home)
	check(shown.call() == light, "still there the next time")
	put(Options._file(), JSON.stringify({Options.LOOK: "rose", Options.CLOSES: false}))
	check(Options.look() == "auto" and Options.read(Options.CLOSES, true) == false, "written by hand: the usual one, the rest is read")
	Look.pretend("")

# « Réparer » mène aux versions d'OrbMeka Bureau.
func _check_versions_wanted() -> void:
	await open_program(pc("versions"))
	screen.choose("repair")
	var repair: Control = screen.option_pages.repair
	if not repair.has_signal("versions_wanted"):
		print("(repair_page.gd: versions_wanted is not there yet)")
		return
	await wait_for(func() -> bool: return not repair.working)
	repair.versions_wanted.emit()
	var page: Control = screen.option_pages.start
	check(screen.page == "options" and screen.options_of == "start" and page.versions_page != null and page.versions_page.is_visible_in_tree() and screen.options_top.text == Options.VERSIONS, "« Réparer » leads to « Versions d'OrbMeka Bureau »")
	await key(KEY_ESCAPE)
	check(screen.page == "options" and screen.options_of == "repair" and repair.is_visible_in_tree(), "and Escape leads back to it")
	await key(KEY_ESCAPE)
	screen.open_options("start")
	page.open_versions()
	await key(KEY_ESCAPE)
	check(screen.options_of == "start" and page.scroll.visible, "from the settings: back to the settings")

func leave(number: int) -> void:
	var now := int(Time.get_unix_time_from_system())
	put(Instances.data_of(Instances.default_instance(), true).path_join("launcher/partie-%d.txt" % number), JSON.stringify({"partie": "%d-%d" % [number, now - 1000 - number], "programme": number, "debut": now - 1000, "version": current,
		"carte": "Carte", "journal": ""}) + "\n" + JSON.stringify({"ouvert": "un monde en mode Survie", "monde": "Vallée", "enregistre": now - 90, "vu": now - 30}))

func _check_crash_at_start() -> void:
	var home := pc("plante")
	await open_program(home)
	await pause(200)
	check(screen.page == "start", "no crash: the desk")
	screen.tiles.crash.pressed.emit()
	check(screen.page == "crash" and screen.crash_page.empty.is_visible_in_tree() and screen.crash_back.has_focus(), "its page: nothing yet")
	leave(501)
	await open_program(home)
	check(await wait_for(func() -> bool: return screen.page == "crash"), "a crash since: shown by itself")
	check(screen.crash_page.crash.is_visible_in_tree() and screen.crash_page.again_button.has_focus() and screen.header.words.text.begins_with("Rapport de plantage"), "« Le jeu s'est arrêté », under its name")
	screen.crash_page.report_button.pressed.emit()
	await key(KEY_ESCAPE)
	check(screen.page == "crash" and screen.crash_page.crash.visible, "Escape from the report: the crash again")
	await key(KEY_ESCAPE)
	check(screen.page == "start", "then the desk")
	screen._restart()
	screen = current_scene
	await pause(400)
	check(screen.page == "start", "never twice")
	await open_program(home)
	await pause(400)
	check(screen.page == "start", "nor the next time")

func _check_relaunch() -> void:
	var home := pc("plante")
	leave(502)
	await open_program(home)
	await wait_for(func() -> bool: return screen.page == "crash")
	# Le vrai lancement s'arrête juste avant le programme : on regarde ce qu'il aurait donné.
	var ran := []
	var playing := [true]
	fake_game(playing)
	screen.launcher_page.run_version = func(version: String) -> int:
		ran.append([version, Launcher._lightly("0.1.3.10", [])])
		return 4242
	screen.crash_page.relaunch.emit(Instances.version_of(Instances.chosen), Instances.chosen, true)
	check(screen.page == "launcher" and await wait_for(func() -> bool: return not ran.is_empty()), "« Relancer en réglages légers »: by the launcher, like Jouer")
	check(ran == [[Instances.version_of(Instances.chosen), ["--", "--reglages-legers"]]], "with the word of the light settings: %s" % str(ran))
	playing[0] = false
	await wait_for(func() -> bool: return screen.launcher_page.child == -1 and not screen.launcher_page.busy())
	playing[0] = true
	screen.choose("play")
	await wait_for(func() -> bool: return ran.size() == 2)
	check(ran.size() == 2 and ran[1][1] == [], "the next one is normal")
	playing[0] = false
	await wait_for(func() -> bool: return screen.launcher_page.child == -1 and not screen.launcher_page.busy())
	screen._relaunch(Instances.version_of(Instances.chosen), Instances.chosen, false)
	await wait_for(func() -> bool: return ran.size() == 3)
	check(ran.size() == 3 and ran[2][1] == [], "« Relancer »: normal")
	# Pas lancé finalement.
	playing[0] = false
	await wait_for(func() -> bool: return screen.launcher_page.child == -1 and not screen.launcher_page.busy())
	Reports.light_once = true
	Start._light = true
	screen.open("start")
	await process_frame
	await process_frame
	check(not Reports.light_once, "given up: the next game is a normal one")
	# Une autre instance que celle où l'on est.
	var other := Instances.create("", "Ailleurs", current, Instances.FRESH)
	var before := Instances.chosen
	for version: String in [current, "0.1.3.9"]:
		put(Instances.versions_of(other).path_join(version).path_join("OrbMeka.exe"), "x")
	# Rangée entre-temps par un launcher plus récent : la raison se lit, et rien ne se lance ailleurs.
	var note := other.path_join("instance.json")
	var kept := FileAccess.get_file_as_string(note)
	var newer: Dictionary = JSON.parse_string(kept)
	newer.rangement = 99
	put(note, JSON.stringify(newer))
	ran.clear()
	screen.open("crash")
	screen._relaunch("0.1.3.9", other, false)
	await pause(300)
	screen = current_scene
	check(screen.page == "launcher" and Instances.chosen == before and ran.is_empty() and screen.launcher_page.worlds.is_visible_in_tree() and words_in(screen.launcher_page.worlds).contains("Ailleurs"), "another instance that refuses: the Launcher says why")
	screen.launcher_page.worlds.close()
	put(note, kept)
	# Elle a changé de version depuis : c'est celle du rapport qui se relance.
	screen.open("crash")
	playing[0] = true
	screen._relaunch("0.1.3.9", other, false)
	check(await wait_for(func() -> bool: return Instances.chosen == other and is_instance_valid(current_scene) and current_scene.page == "launcher"), "a crash in another instance: played there")
	screen = current_scene
	await wait_for(func() -> bool: return not ran.is_empty() or screen.launcher_page.worlds.visible)
	check(ran.all(func(each: Array) -> bool: return each[0] == "0.1.3.9") and (not ran.is_empty() or words_in(screen.launcher_page.worlds).contains("0.1.3.9")), "in the version of its report: %s %s" % [ran, words_in(screen.launcher_page.worlds)])
	playing[0] = false
	screen.launcher_page.worlds.close()
	await wait_for(func() -> bool: return screen.launcher_page.child == -1 and not screen.launcher_page.busy())
	# Demandé pendant que le launcher finit quelque chose : après, jamais perdu.
	playing[0] = true
	screen.launcher_page.child = 4242
	screen.open("crash")
	screen._relaunch("0.1.3.9", before, false)
	check(screen.page == "launcher" and Instances.chosen == other, "the launcher is busy: it waits")
	playing[0] = false
	check(await wait_for(func() -> bool: return Instances.chosen == before), "then it goes there")
	screen = current_scene
	screen.launcher_page.worlds.close()
	await wait_for(func() -> bool: return not screen.launcher_page.busy())

func _check_crash_after_game() -> void:
	for returns: bool in [true, false]:
		var home := pc("revient-%s" % returns)
		await open_program(home)
		Options.write(Options.CLOSES, false)
		Options.write(Options.RETURNS, returns)
		var playing := [true]
		var launched := fake_game(playing)
		screen.tiles.play.pressed.emit()
		await wait_for(func() -> bool: return not launched.is_empty())
		await pause(200)
		check(screen.page == "launcher", "during the game: nothing")
		leave(4242)
		playing[0] = false
		check(await wait_for(func() -> bool: return screen.page == "crash") and screen.crash_page.crash.is_visible_in_tree() and not screen._stays_small, "the game stopped at once: said when it is over (« Revenir » : %s)" % returns)
