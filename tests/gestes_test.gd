extends SceneTree
# 0.0.9.36 (#364, demande de l'utilisateur : de vraies animations pour tous les gestes avec les animaux).
# - Caresser : la main se tend, l'animal vient, elle le touche et suit son dos ; l'effet (confiance, son) tombe à ce
#   moment-là ; la vue se baisse un peu puis revient ; un cadeau de Nekoshi attend la fin du geste.
# - Le renard : la main essaie toujours ; peu en confiance, il part pendant le geste ; en très grande confiance, il reste.
# - Tendre à manger : il vient prendre dans la main ; agiter la pelote ; poser un animal ; un animal qui fuit n'en
#   dérange pas un autre qu'on caresse.
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const Species = preload("res://scripts/animals/animal_species.gd")
const Gesture = preload("res://scripts/animals/animal_gesture.gd")
const Animations = preload("res://scripts/player/character_animations.gd")
const Clock = preload("res://scripts/player/gesture_clock.gd")
const Store = preload("res://scripts/world/world_store.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const WorldScene = preload("res://scenes/world.tscn")
const FOLDER := "res://.godot/essais/tests/gestes/gestes-test-monde"
const SEED := 2114718997
const DT := 1.0 / 60.0
var checks := 0
var failures := 0
var w: Node3D

func _initialize() -> void:
	Essais.du_test("gestes")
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

# Le monde avance de « seconds » s ; s'arrête dès que « until » est vrai. Rend le temps passé.
func run(seconds: float, until := Callable()) -> float:
	var passed := 0.0
	while passed < seconds:
		w.animals.update(DT)
		w.animal_gesture.update(DT)
		passed += DT
		if until.is_valid() and until.call():
			break
	return passed

func placed(species: String, at: Vector2) -> Array:
	check(w.animals.place_animal(species, Vector3(at.x, w.terrain.height_at(at.x, at.y), at.y)), "placed: %s" % species)
	var family = w.animals.families.filter(func(other) -> bool: return other.placed and other.species == species)[-1]
	return [family.members[-1], family]

func calm(animal, trust: float) -> void:
	animal.trust = trust
	animal.grudge = 0.0
	animal.hits = 0
	animal.away = 0.0
	animal.angry = 0.0
	animal.fleeing = false
	animal.airborne = false
	animal.leaping = false
	animal.state = Species.WATCH
	animal.time_left = 5.0

# L'animal devant le joueur, à « far » m, le joueur le regarde.
func face(animal, far: float) -> void:
	var me: Vector3 = w.player.global_position
	var at := Vector2(me.x, me.z) + Vector2(0.0, far)
	animal.position = Vector3(at.x, w.terrain.height_at(at.x, at.y), at.y)
	w.player.rotation = Vector3(0.0, PI, 0.0)
	w.player.camera.rotation.x = -0.6

func _run() -> void:
	# --- A. Les animations. ---
	var looped := true
	for clip in ["caresser", "tendre", "agiter"]:
		looped = looped and bool(Animations.CLIPS.get(clip, {}).get("boucle", false))
	check(looped and Animations.CLIPS.has("lacher"), "Blender clips: stroke, hold out, wave (loops) and put down")
	var clock := Clock.new()
	clock.loop("agiter", 0.5)
	for index in range(12):
		clock.tick(DT)
	check(clock.active() and clock.clip == "agiter" and clock.weight > 0.2, "the arm waves in a loop")
	for index in range(90):
		clock.tick(DT)
	check(not clock.active(), "it stops by itself when we stop")
	for species in ["ecureuil", "renard"]:
		var model: Node = load(str(Species.SPECIES[species].model)).instantiate()
		var player: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
		var bones: Skeleton3D = model.find_child("Skeleton3D", true, false)
		check(player.has_animation("caresse") and bones.find_bone("Paupieres") >= 0, "%s: caressed, its eyes close" % species)
		model.free()
	var arm: Node = load("res://assets/hands/bras.glb").instantiate()
	check(arm.find_child("AvantBras", true, false) is MeshInstance3D and arm.find_child("Bras", true, false) is MeshInstance3D, "first person: a real arm (forearm and upper arm)")
	arm.free()

	# --- B. Dans le monde : caresser Nekoshi. ---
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
	w.player.velocity = Vector3.ZERO
	var home: Vector2 = w.terrain.brioche_home()
	w.player.global_position = Vector3(home.x, w.terrain.height_at(home.x, home.y) + 0.05, home.y)
	await frames(30)
	w.finish_terrain()
	await frames(6)
	w.gift_at = Time.get_unix_time_from_system()
	var manager = w.animals
	var gesture = w.animal_gesture
	run(0.5)
	var cries := []
	manager.voiced.connect(func(_animal, _family, sound: String) -> void: cries.append(sound))
	var family = manager.by_species.brioche[0]
	var cat = family.members[0]
	calm(cat, 0.8)
	face(cat, 2.2)
	w.start_caress(cat, family)
	check(gesture.active() and gesture.holds(cat) and cat.state != Species.CARESS and cat.trust == 0.8, "right click: the hand reaches out first, nothing has happened yet")
	var came := run(6.0, func() -> bool: return gesture.touched)
	var gap := Vector2(cat.position.x, cat.position.z).distance_to(Vector2(w.player.global_position.x, w.player.global_position.z))
	check(gesture.touched and cat.state == Species.CARESS and cries.has("caresse") and gap < Gesture.NEAR + 0.2, "Nekoshi came to the hand (%.1f s, %.2f m), then the caress takes effect" % [came, gap])
	run(0.4)
	var tall: float = float(family.info.height) * cat.size
	var farthest := 0.0
	var moved := 0.0
	var from: Vector3 = gesture.point
	var drop := 0.0
	for index in range(roundi(1.4 / DT)):
		run(DT)
		var off: float = gesture.point.distance_to(cat.position + Vector3.UP * tall * 0.5)
		moved = maxf(moved, gesture.point.distance_to(from))
		farthest = maxf(farthest, off)
		drop = maxf(drop, w.player.gesture_drop)
	check(farthest < tall * 1.6 and moved > 0.06, "the hand stays on his back (%.2f m from his middle at most) and really moves along it (%.2f m)" % [farthest, moved])
	check(drop > 0.05 and drop <= Gesture.DROP_MAX + 0.001, "our eyes go down a little (%.2f m)" % drop)
	run(8.0, func() -> bool: return not gesture.active())
	check(not gesture.active() and w.player.gesture_drop == 0.0 and w.player.gesture_lean == 0.0 and cat.called == 0.0, "then the hand comes back, our eyes too, he is free again")
	# Un cadeau : après la caresse seulement.
	calm(cat, 0.8)
	face(cat, 0.8)
	w.start_caress(cat, family)
	run(3.0, func() -> bool: return gesture.touched)
	w._gift_when_free()
	check(gesture.active() and not is_instance_valid(w.gift_ui), "his gift waits for the end of the caress")
	# On s'en va : le geste s'arrête.
	w.player.velocity = Vector3(3.0, 0.0, 0.0)
	run(0.1)
	check(gesture.phase == Gesture.FIN or not gesture.active(), "walking away ends the gesture")
	run(1.0)
	w.player.velocity = Vector3.ZERO
	check(not gesture.active(), "the hand is back")

	# --- C. Un autre de la famille fuit : celui qu'on caresse n'est pas dérangé. ---
	var made := placed("ecureuil", Vector2(home.x, home.y + 2.0))
	var squirrel = made[0]
	var squirrels = made[1]
	calm(squirrel, 0.9)
	face(squirrel, 0.8)
	w.start_caress(squirrel, squirrels)
	run(3.0, func() -> bool: return gesture.touched)
	var other = manager.Animal.new()
	manager._alert_family(other, squirrels)
	check(squirrel.state == Species.CARESS, "another one fleeing does not disturb the one being caressed")
	run(8.0, func() -> bool: return not gesture.active())

	# --- D. Tendre à manger. ---
	calm(squirrel, 0.9)
	face(squirrel, 1.8)
	w.inventory.put("bar", w.inventory.selected(), Inventory.catalog_item("noisette"))
	var nuts := int(w.inventory.held().get("nombre", 1))
	gesture.start("tendre", squirrel, squirrels, manager.feed_ok(squirrel, squirrels, "noisette"), w.give_food.bind(squirrel, squirrels, "noisette"), "noisette")
	check(squirrel.state != Species.EAT and int(w.inventory.held().get("nombre", 1)) == nuts, "a hazelnut held out: still in our hand")
	run(6.0, func() -> bool: return gesture.touched)
	check(gesture.touched and squirrel.state == Species.EAT and squirrel.fed, "it comes and takes it in our palm")
	run(8.0, func() -> bool: return not gesture.active())
	check(not gesture.active(), "the hand comes back while it eats")

	# --- E. Le renard. ---
	made = placed("renard", Vector2(home.x, home.y + 2.0))
	var fox = made[0]
	var foxes = made[1]
	check(float(foxes.info.pet_from) > 0.5 and bool(foxes.info.pet), "the fox: only when it trusts us a lot (%.1f)" % float(foxes.info.pet_from))
	calm(fox, 0.3)
	face(fox, 1.0)
	cries.clear()
	w.start_caress(fox, foxes)
	check(gesture.active() and gesture.phase == Gesture.REFUSE, "little trust: we still see the hand try")
	# La main l'appelle avant qu'il pense : il a le droit de partir juste à cet instant (hasard), et n'attendrait pas.
	gesture.update(0.0)
	run(0.3)
	check(gesture.weight > 0.4 and fox.state != Species.BOUND, "the hand goes towards it (%.2f), it is still there" % gesture.weight)
	run(0.5)
	check(fox.state != Species.CARESS and (fox.state == Species.BOUND or fox.fleeing or fox.airborne), "it leaves during the gesture")
	run(3.0, func() -> bool: return not gesture.active())
	check(not gesture.active(), "the hand comes back")
	calm(fox, 0.95)
	face(fox, 1.0)
	w.start_caress(fox, foxes)
	run(4.0, func() -> bool: return gesture.touched)
	check(gesture.touched and fox.state == Species.CARESS and cries.has("caresse"), "very great trust: it stays and lets itself be caressed")
	run(2.0)
	check(fox.state == Species.CARESS and gesture.active() and gesture.strokes >= 1, "the hand strokes it several times (%d)" % gesture.strokes)

	# --- F. Posé : il sort des mains en grandissant. ---
	made = placed("ecureuil", Vector2(home.x + 2.0, home.y))
	check(made[0].appear > 0.0, "a placed animal grows out of our hands")
	run(1.0)
	check(made[0].appear == 0.0, "then it is there")

	root.remove_child(w)
	w.free()
	Store.delete_folder(FOLDER)
	print("RESULT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
