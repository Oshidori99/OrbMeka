extends "res://scripts/terrain/smooth_terrain.gd"
# 0.1.1.3 (#289, demande de l'utilisateur) : le monde de test : 64 × 64 m (8 × 8 zones), moitié moins profond et moins haut qu'un
# monde normal, toujours le même, avec un exemple de chaque chose du jeu : les cinq tailles de chaque arbre, chaque plante,
# chaque taille et chaque forme de rocher et de caillou, chaque matière du sol, un étang, une petite colline, une grotte qui
# descend jusqu'à la Roche-mère, et toutes les espèces d'animaux.
#
# Rien n'est tiré au hasard ici : tout est écrit dans les listes ci-dessous. Les mondes normaux ne passent jamais par ce
# fichier : leur génération et son numéro ne changent pas.
#
# Un monde de test se reconnaît à MARK dans ses réglages de génération (options()) ; make() donne le bon terrain.
#
# Le plan, vu de dessus (x vers la droite, z vers le bas, en mètres) :
#
#   -30            -5   0        10            30
#   feuillus             Nekoshi     colline et grotte
#   (tilleuls, noisetiers, pommiers)
#   rochers              arrivée     cailloux, plantes
#   renard              (plat)  plage   sphères
#   étang (piranhas)     matières du sol   pins (rats démons)

const MARK := "monde_test"
const SEED := 640113
const HALF_ZONES := 4
# Moitié des couches d'un monde normal : 2,5 m de terre, 10 m de pierre, 10 m de pierre sombre, Roche-mère à 22,5 m.
const LAYERS := [-4, -5, -25, -45]
const HIGHEST := 40
const BUILD_HEIGHT := 12
const FLY_CEILING := 30.0
# Le mur invisible : à 2 m du bout du sol, des quatre côtés, sur toute la hauteur (le joueur, les animaux, ce qu'on lance).
const WALLS := HALF_ZONES * ZONE_METERS - 2.0

const HILL := Vector2(18.0, -18.0)
const HILL_RADIUS := 12.0
const HILL_TOP := 5.5
const POND := Vector2(-19.0, 19.0)
const POND_RADIUS := 6.5
const POND_LEVEL := 0.0
const WOOD := Vector2(-16.0, -21.0)
const PINES := Vector2(21.0, 20.0)

# Matières du sol : un carré de 2,75 m de chacune, sur 1,5 m d'épaisseur, en deux rangées au sud de l'arrivée.
const PATCHES := [SAND, DIRT, CLAY, MUD, GRAVEL, SNOW, NEEDLES, STONE, DARK_STONE, LIMESTONE, COAL, FLINT]
const PATCH_FROM := Vector2(-8.0, 17.0)
const PATCH_STEP := 3.25
const PATCH_SIDE := 2.75
const PATCH_DEPTH := 1.5

# Arbres : [espèce (0 pommier, 1 noisetier, 2 pin, 3 tilleul), taille (1 à 5), x, z] ; feuillage compris, tous en dedans du mur.
const TREES := [
	[3, 5, -23.6, -24.2], [3, 4, -18.5, -24.3], [3, 3, -12.8, -23.8], [3, 2, -8.3, -25.6], [3, 1, -3.8, -26.2],
	[1, 1, -27.5, -19.0], [1, 2, -23.0, -19.5], [1, 3, -17.5, -18.8], [1, 4, -11.5, -18.5], [1, 5, -5.8, -19.8],
	[0, 5, -23.4, -13.0], [0, 4, -17.6, -13.6], [0, 3, -13.0, -13.2], [0, 2, -9.0, -13.6], [0, 1, -5.6, -13.4],
	[2, 1, 15.0, 15.5], [2, 2, 21.0, 13.5], [2, 3, 24.4, 17.6], [2, 4, 15.5, 23.0], [2, 5, 23.0, 23.8]]
# Rochers : [taille (1 à 7), forme (1 à 7), x, z, calcaire, silex dedans].
const ROCKS_AT := [
	[7, 1, -26.0, -5.5, false, false], [6, 6, -20.0, -6.5, false, false], [5, 7, -15.5, -6.5, false, false],
	[4, 4, -12.5, -6.0, false, false], [3, 3, -27.0, 1.0, false, false], [2, 2, -24.5, 1.0, false, false],
	[1, 5, -22.5, 1.0, false, false], [4, 6, -19.0, 1.0, true, false], [4, 4, -15.5, 1.0, true, true]]
# Cailloux : une rangée par pierre (pierre, calcaire, silex), une colonne par taille.
const PEBBLES_FROM := Vector2(14.5, -3.0)
const PEBBLES_STEP := Vector2(1.1, 1.3)
# Plantes : [plante, x, z, combien, écart (m)].
const PLANTS := [[NETTLE, 25.5, -2.0, 6, 1.3], [FLAX, 26.0, 2.5, 12, 1.8], [TALL_GRASS, 21.5, 4.0, 7, 1.3]]
const TUFT := Vector2(-0.5, -17.0)
const NEKOSHI_HOME := Vector2(1.8, -15.5)
# Branches mortes : par essence, saine ou pourrie, droite ou tordue.
const BRANCHES_FROM := Vector2(13.0, 2.2)
const BRANCHES_STEP := Vector2(1.3, 0.8)
# Animaux : la maison de chaque espèce (les piranhas : l'étang ; Nekoshi : à côté de sa Ronronnelle). Aucun ne s'éloigne à
# moins de 8 m du bout du sol de lui-même (animals.gd).
const HOMES := {"ecureuil": Vector2(-14.0, -17.5), "pic": Vector2(-15.5, -24.0), "renard": Vector2(-10.0, 9.0),
	"sphere": Vector2(21.0, 8.0), "rat_demon": Vector2(19.5, 19.5), "piranha": POND, "brioche": NEKOSHI_HOME}

var _patch_columns: Dictionary = {}
var _patch_zones: Dictionary = {}
var _trees_by_zone: Dictionary = {}
var _rocks_by_zone: Dictionary = {}
var _pebbles_by_zone: Dictionary = {}
var _plants_by_zone: Dictionary = {}
var _branches_by_zone: Dictionary = {}

# --- Choisir le terrain d'un monde ---

static func options() -> Dictionary:
	var result := Generation.defaults()
	result[MARK] = true
	return result

static func is_test(generation: Dictionary) -> bool:
	return generation.get(MARK, false) == true

static func make(generation: Dictionary) -> RefCounted:
	return new() if is_test(generation) else load("res://scripts/terrain/smooth_terrain.gd").new()

static func half_zones_for(generation: Dictionary) -> int:
	return HALF_ZONES if is_test(generation) else Generation.half_zones(int(generation.get("version", 0)))

static func layers_for(generation: Dictionary) -> Array:
	return LAYERS if is_test(generation) else layers_of(generation)

# --- Préparation : les mêmes outils qu'un monde normal, remplis à la main ---

func setup(terrain_seed: int, flat_spots: Array = [], generation: Dictionary = {}, _trace_rivers := true) -> void:
	var known := generation.duplicate()
	known.erase(MARK)
	super.setup(terrain_seed, flat_spots, known, false)
	half_zones = HALF_ZONES
	fall_limit = HALF_ZONES * int(ZONE_METERS) - 3
	low_point = LAYERS[0]
	stone_top = LAYERS[1]
	deep_top = LAYERS[2]
	mother_rock_top = LAYERS[3]
	high_point = HIGHEST
	walls = WALLS
	# Rien à chercher : ni montagne, ni rivière, ni crevasse ; l'étang, la grotte, les bois et la Ronronnelle sont donnés.
	_prepare_stage = -1
	_mountain_list_ready = true
	_mountain_lakes_ready = true
	_crevasses_ready = true
	_rivers_ready = true
	_rivers_on = false
	_lakes_chosen_ready = true
	_lakes_chosen = {_zone_of(POND): [{"start": POND, "end": POND, "radius": POND_RADIUS, "depth": 1.6, "soils": 2, "turn": 0.0, "wobble": 0.7, "wobble_scale": 1.0, "bank": 1.0}]}
	_lay_patches()
	_lay_forests()
	_lay_objects()
	_dig_cave()

static func _zone_of(at: Vector2) -> Vector2i:
	return Vector2i(floori(at.x / ZONE_METERS), floori(at.y / ZONE_METERS))

static func _put(lists: Dictionary, entry: Dictionary) -> void:
	var zone := _zone_of(Vector2(entry.x, entry.z))
	if not lists.has(zone):
		lists[zone] = []
	lists[zone].append(entry)

# Coin (petits x et z) du carré d'une matière.
static func patch_corner(index: int) -> Vector2:
	return PATCH_FROM + Vector2(index % 6, index / 6) * PATCH_STEP

func _lay_patches() -> void:
	_patch_columns.clear()
	_patch_zones.clear()
	for index in range(PATCHES.size()):
		var corner := patch_corner(index)
		for x in range(ceili(corner.x / STEP), floori((corner.x + PATCH_SIDE) / STEP) + 1):
			for z in range(ceili(corner.y / STEP), floori((corner.y + PATCH_SIDE) / STEP) + 1):
				_patch_columns[Vector2i(x, z)] = PATCHES[index]
				# Une zone lit un peu chez ses voisines.
				for dx in [-1, 1]:
					for dz in [-1, 1]:
						_patch_zones[_zone_of(Vector2(x + dx * 3, z + dz * 3) * STEP)] = true

func _lay_forests() -> void:
	_forests_ready = true
	_forests = [{"index": 0, "center": WOOD, "radius": 12.0, "wobble": 0.0, "kind": FOREST_BROADLEAF, "clearings": []},
		{"index": 1, "center": PINES, "radius": 9.0, "wobble": 0.0, "kind": FOREST_PINE, "clearings": []}]
	_forest_zones = {}
	for forest: Dictionary in _forests:
		var reach: float = forest.radius * 1.3
		var low := _zone_of(forest.center - Vector2(reach, reach))
		var high := _zone_of(forest.center + Vector2(reach, reach))
		for x in range(low.x, high.x + 1):
			for z in range(low.y, high.y + 1):
				if not _forest_zones.has(Vector2i(x, z)):
					_forest_zones[Vector2i(x, z)] = []
				_forest_zones[Vector2i(x, z)].append(forest.index)

func _lay_objects() -> void:
	for lists: Dictionary in [_trees_by_zone, _rocks_by_zone, _pebbles_by_zone, _plants_by_zone, _branches_by_zone]:
		lists.clear()
	for index in range(TREES.size()):
		var tree: Array = TREES[index]
		var entry := {"id": "a%d" % index, "x": tree[2], "z": tree[3], "espece": tree[0], "variante": 0, "rotation": index * 67.0, "taille": 1.0, "classe": tree[1], "forme": (int(tree[1]) + int(tree[0])) % 3}
		# La liane : sur le grand tilleul.
		if int(tree[0]) == LINDEN and int(tree[1]) == 4:
			entry.liane = true
		_put(_trees_by_zone, entry)
	for index in range(ROCKS_AT.size()):
		var rock: Array = ROCKS_AT[index]
		_put(_rocks_by_zone, {"id": "r%d" % index, "taille": rock[0], "forme": rock[1], "x": rock[2], "z": rock[3], "rotation": index * 40.0, "calcaire": rock[4], "silex": rock[5]})
	for row in range(3):
		for size in range(1, 8):
			var entry := {"id": "%s%d" % [["c", "k", "s"][row], size], "x": PEBBLES_FROM.x + (size - 1) * PEBBLES_STEP.x, "z": PEBBLES_FROM.y + row * PEBBLES_STEP.y, "taille": size, "forme": 1 + (size + row * 2) % 7, "rotation": size * 50.0 + row * 20.0}
			if row == 1:
				entry.calcaire = true
			elif row == 2:
				entry.silex = true
			_put(_pebbles_by_zone, entry)
	for patch: Array in PLANTS:
		for index in range(int(patch[3])):
			var at := Vector2(patch[1], patch[2]) + _spread(index, int(patch[3])) * float(patch[4])
			_put(_plants_by_zone, {"x": at.x, "z": at.y, "plante": patch[0], "rotation": index * 77.0, "taille": 0.9 + 0.3 * float(index % 3) / 2.0})
	_ronron_ready = true
	var plants := []
	for index in range(5):
		var at := TUFT + _spread(index, 5) * 0.8
		plants.append({"x": at.x, "z": at.y, "plante": RONRONNELLE, "rotation": index * 77.0, "taille": 1.0})
	_ronron_tufts = [{"center": TUFT, "zone": _zone_of(TUFT), "plants": plants}]
	for plant: Dictionary in plants:
		_put(_plants_by_zone, plant)
	for kind in range(4):
		for look in range(4):
			var length := 0.3 + 0.2 * look
			_put(_branches_by_zone, {"id": "b%d_%d" % [kind, look], "x": BRANCHES_FROM.x + look * BRANCHES_STEP.x, "z": BRANCHES_FROM.y + kind * BRANCHES_STEP.y, "espece": kind, "longueur": length, "epaisseur": 1.5 + 1.1 * look, "droite": look % 2 == 0, "pourrie": look >= 2, "rotation": 0.4 * look})

# Places bien réparties dans un rond de rayon 1 (toujours les mêmes).
static func _spread(index: int, count: int) -> Vector2:
	return Vector2.from_angle(index * 2.399963) * sqrt((index + 0.5) / count)

# La grotte : un couloir qui entre au pied de la colline et descend en un seul tour, sous elle, jusqu'à la Roche-mère.
const CAVE_CENTER := Vector2(18.0, -18.0)
const CAVE_TURN := 8.0
const CAVE_FROM := 2.55
const CAVE_WIDTH := 1.9

func _dig_cave() -> void:
	_caves_ready = true
	_cave_zones = {}
	_cave_xz = {}
	_cave_columns = {}
	var bottom := mother_rock_top * STEP
	var entry := CAVE_CENTER + Vector2.from_angle(CAVE_FROM) * CAVE_TURN
	_cave_entrances = [entry]
	var y := ground_height(Vector2i(roundi(entry.x / STEP), roundi(entry.y / STEP))) + 0.9
	var turned := 0.0
	var stride := CAVE_WIDTH * 0.6
	while true:
		var at := CAVE_CENTER + Vector2.from_angle(CAVE_FROM + turned) * CAVE_TURN
		_add_cave(Vector3(at.x, y, at.y), CAVE_WIDTH)
		if y <= bottom + CAVE_WIDTH * 0.6:
			break
		# Environ 25° de pente : on descend et on remonte à pied.
		y = maxf(y - stride * 0.47, bottom + CAVE_WIDTH * 0.6)
		turned += stride / CAVE_TURN
	# Au fond : une petite salle, le sol en Roche-mère.
	var room := CAVE_CENTER + Vector2.from_angle(CAVE_FROM + turned) * (CAVE_TURN - 1.0)
	_add_cave(Vector3(room.x, bottom + 1.8, room.y), 3.2)

# Une boule creusée (comme smooth_terrain.gd _zone_caves) : rangée dans chaque zone qu'elle touche.
func _add_cave(at: Vector3, radius: float) -> void:
	var node := {"at": at, "radius": radius}
	var reach := Vector3.ONE * (radius + 1.0)
	var low := point_zone(point_of(at - reach))
	var high := point_zone(point_of(at + reach))
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			for z in range(low.z, high.z + 1):
				var zone := Vector3i(x, y, z)
				if not _cave_zones.has(zone):
					_cave_zones[zone] = []
					_cave_xz[Vector2i(x, z)] = true
					if y < -1:
						if not _cave_columns.has(Vector2i(x, z)):
							_cave_columns[Vector2i(x, z)] = []
						_cave_columns[Vector2i(x, z)].append(zone)
				_cave_zones[zone].append(node)

# Le plan de la graine : rien à garder (tout est prêt en quelques millisecondes).
func read_plan() -> bool:
	return false

func write_plan(_now := false) -> void:
	pass

# --- Le relief ---

# Petites bosses (20 cm), plat autour de l'arrivée et sur les carrés de matière ; puis la colline ; puis l'étang.
func _base_height(at: Vector2) -> float:
	var flat := _away_from_spots(at, 6.0)
	var patches := Rect2(PATCH_FROM, Vector2(5.0 * PATCH_STEP + PATCH_SIDE, PATCH_STEP + PATCH_SIDE)).grow(0.5)
	var beside := Vector2(maxf(maxf(patches.position.x - at.x, at.x - patches.end.x), 0.0), maxf(maxf(patches.position.y - at.y, at.y - patches.end.y), 0.0))
	flat *= smoothstep(0.0, 3.0, beside.length())
	var bumps := (_bumps.get_noise_2d(at.x, at.y) * 0.5 + 0.5) * 0.4 + 0.05
	return _with_lakes(at, bumps * flat + _hill(at))

func _hill(at: Vector2) -> float:
	var t := clampf(1.0 - at.distance_to(HILL) / HILL_RADIUS, 0.0, 1.0)
	return HILL_TOP * t * t * (3.0 - 2.0 * t)

func lake_level(_lake: Dictionary) -> float:
	return POND_LEVEL

func _mountains_near(_at: Vector2) -> Array:
	return []

func mountain_lift(_at: Vector2, _kind := MOUNTAINS_ALL) -> float:
	return 0.0

func mountain_top(area: Vector2i) -> float:
	return HILL_TOP if (Vector2(area) + Vector2(0.5, 0.5)).distance_to(HILL / ZONE_METERS) * ZONE_METERS < HILL_RADIUS + 6.0 else 0.0

func _crevasses_near(_area: Vector2i) -> Array:
	return []

# --- Les matières ---

# Le cœur de pierre de la colline monte avec elle ; il sort de la pente du côté nord-est.
func mountain_stone(column: Vector2i) -> float:
	var at := Vector2(column) * STEP
	var lift := _hill(at)
	if lift <= 0.0:
		return -INF
	if lift > 1.2 and lift < 4.4 and absf(angle_difference((at - HILL).angle(), -PI * 0.25)) < 0.7:
		return INF
	return stone_top * STEP + maxf(0.0, lift * 1.2 - 0.5)

# La neige : tout en haut de la colline.
func snow_depth(column: Vector2i) -> float:
	return clampf((_hill(Vector2(column) * STEP) - 4.5) * 0.8, 0.0, SNOW_DEPTH)

func is_desert(_at: Vector2) -> bool:
	return false

func _area_desert(_area: Vector2i) -> bool:
	return false

# Le tour de l'étang (argile, sable, herbe, boue), son fond de boue, et le gravier au pied de la colline, côté est.
func _soil(column: Vector2i) -> Dictionary:
	var known: Variant = _soils.get(column)
	if known != null:
		return known
	var soil := {}
	var at := Vector2(column) * STEP
	var pond: Dictionary = _lakes_chosen.values()[0][0]
	var distance := _lake_distance(at, pond)
	var kind := -1
	if distance < POND_RADIUS:
		kind = MUD
	elif distance < POND_RADIUS + 4.0:
		kind = [CLAY, SAND, -1, MUD][int(fposmod((at - POND).angle() + 0.4, TAU) / TAU * 4.0) % 4]
	var lift := _hill(at)
	if lift > 0.15 and lift < 1.6 and absf(angle_difference((at - HILL).angle(), PI * 0.12)) < 0.6:
		kind = GRAVEL
	if kind >= 0:
		soil.top = kind
		soil.top_depth = 1.5 if kind == CLAY else 1.0
		if kind != GRAVEL:
			soil.clay_bottom = 2.2
	_soils[column] = soil
	return soil

func natural_kind(point: Vector3i) -> int:
	var patch: Variant = _patch_columns.get(Vector2i(point.x, point.z))
	if patch != null and point.y > stone_top and point.y * STEP > ground_height(Vector2i(point.x, point.z)) - PATCH_DEPTH:
		return patch
	return super.natural_kind(point)

func muddy(column: Vector2i) -> bool:
	return _patch_columns.has(column) or super.muddy(column)

func grass_checks(_tile: Vector2i) -> int:
	return GRASS_ALL

func grass_blocked(column: Vector2i, _at: Vector2, _checks: int) -> bool:
	return muddy(column) or needle_floor(column)

func _ground_flat(zone: Vector3i) -> bool:
	return not _patch_zones.has(Vector2i(zone.x, zone.z)) and super._ground_flat(zone)

# --- Les choses posées dessus ---

func _make_trees_in_zone(area: Vector2i) -> Array:
	return _trees_by_zone.get(area, [])

func rocks_in_zone(area: Vector2i) -> Array:
	return _rocks_by_zone.get(area, []).duplicate(true)

func pebbles_in_zone(area: Vector2i) -> Array:
	return _pebbles_by_zone.get(area, []).duplicate(true)

func dead_branches_in_zone(area: Vector2i) -> Array:
	return _branches_by_zone.get(area, []).duplicate(true)

func plants_in_zone(area: Vector2i) -> Array:
	return _plants_by_zone.get(area, []).duplicate(true)

func brioche_home() -> Vector2:
	return NEKOSHI_HOME

# --- Les animaux ---

# La famille de cette espèce (animal_species.gd families) : une seule, à une place fixe ; une espèce ajoutée au jeu sans place
# ici vit près de l'arrivée (tests/barriere_test.gd le signale).
func test_family(species: String, info: Dictionary) -> Dictionary:
	var group: Array = info.group
	var territory: Array = info.territory
	var family := {"id": 0, "species": species, "home": HOMES.get(species, Vector2(3.0, 11.0)), "radius": minf(float(territory[0]), 10.0), "seed": hash([SEED, species]), "count": int(group[0])}
	if bool(info.get("swims", false)):
		family.lake = _lakes_chosen.values()[0][0]
		family.radius = POND_RADIUS * 0.8
	if str(info.habitat) == "brioche":
		family.tuft = TUFT
	return family
