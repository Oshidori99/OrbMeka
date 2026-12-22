extends SceneTree
# 0.0.8.94 (chantier d'optimisation, idée F2 : l'herbe, sans rien changer) : le tri « herbe ou pas » d'une dalle de 8 m
# ne pose plus que les questions qui peuvent avoir « oui » pour réponse dans cette dalle (SmoothTerrain.grass_checks,
# grass_blocked ; world_terrain.gd _lawn_skip). Vérifié ici, carré d'herbe par carré d'herbe :
# - sur des milliers de dalles, plusieurs graines et d'anciennes versions de génération (déserts, lacs, rivières,
#   montagnes, neige, grottes, crevasses, pinèdes) : même réponse que les questions d'avant, posées à chaque carré ;
# - dans un monde (terrain sculpté, herbe arrachée, mottes posées, plage) : les mêmes carrés d'herbe, aux mêmes
#   places, que le tri d'avant (_grass_skipped), dans le même ordre (le hasard des brins en dépend).
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const TerrainMaterials = preload("res://scripts/terrain/terrain_materials.gd")
var checks := 0
var failures := 0
var rng := RandomNumberGenerator.new()

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func frames(count: int) -> void:
	for index in range(count):
		await process_frame
		await physics_frame

func options_for(version: int) -> Dictionary:
	var result := {"version": version}
	for spec in Generation.specs_for(version):
		result[spec.key] = spec.default
	return result

# Les carrés d'herbe d'une dalle, comme terrain_materials.gd les place (avant tout tri).
func patches(tile: Vector2i, terrain_seed: int) -> Array[Vector3]:
	var own := RandomNumberGenerator.new()
	own.seed = terrain_seed + tile.x * 7919 + tile.y * 104729
	var points: Array[Vector3] = []
	for x in range(tile.x * 8, tile.x * 8 + 8):
		for z in range(tile.y * 8, tile.y * 8 + 8):
			TerrainMaterials._cell_patches(points, Vector3(x, 0.001, z), own)
	return points

# Le calcul d'avant la 0.0.8.94, gardé ici comme référence.
func old_lawn_points(tile: Vector2i, blocks: Dictionary, terrain_seed: int, sand_center: Vector2, sand_radius: float, skip: Callable, height: Callable) -> Array[Vector3]:
	var own := RandomNumberGenerator.new()
	own.seed = terrain_seed + tile.x * 7919 + tile.y * 104729
	var points: Array[Vector3] = []
	for x in range(tile.x * 8, tile.x * 8 + 8):
		for z in range(tile.y * 8, tile.y * 8 + 8):
			if not blocks.has(Vector3i(x, 0, z)):
				TerrainMaterials._cell_patches(points, Vector3(x, 0.001, z), own)
	if sand_radius > 0.0:
		points = points.filter(func(at: Vector3): return Vector2(at.x, at.z).distance_to(sand_center) > sand_radius - 0.2)
	if skip.is_valid():
		points = points.filter(func(at: Vector3): return not skip.call(at))
	if height.is_valid():
		points.assign(points.map(func(at: Vector3): return Vector3(at.x, height.call(at.x, at.z) + 0.001, at.z)))
	return points

# Dalles à comparer : au hasard dans le monde, et autour de ce qui enlève l'herbe (montagnes, forêts, rivières, grottes).
func tiles_of(terrain: SmoothTerrain, count: int) -> Array:
	var tiles := {}
	var half: int = terrain.half_zones
	for index in range(count):
		tiles[Vector2i(rng.randi_range(-half, half - 1), rng.randi_range(-half, half - 1))] = true
	var spots := []
	if not terrain.generation_options.is_empty():
		for found in terrain._all_mountains().slice(0, 12):
			for turn in range(6):
				spots.append(found.center + Vector2.from_angle(turn * TAU / 6.0) * found.radius * [0.2, 0.7, 1.0][turn % 3])
		for forest in terrain.forests().slice(0, 12):
			spots.append(forest.center)
			spots.append(forest.center + Vector2(forest.radius, 0.0))
		for river in terrain.rivers().slice(0, 6):
			for index in range(0, river.points.size(), 4):
				spots.append(river.points[index])
		for zone: Vector3i in terrain.cave_zones_near(Vector2i.ZERO, 20).slice(0, 40):
			spots.append(Vector2(zone.x, zone.z) * 8.0)
	for spot: Vector2 in spots:
		var tile := Vector2i(floori(spot.x / 8.0), floori(spot.y / 8.0))
		for dx in range(-1, 2):
			tiles[tile + Vector2i(dx, 0)] = true
	return tiles.keys()

func _run() -> void:
	rng.seed = 894
	# --- 1. Le terrain seul : mêmes réponses que les questions d'avant, pour chaque carré d'herbe. ---
	var configs := [[1864659616, 34], [3652994865, 34], [777, 34], [424242, 26], [1864659616, 19], [51, 15], [1864659616, 13], [99, 9], [1864659616, 5], [12345, 0]]
	var seen := {}
	var cleared := 0
	var compared := 0
	for config: Array in configs:
		var terrain := SmoothTerrain.new()
		terrain.setup(config[0], [[Vector2(0.5, 0.5), 9.0]], options_for(config[1]) if config[1] > 0 else {})
		var wrong := 0
		var tiles := tiles_of(terrain, 350)
		var bare := 0
		var mixed := 0
		for tile: Vector2i in tiles:
			var tile_checks: int = terrain.grass_checks(tile)
			var blocked := 0
			var points := patches(tile, config[0])
			for at: Vector3 in points:
				var column := Vector2i(roundi(at.x / SmoothTerrain.STEP), roundi(at.z / SmoothTerrain.STEP))
				var flat := Vector2(at.x, at.z)
				var before: bool = terrain.is_desert(flat) or terrain.muddy(column) or terrain.needle_floor(column)
				if before:
					blocked += 1
				if terrain.grass_blocked(column, flat, tile_checks) != before or terrain.grass_blocked(column, flat, SmoothTerrain.GRASS_ALL) != before:
					wrong += 1
				# Question par question : une question écartée pour la dalle aurait répondu « non » partout.
				for bit in [SmoothTerrain.GRASS_DESERT, SmoothTerrain.GRASS_CAVE, SmoothTerrain.GRASS_CREVASSE, SmoothTerrain.GRASS_SOIL, SmoothTerrain.GRASS_STONE, SmoothTerrain.GRASS_SNOW, SmoothTerrain.GRASS_NEEDLES]:
					if terrain.grass_blocked(column, flat, bit):
						seen[bit] = seen.get(bit, 0) + 1
						if tile_checks & bit == 0 and tile_checks != SmoothTerrain.GRASS_NONE:
							wrong += 1
			compared += points.size()
			if tile_checks == 0 or tile_checks == SmoothTerrain.GRASS_NONE:
				cleared += 1
			if tile_checks == SmoothTerrain.GRASS_NONE and blocked != points.size():
				wrong += 1
			if blocked == points.size():
				bare += 1
			elif blocked > 0:
				mixed += 1
		check(wrong == 0, "seed %d, generation %d: %d tiles, same answer for every square of grass (%d wrong ; %d tiles without grass, %d in part)" % [config[0], config[1], tiles.size(), wrong, bare, mixed])
	check(seen.size() == 7, "every reason to have no grass was met (desert, cave, crevasse, mud, stone, snow, needles: %s)" % str(seen))
	check(cleared > 150, "%d tiles have nothing to ask at all (%d squares of grass compared)" % [cleared, compared])
	# --- 2. Dans un monde : les mêmes carrés d'herbe, aux mêmes places, dans le même ordre. ---
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	# Un monde de la génération d'aujourd'hui (sans options, toutes les questions restent posées).
	world.terrain_seed = 1864659616
	world.generation_options = Generation.defaults()
	root.add_child(world)
	await frames(40)
	world.player.set_physics_process(false)
	var terrain = world.terrain
	var here := SmoothTerrain.point_of(world.player.global_position)
	var same := func(tiles: Array) -> int:
		var different := 0
		for tile: Vector2i in tiles:
			var before := old_lawn_points(tile, world.generated, world.terrain_seed, world.SAND_CENTER, world.SAND_RADIUS, world._grass_skipped, terrain.height_at)
			var now: Array[Vector3] = TerrainMaterials.lawn_points(tile, world.generated, world.terrain_seed, world.SAND_CENTER, world.SAND_RADIUS, world._lawn_skip(tile), terrain.height_at)
			if before != now:
				different += 1
		return different
	var around := []
	for x in range(-7, 8):
		for z in range(-7, 8):
			around.append(Vector2i(floori(here.x / 16.0) + x, floori(here.z / 16.0) + z))
	# La plage de l'apparition (sable : pas d'herbe) est dans ces dalles.
	around.append_array([Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)])
	var far := tiles_of(terrain, 250)
	check(same.call(around) == 0 and same.call(far) == 0, "world as the seed made it: same grass on %d tiles around the player and %d across the world" % [around.size(), far.size()])
	# Terrain sculpté (bord de dalle compris), herbe arrachée, mottes posées sur un sol creusé.
	var updates := {}
	for index in range(60):
		var point := Vector3i(here.x + rng.randi_range(-70, 70), 0, here.z + rng.randi_range(-70, 70))
		if index % 5 == 0:
			point.x = point.x - posmod(point.x, 16) + [0, 15, 16][index % 3]
		point.y = roundi(terrain.height_at(point.x * 0.5, point.z * 0.5) / 0.5)
		updates[point] = [SmoothTerrain.DUG, -1]
	world._apply_terrain(updates)
	for index in range(40):
		var column := Vector2i(here.x + rng.randi_range(-70, 70), here.z + rng.randi_range(-70, 70))
		world.pulled_grass[column] = true
		if index % 3 == 0:
			world.turf_cells[column] = true
	var dug: Array = updates.keys()
	for index in range(12):
		world.turf_cells[Vector2i(dug[index].x, dug[index].z)] = true
	check(same.call(around) == 0, "sculpted ground, pulled grass and turf: same grass on %d tiles" % around.size())
	var shown_wrong := 0
	for tile: Vector2i in around:
		if not world.column_shown(tile):
			continue
		world._rebuild_lawn_tile(tile)
		var wanted := old_lawn_points(tile, world.generated, world.terrain_seed, world.SAND_CENTER, world.SAND_RADIUS, world._grass_skipped, terrain.height_at).size()
		var node: MultiMeshInstance3D = world.lawn_tiles.get(tile)
		if wanted != (node.multimesh.instance_count if is_instance_valid(node) else 0):
			shown_wrong += 1
	check(shown_wrong == 0, "tiles rebuilt in the world show the grass of before (%d wrong)" % shown_wrong)
	print("RESULT: %d grass checks, %d failures" % [checks, failures])
	root.remove_child(world)
	world.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
