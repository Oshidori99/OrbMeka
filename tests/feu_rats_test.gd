extends SceneTree
# 0.0.9.59 (demandes de l'utilisateur, 23.12) :
# - un feu de camp allumé tient les rats démons à distance (ils attendent autour) ; éteint, ils reviennent ; une torche posée
#   ne les éloigne pas, mais ils la contournent ;
# - debout dans un feu allumé, le joueur brûle (Survie seulement) ;
# - sphères plus difficiles : 40 vies, plus rapides, elles visent là où il va.
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const Species = preload("res://scripts/animals/animal_species.gd")
const Animals = preload("res://scripts/animals/animals.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const Store = preload("res://scripts/world/world_store.gd")
const WorldScript = preload("res://scripts/world/world.gd")
const WorldScene = preload("res://scenes/world.tscn")
const FOLDER := "res://.godot/essais/tests/feu_rats/feu-rats-test-monde"
const SEED := 1864659616
const DT := 1.0 / 30.0
var checks := 0
var failures := 0
var w: Node3D
var spot := Vector2.ZERO
var bites := 0

func _initialize() -> void:
	Essais.du_test("feu_rats")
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

func flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)

func stand(at: Vector2) -> void:
	spot = at
	w.player.global_position = Vector3(at.x, w.terrain.height_at(at.x, at.y) + 0.05, at.y)
	w.animals._read_observer()
	w.animals._update_levels()

# « seconds » de vie des animaux, le joueur immobile ; rend la plus petite distance entre un rat et « from ».
func run(seconds: float, family, from: Vector2, until_bite := false) -> float:
	var least := INF
	for index in range(roundi(seconds / DT)):
		w.player.global_position = Vector3(spot.x, w.player.global_position.y, spot.y)
		w.animals.update(DT)
		for rat in family.members:
			least = minf(least, flat(rat.position).distance_to(from))
		if until_bite and bites > 0:
			break
	return least

func drop(id: String, at: Vector2) -> Vector2:
	var place := Vector3(at.x, w.terrain.height_at(at.x, at.y), at.y)
	var index: int = w.ground.drop({"objet": id, "allume": 1, "brule": 600.0, "poids": 3000.0}, place, place, w._rest_height, 0.0)
	w._burn_wait = 0.0
	w._update_fire(0.01)
	return flat(w.ground.entries[index].position)

func _run() -> void:
	Store.delete_folder(FOLDER)
	w = WorldScene.instantiate()
	w.terrain_seed = SEED
	w.generation_options = Generation.defaults()
	w.save_folder = FOLDER
	w.load_distance = 4
	w.animal_versions = Species.current_versions()
	root.add_child(w)
	await frames(5)
	w.player.set_physics_process(false)
	w.set_process(false)
	w.set_physics_process(false)
	w.set_game_mode(Inventory.SURVIVAL)
	var manager = w.animals
	manager.attacked.connect(func(_a, _f, _d, _p): bites += 1)

	# --- Le feu et les rats. ---
	var family = null
	for each in manager.families:
		if family == null and each.species == "rat_demon" and not each.placed:
			family = each
	stand(family.home + Vector2(10.0, 0.0))
	run(0.3, family, spot)
	var fire := drop("feu_camp", spot + Vector2(-1.5, 0.0))
	check(manager.fires.size() == 1 and flat(manager.fires[0]).distance_to(fire) < 0.01 and manager.torches.is_empty(), "the lit fire is known to the animals")
	manager._rouse(family.members[0], family)
	run(12.0, family, fire)
	var least := run(15.0, family, fire)
	var angry: bool = family.members.all(func(rat): return rat.angry > 0.0)
	var far: float = family.members.map(func(rat): return flat(rat.position).distance_to(fire)).max()
	check(bites == 0 and least > Animals.FIRE_FEAR - 0.1, "near a lit fire: no bite in 27 s, no rat closer than %.1f m" % least)
	check(angry and far < 12.0, "they wait around it, still angry (the farthest at %.1f m)" % far)
	# Éteint : ils reviennent.
	for index in range(w.ground.entries.size()):
		if w.ground.entries[index].item.objet == "feu_camp":
			w.ground.entries[index].item.brule = 0.01
	w._burn_wait = 0.0
	w._update_fire(0.01)
	run(15.0, family, fire, true)
	check(manager.fires.is_empty() and bites > 0, "the fire goes out: they come back and bite")
	# Un feu allumé près d'un rat calme : il s'en va.
	manager.peaceful = true
	for rat in family.members:
		rat.angry = 0.0
	var calm = family.members[0]
	stand(flat(calm.position) + Vector2(14.0, 0.0))
	fire = drop("feu_camp", flat(calm.position) + Vector2(1.0, 0.0))
	run(8.0, family, fire)
	check(flat(calm.position).distance_to(fire) >= Animals.FIRE_FEAR - 0.1, "a fire lit next to a calm rat: it walks away (%.1f m)" % flat(calm.position).distance_to(fire))
	manager.peaceful = false
	for index in range(w.ground.entries.size() - 1, -1, -1):
		w.ground.remove(index)

	# --- Une torche posée : contournée, elle n'éloigne pas. ---
	stand(family.home + Vector2(10.0, 0.0))
	var torch := drop("torche", spot + Vector2(-3.0, 0.0))
	check(manager.torches.size() == 1 and manager.fires.is_empty(), "a placed torch is not a fire")
	bites = 0
	for index in range(family.members.size()):
		var rat = family.members[index]
		var at := spot + Vector2(-6.5, (index - family.members.size() * 0.5) * 0.4)
		rat.position = Vector3(at.x, w.terrain.height_at(at.x, at.y), at.y)
		rat.state = Species.WATCH
		rat.time_left = 0.0
		rat.airborne = false
		rat.leaping = false
	manager._rouse(family.members[0], family)
	least = run(12.0, family, torch, true)
	check(bites > 0 and least > 0.45, "a torch on their way: they walk around it (%.2f m at least) and still attack" % least)
	manager.torches.clear()

	# --- Le joueur dans le feu. ---
	for each in manager.families:
		each.members.clear()
	for index in range(w.ground.entries.size() - 1, -1, -1):
		w.ground.remove(index)
	fire = drop("feu_camp", spot)
	var life := func(seconds: float) -> int:
		w.health.reset()
		w.fire_burn_wait = 0.0
		for index in range(roundi(seconds / DT)):
			w.player.global_position = Vector3(spot.x, w.player.global_position.y, spot.y)
			w._step_campfire(DT)
		return 100 - w.health.value
	stand(fire)
	var burnt: int = life.call(2.5)
	check(burnt == 9 and w.last_hurt_cause == "feu", "standing in a lit fire: %d life lost in 2.5 s" % burnt)
	w.set_world_difficulty("facile")
	var easy: int = life.call(2.5)
	w.set_world_difficulty("difficile")
	var hard: int = life.call(2.5)
	w.set_world_difficulty("moyen")
	check(easy < burnt and hard > burnt, "less in Easy (%d), more in Hard (%d)" % [easy, hard])
	stand(fire + Vector2(1.0, 0.0))
	check(life.call(2.5) == 0, "next to it (1 m): nothing")
	stand(fire)
	w.set_game_mode(Inventory.CREATIVE)
	check(life.call(2.5) == 0, "nothing in Creative")
	w.set_game_mode(Inventory.SURVIVAL)
	w.ground.entries[0].item.allume = 0
	w._burn_wait = 0.0
	w._update_fire(0.01)
	check(life.call(2.5) == 0, "nothing in a fire that is out")
	check(not WorldScript.death_message("feu").is_empty(), "a message for this death")
	# 0.0.9.61 : la flamme d'une torche allumée, plantée ou couchée, brûle un peu ; éteinte, ou un pas à côté : rien.
	for planted in [1, 0]:
		for index in range(w.ground.entries.size() - 1, -1, -1):
			w.ground.remove(index)
		drop("torche", spot)
		if planted == 1:
			w.ground.entries[0].item.plantee = 1
			w.ground.entries[0].position.y = w.terrain.height_at(spot.x, spot.y) + w.ground.lift(w.ground.entries[0].item)
		w._burn_wait = 0.0
		w._update_fire(0.01)
		var tip: Vector3 = w.ground.torch_flames[0]
		var at := Vector2(tip.x, tip.z)
		var where := "planted" if planted == 1 else "lying"
		var touch := func(place: Vector2) -> int:
			stand(place)
			w.health.reset()
			w.fire_burn_wait = 0.0
			for index in range(roundi(2.5 / DT)):
				w.player.global_position = Vector3(place.x, w.player.global_position.y, place.y)
				w._step_campfire(DT)
			return 100 - w.health.value
		var hurt_by: int = touch.call(at)
		check(hurt_by == 3, "touching the flame of a %s lit torch: %d life lost in 2.5 s, less than a fire" % [where, hurt_by])
		check(touch.call(at + Vector2(0.7, 0.0)) == 0, "one step away from a %s torch: nothing" % where)
		w.ground.entries[0].item.allume = 0
		w._burn_wait = 0.0
		w._update_fire(0.01)
		check(touch.call(at) == 0, "a %s torch that is out: nothing" % where)

	# --- Les sphères. ---
	var info: Dictionary = Species.SPECIES.sphere
	check(int(info.health) == 4 * Inventory.DAMAGE_WEAPON and int(info.bite) == 6 and float(info.charge) > 7.0, "a sphere: four blows, still 6 damage, faster")
	manager.observer_motion = Vector2.ZERO
	var here := Vector2(6.0, 0.0)
	check(manager._lead(Vector2.ZERO, here, 8.5) == here, "a still player: it aims straight at them")
	manager.observer_motion = Vector2(0.0, 4.0)
	var aim: Vector2 = manager._lead(Vector2.ZERO, here, 8.5)
	var meets := absf(aim.length() / 8.5 - (aim - here).length() / 4.0)
	check(aim.y > 2.0 and meets < 0.12, "a running player: it aims where they will be (%.1f m ahead)" % aim.y)
	manager.observer_motion = Vector2(0.0, 30.0)
	check(manager._lead(Vector2.ZERO, here, 8.5).distance_to(here) <= Animals.LEAD_MOST + 0.01, "never more than %.0f m ahead" % Animals.LEAD_MOST)

	w.queue_free()
	await frames(2)
	Store.delete_folder(FOLDER)
	print("%d/%d checks passed" % [checks - failures, checks])
	quit(1 if failures > 0 else 0)
