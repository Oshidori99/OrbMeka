extends SceneTree
# 0.1.2.5 (#274) : « Manger » et « Feu et torches » du panneau de commandes : le jeu lit chaque temps réglé (manger, orbe, gestes du feu,
# durée de la flamme, usure de l'épieu lancé) ; sans réglage, ou s'ils dorment, les temps d'origine.
const Rules = preload("res://scripts/world/rules.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const Health = preload("res://scripts/player/health.gd")
const Fire = preload("res://scripts/items/fire.gd")
const Meat = preload("res://scripts/items/meat.gd")
const ReturnOrb = preload("res://scripts/items/return_orb.gd")
const STEP := 0.05
const APPLE := {"objet": "pomme", "taille": 2, "couleur": 1}
const TORCH := {"objet": "torche", "essence": 1, "epaisseur": 3.0, "fin": 2.6, "longueur": 0.55, "poids": 260.0}
const FUEL := {"objet": "branche", "essence": 1, "epaisseur": 3.0, "longueur": 0.5, "poids": 500.0}
var checks := 0
var failures := 0
var world: Node3D
var fire_index := -1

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

func near(value: float, wanted: float) -> bool:
	return absf(value - wanted) < 0.001

func _run() -> void:
	Rules.leave()
	_tables()
	world = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await frames(10)
	world.player.set_physics_process(false)
	world.set_game_mode(Inventory.SURVIVAL)
	world.developer_mode = true
	world.player.camera.rotation.x = 1.3
	await frames(2)
	_eating()
	_gestures()
	_torches()
	_fires()
	await _spear()
	Rules.leave()
	world.queue_free()
	await frames(2)
	print("RESULT: %d eating and fire rules checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# Une seule valeur dans le code : la ligne du panneau part de la constante du jeu.
func _tables() -> void:
	check(near(Rules.row_of("feu/duree_torche").origin, 10.0) and near(Rules.row_of("feu/duree_torche_forte").origin, 5.0) and near(Rules.row_of("feu/duree_feu").origin, 2.0) and near(Rules.row_of("feu/duree_plein").origin, 24.0), "burning times in real minutes: 10, 5, 2 and 24")
	check(near(Fire.torch_minutes("torche"), 600.0) and near(Fire.torch_minutes("torche_forte"), 300.0) and near(Fire.start_minutes(), Fire.FIRE_START) and near(Fire.max_minutes(), Fire.FIRE_MAX), "nothing changed: the game's own burning times")
	check(Rules.row_of("feu/cuire").origin == Meat.COOK_SECONDS and Meat.COOK_SECONDS == 6.0, "cooking: one value only, 6 s")

func hold(item: Dictionary, count := 1) -> void:
	var pile := {"objet": item.objet, "pile": []}
	for index in range(count):
		var unit := item.duplicate(true)
		unit.erase("objet")
		pile.pile.append(unit)
	world.inventory._store().bar[Inventory.HANDS[0]] = pile
	world.inventory._store().bar[Inventory.HANDS[1]] = {}
	world.inventory.select(Inventory.HANDS[0])

func held_unit() -> Dictionary:
	var units := Inventory.units(world.inventory.held())
	return units[-1] if not units.is_empty() else {}

# Le vrai geste : clic droit maintenu jusqu'à ce que l'objet en main soit parti ; rend sa durée.
func held_seconds() -> float:
	world.health.value = 10
	if not world.eat_press():
		return -1.0
	for step in range(1, 400):
		world.step_eat(STEP, true)
		if world.inventory.held().is_empty():
			world.eat_release({})
			return step * STEP
	return -1.0

func eats_in(item: Dictionary, wanted: float) -> bool:
	hold(item)
	return absf(held_seconds() - wanted) <= STEP * 1.5

func _eating() -> void:
	check(eats_in(APPLE, 1.5) and eats_in({"objet": "noisette_decortiquee"}, 1.0), "as made: an apple 1.5 s, a shelled hazelnut 1 s")
	check(eats_in({"objet": ReturnOrb.ID}, 1.0), "as made: the return orb 1 s")
	Rules.enter({"manger/pomme": 3.0, "manger/orbe": 2.0}, true)
	check(near(Health.eat_seconds(APPLE), 3.0) and eats_in(APPLE, 3.0), "apple set to 3 s: eaten in 3 s")
	check(near(Health.eat_seconds({"objet": "noisette"}), 1.0), "the hazelnut keeps its own time")
	check(eats_in({"objet": ReturnOrb.ID}, 2.0), "orb set to 2 s: used in 2 s")
	# Le fruit monte à la bouche au rythme du temps réglé.
	hold(APPLE)
	world.health.value = 10
	world.eat_press()
	for step in range(30):
		world.step_eat(STEP, true)
	var hand: Node3D = world.player.hand_view
	check(world.eat_time > 1.4 and not world.inventory.held().is_empty() and is_instance_valid(hand) and hand.eating, "half way through 3 s: still eating, the fruit at the mouth")
	world.eat_release({})
	world.step_eat(STEP, false)
	Rules.enter({"manger/tout": 2.0}, true)
	check(near(Health.eat_seconds(APPLE), 3.0) and near(ReturnOrb.use_seconds(), 2.0) and near(world.fire_seconds("allumer"), Fire.FIRE_LIGHT_SECONDS), "all eating times x2: fruit and orb, not the fire")
	Rules.enter({"manger/tout": 2.0, "temps/tout": 0.5, "manger/pomme": 4.0}, true)
	check(near(Health.eat_seconds(APPLE), 4.0) and near(Health.eat_seconds({"objet": "viande_rat_demon"}), 1.6), "the two factors multiply")
	Rules.enter({"manger/pomme": 0.1, "manger/orbe": 0.1, "manger/tout": 0.1, "temps/tout": 0.1}, true)
	check(near(Health.eat_seconds(APPLE), Rules.MIN_SECONDS) and near(ReturnOrb.use_seconds(), Rules.MIN_SECONDS), "never 0")
	Rules.enter({"manger/pomme": 9.0, "manger/orbe": 9.0, "temps/tout": 3.0}, false)
	check(near(Health.eat_seconds(APPLE), 1.5) and near(ReturnOrb.use_seconds(), 1.0), "asleep: the game's own times")
	Rules.leave()

func _gestures() -> void:
	var origins := {"allumer": Fire.FIRE_LIGHT_SECONDS, "allumer_torche": Fire.TORCH_LIGHT_SECONDS, "nourrir": Fire.FEED_SECONDS, "durcir": Fire.HARDEN_SECONDS, "cuire": Meat.COOK_SECONDS}
	check(origins.keys().all(func(use): return near(world.fire_seconds(use), origins[use])) and world.FIRE_HOLD_USES.all(func(use): return Fire.FIRE_RULES.has(use)), "each fire gesture: its own time, all of them in the panel")
	for use: String in origins:
		Rules.enter({"feu/" + use: 7.0}, true)
		check(near(world.fire_seconds(use), 7.0) and origins.keys().all(func(other): return other == use or near(world.fire_seconds(other), origins[other])), "%s set to 7 s, the others unchanged" % use)
	Rules.enter({"feu/tout": 2.0, "temps/tout": 1.5}, true)
	check(origins.keys().all(func(use): return near(world.fire_seconds(use), origins[use] * 3.0)), "the two factors on every gesture")
	world.set_game_mode(Inventory.CREATIVE)
	check(world.fire_seconds("allumer") == 0.0 and world.fire_seconds("allumer_torche") == 0.0, "Créatif: lit at once, whatever is set")
	world.set_game_mode(Inventory.SURVIVAL)
	Rules.enter({"feu/allumer": 9.0, "feu/tout": 3.0}, false)
	check(origins.keys().all(func(use): return near(world.fire_seconds(use), origins[use])), "asleep: the game's own times")
	Rules.leave()

func add_fire(minutes: float) -> void:
	world.ground.add_at({"objet": "feu_camp", "allume": 1, "brule": minutes, "poids": 3000.0}, world.player.global_position + Vector3(2.0, 0.0, 0.0))
	fire_index = world.ground.entries.size() - 1

func lights(torch: Dictionary) -> float:
	hold(torch)
	if not world.do_fire_use_at("allumer_torche", fire_index):
		return -1.0
	return float(held_unit().get("brule", -1.0))

func _torches() -> void:
	add_fire(600.0)
	var strong := TORCH.merged({"objet": "torche_forte"}, true)
	check(near(lights(TORCH), 600.0) and near(lights(strong), 300.0), "as made: a torch 10 min, a strong one 5 min")
	Rules.enter({"feu/duree_torche": 20.0, "feu/duree_torche_forte": 1.0, "temps/tout": 3.0, "feu/tout": 3.0}, true)
	check(near(lights(TORCH), 1200.0) and near(lights(strong), 60.0), "set to 20 and 1 min: the time factors do not touch the flame")
	check(near(lights(TORCH.merged({"servi": 1, "brule": 123.0})), 123.0), "a torch already begun keeps what it had left")
	Rules.enter({"feu/duree_torche": 20.0}, false)
	check(near(lights(TORCH), 600.0), "asleep: 10 min")
	Rules.leave()

func feed(minutes: float) -> float:
	var fire: Dictionary = world.ground.entries[fire_index].item.duplicate(true)
	fire.brule = minutes
	world.ground.set_item(fire_index, fire)
	hold(FUEL)
	world.do_fire_use_at("nourrir", fire_index)
	return float(world.ground.entries[fire_index].item.brule)

func _fires() -> void:
	check(near(feed(1430.0), 1440.0) and near(feed(100.0), 160.0), "as made: a fire holds 24 min at most, a 500 g stick adds 1 min")
	Rules.enter({"feu/duree_plein": 3.0}, true)
	check(near(feed(150.0), 180.0), "maximum set to 3 min: the fire stops there")
	check(near(feed(180.0), 180.0) and not world.inventory.held().is_empty(), "full: refused, the wood stays in hand")
	check(near(feed(900.0), 900.0), "a fire that already had more keeps it")
	Rules.enter({"feu/duree_feu": 10.0}, true)
	check(near(Fire.start_minutes(), 600.0), "a new fire set to 10 min")
	Rules.enter({"feu/duree_feu": 10.0, "feu/duree_plein": 4.0}, true)
	check(near(Fire.start_minutes(), 240.0), "a new fire never has more than the maximum")
	Rules.enter({"feu/duree_feu": 10.0, "feu/duree_plein": 4.0}, false)
	check(near(Fire.start_minutes(), 120.0) and near(Fire.max_minutes(), 1440.0), "asleep: 2 and 24 min")
	Rules.leave()

# L'épieu lancé, tel qu'il part.
func thrown(spear: Dictionary) -> Dictionary:
	hold(spear)
	if not world.throw_spear(0.5):
		return {}
	var flight: Node3D = world.flying_spears.pop_back()
	var value: Dictionary = flight.value.duplicate(true)
	flight.queue_free()
	return value

func _spear() -> void:
	var spear := Inventory.catalog_item("epieu")
	var full := Inventory.helper_uses(spear)
	check(Inventory.helper_left(thrown(spear)) == full - 1, "as made: a throw costs one use")
	Rules.enter({"usure/epieu": 0.0}, true)
	var kept := thrown(spear)
	check(kept.get("objet", "") == "epieu" and not kept.has("usure"), "wear 0 %: a new spear stays new")
	check(int(thrown(spear.merged({"usure": 1}, true)).get("usure", 0)) == 1, "wear 0 %: a worn spear loses nothing more")
	Rules.enter({"usure/epieu": 0.0}, false)
	check(Inventory.helper_left(thrown(spear)) == full - 1, "asleep: one use")
	Rules.leave()
	world.set_game_mode(Inventory.CREATIVE)
	check(not thrown(spear).has("usure"), "Créatif: no wear, as before")
	world.set_game_mode(Inventory.SURVIVAL)
	await frames(1)
