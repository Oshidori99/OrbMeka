extends Node3D
# 0.0.9.2 (#324 animaux : la base) : les animaux du monde. Espèces et familles : scripts/animal_species.gd (tirées de la
# graine) ; dessin : scripts/animal_view.gd ; ici, leur vie : niveaux de simulation, déplacement, sauvegarde.
#
# Monde vivant (#159) : trois niveaux, selon la distance du joueur au territoire de la famille (near_zones, far_extra) :
#   proche     0 à 12 zones (PC), 0 à 6 (Web) : chaque image ; les animaux marchent sur le sol réel ;
#   lointaine  jusqu'à +10 zones (PC), +4 (Web) : une famille après l'autre, chacune une fois par seconde, sans chemin
#              ni collision (personne ne les voit : ils changent de place d'un coup, sur leur territoire) ;
#   loin       rien ne tourne. Au retour, rattrapage du temps passé (réglage du monde « Rattraper le temps », Oui par
#              défaut) : la famille se retrouve là où sa vie l'a menée entretemps (_catch_up) ; sur Non, elle est
#              retrouvée telle qu'on l'a quittée. Le moment où chaque famille a été simulée pour la dernière fois est
#              enregistré avec elle : le rattrapage vaut aussi d'une partie à l'autre.
#
# Mises à jour étalées : un animal ne « réfléchit » (fuir ? sol toujours là ? que faire ensuite ?) que toutes les 0,2 à
# 0,4 s, 4 animaux au plus par image, un seul choix de chemin par image ; au loin il n'avance qu'une image sur 2 ou 4 ;
# une seule famille lointaine naît par passage (deux fois par seconde). Un animal immobile ne coûte qu'un décompte
# par image. Tout tient sur le fil principal : mesuré (tests/animaux_test.gd, lignes « MESURE »), la simulation
# lointaine prend quelques microsecondes par seconde ; l'envoyer aux fils de calcul du terrain (terrain_workers.gd)
# coûterait plus qu'elle (verrou, copie) et retarderait le sol sous les pieds du joueur.
#
# Sol réel : près du joueur (là où le terrain a ses collisions), un rayon vers le bas trouve l'appui sous l'animal
# (terrain sculpté, rocher bas, caillou, bloc) et les troncs lui barrent le passage ; plus loin, le haut du terrain
# calculé (creusé ou posé compris). Rien ne reste en l'air : le sol creusé sous un animal le fait tomber dessus ; de la
# terre posée sur lui le fait remonter dessus. Il évite l'eau (wade), les pentes raides (slope), les marches trop hautes
# (step_up), les chutes (drop), les grottes ouvertes, les crevasses et les rochers.
#
# Sauvegarde : animaux.bin dans le dossier du monde (compressé, format numéroté), seulement les familles déjà
# simulées : pour chacune son numéro, le moment de sa dernière simulation et, par membre, 6 octets (place au
# centimètre par rapport au centre du territoire, cap, taille). Les autres familles se retrouvent par la graine.
const Species = preload("res://scripts/animal_species.gd")
const SmoothTerrain = preload("res://scripts/smooth_terrain.gd")
const DayNight = preload("res://scripts/day_night.gd")
const AnimalView = preload("res://scripts/animal_view.gd")

const NEAR := 0
const FAR := 1
const AWAY := 2
const LEVEL_NAMES := ["proche", "lointaine", "loin"]
const NEAR_ZONES := 12
const NEAR_ZONES_WEB := 6
const FAR_EXTRA := 10
const FAR_EXTRA_WEB := 4
const ZONE := 8.0
# Niveaux revus deux fois par seconde ; une famille ne change de niveau qu'au-delà de LEVEL_MARGIN mètres de plus.
const LEVEL_EVERY := 0.5
const LEVEL_MARGIN := 8.0
const FAR_EVERY := 1.0
# Naissances étalées : familles de la simulation lointaine tirées de la graine par passage (les proches : tout de suite).
const BIRTHS_PER_PASS := 1
# Rattrapage du temps : en dessous de cette absence (secondes), rien à rattraper.
const CATCH_UP_FROM := 1.0
const THINKS_PER_FRAME := 4
const PICKS_PER_FRAME := 1
const THINK_NEAR := 0.2
const THINK_FAR := 0.4
# Distance au joueur : au-delà, un animal avance une image sur 2, puis une sur 4.
const STRIDE_2 := 30.0
const STRIDE_4 := 60.0
# Rayons (sol réel, troncs) : seulement à cette distance du joueur (le terrain n'a de collisions qu'autour de lui).
const RAY_REACH := 22.0
const RAY_UP := 0.5
const RAY_DOWN := 1.6
const GRAVITY := 9.8
const TURN := 12.0
const PATH_STEP := 0.75
# Grand bond pour se dégager (trou creusé sous lui, butte, enclos) : portée, hauteur franchie, vitesse.
const LEAP_REACH := 2.6
const LEAP_HEIGHT := 2.3
const LEAP_DROP := 3.0
const LEAP_SPEED := 4.0
# Directions essayées (radians, par rapport au but) : d'abord droit vers lui, puis de plus en plus de côté, enfin à l'opposé.
const LEAP_SIDES := [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3, PI]
# Sans issue depuis longtemps et hors de la vue (plus loin que la distance de dessin, ou que ceci sans dessin) : replacé
# sur son territoire, comme le fait la simulation lointaine.
const UNSTICK_DISTANCE := 75.0
# Le haut du terrain se cherche depuis cette hauteur au-dessus du sol de la graine (matière posée par le joueur).
const TOP_ABOVE := 6.0
const FILE := "animaux.bin"
const FORMAT := 1

class Animal:
	var rank := 0
	var young := false
	var size := 1.0
	var position := Vector3.ZERO
	# Cap (radians) : 0 vers +Z, π/2 vers +X.
	var heading := 0.0
	var state := 0
	var time_left := 0.0
	var think := 0.0
	var target := Vector2.ZERO
	var speed := 0.0
	# État pris à l'arrivée, et sa durée.
	var then := 0
	var then_time := 0.0
	var fleeing := false
	var fall := 0.0
	var airborne := false
	var close := false
	# Pris dans un tronc (arrivé là de loin, sans collisions) : les troncs ne l'arrêtent plus tant qu'il n'en est pas sorti.
	var inside := false
	var distance := 1000.0
	var stride := 1
	var wait := 0.0
	# Arrêté par un obstacle : un pas de côté avant de réessayer. tries : essais pour rejoindre le nid cette nuit.
	var detour := false
	var tries := 0
	# Déplacements voulus restés sans chemin (au troisième : un grand bond pour se dégager) ; startled : il vient de
	# tomber de haut, il cherche à repartir tout de suite.
	var hemmed := 0
	var startled := false
	var fell_from := 0.0
	# Grand bond en cours : départ, arrivée, avancement (0 à 1), durée.
	var leaping := false
	var leap_from := Vector3.ZERO
	var leap_to := Vector3.ZERO
	var leap_at := 0.0
	var leap_time := 0.5
	# Dessin (animal_view.gd) : modèle animé attribué (-1 : en série ou pas dessiné), avance du bond.
	var slot := -1
	var hop := 0.0

class Family:
	var id := 0
	var species := ""
	var info: Dictionary = {}
	var home := Vector2.ZERO
	var radius := 10.0
	var seed := 0
	var count := 0
	var source: Dictionary = {}
	var members: Array[Animal] = []
	var level := 2
	var born := false
	var touched := false
	var far_time := 0.0
	var left_at := -1.0
	# Enregistrement relu (famille pas encore née dans cette partie) : gardé tel quel à la sauvegarde suivante.
	var saved := PackedByteArray()

var world: Node3D
var terrain: SmoothTerrain
var world_seed := 0
var versions: Dictionary = {}
var families: Array[Family] = []
var by_species: Dictionary = {}
var by_zone: Dictionary = {}
var near: Array[Family] = []
var far: Array[Family] = []
var near_zones := NEAR_ZONES
var far_extra := FAR_EXTRA
var view: Node3D
# Temps de vie des animaux de ce monde (secondes simulées, d'une partie à l'autre : enregistré avec eux).
var clock := 0.0
# Réglage du monde « Rattraper le temps » (#159).
var catch_up := true
var dirty := false
# Le joueur (ou, sans monde : fixé par les tests) : place, accroupi, présent.
var observer := Vector3.ZERO
var observer_quiet := false
var observer_active := true
# Heure du jour (minutes) sans monde (tests).
var day_time := DayNight.START
var rng := RandomNumberGenerator.new()
# Mesures (tests, informations) : réflexions et choix de chemin de la dernière image, plus grand nombre vu.
var thinks := 0
var picks := 0
var most_thinks := 0
var most_picks := 0
var setup_ms := 0.0
# Familles tirées de la graine, et familles rattrapées (temps passé au loin), depuis l'ouverture du monde.
var births := 0
var caught_up := 0
var _level_wait := 0.0
var _think_limit := THINKS_PER_FRAME
var _frame := 0
var _far_credit := 0.0
var _far_at := 0
var _tops: Dictionary = {}
var _space: PhysicsDirectSpaceState3D
var _query: PhysicsRayQueryParameters3D
var _exclude: Array[RID] = []
var _tree_hit := false
var _rays := true

# world_node : le monde (peut manquer dans un test : alors ni rayons ni eau qui coule) ; land : le terrain de la
# graine ; apparition : versions d'apparition du monde (monde.json), déjà complétées.
func setup(world_node: Node3D, land: SmoothTerrain, seed_value: int, apparition: Dictionary, web: bool, with_view := true) -> void:
	var started := Time.get_ticks_usec()
	name = "Animaux"
	world = world_node
	terrain = land
	world_seed = seed_value
	versions = apparition.duplicate()
	near_zones = NEAR_ZONES_WEB if web else NEAR_ZONES
	far_extra = FAR_EXTRA_WEB if web else FAR_EXTRA
	rng.seed = hash([seed_value, "vie des animaux"])
	_query = PhysicsRayQueryParameters3D.new()
	_query.collision_mask = 1
	_query.hit_from_inside = true
	families.clear()
	by_species.clear()
	by_zone.clear()
	for species: String in versions:
		if not Species.SPECIES.has(species):
			continue
		var list: Array[Family] = []
		for entry: Dictionary in Species.families(terrain, world_seed, species, int(versions[species])):
			var family := Family.new()
			family.id = int(entry.id)
			family.species = species
			family.info = Species.SPECIES[species]
			family.home = entry.home
			family.radius = float(entry.radius)
			family.seed = int(entry.seed)
			family.count = int(entry.count)
			family.source = entry
			list.append(family)
			families.append(family)
			var zone := Vector2i(floori(family.home.x / ZONE), floori(family.home.y / ZONE))
			if not by_zone.has(zone):
				by_zone[zone] = []
			by_zone[zone].append(family)
		by_species[species] = list
	if with_view:
		view = AnimalView.new()
		view.setup(self, web)
		add_child(view)
	setup_ms = (Time.get_ticks_usec() - started) / 1000.0

# --- Chaque image ---

func update(delta: float) -> void:
	if families.is_empty() or delta <= 0.0:
		return
	delta = minf(delta, 0.1)
	clock += delta
	_frame += 1
	_read_observer()
	_level_wait -= delta
	if _level_wait <= 0.0:
		_level_wait = LEVEL_EVERY
		_update_levels()
	thinks = 0
	picks = 0
	# Réflexions par image : THINKS_PER_FRAME, davantage seulement si l'image est longue (240 par seconde au plus).
	_think_limit = maxi(THINKS_PER_FRAME, ceili(delta * 240.0))
	var night := is_night()
	# La première famille servie change à chaque image (aucune n'attend toujours derrière les autres).
	var count := near.size()
	for index in range(count):
		var family: Family = near[(index + _frame) % count]
		for animal: Animal in family.members:
			# Au loin : une image sur 2 ou 4, chacun à son tour, avec le temps passé depuis.
			if animal.stride > 1:
				animal.wait += delta
				if (_frame + animal.rank + family.id) % animal.stride != 0:
					continue
				_step(animal, family, animal.wait, night)
				animal.wait = 0.0
			else:
				_step(animal, family, delta, night)
	most_thinks = maxi(most_thinks, thinks)
	most_picks = maxi(most_picks, picks)
	if not near.is_empty():
		dirty = true
	_update_far(delta, night)
	if view != null:
		view.update(delta)

func _read_observer() -> void:
	if world == null:
		_space = null
		return
	var player: Node3D = world.get("player")
	if is_instance_valid(player):
		observer = player.global_position
		observer_quiet = bool(player.get("crouching"))
		observer_active = true
		if _exclude.is_empty() and player is CollisionObject3D:
			_exclude = [(player as CollisionObject3D).get_rid()]
	_space = world.get_world_3d().direct_space_state if _rays and world.is_inside_tree() else null

func is_night() -> bool:
	var minutes: float = float(world.get("day_time")) if world != null else day_time
	return DayNight.daylight(minutes) < 0.3

# --- Niveaux de simulation ---

func _update_levels() -> void:
	var here := Vector2(observer.x, observer.z)
	var near_limit := near_zones * ZONE
	var far_limit := (near_zones + far_extra) * ZONE
	near.clear()
	far.clear()
	var births_left := BIRTHS_PER_PASS
	for family: Family in families:
		var distance := here.distance_to(family.home)
		var level := AWAY
		if distance <= near_limit or (family.level == NEAR and distance <= near_limit + LEVEL_MARGIN):
			level = NEAR
		elif distance <= far_limit or (family.level != AWAY and distance <= far_limit + LEVEL_MARGIN):
			level = FAR
		# Naissances étalées : une famille lointaine jamais vue attend son tour (au passage suivant).
		if level == FAR and not family.born and family.saved.is_empty():
			if births_left <= 0:
				level = AWAY
			else:
				births_left -= 1
		if level != family.level:
			_change_level(family, level)
		if level == NEAR:
			near.append(family)
		elif level == FAR:
			far.append(family)

func _change_level(family: Family, level: int) -> void:
	var before := family.level
	family.level = level
	if level != NEAR and before == NEAR:
		# Plus de simulation proche : plus de marche ni de chute, chacun posé là où il est.
		for animal: Animal in family.members:
			if animal.state == Species.WALK or animal.state == Species.BOUND:
				animal.state = Species.REST
				animal.time_left = rng.randf_range(1.0, 5.0)
			animal.fleeing = false
			animal.leaping = false
			animal.airborne = false
			animal.fall = 0.0
			animal.speed = 0.0
			animal.position.y = _floor(animal.position.x, animal.position.z)
	if level == AWAY:
		family.left_at = clock
		return
	if not family.born:
		_born(family)
	family.touched = true
	dirty = true
	if before == AWAY:
		# De retour : le temps passé au loin est rattrapé (réglage du monde) ; sinon chacun est tel qu'on l'a quitté.
		if catch_up and family.left_at >= 0.0:
			_catch_up(family, clock - family.left_at, is_night())
		family.left_at = -1.0
		family.far_time = clock
	if level == NEAR:
		for animal: Animal in family.members:
			animal.think = rng.randf() * THINK_FAR
			animal.stride = 4
			animal.wait = 0.0

# Rattrapage du temps (#159) : ce que la famille a fait pendant « elapsed » secondes sans simulation. Aujourd'hui : chacun
# a fini ce qu'il faisait, puis se retrouve là où il a pu aller entretemps (sur son territoire ; endormi au nid la
# nuit, réveillé le jour). Ce qui s'ajoutera à la vie des animaux (faim, croissance, nids) se rattrape ici.
func _catch_up(family: Family, elapsed: float, night: bool) -> void:
	if elapsed < CATCH_UP_FROM or family.members.is_empty():
		return
	caught_up += 1
	var sleeps: bool = night and bool(family.info.day_animal)
	# Ce qu'il a pu parcourir : au pas, un tiers du temps.
	var reach := float(family.info.walk) * elapsed * 0.33 + 0.5
	for animal: Animal in family.members:
		animal.time_left -= elapsed
		if animal.time_left > 0.0 and (animal.state == Species.SLEEP) == sleeps:
			continue
		_place_far(family, animal, night, true, reach)

# Membres d'une famille : relus de la sauvegarde, sinon tirés de sa graine.
func _born(family: Family) -> void:
	family.born = true
	family.members.clear()
	var read := _decode(family) if not family.saved.is_empty() else []
	var from_seed := read.is_empty()
	if from_seed:
		read = Species.members(terrain, family.source)
		family.left_at = -1.0
		births += 1
	family.saved = PackedByteArray()
	for index in range(read.size()):
		var entry: Dictionary = read[index]
		var animal := Animal.new()
		animal.rank = index
		animal.young = bool(entry.young)
		animal.size = float(entry.size)
		var at: Vector2 = entry.at
		animal.position = Vector3(at.x, _floor(at.x, at.y), at.y)
		animal.heading = float(entry.heading)
		animal.state = Species.REST
		animal.time_left = rng.randf_range(0.5, 5.0)
		family.members.append(animal)
	# À sa première apparition, une famille se tient comme il convient à l'heure (endormie la nuit).
	if from_seed and is_night():
		_scatter(family, true)

func _nest(family: Family, animal: Animal) -> Vector2:
	return family.home + Vector2.from_angle(TAU * animal.rank / maxf(family.count, 1.0) + float(family.seed % 628) * 0.01) * 0.45

func _scatter(family: Family, night: bool) -> void:
	for animal: Animal in family.members:
		_place_far(family, animal, night, true)

# Simulation lointaine et rattrapage : nouvelle place sur le territoire (d'un coup : personne ne voit), ou endormi au
# nid la nuit. reach : pas plus loin que cela de sa place (ce qu'il a pu parcourir entretemps).
func _place_far(family: Family, animal: Animal, night: bool, always: bool, reach: float = INF) -> void:
	var info := family.info
	animal.fleeing = false
	animal.leaping = false
	animal.airborne = false
	animal.fall = 0.0
	animal.speed = 0.0
	animal.hemmed = 0
	animal.tries = 0
	animal.detour = false
	animal.startled = false
	if night and bool(info.day_animal):
		var nest := _nest(family, animal)
		animal.position = Vector3(nest.x, _floor(nest.x, nest.y), nest.y)
		animal.state = Species.SLEEP
		animal.time_left = rng.randf_range(20.0, 40.0)
		return
	animal.state = Species.EAT if rng.randf() < 0.3 else Species.REST
	animal.time_left = rng.randf_range(4.0, 14.0)
	# Une fois sur deux il reste où il est, sauf hors de son territoire (resté là après une fuite).
	var here := Vector2(animal.position.x, animal.position.z)
	var inside_territory := here.distance_to(family.home) <= family.radius
	if not always and inside_territory and rng.randf() < 0.5:
		return
	var spread := family.radius * 0.8
	for attempt in range(4 if always else 2):
		var at := family.home + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * spread
		if reach < spread * 2.0 and inside_territory:
			# Peu de temps a passé : autour de sa place, sans sortir du territoire.
			at = here + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * reach
			at = family.home + (at - family.home).limit_length(spread)
		if Species.spot_ok(terrain, at, info):
			animal.position = Vector3(at.x, _floor(at.x, at.y), at.y)
			animal.heading = rng.randf() * TAU
			return

func _update_far(delta: float, night: bool) -> void:
	if far.is_empty():
		return
	_far_credit += far.size() * delta / FAR_EVERY
	while _far_credit >= 1.0:
		_far_credit -= 1.0
		_far_at = (_far_at + 1) % far.size()
		var family: Family = far[_far_at]
		var passed := clock - family.far_time
		family.far_time = clock
		dirty = true
		for animal: Animal in family.members:
			animal.time_left -= passed
			if animal.time_left <= 0.0:
				_place_far(family, animal, night, false)

# --- Simulation proche ---

func _step(animal: Animal, family: Family, delta: float, night: bool) -> void:
	animal.time_left -= delta
	animal.think -= delta
	if animal.think <= 0.0 and thinks < _think_limit:
		thinks += 1
		_think(animal, family, night)
	if animal.state == Species.WALK or animal.state == Species.BOUND:
		_move(animal, family, delta)
	elif animal.airborne:
		_fall_to(animal, _ground(animal.position.x, animal.position.z, animal.position.y, animal.close), delta)

func _think(animal: Animal, family: Family, night: bool) -> void:
	var info := family.info
	var away := Vector2(animal.position.x - observer.x, animal.position.z - observer.z)
	var distance := away.length()
	animal.distance = distance
	animal.think = (THINK_NEAR if distance < 24.0 else THINK_FAR) * rng.randf_range(0.85, 1.15)
	animal.stride = 1 if distance < STRIDE_2 else (2 if distance < STRIDE_4 else 4)
	animal.close = _space != null and distance < RAY_REACH
	# Immobile : d'abord le sol sous lui (creusé : il tombe ; terre posée sur lui : il remonte dessus ; eau : il sort).
	if animal.state != Species.WALK and animal.state != Species.BOUND and not animal.airborne:
		_settle(animal, family)
	var moving := animal.state == Species.WALK or animal.state == Species.BOUND
	# Le joueur trop près (moins près s'il est accroupi ; un dormeur se laisse approcher un peu plus) : fuir.
	if observer_active and absf(animal.position.y - observer.y) < 6.0:
		var limit: float = float(info.flee_crouched) if observer_quiet else float(info.flee_at)
		if animal.state == Species.SLEEP:
			limit *= 0.6
		if distance < limit and not (animal.fleeing and moving) and not animal.leaping:
			_flee(animal, family, away, distance)
			return
	if moving:
		if animal.close and not animal.inside and not animal.leaping and _obstacle_ahead(animal, family):
			_blocked(animal, family)
		return
	if animal.airborne:
		return
	if animal.time_left <= 0.0:
		_choose(animal, family, night)

# Animal immobile : le sol a-t-il changé sous lui ? Creusé : il tombe ; terre posée : il remonte dessus ; eau : il sort.
func _settle(animal: Animal, family: Family) -> void:
	var ground := _ground(animal.position.x, animal.position.z, animal.position.y, animal.close)
	animal.inside = _tree_hit
	var gap := animal.position.y - ground
	if gap > 0.04:
		animal.airborne = true
		animal.fall = 0.0
		animal.fell_from = animal.position.y
	elif gap < -0.005:
		animal.position.y = ground
	if _water_depth(animal.position.x, animal.position.z, ground) > float(family.info.wade) + 0.05:
		_leave_water(animal, family)

func _leave_water(animal: Animal, family: Family) -> void:
	var from := Vector2(animal.position.x, animal.position.z)
	var toward := (family.home - from).angle() if from.distance_to(family.home) > 0.5 else rng.randf() * TAU
	for attempt in range(8):
		var at := from + Vector2.from_angle(toward + TAU * attempt / 8.0) * (1.5 + 0.5 * attempt)
		var ground := _floor(at.x, at.y)
		if _water_depth(at.x, at.y, ground) <= float(family.info.wade):
			_go(animal, at, Species.BOUND, float(family.info.run), Species.WATCH, rng.randf_range(1.0, 2.5))
			return

func _choose(animal: Animal, family: Family, night: bool) -> void:
	var info := family.info
	var here := Vector2(animal.position.x, animal.position.z)
	var from_home := here.distance_to(family.home)
	var calm: bool = not observer_active or animal.distance > float(info.calm_at)
	# Un seul choix de chemin par image : celui-ci attend son tour (il garde son état un instant de plus).
	if picks >= PICKS_PER_FRAME:
		animal.time_left = rng.randf_range(0.05, 0.3)
		return
	# Un obstacle l'a arrêté (un tronc sur son chemin) : un pas de côté, puis il reprendra sa route.
	if animal.detour:
		animal.detour = false
		if not _pick(animal, family, here, 0.8, 2.5, false):
			_idle(animal, Species.WATCH, rng.randf_range(0.3, 0.9))
		return
	# La nuit, un animal de jour rentre dormir au nid, serré contre les siens.
	if night and bool(info.day_animal):
		var nest := _nest(family, animal)
		var to_nest := here.distance_to(nest)
		if to_nest < 0.3 or (animal.tries >= 6 and from_home <= family.radius):
			# Arrivé ; ou, après six essais, il dort là où il est, sur son territoire.
			animal.tries = 0
			_idle(animal, Species.SLEEP, rng.randf_range(20.0, 40.0))
		elif not calm:
			_idle(animal, Species.WATCH, rng.randf_range(1.0, 3.0))
		elif _try_path(animal, nest, info):
			var hurry := to_nest > 3.0
			animal.tries += 1
			animal.hemmed = 0
			_go(animal, nest, Species.BOUND if hurry else Species.WALK, float(info.run) if hurry else float(info.walk), Species.SLEEP, rng.randf_range(20.0, 40.0))
		else:
			animal.tries += 1
			_hemmed(animal, family, nest, night)
		return
	animal.tries = 0
	# Trop loin des siens (après une fuite), ou tombé de haut : il revient, dès que le joueur s'est éloigné.
	if from_home > family.radius or animal.startled:
		if not calm and not animal.startled:
			_idle(animal, Species.WATCH, rng.randf_range(1.5, 3.5))
		elif _pick(animal, family, family.home, 0.0, family.radius * 0.5, true):
			animal.hemmed = 0
			animal.startled = false
		else:
			_hemmed(animal, family, family.home, night)
		return
	var roll := rng.randf()
	# Un jeune reste près d'un parent.
	if animal.young and roll < 0.3 and family.members.size() > 1:
		var parent: Animal = family.members[rng.randi() % 2]
		var beside := Vector2(parent.position.x, parent.position.z)
		var apart := here.distance_to(beside)
		if apart > 2.0 and _pick(animal, family, beside, 0.5, 1.4, apart > 4.0):
			return
	if roll < 0.3:
		_idle(animal, Species.REST, rng.randf_range(2.0, 6.0))
	elif roll < 0.42:
		_idle(animal, Species.WATCH, rng.randf_range(2.0, 4.0))
		animal.heading += rng.randf_range(-1.2, 1.2)
	elif roll < 0.62:
		_idle(animal, Species.EAT, rng.randf_range(4.0, 9.0))
	elif roll < 0.86:
		# Quelques pas autour de lui (sans effet sur « hemmed » : seuls les grands déplacements comptent).
		if not _pick(animal, family, here, 1.0, 4.0, false):
			_idle(animal, Species.REST, rng.randf_range(0.5, 1.5))
	elif _pick(animal, family, family.home, 0.0, family.radius * 0.9, true):
		animal.hemmed = 0
	else:
		_hemmed(animal, family, family.home, night)

# Un déplacement voulu (rentrer, traverser le territoire, rejoindre le nid) est resté sans chemin. Au troisième de
# suite : un grand bond pour se dégager (trou creusé sous lui, butte, enclos). Toujours sans issue, le joueur loin :
# replacé sur son territoire, comme le fait la simulation lointaine.
func _hemmed(animal: Animal, family: Family, goal: Vector2, night: bool) -> void:
	animal.hemmed += 1
	var tumbled := animal.startled
	animal.startled = false
	if (animal.hemmed >= 3 or tumbled) and _escape(animal, family, goal):
		animal.hemmed = 0
		return
	var unseen: float = float(view.draw_distance) + 5.0 if view != null else UNSTICK_DISTANCE
	if animal.hemmed >= 9 and animal.distance > unseen:
		_place_far(family, animal, night, true)
		return
	_idle(animal, Species.WATCH, rng.randf_range(0.5, 2.0))

# Grand bond vers un endroit praticable d'où l'on peut continuer vers « goal » : d'abord droit vers lui, puis de plus
# en plus de côté, enfin à l'opposé ; à pleine portée, puis plus court. Vingt essais au plus (rare : animal sans issue).
func _escape(animal: Animal, family: Family, goal: Vector2) -> bool:
	var info := family.info
	var from := Vector2(animal.position.x, animal.position.z)
	var toward := (goal - from).angle() if from.distance_to(goal) > 0.3 else rng.randf() * TAU
	for attempt in range(LEAP_SIDES.size() * 2):
		var side: float = LEAP_SIDES[attempt % LEAP_SIDES.size()]
		var at := from + Vector2.from_angle(toward + side) * (LEAP_REACH if attempt < LEAP_SIDES.size() else LEAP_REACH * 0.7)
		var top := _floor(at.x, at.y)
		var rise := top - animal.position.y
		if rise > LEAP_HEIGHT or rise < -LEAP_DROP or _water_depth(at.x, at.y, top) > float(info.wade):
			continue
		if terrain.cave_open(Vector2i(roundi(at.x / SmoothTerrain.STEP), roundi(at.y / SmoothTerrain.STEP))) or terrain.in_crevasse(at) or terrain._under_rock(at, 0.2):
			continue
		# Près du joueur : l'appui réel à l'arrivée (un bloc, un caillou), et pas dans un tronc.
		if animal.close and _space != null:
			_tree_hit = false
			var real := _ray_ground(at.x, top + 0.4, at.y)
			if _tree_hit:
				continue
			if not is_nan(real):
				top = real
		# De là, la route continue (3 m vers le but, ou jusqu'à lui).
		var landing := Vector3(at.x, top, at.y)
		var onward := at + (goal - at).limit_length(3.0)
		if not _path_ok(landing, onward, info):
			continue
		animal.leaping = true
		animal.leap_from = animal.position
		animal.leap_to = landing
		animal.leap_at = 0.0
		animal.leap_time = maxf(from.distance_to(at) / LEAP_SPEED, 0.35)
		animal.target = at
		animal.state = Species.BOUND
		animal.speed = float(info.run)
		animal.then = Species.WATCH
		animal.then_time = rng.randf_range(0.5, 1.5)
		animal.time_left = animal.leap_time
		animal.fleeing = false
		animal.airborne = false
		animal.fall = 0.0
		animal.heading = atan2(at.x - from.x, at.y - from.y)
		return true
	return false

func _idle(animal: Animal, state: int, seconds: float) -> void:
	animal.state = state
	animal.time_left = seconds
	animal.speed = 0.0
	animal.fleeing = false

# Part vers « to », pour prendre l'état « then » à l'arrivée.
func _go(animal: Animal, to: Vector2, state: int, speed: float, then: int, then_time: float) -> void:
	animal.target = to
	animal.state = state
	animal.speed = speed
	animal.then = then
	animal.then_time = then_time
	animal.fleeing = false
	animal.time_left = Vector2(animal.position.x, animal.position.z).distance_to(to) / maxf(speed, 0.05)

# Part vers un but praticable autour de « center » (entre low et high mètres), chemin compris, par bonds (hurry) ou
# au pas ; faux s'il n'y en a pas. Au plus un choix par image (les suivants attendent) et trois essais.
func _pick(animal: Animal, family: Family, center: Vector2, low: float, high: float, hurry: bool) -> bool:
	if picks >= PICKS_PER_FRAME:
		return false
	picks += 1
	for attempt in range(3):
		var at := center + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(low, high)
		if _path_ok(animal.position, at, family.info):
			_go(animal, at, Species.BOUND if hurry else Species.WALK, float(family.info.run) if hurry else float(family.info.walk), Species.REST, rng.randf_range(1.0, 3.0))
			return true
	return false

func _try_path(animal: Animal, to: Vector2, info: Dictionary) -> bool:
	if picks >= PICKS_PER_FRAME:
		return false
	picks += 1
	return _path_ok(animal.position, to, info)

# Chemin droit praticable : tous les PATH_STEP mètres, pente douce, pas d'eau, ni grotte ouverte, ni crevasse, ni rocher.
func _path_ok(from: Vector3, to: Vector2, info: Dictionary) -> bool:
	var start := Vector2(from.x, from.z)
	var length := start.distance_to(to)
	var limit: float = terrain.half_zones * ZONE - 8.0
	if absf(to.x) > limit or absf(to.y) > limit:
		return false
	var steps := maxi(ceili(length / PATH_STEP), 1)
	var spacing := length / steps
	var allowed := maxf(float(info.slope) * spacing, 0.1)
	var last := from.y
	for index in range(1, steps + 1):
		var at := start.lerp(to, float(index) / steps)
		var ground := _floor(at.x, at.y)
		if absf(ground - last) > allowed:
			return false
		last = ground
		if _water_depth(at.x, at.y, ground) > float(info.wade):
			return false
		if terrain.cave_open(Vector2i(roundi(at.x / SmoothTerrain.STEP), roundi(at.y / SmoothTerrain.STEP))) or terrain.in_crevasse(at) or terrain._under_rock(at, 0.2):
			return false
	return true

func _flee(animal: Animal, family: Family, away: Vector2, distance: float) -> void:
	var info := family.info
	var direction := away / distance if distance > 0.01 else Vector2.from_angle(rng.randf() * TAU)
	var from := Vector2(animal.position.x, animal.position.z)
	# Droit devant d'abord, puis de plus en plus de côté (jusqu'à passer à côté du joueur) ; loin, puis plus près.
	var to := Vector2.INF
	for attempt in range(6):
		var side := 0.5 * (attempt + 1)
		var tried := from + direction.rotated(rng.randf_range(-side, side)) * (rng.randf_range(6.0, 9.0) if attempt < 3 else rng.randf_range(3.0, 5.0))
		if _path_ok(animal.position, tried, info):
			to = tried
			break
	if to != Vector2.INF:
		_go(animal, to, Species.BOUND, float(info.flee), Species.WATCH, rng.randf_range(2.0, 4.0))
		animal.fleeing = true
	elif not _escape(animal, family, from + direction * 8.0):
		# Acculé (un trou, une butte, de l'eau tout autour) et nulle part où bondir : il reste aux aguets, face au
		# joueur, et réessaie un peu plus tard.
		_idle(animal, Species.WATCH, rng.randf_range(0.8, 1.6))
		animal.heading = atan2(-direction.x, -direction.y)
		animal.think = 0.6
	# Les siens se dressent et regardent d'où vient le danger.
	for other: Animal in family.members:
		if other != animal and other.state != Species.WALK and other.state != Species.BOUND and not other.airborne:
			other.state = Species.WATCH
			other.time_left = rng.randf_range(1.0, 2.5)
			other.heading = atan2(observer.x - other.position.x, observer.z - other.position.z)

func _arrive(animal: Animal, _family: Family) -> void:
	var was_fleeing := animal.fleeing
	_idle(animal, animal.then, animal.then_time)
	if animal.state == Species.SLEEP:
		animal.tries = 0
	if was_fleeing or (animal.state == Species.WATCH and observer_active and animal.distance < 20.0):
		animal.heading = atan2(observer.x - animal.position.x, observer.z - animal.position.z)

func _blocked(animal: Animal, _family: Family) -> void:
	_idle(animal, Species.WATCH, rng.randf_range(0.3, 1.0))
	animal.detour = true

# Grand bond : une courbe du départ à l'arrivée, sans toucher le sol entre les deux.
func _leap_step(animal: Animal, family: Family, delta: float) -> void:
	animal.leap_at = minf(animal.leap_at + delta / animal.leap_time, 1.0)
	var t := animal.leap_at
	var lift := maxf(absf(animal.leap_to.y - animal.leap_from.y) * 0.3, 0.0) + 0.35
	animal.position = animal.leap_from.lerp(animal.leap_to, t) + Vector3.UP * (4.0 * lift * t * (1.0 - t))
	animal.hop += delta * animal.speed
	if t >= 1.0:
		animal.leaping = false
		animal.position = animal.leap_to
		_arrive(animal, family)

func _move(animal: Animal, family: Family, delta: float) -> void:
	if animal.leaping:
		_leap_step(animal, family, delta)
		return
	var dx := animal.target.x - animal.position.x
	var dz := animal.target.y - animal.position.z
	var distance := sqrt(dx * dx + dz * dz)
	# Arrivé ; ou jamais arrivé (un obstacle qu'il ne voit pas) : il s'arrête là.
	if distance < 0.05 or animal.time_left < -3.0:
		_arrive(animal, family)
		return
	var info := family.info
	var step := minf(animal.speed * delta, distance)
	var nx := animal.position.x + dx / distance * step
	var nz := animal.position.z + dz / distance * step
	animal.heading = lerp_angle(animal.heading, atan2(dx, dz), minf(delta * TURN, 1.0))
	var ground := _ground(nx, nz, animal.position.y, animal.close)
	var rise := ground - animal.position.y
	if not _tree_hit:
		animal.inside = false
	# Un tronc, une marche trop haute, une chute trop grande (en fuite, il ose le double) : il s'arrête.
	if not animal.airborne and ((_tree_hit and not animal.inside) or rise > float(info.step_up) or rise < -float(info.drop) * (2.0 if animal.fleeing else 1.0)):
		_blocked(animal, family)
		return
	animal.position.x = nx
	animal.position.z = nz
	animal.hop += step
	if animal.airborne:
		_fall_to(animal, ground, delta)
	elif rise < -0.12:
		animal.airborne = true
		animal.fall = 0.0
		animal.fell_from = animal.position.y
	else:
		animal.position.y = ground

func _fall_to(animal: Animal, ground: float, delta: float) -> void:
	animal.fall -= GRAVITY * delta
	animal.position.y += animal.fall * delta
	if animal.position.y <= ground:
		animal.position.y = ground
		animal.fall = 0.0
		animal.airborne = false
		# Tombé de haut (le sol creusé sous lui) : sitôt posé, il cherche à repartir.
		if animal.fell_from - ground > 0.4 and animal.state != Species.WALK and animal.state != Species.BOUND:
			animal.startled = true
			_idle(animal, Species.WATCH, rng.randf_range(0.6, 1.4))

# --- Le sol ---

# Sol réel sous ce point, près de la hauteur y : avec les collisions (close), le premier appui sous l'animal ; sinon,
# ou sans appui à portée (trou profond, collisions pas encore faites), le haut du terrain calculé.
func _ground(x: float, z: float, y: float, close: bool) -> float:
	_tree_hit = false
	if close and _space != null:
		var found := _ray_ground(x, y, z)
		if not is_nan(found):
			return found
	return _floor(x, z)

func _ray_ground(x: float, y: float, z: float) -> float:
	_query.from = Vector3(x, y + RAY_UP, z)
	_query.to = Vector3(x, y - RAY_DOWN, z)
	_query.exclude = _exclude
	for attempt in range(4):
		var hit := _space.intersect_ray(_query)
		if hit.is_empty():
			return NAN
		var body: Object = hit.collider
		if body is Node:
			if body.is_in_group("ground") or body.is_in_group("rocks") or body.is_in_group("pebbles") or body.is_in_group("blocks"):
				return hit.position.y
			if body.is_in_group("trees"):
				_tree_hit = true
		var skipped: Array[RID] = _query.exclude.duplicate()
		skipped.append(hit.rid)
		_query.exclude = skipped
	return NAN

# Un tronc, un mur ou un rocher trop haut juste devant (rayon à mi-corps, aussi loin qu'il ira d'ici la prochaine réflexion).
func _obstacle_ahead(animal: Animal, family: Family) -> bool:
	var forward := Vector3(sin(animal.heading), 0.0, cos(animal.heading))
	var height: float = float(family.info.height) * animal.size * 0.5
	_query.from = animal.position + Vector3.UP * height
	_query.to = _query.from + forward * (animal.speed * THINK_NEAR + 0.25)
	_query.exclude = _exclude
	var hit := _space.intersect_ray(_query)
	if hit.is_empty():
		return false
	var body: Object = hit.collider
	if body is Node and body.is_in_group("trees"):
		return true
	# Pente du sol ou petit rocher qu'il monte d'un bond : pas un obstacle.
	var normal: Vector3 = hit.normal
	if normal.y > 0.55:
		return false
	_tree_hit = false
	var top := _ray_ground(hit.position.x + forward.x * 0.08, animal.position.y + float(family.info.step_up), hit.position.z + forward.z * 0.08)
	return _tree_hit or is_nan(top) or top - animal.position.y > float(family.info.step_up)

# Haut du terrain plein à cet endroit : le sol de la graine, ou, dans une colonne changée, le premier point plein en
# descendant (creusé ou posé), entre les quatre colonnes de 50 cm autour.
func _floor(x: float, z: float) -> float:
	var cx := floori(x / SmoothTerrain.STEP)
	var cz := floori(z / SmoothTerrain.STEP)
	var changed: Dictionary = terrain.columns
	if changed.is_empty() or not (changed.has(Vector2i(cx, cz)) or changed.has(Vector2i(cx + 1, cz)) or changed.has(Vector2i(cx, cz + 1)) or changed.has(Vector2i(cx + 1, cz + 1))):
		return terrain.height_at(x, z)
	var fx := x / SmoothTerrain.STEP - cx
	var fz := z / SmoothTerrain.STEP - cz
	var low := lerpf(_top(Vector2i(cx, cz)), _top(Vector2i(cx + 1, cz)), fx)
	var high := lerpf(_top(Vector2i(cx, cz + 1)), _top(Vector2i(cx + 1, cz + 1)), fx)
	return lerpf(low, high, fz)

func _top(column: Vector2i) -> float:
	if not terrain.columns.has(column):
		return terrain.ground_height(column)
	if _tops.has(column):
		return _tops[column]
	var start := ceili((terrain.ground_height(column) + TOP_ABOVE) / SmoothTerrain.STEP)
	var result: float = terrain.mother_rock_top * SmoothTerrain.STEP
	for y in range(start, terrain.mother_rock_top, -1):
		var below: float = terrain.density(Vector3i(column.x, y, column.y))
		if below > 0.0:
			var above: float = terrain.density(Vector3i(column.x, y + 1, column.y))
			result = (y + below / maxf(below - above, 0.0001)) * SmoothTerrain.STEP
			break
	_tops[column] = result
	return result

# Le terrain a changé à ces points (world.gd, _refresh_terrain) : le haut de ces colonnes est à relire.
func terrain_changed(points: Array) -> void:
	if _tops.is_empty():
		return
	for point: Vector3i in points:
		_tops.erase(Vector2i(point.x, point.z))

func _water_depth(x: float, z: float, ground: float) -> float:
	var level: float = world.water_surface(Vector2(x, z)) if world != null else terrain.water_level_at(Vector2(x, z))
	return level - ground

# --- Sauvegarde ---

# Par famille : numéro (2 octets), contrôle du centre (2), moment de sa dernière simulation (4 : secondes du temps de
# vie des animaux), nombre de membres (1) ; par membre : écart au centre en centimètres (2 + 2), cap (1), taille et
# jeune (1).
const RECORD_HEAD := 9
const RECORD_MEMBER := 6

func _encode(family: Family) -> PackedByteArray:
	var buffer := StreamPeerBuffer.new()
	buffer.put_u16(family.id)
	buffer.put_u16(_home_check(family))
	# Famille « loin » : le moment où on l'a quittée ; simulée en ce moment : maintenant.
	buffer.put_u32(clampi(roundi(family.left_at if family.level == AWAY and family.left_at >= 0.0 else clock), 0, 0xFFFFFFFF))
	buffer.put_u8(family.members.size())
	for animal: Animal in family.members:
		buffer.put_16(clampi(roundi((animal.position.x - family.home.x) * 100.0), -32000, 32000))
		buffer.put_16(clampi(roundi((animal.position.z - family.home.y) * 100.0), -32000, 32000))
		buffer.put_u8(int(fposmod(animal.heading, TAU) / TAU * 255.0))
		buffer.put_u8(clampi(roundi((animal.size - 0.5) * 200.0), 0, 127) | (128 if animal.young else 0))
	return buffer.data_array

static func _home_check(family: Family) -> int:
	return (roundi(family.home.x * 10.0) * 31 + roundi(family.home.y * 10.0)) & 0xFFFF

func _decode(family: Family) -> Array:
	var buffer := StreamPeerBuffer.new()
	buffer.data_array = family.saved
	if buffer.get_size() < RECORD_HEAD:
		return []
	buffer.get_u16()
	if buffer.get_u16() != _home_check(family):
		return []
	buffer.get_u32()
	var count := buffer.get_u8()
	if count < 1 or count > 16 or buffer.get_size() != RECORD_HEAD + count * RECORD_MEMBER:
		return []
	var result := []
	for index in range(count):
		var x := family.home.x + buffer.get_16() / 100.0
		var z := family.home.y + buffer.get_16() / 100.0
		var heading := buffer.get_u8() / 255.0 * TAU
		var packed := buffer.get_u8()
		result.append({"young": packed >= 128, "size": 0.5 + (packed & 127) / 200.0, "at": Vector2(x, z), "heading": heading})
	return result

# « temps » : le temps de vie des animaux (clock), repris à la réouverture (le rattrapage du temps en dépend).
func to_data() -> Dictionary:
	var species_data := {}
	for species: String in by_species:
		var records: Array = []
		for family: Family in by_species[species]:
			if family.born and family.touched:
				records.append(_encode(family))
			elif not family.saved.is_empty():
				records.append(family.saved)
		species_data[species] = {"apparition": int(versions.get(species, 0)), "familles": records}
	return {"format": FORMAT, "temps": clock, "especes": species_data}

static func valid_data(data: Variant) -> bool:
	return data is Dictionary and data.get("format") is int and int(data.format) >= 1 and data.get("especes") is Dictionary

# Ce qui a été enregistré : gardé par famille, appliqué quand elle naît. Une espèce dont la version d'apparition a
# changé n'est pas relue (ses familles ne sont plus les mêmes).
func from_data(data: Dictionary) -> void:
	if not valid_data(data) or int(data.format) > FORMAT:
		return
	var saved_clock: Variant = data.get("temps")
	if saved_clock is float or saved_clock is int:
		clock = maxf(clock, float(saved_clock))
	for species: String in by_species:
		var entry: Variant = data.especes.get(species)
		if not entry is Dictionary or int(entry.get("apparition", 0)) != int(versions.get(species, 0)) or not entry.get("familles") is Array:
			continue
		var list: Array = by_species[species]
		for record: Variant in entry.familles:
			if not record is PackedByteArray or record.size() < RECORD_HEAD:
				continue
			var id: int = record.decode_u16(0)
			if id < list.size() and not list[id].born and record.decode_u16(2) == _home_check(list[id]):
				list[id].saved = record
				list[id].touched = true
				# Depuis ce moment, plus de simulation : à rattraper quand la famille reviendra.
				list[id].left_at = minf(float(record.decode_u32(4)), clock)

func load_from(folder: String) -> String:
	if folder.is_empty():
		return ""
	var path := folder.path_join(FILE)
	if not FileAccess.file_exists(path):
		return ""
	var data: Variant = null
	var file := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_DEFLATE)
	if file != null:
		data = file.get_var()
		file.close()
	if valid_data(data):
		from_data(data)
		return ""
	# Illisible : mis de côté, jamais écrasé (comme les zones).
	var kept := path + ".illisible-" + Time.get_datetime_string_from_system().replace(":", "-")
	DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(kept))
	return "Animaux illisibles mis de côté : %s" % kept.get_file()

# Seulement si quelque chose a bougé depuis le dernier enregistrement ; écriture sûre (fichier temporaire, puis remplacement).
func save(folder: String) -> bool:
	if folder.is_empty() or not dirty:
		return true
	var path := folder.path_join(FILE)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var temporary := path + ".tmp"
	var file := FileAccess.open_compressed(temporary, FileAccess.WRITE, FileAccess.COMPRESSION_DEFLATE)
	if file == null:
		return false
	file.store_var(to_data())
	var error := file.get_error()
	file.close()
	if error != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary))
		return false
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(path)) != OK:
		return false
	dirty = false
	return true

# --- Informations ---

func animal_count(species: String = "") -> int:
	var total := 0
	for family: Family in families:
		if species.is_empty() or family.species == species:
			total += family.count
	return total

func nearest_family(at: Vector2, species: String = "") -> Family:
	var best: Family = null
	var best_distance := INF
	for family: Family in families:
		var distance := at.distance_squared_to(family.home)
		if distance < best_distance and (species.is_empty() or family.species == species):
			best_distance = distance
			best = family
	return best

static func direction_name(offset: Vector2) -> String:
	# Le nord de la carte : vers −Z ; l'est : vers +X.
	var names := ["à l'est", "au sud-est", "au sud", "au sud-ouest", "à l'ouest", "au nord-ouest", "au nord", "au nord-est"]
	return names[posmod(roundi(offset.angle() / (TAU / 8.0)), 8)]

# Ligne des informations du monde (F3).
func info_text() -> String:
	if families.is_empty():
		return "Animaux : aucun dans ce monde."
	var parts: Array = []
	for species: String in by_species:
		var list: Array = by_species[species]
		if not list.is_empty():
			parts.append("%d familles (%s, %d animaux)" % [list.size(), str(Species.SPECIES[species].name).to_lower(), animal_count(species)])
	var here := Vector2(observer.x, observer.z)
	var closest := nearest_family(here)
	var where := ""
	if closest != null:
		var offset := closest.home - here
		where = " La plus proche : %s à %d m %s." % [str(closest.info.name).to_lower(), roundi(offset.length()), direction_name(offset)] if offset.length() > 12.0 else " Une famille vit ici."
	var drawn := "" if view == null else " ; %d animés, %d en série" % [view.animated_count(), view.series_count()]
	return "Animaux : %s. Simulation proche : %d familles, lointaine : %d%s.%s" % [", ".join(parts), near.size(), far.size(), drawn, where]

# Animal visé : le premier dont la boule (centre à mi-corps) coupe ce rayon avant « reach » mètres ; {} sinon.
func animal_on_ray(from: Vector3, direction: Vector3, reach: float) -> Dictionary:
	var best := {}
	var best_along := reach
	for family: Family in near:
		if Vector2(from.x, from.z).distance_to(family.home) > family.radius + reach + 16.0:
			continue
		for animal: Animal in family.members:
			var radius: float = float(family.info.height) * animal.size * 0.5
			var offset := animal.position + Vector3.UP * radius - from
			var along := offset.dot(direction)
			if along < 0.0 or along > best_along:
				continue
			if (offset - direction * along).length() <= radius:
				best_along = along
				best = {"animal": animal, "family": family, "distance": along, "name": str(family.info.young_name if animal.young else family.info.name)}
	return best
