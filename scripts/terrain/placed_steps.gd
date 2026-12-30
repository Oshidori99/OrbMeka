extends RefCounted
# 0.1.3.11 (#504, signalé par l'utilisateur) : enlever un escalier posé, au clic gauche, avec une forme d'escalier.
# Un passage (gesture_shapes.gd) creuse au-dessus des marches : posées dehors, il n'y a là que de l'air, et rien ne partait. Ici, ce sont
# les marches elles-mêmes : on en vise une, et son escalier part, vu d'en bas, d'en haut ou de côté, quelles que soient la marche et la
# largeur réglées.
# - posé : sa matière est connue (terrain.materials) ; le sol d'origine n'en a pas, il ne part jamais ;
# - un escalier se reconnaît à son profil : des marches de la même longueur, chacune plus haute que la précédente d'autant ; une ou deux
#   marches entamées à la suite ne l'arrêtent pas ;
# - ce qu'il touche reste : le sol, la terrasse ou le mur posés où il s'appuie, qu'il longe ou qu'il rejoint, un palier ;
# - taillé dans une masse posée (la même matière, plus haute, des deux côtés) : c'est un passage, il continue de se creuser.
# Seulement des calculs (aucun nœud), sans rien retenir d'un geste à l'autre.
const Shapes = preload("res://scripts/terrain/gesture_shapes.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")

# Jusqu'où on regarde (sous-cellules) : le long de l'escalier et sur ses côtés ; ses marches entamées à la suite ; sous son pied.
const SEEN := 12
const HOLES := 2
const DEEP := 64
const NOWHERE := -1000000

# cells : ce qui part (« steps » marches au plus, celle qu'on vise comprise, sur « width » de large au plus), la marche la plus proche du
# joueur d'abord, celle qui le porte en dernier ; chacune de haut en bas. walled : des marches taillées dans une masse. Vide : pas de
# marche posée ici. tread : la longueur de marche réglée (seulement pour une marche seule).
static func taken(terrain: RefCounted, feet: Vector3, look: Vector3, aimed: Vector3i, width: int, steps: int, tread: int) -> Dictionary:
	feet = Shapes.carried(terrain, feet)
	var stairs := _recognized(terrain, feet, look, aimed, width, tread)
	var made := {"cells": [], "walled": stairs.get("walled", false)}
	if not stairs.is_empty() and not made.walled:
		made.cells = _cells(terrain, stairs, _order(terrain, stairs, feet, Shapes.heading(look), steps))
	return made

# Montré à la souris, d'une marche à l'autre : {"cells", "marches", "marche": leur hauteur et leur longueur, "largeur"} ; vide : pas de
# marche posée au premier bout.
static func between(terrain: RefCounted, feet: Vector3, look: Vector3, from: Vector3i, to: Vector3i, width: int, tread: int) -> Dictionary:
	var stairs := _recognized(terrain, feet, look, from, width, tread)
	if stairs.is_empty() or stairs.walled:
		return {}
	var last := clampi(_step_at(stairs, to[stairs.along]), maxi(stairs.low, stairs.aimed - Shapes.STEPS_MOST + 1), mini(stairs.high, stairs.aimed + Shapes.STEPS_MOST - 1))
	var way := 1 if last >= stairs.aimed else -1
	return {"cells": _cells(terrain, stairs, range(stairs.aimed, last + way, way)), "marches": absi(last - stairs.aimed) + 1,
		"marche": Vector2i(maxi(absi(stairs.climb), 1), stairs.long), "largeur": stairs.to - stairs.from + 1}

# --- « Inverser » (0.1.3.11, demande de l'utilisateur) : sans le reconnaître ---
# Le secours, si la visée se trompe : les marches réglées dans le pinceau (steps, one), à partir des pieds, dans la rangée du joueur, ou
# celle qu'on vise. up : elles montent devant lui (il est en bas), sinon elles descendent (il est en haut) ; rien par là : l'autre sens.
# Toujours seulement du posé, et jamais le sol où l'escalier a son pied (_cells). offset, right : comme gesture_shapes.gd, stairs.
static func forced(terrain: RefCounted, feet: Vector3, look: Vector3, aimed: Vector3i, width: int, steps: int, one: Vector2i, up: bool, reach: int, offset := Vector3i.ZERO, right := 0) -> Array:
	feet = Shapes.carried(terrain, feet)
	var heading := Shapes.heading(look)
	var ahead := Shapes.turned(heading, heading, Vector2i(right, 0))
	var along := absi(ahead.z) * 2
	var from := SmoothTerrain.point_of(feet)
	from.y = Shapes.floor_under(terrain, feet, aimed)
	from += Shapes.shift(heading, offset)
	for row: int in [from[2 - along], aimed[2 - along]]:
		from[2 - along] = row
		for climbs: bool in [up, not up]:
			var first := _first_step(terrain, from, ahead, climbs, reach)
			if first.y != NOWHERE:
				var cells := _run(terrain, first, ahead, climbs, width, steps, one)
				if not cells.is_empty():
					return cells
	return []

# Sans « Aux pieds » : à partir de la marche posée qu'on vise, vers là où l'on regarde (ahead) ; du côté où il en part le plus, up d'abord.
static func forced_at(terrain: RefCounted, aimed: Vector3i, ahead: Vector3i, width: int, steps: int, one: Vector2i, up: bool) -> Array:
	var first := aimed if terrain.materials.has(aimed) else aimed + Vector3i.UP
	first.y = _top(terrain, first, 0)
	if first.y == NOWHERE or not terrain.materials.has(first):
		return []
	# Le début de cette marche.
	for back in one.y - 1:
		if not _is_top(terrain, first - ahead):
			break
		first -= ahead
	var best := []
	for climbs: bool in [up, not up]:
		var cells := _run(terrain, first, ahead, climbs, width, steps, one, false)
		if cells.size() > best.size():
			best = cells
	return best

# Les mêmes, montrées à la souris d'un bout à l'autre (made : gesture_shapes.gd, steps_between, pour un escalier montant).
static func shown(terrain: RefCounted, made: Dictionary) -> Array:
	var along := absi(made.sens.z) * 2
	var first: Vector3i = made.debut
	first[along] = Shapes._tread_start(first[along], made.sens[along], made.marche.y)
	first.y = _top(terrain, first, Shapes.ONE_MOST)
	return _run(terrain, first, made.sens, true, made.largeur, made.marches, made.marche)

# La première marche posée devant ces pieds, plus haute (climbs) ou plus basse qu'eux ; y : son dessus, ou NOWHERE.
static func _first_step(terrain: RefCounted, from: Vector3i, ahead: Vector3i, climbs: bool, reach: int) -> Vector3i:
	for far in range(1, reach + 1):
		var here := from + ahead * far
		here.y = _top(terrain, here, Shapes.FOOTING)
		if here.y == from.y or not terrain.materials.has(here):
			continue
		if (here.y > from.y) != climbs or here.y > from.y + Shapes.ONE_MOST:
			break
		return here
	return Vector3i(0, NOWHERE, 0)

static func _run(terrain: RefCounted, first: Vector3i, ahead: Vector3i, climbs: bool, width: int, steps: int, one: Vector2i, with_own := true) -> Array:
	if not terrain.materials.has(first):
		return []
	var along := absi(ahead.z) * 2
	var sense: int = ahead[along]
	var row: int = first[2 - along]
	var stairs := {"along": along, "start": first[along] - (0 if sense > 0 else one.y - 1), "top": first.y, "long": one.y, "climb": one.x * sense * (1 if climbs else -1),
		"low": 0, "high": 0, "more": Vector2i.ZERO, "aimed": 0}
	_set_width(terrain, stairs, row, width)
	# La dernière qui est là : son pied dit où est le sol.
	var side := "high" if sense > 0 else "low"
	for step in range(1, steps):
		var state := _state(terrain, stairs, step * sense)
		if state == 0:
			break
		if state == 2:
			stairs[side] = step * sense
	_set_width(terrain, stairs, row, width)
	# Le sol posé où il finit n'est pas une marche de plus.
	_end(terrain, stairs, sense)
	var order := range(0, stairs[side] + sense, sense)
	# D'en haut, au bout : la marche qui le porte aussi, en dernier ; si rien ne continue derrière elle (une terrasse, une marche plus haute).
	var behind := _spot(stairs, -sense, -1 if sense > 0 else one.y, row)
	if with_own and not climbs and _is_top(terrain, _spot(stairs, -sense, 0 if sense < 0 else one.y - 1, row)) and not _is_full(terrain, behind):
		order.append(-sense)
		stairs["low" if sense > 0 else "high"] = -sense
	return _cells(terrain, stairs, order.slice(0, steps))

# --- Le reconnaître ---

# L'escalier (_stairs) ou la marche seule (_alone) qu'on vise, et s'il est taillé dans une masse (walled) ; vide : rien de posé.
static func _recognized(terrain: RefCounted, feet: Vector3, look: Vector3, aimed: Vector3i, width: int, tread: int) -> Dictionary:
	# Au ras du sol, la visée tombe parfois juste sous la marche.
	var seen := aimed if terrain.materials.has(aimed) else aimed + Vector3i.UP
	if not terrain.materials.has(seen):
		return {}
	seen.y = _top(terrain, seen, 0)
	if not terrain.materials.has(seen):
		return {}
	var ways := [0, 2] if Shapes.heading(look).x != 0 else [2, 0]
	var made := {}
	# Vu de côté, il va dans l'autre sens que le regard : le plus long des deux.
	for along: int in ways:
		var found := _stairs(terrain, seen, along, SmoothTerrain.point_of(feet), width)
		if not found.is_empty() and (made.is_empty() or found.high - found.low > made.high - made.low):
			made = found
	if made.is_empty():
		# Une marche seule ne dit pas son sens : celui où il en part le plus.
		var most := 0
		for along: int in ways:
			var found := _alone(terrain, seen, along, width, tread)
			if not found.is_empty() and found.long * (found.to - found.from + 1) > most:
				most = found.long * (found.to - found.from + 1)
				made = found
	if not made.is_empty():
		made.walled = _walled(terrain, made)
	return made

# Plein ; ce qui est posé l'est toujours, et se sait dix fois plus vite que le sol de la graine.
static func _is_full(terrain: RefCounted, point: Vector3i) -> bool:
	return terrain.materials.has(point) or terrain.density(point) > 0.0

# Le dessus de cette colonne, à partir de cette hauteur : plus haut si c'est plein, sinon plus bas (« down » au plus) ; ou NOWHERE.
static func _top(terrain: RefCounted, at: Vector3i, down: int) -> int:
	if _is_full(terrain, at):
		while _is_full(terrain, at + Vector3i.UP):
			at.y += 1
		return at.y
	for lower in range(1, down + 1):
		if _is_full(terrain, at + Vector3i.DOWN * lower):
			return at.y - lower
	return NOWHERE

# Le dessus d'une marche : posé, avec de l'air au-dessus.
static func _is_top(terrain: RefCounted, point: Vector3i) -> bool:
	return terrain.materials.has(point) and not _is_full(terrain, point + Vector3i.UP)

# L'escalier qui passe par cette marche, le long de cet axe : along ; start, top : la première tranche et le dessus de sa marche 0 ; long :
# la longueur d'une marche ; climb : de combien monte la suivante (vers les grandes tranches ; négatif : elle descend) ; low, high : ses
# marches ; more : de combien la première et la dernière sont plus longues ; aimed : celle qu'on vise ; from, to : les rangées qui
# partent ; edges : sa largeur entière. Vide : pas d'escalier.
static func _stairs(terrain: RefCounted, seen: Vector3i, along: int, stand: Vector3i, width: int) -> Dictionary:
	# Le dessus de chaque tranche, de proche en proche ; puis les marches : [dessus, première tranche, longueur].
	var tops := {seen[along]: seen.y}
	for way: int in [-1, 1]:
		var here := seen
		for far in SEEN:
			here[along] += way
			here.y = _top(terrain, here, Shapes.ONE_MOST)
			if not terrain.materials.has(here):
				break
			tops[here[along]] = here.y
	var slices := tops.keys()
	slices.sort()
	var runs := []
	var at := 0
	for slice: int in slices:
		if runs.is_empty() or runs[-1][0] != tops[slice]:
			runs.append([tops[slice], slice, 0])
		runs[-1][2] += 1
		if slice == seen[along]:
			at = runs.size() - 1
	# Deux marches de suite de la même longueur le donnent : celle qu'on vise et sa voisine, du côté du joueur d'abord ; ou les suivantes, si
	# elle est entamée.
	for pair: int in ([at, at - 1, at + 1, at - 2] if stand[along] > seen[along] else [at - 1, at, at - 2, at + 1]):
		if pair < 0 or pair + 1 >= runs.size():
			continue
		var one: Array = runs[pair]
		var next: Array = runs[pair + 1]
		if one[2] != next[2] or one[2] > Shapes.ONE_MOST or absi(next[0] - one[0]) > Shapes.ONE_MOST:
			continue
		var made := {"along": along, "start": one[1], "top": one[0], "long": one[2], "climb": next[0] - one[0], "low": 0, "high": 1, "more": Vector2i.ZERO}
		_set_width(terrain, made, seen[2 - along], width, true)
		made.low = _last(terrain, made, 0, -1)
		made.high = _last(terrain, made, 1, 1)
		_set_width(terrain, made, seen[2 - along], width)
		if _is_wide(terrain, made, seen):
			continue
		_end(terrain, made, -1)
		_end(terrain, made, 1)
		made.aimed = _step_at(made, seen[along])
		# Deux marches seulement : la plus basse a son pied devant elle (les créneaux d'un mur ne sont pas un escalier).
		if made.aimed >= made.low and made.aimed <= made.high and (made.high - made.low > 1 or made.high - made.low == 1 and _has_foot(terrain, made)):
			return made
	return {}

# Une marche seule, ou ce qui reste d'un escalier : pas plus grande que la marche réglée, ou un petit bloc (2 m de haut au plus).
static func _alone(terrain: RefCounted, seen: Vector3i, along: int, width: int, tread: int) -> Dictionary:
	var there := _span(terrain, seen, along)
	var made := {"along": along, "start": there.x, "top": seen.y, "long": there.y - there.x + 1, "climb": 0, "low": 0, "high": 0, "more": Vector2i.ZERO, "aimed": 0}
	_set_width(terrain, made, seen[2 - along], width)
	var wide: int = made.edges.y - made.edges.x + 1
	if made.long > Shapes.ONE_MOST or wide > Shapes.WIDEST:
		return {}
	var ground := _floor(terrain, made)
	var tall := 1
	while tall <= Shapes.ONE_MOST and _is_step(terrain, seen + Vector3i.DOWN * tall, ground):
		tall += 1
	if tall > Shapes.ONE_MOST and (made.long > tread or wide > width):
		return {}
	# Un creux entre deux murs, devant et derrière.
	var ends := [_spot(made, 0, -1, seen[2 - along]), _spot(made, 0, made.long, seen[2 - along])]
	return {} if ends.all(func(end: Vector3i) -> bool: return _is_full(terrain, end + Vector3i.UP)) else made

# De là à là, à la même hauteur, le long de cet axe.
static func _span(terrain: RefCounted, point: Vector3i, axis: int) -> Vector2i:
	var found := Vector2i(point[axis], point[axis])
	for way: int in [-1, 1]:
		var here := point
		for far in SEEN:
			here[axis] += way
			if not _is_top(terrain, here):
				break
			found[maxi(way, 0)] = here[axis]
	return found

# Sa largeur, et les rangées qui partent : toutes, ou « width » autour de la visée, sur la même grille que les gestes (gesture_shapes.gd,
# _lane). Une marche peut être entamée, ou toucher une terrasse : la largeur du milieu, de la plus étroite à la plus large ; most : la plus
# large.
static func _set_width(terrain: RefCounted, stairs: Dictionary, row: int, width: int, most := false) -> void:
	var spans := []
	for step: int in range(stairs.low, stairs.high + 1):
		var there := _span(terrain, _spot(stairs, step, 0, row), 2 - stairs.along)
		spans.append([there.y - there.x, there])
	spans.sort()
	stairs.edges = spans[-1 if most else (spans.size() - 1) / 2][1]
	stairs.from = stairs.edges.x
	stairs.to = stairs.edges.y
	if stairs.to - stairs.from >= width:
		var first := floori(row / float(width)) * width
		stairs.from = maxi(stairs.from, first)
		stairs.to = mini(stairs.to, first + width - 1)

# À la hauteur de cette sous-cellule, bien plus large que lui : pas une de ses marches, mais le mur, la terrasse ou le sol qu'il touche. Il
# le traverse : des deux côtés ; d'un seul côté, c'est une marche au ras d'une terrasse qu'il longe, sauf au bout (at_end).
static func _is_wide(terrain: RefCounted, stairs: Dictionary, point: Vector3i, at_end := false) -> bool:
	var there := _span(terrain, point, 2 - stairs.along)
	var both: bool = there.x < stairs.edges.x and there.y > stairs.edges.y
	return (both or at_end) and there.y - there.x >= maxi(Shapes.WIDEST, 2 * (stairs.edges.y - stairs.edges.x + 1))

# Une sous-cellule du dessus de cette marche.
static func _spot(stairs: Dictionary, step: int, back: int, wide: int) -> Vector3i:
	var point := Vector3i(wide, stairs.top + step * stairs.climb, wide)
	point[stairs.along] = stairs.start + step * stairs.long + back
	return point

# La marche où est cette tranche ; les deux du bout peuvent être plus longues que les autres.
static func _step_at(stairs: Dictionary, slice: int) -> int:
	var step := floori((slice - stairs.start) / float(stairs.long))
	if step == stairs.low - 1 and slice >= stairs.start + stairs.low * stairs.long - stairs.more.x:
		return stairs.low
	if step == stairs.high + 1 and slice < stairs.start + step * stairs.long + stairs.more.y:
		return stairs.high
	return step

# Cette marche : 2 : elle est là ; 1 : entamée, ou prise dans le sol ; 0 : le vide, l'escalier est fini.
static func _state(terrain: RefCounted, stairs: Dictionary, step: int) -> int:
	var state := 0
	for back: int in stairs.long:
		for wide: int in range(stairs.from, stairs.to + 1):
			var point := _spot(stairs, step, back, wide)
			if _is_top(terrain, point):
				return 2
			for lower in (Shapes.ONE_MOST + 1 if state == 0 else 0):
				if _is_full(terrain, point + Vector3i.DOWN * lower):
					state = 1
					break
	return state

# Sa dernière marche de ce côté.
static func _last(terrain: RefCounted, stairs: Dictionary, last: int, way: int) -> int:
	var step := last
	var missing := 0
	while missing <= HOLES:
		step += way
		var state := _state(terrain, stairs, step)
		if state == 0:
			break
		missing = 0 if state == 2 else missing + 1
		if state == 2:
			last = step
	return last

# Au bout, une marche bien plus large est déjà ce qu'il rejoint. Après la dernière, la même matière peut continuer à la même hauteur :
# jusqu'à la terrasse, ou une marche plus longue que les autres (deux fois au plus) ; au-delà, c'est un palier aussi étroit que lui, et cette
# marche en fait partie.
static func _end(terrain: RefCounted, stairs: Dictionary, way: int) -> void:
	var side := "high" if way > 0 else "low"
	while stairs.low < stairs.high and range(stairs.long).all(func(back: int) -> bool: return _is_wide(terrain, stairs, _spot(stairs, stairs[side], back, stairs.from), true)):
		stairs[side] -= way
	var more := 0
	for wide: int in range(stairs.from, stairs.to + 1):
		var edge := _spot(stairs, stairs[side], stairs.long - 1 if way > 0 else 0, wide)
		var same := _same(terrain, edge, stairs.along, way, stairs.long + 1)
		for far in same:
			edge[stairs.along] += way
			if _is_wide(terrain, stairs, edge, true):
				same = far
				break
		more = maxi(more, same)
	if more > stairs.long:
		stairs[side] -= way
	else:
		stairs.more[maxi(way, 0)] = more

# Combien de sous-cellules, après ce dessus de marche, sont à la même hauteur et de la même matière (« most » au plus).
static func _same(terrain: RefCounted, edge: Vector3i, axis: int, way: int, most: int) -> int:
	if not _is_top(terrain, edge):
		return 0
	var here := edge
	for far in most:
		here[axis] += way
		if not _is_top(terrain, here) or terrain.materials[here] != terrain.materials[edge]:
			return far
	return most

# Devant la marche la plus basse, juste après elle : la même hauteur que son dessus.
static func _before_foot(stairs: Dictionary, wide: int) -> Vector3i:
	return _spot(stairs, stairs.low, -1 - stairs.more.x, wide) if stairs.climb >= 0 else _spot(stairs, stairs.high, stairs.long + stairs.more.y, wide)

static func _has_foot(terrain: RefCounted, stairs: Dictionary) -> bool:
	return range(stairs.from, stairs.to + 1).any(func(wide: int) -> bool: return not _is_full(terrain, _before_foot(stairs, wide)))

# Taillé dans une masse : au moins la moitié de ses marches ont, des deux côtés, la même matière posée plus haut qu'elles.
static func _walled(terrain: RefCounted, stairs: Dictionary) -> bool:
	var walls := 0
	for step: int in range(stairs.low, stairs.high + 1):
		var kind: int = terrain.materials.get(_spot(stairs, step, 0, stairs.from), -1)
		if [stairs.edges.x - 1, stairs.edges.y + 1].all(func(wide: int) -> bool: return kind >= 0 and terrain.materials.get(_spot(stairs, step, 0, wide) + Vector3i.UP, -1) == kind):
			walls += 1
	return walls * 2 >= stairs.high - stairs.low + 1

# --- Ce qui part ---

# Les sous-cellules de ces marches, dans cet ordre.
static func _cells(terrain: RefCounted, stairs: Dictionary, order: Array) -> Array:
	var cells := []
	var ground := _floor(terrain, stairs)
	for step: int in order:
		_add_step(terrain, stairs, step, ground, cells)
	return cells

# Le sol posé qui passe sous cette tranche d'une marche, comme _floor : le même se voit de ses deux côtés.
static func _under(terrain: RefCounted, stairs: Dictionary, step: int, back: int) -> Array:
	var sides := []
	for wide: int in [stairs.edges.x - 1, stairs.edges.y + 1]:
		var point := _spot(stairs, step, back, wide)
		if not _is_full(terrain, point):
			for lower in range(1, Shapes.FOOTING + 1):
				if terrain.materials.has(point + Vector3i.DOWN * lower):
					sides.append([point.y - lower, terrain.materials[point + Vector3i.DOWN * lower]])
					break
	return sides[0] if sides.size() == 2 and sides[0] == sides[1] else [NOWHERE, -1]

# Le sol posé où il a son pied (plus long que deux marches, ou bien plus large que lui) : [hauteur, matière] ; il reste, même s'il est de
# la même matière. Un sol d'origine, ou un autre escalier plus bas : NOWHERE.
static func _floor(terrain: RefCounted, stairs: Dictionary) -> Array:
	var around: Array[Vector3i] = []
	var alone: bool = stairs.low == stairs.high
	for wide: int in range(stairs.from, stairs.to + 1):
		around.append(_before_foot(stairs, wide))
	if alone:
		# Une marche seule : tout autour d'elle.
		for wide: int in range(stairs.from, stairs.to + 1):
			around.append(_spot(stairs, 0, stairs.long, wide))
		for back: int in stairs.long:
			around.append_array([_spot(stairs, 0, back, stairs.edges.x - 1), _spot(stairs, 0, back, stairs.edges.y + 1)])
	var found := [NOWHERE, -1]
	for point in around:
		if _is_full(terrain, point):
			continue
		point.y = _top(terrain, point, DEEP)
		if point.y > found[0] and terrain.materials.has(point) and (alone or _same(terrain, point, stairs.along, -1 if stairs.climb > 0 else 1, stairs.long * 2) == stairs.long * 2 or _is_wide(terrain, stairs, point)):
			found = [point.y, terrain.materials[point]]
	return found

# Posé, sans être de ce sol.
static func _is_step(terrain: RefCounted, point: Vector3i, ground: Array) -> bool:
	return terrain.materials.has(point) and not (point.y <= ground[0] and terrain.materials[point] == ground[1])

# Les marches qui partent, dans l'ordre : celles qui sont devant le joueur s'il est dessus (la sienne en dernier, et seulement s'il est au
# bout), sinon à partir du bout le plus proche de lui ; toujours celle qu'on vise.
static func _order(terrain: RefCounted, stairs: Dictionary, feet: Vector3, ahead: Vector3i, steps: int) -> Array:
	var stand := SmoothTerrain.point_of(feet)
	var own := _step_at(stairs, stand[stairs.along])
	var order := []
	if own >= stairs.low and own <= stairs.high and stand[2 - stairs.along] >= stairs.edges.x and stand[2 - stairs.along] <= stairs.edges.y and Shapes.floor_under(terrain, feet, stand) == _spot(stairs, own, 0, 0).y:
		var way := signi(stairs.aimed - own)
		if way == 0:
			# Il vise sa propre marche.
			order.append(own)
			way = ahead[stairs.along] if ahead[stairs.along] != 0 else 1
		var last: int = stairs.high if way > 0 else stairs.low
		order.append_array(range(own + way, last + way, way))
		if order[0] != own and own == stairs.low + stairs.high - last:
			order.append(own)
	else:
		var middle: float = stairs.start + (stairs.low + stairs.high + 1) * stairs.long / 2.0
		order = range(stairs.low, stairs.high + 1) if stand[stairs.along] < middle else range(stairs.high, stairs.low - 1, -1)
	return order.slice(maxi(order.find(stairs.aimed) - steps + 1, 0)).slice(0, steps)

# Une marche, de haut en bas : ce qui est posé sous son dessus, d'un seul tenant. Une colonne qui porte autre chose (un mur) reste, et ce
# qu'il touche aussi (_is_wide).
static func _add_step(terrain: RefCounted, stairs: Dictionary, step: int, ground: Array, cells: Array) -> void:
	# [le haut d'une colonne, le sol posé où elle s'arrête]
	var columns := []
	for back: int in range(-stairs.more.x if step == stairs.low else 0, stairs.long + (stairs.more.y if step == stairs.high else 0)):
		if _is_wide(terrain, stairs, _spot(stairs, step, back, stairs.from)):
			continue
		var under := _under(terrain, stairs, step, back)
		for wide: int in range(stairs.from, stairs.to + 1):
			var point := _spot(stairs, step, back, wide)
			if _is_full(terrain, point + Vector3i.UP):
				continue
			for lower in Shapes.ONE_MOST:
				if _is_full(terrain, point):
					break
				point.y -= 1
			columns.append([point, under if under[0] > ground[0] else ground])
	var y := NOWHERE
	for column: Array in columns:
		y = maxi(y, column[0].y)
	while not columns.is_empty():
		var left := []
		for column: Array in columns:
			if column[0].y == y:
				if not _is_step(terrain, column[0], column[1]):
					continue
				cells.append(column[0])
				column[0] += Vector3i.DOWN
			left.append(column)
		columns = left
		y -= 1
