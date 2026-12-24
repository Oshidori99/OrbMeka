extends SceneTree
# 0.1.1.3 (#139, #286, #287, #288) : le clavier : disposition automatique ou choisie, « Adapter mes touches », anciens
# controles.json, reconnaissance dans un navigateur, test guidé, rapport, touches tenues, Échap.
# Sans fenêtre, le système ne donne pas le clavier : KeyboardLayout.pretended et on_web le remplacent.
const Settings = preload("res://scripts/menus/user_settings.gd")
const Controls = preload("res://scripts/menus/controls.gd")
const KeyboardLayout = Controls.KeyboardLayout
const KeyboardCheck = preload("res://scripts/menus/keyboard_check.gd")
const Essais = preload("res://tools/essais.gd")
var checks := 0
var failures := 0
var folder := ""
var files := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func new_path() -> String:
	files += 1
	return folder.path_join("reglages%d.json" % files)

# Un appui : la place, et la lettre produite.
func key(place: int, letter := "", pressed := true) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = place
	event.keycode = letter.to_upper().unicode_at(0) if not letter.is_empty() else place
	event.unicode = letter.unicode_at(0) if not letter.is_empty() else 0
	event.pressed = pressed
	return event

func tap(place: int, letter := "") -> void:
	root.push_input(key(place, letter))
	root.push_input(key(place, letter, false))

func browser(on: bool) -> void:
	KeyboardLayout.on_web = on
	KeyboardLayout.pretended = ""
	KeyboardLayout.choice = KeyboardLayout.AUTO
	KeyboardLayout.recognised = ""
	KeyboardLayout.browser_answer = ""
	KeyboardLayout.by_press = false
	KeyboardLayout._possible = KeyboardLayout.NAMES.keys()

func place(settings: Settings, action: String) -> int:
	return settings.controls[action].options[0].steps[-1][-1].key

func levels(lines: Array, text: String) -> Array:
	return lines.filter(func(line: Dictionary) -> bool: return line.text.contains(text)).map(func(line: Dictionary) -> String: return line.level)

func _run() -> void:
	folder = Essais.dossier("clavier-test-%d" % OS.get_process_id())
	browser(false)
	_layouts()
	_adapt()
	_old_files()
	_browsers()
	_guided()
	_report()
	await _pages()
	browser(false)
	Essais.effacer(folder.get_file())
	print("RESULT: %d keyboard checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

# --- Disposition (#139) ---

func _layouts() -> void:
	# Y, Z, A, Q, W et M : place attendue sur chaque clavier.
	for data: Array in [["qwerty", KEY_Y, KEY_Z, KEY_A, KEY_M], ["qwertz", KEY_Z, KEY_Y, KEY_A, KEY_M], ["azerty", KEY_Y, KEY_W, KEY_Q, KEY_SEMICOLON]]:
		for by_hand: bool in [true, false]:
			browser(false)
			KeyboardLayout.pretended = "" if by_hand else data[0]
			var settings := Settings.new(new_path())
			if by_hand:
				check(settings.set_keyboard(data[0]), "%s: saved" % data[0])
				settings.follow_keyboard()
			var name := "%s %s" % [data[0], "chosen" if by_hand else "automatic"]
			check(KeyboardLayout.used() == data[0] and [KEY_Y, KEY_Z, KEY_A, KEY_M].map(func(letter: int) -> int: return KeyboardLayout.place_of(letter)) == data.slice(1), name + ": place of Y, Z, A and M")
			check(place(settings, "crouch") == data[1] and place(settings, "map") == data[4], name + ": crouch on Y, map on O + M")
			check(Controls.label(settings.controls.crouch) == "Y" and Controls.label(settings.controls.map) == "O + M", name + ": same key names on every keyboard")
			check(settings.controls.move_forward == Controls.default_for("move_forward", "qwerty"), name + ": moves stay at their place")
	check(Controls.label(Settings.new(folder.path_join("reglages%d.json" % (files - 1))).controls.move_forward) == "Z" and KeyboardLayout.choice == "azerty", "choice kept in controles.json: forward shown as Z")
	# Choix à la main différent de l'ordinateur.
	browser(false)
	KeyboardLayout.pretended = "qwertz"
	check(not KeyboardLayout.differs() and KeyboardLayout.used() == "qwertz", "automatic: same keyboard as the computer")
	KeyboardLayout.choice = "azerty"
	check(KeyboardLayout.differs(), "chosen by hand: the difference is seen")
	KeyboardLayout.pretended = KeyboardLayout.OTHER
	KeyboardLayout.choice = KeyboardLayout.AUTO
	check(KeyboardLayout.used() == KeyboardLayout.OTHER and KeyboardLayout.place_of(KEY_Y) == KEY_Y, "another keyboard: as on a QWERTY")
	browser(false)
	check(KeyboardLayout.computer().is_empty() and not KeyboardLayout.differs(), "unknown keyboard: nothing invented")

# --- « Adapter mes touches » (#139) ---

func _adapt() -> void:
	# Aucune touche choisie : tout suit le clavier, sans bouton.
	browser(false)
	KeyboardLayout.pretended = "qwerty"
	var settings := Settings.new(new_path())
	KeyboardLayout.pretended = "qwertz"
	check(settings.follow_keyboard() and place(settings, "crouch") == KEY_Z and settings.misplaced_controls().is_empty(), "no chosen key: the keys follow the keyboard alone")
	# Une touche choisie : rien ne bouge seul ; le bouton remet les autres.
	settings.set_control("jump", {"key": KEY_J})
	settings.set_control("inventory", {"key": KEY_Y})
	check(settings.chosen_controls.has("jump") and settings.chosen_controls.has("inventory"), "keys chosen by the player remembered")
	KeyboardLayout.pretended = "azerty"
	var before: Dictionary = settings.controls.duplicate(true)
	check(not settings.follow_keyboard() and settings.controls == before, "with a chosen key: nothing moves alone")
	var misplaced := settings.misplaced_controls()
	check(misplaced.has("map") and not misplaced.has("jump") and not misplaced.has("inventory") and not misplaced.has("move_forward"), "misplaced: only keys by letter never chosen")
	check(not misplaced.has("crouch"), "a place already used by another action is left alone")
	settings.set_controls(misplaced, {}, false)
	check(place(settings, "map") == KEY_SEMICOLON and settings.controls.jump == before.jump and settings.controls.inventory == before.inventory, "adapted: chosen keys untouched")
	check(settings.misplaced_controls().is_empty(), "adapted: nothing left to adapt")
	var reread := Settings.new(settings.storage_path)
	check(reread.controls == settings.controls and reread.chosen_controls == settings.chosen_controls, "chosen keys read again from controles.json")
	# La place est la deuxième option d'une action choisie : laissée aussi.
	settings.set_control("inventory", {"options": [Controls.normalize({"key": KEY_K}).options[0], Controls.normalize({"key": KEY_Y}).options[0]]})
	var two: Dictionary = settings.controls.inventory.duplicate(true)
	settings.set_controls(settings.misplaced_controls(), {}, false)
	check(Controls.options(two).size() == 2 and settings.controls.inventory == two and not settings.misplaced_controls().has("crouch"), "adapted: second option of a chosen action untouched")
	# ↻ : l'action n'est plus choisie.
	settings.set_control("inventory", Controls.default_for("inventory"), false)
	check(not settings.chosen_controls.has("inventory") and settings.misplaced_controls().has("crouch"), "back to default: no longer chosen, crouch can move")
	# Choisir une touche retire la même à une autre action : c'est aussi un choix du joueur.
	settings.set_control("jump", Controls.default_for("throw"))
	check(settings.chosen_controls.has("throw") and not settings.misplaced_controls().has("throw"), "a key taken from another action never comes back alone")

# --- Fichiers d'avant 0.1.1.3 ---

func _old_file(layout: String, changes: Dictionary) -> Settings:
	var path := new_path()
	var data := {Controls.FILE_VERSION_KEY: 4}
	for action: String in Controls.ACTIONS:
		data[action] = changes.get(action, Controls.default_for(action, layout))
	var settings := Settings.new(path)
	DirAccess.make_dir_recursive_absolute(settings.controls_path().get_base_dir())
	var file := FileAccess.open(settings.controls_path(), FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	return Settings.new(path)

func _old_files() -> void:
	browser(false)
	KeyboardLayout.pretended = "qwertz"
	var same := _old_file("qwertz", {})
	check(same.chosen_controls.is_empty() and same.controls == Controls.defaults(), "old file, default keys: nothing chosen, nothing moved")
	var moved := _old_file("qwerty", {})
	check(moved.chosen_controls.is_empty() and moved.controls == Controls.defaults(), "old file of another keyboard: default keys follow")
	var mine := _old_file("qwerty", {"jump": {"key": KEY_J}, "crouch": {"key": KEY_K}})
	check(mine.chosen_controls.size() == 2 and mine.chosen_controls.has("jump") and mine.chosen_controls.has("crouch"), "old file: the two changed keys are the chosen ones")
	check(place(mine, "crouch") == KEY_K and not mine.misplaced_controls().has("crouch") and mine.misplaced_controls().has("crouch_lower"), "old file: chosen crouch never moved")
	KeyboardLayout.pretended = "azerty"
	var french := _old_file(KeyboardLayout.OLD_AZERTY, {})
	check(french.chosen_controls.is_empty() and place(french, "map") == KEY_SEMICOLON, "old AZERTY file: O + M finds its M")
	var broken := Settings.new(new_path())
	var file := FileAccess.open(broken.controls_path(), FileAccess.WRITE)
	file.store_string(JSON.stringify({Controls.FILE_VERSION_KEY: 5, Controls.KEYBOARD_KEY: 12, Controls.CHOSEN_KEY: ["jump", 4, "nothing"]}))
	file.close()
	broken = Settings.new(broken.storage_path)
	check(KeyboardLayout.choice == KeyboardLayout.AUTO and broken.chosen_controls == ["jump"], "odd values in controles.json: ignored")

# --- Navigateur (#139) ---

func _browsers() -> void:
	# La lettre Z suffit.
	for data: Array in [["qwertz", KEY_Y], ["qwerty", KEY_Z], ["azerty", KEY_W]]:
		browser(true)
		check(KeyboardLayout.learn(key(data[1], "z")) and KeyboardLayout.recognised == data[0] and KeyboardLayout.by_press, "browser: letter Z recognises " + data[0])
	browser(true)
	check(not KeyboardLayout.learn(key(KEY_E, "e")) and KeyboardLayout.recognised.is_empty(), "browser: E is the same everywhere, nothing concluded")
	KeyboardLayout.learn(key(KEY_A, "a"))
	check(KeyboardLayout.recognised.is_empty(), "browser: A in its QWERTY place, two keyboards left")
	# Touche morte (keycode D), saisie japonaise (P), Ctrl + Z : ni lettre, ni conclusion.
	var dead := key(KEY_Z)
	dead.keycode = KEY_D
	var with_ctrl := key(KEY_Y, "z")
	with_ctrl.ctrl_pressed = true
	check(not KeyboardLayout.learn(dead) and not KeyboardLayout.learn(with_ctrl) and KeyboardLayout.recognised.is_empty(), "browser: dead key and Ctrl teach nothing")
	KeyboardLayout.learn(key(KEY_Y, "Z"))
	check(KeyboardLayout.recognised == "qwertz", "browser: capital letters too")
	KeyboardLayout.learn(key(KEY_Q, "a"))
	check(KeyboardLayout.recognised == "azerty", "browser: another keyboard plugged in, one key is enough")
	# getLayoutMap() : un plus ; absente, refusée ou vide : rien ne casse.
	browser(true)
	for answer: String in ["", ",,,,", "undefined", "q,w,e"]:
		check(not KeyboardLayout.browser_said(answer) and KeyboardLayout.computer().is_empty() and KeyboardLayout.browser_answer == "no", "browser answer « %s »: still unknown" % answer)
	check(KeyboardLayout.browser_said("a,q,z,w,y") and KeyboardLayout.computer() == "azerty", "browser answer: AZERTY")
	KeyboardLayout.learn(key(KEY_Y, "z"))
	check(not KeyboardLayout.browser_said("a,q,z,w,y") and KeyboardLayout.computer() == "qwertz", "a real key press is surer than the browser")
	var settings := Settings.new(new_path())
	settings.save_keyboard()
	browser(true)
	Settings.new(settings.storage_path)
	check(KeyboardLayout.computer() == "qwertz", "browser: recognised keyboard kept for next time")
	# Le code envoyé au navigateur ne dépend d'aucun nom de navigateur.
	var code := FileAccess.get_file_as_string("res://scripts/menus/keyboard_layout.gd")
	check(not code.contains("userAgent") and not ["Chrome", "Firefox", "Safari", "Brave", "Edge"].any(func(name: String) -> bool: return code.contains(name)), "detection never reads the browser's name")

# --- Test guidé (#287, #288) ---

func _guided() -> void:
	browser(false)
	KeyboardLayout.pretended = "qwertz"
	var guided := KeyboardCheck.new(Controls.defaults())
	check(guided.steps.size() == 8 and guided.prompt() == "Avancer : appuyez sur W", "guided test: seven keys, then three together")
	guided.feed(key(KEY_G, "g"), 0)
	check(guided.current == 0 and guided.steps[0].got == ["G"], "another key: noted, still waiting")
	guided.feed(key(KEY_G, "g", false), 10)
	for step in range(7):
		var part: Dictionary = guided.wanted()[0]
		guided.feed(key(part.key), 100)
		guided.feed(key(part.key, "", false), 120)
	check(guided.current == 7 and guided.wanted().size() == 3, "each key answered")
	guided.feed(key(KEY_W, "w"), 200)
	guided.feed(key(KEY_CTRL), 210)
	check(guided.running() and guided.steps[7].most.size() == 2, "two keys out of three: not yet")
	guided.feed(key(KEY_SPACE, " "), 220)
	check(not guided.running() and guided.steps.all(func(step: Dictionary) -> bool: return step.state == "ok"), "three keys together: test finished")
	# Flèche ← : toujours active pour aller à gauche.
	guided = KeyboardCheck.new(Controls.defaults())
	guided.feed(key(KEY_W, "w"), 0)
	guided.feed(key(KEY_LEFT), 0)
	check(guided.current == 2, "the arrow key also answers")
	guided.skip_rest()
	check(not guided.running() and guided.steps[2].state == "skipped", "« Passer » ends the test")
	# Navigateur inconnu : d'abord la lettre Z ; Courir sur Ctrl : jamais Ctrl + W.
	browser(true)
	guided = KeyboardCheck.new(Controls.defaults())
	check(guided.prompt() == "Appuyez sur la lettre Z" and guided.wanted().is_empty(), "unknown browser keyboard: letter Z first")
	guided.feed(key(KEY_Y, "z"), 0)
	check(guided.current == 1, "letter Z, wherever it is")
	check(not guided.steps.any(func(step: Dictionary) -> bool: return step.actions.size() == 3), "browser with Run on Ctrl: Ctrl + W never asked")
	var web_controls := Controls.defaults()
	web_controls.sprint = Controls.normalize({"key": KEY_SHIFT})
	check(KeyboardCheck.new(web_controls).steps[-1].actions.size() == 3, "browser with Run on Shift: three keys together")
	# Une action sans touche ne bloque pas le test.
	browser(false)
	var none := Controls.defaults()
	none.jump = Controls.normalize({})
	check(KeyboardCheck.new(none).steps.size() == 6, "an action without a key is not asked")

func _report() -> void:
	browser(false)
	KeyboardLayout.pretended = "qwertz"
	var guided := KeyboardCheck.new(Controls.defaults())
	while guided.running():
		for part: Dictionary in guided.wanted():
			guided.feed(key(part.key, "w" if part.key == KEY_W else ""), 0)
		for id: String in guided.held.keys():
			guided.feed(key(int(id.trim_prefix("key:")), "", false), 0)
	var lines := guided.report({}, 100)
	check(not lines.any(func(line: Dictionary) -> bool: return line.level in ["bad", "warn"]), "everything answered: no problem, the usual default conflicts are not shown %s" % str(lines.filter(func(line: Dictionary) -> bool: return line.level in ["bad", "warn"])))
	check(levels(lines, "Verr. Maj est éteint") == ["ok"] and levels(lines, "Verr. Num :") == ["none"], "Caps Lock deduced from a letter, Num Lock not checked")
	guided.feed(key(KEY_W, "W"), 0)
	guided.feed(key(KEY_KP_8), 0)
	lines = guided.report({}, 100)
	check(levels(lines, "Verr. Maj est allumé") == ["warn"] and levels(lines, "Verr. Num est éteint") == ["warn"], "Caps Lock on and Num Lock off")
	guided.feed(key(KEY_KP_8, "8"), 0)
	check(levels(guided.report({}, 100), "Verr. Num est allumé") == ["ok"], "Num Lock on")
	# Problèmes : rien reçu, mauvaise touche, deux touches sur trois, touche bloquée, conflit ajouté.
	guided = KeyboardCheck.new(Controls.defaults())
	guided.fail_step()
	check(levels(guided.report({}, 0), "ne reçoit aucune touche") == ["bad"], "no key received at all")
	guided.feed(key(KEY_L, "l"), 0)
	guided.fail_step()
	lines = guided.report({}, 5000)
	check(levels(lines, "le jeu a reçu L à la place") == ["bad"] and levels(lines, "La touche L reste appuyée") == ["bad"], "wrong key and stuck key")
	guided.release_all()
	check(levels(guided.report({}, 5000), "reste appuyée").is_empty(), "window without keyboard: no key left held")
	while guided.current < 7:
		guided.fail_step()
	guided.feed(key(KEY_W, "w"), 0)
	guided.feed(key(KEY_CTRL), 0)
	guided.fail_step()
	check(levels(guided.report({}, 0), "que 2 sur 3") == ["warn"], "only two keys together")
	var doubled := Controls.defaults()
	doubled.jump = Controls.normalize({"key": KEY_W})
	check(levels(KeyboardCheck.new(doubled).report({}, 0), "même touche (W)") == ["warn"], "a conflict added by the player")
	KeyboardLayout.choice = "azerty"
	check(levels(KeyboardCheck.new(Controls.defaults()).report({}, 0), "ne voient pas le même clavier") == ["bad"], "different keyboards")
	browser(true)
	lines = KeyboardCheck.new(Controls.defaults()).report({}, 0)
	check(levels(lines, "Votre navigateur ne dit pas") == ["warn"] and levels(lines, "Ctrl + W ferme l'onglet") == ["bad"], "browser: unknown keyboard, and Run on Ctrl")
	var text := KeyboardCheck.new(Controls.defaults()).report_text(lines)
	check(text.contains("OrbMeka") and text.contains("[PROBLÈME]") and not text.contains(OS.get_environment("USERNAME")), "report to copy: no personal data")

# --- Pages ---

func _pages() -> void:
	browser(false)
	KeyboardLayout.pretended = "qwertz"
	root.size = Vector2i(1280, 720)
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = Settings.new(new_path())
	app.catalog = load("res://scripts/world/world_catalog.gd").new(folder.path_join("mondes.json"))
	# Le monde de test n'est pas l'objet de ce test : seulement qu'il est demandé.
	root.add_child(app)
	current_scene = app
	await process_frame
	check(app.HELP_TOPICS.keys() == ["game_info", "versions", "links", "keyboard_play", "keyboard", "keyboard_check", "licences"] and app.HELP_TOPICS.values().all(func(topic: Dictionary) -> bool: return ResourceLoader.exists("res://assets/ui/menus/%s.png" % topic.image)), "Aide et info: seven cards with their image")
	# Problème clavier.
	app.show_page("settings")
	app.show_settings_section("help")
	app.open_help_topic("keyboard")
	await process_frame
	check(app.keyboard_computer.text.contains("QWERTZ") and not app.keyboard_different.visible and not app.adapt_buttons.any(func(button: Button) -> bool: return button.visible), "same keyboard: no warning, no button")
	check(not app.keyboard_browsers.visible, "list of browsers only in the browser")
	var Player := load("res://scripts/player/player.gd")
	check(Player.lost_keyboard(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT, true) and not Player.lost_keyboard(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT, false) and Player.lost_keyboard(Node.NOTIFICATION_APPLICATION_FOCUS_OUT, false), "keyboard lost: the player stops, on the Web too")
	root.push_input(key(KEY_Z, "y"))
	check(app.keyboard_key.text.contains(": Z\n") and app.keyboard_key.text.contains(": y\n") and app.keyboard_key.text.contains("Se baisser") and app.keyboard_view.held == [KEY_Z], "live key: place, letter, action")
	app.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check(app.keyboard_view.held.is_empty() and app.keyboard_key.text == app.LOST_TEXT, "window without keyboard: held key released, said on the page")
	app.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	check(app.keyboard_key.text != app.LOST_TEXT, "keyboard back")
	app.choose_keyboard("azerty")
	check(app.keyboard_different.visible and app.keyboard_different.text.contains("ne voient pas le même clavier") and place(app.settings, "crouch") == KEY_Y, "AZERTY by hand: red warning, default keys follow")
	app.settings.set_control("jump", {"key": KEY_J})
	app.choose_keyboard("qwertz")
	check(app.adapt_buttons.all(func(button: Button) -> bool: return button.visible) and not app.keyboard_different.visible, "a chosen key: « Adapter mes touches » shown")
	app.adapt_buttons[0].pressed.emit()
	check(place(app.settings, "crouch") == KEY_Z and place(app.settings, "jump") == KEY_J and not app.adapt_buttons.any(func(button: Button) -> bool: return button.visible), "adapted from Contrôles: button gone, chosen key kept")
	check(InputMap.action_get_events("crouch").any(func(event: InputEvent) -> bool: return event is InputEventKey and event.physical_keycode == KEY_Z), "adapted key active in the game")
	app.settings.set_control("jump", Controls.default_for("jump"), false)
	app.choose_keyboard("auto")
	# Détecter les problèmes : les touches ne font rien d'autre pendant le test, Échap quitte.
	app.open_help_topic("keyboard_check")
	tap(KEY_W, "w")
	check(app.check.current == 1 and app.check_running.visible and not app.check_report.visible, "guided test on the page")
	app.check_skip_button.pressed.emit()
	check(app.check_report.visible and app.check_lines.get_child_count() > 3 and not app.check_play_button.visible, "« Passer »: report, without « Jouer »")
	# Web : copier le rapport fait perdre puis retrouver le clavier dans la même image.
	app.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	app.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	for index in range(8):
		await process_frame
	check(app.check_report.visible and app.menu_scroll.size.y <= app.menu_stack.size.y + 1.0, "report shown again: the panel keeps the height of its content")
	tap(KEY_ESCAPE)
	check(app.help_topic.is_empty() or app.page != "settings", "Escape leaves the page")
	# Tester le clavier et monde de test.
	app.show_page("home")
	app.information_button.pressed.emit()
	app.keyboard_test_button.pressed.emit()
	check(app.page == "keyboard_test" and app.check_box.get_parent() == app.keyboard_test_page, "Aide et info: same guided test, moved to its page")
	tap(KEY_ESCAPE)
	check(app.page == "settings" and app.help_alone and root.gui_get_focus_owner() == app.keyboard_test_button, "Escape: back to the cards, opened from home")
	app.show_page("settings")
	app.settings_tabs.help.pressed.emit()
	app.keyboard_test_button.pressed.emit()
	tap(KEY_ESCAPE)
	check(app.page == "settings" and not app.help_alone and app.help_cards.is_visible_in_tree(), "Escape: back to Paramètres, when opened from there")
	app.keyboard_test_button.pressed.emit()
	app.check_fail_button.pressed.emit()
	while app.check.running():
		for part: Dictionary in app.check.wanted():
			root.push_input(key(part.key))
		for code: int in app.keyboard_held.duplicate():
			root.push_input(key(code, "", false))
	await process_frame
	check(app.page == "keyboard_test" and app.check_play_button.visible and not app.in_test_world(), "a problem: shown, with « Jouer quand même »")
	app.queue_free()
	await process_frame
	# Sans problème, puis avec « Passer » : tout de suite dans le monde de test.
	for skipped: bool in [false, true]:
		app = load("res://scenes/main.tscn").instantiate()
		app.settings = Settings.new(new_path())
		app.catalog = load("res://scripts/world/world_catalog.gd").new(folder.path_join("mondes.json"))
		root.add_child(app)
		current_scene = app
		await process_frame
		app.keyboard_test_button.pressed.emit()
		while not skipped and app.check.running():
			for part: Dictionary in app.check.wanted():
				root.push_input(key(part.key))
			for code: int in app.keyboard_held.duplicate():
				root.push_input(key(code, "", false))
		if skipped:
			app.check_skip_button.pressed.emit()
		await process_frame
		check(app.in_test_world(), "test %s: the test world opens" % ("skipped" if skipped else "without problem"))
		app.queue_free()
		await process_frame
