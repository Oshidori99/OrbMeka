extends SceneTree
# 0.1.4 (#507) : la fenêtre du jeu se rouvre comme on l'a laissée. Une fausse fenêtre dans celle de l'essai, et des écrans inventés : jamais la vraie fenêtre du joueur.
const Settings = preload("res://scripts/menus/user_settings.gd")
const FullScreen = preload("res://scripts/menus/full_screen.gd")
const Place = preload("res://scripts/menus/window_place.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Essais = preload("res://tools/essais.gd")
const LEAST := Vector2i(800, 450)
const BAR := 31
# Le principal, un plus petit à sa droite, un grand à gauche (coordonnées négatives, 150 %).
const MAIN := Rect2i(0, 0, 1920, 1040)
const RIGHT := Rect2i(1920, 200, 1366, 728)
const LEFT := Rect2i(-2560, -300, 2560, 1400)
var checks := 0
var failures := 0
var folder := ""
var file := ""
var window: Window
var screens := [MAIN, RIGHT, LEFT]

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
	folder = Essais.du_test("fenetre_place")
	file = folder.path_join("reglages.json")
	_check_places()
	_check_damaged()
	root.gui_embed_subwindows = true
	window = Window.new()
	window.unfocusable = true
	root.add_child(window)
	await _check_life()
	await _check_whole()
	await _check_never()
	_check_first()
	window.free()
	print("RESULT: %d window place checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# --- Où la remettre ---

func put(rect: Rect2i, screen: Rect2i, all: Array, whole := false) -> Rect2i:
	return Place.placed({"rect": rect, "large": whole, "screen": screen}, all, BAR, LEAST, whole)

func inside(rect: Rect2i, screen: Rect2i) -> bool:
	return screen.encloses(rect.grow_side(SIDE_TOP, BAR))

func centred(rect: Rect2i, screen: Rect2i) -> bool:
	var whole := rect.grow_side(SIDE_TOP, BAR)
	return ((whole.position - screen.position) - (screen.end - whole.end)).abs() <= Vector2i.ONE

func _check_places() -> void:
	var all := [MAIN, RIGHT, LEFT]
	for each: Array in [["the main screen", Rect2i(120, 90, 1000, 600), MAIN], ["the right one", Rect2i(2000, 300, 900, 500), RIGHT], ["the left one, negative", Rect2i(-2400, -200, 1600, 900), LEFT],
			["the top left corner", Rect2i(0, BAR, 900, 500), MAIN], ["half a screen, side by side with another program", Rect2i(0, BAR, 960, 1040 - BAR), MAIN]]:
		check(put(each[1], each[2], all) == each[1], "%s: the same place, the same size" % each[0])
		check(put(each[1], Rect2i(), all) == each[1], "%s, screen not written down: the same" % each[0])
	var aside := Rect2i(1500, 700, 1000, 600)
	check(put(aside, MAIN, [MAIN]) == aside, "partly out of the screen, as the player left it: kept")
	var both := Rect2i(1500, 300, 900, 500)
	check(put(both, MAIN, all) == both, "over two screens: kept")
	# L'écran n'est plus branché.
	for each: Array in [["right", Rect2i(2000, 300, 900, 500), RIGHT], ["left", Rect2i(-2400, -200, 1600, 900), LEFT], ["gone, a small part on the main one", Rect2i(-1500, 100, 1600, 900), LEFT]]:
		var now := put(each[1], each[2], [MAIN])
		check(now.size == each[1].size and centred(now, MAIN) and inside(now, MAIN), "%s screen unplugged: the middle of the main one, same size %s" % [each[0], now])
	var other := put(Rect2i(2000, 300, 900, 500), RIGHT, [LEFT, MAIN])
	check(centred(other, LEFT), "the main screen is the first of the list, wherever it is %s" % other)
	check(inside(put(Rect2i(-2500, -200, 2400, 1300), LEFT, [MAIN]), MAIN), "larger than the main screen: made smaller, and all inside")
	# L'écran a changé (définition, barre des tâches, échelle).
	var small := Rect2i(0, 0, 1280, 680)
	for rect: Rect2i in [Rect2i(900, 400, 1000, 600), Rect2i(100, 100, 1800, 900), Rect2i(1000, 1000, 800, 450)]:
		var now := put(rect, MAIN, [small])
		check(inside(now, small) and now.size == rect.size.min(small.size - Vector2i(0, BAR)), "a smaller screen now: all inside it %s" % now)
	check(put(Rect2i(100, 100, 1000, 600), MAIN, [Rect2i(0, 0, 2560, 1400)]) == Rect2i(100, 100, 1000, 600), "a larger screen now: nothing to change")
	# La barre de titre toujours à portée.
	for rect: Rect2i in [Rect2i(100, 10, 900, 500), Rect2i(100, -400, 900, 500), Rect2i(1850, 100, 900, 500), Rect2i(-850, 100, 900, 500), Rect2i(100, 1060, 900, 500), Rect2i(9000, 9000, 900, 500)]:
		var now := put(rect, MAIN, [MAIN])
		check(inside(now, MAIN) and now.size == rect.size, "its title bar out of reach %s: brought back %s" % [rect, now])
	check(inside(put(Rect2i(1850, 100, 900, 500), Rect2i(), [MAIN]), MAIN), "the same, screen not written down")
	# Agrandie, ou en plein écran : Windows prend l'écran où elle est surtout.
	var hers := put(Rect2i(120, 90, 1000, 600), RIGHT, all, true)
	check(inside(hers, RIGHT), "maximized on the right screen, its small size was on another: it opens on the right one %s" % hers)
	check(put(Rect2i(120, 90, 1000, 600), MAIN, all, true) == Rect2i(120, 90, 1000, 600), "maximized where its small size was: that size is kept")
	# Un écran plus petit que la plus petite fenêtre : sa barre de titre au moins.
	var tiny := put(Rect2i(300, 300, 1000, 600), MAIN, [Rect2i(0, 0, 640, 400)])
	check(tiny.size == LEAST and tiny.position == Vector2i(0, BAR), "a tiny screen: the smallest size, its title bar in sight %s" % tiny)
	check(put(Rect2i(1, 2, 900, 500), MAIN, []) == Rect2i(1, 2, 900, 500), "no screen at all: no error")

func note(rect: Rect2i, large := false, screen := MAIN) -> Dictionary:
	return {"x": rect.position.x, "y": rect.position.y, "largeur": rect.size.x, "hauteur": rect.size.y, "agrandie": large, "ecran": [screen.position.x, screen.position.y, screen.size.x, screen.size.y]}

# Un fichier abîmé, ou changé à la main : comme si elle n'avait jamais été notée, sans erreur.
func _check_damaged() -> void:
	var good := note(Rect2i(120, 90, 1000, 600), true)
	check(Place.clean(good) == {"rect": Rect2i(120, 90, 1000, 600), "large": true, "screen": MAIN} and Place.clean(JSON.parse_string(JSON.stringify(good))) == Place.clean(good), "read back from its file")
	for wrong: Variant in [null, [], "non", 3, {}, {"x": 1}]:
		check(Place.clean(wrong).is_empty(), "nothing there: %s" % [wrong])
	for key: String in ["x", "y", "largeur", "hauteur"]:
		for wrong: Variant in [null, "12", true, [], {}, 1e300, -1e300, INF, NAN]:
			check(Place.clean(good.merged({key: wrong}, true)).is_empty(), "damaged %s: %s" % [key, wrong])
	for key: String in ["largeur", "hauteur"]:
		for wrong: Variant in [0, -500, 0.4]:
			check(Place.clean(good.merged({key: wrong}, true)).is_empty(), "no size, %s: %s" % [key, wrong])
	for wrong: Variant in [null, "oui", 1, []]:
		check(Place.clean(good.merged({"agrandie": wrong}, true)).large == false, "maximized? %s: no" % [wrong])
	for wrong: Variant in [null, 1, "0", [], [0, 0, 5], [0, 0, "a", 4], [0, 0, 0, 0], [0, 0, INF, 5]]:
		check(Place.clean(good.merged({"ecran": wrong}, true)).screen == Rect2i(), "damaged screen: %s" % [wrong])

# --- Une vie : ouvrir, bouger, fermer, rouvrir ---

func menus() -> String:
	return Settings.new(file).menus_path()

func written() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(menus())) if FileAccess.file_exists(menus()) else {}

func start_window() -> void:
	window.mode = Window.MODE_WINDOWED
	window.min_size = LEAST
	window.size = Vector2i(1280, 720)
	window.position = Vector2i(320, 176)

# Le jeu s'ouvre : comme au vrai départ, les réglages d'abord, puis il entre dans l'arbre.
func opened(wait := 0.05) -> Node:
	start_window()
	var made: Node = FullScreen.new()
	made.window = window
	made.screens = func() -> Array: return screens
	FullScreen.current = made
	made.use(Settings.new(file))
	root.add_child(made)
	made._later.wait_time = wait
	return made

func closed(made: Node) -> void:
	made.free()

func at() -> Rect2i:
	return Rect2i(window.position, window.size)

func moved(made: Node, rect: Rect2i) -> void:
	window.size = rect.size
	window.position = rect.position
	made.notification(Node.NOTIFICATION_WM_POSITION_CHANGED)

func pause(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout

func _check_life() -> void:
	screens = [MAIN, RIGHT, LEFT]
	var made := opened()
	check(at() == Rect2i(320, 176, 1280, 720), "never written down: as the engine opens it")
	await pause(0.2)
	closed(made)
	check(not FileAccess.file_exists(menus()), "opened and closed, not moved: nothing written")
	made = opened()
	var there := Rect2i(400, 200, 1000, 600)
	moved(made, there)
	check(written().is_empty(), "moving: nothing written yet")
	await pause(0.3)
	check(Place.clean(written().get("fenetre")) == Place.clean(note(there)), "at rest: written once, even if the program is killed later %s" % [written()])
	# Un déplacement : cent mouvements, une seule écriture.
	var before := FileAccess.get_modified_time(menus())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(menus()))
	made._later.wait_time = 0.5
	for step in range(100):
		moved(made, Rect2i(400 + step, 200, 1000, 600))
		if step % 20 == 0:
			await process_frame
	check(before > 0 and not FileAccess.file_exists(menus()), "a hundred moves: no writing on the way")
	closed(made)
	check(Place.clean(written().fenetre).rect == Rect2i(499, 200, 1000, 600), "closed just after: written on closing")
	made = opened()
	check(at() == Rect2i(499, 200, 1000, 600), "opened again: the same place and size, before the first image")
	# Ce fichier garde le reste.
	var settings := Settings.new(file)
	settings.set_menu_folded(["a", "b"])
	made.use(settings)
	moved(made, Rect2i(500, 210, 1000, 600))
	closed(made)
	check(written().folded == ["a", "b"] and Place.clean(written().fenetre).rect == Rect2i(500, 210, 1000, 600), "the rest of the file stays")
	# Agrandie.
	made = opened()
	window.mode = Window.MODE_MAXIMIZED
	made._note_place()
	closed(made)
	check(written().fenetre.agrandie == true and Place.clean(written().fenetre).rect == Rect2i(500, 210, 1000, 600), "maximized: said, with the size it had before")
	made = opened()
	check(window.mode == Window.MODE_MAXIMIZED and made._rect == Rect2i(500, 210, 1000, 600), "opened again: maximized")
	# Réduite, puis fermée depuis la barre des tâches, ou par leaving.gd.
	window.mode = Window.MODE_MINIMIZED
	made._note_place()
	closed(made)
	check(written().fenetre.agrandie == true and Place.clean(written().fenetre).rect == Rect2i(500, 210, 1000, 600), "minimized while closing: what it was before")
	made = opened()
	window.mode = Window.MODE_WINDOWED
	moved(made, Rect2i(500, 210, 1000, 600))
	closed(made)
	check(written().fenetre.agrandie == false, "no longer maximized: said too")
	# Un écran débranché un jour, sans toucher à la fenêtre : sa place d'avant n'est pas oubliée.
	made = opened()
	moved(made, Rect2i(2000, 300, 900, 500))
	closed(made)
	check(Place.clean(written().fenetre).screen == RIGHT, "on the right screen")
	screens = [MAIN]
	made = opened()
	check(centred(at(), MAIN) or MAIN.encloses(at()), "that screen unplugged: on the main one %s" % at())
	await pause(0.2)
	closed(made)
	screens = [MAIN, RIGHT, LEFT]
	made = opened()
	check(at() == Rect2i(2000, 300, 900, 500), "plugged again: back there")
	# Un fichier abîmé.
	closed(made)
	for wrong: Variant in ["{", '{"fenetre": {"x": 1e300, "y": null, "largeur": "a", "hauteur": []}}', '{"fenetre": 5}', ""]:
		var out := FileAccess.open(menus(), FileAccess.WRITE)
		out.store_string(wrong)
		out.close()
		made = opened()
		check(at() == Rect2i(320, 176, 1280, 720), "damaged file (%s): as the engine opens it" % wrong)
		closed(made)

func set_whole(whole: bool) -> void:
	var settings := Settings.new(file)
	settings.values.window_mode = "full" if whole else "window"
	settings.save_values()

# Avec le réglage « Plein écran », F11 et les visites.
func _check_whole() -> void:
	screens = [MAIN, RIGHT, LEFT]
	DirAccess.remove_absolute(ProjectSettings.globalize_path(menus()))
	var there := Rect2i(2000, 300, 900, 500)
	var made := opened()
	moved(made, there)
	made.toggle()
	check(FullScreen.on(window), "(F11)")
	closed(made)
	made = opened()
	check(not FullScreen.on(window) and at() == there, "closed in the whole screen with F11, setting « Fenêtre »: a window, where it was")
	closed(made)
	set_whole(true)
	made = opened()
	check(FullScreen.on(window) and window.position == there.position, "setting « Plein écran »: the whole screen, on the screen where it was")
	made.toggle()
	check(not FullScreen.on(window) and at() == there, "F11: its window as before")
	made.toggle()
	closed(made)
	made = opened()
	made.toggle()
	window.mode = Window.MODE_MAXIMIZED
	made.toggle()
	closed(made)
	check(written().fenetre.agrandie == true, "maximized before F11: said")
	made = opened()
	check(FullScreen.on(window), "the whole screen again")
	made.toggle()
	check(window.mode == Window.MODE_MAXIMIZED, "F11: maximized as before")
	# Son écran débranché pendant le plein écran.
	window.mode = Window.MODE_WINDOWED
	moved(made, there)
	made.toggle()
	screens = [MAIN]
	made.toggle()
	check(MAIN.encloses(at()) and window.size == there.size, "its screen unplugged meanwhile: on the main one %s" % at())
	closed(made)
	set_whole(false)
	# En visite dans une autre instance (#451) : rien n'y est noté.
	screens = [MAIN, RIGHT, LEFT]
	made = opened()
	var hers := Settings.new(folder.path_join("autre.json"))
	made.use(hers)
	moved(made, Rect2i(100, 100, 900, 500))
	await pause(0.2)
	check(not FileAccess.file_exists(hers.menus_path()) and at() == Rect2i(100, 100, 900, 500), "visiting another instance: nothing written there, and the window does not jump")
	made.use(Settings.new(file))
	closed(made)
	check(Place.clean(written().fenetre).rect == Rect2i(100, 100, 900, 500), "back home: written at home")

func _check_never() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(menus()))
	check(not FullScreen.works(), "never from a trial")
	# Ouverte exprès hors des écrans (captures).
	screens = [Rect2i(5000, 5000, 1920, 1080)]
	var made := opened()
	moved(made, Rect2i(5100, 5100, 900, 500))
	closed(made)
	check(not FileAccess.file_exists(menus()), "opened on purpose out of the screens: never written")
	# Une question est à l'écran avant de lire les réglages : rien ne s'écrit.
	screens = [MAIN]
	Instances.waiting = true
	made = opened()
	moved(made, Rect2i(100, 100, 900, 500))
	await pause(0.2)
	check(not FileAccess.file_exists(menus()), "a question first: nothing written")
	Instances.waiting = false
	made.use(Settings.new(file))
	moved(made, Rect2i(140, 100, 900, 500))
	closed(made)
	check(Place.clean(written().get("fenetre")).get("rect") == Rect2i(140, 100, 900, 500), "answered: as usual")
	# La même question, avec « Plein écran » : la fenêtre d'avant revient avec F11.
	Instances.waiting = true
	set_whole(true)
	made = opened()
	check(FullScreen.on(window), "a question, with « Plein écran »: the whole screen")
	Instances.waiting = false
	made.use(Settings.new(file))
	check(FullScreen.on(window), "answered: still the whole screen")
	made.toggle()
	check(at() == Rect2i(140, 100, 900, 500), "F11: the window written down")
	closed(made)
	set_whole(false)
	# Le fichier est tenu par un autre programme : rien n'est perdu, écrit la fois d'après.
	made = opened()
	var held := FileAccess.open(menus(), FileAccess.READ)
	moved(made, Rect2i(200, 100, 900, 500))
	await pause(0.3)
	held = null
	closed(made)
	check(Place.clean(written().fenetre).rect == Rect2i(200, 100, 900, 500), "its file held for a while: written on closing")

# --- Avant tout le reste : first_window.gd ---

func put_file(path: String, words: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var out := FileAccess.open(path, FileAccess.WRITE)
	out.store_string(words)
	out.close()

func tree_of(path: String) -> Dictionary:
	var result := {}
	for name in DirAccess.get_files_at(path):
		result[path.path_join(name)] = FileAccess.get_md5(path.path_join(name))
	for name in DirAccess.get_directories_at(path):
		result.merge(tree_of(path.path_join(name)))
	return result

func early(place: String, all := [MAIN, RIGHT, LEFT]) -> void:
	start_window()
	window.min_size = Vector2i.ZERO
	Place.early(window, place, all)

func _check_first() -> void:
	var data := ProjectSettings.globalize_path(folder.path_join("premier"))
	var user := data.path_join("OrbMeka")
	var instances := data.path_join("OrbMeka-bureau/instances")
	var elsewhere := "C:/Program Files/OrbMeka/OrbMeka.exe"
	# Où sont les réglages : jamais ceux du dossier OrbMeka quand on est dans une instance.
	check(Place.settings_folder(user, elsewhere, "") == "", "nothing on this PC yet: not known")
	put_file(instances.path_join("derniere-instance-ouverte.json"), JSON.stringify({"choisie": "Famille/Été", "vue": "0.1.4"}))
	check(Place.settings_folder(user, elsewhere, "") == instances.path_join("Famille/Été/parametres"), "opened alone: the last chosen instance, in its sub-folder")
	check(Place.settings_folder(user, instances.path_join("Aventure/launcher/versions/0.1.4/OrbMeka.exe").replace("/", "\\"), "") == instances.path_join("Aventure/parametres"), "opened from the folder of an instance: that one")
	var link := user.path_join("launcher/liens/27245ce7/Godot/app_userdata/OrbMeka")
	check(Place.settings_folder(link, elsewhere, instances.path_join("Aventure")) == link.path_join("parametres"), "launched by OrbMeka Bureau: the data it was given")
	for wrong: String in ["", "{", "[]", "5", '{"choisie": 5}', '{"choisie": ""}', '{"choisie": "../../OrbMeka"}', '{"choisie": "C:/Windows"}', '{"choisie": null}', "{}"]:
		put_file(instances.path_join("derniere-instance-ouverte.json"), wrong)
		check(Place.settings_folder(user, elsewhere, "") == "", "damaged choice (%s): not known" % wrong)
	# La fenêtre.
	var place := instances.path_join("Aventure/parametres")
	var there := Rect2i(2000, 300, 900, 500)
	var as_opened := Rect2i(320, 176, 1280, 720)
	early("")
	check(at() == as_opened and window.min_size == Vector2i.ZERO, "not known: as the engine opens it")
	early(place)
	check(at() == as_opened and window.mode == Window.MODE_WINDOWED, "no settings yet: the same")
	put_file(place.path_join("menus/menus.json"), JSON.stringify({"fenetre": note(there, false, RIGHT), "plus_tard": [1, 2]}))
	var before := tree_of(data)
	early(place)
	check(at() == there and window.mode == Window.MODE_WINDOWED and window.min_size == LEAST, "written down: there at once")
	early(place, [MAIN])
	check(centred(at(), MAIN), "its screen unplugged: the middle of the main one")
	early(place, [Rect2i(5000, 5000, 1920, 1080)])
	check(at() == as_opened, "opened on purpose out of the screens: not touched")
	put_file(place.path_join("video/affichage-et-qualite.json"), JSON.stringify({"window_mode": "full"}))
	early(place)
	check(FullScreen.on(window) and window.position == there.position, "« Plein écran »: at once, on its screen")
	put_file(place.path_join("video/affichage-et-qualite.json"), JSON.stringify({"window_mode": "autre", "nouveau": {"a": 1}}))
	early(place)
	check(not FullScreen.on(window) and at() == there, "a mode it does not know: a window")
	put_file(place.path_join("menus/menus.json"), JSON.stringify({"fenetre": note(there, true, RIGHT)}))
	early(place)
	check(window.mode == Window.MODE_MAXIMIZED, "maximized: at once")
	for wrong: String in ["", "{", "[]", '{"fenetre": 3}', '{"fenetre": {"x": 1}}', "\u0000\u0001"]:
		put_file(place.path_join("menus/menus.json"), wrong)
		put_file(place.path_join("video/affichage-et-qualite.json"), wrong)
		var now := tree_of(data)
		early(place)
		check(at() == as_opened and window.mode == Window.MODE_WINDOWED and tree_of(data) == now, "damaged (%s): as the engine opens it, nothing written" % wrong.c_escape())
	check(tree_of(data).keys().size() == before.size() + 1, "it only reads: no file more")
	# Puis full_screen.gd, avec les vrais réglages : ce qui est déjà bien ne bouge pas, ce qui a été mal deviné est repris.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(menus()))
	var settings := Settings.new(file)
	settings.set_window_place(note(there, true, RIGHT))
	for guess: Array in [["maximized, rightly", true, false], ["a window, wrongly", false, false], ["the whole screen, wrongly", false, true]]:
		start_window()
		Place.put(window, Rect2i(100, 100, 900, 500) if guess[0].ends_with("wrongly") else there, guess[1], guess[2])
		var made := next_after_first()
		check(window.mode == Window.MODE_MAXIMIZED and made._rect == there and not made._full, "guessed %s: maximized, as written down" % guess[0])
		window.mode = Window.MODE_WINDOWED
		made.free()
	settings.set_window_place({})
	start_window()
	Place.put(window, Rect2i(), false, true)
	var last := next_after_first()
	check(not FullScreen.on(window) and not last._full, "guessed the whole screen, nothing written down and « Fenêtre »: a window")
	last.free()
	set_whole(true)
	start_window()
	Place.put(window, Rect2i(), false, true)
	last = next_after_first()
	check(FullScreen.on(window) and last._full, "guessed the whole screen, rightly: it stays")
	last.toggle()
	check(not FullScreen.on(window), "and F11 gives a window")
	last.free()
	set_whole(false)

func next_after_first() -> Node:
	var made: Node = FullScreen.new()
	made.window = window
	made.screens = func() -> Array: return [MAIN, RIGHT, LEFT]
	made.use(Settings.new(file))
	root.add_child(made)
	return made
