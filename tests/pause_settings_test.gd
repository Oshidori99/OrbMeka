extends SceneTree
# 0.0.3.9 : Paramètres dans la pause (2e bouton), réglages appliqués en direct,
# Attributs proposant le mode développeur dans un monde par défaut.
const Essais = preload("res://tools/essais.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	Essais.du_test("pause_settings")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func key(code: int) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event)

func wait(seconds: float) -> void:
	await create_timer(seconds, true).timeout

# 0.1.1.2 (#415) : « Le jeu continue pendant la pause ».
func _pause_that_continues(app: Control, settings: Settings, id: String) -> void:
	var switch: CheckButton = app.choice_switches.pause_continues
	check(Settings.CHOICES.pause_continues.default == "off" and Settings.menu_of("pause_continues") == "general" and settings.values.pause_continues == "off", "the game stops in pause by default")
	app.open_world(id)
	var world: Node3D = app.active_world
	world.set_game_mode("survival", true)
	await wait(0.2)
	check(not world.menu_open, "playing: no menu over the game")
	# Vraie pause : rien ne bouge, aucun dégât possible.
	app.pause_game()
	check(switch.is_visible_in_tree() and not switch.button_pressed and app.pause_continues_note.text.contains("Vraie pause") and not app.setting_resets.pause_continues.visible, "the pause page has the switch, off, with one sentence")
	check(paused and world.menu_open and not app.live_backdrop, "off: real pause, the menu covers the game")
	var clock: float = world.day_time
	var life: float = world.health.value
	await wait(0.3)
	check(world.day_time == clock and world.health.value == life and not world.can_process(), "real pause: the world and life do not change")
	# Changé pendant le menu : effet immédiat, dans les deux sens.
	switch.button_pressed = true
	check(not paused and app.page == "pause" and world.menu_open and app.live_backdrop and app.pause_continues_note.text.contains("blessé"), "switched on in the menu: the world goes on at once, the menu stays")
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(settings.file_path("general")))
	check(file.pause_continues == "on" and Settings.new(settings.storage_path).values.pause_continues == "on", "the choice is kept in parametres-generaux.json")
	await wait(0.3)
	check(world.day_time != clock, "time goes on behind the menu")
	check(not app.backdrop.material.shader.code.contains("hint_screen_texture") and app.frozen_texture == null and not app.get_viewport().disable_3d, "the world is seen live, without blur or copy of the screen")
	switch.button_pressed = false
	check(paused and app.page == "pause" and app.frozen_texture == null and not app.get_viewport().disable_3d, "switched off: stopped at once, without a photo of the menu")
	clock = world.day_time
	await wait(0.2)
	check(world.day_time == clock, "the world is stopped again")
	switch.button_pressed = true
	app.resume_game()
	check(app.page == "playing" and not paused and not world.menu_open and not app.live_backdrop, "resume: no menu over the game any more")
	# Déjà activé en ouvrant le menu ; Paramètres et Informations depuis la pause ; blessé derrière.
	app.pause_game()
	check(app.page == "pause" and not paused and world.menu_open and app.live_backdrop and app.frozen_texture == null and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "on: the menu opens, nothing stops, the mouse is free")
	app.pause_settings_button.pressed.emit()
	check(app.page == "settings" and not paused and world.menu_open, "Paramètres from the pause: the game goes on")
	life = world.health.value
	world.hurt(1, "chute", Vector3.ZERO, true)
	await wait(0.1)
	check(world.health.value < life and app.page == "settings" and app.menu_root.visible, "hurt behind the menu: the menu stays open")
	app._choose("menu_depth", "on")
	check(settings.values.pause_continues == "on", "another setting changed keeps the choice")
	key(KEY_ESCAPE)
	app.info_button.pressed.emit()
	check(app.page == "world_info" and not paused and world.menu_open, "Informations du monde: the game goes on")
	key(KEY_F3)
	check(app.page == "world_info" and world.menu_open, "F3 in the menu: still the menu")
	key(KEY_ESCAPE)
	app.notebook_button.pressed.emit()
	check(app.page == "playing" and world.notebook_open and not world.menu_open, "Carnet from the pause opens over the game")
	key(KEY_ESCAPE)
	# À bout de forces derrière Paramètres : le menu laisse la place.
	app.pause_game()
	app.pause_settings_button.pressed.emit()
	world.hurt(100000, "chute", Vector3.ZERO, true)
	check(world.death_open, "dead behind the menu")
	await process_frame
	await process_frame
	check(app.page == "playing" and not app.menu_root.visible and not world.menu_open and not paused, "the menu leaves its place to the death screen")
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and world.death_button.is_visible_in_tree() and world.death_button.has_focus(), "mouse free, « Revenir au départ » ready")
	key(KEY_ESCAPE)
	check(app.page == "playing" and world.death_open, "Escape does nothing on the death screen")
	world.death_button.pressed.emit()
	check(not world.death_open and world.health.value > 0, "back at the start, alive")
	app.pause_game()
	check(app.page == "pause" and not paused, "the menu opens again afterwards")
	key(KEY_F1)
	check(app.page == "worlds" and not is_instance_valid(app.active_world) and not paused and not app.live_backdrop, "F1 from the live pause returns to the worlds")
	settings.values.pause_continues = "off"

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var fixture := "res://.godot/essais/tests/pause_settings/pause-settings.json"
	var settings := Settings.new(fixture)
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = settings
	app.catalog = Catalog.new(fixture + ".worlds")
	var normal: Dictionary = app.catalog.create_world("Normal", "3")
	var dev: Dictionary = app.catalog.create_world("Dev", "4", Catalog.MODE_DEVELOPER)
	root.add_child(app)
	current_scene = app
	await process_frame
	# Hors partie : Attributs normal, Retour vers l'accueil.
	app.show_page("settings")
	app.settings_tabs.attributes.pressed.emit()
	check(not app.attributes_gate.visible and app.settings_sections.attributes.visible, "home settings show attributes directly")
	app.settings_back_button.pressed.emit()
	check(app.page == "home", "home settings return to home")
	# Pause d'un monde par défaut.
	app.open_world(normal.id)
	app.pause_game()
	var buttons: Array = app.pages.pause.find_children("*", "Button", true, false).map(func(button): return button.text)
	check(buttons.slice(0, 2) == ["Reprendre", "Paramètres"], "Paramètres is the second pause button, under Reprendre")
	app.pause_settings_button.pressed.emit()
	check(app.page == "settings" and paused and is_instance_valid(app.active_world), "pause opens the settings, game stays paused")
	check(app.settings_tabs.attributes.visible, "Attributs tab stays in the left column")
	app.settings_tabs.attributes.pressed.emit()
	check(app.attributes_gate.visible and app.settings_sections.attributes.visible and app.attributes_gate_button.visible and not app.setting_sliders.jump_height.editable, "0.0.8.101: default world: bars shown (jumping greyed), with the way to developer mode")
	check(app.attributes_gate_text.text.contains("mode développeur"), "gate explains developer mode is needed")
	app.attributes_gate_button.pressed.emit()
	check(app.attributes_gate_text.text.contains("irréversible") and app.attributes_gate_confirm.visible and app.attributes_gate_cancel.has_focus(), "clear irreversible warning, Annuler focused")
	app.attributes_gate_cancel.pressed.emit()
	check(app.catalog.find_world(normal.id).mode == Catalog.MODE_DEFAULT and app.attributes_gate_button.visible, "Annuler keeps the default mode")
	# Réglages appliqués en direct, attributs toujours par défaut dans ce monde.
	app.setting_sliders.fov.value = 95
	app.setting_fields.jump_height.text = "5"
	app.setting_fields.jump_height.text_changed.emit("5")
	var player: CharacterBody3D = app.active_world.player
	check(player.camera.fov == 95, "FOV changed in pause applies at once")
	check(is_equal_approx(player.jump_height, Settings.SPECS.jump_height.default), "default world: jumping stays at its default")
	app.setting_fields.text_px.text = "24"
	app.setting_fields.text_px.text_changed.emit("24")
	# 0.0.3.11 : taille enregistrée tout de suite, appliquée avec le bouton (ou en quittant).
	check(settings.values.text_px == 24 and app.active_world.fps_label.get_theme_font_size("font_size") != roundi(20 * 24.0 / Settings.BASE_TEXT_PX) and not app.layout_apply_button.disabled, "text size saved, applied later")
	app.layout_apply_button.pressed.emit()
	check(app.active_world.fps_label.get_theme_font_size("font_size") == roundi(20 * 24.0 / Settings.BASE_TEXT_PX) and app.layout_apply_button.disabled, "Appliquer la taille des menus applies to game texts")
	# Passage au mode développeur depuis la pause.
	app.attributes_gate_button.pressed.emit()
	app.attributes_gate_confirm.pressed.emit()
	check(app.catalog.find_world(normal.id).mode == Catalog.MODE_DEVELOPER and app.active_world.developer_mode, "confirm switches this world to developer mode")
	check(not app.attributes_gate.visible and app.settings_sections.attributes.visible, "attributes become editable")
	check(is_equal_approx(player.jump_height, Settings.SPECS.jump_height.default), "0.0.8.101: jumping was never changed in default mode")
	check(Catalog.new(fixture + ".worlds").find_world(normal.id).mode == Catalog.MODE_DEVELOPER, "switch is saved with the world")
	# Retour, Échap, F1.
	app.settings_back_button.pressed.emit()
	check(app.page == "pause" and paused, "Retour goes back to the pause")
	app.open_world_info()
	check(app.info_text.text.contains("Mode développeur"), "F3 info shows the new mode")
	app.show_page("pause")
	app.pause_settings_button.pressed.emit()
	key(KEY_ESCAPE)
	check(app.page == "pause", "Escape from settings goes back to the pause")
	app.pause_settings_button.pressed.emit()
	key(KEY_F1)
	check(app.page == "worlds" and not is_instance_valid(app.active_world) and not paused, "F1 from settings returns to the worlds")
	# Monde développeur : champs directs.
	app.open_world(dev.id)
	app.pause_game()
	app.pause_settings_button.pressed.emit()
	app.settings_arrows.attributes.pressed.emit()
	check(paused and app.settings_all and app.setting_sliders.jump_height.is_visible_in_tree() and app.setting_sliders.eye_height.is_visible_in_tree() and app.setting_sliders.jump_height.editable, "« Tout voir » from the pause")
	app.settings_tabs.attributes.pressed.emit()
	check(not app.attributes_gate.visible and app.settings_sections.attributes.visible, "developer world shows attribute fields directly")
	app.setting_fields.walk_forward.text = "9"
	app.setting_fields.walk_forward.text_changed.emit("9")
	check(app.active_world.player.walk_forward == 9, "developer world: attributes apply at once in pause")
	app.settings_back_button.pressed.emit()
	app.resume_game()
	check(app.page == "playing" and not paused, "resume after settings")
	app.return_to_worlds()
	await _pause_that_continues(app, settings, normal.id)
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "verification never captures pointer")
	root.remove_child(app)
	app.queue_free()
	await process_frame
	for menu in Settings.FILES:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(settings.file_path(menu)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture + ".worlds"))
	print("RESULT: %d pause settings checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
