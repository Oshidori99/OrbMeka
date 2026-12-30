extends SceneTree
# 0.0.8.14 (rapport d'optimisation) : fuite d'objets corrigée (zones vides), copies du terrain des fils de calcul qui oublient
# leurs colonnes, relevés du lointain limités, détails fins du sol au loin, mipmaps des feuilles et de l'écorce, taille de la
# carte des ombres (réglage, préréglages, anciens fichiers), qualité Performance proposée une fois sur un PC lent, module de
# diagnostic (sortes, effets, réglages à essayer) et console de mesure du Web.
const Essais = preload("res://tools/essais.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const TerrainWorkers = preload("res://scripts/terrain/terrain_workers.gd")
const WorldScript = preload("res://scripts/world/world.gd")
const TerrainMaterials = preload("res://scripts/terrain/terrain_materials.gd")
const Diagnostic = preload("res://scripts/diagnostic/diagnostic.gd")
const FrozenShot = preload("res://scripts/menus/frozen_shot.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	Essais.du_test("optimisation")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

# 0.0.9.53 : les cailloux ordinaires d'une zone (« c… ») avec la règle écrite en entier, sans raccourci : 0,6 sur le gravier,
# 0,4 au bord d'un lac, 0,35 au pied d'une montagne, 0,06 ailleurs (référence de smooth_terrain.gd pebbles_in_zone).
func _plain_pebbles(t: SmoothTerrain, area: Vector2i) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([t._seed, area.x, area.y, "cailloux"])
	var result := []
	for index in range(SmoothTerrain.PEBBLE_TRIES):
		var at := Vector2(area) * SmoothTerrain.ZONE_METERS + Vector2(rng.randf_range(0.1, 7.9), rng.randf_range(0.1, 7.9))
		var roll := rng.randf()
		var pick := rng.randi_range(1, SmoothTerrain.PEBBLE_SIZE_TOTAL)
		var shape := rng.randi_range(1, 7)
		var turn := rng.randf_range(0.0, 360.0)
		var column := Vector2i(roundi(at.x / SmoothTerrain.STEP), roundi(at.y / SmoothTerrain.STEP))
		var chance := 0.06
		if t.surface_kind(column) == SmoothTerrain.GRAVEL:
			chance = 0.6
		else:
			for found in t._mountains_near(at):
				var ratio := t._mountain_ratio(at, found)
				if not found.get("sand", false) and ratio > 0.55 and ratio < 1.1:
					chance = maxf(chance, 0.35)
			for lake in t._lakes_near(at):
				var distance := t._lake_distance(at, lake)
				if distance > lake.radius and distance < lake.radius + lake.get("bank", 0.0) + 4.0:
					chance = maxf(chance, 0.4)
		var under := t.water_level_at(at) - t.ground_height(column)
		var shallow := t._lakes_v32 and under < 0.8 and t.river_level_at(at) == -INF
		if roll >= chance or (under > -0.05 and not shallow) or t.in_crevasse(at) or t.cave_open(column):
			continue
		if t._flat_spots.any(func(spot: Array) -> bool: return at.distance_to(spot[0]) < spot[1] + 1.0):
			continue
		var size := 0
		var weight := 0
		while pick > weight:
			weight += [30, 24, 18, 12, 8, 5, 3][size]
			size += 1
		if not t._under_rock(at, SmoothTerrain.PEBBLE_DIAMETERS[size - 1] * 0.5):
			result.append({"id": "c%d_%d_%d" % [area.x, area.y, index], "x": at.x, "z": at.y, "taille": size, "forme": shape, "rotation": turn})
	return result

func _run() -> void:
	root.size = Vector2i(1280, 720)
	# --- Réglage « Taille de la carte des ombres » ---
	check(Settings.CHOICES.shadow_size.options.keys() == ["512", "1024", "2048", "4096", "8192"], "shadow map sizes: only 512, 1024, 2048, 4096, 8192")
	check(Settings.PRESETS.performance.shadow_size == "1024" and Settings.PRESETS.balanced.shadow_size == "2048" and Settings.PRESETS.beauty.shadow_size == "4096", "presets: Performance 1024, Balanced 2048, Beauty 4096")
	check(Settings.preset_values("beauty", true).shadow_size == "2048" and Settings.preset_values("performance", true).shadow_size == "1024", "Web: Beauty keeps 2048, Performance 1024")
	check(WorldScript.shadow_atlas_size(8192) == 8192 and WorldScript.shadow_atlas_size(512) == 512 and WorldScript.shadow_atlas_size(3000) == 2048 and WorldScript.SHADOW_ATLAS_WEB_MAX == 4096, "PC: any of the 5 sizes; unknown size → 2048; Web at most 4096")
	# Ancien fichier (sans la taille) : celle de sa qualité, la qualité reste la même (pas « Personnalisé »).
	var old_fixture := "res://.godot/essais/tests/optimisation/optimisation-old.json"
	var writer := Settings.new(old_fixture)
	writer.values.merge(Settings.preset_values("beauty", false), true)
	writer.values.erase("shadow_size")
	var part := {}
	for key in writer.values:
		if Settings.menu_of(key) == "video":
			part[key] = writer.values[key]
	writer._write(writer.file_path("video"), part)
	var reader := Settings.new(old_fixture)
	check(reader.values.shadow_size == "4096" and reader.values.quality == "beauty", "an old settings file in Beauty gets 4096 and stays Beauty (%s, %s)" % [reader.values.shadow_size, reader.values.quality])
	check(Settings.new("res://.godot/essais/tests/optimisation/optimisation-new.json").values.shadow_size == "2048", "new player on PC: 2048 (Balanced)")
	# --- Mipmaps des feuilles, de l'écorce et des plantes ---
	var mipmaps := true
	for name in ["feuilles_noisetier", "feuilles_pin", "feuilles_pommier", "feuilles_tilleul", "ecorce_noisetier", "ecorce_pin", "ecorce_pommier", "ecorce_tilleul"]:
		mipmaps = mipmaps and FileAccess.get_file_as_string("res://assets/trees/%s.png.import" % name).contains("mipmaps/generate=true")
	check(mipmaps, "tree leaf and bark images have mipmaps")
	# --- Shader du sol : détails fins remplacés par leur moyenne au loin ---
	var shader_text := FileAccess.get_file_as_string("res://shaders/terrain_surface.gdshader")
	check(shader_text.contains("const float FINE_NEAR = 14.0;") and shader_text.contains("fine_step(0.71, 0.91, p*34.0, earth_fine, 0.0526)") and shader_text.contains("float earth_fine = simple_look ? 0.0 : fine_fade;"), "ground shader: fine details averaged beyond 14 to 24 m (Performance unchanged up close)")
	# 0.0.8.90 (chantier d'optimisation, G1) : le sol ne calcule plus ce qui ne se voit pas : couche du dessus entière,
	# terre sous une herbe entière, herbe sur la terre nue, taches de Roche-mère ailleurs. Égalités strictes (à 0 ou à 1) :
	# avec l'anticrénelage, une part peut dépasser 1 au bord d'un triangle, et l'image doit rester la même au point près.
	check(shader_text.contains("if (earth && !hidden) {") and shader_text.contains("beach == 1.0") and shader_text.contains("if (cover != 1.0) {") and shader_text.contains("if (cover != 0.0) {") and shader_text.contains("if (mother_rock > 0.0) {") and shader_text.contains("if (stone < 1.0) {"), "ground shader skips what cannot be seen, with strict tests")
	# 0.0.9.49 : le bord de la plage seulement près d'elle, les cases de gravier trop loin sautées, les petites octaves des
	# seuils seulement si elles comptent ; mêmes cailloux et mêmes seuils que l'ancienne formule (vérifié ici par le calcul,
	# et point par point sur l'image par tools/mesure_sol.gd).
	check(shader_text.contains("if (from_center < sand_radius + 0.71) {") and shader_text.contains("float reach = best * 0.851;") and shader_text.contains("reach = best * size * 1.001;") and shader_text.contains("float d = length(q - c - drawn.rgb) / size;") and shader_text.contains("if (sum + 0.4301 <= low) { return 0.0; }"), "ground shader: beach edge, far gravel cells and small octaves only where they count (0.0.9.49)")
	# 0.0.9.55 (#406) : grains et cailloux plats lus dans deux petites images de hasard, toujours les mêmes, dans chaque matière.
	var ground: ShaderMaterial = TerrainMaterials.surface(true)
	var rock: ShaderMaterial = TerrainMaterials.surface()
	var grain: ImageTexture3D = ground.get_shader_parameter("grain_noise")
	var table: ImageTexture3D = ground.get_shader_parameter("pebble_table")
	check(grain != null and grain.get_width() == 32 and grain.get_depth() == 32 and table != null and table.get_width() == 64 and table.get_depth() == 64, "ground: the two small random images are there")
	check(rock.get_shader_parameter("grain_noise") == grain and rock.get_shader_parameter("pebble_table") == table, "ground: one pair of images for every material")
	check(shader_text.contains("return textureLod(grain_noise, (i + f + 0.5) / 32.0, 0.0).r;") and shader_text.contains("textureLod(pebble_table, (c + 0.5) / 64.0, 0.0)"), "ground shader reads its grain in the images")
	var draws := RandomNumberGenerator.new()
	draws.seed = 49
	var pebbles_same := true
	var steps_same := true
	var cells_read := 0
	for index in range(1500):
		var at := Vector3(draws.randf_range(-4000.0, 4000.0), draws.randf_range(-400.0, 400.0), draws.randf_range(-4000.0, 4000.0))
		var all_cells := _pebble_all(at)
		var near_first := _pebble_near(at)
		pebbles_same = pebbles_same and (is_equal_approx(all_cells[0], near_first[0]) and all_cells[1] == near_first[1] if all_cells[0] < 1.0 else near_first[0] == 1.0)
		cells_read += near_first[2]
		var spot := at * 0.05
		for limits: Vector2 in [Vector2(0.63, 0.81), Vector2(0.55, 0.8), Vector2(0.62, 0.85), Vector2(0.6, 0.7)]:
			steps_same = steps_same and absf(smoothstep(limits.x, limits.y, _fbm(spot)) - _fbm_step(limits.x, limits.y, spot)) < 0.000001
	check(pebbles_same and cells_read < 1500 * 12, "same pebbles as before on 1500 points, %.1f cells read out of 27" % (cells_read / 1500.0))
	check(steps_same, "same thresholds as before without the small octaves")
	# --- Fils de calcul : colonne oubliée une fois calculée ---
	var terrain := SmoothTerrain.new()
	terrain.setup(78, WorldScript.flat_spots(), Generation.defaults(), false)
	terrain.prepare_step(1 << 40)
	var before := terrain._heights.size()
	var result: Dictionary = TerrainWorkers._column(terrain, Vector2i(5, -3))
	check(result.heights.size() == 18 * 18 and terrain._heights.size() <= before + 40 and not terrain._surface_ys.has(Vector2i(5, -3)), "a worker copy forgets a column once computed (%d heights kept → %d)" % [before, terrain._heights.size()])
	check(TerrainWorkers.FORGET_AFTER == 40000, "worker copies empty their caches beyond 40 000 heights")
	# --- Cailloux : le tri court (0.0.9.53) garde les mêmes que la règle entière ---
	var stony := {}
	for found: Dictionary in terrain._all_mountains().slice(0, 12):
		for turn in range(5):
			stony[Vector2i(((found.center + Vector2.from_angle(turn * TAU / 5.0) * found.radius * (0.6 + 0.1 * turn)) / 8.0).floor())] = true
	for lake: Dictionary in terrain.all_lakes().slice(0, 12):
		for turn in range(3):
			stony[Vector2i(((lake.start + Vector2.from_angle(turn * TAU / 3.0) * (lake.radius + 2.0)) / 8.0).floor())] = true
	for index in range(60):
		stony[Vector2i(draws.randi_range(-48, 47), draws.randi_range(-48, 47))] = true
	var stones := 0
	var stones_wrong := 0
	for area: Vector2i in stony:
		var plain := _plain_pebbles(terrain, area)
		stones += plain.size()
		stones_wrong += 0 if terrain.pebbles_in_zone(area).filter(func(pebble: Dictionary) -> bool: return pebble.id.begins_with("c")) == plain else 1
	check(stones_wrong == 0 and stones > 300, "pebbles: the short sorting keeps the same ones (%d zones, %d pebbles, %d zones wrong)" % [stony.size(), stones, stones_wrong])
	# --- Dans le monde ---
	var fixture := "res://.godot/essais/tests/optimisation/optimisation.json"
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = Settings.new(fixture)
	app.catalog = Catalog.new(fixture + ".worlds")
	var made: Dictionary = app.catalog.create_world("Optimisation", "78")
	app.catalog.set_game_mode(made.id, Catalog.GAME_CREATIVE)
	root.add_child(app)
	current_scene = app
	await process_frame
	check(WorldScript.shadow_atlas == 2048, "the game applies the shadow map size of the settings (2048 in Balanced)")
	app.open_world(made.id)
	var world: Node3D = app.active_world
	world.finish_terrain()
	await process_frame
	# Fuite : une zone vide (haut dans le ciel) ne laisse plus d'objet jamais libéré.
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	for y in range(20, 30):
		world.rebuild_terrain_piece(Vector3i(0, y, 0))
	await process_frame
	check(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == orphans, "empty terrain zones leave no orphan object (%d → %d)" % [orphans, Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
	# Relevés du lointain : au-delà de 400, ceux loin de la vue sont oubliés.
	for index in range(world.FAR_SURVEYS_MAX + 20):
		world.far_surveys[Vector3i(500 + index, 500, 2)] = {"next": 0, "side": 1}
	var fresh := Vector2i(-3000, -3000)
	world._far_survey(fresh)
	var fakes_left: int = world.far_surveys.keys().filter(func(key: Vector3i): return key.x >= 500 and key.y == 500).size()
	check(fakes_left == 0 and world.far_surveys.size() < world.FAR_SURVEYS_MAX and world.far_surveys.has(Vector3i(fresh.x, fresh.y, int(world._far_cell(fresh)))), "far surveys: beyond 400, those far from the view are forgotten (%d kept, %d far ones left)" % [world.far_surveys.size(), fakes_left])
	# Diagnostic : masquer une sorte, couper un effet, essayer un réglage, tout remettre.
	var counts := Diagnostic.counts(world)
	check(counts.terrain > 0 and counts.herbe > 0 and counts.joueur > 0, "diagnostic: drawn things sorted (%s)" % str(counts))
	var shown_terrain: int = Diagnostic.sorted(world).terrain.filter(func(node): return node.visible).size()
	Diagnostic.show_sort(world, "terrain", false)
	var hidden_ok: bool = Diagnostic.sorted(world).terrain.all(func(node): return not node.visible)
	Diagnostic.set_effect(world, "brume", false)
	Diagnostic.set_effect(world, "sol_detaille", false)
	var effects_ok: bool = not world.environment.fog_enabled and world.TerrainMaterials.simple
	Diagnostic.restore_all(world)
	check(hidden_ok and effects_ok and Diagnostic.sorted(world).terrain.filter(func(node): return node.visible).size() == shown_terrain and world.environment.fog_enabled and not world.TerrainMaterials.simple, "diagnostic: hide, switch off, then everything back as before")
	check(Diagnostic.spot_target(world, "depart").size() == 2 and Diagnostic.spot_target(world, "foret").size() == 2 and Diagnostic.go_to_spot(world, "lac"), "diagnostic: measuring spots found (start, forest, lake)")
	# Console du Web : le script se charge et a ses commandes.
	var console: Script = load("res://scripts/diagnostic/web_diagnostic.gd")
	var methods := console.get_script_method_list().map(func(method): return method.name)
	check(["_help", "_go", "_hide", "_show", "_all", "_measure", "_state"].all(func(name): return name in methods), "Web measuring console: commands present")
	# --- Qualité conseillée sur un PC lent ---
	var hint: CanvasLayer = app.quality_hint
	check(hint != null and not hint.visible and not app.settings.quality_hint_done, "quality hint ready, not shown yet")
	check(not hint.decide(45.0), "a fast PC (45 images per second): no message")
	check(hint.decide(18.0) and hint.visible and paused and app.settings.quality_hint_done and FileAccess.get_file_as_string(app.settings.menus_path()).contains("\"qualite_conseillee\": true"), "a slow PC (18 images per second): the message, game paused, remembered in menus.json")
	check(hint.message.text.contains("18 images par seconde") and hint.keep_button.text == "Garder Équilibré", "message: measured speed and current quality")
	hint.choose(true)
	await process_frame
	check(app.settings.values.quality == "performance" and app.settings.values.shadow_size == "1024" and not paused and not hint.visible and WorldScript.shadow_atlas == 1024, "« Passer en Performance »: quality and shadow map 1024 applied, game resumed")
	check(not hint.decide(10.0) and Settings.new(fixture).quality_hint_done, "never twice (also after a restart)")
	app.return_to_worlds()
	# 0.0.9.20 (#327, D3) : de retour à l'accueil en qualité Performance : l'image figée, la 3D et la vitrine arrêtées ;
	# en Équilibré : de nouveau vivante.
	app.showcase.finish_building()
	for wait in range(app.HOME_FREEZE_WAIT + 3):
		await process_frame
	check(is_instance_valid(app.home_frozen) and app.home_frozen.texture is ViewportTexture and app.get_viewport().disable_3d and app.showcase.process_mode == Node.PROCESS_MODE_DISABLED, "D3: home in Performance: a frozen picture, 3D stopped")
	app.settings.values.quality = "balanced"
	await process_frame
	check(app.home_frozen == null and not app.get_viewport().disable_3d and app.showcase.process_mode == Node.PROCESS_MODE_INHERIT, "D3: in Balanced: the live showcase again")
	# 0.0.9.56 (#407) : en Équilibré, figé aussi si la carte graphique est lente (médiane au-delà de 20 ms), pour de bon.
	check(app.home_too_slow(PackedFloat32Array([33.0, 31.0, 35.0, 8.0, 34.0])) and not app.home_too_slow(PackedFloat32Array([6.0, 7.0, 90.0, 80.0, 6.5])) and not app.home_too_slow(PackedFloat32Array()), "home: slow or not by the median (a few slow frames decide nothing)")
	for wait in range(app.HOME_FREEZE_WAIT + app.HOME_MEASURES + 10):
		await process_frame
	check(app.home_frozen == null and not app.home_slow, "home in Balanced: alive as long as the graphics card has not proved slow")
	app.home_slow = true
	for wait in range(app.HOME_FREEZE_WAIT + 3):
		await process_frame
	check(is_instance_valid(app.home_frozen) and app.get_viewport().disable_3d, "home in Balanced on a slow graphics card: the frozen picture")
	check(app._home_freeze_view.size == app.get_window().size, "home: the frozen picture has the real size of the window")
	app._home_window_resized()
	check(app.home_frozen == null and app.home_slow, "home: window resized: alive again, the card still known as slow")
	for wait in range(app.HOME_FREEZE_WAIT + 3):
		await process_frame
	check(is_instance_valid(app.home_frozen), "home: frozen again at the new size, not measured again")
	app.settings.values.quality = "beauty"
	await process_frame
	check(app.home_frozen == null and not app.get_viewport().disable_3d, "home in Beauty: always alive")
	# 0.0.9.57 (#409) : ce que les menus préparent d'avance attend que le joueur ne fasse plus rien (une seule garde).
	var built := [0]
	app._last_action = -app.QUIET_MS
	app.show_page("settings")
	check(not app.quiet(), "opening a page: background work waits")
	app._last_action = -app.QUIET_MS
	var turn := InputEventMouseButton.new()
	turn.button_index = MOUSE_BUTTON_WHEEL_DOWN
	turn.pressed = true
	root.push_input(turn)
	check(not app.quiet(), "a click or the wheel: background work waits")
	app.showcase.build_queue.append(func(): built[0] += 1)
	for wait in range(5):
		app.note_action()
		await process_frame
	check(built[0] == 0 and app.showcase.build_queue.size() == 1, "the home world is not built while the player acts")
	app._last_action = -app.QUIET_MS
	for wait in range(3):
		await process_frame
	check(app.quiet() and built[0] == 1 and app.showcase.build_queue.is_empty(), "calm again: the home world goes on, nothing lost")
	app.show_page("home")
	app._last_action = -app.QUIET_MS
	app.settings.values.quality = "balanced"
	app.home_slow = false
	# 0.0.9.20 (#327, S5) : la photo floutée de la fabrication et de la pause, faite dans la carte graphique.
	var blurred: Texture2D = FrozenShot.take(root, root.get_texture(), 8)
	check(blurred is ViewportTexture and (blurred.get_meta("vue") as SubViewport).size == Vector2i(160, 90) and (blurred.get_meta("vue") as SubViewport).render_target_update_mode == SubViewport.UPDATE_ONCE, "S5: the blurred picture: an eighth of the screen, drawn once, never read back")
	FrozenShot.drop(blurred)
	check(not FileAccess.get_file_as_string("res://scripts/items/crafting_ui.gd").contains("get_image()") and not FileAccess.get_file_as_string("res://scripts/menus/app.gd").contains("get_image()"), "S5: crafting and pause never read the screen back")
	# 0.0.9.20 (#327, D1) : le premier menu n'attend plus le code du monde (lu en arrière-plan).
	var early := true
	var parts: Array = Array(DirAccess.get_files_at("res://scripts/menus/settings")).filter(func(file): return file.ends_with(".gd")).map(func(file): return "res://scripts/menus/settings/" + file)
	for path in parts + ["res://scripts/menus/app_base.gd", "res://scripts/menus/app.gd", "res://scripts/menus/app_settings.gd", "res://scripts/menus/app_controls.gd", "res://scripts/menus/app_launcher.gd", "res://scripts/menus/menu_showcase.gd"]:
		var source := FileAccess.get_file_as_string(path)
		if source.contains("preload(\"res://scenes/world.tscn\")") or source.contains("preload(\"res://scripts/world/world.gd\")"):
			early = false
	check(early and parts.size() == 10 and WorldScript.base_side() == Generation.half_zones() * 16 and WorldScript.sand_area() == roundi(PI * 2.6 * 2.6) and WorldScript.MAX_BUILD_HEIGHT == 25, "D1: no menu script preloads the world (world_basics.gd answers for it, same values)")
	# 0.0.9.20 (#327, P2) : un squelette au calme (respiration seule) : mis à jour une fois sur deux par le joueur.
	var rig: RefCounted = load("res://scripts/player/character_rig.gd").new()
	var calm: bool = rig.quiet()
	rig.gesture = "prendre"
	check(calm and not rig.quiet(), "P2: a rig at rest is « quiet », not during a gesture")
	for path in [fixture, fixture + ".worlds", old_fixture]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("RESULT: %d optimisation checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# --- Formules du shader du sol, avant et depuis la 0.0.9.49 ---
func _hash3(p: Vector3) -> float:
	p = Vector3(fposmod(p.x * 0.1031, 1.0), fposmod(p.y * 0.1031, 1.0), fposmod(p.z * 0.1031, 1.0))
	p += Vector3.ONE * p.dot(Vector3(p.y, p.z, p.x) + Vector3.ONE * 33.33)
	return fposmod((p.x + p.y) * p.z, 1.0)

func _noise3(p: Vector3) -> float:
	var i := p.floor()
	var f := p - i
	f = f * f * (Vector3.ONE * 3.0 - f * 2.0)
	var rows := []
	for corner in range(4):
		var base := i + Vector3(0.0, corner % 2, corner / 2)
		rows.append(lerpf(_hash3(base), _hash3(base + Vector3.RIGHT), f.x))
	return lerpf(lerpf(rows[0], rows[1], f.y), lerpf(rows[2], rows[3], f.y), f.z)

func _fbm(p: Vector3) -> float:
	return _noise3(p) * 0.57 + _noise3(p * 2.03 + Vector3.ONE * 11.7) * 0.28 + _noise3(p * 4.17 + Vector3.ONE * 31.2) * 0.15

func _fbm_step(low: float, high: float, p: Vector3) -> float:
	var sum := _noise3(p) * 0.57
	if sum + 0.4301 <= low:
		return 0.0
	sum += _noise3(p * 2.03 + Vector3.ONE * 11.7) * 0.28
	if sum + 0.1501 <= low:
		return 0.0
	if sum >= high:
		return 1.0
	return smoothstep(low, high, sum + _noise3(p * 4.17 + Vector3.ONE * 31.2) * 0.15)

func _pebble(q: Vector3, c: Vector3) -> float:
	var centre := c + Vector3(_hash3(c), _hash3(c + Vector3.ONE * 13.1), _hash3(c + Vector3.ONE * 27.7))
	return q.distance_to(centre) / (0.45 + _hash3(c + Vector3.ONE * 41.3) * 0.4)

# Avant : les 27 cases voisines. [distance, case]
func _pebble_all(q: Vector3) -> Array:
	var best := [9.0, q.floor()]
	for index in range(27):
		var c := q.floor() + Vector3(index / 9 - 1, index / 3 % 3 - 1, index % 3 - 1)
		var d := _pebble(q, c)
		if d < best[0]:
			best = [d, c]
	return best

# Depuis la 0.0.9.49 : les plus proches d'abord, les autres sautées. [distance, case, cases calculées]
func _pebble_near(q: Vector3) -> Array:
	var cell := q.floor()
	var inside := q - cell
	var near := Vector3(-1.0 if inside.x < 0.5 else 1.0, -1.0 if inside.y < 0.5 else 1.0, -1.0 if inside.z < 0.5 else 1.0)
	var best := [1.0, cell, 0]
	var order := [0.0, 1.0, -1.0]
	for index in range(27):
		var step_to := near * Vector3(order[index / 9], order[index / 3 % 3], order[index % 3])
		var far := (step_to - inside).max(inside - step_to - Vector3.ONE).max(Vector3.ZERO)
		if far.length() > best[0] * 0.851:
			continue
		var c := cell + step_to
		if far.length() > best[0] * (0.45 + _hash3(c + Vector3.ONE * 41.3) * 0.4) * 1.001:
			continue
		best[2] += 1
		var d := _pebble(q, c)
		if d < best[0]:
			best[0] = d
			best[1] = c
	return best
