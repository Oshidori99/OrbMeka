extends RefCounted
# Paramètres propres au monde : une chance sur N par zone de 8 m (0 : jamais).
# Version 1 (0.0.5.16) : conservée telle quelle pour les mondes déjà créés avec elle.
# Version 2 (0.0.5.17) : génération standard des nouveaux mondes (relief moins plat, collines douces
# partout, déserts aux bords irréguliers) ; déserts moyens de 2 à 4 zones, grands de 4 à 6 (demande de
# l'utilisateur), plus rares par défaut (environ 1/6 du sol en désert, contre 1/3 avant). Les mondes sans
# paramètres (avant 0.0.5.16) gardent la génération de 0.0.5.15.
# Version 3 (0.0.5.18) : monde de 20 × 20 zones ; déserts moyens de 3 à 4 zones, grands de 6 à 7, environ 12 %
# du sol, plus de grands que de petits ; 3 ou 4 trous énormes jusque dans la pierre pour 256 zones.
# Version 4 (0.0.5.19) : rochers au hasard (7 tailles, plus de petits que de gros) et petits lacs.
# Version 5 (0.0.5.20) : lacs allongés (1 × 2 zones), boue au bord et au fond des lacs, argile dessous et en poches.
# Version 6 (0.0.5.21) : plus de petits ni de moyens déserts, grands de 7 à 9 zones (environ 8 % du sol) ;
# plus de lacs d'une zone : lacs de 2 zones et grands lacs d'environ 4 zones, bords irréguliers, entourés
# de boue et d'argile variées ; régions de boue d'environ 2 zones. Formes irrégulières, jamais de carrés.
# Version 7 (0.0.5.23) : moins de lacs et de déserts, mais plus grands : petits lacs de 2 à 3 zones (rares), moyens
# d'environ 10 zones (les plus courants), grands d'environ 16 zones (rares) ; grands déserts de 14 à 20 zones
# (environ 9 à 10 % du sol). Formes irrégulières. Montagnes (environ 7 % du sol), cœur de pierre et sommets rocheux.
# Version 8 (0.0.5.24) : un peu plus de montagnes, la plupart assez douces pour y monter, 20 à 25 % trop raides.
# Version 9 (0.0.5.26) : même relief que la version 8 pour une même graine, sous-sol plus épais (voir smooth_terrain.gd).
# Version 10 (0.0.5.32) : même relief que la 8 et la 9, plus parfois un trou de boue.
# Version 11 (0.0.5.33) : même relief, environ 6 déserts par monde de 40 à 48 zones (10 % du sol) ; un trou sur 3 rempli de boue.
# Version 12 (0.0.5.34) : même relief, petits lacs sur des replats des montagnes de terre, plus de lacs, moins de trous et moins ronds.
# Version 13 (0.0.5.35) : même relief de base, lacs deux fois plus grands (surface), moins de petits, plus d'eau ; chaînes de montagnes.
# Version 14 (0.0.5.37) : même relief, grottes : entrées dans environ 6 % des zones, environ 12 % de vide sous terre.
# Version 15 (0.0.6) : même génération, monde de 64 × 64 zones (512 m) ; les versions d'avant restent à 48 × 48.
# Version 16 (0.0.6) : même relief, neige en haut d'environ 1 montagne sur 4, gravier au pied des montagnes et au bord d'environ 1 lac sur 3.
# Version 17 (0.0.6.3) : même relief, lacs de montagne jamais collés (plus d'eau en l'air), cailloux posés sur le sol.
# Version 18 (0.0.6.4) : même relief, calcaire, charbon et silex dans la pierre, silex en surface, rochers de calcaire.
# Version 19 (0.0.6.5) : même relief, 20 m de pierre et 20 m de pierre sombre (Roche-mère à 45 m), cailloux de calcaire et de silex de toutes les tailles.
# Version 20 (0.0.6.7) : même relief, rivières (sources sur les montagnes, jusqu'aux lacs), lit creusé en gravier.
# Version 21 (0.0.6.9) : même relief, premiers arbres fruitiers (pommiers, noisetiers), seuls ou par 2-3, dans les prairies et en lisière.
# Version 22 (0.0.6.11) : même monde, arbres de cinq tailles (petit à grand) et groupes d'arbres plus espacés.
# Version 23 (0.0.6.12) : même monde, pins sylvestres (surtout au pied des montagnes) et tilleuls (surtout en lisière).
# Version 24 (0.0.6.13) : même monde, forêts (pinèdes au pied des montagnes, feuillus en plaine), lisières et clairières.
# Version 25 (0.0.6.14) : montagnes plus grandes (24 à 36 m) aux pentes bien plus douces ; pins plus haut sur les pentes.
# Version 26 (0.0.6.15) : même monde, sol d'aiguilles sous les pinèdes, vergers sauvages (pommiers et noisetiers) en plaine.
# Version 27 (0.0.6.16) : même monde, plantes à fibres (orties, lin, herbes longues) et lianes sur les tilleuls.
# Version 28 (0.0.6.17) : monde plus grand, 96 × 96 zones (768 m de côté) au lieu de 64 × 64.
# Version 33 (0.0.7.26, #212) : même monde, branches mortes au sol sous et près des arbres (bien plus en forêt, rares
# ailleurs) et rejets droits au pied des noisetiers.
# Version 34 (0.0.8.29) : même monde, aucun caillou placé sous un rocher (2 % des cailloux y étaient, souvent cachés dedans).
# Version 35 (0.0.9.7, #328) : même monde, Ronronnelle (plante préférée de Brioche) : environ 30 touffes de 3 à 5 au
# bord des forêts de feuillus, dont une toujours là où vivra Brioche (SmoothTerrain.brioche_home).
const VERSION := 35
const VERSIONS := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35]
# Chance la plus rare qu'on peut régler : 1 sur MAX_CHANCE par zone (64 avant 0.0.5.18, 400 avant 0.0.5.23, 2000 avant 0.0.5.24).
const MAX_CHANCE := 4000
const STANDARD_SMALL_DENOMINATOR := 8
const STANDARD_GROUP_DENOMINATOR := 12
const STANDARD_FEATURE_DENOMINATOR := 9
const STANDARD_HILL_HEIGHT := 3.0
const SPECS := [
	{"key":"small_deserts", "label":"Petits déserts (1 zone)", "default":133, "until":5},
	{"key":"medium_deserts", "label":"Déserts moyens (3 à 4 zones)", "default":100, "until":5},
	{"key":"large_deserts", "label":"Grands déserts (14 à 20 zones)", "default":200, "until":10},
	{"key":"large_deserts", "label":"Grands déserts (40 à 48 zones)", "default":340, "since":11},
	{"key":"low_hills", "label":"Collines douces de 1 bloc", "default":6},
	{"key":"high_hills", "label":"Collines douces de 2 à 3 blocs", "default":12},
	{"key":"steep_hills", "label":"Crêtes abruptes", "default":9},
	{"key":"smooth_holes", "label":"Trous aux bords doux", "default":12, "until":11},
	{"key":"smooth_holes", "label":"Trous aux bords doux", "default":30, "since":12},
	{"key":"steep_holes", "label":"Trous aux bords abrupts", "default":18, "until":11},
	{"key":"steep_holes", "label":"Trous aux bords abrupts", "default":45, "since":12},
	{"key":"deep_holes", "label":"Trous bien profonds", "default":0},
	{"key":"stone_holes", "label":"Trous énormes : 2 à 3 blocs dans la pierre", "default":72},
	{"key":"rocks", "label":"Rochers (tailles 1 à 7)", "default":2, "since":4},
	{"key":"lakes", "label":"Petits lacs (1 zone)", "default":24, "since":4, "until":5},
	{"key":"long_lakes", "label":"Lacs allongés (1 × 2 zones)", "default":48, "since":5, "until":5},
	{"key":"lakes_2", "label":"Lacs (environ 2 zones)", "default":26, "since":6, "until":6},
	{"key":"lakes_4", "label":"Grands lacs (environ 4 zones)", "default":55, "since":6, "until":6},
	{"key":"lakes_small", "label":"Petits lacs (2 à 3 zones)", "default":500, "since":7, "until":12},
	{"key":"lakes_small", "label":"Petits lacs (4 à 6 zones)", "default":900, "since":13},
	{"key":"lakes_medium", "label":"Lacs moyens (environ 10 zones)", "default":180, "since":7, "until":11},
	{"key":"lakes_medium", "label":"Lacs moyens (environ 10 zones)", "default":90, "since":12, "until":12},
	{"key":"lakes_medium", "label":"Lacs moyens (environ 20 zones)", "default":40, "since":13},
	{"key":"lakes_large", "label":"Grands lacs (environ 16 zones)", "default":450, "since":7, "until":11},
	{"key":"lakes_large", "label":"Grands lacs (environ 16 zones)", "default":260, "since":12, "until":12},
	{"key":"lakes_large", "label":"Grands lacs (environ 32 zones)", "default":90, "since":13},
	{"key":"mountains", "label":"Montagnes (20 à 32 blocs de haut, environ 50 zones)", "default":700, "since":7, "until":7},
	{"key":"mountains", "label":"Montagnes où l'on peut monter (20 à 32 blocs de haut)", "default":850, "since":8, "until":24},
	{"key":"mountains", "label":"Grandes montagnes aux pentes douces (24 à 36 blocs de haut)", "default":1700, "since":25},
	{"key":"steep_mountains", "label":"Montagnes raides, trop raides pour y monter", "default":2800, "since":8},
	{"key":"mountain_chains", "label":"Chaînes de montagnes (3 à 5 sommets)", "default":1400, "since":13, "until":24},
	{"key":"mountain_chains", "label":"Chaînes de montagnes (3 à 5 sommets doux)", "default":2200, "since":25},
	{"key":"sand_mountains", "label":"Montagnes de sable (10 à 16 blocs, seulement dans les déserts)", "default":15, "since":11},
	{"key":"mud_regions", "label":"Régions de boue (environ 2 zones)", "default":70, "since":6},
	{"key":"cave_entrances", "label":"Entrées de grottes", "default":24, "since":14},
	{"key":"cave_systems", "label":"Réseaux de grottes sous terre", "default":20, "since":14},
	{"key":"crevasses", "label":"Crevasses en éclair", "default":30, "since":14, "optional":true},
	{"key":"mud_pits", "label":"Trous de boue (2 à 4 m de rayon)", "default":40, "since":10},
	{"key":"clay", "label":"Poches d'argile dans la terre", "default":10, "since":5},
	{"key":"fruit_trees", "label":"Arbres fruitiers (pommiers, noisetiers ; seuls ou par 2 à 3)", "default":14, "since":21},
	{"key":"other_trees", "label":"Pins et tilleuls (seuls ou par 2 à 3)", "default":16, "since":23},
	{"key":"forests", "label":"Forêts (pinèdes ou feuillus, 25 à 40 m de rayon)", "default":230, "since":24},
]
# Taille des déserts (nombre de zones, et case où ils tiennent) selon la version.
const DESERT_SIZES := {
	1: {"medium_desert": [4, 6, 3, 2], "big_desert": [8, 11, 4, 3]},
	2: {"medium_desert": [2, 4, 2, 2], "big_desert": [4, 6, 3, 2]},
	3: {"medium_desert": [3, 4, 2, 2], "big_desert": [6, 7, 3, 3]},
	4: {"medium_desert": [3, 4, 2, 2], "big_desert": [6, 7, 3, 3]},
	5: {"medium_desert": [3, 4, 2, 2], "big_desert": [6, 7, 3, 3]},
	6: {"medium_desert": [3, 4, 2, 2], "big_desert": [7, 9, 3, 3]},
	7: {"medium_desert": [3, 4, 2, 2], "big_desert": [14, 20, 5, 5]},
	8: {"medium_desert": [3, 4, 2, 2], "big_desert": [14, 20, 5, 5]},
	9: {"medium_desert": [3, 4, 2, 2], "big_desert": [14, 20, 5, 5]},
	10: {"medium_desert": [3, 4, 2, 2], "big_desert": [14, 20, 5, 5]},
	11: {"medium_desert": [3, 4, 2, 2], "big_desert": [40, 48, 8, 8]},
	12: {"medium_desert": [3, 4, 2, 2], "big_desert": [40, 48, 8, 8]},
	13: {"medium_desert": [3, 4, 2, 2], "big_desert": [40, 48, 8, 8]},
	14: {"medium_desert": [3, 4, 2, 2], "big_desert": [40, 48, 8, 8]},
	15: {"medium_desert": [3, 4, 2, 2], "big_desert": [40, 48, 8, 8]},
	16: {"medium_desert": [3, 4, 2, 2], "big_desert": [40, 48, 8, 8]},
	17: {"medium_desert": [3, 4, 2, 2], "big_desert": [40, 48, 8, 8]},
	18: {"medium_desert": [3, 4, 2, 2], "big_desert": [40, 48, 8, 8]},
	19: {"medium_desert": [3, 4, 2, 2], "big_desert": [40, 48, 8, 8]},
	20: {"medium_desert": [3, 4, 2, 2], "big_desert": [40, 48, 8, 8]},
	21: {"medium_desert": [3, 4, 2, 2], "big_desert": [40, 48, 8, 8]},
	22: {"medium_desert": [3, 4, 2, 2], "big_desert": [40, 48, 8, 8]},
	23: {"medium_desert": [3, 4, 2, 2], "big_desert": [40, 48, 8, 8]},
	24: {"medium_desert": [3, 4, 2, 2], "big_desert": [40, 48, 8, 8]},
	25: {"medium_desert": [3, 4, 2, 2], "big_desert": [40, 48, 8, 8]},
	26: {"medium_desert": [3, 4, 2, 2], "big_desert": [40, 48, 8, 8]},
	27: {"medium_desert": [3, 4, 2, 2], "big_desert": [40, 48, 8, 8]},
	28: {"medium_desert": [3, 4, 2, 2], "big_desert": [40, 48, 8, 8]},
	29: {"medium_desert": [3, 4, 2, 2], "big_desert": [40, 48, 8, 8]},
	30: {"medium_desert": [3, 4, 2, 2], "big_desert": [40, 48, 8, 8]},
	31: {"medium_desert": [3, 4, 2, 2], "big_desert": [40, 48, 8, 8]},
	32: {"medium_desert": [3, 4, 2, 2], "big_desert": [40, 48, 8, 8]},
	33: {"medium_desert": [3, 4, 2, 2], "big_desert": [40, 48, 8, 8]},
	34: {"medium_desert": [3, 4, 2, 2], "big_desert": [40, 48, 8, 8]},
	35: {"medium_desert": [3, 4, 2, 2], "big_desert": [40, 48, 8, 8]},
}
# 0.0.6 (version 15) : monde de 64 × 64 zones ; 48 × 48 pour les versions d'avant (0.0.5.20 ; 20 × 20 en 0.0.5.18, 16 × 16 avant).
static func half_zones(version: int = VERSION) -> int:
	# 0.0.6.17 (version 28, #183) : monde de 96 × 96 zones (768 m de côté).
	if version >= 28:
		return 48
	return 32 if version >= 15 else 24

static func world_zones(version: int = VERSION) -> int:
	return 4 * half_zones(version) * half_zones(version)

# Réglages d'une version (0.0.5.19 : rochers et lacs seulement dès la version 4).
static func specs_for(version: int) -> Array:
	return SPECS.filter(func(spec): return spec.get("since", 1) <= version and version <= spec.get("until", 99))

static func defaults() -> Dictionary:
	var result := {"version": VERSION}
	for spec in specs_for(VERSION):
		result[spec.key] = spec.default
	return result

static func valid(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	if value.is_empty():
		return true
	var version: Variant = value.get("version")
	# JSON relit les nombres en décimaux (2.0) : comparer en entier.
	if not (version is int or version is float) or float(version) != int(version) or not int(version) in VERSIONS or value.size() > specs_for(int(version)).size() + 1:
		return false
	for spec in specs_for(int(value.version)):
		# Réglage ajouté après la création de certains mondes de cette version : absent, il vaut 0 (jamais).
		if spec.get("optional", false) and not value.has(spec.key):
			continue
		var n: Variant = value.get(spec.key)
		if not (n is int or n is float) or not is_finite(float(n)) or n != int(n) or n < 0 or n > MAX_CHANCE:
			return false
	return true

# JSON relit les nombres en flottants : stabiliser les options en entiers après validation.
static func normalized(value: Dictionary) -> Dictionary:
	if value.is_empty():
		return {}
	var result := {"version": int(value.version)}
	for spec in specs_for(int(value.version)):
		result[spec.key] = int(value.get(spec.key, 0))
	return result

# 0.0.5.17 : estimations affichées dans l'écran Monde personnalisé (moyennes, pour le monde de world_zones() zones).
static func average_size(key: String, version: int = VERSION) -> float:
	if key == "small_deserts":
		return 1.0
	var size: Array = DESERT_SIZES[version]["medium_desert" if key == "medium_deserts" else "big_desert"]
	return (size[0] + size[1]) / 2.0

# Part du sol en désert (0 à 1), en comptant les recouvrements.
static func desert_share(options: Dictionary) -> float:
	var stays := 1.0
	for key in ["small_deserts", "medium_deserts", "large_deserts"]:
		var n: int = options.get(key, 0)
		if n > 0:
			stays *= pow(1.0 - 1.0 / n, average_size(key, options.get("version", VERSION)))
	return 1.0 - stays

# Groupes connexes, sans doublon ; chaque désert occupe exactement le nombre de zones choisi
# avant les éventuels recouvrements avec un autre désert.
static func cluster(rng: RandomNumberGenerator, count: int, width: int, height: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = [Vector2i.ZERO]
	var frontier: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN]
	while result.size() < count:
		var at: Vector2i = frontier.pop_at(rng.randi_range(0, frontier.size()-1))
		result.append(at)
		for side in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = at + side
			if next.x >= 0 and next.x < width and next.y >= 0 and next.y < height and not result.has(next) and not frontier.has(next):
				frontier.append(next)
	return result

# 0.0.5.23 : montagne (version 7), environ 8 à 10 fois une colline : 20 à 32 m de haut, 32 à 46 m de rayon,
# un peu allongée. Tirée seule (sans le reste de la zone) pour trouver vite les montagnes voisines.
# Version 8 : le rayon suit la hauteur, pour une pente qu'on peut monter à pied.
static func mountain(rng: RandomNumberGenerator, zone: Vector2i, version: int = 7) -> Dictionary:
	var center := Vector2(zone) * 8.0 + Vector2(rng.randf_range(0.0, 8.0), rng.randf_range(0.0, 8.0))
	var height := rng.randf_range(20.0, 32.0)
	var radius := height * rng.randf_range(1.9, 2.2) if version >= 8 else rng.randf_range(32.0, 46.0)
	# 0.0.6.14 (version 25, #184) : plus grandes (24 à 36 m) et bien plus larges (70 à 115 m de rayon) : pentes plus douces.
	if version >= 25:
		height = 24.0 + (height - 20.0) * 1.0
		radius = height * rng.randf_range(2.8, 3.2)
	return {"center": center, "height": height, "radius": radius, "stretch": rng.randf_range(1.0, 1.35), "turn": rng.randf() * TAU}

# Version 8 : montagne raide : aussi haute, bien moins large (pente trop forte pour monter).
static func steep_mountain(rng: RandomNumberGenerator, zone: Vector2i) -> Dictionary:
	var center := Vector2(zone) * 8.0 + Vector2(rng.randf_range(0.0, 8.0), rng.randf_range(0.0, 8.0))
	return {"center": center, "height": rng.randf_range(24.0, 32.0), "radius": rng.randf_range(20.0, 25.0), "stretch": rng.randf_range(1.0, 1.15), "turn": rng.randf() * TAU}

# 0.0.5.33 (version 11) : montagne de sable : plus petite que celles de terre, pente d'environ 30 degrés, sans pierre.
static func sand_mountain(rng: RandomNumberGenerator, zone: Vector2i) -> Dictionary:
	var center := Vector2(zone) * 8.0 + Vector2(rng.randf_range(0.0, 8.0), rng.randf_range(0.0, 8.0))
	var height := rng.randf_range(10.0, 16.0)
	return {"center": center, "height": height, "radius": height * rng.randf_range(2.1, 2.3), "stretch": rng.randf_range(1.0, 1.2), "turn": rng.randf() * TAU, "sand": true}

# 0.0.5.35 (version 13) : chaîne de montagnes : 3 à 5 sommets douces les uns à la suite des autres, tracé un peu sinueux.
static func mountain_chain(terrain_seed: int, zone: Vector2i, options: Dictionary, own_rng: RandomNumberGenerator = null) -> Array:
	var denominator: int = options.get("mountain_chains", 0)
	if denominator == 0:
		return []
	var rng := own_rng if own_rng != null else _scan_rng()
	rng.seed = hash([terrain_seed, zone.x, zone.y, "mountain_chains"])
	if rng.randf() >= 1.0 / denominator:
		return []
	var at := Vector2(zone) * 8.0 + Vector2(rng.randf_range(0.0, 8.0), rng.randf_range(0.0, 8.0))
	var heading := rng.randf() * TAU
	var peaks := []
	for index in range(rng.randi_range(3, 5)):
		var height := rng.randf_range(16.0, 26.0)
		var radius := height * rng.randf_range(1.9, 2.1)
		# 0.0.6.14 (version 25) : chaînes plus hautes et plus douces.
		if int(options.version) >= 25:
			height += 4.0
			radius = height * rng.randf_range(2.4, 2.7)
		peaks.append({"center": at, "height": height, "radius": radius, "stretch": rng.randf_range(1.0, 1.2), "turn": heading})
		heading += rng.randf_range(-0.35, 0.35)
		at += Vector2.from_angle(heading) * radius * 0.85
	return peaks

# 0.0.5.37 : un seul tirage réutilisé pour parcourir tout le monde (mêmes résultats, bien plus rapide).
# 0.0.8.13 (plusieurs cœurs) : un tirage par fil de calcul (deux fils qui partageraient le même mélangeraient leurs
# nombres : le monde changerait) ; la liste est protégée par un verrou. Le terrain (smooth_terrain.gd) donne le sien
# (own_rng, un par terrain, donc par fil) : pas de verrou à chaque zone (mesuré : préparation 30 % plus lente à 4 fils).
static var _scan_rngs := {}
static var _scan_lock := Mutex.new()

static func _scan_rng() -> RandomNumberGenerator:
	var thread := OS.get_thread_caller_id()
	_scan_lock.lock()
	var found: RandomNumberGenerator = _scan_rngs.get(thread)
	if found == null:
		found = RandomNumberGenerator.new()
		_scan_rngs[thread] = found
	_scan_lock.unlock()
	return found

static func zone_mountain(terrain_seed: int, zone: Vector2i, options: Dictionary, own_rng: RandomNumberGenerator = null) -> Dictionary:
	var version := int(options.version)
	for key in ["mountains", "steep_mountains", "sand_mountains"]:
		var denominator: int = options.get(key, 0)
		if denominator == 0:
			continue
		var rng := own_rng if own_rng != null else _scan_rng()
		rng.seed = hash([mini(version, 8), terrain_seed, zone.x, zone.y, key])
		if rng.randf() < 1.0 / denominator:
			if key == "sand_mountains":
				return sand_mountain(rng, zone)
			return mountain(rng, zone, version) if key == "mountains" else steep_mountain(rng, zone)
	return {}

static func zone_info(terrain_seed: int, zone: Vector2i, options: Dictionary) -> Dictionary:
	var info := {"small_desert":false, "landforms":[]}
	for spec in specs_for(int(options.version)):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([mini(int(options.version), 8), terrain_seed, zone.x, zone.y, spec.key])
		var denominator: int = options[spec.key]
		if denominator == 0 or rng.randf() >= 1.0 / denominator:
			continue
		match spec.key:
			"small_deserts":
				info.small_desert = true
			"medium_deserts":
				var size: Array = DESERT_SIZES[int(options.version)].medium_desert
				info.medium_desert = cluster(rng, rng.randi_range(size[0], size[1]), size[2], size[3])
			"large_deserts":
				var size: Array = DESERT_SIZES[int(options.version)].big_desert
				info.big_desert = cluster(rng, rng.randi_range(size[0], size[1]), size[2], size[3])
			"rocks":
				# Un rocher (parfois deux), plutôt petit : tailles tirées avec plus de chances pour les petites.
				info.rocks = []
				for index in range(2 if rng.randf() < 0.25 else 1):
					info.rocks.append({"taille": _rock_size(rng), "forme": rng.randi_range(1, 7), "x": zone.x * 8.0 + rng.randf_range(0.5, 7.5), "z": zone.y * 8.0 + rng.randf_range(0.5, 7.5), "rotation": rng.randf_range(0.0, 360.0)})
			"lakes":
				# Petit lac : cuvette de 3,5 à 6 m de rayon, 0,8 à 1,8 m de fond, au milieu de la zone.
				info.lake = {"center": Vector2(zone) * 8.0 + Vector2(rng.randf_range(3, 5), rng.randf_range(3, 5)), "radius": rng.randf_range(3.5, 6.0), "depth": rng.randf_range(0.8, 1.8)}
			"long_lakes":
				# 0.0.5.20 : lac allongé sur deux zones (vers +X ou +Z) : bande arrondie de 2,5 à 3,5 m de demi-largeur.
				var start := Vector2(zone) * 8.0 + Vector2(rng.randf_range(3.5, 4.5), rng.randf_range(3.5, 4.5))
				var along := Vector2(1, 0) if rng.randf() < 0.5 else Vector2(0, 1)
				info.long_lake = {"start": start, "end": start + along * rng.randf_range(7.0, 9.0), "radius": rng.randf_range(2.5, 3.5), "depth": rng.randf_range(1.0, 2.0)}
			"clay":
				# 0.0.5.20 : poche d'argile dans la terre, de 0,5 à 1 m sous l'herbe, 1 à 2 m d'épaisseur.
				info.clay = {"center": Vector2(zone) * 8.0 + Vector2(rng.randf_range(1, 7), rng.randf_range(1, 7)), "radius": rng.randf_range(2.0, 4.0), "top": rng.randf_range(0.5, 1.0), "thickness": rng.randf_range(1.0, 2.0)}
			"lakes_2":
				# 0.0.5.21 : lac d'environ 2 zones, allongé dans une direction au hasard, bords irréguliers.
				var start := Vector2(zone) * 8.0 + Vector2(rng.randf_range(2.0, 6.0), rng.randf_range(2.0, 6.0))
				var along := Vector2.from_angle(rng.randf() * TAU)
				info.lake2 = {"start": start, "end": start + along * rng.randf_range(6.0, 9.0), "radius": rng.randf_range(3.5, 4.5), "depth": rng.randf_range(1.2, 2.2), "soils": rng.randi_range(0, 2), "turn": rng.randf() * TAU}
			"lakes_4":
				# 0.0.5.21 : grand lac d'environ 4 zones (8 m de rayon environ), bords irréguliers.
				var middle := Vector2(zone) * 8.0 + Vector2(rng.randf_range(2.0, 6.0), rng.randf_range(2.0, 6.0))
				info.lake4 = {"start": middle, "end": middle + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 3.0), "radius": rng.randf_range(6.5, 8.0), "depth": rng.randf_range(1.5, 2.6), "soils": rng.randi_range(0, 2), "turn": rng.randf() * TAU}
			"lakes_small", "lakes_medium", "lakes_large":
				# 0.0.5.23 : rayon, longueur du milieu et fond selon la taille (2 à 3, environ 10, environ 16 zones).
				var sizes := {"lakes_small": [4.5, 5.5, 3.0, 6.0, 1.5, 2.5], "lakes_medium": [11.0, 13.0, 0.0, 8.0, 2.5, 3.5], "lakes_large": [14.0, 16.0, 4.0, 12.0, 3.0, 4.0]}
				var size: Array = sizes[spec.key]
				var grow := 1.41 if int(options.version) >= 13 else 1.0
				var middle := Vector2(zone) * 8.0 + Vector2(rng.randf_range(1.0, 7.0), rng.randf_range(1.0, 7.0))
				info[spec.key] = {"start": middle, "end": middle + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(size[2], size[3]) * grow, "radius": rng.randf_range(size[0], size[1]) * grow, "depth": rng.randf_range(size[4], size[5]), "soils": rng.randi_range(0, 2), "turn": rng.randf() * TAU}
			"mountains":
				info.mountain = mountain(rng, zone, int(options.version))
			"mud_pits":
				info.mud_pit = {"center": Vector2(zone) * 8.0 + Vector2(rng.randf_range(1.0, 7.0), rng.randf_range(1.0, 7.0)), "radius": rng.randf_range(2.0, 4.0), "depth": rng.randf_range(0.6, 1.2)}
			"sand_mountains":
				info.sand_mountain = sand_mountain(rng, zone)
			"mountain_chains":
				pass
			"cave_entrances", "cave_systems", "crevasses":
				pass
			"forests":
				pass
			"other_trees":
				pass
			"fruit_trees":
				# 0.0.6.9 : arbres placés à part (smooth_terrain.gd trees_in_zone), pas une forme du relief.
				pass
			"steep_mountains":
				info.steep_mountain = steep_mountain(rng, zone)
			"mud_regions":
				# 0.0.5.21 : région de boue d'environ 2 zones (forme irrégulière), seule, hors des lacs.
				info.mud = {"center": Vector2(zone) * 8.0 + Vector2(rng.randf_range(1, 7), rng.randf_range(1, 7)), "radius": rng.randf_range(5.0, 7.0)}
			_:
				var form := {"kind":spec.key, "center":Vector2(zone)*8.0 + Vector2(rng.randf_range(1,7),rng.randf_range(1,7)), "direction":Vector2.from_angle(rng.randf()*TAU)}
				match spec.key:
					"low_hills":
						form.height = 1.0
						form.radius = rng.randf_range(4,7)
					"high_hills", "steep_hills":
						form.height = rng.randf_range(2,3)
						form.radius = rng.randf_range(5,7)
					"smooth_holes":
						form.height = -rng.randf_range(0.8,2.0)
						form.radius = rng.randf_range(3,5)
					"steep_holes":
						form.height = -rng.randf_range(1.5,3.2)
						form.radius = rng.randf_range(2,4)
					"deep_holes":
						form.height = -rng.randf_range(3.5,3.9)
						form.radius = rng.randf_range(3,5)
					"stone_holes":
						form.height = -rng.randf_range(6,7)
						form.radius = rng.randf_range(5,7)
				info.landforms.append(form)
	return info

static func default_text(key: String) -> String:
	for spec in specs_for(VERSION):
		if spec.key == key:
			return "jamais dans le monde standard" if spec.default == 0 else "1 chance sur %d par zone (monde standard)" % spec.default
	return ""

# Ce que donne une chance sur n, en clair : combien de zones sur toutes celles du monde, ou quelle part du sol.
static func estimate_text(key: String, n: int, version: int = VERSION) -> String:
	if n <= 0:
		return "Jamais"
	var starts := world_zones(version) / float(n)
	if key.ends_with("deserts"):
		var share := 1.0 - pow(1.0 - 1.0 / n, average_size(key, version))
		return "1 chance sur %d par zone : environ %d désert(s) dans le monde, %d %% du sol" % [n, roundi(starts), roundi(share * 100.0)]
	return "1 chance sur %d par zone : environ %d dans le monde (%d zones)" % [n, roundi(starts), world_zones(version)]

# 0.0.5.17 : comment un monde a été généré, en clair (Informations du monde → Génération du monde).
static func describe(options: Dictionary) -> String:
	var underground := "5 m de terre, 10 m de pierre et 10 m de pierre sombre (à la pioche)" if int(options.get("version", 0)) >= 9 else "4 m de terre, 4 m de pierre (à la pioche)"
	if int(options.get("version", 0)) >= 19:
		underground = "5 m de terre, 20 m de pierre et 20 m de pierre sombre (à la pioche)"
	var layers := "Sous-sol : " + underground + ", puis la Roche-mère incassable.\nToujours plat autour de l'apparition et de la plage. Même graine et mêmes réglages : même monde."
	if options.is_empty():
		return "Génération d'avant 0.0.5.16 (monde ancien, gardée telle quelle) :\ncollines douces jusqu'à 3 m, petites bosses ; par zone de 8 m : crête abrupte 1 chance sur 9, trou 1 sur 9,\npetit désert 1 sur 8, grand désert (3 ou 4 zones) 1 sur 12.\n" + layers
	var version := int(options.get("version", VERSION))
	var standard := options == defaults()
	var lines := ["%s (génération version %d)." % ["Génération standard" if standard else "Génération personnalisée", version]]
	if version >= 2:
		lines.append("Relief continu : collines douces jusqu'à 3 m, longues ondulations, petites bosses ; les trous se creusent dedans.")
	lines.append("Chances par zone de 8 m (le monde en compte %d) :" % world_zones(version))
	for spec in specs_for(version):
		var n: int = options.get(spec.key, 0)
		lines.append("· %s : %s" % [spec.label, "jamais" if n == 0 else ("dans chaque zone" if n == 1 else estimate_text(spec.key, n, version))])
	lines.append("Déserts en tout : environ %d %% du sol (sable sur 2 m, puis la terre ; il tombe et glisse)." % roundi(desert_share(options) * 100.0))
	if version >= 16:
		lines.append("Neige en haut d'environ 1 montagne sur 4 ; gravier au pied des montagnes et au bord d'environ 1 lac sur 3.")
	if version >= 17:
		lines.append("Cailloux sur le sol (7 tailles, jusqu'à 60 cm), surtout sur le gravier, au pied des montagnes et au bord des lacs.")
	if version >= 18:
		lines.append("Dans la pierre : calcaire (environ 8 % de la pierre claire), charbon (1,5 %), silex dans le calcaire ; silex en surface, 1 rocher sur 5 en calcaire.")
	if version >= 19:
		lines.append("Cailloux de calcaire et de silex de toutes les tailles, autant de gros que de petits.")
	if version >= 20:
		lines.append("Rivières : sources sur environ une montagne sur deux, jusqu'aux lacs ; lit creusé, fond en gravier.")
	if version >= 21:
		lines.append("Arbres fruitiers : pommiers et noisetiers, seuls ou par 2 à 3, dans les prairies et en lisière ; jamais dans l'eau, le sable ou les pentes raides.")
	if version >= 22:
		lines.append("Arbres de cinq tailles, de petit (4 m pour un pommier) à grand (près de 10 m), plus souvent de taille moyenne.")
	if version >= 23:
		lines.append("Pins sylvestres (7 à 21 m), surtout au pied des montagnes, et tilleuls (6 à 20 m), surtout en lisière ; seuls ou par 2 à 3.")
	if version >= 24:
		lines.append("Forêts : pinèdes au pied des montagnes, feuillus (tilleuls, noisetiers) en plaine ; lisières de petits arbres et d'arbres fruitiers, clairières dans les grandes.")
	if version >= 25:
		lines.append("Montagnes plus grandes (24 à 36 m) aux pentes douces, où montent les pins ; quelques montagnes raides restent.")
	if version >= 26:
		lines.append("Sol d'aiguilles sous les pinèdes, sans herbe ; vergers sauvages de pommiers et noisetiers en plaine.")
	if version >= 27:
		lines.append("Plantes à fibres : orties en lisière et au bord de l'eau, lin et herbes longues dans les prairies ; lianes sur des tilleuls des forêts.")
	if version >= 29:
		lines.append("Arbres de trois formes un peu différentes ; certains ont un trou dans le tronc.")
	if version >= 30:
		lines.append("Rivières qui partent des lacs de montagne et descendent jusqu'aux lacs de la plaine ou à une autre rivière.")
	if version >= 33:
		lines.append("Branches mortes au sol sous les arbres, surtout en forêt ; rejets droits au pied des noisetiers, les meilleurs manches.")
	if version >= 31:
		lines.append("Rivières toujours en descente, jusqu'au lac le plus bas à portée, raccordées aux lacs à leur surface.")
	if version >= 34:
		lines.append("Aucun caillou caché sous un rocher.")
	if version >= 35:
		lines.append("Ronronnelle : touffes de boules dorées et rosées au bord des forêts de feuillus, au soleil (rare).")
	if version >= 32:
		lines.append("Lacs en cuvette à pentes douces, souvent avec une plage de sable, moins nombreux et plus grands ; rivières qui descendent petit à petit.")
	lines.append(layers)
	return "\n".join(lines)

# Taille d'un rocher au hasard : 1 (minuscule) bien plus souvent que 7 (énorme).
const ROCK_WEIGHTS := [30, 24, 18, 12, 8, 5, 3]

static func _rock_size(rng: RandomNumberGenerator) -> int:
	var total := 0
	for weight in ROCK_WEIGHTS:
		total += weight
	var pick := rng.randi_range(1, total)
	for index in range(ROCK_WEIGHTS.size()):
		pick -= ROCK_WEIGHTS[index]
		if pick <= 0:
			return index + 1
	return 1
