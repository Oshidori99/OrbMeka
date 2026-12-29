extends SceneTree
# 0.0.4.16 : traits fins entre les lignes des menus ;
# Voler en sous-catégories repliables ; moins d'espace entre lignes, plus entre catégories.
const Essais = preload("res://tools/essais.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	Essais.du_test("layout_lines")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func settle() -> void:
	for index in range(4):
		await process_frame

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var fixture := "res://.godot/essais/tests/layout_lines/layout-lines.json"
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = Settings.new(fixture)
	app.catalog = load("res://scripts/world/world_catalog.gd").new(fixture + ".worlds")
	# 0.0.9.43 : ce test n'ouvre aucun monde : pas de lecture du monde en arrière-plan (app.gd _process). Fermés pendant qu'elle
	# finissait, les menus faisaient échouer la fermeture du moteur (erreur, blocage), surtout sur la machine lente de GitHub.
	app._world_asked = true
	root.add_child(app)
	current_scene = app
	await process_frame
	# Traits entre les lignes.
	app.show_page("settings")
	await settle()
	var walk_body: Node = app.setting_fields.walk_side.get_parent().get_parent()
	var lines: Array = walk_body.get_children().filter(func(node): return node is HSeparator)
	check(lines.size() == 2 and lines.all(func(line): return line.theme_type_variation == "OrbRowLine"), "a thin line between each Marche row")
	var back_block: Node = app.control_action_boxes.move_back
	check(back_block.get_index() > 0 and back_block.get_parent().get_child(back_block.get_index() - 1) is HSeparator, "lines between Contrôles rows (one block per action, 0.0.4.20)")
	var style: StyleBoxLine = app.menu_root.theme.get_stylebox("separator", "OrbRowLine")
	check(style.color.a > 0.1 and style.color.a < 0.4 and style.thickness == 1, "line discreet but visible")
	# Espacements.
	check(walk_body.get_theme_constant("separation") < 10 and app.CATEGORY_GAP > 22.0, "less space between rows, more between categories")
	# Voler en sous-catégories.
	check(app.ATTRIBUTE_CATEGORIES.Voler.groups.keys() == ["Normal", "Rapide", "Monter et descendre"], "Voler: Normal, Rapide, Monter et descendre")
	app.show_settings_section("attributes")
	app.show_settings_page("Voler")
	var titles: Array = app.settings_pages.attributes.Voler.box.find_children("*", "RichTextLabel", true, false).filter(func(label): return label.theme_type_variation == "OrbSubsection").map(func(label): return label.text)
	check(titles == ["Normal", "Rapide", "Monter et descendre"] and app.setting_fields.fly_run_forward.is_visible_in_tree() and app.setting_fields.fly_forward.is_visible_in_tree(), "Voler shows its three parts")
	root.remove_child(app)
	app.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture + ".worlds"))
	print("RESULT: %d layout checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
