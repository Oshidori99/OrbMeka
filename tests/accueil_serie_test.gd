extends SceneTree
# 0.1.1.1 (#417) : le décor de la série à l'accueil : « 0.1 » en pierre, deux lignes pâles dessous (0.1.2.4 : plus de frise d'images) ;
# toujours visible à côté du menu (aux deux bouts du tour de tête de la caméra), Nekoshi et l'écureuil devant.
const Essais = preload("res://tools/essais.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	Essais.du_test("accueil_serie")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

# Rectangle à l'écran d'un objet 3D (les huit coins de sa boîte).
func seen(camera: Camera3D, node: VisualInstance3D) -> Rect2:
	var box := node.get_aabb()
	var rect := Rect2(camera.unproject_position(node.global_transform * box.get_endpoint(0)), Vector2.ZERO)
	for corner in range(1, 8):
		rect = rect.expand(camera.unproject_position(node.global_transform * box.get_endpoint(corner)))
	return rect

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = load("res://scripts/menus/user_settings.gd").new("res://.godot/essais/tests/accueil_serie/accueil-serie-test-reglages.json")
	app.catalog = load("res://scripts/world/world_catalog.gd").new("res://.godot/essais/tests/accueil_serie/accueil-serie-test-mondes.json")
	root.add_child(app)
	current_scene = app
	await process_frame
	await process_frame
	var home: Node3D = app.showcase
	check(home.get_node_or_null("SerieNombre") == null, "rien de lourd à la première image : le décor vient ensuite")
	home.set_process(false)
	home.finish_building()
	var number: MeshInstance3D = home.get_node_or_null("SerieNombre")
	var texts: Array = home.find_children("SerieTexte*", "Label3D", true, false)
	check(number != null and number.mesh.get_surface_count() == 1 and number.mesh.surface_get_array_len(0) < 1500, "le nombre : un seul objet, une seule matière, léger")
	var signs := true
	for sign in home.SERIES_NUMBER:
		signs = signs and home.STONE_SIGNS.has(sign)
	check(signs, "chaque signe du nombre a sa forme en pierre")
	check(texts.map(func(text): return text.text) == [home.SERIES_TITLE, home.SERIES_NAME] and texts.all(func(text): return text.modulate.a < 0.9), "le titre puis le nom de la série, en pâle")
	check(home.find_children("*", "Sprite3D", true, false).is_empty(), "plus de frise d'images")
	# Posé au sol, et sans animation (photo de l'accueil sur un petit PC).
	var foot: Vector3 = number.position
	check(absf(foot.y - home.terrain.height_at(foot.x, foot.z)) < 1.0, "le nombre est posé sur le sol")
	var places: Array = ([number] + texts).map(func(node): return node.global_transform)
	home._process(1.7)
	check(places == ([number] + texts).map(func(node): return node.global_transform), "le décor ne bouge pas : juste aussi dans l'image fixe")
	# Visible à côté du menu, au milieu et aux deux bouts du tour de tête, sur chaque forme d'écran.
	# 0.1.2.4 : et aucun arbre ni rocher du monde de test devant eux.
	var solids: Array = home.find_children("Arbre*", "MeshInstance3D", true, false) + home.find_children("Rocher*", "MeshInstance3D", true, false)
	for size in [Vector2i(1024, 768), Vector2i(1280, 800), Vector2i(1720, 720), Vector2i(1920, 1080), Vector2i(1280, 720)]:
		root.size = size
		for index in range(4):
			await process_frame
		var view := Rect2(Vector2.ZERO, home.get_viewport().get_visible_rect().size)
		var menu: Rect2 = app.menu_panel.get_global_rect()
		var aside := true
		var clear := solids.size() > 1
		for part in [0.0, 0.25, 0.75]:
			home.elapsed = TAU / home.PAN_SPEED * part
			home._place_camera()
			for node in [number] + texts:
				var rect := seen(home.camera, node)
				if not view.encloses(rect) or menu.intersects(rect):
					aside = false
					print("  %s %s : %s, menu %s" % [node.name, part, rect, menu])
				var far: float = home.camera.global_position.distance_to(node.global_position)
				for solid: MeshInstance3D in solids:
					if home.camera.global_position.distance_to(solid.global_position) < far and rect.intersects(seen(home.camera, solid)):
						clear = false
						print("  %s devant %s" % [solid.name, node.name])
		check(aside, "%s : nombre et textes entiers, à côté du menu" % size)
		check(clear, "%s : ni arbre ni rocher devant eux" % size)
	var screen := Rect2(Vector2.ZERO, home.get_viewport().get_visible_rect().size)
	var panel: Rect2 = app.menu_panel.get_global_rect()
	# Les animaux : devant le nombre, dans l'écran, sous le menu, d'un bout à l'autre.
	home.elapsed = 0.0
	var front := true
	var dry := true
	var free := true
	var shown := true
	for step in range(200):
		home._animate_news(0.05)
		home._place_camera()
		for runner in home.runners:
			var ahead: float = (Vector2(runner.position.x, runner.position.z) - home.EYE).dot(home.AHEAD)
			front = front and ahead < home.TITLE_AT.y
			var at := Vector2(runner.position.x, runner.position.z)
			dry = dry and home.terrain.water_level_at(at) < runner.position.y
			for solid: MeshInstance3D in solids:
				var box := solid.global_transform * solid.get_aabb()
				free = free and not Rect2(box.position.x, box.position.z, box.size.x, box.size.z).grow(0.5).has_point(at)
			var feet: Vector2 = home.camera.unproject_position(runner.position)
			shown = shown and screen.has_point(feet) and not panel.has_point(feet)
	check(front, "Nekoshi et l'écureuil courent devant le décor")
	check(shown, "ils restent dans l'écran, sous le menu")
	check(dry and free, "ils ne traversent ni l'étang, ni un arbre, ni un rocher")
	# Rien ne flotte : le pied de chaque arbre et le bas de chaque rocher sont dans le sol.
	var grounded := true
	for solid: MeshInstance3D in solids:
		var box := solid.global_transform * solid.get_aabb()
		grounded = grounded and box.position.y < home.terrain.height_at(solid.position.x, solid.position.z)
	check(grounded, "arbres et rochers posés au sol")
	app.queue_free()
	await process_frame
	for file in ["res://.godot/essais/tests/accueil_serie/accueil-serie-test-reglages.json", "res://.godot/essais/tests/accueil_serie/accueil-serie-test-mondes.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("RESULT: %d home series checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
