extends "res://tests/pinceau_passage_test.gd"
# 0.1.4 (#515, demande de l'utilisateur) : Survie, inventaire plein : tout ce qu'on récupère et qui ne rentre plus va derrière le joueur, en tas à ramasser ; rien
# n'est perdu, même dans un passage ou sans place derrière ; rien ne bouche ni ne bloque. Les tas s'enregistrent pour que la 0.1.3.11 (une poignée par objet,
# 3000 objets gardés, 3600 lus) les lise, et se ramassent en plusieurs fois sans rien perdre ni doubler.
# 0.1.4.1 (#527, choix de l'utilisateur) : la matière creusée n'est plus en tas : elle redevient du terrain (terrain_derriere_test.gd) ; les objets, comme avant.
const Essais = preload("res://tools/essais.gd")
const GroundItems = preload("res://scripts/items/ground_items.gd")
const Fibers = preload("res://scripts/items/fibers.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const Trees = preload("res://scripts/nature/trees.gd")
var parts := 0
var folder := ""

func _run() -> void:
	folder = Essais.du_test("inventaire_plein")
	await _heaps()
	await _saved()
	await _open()
	await _by_hand_in_the_open()
	await _stone_and_pieces()
	await _harvests()
	await _tight()
	await _passage()
	await _again_and_again()
	await _fire()
	check(parts == 10, "every part ran to its end (%d)" % parts)
	print("RESULT: %d full inventory checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

# --- Les tas seuls ---

func items() -> GroundItems:
	var ground := GroundItems.new()
	root.add_child(ground)
	return ground

# {objet : combien, tas compris}
func totals(entries: Array) -> Dictionary:
	var counts := {}
	for entry: Dictionary in entries:
		counts[entry.item.objet] = int(counts.get(entry.item.objet, 0)) + GroundItems.heap_count(entry.item)
	return counts

func _heaps() -> void:
	var ground := items()
	var up := Vector3.UP
	var first := ground.drop_heap("terre", 5, up, Vector3.ZERO)
	ground.drop_heap("terre", 7, up, Vector3(0.8, 0.0, 0.0))
	check(first == 0 and ground.entries.size() == 1 and ground.heap_count(ground.entries[0].item) == 12 and ground.bodies.size() == 1, "earth near earth: one heap of 12, one object")
	ground.drop_heap("sable", 3, up, Vector3(0.1, 0.0, 0.0))
	ground.drop_heap("terre", 4, up, Vector3(3.0, 0.0, 0.0))
	ground.drop_heap("terre", 1, up, Vector3(0.0, 2.0, 0.0))
	check(ground.entries.size() == 4 and totals(ground.entries) == {"terre": 17, "sable": 3}, "another matter, too far or on another level: its own heap")
	check(ground.drop_heap("branche", 2, up, Vector3.ZERO) == -1 and ground.drop_heap("terre", 0, up, Vector3.ZERO) == -1, "an object never becomes a heap")
	var wide: Array = [1, 2, 8, 64, 256, 100000].map(func(count: int) -> float: return GroundItems.size_of({"objet": "terre", "tas": count}))
	check(wide[0] == GroundItems.HANDFUL_SIZE and range(1, wide.size()).all(func(at: int) -> bool: return wide[at] >= wide[at - 1]) and wide[-1] == GroundItems.HEAP_SIZE, "the more handfuls, the bigger, up to %.2f m (%s)" % [GroundItems.HEAP_SIZE, wide])
	await frames(30)
	check(ground.entries.all(func(entry: Dictionary) -> bool: return not entry.has("hidden")) and ground._drawn.has("tas/terre") and ground._drawn["tas/terre"].multimesh.instance_count == 2 and ground.bodies.all(func(body: Node) -> bool: return body.collision_layer == 2), "drawn together, one drawing per matter; nothing that stops the player")
	var corners: PackedVector3Array = GroundItems.heap_mesh().get_faces()
	var outside := 0
	for at in range(0, corners.size(), 3):
		var middle := (corners[at] + corners[at + 1] + corners[at + 2]) / 3.0
		outside += 1 if Plane(corners[at], corners[at + 1], corners[at + 2]).normal.dot(middle - Vector3(0.0, 0.05, 0.0)) > 0.0 else 0
	check(corners.size() > 200 and outside * 3 == corners.size(), "a heap is seen from outside: its %d sides look outwards" % outside)
	for index in 3000:
		ground.drop({"objet": "branche", "longueur": 0.5}, Vector3(index % 60, 0.0, index / 60 + 10.0), Vector3(index % 60, 0.0, index / 60 + 10.0), func(_at: Vector3) -> float: return 0.0, 0.0)
	check(ground.entries.size() == GroundItems.MAX_ITEMS and totals(ground.entries).get("terre", 0) == 16 and totals(ground.entries).get("sable", 0) == 3, "3000 objects thrown afterwards: ordinary ones (a single handful too) go first, never a heap (%d objects)" % ground.entries.size())
	ground.free()
	parts += 1

func again(ground: GroundItems) -> GroundItems:
	var lists: Array = JSON.parse_string(JSON.stringify(ground.saved_lists()))
	var other := items()
	other.from_array(lists[0], lists[1])
	return other

func _saved() -> void:
	var ground := items()
	ground.drop_heap("terre", 12, Vector3.ZERO, Vector3(1.2345678, 7.7654321, -3.3333333))
	ground.drop_heap("pierre", 1, Vector3.ZERO, Vector3(-4.1, 2.0, 0.7))
	var lists: Array = ground.saved_lists()
	check(lists[0].size() == 13 and lists[1].is_empty() and lists[0].all(func(saved: Dictionary) -> bool: return saved.objet.keys() == ["objet"]), "a heap of 12 is saved as 12 ordinary handfuls: 0.1.3.11 picks each of them up")
	var other := again(ground)
	check(other.entries.size() == 2 and totals(other.entries) == {"terre": 12, "pierre": 1} and other.entries[0].position == ground.entries[0].position, "read again: one heap of 12, at the same place")
	other.free()
	ground.free()
	# Des objets à la même place, avec leur usure ou leur contenu, et un vieux monde : jamais mélangés, le même total.
	ground = items()
	var here := [1.5, 2.0, 3.5]
	var old := [{"objet": {"objet": "hache_pierre", "usure": 40, "forme": 1, "rotation": 0.0}, "position": here}, {"objet": {"objet": "hache_pierre", "usure": 3, "forme": 1, "rotation": 0.0}, "position": here},
		{"objet": {"objet": "sac_filet", "sac_id": 1, "forme": 1, "rotation": 0.0}, "position": here}, {"objet": {"objet": "sac_filet", "sac_id": 2, "forme": 1, "rotation": 0.0}, "position": here},
		{"objet": {"objet": "eclat_pierre", "poids": 125.0, "forme": 2, "rotation": 1.0}, "position": here}, {"objet": {"objet": "eclat_pierre", "poids": 125.0, "forme": 2, "rotation": 1.0}, "position": here},
		{"objet": {"objet": "terre"}, "position": here}, {"objet": {"objet": "terre"}, "position": here}, {"objet": {"objet": "sable"}, "position": here}, {"objet": {"objet": "terre"}, "position": [1.5, 2.0, 3.6]}]
	ground.from_array(JSON.parse_string(JSON.stringify(old)))
	var kept := ground.entries.filter(func(entry: Dictionary) -> bool: return not GroundItems.is_matter(entry.item)).map(func(entry: Dictionary) -> Dictionary: return entry.item)
	check(kept.size() == 6 and int(kept[0].usure) == 40 and int(kept[1].usure) == 3 and int(kept[2].sac_id) == 1 and int(kept[3].sac_id) == 2, "objects at the very same place stay apart, with their wear and contents")
	check(ground.entries.size() == 9 and totals(ground.entries).terre == 3 and totals(ground.entries).sable == 1 and ground.to_array().size() == old.size(), "an old world: only handfuls of the same matter at the very same place join; as many written as read")
	ground.free()
	# Les limites de la 0.1.3.11 : 3000 objets gardés, 3600 lus.
	for others in [0, 500, 2300, 2950]:
		ground = items()
		for index in others:
			ground.entries.append({"item": {"objet": "branche", "longueur": 0.5, "forme": 1, "rotation": 0.0}, "position": Vector3(index, 0.0, 0.0)})
			ground._add_body(index)
		for heap in 5:
			ground.drop_heap("terre", 10000 + heap, Vector3.ZERO, Vector3(heap * 5.0, 0.0, 50.0))
		lists = ground.saved_lists()
		other = again(ground)
		var spelled: int = lists[0].filter(func(saved: Dictionary) -> bool: return saved.objet.objet == "terre").size()
		check(lists[0].size() <= maxi(GroundItems.LISTED_MOST, others + 5) and spelled >= 5 and spelled <= GroundItems.SPELLED_MOST + 5 and totals(other.entries) == totals(ground.entries) and other.entries.size() == ground.entries.size(), "%d objects and 50010 handfuls in 5 heaps: %d written one by one, %d apart, %d objects in all, %.0f KB; read again, the same" % [others, spelled, 50010 - spelled, lists[0].size(), JSON.stringify(lists).length() / 1024.0])
		# Une version d'avant en a ramassé, et a gardé l'autre liste sans la lire : ce qui reste est encore là.
		if others == 500:
			var left: Array = lists[0].filter(func(saved: Dictionary) -> bool: return saved.objet.objet != "terre" or saved.position[0] > 1.0)
			var third := items()
			third.from_array(left, lists[1])
			check(totals(third.entries).terre == 50010 - (lists[0].size() - left.size()), "an older version picked up %d of them: only those are gone" % (lists[0].size() - left.size()))
			third.free()
		other.free()
		ground.free()
	ground = items()
	ground.from_array(null, [null, 3, {"objet": "terre"}, {"objet": "terre", "nombre": -4, "position": here}, {"objet": "branche", "nombre": 4, "position": here}, {"objet": "terre", "nombre": 4, "position": [1, 2]}, {"objet": "terre", "nombre": 4, "position": ["a", 2, 3]}, {"objet": "terre", "nombre": 6.0, "position": here}])
	check(ground.entries.size() == 1 and totals(ground.entries) == {"terre": 6}, "a damaged list: only what can be read")
	ground.free()
	await frames(2)
	parts += 1

# --- Dans un monde ---

func _open() -> void:
	world = load("res://scenes/world.tscn").instantiate()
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
	parts += 1

# Mains, poches et sacs : plus rien n'entre.
func fill(tool := "") -> void:
	for index in Inventory.BAR_SIZE:
		world.inventory._store().bar[index] = {"objet": "caillou_calcaire", "pile": [{"taille": 5, "forme": 1, "rotation": 0.0}]}
	world.inventory.select(Inventory.HANDS[0])
	if not tool.is_empty():
		world.inventory._store().bar[Inventory.HANDS[0]] = Inventory.single(Inventory.catalog_item(tool))
	world.apply_held()

func clear_ground() -> void:
	for index in range(world.ground.entries.size() - 1, -1, -1):
		if not world.ground.entries[index].item.has("graine"):
			world.ground.remove(index)

func on_ground() -> Array:
	return world.ground.entries.filter(func(entry: Dictionary) -> bool: return not entry.item.has("graine"))

# Posé sur le sol réel, derrière (ou à côté), à portée de main, jamais dans le sol ni la roche ; « near » : aussi à ses pieds.
func well_placed(entry: Dictionary, near := false) -> bool:
	var away: Vector3 = entry.position - player.global_position
	var flat := Vector3(away.x, 0.0, away.z)
	var floor_y: float = world._rest_height(entry.position)
	return flat.length() < 1.6 and absf(away.y) < 1.0 and flat.dot(player.global_transform.basis.z) > (-0.35 if near else -0.05) and absf(entry.position.y - floor_y) < 0.35 and free_above(entry.position)

# Jeté devant soi, là où rien ne gêne.
func in_front(entry: Dictionary) -> bool:
	player.rotation.y += PI
	var well := well_placed(entry)
	player.rotation.y -= PI
	return well

# Rien au-dessus sur 40 cm : ni enfoncé dans le sol, ni dans la roche.
func free_above(at: Vector3) -> bool:
	return world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.4, at + Vector3.UP * 0.02, 1)).is_empty()

func placed_well(near := false) -> bool:
	return not on_ground().is_empty() and on_ground().all(well_placed.bind(near))

func places() -> Array:
	return on_ground().map(func(entry: Dictionary) -> Array: return [entry.item.objet, GroundItems.heap_count(entry.item), (entry.position - player.global_position).snapped(Vector3.ONE * 0.01)])

func look_down(ahead := 1.4) -> Dictionary:
	player.camera.position = Vector3(0.0, 1.6, 0.0)
	player.camera.rotation = Vector3(-atan2(1.6, ahead), 0.0, 0.0)
	await frames(3)
	var hit: Dictionary = player.get_target()
	if not hit.is_empty() and not world.aimed_grass(hit).is_empty():
		world._set_grass(hit.position, false)
		await frames(2)
		hit = player.get_target()
	return hit

func gather() -> bool:
	world.step_gather(0.1, false)
	for index in 4000:
		if world.step_gather(0.1, true):
			world.step_gather(0.1, false)
			return true
	return false

# Les sous-cellules posées dans le terrain.
func raised() -> int:
	return world.terrain.changes.values().filter(func(value: float) -> bool: return value > 0.0).size()

func _by_hand_in_the_open() -> void:
	await start_at(player.global_position)
	# Déjà cochés dans le carnet : son message passe avant.
	for id in ["recuperer", "recolter", "ramasser", "ecorce"]:
		world.notebook.mark(id)
	for size in [0, 1]:
		player.brush_size = size
		player.rotation.y = 0.0
		clear_ground()
		fill()
		var hit: Dictionary = await look_down()
		var points: Array = world.gather_points(hit, world.dig_center(hit))
		var added := raised()
		world.notice = ""
		var done := gather()
		check(done and points.size() == size + 1 and points.all(func(point: Vector3i) -> bool: return world.terrain.density(point) <= 0.0), "full, gathering %d sub-cells: they all leave the ground" % points.size())
		check(on_ground().is_empty() and raised() == added + points.size(), "%d sub-cells are ground again, no heap: %s" % [points.size(), places()])
		check(world.notice == world.FULL_TEXT, "said in one line")
		world.settle_all()
		await start_at(player.global_position + Vector3(4.0, 0.0, 0.0))
	player.brush_size = 0
	# Un trou de 3 m derrière soi : pas au fond, sur le côté.
	clear_ground()
	await start_at(player.global_position + Vector3(4.0, 0.0, 0.0))
	var feet := SmoothTerrain.point_of(player.global_position)
	var pit := {}
	for x in range(-2, 3):
		for z in range(1, 6):
			for y in range(-6, 3):
				pit[feet + Vector3i(x, y, z)] = [SmoothTerrain.DUG, -1]
	world._apply_terrain(pit)
	await frames(6)
	check(world.put_behind({"objet": "terre", "nombre": 9}, 0, player.camera.global_position) == 9 and well_placed(on_ground()[-1], true), "a hole of 3 m just behind: the heap stays within reach %s" % [places()])
	parts += 1

func _stone_and_pieces() -> void:
	player.rotation.y = 0.0
	await start_at(player.global_position + Vector3(5.0, 0.0, 0.0))
	clear_ground()
	fill("pioche_pierre")
	var at: Vector3 = player.global_position + Vector3(0.0, 0.5, -1.2)
	var added := raised()
	for index in 6:
		world.stone_harvest(SmoothTerrain.STONE, 8, at)
	world.stone_harvest(SmoothTerrain.DARK_STONE, 30, at)
	var found := totals(on_ground())
	check(raised() - added + int(found.get("pierre", 0)) + int(found.get("pierre_sombre", 0)) == 78 and raised() - added > 60 and not found.has("eclat_pierre"), "78 sub-cells of two stones: %d are rock again, the rest in heaps, no shards (%s)" % [raised() - added, found])
	await start_at(player.global_position + Vector3(8.0, 0.0, 0.0))
	at = player.global_position + Vector3(0.0, 0.5, -1.2)
	clear_ground()
	added = raised()
	world.stone_harvest(SmoothTerrain.COAL, 3, at)
	check(on_ground().is_empty() and raised() == added + 3, "coal: 3 sub-cells of coal behind (not 6 pieces)")
	clear_ground()
	world.drop_pebbles(0, [2, 3], at)
	world.drop_pieces("eclat_silex", 3, 125.0, at)
	check(totals(on_ground()) == {"caillou": 2, "eclat_silex": 3} and placed_well(), "pebbles and shards from a rock: behind %s" % [places()])
	clear_ground()
	world.leave_pieces("eclat_pierre", 4, 125.0, at)
	check(totals(on_ground()) == {"eclat_pierre": 4} and placed_well(), "« Jeter »: behind too")
	# Il reste un peu de place : d'abord elle, le reste derrière ; la même pierre en main.
	clear_ground()
	fill()
	world.inventory._store().bar[Inventory.HANDS[1]] = {}
	world.inventory._store().bar[Inventory.HANDS[0]] = {"objet": "pierre", "nombre": 1}
	added = raised()
	world.stone_harvest(SmoothTerrain.STONE, 40, at)
	var held := 0
	for index: int in Inventory.HANDS:
		held += Inventory.count(world.inventory.item("bar", index)) if world.inventory.item("bar", index).get("objet", "") == "pierre" else 0
	var behind: int = raised() - added + int(totals(on_ground()).get("pierre", 0))
	check(held > 1 and held + behind == 41, "some room left: %d in the hand, %d behind, none lost" % [held, behind])
	parts += 1

func _harvests() -> void:
	clear_ground()
	fill()
	var plants := []
	for radius in 14:
		for x in range(-radius, radius + 1):
			for z in range(-radius, radius + 1):
				if maxi(absi(x), absi(z)) == radius and plants.size() < 3:
					for plant: Dictionary in world.terrain.plants_in_zone(Vector2i(x, z)):
						if int(plant.plante) < Fibers.PLANT_ITEMS.size():
							plants.append([plant, Vector2i(x, z)])
	check(plants.size() > 2, "set up: plants with fibres (%d)" % plants.size())
	if plants.size() > 2:
		var plant: Dictionary = plants[0][0]
		# Une motte de gazon, là où il y a de l'herbe.
		await start_at(Vector3(plant.x - 1.5, 0.0, plant.z))
		world.update_zones(world.player_coordinates(), true)
		world.finish_terrain()
		await start_at(Vector3(plant.x - 1.5, 0.0, plant.z))
		var lawn := {}
		for turn in 24:
			player.rotation.y = turn * TAU / 24.0
			player.camera.position = Vector3(0.0, 1.6, 0.0)
			player.camera.rotation = Vector3(-0.9 - 0.1 * (turn % 3), 0.0, 0.0)
			await frames(2)
			lawn = player.get_target()
			if not world.aimed_grass(lawn).is_empty():
				break
		check(not world.aimed_grass(lawn).is_empty() and gather() and totals(on_ground()) == {"gazon": 1} and placed_well() and world.aimed_grass(lawn).is_empty(), "a piece of turf: behind too %s" % [places()])
		clear_ground()
		var item: String = Fibers.PLANT_ITEMS[int(plant.plante)]
		world.notice = ""
		world.harvest({"kind": "plante", "plant": plant, "id": Fibers.plant_id(plant), "column": plants[0][1], "key": "x"})
		check(totals(on_ground()) == {item: Fibers.fiber_count(plant)} and placed_well() and world.notice == world.FULL_TEXT, "fibres: all behind, one by one %s" % [places()])
		clear_ground()
		world.pull_plant({"kind": "plante", "plant": plants[1][0], "id": Fibers.plant_id(plants[1][0]), "column": plants[1][1]}, true)
		check(on_ground().size() == 1 and placed_well(), "a whole plant: behind %s" % [places()])
		clear_ground()
		var far: Dictionary = plants[2][0]
		world.pull_plant({"kind": "plante", "plant": far, "id": Fibers.plant_id(far), "column": plants[2][1]}, false)
		check(on_ground().size() == 1 and Vector2(on_ground()[0].position.x - far.x, on_ground()[0].position.z - far.z).length() < 0.2, "« Arracher »: it stays where it grew, as before")
	clear_ground()
	world.pull_grass(player.global_position + Vector3(0.0, 0.0, -1.0), true)
	check(totals(on_ground()) == {Fibers.GRASS_ITEM: 1} and placed_well(), "pulled grass: behind")
	clear_ground()
	fill("hache_pierre")
	for index in 200:
		if world._step_pine_bark(0.2, {}):
			break
	check(totals(on_ground()) == {"ecorce_pin": 1} and placed_well(), "pine bark: behind %s" % [places()])
	# Une pomme cueillie : elle quitte l'arbre.
	clear_ground()
	fill()
	var tree: Node3D = Trees.tree_body(Trees.APPLE, 3)
	tree.set_meta("id", "pommier-essai")
	world.add_child(tree)
	tree.global_position = player.global_position + Vector3(0.0, 0.0, -3.0)
	world._pick_fruit({"tree": tree, "number": 0, "spot": Trees.fruit_spots(Trees.APPLE, 3)[0]})
	check(totals(on_ground()) == {"pomme": 1} and placed_well() and world.picked_fruits["pommier-essai"] == [0], "an apple picked: behind %s" % [places()])
	tree.free()
	parts += 1

# Un puits d'une sous-cellule autour du joueur, puis un couloir étroit sans rien derrière : le plus près possible, à ses pieds s'il le faut.
func _tight() -> void:
	clear_ground()
	await start_at(player.global_position + Vector3(0.0, 0.0, -9.0))
	var feet := SmoothTerrain.point_of(player.global_position)
	var walls := {}
	for x in range(-7, 8):
		for z in range(-7, 8):
			for y in range(1, 8):
				if maxi(absi(x), absi(z)) > 1 or y > 5:
					walls[feet + Vector3i(x, y, z)] = [0.5, SmoothTerrain.STONE]
	world._apply_terrain(walls)
	await frames(8)
	fill()
	for turn in 4:
		clear_ground()
		player.rotation.y = turn * PI * 0.5
		var put: int = world.put_behind({"objet": "terre", "nombre": 20}, 0, player.camera.global_position) + world.put_behind({"objet": "branche", "pile": [{"longueur": 0.5, "epaisseur": 2.0, "fin": 1.5, "essence": 0}]}, 0, player.camera.global_position)
		var inside: bool = on_ground().all(func(entry: Dictionary) -> bool: return absf(entry.position.x - player.global_position.x) < 1.0 and absf(entry.position.z - player.global_position.z) < 1.0)
		check(put == 21 and inside and placed_well(true), "walled in on every side, turned %d: at the player's feet, on the ground %s" % [turn * 90, places()])
	await _tight_throws(feet)
	player.rotation.y = 0.0
	clear_ground()
	parts += 1

# Au même endroit, sans aucune place : jeter ce qu'on tient, un outil qui casse, creuser le sol, un sac qui se déchire.
func _tight_throws(feet: Vector3i) -> void:
	var branch := {"objet": "branche", "pile": [{"longueur": 0.5, "epaisseur": 2.0, "fin": 1.5, "essence": 0}]}
	var hand: int = Inventory.HANDS[0]
	for turn in 4:
		clear_ground()
		fill()
		player.rotation.y = turn * PI * 0.5
		world.inventory._store().bar[hand] = branch.duplicate(true)
		var thrown: bool = world.throw_held()
		world.drop_items(Inventory.single(Inventory.catalog_item("torche")))
		fill("pioche_pierre")
		world.inventory._store().bar[hand].pile[0].usure = 1
		var broken: bool = world.use_tool("pierre", 60.0)
		world._drop_units(branch, 0)
		check(thrown and broken and totals(on_ground()) == {"branche": 3, "torche": 1, "tete_pioche": 1} and on_ground().all(func(entry: Dictionary) -> bool: return well_placed(entry, true) or in_front(entry)), "turned %d, thrown away, a tool that breaks: at the feet, never in the rock %s" % [turn * 90, places()])
	# Creuser le sol, dans tous les sens : autant de matière à ramasser ou en tas de terre que de sous-cellules creusées.
	clear_ground()
	fill()
	world._full_told = false
	world.notice = ""
	var before := solid_near(feet)
	for turn in 16:
		player.rotation.y = turn * PI * 0.5
		var hit: Dictionary = await look_down(0.45 + 0.1 * (turn / 4))
		if hit.is_empty() or world.hand_plan(hit, "").get("stone", true):
			continue
		for index in 4000:
			if world.step_dig(0.1, true, hit) or world.dig_time == 0.0:
				break
		await frames(4)
	var lying := totals(on_ground())
	var count := 0
	for id: String in lying:
		count += lying[id]
	check(count > 0 and before - solid_near(feet) == count and world.notice == world.FULL_TEXT, "dug there 16 times, what cannot be thrown in the corners: %d less in the ground, all of it in heaps %s" % [before - solid_near(feet), places()])
	clear_ground()
	player.gesture.garder = false
	world._pocket_dug([[feet, SmoothTerrain.DIRT], [feet + Vector3i.UP, SmoothTerrain.DIRT], [feet, SmoothTerrain.SAND]], player.camera.global_position)
	check(totals(on_ground()) == {"terre": 2, "sable": 1}, "a passage with « Jeter »: behind, not gone")
	player.gesture.garder = true
	# Un animal dans un sac usé : le sac tient tant qu'il est dedans.
	clear_ground()
	world.inventory._store().bar[hand] = {}
	world.inventory.wear_bag({"objet": "sac_filet", "pile": [{"objet": "sac_filet", "lien": 1, "rangees": 10, "bretelle": 0, "poids": 90.0, "solidite": 0.001}]})
	var place: Array = world.inventory.places_of_bag(0)[0]
	world.inventory._store()[place[0]][place[1]] = {"objet": "animal_ecureuil", "pile": [{}]}
	world._bag_wear_wait = 0.0
	world._update_bags(0.1)
	var held_on: bool = world.inventory.bag_worn(0) and world.inventory.item(place[0], place[1]).get("objet", "") == "animal_ecureuil"
	world.inventory._store()[place[0]][place[1]] = branch.duplicate(true)
	world._bag_wear_wait = 0.0
	world._update_bags(0.1)
	check(held_on and not world.inventory.bag_worn(0) and int(totals(on_ground()).get("branche", 0)) == 1, "a worn out bag holds as long as an animal is in it, then tears: %s" % [places()])

func solid_near(center: Vector3i) -> int:
	var sum := 0
	for x in range(-10, 11):
		for z in range(-10, 11):
			for y in range(-10, 14):
				sum += 1 if world.terrain.density(center + Vector3i(x, y, z)) > 0.0 else 0
	return sum

# Un passage creusé à la pioche dans un rocher (en terre : pinceau_passage_test.gd), mains pleines : la roche se repose derrière et le bouche (0.1.4.1, #527 ; 0.1.4 :
# en tas) ; tout est compté.
func _passage() -> void:
	await start_at(Vector3(-40.0, 0.0, 0.0))
	world.finish_terrain()
	await start_at(Vector3(-40.0, 0.0, 0.0))
	var base := SmoothTerrain.point_of(player.global_position)
	var hill := {}
	for x in range(-6, 7):
		for z in range(-24, -2):
			for y in range(-3, 10):
				hill[base + Vector3i(x, y, z)] = [0.5, SmoothTerrain.STONE]
	world._apply_terrain(hill)
	await frames(10)
	clear_ground()
	fill("pioche_pierre")
	var solid_before := rock_around(base)
	var added: Dictionary = world.terrain.changes.duplicate()
	var start := player.global_position
	world._full_told = false
	player.gestures.set_shape("pave")
	player.gestures.set_box(Vector3i(2, 4, 1))
	player.gestures.set_at_feet(true)
	player.rotation.y = 0.0
	var stuck := false
	for index in 8:
		stuck = stuck or await dig_step() == 0
		await walk(0.0, 14)
	check(player.gestures.is_passage() and not stuck, "a passage of 1 m by 2 m dug in the rock, the hands full")
	world.settle_all()
	var behind: int = world.terrain.changes.keys().filter(func(point: Vector3i) -> bool: return world.terrain.changes[point] > 0.0 and added.get(point, -1.0) <= 0.0).size()
	var heaps := int(totals(on_ground()).get("pierre", 0))
	check(solid_before - rock_around(base) == heaps and behind > 20, "%d sub-cells are rock behind him, %d in heaps: nothing lost" % [behind, heaps])
	check(on_ground().all(func(entry: Dictionary) -> bool: return absf(entry.position.y - world._rest_height(entry.position)) < 0.35), "what falls as an object lies on the floor of the passage")
	await walk(PI, 200)
	check(player.global_position.z < start.z - 0.6 and world.terrain.density(SmoothTerrain.point_of(player.global_position + Vector3.UP)) <= 0.0, "the passage is filled behind him, he is not in the rock (%.1f m from the start)" % (start.z - player.global_position.z))
	parts += 1

func rock_around(base: Vector3i) -> int:
	var sum := 0
	for x in range(-10, 11):
		for z in range(-26, 12):
			for y in range(-6, 14):
				sum += int(world.terrain.density(base + Vector3i(x, y, z)) > 0.0)
	return sum

# Ramasser en plusieurs fois, presque plein, et quitter entre deux : ni perdu, ni en double.
func _again_and_again() -> void:
	player.rotation.y = 0.0
	clear_ground()
	await start_at(Vector3(4.0, 0.0, 4.0))
	fill()
	world.inventory._store().bar[Inventory.HANDS[0]] = {}
	world.inventory._store().bar[Inventory.HANDS[1]] = {"objet": "eclat_silex", "pile": [{"poids": 125.0}]}
	var ahead: Vector3 = player.global_position + Vector3(0.0, 0.0, -1.0)
	ahead.y = world._rest_height(ahead)
	world.ground.drop_heap("sable", 50, ahead + Vector3.UP, ahead)
	await frames(30)
	var got := 0
	var turns := 0
	var quits := 0
	while turns < 40 and totals(on_ground()).has("sable"):
		turns += 1
		player.camera.position = Vector3(0.0, 1.6, 0.0)
		player.camera.look_at(on_ground()[0].position)
		await frames(3)
		var hit: Dictionary = player.get_target()
		if turns == 1:
			check(world.looked_text(hit) == "Sable (50)", "aimed at: « %s »" % world.looked_text(hit))
		var before := int(totals(on_ground()).get("sable", 0))
		if not world.pick_up(hit):
			break
		var held := Inventory.count(world.inventory.held()) if world.inventory.held().get("objet", "") == "sable" else 0
		var left := int(totals(on_ground()).get("sable", 0))
		if held < 1 or before - left != held:
			check(false, "pick-up %d: %d taken from the heap, %d in the hand" % [turns, before - left, held])
			break
		# Encore une fois, la main pleine : rien ne bouge.
		if left > 0:
			await frames(2)
			world.pick_up(player.get_target())
			if int(totals(on_ground()).get("sable", 0)) != left or Inventory.count(world.inventory.held()) != held:
				check(false, "pick-up %d, hand full: nothing must move" % turns)
				break
		got += held
		if quits < 2 and left > 0:
			quits += 1
			var place: Vector3 = player.global_position
			world.save_now()
			root.remove_child(world)
			world.free()
			await frames(2)
			await _open()
			parts -= 1
			await start_at(place)
			await frames(20)
			var again_held := Inventory.count(world.inventory.held()) if world.inventory.held().get("objet", "") == "sable" else 0
			check(again_held == held and int(totals(on_ground()).get("sable", 0)) == left, "left and opened again: %d in the hand, %d on the ground, as before" % [again_held, left])
		world.inventory._store().bar[Inventory.HANDS[0]] = {}
	check(got == 50 and turns > 3 and quits == 2, "50 handfuls picked up in %d goes, leaving the game twice: %d" % [turns, got])
	parts += 1

# Une torche allumée ou un épieu durci au feu, alors que tout est plein : au sol, jamais perdu.
func _fire() -> void:
	clear_ground()
	var at: Vector3 = player.global_position + Vector3(0.0, 0.0, -1.5)
	var fire: int = world.ground.drop({"objet": "feu_camp", "brule": 30.0, "allume": 1}, at, at, world._rest_height, 0.0)
	for each: Array in [["torche", "allumer_torche", "allume"], ["epieu", "durcir", "durci"]]:
		fill()
		var one := Inventory.traits(Inventory.catalog_item(each[0]))
		world.inventory._store().bar[Inventory.HANDS[0]] = {"objet": each[0], "pile": [one.duplicate(true), one.duplicate(true)]}
		var before := on_ground().size()
		world.do_fire_use_at(each[1], fire)
		var changed: Array = on_ground().filter(func(entry: Dictionary) -> bool: return entry.item.objet == each[0] and int(entry.item.get(each[2], 0)) == 1)
		check(Inventory.count(world.inventory.held()) == 1 and changed.size() == 1 and on_ground().size() == before + 1, "%s, two in the hand, no room: the other one is on the ground" % each[0])
	world.save_folder = ""
	root.remove_child(world)
	world.free()
	await frames(2)
	parts += 1
