extends SceneTree
# 0.0.8.83 (demande de l'utilisateur : les premières armes, de la préhistoire) : épieu et gourdin.
# - Objets : images (Blender), modèles, une arme à la fois par case, Créatif (Outils : épieu, épieu durci, gourdin).
# - O + F : Tailler un épieu (branche droite + éclat, l'éclat perd 2 usages), Faire un gourdin (bois épais + éclat, 1).
# - Durcir au feu : l'épieu en main, clic droit maintenu en visant un feu allumé (5 s) : durci, deux fois plus d'usages.
# - Clic gauche : un coup à vide (il ne casse ni ne creuse rien), un seul à la fois ; carnet de route.
# - 0.0.8.84 : lancer l'épieu (clic droit maintenu puis relâché) : il vole, se plante dans la terre (penché, enregistré),
#   tombe sur la pierre ; repris avec R ; un usage par lancer ; planté dans un tronc qui n'est plus là : il tombe.
const Inventory = preload("res://scripts/inventory.gd")
const Rules = preload("res://scripts/crafting_rules.gd")
const Fire = preload("res://scripts/fire.gd")
const ItemIcons = preload("res://scripts/item_icons.gd")
const Carnet = preload("res://scripts/carnet.gd")
const CarnetUI = preload("res://scripts/carnet_ui.gd")
const Animations = preload("res://scripts/character_animations.gd")
const SmoothTerrain = preload("res://scripts/smooth_terrain.gd")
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

func count_of(world: Node3D, id: String) -> int:
	return Rules.owned(world.inventory, id)

func find(world: Node3D, id: String) -> Dictionary:
	for place in Rules.places(world.inventory):
		var there: Dictionary = world.inventory.item(place[0], place[1])
		if there.get("objet") == id:
			return there.pile[-1] if there.has("pile") else there
	return {}

func _run() -> void:
	# Objets, images, modèles.
	for id in ["epieu", "gourdin"]:
		check(Inventory.ITEMS.has(id) and Inventory.is_weapon(id) and ItemIcons.texture(id) != null and Fire.wood_model(Inventory.catalog_item(id)) != null, "%s: an item, a weapon, its picture and its model" % id)
	var hard := Inventory.catalog_item("epieu:durci")
	check(int(hard.get("durci", 0)) == 1 and Inventory.item_name(hard) == "Épieu durci au feu" and ItemIcons.for_value(hard) != ItemIcons.texture("epieu") and Fire.wood_model(hard) != Fire.wood_model(Inventory.catalog_item("epieu")), "hardened spear: its name, its darker point (picture and model)")
	check(Inventory.helper_uses(hard) == 2 * Inventory.helper_uses(Inventory.catalog_item("epieu")), "a hardened spear lasts twice as long")
	check(Inventory.CATEGORIES.any(func(c): return c.id == "tools" and c.objets.has("epieu") and c.objets.has("epieu:durci") and c.objets.has("gourdin")), "Créatif: spear, hardened spear and club in the Outils tab")
	check(Inventory.one_at_a_time("epieu") and Inventory.one_at_a_time("gourdin"), "one weapon per slot")
	for clip in ["coup_epieu", "coup_gourdin", "lancer_epieu"]:
		check(Animations.PREMIERE.has(clip) and Animations.CLIPS.has(clip), "%s: first person and body animations" % clip)
	for id in ["epieu", "durcir", "gourdin", "lancer"]:
		var entry := Carnet.node(id)
		check(not entry.is_empty() and CarnetUI.picture(entry.image) != null, "Carnet de route: %s, with its picture" % id)
	# Fabrication.
	check(Rules.fits_more("hampe", {"objet": "branche", "epaisseur": 3.0, "fin": 2.4, "longueur": 1.6}) and not Rules.fits_more("hampe", {"objet": "branche", "epaisseur": 3.0, "fin": 2.4, "longueur": 0.6}) and not Rules.fits_more("hampe", {"objet": "branche", "epaisseur": 8.0, "fin": 6.0, "longueur": 1.6}), "spear: a branch 1.5 to 6 cm thick, 1 m long at least")
	check(Rules.fits_more("massue", {"objet": "branche", "epaisseur": 7.0, "fin": 5.0, "longueur": 0.7}) and not Rules.fits_more("massue", {"objet": "branche", "epaisseur": 2.0, "fin": 1.5, "longueur": 0.7}), "club: thick wood, 3 to 12 cm, 30 cm long at least")
	# 0.0.9.7 (signalé : jamais le bon bâton) : tordue, bûche ou trop longue : accepté ; le gros bout devient l arme, le reste est rendu.
	var long_hazel := {"objet": "tronc", "essence": 1, "epaisseur": 4.6, "fin": 1.0, "longueur": 3.2, "tordue": 1, "poids": 2000.0}
	var cut: Array = Rules.weapon_wood("hampe", long_hazel)
	check(Rules.fits_more("hampe", long_hazel) and is_equal_approx(float(cut[0].longueur), 2.0) and is_equal_approx(float(cut[1].longueur), 1.2) and float(cut[0].poids) + float(cut[1].poids) <= 2001.0 and float(cut[1].epaisseur) == float(cut[0].fin), "spear: a long bent hazel log is cut to 2 m, the thin end given back")
	var log := {"objet": "tronc", "essence": 0, "epaisseur": 9.0, "fin": 7.0, "longueur": 1.6, "poids": 6000.0}
	check(Rules.fits_more("massue", log) and is_equal_approx(float(Rules.weapon_wood("massue", log)[0].longueur), 0.8) and Rules.weapon_wood("massue", {"objet": "branche", "epaisseur": 6.0, "longueur": 0.9})[1].is_empty(), "club: a long log is cut to 80 cm (a few cm more: kept whole)")
	check(Rules.wood_refusal("hampe", {"objet": "branche", "epaisseur": 3.0, "longueur": 0.6}).contains("trop courte") and Rules.wood_refusal("massue", {"objet": "branche", "epaisseur": 1.0, "longueur": 0.6}).contains("trop fine"), "refusals say why (too short, too thin)")
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await frames(10)
	world.player.set_physics_process(false)
	world.set_game_mode(Inventory.SURVIVAL)
	var inv: RefCounted = world.inventory
	for index in Inventory.HANDS + Inventory.POCKETS:
		inv.put("bar", index, {})
	inv._store().bar[Inventory.HANDS[0]] = {"objet": "branche", "pile": [{"essence": 1, "epaisseur": 3.0, "fin": 2.4, "longueur": 1.6, "poids": 700.0}]}
	inv._store().bar[Inventory.POCKETS[0]] = {"objet": "eclat_silex", "pile": [{}]}
	world.toggle_crafting()
	await frames(2)
	var ui: CanvasLayer = world.crafting_ui
	ui.choose_action("epieu")
	ui.pick("hampe", Rules.more_choices(inv, "hampe")[0])
	ui.pick("eclat", Rules.more_choices(inv, "eclat")[0])
	check(ui.carve() and count_of(world, "epieu") == 1 and count_of(world, "branche") == 0, "Tailler un épieu: the branch becomes a spear")
	check(Inventory.helper_left(find(world, "eclat_silex")) == Inventory.helper_uses({"objet": "eclat_silex"}) - Rules.SPEAR_WEAR, "the flake loses %d uses" % Rules.SPEAR_WEAR)
	check(world.notebook.is_done("epieu"), "Carnet de route: Épieu ticked")
	inv._store().bar[Inventory.HANDS[1]] = {"objet": "branche", "pile": [{"essence": 0, "epaisseur": 7.0, "fin": 5.0, "longueur": 0.7, "poids": 1500.0}]}
	ui.choose_action("gourdin")
	ui.pick("massue", Rules.more_choices(inv, "massue")[0])
	ui.pick("eclat", Rules.more_choices(inv, "eclat")[0])
	check(ui.carve() and count_of(world, "gourdin") == 1 and world.notebook.is_done("gourdin"), "Faire un gourdin: thick wood becomes a club")
	world.toggle_crafting()
	await frames(2)
	# Le coup à vide : rien n'est cassé, un coup à la fois.
	# Les deux mains prises (gourdin, éclat) : l'épieu, trop long pour une poche, est posé au sol ; on le reprend en main.
	var spear: Dictionary = {}
	for entry in world.ground.entries:
		if entry.item.get("objet") == "epieu":
			spear = entry.item
	check(not spear.is_empty(), "hands full: the spear is put on the ground")
	inv._store().bar[Inventory.HANDS[0]] = Inventory.single(Inventory.flat("epieu", spear))
	inv.changed.emit()
	inv.select(Inventory.HANDS[0])
	await frames(2)
	check(world.player.armed() and world.player.strike_clip() == "coup_epieu", "spear in hand: armed, the thrust")
	# 0.0.8.85 (signalé par l'utilisateur : on ne voyait pas les armes en main de dos) : penchées vers l'extérieur du
	# corps, de chaque côté (miroir) ; un outil rangé dans le sac y est debout (avant : il pendait sous le sac).
	var tilt := {}
	for tag in ["G", "D"]:
		var model: MeshInstance3D = world.ground.held_model(Inventory.single(Inventory.catalog_item("epieu")))
		world.player._place_in_hand(model, Inventory.single(Inventory.catalog_item("epieu")), tag)
		tilt[tag] = model.transform.basis.y.normalized().x
		model.free()
	check(absf(tilt.G) > 0.3 and absf(tilt.D) > 0.3 and signf(tilt.G) != signf(tilt.D), "body view: a weapon held leans out of the body, on each side (%.2f, %.2f)" % [tilt.G, tilt.D])
	var bag := MeshInstance3D.new()
	world.player.add_child(bag)
	world.player._fill_bag(bag, [Inventory.single(Inventory.catalog_item("pioche_pierre"))])
	var in_bag: MeshInstance3D = bag.get_child(0) if bag.get_child_count() > 0 else null
	# 0.0.8.87 : le manche d'un outil est le long de +y de son modèle (tool_models.gd), pas z : c'est y qui doit monter
	# (la 0.0.8.85 vérifiait z, et la pioche était couchée vers l'arrière) ; montrée à 75 %.
	check(in_bag != null and in_bag.basis.y.normalized().y > 0.9 and in_bag.position.y < -0.1, "a pickaxe in the bag stands in it, the handle down in it, the head up (not lying out of it)")
	check(in_bag != null and absf(in_bag.basis.y.length() - world.player.BAG_TOOL_SCALE) < 0.01, "a tool in the bag is shown smaller (75 %)")
	var head_top: float = in_bag.position.y + in_bag.basis.y.y * float(Inventory.catalog_item("pioche_pierre").get("longueur", 1.0)) if in_bag != null else 0.0
	check(head_top > 0.12, "the tool's head sticks out above the bag's rim (%.2f m)" % head_top)
	bag.queue_free()
	world.player._weapon_ready_at = 0.0
	check(not world.player._break_once() and world.player._weapon_ready_at > 0.0, "left click with a weapon: a strike in the air, nothing broken")
	var again: float = world.player._weapon_ready_at
	world.player._break_once()
	check(is_equal_approx(world.player._weapon_ready_at, again), "one strike at a time")
	# Durcir au feu.
	var spot: Vector3 = world.player.global_position + Vector3(1.6, 0.0, 0.0)
	spot.y = world._rest_height(spot)
	var fire_index: int = world.ground.drop({"objet": "feu_camp", "allume": 1, "brule": 600.0}, spot + Vector3.UP * 0.2, spot, world._rest_height, 0.0)
	for wait in range(60):
		if not world.ground.entries[fire_index].has("hidden"):
			break
		await frames(1)
	await frames(8)
	world.player.camera.look_at(world.ground.bodies[fire_index].global_position + Vector3.UP * 0.1)
	await frames(2)
	check(world.hold_use() == "durcir" and is_equal_approx(world.fire_seconds("durcir"), Fire.HARDEN_SECONDS), "spear in hand, aiming at a lit fire: right click held hardens it (%d s)" % roundi(Fire.HARDEN_SECONDS))
	world.eat_press()
	for step in range(int(Fire.HARDEN_SECONDS * 10.0) + 10):
		world.step_eat(0.1, true)
	var held: Dictionary = Inventory.units(inv.held())[-1] if not Inventory.units(inv.held()).is_empty() else inv.held()
	check(inv.held().get("objet") == "epieu" and int(held.get("durci", 0)) == 1 and world.notebook.is_done("durcir"), "hardened in the fire; Carnet de route: Durcir au feu")
	check(world.hold_use() != "durcir", "a hardened spear is not hardened twice")
	# 0.0.8.84 : lancer l'épieu, loin du feu, vers le sol devant soi.
	world.ground.remove(fire_index, false)
	await frames(2)
	world.test_ground_kind = func(): return SmoothTerrain.DIRT
	world.player.camera.rotation = Vector3(-0.35, 0.0, 0.0)
	world.player.rotation.y = 0.0
	await frames(2)
	var uses_before := Inventory.helper_left(Inventory.units(inv.held())[-1])
	var count_before: int = world.ground.entries.size()
	check(world.hold_use() == "lancer", "spear in hand (Poser): right click held then released throws it")
	world.eat_press()
	for step in range(14):
		world.step_eat(0.1, true)
	check(world.throw_power(world.eat_time) > 0.99, "held 1.4 s: full strength")
	world.eat_release(world.player.get_target())
	check(inv.held().is_empty() and world.flying_spears.size() == 1, "released: the spear flies")
	for wait in range(400):
		if world.flying_spears.is_empty():
			break
		await physics_frame
	var stuck := -1
	for at in range(world.ground.entries.size()):
		if world.ground.entries[at].item.get("objet") == "epieu":
			stuck = at
	check(world.flying_spears.is_empty() and stuck >= 0 and world.ground.entries.size() == count_before + 1, "it lands")
	var landed: Dictionary = world.ground.entries[stuck].item if stuck >= 0 else {}
	var gone: float = Vector2(world.ground.entries[stuck].position.x - world.player.global_position.x, world.ground.entries[stuck].position.z - world.player.global_position.z).length() if stuck >= 0 else 0.0
	check(int(landed.get("plantee", 0)) == 1 and float(landed.get("penche", 0.0)) > PI * 0.5 and gone > 3.0, "stuck in the dirt, point down, %.1f m away" % gone)
	check(Inventory.helper_left(landed) == uses_before - 1 and world.notebook.is_done("lancer"), "a throw costs one use; Carnet de route: Lancer l'épieu")
	check(world.ground.to_array().any(func(saved): return saved.objet.get("objet") == "epieu" and int(saved.objet.get("plantee", 0)) == 1 and saved.objet.has("penche")), "saved with the world, stuck")
	# Reprendre avec R : en main, plus planté.
	world.player.global_position = world.ground.entries[stuck].position + Vector3(0.0, 0.2, 1.2)
	world.player.camera.look_at(world.ground.entries[stuck].position)
	await frames(3)
	check(world.pick_up(world.player.get_target()) and inv.held().get("objet") == "epieu" and not Inventory.units(inv.held())[-1].has("plantee") and not Inventory.units(inv.held())[-1].has("penche"), "picked up with R, no longer stuck")
	# Sur la pierre : il tombe (couché).
	world.test_ground_kind = func(): return SmoothTerrain.STONE
	world.player.camera.rotation = Vector3(-0.35, 0.0, 0.0)
	await frames(2)
	world.eat_press()
	for step in range(14):
		world.step_eat(0.1, true)
	world.eat_release(world.player.get_target())
	for wait in range(400):
		if world.flying_spears.is_empty():
			break
		await physics_frame
	var lying := {}
	for entry in world.ground.entries:
		if entry.item.get("objet") == "epieu":
			lying = entry.item
	check(not lying.is_empty() and int(lying.get("plantee", 0)) == 0, "on stone it falls, lying")
	world.test_ground_kind = Callable()
	# Planté dans un tronc qui n'est plus là : il tombe.
	var air: Vector3 = world.player.global_position + Vector3(3.0, 3.0, 3.0)
	var in_trunk: int = world.ground.add_at({"objet": "epieu", "essence": 1, "epaisseur": 3.0, "fin": 2.4, "longueur": 1.6, "poids": 600.0, "plantee": 2, "penche": PI * 0.5, "rotation": 0.0}, air)
	world._stuck_wait = 0.0
	world._step_stuck_spears(0.1)
	await frames(2)
	check(world.ground.entries.all(func(entry): return int(entry.item.get("plantee", 0)) != 2), "stuck in a trunk that is gone: it falls")
	# Usé : la pointe casse, il reste une branche.
	var tired := Inventory.catalog_item("epieu")
	tired.usure = 0
	var flight: Node3D = load("res://scripts/thrown_spear.gd").new()
	world.add_child(flight)
	flight.launch(tired, air, Vector3.DOWN, [])
	var branches_before: int = world.ground.entries.filter(func(entry): return entry.item.get("objet") == "branche").size()
	world.spear_landed(flight, tired, {}, Vector3.DOWN, 10.0)
	flight.queue_free()
	check(world.ground.entries.filter(func(entry): return entry.item.get("objet") == "branche").size() == branches_before + 1, "worn out: the point breaks, a branch is left")
	world.queue_free()
	await frames(2)
	print("RESULT: %d weapon checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
