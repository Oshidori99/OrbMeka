extends "res://tests/pinceau_escaliers_test.gd"
# 0.1.3.11 (bug signalé par l'utilisateur : un grand pavé de sable, puis un plus petit de gravier, figeaient le jeu) : le terrain change pendant que
# la surface d'une zone se calcule. Un point qui revient au sol de la graine à ce moment-là ne doit ni arrêter ni bloquer ce calcul ; tout finit
# de tomber, le jeu ne s'arrête jamais longtemps, et le monde s'enregistre une fois tout retombé.
const SurfaceJob = preload("res://scripts/terrain/surface_job.gd")

func _run() -> void:
	_stale()
	_same_order()
	await _open()
	await _pour()
	check(parts == 4, "every part ran to its end (%d)" % parts)
	print("RESULT: %d falling sand checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

# À chaque étape du calcul : un point changé redevient le sol d'origine ; la surface est celle du début.
func _stale() -> void:
	var fixed := grass()
	var points := []
	for x in range(2, 9):
		for z in range(2, 9):
			var y := floori(fixed.ground_height(Vector2i(x, z)) / SmoothTerrain.STEP) + 1
			for up in 3:
				points.append(Vector3i(x, y + up, z))
	for point: Vector3i in points:
		fixed.set_density(point, SmoothTerrain.ADDED, SmoothTerrain.SAND)
	var zone := SmoothTerrain.point_zone(points[0])
	var wanted: Array = SurfaceJob.new(fixed, zone).run()
	var bad := []
	for stop in range(0, 60, 3):
		var ground := grass()
		for point: Vector3i in points:
			ground.set_density(point, SmoothTerrain.ADDED, SmoothTerrain.SAND)
		var job := SurfaceJob.new(ground, zone)
		for each in stop:
			if not job.done:
				job._advance()
		if stop > 0:
			for point: Vector3i in points:
				ground.set_density(point, ground.base_density(point))
		var tries := 0
		while not job.done and tries < 2000:
			tries += 1
			job._advance()
		if not job.done or stop > 0 and job.result != wanted:
			bad.append(stop)
	check(wanted[0].size() > 0 and bad.is_empty(), "the ground changes while a surface is computed: it ends, the same %s" % [bad])
	parts += 1

# Une très grosse chute se range autrement (_from_the_bottom) : toujours du bas vers le haut, rien d'oublié, négatifs compris.
func _same_order() -> void:
	var ground := grass()
	for index in 3000:
		ground.unstable[Vector3i(hash(index) % 700 - 350, hash(index * 7) % 300 - 90, hash(index * 13) % 700 - 350)] = true
	var sorted := ground._from_the_bottom()
	var rising := true
	for index in range(1, sorted.size()):
		rising = rising and sorted[index].y >= sorted[index - 1].y
	check(rising and sorted.size() == ground.unstable.size() and sorted.all(func(point: Vector3i) -> bool: return ground.unstable.has(point)), "from the bottom up, all of them (%d)" % sorted.size())
	parts += 1

func _pour() -> void:
	for each: Array in [[SmoothTerrain.SAND, "sable", Vector3i(10, 15, 13)], [SmoothTerrain.GRAVEL, "gravier", Vector3i(5, 8, 6)]]:
		var at := await fresh_place(SmoothTerrain.STONE)
		world.inventory._store().bar[Inventory.HANDS[0]] = {"objet": each[1]}
		world.inventory.select(Inventory.HANDS[0])
		world.apply_held()
		var size: Vector3i = each[2]
		right.set_shape(Brush.BOX)
		right.set_box(size)
		var before := count_of(each[0])
		world.autosave_time = 0.0
		check(world.place_target(aim(at + Vector3(0.0, 0.0, -1.5)), player.selected_type) and world.last_gesture_points > 200, "%s: placed (%d) %s" % [each[1], world.last_gesture_points, world.notice])
		check(world.autosave_time >= world.AUTOSAVE_SECONDS or world.last_gesture_points < world.SAVED_GESTURE, "%s: a very big one is saved as soon as it has come down" % each[1])
		var poured: int = count_of(each[0]) - before
		var began := Time.get_ticks_msec()
		var worst := 0
		while (not world.terrain.unstable.is_empty() or not world._spread.is_empty() or not world.fall_moved.is_empty()) and Time.get_ticks_msec() - began < 30000:
			var from := Time.get_ticks_msec()
			world._settle_terrain(0.016)
			worst = maxi(worst, Time.get_ticks_msec() - from)
		var seconds := (Time.get_ticks_msec() - began) / 1000.0
		print("%s : tombé en %.1f s de calcul, la plus longue image %d ms" % [each[1], seconds, worst])
		check(world.terrain.unstable.is_empty() and world._spread.is_empty(), "%s: it all comes down" % each[1])
		check(count_of(each[0]) - before == poured, "%s: nothing lost (%d of %d)" % [each[1], count_of(each[0]) - before, poured])
		var hanging: Array = world.terrain.materials.keys().filter(func(point: Vector3i) -> bool: return world.terrain.materials[point] == each[0] and not world.terrain.solid(point + Vector3i.DOWN))
		check(hanging.is_empty(), "%s: nothing left in the air (%d)" % [each[1], hanging.size()])
	parts += 1

func count_of(kind: int) -> int:
	return world.terrain.materials.values().count(kind)

func grass() -> SmoothTerrain:
	var ground := SmoothTerrain.new()
	ground.setup(73)
	return ground
