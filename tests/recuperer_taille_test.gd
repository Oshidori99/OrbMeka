extends SceneTree
# 0.0.8.106 (bug signalé par l'utilisateur : Récupérer ne prenait qu'une poignée, quelle que soit la taille du geste) :
# R + I, ou Alt + B « Récupérer des matériaux » puis clic gauche : autant de poignées que la taille (1, 2, 4 sous-cellules),
# seulement la matière visée, durée comme creuser (0,8 par groupe de 4), mains pleines : seulement ce qui rentre.
const Inventory = preload("res://scripts/items/inventory.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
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

func empty_inventory(world: Node3D) -> void:
	for index in range(Inventory.BAR_SIZE):
		world.inventory._store().bar[index] = {}
	world.inventory.select(Inventory.HANDS[0])

func handfuls(world: Node3D) -> int:
	var total := 0
	for index in range(Inventory.BAR_SIZE):
		var held: Dictionary = world.inventory.item("bar", index)
		if world.GATHER_ITEMS.values().has(held.get("objet", "")):
			total += Inventory.count(held)
	return total

# Vise le sol à « spot » (vue de haut) ; sur l'herbe, prend d'abord la motte de gazon. Rend la visée.
func aim(world: Node3D, spot: Vector3) -> Dictionary:
	var player: CharacterBody3D = world.player
	player.global_position = spot + Vector3(0.0, 0.05, 1.2)
	player.camera.global_position = spot + Vector3(0.0, 1.5, 0.25)
	player.camera.look_at(spot)
	await frames(6)
	var hit: Dictionary = player.get_target()
	if not hit.is_empty() and not world.aimed_grass(hit).is_empty():
		world._set_grass(hit.position, false)
		await frames(2)
		hit = player.get_target()
	return hit

# Maintient Récupérer jusqu'au geste (au plus 6 s) ; rend la durée.
func hold(world: Node3D) -> float:
	world.step_gather(0.1, false)
	var held := 0.0
	while held < 6.0:
		held += 0.05
		if world.step_gather(0.05, true):
			break
	world.step_gather(0.1, false)
	return held

func _run() -> void:
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await frames(60)
	var player: CharacterBody3D = world.player
	player.set_physics_process(false)
	world.set_game_mode(Inventory.SURVIVAL)
	player.selected_type = -1
	player.brush = 0
	var terrain = world.terrain
	var base: Vector3 = player.global_position
	# Tailles 1, 2, 4 : autant de poignées, autant de sous-cellules parties ; durée : 1 s chacune, × 0,8 pour 4.
	# 0.1.2.6 (#370, choix de l'utilisateur) : 2 sous-cellules au plus à la main : la taille 4 en prend 2 ; avec un outil, 4.
	var expected_seconds := [1.0, 2.0, 2.0, 3.2]
	var expected_cells := [1, 2, 2, 4]
	for size in range(4):
		player.brush_size = mini(size, 2)
		empty_inventory(world)
		if size == 3:
			world.inventory._store().bar[Inventory.HANDS[0]] = Inventory.single(Inventory.catalog_item("pioche_pierre"))
		var spot: Vector3 = base + Vector3(3.0 * size - 6.0, 0.0, -3.0)
		spot.y = terrain.height_at(spot.x, spot.z)
		var hit := await aim(world, spot)
		check(not hit.is_empty() and hit.collider.is_in_group("ground"), "size %d: the ground is aimed" % size)
		var center: Vector3i = world.dig_center(hit)
		var taken: Array = world.gather_points(hit, center)
		player.left_mode = 2
		var box: Dictionary = world.aim_box(hit)
		check(box.get("gesture", "") == "recuperer" and box.cells.size() == taken.size(), "size %d: the green outline shows every sub-cell taken (%d)" % [size, taken.size()])
		var seconds := hold(world)
		var cells: int = expected_cells[size]
		check(taken.size() == cells and handfuls(world) == cells, "size %d: %d handfuls taken (%d)" % [size, cells, handfuls(world)])
		check(taken.all(func(point: Vector3i) -> bool: return terrain.density(point) <= 0.0), "size %d: every handful leaves the ground" % size)
		check(absf(seconds - expected_seconds[size]) < 0.11, "size %d: %.2f s (expected %.1f s)" % [size, seconds, expected_seconds[size]])
	# R + I, ou le clic gauche d'un pinceau qui prend les matières (0.1.2.6, #370) : le même geste (step_gather dans les deux cas).
	Input.action_press("gather")
	var by_keys: bool = player.step_work(0.0, true, false)
	Input.action_release("gather")
	check(by_keys and player.step_work(0.0, true, true) and not player.step_work(0.0, true, false), "R + I, and the left click of a brush that takes the matter, use the same gesture")
	# Matière mélangée : seulement la matière visée ; le sable à côté reste.
	player.brush_size = 2
	empty_inventory(world)
	var mixed_spot: Vector3 = base + Vector3(6.0, 0.0, -3.0)
	mixed_spot.y = terrain.height_at(mixed_spot.x, mixed_spot.z)
	var mixed_hit := await aim(world, mixed_spot)
	var mixed_center: Vector3i = world.dig_center(mixed_hit)
	var sand: Vector3i = world.gesture_points(mixed_center, mixed_hit.normal, 4)[1]
	terrain.materials[sand] = SmoothTerrain.SAND
	var aimed_kind: int = world.aimed_matter(mixed_hit)[0]
	check(aimed_kind != SmoothTerrain.SAND and terrain.density(sand) > 0.0, "set up: sand beside the aimed matter")
	check(not world.gather_points(mixed_hit, mixed_center).has(sand), "the sand is not in the gesture")
	hold(world)
	check(terrain.density(sand) > 0.0, "the sand stays in the ground")
	check(not range(Inventory.BAR_SIZE).any(func(index: int) -> bool: return world.inventory.item("bar", index).get("objet", "") == "sable"), "no sand taken")
	# Mains et poches presque pleines : tout quitte le sol, ce qui ne rentre pas va derrière le joueur (0.1.4, #515 ; avant : il restait dans le sol), en vrai
	# terrain (0.1.4.1, #527 ; 0.1.4 : en tas), et le jeu le dit (tests/terrain_derriere_test.gd).
	empty_inventory(world)
	for index in range(Inventory.BAR_SIZE):
		if index != Inventory.HANDS[0]:
			world.inventory._store().bar[index] = {"objet": "caillou", "pile": [{"taille": 5}]}
	var room := 0
	for already in range(1, 60):
		world.inventory._store().bar[Inventory.HANDS[0]] = {"objet": "terre", "nombre": already}
		room = world.inventory.fit_count("bar", Inventory.HANDS[0], {"objet": "terre", "nombre": 2})
		if room == 1:
			break
	check(room == 1, "set up: the hand holds dirt with room for %d more" % room)
	var before := handfuls(world)
	var full_spot: Vector3 = base + Vector3(9.0, 0.0, -3.0)
	full_spot.y = terrain.height_at(full_spot.x, full_spot.z)
	var full_hit := await aim(world, full_spot)
	var full_points: Array = world.gather_points(full_hit, world.dig_center(full_hit))
	check(full_points.size() == 2 and world.aimed_matter(full_hit)[0] == SmoothTerrain.DIRT, "set up: 2 sub-cells of dirt aimed")
	var raised: int = terrain.changes.values().filter(func(value: float) -> bool: return value > 0.0).size()
	hold(world)
	var got := handfuls(world) - before
	var gone := full_points.filter(func(point: Vector3i) -> bool: return terrain.density(point) <= 0.0).size()
	var behind: int = terrain.changes.values().filter(func(value: float) -> bool: return value > 0.0).size() - raised
	check(got == room and gone == 2 and behind == gone - got and not world.ground.entries.any(func(entry: Dictionary) -> bool: return entry.item.get("objet", "") == "terre"), "%d handfuls taken (room %d), %d sub-cells gone, the rest behind the player: nothing lost" % [got, room, gone])
	check(world.notice == world.FULL_TEXT, "the game says it: " + world.notice)
	world.queue_free()
	await frames(2)
	print("RESULT: %d gather size checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
