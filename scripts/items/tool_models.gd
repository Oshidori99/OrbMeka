extends RefCounted
# 0.0.8.6 (#211, #145) : modèles des outils fabriqués, faits en code : le manche (branche, couleur de son écorce, sa
# longueur et son épaisseur), la tête taillée glissée dans la fente du haut (stone_heads.gd), et les tours du lien autour
# (ficelle : fine ; liane : plus épaisse). En mètres, manche le long de +y, tranchant (ou pointe) vers +x. Un seul modèle
# par sorte d'outil (trois surfaces : le bois, la pierre, le lien) : dessiné en série au sol.
# 0.0.8.68 (demande de l'utilisateur : « on ne dirait pas que les ficelles accrochent la pierre au bâton ») : le lien
# refait comme un vrai ficelage :
# - le haut du manche dépasse au-dessus de la pierre (STUB), et ses deux moitiés fendues passent de chaque côté d'elle
#   (les « joues ») : on voit que la pierre est glissée dans la fente ;
# - des tours serrés autour du manche, juste sous la pierre et juste au-dessus (ils referment la fente) ;
# - des cordes qui font le tour de la pierre en biais, devant le manche d'un côté et derrière de l'autre : elles se
#   croisent en X sur chaque face, plaquent les joues contre la pierre et suivent sa forme (posées sur ses facettes) ;
# - un petit nœud et ses deux bouts, sous la pierre, du côté opposé au tranchant.
# Les tours se voient un par un pendant le ficelage (O + F) : d'abord sous la pierre, puis au-dessus, puis les cordes en X.
const StoneHeads = preload("res://scripts/items/stone_heads.gd")
const Trees = preload("res://scripts/nature/trees.gd")
# 0.0.8.91 : plus aucune relecture dans la carte graphique (mesuré : une image entière d'attente à chaque fois sur un
# PC bon marché, et un outil neuf en demandait cinq, à chaque tour de ficelle) : les points passent de l'outil de
# surface au modèle directement (commit_to_arrays), la tête de pierre garde les siens (stone_heads.gd).
const MeshArrays = preload("res://scripts/terrain/mesh_arrays.gd")
const BIND_COLORS := [Color("#6f7d4c"), Color("#c2b27c"), Color("#8e9c52"), Color("#5d6b34")]
# Le haut du manche dépasse de la pierre (m).
const STUB := 0.035
# Rayon de la corde (m) : ficelle, liane.
const CORD_STRING := 0.0026
const CORD_VINE := 0.0045
const CORD_SIDES := 5
const LOOP_POINTS := 56
const TURN_POINTS := 10
static var _meshes: Dictionary = {}
static var _bind_materials: Dictionary = {}

static func key_of(value: Dictionary) -> String:
	return "%s/%d/%d/%d/%d/%d/%d" % [value.get("objet", ""), int(value.get("pierre", 1)), int(value.get("taille", 4)), int(value.get("essence", 0)), roundi(float(value.get("longueur", 0.6)) * 20.0), int(value.get("lien", -1)), int(value.get("tours", 0))]

static func mesh(value: Dictionary) -> ArrayMesh:
	var key := key_of(value)
	if _meshes.has(key):
		return _meshes[key]
	var length := clampf(float(value.get("longueur", 0.6)), 0.3, 1.0)
	var radius := clampf(float(value.get("epaisseur", 3.5)), 1.5, 6.0) / 200.0
	var axe: bool = str(value.get("objet", "")).begins_with("hache")
	var kind := "hache" if axe else "pioche"
	var head_size: float = StoneHeads.scale_for(kind, int(value.get("taille", 4)))
	var head: ArrayMesh = StoneHeads.mesh(kind, 1.0)
	# La pierre : en travers du haut du manche (il passe en x = 0), le tranchant (ou la pointe) vers +x. Ses facettes, à
	# sa taille, servent à poser les joues et les cordes dessus.
	var head_x := head_size * (0.35 if axe else 0.1)
	var faces := _faces(head, Transform3D(Basis.from_scale(Vector3.ONE * head_size), Vector3(head_x, 0.0, 0.0)))
	var top := _reach(faces, Vector3(0.0, 1.0, 0.0), Vector3.DOWN, head_size * 0.4).y
	var bottom := _reach(faces, Vector3(0.0, -1.0, 0.0), Vector3.UP, head_size * 0.4).y
	var head_y := length - STUB - top
	var made := ArrayMesh.new()
	# 1. Le bois : le manche, et ses deux joues de chaque côté de la pierre.
	var cheek := radius * 0.5
	var cheek_width := radius * 1.5
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tube(wood, [Vector3.ZERO, Vector3(0.0, length, 0.0)], [Vector2.ONE * radius, Vector2.ONE * radius * 0.9], 8, false, true, 1.0 / 0.3)
	for side: float in [1.0, -1.0]:
		var path := []
		var sizes := []
		var steps := 12
		for step in range(steps + 1):
			var y := lerpf(bottom - radius * 0.8, top + radius * 0.8, float(step) / steps)
			var stone := absf(_reach(faces, Vector3(0.0, y, side), Vector3(0.0, 0.0, -side), 0.0).z)
			var wood_radius := _handle_radius(radius, length, head_y + y)
			path.append(Vector3(0.0, head_y + y, side * maxf(stone + cheek * 0.5, wood_radius - cheek * 0.45)))
			sizes.append(Vector2(cheek * 0.5, cheek_width * 0.5))
		_tube(wood, path, sizes, 6, false, true, 1.0 / 0.3)
	_commit(made, wood, Trees.material(clampi(int(value.get("essence", 0)), 0, 3), "bark"))
	# 2. La pierre.
	_add(made, MeshArrays.of(head, 0), Transform3D(Basis.from_scale(Vector3.ONE * head_size), Vector3(head_x, head_y, 0.0)), StoneHeads.material(int(value.get("pierre", 1))))
	# 3. Le lien.
	var turns := int(value.get("tours", 0))
	if value.has("lien") and turns > 0:
		var cord := CORD_VINE if int(value.lien) == 3 else CORD_STRING
		var bind := SurfaceTool.new()
		bind.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Tours serrés sous la pierre (1 à 5 selon les tours du lien) : une spirale autour du manche, vers le bas.
		var under := mini(turns, 3) + (1 if turns >= 5 else 0) + (1 if turns >= 8 else 0)
		var under_from := head_y + bottom - cord * 0.4
		_tube(bind, _spiral(radius, length, under_from, -1.0, under, cord), [Vector2.ONE * cord], CORD_SIDES, false, true)
		# Tours serrés au-dessus, sur le bout du manche qui dépasse (ils referment la fente).
		if turns >= 2:
			var room := floorf((STUB - cord * 2.5) / (cord * 2.0))
			var over := minf(2.0 if turns < 6 else 3.0, maxf(room, 1.0))
			_tube(bind, _spiral(radius, length, head_y + top + cord * 1.2, 1.0, over, cord), [Vector2.ONE * cord], CORD_SIDES, false, true)
		# Cordes en X : chacune fait le tour de la pierre en biais, devant le manche en haut et derrière en bas (lean 1),
		# ou l'inverse (lean -1) ; une deuxième corde à côté de la première quand le lien a beaucoup de tours.
		# Plus la pierre est grande, plus le X est ouvert (il passe toujours à côté du manche).
		var slope := maxf(radius + cord * 3.5, head_size * 0.22) / maxf(minf(top, -bottom), 0.01)
		var loops := []
		if turns >= 3:
			loops.append([1.0, 0.0])
		if turns >= 4:
			loops.append([-1.0, 0.0])
		if turns >= 6:
			loops[0][1] = -cord * 1.15
			loops.append([1.0, cord * 1.15])
		if turns >= 7:
			loops[1][1] = -cord * 1.15
			loops.append([-1.0, cord * 1.15])
		for loop: Array in loops:
			var lean: float = loop[0]
			var shift: float = loop[1]
			var path := []
			for step in range(LOOP_POINTS):
				var around := TAU * step / LOOP_POINTS
				var out := Vector3(0.0, cos(around), sin(around))
				var x := shift
				var point := Vector3.ZERO
				for pass_index in range(4):
					point = _reach(faces, Vector3(x, 0.0, 0.0) + out, -out, 0.0)
					x = lean * slope * point.y + shift
				point.x = x
				# Par-dessus la joue du manche (au milieu de la face), et la deuxième diagonale par-dessus la première.
				var over_cheek := cheek * smoothstep(cheek_width * 0.5 + cord * 3.0, cheek_width * 0.5 - cord, absf(x)) * absf(out.z)
				var over_cord := cord * 1.7 * smoothstep(cord * 5.0, cord, absf(x)) * absf(out.z) if lean < 0.0 else 0.0
				path.append(point + out * (cord * 1.0 + over_cheek + over_cord) + Vector3(0.0, head_y, 0.0))
			_tube(bind, path, [Vector2.ONE * cord], CORD_SIDES, true)
		# Le nœud (lien fini : TURNS_MIN tours) : une petite boucle sous la pierre, du côté opposé au tranchant, et ses deux bouts.
		if turns >= 4:
			var knot_y := under_from - (under - 0.5) * cord * 2.0
			var knot := Vector3(-(_handle_radius(radius, length, knot_y) + cord * 1.6), knot_y, 0.0)
			var ring := []
			for step in range(8):
				var around := TAU * step / 8.0
				ring.append(knot + Vector3(0.0, cos(around), sin(around)) * cord * 1.5)
			_tube(bind, ring, [Vector2.ONE * cord], CORD_SIDES, true)
			for side: float in [1.0, -1.0]:
				_tube(bind, [knot, knot + Vector3(-cord * 2.0, -cord * 3.0, side * cord * 2.0), knot + Vector3(-cord * 2.5, -cord * 9.0, side * cord * 4.5)], [Vector2.ONE * cord, Vector2.ONE * cord, Vector2.ONE * cord * 0.8], CORD_SIDES, false, true)
		_commit(made, bind, bind_material(int(value.lien)))
	_meshes[key] = made
	return made

# Rayon du manche à la hauteur y (il s'affine un peu vers le haut).
static func _handle_radius(radius: float, length: float, y: float) -> float:
	return radius * (1.0 - 0.1 * clampf(y / length, 0.0, 1.0))

# Des tours serrés autour du manche : une spirale depuis la hauteur « from », vers le haut (way 1) ou le bas (-1).
static func _spiral(radius: float, length: float, from: float, way: float, turns: float, cord: float) -> Array:
	var path := []
	var steps := maxi(2, roundi(turns * TURN_POINTS))
	for step in range(steps + 1):
		var around := TAU * turns * step / steps
		var y := from + way * cord * 2.0 * turns * step / steps
		var reach := _handle_radius(radius, length, y) + cord * 0.9
		path.append(Vector3(cos(around) * reach, y, sin(around) * reach))
	return path

# Les triangles d'un modèle (trois points par triangle), placés.
static func _faces(model: ArrayMesh, place: Transform3D) -> PackedVector3Array:
	var arrays := MeshArrays.of(model, 0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var made := PackedVector3Array()
	if arrays[Mesh.ARRAY_INDEX] != null and (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() > 0:
		for index: int in arrays[Mesh.ARRAY_INDEX]:
			made.append(place * points[index])
	else:
		for point in points:
			made.append(place * point)
	return made

# Le premier point de la pierre touché par un rayon (from, vers direction). Rien touché (la pierre s'arrête avant) : le
# pied du rayon (là où il passe au plus près du centre), reculé de « missed » vers son départ : la joue ou la corde
# rejoint alors le manche.
static func _reach(faces: PackedVector3Array, from: Vector3, direction: Vector3, missed: float) -> Vector3:
	var hit: Variant = _hit(faces, from, direction)
	# Un rayon qui passe pile entre deux facettes peut les manquer : un deuxième, juste à côté.
	if hit == null:
		hit = _hit(faces, from + Vector3(0.0009, 0.0, 0.0), direction)
	if hit == null:
		var way := direction.normalized()
		return from - way * from.dot(way) - way * missed
	return hit

static func _hit(faces: PackedVector3Array, from: Vector3, direction: Vector3) -> Variant:
	var best := INF
	var found: Variant = null
	for index in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, direction, faces[index], faces[index + 1], faces[index + 2])
		if hit != null:
			var distance := from.distance_squared_to(hit)
			if distance < best:
				best = distance
				found = hit
	return found

# Un tube le long de points : « sizes » (un par point, ou un seul pour tous) donne ses deux demi-largeurs (rond si elles
# sont égales, plat sinon : la première dans l'épaisseur, la seconde en travers) ; closed : il se referme en anneau ;
# cap : ses bouts sont fermés ; v_scale : étirement de l'image (écorce) le long du tube.
static func _tube(tool: SurfaceTool, points: Array, sizes: Array, sides: int, closed: bool, cap: bool = false, v_scale: float = 1.0) -> void:
	var count := points.size()
	if count < 2:
		return
	var tangents: Array = []
	for index in range(count):
		var before: Vector3 = points[(index - 1 + count) % count] if closed or index > 0 else points[0]
		var after: Vector3 = points[(index + 1) % count] if closed or index < count - 1 else points[count - 1]
		tangents.append((after - before).normalized())
	# Un repère qui glisse le long du chemin sans vriller.
	var first: Vector3 = tangents[0]
	var across := first.cross(Vector3.RIGHT if absf(first.x) < 0.9 else Vector3.UP).normalized()
	var frames: Array = []
	for index in range(count):
		var tangent: Vector3 = tangents[index]
		if index > 0 and (tangents[index - 1] as Vector3).dot(tangent) < 0.999999:
			across = Quaternion(tangents[index - 1], tangent) * across
		across = (across - tangent * across.dot(tangent)).normalized()
		frames.append(across)
	# Anneau fermé : le petit vrillage restant est réparti sur tout le tour.
	var twist := 0.0
	if closed:
		var back: Vector3 = Quaternion(tangents[count - 1], first) * (frames[count - 1] as Vector3) if (tangents[count - 1] as Vector3).dot(first) < 0.999999 else frames[count - 1]
		twist = back.signed_angle_to(frames[0], first)
	var rings: Array = []
	var travelled := 0.0
	for index in range(count):
		var tangent: Vector3 = tangents[index]
		var a: Vector3 = (frames[index] as Vector3).rotated(tangent, twist * index / count) if closed else frames[index]
		var b := tangent.cross(a)
		var size: Vector2 = sizes[mini(index, sizes.size() - 1)]
		if index > 0:
			travelled += (points[index] as Vector3).distance_to(points[index - 1])
		var ring := []
		for side in range(sides + 1):
			var around := TAU * side / sides
			var offset := a * cos(around) * size.x + b * sin(around) * size.y
			var normal := (a * cos(around) * size.y + b * sin(around) * size.x).normalized()
			ring.append([(points[index] as Vector3) + offset, normal, Vector2(float(side) / sides, travelled * v_scale)])
		rings.append(ring)
	for index in range(count if closed else count - 1):
		var here: Array = rings[index]
		var there: Array = rings[(index + 1) % count]
		for side in range(sides):
			_triangle(tool, here[side], here[side + 1], there[side + 1])
			_triangle(tool, here[side], there[side + 1], there[side])
	if cap and not closed:
		for end in [0, count - 1]:
			var out: Vector3 = (tangents[end] as Vector3) * (-1.0 if end == 0 else 1.0)
			var center := [points[end], out, Vector2(0.5, 0.5)]
			var ring: Array = rings[end]
			for side in range(sides):
				_triangle(tool, center, [ring[side][0], out, ring[side][2]], [ring[side + 1][0], out, ring[side + 1][2]])

# Un triangle (chaque coin : [point, normale, place dans l'image]), tourné du bon côté (vers ses normales).
static func _triangle(tool: SurfaceTool, a: Array, b: Array, c: Array) -> void:
	var facing := ((b[0] as Vector3) - (a[0] as Vector3)).cross((c[0] as Vector3) - (a[0] as Vector3))
	var outward: Vector3 = (a[1] as Vector3) + (b[1] as Vector3) + (c[1] as Vector3)
	var corners := [a, c, b] if facing.dot(outward) > 0.0 else [a, b, c]
	for corner: Array in corners:
		tool.set_normal(corner[1])
		tool.set_uv(corner[2])
		tool.add_vertex(corner[0])

static func _commit(made: ArrayMesh, tool: SurfaceTool, look: Material) -> void:
	tool.index()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tool.commit_to_arrays())
	made.surface_set_material(made.get_surface_count() - 1, look)

static func _add(made: ArrayMesh, arrays: Array, place: Transform3D, look: Material) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.append_from(MeshArrays.Points.new(arrays), 0, place)
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tool.commit_to_arrays())
	made.surface_set_material(made.get_surface_count() - 1, look)

static func bind_material(bind: int) -> StandardMaterial3D:
	var key := clampi(bind, 0, BIND_COLORS.size() - 1)
	if not _bind_materials.has(key):
		var made := StandardMaterial3D.new()
		made.albedo_color = BIND_COLORS[key]
		made.roughness = 0.95
		_bind_materials[key] = made
	return _bind_materials[key]
