extends SceneTree
# 0.1.2.2 (#427) : vieux défauts du monde.
# - Le point de départ : sur ce qu'on a construit là (jamais dans la matière), au fond d'un trou, à la surface de l'eau.
# - Un caillou posé sur un rocher descend quand on taille le rocher dessous.
# - Un morceau d'arbre ramassé (il disparaît à la fin de l'image) n'est plus reposé.
# - Le rappel du carnet n'est plus par-dessus le message du bas.
# - La balle de fibres ne passe plus sous le sol (1 000 lancers).
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const ThrownBall = preload("res://scripts/animals/thrown_ball.gd")
const WorldScene = preload("res://scenes/world.tscn")
var checks := 0
var failures := 0
var w: Node3D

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

func _collisions() -> void:
	w.finish_terrain()
	w._update_collisions()
	for index in range(300):
		if w.collision_queue.is_empty():
			break
		w._update_collisions()

func _run() -> void:
	w = WorldScene.instantiate()
	w.terrain_seed = 2114718997
	w.generation_options = Generation.defaults()
	w.save_folder = Essais.dossier("vieux-defauts")
	w.load_distance = 4
	root.add_child(w)
	await frames(10)
	_collisions()
	_reminder()
	await _rock()
	_picked_tree()
	await _balls()
	await _start()
	w.free()
	Essais.effacer("vieux-defauts")
	print("RESULT: %d old defects checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _reminder() -> void:
	w._notify("Un message du bas")
	var text: Rect2 = w.hint.get_global_rect()
	check(w.notebook_reminder.visible and not w.notebook_reminder.get_global_rect().intersects(text), "the notebook reminder stays above the bottom message (%s, %s)" % [w.notebook_reminder.get_global_rect(), text])

# Remplit ou vide une boîte de points autour du départ.
func _shape(low: int, high: int, full: bool) -> void:
	var updates := {}
	for x in range(-3, 6):
		for z in range(-3, 6):
			for y in range(low, high + 1):
				updates[Vector3i(x, y, z)] = [SmoothTerrain.ADDED if full else SmoothTerrain.DUG, SmoothTerrain.DIRT if full else -1]
	w._apply_terrain(updates)
	_collisions()

# Le corps du joueur ne touche aucune matière, et un appui est juste dessous.
func _stands(label: String) -> void:
	var at: Vector3 = w.player.global_position
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.7
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis(), at + Vector3.UP * 0.93)
	query.exclude = [w.player.get_rid()]
	query.collision_mask = 1
	var space: PhysicsDirectSpaceState3D = w.get_world_3d().direct_space_state
	var inside := space.intersect_shape(query, 4).size()
	var under := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 0.6, 1)
	under.exclude = [w.player.get_rid()]
	check(inside == 0 and not space.intersect_ray(under).is_empty(), "%s: free, feet on the ground (y %.2f, %d inside)" % [label, at.y, inside])

func _start() -> void:
	w.player.set_physics_process(true)
	check(absf(w.spawn_position().y - 0.01) < 0.02, "untouched start: same height as before (%.3f)" % w.spawn_position().y)
	_shape(1, 8, true)
	await frames(3)
	w.player.global_position = Vector3(30.0, 8.0, 0.5)
	w._go_to_start()
	_collisions()
	var arrived: float = w.player.global_position.y
	check(arrived > 4.0 and arrived < 4.6, "4 m of earth on the start: on top of it (%.2f)" % arrived)
	await frames(4)
	_stands("built start")
	await frames(60)
	check(absf(w.player.global_position.y - arrived) < 0.5, "and still there one second later (%.2f)" % w.player.global_position.y)
	# Un trou de 3 m : au fond, sans tomber de haut.
	_shape(-6, 8, false)
	await frames(3)
	w._go_to_start()
	_collisions()
	arrived = w.player.global_position.y
	await frames(4)
	_stands("dug start")
	check(arrived < -2.0 and arrived > -4.5, "3 m hole: at the bottom (%.2f)" % arrived)

func _rock() -> void:
	var rock: StaticBody3D = null
	for node in get_nodes_in_group("rocks"):
		if node.get_meta("rock").x >= 3 and (rock == null or node.global_position.length() < rock.global_position.length()):
			rock = node
	check(rock != null, "a rock around")
	if rock == null:
		return
	w.player.set_physics_process(false)
	w.player.global_position = rock.global_position + Vector3(3.0, 3.0, 3.0)
	await frames(20)
	_collisions()
	await frames(4)
	var spot: Vector3 = rock.global_position
	var top: float = w._rest_height(spot + Vector3.UP * 3.0)
	w.ground.drop({"objet": "caillou", "pile": [{"taille": 3, "forme": 1, "rotation": 0.0}], "taille": 3, "forme": 1, "rotation": 0.0}, Vector3(spot.x, top + 0.2, spot.z), Vector3(spot.x, top, spot.z), w._rest_height, 0.0)
	var entry: Dictionary = w.ground.entries[-1]
	await frames(60)
	var before: float = entry.position.y
	for blow in range(6):
		var ray := PhysicsRayQueryParameters3D.create(Vector3(spot.x, top + 1.0, spot.z), Vector3(spot.x, top - 6.0, spot.z), 1)
		var hit: Dictionary = w.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty() or hit.collider != rock or rock.is_queued_for_deletion():
			break
		w.mine_rock(rock, hit, false)
		await frames(4)
	await frames(10)
	var surface: float = w._rest_height(Vector3(entry.position.x, top, entry.position.z))
	check(surface < top - 0.3, "the rock was carved under it (%.2f to %.2f)" % [top, surface])
	check(before > top - 0.05 and entry.position.y - surface < 0.3, "a pebble on a carved rock follows it down (%.2f above, %.2f before)" % [entry.position.y - surface, before - top])

# Le dernier morceau d'un arbre couché, ramassé, pendant que le sol change à côté : il n'est pas réenregistré « couché » (il
# revenait à la prochaine ouverture du monde).
func _picked_tree() -> void:
	var tree: Node3D = null
	for node in get_nodes_in_group("trees"):
		if node.get_node_or_null("Modele") != null and not node.is_queued_for_deletion() and (tree == null or node.global_position.distance_to(w.player.global_position) < tree.global_position.distance_to(w.player.global_position)):
			tree = node
	check(tree != null, "a tree around")
	if tree == null:
		return
	var id := str(tree.get_meta("id", ""))
	tree.rotate_z(PI * 0.5)
	tree.global_position.y += 2.0
	w.fallen_trees[id] = {}
	w.tree_cuts[id] = {"coupes": [], "morceaux": {"0": {"etat": "bois"}}}
	tree.queue_free()
	var pose := tree.global_transform
	w._rest_trees_again(Vector2i(floori(tree.global_position.x / 8.0), floori(tree.global_position.z / 8.0)))
	check(tree.global_transform.is_equal_approx(pose) and w.tree_cuts[id].morceaux["0"].etat == "bois", "a picked piece is left alone and stays picked")
	w.fallen_trees.erase(id)
	w.tree_cuts.erase(id)

func _balls() -> void:
	w.player.set_physics_process(false)
	w.set_process(false)
	w.set_physics_process(false)
	w.player.global_position = Vector3(0.5, 3.0, 0.5)
	w.set_process(true)
	await frames(30)
	w.set_process(false)
	_collisions()
	await frames(4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var space: PhysicsDirectSpaceState3D = w.get_world_3d().direct_space_state
	var under := 0
	for index in range(1000):
		var x := rng.randf_range(-14.0, 14.0)
		var z := rng.randf_range(-14.0, 14.0)
		var ball := ThrownBall.new()
		w.add_child(ball)
		ball.set_physics_process(false)
		ball.water_at = w.water_surface
		ball.floor_of = w.ball_floor
		var speed := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(2.0, 14.0)
		ball.launch({"objet": "balle_fibres"}, Vector3(x, w.terrain.floor_at(x, z) + 1.6, z), Vector3(speed.x, rng.randf_range(0.0, 5.0), speed.y), [w.player.get_rid()])
		for step in range(900):
			if ball.done:
				break
			ball.step(1.0 / 60.0)
			var query := PhysicsRayQueryParameters3D.create(ball.at + Vector3.UP * 1.2, ball.at + Vector3.UP * 0.03, 1)
			query.hit_back_faces = false
			var hit := space.intersect_ray(query)
			if not hit.is_empty() and hit.collider.is_in_group("ground") and hit.normal.y > 0.3:
				under += 1
				break
		if not ball.done:
			ball.queue_free()
		if index % 200 == 0:
			await process_frame
	check(under == 0, "1000 throws: never under the ground (%d)" % under)
