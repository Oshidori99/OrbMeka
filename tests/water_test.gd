extends SceneTree
# 0.0.6.6 (#124) : eau qui coule. Un fossé creusé depuis la rive d'un lac se remplit, le lac baisse (même volume),
# l'eau ne bouge pas sans changement, tout est gardé dans eau/lacs.json et eau/cases.json et relu.
const Essais = preload("res://tools/essais.gd")
const Store = preload("res://scripts/world/world_store.gd")
const FOLDER := "res://.godot/essais/tests/water/eau-test-monde"
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _initialize() -> void:
	Essais.du_test("water")
	call_deferred("_run")

func _open() -> Node3D:
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	world.generation_options = load("res://scripts/terrain/world_generation.gd").defaults()
	# 0.0.6.14 : même monde d'essai qu'avant les grandes montagnes (génération 24), pour garder le même lac.
	world.generation_options.version = 24
	world.generation_options.mountains = 850
	world.generation_options.mountain_chains = 1400
	world.terrain_seed = 42
	world.save_folder = FOLDER
	root.add_child(world)
	world.set_process(false)
	return world

# Un trou sec à 1 m du bout du fossé : ses cases s'endorment ; le mur percé, l'eau y arrive. Remis comme avant à la fin.
func _dry_hole(world: Node3D, center: Vector2, lake: Dictionary) -> void:
	var flowing = world.flowing
	var saved := [flowing.depth.duplicate(), flowing.lake_levels.duplicate(), flowing.flux.duplicate(true)]
	var start: Vector2i = flowing.column_of(center + Vector2(int((lake.radius + 8.0) / 0.5) * 0.5, 0.0))
	var deep := floori((world.terrain.lake_level(lake) - 1.0) / 0.5)
	var parts := [{}, {}]
	for x in range(0, 6):
		for z in range(-1, 2):
			var column := start + Vector2i(x, z)
			for y in range(deep, floori((world.terrain.ground_height(column) + 1.0) / 0.5) + 1):
				if world.terrain.density(Vector3i(column.x, y, column.y)) > 0.0:
					parts[0 if x > 1 else 1][Vector3i(column.x, y, column.y)] = [-1.0, -1]
	world._apply_terrain(parts[0])
	var woken: int = flowing.active.size()
	for i in range(20):
		flowing.step(center)
	var hole := start + Vector2i(4, 0)
	check(woken > 0 and not parts[0].keys().any(func(point: Vector3i) -> bool: return flowing.active.has(Vector2i(point.x, point.z))) and not flowing.depth.has(hole), "a dry hole falls asleep: none of its columns is computed any more")
	world._apply_terrain(parts[1])
	for i in range(100):
		flowing.step(center)
	check(flowing.depth.get(hole, 0.0) > 0.2, "the wall opened: the water reaches the sleeping hole (%.2f m deep)" % flowing.depth.get(hole, 0.0))
	for part: Dictionary in parts:
		for point: Vector3i in part:
			part[point] = [1.0, -1]
		world._apply_terrain(part)
	flowing.depth = saved[0]
	flowing.lake_levels = saved[1]
	flowing.flux = saved[2]
	flowing.active = {}

func _run() -> void:
	Store.delete_folder(FOLDER)
	var world := _open()
	var terrain = world.terrain
	check(world.flowing != null and world.flowing.active.is_empty(), "water is quiet when nothing changed")
	var lake := {}
	for r in range(10, 200, 4):
		for angle in range(0, 360, 15):
			var found: Dictionary = terrain.lake_at(Vector2.from_angle(deg_to_rad(angle)) * r)
			if lake.is_empty() and not found.is_empty() and not found.has("on_mountain"):
				lake = found
	var center: Vector2 = (lake.start + lake.end) / 2.0
	var level: float = terrain.lake_level(lake)
	var area: float = terrain.lake_area(lake)
	# Fossé de 1 m sous le niveau du lac, de son centre jusqu'à 8 m au-delà de sa rive.
	var updates := {}
	for step in range(0, int((lake.radius + 8.0) / 0.5)):
		var at := center + Vector2(step * 0.5, 0)
		var column := Vector2i(roundi(at.x / 0.5), roundi(at.y / 0.5))
		for y in range(floori((level - 1.0) / 0.5), floori((terrain.ground_height(column) + 1.0) / 0.5) + 1):
			for dz in [-1, 0, 1]:
				updates[Vector3i(column.x, y, column.y + dz)] = [-1.0, -1]
	world._apply_terrain(updates)
	check(not world.flowing.active.is_empty(), "digging next to a lake wakes the water up")
	for i in range(300):
		world.flowing.step(center)
	var free: float = world.flowing.free_volume()
	var gone: float = (level - world.flowing.lake_level_now(lake)) * area
	check(free > 2.0, "water flows out of the lake into the ditch (%.1f m³)" % free)
	check(gone > 0.0 and absf(gone - free) < 0.05 * gone, "the lake goes down by the same volume (%.2f m³ out, %.2f m³ in the ditch)" % [gone, free])
	# 0.1.2.6 (#370) : les cases sèches au bord du fossé ne sont plus calculées ; l'eau coule exactement comme avant (volume mesuré avant).
	check(absf(free - 12.306) < 0.002, "the water flows as it did before dry columns were skipped (%.4f m³)" % free)
	_dry_hole(world, center, lake)
	# 0.0.6.7 : l'eau se met à niveau (avant : une longue pente d'eau restait dans le fossé).
	var lowest := INF
	var highest := -INF
	for step in range(int(lake.radius / 0.5), int((lake.radius + 8.0) / 0.5)):
		var surface: float = world.flowing.surface_at(center + Vector2(step * 0.5, 0.0))
		lowest = minf(lowest, surface)
		highest = maxf(highest, surface)
	check(highest - lowest < 0.03 and absf(highest - world.flowing.lake_level_now(lake)) < 0.03, "after 30 s the ditch water is level with the lake (%.3f m apart)" % (highest - lowest))
	var outside := center + Vector2(lake.radius + 4.0, 0.0)
	check(world.flowing.surface_at(outside) > world.flowing.floor_of(world.flowing.column_of(outside)), "the ditch past the shore holds water")
	world.show_water_changes()
	check(not world.water_pieces.is_empty(), "flowing water is drawn")
	check(world.save_now() and FileAccess.file_exists(FOLDER.path_join("eau/lacs.json")) and FileAccess.file_exists(FOLDER.path_join("eau/cases.json")), "water saved in eau/lacs.json and eau/cases.json")
	var saved_level: float = world.flowing.lake_level_now(lake)
	var saved_free: float = world.flowing.free_volume()
	world.save_folder = ""
	root.remove_child(world)
	world.free()
	var again := _open()
	check(absf(again.flowing.lake_level_now(lake) - saved_level) < 0.0005 and absf(again.flowing.free_volume() - saved_free) < 0.01, "lake level and flowing water come back when the world reopens")
	again.save_folder = ""
	root.remove_child(again)
	again.free()
	Store.delete_folder(FOLDER)
	var untouched := _open()
	check(not DirAccess.dir_exists_absolute(FOLDER.path_join("eau")) and untouched.flowing.lake_levels.is_empty(), "a world where water never moved has no water files")
	untouched.save_folder = ""
	root.remove_child(untouched)
	untouched.free()
	Store.delete_folder(FOLDER)
	print("RESULT: %d water checks, %d failures" % [checks, failures])
	quit(failures)
