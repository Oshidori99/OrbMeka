extends SceneTree
# 0.1.4 (#156, choix de l'utilisateur) : la distance de mise à jour du terrain. Autour du joueur, ce qui peut tomber tombe ; plus loin, le sable attend en l'air
# et descend quand on s'approche, même le monde quitté puis rouvert. Ce qui tombe déjà finit de tomber ; rien n'est perdu ; une vieille construction qui
# tenait en l'air n'est jamais réveillée ; et tout cela ne coûte rien à chaque image.
const Essais = preload("res://tools/essais.gd")
const Store = preload("res://scripts/world/world_store.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const SAND := SmoothTerrain.SAND
const DIRT := SmoothTerrain.DIRT
var checks := 0
var failures := 0
var parts := 0
var folder := ""
var world: Node3D

func _initialize() -> void:
	folder = Essais.du_test("terrain_distance")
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
	_packing()
	_same_in_the_end()
	_too_many()
	await _far_away()
	await _reopened()
	await _calm()
	await _over_the_limit()
	await _old_building()
	await _cost()
	check(parts == 9, "every part ran to its end (%d)" % parts)
	print("RESULT: %d terrain distance checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

# --- Le terrain seul ---

func grass() -> SmoothTerrain:
	var ground := SmoothTerrain.new()
	ground.setup(73)
	return ground

func only_here(ground: SmoothTerrain, low: Vector2i, high: Vector2i) -> void:
	ground.fall_low = low
	ground.fall_high = high

func everywhere(ground: SmoothTerrain) -> void:
	only_here(ground, Vector2i(-SmoothTerrain.EVERYWHERE, -SmoothTerrain.EVERYWHERE), Vector2i(SmoothTerrain.EVERYWHERE, SmoothTerrain.EVERYWHERE))

func settle(ground: SmoothTerrain) -> void:
	for step in 20000:
		ground.settle_step()
		if ground.unstable.is_empty():
			return

func all_waiting(ground: SmoothTerrain) -> Dictionary:
	var all := {}
	for column: Vector2i in ground.waiting:
		all.merge(ground.waiting[column])
	return all

# Ce qui attend, écrit puis relu : le même, négatifs compris ; petit ; abîmé : rien, sans arrêter le jeu.
func _packing() -> void:
	var ground := grass()
	check(ground.pack_waiting().is_empty(), "nothing waits: nothing to write")
	for index in SmoothTerrain.MAX_WAITING:
		ground._wait(Vector3i(index % 91 - 45, 30, index / 91 - 45), index % 5 == 0)
	var sheet := JSON.stringify(ground.pack_waiting())
	var again := grass()
	again.read_waiting(JSON.parse_string(sheet))
	check(ground.waiting_count == SmoothTerrain.MAX_WAITING and again.waiting_count == ground.waiting_count and all_waiting(again) == all_waiting(ground) and not again.waiting_changed, "a sheet of %d grains: read again, the same; %.1f KB in objets.json" % [ground.waiting_count, sheet.length() / 1024.0])
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	ground = grass()
	while ground.waiting_count < SmoothTerrain.MAX_WAITING:
		ground._wait(Vector3i(rng.randi_range(-768, 767), rng.randi_range(-90, 80), rng.randi_range(-768, 767)), rng.randf() < 0.5)
	var from := Time.get_ticks_usec()
	var spread := JSON.stringify(ground.pack_waiting())
	var took := Time.get_ticks_usec() - from
	again.read_waiting(JSON.parse_string(spread))
	check(all_waiting(again) == all_waiting(ground) and spread.length() < 64 * 1024, "the worst, %d grains all over the world: read again, the same; %.1f KB, written in %.1f ms" % [ground.waiting_count, spread.length() / 1024.0, took / 1000.0])
	from = Time.get_ticks_usec()
	ground.pack_waiting()
	check(Time.get_ticks_usec() - from < 200, "nothing changed since: not packed again")
	for broken: Variant in [null, [], "x", {"format": 2.0, "nombre": 1.0, "points": "AAAA"}, {"format": 1.0, "nombre": 3.0, "points": ""}, {"format": 1.0, "nombre": 99999999.0, "points": "AAAA"}, {"format": 1.0, "nombre": 0.0, "points": "AAAA"}, {"format": 1.0, "nombre": 3.0, "points": 12.0}]:
		again.read_waiting(broken)
		if again.waiting_count != 0 or not again.waiting.is_empty():
			check(false, "a broken list is left aside: %s" % str(broken))
	check(again.waiting_count == 0, "a list missing, broken or from another format: nothing waits")
	parts += 1

# Attendre puis tomber finit comme tomber tout de suite : sable en l'air, tas, et un plafond de terre d'origine qu'on a creusé dessous. Un bloc de sable ne
# s'étale pas grain par grain dans le même ordre : le même nombre de grains, tous posés, en un tas de la même hauteur (à une marche près).
func _same_in_the_end() -> void:
	for scene in 3:
		var grounds := [grass(), grass()]
		only_here(grounds[1], Vector2i(1000, 1000), Vector2i(1001, 1001))
		for ground: SmoothTerrain in grounds:
			var top := floori(ground.ground_height(Vector2i(40, 40)) / SmoothTerrain.STEP)
			match scene:
				0:
					for x in 6:
						for y in 3:
							for z in 5:
								put(ground, Vector3i(40 + x, top + 9 + y, 40 + z), SAND)
				1:
					for y in 12:
						put(ground, Vector3i(40, top + 1 + y, 40), SAND)
				2:
					for x in 9:
						for z in 9:
							for y in 2:
								var hole := Vector3i(40 + x, top - 4 + y, 40 + z)
								ground.set_density(hole, SmoothTerrain.DUG)
								ground.dug(hole)
			settle(ground)
		var name: String = ["a block of sand in the air", "a column of sand", "a room dug under the original ground"][scene]
		var held: int = grounds[1].waiting_count
		var stayed: Dictionary = grounds[1].changes.duplicate()
		check(held > 0 and grounds[1].unstable.is_empty() and grounds[1]._moving.is_empty(), "%s, too far: nothing falls, %d points wait (%d changed in all)" % [name, held, stayed.size()])
		var written: Variant = JSON.parse_string(JSON.stringify(grounds[1].pack_waiting()))
		grounds[1].read_waiting(written)
		everywhere(grounds[1])
		check(grounds[1].wake_waiting() == held and grounds[1].waiting_count == 0, "%s, closer: all of them are looked at again" % name)
		settle(grounds[1])
		if scene == 0:
			check(grounds.all(func(ground: SmoothTerrain) -> bool: return ground.materials.size() == 90 and ground.materials.keys().all(func(point: Vector3i) -> bool: return ground.fall_target(point) == point)) and absi(height(grounds[0]) - height(grounds[1])) <= 1, "%s: in the end a pile like without waiting, 90 grains, all at rest" % name)
			continue
		check(grounds[1].changes == grounds[0].changes and grounds[1].materials == grounds[0].materials and grounds[1].changes != stayed, "%s: in the end exactly the ground of a fall without waiting (%d points)" % [name, grounds[0].changes.size()])
	parts += 1

func height(ground: SmoothTerrain) -> int:
	return ground.materials.keys().map(func(point: Vector3i) -> int: return point.y).max()

func put(ground: SmoothTerrain, point: Vector3i, kind: int) -> void:
	ground.set_density(point, SmoothTerrain.ADDED, kind)
	ground.wake(point)

# Plus de MAX_WAITING : le reste tombe tout de suite, comme avant ; la liste ne grandit plus.
func _too_many() -> void:
	var ground := grass()
	only_here(ground, Vector2i(1000, 1000), Vector2i(1001, 1001))
	for index in SmoothTerrain.MAX_WAITING - 10:
		ground._wait(Vector3i(index % 100 - 400, 60, index / 100 - 400), false)
	for x in 5:
		for z in 5:
			put(ground, Vector3i(40 + x * 3, 20, 40 + z * 3), SAND)
	settle(ground)
	var hanging := ground.materials.keys().filter(func(point: Vector3i) -> bool: return point.y == 20).size()
	check(ground.waiting_count == SmoothTerrain.MAX_WAITING and hanging == 10 and ground.materials.size() == 25 and ground.unstable.is_empty(), "%d points wait at most: 10 more wait, the 15 others fall as before (%d in the air, %d in all)" % [ground.waiting_count, hanging, ground.materials.size()])
	parts += 1

# --- Dans un monde ---

func open() -> void:
	world = load("res://scenes/world.tscn").instantiate()
	world.terrain_seed = 73
	world.load_distance = 3
	world.terrain_distance = 2
	world.save_folder = folder.path_join("monde")
	root.add_child(world)
	await frames(10)
	world.finish_terrain()
	world.player.set_physics_process(false)
	await frames(3)

func close() -> void:
	world.save_now()
	root.remove_child(world)
	world.free()
	await frames(2)

func stand(x: float, z: float) -> void:
	world.player.global_position = Vector3(x, world.terrain.height_at(x, z) + 0.1, z)

func top_of(x: int, z: int) -> int:
	return floori(world.terrain.ground_height(Vector2i(x, z)) / SmoothTerrain.STEP)

# Une dalle de sable de 6 × 6, à 4 m au-dessus du sol, posée d'un geste ; le coin en sous-cellules.
func slab(corner: Vector2i, side := 6, above := 8) -> Array:
	var updates := {}
	var y := top_of(corner.x, corner.y) + above
	for x in side:
		for z in side:
			updates[Vector3i(corner.x + x, y, corner.y + z)] = [SmoothTerrain.ADDED, SAND]
	world._apply_terrain(updates, true)
	return updates.keys()

func still_there(points: Array) -> int:
	return points.filter(func(point: Vector3i) -> bool: return world.terrain.density(point) > 0.0).size()

func sand() -> int:
	return world.terrain.materials.values().count(SAND)

func in_the_air() -> int:
	return world.terrain.materials.keys().filter(func(point: Vector3i) -> bool: return not world.terrain.solid(point + Vector3i.DOWN)).size()

# Les images d'une partie, sans attendre : jusqu'à ce que plus rien ne tombe. Rend les secondes de jeu.
func play_until_calm() -> float:
	var seconds := 0.0
	while seconds < 120.0:
		world._settle_terrain(1.0 / 60.0)
		seconds += 1.0 / 60.0
		if world.terrain.unstable.is_empty() and world.fall_moved.is_empty() and world._spread.is_empty():
			break
	return seconds

var far_slab := []

func _far_away() -> void:
	await open()
	stand(0.0, 0.0)
	await frames(2)
	var near_slab := slab(Vector2i(20, 20))
	play_until_calm()
	check(still_there(near_slab) == 0 and in_the_air() == 0 and world.terrain.waiting_count == 0, "10 m away, 2 areas of 8 m around: the sand falls as before")
	far_slab = slab(Vector2i(200, 200))
	play_until_calm()
	check(still_there(far_slab) == 36 and world.terrain.waiting_count == 36 and world.terrain.unstable.is_empty(), "140 m away: it stays in the air and waits (%d of 36)" % still_there(far_slab))
	world.objects_dirty = false
	world.settle_all()
	check(still_there(far_slab) == 36 and world.terrain.waiting_count == 36, "settle_all (before saving) does not drop it either")
	# À portée tout juste, et juste après : 2 zones de 8 m après celle du joueur (0 à 8 m) : jusqu'à 24 m, soit la sous-cellule 47.
	var last_in := slab(Vector2i(47, 0), 1)
	var first_out := slab(Vector2i(48, 0), 1)
	world.settle_all()
	check(still_there(last_in) == 0 and still_there(first_out) == 1, "the limit: the last column within 2 areas falls, the next one waits")
	parts += 1

func _reopened() -> void:
	var before := sand()
	check(world.save_now(), "the world is saved")
	var written: Dictionary = Store.read_json(folder.path_join("monde").path_join(Store.OBJECTS_FILE), func(_read: Dictionary) -> bool: return true).get("data", {})
	check(written.has("sable_en_attente") and int(written.sable_en_attente.nombre) == 37, "objets.json keeps what waits (%s)" % str(written.get("sable_en_attente")))
	check(world.valid_objects(written), "objets.json is still one that the older versions accept")
	await close()
	await open()
	stand(0.0, 0.0)
	await frames(30)
	check(still_there(far_slab) == 36 and world.terrain.waiting_count == 37 and sand() == before, "left and opened again: it still waits in the air (%d of 36, %d wait)" % [still_there(far_slab), world.terrain.waiting_count])
	# Revenu au point de départ, mort ou téléporté : la distance suit tout de suite.
	stand(90.0, 90.0)
	world._settle_terrain(1.0 / 60.0)
	check(world.terrain.waiting_count == 1 and not world.terrain.unstable.is_empty() and world.fall_calm, "close to it: it wakes up")
	var early := still_there(far_slab)
	var seconds := play_until_calm()
	check(early >= 30 and seconds > 0.8 and seconds < 20.0 and still_there(far_slab) == 0 and in_the_air() == 1 and sand() == before, "it comes down step by step, in %.1f s for 3.5 m; nothing lost" % seconds)
	check(world.save_now(), "saved again")
	written = Store.read_json(folder.path_join("monde").path_join(Store.OBJECTS_FILE), func(_read: Dictionary) -> bool: return true).get("data", {})
	check(int(written.get("sable_en_attente", {}).get("nombre", 0)) == 1, "objets.json: only the one that still waits")
	stand(0.0, 0.0)
	world.set_terrain_distance(3)
	check(world.terrain.waiting_count == 0, "a longer distance chosen during the game: it wakes up at once")
	play_until_calm()
	world.save_now()
	written = Store.read_json(folder.path_join("monde").path_join(Store.OBJECTS_FILE), func(_read: Dictionary) -> bool: return true).get("data", {})
	check(in_the_air() == 0 and not written.has("sable_en_attente"), "nothing waits any more: the key is gone from objets.json")
	world.set_terrain_distance(2)
	parts += 1

# Un geste pendant la descente : sa chute se fait d'un coup, comme toujours ; et partir en route : ce qui tombe finit, le reste attend.
func _calm() -> void:
	var hanging := slab(Vector2i(200, 100), 10, 14)
	play_until_calm()
	var before := sand()
	stand(100.0, 50.0)
	for index in 40:
		world._settle_terrain(1.0 / 60.0)
	var moving: int = world.terrain._moving.size()
	check(world.fall_shown and moving > 0, "a bigger one is coming down step by step (%d grains on their way)" % moving)
	stand(-150.0, -150.0)
	play_until_calm()
	check(sand() == before and world.terrain.unstable.is_empty() and in_the_air() >= world.terrain.waiting_count and in_the_air() - world.terrain.waiting_count <= 0, "gone far away meanwhile: what was falling has landed, the rest waits (%d wait, %d in the air)" % [world.terrain.waiting_count, in_the_air()])
	stand(100.0, 50.0)
	world._settle_terrain(1.0 / 60.0)
	var mine := slab(Vector2i(180, 100), 3, 6)
	for index in 30:
		world._settle_terrain(1.0 / 60.0)
	check(not world.fall_shown and still_there(mine) == 0, "a gesture meanwhile: its own sand falls at once, as before")
	play_until_calm()
	check(in_the_air() == 0 and still_there(hanging) == 0 and sand() == before + 9, "in the end everything is on the ground, nothing lost")
	parts += 1

# Un gros mur de sable à cheval sur la limite : la part proche s'écroule, l'autre reste ; en approchant, tout finit posé, rien ne se perd.
func _over_the_limit() -> void:
	stand(0.0, -100.0)
	world.set_terrain_distance(1)
	world._settle_terrain(1.0 / 60.0)
	# Limite : zones −1 à 1, donc jusqu'à x = 16 m, sous-cellule 31.
	var updates := {}
	for x in range(20, 44):
		for y in 10:
			for z in range(-202, -198):
				updates[Vector3i(x, top_of(x, z) + 1 + y, z)] = [SmoothTerrain.ADDED, SAND]
	var before := sand()
	world._apply_terrain(updates, true)
	play_until_calm()
	var near_left: int = updates.keys().filter(func(point: Vector3i) -> bool: return point.x < 32 and world.terrain.density(point) > 0.0).size()
	var far_left: int = updates.keys().filter(func(point: Vector3i) -> bool: return point.x >= 34 and world.terrain.density(point) > 0.0).size()
	check(near_left < 480 * 0.6 and far_left == 400 and world.terrain.waiting_count > 0 and sand() == before + 960, "a wall of 960 across the limit: the near half falls (%d of 480 still in place), the far one waits (%d of 400, %d points wait)" % [near_left, far_left, world.terrain.waiting_count])
	world.save_now()
	stand(20.0, -100.0)
	play_until_calm()
	check(sand() == before + 960 and in_the_air() == 0 and world.terrain.waiting_count == 0 and updates.keys().filter(func(point: Vector3i) -> bool: return point.x >= 34 and world.terrain.density(point) > 0.0).size() < 300, "closer: the other half falls too, nothing lost, nothing in the air")
	world.set_terrain_distance(2)
	parts += 1

# Du sable qui tenait en l'air dans un monde d'avant (rien ne l'a réveillé) : ni l'ouverture du monde ni l'approche ne le font tomber.
func _old_building() -> void:
	stand(0.0, 0.0)
	var bridge := []
	for x in 5:
		var point := Vector3i(-200 + x, top_of(-200, 60) + 8, 60)
		world.terrain.set_density(point, SmoothTerrain.ADDED, SAND)
		world.terrain_dirty[SmoothTerrain.point_zone(point)] = true
		bridge.append(point)
	await close()
	await open()
	stand(-100.0, 30.0)
	await frames(20)
	world.settle_all()
	check(still_there(bridge) == 5 and world.terrain.waiting_count == 0, "an old bridge of sand in the air: opened and approached, it does not move (%d of 5)" % still_there(bridge))
	parts += 1

func _cost() -> void:
	stand(0.0, 0.0)
	play_until_calm()
	var from := Time.get_ticks_usec()
	for index in 2000:
		world._fall_around()
	var alone := (Time.get_ticks_usec() - from) / 2000.0
	for index in SmoothTerrain.MAX_WAITING:
		world.terrain._wait(Vector3i(index % 128 + 100, 60, index / 128 + 100), false)
	from = Time.get_ticks_usec()
	for index in 2000:
		world._fall_around()
		world._note_waiting()
	var many := (Time.get_ticks_usec() - from) / 2000.0
	from = Time.get_ticks_usec()
	for index in 200:
		stand(-20.0 if index % 2 == 0 else 0.0, 0.0)
		world._fall_around()
	var crossing := (Time.get_ticks_usec() - from) / 200.0
	print("À chaque image : %.2f µs, avec %d points en attente %.2f µs ; en changeant de zone : %.0f µs" % [alone, SmoothTerrain.MAX_WAITING, many, crossing])
	check(world.terrain.waiting_count == SmoothTerrain.MAX_WAITING and (many < 20.0 and crossing < 1000.0 or OS.get_environment("GITHUB_ACTIONS") == "true"), "%d points wait: %.2f µs each frame, %.0f µs when the player changes area" % [world.terrain.waiting_count, many, crossing])
	world.terrain.read_waiting(null)
	world.save_folder = ""
	root.remove_child(world)
	world.free()
	await frames(2)
	parts += 1
