extends SceneTree
# 0.1.2.6 (#370, #317) : les formes du pinceau (scripts/terrain/gesture_shapes.gd), leur limite et leur contour de visée.
# D'abord sans monde (un sol d'essai), puis dans un vrai monde : sur un mur, le contour a la largeur et la hauteur du geste.
const Shapes = preload("res://scripts/terrain/gesture_shapes.gd")
const Brush = preload("res://scripts/player/brush.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const HEADINGS := [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]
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

# Un sol plat (plein sous y = 0), et un mur à partir de « wall » le long de « ahead ».
class Ground extends RefCounted:
	var dug := {}
	var ahead := Vector3i.ZERO
	var wall := 1000
	func density(point: Vector3i) -> float:
		var far := point.x * ahead.x + point.z * ahead.z
		return 1.0 if not dug.has(point) and (point.y < 0 or far >= wall) else -1.0

func _run() -> void:
	_cubes()
	_passages()
	_places()
	_factor()
	await _in_world()
	print("RESULT: %d brush shape checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _cubes() -> void:
	var center := Vector3i(3, -1, 5)
	var bad := []
	for size: Vector3i in [Vector3i(1, 1, 1), Vector3i(2, 2, 2), Vector3i(3, 3, 3), Vector3i(4, 2, 3), Vector3i(16, 16, 16)]:
		for forward: Vector3 in HEADINGS:
			for normal: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
				var cells := Shapes.cube(center, normal, forward, size)
				var low := center
				var high := center
				var once := {}
				for cell in cells:
					once[cell] = true
					low = low.min(cell)
					high = high.max(cell)
				var axis := normal.abs().max_axis_index()
				var deep := high[axis] - low[axis] + 1
				var surface: int = high[axis] if normal[axis] > 0.0 else low[axis]
				var tall: int = high.y - low.y + 1
				if once.size() != size.x * size.y * size.z or not once.has(center) or deep != size.z or surface != center[axis] or (axis != Vector3.AXIS_Y and tall != size.y):
					bad.append([size, forward, normal])
	check(bad.is_empty(), "a cube starts at the aimed surface and goes into the matter: floor, walls, ceiling, 4 headings, odd and even sizes %s" % [bad.slice(0, 2)])

func _passages() -> void:
	# Une marche : 2 tranches (Brush.size : marches × Shapes.TREAD).
	var size := Vector3i(2, 5, Shapes.TREAD)
	var bad := []
	var starts := []
	for shape: String in [Shapes.STAIRS_DOWN, Shapes.STAIRS_UP]:
		for forward: Vector3 in HEADINGS:
			for from in 4:
				for wall: int in ([0] if shape == Shapes.STAIRS_DOWN else [1, 2, 7]):
					var ground := Ground.new()
					ground.ahead = Shapes.heading(forward)
					ground.wall = 1000 if wall == 0 else wall + (ground.ahead.x + ground.ahead.z) * from
					var feet := (Vector3(ground.ahead.abs()) * from) * 0.5 + Vector3(0.1, -0.2, 0.1)
					var aimed := Vector3i(0, 0, 0) + ground.ahead * 3
					var whole := Shapes.passage(shape, ground, feet, forward, aimed, Vector3i(2, 5, 6), 20)
					# Des marches entières : 2 tranches chacune ; la suivante, 50 cm plus haut ou plus bas.
					var levels := []
					for slice in range(0, whole.size(), 10):
						levels.append(whole[slice].y)
					var rise := 1 if shape == Shapes.STAIRS_UP else -1
					var turns := range(1, levels.size()).filter(func(at: int) -> bool: return levels[at] != levels[at - 1])
					if levels.size() != 6 or range(1, levels.size()).any(func(at: int) -> bool: return not levels[at] - levels[at - 1] in [0, rise]) or turns != [2, 4]:
						bad.append(["steps", shape, forward, from, wall, levels])
					if shape == Shapes.STAIRS_UP:
						starts.append(levels[0])
					# Le même passage marche par marche, sans bouger, la visée allant d'un côté à l'autre : les mêmes sous-cellules.
					for turn in 3:
						for cell in Shapes.passage(shape, ground, feet, forward, aimed + Vector3i(turn % 2, 0, turn % 2) * (Vector3i.ONE - ground.ahead.abs()), size, 20):
							ground.dug[cell] = true
					if ground.dug.size() != whole.size() or whole.any(func(cell: Vector3i) -> bool: return not ground.dug.has(cell)):
						bad.append(["one by one", shape, forward, from, wall])
	check(bad.is_empty(), "stairs: whole steps of 1 m × 50 cm, and three gestures of one step dig the same as one gesture of three (4 headings, 4 starting points) %s" % [bad.slice(0, 2)])
	check(starts.all(func(level: int) -> bool: return level in [0, 1]), "stairs up start at the foot of the wall, even seen from 3.5 m: %s" % [starts.slice(0, 6)])
	var flat := Ground.new()
	flat.ahead = Vector3i(0, 0, -1)
	check(Shapes.passage(Shapes.STAIRS_UP, flat, Vector3(0.1, -0.2, 0.1), Vector3.FORWARD, Vector3i(0, -1, -3), size, 10).is_empty(), "stairs up with nothing ahead: nothing to dig")

# La place choisie : quarts de tour autour de la visée, décalage selon le regard, vers le regard.
func _places() -> void:
	var center := Vector3i(3, -1, 5)
	var bad := []
	for look: Vector3 in HEADINGS:
		var ahead := Shapes.heading(look)
		var right := Vector3i(look.cross(Vector3.UP).round())
		if Shapes.turned(ahead, ahead, Vector2i(1, 0)) != right or Shapes.turned(ahead, ahead, Vector2i(3, 0)) != -right or Shapes.turned(ahead, ahead, Vector2i(0, 1)) != Vector3i.UP or Shapes.turned(ahead, ahead, Vector2i(0, 3)) != Vector3i.DOWN or Shapes.turned(right, ahead, Vector2i(4, 4)) != right:
			bad.append(["turns", look])
		var normal := -look
		var size := Vector3i(3, 2, 4)
		var plain := Shapes.cube(center, normal, look, size)
		var moved := Shapes.cube(center, normal, look, size, Vector3i(4, -2, 6))
		if range(plain.size()).any(func(at: int) -> bool: return moved[at] - plain[at] != right * 4 + Vector3i.DOWN * 2 + ahead * 6):
			bad.append(["offset", look])
		for turns: Vector2i in [Vector2i(1, 0), Vector2i(2, 1), Vector2i(0, 3), Vector2i(3, 2)]:
			var made := Shapes.cube(center, normal, look, size, Vector3i.ZERO, turns)
			var once := {}
			for cell in made:
				once[cell] = true
			if once.size() != 24 or not once.has(center) or made[-1] - made[0] != Shapes.turned(plain[-1] - plain[0], ahead, turns):
				bad.append(["turned", look, turns])
		# Un passage plat aux pieds : tourné, il part de la visée vers la droite ; décalé, il suit.
		var ground := Ground.new()
		ground.ahead = ahead
		ground.wall = -100
		var tunnel := Shapes.passage(Shapes.TUNNEL, ground, Vector3(0.1, -0.2, 0.1), look, ahead * 2, Vector3i(2, 4, 3), 10, Vector3i.ZERO, 1)
		if tunnel.size() != 24 or tunnel[-1] - tunnel[0] != right * 2 + Vector3i.UP * 3 + ahead.abs():
			bad.append(["passage", look, tunnel.size(), tunnel[-1] - tunnel[0]])
	check(bad.is_empty(), "turned by quarters, moved, for the 4 headings %s" % [bad.slice(0, 2)])
	var up := Shapes.cube(center, -Vector3(0.1, 0.9, -0.3), Vector3(0.1, 0.9, -0.3), Vector3i(1, 1, 5))
	check(up[-1] - up[0] == Vector3i(0, 4, 0), "towards the look: looking up, it goes up")

func _factor() -> void:
	var world_script := load("res://scripts/world/world.gd")
	var longer := true
	for cells in range(2, Brush.CREATIVE_LIMIT + 1):
		longer = longer and cells * world_script.gesture_factor(cells) >= (cells - 1) * world_script.gesture_factor(cells - 1) - 0.0001
	check(longer, "a bigger gesture never takes less time (1 to 256 sub-cells)")
	check(is_equal_approx(world_script.gesture_factor(4), 0.8) and is_equal_approx(world_script.gesture_factor(8), 0.64) and world_script.gesture_factor(Brush.CREATIVE_LIMIT) == world_script.gesture_factor(16), "the bonus of a big gesture stops at 16 sub-cells")

# Une fosse de 4 m : un mur de terre, debout, à 3 m devant le joueur ; rend la visée.
func _wall(world: Node3D) -> Dictionary:
	var player: CharacterBody3D = world.player
	var here := SmoothTerrain.point_of(player.global_position)
	var pit := {}
	for x in range(-6, 7):
		for y in range(-8, 6):
			for z in range(-8, 2):
				if world.terrain.density(here + Vector3i(x, y, z)) > 0.0:
					pit[here + Vector3i(x, y, z)] = [Shapes.CARVED, -1]
	world._apply_terrain(pit)
	player.rotation.y = 0.0
	player.global_position = Vector3(here.x * 0.5, (here.y - 8) * 0.5 - 0.2, (here.z - 8) * 0.5 - 0.25 + 3.0)
	await frames(6)
	var at := Vector3(player.global_position.x, player.global_position.y + 1.6, (here.z - 8) * 0.5 - 0.25)
	return {"collider": world.terrain_pieces.values()[0], "position": at, "normal": Vector3.BACK}

func _in_world() -> void:
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await frames(60)
	var player: CharacterBody3D = world.player
	player.set_physics_process(false)
	world.set_process(false)
	world.set_game_mode(Inventory.CREATIVE)
	player.selected_type = -1
	player.brush = 0
	var gestures: Brush = player.gestures
	gestures.current.auto = false
	var hit: Dictionary = await _wall(world)
	check(world.terrain.density(world.dig_center(hit)) > 0.0, "set up: a wall of earth 3 m ahead")
	gestures.set_box(Vector3i(4, 3, 2))
	world._update_aim_box(hit, true)
	var size: Vector3 = world.aim_shown.aabb.size
	check(world.aim_shown.gesture == "creuser" and size.is_equal_approx(Vector3(2.0, 1.5, 1.0)), "on a wall, the outline is 2 m wide and 1.50 m high: %s" % size)
	check(_drawn(world) == _sorted(world.aim_shown.cells), "the shaders get exactly the sub-cells of the gesture")
	# B + molette : l'image d'après montre la nouvelle taille ; panneau ouvert (souris libre) : pareil.
	player.cycle_size(1)
	world._update_aim_box(hit, true)
	check(world.aim_shown.cells.size() == gestures.volume() and gestures.volume() == 27, "B + wheel: the outline follows at once (%d)" % world.aim_shown.cells.size())
	world.open_action_menu()
	check(world.brush_open and world.brush_menu.is_open(), "Alt + B opens the brush panel")
	gestures.set_size("largeur", 6)
	world._update_aim_box(hit, false)
	check(is_equal_approx(world.aim_shown.aabb.size.x, 3.0), "panel open: the outline follows a setting at once")
	var aimed_from: Transform3D = player.camera.global_transform
	world._raise_view(1.0)
	var camera: Camera3D = root.get_camera_3d()
	check(world._view_rise > 0.0 and camera.projection == Camera3D.PROJECTION_FRUSTUM and player.camera.global_transform == aimed_from, "panel open: the picture moves up above it, the aim does not move")
	world.open_action_menu()
	world._raise_view(1.0)
	check(not world.brush_open and not world.brush_menu.is_open() and camera.projection == Camera3D.PROJECTION_PERSPECTIVE, "Alt + B again: closed, the picture back in place")
	# 2048 sous-cellules au plus ; au-delà : rouge, et rien ne se creuse.
	gestures.set_box(Vector3i(16, 16, 8))
	world._update_aim_box(hit, true)
	check(world.aim_shown.cells.size() > 1024 and world.aim_shown.gesture == "creuser" and _drawn(world) == _sorted(world.aim_shown.cells), "Creative: a box of 2048, all that is full of it is shown (%d, %d)" % [world.aim_shown.cells.size(), _drawn(world).size()])
	# Le plus haut escalier : 30 marches de 2 m sur 2 m et leur passage, 127 sous-cellules de haut, 120 de long, 6 de large.
	var tall: Array = []
	for step in 120:
		for y in 8:
			for x in 6:
				tall.append(Vector3i(3 + x, step + y, -step))
	world.aim_shown = {"gesture": "creuser", "cells": tall}
	world._set_aim_surface(world.aim_shown)
	check(_drawn(world) == _sorted(tall), "the tallest stairs too, up to their top")
	world.aim_key = ""
	gestures.set_box(Vector3i(16, 16, 9))
	world._update_aim_box(hit, true)
	check(world.aim_shown.gesture == "trop_grand" and not world.break_target(hit) and world.notice == "Trop grand ici : 2048 au plus (B + molette).", "2304: red, the click only says why: " + world.notice)
	gestures.set_shape(Shapes.STAIRS_UP)
	world._update_aim_box(hit, true)
	size = world.aim_shown.aabb.size
	check(is_equal_approx(size.x, 1.0) and is_equal_approx(size.y, 2.5) and size.z in [0.5, 1.0] and absf(world.aim_shown.aabb.position.y - player.global_position.y) < 0.6, "stairs up on a wall: 1 m wide, 2.50 m high, from its foot: %s" % size)
	await _placed(world, hit)
	# En Survie, les limites selon ce qu'on tient.
	world.set_game_mode(Inventory.SURVIVAL)
	world.inventory.put("bar", world.inventory.selected(), {})
	check(world.gesture_limit() == 2, "bare hands: 2 sub-cells")
	world.inventory.put("bar", world.inventory.selected(), Inventory.single(Inventory.catalog_item("pioche_pierre")))
	check(world.gesture_limit() == 8, "stone pickaxe: 8 sub-cells")
	# Décalée en Survie : c'est la matière vraiment prise qui compte (outil et durée), pas celle qu'on vise.
	hit.collider = world.terrain_pieces.values()[0]
	hit.position.x -= 3.0
	var center: Vector3i = world.dig_center(hit)
	gestures.set_shape(Brush.BOX)
	gestures.set_box(Vector3i.ONE)
	gestures.set_takes_all(true)
	gestures.set_offset("cote", -50, true)
	check(gestures.offset(true) == Vector3i(-4, 0, 0), "Survival: moved by 2 m at most")
	world.terrain.set_density(center + Vector3i(-4, 0, 0), 1.0, SmoothTerrain.STONE)
	var plan: Dictionary = world.dig_plan(hit)
	check(plan.stone and is_equal_approx(plan.seconds, world.dig_seconds(SmoothTerrain.STONE)), "aiming at earth, moved into stone: the time of the stone")
	world.inventory.put("bar", world.inventory.selected(), {})
	check(world.dig_plan(hit).is_empty() and world.gesture_taken(hit).why.contains("il faut une pioche"), "the same with bare hands: a pickaxe is needed")
	world.queue_free()

# Décalée, tournée, vers le regard, la zone choisie à la souris ; et loin (50 m), au bord du monde, sous la Roche-mère, sous l'eau.
func _placed(world: Node3D, hit: Dictionary) -> void:
	var player: CharacterBody3D = world.player
	var gestures: Brush = player.gestures
	gestures.set_shape(Brush.BOX)
	gestures.set_box(Vector3i(3, 2, 1))
	world._update_aim_box(hit, true)
	var plain: AABB = world.aim_shown.aabb
	gestures.set_offset("cote", -1, false)
	world._update_aim_box(hit, true)
	check(is_equal_approx(world.aim_shown.aabb.position.x, plain.position.x - 1.0) and world.aim_shown.aabb.size.is_equal_approx(plain.size), "moved 1 m to the left: the outline follows")
	gestures.reset_place()
	gestures.set_box(Vector3i(4, 1, 1))
	gestures.turn(0, 1)
	gestures.turn(1, 0)
	world._update_aim_box(hit, true)
	var center: Vector3i = world.dig_center(hit)
	check(world.aim_shown.cells.has(center) and world.aim_shown.cells == world.gesture_cells(hit).filter(func(cell: Vector3i) -> bool: return world.terrain.density(cell) > 0.0), "turned: the outline shows the turned shape, from the aim")
	gestures.reset_place()
	gestures.set_box(Vector3i(1, 1, 4))
	gestures.set_follows_look(true)
	player.camera.rotation.x = -1.4
	world._update_aim_box(hit, true)
	check(is_equal_approx(world.aim_shown.aabb.size.y, 2.0), "towards the look, looking down on a wall: 2 m deep downwards (%s)" % world.aim_shown.aabb.size)
	player.camera.rotation.x = 0.0
	gestures.reset_place()
	# La zone : exactement ses sous-cellules, puis oubliée.
	gestures.set_box(Vector3i(3, 3, 3))
	var zone := Shapes.cube(center, Vector3.BACK, Vector3.FORWARD, Vector3i(2, 1, 1))
	player._zone = zone
	player._zone_settings = player._brush_settings()
	world._update_aim_box(hit, true)
	check(_sorted(world.aim_shown.cells) == _sorted(zone), "a zone chosen with the mouse: its own cells, whatever the size of the brush")
	check(world.break_target(hit) and zone.all(func(cell: Vector3i) -> bool: return world.terrain.density(cell) <= 0.0) and player.corner_cells().is_empty(), "dug: only the zone, then forgotten")
	# Loin : 50 m plus loin et 3 m plus bas, dans des zones pas affichées ; dans la Roche-mère ; hors du monde.
	hit.position.z -= 0.5
	gestures.set_box(Vector3i(8, 4, 4))
	var worst := 0.0
	for place: Array in [[0, -3, 50], [50, -3, 0], [-50, -3, -50], [0, -3, 0]]:
		for axis in 3:
			gestures.set_offset(Brush.OFFSETS[axis], place[axis], false)
		# Les pièces de terrain viennent d'être refaites : une nouvelle, comme pour une vraie visée.
		world._spread_step(true)
		hit.collider = world.terrain_pieces.values()[0]
		var before := Time.get_ticks_usec()
		var cells: Array = world.gesture_taken(hit).now
		var done: bool = world.break_target(hit)
		worst = maxf(worst, (Time.get_ticks_usec() - before) / 1000.0)
		check(done and cells.size() > 0 and cells.all(func(cell: Vector3i) -> bool: return world.terrain.density(cell) <= 0.0), "Creative, moved by %s m: %d sub-cells dug " % [place, cells.size()])
		await frames(4)
	print("INFO: the longest far gesture: %.1f ms" % worst)
	world._spread_step(true)
	hit.collider = world.terrain_pieces.values()[0]
	gestures.reset_place()
	gestures.set_offset("hauteur", -50, false)
	world.notice = ""
	check(not world.break_target(hit) and world.notice.contains("Roche-mère") and world.aim_box(hit).gesture == "impossible", "in the mother rock: nothing dug, in red, and why")
	# Un gros geste : ses zones se calculent sur plusieurs images, puis se montent toutes ensemble.
	gestures.reset_place()
	gestures.set_box(Vector3i(8, 8, 4))
	var pieces: Dictionary = world.terrain_pieces.duplicate()
	hit.collider = world.terrain_pieces.values()[0]
	check(world.break_target(hit) and not world._spread.is_empty(), "256 sub-cells: the zones are computed bit by bit")
	var touched: Array = world._spread.keys()
	var images := 0
	var together := true
	while not world._spread.is_empty() and images < 200:
		together = together and touched.all(func(zone: Vector3i) -> bool: return world.terrain_pieces.get(zone) == pieces.get(zone))
		world._spread_step()
		images += 1
	check(together and images < 200 and touched.any(func(zone: Vector3i) -> bool: return world.terrain_pieces.get(zone) != pieces.get(zone)), "then put in place all together (%d zones, %d pictures)" % [touched.size(), images])
	# 0.1.3.11 : le montage n'est jamais dans la même image que la fin d'un long calcul.
	var normal: int = world.spread_usec
	world.settle_all()
	world.spread_usec = 60000000
	pieces = world.terrain_pieces.duplicate()
	var block := []
	var corner: Vector3i = SmoothTerrain.point_of(player.global_position) + Vector3i(12, -6, 12)
	for index in 64:
		block.append(corner + Vector3i(index % 4, index / 16, index / 4 % 4))
	check(world._apply_terrain(world.dug_updates(block), true) and not world._spread.is_empty(), "another big one, 6 m away (%s)" % world.notice)
	touched = world._spread.keys()
	world._spread_step()
	check(not world._spread.is_empty() and touched.all(func(zone: Vector3i) -> bool: return world._spread[zone].done and world.terrain_pieces.get(zone) == pieces.get(zone)), "all computed at once: put in place in the next picture only")
	world._spread_step()
	check(world._spread.is_empty() and touched.any(func(zone: Vector3i) -> bool: return world.terrain_pieces.get(zone) != pieces.get(zone)), "then it is")
	world.spread_usec = normal
	var home := player.global_position
	var edge: float = world.build_limit - 4.0
	player.global_position = Vector3(edge, world.terrain.height_at(edge, 0.5) + 0.05, 0.5)
	gestures.reset_place()
	gestures.set_offset("cote", 50, false)
	var border := {"collider": hit.collider, "position": player.global_position + Vector3(0.0, 0.0, -1.0), "normal": Vector3.UP}
	border.position.y = world.terrain.height_at(border.position.x, border.position.z)
	world.notice = ""
	check(not world.break_target(border) and world.gesture_taken(border).now.is_empty(), "past the edge of the world: nothing dug (%s)" % world.notice)
	player.global_position = home
	# Sous un lac : l'eau descend dans le trou, rien ne plante ; sous les pieds du joueur : il tombe dedans, sans plus.
	gestures.reset_place()
	gestures.set_box(Vector3i(4, 4, 4))
	gestures.set_offset("avant", -2, false)
	check(world.break_target(hit) or not world.notice.is_empty(), "behind the player, where they stand: no problem")
	gestures.reset_place()
	await frames(20)
	check(world.terrain_edits > 0 and is_finite(player.global_position.y), "the world still runs after all that")

# Les sous-cellules lues dans l'image des shaders (comme aim_contour.gdshaderinc).
func _drawn(world: Node3D) -> Array:
	var cells: Array = world.aim_shown.cells
	var low: Vector3i = cells[0]
	var high := low
	for cell: Vector3i in cells:
		low = low.min(cell)
		high = high.max(cell)
	var wide := high.x - low.x + 1
	var layer := wide * (high.z - low.z + 1)
	var columns: PackedInt32Array = world._aim_image.get_data().to_int32_array()
	var found := []
	for index in columns.size():
		for y in 32:
			if columns[index] >> y & 1:
				found.append(low + Vector3i(index % layer % wide, y + index / layer * 32, index % layer / wide))
	return _sorted(found)

func _sorted(cells: Array) -> Array:
	var made := cells.duplicate()
	made.sort()
	return made
