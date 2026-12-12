extends RefCounted
# 0.0.9.2 (#324 animaux : la base) : les espèces d'animaux et leurs familles.
#
# Trois sortes (règle de l'utilisateur) : célestes (très mignons, impossibles à attaquer), neutres (ripostent seulement),
# hostiles (attaquent). Chaque espèce vit en familles (parents et petits) sur un petit territoire.
#
# Les familles sont tirées de la graine, pour tout le monde d'un coup, sans rien lire du terrain que sa graine : même
# graine et même version d'apparition = mêmes familles, aux mêmes endroits. La « version d'apparition » d'une espèce
# (version, ci-dessous) est gardée dans monde.json à la première ouverture du monde : si la façon de placer une espèce
# change un jour, elle prend un nouveau numéro et les mondes existants gardent leurs familles (comme la génération du
# terrain). Une espèce ajoutée plus tard apparaît aussi dans les mondes déjà créés (choix de l'utilisateur, 12.12).
#
# Coût mesuré (PC, 5 graines) : voir tests/animaux_test.gd (« MESURE »). Rien n'est gardé par animal ici : seulement
# la liste des familles (une quarantaine par espèce) ; scripts/animals.gd les fait vivre.
const SmoothTerrain = preload("res://scripts/smooth_terrain.gd")

const CELESTIAL := 0
const NEUTRAL := 1
const HOSTILE := 2
const KIND_NAMES := ["céleste", "neutre", "hostile"]

# États d'un animal (scripts/animals.gd) et nom de l'animation jouée (assets/animals/<espèce>.glb).
const REST := 0
const WATCH := 1
const WALK := 2
const BOUND := 3
const EAT := 4
const SLEEP := 5
# 0.0.9.5 : mordre (le renard frappé), grimper (l'écureuil en fuite, accroché à un tronc).
const BITE := 6
const CLIMB := 7
const STATE_CLIPS := ["repos", "guet", "marche", "saut", "mange", "dort", "mord", "grimpe"]

# Nom de l'animation d'un état pour cette espèce (« clips » : ses noms à elle, ex. le renard trotte au lieu de bondir).
static func clip_of(info: Dictionary, state: int) -> String:
	var name: String = STATE_CLIPS[state]
	return str(info.get("clips", {}).get(name, name))

# 0.0.9.5 : quand dort-il ? « jour » : la nuit ; « nuit » : le jour (le renard) ; « toujours » : jamais.
static func sleeps_now(info: Dictionary, night: bool) -> bool:
	match str(info.get("active", "jour")):
		"nuit":
			return not night
		"toujours":
			return false
	return night

# Par espèce. Longueurs en mètres, vitesses en m/s, durées en secondes.
#   version      : version d'apparition actuelle (gardée par monde dans monde.json)
#   height       : hauteur d'un adulte, debout au repos ; young_size : taille d'un jeune (part de l'adulte)
#   habitat      : où vivent les familles (« feuillus » : forêts de feuillus et vergers ; sans forêt : dans l'herbe)
#   family_area  : une famille pour tant de m² d'habitat ; lowest et highest : bornes du nombre de familles par monde
#                  (monde de 96 × 96 zones ; un monde plus petit en a moins, à proportion)
#   group        : membres par famille (2 parents, le reste : des jeunes)
#   territory    : rayon du territoire ; spacing : écart entre deux familles
#   walk, run, flee : vitesses ; flee_at : distance où l'animal fuit le joueur (flee_crouched : joueur accroupi)
#   step_up      : marche qu'il monte d'un bond ; drop : chute qu'il accepte ; slope : pente au plus (hauteur par mètre)
#   wade         : profondeur d'eau au plus
#   0.0.9.3 (#324 suite : caractère) : likes : ce qu'il aime (objets de l'inventaire) ; avec l'un d'eux en main, il peut
#   accepter qu'on s'approche, et le prendre (clic droit) ; trust : confiance de départ (0 à 1, avant la première
#   rencontre), shy : écart d'un animal à l'autre (certains plus farouches) ; portrait : son image (Créatif, carnet),
#   faite dans Blender (sources_blender/animaux/portraits.py).
#   0.0.9.5 (combat, #330 renard, #59 sphères, #150 écureuils) :
#   active       : « jour » (dort la nuit), « nuit » (dort le jour : le renard ; awake_by_day : part d'éveillés le jour,
#                  moins actifs), « toujours »
#   health       : vies (neutres et hostiles ; un céleste ne se frappe pas) ; immortal : à bout de forces il s'enfuit au
#                  terrier au lieu de mourir (le renard) ; returns : battu, il revient (un par jour de jeu)
#   attack       : « mord » (approche et morsures : bites, bite, bite_every, reach) ou « roule » (fonce sur le joueur et
#                  lui roule dessus) ; anger : durée de la colère (s) ; corner_bite : coincé tout près, il mord une fois
#   den          : terrier dessiné devant lequel il dort ; nest_spread : écart entre les dormeurs
#   climbs       : grimpe aux arbres en fuite (écureuil) ; drawn : « sphere » (dessinée par le code, en série, roule)
#   habitat      : « feuillus », « noisetiers » (écureuils, version d'apparition 2 : près des noisetiers des forêts et
#                  vergers), « lisieres » (bord des forêts : renard), « pres » (prairies et lisières : sphères)
const SPECIES := {
	"ecureuil": {
		"name": "Écureuil", "young_name": "Jeune écureuil", "kind": CELESTIAL, "version": 2,
		"likes": ["noisette", "noisette_decortiquee"], "trust": 0.15, "shy": 0.1,
		"portrait": "res://assets/ui/animaux/ecureuil.png",
		"height": 0.35, "young_size": [0.6, 0.72], "adult_size": [0.94, 1.06],
		"habitat": "noisetiers", "habitat_1": "feuillus", "family_area": 840.0, "lowest": 28, "highest": 52,
		"group": [3, 4], "territory": [8.0, 12.0], "spacing": 16.0,
		"walk": 0.5, "run": 2.5, "flee": 3.8, "flee_at": 5.0, "flee_crouched": 3.0, "calm_at": 12.0,
		"step_up": 0.32, "drop": 1.2, "slope": 0.8, "wade": 0.06,
		"model": "res://assets/animals/ecureuil.glb", "far_model": "res://assets/animals/ecureuil_loin.glb",
		"active": "jour", "climbs": true,
	},
	# #330 : le renard, neutre (choix final de l'utilisateur, 12.12 ; son modèle du monde est un peu moins mignon que le
	# personnage) et farouche. Environ 8 familles de 3, au bord des forêts ; le jour il dort en boule devant son terrier
	# (quelques-uns restent éveillés, plus calmes) ; il aime les pommes. Frappé, il se défend (une ou deux morsures, puis
	# il s'éloigne) ; coincé tout près, il mord une fois ; il ne meurt jamais : à bout de forces, il s'enfuit au terrier.
	"renard": {
		"name": "Renard", "young_name": "Renardeau", "kind": NEUTRAL, "version": 1,
		"likes": ["pomme"], "trust": 0.05, "shy": 0.08,
		"portrait": "res://assets/ui/animaux/renard.png",
		"height": 0.42, "young_size": [0.62, 0.74], "adult_size": [0.94, 1.06],
		"habitat": "lisieres", "family_area": 6500.0, "lowest": 6, "highest": 10,
		"group": [2, 4], "territory": [18.0, 26.0], "spacing": 70.0,
		"walk": 0.9, "run": 4.2, "flee": 6.0, "flee_at": 9.0, "flee_crouched": 6.0, "calm_at": 20.0,
		"step_up": 0.45, "drop": 1.6, "slope": 0.9, "wade": 0.15,
		"model": "res://assets/animals/renard.glb", "far_model": "res://assets/animals/renard_loin.glb",
		"clips": {"saut": "trot", "mange": "renifle"},
		"active": "nuit", "awake_by_day": 0.25, "den": true, "nest_spread": 0.75,
		"health": 20, "immortal": true, "attack": "mord", "bites": [1, 2], "bite": 2, "bite_every": 1.3, "reach": 0.8,
		"anger": 16.0, "corner_bite": true,
	},
	# #59 : les sphères, neutres : environ 40 boules lumineuses de 50 cm qui roulent dans les prairies et aux lisières ;
	# frappées, elles foncent et nous roulent dessus ; détruites, elles s'éteignent en petites lueurs (rien à ramasser) ;
	# elles reviennent, une par jour de jeu. Elles aiment les noisettes (trait drôle).
	"sphere": {
		"name": "Sphère", "young_name": "Petite sphère", "kind": NEUTRAL, "version": 1,
		"likes": ["noisette", "noisette_decortiquee"], "trust": 0.3, "shy": 0.15,
		"portrait": "res://assets/ui/animaux/sphere.png",
		"height": 0.5, "young_size": [0.55, 0.7], "adult_size": [0.9, 1.1],
		"habitat": "pres", "family_area": 0.0, "lowest": 26, "highest": 34,
		"group": [1, 2], "territory": [10.0, 16.0], "spacing": 24.0,
		"walk": 0.8, "run": 3.0, "flee": 3.5, "flee_at": 3.0, "flee_crouched": 2.0, "calm_at": 8.0,
		"step_up": 0.3, "drop": 1.0, "slope": 0.6, "wade": 0.1,
		"drawn": "sphere", "active": "toujours",
		"health": 20, "returns": true, "attack": "roule", "bite": 2, "bite_every": 1.8, "reach": 0.7, "charge": 6.0,
		"anger": 14.0,
	},
}

# Couleur d'une sphère (tirée de sa famille et de son rang) : des teintes douces autour de l'orbe de l'accueil
# (violet, turquoise, rose, bleu, ambre).
const SPHERE_HUES := [0.74, 0.49, 0.92, 0.6, 0.11]

static func sphere_color(seed_value: int, rank: int) -> Color:
	var roll := posmod(hash([seed_value, rank, "teinte"]), 1000) / 1000.0
	var hue: float = SPHERE_HUES[posmod(hash([seed_value, "famille de teinte"]), SPHERE_HUES.size())] + (roll - 0.5) * 0.08
	return Color.from_hsv(fposmod(hue, 1.0), 0.5, 1.0)

static func names() -> Array:
	return SPECIES.keys()

static func current_versions() -> Dictionary:
	var result := {}
	for species: String in SPECIES:
		result[species] = int(SPECIES[species].version)
	return result

# Versions d'apparition d'un monde, complétées : une espèce déjà notée garde son numéro pour toujours, une espèce
# absente (monde d'avant elle) prend la version actuelle. Tout ce qui n'est pas « espèce connue → entier ≥ 1 » est écarté.
static func complete(saved: Variant, current: Dictionary = current_versions()) -> Dictionary:
	var result := {}
	if saved is Dictionary:
		for key in saved:
			var value: Variant = saved[key]
			if key is String and current.has(key) and (value is int or value is float) and int(value) >= 1 and float(value) == float(int(value)):
				result[key] = int(value)
	for species: String in current:
		if not result.has(species):
			result[species] = int(current[species])
	return result

# Endroit où un animal peut se tenir, d'après la graine seule : dans le monde, pas dans l'eau (au plus « wade »), ni
# dans une grotte ouverte ou une crevasse, ni sous un rocher (à « rock_margin » près), sur une pente douce.
# Mesuré (PC) : environ 100 µs pour un endroit jamais lu (hauteur du sol, rochers de la zone), 5 µs ensuite.
static func spot_ok(terrain: SmoothTerrain, at: Vector2, info: Dictionary, rock_margin := 0.2) -> bool:
	var limit: float = terrain.half_zones * SmoothTerrain.ZONE_METERS - 8.0
	if absf(at.x) > limit or absf(at.y) > limit:
		return false
	var column := Vector2i(roundi(at.x / SmoothTerrain.STEP), roundi(at.y / SmoothTerrain.STEP))
	var ground: float = terrain.ground_height(column)
	if terrain.water_level_at(at) > ground + float(info.wade):
		return false
	if terrain.cave_open(column) or terrain.in_crevasse(at):
		return false
	# Pente : hauteur gagnée par mètre, d'après les deux colonnes voisines (50 cm).
	var rise := Vector2(terrain.ground_height(column + Vector2i(1, 0)) - ground, terrain.ground_height(column + Vector2i(0, 1)) - ground) / SmoothTerrain.STEP
	if rise.length() > float(info.slope):
		return false
	return not terrain._under_rock(at, rock_margin)

# Un territoire tient ici : son centre est praticable (le nid y tient, loin d'un rocher), et à 3 m autour le sol
# reste hors de l'eau et à peu près à la même hauteur, sur trois côtés au moins.
static func home_ok(terrain: SmoothTerrain, at: Vector2, info: Dictionary) -> bool:
	if not spot_ok(terrain, at, info, 0.7):
		return false
	var ground: float = terrain.ground_height(Vector2i(roundi(at.x / SmoothTerrain.STEP), roundi(at.y / SmoothTerrain.STEP)))
	var free := 0
	for index in range(4):
		var around := at + Vector2.from_angle(TAU * index / 4.0 + 0.6) * 3.0
		var there: float = terrain.ground_height(Vector2i(roundi(around.x / SmoothTerrain.STEP), roundi(around.y / SmoothTerrain.STEP)))
		if absf(there - ground) <= float(info.slope) * 3.0 and terrain.water_level_at(around) <= there + float(info.wade):
			free += 1
	return free >= 3

# Familles d'une espèce dans ce monde : [{"id", "species", "home" (Vector2), "radius", "seed", "count"}], dans un ordre
# fixe (id = rang). world_seed : la graine du monde ; version : la version d'apparition de l'espèce dans ce monde.
static func families(terrain: SmoothTerrain, world_seed: int, species: String, version: int) -> Array:
	if not SPECIES.has(species) or terrain == null or terrain.generation_options.is_empty():
		return []
	var info: Dictionary = SPECIES[species]
	var homes: Array = []
	# 0.0.9.5 : l'habitat d'une ancienne version d'apparition (« habitat_1 » : celui de la version 1) reste le sien.
	match str(info.get("habitat_%d" % version, info.habitat)):
		"feuillus":
			homes = _forest_homes(terrain, world_seed, species, version, info)
		"noisetiers":
			homes = _hazel_homes(terrain, world_seed, species, version, info)
		"lisieres":
			homes = _edge_homes(terrain, world_seed, species, version, info)
	if homes.is_empty():
		homes = _meadow_homes(terrain, world_seed, species, version, info)
	var result := []
	for home: Vector2 in homes:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([world_seed, "famille", species, version, result.size()])
		var group: Array = info.group
		var territory: Array = info.territory
		result.append({"id": result.size(), "species": species, "home": home, "radius": rng.randf_range(territory[0], territory[1]), "seed": int(rng.randi()), "count": rng.randi_range(int(group[0]), int(group[1]))})
	return result

# Part du monde par rapport au monde de 96 × 96 zones (les nombres par monde sont donnés pour lui).
static func _world_share(terrain: SmoothTerrain) -> float:
	return pow(float(terrain.half_zones) / 48.0, 2.0)

# Forêts de feuillus et vergers : le nombre de familles suit leur surface (une pour family_area m², entre lowest et
# highest pour tout le monde), réparti entre les forêts selon leur taille ; dans chaque forêt, des centres tirés au
# hasard, à l'écart les uns des autres.
static func _forest_homes(terrain: SmoothTerrain, world_seed: int, species: String, version: int, info: Dictionary) -> Array:
	var woods: Array = terrain.forests().filter(func(forest: Dictionary) -> bool: return int(forest.kind) != SmoothTerrain.FOREST_PINE)
	if woods.is_empty():
		return []
	var total := 0.0
	for forest: Dictionary in woods:
		total += PI * float(forest.radius) * float(forest.radius)
	var share := _world_share(terrain)
	var wanted := clampi(roundi(total / float(info.family_area)), maxi(roundi(int(info.lowest) * share), 1), maxi(roundi(int(info.highest) * share), 1))
	# Parts entières, puis les restes les plus grands (somme exacte, toujours la même).
	var quotas: Array = []
	var given := 0
	for forest: Dictionary in woods:
		var exact: float = wanted * PI * float(forest.radius) * float(forest.radius) / total
		quotas.append([floori(exact), exact - floorf(exact), int(forest.index)])
		given += floori(exact)
	var order: Array = range(woods.size())
	order.sort_custom(func(a: int, b: int) -> bool: return quotas[a][1] > quotas[b][1] if quotas[a][1] != quotas[b][1] else quotas[a][2] < quotas[b][2])
	for index: int in order:
		if given >= wanted:
			break
		quotas[index][0] += 1
		given += 1
	var homes: Array = []
	for index in range(woods.size()):
		var forest: Dictionary = woods[index]
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([world_seed, "animaux", species, version, int(forest.index)])
		var placed := 0
		for attempt in range(int(quotas[index][0]) * 10):
			if placed >= int(quotas[index][0]):
				break
			var at: Vector2 = forest.center + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * float(forest.radius) * 0.92
			if terrain.forest_depth(at, forest) < 0.06 or _too_close(at, homes, float(info.spacing)) or not home_ok(terrain, at, info):
				continue
			homes.append(at)
			placed += 1
	return homes

# 0.0.9.5 (#150, version d'apparition 2 des écureuils) : près des noisetiers. Les noisetiers prévus par la graine dans
# les forêts de feuillus et les vergers (terrain.forest_spot : les mêmes que ceux du monde, sauf les rares écartés au
# dernier moment) ; autant de familles qu'avant (surface des forêts), chacune à 1,5 m d'un noisetier pris dans un ordre
# tiré de la graine, à l'écart des autres familles.
static func _hazel_homes(terrain: SmoothTerrain, world_seed: int, species: String, version: int, info: Dictionary) -> Array:
	var woods: Array = terrain.forests().filter(func(forest: Dictionary) -> bool: return int(forest.kind) != SmoothTerrain.FOREST_PINE)
	if woods.is_empty():
		return []
	var total := 0.0
	var hazels: Array = []
	for forest: Dictionary in woods:
		total += PI * float(forest.radius) * float(forest.radius)
		var reach: float = float(forest.radius) * 1.25
		var center: Vector2 = forest.center
		for kx in range(ceili((center.x - reach) / SmoothTerrain.FOREST_STEP), ceili((center.x + reach) / SmoothTerrain.FOREST_STEP)):
			for kz in range(ceili((center.y - reach) / SmoothTerrain.FOREST_STEP), ceili((center.y + reach) / SmoothTerrain.FOREST_STEP)):
				var spot: Dictionary = terrain.forest_spot(kx, kz)
				if not spot.is_empty() and int(spot.espece) == 1 and int(spot.foret) == int(forest.index):
					hazels.append([hash([world_seed, "noisetier", species, version, kx, kz]), Vector2(spot.x, spot.z)])
	hazels.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] if a[0] != b[0] else (a[1].x < b[1].x if a[1].x != b[1].x else a[1].y < b[1].y))
	var share := _world_share(terrain)
	var wanted := clampi(roundi(total / float(info.family_area)), maxi(roundi(int(info.lowest) * share), 1), maxi(roundi(int(info.highest) * share), 1))
	var homes: Array = []
	for hazel: Array in hazels:
		if homes.size() >= wanted:
			break
		# Une place de forêt sur deux environ ne porte pas d'arbre (pente, trop près d'un autre) : seulement les
		# noisetiers vraiment plantés (liste des arbres de leur zone, tirée de la graine).
		var where: Vector2 = hazel[1]
		var planted := false
		for tree: Dictionary in terrain.trees_in_zone(Vector2i(floori(where.x / SmoothTerrain.ZONE_METERS), floori(where.y / SmoothTerrain.ZONE_METERS))):
			planted = planted or (int(tree.espece) == 1 and Vector2(tree.x, tree.z).distance_squared_to(where) < 0.0001)
		if not planted:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = int(hazel[0])
		for attempt in range(3):
			var at: Vector2 = hazel[1] + Vector2.from_angle(rng.randf() * TAU) * 1.5
			if _too_close(at, homes, float(info.spacing)) or not home_ok(terrain, at, info):
				continue
			homes.append(at)
			break
	return homes

# 0.0.9.5 (#330) : au bord des forêts (le renard) : un terrier sur la lisière de chaque forêt tirée (plus grande forêt :
# plus de chances), juste en dedans ou en dehors de l'orée, loin des autres terriers.
static func _edge_homes(terrain: SmoothTerrain, world_seed: int, species: String, version: int, info: Dictionary) -> Array:
	var woods: Array = terrain.forests()
	if woods.is_empty():
		return []
	var share := _world_share(terrain)
	var wanted := clampi(roundi(woods.size() * 0.5), maxi(roundi(int(info.lowest) * share), 1), maxi(roundi(int(info.highest) * share), 1))
	var order: Array = []
	for forest: Dictionary in woods:
		order.append([hash([world_seed, "lisiere", species, version, int(forest.index)]), int(forest.index)])
	order.sort()
	var homes: Array = []
	for round_index in range(3):
		for entry: Array in order:
			if homes.size() >= wanted:
				return homes
			var forest: Dictionary = woods[entry[1]]
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([entry[0], round_index])
			for attempt in range(8):
				var at: Vector2 = forest.center + Vector2.from_angle(rng.randf() * TAU) * float(forest.radius) * rng.randf_range(0.85, 1.1)
				var depth: float = terrain.forest_depth(at, forest)
				if depth < -0.12 or depth > 0.12 or _too_close(at, homes, float(info.spacing)) or not home_ok(terrain, at, info):
					continue
				homes.append(at)
				break
	return homes

# Monde sans forêt de feuillus (génération d'avant les forêts, ou forêts coupées dans les réglages) : dans l'herbe,
# une famille au plus par carré de 96 m, les carrés pris dans un ordre tiré de la graine. 0.0.9.5 : aussi l'habitat
# des sphères (« pres ») : jamais au cœur d'une forêt.
const MEADOW_CELL := 12

static func _meadow_homes(terrain: SmoothTerrain, world_seed: int, species: String, version: int, info: Dictionary) -> Array:
	var wanted := maxi(roundi((int(info.lowest) + int(info.highest)) * 0.5 * _world_share(terrain)), 1)
	var open_only: bool = str(info.habitat) == "pres"
	var cells: Array = []
	for x in range(-terrain.half_zones, terrain.half_zones, MEADOW_CELL):
		for z in range(-terrain.half_zones, terrain.half_zones, MEADOW_CELL):
			cells.append([hash([world_seed, "pres", species, version, x, z]), x, z])
	cells.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] if a[0] != b[0] else (a[1] < b[1] if a[1] != b[1] else a[2] < b[2]))
	var homes: Array = []
	for cell: Array in cells:
		if homes.size() >= wanted:
			break
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([world_seed, "animaux", species, version, int(cell[1]), int(cell[2])])
		for attempt in range(6):
			var at := Vector2(int(cell[1]) + rng.randf() * MEADOW_CELL, int(cell[2]) + rng.randf() * MEADOW_CELL) * SmoothTerrain.ZONE_METERS
			if terrain.is_desert(at) or _too_close(at, homes, float(info.spacing)) or not home_ok(terrain, at, info):
				continue
			if open_only and float(terrain.forest_at(at).get("depth", 0.0)) > 0.1:
				continue
			homes.append(at)
			break
	return homes

static func _too_close(at: Vector2, homes: Array, spacing: float) -> bool:
	for home: Vector2 in homes:
		if at.distance_squared_to(home) < spacing * spacing:
			return true
	return false

# Membres d'une famille à leur première apparition (tirés de la graine de la famille, jamais du moment où le joueur
# arrive) : [{"young", "size", "at" (Vector2), "heading"}] ; deux parents d'abord, puis les jeunes, près d'eux.
static func members(terrain: SmoothTerrain, family: Dictionary) -> Array:
	var info: Dictionary = SPECIES[family.species]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(family.seed), "membres"])
	var result := []
	var home: Vector2 = family.home
	for index in range(int(family.count)):
		var young := index >= 2
		var sizes: Array = info.young_size if young else info.adult_size
		var at := home
		for attempt in range(8):
			var tried: Vector2 = home + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * float(family.radius) * 0.6
			if spot_ok(terrain, tried, info):
				at = tried
				break
		result.append({"young": young, "size": rng.randf_range(sizes[0], sizes[1]), "at": at, "heading": rng.randf() * TAU})
	return result
