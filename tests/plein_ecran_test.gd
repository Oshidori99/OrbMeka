extends SceneTree
# 0.1.3.11 (#505) : le plein écran du jeu : le réglage, F11 partout, la fenêtre qui revient comme avant. Une fausse fenêtre dans celle de l'essai : jamais un vrai
# plein écran sur le PC du joueur.
const Settings = preload("res://scripts/menus/user_settings.gd")
const FullScreen = preload("res://scripts/menus/full_screen.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Essais = preload("res://tools/essais.gd")
var checks := 0
var failures := 0
var folder := ""
var window: Window

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func key(code: Key, down: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	event.echo = echo
	root.push_input(event)

func press(echo := false) -> void:
	key(KEY_F11, true, echo)
	key(KEY_F11, false)
	await process_frame

# Tout Échap que le reste du jeu reçoit.
class Spy extends Node:
	var got: Array[String] = []
	func _input(event: InputEvent) -> void:
		if event is InputEventKey and event.keycode == KEY_ESCAPE:
			got.append(("echo" if event.is_echo() else "down") if event.is_action_pressed("ui_cancel", true) else "up")

var now := 0
var spy: Spy

# Échap tenu pendant ms, sur la montre de l'essai.
func escape(ms: int, repeats := 0) -> void:
	key(KEY_ESCAPE, true)
	for index in range(repeats):
		key(KEY_ESCAPE, true, true)
	now += ms
	await process_frame
	await process_frame
	key(KEY_ESCAPE, false)
	await process_frame

func whole(app: Control) -> void:
	if not FullScreen.on(window):
		FullScreen.current._change(true)
	if not FullScreen.on(window):
		check(false, "the whole screen again")

# Le réglage et son fichier disent toujours « Fenêtre ».
func unsaved(settings: RefCounted) -> bool:
	return settings.values.window_mode == "window" and Settings.new(settings.storage_path).values.window_mode == "window"

# Le bouton choisi au clavier, comme un vrai clic.
func accept(button: Button) -> void:
	button.grab_focus()
	key(KEY_ENTER, true)
	key(KEY_ENTER, false)

func place(where: Rect2i) -> void:
	window.size = where.size
	window.position = where.position

func _run() -> void:
	folder = Essais.du_test("plein_ecran")
	var settings := Settings.new(folder.path_join("reglages.json"))
	check(settings.values.window_mode == "window", "a window at first")
	FullScreen.follow(settings)
	check(FullScreen.current == null and not FullScreen.works(), "a trial never touches the real window")
	Desk.forced = true
	check(not FullScreen.offered() and not FullScreen.works(), "never in OrbMeka Bureau")
	Desk.forced = null
	root.gui_embed_subwindows = true
	window = Window.new()
	window.min_size = Vector2i(200, 100)
	# Sinon elle prendrait les touches de la fenêtre principale.
	window.unfocusable = true
	root.add_child(window)
	var before := Rect2i(120, 90, 640, 360)
	place(before)
	var maker: Node = FullScreen.new()
	maker.window = window
	maker.screens = func() -> Array: return [Rect2i(0, 0, 1280, 720)]
	maker.clock = func() -> int: return now
	FullScreen.current = maker
	root.add_child(maker)
	FullScreen.follow(settings)
	check(not FullScreen.on(window) and not FullScreen.on(null), "it starts in a window")
	await _check_menus(settings, maker, before)
	_check_window(settings, maker, before)
	maker.free()
	check(FullScreen.current == null, "gone with the program")
	window.free()
	print("RESULT: %d full screen checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _check_menus(settings: RefCounted, maker: Node, before: Rect2i) -> void:
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = settings
	app.catalog = load("res://scripts/world/world_catalog.gd").new(folder.path_join("mondes.json"))
	app._world_asked = true
	root.add_child(app)
	current_scene = app
	await process_frame
	await process_frame
	check(maker.get_index() == root.get_child_count() - 1, "always the last one: it hears F11 first")
	await press()
	check(FullScreen.on(window) and unsaved(settings), "F11 at home: the whole screen, for now only: nothing saved")
	await press(true)
	check(FullScreen.on(window), "F11 held: only once")
	app.show_page("settings")
	app.show_settings_section("video")
	await process_frame
	check(app.settings_page == "Écran" and app.choice_buttons.window_mode.values().all(func(button: Button) -> bool: return button.icon != null) and app.settings_pages.video["Écran"].tab.icon != null, "Vidéo opens on it, with its images")
	check(app.choice_buttons.window_mode.window.button_pressed and app.choice_buttons.window_mode.window.is_visible_in_tree(), "Vidéo shows the setting, not the screen")
	accept(app.choice_buttons.window_mode.window)
	check(not FullScreen.on(window) and Rect2i(window.position, window.size) == before, "« Fenêtre », already chosen: applied at once, the same place and size")
	await press()
	check(FullScreen.on(window) and app.choice_buttons.window_mode.window.button_pressed, "F11 in the settings: the page keeps the setting")
	app._choose("shadows", "far")
	app.reset_setting("shadows")
	app.reset_category("Distances")
	check(FullScreen.on(window) and unsaved(settings), "other settings changed, and their ↻: the screen stays")
	app.reset_setting("window_mode")
	check(not FullScreen.on(window), "↻ of this line: the default, a window")
	accept(app.switch_screen_button)
	check(app.switch_screen_button.is_visible_in_tree() and app.switch_screen_button.icon != null and FullScreen.on(window) and unsaved(settings) and app.choice_buttons.window_mode.window.button_pressed, "« Basculer »: the whole screen, nothing saved")
	app.reset_category("Écran")
	check(not FullScreen.on(window), "↻ of the page: the default too")
	accept(app.choice_buttons.window_mode.full)
	check(FullScreen.on(window) and Settings.new(settings.storage_path).values.window_mode == "full", "« Plein écran »: at once, and kept")
	accept(app.switch_screen_button)
	app._choose("shadows", "near")
	check(not FullScreen.on(window) and Settings.new(settings.storage_path).values.window_mode == "full" and app.choice_buttons.window_mode.full.button_pressed, "« Basculer » the other way: a window, another setting saved, still « Plein écran » in the file")
	# Fermé, rouvert : un autre programme, qui lit le même fichier.
	var again: Node = FullScreen.new()
	again.window = window
	again.screens = maker.screens
	again.use(Settings.new(settings.storage_path))
	check(FullScreen.on(window), "the game closed and opened again: the setting")
	again._show(false)
	again.free()
	FullScreen.current = maker
	accept(app.choice_buttons.window_mode.full)
	accept(app.choice_buttons.window_mode.window)
	check(not FullScreen.on(window) and Settings.new(settings.storage_path).values.window_mode == "window", "« Fenêtre »: kept too")
	# Contrôles : F11 n'est jamais prise par une action.
	app.show_settings_section("controls")
	app.start_control_capture("jump")
	var jump: Dictionary = settings.controls.jump.duplicate(true)
	await press()
	check(not FullScreen.on(window) and app.capturing_action == "jump" and settings.controls.jump == jump and app.settings_message.text.contains("F11"), "choosing a key: F11 is refused, and said")
	app._cancel_control_capture("")
	# En partie, puis dans la pause et le carnet.
	app.open_world(app.catalog.create_world("Écran", "8").id)
	for index in range(5):
		await process_frame
	await press()
	check(app.page == "playing" and FullScreen.on(window), "F11 while playing")
	app.active_world.open_notebook()
	await press()
	check(app.active_world.notebook_open and not FullScreen.on(window), "with the notebook open, which stays")
	app.active_world.close_notebook()
	app.pause_game()
	await press()
	check(app.page == "pause" and FullScreen.on(window), "in the pause")
	await press()
	await _check_escape(app, maker)
	check(FullScreen.offered() and app.video_pages(true).keys()[0] == "Écran" and app.video_pages(false).keys()[0] == "Qualité" and app.video_pages(false).size() == app.video_pages(true).size() - 1, "its own page, the first; the whole page is missing on the Web")
	app.queue_free()
	await process_frame

func _check_escape(app: Control, maker: Node) -> void:
	spy = Spy.new()
	spy.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(spy)
	await process_frame
	var world: Node = app.active_world
	app.resume_game()
	await process_frame
	# En fenêtre : tout de suite, jamais retenu.
	key(KEY_ESCAPE, true)
	check(app.page == "pause" and spy.got == ["down"], "in a window: Escape acts at once")
	key(KEY_ESCAPE, true, true)
	now += 5000
	await process_frame
	key(KEY_ESCAPE, false)
	check(app.page == "pause" and spy.got == ["down", "echo", "up"] and app.settings.values.window_mode == "window", "held in a window: nothing more")
	await escape(50)
	check(app.page == "playing", "and back to the game")
	# En partie.
	whole(app)
	spy.got.clear()
	key(KEY_ESCAPE, true)
	await process_frame
	check(app.page == "playing" and spy.got.is_empty(), "whole screen: nothing yet while it is pressed")
	key(KEY_ESCAPE, false)
	await process_frame
	check(app.page == "pause" and spy.got == ["down", "up"] and FullScreen.on(window), "short: the pause, once")
	await escape(999, 5)
	check(app.page == "playing" and spy.got == ["down", "up", "down", "up"] and FullScreen.on(window), "just before one second, repeated: still short, back to the game")
	spy.got.clear()
	var mouse := Input.mouse_mode
	key(KEY_ESCAPE, true)
	now += 1000
	await process_frame
	await process_frame
	check(not FullScreen.on(window), "one second: a window, before it is released")
	key(KEY_ESCAPE, true, true)
	await process_frame
	key(KEY_ESCAPE, false)
	await process_frame
	check(app.page == "playing" and not world.menu_open and not paused and spy.got.is_empty() and Input.mouse_mode == mouse, "the game goes on, nothing else heard it")
	await escape(50)
	check(app.page == "pause" and spy.got == ["down", "up"], "the next Escape is a normal one")
	# Dans la pause (le jeu arrêté).
	whole(app)
	paused = true
	await escape(1001)
	check(app.page == "pause" and not FullScreen.on(window), "held in the pause: it stays")
	app.resume_game()
	# Carnet, carte.
	for screen: Array in [["open_notebook", "notebook_open"], ["toggle_map", "map_open"]]:
		whole(app)
		world.call(screen[0])
		await process_frame
		await escape(1200)
		check(world.get(screen[1]) and app.page == "playing" and not FullScreen.on(window), screen[1] + ": held, it stays open")
		whole(app)
		await escape(80)
		check(not world.get(screen[1]) and app.page == "playing" and FullScreen.on(window), screen[1] + ": short, it closes")
	# À bout de forces, et pendant un chargement : Échap n'y fait rien, tenu il sort.
	world.death_open = true
	await escape(80)
	check(app.page == "playing" and FullScreen.on(window), "out of strength: short, nothing")
	await escape(1200)
	check(app.page == "playing" and world.death_open and not FullScreen.on(window), "held: a window")
	world.death_open = false
	whole(app)
	app.page = "loading"
	await escape(80)
	check(app.page == "loading" and FullScreen.on(window), "loading: short, nothing")
	await escape(1200)
	check(app.page == "loading" and not FullScreen.on(window), "loading, held: a window")
	app.page = "playing"
	# L'appui oublié : F11, ou une autre fenêtre devant.
	whole(app)
	spy.got.clear()
	key(KEY_ESCAPE, true)
	await press()
	check(not FullScreen.on(window), "F11 while Escape is held: a window")
	now += 3000
	await process_frame
	key(KEY_ESCAPE, false)
	await process_frame
	check(spy.got.is_empty() and app.page == "playing" and not FullScreen.on(window), "that Escape is forgotten")
	whole(app)
	key(KEY_ESCAPE, true)
	maker.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	now += 3000
	await process_frame
	await process_frame
	check(FullScreen.on(window) and spy.got.is_empty() and app.page == "playing", "another window in front: forgotten too, wherever it is released")
	await escape(50)
	check(app.page == "pause" and spy.got == ["down", "up"], "nothing stays stuck")
	# Choix d'une touche, champ de texte.
	app.open_pause_settings()
	app.show_settings_section("controls")
	app.start_control_capture("jump")
	await escape(1200)
	check(app.capturing_action == "jump" and not FullScreen.on(window), "choosing a key: held, a window, still choosing")
	whole(app)
	await escape(80)
	check(app.capturing_action.is_empty() and app.page == "settings" and FullScreen.on(window), "short: the choice is cancelled, only that")
	var field := LineEdit.new()
	app.menu_root.add_child(field)
	field.grab_focus()
	await escape(1200)
	check(app.settings_entered == "controls" and field.has_focus() and not FullScreen.on(window), "in a text field: held, a window, still writing")
	whole(app)
	await escape(80)
	check(app.settings_entered.is_empty() and app.page == "settings" and FullScreen.on(window), "short: as before, one step back")
	field.free()
	# À l'accueil : un appui court suffit ; jamais « Retour » et la fenêtre du même appui.
	app.return_to_worlds()
	app.show_page("home")
	app.show_page("settings")
	await escape(500, 5)
	check(app.page == "home" and FullScreen.on(window), "from the settings: only back home")
	await escape(80)
	check(app.page == "home" and not FullScreen.on(window) and app.settings.values.window_mode == "window", "at home, short: a window")
	await escape(80)
	await escape(1500, 3)
	check(app.page == "home" and not FullScreen.on(window) and app.settings.values.window_mode == "window", "at home in a window: nothing")
	whole(app)
	app.go_under_start()
	await escape(80)
	check(FullScreen.on(window), "under the start screen: a short one is not for the menus")
	await escape(1200)
	check(not FullScreen.on(window), "held: a window")
	app.leave_start("home")
	spy.free()
	await _check_worlds(app)

func load_world(app: Control, id: String) -> void:
	app.open_world_loading(id)
	for index in range(20000):
		if app.page == "playing":
			return
		await process_frame
	check(false, "the world opens")

# Le réglage reprend en rouvrant un monde, jamais au milieu d'une partie.
func _check_worlds(app: Control) -> void:
	var id: String = app.catalog.worlds[0].id
	check(not FullScreen.on(window) and unsaved(app.settings), "(« Fenêtre », in a window)")
	await press()
	await load_world(app, id)
	check(FullScreen.on(window), "switched at home: it holds when a world opens")
	app.pause_game()
	app.open_pause_settings()
	app.close_settings()
	app.resume_game()
	check(FullScreen.on(window), "the pause and its settings put nothing back")
	app.return_to_worlds()
	check(FullScreen.on(window), "back to the worlds: not yet")
	await load_world(app, id)
	check(not FullScreen.on(window), "a world opened again: the setting")
	await press()
	app.return_to_worlds()
	await load_world(app, id)
	check(not FullScreen.on(window) and unsaved(app.settings), "switched while playing, then the worlds: the setting again")
	await press()
	app.return_to_worlds()
	await press()
	await press()
	await load_world(app, id)
	check(FullScreen.on(window), "switched again in the menus: that one holds")
	app.return_to_worlds()
	FullScreen.current.apply()

func _check_window(settings: RefCounted, maker: Node, before: Rect2i) -> void:
	check(Rect2i(window.position, window.size) == before, "back in the window")
	window.mode = Window.MODE_MAXIMIZED
	maker.toggle()
	check(FullScreen.on(window), "from a maximized window")
	# finish_first.gd : réduite pendant qu'un travail finit, puis remise.
	var kept := window.mode
	window.mode = Window.MODE_MINIMIZED
	maker._come_back()
	check(window.mode == Window.MODE_MINIMIZED, "reduced: it stays so")
	window.mode = kept
	check(FullScreen.on(window), "put back: the whole screen")
	window.mode = Window.MODE_WINDOWED
	maker._come_back()
	check(FullScreen.on(window), "put back in a window: the whole screen again")
	maker.toggle()
	check(window.mode == Window.MODE_MAXIMIZED, "leaving it: maximized again")
	window.mode = Window.MODE_WINDOWED
	place(before)
	# L'écran où elle était n'est plus là : sa taille seulement.
	maker.toggle()
	maker.screens = func() -> Array: return [Rect2i(5000, 0, 1280, 720)]
	window.position = Vector2i(7, 7)
	maker.toggle()
	check(window.size == before.size and window.position != before.position, "its screen is gone: not put back out of sight")
	# Le réglage est lu : tout l'écran dès l'ouverture ; une autre instance a le sien.
	settings.values.window_mode = "full"
	settings.save_values()
	FullScreen.follow(Settings.new(settings.storage_path))
	check(FullScreen.on(window), "opened again: the whole screen at once")
	FullScreen.follow(Settings.new(folder.path_join("autre.json")))
	check(not FullScreen.on(window), "another instance, in a window")
