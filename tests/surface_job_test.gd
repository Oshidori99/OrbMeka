extends SceneTree
# 0.0.7.20 : la surface d'une zone calculée en petites étapes (surface_job.gd, une par image dans le jeu) est exactement
# celle calculée d'un coup, quel que soit le découpage, terrain creusé, posé et grottes compris ; aucune étape ne dure
# plus de quelques millisecondes (avant : 27 à 100 ms d'un bloc, les à-coups en forêt). Vérifié au sommet près contre
# l'ancien calcul lors de sa mise en place (243 zones identiques).
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const SurfaceJob = preload("res://scripts/terrain/surface_job.gd")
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
	var terrain := SmoothTerrain.new()
	terrain.setup(1864659616, [[Vector2(0.5, 0.5), 9.0]], Generation.defaults())
	for x in range(3):
		terrain.set_density(Vector3i(40 + x, -2, 40), SmoothTerrain.DUG)
		terrain.set_density(Vector3i(40 + x, 0, 41), 0.5, SmoothTerrain.SAND)
	var zones := [Vector3i(2, -1, 2), Vector3i(2, 0, 2)]
	for forest in terrain.forests().slice(0, 2):
		var base := Vector2i(floori(forest.center.x / 8.0), floori(forest.center.y / 8.0))
		for dx in range(-1, 2):
			for zone: Vector3i in terrain.surface_zones(base + Vector2i(dx, 0), base + Vector2i(dx, 0)):
				zones.append(zone)
	var caves: Array = terrain.cave_zones_near(Vector2i(0, 0), 6).slice(0, 12)
	zones.append_array(caves)
	terrain.zone_surface(zones[0])
	var same := 0
	var longest := 0.0
	var faces := 0
	for zone: Vector3i in zones:
		var whole: Array = terrain.zone_surface(zone)
		faces += whole[6].size()
		for budget in [1, 2000]:
			var job := SurfaceJob.new(terrain, zone)
			while not job.done:
				var at := Time.get_ticks_usec()
				job.step(budget)
				if budget == 2000:
					longest = maxf(longest, (Time.get_ticks_usec() - at) / 1000.0)
			var equal := whole.size() == job.result.size()
			for index in range(mini(whole.size(), job.result.size())):
				equal = equal and whole[index] == job.result[index]
			if equal:
				same += 1
	check(not caves.is_empty() and faces > 0, "zones with caves and surfaces to compare (%d zones)" % zones.size())
	check(same == zones.size() * 2, "step by step = all at once, whatever the steps (%d of %d)" % [same, zones.size() * 2])
	# Temps jugé sur PC seulement (la machine des Actions GitHub est partagée et très variable).
	check(longest < 15.0 or OS.get_environment("GITHUB_ACTIONS") == "true", "no step longer than a few milliseconds (%.1f ms)" % longest)
	# --- 0.0.8.93 (optimisation S3, rien ne doit changer) : dans une zone creusée ou bâtie, la surface faite en
	# n'examinant que la bande où le sol passe est, au point près, celle de l'examen complet d'avant (full_scan) :
	# gestes à la surface, sous terre, en l'air, dans les grottes, au bord des zones, isolés ou en tas. ---
	var rng := RandomNumberGenerator.new()
	rng.seed = 893
	var centers := []
	for index in range(36):
		var x := rng.randi_range(-320, 320)
		var z := rng.randi_range(-320, 320)
		if index % 4 == 0:
			# Au bord d'une zone (16 points) : les zones voisines lisent ces points.
			x = x - posmod(x, SmoothTerrain.POINTS) + [0, 1, SmoothTerrain.POINTS - 1][index % 3]
			z = z - posmod(z, SmoothTerrain.POINTS) + [SmoothTerrain.POINTS - 1, 0, 1][index % 3]
		var ground := roundi(terrain.ground_height(Vector2i(x, z)) / SmoothTerrain.STEP)
		centers.append(Vector3i(x, ground + [0, 0, 0, -1, 2, -12, -40, 9][index % 8], z))
	for zone: Vector3i in caves.slice(0, 8):
		centers.append(zone * SmoothTerrain.POINTS + Vector3i(rng.randi_range(0, 15), rng.randi_range(0, 15), rng.randi_range(0, 15)))
	var touched := {}
	for center: Vector3i in centers:
		for index in range(rng.randi_range(1, 14)):
			var point: Vector3i = center + Vector3i(rng.randi_range(-2, 2), rng.randi_range(-3, 2), rng.randi_range(-2, 2))
			if point.y <= terrain.mother_rock_top + 1:
				continue
			if rng.randf() < 0.55:
				terrain.set_density(point, SmoothTerrain.DUG)
			else:
				terrain.set_density(point, [SmoothTerrain.ADDED, 0.5, 0.25][rng.randi_range(0, 2)], [SmoothTerrain.DIRT, SmoothTerrain.SAND, SmoothTerrain.STONE, SmoothTerrain.GRAVEL][rng.randi_range(0, 3)])
			for zone in SmoothTerrain.zones_using(point):
				touched[zone] = true
	var identical := 0
	var with_faces := 0
	var full_ms := 0.0
	var band_ms := 0.0
	for zone: Vector3i in touched:
		SurfaceJob.full_scan = true
		var at := Time.get_ticks_usec()
		var full: Array = terrain.zone_surface(zone)
		full_ms += (Time.get_ticks_usec() - at) / 1000.0
		SurfaceJob.full_scan = false
		at = Time.get_ticks_usec()
		var band: Array = terrain.zone_surface(zone)
		band_ms += (Time.get_ticks_usec() - at) / 1000.0
		var equal := full.size() == band.size()
		for index in range(mini(full.size(), band.size())):
			equal = equal and full[index] == band[index]
		if equal:
			identical += 1
		if not full[6].is_empty():
			with_faces += 1
	check(touched.size() > 100 and with_faces > 60, "changed zones to compare: %d, %d with a surface" % [touched.size(), with_faces])
	check(identical == touched.size(), "changed zone: the band examined gives the very same surface as the full scan (%d of %d)" % [identical, touched.size()])
	print("INFO: changed zones, full scan %.1f ms each, band %.1f ms each" % [full_ms / maxi(touched.size(), 1), band_ms / maxi(touched.size(), 1)])
	# 0.0.7.20 : choix des lacs et rivières de la graine en petites étapes (vitrine de l'accueil) = d'un coup.
	for seed in [3652994865, 1864659616]:
		var whole_seed := SmoothTerrain.new()
		whole_seed.setup(seed, [], Generation.defaults())
		var stepped := SmoothTerrain.new()
		stepped.setup(seed, [], Generation.defaults(), false)
		var steps := 0
		var slowest := 0.0
		while true:
			var at := Time.get_ticks_usec()
			var finished := stepped.prepare_step(1)
			slowest = maxf(slowest, (Time.get_ticks_usec() - at) / 1000.0)
			steps += 1
			if finished:
				break
		var same_heights := true
		for point in [Vector2(0, 0), Vector2(120.5, -40.0), Vector2(-300.0, 250.0), Vector2(6.5, 6.0)]:
			same_heights = same_heights and whole_seed.height_at(point.x, point.y) == stepped.height_at(point.x, point.y)
		check(str(whole_seed.rivers()) == str(stepped.rivers()) and str(whole_seed._lakes_chosen) == str(stepped._lakes_chosen) and str(whole_seed._lake_drops) == str(stepped._lake_drops) and same_heights, "seed %d: lakes and rivers prepared step by step = all at once (%d rivers, %d steps)" % [seed, stepped.rivers().size(), steps])
		whole_seed._crevasses_near(Vector2i.ZERO)
		whole_seed.caves_in_zone(Vector3i.ZERO)
		var cave_zones: Array = whole_seed.cave_zones_near(Vector2i(0, 0), 8).slice(0, 6)
		var same_caves := str(whole_seed._all_mountains()) == str(stepped._all_mountains()) and str(whole_seed._crevasse_zones) == str(stepped._crevasse_zones) and str(whole_seed._cave_zones) == str(stepped._cave_zones)
		for zone: Vector3i in cave_zones:
			same_caves = same_caves and whole_seed.zone_surface(zone) == stepped.zone_surface(zone)
		check(same_caves and not cave_zones.is_empty(), "seed %d: mountains, crevasses and caves step by step = all at once" % seed)
		print("seed %d: longest preparation step %.1f ms" % [seed, slowest])
		var finished_by_rivers := SmoothTerrain.new()
		finished_by_rivers.setup(seed, [], Generation.defaults(), false)
		finished_by_rivers.prepare_step(1)
		check(str(finished_by_rivers.rivers()) == str(whole_seed.rivers()), "seed %d: rivers() finishes a started preparation" % seed)
	print("RESULT: %d surface job checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
