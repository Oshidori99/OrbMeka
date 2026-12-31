extends SceneTree
# 0.1.2.6 (#370, #317) : un escalier creusé pour de vrai : le joueur descend sous terre, remonte à l'air libre de l'autre
# côté et revient, sans rester coincé ; en terre à la main, en pierre avec la pioche, dans le sable.
const Shapes = preload("res://scripts/terrain/gesture_shapes.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const DT := 1.0 / 60.0
var checks := 0
var failures := 0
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
	for index in range(count):
		await process_frame
		await physics_frame

func walk(yaw: float, steps: int) -> void:
	player.rotation.y = yaw
	for index in steps:
		await physics_frame
		player.step_movement(DT, Vector2(0, -1), false)

# Le point du sol (ou du mur) devant les pieds, comme une visée.
func aim() -> Dictionary:
	var ahead: Vector3 = -player.global_transform.basis.z
	return {"collider": world.terrain_pieces.values()[0], "position": player.global_position + ahead * 0.8 + Vector3.UP, "normal": -ahead}

# Clic maintenu jusqu'à ce que la marche de devant soit prise ; rend le nombre de gestes (0 : bloqué).
func dig_step() -> int:
	var gestures := 0
	var hit := aim()
	var wanted: Array = world.gesture_taken(hit).cells
	while gestures < 12 and wanted.any(func(cell: Vector3i) -> bool: return world.terrain.density(cell) > 0.0):
		# La pièce de terrain visée vient d'être refaite : une nouvelle, comme pour une vraie visée.
		hit.collider = world.terrain_pieces.values()[0]
		if world.survival():
			var done := false
			for index in 4000:
				done = world.step_dig(0.1, true, hit)
				if done or world.dig_time == 0.0:
					break
			if not done:
				return 0
		elif not world.break_target(hit):
			return 0
		gestures += 1
	world.settle_all()
	await frames(2)
	return gestures

func go(shape: String, steps: int, yaw := 0.0) -> bool:
	player.gestures.set_shape(shape)
	player.rotation.y = yaw
	for index in steps:
		if await dig_step() == 0 and not world.gesture_taken(aim()).cells.is_empty():
			return false
		await walk(yaw, 14)
	return true

func start_at(at: Vector3) -> Vector3:
	at.y = world.terrain.height_at(at.x, at.z) + 0.05
	player.global_position = at
	player.velocity = Vector3.ZERO
	await frames(4)
	await walk(0.0, 1)
	return player.global_position

func hold(id: String) -> void:
	for index in range(Inventory.BAR_SIZE):
		world.inventory._store().bar[index] = {}
	world.inventory.select(Inventory.HANDS[0])
	if not id.is_empty():
		world.inventory._store().bar[Inventory.HANDS[0]] = Inventory.single(Inventory.catalog_item(id))

func _run() -> void:
	world = load("res://scenes/world.tscn").instantiate()
	world.load_distance = 2
	root.add_child(world)
	await frames(60)
	player = world.player
	player.set_physics_process(false)
	player.selected_type = -1
	player.brush = 0
	player.gestures.current.auto = false
	await _through("creative", Vector3(4.0, 0.0, 0.0))
	await _by_hand(Vector3(-4.0, 0.0, 0.0))
	await _stone(Vector3(-8.0, 0.0, 0.0))
	await _sand(Vector3(8.0, 0.0, 0.0))
	print("RESULT: %d brush passage checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

# Descendre, remonter en face, revenir.
func _through(mode: String, offset: Vector3) -> void:
	world.set_game_mode(mode)
	var start := await start_at(player.global_position + offset)
	check(await go(Shapes.STAIRS_DOWN, 5), "stairs down: 5 steps dug")
	var low: float = player.global_position.y - start.y
	check(low < -2.0, "the player walks down: %.2f m" % low)
	_bare_floor(start.y - 1.5)
	check(await go(Shapes.STAIRS_UP, 7), "stairs up ahead: dug")
	await walk(0.0, 60)
	var out := player.global_position
	check(absf(out.y - world.terrain.height_at(out.x, out.z)) < 0.6 and start.z - out.z > 8.0, "the player is back in the open air, %.1f m further (%.2f m from the ground)" % [start.z - out.z, out.y - world.terrain.height_at(out.x, out.z)])
	await walk(PI, 300)
	check(player.global_position.z > start.z - 0.5, "and walks all the way back (%.1f m from the start)" % (start.z - player.global_position.z))

# Le sol creusé est de la terre nue (avant : peint en herbe, même 3 m sous terre).
func _bare_floor(under: float) -> void:
	var surface: Array = world.terrain.zone_surface(SmoothTerrain.point_zone(SmoothTerrain.point_of(player.global_position)))
	var bare := 0
	var green := 0
	for index in surface[0].size():
		if surface[1][index].y > 0.9 and surface[0][index].y < under:
			if surface[2][index].b < 0.05:
				bare += 1
			elif surface[2][index].g > 0.9:
				green += 1
	check(bare > 0 and green == 0, "the dug floor is bare earth, no grass painted on it (%d bare, %d green)" % [bare, green])

# Survie, à la main : 2 sous-cellules à la fois, du haut vers le bas ; la terre dans les mains, le reste redevient du terrain derrière soi, même
# s'il bouche le passage (0.1.4.1, #527 ; 0.1.4 : en tas).
func _by_hand(offset: Vector3) -> void:
	world.set_game_mode(Inventory.SURVIVAL)
	hold("")
	player.gestures.set_shape(Shapes.STAIRS_DOWN)
	await start_at(player.global_position + offset)
	var hit := aim()
	var taken: Dictionary = world.gesture_taken(hit)
	check(not world.gesture_too_big() and taken.now.size() == 2 and taken.cells.size() >= 2, "bare hands: one step of stairs is allowed, 2 sub-cells at a time (%d in the step)" % taken.cells.size())
	var added: int = world.terrain.changes.values().filter(func(value: float) -> bool: return value > 0.0).size()
	var from := SmoothTerrain.point_of(player.global_position)
	var dug_before := _solid_near(from)
	var told := 0
	for index in 8:
		world.notice = ""
		if await dig_step() == 0:
			break
		if world.notice == world.FULL_TEXT:
			told += 1
		await walk(0.0, 14)
	var held := 0
	for index in range(Inventory.BAR_SIZE):
		var item: Dictionary = world.inventory.item("bar", index)
		if item.get("objet", "") == "terre":
			held += Inventory.count(item)
	check(held > 0, "the earth goes in the hands and pockets (%d handfuls)" % held)
	var behind := 0
	for entry: Dictionary in world.ground.entries:
		behind += world.ground.heap_count(entry.item) if entry.item.objet == "terre" else 0
	var dug := dug_before - _solid_near(from)
	var put: int = world.terrain.changes.values().filter(func(value: float) -> bool: return value > 0.0).size() - added
	check(told == 1 and held + behind == dug, "full: the rest goes behind, nothing lost, said once (%d held + %d in heaps = %d less in the ground; said %d)" % [held, behind, dug, told])
	check(put > 20 and behind < put, "what does not fit is ground again behind him (%d sub-cells, %d handfuls in heaps)" % [put, behind])
	check(world.terrain.density(SmoothTerrain.point_of(player.global_position + Vector3.UP)) <= 0.0, "and never on him")

func _solid_near(center: Vector3i) -> int:
	var sum := 0
	for x in range(-10, 11):
		for z in range(-24, 11):
			for y in range(-16, 10):
				sum += int(world.terrain.density(center + Vector3i(x, y, z)) > 0.0)
	return sum

# Une dalle de pierre sous l'herbe : à la main, l'escalier s'arrête devant ; avec la pioche, il passe et donne ses morceaux.
func _stone(offset: Vector3) -> void:
	hold("")
	var start := await start_at(player.global_position + offset)
	var from := SmoothTerrain.point_of(start)
	for x in range(-4, 5):
		for y in range(-10, 1):
			for z in range(-14, -2):
				if world.terrain.density(from + Vector3i(x, y, z)) > 0.0:
					world.terrain.materials[from + Vector3i(x, y, z)] = SmoothTerrain.STONE
	player.gestures.set_shape(Shapes.STAIRS_DOWN)
	var stopped := false
	for index in 8:
		if await dig_step() == 0:
			stopped = true
			break
		await walk(0.0, 14)
	var hit := aim()
	check(stopped and world.gesture_taken(hit).now.is_empty() and world.aim_box(hit).get("gesture", "") != "creuser", "bare hands: the stairs stop at the stone, nothing dug behind it")
	world.notice = ""
	world.break_target(hit)
	check(world.notice.contains("il faut une pioche"), "and the game says why: " + world.notice)
	hold("pioche_pierre")
	check(world.gesture_taken(hit).now.size() in range(1, 9), "stone pickaxe: the passage goes on, 8 sub-cells at most")
	var pieces := 0
	var dug := true
	for index in 6:
		dug = dug and await dig_step() > 0
		await walk(0.0, 14)
	for index in range(Inventory.BAR_SIZE):
		if world.STONE_MATTER.values().has(world.inventory.item("bar", index).get("objet", "")):
			pieces += Inventory.count(world.inventory.item("bar", index))
	check(dug and pieces > 0 and player.global_position.y < start.y - 1.5, "through the stone: %.2f m down, %d handfuls of stone" % [player.global_position.y - start.y, pieces])

# Le sable coule dans l'escalier : le joueur ressort toujours, et rien ne plante.
func _sand(offset: Vector3) -> void:
	world.set_game_mode("creative")
	var start := await start_at(player.global_position + offset)
	var from := SmoothTerrain.point_of(start)
	for x in range(-8, 9):
		for y in range(-10, 1):
			for z in range(-16, 5):
				if world.terrain.density(from + Vector3i(x, y, z)) > 0.0:
					world.terrain.materials[from + Vector3i(x, y, z)] = SmoothTerrain.SAND
	await go(Shapes.STAIRS_DOWN, 4)
	var low: float = player.global_position.y - start.y
	var under := SmoothTerrain.point_of(player.global_position + Vector3.UP)
	check(world.terrain.density(under) <= 0.0, "in the sand: the player's body stays free (%.2f m)" % low)
	await go(Shapes.STAIRS_UP, 6, PI)
	await walk(PI, 20)
	var out := player.global_position
	check(out.y > start.y - 1.0, "and climbs out again (%.2f m from the start height)" % (out.y - start.y))
