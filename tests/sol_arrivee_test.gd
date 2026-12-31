extends SceneTree
# 0.1.4.1 (#373) : 5 × 5 zones à l'arrivée, le reste en route : le sol est toujours solide sous le joueur. Marche, course, vol vite, chute, réapparition, arrivée près de
# Nekoshi, grotte ; et le sol visé à 20 m arrive en premier, jamais visé à travers.
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
var checks := 0
var failures := 0
var app: Control
var world: Node3D
var id := ""

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _open() -> void:
	app.open_world_loading(id)
	var frames := 0
	while not (is_instance_valid(app.active_world) and app.page == "playing") and frames < 3000:
		await process_frame
		frames += 1
	world = app.active_world

# Le joueur avance tout droit, image de physique par image, comme s'il tenait la touche ; rend la plus grande profondeur sous le sol (m).
func _go(direction: Vector3, speed: float, images: int) -> float:
	var deepest := 0.0
	for image in range(images):
		await physics_frame
		var player: Node3D = world.player
		player.velocity = Vector3(direction.x * speed, player.velocity.y, direction.z * speed) if not player.flying else direction * speed
		player._stay_on_loaded_ground(1.0 / 60.0)
		player.move_and_slide()
		deepest = maxf(deepest, _depth())
	return deepest

func _depth() -> float:
	var at: Vector3 = world.player.global_position
	return world.terrain.floor_at(at.x, at.z) - at.y

func _run() -> void:
	var fixture := Essais.du_test("sol_arrivee").path_join("essai.json")
	SmoothTerrain.plan_folder = Essais.dossier("sol_arrivee_plan") + "/"
	app = load("res://scenes/main.tscn").instantiate()
	app.settings = load("res://scripts/menus/user_settings.gd").new(fixture)
	app.catalog = load("res://scripts/world/world_catalog.gd").new(fixture + ".worlds")
	root.add_child(app)
	await process_frame
	var item: Dictionary = app.catalog.create_world("Sol", "1864659616", "default", false, Generation.defaults())
	app.catalog.set_game_mode(item.id, "creative")
	id = item.id

	await _open()
	for trial: Array in [["walking", 5.0], ["running", 9.0], ["far faster than any run", 25.0], ["flying fast and low", 60.0]]:
		var to_come: int = world.terrain_queue.size()
		var from: Vector3 = world.player.global_position
		var direction := Vector3(1.0, 0.0, 0.3).normalized()
		if trial[1] == 60.0:
			world.player.flying = true
			world.player.global_position.y += 6.0
			direction = Vector3(-0.6, -0.12, 0.8).normalized()
		var deepest := await _go(direction, trial[1], 100)
		# Juste après l'arrivée, presque tout reste à venir ; ensuite, cela dépend de la vitesse du PC : seul le sol compte.
		check((to_come > 60 or trial[1] > 5.0) and deepest < 0.6, "%s right after the arrival (%d zones to come): never under the ground (%.2f m), %.0f m away" % [trial[0], to_come, deepest, from.distance_to(world.player.global_position)])
	world.player.flying = false
	app.return_to_worlds()
	await process_frame

	# Tombé de haut, au bord de ce qui est construit, puis lâché plus loin encore : une colonne pas construite le retient.
	await _open()
	world._go_to_start()
	world.player.global_position += Vector3(18.0, 60.0, 0.0)
	var deep := 0.0
	for image in range(420):
		await physics_frame
		deep = maxf(deep, _depth())
	check(deep < 0.6 and absf(_depth()) < 3.0, "falling from 60 m at the edge: lands on the ground (%.2f m)" % deep)

	# Réapparition : l'endroit du départ, le sol y est tout de suite.
	world.player.global_position += Vector3(300.0, 40.0, 0.0)
	await physics_frame
	world._go_to_start()
	deep = 0.0
	for image in range(90):
		await physics_frame
		deep = maxf(deep, _depth())
	check(deep < 0.6, "back to the start from 300 m: the ground is there at once (%.2f m)" % deep)

	# Emmené près de Nekoshi, loin de tout ce qui est construit.
	world.go_near(Vector3(-180.0, world.terrain.height_at(-180.0, 150.0), 150.0))
	var misty: bool = world.arrival != null
	deep = await _go(Vector3(0.0, 0.0, 1.0), 6.0, 90)
	check(deep < 0.6 and misty and world.player.global_position.distance_to(Vector3(-180.0, 0.0, 150.0)) < 40.0, "taken near Nekoshi, 230 m away: on the ground at once, then walking (%.2f m), the rest behind the mist" % deep)
	app.return_to_worlds()
	await process_frame

	# --- La distance de modification à 20 m ---
	await _open()
	check(world.arrival != null and world.terrain_queue.size() > 100, "the rest is still to come (%d zones)" % world.terrain_queue.size())
	world.player.break_reach = 20.0
	world.player.place_reach = 20.0
	world.player.camera.rotation.x = 0.0
	# Du bord des zones construites : ce qu'il vise n'est pas encore là.
	var center: Vector3 = (Vector3(world.view_center.x, 0.0, world.view_center.y) + Vector3(0.5, 0.0, 0.5)) * 8.0
	var kept: Vector3 = world.player.global_position
	world.player.global_position = Vector3(center.x - 3.0, kept.y, center.z)
	world.player.rotation.y = PI * 0.5
	world.arrival._aimed_first()
	var eye: Vector3 = world.player.camera.global_position
	var end: Vector3 = eye - world.player.camera.global_transform.basis.z * 20.0
	var expected := Vector2i(floori(end.x / 8.0), floori(end.z / 8.0))
	check(world.terrain_queue[0] == expected and not world.built_columns.has(expected), "the ground he aims at, 20 m away, comes first (%s, expected %s)" % [world.terrain_queue[0], expected])
	world.player.global_position = kept
	world.player.camera.rotation.x = -0.12
	var through := 0
	var aimed := 0
	for image in range(160):
		await physics_frame
		world.player.rotation.y += 0.05
		var hit: Dictionary = world.player.get_target()
		if hit.is_empty():
			continue
		aimed += 1
		eye = world.player.camera.global_position
		var far: float = eye.distance_to(hit.position)
		var along := 1.0
		while along < far - 1.0:
			var at: Vector3 = eye.lerp(hit.position, along / far)
			if world.terrain.solid(SmoothTerrain.point_of(at)) and world.terrain.solid(SmoothTerrain.point_of(at + Vector3.DOWN * 0.5)) and world.terrain.solid(SmoothTerrain.point_of(at + Vector3.UP * 0.5)):
				through += 1
				break
			along += 0.5
	check(aimed > 20 and through == 0, "20 m of reach while turning around: never aimed through the ground (%d aimed, %d through)" % [aimed, through])

	# --- Sous terre : enregistré dans une grotte de la graine, puis rouvert ---
	var cave := _cave_place()
	if cave == Vector3.INF:
		check(false, "a cave near the start")
	else:
		world.player.global_position = cave
		world.player.velocity = Vector3.ZERO
		for image in range(600):
			await process_frame
			if image > 5 and world._caves_left().is_empty():
				break
		for image in range(60):
			await physics_frame
		cave = world.player.global_position
		app.return_to_worlds()
		await process_frame
		await _open()
		var gap: float = world.player.global_position.distance_to(cave)
		deep = 0.0
		for image in range(120):
			await physics_frame
			deep = maxf(deep, cave.y - world.player.global_position.y)
		check(gap < 0.2 and deep < 0.5, "saved in a cave (%.0f m deep): he is where he was, the floor holds him (%.2f m, then %.2f m lower)" % [-cave.y, gap, deep])
		check(world.sky_open < 0.6, "and it is dark at once (%.2f of the sky)" % world.sky_open)
	app.queue_free()
	await process_frame
	Essais.effacer("sol_arrivee_plan")
	Essais.du_test("sol_arrivee")
	print("RESULT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

# Le sol de la grotte de la graine la plus proche, à plus de 14 m sous terre.
func _cave_place() -> Vector3:
	var best := Vector3.INF
	world.terrain.caves_in_zone(Vector3i.ZERO)
	for zone: Vector3i in world.terrain._cave_zones:
		for node: Dictionary in world.terrain._cave_zones[zone]:
			if node.at.y < world.terrain.height_at(node.at.x, node.at.z) - 14.0 and node.at.y > -38.0 and node.radius > 1.9 and node.at.length() < best.length():
				best = node.at
	if best != Vector3.INF:
		while _free(best + Vector3.DOWN * 0.5):
			best.y -= 0.5
	return best

func _free(at: Vector3) -> bool:
	return not world.terrain.solid(SmoothTerrain.point_of(at))
