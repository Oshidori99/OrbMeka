extends SceneTree
# 0.0.8.65 (demandes de l'utilisateur) : Écorcer / Éplucher (noisette décortiquée au caillou, pomme épluchée à l'éclat,
# coquilles et épluchures) ; bois écorcé en 1 à 5 fois selon son épaisseur (nom, détails, barre) ; feu nourri selon le
# poids du bois, charbon 4 h, 24 h au plus ; feuilles tombées à côté du bois ; torche plantée debout, reprise allumée,
# qui éclaire dans l'une ou l'autre main ; grottes : obscurité peu à peu, écho, gouttes.
const Inventory = preload("res://scripts/items/inventory.gd")
const Rules = preload("res://scripts/items/crafting_rules.gd")
const Health = preload("res://scripts/player/health.gd")
const Fire = preload("res://scripts/items/fire.gd")
const GroundItems = preload("res://scripts/items/ground_items.gd")
const ItemIcons = preload("res://scripts/items/item_icons.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
var checks := 0
var failures := 0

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

func _run() -> void:
	# Les nouveaux objets.
	for id in ["noisette_decortiquee", "pomme_epluchee", "coquilles_noisette", "epluchures_pomme"]:
		check(Inventory.ITEMS.has(id) and ItemIcons.texture(id) != null and Inventory.CATEGORIES.filter(func(tab): return tab.objets.has(id)).size() == 1, "%s: an item with its picture, in the Creative catalog" % id)
	check(MenuImages.texture("ecorcer") != null and Rules.ACTION_NAMES.ecorcer == "Écorcer / Éplucher", "the action is « Écorcer / Éplucher », with its picture")
	# Éplucher.
	check(Rules.fits_more("bois", {"objet": "noisette"}) and Rules.fits_more("bois", {"objet": "pomme"}) and Rules.peel_tool_role({"objet": "noisette"}) == "casse" and Rules.peel_tool_role({"objet": "pomme"}) == "eclat", "a hazelnut is shelled with a pebble, an apple peeled with a flake")
	check(Rules.fits_more("casse", {"objet": "caillou", "taille": 3}) and not Rules.fits_more("eclat", {"objet": "ecorce"}) and not Rules.fits_more("eclat", {"objet": "coquilles_noisette"}) and Rules.fits_more("eclat", {"objet": "eclat_silex"}), "bark and shells are not sharp flakes")
	var apple := {"objet": "pomme", "taille": 2, "couleur": 1}
	var peeled := Rules.peel_result(apple)
	var peel := Rules.peel_piece(apple)
	check(peeled.objet == "pomme_epluchee" and peel.objet == "epluchures_pomme" and absf(float(peeled.pile[0].poids) + float(peel.pile[0].poids) - Inventory.instance_weight("pomme", apple)) <= 1.0, "a peeled apple and its peelings weigh the apple")
	check(Rules.peel_result({"objet": "noisette"}).objet == "noisette_decortiquee" and Rules.peel_piece({"objet": "noisette"}).objet == "coquilles_noisette", "a shelled hazelnut and its shells")
	# Manger.
	check(Health.food_points({"objet": "noisette"}) == -2 and Health.food_points({"objet": "noisette_decortiquee"}) == 4 and Health.food_points({"objet": "pomme", "couleur": 1}) == 15 and Health.food_points(Inventory.flat("pomme_epluchee", peeled.pile[0])) == 20, "food: hazelnut with its shell -2, shelled +4, apple 15, peeled 20")
	check(Health.edible({"objet": "noisette"}) and not Health.edible({"objet": "coquilles_noisette"}), "a hazelnut with its shell can still be eaten (it hurts) ; shells cannot")
	# Bois écorcé en plusieurs fois.
	check(Inventory.bark_total({"objet": "branche", "epaisseur": 3.0}) == 1 and Inventory.bark_total({"objet": "tronc", "epaisseur": 6.0}) == 2 and Inventory.bark_total({"objet": "tronc", "epaisseur": 14.0}) == 3 and Inventory.bark_total({"objet": "tronc", "epaisseur": 25.0}) == 5, "barks: a stick 1, small log 2, medium 3, big 5")
	var log := {"objet": "tronc", "essence": 2, "epaisseur": 14.0, "longueur": 0.5, "poids": 6000.0}
	var once: Dictionary = Inventory.flat("tronc", Rules.bark_result(log).pile[0])
	check(int(once.get("ecorcage", 0)) == 1 and int(once.get("ecorce", 0)) == 0 and float(once.poids) < 6000.0 and Inventory.item_name(once) == "Tronc de pin en partie écorcé" and Rules.fits_more("bois", once), "first barking: partly barked, lighter, still to bark")
	check(Inventory.detail_lines(once).has("Écorce : 2 sur 3") and is_equal_approx(Inventory.bark_left_share(once), 2.0 / 3.0), "details: « Écorce : 2 sur 3 » ; the brown bar at 2/3")
	var done: Dictionary = Inventory.flat("tronc", Rules.bark_result(Inventory.flat("tronc", Rules.bark_result(once).pile[0])).pile[0])
	check(int(done.get("ecorce", 0)) == 1 and not done.has("ecorcage") and Inventory.item_name(done) == "Tronc de pin écorcé" and not Rules.fits_more("bois", done) and absf(float(done.poids) - 6000.0 * Rules.BARK_SHARE) < 3.0, "third barking: barked, as light as before 0.0.8.65")
	check(Inventory.item_name({"objet": "branche", "essence": 1, "epaisseur": 2.0, "ecorce": 1}) == "Branche de noisetier écorcée" and Inventory.bark_removed({"objet": "tronc", "epaisseur": 25.0, "ecorce": 1}) == 5, "an older barked wood stays fully barked ; « écorcée » for a branch")
	# Feu.
	check(is_equal_approx(Inventory.fuel_minutes({"objet": "branche", "poids": 500.0}), 60.0) and is_equal_approx(Inventory.fuel_minutes({"objet": "branche", "poids": 500.0, "morte": 1}), 75.0) and Inventory.fuel_minutes({"objet": "branche", "poids": 500.0, "pourrie": 1}) < 60.0 and is_equal_approx(Inventory.fuel_minutes({"objet": "charbon"}), 240.0) and is_equal_approx(Fire.FIRE_MAX, 1440.0), "fire: 1 h for 500 g of wood, dead wood more, rotten less ; coal 4 h ; 24 h at most")
	check(Inventory.detail_lines({"objet": "tronc", "epaisseur": 8.0, "longueur": 0.4, "poids": 1000.0}).has("Au feu : 2 h 00"), "details: what it adds to a fire")
	# Torche plantée : debout, au sol.
	var planted := {"objet": "torche", "essence": 1, "epaisseur": 3.0, "longueur": 0.55, "plantee": 1, "rotation": 0.0}
	var standing := GroundItems._basis(planted)
	check(standing.y.normalized().dot(Vector3.UP) > 0.99 and is_equal_approx(GroundItems.lift(planted), 0.55 * 0.5 - GroundItems.PLANT_DEPTH), "a planted torch stands upright, a little in the ground")
	# Créatif : torches et torches fortes allumées à part (image avec une flamme).
	for id in ["torche", "torche_forte"]:
		var lit := Inventory.catalog_item(id + ":allumee")
		check(Inventory.CATEGORIES.filter(func(tab): return tab.objets.has(id) and tab.objets.has(id + ":allumee")).size() == 1 and Fire.is_lit(lit) and not Fire.is_lit(Inventory.catalog_item(id)) and is_equal_approx(float(lit.brule), Fire.TORCH_MINUTES[id]) and ItemIcons.for_value(lit) != ItemIcons.for_value(Inventory.catalog_item(id)), "Creative: %s unlit and lit, apart, the lit one with a flame" % id)
	# 0.0.9.8 (#339, signalé par l'utilisateur : elles ressemblaient à des bâtons) : torche, torche forte, archet : leur
	# image faite dans Blender (celle de la fabrication) ; allumées : leur flamme faite dans Blender.
	var MenuImages = load("res://scripts/menus/menu_images.gd")
	var pictures_ok := true
	for id in ["torche", "torche_forte", "archet"]:
		pictures_ok = pictures_ok and MenuImages.texture(id) != null and ItemIcons.texture(id) == MenuImages.texture(id)
	for id in ["torche", "torche_forte"]:
		pictures_ok = pictures_ok and MenuImages.texture(id + "_allumee") != null and ItemIcons.for_value(Inventory.catalog_item(id + ":allumee")) == MenuImages.texture(id + "_allumee")
	check(pictures_ok, "torch, strong torch, fire bow: their Blender pictures, lit ones with a Blender flame (#339)")
	# Dans le monde.
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await frames(10)
	world.player.set_physics_process(false)
	world.set_game_mode(Inventory.SURVIVAL)
	var inv: RefCounted = world.inventory
	for index in Inventory.HANDS + Inventory.POCKETS:
		inv.put("bar", index, {})
	world.health.value = 50
	inv._store().bar[inv.held_index()] = {"objet": "noisette", "pile": [{"diametre": 0.02}]}
	check(world.eat_held() == -2 and world.health.value == 48, "eating a hazelnut with its shell: -2")
	# Torche allumée dans la main qui n'est pas choisie : elle éclaire.
	var other: int = Inventory.HANDS[1] if inv.held_index() == Inventory.HANDS[0] else Inventory.HANDS[0]
	inv._store().bar[other] = {"objet": "torche", "pile": [{"essence": 1, "epaisseur": 3.0, "longueur": 0.55, "allume": 1, "brule": 300.0}]}
	world._update_hand_light()
	check(is_instance_valid(world.hand_light) and world.hand_light.visible, "a lit torch in the other hand lights too")
	# Torche plantée dans le sol visé, reprise allumée.
	world.finish_terrain()
	await frames(10)
	var eye: Vector3 = world.player.camera.global_position
	var query := PhysicsRayQueryParameters3D.create(eye, eye + Vector3(0.0, -60.0, -1.0))
	query.exclude = [world.player.get_rid()]
	var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(query)
	if world.torch_plantable(hit):
		inv._store().bar[other] = {}
		inv._store().bar[inv.held_index()] = {"objet": "torche", "pile": [{"essence": 1, "epaisseur": 3.0, "longueur": 0.55, "allume": 1, "brule": 300.0}]}
		var before: int = world.ground.entries.size()
		check(world.put_down_held(hit) and world.ground.entries.size() == before + 1 and int(world.ground.entries[-1].item.get("plantee", 0)) == 1, "a torch put down on soft ground is planted")
		var entry: Dictionary = world.ground.entries[-1]
		var picked := {"collider": world.ground.bodies[world.ground.entries.size() - 1], "position": entry.position}
		check(world.pick_up(picked) and inv.held().get("objet") == "torche" and Fire.is_lit(Inventory.flat("torche", inv.held().pile[-1])) and not inv.held().pile[-1].has("plantee"), "picked up again, still lit, no longer planted")
	else:
		print("NOTE: no soft ground under the player here, planting not checked in the world")
	# Grotte : l'obscurité vient en 5,5 s, la lumière revient en 2 s ; l'écho suit.
	world.sky_open = 1.0
	world._sky_target = 0.0
	world._sky_check = 100.0
	world._update_sky_open(1.0)
	check(absf(world.sky_open - (1.0 - 1.0 / 5.5)) < 0.01, "in a cave, darkness comes slowly (1 s: %.2f)" % world.sky_open)
	world.sky_open = 0.0
	world._sky_target = 1.0
	world._update_sky_open(1.0)
	check(absf(world.sky_open - 0.5) < 0.01, "going out, light comes back in 2 s")
	world.sky_open = 0.0
	world._update_cave_sound(0.1)
	check(world._cave_reverb != null and world._cave_reverb.wet > 0.2, "echo in a closed cave")
	# 0.0.8.79 : l'écho sur les sons du jeu (Effets, Ambiance), jamais sur le bus principal (menus, voix, musique).
	var echoes := func(bus_name: String) -> int:
		var bus := AudioServer.get_bus_index(bus_name)
		var found := 0
		for index in range(AudioServer.get_bus_effect_count(bus)):
			if AudioServer.get_bus_effect(bus, index) is AudioEffectReverb:
				found += 1
		return found
	check(echoes.call("Effets") == 1 and echoes.call("Ambiance") == 1 and echoes.call("Master") == 0 and echoes.call("Musique") == 0, "the cave echo is on game sounds only, never on menus, voices or music")
	world.queue_free()
	await frames(2)
	check(echoes.call("Effets") + echoes.call("Ambiance") + echoes.call("Master") == 0, "the echo is removed when leaving the game")
	print("RESULT: %d food and wood checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
