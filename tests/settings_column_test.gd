extends SceneTree
# 0.1.2.1 (#424) : Paramètres : un clic sur un dossier remplace la colonne de gauche par « ← Retour », le nom du dossier et ses
# sous-menus ; Retour et le nom restent fixes en haut ; Échap fait comme Retour ; aucun réglage perdu.
const Essais = preload("res://tools/essais.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const Controls = preload("res://scripts/menus/controls.gd")
const PAGES := {
	"world": ["Partie", "Jour et nuit"],
	"general": ["Textes", "Sauvegarde", "Survie", "Mondes"],
	"video": ["Écran", "Qualité", "Distances", "Herbe et ombres", "Images par seconde", "Animaux", "Lumière", "Carte", "Menus"],
	"sound": ["Volumes", "Appareil", "Sous l'eau et en grotte"],
	"controls": ["Souris", "Toutes les touches", "Mouvements", "Blocs", "Inventaire", "Vitesses", "Raccourcis", "Modes"],
	"attributes": ["Saut", "Blocs", "Marche", "Courir", "Se baisser", "Voler", "Changer de vitesse", "Vue", "Entités"],
}
const CommandPanel = preload("res://scripts/menus/commands/command_panel.gd")
const UiTheme = preload("res://scripts/menus/ui_theme.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	Essais.du_test("settings_column")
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

func press(keycode: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = down
		root.push_input(event)
	await process_frame

func settle() -> void:
	for index in range(4):
		await process_frame

# 0.1.3.10 (#446) : « Tout voir » : la flèche à droite d'un dossier montre tous ses sous-menus sur une page, avec les mêmes réglages.
func _all(app: Control, settings: RefCounted) -> void:
	app.show_page("settings")
	await settle()
	check(app.ALL_ARROW == CommandPanel.ALL_ARROW and app.ALL_TIP == CommandPanel.ALL_TIP, "the same arrow and the same name as in the command panel")
	check(app.settings_arrows.keys() == ["general", "video", "sound", "attributes"], "an arrow for the four folders only")
	for section in app.settings_arrows:
		var arrow: Button = app.settings_arrows[section]
		var pages: Dictionary = app.settings_pages[section]
		var fields: int = app.settings_sections[section].find_children("*", "HSlider", true, false).size()
		arrow.pressed.emit()
		await settle()
		check(app.settings_all and app.settings_main.visible and arrow.button_pressed and app.settings_tabs[section].button_pressed and pages.values().all(func(entry): return entry.box.is_visible_in_tree()), "%s: every sub-menu on one page, the normal column stays" % section)
		check(app.settings_sections[section].find_children("*", "HSlider", true, false).size() == fields, "%s: the same bars, no double" % section)
		var images: Array = app._all_marks[section].map(func(mark): return mark if mark is TextureRect else mark.get_child(0) if mark.get_child_count() > 0 else null).filter(func(mark): return mark != null)
		check(images.map(func(image): return image.texture) == pages.values().map(func(entry): return entry.tab.icon) and app._all_marks[section].filter(func(mark): return mark is HSeparator).size() == pages.size() - 1 and app._all_marks[section].all(func(mark): return mark.is_visible_in_tree()), "%s: the image of each one, thin lines between them" % section)
		app.settings_tabs[section].pressed.emit()
		check(not app.settings_all and not arrow.button_pressed and app.settings_entered == section and app._all_marks[section].all(func(mark): return not mark.visible) and pages.values().filter(func(entry): return entry.box.visible).size() == 1, "%s: its name still opens its sub-menus" % section)
		app.leave_settings_section()
	# Une valeur changée dans « Tout voir » est celle du sous-menu.
	app.settings_arrows.attributes.pressed.emit()
	app.setting_sliders.walk_forward.value = 7.0
	app.show_settings_section("attributes")
	app.show_settings_page("Marche")
	check(settings.values.walk_forward == 7.0 and app.setting_sliders.walk_forward.is_visible_in_tree() and app.setting_fields.walk_forward.text == Settings.field_text("walk_forward", 7.0), "a value changed there is the one of the sub-menu")
	app.reset_setting("walk_forward")
	# Le panneau de commandes et retour.
	app.show_all_settings("video")
	var place: Dictionary = app.settings_place()
	app.show_page("home")
	app.return_to_settings(place)
	check(app.settings_all and app.settings_arrows.video.button_pressed and app.settings_pages.video.Menus.box.visible, "back from the commands: still « Tout voir »")
	# Au clavier : à droite du nom, Entrée, à droite dans les réglages ; Échap ferme les Paramètres.
	app.show_page("settings")
	await settle()
	check(not app.settings_all, "opened again: the normal page")
	app.settings_tabs.video.grab_focus()
	await press(KEY_RIGHT)
	check(app.settings_arrows.video.has_focus(), "keyboard: right of the name, its arrow")
	await press(KEY_ENTER)
	await settle()
	check(app.settings_all and app.settings_section == "video" and app.settings_arrows.video.has_focus(), "keyboard: Enter opens « Tout voir »")
	await press(KEY_ENTER)
	check(app.settings_all and app.settings_arrows.video.button_pressed, "keyboard: Enter again changes nothing")
	await press(KEY_DOWN)
	check(app.settings_arrows.sound.has_focus(), "keyboard: down, the next arrow")
	await press(KEY_UP)
	await press(KEY_RIGHT)
	var focused := root.gui_get_focus_owner()
	check(focused != null and app.settings_sections.video.is_ancestor_of(focused), "keyboard: right again goes into the settings")
	escape()
	check(app.page == "home", "keyboard: Escape closes the settings")

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var fixture := "res://.godot/essais/tests/settings_column/settings-column.json"
	var settings := Settings.new(fixture)
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = settings
	app.catalog = load("res://scripts/world/world_catalog.gd").new(fixture + ".worlds")
	app._world_asked = true
	root.add_child(app)
	current_scene = app
	app.show_page("settings")
	await settle()
	check(app.settings_main.visible and app.settings_entered.is_empty() and not app.settings_column_back.visible and app.choice_buttons.text_detail.default.is_visible_in_tree(), "opens on the normal column, with the first page on the right")
	var seen := {}
	for section in PAGES:
		app.settings_tabs[section].pressed.emit()
		var pages: Dictionary = app.settings_pages[section]
		check(pages.keys() == PAGES[section] and not app.settings_main.visible and app.settings_columns[section].visible and app.settings_column_back.visible, "%s: its sub-menus take the place of the column" % section)
		check(app.settings_column_title.text == app.SETTINGS_SECTIONS[section] and app.settings_page == PAGES[section][0] and pages[PAGES[section][0]].box.visible, "%s: its name, and its first sub-menu already open" % section)
		check(app.settings_column_title.get_index() == app.settings_column_back.get_index() + 1 and app.settings_nav_scroll.get_index() == app.settings_column_title.get_index() + 1, "%s: Retour, the name just below, then the sub-menus" % section)
		var alone := true
		for page_name in pages:
			pages[page_name].tab.pressed.emit()
			await process_frame
			for each in pages:
				alone = alone and pages[each].box.visible == (pages[each].box == pages[page_name].box) and pages[each].tab.button_pressed == (each == page_name)
			for group in [app.setting_fields, app.choice_buttons, app.choice_switches, app.control_buttons, app.control_option_buttons]:
				for key in group:
					var node: Variant = group[key] if group[key] is Control else (group[key].values()[0] if not group[key].is_empty() else null)
					if node != null and node.is_visible_in_tree():
						seen[key] = true
		check(alone, "%s: one sub-menu shown at a time" % section)
		app.settings_column_back.pressed.emit()
		check(app.settings_main.visible and not app.settings_columns[section].visible and app.page == "settings" and app.settings_section == section, "%s: Retour brings the normal column back" % section)
	# Aucun réglage perdu : chacun se voit dans un sous-menu (hors mode développeur : le début des barres et l'apparition des animaux).
	var hidden := Settings.RANGES.values().map(func(spec): return spec.start) + Settings.RANGES.keys().filter(func(key): return Settings.RANGES[key].get("developer", false))
	var lost: Array = (Settings.SPECS.keys() + Settings.CHOICES.keys() + Controls.ACTIONS.keys() + Controls.OPTIONS.keys()).filter(func(key): return not seen.has(key) and not key in hidden and not key in ["character", "skin", "pause_continues"])
	check(lost.is_empty(), "every setting and key is in a sub-menu; missing: %s" % [lost])
	check(app.setting_categories.values().all(func(keys): return keys.all(func(key): return app.setting_resets.has(key))), "every setting keeps its ↻")
	# ↻ d'une catégorie avec la qualité : tout le préréglage, aussi dans les autres sous-menus.
	app._choose("quality", "beauty")
	app.reset_category("Qualité")
	check(settings.values.quality == Settings.choice_default("quality") and settings.values.shadows == Settings.choice_default("shadows"), "↻ of Qualité: back to the default quality, not Personnalisé")
	app._choose("quality", "beauty")
	app.reset_setting("quality")
	check(settings.values.quality == Settings.choice_default("quality"), "↻ of the quality line too")
	# Saisie refusée, puis un autre sous-menu : le reste s'enregistre toujours.
	app.show_settings_section("video")
	app.show_settings_page("Distances")
	app.setting_fields.view_distance.text = "abc"
	app.setting_fields.view_distance.text_changed.emit("abc")
	app.show_settings_page("Carte")
	app._choose("show_coords", "off" if settings.values.show_coords == "on" else "on")
	check(app.settings_message.text == "Enregistré." and app.setting_fields.view_distance.text != "abc", "a refused entry does not block the other sub-menus")
	# Touches : un sous-menu par partie, dans la même liste ; la recherche seulement dans « Toutes les touches ».
	app.show_settings_section("controls")
	app.show_settings_page("Toutes les touches")
	app.controls_search.text = "Avancer"
	app.controls_search.text_changed.emit("Avancer")
	check(app.controls_search.is_visible_in_tree() and app.control_buttons.move_forward.is_visible_in_tree() and not app.control_buttons.jump.is_visible_in_tree(), "search in « Toutes les touches »")
	app.show_settings_page("Mouvements")
	check(not app.controls_search.is_visible_in_tree() and app.control_buttons.jump.is_visible_in_tree() and not app.control_buttons.inventory.is_visible_in_tree(), "« Mouvements »: all its keys, no search left over")
	app.show_settings_page("Raccourcis")
	check(app.control_menu_buttons.Pause.is_visible_in_tree() and not app.control_buttons.jump.is_visible_in_tree(), "« Raccourcis » also shows Échap")
	app.controls_search.text = ""
	# Échap : d'abord la colonne normale, puis la sortie. Bouton du bas : la sortie tout de suite.
	escape()
	check(app.page == "settings" and app.settings_main.visible, "Escape in a sub-menu: like Retour")
	escape()
	check(app.page == "home", "Escape again: closes the settings")
	app.show_page("settings")
	app.show_settings_section("video")
	check(app.settings_back_button.text == "Fermer les Paramètres", "the bottom button says it closes")
	app.settings_back_button.pressed.emit()
	check(app.page == "home", "the bottom button closes from a sub-menu")
	app.show_page("settings")
	check(app.settings_main.visible and app.settings_section == "general", "opened again: the normal column")
	# 0.1.2.3 (#429) : le dossier Son au clavier : flèches et Entrée, puis à droite dans le contenu.
	await settle()
	for step in range(2):
		await press(KEY_DOWN)
	check(app.settings_tabs.sound.has_focus(), "keyboard: Son is two steps below Paramètres généraux")
	await press(KEY_ENTER)
	await settle()
	var sound: Dictionary = app.settings_pages.sound
	check(app.settings_entered == "sound" and sound.Volumes.tab.has_focus(), "keyboard: Enter opens Son on Volumes")
	await press(KEY_RIGHT)
	var focused := root.gui_get_focus_owner()
	check(focused != null and sound.Volumes.box.is_ancestor_of(focused), "keyboard: right goes into the volumes")
	sound.Volumes.tab.grab_focus()
	for page_name in ["Appareil", "Sous l'eau et en grotte"]:
		await press(KEY_DOWN)
		await press(KEY_ENTER)
		await settle()
		check(app.settings_page == page_name and sound[page_name].box.is_visible_in_tree() and sound[page_name].tab.has_focus(), "keyboard: down, Enter: " + page_name)
	escape()
	check(app.settings_main.visible and app.settings_tabs.sound.has_focus(), "keyboard: Escape goes back to Son")
	# Dossiers sans sous-menus : la colonne ne change pas.
	for section in ["character", "help"]:
		app.settings_tabs[section].pressed.emit()
		check(app.settings_main.visible and app.settings_sections[section].visible, "%s: opens directly" % section)
	app.open_help_topic("licences")
	check(app.settings_back_button.text == "Retour", "in a help topic, the bottom button goes back to the cards")
	app.settings_back_button.pressed.emit()
	check(app.help_cards.is_visible_in_tree() and app.settings_back_button.text == "Fermer les Paramètres", "back to the cards")
	await _all(app, settings)
	# Retour, le nom et le bouton du bas : toujours visibles, à la même place, même tout en bas d'une longue page.
	for look in [[Vector2i(1280, 720), "13"], [Vector2i(800, 450), "13"], [Vector2i(1280, 720), "27"]]:
		root.size = look[0]
		app.settings.values.text_px = float(look[1])
		app.apply_layout()
		app.show_page("settings")
		app.show_settings_section("controls")
		await settle()
		var back: Rect2 = app.settings_column_back.get_global_rect()
		app.show_settings_page("Toutes les touches")
		await settle()
		app.settings_scroll.scroll_vertical = 100000
		app.settings_nav_scroll.scroll_vertical = 100000
		await settle()
		var view := Rect2(Vector2.ZERO, app.get_viewport().get_visible_rect().size).grow(1.0)
		var fixed: Array = [app.settings_column_back, app.settings_column_title, app.settings_back_button]
		check(app.settings_scroll.scroll_vertical > 500 and fixed.all(func(node): return view.encloses(node.get_global_rect())), "%s, text %s: Retour, the name and the bottom button stay in sight" % look)
		check(app.settings_column_back.get_global_rect().is_equal_approx(back), "%s, text %s: Retour does not move" % look)
		# 0.1.2.3 (#429) : Son : rien ne sort de la fenêtre ni de la colonne.
		var out := []
		for page_name in app.settings_pages.sound:
			app.show_settings_section("sound")
			app.show_settings_page(page_name)
			await settle()
			var nav: Rect2 = app.settings_nav.get_global_rect().grow(1.0)
			for node in [app.menu_panel, app.settings_column_back, app.settings_column_title, app.settings_back_button]:
				if not view.encloses(node.get_global_rect()):
					out.append([page_name, node.get_global_rect()])
			for entry in app.settings_pages.sound.values():
				var rect: Rect2 = entry.tab.get_global_rect()
				if rect.position.x < nav.position.x or rect.end.x > nav.end.x:
					out.append([page_name, entry.tab.text, rect])
		var entered: float = app.settings_nav.size.x
		app.leave_settings_section()
		await settle()
		# Seule la petite barre de défilement de la colonne peut changer sa largeur (comme avant).
		check(absf(app.settings_nav.size.x - entered) <= app.settings_nav_scroll.get_v_scroll_bar().size.x, "%s, text %s: the column keeps its width in a folder" % look)
		for section in app.settings_arrows:
			app.show_all_settings(section)
			await settle()
			for node in [app.menu_panel, app.settings_back_button]:
				if not view.encloses(node.get_global_rect()):
					out.append(["Tout voir", section, node.get_global_rect()])
		for tab in app.settings_tabs.values().filter(func(each): return each.visible) + app.settings_arrows.values():
			if tab.get_global_rect().end.x > app.settings_nav.get_global_rect().end.x + 1.0:
				out.append([tab.text, tab.get_global_rect()])
		check(out.is_empty(), "%s, text %s: Son stays inside the window and the column; outside: %s" % [look[0], look[1], out])
	# 0.1.3.10 : un nom sélectionné dans une case de texte se lit dans les trois thèmes.
	for mode in ["default", "dark", "light"]:
		var colors: Dictionary = UiTheme.palette(mode)
		var theme: Theme = UiTheme.build(1.0, mode)
		var field: Color = colors.field
		var under: Color = field.blend(theme.get_color("selection_color", "LineEdit"))
		check(theme.has_color("font_selected_color", "LineEdit") and UiTheme.contrast(theme.get_color("font_selected_color", "LineEdit"), under) >= 4.5, "%s: a selected name stays readable" % mode)
	root.remove_child(app)
	app.queue_free()
	await process_frame
	for menu in Settings.FILES:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(settings.file_path(menu)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture + ".worlds"))
	print("RESULT: %d settings column checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
