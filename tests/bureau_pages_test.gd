extends "res://tests/bureau_ecran_test.gd"
# 0.1.3.10 (#458, #313) : « Stockage » et « Rapport de plantage » à leur place dans OrbMeka Bureau (start_screen.gd, desk_options.gd) : le bouton des paramètres, où mènent ses
# images, « Tout sauvegarder » ; un plantage montré tout seul, une fois, à l'ouverture et au retour d'une partie ; « Relancer », et les réglages légers pour cette fois seulement.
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
	var page: Control = screen.option_pages.start
	page.storage_button.pressed.emit()
	check(page.storage_page.is_visible_in_tree() and not page.scroll.visible and screen.options_top.text == "Stockage", "« Stockage », in the settings of the desk")
	check(await wait_for(func() -> bool: return not page.storage_page.found.is_empty()), "measured")
	await key(KEY_ESCAPE)
	check(screen.page == "options" and page.scroll.visible and page.storage_button.has_focus() and screen.options_top.text == Start.DESK_TITLE, "Escape: the settings again")
	await key(KEY_ESCAPE)
	check(screen.page == "start", "then the desk")
	screen.open_options("start")
	page.open_storage()
	page.storage_page.go.emit("instances", other)
	check(screen.page == "instances" and screen.instances_page.picked == other and screen.instances_page.rows[other].row.has_focus(), "Mondes: its instance is shown")
	page.storage_page.go.emit("trash", "")
	check(screen.page == "trash", "the Poubelle")
	page.storage_page.go.emit("launcher", Instances.chosen)
	check(screen.page == "launcher", "the launcher of this instance")
	await wait_for(func() -> bool: return not screen.launcher_page.busy())
	page.storage_page.go.emit("launcher", other)
	await wait_for(func() -> bool: return Instances.chosen == other and is_instance_valid(current_scene) and current_scene.page == "launcher")
	screen = current_scene
	check(Instances.chosen == other and screen.page == "launcher", "the launcher of another one: we go in")
	await wait_for(func() -> bool: return not screen.launcher_page.busy())
	screen.open_options("start")
	page = screen.option_pages.start
	page.open_storage()
	page.storage_page.save_button.pressed.emit()
	var launcher: Control = screen.launcher_page
	check(screen.page == "launcher" and await wait_for(func() -> bool: return launcher.worlds.is_visible_in_tree() and words_in(launcher.worlds).contains("Où ranger tes sauvegardes ?")), "« Tout sauvegarder »: the one of the launcher, which asks where, the first time")
	var box := trial.path_join("sauvegardes")
	DirAccess.make_dir_recursive_absolute(box)
	check(ZipBackup.set_place(box).is_empty(), "a place of this trial")
	screen.open_options("start")
	page.open_storage()
	page.storage_page.save_button.pressed.emit()
	check(await wait_for(func() -> bool: return words_in(launcher.worlds).contains("Tout est sauvegardé"), 20000) and Folders.names_in(ZipBackup.place(), true).filter(func(file: String) -> bool: return file.ends_with(".zip")).size() == 1, "then the zip is there")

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
