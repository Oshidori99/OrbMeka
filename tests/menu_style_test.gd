extends SceneTree
# 0.0.2.12-0.0.2.13 : thème commun, fond 3D « vitrine » de l'accueil, pause semi-transparente,
# point de vue posé sur une tour, boutons-icônes, menus larges.
const Essais = preload("res://tools/essais.gd")
const UiTheme = preload("res://scripts/menus/ui_theme.gd")
const CarnetUI = preload("res://scripts/items/carnet_ui.gd")
const Carnet = preload("res://scripts/items/carnet.gd")
const MenuShowcase = preload("res://scripts/menus/menu_showcase.gd")
const CharacterPreview = preload("res://scripts/player/character_preview.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	Essais.du_test("menu_style")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _inside(rect: Rect2, view: Rect2) -> bool:
	return view.grow(1).encloses(rect)

# 0.1.2.3 (#375) : contrastes calculés des boutons (les plus petits de tous les cas donnés) ; « backs » : ce qu'il y a derrière.
func _check_buttons(name: String, box: Callable, ink: Callable, backs: Array) -> void:
	var normal: StyleBoxFlat = box.call("normal")
	var hover: StyleBoxFlat = box.call("hover")
	var chosen: StyleBoxFlat = box.call("pressed")
	var chosen_hover: StyleBoxFlat = box.call("hover_pressed")
	var disabled: StyleBoxFlat = box.call("disabled")
	var edge := 99.0
	var grey := 99.0
	for back: Color in backs:
		edge = minf(edge, UiTheme.contrast(normal.border_color, back))
		grey = minf(grey, UiTheme.contrast(ink.call("font_disabled_color"), back.blend(disabled.bg_color)))
	check(edge >= 3.0, "%s: the edge of a button shows on its panel (%.2f)" % [name, edge])
	var picked := minf(UiTheme.contrast(chosen.border_color, normal.bg_color), UiTheme.contrast(chosen_hover.border_color, normal.bg_color))
	check(picked >= 3.0 and chosen.border_width_top >= 3 and chosen_hover.border_width_top >= 3 and normal.border_width_top == 1 and hover.border_width_top == 1, "%s: chosen button, thick edge, %.2f against a normal one" % [name, picked])
	# Ocre ou sable contre violet : le rouge dépasse le bleu, et l'inverse pour les autres.
	check([chosen, chosen_hover].all(func(each): return each.bg_color.r > each.bg_color.b + 0.2) and [normal, hover].all(func(each): return each.bg_color.b > each.bg_color.r + 0.1) and hover.bg_color != normal.bg_color, "%s: chosen, another colour, even under the mouse" % name)
	var text := 99.0
	for pair in [["font_color", normal], ["font_hover_color", hover], ["font_focus_color", normal], ["font_pressed_color", chosen], ["font_hover_pressed_color", chosen_hover]]:
		text = minf(text, UiTheme.contrast(ink.call(pair[0]), pair[1].bg_color))
	check(text >= 4.5 and grey >= 4.5, "%s: texts readable (%.2f, greyed %.2f)" % [name, text, grey])
	var margin: Vector2 = normal.get_minimum_size()
	check([hover, chosen, chosen_hover, disabled].all(func(each): return each.get_minimum_size() == margin), "%s: nothing moves when chosen" % name)

func _check_all_buttons() -> void:
	for mode: String in UiTheme.MODES:
		var theme := UiTheme.build(1.0, mode)
		var colors := UiTheme.palette(mode)
		# Le panneau devant un fond moyen, puis ses deux encadrés, l'un dans l'autre.
		var panel := Color(0.4, 0.4, 0.4).blend(colors.panel)
		var inset := panel.blend(colors.inset)
		for type in ["Button", "OrbTab"]:
			_check_buttons("%s, %s" % [mode, type], func(state): return theme.get_stylebox(state, type), func(color): return theme.get_color(color, type if theme.has_color(color, type) else "Button"), [inset, inset.blend(colors.inset)])
		check(theme.get_stylebox("selected", "ItemList").border_width_top >= 3 and UiTheme.contrast(theme.get_color("font_selected_color", "ItemList"), theme.get_stylebox("selected", "ItemList").bg_color) >= 4.5, mode + ": the chosen world shows like a chosen button")
	var game := UiTheme.game_theme()
	_check_buttons("in the game", func(state): return game.get_stylebox(state, "Button"), func(color): return game.get_color(color, "Button"), [Color(0.13, 0.1, 0.25), Color(0.12, 0.1, 0.23)])
	check(game == UiTheme.game_theme() and UiTheme.game_box("pressed") == game.get_stylebox("pressed", "Button"), "styles made once and shared")
	check(game.get_stylebox("normal", "Button").get_minimum_size() == ThemeDB.get_default_theme().get_stylebox("normal", "Button").get_minimum_size(), "same margins as before: sizes unchanged")
	# Le carnet : une seule case choisie, jamais pâle ; celles de plus tard restent lisibles.
	var ui := CarnetUI.new()
	ui.setup(Carnet.new(), 1.0)
	root.add_child(ui)
	ui.open()
	ui.choose("hache")
	var chosen: Array = ui.shown_nodes().filter(func(entry): return ui.tiles[entry.id].button_pressed)
	check(chosen.size() == 1 and chosen[0].id == "hache" and ui.tiles.hache.modulate.a == 1.0 and ui.tiles.hache.get_theme_stylebox("pressed").border_width_top >= 3, "notebook: only the chosen square is marked, never pale")
	ui.choose_tab("fabrication")
	check(ui.tab_buttons.fabrication.button_pressed and not ui.tab_buttons.commandes.button_pressed, "notebook: the open tab stays marked when clicked again")
	var page := Color(0.09, 0.075, 0.18)
	var pale := page.blend(Color(UiTheme.BUTTON, CarnetUI.LATER_ALPHA))
	var later := UiTheme.contrast(pale.blend(Color(ui.tiles.fendre.get_theme_color("font_color"), CarnetUI.LATER_ALPHA)), pale)
	check(later >= 4.5, "notebook: what comes later is paler but readable (%.2f)" % later)
	ui.queue_free()

func _run() -> void:
	root.size = Vector2i(1280, 720)
	_check_all_buttons()
	var app: Control = load("res://scenes/main.tscn").instantiate()
	# Réglages par défaut isolés : jamais ceux du joueur (user://settings.json).
	app.settings = load("res://scripts/menus/user_settings.gd").new("res://.godot/essais/tests/menu_style/test-default-settings.json")
	# 0.0.9.2 : la liste d'essai repart de zéro à chaque lancement (ouvrir un monde l'enregistre désormais : versions
	# d'apparition des animaux), sinon le monde ajouté ci-dessous s'y trouverait deux fois.
	DirAccess.remove_absolute(ProjectSettings.globalize_path("res://.godot/essais/tests/menu_style/style-test-unused.json"))
	app.catalog = load("res://scripts/world/world_catalog.gd").new("res://.godot/essais/tests/menu_style/style-test-unused.json")
	app.catalog.worlds.append({"id": "style-test", "name": "Mon monde", "seed": 123})
	root.add_child(app)
	current_scene = app
	await process_frame
	# Thème commun.
	check(app.menu_root.theme != null and app.shortcut_hints is Label and app.shortcut_hints.text.begins_with("F1 : Retour aux mondes
F3 : "), "menus share one theme; in-game shortcuts F1, F3 are plain text (no F2 since 0.0.5.11)")
	var alpha: float = app.menu_panel.get_theme_stylebox("panel").bg_color.a
	check(alpha > 0.4 and alpha < 0.75, "menu panel is see-through but readable")
	for key in app.pages:
		var title: RichTextLabel = app.pages[key].get_child(0)
		check(title.theme_type_variation == "OrbTitle", "page title uses common style: " + key)
	check(not app.play_button.has_theme_font_size_override("font_size"), "buttons take their size from the theme")
	# Fond 3D de l'accueil.
	var showcase: Node3D = app.showcase
	check(showcase.is_inside_tree() and showcase.camera.is_current(), "home shows the 3D showcase with its own camera")
	# 0.0.7.20 : à la première image, seulement ciel, orbe et caméra ; le sol, les personnages et les arbres ensuite.
	check(showcase.runners.is_empty() and showcase.find_children("*", "MultiMeshInstance3D", true, false).is_empty(), "showcase ground built after the first image")
	showcase.finish_building()
	# 0.1.2.4 : le monde de test en fond : tout ce que son terrain annonce est là (compté dans ses listes, jamais recopié).
	var told := {"Arbre": 0, "Rocher": 0, "Cailloux": 0, "Plantes": 0}
	for x in range(-showcase.terrain.half_zones, showcase.terrain.half_zones):
		for z in range(-showcase.terrain.half_zones, showcase.terrain.half_zones):
			told.Arbre += showcase.terrain.trees_in_zone(Vector2i(x, z)).size()
			told.Rocher += showcase.terrain.rocks_in_zone(Vector2i(x, z)).size()
			told.Cailloux += showcase.terrain.pebbles_in_zone(Vector2i(x, z)).size()
			told.Plantes += showcase.terrain.plants_in_zone(Vector2i(x, z)).size()
	var shown := {}
	for name: String in told:
		shown[name] = 0
		for node in showcase.find_children(name + "*", "GeometryInstance3D", true, false):
			shown[name] += node.multimesh.instance_count if node is MultiMeshInstance3D else 1
	check(showcase.terrain.get_script().resource_path.ends_with("test_terrain.gd") and shown == told and told.values().min() > 0, "home shows the whole test world %s, told %s" % [shown, told])
	check(showcase.find_children("Cailloux*", "MultiMeshInstance3D", true, false).size() <= 7, "pebbles drawn in series")
	check(showcase.find_children("Eau*", "MeshInstance3D", true, false).size() == 1, "its pond has water")
	check(showcase.FLAT_SPOTS == load("res://scripts/world/world.gd").flat_spots(), "same ground as the test world one plays in")
	check(showcase.get_children().any(func(node): return node.has_meta("tile")), "showcase shows the game's flat lawn (0.0.5.5)")
	# 0.0.3.23 : trois nouveautés (trop de personnages pour les montrer tous) ; 0.0.3.25 : elles courent.
	check(showcase.runners.size() >= 2 and showcase.runners.size() <= 3 and showcase.runner_ids.all(func(id): return CharacterPreview.CHARACTERS.has(id) or (id.begins_with("res://assets/animals/") and ResourceLoader.exists(id))), "showcase shows 2 or 3 characters of the menu (0.0.9.6 : or animals of the world)")
	# 0.0.8.87 : l'Homme et la Femme, refaits dans Blender.
	check(showcase.runner_ids == showcase.NEWS_RUNNERS.map(func(runner): return runner[0]) and showcase.runners.all(func(runner): return not runner.find_children("*", "MeshInstance3D", true, false).is_empty()), "new characters run with their Blender models")
	var start_x: float = showcase.runners[0].position.x
	showcase._process(0.4)
	check(not is_equal_approx(showcase.runners[0].position.x, start_x), "characters run")
	check(app.news_label.text == MenuShowcase.NEWS_TEXT and app.news_label.is_visible_in_tree(), "home shows the version news")
	check(MenuShowcase.NEWS_VERSION == ProjectSettings.get_setting("application/config/version"), "showcase news matches project version")
	var start_basis: Basis = showcase.camera.basis
	var start_position: Vector3 = showcase.camera.position
	showcase._process(3.0)
	check(not showcase.camera.basis.is_equal_approx(start_basis), "showcase camera turns slowly")
	check(showcase.camera.position.is_equal_approx(start_position), "showcase viewpoint stays in place (no flying)")
	check(is_equal_approx(showcase.camera.position.y, showcase.EYE_HEIGHT) and showcase.EYE_HEIGHT > 10.0, "viewpoint high enough to see over the test world")
	# 0.0.9.35 : une matière coupée net (la fourrure de Nekoshi) n'est pas du verre.
	check(showcase.find_children("*", "MeshInstance3D", true, false).filter(func(mesh): return mesh.material_override is BaseMaterial3D and not mesh.material_override.transparency in [BaseMaterial3D.TRANSPARENCY_DISABLED, BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR]).is_empty(), "showcase shows no glass (not in the game yet)")
	# Boutons-icônes de Mes mondes.
	for button in [app.new_world_button, app.rename_button, app.duplicate_button, app.world_settings_button, app.delete_button]:
		check(button.text.length() <= 2 and not button.tooltip_text.is_empty(), "icon button with tooltip: " + button.tooltip_text)
	check(app.delete_button.tooltip_text == "Supprimer" and app.rename_button.tooltip_text == "Renommer", "icons keep their action names")
	# Vitrine : au sol sur leur rangée devant le nombre (0.1.1.1 ; à l'écran : accueil_serie_test), tournées vers où elles vont.
	var in_lane := true
	var turned := {}
	var heights := []
	for step in range(80):
		# En mètres vers la droite de la caméra.
		var side := func(runner: Node3D) -> float: return (Vector2(runner.position.x, runner.position.z) - showcase.EYE).dot(showcase.RIGHT)
		var before: Array = showcase.runners.map(side)
		showcase._process(0.05)
		for index in range(showcase.runners.size()):
			var runner: Node3D = showcase.runners[index]
			var now: float = side.call(runner)
			heights.append(runner.position.y)
			in_lane = in_lane and absf(runner.position.y - showcase.terrain.height_at(runner.position.x, runner.position.z)) < 0.3 and now >= showcase.RUN_FROM - 0.01 and now <= showcase.RUN_TO + 0.01
			var moved: float = now - before[index]
			# Hors des demi-tours (une image peut aller au bout puis revenir).
			var far_from_ends: bool = minf(now, before[index]) > showcase.RUN_FROM + 0.25 and maxf(now, before[index]) < showcase.RUN_TO - 0.25
			if far_from_ends and absf(moved) > 0.01:
				# Le modèle regarde vers son +Z.
				turned[signf(moved) == signf(Vector2(runner.basis.z.x, runner.basis.z.z).dot(showcase.RIGHT))] = true
	check(in_lane, "runners stay on the free grass lane, on the ground")
	check(heights.max() - heights.min() < 0.3, "no more flying (0.0.7.20)")
	check(turned.has(true) and not turned.has(false), "runners face where they run")
	check(app.backdrop.material.get_shader_parameter("blur") == 0.0, "home backdrop keeps the 3D scene sharp")
	check(not app.backdrop.material.shader.code.contains("hint_screen_texture"), "home veil does not copy the screen every image (0.0.7.23)")
	# Pause semi-transparente.
	app.open_world("style-test")
	check(not showcase.is_inside_tree() and app.active_world.player.camera.is_current(), "world replaces the showcase while playing")
	app.pause_game()
	await process_frame
	check(app.menu_root.visible and app.backdrop.material.get_shader_parameter("blur") > 0.0, "pause blurs the world behind")
	check(app.backdrop.material.shader.code.contains("hint_screen_texture") or (app.frozen_texture != null and app.get_viewport().disable_3d), "pause: the blur reads the world behind (0.0.7.24 : a frozen picture, 3D stopped, when the screen can be read)")
	var tint: Color = app.backdrop.material.get_shader_parameter("tint")
	check(tint.a > 0.2 and tint.a < 0.8, "pause darkens the world without hiding it")
	app.return_to_worlds()
	check(not app.get_viewport().disable_3d and app.frozen_texture == null, "leaving the pause: 3D drawn again")
	await process_frame
	check(showcase.is_inside_tree() and showcase.camera.is_current(), "showcase returns with the world list")
	# Toutes tailles de fenêtre.
	for window_size in [Vector2i(800, 450), Vector2i(1920, 1080), Vector2i(2560, 1080), Vector2i(800, 900)]:
		root.size = window_size
		for page_name in ["home", "worlds", "create", "settings", "game_info", "history"]:
			app.show_page("settings" if page_name == "game_info" else page_name)
			if page_name == "game_info":
				app.open_help()
				app.open_help_topic("game_info")
			await process_frame
			await process_frame
			var view: Rect2 = root.get_visible_rect()
			check(_inside(app.menu_panel.get_global_rect(), view), "%s fits at %dx%d" % [page_name, window_size.x, window_size.y])
	root.remove_child(app)
	app.queue_free()
	await process_frame
	print("RESULT: %d style checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
