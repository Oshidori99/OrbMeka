extends SceneTree
# 0.1.3.9 (#237, demandes de l'utilisateur) : sur Windows, le jeu est un programme à part d'OrbMeka Bureau. L'accueil l'ouvre, ou le propose une seule fois ; « Quitter
# le jeu », la croix et celle de Windows enregistrent, finissent ce qui est important (fenêtre réduite), disent ce qui a raté, puis ferment ; revenir au bureau en
# quittant, ou non. Et sur le Web, rien ne change. Tout dans un dossier d'essai ; aucun vrai bureau, rien d'Internet, et le jeu ne se ferme jamais pour de bon.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Versions = preload("res://scripts/launcher/desk_versions.gd")
const GameDoor = preload("res://scripts/launcher/game_door.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Leaving = preload("res://scripts/menus/leaving.gd")
const Zones = preload("res://scripts/terrain/world_zones.gd")
const Offer = preload("res://scripts/menus/desk_offer.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
const Essais = preload("res://tools/essais.gd")
var checks := 0
var failures := 0
var windows := OS.has_feature("windows")
var trial := ""
var real := OS.get_environment("APPDATA")
var app: Control
var number := 0
# Combien de fois le jeu s'est fermé, ou a été arrêté de force.
var closed := 0
var cut := 0

# Un monde qui s'enregistre lentement, ou pas du tout : seulement ce que leaving.gd et les menus lui demandent.
class SlowWorld extends Node3D:
	var save_folder := "essai"
	var held_file := ""
	var player := FakePlayer.new()
	var animals: Object = null
	var terrain_dirty := {}
	var dirty_zones := {}
	var loaded_zones := {}
	var save_error := ""
	var works := true
	var slow_ms := 0
	var saves := 0
	var settled := 0
	var menu_open := false
	var death_open := false
	var inventory_open := false
	var crafting_open := false
	var notebook_open := false
	var brush_open := false
	var map_open := false
	var gift_open := false
	var behind_loading := false
	var game_mode := "survival"
	# 0.1.4 (#196, #197) : ce que le menu Échap lui demande.
	var autosave_mode := "on"
	var saves_wait := false
	var saved_instant := 0.0

	func _init(zones := 0) -> void:
		add_child(player)
		for index in range(zones):
			terrain_dirty[Vector3i(index, 0, 0)] = true

	func _follow_folder() -> bool:
		return true

	func settle_all() -> void:
		settled += 1

	func _save_zone(zone: Vector3i) -> bool:
		OS.delay_msec(slow_ms)
		if works:
			terrain_dirty.erase(zone)
		return works

	func save_now(_kind := "") -> bool:
		saves += 1
		save_error = "" if works and terrain_dirty.is_empty() else "Sauvegarde impossible : regarde s'il reste de la place sur le disque."
		return save_error.is_empty()

	func close_inventory(_back := true) -> void:
		pass

	func close_crafting(_back := true) -> void:
		pass

class FakePlayer extends Node3D:
	var picking := false

	func release_controls() -> void:
		pass

	func resume_controls() -> void:
		pass

class FakeQuestions extends Control:
	var title := Label.new()

	func _init() -> void:
		title.text = "Tes anciens mondes sont dans cette instance ?"
		add_child(title)

# La page du launcher, ouverte par une question sur ses mondes (launcher_page.gd : busy_with, closing, wrong).
class FakeLauncher extends Control:
	var doing := ""
	var closing := false
	var wrong := ""
	var status := Label.new()
	var worlds := FakeQuestions.new()

	func _init() -> void:
		add_child(status)
		add_child(worlds)
		worlds.hide()

	func busy_with() -> String:
		return doing

class FakeStart extends Node:
	var launcher_page := FakeLauncher.new()

	func _init() -> void:
		add_child(launcher_page)

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func wait_for(done: Callable, most := 15000) -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < most:
		if done.call():
			return true
		await process_frame
	return false

func frames(count: int) -> void:
	for index in range(count):
		await process_frame

func put(path: String, words: String) -> void:
	assert(Essais.dedans(path, trial))
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(words)
	file.close()

func options() -> String:
	return Instances.own_settings("start").path_join("bureau.json")

func offered() -> String:
	return Versions.folder().path_join("propose.json")

# Un PC neuf, où le jeu vient de s'ouvrir ; web : pas d'instances, comme dans un navigateur.
func pc(web := false, words := []) -> void:
	number += 1
	var home := trial.path_join("pc%d" % number)
	DirAccess.make_dir_recursive_absolute(home.path_join(Instances.TAIL))
	OS.set_environment("APPDATA", home.replace("/", "\\") if windows else home)
	Instances.common = "" if web else home.path_join(Instances.TAIL)
	Instances.news = ""
	Desk.forced = false
	Desk.words = PackedStringArray(words)
	Versions.engine = []
	GameDoor._offered = false
	GameDoor._opened = -1

func open_game(at_start := false) -> void:
	await close_game()
	closed = 0
	cut = 0
	var place := trial.path_join("jeu%d" % number)
	app = load("res://scenes/main.tscn").instantiate()
	app.settings = Settings.new(place.path_join("reglages.json"))
	app.catalog = Catalog.new(place.path_join("mondes.json"))
	app.under_start = at_start
	root.add_child(app)
	current_scene = app
	app._world_asked = true
	if app.leaving != null:
		app.leaving.close = func() -> void: closed += 1
		check(app.leaving.from_godot, "started by Godot: it knows")
		app.leaving.from_godot = false
		app.leaving.cut = func() -> void: cut += 1
	await frames(2)

func close_game() -> void:
	paused = false
	AudioServer.set_bus_mute(0, false)
	if app != null:
		root.remove_child(app)
		app.queue_free()
		app = null
		await process_frame

# Le monde ouvert dans les menus, en jeu.
func enter(world: Node3D) -> Node3D:
	app.active_world = world
	app.add_child(world)
	app.page = "playing"
	app.menu_root.hide()
	return world

func leave_world() -> void:
	paused = false
	if is_instance_valid(app.active_world):
		app.active_world.free()
	app.active_world = null

# « Quitter le jeu », cette fois encore.
func again() -> void:
	closed = 0
	app.leaving.on = false
	app.leaving._held = false
	app.leaving.questions.close()
	app.leaving.set_process(true)
	AudioServer.set_bus_mute(0, false)
	paused = false

# OrbMeka Bureau est sur ce PC : l'invite de commandes de Windows, sous son nom. Elle écrit ce qu'on lui a donné.
func put_desk(then := "") -> String:
	var program := Versions.place()
	assert(Essais.dedans(program, trial))
	DirAccess.make_dir_recursive_absolute(program.get_base_dir())
	if windows:
		DirAccess.copy_absolute(OS.get_environment("ComSpec"), program)
	else:
		put(program, "bureau")
	var probe := program.get_base_dir().path_join("sonde.cmd")
	put(probe, "@echo %APPDATA%;%ORBMEKA_COMMUN%;%ORBMEKA_INSTANCE%;%* > \"%~dp0dit.tmp\"\r\n@move /y \"%~dp0dit.tmp\" \"%~dp0dit.txt\" > nul\r\n" + then)
	Versions.engine = ["/d", "/c", probe.replace("/", "\\")]
	return probe.get_base_dir().path_join("dit.txt")

# Ce qu'il a reçu : [APPDATA, ORBMEKA_COMMUN, ORBMEKA_INSTANCE, ses mots] ; vide : il ne s'est pas ouvert.
func said(file: String, most := 8000) -> Array:
	if not await wait_for(func() -> bool: return FileAccess.file_exists(file), most):
		return []
	var words := Array(FileAccess.get_file_as_string(file).strip_edges().replace("\\", "/").split(";"))
	DirAccess.remove_absolute(file)
	return words

func texts_of(node: Node) -> Array:
	return node.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button.is_visible_in_tree()).map(func(button: Button) -> String: return button.text)

# La question ou le travail montrés en quittant : son titre et sa suite ; "" : rien.
func shown() -> String:
	var asked: ColorRect = app.leaving.questions
	return asked.title.text + "\n" + asked.text.text if asked.visible else ""

# Une question : le jeu ne se ferme plus tout seul.
func asked() -> bool:
	return app.leaving.questions.visible and not app.leaving.questions.safe_button.disabled

func answer_with(words: String) -> void:
	for button: Button in app.leaving.questions.buttons.get_children():
		if button.text == words and not button.is_queued_for_deletion():
			button.pressed.emit()
			return
	check(false, "no button « %s »: %s" % [words, texts_of(app.leaving.questions)])

func _run() -> void:
	root.size = Vector2i(1280, 720)
	trial = ProjectSettings.globalize_path(Essais.du_test("jeu_direct"))
	await _check_web()
	await _check_home()
	await _check_download()
	if windows:
		await _check_open()
		await _check_return()
	await _check_setting()
	await _check_leave()
	await _check_slow()
	await _check_failed()
	await _check_other_work()
	await _check_true_world()
	await close_game()
	Desk.forced = null
	Desk.words = OS.get_cmdline_user_args()
	Versions.engine = []
	Instances.common = ""
	Instances.news = ""
	OS.set_environment("APPDATA", real)
	print("RESULT: %d direct game checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# --- Web, et tout ce qui n'est pas Windows ---

func _check_web() -> void:
	pc(true)
	await open_game()
	check(not GameDoor.on() and app.leaving == null and app.desk_offer == null and auto_accept_quit, "Web: none of this")
	check(app.launcher_button.text == "Aller au launcher" and app.launcher_button.is_visible_in_tree() and app.desk_button.tooltip_text == LauncherTheme.TO_DESK, "Web: « Aller au launcher », and the cross to the desk")
	check(not app.settings_pages.general.has(app.DESK_PAGE) and app.leave_cross == null, "Web: no setting about OrbMeka Bureau, no cross in the pause")
	Instances.news = "Une phrase."
	app.show_page("home")
	# 0.1.4.1 (#460) : sur le Web, seul « Mes réglages » écrit ici (start_screen.gd, change_person : quelqu'un qui n'a pas pu être supprimé).
	check(app.home_news.is_visible_in_tree() and app.home_news.text == "Une phrase." and Instances.news.is_empty(), "Web: what is left to say is on the home there too")
	app.show_page("worlds")
	app.show_page("home")
	check(not app.home_news.visible, "Web: said once")
	check(GameDoor.desk().is_empty() and not GameDoor.open_desk() and not GameDoor.offers() and not GameDoor.goes_back(), "Web: no desk to open, to offer or to go back to")
	app.launcher_button.pressed.emit()
	check(app.start().page == "launcher" and app.under_start, "Web: the launcher opens in the game")
	app.leave_start("settings")
	check(app.from_launcher, "Web: from there, one goes back to it")
	app.from_launcher = false
	app.quit_game()
	check(app.start().page == "start" and app.start().layer.visible, "Web: leaving goes back to the desk, as before")
	Desk.forced = true
	Instances.common = trial.path_join("pc%d" % number).path_join(Instances.TAIL)
	check(not GameDoor.on() and not GameDoor.offers() and not GameDoor.goes_back(), "the desk itself is not the game")

# --- L'accueil ---

func _check_home() -> void:
	pc()
	await open_game(true)
	check(not FileAccess.file_exists(offered()) and app.desk_offer.state.is_empty(), "under the start screen, nothing is offered yet")
	Instances.news = "« Mon jeu » est maintenant dans la version du jeu 0.1.3.9."
	app.leave_start("home")
	await frames(2)
	var offer: Control = app.desk_offer
	check(offer.state == "offer" and offer.card.is_visible_in_tree() and not app.launcher_button.is_visible_in_tree(), "no desk on this PC: the home offers it")
	check(offer.words.text == Offer.OFFER and offer.yes.text == "Télécharger (environ 40 Mo)" and offer.no.text == "Plus tard", "one short sentence, two buttons")
	check(offer.versions == null and not offer.busy(), "nothing is asked to GitHub without a click")
	check(app.play_button.has_focus(), "the keyboard starts on « Jouer »")
	check(Folders.read(offered()) == {"reponse": "plus tard"}, "noted at once: closing the game is an answer too")
	check(app.home_news.is_visible_in_tree() and app.home_news.text.contains("Mon jeu") and Instances.news.is_empty(), "what was left to say is on the home")
	app.show_page("home")
	check(app.home_news.visible, "still there while the home is")
	app.show_page("worlds")
	app.show_page("home")
	check(not app.home_news.visible and offer.state == "offer", "said once; the offer waits for its answer")
	offer.no.pressed.emit()
	check(offer.state.is_empty() and app.launcher_button.is_visible_in_tree() and app.launcher_button.text == "OrbMeka Bureau" and app.launcher_button.has_focus(), "« Plus tard »: only the button is left")
	app.launcher_button.pressed.emit()
	check(offer.state == "offer" and offer.yes.has_focus(), "the button offers it again")
	offer.no.pressed.emit()
	# Aucun bouton du jeu ne mène au bureau ou au launcher d'avant.
	var old := []
	for page: String in ["home", "worlds", "create", "settings", "history", "pause"]:
		app.show_page(page)
		for button: Button in app.menu_root.find_children("*", "Button", true, false):
			if button.is_visible_in_tree() and (button.text + " " + button.tooltip_text).to_lower().contains("launcher") or button.tooltip_text == LauncherTheme.TO_DESK:
				old.append([page, button.text, button.tooltip_text])
	check(old.is_empty(), "no button of the game goes to the old desk %s" % [old])
	app.show_page("settings")
	check(app.desk_button.is_visible_in_tree() and app.desk_button.tooltip_text == "Quitter le jeu", "the cross leaves the game")
	app.leave_start("worlds")
	check(not app.from_launcher, "« Retour » of the worlds goes to the home")
	# La prochaine fois.
	GameDoor._offered = false
	await open_game()
	check(app.desk_offer.state.is_empty() and app.launcher_button.is_visible_in_tree(), "the next time, nothing is offered: once for this PC")
	# Rangé par un bureau plus récent.
	pc()
	put(Instances.bureau().path_join(Instances.BUREAU_NOTE), JSON.stringify({Instances.BUREAU_KEY: Instances.BUREAU_LAYOUT + 1}))
	await open_game()
	check(Instances.bureau_too_new() and app.desk_offer.state.is_empty() and not FileAccess.file_exists(offered()), "laid out by a newer desk: nothing offered, nothing written")
	app.launcher_button.pressed.emit()
	check(app.desk_offer.state.is_empty() and app.desk_offer.note.text == Offer.TOO_NEW and not GameDoor.want_return(false), "the button says why")

# --- Télécharger ---

func answer(value: Variant, code := 200) -> Dictionary:
	return {"code": code, "body": (value if value is String else JSON.stringify(value)).to_utf8_buffer()}

func _check_download() -> void:
	pc()
	await open_game()
	var offer: Control = app.desk_offer
	var versions := Versions.new()
	offer.versions = versions
	versions.ask = func(_url: String) -> Dictionary: return answer("", 0)
	offer.yes.pressed.emit()
	check(offer.state == "work" and offer.bar.visible and offer.no.text == "Arrêter" and not offer.yes.visible, "« Télécharger »: the bar, and a way to stop")
	await wait_for(func() -> bool: return not offer.busy())
	check(offer.state == "failed" and offer.words.text == Versions.NO_INTERNET and offer.yes.text == "Réessayer", "no Internet: said, with « Réessayer »")
	versions.ask = func(_url: String) -> Dictionary: return answer("", 403)
	offer.yes.pressed.emit()
	await wait_for(func() -> bool: return not offer.busy())
	check(offer.state == "failed" and offer.words.text == Versions.TOO_MANY, "GitHub refuses: said")
	versions.ask = func(url: String) -> Dictionary: return answer([] if url.contains("page=") else "")
	offer.yes.pressed.emit()
	await wait_for(func() -> bool: return not offer.busy())
	check(offer.state == "failed" and offer.words.text == Offer.NOT_YET, "not published yet: said")
	# Un vrai zip, avec son empreinte.
	var zip := trial.path_join("bureau.zip")
	var packer := ZIPPacker.new()
	packer.open(zip)
	packer.start_file(Desk.PROGRAM)
	packer.write_file("programme".to_utf8_buffer())
	packer.close_file()
	packer.close()
	var release := {"tag_name": "v1", "draft": false, "assets": [{"name": "OrbMeka-Bureau-0.1.zip", "size": FileAccess.get_size(zip), "digest": "sha256:" + FileAccess.get_sha256(zip), "browser_download_url": Versions.FROM + "v1/OrbMeka-Bureau-0.1.zip"}]}
	versions.ask = func(url: String) -> Dictionary: return answer([release] if url.contains("page=1") and not url.contains("page=1&") or url.ends_with("page=1") else ([] if url.contains("page=") else ""))
	# Un réseau lent, jusqu'à « Arrêter ».
	versions.fetch = func(_version: String, _to: String) -> bool:
		versions.total = 40 * 1048576
		while not versions.cancelled:
			versions.got = mini(versions.got + 1048576, 20 * 1048576)
			OS.delay_msec(20)
		return false
	offer.yes.pressed.emit()
	await wait_for(func() -> bool: return versions.got > 5 * 1048576)
	await frames(2)
	check(offer.words.text.contains("%") and offer.words.text.contains("/ 40 Mo") and not offer.bar.indeterminate and offer.bar.value > 0, "how much is done, out of how much: %s" % offer.words.text)
	app.show_page("worlds")
	app.show_page("home")
	check(offer.busy() and offer.state == "work", "another page: it goes on")
	offer.no.pressed.emit()
	await wait_for(func() -> bool: return not offer.busy())
	check(offer.state == "offer" and GameDoor.desk().is_empty() and Folders.names_in(Versions.folder().path_join("versions")).is_empty(), "« Arrêter »: nothing half-downloaded stays")
	check(offer.yes.text.begins_with("Télécharger (") and not offer.yes.text.contains("environ"), "its true size is known now: %s" % offer.yes.text)
	# Quitter pendant ce temps-là.
	offer.yes.pressed.emit()
	await wait_for(func() -> bool: return versions.got > 5 * 1048576)
	app.quit_game()
	await wait_for(func() -> bool: return closed > 0)
	check(closed == 1 and not offer.busy() and not app.leaving.reduced and Folders.names_in(Versions.folder().path_join("versions")).is_empty(), "leaving stops it properly, then closes")
	again()
	versions.fetch = func(_version: String, to: String) -> bool: return DirAccess.copy_absolute(zip, to) == OK
	offer.yes.pressed.emit()
	await wait_for(func() -> bool: return not offer.busy())
	check(offer.state == "done" and offer.words.text == Offer.READY and offer.yes.text == "Ouvrir" and GameDoor.desk() == Versions.program("0.1"), "downloaded and checked: ready, opened only if asked (%s)" % Versions.last_error)
	check(Folders.read(offered()) == {"reponse": "telecharge"}, "noted")
	offer.no.pressed.emit()
	check(offer.state.is_empty() and app.launcher_button.is_visible_in_tree(), "then only the button")

# --- L'ouvrir ---

func _check_open() -> void:
	pc()
	var told := put_desk()
	await open_game()
	check(app.desk_offer.state.is_empty() and not FileAccess.file_exists(offered()), "the desk is on this PC: nothing to offer")
	var home := OS.get_environment("APPDATA").replace("\\", "/")
	# Le jeu est dans une instance, ouvert par un launcher.
	OS.set_environment("APPDATA", home.path_join("lien").replace("/", "\\"))
	OS.set_environment(Instances.GIVEN_COMMON, Instances.common)
	OS.set_environment(Instances.GIVEN_INSTANCE, home.path_join("instance"))
	app.launcher_button.pressed.emit()
	check(app.desk_offer.note.text == Offer.OPENING and await said(told) == [home, "", "", ""], "the button opens it, with the real data and nothing of the instance")
	await wait_for(func() -> bool: return not GameDoor.desk_open())
	check(GameDoor.open_desk([Desk.REPAIR]) and await said(told) == [home, "", "", "-- --reparer"], "and with its words")
	await wait_for(func() -> bool: return not GameDoor.desk_open())
	# Déjà ouvert : son signe, ou celui qu'on vient de lancer.
	var sign := FileAccess.open(Versions.folder().path_join("ouvert-1.txt"), FileAccess.WRITE)
	app.launcher_button.pressed.emit()
	check(app.desk_offer.note.text == Instances.DESK_OPEN and GameDoor._opened > 0 and await said(told, 1200) == [], "already open: said, never a second one")
	sign.close()
	Versions.engine = ["/d", "/c", "ping -n 3 127.0.0.1 > nul"]
	check(GameDoor.open_desk() and not GameDoor.open_desk() and GameDoor.last_error == Instances.DESK_OPEN, "just opened, its sign is not there yet: not a second one either")
	await wait_for(func() -> bool: return not GameDoor.desk_open())
	# Windows le refuse.
	put(Versions.place(), "pas un programme")
	app.launcher_button.pressed.emit()
	check(app.desk_offer.note.text == GameDoor.NOT_OPENED, "it does not open: said")

# --- Revenir au bureau en quittant, ou non ---

func _check_return() -> void:
	pc()
	var told := put_desk()
	await open_game()
	var home := OS.get_environment("APPDATA").replace("\\", "/")
	# Oui, sans avoir jamais rien réglé.
	app.quit_game()
	check(closed == 1 and await said(told) == [home, "", "", ""], "Oui, from the start: the desk opens, and the game closes")
	await wait_for(func() -> bool: return not GameDoor.desk_open())
	again()
	var world: SlowWorld = enter(SlowWorld.new(6))
	world.slow_ms = 30
	app.quit_game()
	check(not FileAccess.file_exists(told) and closed == 0 and not GameDoor.desk_open(), "with a world: not before it is saved")
	await wait_for(func() -> bool: return closed > 0)
	check(world.saves == 1 and await said(told) == [home, "", "", ""], "then it opens")
	leave_world()
	await wait_for(func() -> bool: return not GameDoor.desk_open())
	again()
	var sign := FileAccess.open(Versions.folder().path_join("ouvert-1.txt"), FileAccess.WRITE)
	app.quit_game()
	check(closed == 1 and await said(told, 1000) == [], "already open: the game just closes")
	sign.close()
	again()
	Desk.words = PackedStringArray([Instances.PLAY])
	app.quit_game()
	check(closed == 1 and await said(told, 1000) == [], "opened by a launcher (--jouer): it comes back by itself, the game just closes")
	again()
	Desk.words = PackedStringArray()
	check(GameDoor.want_return(false), "Non")
	app.quit_game()
	check(closed == 1 and await said(told, 1000) == [], "Non: the game just closes")
	GameDoor.want_return(true)
	check(GameDoor.goes_back(), "Oui again")
	again()
	app.leaving.from_godot = true
	app.quit_game()
	check(closed == 1 and await said(told, 1000) == [], "tried from Godot (F5): the game just closes, whatever the setting")
	app.leaving.from_godot = false
	DirAccess.remove_absolute(Versions.place())
	again()
	app.quit_game()
	check(closed == 1 and not GameDoor.goes_back() and app.desk_offer.state.is_empty(), "no desk on this PC: the game closes, and asks nothing")

func _check_setting() -> void:
	pc()
	put(options(), JSON.stringify({"fermer_quand_le_jeu_s_ouvre": false}))
	await open_game()
	app.show_page("settings")
	app.show_settings_section("general")
	check(app.settings_pages.general.has("OrbMeka Bureau"), "Paramètres généraux has a page for it")
	app.show_settings_page("OrbMeka Bureau")
	var switch: CheckButton = app.desk_return
	check(switch.is_visible_in_tree() and switch.button_pressed and app.DESK_LABEL == "Revenir à OrbMeka Bureau quand je quitte le jeu", "« Revenir à OrbMeka Bureau quand je quitte le jeu »: Oui from the start")
	switch.button_pressed = false
	check(Folders.read(options()) == {"fermer_quand_le_jeu_s_ouvre": false, "revenir_apres_le_jeu": false} and not GameDoor.returns_wanted(), "Non: kept with the desk's own settings, which stay")
	app.category_resets["OrbMeka Bureau"].pressed.emit()
	check(switch.button_pressed and GameDoor.returns_wanted(), "↻: Oui")
	# Changé dans le bureau pendant ce temps.
	put(options(), JSON.stringify({"revenir_apres_le_jeu": false}))
	app.show_settings_page("Textes")
	app.show_settings_page("OrbMeka Bureau")
	check(not switch.button_pressed, "read again each time the page opens")
	put(options(), "{abîmé")
	switch.button_pressed = true
	check(app.settings_message.text.contains("pas pu être enregistré") and FileAccess.get_file_as_string(options()) == "{abîmé", "not written: said, and the file is left alone")

# --- Quitter ---

func _check_leave() -> void:
	pc()
	await open_game()
	check(not auto_accept_quit, "Windows's own cross waits for the game")
	app.quit_game()
	check(closed == 1 and shown().is_empty(), "nothing important: it closes at once")
	app.quit_game()
	app.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(closed == 1, "never twice")
	again()
	app.show_page("settings")
	app.desk_button.pressed.emit()
	check(closed == 1 and app.page == "home", "the red cross, from the settings: left as with « Retour »")
	again()
	app.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(closed == 1, "Windows's cross")
	again()
	# Dans une partie : la croix de Windows (celle du plein écran : croix_plein_ecran_test.gd).
	var world: SlowWorld = enter(SlowWorld.new())
	app.pause_game()
	var before := world.saves
	app.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(closed == 0 and app.is_leaving() and paused and AudioServer.is_bus_mute(0), "the world first, the sound off")
	await frames(2)
	check(closed == 0 and world.saves == before and shown().begins_with("Je finis d'enregistrer ton monde, puis je me ferme tout seul."), "said before anything else: " + shown())
	await wait_for(func() -> bool: return closed > 0)
	check(closed == 1 and world.saves == before + 1 and world.settled == 1, "saved, then closed")
	again()
	app.page = "playing"
	world.death_open = true
	app.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	await wait_for(func() -> bool: return closed > 0)
	check(closed == 1 and world.saves == before + 2, "from « À bout de forces… » too")
	world.death_open = false
	again()
	app.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(world.saves == before + 2, "Windows's cross: not saved while the message is not there yet")
	await wait_for(func() -> bool: return closed > 0)
	check(closed == 1 and world.saves == before + 3, "then saved, and closed")
	leave_world()
	await close_game()
	check(auto_accept_quit, "the menus gone, Windows's cross closes by itself again")

# Un disque lent.
func _check_slow() -> void:
	pc()
	await open_game()
	var world: SlowWorld = enter(SlowWorld.new(40))
	world.slow_ms = 15
	var leaving: CanvasLayer = app.leaving
	check(leaving.read_ms == 2000 and leaving.stuck_ms == 180000, "the window goes down after 2 seconds")
	leaving.read_ms = 200
	app.quit_game()
	await frames(2)
	check(shown().begins_with("Je finis d'enregistrer ton monde, puis je me ferme tout seul.") and not asked(), "it says what is being finished, with nothing to click")
	await wait_for(func() -> bool: return leaving._tried.size() > 5)
	check(world.saves == 0 and closed == 0 and leaving._tried.size() < 40, "little by little: the window still answers")
	app.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(world.saves == 0, "losing the keyboard does not save it all at once")
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	root.push_input(key)
	check(leaving.on and app.page == "playing", "no key does anything")
	await wait_for(func() -> bool: return leaving.reduced)
	check(leaving.reduced and closed == 0 and world.saves == 0, "the window is down, and the work goes on")
	await wait_for(func() -> bool: return closed > 0)
	check(closed == 1 and world.saves == 1 and world.terrain_dirty.is_empty(), "all saved, then closed")
	leave_world()

# Un enregistrement raté.
func _check_failed() -> void:
	pc()
	await open_game()
	var world: SlowWorld = enter(SlowWorld.new(3))
	world.works = false
	var leaving: CanvasLayer = app.leaving
	leaving.read_ms = 100
	app.quit_game()
	await wait_for(func() -> bool: return leaving.reduced)
	check(leaving.reduced and not asked(), "tried again first, the window down")
	await wait_for(func() -> bool: return asked())
	check(world.saves == Leaving.TRIES and shown().begins_with(Leaving.NOT_SAVED) and closed == 0 and not leaving.reduced and not leaving.on, "not saved: the window is back, and the game does not close")
	check(shown().contains(world.save_error) and shown().contains("perdu") and texts_of(leaving.questions) == ["Réessayer", "Fermer quand même", "Revenir au jeu"] and leaving.questions.safe_button.has_focus(), "said, with what closing would lose")
	await frames(20)
	check(world.saves == Leaving.TRIES and closed == 0, "it waits for the answer")
	answer_with("Revenir au jeu")
	check(shown().is_empty() and not leaving.on and app.page == "pause" and app.menu_root.visible and not AudioServer.is_bus_mute(0) and is_instance_valid(world), "« Revenir au jeu »: the pause, the world still there")
	app.quit_game()
	await wait_for(func() -> bool: return asked())
	world.works = true
	answer_with("Réessayer")
	await wait_for(func() -> bool: return closed > 0)
	check(closed == 1 and world.terrain_dirty.is_empty(), "« Réessayer »: saved this time, then closed")
	again()
	world.works = false
	world.terrain_dirty[Vector3i.ZERO] = true
	app.quit_game()
	await wait_for(func() -> bool: return asked())
	answer_with("Fermer quand même")
	await wait_for(func() -> bool: return closed > 0)
	check(closed == 1, "« Fermer quand même »: closed")
	leave_world()

# Ce que fait la page du launcher : une copie d'anciens mondes, un rangement.
func _check_other_work() -> void:
	pc()
	await open_game()
	var leaving: CanvasLayer = app.leaving
	var start := FakeStart.new()
	root.add_child(start)
	app.start_screen = start
	app.go_under_start()
	var page: FakeLauncher = start.launcher_page
	leaving.read_ms = 100
	page.doing = "copier tes mondes"
	app.quit_game()
	check(closed == 0 and page.closing and await wait_for(func() -> bool: return shown().begins_with("Je finis de copier tes mondes, puis je me ferme tout seul.")) and closed == 0, "worlds being copied: said, and waited for")
	await wait_for(func() -> bool: return leaving.reduced)
	page.doing = "ranger tes mondes"
	await frames(3)
	check(closed == 0 and shown().contains("de ranger tes mondes"), "then the next thing")
	page.doing = ""
	await wait_for(func() -> bool: return closed > 0)
	check(closed == 1, "finished: closed")
	# Raté.
	again()
	page.doing = "copier tes mondes"
	app.quit_game()
	await frames(4)
	page.wrong = "« Vallée » n'a pas pu être copié."
	page.doing = ""
	await wait_for(func() -> bool: return asked())
	check(shown().contains(page.wrong) and closed == 0 and texts_of(leaving.questions) == ["Fermer OrbMeka", "Rester"], "a failure is never hidden")
	answer_with("Rester")
	check(shown().is_empty() and not page.closing and app.under_start, "back to its page")
	app.quit_game()
	check(closed == 1, "already said: it closes")
	again()
	# Une question posée pendant ce temps-là ; déjà là en quittant, elle attendra la prochaine fois.
	page.doing = "copier tes mondes"
	app.quit_game()
	await frames(4)
	page.worlds.show()
	page.doing = ""
	await wait_for(func() -> bool: return not leaving.on)
	check(closed == 0 and shown().is_empty(), "a question about the worlds: back, to answer it")
	app.quit_game()
	check(closed == 1, "left without an answer: it closes")
	again()
	page.worlds.hide()
	# Bloqué.
	leaving.stuck_ms = 300
	page.doing = "copier tes mondes"
	app.quit_game()
	await wait_for(func() -> bool: return leaving.stuck)
	check(asked() and not leaving.reduced and shown().contains("de copier tes mondes") and texts_of(leaving.questions) == ["Fermer quand même", "Attendre encore"], "too long: the window is back and says so")
	answer_with("Attendre encore")
	check(not leaving.stuck and leaving.on and closed == 0, "« Attendre encore »")
	await wait_for(func() -> bool: return leaving.stuck)
	answer_with("Fermer quand même")
	check(cut == 1 and closed == 0, "« Fermer quand même »: stopped, knowing it")
	page.doing = ""
	await wait_for(func() -> bool: return closed > 0)
	check(closed == 1, "finished while asking: closed by itself")
	app.start_screen = null
	start.free()

# --- Un vrai monde ---

func _check_true_world() -> void:
	pc()
	await open_game()
	app.show_page("create")
	app.name_field.text = "Quitté"
	app.seed_field.text = "73"
	app.create_named_world()
	await wait_for(func() -> bool: return is_instance_valid(app.active_world) and app.page == "playing", 90000)
	var world: Node3D = app.active_world
	var folder: String = world.save_folder
	world.player.position += Vector3(5.0, 3.0, 0.0)
	# Un bloc posé, pas encore enregistré.
	var cell := Vector3i(world.player.position) + Vector3i(3, 4, 3)
	var zone := Zones.zone_of(cell)
	check(world.add_block(cell, 0), "a block")
	world.dirty_zones[zone] = true
	var before := FileAccess.get_md5(folder.path_join("joueur.json"))
	app.quit_game()
	await wait_for(func() -> bool: return closed > 0, 60000)
	check(closed == 1 and FileAccess.get_md5(folder.path_join("joueur.json")) != before and world.save_error.is_empty() and world.terrain_dirty.is_empty() and FileAccess.file_exists(folder.path_join(Zones.zone_file(zone))), "a true world: saved, then closed")
	again()
	# Son dossier n'est plus là (un monde d'une instance a un identifiant) : rien ne se ferme en silence.
	world.save_id = str(Folders.read(folder.path_join("monde.json")).get("id", "essai"))
	assert(Essais.dedans(folder, trial))
	DirAccess.rename_absolute(folder, trial.path_join("ailleurs"))
	app.quit_game()
	await wait_for(func() -> bool: return asked(), 60000)
	check(shown().begins_with(Leaving.NOT_SAVED) and shown().contains("introuvable") and closed == 0, "its folder is gone: said")
	DirAccess.rename_absolute(trial.path_join("ailleurs"), folder)
	answer_with("Réessayer")
	await wait_for(func() -> bool: return closed > 0, 60000)
	check(closed == 1, "put back: saved, then closed")
	leave_world()
