extends RefCounted
# 0.1.2.6 (#370, #317, demandes de l'utilisateur) : les formes d'un geste de creusage : quelles sous-cellules de 50 cm il
# prend. Seulement des calculs (aucun nœud) : le geste, sa durée, le contour de visée et l'image du menu lisent les mêmes.
# - cube (et pavé) : largeur × hauteur × profondeur, contre la surface visée ;
# - tunnel : le même au niveau des pieds, un passage plat ;
# - escaliers montant et descendant : marches de 50 cm de haut et 1 m de profond (le terrain est lissé : plus courtes,
#   elles seraient une pente).
# Un passage est rangé sur une grille de sa largeur (et de ses marches) : les gestes se suivent sans zigzag, sans rien
# retenir entre deux gestes. Il commence à la première tranche encore pleine devant le joueur.
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")

const CUBE := "cube"
const TUNNEL := "tunnel"
const STAIRS_UP := "escalier_monte"
const STAIRS_DOWN := "escalier_descend"
const ALL := [CUBE, TUNNEL, STAIRS_UP, STAIRS_DOWN]
# Profondeur d'une marche (sous-cellules).
const TREAD := 2
# Valeur d'une sous-cellule creusée dans un passage : plus vide que DUG (-0,5), pour 2 m de haut libres au lieu de 1,83 m.
const CARVED := -1.0

static func is_passage(shape: String) -> bool:
	return shape in [TUNNEL, STAIRS_UP, STAIRS_DOWN]

# Sens horizontal du regard, le long de la grille (jamais nul).
static func heading(forward: Vector3) -> Vector3i:
	if absf(forward.x) > absf(forward.z):
		return Vector3i(1 if forward.x > 0.0 else -1, 0, 0)
	return Vector3i(0, 0, 1 if forward.z > 0.0 else -1)

# Une cellule décalée (offset, en sous-cellules : x vers la droite, y vers le haut, z vers l'avant), selon le regard à plat.
static func shift(ahead: Vector3i, offset: Vector3i) -> Vector3i:
	return _right(ahead) * offset.x + Vector3i.UP * offset.y + ahead * offset.z

static func _right(ahead: Vector3i) -> Vector3i:
	return Vector3i(-ahead.z, 0, ahead.x)

# Un pas tourné par quarts de tour : turns.y vers le haut (l'avant monte), puis turns.x vers la droite.
static func turned(step: Vector3i, ahead: Vector3i, turns: Vector2i) -> Vector3i:
	var right := _right(ahead)
	var front := step.x * ahead.x + step.z * ahead.z
	var side := step.x * right.x + step.z * right.z
	var up := step.y
	for quarter in posmod(turns.y, 4):
		var before := front
		front = -up
		up = before
	for quarter in posmod(turns.x, 4):
		var before := front
		front = -side
		side = before
	return ahead * front + right * side + Vector3i.UP * up

# size : largeur (de côté), hauteur (le long d'un mur ; vers l'avant sur le sol), profondeur (dans la matière). look : le regard.
# Suivre le regard : normal = -look. Tournée autour de la visée (center), puis décalée.
static func cube(center: Vector3i, normal: Vector3, look: Vector3, size: Vector3i, offset := Vector3i.ZERO, turns := Vector2i.ZERO) -> Array[Vector3i]:
	var ahead := heading(look)
	var into := Vector3i.ZERO
	var axis := normal.abs().max_axis_index()
	into[axis] = -1 if normal[axis] >= 0.0 else 1
	var up := ahead if axis == Vector3.AXIS_Y else Vector3i.UP
	var side := Vector3i.ZERO
	for each in 3:
		side[each] = 1 if into[each] == 0 and up[each] == 0 else 0
	# Le coin de départ et les trois pas, tournés une seule fois.
	var from := center + shift(ahead, offset) - turned(side, ahead, turns) * ((size.x - 1) / 2) - turned(up, ahead, turns) * ((size.y - 1) / 2)
	side = turned(side, ahead, turns)
	up = turned(up, ahead, turns)
	into = turned(into, ahead, turns)
	var result: Array[Vector3i] = []
	for depth in size.z:
		for height in size.y:
			for width in size.x:
				result.append(from + side * width + up * height + into * depth)
	return result

# Le sol sous les pieds : son point plein le plus haut ; en vol, juste sous la sous-cellule visée.
static func floor_under(terrain: RefCounted, feet: Vector3, aimed: Vector3i) -> int:
	var under := SmoothTerrain.point_of(feet)
	for y in range(under.y + 1, under.y - 3, -1):
		if terrain.density(Vector3i(under.x, y, under.z)) > 0.0:
			return y
	return aimed.y - 1

# Un passage : tranches de « size.x » × « size.y », sur « size.z » tranches de 50 cm, à partir de la première encore pleine
# (à « reach » tranches au plus devant le joueur) ; vide s'il n'y a rien à creuser devant. offset : comme cube. right : quarts de
# tour vers la droite ; il part alors de la visée, pas des pieds.
static func passage(shape: String, terrain: RefCounted, feet: Vector3, look: Vector3, aimed: Vector3i, size: Vector3i, reach: int, offset := Vector3i.ZERO, right := 0) -> Array[Vector3i]:
	var moved := shift(heading(look), offset)
	var ahead := turned(heading(look), heading(look), Vector2i(right, 0))
	var along := absi(ahead.z) * 2
	var across := 2 - along
	var sense: int = ahead[along]
	var ground := floor_under(terrain, feet, aimed) + moved.y
	var from := (SmoothTerrain.point_of(feet) if posmod(right, 4) == 0 else aimed - ahead) + moved
	var rise: int = {STAIRS_UP: 1, STAIRS_DOWN: -1}.get(shape, 0)
	var first := floori(aimed[across] / float(size.x)) * size.x + moved[across]
	var tread := floori(from[along] / float(TREAD))
	var level := ground
	var result: Array[Vector3i] = []
	var length := 0
	for step in range(1, reach + size.z + 1):
		if length == 0 and step > reach:
			break
		var slice: int = from[along] + sense * step
		var turn := floori(slice / float(TREAD)) != tread
		tread = floori(slice / float(TREAD))
		var points := _slice(along, slice, first, level + (rise if turn else 0), size)
		# L'escalier montant commence au pied de la matière, pas dans le vide devant elle ; il suit d'abord ses marches déjà faites.
		if rise > 0 and length == 0:
			if not _full(terrain, _slice(along, slice, first, level, size)):
				continue
			if turn and not _full(terrain, points):
				level += rise
				continue
		if turn:
			level += rise
		if length > 0 or _full(terrain, points):
			# Un escalier : des marches entières (TREAD tranches) ; celle-ci est déjà à moitié vide : on la compte depuis son début.
			if rise != 0 and length == 0 and not turn:
				result.append_array(_slice(along, slice - sense, first, level, size))
				length += 1
			result.append_array(points)
			length += 1
			if length >= size.z:
				break
	return result

# Une tranche de 50 cm, de bas en haut, posée sur « level ».
static func _slice(along: int, slice: int, first: int, level: int, size: Vector3i) -> Array[Vector3i]:
	var points: Array[Vector3i] = []
	for height in range(1, size.y + 1):
		for width in size.x:
			var point := Vector3i(first + width, level + height, first + width)
			point[along] = slice
			points.append(point)
	return points

static func _full(terrain: RefCounted, points: Array[Vector3i]) -> bool:
	return points.any(func(point: Vector3i) -> bool: return terrain.density(point) > 0.0)
