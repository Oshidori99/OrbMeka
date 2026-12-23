extends SceneTree
# 0.0.9.21 (#327, D2) : le plan de la graine (smooth_terrain.gd, read_plan / write_plan) : un monde rouvert relit l'état
# de la préparation (montagnes, lacs, rivières, crevasses, grottes) au lieu de le recalculer. Il ne remplace jamais la
# graine : l'état relu est exactement celui calculé (chaque variable, au bit près, et les surfaces) ; un plan d'une autre
# graine, d'autres options ou abîmé est ignoré (tout recalculé) ; au plus PLAN_KEEP plans gardés. Dossier d'essai à part
# (jamais le cache du joueur), effacé à la fin.
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const FOLDER := "res://.godot/essais/plan_graine/"
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func prepared(seed: int, options: Dictionary) -> SmoothTerrain:
	var made := SmoothTerrain.new()
	made.setup(seed, [[Vector2(0.5, 0.5), 9.0], [Vector2(11.0, 9.0), 4.6]], options, false)
	return made

func _initialize() -> void:
	SmoothTerrain.plan_folder = FOLDER
	SmoothTerrain.forget_plans()
	var seed := 1864659616
	var options := Generation.defaults()
	var computed := prepared(seed, options)
	check(not computed.read_plan(), "no plan yet: the seed is prepared as before")
	var started := Time.get_ticks_usec()
	while not computed.prepare_step(1 << 30):
		pass
	var compute_ms := (Time.get_ticks_usec() - started) / 1000.0
	computed.write_plan(true)
	check(FileAccess.file_exists(computed.plan_path()) and computed.plan_path().begins_with(FOLDER), "the plan is written once the seed is prepared (in the cache folder, never in the world's folder)")
	var size := FileAccess.get_file_as_bytes(computed.plan_path()).size()
	started = Time.get_ticks_usec()
	var read := prepared(seed, options)
	var found := read.read_plan()
	var read_ms := (Time.get_ticks_usec() - started) / 1000.0
	check(found and read.from_plan and read.prepare_step(1), "the world opened again reads the plan: nothing left to prepare")
	# Toutes les variables du terrain : celles relues sont exactement celles calculées.
	var different := []
	for property: Dictionary in computed.get_property_list():
		if not property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE or property.type == TYPE_OBJECT or SmoothTerrain.PLAN_SKIP.has(property.name):
			continue
		if var_to_bytes(computed.get(property.name)) != var_to_bytes(read.get(property.name)):
			different.append(property.name)
	check(different.is_empty(), "every value of the prepared seed is the same, read or computed (different: %s)" % str(different))
	# 0.0.9.54 (optimisation) : reliefs et sols autour d'une zone : pas gardés, refaits à la demande, les mêmes.
	var around: Array = computed._regions_near.keys()
	var same_around := func(zone: Vector2i) -> bool: return var_to_bytes(read._landforms_near(zone)) == var_to_bytes(computed._forms_near[zone]) and var_to_bytes(read._soil_regions_near(zone)) == var_to_bytes(computed._regions_near[zone])
	check(around.size() > 1000 and around.all(same_around), "landforms and soils around a zone: not kept, made again on demand, the same (%d zones)" % around.size())
	# 0.0.9.54 (optimisation) : les objets communs à plusieurs zones le restent (avant : une copie par zone, 120 Mo de plus par
	# copie du terrain) : une boule de grotte de la liste de deux zones voisines est relue une seule fois.
	var common := 0
	var copied := 0
	for zone: Vector3i in computed._cave_zones:
		for side: Vector3i in [Vector3i.RIGHT, Vector3i.UP, Vector3i.BACK]:
			var here: Array = computed._cave_zones[zone]
			var there: Array = computed._cave_zones.get(zone + side, [])
			for index in range(here.size()):
				for other in range(there.size()):
					if is_same(here[index], there[other]):
						common += 1
						if not is_same(read._cave_zones[zone][index], read._cave_zones[zone + side][other]):
							copied += 1
	check(common > 1000 and copied == 0, "cave balls shared by neighbour zones are shared once read too (%d shared, %d copied)" % [common, copied])
	var same_world := str(read.rivers()) == str(computed.rivers()) and read.cave_entrances() == computed.cave_entrances()
	for zone: Vector3i in [Vector3i(0, 0, 0), Vector3i(5, 0, -7), Vector3i(-20, -1, 13), Vector3i(31, 0, 30), Vector3i(-3, -3, 2)]:
		same_world = same_world and read.zone_surface(zone) == computed.zone_surface(zone) and read.caves_in_zone(zone) == computed.caves_in_zone(zone)
	for spot: Vector2 in [Vector2(37.5, -120.0), Vector2(-200.0, 150.0), Vector2(300.0, 310.0)]:
		same_world = same_world and read.height_at(spot.x, spot.y) == computed.height_at(spot.x, spot.y)
	check(same_world, "the same world: rivers, caves, heights and zone surfaces")
	print("Plan : calcul %.0f ms, relu en %.0f ms, %d Ko" % [compute_ms, read_ms, size / 1024])
	check(size < 4 * 1024 * 1024, "the plan stays under 4 MB (%d KB)" % (size / 1024))
	# Jamais le plan d'une autre graine ou d'autres options.
	check(not prepared(seed + 1, options).read_plan(), "another seed: no plan (prepared from the seed)")
	var other := options.duplicate()
	other.rocks = int(other.get("rocks", 2)) + 3
	check(not prepared(seed, other).read_plan(), "other generation options: no plan")
	# Abîmé : ignoré, sans erreur.
	var bytes := FileAccess.get_file_as_bytes(computed.plan_path())
	var broken := FileAccess.open(computed.plan_path(), FileAccess.WRITE)
	broken.store_buffer(bytes.slice(0, bytes.size() / 2))
	broken.close()
	var again := prepared(seed, options)
	check(not again.read_plan() and not again.from_plan and not again.prepare_step(1000), "a damaged plan is ignored: the seed is prepared as before")
	# Au plus PLAN_KEEP plans gardés.
	for index in range(SmoothTerrain.PLAN_KEEP + 2):
		var small := prepared(seed + 10 + index, options)
		small.generation_options = small.generation_options.duplicate()
		while not small.prepare_step(1 << 30):
			pass
		small.write_plan(true)
	var kept := Array(DirAccess.get_files_at(FOLDER)).filter(func(name: String) -> bool: return name.ends_with(".bin"))
	check(kept.size() == SmoothTerrain.PLAN_KEEP, "at most %d plans kept (%d)" % [SmoothTerrain.PLAN_KEEP, kept.size()])
	SmoothTerrain.forget_plans()
	DirAccess.remove_absolute(FOLDER)
	SmoothTerrain.plan_folder = SmoothTerrain.PLAN_FOLDER
	print("RESULT: %d plan checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
