extends SceneTree
# 0.0.8.98 (#310, bug signalé par l'utilisateur) : un petit bout de sable au milieu de la terre se voyait en sable, mais
# la visée disait « Motte de gazon » et la matière creusée rejetée derrière soi était de la terre. La couleur du sol
# mélange les points pleins autour de chaque sommet ; la visée, la poignée, la durée, le son et la matière rejetée
# prennent maintenant la matière qui se voit (world_terrain.gd seen_kind, seen_kind_for).
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
var checks := 0
var failures := 0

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

func _run() -> void:
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await frames(60)
	var player: CharacterBody3D = world.player
	player.set_physics_process(false)
	var terrain = world.terrain
	var feet: Vector3 = player.global_position
	# Un endroit de terre ordinaire, devant le joueur.
	var spot: Vector3 = feet - player.global_transform.basis.z * 1.5
	spot.y = terrain.height_at(spot.x, spot.z)
	var low := Vector3i(floori(spot.x / SmoothTerrain.STEP), floori((spot.y - 0.1) / SmoothTerrain.STEP), floori(spot.z / SmoothTerrain.STEP))
	var solid := []
	for dx in 2:
		for dy in 2:
			for dz in 2:
				var corner := low + Vector3i(dx, dy, dz)
				if terrain.density(corner) > 0.0:
					solid.append(corner)
	check(solid.size() >= 2, "the aimed cell has solid points (%d)" % solid.size())
	check(world.seen_kind(spot + Vector3.DOWN * 0.1) == SmoothTerrain.DIRT, "plain ground is seen as earth")
	# Un bout de sable de la graine imité : tous les points pleins sauf un deviennent du sable (même densité) ; le
	# dernier reste de la terre de la graine, comme au bord d'un tout petit désert.
	var earth: Vector3i = solid[0]
	for corner: Vector3i in solid.slice(1):
		terrain.set_density(corner, terrain.density(corner), SmoothTerrain.SAND)
	check(terrain.natural_kind(earth) < 0 and not terrain.materials.has(earth), "one point is still the seed's earth")
	check(world.seen_kind(spot + Vector3.DOWN * 0.1) == SmoothTerrain.SAND, "the spot is seen as sand (like its colour)")
	check(world.seen_kind_for(earth, SmoothTerrain.SAND) == SmoothTerrain.SAND, "the seed's earth there counts as sand")
	check(world.seen_kind_for(earth, SmoothTerrain.STONE) < 0, "never turned into stone")
	var placed: Vector3i = solid[1]
	check(world.seen_kind_for(placed, SmoothTerrain.GRAVEL) == SmoothTerrain.SAND, "matter placed by the player stays what it is")
	# La visée : du sable, pas une motte de gazon.
	var hit := {"collider": world.terrain_pieces.values().filter(func(piece): return is_instance_valid(piece))[0], "position": spot, "normal": Vector3.UP}
	player.camera.global_position = spot + Vector3(0.0, 1.5, 0.3)
	check(world.aimed_grass(hit).is_empty(), "aiming at the sand: no grass turf")
	# Survie : creuser là rejette du sable derrière soi.
	world.set_game_mode(Inventory.SURVIVAL)
	var known := {}
	for point: Vector3i in terrain.changes:
		known[point] = true
	var done: bool = world.sculpt(hit, false, SmoothTerrain.DIRT, 4)
	var thrown := []
	for point: Vector3i in terrain.changes:
		if not known.has(point) and float(terrain.changes[point]) > 0.0:
			thrown.append(terrain.materials.get(point, -1))
	check(done and not thrown.is_empty() and thrown.all(func(kind): return kind == SmoothTerrain.SAND), "Survival: digging there throws sand behind (%s)" % str(thrown))
	# 0.0.9.13 (#342, signalé par l'utilisateur) : la petite plage dessinée près de l'apparition (SAND_CENTER) : du sable
	# partout (visée, pas de motte de gazon), comme son dessin, même sans sable dans la graine.
	world.set_game_mode(Inventory.CREATIVE)
	var beach := Vector3(world.SAND_CENTER.x, 0.0, world.SAND_CENTER.y)
	beach.y = terrain.height_at(beach.x, beach.z)
	check(world.on_beach(beach) and world.seen_kind(beach + Vector3.DOWN * 0.1) == SmoothTerrain.SAND, "the drawn beach is seen as sand (#342)")
	player.camera.global_position = beach + Vector3(0.0, 1.5, 0.3)
	var beach_hit := {"collider": hit.collider, "position": beach, "normal": Vector3.UP}
	check(world.aimed_grass(beach_hit).is_empty() and world.seen_kind_for(world.dig_center(beach_hit), world.seen_kind(beach + Vector3.DOWN * 0.1)) == SmoothTerrain.SAND, "aiming at the beach: sand, never a grass turf (#342)")
	var lawn_far := Vector3(world.SAND_CENTER.x + world.SAND_RADIUS + 3.0, 0.0, world.SAND_CENTER.y)
	check(not world.on_beach(lawn_far), "outside the beach: the usual ground")
	print("RESULT: %d sable_vu checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
