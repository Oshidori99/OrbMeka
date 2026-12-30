extends SceneTree
# 0.1.3.11 (#439) : le clic droit du pinceau pose avec les formes : ses réglages à part (brush.gd, right) et leurs fichiers, d'avant
# compris ; les formes posées (gesture_shapes.gd) ; dans une vraie partie : ce qui se pose est ce que montrait le contour, jamais sur
# le joueur, une poignée par sous-cellule en Survie, « Matières différentes », les trois tailles d'avant pareilles ; la souris ; le monde rouvert ; son onglet.
const Essais = preload("res://tools/essais.gd")
const Brush = preload("res://scripts/player/brush.gd")
const Shapes = preload("res://scripts/terrain/gesture_shapes.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
var checks := 0
var failures := 0
var parts := 0
var folder := ""
var app: Control
var world: Node3D
var player: CharacterBody3D
var right: Brush
var ground: Object

func _initialize() -> void:
	folder = Essais.du_test("pinceau_droit")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func frames(count: int) -> void:
	for index in count:
		await process_frame
		await physics_frame

func _run() -> void:
	_settings()
	_files()
	_boxes()
	_stairs()
	await _open()
	await _simple()
	await _place()
	await _on_player()
	await _survival()
	await _mixed()
	await _heavy()
	await _on_rock()
	await _mouse()
	await _other_actions()
	await _tab()
	await _again()
	check(parts == 16, "every part ran to its end (%d)" % parts)
	print("RESULT: %d right-click brush checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

# --- Les réglages ---

func _settings() -> void:
	var brush := Brush.new()
	var side: Brush = brush.right
	check(brush.is_plain() and side.is_auto() and side.volume() == 1 and side.fits(1), "a new player: both clicks as before")
	side.simple = 2
	check(side.size() == Vector3i(2, 1, 2) and side.form() == Brush.BOX and side.fits(2), "without a shape: today's sizes, never too big")
	side.set_size("hauteur", 3)
	check(not side.is_auto() and side.size() == Vector3i(2, 3, 2) and side.simple == 2, "touching a size: a box of one's own, from the size one had")
	check(brush.is_auto() and brush.size() == Vector3i.ONE and not brush.is_plain() and brush.title() == "Pavé 2 × 3 × 2", "the left click keeps its own settings")
	brush.set_shape(Shapes.STAIRS_DOWN)
	brush.set_size("largeur", 4)
	check(side.form() == Brush.BOX and side.size() == Vector3i(2, 3, 2), "and changing the left one doesn't change the right one")
	side.set_shape(Shapes.STAIRS_UP)
	side.set_size("marches", 3)
	check(side.volume() == 24 and side.dimensions() == ["largeur", "marches"] + Brush.STEP_KEYS and brush.dimensions() == ["largeur", "hauteur", "marches"] + Brush.STEP_KEYS, "stairs to place are solid: 1 + 2 + 3 steps, no height to pass (%d)" % side.volume())
	check(side.rest("marches", 128) == 7 and side.rest("marches", 256) == 10 and side.rest("marches", 24) == 3 and side.rest("largeur", 128) == 6, "the biggest number still possible (%d)" % side.rest("marches", 128))
	check(not side.fits(8) and side.fits(24), "with the same limit")
	side.set_size("marches", 1)
	check(side.fits(2), "one step always passes, in several clicks")
	for each: Array in [[Shapes.CUBE, "cote", 5], [Brush.BOX, "largeur", 16]]:
		side.set_shape(each[0])
		if each[0] == Brush.BOX:
			side.set_box(Vector3i(1, 2, 4))
		check(side.rest(each[1], 128) == each[2] and brush.rest("marches", 128) == 3, "%s: %d" % [each[0], side.rest(each[1], 128)])
	side.set_at_feet(true)
	side.turn(1, 0)
	side.set_offset("avant", 3, true)
	check(side.at_feet() and side.size() == Vector3i(1, 2, 4) and side.offset(true) == Vector3i(0, 0, 4) and side.offset(false) == Vector3i(0, 0, 4) and side.turns() == Vector2i(1, 0) and side.is_moved(), "its place: at the feet, turned, moved, the same bounds")
	check(not brush.at_feet() and brush.offset(true) == Vector3i.ZERO and not brush.is_moved(), "the left one stays in place")
	# Gardé sous un nom : les deux clics.
	brush.set_keep(true)
	check(brush.keep_as("Mur") == 0 and not brush.is_modified(), "kept under a name")
	side.reset_place()
	check(brush.is_modified() and not side.is_moved(), "changing the right click changes this brush")
	brush.choose(0)
	check(side.at_feet() and brush.right == side and side.current == brush.current.droit, "chosen again: both clicks come back")
	brush.set_auto()
	check(brush.is_plain() and side.current == Brush.fresh_right(), "Auto: both clicks as on the first day")
	brush.step_favorite(1)
	check(brush.title() == "Mur" and side.at_feet(), "Alt + wheel changes both")
	parts += 1

# --- Les fichiers, ceux d'avant compris ---

func _files() -> void:
	# Un pinceau d'avant, sans « droit ».
	var old := {"version": 1, "choisi": 0, "dossiers": ["Mine"], "en_cours": {"auto": false, "forme": "cube", "tailles": {"cube": {"cote": 3}}, "futur": {"a": 1}}, "pinceaux": [{"nom": "Vieux", "auto": false, "forme": "escalier_monte", "tailles": {"escalier_monte": {"marches": 4}}, "dossier": "Mine", "futur": {"a": 1}}]}
	for place: String in ["pinceaux.json", "instance/pinceau-en-cours.json"]:
		var path := folder.path_join(place)
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		if place == "pinceaux.json":
			FileAccess.open(path, FileAccess.WRITE).store_string(JSON.stringify(old))
		else:
			Brush.Files.write(path, old, {})
		var brush := Brush.new()
		brush.open(path)
		check(brush.chosen == 0 and brush.saved[0].tailles.escalier_monte.marches == 4 and brush.right.is_auto() and brush.size() == Vector3i.ONE * 3, "%s: a brush of before opens the same, the right click as it was" % place)
		brush.save()
		check(not _all_text(path.get_base_dir()).contains("droit"), "%s: untouched, nothing more is written" % place)
		brush.right.set_shape(Shapes.STAIRS_UP)
		brush.right.set_size("marches", 6)
		brush.right.set_mixes(true)
		brush.update_chosen()
		brush.right.set_size("largeur", 5)
		brush.right.set_size("marche_longueur", 3)
		brush.right.set_offset("cote", -2, true)
		check(brush.save(), "%s: saved" % place)
		var again := Brush.new()
		again.open(path)
		check(again.right.form() == Shapes.STAIRS_UP and again.right.sizes() == {"largeur": 5, "hauteur": 5, "marches": 6, "marche_hauteur": 1, "marche_longueur": 3} and again.right.offset(true) == Vector3i(-4, 0, 0) and again.saved[0].droit.tailles.escalier_monte.largeur == 2 and again.right.mixes() and again.saved[0].droit.matieres and again.is_modified() and again.saved[0].futur == {"a": 1.0}, "%s: read again, both clicks, the kept one and today's" % place)
	# Abîmé, ou d'une version plus récente.
	var read := Brush.read({"droit": {"auto": false, "forme": "sphere", "tailles": {"pave": {"largeur": 99, "hauteur": "x"}}, "tours": {"lacet": -4}, "decalage": 3, "angle": 12}})
	check(read.droit.forme == Brush.BOX and read.droit.tailles.pave == {"largeur": 16, "hauteur": 1, "profondeur": 1} and read.droit.tours.lacet == 0 and read.droit.angle == 12, "strange values: back in their bounds, what is unknown stays")
	check(Brush.read({"droit": 4}).droit == Brush.fresh_right(), "a right click that isn't one: as on the first day")
	parts += 1

func _all_text(from: String) -> String:
	var text := ""
	for file in DirAccess.get_files_at(from):
		text += FileAccess.get_file_as_string(from.path_join(file))
	for sub in DirAccess.get_directories_at(from):
		text += _all_text(from.path_join(sub))
	return text

# --- Les formes posées ---

static func low_of(cells: Array) -> Vector3i:
	return cells.reduce(func(a: Vector3i, b: Vector3i) -> Vector3i: return a.min(b))

static func high_of(cells: Array) -> Vector3i:
	return cells.reduce(func(a: Vector3i, b: Vector3i) -> Vector3i: return a.max(b))

static func climbs(cells: Array) -> bool:
	return range(1, cells.size()).all(func(index: int) -> bool: return cells[index].y >= cells[index - 1].y)

func _boxes() -> void:
	var at := Vector3i(3, 5, -2)
	var size := Vector3i(3, 4, 2)
	var look := Vector3(0.1, -0.5, -1.0)
	var on_ground := Shapes.placed(at, Vector3.UP, look, size, Shapes.growth(Vector3.UP, look, false))
	check(low_of(on_ground) == Vector3i(2, 5, -3) and high_of(on_ground) == Vector3i(4, 8, -2), "on the ground: standing, its width around the aim, its depth ahead (%s to %s)" % [low_of(on_ground), high_of(on_ground)])
	var on_wall := Shapes.placed(at, Vector3.BACK, look, size, Shapes.growth(Vector3.BACK, look, false))
	check(low_of(on_wall) == Vector3i(2, 4, -2) and high_of(on_wall) == Vector3i(4, 7, -1), "on a wall: around the aim, towards the player (%s to %s)" % [low_of(on_wall), high_of(on_wall)])
	var under := Shapes.placed(at, Vector3.DOWN, look, size, Shapes.growth(Vector3.DOWN, look, false))
	check(high_of(under).y == 5 and low_of(under).y == 2, "under a ceiling: it hangs")
	var feet := Shapes.placed(at, Vector3.BACK, look, size, Shapes.growth(Vector3.BACK, look, false), Vector3i.ZERO, Vector2i.ZERO, 1)
	check(low_of(feet).y == 1 and high_of(feet).y == 4 and low_of(feet).z == -2, "at the feet: its foot there, still against the wall")
	check(Shapes.growth(Vector3.UP, Vector3(0.0, -1.0, -0.2), true) == Vector3i.UP and Shapes.growth(Vector3.UP, look, true) == Vector3i.FORWARD and Shapes.growth(Vector3.BACK, look, true) == Vector3i.BACK, "with the look: never into the aimed surface")
	var wrong := 0
	for normal: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD, Vector3.LEFT, Vector3.RIGHT]:
		for eyes: Vector3 in [look, Vector3(1.0, 0.2, 0.3), Vector3(-1.0, 3.0, 0.1), Vector3(0.0, -2.0, 1.0)]:
			for follows in [false, true]:
				for turn in 16:
					var cells := Shapes.placed(at, normal, eyes, size, Shapes.growth(normal, eyes, follows), Vector3i.ZERO, Vector2i(turn % 4, turn / 4))
					var seen := {}
					for cell in cells:
						seen[cell] = true
					var behind := cells.any(func(cell: Vector3i) -> bool: return (Vector3(cell - at)).dot(normal) < -0.01)
					var span := high_of(cells) - low_of(cells) + Vector3i.ONE
					if seen.size() != 24 or span.x * span.y * span.z != 24 or behind or not climbs(cells) or not cells.any(func(cell: Vector3i) -> bool: return absf(Vector3(cell - at).dot(normal)) < 0.01):
						wrong += 1
	check(wrong == 0, "every surface, look and turn: a whole box, against the surface, never inside it, from its foot up (%d wrong)" % wrong)
	parts += 1

# Un sol plat jusqu'à y = -1 ; un trou de « hole » devant z < edge.
class Flat extends RefCounted:
	var filled := {}
	var edge := -1000
	var hole := 0
	func density(point: Vector3i) -> float:
		return 1.0 if filled.has(point) or point.y < (-hole if point.z < edge else 0) else -1.0

func _made(shape: String, terrain: Flat, steps: int, feet := Vector3(0.1, 0.1, 0.1), look := Vector3.FORWARD) -> Array[Vector3i]:
	var here := SmoothTerrain.point_of(feet)
	return Shapes.stairs(shape, terrain, feet, [here, here + Vector3i(0, 3, 0)], look, here + Shapes.heading(look) * 3, 2, steps, 5)

func _stairs() -> void:
	for way: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		var flat := Flat.new()
		var cells := _made(Shapes.STAIRS_UP, flat, 3, Vector3(0.1, 0.1, 0.1), way)
		var tops := {}
		for cell in cells:
			var ahead := cell.x * int(way.x) + cell.z * int(way.z)
			tops[ahead] = maxi(tops.get(ahead, -9), cell.y)
		var order: Array = tops.keys()
		order.sort()
		check(cells.size() == 24 and order[0] >= 1 and order.map(func(ahead: int) -> int: return tops[ahead]) == [0, 0, 1, 1, 2, 2], "up, towards %s: three solid steps, 50 cm by 1 m, beyond the player (%s)" % [way, str(tops)])
	# Clic après clic, il continue.
	var flat := Flat.new()
	for click in 3:
		for cell in _made(Shapes.STAIRS_UP, flat, 1):
			flat.filled[cell] = true
	var whole := Flat.new()
	for cell in _made(Shapes.STAIRS_UP, whole, 3):
		whole.filled[cell] = true
	check(flat.filled.size() == 24 and flat.filled.keys().all(func(cell: Vector3i) -> bool: return whole.filled.has(cell)), "one step three times: the same stairs as three at once")
	# Un creux dessous : comblé.
	flat = Flat.new()
	flat.edge = -3
	flat.hole = 3
	var cells := _made(Shapes.STAIRS_UP, flat, 3)
	check(cells.size() > 24 and low_of(cells).y == -3, "a hollow ahead: the steps go down to the ground")
	# Descendre : rien sur du plat ; au bord d'un trou, à partir du bord.
	check(_made(Shapes.STAIRS_DOWN, Flat.new(), 3).is_empty(), "down, on flat ground: nothing")
	flat.edge = -4
	cells = _made(Shapes.STAIRS_DOWN, flat, 2)
	check(not cells.is_empty() and high_of(cells).y == -2 and high_of(cells).z < -3 and low_of(cells).y == -3 and cells.all(func(cell: Vector3i) -> bool: return flat.density(cell) < 0.0), "down, from the edge of a hole: the first step is one lower (%s)" % str(cells))
	parts += 1

# --- Dans une partie ---

func _open() -> void:
	root.size = Vector2i(1280, 720)
	app = load("res://scenes/main.tscn").instantiate()
	app.settings = Settings.new(folder.path_join("reglages.json"))
	app.catalog = Catalog.new(folder.path_join("mondes.json"))
	app.catalog.worlds.append({"id": "73", "name": "Pinceau", "seed": 73})
	root.add_child(app)
	current_scene = app
	await frames(2)
	await _enter()
	parts += 1

func _enter() -> void:
	app.open_world("73")
	world = app.active_world
	await frames(60)
	world.finish_terrain()
	player = world.player
	player.set_physics_process(false)
	right = player.gestures.right
	ground = world.terrain_pieces.values().filter(func(piece: Variant) -> bool: return is_instance_valid(piece))[0]

# Un endroit neuf, plat : tout ce qui est au-dessus de y = 0 est vide, dessous plein. Le joueur y regarde vers -z.
var _spot := 0

func fresh_place() -> Vector3:
	_spot += 1
	var middle := Vector3i(8 + (_spot % 5) * 16, 0, 30 + (_spot / 5) * 21)
	for x in range(-7, 8):
		for z in range(-13, 6):
			for y in range(-3, 9):
				# Seulement ce qui change : le monde garde un nombre limité de points sculptés.
				var point := middle + Vector3i(x, y, z)
				if (world.terrain.density(point) > 0.0) != (y <= 0):
					world.terrain.set_density(point, 0.5 if y <= 0 else -0.5, SmoothTerrain.DIRT)
	# Rien de l'essai d'avant ne tombe encore.
	world.settle_all()
	var at := Vector3(middle) * SmoothTerrain.STEP + Vector3(0.0, 0.25, 0.0)
	player.global_position = at
	player.rotation = Vector3.ZERO
	player.camera.position = Vector3(0.0, 1.6, 0.0)
	player.camera.rotation = Vector3(-0.6, 0.0, 0.0)
	player.brush = 0
	player.brush_size = 0
	player.gestures.set_auto()
	player.forget_corners()
	return at

func aim(at: Vector3, normal := Vector3.UP) -> Dictionary:
	if not is_instance_valid(ground):
		ground = world.terrain_pieces.values().filter(func(piece: Variant) -> bool: return is_instance_valid(piece))[0]
	return {"collider": ground, "position": at, "normal": normal}

func hold(kind: int, many := 0) -> void:
	world.set_game_mode(Inventory.SURVIVAL if many > 0 else Inventory.CREATIVE)
	for index in Inventory.BAR_SIZE:
		world.inventory._store().bar[index] = {}
	var id: String = {SmoothTerrain.DIRT: "terre", SmoothTerrain.SAND: "sable", SmoothTerrain.STONE: "pierre"}[kind]
	world.inventory._store().bar[0] = {"objet": id, "nombre": many} if many > 0 else {"objet": id}
	world.inventory.select(0)
	world.apply_held()

# Les sous-cellules pleines ici, avant et après.
func full() -> Dictionary:
	var made := {}
	for point: Vector3i in world.terrain.changes:
		if world.terrain.changes[point] > 0.0:
			made[point] = true
	return made

func added(before: Dictionary) -> Array:
	return full().keys().filter(func(point: Vector3i) -> bool: return not before.has(point))

static func same(a: Array, b: Array) -> bool:
	return a.size() == b.size() and a.all(func(point: Vector3i) -> bool: return point in b)

# Sans forme : le même geste qu'avant (gesture_points), aux trois tailles.
func _simple() -> void:
	hold(SmoothTerrain.DIRT)
	for index in 3:
		var at := fresh_place()
		player.brush_size = index
		var hit := aim(at + Vector3(0.0, 0.0, -1.5))
		var wanted: Array = world.gesture_points(world.place_center(hit), Vector3.UP, world.SIZE_CELLS[index])
		var before := full()
		check(not world.places_shape() and same(world.aim_box(hit).cells, wanted) and not world.aim_box(hit).has("ghost"), "size %d: the outline of before" % index)
		check(world.place_target(hit, SmoothTerrain.DIRT) and same(added(before), wanted), "size %d: the gesture of before (%d)" % [index, wanted.size()])
	parts += 1

func _place() -> void:
	hold(SmoothTerrain.DIRT)
	var forms := {
		"cube": func() -> void: right.set_shape(Shapes.CUBE); right.set_size("cote", 3),
		"box": func() -> void: right.set_shape(Brush.BOX); right.set_box(Vector3i(6, 4, 1)),
		"turned and moved box": func() -> void: right.set_shape(Brush.BOX); right.set_box(Vector3i(1, 2, 4)); right.turn(1, 0); right.set_offset("avant", 1, false),
		"stairs up": func() -> void: right.set_shape(Shapes.STAIRS_UP); right.set_size("marches", 2),
	}
	for name: String in forms:
		var at := fresh_place()
		forms[name].call()
		var hit := aim(at + Vector3(0.0, 0.0, -2.0))
		world.aim_key = ""
		world._update_aim_box(hit, true)
		var shown: Array = world.aim_shown.get("cells", []).duplicate()
		var before := full()
		check(world.aim_shown.get("gesture") == "poser" and world.ghost.visible and shown.size() == right.volume(), "%s: its whole shape is shown (%d)" % [name, shown.size()])
		check(world.place_target(hit, SmoothTerrain.DIRT) and same(added(before), shown), "%s: exactly what was shown is placed" % name)
		if name == "stairs up":
			var stairs := shown
			world.settle_all()
			check(stairs.all(func(point: Vector3i) -> bool: return world.terrain.density(point) > 0.0), "two steps of earth hold (1 m)")
	# Trop grand : en rouge, rien ne se pose.
	var at := fresh_place()
	right.set_shape(Shapes.CUBE)
	right.set_size("cote", 13)
	var hit := aim(at + Vector3(0.0, 0.0, -2.0))
	world._update_aim_box(hit, true)
	var before := full()
	check(world.aim_shown.gesture == "trop_grand" and world.ghost.visible and not world.place_target(hit, SmoothTerrain.DIRT) and added(before).is_empty() and world.notice.contains("%d au plus" % Brush.CREATIVE_LIMIT), "too big: red, the click does nothing and says why (%s)" % world.notice)
	world._update_aim_box(hit, false)
	check(not world.ghost.visible, "mouse free: nothing left in the air")
	# B + molette : la forme du clic droit, pas celle du gauche ; sans matière en main, le contraire.
	right.set_size("cote", 2)
	player.cycle_size(1)
	check(right.size() == Vector3i.ONE * 3 and player.gestures.size() == Vector3i.ONE and player.brush_size == 0 and world.notice == "Taille de la pose : 3 × 3 × 3 (27)", "B + wheel, matter in hand: the shape to place (%s)" % world.notice)
	player.selected_type = -1
	player.cycle_size(1)
	check(right.size() == Vector3i.ONE * 3 and player.gestures.size() == Vector3i(2, 1, 1), "bare hands: the left click's")
	# Descendre sans vide : dit pourquoi.
	hold(SmoothTerrain.DIRT)
	right.set_shape(Shapes.STAIRS_DOWN)
	check(not world.place_target(hit, SmoothTerrain.DIRT) and world.notice.contains("vide"), "stairs down on flat ground: says why (%s)" % world.notice)
	# Le sable garde sa pente.
	at = fresh_place()
	hold(SmoothTerrain.SAND)
	right.set_shape(Brush.BOX)
	right.set_box(Vector3i(1, 8, 1))
	world.place_target(aim(at + Vector3(0.0, 0.0, -2.0)), SmoothTerrain.SAND)
	world.settle_all()
	var column: Vector3i = world.place_center(aim(at + Vector3(0.0, 0.0, -2.0)))
	check(world.terrain.density(column + Vector3i(0, 7, 0)) <= 0.0, "a tower of sand falls, as before")
	parts += 1

func _on_player() -> void:
	hold(SmoothTerrain.DIRT)
	var at := fresh_place()
	right.set_shape(Shapes.CUBE)
	right.set_size("cote", 5)
	var before := full()
	world.place_target(aim(at + Vector3(0.0, 0.0, -0.3)), SmoothTerrain.DIRT)
	var made := added(before)
	check(made.size() > 80 and made.size() < 125 and not made.any(world._inside_player), "a big cube around the player: never on them (%d)" % made.size())
	var range_of: Array = world._player_cells()
	var wrong := 0
	for x in range(-4, 5):
		for y in range(-3, 8):
			for z in range(-4, 5):
				var point := SmoothTerrain.point_of(at) + Vector3i(x, y, z)
				if world._inside_player(point) != (point == point.clamp(range_of[0], range_of[1])):
					wrong += 1
	check(wrong == 0, "the player's sub-cells, the same everywhere (%d wrong)" % wrong)
	parts += 1

func _survival() -> void:
	var at := fresh_place()
	hold(SmoothTerrain.DIRT, 5)
	var hit := aim(at + Vector3(0.0, 0.0, -2.0))
	right.set_shape(Brush.BOX)
	right.set_box(Vector3i(2, 1, 1))
	check(world.place_limit() == 2 and world.place_target(hit, SmoothTerrain.DIRT) and Inventory.count(world.inventory.held()) == 3, "Survival: one handful each (%d left)" % Inventory.count(world.inventory.held()))
	right.set_box(Vector3i(2, 2, 1))
	check(world.place_too_big() and not world.place_target(hit, SmoothTerrain.DIRT) and Inventory.count(world.inventory.held()) == 3, "4 by hand: too big, nothing is lost")
	# L'outil en pierre dans l'autre main.
	world.inventory._store().bar[1] = {"objet": "pioche_pierre", "pile": [{"usure": 100.0}]}
	at = fresh_place()
	hit = aim(at + Vector3(0.0, 0.0, -2.0))
	right.set_shape(Brush.BOX)
	right.set_box(Vector3i(2, 2, 2))
	check(world.place_limit() == 8 and not world.place_too_big(), "a stone tool in the other hand: 8")
	world.notice = ""
	world.aim_key = ""
	world._update_aim_box(hit, true)
	var shown: Array = world.aim_shown.cells.duplicate()
	check(shown.size() == 3 and shown.all(func(point: Vector3i) -> bool: return point.y == shown[0].y) and world.notice.contains("8 poignées, 3 en main"), "3 in hand for 8: said before, and only its foot is shown (%s)" % world.notice)
	var before := full()
	check(world.place_target(hit, SmoothTerrain.DIRT) and same(added(before), shown) and world.inventory.held().is_empty(), "never more than what the hand holds")
	# Une marche à la main : en deux clics.
	at = fresh_place()
	hold(SmoothTerrain.DIRT, 6)
	hit = aim(at + Vector3(0.0, 0.0, -2.0))
	right.set_shape(Shapes.STAIRS_UP)
	before = full()
	var counts := []
	for click in 2:
		world.place_target(hit, SmoothTerrain.DIRT)
		counts.append(added(before).size())
	check(counts == [2, 4] and Inventory.count(world.inventory.held()) == 2, "one step by hand: two clicks (%s)" % str(counts))
	parts += 1

# --- « Matières différentes » (#504) ---

# La barre : {case: [objet, nombre]} ; un objet sans nombre : une pile d'un seul.
func fill_bar(slots: Dictionary, chosen: int) -> void:
	hold(SmoothTerrain.DIRT, 1)
	for index: int in Inventory.BAR_SIZE:
		var there: Array = slots.get(index, [])
		world.inventory._store().bar[index] = {} if there.is_empty() else ({"objet": there[0], "nombre": there[1]} if there.size() == 2 else {"objet": there[0], "pile": [{"usure": 100.0}]})
	world.inventory.select(chosen)
	world.apply_held()

func left_in(index: int) -> int:
	return Inventory.count(world.inventory.item("bar", index))

func matters(points: Array) -> Array:
	return points.map(func(point: Vector3i) -> int: return world.terrain.materials.get(point, -1))

func _mixed() -> void:
	const DIRT := SmoothTerrain.DIRT
	const STONE := SmoothTerrain.STONE
	const SAND := SmoothTerrain.SAND
	# L'exemple de l'utilisateur : 50 sous-cellules, 10 terres, puis de la pierre.
	var made := {"cells": Shapes.placed(Vector3i.ZERO, Vector3.UP, Vector3.FORWARD, Vector3i(5, 2, 5), Vector3i.FORWARD), "kinds": [], "used": {}}
	world._share_matter(made, [[0, DIRT, 10], [2, STONE, 64]])
	check(made.used == {0: 10, 2: 40} and made.kinds.slice(0, 10) == made.kinds.slice(0, 10).map(func(_kind: int) -> int: return DIRT) and made.kinds.count(STONE) == 40, "50 cells, 10 of earth: 10 of earth, then 40 of stone")
	var at := fresh_place()
	var row := {0: ["terre", 3], 1: ["pioche_pierre"], 2: ["pierre", 2], 3: ["pomme"], 5: ["sable", 2]}
	fill_bar(row, 0)
	check(world.inventory.matter_slots() == [0, 2, 5], "the row: the chosen slot, then to the right; a tool, an apple and an empty slot are skipped (%s)" % str(world.inventory.matter_slots()))
	fill_bar(row, 5)
	check(world.inventory.matter_slots() == [5, 0, 2], "at the end of the row, back to the first slot, once (%s)" % str(world.inventory.matter_slots()))
	fill_bar(row, 2)
	check(world.inventory.matter_slots() == [2, 5, 0], "from the middle too")
	# Sept poignées en tout pour huit sous-cellules.
	fill_bar(row, 5)
	right.set_shape(Brush.BOX)
	right.set_box(Vector3i(2, 2, 2))
	var hit := aim(at + Vector3(0.0, 0.0, -2.0))
	check(world.gesture_placed(hit, SAND).cells.size() == 2, "Same matter: only what the hand holds")
	right.set_mixes(true)
	world.notice = ""
	world.aim_key = ""
	world._short_told = 0
	world._update_aim_box(hit, true)
	var shown: Dictionary = world.aim_shown.duplicate(true)
	check(shown.cells.size() == 7 and shown.kinds.count(SAND) == 2 and shown.kinds.count(DIRT) == 3 and shown.kinds.count(STONE) == 2 and world.notice.contains("8 poignées, 7 en tout"), "8 cells, 7 handfuls in all: said before (%s, %s)" % [str(shown.kinds), world.notice])
	var order := {SAND: 0, DIRT: 1, STONE: 2}
	var sorted := range(7)
	sorted.sort_custom(func(a: int, b: int) -> bool: return shown.cells[a].y < shown.cells[b].y or shown.cells[a].y == shown.cells[b].y and a < b)
	check(range(1, 7).all(func(index: int) -> bool: return order[shown.kinds[sorted[index]]] >= order[shown.kinds[sorted[index - 1]]]), "from the bottom up: the chosen slot first, then the next ones")
	var before := full()
	check(world.place_target(hit, player.selected_type) and same(added(before), shown.cells) and matters(shown.cells) == shown.kinds, "placed: the same cells of the same matters as the outline (%s)" % str(matters(shown.cells)))
	check([0, 2, 5].all(func(index: int) -> bool: return left_in(index) == 0) and left_in(3) == 1 and left_in(1) == 1, "exactly these handfuls; the tool and the apple stay")
	# La gravité, matière par matière : rien ne se perd, rien ne se crée.
	world.settle_all()
	var now := added(before)
	check(now.size() == 7 and matters(now).count(SAND) == 2 and matters(now).count(DIRT) == 3 and matters(now).count(STONE) == 2 and shown.cells.all(func(point: Vector3i) -> bool: return world.terrain.materials.get(point) != STONE or world.terrain.density(point) > 0.0), "sand, earth and stone settle: nothing lost, stone doesn't fall")
	# Une tour : le sable du bas s'étale, la terre retombe ; toujours les mêmes quantités.
	at = fresh_place()
	fill_bar({0: ["sable", 3], 1: ["hache_pierre"], 2: ["terre", 3], 3: ["pierre", 2]}, 0)
	right.set_shape(Brush.BOX)
	right.set_box(Vector3i(1, 8, 1))
	right.set_mixes(true)
	before = full()
	check(world.place_target(aim(at + Vector3(0.0, 0.0, -2.0)), player.selected_type) and matters(added(before)).size() == 8, "a tower of three matters")
	var tower := added(before)
	world.settle_all()
	now = added(before)
	check(not same(now, tower) and now.size() == 8 and matters(now).count(SAND) == 3 and matters(now).count(DIRT) == 3 and matters(now).count(STONE) == 2 and tower.filter(func(point: Vector3i) -> bool: return world.terrain.materials.get(point) == STONE).size() == 2, "its sand spreads, its earth comes down, its stone stays, nothing is lost")
	# Clic après clic : la case épuisée, la main tient la suivante.
	at = fresh_place()
	fill_bar({0: ["terre", 3], 1: ["hache_pierre"], 2: ["pierre", 20]}, 0)
	right.set_shape(Brush.BOX)
	right.set_box(Vector3i(2, 2, 2))
	right.set_mixes(true)
	hit = aim(at + Vector3(0.0, 0.0, -2.0))
	world.place_target(hit, player.selected_type)
	check(left_in(0) == 0 and left_in(2) == 15 and world.inventory.selected() == 2 and player.selected_type == STONE, "the tool's limit holds (8), and the hand goes on with the next slot (%d left)" % left_in(2))
	hit = aim(at + Vector3(2.0, 0.0, -2.0))
	check(world.place_target(hit, player.selected_type) and left_in(2) == 7, "the next click goes on")
	# Sans forme : ses trois tailles aussi.
	at = fresh_place()
	fill_bar({0: ["terre", 1], 1: ["sable", 5]}, 0)
	player.brush_size = 2
	right.set_mixes(true)
	hit = aim(at + Vector3(0.0, 0.0, -2.0))
	before = full()
	check(right.is_auto() and world.places_shape() and world.place_target(hit, player.selected_type) and added(before).size() == 4 and left_in(1) == 2, "without a shape: size 4, 1 of earth then 3 of sand")
	# La même matière dans deux cases ; un objet en main : posé, comme avant.
	at = fresh_place()
	fill_bar({0: ["terre", 1], 1: ["terre", 5]}, 0)
	right.set_shape(Brush.BOX)
	right.set_box(Vector3i(2, 1, 1))
	right.set_mixes(true)
	check(world.place_target(aim(at + Vector3(0.0, 0.0, -2.0)), player.selected_type) and left_in(0) == 0 and left_in(1) == 4, "the same matter in two slots")
	fill_bar({0: ["pomme"], 1: ["terre", 5]}, 0)
	before = full()
	world.place_target(aim(at + Vector3(0.0, 0.0, -3.0)), player.selected_type)
	check(added(before).is_empty() and left_in(1) == 5, "an apple in hand: no matter is placed")
	# En Créatif : une seule matière, rien ne s'épuise.
	hold(DIRT)
	world.inventory._store().bar[1] = {"objet": "pierre"}
	at = fresh_place()
	right.set_shape(Brush.BOX)
	right.set_box(Vector3i(4, 4, 4))
	right.set_mixes(true)
	before = full()
	check(not world.mixes_matter() and world.place_target(aim(at + Vector3(0.0, 0.0, -2.5)), DIRT) and matters(added(before)).count(DIRT) == 64, "Creative: only the matter in hand")
	check(not player.gestures.is_plain(), "this choice makes a brush of one's own")
	player.gestures.set_auto()
	check(not right.mixes() and player.gestures.is_plain(), "Auto: the same matter again")
	parts += 1

# La plus grande forme du Créatif.
func _heavy() -> void:
	hold(SmoothTerrain.STONE)
	var at := fresh_place()
	right.set_shape(Brush.BOX)
	right.set_box(Vector3i(16, 16, 8))
	var before := full()
	check(world.place_target(aim(at + Vector3(0.0, 0.0, -2.0)), SmoothTerrain.STONE) and added(before).size() == Brush.CREATIVE_LIMIT and not world._spread.is_empty(), "the biggest shape: its surfaces are made over several frames (%d, %s)" % [added(before).size(), world.notice])
	var placed := added(before)
	world.settle_all()
	check(world._spread.is_empty() and placed.all(func(point: Vector3i) -> bool: return world.terrain.density(point) > 0.0), "and they are all there")
	# Son contour : exact ; calculé, puis dessiné à l'image d'après ; disparu tout de suite avec la visée.
	at = fresh_place()
	right.set_shape(Brush.BOX)
	right.set_box(Vector3i(16, 16, 8))
	var hit := aim(at + Vector3(0.0, 0.0, -2.0))
	world._show_ghost({})
	world._update_aim_box(hit, true)
	check(world.aim_shown.cells.size() == Brush.CREATIVE_LIMIT and not world.ghost.visible, "its outline: computed first")
	world._update_aim_box(hit, true)
	check(world.ghost.visible and world.ghost.mesh.get_aabb().is_equal_approx(world.aim_shown.aabb), "drawn in the next picture")
	var faces := PackedVector3Array()
	world._ghost_cells(world.aim_shown.cells, faces, PackedVector3Array(), [], PackedColorArray())
	check(faces.size() == (16 * 16 + 16 * 8 + 16 * 8) * 2 * 6, "only the faces outside (%d)" % (faces.size() / 6))
	world.aim_key = ""
	world._update_aim_box(hit, true)
	world._update_aim_box(hit, false)
	check(not world.ghost.visible and not world._ghost_waits, "no aim any more: gone at once")
	# Un mur de sable de cette taille met longtemps à tomber : il se redessine en descendant, pas seulement à la fin.
	hold(SmoothTerrain.SAND)
	check(world.place_target(hit, SmoothTerrain.SAND), "a wall of sand as big (%s)" % world.notice)
	var redrawn := 0
	for picture in 200:
		var edits: int = world.terrain_edits
		world._settle_terrain(0.05)
		redrawn += int(world.terrain_edits != edits and not world.terrain.unstable.is_empty())
	check(redrawn >= 2, "it is seen coming down (%d times)" % redrawn)
	var played: float = world.autosave_time
	world.autosave_time = world.AUTOSAVE_SECONDS + 1.0
	var early: bool = world._save_due(0.0)
	world.autosave_time = world.AUTOSAVE_SECONDS + world.FALL_SAVE_WAIT + 1.0
	check(not early and world._save_due(0.0), "the world is saved when it has come down, or 45 s later at most")
	world.autosave_time = played
	world.settle_all()
	at = fresh_place()
	right.set_shape(Brush.BOX)
	right.set_box(Vector3i(16, 16, 8))
	hit = aim(at + Vector3(0.0, 0.0, -2.0))
	hold(SmoothTerrain.STONE)
	# La limite du terrain sculpté : rien à moitié fait, et le jeu dit pourquoi ; en Survie, rien de pris dans la main.
	var filler := []
	for index in SmoothTerrain.MAX_CHANGES - world.terrain.changes.size() - 1:
		filler.append(Vector3i(100000 + index, 0, 0))
		world.terrain.changes[filler[-1]] = -1.0
	var many: int = world.terrain.changes.size()
	var props: int = world.terrain.supports.size()
	check(not world.place_target(hit, SmoothTerrain.STONE) and world.terrain.changes.size() == many and world.notice.contains("ce monde : 1,"), "no room left in the world: nothing at all is placed, and why (%s)" % world.notice)
	player.gestures.set_shape(Brush.BOX)
	player.gestures.set_box(Vector3i(8, 8, 4))
	world.notice = ""
	world.inventory._store().bar[0] = {}
	world.apply_held()
	check(not world.sculpt(hit, false) and world.terrain.changes.size() == many and world.notice.contains("Limite du terrain"), "nothing dug either (%s)" % world.notice)
	hold(SmoothTerrain.STONE, 9)
	for shape: String in [Brush.BOX, ""]:
		player.gestures.set_auto()
		player.brush_size = 1
		if not shape.is_empty():
			right.set_shape(shape)
			right.set_box(Vector3i(2, 1, 1))
		world.notice = ""
		check(not world.place_target(hit, SmoothTerrain.STONE) and world.terrain.changes.size() == many and world.terrain.supports.size() == props and Inventory.count(world.inventory.held()) == 9 and world.notice.contains("Limite du terrain"), "Survival: nothing placed, nothing taken from the hand (%s)" % world.notice)
	for point: Vector3i in filler:
		world.terrain.changes.erase(point)
	hold(SmoothTerrain.STONE)
	parts += 1

# Sur un rocher (une boîte d'essai) : la forme descend jusqu'à lui et s'y appuie ; à côté, elle tombe.
func _on_rock() -> void:
	hold(SmoothTerrain.DIRT)
	var results := []
	for shaped in [false, true]:
		var at := fresh_place()
		var rock := StaticBody3D.new()
		var form := CollisionShape3D.new()
		form.shape = BoxShape3D.new()
		form.shape.size = Vector3(1.6, 1.0, 1.6)
		rock.add_child(form)
		rock.add_to_group("rocks")
		world.add_child(rock)
		rock.global_position = at + Vector3(0.0, 0.1, -2.5)
		await frames(3)
		if shaped:
			right.set_shape(Brush.BOX)
			right.set_box(Vector3i.ONE)
		var hit := {"collider": rock, "position": at + Vector3(0.0, 0.6, -2.5), "normal": Vector3.UP}
		var shown: Array = world.gesture_placed(hit, SmoothTerrain.DIRT).cells
		var before := full()
		# Refusé (limite du terrain sculpté) : pas d'appui oublié sur le rocher.
		var props: Dictionary = world.terrain.supports.duplicate()
		var filler := range(SmoothTerrain.MAX_CHANGES - world.terrain.changes.size()).map(func(index: int) -> Vector3i: return Vector3i(100000 + index, 0, 0))
		for point: Vector3i in filler:
			world.terrain.changes[point] = -1.0
		check(not world.place_target(hit, SmoothTerrain.DIRT) and world.terrain.supports == props, "no room left in the world: nothing at all on the rock (%s)" % world.notice)
		for point: Vector3i in filler:
			world.terrain.changes.erase(point)
		check(world.place_target(hit, SmoothTerrain.DIRT) and (not shaped or same(added(before), shown)), "on a rock: placed%s (%d)" % [" as shown" if shaped else "", added(before).size()])
		world.settle_all()
		var here := SmoothTerrain.point_of(at)
		results.append(added(before).map(func(point: Vector3i) -> Vector3i: return point - here))
		rock.queue_free()
		await frames(2)
	check(not results[0].is_empty() and same(results[0], results[1]), "and it holds there like without a shape (%s)" % str(results))
	parts += 1

func press(name: String, pressed := true) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = name
	event.pressed = pressed
	return event

# Regarder un point du sol, avec la vraie visée.
func gaze(spot: Vector3) -> void:
	player.camera.look_at(spot)
	await frames(2)

func _mouse() -> void:
	hold(SmoothTerrain.DIRT)
	var at := fresh_place()
	world._refresh_terrain(range(-7, 8).map(func(x: int) -> Vector3i: return SmoothTerrain.point_of(at) + Vector3i(x, 0, -4)))
	await frames(8)
	world.open_action_menu(true)
	check(world.brush_menu.right_tab, "the panel can open on the right click")
	world.brush_menu._by_mouse(player.ZONE)
	await gaze(at + Vector3(-0.6, 0.0, -1.6))
	check(player.picking and player.picking_right and not world.brush_open, "the zone, for the right click")
	player.corner_input(press("place_block"))
	await gaze(at + Vector3(0.9, 0.0, -2.6))
	player.step_corners()
	var cells: Array = player.corner_cells(true).duplicate()
	check(cells.size() > 4 and player.corner_cells().is_empty() and world.notice.begins_with("Clic droit"), "held and dragged: from corner to corner, only for this click (%d, %s)" % [cells.size(), world.notice])
	check(world.aim_box({}).gesture == "poser" and cells.all(func(point: Vector3i) -> bool: return world.terrain.density(point) <= 0.0), "in the air in front of the ground, in blue")
	player._input(press("place_block", false))
	check(not player.picking and world.brush_open and world.brush_menu.right_tab and right.form() == Brush.BOX and right.volume() == cells.size() and player.gestures.is_auto(), "released: the right click has this box, its tab is back (%s)" % right.size())
	world.close_brush_menu()
	var before := full()
	check(world.gesture_cells(aim(at + Vector3(0.0, 0.0, -3.0))).size() == 1, "the left click doesn't use it")
	world.place_target(aim(at + Vector3(0.0, 0.0, -3.5)), SmoothTerrain.DIRT)
	check(same(added(before), cells) and player.corner_cells(true).is_empty(), "the first gesture fills the zone, then it is forgotten")
	# Annuler : le clic gauche.
	world.open_action_menu(true)
	world.brush_menu._by_mouse(player.ZONE)
	player.corner_input(press("break_block"))
	check(not player.picking and world.brush_open and world.brush_menu.right_tab, "a left click cancels")
	world.close_brush_menu()
	# Le sens.
	at = fresh_place()
	world._refresh_terrain(range(-7, 8).map(func(x: int) -> Vector3i: return SmoothTerrain.point_of(at) + Vector3i(x, 0, -4)))
	await frames(8)
	right.set_shape(Brush.BOX)
	right.set_box(Vector3i(1, 1, 3))
	world.open_action_menu(true)
	world.brush_menu._by_mouse(player.DIRECTION)
	var first := at + Vector3(0.0, 0.0, -1.7)
	await gaze(first)
	player.corner_input(press("place_block"))
	for way: Vector3i in [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.BACK, Vector3i.FORWARD]:
		await gaze(player._corner_hit.position + Vector3(way) * 0.6)
		player.step_corners()
		var line: Array = player.corner_cells(true)
		check(line.size() == 3 and line[-1] - line[0] == way * 2, "dragged to %s: the shape goes there (%s)" % [way, str(line)])
	await gaze(player._corner_hit.position)
	player._input(press("place_block", false))
	check(right.turns() == Vector2i.ZERO and world.brush_open, "back to the first point: not turned")
	world.close_brush_menu()
	parts += 1

# Aplanir, lisser et manger ne regardent pas la forme ; une plante, un objet : comme avant.
func _other_actions() -> void:
	var results := []
	for shaped in [false, true]:
		for action in [1, 2]:
			hold(SmoothTerrain.DIRT)
			var at := fresh_place()
			var bump := SmoothTerrain.point_of(at) + Vector3i(0, 1, -4)
			for x in range(-4, 5):
				for y in range(-5, 5):
					for z in range(-4, 5):
						world.terrain.set_density(bump + Vector3i(x, y, z), 0.5 if y < 0 else -0.5, SmoothTerrain.DIRT)
			world.terrain.set_density(bump, 0.5, SmoothTerrain.DIRT)
			if shaped:
				right.set_shape(Shapes.CUBE)
				right.set_size("cote", 4)
			player.brush = action
			player.brush_size = 1
			var before: Dictionary = world.terrain.changes.duplicate()
			var done: bool = world.place_target(aim(at + Vector3(0.0, 0.3 if action == 2 else 0.0, -2.0)), SmoothTerrain.DIRT)
			var changed := {}
			for point: Vector3i in world.terrain.changes:
				if before.get(point) != world.terrain.changes[point]:
					changed[point - bump] = snappedf(world.terrain.changes[point], 0.001)
			results.append([done, changed])
	check(results[0] == results[2] and results[1] == results[3] and results[0][0] and results[1][0], "Flatten and Smooth: the same with or without a shape")
	player.brush = 3
	check(not world.place_target(aim(player.global_position + Vector3(0.0, 0.0, -2.0)), SmoothTerrain.DIRT), "Eat places nothing")
	player.brush = 0
	var at := fresh_place()
	hold(SmoothTerrain.DIRT, 2)
	right.set_shape(Shapes.CUBE)
	world.inventory._store().bar[0] = {"objet": "charbon", "poids": 125.0}
	world.apply_held()
	var before := full()
	var there: int = world.ground.entries.size()
	check(world.place_target(aim(at + Vector3(0.0, 0.0, -2.0)), player.selected_type) and world.ground.entries.size() == there + 1 and added(before).is_empty(), "an item is put down as before, shape or not")
	parts += 1

func _tab() -> void:
	hold(SmoothTerrain.DIRT)
	fresh_place()
	player.gestures.set_auto()
	world.open_action_menu()
	await frames(4)
	var menu: Control = world.brush_menu
	var places := {}
	for id: String in ["cube", "tourner_gauche", "pieds", "remettre"]:
		places[id] = menu.tiles[id].is_visible_in_tree()
	menu.show_tab(true)
	await frames(2)
	check(places.keys().all(func(id: String) -> bool: return places[id] and menu.tiles[id].is_visible_in_tree()) and menu.tiles.auto.is_visible_in_tree() and menu.tiles.nouveau.is_visible_in_tree(), "the right-click tab: shapes, turning, placing, brushes and folders, like the left one")
	check(["creuser", "recuperer", "jeter", "tout", "meme_matiere"].all(func(id: String) -> bool: return not menu.tiles[id].is_visible_in_tree()), "without what means nothing when placing")
	check(menu.tiles.pave.button_pressed and not menu.tiles.has("taille_0") and menu.steppers.largeur.number.text == "1" and right.is_auto(), "nothing chosen: its size of today is in the numbers, no tiles of its own for it")
	menu.tiles.escalier_monte.pressed.emit()
	check(right.form() == Shapes.STAIRS_UP and player.gestures.form() == Brush.BOX and menu.tiles.escalier_monte.button_pressed and not menu.tiles.pave.button_pressed, "a shape: for this click only")
	check(menu.steppers.marches.row.visible and menu.steppers.hauteur.number.text == "–" and menu.tiles.hauteur_plus.disabled and menu.tiles.hauteur_reste.disabled and menu.view.cells.size() == right.volume(), "stairs: their steps, no height, and the drawing shows what is placed")
	menu.tiles.marches_reste.pressed.emit()
	check(right.sizes().marches == 30 and menu.limit_label.text == "1860 / 2048", "the biggest number of steps (%s)" % menu.limit_label.text)
	menu.show_tab(false)
	check(menu.tiles.pave.button_pressed and menu.limit_label.text == "1 / 2048", "back to the left tab: its own shape")
	menu.show_tab(true)
	menu.tiles.auto.pressed.emit()
	player.cycle_size(1)
	menu.refresh()
	check(right.is_auto() and player.brush_size == 1 and menu.tiles.pave.button_pressed and menu.steppers.largeur.number.text == "2" and menu.steppers.profondeur.number.text == "1" and menu.limit_label.text == "2 / 2048", "Auto, B + wheel: the sizes of before, in the numbers")
	menu.tiles.hauteur_plus.pressed.emit()
	check(not right.is_auto() and right.size() == Vector3i(2, 2, 1), "a number touched: from that size on (%s)" % right.size())
	# Aplanir et Lisser : une largeur, celle du geste (world_terrain.gd), et rien d'autre.
	menu.tiles.cube.pressed.emit()
	player.brush_size = 0
	for action in [1, 2]:
		menu.tiles["droit_%d" % action].pressed.emit()
		check(menu.steppers.largeur_ronde.row.visible and not menu.steppers.cote.row.visible and not menu.steppers.largeur.row.visible and menu.tiles.souris_zone.disabled and menu.tiles.largeur_ronde_moins.disabled, "%s: a width instead of the sizes of the shape" % Array(menu.RIGHT[action])[0])
		for index in 3:
			var wide := _round_width(action, index)
			check(player.brush_size == index and menu.steppers.largeur_ronde.number.text == str(wide) and menu.steppers.largeur_ronde.real.text == " · " + menu.meters(wide) and menu.view.dims == Vector3i(wide, 1, wide), "%s, size %d: the number is what the gesture changes (%d)" % [Array(menu.RIGHT[action])[0], index, wide])
			if index < 2:
				menu.tiles.largeur_ronde_plus.pressed.emit()
		check(menu.tiles.largeur_ronde_plus.disabled and not right.is_auto() and menu._shape_groups[0].modulate.a < 1.0, "three widths, the shape waits for Place")
		menu.tiles.largeur_ronde_moins.pressed.emit()
		menu.tiles.largeur_ronde_moins.pressed.emit()
	menu.tiles.droit_0.pressed.emit()
	check(menu.steppers.cote.row.visible and not menu.steppers.largeur_ronde.row.visible, "Place: the shape again")
	# En Survie : ce que tient la main.
	world.close_brush_menu()
	hold(SmoothTerrain.DIRT, 3)
	world.open_action_menu(true)
	await frames(2)
	check(menu.held_label.visible and menu.held_label.text == "en main : 3" and menu.limit_label.text == "1 / 2", "Survival: what the hand holds (%s, %s)" % [menu.held_label.text, menu.limit_label.text])
	# « Matières différentes ».
	check(menu.tiles.matiere_en_main.button_pressed and menu.tiles.matieres_differentes.is_visible_in_tree() and not menu.tiles.matieres_differentes.disabled, "Survival: Same matter at first")
	world.inventory._store().bar[2] = {"objet": "pierre", "nombre": 4}
	menu.tiles.matieres_differentes.pressed.emit()
	check(right.mixes() and menu.tiles.matieres_differentes.button_pressed and menu.held_label.text == "en tout : 7", "Different matters: the whole row counts (%s)" % menu.held_label.text)
	menu.show_tab(false)
	check(not menu.tiles.matieres_differentes.is_visible_in_tree() and menu.tiles.meme_matiere.is_visible_in_tree(), "only in the right-click tab")
	world.close_brush_menu()
	hold(SmoothTerrain.DIRT)
	world.open_action_menu(true)
	await frames(2)
	check(menu.tiles.matieres_differentes.disabled and menu.tiles.matiere_en_main.button_pressed and menu.tiles.matieres_differentes.tooltip_text.contains("Créatif"), "Creative: greyed, with a word")
	world.close_brush_menu()
	parts += 1

# La largeur que change vraiment le geste d'Aplanir ou de Lisser, sur un sol tout en bosses.
func _round_width(action: int, index: int) -> int:
	var was: Vector3 = player.global_position
	var form: Dictionary = right.current.duplicate(true)
	var at := fresh_place()
	var middle := SmoothTerrain.point_of(at) + Vector3i(0, 0, -4)
	for x in range(-6, 7):
		for z in range(-6, 7):
			for y in range(-3, 4):
				var full_here := y < 1 if action == 1 else posmod(x + y + z, 2) == 0
				world.terrain.set_density(middle + Vector3i(x, y, z), 0.5 if full_here else -0.5, SmoothTerrain.DIRT)
	var before: Dictionary = world.terrain.changes.duplicate()
	player.brush = action
	player.brush_size = index
	world.place_target(aim(Vector3(middle) * SmoothTerrain.STEP - Vector3(0.0, 0.2, 0.0)), SmoothTerrain.DIRT)
	var low := 99
	var high := -99
	for point: Vector3i in world.terrain.changes:
		if before.get(point) != world.terrain.changes[point]:
			low = mini(low, point.x)
			high = maxi(high, point.x)
	player.global_position = was
	right.current.merge(form, true)
	world.brush_menu.refresh()
	return high - low + 1

# Le monde rouvert : la même forme, et les mêmes réglages.
func _again() -> void:
	hold(SmoothTerrain.STONE)
	var at := fresh_place()
	right.set_shape(Shapes.STAIRS_UP)
	right.set_size("marches", 4)
	var before := full()
	world.place_target(aim(at + Vector3(0.0, 0.0, -2.0)), SmoothTerrain.STONE)
	var made := added(before)
	world.settle_all()
	check(made.size() == 40, "stone stairs (%d)" % made.size())
	# La plus grande pose du Créatif, à côté.
	at = fresh_place()
	right.set_shape(Brush.BOX)
	right.set_box(Vector3i(16, 16, 8))
	before = full()
	world.place_target(aim(at + Vector3(0.0, 0.0, -2.5)), SmoothTerrain.STONE)
	made += added(before)
	right.set_shape(Shapes.STAIRS_UP)
	right.set_size("marches", 4)
	# Un temporaire part en quittant le monde.
	player.gestures.keep()
	world.settle_all()
	var kept := {}
	for point: Vector3i in made:
		kept[point] = [snappedf(world.terrain.density(point), 0.01), world.terrain.materials.get(point)]
	for point: Vector3i in made:
		world.terrain_dirty[SmoothTerrain.point_zone(point)] = true
	check(made.size() == 40 + Brush.CREATIVE_LIMIT and world.save_now(), "with the biggest box, saved (%d)" % made.size())
	app.return_to_worlds()
	await frames(3)
	await _enter()
	check(kept.keys().all(func(point: Vector3i) -> bool: return snappedf(world.terrain.density(point), 0.01) == kept[point][0]), "opened again: the same stairs, the same box")
	check(kept.keys().all(func(point: Vector3i) -> bool: return world.terrain.materials.get(point) == kept[point][1]), "of the same stone (smooth_terrain.gd, load_entries)")
	check(right.form() == Shapes.STAIRS_UP and right.sizes().marches == 4, "and the right click has the same shape")
	app.queue_free()
	await frames(3)
	parts += 1
