extends SceneTree
# 0.0.8.100 (#311) : contour de visée. Un seul contour (world.selection), à la taille du geste (B + molette), teinté selon
# le geste (creuser, récupérer, poser), refait seulement quand la visée, la taille ou le geste changent.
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
	var spot: Vector3 = player.global_position - player.global_transform.basis.z * 1.5
	spot.y = terrain.height_at(spot.x, spot.z)
	var ground: Object = world.terrain_pieces.values().filter(func(piece): return is_instance_valid(piece))[0]
	check(ground.is_in_group("ground"), "the terrain pieces are ground")
	var hit := {"collider": ground, "position": spot, "normal": Vector3.UP}
	player.camera.global_position = spot + Vector3(0.0, 1.5, 0.3)
	world.set_game_mode(Inventory.SURVIVAL)
	player.left_mode = 0
	player.brush = 0
	player.selected_type = -1
	# Creuser : 1, 2 puis 4 sous-cellules de 50 cm (la taille du geste) ; 0.1.2.6 (#370) : à la main 2 au plus, 4 avec la pioche.
	var pick := {"objet": "pioche_pierre", "pile": [{"usure": 100.0}]}
	world.inventory.put("bar", world.inventory.selected(), pick)
	var sizes := []
	for size in range(3):
		player.brush_size = size
		var box: Dictionary = world.aim_box(hit)
		check(box.get("gesture", "") == "creuser", "dig gesture at size %d" % size)
		var aabb: AABB = box.get("aabb", AABB())
		sizes.append(aabb.size)
		check(aabb.has_point(Vector3(SmoothTerrain.point_of(spot + Vector3.DOWN * 0.3)) * SmoothTerrain.STEP), "the box holds what is dug under the aim (size %d)" % size)
	check(sizes[0].is_equal_approx(Vector3.ONE * 0.5), "1 sub-cell: a 50 cm box")
	check(is_equal_approx(sizes[1].x * sizes[1].z, 0.5) and is_equal_approx(sizes[1].y, 0.5), "2 sub-cells: 1 m × 50 cm, flat")
	check(sizes[2].is_equal_approx(Vector3(1.0, 0.5, 1.0)), "4 sub-cells: 1 m × 1 m, flat")
	world.inventory.put("bar", world.inventory.selected(), {})
	check(world.gesture_limit() == 2 and world.aim_box(hit).cells.size() == 2, "bare hands, Auto: the gesture shrinks to 2 sub-cells")
	player.gestures.current.auto = false
	var red: Dictionary = world.aim_box(hit)
	check(world.gesture_too_big() and red.gesture == "trop_grand" and red.cells.size() == 4, "bare hands, a brush of 4: its whole shape in red")
	check(world.gesture_cells(hit).is_empty() and world.dig_plan(hit).is_empty() and not world.sculpt(hit, false) and world.notice.contains("2 au plus"), "too big: the click does nothing and says why")
	player.gestures.current.auto = true
	world.inventory.put("bar", world.inventory.selected(), pick)
	# Récupérer des matériaux : en vert, à la taille du geste (0.0.8.106 : 1 puis 4 sous-cellules).
	player.left_mode = 2
	player.brush_size = 0
	var gather: Dictionary = world.aim_box(hit)
	check(gather.get("gesture", "") == "recuperer" and gather.aabb.size.is_equal_approx(Vector3.ONE * 0.5), "gather size 1: one handful, the aimed sub-cell")
	player.brush_size = 2
	# Sur l'herbe : une motte de gazon (une seule) ; sinon les 4 sous-cellules prises.
	var on_grass: bool = not world.aimed_grass(hit).is_empty()
	check(world.aim_box(hit).get("cells", []).size() == (1 if on_grass else world.gather_points(hit, world.dig_center(hit)).size()), "gather size 4: what is taken is shown (grass: %s)" % on_grass)
	# Casser / récupérer des objets : le sol ne se creuse jamais, pas de contour sur le sol.
	player.left_mode = 1
	check(world.aim_box(hit).is_empty(), "objects mode: no box on the ground")
	# Poser : de la terre en main, au-dessus de la surface.
	player.left_mode = 0
	player.brush_size = 2
	world.inventory.put("bar", world.inventory.selected(), {"objet": "terre", "nombre": 3})
	player.selected_type = SmoothTerrain.DIRT
	var place: Dictionary = world.aim_box(hit)
	check(place.get("gesture", "") == "poser", "dirt in hand: the place gesture")
	check(place.aabb.end.y > spot.y, "the place box is above the aimed surface")
	check(is_equal_approx(place.aabb.size.x * place.aabb.size.z, 0.5), "Survival: 3 held, the gesture places 2 (like sculpt), 2 shown")
	# Mise à jour : seulement quand la visée change (même visée : rien de refait).
	world.aim_key = ""
	world._update_aim_box(hit, true)
	# 0.0.8.103 : sur le sol, plus de cube : la surface visible se teinte (shaders), seulement les sous-cellules du geste.
	check(not world.selection.visible and world.aim_surface.get("gesture", "") == "poser" and world.aim_surface.cells.size() == 2, "placing: the ground surface is tinted blue, no cube")
	world.aim_shown = {"marker": true}
	world._update_aim_box(hit, true)
	check(world.aim_shown.has("marker"), "same aim: nothing recomputed")
	world._update_aim_box(hit, false)
	check(not world.selection.visible and world.aim_surface.is_empty(), "mouse free (menus): no outline")
	world.brush_open = true
	world._update_aim_box(hit, false)
	check(world.aim_surface.get("cells", []).size() == 2, "behind the brush panel, mouse free: the outline stays")
	world.brush_open = false
	# 0.0.8.103 (#317) : en Survie, le geste ne creuse et ne montre que la matière visée.
	world.inventory.put("bar", world.inventory.selected(), pick)
	player.selected_type = -1
	player.brush_size = 2
	var center: Vector3i = world.dig_center(hit)
	var points: Array = world.gesture_cells(hit).filter(func(point: Vector3i) -> bool: return point != center)
	var other: Vector3i = points[1]
	terrain.materials[other] = SmoothTerrain.SAND
	check(terrain.density(other) > 0.0 and world.matter_at(center, world.aimed_matter(hit)[1]) != SmoothTerrain.SAND, "set up: sand placed beside the aimed matter")
	var dig: Dictionary = world.aim_box(hit)
	check(dig.gesture == "creuser" and not dig.cells.has(other) and dig.cells.has(center), "the outline leaves out the other matter")
	world.aim_key = ""
	world._update_aim_box(hit, true)
	check(world.aim_surface.get("gesture", "") == "creuser" and not world.selection.visible, "digging: the ground surface is tinted")
	player.gestures.set_takes_all(true)
	check(world.gesture_taken(hit).cells.has(other), "a brush that takes everything takes the other matter too")
	player.gestures.set_takes_all(false)
	check(world.sculpt(hit, false) and terrain.density(center) <= 0.0 and terrain.density(other) > 0.0, "Survival: only the aimed matter is dug, the sand stays")
	player.gestures.current.tout.clear()
	world.set_game_mode(Inventory.CREATIVE)
	check(player.gestures.takes_all(world.survival()) and world.gesture_limit() == 2048, "Creative: everything is dug, as before, 2048 at most")
	world.set_game_mode(Inventory.SURVIVAL)
	# Trop loin : rien.
	player.camera.global_position = spot + Vector3(0.0, 30.0, 0.0)
	world._update_aim_box(hit, true)
	check(not world.selection.visible and world.aim_surface.is_empty(), "out of reach: no outline")
	# Un caillou : sa boîte, d'après sa forme.
	var pebble := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.2
	shape.shape = sphere
	pebble.add_child(shape)
	world.add_child(pebble)
	pebble.global_position = spot + Vector3.UP * 0.2
	check(world.shape_box(pebble).size.is_equal_approx(Vector3.ONE * 0.4), "a pebble's box follows its shape")
	# 0.0.8.114 (demande de l'utilisateur) : un caillou visé garde son cube pâle, un rocher n'en a plus.
	player.camera.global_position = spot + Vector3(0.0, 1.6, 1.0)
	player.left_mode = 1
	player.selected_type = -1
	var aimed := {"collider": pebble, "position": pebble.global_position, "normal": Vector3.UP}
	pebble.add_to_group("pebbles")
	world.aim_key = ""
	world._update_aim_box(aimed, true)
	var pebble_cube: bool = world.selection.visible
	pebble.remove_from_group("pebbles")
	pebble.add_to_group("rocks")
	world.aim_key = ""
	world._update_aim_box(aimed, true)
	check(pebble_cube and not world.selection.visible and not world.aim_shown.is_empty(), "a pebble keeps its pale cube, a rock shows none")
	pebble.queue_free()
	print("RESULT: %d contour checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
