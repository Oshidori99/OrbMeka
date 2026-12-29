extends SceneTree
# 0.1.2.3 (#199, demande de l'utilisateur) : panneau de commandes (Alt + C) : dossiers, chemin, Échap, pause, règle des modes, menus,
# sons ; et le carnet sur C seul (avant : O + C), converti une seule fois.
const Settings = preload("res://scripts/menus/user_settings.gd")
const Controls = preload("res://scripts/menus/controls.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const GameSounds = preload("res://scripts/sounds/game_sounds.gd")
const CommandPanel = preload("res://scripts/menus/commands/command_panel.gd")
const CommandSounds = preload("res://scripts/menus/commands/command_sounds.gd")
const FolderOpen = preload("res://scripts/menus/commands/folder_open.gd")
const Essais = preload("res://tools/essais.gd")
var checks := 0
var failures := 0
var folder := ""
var app: Control
var world: Node3D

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

func key(code: Key, pressed := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	root.push_input(event)

func tap(code: Key) -> void:
	key(code)
	await frames(2)
	key(code, false)
	await frames(2)

func alt_c() -> void:
	key(KEY_ALT)
	await frames(1)
	await tap(KEY_C)
	key(KEY_ALT, false)
	await frames(2)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	folder = Essais.dossier("commandes-test")
	_keys()
	_old_files()
	_data()
	var settings := Settings.new(folder.path_join("essai.json"))
	app = load("res://scenes/main.tscn").instantiate()
	app.settings = settings
	app.catalog = Catalog.new(folder.path_join("mondes.json"))
	app.catalog.worlds.append({"id": "commandes", "name": "Commandes", "seed": 73})
	root.add_child(app)
	current_scene = app
	await process_frame
	await alt_c()
	check(app.page == "home" and app.commands_panel == null, "no panel outside a game")
	app.open_world("commandes")
	world = app.active_world
	await frames(20)
	await _creative()
	await _pause()
	await _ways_back()
	await _from_settings()
	await _menus()
	await _sounds()
	await _typing()
	await _survival()
	await _mode_change()
	app.return_to_worlds()
	root.remove_child(app)
	app.queue_free()
	await frames(2)
	Essais.effacer("commandes-test")
	print("RESULT: %d command panel checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# --- Touches ---

func _keys() -> void:
	var controls := Controls.defaults()
	check(Controls.label(controls.commands) == "Alt + C" and Controls.label(controls.notebook) == "C", "Alt + C: the panel; C alone: the notebook")
	check("notebook" in Controls.YIELDS_TO_COMBOS and "commands" in Controls.GROUPS.Raccourcis, "C at the end of a combination opens nothing; the panel is among the shortcuts")
	var named := func(list: Array) -> bool: return list.any(func(entry: Dictionary) -> bool: return "notebook" in entry.actions or "commands" in entry.actions)
	check(not named.call(Controls.conflicts(controls)) and Controls.overlaps(controls, "notebook").is_empty() and Controls.overlaps(controls, "commands").is_empty(), "no false conflict")

func _settings_with(data: Dictionary, name: String) -> Settings:
	var settings := Settings.new(folder.path_join(name))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(settings.controls_path().get_base_dir()))
	var file := FileAccess.open(settings.controls_path(), FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	return Settings.new(folder.path_join(name))

func _old_files() -> void:
	var old := Controls.normalize({"key": KEY_O, "second": {"key": KEY_C}})
	var wanted := Controls.default_for("notebook")
	var before := {Controls.FILE_VERSION_KEY: 5, Controls.CHOSEN_KEY: [], "notebook": old}
	var converted := _settings_with(before, "ancien.json")
	check(converted.controls.notebook == wanted and converted.controls.commands == Controls.default_for("commands"), "an older file with O + C: C alone")
	converted.set_control("notebook", old)
	check(Settings.new(converted.storage_path).controls.notebook == old, "O + C chosen afterwards: kept (converted once)")
	check(_settings_with({Controls.FILE_VERSION_KEY: 5, Controls.CHOSEN_KEY: ["notebook"], "notebook": old}, "choisi.json").controls.notebook == old, "O + C chosen by the player before: kept")
	var other := Controls.normalize({"key": KEY_N})
	check(_settings_with({Controls.FILE_VERSION_KEY: 5, Controls.CHOSEN_KEY: ["notebook"], "notebook": other}, "autre.json").controls.notebook == other, "another key chosen before: kept")
	check(_settings_with({Controls.FILE_VERSION_KEY: 5, Controls.CHOSEN_KEY: ["jump"], "notebook": old, "jump": Controls.normalize({"key": KEY_C})}, "pris.json").controls.notebook == old, "C already given to another action: O + C stays")

# --- Données ---

func _data() -> void:
	check(CommandPanel.FILES.values().all(func(path: String) -> bool: return ResourceLoader.exists(path)), "one file for each first folder")
	check(CommandSounds.THEMES.keys() == GameSounds.FOLDERS.keys(), "a folder for each theme of sounds")
	var named := true
	for group: String in GameSounds.FOLDERS:
		for sound: String in CommandSounds.sounds_of(group):
			named = named and CommandSounds.NAMES.has(sound) and not str(CommandSounds.NAMES.get(sound, "")).contains("Brioche") and (GameSounds.has(sound) or GameSounds.has_loop(sound))
	check(named, "every sound has a name on screen and can be played")
	# Un son de plus dans le jeu sans sa place dans le panneau : ce test le dit.
	var shown := []
	for group: String in GameSounds.FOLDERS:
		shown.append_array(CommandSounds.sounds_of(group))
	var every: Array = GameSounds.MADE.keys() + GameSounds.MADE_LOOPS.keys() + GameSounds.MADE_ANIMALS
	var missing := every.filter(func(sound: String) -> bool: return not sound in shown)
	check(missing.is_empty() and shown.all(func(sound: String) -> bool: return shown.count(sound) == 1), "every sound of the game is in the panel, once; missing: %s" % [missing])
	check(CommandSounds.bus_for("objets", "barre") == "Master" and CommandSounds.bus_for("objets", "ranger") == "Effets" and CommandSounds.bus_for("menus", "menu_clic") == "Master" and CommandSounds.bus_for("nature", "chouette") == "Ambiance" and CommandSounds.bus_for("feu", "feu_boucle") == "Ambiance" and CommandSounds.bus_for("animaux", "renifler") == "Animaux" and CommandSounds.bus_for("pas", "pas_herbe") == "Effets", "each sound on its own volume")

# --- Dossiers ---

func panel() -> CommandPanel:
	return app.commands_panel

func path_text() -> String:
	return " › ".join(panel().crumbs.values().map(func(crumb: Button) -> String: return crumb.text))

func _creative() -> void:
	world.set_game_mode(Catalog.GAME_CREATIVE)
	await tap(KEY_C)
	check(world.notebook_open and app.page == "playing", "C opens the notebook")
	await alt_c()
	check(app.page == "commands" and not world.notebook_open and world.menu_open and paused, "Alt + C: the notebook gives way to the panel, the world is stopped")
	check(app.menu_root.visible and not app.menu_panel.visible and app.live_backdrop and not root.disable_3d, "the world stays drawn behind the panel")
	check(panel().folder == "" and panel().tiles.keys() == ["monde", "joueur", "ouvrir"] and panel().tabs.keys() == ["monde", "joueur", "ouvrir"], "Commandes: Attributs du monde, Réglages du joueur, Ouvrir")
	check(not panel().open_folder("joueur/rien") and not panel().open_folder("rien") and panel().folder == "", "an unknown folder does not open")
	panel().tiles.monde.pressed.emit()
	check(panel().folder == "monde" and panel().tabs.has("monde/temps") and panel().tabs.monde.button_pressed, "into Attributs du monde: its folders under it, on the left")
	panel().tabs["monde/temps"].pressed.emit()
	check(panel().tiles.has("monde/temps/heure") and panel().tiles.has("monde/temps/journees"), "Temps is a folder of pages")
	panel().tiles["monde/temps/heure"].pressed.emit()
	check(path_text() == "Commandes › Attributs du monde › Temps › Heure et jour", "the path: " + path_text())
	var time_page: Control = panel().sources.monde.time_page
	check(is_instance_valid(time_page) and time_page.world == world and time_page.is_visible_in_tree(), "Temps shows its page")
	panel().crumbs.monde.pressed.emit()
	await frames(2)
	check(panel().folder == "monde" and not is_instance_valid(time_page), "a click in the path goes back; the page left is gone")
	panel().crumbs[""].pressed.emit()
	check(panel().folder == "" and panel().leave_button.is_visible_in_tree() and panel().up_button.disabled, "a click on Commandes: all the way up, the arrow still there, nothing to climb")
	var every := true
	for id: String in panel().folders:
		every = every and panel().open_folder(id) and panel().folder == id
		var steps := 0
		while panel().back():
			steps += 1
		every = every and steps == id.split("/").size()
	check(every, "every folder opens, and the chevron climbs back to the top")
	panel().open_folder("monde/temps/heure")
	await tap(KEY_ESCAPE)
	check(app.page == "playing" and app.commands_panel == null and not paused and not world.menu_open and not app.menu_root.visible, "Escape, in a folder: straight back to the game, nothing left stopped")
	await frames(2)
	check(root.gui_get_focus_owner() == null and app.key_combos.active.is_empty(), "no focus nor key left behind")
	await alt_c()
	panel().open_folder("monde/temps/heure")
	var field: LineEdit = panel().find_children("*", "LineEdit", true, false)[0]
	field.grab_focus()
	await alt_c()
	check(app.page == "playing" and not world.notebook_open and not paused, "Alt + C closes, even from a field, and does not open the notebook")

func _pause() -> void:
	await alt_c()
	var clock: float = world.day_time
	await create_timer(0.3, true).timeout
	check(paused and world.day_time == clock and not panel().pause_switch.button_pressed, "switch off: the world is stopped")
	panel().pause_switch.button_pressed = true
	check(app.pause_continues() and app.settings.values.pause_continues == "on" and app.choice_switches.pause_continues.button_pressed and not paused, "switched on: the same setting as in the Escape menu, at once")
	check(panel().pause_note.text.contains("blessé"), "the note says one can be hurt")
	await create_timer(0.3, true).timeout
	check(world.day_time != clock and app.page == "commands", "the world goes on behind the panel")
	await alt_c()
	await alt_c()
	check(not paused and panel().pause_switch.button_pressed, "opened again: the world goes on")
	world.creative_used = false
	world.set_game_mode(Catalog.GAME_SURVIVAL)
	world.hurt(500, "feu")
	await frames(3)
	check(world.death_open and app.page == "playing" and app.commands_panel == null and not app.menu_root.visible, "out of strength behind the panel: it gives way")
	await alt_c()
	check(app.page == "playing" and app.commands_panel == null, "no panel over that screen")
	world.death_button.pressed.emit()
	await frames(3)
	world.set_game_mode(Catalog.GAME_CREATIVE)
	await alt_c()
	panel().pause_switch.button_pressed = false
	check(paused and app.page == "commands" and not app.pause_continues(), "switched off: stopped at once")
	await alt_c()

# --- D'où l'on vient ---

func arrow() -> void:
	panel().leave_button.pressed.emit()
	await frames(2)

# Le chevron ; tout en haut, il est grisé.
func chevron() -> void:
	if not panel().up_button.disabled:
		panel().up_button.pressed.emit()
	await frames(2)

func in_game() -> bool:
	return app.page == "playing" and app.commands_panel == null and not paused and not world.menu_open and not app.menu_root.visible

# Le chevron recule d'un dossier ; la flèche, Échap et Alt + C quittent, de n'importe quel dossier.
func _ways_back() -> void:
	check(app.commands_origin.is_empty(), "opened from the game")
	await alt_c()
	panel().open_folder("ouvrir/sons")
	await chevron()
	var up: bool = panel().folder == "ouvrir" and not panel().up_button.disabled
	await chevron()
	up = up and panel().folder == "" and panel().up_button.disabled and panel().leave_button.tooltip_text.contains("jeu")
	await chevron()
	check(up and app.page == "commands", "the chevron: folder by folder, never out of the panel")
	await alt_c()
	for way: Callable in [arrow, tap.bind(KEY_ESCAPE), alt_c]:
		await alt_c()
		panel().open_folder("ouvrir/sons")
		await way.call()
		check(in_game(), "from the game, %s: straight back to the game, from any folder" % way.get_method())

func in_settings(section: String, page_name: String) -> bool:
	return app.page == "settings" and app.commands_panel == null and app.menu_panel.is_visible_in_tree() and app.settings_section == section and app.settings_page == page_name and app.settings_tabs.commands.has_focus() and world.menu_open and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE

func _from_settings() -> void:
	app.pause_game()
	app.open_pause_settings()
	var tab: Button = app.settings_tabs.commands
	check(tab.is_visible_in_tree() and tab.text == "Commandes" and tab.icon != null and tab.get_index() == app.settings_tabs.controls.get_index() + 1, "Paramètres in game: Commandes just after Contrôles")
	app.show_settings_section("video", false)
	app.show_settings_page("Distances")
	for way: Callable in [arrow, tap.bind(KEY_ESCAPE)]:
		tab.pressed.emit()
		await frames(2)
		var open: bool = app.page == "commands" and not app.menu_panel.is_visible_in_tree() and panel().is_visible_in_tree() and paused and app.frozen_texture == null and not root.disable_3d
		panel().open_folder("monde/temps")
		open = open and panel().leave_button.tooltip_text.contains("Paramètres")
		await way.call()
		check(open and in_settings("video", "Distances") and paused, "from Paramètres, %s: straight back to the same page, still paused" % way.get_method())
	tab.pressed.emit()
	panel().open_folder("ouvrir/menus")
	await alt_c()
	check(in_settings("video", "Distances") and paused, "from Paramètres, Alt + C: the same page")
	# L'interrupteur, changé depuis ce chemin.
	tab.pressed.emit()
	panel().pause_switch.button_pressed = true
	await arrow()
	check(in_settings("video", "Distances") and not paused and app.choice_switches.pause_continues.button_pressed, "the switch changed there: the world goes on behind Paramètres too")
	tab.pressed.emit()
	check(not paused and panel().pause_switch.button_pressed, "and it is still on in the panel")
	panel().pause_switch.button_pressed = false
	await arrow()
	check(in_settings("video", "Distances") and paused, "switched off again: stopped behind Paramètres")
	app.close_settings()
	check(app.page == "pause" and paused, "Paramètres closed: the pause, as before")
	app.resume_game()
	check(in_game(), "then the game")
	app.pause_game()
	app.open_pause_settings()
	tab.pressed.emit()
	panel().open_folder("ouvrir/menus")
	panel().sources.ouvrir.menu_buttons.inventaire.pressed.emit()
	await frames(2)
	check(world.inventory_open and in_game(), "from Paramètres, Ouvrir › Inventaire: Paramètres and the pause close too")
	world.close_inventory()
	await alt_c()
	await alt_c()
	check(in_game(), "Alt + C afterwards: the game again, not Paramètres")

func open_menu(id: String) -> void:
	await alt_c()
	panel().open_folder("ouvrir/menus")
	panel().sources.ouvrir.menu_buttons[id].pressed.emit()
	await frames(2)

# Le bouton du panneau : une zone, le sens ou la place.
func choose_by_mouse(pick: String) -> void:
	if not world.brush_open:
		world.open_action_menu()
	world.brush_menu._by_mouse(pick)

func _menus() -> void:
	check(FolderOpen.MENUS.keys() == ["inventaire", "fabrication", "carnet", "carte", "actions", "parametres", "informations"], "seven menus to open, not the gift screen (it gives items)")
	await open_menu("inventaire")
	check(world.inventory_open and app.page == "playing" and not paused, "Inventaire")
	world.close_inventory()
	await open_menu("fabrication")
	check(world.crafting_open and app.page == "playing", "Fabrication")
	await open_menu("carnet")
	check(world.notebook_open and not world.crafting_open, "Carnet de route (the crafting screen closed)")
	await open_menu("carte")
	check(world.map_open and not world.notebook_open, "Grande carte")
	await open_menu("actions")
	check(world.brush_open and world.brush_menu.is_open() and not world.map_open, "Pinceau (Alt + B)")
	app._cancel_page()
	check(not world.brush_open and not world.brush_menu.is_open() and app.page == "playing" and not paused, "Échap closes it, without the pause")
	choose_by_mouse(world.player.ZONE)
	app._cancel_page()
	check(world.brush_open and not world.player.picking and app.page == "playing" and not paused, "Échap while choosing with the mouse: the brush panel comes back")
	choose_by_mouse(world.player.DIRECTION)
	app._cancel_page()
	check(world.brush_open and not world.player.picking and app.page == "playing" and not paused, "the same for the way of the shape")
	choose_by_mouse(world.player.MOVE)
	app._cancel_page()
	check(world.brush_open and not world.player.picking and app.page == "playing" and not paused, "and for its place")
	world.close_brush_menu()
	await open_menu("parametres")
	check(app.page == "settings" and paused and world.menu_open and app.commands_panel == null and app.menu_panel.visible, "Paramètres")
	app.close_settings()
	app.resume_game()
	check(app.page == "playing" and not paused and not world.menu_open, "then back to the game")
	await open_menu("informations")
	check(app.page == "world_info" and not app.info_text.text.is_empty(), "Informations du monde")
	app.show_page("pause")
	app.resume_game()

func _sounds() -> void:
	await alt_c()
	panel().open_folder("ouvrir/sons")
	check(panel().sources.ouvrir.sounds_page == null and panel().tiles.size() == GameSounds.FOLDERS.size(), "Sons: one tile for each theme, no sound button yet")
	panel().tiles["ouvrir/sons/pas"].pressed.emit()
	var page: CommandSounds = panel().sources.ouvrir.sounds_page
	check(page.buttons.keys() == CommandSounds.sounds_of("pas") and path_text() == "Commandes › Ouvrir › Sons › Pas", "Pas: its sounds only")
	page.buttons.pas_herbe.pressed.emit()
	check(paused and page.last == ["pas_herbe", "Effets"] and page.player.playing and page.player.can_process(), "a click plays the sound, even with the world stopped")
	panel().open_folder("ouvrir/sons/feu")
	page = panel().sources.ouvrir.sounds_page
	page.buttons.feu_boucle.pressed.emit()
	check(page.last == ["feu_boucle", "Ambiance"] and page._end != null and page._end.is_valid(), "a looping sound: an extract")
	panel().open_folder("ouvrir/sons/menus")
	page = panel().sources.ouvrir.sounds_page
	GameSounds.set_ui_volume(50.0)
	page.buttons.menu_clic.pressed.emit()
	check(page.last == ["menu_clic", "Master"] and absf(page.player.volume_db - linear_to_db(0.5)) < 0.01, "a menu sound: at the volume of the menus")
	await alt_c()

# --- Écrire dans la page Temps pendant que le jeu continue ---

func write(code: Key, letter: String) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.unicode = letter.unicode_at(0)
		event.pressed = down
		# Comme un vrai appui : l'état des actions aussi (déplacements), et la page le reçoit.
		Input.parse_input_event(event)
		await frames(2)

func _typing() -> void:
	app.set_pause_continues(true)
	world.select_slot(0)
	await alt_c()
	panel().open_folder("monde/temps/heure")
	var page: Control = panel().sources.monde.time_page
	var player: Node3D = world.player
	check(not paused and page.fields.keys() == ["hour", "minute", "day"], "the world goes on, Temps open")
	var at := Vector2(player.position.x, player.position.z)
	var view: Vector3 = player.rotation
	var flying: bool = player.flying
	for field: String in page.fields:
		page.fields[field].grab_focus()
		for letter in ["c", "f", "i", "j", "o", "m", "h", "n", "w", "a", "s", "d", "z", "q", " "]:
			await write(KEY_SPACE if letter == " " else OS.find_keycode_from_string(letter.to_upper()), letter)
		check(app.page == "commands" and panel().folder == "monde/temps/heure" and page.fields[field].has_focus() and not (world.notebook_open or world.crafting_open or world.inventory_open or world.map_open), "%s: letters open nothing" % field)
	check(Vector2(player.position.x, player.position.z).distance_to(at) < 0.01 and player.rotation == view and player.flying == flying, "letters do not move the player")
	page.fields.hour.grab_focus()
	page.fields.hour.select_all()
	await write(KEY_0, "0")
	await write(KEY_7, "7")
	page.fields.minute.grab_focus()
	page.fields.minute.select_all()
	await write(KEY_2, "2")
	await write(KEY_5, "5")
	page.fields.day.grab_focus()
	page.fields.day.select_all()
	await write(KEY_4, "4")
	await write(KEY_ENTER, "\r")
	check(int(world.day_time) / 60 == 7 and int(world.day_time) % 60 >= 25 and world.day_count == 3, "digits typed: 07 H 25, day 4")
	check(world.inventory.selected() == 0, "digits do not change the slot of the item bar")
	check(page.clock_origin.is_visible_in_tree() and not page.clock_origin.text.is_empty() and page.day_origin.text == str(int(world.normal_day) + 1), "the original hour and day are shown")
	page.reset_button.pressed.emit()
	check(not world.time_changed(), "Temps d'origine: back")
	await alt_c()
	app.set_pause_continues(false)
	check(in_game(), "back to the game")

# --- Survie ---

func _survival() -> void:
	world.creative_used = false
	world.set_game_mode(Catalog.GAME_SURVIVAL)
	world.developer_mode = false
	await alt_c()
	var tile: Button = panel().tiles.monde
	check(tile.disabled and tile.tooltip_text == "Créatif ou mode développeur" and tile.has_node("Cadenas") and panel().tabs.monde.disabled, "Survie: Attributs du monde greyed, with a padlock and the reason")
	check(not panel().open_folder("monde") and not panel().open_folder("monde/temps/heure") and panel().folder == "", "Survie: refused by the function too")
	check(not panel().tiles.ouvrir.disabled and panel().open_folder("ouvrir/menus") and panel().open_folder("ouvrir/sons/bois"), "Survie: Ouvrir opens")
	await alt_c()
	world.developer_mode = true
	await alt_c()
	check(not panel().tiles.monde.disabled and panel().open_folder("monde/temps/heure"), "Survie in developer mode: everything")
	await alt_c()
	world.developer_mode = false
	world.set_game_mode(Catalog.GAME_CREATIVE)
	await alt_c()
	key(KEY_F3)
	await frames(2)
	check(app.page == "world_info" and app.commands_panel == null and world.menu_open, "F3 from the panel: the world information")
	app.show_page("pause")
	app.resume_game()
	check(app.page == "playing" and not paused, "and back to the game")

# Le mode change pendant qu'une page réservée est ouverte : elle ne règle plus rien.
func _mode_change() -> void:
	for typed in [false, true]:
		await alt_c()
		panel().open_folder("monde/temps/heure")
		var page: Control = panel().sources.monde.time_page
		var shift: int = world.time_shift
		page.fields.day.grab_focus()
		if typed:
			page.fields.day.text = "9"
		world.creative_used = false
		world.set_game_mode(Catalog.GAME_SURVIVAL)
		await tap(KEY_ENTER)
		check(world.time_shift == shift and panel().folder == "" and not is_instance_valid(page) and panel().tiles.monde.disabled, "Survie while Temps is open%s: closed, nothing set" % (", a day half typed" if typed else ""))
		world.set_game_mode(Catalog.GAME_CREATIVE)
		await frames(2)
		check(not panel().tiles.monde.disabled, "Créatif again: open again")
		await alt_c()
	# Mode développeur éteint, en Survie : pareil, et sans attendre une image.
	world.creative_used = false
	world.set_game_mode(Catalog.GAME_SURVIVAL)
	world.developer_mode = true
	await alt_c()
	panel().open_folder("monde/temps/heure")
	world.developer_mode = false
	panel().keep_rule()
	check(panel().folder == "" and not panel().open_folder("monde/temps/heure"), "developer mode off while Temps is open: closed too")
	await alt_c()
	world.set_game_mode(Catalog.GAME_CREATIVE)
