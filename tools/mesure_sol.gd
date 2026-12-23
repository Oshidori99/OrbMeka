extends SceneTree
# 0.0.9.49 (optimisation du sol) : compare le shader du sol du jeu à une version d'essai, dans la MÊME partie, aux mêmes
# endroits, à tour de rôle. La carte graphique change de vitesse d'elle-même (jusqu'à 30 % d'un jour à l'autre) : deux
# mesures séparées ne disent rien d'un petit gain ; ici, chaque version est mesurée plusieurs fois dans la même minute.
# Dit aussi si l'image est la même, point par point (sol, rochers et cailloux seuls, 4 regards par endroit), avec un témoin
# (le shader du jeu comparé à lui-même : 0 écart). Se lance par (jeu fermé, fenêtre hors de l'écran) :
#   .\tools\mesurer.ps1 -Sol C:\chemin\essai.gdshader -Carte 1 -Nom essai
# Variables : VARIANTES (chemins complets des fichiers .gdshader d'essai, ou nom=chemin, séparés par « ; » ; plus de deux à la
# fois peut faire planter Godot), QUALITE, GRAINE, ENDROITS (défaut : depart,foret,lac,riviere,montagne,matieres), ETAPES
# (preuve, vitesse, vues ; défaut : preuve,vitesse), IMAGES_SOL (images par mesure, défaut 10), TOURS (mesures de chaque
# version, défaut 3), DOSSIER_IMAGES (y garder les images qui diffèrent, et les vues).
const Generation = preload("res://scripts/terrain/world_generation.gd")
const UserSettings = preload("res://scripts/menus/user_settings.gd")
const Essais = preload("res://tools/essais.gd")
const Diagnostic = preload("res://scripts/diagnostic/diagnostic.gd")
const TerrainMaterials = preload("res://scripts/terrain/terrain_materials.gd")
const GAME := "res://shaders/terrain_surface.gdshader"
# Images jetées après un changement de version : la carte graphique a deux ou trois images de retard.
const LATE := 5

var app: Control
var world: Node3D
var versions: Array = []
var frames := 10
var rounds := 3

func _env(name: String, fallback: String) -> String:
	var value := OS.get_environment(name)
	return fallback if value.is_empty() else value

func report(key: String, value: Variant) -> void:
	print("MESURE %s = %s" % [key, str(value)])

func _initialize() -> void:
	process_frame.connect(_every_frame)
	# Fenêtre de mesure : jamais le clavier ni la souris de l'utilisateur, aucun bruit.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	root.gui_disable_input = true
	root.set_disable_input(true)
	AudioServer.set_bus_mute(0, true)
	call_deferred("_run")

func _every_frame() -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not AudioServer.is_bus_mute(0):
		AudioServer.set_bus_mute(0, true)
	if DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0

func _wait(count: int) -> void:
	for index in range(count):
		await process_frame

func _wait_built() -> void:
	await _wait(20)
	var start := Time.get_ticks_msec()
	var same := 0
	var last := -1.0
	while Time.get_ticks_msec() - start < 40000 and same < 15:
		await process_frame
		var draws := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		same = same + 1 if draws == last and Diagnostic.built(world) and world.cave_queue.is_empty() else 0
		last = draws

# Toutes les matières du sol (terrain, rochers, cailloux) prennent cette version du shader ; leurs réglages restent.
func _use(index: int) -> void:
	for ref: WeakRef in TerrainMaterials._made:
		var material: ShaderMaterial = ref.get_ref()
		if material != null:
			material.shader = versions[index][1]

# Temps de la carte graphique par image (ms) : la médiane, insensible à une image gênée par un autre programme.
func _gpu() -> float:
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	await _wait(LATE)
	var values := PackedFloat32Array()
	for index in range(frames):
		await process_frame
		values.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
	values.sort()
	return values[values.size() / 2]

func _speed(spot: String) -> void:
	var times := []
	for index in range(versions.size()):
		times.append([])
	for turn in range(rounds):
		# Un tour dans un sens, le suivant dans l'autre : une dérive de la carte ne favorise personne.
		var order := range(versions.size())
		if turn % 2 == 1:
			order.reverse()
		for index: int in order:
			_use(index)
			times[index].append(await _gpu())
	var base := _mean(times[0])
	report("%s.jeu_ms" % spot, "%.2f" % base)
	for index in range(1, versions.size()):
		var gaps := []
		for turn in range(rounds):
			gaps.append(times[0][turn] - times[index][turn])
		report("%s.%s_ms" % [spot, versions[index][0]], "%.2f  (gain %.2f ms, %.0f %% ; de %.2f à %.2f selon les tours)" % [_mean(times[index]), _mean(gaps), 100.0 * _mean(gaps) / maxf(base, 0.001), gaps.min(), gaps.max()])
	_use(0)

func _mean(values: Array) -> float:
	var total := 0.0
	for value: float in values:
		total += value
	return total / maxf(values.size(), 1)

# La vue de cet endroit, telle quelle puis le sol seul (pour savoir ce qu'on mesure).
func _view(spot: String) -> void:
	var folder := _env("DOSSIER_IMAGES", Essais.captures())
	DirAccess.make_dir_recursive_absolute(folder)
	await _wait(10)
	root.get_texture().get_image().save_jpg("%s/vue_%s.jpg" % [folder, spot], 0.9)
	for sort in Diagnostic.SORTS:
		if not sort in ["terrain", "rochers"]:
			Diagnostic.show_sort(world, sort, false)
	await _wait(10)
	root.get_texture().get_image().save_jpg("%s/vue_%s_sol.jpg" % [folder, spot], 0.9)
	Diagnostic.restore_all(world)
	await _wait(4)

# Même image ? Sol, rochers et cailloux seuls, sans rien qui bouge, 4 regards autour de soi.
func _proof(spot: String) -> void:
	for sort in Diagnostic.SORTS:
		if not sort in ["terrain", "rochers"]:
			Diagnostic.show_sort(world, sort, false)
	var hint: Control = app.click_hint
	if is_instance_valid(hint):
		hint.modulate.a = 0.0
	var turn: float = world.player.rotation.y
	var tilt: float = world.player.camera.rotation.x
	var totals := []
	for index in range(versions.size() + 1):
		totals.append([0, 0, 0])
	for look in range(4):
		world.player.rotation.y = turn + TAU * look / 4.0
		world.player.camera.rotation.x = [-0.12, -0.45, -0.12, -0.8][look]
		var first: Image = null
		# La dernière photo reprend la version du jeu : ce qui change d'une photo à l'autre sans le shader (témoin).
		for index in range(versions.size() + 1):
			_use(index % versions.size())
			await _wait(8)
			var shot: Image = root.get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			if index == 0:
				first = shot
				continue
			var gap := _compare(first, shot)
			for part in range(3):
				totals[index][part] = maxi(totals[index][part], gap[part]) if part == 1 else totals[index][part] + gap[part]
			var folder := _env("DOSSIER_IMAGES", "")
			if gap[0] > 0 and not folder.is_empty():
				DirAccess.make_dir_recursive_absolute(folder)
				first.save_png("%s/%s_%d_jeu.png" % [folder, spot, look])
				shot.save_png("%s/%s_%d_%s.png" % [folder, spot, look, _name(index)])
	for index in range(1, versions.size() + 1):
		report("%s.%s.image" % [spot, _name(index)], "%d points différents sur %d (écart au plus %d / 255, %d de plus de 1)" % [totals[index][0], 4 * root.size.x * root.size.y, totals[index][1], totals[index][2]])
	world.player.rotation.y = turn
	world.player.camera.rotation.x = tilt
	Diagnostic.restore_all(world)
	if is_instance_valid(hint):
		hint.modulate.a = 1.0
	_use(0)
	await _wait(4)

func _name(index: int) -> String:
	return versions[index][0] if index < versions.size() else "temoin"

# [points différents, plus grand écart, points de plus d'un niveau d'écart].
func _compare(a: Image, b: Image) -> Array:
	var one := a.get_data()
	var two := b.get_data()
	if one == two:
		return [0, 0, 0]
	var points := 0
	var biggest := 0
	var over := 0
	var row := a.get_width() * 3
	for y in range(a.get_height()):
		var line_a := one.slice(y * row, (y + 1) * row)
		var line_b := two.slice(y * row, (y + 1) * row)
		if line_a == line_b:
			continue
		for at in range(0, row, 3):
			var gap := maxi(maxi(absi(line_a[at] - line_b[at]), absi(line_a[at + 1] - line_b[at + 1])), absi(line_a[at + 2] - line_b[at + 2]))
			if gap > 0:
				points += 1
				biggest = maxi(biggest, gap)
				over += 1 if gap > 1 else 0
	return [points, biggest, over]

# Endroits de diagnostic.gd, plus : « montagne » (au pied de la plus proche, regard vers le sommet : pierre et éboulis) et
# « matieres » (un tas de chaque matière devant soi, au départ : toutes les parties du shader).
func _go(spot: String) -> bool:
	if spot == "montagne":
		var best := {}
		for found: Dictionary in world.terrain._all_mountains():
			if not found.get("sand", false) and (best.is_empty() or found.center.length() < best.center.length()):
				best = found
		if best.is_empty():
			return false
		var center: Vector2 = best.center
		var at: Vector2 = center - center.normalized() * float(best.radius) * 0.75
		world.player.global_position = Vector3(at.x, world.terrain.height_at(at.x, at.y) + 0.05, at.y)
		world.player.velocity = Vector3.ZERO
		var direction := (center - at).normalized()
		world.player.rotation.y = atan2(-direction.x, -direction.y)
		world.player.camera.rotation.x = 0.0
		return true
	if spot == "matieres":
		if not Diagnostic.go_to_spot(world, "depart"):
			return false
		await _wait_built()
		_piles()
		world.player.camera.rotation.x = -0.4
		await _wait(150)
		return true
	return Diagnostic.go_to_spot(world, spot)

func _piles() -> void:
	var terrain = world.terrain
	var player: CharacterBody3D = world.player
	var forward := -player.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := forward.cross(Vector3.UP)
	var kinds := [terrain.DIRT, terrain.STONE, terrain.DARK_STONE, terrain.MOTHER_ROCK, terrain.SAND, terrain.CLAY, terrain.MUD,
		terrain.SNOW, terrain.GRAVEL, terrain.LIMESTONE, terrain.COAL, terrain.FLINT, terrain.NEEDLES, -1]
	var updates := {}
	for index in range(kinds.size()):
		var at: Vector3 = player.global_position + forward * (3.0 + (index / 7) * 2.5) + right * ((index % 7) - 3) * 1.5
		var base: Vector3i = terrain.point_of(Vector3(at.x, terrain.height_at(at.x, at.z), at.z))
		for dx in range(2):
			for dz in range(2):
				for dy in range(4):
					if int(kinds[index]) < 0:
						updates[base + Vector3i(dx, -dy, dz)] = [terrain.DUG, -1]
					else:
						updates[base + Vector3i(dx, dy, dz)] = [terrain.ADDED, kinds[index]]
	world._apply_terrain(updates)

func _run() -> void:
	frames = maxi(int(_env("IMAGES_SOL", "10")), 4)
	rounds = maxi(int(_env("TOURS", "3")), 1)
	var steps := _env("ETAPES", "preuve,vitesse")
	if not ("preuve" in steps or "vitesse" in steps or "vues" in steps):
		steps = "preuve,vitesse"
	versions = [["jeu", load(GAME)]]
	for entry in _env("VARIANTES", "").split(";", false):
		var made := Shader.new()
		var path := entry.get_slice("=", 1) if "=" in entry else entry
		made.code = FileAccess.get_file_as_string(path)
		if made.code.is_empty():
			report("echec", "fichier introuvable : " + entry)
			quit(1)
			return
		versions.append([entry.get_slice("=", 0) if "=" in entry else path.get_file().get_basename(), made])
	var started := Time.get_ticks_msec()
	report("version", ProjectSettings.get_setting("application/config/version", ""))
	report("carte", RenderingServer.get_video_adapter_name())
	var compat := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var fixture := Essais.dossier("mesure-sol").path_join("essai.json")
	app = load("res://scenes/main.tscn").instantiate()
	app.settings = UserSettings.new(fixture)
	app.settings.quality_hint_done = true
	app.catalog = load("res://scripts/world/world_catalog.gd").new(fixture + ".worlds")
	var quality := _env("QUALITE", "balanced")
	report("rendu", RenderingServer.get_current_rendering_method())
	report("qualite", quality)
	report("fenetre", "%d x %d" % [root.size.x, root.size.y])
	app.settings.values.merge(UserSettings.preset_values(quality, compat), true)
	app.settings.values.quality = quality
	root.add_child(app)
	await _wait(5)
	var item: Dictionary = app.catalog.create_world("Sol", _env("GRAINE", "3463503054"), "default", false, Generation.defaults())
	app.catalog.set_time_option(item.id, "day_cycle", "day")
	app.open_world_loading(item.id)
	while not (is_instance_valid(app.active_world) and app.page == "playing"):
		await process_frame
	world = app.active_world
	world.player.set_physics_process(false)
	for spot in _env("ENDROITS", "depart,foret,lac,riviere,montagne,matieres").split(",", false):
		if not await _go(spot):
			report(spot + ".echec", "introuvable")
			continue
		await _wait_built()
		# Plus rien ne bouge (animaux, jour, eau des scripts) : la même scène pour toutes les versions.
		paused = true
		# Chaque version dessinée une première fois : ses pipelines sont prêts avant la mesure.
		for index in range(versions.size()):
			_use(index)
			await _wait(30)
		if "vues" in steps:
			await _view(spot)
		if "preuve" in steps:
			await _proof(spot)
		if "vitesse" in steps:
			await _speed(spot)
		paused = false
	report("duree_s", (Time.get_ticks_msec() - started) / 1000.0)
	app.return_to_worlds()
	await _wait(5)
	Essais.effacer("mesure-sol")
	report("fini", 1)
	quit(0)
