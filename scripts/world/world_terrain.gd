extends "res://scripts/world/world_base.gd"
# Le monde, partie 2 sur 8 (la première, world_base.gd, les présente) :
# terrain : le sol et ses fils de calcul, grottes, eau, herbe, terrain au loin ; creuser, aplanir, adoucir et poser.

func _water_or_new() -> ShaderMaterial:
	if _water_material == null:
		_water_material = ShaderMaterial.new()
		_water_material.shader = preload("res://shaders/water.gdshader")
		_water_material.set_shader_parameter("tone", 0.85 if is_compat() else 1.0)
	return _water_material

func _river_or_new() -> ShaderMaterial:
	if _river_material == null:
		_river_material = ShaderMaterial.new()
		_river_material.shader = preload("res://shaders/river.gdshader")
		_river_material.set_shader_parameter("tone", 0.66 if is_compat() else 1.0)
	return _river_material

func _ring(column: Vector2i) -> int:
	return maxi(absi(column.x - view_center.x), absi(column.y - view_center.y))

func _create_ground() -> void:
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	ground.add_to_group("ground")
	# 0.0.5.8 : la base indestructible (Roche-mère depuis 0.0.5.12) est sous la terre et la pierre ; le sol visible au-dessus
	# est le terrain lisse (pièces par zone, _create_terrain).
	ground.position = Vector3(0, TestTerrain.layers_for(generation_options)[3] * SmoothTerrain.STEP - 0.5, 0)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = base_size
	mesh.mesh = box
	ground_material = TerrainMaterials.surface(true)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 0.0.6.17 : le sol lit les minerais et la litière (CUSTOM0) ; pas les rochers ni les cailloux (rendu Web).
	ground_material.set_shader_parameter("terrain_layers", true)
	ground_material.set_shader_parameter("compat_look", is_compat())
	ground_material.set_shader_parameter("sand_center", SAND_CENTER)
	ground_material.set_shader_parameter("sand_radius", SAND_RADIUS)
	mesh.material_override = ground_material
	ground.add_child(mesh)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size
	collision.shape = shape
	ground.add_child(collision)
	add_child(ground)

# 0.0.5.5 : plus de collines de blocs ni de blocs de pierre (demande de l'utilisateur) ; 0.0.5.14 : petites
# collines de terrain lisse selon la graine (smooth_terrain.gd). terrain_generator.gd (anciennes collines) reste.

# 0.0.7.23 : écran de chargement (app.gd) : la graine du monde (montagnes, lacs, rivières, crevasses, grottes : 1 à 2 s sur
# PC, bien plus sur le Web) préparée en petites étapes avant d'ouvrir le monde, la barre de progression avance.
var prepared_terrain: SmoothTerrain = null

static func flat_spots() -> Array:
	return [[Vector2(0.5, 0.5), 9.0], [SAND_CENTER, SAND_RADIUS + 2.0]]

static func prepare_terrain(seed: int, options: Dictionary) -> SmoothTerrain:
	var made: SmoothTerrain = TestTerrain.make(options)
	made.setup(seed, flat_spots(), options, false)
	return made
func _create_terrain(start_at: Vector3 = Vector3.ZERO) -> void:
	generated_hill_count = 0
	generated_max_height = 0
	# 0.0.5.14 : petites collines selon la graine, plates autour de l'apparition et de la plage.
	if relief:
		# 0.0.8.13 : fils de calcul du terrain (déjà lancés par l'écran de chargement, sinon maintenant) ; ils se préparent à
		# côté, le fil principal fait tout lui-même en attendant.
		if terrain_workers == null and TerrainWorkers.available():
			terrain_workers = TerrainWorkers.new()
			terrain_workers.start(terrain_seed, flat_spots(), generation_options)
		# 0.0.7.23 : graine déjà préparée par étapes pendant l'écran de chargement (prepare_terrain), sinon d'un coup.
		if prepared_terrain != null:
			prepared_terrain.prepare_step(1 << 40)
			terrain = prepared_terrain
		else:
			if is_test_world():
				terrain = TestTerrain.make(generation_options)
			terrain.setup(terrain_seed, flat_spots(), generation_options)
	elif terrain_workers != null:
		terrain_workers.stop()
		terrain_workers = null
	_read_terrain_changes()
	_read_objects()
	# 0.0.6.6 (#124) : eau qui coule (lacs qui baissent, eau libre), relue depuis le dossier du monde.
	flowing = Water.new(terrain)
	if not flowing.load_from(save_folder):
		held_file = "eau"
	terrain_node = Node3D.new()
	terrain_node.name = "Terrain"
	add_child(terrain_node)
	flat_ground_mesh = SmoothTerrain.flat_mesh()
	flat_ground_shape = BoxShape3D.new()
	# 0.1.1.3 : aussi grande que son dessin (flat_mesh, qui commence 25 cm avant la zone) : sinon une bande de sol se voyait
	# sans porter ni l'épieu, ni la balle, ni le regard.
	var flat_side := SmoothTerrain.ZONE_SIZE + SmoothTerrain.STEP * 0.5
	flat_ground_shape.size = Vector3(flat_side, 1, flat_side)
	# 0.0.5.17 : herbe par carré de 8 m, chargée avec la colonne de zones (voir update_terrain_view).
	lawn = Node3D.new()
	lawn.name = "Lawn"
	add_child(lawn)
	view_center = Vector2i(floori(start_at.x / SmoothTerrain.ZONE_SIZE), floori(start_at.z / SmoothTerrain.ZONE_SIZE))
	collision_center = view_center
	update_terrain_view(true)
	# Le socle (Roche-mère) n'est jamais à voir : seulement sa collision, sous le terrain.
	get_node("Ground").get_child(0).visible = false

# 0.0.5.17 : distance d'affichage (Paramètres → Vidéo, 8 zones par défaut, 1 à 32), comptée à l'horizontale :
# toutes les zones où passe la surface d'une colonne proche sont affichées, quelle que soit la hauteur du
# joueur (en volant, on voit toujours le sol). Colonnes proches (NEAR_ZONES) faites tout de suite ; les autres
# d'abord plates, puis refaites peu à peu (les plus proches d'abord). Hors distance : retirées (terrain, herbe).
# 0.0.6.2 : seulement la colonne du joueur tout de suite (les autres, juste après, par la file, les plus proches d'abord).
const NEAR_ZONES := 0
const TERRAIN_BUDGET_USEC := 5000
var terrain_queue: Array = []
var shown_columns: Dictionary = {}
var view_center := Vector2i(999999, 0)

func wanted_columns(center: Vector2i) -> Dictionary:
	var result := {}
	for x in range(maxi(base_zones_low.x, center.x - load_distance), mini(base_zones_high.x, center.x + load_distance) + 1):
		for z in range(maxi(base_zones_low.y, center.y - load_distance), mini(base_zones_high.y, center.y + load_distance) + 1):
			result[Vector2i(x, z)] = true
	return result

func update_terrain_view(force: bool = false, center: Vector2i = view_center) -> void:
	if not force and center == view_center:
		return
	view_center = center
	_update_fog()
	# 0.0.7.26 : branches mortes et rejets des colonnes autour du joueur.
	_refresh_sticks()
	var wanted := wanted_columns(center)
	# 0.0.6.18 (#175) : colonnes sorties de la vue retirées peu à peu (_process_hide_queue) ; avant : toute une rangée
	# d'un coup à chaque zone traversée (environ 8 ms en vol).
	for column: Vector2i in shown_columns:
		if not wanted.has(column) and not hiding.has(column):
			hiding[column] = true
			hide_queue.append(column)
	# 0.0.5.20 : seulement les colonnes à portée (monde de 48 × 48 zones : jamais tout le monde d'un coup).
	var near_low := Vector2i(maxi(base_zones_low.x, center.x - load_distance), maxi(base_zones_low.y, center.y - load_distance))
	var near_high := Vector2i(mini(base_zones_high.x, center.x + load_distance), mini(base_zones_high.y, center.y + load_distance))
	var later: Array = []
	for column: Vector2i in wanted:
		if shown_columns.has(column):
			# Revenue avant d'être retirée : gardée, et finie si elle ne l'était pas.
			if hiding.erase(column) and not built_columns.has(column):
				later.append(column)
			continue
		# 0.0.6.18 (#175) : zones de la nouvelle colonne relevées plus tard, dans le temps de chaque image (avant : toute la
		# vue relevée d'un coup à chaque zone traversée, 30 à 50 ms d'à-coup en vol).
		shown_columns[column] = []
		unsurveyed[column] = true
		# 0.0.7.22 : à l'ouverture, les colonnes autour aussi (on peut y marcher dès la première image ; ensuite, la file).
		# 0.0.7.25 : derrière l'écran de chargement, même la colonne du joueur passe par la file (mesures Web : 1,7 s figées
		# en rouvrant un monde en forêt, arbres et plantes de cette colonne faits d'un coup).
		if maxi(absi(column.x - center.x), absi(column.y - center.y)) <= (-1 if behind_loading else (1 if opening_columns else NEAR_ZONES)):
			_show_column(column)
		else:
			# 0.0.6 : avec le lointain, c'est lui qui montre la colonne en attendant (pas de sol plat par-dessus).
			if not _far_active():
				rebuild_terrain_piece(Vector3i(column.x, -1, column.y), true)
			later.append(column)
	# 0.0.6.18 : les plus proches d'abord, rangées par anneau (avant : un tri complet de la file à chaque zone traversée).
	var rings: Array = []
	rings.resize(load_distance + 1)
	for ring in range(rings.size()):
		rings[ring] = []
	for column: Vector2i in terrain_queue + later:
		if wanted.has(column):
			rings[mini(load_distance, maxi(absi(column.x - center.x), absi(column.y - center.y)))].append(column)
	terrain_queue = []
	for ring: Array in rings:
		terrain_queue.append_array(ring)
	_update_far(center, Rect2(Vector2(near_low) * SmoothTerrain.ZONE_SIZE, Vector2(near_high - near_low + Vector2i.ONE) * SmoothTerrain.ZONE_SIZE))
	_update_caves(center)

# Colonnes sorties de la vue, à retirer (dans le temps de chaque image).
const HIDE_BUDGET_USEC := 1500
var hiding: Dictionary = {}
var hide_queue: Array = []

func _process_hide_queue(budget_usec: int = HIDE_BUDGET_USEC) -> void:
	var started := Time.get_ticks_usec()
	while not hide_queue.is_empty() and Time.get_ticks_usec() - started < budget_usec:
		var column: Vector2i = hide_queue.pop_front()
		if hiding.erase(column):
			_hide_column(column)

# Colonnes affichées dont les zones de surface ne sont pas encore relevées.
var unsurveyed: Dictionary = {}

# Zones de surface d'une colonne affichée (relevées à la première demande).
func _surveyed(column: Vector2i) -> Array:
	if unsurveyed.erase(column):
		var zones: Array = shown_columns[column]
		for zone: Vector3i in terrain.surface_zones(column, column):
			if not zone in zones:
				zones.append(zone)
	return shown_columns[column]

# Colonne affichée : ses zones de surface et son herbe.
func _show_column(column: Vector2i) -> void:
	for zone: Vector3i in _surveyed(column):
		# 0.0.8.13 : surface d'un fil de calcul si elle est déjà là.
		rebuild_terrain_piece(zone, false, _take_worker_surface(zone))
	column_pending.erase(column)
	_finish_column(column)

# Zones déjà faites : l’herbe, les objets, puis le lointain s’efface sous la colonne.
var column_pending: Dictionary = {}

func _finish_column(column: Vector2i, progressive := false) -> void:
	var at := Time.get_ticks_usec()
	# 0.0.7.25 : en se déplaçant (progressive), l'herbe et les plantes viennent après la surface (detail_queue) : en vol
	# rapide, la surface et sa collision d'abord (mesures Web : arrêts « Chargement du terrain… »).
	# 0.0.7.28 : mise en file APRÈS _show_column_objects (il vide la file de la colonne en retirant ses anciens objets :
	# en 0.0.7.25 à 0.0.7.27, l'herbe et les plantes ne venaient jamais au-delà des 9 colonnes de l'ouverture).
	if not progressive:
		_rebuild_lawn_tile(column)
	if perf_on:
		_perf("colonne_herbe", at)
		at = Time.get_ticks_usec()
	_show_column_objects(column, progressive)
	if progressive and not detail_queue.has(column):
		detail_queue.append(column)
	if perf_on:
		_perf("colonne_objets", at)
		at = Time.get_ticks_usec()
	built_columns[column] = true
	if _in_stick_ring(column):
		_queue_sticks(column)
	_far_follow_column(column)
	if perf_on:
		_perf("colonne_lointain", at)

# 0.0.5.37 : sous terre, seulement les grottes autour du joueur : invisibles de la surface, elles ne coûtent rien de loin.
const CAVE_REACH := 4
const CAVE_REACH_SURFACE := 2
var cave_underground := false
const CAVE_DEEP := -2.0
var cave_queue: Array = []
var cave_pieces: Dictionary = {}

func _update_caves(center: Vector2i) -> void:
	var wanted := {}
	cave_underground = is_instance_valid(player) and player.position.y < CAVE_DEEP
	for zone: Vector3i in terrain.cave_zones_near(center, CAVE_REACH if cave_underground else CAVE_REACH_SURFACE):
		wanted[zone] = true
	for zone: Vector3i in cave_pieces.keys():
		if not wanted.has(zone):
			cave_pieces.erase(zone)
			if terrain_pieces.has(zone) and not terrain.by_zone.has(zone) and not zone in shown_columns.get(Vector2i(zone.x, zone.z), []):
				terrain_pieces[zone].free()
				terrain_pieces.erase(zone)
				pending_collisions.erase(zone)
	cave_queue = wanted.keys().filter(func(zone: Vector3i): return not cave_pieces.has(zone))
	# 0.0.8.95 : grottes aux fils de calcul : ce qui n'est plus voulu est laissé (surfaces reçues, colonnes pas commencées).
	if terrain_workers != null:
		terrain_workers.caves_first(cave_underground)
		for zone: Vector3i in worker_cave_surfaces.keys():
			if not wanted.has(zone):
				worker_cave_surfaces.erase(zone)
		if not worker_caves.is_empty():
			var wanted_columns := {}
			for zone: Vector3i in cave_queue:
				wanted_columns[Vector2i(zone.x, zone.z)] = true
			for column: Vector2i in worker_caves.keys():
				if not wanted_columns.has(column) and terrain_workers.cancel_caves(column):
					worker_caves.erase(column)
	cave_queue.sort_custom(func(a: Vector3i, b: Vector3i): return maxi(absi(a.x - center.x), absi(a.z - center.y)) < maxi(absi(b.x - center.x), absi(b.z - center.y)))

func _show_cave_zone(zone: Vector3i) -> void:
	cave_pieces[zone] = true
	if not terrain_pieces.has(zone):
		rebuild_terrain_piece(zone)

func _hide_column(column: Vector2i) -> void:
	hiding.erase(column)
	# 0.0.6.18 (#175) : calculs du terrain de cette colonne libérés (recalculés à l'identique au retour).
	terrain.forget_column(column)
	heights_ready.erase(column)
	column_height_rows.erase(column)
	worker_done.erase(column)
	if worker_columns.has(column) and terrain_workers != null:
		terrain_workers.cancel_column(column)
	worker_columns.erase(column)
	# 0.0.9.21 (#327, F6) : les surfaces reçues des fils retrouvées par colonne (avant : toutes parcourues pour chaque
	# colonne cachée) ; les calculs commencés sont peu nombreux (un ou deux).
	for zone: Vector3i in worker_surface_zones.get(column, []):
		worker_surfaces.erase(zone)
	worker_surface_zones.erase(column)
	worker_lawns.erase(column)
	worker_pebbles.erase(column)
	for zone: Vector3i in surface_jobs.keys():
		if zone.x == column.x and zone.z == column.y:
			surface_jobs.erase(zone)
	shown_columns.erase(column)
	unsurveyed.erase(column)
	column_pending.erase(column)
	_hide_column_objects(column)
	# 0.0.6.2 : morceaux, herbe et objets retrouvés par colonne (avant : tout le monde parcouru pour chaque colonne).
	for zone: Vector3i in column_zones.get(column, {}):
		if terrain_pieces.has(zone):
			terrain_pieces[zone].free()
			terrain_pieces.erase(zone)
		pending_collisions.erase(zone)
	column_zones.erase(column)
	if is_instance_valid(lawn_tiles.get(column)):
		lawn_tiles[column].free()
	lawn_tiles.erase(column)
	if built_columns.erase(column):
		_far_follow_column(column)

# 0.0.6.2 : index par colonne (zones affichées, carré d’herbe, rochers et eau).
var column_zones: Dictionary = {}
var lawn_tiles: Dictionary = {}
var column_objects: Dictionary = {}

func column_shown(column: Vector2i) -> bool:
	return shown_columns.has(column)

func _process_terrain_queue(budget_usec: int = TERRAIN_BUDGET_USEC) -> void:
	# Sous terre, les grottes d'abord ; en surface, seulement quand le reste du terrain est prêt.
	# Chantier d'optimisation (après 0.0.8.89) : chronomètres « grottes », « fils_resultats » et « fils_envoi » (parts de
	# « terrain_file », seulement pendant une mesure).
	var part_at := Time.get_ticks_usec() if perf_on else 0
	if is_instance_valid(player) and (player.position.y < CAVE_DEEP) != cave_underground:
		_update_caves(view_center)
	var by_workers := _workers_on()
	if by_workers:
		_collect_worker_results()
		if perf_on:
			part_at = _perf_next("fils_resultats", part_at)
	if not cave_queue.is_empty() and (cave_underground or terrain_queue.is_empty()):
		# 0.0.8.95 (optimisation F1) : par les fils de calcul s'ils sont là ; sinon (ou zone changée par le joueur) ici.
		if by_workers:
			_caves_by_workers()
		else:
			_cave_step(cave_queue[0])
	if perf_on:
		part_at = _perf_next("grottes", part_at)
	if by_workers:
		_dispatch_worker_columns()
		if perf_on:
			_perf("fils_envoi", part_at)
	var started := Time.get_ticks_usec()
	# 0.0.6.2 : zone par zone (une colonne de montagne dépassait 40 ms d’un coup) ; l’herbe et les objets quand la colonne est finie.
	# 0.0.6.18 (#175) : une étape de plus seulement si elle tient dans le temps restant (durée moyenne des dernières) :
	# avant, une zone commencée à la fin du budget pouvait le dépasser de 10 ms.
	while not terrain_queue.is_empty():
		var step_started := Time.get_ticks_usec()
		if step_started > started and step_started - started + terrain_step_usec > budget_usec:
			break
		var index := _next_terrain_index()
		if index < 0:
			break
		_terrain_step(index)
		terrain_step_usec = terrain_step_usec * 0.8 + (Time.get_ticks_usec() - step_started) * 0.2

# La zone de grotte en tête de la file, calculée ici en petites étapes ; montée quand sa surface est finie.
# 0.0.7.20 : en petites étapes elle aussi (jusqu'à 160 ms d'un coup avant).
func _cave_step(cave_zone: Vector3i) -> void:
	if cave_pieces.has(cave_zone) or terrain_pieces.has(cave_zone):
		cave_pieces[cave_zone] = true
		cave_queue.erase(cave_zone)
		return
	if cave_job == null or cave_job.zone != cave_zone or cave_job_edits != terrain_edits:
		cave_job = SurfaceJob.new(terrain, cave_zone)
		cave_job_edits = terrain_edits
	if cave_job.step(SURFACE_STEP_USEC):
		cave_queue.erase(cave_zone)
		cave_pieces[cave_zone] = true
		var surface: Array = cave_job.result
		cave_job = null
		rebuild_terrain_piece(cave_zone, false, surface)

# 0.0.8.95 (optimisation F1 ; mesuré sur un PC bon marché : les grottes prenaient 1,5 ms à chaque image en marchant, la
# moitié du temps des scripts, et leur file ne se vidait jamais) : les zones de grotte sont calculées par les fils de
# calcul, colonne par colonne (terrain_workers.gd add_caves) ; ici, seulement le montage (une zone par image). Comme pour
# les colonnes : seulement sans changement du joueur dans la colonne ni autour (la copie ne connaît que la graine) ;
# sinon, ou si la zone en tête attend trop longtemps, elle est calculée ici comme avant. Même surface au point près
# (tests/workers_test.gd).
const WORKER_CAVES_AHEAD := 2
const WORKER_CAVES_SCAN := 16
# Colonne de grottes envoyée → heure de l'envoi (ms) ; retirée quand son résultat arrive.
var worker_caves: Dictionary = {}
# Zone de grotte → surface reçue d'un fil de calcul, pas encore montée.
var worker_cave_surfaces: Dictionary = {}
# Zones de grotte montées avec une surface d'un fil de calcul (mesures, tests).
var worker_cave_built := 0

func _caves_by_workers() -> void:
	# 1. Une surface reçue : montée (une par image ; changée par le joueur entre-temps : laissée, la zone sera faite ici).
	for zone: Vector3i in worker_cave_surfaces.keys():
		var surface: Array = worker_cave_surfaces[zone]
		worker_cave_surfaces.erase(zone)
		if terrain.zone_column_changed(Vector2i(zone.x, zone.z)) or not cave_queue.has(zone):
			continue
		cave_queue.erase(zone)
		cave_pieces[zone] = true
		if not terrain_pieces.has(zone):
			rebuild_terrain_piece(zone, false, surface)
			worker_cave_built += 1
			break
	if cave_queue.is_empty():
		return
	# 2. La zone en tête : déjà montrée, ou à faire ici (changée par le joueur, ou attendue trop longtemps).
	var now := Time.get_ticks_msec()
	var head: Vector3i = cave_queue[0]
	var head_column := Vector2i(head.x, head.z)
	if cave_pieces.has(head) or terrain_pieces.has(head):
		cave_pieces[head] = true
		cave_queue.pop_front()
	elif not worker_cave_surfaces.has(head):
		if terrain.zone_column_changed(head_column) or (worker_caves.has(head_column) and now - int(worker_caves[head_column]) > WORKER_PATIENCE_MSEC):
			_cave_step(head)
	# 3. Envoi des prochaines colonnes de grottes (les plus proches d'abord, comme la file).
	var limit: int = terrain_workers.ready_count() * WORKER_CAVES_AHEAD
	if worker_caves.size() >= limit:
		return
	for index in range(mini(cave_queue.size(), WORKER_CAVES_SCAN)):
		var zone: Vector3i = cave_queue[index]
		var column := Vector2i(zone.x, zone.z)
		if worker_caves.has(column) or worker_cave_surfaces.has(zone) or cave_pieces.has(zone) or terrain_pieces.has(zone) or terrain.zone_column_changed(column):
			continue
		var zones: Array = []
		for other: Vector3i in cave_queue:
			if other.x == zone.x and other.z == zone.z and not worker_cave_surfaces.has(other) and not cave_pieces.has(other) and not terrain_pieces.has(other):
				zones.append(other)
		terrain_workers.add_caves(column, zones)
		worker_caves[column] = now
		if worker_caves.size() >= limit:
			return

# Colonnes dont les hauteurs sont prêtes (oubliées quand la colonne sort de la vue : terrain.forget_column).
var heights_ready: Dictionary = {}

# Durée moyenne d'une étape du terrain (µs), pour ne pas dépasser le temps de chaque image.
var terrain_step_usec := 2000.0

# 0.0.7.20 (mesures : à-coups de 20 à 100 ms en traversant une forêt) : avant la surface d'une colonne, ses hauteurs du
# sol (18 × 18 points, gardées ensuite par le terrain) se calculent par tranches de HEIGHT_ROWS lignes, une tranche par
# étape : la surface, qui les relit, ne prend plus que quelques millisecondes au lieu de 20 à 75.
const HEIGHT_ROWS := 3
var column_height_rows: Dictionary = {}
const SurfaceJob = preload("res://scripts/terrain/surface_job.gd")
const SURFACE_STEP_USEC := 1500
var surface_jobs: Dictionary = {}
var surface_job_edits := 0
var cave_job: RefCounted
var cave_job_edits := 0
var terrain_edits := 0
var opening_columns := true

func _terrain_step(index: int = 0) -> void:
	var column: Vector2i = terrain_queue[index]
	if not shown_columns.has(column):
		terrain_queue.remove_at(index)
		column_pending.erase(column)
		column_height_rows.erase(column)
		return
	var row: int = column_height_rows.get(column, 0)
	var points: int = SmoothTerrain.POINTS + 2
	# À l'ouverture, colonnes juste autour du joueur d'un coup, comme avant 0.0.7.20 : il peut y marcher tout de suite. La file
	# va des plus proches aux plus loin : la première colonne plus loin finit l'ouverture (ensuite, tout en petites étapes).
	var close := false
	if opening_columns:
		close = maxi(absi(column.x - view_center.x), absi(column.y - view_center.y)) <= 1
		opening_columns = close
	if row < points and not heights_ready.has(column) and not close:
		var at := Time.get_ticks_usec()
		for x in range(row, mini(row + HEIGHT_ROWS, points)):
			for z in range(points):
				terrain.ground_height(Vector2i(column.x * SmoothTerrain.POINTS - 1 + x, column.y * SmoothTerrain.POINTS - 1 + z))
		column_height_rows[column] = row + HEIGHT_ROWS
		if row + HEIGHT_ROWS >= points:
			heights_ready[column] = true
		if perf_on:
			_perf("terrain_hauteurs", at)
		return
	if not column_pending.has(column):
		column_pending[column] = _surveyed(column).duplicate()
	var pending: Array = column_pending[column]
	if pending.is_empty():
		terrain_queue.remove_at(index)
		column_pending.erase(column)
		column_height_rows.erase(column)
		worker_done.erase(column)
		_finish_column(column, true)
	else:
		var at := Time.get_ticks_usec()
		var zone: Vector3i = pending.back()
		# 0.0.7.20 : zone plate (carré partagé) : tout de suite ; sinon sa surface est calculée en petites étapes
		# (surface_job.gd, 3 ms au plus par image), puis la zone est montée d'un coup.
		# 0.0.8.13 : surface déjà calculée par un fil de calcul (colonne sans changement du joueur autour), sinon [].
		var ready_surface: Array = [] if close else _take_worker_surface(zone)
		if close or terrain.is_flat(zone):
			surface_jobs.erase(zone)
			pending.pop_back()
			rebuild_terrain_piece(zone)
		elif not ready_surface.is_empty():
			surface_jobs.erase(zone)
			pending.pop_back()
			rebuild_terrain_piece(zone, false, ready_surface)
		else:
			# 0.0.7.22 : un calcul commencé par zone, repris où il en était si une autre colonne passe devant (le joueur
			# attend au bord d'une autre) ; recommencé si le terrain a changé depuis (terrain_edits).
			if surface_job_edits != terrain_edits:
				surface_jobs.clear()
				surface_job_edits = terrain_edits
			var job: RefCounted = surface_jobs.get(zone)
			if job == null:
				job = SurfaceJob.new(terrain, zone)
				surface_jobs[zone] = job
			if job.step(SURFACE_STEP_USEC):
				pending.pop_back()
				surface_jobs.erase(zone)
				rebuild_terrain_piece(zone, false, job.result)
		if perf_on:
			_perf("terrain_morceau", at)

# 0.0.8.13 « Plusieurs cœurs » : les hauteurs et les surfaces des colonnes sans changement du joueur autour (la plupart, en
# découvrant le monde) sont calculées par les fils de calcul (terrain_workers.gd, une copie du terrain chacun) ; le fil
# principal reçoit les nombres, ne monte plus que les morceaux (maillage, collision), l'herbe et les objets. Les colonnes
# changées par le joueur, celles d'à côté et les tout premiers instants de l'ouverture restent faits ici (les grottes
# aussi jusqu'à la 0.0.8.94 ; depuis : _caves_by_workers).
const TerrainWorkers = preload("res://scripts/terrain/terrain_workers.gd")
# Colonnes envoyées par fil de calcul prêt, au plus (les plus proches du joueur d'abord, comme la file).
const WORKER_AHEAD := 6
# Carrés du lointain envoyés par fil de calcul prêt, au plus.
const WORKER_FAR_AHEAD := 3
# Colonne en tête de la file attendue plus longtemps (fils de calcul très occupés ou ralentis par le système) : faite ici.
const WORKER_PATIENCE_MSEC := 1500
var terrain_workers: RefCounted = null
# Colonne envoyée → heure de l'envoi (ms) ; retirée quand son résultat arrive.
var worker_columns: Dictionary = {}
# Colonne dont les hauteurs viennent d'un fil de calcul (ses surfaces dans worker_surfaces), jusqu'à ce qu'elle soit finie.
var worker_done: Dictionary = {}
var worker_surfaces: Dictionary = {}
# 0.0.9.21 (#327, F6) : zones de worker_surfaces par colonne.
var worker_surface_zones: Dictionary = {}
# 0.0.9.53 (optimisation) : herbe et cailloux de la graine, calculés avec la colonne par le même fil (avant : ici, juste
# après) ; gardés jusqu'à ce que la colonne les prenne (une seule fois : ensuite, refaits ici) ou sorte de la vue.
var worker_lawns: Dictionary = {}
var worker_pebbles: Dictionary = {}
# Carré du lointain envoyé (clé de far_surveys) → résultat attendu.
var worker_far: Dictionary = {}
# Zones montées avec une surface d'un fil de calcul (mesures, tests).
var worker_built := 0

func _workers_on() -> bool:
	return terrain_workers != null and terrain_workers.is_ready()

# La colonne peut être calculée par un fil de calcul : sa copie ne connaît que la graine (aucun changement du joueur dans
# la colonne ni autour) ; les colonnes juste autour du joueur à l'ouverture sont faites tout de suite ici.
func _worker_fits(column: Vector2i) -> bool:
	if opening_columns and maxi(absi(column.x - view_center.x), absi(column.y - view_center.y)) <= 1:
		return false
	return not terrain.zone_column_changed(column)

# La colonne est (ou sera) faite ici : pas pour un fil de calcul, ou déjà commencée ici.
func _main_builds(column: Vector2i) -> bool:
	if worker_done.has(column):
		return false
	return not _worker_fits(column) or heights_ready.has(column) or column_height_rows.has(column) or column_pending.has(column)

# Prochaine colonne à avancer ici : la première de la file qui n'attend pas un fil de calcul ; -1 : toutes attendent.
# Seulement le début de la file (au-delà, rien n'est encore envoyé : les colonnes y attendent leur tour, plus proches
# d'abord) : la file entière (jusqu'à plus de 1 000 colonnes en Beauté) parcourue à chaque étape coûterait des millisecondes.
# 0.1.4.1 (#373) : pendant la barre (PC), une zone plus loin que NEAR_REVEAL_ZONES attend l'arrivée ; les fils de calcul, eux, préparent déjà la suite.
func _held_back(column: Vector2i) -> bool:
	return behind_loading and not is_compat() and maxi(absi(column.x - view_center.x), absi(column.y - view_center.y)) > NEAR_REVEAL_ZONES

# Avant cette suite : les relevés du sol tout autour, d'où vient la petite carte (world_map.gd, _take_survey) ; sinon elle resterait noire à l'arrivée. Vrai tant
# qu'ils ne sont pas faits.
var _under_asked := false

func _survey_under() -> bool:
	if not _under_asked:
		_under_asked = true
		for tile: Vector2i in far_queue:
			if near_area.intersects(Rect2(Vector2(tile) * FarTerrain.TILE_METERS, Vector2.ONE * FarTerrain.TILE_METERS)):
				var survey := _far_survey(tile)
				var key := Vector3i(tile.x, tile.y, int(survey.cell))
				if survey.next < survey.side and not worker_far.has(key):
					terrain_workers.add_far(key, tile, survey.cell)
					worker_far[key] = true
	return not worker_far.is_empty()

func _next_terrain_index() -> int:
	if _held_back(terrain_queue[0]):
		return -1
	if not _workers_on():
		return 0
	var window := mini(terrain_queue.size(), terrain_workers.ready_count() * WORKER_AHEAD + WORKER_SCAN_EXTRA)
	for index in range(window):
		var column: Vector2i = terrain_queue[index]
		if _held_back(column):
			return -1
		if not shown_columns.has(column) or worker_done.has(column) or _main_builds(column):
			return index
		# En tête et attendue trop longtemps : faite ici (son résultat, s'il arrive, sera laissé).
		if index == 0 and worker_columns.has(column) and Time.get_ticks_msec() - int(worker_columns[column]) > WORKER_PATIENCE_MSEC:
			return 0
	return -1

const WORKER_SCAN_EXTRA := 8

func _dispatch_worker_columns() -> void:
	var limit: int = terrain_workers.ready_count() * WORKER_AHEAD
	if worker_columns.size() >= limit:
		return
	var window := mini(terrain_queue.size(), limit + WORKER_SCAN_EXTRA)
	for index in range(window):
		if worker_columns.size() >= limit:
			return
		var column: Vector2i = terrain_queue[index]
		if _held_back(column) and _survey_under():
			return
		if worker_columns.has(column) or worker_done.has(column) or not shown_columns.has(column) or _main_builds(column):
			continue
		# La première de la file (le joueur attend peut-être au bord : ground_ready) passe devant les autres travaux.
		terrain_workers.add_column(column, index == 0)
		worker_columns[column] = Time.get_ticks_msec()

func _collect_worker_results() -> void:
	for result: Dictionary in terrain_workers.take_results():
		if result.kind == "lointain":
			worker_far.erase(result.key)
			var survey: Dictionary = far_surveys.get(result.key, {})
			if survey.is_empty() or survey.next < survey.side:
				far_surveys[result.key] = result.survey
			continue
		if result.kind == "grotte":
			worker_caves.erase(result.column)
			# Changée par le joueur pendant le calcul, plus voulue ou déjà montrée : rien à reprendre.
			if terrain.zone_column_changed(result.column):
				continue
			var cave_surfaces: Dictionary = result.surfaces
			for zone: Vector3i in cave_surfaces:
				if cave_queue.has(zone) and not cave_pieces.has(zone) and not terrain_pieces.has(zone):
					worker_cave_surfaces[zone] = cave_surfaces[zone]
			continue
		var column: Vector2i = result.column
		worker_columns.erase(column)
		# Sortie de la vue, déjà finie ou commencée ici entre-temps : rien à reprendre.
		if not shown_columns.has(column) or built_columns.has(column) or column_pending.has(column) or column_height_rows.has(column):
			continue
		# Hauteurs de la graine (jamais changées par le joueur) : gardées comme si elles avaient été calculées ici.
		var known: Dictionary = terrain._heights
		var heights: Dictionary = result.heights
		for point: Vector2i in heights:
			if not known.has(point):
				known[point] = heights[point]
		heights_ready[column] = true
		worker_done[column] = true
		# Changée par le joueur pendant le calcul : surfaces refaites ici (avec ses changements).
		if terrain.zone_column_changed(column):
			continue
		var surfaces: Dictionary = result.surfaces
		for zone: Vector3i in surfaces:
			worker_surfaces[zone] = surfaces[zone]
		var indexed: Array = worker_surface_zones.get_or_add(column, [])
		indexed.append_array(surfaces.keys())
		# Absente pour les tout premiers mondes (terrain_workers.gd _column) : faite ici, comme avant.
		if result.has("lawn"):
			worker_lawns[column] = result.lawn
		worker_pebbles[column] = result.pebbles

# Surface d'une zone reçue d'un fil de calcul (et toujours valable : rien changé autour depuis), sinon [] ; retirée.
func _take_worker_surface(zone: Vector3i) -> Array:
	if not worker_surfaces.has(zone):
		return []
	var surface: Array = worker_surfaces[zone]
	worker_surfaces.erase(zone)
	if terrain.zone_column_changed(Vector2i(zone.x, zone.z)):
		return []
	worker_built += 1
	return surface

# Lointain : les relevés des prochains carrés envoyés aux fils de calcul (une fois par image).
func _dispatch_worker_far() -> void:
	_collect_worker_results()
	var limit: int = terrain_workers.ready_count() * WORKER_FAR_AHEAD
	if worker_far.size() >= limit:
		return
	for tile: Vector2i in far_queue:
		if worker_far.size() >= limit:
			return
		var survey := _far_survey(tile)
		if survey.next >= survey.side:
			continue
		var key := Vector3i(tile.x, tile.y, int(survey.cell))
		if worker_far.has(key):
			continue
		terrain_workers.add_far(key, tile, survey.cell)
		worker_far[key] = true
# Tout le terrain en attente, d'un coup (tests, captures).
func finish_terrain() -> void:
	_spread_step(true)
	_process_hide_queue(FAR_NO_LIMIT)
	while not cave_queue.is_empty():
		_show_cave_zone(cave_queue.pop_front())
	worker_cave_surfaces.clear()
	while not terrain_queue.is_empty():
		var column: Vector2i = terrain_queue.pop_front()
		if shown_columns.has(column):
			_show_column(column)
	while not far_queue.is_empty():
		_build_far_tile(far_queue.pop_front())
	# Toutes les collisions en attente (terrain, cailloux) : les tests et les captures visent partout.
	for zone: Vector3i in pending_collisions.keys():
		_build_collision(zone)
	for column: Vector2i in pebble_bodies:
		_build_pebble_bodies(column)
	_update_pebble_blocks()
	# 0.0.7.25 : herbe et plantes en attente aussi.
	_process_detail_queue(1 << 40)

# Brume au loin, au bord de la distance d'affichage : le terrain ne s'arrête pas d'un coup.
# 0.0.6.6 (#124) : eau qui coule (water.gd) : un pas tous les dixièmes de seconde autour du joueur ; l'eau libre est
# redessinée par zone de 8 m, les lacs qui ont bougé changent de hauteur.
var flowing: RefCounted
var water_time := 0.0
var water_pieces: Dictionary = {}

func _update_water(delta: float) -> void:
	if flowing == null:
		return
	water_time += delta
	if water_time < Water.STEP_SECONDS:
		return
	water_time = 0.0
	flowing.step(Vector2(player.position.x, player.position.z))
	show_water_changes()

func show_water_changes() -> void:
	for zone: Vector2i in flowing.changed_zones.keys():
		if is_instance_valid(water_pieces.get(zone)):
			water_pieces[zone].free()
		water_pieces.erase(zone)
		var faces: PackedVector3Array = flowing.zone_faces(zone)
		if faces.is_empty():
			continue
		var normals := PackedVector3Array()
		normals.resize(faces.size())
		normals.fill(Vector3.UP)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = faces
		arrays[Mesh.ARRAY_NORMAL] = normals
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var piece := MeshInstance3D.new()
		piece.name = "EauLibre"
		piece.mesh = mesh
		if _water_material == null:
			_water_material = ShaderMaterial.new()
			_water_material.shader = preload("res://shaders/water.gdshader")
			_water_material.set_shader_parameter("tone", 0.85 if is_compat() else 1.0)
			_clip_water()
		piece.material_override = _water_material
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.add_to_group("water")
		add_child(piece)
		water_pieces[zone] = piece
	flowing.changed_zones.clear()
	if not flowing.changed_lakes.is_empty():
		for node in get_tree().get_nodes_in_group("water"):
			if node.has_meta("lake_id") and flowing.changed_lakes.has(node.get_meta("lake_id")):
				node.position.y = flowing.lake_level_now(flowing.changed_lakes[node.get_meta("lake_id")])
		flowing.changed_lakes.clear()
var underwater_veil: ColorRect
const UNDERWATER_COLOR := Color(0.06, 0.24, 0.29)

# 0.0.6.8 : nage : hauteur de l'eau (lacs, rivières, eau libre) à cet endroit, -INF sans eau.
func water_surface(at: Vector2) -> float:
	if flowing != null:
		return flowing.surface_at(at)
	return terrain.water_level_at(at) if terrain != null else -INF

# Courant d'une rivière (m/s, vers l'aval) à cet endroit ; nul hors des rivières.
const RIVER_CURRENT := 1.2

func water_current(at: Vector2) -> Vector2:
	if terrain == null:
		return Vector2.ZERO
	var river: Dictionary = terrain.river_near(at)
	if river.is_empty() or river.distance > river.width:
		return Vector2.ZERO
	return river.direction * RIVER_CURRENT * (1.0 - 0.5 * river.distance / river.width)

func _update_underwater() -> void:
	var view := get_viewport().get_camera_3d() if is_inside_tree() else null
	if view == null or terrain == null:
		return
	var at := view.global_position
	var now: bool = at.y < (flowing.surface_at(Vector2(at.x, at.z)) if flowing != null else terrain.water_level_at(Vector2(at.x, at.z))) - 0.05
	if now == underwater:
		return
	underwater = now
	# 0.0.8.77 : la tête passe sous l'eau (plonger) ou en ressort (émerger).
	if is_instance_valid(sounds) and is_instance_valid(player) and player.swimming:
		play_sound("plonger" if underwater else "emerger", at, -6.0)
	if not is_instance_valid(underwater_veil):
		var layer := CanvasLayer.new()
		layer.layer = -1
		add_child(layer)
		underwater_veil = ColorRect.new()
		underwater_veil.name = "UnderwaterVeil"
		underwater_veil.color = Color(UNDERWATER_COLOR, 0.28)
		underwater_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		underwater_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.add_child(underwater_veil)
	underwater_veil.visible = underwater
	if underwater:
		environment.fog_enabled = true
		environment.fog_mode = Environment.FOG_MODE_DEPTH
		environment.fog_light_color = UNDERWATER_COLOR
		environment.fog_depth_begin = 0.5
		environment.fog_depth_end = 12.0
		environment.fog_sky_affect = 1.0
	else:
		_update_fog()

# 0.0.5.8 : terrain lisse sur toute la base (0.0.5.18 : zones de X et Z −80 à 79) ; base indestructible en dessous.
# 0.0.5.12 : la base (« Roche-mère », incassable) commence à 8 m sous le sol, sous 4 m de terre et 4 m de pierre.
var base_zones_low := Vector2i(-24, -24)
var base_zones_high := Vector2i(23, 23)

# 0.0.6.18 (#175) : zones qui ont un fichier (lu seulement pour celles-là).
var zone_files: Dictionary = {}

# Points changés de tous les fichiers de zone (lus une fois à l'ouverture ; les blocs restent lus par zone).
func _read_terrain_changes() -> void:
	if save_folder.is_empty():
		return
	var folder := save_folder.path_join("zones")
	for file: String in Store.files_in(folder):
		if not file.begins_with("zone_") or not file.ends_with(".bin"):
			continue
		var numbers := file.trim_prefix("zone_").trim_suffix(".bin").split("_")
		if numbers.size() == 3:
			zone_files[Vector3i(int(numbers[0]), int(numbers[1]), int(numbers[2]))] = true
		var saved := Zones.read_zone(folder.path_join(file))
		if saved.has("data"):
			terrain.load_entries(saved.data.get("densite", []))
		elif saved.has("error"):
			_notify(saved.error)
			notice_time = 8.0
		elif saved.has("held"):
			held_file = file

# Pièce de terrain d'une zone : carré plat partagé si rien n'a changé, sinon surface lisse calculée.
func rebuild_terrain_piece(zone: Vector3i, flat_for_now: bool = false, ready_surface: Array = []) -> void:
	var started := Time.get_ticks_usec()
	if terrain_pieces.has(zone):
		terrain_pieces[zone].free()
		terrain_pieces.erase(zone)
	pending_collisions.erase(zone)
	var body := StaticBody3D.new()
	body.name = "Terrain_%d_%d_%d" % [zone.x, zone.y, zone.z]
	body.add_to_group("ground")
	body.set_meta("zone", zone)
	var instance := MeshInstance3D.new()
	instance.material_override = ground_material
	# 0.0.8.11 (rapport Web : les ombres coûtaient 17 ms de GPU ; demande de l'utilisateur : aussi pour les PC bon marché) :
	# le terrain reçoit les ombres mais n'en projette plus (seuls arbres, rochers et personnages), sur le Web comme sur PC.
	# 0.0.8.51 (lot Ombres) : il en projette de nouveau, mais seulement pour les feux et les torches (sa couche,
	# TERRAIN_SHADOW_LAYER, n'est pas dans les ombres du soleil) : leur lumière ne traverse plus la terre ni les murs.
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	instance.layers = TERRAIN_SHADOW_LAYER
	var collision: CollisionShape3D = null
	var faces: Array = []
	if flat_for_now or terrain.is_flat(zone):
		if not SmoothTerrain.ground_zone(zone):
			body.free()
			# 0.0.8.14 : zone vide : le modèle préparé n'est jamais montré (avant : jamais libéré, 200 à l'ouverture, 1 500 après
			# un tour du monde en vol).
			instance.free()
			return
		body.position = Vector3(zone.x, 0, zone.z) * SmoothTerrain.ZONE_SIZE
		instance.mesh = flat_ground_mesh
		collision = CollisionShape3D.new()
		collision.shape = flat_ground_shape
		var middle := SmoothTerrain.ZONE_SIZE - flat_ground_shape.size.x * 0.5
		collision.position = Vector3(middle, -0.5, middle)
	else:
		# 0.0.6.18 (#175) : sommets partagés et triangles par indices (même image, environ 6 fois moins de sommets).
		var surface_at := Time.get_ticks_usec()
		# 0.0.7.20 : surface déjà calculée en petites étapes (file du terrain), sinon d'un coup (gestes, grottes, tout près).
		var surface: Array = ready_surface if not ready_surface.is_empty() else terrain.zone_surface(zone)
		if perf_on:
			_perf("terrain_surface", surface_at)
			var spent := (Time.get_ticks_usec() - surface_at) / 1000.0
			if spent > 20.0:
				perf_slow.append([zone, snappedf(spent, 0.1), surface[0].size(), terrain.caves_in_zone(zone).size(), _player_column()])
		if surface[6].is_empty():
			body.free()
			# 0.0.8.14 : zone vide : le modèle préparé n'est jamais montré (avant : jamais libéré, 200 à l'ouverture, 1 500 après
			# un tour du monde en vol).
			instance.free()
			return
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = surface[0]
		arrays[Mesh.ARRAY_NORMAL] = surface[1]
		arrays[Mesh.ARRAY_COLOR] = surface[2]
		arrays[Mesh.ARRAY_TEX_UV] = surface[3]
		arrays[Mesh.ARRAY_TEX_UV2] = surface[4]
		# 0.0.6.4 : calcaire, charbon, silex (CUSTOM0).
		arrays[Mesh.ARRAY_CUSTOM0] = surface[5]
		arrays[Mesh.ARRAY_INDEX] = surface[6]
		var mesh := ArrayMesh.new()
		var format := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		# 0.0.8.52 (lot Ombres) : coins et creux assombris (CUSTOM1, surface_job.gd).
		if surface.size() > 7 and (surface[7] as PackedFloat32Array).size() == (surface[0] as PackedVector3Array).size():
			arrays[Mesh.ARRAY_CUSTOM1] = surface[7]
			format |= Mesh.ARRAY_CUSTOM_R_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, format)
		instance.mesh = mesh
		faces = [surface[0], surface[6]]
	body.add_child(instance)
	if collision != null:
		body.add_child(collision)
	terrain_node.add_child(body)
	terrain_pieces[zone] = body
	if not faces.is_empty():
		pending_collisions[zone] = faces
		if _near_collision(zone):
			var collision_at := Time.get_ticks_usec()
			_build_collision(zone)
			if perf_on:
				_perf("terrain_collision", collision_at)
	var column := Vector2i(zone.x, zone.z)
	if not column_zones.has(column):
		column_zones[column] = {}
	column_zones[column][zone] = true
	last_section_ms = (Time.get_ticks_usec() - started) / 1000.0

# 0.0.6.18 (#175) : collision du terrain lisse seulement près du joueur (COLLISION_REACH zones autour) ; au loin, seulement
# le dessin. Les triangles en attente (sommets et indices) pèsent bien moins qu'une collision faite.
const COLLISION_REACH := 2
const COLLISION_BUDGET_USEC := 1500
var collision_queue: Array = []

# 0.1.4 (#129) : en Créatif, la portée va jusqu'à 20 m : au-delà de 16 m, un anneau de zones de plus ; dès qu'elle redescend, comme avant.
var collision_rings := COLLISION_REACH

func _collision_reach() -> int:
	return maxi(COLLISION_REACH, ceili(maxf(player.break_reach, player.place_reach) / SmoothTerrain.ZONE_SIZE)) if is_instance_valid(player) else COLLISION_REACH

func _near_collision(zone: Vector3i) -> bool:
	var here := _player_column()
	return maxi(absi(zone.x - here.x), absi(zone.z - here.y)) <= _collision_reach()

# 0.1.4 (#129) : ce que vise le joueur (player.gd, get_target), jamais à travers un sol qu'il voit : une zone sur le chemin dont la collision attend encore
# (déplacement rapide) la reçoit aussitôt ; à travers une colonne pas finie, ou de la terre pleine : hors de portée.
func seen_target(query: PhysicsRayQueryParameters3D) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(query)
	var end: Vector3 = query.to if hit.is_empty() else hit.position
	var low := Vector3i((query.from.min(end) / SmoothTerrain.ZONE_SIZE).floor())
	var high := Vector3i((query.from.max(end) / SmoothTerrain.ZONE_SIZE).floor())
	var late := false
	for x in range(low.x, high.x + 1):
		for z in range(low.z, high.z + 1):
			var column := Vector2i(x, z)
			if shown_columns.has(column) and not built_columns.has(column) and _crosses(Vector3i(x, low.y, z), Vector3i(1, high.y - low.y + 1, 1), query.from, end):
				return {}
			for y in range(low.y, high.y + 1):
				var zone := Vector3i(x, y, z)
				if pending_collisions.has(zone) and _crosses(zone, Vector3i.ONE, query.from, end):
					_build_collision(zone)
					late = true
	if late:
		hit = space.intersect_ray(query)
	return {} if _through_ground(query.from, hit) else hit

func _crosses(low: Vector3i, size: Vector3i, from: Vector3, to: Vector3) -> bool:
	return AABB(Vector3(low) * SmoothTerrain.ZONE_SIZE, Vector3(size) * SmoothTerrain.ZONE_SIZE).grow(0.5).intersects_segment(from, to) != null

# Le fond du monde touché, avec de la terre pleine 1,5 m et 3 m avant lui : le regard a traversé un sol pas encore solide.
func _through_ground(from: Vector3, hit: Dictionary) -> bool:
	if hit.is_empty() or not is_instance_valid(hit.collider) or not hit.collider.is_in_group("ground") or hit.collider.has_meta("zone"):
		return false
	var back: Vector3 = from - hit.position
	return back.length() > 3.0 and [1.5, 3.0].all(func(away: float) -> bool: return terrain.density(SmoothTerrain.point_of(hit.position + back.normalized() * away)) > 0.0)

func _build_collision(zone: Vector3i) -> void:
	var faces: Array = pending_collisions.get(zone, [])
	pending_collisions.erase(zone)
	if faces.is_empty() or not terrain_pieces.has(zone):
		return
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(SmoothTerrain.surface_faces(faces[0], faces[1]))
	var collision := CollisionShape3D.new()
	collision.shape = shape
	terrain_pieces[zone].add_child(collision)

# Le joueur change de zone : collisions des zones voisines tout de suite, puis celles un peu plus loin, peu à peu.
func _update_collisions() -> void:
	if not is_instance_valid(player):
		return
	var here := _player_column()
	var rings := _collision_reach()
	if here != collision_center or rings != collision_rings:
		collision_center = here
		collision_rings = rings
		collision_queue.clear()
		# Cailloux : collisions des colonnes proches faites, celles des colonnes laissées derrière retirées.
		for column: Vector2i in column_pebbles.keys():
			if not _pebble_near(column):
				for node in column_pebbles[column]:
					if is_instance_valid(node):
						node.free()
				column_pebbles.erase(column)
		for x in range(here.x - PEBBLE_REACH, here.x + PEBBLE_REACH + 1):
			for z in range(here.y - PEBBLE_REACH, here.y + PEBBLE_REACH + 1):
				_build_pebble_bodies(Vector2i(x, z))
		var farthest: Array = []
		for x in range(here.x - rings, here.x + rings + 1):
			for z in range(here.y - rings, here.y + rings + 1):
				var ring := maxi(absi(x - here.x), absi(z - here.y))
				for zone: Vector3i in column_zones.get(Vector2i(x, z), {}):
					if not pending_collisions.has(zone):
						continue
					if ring <= 1:
						_build_collision(zone)
					elif ring <= COLLISION_REACH:
						collision_queue.append(zone)
					else:
						farthest.append(zone)
		collision_queue.append_array(farthest)
	var started := Time.get_ticks_usec()
	while not collision_queue.is_empty() and Time.get_ticks_usec() - started < COLLISION_BUDGET_USEC:
		_build_collision(collision_queue.pop_front())

# Herbe écartée là où le terrain a été sculpté (colonne de 50 cm et ses voisines) et dans les déserts.
func _grass_skipped(at: Vector3) -> bool:
	# 0.0.5.15 : pas d'herbe dans les déserts.
	# 0.0.5.20 : ni sur la boue au bord des lacs.
	var column := Vector2i(roundi(at.x / SmoothTerrain.STEP), roundi(at.z / SmoothTerrain.STEP))
	# 0.0.6.15 : ni sur la litière d'aiguilles des pinèdes.
	# 0.0.8.8 : ni là où on l'a arrachée.
	# 0.0.8.15 (#239) : gazon posé : l'herbe repousse là, même sur un sol creusé.
	if turf_cells.has(column) and not pulled_grass.has(column):
		return false
	return pulled_grass.has(column) or terrain.column_changed(column) or terrain.is_desert(Vector2(at.x, at.z)) or terrain.muddy(column) or terrain.needle_floor(column)

func _rebuild_lawn_tile(tile: Vector2i) -> void:
	if is_instance_valid(lawn_tiles.get(tile)):
		lawn_tiles[tile].free()
	lawn_tiles.erase(tile)
	var node: MultiMeshInstance3D = null
	if _worker_lawn_fits(tile):
		node = TerrainMaterials.lawn_node(tile, worker_lawns[tile])
	else:
		# 0.0.8.94 : dalle en plein désert, sans motte posée dans le monde : aucune herbe, rien à calculer.
		var checks: int = terrain.grass_checks(tile)
		if checks != SmoothTerrain.GRASS_NONE or not turf_cells.is_empty():
			node = TerrainMaterials.lawn_tile(tile, generated, terrain_seed, SAND_CENTER, SAND_RADIUS, _lawn_skip(tile, checks), terrain.height_at)
	worker_lawns.erase(tile)
	if node != null:
		lawn.add_child(node)
		lawn_tiles[tile] = node

# 0.0.9.53 (optimisation) : l'herbe reçue d'un fil de calcul est celle de la graine : bonne seulement si le joueur n'a rien
# changé là, comme le regarde _lawn_skip : terrain creusé ou posé (la colonne et ses voisines), blocs, herbe arrachée ou
# gazon posé (carrés d'herbe d'une dalle : colonnes de 50 cm de 16 × dalle à 16 × dalle + 16).
func _worker_lawn_fits(tile: Vector2i) -> bool:
	if not worker_lawns.has(tile) or terrain.zone_column_changed(tile) or not generated.is_empty():
		return false
	if pulled_grass.is_empty() and turf_cells.is_empty():
		return true
	var low := tile * SmoothTerrain.POINTS
	for x in range(low.x, low.x + SmoothTerrain.POINTS + 1):
		for z in range(low.y, low.y + SmoothTerrain.POINTS + 1):
			var column := Vector2i(x, z)
			if pulled_grass.has(column) or turf_cells.has(column):
				return false
	return true

# 0.0.8.94 (optimisation F2 : 2 ms par dalle d'herbe, 0,5 s à l'ouverture d'un monde) : le tri « herbe ou pas » d'une
# dalle ne pose plus, pour chacun de ses 256 carrés d'herbe, les questions dont la réponse est « non » pour toute la
# dalle : terrain sculpté (aucun point changé dans la dalle ni autour), désert, grotte, crevasse, boue, pierre, neige,
# aiguilles (terrain.grass_checks). Rien à demander du tout : pas de tri. Même herbe au carré près que _grass_skipped
# (tests/herbe_test.gd).
const GRASS_CHANGED := 1 << 16

func _lawn_skip(tile: Vector2i, checks: int = -1) -> Callable:
	if checks < 0:
		checks = terrain.grass_checks(tile)
	if terrain.zone_column_changed(tile):
		checks |= GRASS_CHANGED
	if checks == 0 and pulled_grass.is_empty() and turf_cells.is_empty():
		return Callable()
	return _grass_skipped_in.bind(checks)

func _grass_skipped_in(at: Vector3, checks: int) -> bool:
	var column := Vector2i(roundi(at.x / SmoothTerrain.STEP), roundi(at.z / SmoothTerrain.STEP))
	if turf_cells.has(column) and not pulled_grass.has(column):
		return false
	if pulled_grass.has(column) or (checks & GRASS_CHANGED != 0 and terrain.column_changed(column)):
		return true
	return checks & (SmoothTerrain.GRASS_ALL | SmoothTerrain.GRASS_NONE) != 0 and terrain.grass_blocked(column, Vector2(at.x, at.z), checks)

# R + I maintenus : prendre une poignée de matière en vrac (terre, sable, argile, boue, gravier) là où l'on vise,
# après GATHER_SECONDS (plus long que creuser). Survie seulement ; dans la case choisie (0.0.7.5), comme ramasser.
const GATHER_SECONDS := 1.0
const GATHER_ITEMS := {SmoothTerrain.SAND: "sable", SmoothTerrain.DIRT: "terre", SmoothTerrain.CLAY: "argile", SmoothTerrain.MUD: "boue", SmoothTerrain.GRAVEL: "gravier", SmoothTerrain.NEEDLES: "terre"}
var gather_point := Vector3i(999999, 0, 0)
var gather_time := 0.0

static func handful_text(id: String) -> String:
	var name := Inventory.item_name({"objet": id}).to_lower()
	return ("Poignée d'" if name.left(1) in ["a", "e", "i", "o", "u", "é"] else "Poignée de ") + name

func step_gather(delta: float, holding: bool) -> bool:
	if not holding:
		gather_time = 0.0
		gather_point = Vector3i(999999, 0, 0)
		return false
	if game_mode == Inventory.CREATIVE:
		_notify("En Créatif, les matières sont illimitées (inventaire : I).")
		return false
	var hit: Dictionary = player.gesture_target()
	# 0.0.8.44 (demande de l'utilisateur) : sur un pin debout, avec une hache (ou un éclat, plus lent) : de
	# l'écorce de pin (résineuse, pour la torche forte) ; l'arbre reste debout.
	var bark_tree := aimed_wood(hit)
	if not bark_tree.is_empty() and int(bark_tree.tree.get_meta("kind", -1)) == Trees.PINE and not _tree_is_lying(bark_tree.tree):
		return _step_pine_bark(delta, bark_tree)
	# 0.0.8.107 (demande de l'utilisateur) : une pioche en main casse la pierre visée (sol, rocher, caillou) comme Casser,
	# à la taille du geste, avec ses morceaux ; sans pioche, on dit quel mode choisir.
	var stone_aimed: bool = _valid_hit(hit, player.break_reach) and (hit.collider.is_in_group("rocks") or hit.collider.is_in_group("pebbles") or (hit.collider.is_in_group("ground") and terrain.is_stone(dig_center(hit)) and _in_terrain_limits(dig_center(hit))))
	if stone_aimed and tool_speed("pierre") > 1.0:
		gather_time = 0.0
		_gather_dig_frame = Engine.get_physics_frames()
		return step_dig(delta, true, hit, true)
	if not _valid_hit(hit, player.break_reach) or not hit.collider.is_in_group("ground"):
		gather_time = 0.0
		var hint := gather_mode_hint(hit)
		_notify(hint if hint != "" else "Visez la terre ou le sable pour en prendre une poignée.")
		return false
	var point := dig_center(hit)
	# 0.0.8.15 (#239) : sur l'herbe : une motte de gazon (l'herbe disparaît là, le sol ne bouge pas).
	var turf := not aimed_grass(hit).is_empty()
	var aimed := aimed_matter(hit)
	var kind: int = aimed[0]
	if terrain.density(point) <= 0.0 or not _in_terrain_limits(point):
		gather_time = 0.0
		if point.y <= terrain.mother_rock_top:
			_notify("Roche-mère : incassable.")
		return false
	if not GATHER_ITEMS.has(kind):
		gather_time = 0.0
		_notify(stone_mode_hint() if kind in SmoothTerrain.ROCKS or terrain.is_stone(point) else "Rien à prendre ici.")
		return false
	if point != gather_point:
		gather_point = point
		gather_time = 0.0
	# 0.0.8.106 : autant de poignées que la taille du geste ; durée comme creuser (gesture_factor).
	var points: Array = [point] if turf else gather_points(hit, point)
	if points.is_empty():
		gather_time = 0.0
		var why: String = gesture_taken(hit).why
		_notify(why if not why.is_empty() else "Rien à prendre ici.")
		return false
	var seconds := Rules.time("creuser/poignee", GATHER_SECONDS) * points.size() * gesture_factor(points.size())
	gather_time += delta
	if gather_time < seconds:
		show_ring(gather_time / seconds)
		return false
	gather_time = 0.0
	if turf:
		var piece := {"objet": TURF_ITEM, "pile": [{}]}
		if inventory.add_to_selected(piece).added < 1:
			tell_full(put_behind(piece, 0, hit.position))
		_set_grass(hit.position, false)
		show_choice("Motte de gazon (%s)" % Inventory.format_weight(Inventory.unit_weight({"objet": TURF_ITEM})))
		notebook_mark("recuperer")
		return true
	var by_item := {}
	for each: Vector3i in points:
		var item: String = GATHER_ITEMS[_taken_matter(each, {"center": point, "seen": aimed[1]})]
		by_item[item] = by_item.get(item, []) + [each]
	# 0.1.4 (#515, demande de l'utilisateur) : ce qui ne rentre plus quitte aussi le sol, et va derrière le joueur (avant : il restait là).
	var dug := {}
	for each: Vector3i in points:
		dug[each] = [SmoothTerrain.DUG, -1]
	# 0.1.4.1 (#527) : le trou et la matière reposée derrière : zones refaites une seule fois. Refusé (limite du terrain sculpté) : rien n'est pris.
	_refresh_held = true
	if not _apply_terrain(dug):
		_release_refresh()
		return false
	_note_dug(points)
	player.forget_done()
	tell_full(_handfuls_behind(by_item, _take_handfuls(by_item), hit.position))
	_release_refresh()
	notebook_mark("recuperer")
	return true

# Des poignées ({objet: ses sous-cellules}) dans les mains et les poches ; rend combien ont tenu ({objet: nombre}), et le dit ; le reste : _handfuls_behind.
func _take_handfuls(by_item: Dictionary) -> Dictionary:
	var kept := {}
	var texts: PackedStringArray = []
	for id: String in by_item:
		var added := int(inventory.add_to_selected({"objet": id, "nombre": by_item[id].size()}).added)
		kept[id] = added
		if added > 0:
			var text := handful_text(id) if added == 1 else "%d × %s" % [added, handful_text(id).to_lower()]
			texts.append("%s (%s)" % [text, Inventory.format_weight(Inventory.unit_weight({"objet": id}) * added)])
	if not texts.is_empty():
		show_choice(" · ".join(texts))
	return kept

# --- 0.1.4 (#515, demande de l'utilisateur) : Survie : tout ce qu'on récupère et qui ne rentre plus va derrière le joueur ; rien n'est perdu ---
# Les objets, un par un ; la matière creusée redevient du terrain (0.1.4.1, #527 : _ground_behind), et un tas à ramasser (ground_items.gd, drop_heap)
# seulement là où elle n'a pas de place.
# Places essayées, en mètres [derrière, à droite] : la première sans mur entre elle et lui, sur un sol à sa hauteur ; sinon, à ses pieds.
const BEHIND := [Vector2(1.1, 0.0), Vector2(0.9, 0.6), Vector2(0.9, -0.6), Vector2(0.6, 0.0), Vector2(0.0, 0.8), Vector2(0.0, -0.8), Vector2(0.35, 0.0)]
const BEHIND_WAIST := 0.8
const FULL_TEXT := "Plus de place : le reste est derrière vous."

func _behind_ray(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	query.exclude = [player.get_rid()]
	query.hit_back_faces = false
	return get_world_3d().direct_space_state.intersect_ray(query)

# Un point du sol à « away » (à plat) du joueur ; Vector3.INF : un mur devant, ou pas de sol à sa hauteur.
func _behind_at(away: Vector3) -> Vector3:
	var waist := player.global_position + Vector3.UP * BEHIND_WAIST
	if away.length() > 0.01 and not _behind_ray(waist, waist + away + away.normalized() * 0.25).is_empty():
		return Vector3.INF
	var under := _behind_ray(waist + away, waist + away + Vector3.DOWN * (BEHIND_WAIST + 0.8))
	return Vector3.INF if under.is_empty() else under.position

# Ce qu'il jette ou lâche à « away » (à plat) de lui ; un mur là (un tunnel) : la place la plus proche, au pire à ses pieds, jamais dans la roche.
func clear_near(away: Vector3) -> Vector3:
	var waist := player.global_position + Vector3.UP * BEHIND_WAIST
	return player.global_position + away if not is_inside_tree() or _behind_ray(waist, waist + away + away.normalized() * 0.25).is_empty() else behind_player()

func behind_player() -> Vector3:
	var back := player.global_transform.basis.z
	back.y = 0.0
	back = back.normalized() if back.length() > 0.01 else Vector3.BACK
	var side := Vector3(back.z, 0.0, -back.x)
	for place: Vector2 in BEHIND:
		var found := _behind_at(back * place.x + side * place.y)
		if found != Vector3.INF:
			return found
	var under := _behind_ray(player.global_position + Vector3.UP * 0.5, player.global_position + Vector3.DOWN * 6.0)
	return player.global_position if under.is_empty() else under.position

# Ce qui reste de cette case après les « skip » premiers : des poignées en un tas, des objets un par un, tels qu'ils sont. Rend combien.
func put_behind(value: Dictionary, skip: int, from: Vector3) -> int:
	var rest := Inventory.count(value) - skip
	if rest < 1 or not is_instance_valid(ground) or not is_instance_valid(player) or not is_inside_tree():
		return 0
	var spot := behind_player()
	objects_dirty = true
	if ground.is_matter(value):
		ground.drop_heap(value.objet, rest, from, spot)
		return rest
	var away := spot - player.global_position
	away.y = 0.0
	for unit: Dictionary in Inventory.units(value).slice(skip):
		var near := _behind_at(away + Vector3(ground.rng.randf_range(-0.2, 0.2), 0.0, ground.rng.randf_range(-0.2, 0.2)))
		if near == Vector3.INF:
			near = spot
		ground.drop(unit, from, near, func(_at: Vector3) -> float: return near.y, 0.0)
	return rest

# by_item et kept : comme _take_handfuls. as_ground (0.1.4.1, #527) : redevient du terrain ; sinon (« Jeter »), et sans place : en tas.
func _handfuls_behind(by_item: Dictionary, kept: Dictionary, from: Vector3, as_ground := true) -> int:
	var behind := 0
	var rest := {}
	for id: String in by_item:
		var count: int = by_item[id].size() - int(kept.get(id, 0))
		if count > 0:
			rest[int(Inventory.ITEMS[id].matiere)] = count
			behind += count
	var left := _ground_behind(rest) if as_ground else rest
	for id: String in by_item:
		_heap_behind(id, int(left.get(int(Inventory.ITEMS[id].matiere), 0)), from)
	return behind

# En tas ; pendant un geste, une fois les zones refaites (_release_refresh) : sur le sol tel qu'il est après lui.
var _held_heaps: Array = []

func _heap_behind(id: String, count: int, from: Vector3) -> void:
	if count < 1:
		return
	if _refresh_held:
		_held_heaps.append([id, count, from])
	else:
		put_behind({"objet": id, "nombre": count}, 0, from)

# --- 0.1.4.1 (#527, choix de l'utilisateur, 31.12) : poches pleines : la matière creusée redevient du vrai terrain derrière le joueur ---
# D'abord là où « Jeter » la poserait (_throw_spot) ; sinon, un passage étroit : la place libre la plus proche derrière lui, même si elle bouche le passage. Jamais
# sur lui, ni dans le trou qu'il creuse, ni de l'autre côté d'un mur ; seulement là où elle tient toute seule (fall_target : le sable à 34°).
const BACK_REACH := 3.0
# Niveaux de 50 cm au-dessus et au-dessous de ses pieds (au-dessus : le haut d'un escalier qui descend, derrière lui).
const BACK_HIGH := 5
const BACK_LOW := 4
# Un niveau plus haut compte comme 60 cm plus loin : un talus, plutôt qu'un mur dans son dos.
const BACK_CLIMB := 0.6
# Le trou qu'il creuse : ce qu'il a creusé sans s'éloigner de 90 cm (un puits, un passage en plusieurs gestes) ; ce qu'il a laissé derrière lui n'en est plus (une
# marche d'escalier avance d'un mètre).
const HOLE_REACH := 0.9
# [où il était, les sous-cellules creusées]
var _dug_here: Array = []

func _note_dug(points: Array) -> void:
	_dug_here = _dug_here.filter(_dug_from_here)
	_dug_here.append([player.global_position, points])

func _dug_from_here(each: Array) -> bool:
	return Vector2(each[0].x - player.global_position.x, each[0].z - player.global_position.z).length() < HOLE_REACH

# cells : {matière : combien de sous-cellules} ; rend ce qui n'a trouvé aucune place, pareil.
func _ground_behind(cells: Dictionary) -> Dictionary:
	var left := cells.duplicate()
	if cells.values().max() == null or int(cells.values().max()) < 1 or not is_instance_valid(player) or not is_inside_tree():
		return left
	var part_at := Time.get_ticks_usec() if perf_on else 0
	var feet := player.global_position
	var back := _back()
	var hole := {}
	var columns := {}
	for each: Array in _dug_here.filter(_dug_from_here):
		for point: Vector3i in each[1]:
			hole[point] = true
			columns[Vector2i(point.x, point.z)] = Vector3(point) * SmoothTerrain.STEP
	var updates := {}
	var near: Variant = null
	for kind: int in cells:
		var throws := true
		for index in int(cells[kind]):
			var spot := NO_SPOT
			if throws:
				spot = _throw_spot(feet, back, Vector3(-back.z, 0.0, back.x), columns.values(), updates, func(point: Vector3i) -> bool:
					return not hole.has(point) and _spot_clear(point, true) and _would_stay(point, kind, updates))
			if spot == NO_SPOT:
				throws = false
				if near == null:
					near = _air_behind(feet, back).filter(func(each: Array) -> bool: return not hole.has(each[1]) and _in_terrain_limits(each[1]) and not _inside_player(each[1]))
				for each: Array in near:
					var point: Vector3i = each[1]
					if not updates.has(point) and (updates.has(point + Vector3i.DOWN) or terrain.solid(point + Vector3i.DOWN)) and _would_stay(point, kind, updates) and _spot_clear(point):
						spot = point
						break
			if spot == NO_SPOT:
				break
			updates[spot] = [SmoothTerrain.ADDED, kind]
			left[kind] -= 1
	if perf_on:
		_perf("geste_place", part_at)
	# Refusé (limite du terrain sculpté) : rien n'est posé.
	return left if updates.is_empty() or _apply_terrain(updates) else cells.duplicate()

# À plat, vers son dos.
func _back() -> Vector3:
	var back := player.global_transform.basis.z
	back.y = 0.0
	return back.normalized() if back.length() > 0.01 else Vector3.BACK

# Les places vides derrière lui (à côté, au pire), de proche en proche depuis lui : [[éloignement, sous-cellule]…], la plus proche d'abord.
func _air_behind(feet: Vector3, back: Vector3) -> Array:
	var base := SmoothTerrain.point_of(feet)
	if terrain.density(base) > 0.0:
		base += Vector3i.UP
	var open: Array[Vector3i] = []
	var seen := {}
	# Sa colonne, jusqu'au plafond.
	for up in range(BACK_HIGH + 1):
		if terrain.density(base + Vector3i.UP * up) > 0.0:
			break
		seen[base + Vector3i.UP * up] = true
		open.append(base + Vector3i.UP * up)
	var found := []
	var at := 0
	while at < open.size():
		var point := open[at]
		at += 1
		var away := Vector3(point) * SmoothTerrain.STEP - feet
		away.y = 0.0
		found.append([away.length() + maxi(point.y - base.y, 0) * BACK_CLIMB + maxf(0.5 - away.dot(back), 0.0), point])
		for step: Vector3i in [Vector3i.DOWN, Vector3i.UP, Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]:
			var next := point + step
			if seen.has(next) or next.y < base.y - BACK_LOW or next.y > base.y + BACK_HIGH:
				continue
			seen[next] = true
			var flat := Vector3(next.x * SmoothTerrain.STEP - feet.x, 0.0, next.z * SmoothTerrain.STEP - feet.z)
			if flat.length() <= BACK_REACH and flat.dot(back) > -0.3 and terrain.density(next) <= 0.0:
				open.append(next)
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
	return found

# Rien que de l'air à cette place, ni rocher, ni tronc, ni bloc, ni animal ; et rien de tout ça entre elle et lui. straight : pas de terrain non plus (un mur, un bord).
var _spot_ball: SphereShape3D

func _spot_clear(point: Vector3i, straight := false) -> bool:
	var at := Vector3(point) * SmoothTerrain.STEP
	var between := _behind_ray(player.global_position + Vector3.UP * BEHIND_WAIST, at)
	if not between.is_empty() and (straight or not between.collider.is_in_group("ground")):
		return false
	if _spot_ball == null:
		_spot_ball = SphereShape3D.new()
		_spot_ball.radius = 0.2
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _spot_ball
	query.transform.origin = at
	query.collision_mask = 1
	query.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 8).all(func(found: Dictionary) -> bool: return found.collider.is_in_group("ground"))

# Posée là, avec ce que ce geste pose déjà (pending), cette matière tiendrait-elle ? La même règle que la chute (smooth_terrain.gd) ; rien n'est changé.
func _would_stay(point: Vector3i, kind: int, pending: Dictionary) -> bool:
	var tried := pending.duplicate()
	tried[point] = [SmoothTerrain.ADDED, kind]
	var before := {}
	for each: Vector3i in tried:
		before[each] = [terrain.changes.get(each), terrain.materials.get(each)]
		terrain.changes[each] = tried[each][0]
		terrain.materials[each] = tried[each][1]
	var stays: bool = terrain.fall_target(point) == point
	for each: Vector3i in before:
		for part: Array in [[terrain.changes, before[each][0]], [terrain.materials, before[each][1]]]:
			if part[1] == null:
				part[0].erase(each)
			else:
				part[0][each] = part[1]
	return stays

# Plus une seule poignée de cette matière n'entre dans les mains, les poches ou les sacs.
func _no_room_for(id: String) -> bool:
	return inventory.carried_places().all(func(place: Array) -> bool: return inventory.fit_count(place[0], place[1], {"objet": id, "nombre": 1}) < 1)

func tell_full(behind: int) -> void:
	if behind > 0:
		_notify(FULL_TEXT)

# En creusant : dit une fois, jusqu'à ce que tout tienne de nouveau.
var _full_told := false

func _tell_full_once(behind: int) -> void:
	if not _full_told:
		tell_full(behind)
	_full_told = behind > 0

# --- 0.0.8.107 (demande de l'utilisateur) : quand le clic gauche ne fait rien, on dit quoi faire. 0.1.2.6 (#370) : plus de
# modes à choisir : en Auto, le geste évident ; sinon le pinceau du joueur a une case sur Non (Brush.ACTIONS). ---
# Image où step_gather a cassé la pierre à la pioche (step_dig, appelé ensuite par le joueur, ne remet alors rien à zéro).
var _gather_dig_frame := -1

# « au clic gauche », et la case à remettre sur Oui si le pinceau ne le fait pas.
func click_way(action: String) -> String:
	return "au clic gauche" + ("" if player.gestures.has(action) else " (Alt + B : « %s » sur Oui)" % Brush.ACTIONS[action][0])

func stone_mode_hint() -> String:
	return "La pierre ne se prend pas à la main : il faut une pioche (fabrication : F)."

# R + I (ou un pinceau qui récupère) sur ce qui n'est pas de la terre : ce qu'il faut faire à la place ; "" si rien de connu.
func gather_mode_hint(hit: Dictionary) -> String:
	if hit.is_empty() or not is_instance_valid(hit.get("collider")) or not is_instance_valid(player):
		return ""
	if player.camera.global_position.distance_to(hit.position) > player.break_reach + 0.01:
		return ""
	var body: Node = hit.collider
	if _ground_wood(hit) >= 0:
		return "Le bois se coupe %s ; R le ramasse." % click_way("casser")
	if body.is_in_group("trees") or not aimed_wood(hit).is_empty():
		return "Le bois se coupe %s." % click_way("casser")
	if body.is_in_group("ground_items"):
		return "Un objet se ramasse avec R, ou d'un clic court."
	if body.is_in_group("rocks") or body.is_in_group("pebbles"):
		return stone_mode_hint()
	return ""

# 0.0.8.106 (bug signalé par l'utilisateur : Récupérer ne prenait qu'une poignée, quelle que soit la taille du geste) :
# les sous-cellules que prend Récupérer (R + I, ou un pinceau qui garde la matière) : celles du geste (gesture_taken), sauf la pierre
# et ce qui ne se prend pas ; la visée d'abord. Une seule avec un passage : lui se creuse au clic gauche.
func gather_points(hit: Dictionary, center: Vector3i) -> Array:
	if gesture_passage():
		return [center]
	var taken := gesture_taken(hit)
	var points: Array = taken.now.filter(func(point: Vector3i) -> bool: return GATHER_ITEMS.has(_taken_matter(point, taken)))
	points.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return (a - center).length_squared() < (b - center).length_squared())
	return points

# Survie : la matière creusée est rejetée derrière soi en petit tas. Jamais dans le trou qu'on creuse, jamais assez haut
# pour boucher un passage (2 m libres au-dessus, au plus 50 cm plus haut que les pieds) ; mur derrière : sur le côté.
const THROW_CENTERS := [[1.5, 0.0], [1.2, 1.0], [1.2, -1.0], [0.0, 1.5], [0.0, -1.5], [2.5, 0.0]]
const NO_SPOT := Vector3i(999999, 0, 0)

# 0.1.4 (#515) : aucune place (un tunnel, une niche) : en tas à ramasser, à ses pieds s'il le faut (avant : la matière disparaissait).
# 0.1.4.1 (#527) : poches pleines, sauf avec « Jeter » : du terrain là aussi, dans la place libre la plus proche.
func _throw_behind(dug: Array, from: Vector3) -> void:
	var feet := player.global_position
	var back := _back()
	var side := Vector3(-back.z, 0.0, back.x)
	var hole: Array = dug.map(func(entry): return Vector3(entry[0]) * SmoothTerrain.STEP)
	var updates := {}
	var left := {}
	for entry in dug:
		var kind: int = entry[1] if entry[1] >= 0 else SmoothTerrain.DIRT
		if kind in SmoothTerrain.ROCKS:
			continue
		var spot := _throw_spot(feet, back, side, hole, updates)
		if spot != NO_SPOT:
			updates[spot] = [SmoothTerrain.ADDED, kind]
		elif GATHER_ITEMS.has(kind):
			left[GATHER_ITEMS[kind]] = left.get(GATHER_ITEMS[kind], []) + [entry[0]]
	# Refusé (limite du terrain sculpté) : en tas, jamais perdu.
	if not updates.is_empty() and not _apply_terrain(updates):
		for spot: Vector3i in updates:
			if GATHER_ITEMS.has(updates[spot][1]):
				left[GATHER_ITEMS[updates[spot][1]]] = left.get(GATHER_ITEMS[updates[spot][1]], []) + [spot]
	var behind := 0
	for id: String in left if player.gesture.get("matiere", true) else {}:
		behind += _handfuls_behind({id: left[id]}, {}, from, player.gesture.get("garder", true) and _no_room_for(id))
	_tell_full_once(behind)

# fits : la place convient-elle aussi (_ground_behind) ?
func _throw_spot(feet: Vector3, back: Vector3, side: Vector3, hole: Array, pending: Dictionary, fits := Callable()) -> Vector3i:
	for pair in THROW_CENTERS:
		var center := SmoothTerrain.point_of(feet + back * pair[0] + side * pair[1])
		var best := NO_SPOT
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				var top := _pile_top(Vector2i(center.x + dx, center.z + dz), feet, pending)
				if top == NO_SPOT or not _in_terrain_limits(top) or _inside_player(top):
					continue
				var at := Vector3(top) * SmoothTerrain.STEP
				if hole.any(func(dug_at: Vector3): return Vector2(dug_at.x - at.x, dug_at.z - at.z).length() < 0.8):
					continue
				if (best == NO_SPOT or top.y < best.y) and (not fits.is_valid() or fits.call(top)):
					best = top
		if best != NO_SPOT:
			return best
	return NO_SPOT

# Première place libre sur la colonne, au plus 50 cm au-dessus des pieds, avec 2 m libres au-dessus.
func _pile_top(column: Vector2i, feet: Vector3, pending: Dictionary) -> Vector3i:
	var feet_y := SmoothTerrain.point_of(feet).y
	for y in range(feet_y + 2, feet_y - 8, -1):
		var point := Vector3i(column.x, y, column.y)
		if pending.has(point) or terrain.density(point) > 0.0:
			var top := point + Vector3i.UP
			if top.y > feet_y + 1:
				return NO_SPOT
			for height in range(1, 5):
				var above := top + Vector3i.UP * height
				if pending.has(above) or terrain.density(above) > 0.0:
					return NO_SPOT
			return top
	return NO_SPOT

# 0.0.7.8 : any_surface (poser) : aussi sur un rocher, un caillou ou un bloc (demande de l'utilisateur : poser partout).
func _aimed_ground(hit: Dictionary, reach: float, any_surface: bool = false) -> bool:
	if not _valid_hit(hit, reach):
		# 0.0.6 : jamais un clic sans réponse : on dit pourquoi rien ne se passe.
		if hit.is_empty() or not is_instance_valid(hit.get("collider")):
			_notify("Rien à portée : visez le sol à moins de %s m." % str(snappedf(reach, 0.1)).replace(".", ","))
		elif player.distance_to(hit) > reach + 0.01:
			_notify("Trop loin de la forme figée : %s m au plus." % str(snappedf(reach, 0.1)).replace(".", ",") if hit.has("fige") else "Trop loin : %s m au plus." % str(snappedf(reach, 0.1)).replace(".", ","))
		else:
			_notify("Visez le sol pour le sculpter.")
		return false
	var surface: bool = hit.collider.is_in_group("ground") or (any_surface and (hit.collider.is_in_group("rocks") or hit.collider.is_in_group("pebbles") or hit.collider.is_in_group("blocks")))
	if not surface:
		_notify("Visez le sol pour le sculpter.")
		return false
	return true

# Sous-cellules du clic droit (poser, brush_size) : la visée, puis ses voisines dans le plan de la surface visée.
static func gesture_points(center: Vector3i, normal: Vector3, cells: int) -> Array[Vector3i]:
	var axis := 0
	if absf(normal.y) >= absf(normal.x) and absf(normal.y) >= absf(normal.z):
		axis = 1
	elif absf(normal.z) > absf(normal.x):
		axis = 2
	var side_a := Vector3i.ZERO
	var side_b := Vector3i.ZERO
	side_a[(axis + 1) % 3] = 1
	side_b[(axis + 2) % 3] = 1
	var result: Array[Vector3i] = [center]
	if cells >= 2:
		result.append(center + side_a)
	if cells >= 4:
		result.append_array([center + side_b, center + side_a + side_b])
	return result

# 0.0.5.31 : matière du sol sous les pieds (boue et argile : un peu glissantes).
var test_ground_kind := Callable()

func ground_kind_under(at: Vector3) -> int:
	if test_ground_kind.is_valid():
		return test_ground_kind.call()
	var point := SmoothTerrain.point_of(at + Vector3.DOWN * 0.3)
	if terrain.density(point) <= 0.0:
		point += Vector3i.DOWN
	return terrain.materials.get(point, terrain.natural_kind(point))

# 0.0.5.13 : jusqu'à la pierre juste au-dessus de la Roche-mère (la pierre : seulement à la pioche).
func _in_terrain_limits(point: Vector3i) -> bool:
	return point.y > terrain.mother_rock_top and point.y <= terrain.high_point and absi(point.x) <= build_limit * 2 and absi(point.z) <= build_limit * 2

func _inside_player(point: Vector3i) -> bool:
	return AABB(player.global_position + Vector3(-0.33, 0.01, -0.33), Vector3(0.66, 1.78, 0.66)).intersects(AABB(Vector3(point) * SmoothTerrain.STEP - Vector3.ONE * 0.25, Vector3.ONE * 0.5))

# --- 0.0.7.27 (#217) : durées de cassage selon la matière ---
# Survie, à mains nues, par sous-cellule de 50 cm (secondes). Le geste prend la somme de ses sous-cellules (× 0,8 par groupe
# de 4, gesture_factor) ; la pierre se
# casse une sous-cellule à la fois, très lentement et sans rien récupérer ; la Roche-mère jamais. Plus tard, les outils
# diviseront ces durées (pioche ÷ 6 sur la pierre, avec des morceaux ; pelle ÷ 3 sur la terre ; hache ÷ 4 sur le bois).
# Créatif : tout au rythme du clic (Intervalle de casse, 0,3 s par défaut), pierre comprise, sans pioche.
const DIG_SECONDS := {
	SmoothTerrain.SNOW: 0.3, SmoothTerrain.SAND: 0.4, SmoothTerrain.NEEDLES: 0.4, SmoothTerrain.MUD: 0.5,
	SmoothTerrain.DIRT: 0.6, SmoothTerrain.GRAVEL: 0.8, SmoothTerrain.CLAY: 1.0,
	# 0.0.7.28 (demande de l'utilisateur) : pierres deux fois plus rapides (avant : 15, 20 et 30 s).
	# 0.1.4 (#516, sa demande) : 20 % de temps en moins, toutes les pierres et elles seules (avant : 7,5, 10 et 15 s). Un temps réglé dans le panneau
	# de commandes reste celui du joueur ; l'usure des outils garde les temps d'avant (STONE_WEAR).
	SmoothTerrain.LIMESTONE: 6.0, SmoothTerrain.STONE: 8.0, SmoothTerrain.COAL: 8.0,
	SmoothTerrain.DARK_STONE: 12.0, SmoothTerrain.FLINT: 12.0,
}
# 0.1.4 (#516) : l'usure compte ce qui est creusé, pas le temps passé : la pierre use autant qu'avant.
const STONE_WEAR := 1.25
# 0.0.7.28 : en Survie, à mains nues, un rocher se creuse comme sa pierre (une sous-cellule à la fois), un caillou se casse
# en PEBBLE_HAND_SECONDS, sans rien récupérer.
const PEBBLE_HAND_SECONDS := 4.0
# 0.1.2.4 (#274) : le réglage de chaque matière dans le panneau de commandes : clé (« creuser/neige »), nom, image.
const DIG_RULES := {
	SmoothTerrain.SNOW: ["neige", "Neige", "tas:#eef3f7"], SmoothTerrain.SAND: ["sable", "Sable", "sable"], SmoothTerrain.NEEDLES: ["aiguilles", "Aiguilles de pin", "tas:#7a5a34"],
	SmoothTerrain.MUD: ["boue", "Boue", "boue"], SmoothTerrain.DIRT: ["terre", "Terre", "terre"], SmoothTerrain.GRAVEL: ["gravier", "Gravier", "gravier"],
	SmoothTerrain.CLAY: ["argile", "Argile", "argile"], SmoothTerrain.LIMESTONE: ["calcaire", "Calcaire", "calcaire"], SmoothTerrain.STONE: ["pierre", "Pierre", "pierre"],
	SmoothTerrain.COAL: ["charbon", "Charbon", "charbon"], SmoothTerrain.DARK_STONE: ["pierre_sombre", "Pierre sombre", "pierre_sombre"], SmoothTerrain.FLINT: ["silex", "Silex", "silex"],
}
# 0.1.2.5 (#435) : avec un outil (Inventory.TOOL_SPEEDS) : « creuser/pioche_pierre/terre ».
static func dig_tool_key(tool: String, rule: String) -> String:
	return "creuser/%s/%s" % [tool, rule]
# Anneau de chargement seulement pour ce qui dure plus d'une demi-seconde.
const RING_FROM_SECONDS := 0.5
var dig_point: Variant = null
var dig_time := 0.0

# D'origine, sans les réglages du monde.
static func dig_origin(kind: int) -> float:
	if kind == SmoothTerrain.MOTHER_ROCK:
		return INF
	return DIG_SECONDS.get(kind, DIG_SECONDS[SmoothTerrain.DIRT])

# Ce qui use l'outil (0.1.2.4 : sans les réglages du monde ; 0.1.4 : la pierre comme avant ses 20 % de moins).
static func dig_wear(kind: int) -> float:
	return dig_origin(kind) * (STONE_WEAR if kind in SmoothTerrain.ROCKS else 1.0)

# tool (0.1.2.5) : le nom de l'outil tenu, « » : à la main.
static func dig_seconds(kind: int, tool := "") -> float:
	return work_seconds(DIG_RULES.get(kind, DIG_RULES[SmoothTerrain.DIRT])[0], dig_origin(kind), "pierre" if kind in SmoothTerrain.ROCKS else "terre", tool)

# 0.1.2.5 (#435) : durée réglée d'un travail (rule : sa clé dans DIG_RULES, ou « caillou »), à la main ou avec un outil qui l'accélère
# (Inventory.TOOL_SPEEDS), sans la qualité de l'outil (step_dig).
static func work_seconds(rule: String, origin: float, work: String, tool := "") -> float:
	var base := tool_base(tool, work)
	if Rules.active.is_empty():
		return origin / base
	var hand := "creuser/" + rule
	return Rules.time(hand, origin) if base <= 1.0 else Rules.tool_time(dig_tool_key(tool, rule), origin / base, hand, origin)

# Combien de fois un outil va plus vite que la main, sans sa qualité ; 1 : il n'aide pas.
static func tool_base(tool: String, work: String) -> float:
	return maxf(float(Inventory.TOOL_SPEEDS.get(tool, {}).get(work, 1.0)), 1.0)

func _kind_at(point: Vector3i) -> int:
	return terrain.materials.get(point, terrain.natural_kind(point))

# 0.0.8.98 (#310, bug signalé par l'utilisateur : un petit bout de sable au milieu de la terre visé « Motte de gazon », et
# creusé, de la terre rejetée derrière soi) : la couleur du sol mélange les 8 points pleins autour de chaque sommet
# (surface_job.gd) ; un bord de désert d'une seule colonne de 50 cm paraît donc du sable sur plus d'un mètre, alors que la
# visée et le geste lisaient un seul point (souvent de la terre). Ici : la matière qui se voit à cet endroit, comme la
# couleur : la plus présente parmi les points pleins de la sous-cellule (égalité : celle qui n'est pas la terre). Les
# matières posées par le joueur et la pierre restent celles du point (seen_kind_for).
func seen_kind(at: Vector3) -> int:
	var low := Vector3i(floori(at.x / SmoothTerrain.STEP), floori(at.y / SmoothTerrain.STEP), floori(at.z / SmoothTerrain.STEP))
	var counts := {}
	for dx in 2:
		for dy in 2:
			for dz in 2:
				var corner := low + Vector3i(dx, dy, dz)
				if terrain.density(corner) > 0.0:
					var kind := _kind_at(corner)
					var key: int = kind if kind >= 0 else SmoothTerrain.DIRT
					counts[key] = int(counts.get(key, 0)) + 1
	var best := -1
	var best_count := 0
	for kind: int in counts:
		if counts[kind] > best_count or (counts[kind] == best_count and best == SmoothTerrain.DIRT):
			best = kind
			best_count = counts[kind]
	# 0.0.9.13 (#342, signalé par l'utilisateur : une plaque de sable visée « Motte de gazon », près de l'apparition) : la
	# petite plage de 0.0.5.5 (SAND_CENTER) est peinte en sable par le sol (terrain_surface.gdshader) sans matière sable
	# derrière ; sa terre de la graine se voit et compte donc comme du sable (visée, poignée, son, matière rejetée).
	# Les mondes existants sont justes aussi (rien ne change dans la génération).
	if best == SmoothTerrain.DIRT and on_beach(at) and not _placed_around(low):
		return SmoothTerrain.SAND
	return best

# Dans la petite plage dessinée (un peu en deçà de son bord irrégulier).
static func on_beach(at: Vector3) -> bool:
	return Vector2(at.x, at.z).distance_to(SAND_CENTER) < SAND_RADIUS - 0.15

func _placed_around(low: Vector3i) -> bool:
	for dx in 2:
		for dy in 2:
			for dz in 2:
				if terrain.materials.has(low + Vector3i(dx, dy, dz)):
					return true
	return false

# Matière d'un point du sol d'origine telle qu'elle se voit à l'endroit visé : la terre de la graine (-1) prend la matière
# meuble qui se voit (sable, gravier, boue, argile, neige, aiguilles) ; une matière posée ou la pierre ne change pas.
const SEEN_LOOSE := [SmoothTerrain.SAND, SmoothTerrain.GRAVEL, SmoothTerrain.MUD, SmoothTerrain.CLAY, SmoothTerrain.SNOW, SmoothTerrain.NEEDLES]

func seen_kind_for(point: Vector3i, seen: int) -> int:
	var kind := _kind_at(point)
	if (kind < 0 or kind == SmoothTerrain.DIRT) and not terrain.materials.has(point) and seen in SEEN_LOOSE:
		return seen
	return kind

# 0.0.8.101 (signalé par l'utilisateur : le contour de visée restait sur un trou, « vise du vide », et suivait en retard) :
# juste après un coup, la collision du sol creusé n'est pas encore refaite (quelques images) : le rayon touche encore la
# surface d'avant. La sous-cellule visée est alors la première pleine plus loin sur le rayon (1 m au plus) : on creuse
# (et le contour montre) la vraie matière, tout de suite.
func dig_center(hit: Dictionary) -> Vector3i:
	if hit.has("fige"):
		return hit.fige
	var center := SmoothTerrain.point_of(hit.position - hit.normal * 0.3)
	if terrain.density(center) > 0.0 or not is_instance_valid(player):
		return center
	var forward: Vector3 = -player.camera.global_transform.basis.z
	for step in range(1, 5):
		var point := SmoothTerrain.point_of(hit.position + forward * (0.25 * step))
		if terrain.density(point) > 0.0:
			return point
	return center

# --- 0.0.8.103 (#317, demande de l'utilisateur : « on ne récupère que ce qu'on vise, donc ce qu'on voit ») ---
# D'origine, en Survie, un geste (cube) ne creuse et ne rend que la matière visée : terre, sable, gravier, argile, boue, neige,
# aiguilles, pierre, pierre sombre, calcaire, silex, charbon… Les autres sous-cellules du geste restent en place. En Créatif et
# pour un passage : tout. Le joueur choisit dans son pinceau (0.1.2.6, gestures.takes_all).

# Matière d'un point telle que le geste la voit (la terre de la graine prend la matière meuble qui se voit, comme
# seen_kind_for) ; la terre est toujours SmoothTerrain.DIRT (jamais -1).
func matter_at(point: Vector3i, seen: int) -> int:
	var kind := seen_kind_for(point, seen)
	return SmoothTerrain.DIRT if kind < 0 else kind

# La matière visée par « hit » (celle de sa sous-cellule, dig_center) et « seen » pour les autres points du geste.
func aimed_matter(hit: Dictionary) -> Array:
	var seen := seen_kind(hit.position - hit.normal * 0.1)
	return [matter_at(dig_center(hit), seen), seen]

# --- 0.1.2.6 (#370, #317, demandes de l'utilisateur) : le geste suit le pinceau (player.gestures ; formes : gesture_shapes.gd) ---
# Creuser, récupérer, la durée et le contour de visée lisent tous gesture_taken : ce qu'on voit est ce qui part.
const Brush = preload("res://scripts/player/brush.gd")
const Shapes = preload("res://scripts/terrain/gesture_shapes.gd")
const PlacedSteps = preload("res://scripts/terrain/placed_steps.gd")

# Les limites de la Survie : taille d'un geste et décalage ; en Créatif aussi, avec l'interrupteur « Survie » (0.1.3.11, demande de
# l'utilisateur) : ni la vitesse, ni la matière, ni la pierre à la main ne changent.
func tight() -> bool:
	return survival() or player.gestures.as_survival

# Sous-cellules pleines prises au plus d'un seul geste, selon ce qu'on tient (à la main 2, un outil de base 8, Créatif 2048).
func gesture_limit() -> int:
	return Brush.limit(tight(), held_tool().get("objet", ""))

# Un pinceau réglé (ou une zone choisie) plus grand que la limite : contour rouge, le clic ne fait rien (en Auto, le geste se
# réduit tout seul).
func gesture_too_big() -> bool:
	var zone: int = player.corner_cells().size()
	return zone > gesture_limit() if zone > 0 and not player.corners_ordered() and not player.is_frozen(false) else not player.gestures.fits(gesture_limit())

func too_big_text() -> String:
	return _too_big_said(gesture_limit())

func _too_big_said(limit: int) -> String:
	return ("Trop grand ici : %d au plus (B + molette)." if survival() or not tight() else "Trop grand en Survie : %d au plus (« Survie » est allumé, Alt + B).") % limit

# Les sous-cellules du geste visé, avant de regarder si elles sont pleines ; vide : rien, ou trop grand.
func gesture_cells(hit: Dictionary) -> Array[Vector3i]:
	var none: Array[Vector3i] = []
	if hit.is_empty() or gesture_too_big():
		return none
	return _shape_cells(dig_center(hit), hit.normal, player.gestures.gesture_size(gesture_limit()))

# Un passage ; la zone choisie à la souris : seulement si elle en montre un (0.1.3.11).
func gesture_passage() -> bool:
	return player.gestures.is_passage() and (player.corner_cells().is_empty() or player.corners_ordered())

# La zone choisie à la souris (player.corner_cells), sinon la forme du pinceau : décalée, tournée, vers le regard.
func _shape_cells(center: Vector3i, normal: Vector3, size: Vector3i) -> Array[Vector3i]:
	var zone: Array = player.corner_cells()
	if not zone.is_empty():
		return zone
	var gestures: Brush = player.gestures
	var look := _look()
	var offset := gestures.offset(tight())
	if gestures.takes_steps():
		return _forced_steps(center)
	if gestures.is_passage() and not gestures.starts_at_feet():
		return Shapes.steps_cells(gestures.shape(), terrain, _aimed_start(gestures, center), size.y, false)
	if gestures.is_passage():
		# Un tunnel inversé part de la visée et vient vers le joueur : un demi-tour.
		return Shapes.passage(gestures.shape(), terrain, _from(), look, center, size, ceili(player.break_reach / SmoothTerrain.STEP), offset, gestures.turns().x + (2 if gestures.comes_back() else 0), gestures.step())
	return Shapes.cube(center, -look if gestures.follows_look() else normal, look, size, offset, gestures.turns(), gestures.comes_back())

# Sans « Aux pieds » : l'escalier qui part de ce qu'on vise (gesture_shapes.gd, steps_cells).
func _aimed_start(brush: Brush, center: Vector3i) -> Dictionary:
	var ahead := Shapes.heading(_look())
	return {"sens": Shapes.turned(ahead, ahead, Vector2i(brush.turns().x, 0)), "largeur": brush.sizes().largeur, "marches": brush.sizes().marches, "marche": brush.step(),
		"debut": center + Shapes.shift(ahead, brush.offset(tight())), "libre": true}

# Ce que le geste aurait pris, quand il ne peut rien : montré en rouge (world.gd, _aim_blocked).
func wished_cells(center: Vector3i, normal: Vector3, for_right: bool) -> Array[Vector3i]:
	var gestures: Brush = player.gestures
	var brush := gestures.right if for_right else gestures
	var placing := for_right or gestures.takes_steps()
	if not brush.is_passage():
		return placed_cells(center, normal) if for_right else _shape_cells(center, normal, gestures.gesture_size(gesture_limit()))
	if not brush.starts_at_feet():
		return Shapes.steps_cells(brush.run(), terrain, _aimed_start(brush, center), brush.sizes().hauteur, placing, true)
	return Shapes.wished(brush.run(), terrain, _from(), _player_cells(), _look(), center, brush.size(), brush.offset(tight()), brush.turns().x + (2 if brush.comes_back() else 0), brush.step(), placing)

# Le regard, haut et bas compris ; à la verticale, il garde le sens du corps.
func _look() -> Vector3:
	return _still.regard if _still.has("regard") else -player.camera.global_transform.basis.z - player.global_transform.basis.z * 0.01

# Les pieds du joueur ; pour une forme figée (« Figer »), ceux du moment où il l'a figée, comme _look et _player_cells.
var _still := {}

func _from() -> Vector3:
	return _still.pieds if _still.has("pieds") else player.global_position

# Ce qu'on fige : ce qui est visé, d'où, et vers où ; {} : rien à portée.
func frozen_from(hit: Dictionary, for_right: bool) -> Dictionary:
	if not _valid_hit(hit, player.place_reach if for_right else player.break_reach):
		return {}
	var ground_hit: bool = hit.collider.is_in_group("ground")
	if not ground_hit and not for_right:
		return {}
	return {"droit": for_right, "centre": place_center(hit) if for_right else dig_center(hit), "normale": hit.normal, "point": hit.position, "objet": not ground_hit,
		"regard": _look(), "pieds": player.global_position, "corps": _player_cells(), "bloque": false, "taille": player.brush_size}

# La forme du pinceau, refaite à cet endroit : ses sous-cellules (cells), des marches posées qui s'en vont (placed), pas la place (bloque).
func frozen_shape(there: Dictionary) -> Dictionary:
	var made := {"cells": [], "placed": false, "bloque": false}
	var center: Vector3i = there.centre
	_still = there
	if there.droit:
		made.cells = placed_cells(center, there.normale)
	else:
		var size: Vector3i = player.gestures.gesture_size(gesture_limit())
		made.cells = _aimed_steps(center, size).cells
		made.placed = not made.cells.is_empty() or player.gestures.takes_steps()
		if made.cells.is_empty():
			made.cells = _shape_cells(center, there.normale, size)
	made.bloque = not made.cells.any(func(cell: Vector3i) -> bool: return (terrain.density(cell) > 0.0) != there.droit)
	if made.bloque:
		made.cells = wished_cells(center, there.normale, there.droit)
	_still = {}
	return made

# La visée d'une forme figée, pour les gestes : « fige » : la sous-cellule visée alors ; le sol, n'importe lequel (ses morceaux se refont).
func frozen_hit() -> Dictionary:
	var there: Dictionary = player.frozen
	for piece: Variant in terrain_pieces.values():
		if is_instance_valid(piece):
			return {"collider": piece, "position": there.point, "normal": there.normale, "fige": there.centre, "objet": there.objet}
	return {}

# --- 0.1.3.11 (#439) : le clic droit pose une forme (player.gestures.right) ; sans forme choisie, sculpt et ses trois tailles ---
func places_shape() -> bool:
	return not player.gestures.right.is_auto() or mixes_matter() or not player.corner_cells(true).is_empty()

# « Matières différentes » (#504) : en Survie seulement : en Créatif, rien ne s'épuise.
func mixes_matter() -> bool:
	return survival() and player.gestures.right.mixes()

# Ce qui sert à poser, dans l'ordre : [case de la barre, matière, poignées].
func place_stock(kind: int) -> Array:
	if not survival():
		return [[-1, kind, Brush.CREATIVE_LIMIT]]
	if not mixes_matter():
		return [[inventory.held_index(), kind, Inventory.count(inventory.held())]]
	return inventory.matter_slots().map(func(index: int) -> Array:
		var there := inventory.item("bar", index)
		return [index, Inventory.ITEMS[there.objet].matiere, Inventory.count(there)])

# Comme gesture_limit : en posant, la matière est dans une main ; l'outil en pierre qui compte est dans l'autre.
func place_limit() -> int:
	var most := gesture_limit()
	if tight():
		for index: int in Inventory.HANDS:
			most = maxi(most, Brush.limit(true, inventory.item("bar", index).get("objet", "")))
	return most

func place_too_big() -> bool:
	var zone: int = player.corner_cells(true).size()
	return zone > place_limit() if zone > 0 and not player.corners_ordered(true) and not player.is_frozen(true) else not player.gestures.right.fits(place_limit())

# La sous-cellule vide devant la surface visée (voir sculpt, #265).
func place_center(hit: Dictionary) -> Vector3i:
	if hit.has("fige"):
		return hit.fige
	var center := SmoothTerrain.point_of(hit.position + hit.normal * 0.15)
	return _free_beyond(center, hit.normal) if terrain.density(center) > 0.0 else center

# Les sous-cellules du joueur : la plus basse, la plus haute (comme _inside_player).
func _player_cells() -> Array[Vector3i]:
	if _still.has("corps"):
		return _still.corps
	var low := (player.global_position + Vector3(-0.58, -0.24, -0.58)) / SmoothTerrain.STEP
	var high := (player.global_position + Vector3(0.58, 2.04, 0.58)) / SmoothTerrain.STEP
	return [Vector3i(low.floor()) + Vector3i.ONE, Vector3i(high.ceil()) - Vector3i.ONE]

# La forme à poser, avant de regarder si la place est libre (un escalier : seulement ce qui est vide).
func placed_cells(center: Vector3i, normal: Vector3) -> Array[Vector3i]:
	var zone: Array[Vector3i] = player.corner_cells(true)
	if player.corners_ordered(true):
		return zone
	if not zone.is_empty():
		# Du bas vers le haut, étage par étage : la zone est déjà rangée (x, puis y, puis z), rien à comparer (4096 au plus).
		var floors := {}
		for point in zone:
			floors.get_or_add(point.y, []).append(point)
		var levels := floors.keys()
		levels.sort()
		var sorted: Array[Vector3i] = []
		for y: int in levels:
			sorted.append_array(floors[y])
		return sorted
	var brush: Brush = player.gestures.right
	if brush.is_auto():
		# Sans forme : ses trois tailles, comme sculpt.
		return gesture_points(center, normal, SIZE_CELLS[player.brush_size])
	var look := _look()
	if not brush.starts_at_feet() and not brush.is_solid():
		return Shapes.steps_cells(brush.run(), terrain, _aimed_start(brush, center), 0, true)
	if not brush.is_solid():
		return Shapes.stairs(brush.run(), terrain, _from(), _player_cells(), look, center, brush.sizes().largeur, brush.sizes().marches,
			ceili(player.place_reach / (SmoothTerrain.STEP * brush.step().y)), brush.offset(tight()), brush.turns().x, brush.step())
	var floor_y := Shapes.floor_under(terrain, _from(), center) + 1 if brush.at_feet() else Shapes.FREE_FLOOR
	var way := Shapes.growth(normal, look, brush.follows_look() and not brush.at_feet(), brush.comes_back())
	return Shapes.placed(center, normal, look, brush.size(), way, brush.offset(tight()), brush.turns(), floor_y)

# Ce que pose vraiment le geste visé, lu par le geste et par le contour : cells : ses sous-cellules, du bas vers le haut ; need : ce
# qu'il faudrait de poignées pour toute la forme ; held : celles qu'on a (place_stock) ; kinds : la matière de chaque sous-cellule ;
# used : {case: poignées} ; supports : ses appuis sur un rocher, un caillou ou un bloc ; why : pourquoi rien.
func gesture_placed(hit: Dictionary, kind: int) -> Dictionary:
	var made := {"cells": [], "need": 0, "held": 0, "kinds": [], "used": {}, "supports": [], "why": "", "whole": []}
	var limit := place_limit()
	if player.gestures.right.is_auto() and (player.corner_cells(true).is_empty() or player.is_frozen(true)):
		limit = maxi(limit, SIZE_CELLS[player.brush_size])
	if place_too_big():
		made.why = _too_big_said(limit)
		return made
	if player.is_frozen(true) and player.frozen.bloque:
		made.why = FROZEN_BLOCKED
		return made
	var center := place_center(hit)
	var cells: Array = []
	# Loin du joueur, rien à comparer avec lui (2048 sous-cellules, à chaque changement de visée).
	var body := _player_cells()
	var near := AABB(Vector3(body[0]) - Vector3.ONE, Vector3(body[1] - body[0]) + Vector3.ONE * 2.0)
	for point in placed_cells(center, hit.normal):
		if not _in_terrain_limits(point):
			made.why = "Roche-mère : incassable." if point.y <= terrain.mother_rock_top else ("Hauteur maximale atteinte : %d blocs." % roundi(terrain.high_point * SmoothTerrain.STEP) if point.y > terrain.high_point else "Limite de construction atteinte.")
		elif terrain.density(point) <= 0.0:
			if near.has_point(point) and _inside_player(point):
				made.why = "Reculez un peu pour ajouter du terrain."
			else:
				cells.append(point)
	if hit.get("objet", not hit.collider.is_in_group("ground")):
		cells = _rest_on_objects(cells, center, made.supports)
	made.need = cells.size()
	made.whole = cells
	var stock := place_stock(kind)
	made.held = stock.reduce(func(total: int, each: Array) -> int: return total + each[2], 0)
	made.cells = cells.slice(0, mini(limit, made.held))
	_share_matter(made, stock)
	if cells.is_empty() and made.why.is_empty():
		var down: bool = player.corner_cells(true).is_empty() and player.gestures.right.form() == Shapes.STAIRS_DOWN
		made.why = "Pas de vide où descendre." if down else "Déjà plein ici."
	return made

# Chaque case se vide l'une après l'autre, de la sous-cellule la plus basse à la plus haute (à la même hauteur : l'ordre de la forme).
static func _share_matter(made: Dictionary, stock: Array) -> void:
	var cells: Array = made.cells
	made.kinds.resize(cells.size())
	if cells.is_empty():
		return
	if stock.size() == 1:
		made.kinds.fill(stock[0][1])
		made.used[stock[0][0]] = cells.size()
		return
	var order := range(cells.size())
	order.sort_custom(func(a: int, b: int) -> bool: return cells[a].y < cells[b].y or cells[a].y == cells[b].y and a < b)
	var place := 0
	var left: int = stock[0][2]
	for index: int in order:
		while left <= 0:
			place += 1
			left = stock[place][2]
		left -= 1
		made.kinds[index] = stock[place][1]
		made.used[stock[place][0]] = made.used.get(stock[place][0], 0) + 1

# Posée sur un rocher, un caillou ou un bloc (#216, comme sculpt) : chaque colonne descend jusqu'à lui (2 sous-cellules au plus) et
# s'y appuie ; à côté de lui, rien ne la porte. La colonne visée s'appuie toujours.
func _rest_on_objects(cells: Array, center: Vector3i, supports: Array) -> Array:
	var lowest := {}
	for point: Vector3i in cells:
		var column := Vector2i(point.x, point.z)
		if not lowest.has(column) or point.y < lowest[column]:
			lowest[column] = point.y
	var joints := []
	for column: Vector2i in lowest:
		var point := Vector3i(column.x, lowest[column], column.y)
		if terrain.solid(point + Vector3i.DOWN):
			continue
		var surface := _surface_under(Vector3(point) * SmoothTerrain.STEP)
		var touches := not is_nan(surface) and point.y * SmoothTerrain.STEP - BLOB_HALF - surface <= SmoothTerrain.STEP * 2.0
		if touches:
			while point.y * SmoothTerrain.STEP - BLOB_HALF > surface + JOINT_GAP and terrain.density(point + Vector3i.DOWN) <= 0.0 and not _inside_player(point + Vector3i.DOWN):
				point += Vector3i.DOWN
				joints.append(point)
		if (touches or column == Vector2i(center.x, center.z)) and terrain.density(point + Vector3i.DOWN) <= 0.0:
			supports.append(point + Vector3i.DOWN)
	return joints + cells

# Poser la forme visée ; vrai si quelque chose est posé (last_gesture_points : combien).
func place_shape(hit: Dictionary, kind: int) -> bool:
	var part_at := Time.get_ticks_usec() if perf_on else 0
	if not _aimed_ground(hit, player.place_reach, true):
		return false
	var placed := gesture_placed(hit, kind)
	last_gesture_points = placed.cells.size()
	if placed.cells.is_empty():
		_notify(placed.why)
		if not place_too_big() and not player.is_frozen(true):
			player.forget_corners()
		return false
	var updates := {}
	for index in placed.cells.size():
		updates[placed.cells[index]] = [SmoothTerrain.ADDED, placed.kinds[index]]
	if perf_on:
		part_at = _perf_next("geste_viser", part_at)
	# Une grande forme : ses zones se calculent sur plusieurs images, comme en creusant.
	if not _apply_terrain(updates, true):
		return false
	for point: Vector3i in placed.supports:
		if updates.has(point + Vector3i.UP):
			terrain.supports[point] = true
			objects_dirty = true
	if perf_on:
		part_at = _perf_next("geste_terrain", part_at)
	_terrain_sound(true, kind, hit.position)
	# Un escalier qui ne part pas des pieds, posé en plusieurs gestes : il attend la suite, tant qu'il reste de la matière.
	if placed.need > placed.cells.size() and placed.held > placed.cells.size() and player.corner_cells(true).is_empty() and not player.gestures.right.is_solid() and not player.gestures.right.starts_at_feet():
		player.hold_shape(placed.whole, true)
	if not player.corners_ordered(true) or placed.need <= placed.cells.size():
		player.forget_done()
	if survival():
		inventory.use_slots(placed.used, mixes_matter())
	if perf_on:
		_perf("geste_son", part_at)
	return true

# Ce que prend vraiment le geste visé : cells : toutes ses sous-cellules pleines (le contour) ; now : celles de ce geste-ci (une
# grande tranche de passage se creuse en plusieurs fois, la limite à la fois) ; why : pourquoi rien, ou pas plus loin ;
# center, seen : la visée (dig_center, seen_kind) ; placed (0.1.3.11) : des marches posées, qui s'en vont (placed_steps.gd).
func gesture_taken(hit: Dictionary) -> Dictionary:
	return _taken_at(dig_center(hit), hit.normal, seen_kind(hit.position - hit.normal * 0.1))

const FROZEN_BLOCKED := "Pas la place ici : « Figer » la libère (Alt + B)."

func _taken_at(center: Vector3i, normal: Vector3, seen: int) -> Dictionary:
	var made := {"cells": [], "now": [], "why": "", "center": center, "seen": seen, "placed": false}
	var limit := gesture_limit()
	if gesture_too_big():
		made.why = too_big_text()
		return made
	if player.is_frozen(false) and player.frozen.bloque:
		made.why = FROZEN_BLOCKED
		return made
	# Une zone choisie, à portée, où il n'y a plus rien (creusée ou tombée) est oubliée : la visée normale revient.
	var zone: Array = player.corner_cells()
	if not zone.is_empty() and not zone.any(func(point: Vector3i) -> bool: return terrain.density(point) > 0.0):
		player.forget_done()
	var passage := gesture_passage()
	if not passage and terrain.density(center) <= 0.0 and not player.is_frozen(false):
		return made
	# La pierre reste en place sans pioche ; visée elle-même à la main (cube), elle se casse, très lentement.
	var stone_ok: bool = not survival() or player.selected_type == PICKAXE or tool_speed("pierre") > 1.0 or (not passage and terrain.is_stone(center))
	# Seulement la matière visée (0.0.8.103), ou tout (gestures.takes_all) : -1.
	var wanted: int = -1 if player.gestures.takes_all(survival()) else matter_at(center, seen)
	var size: Vector3i = player.gestures.gesture_size(limit)
	# 0.1.3.11 : avec un escalier, une marche posée qu'on vise : c'est son escalier qui part, dans l'ordre de ses marches.
	var held := held_gesture()
	var steps := _aimed_steps(center, size)
	var cells: Array = steps.cells
	made.placed = not cells.is_empty() or player.corners_placed() or player.gestures.takes_steps()
	if cells.is_empty() and (held != ENDS_STEPS or made.placed):
		cells = _shape_cells(center, normal, size)
	# Inversé, ses marches partent d'où qu'on vise : leur matière compte, pas celle du sol visé.
	if wanted >= 0 and player.gestures.takes_steps() and not cells.is_empty() and not cells.has(center):
		wanted = _taken_matter(cells[0], made)
	# Un passage : la tranche la plus proche d'abord, le haut avant le bas (rien ne tombe dessus) ; jamais derrière une
	# tranche où quelque chose reste.
	var sliced: bool = passage and not made.placed
	var slice := size.x * size.y if sliced else maxi(cells.size(), 1)
	for first in range(0, cells.size(), slice):
		var blocked := ""
		for index in slice:
			var point: Vector3i = cells[first + (slice - 1 - index if sliced else index)]
			if terrain.density(point) <= 0.0:
				continue
			if not _in_terrain_limits(point):
				blocked = "Roche-mère : incassable." if point.y <= terrain.mother_rock_top else "Limite de construction atteinte."
			elif not stone_ok and _kind_at(point) in SmoothTerrain.ROCKS:
				blocked = "Pierre : il faut une pioche (fabrication : F)."
			elif wanted >= 0 and _taken_matter(point, made) != wanted:
				blocked = "Une autre matière bloque la suite : « Tout » la prend aussi (Alt + B)." if sliced else "Une autre matière ici : « Tout » la prend aussi (Alt + B)."
			else:
				made.cells.append(point)
		if not blocked.is_empty():
			made.why = blocked
			if sliced:
				break
	if passage and made.cells.is_empty() and made.why.is_empty() and held == NOT_HELD and not player.gestures.is_solid():
		made.why = ("Aucune marche posée devant vous. " if player.gestures.starts_at_feet() else "Visez une marche posée. ") + "« Inverser » n'enlève que du posé (Alt + B)." if player.gestures.takes_steps() else ("Rien à creuser ici. " + ("Des marches entre deux murs s'enlèvent avec « Inverser » ou un pavé (Alt + B)." if steps.walled else "Pour enlever un escalier posé, visez une de ses marches."))
	made.now = made.cells.slice(0, limit) if passage else made.cells
	return made

# 0.1.3.11 : un clic maintenu finit ce qu'il a commencé : creuser (les marches qu'il vient de faire restent), ou enlever des marches
# posées (il ne creuse pas ce qu'il y avait derrière). [le clic, lequel des deux].
const NOT_HELD := -1
const DIGS_ON := 0
const ENDS_STEPS := 1
var _held_click := [0, NOT_HELD]

func held_gesture() -> int:
	return _held_click[1] if _held_click[0] > 0 and _held_click[0] == player._break_pressed_at else NOT_HELD

# Après un geste réussi. Un passage arrêté avant la fin dit pourquoi (une autre matière, la roche-mère).
func _gesture_done(taken: Dictionary) -> void:
	if held_gesture() == NOT_HELD:
		_held_click = [player._break_pressed_at, ENDS_STEPS if taken.placed else DIGS_ON]
	if gesture_passage() and taken.now.size() == taken.cells.size() and not taken.why.is_empty():
		_notify(taken.why)
	# Sans « Aux pieds », la visée avance avec ce qui part : un escalier pris en plusieurs gestes reste où il était.
	if gesture_passage() and not player.gestures.starts_at_feet() and taken.now.size() < taken.cells.size() and player.corner_cells().is_empty():
		player.hold_shape(taken.cells, false, taken.placed)

# D'où part un passage : la sous-cellule où sont les pieds du joueur, ou celle qui le porte (gesture_shapes.gd, carried).
func feet_cell() -> Vector3i:
	return SmoothTerrain.point_of(Shapes.carried(terrain, _from()))

# L'escalier posé qu'on vise, avec une forme d'escalier : {"cells", "walled"} (placed_steps.gd, taken) ; vide : un passage. Une zone
# montrée à la souris passe avant. Gardé tant que rien ne change : en Survie, le clic maintenu le relit à chaque image.
var _steps_key := []
var _steps_made := {}

func _aimed_steps(center: Vector3i, size: Vector3i) -> Dictionary:
	var gestures: Brush = player.gestures
	if gestures.is_solid() or gestures.takes_steps() or held_gesture() == DIGS_ON or not player.corner_cells().is_empty():
		return {"cells": [], "walled": false}
	var tread := gestures.step().y
	var key := [center, terrain_edits, feet_cell(), Shapes.heading(_look()), size, tread]
	if key != _steps_key:
		_steps_key = key
		_steps_made = PlacedSteps.taken(terrain, _from(), _look(), center, size.x, size.z / tread, tread)
	return _steps_made

# « Inverser », au clic gauche : les marches posées à partir des pieds, sans les reconnaître (placed_steps.gd, forced). Gardées comme _steps_made.
var _forced_key := []
var _forced_made: Array[Vector3i] = []

func _forced_steps(center: Vector3i) -> Array[Vector3i]:
	var gestures: Brush = player.gestures
	var key := [center, terrain_edits, feet_cell(), Shapes.heading(_look()), gestures.sizes().hash(), gestures.run(), gestures.starts_at_feet(), gestures.turns(), gestures.offset(tight())]
	if key != _forced_key:
		_forced_key = key
		_forced_made = []
		if not gestures.starts_at_feet():
			var there := _aimed_start(gestures, center)
			_forced_made.assign(PlacedSteps.forced_at(terrain, there.debut, there.sens, there.largeur, there.marches, there.marche, gestures.run() == Shapes.STAIRS_UP))
			return _forced_made
		_forced_made.assign(PlacedSteps.forced(terrain, _from(), _look(), center, gestures.sizes().largeur, gestures.sizes().marches, gestures.step(),
			gestures.run() == Shapes.STAIRS_UP, ceili(player.break_reach / SmoothTerrain.STEP), gestures.offset(tight()), gestures.turns().x))
	return _forced_made

# Les marches posées que montre la souris (player.gd, _step_stairs), d'un bout à l'autre ; sans glisser : celles d'un simple clic.
# made : l'escalier montré (gesture_shapes.gd, steps_between).
func shown_steps(from: Vector3i, to: Vector3i, made: Dictionary) -> Dictionary:
	if player.gestures.takes_steps():
		return {"cells": _forced_steps(from) if from == to else PlacedSteps.shown(terrain, made)}
	var width: int = made.largeur
	var size: Vector3i = player.gestures.size()
	var tread: int = player.gestures.step().y
	if from == to:
		return PlacedSteps.taken(terrain, player.global_position, _look(), from, size.x, size.z / tread, tread)
	return PlacedSteps.between(terrain, player.global_position, _look(), from, to, width, tread)

# La matière d'une sous-cellule du geste ; celle qui se voit à la visée (seen_kind) ne compte que tout près d'elle.
func _taken_kind(point: Vector3i, taken: Dictionary) -> int:
	var away: Vector3i = (point - taken.center).abs()
	return seen_kind_for(point, taken.seen if maxi(away.x, maxi(away.y, away.z)) <= 1 else -1)

func _taken_matter(point: Vector3i, taken: Dictionary) -> int:
	var kind := _taken_kind(point, taken)
	return SmoothTerrain.DIRT if kind < 0 else kind

# Ce que creuse le geste visé en Survie : {"center": la cible (en changer recommence), "cells": combien de sous-cellules, "points":
# lesquelles, "seconds": durée, "wear": durée d'origine (usure), "stone_wear": sa part de pierre, "stone": bool}, vide si rien.
# tool (0.1.2.5) : « seconds » avec cet outil, sans sa qualité ; « wear » reste celle de la main.
func dig_plan(hit: Dictionary, tool := "") -> Dictionary:
	var taken := gesture_taken(hit)
	var points: Array = taken.now
	if points.is_empty():
		return {}
	var total := 0.0
	var wear := 0.0
	var stone_wear := 0.0
	for point: Vector3i in points:
		# 0.0.8.98 (#310) : durée selon la matière qui se voit.
		var kind := _taken_kind(point, taken)
		total += dig_seconds(kind, tool)
		wear += dig_wear(kind)
		if kind in SmoothTerrain.ROCKS:
			stone_wear += dig_wear(kind)
	var factor := gesture_factor(points.size())
	# La visée elle-même, si le geste la prend ; sinon (passage, forme décalée) sa première sous-cellule.
	var target: Vector3i = taken.center if not gesture_passage() and points.has(taken.center) else points[0]
	return {"center": target, "cells": points.size(), "points": points, "seconds": total * factor, "wear": wear * factor, "stone_wear": stone_wear * factor, "stone": terrain.is_stone(target)}

# Demande de l'utilisateur (19.11.2026) : un geste plus grand va plus vite par sous-cellule : chaque groupe de 4 sous-cellules
# multiplie la durée par 0,8 (4 : 80 % de la somme, 8 : 64 %, 12 : 51 %…).
const GESTURE_DISCOUNT := 0.8
# 0.1.2.6 (#370) : le bonus s'arrête là, et un geste plus grand n'est jamais plus court (7 sous-cellules : le temps de 8, pas plus).
const DISCOUNT_CELLS := 16

static func gesture_factor(cells: int) -> float:
	var full := mini(cells, DISCOUNT_CELLS) / 4.0
	var factor := pow(GESTURE_DISCOUNT, floori(full))
	return factor if cells < 1 or cells >= DISCOUNT_CELLS else minf(factor, pow(GESTURE_DISCOUNT, ceili(full)) * 4.0 * ceili(full) / cells)

# Ce que casse la visée en Survie, à mains nues ou avec un outil (tool, comme dig_plan) : le sol (dig_plan), un rocher
# (sous-cellule visée, durée de sa pierre) ou un caillou (PEBBLE_HAND_SECONDS). « center » : la cible (en changer recommence).
func hand_plan(hit: Dictionary, tool := "") -> Dictionary:
	if hit.collider.is_in_group("rocks"):
		var kind := SmoothTerrain.LIMESTONE if int(hit.collider.get_meta("look", 0)) == 1 else SmoothTerrain.STONE
		return {"center": [hit.collider.get_instance_id(), SmoothTerrain.point_of(hit.position - hit.normal * 0.15)], "cells": 1, "seconds": dig_seconds(kind, tool), "wear": dig_wear(kind), "stone_wear": dig_wear(kind), "stone": true}
	if hit.collider.is_in_group("pebbles"):
		return {"center": [hit.collider.get_instance_id()], "cells": 1, "seconds": work_seconds("caillou", PEBBLE_HAND_SECONDS, "pierre", tool), "wear": PEBBLE_HAND_SECONDS * STONE_WEAR, "stone_wear": PEBBLE_HAND_SECONDS * STONE_WEAR, "stone": true}
	if not hit.collider.is_in_group("ground"):
		return {}
	return dig_plan(hit, tool)

# Survie : clic gauche maintenu sur le sol : le temps s'accumule sur la sous-cellule visée (anneau au-delà de 0,5 s),
# puis le geste se fait. Changer de cible recommence.
# 0.0.8.107 : gather : appelé par step_gather (Récupérer, une pioche en main, sur la pierre), en tout mode.
func step_dig(delta: float, holding: bool, aimed: Dictionary = {}, gather := false) -> bool:
	if not gather and _gather_dig_frame == Engine.get_physics_frames():
		return false
	if not holding or game_mode != Inventory.SURVIVAL or not is_instance_valid(player) or (player.left_mode != 0 and not gather) or player.selected_type == PICKAXE:
		dig_point = null
		dig_time = 0.0
		return false
	# aimed : visée donnée (tests) ; sinon celle du joueur.
	var hit: Dictionary = aimed if not aimed.is_empty() else player.gesture_target()
	if not _valid_hit(hit, player.break_reach) or hit.collider.is_in_group("blocks") or _ground_wood(hit) >= 0 or not aimed_wood(hit).is_empty():
		dig_point = null
		dig_time = 0.0
		return false
	var tool := held_tool()
	var tool_id: String = tool.get("objet", "")
	var plan := hand_plan(hit, tool_id)
	if plan.is_empty() or plan.seconds <= 0.0 or is_inf(float(plan.seconds)):
		dig_time = 0.0
		return false
	# 0.0.8.10 (#202) : pioche en pierre en main : la pierre 4 fois plus vite (avec des éclats), la terre 2 fois.
	var work := "pierre" if plan.stone else "terre"
	# 0.1.2.5 (#435) : la vitesse de l'outil est déjà dans plan.seconds (réglable) ; reste sa qualité.
	var seconds: float = plan.seconds / (Inventory.tool_quality(tool) if tool_base(tool_id, work) > 1.0 else 1.0)
	if typeof(plan.center) != typeof(dig_point) or plan.center != dig_point:
		dig_point = plan.center
		dig_time = 0.0
	dig_time += delta
	# 0.0.8.67 : en coups (pioche, ou la main qui gratte) ; même durée qu'avant.
	var strikes := _strike_progress(dig_time - delta, dig_time, seconds, false, hit.position, Color("#6f6b66") if plan.stone else Color("#6b4a2e"), plan.stone)
	if seconds > RING_FROM_SECONDS:
		show_ring(maxf(strikes[1], RING_START))
	if not strikes[0]:
		return false
	dig_point = null
	dig_time = 0.0
	# 0.1.2.6 (#370) : les morceaux seulement si le pinceau prend les matériaux.
	var pick: bool = tool_speed("pierre") > 1.0 and player.gesture.get("matiere", true)
	var wear: float = plan.stone_wear / tool_speed("pierre") + (plan.wear - plan.stone_wear) / tool_speed("terre")
	if hit.collider.is_in_group("rocks"):
		use_tool(work, wear)
		return mine_rock(hit.collider, hit, pick)
	if hit.collider.is_in_group("pebbles"):
		use_tool(work, wear)
		return strike_pebble(hit.collider, true, pick)
	var stones := _stone_kinds(plan.points)
	# 0.1.4.1 (#527) : la pierre qui ne rentre plus se repose derrière : zones refaites une seule fois, après elle (_harvest_dug).
	_harvest_waits = pick and not stones.is_empty()
	var done := sculpt(hit, false)
	if done:
		_debris(hit.position, Color("#6f6b66") if plan.stone else Color("#6b4a2e"))
		if plan.stone:
			_impact_sound(hit.position)
		if pick:
			_harvest_dug(stones, hit.position)
		use_tool(work, wear)
	_release_refresh()
	return done

# 0.0.8.61 (#267) : la pierre cassée donne sa matière selon ce qui a vraiment été cassé : une poignée par sous-cellule
# (1/8 : 1, 1/4 : 2, 1/2 : 4), de chaque sorte de pierre (pierre, pierre sombre, calcaire, silex, charbon).
func _stone_kinds(points: Array) -> Dictionary:
	var kinds := {}
	for point: Vector3i in points:
		if _in_terrain_limits(point) and terrain.density(point) > 0.0 and terrain.is_stone(point):
			kinds[point] = _kind_at(point)
	return kinds

func _harvest_dug(kinds: Dictionary, at: Vector3) -> void:
	var counts := {}
	for point: Vector3i in kinds:
		if terrain.density(point) <= 0.0 and STONE_PIECES.has(kinds[point]):
			counts[kinds[point]] = int(counts.get(kinds[point], 0)) + 1
	if survival() and player.gesture.get("garder", true):
		_pocket_stones(counts, at)
		return
	_release_refresh()
	for kind: int in counts:
		if not survival():
			# 0.1.2.6 (#370) : Créatif, au plus les morceaux de 4 sous-cellules, comme avant (256 en rempliraient le sol).
			stone_harvest(kind, mini(counts[kind], 4), at)
		else:
			leave_pieces(STONE_PIECES[kind], 2 * counts[kind], STONE_PIECE_WEIGHT, at)

# 0.0.8.50 (demande de l'utilisateur) : la pierre du terrain cassée à la pioche donne sa matière, comme la terre ou le
# sable : une poignée par sous-cellule (Pierre, Calcaire, Pierre sombre, Silex), dans la main choisie (sinon ailleurs) ;
# et une fois sur STONE_CHIP_CHANCE, un éclat en plus (pour fabriquer). Le charbon donne toujours du charbon, deux morceaux.
# 0.1.4.1 (#527) : mains et poches pleines : les sous-cellules qui n'entrent pas du tout redeviennent du terrain, de la même roche, derrière le joueur (0.1.4 : en
# tas ; avant : deux éclats chacune) ; entières, elles ne donnent pas d'éclat en plus. counts : {matière : combien de sous-cellules}.
const STONE_MATTER := {SmoothTerrain.STONE: "pierre", SmoothTerrain.DARK_STONE: "pierre_sombre", SmoothTerrain.LIMESTONE: "calcaire", SmoothTerrain.FLINT: "silex"}
const STONE_CHIP_CHANCE := 0.25

func _pocket_stones(counts: Dictionary, at: Vector3) -> void:
	var rest := {}
	# Le reste d'une sous-cellule dont un morceau a tenu : un objet.
	var loose := {}
	for kind: int in counts:
		var cells: int = counts[kind]
		if STONE_MATTER.has(kind):
			var id: String = STONE_MATTER[kind]
			var taken := int(inventory.add_to_selected({"objet": id, "nombre": cells}).added)
			rest[kind] = cells - taken
			if taken > 0:
				show_choice("%s (%s)" % [handful_text(id) + (" × %d" % taken if taken > 1 else ""), Inventory.format_weight(Inventory.unit_weight({"objet": id}) * taken)])
		else:
			var out: int = 2 * cells - int(inventory.add_to_selected(_pieces(STONE_PIECES[kind], 2 * cells, STONE_PIECE_WEIGHT)).added)
			rest[kind] = out / 2
			loose[kind] = out % 2
	var left := _ground_behind(rest)
	_release_refresh()
	var behind := 0
	for kind: int in counts:
		behind += int(rest[kind]) + int(loose.get(kind, 0))
		if STONE_MATTER.has(kind):
			_heap_behind(STONE_MATTER[kind], left[kind], at)
			if int(counts[kind]) > int(rest[kind]) - int(left[kind]) and randf() < STONE_CHIP_CHANCE:
				drop_pieces(STONE_PIECES[kind], 1, STONE_PIECE_WEIGHT, at)
		elif 2 * int(left[kind]) + int(loose[kind]) > 0:
			put_behind(_pieces(STONE_PIECES[kind], 2 * int(left[kind]) + int(loose[kind]), STONE_PIECE_WEIGHT), 0, at)
	tell_full(behind)
	inventory_unsaved = true

static func _pieces(id: String, count: int, weight: float) -> Dictionary:
	return {"objet": id, "pile": range(count).map(func(_index: int) -> Dictionary: return {"poids": weight})}

# 0.1.2.6 (#370) : « Jeter » : les morceaux restent au sol, jamais dans les mains. 0.1.4 (#515) : derrière le joueur en Survie, comme la terre jetée.
func leave_pieces(id: String, pieces: int, weight: float, from: Vector3) -> void:
	if survival():
		put_behind(_pieces(id, pieces, weight), 0, from)
	elif is_instance_valid(ground):
		for index in pieces:
			ground.drop({"objet": id, "poids": weight}, from, clear_near(_beside_player() - player.global_position), _rest_height)

# Creuser le geste visé (gesture_taken). Survie : la matière meuble est rejetée derrière soi ; celle d'un passage va dans les mains
# et les poches (elle le reboucherait).
func _dig_gesture(hit: Dictionary) -> bool:
	# Chantier d'optimisation (après 0.0.8.89) : chronomètres du geste (« geste_viser », « geste_terrain », « geste_son »,
	# « geste_rejet » ; seulement pendant une mesure).
	var part_at := Time.get_ticks_usec() if perf_on else 0
	if not _aimed_ground(hit, player.break_reach):
		return false
	var taken := gesture_taken(hit)
	var points: Array = taken.now
	last_gesture_points = points.size()
	if points.is_empty():
		if held_gesture() != ENDS_STEPS:
			_notify(taken.why if not taken.why.is_empty() else "Rien à creuser ici.")
		return false
	var passage := gesture_passage()
	# 0.0.8.98 (#310) : la matière qui se voit (un bout de sable rejette du sable, pas de la terre).
	var dug := []
	if survival():
		for point: Vector3i in points:
			dug.append([point, _taken_kind(point, taken)])
	# 0.0.8.69 : le son du geste, selon la matière creusée (celle d'avant).
	var heard := _taken_kind(points[0], taken)
	if perf_on:
		part_at = _perf_next("geste_viser", part_at)
	# 0.0.8.93 : matière rejetée derrière soi (Survie) : zones et herbe refaites une seule fois, après le rejet (0.1.4.1 : dans un passage aussi).
	_refresh_held = not dug.is_empty()
	var done := _apply_terrain(dug_updates(points, taken.placed), true)
	if perf_on:
		part_at = _perf_next("geste_terrain", part_at)
	if done:
		if survival():
			_note_dug(points)
		_terrain_sound(false, heard, hit.position)
		_gesture_done(taken)
		# Un passage montré à la souris se finit en plusieurs gestes (_taken_at l'oublie quand il est vide).
		if not passage:
			player.forget_done()
	if perf_on:
		part_at = _perf_next("geste_son", part_at)
	if done and passage:
		_pocket_dug(dug, hit.position)
	elif done and not dug.is_empty():
		_throw_behind(dug, hit.position)
	if not _harvest_waits:
		_release_refresh()
	if perf_on:
		_perf("geste_rejet", part_at)
	return done

# Ce que devient chaque sous-cellule creusée ; dans un passage, un peu plus vide (la place du joueur). placed (0.1.3.11) : des marches posées
# s'en vont, et l'air d'avant revient, même dans les trous qu'on y avait faits : le sol et l'herbe de dessous retrouvent leur forme, le
# monde n'en garde rien.
func dug_updates(points: Array, placed := false) -> Dictionary:
	var value := Shapes.CARVED if gesture_passage() else SmoothTerrain.DUG
	var updates := {}
	for point: Vector3i in points:
		var before := terrain.base_density(point) if placed else 1.0
		updates[point] = [before if before <= 0.0 else value, -1]
	if placed and not points.is_empty():
		_forget_holes(updates)
	return updates

# Les trous faits dans ces marches, de proche en proche, sans sortir de leur place.
func _forget_holes(updates: Dictionary) -> void:
	var around := updates.keys()
	var low: Vector3i = around[0]
	var high := low
	for point: Vector3i in around:
		low = low.min(point)
		high = high.max(point)
	while not around.is_empty():
		var point: Vector3i = around.pop_back()
		for side: Vector3i in [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.UP, Vector3i.DOWN, Vector3i.FORWARD, Vector3i.BACK]:
			var hole := point + side
			if updates.has(hole) or hole != hole.clamp(low, high) or terrain.changes.get(hole, 1.0) > 0.0:
				continue
			var before := terrain.base_density(hole)
			if before <= 0.0:
				updates[hole] = [before, -1]
				around.append(hole)

# Survie, passage : la terre (sable, argile…) dans les mains et les poches ; le reste redevient du terrain derrière soi (0.1.4.1, #527 ; 0.1.4 : en tas),
# dit une fois, jusqu'à ce que tout tienne de nouveau. « Jeter » : tout en tas derrière soi. Sans les matériaux : rien n'est gardé.
func _pocket_dug(dug: Array, from: Vector3) -> void:
	if not player.gesture.get("matiere", true):
		return
	var by_item := {}
	for entry: Array in dug:
		var kind: int = entry[1] if entry[1] >= 0 else SmoothTerrain.DIRT
		if GATHER_ITEMS.has(kind):
			by_item[GATHER_ITEMS[kind]] = by_item.get(GATHER_ITEMS[kind], []) + [entry[0]]
	if player.gesture.get("garder", true):
		_tell_full_once(_handfuls_behind(by_item, _take_handfuls(by_item), from))
	else:
		_handfuls_behind(by_item, {}, from, false)

# Creuser (add false : le geste du pinceau, _dig_gesture) ou poser (add true, matière kind, « cells » sous-cellules). limit (Survie) :
# sous-cellules posées au plus (ce qu'on tient).
func sculpt(hit: Dictionary, add: bool, kind: int = SmoothTerrain.DIRT, cells: int = 1, limit: int = -1) -> bool:
	if not add:
		return _dig_gesture(hit)
	# Chantier d'optimisation (après 0.0.8.89) : chronomètres du geste (« geste_viser », « geste_terrain », « geste_son »,
	# « geste_rejet » ; seulement pendant une mesure).
	var part_at := Time.get_ticks_usec() if perf_on else 0
	if not _aimed_ground(hit, player.place_reach, true):
		return false
	var center := place_center(hit)
	# 0.0.8.61 (#265, signalé par l'utilisateur : « parfois on n'arrive pas à poser un morceau de pierre sur un autre ») :
	# sur le haut arrondi d'une pile de sous-cellules (pierres posées), le point juste devant la surface visée était encore
	# la sous-cellule pleine (« Déjà plein ici ») : on passe à la suivante dans la direction visée (une ou deux au plus, place_center).
	var updates := {}
	var supports: Array[Vector3i] = []
	var message := ""
	# 0.0.7.32 (#216, demande de l'utilisateur : la terre posée sur un rocher flottait au-dessus, jusqu'à 1 m mesuré) :
	# posé sur le dessus d'un rocher, d'un caillou ou d'un bloc, chaque sous-cellule du geste se pose sur la surface sous
	# son propre centre (le rocher descend sur les côtés), et une sous-cellule de joint juste dessous comble le vide quand
	# le dessous de la terre resterait plus de JOINT_GAP au-dessus. Rien dessous (bord du rocher) : pas d'appui, elle tombe.
	var on_object: bool = not hit.collider.is_in_group("ground") and hit.normal.y > 0.5
	for gesture_point in gesture_points(center, hit.normal, cells):
		var point: Vector3i = gesture_point
		var surface_y := NAN
		if on_object:
			surface_y = _surface_under(Vector3(point) * SmoothTerrain.STEP)
			if not is_nan(surface_y):
				point.y = roundi((surface_y + 0.15) / SmoothTerrain.STEP)
		if limit >= 0 and updates.size() >= limit:
			break
		if not _in_terrain_limits(point):
			if point.y <= terrain.mother_rock_top:
				message = "Roche-mère : incassable."
			elif point.y > terrain.high_point:
				message = "Hauteur maximale atteinte : %d blocs." % roundi(terrain.high_point * SmoothTerrain.STEP)
			else:
				message = "Limite de construction atteinte."
			continue
		if terrain.density(point) > 0.0:
			continue
		if _inside_player(point):
			message = "Reculez un peu pour ajouter du terrain."
			continue
		updates[point] = [SmoothTerrain.ADDED, kind]
		var lowest := point
		if on_object and not is_nan(surface_y):
			var joint := point + Vector3i.DOWN
			if point.y * SmoothTerrain.STEP - BLOB_HALF > surface_y + JOINT_GAP and terrain.density(joint) <= 0.0 and not updates.has(joint) and _in_terrain_limits(joint) and not _inside_player(joint) and (limit < 0 or updates.size() < limit):
				updates[joint] = [SmoothTerrain.ADDED, kind]
				lowest = joint
		# 0.0.7.9 : posé sur un rocher, un caillou ou un bloc : appui juste dessous (sinon la matière tombait au travers).
		# 0.0.7.32 : sur le dessus, seulement s'il y a bien une surface dessous (au bord, elle tombe).
		if not hit.collider.is_in_group("ground") and (not on_object or not is_nan(surface_y)) and terrain.density(lowest + Vector3i.DOWN) <= 0.0:
			supports.append(lowest + Vector3i.DOWN)
	if updates.is_empty():
		_notify(message if not message.is_empty() else "Déjà plein ici.")
	last_gesture_points = updates.size()
	if perf_on:
		part_at = _perf_next("geste_viser", part_at)
	var done := _apply_terrain(updates)
	if perf_on:
		part_at = _perf_next("geste_terrain", part_at)
	if done:
		# Refusé (limite du terrain sculpté) : aucun appui non plus.
		for point in supports:
			terrain.supports[point] = true
			objects_dirty = true
		_terrain_sound(true, kind, hit.position)
	if perf_on:
		_perf("geste_son", part_at)
	return done

# 0.0.8.61 (#265) : la première sous-cellule vide après « center », dans la direction (l'axe le plus proche de « normal ») ;
# « center » s'il n'y en a pas à deux pas.
func _free_beyond(center: Vector3i, normal: Vector3) -> Vector3i:
	var axis := Vector3i.ZERO
	if absf(normal.y) >= absf(normal.x) and absf(normal.y) >= absf(normal.z):
		axis.y = 1 if normal.y >= 0.0 else -1
	elif absf(normal.x) >= absf(normal.z):
		axis.x = 1 if normal.x >= 0.0 else -1
	else:
		axis.z = 1 if normal.z >= 0.0 else -1
	for step in range(1, 3):
		if terrain.density(center + axis * step) <= 0.0:
			return center + axis * step
	return center

# 0.0.7.32 (#216) : demi-hauteur d'une sous-cellule seule (terre lisse autour de son point) et vide toléré dessous.
const BLOB_HALF := 0.17
const JOINT_GAP := 0.03

# Haut de la surface (rocher, caillou, bloc ou sol) sous un point : rayon vers le bas ; NAN si rien à 1,5 m dessous.
func _surface_under(at: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.0, at + Vector3.DOWN * 1.5)
	if is_instance_valid(player):
		query.exclude = [player.get_rid()]
	for attempt in range(6):
		var found := space.intersect_ray(query)
		if found.is_empty():
			return NAN
		var body: Object = found.collider
		if body is Node and (body.is_in_group("rocks") or body.is_in_group("pebbles") or body.is_in_group("blocks") or body.is_in_group("ground")):
			return found.position.y
		query.exclude = query.exclude + [found.rid]
	return NAN

# Aplanir : bosses coupées à la hauteur visée, sur un disque autour. 0.0.5.10 : n'ajoute jamais de matière
# (les creux restent : seul Poser ajoute).
func flatten(hit: Dictionary, cells: int = 1) -> bool:
	if not _aimed_ground(hit, player.place_reach):
		return false
	var level := clampf(hit.position.y, terrain.low_point * SmoothTerrain.STEP, terrain.high_point * SmoothTerrain.STEP)
	var center := SmoothTerrain.point_of(hit.position)
	var radius: int = [1, 2, 3][SIZE_CELLS.find(cells)]
	var updates := {}
	for dx in range(-radius, radius + 1):
		for dz in range(-radius, radius + 1):
			if dx * dx + dz * dz > radius * radius:
				continue
			for y in range(floori((level - 1.5) / SmoothTerrain.STEP), ceili((level + 1.5) / SmoothTerrain.STEP) + 1):
				var point := Vector3i(center.x + dx, y, center.z + dz)
				if not _in_terrain_limits(point) or terrain.is_stone(point):
					continue
				var value := clampf(level - y * SmoothTerrain.STEP, -1.0, 1.0)
				var old := terrain.density(point)
				if value >= old - 0.001:
					continue
				updates[point] = [value, -1]
	return _apply_terrain(updates)

# Lisser : chaque point se rapproche de la moyenne de ses 6 voisins (angles et marches adoucis) ;
# 0.0.5.10 : sans créer de matière dans l'air (seul Poser ajoute).
func smooth(hit: Dictionary, cells: int = 1) -> bool:
	if not _aimed_ground(hit, player.place_reach):
		return false
	var center := SmoothTerrain.point_of(hit.position)
	var radius: int = [1, 2, 3][SIZE_CELLS.find(cells)]
	var updates := {}
	for dx in range(-radius, radius + 1):
		for dy in range(-radius, radius + 1):
			for dz in range(-radius, radius + 1):
				if dx * dx + dy * dy + dz * dz > radius * radius:
					continue
				var point := center + Vector3i(dx, dy, dz)
				if not _in_terrain_limits(point) or terrain.is_stone(point):
					continue
				var around := 0.0
				for step in [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.UP, Vector3i.DOWN, Vector3i.FORWARD, Vector3i.BACK]:
					around += terrain.density(point + step)
				var old := terrain.density(point)
				var value := clampf(old * 0.5 + around / 12.0, -1.0, 1.0)
				if absf(value - old) < 0.01:
					continue
				if value > 0.0 and old <= 0.0:
					continue
				updates[point] = [value, -1]
	return _apply_terrain(updates)

# Applique un geste : points changés, zones et herbe autour recalculées une seule fois.
# spread : un gros changement peut se calculer sur plusieurs images (_spread_step).
func _apply_terrain(updates: Dictionary, spread := false) -> bool:
	if updates.is_empty():
		return false
	var fresh := updates.keys().filter(func(point): return not terrain.changes.has(point)).size()
	if terrain.changes.size() + fresh > SmoothTerrain.MAX_CHANGES:
		var left := maxi(SmoothTerrain.MAX_CHANGES - terrain.changes.size(), 0)
		_notify("Limite du terrain sculpté atteinte (points restants dans ce monde : %d, ce geste : %d)." % [left, fresh])
		return false
	var zones := {}
	var tiles := {}
	var part_at := Time.get_ticks_usec() if perf_on else 0
	for point: Vector3i in updates:
		terrain.set_density(point, updates[point][0], updates[point][1])
		# 0.0.8.34 : creusé par le joueur : le sol d'origine tout près (1 m) peut tomber ; posé : rien que la matière posée.
		if float(updates[point][0]) <= 0.0:
			terrain.dug(point)
		else:
			terrain.wake(point)
	if perf_on:
		_perf("geste_points", part_at)
	_refresh_terrain(updates.keys(), spread)
	# 0.1.3.11 (demande de l'utilisateur) : un très grand geste est enregistré tout de suite, ou dès qu'il a fini de tomber (_save_due).
	if updates.size() >= SAVED_GESTURE:
		autosave_time = maxf(autosave_time, autosave_seconds())
	# 0.1.4 (#156) : un geste pendant que ce qui attendait descend doucement : sa chute à lui se fait comme d'habitude.
	if fall_calm:
		fall_calm = false
		fall_judged = false
	return true

const SAVED_GESTURE := 256

# Points changés (geste ou chute) : zones à enregistrer, pièces et herbe autour recalculées une fois.
func _refresh_terrain(points: Array, spread := false) -> void:
	# 0.0.7.20 : un calcul de surface découpé en cours sur ces zones serait périmé : recommencé.
	terrain_edits += 1
	if flowing != null:
		flowing.terrain_changed(points)
	# 0.0.9.2 : le sol des animaux (creusé sous eux : ils tombent ; posé sur eux : ils remontent).
	if animals != null:
		animals.terrain_changed(points)
	# Zone → vrai : sa forme change, à refaire tout de suite. Faux (0.1.4.1, la moitié des zones d'un geste) : seulement l'ombre de ses coins ; elle se refait aux
	# images suivantes (_spread_step). Sa forme et sa collision sont déjà les bonnes : ni fente, ni sol en retard sous les pieds.
	var zones := {}
	var tiles := {}
	# 0.0.8.93 (optimisation S3 : 1,5 ms d'herbe par geste) : l'herbe ne dépend du terrain sculpté que par « cette colonne
	# de 50 cm a-t-elle été changée ? » (_grass_skipped). Ses dalles ne sont refaites que si une colonne vient de passer
	# de « jamais changée » à « changée » ou l'inverse (terrain.flipped_columns) : creuser plus profond au même endroit,
	# ou une chute dans un trou déjà fait, ne refait plus la même herbe.
	var flipped := {}
	for point: Vector3i in points:
		terrain_dirty[SmoothTerrain.point_zone(point)] = true
		for zone in SmoothTerrain.zones_using(point):
			if zone.x >= base_zones_low.x and zone.x <= base_zones_high.x and zone.z >= base_zones_low.y and zone.z <= base_zones_high.y:
				zones[zone] = zones.get(zone, false) or SmoothTerrain.shapes_zone(point, zone)
		var changed_column := Vector2i(point.x, point.z)
		if not terrain.flipped_columns.has(changed_column):
			continue
		flipped[changed_column] = true
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				tiles[Vector2i(floori((point.x + dx * 2) * SmoothTerrain.STEP / 8.0), floori((point.z + dz * 2) * SmoothTerrain.STEP / 8.0))] = true
	for changed_column: Vector2i in flipped:
		terrain.flipped_columns.erase(changed_column)
	# 0.0.8.93 : pendant un geste qui change le terrain deux fois (creuser en Survie : le trou, puis la matière rejetée
	# derrière soi), les zones et l'herbe sont refaites une seule fois, à la fin (_release_refresh) ; le reste (eau,
	# objets posés) se fait tout de suite, comme avant.
	if _refresh_held:
		for zone: Vector3i in zones:
			_held_zones[zone] = zones[zone] or _held_zones.get(zone, false)
		_held_tiles.merge(tiles)
		_held_points.append_array(points)
		_held_spread = _held_spread or spread
		_objects_follow(points)
		return
	_rebuild_changed(zones, tiles, points, true, spread)

var _refresh_held := false
var _held_zones: Dictionary = {}
var _held_tiles: Dictionary = {}
var _held_points: Array = []
var _held_spread := false
# La pierre cassée est encore à ranger (step_dig) : c'est lui qui relâche, pas _dig_gesture.
var _harvest_waits := false

func _release_refresh() -> void:
	_harvest_waits = false
	if not _refresh_held:
		return
	_refresh_held = false
	var zones := _held_zones
	var tiles := _held_tiles
	var points := _held_points
	var spread := _held_spread
	var heaps := _held_heaps
	_held_zones = {}
	_held_tiles = {}
	_held_points = []
	_held_spread = false
	_held_heaps = []
	_rebuild_changed(zones, tiles, points, false, spread)
	for each: Array in heaps:
		put_behind({"objet": each[0], "nombre": each[1]}, 0, each[2])

# Les pièces de terrain des zones changées, les objets posés dessus (« with_objects »), puis l'herbe autour.
# 0.1.2.6 (#370) : un gros changement (plus de SPREAD_CELLS points : geste du Créatif, grosse chute) touche jusqu'à 8 zones, 10 ms
# chacune : leurs surfaces se calculent en petites étapes (surface_job.gd), spread_usec par image, puis se montent toutes
# ensemble (jamais une fente entre deux zones). Un petit geste : tout de suite, comme avant. Les objets posés attendent la fin
# (_settle_objects) : sur un PC lent, ils se posaient sur l'ancien sol et restaient en l'air.
const SPREAD_CELLS := 16
var spread_usec := 6000
const SPREAD_MOUNT_USEC := 500
# Le terrain change sans arrêt, ou un très gros geste : après ce temps d'attente (ms), deux fois plus de calcul par image ; après trois
# fois ce temps, tout d'un coup (0.1.3.11 ; avant : d'un coup tout de suite, 100 ms à 2048 sous-cellules).
const SPREAD_PATIENCE := 400
# Zone → son calcul (null : à commencer).
var _spread: Dictionary = {}
var _spread_edits := 0
var _spread_since := 0
# L'image d'un petit geste a déjà refait ses zones : le calcul de celles qui attendent commence à la suivante.
var _spread_rests := false
# Une de ces zones change de forme, pas seulement d'ombre : les objets posés attendent (_settle_objects).
var _spread_shapes := false

# now : tout finir (enregistrement, essais).
# spent : le temps déjà pris dans cette image par une chute (µs), enlevé de celui du calcul (0.1.3.11 : à 256 sous-cellules, les
# deux s'ajoutaient) ; il en reste toujours un tiers.
func _spread_step(now := false, spent := 0) -> void:
	if _spread.is_empty():
		_spread_shapes = false
		return
	var started := Time.get_ticks_usec()
	var waited := Time.get_ticks_msec() - _spread_since
	var most := spread_usec * (2 if waited > SPREAD_PATIENCE else 1)
	var budget := clampi(most + FALL_BUDGET_USEC - spent, most / 3, most)
	now = now or waited > SPREAD_PATIENCE * 3
	if _spread_rests and not now:
		_spread_rests = false
		return
	_spread_rests = false
	if _spread_edits != terrain_edits:
		_spread_edits = terrain_edits
		for zone: Vector3i in _spread:
			_spread[zone] = null
	for zone: Vector3i in _spread.keys():
		if not column_shown(Vector2i(zone.x, zone.z)):
			_spread.erase(zone)
			continue
		if _spread[zone] == null:
			_spread[zone] = SurfaceJob.new(terrain, zone)
		var left := budget - (Time.get_ticks_usec() - started)
		if not now and (left <= 0 or not _spread[zone].step(left)):
			return
		if now:
			_spread[zone].run()
	# Le montage (dessins et collisions, toutes les zones ensemble) a une image pour lui : jamais avec la fin du calcul (0.1.3.11).
	if not now and Time.get_ticks_usec() - started > SPREAD_MOUNT_USEC:
		return
	var made := _spread
	_spread = {}
	_spread_shapes = false
	for zone: Vector3i in made:
		rebuild_terrain_piece(zone, false, made[zone].result)
	for column: Vector2i in object_settle:
		object_settle[column] = Engine.get_physics_frames()

func _rebuild_changed(zones: Dictionary, tiles: Dictionary, points: Array, with_objects: bool, spread := false) -> void:
	# Chantier d'optimisation (après 0.0.8.89) : chronomètres d'un geste (« geste_surfaces », « geste_objets »,
	# « geste_herbe »), seulement pendant une mesure.
	var part_at := Time.get_ticks_usec() if perf_on else 0
	# 0.0.5.17 : seulement les colonnes affichées ; les autres seront faites en arrivant à portée.
	for zone: Vector3i in zones:
		var column := Vector2i(zone.x, zone.z)
		if column_shown(column):
			if not zone in shown_columns[column]:
				shown_columns[column].append(zone)
			var large := spread and points.size() > SPREAD_CELLS
			if large or not zones[zone]:
				if _spread.is_empty():
					_spread_since = Time.get_ticks_msec()
				_spread[zone] = null
				_spread_rests = not large
				_spread_shapes = _spread_shapes or zones[zone]
			else:
				_spread.erase(zone)
				rebuild_terrain_piece(zone)
	if perf_on:
		part_at = _perf_next("geste_surfaces", part_at)
	if with_objects:
		_objects_follow(points)
	if perf_on:
		part_at = _perf_next("geste_objets", part_at)
	for tile: Vector2i in tiles:
		if column_shown(tile):
			_rebuild_lawn_tile(tile)
	if perf_on:
		_perf("geste_herbe", part_at)

# 0.0.5.11 : la terre et le sable tombent peu à peu (un cran de 50 cm toutes les FALL_SECONDS) ;
# 0.0.5.12 : plus lent (0,15 s par cran au lieu de 0,06), pour bien voir tomber.
const FALL_SECONDS := 0.15
var fall_time := 0.0
const FALL_REFRESH_SECONDS := 0.45
var fall_refresh_time := 0.0
var fall_moved: Dictionary = {}

# 0.0.8.34 (demande de l'utilisateur : la chute montrée peu à peu « seulement si c'est causé par le terrain de base et
# que c'est gros ») : une chute se fait d'un coup (quelques millièmes de seconde par image au plus, les zones refaites
# une seule fois à la fin) ; elle n'est montrée cran par cran que si BIG_FALL points du sol d'origine ou plus tombent
# au premier rang (environ 1 m³).
const BIG_FALL := 6
const FALL_BUDGET_USEC := 2500
var fall_judged := false
var fall_shown := false

# 0.1.4 (#156) : ce qui attendait en l'air vient d'être réveillé (_fall_around) : il descend cran par cran, sauf s'il y en a vraiment beaucoup.
var fall_calm := false

func _settle_terrain(delta: float) -> void:
	var started := Time.get_ticks_usec()
	_fall_around()
	_settle_falls(delta)
	_note_waiting()
	_spread_step(false, Time.get_ticks_usec() - started)
	_settle_objects()

func _settle_falls(delta: float) -> void:
	if terrain.unstable.is_empty():
		fall_time = 0.0
		fall_judged = false
		fall_shown = false
		fall_calm = false
		if not fall_moved.is_empty():
			var waiting: Array = fall_moved.keys()
			fall_moved.clear()
			_refresh_terrain(waiting, true)
		return
	if not fall_judged:
		fall_judged = true
		fall_shown = terrain.natural_fall_size() >= BIG_FALL or fall_calm and terrain.unstable.size() < SmoothTerrain.MANY_UNSTABLE
	if not fall_shown:
		var started := Time.get_ticks_usec()
		while not terrain.unstable.is_empty() and Time.get_ticks_usec() - started < FALL_BUDGET_USEC:
			for point in terrain.settle_step(96, FALL_BUDGET_USEC if terrain.unstable.size() >= SmoothTerrain.MANY_UNSTABLE else 0):
				fall_moved[point] = true
		if terrain.unstable.is_empty() and not fall_moved.is_empty():
			var done: Array = fall_moved.keys()
			fall_moved.clear()
			fall_refresh_time = 0.0
			_refresh_terrain(done, true)
			return
		# 0.1.3.11 : une très grosse chute (un mur de sable de 2048 sous-cellules : une demi-minute) se voit descendre peu à peu.
		fall_refresh_time += delta
		if fall_refresh_time >= FALL_REFRESH_SECONDS and not fall_moved.is_empty() and _spread.is_empty():
			fall_refresh_time = 0.0
			var fallen: Array = fall_moved.keys()
			fall_moved.clear()
			_refresh_terrain(fallen, true)
		return
	fall_time += delta
	if fall_time < FALL_SECONDS:
		return
	fall_time = 0.0
	var moved := terrain.settle_step(96, FALL_BUDGET_USEC if fall_calm else 0)
	# 0.0.7.33 (demande de l'utilisateur : une chute faisait ramer) : les zones touchées sont refaites ensemble, au plus
	# toutes les FALL_REFRESH_SECONDS (avant : à chaque cran, 0,15 s), et dès que tout est retombé.
	for point in moved:
		fall_moved[point] = true
	fall_refresh_time += FALL_SECONDS
	if not fall_moved.is_empty() and (fall_refresh_time >= FALL_REFRESH_SECONDS or terrain.unstable.is_empty()):
		fall_refresh_time = 0.0
		var points: Array = fall_moved.keys()
		fall_moved.clear()
		_refresh_terrain(points, true)

# 0.1.4 (#156) : la distance (zones de 8 m autour du joueur, à l'horizontale) où ce qui peut tomber tombe ; plus loin, le sable attend en l'air.
# Paramètres > Vidéo (app_settings.gd en partie, app.gd à l'ouverture du monde).
func set_terrain_distance(zones: int) -> void:
	terrain_distance = clampi(zones, 1, 32)
	_fall_around()

var _fall_center := Vector2i(999999, 0)
var _fall_distance := -1

# Autour du joueur, seulement quand il change de carré de 8 m (à pied, en vol, revenu au point de départ) ou que la distance change : ce qui attendait et qui est
# maintenant assez près est à vérifier (smooth_terrain.gd, wake_waiting).
func _fall_around() -> void:
	if not is_instance_valid(player):
		return
	var here := Vector2i(floori(player.position.x / SmoothTerrain.ZONE_SIZE), floori(player.position.z / SmoothTerrain.ZONE_SIZE))
	if here == _fall_center and terrain_distance == _fall_distance:
		return
	_fall_center = here
	_fall_distance = terrain_distance
	terrain.fall_low = (here - Vector2i.ONE * terrain_distance) * SmoothTerrain.POINTS
	terrain.fall_high = (here + Vector2i.ONE * (terrain_distance + 1)) * SmoothTerrain.POINTS
	var still := terrain.unstable.is_empty()
	if terrain.waiting_count > 0 and terrain.wake_waiting() > 0 and still:
		fall_calm = true
		fall_judged = false

# La liste de ce qui attend a changé : objets.json est à refaire (world_rocks.gd, _save_objects).
func _note_waiting() -> void:
	if terrain.waiting_changed:
		terrain.waiting_changed = false
		objects_dirty = true

# Tout laisser retomber d'un coup (tests, et avant d'enregistrer en quittant).
const SETTLE_ALL_USEC := 1000000

# 0.1.4 (#156) : seulement autour du joueur, et ce qui tombait déjà ; le reste attend, et la liste de ce qui attend s'enregistre avec les objets.
func settle_all(limit: int = 2000) -> void:
	_fall_around()
	var moved := fall_moved.duplicate()
	fall_moved.clear()
	while not terrain.unstable.is_empty() and limit > 0:
		limit -= 1
		for point in terrain.settle_step(96, SETTLE_ALL_USEC if terrain.unstable.size() >= SmoothTerrain.MANY_UNSTABLE else 0):
			moved[point] = true
	_note_waiting()
	if not moved.is_empty():
		_refresh_terrain(moved.keys())
	_spread_step(true)

# 0.0.5.5 : monde tout plat, sans bloc au départ (demande de l'utilisateur, le terrain deviendra lisse) ;
# une plage de sable plate d'environ 21 m², au niveau de l'herbe, à une dizaine de mètres de l'apparition.
# Peinte par la matière du sol (terrain_surface.gdshader), bord irrégulier ; pas d'herbe dessus.
const SAND_CENTER := WorldBasics.SAND_CENTER
const SAND_RADIUS := WorldBasics.SAND_RADIUS

# reach : portée de l'action (casse ou pose), réglable dans Attributs → Blocs.
func _valid_hit(hit: Dictionary, reach: float) -> bool:
	if hit.is_empty() or not is_instance_valid(hit.get("collider")):
		return false
	if player.distance_to(hit) > reach + 0.01:
		return false
	return hit.collider.is_in_group("blocks") or hit.collider.is_in_group("ground") or hit.collider.is_in_group("rocks") or hit.collider.is_in_group("pebbles")
var perf_slow: Array = []

func set_grass_distance(distance: float) -> void:
	grass_distance = clampf(distance,8.0,96.0)
	TerrainMaterials.grass_range = grass_distance
	for patch in find_children("GrassDetail","MultiMeshInstance3D",true,false):
		TerrainMaterials.set_patch_range(patch, grass_distance)

# 0.0.7.24 : qualité changée en jeu : sol simplifié et densité de l'herbe appliqués tout de suite (avant : à la prochaine
# ouverture du monde).
func set_simple_ground(value: bool) -> void:
	simple_ground = value
	TerrainMaterials.set_simple(value)

func set_grass_density(density: String) -> void:
	if density == grass_density:
		return
	grass_density = density
	TerrainMaterials.density = density
	for tile: Vector2i in lawn_tiles.keys():
		_rebuild_lawn_tile(tile)

# 0.0.6.7 (#124) : eau des rivières de cette colonne : un ruban posé sur le lit, à la hauteur de l'eau, du point de chaque
# morceau de rivière qui commence ici jusqu'au suivant ; rides qui descendent le courant (river.gdshader).
var _river_material: ShaderMaterial
func _show_column_river(column: Vector2i) -> void:
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	for river: Dictionary in terrain.rivers():
		var points: PackedVector2Array = river.points
		for index in range(points.size() - 1):
			if Vector2i(floori(points[index].x / SmoothTerrain.ZONE_SIZE), floori(points[index].y / SmoothTerrain.ZONE_SIZE)) != column:
				continue
			# 0.0.6.24 : bouts de lit creusés dans un lac : pas d'eau dessinée (celle du lac suffit).
			if (index == 0 and river.get("sans_debut", false)) or (index == points.size() - 2 and river.get("sans_fin", false)):
				continue
			var ends := []
			for k in [index, index + 1]:
				var before: Vector2 = points[maxi(k - 1, 0)]
				var after: Vector2 = points[mini(k + 1, points.size() - 1)]
				var side: Vector2 = (after - before).normalized().orthogonal() * river.widths[k] * 0.95
				var y: float = river.beds[k] + SmoothTerrain.RIVER_WATER
				ends.append([Vector3(points[k].x + side.x, y, points[k].y + side.y), Vector3(points[k].x - side.x, y, points[k].y - side.y), river.lengths[k]])
			var a: Vector3 = ends[0][0]
			var b: Vector3 = ends[0][1]
			var c: Vector3 = ends[1][1]
			var d: Vector3 = ends[1][0]
			vertices.append_array([a, b, c, a, c, d])
			uvs.append_array([Vector2(0, ends[0][2]), Vector2(1, ends[0][2]), Vector2(1, ends[1][2]), Vector2(0, ends[0][2]), Vector2(1, ends[1][2]), Vector2(0, ends[1][2])])
	if vertices.is_empty():
		return
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if _river_material == null:
		_river_material = ShaderMaterial.new()
		_river_material.shader = preload("res://shaders/river.gdshader")
		_river_material.set_shader_parameter("tone", 0.66 if is_compat() else 1.0)
	var ribbon := MeshInstance3D.new()
	ribbon.name = "Riviere"
	ribbon.mesh = mesh
	ribbon.material_override = _river_material
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ribbon.add_to_group("water")
	_rocks_parent().add_child(ribbon)
	_column_object(column, ribbon)

# Disque d'eau (surface plate, vue de dessus et de dessous) ; 0.0.5.20 : allongé (half : demi-segment du lac).
# 0.0.5.25 : lacs irréguliers (version 7 et plus) : l'eau suit le contour du lac, jamais par-dessus la rive.
static func lake_water_mesh(terrain, lake: Dictionary) -> ArrayMesh:
	if not lake.has("wobble_scale"):
		return _water_disc(lake.radius + lake.get("bank", 0.0) + 0.25, (lake.end - lake.start) / 2.0)
	var outline: PackedVector2Array = terrain.lake_outline(lake)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for index in range(outline.size()):
		var a := outline[index]
		var b := outline[(index + 1) % outline.size()]
		vertices.append_array([Vector3.ZERO, Vector3(b.x, 0, b.y), Vector3(a.x, 0, a.y)])
		normals.append_array([Vector3.UP, Vector3.UP, Vector3.UP])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

static func _water_disc(radius: float, half: Vector2 = Vector2.ZERO) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 48
	var edge := func(angle: float) -> Vector3:
		var direction := Vector2(cos(angle), sin(angle))
		var at := direction * radius + (half if direction.dot(half) >= 0.0 else -half)
		return Vector3(at.x, 0, at.y)
	for index in range(sides):
		var a := TAU * index / sides
		var b := TAU * (index + 1) / sides
		for at in [Vector3.ZERO, edge.call(b), edge.call(a)]:
			tool.set_normal(Vector3.UP)
			tool.add_vertex(at)
	return tool.commit()
var far_node: Node3D
var far_tiles: Dictionary = {}
var far_queue: Array = []
var near_area := Rect2()
const FAR_BUDGET_USEC := 4000
const FAR_NO_LIMIT := 9223372036854775807
var far_opening := true

func _update_far(center: Vector2i, area: Rect2) -> void:
	far_center = center
	near_area = area
	_clip_water()
	if not is_instance_valid(far_node):
		far_node = Node3D.new()
		far_node.name = "FarTerrain"
		add_child(far_node)
	var wanted := {}
	if _far_active():
		var here := FarTerrain.tile_of(center)
		var reach := ceili(far_distance / float(FarTerrain.TILE_ZONES))
		# 0.0.7.24 (demande de l'utilisateur) : aussi au-delà de la limite du monde (avant : vide bleu pâle) : le relief
		# simplifié continue jusqu'à la distance lointaine ; on ne peut pas y aller (le joueur reste à la limite).
		for x in range(here.x - reach, here.x + reach + 1):
			for z in range(here.y - reach, here.y + reach + 1):
				# 0.0.6 : aussi les carrés à portée du terrain détaillé : ils restent tant que le détail n'est pas affiché.
				wanted[Vector2i(x, z)] = true
	for tile: Vector2i in far_cells.keys():
		if not wanted.has(tile):
			if far_tiles.has(tile):
				far_tiles[tile].free()
				far_tiles.erase(tile)
			far_cells.erase(tile)
	far_queue = far_queue.filter(func(tile: Vector2i): return wanted.has(tile))
	# 0.0.9.21 (#327, F8) : les carrés déjà en file retrouvés dans un dictionnaire (avant : toute la file parcourue pour
	# chacun des 169 × 169 carrés voulus).
	var queued := {}
	for tile: Vector2i in far_queue:
		queued[tile] = true
	for tile: Vector2i in wanted:
		# Nouveau carré ou finesse changée (2 m près du joueur, 4 m, puis 8 m au loin) : à refaire (0.0.5.25 : sinon,
		# rien à faire ; le trou suit les colonnes affichées, _far_follow_column).
		var changed: bool = far_cells.has(tile) and far_cells[tile] != _far_cell(tile)
		if (not far_cells.has(tile) or changed) and not queued.has(tile):
			far_queue.append(tile)
			queued[tile] = true
	var center_tile := FarTerrain.tile_of(center)
	far_queue.sort_custom(func(a: Vector2i, b: Vector2i): return maxi(absi(a.x - center_tile.x), absi(a.y - center_tile.y)) < maxi(absi(b.x - center_tile.x), absi(b.y - center_tile.y)))

var far_center := Vector2i.ZERO
# 0.0.6 : finesse de chaque carré lointain fait (même sans morceau : tout couvert par le détail).
var far_cells: Dictionary = {}
# Colonnes dont le terrain détaillé est vraiment affiché : le lointain s'efface seulement là.
var built_columns: Dictionary = {}

# 0.1.1.3 (#289) : pas de lointain dans le monde de test (rien derrière le bord).
func _far_active() -> bool:
	return far_distance > load_distance and relief and not is_test_world()

# Une colonne affichée ou cachée : les carrés lointains autour refont leur trou en premier (relevé déjà fait),
# dans le temps de chaque image (pas d'à-coup quand toute une rangée change).
func _far_follow_column(column: Vector2i) -> void:
	if not _far_active():
		return
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var tile := FarTerrain.tile_of(column + Vector2i(dx, dz))
			if far_cells.has(tile) and not tile in far_queue:
				far_queue.push_front(tile)

func _clip_water() -> void:
	if _water_material == null:
		return
	var inner := near_area.grow(-2.0) if _far_active() else Rect2(-100000.0, -100000.0, 200000.0, 200000.0)
	_water_material.set_shader_parameter("near_rect", Vector4(inner.position.x, inner.position.y, inner.end.x, inner.end.y))

func _far_cell(tile: Vector2i) -> float:
	# Au bord du terrain détaillé : toujours fin (pas de relief grossier qui dépasse).
	if Rect2(Vector2(tile) * FarTerrain.TILE_METERS, Vector2.ONE * FarTerrain.TILE_METERS).intersects(near_area):
		return FarTerrain.CELL
	var here := FarTerrain.tile_of(far_center)
	var ring := maxi(absi(tile.x - here.x), absi(tile.y - here.y))
	return FarTerrain.CELL if ring <= 2 else (FarTerrain.CELL * 2.0 if ring <= 4 else FarTerrain.CELL * 4.0)

# 0.0.5.25 : relevés gardés (finesse comprise) : ne recalcule jamais un carré déjà vu.
var far_surveys: Dictionary = {}

func _far_survey(tile: Vector2i) -> Dictionary:
	var cell := _far_cell(tile)
	var key := Vector3i(tile.x, tile.y, int(cell))
	if not far_surveys.has(key):
		if far_surveys.size() >= FAR_SURVEYS_MAX:
			_forget_far_surveys()
		far_surveys[key] = FarTerrain.new_survey(tile, cell)
	return far_surveys[key]

# 0.0.8.14 (rapport d'optimisation : 2 256 relevés gardés après deux tours du monde en vol, environ 15 Ko chacun) : au-delà de
# FAR_SURVEYS_MAX, ceux des carrés loin de la vue sont oubliés (refaits par les fils de calcul si on y revient).
const FAR_SURVEYS_MAX := 400

func _forget_far_surveys() -> void:
	var here := FarTerrain.tile_of(far_center)
	var keep := int(ceil(float(far_distance) / FarTerrain.TILE_ZONES)) + 3
	for key: Vector3i in far_surveys.keys():
		if maxi(absi(key.x - here.x), absi(key.y - here.y)) > keep and not worker_far.has(key):
			far_surveys.erase(key)

func _build_far_tile(tile: Vector2i, deadline: int = FAR_NO_LIMIT) -> bool:
	var survey := _far_survey(tile)
	if not FarTerrain.advance(terrain, survey, deadline):
		return false
	if far_tiles.has(tile):
		far_tiles[tile].free()
		far_tiles.erase(tile)
	far_cells[tile] = survey.cell
	# Le terrain lointain passe 2 m sous le bord du terrain détaillé : pas de fente entre les deux.
	# 0.0.6 : seulement sous les colonnes déjà affichées (built_columns), pas sous toute la distance d'affichage.
	var mesh := FarTerrain.mesh_of(survey, Rect2(), built_columns)
	if mesh == null:
		return true
	var piece := MeshInstance3D.new()
	piece.name = "Lointain_%d_%d" % [tile.x, tile.y]
	piece.mesh = mesh
	piece.set_meta("cell", survey.cell)
	piece.material_override = FarTerrain.material()
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	far_node.add_child(piece)
	far_tiles[tile] = piece
	return true

func _process_far_queue(budget_usec: int = FAR_BUDGET_USEC) -> void:
	# Beaucoup de carrés à faire à l'ouverture du monde : deux fois plus de temps par image. 0.0.6.18 (#175) : seulement
	# à l'ouverture (en vol, la file dépasse souvent 20 carrés : 8 ms par image en plus du terrain, des à-coups).
	var deadline := Time.get_ticks_usec() + (budget_usec * 2 if far_opening and far_queue.size() > 20 else budget_usec)
	if far_queue.is_empty():
		far_opening = false
	# 0.0.8.13 : relevés faits par les fils de calcul ; ici, seulement le maillage d'un relevé fini.
	var by_workers := _workers_on()
	if by_workers and not far_queue.is_empty():
		_dispatch_worker_far()
	while not far_queue.is_empty() and Time.get_ticks_usec() < deadline:
		if by_workers:
			var front := _far_survey(far_queue[0])
			if front.next < front.side:
				return
		if not _build_far_tile(far_queue[0], deadline):
			return
		far_queue.pop_front()

# Sol dessiné (collision du terrain seulement) sous un point, entre « above » au-dessus et « below » au-dessous d'une
# hauteur attendue ; NAN sans mesure.
func _drawn_ground(x: float, z: float, expected: float, above := 0.6, below := 0.6) -> float:
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(Vector3(x, expected + above, z), Vector3(x, expected - below, z), 1)
	var skip := []
	if is_instance_valid(player):
		skip.append(player.get_rid())
	for attempt in range(4):
		query.exclude = skip
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return NAN
		if is_instance_valid(hit.collider) and hit.collider.is_in_group("ground"):
			return hit.position.y
		skip.append(hit.rid)
	return NAN
