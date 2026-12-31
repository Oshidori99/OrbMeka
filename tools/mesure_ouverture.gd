extends SceneTree
# 0.0.8.11 : ouverture d'un monde par l'écran de chargement, à lancer AVEC fenêtre, hors de l'écran :
#   & '<Godot>' --path . --position 20000,20000 --resolution 1280x720 --script res://tools/mesure_ouverture.gd | Out-Host
# Avec --rendering-method gl_compatibility : le rendu du Web (et des vieux PC) ; avec --gpu-index 1 : une autre carte graphique.
# Variables : QUALITE (performance, balanced, beauty… ; défaut : balanced sur PC, performance en rendu Compatibility), GRAINE (défaut
# 3463503054), MODE (survie ou creatif, défaut creatif), FOIS (ouvertures du même monde, défaut 2 : neuf puis rouvert),
# APRES (secondes regardées après l'arrivée, défaut 3 ; 0.1.4.1 : 15), MARCHE (m/s, tout droit, pendant ce temps ; défaut 0),
# SCULPTE (zones changées par le joueur avant la 2e ouverture, un gros monde ; défaut 0), TRACE (1 : la barre, image par image).
# Imprime des lignes « MESURE clé = valeur » : durée de chaque étape, images lentes, temps par tâche du monde ; 0.1.4.1 (#373, #408) : ce
# que fait la barre (plus longue pause, plus grand saut, jamais en arrière) et les images des premières secondes, à 60 par seconde.
const Generation = preload("res://scripts/terrain/world_generation.gd")
const UserSettings = preload("res://scripts/menus/user_settings.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const Essais = preload("res://tools/essais.gd")

func _initialize() -> void:
	# 0.0.8.14 : jamais la souris de l'utilisateur capturée (un monde ouvert la capture) : rendue libre à chaque image.
	process_frame.connect(func() -> void:
		if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE)
	# 0.0.8.14 : fenêtre de mesure (hors écran) : ne prend jamais le focus et ignore le clavier (sinon, les touches tapées
	# ailleurs par l'utilisateur arrivaient dans le jeu : pause, fabrication, et la mesure était fausse).
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	root.gui_disable_input = true
	root.set_disable_input(true)
	AudioServer.set_bus_mute(0, true)
	call_deferred("_run")

func report(key: String, value: Variant) -> void:
	print("MESURE %s = %s" % [key, str(value)])

func _env(name: String, fallback: String) -> String:
	var value := OS.get_environment(name)
	return fallback if value.is_empty() else value

func _run() -> void:
	# 0.0.8.115 (#315) : ses fichiers d'essai dans res://.godot/essais/mesure-ouverture/ (tools/essais.gd), effacés à la fin.
	var folder := Essais.dossier("mesure-ouverture")
	var fixture := folder.path_join("essai.json")
	# 0.1.4.1 : les plans de la graine aussi : la première ouverture est toujours celle d'un monde neuf.
	SmoothTerrain.plan_folder = folder.path_join("plans") + "/"
	DirAccess.make_dir_recursive_absolute(SmoothTerrain.plan_folder)
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = UserSettings.new(fixture)
	# Mesure : jamais le message « qualité conseillée » (il met le jeu en pause sur un PC lent).
	app.settings.quality_hint_done = true
	app.catalog = load("res://scripts/world/world_catalog.gd").new(fixture + ".worlds")
	var compat := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var quality := _env("QUALITE", "performance" if compat else "balanced")
	app.settings.values.merge(UserSettings.preset_values(quality, compat), true)
	app.settings.values.quality = quality
	root.add_child(app)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	# Comme un joueur : le code du monde est déjà lu quand il choisit le sien.
	var asked := Time.get_ticks_msec()
	for wait in range(30):
		await process_frame
	while not app.world_ready() and Time.get_ticks_msec() - asked < 15000:
		await process_frame
	var seed := _env("GRAINE", "3463503054")
	var survival := OS.get_environment("MODE") == "survie"
	var item: Dictionary = app.catalog.create_world("Mesure", seed, "default", false, Generation.defaults())
	if item.has("id") and app.catalog.has_method("set_game_mode"):
		app.catalog.set_game_mode(item.id, "survival" if survival else "creative")
	elif survival:
		item.game_mode = "survival"
	var times := int(_env("FOIS", "2"))
	report("rendu", RenderingServer.get_current_rendering_method())
	report("carte", RenderingServer.get_video_adapter_name())
	for round in range(times):
		await _open_once(app, item.id, "ouverture%d" % (round + 1), round == 0)
	Essais.effacer("mesure-ouverture")
	quit(0)

# Le même petit calcul, ici et sur quatre fils à la fois : si ce temps change d'une ouverture à l'autre, c'est le PC (d'autres programmes), pas le jeu.
static func _sum(_index := 0) -> void:
	var total := 0
	for index in range(1_000_000):
		total += index & 7

func _speed() -> String:
	var at := Time.get_ticks_usec()
	_sum()
	var alone := (Time.get_ticks_usec() - at) / 1000.0
	at = Time.get_ticks_usec()
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_sum, 4, 4, true))
	return "%.0f ms, quatre à la fois %.0f ms" % [alone, (Time.get_ticks_usec() - at) / 1000.0]

func _open_once(app: Control, id: String, prefix: String, first: bool) -> void:
	report(prefix + ".etalon", _speed())
	var start := Time.get_ticks_usec()
	app.open_world_loading(id)
	var frames := []
	var bar := []
	var last := start
	var seed_done := 0
	var world_made := 0
	while (not is_instance_valid(app.active_world) or app.page != "playing") and Time.get_ticks_usec() - start < 60_000_000:
		await process_frame
		var now := Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		bar.append([(now - start) / 1000.0, float(app.loading_bar.value)])
		if now - last > 150000:
			var world_now: Node3D = app.active_world
			report(prefix + ".image_lente", "%.0f ms à %.2f s (%s, préchauffage restant %s)" % [(now - last) / 1000.0, (now - start) / 1_000_000.0, "monde" if is_instance_valid(world_now) else "graine", str(world_now.warm_pending.size()) if is_instance_valid(world_now) else "-"])
		last = now
		if seed_done == 0 and app.loading_ready:
			seed_done = now
		if world_made == 0 and is_instance_valid(app.active_world):
			world_made = now
			app.active_world.perf = {}
			app.active_world.perf_on = true
	var end := Time.get_ticks_usec()
	report(prefix + ".total_s", snappedf((end - start) / 1_000_000.0, 0.01))
	report(prefix + ".graine_s", snappedf((seed_done - start) / 1_000_000.0, 0.01))
	report(prefix + ".monde_cree_s", snappedf((world_made - start) / 1_000_000.0, 0.01))
	report(prefix + ".derriere_ecran_s", snappedf((end - world_made) / 1_000_000.0, 0.01))
	var sorted := frames.duplicate()
	sorted.sort()
	report(prefix + ".images", frames.size())
	report(prefix + ".pires_images_ms", str(sorted.slice(-6).map(func(value): return snappedf(value, 0.1))))
	_report_bar(prefix, bar, (end - start) / 1000.0)
	# Durée réelle de chaque étape de la barre (loading_progress.gd, COSTS).
	if app.get("loading_progress") != null:
		report(prefix + ".barre.etapes_ms", str(app.loading_progress.spent))
	var world: Node3D = app.active_world
	if is_instance_valid(world):
		world.perf_on = false
		report(prefix + ".colonnes", "%d construites sur %d" % [world.built_columns.size(), world.shown_columns.size()])
		report(prefix + ".files", "%d zones, %d arbres, %d herbe et plantes, %d carrés du lointain en attente ; %d zones d'avance dans les fils" % [world.terrain_queue.size(), world.tree_queue.size(), world.detail_queue.size(), world.far_queue.size(), world.worker_done.size() + world.worker_columns.size()])
		var names: Array = world.perf.keys()
		names.sort_custom(func(a, b): return world.perf[a].total > world.perf[b].total)
		for name in names:
			report(prefix + ".taches." + name, "total %.0f ms, max %.1f ms, lentes %d" % [world.perf[name].total, world.perf[name].max, world.perf[name].lentes])
		report(prefix + ".objets_3d", world.find_children("*", "GeometryInstance3D", true, false).size())
		report(prefix + ".lumieres", world.find_children("*", "Light3D", true, false).size())
		report(prefix + ".couches_camera", world.player.camera.cull_mask)
		report(prefix + ".memoire_mo", snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1))
		report(prefix + ".fils_de_calcul", "%d prêts, %d zones faites par eux" % [world.terrain_workers.ready_count() if world.terrain_workers != null else 0, world.worker_built])
		report(prefix + ".interface_preparee", "%d (0 : faite), fabrication créée : %s" % [world.ui_prewarm_left, str(is_instance_valid(world.crafting_ui))])
	await _watch_arrival(world, prefix, float(_env("APRES", "3")), float(_env("MARCHE", "0")))
	if is_instance_valid(world):
		report(prefix + ".couches_camera_apres", "%d (préchauffage fini : %s)" % [world.player.camera.cull_mask, str(world.warm_node == null)])
	if first and int(_env("SCULPTE", "0")) > 0 and is_instance_valid(world):
		_sculpt(world, int(_env("SCULPTE", "0")))
	app.return_to_worlds()
	Engine.max_fps = 0
	for wait in range(10):
		await process_frame

# 0.1.4.1 (#408) : la barre telle qu'elle est montrée : la plus longue pause (sans gagner 1 %), le plus grand saut d'une image à l'autre, et l'écart avec
# une vitesse constante (en points de barre, au pire).
func _report_bar(prefix: String, bar: Array, total: float) -> void:
	var pause := 0.0
	var pause_at := 0.0
	var jump := 0.0
	var jump_at := 0.0
	var back := 0
	var off := 0.0
	var before := 0.0
	var step := 0
	var step_time := 0.0
	for each: Array in bar:
		if each[1] < before - 0.001:
			back += 1
		if each[1] - before > jump:
			jump = each[1] - before
			jump_at = before
		before = each[1]
		off = maxf(off, absf(each[1] - 100.0 * each[0] / total))
		if floori(each[1]) > step:
			if each[0] - step_time > pause:
				pause = each[0] - step_time
				pause_at = step
			step = floori(each[1])
			step_time = each[0]
	if total - step_time > pause:
		pause = total - step_time
		pause_at = step
	report(prefix + ".barre.plus_longue_pause_ms", "%.0f (à %d %%)" % [pause, roundi(pause_at)])
	report(prefix + ".barre.plus_grand_saut", "%.1f points (à %d %%)" % [jump, roundi(jump_at)])
	report(prefix + ".barre.en_arriere", back)
	report(prefix + ".barre.derniere_valeur", snappedf(before, 0.1))
	report(prefix + ".barre.ecart_vitesse_constante", "%.0f points" % off)
	if _env("TRACE", "0") != "0":
		report(prefix + ".barre.trace", " ".join(bar.map(func(each: Array) -> String: return "%d:%.1f" % [roundi(each[0]), each[1]])))

# 0.1.4.1 (#373) : les premières secondes de jeu, à 60 images par seconde au plus, comme en jeu : images par seconde, à-coups, et quand tout est là.
func _watch_arrival(world: Node3D, prefix: String, seconds: float, speed: float) -> void:
	Engine.max_fps = 60
	var after := []
	var start := Time.get_ticks_usec()
	var last := start
	var whole := 0.0
	var near := 0.0
	var held := 0
	var steps := []
	var mist := 0.0
	while Time.get_ticks_usec() - start < seconds * 1_000_000.0:
		await process_frame
		Engine.max_fps = 60
		var now := Time.get_ticks_usec()
		after.append((now - last) / 1000.0)
		var delta := (now - last) / 1_000_000.0
		last = now
		if not is_instance_valid(world):
			continue
		if near == 0.0 and world.shown_columns.keys().all(func(column: Vector2i) -> bool: return world._ring(column) > 4 or world.built_columns.has(column)):
			near = (now - start) / 1_000_000.0
		if whole == 0.0 and world.terrain_queue.is_empty() and world.tree_queue.is_empty() and world.detail_queue.is_empty() and world.far_queue.is_empty():
			whole = (now - start) / 1_000_000.0
		# Toutes les demi-secondes : zones construites, carrés du lointain en attente, et jusqu'où va la brume (« - » : aucune).
		var misty: bool = "arrival" in world and world.arrival != null
		if misty:
			mist = (now - start) / 1_000_000.0
		if steps.size() * 500_000 <= now - start and steps.size() < 16:
			steps.append("%d/%d/%s" % [world.built_columns.size(), world.far_queue.size(), "%.0f" % world.arrival.shown if misty else "-"])
		if speed > 0.0:
			# Tout droit, posé sur le sol ; au bord d'une zone pas construite, on attend, comme le joueur (player.gd).
			var next: Vector3 = world.player.position + Vector3(speed * delta, 0.0, 0.0)
			if world.ground_ready(next):
				next.y = world.terrain.height_at(next.x, next.z) + 0.1
				world.player.position = next
				world.player.velocity = Vector3.ZERO
			else:
				held += 1
	var total := 0.0
	for each: float in after:
		total += each
	report(prefix + ".apres.etalon", _speed())
	report(prefix + ".apres.images_par_seconde", snappedf(after.size() * 1000.0 / maxf(total, 1.0), 0.1))
	for limit: float in [20.0, 33.4, 50.0, 100.0]:
		report(prefix + ".apres.images_plus_de_%d_ms" % roundi(limit), after.filter(func(value): return value > limit).size())
	var ordered := after.duplicate()
	ordered.sort()
	report(prefix + ".apres.pires_ms", str(ordered.slice(-8).map(func(value): return snappedf(value, 0.1))))
	report(prefix + ".apres.9x9_construites_s", snappedf(near, 0.01))
	report(prefix + ".apres.brume_partie_s", snappedf(mist, 0.01))
	report(prefix + ".apres.zones_lointain_brume", " ".join(steps))
	report(prefix + ".apres.tout_construit_s", snappedf(whole, 0.01) if whole > 0.0 else "pas en %.0f s" % seconds)
	if speed > 0.0:
		report(prefix + ".apres.images_arretees_au_bord", held)

# Un gros monde : beaucoup de zones creusées par le joueur autour du départ.
func _sculpt(world: Node3D, zones: int) -> void:
	var side := ceili(sqrt(float(zones)))
	for index in range(zones):
		var column := Vector2i(index % side - side / 2, index / side - side / 2)
		var middle := (Vector2(column) + Vector2(0.5, 0.5)) * SmoothTerrain.ZONE_SIZE
		for x in range(-3, 4):
			for z in range(-3, 4):
				var point := SmoothTerrain.point_of(Vector3(middle.x + x * SmoothTerrain.STEP, world.terrain.height_at(middle.x, middle.y) - 0.5, middle.y + z * SmoothTerrain.STEP))
				world.terrain.set_density(point, -1.0)
				world.terrain_dirty[SmoothTerrain.point_zone(point)] = true
