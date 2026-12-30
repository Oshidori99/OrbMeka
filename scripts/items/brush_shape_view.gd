extends Control
# 0.1.2.6 (#370) : le petit dessin de la forme, dans le panneau du pinceau (brush_menu.gd) : les vraies sous-cellules que prend
# le geste (gesture_shapes.gd), vues un peu de côté, avec le personnage à la même échelle et, pour un passage, la suite en
# transparent. Un cube ou un pavé se montre tourné et décalé, avec un viseur sur le bloc visé, et la ligne du regard s'il la suit.
# 0.1.3.11 (#439) : pour le clic droit (placing), la forme posée : sur un sol plat ; un escalier descendant, au bord d'un trou.
# Un escalier tourné ou décalé (#504) : le personnage est là d'où il part, à la vraie distance.
# Les faces en un seul dessin de triangles, refait seulement quand quelque chose change.
const Shapes = preload("res://scripts/terrain/gesture_shapes.gd")
# Dessus, devant, droite.
const CLAY := [Color("#f7b98d"), Color("#dc8b58"), Color("#b4683c")]
const RED := [Color("#ff8f86"), Color("#e0453f"), Color("#a92b2b")]
const GHOST := [0.2, 0.12, 0.07]
const PERSON := Color("#a9b8ff")
const INK := Color("#2a1f3a")
# Les couleurs des flèches des images pinceau_largeur, pinceau_hauteur, pinceau_profondeur.
const AXES := [Color("#38b6cc"), Color("#55bf4f"), Color("#ffd23f")]
# Le personnage : 1,80 m, en sous-cellules de 50 cm ; la suite d'un passage : montrée jusqu'à cette longueur.
const TALL := 3.6
const FOLLOWED := 8
# Un décalage plus grand est dessiné à cette distance (sous-cellules) : la forme reste visible, le nombre exact est à côté.
const FAR_OFF := 8

var shape := Shapes.CUBE
var dims := Vector3i.ZERO
var too_big := false
# À régler avant show_shape : le clic droit ; la hauteur et la longueur d'une marche.
var placing := false
var one := Shapes.ONE
# « Inverser » : un cube ou un pavé vient vers soi.
var back := false
var _shown_with := []
var cells: Array[Vector3i] = []
var ghosts: Array[Vector3i] = []
# La suite en transparent : claire, ou foncée sur un thème clair.
var ghost_color := Color.WHITE
var redraws := 0
var _asked := Vector3i.ZERO
# Sa place : quarts de tour (vers la droite, vers le haut), décalage (droite, haut, avant), et si elle suit le regard.
var _turns := Vector2i.ZERO
var _offset := Vector3i.ZERO
var _looks := false
# La même forme sans être tournée ni décalée : le personnage est à côté.
var _low := Vector3.ZERO
var _high := Vector3.ONE
# L'œil : à droite et au-dessus de la forme, tourné vers elle.
var _eye := Basis.from_euler(Vector3(-0.42, 0.62, 0.0)).inverse()
var _middle := Vector3.ZERO
var _far := 10.0
var _zoom := 1.0
var _shift := Vector2.ZERO

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

# Un sol plat, et la matière pleine devant le joueur (et là où va l'escalier) : de quoi demander ses sous-cellules à un passage.
class Ground extends RefCounted:
	var ahead := Vector3i.FORWARD
	func density(point: Vector3i) -> float:
		return 1.0 if point.z < 0 or point.y < 0 or point.x * ahead.x + point.z * ahead.z > 0 else -1.0

# De quoi poser un escalier : un sol plat ; pour descendre, il s'arrête devant le joueur.
class Floor extends RefCounted:
	var edge := false
	var ahead := Vector3i.FORWARD
	func density(point: Vector3i) -> float:
		return 1.0 if point.y < 0 and not (edge and point.x * ahead.x + point.z * ahead.z > 0) else -1.0

# asked : la taille réglée, si le geste (size_shown) n'en prend qu'une partie : le reste en transparent.
func show_shape(shape_id: String, size_shown: Vector3i, red: bool, asked := size_shown, turns := Vector2i.ZERO, offset := Vector3i.ZERO, looks := false) -> void:
	if [shape_id, size_shown, red, asked, turns, offset, looks] == [shape, dims, too_big, _asked, _turns, _offset, _looks] and _shown_with == [placing, one, back]:
		return
	shape = shape_id
	dims = size_shown
	too_big = red
	_asked = asked
	_turns = turns
	_offset = offset
	_looks = looks
	_shown_with = [placing, one, back]
	ghosts = []
	cells = _cells(dims, Vector3i.ZERO, Vector2i.ZERO, false)
	_low = _corner(cells, false)
	_high = _corner(cells, true) + Vector3.ONE
	if is_placed():
		cells = _cells(dims, offset.clampi(-FAR_OFF, FAR_OFF), turns, back)
	# La suite d'un escalier : des marches entières, ni trop loin ni trop haut.
	var followed := FOLLOWED if not is_stairs() else one.y * maxi(FOLLOWED / maxi(one.x, one.y), 1)
	var more := Vector3i(dims.x, dims.y, maxi(asked.z, followed)) if Shapes.is_passage(shape) and not placing else asked
	if more != dims:
		var taken := {}
		for cell in cells:
			taken[cell] = true
		ghosts = _cells(more, offset.clampi(-FAR_OFF, FAR_OFF), turns, back).filter(func(cell: Vector3i) -> bool: return not taken.has(cell))
	queue_redraw()

func is_stairs() -> bool:
	return shape in [Shapes.STAIRS_UP, Shapes.STAIRS_DOWN]

func is_placed() -> bool:
	return _turns != Vector2i.ZERO or _offset != Vector3i.ZERO or _looks or back

# Comme dans la partie (world_terrain.gd, _shape_cells), devant un mur.
func _cells(size_of: Vector3i, offset: Vector3i, turns: Vector2i, comes_back: bool) -> Array[Vector3i]:
	if placing and Shapes.is_passage(shape):
		var there := Floor.new()
		there.edge = shape == Shapes.STAIRS_DOWN
		there.ahead = Shapes.turned(Vector3i.FORWARD, Vector3i.FORWARD, turns)
		return Shapes.stairs(shape, there, Vector3(0.1, 0.1, 0.1), [Vector3i.ZERO, Vector3i.ZERO], Vector3.FORWARD, Vector3i.FORWARD, size_of.x, size_of.z / one.y, 2, offset, turns.x, one)
	if placing:
		return Shapes.placed(Vector3i.ZERO, Vector3.UP, Vector3.FORWARD, size_of, Vector3i.BACK if comes_back else Vector3i.FORWARD, offset, turns)
	if Shapes.is_passage(shape):
		if comes_back:
			turns.x += 2
		var wall := Ground.new()
		wall.ahead = Shapes.turned(Vector3i.FORWARD, Vector3i.FORWARD, turns)
		return Shapes.passage(shape, wall, Vector3(0.1, 0.1, 0.1), Vector3.FORWARD, Vector3i.FORWARD, size_of, FAR_OFF + 2, offset, turns.x, one)
	return Shapes.cube(Vector3i.ZERO, Vector3.BACK, Vector3.FORWARD, size_of, offset, turns, comes_back)

static func _corner(which: Array[Vector3i], high: bool) -> Vector3:
	var found := which[0]
	for cell in which:
		found = found.max(cell) if high else found.min(cell)
	return Vector3(found)

func _on_screen(point: Vector3) -> Vector2:
	var seen := _eye * (point - _middle)
	return Vector2(seen.x, -seen.y) * _far / (_far - seen.z) * _zoom + _shift

func _draw() -> void:
	if cells.is_empty():
		return
	redraws += 1
	var low := _corner(cells, false)
	var high := _corner(cells, true) + Vector3.ONE
	# Les pieds : au sol, à gauche de la forme (un peu en avant s'il y a un viseur à voir) ; un escalier part d'eux.
	var feet := Vector3(_low.x - 1.6, 0.0 if Shapes.is_passage(shape) else _low.y, _high.z + (1.0 if is_placed() else -0.5))
	var from_feet := is_stairs() and is_placed()
	if from_feet:
		feet = Vector3(0.5, 0.0, 0.5)
	var low_all := low.min(feet - Vector3(0.7, 0.0, 0.7))
	var high_all := high.max(feet + Vector3(0.7, TALL, 0.7))
	# Le milieu de la face visée.
	var aimed := Vector3(0.5, 0.5, 0.0 if Shapes.is_passage(shape) else 1.0)
	if is_placed() and not from_feet:
		low_all = low_all.min(aimed - Vector3(0.5, 0.5, 0.0))
		high_all = high_all.max(aimed + Vector3(0.5, 0.5, 0.0))
	for cell in ghosts:
		low_all = low_all.min(Vector3(cell))
		high_all = high_all.max(Vector3(cell) + Vector3.ONE)
	_middle = (low_all + high_all) * 0.5
	_far = (high_all - low_all).length() * 1.7
	# Au plus grand dans sa place.
	_zoom = 1.0
	_shift = Vector2.ZERO
	var box := Rect2()
	for corner in 8:
		var at := _on_screen(Vector3(high_all.x if corner & 1 else low_all.x, high_all.y if corner & 2 else low_all.y, high_all.z if corner & 4 else low_all.z))
		box = Rect2(at, Vector2.ZERO) if corner == 0 else box.expand(at)
	_zoom = minf((size.x - 4.0) / box.size.x, (size.y - 4.0) / box.size.y)
	_shift = size * 0.5 - box.get_center() * _zoom
	# L'escalier passe devant lui quand il va vers l'œil.
	var behind := from_feet and posmod(_turns.x, 4) == 2
	if behind:
		_draw_person(feet)
	_draw_cells(ghosts, GHOST.map(func(share: float) -> Color: return Color(ghost_color, share)), Color(ghost_color, 0.13))
	_draw_cells(cells, RED if too_big else CLAY, Color(0.16, 0.06, 0.05, 0.55))
	_draw_axes(low, high)
	if is_placed() and not from_feet:
		_draw_aim(aimed, feet + Vector3(0.0, TALL * 0.87, 0.0))
	if not behind:
		_draw_person(feet)

# Le bloc visé : son contour et une croix ; et le regard, en pointillé.
func _draw_aim(aimed: Vector3, eyes: Vector3) -> void:
	var middle := _on_screen(aimed)
	var wide := maxf(size.y * 0.016, 1.5)
	var arm := maxf(size.y * 0.035, 4.0)
	if _looks:
		draw_dashed_line(_on_screen(eyes), middle, AXES[2], wide, wide * 3.0, true, true)
	var frame: PackedVector2Array = []
	for corner: Vector3 in [Vector3(-0.5, -0.5, 0), Vector3(0.5, -0.5, 0), Vector3(0.5, 0.5, 0), Vector3(-0.5, 0.5, 0), Vector3(-0.5, -0.5, 0)]:
		frame.append(_on_screen(aimed + corner))
	for part: Array in [[INK, wide + 2.0], [Color.WHITE, wide]]:
		draw_polyline(frame, part[0], part[1], true)
		draw_line(middle - Vector2(arm, 0), middle + Vector2(arm, 0), part[0], part[1], true)
		draw_line(middle - Vector2(0, arm), middle + Vector2(0, arm), part[0], part[1], true)

# Du fond vers l'avant, l'ordre de la grille suffit : l'œil est du côté des grands x, y et z.
func _draw_cells(which: Array[Vector3i], colors: Array, edge: Color) -> void:
	if which.is_empty():
		return
	var full := {}
	for cell in which:
		full[cell] = true
	var sorted := which.duplicate()
	sorted.sort()
	var points := PackedVector2Array()
	var tints := PackedColorArray()
	var indices := PackedInt32Array()
	var edges := PackedVector2Array()
	var lined := _zoom > 5.0
	for cell: Vector3i in sorted:
		for face in 3:
			if full.has(cell + [Vector3i.UP, Vector3i.BACK, Vector3i.RIGHT][face]):
				continue
			var start: Vector3 = Vector3(cell) + [Vector3.UP, Vector3.BACK, Vector3.RIGHT][face]
			var one: Vector3 = [Vector3.RIGHT, Vector3.RIGHT, Vector3.UP][face]
			var two: Vector3 = [Vector3.BACK, Vector3.UP, Vector3.BACK][face]
			var first := points.size()
			for corner: Vector3 in [start, start + one, start + one + two, start + two]:
				points.append(_on_screen(corner))
				tints.append(colors[face])
			indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
			if lined:
				for index in 4:
					edges.append(points[first + index])
					edges.append(points[first + (index + 1) % 4])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, points, tints)
	if lined:
		draw_multiline(edges, edge, 1.0, true)

# Largeur, hauteur, profondeur : un bord de la même couleur que la flèche de leur image.
func _draw_axes(low: Vector3, high: Vector3) -> void:
	if not is_stairs():
		# Une boîte, peut-être tournée : ses trois bords du côté de l'œil, chacun de la couleur de la dimension qui s'y trouve.
		var near := Vector3(high.x, low.y, high.z)
		for dimension in 3:
			var along := Vector3i.ZERO
			along[dimension] = 1
			var axis := Shapes.turned(along, Vector3i.FORWARD, _turns).abs().max_axis_index()
			var end := near
			end[axis] = high.y if axis == Vector3.AXIS_Y else low[axis]
			draw_line(_on_screen(near), _on_screen(end), AXES[dimension], maxf(size.y * 0.024, 2.0), true)
		return
	# Un escalier : le bord du coin le plus proche de l'œil, à la hauteur de la marche qui s'y trouve ; de là, la largeur, la longueur
	# (qui monte ou descend jusqu'à l'autre bout) et, creusé, la hauteur du passage. Plein : les bords du pied, ou du dessus.
	var down := shape == Shapes.STAIRS_DOWN
	var start := (high.y if down else low.y) if placing else (high.y - dims.y if down else low.y)
	var end := (low.y + one.x if down else low.y) if placing else (low.y if down else high.y - dims.y)
	var ahead := Shapes.turned(Vector3i.FORWARD, Vector3i.FORWARD, _turns)
	var along := absi(ahead.z) * 2
	var first_near: bool = ahead[along] < 0
	var corner := Vector3(high.x, start if first_near else end, high.z)
	var side := corner
	side[2 - along] = low[2 - along]
	var far := corner
	far[along] = low[along]
	far.y = end if first_near else start
	var wide := maxf(size.y * 0.024, 2.0)
	draw_line(_on_screen(side), _on_screen(corner), AXES[0], wide, true)
	draw_line(_on_screen(corner), _on_screen(far), AXES[2], wide, true)
	if not placing:
		draw_line(_on_screen(corner), _on_screen(corner + Vector3.UP * dims.y), AXES[1], wide, true)

func _draw_person(feet: Vector3) -> void:
	var ground: PackedVector2Array = []
	for corner: Vector3 in [Vector3(-0.7, 0, -0.7), Vector3(0.7, 0, -0.7), Vector3(0.7, 0, 0.7), Vector3(-0.7, 0, 0.7)]:
		ground.append(_on_screen(feet + corner))
	draw_colored_polygon(ground, Color("#6fae5a"))
	var under := _on_screen(feet)
	var top := _on_screen(feet + Vector3.UP * TALL)
	var tall := under.y - top.y
	var middle := (under.x + top.x) * 0.5
	for grown: float in [tall * 0.02 + 0.6, 0.0]:
		var box := StyleBoxFlat.new()
		box.bg_color = INK if grown > 0.0 else PERSON
		box.set_corner_radius_all(roundi(tall * 0.04))
		for part: Rect2 in [Rect2(-0.115, 0.52, 0.1, 0.48), Rect2(0.015, 0.52, 0.1, 0.48), Rect2(-0.14, 0.26, 0.28, 0.34)]:
			draw_style_box(box, Rect2(Vector2(middle, top.y) + part.position * tall, part.size * tall).grow(grown))
		draw_circle(Vector2(middle, top.y + tall * 0.13), tall * 0.12 + grown, box.bg_color, true, -1.0, true)
