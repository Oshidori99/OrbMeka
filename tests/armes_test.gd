extends SceneTree
# 0.0.8.83 (demande de l'utilisateur : les premières armes, de la préhistoire) : épieu et gourdin.
# - Objets : images (Blender), modèles, une arme à la fois par case, Créatif (Outils : épieu, épieu durci, gourdin).
# - O + F : Tailler un épieu (branche droite + éclat, l'éclat perd 2 usages), Faire un gourdin (bois épais + éclat, 1).
# - Durcir au feu : l'épieu en main, clic droit maintenu en visant un feu allumé (5 s) : durci, deux fois plus d'usages.
# - Clic gauche : un coup à vide (il ne casse ni ne creuse rien), un seul à la fois ; carnet de route.
const Inventory = preload("res://scripts/inventory.gd")
const Rules = preload("res://scripts/crafting_rules.gd")
const Fire = preload("res://scripts/fire.gd")
const ItemIcons = preload("res://scripts/item_icons.gd")
const Carnet = preload("res://scripts/carnet.gd")
const CarnetUI = preload("res://scripts/carnet_ui.gd")
const Animations = preload("res://scripts/character_animations.gd")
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
	for id in ["epieu", "durcir", "gourdin"]:
		var entry := Carnet.node(id)
		check(not entry.is_empty() and CarnetUI.picture(entry.image) != null, "Carnet de route: %s, with its picture" % id)
	# Fabrication.
	check(Rules.fits_more("hampe", {"objet": "branche", "epaisseur": 3.0, "fin": 2.4, "longueur": 1.6}) and not Rules.fits_more("hampe", {"objet": "branche", "epaisseur": 3.0, "fin": 2.4, "longueur": 0.6}) and not Rules.fits_more("hampe", {"objet": "branche", "epaisseur": 8.0, "fin": 6.0, "longueur": 1.6}), "spear: a straight branch 2 to 4.5 cm thick, 1.2 to 2.5 m long")
	check(Rules.fits_more("massue", {"objet": "branche", "epaisseur": 7.0, "fin": 5.0, "longueur": 0.7}) and not Rules.fits_more("massue", {"objet": "branche", "epaisseur": 2.0, "fin": 1.5, "longueur": 0.7}), "club: thick wood, 4 to 10 cm, 40 cm to 1 m")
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
	world.queue_free()
	await frames(2)
	print("RESULT: %d weapon checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
