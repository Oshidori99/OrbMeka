extends Node3D
# 0.0.9.34 (#380, choix de l'utilisateur) : la balle de fibres lancée (world_animals.gd throw_ball), ou poussée par un animal qui
# joue : elle vole sous la gravité, rebondit (de moins en moins haut), roule et s'arrête dans l'herbe ; dans l'eau, elle
# flotte. Tout est calculé ici, sans la physique du moteur : un rayon par image en vol, deux quand elle roule (les
# plantes ne l'arrêtent pas, un tronc ou un rocher la renvoie). Arrêtée : le signal « landed », le monde en refait un
# objet posé. Un seul objet dessiné : léger sur PC et sur le Web.
signal landed(flight: Node3D, value: Dictionary, at: Vector3, floating: bool)
signal bounced(at: Vector3, strength: float)

const Pelote = preload("res://scripts/animals/pelote.gd")
const RADIUS := Pelote.TOY
const GRAVITY := 9.8
const AIR := 0.10
# Rebond : part de la vitesse gardée contre la surface (BOUNCE) et le long d'elle (GRIP) ; en dessous de SETTLE m/s vers
# le sol, elle ne rebondit plus : elle roule.
const BOUNCE := 0.45
const GRIP := 0.78
const SETTLE := 1.1
# En roulant : l'herbe la freine (m/s², et GRASS de plus par m/s : même en pente raide, elle ne file jamais loin) ; arrêtée
# sous STILL m/s si la pente ne l'emporte pas (plus de 27°).
const DRAG := 4.5
const GRASS := 0.6
const STILL := 0.22
const MAX_SECONDS := 10.0
const FLOAT_SECONDS := 1.2
const LOWEST := -200.0

var value: Dictionary = {}
var velocity := Vector3.ZERO
var at := Vector3.ZERO
var exclude: Array = []
var age := 0.0
var rolling := false
var floating := 0.0
var done := false
var model: MeshInstance3D
# Hauteur de l'eau à un endroit (world_terrain.gd water_surface ; -INF : pas d'eau).
var water_at: Callable
# Le sol là où il n'est pas encore solide (loin du joueur : world_animals.gd ball_floor ; -INF : il l'est, le rayon suffit).
var floor_of: Callable
# 0.1.1.3 (#289) : le mur invisible du monde de test (m) : elle rebondit dessus. INF : aucun mur.
var walls := INF

func launch(ball: Dictionary, from: Vector3, start_velocity: Vector3, skip: Array) -> void:
	value = ball.duplicate(true)
	velocity = start_velocity
	at = from
	exclude = skip.duplicate()
	model = MeshInstance3D.new()
	model.mesh = Pelote.toy_mesh()
	model.material_override = Pelote.material()
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(model)
	global_position = at

func _physics_process(delta: float) -> void:
	step(delta)

func step(delta: float) -> void:
	if done:
		return
	age += delta
	var before := at
	if floating > 0.0:
		_float(delta)
	elif rolling:
		_roll(delta)
	else:
		_fly(delta)
	if done:
		return
	_stay_outside(before)
	if absf(at.x) > walls:
		at.x = clampf(at.x, -walls, walls)
		velocity.x *= -BOUNCE
	if absf(at.z) > walls:
		at.z = clampf(at.z, -walls, walls)
		velocity.z *= -BOUNCE
	global_position = at
	# Elle tourne sur elle-même dans le sens de sa course.
	var moved := at - before
	var axis := Vector3.UP.cross(moved)
	if axis.length_squared() > 0.0000001:
		model.basis = (Basis(axis.normalized(), minf(moved.length() / RADIUS, 1.2)) * model.basis).orthonormalized()
	if age >= MAX_SECONDS or at.y < LOWEST:
		_stop(false)

# 0.1.2.2 (#427) : jamais de l'autre côté du sol. En entrant dans l'eau, en flottant vers la berge, en rebondissant ou en roulant au
# pied d'une pente raide, elle était déplacée d'un coup, sans regarder entre les deux (1 balle sur 100 finissait sous le sol).
# Si le sol, un rocher ou un tronc coupe le chemin de son centre, elle reste où elle était et repart de l'autre côté.
func _stay_outside(before: Vector3) -> void:
	if at.is_equal_approx(before):
		return
	# Elle arrive de loin, là où le sol est seulement calculé, à quelques centimètres du sol dessiné : posée sur le vrai.
	if floor_of.is_valid() and floor_of.call(Vector2(before.x, before.z)) != -INF and floor_of.call(Vector2(at.x, at.z)) == -INF:
		var real := _cast(at + Vector3.UP * 0.6, at)
		if not real.is_empty() and Vector3(real.normal).y > 0.35:
			at.y = float(real.position.y) + RADIUS
			return
	var hit := _cast(before, at)
	if hit.is_empty():
		return
	var normal := Vector3(hit.normal)
	at = before
	var into := velocity.dot(normal)
	if into < 0.0:
		velocity -= normal * into * (1.0 + BOUNCE)
	velocity *= GRIP

func _fly(delta: float) -> void:
	velocity.y -= GRAVITY * delta
	velocity *= maxf(1.0 - AIR * delta, 0.0)
	var next := at + velocity * delta
	if _enters_water(next):
		return
	var dir := velocity.normalized() if velocity.length_squared() > 0.0001 else Vector3.DOWN
	var hit := _cast(at, next + dir * RADIUS)
	if hit.is_empty():
		# La jointure de deux zones du terrain a une fente très fine : un second rayon, 3 cm à côté.
		var beside := Vector3(0.03, 0.0, 0.03)
		hit = _cast(at + beside, next + dir * RADIUS + beside)
	if hit.is_empty():
		at = next
		return
	var normal := Vector3(hit.normal)
	at = Vector3(hit.position) + normal * (RADIUS + 0.003)
	var into := velocity.dot(normal)
	if into >= 0.0:
		return
	if normal.y > 0.6 and into > -SETTLE:
		velocity -= normal * into
		rolling = true
		return
	bounced.emit(at, -into)
	velocity = (velocity - normal * into) * GRIP - normal * into * BOUNCE

func _roll(delta: float) -> void:
	var floor_hit := _cast(at + Vector3.UP * 0.1, at + Vector3.DOWN * (RADIUS + 0.12))
	if floor_hit.is_empty() or Vector3(floor_hit.normal).y < 0.35:
		rolling = false
		return
	var normal := Vector3(floor_hit.normal)
	var pull := Vector3.DOWN * GRAVITY
	pull -= normal * pull.dot(normal)
	velocity += pull * delta
	velocity -= normal * velocity.dot(normal)
	var speed := velocity.length()
	var slower := maxf(speed - (DRAG + GRASS * speed) * delta, 0.0)
	velocity = velocity * (slower / speed) if speed > 0.0001 else Vector3.ZERO
	if slower < STILL and pull.length() <= DRAG:
		at = Vector3(floor_hit.position) + Vector3.UP * RADIUS * 0.95
		_stop(false)
		return
	var next := at + velocity * delta
	if _enters_water(next):
		return
	# Un tronc, un rocher, une marche devant : elle est renvoyée doucement.
	if slower > 0.01:
		var wall := _cast(at, next + velocity.normalized() * RADIUS)
		if not wall.is_empty() and Vector3(wall.normal).y < 0.6:
			var out := Vector3(wall.normal)
			bounced.emit(at, slower * 0.6)
			velocity = velocity - out * velocity.dot(out) * (1.0 + BOUNCE)
			return
	var under := _cast(next + Vector3.UP * 0.12, next + Vector3.DOWN * (RADIUS + 0.12))
	if under.is_empty():
		# Un trou, une marche vers le bas : elle retombe.
		rolling = false
		at = next
		return
	at = Vector3(next.x, float(under.position.y) + RADIUS, next.z)

# Dans l'eau : elle remonte à la surface, ralentit et s'arrête là.
func _enters_water(next: Vector3) -> bool:
	if not water_at.is_valid():
		return false
	var surface: float = water_at.call(Vector2(next.x, next.z))
	if surface == -INF or next.y > surface - RADIUS * 0.2:
		return false
	at = Vector3(next.x, surface, next.z)
	bounced.emit(at, minf(velocity.length() * 0.3, 2.0))
	velocity = Vector3(velocity.x, 0.0, velocity.z) * 0.25
	rolling = false
	floating = FLOAT_SECONDS
	return true

func _float(delta: float) -> void:
	floating -= delta
	velocity *= maxf(1.0 - 1.5 * delta, 0.0)
	at += velocity * delta
	if floating <= 0.0:
		_stop(true)

# Plantes et objets posés traversés par un rayon, au plus (avant : 4, et derrière eux le sol n'arrêtait plus la balle).
const CAST_PASSES := 16

func _cast(from: Vector3, to: Vector3) -> Dictionary:
	if not is_inside_tree():
		return {}
	var space := get_world_3d().direct_space_state
	var skip := exclude.duplicate()
	for attempt in range(CAST_PASSES):
		var query := PhysicsRayQueryParameters3D.create(from, to)
		query.exclude = skip
		var hit := space.intersect_ray(query)
		if hit.is_empty() or not is_instance_valid(hit.get("collider")):
			return _far_floor(from, to)
		var thing: Object = hit.collider
		if thing is Node and ((thing as Node).is_in_group("plants") or (thing as Node).is_in_group("shoots") or (thing as Node).is_in_group("ground_items")):
			skip.append(hit.rid)
			continue
		return hit
	return {}

# Loin du joueur, le terrain n'a pas de collision : sa hauteur suffit.
func _far_floor(from: Vector3, to: Vector3) -> Dictionary:
	if not floor_of.is_valid():
		return {}
	var high: float = floor_of.call(Vector2(to.x, to.z))
	if high == -INF or to.y > high or from.y < high - 0.6:
		return {}
	var dx := maxf(floor_of.call(Vector2(to.x + 0.25, to.z)), high - 1.0) - high
	var dz := maxf(floor_of.call(Vector2(to.x, to.z + 0.25)), high - 1.0) - high
	return {"position": Vector3(to.x, high, to.z), "normal": Vector3(-dx, 0.25, -dz).normalized()}

func _stop(on_water: bool) -> void:
	done = true
	landed.emit(self, value, at, on_water)
	queue_free()
