extends Node3D
# 0.0.9.7 (#249 « Nature vivante », demandes de l'utilisateur du 12.12) : le monde agréable à écouter, autour du joueur.
# - Oiseaux de jour (surtout le matin), près des arbres : posés au sol, ils sautillent ; ils s'envolent quand on approche
#   (moins vite si on est accroupi), d'autres arrivent en volant. Leurs chants viennent des arbres proches.
# - La nuit : la chouette (« hou-hou ») et parfois le rossignol ; une nuit sur deux, une chouette visible sur une branche
#   (là où commencent les branches d'un arbre proche), qui tourne la tête et s'envole si on s'approche trop.
# - Grillons : beaucoup la nuit, partout dans l'herbe (un fond qui monte avec la nuit et l'herbe autour) ; un peu le jour,
#   parfois, surtout dans les prairies. Quelques petits grillons sautent dans l'herbe tout près.
# - Plus calme sous terre, sous l'eau et là où il n'y a ni arbre ni herbe (montagnes, déserts).
# Très léger : rien d'enregistré, rien de calculé loin du joueur ; oiseaux et grillons dessinés en série (deux MultiMesh),
# ailes, tête et sauts faits par la carte graphique (shaders/oiseau.gdshader) ; un seul relevé des arbres proches toutes
# les TREES_EVERY s. Sons sur le bus « Ambiance » (Paramètres → Son).
const DayNight = preload("res://scripts/nature/day_night.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const BIRD_SHADER := preload("res://shaders/oiseau.gdshader")
const BIRD_MODEL := "res://assets/animals/oiseau.glb"
const OWL_MODEL := "res://assets/animals/chouette.glb"
# Doivent rester ceux de sources_blender/animaux/oiseaux.py.
const WING_FROM := 0.021
const HEAD_FROM := 0.212

const BIRDS_MAX := 10
const BIRDS_MAX_WEB := 6
const BIRD_REACH := Vector2(9.0, 30.0)
const BIRD_FLEE := 4.5
const BIRD_FLEE_CROUCHED := 2.2
const BIRD_FLY_SPEED := 5.5
const BIRD_GONE := 40.0
# Moineau, merle, mésange, pinson, rouge-gorge : la couleur multiplie celle du modèle (brun).
const BIRD_TINTS := [Color(1.0, 1.0, 1.0), Color(0.28, 0.27, 0.30), Color(0.85, 1.05, 0.75), Color(1.1, 0.9, 0.85), Color(1.25, 0.95, 0.8)]
const TREES_EVERY := 3.0
# 0.0.9.19 (#351, « jamais entendu d'oiseau ») : les chants viennent des arbres jusqu'à 60 m (36 avant : souvent un ou deux
# arbres seulement, loin) ; les oiseaux posés, eux, restent entre BIRD_REACH.
const TREES_REACH := 60.0
const OWL_REACH := Vector2(10.0, 26.0)
const OWL_FLEE := 6.0
const CRICKETS_MAX := 8
const CRICKET_REACH := Vector2(1.5, 6.0)
# Sons : chants des oiseaux (jour), chouette et rossignol (nuit), grillons (fond la nuit, chants isolés le jour).
const SONG_EVERY_MORNING := Vector2(1.5, 4.0)
const SONG_EVERY_DAY := Vector2(4.0, 10.0)
const OWL_EVERY := Vector2(14.0, 38.0)
const NIGHTINGALE_EVERY := Vector2(35.0, 110.0)
const CRICKET_EVERY_DAY := Vector2(5.0, 16.0)
const CRICKET_BED := "grillons_nuit"
# 0.0.9.19 (#351) : plus fort (0,55 avant, et proportionnel à l'herbe : à peine audible), et volumes des chants relevés :
# avant, un chant d'un arbre à 30 m arrivait vers -28 dB (rien sous la musique). SONG_REACH : distance (m) où un chant
# garde tout son volume (GameSounds.play, « reach »).
const CRICKET_BED_GAIN := 0.9
const SONG_DB := Vector2(-9.0, -3.0)
const SONG_REACH := 14.0
const OWL_DB := -5.0
const NIGHTINGALE_DB := -7.0
const CRICKET_DB := -10.0
const GRASS_EVERY := 1.5

var world: Node3D
var rng := RandomNumberGenerator.new()
var web := false
var birds: Array = []
var owl := {}
var crickets: Array = []
var trees: Array = []
var _bird_multi: MultiMesh
var _owl_node: MultiMeshInstance3D
var _cricket_multi: MultiMesh
var _trees_wait := 0.0
var _song_wait := 2.0
var _owl_wait := 8.0
var _nightingale_wait := 30.0
var _cricket_wait := 6.0
var _grass_wait := 0.0
var grass_share := 0.0
var _owl_night := -1
# Pour les tests : derniers sons joués par la nature et volume voulu des grillons.
var heard: Array = []
var cricket_gain := 0.0

func setup(game_world: Node3D, compat: bool) -> void:
	world = game_world
	web = compat
	rng.seed = hash([int(world.get("terrain_seed")), "nature"])
	name = "Nature"

func _ready() -> void:
	var bird_mesh := _model_mesh(BIRD_MODEL)
	_bird_multi = MultiMesh.new()
	_bird_multi.transform_format = MultiMesh.TRANSFORM_3D
	_bird_multi.use_colors = true
	_bird_multi.use_custom_data = true
	_bird_multi.mesh = bird_mesh
	_bird_multi.instance_count = BIRDS_MAX_WEB if web else BIRDS_MAX
	_bird_multi.visible_instance_count = 0
	var bird_node := MultiMeshInstance3D.new()
	bird_node.name = "Oiseaux"
	bird_node.multimesh = _bird_multi
	bird_node.material_override = _material(0.0)
	bird_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bird_node)
	var owl_multi := MultiMesh.new()
	owl_multi.transform_format = MultiMesh.TRANSFORM_3D
	owl_multi.use_colors = true
	owl_multi.use_custom_data = true
	owl_multi.mesh = _model_mesh(OWL_MODEL)
	owl_multi.instance_count = 1
	owl_multi.visible_instance_count = 0
	_owl_node = MultiMeshInstance3D.new()
	_owl_node.name = "Chouette"
	_owl_node.multimesh = owl_multi
	_owl_node.material_override = _material(HEAD_FROM)
	_owl_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_owl_node)
	_cricket_multi = MultiMesh.new()
	_cricket_multi.transform_format = MultiMesh.TRANSFORM_3D
	_cricket_multi.mesh = _cricket_mesh()
	_cricket_multi.instance_count = CRICKETS_MAX
	_cricket_multi.visible_instance_count = 0
	var cricket_node := MultiMeshInstance3D.new()
	cricket_node.name = "Grillons"
	cricket_node.multimesh = _cricket_multi
	cricket_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cricket_node.visibility_range_end = 12.0
	add_child(cricket_node)

func _material(head_from: float) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = BIRD_SHADER
	made.set_shader_parameter("wing_from", WING_FROM)
	made.set_shader_parameter("head_from", head_from)
	return made

# Le modèle d'un .glb (sans relire ses points : rien ne revient de la carte graphique).
static func _model_mesh(path: String) -> Mesh:
	var scene: PackedScene = load(path) if ResourceLoader.exists(path) else null
	if scene == null:
		return BoxMesh.new()
	var root := scene.instantiate()
	var found: Mesh = null
	var stack: Array = [root]
	while not stack.is_empty() and found == null:
		var node: Node = stack.pop_back()
		if node is MeshInstance3D:
			found = (node as MeshInstance3D).mesh
		stack.append_array(node.get_children())
	root.free()
	return found if found != null else BoxMesh.new()

# Grillon : un petit corps allongé (2,5 cm) brun-vert, fait par le code.
static func _cricket_mesh() -> Mesh:
	var made := CapsuleMesh.new()
	made.radius = 0.005
	made.height = 0.026
	made.radial_segments = 6
	made.rings = 2
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.22, 0.20, 0.10)
	material.roughness = 0.6
	made.material = material
	return made

# --- Chaque image ---
func update(delta: float) -> void:
	var player: Node3D = world.get("player")
	if not is_instance_valid(player) or not is_inside_tree():
		return
	var ear: Vector3 = player.global_position
	var minutes: float = float(world.call("sun_time")) if world.has_method("sun_time") else 720.0
	var light := DayNight.daylight(minutes)
	var open := clampf(float(world.get("sky_open")), 0.0, 1.0)
	var wet: bool = bool(world.get("underwater"))
	var outside := 0.0 if wet else smoothstep(0.35, 0.85, open)
	_trees_wait -= delta
	if _trees_wait <= 0.0:
		_trees_wait = TREES_EVERY
		trees = world.call("standing_trees_near", ear, TREES_REACH) if world.has_method("standing_trees_near") else []
	_grass_wait -= delta
	if _grass_wait <= 0.0:
		_grass_wait = GRASS_EVERY
		grass_share = _grass_around(ear)
	_update_birds(delta, player, ear, minutes, light, outside)
	_update_owl(delta, ear, light, outside)
	_update_crickets(delta, ear, light, outside)
	_update_calls(delta, ear, minutes, light, outside)

func _wanted_birds(minutes: float, light: float, outside: float) -> int:
	if light < 0.6 or outside < 0.5 or trees.is_empty():
		return 0
	var t := DayNight.day_wrap(minutes)
	var most := float(BIRDS_MAX_WEB if web else BIRDS_MAX)
	var share := 1.0 if t < 600.0 else (0.55 if t < 1080.0 else 0.45)
	return mini(roundi(most * share * clampf(trees.size() / 6.0, 0.3, 1.0)), int(most))

func _update_birds(delta: float, player: Node3D, ear: Vector3, minutes: float, light: float, outside: float) -> void:
	var wanted := _wanted_birds(minutes, light, outside)
	var crouched: bool = bool(player.get("crouching")) if "crouching" in player else false
	var flee := BIRD_FLEE_CROUCHED if crouched else BIRD_FLEE
	var settled := birds.filter(func(bird: Dictionary) -> bool: return int(bird.state) != 2).size()
	if settled < wanted and rng.randf() < delta * 0.8:
		_bird_arrives(ear)
	elif settled > wanted and rng.randf() < delta * 0.3:
		for bird: Dictionary in birds:
			if int(bird.state) == 0:
				_bird_leaves(bird, ear)
				break
	var index := 0
	var kept: Array = []
	for bird: Dictionary in birds:
		bird.t = float(bird.t) + delta
		match int(bird.state):
			1:
				# Il arrive : il plane jusqu'à sa place en battant des ailes.
				var share := clampf(float(bird.t) / float(bird.time), 0.0, 1.0)
				bird.at = (bird.from as Vector3).lerp(bird.to, share) + Vector3.UP * sin(share * PI) * 1.2
				bird.fly = 1.0 - smoothstep(0.85, 1.0, share)
				if share >= 1.0:
					bird.state = 0
					bird.t = 0.0
					bird.at = bird.to
			0:
				bird.fly = 0.0
				bird.wait = float(bird.wait) - delta
				if bird.wait <= 0.0:
					bird.wait = rng.randf_range(0.6, 2.5)
					bird.yaw = float(bird.yaw) + rng.randf_range(-1.4, 1.4)
					bird.hop = 0.0
				if float(bird.get("hop", 1.0)) < 1.0:
					bird.hop = minf(float(bird.hop) + delta * 4.0, 1.0)
					var step := Vector3(sin(float(bird.yaw)), 0.0, cos(float(bird.yaw))) * delta * 0.35
					var ground := _ground(bird.to + step)
					if is_finite(ground) and absf(ground - (bird.to as Vector3).y) < 0.15:
						bird.to = Vector3((bird.to as Vector3).x + step.x, ground, (bird.to as Vector3).z + step.z)
				bird.at = bird.to + Vector3.UP * (sin(minf(float(bird.get("hop", 1.0)), 1.0) * PI) * 0.04)
				var near := Vector2((bird.at as Vector3).x - ear.x, (bird.at as Vector3).z - ear.z).length()
				var running: bool = player.get("velocity") is Vector3 and (player.get("velocity") as Vector3).length() > 4.0
				if near < flee or (running and near < flee * 1.8):
					_bird_leaves(bird, ear)
			2:
				# Il s'en va : il s'envole loin du joueur, de plus en plus haut.
				bird.at = (bird.at as Vector3) + (bird.away as Vector3) * BIRD_FLY_SPEED * delta
				bird.fly = 1.0
				if float(bird.t) > 6.0 or (bird.at as Vector3).distance_to(ear) > BIRD_GONE:
					continue
		kept.append(bird)
		var facing := float(bird.yaw)
		if int(bird.state) != 0:
			var heading: Vector3 = bird.away if int(bird.state) == 2 else ((bird.to as Vector3) - (bird.from as Vector3))
			facing = atan2(heading.x, heading.z)
		if index < _bird_multi.instance_count:
			_bird_multi.set_instance_transform(index, Transform3D(Basis(Vector3.UP, facing), bird.at))
			_bird_multi.set_instance_color(index, BIRD_TINTS[int(bird.kind)])
			_bird_multi.set_instance_custom_data(index, Color(float(bird.fly), float(bird.phase), 0.0, 0.0))
			index += 1
	birds = kept
	_bird_multi.visible_instance_count = index

func _bird_arrives(ear: Vector3) -> void:
	if trees.is_empty() or birds.size() >= _bird_multi.instance_count:
		return
	var tree: Dictionary = trees[rng.randi() % trees.size()]
	var base: Vector3 = tree.at
	var spot := Vector3(base.x, 0.0, base.z) + Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU) * rng.randf_range(float(tree.trunk) + 0.4, maxf(float(tree.crown) * 1.2, float(tree.trunk) + 1.5))
	var flat := Vector2(spot.x - ear.x, spot.z - ear.z).length()
	if flat < BIRD_REACH.x or flat > BIRD_REACH.y:
		return
	var ground := _ground(spot)
	if not is_finite(ground) or float(world.call("water_surface", Vector2(spot.x, spot.z))) > ground - 0.05:
		return
	spot.y = ground
	var from := spot + Vector3(rng.randf_range(-8.0, 8.0), rng.randf_range(4.0, 7.0), rng.randf_range(-8.0, 8.0))
	birds.append({"state": 1, "t": 0.0, "time": rng.randf_range(1.6, 2.6), "from": from, "to": spot, "at": from, "yaw": rng.randf() * TAU,
		"wait": rng.randf_range(0.5, 2.0), "hop": 1.0, "kind": rng.randi() % BIRD_TINTS.size(), "phase": rng.randf(), "fly": 1.0})

func _bird_leaves(bird: Dictionary, ear: Vector3) -> void:
	var away := Vector3((bird.at as Vector3).x - ear.x, 0.0, (bird.at as Vector3).z - ear.z)
	if away.length() < 0.1:
		away = Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)
	away = away.normalized().rotated(Vector3.UP, rng.randf_range(-0.6, 0.6))
	bird.away = (away + Vector3.UP * rng.randf_range(0.45, 0.8)).normalized()
	bird.state = 2
	bird.t = 0.0
	_play("oiseau_envol", bird.at, -8.0)

func _ground(at: Vector3) -> float:
	var terrain: Variant = world.get("terrain")
	if terrain == null:
		return INF
	return float(terrain.height_at(at.x, at.z))

# --- La chouette ---
func _update_owl(delta: float, ear: Vector3, light: float, outside: float) -> void:
	var night_index := int(world.get("day_count"))
	var night := light < 0.15 and outside > 0.5
	if night and owl.is_empty() and night_index != _owl_night:
		# Une nuit sur deux (tiré de la graine et du jour) : une chouette se pose sur un arbre proche.
		var chance := RandomNumberGenerator.new()
		chance.seed = hash([int(world.get("terrain_seed")), "chouette", night_index])
		if chance.randf() < 0.5:
			_owl_lands(ear)
		if not owl.is_empty() or chance.randf() >= 0.5:
			_owl_night = night_index
	if owl.is_empty():
		_owl_node.multimesh.visible_instance_count = 0
		return
	var at: Vector3 = owl.at
	var flat := Vector2(at.x - ear.x, at.z - ear.z).length()
	if not night or flat > 70.0:
		owl = {}
		_owl_night = -1 if night else _owl_night
		return
	if flat < OWL_FLEE:
		_play("oiseau_envol", at, -4.0)
		owl = {}
		return
	# La tête se tourne vers le joueur (en tours, par rapport au corps), sans dépasser un demi-tour.
	var toward := atan2(ear.x - at.x, ear.z - at.z) - float(owl.yaw)
	var wanted := wrapf(toward, -PI, PI) / TAU
	owl.head = move_toward(float(owl.head), clampf(wanted, -0.35, 0.35), delta * 0.12)
	_owl_node.multimesh.visible_instance_count = 1
	_owl_node.multimesh.set_instance_transform(0, Transform3D(Basis(Vector3.UP, float(owl.yaw)), at))
	_owl_node.multimesh.set_instance_color(0, Color(1, 1, 1))
	_owl_node.multimesh.set_instance_custom_data(0, Color(0.0, float(owl.phase), float(owl.head), 0.0))

func _owl_lands(ear: Vector3) -> void:
	for attempt in range(6):
		if trees.is_empty():
			return
		var tree: Dictionary = trees[rng.randi() % trees.size()]
		var base: Vector3 = tree.at
		var flat := Vector2(base.x - ear.x, base.z - ear.z).length()
		if flat < OWL_REACH.x or flat > OWL_REACH.y or float(tree.branches) < 2.0:
			continue
		# Contre le tronc, là où partent les branches, tournée vers le joueur.
		var side := Vector3(ear.x - base.x, 0.0, ear.z - base.z).normalized()
		var at := base + side * (float(tree.trunk) + 0.06) + Vector3.UP * float(tree.branches)
		owl = {"at": at, "yaw": atan2(side.x, side.z), "head": 0.0, "phase": rng.randf()}
		return

# --- Les grillons ---
func _grass_around(ear: Vector3) -> float:
	var terrain: Variant = world.get("terrain")
	if terrain == null:
		return 0.0
	var count := 0
	var total := 0
	for dx in [-6.0, 0.0, 6.0]:
		for dz in [-6.0, 0.0, 6.0]:
			total += 1
			var at := Vector2(ear.x + dx, ear.z + dz)
			var column := Vector2i(roundi(at.x / SmoothTerrain.STEP), roundi(at.y / SmoothTerrain.STEP))
			if terrain.surface_kind(column) in [-1, SmoothTerrain.DIRT] and not terrain.needle_floor(column) and not terrain.is_desert(at) and terrain.ground_height(column) > float(world.call("water_surface", at)):
				count += 1
	return float(count) / total

func _update_crickets(delta: float, ear: Vector3, light: float, outside: float) -> void:
	var night := 1.0 - light
	cricket_gain = CRICKET_BED_GAIN * night * sqrt(grass_share) * outside
	var sounds: Variant = world.get("sounds")
	if sounds is Object and is_instance_valid(sounds):
		sounds.set_bed(CRICKET_BED, cricket_gain)
	# Quelques grillons visibles, tout près, dans l'herbe : plus la nuit, quelques-uns le jour dans les prairies.
	var wanted := roundi(CRICKETS_MAX * grass_share * outside * lerpf(0.25 if trees.size() < 3 else 0.0, 1.0, night))
	while crickets.size() < wanted:
		var spot := ear + Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU) * rng.randf_range(CRICKET_REACH.x, CRICKET_REACH.y)
		var ground := _ground(spot)
		if not is_finite(ground):
			break
		crickets.append({"at": Vector3(spot.x, ground, spot.z), "yaw": rng.randf() * TAU, "t": rng.randf() * 3.0, "jump": rng.randf_range(1.5, 5.0)})
	while crickets.size() > wanted:
		crickets.pop_back()
	var index := 0
	for cricket: Dictionary in crickets:
		cricket.t = float(cricket.t) + delta
		var at: Vector3 = cricket.at
		if Vector2(at.x - ear.x, at.z - ear.z).length() > CRICKET_REACH.y * 1.6:
			cricket.t = 0.0
			cricket.at = ear + Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU) * rng.randf_range(CRICKET_REACH.x, CRICKET_REACH.y)
			cricket.at.y = _ground(cricket.at)
			at = cricket.at
		var lift := 0.0
		if float(cricket.t) > float(cricket.jump):
			# Un saut de 30 cm en 0,35 s.
			var share := (float(cricket.t) - float(cricket.jump)) / 0.35
			if share >= 1.0:
				cricket.t = 0.0
				cricket.jump = rng.randf_range(1.5, 5.0)
				var hop := Vector3(sin(float(cricket.yaw)), 0.0, cos(float(cricket.yaw))) * 0.3
				cricket.at = at + hop
				cricket.at.y = _ground(cricket.at)
				cricket.yaw = float(cricket.yaw) + rng.randf_range(-1.0, 1.0)
				at = cricket.at
			else:
				at += Vector3(sin(float(cricket.yaw)), 0.0, cos(float(cricket.yaw))) * 0.3 * share
				lift = sin(share * PI) * 0.12
		if is_finite(at.y):
			_cricket_multi.set_instance_transform(index, Transform3D(Basis(Vector3.UP, float(cricket.yaw)) * Basis(Vector3.RIGHT, PI * 0.5), at + Vector3.UP * (0.01 + lift)))
			index += 1
	_cricket_multi.visible_instance_count = index

# --- Les chants ---
func _update_calls(delta: float, ear: Vector3, minutes: float, light: float, outside: float) -> void:
	if outside < 0.3:
		return
	var t := DayNight.day_wrap(minutes)
	_song_wait -= delta
	if light > 0.5 and not trees.is_empty() and _song_wait <= 0.0:
		var every: Vector2 = SONG_EVERY_MORNING if t < 600.0 else SONG_EVERY_DAY
		_song_wait = rng.randf_range(every.x, every.y) / clampf(trees.size() / 5.0, 0.4, 1.0)
		var tree: Dictionary = trees[rng.randi() % trees.size()]
		_play("oiseau_chant", (tree.at as Vector3) + Vector3.UP * (float(tree.branches) + 1.0), rng.randf_range(SONG_DB.x, SONG_DB.y), SONG_REACH)
	var night := light < 0.15
	_owl_wait -= delta
	if night and _owl_wait <= 0.0:
		_owl_wait = rng.randf_range(OWL_EVERY.x, OWL_EVERY.y)
		var from: Vector3 = owl.at if not owl.is_empty() else _far_tree_spot(ear)
		if is_finite(from.x):
			_play("chouette", from, OWL_DB, SONG_REACH)
	_nightingale_wait -= delta
	if night and _nightingale_wait <= 0.0:
		_nightingale_wait = rng.randf_range(NIGHTINGALE_EVERY.x, NIGHTINGALE_EVERY.y)
		var from := _far_tree_spot(ear)
		if is_finite(from.x) and rng.randf() < 0.6:
			_play("rossignol", from, NIGHTINGALE_DB, SONG_REACH)
	_cricket_wait -= delta
	if light > 0.5 and _cricket_wait <= 0.0:
		_cricket_wait = rng.randf_range(CRICKET_EVERY_DAY.x, CRICKET_EVERY_DAY.y)
		# Le jour : surtout dans les prairies (beaucoup d'herbe, peu d'arbres).
		if grass_share > 0.6 and trees.size() < 4 and rng.randf() < 0.7:
			var spot := ear + Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU) * rng.randf_range(3.0, 10.0)
			_play("grillon", spot, CRICKET_DB)

func _far_tree_spot(ear: Vector3) -> Vector3:
	if trees.is_empty():
		return Vector3.INF
	var tree: Dictionary = trees[rng.randi() % trees.size()]
	return (tree.at as Vector3) + Vector3.UP * (float(tree.branches) + 1.5)

func _play(sound: String, at: Vector3, volume_db: float, reach := 0.0) -> void:
	heard.append(sound)
	if heard.size() > 30:
		heard.pop_front()
	var sounds: Variant = world.get("sounds")
	if sounds is Object and is_instance_valid(sounds):
		sounds.play(sound, at, volume_db, 0.0, "Ambiance", reach)
