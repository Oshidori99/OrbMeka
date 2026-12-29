extends SceneTree
# 0.0.9.34 (#380) : la balle de fibres.
# - Objet partout : Créatif (Équipement), carnet, image (Blender), détails, fabrication (5 fibres et une ficelle), en main,
#   au sol, ramassable, détecteur.
# - Lancée au clic droit : un clic court, tout près ; maintenu, plus loin, au plus fort en 6 s ; elle vole, rebondit, roule,
#   s'arrête au sol (jamais en l'air) ; dans l'eau, elle flotte ; enregistrée même en l'air ou tenue par un animal.
# - Nekoshi court après, joue, la rapporte ; un écureuil et un renard jouent aussi, jamais fâchés ; pas les sphères, le pic,
#   les hostiles ; un animal qui a peur la lâche ; ramassée, ils s'arrêtent ; la pelote agitée marche pour les trois.
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const Species = preload("res://scripts/animals/animal_species.gd")
const Animals = preload("res://scripts/animals/animals.gd")
const Store = preload("res://scripts/world/world_store.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const Rules = preload("res://scripts/items/crafting_rules.gd")
const Carnet = preload("res://scripts/items/carnet.gd")
const ItemIcons = preload("res://scripts/items/item_icons.gd")
const GameSounds = preload("res://scripts/sounds/game_sounds.gd")
const GroundItems = preload("res://scripts/items/ground_items.gd")
const ObjectDetector = preload("res://scripts/items/object_detector.gd")
const Pelote = preload("res://scripts/animals/pelote.gd")
const ThrownBall = preload("res://scripts/animals/thrown_ball.gd")
const WorldScene = preload("res://scenes/world.tscn")
const FOLDER := "res://.godot/essais/tests/balle/balle-test-monde"
const SEED := 2114718997
const DT := 1.0 / 30.0
var checks := 0
var failures := 0
var w: Node3D

func _initialize() -> void:
	Essais.du_test("balle")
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

func go_to(spot: Vector2) -> void:
	w.player.global_position = Vector3(spot.x, w.terrain.height_at(spot.x, spot.y) + 0.05, spot.y)
	await frames(30)
	w.finish_terrain()
	w._update_collisions()
	for index in range(200):
		if w.collision_queue.is_empty():
			break
		w._update_collisions()
	await frames(6)

func calm(animal, trust: float) -> void:
	animal.trust = trust
	animal.grudge = 0.0
	animal.angry = 0.0
	animal.hits = 0
	animal.away = 0.0
	animal.toy = 0
	animal.state = Species.WATCH
	animal.time_left = 0.0

func hold_ball(count := 1) -> void:
	w.inventory._store().bar[w.inventory.held_index()] = {}
	w.inventory.put("bar", w.inventory.selected(), {"objet": "balle_fibres", "pile": range(count).map(func(_unit) -> Dictionary: return {"poids": 12.0})})

# Les balles posées (rangs dans les objets au sol).
func lying() -> Array:
	return range(w.ground.entries.size()).filter(func(index: int) -> bool: return w.ground.entries[index].item.get("objet", "") == "balle_fibres")

# Les balles en l'air finissent leur vol tout de suite.
func land() -> void:
	for flight: Node3D in w.flying_balls.duplicate():
		for step in range(900):
			if flight.done:
				break
			flight.step(1.0 / 60.0)

func clear_balls() -> void:
	land()
	w._ball_in_play = null
	if w.animals.ball_holder != null:
		w.animals.ball_holder.toy = Animals.TOY_NONE
		w.animals._update_ball(DT)
	var there := lying()
	there.reverse()
	for index: int in there:
		w.ground.remove(index, false)

# Fait voler la balle jusqu'à l'arrêt, sans les animaux ; rend sa distance au sol depuis le joueur.
func throw_far(seconds: float) -> float:
	clear_balls()
	hold_ball()
	w.player.camera.rotation = Vector3(0.0, 0.0, 0.0)
	await frames(2)
	w.eat_press()
	for step in range(roundi(seconds * 10.0)):
		w.step_eat(0.1, true)
	w.eat_release(w.player.get_target())
	if w.flying_balls.is_empty():
		return -1.0
	land()
	var there := lying()
	if there.size() != 1:
		return -1.0
	var at: Vector3 = w.ground.entries[there[0]].position
	return Vector2(at.x - w.player.global_position.x, at.z - w.player.global_position.z).length()

func family_of(species: String):
	for family in w.animals.families:
		if family.species == species:
			return family
	return null

# Une balle posée à « at », en jeu ; fait vivre les animaux « seconds » s ; rend ce que « animal » a fait (états de « toy »).
func play_ball(animal, at: Vector2, seconds: float, until: Callable) -> Dictionary:
	clear_balls()
	var spot := Vector3(at.x, w._rest_height(Vector3(at.x, w.terrain.height_at(at.x, at.y), at.y)), at.y)
	w.ground.drop({"objet": "balle_fibres", "poids": 12.0}, spot, spot, w._rest_height, 0.0)
	w.animals.ball_thrown(w.ground.entries[lying()[0]].position)
	w.animals.ball_moving = false
	var seen := {}
	for step in range(roundi(seconds / DT)):
		w.animals.update(DT)
		w._update_ball(DT)
		seen[animal.toy] = true
		seen["etat%d" % animal.state] = true
		if until.is_valid() and until.call():
			seen.fini = true
			break
		if step % 4 == 0:
			await physics_frame
	return seen

func _run() -> void:
	# --- A. L'objet, partout. ---
	check(Inventory.ITEMS.has("balle_fibres") and Inventory.CATEGORIES.any(func(tab) -> bool: return tab.id == "equipment" and tab.objets.has("balle_fibres")), "Créatif: the fibre ball in the Equipment tab")
	check(ItemIcons.texture("balle_fibres") != null and Carnet.NODES.any(func(node) -> bool: return node.id == "balle" and node.parent == "tresser" and node.onglet == "fabrication"), "its picture (Blender) and its case in the carnet, under Ficelle")
	check(Inventory.detail_lines(Inventory.catalog_item("balle_fibres")).any(func(line) -> bool: return str(line).contains("6 s")), "its details: hold the right click, up to 6 s")
	check(Rules.group_of("balle_fibres") == "tresser" and Rules.GROUP_CHOICES.tresser.map(func(choice: Array) -> String: return choice[0]) == ["ficelle", "balle_fibres"] and ObjectDetector.ROLES.balle_fibres == ["boule_balle", "fil_balle"] and Rules.BALL_FIBERS == 5, "crafting: F, Tresser: a string or the ball; the ball: 5 fibres and a string")
	var made: Dictionary = Rules.ball_result("fibre_lin", {"objet": "ficelle_lin"})
	check(made.objet == "balle_fibres" and Inventory.count(made) == 1 and Inventory.unit_weight(made) > 0.0, "the ball made (%s g)" % str(Inventory.unit_weight(made)))
	for species in ["brioche", "ecureuil", "renard"]:
		var info: Dictionary = Species.SPECIES[species]
		var model: Node = load(str(info.model)).instantiate()
		var clips: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
		var clip := Species.clip_of(info, Species.PLAY)
		check(info.has("plays") and clip == "joue" and clips.has_animation(clip) and clips.get_animation(clip).length >= 1.5, "%s plays: his own animation" % species)
		model.free()
	check(Species.SPECIES.keys().filter(func(id) -> bool: return Species.SPECIES[id].has("plays")).size() == 3, "only these three play (no sphere, no woodpecker, no hostile)")

	# --- B. Lancer. ---
	Store.delete_folder(FOLDER)
	w = WorldScene.instantiate()
	w.terrain_seed = SEED
	w.generation_options = Generation.defaults()
	w.save_folder = FOLDER
	w.load_distance = 4
	root.add_child(w)
	await frames(5)
	w.player.set_physics_process(false)
	w.set_process(false)
	var manager = w.animals
	var home: Vector2 = w.terrain.brioche_home()
	await go_to(home + Vector2(1.5, 0.0))
	w.set_game_mode(Inventory.SURVIVAL)
	w.player.brush = 0
	hold_ball()
	await frames(2)
	check(w.hold_use() == "lancer" and w.holds_ball(), "the ball in hand: the right click throws it")
	w.player.rotation.y = 0.0
	# Le côté le plus dégagé : la plus longue des quatre directions au plus fort.
	var best_turn := 0.0
	var best_gone := 0.0
	for turn in range(4):
		w.player.rotation.y = turn * PI * 0.5
		var gone: float = await throw_far(6.3)
		if gone > best_gone:
			best_gone = gone
			best_turn = w.player.rotation.y
	w.player.rotation.y = best_turn
	check(is_equal_approx(w.throw_power(0.0), 0.0), "a short click: the weakest throw")
	hold_ball()
	check(w.throw_power(3.0) > 0.3 and w.throw_power(3.0) < 0.6 and w.throw_power(5.5) < 1.0 and is_equal_approx(w.throw_power(6.5), 1.0), "stronger and stronger, full strength at 6 s")
	var near_gone: float = await throw_far(0.0)
	var held_after: Dictionary = w.inventory.held()
	var middle_gone: float = await throw_far(3.0)
	check(near_gone > 0.8 and near_gone < middle_gone and middle_gone < best_gone, "the longer the right click, the farther: %.1f m, %.1f m (3 s), %.1f m (6 s)" % [near_gone, middle_gone, best_gone])
	check(best_gone > 9.0 and best_gone < 45.0, "far, but not too far: %.1f m" % best_gone)
	check(held_after.is_empty(), "thrown: no longer in hand (%s)" % str(held_after))
	check(w.notebook.is_done("balle"), "carnet: Balle")
	var there := lying()
	var at: Vector3 = w.ground.entries[there[0]].position
	check(absf(at.y - w._rest_height(at) - GroundItems.lift({"objet": "balle_fibres"})) < 0.05, "it rests on the ground, never in the air")
	w.player.global_position = at + Vector3(0.0, 0.2, 1.0)
	w.player.camera.look_at(at)
	await frames(3)
	check(w.pick_up(w.player.get_target()) and w.inventory.held().get("objet", "") == "balle_fibres", "picked up with R")
	# En Créatif : la pile reste.
	w.set_game_mode(Inventory.CREATIVE)
	w.inventory.put("bar", w.inventory.selected(), Inventory.catalog_item("balle_fibres"))
	check(w.throw_ball(0.2) and w.holds_ball(), "Créatif: the ball stays in hand")
	check(w.balls_to_array().size() == 1 and w.balls_to_array()[0].objet.get("objet", "") == "balle_fibres", "in the air: already saved with the world")
	land()
	check(w.flying_balls.is_empty() and w.balls_to_array().is_empty(), "landed: an item on the ground again")

	# --- C. Le vol : l'eau et la durée. ---
	var wet: Node3D = ThrownBall.new()
	root.add_child(wet)
	wet.set_physics_process(false)
	wet.water_at = func(_spot: Vector2) -> float: return 500.0
	var ended := []
	wet.landed.connect(func(_flight, _value, spot: Vector3, floating: bool) -> void: ended.append([spot, floating]))
	wet.launch({"objet": "balle_fibres"}, Vector3(0.0, 503.0, 0.0), Vector3(3.0, 0.0, 0.0), [])
	for step in range(600):
		if wet.done:
			break
		wet.step(1.0 / 60.0)
	check(ended.size() == 1 and ended[0][1] and is_equal_approx(ended[0][0].y, 500.0), "in the water: it floats at the surface")

	# --- D. Nekoshi. ---
	w.inventory.put("bar", w.inventory.selected(), {})
	await go_to(home + Vector2(1.5, 0.0))
	for index in range(30):
		manager.update(DT)
	var family = manager.by_species.brioche[0]
	var cat = family.members[0]
	cat.position = Vector3(home.x, w.terrain.height_at(home.x, home.y), home.y)
	var cries := []
	manager.voiced.connect(func(_animal, _family, sound: String) -> void: cries.append(sound))
	var brought := []
	manager.ball_brought.connect(func(animal, _family) -> void: brought.append(animal))
	var spots := [Vector2(0.0, 4.0), Vector2(-4.0, 0.0), Vector2(4.0, 3.0), Vector2(0.0, -4.0), Vector2(-3.0, 3.0)]
	var caught := false
	for spot: Vector2 in spots:
		calm(cat, 0.9)
		cat.played_at = -1000.0
		var trust_before: float = cat.trust
		await play_ball(cat, home + spot, 20.0, func() -> bool: return manager.ball_holder == cat)
		caught = manager.ball_holder == cat
		if caught:
			check(cat.state == Species.PLAY and cries.has("joue") and cat.trust > trust_before - 0.001, "Nekoshi runs after the ball, catches it and plays")
			break
	check(caught, "Nekoshi reaches the ball")
	check(lying().is_empty() and w.carried_ball.size() > 0 and is_instance_valid(w.carried_ball.node) and w.balls_to_array().size() == 1, "caught: no longer on the ground, drawn with him, still saved")
	var held_gap: float = w.carried_ball.node.global_position.distance_to(cat.position) if not w.carried_ball.is_empty() else 99.0
	check(held_gap < 0.9, "the ball is between his paws (%.2f m)" % held_gap)
	# Il la rapporte (forcé : fetch à 1, aucun coup de patte).
	family.info = family.info.duplicate(true)
	family.info.plays.fetch = 1.0
	family.info.plays.push = 0.0
	for spot: Vector2 in spots:
		if not brought.is_empty():
			break
		calm(cat, 0.9)
		await play_ball(cat, home + spot * 1.2, 30.0, func() -> bool: return not brought.is_empty())
	check(brought == [cat] and w.carried_ball.is_empty() and manager.ball_holder == null, "he brings it back")
	there = lying()
	var feet := 99.0
	if not there.is_empty():
		var laid: Vector3 = w.ground.entries[there[0]].position
		feet = Vector2(laid.x - w.player.global_position.x, laid.z - w.player.global_position.z).length()
	check(there.size() == 1 and feet < 1.8, "the ball laid at the player's feet (%.2f m)" % feet)
	# Ramassée pendant qu'il court : il s'arrête.
	calm(cat, 0.9)
	await play_ball(cat, home + Vector2(0.0, 6.0), 6.0, func() -> bool: return cat.toy == Animals.TOY_CHASE and cat.state == Species.BOUND)
	clear_balls()
	for step in range(30):
		manager.update(DT)
		w._update_ball(DT)
	check(cat.toy == Animals.TOY_NONE and manager.ball_at == Vector3.INF, "picked up meanwhile: he stops")

	# --- E. Écureuil et renard ; la pelote agitée. ---
	for species in ["ecureuil", "renard"]:
		var others = family_of(species)
		check(others != null, "a family of %s in this world" % species)
		if others == null:
			continue
		var den: Vector2 = Vector2(others.home.x, others.home.y) if others.home is Vector2 else Vector2(others.home.x, others.home.z)
		await go_to(den + Vector2(2.0, 0.0))
		for index in range(60):
			manager.update(DT)
		if others.members.is_empty():
			check(false, "%s: nobody at home" % species)
			continue
		var animal = others.members[0]
		var played := false
		for spot: Vector2 in spots:
			if animal.tree != null or animal.airborne:
				animal.tree = null
				animal.airborne = false
				animal.leaping = false
			animal.position = Vector3(den.x, w._rest_height(Vector3(den.x, w.terrain.height_at(den.x, den.y), den.y)), den.y)
			calm(animal, 1.0)
			cries.clear()
			manager._ball_done.clear()
			others.info = others.info.duplicate(true)
			others.info.plays.share = 1.0
			await play_ball(animal, den + spot, 20.0, func() -> bool: return manager.ball_holder == animal)
			played = manager.ball_holder == animal and animal.state == Species.PLAY
			if played:
				break
		check(played and cries.has("joue") and not cries.has("feule") and not cries.has("rale"), "%s catches the ball and plays, never angry" % species)
		if played:
			# Il a peur : il lâche la balle.
			animal.toy = Animals.TOY_NONE
			w._update_ball(DT)
			manager.update(DT)
			check(w.carried_ball.is_empty() and lying().size() == 1, "%s runs away: the ball stays there" % species)
		clear_balls()
		manager.ball_lost()
		calm(animal, 1.0)
		animal.played_at = -1000.0
		check(manager.play(animal, others, animal.position + Vector3(0.4, 0.2, 0.0)) and animal.state == Species.PLAY, "%s plays with the pelote too" % species)
	check(["ecureuil", "renard", "brioche"].all(func(id) -> bool: return GameSounds.has(str(w.ANIMAL_SOUNDS[id].joue)) or w.SOUND_FALLBACKS.has(str(w.ANIMAL_SOUNDS[id].joue))), "their little happy sounds")

	root.remove_child(w)
	w.free()
	Store.delete_folder(FOLDER)
	print("RESULT: %d fibre ball checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
