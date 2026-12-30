extends "res://tests/enlever_escaliers_test.gd"
# 0.1.3.11 (#504, demande de l'utilisateur) : « Inverser », des deux clics. Un escalier posé arrive aux pieds au lieu d'en partir ; au clic gauche,
# les marches posées partent des pieds, sans être reconnues (placed_steps.gd, forced), jamais le sol d'origine ; un cube ou un pavé vient vers
# soi. Éteint, rien ne change, et un pinceau d'avant s'écrit pareil. Les aides viennent des tests d'escaliers.

func _run() -> void:
	_settings()
	_toward()
	_forced()
	await _open()
	await _arrives()
	await _rescue()
	await _boxes()
	check(parts == 7, "every part ran to its end (%d)" % parts)
	print("RESULT: %d checks of the inverted brush, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _settings() -> void:
	var brush := Brush.new()
	brush.path = ""
	for side: Brush in [brush, brush.right]:
		side.set_shape(Brush.BOX)
		check(not side.is_inverted() and not side.is_moved() and not side.takes_steps() and not side.comes_back(), "off at first")
		side.set_inverted(true)
		check(side.is_inverted() and side.comes_back() and side.is_moved() and not side.takes_steps(), "a box: comes back")
		side.set_shape(Shapes.STAIRS_UP)
		check(not side.is_inverted() and side.run() == Shapes.STAIRS_UP, "the stairs have their own")
		side.set_inverted(true)
		check(side.is_inverted() and side.run() == Shapes.STAIRS_DOWN and side.shape() == Shapes.STAIRS_UP and side.takes_steps() == (side == brush) and side.volume() == 4, "stairs: the other way round, still the same shape")
		side.reset_place()
		check(not side.is_inverted() and side.current.inverse, "put back: the stairs only")
		side.set_inverted(true)
	var read := Brush.read(JSON.parse_string(JSON.stringify(Brush._written(brush.current))))
	check(read.inverse and read.escaliers.inverse and read.droit.inverse and read.droit.escaliers.inverse, "kept in the file, both clicks")
	for side: Brush in [brush, brush.right]:
		side.set_inverted(false)
		side.set_shape(Brush.BOX)
		side.set_inverted(false)
	check(not JSON.stringify(Brush._written(brush.current)).contains("inverse"), "off: the file is as before")
	check(not Brush.read({"forme": Brush.BOX, "inverse": "oui", "escaliers": {"inverse": 1}}).inverse, "nonsense in the file: off")
	parts += 1

# Un cube et un pavé : la même forme, de l'autre côté de la visée, qui en fait toujours partie.
func _toward() -> void:
	var bad := []
	for look: Vector3 in HEADINGS:
		for normal: Vector3 in [Vector3.UP, -look]:
			for size: Vector3i in [Vector3i(1, 1, 1), Vector3i(3, 3, 3), Vector3i(2, 4, 6)]:
				var into := -Shapes.axis_of(normal)
				var plain := Shapes.cube(Vector3i.ZERO, normal, look, size)
				var back := Shapes.cube(Vector3i.ZERO, normal, look, size, Vector3i.ZERO, Vector2i.ZERO, true)
				var mirrored := plain.map(func(cell: Vector3i) -> Vector3i: return cell - into * 2 * (cell.x * into.x + cell.y * into.y + cell.z * into.z))
				if set_of(mirrored) != set_of(back) or not back.has(Vector3i.ZERO):
					bad.append([look, normal, size])
			var way := Shapes.growth(normal, look, false, true)
			if way != (-Shapes.heading(look) if normal == Vector3.UP else Shapes.axis_of(normal)):
				bad.append(["growth", look, normal, way])
	check(bad.is_empty(), "a box comes back from the aimed place %s" % [bad.slice(0, 4)])
	parts += 1

# Du pied et du haut, avec l'un ou l'autre escalier, en visant n'importe quoi : tout l'escalier part, et rien d'autre.
func _forced() -> void:
	var bad := []
	for kind: String in ["natural", "terrace"]:
		for one: Vector2i in ONES:
			for look: Vector3 in HEADINGS:
				for wide: int in [2, 4]:
					for up in [true, false]:
						for place: String in ["foot", "top"]:
							var ground := Built.new()
							if kind == "terrace":
								terrace(ground, look, 8 * one.y)
							var cells := put_stairs(ground, look, wide, 8, one)
							var way := Vector3(Shapes.heading(look))
							var stand := FEET if place == "foot" else Vector3(cells.filter(func(cell: Vector3i) -> bool: return ground.density(cell + Vector3i.UP) <= 0.0)[-1]) * 0.5 + Vector3(0.0, 0.3, 0.0)
							var eyes := way if place == "foot" else -way
							var gone := PlacedSteps.forced(ground, stand, eyes, SmoothTerrain.point_of(stand + eyes * 2.0) + Vector3i.DOWN, wide, 8, one, up, 10)
							if set_of(gone) != set_of(cells) or gone.size() != cells.size():
								bad.append([kind, one, look, wide, up, place, gone.size(), cells.size()])
	check(bad.is_empty(), "from the foot or from the top: all the stairs, nothing else (%d wrong) %s" % [bad.size(), bad.slice(0, 5)])
	# Des marches entre deux murs de la même matière : l'automatique les laisse, lui les enlève, et les murs restent.
	var bitten := []
	for look: Vector3 in HEADINGS:
		var way := Shapes.heading(look)
		var side := Shapes.shift(way, Vector3i(1, 0, 0))
		var between_walls := Built.new()
		var cells := set_of(put_stairs(between_walls, look, 2, 6, Vector2i(1, 2)))
		var rows := cells.keys().map(func(each: Vector3i) -> int: return side.x * each.x + side.z * each.z)
		var ends := [rows.min(), rows.max()]
		for across: int in range(-6, 8):
			for along in range(-2, 20):
				for high in range(1, 12):
					var cell := way * along + side * across + Vector3i.UP * high
					var row: int = side.x * cell.x + side.z * cell.z
					if row < ends[0] or row > ends[1]:
						between_walls.put([cell])
		var gone := PlacedSteps.forced(between_walls, FEET, look, way * 4, 2, 8, Vector2i(1, 2), true, 10)
		if set_of(gone) != cells:
			bitten.append([look, gone.size(), cells.size()])
	check(bitten.is_empty(), "between two walls of the same matter: the steps leave, the walls stay %s" % [bitten])
	var ground := Built.new()
	ground.kind = 1
	check(PlacedSteps.forced(ground, FEET, Vector3.RIGHT, Vector3i(3, 1, 0), 2, 8, Vector2i(1, 2), true, 10).is_empty(), "a natural slope: nothing leaves")
	parts += 1

# Clic droit : l'escalier inversé est l'autre escalier, devant soi ; le contour dit vrai (gesture).
func _arrives() -> void:
	for shape: String in [Shapes.STAIRS_UP, Shapes.STAIRS_DOWN]:
		var at := await fresh_place(SmoothTerrain.STONE, shape == Shapes.STAIRS_DOWN)
		settings(right, shape, 4, Vector2i(1, 2))
		right.set_inverted(true)
		var hit := aim(at + Vector3(0.0, -0.05, -1.4))
		hold(SmoothTerrain.STONE)
		var mine: Array = world.placed_cells(world.place_center(hit), hit.normal)
		settings(right, right.run(), 4, Vector2i(1, 2))
		right.set_inverted(false)
		check(mine == world.placed_cells(world.place_center(hit), hit.normal), "placed, %s inverted: the other stairs (%d)" % [shape, mine.size()])
	parts += 1

# Clic gauche, dans un vrai monde : d'en bas et d'en haut, en visant le sol d'origine, l'escalier part et le sol est comme avant.
func _rescue() -> void:
	for place: String in ["foot", "top"]:
		for shape: String in [Shapes.STAIRS_UP, Shapes.STAIRS_DOWN]:
			var at := await natural_place()
			var before := kept()
			var cells := put_away(8)
			settings(left, shape, 8, Vector2i(1, 2))
			empty_hand()
			var hit := aim(at + Vector3(1.6, -0.05, -1.0))
			if place == "top":
				player.global_position = Vector3(cells[-1]) * 0.5 + Vector3(0.0, 0.3, 0.0)
				player.rotation.y = PI
				hit = {}
			await frames(8)
			if place == "top":
				for pitch in range(-60, 0, 5):
					hit = look_to(PI, deg_to_rad(pitch)) if hit.is_empty() else hit
			left.set_inverted(true)
			var gone := click_away(hit)
			check(gone[0] == set_of(cells) and gone[1] == gone[0] and kept() == before, "%s, %s: all of it leaves, as shown, and the ground is as before (%d, %d of %d)" % [place, shape, gone[0].size(), gone[1].size(), cells.size()])
			world.notice = ""
			player.global_position = at
			world.break_target(aim(at + Vector3(0.0, -0.05, -1.4)))
			check(kept() == before and world.notice.contains("Inverser"), "again: the natural ground stays, and why is said (%s)" % world.notice)
			left.set_inverted(false)
	parts += 1

# Un pavé vers soi : au clic gauche il ne creuse que ce qui est plein, au clic droit jamais sur le joueur ; le contour dit vrai.
func _boxes() -> void:
	for placing in [false, true]:
		var at := await fresh_place(SmoothTerrain.STONE, true)
		var side := right if placing else left
		side.set_shape(Brush.BOX)
		for size: Array in [["largeur", 2], ["hauteur", 2], ["profondeur", 4]]:
			side.set_size(size[0], size[1])
		var hit := aim(at + Vector3(0.0, -0.05, -1.2))
		var plain := gesture(hit, placing, "a box")
		at = await fresh_place(SmoothTerrain.STONE, true)
		side.set_shape(Brush.BOX)
		for size: Array in [["largeur", 2], ["hauteur", 2], ["profondeur", 4]]:
			side.set_size(size[0], size[1])
		side.set_inverted(true)
		hit = aim(at + Vector3(0.0, -0.05, -1.2))
		var back := gesture(hit, placing, "an inverted box")
		check(not plain.is_empty() and set_of(plain) != set_of(back), "placing %s: another box (%d, %d)" % [placing, plain.size(), back.size()])
	parts += 1
