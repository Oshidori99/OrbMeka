extends SceneTree
# 0.1.4 (#129) : la portée va jusqu'à 20 m en Créatif. Le sol est solide jusque-là (un anneau de zones de plus, seulement au-delà de 16 m), et viser ne
# traverse jamais un sol qu'on voit, même en se déplaçant très vite. Rochers, arbres et objets au sol se visent aussi de loin.
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const ZONE := SmoothTerrain.ZONE_SIZE
var checks := 0
var failures := 0
var parts := 0
var world: Node3D
var player: CharacterBody3D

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
	for index in count:
		await process_frame
		await physics_frame

func _run() -> void:
	world = load("res://scenes/world.tscn").instantiate()
	world.terrain_seed = 78
	world.generation_options = Generation.defaults()
	world.load_distance = 5
	world.save_folder = Essais.du_test("portee_loin").path_join("monde")
	root.add_child(world)
	await frames(10)
	player = world.player
	player.set_physics_process(false)
	world.set_game_mode(Inventory.CREATIVE)
	await _rings()
	await _everywhere()
	await _at_once()
	await _objects()
	await _far_gesture()
	await _back_to_five()
	check(parts == 6, "every part ran to its end (%d)" % parts)
	print("RESULT: %d far reach checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func reach(metres: float) -> void:
	player.break_reach = metres
	player.place_reach = metres

# Le joueur « up » mètres au-dessus du sol.
func stand(x: float, z: float, up := 5.0) -> void:
	player.global_position = Vector3(x, world.terrain.height_at(x, z) + up, z)
	player.velocity = Vector3.ZERO

# Jusqu'à ce que les colonnes et les collisions en route soient faites.
func calm() -> void:
	for index in 600:
		await process_frame
		if index > 1 and world.collision_queue.is_empty() and world.terrain_queue.is_empty() and world.column_pending.is_empty():
			break
	await frames(2)

func waiting(rings: int) -> int:
	var here: Vector2i = world._player_column()
	var count := 0
	for zone: Vector3i in world.pending_collisions:
		if maxi(absi(zone.x - here.x), absi(zone.z - here.y)) <= rings:
			count += 1
	return count

func _rings() -> void:
	reach(16.0)
	stand(12.0, 12.0)
	await calm()
	var before := waiting(3)
	check(world.collision_rings == 2 and waiting(2) == 0 and before > 0, "16 m or less: solid 2 zones around, as before (%d further ones wait)" % before)
	reach(5.0)
	player.place_reach = 16.5
	await calm()
	check(world.collision_rings == 3 and waiting(3) == 0, "more than 16 m, even only to place: one ring more, all of it solid")
	reach(20.0)
	parts += 1

func ray(toward: Vector3) -> PhysicsRayQueryParameters3D:
	var from: Vector3 = player.camera.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from + (toward - from).normalized() * 20.0)
	query.exclude = [player.get_rid()]
	return query

# Où le regard entre dans le sol, d'après le terrain lui-même (tous les 5 cm) ; INF : pas avant la portée. Une bosse à peine frôlée ne compte pas.
const GRAZED := 0.12

func first_solid(query: PhysicsRayQueryParameters3D) -> float:
	var length: float = query.from.distance_to(query.to)
	var way: Vector3 = (query.to - query.from) / length
	var at := 0.0
	while at < length:
		if value(query.from + way * at) > GRAZED:
			return at
		at += 0.05
	return INF

# La densité entre les points, comme la surface dessinée.
func value(at: Vector3) -> float:
	var cell: Vector3 = at / SmoothTerrain.STEP
	var low := Vector3i(cell.floor())
	var part: Vector3 = cell - Vector3(low)
	var sum := 0.0
	for x in 2:
		for y in 2:
			for z in 2:
				sum += world.terrain.density(low + Vector3i(x, y, z)) * (part.x if x == 1 else 1.0 - part.x) * (part.y if y == 1 else 1.0 - part.y) * (part.z if z == 1 else 1.0 - part.z)
	return sum

# La visée (bare : un simple rayon, comme avant) contre le sol lui-même : [visées, à travers le sol, hors de portée alors que le sol est là].
func compare(targets: Array, bare := false) -> Array:
	var found := [0, 0, 0]
	for toward: Vector3 in targets:
		var query := ray(toward)
		var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(query) if bare else world.seen_target(query)
		if not hit.is_empty() and not hit.collider.is_in_group("ground"):
			continue
		var solid := first_solid(query)
		found[0] += 1
		if hit.is_empty():
			found[2] += 1 if solid < 19.0 else 0
		elif query.from.distance_to(hit.position) > solid + 0.6:
			found[1] += 1
			if found[1] < 3 and not bare:
				print("  à travers : sol à %.2f m, touché à %.2f m, en %s" % [solid, query.from.distance_to(hit.position), hit.position])
	return found

func circle(flat: float) -> Array:
	var targets := []
	for turn in 24:
		var at: Vector3 = player.global_position + Vector3(flat, 0.0, 0.0).rotated(Vector3.UP, TAU * turn / 24.0)
		at.y = world.terrain.height_at(at.x, at.z)
		targets.append(at)
	return targets

func add(total: Array, found: Array) -> void:
	for index in 3:
		total[index] += found[index]

func _everywhere() -> void:
	var total := [0, 0, 0]
	for place: Vector2 in [Vector2(0.05, 0.05), Vector2(7.95, 0.05), Vector2(4.0, 4.0), Vector2(0.05, 7.95), Vector2(7.95, 7.95), Vector2(7.95, 4.0)]:
		for corner: Vector2 in [Vector2(1, 1), Vector2(-3, 2)]:
			stand(corner.x * ZONE + place.x, corner.y * ZONE + place.y)
			await calm()
			for flat in [12.0, 15.2, 18.5]:
				add(total, compare(circle(flat)))
	check(total[0] > 400 and total[1] == 0 and total[2] == 0, "from 12 places, edges of a zone too, at 13, 16.5 and 20 m: %d aims, %d through the ground, %d refused" % total)
	parts += 1

# Arrivé d'un coup 16 m plus loin, dans la même image, avant que le jeu ait fait quoi que ce soit : tout ce qui se voit se vise. Puis bien plus vite que le monde
# ne se construit (8,5 m à chaque image) : souvent hors de portée, jamais à travers.
func _at_once() -> void:
	var total := [0, 0, 0]
	var late := 0
	var before := 0
	for way: Vector2 in [Vector2(16, 0), Vector2(0, 16), Vector2(-16, 0), Vector2(0, -16)]:
		stand(12.0, 12.0)
		await calm()
		stand(12.0 + way.x, 12.0 + way.y)
		late += waiting(3)
		var plain := compare(circle(14.0) + circle(16.5), true)
		before += plain[1] + plain[2]
		for flat in [3.0, 9.0, 14.0, 18.5]:
			add(total, compare(circle(flat)))
	check(late > 20 and before > 5 and total[0] > 300 and total[1] == 0 and total[2] == 0, "16 m further at once, %d zones not solid yet (a plain ray misses the ground %d times): %d aims, %d through it, %d refused" % ([late, before] + total))
	total = [0, 0, 0]
	for step in 14:
		stand(12.0 + step * 8.0, 12.0 + step * 3.0)
		for flat in [3.0, 9.0, 14.0, 18.5]:
			add(total, compare(circle(flat)))
		await process_frame
	check(total[0] > 800 and total[1] == 0, "8.5 m further at each image: %d aims, %d through the ground, %d out of reach until it is built" % total)
	await calm()
	parts += 1

# Des arbres et des rochers à cette distance, là où rien ne les cache.
func _objects() -> void:
	for metres in [16.5, 19.0]:
		var found := {"trees": [0, 0], "rocks": [0, 0]}
		for group: String in found:
			stand(12.0, 12.0)
			await calm()
			var places := []
			for node: Node in get_nodes_in_group(group):
				if node is Node3D and node.is_inside_tree() and (node as Node3D).global_position.distance_to(player.global_position) < 34.0:
					places.append((node as Node3D).global_position + Vector3.UP * (1.0 if group == "trees" else 0.15))
			for middle: Vector3 in places.slice(0, 10):
				player.global_position = middle + Vector3(metres * 0.8, metres * 0.6 - 1.6, 0.0)
				await calm()
				var hit: Dictionary = world.seen_target(ray(middle))
				var eye: Vector3 = player.camera.global_position
				if first_solid(ray(middle)) < metres - 1.0 or not hit.is_empty() and eye.distance_to(hit.position) < metres - 1.5:
					continue
				found[group][0] += 1
				found[group][1] += 1 if not hit.is_empty() and hit.collider.is_in_group(group) else 0
		check(found.trees[0] > 2 and found.trees[0] == found.trees[1] and found.rocks[0] > 2 and found.rocks[0] == found.rocks[1], "%.1f m away, [seen, aimed at]: %s" % [metres, found])
	stand(12.0, 12.0)
	await calm()
	parts += 1

# Viser, casser et poser à plus de 16 m avec la vraie visée du joueur ; un objet posé là se vise, et tombe au fond du trou.
func _far_gesture() -> void:
	var spot := Vector3.INF
	for turn in 16:
		var at: Vector3 = player.global_position + Vector3(16.5, 0.0, 0.0).rotated(Vector3.UP, TAU * turn / 16.0)
		at.y = world.terrain.height_at(at.x, at.z)
		player.camera.look_at(at)
		var seen: Dictionary = player.get_target()
		if not seen.is_empty() and seen.collider.is_in_group("ground") and seen.position.distance_to(at) < 0.6:
			spot = seen.position
			break
	var eye: Vector3 = player.camera.global_position
	check(spot != Vector3.INF and eye.distance_to(spot) > 16.0, "the player aims at the ground %.1f m away" % eye.distance_to(spot))
	world.ground.drop({"objet": "branche", "longueur": 0.5}, spot, spot, world._rest_height, 0.0)
	await frames(30)
	var index: int = world.ground.entries.size() - 1
	player.camera.look_at(world.ground.bodies[index].global_position)
	var seen: Dictionary = player.get_target()
	check(not seen.is_empty() and seen.collider.is_in_group("ground_items"), "an object lying there: aimed at")
	player.camera.look_at(spot + Vector3(0.6, 0.0, 0.6))
	var before: float = eye.distance_to(player.get_target().position)
	var broken := 0
	for time in 6:
		broken += 1 if world.break_target(player.get_target()) else 0
		await frames(3)
	var after: Dictionary = player.get_target()
	check(broken == 6 and not after.is_empty() and eye.distance_to(after.position) > before + 0.3 and compare([after.position])[1] == 0, "broken there 6 times: the hole is aimed at (%.1f m, then %.1f m)" % [before, eye.distance_to(after.position)])
	var hole: float = eye.distance_to(player.get_target().position)
	var placed: bool = world.sculpt(player.get_target(), true, SmoothTerrain.DIRT, 8)
	await frames(6)
	check(placed and eye.distance_to(player.get_target().position) < hole - 0.2, "placed there: what is placed is aimed at (%.1f m, then %.1f m)" % [hole, eye.distance_to(player.get_target().position)])
	var cells := {}
	for x in range(-3, 4):
		for z in range(-3, 4):
			for y in range(-3, 2):
				cells[SmoothTerrain.point_of(spot) + Vector3i(x, y, z)] = [SmoothTerrain.DUG, -1]
	world._apply_terrain(cells)
	await frames(40)
	var lying: Vector3 = world.ground.entries[index].position
	check(spot.y - lying.y > 1.0 and absf(world._rest_height(lying) - lying.y) < 0.35, "dug under it: it lies at the bottom, %.1f m lower" % (spot.y - lying.y))
	parts += 1

func _back_to_five() -> void:
	reach(5.0)
	await frames(2)
	check(world.collision_rings == 2, "back to 5 m: 2 zones again")
	stand(12.0 - 5.0 * ZONE, 12.0 - 5.0 * ZONE)
	await calm()
	check(waiting(2) == 0 and waiting(3) > 0, "and no more than that further on")
	parts += 1
