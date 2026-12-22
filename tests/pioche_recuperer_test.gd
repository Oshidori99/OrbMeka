extends SceneTree
# 0.0.8.107 (signalés par l'utilisateur) : 1) jeu figé en reprenant un objet lâché (le corps effacé visé dans la même
# image) ; 2) une pioche en main, « Récupérer des matériaux » casse la pierre à la taille du geste, avec ses morceaux ;
# 3) pas le bon mode : le jeu dit lequel choisir ; 4) « Toujours le jour » : le ciel suit la lumière dans la même image.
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

func stone_count(world: Node3D) -> int:
	var total := 0
	for index in range(Inventory.BAR_SIZE):
		var held: Dictionary = world.inventory.item("bar", index)
		if world.STONE_MATTER.values().has(held.get("objet", "")):
			total += Inventory.count(held)
	return total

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

# Maintient Récupérer jusqu'au geste (au plus 12 s) ; rend la durée.
func hold(world: Node3D) -> float:
	world.step_gather(0.1, false)
	var held := 0.0
	while held < 12.0:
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
	var ground = world.ground
	var base: Vector3 = player.global_position

	# 1) Lâcher puis reprendre : le corps effacé (encore valide jusqu'à la fin de l'image) ne désigne plus rien.
	var spot_a: Vector3 = base + Vector3(2.0, 0.3, 2.0)
	var first: int = ground.add_at({"objet": "caillou", "pile": [{"taille": 5}]}, spot_a)
	var second: int = ground.add_at({"objet": "caillou", "pile": [{"taille": 5}]}, spot_a + Vector3(0.5, 0.0, 0.0))
	var first_body: Node = ground.bodies[first]
	var second_body: Node = ground.bodies[second]
	ground.remove(first)
	check(is_instance_valid(first_body) and ground.index_of(first_body) == -1, "a removed body, still valid this frame, aims at nothing")
	check(ground.index_of(second_body) == second - 1, "the next object keeps being aimed at (new number)")
	var stale := {"collider": first_body, "position": spot_a, "normal": Vector3.UP}
	check(world._ground_wood(stale) == -1 and world.aim_box(stale).is_empty(), "aiming at the removed body in the same frame: no error, nothing aimed")
	var last_body: Node = ground.bodies[ground.bodies.size() - 1]
	ground.remove(ground.bodies.size() - 1)
	check(ground.index_of(last_body) == -1, "the last object removed: its body is out of the list (no index past the end)")
	await frames(2)

	# 2) Pioche en main, Récupérer des matériaux, taille 4 : la pierre visée se casse comme en Casser.
	empty_inventory(world)
	player.brush_size = 2
	var spot: Vector3 = base + Vector3(-3.0, 0.0, -3.0)
	spot.y = terrain.height_at(spot.x, spot.z)
	var hit := await aim(world, spot)
	check(not hit.is_empty() and hit.collider.is_in_group("ground"), "the ground is aimed")
	var center: Vector3i = world.dig_center(hit)
	var stones: Array = world.gesture_points(center, hit.normal, 4).filter(func(point: Vector3i) -> bool: return terrain.density(point) > 0.0)
	for point: Vector3i in stones:
		terrain.materials[point] = SmoothTerrain.STONE
	check(stones.size() == 4 and terrain.is_stone(center), "set up: 4 sub-cells of stone aimed")
	player.left_mode = 2
	world.inventory._store().bar[Inventory.HANDS[0]] = Inventory.single(Inventory.catalog_item("pioche_pierre"))
	world.inventory.select(Inventory.HANDS[0])
	check(world.tool_speed("pierre") > 1.0, "set up: a stone pickaxe in hand")
	var box: Dictionary = world.aim_box(hit)
	check(box.get("gesture", "") == "recuperer" and box.get("cells", []).size() == 4, "the green outline shows the 4 sub-cells of stone the pickaxe will break")
	var plan: Dictionary = world.dig_plan(hit)
	var expected: float = float(plan.get("seconds", 0.0)) / world.tool_speed("pierre")
	var before := stone_count(world)
	var pieces_before: int = ground.entries.size()
	var seconds := hold(world)
	check(stones.all(func(point: Vector3i) -> bool: return terrain.density(point) <= 0.0), "the 4 sub-cells of stone are broken")
	check(absf(seconds - expected) < 0.2, "same time as Casser with the pickaxe: %.2f s (expected %.2f s)" % [seconds, expected])
	check(stone_count(world) > before or ground.entries.size() > pieces_before, "the broken stone gives its pieces")
	# Le joueur appelle step_dig juste après step_gather : il ne remet pas le geste à zéro dans la même image.
	world._gather_dig_frame = Engine.get_physics_frames()
	world.dig_time = 0.7
	world.step_dig(0.05, false)
	check(is_equal_approx(world.dig_time, 0.7), "the player's own step_dig does not reset the pickaxe gesture of Récupérer")
	world._gather_dig_frame = -1

	# Sans pioche : rien ne casse, le jeu dit quoi faire.
	empty_inventory(world)
	var spot_b: Vector3 = base + Vector3(3.0, 0.0, -3.0)
	spot_b.y = terrain.height_at(spot_b.x, spot_b.z)
	var hit_b := await aim(world, spot_b)
	var center_b: Vector3i = world.dig_center(hit_b)
	terrain.materials[center_b] = SmoothTerrain.STONE
	world.notice = ""
	hold(world)
	check(terrain.density(center_b) > 0.0, "without a pickaxe: the stone stays")
	check(world.notice.contains("pioche") and world.notice.contains("Creuser / Casser"), "without a pickaxe: the game says which mode or tool: " + world.notice)
	check(world.aim_box(hit_b).is_empty(), "without a pickaxe: no outline on the stone in Récupérer")

	# 3) Pas le bon mode : sol en « Casser / Récupérer des objets » (clic maintenu) et en « Casser / Arracher ».
	var spot_c: Vector3 = base + Vector3(0.0, 0.0, -6.0)
	spot_c.y = terrain.height_at(spot_c.x, spot_c.z)
	var hit_c := await aim(world, spot_c)
	player.left_mode = 1
	player._break_pressed_at = Time.get_ticks_msec() - 1000
	world.notice = ""
	world.break_target(hit_c)
	check(world.notice.contains("Creuser / Casser") and world.notice.contains("Récupérer des matériaux"), "objects mode on the ground: the game names the right modes: " + world.notice)
	player._break_pressed_at = Time.get_ticks_msec()
	world.notice = ""
	world.break_target(hit_c)
	check(world.notice == "", "objects mode, short click (it picks up): no message")
	player.left_mode = 3
	world.notice = ""
	world.break_target(hit_c)
	check(world.notice.contains("Creuser / Casser"), "pull mode on the ground: the game names the right mode: " + world.notice)
	# Un objet au sol : en « Creuser / Casser » et en « Récupérer des matériaux », il se ramasse avec R.
	var item_index: int = ground.add_at({"objet": "caillou", "pile": [{"taille": 5}]}, spot_c + Vector3.UP * 0.1)
	var item_hit := {"collider": ground.bodies[item_index], "position": spot_c + Vector3.UP * 0.1, "normal": Vector3.UP}
	player.left_mode = 0
	world.notice = ""
	world.break_target(item_hit)
	check(world.notice.contains("R") and world.notice.contains("Casser / Récupérer des objets"), "dig mode on an object: pick it up with R: " + world.notice)
	player.left_mode = 2
	world.notice = ""
	check(world.gather_mode_hint(item_hit).contains("R"), "materials mode on an object: pick it up with R")
	player.left_mode = 0
	player._break_pressed_at = 0

	# 4) « Toujours le jour » : le ciel refait dans la même image que la lumière (pas 2 s plus tard).
	world.day_time = 0.0
	world._sky_wait = 0.0
	world._update_day(0.016)
	var night_top: Color = world.sky_material.sky_top_color
	world.day_cycle = "day"
	world._sky_wait = world.SKY_EVERY
	world._update_day(0.016)
	check(world.sky_material.sky_top_color != night_top and world.sky_material.sky_top_color.is_equal_approx(world.DayNight.sky_top(720.0, world.moon_lit())), "always day: the sky is the day sky at once")
	# 5) 0.0.8.109 : « Toujours le jour » : dans un trou il fait sombre, dehors de nouveau clair (avant : la lumière du
	# dernier calcul restait, nuit noire en ressortant).
	var open_energy: float = world.sun_light.light_energy
	world._sky_check = 1000.0
	world._sky_target = 0.0
	for step in range(400):
		world._update_day(0.016)
	var hole_energy: float = world.sun_light.light_energy
	check(world.sky_open < 0.05 and hole_energy < open_energy * 0.3, "always day, in a hole: darker (%.2f → %.2f)" % [open_energy, hole_energy])
	world._sky_target = 1.0
	for step in range(200):
		world._update_day(0.016)
	check(is_equal_approx(world.sun_light.light_energy, open_energy), "always day, out of the hole: full light again (%.2f)" % world.sun_light.light_energy)
	world._sky_check = 0.0
	world.day_cycle = "cycle"

	world.queue_free()
	await frames(2)
	print("RESULT: %d pickaxe and mode checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
