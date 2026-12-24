extends "res://scripts/menus/settings/settings_help.gd"
# Menus du jeu (0.1.1.3) : le clavier : « Problème clavier » (#286) et « Détecter les problèmes » (#287) dans
# Paramètres → Aide et info, et la page « Tester le clavier et monde de test » (#288). Constantes et variables communes : app_base.gd.
# La disposition : keyboard_layout.gd ; le test guidé et le rapport : keyboard_check.gd ; le clavier dessiné : keyboard_view.gd.
const KeyboardLayout = Controls.KeyboardLayout
const KeyboardCheck = preload("res://scripts/menus/keyboard_check.gd")
const KeyboardView = preload("res://scripts/menus/keyboard_view.gd")

const LAYOUT_CHOICES := {KeyboardLayout.AUTO: "Automatique", "qwertz": "QWERTZ", "qwerty": "QWERTY", "azerty": "AZERTY"}
const DIFFERENT_TEXT := "Le jeu et l'ordinateur ne voient pas le même clavier : les noms de touches affichés peuvent être faux."
const LOST_TEXT := "Le jeu n'a plus le clavier : cliquez dans le jeu."
# Navigateurs où la détection a été essayée pour de vrai (24.12.2026, jeu seul dans son onglet, puis dans la page d'un autre
# site, comme sur itch.io). Seulement pour l'afficher : le jeu, lui, essaie et s'adapte. À compléter ici après un essai.
const BROWSERS_TRIED := [
	["Détecté tout seul", "Chrome et Edge, si le jeu est seul dans son onglet"],
	["Appuyez sur les touches demandées ou choisissez à la main", "Brave ; Chrome et Edge aussi, si le jeu est dans la page d'un autre site, comme itch.io"],
	["Pas encore essayé", "Dia, Firefox, Safari (le choix à la main ne dépend pas du navigateur)"],
]
# Vert, orange, rouge, pas vérifié : le signe et la couleur (thèmes sombres, thème clair).
const LEVELS := {"ok": ["✓", Color("#7ddc8a"), Color("#1c7a35")], "warn": ["!", Color("#f0a640"), Color("#9a5a00")], "bad": ["✕", Color("#ff7a6b"), Color("#b3261e")], "none": ["?", Color("#b3a6c9"), Color("#5e5175")]}
# Web : copie par le navigateur lui-même ; marche aussi dans un cadre d'un autre site, où l'autre façon est refusée.
const COPY_SCRIPT := """(function (text) {
	var before = document.activeElement;
	var area = document.createElement('textarea');
	var done = false;
	area.value = text;
	area.style.position = 'fixed';
	area.style.opacity = '0';
	document.body.appendChild(area);
	area.select();
	try { done = document.execCommand('copy'); } catch (error) {}
	area.remove();
	if (before) { before.focus(); }
	return done ? 1 : 0;
})"""

var keyboard_computer: RichTextLabel
var keyboard_here: RichTextLabel
var keyboard_game: RichTextLabel
var keyboard_choices := {}
var keyboard_different: RichTextLabel
var keyboard_misplaced: RichTextLabel
var keyboard_view: KeyboardView
var keyboard_key: RichTextLabel
var keyboard_browsers: RichTextLabel
# Touches tenues sur ces pages, et la fenêtre sans clavier.
var keyboard_held: Array = []
var keyboard_away := false
# Le clavier dont les noms de touches sont affichés dans Contrôles.
var keyboard_named := ""
# Touches encore tenues à la fin du test guidé : elles n'appuient pas sur les boutons du rapport.
var keyboard_left: Array = []
# Le test guidé : une seule boîte, posée dans la page qui s'en sert.
var check: KeyboardCheck
var check_box: VBoxContainer
var check_running: VBoxContainer
var check_prompt: RichTextLabel
var check_note: RichTextLabel
var check_view: KeyboardView
var check_fail_button: Button
var check_skip_button: Button
var check_report: VBoxContainer
var check_lines: VBoxContainer
var check_copy_button: Button
var check_again_button: Button
var check_play_button: Button
var check_message: RichTextLabel
var keyboard_test_page: VBoxContainer
var keyboard_test_back: Button

# Contenu d'un sujet d'Aide et info sur le clavier (HELP_TOPICS ; appelé par settings/settings_help.gd, _build_help_topic).
func _build_keyboard_topic(topic: String, parent: Node) -> void:
	if topic == "keyboard":
		_build_keyboard_problem(parent)

# La page « keyboard_test » (appelé une fois par app.gd, _build_interface).
func _build_keyboard_test(stack: Node) -> void:
	keyboard_test_page = _page(stack, "Tester le clavier et monde de test")
	pages.keyboard_test = _page_root(keyboard_test_page)
	keyboard_test_back = _button("Retour", _page_root(keyboard_test_page), leave_keyboard_test)
	keyboard_named = _keyboard_id()
	_ask_keyboard()

# Case « Tester le clavier et monde de test » d'Aide et info (depuis l'accueil ou depuis Paramètres : Retour y revient).
var _test_from_home := false

func open_keyboard_test() -> void:
	_test_from_home = help_alone
	show_page("keyboard_test")
	_keyboard_changed()
	_start_check(keyboard_test_page)

# Échap ou Retour depuis cette page.
func leave_keyboard_test() -> void:
	check = null
	if _test_from_home:
		open_help()
	else:
		show_page("settings")
		show_settings_section("help")
	keyboard_test_button.grab_focus()

func open_help_topic(topic: String) -> void:
	if topic == "keyboard_play":
		open_keyboard_test()
		return
	super(topic)
	keyboard_held = []
	check = null
	# PC : le clavier de l'ordinateur a pu changer depuis le début.
	if topic in ["keyboard", "keyboard_check"]:
		settings_message.text = ""
		_keyboard_changed()
	if topic == "keyboard":
		_show_key(null)
	elif topic == "keyboard_check":
		_start_check(help_pages.keyboard_check)

# Page du clavier ouverte : « keyboard », « keyboard_check », « keyboard_test », ou « » (une autre page).
func _keyboard_page() -> String:
	if page == "keyboard_test":
		return page
	return help_topic if page == "settings" and settings_section == "help" and help_topic in ["keyboard", "keyboard_check"] else ""

# Chaque touche ou bouton de souris reçu par les menus passe d'abord ici ; true : la page du clavier l'a pris pour elle.
func _keyboard_event(event: InputEvent) -> bool:
	if not (event is InputEventKey or event is InputEventMouseButton):
		return false
	# Web : chaque appui aide à reconnaître le clavier, partout dans le jeu.
	if event is InputEventKey and event.pressed and not event.echo and KeyboardLayout.learn(event):
		_keyboard_changed()
	var open := _keyboard_page()
	if open.is_empty():
		return false
	_keyboard_back()
	var place := 0
	if event is InputEventKey:
		if event.keycode == KEY_ESCAPE:
			return false
		place = Controls.from_event(event).get("key", 0)
		keyboard_held.erase(place)
		if event.pressed:
			keyboard_held.append(place)
	if open == "keyboard":
		if event is InputEventKey:
			_show_key(event if event.pressed else null)
		return event is InputEventKey
	if check == null or (event is InputEventMouseButton and get_viewport().gui_get_hovered_control() is BaseButton):
		return false
	var running := check.running()
	check.feed(event, Time.get_ticks_msec())
	if running and not check.running():
		keyboard_left = keyboard_held.duplicate()
	_refresh_check(running)
	var left := place in keyboard_left
	if not event.pressed:
		keyboard_left.erase(place)
	return event is InputEventKey and (running or left)

# La fenêtre du jeu n'a plus le clavier (autre fenêtre, clic hors du jeu sur le Web) : plus aucune touche tenue.
func _keyboard_lost() -> void:
	keyboard_held = []
	keyboard_left = []
	if check != null:
		check.release_all()
	if not _keyboard_page().is_empty() and not keyboard_away:
		_set_keyboard_away(true)

func _keyboard_back() -> void:
	if keyboard_away:
		_set_keyboard_away(false)

func _set_keyboard_away(away: bool) -> void:
	keyboard_away = away
	if _keyboard_page() == "keyboard":
		_show_key(null)
	else:
		_refresh_check(check != null and check.running())

# Sur le Web, seule la fenêtre de Godot le dit (jamais NOTIFICATION_APPLICATION_FOCUS_OUT, essayé en 4.7.2). Clavier perdu :
# app.gd, qui relâche aussi les combinaisons.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_keyboard_back()

# Définie dans app.gd : entrer dans le monde de test (fin du test guidé, ou « Passer »).
func open_test_world() -> void:
	pass

# --- Problème clavier (#286, #139) ---

func _build_keyboard_problem(parent: Node) -> void:
	# Les textes prennent leur hauteur un peu après : le cadre suit.
	parent.minimum_size_changed.connect(_queue_fit)
	keyboard_computer = _keyboard_row(parent, "Clavier de l'ordinateur")
	_button("Actualiser", keyboard_computer.get_parent(), refresh_keyboard).tooltip_text = "Après avoir changé de clavier"
	keyboard_here = _keyboard_note(parent)
	keyboard_game = _keyboard_row(parent, "Clavier du jeu")
	var group := ButtonGroup.new()
	var choices := HFlowContainer.new()
	parent.add_child(choices)
	for layout: String in LAYOUT_CHOICES:
		var button := _button(LAYOUT_CHOICES[layout], choices, choose_keyboard.bind(layout))
		button.theme_type_variation = "OrbTab"
		button.toggle_mode = true
		button.button_group = group
		keyboard_choices[layout] = button
	keyboard_different = _keyboard_note(parent)
	keyboard_different.text = DIFFERENT_TEXT
	keyboard_misplaced = _keyboard_note(parent)
	var adapt := HBoxContainer.new()
	parent.add_child(adapt)
	_add_adapt_button(adapt)
	_explanation(parent, "Appuyez sur une touche")
	parent.get_child(-1).theme_type_variation = "OrbSection"
	keyboard_view = _keyboard_picture(parent)
	keyboard_key = _text_label()
	keyboard_key.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	keyboard_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_min_size(keyboard_key, Vector2(0, 60))
	parent.add_child(keyboard_key)
	keyboard_browsers = _keyboard_note(parent)
	keyboard_browsers.text = "Reconnaître le clavier, selon le navigateur :\n" + "\n".join(BROWSERS_TRIED.map(func(line: Array) -> String: return "· %s : %s." % line))

func _keyboard_row(parent: Node, title: String) -> RichTextLabel:
	var row := HBoxContainer.new()
	_sep(row, 12)
	parent.add_child(row)
	var value := _text_label()
	value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	value.set_meta("title", title)
	row.add_child(value)
	return value

func _keyboard_note(parent: Node) -> RichTextLabel:
	var note := _text_label()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.theme_type_variation = "OrbNote"
	parent.add_child(note)
	return note

func _keyboard_picture(parent: Node) -> KeyboardView:
	var view := KeyboardView.new()
	_min_size(view, Vector2(0, 150))
	parent.add_child(view)
	return view

func _level_color(level: String) -> Color:
	return LEVELS[level][2 if settings.values.theme_mode == "light" else 1]

func _refresh_keyboard_page() -> void:
	if keyboard_computer == null:
		return
	var computer := KeyboardLayout.computer()
	var system := KeyboardLayout.system_name()
	keyboard_computer.text = "%s : %s%s" % [keyboard_computer.get_meta("title"), KeyboardLayout.name_of(computer), " · " + system if not system.is_empty() else ""]
	keyboard_here.visible = KeyboardLayout.on_web or computer.is_empty()
	keyboard_here.text = _keyboard_here_text(computer)
	keyboard_game.text = "%s : %s" % [keyboard_game.get_meta("title"), KeyboardLayout.name_of(KeyboardLayout.used()) if not KeyboardLayout.used().is_empty() else "QWERTY, en attendant"]
	for layout: String in keyboard_choices:
		keyboard_choices[layout].set_pressed_no_signal(layout == KeyboardLayout.choice)
	keyboard_different.visible = KeyboardLayout.differs()
	keyboard_different.add_theme_color_override("default_color", _level_color("bad"))
	var misplaced: Dictionary = settings.misplaced_controls()
	keyboard_misplaced.visible = not misplaced.is_empty()
	keyboard_misplaced.text = KeyboardCheck.misplaced_text(misplaced)
	keyboard_browsers.visible = KeyboardLayout.on_web
	keyboard_view.mode = settings.values.theme_mode
	keyboard_view.queue_redraw()
	_refresh_adapt()

# Ici, dans ce navigateur : ce que l'essai a donné (jamais son nom).
func _keyboard_here_text(computer: String) -> String:
	if not KeyboardLayout.on_web:
		return "L'ordinateur ne dit pas quel clavier vous utilisez : choisissez-le ici."
	if computer.is_empty():
		return "Votre navigateur ne dit pas quel clavier vous utilisez : appuyez sur la lettre Z, ou choisissez-le ici."
	if KeyboardLayout.by_press or KeyboardLayout.browser_answer != "yes":
		return "Reconnu à vos appuis. Vous avez changé de clavier ? Appuyez sur la lettre Z."
	return "Détecté tout seul dans ce navigateur."

# Touche en direct : sa place, la lettre produite, et ce qu'elle fait dans le jeu.
func _show_key(event: InputEventKey) -> void:
	keyboard_view.show_keys([], keyboard_held)
	if keyboard_away:
		keyboard_key.text = LOST_TEXT
	elif event != null:
		var letter := String.chr(event.unicode) if event.unicode > 32 else "aucune"
		var place: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		var uses := key_uses({"key": place})
		keyboard_key.text = "Touche physique (nom QWERTY) : %s\nLettre produite : %s\nDans le jeu : %s" % [{"Space": "Espace"}.get(OS.get_keycode_string(place), OS.get_keycode_string(place)), letter, ", ".join(uses) if not uses.is_empty() else "rien"]
	elif keyboard_held.is_empty() and keyboard_key.text in ["", LOST_TEXT]:
		keyboard_key.text = "Rien reçu pour l'instant."

# Ce qu'une touche fait seule, puis avec une autre (trois au plus).
func key_uses(part: Dictionary) -> Array:
	var alone := []
	var with_others := []
	for action: String in Controls.ACTIONS:
		if part in Controls.singles(settings.controls[action]) or part.key in Controls.ACTIONS[action].fixed:
			alone.append(Controls.ACTIONS[action].label)
		for combo: Dictionary in Controls.options(settings.controls[action]):
			if Controls.combo_kind(combo) in ["chord", "sequence"] and part in Controls.combo_parts(combo):
				with_others.append("%s (%s)" % [Controls.ACTIONS[action].label, Controls.combo_label(combo)])
	return alone + with_others.slice(0, 3) + (["…"] if with_others.size() > 3 else [])

# « Actualiser » : l'ordinateur ou le navigateur est interrogé de nouveau.
func refresh_keyboard() -> void:
	_keyboard_changed()
	_ask_keyboard(true)

# Web : getLayoutMap(), si le navigateur l'a. Sa réponse arrive un peu plus tard ; sinon, les appuis suffisent.
func _ask_keyboard(again := false) -> void:
	KeyboardLayout.ask_browser(func(changed: bool) -> void:
		if changed:
			_keyboard_changed()
		else:
			_refresh_keyboard_page(), again)

func choose_keyboard(layout: String) -> void:
	if not settings.set_keyboard(layout):
		settings_message.text = settings.last_error
		return
	settings_message.text = "Clavier du jeu : %s." % LAYOUT_CHOICES[layout]
	_keyboard_changed()

# Ce dont dépendent les noms de touches affichés : le clavier du jeu et celui du système.
func _keyboard_id() -> String:
	return "%s %s" % [KeyboardLayout.used(), KeyboardLayout.system_name()]

# Le clavier est peut-être reconnu, choisi ou changé : noms des touches partout, et places si le joueur n'en a choisi aucune.
# Contrôles (toutes ses lignes, environ 0,13 s) n'est refait que s'il a vraiment changé.
func _keyboard_changed() -> void:
	var moved: bool = settings.follow_keyboard()
	if moved:
		_apply_controls()
		# Une touche tenue à l'ancienne place ne sera pas relâchée à la nouvelle.
		for action: String in Controls.ACTIONS:
			if Controls.ACTIONS[action].get("by_letter", false) and Input.is_action_pressed(action):
				Input.action_release(action)
	if KeyboardLayout.on_web and not KeyboardLayout.recognised.is_empty() and (moved or KeyboardLayout.recognised != settings.kept_keyboard):
		settings.save_keyboard()
	if moved or keyboard_named != _keyboard_id():
		keyboard_named = _keyboard_id()
		if check != null:
			check.bindings = settings.controls
		_refresh_controls()
	_refresh_keyboard_page()

# --- Test guidé et rapport (#287, #288) ---

func _build_check() -> void:
	check_box = VBoxContainer.new()
	check_box.minimum_size_changed.connect(_queue_fit)
	_sep(check_box, 12)
	check_running = VBoxContainer.new()
	_sep(check_running, 12)
	check_box.add_child(check_running)
	check_prompt = _text_label()
	check_prompt.theme_type_variation = "OrbSection"
	check_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	check_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	check_running.add_child(check_prompt)
	check_view = _keyboard_picture(check_running)
	check_note = _keyboard_note(check_running)
	check_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_sep(buttons, 12)
	check_running.add_child(buttons)
	check_fail_button = _button("Ça ne marche pas", buttons, fail_check_step)
	check_fail_button.tooltip_text = "Noter le problème et passer à la touche suivante"
	check_skip_button = _button("Passer", buttons, skip_check)
	check_report = VBoxContainer.new()
	_sep(check_report, 12)
	check_box.add_child(check_report)
	check_lines = VBoxContainer.new()
	_sep(check_lines, 6)
	check_report.add_child(check_lines)
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 12)
	actions.add_theme_constant_override("v_separation", 8)
	check_report.add_child(actions)
	check_play_button = _button("Jouer quand même", actions, func() -> void: open_test_world())
	_add_adapt_button(actions)
	check_again_button = _button("Recommencer", actions, func() -> void: _start_check(check_box.get_parent()))
	check_copy_button = _button("Copier le rapport", actions, copy_check_report)
	check_message = _keyboard_note(check_report)

# Le test repart du début, dans la page donnée.
func _start_check(parent: Node) -> void:
	if check_box == null:
		_build_check()
	if check_box.get_parent() != parent:
		if check_box.get_parent() != null:
			check_box.get_parent().remove_child(check_box)
		parent.add_child(check_box)
	check = KeyboardCheck.new(settings.controls)
	keyboard_held = []
	keyboard_left = []
	keyboard_away = false
	check_message.text = "Rien n'est envoyé : le rapport reste chez vous."
	check_play_button.visible = parent == keyboard_test_page
	_refresh_check(true)
	check_skip_button.grab_focus()

func fail_check_step() -> void:
	check.fail_step()
	_refresh_check(true)

# « Passer » : le reste n'est pas testé ; depuis l'accueil, on joue tout de suite.
func skip_check() -> void:
	check.skip_rest()
	if page == "keyboard_test":
		open_test_world()
	else:
		_refresh_check(true)

func check_report_lines() -> Array:
	return check.report(settings.misplaced_controls(), Time.get_ticks_msec())

# was_running : le test tournait encore juste avant.
func _refresh_check(was_running: bool) -> void:
	if check == null or check_box == null:
		return
	var running := check.running()
	check_running.visible = running
	check_report.visible = not running
	if running:
		check_prompt.text = LOST_TEXT if keyboard_away else check.prompt()
		# « La lettre Z » : le clavier n'est pas encore connu, un dessin montrerait une place peut-être fausse.
		check_view.visible = not check.wanted().is_empty()
		check_view.mode = settings.values.theme_mode
		check_view.show_keys(check.wanted().filter(func(part: Dictionary) -> bool: return part.has("key")).map(func(part: Dictionary) -> int: return part.key), keyboard_held)
		var got: Array = check.steps[check.current].got
		check_note.text = "%d / %d%s" % [check.current + 1, check.steps.size(), " · reçu : %s" % got[-1] if not got.is_empty() else ""]
		return
	var lines := check_report_lines()
	# Depuis l'accueil, sans problème : tout de suite dans le monde de test (l'appui vient d'avoir lieu, la souris peut être prise).
	if was_running and page == "keyboard_test" and not lines.any(func(line: Dictionary) -> bool: return line.level in ["bad", "warn"]):
		open_test_world.call_deferred()
		return
	# Les lignes sont gardées et seul leur texte change : refaites, elles donneraient un instant une fausse hauteur au cadre.
	while check_lines.get_child_count() < lines.size():
		_add_check_line()
	for index in range(check_lines.get_child_count()):
		check_lines.get_child(index).visible = index < lines.size()
		if index < lines.size():
			_fill_check_line(check_lines.get_child(index), lines[index])
	_refresh_adapt()
	if was_running:
		(check_play_button if check_play_button.visible else check_copy_button).grab_focus()
	_queue_fit()

func _add_check_line() -> void:
	var row := HBoxContainer.new()
	_sep(row, 10)
	check_lines.add_child(row)
	var sign := _text_label()
	sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_min_size(sign, Vector2(20, 0))
	row.add_child(sign)
	var text := _text_label()
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)

func _fill_check_line(row: Control, line: Dictionary) -> void:
	var sign: RichTextLabel = row.get_child(0)
	var text: RichTextLabel = row.get_child(1)
	sign.text = LEVELS[line.level][0]
	text.text = line.text
	sign.add_theme_color_override("default_color", _level_color(line.level))
	if line.level == "ok":
		text.remove_theme_color_override("default_color")
	else:
		text.add_theme_color_override("default_color", _level_color(line.level))

func adapt_controls() -> void:
	super()
	if check != null:
		check.bindings = settings.controls
		_refresh_check(false)
	_refresh_keyboard_page()

func copy_check_report() -> void:
	var text := check.report_text(check_report_lines())
	var done := true
	if KeyboardLayout.on_web:
		done = int(str(JavaScriptBridge.eval(COPY_SCRIPT + "(" + JSON.stringify(text) + ")", true))) == 1
	else:
		DisplayServer.clipboard_set(text)
	check_message.text = "Rapport copié : collez-le où vous voulez." if done else "Votre navigateur bloque la copie : faites une capture d'écran de cette liste."
