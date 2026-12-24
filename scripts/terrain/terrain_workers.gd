extends RefCounted
# 0.0.8.13 « Plusieurs cœurs » (rapports de mesures Web, demande de l'utilisateur : aussi les PC bon marché) : les calculs du
# terrain faits sur d'autres cœurs. Chaque fil de calcul a SA copie du terrain (smooth_terrain.gd, même graine, mêmes
# options, préparée par lui-même : montagnes, lacs, rivières, grottes) : le terrain garde beaucoup de résultats en mémoire
# au fur et à mesure, deux fils ne doivent jamais écrire dans les mêmes. Le fil principal (celui des nœuds de Godot) envoie
# des travaux et reçoit des résultats (des nombres seulement : hauteurs, surfaces, relevés du lointain) ; il crée les
# maillages et les nœuds lui-même.
# Travaux : « colonne » (hauteurs du sol de la colonne, surfaces de ses zones qui ne sont pas plates, son herbe et ses
# cailloux ; seulement pour une colonne sans changement du joueur autour, la copie ne connaît que la graine),
# « lointain » (relevé d'un carré du lointain),
# « grotte » (0.0.8.95 : surfaces des zones de grotte d'une colonne, sans changement du joueur autour elle aussi).
# Même graine = même monde : mêmes fonctions, mêmes nombres (tests/workers_test.gd compare avec le fil principal).
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const TestTerrain = preload("res://scripts/terrain/test_terrain.gd")
const FarTerrain = preload("res://scripts/terrain/far_terrain.gd")
const TerrainMaterials = preload("res://scripts/terrain/terrain_materials.gd")
const WorldBasics = preload("res://scripts/world/world_basics.gd")

# Fils de calcul : sur PC, selon le nombre de cœurs (au moins 1, au plus 2 : il reste toujours le fil principal, le rendu et
# le son) ; sur le Web (export avec fils), 2. Mesuré (PC, marche en forêt, temps du jeu par image) : sans fils 13,9 ms,
# 2 fils 10,0 ms, 3 fils 14,4 ms (les fils qui font tourner le code du jeu se gênent entre eux et gênent le fil principal :
# mémoire et objets communs de Godot).
const MAX_WORKERS := 2
const WEB_WORKERS := 2
# Mémoire d'une copie : au-delà, ses hauteurs et sols déjà calculés sont oubliés (recalculés au besoin, mêmes nombres).
# 0.0.8.14 (rapport d'optimisation : 2 copies = 187 Mo à l'ouverture, et plus en explorant) : 40 000 (avant 150 000), et
# chaque colonne oubliée dès qu'elle est finie (elle n'est calculée qu'une fois ; seuls ses bords resservent à la voisine).
const FORGET_AFTER := 40000

# Propriétaire (monde, écran de chargement) : toujours appeler stop() avant de lâcher cet objet (les fils travaillent sur
# lui ; Godot n'accepte pas d'appel de fonction pendant sa libération).
# Mesures et tests : MULTICOEUR=0 (variable d'environnement) coupe les fils de calcul (comme avant 0.0.8.13).
static func available() -> bool:
	if OS.get_environment("MULTICOEUR") == "0":
		return false
	# Web : seulement l'export avec fils (SharedArrayBuffer sur la page) ; sans, tout reste sur le fil principal.
	if OS.has_feature("web"):
		return OS.has_feature("threads")
	return OS.get_processor_count() >= 2

static func worker_count() -> int:
	# Mesures : COEURS=n (variable d'environnement) impose le nombre de fils de calcul.
	if not OS.get_environment("COEURS").is_empty():
		return clampi(int(OS.get_environment("COEURS")), 1, 8)
	if OS.has_feature("web"):
		return WEB_WORKERS
	# Tests sans fenêtre (plusieurs à la fois sur la même machine, PC ou Action GitHub) : un seul fil de calcul chacun.
	if DisplayServer.get_name() == "headless":
		return 1
	return clampi(OS.get_processor_count() - 2, 1, MAX_WORKERS)

var _threads: Array[Thread] = []
var _lock := Mutex.new()
var _wake := Semaphore.new()
# Travaux en attente : les colonnes d'abord (le sol sous les pieds), puis les grottes, puis le lointain ; sous terre
# (caves_first), les grottes d'abord, comme dans le monde (world_terrain.gd _process_terrain_queue).
var _columns: Array = []
var _caves: Array = []
var _caves_first := false
var _far: Array = []
var _results: Array = []
var _stopping := false
var _ready := 0
var _busy := 0

# keep_plan (0.0.9.54, optimisation) : le premier fil garde aussi le plan de la graine pour la prochaine ouverture
# (smooth_terrain.gd, write_plan), au lieu du fil principal. Seulement demandé par l'écran de chargement : un monde ouvert
# directement (tests) n'écrit rien.
func start(terrain_seed: int, flat_spots: Array, options: Dictionary, count: int = worker_count(), keep_plan := false) -> void:
	for index in range(count):
		var thread := Thread.new()
		# Priorité basse : le fil principal (images, jeu) passe toujours avant, même sur un PC à 2 ou 4 cœurs.
		thread.start(_run.bind(terrain_seed, flat_spots.duplicate(true), options.duplicate(true), keep_plan and index == 0), Thread.PRIORITY_LOW)
		_threads.append(thread)

# Copies préparées (prêtes à calculer).
func ready_count() -> int:
	_lock.lock()
	var count := _ready
	_lock.unlock()
	return count

func is_ready() -> bool:
	return ready_count() > 0

# Travaux en attente ou en cours.
func pending_count() -> int:
	_lock.lock()
	var count := _columns.size() + _caves.size() + _far.size() + _busy
	_lock.unlock()
	return count

# urgent : avant les autres colonnes (le joueur attend au bord de celle-ci).
func add_column(column: Vector2i, urgent := false) -> void:
	_lock.lock()
	if urgent:
		_columns.push_front({"kind": "colonne", "column": column})
	else:
		_columns.append({"kind": "colonne", "column": column})
	_lock.unlock()
	_wake.post()

# Colonne sortie de la vue avant d'être commencée : retirée des travaux (vrai si elle y était encore).
func cancel_column(column: Vector2i) -> bool:
	_lock.lock()
	var found := -1
	for index in range(_columns.size()):
		if _columns[index].column == column:
			found = index
			break
	if found >= 0:
		_columns.remove_at(found)
	_lock.unlock()
	return found >= 0

# 0.0.8.95 (optimisation F1 : les grottes prenaient 1,5 ms à chaque image au fil principal) : les zones de grotte d'une
# colonne (toutes d'un coup : les hauteurs du sol de la colonne ne sont calculées qu'une fois).
func add_caves(column: Vector2i, zones: Array) -> void:
	_lock.lock()
	_caves.append({"kind": "grotte", "column": column, "zones": zones})
	_lock.unlock()
	_wake.post()

# Sous terre (vrai) : les grottes passent avant les colonnes.
func caves_first(first: bool) -> void:
	_lock.lock()
	_caves_first = first
	_lock.unlock()

# Grottes d'une colonne plus voulues avant d'être commencées : retirées des travaux (vrai si elles y étaient encore).
func cancel_caves(column: Vector2i) -> bool:
	_lock.lock()
	var found := -1
	for index in range(_caves.size()):
		if _caves[index].column == column:
			found = index
			break
	if found >= 0:
		_caves.remove_at(found)
	_lock.unlock()
	return found >= 0

func add_far(key: Vector3i, tile: Vector2i, cell: float) -> void:
	_lock.lock()
	_far.append({"kind": "lointain", "key": key, "tile": tile, "cell": cell})
	_lock.unlock()
	_wake.post()

# Résultats arrivés depuis le dernier appel (fil principal).
func take_results() -> Array:
	_lock.lock()
	var taken := _results
	_results = []
	_lock.unlock()
	return taken

# Arrêt (monde fermé) : les fils finissent leur travail en cours (ou leur préparation s'arrête à la prochaine tranche),
# puis s'arrêtent.
func stop() -> void:
	_lock.lock()
	_stopping = true
	_columns.clear()
	_caves.clear()
	_far.clear()
	_lock.unlock()
	for thread in _threads:
		_wake.post()
	for thread in _threads:
		if thread.is_started():
			thread.wait_to_finish()
	_threads.clear()

# --- Dans chaque fil de calcul ---

const PREPARE_SLICE_USEC := 20000

func _is_stopping() -> bool:
	_lock.lock()
	var stopping := _stopping
	_lock.unlock()
	return stopping

func _run(terrain_seed: int, flat_spots: Array, options: Dictionary, keep_plan: bool) -> void:
	var terrain: SmoothTerrain = TestTerrain.make(options)
	terrain.setup(terrain_seed, flat_spots, options, false)
	# 0.0.9.21 (#327, D2) : le plan de la graine, s'il est déjà gardé (sinon préparée ici, comme avant).
	terrain.read_plan()
	# Préparation par tranches : un monde fermé tout de suite n'attend pas toute la préparation.
	while not terrain.prepare_step(PREPARE_SLICE_USEC):
		if _is_stopping():
			return
	# Avant de calculer quoi que ce soit : le plan est l'état juste préparé (rien à écrire s'il vient d'être relu).
	if keep_plan and not _is_stopping():
		terrain.write_plan(true)
	_lock.lock()
	_ready += 1
	_lock.unlock()
	while true:
		_wake.wait()
		_lock.lock()
		if _stopping:
			_lock.unlock()
			break
		var job: Dictionary = {}
		if _caves_first and not _caves.is_empty():
			job = _caves.pop_front()
		elif not _columns.is_empty():
			job = _columns.pop_front()
		elif not _caves.is_empty():
			job = _caves.pop_front()
		elif not _far.is_empty():
			job = _far.pop_front()
		if not job.is_empty():
			_busy += 1
		_lock.unlock()
		if job.is_empty():
			continue
		var result: Dictionary
		match job.kind:
			"colonne":
				result = _column(terrain, job.column)
			"grotte":
				result = _cave_surfaces(terrain, job.column, job.zones)
			_:
				result = _far_survey(terrain, job)
		if terrain._heights.size() > FORGET_AFTER:
			_forget_all(terrain)
		_lock.lock()
		_busy -= 1
		if not _stopping:
			_results.append(result)
		_lock.unlock()

# Hauteurs de la colonne (les mêmes points que la file du terrain, world._terrain_step) et surfaces de ses zones.
static func _column(terrain: SmoothTerrain, column: Vector2i) -> Dictionary:
	var heights := {}
	var points: int = SmoothTerrain.POINTS + 2
	for x in range(points):
		for z in range(points):
			var point := Vector2i(column.x * SmoothTerrain.POINTS - 1 + x, column.y * SmoothTerrain.POINTS - 1 + z)
			heights[point] = terrain.ground_height(point)
	var surfaces := {}
	var zones: Array = terrain.surface_zones(column, column).keys()
	for zone: Vector3i in zones:
		if not terrain.is_flat(zone):
			surfaces[zone] = terrain.zone_surface(zone)
	# 0.0.9.53 (optimisation) : l'herbe et les cailloux de la graine aussi, avant d'oublier les hauteurs et les sols de la
	# colonne (avant : le fil principal les recalculait tous juste après, seulement pour eux).
	var result := {"kind": "colonne", "column": column, "heights": heights, "zones": zones, "surfaces": surfaces, "pebbles": terrain.pebbles_in_zone(column)}
	# 0.0.9.54 (défaut corrigé) : pas l'herbe des tout premiers mondes (sans réglages de génération) : au bord
	# de leurs déserts, la réponse est gardée par carré de 50 cm, celle du premier point demandé (is_desert). Ici, le sol la
	# demandait avant l'herbe : l'herbe n'était plus la même. Le fil principal la fait, comme avant.
	if not terrain.generation_options.is_empty():
		result.lawn = _lawn(terrain, column)
	terrain.forget_column(column)
	terrain._surface_ys.erase(column)
	return result

# L'herbe de la graine sur cette colonne (TerrainMaterials.lawn_buffer ; vide : aucune) : celle de world_terrain.gd
# _rebuild_lawn_tile là où le joueur n'a rien changé.
static func _lawn(terrain: SmoothTerrain, column: Vector2i) -> PackedFloat32Array:
	var checks: int = terrain.grass_checks(column)
	if checks == SmoothTerrain.GRASS_NONE:
		return PackedFloat32Array()
	var skip := _no_grass.bind(terrain, checks) if checks != 0 else Callable()
	return TerrainMaterials.lawn_buffer(column, {}, terrain._seed, WorldBasics.SAND_CENTER, WorldBasics.SAND_RADIUS, skip, terrain.height_at)

static func _no_grass(at: Vector3, terrain: SmoothTerrain, checks: int) -> bool:
	return terrain.grass_blocked(Vector2i(roundi(at.x / SmoothTerrain.STEP), roundi(at.z / SmoothTerrain.STEP)), Vector2(at.x, at.z), checks)

# Surfaces des zones de grotte d'une colonne (le même calcul que la file des grottes du monde, surface_job.gd).
static func _cave_surfaces(terrain: SmoothTerrain, column: Vector2i, zones: Array) -> Dictionary:
	var surfaces := {}
	for zone: Vector3i in zones:
		surfaces[zone] = terrain.zone_surface(zone)
	terrain.forget_column(column)
	terrain._surface_ys.erase(column)
	return {"kind": "grotte", "column": column, "surfaces": surfaces}

static func _far_survey(terrain: SmoothTerrain, job: Dictionary) -> Dictionary:
	var survey := FarTerrain.new_survey(job.tile, job.cell)
	FarTerrain.advance(terrain, survey, 1 << 62)
	return {"kind": "lointain", "key": job.key, "survey": survey}

static func _forget_all(terrain: SmoothTerrain) -> void:
	terrain._heights.clear()
	terrain._soils.clear()
	terrain._snow.clear()
	terrain._lifts.clear()
	terrain._desert_columns.clear()
	terrain._needle_columns.clear()
	terrain._surface_ys.clear()
