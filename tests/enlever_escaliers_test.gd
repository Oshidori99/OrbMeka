extends "res://tests/pinceau_escaliers_test.gd"
# 0.1.3.11 (#504, signalé par l'utilisateur) : enlever un escalier posé, au clic gauche, avec une forme d'escalier (placed_steps.gd) : on vise
# une de ses marches, d'en bas, d'en haut, de côté ou de derrière, et il part ; rien d'autre ne part, et le sol redevient comme avant.
# Les aides (sol, visée, réglages, souris) viennent du test dont celui-ci part.
const PlacedSteps = preload("res://scripts/terrain/placed_steps.gd")

func _run() -> void:
	_taken_back()
	_not_stairs()
	await _open()
	await _away()
	await _seen_from()
	await _held()
	await _away_by_mouse()
	check(parts == 7, "every part ran to its end (%d)" % parts)
	print("RESULT: %d checks of placed stairs taken away, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

# --- Sans monde ---

# Un sol où l'on pose : ce qu'on y met a une matière.
class Built extends Ground:
	var materials := {}
	func put(cells: Array, matter := SmoothTerrain.STONE) -> void:
		for cell: Vector3i in cells:
			made[cell] = 1.0
			materials[cell] = matter
	func take(cells: Array) -> void:
		for cell: Vector3i in cells:
			made[cell] = -1.0
			materials.erase(cell)

const FEET := Vector3(0.1, 0.6, 0.1)

# Un escalier posé devant FEET, vers « look » : ses sous-cellules, marche après marche.
static func put_stairs(ground: Built, look: Vector3, wide: int, count: int, one: Vector2i, matter := SmoothTerrain.STONE) -> Array:
	var here := SmoothTerrain.point_of(FEET)
	var body: Array[Vector3i] = [here - Vector3i(1, 0, 1), here + Vector3i(1, 4, 1)]
	var cells := Shapes.stairs(Shapes.STAIRS_UP, ground, FEET, body, look, Shapes.heading(look) * 3, wide, count, 16, Vector3i.ZERO, 0, one)
	ground.put(cells, matter)
	return cells

# Une terrasse : le sol, posé lui aussi, de la même matière.
static func terrace(ground: Built, look: Vector3, long: int) -> void:
	var way := Shapes.heading(look)
	var side := Shapes.shift(way, Vector3i(1, 0, 0))
	for along in range(-6, long + 10):
		for across in range(-12, 13):
			ground.put([way * along + side * across, way * along + side * across + Vector3i.DOWN])

func _taken_back() -> void:
	var bad := []
	var most := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for kind: String in ["flat", "terrace", "slope"]:
		for one: Vector2i in ONES:
			for look: Vector3 in HEADINGS:
				for wide: int in [2, 3, 6]:
					for count: int in [1, 2, 8]:
						var ground := Built.new()
						ground.kind = 1 if kind == "slope" else 0
						if kind == "terrace":
							terrace(ground, look, count * one.y)
						var cells := put_stairs(ground, look, wide, count, one)
						var whole := set_of(cells)
						var way := Vector3(Shapes.heading(look))
						var side := way.cross(Vector3.UP)
						var half := (count * one.y + 2) * 0.25
						# Du pied, de derrière, de chaque côté : une de ses sous-cellules au hasard.
						var views := [[FEET, way], [FEET + way * (half * 2.0 + 2.0), -way], [FEET + way * half + side * 4.0, -side], [FEET + way * half - side * 4.0, side]]
						for view: Array in views if kind != "slope" else []:
							var seen: Vector3i = cells[rng.randi() % cells.size()]
							var made: Dictionary = PlacedSteps.taken(ground, view[0], view[1], seen, wide, 8, one.y)
							if set_of(made.cells) != whole or made.cells.size() != whole.size():
								bad.append([kind, one, look, wide, count, views.find(view), seen, made.cells.size(), whole.size()])
						# Clic après clic, n'importe où sur ce qui reste : tout part, et rien d'autre. Sur une pente, des marches sont à moitié enterrées.
						var clicks := 0
						while not whole.is_empty() and clicks < 9:
							clicks += 1
							var some: Array = PlacedSteps.taken(ground, views[clicks % 4][0], views[clicks % 4][1], whole.keys()[rng.randi() % whole.size()], wide, 8, one.y).cells
							if some.is_empty() or some.any(func(cell: Vector3i) -> bool: return not whole.has(cell)):
								bad.append([kind, one, look, wide, count, "click", clicks, some.size(), whole.size()])
								break
							for cell: Vector3i in some:
								whole.erase(cell)
							ground.take(some)
						most = maxi(most, clicks)
	check(bad.is_empty() and most <= 5, "placed stairs, aimed anywhere, from every side: they leave whole, nothing else (%d clicks at most, %d) %s" % [most, bad.size(), bad.slice(0, 3)])
	# Dessus : celles qui sont devant, jamais la sienne, sauf au bout (la dernière) ; toujours celle qu'on vise. Le pinceau du départ convient à toutes.
	bad = []
	for one: Vector2i in ONES:
		for look: Vector3 in HEADINGS:
			var ground := Built.new()
			var cells := put_stairs(ground, look, 2, 8, one)
			var way := Vector3(Shapes.heading(look))
			var from := cells.map(func(cell: Vector3i) -> int: return int(cell.x * way.x + cell.z * way.z)).min() as int
			var step_of := func(cell: Vector3i) -> int: return (int(cell.x * way.x + cell.z * way.z) - from) / one.y
			for own: int in [0, 3, 7]:
				var tops := cells.filter(func(cell: Vector3i) -> bool: return ground.density(cell + Vector3i.UP) <= 0.0)
				var under: Vector3i = tops.filter(func(cell: Vector3i) -> bool: return step_of.call(cell) == own)[0]
				var stand := Vector3(under) * 0.5 + Vector3(0.0, 0.3, 0.0)
				for aimed in 8:
					var seen: Vector3i = tops.filter(func(cell: Vector3i) -> bool: return step_of.call(cell) == aimed)[-1]
					for steps: int in [8, 2]:
						var gone: Array = PlacedSteps.taken(ground, stand, way if aimed >= own else -way, seen, 2, steps, 2).cells
						var order := []
						for cell: Vector3i in gone:
							if order.is_empty() or order[-1] != step_of.call(cell):
								order.append(step_of.call(cell))
						var wanted := range(own + 1, 8) if aimed > own else range(own - 1, -1, -1)
						if aimed == own:
							wanted = [own] + (range(own + 1, 8) if own < 7 else [])
						elif own in [0, 7]:
							wanted.append(own)
						wanted = wanted.slice(maxi(wanted.find(aimed) - steps + 1, 0)).slice(0, steps)
						if order != wanted:
							bad.append([one, look, "on", own, "aimed", aimed, steps, order, wanted])
	check(bad.is_empty(), "standing on it: the steps ahead, his own last and only at the end (%d) %s" % [bad.size(), bad.slice(0, 3)])
	parts += 1

# Ce qui n'est pas un escalier posé reste : on creuse comme avant.
func _not_stairs() -> void:
	var bad := []
	for look: Vector3 in HEADINGS:
		var way := Shapes.heading(look)
		var side := Shapes.shift(way, Vector3i(1, 0, 0))
		var take := func(ground: Built, seen: Vector3i) -> Dictionary: return PlacedSteps.taken(ground, FEET, look, seen, 2, 8, 2)
		var ground := Built.new()
		if not take.call(ground, way * 4).cells.is_empty():
			bad.append(["the ground", look])
		terrace(ground, look, 12)
		if not take.call(ground, way * 4).cells.is_empty():
			bad.append(["a terrace", look])
		# Un gros bloc, un long mur.
		for wide in 8:
			for high in range(1, 7):
				for deep in range(6, 12):
					ground.put([way * deep + side * wide + Vector3i.UP * high])
		if not take.call(ground, way * 6 + side * 3 + Vector3i.UP * 2).cells.is_empty():
			bad.append(["a big block", look])
		# Des marches creusées dans une masse posée : entre leurs deux murs, elles restent.
		ground = Built.new()
		ground.kind = 0
		for wide in range(-8, 10):
			for high in range(1, 12):
				for deep in range(2, 24):
					ground.put([way * deep + side * wide + Vector3i.UP * high])
		ground.take(Shapes.passage(Shapes.STAIRS_UP, ground, FEET, look, way * 3, Vector3i(2, 5, 12), 20))
		var dug: Dictionary = take.call(ground, way * 6 + Vector3i.UP * 2)
		if not dug.cells.is_empty() or not dug.walled:
			bad.append(["dug steps", look, dug.cells.size(), dug.walled])
		# Contre un seul mur, elles partent, et le mur reste.
		ground = Built.new()
		var cells := put_stairs(ground, look, 2, 6, Vector2i(1, 2))
		var across: Array = cells.map(func(cell: Vector3i) -> int: return cell.x * side.x + cell.z * side.z)
		for deep in range(0, 18):
			for high in range(1, 12):
				ground.put([way * deep + side * (across.max() + 1) + Vector3i.UP * high])
		if set_of(take.call(ground, cells[-1]).cells) != set_of(cells):
			bad.append(["against a wall", look, take.call(ground, cells[-1]).cells.size(), cells.size()])
		# Un palier : ses marches partent, pas lui, ni le sol d'origine.
		ground = Built.new()
		cells = put_stairs(ground, look, 2, 5, Vector2i(1, 2))
		var top: Vector3i = cells[-1]
		var landing := []
		for deep in range(1, 9):
			for wide in range(-1, 3):
				landing.append(top + way * deep + side * wide)
		ground.put(landing)
		var gone := set_of(take.call(ground, cells[0]).cells)
		if gone.size() < 20 or landing.any(func(cell: Vector3i) -> bool: return gone.has(cell)) or gone.keys().any(func(cell: Vector3i) -> bool: return not cells.has(cell)):
			bad.append(["a landing", look, gone.size(), cells.size()])
	check(bad.is_empty(), "the ground, a terrace, a block, steps dug in a mass, a wall beside, a landing: they stay (%d) %s" % [bad.size(), bad.slice(0, 4)])
	# Ce qu'il touche, de la même matière : tout l'escalier part d'un clic, d'où qu'on le vise, et rien de ce qu'il y avait avant.
	bad = []
	for look: Vector3 in HEADINGS:
		var way := Shapes.heading(look)
		var side := Shapes.shift(way, Vector3i(1, 0, 0))
		# D'ici à là devant, d'ici à là de côté, sur cette hauteur.
		var box := func(ground: Built, ahead: Array, across: Array, high: Array) -> void:
			for deep in range(ahead[0], ahead[1]):
				for wide in range(across[0], across[1]):
					for up in range(high[0], high[1]):
						ground.put([way * deep + side * wide + Vector3i.UP * up])
		for one: Vector2i in [Vector2i(1, 2), Vector2i(1, 1), Vector2i(2, 3)]:
			for name: String in ["at the edge of a floor", "over a low terrace", "over a terrace, one row off", "up to a terrace", "up to a rampart", "beside a terrace", "between a wall and a floor"]:
				var ground := Built.new()
				match name:
					"at the edge of a floor":
						# Entre le bord et sa première marche : exactement la longueur d'une marche.
						var first := put_stairs(Built.new(), look, 2, 1, one).map(func(cell: Vector3i) -> int: return cell.x * way.x + cell.z * way.z).min() as int
						box.call(ground, [first - one.y, 30], [-9, 10], [-1, 1])
					"over a low terrace":
						box.call(ground, [2 + 4 * one.y, 40], [-9, 10], [1, 3])
					"over a terrace, one row off":
						box.call(ground, [3 + 4 * one.y, 40], [-9, 10], [1, 4])
					"up to a terrace":
						box.call(ground, [8 * one.y, 40], [-9, 10], [1, 7 * one.x])
					"up to a rampart":
						box.call(ground, [6 * one.y, 7 * one.y], [-9, 10], [1, 6 * one.x])
					"beside a terrace":
						# Au ras de sa deuxième marche, d'un côté ; plus haute, de l'autre.
						box.call(ground, [0, 40], [2, 12], [1, 2 * one.x + 1])
						box.call(ground, [0, 40], [-12, -1], [1, 4 * one.x])
					"between a wall and a floor":
						box.call(ground, [-8, 40], [-9, 10], [-1, 1])
						box.call(ground, [0, 40], [2, 4], [1, 30])
				var there := ground.materials.duplicate()
				var cells := put_stairs(ground, look, 2, 8, one)
				var whole := set_of(cells)
				var clicks := 0
				var click := 0
				for seen: Vector3i in [cells[0], cells[cells.size() / 2], cells[-1]] + cells:
					if not whole.has(seen):
						continue
					clicks += 1
					var made: Dictionary = PlacedSteps.taken(ground, FEET, look, seen, 2, 8, one.y)
					for cell: Vector3i in made.cells:
						if not whole.erase(cell):
							click += 1
					ground.take(made.cells)
				if click > 0 or not whole.is_empty() or clicks > 3:
					bad.append([name, look, one, "bitten", click, "left", whole.size(), "of", cells.size(), "clicks", clicks])
	check(bad.is_empty(), "what the stairs touch, of the same matter, stays whole, and all the stairs leave (%d) %s" % [bad.size(), bad.slice(0, 6)])
	parts += 1

# --- Dans un vrai monde ---

# Près de l'apparition : un sol plat que rien n'a touché ; le joueur tourné vers -z, 15 m devant lui.
func natural_place() -> Vector3:
	world.settle_all()
	middle = Vector3i(0, 0, 12)
	var heights := []
	for across in range(-6, 7, 3):
		for along in range(-30, 4, 3):
			heights.append(world.terrain.ground_height(Vector2i(middle.x + across, middle.z + along)))
	check(heights.max() - heights.min() < 0.1 and not world.terrain.changes.keys().any(func(point: Vector3i) -> bool: return point.z < 16 and absi(point.x) < 12), "the ground nobody touched is flat (%.2f m), and nothing is kept of it" % (heights.max() - heights.min()))
	var at := Vector3(middle) * SmoothTerrain.STEP + Vector3(0.1, 0.05, 0.0)
	player.global_position = at
	player.rotation = Vector3.ZERO
	player.camera.rotation = Vector3(-0.4, 0.0, 0.0)
	left.current = Brush.fresh()
	left.set_auto()
	player.forget_corners()
	await frames(6)
	return at

# Le dessus de cette sous-cellule.
func top_of(cell: Vector3i) -> Dictionary:
	return aim(Vector3(cell) * SmoothTerrain.STEP + Vector3(0.0, 0.2, 0.0))

# Ce que le monde garde de son terrain.
func kept() -> Array:
	return [world.terrain.changes.duplicate(), world.terrain.materials.duplicate()]

# Sur un sol posé, le monde peut même en garder moins : l'air d'origine n'a pas besoin d'être retenu.
func as_before(before: Array, cells: Array) -> bool:
	return world.terrain.materials == before[1] and world.terrain.changes.size() <= before[0].size() and not cells.any(solid)

# Un clic droit : un escalier de pierre devant le joueur ; on : à la suite de ces marches, debout sur la dernière. Rend ses sous-cellules.
func put_away(steps: int, one := Vector2i(1, 2), wide := 2, on := []) -> Array:
	hold(SmoothTerrain.STONE)
	var stand := player.global_position
	if not on.is_empty():
		player.global_position = Vector3(on[-1]) * SmoothTerrain.STEP + Vector3(0.0, 0.3, 0.0)
	settings(right, Shapes.STAIRS_UP, steps, one)
	right.set_size("largeur", wide)
	var before: Dictionary = world.terrain.materials.duplicate()
	world.place_target(aim(player.global_position + Vector3(0.0, 0.0, -1.7)), SmoothTerrain.STONE)
	world.settle_all()
	player.global_position = stand
	return world.terrain.materials.keys().filter(func(cell: Vector3i) -> bool: return not before.has(cell))

# Un clic gauche : [ce que montrait le contour, ce qui est parti].
func click_away(hit: Dictionary) -> Array:
	world.aim_key = ""
	var shown: Dictionary = set_of(world.aim_box(hit).get("cells", []))
	var before: Array = world.terrain.materials.keys()
	world.break_target(hit)
	var gone := set_of(before.filter(func(cell: Vector3i) -> bool: return not world.terrain.materials.has(cell)))
	world.settle_all()
	return [shown, gone]

# Posé, puis enlevé d'un clic, avec l'escalier montant ou descendant : le terrain, et ce que le monde en garde, exactement comme avant.
func _away() -> void:
	for each: Array in [[true, Vector2i(1, 2), 2, 8, Shapes.STAIRS_UP], [true, Vector2i(2, 3), 4, 8, Shapes.STAIRS_DOWN], [false, Vector2i(1, 2), 2, 4, Shapes.STAIRS_DOWN], [false, Vector2i(3, 1), 6, 6, Shapes.STAIRS_UP]]:
		if each[0]:
			await natural_place()
		else:
			await fresh_place(SmoothTerrain.STONE)
		var before := kept()
		var cells := put_away(each[3], each[1], each[2])
		settings(left, each[4], 8, Vector2i(1, 2))
		left.set_size("largeur", each[2])
		empty_hand()
		var gone := click_away(top_of(cells[0]))
		var after := kept()
		var same: bool = after == before if each[0] else as_before(before, cells)
		check(cells.size() >= 32 and gone[0] == set_of(cells) and gone[1] == gone[0] and same, "%s ground, steps %s, %d wide, %s: gone in one click, as shown, and the ground is as before (%d, %d, %d) %s" % ["natural" if each[0] else "placed", each[1], each[2], each[4], cells.size(), gone[0].size(), gone[1].size(), [after[0].size() - before[0].size(), after[1].size() - before[1].size()]])
	# Des trous déjà faits dans ses marches (un bout du dessus de la deuxième, une marche de côté, le bas de la dernière) : rien n'en reste non plus.
	await natural_place()
	var clean := kept()
	var holed := put_away(8)
	settings(left, Shapes.STAIRS_UP, 8, Vector2i(1, 2))
	empty_hand()
	var last: Vector3i = holed[-1]
	var low_y: int = holed.map(func(cell: Vector3i) -> int: return cell.y).min()
	var holes := holed.filter(func(cell: Vector3i) -> bool:
		var step: int = (holed[0].z - cell.z) / 2
		return step == 1 and cell.y == low_y + 1 and cell.x == last.x or step == 4 and cell.x == last.x or step == 7 and cell.y < low_y + 2)
	world._apply_terrain(world.dug_updates(holes))
	world.settle_all()
	var marks: int = holes.filter(func(cell: Vector3i) -> bool: return world.terrain.changes.has(cell)).size()
	var taken := click_away(top_of(holed[0]))
	check(holes.size() == 20 and marks > 8 and taken[1].size() == holed.size() - holes.size() and kept() == clean, "steps with holes (%d cells, %d still known): they leave, and the ground is as before (%d of %d, %d still known)" % [holes.size(), marks, taken[1].size(), holed.size(), world.terrain.changes.size() - clean[0].size()])
	# « Même matière » : l'autre reste, et c'est dit ; « Tout » les prend toutes.
	for all in [false, true]:
		await fresh_place(SmoothTerrain.STONE)
		var cells := put_away(4)
		var dirt := cells.filter(func(cell: Vector3i) -> bool: return cell.y == cells.map(func(other: Vector3i) -> int: return other.y).max())
		for cell: Vector3i in dirt:
			world.terrain.materials[cell] = SmoothTerrain.DIRT
		settings(left, Shapes.STAIRS_UP, 8, Vector2i(1, 2))
		left.set_takes_all(all)
		empty_hand()
		world.notice = ""
		var gone := click_away(top_of(cells[0]))
		check(gone[1] == gone[0] and gone[1].size() == cells.size() - (0 if all else dirt.size()) and world.notice.contains("« Tout »") != all, "two matters, everything: %s: %d of %d, and what stays is said (%s)" % [all, gone[1].size(), cells.size(), world.notice])
	parts += 1

# De vraies visées, partout autour et dessus : dès qu'on vise une marche posée, elle part, et rien d'autre que du posé ; d'en haut aussi, jusqu'au bout.
func _seen_from() -> void:
	var at := await natural_place()
	var before := kept()
	var cells := put_away(8)
	cells.append_array(put_away(4, Vector2i(1, 2), 2, cells))
	var mine := set_of(cells)
	settings(left, Shapes.STAIRS_UP, 8, Vector2i(1, 2))
	empty_hand()
	await frames(8)
	var tops := cells.filter(func(cell: Vector3i) -> bool: return not solid(cell + Vector3i.UP))
	tops.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.z > b.z)
	var places := {"at its foot": at, "8 cm beside": at + Vector3(-0.33, 0.0, 0.0), "on its left": at + Vector3(-2.5, 0.0, -5.0), "on its right": at + Vector3(3.0, 0.0, -5.0),
		"on the 4th step": Vector3(tops[12]) * 0.5 + Vector3(0.0, 0.3, 0.0), "at the top": Vector3(tops[-1]) * 0.5 + Vector3(0.0, 0.3, 0.0), "behind": Vector3(tops[-1].x * 0.5, at.y, tops[-1].z * 0.5 - 2.0)}
	check(tops.size() == 48 and tops[-1].y - tops[0].y == 11, "12 steps in two clicks (%d, %s, %s)" % [cells.size(), tops[0], tops[-1]])
	for name: String in places:
		player.global_position = places[name]
		var tried := 0
		var wrong := []
		for yaw in range(-180, 180, 12):
			for pitch in range(-80, 41, 10):
				var hit := look_to(deg_to_rad(yaw), deg_to_rad(pitch))
				if hit.is_empty() or not mine.has(world.dig_center(hit)):
					continue
				tried += 1
				var taken: Dictionary = world.gesture_taken(hit)
				if not taken.placed or taken.cells.is_empty() or not taken.cells.has(world.dig_center(hit)) or taken.cells.any(func(cell: Vector3i) -> bool: return not mine.has(cell)):
					wrong.append([yaw, pitch, world.dig_center(hit), taken.cells.size()])
		check(tried > 8 and wrong.is_empty(), "%s: every step aimed at leaves (%d aims, %d wrong) %s" % [name, tried, wrong.size(), wrong.slice(0, 3)])
	# D'en haut, sans s'approcher plus que la portée : clic après clic, jusqu'au sol.
	player.global_position = places["at the top"]
	var clicks := 0
	while world.terrain.materials.size() > before[1].size() and clicks < 6:
		var hit := {}
		for pitch in range(-85, 1, 5):
			for yaw in [180, 165, 195, 150, 210]:
				var seen := look_to(deg_to_rad(yaw), deg_to_rad(pitch))
				if hit.is_empty() and not seen.is_empty() and mine.has(world.dig_center(seen)) and (pitch > -70 or clicks > 0):
					hit = seen
		if hit.is_empty():
			# Trop loin : il descend vers la suite.
			var rest: Array = world.terrain.materials.keys().filter(func(cell: Vector3i) -> bool: return not before[1].has(cell))
			rest.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.y > b.y)
			player.global_position = Vector3(rest[0]) * 0.5 + Vector3(0.0, 0.3, 0.0)
			hit = top_of(rest[0])
		clicks += 1
		click_away(hit)
		await frames(6)
	check(kept() == before and clicks <= 4, "from the top: all of it in %d clicks, and the ground is as before" % clicks)
	parts += 1

# Le regard par là : le sol visé, à portée, ou rien.
func look_to(yaw: float, pitch: float) -> Dictionary:
	player.rotation = Vector3(0.0, yaw, 0.0)
	player.camera.rotation = Vector3(pitch, 0.0, 0.0)
	player.force_update_transform()
	var hit: Dictionary = player.get_target()
	return hit if not hit.is_empty() and hit.collider.is_in_group("ground") and player.camera.global_position.distance_to(hit.position) <= player.break_reach else {}

# Clic maintenu : il finit ce qu'il a commencé. Après l'escalier posé, il ne creuse pas le sol ; après avoir creusé, il ne prend pas les marches.
func _held() -> void:
	var at := await natural_place()
	var before := kept()
	var cells := put_away(8)
	cells.append_array(put_away(4, Vector2i(1, 2), 2, cells))
	settings(left, Shapes.STAIRS_DOWN, 8, Vector2i(1, 2))
	empty_hand()
	player._break_pressed_at = 11
	var first := click_away(top_of(cells[0]))
	var rest := cells.filter(func(cell: Vector3i) -> bool: return not first[1].has(cell))
	player.global_position = Vector3(rest[0].x * 0.5, at.y, rest[0].z * 0.5 + 2.0)
	var second := click_away(top_of(rest[0]))
	check(not first[1].is_empty() and not rest.is_empty() and second[1] == set_of(rest) and kept() == before, "held: 8 steps, then the others (%d, %d of %d)" % [first[1].size(), second[1].size(), cells.size()])
	player.global_position = at
	world.notice = ""
	world.aim_key = ""
	var ground := aim(at + Vector3(0.0, -0.05, -1.7))
	var shown: Dictionary = world.aim_box(ground)
	check(shown.is_empty() and not world.break_target(ground) and kept() == before and world.notice.is_empty(), "still held: the ground behind is not dug, and nothing is said (%s)" % world.notice)
	player._break_pressed_at = 0
	check(not world.aim_box(ground).is_empty(), "released: stairs down can be dug here")
	# L'inverse : un autre clic creuse ; maintenu sur une marche posée, il ne l'enlève pas.
	cells = put_away(3)
	settings(left, Shapes.STAIRS_DOWN, 1, Vector2i(1, 2), 2)
	empty_hand()
	player._break_pressed_at = 12
	var dug: bool = world.break_target(aim(at + Vector3(0.0, -0.05, 1.7), Vector3.UP))
	world.settle_all()
	var kept_steps: bool = cells.all(solid)
	var on_steps: Dictionary = world.gesture_taken(top_of(cells[0]))
	check(dug and kept_steps and not on_steps.placed and not on_steps.cells.any(func(cell: Vector3i) -> bool: return cells.has(cell)), "a click that digs goes on digging: it leaves placed steps alone (%s, %d)" % [dug, on_steps.cells.size()])
	player._break_pressed_at = 13
	check(click_away(top_of(cells[0]))[1].size() > 0, "a new click takes them")
	player._break_pressed_at = 0
	# En Survie, une pioche en main : 8 à la fois, marche après marche, jusqu'à la dernière.
	await fresh_place(SmoothTerrain.STONE)
	before = kept()
	cells = put_away(3)
	hold(SmoothTerrain.STONE, 1)
	world.inventory.put("bar", world.inventory.selected(), Inventory.single(Inventory.catalog_item("pioche_pierre")))
	world.apply_held()
	settings(left, Shapes.STAIRS_UP, 1, Vector2i(1, 2))
	var gestures := 0
	var largest := 0
	while cells.any(solid) and gestures < 12:
		var left_cells := cells.filter(solid)
		left_cells.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.y > b.y or a.y == b.y and a.z > b.z)
		var hit := top_of(left_cells[0])
		var tries := 0
		while not world.step_dig(0.5, true, hit) and tries < 200:
			tries += 1
		gestures += 1
		world.settle_all()
		largest = maxi(largest, left_cells.size() - cells.filter(solid).size())
	# 0.1.4.1 (#527) : ce qui n'entre plus dans les poches redevient de la roche derrière le joueur ; le reste du sol ne change pas.
	var behind: Array = world.terrain.materials.keys().filter(func(cell: Vector3i) -> bool: return not before[1].has(cell))
	var held := 0
	for index in Inventory.BAR_SIZE:
		held += Inventory.count(world.inventory.item("bar", index)) if world.inventory.item("bar", index).get("objet", "") == "pierre" else 0
	var same: bool = before[1].keys().all(func(cell: Vector3i) -> bool: return world.terrain.materials.get(cell) == before[1][cell])
	var rock: bool = behind.all(func(cell: Vector3i) -> bool: return solid(cell) and world.terrain.materials[cell] == SmoothTerrain.STONE and not cells.has(cell))
	check(not cells.any(solid) and same and rock and held + behind.size() == cells.size() and largest <= 8 and gestures <= 6, "Survival, stone pickaxe: %d sub-cells in %d gestures, 8 at a time at most (%d), the floor stays; %d in the pockets, %d rock behind" % [cells.size(), gestures, largest, held, behind.size()])
	parts += 1

# « Zone à la souris » : d'une marche posée à l'autre, ces marches-là, et le premier clic les enlève.
func _away_by_mouse() -> void:
	var at := await fresh_place(SmoothTerrain.STONE)
	var before := kept()
	var cells := put_away(4)
	await frames(8)
	settings(left, Shapes.STAIRS_UP, 1, Vector2i(1, 2))
	empty_hand()
	var tops := cells.filter(func(cell: Vector3i) -> bool: return not solid(cell + Vector3i.UP))
	tops.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.z > b.z)
	pick(player.ZONE, false)
	await gaze(Vector3(tops[0]) * 0.5 + Vector3(0.2, 0.2, 0.0))
	player.corner_input(press("break_block"))
	await gaze(Vector3(tops[8]) * 0.5 + Vector3(0.2, 0.1, 0.2))
	var shown := set_of(player.corner_cells())
	var wanted := set_of(cells.filter(func(cell: Vector3i) -> bool: return cell.z >= tops[8].z - 1))
	check(shown == wanted and left.sizes().marches == 3 and left.step() == Vector2i(1, 2) and world.notice.contains("3 marches"), "dragged over three placed steps: those, and the brush takes their sizes (%d of %d, %s, %s)" % [shown.size(), wanted.size(), left.sizes(), world.notice])
	let_go(false)
	world.close_brush_menu()
	check(player.corners_placed() and cells.all(solid), "released: they wait for the first click")
	var gone := click_away(aim(at + Vector3(0.0, 0.0, -1.5)))
	check(gone[1] == wanted and player.corner_cells().is_empty() and kept()[0].size() - before[0].size() == cells.size() - wanted.size(), "the first click takes those three (%d), the fourth stays" % gone[1].size())
	parts += 1
