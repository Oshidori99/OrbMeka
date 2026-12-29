extends SceneTree
# 0.0.8.13 « Plusieurs cœurs » : les fils de calcul du terrain (terrain_workers.gd, une copie du terrain chacun) donnent
# exactement les mêmes nombres que le fil principal (même graine = même monde) : hauteurs, surfaces des zones, relevés du
# lointain ; montagnes tirées pareil dans tous les fils ; dans le monde, les colonnes de la graine viennent des fils, une
# colonne changée par le joueur est faite ici ; fils arrêtés quand le monde se ferme.
# 0.0.8.95 (optimisation F1) : les zones de grotte aussi (mêmes surfaces qu'ici, anciennes générations comprises ; dans le
# monde, elles viennent des fils, sauf celles d'une colonne changée par le joueur).
# 0.0.9.53 (optimisation) : l'herbe et les cailloux de la graine aussi (montagne, désert, pinède, rive…) ; dans le monde,
# jamais l'herbe d'origine sur un sol creusé ou posé, sous un bloc, là où elle a été arrachée ou là où elle a repoussé.
const Essais = preload("res://tools/essais.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const FarTerrain = preload("res://scripts/terrain/far_terrain.gd")
const TerrainMaterials = preload("res://scripts/terrain/terrain_materials.gd")
const TerrainWorkers = preload("res://scripts/terrain/terrain_workers.gd")
const WorldScript = preload("res://scripts/world/world.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	Essais.du_test("workers")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _wait_ready(workers: RefCounted, count: int) -> bool:
	var start := Time.get_ticks_msec()
	while workers.ready_count() < count and Time.get_ticks_msec() - start < 60000:
		await process_frame
	return workers.ready_count() >= count

func _wait_results(workers: RefCounted, wanted: int) -> Array:
	var got: Array = []
	var start := Time.get_ticks_msec()
	while got.size() < wanted and Time.get_ticks_msec() - start < 60000:
		got.append_array(workers.take_results())
		await process_frame
	return got

# Zones de grotte autour d'une colonne, regroupées par colonne.
func _caves_by_column(terrain: SmoothTerrain, center: Vector2i, reach: int) -> Dictionary:
	var by_column := {}
	for zone: Vector3i in terrain.cave_zones_near(center, reach):
		var column := Vector2i(zone.x, zone.z)
		if not by_column.has(column):
			by_column[column] = []
		if not by_column[column].has(zone):
			by_column[column].append(zone)
	return by_column

# L'herbe de la graine sur une colonne, calculée ici avec toutes les questions posées à chaque carré (_grass_skipped du
# monde, sans changement du joueur).
func _seed_lawn(terrain: SmoothTerrain, column: Vector2i, terrain_seed: int) -> PackedFloat32Array:
	var skip := func(at: Vector3) -> bool:
		var spot := Vector2i(roundi(at.x / SmoothTerrain.STEP), roundi(at.z / SmoothTerrain.STEP))
		return terrain.is_desert(Vector2(at.x, at.z)) or terrain.muddy(spot) or terrain.needle_floor(spot)
	return TerrainMaterials.lawn_buffer(column, {}, terrain_seed, WorldScript.SAND_CENTER, WorldScript.SAND_RADIUS, skip, terrain.height_at)

# Colonnes où l'herbe et les cailloux changent le plus : pied et haut des montagnes, rives, rivières, pinèdes, bord des
# déserts, plage du départ.
func _varied_columns(terrain: SmoothTerrain) -> Array[Vector2i]:
	var spots: Array[Vector2] = [WorldScript.SAND_CENTER]
	for found: Dictionary in terrain._all_mountains().slice(0, 4):
		for turn in range(4):
			spots.append(found.center + Vector2.from_angle(turn * TAU / 4.0) * found.radius * [0.2, 0.75, 0.9, 1.05][turn])
	for lake: Dictionary in terrain.all_lakes().slice(0, 6):
		spots.append((lake.start + lake.end) / 2.0 + Vector2(0.0, float(lake.radius) + 2.0))
	for river: Dictionary in terrain.rivers().slice(0, 3):
		spots.append(river.points[river.points.size() / 2])
	for forest: Dictionary in terrain.forests().slice(0, 8):
		if forest.kind == SmoothTerrain.FOREST_PINE:
			spots.append(forest.center + Vector2(forest.radius, 0.0))
	var edges := 0
	for x in range(-47, 47):
		for z in range(-47, 47, 5):
			var at := (Vector2(x, z) + Vector2(0.5, 0.5)) * 8.0
			if edges < 5 and terrain.is_desert(at) != terrain.is_desert(at + Vector2(8.0, 0.0)):
				edges += 1
				spots.append(at + Vector2(4.0, 0.0))
	var result: Array[Vector2i] = []
	for spot in spots:
		var column := Vector2i(floori(spot.x / 8.0), floori(spot.y / 8.0))
		if not column in result:
			result.append(column)
	return result

# Carrés d'herbe montrés sur une dalle, et ceux que le monde y mettrait en calculant tout ici.
func _shown_grass(world: Node3D, tile: Vector2i) -> int:
	var node: Variant = world.lawn_tiles.get(tile)
	return node.multimesh.instance_count if is_instance_valid(node) else 0

func _wanted_grass(world: Node3D, tile: Vector2i) -> int:
	return TerrainMaterials.lawn_points(tile, world.generated, world.terrain_seed, world.SAND_CENTER, world.SAND_RADIUS, world._grass_skipped, world.terrain.height_at).size()

# Une dalle refaite alors que l'herbe d'un fil de calcul vient d'arriver : comme calculée ici, et l'herbe reçue oubliée.
func _lawn_after(world: Node3D, tile: Vector2i, received: PackedFloat32Array) -> bool:
	world.worker_lawns[tile] = received
	world._rebuild_lawn_tile(tile)
	return _shown_grass(world, tile) == _wanted_grass(world, tile) and _shown_grass(world, tile) != received.size() / 16 and not world.worker_lawns.has(tile)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var seed := 3463503054
	var options := Generation.defaults()
	# Montagnes : le même tirage dans deux fils à la fois (avant : un seul tirage partagé, les fils se seraient mélangés).
	var here := []
	for x in range(-40, 40):
		here.append(Generation.zone_mountain(seed, Vector2i(x, 7), options))
	var threads: Array[Thread] = []
	for index in range(3):
		var thread := Thread.new()
		thread.start(func() -> Array:
			var list := []
			for round in range(20):
				list = []
				for x in range(-40, 40):
					list.append(Generation.zone_mountain(seed, Vector2i(x, 7), options))
			return list)
		threads.append(thread)
	var same := true
	for thread in threads:
		same = same and str(thread.wait_to_finish()) == str(here)
	check(same, "mountains drawn the same in several threads at once")
	# Terrain préparé ici (fil principal) et deux fils de calcul.
	var main := SmoothTerrain.new()
	main.setup(seed, WorldScript.flat_spots(), options, false)
	main.prepare_step(1 << 40)
	var workers := TerrainWorkers.new()
	workers.start(seed, WorldScript.flat_spots(), options, 2)
	check(await _wait_ready(workers, 2), "two workers prepare their own copy of the terrain")
	# Colonnes variées : départ, loin, collines, et toutes celles des montagnes ou lacs proches de ces points.
	var columns: Array[Vector2i] = [Vector2i(0, 0), Vector2i(3, -2), Vector2i(-12, 9), Vector2i(20, 20), Vector2i(-30, -25), Vector2i(41, -7)]
	for column in _varied_columns(main):
		if not column in columns:
			columns.append(column)
	for column in columns:
		workers.add_column(column)
	var tiles := [Vector2i(2, 1), Vector2i(-3, 4)]
	for tile: Vector2i in tiles:
		workers.add_far(Vector3i(tile.x, tile.y, 4), tile, 4.0)
	var results := await _wait_results(workers, columns.size() + tiles.size())
	check(results.size() == columns.size() + tiles.size(), "all jobs come back (%d)" % results.size())
	var heights_same := true
	var surfaces_same := true
	var zones_same := true
	var surfaces_count := 0
	var lawns_same := true
	var pebbles_same := true
	var pebbles_count := 0
	# Dalles pleines d'herbe, en partie (bord de quelque chose), sans herbe.
	var lawns := [0, 0, 0]
	var far_same := true
	for result: Dictionary in results:
		if result.kind == "lointain":
			var survey := FarTerrain.new_survey(Vector2i(result.key.x, result.key.y), 4.0)
			FarTerrain.advance(main, survey, 1 << 62)
			far_same = far_same and survey.heights == result.survey.heights and survey.colors == result.survey.colors
			continue
		var column: Vector2i = result.column
		for point: Vector2i in result.heights:
			heights_same = heights_same and main.ground_height(point) == result.heights[point]
		var zones: Array = main.surface_zones(column, column).keys()
		zones.sort()
		var theirs: Array = result.zones.duplicate()
		theirs.sort()
		zones_same = zones_same and zones == theirs
		for zone: Vector3i in result.surfaces:
			surfaces_count += 1
			surfaces_same = surfaces_same and main.zone_surface(zone) == result.surfaces[zone]
		lawns_same = lawns_same and result.lawn == _seed_lawn(main, column, seed)
		lawns[0 if result.lawn.size() == 256 * 16 else (2 if result.lawn.is_empty() else 1)] += 1
		pebbles_same = pebbles_same and result.pebbles == main.pebbles_in_zone(column)
		pebbles_count += result.pebbles.size()
	check(heights_same, "worker heights equal the main thread's")
	check(zones_same, "worker surface zones equal the main thread's")
	check(surfaces_same and surfaces_count > 0, "worker zone surfaces equal the main thread's (%d zones)" % surfaces_count)
	check(lawns_same and lawns.min() > 0, "worker grass equals the main thread's (%d columns: %d full of grass, %d in part, %d bare)" % [columns.size(), lawns[0], lawns[1], lawns[2]])
	check(pebbles_same and pebbles_count > 100, "worker pebbles equal the main thread's (%d pebbles)" % pebbles_count)
	check(far_same, "worker far surveys equal the main thread's")
	# 0.0.8.95 : zones de grotte, colonne par colonne (autour de plusieurs endroits).
	var cave_columns := {}
	for center: Vector2i in [Vector2i(0, 0), Vector2i(10, 5), Vector2i(-12, 8), Vector2i(20, -20)]:
		cave_columns.merge(_caves_by_column(main, center, 1))
	for column: Vector2i in cave_columns:
		workers.add_caves(column, cave_columns[column])
	var cave_results := await _wait_results(workers, cave_columns.size())
	var caves_same := cave_results.size() == cave_columns.size()
	var caves_count := 0
	var caves_shown := 0
	for result: Dictionary in cave_results:
		caves_same = caves_same and result.kind == "grotte" and result.surfaces.size() == cave_columns[result.column].size()
		for zone: Vector3i in result.surfaces:
			caves_count += 1
			caves_shown += 1 if not result.surfaces[zone][6].is_empty() else 0
			caves_same = caves_same and main.zone_surface(zone) == result.surfaces[zone]
	check(caves_same and caves_count > 20 and caves_shown > 10, "worker cave surfaces equal the main thread's (%d zones in %d columns, %d with a surface)" % [caves_count, cave_columns.size(), caves_shown])
	workers.stop()
	check(workers.pending_count() == 0, "workers stop")
	# 0.0.9.54 (optimisation) : le plan de la graine est écrit par le premier fil, seulement si l'écran de chargement le demande
	# (un monde ouvert directement, comme ici, n'écrit jamais rien). Dossier d'essai, effacé.
	SmoothTerrain.plan_folder = "res://.godot/essais/workers_plan/"
	DirAccess.make_dir_recursive_absolute(SmoothTerrain.plan_folder)
	SmoothTerrain.forget_plans()
	var plans := []
	for keep: bool in [false, true]:
		var keeping := TerrainWorkers.new()
		keeping.start(seed, WorldScript.flat_spots(), options, 2, keep)
		await _wait_ready(keeping, 2)
		keeping.stop()
		plans.append(DirAccess.get_files_at(SmoothTerrain.plan_folder).size())
	var reread := SmoothTerrain.new()
	reread.setup(seed, WorldScript.flat_spots(), options, false)
	check(plans == [0, 1] and reread.read_plan() and reread.prepare_step(1) and reread.zone_surface(Vector3i(-12, 0, 9)) == main.zone_surface(Vector3i(-12, 0, 9)) and reread.cave_entrances() == main.cave_entrances(), "the seed's plan is written by a worker, only when asked for (plans: %s), and gives the same world" % str(plans))
	SmoothTerrain.forget_plans()
	DirAccess.remove_absolute(SmoothTerrain.plan_folder)
	SmoothTerrain.plan_folder = SmoothTerrain.PLAN_FOLDER
	# Grottes plus voulues avant d'être commencées : retirées des travaux (ici sans fil : rien ne commence).
	var idle := TerrainWorkers.new()
	idle.start(seed, WorldScript.flat_spots(), options, 0)
	idle.add_caves(Vector2i(4, 4), [Vector3i(4, -2, 4)])
	idle.add_caves(Vector2i(5, 4), [Vector3i(5, -2, 4)])
	check(idle.pending_count() == 2 and idle.cancel_caves(Vector2i(4, 4)) and not idle.cancel_caves(Vector2i(4, 4)) and idle.pending_count() == 1, "cave jobs not started yet can be cancelled")
	idle.stop()
	check(idle.pending_count() == 0, "and the rest is dropped when the workers stop")
	# Anciennes générations (les mondes gardent la leur) : mêmes nombres aussi (rivières et lacs calculés à la demande).
	for version in [20, 28]:
		var old := {"version": version}
		for spec in Generation.specs_for(version):
			old[spec.key] = spec.default
		var here_terrain := SmoothTerrain.new()
		here_terrain.setup(seed, WorldScript.flat_spots(), old)
		var old_workers := TerrainWorkers.new()
		old_workers.start(seed, WorldScript.flat_spots(), old, 1)
		await _wait_ready(old_workers, 1)
		for column in [Vector2i(0, 0), Vector2i(-12, 9), Vector2i(20, 20)]:
			old_workers.add_column(column)
		var old_caves := _caves_by_column(here_terrain, Vector2i(-12, 9), 1)
		for column: Vector2i in old_caves:
			old_workers.add_caves(column, old_caves[column])
		var old_results := await _wait_results(old_workers, 3 + old_caves.size())
		var old_same := old_results.size() == 3 + old_caves.size()
		var old_zones := 0
		for result: Dictionary in old_results:
			for point: Vector2i in result.get("heights", {}):
				old_same = old_same and here_terrain.ground_height(point) == result.heights[point]
			for zone: Vector3i in result.surfaces:
				old_zones += 1
				old_same = old_same and here_terrain.zone_surface(zone) == result.surfaces[zone]
			if result.kind == "colonne":
				old_same = old_same and result.lawn == _seed_lawn(here_terrain, result.column, seed) and result.pebbles == here_terrain.pebbles_in_zone(result.column)
		old_workers.stop()
		check(old_same, "generation %d: worker results equal the main thread's (%d zones, caves of %d columns)" % [version, old_zones, old_caves.size()])
	# 0.0.9.54 (défaut corrigé) : les tout premiers mondes (sans réglages de génération) gardent leur herbe d'avant : au bord de
	# leurs déserts, elle dépend de l'ordre des calculs ; le fil principal la fait, jamais un fil de calcul. Le sol reste le même.
	var first_terrain := SmoothTerrain.new()
	first_terrain.setup(seed, WorldScript.flat_spots(), {})
	var first_workers := TerrainWorkers.new()
	first_workers.start(seed, WorldScript.flat_spots(), {}, 1)
	await _wait_ready(first_workers, 1)
	for column in [Vector2i(0, 0), Vector2i(-6, 4), Vector2i(9, -7)]:
		first_workers.add_column(column)
	var first_results := await _wait_results(first_workers, 3)
	first_workers.stop()
	var first_same := first_results.size() == 3
	var first_zones := 0
	for result: Dictionary in first_results:
		first_same = first_same and not result.has("lawn")
		for point: Vector2i in result.heights:
			first_same = first_same and first_terrain.ground_height(point) == result.heights[point]
		for zone: Vector3i in result.surfaces:
			first_zones += 1
			first_same = first_same and first_terrain.zone_surface(zone) == result.surfaces[zone]
	check(first_same and first_zones > 0, "the very first worlds: same ground from a worker, their grass left to the main thread (%d zones)" % first_zones)
	# Dans le monde : les colonnes découvertes viennent des fils de calcul.
	var fixture := "res://.godot/essais/tests/workers/workers.json"
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = Settings.new(fixture)
	app.catalog = Catalog.new(fixture + ".worlds")
	var made: Dictionary = app.catalog.create_world("Coeurs", str(seed))
	app.catalog.set_game_mode(made.id, Catalog.GAME_CREATIVE)
	root.add_child(app)
	current_scene = app
	await process_frame
	app.open_world(made.id)
	var world: Node3D = app.active_world
	check(world.terrain_workers != null, "the world starts its terrain workers")
	check(await _wait_ready(world.terrain_workers, 1), "and they get ready")
	# Une colonne changée par le joueur (un trou devant lui) : faite ici, jamais envoyée.
	var away := Vector3(180.0, 0.0, -150.0)
	var edit_column := Vector2i(floori(away.x / 8.0), floori(away.z / 8.0))
	var point := SmoothTerrain.point_of(Vector3(away.x, world.terrain.height_at(away.x, away.z) - 0.4, away.z))
	world.terrain.set_density(point, -1.0)
	check(world.terrain.zone_column_changed(edit_column) and not world._worker_fits(edit_column), "a column changed by the player is not sent to the workers")
	# 0.0.9.53 : et, un peu plus loin, de l'herbe arrachée (le sol ne bouge pas : la colonne vient d'un fil de calcul).
	var pulled_tile := Vector2i(1 << 20, 0)
	for x in range(2, 7):
		for z in range(-6, 7):
			if pulled_tile.x == 1 << 20 and _seed_lawn(world.terrain, edit_column + Vector2i(x, z), seed).size() == 256 * 16:
				pulled_tile = edit_column + Vector2i(x, z)
	for x in range(6):
		for z in range(6):
			world.pulled_grass[pulled_tile * SmoothTerrain.POINTS + Vector2i(5 + x, 5 + z)] = true
	check(world._worker_fits(pulled_tile), "pulled grass does not keep a column from the workers")
	world.player.position = Vector3(away.x, world.terrain.height_at(away.x, away.z) + 1.0, away.z)
	var before: int = world.worker_built
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 30000:
		await process_frame
		if world.terrain_queue.is_empty() and world.far_queue.is_empty() and world.worker_columns.is_empty():
			break
	check(world.terrain_queue.is_empty() and world.far_queue.is_empty(), "the whole view gets built (%.1f s)" % ((Time.get_ticks_msec() - start) / 1000.0))
	check(world.worker_built - before > 20, "most zones come from the workers (%d)" % (world.worker_built - before))
	check(world.built_columns.has(edit_column) and world.worker_surfaces.is_empty(), "the changed column is built here; no worker surface left over")
	var edited_zone := SmoothTerrain.point_zone(point)
	var edited: Node = world.terrain_pieces.get(edited_zone)
	check(edited != null and (edited.get_child(0) as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] == world.terrain.zone_surface(edited_zone)[0], "and its piece has the player's change (same as computed here with it)")
	# Une zone montée avec une surface d'un fil de calcul : la même qu'ici.
	var compared := 0
	var equal := true
	for zone: Vector3i in world.terrain_pieces:
		if compared >= 12 or world.terrain.zone_column_changed(Vector2i(zone.x, zone.z)):
			continue
		var piece: Node = world.terrain_pieces[zone]
		var mesh: Mesh = (piece.get_child(0) as MeshInstance3D).mesh
		if mesh == world.flat_ground_mesh or mesh.get_surface_count() == 0:
			continue
		var surface: Array = world.terrain.zone_surface(zone)
		equal = equal and mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] == surface[0] and mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] == surface[6]
		compared += 1
	check(equal and compared >= 6, "pieces in the world are the same as computed here (%d compared)" % compared)
	# 0.0.9.53 : l'herbe, venue des fils ou faite ici, est partout celle du calcul complet, changements du joueur compris.
	start = Time.get_ticks_msec()
	while not world.detail_queue.is_empty() and Time.get_ticks_msec() - start < 30000:
		await process_frame
	var tiles_wrong := 0
	var patches := 0
	for tile: Vector2i in world.built_columns:
		patches += _shown_grass(world, tile)
		tiles_wrong += 0 if _shown_grass(world, tile) == _wanted_grass(world, tile) else 1
	check(tiles_wrong == 0 and patches > 20000, "same grass in the world as computed here (%d tiles, %d squares of grass, %d tiles wrong)" % [world.built_columns.size(), patches, tiles_wrong])
	check(world.built_columns.has(pulled_tile) and _shown_grass(world, pulled_tile) > 150 and _shown_grass(world, pulled_tile) < 256, "no grass from the workers where it was pulled (%s: %d squares left)" % [pulled_tile, _shown_grass(world, pulled_tile)])
	check(world.worker_lawns.is_empty() and world.worker_pebbles.is_empty(), "no worker grass or pebbles left over")
	# Et si le joueur change quelque chose entre l'arrivée de l'herbe et le moment de la montrer : une dalle pleine d'herbe.
	var full_tile := Vector2i(1 << 20, 0)
	for tile: Vector2i in world.built_columns:
		if _shown_grass(world, tile) == 256 and not world.terrain.zone_column_changed(tile):
			full_tile = tile
			break
	var grown := _seed_lawn(world.terrain, full_tile, seed)
	world.worker_lawns[full_tile] = grown.slice(0, 16)
	world._rebuild_lawn_tile(full_tile)
	var taken := _shown_grass(world, full_tile)
	world._rebuild_lawn_tile(full_tile)
	check(taken == 1 and _shown_grass(world, full_tile) == 256, "nothing changed: the worker's grass is the one shown, once")
	var corner := full_tile * SmoothTerrain.POINTS
	for change: Array in [["dug ground", Vector2i(7, 9), -1.0], ["ground added next door", Vector2i(-1, 4), 1.0]]:
		var spot: Vector2i = corner + change[1]
		var changed := Vector3i(spot.x, floori(world.terrain.ground_height(spot) / SmoothTerrain.STEP) + (1 if change[2] > 0.0 else 0), spot.y)
		world.terrain.set_density(changed, change[2], SmoothTerrain.DIRT if change[2] > 0.0 else -1)
		check(_lawn_after(world, full_tile, grown), "%s: not the worker's grass (%d squares left)" % [change[0], _shown_grass(world, full_tile)])
		world.terrain.set_density(changed, world.terrain.base_density(changed))
	check(not world.terrain.zone_column_changed(full_tile), "the ground is back as the seed made it")
	for z in range(SmoothTerrain.POINTS):
		world.pulled_grass[corner + Vector2i(SmoothTerrain.POINTS, z)] = true
	check(_lawn_after(world, full_tile, grown), "grass pulled at the very edge of the tile: not the worker's grass (%d squares left)" % _shown_grass(world, full_tile))
	for z in range(SmoothTerrain.POINTS):
		world.pulled_grass.erase(corner + Vector2i(SmoothTerrain.POINTS, z))
	world._generate_block(Vector3i(full_tile.x * 8 + 3, 0, full_tile.y * 8 + 5), 2)
	check(_lawn_after(world, full_tile, grown), "a block: not the worker's grass (%d squares left)" % _shown_grass(world, full_tile))
	world.generated.clear()
	world.generated_by_zone.clear()
	world._rebuild_lawn_tile(full_tile)
	# Gazon posé là où la graine n'a pas d'herbe.
	var bare_tile := Vector2i(1 << 20, 0)
	for tile in _varied_columns(world.terrain):
		if _seed_lawn(world.terrain, tile, seed).is_empty():
			bare_tile = tile
			break
	for x in range(6):
		for z in range(6):
			world.turf_cells[bare_tile * SmoothTerrain.POINTS + Vector2i(4 + x, 4 + z)] = true
	check(_lawn_after(world, bare_tile, PackedFloat32Array()), "turf on bare ground: it grows, whatever the worker says (%d squares)" % _shown_grass(world, bare_tile))
	world.turf_cells.clear()
	world._rebuild_lawn_tile(bare_tile)
	# 0.0.8.95 : les grottes aussi. Un endroit avec des grottes ; une zone de grotte changée par le joueur avant d'y aller
	# (un point au milieu : creusé dans la roche, ou comblé dans le vide) : faite ici, avec son changement.
	var cave_column := Vector2i(1 << 20, 0)
	var cave_zone := Vector3i.ZERO
	for x in range(-34, -10, 3):
		for z in range(-34, -10, 3):
			var close: Array = world.terrain.cave_zones_near(Vector2i(x, z), 0)
			if cave_column.x == 1 << 20 and not close.is_empty() and world.terrain.cave_zones_near(Vector2i(x, z), 2).size() > world.terrain.cave_zones_near(Vector2i(x, z), 1).size() + 4:
				cave_column = Vector2i(x, z)
				cave_zone = close[0]
	check(cave_column.x != 1 << 20, "a place with caves around (%s)" % cave_column)
	var middle: Vector3i = cave_zone * SmoothTerrain.POINTS + Vector3i.ONE * (SmoothTerrain.POINTS / 2)
	world.terrain.set_density(middle, -1.0 if world.terrain.density(middle) > 0.0 else 1.0)
	var cave_center := Vector3(cave_column.x * 8.0 + 4.0, 0.0, cave_column.y * 8.0 + 4.0)
	world.player.position = Vector3(cave_center.x, world.terrain.height_at(cave_center.x, cave_center.z) + 1.0, cave_center.z)
	var caves_before: int = world.worker_cave_built
	start = Time.get_ticks_msec()
	var moved := false
	while Time.get_ticks_msec() - start < 40000:
		await process_frame
		moved = moved or world.view_center == cave_column
		if moved and world.terrain_queue.is_empty() and world.cave_queue.is_empty() and world.worker_caves.is_empty() and world.worker_cave_surfaces.is_empty():
			break
	check(moved and world.cave_queue.is_empty() and world.worker_cave_surfaces.is_empty(), "all the caves around get built (%.1f s); no worker cave surface left over" % ((Time.get_ticks_msec() - start) / 1000.0))
	check(world.worker_cave_built - caves_before > 4, "cave zones come from the workers (%d)" % (world.worker_cave_built - caves_before))
	var changed_piece: Node = world.terrain_pieces.get(cave_zone)
	var changed_surface: Array = world.terrain.zone_surface(cave_zone)
	check(world.cave_pieces.has(cave_zone) and changed_piece != null and not changed_surface[6].is_empty() and (changed_piece.get_child(0) as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] == changed_surface[0], "a cave zone changed by the player is built here, with the change")
	var caves_compared := 0
	var caves_equal := true
	for zone: Vector3i in world.cave_pieces:
		if not world.terrain_pieces.has(zone) or world.terrain.zone_column_changed(Vector2i(zone.x, zone.z)):
			continue
		var cave_mesh: Mesh = (world.terrain_pieces[zone].get_child(0) as MeshInstance3D).mesh
		if cave_mesh == world.flat_ground_mesh or cave_mesh.get_surface_count() == 0:
			continue
		var cave_surface: Array = world.terrain.zone_surface(zone)
		var cave_arrays: Array = cave_mesh.surface_get_arrays(0)
		# Points et triangles (les normales sont compressées dans le modèle : comparées plus haut, sans monde).
		caves_equal = caves_equal and cave_arrays[Mesh.ARRAY_VERTEX] == cave_surface[0] and cave_arrays[Mesh.ARRAY_INDEX] == cave_surface[6]
		caves_compared += 1
	check(caves_equal and caves_compared >= 4, "cave pieces in the world are the same as computed here (%d compared)" % caves_compared)
	var kept: RefCounted = world.terrain_workers
	app.return_to_worlds()
	await process_frame
	await process_frame
	check(kept.pending_count() == 0 and kept._threads.is_empty(), "the workers stop when the world closes")
	# Monde fermé tout de suite après l'ouverture (les fils préparent encore leur copie) : pas d'attente.
	app.open_world(made.id)
	var closing := Time.get_ticks_msec()
	app.return_to_worlds()
	await process_frame
	await process_frame
	check(Time.get_ticks_msec() - closing < 1000, "a world closed right after opening does not wait for its workers (%d ms)" % (Time.get_ticks_msec() - closing))
	for path in [fixture, fixture + ".worlds"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("RESULT: %d workers checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
