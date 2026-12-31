extends SceneTree
# 0.0.7.23 : écran de chargement d'un monde (graine préparée par étapes, barre), puis le monde, le même qu'ouvert d'un coup.
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	Essais.du_test("loading_screen")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _run() -> void:
	var fixture := "res://.godot/essais/tests/loading_screen/loading-test.json"
	# 0.0.9.54 : les plans de la graine dans un dossier d'essai (jamais ceux du joueur), effacé à la fin.
	SmoothTerrain.plan_folder = "res://.godot/essais/loading_plan/"
	DirAccess.make_dir_recursive_absolute(SmoothTerrain.plan_folder)
	SmoothTerrain.forget_plans()
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = load("res://scripts/menus/user_settings.gd").new(fixture)
	app.catalog = load("res://scripts/world/world_catalog.gd").new(fixture + ".worlds")
	root.add_child(app)
	await process_frame
	var item: Dictionary = app.catalog.create_world("Chargement", "1864659616", "default", false, Generation.defaults())
	app.open_world_loading(item.id)
	check(app.page == "loading" and app.pages.loading.visible and not is_instance_valid(app.active_world), "opening from the menus: loading screen first")
	var values := []
	var frames := 0
	var behind := false
	while not (is_instance_valid(app.active_world) and app.page == "playing") and frames < 3000:
		await process_frame
		frames += 1
		values.append(app.loading_bar.value)
		behind = behind or (is_instance_valid(app.active_world) and app.page == "loading" and app.launcher_screen.visible)
	check(is_instance_valid(app.active_world) and app.page == "playing", "then the world opens (%d images)" % frames)
	check(behind and not app.showcase.is_inside_tree(), "0.0.7.24: the world gets ready behind the loading screen (columns, trees, shaders), home 3D removed")
	var here: Vector2i = app.active_world._player_column()
	var around := true
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			around = around and (app.active_world.built_columns.has(here + Vector2i(dx, dz)) or not app.active_world.shown_columns.has(here + Vector2i(dx, dz)))
	check(around and not app.active_world.behind_loading, "shown once the 9 columns around are built")
	# 0.0.7.34 (demande de l'utilisateur : long après 81 %) : sur PC, montré dès que les colonnes proches (0.1.4.1, #373 : 5 × 5 ; avant : 9 × 9) sont faites,
	# le reste de la vue se construit en jouant ; deux fois plus de travail par image derrière l'écran.
	var w: Node = app.active_world
	var near_built := true
	for column: Vector2i in w.shown_columns:
		if w._ring(column) <= w.NEAR_REVEAL_ZONES and not w.built_columns.has(column):
			near_built = false
	# 0.0.8.13 : préparation retenue au moment de l'affichage (une image plus tard, des morceaux du lointain peuvent déjà
	# attendre d'être refaits sous les colonnes qui arrivent : avec les fils de calcul, elles arrivent par paquets).
	check(near_built and app.loading_reveal_progress >= 1.0, "PC: the 5 × 5 columns around are built when the world is shown (0.1.4.1, #373: 9 × 9 before) (%d of %d columns built, %.2f ready when shown)" % [w.built_columns.size(), w.shown_columns.size(), app.loading_reveal_progress])
	# 0.0.9.54 (optimisation) : l'inventaire, la fabrication et le carnet sont prêts et cachés à l'arrivée (avant, sur PC, jamais :
	# la première ouverture du carnet figeait le jeu).
	check(w.ui_prewarm_left == 0 and is_instance_valid(w.crafting_ui) and is_instance_valid(w.notebook_ui) and not w.inventory_ui.is_open() and not w.crafting_ui.visible and not w.notebook_ui.visible, "inventory, crafting and notebook are drawn once behind the loading screen, then hidden (%d)" % w.ui_prewarm_left)
	# 0.0.8.11 : le Web à 80 ms par image (la caméra n'y dessine plus le monde derrière l'écran), graine 100 ms. 0.1.4.1 (#408) : sur PC, 33 ms
	# (avant : 80 et 100 ms), pour que la barre avance sans saut.
	check(w.LOADING_WORK_USEC == 80000 and app.LOADING_STEP_USEC == 100000 and w.LOADING_WORK_PC_USEC == 33000 and app.LOADING_STEP_PC_USEC == 33000, "80 ms of work per image behind the loading screen on the Web, seed in 100 ms steps; 33 ms on PC (0.1.4.1, #408)")
	# 0.0.7.34 (signalé : sur le Web, une personne ne pouvait appuyer sur aucune touche) : message « Cliquez dans le jeu »
	# quand la souris n'est pas capturée (jamais sans fenêtre), et le clic donne le clavier au jeu sur itch.io.
	check(app.click_hint != null and not app.click_hint.visible and app.click_hint.text.begins_with("Cliquez dans le jeu"), "a « Cliquez dans le jeu » message exists (hidden without a window)")
	var presets := FileAccess.get_file_as_string("res://export_presets.cfg")
	check(presets.contains("window.focus()") and presets.contains("canvas.focus()"), "Web export: a click in the game gives it the keyboard (itch.io frame)")
	var growing := values.size() > 3
	for index in range(1, values.size()):
		growing = growing and values[index] >= values[index - 1]
	check(growing and values.max() >= 100.0 and values.filter(func(value): return value > 0.0 and value < 100.0).size() >= 3, "the bar moves forward to 100 %")
	var whole = load("res://scripts/terrain/smooth_terrain.gd").new()
	whole.setup(int(item.seed), app.active_world.flat_spots(), Generation.defaults())
	check(str(app.active_world.terrain.rivers()) == str(whole.rivers()) and app.active_world.terrain.height_at(37.5, -120.0) == whole.height_at(37.5, -120.0), "the same world as opened at once (rivers, heights)")
	# 0.0.9.21 (#327) : familles d'animaux tirées pendant le chargement : les mêmes que tirées d'un coup avec la graine.
	var Species = load("res://scripts/animals/animal_species.gd")
	var same_families: bool = app.active_world.animals != null and not app.active_world.animals.families.is_empty()
	var compared := 0
	for species: String in app.active_world.animal_versions:
		var fresh: Array = Species.families(whole, int(item.seed), species, int(app.active_world.animal_versions[species]))
		var kept: Array = app.active_world.animals.by_species.get(species, [])
		same_families = same_families and fresh.size() == kept.size()
		for index in range(mini(fresh.size(), kept.size())):
			same_families = same_families and kept[index].home == fresh[index].home and kept[index].seed == int(fresh[index].seed) and kept[index].count == int(fresh[index].count)
			compared += 1
	check(same_families and compared > 10 and app.active_world.prepared_families.is_empty() and app._families_ready.is_empty(), "0.0.9.21: animal families drawn during the loading screen are the same as drawn at once (%d compared)" % compared)
	check(DirAccess.get_files_at(SmoothTerrain.plan_folder).is_empty() and not app.active_world.terrain.from_plan, "0.0.9.54: without a window (tests), opening a world writes no plan of its seed")
	# 0.0.9.54 (optimisation) : le même monde rouvert avec le plan de sa graine, relu dans un fil de calcul : le même monde.
	var planned := SmoothTerrain.new()
	planned.setup(int(item.seed), app.active_world.flat_spots(), Generation.defaults())
	planned.write_plan(true)
	var kept_families := _families_text(app.active_world)
	app.return_to_worlds()
	await process_frame
	app.open_world_loading(item.id)
	check(app.page == "loading" and app.loading_id == item.id, "opened again: the loading screen at once, the plan is read by a worker thread")
	frames = 0
	while not (is_instance_valid(app.active_world) and app.page == "playing") and frames < 3000:
		await process_frame
		frames += 1
	check(is_instance_valid(app.active_world) and app.active_world.terrain.from_plan and str(app.active_world.terrain.rivers()) == str(whole.rivers()) and app.active_world.terrain.height_at(37.5, -120.0) == whole.height_at(37.5, -120.0) and _families_text(app.active_world) == kept_families, "and the same world comes from it (rivers, heights, animals; %d images)" % frames)
	app.return_to_worlds()
	await process_frame
	# Jeu quitté pendant la lecture du plan, puis pendant la préparation : rien ne bloque.
	var slowest := 0
	for images in [0, 1, 6]:
		var other: Control = load("res://scenes/main.tscn").instantiate()
		other.settings = load("res://scripts/menus/user_settings.gd").new(fixture)
		other.catalog = load("res://scripts/world/world_catalog.gd").new(fixture + ".worlds")
		root.add_child(other)
		await process_frame
		other.open_world_loading(item.id)
		for image in range(images):
			await process_frame
		var closing := Time.get_ticks_msec()
		other.free()
		slowest = maxi(slowest, Time.get_ticks_msec() - closing)
	check(slowest < 3000, "the game closed while a world is opening: no block, no error (%d ms at most)" % slowest)
	SmoothTerrain.forget_plans()
	DirAccess.remove_absolute(SmoothTerrain.plan_folder)
	SmoothTerrain.plan_folder = SmoothTerrain.PLAN_FOLDER
	print("RESULT: %d loading checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# Les familles d'animaux d'un monde (espèce, maison, graine, nombre).
func _families_text(world: Node) -> String:
	return str(world.animals.families.map(func(family: Object) -> Array: return [family.species, family.home, family.seed, family.count]))
