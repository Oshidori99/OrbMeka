extends SceneTree
# Chantier d'optimisation (après 0.0.8.89) : UNE mesure de tout le jeu, rejouable : toujours le même monde, le même trajet,
# les mêmes endroits, pour comparer avant / après chaque lot. Lancée par tools/mesurer.ps1 (qui surveille la mémoire du
# processus et range le résultat dans docs/mesures/). À la main, AVEC fenêtre, hors de l'écran :
#   & '<Godot>' --path . --position 20000,20000 --resolution 1920x1080 --script res://tools/mesure_tout.gd
# Variables : QUALITE (ultra, performance, balanced, beauty, magnificent ; défaut balanced), GRAINE (défaut 3463503054), IMAGES (images par
# mesure à l'arrêt, défaut 60), LIMITE (images par seconde au plus pendant l'ouverture, le trajet, le vol et les actions,
# défaut 60 : celle du jeu), ETAPES (liste parmi trajet, vol, endroits, jeu, actions ; défaut : toutes ; l'accueil et
# l'ouverture se font toujours), SORTIE (fichier de résultat, chemin complet).
# Résultat : des lignes « clé = nombre », l'unité dans la clé (_ms, _s, _mo, _ips = images par seconde) : deux résultats se
# comparent ligne à ligne (tools/mesurer.ps1 -Comparer). Les étapes :
#   accueil    le menu : création, première image, images ;
#   ouverture  un monde neuf par l'écran de chargement (deux fois : à froid, puis à chaud), jusqu'à tout construit ;
#   trajet     du départ à la forêt puis au lac, au sol, 10 cm par image : images lentes (et la tâche en cause), tâches ;
#   vol        8 s à 15 m/s : le monde suit-il ?
#   endroits   départ, forêt, lac, rivière : ce que coûte chaque sorte de chose et chaque effet (carte graphique,
#              processeur), en les cachant à tour de rôle, et ce que ferait gagner chaque réglage plus léger ;
#              (0.0.9.50 : et la même vue avec l'heure qui avance, comme en jeu : « jour_qui_avance ») ;
#   jeu        à l'arrêt en forêt : le calcul du jeu, tâche par tâche (monde) et script par script (coupés à tour de rôle) ;
#   actions    inventaire, fabrication, carte, carnet, sauvegarde, creuser, poser, couper un arbre : le temps de l'appel
#              et la plus longue image ensuite.
# Le jour est figé (lumière toujours pareille), le son coupé, la souris et le clavier jamais pris. Une étape qui plante ou
# dure trop est notée « echec » et la mesure continue. Les anciens outils (mesure_perf, mesure_ouverture, mesure_gpu,
# mesure_memoire, mesure_coupe, mesure_physique) restent pour creuser un point précis.
const Generation = preload("res://scripts/terrain/world_generation.gd")
const UserSettings = preload("res://scripts/menus/user_settings.gd")
const Essais = preload("res://tools/essais.gd")
const Diagnostic = preload("res://scripts/diagnostic/diagnostic.gd")
const TreeParts = preload("res://scripts/nature/tree_parts.gd")
const Trees = preload("res://scripts/nature/trees.gd")

# Réglages plus légers essayés à chaque endroit (scripts/diagnostic/diagnostic.gd).
const VARIANTS := ["ciel_fixe", "ombres_2048", "ombres_1024", "ombres_1_niveau", "sans_anticrenelage", "anticrenelage_leger", "resolution_75", "resolution_75_nette", "sol_uni", "arbres_28m", "ombres_arbres_proches", "ombres_sans_arbres"]
# Image lente : plus de deux images à 60 par seconde.
const SLOW_MS := 33.4
const ROUTE_STEP := 0.1
const ROUTE_MAX := 450.0
# Étape sans aucune image attendue pendant ce temps : plantée (une image seule peut durer longtemps sur un PC lent).
const STAGE_SILENCE_MSEC := 60000

var frames := 60
var limit := 60
# Limite d'images par seconde en cours (0 : aucune), remise à chaque image (le jeu la règle lui-même en ouvrant un monde).
var cap := 0
var quality := "balanced"
var seed_text := "3463503054"
var wanted: Array = []
var out_path := ""
var lines := PackedStringArray()
var app: Control
var world: Node3D
var fixture := ""
var stage_done := false
var stage_limit_msec := 900000
var unbuilt_frames := 0
# Dernière image attendue par une étape (ms) : une étape plantée (erreur de script) n'en attend plus.
var beat_msec := 0

# Temps des scripts du jeu : deux sondes, la première et la dernière à tourner à chaque image et à chaque pas de physique ;
# le temps entre les deux est celui de tous les scripts (_process, _physics_process) et des animations. Les moniteurs de
# Godot (TIME_PROCESS, TIME_PHYSICS_PROCESS) ne donnent que le pire temps de la dernière seconde, rendu compris.
var script_usec := 0
var script_start := 0
var physics_usec := 0
var physics_start := 0

class Probe extends Node:
	var main: Object
	var first := false

	func _process(_delta: float) -> void:
		if first:
			main.script_start = Time.get_ticks_usec()
		else:
			main.script_usec += Time.get_ticks_usec() - main.script_start

	func _physics_process(_delta: float) -> void:
		if first:
			main.physics_start = Time.get_ticks_usec()
		else:
			main.physics_usec += Time.get_ticks_usec() - main.physics_start

func _add_probe(first: bool) -> void:
	var probe := Probe.new()
	probe.main = self
	probe.first = first
	probe.name = "SondeDebut" if first else "SondeFin"
	probe.process_mode = Node.PROCESS_MODE_ALWAYS
	probe.process_priority = -1000000 if first else 1000000
	probe.process_physics_priority = probe.process_priority
	root.add_child(probe)

func _initialize() -> void:
	_add_probe(true)
	_add_probe(false)
	process_frame.connect(_every_frame)
	# Fenêtre de mesure : ne prend jamais le clavier ni la souris de l'utilisateur, et ne fait aucun bruit.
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
	if Engine.max_fps != cap:
		Engine.max_fps = cap

func _env(name: String, fallback: String) -> String:
	var value := OS.get_environment(name)
	return fallback if value.is_empty() else value

func report(key: String, value: Variant) -> void:
	var text := str(snappedf(value, 0.01)) if value is float else str(value)
	print("MESURE %s = %s" % [key, text])
	lines.append("%s = %s" % [key, text])

func flush() -> void:
	if out_path.is_empty():
		return
	var file := FileAccess.open(out_path, FileAccess.WRITE)
	if file != null:
		file.store_string("\n".join(lines) + "\n")
		file.close()

func _compat() -> bool:
	return RenderingServer.get_current_rendering_method() == "gl_compatibility"

# Une image. Toutes les attentes des étapes passent par ici : le battement dit que l'étape vit encore.
func _frame() -> void:
	beat_msec = Time.get_ticks_msec()
	await process_frame
	beat_msec = Time.get_ticks_msec()

func _wait(count: int) -> void:
	for index in range(count):
		await _frame()

# 0.0.9.21 : shaders préparés (pipelines) jusqu'ici, par sorte ; une image gelée (plus de 150 ms) dit combien elle en a
# préparé (« gel_N ») : le gel vient-il d'une préparation de shader ?
const FREEZE_MS := 150.0
const PIPELINE_KINDS := {"dessin": Performance.PIPELINE_COMPILATIONS_DRAW, "modele": Performance.PIPELINE_COMPILATIONS_MESH, "surface": Performance.PIPELINE_COMPILATIONS_SURFACE, "variante": Performance.PIPELINE_COMPILATIONS_SPECIALIZATION, "interface": Performance.PIPELINE_COMPILATIONS_CANVAS}

func _pipelines() -> Dictionary:
	var counts := {}
	for kind: String in PIPELINE_KINDS:
		counts[kind] = int(Performance.get_monitor(PIPELINE_KINDS[kind]))
	return counts

func _pipeline_text(before: Dictionary) -> String:
	var now := _pipelines()
	var parts := []
	for kind: String in now:
		var made: int = now[kind] - int(before.get(kind, 0))
		if made > 0:
			parts.append("%s %d" % [kind, made])
	return "shaders préparés : " + (", ".join(parts) if not parts.is_empty() else "aucun")

# --- Mesures de base ---

# « count » images : la durée de chacune, et en moyenne les scripts du jeu (à chaque image, et à chaque pas de physique), le
# rendu côté processeur, la carte graphique, les dessins, les triangles. on_frame(index) : appelé avant chaque image (déplacer le joueur). watch : garde
# les images lentes avec les deux tâches du monde les plus longues de cette image.
func sample(count: int, on_frame: Callable = Callable(), watch := false) -> Dictionary:
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	var times := PackedFloat32Array()
	var sums := {"scripts_ms": 0.0, "scripts_physique_ms": 0.0, "rendu_processeur_ms": 0.0, "carte_graphique_ms": 0.0, "dessins": 0.0, "triangles": 0.0, "objets_dessines": 0.0}
	var slow := []
	var before := {}
	var freezes := []
	var pipes := _pipelines()
	script_usec = 0
	physics_usec = 0
	var last := Time.get_ticks_usec()
	for index in range(count):
		if on_frame.is_valid():
			on_frame.call(index)
		if watch:
			before = _totals()
		await _frame()
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		times.append(ms)
		sums.scripts_ms += script_usec / 1000.0
		sums.scripts_physique_ms += physics_usec / 1000.0
		script_usec = 0
		physics_usec = 0
		sums.rendu_processeur_ms += RenderingServer.viewport_get_measured_render_time_cpu(viewport) + RenderingServer.get_frame_setup_time_cpu()
		sums.carte_graphique_ms += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		sums.dessins += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		sums.triangles += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		sums.objets_dessines += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		if watch and ms > SLOW_MS:
			slow.append([ms, index, _culprits(before)])
		if ms > FREEZE_MS:
			freezes.append([ms, index, _pipeline_text(pipes)])
		pipes = _pipelines()
	for key in sums:
		sums[key] /= maxf(count, 1)
	return {"times": times, "sums": sums, "slow": slow, "freezes": freezes}

func stats(prefix: String, data: Dictionary) -> void:
	var times: PackedFloat32Array = data.times
	if times.is_empty():
		return
	var sorted := times.duplicate()
	sorted.sort()
	var total := 0.0
	var over_17 := 0
	var over_33 := 0
	var over_50 := 0
	for value in times:
		total += value
		over_17 += 1 if value > 17.5 else 0
		over_33 += 1 if value > SLOW_MS else 0
		over_50 += 1 if value > 50.0 else 0
	var count := times.size()
	report(prefix + ".images", count)
	report(prefix + ".moyenne_ips", 1000.0 * count / maxf(total, 0.001))
	report(prefix + ".image_mediane_ms", float(sorted[count / 2]))
	report(prefix + ".image_95_sur_100_ms", float(sorted[mini(int(count * 0.95), count - 1)]))
	report(prefix + ".image_99_sur_100_ms", float(sorted[mini(int(count * 0.99), count - 1)]))
	report(prefix + ".image_la_plus_longue_ms", float(sorted[count - 1]))
	report(prefix + ".images_plus_de_17_ms", over_17)
	report(prefix + ".images_plus_de_33_ms", over_33)
	report(prefix + ".images_plus_de_50_ms", over_50)
	for key in data.sums:
		report("%s.%s" % [prefix, key], float(data.sums[key]))
	# Les images les plus lentes, et les tâches du monde en cause.
	var slow: Array = data.slow
	slow.sort_custom(func(a, b): return a[0] > b[0])
	for index in range(mini(slow.size(), 8)):
		report("%s.image_lente_%d" % [prefix, index + 1], "%.1f ms, image %d : %s" % [slow[index][0], slow[index][1], slow[index][2]])
	var freezes: Array = data.get("freezes", [])
	for index in range(mini(freezes.size(), 6)):
		report("%s.gel_%d" % [prefix, index + 1], "%.0f ms, image %d : %s" % freezes[index])

# Temps total de chaque tâche du monde jusqu'ici (chronomètre du monde : world.gd _process_measured).
func _totals() -> Dictionary:
	var result := {}
	for name in world.perf:
		result[name] = world.perf[name].total
	return result

func _culprits(before: Dictionary) -> String:
	var spent := []
	for name in world.perf:
		var ms: float = world.perf[name].total - float(before.get(name, 0.0))
		if ms > 1.0:
			spent.append([ms, name])
	spent.sort_custom(func(a, b): return a[0] > b[0])
	var parts := []
	for entry in spent.slice(0, 3):
		parts.append("%s %.1f ms" % [entry[1], entry[0]])
	return ", ".join(parts) if not parts.is_empty() else "aucune tâche du monde (rendu, physique ou autre script)"

# count : nombre d'images de la mesure (0 : inconnu), pour donner aussi le temps de chaque tâche par image. Certaines
# tâches sont des parts d'une autre : « terrain_file », « arbres_file » et « lointain » sont dans « travail_de_fond » ;
# « grottes », « fils_… » et « terrain_… » dans « terrain_file » ; « arbres_… », « herbe », « plantes » et « batons » dans
# « arbres_file » ; « objets_… » dans « colonne_objets » ; « geste_… », « coupe_… » et « pose_… » : un geste du joueur.
func _tasks(prefix: String, count := 0) -> void:
	var names: Array = world.perf.keys()
	names.sort_custom(func(a, b): return world.perf[a].total > world.perf[b].total)
	for name in names:
		var entry: Dictionary = world.perf[name]
		report("%s.tache.%s.total_ms" % [prefix, name], float(entry.total))
		if count > 0:
			report("%s.tache.%s.par_image_ms" % [prefix, name], float(entry.total) / count)
		report("%s.tache.%s.la_plus_longue_ms" % [prefix, name], float(entry.max))
		if int(entry.lentes) > 0:
			report("%s.tache.%s.fois_plus_de_20_ms" % [prefix, name], int(entry.lentes))

func _mo(monitor: int) -> float:
	return Performance.get_monitor(monitor) / 1048576.0

func _memory(prefix: String) -> void:
	report("memoire.%s.godot_mo" % prefix, _mo(Performance.MEMORY_STATIC))
	report("memoire.%s.video_mo" % prefix, _mo(Performance.RENDER_VIDEO_MEM_USED))
	report("memoire.%s.textures_mo" % prefix, _mo(Performance.RENDER_TEXTURE_MEM_USED))
	report("memoire.%s.tampons_mo" % prefix, _mo(Performance.RENDER_BUFFER_MEM_USED))
	report("memoire.%s.objets" % prefix, int(Performance.get_monitor(Performance.OBJECT_COUNT)))
	report("memoire.%s.ressources" % prefix, int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)))
	report("memoire.%s.noeuds" % prefix, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
	report("memoire.%s.noeuds_orphelins" % prefix, int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)))

# Tout construit autour du joueur : files vides et nombre de dessins stable pendant 30 images (40 s au plus).
func _wait_built() -> bool:
	await _wait(20)
	var start := Time.get_ticks_msec()
	var same := 0
	var last := -1.0
	while Time.get_ticks_msec() - start < 40000:
		await _frame()
		var draws := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		same = same + 1 if draws == last and Diagnostic.built(world) else 0
		last = draws
		if same >= 30:
			return true
	return false

# Colonnes à 2 zones ou moins du joueur, affichées mais pas encore construites.
func _unbuilt_near() -> int:
	var here: Vector2i = world._player_column()
	var unbuilt := 0
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			var column := here + Vector2i(dx, dz)
			if world.shown_columns.has(column) and not world.built_columns.has(column):
				unbuilt += 1
	return unbuilt

# Moyennes à l'arrêt sur « frames » images (après 6 images d'attente).
func _measure() -> Dictionary:
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	await _wait(6)
	var result := {"carte_graphique_ms": 0.0, "rendu_processeur_ms": 0.0, "image_ms": 0.0, "dessins": 0.0, "triangles": 0.0}
	var start := Time.get_ticks_usec()
	for index in range(frames):
		await _frame()
		result.carte_graphique_ms += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		result.rendu_processeur_ms += RenderingServer.viewport_get_measured_render_time_cpu(viewport)
		result.dessins += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		result.triangles += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	result.image_ms = (Time.get_ticks_usec() - start) / 1000.0
	for key in result:
		result[key] /= frames
	return result

# 0.0.9.2 : familles simulées autour du joueur, modèles animés et dessins en série.
func _animal_counts(prefix: String) -> void:
	var manager = world.animals
	if manager == null:
		return
	report("%s.animaux.familles_proches" % prefix, manager.near.size())
	report("%s.animaux.familles_lointaines" % prefix, manager.far.size())
	if manager.view != null:
		report("%s.animaux.animes" % prefix, manager.view.animated_count())
		report("%s.animaux.en_serie" % prefix, manager.view.series_count())

# 0.0.9.2 (#324, #159) : le pire cas prévu du rendu « B » : 20 écureuils devant le joueur, de 6 à 25 m (16 animés avec leur
# squelette, les autres en série). Leur vie et leur dessin côté scripts (tâche « animaux »), puis l'écart d'image avec
# les mêmes cachés (carte graphique, rendu côté processeur, dessins, triangles).
func _animals() -> void:
	var manager = world.animals
	if manager == null or manager.families.is_empty() or manager.view == null:
		report("animaux.echec", "aucun animal dans ce monde")
		return
	world.player.set_physics_process(false)
	var here: Vector3 = world.player.global_position
	var forward: Vector3 = -world.player.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	# Assez de familles proches pour 20 animaux : la simulation proche élargie de 4 zones en 4 zones, le temps de la mesure.
	var kept_zones: int = manager.near_zones
	while true:
		manager._update_levels()
		var available := 0
		for family in manager.near:
			available += family.members.size()
		if available >= 20 or manager.near_zones >= 96:
			break
		manager.near_zones += 4
	report("animaux.simulation_proche_zones", manager.near_zones)
	var moved := []
	for family in manager.near:
		if moved.size() >= 20:
			break
		for animal in family.members:
			var rank := moved.size()
			var at: Vector3 = here + forward.rotated(Vector3.UP, (rank % 5 - 2) * 0.16) * (6.0 + (rank / 5) * 6.0 + (rank % 5) * 0.4)
			moved.append([animal, animal.position, family])
			animal.position = Vector3(at.x, manager._floor(at.x, at.z), at.z)
			animal.heading = atan2(here.x - at.x, here.z - at.z)
			animal.state = [0, 1, 4][rank % 3]
			animal.time_left = 600.0
			animal.speed = 0.0
			animal.fleeing = false
			animal.leaping = false
	manager.view._wait = 0.0
	await _wait(30)
	report("animaux.places_devant_le_joueur", moved.size())
	_animal_counts("animaux")
	world.perf = {}
	world.perf_on = true
	var data: Dictionary = await sample(frames * 2)
	world.perf_on = false
	stats("animaux", data)
	if world.perf.has("animaux"):
		report("animaux.vie_et_dessin_scripts_par_image_ms", float(world.perf.animaux.total) / (frames * 2))
		report("animaux.vie_et_dessin_scripts_la_plus_longue_ms", float(world.perf.animaux.max))
	var with: Dictionary = await _measure()
	Diagnostic.show_sort(world, "animaux", false)
	var without: Dictionary = await _measure()
	Diagnostic.show_sort(world, "animaux", true)
	var again: Dictionary = await _measure()
	for key in with:
		report("animaux.cout_du_dessin.%s" % key, (float(with[key]) + float(again[key])) * 0.5 - float(without[key]))
	# Remis où ils étaient.
	for entry: Array in moved:
		entry[0].position = entry[1]
		entry[0].time_left = 0.5
	manager.near_zones = kept_zones
	manager._update_levels()

# Scripts du jeu par image (image et physique, ms), à l'arrêt (les deux sondes).
func _measure_cpu() -> float:
	await _wait(6)
	script_usec = 0
	physics_usec = 0
	for index in range(frames):
		await _frame()
	return (script_usec + physics_usec) / 1000.0 / frames

# --- Déroulement ---

func _run() -> void:
	quality = _env("QUALITE", "balanced")
	seed_text = _env("GRAINE", "3463503054")
	frames = maxi(int(_env("IMAGES", "60")), 10)
	limit = maxi(int(_env("LIMITE", "60")), 0)
	wanted = Array(_env("ETAPES", "").split(",", false))
	out_path = OS.get_environment("SORTIE")
	report("outil", "mesure_tout 1")
	report("version", str(ProjectSettings.get_setting("application/config/version", "?")))
	report("date", Time.get_datetime_string_from_system(false, true))
	report("carte", RenderingServer.get_video_adapter_name())
	report("rendu", RenderingServer.get_current_rendering_method())
	if RenderingServer.has_method("get_current_rendering_driver_name"):
		report("pilote", str(RenderingServer.call("get_current_rendering_driver_name")))
	report("processeur", "%s (%d fils)" % [OS.get_processor_name(), OS.get_processor_count()])
	report("qualite", quality)
	report("ombre_sous_terre", _env("OMBRE_SOUS_TERRE", "celle de la qualité"))
	report("fenetre", "%d x %d" % [root.size.x, root.size.y])
	report("graine", seed_text)
	report("images_par_mesure", frames)
	report("limite_images_par_seconde", limit)
	await _stage("accueil", _home, true)
	await _stage("ouverture", _opening, true)
	await _stage("trajet", _route)
	await _stage("vol", _flight)
	await _stage("endroits", _spots)
	await _stage("jeu", _game)
	await _stage("actions", _actions)
	# Les images à comparer : seulement si l'étape est demandée (ETAPES=images).
	if "images" in wanted:
		await _stage("images", _images)
	# La preuve « même image » d'une optimisation du sol : seulement si demandée (ETAPES=preuve).
	if "preuve" in wanted:
		await _stage("preuve", _proof)
	await _finish()

# Une étape : lancée à part et attendue (15 min au plus) ; si elle plante (erreur de script : plus aucune image attendue
# pendant 60 s) ou dure trop, elle est notée et la mesure continue avec la suivante.
func _stage(name: String, body: Callable, always := false) -> void:
	if not always and not wanted.is_empty() and not name in wanted:
		return
	if not always and not is_instance_valid(world):
		report("etape.%s.echec" % name, "pas de monde ouvert")
		return
	var start := Time.get_ticks_msec()
	stage_done = false
	beat_msec = start
	_stage_body(body)
	while not stage_done and Time.get_ticks_msec() - start < stage_limit_msec and Time.get_ticks_msec() - beat_msec < STAGE_SILENCE_MSEC:
		await process_frame
	report("etape.%s.duree_s" % name, (Time.get_ticks_msec() - start) / 1000.0)
	if not stage_done:
		report("etape.%s.echec" % name, "pas finie (erreur de script ou trop longue) : voir la sortie d'erreurs")
	cap = 0
	if is_instance_valid(world):
		world.perf_on = false
		Diagnostic.restore_all(world)
	flush()

func _stage_body(body: Callable) -> void:
	await body.call()
	stage_done = true

# Accueil : la scène des menus, sa première image, puis 300 images (la vitrine se construit derrière).
func _home() -> void:
	var start := Time.get_ticks_usec()
	var scene: PackedScene = load("res://scenes/main.tscn")
	report("accueil.scene_lue_ms", (Time.get_ticks_usec() - start) / 1000.0)
	var made := Time.get_ticks_usec()
	# Réglages et mondes à part (jamais ceux du joueur) ; effacés à la fin.
	# 0.0.8.115 (#315) : ses fichiers d'essai dans res://.godot/essais/mesure-tout/ (tools/essais.gd), effacés à la fin.
	fixture = Essais.dossier("mesure-tout").path_join("essai.json")
	app = scene.instantiate()
	app.settings = UserSettings.new(fixture)
	# Jamais le message « qualité conseillée » (il met le jeu en pause sur un PC lent).
	app.settings.quality_hint_done = true
	app.catalog = load("res://scripts/world/world_catalog.gd").new(fixture + ".worlds")
	app.settings.values.merge(UserSettings.preset_values(quality, _compat()), true)
	app.settings.values.quality = quality
	# Essai (mesurer.ps1 -OmbreSousTerre) : un autre niveau d'« Ombre sous terre » que celui de la qualité.
	if _env("OMBRE_SOUS_TERRE", "") in UserSettings.CHOICES.underground_shade.options:
		app.settings.values.underground_shade = _env("OMBRE_SOUS_TERRE", "")
	root.add_child(app)
	report("accueil.creation_ms", (Time.get_ticks_usec() - made) / 1000.0)
	await _wait(2)
	report("accueil.premiere_image_ms", (Time.get_ticks_usec() - start) / 1000.0)
	var data: Dictionary = await sample(300)
	stats("accueil", data)
	report("accueil.etapes_lentes_de_la_vitrine", app.showcase.slow_steps.size())
	_memory("accueil")
	# L'accueil au calme : la vitrine finie et les modèles d'arbres préparés d'avance (un par image, app.gd) ; 90 s au plus.
	while (not app.showcase.build_queue.is_empty() or not app.trees_read or not Trees._warm_list.is_empty()) and Time.get_ticks_usec() - start < 90_000_000:
		await _frame()
	report("accueil.tout_pret_s", (Time.get_ticks_usec() - start) / 1_000_000.0)
	await _wait(10)
	var calm: Dictionary = await sample(120)
	stats("accueil_au_calme", calm)
	_memory("accueil_au_calme")

# Ouverture : un monde neuf, deux fois (à froid, puis à chaud : modèles et shaders déjà prêts).
func _opening() -> void:
	var item: Dictionary = app.catalog.create_world("Mesure", seed_text, "default", false, Generation.defaults())
	# Toujours le jour : la lumière (et les ombres) pareilles d'une mesure à l'autre, quelle que soit sa durée.
	app.catalog.set_time_option(item.id, "day_cycle", "day")
	# 0.0.9.21 (D2) : « à froid » = première ouverture : aucun plan de graine gardé ; « à chaud » le relit.
	load("res://scripts/terrain/smooth_terrain.gd").forget_plans()
	await _open_once("ouverture_a_froid", item.id)
	if wanted.is_empty() or "ouverture" in wanted:
		app.return_to_worlds()
		await _wait(30)
		_memory("retour_accueil")
		await _open_once("ouverture_a_chaud", item.id)

func _open_once(prefix: String, id: String) -> void:
	cap = limit
	var start := Time.get_ticks_usec()
	app.open_world_loading(id)
	var last := start
	var seed_done := 0
	var world_made := 0
	var worst := 0.0
	var frozen := 0
	var freezes := []
	var pipes := _pipelines()
	while (not is_instance_valid(app.active_world) or app.page != "playing") and Time.get_ticks_usec() - start < 90_000_000:
		await _frame()
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		if (now - last) / 1000.0 > FREEZE_MS:
			freezes.append([(now - last) / 1000.0, freezes.size(), _pipeline_text(pipes)])
		pipes = _pipelines()
		# L'écran de chargement avance par étapes de 100 ms : gel au-delà de 250 ms.
		frozen += 1 if now - last > 250000 else 0
		last = now
		if seed_done == 0 and app.loading_ready:
			seed_done = now
		if world_made == 0 and is_instance_valid(app.active_world):
			world_made = now
			app.active_world.perf = {}
			app.active_world.perf_on = true
	var shown := Time.get_ticks_usec()
	world = app.active_world
	if not is_instance_valid(world) or app.page != "playing":
		report(prefix + ".echec", "le monde ne s'est pas ouvert en 90 s")
		return
	report(prefix + ".total_s", (shown - start) / 1_000_000.0)
	report(prefix + ".graine_s", (seed_done - start) / 1_000_000.0)
	report(prefix + ".monde_cree_s", (world_made - seed_done) / 1_000_000.0)
	report(prefix + ".derriere_l_ecran_s", (shown - world_made) / 1_000_000.0)
	report(prefix + ".image_la_plus_longue_ms", worst)
	report(prefix + ".gels_plus_de_250_ms", frozen)
	for index in range(mini(freezes.size(), 6)):
		report("%s.gel_%d" % [prefix, index + 1], "%.0f ms, gel %d : %s" % freezes[index])
	report(prefix + ".colonnes_construites", world.built_columns.size())
	report(prefix + ".colonnes_affichees", world.shown_columns.size())
	# Après l'affichage : le reste de la vue se construit en jouant (60 s au plus).
	var after := PackedFloat32Array()
	var same := 0
	var draws_before := -1.0
	var steady_from := shown
	last = Time.get_ticks_usec()
	while Time.get_ticks_usec() - shown < 60_000_000:
		await _frame()
		var now := Time.get_ticks_usec()
		after.append((now - last) / 1000.0)
		last = now
		var draws := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var steady: bool = draws == draws_before and Diagnostic.built(world)
		if steady and same == 0:
			steady_from = now
		same = same + 1 if steady else 0
		draws_before = draws
		if same >= 30:
			break
	world.perf_on = false
	report(prefix + ".tout_construit_s", (Time.get_ticks_usec() - start) / 1_000_000.0)
	# Le même sans les 30 images de vérification (1,5 s à 20 images par seconde, 0,5 s à 60) : pour comparer deux cartes.
	report(prefix + ".construit_s", (steady_from - start) / 1_000_000.0)
	report(prefix + ".tout_construit", 1 if same >= 30 else 0)
	var slow := 0
	var longest := 0.0
	for value in after:
		slow += 1 if value > 50.0 else 0
		longest = maxf(longest, value)
	report(prefix + ".en_jouant.image_la_plus_longue_ms", longest)
	report(prefix + ".en_jouant.images_plus_de_50_ms", slow)
	report(prefix + ".fils_de_calcul", world.terrain_workers.ready_count() if world.terrain_workers != null else 0)
	report(prefix + ".zones_faites_par_les_fils", world.worker_built)
	_tasks(prefix)
	_memory(prefix)

# Trajet : départ → forêt → bord du lac, au sol, 10 cm par image (6 m/s à 60 images par seconde), même chemin à chaque fois.
func _route() -> void:
	var player: CharacterBody3D = world.player
	player.set_physics_process(false)
	var stops: Array = []
	for name in ["depart", "foret", "lac"]:
		var target: Array = Diagnostic.spot_target(world, name)
		if not target.is_empty():
			stops.append(target[0])
	if stops.size() < 2:
		report("trajet.echec", "endroits introuvables")
		return
	var lengths: Array = [0.0]
	for index in range(1, stops.size()):
		lengths.append(float(lengths[index - 1]) + (stops[index - 1] as Vector2).distance_to(stops[index]))
	var total: float = minf(lengths[-1], ROUTE_MAX)
	var count := int(total / ROUTE_STEP)
	report("trajet.longueur_m", total)
	unbuilt_frames = 0
	var walk := func(index: int) -> void:
		if index > 0 and _unbuilt_near() > 0:
			unbuilt_frames += 1
		var done: float = index * ROUTE_STEP
		var part := 1
		while part < stops.size() - 1 and float(lengths[part]) < done:
			part += 1
		var from: Vector2 = stops[part - 1]
		var to: Vector2 = stops[part]
		var at: Vector2 = from.lerp(to, clampf((done - float(lengths[part - 1])) / maxf(float(lengths[part]) - float(lengths[part - 1]), 0.001), 0.0, 1.0))
		player.global_position = Vector3(at.x, world.terrain.height_at(at.x, at.y) + 0.05, at.y)
		var direction := (to - from).normalized()
		player.rotation.y = atan2(-direction.x, -direction.y)
		player.camera.rotation.x = -0.12
	walk.call(0)
	await _wait_built()
	cap = limit
	world.perf = {}
	world.perf_on = true
	var data: Dictionary = await sample(count, walk, true)
	world.perf_on = false
	stats("trajet", data)
	report("trajet.images_avec_une_colonne_proche_pas_finie", unbuilt_frames)
	report("trajet.file_terrain_a_la_fin", world.terrain_queue.size())
	report("trajet.file_arbres_a_la_fin", world.tree_queue.size())
	report("trajet.file_lointain_a_la_fin", world.far_queue.size())
	report("trajet.file_herbe_a_la_fin", world.detail_queue.size())
	report("trajet.file_grottes_a_la_fin", world.cave_queue.size())
	_tasks("trajet", count)
	_memory("apres_trajet")

# Vol : 8 s à 15 m/s (temps réel), 6 m au-dessus du sol, à travers le monde : suit-il ?
func _flight() -> void:
	var player: CharacterBody3D = world.player
	player.set_physics_process(false)
	var from := Vector2(player.global_position.x, player.global_position.z)
	# Vers l'autre côté du centre du monde (ou vers l'est, si on est près du centre).
	var direction := (-from).normalized() if from.length() > 60.0 else Vector2(1, 0)
	player.rotation.y = atan2(-direction.x, -direction.y)
	cap = limit
	world.perf = {}
	world.perf_on = true
	var times := PackedFloat32Array()
	var unbuilt := 0
	var unbuilt_most := 0
	var bare := 0
	var freezes := []
	var pipes := _pipelines()
	var start := Time.get_ticks_usec()
	var before_tasks := _totals()
	var last := start
	while Time.get_ticks_usec() - start < 8_000_000:
		var at: Vector2 = from + direction * 15.0 * ((Time.get_ticks_usec() - start) / 1_000_000.0)
		player.global_position = Vector3(at.x, world.terrain.height_at(at.x, at.y) + 6.0, at.y)
		await _frame()
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		if (now - last) / 1000.0 > FREEZE_MS:
			freezes.append([(now - last) / 1000.0, times.size() - 1, _pipeline_text(pipes) + " ; " + _culprits(before_tasks)])
		pipes = _pipelines()
		before_tasks = _totals()
		last = now
		var near := _unbuilt_near()
		unbuilt += 1 if near > 0 else 0
		unbuilt_most = maxi(unbuilt_most, near)
		# Vide : colonne autour couverte ni par le terrain détaillé ni par le lointain.
		var here: Vector2i = world._player_column()
		var empty := false
		for dx in range(-2, 3):
			for dz in range(-2, 3):
				var spot := here + Vector2i(dx, dz)
				if not world.built_columns.has(spot) and not world.far_tiles.has(world.FarTerrain.tile_of(spot)):
					empty = true
		bare += 1 if empty else 0
	world.perf_on = false
	stats("vol", {"times": times, "sums": {}, "slow": [], "freezes": freezes})
	report("vol.images_avec_une_colonne_proche_pas_finie", unbuilt)
	report("vol.colonnes_proches_pas_finies_au_plus", unbuilt_most)
	report("vol.images_avec_du_vide", bare)
	_tasks("vol", times.size())
	var built: bool = await _wait_built()
	report("vol.tout_construit_ensuite", 1 if built else 0)
	_memory("apres_vol")

# Endroits : à chacun, les images avec tout, puis ce que coûte chaque sorte de chose et chaque effet (cachés à tour de
# rôle), puis ce que ferait gagner chaque réglage plus léger. Chaque essai est comparé à la moyenne des deux mesures
# « avec tout » qui l'entourent (la carte graphique change de vitesse d'elle-même).
func _spots() -> void:
	world.player.set_physics_process(false)
	cap = 0
	for spot in Diagnostic.SPOTS:
		var prefix := "endroit.%s" % spot
		if not Diagnostic.go_to_spot(world, spot):
			report(prefix + ".echec", "introuvable dans ce monde")
			continue
		var ready: bool = await _wait_built()
		report(prefix + ".tout_construit", 1 if ready else 0)
		var data: Dictionary = await sample(frames * 2)
		stats(prefix, data)
		# 0.0.9.50 : le même endroit avec l'heure qui avance, comme en jeu (partout ailleurs, le jour est figé à midi) : ce que
		# coûte un soleil qui bouge (reflets du ciel, lumière, horloge).
		world.normal_time = 720.0
		world.day_cycle = "cycle"
		stats(prefix + ".jour_qui_avance", await sample(frames * 2))
		world.day_cycle = "day"
		await _wait(20)
		var counts: Dictionary = Diagnostic.counts(world)
		for sort in counts:
			report("%s.choses.%s" % [prefix, sort], int(counts[sort]))
		var trials := []
		for sort in Diagnostic.SORTS:
			trials.append(["cout_" + sort, func(): Diagnostic.show_sort(world, sort, false), func(): Diagnostic.show_sort(world, sort, true)])
		for effect in Diagnostic.EFFECTS:
			trials.append(["cout_" + effect, func(): Diagnostic.set_effect(world, effect, false), func(): Diagnostic.set_effect(world, effect, true)])
		for variant in VARIANTS:
			trials.append(["gain_" + variant, func(): Diagnostic.set_effect(world, variant, false), func(): Diagnostic.set_effect(world, variant, true)])
		var base: Dictionary = await _measure()
		for trial in trials:
			(trial[1] as Callable).call()
			var without: Dictionary = await _measure()
			(trial[2] as Callable).call()
			var again: Dictionary = await _measure()
			for key in base:
				report("%s.%s.%s" % [prefix, trial[0], key], (float(base[key]) + float(again[key])) * 0.5 - float(without[key]))
			base = again
		Diagnostic.restore_all(world)
		flush()

# Jeu : à l'arrêt en forêt, le joueur vivant (sa physique tourne), 60 images par seconde : les tâches du monde, puis chaque
# script qui tourne à chaque image coupé à tour de rôle (ce qu'il coûte), et les animations.
func _game() -> void:
	if not Diagnostic.go_to_spot(world, "foret"):
		report("jeu.echec", "forêt introuvable")
		return
	await _wait_built()
	world.player.set_physics_process(true)
	cap = limit
	await _wait(60)
	# Juste arrivé : les grottes sous le joueur se calculent encore (file à part, jamais attendue par « tout construit »).
	report("jeu.en_arrivant.file_grottes", world.cave_queue.size())
	world.perf = {}
	world.perf_on = true
	var arriving: Dictionary = await sample(frames * 3)
	stats("jeu.en_arrivant", arriving)
	world.perf_on = false
	_tasks("jeu.en_arrivant", frames * 3)
	# Puis vraiment au calme : plus rien à calculer, grottes comprises (120 s au plus).
	var waited := Time.get_ticks_msec()
	while not world.cave_queue.is_empty() and Time.get_ticks_msec() - waited < 120000:
		await _frame()
	report("jeu.attente_des_grottes_s", (Time.get_ticks_msec() - waited) / 1000.0)
	report("jeu.file_grottes", world.cave_queue.size())
	await _wait(30)
	world.perf = {}
	world.perf_on = true
	var data: Dictionary = await sample(frames * 3)
	stats("jeu", data)
	world.perf_on = false
	_tasks("jeu", frames * 3)
	# 0.0.9.2 (#324, #159) : les animaux autour pendant cette mesure (leur vie : tâche « animaux » ci-dessus).
	_animal_counts("jeu")
	await _animals()
	# Relire depuis la carte graphique (un modèle d'arbre, puis l'image de l'écran) : le jeu attend alors qu'elle ait fini
	# toutes ses images en cours. Cinq fois chacun, dix images entre deux.
	var model: ArrayMesh = Trees.mesh(0, 3, false, 0)
	var read_model := []
	var read_screen := []
	for index in range(5):
		await _wait(10)
		var read_at := Time.get_ticks_usec()
		model.surface_get_arrays(0)
		read_model.append((Time.get_ticks_usec() - read_at) / 1000.0)
		await _wait(10)
		read_at = Time.get_ticks_usec()
		root.get_texture().get_image()
		read_screen.append((Time.get_ticks_usec() - read_at) / 1000.0)
	report("jeu.relire_un_modele.le_plus_court_ms", float(read_model.min()))
	report("jeu.relire_un_modele.le_plus_long_ms", float(read_model.max()))
	report("jeu.relire_l_ecran.le_plus_court_ms", float(read_screen.min()))
	report("jeu.relire_l_ecran.le_plus_long_ms", float(read_screen.max()))
	report("jeu.physique.objets_actifs", int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)))
	report("jeu.physique.paires_en_contact", int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)))
	report("jeu.physique.iles", int(Performance.get_monitor(Performance.PHYSICS_3D_ISLAND_COUNT)))
	# Nœuds du monde par sorte (les 14 plus nombreuses).
	var classes := {}
	var all: Array = world.find_children("*", "", true, false)
	for node: Node in all:
		classes[node.get_class()] = int(classes.get(node.get_class(), 0)) + 1
	report("jeu.noeuds.total", all.size())
	var names: Array = classes.keys()
	names.sort_custom(func(a, b): return classes[a] > classes[b])
	for name in names.slice(0, 14):
		report("jeu.noeuds.%s" % name, int(classes[name]))
	# Scripts qui tournent à chaque image (sauf le monde lui-même, mesuré tâche par tâche) et animations.
	var groups := {}
	var running: Array = app.find_children("*", "", true, false)
	running.push_front(app)
	for node: Node in running:
		var key := ""
		var script: Script = node.get_script()
		if script != null and (node.is_processing() or node.is_physics_processing()):
			key = "script." + script.resource_path.get_file().get_basename()
		elif node is AnimationMixer and (node as AnimationMixer).active:
			key = "animations"
		if key.is_empty() or node == world:
			continue
		groups[key] = groups.get(key, []) + [node]
	var keys: Array = groups.keys()
	keys.sort()
	var base: float = await _measure_cpu()
	report("jeu.calcul_par_image_ms", base)
	for key in keys:
		var before := []
		for node: Node in groups[key]:
			if node is AnimationMixer and key == "animations":
				before.append([node, true, false])
				(node as AnimationMixer).active = false
			else:
				before.append([node, node.is_processing(), node.is_physics_processing()])
				node.set_process(false)
				node.set_physics_process(false)
		var without: float = await _measure_cpu()
		for entry in before:
			if not is_instance_valid(entry[0]):
				continue
			if entry[0] is AnimationMixer and key == "animations":
				(entry[0] as AnimationMixer).active = true
			else:
				(entry[0] as Node).set_process(entry[1])
				(entry[0] as Node).set_physics_process(entry[2])
		var again: float = await _measure_cpu()
		report("jeu.%s.cout_ms" % key, (base + again) * 0.5 - without)
		report("jeu.%s.noeuds" % key, (groups[key] as Array).size())
		base = again
	world.player.set_physics_process(false)

# Images (seulement si demandée, ETAPES=images) : à chaque endroit, la même vue aujourd'hui, puis avec chaque réglage plus
# léger, pour juger à l'œil ce qu'il change (tableau des idées : « sacrifices », avant / après), sans l'interface. Par
# endroit : la vue entière réduite de moitié (<endroit>_vue.jpg) et, par réglage, une bande du milieu de l'image à sa
# vraie taille (bords, détails du sol) : aujourd'hui en haut, avec le réglage en bas (<endroit>_<réglage>.jpg).
# Dossier : DOSSIER_IMAGES (chemin complet), sinon docs/mesures/images (pas envoyé sur GitHub : celles qu'on garde
# sont copiées à la main dans docs/idees/images/optimisation).
const IMAGE_TRIALS := [["sol_simple", "sol_detaille"], ["sans_anticrenelage", "sans_anticrenelage"],
	["anticrenelage_leger", "anticrenelage_leger"], ["resolution_75", "resolution_75"], ["resolution_75_nette", "resolution_75_nette"],
	["sans_ombres", "ombres"], ["ombres_1024", "ombres_1024"], ["ombres_sans_arbres", "ombres_sans_arbres"], ["arbres_28m", "arbres_28m"]]
const IMAGE_GAP := 6

func _images() -> void:
	var folder := _env("DOSSIER_IMAGES", ProjectSettings.globalize_path("res://docs/mesures/images"))
	DirAccess.make_dir_recursive_absolute(folder)
	report("images.dossier", folder)
	cap = limit
	var saved := 0
	for spot in ["depart", "foret", "lac"]:
		if not Diagnostic.go_to_spot(world, spot):
			continue
		await _wait_built()
		var before: Image = await _shot("")
		if before == null:
			continue
		# La bande du milieu : la moitié de la largeur, le tiers de la hauteur.
		var size := Vector2i(before.get_width() / 2, before.get_height() / 3)
		var band := Rect2i((before.get_width() - size.x) / 2, (before.get_height() - size.y) / 2, size.x, size.y)
		var view: Image = before.duplicate()
		view.resize(before.get_width() / 2, before.get_height() / 2, Image.INTERPOLATE_LANCZOS)
		view.save_jpg("%s/%s_vue.jpg" % [folder, spot], 0.88)
		for trial in IMAGE_TRIALS:
			var after: Image = await _shot(trial[1])
			if after == null:
				continue
			var pair := Image.create(size.x, size.y * 2 + IMAGE_GAP, false, Image.FORMAT_RGB8)
			pair.fill(Color.WHITE)
			pair.blit_rect(before, band, Vector2i.ZERO)
			pair.blit_rect(after, band, Vector2i(0, size.y + IMAGE_GAP))
			pair.save_jpg("%s/%s_%s.jpg" % [folder, spot, trial[0]], 0.95)
			saved += 1
	report("images.faites", saved)

# La vue du monde sans l'interface, avec un réglage plus léger (ou aucun) ; tout est remis ensuite. Le message « Cliquez
# dans le jeu » (la souris n'est jamais capturée pendant une mesure) est rendu transparent : l'accueil le remontre à
# chaque image.
func _shot(effect: String) -> Image:
	Diagnostic.show_sort(world, "interface", false)
	var hint: Control = app.click_hint
	if is_instance_valid(hint):
		hint.modulate.a = 0.0
	if not effect.is_empty():
		Diagnostic.set_effect(world, effect, false)
	await _wait(16)
	var shot: Image = root.get_texture().get_image()
	Diagnostic.restore_all(world)
	if is_instance_valid(hint):
		hint.modulate.a = 1.0
	await _wait(4)
	if shot == null or shot.is_empty():
		return null
	shot.convert(Image.FORMAT_RGB8)
	return shot

# Preuve (seulement si demandée, ETAPES=preuve ; 0.0.8.90) : le sol seul (tout le reste caché), enregistré sans perte
# (.png) aux 4 endroits, puis au départ avec un tas de chaque matière posé devant soi et un trou (terre posée, pierre,
# Roche-mère, sable, argile, boue, neige, gravier, calcaire, charbon, silex, aiguilles : toutes les parties du shader du
# sol). Lancée avant puis après un changement du shader (DOSSIER_IMAGES : un dossier pour chaque), les deux dossiers se
# comparent point par point avec tools/compare_images.gd : « même image » se prouve au lieu de se juger à l'œil.
func _proof() -> void:
	var folder := _env("DOSSIER_IMAGES", ProjectSettings.globalize_path("res://docs/mesures/images/preuve"))
	DirAccess.make_dir_recursive_absolute(folder)
	report("preuve.dossier", folder)
	cap = limit
	var saved := 0
	# Le joueur ne bouge plus (au lac il flottait : la vue changeait d'une fois à l'autre).
	world.player.set_physics_process(false)
	for spot in Diagnostic.SPOTS:
		if not Diagnostic.go_to_spot(world, spot):
			continue
		await _wait_built()
		var shot: Image = await _ground_shot()
		if shot != null and shot.save_png("%s/%s_sol.png" % [folder, spot]) == OK:
			saved += 1
	if Diagnostic.go_to_spot(world, "depart"):
		await _wait_built()
		_proof_piles()
		world.player.camera.rotation.x = -0.5
		# La matière posée finit de tomber (sable, terre) avant l'image.
		await _wait(240)
		await _wait_built()
		var piles: Image = await _ground_shot()
		if piles != null and piles.save_png("%s/matieres_sol.png" % folder) == OK:
			saved += 1
	world.player.set_physics_process(true)
	report("preuve.images", saved)

# Un tas de chaque matière (1 m de côté, 1,5 m de haut) sur deux rangs devant le joueur, et un trou de 1,5 m.
func _proof_piles() -> void:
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

# Le sol seul : toutes les autres sortes cachées (elles bougent : herbe, eau), sans l'interface ; tout est remis ensuite.
func _ground_shot() -> Image:
	for sort in Diagnostic.SORTS:
		if sort != "terrain":
			Diagnostic.show_sort(world, sort, false)
	var hint: Control = app.click_hint
	if is_instance_valid(hint):
		hint.modulate.a = 0.0
	await _wait(16)
	var shot: Image = root.get_texture().get_image()
	Diagnostic.restore_all(world)
	if is_instance_valid(hint):
		hint.modulate.a = 1.0
	await _wait(4)
	if shot == null or shot.is_empty():
		return null
	shot.convert(Image.FORMAT_RGB8)
	return shot

# Une action : le temps de l'appel, puis la plus longue image (celle de l'appel comprise).
func _action(name: String, action: Callable, after := 20) -> void:
	await _frame()
	var at := Time.get_ticks_usec()
	action.call()
	report("action.%s.appel_ms" % name, (Time.get_ticks_usec() - at) / 1000.0)
	var worst := 0.0
	var last := at
	for index in range(after):
		await _frame()
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
	report("action.%s.image_la_plus_longue_ms" % name, worst)

# Dix gestes sur le terrain (creuser ou poser), chacun à un autre endroit : le joueur tourne d'un dixième de tour à chaque
# geste et regarde le sol à 1,3 m devant lui (jamais à ses pieds : poser y est refusé, et un trou déjà fait ne se
# recreuse pas toujours).
func _terrain_action(name: String, add: bool) -> void:
	var player: CharacterBody3D = world.player
	var spent := []
	var worst := 0.0
	var nothing := 0
	var refused := 0
	var why := ""
	var turn := player.rotation.y
	world.perf = {}
	world.perf_on = true
	for index in range(10):
		player.rotation.y = turn + TAU * index / 10.0
		player.camera.rotation.x = -0.9
		await _frame()
		await physics_frame
		var hit: Dictionary = player.get_target()
		if hit.is_empty():
			nothing += 1
			continue
		var last := Time.get_ticks_usec()
		var done: bool = world.sculpt(hit, add)
		if done:
			spent.append((Time.get_ticks_usec() - last) / 1000.0)
		else:
			refused += 1
			why = str(world.notice)
		for wait in range(6):
			await _frame()
			var now := Time.get_ticks_usec()
			worst = maxf(worst, (now - last) / 1000.0)
			last = now
	player.rotation.y = turn
	world.perf_on = false
	_tasks("action.%s" % name)
	report("action.%s.gestes_faits" % name, spent.size())
	report("action.%s.gestes_sans_rien_vise" % name, nothing)
	report("action.%s.gestes_refuses" % name, refused)
	if not why.is_empty():
		report("action.%s.dernier_refus" % name, why)
	if spent.is_empty():
		return
	var total := 0.0
	for value in spent:
		total += value
	report("action.%s.appel_moyen_ms" % name, total / spent.size())
	report("action.%s.appel_le_plus_long_ms" % name, float(spent.max()))
	# Le premier geste à part (il prépare souvent quelque chose : un son, un aspect), puis les suivants.
	report("action.%s.premier_appel_ms" % name, float(spent[0]))
	if spent.size() > 1:
		report("action.%s.appel_moyen_ensuite_ms" % name, (total - float(spent[0])) / (spent.size() - 1))
		report("action.%s.appel_le_plus_long_ensuite_ms" % name, float(spent.slice(1).max()))
	report("action.%s.image_la_plus_longue_ms" % name, worst)

func _actions() -> void:
	if not Diagnostic.go_to_spot(world, "foret"):
		report("action.echec", "forêt introuvable")
		return
	await _wait_built()
	var player: CharacterBody3D = world.player
	player.set_physics_process(false)
	cap = limit
	await _wait(30)
	for turn in ["1re_fois", "2e_fois"]:
		await _action("inventaire_%s" % turn, func(): world.open_inventory())
		await _action("inventaire_fermer_%s" % turn, func(): world.close_inventory(false))
	for turn in ["1re_fois", "2e_fois"]:
		await _action("fabrication_%s" % turn, func(): world.open_crafting())
		await _action("fabrication_fermer_%s" % turn, func(): world.close_crafting(false))
	for turn in ["1re_fois", "2e_fois"]:
		await _action("carte_%s" % turn, func(): world.open_map())
		await _action("carte_fermer_%s" % turn, func(): world.close_map(false))
	for turn in ["1re_fois", "2e_fois"]:
		await _action("carnet_%s" % turn, func(): world.open_notebook())
		await _action("carnet_fermer_%s" % turn, func(): world.close_notebook(false))
	await _action("sauvegarde", func(): world.save_now())
	# Le terrain : regard vers le sol.
	player.camera.rotation.x = -1.35
	await _wait(10)
	await _terrain_action("creuser", false)
	await _terrain_action("poser", true)
	await _action("sauvegarde_apres_terrain", func(): world.save_now())
	player.camera.rotation.x = -0.12
	# Couper un arbre : le plus proche (colonne du joueur, puis celles autour).
	var tree: Node3D = null
	var here: Vector2i = world._player_column()
	for ring in range(0, 3):
		for dx in range(-ring, ring + 1):
			for dz in range(-ring, ring + 1):
				if tree != null or maxi(absi(dx), absi(dz)) != ring:
					continue
				for node in world.column_objects.get(here + Vector2i(dx, dz), []):
					if is_instance_valid(node) and node.is_in_group("trees") and node.has_meta("kind") and int(node.get_meta("part", 0)) == 0:
						tree = node
						break
	if tree == null:
		report("action.couper.echec", "pas d'arbre près de l'endroit")
		return
	var at := Time.get_ticks_usec()
	var skeleton: Dictionary = TreeParts.skeleton(int(tree.get_meta("kind")), int(tree.get_meta("size")), int(tree.get_meta("form")))
	report("action.couper.squelette_ms", (Time.get_ticks_usec() - at) / 1000.0)
	var trunk := 0
	for number in range(skeleton.pieces.size()):
		if skeleton.pieces[number].root and skeleton.pieces[number].length > skeleton.pieces[trunk].length:
			trunk = number
	var cut: float = minf(skeleton.pieces[trunk].length * 0.4, 1.4)
	var position: Vector3 = tree.global_position
	# La coupe, puis 300 images : le morceau tombe, se pose (images lentes notées avec la tâche en cause).
	await _frame()
	world.perf = {}
	world.perf_on = true
	var cut_at := Time.get_ticks_usec()
	world.cut_wood(tree, trunk, cut, position)
	report("action.couper.appel_ms", (Time.get_ticks_usec() - cut_at) / 1000.0)
	var falling: Dictionary = await sample(300, Callable(), true)
	world.perf_on = false
	stats("action.couper.ensuite", falling)
	_tasks("action.couper")
	_memory("apres_actions")

func _finish() -> void:
	if is_instance_valid(app) and is_instance_valid(app.active_world):
		_memory("fin_en_jeu")
		var at := Time.get_ticks_usec()
		app.return_to_worlds()
		report("fermeture.retour_aux_mondes_ms", (Time.get_ticks_usec() - at) / 1000.0)
		await _wait(30)
		_memory("fin_accueil")
	if is_instance_valid(app):
		root.remove_child(app)
		app.queue_free()
		await _wait(3)
	_clean()
	report("fini", 1)
	flush()
	quit(0)

# Les fichiers de cette mesure (res://.godot/essais/mesure-tout/), et seulement eux.
func _clean() -> void:
	if not fixture.is_empty():
		Essais.effacer("mesure-tout")
