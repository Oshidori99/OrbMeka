extends SceneTree
const Essais = preload("res://tools/essais.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	Essais.du_test("interface_info")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func escape() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	root.push_input(event)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var app: Control = load("res://scenes/main.tscn").instantiate()
	# Réglages par défaut isolés : jamais ceux du joueur (user://settings.json).
	app.settings = load("res://scripts/menus/user_settings.gd").new("res://.godot/essais/tests/interface_info/test-default-settings.json")
	# Textes complets (Synthèse des textes : +) : ce test vérifie tout leur contenu.
	app.settings.values.text_detail = "plus"
	# 0.0.9.2 : la liste d'essai repart de zéro à chaque lancement (ouvrir un monde l'enregistre désormais : versions
	# d'apparition des animaux), sinon le monde ajouté ci-dessous s'y trouverait deux fois.
	DirAccess.remove_absolute(ProjectSettings.globalize_path("res://.godot/essais/tests/interface_info/home-info-unused.json"))
	app.catalog = load("res://scripts/world/world_catalog.gd").new("res://.godot/essais/tests/interface_info/home-info-unused.json")
	app.catalog.worlds.append({"id": "test", "name": "Monde privé", "seed": 123456789, "generation": load("res://scripts/terrain/world_generation.gd").defaults()})
	root.add_child(app)
	current_scene = app
	var buttons: Array = app.pages.home.find_children("*", "Button", true, false).map(func(button): return button.text)
	check(buttons == ["Jouer", "Paramètres", "Aide et info", "Historique des versions", "Aller au launcher", "Quitter le jeu"], "home buttons appear in requested order (launcher and Quitter since 0.0.4, Aide et info since 0.1.1.3)")
	check(app.home_version.text == "v" + str(ProjectSettings.get_setting("application/config/version")), "home shows current project version")
	app.settings_button.pressed.emit()
	check(app.page == "settings" and app.settings_tabs.general.has_focus(), "settings opens with keyboard focus on the first side tab")
	check(app.pages.settings.get_child(0).text == "Paramètres" and app.setting_fields.size() == 60 and app.choice_buttons.has("grass_density") and app.choice_buttons.has("animal_animation"), "settings shows Paramètres with sixty fields (terrain distance and autosave minutes since 0.1.4, 33 attributes since 0.1.4.1: two reaches for Survival and three distances with the animals, mouse sensitivity and wheel speed (0.0.7.35), 7 volumes (music, effects and ambience since 0.0.8.69, general and animals since 0.1.2.2), 10 video with the far distance, the frame rate limit and the 3D resolution, 6 for the animals since 0.0.9.3: near, far and appearance, start and end) and the grass density and animal animation choices")
	check(app.pages.settings.find_children("*", "Button", true, false).back() == app.settings_back_button and not app.pages.settings.find_children("*", "Button", true, false).any(func(button): return button.text == "Appliquer"), "no Apply button, Return available")
	app.settings_back_button.pressed.emit()
	check(app.page == "home", "settings return button restores home")
	app.settings_button.pressed.emit()
	escape()
	check(app.page == "home", "Escape returns from settings to home")
	app.information_button.pressed.emit()
	check(app.page == "settings" and app.pages.settings.get_child(0).text == "Aide et info" and app.help_cards.is_visible_in_tree() and not app.settings_nav.is_visible_in_tree() and root.gui_get_focus_owner() == app.help_buttons.game_info, "home Aide et info: its cards alone, without the other settings (0.1.1.3)")
	app.help_buttons.game_info.pressed.emit()
	check(app.generation_info.is_visible_in_tree() and app.fold_entries.has("information:generation") and app.home_generation_text.text.contains("Chances par zone"), "Informations du jeu has a foldable Génération du monde (0.0.5.17)")
	for text in ["largeur 768 × longueur 768", "hauteur maximale 25", "plage de sable d'environ 21 m²", "Graine choisie à la création", "constructions et position sauvegardés"]:
		check(app.generation_info.text.contains(text), "general information includes: " + text)
	check(not app.generation_info.text.contains("Monde privé") and not app.generation_info.text.contains("123456789"), "home information contains no specific world name or seed")
	# « Retour » reste visible sous le texte, qui défile dans son cadre (comme Licences).
	for topic in ["game_info", "licences"]:
		app.open_help_topic(topic)
		for frame in range(8):
			await process_frame
		var bar: VScrollBar = app.menu_scroll.get_v_scroll_bar()
		check(bar.max_value <= bar.page + 1.0 and app.get_viewport_rect().encloses(app.settings_back_button.get_global_rect()), "« Retour » always visible in " + topic)
	app.open_help_topic("game_info")
	check(app.settings_scroll.is_ancestor_of(app.generation_info) and app.settings_scroll.get_v_scroll_bar().max_value > app.settings_scroll.size.y, "the text scrolls inside its frame")
	check(not is_instance_valid(app.active_world) and not paused and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "home screens do not start gameplay or capture pointer")
	await process_frame
	await process_frame
	var panel: Control = app.menu_panel
	var rect := panel.get_global_rect()
	check(rect.position.y >= 0 and rect.end.y <= 720, "information page fits 1280 by 720 viewport")
	app.settings_back_button.pressed.emit()
	check(app.help_cards.is_visible_in_tree() and app.pages.settings.get_child(0).text == "Aide et info", "Retour: back to the cards")
	app.settings_back_button.pressed.emit()
	check(app.page == "home" and root.gui_get_focus_owner() == app.information_button, "then home, on the same button")
	app.settings_button.pressed.emit()
	check(app.pages.settings.get_child(0).text == "Paramètres" and app.settings_nav.is_visible_in_tree(), "Paramètres is whole again")
	app.settings_back_button.pressed.emit()
	app.information_button.pressed.emit()
	escape()
	check(app.page == "home", "Escape returns from information to home")
	app.play_button.pressed.emit()
	check(app.page == "worlds" and app.world_list.item_count == 1 and app.world_list.get_item_text(0) == "Monde privé", "Play still opens named-world list")
	check(not app.list_message.text.contains("128") and app.get("world_details") == null, "generation details removed from world list")
	check(not app.open_button.disabled and not app.rename_button.disabled and not app.delete_button.disabled and is_instance_valid(app.new_world_button), "world actions are retained")
	app.open_button.pressed.emit()
	app.finish_loading()
	check(app.page == "playing" and app.active_world.terrain_seed == 123456789, "selected world still opens")
	app.pause_game()
	app.info_button.pressed.emit()
	check(app.page == "world_info" and paused and app.info_text.text.contains("123456789"), "pause information still describes actual world")
	app.return_to_worlds()
	root.remove_child(app)
	app.queue_free()
	await process_frame
	print("RESULT: %d home/interface checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
