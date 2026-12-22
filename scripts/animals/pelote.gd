extends RefCounted
# 0.0.9.10 (#329, idée de l'utilisateur du 13.12) : la pelote de fibres de Brioche : une boule de fibres attachée par une
# ficelle au bout d'un bâton (comme une canne à pêche). Faite par le code, légère (un seul appel de dessin par pièce,
# couleurs dans les sommets) :
# - au sol : le bâton couché, la ficelle et la pelote à côté (ground_mesh, origine au sol) ;
# - en main (first_person_hand.gd) : le bâton tenu vers l'avant (stick_mesh) ; la ficelle et la pelote pendent de son
#   bout et se balancent quand on bouge (Dangle : un petit pendule calculé dans le monde, sans physique du moteur).
# world.gd lit où est la pelote (ball_at, ball_speed) : agitée devant Brioche, il joue (animals.gd play).
const STICK := 0.6
const STICK_RADIUS := 0.011
const CORD := 0.34
const CORD_RADIUS := 0.0035
const BALL := 0.042
# 0.0.9.34 (#380) : la balle de fibres lancée (sans bâton) : son rayon (m), et la ficelle enroulée autour.
const TOY := 0.055
const WOOD := Color(0.42, 0.29, 0.17)
const STRAW := Color(0.78, 0.66, 0.40)
const STRAW_DARK := Color(0.62, 0.50, 0.28)
const CORD_PALE := Color(0.90, 0.84, 0.66)

static var _ground: ArrayMesh
static var _stick: ArrayMesh
static var _ball: ArrayMesh
static var _cord: ArrayMesh
static var _toy: ArrayMesh
static var _material: StandardMaterial3D
# Où est la pelote tenue en ce moment (Dangle), et à quelle vitesse elle bouge (m/s) ; INF : personne ne la tient.
static var ball_at := Vector3.INF
static var ball_speed := 0.0

static func material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.roughness = 0.9
	return _material

static func _add(tool: SurfaceTool, mesh: PrimitiveMesh, shape: Transform3D, color: Color, stripes: bool = false) -> void:
	var arrays := mesh.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for index in order:
		var point: Vector3 = points[index]
		var paint := color
		# La pelote : des tours de fibres croisés (bandes plus sombres).
		if stripes:
			var a := sin(point.y * 95.0 + point.x * 40.0)
			var b := sin(point.x * 90.0 - point.z * 60.0)
			if a > 0.75 or b > 0.8:
				paint = STRAW_DARK
		tool.set_color(paint)
		tool.set_normal((shape.basis * normals[index]).normalized())
		tool.add_vertex(shape * point)

static func _cylinder(radius: float, length: float, sides: int) -> CylinderMesh:
	var made := CylinderMesh.new()
	made.top_radius = radius * 0.9
	made.bottom_radius = radius
	made.height = length
	made.radial_segments = sides
	made.rings = 1
	return made

static func _sphere(radius: float) -> SphereMesh:
	var made := SphereMesh.new()
	made.radius = radius
	made.height = radius * 2.0
	made.radial_segments = 14
	made.rings = 8
	return made

# Le bâton, le long de +Y, de 0 (la main) à STICK (le bout).
static func stick_mesh() -> ArrayMesh:
	if _stick == null:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_add(tool, _cylinder(STICK_RADIUS, STICK, 8), Transform3D(Basis.IDENTITY, Vector3(0.0, STICK * 0.5, 0.0)), WOOD)
		_stick = tool.commit()
	return _stick

static func ball_mesh() -> ArrayMesh:
	if _ball == null:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_add(tool, _sphere(BALL), Transform3D.IDENTITY, STRAW, true)
		_ball = tool.commit()
	return _ball

# 0.0.9.34 (#380) : la balle de fibres : une boule sombre, des brins enroulés dans tous les sens (TOY_STRANDS, de trois
# teintes de paille, toujours les mêmes), et trois tours de ficelle claire autour. Environ 2 500 triangles, un seul dessin.
const TOY_STRANDS := 24
static func toy_mesh() -> ArrayMesh:
	if _toy == null:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var shades := [Color(0.80, 0.64, 0.34).srgb_to_linear(), Color(0.70, 0.54, 0.27).srgb_to_linear(), Color(0.60, 0.45, 0.21).srgb_to_linear()]
		_add(tool, _sphere(TOY * 0.93), Transform3D.IDENTITY, Color(0.46, 0.34, 0.16).srgb_to_linear())
		var dice := RandomNumberGenerator.new()
		dice.seed = 380
		for strand in range(TOY_STRANDS):
			var thread := TorusMesh.new()
			var thick := dice.randf_range(0.055, 0.08)
			thread.inner_radius = TOY * (1.0 - thick * 1.6)
			thread.outer_radius = TOY * (1.0 + thick * 0.4)
			thread.rings = 18
			thread.ring_segments = 4
			# Tous les sens, bien répartis : l'axe suit une spirale sur la demi-sphère.
			var high := 1.0 - (strand + 0.5) / TOY_STRANDS
			var angle := strand * 2.399963
			var axis := Vector3(cos(angle) * sqrt(1.0 - high * high), high, sin(angle) * sqrt(1.0 - high * high))
			_add(tool, thread, Transform3D(Basis(Quaternion(Vector3.UP, axis)), axis * TOY * dice.randf_range(-0.12, 0.12)), shades[strand % 3])
		for turn: Basis in [Basis.IDENTITY.rotated(Vector3.RIGHT, 0.35), Basis(Vector3.RIGHT, PI * 0.5).rotated(Vector3.UP, 0.6), Basis(Vector3.BACK, PI * 0.5).rotated(Vector3.UP, 0.3)]:
			var ring := TorusMesh.new()
			ring.inner_radius = TOY * 0.96
			ring.outer_radius = TOY * 1.09
			ring.rings = 18
			ring.ring_segments = 4
			_add(tool, ring, Transform3D(turn, Vector3.ZERO), CORD_PALE.srgb_to_linear())
		_toy = tool.commit()
	return _toy

# La ficelle : un cylindre de 1 m vers le bas (de 0 à -1 en Y), mis à la bonne longueur par l'échelle.
static func cord_mesh() -> ArrayMesh:
	if _cord == null:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_add(tool, _cylinder(CORD_RADIUS, 1.0, 5), Transform3D(Basis.IDENTITY, Vector3(0.0, -0.5, 0.0)), STRAW_DARK)
		_cord = tool.commit()
	return _cord

# Au sol : le bâton couché le long de X, la ficelle qui fait un coude, la pelote posée à côté du bout.
static func ground_mesh() -> ArrayMesh:
	if _ground == null:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var lying := Basis(Vector3.BACK, -PI * 0.5)
		_add(tool, _cylinder(STICK_RADIUS, STICK, 8), Transform3D(lying, Vector3(0.0, STICK_RADIUS, 0.0)), WOOD)
		var tip := Vector3(STICK * 0.5, STICK_RADIUS * 1.5, 0.0)
		var bend := tip + Vector3(0.12, -0.006, 0.08)
		var ball := Vector3(STICK * 0.5 + 0.06, BALL, 0.2)
		for part in [[tip, bend], [bend, ball + Vector3(0.0, BALL * 0.6, -BALL * 0.5)]]:
			var from: Vector3 = part[0]
			var to: Vector3 = part[1]
			var along := to - from
			var turn := Basis(Quaternion(Vector3.UP, along.normalized()))
			_add(tool, _cylinder(CORD_RADIUS, along.length(), 5), Transform3D(turn, (from + to) * 0.5), STRAW_DARK)
		_add(tool, _sphere(BALL), Transform3D(Basis.IDENTITY, ball), STRAW, true)
		_ground = tool.commit()
	return _ground

# La ficelle et la pelote qui pendent du bout du bâton tenu (« anchor » : le bâton, son bout à STICK le long de son Y).
# Un pendule de Verlet dans le monde : la pelote garde sa vitesse, la gravité la tire, la ficelle la retient.
class Dangle extends Node3D:
	var anchor: Node3D
	var cord: MeshInstance3D
	var ball: MeshInstance3D
	var _at := Vector3.INF
	var _before := Vector3.INF

	func _init() -> void:
		name = "PeloteQuiPend"
		top_level = true
		cord = MeshInstance3D.new()
		cord.name = "Ficelle"
		cord.mesh = load("res://scripts/animals/pelote.gd").cord_mesh()
		cord.material_override = load("res://scripts/animals/pelote.gd").material()
		cord.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cord)
		ball = MeshInstance3D.new()
		ball.name = "Pelote"
		ball.mesh = load("res://scripts/animals/pelote.gd").ball_mesh()
		ball.material_override = load("res://scripts/animals/pelote.gd").material()
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ball)

	func tip() -> Vector3:
		return anchor.global_transform * Vector3(0.0, STICK, 0.0) if is_instance_valid(anchor) else global_position

	func _process(delta: float) -> void:
		if not is_instance_valid(anchor) or not anchor.is_inside_tree():
			return
		var from := tip()
		if _at == Vector3.INF or _at.distance_to(from) > CORD * 3.0:
			_at = from + Vector3.DOWN * CORD
			_before = _at
		var step := clampf(delta, 0.001, 0.05)
		var moved := (_at - _before) * 0.985
		_before = _at
		_at += moved + Vector3.DOWN * 9.8 * step * step
		var pull := _at - from
		_at = from + (pull.normalized() if pull.length() > 0.0001 else Vector3.DOWN) * CORD
		var speed := _at.distance_to(_before) / step
		var script: GDScript = load("res://scripts/animals/pelote.gd")
		script.ball_at = _at
		script.ball_speed = lerpf(float(script.ball_speed), speed, 0.2)
		global_transform = Transform3D.IDENTITY
		var along := _at - from
		var hang := along.normalized() if along.length() > 0.0001 else Vector3.DOWN
		if hang.dot(Vector3.DOWN) < -0.999:
			hang = (hang + Vector3(0.01, 0.0, 0.0)).normalized()
		cord.global_transform = Transform3D(Basis(Quaternion(Vector3.DOWN, hang)) * Basis.from_scale(Vector3(1.0, maxf(along.length() - BALL, 0.01), 1.0)), from)
		ball.global_position = _at

	func _exit_tree() -> void:
		var script: GDScript = load("res://scripts/animals/pelote.gd")
		script.ball_at = Vector3.INF
		script.ball_speed = 0.0
