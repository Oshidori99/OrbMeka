extends "res://tests/pinceau_escaliers_test.gd"
# 0.1.3.11 (#504, demande de l'utilisateur) : « Figer » (Alt + B), des deux clics : un appui, la surbrillance reste où elle est, quoi qu'on
# regarde et où qu'on aille ; un autre appui, elle suit de nouveau la visée. Le clic la fait à cet endroit, exactement ce qui se voyait, puis
# elle se libère. Les aides viennent des tests d'escaliers.

func _run() -> void:
	await _open()
	await _stays()
	await _far()
	await _settings()
	await _by_steps()
	await _red()
	await _held_things()
	check(parts == 7, "every part ran to its end (%d)" % parts)
	print("RESULT: %d checks of the frozen brush, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

# Ce que montre le jeu, avec sa vraie visée.
func shown() -> Dictionary:
	world.aim_key = ""
	world._update_aim_box(player.get_target(), true)
	return world.aim_shown

func press_button(for_right: bool) -> void:
	world.open_action_menu(for_right)
	await frames(3)
	world.brush_menu.tiles.figer.pressed.emit()

func click(for_right: bool) -> bool:
	player.update_gesture(true)
	return player.world.place_target(player.gesture_target(true), player.selected_type) if for_right else player.world.break_target(player.gesture_target())

func ready(for_right: bool, shape: String, hill := false) -> Vector3:
	player.forget_corners()
	left.set_auto()
	var at := await fresh_place(SmoothTerrain.STONE, hill)
	hold(SmoothTerrain.STONE)
	if not for_right:
		empty_hand()
	var brush := right if for_right else left
	if shape in [Shapes.STAIRS_UP, Shapes.STAIRS_DOWN]:
		settings(brush, shape, 3, Vector2i(1, 2))
	else:
		brush.set_shape(shape)
		if shape == Brush.BOX:
			brush.set_box(Vector3i(2, 2, 3))
	return at

# Chaque forme, aux deux clics : un seul appui fige, un seul libère ; figée, ni le regard ni les pas ne la bougent ; le clic la fait là.
func _stays() -> void:
	for each: Array in [[true, Shapes.STAIRS_UP], [true, Brush.BOX], [true, Shapes.CUBE], [false, Shapes.STAIRS_DOWN], [false, Brush.BOX], [false, Shapes.CUBE]]:
		var for_right: bool = each[0]
		for feet in [true, false]:
			var name := "%s, %s click, at the feet %s" % [each[1], "right" if for_right else "left", feet]
			# Creuser aux pieds : dans une paroi.
			var hill: bool = feet and not for_right and each[1] != Shapes.STAIRS_DOWN
			var at := await ready(for_right, each[1], hill)
			(right if for_right else left).set_at_feet(feet)
			await gaze(at + Vector3(0.3, 0.0, -1.6))
			world.aims_right = for_right
			var before: Dictionary = shown().duplicate(true)
			await press_button(for_right)
			check(player.is_frozen(for_right) and not player.is_frozen(not for_right) and world.brush_menu.tiles.figer.on, "%s: one press freezes" % name)
			check(set_of(shown().get("cells", [])) == set_of(before.cells) and world.aim_shown.gesture == before.gesture, "%s: exactly what was seen (%d, %d)" % [name, before.cells.size(), world.aim_shown.get("cells", []).size()])
			world.close_brush_menu()
			var moved := []
			for spot: Vector3 in [Vector3(1.5, 0.0, -1.0), Vector3(-1.5, 0.0, 1.5), Vector3(0.0, 6.0, 1.0)]:
				player.global_position = at + Vector3(spot.x * 0.5, 0.0, 1.0)
				await gaze(at + spot)
				moved.append(set_of(shown().get("cells", [])) == set_of(before.cells) and world.aim_shown.gesture == before.gesture)
			check(moved == [true, true, true], "%s: it stays, wherever one looks, the sky too %s" % [name, moved])
			await press_button(for_right)
			check(player.frozen.is_empty() and not world.brush_menu.tiles.figer.on, "%s: one more press lets it go" % name)
			world.close_brush_menu()
			player.global_position = at
			await gaze(at + Vector3(-1.8, 0.0, 0.4))
			check(set_of(shown().get("cells", [])) != set_of(before.cells), "%s: it follows the aim again (%s, %d of %d)" % [name, world.aim_shown.get("gesture", ""), world.aim_shown.get("cells", []).size(), before.cells.size()])
			# Figée de nouveau, puis faite en regardant ailleurs.
			player.global_position = at
			await gaze(at + Vector3(0.3, 0.0, -1.6))
			await press_button(for_right)
			world.close_brush_menu()
			var cells: Array = shown().cells.duplicate()
			player.global_position = at + Vector3(0.0, 0.0, 1.0)
			await gaze(at + Vector3(1.5, 0.0, 2.0))
			var filled := {}
			for x in range(-14, 15):
				for y in range(-14, 24):
					for z in range(-14, 15):
						var point := middle + Vector3i(x, y, z)
						filled[point] = solid(point)
			player.actions.set_place_pressed(true, true)
			var done := click(for_right)
			var changed := {}
			for point: Vector3i in filled:
				if solid(point) != filled[point]:
					changed[point] = true
			check(done and changed == set_of(cells), "%s: the click makes it there, and nothing else (%d, %d) %s" % [name, cells.size(), changed.size(), "" if done else world.notice])
			shown()
			check(player.frozen.is_empty() and player.corner_cells(for_right).is_empty() and not player.actions.placing, "%s: done, it lets go, and the held click starts nothing else" % name)
	parts += 1

# De loin : toujours là, mais le clic demande de revenir. Un pas de plus de 10 m ne l'oublie pas.
func _far() -> void:
	for for_right in [true, false]:
		var at := await ready(for_right, Brush.BOX)
		await gaze(at + Vector3(0.0, 0.0, -1.6))
		check(player.freeze(for_right), "frozen")
		var cells := set_of(shown().cells)
		player.global_position = at + Vector3(0.0, 0.0, 14.0)
		await gaze(player.global_position + Vector3(0.0, 0.0, -1.6))
		await frames(4)
		var edits: int = world.terrain_edits
		check(set_of(shown().get("cells", [])) == cells and player.is_frozen(for_right), "14 m away: still there")
		check(not click(for_right) and world.terrain_edits == edits and world.notice.contains("Trop loin de la forme"), "but the click says to come back (%s)" % world.notice)
		player.global_position = at
		await frames(2)
		check(click(for_right), "back: it works")
	parts += 1

# Un réglage change : la forme se refait au même endroit ; un autre onglet, un geste à la souris ou « Placer à la souris » la libère.
func _settings() -> void:
	var at := await ready(true, Shapes.STAIRS_UP)
	right.set_at_feet(false)
	right.set_size("marches", 2)
	await gaze(at + Vector3(0.3, 0.0, -1.6))
	player.freeze(true)
	var first: Vector3i = shown().cells[0]
	player.global_position = at + Vector3(0.0, 0.0, 1.0)
	await gaze(at + Vector3(2.0, 0.0, 2.0))
	# Sans sortir de l'endroit remis à plat : au-delà, le terrain n'est plus plat.
	right.set_size("marches", 3)
	check(shown().cells.size() == 24 and world.aim_shown.cells[0] == first, "more steps: from the same place (%d)" % world.aim_shown.cells.size())
	right.turn(1, 0)
	check(player.is_frozen(true) and shown().cells.size() == 24 and world.aim_shown.cells.has(first), "turned: from the same place (%d, %s)" % [world.aim_shown.cells.size(), first])
	right.set_shape(Shapes.CUBE)
	right.set_size("cote", 3)
	check(player.is_frozen(true) and shown().cells.size() == 27, "another shape: the same place too (%d)" % shown().cells.size())
	empty_hand()
	check(shown().gesture == "poser" and world.aim_shown.cells.size() == 27, "empty hand: still shown")
	hold(SmoothTerrain.STONE)
	player.start_corners(player.ZONE, true)
	check(player.frozen.is_empty(), "choosing with the mouse lets it go")
	player.cancel_corners()
	world.close_brush_menu()
	await gaze(at + Vector3(0.3, 0.0, -1.6))
	player.freeze(true)
	await press_button(false)
	check(player.is_frozen(false) and not player.is_frozen(true), "one at a time: the last one")
	world.brush_menu.tiles.souris_placer.pressed.emit()
	check(player.frozen.is_empty(), "« Placer à la souris » lets it go")
	player.freeze(true)
	player.brush = 1
	shown()
	check(player.frozen.is_empty(), "the right click no longer places: let go")
	world.open_action_menu(true)
	check(world.brush_menu.tiles.figer.disabled, "nothing to freeze then")
	world.close_brush_menu()
	player.brush = 0
	# Rien de visé.
	await gaze(at + Vector3(0.0, 40.0, 1.0))
	await press_button(true)
	check(player.frozen.is_empty() and world.brush_menu.said.contains("Rien à figer"), "nothing aimed: said (%s)" % world.brush_menu.said)
	world.close_brush_menu()
	parts += 1

# En Survie, en plusieurs clics : elle reste jusqu'au dernier, d'où qu'on regarde.
func _by_steps() -> void:
	var at := await ready(true, Shapes.STAIRS_UP)
	world.set_game_mode(Inventory.SURVIVAL)
	hold(SmoothTerrain.DIRT, 30)
	settings(right, Shapes.STAIRS_UP, 1, Vector2i(2, 2))
	await gaze(at + Vector3(0.0, 0.0, -1.6))
	check(player.freeze(true), "frozen")
	var whole: Array = player.corner_cells(true).duplicate()
	await gaze(at + Vector3(1.5, 0.0, 1.0))
	var clicks := 0
	while player.is_frozen(true) and clicks < 9 and click(true):
		clicks += 1
	check(whole.size() == 8 and clicks == 4 and whole.all(solid) and player.frozen.is_empty(), "two at a time: four clicks, in place, then let go (%d of %d)" % [clicks, whole.size()])
	# Plus rien en main au milieu : elle attend.
	at = await ready(true, Shapes.STAIRS_UP)
	hold(SmoothTerrain.DIRT, 3)
	settings(right, Shapes.STAIRS_UP, 1, Vector2i(2, 2))
	await gaze(at + Vector3(0.0, 0.0, -1.6))
	player.freeze(true)
	click(true)
	click(true)
	check(player.is_frozen(true) and player.corner_cells(true).filter(solid).size() == 3, "three handfuls: the rest waits, frozen")
	world.set_game_mode(Inventory.CREATIVE)
	parts += 1

# Pas la place : figée en rouge aussi ; le clic ne fait rien et ne la libère pas.
func _red() -> void:
	for each: Array in [[true, Shapes.STAIRS_DOWN], [false, Shapes.STAIRS_UP]]:
		var at := await ready(each[0], each[1])
		await gaze(at + Vector3(0.0, 0.0, -1.6))
		world.aims_right = each[0]
		var red: Dictionary = shown().duplicate(true)
		player.freeze(each[0])
		await gaze(at + Vector3(1.5, 0.0, 1.0))
		var edits: int = world.terrain_edits
		check(red.gesture == "impossible" and shown().gesture == "impossible" and set_of(world.aim_shown.cells) == set_of(red.cells), "%s: red, and it stays" % each[1])
		check(not click(each[0]) and world.terrain_edits == edits and player.is_frozen(each[0]) and world.notice.contains("Figer"), "the click does nothing, and says how to let it go (%s)" % world.notice)
	parts += 1

# L'autre clic garde son geste ; un objet en main se pose où l'on vise, pas dans la forme.
func _held_things() -> void:
	var at := await ready(true, Brush.BOX)
	await gaze(at + Vector3(0.0, 0.0, -1.6))
	player.freeze(true)
	await gaze(at + Vector3(1.5, 0.0, -0.5))
	check(not player.gesture_target().has("fige") and player.gesture_target(true).has("fige"), "the other click still goes where one aims")
	player.selected_type = -1
	check(not player.gesture_target(true).has("fige"), "nothing to place in hand: where one aims")
	player.forget_corners()
	parts += 1
