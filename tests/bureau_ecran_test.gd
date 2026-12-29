extends SceneTree
# 0.1.3.9 (#237) : l'écran d'OrbMeka Bureau, un programme à part : sa porte, ses panneaux, le nom et la version de chaque application, une seule page de réglages, « Jouer »
# qui passe toujours par le launcher, ce qui arrive après la partie, et la croix : ce qui est important finit en arrière-plan, même coupé. Puis la porte du jeu, et le Web.
# Tout dans un dossier d'essai ; les programmes lancés sont un petit script de Windows, et cet essai une deuxième fois (sans fenêtre), arrêté en pleine copie.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Versions = preload("res://scripts/launcher/desk_versions.gd")
const Options = preload("res://scripts/launcher/desk_options.gd")
const Finish = preload("res://scripts/launcher/finish_first.gd")
const Guard = preload("res://scripts/launcher/desk_guard.gd")
const Start = preload("res://scripts/launcher/start_screen.gd")
const Page = preload("res://scripts/launcher/launcher_page.gd")
const Copies = preload("res://scripts/world/world_copies.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
const Essais = preload("res://tools/essais.gd")
const CUT := "--coupe"
const FILES := 1500
var checks := 0
var failures := 0
var trial := ""
var trial_name := "be%d" % OS.get_process_id()
var current := Launcher.current_version()
var usual_root := Launcher.root
var screen: Node
var closed := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func wait_for(done: Callable, most := 20000) -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < most:
		if done.call():
			return true
		await process_frame
	return false

func pause(ms: int) -> void:
	var end := Time.get_ticks_msec() + ms
	await wait_for(func() -> bool: return Time.get_ticks_msec() >= end)

func put(path: String, words: String) -> void:
	assert(Essais.dedans(path, Essais.ROOT.path_join(trial_name)))
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(words)
	file.close()

func text(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "(absent)"

func files(place: String, inside := "") -> Dictionary:
	var result := {}
	for name: String in Folders.names_in(place.path_join(inside), true):
		result[inside.path_join(name)] = FileAccess.get_md5(place.path_join(inside).path_join(name))
	for name: String in Folders.names_in(place.path_join(inside)):
		if not Instances._is_link(place.path_join(inside).path_join(name)):
			result.merge(files(place, inside.path_join(name)))
	return result

# Un PC : ce qui tient lieu d'APPDATA.
func pc(name: String) -> String:
	var home := trial.path_join(name)
	DirAccess.make_dir_recursive_absolute(home)
	return home

func forget() -> void:
	if is_instance_valid(screen):
		if screen.get_parent() != null:
			screen.get_parent().remove_child(screen)
		screen.free()
	screen = null
	current_scene = null
	AudioServer.set_bus_mute(0, false)
	Instances._stay_in("")
	Instances.let_go()
	Instances.leave_desk()
	Instances.common = ""
	Instances.root = ""
	Instances.chosen = ""
	Instances.after = ""
	Instances.news = ""
	Instances.refused = ""
	Instances.way_out = ""
	Instances.last_error = ""
	Instances._stuck = {}
	Instances._brought = false
	Instances.alone = false
	Instances.waiting = false
	Launcher.root = usual_root
	Launcher.home = ""
	Launcher.notes = ""
	Launcher.sources = Callable()
	Versions.news = ""
	Versions.leave_turn()
	Start._words_read = false
	Start._settled = false
	Start._tidied = false
	Start._played_once = false
	Start._play_after = false
	Start._from = "start"
	Start._came_at = -Start.PAUSE_MS
	closed = 0

func open_program(home: String, desk := true, words := []) -> void:
	forget()
	Desk.forced = desk
	Desk.words = PackedStringArray(words)
	OS.set_environment("APPDATA", home.replace("/", "\\"))
	await open_screen()

func open_screen() -> void:
	screen = load("res://scenes/start.tscn").instantiate()
	screen.online = false
	screen.close_program = func() -> void: closed += 1
	root.add_child(screen)
	current_scene = screen
	await process_frame
	await process_frame

func buttons(parent: Node) -> Array:
	return parent.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return not button.is_queued_for_deletion() and button.is_visible_in_tree())

func press(parent: Node, start: String) -> bool:
	for button: Button in buttons(parent):
		if (button.accessibility_name if button.text.is_empty() else button.text).begins_with(start):
			button.pressed.emit()
			return true
	return false

func words_in(parent: Node) -> String:
	return "\n".join(parent.find_children("*", "RichTextLabel", true, false).filter(func(label: RichTextLabel) -> bool: return label.is_visible_in_tree()).map(func(label: RichTextLabel) -> String: return label.get_parsed_text()))

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event)
	await process_frame

func click(at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.global_position = at
		event.pressed = down
		root.push_input(event)
	await process_frame

# Un fichier que tient « un autre programme ».
func sign_of(place: String, name: String) -> FileAccess:
	var path := place.path_join(name + "-1.txt")
	put(path, "")
	return FileAccess.open(path, FileAccess.READ)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	trial = ProjectSettings.globalize_path(Essais.ROOT).path_join(trial_name)
	if CUT in OS.get_cmdline_user_args():
		await _other_desk(OS.get_cmdline_user_args())
		return
	var real := OS.get_environment("APPDATA")
	Essais.dossier(trial_name)
	var usual := Start.settle
	Start.settle = func() -> String: return ""
	if Launcher.supported():
		await _check_desk()
		await _check_options()
		await _check_locked()
		await _check_words()
		await _check_play()
		await _check_after()
		await _check_blue_cross()
		await _check_cross()
		await _check_what_counts()
		await _check_stuck()
		await _check_gate()
		await _check_cut()
		await _check_newer_arranged()
		await _check_turn()
		await _check_old_file()
		await _check_door()
	else:
		print("(OrbMeka Bureau: Windows only)")
	await _check_web()
	forget()
	# Rendue avant la fin : le moteur s'arrêtait d'un coup en l'effaçant après cet essai.
	Start.settle = usual
	Desk.forced = null
	Desk.words = PackedStringArray()
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	check(not DirAccess.dir_exists_absolute(trial), "nothing is left behind")
	print("RESULT: %d desk screen checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# --- Ses panneaux, et le nom de chaque application en haut ---

func _check_desk() -> void:
	var home := pc("neuf")
	await open_program(home)
	check(Instances.on() and screen.page == "start" and screen.home.visible and root.title == "OrbMeka Bureau", "a new PC: its panels, under its own name")
	check(screen.settings.storage_path.begins_with(home) and screen.settings.storage_path.contains("OrbMeka-bureau/parametres/"), "its display settings are never in user://: " + screen.settings.storage_path.trim_prefix(home))
	check(screen.quit_button.tooltip_text == "Fermer OrbMeka Bureau", "the cross says what it closes")
	check(screen.tile_notes.launcher.text.contains("Launcher : " + Desk.APPS.launcher) and screen.tile_notes.launcher.text.contains("Version du jeu : " + Instances.version_of(Instances.chosen)), "under the rocket: the launcher's version, then the game's: " + screen.tile_notes.launcher.text.replace("\n", " / "))
	await _check_under_instances()
	var names := {"start": "OrbMeka Bureau " + Desk.VERSION, "instances": "Instances " + Desk.APPS.instances, "launcher": "Launcher " + Desk.APPS.launcher, "trash": "Poubelle " + Desk.APPS.trash, "crash": "Rapport de plantage " + Desk.APPS.crash, "repair": "Réparer " + Desk.APPS.repair, "storage": "Stockage " + Desk.APPS.storage, "mods": "Mods " + Desk.APPS.mods}
	for id: String in names:
		screen.choose(id) if id != "start" else screen.open("start")
		for frame in range(3):
			await process_frame
		var header: Control = screen.header
		check(header.is_visible_in_tree() and header.words.text == names[id] and header.words.visible, "at the top: " + names[id])
		var middle: Rect2 = header.line.get_global_rect()
		var over := buttons(root).filter(func(button: Button) -> bool: return button != header.button and not header.is_ancestor_of(button) and not id in ["start", "repair"] and button.get_global_rect().intersects(middle))
		check(over.is_empty() and Rect2(0, 0, 1280, 720).encloses(middle), "over nothing else: %s" % [over.map(func(button: Button) -> String: return button.accessibility_name)])
		header.button.pressed.emit()
		await process_frame
		check(header.notes.visible and words_in(header.notes).contains(names[id]), "its small button: what changed: " + words_in(header.notes).left(200).replace("\n", " / "))
		await key(KEY_ESCAPE)
		check(not header.notes.visible and (screen.page == id or id == "repair" and screen.page == "options"), "Escape closes the notes only")
	screen.open("start")
	await pause(300)
	check(screen.app == null and not screen._asked, "the game is never prepared in it")
	screen.ask("home")
	check(screen.app == null and screen.wanted.is_empty() and not screen._asked, "nor opened, even when asked")

# Sous « Instances » : l'instance choisie, sa version du jeu, puis la version de l'application ; un nom très long et un grand texte restent dans leur case.
func _check_under_instances() -> void:
	var before := Instances.chosen
	var long := Instances.create("", "Mes mondes avec toute la famille", "0.1.3.6", Instances.FRESH)
	for path: String in [before, "", long]:
		Instances.chosen = path
		screen.open("start")
		check(screen.tile_notes.instances.text == "Instance : %s\nVersion du jeu : %s\nInstances : %s" % [Instances.name_of(path), Instances.version_of(path), Desk.APPS.instances], "under Instances: " + screen.tile_notes.instances.text.replace("\n", " / "))
		check(screen.tile_notes.launcher.text == screen.tile_notes.instances.text.replace("Instances : ", "Launcher : "), "under Launcher: the same, with its own version")
	check(Instances.name_of(long).length() == Instances.MAX_NAME, "the longest name there is")
	for size: Array in [[Vector2i(1280, 720), 13.0], [Vector2i(1280, 720), 27.0], [Vector2i(800, 450), 13.0], [Vector2i(800, 450), 27.0]]:
		root.size = size[0]
		screen.settings.values.text_px = size[1]
		screen.open("start")
		for frame in range(6):
			await process_frame
		var out: Array = screen.tiles.keys().filter(func(id: String) -> bool: return [screen.tile_names[id], screen.tile_notes[id]].any(func(label: Label) -> bool: return label.visible and not screen.tiles[id].get_global_rect().encloses(label.get_global_rect())))
		check(out.is_empty(), "nothing leaves its panel at %s, text %d: %s" % [size[0], size[1], out])
	root.size = Vector2i(1280, 720)
	screen.settings.values.text_px = 13.0
	Instances.chosen = before
	screen.open("start")

# --- Une seule page de réglages ---

func _check_options() -> void:
	await open_program(pc("neuf"))
	for id: String in ["start", "instances", "launcher"]:
		screen.open(id)
		screen.open_options(id)
		check(screen.options_top.visible and screen.options_top.text == "Paramètres d'OrbMeka Bureau" and screen.option_pages.keys() == ["start"] and screen.option_pages.start.is_visible_in_tree(), "the gear of « %s »: the same page" % id)
		screen._go_back()
		check(screen.page == id, "and back there")
	screen.open_options("start")
	var page: Control = screen.option_pages.start
	for name: String in [Options.CLOSES, Options.RETURNS]:
		check(page.rows[name].yes.button_pressed and Options.read(name, true) == true, "« Oui » at first: " + name)
		page.rows[name].no.pressed.emit()
		check(page.rows[name].no.button_pressed and Folders.read(Options._file()).get(name) == false, "« Non »: written at once")
	check(page.rows[Options.ASKS].no.button_pressed, "« Redemander le code », « Non » at first")
	page.rows[Options.ASKS].yes.pressed.emit()
	check(page.rows[Options.ASKS].yes.button_pressed and Options.read(Options.ASKS, false) == true, "« Oui »: written at once")
	check(Options._file().ends_with("OrbMeka-bureau/parametres/bureau.json"), "in its own folder")
	put(Options._file(), JSON.stringify({"autre": 3, Options.CLOSES: false}))
	page.choose(Options.CLOSES, true)
	check(Folders.read(Options._file()) == {"autre": 3.0, Options.CLOSES: true}, "what it does not know stays there")
	put(Options._file(), "{abîmé")
	page.choose(Options.CLOSES, false)
	check(text(Options._file()) == "{abîmé" or Folders.read(Options._file()).get(Options.CLOSES) == false, "a damaged file never stops anything")
	page.versions_button.pressed.emit()
	check(screen.options_top.text == "Versions d'OrbMeka Bureau" and page.versions_page.is_visible_in_tree() and not page.scroll.visible, "« Versions d'OrbMeka Bureau », on the same page")
	await key(KEY_ESCAPE)
	check(screen.page == "options" and page.scroll.visible and screen.options_top.text == "Paramètres d'OrbMeka Bureau", "Escape: back to the settings first")
	await key(KEY_ESCAPE)
	check(screen.page == "start", "then to the panels")

# --- Fermé par un code : « Réparer », par son raccourci, s'ouvre quand même, et lui seul ---

func _check_locked() -> void:
	var home := pc("code")
	await open_program(home)
	var players: GDScript = Instances.Players
	var lea := Instances.add_player("Léa")
	check(players.set_code(players.first(), "0000") and players.set_code(lea, "1234") and Instances.choose_player(lea), "two players, each one with a code " + Instances.last_error)
	players.entered = ""
	await open_program(home)
	check(screen.page == "players" and players.locked(), "opened as usual: her code first")
	check(cross_now() != null and is_blue(cross_now()) and cross_now().tooltip_text == "Fermer OrbMeka Bureau", "no desk to go back to: its cross closes, so it is blue, and says it")
	screen.choose("repair")
	check(screen.page == "players", "even for « Réparer »")
	await open_program(home, true, [Desk.REPAIR])
	check(screen.page == "options" and screen.options_of == "repair" and players.locked(), "by its shortcut: « Réparer », without any code")
	for each: String in ["start", "launcher", "instances", "trash", "crash", "storage", "mods"]:
		screen.open_options("repair")
		screen.open(each)
		check(screen.page == "players" and not screen.home.visible and (screen.instances_page == null or not screen.instances_page.visible) and (screen.launcher_page == null or not screen.launcher_page.visible) and not screen.storage.visible, "nothing else: « %s » asks for the code" % each)
	for each: String in ["start", "launcher", "instances", "trash"]:
		screen.open_options("repair")
		screen.open_options(each)
		check(screen.page == "players", "nor the settings of « %s »" % each)
	screen.open_options("repair")
	check(screen.page == "options" and screen.options_of == "repair", "and back to it")
	screen.option_pages.repair.instances_wanted.emit()
	check(screen.page == "players", "« Voir mes instances »: the code first")
	screen.open_options("repair")
	await process_frame
	check(not is_blue(cross_now()), "« Réparer »: its cross only goes back")
	cross_now().pressed.emit()
	cross_now().pressed.emit()
	check(screen.page == "players" and closed == 0 and not screen._going and is_blue(cross_now()), "pressed twice: the code is asked, nothing is closed")
	screen._after_code = "instances"
	screen.players_page._enter(lea)
	check(not players.locked() and screen.page == "instances", "given: straight there")
	screen.open("players")
	check(not is_blue(cross_now()) and cross_now().tooltip_text == screen.LauncherTheme.TO_DESK, "« Joueurs » once inside: red again")
	players.entered = ""
	screen.open_options("repair")
	screen._repaired = true
	screen._go_back()
	await process_frame
	await process_frame
	screen = root.get_children().filter(func(node: Node) -> bool: return node.name.begins_with("StartScreen") and not node.is_queued_for_deletion()).back()
	check(screen.page == "players" and players.locked(), "something of hers was repaired: the screen is made again, still closed")
	cross_now().pressed.emit()
	check(closed == 0 and not screen._going, "and a second click does not close it")
	screen.players_page._enter(lea)
	check(screen.page == "start", "then the desk, not the players again")
	# Resté ouvert pendant la partie (#503) : redemandé au retour seulement si le joueur l'a choisi.
	for asks: bool in [false, true]:
		Options.write(Options.ASKS, asks)
		screen.open("instances")
		screen._game_over()
		check(players.locked() == asks and screen.page == ("players" if asks else "instances"), "back from the game, « Redemander le code » %s: %s" % ["Oui" if asks else "Non", screen.page])
	screen.players_page._enter(lea)
	check(screen.page == "launcher", "given again: what the launcher has to say")
	Options.write(Options.ASKS, false)
	players.entered = ""
	await open_program(home)
	await pause(screen.PAUSE_MS + 50)
	cross_now().pressed.emit()
	check(closed == 1, "her code is not given: the blue cross closes it")

# --- Les mots donnés, et ce que le changement de version a donné ---

func _check_words() -> void:
	var home := pc("neuf")
	await open_program(home, true, [Desk.REPAIR])
	check(screen.page == "options" and screen.options_of == "repair", "« --reparer »: straight to it")
	screen.queue_free()
	await process_frame
	await open_screen()
	check(screen.page == "start", "only once, even when the screen is made again")
	await open_program(home, true, [Desk.BACK])
	check(screen.page == "launcher" and Instances.chosen.get_file() == "Mon jeu", "« --retour »: the launcher, which has a question")
	await open_program(home, true, [Desk.BACK, load("res://scripts/launcher/desk_guard.gd").OLD_GAMES])
	check(screen.page == "launcher" and Instances.on() and Instances.chosen.is_empty(), "« --retour anciennes »: the launcher of the old versions of the game")
	await open_program(home)
	Versions.news = "La version 0.2 ne s'est pas ouverte."
	screen._show_news()
	check(screen.phrase.visible and words_in(screen.phrase).contains("0.2 ne s'est pas ouverte") and Versions.news.is_empty(), "what happened with its versions: said, once")
	press(screen.phrase, "D'accord")
	check(not screen.phrase.visible, "« D'accord »")
	# Dite à l'ouverture, avec une question qui attend au launcher : devant lui.
	forget()
	Desk.forced = true
	Desk.words = PackedStringArray([Desk.BACK])
	Versions.news = Versions.STAYED % ["0.2", "0.1"]
	await open_screen()
	check(screen.page == "launcher" and screen.phrase.visible and screen.root.get_child(-1) == screen.phrase and root.gui_get_focus_owner() == screen.phrase.safe_button, "said while a question waits: in front of the launcher, first for the keyboard")
	press(screen.phrase, "D'accord")
	check(not screen.phrase.visible and screen.page == "launcher", "then the launcher")
	# « Attention » : cette version vient d'être ouverte par une autre, qui la croit ratée tant qu'elle ne s'est pas rangée.
	home = pc("plus-tard")
	put(home.path_join("Godot/app_userdata/OrbMeka-versions/OrbMeka-instances-1/Vieille/instance.json"), JSON.stringify({"version": "0.1.3.5", "rangement": 1}))
	var tried := home.path_join("Godot/app_userdata").path_join(Desk.PLACE).path_join(Versions.TRIED)
	put(tried, JSON.stringify({"version": Versions.mine, "ratees": {Versions.mine: Time.get_unix_time_from_system(), "0.99": Time.get_unix_time_from_system()}}))
	await open_program(home)
	check(Instances.waiting and screen.update_page != null and Versions._tries().keys() == ["0.99"], "it asks « Attention »: it did open, whatever he answers (%s)" % text(tried))
	screen.update_page.later.emit()
	check(closed == 1 and Versions._tries().keys() == ["0.99"], "« Plus tard »: it comes back next time, and nothing false is said")

# --- « Jouer » : toujours par le launcher ---

# Le jeu, sans le lancer. Rend ce qui a été demandé : [version, instance].
func fake_game(playing: Array) -> Array:
	var launched := []
	screen._build_launcher()
	var page: Control = screen.launcher_page
	var version := Instances.version_of(Instances.chosen)
	put(Instances.versions_of(Instances.chosen).path_join(version).path_join("OrbMeka.exe"), "x")
	page.run_version = func(wanted: String) -> int:
		launched.append([wanted, Instances.chosen])
		return 4242
	page.still_running = func(_pid: int) -> bool: return playing[0]
	return launched

func _probe(place: String) -> String:
	put(place.path_join("sonde.cmd"), "@echo %* > \"%~dp0dit.tmp\"\r\n@move /y \"%~dp0dit.tmp\" \"%~dp0dit.txt\" > nul\r\n")
	return place.path_join("sonde.cmd")

func _said(probe: String, most := 10000) -> String:
	var file := probe.get_base_dir().path_join("dit.txt")
	if not await wait_for(func() -> bool: return FileAccess.file_exists(file), most):
		return ""
	var words := text(file).strip_edges()
	DirAccess.remove_absolute(file)
	return words

func _check_play() -> void:
	var home := pc("joue")
	var probe := _probe(home.path_join("sonde"))
	Guard.program = probe
	Guard.engine = []
	await open_program(home)
	var playing := [true]
	var launched := fake_game(playing)
	screen.tiles.play.pressed.emit()
	check(screen.page == "launcher" and await wait_for(func() -> bool: return not launched.is_empty()), "Jouer: by the launcher")
	check(launched == [[Instances.version_of(Instances.chosen), Instances.chosen]] and screen.app == null and Instances.here.is_empty(), "the version of the game of this instance, in its own program: %s" % [launched])
	check(closed == 0, "the desk stays until the game has taken its place")
	var game := sign_of(Instances.chosen.path_join("launcher"), Folders.OPEN_FILE)
	check(await wait_for(func() -> bool: return closed == 1), "then it closes, as the setting says")
	check(await _said(probe) == "--headless -- --gardien 4242", "its guard waits for the end of the game, without a window")
	screen.launcher_page.child = -1
	# « Non » : il reste.
	await open_program(home)
	Options.write(Options.CLOSES, false)
	launched = fake_game(playing)
	game = null
	screen.tiles.play.pressed.emit()
	await wait_for(func() -> bool: return not launched.is_empty())
	game = sign_of(Instances.chosen.path_join("launcher"), Folders.OPEN_FILE)
	await wait_for(func() -> bool: return screen.launcher_page._told_played)
	await pause(300)
	check(closed == 0 and await _said(probe, 300) == "", "« Non »: it stays open, and has no guard")
	check(screen._why_stay().contains("Le jeu est ouvert"), "it does not give its place to another version of itself during a game")
	# Fermé par le joueur pendant la partie : le gardien prend la suite.
	screen.quit()
	check(closed == 1 and await _said(probe) == "--headless -- --gardien 4242", "closed by the player during the game: the guard takes over")
	screen.launcher_page.child = -1
	game = null
	# Le gardien ne se lance pas : le bureau ne s'en va pas de lui-même.
	await open_program(home)
	Options.write(Options.CLOSES, true)
	Guard.program = home.path_join("absent.exe")
	screen._build_launcher()
	screen._played(4242)
	check(closed == 0, "no guard: the desk stays, someone must read the worlds again")
	Guard.program = probe

# --- Après la partie, bureau resté ouvert ---

func _check_after() -> void:
	var home := pc("joue")
	for returns: bool in [true, false]:
		await open_program(home)
		Options.write(Options.CLOSES, false)
		Options.write(Options.RETURNS, returns)
		var playing := [true]
		var launched := fake_game(playing)
		screen.tiles.play.pressed.emit()
		await wait_for(func() -> bool: return not launched.is_empty() and screen.launcher_page.child != -1)
		# Le jeu prend sa place, puis se ferme.
		Instances.let_go()
		await wait_for(func() -> bool: return screen.launcher_page._told_played)
		playing[0] = false
		await wait_for(func() -> bool: return screen.launcher_page.child == -1)
		check(screen._stays_small == not returns, "« Revenir à OrbMeka Bureau quand je quitte le jeu », %s: the window %s" % ["Oui" if returns else "Non", "comes back" if returns else "stays reduced"])
		await wait_for(func() -> bool: return not screen.launcher_page.busy())
		if not returns:
			for frame in range(5):
				await process_frame
			check(screen._stays_small, "still reduced once the worlds are read")
			screen.open("instances")
			screen.launcher_page.worlds.ask("Quelle copie garder ?", "", [["Celle-ci", func() -> void: pass]])
			await wait_for(func() -> bool: return not screen._stays_small, 3000)
			check(not screen._stays_small and screen.page == "launcher" and screen.launcher_page.worlds.is_visible_in_tree(), "a question on the worlds: it comes back all the same, and shows it")
			screen.launcher_page.worlds.close()
			screen.open("instances")
			screen._stays_small = true
			screen.launcher_page.wrong = "Un monde n'a pas été rangé."
			await wait_for(func() -> bool: return not screen._stays_small, 3000)
			check(not screen._stays_small and screen.page == "launcher", "worlds which could not be put away: it comes back too")
			# Il s'est fermé avant de s'ouvrir.
			screen.launcher_page.wrong = ""
			playing[0] = true
			screen.open("start")
			screen.tiles.play.pressed.emit()
			await wait_for(func() -> bool: return screen.launcher_page.child != -1)
			playing[0] = false
			await wait_for(func() -> bool: return screen.launcher_page.child == -1)
			await wait_for(func() -> bool: return not screen._stays_small, 3000)
			check(not screen._stays_small and screen.launcher_page.status.text.contains("s'est fermée avant de s'ouvrir"), "a game which never opened: it comes back and says so: " + screen.launcher_page.status.text.replace("\n", " / "))
	Options.write(Options.CLOSES, true)
	Options.write(Options.RETURNS, true)

# --- La croix : ce qui est important finit en arrière-plan ---

# Un travail du launcher, qui dure jusqu'à go[0].
func work(go: Array, done := Callable(), what := Page.TO_COPY) -> void:
	screen._build_launcher()
	screen.launcher_page._wait("Copie…", func() -> bool:
		while not go[0]:
			OS.delay_msec(5)
		return true
	, func(_ok: bool) -> void:
		if done.is_valid():
			done.call()
	, what)

func signs(name: String) -> Array:
	return Folders.names_in(Instances._desk_place(), true).filter(func(file: String) -> bool: return file.begins_with(name + "-"))

# La croix qui se voit en haut à droite, et sa couleur.
func cross_now() -> Button:
	var seen := buttons(screen).filter(func(button: Button) -> bool: return button.text == "✕" and button.get_global_rect().has_point(Vector2(root.get_visible_rect().size.x - 40.0, 34.0)))
	return seen[0] if seen.size() == 1 else null

func is_blue(button: Button) -> bool:
	return ["normal", "hover", "pressed"].all(func(state: String) -> bool:
		var color: Color = button.get_theme_stylebox(state).bg_color
		return color.b > color.g * 1.5 and color.b > color.r * 1.5)

# Demande de l'utilisateur (28.12, #499) : celle qui ferme tout est la seule en bleu, et un double-clic sur celle d'une page ne ferme pas tout.
func _check_blue_cross() -> void:
	await open_program(pc("croix-bleue"))
	check(cross_now() == screen.quit_button and is_blue(screen.quit_button), "the cross that closes the desk is blue")
	var corner: Vector2 = screen.quit_button.get_global_rect().get_center()
	for each: String in ["launcher", "instances", "trash", "crash", "storage", "mods", "players"]:
		screen.open(each)
		await process_frame
		var cross := cross_now()
		check(cross != null and not is_blue(cross) and cross.tooltip_text == screen.LauncherTheme.TO_DESK, "« %s »: red, back to the desk" % each)
		await click(corner)
		check(screen.page == "start" and closed == 0, "one click: the desk")
		await click(corner)
		await click(corner)
		check(screen.page == "start" and closed == 0 and not screen._going, "clicked again at once: it stays open")
	await pause(screen.PAUSE_MS + 50)
	await click(corner)
	check(screen._going, "a moment later: it leaves at the first click")
	# Le son du clic finit d'abord.
	check(await wait_for(func() -> bool: return closed == 1, 5000), "and closes")

func _check_cross() -> void:
	var home := pc("croix")
	await open_program(home)
	# 1. Rien d'important.
	screen.quit_button.pressed.emit()
	check(closed == 1 and not screen.finish.on, "nothing important: closed at once")
	check(not auto_accept_quit, "the cross of Windows does not close it by itself")
	await open_program(home)
	screen.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(closed == 1, "it does the same as the one of the screen")
	# 2. Un travail : dit, puis réduit, puis fini.
	await open_program(home)
	var go := [false]
	work(go)
	screen.quit()
	var finish: CanvasLayer = screen.finish
	finish.read_ms = 900
	check(closed == 0 and finish.on and AudioServer.is_bus_mute(0) and screen.launcher_page.closing, "worlds being copied: not closed, and no more sound")
	check(signs("finit").size() == 1 and signs("ouvert").size() == 1, "a sign says that it is finishing: %s" % [signs("")])
	check(await wait_for(func() -> bool: return finish.questions.visible, 3000) and finish.questions.title.text == "Je finis de copier tes mondes, puis je me ferme tout seul.", "it says what it finishes: " + finish.questions.title.text)
	check(not finish.reduced, "long enough to be read")
	await click(screen.tiles.instances.get_global_rect().get_center())
	await key(KEY_ENTER)
	await key(KEY_ESCAPE)
	check(screen.page == "start" and finish.questions.visible, "nothing else answers, neither to the mouse nor to the keyboard")
	check(await wait_for(func() -> bool: return finish.reduced, 3000), "then the window is reduced by itself")
	await pause(200)
	check(closed == 0 and finish.on and screen.launcher_page.busy(), "the work goes on")
	screen.quit()
	check(closed == 0, "the cross again: it still finishes first")
	go[0] = true
	check(await wait_for(func() -> bool: return closed == 1, 3000), "done: closed by itself")
	check(signs("finit").size() == 1, "its sign stays until the program is really gone")
	screen.free()
	check(signs("").is_empty() and auto_accept_quit, "gone: another desk can open")
	AudioServer.set_bus_mute(0, false)
	# La croix deux fois : réduite tout de suite.
	await open_program(home)
	go = [false]
	work(go)
	screen.quit()
	screen.quit()
	check(screen.finish.reduced, "the cross twice: reduced at once")
	# Un travail en commence un autre : les deux finissent.
	var second := [false]
	go[0] = true
	await wait_for(func() -> bool: return not screen.launcher_page.busy() or closed > 0)
	check(await wait_for(func() -> bool: return closed == 1, 3000), "closed after it")
	await open_program(home)
	go = [false]
	work(go, func() -> void: work(second, Callable(), Page.TO_ARRANGE))
	screen.quit()
	go[0] = true
	await pause(400)
	check(closed == 0 and screen.finish.questions.title.text.contains("ranger tes mondes"), "what the first work starts is finished too, and said: " + screen.finish.questions.title.text)
	second[0] = true
	check(await wait_for(func() -> bool: return closed == 1, 3000), "then closed")
	# 3. Un échec : la fenêtre revient, et le dit.
	await open_program(home)
	go = [false]
	work(go, func() -> void: screen.launcher_page.wrong = "Un monde n'a pas été copié : plus de place sur le disque.")
	screen.quit()
	screen.quit()
	go[0] = true
	check(await wait_for(func() -> bool: return not screen.finish.on, 3000) and closed == 0 and not screen.finish.reduced and words_in(screen.finish).contains("plus de place sur le disque"), "it failed: the window comes back and says so")
	check(not AudioServer.is_bus_mute(0) and signs("finit").is_empty() and not screen.launcher_page.closing, "everything works again")
	press(screen.finish, "Rester")
	check(closed == 0 and not screen.finish.questions.visible, "« Rester »")
	screen.quit()
	# Le son du dernier clic finit d'abord (0.1.3.10, #447).
	check(await wait_for(func() -> bool: return closed == 1, 1000), "closed again: a failure already said does not hold it")
	# Une question sur ses mondes.
	await open_program(home)
	go = [false]
	work(go, func() -> void: screen.launcher_page.worlds.ask("Quelle copie garder ?", "", [["Celle-ci", func() -> void: pass]]))
	screen.quit()
	screen.quit()
	go[0] = true
	check(await wait_for(func() -> bool: return not screen.finish.on, 3000) and closed == 0 and screen.page == "launcher" and screen.launcher_page.worlds.is_visible_in_tree() and not screen.finish.questions.visible, "a question on the worlds: the window comes back with it")
	screen.quit()
	check(closed == 1, "the player has seen it: it can be closed, it will be asked again")

# 4. Ce qui compte, et ce qui s'arrête tout de suite.
func _check_what_counts() -> void:
	var home := pc("compte")
	await open_program(home)
	var go := [false]
	work(go, Callable(), "")
	screen.quit()
	check(closed == 1, "a download, or a look at the folders: closed at once")
	go[0] = true
	for each: Array in [[Page.TO_COPY, "de copier"], [Page.TO_ARRANGE, "de ranger"], [Page.TO_READ, "de relire"], [Page.TO_SAVE, "de tout sauvegarder"]]:
		await open_program(home)
		go = [false]
		work(go, Callable(), each[0])
		screen.quit()
		check(closed == 0 and Finish.of(screen._busy_with()).begins_with(each[1]), "finished first: " + screen._busy_with())
		go[0] = true
		await wait_for(func() -> bool: return closed == 1, 3000)
	check(Finish.of("enregistrer") == "d'enregistrer", "in good French")
	# La Poubelle.
	await open_program(home)
	screen.open("trash")
	go = [false]
	screen.trash_page._work("Vallée revient…", func() -> String:
		while not go[0]:
			OS.delay_msec(5)
		return "", func(_path: Variant) -> String: return "")
	screen.quit()
	check(closed == 0 and screen._busy_with() == "changer la Poubelle", "the Poubelle too")
	go[0] = true
	check(await wait_for(func() -> bool: return closed == 1, 3000), "then closed")
	# « Réparer » : regarder s'arrête, réparer se finit.
	await open_program(home)
	screen.open_options("repair")
	var repair: Control = screen.option_pages.repair
	repair.look()
	check(repair.working and screen._busy_with().is_empty(), "« Réparer » only looks: closed at once")
	await wait_for(func() -> bool: return not repair.working)
	var state: int = repair.state
	repair.working = true
	repair.state = repair.FIXING
	check(screen._busy_with() == "réparer tes dossiers", "it repairs: finished first")
	repair.working = false
	repair.state = state
	# Se ranger à sa place, et poser une version déjà téléchargée.
	Start.settle = func() -> String:
		OS.delay_msec(600)
		return "Pas de place."
	await open_program(home)
	screen.quit()
	check(closed == 0 and screen._busy_with() == "ranger OrbMeka Bureau à sa place", "closed as soon as opened: it is put in its place all the same")
	check(await wait_for(func() -> bool: return closed == 1, 3000), "then closed")
	await open_program(home)
	await wait_for(func() -> bool: return Start._settled, 3000)
	check(Versions.news == "Pas de place.", "it could not: said on the page of its versions")
	Versions.news = ""
	Start.settle = func() -> String: return ""
	screen.open_options("start")
	var page: Control = screen.option_pages.start
	page.open_versions()
	var thread := Thread.new()
	go = [false]
	thread.start(func() -> void:
		while not go[0]:
			OS.delay_msec(5))
	page.versions_page.versions.step = "download"
	check(page.busy_with().is_empty(), "a new version of the desk, still being downloaded: does not count")
	page.versions_page.versions.step = ""
	go[0] = true
	thread.wait_to_finish()

# 5. Jamais d'attente sans fin.
func _check_stuck() -> void:
	await open_program(pc("bloque"))
	var go := [false]
	work(go)
	screen.quit()
	var finish: CanvasLayer = screen.finish
	var cuts := [0]
	finish.cut = func() -> void: cuts[0] += 1
	finish.read_ms = 100
	finish.stuck_ms = 700
	await wait_for(func() -> bool: return finish.stuck, 5000)
	check(finish.stuck and not finish.reduced and words_in(finish).contains("n'arrive pas à finir") and words_in(finish).contains("rien n'est perdu"), "nothing moves any more: the window comes back and says so")
	press(finish, "Attendre encore")
	check(not finish.stuck and finish.on and closed == 0, "« Attendre encore »")
	await wait_for(func() -> bool: return finish.stuck, 5000)
	screen.launcher_page.status.text = "Copie… 2 sur 3"
	check(await wait_for(func() -> bool: return not finish.stuck, 2000) and finish.on, "it moves again: the question goes by itself")
	await wait_for(func() -> bool: return finish.stuck, 5000)
	press(finish, "Fermer quand même")
	check(cuts[0] == 1, "« Fermer quand même »")
	go[0] = true
	check(await wait_for(func() -> bool: return closed == 1, 3000), "finished in the end, before the answer: closed")

# --- La porte d'OrbMeka Bureau ---

func open_gate(home: String, words := [], reopen := Callable()) -> Node:
	forget()
	Desk.forced = true
	Desk.words = PackedStringArray(words)
	OS.set_environment("APPDATA", home.replace("/", "\\"))
	var gate: Node = load("res://scenes/desk.tscn").instantiate()
	gate.end = func() -> void: closed += 1
	if reopen.is_valid():
		gate.reopen = reopen
	root.add_child(gate)
	current_scene = gate
	return gate

func _check_gate() -> void:
	var home := pc("porte")
	var gate := open_gate(home)
	check(await wait_for(func() -> bool: return is_instance_valid(current_scene) and current_scene.name == "StartScreen"), "its door, then its screen")
	screen = current_scene
	screen.online = false
	check(screen.page == "start" and Instances.on() and root.title == "OrbMeka Bureau", "with its panels")
	# 6. Le même joueur le rouvre pendant qu'il finit.
	forget()
	var place := home.path_join("Godot/app_userdata").path_join(Desk.PLACE)
	var other := sign_of(place, Finish.FINISHES)
	gate = open_gate(home)
	await pause(400)
	check(current_scene == gate and gate.screen == null and words_in(gate).contains("OrbMeka Bureau finit son travail") and closed == 0, "the one before is still finishing: said, it waits")
	check(Folders.names_in(place, true).any(func(name: String) -> bool: return name.begins_with(Finish.WAITS + "-")) and not Instances.on(), "a sign says that it waits, and nothing else is written")
	other = null
	check(await wait_for(func() -> bool: return is_instance_valid(current_scene) and current_scene.name == "StartScreen"), "finished: it opens by itself")
	screen = current_scene
	check(not Folders.names_in(place, true).any(func(name: String) -> bool: return name.begins_with(Finish.WAITS + "-") or name.begins_with(Finish.FINISHES + "-")), "no sign is left")
	forget()
	other = sign_of(place, Finish.FINISHES)
	gate = open_gate(home)
	await pause(300)
	press(gate, "Fermer")
	check(await wait_for(func() -> bool: return closed == 1, 3000) and gate.screen == null, "« Fermer » instead of waiting")
	other = null
	gate.free()
	# Refusé : dit, avec « Fermer ».
	gate = open_gate(home, [Desk.SANDBOX, trial.path_join("absent")])
	await wait_for(func() -> bool: return gate.questions != null and gate.questions.visible, 5000)
	check(gate.screen == null and not Instances.on() and words_in(gate).contains("ne s'ouvre pas ici") and not DirAccess.dir_exists_absolute(trial.path_join("absent")), "a folder which does not exist: said, nothing is made: " + words_in(gate).replace("\n", " / "))
	press(gate, "Fermer")
	await process_frame
	check(closed == 1, "« Fermer »")
	gate.free()
	# Relancé au bon endroit : celui-ci s'en va sans un mot.
	gate = open_gate(home, [Desk.SANDBOX, trial.path_join("absent")], func() -> int: return 77)
	await wait_for(func() -> bool: return closed == 1, 5000)
	check(closed == 1 and gate.questions == null, "opened again where it should be: this one closes, without a word")
	gate.free()
	# Déjà ouvert.
	other = sign_of(place, Instances.DESK_SIGN)
	gate = open_gate(home)
	await wait_for(func() -> bool: return gate.questions != null and gate.questions.visible and not gate.questions.buttons.get_children().is_empty(), 8000)
	check(words_in(gate).contains("est déjà là") and gate.screen == null, "already open: said: " + words_in(gate).replace("\n", " / "))
	other = null
	gate.free()

# Ce que la porte a voulu ouvrir : [adresse, mots]. Rien ne se lance pour de vrai.
var ran := []

# Un faux programme de cette version, à sa place dans versions/.
func put_desk(home: String, version: String) -> String:
	var path := home.path_join("Godot/app_userdata").path_join(Desk.PLACE).path_join("versions/%s/OrbMeka-Bureau.exe" % version)
	put(path, version)
	return path

func asked_something(gate: Node) -> bool:
	return gate.questions != null and gate.questions.visible and not gate.questions.buttons.get_children().is_empty() and not gate.questions.safe_button.disabled

# Des dossiers rangés par une version plus récente : jamais seulement « Fermer ».
func _check_newer_arranged() -> void:
	var home := pc("range-autrement")
	var place := home.path_join("Godot/app_userdata")
	put(place.path_join(Instances.BUREAU).path_join(Instances.BUREAU_NOTE), JSON.stringify({Instances.BUREAU_KEY: Instances.BUREAU_LAYOUT + 1}))
	var before := files(place)
	var gate := open_gate(home)
	await wait_for(func() -> bool: return asked_something(gate), 5000)
	check(buttons(gate).any(func(button: Button) -> bool: return button.text == "Télécharger le plus récent"), "arranged by a newer version, which is not here: it can be downloaded: " + words_in(gate).replace("\n", " / "))
	var addresses := []
	gate.open_address = func(address: String) -> Error:
		addresses.append(address)
		return OK
	press(gate, "Télécharger le plus récent")
	check(addresses == [Launcher.DOWNLOADS] and closed == 0 and words_in(gate).contains(Launcher.DOWNLOADS), "the official page, and its address stays readable")
	press(gate, "Fermer")
	check(closed == 1 and files(place) == before, "« Fermer » stays, and nothing was written")
	gate.free()
	var newer := put_desk(home, "0.99")
	ran = []
	Versions.launch = func(path: String, words: Array) -> int:
		ran.append([path, words])
		return -1
	gate = open_gate(home, [Desk.REPAIR])
	await wait_for(func() -> bool: return asked_something(gate), 5000)
	check(root.gui_get_focus_owner() != null and root.gui_get_focus_owner().text == "Ouvrir OrbMeka Bureau 0.99", "a newer one is here: its button, first for the keyboard")
	press(gate, "Ouvrir OrbMeka Bureau 0.99")
	await wait_for(func() -> bool: return asked_something(gate) and words_in(gate).contains("0.99 ne s'est pas ouvert"), 5000)
	check(ran == [[newer, [Desk.REPAIR, Desk.NEWEST]]] and closed == 0 and words_in(gate).contains("0.99 ne s'est pas ouvert") and buttons(gate).any(func(button: Button) -> bool: return button.text == "Télécharger le plus récent"), "with the same words; it does not open: said, and another way out: %s" % str(ran))
	gate.free()
	Versions.launch = Versions.run

# Un deuxième clic pendant qu'une version laisse sa place à une autre : il attend, et ne prend jamais la place de celle qui arrive.
func _check_turn() -> void:
	var home := pc("passage")
	var place := home.path_join("Godot/app_userdata").path_join(Desk.PLACE)
	var other := sign_of(place, "passe")
	var gate := open_gate(home)
	await pause(600)
	check(gate.screen == null and not asked_something(gate) and not Instances.on() and signs_in(place, "ouvert") == 0, "a version is opening: this one does not go in")
	check(await wait_for(func() -> bool: return asked_something(gate), 3000) and words_in(gate).contains("OrbMeka Bureau s'ouvre"), "and says so after a second: " + words_in(gate).replace("\n", " / "))
	var arrived := sign_of(place, "ouvert")
	other = null
	check(await wait_for(func() -> bool: return words_in(gate).contains("est déjà là"), 5000) and gate.screen == null, "the other one is open: said")
	check(signs_in(place, "passe") == 0, "no sign is left")
	arrived = null
	gate.free()
	# L'autre ne s'est pas ouverte : il s'ouvre.
	other = sign_of(place, "passe")
	gate = open_gate(home)
	await pause(300)
	other = null
	check(await wait_for(func() -> bool: return is_instance_valid(current_scene) and current_scene.name == "StartScreen"), "the other one did not open: this one does")
	screen = current_scene
	check(signs_in(place, "passe") == 0 and signs_in(place, "ouvert") == 1, "with its own sign only")
	forget()
	other = sign_of(place, "passe")
	gate = open_gate(home)
	await wait_for(func() -> bool: return asked_something(gate), 4000)
	press(gate, "Fermer")
	check(await wait_for(func() -> bool: return closed == 1, 2000) and gate.screen == null and not Instances.on(), "« Fermer » instead of waiting")
	gate.free()
	# La version qui arrive : on lui tient la porte, elle n'attend pas.
	OS.set_environment(Desk.PASSED, "1")
	gate = open_gate(home)
	check(await wait_for(func() -> bool: return is_instance_valid(current_scene) and current_scene.name == "StartScreen", 5000) and not OS.has_environment(Desk.PASSED), "the one which is let in: opens at once, and never hands it on")
	screen = current_scene
	forget()
	# Refusée, elle rend la main sans un mot : c'est l'autre qui parle.
	OS.set_environment(Desk.PASSED, "1")
	gate = open_gate(home, [Desk.SANDBOX, trial.path_join("absent")])
	await pause(500)
	gate.free()
	put(home.path_join("Godot/app_userdata").path_join(Instances.BUREAU).path_join(Instances.BUREAU_NOTE), JSON.stringify({Instances.BUREAU_KEY: Instances.BUREAU_LAYOUT + 1}))
	OS.set_environment(Desk.PASSED, "1")
	gate = open_gate(home)
	check(await wait_for(func() -> bool: return closed == 1, 3000) and gate.questions == null, "let in, but it cannot open: it leaves without a word")
	gate.free()
	put(home.path_join("Godot/app_userdata").path_join(Instances.BUREAU).path_join(Instances.BUREAU_NOTE), "{}")
	# Restée d'un autre jour, ou reçue d'un programme qui ne tient rien : comme si elle n'était pas là.
	for number: String in ["2", "x", str(OS.get_process_id())]:
		OS.set_environment(Desk.PASSED, number)
		gate = open_gate(home)
		await pause(400)
		check(gate.screen == null and not Instances.on() and not OS.has_environment(Desk.PASSED), "an old or borrowed word fools nobody (%s)" % number)
		gate.free()
	other = null

func opened() -> bool:
	return is_instance_valid(current_scene) and current_scene.name == "StartScreen"

# Un vieux fichier, ouvert depuis Téléchargements, alors qu'une version plus récente est sur ce PC : elle s'ouvre, sans question (0.1.3.11, #496).
func _check_old_file() -> void:
	var home := pc("vieux-fichier")
	var place := home.path_join("Godot/app_userdata").path_join(Desk.PLACE)
	var newer := put_desk(home, "0.2")
	put(place.path_join(Desk.PROGRAM), "0.2")
	put(place.path_join("place.json"), "{\"version\": \"0.2\"}")
	var usual := [Versions.program_path, Versions.mine]
	Versions.program_path = home.path_join("Telechargements/OrbMeka-Bureau.exe")
	Versions.mine = "0.1"
	# Elle ne s'ouvre pas, à aucun des deux endroits : celui-ci s'ouvre, et le dit. Une fois.
	ran = []
	Versions.launch = func(path: String, words: Array) -> int:
		ran.append([path, words])
		return -1
	var gate := open_gate(home, [Desk.REPAIR])
	check(await wait_for(opened, 5000) and ran == [[newer, [Desk.REPAIR]], [place.path_join(Desk.PROGRAM), [Desk.REPAIR]]], "no question; the newest does not open, wherever it is: this one does: %s" % str(ran))
	screen = current_scene
	check(words_in(screen).contains("0.2 ne s'est pas ouvert : tu es dans la 0.1"), "and it says it")
	var look := Instances.chosen
	var own: String = Options._file()
	forget()
	ran = []
	gate = open_gate(home)
	check(await wait_for(opened, 5000) and ran.is_empty() and Versions.news == "", "at the next start, not tried again")
	screen = current_scene
	forget()
	DirAccess.remove_absolute(place.path_join("essai.json"))
	Versions._missed = {}
	# Elle met du temps : dit, avec l'aspect choisi pour OrbMeka Bureau (#485), et la taille du texte de l'instance où est le joueur.
	put(own, JSON.stringify({Options.LOOK: "light"}))
	put(look.path_join("parametres/video/affichage-et-qualite.json"), JSON.stringify({"theme_mode": "dark", "text_px": 20}))
	var before := files(look)
	# Un petit programme de Windows, qui ne fait qu'attendre.
	var pids := []
	Versions.launch = func(_path: String, _words: Array) -> int:
		pids.append(OS.create_process("ping", ["-n", "30", "127.0.0.1"]))
		return pids[0]
	gate = open_gate(home)
	await wait_for(func() -> bool: return gate.questions != null and gate.questions.visible, 5000)
	check(words_in(gate).contains("OrbMeka Bureau s'ouvre") and not look.is_empty() and gate._back.color == LauncherTheme.palette("light").screen and gate._back.theme.get_font_size("normal_font_size", "RichTextLabel") > LauncherTheme.build(1.0, "light").get_font_size("normal_font_size", "RichTextLabel") and files(look) == before, "in the look of the desk and his text size, only read")
	put(place.path_join("ouvert-%d.txt" % pids[0]), "")
	var arrived := FileAccess.open(place.path_join("ouvert-%d.txt" % pids[0]), FileAccess.READ)
	check(await wait_for(func() -> bool: return closed == 1, 5000) and not opened() and not Instances.on() and signs_in(place, "passe") == 0, "it opens: this one leaves")
	gate.free()
	# Un bureau est déjà là : c'est ça qu'il faut dire.
	gate = open_gate(home)
	await wait_for(func() -> bool: return asked_something(gate), 5000)
	check(words_in(gate).contains("est déjà là"), "a desk is already open: said")
	gate.free()
	arrived = null
	OS.kill(pids[0])
	forget()
	Versions.launch = Versions.run
	Versions.program_path = usual[0]
	Versions.mine = usual[1]
	Versions._missed = {}

func signs_in(place: String, name: String) -> int:
	return Folders.names_in(place, true).filter(func(file: String) -> bool: return file.begins_with(name + "-")).size()

# --- 7. Coupé en pleine copie : rien de perdu ---

# Faits par une ancienne version du jeu, dans le dossier OrbMeka.
func old_worlds(home: String, zones: int) -> void:
	forget()
	OS.set_environment("APPDATA", home.replace("/", "\\"))
	DirAccess.make_dir_recursive_absolute(home.path_join(Instances.TAIL))
	var old: RefCounted = load("res://scripts/world/world_catalog.gd").new()
	for name: String in ["Vallée", "Lac"]:
		old.create_world(name, "12")
		for index in range(zones):
			put(home.path_join(Instances.TAIL).path_join("mondes/%s/zones/zone_%d_0_0.bin" % [name, index]), "%s %d" % [name, index])

# L'autre programme : un vrai bureau, qui copie les anciens mondes ; le joueur le ferme en pleine copie.
func _other_desk(args: PackedStringArray) -> void:
	trial_name = args[1].trim_prefix(ProjectSettings.globalize_path(Essais.ROOT) + "/").get_slice("/", 0)
	trial = ProjectSettings.globalize_path(Essais.ROOT).path_join(trial_name)
	Start.settle = func() -> String: return ""
	await open_program(args[1])
	var page: Control = screen.launcher_page
	await wait_for(func() -> bool: return page.worlds.visible and not page.busy())
	press(page.worlds, "Copier tous")
	var mondes := Instances.chosen.path_join("mondes")
	await wait_for(func() -> bool: return files(mondes).size() > 200)
	screen.quit()
	put(args[2], JSON.stringify({"finit": screen.finish.on, "words": screen._busy_with(), "closed": closed}))
	await wait_for(func() -> bool: return closed > 0, 60000)
	put(args[2] + ".fini", "")
	quit()

func _check_cut() -> void:
	var home := pc("coupe")
	old_worlds(home, FILES)
	var common := home.path_join(Instances.TAIL)
	var before := files(common)
	var said := trial.path_join("autre.json")
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/bureau_ecran_test.gd", "--", CUT, home, said])
	await wait_for(func() -> bool: return not Folders.read(said).is_empty(), 60000)
	var place := home.path_join("Godot/app_userdata").path_join(Desk.PLACE)
	var working: bool = Finish.working(place)
	OS.kill(pid)
	await wait_for(func() -> bool: return not OS.is_process_running(pid), 10000)
	var other := Folders.read(said)
	check(other.get("finit") == true and other.get("words") == Page.TO_COPY and other.get("closed") == 0.0 and working, "another desk, closed while it copies the worlds: it goes on: %s" % [other])
	# Windows le dit arrêté un peu avant d'avoir refermé ses fichiers, surtout quand le PC travaille.
	var killed_at := Time.get_ticks_msec()
	check(await wait_for(func() -> bool: return not Finish.working(place), 5000) and not FileAccess.file_exists(said + ".fini"), "stopped by force in the middle: its sign holds nobody (%d ms)" % (Time.get_ticks_msec() - killed_at))
	var now := files(common)
	check(before.keys().all(func(name: String) -> bool: return now.get(name) == before[name]), "the original worlds have not changed")
	var mine := home.path_join("Godot/app_userdata/OrbMeka-bureau/instances/Mon jeu")
	var half := files(mine.path_join("mondes")).size()
	check(half > 0 and half < 2 * FILES, "the copy was really cut in the middle: %d files" % half)
	# Le prochain départ.
	await open_program(home)
	var page: Control = screen.launcher_page
	check(screen.page == "launcher" and await wait_for(func() -> bool: return page.worlds.visible and not page.busy()), "the next start asks again")
	var listed: Array = Copies.worlds_of(Instances.index_of(mine))
	check(listed.size() < 2, "a half-copied world is never shown as a world: %s" % [listed.map(func(item: Dictionary) -> String: return item.name)])
	press(page.worlds, "Copier")
	await wait_for(func() -> bool: return screen.page == "start" and not page.busy(), 60000)
	listed = Copies.worlds_of(Instances.index_of(mine))
	var names := listed.map(func(item: Dictionary) -> String: return item.name)
	names.sort()
	check(names == ["Lac", "Vallée"], "both worlds are there, once each: %s" % [names])
	var copied := files(mine.path_join("mondes"))
	check(["Vallée", "Lac"].all(func(name: String) -> bool: return range(FILES).all(func(index: int) -> bool:
		var file := "%s/zones/zone_%d_0_0.bin" % [name, index]
		return copied.get(file) == before["mondes/" + file])), "whole, to the last file")
	check(copied.keys().all(func(file: String) -> bool: return file.begins_with("Vallée/") or file.begins_with("Lac/") or not file.contains("/")), "nothing is left of the copy which was cut")
	now = files(common)
	check(before.keys().all(func(name: String) -> bool: return now.get(name) == before[name]), "and the originals are still the same")

# --- La porte du jeu ---

func _check_door() -> void:
	# Des mondes à reprendre : la question, seule.
	var home := pc("jeu")
	old_worlds(home, 1)
	await open_program(home, false)
	await wait_for(func() -> bool: return screen.launcher_page != null and screen.launcher_page.worlds.visible and not screen.launcher_page.busy())
	await process_frame
	check(screen._door and not screen.home.visible and screen.header == null and root.title == "OrbMeka" and not screen.waiting.visible, "the game: a question on the worlds, and none of the panels")
	# Fermé pendant une copie : pareil que le bureau, avec le nom du jeu.
	var go := [false]
	screen.launcher_page.worlds.close()
	work(go)
	await process_frame
	check(screen.waiting.visible and screen.waiting.text == "Un instant : OrbMeka finit de copier tes mondes…", "it says what it waits for: " + screen.waiting.text)
	screen.quit()
	check(closed == 0 and screen.finish.on and screen.finish.program == "OrbMeka" and signs("finit").is_empty(), "closed before the game is there: its work is finished first, and it is not taken for the desk")
	go[0] = true
	check(await wait_for(func() -> bool: return closed == 1, 5000) and screen.app == null and not screen._asked, "then closed, without opening the game")
	# Rien à demander : « Ouverture du jeu… », puis l'accueil.
	home = pc("jeu2")
	await open_program(home, false)
	check(screen.waiting.visible and screen.waiting.text == "Ouverture du jeu…" and not screen.home.visible and screen.tiles.play.is_visible_in_tree() == false, "nothing to ask: « Ouverture du jeu… »")
	check(await wait_for(func() -> bool: return screen.app != null and not screen.layer.visible) and screen.app.page == "home", "then the game's home")
	screen.app._world_asked = true
	check(not screen._closes and not auto_accept_quit, "from now on the game answers to the cross of Windows")
	screen.app.leaving.close = func() -> void: closed += 1
	screen.quit()
	check(await wait_for(func() -> bool: return closed == 1, 5000) and screen.finish == null, "and « Quitter » is its own")
	await leave_game()

# --- Le Web, et les autres systèmes : rien ne change ---

func _check_web() -> void:
	forget()
	Desk.forced = null
	Desk.words = PackedStringArray()
	Launcher.root = trial.path_join("launcher-web")
	await open_screen()
	check(not Instances.on() and screen.page == "start" and screen.home.visible and not screen._door and root.title == "OrbMeka", "without instances: the panels, as before")
	check(screen.header == null and screen.finish == null and not screen._closes and auto_accept_quit, "none of what is only for the desk")
	check(screen._options_title("instances") == "Paramètres des instances" and screen.quit_button.tooltip_text == "Fermer OrbMeka", "the same titles as before")
	check(not is_blue(screen.quit_button), "and the same red cross")
	screen.tiles.play.pressed.emit()
	check(screen.tile_names.play.text == "Ouverture du jeu…", "Jouer: the game of this program")
	check(await wait_for(func() -> bool: return screen.app != null and not screen.layer.visible), "which opens")
	if screen.app != null:
		screen.app._world_asked = true
	await leave_game()

# Le monde se lit peut-être déjà sur un autre fil : fermer au milieu arrête le moteur d'un coup.
func leave_game() -> void:
	if ResourceLoader.load_threaded_get_status("res://scenes/world.tscn") == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		ResourceLoader.load_threaded_get("res://scenes/world.tscn")
	await process_frame
	await process_frame
	forget()
	await process_frame
