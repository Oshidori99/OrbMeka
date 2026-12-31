extends RefCounted
# 0.0.5.8 (étape 3 du Monde, #120) : terrain lisse sculptable, première version.
# Chaque bloc de 1 m est divisé en 2 × 2 × 2 = 8 sous-cellules de 50 cm (STEP). Une zone de 8 m
# contient donc 16 × 16 × 16 sous-cellules ; sa grille de points, bords compris, en a 17 par axe.
# Chaque point porte une densité : positive = plein (terre), négative ou nulle = air.
# Le sol de la graine est calculé (base_density), seuls les points changés sont gardés et enregistrés.
# Rendu lisse : « surface nets » (un sommet par sous-cellule traversée par la surface, au milieu des
# passages de la surface sur ses arêtes), une pièce par zone. Zone sans changement : simple carré plat.
const SurfaceJob = preload("res://scripts/terrain/surface_job.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
var generation_options: Dictionary = {}
const STEP := 0.5
const POINTS := 16
const ZONE_SIZE := 8
# Profondeur et hauteur qu'on peut sculpter, en points (−3,5 m à +40 m).
# 0.0.5.12 : sous le gazon, 4 m de terre (points −1 à −7), puis 4 m de pierre (STONE_TOP à −15),
# puis la Roche-mère (dès MOTHER_ROCK_TOP, à 8 m sous le sol), incassable, qui porte le monde.
# La pierre ne tombe jamais ; 0.0.5.13 : elle se casse avec la pioche (sélection), jusqu'à la Roche-mère.
const LOW_POINT := -7
const STONE_TOP := -8
const MOTHER_ROCK_TOP := -16
# 0.0.5.23 : 40 m (80 points) : les montagnes (jusqu'à environ 36 m) se dessinent et se sculptent ; 4 m avant.
const HIGH_POINT := 80
# 0.1.1.3 (#289) : plus haut point où l'on pose de la matière, et mur invisible (m, des quatre côtés) que rien ne passe : seulement
# dans le monde de test (test_terrain.gd) ; ailleurs, aucun mur (INF).
var high_point := HIGH_POINT
var walls := INF
# 0.0.5.26 (génération version 9) : 5 m de terre, 10 m de pierre, 10 m de pierre sombre, puis seulement la Roche-mère.
# Les mondes plus anciens gardent leurs couches (constantes ci-dessus). [plus bas creusable, pierre, pierre sombre, Roche-mère]
var low_point := LOW_POINT
var stone_top := STONE_TOP
var deep_top := MOTHER_ROCK_TOP
var mother_rock_top := MOTHER_ROCK_TOP

static func layers_of(options: Dictionary) -> Array:
	# 0.0.6.5 (version 19) : 10 m de pierre et 10 m de pierre sombre de plus : 5 m de terre, 20 m de pierre, 20 m de
	# pierre sombre, puis la Roche-mère à 45 m.
	if int(options.get("version", 0)) >= 19:
		return [-9, -10, -50, -90]
	if int(options.get("version", 0)) >= 9:
		return [-9, -10, -30, -50]
	return [LOW_POINT, STONE_TOP, MOTHER_ROCK_TOP + 1, MOTHER_ROCK_TOP]
# 0.1.3.11 (demande de l'utilisateur) : 40 000 au lieu de 20 000. Mesuré : images et clics pareils, environ 1 s de plus à l'ouverture, 150 Ko de fichiers.
const MAX_CHANGES := 40000
# Valeurs posées par un geste : une sous-cellule creusée ou ajoutée.
const DUG := -0.5
const ADDED := 0.5

# Point (indice de la grille, en pas de 50 cm) → densité changée ; rangés aussi par zone et par colonne.
var changes: Dictionary = {}
var by_zone: Dictionary = {}
var columns: Dictionary = {}

# 0.0.5.14 : petites collines de terre selon la graine (étape 4, #121, début), aplaties autour des endroits
# donnés (apparition, plage). Sans setup() (tests) : sol plat à Y 0.
# 0.0.5.15 (demandes de l'utilisateur) : collines jusqu'à 3 m, surtout douces ; petites bosses partout ;
# par zone de 8 m (ZONE_METERS), au hasard de la graine : environ 1 sur 9 a une crête abrupte (ça monte puis
# ça tombe d'un coup), environ 1 sur 9 un trou, petit ou gros (jamais jusqu'à la pierre : 3,5 m au plus) ;
# environ 1 sur 8 est un petit désert (une zone), 1 sur 12 le départ d'un grand désert (3 ou 4 zones).
# Le gazon couvre tout le sol de la graine, trous compris ; les déserts sont en sable.
const HILL_HEIGHT := Generation.STANDARD_HILL_HEIGHT
const HILL_SIZE := 40.0
const BUMP_HEIGHT := 0.25
const DEEPEST := -3.5
# Côté d'une zone en mètres (pour les reliefs et déserts tirés par zone).
const ZONE_METERS := 8.0
const FEATURE_CHANCE := 1.0 / Generation.STANDARD_FEATURE_DENOMINATOR
const SMALL_DESERT_CHANCE := 1.0 / Generation.STANDARD_SMALL_DENOMINATOR
const BIG_DESERT_CHANCE := 1.0 / Generation.STANDARD_GROUP_DENOMINATOR
# Épaisseur du sable sous un désert (m), puis la terre.
const DESERT_SAND := 2.0
var _noise: FastNoiseLite
var _bumps: FastNoiseLite
var _warp: FastNoiseLite
var _seed := 0
var _flat_spots: Array = []
var _heights: Dictionary = {}
var _zone_infos: Dictionary = {}
var _deserts: Dictionary = {}
# 0.0.6 : demi-largeur du monde, en zones (selon la version de génération).
var half_zones := 24

func setup(terrain_seed: int, flat_spots: Array = [], options: Dictionary = {}, trace_rivers := true) -> void:
	generation_options = Generation.normalized(options) if Generation.valid(options) else {}
	_seed = terrain_seed
	half_zones = Generation.half_zones(int(generation_options.get("version", 0)))
	_snow_on = int(generation_options.get("version", 0)) >= 16
	_ores_on = int(generation_options.get("version", 0)) >= 18
	_rivers_on = int(generation_options.get("version", 0)) >= 20
	_river_lakes_on = int(generation_options.get("version", 0)) >= 30
	_rivers_downhill = int(generation_options.get("version", 0)) >= 31
	_lakes_v32 = int(generation_options.get("version", 0)) >= 32
	_trees_on = int(generation_options.get("version", 0)) >= 21
	_tree_sizes_on = int(generation_options.get("version", 0)) >= 22
	_other_trees_on = int(generation_options.get("version", 0)) >= 23
	_forests_on = int(generation_options.get("version", 0)) >= 24
	_gentle_mountains = int(generation_options.get("version", 0)) >= 25
	_needle_floor_on = int(generation_options.get("version", 0)) >= 26
	_plants_on = int(generation_options.get("version", 0)) >= 27
	# 0.0.7.26 (version 33, #212) : branches mortes au sol et rejets de noisetier.
	_branches_on = int(generation_options.get("version", 0)) >= 33
	# 0.0.8.29 (version 34) : aucun caillou placé sous un rocher.
	_pebbles_clear_of_rocks = int(generation_options.get("version", 0)) >= 34
	# 0.0.9.7 (version 35, #328) : Ronronnelle au bord des forêts de feuillus.
	_ronronnelle_on = int(generation_options.get("version", 0)) >= 35
	# 0.0.6.21 (version 29, #177) : trois formes d'arbres ; la troisième des arbres à vrai tronc a un trou.
	_tree_forms_on = int(generation_options.get("version", 0)) >= 29
	# Version 25 : crêtes moins marquées sur les montagnes (pentes plus régulières, plus faciles à monter).
	_ridge = 0.12 if _gentle_mountains else 0.3
	fall_limit = half_zones * int(ZONE_METERS) - 3
	var layers := layers_of(generation_options)
	low_point = layers[0]
	stone_top = layers[1]
	deep_top = layers[2] if int(generation_options.get("version", 0)) >= 9 else layers[3]
	mother_rock_top = layers[3]
	_noise = FastNoiseLite.new()
	_noise.seed = terrain_seed
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0 / HILL_SIZE
	_noise.fractal_octaves = 3
	_bumps = FastNoiseLite.new()
	_bumps.seed = terrain_seed + 1
	_bumps.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_bumps.frequency = 1.0 / 9.0
	_warp = FastNoiseLite.new()
	_warp.seed = terrain_seed + 2
	_warp.frequency = 1.0 / 6.0
	_flat_spots = flat_spots
	_heights.clear()
	_column_ground.clear()
	_flat_ground.clear()
	_tree_lists.clear()
	_rock_lists.clear()
	_zone_infos.clear()
	_deserts.clear()
	_soils.clear()
	_desert_columns.clear()
	_forms_near.clear()
	_regions_near.clear()
	_lake_cache.clear()
	_near_cache.clear()
	_lakes_chosen.clear()
	_lakes_chosen_ready = false
	_lake_candidates = []
	_lake_choice_at = 0
	_prepare_stage = -1
	_mountain_lake_zones.clear()
	_cave_zones.clear()
	_crevasse_zones.clear()
	_crevasses_ready = false
	_crevasse_row = 0
	_cave_columns.clear()
	_caves_ready = false
	_cave_xz.clear()
	_cave_entrances.clear()
	_cave_at = 0
	_mountain_lakes_ready = false
	_mountain_zones.clear()
	_mountains_near_cache.clear()
	_mountain_list.clear()
	_mountain_list_ready = false
	_mountain_at = 0
	_lifts.clear()
	# Génération 31 : rivières tracées tout de suite (elles abaissent des lacs : aucune hauteur ne doit être lue avant).
	_lake_drops = {}
	if _rivers_downhill and trace_rivers:
		rivers()
	elif _rivers_downhill:
		_prepare_stage = 0

# Ce que la graine met dans une zone de 8 m : crête, trou, désert (toujours pareil pour une graine).
func _zone_info(area: Vector2i) -> Dictionary:
	if _zone_infos.has(area):
		return _zone_infos[area]
	if not generation_options.is_empty():
		_zone_infos[area] = Generation.zone_info(_seed, area, generation_options)
		return _zone_infos[area]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, area.x, area.y])
	var corner := Vector2(area) * ZONE_METERS
	var info := {}
	if rng.randf() < FEATURE_CHANCE:
		info.hole = [corner + Vector2(rng.randf_range(2.0, 6.0), rng.randf_range(2.0, 6.0)), rng.randf_range(0.8, -DEEPEST - 0.1), rng.randf_range(1.5, 4.0)]
	if rng.randf() < FEATURE_CHANCE:
		var angle := rng.randf() * TAU
		info.ridge = [corner + Vector2(rng.randf_range(2.0, 6.0), rng.randf_range(2.0, 6.0)), Vector2(cos(angle), sin(angle)), rng.randf_range(1.2, 2.4), rng.randf_range(3.0, 5.0), rng.randf_range(2.5, 4.0)]
	info.small_desert = rng.randf() < SMALL_DESERT_CHANCE
	if rng.randf() < BIG_DESERT_CHANCE:
		var around := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
		info.big_desert = [Vector2i.ZERO] + around.slice(0, rng.randi_range(2, 3))
	_zone_infos[area] = info
	return info

# Relief rare d'une zone (et de ses voisines, qui peuvent déborder) au point « at » (m).
func _features(at: Vector2) -> float:
	var total := 0.0
	var here := Vector2i(floori(at.x / ZONE_METERS), floori(at.y / ZONE_METERS))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var info := _zone_info(here + Vector2i(dx, dz))
			if info.has("hole"):
				var hole: Array = info.hole
				total -= hole[1] * (1.0 - smoothstep(hole[2] * 0.5, hole[2], at.distance_to(hole[0])))
			if info.has("ridge"):
				var ridge: Array = info.ridge
				var offset: Vector2 = at - ridge[0]
				var along: float = offset.dot(ridge[1])
				var across: float = absf(offset.dot(Vector2(-ridge[1].y, ridge[1].x)))
				var profile := 0.0
				if along > -ridge[3] and along <= 0.0:
					profile = smoothstep(0.0, 1.0, (along + ridge[3]) / ridge[3])
				elif along > 0.0 and along < 0.6:
					profile = 1.0 - along / 0.6
				total += ridge[2] * profile * (1.0 - smoothstep(ridge[4] * 0.6, ridge[4], across))
	return total

func _away_from_spots(at: Vector2, margin: float) -> float:
	var fade := 1.0
	for spot in _flat_spots:
		fade *= smoothstep(spot[1], spot[1] + margin, at.distance_to(spot[0]))
	return fade

# Désert au point « at » (m) : la zone (bord un peu irrégulier) est un petit désert ou fait partie d'un grand.
func is_desert(at: Vector2) -> bool:
	if _noise == null:
		return false
	if not generation_options.is_empty():
		# 0.0.5.23 : pas de sable sur les montagnes (seulement à leur pied).
		# 0.0.5.33 : le sable couvre les montagnes de sable, même si elles dépassent du désert.
		return (_custom_desert(at) and mountain_lift(at, MOUNTAINS_ROCK) < 2.5) or mountain_lift(at, MOUNTAINS_SAND) > 0.3
	var key := Vector2i(floori(at.x * 2.0), floori(at.y * 2.0))
	if _deserts.has(key):
		return _deserts[key]
	var warped := at + Vector2(_warp.get_noise_2d(at.x, at.y), _warp.get_noise_2d(at.x + 97.0, at.y - 31.0)) * 2.5
	var area := Vector2i(floori(warped.x / ZONE_METERS), floori(warped.y / ZONE_METERS))
	var desert: bool = _zone_info(area).small_desert
	for dx in range(-1, 1):
		for dz in range(-1, 1):
			var info := _zone_info(area + Vector2i(dx, dz))
			desert = desert or (info.has("big_desert") and Vector2i(-dx, -dz) in info.big_desert)
	# Jamais autour de l'apparition ni de la plage.
	desert = desert and _away_from_spots((Vector2(area) + Vector2(0.5, 0.5)) * ZONE_METERS, 8.0) > 0.0
	_deserts[key] = desert
	return desert

# Hauteur du sol (m) au point de colonne (x, z) ; même graine = même hauteur (arrondie au millième).
func ground_height(column: Vector2i) -> float:
	if _noise == null:
		return 0.0
	# 0.0.6.18 (#175) : une seule lecture du dictionnaire.
	var known: Variant = _heights.get(column)
	if known != null:
		return known
	var at := Vector2(column) * STEP
	if not generation_options.is_empty():
		var custom_height := _base_height(at)
		if _rivers_on:
			custom_height = _with_rivers(at, custom_height)
		_heights[column] = roundf(custom_height * 1000.0) / 1000.0
		return _heights[column]
	var hill := clampf(_noise.get_noise_2d(at.x, at.y) * 1.6 - 0.15, 0.0, 1.0)
	var height := HILL_HEIGHT * pow(hill, 1.4) + _bumps.get_noise_2d(at.x, at.y) * BUMP_HEIGHT + _features(at)
	height = clampf(height * _away_from_spots(at, 7.0), DEEPEST, HILL_HEIGHT)
	height = roundf(height * 1000.0) / 1000.0
	_heights[column] = height
	return height

# Hauteur entre les points (herbe posée sur le sol de la graine).
func height_at(x: float, z: float) -> float:
	var cx := floori(x / STEP)
	var cz := floori(z / STEP)
	var fx := x / STEP - cx
	var fz := z / STEP - cz
	var low := lerpf(ground_height(Vector2i(cx, cz)), ground_height(Vector2i(cx + 1, cz)), fx)
	var high := lerpf(ground_height(Vector2i(cx, cz + 1)), ground_height(Vector2i(cx + 1, cz + 1)), fx)
	return lerpf(low, high, fz)

# 0.0.8.29 (demande de l'utilisateur : rien ne reste en l'air) : hauteur du sol sous ce qui était posé sur le sol de la
# graine (caillou, rocher, branche morte) : le sol d'origine, ou plus bas si on a creusé dessous (premier point plein en
# descendant, surface entre lui et le vide comme le terrain dessiné). Jamais plus haut que le sol d'origine : de la
# matière posée par-dessus l'enterre, elle ne le soulève pas. Sans changement dans la colonne : aucun calcul.
func column_floor(column: Vector2i) -> float:
	var natural := ground_height(column)
	if not columns.has(column):
		return natural
	var top := floori(natural / STEP)
	if density(Vector3i(column.x, top, column.y)) > 0.0:
		return natural
	for step in range(1, 80):
		var cell := Vector3i(column.x, top - step, column.y)
		var inside := density(cell)
		if inside > 0.0 or cell.y <= mother_rock_top:
			var above := density(cell + Vector3i.UP)
			var share := clampf(inside / (inside - above), 0.0, 1.0) if inside > 0.0 and above < inside else 1.0
			return minf(natural, (cell.y + share) * STEP)
	return natural - 40.0

# 0.1.2.2 (#427) : le dessus de tout ce qui est plein dans cette colonne, matière posée comprise (cherché depuis « from » m
# au-dessus du sol d'origine), ou le fond d'un trou creusé. Sans changement dans la colonne : le sol de la graine.
func column_top(column: Vector2i, from: float) -> float:
	var natural := ground_height(column)
	if not columns.has(column):
		return natural
	for y in range(ceili((natural + from) / STEP), mother_rock_top, -1):
		var inside := density(Vector3i(column.x, y, column.y))
		if inside > 0.0:
			var above := density(Vector3i(column.x, y + 1, column.y))
			return (y + inside / maxf(inside - above, 0.0001)) * STEP
	return mother_rock_top * STEP

# Comme height_at, sur le sol creusé (column_floor) ; le même nombre tant que rien n'est changé autour.
func floor_at(x: float, z: float) -> float:
	var cx := floori(x / STEP)
	var cz := floori(z / STEP)
	if not (columns.has(Vector2i(cx, cz)) or columns.has(Vector2i(cx + 1, cz)) or columns.has(Vector2i(cx, cz + 1)) or columns.has(Vector2i(cx + 1, cz + 1))):
		return height_at(x, z)
	var fx := x / STEP - cx
	var fz := z / STEP - cz
	var low := lerpf(column_floor(Vector2i(cx, cz)), column_floor(Vector2i(cx + 1, cz)), fx)
	var high := lerpf(column_floor(Vector2i(cx, cz + 1)), column_floor(Vector2i(cx + 1, cz + 1)), fx)
	return lerpf(low, high, fz)

# Sol de la graine : plein sous la hauteur du sol, air au-dessus (densité en mètres, bornée à ±1).
func base_density(point: Vector3i) -> float:
	var value := clampf(ground_height(Vector2i(point.x, point.z)) - point.y * STEP, -1.0, 1.0)
	return minf(value, _cave_density(point)) if int(generation_options.get("version", 0)) >= 14 else value

func density(point: Vector3i) -> float:
	return changes.get(point, base_density(point))

static func point_zone(point: Vector3i) -> Vector3i:
	return Vector3i(floori(point.x / float(POINTS)), floori(point.y / float(POINTS)), floori(point.z / float(POINTS)))

static func point_of(position: Vector3) -> Vector3i:
	return Vector3i(roundi(position.x / STEP), roundi(position.y / STEP), roundi(position.z / STEP))

# Une zone lit les points de son coin − 1 à son coin + 16 : zones qui dépendent d'un point.
# 0.0.8.52 : de son coin − 3 à son coin + 18 (les coins assombris lisent 2 points de plus autour, surface_job.gd).
const READ_LOW := 1 + SurfaceJob.OCCLUSION_MARGIN
const READ_HIGH := POINTS + SurfaceJob.OCCLUSION_MARGIN

static func zones_using(point: Vector3i) -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	for x in range(ceili((point.x - READ_HIGH) / float(POINTS)), floori((point.x + READ_LOW) / float(POINTS)) + 1):
		for y in range(ceili((point.y - READ_HIGH) / float(POINTS)), floori((point.y + READ_LOW) / float(POINTS)) + 1):
			for z in range(ceili((point.z - READ_HIGH) / float(POINTS)), floori((point.z + READ_LOW) / float(POINTS)) + 1):
				result.append(Vector3i(x, y, z))
	return result

# 0.1.4.1 : ce point change-t-il la forme de cette zone (son coin − 1 à son coin + 16), ou seulement l'ombre de ses coins ?
static func shapes_zone(point: Vector3i, zone: Vector3i) -> bool:
	return point == point.clamp(zone * POINTS - Vector3i.ONE, zone * POINTS + Vector3i.ONE * POINTS)

# 0.0.5.9 : matière d'un point posé (0 sable, 2 terre, comme les blocs) ; sans matière : sol de la graine.
var materials: Dictionary = {}
const SAND := 0
const DIRT := 2
const STONE := 1
# 0.0.5.18 : la Roche-mère a sa matière (noire teintée de rouge), pour la voir au fond d'un puits.
const MOTHER_ROCK := 3
# 0.0.5.26 : pierre sombre, entre la pierre et la Roche-mère (se casse comme la pierre).
const DARK_STONE := 6
# 0.0.6 (version 16) : neige sur environ 1 montagne sur 4 (haut des pentes), gravier au pied des montagnes et au bord
# de certains lacs. Comme la boue : terre nue, sans herbe ; ils glissent comme le sable.
const SNOW := 7
const GRAVEL := 8
const SNOW_DEPTH := 0.6
# 0.0.6.4 (version 18) : calcaire (poches dans la pierre claire), charbon (filons dans la pierre claire et sombre),
# silex (rognons dans le calcaire). Ils se cassent à la pioche comme la pierre et ne tombent pas.
const LIMESTONE := 9
const COAL := 10
const FLINT := 11
const ROCKS := [STONE, DARK_STONE, LIMESTONE, COAL, FLINT]
# 0.0.6.15 (version 26, #181) : litière d'aiguilles sous les pinèdes (couche de 20 cm sur la terre, sans herbe).
const NEEDLES := 12
const NEEDLE_DEPTH := 0.2

# Matière du sol de la graine : terre (-1, aspect du sol avec herbe), sable des déserts, pierre ou Roche-mère.
var _desert_columns: Dictionary = {}
const UNKNOWN_KIND := -9
const EDGE_AXES: Array[int] = [1, 2, 4]

func natural_kind(point: Vector3i) -> int:
	if point.y <= mother_rock_top:
		return MOTHER_ROCK
	if point.y <= deep_top:
		return _ore(point, DARK_STONE) if _ores_on else DARK_STONE
	if point.y <= stone_top:
		return _ore(point, STONE) if _ores_on else STONE
	var column := Vector2i(point.x, point.z)
	# 0.0.6.18 (#175) : hauteur du sol lue une seule fois (appelé pour chaque point au bord de la surface).
	var y := point.y * STEP
	var ground := ground_height(column)
	if _snow_on:
		var snow := snow_depth(column)
		if snow > 0.0 and y > ground - snow:
			return SNOW
	if y <= mountain_stone(column):
		return _ore(point, STONE) if _ores_on else STONE
	# 0.0.5.20 : boue des lacs, puis argile dessous ou en poche (profondeur sous le sol de la graine).
	var soil := _soil(column)
	if not soil.is_empty():
		var below := ground - y
		# 0.0.6.18 : sans couche du dessus, rien à lire (avant : erreur pour un point solide à plus d'un mètre au-dessus du sol).
		if soil.has("top") and below < soil.top_depth:
			return soil.top
		if below < soil.get("mud", -1.0):
			return MUD
		if below >= soil.get("clay_top", soil.get("mud", 0.0)) and below < soil.get("clay_bottom", -1.0):
			return CLAY
	# 0.0.5.15 : sable sous les déserts, sur DESERT_SAND mètres, puis la terre.
	var desert: Variant = _desert_columns.get(column)
	if desert == null:
		desert = is_desert(Vector2(column) * STEP)
		_desert_columns[column] = desert
	if desert and y > ground - DESERT_SAND:
		return SAND
	if _needle_floor_on and y > ground - NEEDLE_DEPTH and needle_floor(column):
		return NEEDLES
	return -1

func material(point: Vector3i) -> int:
	return materials.get(point, -1)

func set_density(point: Vector3i, value: float, kind: int = -1) -> void:
	# Millièmes, comme dans le fichier : le terrain rouvert est exactement le même.
	value = roundf(value * 1000.0) / 1000.0
	var zone := point_zone(point)
	var column := Vector2i(point.x, point.z)
	var column_was_changed := columns.has(column)
	if changes.has(point):
		changes.erase(point)
		by_zone[zone].erase(point)
		columns[column] -= 1
		if columns[column] == 0:
			columns.erase(column)
		var was := Vector2i(zone.x, zone.z)
		zone_columns[was] -= 1
		if zone_columns[was] == 0:
			zone_columns.erase(was)
	if kind >= 0 and value > 0.0:
		materials[point] = kind
	elif value <= 0.0:
		materials.erase(point)
	# Arrondi aussi (0.1.3.11) : ce qui revient au sol de la graine n'est plus gardé.
	if is_equal_approx(value, roundf(base_density(point) * 1000.0) / 1000.0) and not materials.has(point):
		if column_was_changed and not columns.has(column):
			flipped_columns[column] = true
		return
	changes[point] = value
	if not by_zone.has(zone):
		by_zone[zone] = {}
	by_zone[zone][point] = true
	columns[column] = columns.get(column, 0) + 1
	zone_columns[Vector2i(zone.x, zone.z)] = zone_columns.get(Vector2i(zone.x, zone.z), 0) + 1
	if not column_was_changed:
		flipped_columns[column] = true

# 0.0.8.93 (optimisation S3) : colonnes de 50 cm passées de « jamais changée » à « changée » (ou revenues tout entières
# au sol de la graine) depuis que le monde les a lues (world_terrain.gd _refresh_terrain : l'herbe n'est refaite que pour elles).
var flipped_columns: Dictionary = {}

# 0.0.8.13 (fils de calcul) : points changés par colonne de zones (8 m), et cette colonne ou une voisine changée (une zone lit
# les points de ses voisines) : sa copie dans un fil de calcul, qui ne connaît que la graine, ne peut pas la calculer.
var zone_columns: Dictionary = {}

func zone_column_changed(zone_column: Vector2i) -> bool:
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			if zone_columns.has(zone_column + Vector2i(dx, dz)):
				return true
	return false

# Herbe : seulement là où rien n'a été sculpté (colonne du point et ses voisines).
func column_changed(column: Vector2i) -> bool:
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			if columns.has(column + Vector2i(dx, dz)):
				return true
	return false

# Sauvegarde : points changés d'une zone, densité en millièmes (nombres entiers), puis la matière si posée (0.0.5.9).
func zone_entries(zone: Vector3i) -> Array:
	var result: Array = []
	for point: Vector3i in by_zone.get(zone, {}):
		var entry := [point.x, point.y, point.z, roundi(changes[point] * 1000.0)]
		if materials.has(point):
			entry.append(materials[point])
		result.append(entry)
	return result

# 0.1.3.11 : toutes les matières qui se posent (world.gd, PLACEABLE) ou qui glissent. Avant, seulement sable, terre, argile et boue : la pierre posée redevenait de
# la terre à l'ouverture du monde (son fichier la gardait). 0.1.4.1 (#527) : le charbon aussi, reposé derrière le joueur quand ses poches sont pleines.
const KEPT := [SAND, DIRT, CLAY, MUD, STONE, LIMESTONE, DARK_STONE, FLINT, GRAVEL, SNOW, COAL]

func load_entries(entries: Array) -> void:
	for entry in entries:
		set_density(Vector3i(entry[0], entry[1], entry[2]), clampf(entry[3] / 1000.0, -1.0, 1.0), int(entry[4]) if entry.size() > 4 and int(entry[4]) in KEPT else -1)
	# 0.0.8.93 : à l'ouverture d'un monde, l'herbe est faite après : rien à refaire pour ces colonnes.
	flipped_columns.clear()

# Plus haute et plus basse hauteur du sol sur les colonnes que lit une zone (bords compris).
# 0.0.9.21 (#327, F4) : hauteurs plus basse et plus haute du sol de la graine, les mêmes pour toutes les zones d'une
# colonne : gardées par colonne (avant : 361 hauteurs relues 2 à 3 fois par zone).
var _column_ground: Dictionary = {}

func zone_heights(zone: Vector3i) -> Vector2:
	var key := Vector2i(zone.x, zone.z)
	var kept: Variant = _column_ground.get(key)
	if kept != null:
		return kept
	if _column_ground.size() > 4000:
		_column_ground.clear()
	var made := _zone_heights(zone)
	_column_ground[key] = made
	return made

func _zone_heights(zone: Vector3i) -> Vector2:
	var origin := zone * POINTS
	var low := INF
	var high := -INF
	for x in range(origin.x - 1, origin.x + POINTS + 2):
		for z in range(origin.z - 1, origin.z + POINTS + 2):
			var height := ground_height(Vector2i(x, z))
			low = minf(low, height)
			high = maxf(high, height)
	return Vector2(low, high)

# 0.0.5.37 (version 14) : grottes : chapelets de boules creusées dans le sol de la graine, avec ou sans entrée,
# dont certaines descendent jusqu'à la Roche-mère, jamais creusée. Calculées une fois pour tout le monde.
var _cave_zones: Dictionary = {}
var _caves_ready := false
var _cave_columns: Dictionary = {}
# 0.0.8.94 : colonnes de zones (8 m) où passe une grotte, à n'importe quelle profondeur (grass_checks).
var _cave_xz: Dictionary = {}
# 0.0.9.6 (#326) : entrées de grottes creusées (x, z de la première boule), dans l'ordre du calcul : les rats démons
# vivent aussi à leurs abords. Seulement noté : rien ne change dans la génération.
var _cave_entrances: Array = []
const CAVE_ENTRANCE_NODES := 8

# Entrées de grottes de tout le monde (Vector2), toujours dans le même ordre pour une graine.
func cave_entrances() -> Array:
	caves_in_zone(Vector3i.ZERO)
	return _cave_entrances

func caves_in_zone(zone: Vector3i) -> Array:
	if int(generation_options.get("version", 0)) < 14 or _noise == null:
		return []
	while _caves_part():
		pass
	return _cave_zones.get(zone, [])

# 0.0.7.20 : grottes de tout le monde par rangées de zones (vrai tant qu'il en reste) ; même ordre que d'un coup.
var _cave_at := 0

func _caves_part() -> bool:
	if _caves_ready:
		return false
	_caves_ready = true
	var x := -half_zones + _cave_at
	for z in range(-half_zones, half_zones):
		_zone_caves(Vector2i(x, z), "cave_entrances", true)
		_zone_caves(Vector2i(x, z), "cave_systems", false)
	_cave_at += 1
	if _cave_at < 2 * half_zones:
		_caves_ready = false
		return true
	return false

func _zone_caves(area: Vector2i, key: String, entrance: bool) -> void:
	var chance: int = generation_options.get(key, 0)
	if chance == 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, area.x, area.y, key])
	if rng.randf() >= 1.0 / chance:
		return
	var floor_y := mother_rock_top * STEP
	var xz := Vector2(area) * ZONE_METERS + Vector2(rng.randf_range(1.0, 7.0), rng.randf_range(1.0, 7.0))
	var y := ground_height(Vector2i(roundi(xz.x / STEP), roundi(xz.y / STEP))) + 1.0 if entrance else rng.randf_range(floor_y + 3.0, -8.0)
	# Une sur 4 descend jusqu'à la Roche-mère.
	var target := floor_y + 1.0 if rng.randf() < 0.25 else rng.randf_range(floor_y + 3.0, -9.0)
	var heading := rng.randf() * TAU
	var nodes := []
	for index in range(rng.randi_range(24, 44)):
		var radius := rng.randf_range(1.6, 2.6)
		if not entrance and rng.randf() < 0.12:
			radius = rng.randf_range(5.0, 8.0)
		var column := Vector2i(roundi(xz.x / STEP), roundi(xz.y / STEP))
		var carve := true
		for spot in _flat_spots:
			if xz.distance_to(spot[0]) < spot[1] + radius + 6.0 and y + radius > -3.0:
				carve = false
		if absf(xz.x) > half_zones * ZONE_METERS - 2.0 or absf(xz.y) > half_zones * ZONE_METERS - 2.0:
			carve = false
		# Fond des lacs et sol jamais sous ces profondeurs : rien à calculer plus bas (bien plus rapide).
		for lake in (_lakes_near(xz) if y + radius > -8.0 else []):
			if _lake_distance(xz, lake) < lake.radius + lake.get("bank", 0.0) + radius + 2.0 and y + radius > lake_level(lake) - lake.depth - 2.0:
				carve = false
		if entrance and index < CAVE_ENTRANCE_NODES and not carve:
			return
		var ground := ground_height(column) if y > -10.0 - radius or index < CAVE_ENTRANCE_NODES else 0.0
		if not (entrance and index < CAVE_ENTRANCE_NODES) and y > -10.0 - radius:
			y = minf(y, ground - radius - 3.0)
		if carve:
			nodes.append({"at": Vector3(xz.x, y, xz.y), "radius": radius})
		heading += rng.randf_range(-0.5, 0.5)
		xz += Vector2.from_angle(heading) * radius * 0.8
		y = maxf(y + clampf(target - y, -radius * 0.6, radius * 0.6), floor_y + radius * 0.5)
	if entrance and not nodes.is_empty():
		_cave_entrances.append(Vector2(nodes[0].at.x, nodes[0].at.z))
	for node in nodes:
		var reach: Vector3 = Vector3.ONE * (node.radius + 1.0)
		var low: Vector3i = point_zone(point_of(node.at - reach))
		var high: Vector3i = point_zone(point_of(node.at + reach))
		for x in range(low.x, high.x + 1):
			for y2 in range(low.y, high.y + 1):
				for z in range(low.z, high.z + 1):
					var zone := Vector3i(x, y2, z)
					if not _cave_zones.has(zone):
						_cave_zones[zone] = []
						_cave_xz[Vector2i(x, z)] = true
						if y2 < -1:
							if not _cave_columns.has(Vector2i(x, z)):
								_cave_columns[Vector2i(x, z)] = []
							_cave_columns[Vector2i(x, z)].append(zone)
					_cave_zones[zone].append(node)

func _cave_density(point: Vector3i) -> float:
	if point.y <= mother_rock_top:
		return 1.0
	var result := 1.0
	var at := Vector3(point) * STEP
	for node in caves_in_zone(point_zone(point)):
		result = minf(result, clampf(at.distance_to(node.at) - node.radius, -1.0, 1.0))
	return result

# Le sol de la graine est-il creusé par une grotte ici (entrée) ? Pas d'herbe ni de rocher en l'air.
func cave_open(column: Vector2i) -> bool:
	if int(generation_options.get("version", 0)) < 14:
		return false
	return _cave_density(Vector3i(column.x, floori(ground_height(column) / STEP), column.y)) <= 0.0

# Zones souterraines creusées autour d'une colonne.
func cave_zones_near(center: Vector2i, reach: int) -> Array:
	caves_in_zone(Vector3i.ZERO)
	var result := []
	for x in range(center.x - reach, center.x + reach + 1):
		for z in range(center.y - reach, center.y + reach + 1):
			result.append_array(_cave_columns.get(Vector2i(x, z), []))
	return result

# 0.0.5.37 (version 14) : crevasses en éclair : grandes fentes ouvertes en zigzag, à peine creusées à un bout et de
# plus en plus profondes et larges vers l'autre, jusqu'à la Roche-mère pour certaines. On y descend à pied.
var _crevasse_zones: Dictionary = {}
var _crevasses_ready := false

func _crevasses_near(area: Vector2i) -> Array:
	if int(generation_options.get("version", 0)) < 14 or _noise == null:
		return []
	while _crevasses_part():
		pass
	return _crevasse_zones.get(area, [])

# 0.0.7.20 : crevasses de tout le monde par rangées de zones (vrai tant qu'il en reste) ; même ordre que d'un coup.
var _crevasse_row := 0

func _crevasses_part() -> bool:
	if _crevasses_ready:
		return false
	_crevasses_ready = true
	var chance: int = generation_options.get("crevasses", 0)
	if chance <= 0:
		return false
	var x := -half_zones + _crevasse_row
	for z in range(-half_zones, half_zones):
		_make_crevasse(Vector2i(x, z), chance)
	_crevasse_row += 1
	if _crevasse_row < 2 * half_zones:
		_crevasses_ready = false
		return true
	return false

func _make_crevasse(area: Vector2i, chance: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, area.x, area.y, "crevasses"])
	if rng.randf() >= 1.0 / chance:
		return
	var floor_y := mother_rock_top * STEP
	var deepest := floor_y + 0.25 if rng.randf() < 0.35 else rng.randf_range(floor_y + 3.0, -11.0)
	var widest := rng.randf_range(3.5, 5.5)
	var at := Vector2(area) * ZONE_METERS + Vector2(rng.randf_range(0.0, 8.0), rng.randf_range(0.0, 8.0))
	var heading := rng.randf() * TAU
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var points: Array[Vector2] = [at]
	for index in range(rng.randi_range(7, 11)):
		at += Vector2.from_angle(heading + side * rng.randf_range(0.5, 1.0)) * rng.randf_range(6.0, 11.0)
		side = -side
		points.append(at)
	var total := 0.0
	for index in range(points.size() - 1):
		total += points[index].distance_to(points[index + 1])
	var passed := 0.0
	var pieces := []
	for index in range(points.size() - 1):
		var length := points[index].distance_to(points[index + 1])
		pieces.append({"a": points[index], "b": points[index + 1], "from": passed / total, "to": (passed + length) / total, "deepest": deepest, "widest": widest})
		passed += length
	for point in points:
		if absf(point.x) > 186.0 or absf(point.y) > 186.0:
			return
		for spot in _flat_spots:
			if point.distance_to(spot[0]) < spot[1] + widest + 14.0:
				return
		for found in _all_mountains():
			if point.distance_to(found.center) < found.radius * found.stretch + widest:
				return
		for lake in _lakes_near(point):
			if _lake_distance(point, lake) < lake.radius + lake.get("bank", 0.0) + lake.get("wobble", 0.0) + widest + 4.0:
				return
	for piece in pieces:
		var reach: float = piece.widest + 2.0
		var low := Vector2i(floori((minf(piece.a.x, piece.b.x) - reach) / ZONE_METERS), floori((minf(piece.a.y, piece.b.y) - reach) / ZONE_METERS))
		var high := Vector2i(floori((maxf(piece.a.x, piece.b.x) + reach) / ZONE_METERS), floori((maxf(piece.a.y, piece.b.y) + reach) / ZONE_METERS))
		for x in range(low.x, high.x + 1):
			for z in range(low.y, high.y + 1):
				if not _crevasse_zones.has(Vector2i(x, z)):
					_crevasse_zones[Vector2i(x, z)] = []
				_crevasse_zones[Vector2i(x, z)].append(piece)

# [distance au bord intérieur (négative : hors de la fente), fond ici, demi-largeur] pour une pièce.
func _crevasse_at(at: Vector2, piece: Dictionary) -> Array:
	var line: Vector2 = piece.b - piece.a
	var along := clampf((at - piece.a).dot(line) / line.length_squared(), 0.0, 1.0)
	var part: float = lerpf(piece.from, piece.to, along)
	var width: float = lerpf(1.0, piece.widest, part)
	var distance: float = at.distance_to(piece.a + line * along) + _warp.get_noise_2d(at.x * 0.9 - 71.0, at.y * 0.9 + 29.0) * width * 0.25
	return [distance, lerpf(1.0, piece.deepest, part), width]

func _with_crevasses(at: Vector2, height: float) -> float:
	for piece in _crevasses_near(Vector2i(floori(at.x / ZONE_METERS), floori(at.y / ZONE_METERS))):
		var there := _crevasse_at(at, piece)
		if there[0] < there[2]:
			height = minf(height, lerpf(height, there[1], 1.0 - smoothstep(there[2] * 0.6, there[2], there[0])))
	return height

func in_crevasse(at: Vector2) -> bool:
	for piece in _crevasses_near(Vector2i(floori(at.x / ZONE_METERS), floori(at.y / ZONE_METERS))):
		var there := _crevasse_at(at, piece)
		if there[0] < there[2]:
			return true
	return false

# Fond le plus bas d'une crevasse dans cette zone (0 : aucune).
func _crevasse_floor(area: Vector2i) -> float:
	var lowest := 0.0
	for piece in _crevasses_near(area):
		lowest = minf(lowest, lerpf(1.0, piece.deepest, piece.to))
	return lowest

# Zone plate : aucun point changé parmi ceux qu'elle lit, et pas de colline (0.0.5.14).
func is_flat(zone: Vector3i) -> bool:
	# 0.0.8.52 : une grotte voisine compte aussi (les coins assombris lisent un peu chez les voisines).
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			if not caves_in_zone(zone + Vector3i(dx, 0, dz)).is_empty():
				return false
	if not caves_in_zone(zone).is_empty():
		return false
	var low := zone * POINTS - Vector3i.ONE * READ_LOW
	var high := zone * POINTS + Vector3i.ONE * READ_HIGH
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			for dz in range(-1, 2):
				for point: Vector3i in by_zone.get(zone + Vector3i(dx, dy, dz), {}):
					if point.x >= low.x and point.y >= low.y and point.z >= low.z and point.x <= high.x and point.y <= high.y and point.z <= high.z:
						return false
	if _noise == null:
		return true
	# 0.0.5.15 : plate seulement sans bosse (hauteur 0 partout) ni désert (sable à peindre).
	# 0.0.9.21 (#327, F4) : gardé par colonne (le même pour toutes ses zones).
	var key := Vector2i(zone.x, zone.z)
	var kept: Variant = _flat_ground.get(key)
	if kept != null:
		return kept
	if _flat_ground.size() > 4000:
		_flat_ground.clear()
	var flat := _ground_flat(zone)
	_flat_ground[key] = flat
	return flat

var _flat_ground: Dictionary = {}

func _ground_flat(zone: Vector3i) -> bool:
	var heights := zone_heights(zone)
	if heights.x != 0.0 or heights.y != 0.0:
		return false
	var origin := Vector2(zone.x, zone.z) * ZONE_METERS
	for corner in [Vector2(0, 0), Vector2(ZONE_METERS, 0), Vector2(0, ZONE_METERS), Vector2(ZONE_METERS, ZONE_METERS), Vector2(ZONE_METERS, ZONE_METERS) / 2.0]:
		if is_desert(origin + corner):
			return false
	return true

# Zones qui ont une surface : le sol plat (zones juste sous Y 0), celles des collines (zones dès Y 0)
# et celles qui lisent un point changé.
static func ground_zone(zone: Vector3i) -> bool:
	return zone.y == -1

var _surface_ys: Dictionary = {}

func surface_zones(low_zone: Vector2i, high_zone: Vector2i) -> Dictionary:
	var result := {}
	for x in range(low_zone.x, high_zone.x + 1):
		for z in range(low_zone.y, high_zone.y + 1):
			# 0.0.6.2 : hauteurs des zones de la graine gardées par colonne (calculées une seule fois).
			var column := Vector2i(x, z)
			if not _surface_ys.has(column):
				var ys := PackedInt32Array([-1])
				# 0.0.5.19 : relief continu (version 2 et plus) : des collines presque partout, pas de calcul à l'ouverture.
				if _noise != null and (int(generation_options.get("version", 0)) >= 2 or zone_heights(Vector3i(x, 0, z)).y > 0.0):
					ys.append(0)
					for y in range(floori(_crevasse_floor(column) / ZONE_METERS) - 1, -1):
						ys.append(y)
					# 0.0.5.23 : zones en hauteur des montagnes (version 7).
					for y in range(1, floori((mountain_top(column) + 3.5) / ZONE_METERS) + 1):
						ys.append(y)
					# 0.0.6.8 : hauteurs réelles de la colonne (déjà nécessaires au maillage) : mountain_top, mesuré tous les
					# 2 m sans les collines, oubliait parfois un sommet ; la zone manquait et on voyait à travers la montagne.
					var real := zone_heights(Vector3i(x, 0, z))
					for y in range(floori((real.x - 1.0) / ZONE_METERS), floori((real.y + 1.0) / ZONE_METERS) + 1):
						if not y in ys:
							ys.append(y)
				_surface_ys[column] = ys
			for y in _surface_ys[column]:
				result[Vector3i(x, y, z)] = true
	# 0.0.6.18 (#175) : seulement les points changés des zones autour (avant : tous les points changés du monde à chaque fois).
	for changed: Vector3i in by_zone:
		if changed.x < low_zone.x - 1 or changed.x > high_zone.x + 1 or changed.z < low_zone.y - 1 or changed.z > high_zone.y + 1:
			continue
		for point: Vector3i in by_zone[changed]:
			for zone in zones_using(point):
				if zone.x >= low_zone.x and zone.x <= high_zone.x and zone.z >= low_zone.y and zone.z <= high_zone.y:
					result[zone] = true
	return result

# Maillage lisse d'une zone (coordonnées du monde), triangles dans le sens des aiguilles d'une montre vus de dehors,
# comme les blocs. Vide si la surface ne passe pas.
# 0.0.5.14 : seulement les hauteurs où la surface peut passer (sol de la graine, points changés), sans
# fonction appelée par point : bien plus rapide.
# 0.0.6.18 (#175) : chaque sommet une seule fois et les triangles par indices (environ 6 fois moins de sommets à
# envoyer à la carte graphique et à garder, même image) : [sommets, normales, couleurs, UV, UV2, CUSTOM0, indices].
func zone_surface(zone: Vector3i) -> Array:
	# 0.0.7.20 : le même calcul, découpable en petites étapes (surface_job.gd) ; ici, d'un coup.
	return SurfaceJob.new(self, zone).run()

# Les 12 arêtes d'une sous-cellule (coins 0 à 7 : bit 1 = X, 2 = Y, 4 = Z), dans l'ordre d'avant 0.0.6.18.
const EDGE_FROM: Array[int] = [0, 0, 0, 1, 1, 2, 2, 3, 4, 4, 5, 6]
const EDGE_TO: Array[int] = [1, 2, 4, 3, 5, 3, 6, 7, 5, 6, 7, 7]
# Part de chaque matière dans la couleur des sommets (indice : matière + 1 ; 0 : terre de la graine ou matière inconnue).
# Peinture : sable, terre nue (terre, argile, boue, neige, gravier, aiguilles), pierre, Roche-mère (1) ou pierre sombre (0,5).
const KIND_SLOTS := 14
const KIND_PAINT: Array[Vector4] = [Vector4(0, 0, 0, 0), Vector4(1, 0, 0, 0), Vector4(0, 0, 1, 0), Vector4(0, 1, 0, 0),
	Vector4(0, 0, 1, 1), Vector4(0, 1, 0, 0), Vector4(0, 1, 0, 0), Vector4(0, 0, 1, 0.5), Vector4(0, 1, 0, 0),
	Vector4(0, 1, 0, 0), Vector4(0, 0, 1, 0), Vector4(0, 0, 1, 0), Vector4(0, 0, 1, 0), Vector4(0, 1, 0, 0)]
# Argile, boue.
const KIND_WET: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2(1, 0),
	Vector2(0, 1), Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
# Neige, gravier.
const KIND_COVER: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO,
	Vector2.ZERO, Vector2.ZERO, Vector2(1, 0), Vector2(0, 1), Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
# Calcaire, charbon, silex, aiguilles.
const KIND_ORE: Array[Color] = [Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0),
	Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(1, 0, 0, 0),
	Color(0, 1, 0, 0), Color(0, 0, 1, 0), Color(0, 0, 0, 1)]

# Ancienne forme (tests, outils) : un sommet par coin de triangle, sans indices.
func zone_mesh(zone: Vector3i) -> Array:
	return expand_surface(zone_surface(zone))

static func expand_surface(surface: Array) -> Array:
	var indices: PackedInt32Array = surface[6]
	var vertices: PackedVector3Array = surface[0]
	var normals: PackedVector3Array = surface[1]
	var colors: PackedColorArray = surface[2]
	var uvs: PackedVector2Array = surface[3]
	var uvs2: PackedVector2Array = surface[4]
	var custom: PackedFloat32Array = surface[5]
	var out_vertices := PackedVector3Array()
	var out_normals := PackedVector3Array()
	var out_colors := PackedColorArray()
	var out_uvs := PackedVector2Array()
	var out_uvs2 := PackedVector2Array()
	var out_custom := PackedFloat32Array()
	for index in indices:
		out_vertices.append(vertices[index])
		out_normals.append(normals[index])
		out_colors.append(colors[index])
		out_uvs.append(uvs[index])
		out_uvs2.append(uvs2[index])
		for channel in range(4):
			out_custom.append(custom[index * 4 + channel])
	return [out_vertices, out_normals, out_colors, out_uvs, out_uvs2, out_custom]

# Triangles d'une surface (collision) : trois sommets par triangle.
static func surface_faces(vertices: PackedVector3Array, indices: PackedInt32Array) -> PackedVector3Array:
	var faces := PackedVector3Array()
	faces.resize(indices.size())
	for index in range(indices.size()):
		faces[index] = vertices[indices[index]]
	return faces

# Carré plat d'une zone sans changement (8 m, du milieu de la sous-cellule −1 au bord suivant).
static func flat_mesh() -> ArrayMesh:
	var low := -STEP / 2.0
	var high := float(ZONE_SIZE)
	var corners := [Vector3(low, 0, low), Vector3(high, 0, low), Vector3(high, 0, high), Vector3(low, 0, high)]
	var vertices := PackedVector3Array([corners[0], corners[1], corners[2], corners[0], corners[2], corners[3]])
	var normals := PackedVector3Array()
	for index in range(6):
		normals.append(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	# 0.0.6.17 : canal CUSTOM0 à zéro (ni minerai ni litière), lu par le shader du sol.
	var custom := PackedFloat32Array()
	custom.resize(6 * 4)
	custom.fill(0.0)
	arrays[Mesh.ARRAY_CUSTOM0] = custom
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return mesh

# 0.0.5.11 : gravité de la terre et du sable. Un point plein sans rien dessous tombe d'un cran ; posé
# mais trop en hauteur par rapport au côté, il glisse en bas sur le côté (talus). Le sable glisse dès
# 1 m de dénivelé sur 50 cm (talus de 45° au plus ; 0.0.8.34 : 34°, voir fall_target) : on peut en faire une petite pile qui s'étale ;
# la terre tient mieux (1,5 m : talus plus raide). Le sol de la graine se comporte comme la terre.
# Un vide plus loin (pas juste dessous ni à côté) ne fait rien tomber. Points à vérifier : unstable.
var unstable: Dictionary = {}
# Limite (m) où la terre et le sable peuvent tomber : celle de la construction (world.gd, build_limit).
var fall_limit := 189
const SIDES := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]

# Pierre en place (de la graine) : ne tombe jamais.
func is_stone(point: Vector3i) -> bool:
	var kind: int = materials.get(point, natural_kind(point))
	return density(point) > 0.0 and kind in ROCKS

# 0.0.7.9 : appuis hors du terrain (dessus d'un rocher, d'un caillou ou d'un bloc) : la matière posée dessus ne tombe pas
# au travers (world.gd, sauvegardés dans objets.json « appuis »).
var supports: Dictionary = {}

func solid(point: Vector3i) -> bool:
	# La Roche-mère porte tout (jamais changée : on ne casse que jusqu'à la pierre au-dessus).
	return point.y <= mother_rock_top or density(point) > 0.0 or supports.has(point)

# Après un changement : le point, ceux au-dessus et autour sont à vérifier.
func wake(point: Vector3i) -> void:
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			for dz in range(-1, 2):
				unstable[point + Vector3i(dx, dy, dz)] = true

# 0.1.4 (#156, choix de l'utilisateur, exception à « rien ne reste en l'air ») : ce qui peut tomber ne tombe qu'autour du joueur ; plus loin, il attend, et
# tombe quand on s'approche (world_terrain.gd, _fall_around). Colonnes de 50 cm admises : de fall_low à fall_high (lui non compris) ; sans joueur : partout.
const EVERYWHERE := 1 << 30
var fall_low := Vector2i(-EVERYWHERE, -EVERYWHERE)
var fall_high := Vector2i(EVERYWHERE, EVERYWHERE)
# Colonne de 8 m → {point : vrai pour du sol d'origine libéré par le joueur (loosened)}. Seulement ce qui partirait tout de suite : ce qui est posé dessus
# suivra (wake). Gardé avec le monde (objets.json, « sable_en_attente »).
var waiting: Dictionary = {}
var waiting_count := 0
# Changé depuis que le monde l'a noté pour l'enregistrer.
var waiting_changed := false
# Au-delà, le reste tombe tout de suite, comme avant la 0.1.4.
const MAX_WAITING := 8192
var _just_waiting: Array[Vector3i] = []
var _waiting_packed := {}
var _waiting_repack := true

func too_far(point: Vector3i) -> bool:
	return point.x < fall_low.x or point.x >= fall_high.x or point.z < fall_low.y or point.z >= fall_high.y

func _wait(point: Vector3i, freed: bool) -> void:
	var column := Vector2i(floori(point.x / float(POINTS)), floori(point.z / float(POINTS)))
	if not waiting.has(column):
		waiting[column] = {}
	if not waiting[column].has(point):
		waiting_count += 1
	waiting[column][point] = freed
	waiting_changed = true
	_waiting_repack = true

func waits(point: Vector3i) -> bool:
	return waiting_count > 0 and waiting.get(Vector2i(floori(point.x / float(POINTS)), floori(point.z / float(POINTS))), {}).has(point)

# Vérifié de nouveau : rend vrai si c'était du sol d'origine libéré.
func _stop_waiting(point: Vector3i) -> bool:
	var column := Vector2i(floori(point.x / float(POINTS)), floori(point.z / float(POINTS)))
	if not waiting.has(column) or not waiting[column].has(point):
		return false
	var freed: bool = waiting[column][point]
	waiting[column].erase(point)
	waiting_count -= 1
	waiting_changed = true
	_waiting_repack = true
	if waiting[column].is_empty():
		waiting.erase(column)
	return freed

# Ce qui attendait et qui est maintenant assez près est à vérifier ; rend combien de points.
func wake_waiting() -> int:
	var woken := 0
	for column: Vector2i in waiting.keys():
		if too_far(Vector3i(column.x * POINTS, 0, column.y * POINTS)):
			continue
		for point: Vector3i in waiting[column]:
			unstable[point] = true
			if waiting[column][point]:
				loosened[point] = true
		woken += waiting[column].size()
		waiting.erase(column)
	waiting_count -= woken
	waiting_changed = waiting_changed or woken > 0
	_waiting_repack = _waiting_repack or woken > 0
	return woken

# Tout est retombé ou attend : plus aucun droit de tomber, sauf au sol d'origine libéré qui tient seulement à ce qui attend, juste au-dessus ou à côté
# (_held_by_sides) : il attend avec.
func _all_settled() -> void:
	if not loosened.is_empty():
		while not _just_waiting.is_empty() and waiting_count < MAX_WAITING:
			var from: Vector3i = _just_waiting.pop_back()
			var near: Array[Vector3i] = [from + Vector3i.UP]
			for side: Vector3i in SIDES:
				for reach in range(1, CEILING_REACH + 1):
					near.append_array([from + side * reach, from + side * reach + Vector3i.UP])
			for point: Vector3i in near:
				if loosened.has(point) and not changes.has(point) and not waits(point) and solid(point) and (not solid(point + Vector3i.DOWN) or waits(point + Vector3i.DOWN)) and not is_stone(point):
					_wait(point, true)
					_just_waiting.append(point)
	_just_waiting.clear()
	loosened.clear()
	_moving.clear()

# Pour objets.json : les points du bas vers le haut, chaque nombre écrit comme l'écart avec celui d'avant, puis serrés (un tapis de 8192 grains : moins de
# 1 Ko). {} : rien n'attend.
func pack_waiting() -> Dictionary:
	if waiting_count == 0:
		return {}
	if not _waiting_repack:
		return _waiting_packed
	_waiting_repack = false
	var points := []
	for column: Vector2i in waiting:
		points.append_array(waiting[column].keys())
	points.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.y < b.y if a.y != b.y else (a.x < b.x if a.x != b.x else a.z < b.z))
	var count := points.size()
	var bytes := PackedByteArray()
	bytes.resize(count * 7)
	var last := Vector3i.ZERO
	for index in count:
		var point: Vector3i = points[index]
		bytes.encode_s16(index * 2, point.x - last.x)
		bytes.encode_s16((count + index) * 2, point.y - last.y)
		bytes.encode_s16((count * 2 + index) * 2, point.z - last.z)
		bytes[count * 6 + index] = int(waiting[Vector2i(floori(point.x / float(POINTS)), floori(point.z / float(POINTS)))][point])
		last = point
	_waiting_packed = {"format": 1, "nombre": count, "points": Marshalls.raw_to_base64(bytes.compress(FileAccess.COMPRESSION_DEFLATE))}
	return _waiting_packed

# Absent, abîmé ou d'un autre format : rien n'attend (le sable reste en l'air jusqu'à ce qu'on y touche).
func read_waiting(data: Variant) -> void:
	waiting.clear()
	waiting_count = 0
	if not data is Dictionary or int(data.get("format", 0)) != 1 or not data.get("points") is String:
		return
	var count := int(data.get("nombre", 0))
	if count < 1 or count > MAX_WAITING:
		return
	var packed := Marshalls.base64_to_raw(data.points)
	var bytes := packed.decompress(count * 7, FileAccess.COMPRESSION_DEFLATE) if not packed.is_empty() else packed
	if bytes.size() != count * 7:
		return
	var point := Vector3i.ZERO
	for index in count:
		point += Vector3i(bytes.decode_s16(index * 2), bytes.decode_s16((count + index) * 2), bytes.decode_s16((count * 2 + index) * 2))
		_wait(point, bytes[count * 6 + index] == 1)
	waiting_changed = false

const CEILING_REACH := 2

# 0.0.8.34 (demandes de l'utilisateur : « il ne faut pas que d'un coup toute la crevasse tombe au fond » ; choix « près
# du geste ») : le sol d'origine (jamais changé) ne tombe que si le joueur a lui-même creusé tout près, à GESTURE_REACH
# points au plus (1 m), et jamais en chaîne : une chute ne donne pas à ses voisins le droit de tomber. Mesuré avant : par
# carré de 64 m, 6 à 122 points du sol d'origine prêts à tomber ; un seul réveillé (un arbre coupé, de la terre posée à
# côté) en faisait bouger jusqu'à 2 842 en chaîne. loosened : points du sol d'origine qui ont le droit de tomber, jusqu'à
# ce que tout soit retombé. Ce que le joueur a posé, et ce qui est déjà tombé, obéit toujours à la gravité.
const GESTURE_REACH := 2
var loosened: Dictionary = {}
# Points arrivés là en tombant ou en glissant, jusqu'à ce que tout soit retombé : ils ne s'accrochent pas en plafond
# (mesuré : une colonne de terre retombait en bloc aux parois verticales de 3 m, ses morceaux collés à mi-hauteur).
var _moving: Dictionary = {}

# Le joueur vient de creuser ce point : le sol d'origine tout près peut tomber, et tout est vérifié autour.
func dug(point: Vector3i) -> void:
	for dx in range(-GESTURE_REACH, GESTURE_REACH + 1):
		for dy in range(-GESTURE_REACH, GESTURE_REACH + 1):
			for dz in range(-GESTURE_REACH, GESTURE_REACH + 1):
				var near := point + Vector3i(dx, dy, dz)
				loosened[near] = true
				unstable[near] = true

# Combien de points du sol d'origine vont tomber tout de suite (le premier rang, sans compter ceux qui suivront) : une
# grosse chute est montrée peu à peu, une petite se fait d'un coup (world.gd).
func natural_fall_size() -> int:
	var count := 0
	for point: Vector3i in loosened:
		if not changes.has(point) and not too_far(point) and fall_target(point) != point:
			count += 1
	return count

# Un mur porté (plein, avec du plein dessous, ou pierre) sur un des 4 côtés, à CEILING_REACH points au plus, en ne
# passant que par du plein.
func _held_by_sides(point: Vector3i) -> bool:
	for side in SIDES:
		for reach in range(1, CEILING_REACH + 1):
			var beside: Vector3i = point + side * reach
			if not solid(beside):
				break
			if is_stone(beside) or solid(beside + Vector3i.DOWN):
				return true
	return false

# Où tombe ou glisse ce point (lui-même s'il tient).
func fall_target(point: Vector3i) -> Vector3i:
	if point.y <= mother_rock_top or not solid(point) or is_stone(point):
		return point
	# 0.0.8.34 : le sol d'origine ne bouge que tout près d'un geste du joueur (loosened), jamais en chaîne.
	if not changes.has(point) and not loosened.has(point):
		return point
	var below := point + Vector3i.DOWN
	var loose: bool = materials.get(point, natural_kind(point)) in [SAND, MUD, SNOW, GRAVEL]
	if not solid(below):
		# 0.0.8.34 : ce qui est en train de tomber ne s'accroche pas au passage (_moving).
		if _moving.has(point):
			return below
		# 0.0.7.16 (l'utilisateur : en cassant un tronc, le plafond de terre d'une grotte s'est effondré en chaîne) : la
		# terre et l'argile tiennent en petit plafond, accrochées sur le côté à moins de CEILING_REACH points (1 m) d'un
		# mur porté. Une galerie de 2 m de large tient ; au milieu d'une grande salle, la terre tombe. Le sable, la boue,
		# la neige et le gravier tombent toujours.
		if not loose and _held_by_sides(point):
			return point
		return below
	# 0.0.7.33 (demande de l'utilisateur : en posant de la terre près d'un précipice, tout le bord s'est mis à glisser, lent et
	# lourd) : le sol d'origine (jamais changé) ne glisse pas en talus, il tombe seulement s'il n'a plus rien dessous. Les
	# falaises de la graine sont plus raides que le talus : chaque glissement réveillait le voisin, en chaîne le long du bord.
	if not changes.has(point):
		return point
	# Talus : un côté libre, et assez de vide en dessous de ce côté.
	# Sable et boue (0.0.5.20) glissent ; terre et argile tiennent mieux.
	var drop := 2 if loose else 3
	var first := absi(hash(point)) % 4
	for turn in range(4):
		var side: Vector3i = point + SIDES[(first + turn) % 4]
		if solid(side):
			continue
		var free := true
		for depth in range(1, drop):
			free = free and not solid(side + Vector3i.DOWN * depth)
		if free:
			return side + Vector3i.DOWN
	# 0.0.8.34 (règle prévue de longue date : le sable glisse au-delà d'environ 34°) : avec la seule règle du dessus, un
	# tas tenait jusqu'à 45° (une marche de 50 cm par 50 cm). Trois marches de suite du même côté (1,5 m de dénivelé sur
	# 1,5 m) : le point glisse sur la marche voisine, et de là plus bas. Il reste au plus deux marches pour trois pas :
	# 2 pour 3, soit 34°.
	if loose:
		for turn in range(4):
			var step: Vector3i = SIDES[(first + turn) % 4]
			if not solid(point + step) and solid(point + step + Vector3i.DOWN) and not solid(point + step * 2 + Vector3i.DOWN) and solid(point + step * 2 + Vector3i.DOWN * 2) and not solid(point + step * 3 + Vector3i.DOWN * 2):
				return point + step
	return point

# Un pas de chute : au plus « limit » points vérifiés, du plus bas au plus haut ; renvoie les points changés.
# 0.1.3.11 (bug signalé par l'utilisateur : un pavé de sable de 1950 sous-cellules) : budget_usec : une très grosse chute avance, après les
# « limit » premiers, tant qu'il reste du temps (avant : tout ranger, 3000 points, pour n'en vérifier que 96).
const MANY_UNSTABLE := 512
const PACKED_HALF := 1 << 20
const PACKED_MASK := (1 << 21) - 1

func _from_the_bottom() -> Array:
	var points: Array = unstable.keys()
	if points.size() < MANY_UNSTABLE:
		points.sort_custom(func(a: Vector3i, b: Vector3i): return a.y < b.y)
		return points
	# Le même ordre, du bas vers le haut, rangé par le moteur : un nombre par point, sa hauteur d'abord.
	var packed := PackedInt64Array()
	packed.resize(points.size())
	for index in points.size():
		var point: Vector3i = points[index]
		packed[index] = ((point.y + PACKED_HALF) << 42) | ((point.x + PACKED_HALF) << 21) | (point.z + PACKED_HALF)
	packed.sort()
	for index in packed.size():
		var one := packed[index]
		points[index] = Vector3i(((one >> 21) & PACKED_MASK) - PACKED_HALF, (one >> 42) - PACKED_HALF, (one & PACKED_MASK) - PACKED_HALF)
	return points

func settle_step(limit: int = 96, budget_usec := 0) -> Array[Vector3i]:
	var moved: Array[Vector3i] = []
	if unstable.is_empty():
		_all_settled()
		return moved
	var points := _from_the_bottom()
	var until := Time.get_ticks_usec() + budget_usec
	for index in points.size():
		if index >= limit and (budget_usec <= 0 or Time.get_ticks_usec() >= until):
			break
		var point: Vector3i = points[index]
		unstable.erase(point)
		if waiting_count > 0 and _stop_waiting(point):
			loosened[point] = true
		var target := fall_target(point)
		if target == point or absi(target.x) > 2 * fall_limit or absi(target.z) > 2 * fall_limit:
			continue
		# 0.1.4 (#156) : trop loin du joueur : il attend ; ce qui tombe déjà finit de tomber.
		if too_far(point) and not _moving.has(point) and waiting_count < MAX_WAITING:
			_wait(point, not changes.has(point))
			_just_waiting.append(point)
			continue
		var value := density(point)
		var kind: int = materials.get(point, natural_kind(point))
		if kind < 0:
			kind = DIRT
		set_density(target, maxf(value, ADDED), kind)
		set_density(point, DUG)
		_moving.erase(point)
		_moving[target] = true
		moved.append_array([point, target])
		wake(point)
		wake(target)
	if unstable.is_empty():
		_all_settled()
	return moved

# Mondes avec paramètres (0.0.5.16) ; les mondes sans paramètres gardent la génération de 0.0.5.15 (plus haut).
# 0.0.5.17 : version 2 (nouveaux mondes) : bords de désert irréguliers, relief continu toujours présent.
func _custom_desert(at: Vector2) -> bool:
	if int(generation_options.version) >= 2:
		at += Vector2(_warp.get_noise_2d(at.x, at.y), _warp.get_noise_2d(at.x + 97.0, at.y - 31.0)) * 2.5
	return _area_desert(Vector2i(floori(at.x/ZONE_METERS),floori(at.y/ZONE_METERS)))

# Désert d'un carré de 8 m (0.0.8.94 : à part, pour l'herbe : grass_checks).
func _area_desert(area: Vector2i) -> bool:
	if _deserts.has(area):
		return _deserts[area]
	if _zone_info(area).small_desert:
		_deserts[area] = true
		return true
	var reach_back := 7 if int(generation_options.version) >= 11 else (4 if int(generation_options.version) >= 7 else -1)
	for dx in range(-reach_back if reach_back > 0 else -3, 1):
		for dz in range(-reach_back if reach_back > 0 else -2, 1):
			var info := _zone_info(area + Vector2i(dx,dz))
			var offset := Vector2i(-dx,-dz)
			if offset in info.get("medium_desert",[]) or offset in info.get("big_desert",[]):
				_deserts[area] = true
				return true
	_deserts[area] = false
	return false

# 0.0.5.25 : reliefs, boue et poches d'argile des 9 zones autour, gardés par zone (calculés une fois).
var _forms_near: Dictionary = {}
var _regions_near: Dictionary = {}

func _landforms_near(here: Vector2i) -> Array:
	if not _forms_near.has(here):
		var result := []
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				result.append_array(_zone_info(here + Vector2i(dx, dz)).landforms)
		_forms_near[here] = result
	return _forms_near[here]

func _soil_regions_near(here: Vector2i) -> Array:
	if not _regions_near.has(here):
		var muds := []
		var pockets := []
		var pits := []
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var info := _zone_info(here + Vector2i(dx, dz))
				if info.has("mud"):
					muds.append(info.mud)
				if info.has("mud_pit"):
					pits.append(info.mud_pit)
				if info.has("clay"):
					pockets.append(info.clay)
		var muddy_holes := []
		if int(generation_options.get("version", 0)) >= 11:
			for form in _landforms_near(here):
				# 0.0.5.33 : un trou sur 3, choisi par la graine, a de la boue au fond.
				if form.kind in ["smooth_holes", "steep_holes"] and hash([_seed, form.center]) % 3 == 0:
					muddy_holes.append(form)
		_regions_near[here] = [muds, pockets, pits, muddy_holes]
	return _regions_near[here]

# 0.0.5.32 (version 10) : trous de boue : petite cuvette irrégulière, sans eau, dont on peut sortir.
func _pit_reach(at: Vector2, pit: Dictionary) -> float:
	return at.distance_to(pit.center) + _warp.get_noise_2d(at.x * 0.9 + 37.0, at.y * 0.9) * 0.8

func _mud_pit_depth(at: Vector2) -> float:
	var depth := 0.0
	if int(generation_options.version) >= 10:
		for pit in _soil_regions_near(Vector2i(floori(at.x / ZONE_METERS), floori(at.y / ZONE_METERS)))[2]:
			depth = maxf(depth, pit.depth * (1.0 - smoothstep(pit.radius * 0.3, pit.radius, _pit_reach(at, pit))))
	return depth

func _custom_height(at: Vector2) -> float:
	var here := Vector2i(floori(at.x/ZONE_METERS),floori(at.y/ZONE_METERS))
	var hill := 0.0
	var continuous := int(generation_options.version) >= 2
	if continuous:
		hill = _rolling(at)
	elif generation_options.low_hills == 0 and generation_options.high_hills == 0:
		hill = clampf(_noise.get_noise_2d(at.x, at.y) * 1.6 - 0.15, 0.0, 1.0) * HILL_HEIGHT + _bumps.get_noise_2d(at.x, at.y) * BUMP_HEIGHT
	var hole := 3.0
	var dig := 0.0
	var irregular_holes := int(generation_options.version) >= 12
	for form in _landforms_near(here):
		var offset: Vector2 = at - form.center
		var distance: float = offset.length()
		# 0.0.5.34 (version 12) : trous moins ronds.
		if form.height < 0 and irregular_holes:
			distance += _warp.get_noise_2d(at.x * 0.8 + 11.0, at.y * 0.8 - 23.0) * form.radius * 0.3
		var radius: float = form.radius
		if distance >= radius:
			continue
		var profile := 1.0 - smoothstep(radius*0.15,radius,distance)
		if form.kind == "steep_hills":
			var along: float = offset.dot(form.direction)
			profile *= 1.0 - smoothstep(-0.35,0.35,along)
		elif form.kind == "steep_holes":
			profile = 1.0 - smoothstep(radius-0.3,radius,distance)
		if form.height > 0:
			hill = maxf(hill,form.height*profile)
		else:
			hole = minf(hole,lerpf(3.0,form.height,profile))
			dig = minf(dig, form.height * profile)
	# Version 2 : les trous se creusent dans le relief (en dessous de la colline ou de la bosse où ils sont).
	if continuous:
		return _with_lakes(at, hill + dig - _mud_pit_depth(at))
	return minf(hill,hole)

# 0.0.5.17 : relief continu de la version 2, moins plat (demande de l'utilisateur) : collines douces plus
# fréquentes (3 m au plus), longues ondulations, petites bosses. Notre propre réglage, sans copier d'autre jeu.
const ROLLING_SIZE := 22.0
const ROLLING_HEIGHT := 0.7

func _rolling(at: Vector2) -> float:
	var hill := clampf(_noise.get_noise_2d(at.x, at.y) * 1.3 + 0.1, 0.0, 1.0)
	var swell := _noise.get_noise_2d(at.x * HILL_SIZE / ROLLING_SIZE + 311.0, at.y * HILL_SIZE / ROLLING_SIZE - 173.0)
	return HILL_HEIGHT * pow(hill, 1.3) + (swell * 0.5 + 0.5) * ROLLING_HEIGHT + _bumps.get_noise_2d(at.x, at.y) * BUMP_HEIGHT

# 0.0.5.19 : petits lacs (version 4) : cuvette sous le niveau de l'eau, petit bord au-dessus, autour ;
# niveau = relief continu au centre. Jamais près de l'apparition ni de la plage.
# 0.0.5.20 : lacs allongés (version 5, 1 × 2 zones) : même forme autour d'un segment (lac rond : segment nul).
const LAKE_BANK := 0.3
const LAKE_SHORE := 3.0

# Lacs d'une zone, sous une seule forme : début, fin (égaux pour un lac rond), rayon, fond.
# 0.0.5.21 (version 6) : lacs de 2 zones et grands lacs, bords irréguliers (« wobble ») et bord plat plus large
# (« bank ») sous l'eau débordante ; « soils » : 0 argile, 1 boue et argile, 2 boue, argile et terre.
var _lake_cache: Dictionary = {}

# 0.0.5.35 (version 13) : choix des lacs sur tout le monde, une seule fois : les plus grands d'abord, les autres là où
# il reste de la place (jamais deux eaux l'une sur l'autre). Même graine = même choix.
var _lakes_chosen: Dictionary = {}
var _lakes_chosen_ready := false

func _lake_choice() -> Dictionary:
	while _lake_choice_part():
		pass
	return _lakes_chosen

# 0.0.7.20 : le choix des lacs (environ 0,6 s) par morceaux de LAKE_CHOICE_PART zones, puis le tri ; vrai tant qu'il en
# reste. Même résultat que d'un coup (même ordre des zones : x, puis z).
const LAKE_CHOICE_PART := 16
var _lake_candidates: Array = []
var _lake_choice_at := 0

func _lake_choice_part() -> bool:
	if _lakes_chosen_ready:
		return false
	# Pendant le calcul, un appel imbriqué reçoit le choix (encore vide), comme avant.
	_lakes_chosen_ready = true
	if _lake_choice_at < 64 * 64:
		var x := -32 + _lake_choice_at / 64
		for z in range(-32 + _lake_choice_at % 64, -32 + _lake_choice_at % 64 + LAKE_CHOICE_PART):
			for lake in _raw_zone_lakes(Vector2i(x, z)):
				if _lake_ok(lake):
					_lake_candidates.append([lake, Vector2i(x, z)])
		_lake_choice_at += LAKE_CHOICE_PART
		_lakes_chosen_ready = false
		return true
	var candidates := _lake_candidates
	_lake_candidates = []
	candidates.sort_custom(func(a, b):
		if a[0].radius != b[0].radius:
			return a[0].radius > b[0].radius
		return a[1].x < b[1].x or (a[1].x == b[1].x and a[1].y < b[1].y))
	var kept := []
	for candidate in candidates:
		var lake: Dictionary = candidate[0]
		var free := true
		for other in kept:
			var gap := minf(_segment_distance(other.start, lake), _segment_distance(other.end, lake))
			gap = minf(gap, minf(_segment_distance(lake.start, other), _segment_distance(lake.end, other)))
			if gap < lake.radius + other.radius + 2.0 * (1.6 + LAKE_SHORE) + lake.wobble + other.wobble:
				free = false
				break
		if free:
			kept.append(lake)
			if not _lakes_chosen.has(candidate[1]):
				_lakes_chosen[candidate[1]] = []
			_lakes_chosen[candidate[1]].append(lake)
	return false

func _zone_lakes(area: Vector2i) -> Array:
	if _lake_cache.has(area):
		return _lake_cache[area]
	if int(generation_options.get("version", 0)) >= 13:
		var chosen: Array = _lake_choice().get(area, []).duplicate()
		chosen.append_array(_mountain_lakes_of(area))
		_lake_cache[area] = chosen
		return chosen
	var info := _zone_info(area)
	var result := []
	if info.has("lake"):
		result.append({"start": info.lake.center, "end": info.lake.center, "radius": info.lake.radius, "depth": info.lake.depth})
	if info.has("long_lake"):
		result.append(info.long_lake)
	result.append_array(_raw_zone_lakes(area))
	result = result.filter(func(lake): return _lake_ok(lake))
	# 0.0.5.21 : un lac qui chevaucherait celui d'une zone voisine plus « petite » (ordre X puis Z) n'est pas fait :
	# jamais deux eaux à des niveaux différents l'une sur l'autre.
	if int(generation_options.get("version", 0)) >= 6:
		result = result.filter(func(lake): return not _overlaps_earlier(area, lake))
	result.append_array(_mountain_lakes_of(area))
	_lake_cache[area] = result
	return result

func _lake_ok(lake: Dictionary) -> bool:
	for spot in _flat_spots:
		if _segment_distance(spot[0], lake) < spot[1] + lake.radius + lake.get("bank", 0.0) + LAKE_SHORE + 6.0:
			return false
	# 0.0.5.23 : pas de lac sur une montagne (son eau serait sous la pente).
	var mountains := _all_mountains() if int(generation_options.get("version", 0)) >= 8 else _mountains_near(lake.start)
	for found in mountains:
		if _segment_distance(found.center, lake) < found.radius * (found.stretch + 0.2) + lake.radius + LAKE_SHORE:
			return false
	return true

static func _segment_distance(at: Vector2, lake: Dictionary) -> float:
	var start: Vector2 = lake.start
	var line: Vector2 = lake.end - start
	if line.length_squared() < 0.0001:
		return at.distance_to(start)
	var t := clampf((at - start).dot(line) / line.length_squared(), 0.0, 1.0)
	return at.distance_to(start + line * t)

# Distance au lac, bords irréguliers en version 6 (jamais un rond ni un carré parfait).
func _lake_distance(at: Vector2, lake: Dictionary) -> float:
	var distance := _segment_distance(at, lake)
	var wobble: float = lake.get("wobble", 0.0)
	if wobble > 0.0:
		var scale: float = lake.get("wobble_scale", 1.3)
		distance += _warp.get_noise_2d(at.x * scale + 51.0, at.y * scale - 17.0) * wobble
	return distance

# Contour de l'eau autour du milieu du lac : s'arrête dans le petit bord plat, toujours au-dessus de l'eau.
func lake_outline(lake: Dictionary, sides: int = 72) -> PackedVector2Array:
	var center: Vector2 = (lake.start + lake.end) / 2.0
	var limit: float = lake.radius + lake.start.distance_to(lake.end) + lake.wobble * 2.0 + lake.bank
	var edge: float = lake.radius + lake.bank * 0.4
	var result := PackedVector2Array()
	for index in range(sides):
		var direction := Vector2.from_angle(TAU * index / sides)
		var reach := 0.0
		while reach < limit and _lake_distance(center + direction * reach, lake) < edge:
			reach += 0.75
		result.append(direction * reach)
	return result

func lake_level(lake: Dictionary) -> float:
	if lake.has("on_mountain"):
		if not lake.has("fixed_level"):
			lake.fixed_level = roundf((clampf(_custom_height(lake.start), -7.0, 3.0) + mountain_lift(lake.start)) * 1000.0) / 1000.0
		return lake.fixed_level
	# Génération 31 : lac abaissé par une rivière qui y arrive (les rivières sont tracées dès setup).
	if not _lake_drops.is_empty():
		var dropped: Variant = _lake_drops.get(lake_id(lake))
		if dropped != null:
			return dropped
	return roundf(_rolling((lake.start + lake.end) / 2.0) * 1000.0) / 1000.0

# Lacs qui peuvent toucher ce point (les allongés débordent jusqu'à deux zones plus loin, les grands trois).
# 0.0.5.23 : liste gardée par zone (seulement les lacs assez proches) : bien plus rapide, surtout au loin (LOD).
var _near_cache: Dictionary = {}

func _lakes_near(at: Vector2) -> Array:
	var here := Vector2i(floori(at.x / ZONE_METERS), floori(at.y / ZONE_METERS))
	if _near_cache.has(here):
		return _near_cache[here]
	var version := int(generation_options.get("version", 0))
	var reach := 9 if version >= 13 else (6 if version >= 7 else (3 if version >= 6 else (2 if version >= 5 else 1)))
	var middle := (Vector2(here) + Vector2(0.5, 0.5)) * ZONE_METERS
	var result := []
	for dx in range(-reach, reach + 1):
		for dz in range(-reach, reach + 1):
			for lake in _zone_lakes(here + Vector2i(dx, dz)):
				# Bord, bande de boue et d'argile (9 m) et demi-diagonale de la zone (5,7 m) compris.
				var margin: float = lake.radius + lake.get("bank", 0.0) + lake.get("wobble", 0.0) + LAKE_SHORE + 15.0 + (12.0 if version >= 32 else 0.0)
				if _segment_distance(middle, lake) < margin:
					result.append(lake)
	_near_cache[here] = result
	return result

# 0.0.5.34 (version 12) : petits lacs sur des replats des montagnes de terre douces, pas à flanc de pente : le sol s'aplanit
# autour, creusé côté montagne et remonté côté pente. Niveau : le sol au milieu du lac.
var _mountain_lake_zones: Dictionary = {}
var _mountain_lakes_ready := false
const TERRACE := 7.0

func _mountain_lakes_of(area: Vector2i) -> Array:
	if int(generation_options.get("version", 0)) < 12:
		return []
	if not _mountain_lakes_ready:
		_mountain_lakes_ready = true
		var placed := []
		for found in _all_mountains():
			if found.get("sand", false) or found.radius < found.height * 1.5:
				continue
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([_seed, found.center, "lacs"])
			var count := rng.randi_range(1, 3)
			var turn := rng.randf() * TAU
			for index in range(count):
				var angle: float = turn + TAU * index / count + rng.randf_range(-0.4, 0.4)
				var along: Vector2 = Vector2.from_angle(angle) * found.radius * rng.randf_range(0.3, 0.6)
				along.x *= found.stretch
				var middle: Vector2 = found.center + along.rotated(found.turn)
				var radius := rng.randf_range(3.5, 6.0)
				var lake := {"start": middle, "end": middle, "radius": radius, "depth": rng.randf_range(1.0, 2.0), "soils": rng.randi_range(0, 2), "turn": rng.randf() * TAU, "wobble": radius * 0.18, "wobble_scale": 1.3 * 5.0 / radius, "bank": 3.0, "on_mountain": true}
				if _lake_on_flat_spot(lake):
					continue
				# 0.0.6.3 (version 17) : jamais deux lacs de montagne qui se touchent : le replat de l'un écrasait le bord de
				# l'autre, et son eau restait en l'air d'un côté.
				if int(generation_options.get("version", 0)) >= 17 and placed.any(func(other): return other.start.distance_to(middle) < other.radius + radius + 2.0 * (3.0 + TERRACE)):
					continue
				placed.append(lake)
				var zone := Vector2i(floori(middle.x / ZONE_METERS), floori(middle.y / ZONE_METERS))
				if not _mountain_lake_zones.has(zone):
					_mountain_lake_zones[zone] = []
				_mountain_lake_zones[zone].append(lake)
	return _mountain_lake_zones.get(area, [])

func _lake_on_flat_spot(lake: Dictionary) -> bool:
	for spot in _flat_spots:
		if _segment_distance(spot[0], lake) < spot[1] + lake.radius + TERRACE + 6.0:
			return true
	return false

func _with_mountain_lakes(at: Vector2, height: float) -> float:
	if int(generation_options.get("version", 0)) < 12:
		return height
	for lake in _lakes_near(at):
		if not lake.has("on_mountain"):
			continue
		var distance := _lake_distance(at, lake)
		var radius: float = lake.radius
		if distance >= radius + lake.bank + TERRACE:
			continue
		var level := lake_level(lake)
		if distance < radius:
			height = level - 0.15 - lake.depth * (1.0 - smoothstep(radius * 0.3, radius, distance))
		else:
			height = lerpf(level + LAKE_BANK, height, smoothstep(radius + lake.bank, radius + lake.bank + TERRACE, distance))
	return height

func _with_lakes(at: Vector2, height: float) -> float:
	for lake in _lakes_near(at):
		if lake.has("on_mountain"):
			continue
		var distance := _lake_distance(at, lake)
		var radius: float = lake.radius
		var bank: float = lake.get("bank", 0.0)
		# Rive plus large pour les grands bords irréguliers (l'eau ne déborde jamais).
		var shore: float = LAKE_SHORE + (lake.wobble if lake.has("wobble_scale") else 0.0)
		if distance >= radius + bank + (maxf(shore, LAKE_SLOPE_REACH) if _lakes_v32 else shore):
			continue
		var level := lake_level(lake)
		if distance < radius:
			height = minf(height, level - 0.15 - lake.depth * (1.0 - smoothstep(radius * 0.3, radius, distance)))
		else:
			height = maxf(height, lerpf(level + LAKE_BANK, height, smoothstep(radius + bank, radius + bank + shore, distance)))
			if _lakes_v32:
				# Cuvette : le sol autour descend en pente douce (environ 1 pour 3) jusqu'à l'eau, plus raide seulement tout au bout.
				var out := distance - radius - bank
				height = minf(height, level + LAKE_BANK + out * LAKE_SLOPE + maxf(0.0, out - LAKE_SLOPE_REACH * 0.7) ** 2 * 0.25)
	return height

# Lacs qui commencent dans cette zone de 8 m (pour poser l'eau), avec leur niveau.
# 0.0.6.6 (#124) : lac sous ce point (dans son rayon), sinon {} ; identifiant stable d'un lac (son centre, au dixième).
func lake_at(at: Vector2) -> Dictionary:
	if _noise == null or int(generation_options.get("version", 0)) < 4:
		return {}
	for lake in _lakes_near(at):
		if _lake_distance(at, lake) < lake.radius:
			return lake
	return {}

static func lake_id(lake: Dictionary) -> String:
	var center: Vector2 = (lake.start + lake.end) / 2.0
	return "%d_%d" % [roundi(center.x * 10.0), roundi(center.y * 10.0)]

# Surface d'un lac en m² (disque, ou bande arrondie pour les lacs allongés).
static func lake_area(lake: Dictionary) -> float:
	var radius: float = lake.radius
	return PI * radius * radius + 2.0 * radius * lake.start.distance_to(lake.end)

# 0.0.9.6 (#326, piranhas) : tous les lacs du monde (génération 13 et plus : ceux de la plaine et ceux des montagnes),
# triés par identifiant (toujours le même ordre pour une graine) ; [] pour les générations plus anciennes.
func all_lakes() -> Array:
	if _noise == null or int(generation_options.get("version", 0)) < 13:
		return []
	var result := []
	for list in _lake_choice().values():
		result.append_array(list)
	_mountain_lakes_of(Vector2i.ZERO)
	for list in _mountain_lake_zones.values():
		result.append_array(list)
	result.sort_custom(func(a, b): return lake_id(a) < lake_id(b))
	return result

# 0.0.9.6 : distance au bord d'un lac (négative dedans), bords irréguliers compris.
func lake_edge_distance(at: Vector2, lake: Dictionary) -> float:
	return _lake_distance(at, lake) - float(lake.radius)

func lakes_in_zone(area: Vector2i) -> Array:
	if _noise == null or generation_options.is_empty():
		return []
	var result := []
	for lake in _zone_lakes(area):
		var entry: Dictionary = lake.duplicate()
		entry.level = lake_level(lake)
		entry.center = (lake.start + lake.end) / 2.0
		result.append(entry)
	return result

# 0.0.5.20 : sol des lacs et de l'argile (version 5) : boue au fond et au bord d'un lac (1 m sous la surface),
# argile dessous jusqu'à 2,5 m, et en poches dans la terre ; gardé par colonne de points.
# 0.0.5.21 (version 6) : grandes bandes autour des lacs, selon le lac : seulement de l'argile (environ une zone
# de large) ; boue (environ une demi-zone) d'un côté et argile de l'autre ; ou boue, argile et terre ; régions
# de boue d'environ 2 zones. « top » : matière en surface, sur « top_depth » mètres.
var _soils: Dictionary = {}
const MUD := 5
const CLAY := 4

func _soil(column: Vector2i) -> Dictionary:
	# 0.0.6.18 (#175) : une seule lecture du dictionnaire.
	var known: Variant = _soils.get(column)
	if known != null:
		return known
	var soil := {}
	var version := int(generation_options.get("version", 0))
	var at := Vector2(column) * STEP
	# 0.0.8.94 (optimisation F2, même résultat) : les régions de boue et d'argile de la zone, lues une fois (avant : 4).
	var regions: Array = _soil_regions_near(Vector2i(floori(at.x / ZONE_METERS), floori(at.y / ZONE_METERS))) if version >= 5 else []
	if version >= 6:
		_lake_soils(at, soil)
		for mud in regions[0]:
			if not soil.has("top") and at.distance_to(mud.center) + _warp.get_noise_2d(at.x * 0.9, at.y * 0.9) * 2.0 < mud.radius:
				soil.top = MUD
				soil.top_depth = 1.0
		for pit in regions[2]:
			if _pit_reach(at, pit) < pit.radius + 0.6:
				soil.top = MUD
				soil.top_depth = 1.5
		for form in regions[3]:
			if at.distance_to(form.center) + _warp.get_noise_2d(at.x * 0.9 + 37.0, at.y * 0.9) * 0.4 < form.radius * 0.9:
				soil.top = MUD
				soil.top_depth = 1.5
	elif version >= 5:
		for lake in _lakes_near(at):
			if _segment_distance(at, lake) < lake.radius + 1.0:
				soil.mud = 1.0
				soil.clay_bottom = 2.5
	if version >= 5:
		for pocket in regions[1]:
			if at.distance_to(pocket.center) < pocket.radius:
				soil.clay_top = minf(soil.get("clay_top", 99.0), pocket.top)
				soil.clay_bottom = maxf(soil.get("clay_bottom", 0.0), pocket.top + pocket.thickness)
	# 0.0.6.7 (version 20) : lit des rivières en gravier.
	if _rivers_on and not soil.has("top"):
		var river := river_near(at)
		if not river.is_empty() and river.distance < river.width:
			soil.top = GRAVEL
			soil.top_depth = 0.5
	# 0.0.6 (version 16) : éboulis de gravier au pied des montagnes de pierre, par plaques irrégulières.
	if version >= 16 and not soil.has("top"):
		for found in _mountains_near(at):
			if found.get("sand", false):
				continue
			# Tri rapide, sans bruit : loin du pied, rien à calculer.
			var rough: Vector2 = (at - found.center).rotated(-found.turn)
			rough.x /= found.stretch
			var rough_ratio: float = rough.length() / found.radius
			if rough_ratio < 0.4 or rough_ratio > 1.15:
				continue
			var ratio := _mountain_ratio(at, found)
			if ratio > 0.62 and ratio < 0.92 and _warp.get_noise_2d(at.x * 0.6 + 211.0, at.y * 0.6 - 37.0) > 0.12:
				soil.top = GRAVEL
				soil.top_depth = 0.8
				break
	_soils[column] = soil
	return soil

# Bandes de boue et d'argile autour des lacs (version 6) : un côté ou l'autre selon l'angle autour du lac.
func _lake_soils(at: Vector2, soil: Dictionary) -> void:
	for lake in _lakes_near(at):
		var radius: float = lake.radius
		var bank: float = lake.get("bank", 0.0)
		# 0.0.8.94 (optimisation F2, même résultat) : _lake_distance écrit ici ; un lac loin, même avec son bord déformé
		# (bruit entre -1 et 1, compté jusqu'à 1,5), est écarté sans calculer ce bruit.
		var distance := _segment_distance(at, lake)
		var wobble: float = lake.get("wobble", 0.0)
		if wobble > 0.0:
			if distance - wobble * 1.5 > radius + bank + 9.0:
				continue
			var scale: float = lake.get("wobble_scale", 1.3)
			distance += _warp.get_noise_2d(at.x * scale + 51.0, at.y * scale - 17.0) * wobble
		if distance > radius + bank + 9.0:
			continue
		var center: Vector2 = (lake.start + lake.end) / 2.0
		# Demande de l'utilisateur : une bande de 4 à 5 m autour du lac, par parts selon l'angle (bord irrégulier) :
		# tout argile ; moitié boue, moitié argile ; ou un tiers argile, un tiers herbe, un tiers boue.
		var turn: float = (at - center).angle() + lake.get("turn", 0.0) + _warp.get_noise_2d(at.x * 0.7, at.y * 0.7) * 0.6
		var share := fposmod(turn, TAU) / TAU
		var kind := -1
		var depth := 1.0
		var band := 4.5 + _warp.get_noise_2d(at.x * 0.5 + 9.0, at.y * 0.5) * 0.8
		if distance < radius + bank + band:
			match int(lake.get("soils", 1)):
				0:
					kind = CLAY
				1:
					kind = MUD if share < 0.5 else CLAY
				2:
					kind = CLAY if share < 1.0 / 3.0 else (-1 if share < 2.0 / 3.0 else MUD)
			# 0.0.6 (version 16) : environ 1 lac sur 3 a une rive de gravier (une plage de petits cailloux).
			if int(generation_options.get("version", 0)) >= 16 and absi(hash([_seed, roundi(center.x), roundi(center.y), "gravier"])) % 3 == 0:
				kind = GRAVEL
			# 0.0.6.24 (version 32) : un lac sur deux a une plage de sable (rive et bord du fond).
			if _lakes_v32 and absi(hash([_seed, roundi(center.x), roundi(center.y), "plage"])) % 2 == 0:
				kind = SAND
		# Fond du lac : boue si le lac en a, sinon argile.
		if distance < radius:
			kind = CLAY if int(lake.get("soils", 1)) == 0 else MUD
			if _lakes_v32 and distance > radius - 2.5 and absi(hash([_seed, roundi(center.x), roundi(center.y), "plage"])) % 2 == 0:
				kind = SAND
		if kind == CLAY:
			depth = 1.5
		if kind >= 0 and (not soil.has("top") or kind == MUD):
			soil.top = kind
			soil.top_depth = depth
			soil.clay_bottom = maxf(soil.get("clay_bottom", 0.0), 2.5)
# Rochers de la graine dans cette zone (version 4), sauf près de l'apparition, de la plage et dans un lac.
# 0.0.6.3 (version 17) : cailloux de la graine d'une zone : un peu partout, bien plus nombreux sur le gravier, au pied des
# montagnes et au bord des lacs ; jamais dans l'eau, une crevasse, une entrée de grotte, ni près de l'apparition.
# Taille 1 à 7 (rocks.gd, PEBBLE_SIZES), plus de petits que de gros ; forme 1 à 7. Même graine : mêmes cailloux.
const PEBBLE_TRIES := 24
const PEBBLE_SIZE_TOTAL := 100

# 0.0.6.4 (version 18) : minerais de chaque zone de 8 m (en sous-cellules de 50 cm), tirés selon la graine, chacun
# entièrement dans sa zone (on ne regarde jamais les voisines : rapide). Ils n'existent que là où le sol de la graine
# est de la bonne pierre : dans une zone en partie seulement de pierre, il y en a donc moins (en proportion).
# - Calcaire : 9 à 13 poches ou couches minces de 16 à 48 sous-cellules (≈ 8 % de la pierre claire ; un bord peut dépasser de la zone, coupé).
# - Charbon : 6 à 10 filons de 4 à 12 sous-cellules, allongés (≈ 1,5 % de la pierre claire et sombre), jamais dans le calcaire.
# - Silex : 3 à 6 rognons de 1 à 3 sous-cellules, au cœur de poches de calcaire.
var _ores_on := false
var _ores: Dictionary = {}

func _ores_of(zone: Vector3i) -> Dictionary:
	if _ores.has(zone):
		return _ores[zone]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, zone.x, zone.y, zone.z, "minerais"])
	var origin := Vector3(zone * POINTS)
	var lime := []
	for index in range(rng.randi_range(9, 13)):
		# Couche mince : épaisse de 1 à 1,5 sous-cellule, étalée à l'horizontale, tournée au hasard.
		var size := rng.randi_range(16, 48)
		var thick := rng.randf_range(0.9, 1.4)
		var stretch := rng.randf_range(1.0, 2.2)
		var width := sqrt(size / (4.18879 * thick * stretch))
		lime.append(_ore_shape(rng, origin, Vector3(width * stretch, thick, width)))
	var coal := []
	for index in range(rng.randi_range(6, 10)):
		# Filon allongé dans une direction au hasard.
		var size := rng.randi_range(4, 12)
		var side := rng.randf_range(0.75, 0.95)
		coal.append(_ore_shape(rng, origin, Vector3(size / (4.18879 * side * side), side, side), true))
	var flint := {}
	for index in range(mini(rng.randi_range(3, 6), lime.size())):
		var pocket: Dictionary = lime[index]
		var middle := Vector3i(pocket.center.round())
		var count := rng.randi_range(1, 3)
		for extra in [Vector3i.ZERO, Vector3i(1, 0, 0), Vector3i(0, 0, 1)].slice(0, count):
			flint[middle + extra] = true
	_ores[zone] = {"lime": lime, "coal": coal, "flint": flint}
	# 0.0.6.18 (#175) : centres et portées aussi en tableaux simples : la plupart des formes sont écartées sans lire leur dictionnaire.
	for key in ["lime", "coal"]:
		var centers := PackedVector3Array()
		var reaches := PackedFloat64Array()
		for shape: Dictionary in _ores[zone][key]:
			centers.append(shape.center)
			reaches.append(shape.reach)
		_ores[zone][key + "_centers"] = centers
		_ores[zone][key + "_reaches"] = reaches
	return _ores[zone]

# Ellipsoïde tourné (demi-axes en sous-cellules), centre n'importe où dans la zone : la partie qui dépasse est coupée.
func _ore_shape(rng: RandomNumberGenerator, origin: Vector3, half: Vector3, any_direction := false) -> Dictionary:
	var reach: float = maxf(half.x, maxf(half.y, half.z)) + 1.0
	var center := origin + Vector3(rng.randf_range(1.0, 14.0), rng.randf_range(1.0, 14.0), rng.randf_range(1.0, 14.0))
	var basis := Basis(Vector3.UP, rng.randf() * TAU)
	if any_direction:
		basis = Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU))
	return {"center": center, "inverse": basis.inverse(), "half": half, "reach": reach}

func _in_ore(point: Vector3i, shape: Dictionary) -> bool:
	var offset: Vector3 = Vector3(point) - shape.center
	if absf(offset.x) > shape.reach or absf(offset.y) > shape.reach or absf(offset.z) > shape.reach:
		return false
	var local: Vector3 = (shape.inverse * offset) / shape.half
	var inside := local.length_squared()
	# Bord irrégulier : chaque sous-cellule du bord entre ou non selon la graine (tiré seulement près du bord : plus rapide).
	if inside < 0.7 or inside > 1.3:
		return inside < 0.7
	var jitter := float(absi(hash([_seed, point.x, point.y, point.z])) % 1000) / 1000.0 - 0.5
	return inside < 1.0 + jitter * 0.6

func _ore(point: Vector3i, base: int) -> int:
	var zone := point_zone(point)
	var ores: Dictionary = _ores[zone] if _ores.has(zone) else _ores_of(zone)
	var at := Vector3(point)
	if base == STONE:
		var centers: PackedVector3Array = ores.lime_centers
		var reaches: PackedFloat64Array = ores.lime_reaches
		for index in range(centers.size()):
			var offset := at - centers[index]
			var reach := reaches[index]
			if absf(offset.x) > reach or absf(offset.y) > reach or absf(offset.z) > reach:
				continue
			if _in_ore(point, ores.lime[index]):
				return FLINT if ores.flint.has(point) else LIMESTONE
	var vein_centers: PackedVector3Array = ores.coal_centers
	var vein_reaches: PackedFloat64Array = ores.coal_reaches
	for index in range(vein_centers.size()):
		var offset := at - vein_centers[index]
		var reach := vein_reaches[index]
		if absf(offset.x) > reach or absf(offset.y) > reach or absf(offset.z) > reach:
			continue
		if _in_ore(point, ores.coal[index]):
			return COAL
	return base

func pebbles_in_zone(area: Vector2i) -> Array:
	if int(generation_options.get("version", 0)) < 17 or _noise == null:
		return []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, area.x, area.y, "cailloux"])
	var result := []
	for index in range(PEBBLE_TRIES):
		var at := Vector2(area) * ZONE_METERS + Vector2(rng.randf_range(0.1, 7.9), rng.randf_range(0.1, 7.9))
		var roll := rng.randf()
		var pick := rng.randi_range(1, PEBBLE_SIZE_TOTAL)
		var shape := rng.randi_range(1, 7)
		var turn := rng.randf_range(0.0, 360.0)
		var column := Vector2i(roundi(at.x / STEP), roundi(at.y / STEP))
		# Chance d'être gardé : 0,6 sur le gravier, 0,4 au bord d'un lac, 0,35 au pied d'une montagne, 0,06 ailleurs.
		# 0.0.9.53 (optimisation, mêmes cailloux) : le tirage d'abord, puis seulement ce qui peut encore le garder, le moins
		# long en premier (avant : la matière du sol, les montagnes et les lacs regardés pour les 24 essais).
		if roll >= 0.6:
			continue
		var kept := roll < 0.06
		if not kept and roll < 0.4:
			for lake in _lakes_near(at):
				var distance := _lake_distance(at, lake)
				if distance > lake.radius and distance < lake.radius + lake.get("bank", 0.0) + 4.0:
					kept = true
					break
		if not kept and roll < 0.35:
			for found in _mountains_near(at):
				if not found.get("sand", false):
					var ratio := _mountain_ratio(at, found)
					if ratio > 0.55 and ratio < 1.1:
						kept = true
						break
		# Le gravier en surface vient toujours de la couche du dessus du sol (_soil, « top ») : sans elle, rien d'autre à lire.
		if not kept and not (_soil(column).get("top", -1) == GRAVEL and surface_kind(column) == GRAVEL):
			continue
		var under := water_level_at(at) - ground_height(column)
		# 0.0.6.24 (version 32) : quelques cailloux aussi dans l'eau peu profonde des lacs (moins de 80 cm).
		var shallow := _lakes_v32 and under < 0.8 and river_level_at(at) == -INF
		if (under > -0.05 and not shallow) or in_crevasse(at) or cave_open(column):
			continue
		var near_spot := false
		for spot in _flat_spots:
			near_spot = near_spot or at.distance_to(spot[0]) < spot[1] + 1.0
		if near_spot:
			continue
		# Taille tirée selon les poids (plus de petits).
		var size := 1
		var weight: int = 0
		for each in range(7):
			weight += [30, 24, 18, 12, 8, 5, 3][each]
			if pick <= weight:
				size = each + 1
				break
		result.append({"id": "c%d_%d_%d" % [area.x, area.y, index], "x": at.x, "z": at.y, "taille": size, "forme": shape, "rotation": turn})
	# 0.0.6.4 (version 18) : silex en surface, petits (tailles 1 à 4) : environ 2 à 5 par zone, plus près de l'eau et
	# sur les pentes, jusqu'à 8 dans le gravier.
	if _ores_on:
		for index in range(8):
			var at := Vector2(area) * ZONE_METERS + Vector2(rng.randf_range(0.1, 7.9), rng.randf_range(0.1, 7.9))
			var roll := rng.randf()
			var pick := rng.randi_range(1, 100)
			var shape := rng.randi_range(1, 7)
			var turn := rng.randf_range(0.0, 360.0)
			var column := Vector2i(roundi(at.x / STEP), roundi(at.y / STEP))
			# Tirage d'abord : la pente et les lacs ne sont regardés que si le silex peut encore être gardé (plus rapide).
			var chance := 0.3
			if roll >= 0.3 and surface_kind(column) == GRAVEL:
				chance = 1.0
			elif roll >= 0.3 and roll < 0.6:
				var slope := absf(ground_height(column + Vector2i(4, 0)) - ground_height(column - Vector2i(4, 0))) + absf(ground_height(column + Vector2i(0, 4)) - ground_height(column - Vector2i(0, 4)))
				var wet := false
				for lake in _lakes_near(at):
					wet = wet or _lake_distance(at, lake) < lake.radius + lake.get("bank", 0.0) + 5.0
				if slope > 1.2 or wet:
					chance = 0.6
			if roll >= chance or water_level_at(at) > ground_height(column) - 0.05 or in_crevasse(at) or cave_open(column):
				continue
			var near_spot := false
			for spot in _flat_spots:
				near_spot = near_spot or at.distance_to(spot[0]) < spot[1] + 1.0
			if near_spot:
				continue
			var size := 1 if pick <= 40 else (2 if pick <= 70 else (3 if pick <= 90 else 4))
			# 0.0.6.5 (version 19) : silex de toutes les tailles, autant de gros que de petits.
			if int(generation_options.get("version", 0)) >= 19:
				size = 1 + (pick - 1) % 7
			result.append({"id": "s%d_%d_%d" % [area.x, area.y, index], "x": at.x, "z": at.y, "taille": size, "forme": shape, "rotation": turn, "silex": true})
	# 0.0.6.5 (version 19) : cailloux de calcaire, de toutes les tailles (autant de gros que de petits) : environ 2 par
	# zone, plus sur les pentes, au pied des montagnes, près de l'eau et dans le gravier.
	if int(generation_options.get("version", 0)) >= 19:
		for index in range(6):
			var at := Vector2(area) * ZONE_METERS + Vector2(rng.randf_range(0.1, 7.9), rng.randf_range(0.1, 7.9))
			var roll := rng.randf()
			var size := rng.randi_range(1, 7)
			var shape := rng.randi_range(1, 7)
			var turn := rng.randf_range(0.0, 360.0)
			var column := Vector2i(roundi(at.x / STEP), roundi(at.y / STEP))
			var chance := 0.25
			if roll >= 0.25 and roll < 0.55:
				var steep := absf(ground_height(column + Vector2i(4, 0)) - ground_height(column - Vector2i(4, 0))) + absf(ground_height(column + Vector2i(0, 4)) - ground_height(column - Vector2i(0, 4))) > 1.2
				var near := steep or surface_kind(column) == GRAVEL
				for lake in _lakes_near(at):
					near = near or _lake_distance(at, lake) < lake.radius + lake.get("bank", 0.0) + 5.0
				if near:
					chance = 0.55
			if roll >= chance or water_level_at(at) > ground_height(column) - 0.05 or in_crevasse(at) or cave_open(column):
				continue
			var near_spot := false
			for spot in _flat_spots:
				near_spot = near_spot or at.distance_to(spot[0]) < spot[1] + 1.0
			if near_spot:
				continue
			result.append({"id": "k%d_%d_%d" % [area.x, area.y, index], "x": at.x, "z": at.y, "taille": size, "forme": shape, "rotation": turn, "calcaire": true})
	# 0.0.8.29 (version 34, mesuré : 2 % des cailloux étaient placés là où il y a un rocher, les deux tiers entièrement
	# dedans) : aucun caillou sous un rocher de la graine.
	if _pebbles_clear_of_rocks:
		result = result.filter(func(pebble: Dictionary): return not _under_rock(Vector2(pebble.x, pebble.z), PEBBLE_DIAMETERS[int(pebble.taille) - 1] * 0.5))
	return result

# Diamètres des rochers et des cailloux (m), comme rocks.gd (SIZES, PEBBLE_SIZES), et demi-axes au sol de chaque forme.
const ROCK_DIAMETERS := [0.6, 0.9, 1.3, 1.9, 2.7, 3.8, 5.4]
const PEBBLE_DIAMETERS := [0.08, 0.12, 0.17, 0.24, 0.32, 0.45, 0.6]
const ROCK_FOOTPRINTS := [Vector2(1.0, 1.0), Vector2(1.35, 1.1), Vector2(0.75, 0.8), Vector2(1.0, 0.95), Vector2(1.7, 0.8), Vector2(1.0, 1.0), Vector2(1.1, 1.0)]
var _pebbles_clear_of_rocks := false
var _rock_lists: Dictionary = {}

# Rochers d'une zone, gardés (lecture seule).
func _rocks_seen(zone: Vector2i) -> Array:
	var kept: Variant = _rock_lists.get(zone)
	if kept != null:
		return kept
	# 0.0.9.51 (optimisation) : 4 000 zones (600 avant, à peine celles des animaux autour du joueur : tout était jeté puis relu).
	if _rock_lists.size() > 4000:
		_rock_lists.clear()
	var made := rocks_in_zone(zone)
	_rock_lists[zone] = made
	return made

# Vrai si ce point (avec une marge, m) est sous un rocher de la graine : sa zone et les zones voisines assez proches.
func _under_rock(at: Vector2, margin: float) -> bool:
	var area := Vector2i(floori(at.x / ZONE_METERS), floori(at.y / ZONE_METERS))
	var inside := at - Vector2(area) * ZONE_METERS
	# Le plus gros rocher (5,4 m, forme allongée) déborde de 4,6 m au plus.
	var reach := 4.7 + margin
	for dx in range(-1 if inside.x < reach else 0, (1 if inside.x > ZONE_METERS - reach else 0) + 1):
		for dz in range(-1 if inside.y < reach else 0, (1 if inside.y > ZONE_METERS - reach else 0) + 1):
			var zone := area + Vector2i(dx, dz)
			for rock: Dictionary in _rocks_seen(zone):
				var half: float = ROCK_DIAMETERS[int(rock.taille) - 1] * 0.5
				var axes: Vector2 = ROCK_FOOTPRINTS[int(rock.forme) - 1] * half + Vector2(margin, margin)
				var offset := (at - Vector2(float(rock.x), float(rock.z))).rotated(deg_to_rad(float(rock.get("rotation", 0.0))))
				if (offset.x / axes.x) * (offset.x / axes.x) + (offset.y / axes.y) * (offset.y / axes.y) < 1.0:
					return true
	return false

func rocks_in_zone(area: Vector2i) -> Array:
	if _noise == null or generation_options.is_empty():
		return []
	var result := []
	var index := 0
	for rock in _zone_info(area).get("rocks", []):
		var at := Vector2(rock.x, rock.z)
		var near_spot := false
		for spot in _flat_spots:
			near_spot = near_spot or at.distance_to(spot[0]) < spot[1] + 2.0
		var wet := false
		for lake in _lakes_near(at):
			wet = wet or _lake_distance(at, lake) < lake.radius + lake.get("bank", 0.0) + 1.5
		# 0.0.5.32 : pas de rocher dans un trou de boue.
		wet = wet or _mud_pit_depth(at) > 0.0
		wet = wet or cave_open(Vector2i(roundi(at.x / STEP), roundi(at.y / STEP)))
		wet = wet or in_crevasse(at)
		# 0.0.6.7 : ni dans une rivière.
		wet = wet or (_rivers_on and river_level_at(at) != -INF)
		if not near_spot and not wet:
			var entry: Dictionary = rock.duplicate()
			entry.id = "%d_%d_%d" % [area.x, area.y, index]
			# 0.0.6.4 (version 18) : environ 1 rocher sur 5 en calcaire ; 1 sur 4 de ceux-là cache un rognon de silex.
			if _ores_on:
				entry.calcaire = absi(hash([_seed, entry.id, "calcaire"])) % 5 == 0
				entry.silex = entry.calcaire and absi(hash([_seed, entry.id, "silex"])) % 4 == 0
			result.append(entry)
		index += 1
	return result

# Boue en surface (bord et fond d'un lac, version 5) ; argile ou boue en surface (version 6) : pas d'herbe.
func muddy(column: Vector2i) -> bool:
	if cave_open(column) or in_crevasse(Vector2(column) * STEP):
		return true
	return _soil(column).has("mud") or _soil(column).has("top") or mountain_stone(column) >= ground_height(column) - 0.01 or snow_depth(column) > 0.0

# 0.0.8.94 (optimisation F2 : l'herbe coûtait 2 ms par dalle de 8 m, 0,5 s à l'ouverture d'un monde) : pour chacun de
# ses 256 carrés d'herbe, une dalle demandait « désert ? grotte ouverte ? crevasse ? boue, gravier, rivière ? pierre de
# montagne ? neige ? aiguilles ? », alors que presque partout rien de tout cela n'existe à des dizaines de mètres.
# grass_checks dit, pour une dalle, lesquelles de ces questions peuvent avoir « oui » pour réponse (d'après les listes
# par zone de 8 m que ces mêmes questions lisent, et la distance de la dalle à chaque montagne, lac, tache de boue,
# pinède ou grotte : toute réponse « non » ici est le « non » que chaque point aurait donné) ; grass_blocked ne pose que
# celles-là. Même herbe au carré près (tests/herbe_test.gd compare les deux).
const GRASS_DESERT := 1
const GRASS_CAVE := 2
const GRASS_CREVASSE := 4
const GRASS_SOIL := 8
const GRASS_STONE := 16
const GRASS_SNOW := 32
const GRASS_NEEDLES := 64
const GRASS_ALL := 127
# Toute la dalle est du désert : aucun carré d'herbe (sauf motte posée, que le monde regarde lui-même).
const GRASS_NONE := 128

# Distance (m) d'un point au carré de la dalle (0 dedans). Les carrés d'herbe sont dans la dalle ; leurs colonnes de
# 50 cm vont jusqu'à son bord (colonnes 16 × dalle à 16 × dalle + 16).
static func _tile_distance(tile: Vector2i, at: Vector2) -> float:
	var dx := maxf(maxf(tile.x * ZONE_METERS - at.x, at.x - (tile.x + 1) * ZONE_METERS), 0.0)
	var dz := maxf(maxf(tile.y * ZONE_METERS - at.y, at.y - (tile.y + 1) * ZONE_METERS), 0.0)
	return sqrt(dx * dx + dz * dz)

# Marges : les bords sont déformés par un bruit (entre -1 et 1, compté ici jusqu'à 1,5), plus 25 cm pour les arrondis.
const _GRASS_NOISE := 1.5
const _GRASS_MARGIN := 0.25

func grass_checks(tile: Vector2i) -> int:
	if _noise == null or generation_options.is_empty():
		return GRASS_ALL
	var version := int(generation_options.get("version", 0))
	var found_checks := 0
	var middle := (Vector2(tile) + Vector2(0.5, 0.5)) * ZONE_METERS
	var half_diagonal := ZONE_METERS * 0.7072
	var rock_mountain := false
	var cave_zone := false
	if _rivers_on:
		rivers()
	if _needle_floor_on:
		forests()
	if version >= 14:
		caves_in_zone(Vector3i.ZERO)
	for zx in range(tile.x, tile.x + 2):
		for zz in range(tile.y, tile.y + 2):
			var zone := Vector2i(zx, zz)
			var zone_middle := (Vector2(zone) + Vector2(0.5, 0.5)) * ZONE_METERS
			# Montagnes : hors de 1,3 rayon (bord déformé de 0,2 rayon au plus), ni hauteur, ni pierre, ni neige, ni éboulis.
			for found in _mountains_near(zone_middle):
				var reach: float = found.radius * (1.0 + 0.2 * _GRASS_NOISE) + _GRASS_MARGIN
				if _tile_distance(tile, found.center) * minf(1.0, 1.0 / found.stretch) >= reach and found.height > 0.0:
					continue
				if found.get("sand", false):
					found_checks |= GRASS_DESERT
					continue
				rock_mountain = true
				found_checks |= GRASS_STONE
				if version >= 16:
					found_checks |= GRASS_SOIL
				if _snow_on and _snowy(found):
					found_checks |= GRASS_SNOW
			# Boue, argile du dessus, sable ou gravier des rives : à moins de  5,7 m du bord d'un lac (_lake_soils : bande de 4,5 m,
			# déformée de 0,8 m au plus).
			if version >= 5 and found_checks & GRASS_SOIL == 0:
				for lake in _lakes_near(zone_middle):
					if _segment_distance(middle, lake) - half_diagonal - lake.get("wobble", 0.0) * _GRASS_NOISE - _GRASS_MARGIN <= lake.radius + maxf(lake.get("bank", 0.0), 0.0) + 4.5 + 0.8 * _GRASS_NOISE:
						found_checks |= GRASS_SOIL
						break
			# Taches de boue, trous de boue, creux à fond de boue (_soil).
			if version >= 6 and found_checks & GRASS_SOIL == 0:
				var regions := _soil_regions_near(zone)
				for mud in regions[0]:
					if _tile_distance(tile, mud.center) < mud.radius + 2.0 * _GRASS_NOISE + _GRASS_MARGIN:
						found_checks |= GRASS_SOIL
				for pit in regions[2]:
					if _tile_distance(tile, pit.center) < pit.radius + 0.6 + 0.8 * _GRASS_NOISE + _GRASS_MARGIN:
						found_checks |= GRASS_SOIL
				for form in regions[3]:
					if _tile_distance(tile, form.center) < form.radius * 0.9 + 0.4 * _GRASS_NOISE + _GRASS_MARGIN:
						found_checks |= GRASS_SOIL
			# Lit de gravier des rivières.
			if _rivers_on and not _river_zones.get(zone, []).is_empty():
				found_checks |= GRASS_SOIL
			if version >= 14:
				if _cave_xz.has(zone):
					cave_zone = true
				if not _crevasses_near(zone).is_empty():
					found_checks |= GRASS_CREVASSE
			# Aiguilles : à l'intérieur d'une pinède (bord à 1,34 rayon au plus : forest_depth).
			if _needle_floor_on:
				for index in _forest_zones.get(zone, []):
					var forest: Dictionary = _forests[index]
					if forest.kind == FOREST_PINE and _tile_distance(tile, forest.center) < forest.radius * (1.16 + 0.12 * _GRASS_NOISE) + _GRASS_MARGIN:
						found_checks |= GRASS_NEEDLES
	# Désert : le point est décalé de 2,5 m au plus avant de lire le désert de son carré de 8 m (les 9 autour de la
	# dalle) ; le sable couvre les montagnes de sable, pas celles de pierre (is_desert).
	var deserts := 0
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			if _area_desert(tile + Vector2i(dx, dz)):
				deserts += 1
	if deserts == 9 and not rock_mountain:
		return GRASS_NONE
	if deserts > 0:
		found_checks |= GRASS_DESERT
	# Grotte ouverte : seulement si une boule de grotte touche le sol de la dalle.
	if cave_zone:
		var low := INF
		var high := -INF
		for x in range(tile.x * POINTS, tile.x * POINTS + POINTS + 1):
			for z in range(tile.y * POINTS, tile.y * POINTS + POINTS + 1):
				var ground := ground_height(Vector2i(x, z))
				low = minf(low, ground)
				high = maxf(high, ground)
		# Le point du sol : sa hauteur arrondie vers le bas à 50 cm.
		var low_point := floorf(low / STEP) * STEP
		var high_point := floorf(high / STEP) * STEP
		for y in range(floori(floori(low / STEP) / float(POINTS)), floori(floori(high / STEP) / float(POINTS)) + 1):
			for zx in range(tile.x, tile.x + 2):
				for zz in range(tile.y, tile.y + 2):
					for node in _cave_zones.get(Vector3i(zx, y, zz), []):
						var reach: float = node.radius + _GRASS_MARGIN
						if node.at.y - reach <= high_point and node.at.y + reach >= low_point and _tile_distance(tile, Vector2(node.at.x, node.at.z)) <= reach:
							found_checks |= GRASS_CAVE
	return found_checks

# Pas d'herbe ici d'après la graine (désert, boue, pierre, neige, aiguilles…) : seulement les questions de « checks ».
# Avec GRASS_ALL : is_desert(at) or muddy(column) or needle_floor(column), comme avant. « at » : dans la dalle.
func grass_blocked(column: Vector2i, at: Vector2, checks: int) -> bool:
	if checks & GRASS_NONE != 0:
		return true
	if checks & GRASS_DESERT != 0 and is_desert(at):
		return true
	if checks & GRASS_CAVE != 0 and cave_open(column):
		return true
	if checks & GRASS_CREVASSE != 0 and in_crevasse(Vector2(column) * STEP):
		return true
	# La pierre et la neige des montagnes avant la boue (plus rapides à savoir, et souvent « oui » en montagne).
	if checks & GRASS_STONE != 0 and mountain_stone(column) >= ground_height(column) - 0.01:
		return true
	if checks & GRASS_SNOW != 0 and snow_depth(column) > 0.0:
		return true
	if checks & GRASS_SOIL != 0:
		var soil := _soil(column)
		if soil.has("mud") or soil.has("top"):
			return true
	return checks & GRASS_NEEDLES != 0 and needle_floor(column)

# 0.0.5.23 (version 7) : montagnes, demandées par l'utilisateur (environ 7 % du sol ; les petites collines restent).
# Forme : pente douce au pied, plus raide au milieu, crêtes ; bord irrégulier. Jamais près de l'apparition.
# 0.0.8.13 : tirage des montagnes propre à ce terrain (un terrain = un fil de calcul ; mêmes nombres, sans verrou).
var _scan_rng := RandomNumberGenerator.new()
var _mountain_zones: Dictionary = {}
var _mountains_near_cache: Dictionary = {}
var _lifts: Dictionary = {}
const MOUNTAIN_REACH := 8
const MOUNTAINS_ALL := 0
const MOUNTAINS_ROCK := 1
const MOUNTAINS_SAND := 2

func _well_inside_desert(found: Dictionary) -> bool:
	if not _custom_desert(found.center):
		return false
	for index in range(8):
		if not _custom_desert(found.center + Vector2.from_angle(TAU * index / 8.0) * found.radius * 0.4):
			return false
	return true

func _zone_mountain(area: Vector2i) -> Dictionary:
	if not _mountain_zones.has(area):
		var found := Generation.zone_mountain(_seed, area, generation_options, _scan_rng)
		# Montagne de sable : seulement si son centre est dans un désert.
		if found.get("sand", false) and not _well_inside_desert(found):
			found = {}
		if not found.is_empty():
			for spot in _flat_spots:
				if found.center.distance_to(spot[0]) < spot[1] + found.radius * found.stretch + 10.0:
					found = {}
					break
		_mountain_zones[area] = found
	return _mountain_zones[area]

# Version 8 : montagnes plus larges : toutes trouvées une fois pour le monde (bien plus rapide que zone par zone).
var _mountain_list: Array = []
var _mountain_list_ready := false

func _all_mountains() -> Array:
	while _mountains_part():
		pass
	return _mountain_list

# 0.0.7.20 : la liste (environ 0,6 s) par rangées de zones (deux passages), puis le tri ; vrai tant qu'il en reste.
# Même résultat que d'un coup (même ordre des zones).
var _mountain_at := 0

func _mountains_part() -> bool:
	if _mountain_list_ready:
		return false
	# Pendant le calcul, un appel imbriqué reçoit la liste déjà trouvée, comme avant.
	_mountain_list_ready = true
	# 0.0.6.17 : jusqu'au bord des grands mondes (96 × 96 zones) ; ±40 zones avant (mêmes montagnes pour eux).
	var reach := maxi(40, half_zones + 8)
	var rows := 2 * reach
	if _mountain_at < 2 * rows:
		var x := -reach + _mountain_at % rows
		for z in range(-reach, reach):
			if _mountain_at < rows:
				var found := _zone_mountain(Vector2i(x, z))
				if not found.is_empty():
					_mountain_list.append(found)
				continue
			# 0.0.5.35 (version 13) : chaînes de montagnes, jamais près de l'apparition ni de la plage.
			for peak in Generation.mountain_chain(_seed, Vector2i(x, z), generation_options, _scan_rng):
				var clear := true
				for spot in _flat_spots:
					clear = clear and peak.center.distance_to(spot[0]) >= spot[1] + peak.radius * peak.stretch + 10.0
				if clear:
					_mountain_list.append(peak)
		_mountain_at += 1
		_mountain_list_ready = false
		return true
	# Jamais une montagne de sable sur une montagne de terre (elle la recouvrirait de sable).
	var rocks := _mountain_list.filter(func(found): return not found.get("sand", false))
	_mountain_list = _mountain_list.filter(func(found): return not found.get("sand", false) or rocks.all(func(rock): return rock.center.distance_to(found.center) > (rock.radius * rock.stretch + found.radius * found.stretch) * 1.1))
	return false

func _mountains_near(at: Vector2) -> Array:
	var here := Vector2i(floori(at.x / ZONE_METERS), floori(at.y / ZONE_METERS))
	if _mountains_near_cache.has(here):
		return _mountains_near_cache[here]
	var result := []
	var middle := (Vector2(here) + Vector2(0.5, 0.5)) * ZONE_METERS
	if int(generation_options.get("version", 0)) >= 8:
		for found in _all_mountains():
			if middle.distance_to(found.center) < found.radius * (found.stretch + 0.3) + 6.0:
				result.append(found)
	elif int(generation_options.get("version", 0)) >= 7:
		for dx in range(-MOUNTAIN_REACH, MOUNTAIN_REACH + 1):
			for dz in range(-MOUNTAIN_REACH, MOUNTAIN_REACH + 1):
				var found := _zone_mountain(here + Vector2i(dx, dz))
				if not found.is_empty() and middle.distance_to(found.center) < found.radius * (found.stretch + 0.2) + 6.0:
					result.append(found)
	_mountains_near_cache[here] = result
	return result

# Hauteur ajoutée par les montagnes à ce point (0 ailleurs).
func mountain_lift(at: Vector2, kind := MOUNTAINS_ALL) -> float:
	if _noise == null or generation_options.is_empty():
		return 0.0
	var lift := 0.0
	for found in _mountains_near(at):
		if (kind == MOUNTAINS_ROCK and found.get("sand", false)) or (kind == MOUNTAINS_SAND and not found.get("sand", false)):
			continue
		# Même calcul que _lift_of, écrit ici : appelé des milliers de fois, sans appel de fonction (plus rapide).
		var offset: Vector2 = (at - found.center).rotated(-found.turn)
		offset.x /= found.stretch
		var radius: float = found.radius
		var distance := offset.length() + _noise.get_noise_2d(at.x * 0.7 + 613.0, at.y * 0.7 - 211.0) * radius * 0.2
		if distance >= radius:
			continue
		var profile := 1.0 - smoothstep(0.0, 1.0, distance / radius)
		var ridge := 1.0 - absf(_noise.get_noise_2d(at.x * 1.6 - 401.0, at.y * 1.6 + 97.0))
		lift = maxf(lift, found.height * maxf(0.0, pow(profile, 1.3) + _ridge * profile * (ridge - 0.6)))
	return lift

# Distance au centre d'une montagne, en part de son rayon (bord irrégulier) : 0 au sommet, 1 au pied.
func _mountain_ratio(at: Vector2, found: Dictionary) -> float:
	var offset: Vector2 = (at - found.center).rotated(-found.turn)
	offset.x /= found.stretch
	var radius: float = found.radius
	return (offset.length() + _noise.get_noise_2d(at.x * 0.7 + 613.0, at.y * 0.7 - 211.0) * radius * 0.2) / radius

# Hauteur ajoutée par une seule montagne à ce point.
func _lift_of(at: Vector2, found: Dictionary) -> float:
	var ratio := _mountain_ratio(at, found)
	if ratio >= 1.0:
		return 0.0
	var profile := 1.0 - smoothstep(0.0, 1.0, ratio)
	var ridge := 1.0 - absf(_noise.get_noise_2d(at.x * 1.6 - 401.0, at.y * 1.6 + 97.0))
	return found.height * maxf(0.0, pow(profile, 1.3) + _ridge * profile * (ridge - 0.6))

# 0.0.6 (version 16) : environ 1 montagne sur 4 enneigée (jamais de sable), selon la graine.
func _snowy(found: Dictionary) -> bool:
	return not found.get("sand", false) and absi(hash([_seed, roundi(found.center.x), roundi(found.center.y), "neige"])) % 4 == 0

var _snow: Dictionary = {}
var _snowy_zones: Dictionary = {}
# Neige possible (version 16 et plus), lu une fois : natural_kind est appelé pour chaque point.
var _snow_on := false

# Épaisseur de neige (m) sur cette colonne : le haut des montagnes enneigées, limite irrégulière, plus fine au bord.
func snow_depth(column: Vector2i) -> float:
	if not _snow_on:
		return 0.0
	# 0.0.6.18 (#175) : une seule lecture du dictionnaire.
	var known: Variant = _snow.get(column)
	if known != null:
		return known
	var at := Vector2(column) * STEP
	# Zone sans montagne enneigée proche : rien à calculer (la plupart du monde, bien plus rapide).
	var zone := Vector2i(floori(at.x / ZONE_METERS), floori(at.y / ZONE_METERS))
	if not _snowy_zones.has(zone):
		_snowy_zones[zone] = _mountains_near(at).any(_snowy)
	if not _snowy_zones[zone]:
		return 0.0
	var depth := 0.0
	for found in _mountains_near(at):
		if not _snowy(found):
			continue
		var line: float = found.height * (0.55 + _warp.get_noise_2d(at.x * 0.35 + 71.0, at.y * 0.35 - 19.0) * 0.12)
		var lift := _lift_of(at, found)
		if lift > line:
			depth = maxf(depth, minf(SNOW_DEPTH, 0.15 + (lift - line) * 0.5))
	_snow[column] = depth
	return depth

# Hauteur (m) jusqu'où monte la pierre dans une montagne : le cœur de pierre monte vers le sommet (sommets
# rocheux), et parfois une plaque de pierre sur la pente. Très bas hors des montagnes.
func mountain_stone(column: Vector2i) -> float:
	# 0.0.6.18 (#175) : une seule lecture du dictionnaire.
	var known: Variant = _lifts.get(column)
	if known != null:
		return known
	var at := Vector2(column) * STEP
	var lift := mountain_lift(at, MOUNTAINS_ROCK)
	var top := -INF
	if lift > 0.0:
		top = stone_top * STEP + maxf(0.0, lift * 1.3 - 3.0)
		if lift > 4.0 and _warp.get_noise_2d(at.x * 2.3 + 400.0, at.y * 2.3 - 50.0) > 0.42:
			top = INF
	_lifts[column] = top
	return top

# Plus haut point possible dans une zone (pour savoir quelles zones de 8 m dessiner en hauteur).
func mountain_top(area: Vector2i) -> float:
	var highest := 0.0
	if _mountains_near((Vector2(area) + Vector2(0.5, 0.5)) * ZONE_METERS).is_empty():
		return highest
	for i in range(5):
		for j in range(5):
			highest = maxf(highest, mountain_lift((Vector2(area) + Vector2(i, j) / 4.0) * ZONE_METERS))
	return highest

func _raw_zone_lakes(area: Vector2i) -> Array:
	var info := _zone_info(area)
	var result := []
	for key in ["lake2", "lake4"]:
		if info.has(key):
			var lake: Dictionary = info[key].duplicate()
			lake.wobble = 1.3
			lake.bank = 1.6
			result.append(lake)
	# 0.0.5.23 (version 7) : petits lacs (2-3 zones), moyens (environ 10) et grands (environ 16) ; bord irrégulier
	# à l'échelle du lac (plus large et plus lent pour les grands).
	for key in ["lakes_small", "lakes_medium", "lakes_large"]:
		if info.has(key):
			var lake: Dictionary = info[key].duplicate()
			# 0.0.6.24 (version 32) : moitié moins de petits lacs (moins de lacs, en moyenne plus grands).
			if _lakes_v32 and key == "lakes_small" and absi(hash([_seed, area.x, area.y, "petit lac"])) % 2 == 0:
				continue
			lake.wobble = lake.radius * 0.18
			lake.wobble_scale = 1.3 * 5.0 / lake.radius
			lake.bank = 1.6
			result.append(lake)
	return result

func _overlaps_earlier(area: Vector2i, lake: Dictionary) -> bool:
	var lake_version := int(generation_options.get("version", 0))
	var reach := 12 if lake_version >= 13 else (8 if lake_version >= 7 else 3)
	for dx in range(-reach, reach + 1):
		for dz in range(-reach, reach + 1):
			var other_area := area + Vector2i(dx, dz)
			if other_area.x > area.x or (other_area.x == area.x and other_area.y >= area.y):
				continue
			for other in _raw_zone_lakes(other_area):
				var gap := minf(_segment_distance(other.start, lake), _segment_distance(other.end, lake))
				gap = minf(gap, minf(_segment_distance(lake.start, other), _segment_distance(lake.end, other)))
				if gap < lake.radius + other.radius + 2.0 * (1.6 + LAKE_SHORE) + maxf(2.6, lake.get("wobble", 0.0) + other.get("wobble", 0.0)):
					return true
	return false

# 0.0.5.22 (niveaux de détail) : niveau de l'eau d'un lac à ce point (sinon très bas), et matière en surface.
func water_level_at(at: Vector2) -> float:
	if _noise == null or int(generation_options.get("version", 0)) < 4:
		return -INF
	for lake in _lakes_near(at):
		if _lake_distance(at, lake) < lake.radius:
			return lake_level(lake)
	if _rivers_on:
		return river_level_at(at)
	return -INF

# Sol de la graine sans les rivières (le même calcul qu'avant 0.0.6.7) : c'est lui que suivent les rivières.
func _base_height(at: Vector2) -> float:
	return _with_crevasses(at, _with_mountain_lakes(at, clampf(_custom_height(at), -7.0, 3.0) + mountain_lift(at))) * _away_from_spots(at, 8.0)

# 0.0.6.7 (version 20) : rivières de la graine. Environ une montagne de pierre sur deux a une source sur son flanc ;
# de là, l'eau descend la pente par pas de 2 m (jamais en arrière, petites bosses franchies en creusant) jusqu'à un
# lac, une cuvette ou le bord du monde. Le lit, toujours en descente, est creusé dans le sol (fond en gravier) ; l'eau
# y coule à 50 cm au-dessus du fond. Rivières plus larges vers l'aval. Toutes trouvées une fois pour le monde.
const RIVER_DEPTH := 0.9
const RIVER_WATER := 0.5
const RIVER_STEP := 2.0
const RIVER_BANK := 1.5
var _rivers_on := false
var _river_lakes_on := false
var _rivers_downhill := false
# 0.0.6.24 (génération 32) : lacs en cuvette à pentes douces, plages de sable, moins de petits lacs, cailloux dans
# l'eau peu profonde ; rivières qui entrent tout droit dans les lacs, pente limitée, lit creusé un peu dans les lacs.
var _lakes_v32 := false
const LAKE_SLOPE := 0.3
const LAKE_SLOPE_REACH := 20.0
const RIVER_MAX_FALL := 1.0
var _rivers: Array = []
var _rivers_ready := false
var _river_zones: Dictionary = {}

func rivers() -> Array:
	if _prepare_stage >= 0 and not _preparing:
		prepare_step(1 << 40)
	if not _rivers_ready:
		_rivers_ready = true
		if _rivers_on:
			if int(generation_options.get("version", 0)) >= 30:
				_build_rivers_from_lakes()
			else:
				_build_rivers()
	return _rivers

# 0.0.7.20 : avec setup(..., false), montagnes, choix des lacs, rivières, crevasses et grottes de la graine (environ 2 s) en petites
# étapes (vitrine de l'accueil, une par image) ; même résultat que setup() d'un coup. Ne rien lire du terrain avant la
# fin (prepare_step vrai) ; rivers() termine d'un coup ce qui reste, au besoin.
# 0.0.9.21 (#327, D2) : plan de la graine gardé dans un cache (user://cache/graines/, au plus PLAN_KEEP fichiers, jamais
# dans le dossier du monde : les mondes restent légers) : l'état exact de la préparation (montagnes, lacs, rivières,
# crevasses, grottes et leurs calculs gardés), relu en 0,2 s au lieu de 1,3 s de calcul (PC). Il ne remplace jamais la
# graine : sa clé est la graine, les endroits plats, les options de génération et la version du jeu ; s'il manque, est
# abîmé ou ne correspond pas, tout est recalculé comme avant. Même état, au bit près (tests/plan_graine_test.gd).
const PLAN_FOLDER := "user://cache/graines/"
# Les tests en prennent un autre (res://.godot/essais/...), jamais celui du joueur.
static var plan_folder := PLAN_FOLDER
const PLAN_KEEP := 4
const PLAN_MAGIC := "ORBG2"
# 0.0.9.54 (optimisation : un monde rouvert prenait 370 Mo de plus qu'un monde neuf) : dans ces listes par zone, le même objet
# revient souvent (une boule de grotte est dans la liste de chaque zone qu'elle touche). var_to_bytes en écrivait une copie
# par zone, et la relecture en créait autant, pour chaque copie du terrain. Chaque objet est écrit une seule fois ; les listes
# gardent son numéro et, relues, se partagent les mêmes objets, comme dans l'état calculé.
const PLAN_SHARED := ["_cave_zones", "_crevasse_zones", "_lake_cache", "_lakes_chosen", "_near_cache", "_mountain_lake_zones", "_mountains_near_cache"]
var from_plan := false
var _plan_written := false
# Pas gardés non plus : les reliefs et les sols autour d'une zone, refaits à la demande à partir de _zone_infos (13 µs).
const PLAN_SKIP := ["from_plan", "_plan_written", "_forms_near", "_regions_near", "fall_low", "fall_high"]

func _plan_key() -> String:
	return var_to_str([_seed, _flat_spots, generation_options, str(ProjectSettings.get_setting("application/config/version", ""))])

func plan_path() -> String:
	return plan_folder + "%08x.bin" % (hash(_plan_key()) & 0xffffffff)

# Après setup(seed, spots, options, false) : l'état relu, vrai si le plan était là et bon (plus rien à préparer).
func read_plan() -> bool:
	if _noise == null or _prepare_stage < 0 or generation_options.is_empty():
		return false
	var file := FileAccess.open(plan_path(), FileAccess.READ)
	if file == null:
		return false
	var magic := file.get_pascal_string()
	var key := file.get_pascal_string()
	var size := file.get_64()
	if magic != PLAN_MAGIC or key != _plan_key() or size <= 0 or size > 256 * 1024 * 1024:
		return false
	var packed := file.get_buffer(file.get_length() - file.get_position())
	file.close()
	var bytes := packed.decompress(size, FileAccess.COMPRESSION_ZSTD)
	if bytes.size() != size:
		return false
	var plan: Variant = bytes_to_var(bytes)
	if not plan is Dictionary or not plan.has_all(["vars", "objects", "lists"]) or int(plan.vars.get("_prepare_stage", 0)) != -1:
		return false
	for name: String in plan.vars:
		set(name, plan.vars[name])
	for name: String in plan.lists:
		set(name, _unpack_lists(plan.lists[name], plan.objects))
	from_plan = true
	return true

# Après la préparation (prepare_step vrai) : l'état gardé pour la prochaine ouverture. Seulement ce que la préparation a
# rempli ou changé (comparé à un terrain juste préparé par setup). L'écriture se fait à côté (fil de calcul s'il y en a).
func write_plan(now := false) -> void:
	if from_plan or _plan_written or _noise == null or _prepare_stage >= 0 or generation_options.is_empty():
		return
	_plan_written = true
	var fresh: Object = (get_script() as GDScript).new()
	fresh.setup(_seed, _flat_spots, generation_options, false)
	var state := {}
	for property: Dictionary in get_property_list():
		if not property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE or property.type == TYPE_OBJECT or PLAN_SKIP.has(property.name):
			continue
		var value: Variant = get(property.name)
		var start: Variant = fresh.get(property.name)
		if value is Dictionary or value is Array:
			if not value.is_empty() or value.size() != start.size():
				state[property.name] = value
		elif typeof(value) != typeof(start) or value != start:
			state[property.name] = value
	var objects := []
	var known := {}
	var lists := {}
	for name: String in PLAN_SHARED:
		if state.has(name):
			lists[name] = _pack_lists(state[name], objects, known)
			state.erase(name)
	var bytes := var_to_bytes({"vars": state, "objects": objects, "lists": lists})
	var path := plan_path()
	var key := _plan_key()
	if OS.has_feature("threads") and not now:
		WorkerThreadPool.add_task(_store_plan.bind(path, key, bytes), false, "Plan de la graine")
	else:
		_store_plan(path, key, bytes)

# {zone: [objets]} → [zones, nombre d'objets de chacune, numéros de tous ces objets à la suite]. Un objet pas encore connu
# s'ajoute à objects : son numéro est sa place.
static func _pack_lists(zones: Dictionary, objects: Array, known: Dictionary) -> Array:
	var counts := PackedInt32Array()
	var numbers := PackedInt32Array()
	for list: Array in zones.values():
		counts.append(list.size())
		for item: Dictionary in list:
			var number: int = known.get(item, -1)
			if number < 0:
				number = objects.size()
				known[item] = number
				objects.append(item)
			numbers.append(number)
	return [zones.keys(), counts, numbers]

# L'inverse : tous les objets à la suite, puis une tranche par zone.
static func _unpack_lists(packed: Array, objects: Array) -> Dictionary:
	var keys: Array = packed[0]
	var counts: PackedInt32Array = packed[1]
	var numbers: PackedInt32Array = packed[2]
	var items := []
	items.resize(numbers.size())
	for index in range(numbers.size()):
		items[index] = objects[numbers[index]]
	var zones := {}
	var at := 0
	for index in range(counts.size()):
		zones[keys[index]] = items.slice(at, at + counts[index])
		at += counts[index]
	return zones

static func _store_plan(path: String, key: String, bytes: PackedByteArray) -> void:
	var folder := path.get_base_dir() + "/"
	DirAccess.make_dir_recursive_absolute(folder)
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return
	file.store_pascal_string(PLAN_MAGIC)
	file.store_pascal_string(key)
	file.store_64(bytes.size())
	file.store_buffer(bytes.compress(FileAccess.COMPRESSION_ZSTD))
	file.close()
	DirAccess.remove_absolute(path)
	DirAccess.rename_absolute(temporary, path)
	# Les plus anciens effacés (PLAN_KEEP gardés).
	var kept := []
	for name: String in DirAccess.get_files_at(folder):
		if name.ends_with(".bin"):
			kept.append([FileAccess.get_modified_time(folder + name), name])
	kept.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for index in range(PLAN_KEEP, kept.size()):
		DirAccess.remove_absolute(folder + kept[index][1])

# Mesures et tests : tous les plans effacés (ouverture « à froid »).
static func forget_plans() -> void:
	for name: String in DirAccess.get_files_at(plan_folder):
		DirAccess.remove_absolute(plan_folder + name)

var _prepare_stage := -1
var _preparing := false
var _river_lists: Array = []
var _river_at := 0


# 0.0.7.23 : avancement de la préparation (0 à 1) et son étape, pour la barre de l'écran de chargement.
# 0.1.4.1 (#408) : leur vraie part du temps, mesurée sur quatre graines (avant : 0,3 pour les lacs, qui en prennent 0,005 ; la barre y sautait de 8 à 41).
const PREPARE_WEIGHTS := [0.43, 0.005, 0.01, 0.175, 0.0, 0.0, 0.38]
const PREPARE_NAMES := ["Montagnes", "Lacs", "Lacs", "Rivières", "Rivières", "Crevasses", "Grottes"]

func prepare_progress() -> float:
	if _prepare_stage < 0:
		return 1.0
	var inside := 0.0
	match _prepare_stage:
		0:
			inside = _mountain_at / float(4 * maxi(40, half_zones + 8))
		1:
			inside = _lake_choice_at / float(64 * 64)
		2:
			inside = (_river_at + half_zones) / float(2 * half_zones)
		3:
			inside = _river_at / float(maxi(1, _river_lists[1].size())) if _river_lists.size() > 1 else 1.0
		5:
			inside = _crevasse_row / float(2 * half_zones)
		6:
			inside = _cave_at / float(2 * half_zones)
	var done := 0.0
	for stage in range(mini(_prepare_stage, PREPARE_WEIGHTS.size())):
		done += PREPARE_WEIGHTS[stage]
	var weight: float = PREPARE_WEIGHTS[_prepare_stage] if _prepare_stage < PREPARE_WEIGHTS.size() else 0.0
	return clampf(done + weight * clampf(inside, 0.0, 1.0), 0.0, 1.0)

func prepare_stage_name() -> String:
	return PREPARE_NAMES[_prepare_stage] if _prepare_stage >= 0 and _prepare_stage < PREPARE_NAMES.size() else "Rivières"
func prepare_step(budget_usec: int) -> bool:
	if _prepare_stage < 0:
		return true
	var deadline := Time.get_ticks_usec() + budget_usec
	_preparing = true
	# Comme rivers() : pendant le calcul, un appel imbriqué reçoit les rivières déjà tracées.
	_rivers_ready = true
	while true:
		match _prepare_stage:
			0:
				if not _mountains_part():
					_prepare_stage = 1
			1:
				if not _lake_choice_part():
					_prepare_stage = 2
					_river_lists = [[], [], {}]
					_river_at = -half_zones
			2:
				_river_lake_row(_river_at, _river_lists)
				_river_at += 1
				if _river_at >= half_zones:
					_prepare_stage = 3
					_river_at = 0
			3:
				if _river_at < _river_lists[1].size():
					_river_from(_river_lists[1][_river_at], _river_lists[0], _river_lists[1])
					_river_at += 1
				else:
					_prepare_stage = 4
			4:
				_finish_rivers()
				_river_lists = []
				_prepare_stage = 5
			5:
				# Crevasses puis grottes (celles-ci lisent les hauteurs, qui comptent les crevasses).
				if int(generation_options.get("version", 0)) < 14 or not _crevasses_part():
					_prepare_stage = 6
			_:
				if int(generation_options.get("version", 0)) < 14 or not _caves_part():
					_prepare_stage = -1
		if _prepare_stage < 0 or Time.get_ticks_usec() >= deadline:
			break
	_preparing = false
	_rivers_ready = _prepare_stage < 0
	return _prepare_stage < 0

# 0.0.6.22 (génération 30, #194) : chaque rivière part d'un lac de montagne, par son exutoire (le point le plus bas de
# sa rive), l'eau au niveau du lac ; elle descend jusqu'à un lac de la plaine ou se jette dans une rivière déjà tracée,
# au même niveau. Berges vérifiées tout du long (des deux côtés, aussi entre les points) : l'eau ne dépasse jamais la
# berge la plus basse ; à l'arrivée, jamais plus haute que le lac. Les mondes d'avant gardent leurs rivières.
func _build_rivers_from_lakes() -> void:
	var lists := _river_lake_lists()
	for source_lake: Dictionary in lists[1]:
		_river_from(source_lake, lists[0], lists[1])
	_finish_rivers()

# Lacs de plaine et lacs de montagne de tout le monde, chacun une seule fois (ordre des zones : x, puis z).
func _river_lake_lists() -> Array:
	var lists := [[], [], {}]
	for x in range(-half_zones, half_zones):
		_river_lake_row(x, lists)
	return lists

func _river_lake_row(x: int, lists: Array) -> void:
	var seen: Dictionary = lists[2]
	for z in range(-half_zones, half_zones):
		for lake in _zone_lakes(Vector2i(x, z)):
			# Un lac est listé dans chaque zone qu'il touche : retenu une seule fois (par sa position).
			var key := Vector2i(roundi(lake.start.x * 4.0), roundi(lake.start.y * 4.0))
			if seen.has(key):
				continue
			seen[key] = true
			if lake.has("on_mountain"):
				lists[1].append(lake)
			else:
				lists[0].append(lake)

# Une rivière, depuis un lac de montagne (rien si elle ne trouve pas de chemin).
func _river_from(source_lake: Dictionary, plains_lakes: Array, mountain_lakes: Array) -> void:
	var limit: float = half_zones * ZONE_METERS - 6.0
	var source_id := lake_id(source_lake)
	var level := lake_level(source_lake)
	# Exutoire : le point du contour dont le sol, un peu plus loin dehors, est le plus bas.
	var center: Vector2 = (source_lake.start + source_lake.end) / 2.0
	var outlet := Vector2.INF
	var outside := INF
	var heading := Vector2.ZERO
	for offset in lake_outline(source_lake, 36):
		# Le contour est donné par rapport au milieu du lac.
		var point: Vector2 = center + offset
		var away := offset.normalized()
		var lower := _base_height(point + away * 3.0)
		# 0.0.6.24 (version 32) : sortie la plus douce (sol dehors sous le lac, mais le moins possible) ; avant : la plus
		# basse, souvent au bord d'une falaise (l'eau tombait de 7 à 13 m dès la sortie).
		var better: bool = (lower < level - 0.5 and (outside > level - 0.5 or lower > outside)) if _lakes_v32 else lower < outside
		if better:
			outside = lower
			outlet = point
			heading = away
	if outlet == Vector2.INF or outside > level - 0.5 or absf(outlet.x) > limit or absf(outlet.y) > limit:
		return
	var target := Vector2.INF
	var target_level := INF
	for lake in plains_lakes:
		var middle: Vector2 = (lake.start + lake.end) / 2.0
		if lake_level(lake) < level - 2.0 and (target == Vector2.INF or middle.distance_to(outlet) < target.distance_to(outlet)):
			target = middle
	if target == Vector2.INF or target.distance_to(outlet) > 450.0:
		return
	var outward := heading
	var at := outlet
	var points := PackedVector2Array([at])
	var grounds := PackedFloat32Array([_base_height(at)])
	var climbed := 0.0
	var joined := {}
	var reached := {}
	for index in range(300):
		var best := Vector2.INF
		var best_height := INF
		var best_cost := INF
		for turn in range(12):
			var direction := Vector2.from_angle(TAU * turn / 12.0)
			if heading != Vector2.ZERO and direction.dot(heading) < 0.4:
				continue
			var next := at + direction * RIVER_STEP
			var height := _base_height(next)
			var cost := height + 0.35 * next.distance_to(target)
			if cost < best_cost:
				best_cost = cost
				best_height = height
				best = next
		if best == Vector2.INF or absf(best.x) > limit or absf(best.y) > limit:
			break
		var near_other_lake := false
		for lake in mountain_lakes:
			if (lake.start as Vector2).distance_to(source_lake.start) > 0.1:
				near_other_lake = near_other_lake or _lake_distance(best, lake) < lake.radius + lake.get("bank", 0.0) + 2.7 + RIVER_BANK + 1.5
		var hugs_source: bool = _lakes_v32 and index > 4 and _lake_distance(best, source_lake) < source_lake.radius + source_lake.get("bank", 0.0) + RIVER_BANK + 2.0
		if near_other_lake or hugs_source or (index > 3 and _lake_distance(best, source_lake) < source_lake.radius + 1.0):
			break
		var loops := false
		for earlier in range(points.size() - 3):
			loops = loops or points[earlier].distance_to(best) < RIVER_STEP * 0.75
		if loops:
			break
		climbed += maxf(0.0, best_height - grounds[grounds.size() - 1])
		if climbed > 20.0:
			break
		heading = (best - at).normalized()
		at = best
		points.append(at)
		grounds.append(best_height)
		# Se jette dans une rivière déjà tracée (au même niveau, voir plus bas).
		var other := river_near(at)
		if not other.is_empty() and other.distance < other.width + RIVER_BANK + 1.0:
			joined = other
			break
		# 0.0.6.24 (version 32) : près de la rive d'un lac de plaine, la rivière y entre tout droit (avant : elle pouvait
		# longer la rive, séparée du lac par un petit mur).
		if _lakes_v32:
			var shore_lake := {}
			for near_lake in _lakes_near(at):
				if not near_lake.has("on_mountain") and _lake_distance(at, near_lake) < near_lake.radius + near_lake.get("bank", 0.0) + 6.0:
					shore_lake = near_lake
			if not shore_lake.is_empty():
				var middle_of: Vector2 = (shore_lake.start + shore_lake.end) / 2.0
				for step in range(8):
					if not lake_at(at).is_empty():
						break
					at += (middle_of - at).normalized() * RIVER_STEP
					points.append(at)
					grounds.append(_base_height(at))
		var lake := lake_at(at)
		if not lake.is_empty():
			reached = lake
			break
	if points.size() < 8 or (joined.is_empty() and (reached.is_empty() or reached.has("on_mountain"))):
		return
	if _lakes_v32:
		# Lit creusé 2,5 m dans le lac de départ, sans y dessiner d'eau.
		points.insert(0, outlet - outward * 2.5)
		grounds.insert(0, grounds[0])
	var gap := SURFACE_GAP if _rivers_downhill else 0.0
	var beds := PackedFloat32Array()
	var widths := PackedFloat32Array()
	var lengths := PackedFloat32Array()
	for index in range(points.size()):
		var width := 1.1 + 1.6 * index / float(points.size() - 1)
		var before: Vector2 = points[maxi(index - 1, 0)]
		var after: Vector2 = points[mini(index + 1, points.size() - 1)]
		var across: Vector2 = (after - before).normalized().orthogonal()
		# Berge la plus basse : des deux côtés, au bord de l'eau et plus loin, ici et à mi-chemin du point suivant.
		var low_bank := INF
		for along in [0.0, 0.5]:
			var middle: Vector2 = points[index].lerp(after, along)
			for side in [-1.0, 1.0]:
				for reach in [width * 0.6, width, width + RIVER_BANK]:
					low_bank = minf(low_bank, _base_height(middle + across * side * reach))
		var bed: float = minf(grounds[index] - RIVER_DEPTH, low_bank - RIVER_WATER - 0.15)
		# L'eau sort du lac à son niveau et y reste tant qu'elle traverse la rive (sinon, le bord de l'eau du lac
		# resterait en l'air au-dessus du lit) ; elle descend ensuite.
		var in_rim: bool = _lake_distance(points[index], source_lake) < source_lake.radius + source_lake.get("bank", 0.0) + width + RIVER_BANK
		if index == 0 or (in_rim and beds[index - 1] >= level - RIVER_WATER - gap - 0.001):
			bed = level - RIVER_WATER - gap
		else:
			bed = minf(bed, beds[index - 1] - 0.02)
		lengths.append(0.0 if index == 0 else lengths[index - 1] + RIVER_STEP)
		beds.append(bed)
		widths.append(width)
	# 0.0.6.24 (version 32) : pente limitée (RIVER_MAX_FALL par pas de 2 m) : avant une chute, le lit se creuse plus tôt et
	# descend petit à petit (avant : d'un coup, un trou où l'eau tombait). La sortie du lac reste à son niveau.
	# Le lit qui touche encore le lac de départ reste à son niveau (sinon le bord du lac resterait en l'air) : ces premiers
	# points (keep) ne sont jamais abaissés.
	var keep := 2
	while keep < points.size() and _lake_distance(points[keep], source_lake) < source_lake.radius + source_lake.get("bank", 0.0) + widths[keep] * 2.0 + RIVER_BANK + 1.0:
		keep += 1
	if _lakes_v32:
		for index in range(beds.size() - 2, keep - 1, -1):
			beds[index] = minf(beds[index], beds[index + 1] + RIVER_MAX_FALL)
	# Arrivée (0.0.6.23) : l'eau finit juste sous la surface du lac ou de la rivière où elle se jette, et ne descend jamais
	# plus bas (avant : elle passait sous le niveau du lac et se voyait dessous) ; dans un lac, le ruban continue 2,5 m.
	var last := points.size() - 1
	var end_water: float = lake_level(reached) if joined.is_empty() else joined.bed + RIVER_WATER
	var end_bed := end_water - SURFACE_GAP - RIVER_WATER
	if not _rivers_downhill:
		# Génération 30 (0.0.6.22), gardée telle quelle.
		beds[last] = minf(beds[last], end_water - RIVER_WATER - 0.05)
		_add_river(points, beds, widths, lengths)
		return
	# Génération 31 : la rivière ne passe jamais sous l'eau où elle arrive. Dans une rivière : au même niveau, et
	# écartée si son lit passe nettement plus bas. Dans un lac de plaine : le lac est abaissé jusqu'à l'eau la plus
	# basse de la rivière (idée de l'utilisateur, 13.11.2026), au plus MAX_LAKE_DROP mètres ; l'eau de la rivière
	# finit 2 cm sous sa surface, le ruban continue 2,5 m dans le lac.
	var lowest := INF
	for bed: float in beds:
		lowest = minf(lowest, bed + RIVER_WATER)
	if not joined.is_empty():
		if lowest < end_water - 0.3:
			return
		for index in range(beds.size()):
			beds[index] = maxf(beds[index], end_bed)
		beds[last] = end_bed
		_add_river(points, beds, widths, lengths)
		_rivers[_rivers.size() - 1].fixe = keep
		return
	var lake_key := lake_id(reached)
	var lowered: float = minf(_lake_drops.get(lake_key, end_water), lowest)
	if end_water - lowered > MAX_LAKE_DROP:
		return
	_lake_drops[lake_key] = lowered
	# Le ruban s'arrête au bord de l'eau du lac (deux eaux transparentes l'une sur l'autre faisaient une tache sombre).
	var edge: float = reached.radius + reached.get("bank", 0.0) * 0.4
	var outside_point: Vector2 = points[last - 1]
	var inside_point: Vector2 = points[last]
	for step in range(12):
		var middle_point := outside_point.lerp(inside_point, 0.5)
		if _lake_distance(middle_point, reached) < edge:
			inside_point = middle_point
		else:
			outside_point = middle_point
	lengths[last] = lengths[last - 1] + points[last - 1].distance_to(outside_point)
	points[last] = outside_point
	if _lakes_v32:
		# Lit creusé 2,5 m dans le lac (raccord net), sans y dessiner d'eau (celle du lac suffit).
		points.append(points[points.size() - 1] + (points[points.size() - 1] - points[points.size() - 2]).normalized() * 2.5)
		beds.append(0.0)
		widths.append(widths[widths.size() - 1])
		lengths.append(lengths[lengths.size() - 1] + 2.5)
	_add_river(points, beds, widths, lengths)
	_rivers[_rivers.size() - 1].lac = reached
	if _lakes_v32:
		_rivers[_rivers.size() - 1].sans_fin = true
	_rivers[_rivers.size() - 1].fixe = keep

func _finish_rivers() -> void:
	# Fin des lacs abaissés : chaque rivière qui arrive dans un lac finit sous sa surface (niveau final, plusieurs rivières
	# pouvant abaisser le même lac), aussi le long de sa rive (le bord du lac a baissé avec lui).
	for river: Dictionary in _rivers:
		if not river.has("lac"):
			continue
		var lake: Dictionary = river.lac
		var surface_bed := lake_level(lake) - SURFACE_GAP - RIVER_WATER
		var reach: float = lake.radius + lake.get("bank", 0.0) + LAKE_SHORE + (lake.wobble if lake.has("wobble_scale") else 0.0)
		var beds: PackedFloat32Array = river.beds
		for index in range(beds.size()):
			if index == beds.size() - 1 or _lake_distance(river.points[index], lake) < reach + river.widths[index] + RIVER_BANK:
				beds[index] = minf(beds[index], surface_bed) if index < beds.size() - 1 else surface_bed
		if _lakes_v32:
			# Lac abaissé : la rivière descend vers lui petit à petit (pente limitée), pas d'un coup à la rive.
			for index in range(beds.size() - 2, int(river.get("fixe", 2)) - 1, -1):
				beds[index] = minf(beds[index], beds[index + 1] + RIVER_MAX_FALL)
		river.beds = beds
		river.erase("lac")
		river.erase("fixe")

# Génération 31 : lacs de plaine abaissés par les rivières qui y arrivent (identifiant → niveau).
var _lake_drops: Dictionary = {}
const MAX_LAKE_DROP := 6.0

# Écart entre la surface d'une rivière et celle du lac qu'elle touche : l'eau du lac passe dessus (pas de scintillement).
const SURFACE_GAP := 0.02

func _add_river(points: PackedVector2Array, beds: PackedFloat32Array, widths: PackedFloat32Array, lengths: PackedFloat32Array) -> void:
	_rivers.append({"points": points, "beds": beds, "widths": widths, "lengths": lengths})
	if _lakes_v32:
		_rivers[_rivers.size() - 1].sans_debut = true
	var river_index := _rivers.size() - 1
	for index in range(points.size() - 1):
		var reach: float = widths[index + 1] + RIVER_BANK + 1.0
		var low := Vector2i(((points[index].min(points[index + 1]) - Vector2.ONE * reach) / ZONE_METERS).floor())
		var high := Vector2i(((points[index].max(points[index + 1]) + Vector2.ONE * reach) / ZONE_METERS).floor())
		for x in range(low.x, high.x + 1):
			for z in range(low.y, high.y + 1):
				if not _river_zones.has(Vector2i(x, z)):
					_river_zones[Vector2i(x, z)] = []
				_river_zones[Vector2i(x, z)].append([river_index, index])

func _build_rivers() -> void:
	var limit: float = half_zones * ZONE_METERS - 6.0
	# Lacs du monde (de la plaine), pour guider chaque rivière vers le plus proche qui est plus bas que sa source.
	var plains_lakes := []
	# Lacs de montagne : une rivière n'en approche jamais (elle entaillerait leur bord : eau en l'air).
	var mountain_lakes := []
	var seen := {}
	for x in range(-half_zones, half_zones):
		for z in range(-half_zones, half_zones):
			for lake in _zone_lakes(Vector2i(x, z)):
				if not lake.has("on_mountain") and not seen.has(lake_id(lake)):
					seen[lake_id(lake)] = true
					plains_lakes.append(lake)
				elif lake.has("on_mountain") and not seen.has(lake_id(lake)):
					seen[lake_id(lake)] = true
					mountain_lakes.append(lake)
	for found in _all_mountains():
		if found.get("sand", false) or absi(hash([_seed, roundi(found.center.x), roundi(found.center.y), "riviere"])) % 2 != 0:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([_seed, roundi(found.center.x), roundi(found.center.y), "source"])
		var at: Vector2 = found.center + Vector2.from_angle(rng.randf() * TAU) * found.radius * 0.45
		if absf(at.x) > limit or absf(at.y) > limit or not lake_at(at).is_empty():
			continue
		var source_height := _base_height(at)
		var target := Vector2.INF
		for lake in plains_lakes:
			var middle: Vector2 = (lake.start + lake.end) / 2.0
			if lake_level(lake) < source_height - 2.0 and (target == Vector2.INF or middle.distance_to(at) < target.distance_to(at)):
				target = middle
		if target == Vector2.INF or target.distance_to(at) > 450.0:
			continue
		var points := PackedVector2Array([at])
		var grounds := PackedFloat32Array([source_height])
		var heading := Vector2.ZERO
		var climbed := 0.0
		for index in range(300):
			var best := Vector2.INF
			var best_height := INF
			var best_cost := INF
			# Le plus bas, un peu attiré par le lac visé (les bosses sont franchies en creusant le lit).
			for turn in range(12):
				var direction := Vector2.from_angle(TAU * turn / 12.0)
				if heading != Vector2.ZERO and direction.dot(heading) < 0.4:
					continue
				var next := at + direction * RIVER_STEP
				var height := _base_height(next)
				var cost := height + 0.35 * next.distance_to(target)
				if cost < best_cost:
					best_cost = cost
					best_height = height
					best = next
			if best == Vector2.INF or absf(best.x) > limit or absf(best.y) > limit:
				break
			var near_mountain_lake := false
			for lake in mountain_lakes:
				near_mountain_lake = near_mountain_lake or _lake_distance(best, lake) < lake.radius + lake.get("bank", 0.0) + 2.7 + RIVER_BANK + 1.5
			if near_mountain_lake:
				points.clear()
				break
			# Boucle : on repasse près d'un point d'avant (sauf les derniers).
			var loops := false
			for earlier in range(points.size() - 3):
				loops = loops or points[earlier].distance_to(best) < RIVER_STEP * 0.75
			if loops:
				break
			climbed += maxf(0.0, best_height - grounds[grounds.size() - 1])
			if climbed > 20.0:
				break
			heading = (best - at).normalized()
			at = best
			points.append(at)
			grounds.append(best_height)
			if not lake_at(at).is_empty():
				break
		if points.size() < 8 or lake_at(points[points.size() - 1]).is_empty() or lake_at(points[points.size() - 1]).has("on_mountain"):
			continue
		var beds := PackedFloat32Array()
		var widths := PackedFloat32Array()
		var lengths := PackedFloat32Array()
		for index in range(points.size()):
			var width := 1.1 + 1.6 * index / float(points.size() - 1)
			var before: Vector2 = points[maxi(index - 1, 0)]
			var after: Vector2 = points[mini(index + 1, points.size() - 1)]
			var across: Vector2 = (after - before).normalized().orthogonal() * (width + RIVER_BANK)
			# L'eau reste sous la berge la plus basse (rivière le long d'une pente : jamais d'eau en l'air d'un côté).
			var low_bank := minf(_base_height(points[index] + across), _base_height(points[index] - across))
			var bed: float = minf(grounds[index] - RIVER_DEPTH, low_bank - RIVER_WATER - 0.15)
			if index > 0:
				bed = minf(bed, beds[index - 1] - 0.02)
				lengths.append(lengths[index - 1] + RIVER_STEP)
			else:
				lengths.append(0.0)
			beds.append(bed)
			widths.append(width)
		var river := {"points": points, "beds": beds, "widths": widths, "lengths": lengths}
		_rivers.append(river)
		var river_index := _rivers.size() - 1
		for index in range(points.size() - 1):
			var reach: float = widths[index + 1] + RIVER_BANK + 1.0
			var low := Vector2i(((points[index].min(points[index + 1]) - Vector2.ONE * reach) / ZONE_METERS).floor())
			var high := Vector2i(((points[index].max(points[index + 1]) + Vector2.ONE * reach) / ZONE_METERS).floor())
			for x in range(low.x, high.x + 1):
				for z in range(low.y, high.y + 1):
					if not _river_zones.has(Vector2i(x, z)):
						_river_zones[Vector2i(x, z)] = []
					_river_zones[Vector2i(x, z)].append([river_index, index])

# Rivière la plus proche de ce point (distance au milieu du lit, largeur, fond et sens du courant), sinon {}.
func river_near(at: Vector2) -> Dictionary:
	if not _rivers_on:
		return {}
	rivers()
	var best := {}
	for entry in _river_zones.get(Vector2i(floori(at.x / ZONE_METERS), floori(at.y / ZONE_METERS)), []):
		var river: Dictionary = _rivers[entry[0]]
		var a: Vector2 = river.points[entry[1]]
		var b: Vector2 = river.points[entry[1] + 1]
		var t := clampf((at - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		var distance := at.distance_to(a.lerp(b, t))
		if best.is_empty() or distance < best.distance:
			best = {"distance": distance, "width": lerpf(river.widths[entry[1]], river.widths[entry[1] + 1], t), "bed": lerpf(river.beds[entry[1]], river.beds[entry[1] + 1], t), "direction": (b - a).normalized()}
	return best

func _with_rivers(at: Vector2, height: float) -> float:
	var river := river_near(at)
	if river.is_empty() or river.distance > river.width + RIVER_BANK:
		return height
	# Fond plat au milieu, berges en pente douce jusqu'au sol autour.
	var carved: float = river.bed + (RIVER_DEPTH + 0.4) * smoothstep(river.width * 0.55, river.width + RIVER_BANK, river.distance)
	# 0.0.6.22 (génération 30, #194) : berge plus franche : au bord du ruban d'eau (0,95 de la largeur), le sol est déjà
	# au-dessus de l'eau (avant : 25 cm dessous, le bord de l'eau flottait en l'air).
	if _river_lakes_on:
		carved = river.bed + (RIVER_DEPTH + 0.4) * smoothstep(river.width * 0.35, river.width * 0.95, river.distance)
	return minf(height, carved)

# Niveau de l'eau d'une rivière à ce point, -INF hors de la rivière.
func river_level_at(at: Vector2) -> float:
	var river := river_near(at)
	if river.is_empty() or river.distance > river.width:
		return -INF
	return river.bed + RIVER_WATER

func surface_kind(column: Vector2i) -> int:
	var top := Vector3i(column.x, floori(ground_height(column) / STEP), column.y)
	return natural_kind(top)

# 0.0.6.9 (version 21, #149, #138) : premiers arbres fruitiers, pommiers et noisetiers (trees.gd). Quelques-uns seulement :
# dans une zone sur fruit_trees (14 par défaut), un arbre seul ou un petit groupe de 2 à 3, plus souvent en lisière (près
# d'un lac, au pied d'une montagne, au bord d'un désert). Seulement sur l'herbe ; jamais dans l'eau, le sable, la boue,
# le gravier, la neige ni la pierre, ni sur une pente raide, ni contre un rocher. Les forêts viendront plus tard.
var _trees_on := false
const TREE_SLOPE := 0.45
const TREE_SPACING := 3.0
# 0.0.6.11 (version 22) : cinq tailles d'arbres (1 petit … 3 standard … 5 grand), tirées à part (le reste du tirage ne change pas) ;
# arbres plus grands : groupes plus espacés. Version 21 : ses trois variantes deviennent les tailles 3, 4 et 2.
var _tree_sizes_on := false
const TREE_SIZE_WEIGHTS := [15, 25, 30, 20, 10]
const TREE_SPACING_BIG := 5.0
const OLD_VARIANT_SIZES := [3, 4, 2]

func _tree_size(area: Vector2i, index: int) -> int:
	var pick := absi(hash([_seed, area.x, area.y, index, "taille"])) % 100
	for size in range(TREE_SIZE_WEIGHTS.size()):
		pick -= TREE_SIZE_WEIGHTS[size]
		if pick < 0:
			return size + 1
	return 3

# 0.0.9.21 (#327, F3) : arbres d'une zone gardés une fois calculés (la carte en demande 16 par carré, chaque colonne 3
# fois : arbres, branches mortes, rejets) ; trees_in_zone en donne une copie (le monde y écrit), trees_seen les donne
# tels quels (lecture seule).
var _tree_lists: Dictionary = {}

func trees_in_zone(area: Vector2i) -> Array:
	return trees_seen(area).duplicate(true)

func trees_seen(area: Vector2i) -> Array:
	var kept: Variant = _tree_lists.get(area)
	if kept != null:
		return kept
	if _tree_lists.size() > 2000:
		_tree_lists.clear()
	var made := _make_trees_in_zone(area)
	_tree_lists[area] = made
	return made

func _make_trees_in_zone(area: Vector2i) -> Array:
	if not _trees_on or _noise == null:
		return []
	var result := _fruit_trees(area)
	if _other_trees_on:
		result.append_array(_pines_and_lindens(area, result))
	if _forests_on:
		# 0.0.6.13 : les arbres isolés restent hors des forêts ; puis les arbres des forêts de la zone.
		result = result.filter(func(tree): return forest_at(Vector2(tree.x, tree.z)).is_empty())
		result.append_array(_forest_trees(area, result))
	if _tree_forms_on:
		for tree: Dictionary in result:
			tree.forme = absi(hash([_seed, float(tree.x), float(tree.z), "forme"])) % 3
	return result

var _tree_forms_on := false

func _fruit_trees(area: Vector2i) -> Array:
	var chances := int(generation_options.get("fruit_trees", 0))
	if chances <= 0:
		return []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, area.x, area.y, "arbres"])
	var center := Vector2(area) * ZONE_METERS + Vector2(rng.randf_range(1.5, 6.5), rng.randf_range(1.5, 6.5))
	var roll := rng.randf()
	var chance := 1.0 / chances
	if roll >= chance * 2.5 or (roll >= chance and not _meadow_edge(center)):
		return []
	var count := 1 if rng.randf() < 0.45 else rng.randi_range(2, 3)
	var kind := 0 if rng.randf() < 0.55 else 1
	var result := []
	for index in range(count):
		var at := center if index == 0 else center + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(3.5, 6.0) * (1.6 if _tree_sizes_on else 1.0)
		var entry := {"id": "a%d_%d_%d" % [area.x, area.y, index], "x": at.x, "z": at.y, "espece": kind if rng.randf() < 0.75 else 1 - kind, "variante": rng.randi_range(0, 2), "rotation": rng.randf_range(0.0, 360.0), "taille": rng.randf_range(0.85, 1.15)}
		# Taille de l'arbre (1 à 5) ; « taille » reste une petite variation d'échelle (plus petite en version 22).
		entry.classe = _tree_size(area, index) if _tree_sizes_on else OLD_VARIANT_SIZES[entry.variante]
		if _tree_sizes_on:
			entry.taille = 1.0 + (entry.taille - 1.0) * 0.4
		if _tree_spot_ok(at, result):
			result.append(entry)
	return result

# Lisière : à quelques mètres d'un lac, au pied d'une montagne ou au bord d'un désert.
func _meadow_edge(at: Vector2) -> bool:
	for lake in _lakes_near(at):
		var distance: float = _lake_distance(at, lake) - lake.radius - lake.get("bank", 0.0)
		if distance > 3.0 and distance < 14.0:
			return true
	for found in _mountains_near(at):
		if not found.get("sand", false):
			var ratio := _mountain_ratio(at, found)
			if ratio > 0.9 and ratio < 1.5:
				return true
	for index in range(4):
		if is_desert(at + Vector2.from_angle(TAU * index / 4.0) * 12.0):
			return true
	return false

func _tree_spot_ok(at: Vector2, placed: Array, slope_limit := TREE_SLOPE, spacing := -1.0) -> bool:
	var limit := half_zones * ZONE_METERS - 3.0
	if absf(at.x) > limit or absf(at.y) > limit:
		return false
	for tree in placed:
		if at.distance_to(Vector2(tree.x, tree.z)) < (spacing if spacing > 0.0 else (TREE_SPACING_BIG if _tree_sizes_on else TREE_SPACING)):
			return false
	for spot in _flat_spots:
		if at.distance_to(spot[0]) < spot[1] + 3.0:
			return false
	var column := Vector2i(roundi(at.x / STEP), roundi(at.y / STEP))
	if is_desert(at) or not surface_kind(column) in [-1, DIRT] or muddy(column) or cave_open(column) or in_crevasse(at) or _mud_pit_depth(at) > 0.0:
		return false
	var ground := ground_height(column)
	if water_level_at(at) > ground - 0.3:
		return false
	for lake in _lakes_near(at):
		if _lake_distance(at, lake) < lake.radius + lake.get("bank", 0.0) + 2.0:
			return false
	if _rivers_on:
		var river := river_near(at)
		if not river.is_empty() and river.distance < river.width + RIVER_BANK + 1.5:
			return false
	var slope := Vector2(ground_height(column + Vector2i(2, 0)) - ground_height(column - Vector2i(2, 0)), ground_height(column + Vector2i(0, 2)) - ground_height(column - Vector2i(0, 2))) / 2.0
	if slope.length() > slope_limit:
		return false
	# 0.0.9.21 (#327, F3) : rochers de la zone gardés (avant : recalculés à chaque essai d'arbre).
	for rock: Dictionary in _rocks_seen(Vector2i(floori(at.x / ZONE_METERS), floori(at.y / ZONE_METERS))):
		if at.distance_to(Vector2(rock.x, rock.z)) < 1.5 + 0.3 * float(rock.taille):
			return false
	return true

# 0.0.6.12 (version 23, #146) : pins sylvestres et tilleuls, seuls ou par 2 à 3, tirés à part des arbres fruitiers (ceux-ci
# ne changent pas). Dans une zone sur other_trees (16 par défaut) ; trois fois plus souvent au pied et sur les pentes douces
# des montagnes, où ce sont surtout des pins (ils supportent des pentes plus raides) ; deux fois plus en lisière, où ce sont
# plutôt des tilleuls. Grands arbres : 7 m au moins entre eux. Mêmes interdits que les arbres fruitiers (eau, sable, boue…).
const PINE := 2
const LINDEN := 3
const PINE_SLOPE := 0.7
const BIG_TREE_SPACING := 7.0
var _other_trees_on := false

func _pines_and_lindens(area: Vector2i, fruit: Array) -> Array:
	var chances := int(generation_options.get("other_trees", 0))
	if chances <= 0:
		return []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, area.x, area.y, "pins et tilleuls"])
	var center := Vector2(area) * ZONE_METERS + Vector2(rng.randf_range(1.5, 6.5), rng.randf_range(1.5, 6.5))
	var roll := rng.randf()
	var chance := 1.0 / chances
	if roll >= chance * 3.0:
		return []
	var mountain := _near_mountain_foot(center)
	if roll >= chance * (3.0 if mountain else (2.0 if _meadow_edge(center) else 1.0)):
		return []
	var count := 1 if rng.randf() < 0.4 else rng.randi_range(2, 3)
	var kind := PINE if rng.randf() < (0.85 if mountain else 0.35) else LINDEN
	var result := []
	var placed := fruit.duplicate()
	for index in range(count):
		var at := center if index == 0 else center + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(7.0, 11.0)
		var entry := {"id": "b%d_%d_%d" % [area.x, area.y, index], "x": at.x, "z": at.y, "espece": kind if rng.randf() < 0.85 else PINE + LINDEN - kind, "variante": 0, "rotation": rng.randf_range(0.0, 360.0), "taille": 1.0 + (rng.randf_range(0.85, 1.15) - 1.0) * 0.4}
		entry.classe = _tree_size(area, 10 + index)
		if _tree_spot_ok(at, placed, PINE_SLOPE if entry.espece == PINE else TREE_SLOPE, BIG_TREE_SPACING):
			result.append(entry)
			placed.append(entry)
	return result

# Au pied ou sur les pentes basses d'une montagne de terre et de pierre (pas de sable).
# 0.0.6.14 (version 25) : montagnes douces : les pins montent jusqu'aux trois quarts de la pente.
var _gentle_mountains := false
var _ridge := 0.3

func _near_mountain_foot(at: Vector2) -> bool:
	for found in _mountains_near(at):
		if not found.get("sand", false):
			var ratio := _mountain_ratio(at, found)
			if ratio > (0.2 if _gentle_mountains else 0.45) and ratio < 1.3:
				return true
	return false

# 0.0.6.13 (version 24, #138) : forêts. Deux sortes : pinède au pied et sur les pentes basses des montagnes (pins de toutes
# tailles, jeunes pins en lisière) et forêt de feuillus en plaine (grands tilleuls au cœur, noisetiers en sous-bois ;
# pommiers, noisetiers et petits tilleuls en lisière). Une forêt pour environ « forests » zones (230 par défaut : environ
# 18 forêts de 25 à 40 m de rayon, un cinquième du sol), bord irrégulier ; clairières d'herbe dans les grandes, parfois
# avec un arbre seul au milieu. Arbres sur une grille de 6,5 m un peu décalée : serrés au cœur, plus rares et plus petits
# vers la lisière. Mêmes interdits que les autres arbres (eau, sable, boue, pentes raides).
const FOREST_PINE := 0
const FOREST_BROADLEAF := 1
# 0.0.6.15 (version 26) : verger sauvage, en plaine : pommiers et noisetiers clairsemés dans l'herbe (environ 1 forêt de plaine sur 4).
const FOREST_ORCHARD := 2
const ORCHARD_SIZES := [10, 25, 35, 20, 10]
const FOREST_STEP := 5.5
const FOREST_CORE_SIZES := [5, 10, 25, 35, 25]
const FOREST_EDGE_SIZES := [35, 35, 20, 8, 2]
var _forests_on := false
var _forests: Array = []
var _forests_ready := false
var _forest_zones: Dictionary = {}

func forests() -> Array:
	if not _forests_on or _forests_ready:
		return _forests
	_forests_ready = true
	var chances := int(generation_options.get("forests", 0))
	if chances <= 0:
		return _forests
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, "forets"])
	var wanted := roundi(float(Generation.world_zones(int(generation_options.get("version", 0)))) / chances)
	var limit := half_zones * ZONE_METERS - 45.0
	for attempt in range(wanted * 4):
		if _forests.size() >= wanted:
			break
		var center := Vector2(rng.randf_range(-limit, limit), rng.randf_range(-limit, limit))
		# 0.0.6.14 (version 25) : environ 30 % des forêts naissent sur les pentes douces d'une montagne (pinèdes).
		var slope_roll := rng.randf()
		var hills: Array = _all_mountains().filter(func(found): return not found.get("sand", false) and found.radius > 40.0) if _gentle_mountains else []
		if not hills.is_empty() and slope_roll < 0.3:
			var hill: Dictionary = hills[rng.randi() % hills.size()]
			center = hill.center + Vector2.from_angle(rng.randf() * TAU) * hill.radius * rng.randf_range(0.6, 1.0)
			center = center.clamp(Vector2(-limit, -limit), Vector2(limit, limit))
		var radius := rng.randf_range(25.0, 40.0)
		var wobble := rng.randf() * TAU
		var clearing_roll := rng.randf()
		var clearings := []
		for k in range(2):
			clearings.append({"center": center + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, radius * 0.5), "radius": rng.randf_range(4.0, 7.5), "lone": rng.randf() < 0.4})
		var free := not is_desert(center) and lake_at(center).is_empty() and mountain_lift(center) < (14.0 if _gentle_mountains else 6.0)
		for spot in _flat_spots:
			free = free and center.distance_to(spot[0]) > spot[1] + radius + 8.0
		for other in _forests:
			free = free and center.distance_to(other.center) > (radius + other.radius) * 0.85
		if not free:
			continue
		# Grandes forêts : une ou deux clairières.
		var kept := []
		if radius > 33.0:
			kept = clearings.slice(0, 2 if clearing_roll < 0.4 else 1)
		var forest := {"index": _forests.size(), "center": center, "radius": radius, "wobble": wobble, "kind": FOREST_PINE if _near_mountain_foot(center) or mountain_lift(center) > 0.5 else FOREST_BROADLEAF, "clearings": kept}
		if _needle_floor_on and forest.kind == FOREST_BROADLEAF and absi(hash([_seed, forest.index, "verger"])) % 4 == 0:
			forest.kind = FOREST_ORCHARD
		_forests.append(forest)
		var reach := radius * 1.25
		for x in range(floori((center.x - reach) / ZONE_METERS), floori((center.x + reach) / ZONE_METERS) + 1):
			for z in range(floori((center.y - reach) / ZONE_METERS), floori((center.y + reach) / ZONE_METERS) + 1):
				if not _forest_zones.has(Vector2i(x, z)):
					_forest_zones[Vector2i(x, z)] = []
				_forest_zones[Vector2i(x, z)].append(forest.index)
	return _forests

# Profondeur dans une forêt : 1 au centre, 0 sur la lisière (bord irrégulier), négatif dehors.
func forest_depth(at: Vector2, forest: Dictionary) -> float:
	var offset: Vector2 = at - forest.center
	var edge: float = forest.radius * (1.0 + 0.16 * sin(offset.angle() * 3.0 + forest.wobble) + 0.12 * _warp.get_noise_2d(at.x * 0.09 + 31.0, at.y * 0.09 - 7.0))
	return 1.0 - offset.length() / edge

# Forêt à cet endroit ({"forest", "depth"}), vide hors des forêts.
func forest_at(at: Vector2) -> Dictionary:
	forests()
	for index in _forest_zones.get(Vector2i(floori(at.x / ZONE_METERS), floori(at.y / ZONE_METERS)), []):
		var depth := forest_depth(at, _forests[index])
		if depth > 0.0:
			return {"forest": _forests[index], "depth": depth}
	return {}

func _pick_size(weights: Array, key: Array) -> int:
	var pick := absi(hash(key)) % 100
	for size in range(weights.size()):
		pick -= weights[size]
		if pick < 0:
			return size + 1
	return 3

func _forest_trees(area: Vector2i, placed: Array) -> Array:
	forests()
	if not _forest_zones.has(area):
		return []
	var result := []
	var others := placed.duplicate()
	var low := Vector2(area) * ZONE_METERS
	for kx in range(ceili(low.x / FOREST_STEP), ceili((low.x + ZONE_METERS) / FOREST_STEP)):
		for kz in range(ceili(low.y / FOREST_STEP), ceili((low.y + ZONE_METERS) / FOREST_STEP)):
			var entry := forest_spot(kx, kz)
			if entry.is_empty():
				continue
			var at := Vector2(entry.x, entry.z)
			if _tree_spot_ok(at, others, PINE_SLOPE if entry.espece == PINE else TREE_SLOPE, 4.0):
				result.append(entry)
				others.append(entry)
	return result

# L'arbre de forêt prévu au point (kx, kz) de la grille, avant la dernière vérification (eau, pente, voisins :
# _tree_spot_ok) ; {} s'il n'y en a pas. 0.0.9.5 : sorti de _forest_trees, sans rien changer à l'ordre des tirages
# (mêmes arbres) : les écureuils s'en servent pour trouver les noisetiers (animal_species.gd).
func forest_spot(kx: int, kz: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, kx, kz, "foret"])
	var at := Vector2(kx, kz) * FOREST_STEP + Vector2(rng.randf_range(-2.0, 2.0), rng.randf_range(-2.0, 2.0))
	var found := forest_at(at)
	if found.is_empty():
		return {}
	var forest: Dictionary = found.forest
	var depth: float = found.depth
	var lone := false
	var in_clearing := false
	for clearing in forest.clearings:
		var distance: float = at.distance_to(clearing.center)
		if distance < clearing.radius:
			in_clearing = true
			lone = lone or (clearing.lone and distance < FOREST_STEP * 0.5)
	if in_clearing and not lone:
		return {}
	# Serrés au cœur, plus rares vers la lisière ; verger sauvage : clairsemé partout.
	var keep := lerpf(0.4, 0.92, smoothstep(0.0, 0.35, depth))
	if forest.kind == FOREST_ORCHARD:
		keep = lerpf(0.25, 0.5, smoothstep(0.0, 0.35, depth))
	if rng.randf() > keep:
		return {}
	var edge := depth < 0.22
	var kind := PINE
	if forest.kind == FOREST_BROADLEAF:
		var roll := rng.randf()
		if edge:
			kind = 1 if roll < 0.4 else (0 if roll < 0.7 else LINDEN)
		else:
			kind = LINDEN if roll < 0.75 else 1
	if forest.kind == FOREST_ORCHARD:
		kind = 0 if rng.randf() < 0.55 else 1
	var size := _pick_size(FOREST_EDGE_SIZES if edge else FOREST_CORE_SIZES, [_seed, kx, kz, "taille foret"])
	if forest.kind == FOREST_ORCHARD:
		size = _pick_size(ORCHARD_SIZES, [_seed, kx, kz, "taille verger"])
	if lone:
		size = 5
	var entry := {"id": "f%d_%d" % [kx, kz], "x": at.x, "z": at.y, "espece": kind, "variante": 0, "rotation": rng.randf_range(0.0, 360.0), "taille": rng.randf_range(0.95, 1.05), "classe": size, "foret": forest.index}
	# 0.0.6.16 (version 27) : lianes sur environ un tiers des tilleuls du cœur des forêts de feuillus.
	if _plants_on and kind == LINDEN and forest.kind == FOREST_BROADLEAF and depth >= 0.22 and absi(hash([_seed, kx, kz, "liane"])) % 100 < 35:
		entry.liane = true
	return entry

# 0.0.6.15 (version 26) : sol d'aiguilles sous les pinèdes (un peu en dedans de la lisière), gardé par colonne.
var _needle_floor_on := false
var _needle_columns: Dictionary = {}

func needle_floor(column: Vector2i) -> bool:
	if not _needle_floor_on:
		return false
	var known: Variant = _needle_columns.get(column)
	if known == null:
		var found := forest_at(Vector2(column) * STEP)
		known = not found.is_empty() and found.forest.kind == FOREST_PINE and found.depth > 0.06
		_needle_columns[column] = known
	return known

# 0.0.6.16 (version 27, #182) : plantes à fibres, par petites taches selon les milieux (plants.gd les dessine) :
# orties en lisière des feuillus et des vergers et au bord de l'eau ; lin en petites taches bleues dans les prairies ;
# herbes longues dans les prairies, les lisières et les clairières. Jamais dans l'eau, le sable, la boue, le gravier,
# la neige, la pierre ni sur la litière d'aiguilles. Pas de récolte dans la série 0.0.6.
const NETTLE := 0
const FLAX := 1
const TALL_GRASS := 2
# 0.0.9.7 (version 35, #328, demande de l'utilisateur) : la Ronronnelle, plante préférée de Brioche : RONRON_TUFTS touffes de
# 3 à 5 par monde, en lisière des forêts de feuillus (au soleil : juste en dedans de l'orée, forest_depth de 0 à
# RONRON_EDGE), une forêt après l'autre dans un ordre tiré de la graine ; la première touffe est celle du coin de Brioche
# (brioche_home : il s'y installera en 0.0.9.8). Calculées une fois, sur le fil principal (plants_in_zone n'est appelé que
# par world.gd) ; tirage à part (les autres plantes ne changent pas).
const RONRONNELLE := 3
const RONRON_TUFTS := 30
const RONRON_EDGE := 0.15
const RONRON_SPACING := 12.0
var _ronronnelle_on := false
var _ronron_tufts: Array = []
var _ronron_ready := false
var _plants_on := false
var _branches_on := false


# 0.0.7.26 (version 33, #212) : branches mortes au sol. En forêt : sur toute la surface (FOREST_BRANCHES par zone de 64 m²,
# environ une tous les 5 m²), de l'essence de l'arbre le plus proche (sinon celle de la forêt). Ailleurs : une fois sur 4,
# une sous la couronne d'un arbre seul. Chacune : longueur 30 à 90 cm, épaisseur 1,5 à 5 cm (plus épaisse si plus
# longue), droite (60 %) ou tordue, saine ou pourrie (40 %). Jamais dans l'eau.
const FOREST_BRANCHES := Vector2i(9, 16)

func dead_branches_in_zone(area: Vector2i) -> Array:
	if not _branches_on or _noise == null:
		return []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, area.x, area.y, "branches"])
	var trees := trees_seen(area)
	var spots := []
	var corner := Vector2(area) * ZONE_METERS
	for index in range(rng.randi_range(FOREST_BRANCHES.x, FOREST_BRANCHES.y)):
		var at := corner + Vector2(rng.randf(), rng.randf()) * ZONE_METERS
		var forest := forest_at(at)
		if forest.is_empty():
			continue
		var essence := 2 if int(forest.forest.get("kind", FOREST_PINE)) == FOREST_PINE else (0 if int(forest.forest.get("kind", 0)) == FOREST_ORCHARD else 3)
		var nearest := INF
		for tree: Dictionary in trees:
			var distance := at.distance_to(Vector2(float(tree.x), float(tree.z)))
			if distance < nearest and distance < 8.0:
				nearest = distance
				essence = int(tree.espece)
		spots.append([at, essence])
	for tree: Dictionary in trees:
		var spot := Vector2(float(tree.x), float(tree.z))
		if not forest_at(spot).is_empty() or rng.randf() >= 0.25:
			continue
		var crown := (0.8 + int(tree.get("classe", 3)) * 0.45) * float(tree.get("taille", 1.0))
		spots.append([spot + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.4, crown), int(tree.espece)])
	var result := []
	var number := 0
	for spot: Array in spots:
		var length := snappedf(rng.randf_range(0.3, 0.9), 0.01)
		var thickness := snappedf(clampf(1.5 + (length - 0.3) / 0.6 * 2.5 + rng.randf_range(-0.6, 0.6), 1.5, 5.0), 0.1)
		var straight := rng.randf() < 0.6
		var rotten := rng.randf() < 0.4
		var turn := rng.randf() * TAU
		number += 1
		var at: Vector2 = spot[0]
		if not lake_at(at).is_empty():
			continue
		result.append({"id": "b%d_%d_%d" % [area.x, area.y, number], "x": at.x, "z": at.y, "espece": int(spot[1]), "longueur": length, "epaisseur": thickness, "droite": straight, "pourrie": rotten, "rotation": turn})
	return result

# 0.0.7.26 (version 33, #212) : rejets droits au pied des noisetiers de la zone, 2 à 5 par noisetier, 60 à 150 cm,
# 1,5 à 3 cm, presque verticaux (penchés de 8° au plus) : les meilleurs manches.
func hazel_shoots_in_zone(area: Vector2i) -> Array:
	if not _branches_on or _noise == null:
		return []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, area.x, area.y, "rejets"])
	var result := []
	var number := 0
	for tree: Dictionary in trees_seen(area):
		if int(tree.espece) != 1:
			continue
		var scale := float(tree.get("taille", 1.0))
		for index in range(rng.randi_range(2, 5)):
			var angle := rng.randf() * TAU
			var at := Vector2(float(tree.x), float(tree.z)) + Vector2.from_angle(angle) * rng.randf_range(0.3, 0.7) * scale
			var length := snappedf(rng.randf_range(0.6, 1.5), 0.01)
			var thickness := snappedf(rng.randf_range(1.5, 3.0), 0.1)
			var tilt := deg_to_rad(rng.randf_range(0.0, 8.0))
			number += 1
			result.append({"id": "r%d_%d_%d" % [area.x, area.y, number], "x": at.x, "z": at.y, "longueur": length, "epaisseur": thickness, "penche": tilt, "direction": angle})
	return result
func plants_in_zone(area: Vector2i) -> Array:
	if not _plants_on or _noise == null:
		return []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, area.x, area.y, "plantes"])
	var result := []
	for patch in range(3):
		var center := Vector2(area) * ZONE_METERS + Vector2(rng.randf_range(0.5, 7.5), rng.randf_range(0.5, 7.5))
		var roll := rng.randf()
		var found := forest_at(center)
		var wet := false
		for lake in _lakes_near(center):
			var distance: float = _lake_distance(center, lake) - lake.radius - lake.get("bank", 0.0)
			wet = wet or (distance > 0.5 and distance < 6.0)
		if _rivers_on:
			var river := river_near(center)
			wet = wet or (not river.is_empty() and river.distance > river.width + RIVER_BANK and river.distance < river.width + RIVER_BANK + 5.0)
		var edge: bool = not found.is_empty() and found.forest.kind != FOREST_PINE and found.depth < 0.3
		var pine_wood: bool = not found.is_empty() and found.forest.kind == FOREST_PINE
		var meadow: bool = found.is_empty() or (not found.forest.clearings.is_empty() and found.forest.clearings.any(func(clearing): return center.distance_to(clearing.center) < clearing.radius))
		var kind := -1
		if (edge or wet) and roll < 0.45:
			kind = NETTLE
		elif meadow and not wet and roll < 0.05:
			kind = FLAX
		elif (meadow or edge) and not pine_wood and roll < 0.3:
			kind = TALL_GRASS
		if kind < 0:
			continue
		var count := rng.randi_range(3, 7) if kind == NETTLE else (rng.randi_range(6, 14) if kind == FLAX else rng.randi_range(3, 8))
		var spread := 2.5 if kind == FLAX else 1.6
		for index in range(count):
			var at := center + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, spread)
			var entry := {"x": at.x, "z": at.y, "plante": kind, "rotation": rng.randf_range(0.0, 360.0), "taille": rng.randf_range(0.85, 1.2)}
			# Le lin reste en prairie (ou en clairière), même au bord de sa tache.
			if kind == FLAX and not forest_at(at).is_empty() and not meadow:
				continue
			if kind == FLAX and not forest_at(at).is_empty() and not forest_at(at).forest.clearings.any(func(clearing): return at.distance_to(clearing.center) < clearing.radius):
				continue
			if _plant_spot_ok(at):
				result.append(entry)
	if _ronronnelle_on:
		for tuft: Dictionary in ronronnelle_tufts():
			if tuft.zone == area:
				for plant: Dictionary in tuft.plants:
					result.append(plant.duplicate())
	return result

# Touffes de Ronronnelle du monde ({"center", "zone", "plants"}), la première au coin de Nekoshi ; vide avant la version 35
# ou sans forêt de feuillus.
func ronronnelle_tufts() -> Array:
	if _ron_ready_or_off():
		return _ronron_tufts
	_ronron_ready = true
	var woods: Array = forests().filter(func(forest: Dictionary) -> bool: return int(forest.kind) == FOREST_BROADLEAF)
	if woods.is_empty():
		return _ronron_tufts
	var order: Array = []
	for forest: Dictionary in woods:
		order.append([hash([_seed, "ronronnelle", int(forest.index)]), int(forest.index)])
	order.sort()
	var centers: Array = []
	for round_index in range(6):
		for entry: Array in order:
			if centers.size() >= RONRON_TUFTS:
				break
			var forest: Dictionary = _forests[entry[1]]
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([entry[0], round_index])
			for attempt in range(10):
				var at: Vector2 = forest.center + Vector2.from_angle(rng.randf() * TAU) * float(forest.radius) * rng.randf_range(0.8, 1.05)
				var depth := forest_depth(at, forest)
				if depth < 0.0 or depth > RONRON_EDGE or not _plant_spot_ok(at):
					continue
				if centers.any(func(other: Vector2) -> bool: return other.distance_to(at) < RONRON_SPACING):
					continue
				centers.append(at)
				break
	for index in range(centers.size()):
		var center: Vector2 = centers[index]
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([_seed, "ronronnelle", index])
		var plants: Array = []
		for count in range(rng.randi_range(3, 5)):
			var at := center + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 0.9)
			var entry := {"x": at.x, "z": at.y, "plante": RONRONNELLE, "rotation": rng.randf_range(0.0, 360.0), "taille": rng.randf_range(0.85, 1.15)}
			if count == 0 or _plant_spot_ok(at):
				plants.append(entry)
		_ronron_tufts.append({"center": center, "zone": Vector2i(floori(center.x / ZONE_METERS), floori(center.y / ZONE_METERS)), "plants": plants})
	return _ronron_tufts

func _ron_ready_or_off() -> bool:
	return _ronron_ready or not _ronronnelle_on or not _plants_on

# Le coin de Brioche (0.0.9.8 : il y vivra) : à côté de la première touffe de Ronronnelle, à BRIOCHE_FROM_TUFT m ;
# Vector2.INF sans Ronronnelle (avant la version 35, ou sans forêt de feuillus).
const BRIOCHE_FROM_TUFT := 2.5
func brioche_home() -> Vector2:
	var tufts := ronronnelle_tufts()
	if tufts.is_empty():
		return Vector2.INF
	var center: Vector2 = tufts[0].center
	for step in range(8):
		var at := center + Vector2.from_angle(step * TAU / 8.0 + float(absi(_seed) % 8)) * BRIOCHE_FROM_TUFT
		if _plant_spot_ok(at):
			return at
	return center

func _plant_spot_ok(at: Vector2) -> bool:
	var limit := half_zones * ZONE_METERS - 2.0
	if absf(at.x) > limit or absf(at.y) > limit:
		return false
	for spot in _flat_spots:
		if at.distance_to(spot[0]) < spot[1] + 1.0:
			return false
	var column := Vector2i(roundi(at.x / STEP), roundi(at.y / STEP))
	if is_desert(at) or not surface_kind(column) in [-1, DIRT] or muddy(column) or needle_floor(column) or cave_open(column) or in_crevasse(at):
		return false
	var ground := ground_height(column)
	if water_level_at(at) > ground - 0.1:
		return false
	for lake in _lakes_near(at):
		if _lake_distance(at, lake) < lake.radius + lake.get("bank", 0.0) + 0.3:
			return false
	var slope := Vector2(ground_height(column + Vector2i(2, 0)) - ground_height(column - Vector2i(2, 0)), ground_height(column + Vector2i(0, 2)) - ground_height(column - Vector2i(0, 2))) / 2.0
	return slope.length() < 0.6

# 0.0.6.18 (#175) : les calculs gardés par point (hauteurs, sols, neige, pierre des montagnes, désert, aiguilles) grandissaient
# sans fin en voyageant (près de 250 Mo après 600 m). Quand une colonne de 8 m quitte la vue, on les oublie ; ils se
# recalculent à l'identique si on revient (même graine = même résultat).
func forget_column(zone_column: Vector2i) -> void:
	var low := zone_column * POINTS - Vector2i(2, 2)
	for x in range(low.x, low.x + POINTS + 4):
		for z in range(low.y, low.y + POINTS + 4):
			var column := Vector2i(x, z)
			_heights.erase(column)
			_soils.erase(column)
			_snow.erase(column)
			_lifts.erase(column)
			_desert_columns.erase(column)
			_needle_columns.erase(column)
