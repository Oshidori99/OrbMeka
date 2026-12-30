extends SceneTree
# 0.1.1.3 (#289, demande de l'utilisateur) : le monde de test : 64 × 64 m, moitié moins haut et moins profond, un exemple de chaque
# chose du jeu, et un mur invisible qu'on ne passe jamais : à pied, en courant, en sautant, à la nage, en volant (le plus
# vite et le plus haut possible), en creusant, dans les coins ; ni les animaux, ni ce qu'on lance ou pose, ni les arbres
# abattus, les hauts coupés et les branches, couronne et feuilles comprises.
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const TestTerrain = preload("res://scripts/terrain/test_terrain.gd")
const Species = preload("res://scripts/animals/animal_species.gd")
const Trees = preload("res://scripts/nature/trees.gd")
const Plants = preload("res://scripts/nature/plants.gd")
const Rocks = preload("res://scripts/nature/rocks.gd")
const TreeParts = preload("res://scripts/nature/tree_parts.gd")
const MeshArrays = preload("res://scripts/terrain/mesh_arrays.gd")
# Le temps passe 8 fois plus vite, par les mêmes pas de 1/60 s (rien d'autre ne change dans les mouvements).
const HASTE := 8
var checks := 0
var failures := 0
var world: Node3D
var player: CharacterBody3D

func _initialize() -> void:
	Essais.du_test("barriere")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _run() -> void:
	_normal_worlds()
	_content()
	Engine.physics_ticks_per_second = 60 * HASTE
	Engine.max_physics_steps_per_frame = 8 * HASTE
	Engine.time_scale = HASTE
	await _open()
	await _names()
	await _cave_walk()
	await _walls()
	await _digging()
	await _things()
	await _falling()
	world.free()
	Engine.time_scale = 1.0
	Engine.max_physics_steps_per_frame = 8
	Engine.physics_ticks_per_second = 60
	await _entry()
	print("RESULT: %d test world checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

# Les mondes normaux ne passent pas par là.
func _normal_worlds() -> void:
	var options := Generation.defaults()
	check(not TestTerrain.is_test(options) and TestTerrain.is_test(TestTerrain.options()), "only the test world carries the mark")
	check(TestTerrain.make(options).get_script() == SmoothTerrain and TestTerrain.make({}).get_script() == SmoothTerrain, "a normal world keeps its own terrain")
	check(TestTerrain.half_zones_for(options) == Generation.half_zones() and TestTerrain.layers_for(options) == SmoothTerrain.layers_of(options), "a normal world keeps its size and its layers")
	check(Generation.VERSION == 35 and SmoothTerrain.new().walls == INF, "same generation number, no wall in a normal world")

func _new_terrain() -> RefCounted:
	var made: RefCounted = TestTerrain.make(TestTerrain.options())
	made.setup(TestTerrain.SEED, load("res://scripts/world/world.gd").flat_spots(), TestTerrain.options(), false)
	return made

func _content() -> void:
	var started := Time.get_ticks_msec()
	var terrain := _new_terrain()
	check(terrain.prepare_step(0) and terrain.prepare_progress() >= 1.0, "nothing left to prepare (%d ms)" % (Time.get_ticks_msec() - started))
	check(terrain.half_zones == 4 and terrain.mother_rock_top * 2 == SmoothTerrain.layers_of(Generation.defaults())[3], "8 x 8 zones, half as deep")
	var trees := {}
	var plants := {}
	var sizes := {}
	var shapes := {}
	var stones := {}
	var pebbles := {}
	var branches := {}
	var kinds := {}
	var highest := -INF
	var lowest := INF
	var out := 0
	for zx in range(-4, 4):
		for zz in range(-4, 4):
			var zone := Vector2i(zx, zz)
			for tree: Dictionary in terrain.trees_in_zone(zone):
				trees[Vector2i(tree.espece, tree.classe)] = true
				trees["forme %d %d" % [tree.espece, tree.forme]] = true
				if tree.has("liane"):
					trees["liane"] = true
				out += int(absf(tree.x) > 28.0 or absf(tree.z) > 28.0)
			for plant: Dictionary in terrain.plants_in_zone(zone):
				plants[plant.plante] = true
			for rock: Dictionary in terrain.rocks_in_zone(zone):
				sizes[rock.taille] = true
				shapes[rock.forme] = true
				stones["calcaire" if rock.calcaire else "pierre"] = true
				if rock.silex:
					stones["silex"] = true
			for pebble: Dictionary in terrain.pebbles_in_zone(zone):
				pebbles["%d %s" % [pebble.taille, "silex" if pebble.has("silex") else ("calcaire" if pebble.has("calcaire") else "pierre")]] = true
			for branch: Dictionary in terrain.dead_branches_in_zone(zone):
				branches[[branch.espece, branch.droite, branch.pourrie]] = true
	for x in range(-64, 65):
		for z in range(-64, 65):
			var column := Vector2i(x, z)
			var height: float = terrain.ground_height(column)
			highest = maxf(highest, height)
			lowest = minf(lowest, height)
			kinds[terrain.surface_kind(column)] = true
	# Comptés d'après les listes du jeu : un arbre, une plante ou une taille ajoutés au jeu sans l'être ici font échouer ce test.
	var species: int = Trees.KIND_NAMES.size() * (Trees.SIZE_NAMES.size() + Trees.FORMS) + 1
	check(trees.size() == species and out == 0, "every tree: 4 kinds in 5 sizes, 3 shapes each, one vine (%d of %d)" % [trees.size(), species])
	check(plants.size() == Plants.NAMES.size(), "every plant (%d)" % plants.size())
	check(sizes.size() == Rocks.SIZE_NAMES.size() and shapes.size() == 7 and stones.size() == 3, "rocks of every size and shape, limestone and flint")
	check(pebbles.size() == 21, "pebbles of every size in the three stones (%d)" % pebbles.size())
	check(branches.size() == 16, "dead branches: every wood, sound or rotten, straight or bent")
	var wanted: Array = TestTerrain.PATCHES + [-1]
	check(wanted.all(func(kind: int) -> bool: return kinds.has(kind)), "every ground material on the surface (%s)" % str(kinds.keys()))
	check(highest > 5.0 and highest < 6.5 and lowest < -1.4 and lowest > -2.0, "a small hill (%.1f m) and a pond (%.1f m)" % [highest, lowest])
	check(terrain.all_lakes().size() == 1 and terrain.water_level_at(TestTerrain.POND) == TestTerrain.POND_LEVEL, "one pond, full")
	# La grotte : du pied de la colline à la Roche-mère, sans marche trop haute entre deux boules.
	var entry: Vector2 = terrain.cave_entrances()[0]
	check(terrain.cave_open(Vector2i(roundi(entry.x * 2.0), roundi(entry.y * 2.0))), "the cave opens at the foot of the hill")
	var deepest := 0.0
	for nodes: Array in terrain._cave_zones.values():
		for node: Dictionary in nodes:
			deepest = minf(deepest, node.at.y - node.radius)
			out += int(absf(node.at.x) + node.radius > 29.0 or absf(node.at.z) + node.radius > 29.0)
	check(deepest <= terrain.mother_rock_top * 0.5 and out == 0, "the cave goes down to the mother rock (%.1f m), away from the edge" % deepest)
	# Une famille de chaque espèce, à sa place.
	for name: String in Species.names():
		var list: Array = Species.families(terrain, TestTerrain.SEED, name, int(Species.SPECIES[name].version))
		var home: Vector2 = list[0].home if list.size() == 1 else Vector2.INF
		var info: Dictionary = Species.SPECIES[name]
		var good: bool = home.is_finite() and TestTerrain.HOMES.has(name)
		if good:
			good = Species.fish_spot_ok(terrain, home) if Species.swims(info) else Species.home_ok(terrain, home, info)
		check(good, "%s: one family, at a good place %s" % [name, home])

func _open() -> void:
	world = load("res://scenes/world.tscn").instantiate()
	world.generation_options = TestTerrain.options()
	world.terrain_seed = TestTerrain.SEED
	world.world_name = "Monde de test"
	world.load_distance = 8
	world.far_distance = 40
	root.add_child(world)
	player = world.player
	player.set_physics_process(false)
	world.finish_terrain()
	for frame in range(20):
		await process_frame
	world.finish_terrain()
	check(world.terrain.has_method("test_family") and world.built_columns.size() == 64, "the whole world is built: 64 zones (%d)" % world.built_columns.size())
	check(not world._far_active() and world.far_tiles.is_empty(), "nothing drawn behind the edge")
	check(world.build_limit == 29 and world.build_height() == 12 and player.fly_ceiling == 30.0, "half as high")
	check(world.save_now() and world.save_folder.is_empty(), "nothing is saved")
	check(_inside(player.position), "arrival inside")
	var alive := {}
	for family in world.animals.families:
		alive[family.species] = true
	check(alive.size() == Species.names().size(), "every animal lives there (%d)" % alive.size())

func _inside(at: Vector3) -> bool:
	return absf(at.x) <= TestTerrain.WALLS + 0.001 and absf(at.z) <= TestTerrain.WALLS + 0.001

# Chaque matière visée dit son nom, même sans objet à prendre (neige, charbon, Roche-mère au fond de la grotte).
func _names() -> void:
	var seen := {}
	var spots := {}
	for index in range(TestTerrain.PATCHES.size()):
		var middle: Vector2 = TestTerrain.patch_corner(index) + Vector2.ONE * TestTerrain.PATCH_SIDE * 0.5
		spots[TestTerrain.PATCHES[index]] = Vector3(middle.x, world.terrain.height_at(middle.x, middle.y), middle.y)
	var lowest := Vector3.INF
	for zone: Vector3i in world.terrain._cave_zones:
		for node: Dictionary in world.terrain._cave_zones[zone]:
			if node.at.y < lowest.y:
				lowest = node.at
	spots[SmoothTerrain.MOTHER_ROCK] = lowest
	player.camera.rotation.x = -PI * 0.5
	for kind: int in spots:
		player.position = spots[kind] + Vector3.UP * 0.2
		await physics_frame
		await physics_frame
		seen[kind] = world.looked_text(player.get_target())
	player.camera.rotation.x = 0.0
	print("noms : ", seen)
	check(not seen.values().has(""), "every ground says its name")
	check(seen[SmoothTerrain.SNOW] == "Neige" and seen[SmoothTerrain.COAL] == "Charbon" and str(seen[SmoothTerrain.MOTHER_ROCK]).begins_with("Roche-mère"), "snow, coal and mother rock too")

# La grotte se parcourt à pied, sans sauter : jusqu'au fond, puis jusqu'à la sortie.
func _cave_walk() -> void:
	var terrain: RefCounted = world.terrain
	var path: Array = []
	for zone: Vector3i in terrain._cave_zones:
		for node: Dictionary in terrain._cave_zones[zone]:
			if not node.at in path:
				path.append(node.at)
	path.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y > b.y)
	var start: Vector3 = path[0]
	player.position = Vector3(start.x, terrain.height_at(start.x, start.z) + 0.5, start.z)
	# height_at donne le sol du dessus : dans la tranchée d'entrée, c'est bien le fond.
	player.velocity = Vector3.ZERO
	var down := await _follow(path)
	var deepest: float = player.position.y
	path.reverse()
	var up := await _follow(path)
	check(down == path.size() and deepest < -20.0, "the cave is walked down to the bottom (%d of %d steps, y %.1f m)" % [down, path.size(), deepest])
	check(up == path.size() and player.position.y > -2.5, "and back up (%d of %d steps, y %.1f m)" % [up, path.size(), player.position.y])

func _follow(path: Array) -> int:
	var reached := 0
	for spot: Vector3 in path:
		for frame in range(90):
			var way := Vector2(spot.x - player.position.x, spot.z - player.position.z)
			if way.length() < 0.8:
				reached += 1
				break
			player.rotation = Vector3(0.0, atan2(-way.x, -way.y), 0.0)
			# Un pas par image : même sur un PC chargé, le sol de la grotte est prêt avant le joueur.
			await process_frame
			await physics_frame
			player.step_movement(1.0 / 60.0, Vector2(0, -1), false)
	return reached

# Pousse le joueur vers un côté ou un coin, de toutes les façons ; toujours dedans, et du sol sous lui.
func _walls() -> void:
	var ways := [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]
	var worst := 0.0
	var lost := 0
	var reached := 0
	for way: Vector2 in ways:
		for manner in ["marche", "course", "saut", "vol", "vol haut"]:
			var from := way * 27.0
			var ground: float = world.terrain.height_at(from.x, from.y)
			player.flying = String(manner).begins_with("vol")
			player.position = Vector3(from.x, ground + (player.fly_ceiling - 0.5 if manner == "vol haut" else 1.5), from.y)
			player.velocity = Vector3.ZERO
			player.rotation = Vector3(0.0, atan2(-way.x, -way.y), 0.0)
			player.running = manner != "marche"
			# La vitesse la plus grande permise en Créatif.
			for speed in ["fly_forward", "fly_run_forward", "fly_up"]:
				player.set(speed, 60.0)
			for frame in range(75):
				await physics_frame
				if player.flying:
					player.step_flight(1.0 / 60.0, Vector2(0, -1), 1.0 if manner == "vol haut" else 0.0)
				else:
					player.step_movement(1.0 / 60.0, Vector2(0, -1), manner == "saut" and player.is_on_floor())
				worst = maxf(worst, maxf(absf(player.position.x), absf(player.position.z)))
				lost += int(player.position.y < world.terrain.height_at(player.position.x, player.position.z) - 1.0 or player.position.y > player.fly_ceiling + 0.001)
			var side := maxf(absf(player.position.x), absf(player.position.z))
			reached += int(side > 29.9)
			player.flying = false
	check(worst <= TestTerrain.WALLS + 0.001 and lost == 0, "nobody passes the wall, walking, running, jumping or flying, nor falls through (farthest %.3f m)" % worst)
	check(reached >= 30, "the wall itself is reached (%d of 40 tries)" % reached)
	# À la nage : l'étang a son bord bien avant le mur ; l'eau versée au bord, non : le même calcul que la nage.
	player.position = Vector3(29.5, 1.5, 0.0)
	player.rotation = Vector3(0.0, -PI * 0.5, 0.0)
	for frame in range(90):
		await physics_frame
		player.step_swim(1.0 / 60.0, Vector2(0, -1), 0.0, 2.0)
		worst = maxf(worst, maxf(absf(player.position.x), absf(player.position.z)))
	check(worst <= TestTerrain.WALLS + 0.001, "nor swimming")

# Creuser au pied du mur : jamais plus loin que la limite, jamais sous la Roche-mère.
func _digging() -> void:
	var allowed := 0
	for y in range(-50, 45):
		for side in range(59, 70):
			allowed += int(world._in_terrain_limits(Vector3i(side, y, 0)) or world._in_terrain_limits(Vector3i(0, y, -side)))
	check(allowed == 0, "no digging nor building past 29 m")
	check(not world._in_terrain_limits(Vector3i(0, -45, 0)) and world._in_terrain_limits(Vector3i(0, -44, 0)), "the mother rock closes the bottom")
	check(world._in_terrain_limits(Vector3i(0, 40, 0)) and not world._in_terrain_limits(Vector3i(0, 41, 0)), "building stops at 20 m")
	# Autour de l'arrivée, le sol qu'on voit porte partout (une bande de 25 cm ne portait rien).
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var holes := 0
	for x in range(-90, 91, 2):
		for z in range(-90, 91, 2):
			var top: float = world.terrain.height_at(x * 0.1 + 0.03, z * 0.1 + 0.03)
			holes += int(space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x * 0.1 + 0.03, top + 1.5, z * 0.1 + 0.03), Vector3(x * 0.1 + 0.03, top - 1.5, z * 0.1 + 0.03))).is_empty())
	check(holes == 0, "solid ground everywhere around the arrival (%d holes)" % holes)
	# Une rigole de l'étang jusqu'au bout du sol qu'on peut creuser : l'eau s'arrête au mur.
	var ditch := []
	for x in range(-58, -44):
		for z in range(36, 41):
			for y in range(-3, 3):
				world.terrain.set_density(Vector3i(x, y, z), SmoothTerrain.DUG)
				ditch.append(Vector3i(x, y, z))
	world._refresh_terrain(ditch)
	world.finish_terrain()
	world.flowing.terrain_changed(ditch)
	for step in range(250):
		world.flowing.step(Vector2(-27.0, 19.0))
	var wet := 0.0
	for column: Vector2i in world.flowing.depth:
		wet = maxf(wet, maxi(absi(column.x), absi(column.y)) * 0.5)
	check(wet >= 28.0 and wet <= TestTerrain.WALLS, "the pond flows down a ditch and stops at the wall (%.1f m)" % wet)
	var ground_body: Node = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(3.0, 3.0, 3.0), Vector3(3.0, -3.0, 3.0))).collider
	player.position = Vector3(29.0, 1.0, 3.0)
	check(not world._plant_spot({"position": Vector3(31.0, 0.0, 3.0), "normal": Vector3.UP, "collider": ground_body}, "planter"), "nothing can be planted behind the wall")
	# Un puits contre le mur, jusqu'au fond : on y tombe, on n'en sort pas par le côté.
	var dug := []
	for x in range(53, 59):
		for z in range(-4, 5):
			for y in range(-44, 4):
				var point := Vector3i(x, y, z)
				world.terrain.set_density(point, SmoothTerrain.DUG)
				dug.append(point)
	world._refresh_terrain(dug)
	world.finish_terrain()
	await physics_frame
	player.position = Vector3(28.0, 1.0, 0.0)
	player.velocity = Vector3.ZERO
	var worst := 0.0
	var bottom := 0.0
	for frame in range(600):
		await physics_frame
		# D'abord tomber au fond, puis pousser contre le côté en sautant.
		player.step_movement(1.0 / 60.0, Vector2.ZERO if frame < 300 else Vector2(0, -1), frame > 300 and frame % 20 == 0)
		worst = maxf(worst, absf(player.position.x))
		bottom = minf(bottom, player.position.y)
	check(worst <= TestTerrain.WALLS + 0.001 and bottom < -21.0 and bottom > -23.0, "a shaft dug along the wall: down to the mother rock, no way out (x %.1f m, y %.1f m)" % [worst, bottom])

func _things() -> void:
	# Lancés et posés.
	var spot: int = world.ground.drop({"objet": "silex", "poids": 100}, Vector3(29.0, 2.0, 5.0), Vector3(40.0, 0.0, 5.0), world._rest_height, 0.0)
	check(spot >= 0 and _inside(world.ground.entries[spot].position), "a thing put past the wall stays inside")
	var spear: Node3D = load("res://scripts/items/thrown_spear.gd").new()
	world.add_child(spear)
	spear.walls = world.terrain.walls
	spear.launch({"objet": "epieu", "longueur": 1.6, "epaisseur": 3.0}, Vector3(25.0, 6.0, 5.0), Vector3(40.0, 4.0, 0.0), [])
	var worst := 0.0
	for frame in range(200):
		await physics_frame
		if not is_instance_valid(spear) or spear.done:
			break
		worst = maxf(worst, absf(spear.tip.x))
	check(worst > 29.0 and worst <= TestTerrain.WALLS + 0.001, "a thrown spear falls at the foot of the wall (%.2f m)" % worst)
	var ball: Node3D = world._launch_ball({"objet": "balle_fibres"}, Vector3(25.0, 6.0, -27.0), Vector3(25.0, 3.0, -25.0))
	worst = 0.0
	for frame in range(400):
		await physics_frame
		if not is_instance_valid(ball) or ball.done:
			break
		worst = maxf(worst, maxf(absf(ball.at.x), absf(ball.at.z)))
	check(worst > 29.0 and worst <= TestTerrain.WALLS + 0.001, "a thrown ball bounces off the wall (%.2f m)" % worst)
	# Les animaux, poussés dehors, reviennent.
	var pushed := 0
	var outside := 0
	player.position = Vector3(20.0, 6.0, 15.0)
	for frame in range(120):
		await process_frame
	for family in world.animals.near:
		for animal in family.members:
			if family.swims:
				continue
			animal.position.x = 45.0
			pushed += 1
	for frame in range(90):
		await process_frame
	for family in world.animals.near:
		for animal in family.members:
			outside += int(not _inside(animal.position))
	check(pushed > 0 and outside == 0, "animals stay inside too (%d pushed out, %d still out)" % [pushed, outside])
	# 0.1.2.2 (#427) : contre le mur, un animal peut le longer et revenir (avant : tous ces chemins étaient refusés, il restait
	# bloqué), jamais aller plus loin.
	var walker: Dictionary = Species.SPECIES.renard
	var by_wall := Vector3(-28.0, world.animals._floor(-28.0, 6.0), 6.0)
	check(world.animals._path_ok(by_wall, Vector2(-28.0, 9.0), walker) and world.animals._path_ok(by_wall, Vector2(-25.0, 7.0), walker) and not world.animals._path_ok(by_wall, Vector2(-29.0, 6.0), walker), "an animal pushed against the wall can walk along it and back")

# Les arbres : abattus, coupés à mi-hauteur, ébranchés, puis recoupés au sol : rien ne traverse le mur (les vrais points
# des modèles, couronne et feuilles), d'où que le joueur regarde ; et tout reste posé, coupable et ramassable.
func _falling() -> void:
	var standing := [0.0, 0, 0]
	for tree: Node3D in _whole_trees():
		world._leave_series(tree)
		_measure(tree, standing)
	check(standing[1] == 20 and standing[2] == 0, "standing trees keep their leaves inside the wall (%d trees, farthest %.2f m)" % [standing[1], standing[0]])
	var kept := 0
	var free_way := 0
	var turned := 0
	var walls: float = world.terrain.walls
	for tree: Node3D in _whole_trees():
		var out := Vector3(signf(tree.global_position.x), 0.0, signf(tree.global_position.z)).normalized()
		turned += int(world._fall_inside(tree, out) != out)
		# Sans mur (un monde normal) : la direction demandée, telle quelle ; avec lui, quand il y a la place, aussi.
		world.terrain.walls = INF
		free_way += int(world._fall_inside(tree, out) == out)
		world.terrain.walls = walls
		if _far(tree.global_position) < 18.0:
			kept += int(world._fall_inside(tree, -out) == -out)
	check(free_way == 20 and turned >= 10 and kept >= 4, "a tree turns away from the wall only when it has to (%d turned outwards, %d left alone), never in a normal world" % [turned, kept])
	# Entiers, le joueur tout autour ; puis, une fois sur trois, recoupés au milieu.
	var felled := [0.0, 0, 0]
	var halves := [0.0, 0, 0]
	for side in range(12):
		for tree: Node3D in _whole_trees():
			# (le pas de 29° passe aussi par des côtés presque parallèles au mur)
			player.position = tree.global_position + Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(side * 29.0)) * 3.0
			world.fell_tree(tree)
		await _landed(2.4)
		for tree: Node3D in _whole_trees():
			_measure(tree, felled)
			if side % 3 == 0:
				var main: Array = _main(tree)
				world.cut_wood(tree, main[0], lerpf(float(main[1]), float(main[2]), 0.4), tree.global_position)
		if side % 3 == 0:
			await _landed(0.3)
			for half: Node3D in _whole_trees() + _parts():
				_measure(half, halves)
		await _new_trees()
	check(felled[1] == 240 and felled[2] == 0, "no felled tree crosses the wall, crown included (%d falls, farthest %.2f m, %d out)" % [felled[1], felled[0], felled[2]])
	check(halves[1] > 100 and halves[2] == 0, "nor its halves once cut in two (%d, farthest %.2f m, %d out)" % [halves[1], halves[0], halves[2]])
	# Le haut d'un tronc, une tige de noisetier.
	var tops := [0.0, 0, 0]
	for side in range(4):
		for tree: Node3D in _whole_trees():
			player.position = tree.global_position + Vector3.FORWARD.rotated(Vector3.UP, side * TAU / 4.0 + 0.3) * 3.0
			var pieces := _pieces(tree)
			for number in range(pieces.size()):
				if pieces[number].root and pieces[number].tip.y > 0.5:
					world.cut_wood(tree, number, pieces[number].length * 0.35, tree.global_position)
					break
		await _landed(2.4)
		for part: Node3D in _parts():
			_measure(part, tops)
		await _new_trees()
	check(tops[1] >= 60 and tops[2] == 0, "nor the top of a tree cut standing (%d falls, farthest %.2f m, %d out)" % [tops[1], tops[0], tops[2]])
	# Les branches qui vont le plus loin dehors, le joueur dessous ; puis recoupées au milieu, puis défaites en bois.
	var branches := [0.0, 0, 0]
	var pieces_left := [0.0, 0, 0]
	var floating := 0
	var across := 0
	var wood := 0
	var wood_out := 0
	for rank in range(4):
		# Sans le mur d'abord : quelques branches se posent d'elles-mêmes en travers du tronc ; le mur n'en ajoute aucune.
		world.terrain.walls = INF
		await _cut_outer(rank)
		var usual := _parts().filter(_on_trunk).map(func(part: Node3D) -> String: return str(part.get_meta("id")))
		await _new_trees()
		world.terrain.walls = walls
		await _cut_outer(rank)
		for part: Node3D in _parts():
			_measure(part, branches)
			var box: AABB = world._world_box(part)
			floating += int(box.position.y > world.terrain.height_at(box.get_center().x, box.get_center().z) + 0.2)
			across += int(_on_trunk(part) and not str(part.get_meta("id")) in usual)
			var main: Array = _main(part)
			world.cut_wood(part, main[0], (float(main[1]) + float(main[2])) * 0.5, part.global_position)
		await _landed(0.3)
		for part: Node3D in _parts():
			_measure(part, pieces_left)
			world._part_to_wood(part, int(part.get_meta("part")))
		await _landed(0.6)
		for entry: Dictionary in world.ground.entries:
			if world.ground._kind(entry.item) == "bois":
				wood += 1
				wood_out += int(not _inside(entry.position))
		await _new_trees()
	check(branches[1] >= 70 and branches[2] == 0, "nor a cut branch (%d branches, farthest %.2f m, %d out)" % [branches[1], branches[0], branches[2]])
	check(floating == 0 and across == 0, "each lies on the ground, and the wall pushes none across the trunk (%d in the air, %d across it)" % [floating, across])
	check(pieces_left[1] > 0 and pieces_left[2] == 0 and wood > 100 and wood_out == 0, "cut again and turned into wood, all of it inside (%d pieces, farthest %.2f m; %d pieces of wood, %d out)" % [pieces_left[1], pieces_left[0], wood, wood_out])

# Coupe, sur chaque arbre, sa branche la plus à l'extérieur (rank : la suivante…), et attend qu'elles soient posées.
func _cut_outer(rank: int) -> void:
	for tree: Node3D in _whole_trees():
		var number := _outer_branch(tree, rank)
		if number < 0:
			continue
		var piece: Dictionary = _pieces(tree)[number]
		var place: Transform3D = world._model_of(tree)
		var middle: Vector3 = place * ((piece.start + piece.tip) * 0.5 as Vector3)
		player.position = Vector3(middle.x, 0.5, middle.z).move_toward(Vector3.ZERO, 0.4)
		world.cut_wood(tree, number, 0.1, place * (piece.start as Vector3))
	await _landed(1.8)

func _far(at: Vector3) -> float:
	return maxf(absf(at.x), absf(at.z))

# Les arbres du monde (souches et arbres couchés compris), puis les morceaux coupés.
func _whole_trees() -> Array:
	return get_nodes_in_group("trees").filter(func(node: Node) -> bool: return node.has_meta("kind") and int(node.get_meta("part", 0)) == 0 and not node.is_queued_for_deletion())

func _parts() -> Array:
	return get_nodes_in_group("trees").filter(func(node: Node) -> bool: return node.has_meta("kind") and int(node.get_meta("part", 0)) != 0 and not node.is_queued_for_deletion())

func _pieces(tree: Node3D) -> Array:
	return TreeParts.skeleton(int(tree.get_meta("kind")), int(tree.get_meta("size")), int(tree.get_meta("form", 0))).pieces

func _main(part: Node3D) -> Array:
	return TreeParts.main_span(int(part.get_meta("kind")), int(part.get_meta("size")), int(part.get_meta("form", 0)), world._cuts_of(part), int(part.get_meta("part", 0)))

# La branche dont le bout est le plus loin du milieu du monde (rank : la suivante…) ; -1 s'il n'y en a plus.
func _outer_branch(tree: Node3D, rank: int) -> int:
	var pieces := _pieces(tree)
	var place: Transform3D = world._model_of(tree)
	var found := []
	for number in range(pieces.size()):
		if not pieces[number].root:
			found.append([_far(place * (pieces[number].tip as Vector3)), number])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return found[rank][1] if rank < found.size() else -1

# Note un arbre ou un morceau couché : [le point le plus loin, combien, combien dehors].
func _measure(node: Node3D, total: Array) -> void:
	var worst := 0.0
	for name in ["Detail", "Loin", "Coupe"]:
		var shown: MeshInstance3D = node.get_node_or_null("Modele/" + name)
		if shown == null or shown.mesh == null or not shown.visible:
			continue
		for surface in range(shown.mesh.get_surface_count()):
			for point in shown.global_transform * (MeshArrays.of(shown.mesh, surface)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				worst = maxf(worst, _far(point))
	total[0] = maxf(total[0], worst)
	total[1] += 1
	total[2] += int(worst > TestTerrain.WALLS or worst == 0.0)

# La pièce principale d'une branche couchée passe-t-elle à travers le tronc debout de son arbre ?
func _on_trunk(part: Node3D) -> bool:
	var main := _main(part)
	var piece: Dictionary = _pieces(part)[main[0]]
	var place: Transform3D = world._model_of(part)
	var a: Vector3 = place * (piece.start + piece.direction * float(main[1]))
	var b: Vector3 = place * (piece.start + piece.direction * float(main[2]))
	for tree: Node3D in _whole_trees():
		if tree.get_meta("id") == part.get_meta("id"):
			var foot := Vector2(tree.global_position.x, tree.global_position.z)
			return Geometry2D.get_closest_point_to_segment(foot, Vector2(a.x, a.z), Vector2(b.x, b.z)).distance_to(foot) < world._tree_lift(tree)
	return false

func _landed(seconds: float) -> void:
	await create_timer(seconds).timeout
	await process_frame
	await process_frame

# Les mêmes arbres, de nouveau debout.
func _new_trees() -> void:
	world.fallen_trees.clear()
	world.tree_cuts.clear()
	world.cut_trees.clear()
	while not world.ground.entries.is_empty():
		world.ground.remove(world.ground.entries.size() - 1)
	for column in world.built_columns:
		world._show_column_objects(column)
	await process_frame

# Depuis l'accueil : entrer, tout changer, ressortir, revenir : rien d'écrit, rien de gardé, la liste des mondes intacte.
func _entry() -> void:
	var list_path := "res://.godot/essais/tests/barriere/catalog-monde-test.json"
	var catalog: RefCounted = load("res://scripts/world/world_catalog.gd").new(list_path)
	var mine: Dictionary = catalog.create_world("Mon monde")
	var before := FileAccess.get_file_as_string(list_path)
	var user_files := _files("user://")
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = load("res://scripts/menus/user_settings.gd").new("res://.godot/essais/tests/barriere/test-default-settings.json")
	app.catalog = catalog
	root.add_child(app)
	current_scene = app
	await process_frame
	for visit in range(2):
		app.open_test_world()
		check(app.page == "loading" and app.in_test_world() and catalog.worlds.size() == 1, "visit %d: loading, not in the list" % visit)
		app.finish_loading()
		await process_frame
		var tested: Node3D = app.active_world
		check(is_instance_valid(tested) and tested.is_test_world() and app.page == "playing" and tested.game_mode == "creative", "visit %d: playing in the test world, Créatif" % visit)
		if not is_instance_valid(tested):
			break
		check(tested.terrain.changes.is_empty() and tested.terrain.density(Vector3i(6, -2, 6)) > 0.0, "visit %d: brand new" % visit)
		tested.terrain.set_density(Vector3i(6, -2, 6), SmoothTerrain.DUG)
		tested._refresh_terrain([Vector3i(6, -2, 6)])
		app.pause_game()
		check(app.pause_leave_button.text == "Retour à l'accueil" and app.pause_leave_button.visible and not app.pause_saves.save_button.is_visible_in_tree() and not app.pause_saves.leave_button.is_visible_in_tree(), "visit %d: the pause menu says where it leads" % visit)
		app.open_world_info()
		check(app.info_text.text.contains("mur invisible"), "visit %d: its own information" % visit)
		app.set_world_game_mode("survival")
		check(tested.game_mode == "survival", "visit %d: its settings can be changed" % visit)
		app.return_to_worlds()
		await process_frame
		await process_frame
		check(app.page == "home" and app.catalog == catalog and not app.in_test_world(), "visit %d: back home, the player's list is back" % visit)
	check(FileAccess.get_file_as_string(list_path) == before and catalog.find_world(mine.id).name == "Mon monde", "the list of worlds is untouched")
	var written := _files("user://").filter(func(path: String) -> bool: return not path in user_files and not path.contains("logs"))
	check(written.is_empty(), "nothing written in the player's folder %s" % str(written))
	app.free()
	catalog.delete_world(mine.id)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(list_path))
	load("res://scripts/world/world_store.gd").delete_folder(catalog.worlds_root)

func _files(folder: String) -> Array:
	var result: Array = []
	for name in DirAccess.get_files_at(folder):
		result.append(folder.path_join(name))
	for name in DirAccess.get_directories_at(folder):
		result.append_array(_files(folder.path_join(name)))
	return result
