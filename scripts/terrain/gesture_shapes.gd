extends RefCounted
# 0.1.2.6 (#370, #317, demandes de l'utilisateur) : les formes d'un geste de creusage : quelles sous-cellules de 50 cm il
# prend. Seulement des calculs (aucun nœud) : le geste, sa durée, le contour de visée et l'image du menu lisent les mêmes.
# - cube (et pavé) : largeur × hauteur × profondeur, contre la surface visée ;
# - tunnel : le même au niveau des pieds, un passage plat ;
# - escaliers montant et descendant : au départ, marches de 50 cm de haut et 1 m de profond (le terrain est lissé : plus
#   courtes, c'est presque une pente) ; les deux se règlent (0.1.3.11, #504 ; « one » : hauteur, longueur, en sous-cellules).
# Un passage est rangé sur une grille de sa largeur (et de ses marches) : les gestes se suivent sans zigzag, sans rien
# retenir entre deux gestes. Il commence à la première tranche encore pleine devant le joueur, dans sa rangée à lui (_lane).
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")

const CUBE := "cube"
const TUNNEL := "tunnel"
const STAIRS_UP := "escalier_monte"
const STAIRS_DOWN := "escalier_descend"
const ALL := [CUBE, TUNNEL, STAIRS_UP, STAIRS_DOWN]
# Profondeur d'une marche (sous-cellules) ; et la marche du départ : sa hauteur, sa longueur.
const TREAD := 2
const ONE := Vector2i(1, TREAD)
# Les plus grandes : hauteur et longueur d'une marche, et leur nombre.
const ONE_MOST := 4
const STEPS_MOST := 30
# Le plus large.
const WIDEST := 6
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
# Suivre le regard : normal = -look. Tournée autour de la visée (center), puis décalée. back : la profondeur vient vers soi (« Inverser »).
static func cube(center: Vector3i, normal: Vector3, look: Vector3, size: Vector3i, offset := Vector3i.ZERO, turns := Vector2i.ZERO, back := false) -> Array[Vector3i]:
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
	into = turned(into, ahead, turns) * (-1 if back else 1)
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

# Le joueur tout au bord d'une marche a les pieds au-dessus du vide d'à côté : ramenés sur la colonne qui le porte (0.1.3.11).
static func carried(terrain: RefCounted, feet: Vector3) -> Vector3:
	var at := feet / SmoothTerrain.STEP
	var under := SmoothTerrain.point_of(feet)
	var beside := Vector3i(1 if at.x > under.x else -1, 0, 0)
	var before := Vector3i(0, 0, 1 if at.z > under.z else -1)
	for column: Vector3i in [under, under + beside, under + before, under + beside + before]:
		for y: int in [floori(at.y) + 1, floori(at.y)]:
			if terrain.density(Vector3i(column.x, y, column.z)) > 0.0 and range(1, 3).all(func(up: int) -> bool: return terrain.density(Vector3i(column.x, y + up, column.z)) <= 0.0):
				return feet if column == under else Vector3(column.x * SmoothTerrain.STEP, feet.y, column.z * SmoothTerrain.STEP)
	return feet

# La rangée d'un passage (sa première sous-cellule de côté, sur la grille de sa largeur). 0.1.3.11, demande de l'utilisateur : celle du
# joueur, pour aller droit devant lui : dans un passage, on vise souvent un peu de côté, ou son mur. Tourné vers la droite ou la gauche (un
# tunnel : dès qu'il est tourné) : celle qu'on vise.
static func _lane(feet: Vector3, aimed: Vector3i, across: int, width: int, right: int, stairs_shape: bool) -> int:
	var own := posmod(right, 2) == 0 if stairs_shape else posmod(right, 4) == 0
	return floori((SmoothTerrain.point_of(feet) if own else aimed)[across] / float(width)) * width

# Un passage : tranches de « size.x » × « size.y », sur « size.z » tranches de 50 cm, à partir de la première encore pleine
# (à « reach » tranches au plus devant le joueur) ; vide s'il n'y a rien à creuser devant. offset : comme cube. right : quarts de
# tour vers la droite ; un tunnel part alors de la visée, un escalier toujours des pieds (ses marches se suivent de clic en clic).
static func passage(shape: String, terrain: RefCounted, feet: Vector3, look: Vector3, aimed: Vector3i, size: Vector3i, reach: int, offset := Vector3i.ZERO, right := 0, one := ONE) -> Array[Vector3i]:
	feet = carried(terrain, feet)
	var moved := shift(heading(look), offset)
	var ahead := turned(heading(look), heading(look), Vector2i(right, 0))
	var along := absi(ahead.z) * 2
	var across := 2 - along
	var sense: int = ahead[along]
	var rise: int = {STAIRS_UP: one.x, STAIRS_DOWN: -one.x}.get(shape, 0)
	var from := (SmoothTerrain.point_of(feet) if posmod(right, 4) == 0 or rise != 0 else aimed - ahead) + moved
	var first := _lane(feet, aimed, across, size.x, right, rise != 0) + moved[across]
	var tread := floori(from[along] / float(one.y))
	var level := floor_under(terrain, feet, aimed) + moved.y
	if rise != 0 and moved[along] != 0:
		level = _followed(terrain, along, from[along] - moved[along], from[along], first, level, size, rise * signi(moved[along]) * sense, one.y)
	var result: Array[Vector3i] = []
	for step in range(1, reach + 1):
		var slice: int = from[along] + sense * step
		var turn := floori(slice / float(one.y)) != tread
		tread = floori(slice / float(one.y))
		var points := _slice(along, slice, first, level + (rise if turn else 0), size)
		# L'escalier montant commence au pied de la matière, pas dans le vide devant elle ; il suit d'abord ses marches déjà faites.
		if rise > 0:
			if not _full(terrain, _slice(along, slice, first, level, size)):
				continue
			if turn and not _full(terrain, points):
				level += rise
				continue
		if turn:
			level += rise
		if _full(terrain, points):
			# Un escalier : des marches entières ; celle-ci est peut-être déjà en partie vide : on la compte depuis son début.
			return _carved(along, sense, slice if rise == 0 else _tread_start(slice, sense, one.y), first, level, size, rise, one.y)
	return result

# Les tranches d'un passage, l'une après l'autre : la première marche est à « level », les suivantes changent de « rise ».
static func _carved(along: int, sense: int, slice: int, first: int, level: int, size: Vector3i, rise: int, tread: int) -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	for step in size.z:
		result.append_array(_slice(along, slice + sense * step, first, level + rise * (step / tread), size))
	return result

# Décalé vers l'avant ou l'arrière : à quelle hauteur l'escalier arrive là, en suivant ses marches déjà faites entre les pieds et lui.
static func _followed(terrain: RefCounted, along: int, slice: int, to: int, first: int, level: int, size: Vector3i, climb: int, tread: int) -> int:
	var way := signi(to - slice)
	while slice != to:
		slice += way
		if floori(slice / float(tread)) == floori((slice - way) / float(tread)):
			continue
		if (climb < 0 or _full(terrain, _slice(along, slice, first, level, size))) and not _full(terrain, _slice(along, slice, first, level + climb, size)):
			level += climb
	return level

# La première tranche de la marche où est celle-ci.
static func _tread_start(slice: int, sense: int, tread: int) -> int:
	return floori(slice / float(tread)) * tread + (0 if sense > 0 else tread - 1)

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

# --- 0.1.3.11 (#439) : poser une forme (clic droit) : la même, posée contre ce qu'on vise au lieu d'y être creusée ---
# Rangées du bas vers le haut : une forme posée en plusieurs fois, ou avec trop peu de matière, commence par son pied.

# Vers où part la profondeur : devant soi sur un sol ou sous un plafond, vers soi contre un mur ; à la vue : là où l'on regarde.
# Jamais dans la surface visée. back : l'inverse, vers soi (« Inverser » ; contre un mur, elle y vient déjà).
static func growth(normal: Vector3, look: Vector3, follows: bool, back := false) -> Vector3i:
	var out := axis_of(normal)
	var way := axis_of(look) if follows else (heading(look) if out.y != 0 else out)
	if back:
		way = -way
	return out if way == -out else way

static func axis_of(direction: Vector3) -> Vector3i:
	var axis := direction.abs().max_axis_index()
	var made := Vector3i.ZERO
	made[axis] = 1 if direction[axis] >= 0.0 else -1
	return made

# Une boîte (size : largeur de côté, hauteur vers le haut, profondeur vers « way », growth) : tournée, puis ramenée contre la
# surface visée (center : la sous-cellule vide devant elle), puis décalée. floor_y : la hauteur de son pied (FREE_FLOOR : la visée).
const FREE_FLOOR := -1000000

static func placed(center: Vector3i, normal: Vector3, look: Vector3, size: Vector3i, way: Vector3i, offset := Vector3i.ZERO, turns := Vector2i.ZERO, floor_y := FREE_FLOOR) -> Array[Vector3i]:
	var ahead := heading(look)
	var out := axis_of(normal)
	var up := Vector3i.UP if way.y == 0 else ahead
	var side := Vector3i.ZERO
	for each in 3:
		side[each] = 1 if way[each] == 0 and up[each] == 0 else 0
	var steps := [[turned(up, ahead, turns), size.y], [turned(way, ahead, turns), size.z], [turned(side, ahead, turns), size.x]]
	var from: Vector3i = center - steps[2][0] * ((size.x - 1) / 2)
	# Contre un mur, au milieu de la visée ; sur un sol, posée dessus.
	if out.y == 0 and way.y == 0:
		from -= steps[0][0] * ((size.y - 1) / 2)
	var span := Vector3i.ZERO
	for step: Array in steps:
		span += step[0] * (step[1] - 1)
	var axis := out.abs().max_axis_index()
	from[axis] = center[axis] - (mini(span[axis], 0) if out[axis] > 0 else maxi(span[axis], 0))
	if floor_y != FREE_FLOOR:
		from.y = floor_y - mini(span.y, 0)
	from += shift(ahead, offset)
	# La direction verticale en premier, du bas vers le haut.
	steps.sort_custom(func(a: Array, b: Array) -> bool: return a[0].y != 0 and b[0].y == 0)
	if steps[0][0].y < 0:
		from += steps[0][0] * (steps[0][1] - 1)
		steps[0][0] = -steps[0][0]
	var result: Array[Vector3i] = []
	for high in steps[0][1]:
		for deep in steps[1][1]:
			for wide in steps[2][1]:
				result.append(from + steps[0][0] * high + steps[1][0] * deep + steps[2][0] * wide)
	return result

# Un escalier plein : « steps » marches (one : leur hauteur, leur longueur), à partir de la première tranche libre devant le joueur
# (body : ses sous-cellules, la plus basse et la plus haute), chacune jusqu'au sol (FOOTING plus bas que son pied au plus ; plus
# profond, la gravité décide). Il suit d'abord les marches déjà faites (« reach » au plus) : clic après clic, il continue. Une marche
# après l'autre, du bas vers le haut ; seulement ce qui est vide. offset, right : comme un passage, toujours à partir du joueur.
const FOOTING := 16

static func stairs(shape: String, terrain: RefCounted, feet: Vector3, body: Array[Vector3i], look: Vector3, aimed: Vector3i, width: int, steps: int, reach: int, offset := Vector3i.ZERO, right := 0, one := ONE) -> Array[Vector3i]:
	feet = carried(terrain, feet)
	var moved := shift(heading(look), offset)
	var ahead := turned(heading(look), heading(look), Vector2i(right, 0))
	var along := absi(ahead.z) * 2
	var across := 2 - along
	var sense: int = ahead[along]
	var level := floor_under(terrain, feet, aimed) + moved.y
	var first := _lane(feet, aimed, across, width, right, true) + moved[across]
	# Dès la marche après celle qui le porte : il peut en toucher une autre, déjà faite, qui compte aussi.
	var near := _next_tread(SmoothTerrain.point_of(feet)[along] + sense, sense, one.y)
	var slice := _next_tread(body[1 if sense > 0 else 0][along] + sense + moved[along], sense, one.y)
	var up := shape == STAIRS_UP
	# Décalé : les marches déjà faites entre le joueur et le début de l'escalier se suivent aussi, dans un sens ou dans l'autre.
	while near != slice:
		var further := signi(slice - near) == sense
		if not further:
			near -= sense * one.y
		level += _made(terrain, _tread(along, near, sense, first, level, width, one.y), up == further, one.x)
		if further:
			near += sense * one.y
	for tried in reach:
		var tread := _tread(along, slice, sense, first, level, width, one.y)
		var change := _made(terrain, tread, up, one.x)
		# Descendre : encore le sol plat, avant le bord.
		if change == 0 and (up or not _filled(terrain, tread, 0)):
			return _built(terrain, along, sense, slice, first, level, width, steps, one.x if up else -one.x, one.y)
		level += change
		slice += sense * one.y
	var none: Array[Vector3i] = []
	return none

# Les marches pleines, à partir de cette tranche ; level : le sol d'où elles partent.
static func _built(terrain: RefCounted, along: int, sense: int, slice: int, first: int, level: int, width: int, steps: int, rise: int, tread: int) -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	var foot := level + 1 if rise > 0 else level + 1 + rise * (steps + 1)
	for step in steps:
		var top := level + rise * (step + 1)
		var columns := _tread(along, slice + sense * tread * step, sense, first, foot, width, tread)
		var lowest := columns.map(func(column: Vector3i) -> int: return _footing(terrain, column))
		for y in range(lowest.min(), top + 1):
			for index in columns.size():
				var point := Vector3i(columns[index].x, y, columns[index].z)
				if y >= lowest[index] and terrain.density(point) <= 0.0:
					result.append(point)
	return result

# Les mêmes, même là où c'est déjà plein, et sans chercher le sol plus bas.
static func _whole(along: int, sense: int, slice: int, first: int, level: int, width: int, steps: int, rise: int, tread: int) -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	var foot := level + 1 if rise > 0 else level + 1 + rise * (steps + 1)
	for step in steps:
		for y in range(foot, level + rise * (step + 1) + 1):
			result.append_array(_tread(along, slice + sense * tread * step, sense, first, y, width, tread))
	return result

# 0.1.3.11 (demande de l'utilisateur) : ce qu'un passage ou un escalier aurait pris, à partir des pieds, quand il n'a pas la place : la
# surbrillance le montre en rouge au lieu de disparaître. body : comme stairs, en posant ; size : largeur, hauteur, longueur.
static func wished(shape: String, terrain: RefCounted, feet: Vector3, body: Array[Vector3i], look: Vector3, aimed: Vector3i, size: Vector3i, offset: Vector3i, right: int, one: Vector2i, placing: bool) -> Array[Vector3i]:
	feet = carried(terrain, feet)
	var moved := shift(heading(look), offset)
	var ahead := turned(heading(look), heading(look), Vector2i(right, 0))
	var along := absi(ahead.z) * 2
	var sense: int = ahead[along]
	var rise: int = {STAIRS_UP: one.x, STAIRS_DOWN: -one.x}.get(shape, 0)
	var from: int = body[1 if sense > 0 else 0][along] if placing else (SmoothTerrain.point_of(feet) if posmod(right, 4) == 0 or rise != 0 else aimed - ahead)[along]
	from += moved[along] + sense
	var level := floor_under(terrain, feet, aimed) + moved.y
	var first := _lane(feet, aimed, 2 - along, size.x, right, rise != 0) + moved[2 - along]
	if rise != 0:
		from = _next_tread(from, sense, one.y)
	if placing:
		return _whole(along, sense, from, first, level, size.x, size.z / one.y, rise, one.y)
	return _carved(along, sense, from, first, level + rise, size, rise, one.y)

# La première tranche d'une marche, ici ou un peu plus loin.
static func _next_tread(slice: int, sense: int, tread: int) -> int:
	return slice if slice == _tread_start(slice, sense, tread) else _tread_start(slice, sense, tread) + sense * tread

# La marche déjà faite ici, plus haute ou plus basse que « tread » (ses sous-cellules à la hauteur où l'on est) : de combien elle
# change la hauteur ; 0 : pas de marche. En descendant, un sol moins profond qu'une marche compte pour ce qu'il est.
static func _made(terrain: RefCounted, tread: Array[Vector3i], up: bool, tall: int) -> int:
	if up:
		return tall if _filled(terrain, tread, tall) else 0
	for down in tall + 1:
		if _filled(terrain, tread, -down):
			return -down
	return 0

# Une marche, à cette hauteur : « deep » tranches de « width ».
static func _tread(along: int, slice: int, sense: int, first: int, y: int, width: int, deep: int) -> Array[Vector3i]:
	var points: Array[Vector3i] = []
	for back in deep:
		for wide in width:
			var point := Vector3i(first + wide, y, first + wide)
			point[along] = slice + sense * back
			points.append(point)
	return points

static func _filled(terrain: RefCounted, points: Array[Vector3i], higher: int) -> bool:
	return points.all(func(point: Vector3i) -> bool: return terrain.density(point + Vector3i.UP * higher) > 0.0)

# Le bas de cette colonne : le premier plein dessous, à FOOTING au plus ; sinon, son pied.
static func _footing(terrain: RefCounted, foot: Vector3i) -> int:
	for down in range(1, FOOTING + 1):
		if terrain.density(foot + Vector3i.DOWN * down) > 0.0:
			return foot.y - down + 1
	return foot.y

# --- 0.1.3.11 (#504) : un escalier montré à la souris, d'un bout à l'autre ---

# D'une sous-cellule à l'autre : {"sens": vers où il va (à plat), "largeur", "marches", "marche": sa hauteur et sa longueur, "debut" :
# où il commence}. Un escalier montant part du bout le plus bas, un descendant du plus haut ; à la même hauteur : du premier.
# now : [largeur, nombre, marche, sens] réglés : ce que le geste ne montre pas les garde (sur un sol : pas de hauteur ; sur un mur : pas de
# largeur). La marche vient de la pente entre les deux bouts : la plus proche de celle qui est réglée, 1 à ONE_MOST.
static func steps_between(shape: String, one_end: Vector3i, other_end: Vector3i, now: Array, placing: bool, widths: Array) -> Dictionary:
	var up := shape == STAIRS_UP
	var swapped := other_end.y != one_end.y and (other_end.y > one_end.y) != up
	var from := other_end if swapped else one_end
	var span := (one_end if swapped else other_end) - from
	var made := {"sens": now[3], "largeur": now[0], "marches": now[1], "marche": now[2], "debut": from}
	if span == Vector3i.ZERO:
		return made
	var along := 0 if absi(span.x) > absi(span.z) or span.x != 0 and absi(span.x) == absi(span.z) and now[3].x != 0 else 2
	if span[along] == 0:
		along = absi(now[3].z) * 2
	else:
		made.sens = Vector3i.ZERO
		made.sens[along] = signi(span[along])
	var across := 2 - along
	if span[across] != 0:
		made.largeur = clampi(absi(span[across]) + 1, widths[0], widths[1])
	# Le milieu de la largeur montrée ; et ce que font toutes les marches : leur longueur, leur hauteur (0 : pas montrée).
	made.debut[across] = from[across] + floori(span[across] / 2.0)
	var long := absi(span[along]) + 1 if span[along] != 0 else 0
	var tall := absi(span.y) + (1 if up else (-1 if placing else 0)) if span.y != 0 else 0
	var best := INF
	for high in range(1, ONE_MOST + 1):
		for deep in range(1, ONE_MOST + 1):
			for steps in range(1, STEPS_MOST + 1):
				var wrong := (absi(steps * deep - long) if long > 0 else 0) + (absi(steps * high - tall) if tall > 0 else 0)
				# Une sous-cellule de trop ou de moins ne change pas la marche, seulement leur nombre.
				var cost: float = wrong + absi(high - now[2].x) * 1.5 + absi(deep - now[2].y) * 1.4
				if cost < best:
					best = cost
					made.marches = steps
					made.marche = Vector2i(high, deep)
	return made

# Ses sous-cellules, creusées ou posées, sur la même grille que les gestes suivants : ils le continuent. made.libre (sans « Aux pieds ») :
# exactement là où l'on vise, au milieu de sa largeur. whole : en posant, même ce qui est déjà plein (pour le montrer quand rien ne va).
static func steps_cells(shape: String, terrain: RefCounted, made: Dictionary, high: int, placing: bool, whole := false) -> Array[Vector3i]:
	var along := absi(made.sens.z) * 2
	var across := 2 - along
	var sense: int = made.sens[along]
	var one: Vector2i = made.marche
	var width: int = made.largeur
	var rise := one.x if shape == STAIRS_UP else -one.x
	var free: bool = made.get("libre", false)
	var first: int = made.debut[across] - (width - 1) / 2 if free else floori(made.debut[across] / float(width)) * width
	var slice: int = made.debut[along] if free else _tread_start(made.debut[along], sense, one.y)
	# Le sol d'où il part : sous la première sous-cellule, ou elle-même (la descente creusée dans le sol).
	var level: int = made.debut.y - (1 if placing or rise > 0 else 0)
	if placing and whole:
		return _whole(along, sense, slice, first, level, width, made.marches, rise, one.y)
	if placing:
		return _built(terrain, along, sense, slice, first, level, width, made.marches, rise, one.y)
	return _carved(along, sense, slice, first, level + rise, Vector3i(width, high, made.marches * one.y), rise, one.y)
