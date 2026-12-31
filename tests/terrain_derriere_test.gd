extends "res://tests/inventaire_plein_test.gd"
# 0.1.4.1 (#527, choix de l'utilisateur) : Survie, poches pleines : la matière creusée redevient du vrai terrain derrière le joueur ; dans un passage étroit, dans la
# place libre la plus proche, même si elle le bouche. Jamais sur lui ni dans le trou qu'il creuse ; sans place : en tas à ses pieds. Le compte est toujours exact.

# Le monde, qui compte les fois où un geste refait les zones.
class Counted extends "res://scripts/world/world.gd":
	var rebuilds := 0
	func _rebuild_changed(zones: Dictionary, tiles: Dictionary, points: Array, with_objects: bool, spread := false) -> void:
		rebuilds += 1
		super(zones, tiles, points, with_objects, spread)

const HAND_OF := {SmoothTerrain.DIRT: "terre", SmoothTerrain.SAND: "sable", SmoothTerrain.CLAY: "argile", SmoothTerrain.GRAVEL: "gravier", SmoothTerrain.STONE: "pierre", SmoothTerrain.LIMESTONE: "calcaire", SmoothTerrain.DARK_STONE: "pierre_sombre"}
var spot_at := 0

func _run() -> void:
	folder = Essais.du_test("terrain_derriere")
	await _open_counted()
	await _open_air()
	await _sand_holds()
	await _wall()
	await _well()
	await _coal()
	await _throwing_away()
	await _too_much()
	await _narrow()
	await _stairs()
	await _shadows_later()
	await _again()
	check(parts == 11, "every part ran to its end (%d)" % parts)
	print("RESULT: %d ground behind checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _open_counted() -> void:
	world = load("res://scenes/world.tscn").instantiate()
	world.set_script(Counted)
	world.terrain_seed = 78
	world.generation_options = Generation.defaults()
	world.load_distance = 2
	world.save_folder = folder.path_join("monde")
	root.add_child(world)
	await frames(30)
	world.finish_terrain()
	player = world.player
	player.set_physics_process(false)
	player.selected_type = -1
	player.brush = 0
	player.brush_size = 0
	player.gestures.current.auto = false
	world.set_game_mode(Inventory.SURVIVAL)
	for id in ["recuperer", "recolter", "ramasser", "creuser", "pioche"]:
		world.notebook.mark(id)

# Une place neuve et plate, en cette matière ; rend la sous-cellule du sol sous les pieds. walls : ce qui s'y ajoute, {décalage : matière}.
func place(kind: int, walls := {}) -> Vector3i:
	await start_at(Vector3(-30.0 + 9.0 * (spot_at % 7), 0.0, -22.0 + 11.0 * (spot_at / 7)))
	spot_at += 1
	world.update_zones(world.player_coordinates(), true)
	world.finish_terrain()
	var ground := SmoothTerrain.point_of(player.global_position)
	var made := {}
	for x in range(-7, 8):
		for z in range(-7, 8):
			for y in range(-5, 9):
				var point := ground + Vector3i(x, y, z)
				if y <= 0:
					made[point] = [SmoothTerrain.ADDED, kind]
				elif world.terrain.density(point) > 0.0:
					made[point] = [SmoothTerrain.DUG, -1]
	for each: Vector3i in walls:
		made[ground + each] = [SmoothTerrain.ADDED, walls[each]]
	world._apply_terrain(made)
	world.terrain.unstable.clear()
	player.global_position = Vector3(ground) * 0.5 + Vector3(0.0, 0.3, 0.0)
	player.velocity = Vector3.ZERO
	player.rotation.y = 0.0
	player.gestures.current.garder = true
	player.gesture.garder = true
	await frames(6)
	await walk(0.0, 1)
	clear_ground()
	fill("pioche_pierre")
	world._dug_here.clear()
	return ground

# Ce que le sol contient ici, {matière : combien} ; un geste ne doit rien y changer, à ce qui est en tas ou en poche près.
func matters(center: Vector3i) -> Dictionary:
	var found := {}
	for x in range(-11, 12):
		for z in range(-23, 12):
			for y in range(-8, 13):
				var point := center + Vector3i(x, y, z)
				if world.terrain.density(point) > 0.0:
					var kind: int = world.terrain.materials.get(point, world.terrain.natural_kind(point))
					# Le sol d'origine sans matière à part : de la terre.
					kind = SmoothTerrain.DIRT if kind == -1 else kind
					found[kind] = int(found.get(kind, 0)) + 1
	return found

# {matière : ce qui manque au sol}
func missing(before: Dictionary, after: Dictionary) -> Dictionary:
	var gone := {}
	for kind: int in before:
		if int(before[kind]) != int(after.get(kind, 0)):
			gone[kind] = int(before[kind]) - int(after.get(kind, 0))
	return gone

# Autant en tas que ce qui manque au sol, matière par matière.
func in_heaps(gone: Dictionary) -> bool:
	var wanted := {}
	for kind: int in gone:
		wanted[HAND_OF.get(kind, "?")] = gone[kind]
	var lying := {}
	for id: String in totals(on_ground()):
		# Un éclat en plus, une fois sur quatre : la chance d'avant.
		if not id.begins_with("eclat"):
			lying[id] = totals(on_ground())[id]
	return lying == wanted

func ups() -> Dictionary:
	var found := {}
	for point: Vector3i in world.terrain.changes:
		if world.terrain.changes[point] > 0.0:
			found[point] = true
	return found

func added(before: Dictionary) -> Array:
	return ups().keys().filter(func(point: Vector3i) -> bool: return not before.has(point))

# Ni dans le joueur, ni la tête dans la terre.
func player_free() -> bool:
	return range(1, 4).all(func(up: int) -> bool: return world.terrain.density(SmoothTerrain.point_of(player.global_position + Vector3.UP * 0.5 * up)) <= 0.0)

# Un geste, là où l'on vise, avec une pioche neuve (cassée, sa main libre prendrait des poignées).
func dig_once(hit: Dictionary) -> bool:
	world.inventory._store().bar[Inventory.HANDS[0]] = Inventory.single(Inventory.catalog_item("pioche_pierre"))
	hit.collider = world.terrain_pieces.values()[0]
	for index in 4000:
		if world.step_dig(0.1, true, hit):
			return true
		if world.dig_time == 0.0:
			return false
	return false

func _open_air() -> void:
	for kind: int in [SmoothTerrain.DIRT, SmoothTerrain.CLAY, SmoothTerrain.GRAVEL, SmoothTerrain.STONE]:
		var ground: Vector3i = await place(kind)
		player.brush_size = 1
		var before := matters(ground)
		var bad := []
		var put := 0
		var most := 0
		for index in 5:
			player.rotation.y = [0.0, 0.5, -0.5][index % 3]
			var hit: Dictionary = await look_down(1.3 + 0.2 * (index / 3))
			var points: Array = world.gather_points(hit, world.dig_center(hit)) if kind != SmoothTerrain.STONE else world.gesture_taken(hit).now
			var solid_before := ups()
			world.rebuilds = 0
			world.notice = ""
			world._full_told = false
			var done: bool = gather() if kind != SmoothTerrain.STONE else dig_once(hit)
			most = maxi(most, world.rebuilds)
			var fresh := added(solid_before)
			put += fresh.size()
			var back: Vector3 = player.global_transform.basis.z
			if not done or world.notice != world.FULL_TEXT or points.any(func(point: Vector3i) -> bool: return world.terrain.density(point) > 0.0) or fresh.any(func(point: Vector3i) -> bool:
					return world._inside_player(point) or (Vector3(point) * 0.5 - player.global_position).dot(back) < 0.0 or world.terrain.materials.get(point) != kind):
				bad.append([index, done, world.notice, fresh])
			await frames(2)
		world.settle_all()
		check(bad.is_empty() and put > 4, "%s, pockets full, 5 gestures: %d sub-cells of ground behind the player, never on him nor in the hole %s" % [HAND_OF[kind], put, bad])
		check(missing(before, matters(ground)).is_empty() and totals(on_ground()).keys().all(func(id: String) -> bool: return id.begins_with("eclat")), "%s: as much ground as before, nothing in heaps %s" % [HAND_OF[kind], [missing(before, matters(ground)), totals(on_ground())]])
		check(most == 1, "%s: the zones are made again once per gesture (%d)" % [HAND_OF[kind], most])
	# On marche dessus, et on le recreuse.
	player.rotation.y = 0.0
	var high := -INF
	for point: Vector3i in ups():
		if (Vector3(point) * 0.5 - player.global_position).length() < 3.0:
			high = maxf(high, point.y * 0.5)
	check(high > player.global_position.y + 0.1, "a real mound to walk on, %.1f m above his feet" % (high - player.global_position.y))
	parts += 1

func _sand_holds() -> void:
	var ground: Vector3i = await place(SmoothTerrain.SAND)
	player.brush_size = 2
	var before := matters(ground)
	for index in 12:
		player.rotation.y = 0.4 * (index % 3 - 1)
		var hit: Dictionary = await look_down(1.2 + 0.1 * (index / 3))
		var was := ups()
		if not gather():
			continue
		var put := added(was)
		# Aussitôt posé, rien ne glisse : ni un mur, ni un plafond.
		if put.any(func(point: Vector3i) -> bool: return world.terrain.fall_target(point) != point or world.terrain.density(point + Vector3i.DOWN) <= 0.0):
			check(false, "gesture %d: sand put where it cannot stay" % index)
		world.settle_all()
		await frames(2)
	check(missing(before, matters(ground)).is_empty() and on_ground().is_empty(), "12 gestures in the sand: every sub-cell is behind, resting on something, 34° at most %s" % [missing(before, matters(ground))])
	parts += 1

# Un mur juste derrière : de ce côté-ci du mur, jamais de l'autre.
func _wall() -> void:
	var wall := {}
	for x in range(-7, 8):
		for y in range(1, 7):
			for z in [2, 3]:
				wall[Vector3i(x, y, z)] = SmoothTerrain.STONE
	var ground: Vector3i = await place(SmoothTerrain.DIRT, wall)
	player.brush_size = 1
	var before := matters(ground)
	var beyond := []
	for index in 5:
		var hit: Dictionary = await look_down(1.3 + 0.15 * index)
		var was := ups()
		gather()
		beyond += added(was).filter(func(point: Vector3i) -> bool: return point.z > ground.z + 1 or world._inside_player(point))
		world.settle_all()
		await frames(2)
	check(beyond.is_empty() and missing(before, matters(ground)).is_empty() and on_ground().is_empty(), "a wall in his back: the ground goes beside him, on this side %s" % [[beyond, missing(before, matters(ground))]])
	parts += 1

# Au fond d'un puits : le trou qu'il creuse prend toute la place : en tas à ses pieds, et il n'est jamais enseveli.
func _well() -> void:
	var wall := {}
	for x in range(-4, 5):
		for z in range(-4, 5):
			if maxi(absi(x), absi(z)) > 1:
				for y in range(1, 8):
					wall[Vector3i(x, y, z)] = SmoothTerrain.DARK_STONE
	var ground: Vector3i = await place(SmoothTerrain.DIRT, wall)
	player.brush_size = 0
	var before := matters(ground)
	var free := true
	var dug := 0
	for index in 24:
		player.rotation.y = index * PI * 0.5
		var hit: Dictionary = await look_down(0.3 + 0.12 * (index / 4 % 3))
		if not hit.is_empty() and gather():
			dug += 1
		world.settle_all()
		await frames(2)
		await walk(player.rotation.y, 2)
		free = free and player_free()
	var gone := missing(before, matters(ground))
	var inside: bool = on_ground().all(func(entry: Dictionary) -> bool: return maxf(absf(entry.position.x - ground.x * 0.5), absf(entry.position.z - ground.z * 0.5)) < 1.0 and free_above(entry.position))
	check(dug > 8 and free and not on_ground().is_empty() and inside, "at the bottom of a well, %d gestures: a heap at his feet, never buried %s" % [dug, places()])
	check(in_heaps(gone), "the well: what left the ground is in the heaps %s" % [[gone, totals(on_ground())]])
	parts += 1

# Un passage de 1 m sur 2 m dans plusieurs roches, bouché derrière lui ; puis il revient en creusant.
func _narrow() -> void:
	var hill := {}
	for x in range(-7, 8):
		for z in range(-22, -2):
			for y in range(1, 9):
				hill[Vector3i(x, y, z)] = SmoothTerrain.STONE if z > -9 else SmoothTerrain.LIMESTONE if x % 2 == 0 else SmoothTerrain.DIRT if y == 2 else SmoothTerrain.DARK_STONE
	var ground: Vector3i = await place(SmoothTerrain.STONE, hill)
	player.brush_size = 0
	player.gestures.set_shape("pave")
	player.gestures.set_box(Vector3i(2, 4, 1))
	player.gestures.set_at_feet(true)
	var start := player.global_position
	var before := matters(ground)
	var free := true
	var most := 0
	var gestures := 0
	for index in 12:
		var hit := aim()
		if not world.gesture_taken(hit).now.is_empty():
			world.rebuilds = 0
			gestures += int(dig_once(hit))
			most = maxi(most, world.rebuilds)
		free = free and player_free()
		await frames(2)
		await walk(0.0, 14)
	world.settle_all()
	var gone := missing(before, matters(ground))
	check(start.z - player.global_position.z > 4.0 and free, "a narrow passage, %.1f m further: never on the player" % (start.z - player.global_position.z))
	check(most == 1 and gestures > 8, "in the passage too, the zones are made again once per gesture (%d gestures, %d)" % [gestures, most])
	check(gone.is_empty() and totals(on_ground()).keys().all(func(id: String) -> bool: return id.begins_with("eclat")), "mixed matters: each one is ground again, of the same kind, nothing in heaps %s" % [[gone, totals(on_ground())]])
	var there := player.global_position
	await walk(PI, 120)
	check(there.z > player.global_position.z - 1.8 and player.global_position.z < start.z - 2.0, "the passage is blocked behind him (%.1f m back)" % (player.global_position.z - there.z))
	for index in 30:
		player.rotation.y = PI
		for again in 6:
			var hit := aim()
			if world.gesture_taken(hit).now.is_empty() or not dig_once(hit):
				break
		await frames(2)
		await walk(PI, 14)
		if player.global_position.z > start.z - 0.6:
			break
	check(player.global_position.z > start.z - 0.6 and player_free(), "it can be dug again: he comes back out (%.1f m from the start)" % (start.z - player.global_position.z))
	world.settle_all()
	check(in_heaps(missing(before, matters(ground))), "there and back: nothing lost, nothing created %s" % [[missing(before, matters(ground)), totals(on_ground())]])
	parts += 1

func _stairs() -> void:
	var ground: Vector3i = await place(SmoothTerrain.DIRT)
	player.brush_size = 0
	player.gestures.set_shape(Shapes.STAIRS_DOWN)
	var start := player.global_position
	var before := matters(ground)
	var free := true
	for index in 6:
		await dig_step()
		free = free and player_free()
		await walk(0.0, 14)
	var gone := missing(before, matters(ground))
	check(player.global_position.y < start.y - 1.5 and free, "stairs down, several gestures a step: %.1f m lower, never buried" % (start.y - player.global_position.y))
	check(in_heaps(gone), "the stairs: nothing lost %s" % [[gone, totals(on_ground())]])
	player.gestures.set_shape("pave")
	parts += 1

# Optimisation : une zone où seule l'ombre des coins change attend les images suivantes. Sa forme et sa collision sont déjà les bonnes ; celles
# dont la forme change sont refaites tout de suite, une fois.
func _shadows_later() -> void:
	var waited := 0
	var wrong := []
	var late := []
	for index in 6:
		var ground: Vector3i = await place(SmoothTerrain.DIRT)
		player.global_position += Vector3(0.5 * index, 0.0, 0.5 * index)
		world._spread_step(true)
		var was := ups()
		world._ground_behind({SmoothTerrain.DIRT: 4})
		var put := added(was)
		var zones := {}
		for point: Vector3i in put:
			for zone in SmoothTerrain.zones_using(point):
				zones[zone] = true
		for zone: Vector3i in zones:
			var waits: bool = world._spread.has(zone)
			waited += int(waits)
			if waits == put.any(func(point: Vector3i) -> bool: return SmoothTerrain.shapes_zone(point, zone)) or not shows(zone, waits):
				wrong.append([ground, zone, waits])
		for image in 120:
			if world._spread.is_empty():
				break
			await frames(1)
		late += zones.keys().filter(func(zone: Vector3i) -> bool: return not shows(zone))
	check(waited > 0 and wrong.is_empty(), "ground behind him: only the zones where nothing but the shading of the corners changes can wait, their shape is right at once (%d) %s" % [waited, wrong])
	check(late.is_empty() and world._spread.is_empty(), "a few pictures later, their shading too %s" % [late])
	parts += 1

# La pièce montrée est celle qu'on ferait maintenant ; shape_only : sans l'ombre des coins.
func shows(zone: Vector3i, shape_only := false) -> bool:
	var fresh: Array = world.terrain.zone_surface(zone)
	var piece: Node3D = world.terrain_pieces.get(zone)
	if fresh[6].is_empty() or piece == null:
		return fresh[6].is_empty() == (piece == null)
	var arrays: Array = piece.get_child(0).mesh.surface_get_arrays(0)
	var shade: Variant = arrays[Mesh.ARRAY_CUSTOM1]
	return arrays[Mesh.ARRAY_VERTEX] == fresh[0] and arrays[Mesh.ARRAY_INDEX] == fresh[6] and piece.get_child_count() == 2 and (shape_only or PackedFloat32Array(shade if shade != null else []) == fresh[7])

# Une sous-cellule de charbon donne deux morceaux : l'un tient encore dans la main, l'autre reste un objet ; les sous-cellules entières redeviennent du sol.
func _coal() -> void:
	var ground: Vector3i = await place(SmoothTerrain.STONE)
	var hand: int = Inventory.HANDS[0]
	var piece := {"poids": world.STONE_PIECE_WEIGHT}
	var room := -1
	for already in range(1, 200):
		world.inventory._store().bar[hand] = {"objet": "charbon", "pile": range(already).map(func(_index: int) -> Dictionary: return piece.duplicate())}
		room = world.inventory.fit_count("bar", hand, {"objet": "charbon", "pile": [piece.duplicate(), piece.duplicate()]})
		if room == 1:
			break
	var held := Inventory.count(world.inventory.item("bar", hand))
	var before := matters(ground)
	world._pocket_stones({SmoothTerrain.COAL: 3}, player.global_position + Vector3(0.0, 0.5, -1.2))
	var now := matters(ground)
	check(room == 1 and Inventory.count(world.inventory.item("bar", hand)) == held + 1 and int(now.get(SmoothTerrain.COAL, 0)) == 2 and totals(on_ground()) == {"charbon": 1}, "3 sub-cells of coal, room for one piece: 1 in the hand, 1 on the ground, 2 sub-cells of coal behind %s" % [[room, now, totals(on_ground())]])
	check(missing(before, now).is_empty(), "nothing else moved")
	# La pierre : un peu de place, d'abord elle.
	clear_ground()
	for already in range(1, 200):
		world.inventory._store().bar[hand] = {"objet": "pierre", "nombre": already}
		room = world.inventory.fit_count("bar", hand, {"objet": "pierre", "nombre": 5})
		if room < 5:
			break
	held = Inventory.count(world.inventory.item("bar", hand))
	before = matters(ground)
	world.stone_harvest(SmoothTerrain.STONE, 8, player.global_position + Vector3(0.0, 0.5, -1.2))
	now = matters(ground)
	var taken := Inventory.count(world.inventory.item("bar", hand)) - held
	check(taken == room and int(now[SmoothTerrain.STONE]) - int(before[SmoothTerrain.STONE]) == 8 - taken and not totals(on_ground()).has("pierre"), "8 of stone, room for %d: the other %d are rock again" % [taken, 8 - taken])
	parts += 1

# « Jeter » : la terre derrière, comme avant ; la pierre cassée à la pioche tombe en éclats, jamais en terrain.
func _throwing_away() -> void:
	var ground: Vector3i = await place(SmoothTerrain.STONE)
	player.brush_size = 1
	player.gestures.current.garder = false
	player.gesture.garder = false
	var before := matters(ground)
	var hit: Dictionary = await look_down()
	var was := ups()
	var broken: int = world.gesture_taken(hit).now.size()
	check(dig_once(hit) and broken > 0 and added(was).is_empty() and totals(on_ground()) == {"eclat_pierre": 2 * broken} and missing(before, matters(ground)) == {SmoothTerrain.STONE: broken}, "« Jeter », stone: %d shards, no rock behind" % totals(on_ground()).get("eclat_pierre", 0))
	ground = await place(SmoothTerrain.DIRT)
	player.brush_size = 1
	player.gestures.current.garder = false
	player.gesture.garder = false
	before = matters(ground)
	hit = await look_down()
	was = ups()
	check(dig_once(hit) and not added(was).is_empty() and on_ground().is_empty() and missing(before, matters(ground)).is_empty(), "« Jeter », earth: ground behind, as before (%d)" % added(was).size())
	# Un passage avec « Jeter » : en tas, comme avant.
	world._pocket_dug([[ground, SmoothTerrain.DIRT]], player.camera.global_position)
	check(totals(on_ground()) == {"terre": 1}, "« Jeter » in a passage: a heap, as before")
	parts += 1

# La limite du terrain sculpté : le geste est refusé, rien n'est pris ni créé ; puis le trou passe, mais plus rien ne se pose : en tas.
func _too_much() -> void:
	# Le sol d'origine, jamais touché : le creuser ajoute des changements.
	await start_at(Vector3(20.0, 0.0, 26.0))
	world.update_zones(world.player_coordinates(), true)
	world.finish_terrain()
	await start_at(Vector3(20.0, 0.0, 26.0))
	world.settle_all()
	var ground := SmoothTerrain.point_of(player.global_position)
	player.rotation.y = 0.0
	player.brush_size = 1
	player.gestures.current.garder = true
	player.gesture.garder = true
	clear_ground()
	fill()
	var hit: Dictionary = await look_down()
	var points: Array = world.gather_points(hit, world.dig_center(hit))
	var before := matters(ground)
	var far := []
	while world.terrain.changes.size() < SmoothTerrain.MAX_CHANGES:
		far.append(Vector3i(far.size() % 200, 900 + far.size() / 40000, far.size() / 200 % 200))
		world.terrain.changes[far[-1]] = SmoothTerrain.DUG
	var done := false
	world.step_gather(0.1, false)
	for index in 40:
		done = done or world.step_gather(0.1, true)
	check(points.any(func(point: Vector3i) -> bool: return not world.terrain.changes.has(point)) and world.notice.begins_with("Limite du terrain") and not done and missing(before, matters(ground)).is_empty() and on_ground().is_empty(), "too much sculpted ground: refused, nothing taken nor created %s" % [[done, world.notice, totals(on_ground())]])
	check(not world._refresh_held and world._held_heaps.is_empty(), "nothing stays held")
	var refused: Dictionary = world._ground_behind({SmoothTerrain.DIRT: 3})
	check(refused == {SmoothTerrain.DIRT: 3} and missing(before, matters(ground)).is_empty(), "no more room for ground behind: it is given back, for a heap")
	for point: Vector3i in far:
		world.terrain.changes.erase(point)
	parts += 1

# Le monde rouvert : ce qui a été posé derrière est toujours là, de la même matière, et ne bouge pas ; un tas aussi.
func _again() -> void:
	var ground: Vector3i = await place(SmoothTerrain.DIRT)
	var was := ups()
	var left: Dictionary = world._ground_behind({SmoothTerrain.DIRT: 3, SmoothTerrain.SAND: 2, SmoothTerrain.STONE: 2, SmoothTerrain.LIMESTONE: 1, SmoothTerrain.DARK_STONE: 1, SmoothTerrain.FLINT: 1, SmoothTerrain.COAL: 2, SmoothTerrain.CLAY: 1, SmoothTerrain.GRAVEL: 1})
	world.put_behind({"objet": "terre", "nombre": 7}, 0, player.camera.global_position)
	world.settle_all()
	var put := {}
	for point: Vector3i in added(was):
		put[point] = world.terrain.materials.get(point)
	var here := player.global_position
	check(put.size() == 14 and left.values().all(func(count: int) -> bool: return count == 0), "14 sub-cells of nine matters behind him (%d)" % put.size())
	world.save_now()
	root.remove_child(world)
	world.free()
	await frames(2)
	await _open()
	parts -= 1
	await start_at(here)
	world.settle_all()
	var changed := put.keys().filter(func(point: Vector3i) -> bool: return world.terrain.density(point) <= 0.0 or world.terrain.materials.get(point) != put[point])
	check(changed.is_empty() and int(totals(on_ground()).get("terre", 0)) == 7, "left and opened again: the same ground, the same matters, the heap too %s" % [changed.map(func(point: Vector3i) -> Array: return [put[point], world.terrain.materials.get(point)])])
	parts += 1
