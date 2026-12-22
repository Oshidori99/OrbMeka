extends Node3D
# 0.0.9.10 (#60, 2e partie, décisions de l'utilisateur du 11 au 13.12) : Brioche céleste.
# Qui tape trop un céleste (world_animals.gd celestial_tap : la 3e tape d'une journée de jeu, la 4e si Brioche a bien confiance)
# voit Brioche apparaître devant lui, sa couronne sur la tête et son bâton céleste à la patte (les pièces « Couronne » et
# « Baton » de assets/animals/brioche.glb, cachées le reste du temps). Il lève le bâton et frappe le sol (animation
# « celeste », sources_blender/animaux/nekoshi.py) : une aura dorée monte autour du joueur, puis l'éclair tombe sur lui
# (signal struck : world.gd fait les dégâts, en Survie seulement), et Brioche repart d'où il venait dans des lueurs.
# Rien de gore ni de trop effrayant : un éclair bleu-blanc bref, un petit éclat de lumière, pas d'écran blanc.
# Tout est fait ici, par le code (aura, éclair, lumière) ; les sons par world.play_sound (fichiers ou recettes de
# game_sounds.gd). Le vrai Brioche, lui, n'est pas dessiné le temps de la scène (animals.gd brioche_leaves).
signal struck
signal finished

const MODEL := "res://assets/animals/brioche.glb"
const AnimalFur = preload("res://scripts/animals/animal_fur.gd")
# Un peu plus grand que d'habitude (0,46 m) : c'est le Dieu du jeu.
const HEIGHT := 0.6
# Le temps de la scène (s) : il apparaît, l'animation « celeste » commence (le bâton frappe le sol à 1,25 s de
# l'animation), l'éclair tombe, il repart.
const APPEAR := 0.5
const CLIP_AT := 0.5
const SLAM := 1.75
const BOLT := 2.6
const BOLT_TIME := 0.45
const LEAVE := 3.7
const END := 4.2
const BOLT_HEIGHT := 16.0
const BOLT_STEPS := 14
const BOLT_WIDTH := 0.14
const GOLD := Color(1.0, 0.82, 0.38)
const BOLT_COLOR := Color(0.82, 0.92, 1.0)

var world: Node
var target: Node3D
var time := 0.0
var cat: Node3D
var anim: AnimationPlayer
var bolt: MeshInstance3D
var flash: OmniLight3D
var ring: MeshInstance3D
var motes: CPUParticles3D
var _done := {}
var _bolt_at := Vector3.ZERO
var _rng := RandomNumberGenerator.new()

static var _scene: PackedScene

# Lance la scène : Brioche à « at » (au sol), tourné vers « face » ; l'éclair tombe sur « player_node ».
func start(world_node: Node, at: Vector3, face: Vector3, player_node: Node3D) -> void:
	name = "BriocheCeleste"
	world = world_node
	target = player_node
	_rng.seed = hash([at.x, at.z, "eclair"])
	global_position = at
	rotation.y = atan2(face.x - at.x, face.z - at.z)
	if _scene == null and ResourceLoader.exists(MODEL):
		_scene = load(MODEL)
	if _scene != null:
		cat = _scene.instantiate()
		cat.name = "Brioche"
		add_child(cat)
		var look := StandardMaterial3D.new()
		look.vertex_color_use_as_albedo = true
		look.roughness = 0.7
		look.metallic_specular = 0.4
		# Un léger éclat doré : il n'est pas tout à fait de ce monde.
		look.emission_enabled = true
		look.emission = GOLD
		look.emission_energy_multiplier = 0.12
		# 0.0.9.35 (#388) : sa fourrure et sa couronne en or, avec le même éclat.
		var looks := {AnimalFur.PIECE: AnimalFur.fur().duplicate(), AnimalFur.CROWN: AnimalFur.gold().duplicate()}
		for made: StandardMaterial3D in looks.values():
			made.emission_enabled = true
			made.emission = GOLD
			made.emission_energy_multiplier = 0.12
		var top := 0.61
		for part: MeshInstance3D in cat.find_children("*", "MeshInstance3D", true, false):
			part.visible = true
			part.material_override = looks.get(str(part.name), look)
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if str(part.name) == "Brioche" and part.mesh != null:
				var box := part.mesh.get_aabb()
				top = maxf(box.position.y + box.size.y, 0.01)
		cat.set_meta("size", HEIGHT / top)
		cat.scale = Vector3.ONE * 0.01
		anim = cat.find_child("AnimationPlayer", true, false)
		if anim != null and anim.has_animation("assis"):
			anim.play("assis")
	_sound("celeste_couronne", at, -4.0)
	_glimmers(at + Vector3.UP * 0.3, 0.6)

func _process(delta: float) -> void:
	time += delta
	if is_instance_valid(cat):
		var size := float(cat.get_meta("size", 1.0))
		var grow := clampf(time / APPEAR, 0.0, 1.0)
		var shrink := clampf((time - LEAVE) / 0.35, 0.0, 1.0)
		# Il apparaît en grandissant un peu trop, puis se pose ; il repart en rapetissant.
		var bounce := 1.0 + 0.12 * sin(grow * PI)
		cat.scale = Vector3.ONE * maxf(size * grow * bounce * (1.0 - shrink), 0.001)
	if time >= CLIP_AT and _once("clip") and anim != null and anim.has_animation("celeste"):
		anim.play("celeste", 0.15)
	if time >= SLAM and _once("slam"):
		_sound("celeste_baton", global_position, -3.0)
		_glimmers(global_position + Vector3.UP * 0.05, 0.3)
		_start_aura()
		_sound("celeste_aura", _feet(), -6.0, 0.1)
	if is_instance_valid(ring):
		var share := clampf((time - SLAM) / (BOLT - SLAM), 0.0, 1.0)
		ring.global_position = _feet() + Vector3.UP * 0.04
		ring.scale = Vector3.ONE * lerpf(0.3, 1.0, share)
		var fade := 1.0 - clampf((time - BOLT) / 0.5, 0.0, 1.0)
		(ring.material_override as StandardMaterial3D).albedo_color = Color(GOLD, 0.75 * fade)
		if is_instance_valid(motes):
			motes.global_position = _feet()
	if time >= BOLT and _once("bolt"):
		_bolt_at = _feet()
		_strike_bolt()
		_sound("celeste_eclair", _bolt_at, 0.0)
		struck.emit()
	if is_instance_valid(bolt):
		var since := time - BOLT
		# Deux petits clignements, puis il s'efface.
		bolt.visible = not (since > 0.07 and since < 0.11) and since < BOLT_TIME
		var left := clampf(1.0 - since / BOLT_TIME, 0.0, 1.0)
		(bolt.material_override as StandardMaterial3D).albedo_color = Color(BOLT_COLOR, left)
		if is_instance_valid(flash):
			flash.light_energy = 5.0 * left * left
	if time >= LEAVE and _once("leave"):
		_sound("celeste_depart", global_position, -5.0)
		_glimmers(global_position + Vector3.UP * 0.3, 0.6)
	if time >= END and _once("end"):
		finished.emit()
		queue_free()

func _once(key: String) -> bool:
	if _done.has(key):
		return false
	_done[key] = true
	return true

func _feet() -> Vector3:
	return target.global_position if is_instance_valid(target) else global_position

func _sound(sound: String, at: Vector3, volume_db: float, delay: float = 0.0) -> void:
	if world != null and world.has_method("play_sound"):
		world.play_sound(sound, at, volume_db, delay)

func _glimmers(at: Vector3, size: float) -> void:
	if world != null and world.has_method("_glimmers"):
		world._glimmers(at, GOLD, size)

static func _glow(color: Color) -> StandardMaterial3D:
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.albedo_color = color
	return look

# L'aura : un anneau doré qui s'élargit au sol autour du joueur, et des lueurs qui montent.
func _start_aura() -> void:
	ring = MeshInstance3D.new()
	ring.name = "Aura"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.62
	torus.outer_radius = 0.7
	torus.rings = 32
	torus.ring_segments = 6
	ring.mesh = torus
	ring.material_override = _glow(Color(GOLD, 0.75))
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.top_level = true
	add_child(ring)
	ring.global_position = _feet() + Vector3.UP * 0.04
	motes = CPUParticles3D.new()
	motes.name = "LueursAura"
	motes.amount = 28
	motes.lifetime = 0.9
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	motes.emission_ring_axis = Vector3.UP
	motes.emission_ring_radius = 0.65
	motes.emission_ring_inner_radius = 0.5
	motes.emission_ring_height = 0.05
	motes.direction = Vector3.UP
	motes.spread = 10.0
	motes.gravity = Vector3.ZERO
	motes.initial_velocity_min = 0.8
	motes.initial_velocity_max = 1.6
	motes.scale_amount_min = 0.03
	motes.scale_amount_max = 0.06
	var fade := Gradient.new()
	fade.set_color(0, Color(GOLD, 1.0))
	fade.set_color(1, Color(GOLD, 0.0))
	motes.color_ramp = fade
	var dot := SphereMesh.new()
	dot.radius = 0.5
	dot.height = 1.0
	dot.radial_segments = 6
	dot.rings = 3
	var look := _glow(Color.WHITE)
	look.vertex_color_use_as_albedo = true
	dot.material = look
	motes.mesh = dot
	motes.top_level = true
	add_child(motes)
	motes.global_position = _feet()
	motes.emitting = true
	get_tree().create_timer(BOLT - SLAM + 0.2).timeout.connect(func() -> void:
		if is_instance_valid(motes):
			motes.emitting = false)

# L'éclair : une ligne brisée du ciel jusqu'aux pieds du joueur (deux rubans croisés : visible de partout), deux petites
# branches, et un bref éclat de lumière bleutée.
func _strike_bolt() -> void:
	var points: Array[Vector3] = []
	var top := _bolt_at + Vector3(_rng.randf_range(-1.5, 1.5), BOLT_HEIGHT, _rng.randf_range(-1.5, 1.5))
	for step in range(BOLT_STEPS + 1):
		var share := float(step) / BOLT_STEPS
		var point := top.lerp(_bolt_at, share)
		if step > 0 and step < BOLT_STEPS:
			var wander := 0.9 * (1.0 - share * 0.7)
			point += Vector3(_rng.randf_range(-wander, wander), 0.0, _rng.randf_range(-wander, wander))
		points.append(point)
	var made := ArrayMesh.new()
	var corners := PackedVector3Array()
	_ribbons(corners, points, BOLT_WIDTH)
	for branch_from in [4, 8]:
		var start: Vector3 = points[branch_from]
		var end := start + Vector3(_rng.randf_range(-2.0, 2.0), -_rng.randf_range(1.5, 2.5), _rng.randf_range(-2.0, 2.0))
		_ribbons(corners, [start, start.lerp(end, 0.5) + Vector3(_rng.randf_range(-0.4, 0.4), 0.0, _rng.randf_range(-0.4, 0.4)), end], BOLT_WIDTH * 0.5)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = corners
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	bolt = MeshInstance3D.new()
	bolt.name = "Eclair"
	bolt.mesh = made
	bolt.material_override = _glow(BOLT_COLOR)
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bolt.top_level = true
	add_child(bolt)
	bolt.global_transform = Transform3D.IDENTITY
	flash = OmniLight3D.new()
	flash.name = "EclatEclair"
	flash.light_color = BOLT_COLOR
	flash.light_energy = 5.0
	flash.omni_range = 14.0
	flash.shadow_enabled = false
	flash.top_level = true
	add_child(flash)
	flash.global_position = _bolt_at + Vector3.UP * 2.5

static func _ribbons(corners: PackedVector3Array, points: Array, width: float) -> void:
	for index in range(points.size() - 1):
		var a: Vector3 = points[index]
		var b: Vector3 = points[index + 1]
		for side: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
			var half := side * width * 0.5
			corners.append_array([a - half, b - half, b + half, a - half, b + half, a + half])
