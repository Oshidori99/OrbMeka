extends "res://tests/pinceau_escaliers_test.gd"
# 0.1.3.11 (#504, demandes de l'utilisateur) : « Par défaut » (Alt + B, tout à gauche) : toujours une sous-cellule, aux deux clics, seules
# les actions se changent, et le pinceau qu'on avait revient comme on l'a laissé ; et copier / coller la forme, d'un clic sur son dessin.
# « Survie », entre lui et Auto : un interrupteur, en Créatif : les limites de la Survie sur n'importe quel pinceau, et rien d'autre.
# D'abord les règles et le fichier, puis le panneau et les gestes dans un vrai monde. Les aides viennent des tests d'escaliers.
const BrushFiles = preload("res://scripts/player/brush_files.gd")

# À part pour chaque test : ils tournent en même temps.
func place() -> String:
	return "res://.godot/essais/pinceau-defaut-test/"

func _run() -> void:
	_locked()
	_comes_back()
	_kept_in_files()
	_read_late()
	_copied()
	_switch_kept()
	await _open()
	await _panel()
	await _one_cell()
	await _by_mouse()
	await _survival_switch()
	await _survival_frozen()
	check(parts == 12, "every part ran to its end (%d)" % parts)
	print("RESULT: %d checks of the default brush, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

# Tout ce qui change une forme, sa taille ou sa place.
func shake(side: Brush) -> void:
	side.set_shape(Shapes.STAIRS_UP)
	side.set_size("largeur", 5)
	side.set_rest("hauteur", 99)
	side.set_box(Vector3i(4, 4, 4))
	side.step_size(1, 99)
	side.set_corners(Vector3i.ZERO, Vector3i(3, 3, 3), Vector3i.FORWARD, false)
	side.set_stairs({"largeur": 3, "marches": 4, "marche": Vector2i(2, 2), "sens": Vector3i.LEFT}, Vector3i.FORWARD)
	side.set_direction(Vector3i.FORWARD, Vector3i.LEFT, Vector3i.FORWARD)
	side.turn(1, 1)
	side.set_offset("avant", 2, false)
	side.set_at_feet(true)
	side.set_follows_look(true)
	side.set_inverted(true)
	side.reset_place()

func is_one(brush: Brush) -> bool:
	return [brush, brush.right].all(func(side: Brush) -> bool:
		return side.form() == Brush.BOX and side.size() == Vector3i.ONE and side.gesture_size(2048) == Vector3i.ONE and side.volume() == 1 and side.fits(1) and side.offset(false) == Vector3i.ZERO and side.turns() == Vector2i.ZERO and not side.starts_at_feet() and not side.follows_look() and not side.is_inverted())

func _locked() -> void:
	var brush := Brush.new()
	check(not brush.is_fixed() and brush.title() == "Auto", "a new player still starts in Auto")
	brush.choose(Brush.SINGLE)
	check(brush.is_fixed() and brush.title() == "Par défaut" and not brush.is_plain() and is_one(brush), "the default brush: one sub-cell, both clicks")
	var told := [0]
	brush.changed.connect(func() -> void: told[0] += 1)
	shake(brush)
	shake(brush.right)
	brush.copy_shape()
	check(is_one(brush) and not brush.paste_shape() and told[0] == 0, "nothing changes its shape, its sizes or its place")
	brush.toggle("frapper")
	brush.set_keep(false)
	brush.right.set_mixes(true)
	check(brush.is_fixed() and not brush.has("frapper") and brush.has("creuser") and not brush.keeps() and brush.right.mixes() and is_one(brush), "its actions do, and it is still the default brush")
	shake(brush)
	check(is_one(brush), "nor then")
	brush.choose(-1)
	brush.choose(Brush.SINGLE)
	check(not brush.has("frapper") and not brush.keeps() and brush.right.mixes(), "its actions are remembered")
	brush.choose(Brush.SINGLE)
	check(brush.has("frapper") and brush.keeps() and not brush.right.mixes() and is_one(brush), "chosen once more: every action is back")
	parts += 1

func _comes_back() -> void:
	var brush := Brush.new()
	brush.set_shape(Shapes.STAIRS_DOWN)
	brush.set_size("marches", 6)
	var auto_was: Dictionary = brush.current.duplicate(true)
	brush.choose(Brush.SINGLE)
	check(brush.temps.is_empty(), "Auto has no card of its own to come back to")
	brush.choose(-1)
	check(brush.is_plain() and brush.current == auto_was, "Auto keeps its stairs")
	brush.right.set_shape(Shapes.CUBE)
	brush.right.set_size("cote", 3)
	brush.toggle("objets")
	var mine: Dictionary = brush.current.duplicate(true)
	brush.choose(Brush.SINGLE)
	check(brush.temps.size() == 1 and brush.temp == -1 and is_one(brush), "a temporary brush waits")
	brush.choose(Brush.temp_id(0))
	check(brush.current == mine and brush.right.current == mine.droit and is_same(brush.right.current, brush.current.droit) and not brush.is_fixed(), "and comes back as it was, both clicks")
	brush.add_folder("Mine")
	brush.keep_as("Grotte", "Mine")
	brush.right.set_size("cote", 5)
	mine = brush.current.duplicate(true)
	brush.choose(Brush.SINGLE)
	brush.rename_folder("Mine", "Cave")
	mine.dossier = "Cave"
	brush.choose(0)
	check(brush.current == mine and brush.is_modified() and brush.chosen == 0, "a kept brush too, with what was changed since")
	brush.choose(Brush.SINGLE)
	brush.toggle("frapper")
	brush.keep_as("Une")
	check(brush.chosen == 1 and not brush.is_fixed() and not brush.has("frapper") and brush.volume() == 1 and not brush.saved[1].has("fixe") and not brush.saved[1].droit.has("fixe"), "kept under a name: a brush like the others")
	brush.set_size("largeur", 4)
	brush.right.set_size("largeur", 4)
	check(brush.volume() == 4 and brush.right.volume() == 4, "which can be changed")
	brush.choose(0)
	check(not brush.is_modified(), "another brush chosen: what was not kept is gone, as before")
	parts += 1

func files() -> Array:
	return [place().path_join("pinceaux.json"), place().path_join("pinceaux/" + BrushFiles.TIDY)]

func _kept_in_files() -> void:
	for file: String in files():
		var brush := Brush.new()
		brush.open(file)
		brush.right.set_shape(Shapes.CUBE)
		brush.set_keep(true)
		brush.keep_as("Tour")
		brush.set_shape(Shapes.STAIRS_UP)
		brush.save()
		var before := FileAccess.get_file_as_string(file)
		check(not before.contains("defaut") and not before.contains("fixe"), "never opened, it writes nothing")
		brush.choose(Brush.SINGLE)
		brush.choose(0)
		brush.save()
		check(FileAccess.get_file_as_string(file) == before, "opened, then left as it was: the same file")
		brush.choose(Brush.SINGLE)
		brush.toggle("frapper")
		brush.right.set_mixes(true)
		brush.save()
		check(not FileAccess.get_file_as_string(file).contains("fixe"), "its lock is not written")
		var again := Brush.new()
		again.open(file)
		check(again.is_fixed() and is_one(again) and not again.has("frapper") and again.right.mixes() and again.saved == brush.saved, "read again: still in the default brush, with its actions")
		# Une version d'avant : elle ne connaît pas « defaut » et trouve le pinceau d'avant, choisi.
		var data := BrushFiles.read(file, {}, Brush.SIZES.keys())
		check(data.choisi == 0 and data.en_cours.forme == Shapes.STAIRS_UP and not data.en_cours.auto, "an older version finds the brush of before")
		again.choose(0)
		check(again.form() == Shapes.STAIRS_UP and again.is_modified() and not again.current.has("defaut"), "the brush of before, with what was changed")
		again.save()
		again.open(file)
		check(not again.is_fixed() and again.chosen == 0, "left: it stays left")
		again.choose(Brush.SINGLE)
		check(not again.has("frapper") and again.right.mixes(), "and still knows its actions")
		var data_wrong := {"version": 1, "choisi": -1, "en_cours": {"forme": "cube", "defaut": {"choisi": "oui", "cases": 3, "auto": 1, "matieres": []}}, "dossiers": [], "pinceaux": []}
		BrushFiles.write(file, data_wrong, {})
		again.open(file)
		again.choose(Brush.SINGLE)
		check(again.current == Brush.fresh_single(), "strange values: as on the first day")
	_clean()
	parts += 1

func _clean() -> void:
	for folder: String in [place().path_join("pinceaux/" + BrushFiles.SAVED), place().path_join("pinceaux"), place()]:
		if not DirAccess.dir_exists_absolute(folder):
			continue
		for file in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(folder.path_join(file)))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))

# Le fichier était tenu à l'ouverture, relu plus tard : ce qu'on a choisi depuis reste.
func _read_late() -> void:
	var file: String = files()[0]
	for theirs in [false, true]:
		for mine: String in ["rien", "defaut", "forme"]:
			var brush := Brush.new()
			brush.open(file)
			brush.set_keep(true)
			brush.keep_as("Vieux")
			brush.set_shape(Shapes.CUBE)
			if theirs:
				brush.choose(Brush.SINGLE)
				brush.toggle("objets")
			brush.save()
			var late := Brush.new()
			late.path = file
			late.unread = true
			if mine == "defaut":
				late.choose(Brush.SINGLE)
				late.toggle("frapper")
			elif mine == "forme":
				late.toggle("casser")
			check(late.catch_up(), "read at last")
			var wanted: bool = mine == "defaut" or theirs and mine == "rien"
			var action: String = {"defaut": "frapper", "forme": "casser"}.get(mine, "objets")
			check(late.is_fixed() == wanted and late.saved.size() == 1 and (mine == "rien" and not theirs or not late.has(action)), "file in the default brush %s, since then: %s" % [theirs, mine])
			if late.is_fixed():
				late.choose(0)
			check(not late.is_fixed() and (late.chosen == -1 if mine == "forme" else late.form() == Shapes.CUBE and late.chosen == 0), "and what waits behind")
			_clean()
	parts += 1

func _copied() -> void:
	Brush.copied = {}
	var brush := Brush.new()
	check(not brush.paste_shape() and brush.is_plain(), "nothing copied: nothing pasted")
	brush.right.set_shape(Shapes.STAIRS_UP)
	for each: Array in [["largeur", 3], ["marches", 7], ["marche_hauteur", 2], ["marche_longueur", 3]]:
		brush.right.set_size(each[0], each[1])
	brush.right.turn(1, 0)
	brush.right.set_offset("cote", -2, false)
	brush.right.set_at_feet(false)
	brush.right.copy_shape()
	var name := brush.current.nom as String
	check(brush.paste_shape(), "from the right click to the left one")
	check(brush.form() == Shapes.STAIRS_UP and brush.size() == brush.right.size() + Vector3i(0, 0, 0) and brush.step() == Vector2i(2, 3) and brush.turns() == Vector2i(1, 0) and brush.offset(false) == Vector3i(-4, 0, 0) and not brush.starts_at_feet(), "shape, sizes, way and place")
	check(brush.sizes().hauteur == 5 and brush.has("frapper") and brush.current.nom == name, "not the passage's height, which a placed one has not, nor the rest")
	brush.current.tailles[Shapes.STAIRS_UP].marches = 2
	brush.current.escaliers.decalage.cote = 0
	check(brush.right.sizes().marches == 7 and brush.right.offset(false).x == -4 and Brush.copied.tailles.marches == 7 and Brush.copied.decalage.cote == -2, "each has its own afterwards")
	brush.keep_as("Un")
	brush.toggle("frapper")
	brush.set_shape(Brush.BOX)
	brush.set_box(Vector3i(2, 5, 3))
	brush.turn(1, 1)
	brush.set_follows_look(true)
	brush.set_inverted(true)
	brush.set_offset("hauteur", 1, false)
	brush.keep_as("Deux")
	brush.copy_shape()
	brush.choose(0)
	brush.paste_shape()
	check(brush.chosen == 0 and brush.is_modified() and brush.has("frapper") and brush.size() == Vector3i(2, 5, 3) and brush.turns() == Vector2i(1, 1) and brush.follows_look() and brush.is_inverted() and brush.offset(false) == Vector3i(0, 2, 0), "into another brush: it is still that one, with its own actions")
	check(brush.current.escaliers.decalage.cote == 0 and brush.current.tailles[Shapes.STAIRS_UP].marches == 2, "its other shapes stay")
	brush.right.paste_shape()
	check(brush.right.size() == Vector3i(2, 5, 3) and brush.right.turns() == Vector2i(1, 1) and brush.right.offset(false) == Vector3i(0, 2, 0), "and to the right click")
	# Auto : un cube simple collé le laisse en Auto ; une forme déplacée en fait un pinceau à soi.
	brush.set_auto()
	brush.set_shape(Shapes.CUBE)
	brush.set_size("cote", 4)
	brush.copy_shape()
	brush.set_shape(Brush.BOX)
	brush.paste_shape()
	check(brush.is_plain() and brush.form() == Shapes.CUBE and brush.volume() == 64, "a plain shape: Auto stays Auto")
	brush.right.paste_shape()
	check(brush.right.volume() == 64 and not brush.right.is_moved(), "Auto to the right click: not moved")
	brush.set_auto()
	brush.right.copy_shape()
	brush.paste_shape()
	check(brush.form() == Brush.BOX and brush.right.is_auto(), "the right click's own size of before, copied")
	parts += 1

# « Survie » : écrit seulement allumé, à part des pinceaux.
func _switch_kept() -> void:
	for file: String in files():
		var brush := Brush.new()
		brush.open(file)
		brush.set_keep(true)
		brush.keep_as("Tour")
		brush.save()
		var before := FileAccess.get_file_as_string(file)
		brush.set_as_survival(true)
		check(not brush.is_modified() and brush.chosen == 0, "the switch does not change the brush")
		brush.choose(Brush.SINGLE)
		brush.choose(-1)
		brush.choose(0)
		check(brush.as_survival, "nor does another brush change the switch")
		brush.save()
		var again := Brush.new()
		again.open(file)
		check(again.as_survival and not again.is_modified() and again.chosen == 0 and not again.current.has("survie"), "read again: still on")
		var late := Brush.new()
		late.path = file
		late.unread = true
		check(late.catch_up() and late.as_survival, "read later too")
		again.set_as_survival(false)
		again.save()
		check(FileAccess.get_file_as_string(file) == before, "off: the same file as before")
		_clean()
	parts += 1

# --- Dans la partie ---

func panel(for_right := false) -> void:
	world.open_action_menu(for_right)
	await frames(4)

func tile(id: String) -> void:
	world.brush_menu.tiles[id].pressed.emit()
	await frames(2)

const LOCKED := ["cube", "pave", "escalier_monte", "escalier_descend", "souris_zone", "souris_placer", "pieds", "regard", "souris_sens", "figer", "inverser", "remettre",
	"tourner_gauche", "tourner_droite", "tourner_haut", "tourner_bas", "decaler_cote_moins", "decaler_avant_plus", "largeur_moins", "largeur_plus", "largeur_reste", "profondeur_plus"]

func _panel() -> void:
	player.forget_corners()
	left.set_auto()
	left.set_shape(Brush.BOX)
	left.set_box(Vector3i(2, 2, 2))
	await panel()
	var menu: Control = world.brush_menu
	var strip: Array = menu._strip.get_children()
	check(strip[0] == menu.tiles.defaut and strip[1] == menu.tiles.survie and strip[2] == menu.tiles.auto and menu.tiles.defaut.caption == "Par défaut" and menu.tiles.defaut.pictured, "first on the left, before Auto, with its picture")
	var open_before: Array = LOCKED.filter(func(id: String) -> bool: return not menu.tiles[id].disabled)
	for for_right: bool in [false, true]:
		await tile("defaut")
		menu.show_tab(for_right)
		await frames(2)
		check(menu.tiles.defaut.button_pressed and not menu.tiles.auto.button_pressed and not menu.tiles.has("temp_0"), "chosen (right click %s)" % for_right)
		var still: Array = LOCKED.filter(func(id: String) -> bool: return not menu.tiles[id].disabled)
		check(still.is_empty(), "shape, sizes and place in grey %s" % str(still))
		var acts: Array = ["droit_0", "droit_1", "droit_2", "droit_3"] if for_right else Brush.ACTIONS.keys() + ["recuperer", "jeter"]
		check(acts.all(func(id: String) -> bool: return not menu.tiles[id].disabled and menu.tiles[id].is_visible_in_tree()), "the actions are not")
		check(menu.view.dims == Vector3i.ONE and menu.view.cells.size() == 1 and menu.gauge.used == 1, "one cube on the picture")
	await tile("droit_1")
	check(menu.steppers.largeur_ronde.row.visible and not menu.tiles.largeur_ronde_plus.disabled, "flattening keeps its width")
	await tile("droit_0")
	menu.show_tab(false)
	await tile("frapper")
	check(left.is_fixed() and not left.has("frapper") and menu.tiles.defaut.button_pressed, "an action changed: still the default brush")
	await tile("auto")
	var open_after: Array = LOCKED.filter(func(id: String) -> bool: return not menu.tiles[id].disabled)
	check(left.is_plain() and left.volume() == 8 and open_after == open_before and open_after.size() > 12, "back to Auto: its size, and everything open again")
	await tile("creuser")
	await tile("defaut")
	check(menu.tiles.has("temp_0") and not menu.tiles.temp_0.button_pressed, "a temporary brush has its card to come back")
	await tile("temp_0")
	check(not left.is_fixed() and not left.has("creuser") and left.volume() == 8 and menu.tiles.temp_0.button_pressed, "and comes back")
	await tile("defaut")
	world.close_brush_menu()
	check(world.notice == "Pinceau : Par défaut", "its name when closing (%s)" % world.notice)
	player.cycle_size(1)
	check(left.is_fixed() and is_one(left) and world.notice.contains("une sous-cellule"), "B + wheel says why it does not grow")
	left.choose(-1)
	check(left.volume() == 8, "nor does it change the brush of before")
	parts += 1

# Un clic : une sous-cellule, ni plus ni moins, même après de grandes formes.
func _one_cell() -> void:
	for changed: bool in [false, true]:
		for for_right: bool in [false, true]:
			# fresh_place remet le pinceau à zéro : le régler ensuite.
			var at := await fresh_place(SmoothTerrain.STONE)
			left.set_box(Vector3i(4, 4, 4))
			right.set_shape(Shapes.CUBE)
			right.set_size("cote", 4)
			left.choose(Brush.SINGLE)
			left.choose(Brush.SINGLE)
			if changed:
				left.toggle("objets")
			hold(SmoothTerrain.STONE)
			if not for_right:
				empty_hand()
			await gaze(at + Vector3(0.3, 0.0, -1.6))
			world.aims_right = for_right
			world.aim_key = ""
			world._update_aim_box(player.get_target(), true)
			var seen: Array = world.aim_shown.get("cells", [])
			var before := around(at)
			player.update_gesture(true)
			var done: bool = world.place_target(player.gesture_target(true), player.selected_type) if for_right else world.break_target(player.gesture_target())
			var after := around(at)
			var count := after.keys().filter(func(point: Vector3i) -> bool: return after[point] != before[point]).size()
			check(left.is_fixed() and done and count == 1 and seen.size() == 1, "one sub-cell (right click %s, an action changed %s): %d shown, %d changed" % [for_right, changed, seen.size(), count])
	left.choose(-1)
	parts += 1

func around(at: Vector3) -> Dictionary:
	var middle := SmoothTerrain.point_of(at)
	var made := {}
	for x in range(-10, 11):
		for y in range(-10, 11):
			for z in range(-10, 11):
				var point := middle + Vector3i(x, y, z)
				made[point] = world.terrain.density(point) > 0.0
	return made

func press_view(button: MouseButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = world.brush_menu.view.get_global_rect().get_center()
		event.global_position = event.position
		event.button_index = button
		event.pressed = pressed
		root.push_input(event, true)
	await frames(2)

func shortcut(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.ctrl_pressed = true
		event.pressed = pressed
		root.push_input(event, true)
	await frames(2)

func _by_mouse() -> void:
	root.size = Vector2i(1280, 720)
	Brush.copied = {}
	player.forget_corners()
	left.set_auto()
	await panel(true)
	var menu: Control = world.brush_menu
	menu.scroll.ensure_control_visible(menu.view)
	await frames(2)
	await press_view(MOUSE_BUTTON_RIGHT)
	check(menu.said.begins_with("Rien à coller") and left.is_plain() and world.brush_open, "nothing copied: a word, and nothing changes")
	right.set_shape(Shapes.STAIRS_DOWN)
	right.set_size("marches", 9)
	await press_view(MOUSE_BUTTON_LEFT)
	check(menu._copy_label.text == "Copié" and menu._copy_label.is_visible_in_tree() and not menu._said_label.visible and Brush.copied.tailles.marches == 9, "a left click on the picture copies")
	menu.show_tab(false)
	await frames(2)
	await press_view(MOUSE_BUTTON_RIGHT)
	check(menu.said == "Collé" and left.form() == Shapes.STAIRS_DOWN and left.sizes().marches == 9 and menu.view.shape == Shapes.STAIRS_DOWN, "a right click pastes, in the other tab")
	await tile("defaut")
	await press_view(MOUSE_BUTTON_RIGHT)
	check(menu.said.contains("ne se change pas") and is_one(left), "not into the default brush")
	await press_view(MOUSE_BUTTON_LEFT)
	await tile("auto")
	await shortcut(KEY_V)
	check(left.form() == Brush.BOX and left.volume() == 1, "one sub-cell copied from it, pasted with Ctrl + V")
	left.set_box(Vector3i(3, 1, 1))
	await shortcut(KEY_C)
	menu.show_tab(true)
	player.brush = 1
	menu.refresh()
	var was: Dictionary = right.current.duplicate(true)
	await press_view(MOUSE_BUTTON_RIGHT)
	check(right.current == was and menu.said.contains("pas de forme"), "flattening has no shape to change")
	player.brush = 0
	menu.refresh()
	await press_view(MOUSE_BUTTON_RIGHT)
	check(right.size() == Vector3i(3, 1, 1), "Ctrl + C, then a right click")
	world.close_brush_menu()
	parts += 1

func _switch(on: bool) -> void:
	if left.as_survival != on:
		await panel()
		await tile("survie")
		world.close_brush_menu()

# Les mêmes gestes, dans un vrai monde en Survie et en Créatif avec l'interrupteur : les mêmes limites. Le reste : comme en Créatif.
func _survival_switch() -> void:
	player.forget_corners()
	left.set_auto()
	hold(SmoothTerrain.STONE)
	check(world.gesture_limit() == 2048 and world.place_limit() == 2048 and not world.tight(), "Creative: its own limits")
	await panel()
	var menu: Control = world.brush_menu
	check(not menu.tiles.survie.button_pressed and menu.tiles.survie.yes_no and menu.tiles.survie.pictured, "the switch is off at first, with its picture")
	await tile("survie")
	check(menu.tiles.survie.button_pressed and menu.tiles.survie.on and menu.tiles.auto.button_pressed and left.is_plain() and menu.gauge.most == 2, "on: Auto is still the chosen brush, 2 at most by hand")
	left.set_shape(Brush.BOX)
	left.toggle("objets")
	left.set_box(Vector3i(3, 1, 1))
	menu.refresh()
	check(menu.gauge.red and menu.view.too_big, "too big: in red")
	left.set_offset("avant", 30, false)
	menu.refresh()
	check(menu.steppers.decaler_avant.number.text == "+2" and menu.tiles.decaler_avant_plus.disabled, "moved 2 m at most")
	await tile("survie")
	check(menu.steppers.decaler_avant.number.text == "+30" and not menu.gauge.red and left.sizes().largeur == 3, "off: the brush was not changed")
	await tile("survie")
	left.reset_place()
	world.close_brush_menu()
	check(world.gesture_limit() == 2 and world.place_limit() == 2, "both clicks: 2 by hand")
	for index: int in Inventory.HANDS:
		world.inventory._store().bar[index] = {"objet": "pioche_pierre"}
		check(world.place_limit() == 8, "8 with a stone tool in one hand")
		world.inventory._store().bar[index] = {}
	# Trop grand : rien ne part, et le jeu dit que c'est l'interrupteur.
	for for_right: bool in [false, true]:
		var at := await fresh_place(SmoothTerrain.STONE)
		left.toggle("objets")
		left.set_box(Vector3i(3, 1, 1))
		right.set_shape(Brush.BOX)
		right.set_box(Vector3i(3, 1, 1))
		hold(SmoothTerrain.STONE)
		if not for_right:
			empty_hand()
		await gaze(at + Vector3(0.3, 0.0, -1.6))
		world.aims_right = for_right
		for on: bool in [true, false]:
			await _switch(on)
			world.aims_right = for_right
			world.aim_key = ""
			world._update_aim_box(player.get_target(), true)
			var gesture: String = world.aim_shown.get("gesture", "")
			var before := around(at)
			player.update_gesture(true)
			var done: bool = world.place_target(player.gesture_target(true), player.selected_type) if for_right else world.break_target(player.gesture_target())
			var after := around(at)
			var count := after.keys().filter(func(point: Vector3i) -> bool: return after[point] != before[point]).size()
			check(count == (0 if on else 3) and done != on and (gesture == "trop_grand") == on, "right click %s, switch %s: %d changed, shown as %s" % [for_right, on, count, gesture])
			if on:
				check(world.notice.contains("« Survie » est allumé"), "it says why (%s)" % world.notice)
	# Comme en Créatif : la matière ne s'épuise pas.
	await _switch(true)
	var there := await fresh_place(SmoothTerrain.STONE)
	right.set_shape(Brush.BOX)
	right.set_box(Vector3i(2, 1, 1))
	hold(SmoothTerrain.STONE)
	var stock: Dictionary = world.inventory.held().duplicate(true)
	await gaze(there + Vector3(0.3, 0.0, -1.6))
	player.update_gesture(true)
	check(world.place_target(player.gesture_target(true), player.selected_type) and world.inventory.held() == stock, "two placed, the hand keeps its matter")
	# Un monde en Survie : pas de case, et rien ne change.
	world.set_game_mode(Inventory.SURVIVAL)
	await panel()
	check(not menu.tiles.has("survie") and world.gesture_limit() == 2, "a Survival world has no such tile")
	world.close_brush_menu()
	left.as_survival = false
	check(world.tight() and world.gesture_limit() == 2 and world.too_big_text().begins_with("Trop grand ici"), "and its limits, whatever the switch")
	world.set_game_mode(Inventory.CREATIVE)
	parts += 1

# Une forme figée, décalée de loin : elle reste figée, à la distance permise.
func _survival_frozen() -> void:
	var at := await fresh_place(SmoothTerrain.STONE)
	right.set_shape(Brush.BOX)
	right.set_box(Vector3i(2, 1, 1))
	right.set_offset("hauteur", 4, false)
	hold(SmoothTerrain.STONE)
	await gaze(at + Vector3(0.3, 0.0, -1.6))
	world.aims_right = true
	check(player.freeze(true), "frozen")
	var high: int = player.corner_cells(true)[0].y
	await panel(true)
	await tile("survie")
	check(player.is_frozen(true) and player.corner_cells(true)[0].y == high - 4, "still frozen, 2 m up instead of 4 (%d, %d)" % [high, player.corner_cells(true)[0].y])
	await tile("survie")
	check(player.is_frozen(true) and player.corner_cells(true)[0].y == high, "and back")
	world.close_brush_menu()
	player.forget_corners()
	left.set_auto()
	parts += 1
