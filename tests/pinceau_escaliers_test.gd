extends SceneTree
# 0.1.3.11 (#504) : les escaliers du pinceau, réglés : tournés, déplacés, la hauteur et la longueur d'une marche, des deux clics ; et
# les gestes à la souris (d'un bout à l'autre, le sens, la place). D'abord sans monde : au départ, les mêmes sous-cellules qu'avant ; puis
# dans un vrai monde : ce qui se creuse ou se pose est ce que montrait le contour, jamais rien sur le joueur, et d'un clic à l'autre il continue.
# Enlever un escalier posé : enlever_escaliers_test.gd, qui se sert de ce fichier.
const Shapes = preload("res://scripts/terrain/gesture_shapes.gd")
const Brush = preload("res://scripts/player/brush.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const HEADINGS := [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]
const ONES := [Vector2i(1, 2), Vector2i(1, 1), Vector2i(1, 4), Vector2i(2, 2), Vector2i(3, 1), Vector2i(2, 3), Vector2i(4, 4)]
# Tous les gestes de « digest ». Creuser : calculés avec le code d'avant, en visant tout droit ; ici, une visée de côté n'y change rien.
# Poser : ceux d'aujourd'hui (avant, une marche déjà faite que le joueur touchait ne comptait pas : la suite était trop basse).
const DUG_BEFORE := "9f143f89daf550b1caa301e7e4d6e795"
const PLACED_NOW := "a60e1cb1ef15335645ac7d460d523359"
var checks := 0
var failures := 0
var parts := 0
var world: Node3D
var player: CharacterBody3D
var left: Brush
var right: Brush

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
	for aside in 3:
		check(digest(Shapes, false, aside) == DUG_BEFORE and digest(Shapes, true, aside) == PLACED_NOW, "with the sizes of the first day, aimed %d aside: exactly the same sub-cells (%s, %s)" % [aside, digest(Shapes, false, aside), digest(Shapes, true, aside)])
	_dug()
	_built()
	_shown_by_mouse()
	await _open()
	await _both_clicks()
	await _go_on()
	await _straight_on()
	await _one_matter()
	await _drag_stairs()
	await _cancelled()
	await _drag_way()
	await _by_aim()
	await _no_room()
	await _which_click()
	await _thirty()
	await _by_hand()
	check(parts == 16, "every part ran to its end (%d)" % parts)
	print("RESULT: %d stairs checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

# --- Sans monde ---

# Un sol : plat, en pente, une colline ou un trou tout autour, sous terre ; et ce qu'on y creuse ou y pose.
class Ground extends RefCounted:
	var kind := 0
	var made := {}
	func density(point: Vector3i) -> float:
		if made.has(point):
			return made[point]
		var top: int = [0, floori(point.x / 3.0) + floori(point.z / 5.0), 30 if absi(point.x) > 5 or absi(point.z) > 5 else 0, -9 if absi(point.x) > 4 or absi(point.z) > 4 else 0, 40][kind]
		return 1.0 if point.y <= top else -1.0

# Tous ces gestes, six clics de suite chacun, en une phrase ; shapes : le script qui les calcule ; aside : visés plus ou moins de côté.
static func digest(shapes: GDScript, placing: bool, aside: int) -> String:
	var text := ""
	for kind in 4:
		for look: Vector3 in HEADINGS:
			for from in 3:
				for shape: String in [Shapes.STAIRS_UP, Shapes.STAIRS_DOWN]:
					var ground := Ground.new()
					ground.kind = kind
					for click in 6:
						var column := Vector3i(from, 0, -from) + Shapes.heading(look) * (click / 2)
						while ground.density(column) <= 0.0:
							column.y -= 1
						while ground.density(column + Vector3i.UP) > 0.0:
							column.y += 1
						var feet := Vector3(column) * 0.5 + Vector3(0.1, 0.3, 0.1)
						var aimed := column + Shapes.heading(look) * 3 + Shapes.shift(Shapes.heading(look), Vector3i((click % 2 * 2 - 1) * aside * 2, 0, 0))
						var cells: Array
						if placing:
							var here := SmoothTerrain.point_of(feet)
							var body: Array[Vector3i] = [here - Vector3i(1, 0, 1), here + Vector3i(1, 4, 1)]
							cells = shapes.stairs(shape, ground, feet, body, look, aimed, 2 + click % 3, 1 + click % 4, 6)
						else:
							cells = shapes.passage(shape, ground, feet, look, aimed, Vector3i(2 + click % 3, 5, 2 + 2 * (click % 4)), 10)
						text += str(cells)
						# Un clic sur deux, seulement à moitié : une marche déjà commencée.
						for cell: Vector3i in cells.slice(0, cells.size() / (1 + click % 2)):
							ground.made[cell] = 1.0 if placing else -1.0
	return text.md5_text()

static func set_of(cells: Array) -> Dictionary:
	var made := {}
	for cell in cells:
		made[cell] = true
	return made

# Tranche après tranche dans ce sens : la plus basse et la plus haute sous-cellule de chacune.
static func profile(cells: Array, way: Vector3i) -> Array:
	var lows := {}
	var highs := {}
	for cell: Vector3i in cells:
		var far := cell.x * way.x + cell.z * way.z
		lows[far] = mini(lows.get(far, 999), cell.y)
		highs[far] = maxi(highs.get(far, -999), cell.y)
	var order := lows.keys()
	order.sort()
	return order.map(func(far: int) -> Vector2i: return Vector2i(lows[far], highs[far]))

func _dug() -> void:
	var bad := []
	for one: Vector2i in ONES:
		for look: Vector3 in HEADINGS:
			for turns in 4:
				for shape: String in [Shapes.STAIRS_UP, Shapes.STAIRS_DOWN]:
					var feet := Vector3(0.1, 0.1, 0.1)
					var ahead := Shapes.heading(look)
					var way := Shapes.turned(ahead, ahead, Vector2i(turns, 0))
					var ground := Ground.new()
					# Monter : dans une colline tout autour ; descendre : dans un sol plat.
					ground.kind = 2 if shape == Shapes.STAIRS_UP else 0
					var size := Vector3i(3, 5, 3 * one.y)
					var whole := Shapes.passage(shape, ground, feet, look, ahead * 3, size, 20, Vector3i.ZERO, turns, one)
					var steps := profile(whole, way)
					var rise := one.x if shape == Shapes.STAIRS_UP else -one.x
					if steps.size() != size.z or range(size.z).any(func(at: int) -> bool: return steps[at] != steps[0] + Vector2i.ONE * rise * (at / one.y)) or whole.size() != 3 * 5 * size.z:
						bad.append(["steps", shape, one, look, turns, steps])
					# Tourné : le même que si l'on regardait par là ; vers la droite ou la gauche, depuis la rangée visée.
					var there := feet + Vector3(ahead) * 1.5 * (turns % 2)
					if turns != 0 and whole != Shapes.passage(shape, ground, there, Vector3(way), ahead * 3, size, 20, Vector3i.ZERO, 0, one):
						bad.append(["turned", shape, one, look, turns])
					# Une marche à la fois, sans bouger.
					var dug := {}
					for click in 3:
						for cell in Shapes.passage(shape, ground, feet, look, ahead * 3, Vector3i(3, 5, one.y), 30, Vector3i.ZERO, turns, one):
							dug[cell] = true
							ground.made[cell] = -1.0
					if dug != set_of(whole):
						bad.append(["one by one", shape, one, look, turns, dug.size(), whole.size()])
					# Déplacé de côté et en hauteur, sous terre : le même, plus loin.
					var deep := Ground.new()
					deep.kind = 4
					feet.y = 5.1
					var plain := Shapes.passage(shape, deep, feet, look, ahead * 3, size, 20, Vector3i.ZERO, turns, one)
					var moved := Shapes.passage(shape, deep, feet, look, ahead * 3, size, 20, Vector3i(4, -2, 0), turns, one)
					var by := Shapes.shift(ahead, Vector3i(4, -2, 0))
					if turns % 2 == 0 and (plain.is_empty() or moved.size() != plain.size() or range(plain.size()).any(func(at: int) -> bool: return moved[at] - plain[at] != by)):
						bad.append(["moved", shape, one, look, turns])
	check(bad.is_empty(), "dug: every step has its height and its length, turned, moved, and one step at a time makes the same stairs (%d) %s" % [bad.size(), bad.slice(0, 3)])
	parts += 1

func _built() -> void:
	var bad := []
	var feet := Vector3(0.1, 0.6, 0.1)
	var here := SmoothTerrain.point_of(feet)
	var body: Array[Vector3i] = [here - Vector3i(1, 0, 1), here + Vector3i(1, 4, 1)]
	for one: Vector2i in ONES:
		for look: Vector3 in HEADINGS:
			for turns in 4:
				for offset: Vector3i in [Vector3i.ZERO, Vector3i(4, 0, 0), Vector3i(0, 0, 4), Vector3i(-2, 0, -4)]:
					var ahead := Shapes.heading(look)
					var way := Shapes.turned(ahead, ahead, Vector2i(turns, 0))
					var ground := Ground.new()
					var whole := Shapes.stairs(Shapes.STAIRS_UP, ground, feet, body, look, ahead * 3, 2, 3, 6, offset, turns, one)
					var steps := profile(whole, way)
					if steps.size() != 3 * one.y or range(steps.size()).any(func(at: int) -> bool: return steps[at] != Vector2i(1, one.x * (at / one.y + 1))) or whole.size() != 2 * one.y * one.x * 6:
						bad.append(["steps", one, look, turns, offset, steps])
					if offset == Vector3i.ZERO and whole.any(func(cell: Vector3i) -> bool: return cell == cell.clamp(body[0], body[1])):
						bad.append(["on the player", one, look, turns])
					var made := {}
					for click in 3:
						for cell in Shapes.stairs(Shapes.STAIRS_UP, ground, feet, body, look, ahead * 3, 2, 1, 9, offset, turns, one):
							made[cell] = true
							ground.made[cell] = 1.0
					# Dans le jeu, rien ne se pose sur le joueur : une marche qui passe par lui attend qu'il bouge.
					if made != set_of(whole) and not whole.any(func(cell: Vector3i) -> bool: return cell == cell.clamp(body[0], body[1])):
						bad.append(["one by one", one, look, turns, offset, made.size(), whole.size()])
	check(bad.is_empty(), "placed: solid steps of their height and length, turned, moved, never on the player, and one at a time makes the same (%d) %s" % [bad.size(), bad.slice(0, 3)])
	# Descendre dans un trou, avec des marches de 1 m.
	var hole := Ground.new()
	hole.kind = 3
	var down := profile(Shapes.stairs(Shapes.STAIRS_DOWN, hole, feet, body, Vector3.FORWARD, Vector3i(0, 0, -3), 2, 3, 9, Vector3i.ZERO, 0, Vector2i(2, 2)), Vector3i.FORWARD)
	check(down.size() == 6 and range(6).all(func(at: int) -> bool: return down[at].y == -2 * (at / 2 + 1)), "down into a hole: each step 1 m lower, 1 m long (%s)" % str(down))
	parts += 1

# D'un bout à l'autre : le sens, la largeur, les marches.
func _shown_by_mouse() -> void:
	var bad := []
	var widths: Array = Brush.STAIRS.largeur
	for shape: String in [Shapes.STAIRS_UP, Shapes.STAIRS_DOWN]:
		for placing in [false, true]:
			for look: Vector3 in HEADINGS:
				var way := Shapes.heading(look)
				var side := Shapes.shift(way, Vector3i(1, 0, 0))
				var now := [2, 1, Shapes.ONE, Vector3i.FORWARD]
				var from := Vector3i(4, 0, 6)
				# Sur du plat : 3 marches de 1 m, 4 de large.
				var made := Shapes.steps_between(shape, from, from + way * 5 + side * 3, now, placing, widths)
				if made.sens != way or made.largeur != 4 or made.marches != 3 or made.marche != Shapes.ONE:
					bad.append(["flat", shape, placing, look, made])
				# Une pente raide : des marches plus hautes que longues ; douce : plus longues.
				var up := 1 if shape == Shapes.STAIRS_UP else -1
				var steep := Shapes.steps_between(shape, from, from + way * 5 + Vector3i(0, 17 * up, 0), now, placing, widths)
				var gentle := Shapes.steps_between(shape, from, from + way * 15 + Vector3i(0, 3 * up, 0), now, placing, widths)
				if steep.sens != way or steep.marche.x <= steep.marche.y or absi(steep.marche.x * steep.marches - 18) > 2 or absi(steep.marche.y * steep.marches - 6) > 2:
					bad.append(["steep", shape, placing, look, steep])
				if gentle.marche.x != 1 or gentle.marche.y <= 2 or absi(gentle.marche.y * gentle.marches - 16) > 1:
					bad.append(["gentle", shape, placing, look, gentle])
				# Commencé par l'autre bout : le même escalier.
				var other := Shapes.steps_between(shape, from + way * 5 + Vector3i(0, 17 * up, 0), from, now, placing, widths)
				if other.sens != way or other.marches != steep.marches or other.marche != steep.marche or other.debut != from:
					bad.append(["other end", shape, placing, look, other])
				if Shapes.steps_between(shape, from, from, now, placing, widths) != {"sens": now[3], "largeur": 2, "marches": 1, "marche": Shapes.ONE, "debut": from}:
					bad.append(["still", shape, placing])
				var far := Shapes.steps_between(shape, from, from + way * 200 + side * 80 + Vector3i(0, 200 * up, 0), now, placing, widths)
				if far.largeur != 6 or far.marches != Shapes.STEPS_MOST or far.marche != Vector2i(4, 4):
					bad.append(["bounds", far])
	check(bad.is_empty(), "shown from one end to the other: way, width, steps, from the slope, within the bounds (%d) %s" % [bad.size(), bad.slice(0, 3)])
	parts += 1

# --- Dans un vrai monde ---

func _open() -> void:
	root.size = Vector2i(1280, 720)
	world = load("res://scenes/world.tscn").instantiate()
	world.terrain_seed = 73
	root.add_child(world)
	await frames(60)
	world.finish_terrain()
	player = world.player
	player.set_physics_process(false)
	left = player.gestures
	right = left.right
	# La première ouverture du panneau se fait en deux images.
	world.open_action_menu()
	await frames(4)
	world.close_brush_menu()
	check(left.path.is_empty(), "this test never writes the player's own brushes")
	parts += 1

var _spot := 0
var middle := Vector3i.ZERO

# Un endroit remis à neuf, plat et vide au-dessus (huit, à tour de rôle : le monde garde un nombre limité de points sculptés) ; « hill » :
# une paroi de 4 m tout autour du joueur, à 2 m de lui.
func fresh_place(kind: int, hill := false) -> Vector3:
	world.settle_all()
	_spot += 1
	middle = Vector3i(8 + (_spot % 4) * 24, 0, 30 + (_spot / 4) % 2 * 24)
	var zones := {}
	for x in range(-10, 11):
		for z in range(-10, 11):
			for y in range(-8, 12):
				var point := middle + Vector3i(x, y, z)
				var full := y <= (8 if hill and maxi(absi(x), absi(z)) > 3 else 0)
				if (world.terrain.density(point) > 0.0) != full:
					world.terrain.set_density(point, 0.5 if full else -0.5, kind)
				if full:
					world.terrain.materials[point] = kind
				zones[SmoothTerrain.point_zone(point)] = point
	world.settle_all()
	world._refresh_terrain(zones.values())
	world.settle_all()
	await frames(6)
	var at := Vector3(middle) * SmoothTerrain.STEP + Vector3(0.0, 0.25, 0.0)
	player.global_position = at
	player.rotation = Vector3.ZERO
	player.camera.position = Vector3(0.0, 1.6, 0.0)
	player.camera.rotation = Vector3(-0.6, 0.0, 0.0)
	player.brush = 0
	player.brush_size = 0
	left.current = Brush.fresh()
	left.set_auto()
	player.forget_corners()
	# Un morceau tombé au sol au hasard, juste sous la visée, serait visé à la place du sol.
	while not world.ground.entries.is_empty():
		world.ground.remove(0, false)
	await frames(2)
	return at

func hold(kind: int, many := 0) -> void:
	world.set_game_mode(Inventory.SURVIVAL if many > 0 else Inventory.CREATIVE)
	for index in Inventory.BAR_SIZE:
		world.inventory._store().bar[index] = {}
	var id: String = {SmoothTerrain.DIRT: "terre", SmoothTerrain.STONE: "pierre"}[kind]
	world.inventory._store().bar[Inventory.HANDS[0]] = {"objet": id, "nombre": many} if many > 0 else {"objet": id}
	world.inventory.select(Inventory.HANDS[0])
	world.apply_held()

# Creuser : rien en main, sinon le contour montre ce qu'on poserait.
func empty_hand() -> void:
	hold(SmoothTerrain.STONE)
	world.inventory._store().bar[Inventory.HANDS[0]] = {}
	world.apply_held()

func aim(at: Vector3, normal := Vector3.UP) -> Dictionary:
	var ground: Object = world.terrain_pieces.values().filter(func(piece: Variant) -> bool: return is_instance_valid(piece))[0]
	return {"collider": ground, "position": at, "normal": normal}

func solid(point: Vector3i) -> bool:
	return world.terrain.density(point) > 0.0

# Le contour, puis le geste : exactement les mêmes sous-cellules, ni plus ni moins, rien sur le joueur. Rend les sous-cellules.
func gesture(hit: Dictionary, placing: bool, label: String) -> Array:
	if placing:
		hold(SmoothTerrain.STONE)
	else:
		empty_hand()
	var before := {}
	for x in range(-14, 15):
		for y in range(-14, 24):
			for z in range(-14, 15):
				var point := middle + Vector3i(x, y, z)
				before[point] = solid(point)
	hit.collider = aim(Vector3.ZERO).collider
	world.aim_key = ""
	world.aims_right = placing
	var shown: Dictionary = world.aim_box(hit)
	var cells: Array = shown.get("cells", []).duplicate()
	var done: bool = world.place_target(hit, SmoothTerrain.STONE) if placing else world.break_target(hit)
	var changed := {}
	for point: Vector3i in before:
		if solid(point) != before[point]:
			changed[point] = true
	var on_player: bool = placing and changed.keys().any(world._inside_player)
	check(done and not cells.is_empty() and changed == set_of(cells) and not on_player, "%s: exactly what was shown (%d, %d) %s" % [label, cells.size(), changed.size(), "" if done else world.notice])
	world.settle_all()
	return cells

func settings(brush: Brush, shape: String, steps: int, one: Vector2i, turns := 0, blocks := Vector3i.ZERO) -> void:
	brush.set_shape(shape)
	brush.set_size("marches", steps)
	brush.set_size("marche_hauteur", one.x)
	brush.set_size("marche_longueur", one.y)
	brush.turn(turns, 0)
	for index in 3:
		brush.set_offset(["cote", "hauteur", "avant"][index], blocks[index], false)

func _both_clicks() -> void:
	hold(SmoothTerrain.STONE)
	for each: Array in [[true, Shapes.STAIRS_UP], [false, Shapes.STAIRS_UP], [false, Shapes.STAIRS_DOWN]]:
		for set_up: Array in [[Vector2i(1, 2), 0, Vector3i.ZERO], [Vector2i(2, 3), 0, Vector3i.ZERO], [Vector2i(1, 1), 1, Vector3i.ZERO], [Vector2i(2, 1), 3, Vector3i(0, 0, 1)], [Vector2i(1, 2), 2, Vector3i.ZERO], [Vector2i(1, 2), 0, Vector3i(-1, 0, 1)]]:
			var placing: bool = each[0]
			var at := await fresh_place(SmoothTerrain.STONE, not placing and each[1] == Shapes.STAIRS_UP)
			var brush := right if placing else left
			settings(brush, each[1], 2, set_up[0], set_up[1], set_up[2])
			var name := "%s %s, steps %s, turned %d, moved %s" % ["placed" if placing else "dug", each[1], set_up[0], set_up[1], set_up[2]]
			var cells := gesture(aim(at + Vector3(0.0, 0.0, -1.7)), placing, name)
			var way := Shapes.turned(Vector3i.FORWARD, Vector3i.FORWARD, Vector2i(set_up[1], 0))
			var slices := profile(cells, way)
			# La première marche peut être déjà en partie dans le vide.
			check(slices.size() > set_up[0].y and slices.size() <= 2 * set_up[0].y and absi(slices[-1].y - slices[0].y if placing else slices[-1].x - slices[0].x) == set_up[0].x, "%s: two steps that way (%s)" % [name, profile(cells, way)])
	parts += 1

# D'un clic à l'autre, avec d'autres marches : le nouveau commence là où l'autre finit.
func _go_on() -> void:
	hold(SmoothTerrain.STONE)
	var at := await fresh_place(SmoothTerrain.STONE)
	settings(right, Shapes.STAIRS_UP, 2, Vector2i(1, 2))
	var first := profile(gesture(aim(at + Vector3(0.0, 0.0, -1.7)), true, "first stairs"), Vector3i.FORWARD)
	settings(right, Shapes.STAIRS_UP, 1, Vector2i(1, 2))
	var second := profile(gesture(aim(at + Vector3(0.0, 0.0, -1.7)), true, "one step more"), Vector3i.FORWARD)
	check(second[-1].y == first[-1].y + 1 and second.size() == 2, "it goes on from the last step (%s, %s)" % [first, second])
	at = await fresh_place(SmoothTerrain.STONE)
	settings(left, Shapes.STAIRS_DOWN, 2, Vector2i(1, 2), 1)
	first = profile(gesture(aim(at + Vector3(0.0, 0.0, -1.7)), false, "dug to the right"), Vector3i.RIGHT)
	second = profile(gesture(aim(at + Vector3(0.0, 0.0, -1.7)), false, "and on"), Vector3i.RIGHT)
	check(left.turns().x == 1 and second[0].x == first[-1].x - 1, "one step lower (%s, %s)" % [first, second])
	parts += 1

# Signalé par l'utilisateur (29.12) : monter sur ce qu'on vient de creuser ou de poser, viser devant, un mur, le plafond, une marche : la suite
# part toujours de la même place, droit devant ; avant, dans la rangée d'à côté dès que la visée touchait un mur du passage.
func _straight_on() -> void:
	hold(SmoothTerrain.STONE)
	for each: Array in [[false, Shapes.STAIRS_UP], [false, Shapes.STAIRS_DOWN], [true, Shapes.STAIRS_UP], [false, Brush.BOX]]:
		var placing: bool = each[0]
		var at := await fresh_place(SmoothTerrain.STONE, not placing and each[1] != Shapes.STAIRS_DOWN)
		var brush := right if placing else left
		if each[1] == Brush.BOX:
			brush.set_box(Vector3i(2, 5, 4))
			brush.set_at_feet(true)
		else:
			settings(brush, each[1], 2, Vector2i(1, 2))
		var name := "%s %s" % ["placed" if placing else "dug", each[1]]
		player.global_position = at + Vector3(0.25, 0.0, 0.0)
		var first := gesture(aim(player.global_position + Vector3(0.0, 0.0, -1.7)), placing, name)
		await frames(4)
		var depths := first.map(func(cell: Vector3i) -> int: return cell.z)
		var wanted := {}
		var tried := 0
		# Du bas à presque la fin ; de côté : contre un mur du passage, ou au bord de la marche posée (rangée de 1 m, le joueur en fait 0,64).
		for z in range(int(depths.max()), int(depths.min()), -1):
			var heights := first.filter(func(cell: Vector3i) -> bool: return cell.z == z).map(func(cell: Vector3i) -> int: return cell.y)
			var ground: int = heights.max() if placing else heights.min() - 1
			for side: float in ([-0.2, 0.0, 0.2] if not placing else [-0.45, 0.0, 0.45]):
				player.global_position = Vector3(floorf(first[0].x / 2.0) + 0.25 + side, ground * 0.5 + 0.25, z * 0.5)
				for yaw in [-35, -15, 0, 15, 35]:
					for pitch in [-45, -15, 15]:
						player.camera.rotation = Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0.0)
						var hit: Dictionary = player.get_target()
						if hit.is_empty() or not hit.collider.is_in_group("ground") or player.camera.global_position.distance_to(hit.position) > player.break_reach:
							continue
						var cells: Array = world.gesture_placed(hit, SmoothTerrain.STONE).cells if placing else world.gesture_taken(hit).cells
						tried += 1
						wanted[str(cells)] = cells
		var way: Array = wanted.values()[0] if not wanted.is_empty() else []
		var next: Array = way.map(func(cell: Vector3i) -> int: return cell.z)
		check(tried > 40 and wanted.size() == 1 and next.max() == depths.min() - 1, "%s: from everywhere on it, aimed anywhere (%d), it goes on straight ahead, right after it (%d ways) %s" % [name, tried, wanted.size(), wanted.values().map(func(cells: Array) -> Array: return [cells.size(), cells.min(), cells.max()]).slice(0, 4)])
		check(set_of(way.map(func(cell: Vector3i) -> int: return cell.x)).size() == 2 and way.all(func(cell: Vector3i) -> bool: return first.any(func(other: Vector3i) -> bool: return other.x == cell.x)), "%s: as wide, in the same row" % name)
	parts += 1

# « Même matière » : un passage s'arrête à une autre matière, et le dit ; « Tout » la prend aussi.
func _one_matter() -> void:
	for all in [false, true]:
		empty_hand()
		var at := await fresh_place(SmoothTerrain.STONE, true)
		for x in range(-10, 11):
			for z in range(-10, 11):
				for y in range(4, 9):
					if solid(middle + Vector3i(x, y, z)):
						world.terrain.materials[middle + Vector3i(x, y, z)] = SmoothTerrain.DIRT
		settings(left, Shapes.STAIRS_UP, 2, Vector2i(1, 2))
		left.set_takes_all(all)
		player.global_position = at + Vector3(0.25, 0.0, 0.0)
		world.notice = ""
		var cells := gesture(aim(at + Vector3(0.25, 2.2, -1.75), Vector3.BACK), false, "dirt over stone, everything: %s" % all)
		check(cells.size() < 10 and world.notice.contains("« Tout »") if not all else cells.size() > 25 and not world.notice.contains("matière"), "dirt over stone: %d sub-cells, and why it stops is said (%s)" % [cells.size(), world.notice])
	parts += 1

# --- La souris ---

func press(name: String, pressed := true) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = name
	event.pressed = pressed
	return event

func gaze(spot: Vector3) -> void:
	player.camera.look_at(spot)
	await frames(2)
	if player.picking:
		player.step_corners()

func pick(how: String, for_right: bool) -> void:
	if world.brush_open:
		world.close_brush_menu()
	world.open_action_menu(for_right)
	world.brush_menu._by_mouse(how)

func button(for_right: bool) -> String:
	return "place_block" if for_right else "break_block"

func let_go(for_right: bool) -> void:
	player._input(press(button(for_right), false))

func _drag_stairs() -> void:
	hold(SmoothTerrain.STONE)
	for for_right in [false, true]:
		for way: Vector3 in HEADINGS:
			var at := await fresh_place(SmoothTerrain.STONE)
			player.global_position = at - way
			player.look_at(player.global_position + way)
			await frames(2)
			var brush := right if for_right else left
			settings(brush, Shapes.STAIRS_UP if for_right else Shapes.STAIRS_DOWN, 1, Vector2i(1, 2))
			var side := way.cross(Vector3.UP)
			pick(player.ZONE, for_right)
			await gaze(at + way * 0.7 - side * 0.5)
			var edits: int = world.terrain_edits
			var one_step: Array = player.corner_cells(for_right).duplicate()
			player.corner_input(press(button(for_right)))
			await gaze(at + way * 2.6 + side * 0.5)
			var cells: Array = player.corner_cells(for_right).duplicate()
			var name := "%s click, dragged to %s" % ["right" if for_right else "left", way]
			check(not one_step.is_empty() and player.corners_ordered(for_right) and world.notice.contains("marches") and brush.sizes().marches >= 2 and brush.sizes().largeur >= 3 and Shapes.turned(Shapes.heading(way), Shapes.heading(way), brush.turns()) == Shapes.heading(way) and profile(cells, Shapes.heading(way)).size() == brush.sizes().marches * brush.step().y, "%s: its steps, its width (%s, %s)" % [name, brush.sizes(), world.notice])
			let_go(for_right)
			check(not player.picking and world.brush_open and world.brush_menu.right_tab == for_right and world.terrain_edits == edits, "%s: released, the panel is back, nothing done" % name)
			world.close_brush_menu()
			check(player.corner_cells(for_right) == cells and player.corner_cells(not for_right).is_empty(), "%s: it waits for this click only" % name)
			var wanted := cells.filter(func(point: Vector3i) -> bool: return solid(point) != for_right and not (for_right and world._inside_player(point)))
			var done := gesture(aim(at + way * 2.0), for_right, name)
			check(set_of(done) == set_of(wanted) and player.corner_cells(for_right).is_empty(), "%s: the first gesture does those, then it is forgotten" % name)
	# D'après la pente : contre une paroi, plus haut que long.
	var at := await fresh_place(SmoothTerrain.STONE, true)
	settings(left, Shapes.STAIRS_UP, 1, Vector2i(1, 2))
	pick(player.ZONE, false)
	await gaze(at + Vector3(0.0, 0.3, -1.75))
	player.corner_input(press("break_block"))
	await gaze(at + Vector3(0.0, 2.9, -1.75))
	check(left.step().x * left.sizes().marches >= 5, "up a wall: as high as shown (%s)" % left.sizes())
	player.cancel_corners()
	world.close_brush_menu()
	parts += 1

# Annuler : le pinceau d'avant, rien de creusé ni de posé.
func _cancelled() -> void:
	hold(SmoothTerrain.STONE)
	var wrong := []
	var changed := 0
	var at := await fresh_place(SmoothTerrain.STONE)
	for for_right in [false, true]:
		for how: String in [player.ZONE, player.DIRECTION]:
			for shape: String in [Shapes.STAIRS_DOWN, Shapes.STAIRS_UP, Brush.BOX]:
				left.current = Brush.fresh()
				var brush := right if for_right else left
				settings(brush, Shapes.STAIRS_DOWN, 2, Vector2i(2, 3), 1, Vector3i(1, 0, 0))
				brush.set_shape(shape)
				var was: Dictionary = left.current.duplicate(true)
				var edits: int = world.terrain_edits
				for end in ["other", "brush_next", "echap", "focus"]:
					pick(how, for_right)
					await gaze(at + Vector3(0.0, 0.0, -1.2))
					player.corner_input(press(button(for_right)))
					await gaze(at + Vector3(1.6, 0.0, -2.8))
					changed += int(left.current != was)
					match end:
						"echap":
							player.cancel_corners()
						"focus":
							player.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
						_:
							player.corner_input(press(button(not for_right) if end == "other" else end))
					let_go(for_right)
					if player.picking or not world.brush_open or left.current != was or right.current != left.current.droit or world.terrain_edits != edits or not player._zone.is_empty():
						wrong.append([end, how, shape, for_right])
					world.close_brush_menu()
	check(wrong.is_empty() and changed >= 20, "cancelled four ways, two gestures, both clicks: the brush of before, nothing dug or placed (%d changed while dragging) %s" % [changed, wrong])
	parts += 1

func _drag_way() -> void:
	for for_right in [false, true]:
		hold(SmoothTerrain.STONE)
		var at := await fresh_place(SmoothTerrain.STONE)
		var brush := right if for_right else left
		settings(brush, Shapes.STAIRS_UP if for_right else Shapes.STAIRS_DOWN, 2, Vector2i(1, 2))
		pick(player.DIRECTION, for_right)
		var first := at + Vector3(0.0, 0.0, -1.5)
		await gaze(first)
		player.corner_input(press(button(for_right)))
		for way: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
			await gaze(player._corner_hit.position + way * 0.7)
			check(Shapes.turned(Vector3i.FORWARD, Vector3i.FORWARD, brush.turns()) == Vector3i(way) and not player.corner_cells(for_right).is_empty(), "stairs, right click %s: dragged to %s, they go there (%s)" % [for_right, way, brush.turns()])
		await gaze(player._corner_hit.position + Vector3.RIGHT * 0.7)
		var shown: Array = player.corner_cells(for_right).duplicate()
		let_go(for_right)
		world.close_brush_menu()
		await gaze(first)
		if not for_right:
			empty_hand()
		world.aim_key = ""
		var cells: Array = world.aim_box(player.get_target()).cells
		check(brush.turns() == Vector2i(1, 0) and set_of(cells) == set_of(shown.filter(func(point: Vector3i) -> bool: return solid(point) != for_right)), "released: the next gesture is the shape that was shown, right click %s (%s, %s)" % [for_right, cells, shown])
	parts += 1

# « Placer à la souris » : plus aux pieds ; la forme suit la visée, sans rien maintenir, et le clic la fait là où elle se montrait.
func _by_aim() -> void:
	for for_right in [false, true]:
		for shape: String in [Brush.BOX, Shapes.STAIRS_UP, Shapes.STAIRS_DOWN]:
			for turn in 4:
				# Creuser vers le haut, ou descendre en posant : il faut une paroi, un trou.
				var hill: bool = not for_right and shape == Shapes.STAIRS_UP
				var at := await fresh_place(SmoothTerrain.STONE, hill)
				if for_right and shape == Shapes.STAIRS_DOWN:
					at += Vector3.UP * 2.0
					player.global_position = at
				var brush := right if for_right else left
				hold(SmoothTerrain.STONE)
				if not for_right:
					empty_hand()
				settings(brush, shape, 3, Vector2i(1, 2), turn) if shape != Brush.BOX else brush.set_shape(shape)
				if shape == Brush.BOX:
					brush.set_box(Vector3i(2, 2, 3))
					brush.set_at_feet(true)
					brush.turn(turn, 0)
				var name := "%s, %s click, turned %d" % [shape, "right" if for_right else "left", turn]
				check(brush.starts_at_feet(), "%s: at the feet at first" % name)
				world.open_action_menu(for_right)
				world.brush_menu.tiles.souris_placer.pressed.emit()
				check(not world.brush_open and not player.picking and not brush.starts_at_feet() and world.aims_right == for_right and world.notice.begins_with("Clic droit" if for_right else "Clic gauche"), "%s: back in the game at once, nothing to drag (%s)" % [name, world.notice])
				var seen := []
				var last := {}
				for across in [-1.0, 0.0, 1.0]:
					last = aim(at + Vector3(across, 0.3 if hill else -0.05, -1.75), Vector3.BACK if hill else Vector3.UP)
					if for_right and shape == Shapes.STAIRS_DOWN:
						last = aim(at + Vector3(across, 0.0, -1.75))
					world.aim_key = ""
					var shown: Dictionary = world.aim_box(last)
					seen.append(set_of(shown.get("cells", [])))
					var start: Vector3i = world.place_center(last) if for_right else world.dig_center(last)
					if shape != Brush.BOX and not shown.get("cells", []).any(func(cell: Vector3i) -> bool: return absi(cell.x - start.x) <= 1 and absi(cell.z - start.z) <= 1):
						check(false, "%s: not where one aims (%s, %s)" % [name, start, shown])
				check(not seen[0].is_empty() and seen[0] != seen[1] and seen[1] != seen[2], "%s: it follows the aim (%s)" % [name, seen.map(func(each: Dictionary) -> int: return each.size())])
				gesture(last, for_right, name)
	# Un escalier là où l'on vise : sa première marche y est, au milieu de sa largeur, sur aucune grille.
	var at := await fresh_place(SmoothTerrain.STONE)
	hold(SmoothTerrain.STONE)
	settings(right, Shapes.STAIRS_UP, 3, Vector2i(1, 2))
	right.set_at_feet(false)
	for step in 6:
		var hit := aim(at + Vector3(0.5 * step - 1.0, 0.0, -1.5 - 0.5 * (step % 3)))
		var cells: Array = world.placed_cells(world.place_center(hit), hit.normal)
		check(cells.size() == 24 and cells[0] == world.place_center(hit), "aimed %d sub-cells further: exactly there (%d: %s, %s)" % [step, cells.size(), cells[0], world.place_center(hit)])
	parts += 1

# Pas la place : la forme se voit en rouge, la raison est dite une fois, et le clic ne fait rien ; dès qu'elle va, plus de rouge.
func _no_room() -> void:
	# En Auto aussi, avec un escalier ; le geste simple, lui, ne dit rien.
	var flat := await fresh_place(SmoothTerrain.STONE)
	empty_hand()
	left.set_auto()
	left.set_shape(Shapes.STAIRS_UP)
	world.aim_key = ""
	var red: Dictionary = world.aim_box(aim(flat + Vector3(0.0, -0.05, -1.75)))
	check(left.is_auto() and red.get("gesture", "") == "impossible", "Auto, stairs up on flat ground: in red too")
	for feet in [true, false]:
		for each: Array in [[false, Shapes.STAIRS_UP], [true, Shapes.STAIRS_DOWN]]:
			var at := await fresh_place(SmoothTerrain.STONE)
			hold(SmoothTerrain.STONE)
			if not each[0]:
				empty_hand()
			var brush := right if each[0] else left
			settings(brush, each[1], 4, Vector2i(1, 2))
			brush.set_at_feet(feet)
			var hit := aim(at + Vector3(0.0, -0.05, -1.75))
			var edits: int = world.terrain_edits
			world.notice = ""
			world.aim_key = ""
			world.aims_right = each[0]
			var shown: Dictionary = world.aim_box(hit)
			var why: String = world.notice
			world.notice = ""
			world.aim_box(hit)
			var done: bool = world.place_target(hit, SmoothTerrain.STONE) if each[0] else world.break_target(hit)
			check(shown.get("gesture", "") == "impossible" and shown.ghost and shown.cells.size() >= 24 and not why.is_empty() and not done and world.terrain_edits == edits, "%s, at the feet %s: no room, shown in red, and why (%d, %s)" % [each[1], feet, shown.get("cells", []).size(), why])
			world._show_ghost(shown)
			check(world.ghost.visible, "and drawn")
			world.open_action_menu(each[0])
			world.brush_menu._by_mouse(player.DIRECTION)
			await gaze(at + Vector3(0.0, 0.0, -1.5))
			check(player.pick_blocked() and world.aim_box(player.get_target()).gesture == "impossible" and world._aim_key(player.get_target(), true) != "", "and while choosing with the mouse")
			player.cancel_corners()
			world.close_brush_menu()
			brush.set_shape(Shapes.STAIRS_DOWN if each[1] == Shapes.STAIRS_UP else Shapes.STAIRS_UP)
			brush.set_at_feet(feet)
			check(world.aim_box(hit).gesture == ("poser" if each[0] else "creuser"), "the other stairs fit: no red")
	parts += 1

# La surbrillance du dernier onglet d'Alt + B ; main vide : toujours le clic gauche.
func _which_click() -> void:
	var at := await fresh_place(SmoothTerrain.STONE)
	var hit := aim(at + Vector3(0.0, -0.05, -1.75))
	var seen := []
	for each: Array in [[true, true], [false, true], [true, false], [false, false]]:
		hold(SmoothTerrain.STONE)
		if not each[1]:
			empty_hand()
		world.open_action_menu(false)
		world.brush_menu.show_tab(each[0])
		world.close_brush_menu()
		var key: String = world._aim_key(hit, true)
		seen.append(world.aim_box(hit).get("gesture", ""))
		check(key != "" and world.aims_right == each[0], "the tab it was left on")
	check(seen == ["poser", "creuser", "creuser", "creuser"], "the outline is the one of the last tab; empty hand: the left click (%s)" % [seen])
	world.open_action_menu(true)
	world.close_brush_menu()
	world.open_action_menu()
	check(world.brush_open and world.brush_menu.right_tab, "Alt + B comes back to the last tab")
	world.close_brush_menu()
	world.aims_right = true
	parts += 1

# Trente marches : montrées en entier (creuser, poser), posées et enlevées.
func _thirty() -> void:
	var at := await fresh_place(SmoothTerrain.STONE)
	hold(SmoothTerrain.STONE)
	world.aims_right = true
	settings(right, Shapes.STAIRS_UP, 30, Vector2i(1, 2))
	var hit := aim(at + Vector3(0.0, -0.05, -1.75))
	check(right.volume() == 1860 and right.fits(Brush.CREATIVE_LIMIT), "30 steps fit in one gesture (%d)" % right.volume())
	var began := Time.get_ticks_usec()
	var shown: Dictionary = world.aim_box(hit)
	var spent := (Time.get_ticks_usec() - began) / 1000.0
	print("30 marches, contour : %.1f ms" % spent)
	var before: Dictionary = world.terrain.materials.duplicate()
	check(world.place_target(hit, SmoothTerrain.STONE), "placed")
	world.settle_all()
	var cells: Array = world.terrain.materials.keys().filter(func(cell: Vector3i) -> bool: return not before.has(cell))
	check(set_of(cells) == set_of(shown.cells) and cells.size() > 1200, "as shown (%d, %d)" % [cells.size(), shown.cells.size()])
	settings(left, Shapes.STAIRS_UP, 30, Vector2i(1, 2))
	empty_hand()
	began = Time.get_ticks_usec()
	var gone: Array = world.gesture_taken(aim(Vector3(shown.cells[0]) * SmoothTerrain.STEP + Vector3(0.0, 0.2, 0.0))).cells
	print("30 marches, à enlever : %.1f ms" % ((Time.get_ticks_usec() - began) / 1000.0))
	# Sous la première marche, ce qui bouche un creux du terrain reste.
	var left_there := cells.filter(func(cell: Vector3i) -> bool: return not gone.has(cell))
	check(gone.size() == right.volume() and left_there.all(func(cell: Vector3i) -> bool: return cell.y < cells[0].y or cell.y <= middle.y), "and taken away in one click (%d of %d) %s" % [gone.size(), cells.size(), left_there])
	parts += 1

# En Survie : la limite de ce qu'on tient, en plusieurs gestes ; une poignée par sous-cellule.
func _by_hand() -> void:
	hold(SmoothTerrain.DIRT, 30)
	var at := await fresh_place(SmoothTerrain.DIRT)
	settings(right, Shapes.STAIRS_UP, 1, Vector2i(2, 2))
	pick(player.ZONE, true)
	await gaze(at + Vector3(0.0, 0.0, -1.5))
	player.corner_input(press("place_block"))
	let_go(true)
	world.close_brush_menu()
	var cells: Array = player.corner_cells(true).duplicate()
	check(cells.size() == 8 and world.place_limit() == 2, "a step of 1 m by 1 m, two handfuls at a time (%d)" % cells.size())
	var clicks := 0
	while not player.corner_cells(true).is_empty() and clicks < 9:
		clicks += 1
		if not world.place_target(aim(at + Vector3(0.0, 0.0, -1.5)), SmoothTerrain.DIRT):
			break
	check(clicks == 4 and cells.all(solid) and Inventory.count(world.inventory.held()) == 22, "four gestures, then it is forgotten: 8 handfuls (%d, %d)" % [clicks, Inventory.count(world.inventory.held())])
	settings(right, Shapes.STAIRS_UP, 3, Vector2i(1, 2))
	check(world.place_too_big() and not world.place_target(aim(at + Vector3(0.0, 0.0, -1.5)), SmoothTerrain.DIRT) and world.notice.contains("Trop grand"), "three steps at once by hand: too big, said")
	# Sans « Aux pieds » : la suite reste à sa place, même si la visée a bougé ; plus de matière : oubliée.
	for held in [30, 5]:
		at = await fresh_place(SmoothTerrain.DIRT)
		hold(SmoothTerrain.DIRT, held)
		settings(right, Shapes.STAIRS_UP, 1, Vector2i(2, 2))
		right.set_at_feet(false)
		var first := aim(at + Vector3(0.0, 0.0, -1.5))
		var whole: Array = world.placed_cells(world.place_center(first), Vector3.UP).duplicate()
		clicks = 0
		while clicks < 9 and (clicks == 0 or not player.corner_cells(true).is_empty()):
			if not world.place_target(aim(at + Vector3(0.5 * clicks, 0.0, -1.5)), SmoothTerrain.DIRT):
				break
			clicks += 1
		var there := whole.filter(solid).size()
		check(whole.size() == 8 and clicks == (4 if held == 30 else 3) and there == mini(held, 8) and player.corner_cells(true).is_empty(), "where aimed, %d handfuls: in place, then forgotten (%d clicks, %d placed)" % [held, clicks, there])
	right.set_at_feet(true)
	# Creuser avec une pioche en pierre : 8 à la fois.
	at = await fresh_place(SmoothTerrain.STONE)
	world.inventory.put("bar", world.inventory.selected(), Inventory.single(Inventory.catalog_item("pioche_pierre")))
	world.apply_held()
	settings(left, Shapes.STAIRS_DOWN, 1, Vector2i(2, 2))
	var taken: Dictionary = world.gesture_taken(aim(at + Vector3(0.0, 0.0, -1.5)))
	check(not world.gesture_too_big() and taken.now.size() == 8 and taken.cells.size() >= 8, "one high step with a stone pickaxe: 8 sub-cells at a time (%d of %d)" % [taken.now.size(), taken.cells.size()])
	world.queue_free()
	parts += 1
