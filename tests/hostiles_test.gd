extends SceneTree
# 0.0.9.6 (#326 premiers hostiles : rats démons et piranhas, leurs viandes et la cuisson au feu) :
# - Tirage : rats démons dans les pinèdes (une part près des entrées de grottes), par groupes de 4 à 7 ; piranhas dans
#   certains lacs assez grands et profonds, bancs de 8 à 12 ; même graine, mêmes familles.
# - Le renard ralenti (demande de l'utilisateur).
# - Un rat voit le joueur (8 m debout, 3 m s'il dort) : toute sa famille se fâche ; en Survie, 3 mordeurs au plus à la
#   fois ; en Créatif il ne fait aucun dégât (il poursuit seulement celui qui l'a frappé).
# - Frappé : un éclat (flash) et un recul ; battu : sa viande au sol. Un piranha reste dans l'eau, son filet flotte.
# - Viandes : objets complets (catalogue Nourriture, icône, poids, nourriture crue 25 / cuite 40, carnet) ; cuisson au
#   feu en 6 s.
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const Species = preload("res://scripts/animals/animal_species.gd")
const Animals = preload("res://scripts/animals/animals.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const Health = preload("res://scripts/player/health.gd")
const Meat = preload("res://scripts/items/meat.gd")
const Carnet = preload("res://scripts/items/carnet.gd")
const ItemIcons = preload("res://scripts/items/item_icons.gd")
const GroundItems = preload("res://scripts/items/ground_items.gd")
const Store = preload("res://scripts/world/world_store.gd")
const WorldScript = preload("res://scripts/world/world.gd")
const WorldScene = preload("res://scenes/world.tscn")
const FOLDER := "res://.godot/essais/tests/hostiles/hostiles-test-monde"
const SEED := 1864659616
const DT := 1.0 / 30.0
var checks := 0
var failures := 0
var w: Node3D

func _initialize() -> void:
	Essais.du_test("hostiles")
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

func run(seconds: float) -> void:
	for index in range(roundi(seconds / DT)):
		w.animals.update(DT)

func jump_to(spot: Vector2) -> void:
	w.player.global_position = Vector3(spot.x, w.terrain.height_at(spot.x, spot.y) + 0.05, spot.y)
	w.animals._read_observer()
	w.animals._update_levels()

func family_of(species: String):
	for family in w.animals.families:
		if family.species == species and not family.placed:
			return family
	return null

func _run() -> void:
	# --- A. Tirage. ---
	var terrain := SmoothTerrain.new()
	terrain.setup(SEED, [], Generation.defaults())
	var rats: Array = Species.families(terrain, SEED, "rat_demon", 1)
	var fish: Array = Species.families(terrain, SEED, "piranha", 1)
	var sizes := true
	var in_pines := 0
	var near_caves := 0
	var entrances: Array = terrain.cave_entrances()
	for entry: Dictionary in rats:
		sizes = sizes and int(entry.count) >= 4 and int(entry.count) <= 7
		in_pines += 1 if int(terrain.forest_at(entry.home).get("forest", {}).get("kind", -1)) == SmoothTerrain.FOREST_PINE else 0
		for cave: Vector2 in entrances:
			if cave.distance_to(entry.home) < 12.0:
				near_caves += 1
				break
	check(rats.size() >= 16 and rats.size() <= 24 and sizes, "demon rats: %d families of 4 to 7" % rats.size())
	check(in_pines + near_caves >= rats.size(), "demon rats live in pine woods or near caves (%d pines, %d caves)" % [in_pines, near_caves])
	check(Species.families(terrain, SEED, "rat_demon", 1) == rats, "same seed: same rat families")
	var lake_ok := true
	for entry: Dictionary in fish:
		lake_ok = lake_ok and int(entry.count) >= 8 and int(entry.count) <= 12 and terrain.water_level_at(entry.home) - terrain.height_at(entry.home.x, entry.home.y) >= Species.FISH_DEPTH
	check(fish.size() >= 1 and lake_ok, "piranhas: %d shoals in deep enough lakes" % fish.size())
	check(int(Species.SPECIES.rat_demon.kind) == Species.HOSTILE and int(Species.SPECIES.piranha.kind) == Species.HOSTILE, "rats and piranhas are hostile")
	check(Species.SPECIES.rat_demon.active == "nuit", "demon rats are active at night")
	check(float(Species.SPECIES.renard.run) <= 3.5 and float(Species.SPECIES.renard.flee) <= 5.0, "foxes are slower (trot %.1f, flight %.1f m/s)" % [Species.SPECIES.renard.run, Species.SPECIES.renard.flee])
	var damage_rng := RandomNumberGenerator.new()
	var bites_ok := true
	for index in range(30):
		var bite := Species.bite_damage(Species.SPECIES.rat_demon, damage_rng)
		bites_ok = bites_ok and bite >= 1 and bite <= 2
	check(bites_ok and Species.bite_damage(Species.SPECIES.piranha, damage_rng) == 2, "bites: rat 1 to 2, piranha 2")
	terrain = null

	# --- B. Objets et messages. ---
	var catalog: Array = []
	for category: Dictionary in Inventory.CATEGORIES:
		if category.id == "fruits":
			check(category.nom == "Nourriture", "the Fruits tab is now called Food")
			catalog = category.objets
	var complete := true
	for id: String in Meat.ALL:
		complete = complete and Inventory.ITEMS.has(id) and catalog.has(id) and Health.FOOD.has(id) and Inventory.hand_count(id) > 0
		complete = complete and ItemIcons.for_value({"objet": id}) != null and GroundItems.size_of({"objet": id}) > 0.05
	check(complete, "meats: in the Food tab, edible, with an icon and a size")
	check(Health.FOOD.viande_rat_demon == 25 and Health.FOOD.viande_rat_demon_cuite == 40 and Health.FOOD.filet_piranha < Health.FOOD.filet_piranha_cuit, "raw meat 25, cooked 40")
	check(Meat.cooked_of("viande_rat_demon") == "viande_rat_demon_cuite" and Meat.cooked_of("filet_piranha") == "filet_piranha_cuit" and Meat.cooked_of("pomme") == "", "what each raw meat becomes")
	check(Meat.floats("filet_piranha") and not Meat.floats("viande_rat_demon"), "the piranha fillet floats")
	check(Inventory.ITEMS.has("animal_rat_demon") and Inventory.ITEMS.has("animal_piranha"), "rat and piranha in the Creative animals tab")
	check(not Carnet.node("viande").is_empty() and not Carnet.node("cuire").is_empty(), "notebook: meats and cooking")
	check(WorldScript.death_message("rat_demon").contains("rats") and WorldScript.death_message("piranha").contains("piranhas"), "death messages for the hostiles")
	check(Meat.mesh("viande_rat_demon").get_surface_count() == 1 and Meat.mesh("filet_piranha").get_surface_count() == 1, "meat models made by the game")

	# --- C. Dans le monde. ---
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
	w.set_game_mode(Inventory.SURVIVAL)
	var manager = w.animals
	check(manager.by_species.has("rat_demon") and manager.by_species.has("piranha"), "the world has demon rats and piranhas")
	var hits := [0]
	manager.attacked.connect(func(_a, _f, _d, _p): hits[0] += 1)
	var rousings := [0]
	manager.roused.connect(func(_a, _f): rousings[0] += 1)
	var defeats := [0]
	manager.defeated.connect(func(_a, _f): defeats[0] += 1)

	# Un groupe de rats : réveillés, le joueur à 5 m (ils le voient à 8 m).
	var rat_family = family_of("rat_demon")
	jump_to(rat_family.home + Vector2(30.0, 0.0))
	run(0.3)
	jump_to(rat_family.home + Vector2(5.0, 0.0))
	run(0.2)
	check(rat_family.level == Animals.NEAR and rat_family.born, "the rat family is simulated near the player")
	for rat in rat_family.members:
		rat.state = Species.WATCH
		rat.time_left = 0.0
		rat.think = 0.0
		rat.angry = 0.0
		rat.position = Vector3(rat_family.home.x, w.terrain.height_at(rat_family.home.x, rat_family.home.y), rat_family.home.y)
	var from: Vector3 = w.player.global_position
	var most_biters := 0
	var biters_seen := {}
	for step in range(300):
		manager._read_observer()
		w.player.global_position = from
		manager.update(DT)
		most_biters = maxi(most_biters, manager._biters.size())
		for biter in manager._biters:
			biters_seen[biter] = true
	check(rousings[0] >= 1, "the rats see the player and cry out")
	var angry := 0
	for rat in rat_family.members:
		angry += 1 if rat.angry > 0.0 else 0
	check(angry == rat_family.members.size(), "the whole family is angry")
	check(hits[0] > 0, "in Survival the rats bite")
	check(most_biters <= Animals.MAX_BITERS and most_biters >= 1, "%d biters at most at a time (limit %d)" % [most_biters, Animals.MAX_BITERS])

	# Créatif : ils ne mordent jamais, même fâchés.
	w.set_game_mode(Inventory.CREATIVE)
	hits[0] = 0
	for step in range(150):
		manager._read_observer()
		w.player.global_position = from
		manager.update(DT)
	check(hits[0] == 0, "in Creative the rats never hurt")
	w.set_game_mode(Inventory.SURVIVAL)

	# Frappé : un éclat et un recul ; battu : sa viande au sol.
	var rat = rat_family.members[0]
	rat.state = Species.WATCH
	rat.airborne = false
	rat.leaping = false
	var spot := Vector2(from.x + 1.2, from.z)
	rat.position = Vector3(spot.x, w.terrain.height_at(spot.x, spot.y), spot.y)
	var before: Vector3 = rat.position
	check(w.hit_animal(rat, rat_family, 5, from) == "touche" and rat.flash > 0.0, "hit: the rat flashes")
	check(rat.leaping and Vector2(rat.target.x - from.x, rat.target.y - from.z).length() > Vector2(before.x - from.x, before.z - from.z).length() + 0.3, "hit: the rat is knocked back")
	var items_before: int = w.ground.entries.size()
	check(w.hit_animal(rat, rat_family, 15, from) == "abattu", "beaten (15 health)")
	run(Animals.DEFEAT_TIME + 0.3)
	# 0.0.9.58 : enregistrer pendant qu'un battu s'éteint : il part tout de suite, sa viande tombe.
	var fading = rat_family.members[-1]
	var meats: int = w.ground.entries.size()
	var before_save: int = rat_family.members.size()
	w.hit_animal(fading, rat_family, 99, from)
	manager.finish_defeated()
	check(not rat_family.members.has(fading) and rat_family.members.size() == before_save - 1 and w.ground.entries.size() == meats + 1, "saved while a beaten rat fades: it is gone, its meat is on the ground")
	var meat_found := false
	for index in range(items_before, w.ground.entries.size()):
		meat_found = meat_found or w.ground.entries[index].item.get("objet", "") == "viande_rat_demon"
	check(defeats[0] >= 1 and meat_found, "a beaten rat leaves its meat on the ground")

	# 0.0.9.46 (#397) : plus faciles : plus lents, une pause après chaque morsure ou coup reçu, et le coup touche celui qu'on
	# visait au clic.
	var info: Dictionary = Species.SPECIES.rat_demon
	var hunt: float = float(info.run) * 1.1
	check(hunt <= 2.1 and hunt / float(info.gait) / 0.4 <= 1.7, "rats: %.1f m/s in pursuit, %.1f hops a second" % [hunt, hunt / float(info.gait) / 0.4])
	check(int(info.health) == 15 and info.bite == [1, 2] and float(info.bite_every) == 1.5, "their health and bites have not changed")
	rat = rat_family.members[1]
	for other in rat_family.members:
		if other != rat:
			other.position = Vector3(rat_family.home.x - 40.0, 0.0, rat_family.home.y)
	jump_to(rat_family.home)
	w.player.rotation = Vector3.ZERO
	from = w.player.global_position
	await frames(3)
	w.player.global_position = from
	w.player.camera.global_transform = Transform3D(Basis.IDENTITY, from + Vector3.UP * 1.5)
	var eye: Vector3 = w.player.camera.global_position
	# Posé par rapport au regard : devant (z négatif), de côté (x).
	var put := func(x: float, z: float) -> void:
		rat.leaping = false
		rat.airborne = false
		rat.position = Vector3(from.x + x, w.terrain.height_at(from.x + x, from.z + z), from.z + z)
		rat.health = 15.0
		rat.heading = 0.0
	put.call(0.0, -1.6)
	w.player.camera.look_at(rat.position + Vector3.UP * 0.17)
	var aimed: Dictionary = w.aimed_animal({})
	check(not aimed.is_empty() and aimed.animal == rat, "the rat is aimed at when we click")
	put.call(1.0, -1.6)
	check(w.aimed_animal({}).is_empty(), "it has moved a metre aside: no longer under the cross")
	w._strike_aimed_animal(aimed)
	check(rat.health == 10.0, "it is hit all the same")
	put.call(0.0, 1.5)
	w._strike_aimed_animal(aimed)
	check(rat.health == 15.0, "gone behind us: missed")
	put.call(0.0, -w.player.break_reach - 1.5)
	w._strike_aimed_animal(aimed)
	check(rat.health == 15.0, "out of reach: missed")
	put.call(0.0, -1.6)
	w.strike_animal_later(0.2)
	put.call(0.8, -1.6)
	await create_timer(0.4).timeout
	check(rat.health == 10.0, "the same through the real strike, 0.2 s later")
	# Frappé : il souffle une seconde avant de revenir.
	put.call(0.0, -1.6)
	w.hit_animal(rat, rat_family, 5, from)
	run(0.35)
	var stopped: Vector3 = rat.position
	var still := 0.0
	while still < 3.0 and rat.position.distance_to(stopped) < 0.02:
		run(DT)
		w.player.global_position = from
		still += DT
	check(still > 0.6 and still < 1.5, "hit: it stops for a moment (%.1f s) then comes back" % still)
	# Il mord, puis s'arrête : même si on recule.
	put.call(0.0, -0.9)
	rat.health = 15.0
	rat.rests_until = -1.0
	rat.bite_wait = 0.0
	rat.think = 0.0
	rat.angry = 20.0
	hits[0] = 0
	var waited := 0.0
	while waited < 3.0 and hits[0] == 0:
		run(DT)
		w.player.global_position = from
		waited += DT
	stopped = rat.position
	w.player.global_position = from + Vector3(0.0, 0.0, 3.0)
	still = 0.0
	while still < 4.0 and rat.position.distance_to(stopped) < 0.02:
		run(DT)
		still += DT
	check(hits[0] == 1 and still > 1.2 and still < 2.0, "after a bite it stops too (%.1f s, bite included), then follows us" % still)

	# 0.0.9.47 : ils nous ont suivis à 50 m de chez eux : toujours visés et frappés (avant : plus rien au-delà de 30 m).
	rat = rat_family.members[1]
	rat.angry = 20.0
	var trail: Vector2 = rat_family.home - rat_family.home.normalized() * 50.0
	jump_to(trail)
	from = w.player.global_position
	w.player.rotation = Vector3.ZERO
	w.player.camera.global_transform = Transform3D(Basis.IDENTITY, from + Vector3.UP * 1.5)
	rat.position = Vector3(from.x, w.terrain.height_at(from.x, from.z - 1.6), from.z - 1.6)
	rat.health = 15.0
	rat.heading = 0.0
	w.player.camera.look_at(rat.position + Vector3.UP * 0.17)
	aimed = w.aimed_animal({})
	check(not aimed.is_empty() and aimed.animal == rat, "a rat that followed us 50 m from home can still be aimed at")
	w._strike_aimed_animal(aimed)
	check(rat.health == 10.0, "and hit")
	# Une famille en chasse reste simulée de près, même au-delà de sa distance ; calmée, elle ne l'est plus.
	rat.angry = 20.0
	w.player.global_position = Vector3(rat_family.home.x + manager.near_zones * Animals.ZONE + Animals.LEVEL_MARGIN + 20.0, from.y, rat_family.home.y)
	manager._read_observer()
	rat_family.level = Animals.NEAR
	manager._update_levels()
	check(rat_family.level == Animals.NEAR, "a hunting family stays simulated near the player")
	for other in rat_family.members:
		other.angry = 0.0
	manager._update_levels()
	check(rat_family.level != Animals.NEAR, "calm again: simulated from afar as before")
	# Mode « Frapper » (Alt + B) : un vrai clic frappe le rat, à mains nues et armé, en Survie et en Créatif ; dans le vide aussi,
	# le bras part, et rien ne se casse.
	jump_to(rat_family.home)
	from = w.player.global_position
	w.player.left_mode = w.player.STRIKE_MODE
	for mode in [Inventory.SURVIVAL, Inventory.CREATIVE]:
		w.set_game_mode(mode)
		for held in ["", "gourdin"]:
			w.inventory.put("bar", w.inventory.selected(), {} if held == "" else {"objet": held})
			w.apply_held()
			w.player.global_position = from
			w.player.camera.global_transform = Transform3D(Basis.IDENTITY, from + Vector3.UP * 1.5)
			put.call(0.0, -1.6)
			w.player.camera.look_at(rat.position + Vector3.UP * 0.17)
			w.player._weapon_ready_at = 0.0
			var ground_before: int = w.terrain_edits
			w.player._break_once()
			await create_timer(0.8).timeout
			check(rat.health < 15.0 and w.terrain_edits == ground_before, "Frapper, %s, %s: the rat is hit, the ground intact" % [mode, held if held != "" else "bare hands"])
			rat.position = Vector3(from.x - 40.0, 0.0, from.z)
			w.player.camera.global_transform = Transform3D(Basis.IDENTITY, from + Vector3.UP * 1.5)
			w.player.camera.look_at(from + Vector3(0.3, 0.0, -0.6))
			w.player._weapon_ready_at = 0.0
			check(not w.player._break_once() and w.player._weapon_ready_at > 0.0 and w.terrain_edits == ground_before, "Frapper, %s, %s: aiming at the ground, a strike in the air, nothing dug" % [mode, held if held != "" else "bare hands"])
	w.player.left_mode = 0
	w.inventory.put("bar", w.inventory.selected(), {})
	w.apply_held()
	w.set_game_mode(Inventory.SURVIVAL)

	# Piranhas : toujours dans l'eau ; le joueur qui nage dans leur lac est mordu ; battu : le filet flotte.
	var shoal = family_of("piranha")
	jump_to(shoal.home + Vector2(40.0, 0.0))
	run(0.3)
	var surface: float = w.water_surface(shoal.home)
	w.player.global_position = Vector3(shoal.home.x, surface - 1.2, shoal.home.y)
	manager._read_observer()
	manager._update_levels()
	run(0.2)
	check(shoal.level == Animals.NEAR and shoal.born, "the piranha shoal is simulated near the player")
	hits[0] = 0
	var dry := 0
	from = w.player.global_position
	for step in range(240):
		manager._read_observer()
		w.player.global_position = from
		manager.update(DT)
		for one in shoal.members:
			if one.position.y > w.water_surface(Vector2(one.position.x, one.position.z)) + 0.01 or one.position.y < w.terrain.height_at(one.position.x, one.position.z) - 0.01:
				dry += 1
	check(dry == 0, "piranhas always stay in the water")
	check(hits[0] > 0, "a swimmer in their lake gets bitten")
	var piranha = shoal.members[0]
	items_before = w.ground.entries.size()
	check(w.hit_animal(piranha, shoal, 15, from) == "abattu", "a piranha is beaten in one hard hit (10 health)")
	run(Animals.DEFEAT_TIME + 0.3)
	var fillet := -1
	for index in range(items_before, w.ground.entries.size()):
		if w.ground.entries[index].item.get("objet", "") == "filet_piranha":
			fillet = index
	check(fillet >= 0, "a beaten piranha leaves its fillet")
	if fillet >= 0:
		var at: Vector3 = w.ground.entries[fillet].position
		check(absf(at.y - w.water_surface(Vector2(at.x, at.z))) < 0.15, "the fillet floats at the surface")

	# Cuisson : une viande crue en main, au-dessus d'un feu allumé ; 6 s par morceau.
	w.set_game_mode(Inventory.SURVIVAL)
	var dry_spot: Vector2 = rat_family.home + Vector2(2.0, 2.0)
	jump_to(dry_spot)
	var fire_at := Vector3(dry_spot.x + 1.0, w.terrain.height_at(dry_spot.x + 1.0, dry_spot.y), dry_spot.y)
	w.ground.add_at({"objet": "feu_camp", "allume": 1, "brule": 600.0}, fire_at)
	var fire_index: int = w.ground.entries.size() - 1
	w.inventory.put("bar", w.inventory.selected(), {"objet": "viande_rat_demon", "nombre": 2})
	check(w.fire_use_for(w.ground.entries[fire_index].item) == "cuire", "raw meat over a lit fire: cook")
	check(w.fire_seconds("cuire") == Meat.COOK_SECONDS, "cooking takes 6 s a piece")
	check(w.do_fire_use_at("cuire", fire_index), "one piece cooked")
	var cooked := 0
	var raw := 0
	for place: Array in w.inventory._places():
		var there: Dictionary = w.inventory.item(place[0], place[1])
		cooked += Inventory.count(there) if there.get("objet", "") == "viande_rat_demon_cuite" else 0
		raw += Inventory.count(there) if there.get("objet", "") == "viande_rat_demon" else 0
	check(cooked == 1 and raw == 1, "one cooked, one still raw (cooked %d, raw %d)" % [cooked, raw])
	var unlit: Dictionary = w.ground.entries[fire_index].item.duplicate()
	unlit.allume = 0
	w.inventory.put("bar", w.inventory.selected(), {"objet": "filet_piranha", "nombre": 1})
	check(w.fire_use_for(unlit) == "cuire_eteint" and w.fire_use_for(w.ground.entries[fire_index].item) == "cuire", "only a lit fire cooks; an unlit one says so (#350)")
	# 0.0.9.13 (#350) : le clic droit maintenu sur un feu allumé cuit (avant : il mangeait la viande crue).
	check("cuire" in w.FIRE_HOLD_USES and not "manger" in w.FIRE_HOLD_USES, "holding right click on a lit fire cooks, never eats (#350)")

	# 0.0.9.58 (test du jeu : un rat poussait sans fin contre le tronc qui le séparait du joueur) : il en fait le tour.
	# 0.0.9.59 : sans le feu allumé plus haut (il les tient à distance : feu_rats_test.gd).
	w.ground.remove(fire_index)
	w._burn_wait = 0.0
	w._update_fire(0.01)
	jump_to(rat_family.home)
	from = w.player.global_position
	for radius: float in [0.25, 0.5, 0.9]:
		var trunk := StaticBody3D.new()
		trunk.add_to_group("trees")
		var column := CollisionShape3D.new()
		column.shape = CylinderShape3D.new()
		column.shape.radius = radius
		column.shape.height = 8.0
		trunk.add_child(column)
		w.add_child(trunk)
		trunk.global_position = from + Vector3(1.2 + radius, 0.0, 0.0)
		await frames(3)
		var around = rat_family.members[2]
		var start := Vector2(from.x + 2.6 + radius * 2.0, from.z)
		around.position = Vector3(start.x, w.terrain.height_at(start.x, start.y), start.y)
		around.state = Species.WATCH
		around.time_left = 0.0
		around.airborne = false
		around.leaping = false
		around.angry = 30.0
		for other in rat_family.members:
			if other != around:
				other.position = Vector3(rat_family.home.x - 40.0, 0.0, rat_family.home.y)
		var closest := 99.0
		var took := 0.0
		for step in range(roundi(12.0 / DT)):
			manager._read_observer()
			w.player.global_position = from
			manager.update(DT)
			closest = minf(closest, Vector2(around.position.x - from.x, around.position.z - from.z).length())
			if closest < 1.15:
				took = step * DT
				break
		check(closest < 1.15, "a trunk of %d cm between them: the rat walks around it (%.1f m from the player, %.1f s)" % [roundi(radius * 200.0), closest, took])
		trunk.free()

	w.queue_free()
	await frames(2)
	Store.delete_folder(FOLDER)
	print("%d/%d checks passed" % [checks - failures, checks])
	quit(1 if failures > 0 else 0)
