extends SceneTree
# 0.1.2.6 (#370) : le pinceau en jeu : ce qu'on vise (world.aim_target), le geste du moment (player.update_gesture), figé pendant le
# clic, et ce que le clic fait vraiment ; pinceaux favoris, taille, sauvegarde ; le coût de la visée. Dans le monde de test, qui a
# un exemple de chaque chose.
const Inventory = preload("res://scripts/items/inventory.gd")
const Brush = preload("res://scripts/player/brush.gd")
const Controls = preload("res://scripts/menus/controls.gd")
const TestTerrain = preload("res://scripts/terrain/test_terrain.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const FOLDER := "res://.godot/essais/pinceau_gestes"
var checks := 0
var failures := 0
var world: Node3D
var player: CharacterBody3D

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func frames(count: int) -> void:
	for index in range(count):
		await process_frame
		await physics_frame

# Le joueur à côté de ce point, qui le regarde ; rend la cible du geste.
func look(spot: Vector3, from := Vector3(0.0, 1.5, 1.2)) -> String:
	player.global_position = Vector3(spot.x + from.x, spot.y, spot.z + from.z)
	player.camera.global_position = spot + from
	player.camera.look_at(spot, Vector3.UP if absf(from.x) + absf(from.z) > 0.01 else Vector3.FORWARD)
	await frames(4)
	player.update_gesture(true)
	return player.gesture.cible

func ground_at(at: Vector2) -> Vector3:
	return Vector3(at.x, world.terrain.height_at(at.x, at.y), at.y)

func hold_item(value: Dictionary) -> void:
	for index in range(Inventory.BAR_SIZE):
		world.inventory._store().bar[index] = {}
	world.inventory._store().bar[Inventory.HANDS[0]] = value
	world.inventory.select(Inventory.HANDS[0])
	world.apply_held()

func count_of(id: String) -> int:
	var total := 0
	for index in range(Inventory.BAR_SIZE):
		var there: Dictionary = world.inventory.item("bar", index)
		if there.get("objet") == id:
			total += Inventory.count(there)
	return total

func on_ground(id: String) -> int:
	return world.ground.entries.filter(func(entry: Dictionary) -> bool: return entry.item.get("objet") == id).size()

# Un pinceau à soi : seulement ces cases.
func brush_with(actions: Array, keep := true) -> void:
	player.gestures.current = Brush.fresh()
	player.gestures.current.auto = false
	player.gestures.current.garder = keep
	for action: String in Brush.ACTIONS:
		player.gestures.current.cases[action] = action in actions
	player.gestures.changed.emit()
	player.update_gesture(true)

func auto() -> void:
	player.gestures.set_auto()
	player.update_gesture(true)

# Clic maintenu, au plus tant de secondes ; rend le temps passé quand « until » est vrai (INF : jamais).
func press(seconds: float, until: Callable) -> float:
	player._break_pressed_at = Time.get_ticks_msec()
	player.begin_breaking()
	var spent := 0.0
	while spent < seconds:
		spent += 0.1
		player.step_work(0.1, true, true)
		await physics_frame
		if until.call():
			release()
			return spent
	release()
	return INF

func release() -> void:
	player.actions.stop_breaking()
	player._break_pressed_at = 0
	player.step_work(0.1, true, false)

func short_click() -> bool:
	player._break_pressed_at = Time.get_ticks_msec()
	player.begin_breaking()
	player.step_work(0.02, true, true)
	var done: bool = player.quick_click()
	release()
	return done

func _run() -> void:
	world = load("res://scenes/world.tscn").instantiate()
	world.generation_options = TestTerrain.options()
	world.terrain_seed = TestTerrain.SEED
	world.load_distance = 8
	world.far_distance = 40
	root.add_child(world)
	player = world.player
	player.set_physics_process(false)
	world.finish_terrain()
	await frames(20)
	world.finish_terrain()
	world.set_game_mode(Inventory.SURVIVAL)
	player.selected_type = -1
	hold_item({})
	await _targets()
	await _ground()
	await _pebble()
	await _plants()
	await _vine_and_pine()
	await _fruit()
	await _items()
	await _strike()
	await _held_click()
	_wheel()
	await _panel()
	await _corners()
	await _direction()
	_saved()
	await _cost()
	world.queue_free()
	await frames(2)
	DirAccess.remove_absolute(FOLDER.path_join("pinceaux.json"))
	DirAccess.remove_absolute(FOLDER)
	print("RESULT: %d brush gesture checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func patch(kind: int) -> Vector3:
	var index := TestTerrain.PATCHES.find(kind)
	var middle := TestTerrain.patch_corner(index) + Vector2.ONE * TestTerrain.PATCH_SIDE * 0.5
	return ground_at(middle)

func tree_of(kind: int, size: int) -> Node3D:
	for tree in get_nodes_in_group("trees"):
		if tree.has_meta("id") and int(tree.get_meta("kind", -1)) == kind and int(tree.get_meta("size", 0)) == size:
			return tree
	return null

# Un caillou (leurs corps n'existent que près du joueur).
func pebble() -> Node3D:
	player.global_position = ground_at(TestTerrain.PEBBLES_FROM + Vector2(-1.5, 0.0))
	await frames(10)
	return get_nodes_in_group("pebbles").filter(func(body: Node) -> bool: return not body.is_queued_for_deletion())[0]

func plant_of(kind: int) -> Dictionary:
	for column in world.built_columns:
		for plant: Dictionary in world.plants_near(column):
			if int(plant.plante) == kind and not world.cut_plants.has(world.Fibers.plant_id(plant)):
				return plant
	return {}

# --- Ce qu'on vise ---
func _targets() -> void:
	var seen := {}
	for kind: int in [SmoothTerrain.SAND, SmoothTerrain.STONE]:
		seen[kind] = await look(patch(kind))
	check(seen[SmoothTerrain.SAND] == "terre" and seen[SmoothTerrain.STONE] == "pierre", "the ground: loose, or stone (%s)" % seen)
	var rock: Node3D = get_nodes_in_group("rocks")[0]
	check(await look(rock.global_position + Vector3.UP * 0.2, Vector3(0.0, 1.2, 1.8)) == "rocher", "a rock (%s)" % player.gesture.cible)
	check(await look((await pebble()).global_position) == "caillou", "a pebble (%s)" % player.gesture.cible)
	var linden := tree_of(3, 3)
	check(await look(linden.global_position + Vector3.UP * 1.0, Vector3(0.0, 0.4, 1.4)) == "bois", "a trunk (%s)" % player.gesture.cible)
	var pine := tree_of(2, 3)
	check(await look(pine.global_position + Vector3.UP * 1.0, Vector3(0.0, 0.4, 1.4)) == "pin", "a standing pine (%s)" % player.gesture.cible)
	var up := Vector3(0.0, 60.0, 0.0)
	player.camera.global_position = up
	player.camera.look_at(up + Vector3(1.0, 1.0, 0.0))
	await frames(2)
	player.update_gesture(true)
	check(player.gesture.cible == "" and player.left_mode == Brush.DIG, "the sky: nothing, the hand digs in the air as before")

# --- Creuser ---
func _ground() -> void:
	auto()
	await look(patch(SmoothTerrain.SAND))
	check(player.left_mode == Brush.DIG, "Auto on sand: dig")
	var center: Vector3i = world.dig_center(player.get_target())
	var time := await press(6.0, func() -> bool: return world.terrain.density(center) <= 0.0)
	check(time < 6.0 and count_of("sable") == 0, "Auto: the sand is dug, nothing in the hand (%.1f s)" % time)
	brush_with(["creuser", "materiaux"])
	await look(patch(SmoothTerrain.SAND) + Vector3(0.8, 0.0, 0.8))
	check(player.left_mode == Brush.MATTER, "a brush with Matériaux: a handful")
	time = await press(6.0, func() -> bool: return count_of("sable") > 0)
	check(count_of("sable") > 0, "the sand is in the hand (%.1f s)" % time)
	hold_item({})
	# Un pinceau qui ne creuse pas : le clic ne fait rien et dit pourquoi, une fois.
	brush_with(["casser"])
	await look(patch(SmoothTerrain.SAND) + Vector3(-0.8, 0.0, -0.8))
	var edits: int = world.terrain_edits
	world.notice = ""
	player._break_pressed_at = Time.get_ticks_msec()
	player.begin_breaking()
	var said: String = world.notice
	world.notice = ""
	for step in range(20):
		player.step_work(0.1, true, true)
		player._break_once()
	check(said == "Ce pinceau ne creuse pas : Alt + B." and world.notice == "" and world.terrain_edits == edits, "a brush that doesn't dig: nothing happens, said once (%s)" % said)
	release()

# --- Caillou à mains nues : clic court, ramassé ; maintenu, cassé ---
func _pebble() -> void:
	auto()
	hold_item({})
	var stone: Node3D = await pebble()
	var spot := stone.global_position
	check(await look(spot) == "caillou" and player.gesture.court and player.left_mode == Brush.DIG, "Auto, bare hands: a pebble is picked up or broken")
	check(short_click() and count_of("caillou") == 1, "short click: the pebble is in the hand")
	await frames(3)
	hold_item({})
	stone = await pebble()
	spot = stone.global_position
	await look(spot)
	var id := stone.get_instance_id()
	var time := await press(40.0, func() -> bool: return not is_instance_id_valid(id) or instance_from_id(id).is_queued_for_deletion())
	check(time < 40.0 and count_of("caillou") == 0, "held: the pebble is broken (%.1f s)" % time)
	await frames(3)
	brush_with(["objets"], false)
	stone = await pebble()
	await look(stone.global_position)
	world.notice = ""
	short_click()
	check(is_instance_valid(stone) and count_of("caillou") == 0 and world.notice.contains("laisse au sol"), "« Jeter »: the pebble stays on the ground (%s)" % world.notice)
	brush_with(["objets"])
	check(player.left_mode == Brush.TAKE and short_click() and count_of("caillou") == 1, "only Objets: a short click takes it")
	hold_item({})

# --- Plantes : entière, fibres, au sol ---
func _plants() -> void:
	auto()
	hold_item({})
	var flax := plant_of(TestTerrain.FLAX)
	var spot := Vector3(flax.x, world.terrain.height_at(flax.x, flax.z) + 0.3, flax.z)
	check(await look(spot, Vector3(0.0, 1.0, 0.9)) == "plante" and player.left_mode == Brush.TAKE and player.gesture.entier, "Auto, bare hands, flax: the whole plant (%s)" % player.gesture)
	var time := await press(6.0, func() -> bool: return not world.inventory.held().is_empty())
	var kept: Dictionary = world.inventory.held()
	check(time < 6.0 and not kept.is_empty() and kept.get("objet") != "fibre_lin", "the whole plant is in the hand (%s, %.1f s)" % [kept.get("objet"), time])
	hold_item({"objet": "eclat_silex", "pile": [{"poids": 40.0}]})
	flax = plant_of(TestTerrain.FLAX)
	spot = Vector3(flax.x, world.terrain.height_at(flax.x, flax.z) + 0.3, flax.z)
	await look(spot, Vector3(0.0, 1.0, 0.9))
	check(player.gesture.cible == "plante" and player.left_mode == Brush.TAKE and not player.gesture.entier, "Auto with a flake: its fibres")
	time = await press(6.0, func() -> bool: return count_of("fibre_lin") > 0)
	check(count_of("fibre_lin") > 0, "fibres in the pockets (%.1f s)" % time)
	brush_with(["casser", "transformations"], false)
	flax = plant_of(TestTerrain.FLAX)
	spot = Vector3(flax.x, world.terrain.height_at(flax.x, flax.z) + 0.3, flax.z)
	await look(spot, Vector3(0.0, 1.0, 0.9))
	var fibres := count_of("fibre_lin")
	var before := on_ground("fibre_lin")
	time = await press(6.0, func() -> bool: return on_ground("fibre_lin") > before)
	check(on_ground("fibre_lin") > before and count_of("fibre_lin") == fibres, "fibres with « Jeter »: on the ground (%.1f s)" % time)
	hold_item({})
	# Herbe du sol : Auto creuse à travers, un pinceau Casser seul l'arrache.
	var turf := ground_at(Vector2(4.0, -2.0))
	auto()
	await look(turf)
	check(player.gesture.cible in ["herbe", "terre"] and player.left_mode == Brush.DIG, "Auto, bare hands, grass: the ground is dug (%s)" % player.gesture.cible)
	brush_with(["casser", "originaux"])
	if player.gesture.cible == "herbe":
		check(player.left_mode == Brush.TAKE, "a brush that only breaks: the grass is pulled up")
	else:
		check(false, "grass aimed near the arrival (%s)" % player.gesture.cible)

# --- Liane et écorce de pin ---
func _vine_and_pine() -> void:
	var pine := tree_of(2, 4)
	var spot := pine.global_position + Vector3.UP * 1.0
	var from := Vector3(0.0, 0.4, 1.6)
	auto()
	hold_item({"objet": "hache_pierre", "pile": [{"pierre": 1, "taille": 5, "essence": 1, "epaisseur": 3.5, "longueur": 0.6, "lien": 1, "tours": 8, "poids": 870.0}]})
	check(await look(spot, from) == "pin" and player.left_mode == Brush.DIG, "Auto with an axe: the pine is cut (%s)" % player.gesture)
	brush_with(["casser", "transformations"])
	check(player.gesture.cible == "pin" and player.left_mode == Brush.MATTER, "Transformations, not Originaux, with an axe: its bark")
	var time := await press(8.0, func() -> bool: return count_of("ecorce_pin") > 0)
	check(count_of("ecorce_pin") == 1 and is_instance_valid(pine) and not world._tree_is_lying(pine), "the bark is taken, the pine still stands (%.1f s)" % time)
	# R + I : toujours l'écorce, quel que soit le pinceau.
	auto()
	hold_item({"objet": "hache_pierre", "pile": [{"pierre": 1, "taille": 5, "essence": 1, "epaisseur": 3.5, "longueur": 0.6, "lien": 1, "tours": 8, "poids": 870.0}]})
	Input.action_press("gather")
	for step in range(60):
		player.step_work(0.1, true, false)
		if count_of("ecorce_pin") > 0:
			break
	Input.action_release("gather")
	check(count_of("ecorce_pin") == 1 and is_instance_valid(pine), "R + I with Auto: still the bark")
	# La liane du grand tilleul : à mains nues, l'arbre ; avec un éclat, un morceau de liane.
	var linden := tree_of(3, 4)
	spot = linden.global_position + Vector3.UP * 1.0
	hold_item({})
	auto()
	check(await look(spot, Vector3(0.0, 0.4, 2.2)) == "liane" and player.left_mode == Brush.DIG, "Auto, bare hands, a vine: the tree is cut, as before (%s)" % player.gesture.cible)
	hold_item({"objet": "eclat_silex", "pile": [{"poids": 40.0}]})
	player.update_gesture(true)
	check(player.left_mode == Brush.TAKE, "with a flake: a piece of the vine")
	time = await press(6.0, func() -> bool: return count_of("liane") > 0)
	check(count_of("liane") > 0 and is_instance_valid(linden), "the piece of vine is taken (%.1f s)" % time)
	hold_item({})

# --- Un fruit dans l'arbre : clic court, cueilli ; « Jeter », il tombe ---
func _fruit() -> void:
	auto()
	hold_item({})
	var tree := tree_of(0, 1)
	var spots: Array = world.Trees.fruit_spots(0, 1, int(tree.get_meta("form", 0)))
	var aimed := {}
	for number in range(spots.size()):
		var at: Vector3 = tree.global_transform * (spots[number][0] as Vector3)
		var out := Vector3(at.x - tree.global_position.x, 0.0, at.z - tree.global_position.z).normalized()
		await look(at, out * 1.2 + Vector3.UP * 0.2)
		aimed = world.aimed_fruit(player.get_target())
		if not aimed.is_empty():
			break
	check(not aimed.is_empty() and player.gesture.court, "a fruit is aimed: a short click (%s)" % player.gesture.cible)
	check(short_click() and count_of("pomme") == 1, "short click: the apple is in the hand")
	hold_item({})
	brush_with(["casser", "objets"], false)
	var before := on_ground("pomme")
	for number in range(spots.size()):
		var at: Vector3 = tree.global_transform * (spots[number][0] as Vector3)
		var out := Vector3(at.x - tree.global_position.x, 0.0, at.z - tree.global_position.z).normalized()
		await look(at, out * 1.2 + Vector3.UP * 0.2)
		if not world.aimed_fruit(player.get_target()).is_empty():
			break
	short_click()
	check(on_ground("pomme") == before + 1 and count_of("pomme") == 0, "with « Jeter »: it falls to the ground")

# --- Objets au sol ---
func _items() -> void:
	auto()
	hold_item({})
	var at := ground_at(Vector2(6.0, 2.0))
	world.ground.add_at(Inventory.single({"objet": "fibre_lin"}), at)
	await frames(3)
	var index: int = world.ground.entries.size() - 1
	var spot: Vector3 = world.ground.bodies[index].global_position
	check(await look(spot) == "objet" and player.left_mode == Brush.TAKE and player.gesture.court, "an object on the ground (%s)" % player.gesture.cible)
	check(short_click() and count_of("fibre_lin") == 1, "short click: in the hand")
	world.ground.add_at(Inventory.single({"objet": "fibre_lin"}), at)
	await frames(3)
	brush_with(["creuser"])
	index = world.ground.entries.size() - 1
	spot = world.ground.bodies[index].global_position
	await look(spot)
	world.notice = ""
	hold_item({})
	short_click()
	check(count_of("fibre_lin") == 0 and world.notice == "Ce pinceau ne ramasse pas : Alt + B.", "a brush without Objets: not picked up (%s)" % world.notice)
	world.ground.remove(index)
	await frames(2)

# --- Frapper ---
func _strike() -> void:
	hold_item({"objet": "gourdin"})
	auto()
	await look(patch(SmoothTerrain.SAND) + Vector3(0.9, 0.0, -0.9))
	player._weapon_ready_at = 0.0
	player._break_once()
	check(player._weapon_ready_at > 0.0, "Auto, a club in hand: a strike")
	brush_with(["creuser"])
	player._weapon_ready_at = 0.0
	player.begin_breaking()
	check(player._weapon_ready_at == 0.0 and not player.gesture.frappe, "a brush without Frapper: never a strike")
	release()
	# Un animal devant soi, à mains nues : frappé en Auto, jamais avec un pinceau sans « Frapper ».
	hold_item({})
	var family = world.animals.families.filter(func(each) -> bool: return each.species == "renard")[0]
	world.animals.set_process(false)
	world.animals.set_physics_process(false)
	var fox = family.members[0]
	fox.position = ground_at(Vector2(player.global_position.x, player.global_position.z - 1.2))
	player.camera.look_at(fox.position + Vector3.UP * 0.25)
	brush_with(["creuser"])
	var seen: bool = world.animal_in_reach()
	player._weapon_ready_at = 0.0
	player.begin_breaking()
	check(seen and player._weapon_ready_at == 0.0, "an animal in front, a brush without Frapper: no strike")
	release()
	auto()
	player._weapon_ready_at = 0.0
	player.begin_breaking()
	check(player._weapon_ready_at > 0.0, "Auto: the animal is struck")
	release()
	fox.position.x += 20.0
	brush_with(["frapper"])
	check(player.left_mode == Brush.STRIKE and player._only_strikes() and not player._refused(), "only Frapper: strikes, no message")
	hold_item({})
	auto()

# --- Le geste reste celui du début du clic ---
func _held_click() -> void:
	auto()
	hold_item({})
	var flax := plant_of(TestTerrain.FLAX)
	await look(Vector3(flax.x, world.terrain.height_at(flax.x, flax.z) + 0.3, flax.z), Vector3(0.0, 1.0, 0.9))
	player._break_pressed_at = Time.get_ticks_msec()
	player.begin_breaking()
	player.step_work(0.1, true, true)
	var started: Dictionary = player.gesture
	var edits: int = world.terrain_edits
	var there := patch(SmoothTerrain.SAND) + Vector3(-0.8, 0.0, 0.8)
	player.camera.global_position = there + Vector3(0.0, 1.5, 1.2)
	player.camera.look_at(there)
	await frames(3)
	for step in range(40):
		player.step_work(0.1, true, true)
		player._break_once()
	check(player.gesture == started and player._strayed and world.terrain_edits == edits, "pulling a plant, the eyes slip to the ground: it is not dug")
	release()
	player.step_work(0.1, true, false)
	check(player.gesture.cible == "terre" and not player._strayed, "click released: the gesture of the ground")
	# Du sable à la pierre, sans relâcher : on continue de creuser.
	player.begin_breaking()
	await look(patch(SmoothTerrain.STONE))
	player.update_gesture(true, true)
	check(player.gesture.cible == "pierre" and not player._strayed, "from sand to stone, still held: it goes on")
	release()

# --- Molettes ---
func _wheel() -> void:
	var bindings := Controls.defaults()
	var place: int = Controls.GROUPS.Blocs.find("brush_next")
	check(Controls.GROUPS.Blocs.slice(place + 1, place + 3) == ["brush_favorite_next", "brush_favorite_previous"] and not Controls.conflicts(bindings).any(func(each: Dictionary) -> bool: return each.actions.any(func(action: String) -> bool: return action.begins_with("brush_favorite"))), "Alt + wheel: in Blocs, after the brush, no conflict (%s)" % Controls.label(bindings.brush_favorite_next))
	check(KEY_ALT in Controls.wheel_modifiers(bindings) and KEY_B in Controls.wheel_modifiers(bindings), "Alt or B held: the wheel doesn't change the slot")
	check(not Controls.ACTIONS.keys().any(func(action: String) -> bool: return Controls.singles(bindings[action]).any(func(part: Dictionary) -> bool: return part.get("key", 0) == KEY_B)), "B alone does nothing (#385)")
	player.gestures.saved = []
	brush_with(["creuser"])
	player.gestures.keep_as("Mine")
	player.gestures.keep_as("Jardin")
	auto()
	# Les temporaires des essais d'avant : la molette passe aussi par eux (tests/pinceau_temporaires_test.gd).
	player.gestures.remove_temps()
	player.cycle_favorite(1)
	var first: String = world.notice
	player.cycle_favorite(1)
	var second: String = world.notice
	player.cycle_favorite(1)
	check(world.notice == "Pinceau : Par défaut" and player.gestures.is_fixed(), "then the default one")
	player.cycle_favorite(1)
	check(first == "Pinceau : Mine" and second == "Pinceau : Jardin" and world.notice == "Pinceau : Auto" and player.gestures.is_auto(), "Alt + wheel: Auto, then the favourites, round (%s, %s)" % [first, second])
	player.cycle_favorite(-1)
	player.cycle_favorite(-1)
	check(world.notice == "Pinceau : Jardin", "and backwards")
	auto()
	player.gestures.set_shape(Brush.BOX)
	player.brush_size = 0
	world.set_game_mode(Inventory.CREATIVE)
	player.cycle_size(1)
	player.cycle_size(1)
	check(player.gestures.size() == Vector3i(2, 2, 1) and player.brush_size == 2 and world.notice == "Taille du geste : 2 × 2 × 1 (4)", "B + wheel: the size in clear (%s)" % world.notice)
	for step in range(10):
		player.cycle_size(1)
	check(player.gestures.size() == Vector3i(12, 12, 12) and player.brush_size == 2, "Créatif: up to 1728 (%s)" % world.notice)
	var passed := []
	for step in range(3):
		player.cycle_size(-1)
		passed.append(player.gestures.size().x)
	check(passed == [10, 8, 6], "by 10 × 10 × 10 and 8 × 8 × 8 (%s)" % [passed])
	world.set_game_mode(Inventory.SURVIVAL)
	for step in range(12):
		player.cycle_size(1)
	check(player.gestures.volume() <= world.gesture_limit(), "Survival: never more than its limit (%s)" % world.notice)
	world.set_game_mode(Inventory.CREATIVE)
	player.gestures.set_shape(Brush.Shapes.STAIRS_UP)
	player.cycle_size(1)
	check(world.notice == "Taille du geste : Escalier montant : 2 marches", "stairs: how many steps (%s)" % world.notice)
	player.gestures.set_shape(Brush.Shapes.CUBE)
	player.cycle_size(1)
	check(world.notice == "Taille du geste : 2 × 2 × 2 (8)", "a cube: its three sides together (%s)" % world.notice)
	player.gestures.set_shape(Brush.BOX)
	player.gestures.set_box(Vector3i(2, 4, 1))
	player.gestures.set_at_feet(true)
	player.cycle_size(1)
	check(world.notice == "Taille du geste : Pavé aux pieds : 2 × 4 × 2 (16)", "a box at the feet says so (%s)" % world.notice)
	player.gestures.set_at_feet(false)
	player.brush_size = 0
	world.set_game_mode(Inventory.SURVIVAL)

# --- Le panneau ouvert ---
func _panel() -> void:
	auto()
	await look(patch(SmoothTerrain.SAND) + Vector3(0.0, 0.0, 0.9))
	world.brush_open = true
	player.gestures.toggle("creuser")
	player.step_work(0.1, false, false)
	check(player.gesture.mode == Brush.STRIKE, "a box changed in the panel: the gesture follows at once")
	world.brush_open = false
	auto()

# --- Choisir avec la souris : maintenir, glisser d'un coin à l'autre, relâcher ---
func action(name: String, pressed := true) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = name
	event.pressed = pressed
	return event

# Le bouton du panneau : une zone, le sens ou la place.
func choose_by_mouse(pick: String) -> void:
	if not world.brush_open:
		world.open_action_menu()
	world.brush_menu._by_mouse(pick)

func drag(from: Vector3, to: Vector3) -> void:
	choose_by_mouse(player.ZONE)
	await look(from)
	player.corner_input(action("break_block"))
	await look(to)
	player.step_corners()

func _corners() -> void:
	auto()
	player.gestures.set_box(Vector3i.ONE)
	hold_item({})
	var from := patch(SmoothTerrain.SAND) + Vector3(-0.8, 0.0, -0.8)
	var to := patch(SmoothTerrain.SAND) + Vector3(0.8, 0.0, 0.3)
	await look(from)
	world.open_action_menu()
	choose_by_mouse(player.ZONE)
	check(not world.brush_open and player.picking and player.corner_cells() == [world.dig_center(player.get_target())] and world.notice == player.CORNER_TEXT, "the button: back to the game, the aimed sub-cell shown (%s)" % world.notice)
	var edits: int = world.terrain_edits
	var first: Vector3i = world.dig_center(player.get_target())
	player.corner_input(action("break_block"))
	await look(to)
	player.step_corners()
	var last: Vector3i = world.dig_center(player.get_target())
	var span := (last - first).abs() + Vector3i.ONE
	var cells: Array = player.corner_cells().duplicate()
	check(cells.size() == span.x * span.y * span.z and cells.size() > 4 and first in cells and last in cells and cells[0] == first.min(last) and cells[-1] == first.max(last), "dragging: the whole box is shown, from corner to corner (%s)" % span)
	check(world.notice == "%s : %d / 2" % [player.CORNER_TEXT, cells.size()], "with its size and the limit (%s)" % world.notice)
	player.camera.look_at(player.camera.global_position + Vector3(0.3, 1.0, 0.0))
	await frames(2)
	player.step_corners()
	check(player.corner_cells() == cells, "eyes to the sky while dragging: the last good corner is kept")
	player._input(action("break_block", false))
	var size: Vector3i = player.gestures.size()
	check(not player.picking and world.brush_open and world.terrain_edits == edits and not player.gestures.is_auto() and player.gestures.form() == Brush.BOX and size.x * size.y * size.z == cells.size(), "released in the void: the size is set, the panel is back, nothing was dug (%s)" % size)
	world.close_brush_menu()
	await look(to)
	check(player.corner_cells() == cells, "the zone waits for the next gesture")
	player.gestures.keep_as("Zone")
	check(player.corner_cells() == cells, "keeping the brush doesn't lose it")
	player.gestures.toggle("frapper")
	check(player.corner_cells().is_empty(), "another setting changed: forgotten")
	# Seize sous-cellules par côté au plus.
	check(player._cells_between(Vector3i.ZERO, Vector3i(-40, 1, 3)).size() == 16 * 2 * 4 and player._cells_between(Vector3i.ZERO, Vector3i(-40, 1, 3))[0] == Vector3i(-15, 0, 0), "16 a side at most")
	# Sans glisser : seulement l'endroit.
	auto()
	player.gestures.set_box(Vector3i(2, 1, 1))
	await look(from)
	var wanted: Array = world.gesture_cells(player.get_target())
	wanted.sort()
	await drag(from, from)
	player._input(action("break_block", false))
	world.close_brush_menu()
	check(player.gestures.is_auto() and player.gestures.size() == Vector3i(2, 1, 1) and wanted.size() == 2 and player.corner_cells() == wanted, "a click without dragging: only the place, the brush stays the same (%s)" % str(wanted))
	# Le premier geste creuse là, même en visant à côté ; ensuite, la visée normale.
	await look(to)
	var beside: Vector3i = world.dig_center(player.get_target())
	edits = world.terrain_edits
	var solid := func(point: Vector3i) -> bool: return world.terrain.density(point) > 0.0
	check(wanted.all(solid) and not beside in wanted, "before: the zone is solid, the aim is beside it")
	await press(20.0, func() -> bool: return world.terrain_edits != edits)
	check(not wanted.any(solid) and solid.call(beside) and player.corner_cells().is_empty(), "the first gesture digs the chosen zone, not the aimed cell, then it is forgotten")
	# Plus grande que la limite de la main : rien ne part ; en Créatif, si.
	await drag(from + Vector3(0.0, 0.0, 1.0), to + Vector3(0.0, 0.0, 1.0))
	player._input(action("break_block", false))
	world.close_brush_menu()
	await look(to + Vector3(0.0, 0.0, 1.0))
	cells = player.corner_cells().duplicate()
	edits = world.terrain_edits
	await press(3.0, func() -> bool: return world.terrain_edits != edits)
	check(cells.size() > 2 and world.gesture_too_big() and world.terrain_edits == edits and player.corner_cells() == cells, "by hand, a zone too big: nothing is dug, it stays (%d)" % cells.size())
	world.set_game_mode(Inventory.CREATIVE)
	await press(20.0, func() -> bool: return world.terrain_edits != edits)
	check(not world.gesture_too_big() and world.terrain_edits != edits and not cells.any(solid), "in Créatif it goes in one gesture")
	world.set_game_mode(Inventory.SURVIVAL)
	auto()
	player.gestures.set_box(Vector3i(2, 1, 1))
	# De loin, la zone ne sert plus ; de très loin, elle s'oublie.
	await drag(to, to)
	player._input(action("break_block", false))
	world.close_brush_menu()
	player.camera.global_position += Vector3(0.0, 7.0, 0.0)
	check(player.corner_cells().is_empty() and not player._zone.is_empty(), "out of reach: kept, but not used")
	await look(patch(SmoothTerrain.CLAY))
	world.gesture_taken(player.get_target())
	check(player.corner_cells().is_empty() and not player._zone.is_empty(), "and aiming at another ground doesn't lose it")
	player.camera.global_position += Vector3(0.0, 16.0, 0.0)
	player._physics_process(0.0)
	check(player._zone.is_empty(), "too far: forgotten")
	# Annuler : clic droit, Alt + B, clavier perdu en glissant ; un autre écran arrête tout.
	for way in ["place_block", "brush_next", "clavier"]:
		await drag(from, to)
		if way == "clavier":
			player.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
		else:
			player.corner_input(action(way))
		check(not player.picking and world.brush_open and player.gestures.is_auto() and player.gestures.size() == Vector3i(2, 1, 1) and player._zone.is_empty(), "%s: cancelled, the panel is back, nothing changed" % way)
		player._input(action("break_block", false))
		check(world.brush_open and player.gestures.is_auto(), "%s: the click released afterwards does nothing" % way)
		world.close_brush_menu()
	await drag(from, to)
	world.inventory_open = true
	player.step_corners()
	world.inventory_open = false
	check(not player.picking and not world.brush_open, "another screen opens: the choice stops")
	player.gestures.set_box(Vector3i.ONE)

# --- Choisir le sens avec la souris ---
# Seulement les yeux tournent (le corps reste en place).
func glance(spot: Vector3) -> void:
	player.camera.look_at(spot)
	await frames(2)
	player.step_corners()

# De la première à la dernière sous-cellule montrée.
func shown_way() -> Vector3i:
	var cells: Array = player.corner_cells()
	return cells[-1] - cells[0] if not cells.is_empty() else Vector3i.ZERO

func _direction() -> void:
	world.set_game_mode(Inventory.CREATIVE)
	auto()
	player.gestures.set_box(Vector3i(1, 1, 3))
	var spot := patch(SmoothTerrain.SAND) + Vector3(0.0, 0.0, -0.3)
	await look(spot)
	var hit: Dictionary = player.get_target()
	var first: Vector3i = world.dig_center(hit)
	world.open_action_menu()
	choose_by_mouse(player.DIRECTION)
	check(not world.brush_open and player.picking and shown_way() == Vector3i.DOWN * 2 and world.notice == player.DIRECTION_TEXT and player.gestures.is_auto(), "the button: back to the game, the real shape at the aim (%s)" % world.notice)
	var edits: int = world.terrain_edits
	player.corner_input(action("break_block"))
	await glance(hit.position + Vector3(0.1, 0.0, 0.0))
	check(shown_way() == Vector3i.DOWN * 2 and player.gestures.turns() == Vector2i.ZERO, "a trembling hand turns nothing")
	for way: Vector3i in [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.FORWARD, Vector3i.BACK]:
		await glance(hit.position + Vector3(way) * 0.6 + Vector3(way.z, 0.0, way.x) * 0.2)
		check(shown_way() == way * 2 and player.corner_cells()[0] == first and player.corner_cells().size() == 3, "dragged to %s: the shape turns there, at the first point, at its size (%s)" % [way, shown_way()])
	await glance(hit.position + Vector3(0.7, 0.0, 0.0))
	player.camera.look_at(player.camera.global_position + Vector3(0.0, 1.0, -0.3))
	await frames(2)
	player.step_corners()
	check(shown_way() == Vector3i.RIGHT * 2, "eyes to the sky: the last way is kept")
	player._input(action("break_block", false))
	check(not player.picking and world.brush_open and world.terrain_edits == edits and not player.gestures.is_auto() and player.gestures.size() == Vector3i(1, 1, 3) and player.corner_cells().is_empty(), "released: the panel is back, only the way is kept, nothing was dug")
	world.close_brush_menu()
	await look(spot)
	var cells: Array = world.gesture_cells(player.get_target())
	check(cells.size() == 3 and cells[-1] - cells[0] == Vector3i.RIGHT * 2, "the next gestures go that way (%s)" % str(cells))
	# Sans glisser : droit dans la surface de nouveau.
	choose_by_mouse(player.DIRECTION)
	check(shown_way() == Vector3i.RIGHT * 2, "before the click: the way of today")
	player.corner_input(action("break_block"))
	player._input(action("break_block", false))
	check(world.brush_open and player.gestures.turns() == Vector2i.ZERO, "a click without dragging: straight into the surface")
	world.close_brush_menu()
	# Un mur (devant le joueur) : vers le haut, le bas ; et « à la vue ».
	var wall := {"position": player.camera.global_position + Vector3(0.0, 0.0, -1.0), "normal": Vector3.BACK}
	for look_too in [false, true]:
		player.gestures.set_follows_look(look_too)
		await look(spot)
		choose_by_mouse(player.DIRECTION)
		player.corner_input(action("break_block"))
		player._corner_hit = wall
		for way: Vector3i in [Vector3i.UP, Vector3i.DOWN, Vector3i.LEFT, Vector3i.FORWARD]:
			await glance(wall.position + (Vector3(way) * 0.5 if way != Vector3i.FORWARD else Vector3.ZERO))
			check(shown_way() == way * 2, "on a wall%s: %s (%s)" % [", with the look" if look_too else "", way, shown_way()])
		player.cancel_corners()
		world.close_brush_menu()
	player.gestures.set_follows_look(false)
	# Au niveau des pieds : à plat seulement ; un sens impossible garde le dernier.
	player.gestures.set_at_feet(true)
	await look(spot)
	choose_by_mouse(player.DIRECTION)
	player.corner_input(action("break_block"))
	player.step_corners()
	check(player.gestures.turns() == Vector2i.ZERO, "at the feet, straight down is impossible: nothing changes")
	await glance(hit.position + Vector3(0.6, 0.0, 0.0))
	check(player.gestures.turns() == Vector2i(1, 0), "at the feet, to the right (%s)" % player.gestures.turns())
	player._corner_hit = wall
	await glance(wall.position + Vector3(0.0, 0.5, 0.0))
	check(player.gestures.turns() == Vector2i(1, 0), "at the feet, up is impossible: the last way is kept")
	player._input(action("break_block", false))
	check(world.brush_open and player.gestures.turns() == Vector2i(1, 0) and player.gestures.at_feet(), "and released")
	world.close_brush_menu()
	# Annuler rend le pinceau d'avant, Auto compris ; un autre écran aussi, sans le panneau.
	auto()
	for way in ["place_block", "brush_next", "clavier", "ecran"]:
		var before: Dictionary = player.gestures.current.duplicate(true)
		await look(spot)
		choose_by_mouse(player.DIRECTION)
		player.corner_input(action("break_block"))
		await glance(hit.position + Vector3(0.6, 0.0, 0.0))
		check(player.gestures.current != before, "%s: turned while dragging" % way)
		match way:
			"clavier":
				player.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
			"ecran":
				world.inventory_open = true
				player.step_corners()
				world.inventory_open = false
			_:
				player.corner_input(action(way))
		check(not player.picking and world.brush_open == (way != "ecran") and player.gestures.current == before and player.gestures.is_auto(), "%s: cancelled, the way of before is back" % way)
		world.close_brush_menu()
	# La zone à la souris marche encore après (les escaliers : pinceau_escaliers_test.gd).
	await drag(spot, spot + Vector3(0.6, 0.0, 0.0))
	check(world.notice.begins_with(player.CORNER_TEXT) and player.corner_cells().size() > 1, "the zone can still be chosen afterwards")
	player.cancel_corners()
	world.close_brush_menu()
	player.gestures.set_box(Vector3i.ONE)
	auto()
	world.set_game_mode(Inventory.SURVIVAL)

# --- Enregistré ---
func _saved() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	player.gestures.path = FOLDER.path_join("pinceaux.json")
	player.gestures.set_shape(Brush.Shapes.STAIRS_DOWN)
	check(player._brushes_unsaved, "a change waits to be saved")
	player.save_brushes()
	var copy := Brush.new()
	copy.open(player.gestures.path)
	check(not player._brushes_unsaved and copy.shape() == Brush.Shapes.STAIRS_DOWN and copy.saved.size() == 3, "saved with the player's brushes")
	player.gestures.path = ""
	player.gestures.set_shape(Brush.BOX)

# --- Le coût (jamais jugé : la vitesse dépend du PC) ---
func _cost() -> void:
	for place in [["forêt", TestTerrain.WOOD], ["plantes", Vector2(25.5, 1.0)], ["sable", Vector2(-6.0, 18.0)]]:
		var at := ground_at(place[1])
		player.global_position = at
		player.camera.position = Vector3(0.0, 1.6, 0.0)
		await frames(4)
		var spent := 0
		var whole := 0
		for turn in range(720):
			player.camera.global_rotation = Vector3(-0.5, deg_to_rad(turn * 0.5), 0.0)
			var hit: Dictionary = player.get_target()
			var start := Time.get_ticks_usec()
			world.aim_target(hit)
			spent += Time.get_ticks_usec() - start
			start = Time.get_ticks_usec()
			player.update_gesture()
			whole += Time.get_ticks_usec() - start
		var still := Time.get_ticks_usec()
		for turn in range(700):
			player.update_gesture()
		print("COST %s: aim_target %.0f µs, update_gesture moving %.0f µs, still %.1f µs" % [place[0], spent / 720.0, whole / 720.0, (Time.get_ticks_usec() - still) / 700.0])
