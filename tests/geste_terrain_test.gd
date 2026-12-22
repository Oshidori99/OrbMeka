extends SceneTree
# 0.0.8.93 (chantier d'optimisation, idée S3 : creuser et poser sans calculs en double ; rien ne doit changer) :
# après des gestes de toutes sortes (creuser, creuser plus profond au même endroit, poser, laisser tomber, creuser en
# Survie avec la matière rejetée derrière soi), ce que le monde montre est exactement ce qu'il montrerait en refaisant
# tout :
# - chaque pièce de terrain touchée a les points de la surface recalculée à l'instant ;
# - chaque dalle d'herbe a autant de carrés d'herbe que si on la refaisait (l'herbe n'est plus refaite que si une
#   colonne passe de « jamais changée » à « changée », ou l'inverse) ;
# - en Survie, les zones et l'herbe ne sont refaites qu'une fois par geste, et rien ne reste en attente.
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const TerrainMaterials = preload("res://scripts/terrain/terrain_materials.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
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

# Zones touchées dont la pièce n'a pas les points de la surface recalculée ; dalles dont l'herbe n'est pas à jour.
func stale(world: Node3D, points: Dictionary) -> Array:
	var zones := {}
	var tiles := {}
	for point: Vector3i in points:
		for zone in SmoothTerrain.zones_using(point):
			zones[zone] = true
		for dx in range(-2, 3):
			for dz in range(-2, 3):
				tiles[Vector2i(floori((point.x + dx) * SmoothTerrain.STEP / 8.0), floori((point.z + dz) * SmoothTerrain.STEP / 8.0))] = true
	var wrong_zones := 0
	var compared := 0
	for zone: Vector3i in zones:
		if not world.column_shown(Vector2i(zone.x, zone.z)):
			continue
		var fresh: Array = world.terrain.zone_surface(zone)
		var piece: Node3D = world.terrain_pieces.get(zone)
		if fresh[6].is_empty():
			if is_instance_valid(piece):
				wrong_zones += 1
			continue
		compared += 1
		if not is_instance_valid(piece):
			wrong_zones += 1
			continue
		var shown: MeshInstance3D = piece.get_child(0)
		var arrays := shown.mesh.surface_get_arrays(0)
		if arrays[Mesh.ARRAY_VERTEX] != fresh[0] or arrays[Mesh.ARRAY_INDEX] != fresh[6]:
			wrong_zones += 1
	var wrong_tiles := 0
	var grass := 0
	for tile: Vector2i in tiles:
		if not world.column_shown(tile):
			continue
		var wanted: int = TerrainMaterials.lawn_points(tile, world.generated, world.terrain_seed, world.SAND_CENTER, world.SAND_RADIUS, world._grass_skipped, world.terrain.height_at).size()
		var node: MultiMeshInstance3D = world.lawn_tiles.get(tile)
		var there: int = node.multimesh.instance_count if is_instance_valid(node) else 0
		grass += there
		if wanted != there:
			wrong_tiles += 1
	return [wrong_zones, compared, wrong_tiles, tiles.size(), grass]

func _run() -> void:
	rng.seed = 893
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await frames(60)
	var player: CharacterBody3D = world.player
	player.set_physics_process(false)
	world.set_game_mode(Inventory.CREATIVE)
	var terrain = world.terrain
	var feet: Vector3 = player.global_position
	var here := SmoothTerrain.point_of(feet)
	# --- 1. Gestes : creuser, creuser plus profond au même endroit, poser, reboucher. ---
	var points := {}
	var columns := []
	for index in range(14):
		columns.append(Vector2i(here.x + rng.randi_range(-22, 22), here.z + rng.randi_range(-22, 22)))
	var same_column_rebuilds := 0
	for column: Vector2i in columns:
		var ground := roundi(terrain.height_at(column.x * SmoothTerrain.STEP, column.y * SmoothTerrain.STEP) / SmoothTerrain.STEP)
		var first := Vector3i(column.x, ground, column.y)
		world._apply_terrain({first: [SmoothTerrain.DUG, -1]})
		points[first] = true
		# Plus profond, même colonne : l'herbe autour ne change pas (elle n'est plus refaite).
		var tile := Vector2i(floori(column.x * SmoothTerrain.STEP / 8.0), floori(column.y * SmoothTerrain.STEP / 8.0))
		var before: Node = world.lawn_tiles.get(tile)
		for depth in range(1, 3):
			var deeper := Vector3i(column.x, ground - depth, column.y)
			world._apply_terrain({deeper: [SmoothTerrain.DUG, -1]})
			points[deeper] = true
		if is_instance_valid(before) and world.lawn_tiles.get(tile) != before:
			same_column_rebuilds += 1
		if column.x % 3 == 0:
			var placed := Vector3i(column.x + 2, ground + 1, column.y + 1)
			world._apply_terrain({placed: [SmoothTerrain.ADDED, SmoothTerrain.DIRT]})
			points[placed] = true
		if column.x % 4 == 0:
			# Rebouché : le premier point creusé redevient plein.
			world._apply_terrain({first: [SmoothTerrain.ADDED, SmoothTerrain.DIRT]})
	check(same_column_rebuilds == 0, "digging deeper in a column already dug does not rebuild its grass (%d rebuilt)" % same_column_rebuilds)
	var found := stale(world, points)
	check(found[1] > 10 and found[0] == 0, "after the gestures: every touched terrain piece shows the surface computed now (%d of %d wrong)" % [found[0], found[1]])
	check(found[2] == 0 and found[4] > 0, "after the gestures: every grass tile has the grass it would have if rebuilt (%d of %d wrong)" % [found[2], found[3]])
	# Une colonne creusée puis remise exactement au sol de la graine : son herbe revient.
	var back := Vector3i(here.x + 9, 0, here.z - 7)
	back.y = roundi(terrain.height_at(back.x * SmoothTerrain.STEP, back.z * SmoothTerrain.STEP) / SmoothTerrain.STEP)
	var natural: float = terrain.base_density(back)
	world._apply_terrain({back: [SmoothTerrain.DUG, -1]})
	var dug_found := stale(world, {back: true})
	world._apply_terrain({back: [natural, -1]})
	var back_found := stale(world, {back: true})
	check(not terrain.changes.has(back) and dug_found[2] == 0 and back_found[2] == 0 and back_found[4] > dug_found[4], "a column dug then put back as the seed made it: its grass is back (%d squares of grass, then %d)" % [dug_found[4], back_found[4]])
	check(terrain.flipped_columns.is_empty(), "no changed column left unread after the gestures (%d)" % terrain.flipped_columns.size())
	# --- 2. La chute (terre et sable qui retombent). ---
	world.settle_all()
	await frames(4)
	for point: Vector3i in terrain.changes:
		points[point] = true
	found = stale(world, points)
	check(found[0] == 0 and found[2] == 0, "after the fall: terrain pieces and grass up to date (%d pieces, %d tiles wrong)" % [found[0], found[2]])
	# --- 3. Survie : creuser devant soi ; la matière est rejetée derrière soi, tout est refait une seule fois. ---
	world.set_game_mode(Inventory.SURVIVAL)
	var ahead: Vector3 = feet - player.global_transform.basis.z * 1.2
	ahead.y = terrain.height_at(ahead.x, ahead.z)
	player.camera.global_position = ahead + Vector3(0.0, 1.5, 0.3)
	var piece: Node = null
	for zone: Vector3i in world.terrain_pieces:
		if is_instance_valid(world.terrain_pieces[zone]):
			piece = world.terrain_pieces[zone]
			break
	var known := {}
	for point: Vector3i in terrain.changes:
		known[point] = true
	var done: bool = world.sculpt({"collider": piece, "position": ahead, "normal": Vector3.UP}, false, SmoothTerrain.DIRT, 4)
	var fresh_points := {}
	var added := 0
	for point: Vector3i in terrain.changes:
		if not known.has(point):
			fresh_points[point] = true
			if float(terrain.changes[point]) > 0.0:
				added += 1
	check(done and fresh_points.size() >= 2 and added >= 1, "Survival: the gesture digs and throws the matter behind (%d points changed, %d added)" % [fresh_points.size(), added])
	check(not world._refresh_held and world._held_zones.is_empty() and world._held_tiles.is_empty(), "Survival: nothing left waiting after the gesture")
	found = stale(world, fresh_points)
	check(found[1] > 0 and found[0] == 0 and found[2] == 0, "Survival: terrain pieces and grass up to date after one refresh (%d pieces, %d tiles wrong)" % [found[0], found[2]])
	world.settle_all()
	await frames(4)
	for point: Vector3i in terrain.changes:
		points[point] = true
	found = stale(world, points)
	check(found[0] == 0 and found[2] == 0, "at the end: everything shown is what a full rebuild would show (%d pieces, %d tiles wrong)" % [found[0], found[2]])
	print("RESULT: %d terrain gesture checks, %d failures" % [checks, failures])
	root.remove_child(world)
	world.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
