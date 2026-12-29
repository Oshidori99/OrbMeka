extends SceneTree
# 0.0.9.29 (#377), refait en 0.0.9.40 (#391) : les boussoles des animaux (scripts/animals/animal_detector.gd, animal_compass.gd).
# - Classement : chaque espèce à la distance de son animal le plus proche (membres simulés, sinon centre du territoire) ;
#   Tab : l'animal suivant de la liste (le plus proche d'abord), les absents passés ; clic droit : la liste ouverte.
# - Huit objets partout : onglet Animaux du Créatif (une case et son « + »), image, détails, carnet, en main et au sol.
# - Dans un monde : la boussole en haut de l'écran tant qu'on en tient une, l'image de l'animal et sa distance ; l'aiguille
#   suit le regard, à l'écran et en main ; une boussole d'une espèce ne montre qu'elle ; le choix gardé avec le monde.
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const Detector = preload("res://scripts/animals/animal_detector.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const ItemIcons = preload("res://scripts/items/item_icons.gd")
const Carnet = preload("res://scripts/items/carnet.gd")
const ReturnOrb = preload("res://scripts/items/return_orb.gd")
const Controls = preload("res://scripts/menus/controls.gd")
const GroundItems = preload("res://scripts/items/ground_items.gd")
const MeshArrays = preload("res://scripts/terrain/mesh_arrays.gd")
const AnimalSpecies = preload("res://scripts/animals/animal_species.gd")
const Store = preload("res://scripts/world/world_store.gd")
const WorldScene = preload("res://scenes/world.tscn")
const FOLDER := "res://.godot/essais/tests/detecteur_animaux/detecteur-test-monde"
const SEED := 2114718997
var checks := 0
var failures := 0

class FakeAnimal:
	var position := Vector3.ZERO
	func _init(at: Vector3) -> void:
		position = at

class FakeFamily:
	var species := ""
	var home := Vector2.ZERO
	var born := false
	var members: Array = []
	func _init(kind: String, at: Vector2, animals: Array = []) -> void:
		species = kind
		home = at
		members = animals
		born = not animals.is_empty()

class FakeManager:
	var families: Array = []

func _initialize() -> void:
	Essais.du_test("detecteur_animaux")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _run() -> void:
	# --- A. Classement et espèce suivante. ---
	var manager := FakeManager.new()
	manager.families = [
		FakeFamily.new("piranha", Vector2(200, 0)),
		FakeFamily.new("renard", Vector2(0, 30), [FakeAnimal.new(Vector3(0, 0, 10)), FakeAnimal.new(Vector3(0, 0, 25))]),
		FakeFamily.new("renard", Vector2(0, -60)),
		FakeFamily.new("rat_demon", Vector2(20, 0)),
	]
	var ranked: Array = Detector.ranking(manager, Vector3.ZERO)
	check(ranked.map(func(entry: Array) -> String: return str(entry[1])) == ["renard", "rat_demon", "piranha"] and is_equal_approx(float(ranked[0][0]), 10.0) and ranked[0][2] == Vector3(0, 0, 10), "each species at its nearest animal (simulated members, else the territory), nearest first")
	check(Detector.shown(ranked, "") == ranked[0] and Detector.shown(ranked, "piranha") == ranked[2] and Detector.shown(ranked, "pic") == [], "shown: the chosen species, the nearest without a choice, nothing for an absent one")
	# Tab : la patte (le plus proche), puis les espèces présentes, dans l'ordre des portraits du jeu ; puis la patte.
	var present: Array = AnimalSpecies.names().filter(func(species: String) -> bool: return species in ["renard", "rat_demon", "piranha"])
	var order: Array = []
	var current := ""
	for step in range(4):
		current = Detector.next_choice(ranked, current)
		order.append(current)
	check(order == present + [""] and present.size() == 3, "Tab: the present species in the order of the portraits, then the nearest again (%s)" % str(order))
	check(Detector.next_choice(ranked, "", -1) == present[2] and Detector.next_choice(ranked, "pic") in present, "wheel up: the one before; from an absent species: the next present one")
	check(Detector.ranking(FakeManager.new(), Vector3.ZERO).is_empty() and Detector.next_choice([], "renard") == "" and Detector.shown([], "") == [], "no animal: nothing shown")
	check(Controls.ACTIONS.has("compass_next") and int(Controls.ACTIONS.compass_next.default.key) == KEY_TAB, "Contrôles: Tab, and it can be changed")
	# --- B. Les huit boussoles partout. ---
	var ids: Array = Detector.ids()
	check(ids.size() == AnimalSpecies.names().size() + 1 and ids.all(func(id: String) -> bool: return Inventory.ITEMS.has(id) and str(Inventory.ITEMS[id].forme) == "boussole" and Detector.is_detector({"objet": id})), "one compass for all the animals, and one for each species (%d)" % ids.size())
	check(Inventory.item_name({"objet": Detector.ID}) == "Boussole des animaux" and Inventory.item_name({"objet": "boussole_renard"}) == "Boussole à renards" and Detector.species_of({"objet": "boussole_rat_demon"}) == "rat_demon" and Detector.species_of({"objet": Detector.ID}).is_empty() and not Detector.is_detector({"objet": ReturnOrb.ID}), "their names and their species")
	var pictures := {}
	for id: String in ids:
		var picture := ItemIcons.texture(id)
		if picture != null and picture.get_width() == 192:
			pictures[picture.resource_path] = true
	check(pictures.size() == ids.size(), "a picture of its own for each (Blender)")
	check(Inventory.detail_lines(Inventory.catalog_item(Detector.ID)).any(func(line) -> bool: return str(line).contains("Tab")) and Inventory.detail_lines({"objet": "boussole_pic"}).any(func(line) -> bool: return str(line).contains("que cet animal")), "their details")
	check(Inventory.variants({"objet": Detector.ID}).map(func(value: Dictionary) -> String: return value.objet).size() == AnimalSpecies.names().size() and Inventory.variants({"objet": "boussole_pic"}).is_empty(), "Créatif: the « + » of the compass gives one for each species")
	check(Carnet.NODES.any(func(node: Dictionary) -> bool: return node.id == "detecteur_animaux" and node.parent == "voler" and node.apres == Carnet.CREATIVE_HEAD and ids.all(func(id: String) -> bool: return Array(node.objets).has(id))), "their case in the carnet, in the branch « Créatif et développeur » (0.1.2.5)")
	# Le modèle : un seul pour toutes, seule l'image du centre change.
	var whole: Mesh = Detector.mesh()
	var fox: Mesh = Detector.mesh("renard")
	var middle := func(mesh: Mesh) -> Texture2D:
		for surface in range(mesh.get_surface_count()):
			var look := mesh.surface_get_material(surface) as StandardMaterial3D
			if look.resource_name == "Centre":
				return look.albedo_texture
		return null
	var box := whole.get_aabb()
	check(whole.get_surface_count() == 4 and absf(box.size.x - 0.092) < 0.008 and box.size.y < 0.025 and absf(box.position.y) < 0.004, "the model at its real size, 9 cm, lying flat (%s)" % str(box))
	check(whole != fox and middle.call(whole) != null and middle.call(fox) != null and middle.call(whole) != middle.call(fox) and whole.surface_get_material(0) == fox.surface_get_material(0) and Detector.mesh("renard") == fox, "only the picture in the middle changes; each one made once")
	check(Detector.mesh("", "Aiguille").get_aabb().position.z < -0.03 and Detector.mesh("renard", "Aiguille") == Detector.mesh("", "Aiguille"), "the needle apart, for the hand, pointing ahead")
	var ground = GroundItems.new()
	check(ground._mesh({"objet": "boussole_renard"}) == fox and ground._plain_material({"objet": "boussole_renard"}) == null and is_equal_approx(GroundItems.size_of({"objet": "boussole_renard"}), 1.25) and GroundItems.lift({"objet": "boussole_renard"}) < 0.03, "on the ground: the model, lying flat")
	ground.free()
	# --- C. Dans un monde. ---
	Store.delete_folder(FOLDER)
	var w: Node3D = WorldScene.instantiate()
	w.terrain_seed = SEED
	w.generation_options = Generation.defaults()
	w.save_folder = FOLDER
	w.load_distance = 4
	root.add_child(w)
	for index in range(5):
		await process_frame
	w.player.set_physics_process(false)
	var ui = w.inventory_ui
	check(ui.compass_slot.get_index() == ui.animal_row.get_child_count() - 1 and ui.compass_slot.tooltip_text == "Boussole des animaux" and ui.animal_row.get_child_count() == AnimalSpecies.names().size() + 1, "Créatif: one case at the end of the Animals tab, after the eggs")
	ui.open()
	ui.show_category(ui.ANIMALS_TAB)
	check(ui.compass_slot.more, "Créatif: with its « + »")
	ui._toggle_more(ui.compass_slot, true)
	var offered: Array = ui.more_nodes.duplicate()
	check(offered.map(func(slot) -> String: return slot.item.objet) == Inventory.variants({"objet": Detector.ID}).map(func(value: Dictionary) -> String: return value.objet) and offered.all(func(slot) -> bool: return slot.visible and slot.get_index() < ui.compass_slot.get_index()) and not ui.animal_buttons.ecureuil.visible and ui.compass_slot.opened, "« + »: the seven others, in the place of the eggs (%d)" % offered.size())
	ui.compass_slot.clicked.emit(MOUSE_BUTTON_LEFT)
	ui.compass_slot.clicked.emit(MOUSE_BUTTON_LEFT)
	check(ui.cursor_item.get("objet", "") == Detector.ID and Inventory.count(ui.cursor_item) == 2, "left click: one, then two (like a tool)")
	ui.cursor_item = {}
	ui.cursor_from = []
	offered[2].clicked.emit(MOUSE_BUTTON_LEFT)
	check(str(ui.cursor_item.get("objet", "")).begins_with(Detector.PREFIX) and Inventory.count(ui.cursor_item) == 1, "one of the « + »: taken the same way (%s)" % str(ui.cursor_item.get("objet", "")))
	ui.cursor_item = {}
	ui.cursor_from = []
	ui._close_more()
	await process_frame
	check(ui.animal_buttons.ecureuil.visible and not ui.compass_slot.opened and ui.animal_row.get_child_count() == AnimalSpecies.names().size() + 1, "« + » closed: the eggs are back")
	ui.close()
	w._update_detector(0.1)
	check(not is_instance_valid(w.detector_hud) or not w.detector_hud.visible, "not held: no compass")
	w.inventory.put("bar", w.inventory.selected(), {})
	w.inventory.put("bar", w.inventory.selected(), Inventory.catalog_item(Detector.ID))
	check(Detector.is_detector(w.inventory.held()), "held in hand")
	w._update_detector(0.1)
	var hud = w.detector_hud
	var first := str(Detector.shown(w.detector_ranked, w.detector_species)[1])
	check(is_instance_valid(hud) and hud.visible and hud.picture == Detector.centre("") and hud.distance.ends_with(" m") and hud.all and not hud.alone and not hud.list.visible, "held: the compass, the paw (all of them), the distance of the nearest (%s, %s)" % [first, hud.distance])
	check(hud.angles.size() == w.detector_ranked.size() and hud.order.size() == hud.angles.size() and hud.order[-1] == first and hud.order[0] == str(w.detector_ranked[-1][1]), "all the animals at once, a needle each, the nearest in front (%s)" % ", ".join(hud.order))
	var shown_points: int = w.player.hand_view.needle_points.filter(func(point) -> bool: return point.visible).size()
	check(shown_points == hud.angles.size() and not w.player.hand_view.needle.visible, "in hand too: %d small needles" % shown_points)
	# Tab : l'animal suivant, aussitôt ; la liste se montre un moment, sans prendre la molette.
	var count: int = w.detector_ranked.size()
	var seen := []
	for step in range(count + 1):
		if step == 0:
			check(w.compass_next() and hud.list.visible and not hud.choosing and hud.list.chosen == w.detector_species, "Tab: the next animal at once, the list shown for a moment")
		else:
			w.compass_next()
		seen.append(w.detector_species)
		if not str(w.detector_species).is_empty() and (hud.species != w.detector_species or hud.picture != Detector.centre(w.detector_species) or hud.order[-1] != w.detector_species or hud.angles.size() != count):
			check(false, "the compass follows the choice, in front, the others still there (%s)" % w.detector_species)
	var distinct := {}
	for kind in seen:
		distinct[kind] = true
	check(count >= 3 and distinct.size() == count + 1 and seen[count] == "", "%d species, one after the other, then the nearest again (%s)" % [count, ", ".join(seen)])
	hud._process(3.0)
	check(not hud.list.visible, "the list goes away by itself")
	# Deux animaux au même endroit : celui qu'on a choisi devant, même plus loin ; « tous » : le plus proche.
	var pair := [[10.0, "renard", Vector3.ZERO], [80.0, "pic", Vector3.ZERO]]
	var fake = load("res://scripts/animals/animal_compass.gd").new()
	fake.show_animals(pair, "pic", false, {"renard": 1.0, "pic": 1.0}, 0.0)
	var chosen_front: bool = fake.order == ["renard", "pic"] and fake.distance == "80 m"
	fake.show_animals(pair, "", false, {"renard": 1.0, "pic": 1.0}, 0.0)
	check(chosen_front and fake.order == ["pic", "renard"] and fake.distance == "10 m", "two at the same place: the chosen one in front, even further away; all: the nearest")
	fake.free()
	# Clic droit : la liste reste ouverte, la molette y choisit ; un clic la ferme ; la boussole n'est jamais posée.
	var before: String = w.detector_species
	var slot_before: int = w.inventory.selected()
	check(w.feed_aimed_animal() and Detector.is_detector(w.inventory.held()) and hud.list.visible and hud.choosing and w.detector_species == before, "right click: handled, the list opened, nothing placed, nothing changed yet")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	hud._input(wheel)
	check(w.detector_species == Detector.next_choice(w.detector_ranked, before) and w.inventory.selected() == slot_before and hud.choosing, "wheel: the next animal, not the next case of the bar")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	hud._input(click)
	check(not hud.list.visible and not hud.choosing, "a click closes the list")
	# Le choix est gardé avec le monde.
	var chosen: String = w.detector_species
	check(w.player_data().detecteur.boussole == chosen and not chosen.is_empty(), "the choice is kept with the world")
	# Une boussole d'une seule espèce : elle seulement, même si une autre est plus proche ; Tab n'y change rien.
	var far := str(w.detector_ranked[-1][1])
	w.inventory.put("bar", w.inventory.selected(), {})
	w.inventory.put("bar", w.inventory.selected(), {"objet": Detector.PREFIX + far, "pile": [{}]})
	w.apply_held()
	w._update_detector(0.1)
	check(hud.visible and hud.species == far and hud.alone and hud.found and hud.order == [far] and hud.angles.size() == 1 and hud.picture == Detector.centre(far), "the compass of one species: only it (%s, %s)" % [far, hud.distance])
	check(w.compass_next() and hud.species == far and not hud.list.visible and w.detector_species == chosen, "Tab: nothing to choose with it")
	var saved: Array = w.detector_ranked
	w.detector_ranked = saved.filter(func(entry: Array) -> bool: return str(entry[1]) != far)
	w._detector_wait = 10.0
	w._update_detector(0.1)
	check(hud.species == far and not hud.found and hud.distance == "—" and hud.order.is_empty() and not w.player.hand_view.needle.visible, "none in this world: no needle, no distance")
	w._detector_wait = 0.0
	w._update_detector(0.1)
	var hand = w.player.hand_view
	check(is_instance_valid(hand) and is_instance_valid(hand.needle) and hand.needle.visible and is_equal_approx(angle_difference(hand.needle.rotation.y, -float(hud.angles[far])), 0.0), "in hand: the needle turns like on the screen")
	w.inventory.put("bar", w.inventory.selected(), {})
	w.inventory.put("bar", w.inventory.selected(), Inventory.catalog_item(Detector.ID))
	# La flèche : un animal devant, à droite, derrière.
	w.player.rotation = Vector3.ZERO
	w.player.camera.rotation = Vector3.ZERO
	var at: Vector3 = w.player.global_position
	check(absf(w.detector_angle(at + Vector3(0, 0, -10))) < 0.01 and absf(w.detector_angle(at + Vector3(10, 0, 0)) - PI / 2.0) < 0.01 and absf(absf(w.detector_angle(at + Vector3(0, 0, 10))) - PI) < 0.01, "the arrow: ahead 0, on the right +90°, behind 180°")
	w.inventory.put("bar", w.inventory.selected(), {})
	w._update_detector(0.1)
	check(not hud.visible, "put away: the compass is hidden")
	root.remove_child(w)
	w.free()
	Store.delete_folder(FOLDER)
	print("RESULT: %d detector checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
