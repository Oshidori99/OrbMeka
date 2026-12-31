extends RefCounted
# L'arrivée dans un monde (0.1.4.1, #373, demandes de l'utilisateur) : la barre n'attend que les zones tout autour du joueur (NEAR_REVEAL_ZONES) ; le reste se
# construit pendant qu'il joue, d'abord là où il regarde, derrière une brume qui recule à mesure (world.gd : _step_arrival ; world_base.gd : _update_fog).
# Seulement ce qui manquait à l'arrivée : ce qu'on découvre ensuite en avançant vient comme toujours. Tout est là : cet objet s'en va, et le brouillard est de
# nouveau celui des réglages, au nombre près.
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const FarTerrain = preload("res://scripts/terrain/far_terrain.gd")

# Dans le dos, une zone compte pour le double de sa distance : construite après, et cachée d'un peu plus près. Devant, jusqu'à 66° de chaque côté : sa distance.
const BEHIND := 2.0
const SEEN := 0.4
# La brume, tout près, commence à cette part de sa distance (au loin : comme le brouillard des réglages) ; elle ne vient jamais plus près que NEAREST m.
const BEGINS := 0.55
const NEAREST := 14.0
# Part de la brume dans le ciel quand elle est tout près.
const SKY := 0.85
# Elle recule de OPEN_SPEED m/s au moins, de plus en plus vite au loin ; elle revient (en se retournant) à CLOSE_SPEED m/s.
const OPEN_SPEED := 14.0
const OPEN_SHARE := 1.1
const CLOSE_SPEED := 90.0
# Regardé dix fois par seconde ; rangé de nouveau quand le regard tourne d'un sixième de tour, au plus trois fois par seconde.
const LOOK_EVERY := 0.1
const SORT_EVERY := 0.35
const TURNED := 0.5
# Jamais plus longtemps, même si une zone ne vient pas.
const LONGEST := 90.0

var world: Node3D
# Ce qui manquait à l'arrivée : colonnes, puis carrés du lointain, les premiers à venir d'abord.
var columns: Array = []
var tiles: Array = []
# Jusqu'où l'on voit (m), et jusqu'où tout est construit.
var shown := NEAREST
var clear := NEAREST
# L'horizon devant soi avant les zones dans le dos (world.gd, _process_background_work).
var far_turn := false
var _wait := 0.0
var _sort_wait := 0.0
var _sorted_look := Vector2.ZERO
var _sorted_center := Vector2i(999999, 0)
var _age := 0.0

func _init(of: Node3D) -> void:
	world = of
	# Lues une fois : emmené loin d'un coup en forêt, des centaines d'arbres attendent encore (15 ms à chercher chaque colonne parmi eux).
	var waiting := {}
	for entry: Array in world.tree_queue:
		waiting[entry[0]] = true
	for column: Vector2i in world.detail_queue:
		waiting[column] = true
	for column: Vector2i in world.shown_columns:
		if not world.built_columns.has(column) or waiting.has(column):
			columns.append(column)
	tiles = world.far_queue.duplicate()
	if not is_done():
		_sort()
		_measure()
		shown = clear

func is_done() -> bool:
	return columns.is_empty() and tiles.is_empty() or _age > LONGEST

# --- Ce qui manque encore ---

# Une colonne est là avec son sol, ses arbres, son herbe et ses plantes ; sortie de la vue, elle ne compte plus.
func _column_done(column: Vector2i) -> bool:
	if not world.shown_columns.has(column):
		return true
	if not world.built_columns.has(column) or world.detail_queue.has(column):
		return false
	return not world.tree_queue.any(func(entry: Array) -> bool: return entry[0] == column)

func _tile_done(tile: Vector2i) -> bool:
	return world.far_cells.has(tile) or not world.far_queue.has(tile)

# Le regard à plat ; nul en regardant vers le bas ou vers le haut : on voit tout autour.
func look() -> Vector2:
	var ahead: Vector3 = -world.player.camera.global_transform.basis.z
	var flat := Vector2(ahead.x, ahead.z)
	return flat.normalized() if flat.length() > 0.5 else Vector2.ZERO

# Ce qu'une place compte : sa distance devant soi, jusqu'à BEHIND fois plus dans le dos.
static func weight(toward: Vector2, ahead: Vector2) -> float:
	if ahead == Vector2.ZERO or toward.length_squared() < 0.0001:
		return 1.0
	return lerpf(1.0, BEHIND, clampf((SEEN - toward.normalized().dot(ahead)) / (1.0 + SEEN), 0.0, 1.0))

# Ce que compte un carré de « side » mètres vu d'ici ; l'horizon ne se voit qu'au bord des zones construites (area), et pas du tout dessous (INF).
static func rank(place: Vector2i, side: float, eye: Vector2, ahead: Vector2, area := Rect2()) -> float:
	var low := Vector2(place) * side
	var far := eye.distance_to(Vector2(clampf(eye.x, low.x, low.x + side), clampf(eye.y, low.y, low.y + side)))
	if area.has_area():
		if area.encloses(Rect2(low, Vector2.ONE * side)):
			return INF
		far = maxf(far, minf(minf(eye.x - area.position.x, area.end.x - eye.x), minf(eye.y - area.position.y, area.end.y - eye.y)))
	return far * weight(low + Vector2.ONE * side * 0.5 - eye, ahead)

# Les premiers à venir d'abord (tri des nombres par Godot).
static func ordered(list: Array, side: float, eye: Vector2, ahead: Vector2, area := Rect2()) -> Array:
	var keys := PackedInt64Array()
	keys.resize(list.size())
	for index in range(list.size()):
		keys[index] = (int(minf(rank(list[index], side, eye, ahead, area), 99999.0) * 100.0) << 20) | index
	keys.sort()
	var result := []
	result.resize(list.size())
	for index in range(keys.size()):
		result[index] = list[keys[index] & 0xFFFFF]
	return result

func _eye() -> Vector2:
	return Vector2(world.player.position.x, world.player.position.z)

# Ce qui manque, et la file du terrain : dans le même ordre. La colonne en tête, si le joueur attend à son bord, y revient d'elle-même (ground_ready).
func _sort() -> void:
	_sort_wait = SORT_EVERY
	_sorted_look = look()
	_sorted_center = world.view_center
	var eye := _eye()
	columns = ordered(columns, SmoothTerrain.ZONE_SIZE, eye, _sorted_look)
	tiles = ordered(tiles, FarTerrain.TILE_METERS, eye, _sorted_look, world.near_area)
	world.terrain_queue = ordered(world.terrain_queue, SmoothTerrain.ZONE_SIZE, eye, _sorted_look)
	world.far_queue = ordered(world.far_queue, FarTerrain.TILE_METERS, eye, _sorted_look, world.near_area)

# Le sol visé, jusqu'où porte sa main (20 m en Créatif) : ses zones passent devant tout le reste. En attendant, on ne vise rien (world_terrain.gd, seen_target).
func _aimed_first() -> void:
	if world.terrain_queue.is_empty():
		return
	var ahead: Vector3 = -world.player.camera.global_transform.basis.z
	var from: Vector3 = world.player.camera.global_position
	var reach := maxf(world.player.break_reach, world.player.place_reach)
	var place := 0
	var along := 0.0
	while along <= reach:
		var at := from + ahead * along
		along += 2.0
		var index: int = world.terrain_queue.find(Vector2i(floori(at.x / SmoothTerrain.ZONE_SIZE), floori(at.z / SmoothTerrain.ZONE_SIZE)))
		if index < place:
			continue
		if index > place:
			world.terrain_queue.insert(place, world.terrain_queue.pop_at(index))
		place += 1

# --- La brume ---

# Jusqu'où tout est construit : la première place qui manque, une fois comptée dans le sens du regard.
func _measure() -> void:
	while not columns.is_empty() and _column_done(columns[0]):
		columns.pop_front()
	while not tiles.is_empty() and _tile_done(tiles[0]):
		tiles.pop_front()
	var eye := _eye()
	var ahead := look()
	var column := INF if columns.is_empty() else rank(columns[0], SmoothTerrain.ZONE_SIZE, eye, ahead)
	var tile := INF if tiles.is_empty() else rank(tiles[0], FarTerrain.TILE_METERS, eye, ahead, world.near_area)
	far_turn = tile < column
	# Vu de haut, le sol sous soi est loin aussi.
	var height := maxf(world.player.position.y - world.terrain.height_at(eye.x, eye.y), 0.0)
	clear = maxf(Vector2(minf(column, tile), height).length(), NEAREST)

# Une image de jeu ; faux : tout est là et la brume est partie.
func step(delta: float, reach: float) -> bool:
	_age += delta
	_wait -= delta
	_sort_wait -= delta
	if _wait <= 0.0:
		_wait = LOOK_EVERY
		if _sort_wait <= 0.0 and not is_done() and (world.view_center != _sorted_center or look().distance_to(_sorted_look) > TURNED):
			_sort()
		_aimed_first()
		_measure()
	var goal := reach if is_done() else minf(clear, reach)
	if goal >= shown:
		shown = minf(shown + maxf(OPEN_SPEED, shown * OPEN_SHARE) * delta, goal)
	else:
		shown = maxf(shown - CLOSE_SPEED * delta, goal)
	return not is_done() or shown < reach

# Le brouillard des réglages est déjà posé (_update_fog) : la brume passe devant. open : la part de ciel vue ; dans une grotte, pas de brume.
func veil(environment: Environment, reach: float, open: float) -> void:
	var share := smoothstep(0.1, 0.5, open)
	if share <= 0.0 or shown >= reach:
		return
	var open_part := shown / reach
	environment.fog_depth_begin = lerpf(environment.fog_depth_begin, shown * lerpf(BEGINS, environment.fog_depth_begin / reach, open_part), share)
	environment.fog_depth_end = lerpf(reach, shown, share)
	environment.fog_sky_affect = SKY * (1.0 - open_part) * share
