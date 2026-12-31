extends SceneTree
# 0.1.4.1 (#373) : tant que la barre n'est pas finie, rien ne bouge dans le monde ; seulement 5 × 5 zones y sont construites ; quitter pendant la barre, ou juste
# après l'arrivée, n'enregistre rien de faux ; la brume recule, puis le brouillard redevient celui des réglages.
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
var checks := 0
var failures := 0
var app: Control

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

# Tout ce qui pourrait bouger : ce qui s'enregistre du joueur (place, regard, vie, objets, heure…), sa vitesse, le temps de jeu, les objets posés, les animaux.
func _state(world: Node3D) -> Dictionary:
	var result := {"vitesse": world.player.velocity, "temps de jeu": world.played_since_save, "objets posés": var_to_str(world.ground.entries.map(func(entry: Dictionary): return entry.position)),
		"horloge des animaux": world.animals.clock, "sauvegarde dans": world.autosave_time}
	var saved: Dictionary = world.player_data()
	for key: String in saved:
		result[key] = var_to_str(saved[key])
	return result

func _files(folder: String) -> Dictionary:
	var result := {}
	for name: String in DirAccess.get_files_at(folder):
		result[name] = FileAccess.get_md5(folder.path_join(name))
	for name: String in DirAccess.get_directories_at(folder):
		if name != "sauvegardes":
			for file: String in _files(folder.path_join(name)):
				result[name + "/" + file] = FileAccess.get_md5(folder.path_join(name).path_join(file))
	return result

static func _changed(before: Dictionary, after: Dictionary) -> Array:
	var names := []
	for name: String in after:
		if before.get(name) != after[name]:
			names.append(name)
	for name: String in before:
		if not after.has(name):
			names.append("- " + name)
	return names

func _opened() -> bool:
	return is_instance_valid(app.active_world) and app.page == "playing"

func _run() -> void:
	var fixture := Essais.du_test("barre_figee").path_join("essai.json")
	SmoothTerrain.plan_folder = Essais.dossier("barre_figee_plan") + "/"
	app = load("res://scenes/main.tscn").instantiate()
	app.settings = load("res://scripts/menus/user_settings.gd").new(fixture)
	app.catalog = load("res://scripts/world/world_catalog.gd").new(fixture + ".worlds")
	root.add_child(app)
	await process_frame
	var item: Dictionary = app.catalog.create_world("Arrivée", "1864659616", "default", false, Generation.defaults())
	app.catalog.set_game_mode(item.id, "survival")

	# --- Un monde neuf ---
	app.open_world_loading(item.id)
	var bar := 0.0
	var paused := true
	var frames := 0
	while not _opened() and frames < 3000:
		await process_frame
		frames += 1
		if not _opened() and is_instance_valid(app.active_world):
			paused = paused and root.get_tree().paused
		bar = app.loading_bar.value
	check(_opened() and bar == 100.0 and not root.get_tree().paused, "the world starts when the bar is at 100 (%.0f)" % bar)
	var world: Node3D = app.active_world
	check(paused, "the whole world is on hold behind the bar")
	var near := 0
	var beyond := 0
	for column: Vector2i in world.built_columns:
		if world._ring(column) <= 2:
			near += 1
		else:
			beyond += 1
	check(world.NEAR_REVEAL_ZONES == 2 and near == 25 and beyond <= 4, "5 x 5 zones are built behind the bar, the rest comes afterwards (%d and %d more, %d waiting)" % [near, beyond, world.terrain_queue.size()])

	# --- La brume ---
	check(world.arrival != null, "a mist stands before what is still missing")
	var honest := true
	var first: float = world.arrival.shown if world.arrival != null else 0.0
	var watched := 0
	while world.arrival != null and watched < 6000:
		await process_frame
		watched += 1
		if world.arrival == null or world.sky_open < 0.99:
			continue
		honest = honest and world.environment.fog_depth_begin < world.environment.fog_depth_end and world.environment.fog_depth_end <= world.fog_reach() + 0.01
	check(first < 40.0 and honest, "it starts close (%.0f m) and always hides what is missing" % first)
	check(world.arrival == null and world.terrain_queue.is_empty() and world.far_queue.size() < 12, "everything is there: the mist is gone (%d images)" % watched)
	var fog := [world.environment.fog_depth_begin, world.environment.fog_depth_end, world.environment.fog_sky_affect]
	check(is_equal_approx(fog[0], world.fog_reach() * 0.82) and is_equal_approx(fog[1], world.fog_reach()) and fog[2] == 0.0, "and the fog is again the one of the settings, to the number (%s)" % str(fog))

	# --- Rouvert en l'air, puis la barre : rien ne bouge ---
	world.player.global_position += Vector3(3.0, 25.0, 2.0)
	world.player.velocity = Vector3.ZERO
	world.day_time = 700.0
	for index in range(3):
		world.ground.add_at({"objet": "caillou", "taille": 1}, world.player.global_position + Vector3(index, -20.0, 1.0))
	# Le temps qu'ils se posent.
	world.object_settle[world._player_column()] = 0
	for wait in range(20):
		await physics_frame
	world.player.global_position = Vector3(6.0, 26.0, 5.0)
	world.player.velocity = Vector3.ZERO
	var left_at: Vector3 = world.player.global_position
	var folder: String = world.save_folder
	app.return_to_worlds()
	await process_frame
	var kept := _files(folder)
	check(kept.size() >= 2, "the world is saved (%d files)" % kept.size())
	app.open_world_loading(item.id)
	var start := {}
	var same := true
	var what := ""
	var seen := 0
	frames = 0
	while not _opened() and frames < 3000:
		await process_frame
		frames += 1
		if _opened() or not is_instance_valid(app.active_world):
			continue
		var now := _state(app.active_world)
		if start.is_empty():
			start = now
		seen += 1
		for key: String in now:
			if str(now[key]) != str(start[key]):
				same = false
				what = "%s : %s, puis %s" % [key, str(start[key]).left(200), str(now[key]).left(200)]
	check(start.size() > 15 and int(start["objets posés"].count("Vector3")) >= 3, "%d things are watched (%s)" % [start.size(), ", ".join(start.keys())])
	check(same and seen >= 3, "nothing moves behind the bar: player, hour, time played, hunger, items, animals (%d images) %s" % [seen, what])
	check(app.active_world.player.global_position.distance_to(left_at) < 1.5 and absf(app.active_world.day_time - 700.0) < 1.0, "saved in the air: he is where he was (%.2f m)" % app.active_world.player.global_position.distance_to(left_at))

	# --- Quitté juste après l'arrivée, le reste encore en route ---
	for wait in range(3):
		await process_frame
	var still: int = app.active_world.terrain_queue.size()
	app.return_to_worlds()
	await process_frame
	var after := _files(folder)
	var changed := _changed(kept, after)
	check(still > 50 and not changed.any(func(name: String) -> bool: return name.begins_with("- ")), "left right after the arrival (%d zones to come): no file is lost (%s)" % [still, ", ".join(changed)])

	# --- Quitté pendant la barre ---
	kept = _files(folder)
	var Stats = load("res://scripts/world/world_metadata.gd")
	var played := float(Stats.read_stats(folder).get("temps_de_jeu", -1.0))
	app.open_world_loading(item.id)
	frames = 0
	while not is_instance_valid(app.active_world) and frames < 3000:
		await process_frame
		frames += 1
	await process_frame
	check(app.page == "loading" and root.get_tree().paused, "the bar is still there")
	app.return_to_worlds()
	await process_frame
	changed = _changed(kept, _files(folder))
	# Une ouverture de plus et sa date, comme toujours ; le temps de jeu, lui, est le même.
	check(not root.get_tree().paused and changed == ["statistiques.json"] and played >= 0.0 and float(Stats.read_stats(folder).temps_de_jeu) == played, "left behind the bar: every file is the same but the number of openings; time played: the same (%s)" % ", ".join(changed))
	app.queue_free()
	await process_frame
	Essais.effacer("barre_figee_plan")
	Essais.du_test("barre_figee")
	print("RESULT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
