extends SceneTree
# 0.1.3.10 (#447) : les sons des boutons d'OrbMeka Bureau : survol, clic et retour, sur tous ses boutons, lus après l'affichage, jamais deux pour un clic, avec leur volume.
# Puis « Mods » (#443). Tout dans un dossier d'essai. Relancé une fois dans un vrai programme à part, fermé pendant un son : ni erreur, ni plantage.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Options = preload("res://scripts/launcher/desk_options.gd")
const Sounds = preload("res://scripts/launcher/desk_sounds.gd")
const Mods = preload("res://scripts/launcher/mods_page.gd")
const Start = preload("res://scripts/launcher/start_screen.gd")
const Essais = preload("res://tools/essais.gd")
const CLOSE := "--ferme-pendant-un-son"
var checks := 0
var failures := 0
var trial := ""
var trial_name := "bs%d" % OS.get_process_id()
var usual_root := Launcher.root
var screen: Node

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func frames(count: int) -> void:
	for index in range(count):
		await process_frame

func forget() -> void:
	if is_instance_valid(screen):
		screen.get_parent().remove_child(screen)
		screen.free()
	screen = null
	current_scene = null
	Instances._stay_in("")
	Instances.let_go()
	Instances.leave_desk()
	Instances.common = ""
	Instances.root = ""
	Instances.chosen = ""
	Instances.after = ""
	Instances.news = ""
	Instances.refused = ""
	Instances.last_error = ""
	Instances._stuck = {}
	Instances._brought = false
	Instances.alone = false
	Instances.waiting = false
	Launcher.home = ""
	Launcher.notes = ""
	Launcher.root = usual_root
	Launcher.sources = Callable()

func open_program(home: String, desk := true) -> void:
	forget()
	Desk.forced = desk
	Desk.words = PackedStringArray()
	DirAccess.make_dir_recursive_absolute(home)
	OS.set_environment("APPDATA", home.replace("/", "\\"))
	screen = load("res://scenes/start.tscn").instantiate()
	screen.online = false
	screen.close_program = func() -> void: pass
	root.add_child(screen)
	current_scene = screen

func buttons(parent: Node) -> Array:
	return parent.find_children("*", "BaseButton", true, false).filter(func(button: BaseButton) -> bool: return not button.is_queued_for_deletion())

# Ce qu'un clic a fait entendre.
func heard(button: BaseButton) -> Array:
	await process_frame
	screen.sounds.played.clear()
	button.pressed.emit()
	return screen.sounds.played.duplicate()

func move_to(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	root.push_input(event)
	await process_frame

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var args := OS.get_cmdline_user_args()
	var usual := Start.settle
	Start.settle = func() -> String: return ""
	if CLOSE in args:
		await _close_while_sounding(args[args.find(CLOSE) + 1], usual)
		return
	var real := OS.get_environment("APPDATA")
	trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
	if Launcher.supported():
		await _check_sounds()
		await _check_volume()
		await _check_mods()
		await _check_closing()
	await _check_game()
	forget()
	Start.settle = usual
	Desk.forced = null
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	print("RESULT: %d desk sound checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _check_sounds() -> void:
	open_program(trial.path_join("sons"))
	check(screen.sounds.players.is_empty(), "nothing is read before the first picture")
	await frames(5)
	var made: Dictionary = screen.sounds.players
	check(made.keys() == ["hover", "click", "back"] and made.values().all(func(player: AudioStreamPlayer) -> bool: return player.stream != null), "then the three sounds")
	check(Sounds.SOUNDS.values().all(func(path: String) -> bool: return FileAccess.get_file_as_string("res://assets/sounds/CREDITS.txt").contains(path.get_file().get_basename())), "their source is credited")
	check(not FileAccess.get_file_as_string("res://scripts/launcher/desk_sounds.gd").contains("load(\"res://scripts/sounds"), "without the sounds of the game")
	check(await heard(screen.tiles.trash) == ["click"], "a panel: a click")
	check(await heard(screen.trash_page.back_button) == ["back"], "the arrow: back")
	check(await heard(screen.tiles.mods) == ["click"] and await heard(screen.mods.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button.text == "✕")[0]) == ["back"], "the cross of an application: back")
	# Toutes les pages, et ce qu'elles refont : chaque bouton est branché une seule fois.
	var pages := 0
	for id: String in Start.APPS:
		if id == "play":
			continue
		screen.choose(id)
		await frames(6)
		pages += 1
		var all := buttons(screen)
		var wired := all.filter(func(button: BaseButton) -> bool: return button.pressed.get_connections().filter(func(each: Dictionary) -> bool: return each.callable.get_object() == screen.sounds).size() == 1)
		check(wired.size() == all.size(), "%s: each button once (%d of %d)" % [id, wired.size(), all.size()])
	screen.open_options("start")
	await frames(3)
	screen.option_pages.start.open_versions()
	await frames(3)
	check(buttons(screen.options).all(func(button: BaseButton) -> bool: return button.pressed.is_connected(screen.sounds.press)), "its settings too")
	# Une page qui le demande en plus.
	var twice := Button.new()
	twice.text = "Annuler"
	screen.root.add_child(twice)
	screen.sounds.attach(twice)
	check(await heard(twice) == ["back"], "asked twice, heard once: Annuler, back")
	await process_frame
	screen.sounds.played.clear()
	screen.sounds.press(twice)
	screen.sounds.press(screen.tiles.trash)
	check(screen.sounds.played == ["back"], "a click that starts another: one sound")
	twice.free()
	# Le survol, avec une vraie souris d'essai.
	screen.open("start")
	await frames(3)
	screen.sounds.played.clear()
	await move_to(Vector2(2, 300))
	await move_to(screen.tiles.trash.get_global_rect().get_center())
	check(screen.sounds.played.is_empty(), "the mouse comes on a panel: nothing yet")
	await create_timer(0.25).timeout
	check(screen.sounds.played == ["hover"], "it stays there: heard once: %s" % str(screen.sounds.played))
	screen.tiles.trash.mouse_entered.emit()
	await create_timer(0.25).timeout
	check(screen.sounds.played == ["hover"], "a list made again under a still mouse: nothing")
	screen.tiles.play.disabled = true
	await move_to(screen.tiles.play.get_global_rect().get_center())
	await create_timer(0.25).timeout
	check(screen.sounds.played == ["hover"], "nor on a button that does nothing")
	screen.tiles.play.disabled = false
	# En passant vite (#501) : rien ; un clic tout de suite : lui seul.
	screen.sounds.played.clear()
	for id: String in ["trash", "storage", "mods", "play", "repair", "instances", "launcher"]:
		await move_to(screen.tiles[id].get_global_rect().get_center())
	await move_to(Vector2(2, 300))
	await create_timer(0.25).timeout
	check(screen.sounds.played.is_empty(), "passing quickly over seven of them: silent: %s" % str(screen.sounds.played))
	await move_to(screen.tiles.storage.get_global_rect().get_center())
	screen.sounds.press(screen.tiles.storage)
	await create_timer(0.25).timeout
	check(screen.sounds.played == ["click"], "clicked at once: only the click: %s" % str(screen.sounds.played))
	# Cet écran refait (une autre instance) : les mêmes sons, ses nouveaux boutons.
	var before: Node = screen.sounds
	screen._restart()
	screen = current_scene
	await frames(3)
	check(screen.sounds == before and before.is_inside_tree() and await heard(screen.tiles.trash) == ["click"], "the screen made again keeps them")

func _check_volume() -> void:
	open_program(trial.path_join("volume"))
	await frames(5)
	check(is_equal_approx(screen.sounds.volume, 60.0) and absf(screen.sounds.players.click.volume_db - linear_to_db(0.6)) < 0.01, "60 at first")
	screen.open_options("start")
	var page: Control = screen.option_pages.start
	check(page.volume_bar.value == 60.0 and page.volume_note.text.begins_with("60 %"), "shown in the settings: " + page.volume_note.text)
	screen.sounds.played.clear()
	page.volume_bar.value = 30.0
	check(is_equal_approx(screen.sounds.volume, 30.0) and screen.sounds.played.is_empty() and Options.volume() == 60.0, "it follows at once")
	await create_timer(0.5).timeout
	check(screen.sounds.played == ["click"] and Folders.read(Options._file()).get(Options.VOLUME) == 30.0, "still: kept, and one example")
	page.volume_bar.value = 0.0
	await create_timer(0.5).timeout
	check(page.volume_note.text == "Muet." and await heard(screen.options_back) == [], "0: silent")
	open_program(trial.path_join("volume"))
	await frames(5)
	check(screen.sounds.volume == 0.0, "still silent the next time")
	screen.open_options("start")
	page = screen.option_pages.start
	page.volume_bar.value = 45.0
	open_program(trial.path_join("volume"))
	await frames(5)
	check(screen.sounds.volume == 45.0, "closed before it was still: kept all the same (%s)" % screen.sounds.volume)
	Options.write(Options.VOLUME, "fort")
	check(Options.volume() == 60.0, "not a number: the usual one")
	Options.write(Options.VOLUME, 900)
	check(Options.volume() == 100.0, "never louder than 100")

func _check_mods() -> void:
	var home := trial.path_join("mods")
	open_program(home)
	await frames(5)
	check(screen.tile_notes.mods.is_visible_in_tree() and screen.tile_notes.mods.text == Mods.SOON and Mods.SOON.replace("\u00a0", " ") == "Peut-être disponible à partir de la version du jeu 0.2", "« Mods » tells when it comes")
	screen.tiles.mods.pressed.emit()
	await frames(2)
	check(screen.page == "mods" and screen.mods_page.is_visible_in_tree() and screen.mods_page.words.text == Mods.SOON and screen.header.words.text.begins_with("Mods") and root.gui_get_focus_owner() == screen.mods_back, "its page")
	screen._go_back()
	check(screen.page == "start", "and back")
	check(not DirAccess.dir_exists_absolute(Instances.chosen.path_join("mods")), "no folder is made")
	var bottoms := ["repair", "play", "mods"].map(func(id: String) -> Rect2: return screen.tiles[id].get_global_rect())
	check(bottoms.all(func(rect: Rect2) -> bool: return absf(rect.position.y - bottoms[0].position.y) < 2.0 and absf(rect.size.y - bottoms[0].size.y) < 2.0), "the three small panels are on one line")

# Dans un vrai programme : la croix, pendant un son.
func _check_closing() -> void:
	var output := []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/bureau_sons_test.gd", "--", CLOSE, trial.path_join("ferme")], output, true)
	var said := "\n".join(output)
	check(code == 0 and said.contains("SON EN COURS"), "closed during a sound: stops normally (%d)" % code)
	var wrong := Array(said.split("\n")).filter(func(line: String) -> bool: return line.contains("ERROR") or line.contains("WARNING") or line.contains("eaked"))
	check(wrong.is_empty(), "without a single error " + str(wrong.slice(0, 4)))

func _close_while_sounding(home: String, usual: Callable) -> void:
	open_program(home)
	screen.close_program = func() -> void: quit(0)
	await frames(6)
	# Rendue avant la fin : sinon le moteur s'arrête d'un coup en l'effaçant, sans rapport avec les sons (bureau_ecran_test.gd).
	Start.settle = usual
	screen.quit_button.pressed.emit()
	if screen.sounds.players.back.playing:
		print("SON EN COURS")

# Dans le jeu (et sur le Web) : rien de tout cela, ses boutons gardent les sons des menus.
func _check_game() -> void:
	forget()
	Desk.forced = false
	Launcher.root = trial.path_join("launcher")
	screen = load("res://scenes/start.tscn").instantiate()
	screen.online = false
	screen.settings = load("res://scripts/menus/user_settings.gd").new(trial.path_join("reglages.json"))
	screen.catalog = load("res://scripts/world/world_catalog.gd").new(trial.path_join("mondes.json"))
	root.add_child(screen)
	# Le jeu ne se prépare pas dessous.
	screen.set_process(false)
	await frames(4)
	check(screen.sounds == null and screen.find_child("DeskSounds", true, false) == null, "the game and the Web: nothing changes")
	check(screen.tile_notes.mods.text == Mods.SOON_WEB and Mods.SOON_WEB.replace("\u00a0", " ") == "Seulement sur Windows, peut-être à partir de la version du jeu 0.2", "« Mods » there: only on Windows")
	screen.tiles.mods.pressed.emit()
	await frames(2)
	check(screen.mods_page.words.text == Mods.SOON_WEB and (screen.preview == null or not screen.preview.visible), "its page")
