extends Node3D
# 0.0.8.84 (demande de l'utilisateur) : l'épieu lancé (world_survival.gd throw_spear) : il vole tout droit sous la gravité, la
# pointe dans le sens de sa course ; à chaque image physique, un rayon de sa pointe à sa place suivante trouve ce qu'il
# touche (les plantes ne l'arrêtent pas). Arrivé (ou perdu au bout de MAX_SECONDS) : le signal « landed », le monde le
# plante ou le pose (spear_landed). Un seul objet dessiné, rien d'autre : léger sur PC et sur le Web.
signal landed(flight: Node3D, value: Dictionary, hit: Dictionary, dir: Vector3, speed: float)

const Fire = preload("res://scripts/items/fire.gd")
const GRAVITY := 9.8
const MAX_SECONDS := 8.0
const LOWEST := -200.0

var value: Dictionary = {}
var velocity := Vector3.ZERO
var tip := Vector3.ZERO
var exclude: Array = []
var age := 0.0
var length := 1.6
var model: MeshInstance3D
var done := false
# 0.0.9.5 : le monde regarde si un animal est sur le chemin (rend l'endroit touché, INF : rien).
var animal_check: Callable
# 0.1.1.3 (#289) : le mur invisible du monde de test (m) : l'épieu qui le touche tombe droit à son pied. INF : aucun mur.
var walls := INF

func launch(spear: Dictionary, from: Vector3, start_velocity: Vector3, skip: Array) -> void:
	value = spear.duplicate(true)
	velocity = start_velocity
	tip = from
	exclude = skip.duplicate()
	length = float(value.get("longueur", 1.6))
	model = MeshInstance3D.new()
	model.mesh = Fire.wood_model(value)
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(model)
	_place()

func direction() -> Vector3:
	return velocity.normalized() if velocity.length_squared() > 0.0001 else Vector3.DOWN

# La pointe en tête : le modèle (repère d'un bâton, pointe en +Y) le long de la course.
func _place() -> void:
	var dir := direction()
	var thick := float(value.get("epaisseur", 3.0)) / 100.0
	global_position = tip - dir * length * 0.5
	var turn := Basis(Quaternion(Vector3.UP, dir)) if dir.dot(Vector3.UP) > -0.9999 else Basis(Vector3.RIGHT, PI)
	model.basis = turn * Basis.from_scale(Vector3(thick, length, thick))

func _physics_process(delta: float) -> void:
	if done:
		return
	age += delta
	velocity.y -= GRAVITY * delta
	var next := tip + velocity * delta
	if absf(next.x) > walls or absf(next.z) > walls:
		next = Vector3(clampf(next.x, -walls, walls), next.y, clampf(next.z, -walls, walls))
		velocity = Vector3(0.0, minf(velocity.y, 0.0), 0.0)
	var hit := _cast(tip, next)
	if animal_check.is_valid():
		var struck: Vector3 = animal_check.call(tip, next if hit.is_empty() else Vector3(hit.position), value)
		if struck != Vector3.INF:
			# Touché : l'épieu tombe là (au sol sous l'animal).
			tip = struck
			_place()
			velocity = velocity * 0.15
			_land({})
			return
	if not hit.is_empty():
		_land(hit)
		return
	tip = next
	_place()
	if age >= MAX_SECONDS or tip.y < LOWEST:
		_land({})

func _cast(from: Vector3, to: Vector3) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var skip := exclude.duplicate()
	for attempt in range(4):
		var query := PhysicsRayQueryParameters3D.create(from, to)
		query.exclude = skip
		var hit := space.intersect_ray(query)
		if hit.is_empty() or not is_instance_valid(hit.get("collider")):
			return {}
		var thing: Object = hit.collider
		if thing is Node and ((thing as Node).is_in_group("plants") or (thing as Node).is_in_group("shoots")):
			skip.append(hit.rid)
			continue
		return hit
	return {}

func _land(hit: Dictionary) -> void:
	done = true
	if not hit.is_empty():
		tip = hit.position
		_place()
	landed.emit(self, value, hit, direction(), velocity.length())
	queue_free()
