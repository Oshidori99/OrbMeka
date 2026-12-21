extends SceneTree
# 0.0.9.29 (#377) : le détecteur d'animaux (scripts/animal_detector.gd).
# - Classement : chaque espèce à la distance de son animal le plus proche (membres simulés, sinon centre du territoire),
#   de la plus proche à la plus lointaine ; clic droit : l'espèce suivante, puis on revient à la plus proche.
# - Objet partout : onglet Animaux du Créatif (au bout des œufs), image, détails, carnet, en main et au sol (orbe ambre).
# - Dans un monde : la boussole en haut de l'écran tant qu'on le tient, son image et sa distance ; la flèche suit le regard.
const Generation = preload("res://scripts/world_generation.gd")
const Detector = preload("res://scripts/animal_detector.gd")
const Inventory = preload("res://scripts/inventory.gd")
const ItemIcons = preload("res://scripts/item_icons.gd")
const Carnet = preload("res://scripts/carnet.gd")
const ReturnOrb = preload("res://scripts/return_orb.gd")
const Store = preload("res://scripts/world_store.gd")
const WorldScene = preload("res://scenes/world.tscn")
const FOLDER := "res://.godot/detecteur-test-monde"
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
	check(Detector.shown(ranked, "") == ranked[0] and Detector.shown(ranked, "pic") == ranked[0] and Detector.shown(ranked, "piranha") == ranked[2], "shown: the chosen species, else the nearest")
	var order: Array = []
	var current := str(ranked[0][1])
	for step in range(4):
		current = Detector.next_species(ranked, current)
		order.append(current)
	check(order == ["rat_demon", "piranha", "renard", "rat_demon"], "right click: the next species, a little further, then back to the nearest (%s)" % str(order))
	check(Detector.ranking(FakeManager.new(), Vector3.ZERO).is_empty() and Detector.next_species([], "renard") == "" and Detector.shown([], "") == [], "no animal: nothing shown")
	# --- B. L'objet partout. ---
	var item := Inventory.catalog_item(Detector.ID)
	check(Inventory.ITEMS.has(Detector.ID) and Inventory.item_name(item) == "Détecteur d'animaux" and str(Inventory.ITEMS[Detector.ID].forme) == "orbe" and not ReturnOrb.is_orb(item), "an amber orb, not a return orb")
	check(ItemIcons.texture(Detector.ID) != null and Inventory.detail_lines(item).any(func(line) -> bool: return str(line).contains("Clic droit")), "its picture and its details")
	check(Carnet.NODES.any(func(node: Dictionary) -> bool: return node.id == "detecteur_animaux" and node.parent == "fiche_animal" and Array(node.objets).has(Detector.ID)), "its case in the carnet, under the animal card")
	var amber: ArrayMesh = Detector.mesh()
	check(amber != ReturnOrb.mesh() and amber.get_surface_count() == 2 and (amber.surface_get_material(0) as StandardMaterial3D).albedo_color.is_equal_approx(Detector.COLOR) and (ReturnOrb.mesh().surface_get_material(0) as StandardMaterial3D).albedo_color.is_equal_approx(ReturnOrb.COLOR), "in hand and on the ground: the orb shape, amber (the return orb stays turquoise)")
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
	check(ui.animal_buttons.has(Detector.ID) and ui.animal_buttons[Detector.ID].get_index() == ui.animal_row.get_child_count() - 1 and ui.animal_buttons[Detector.ID].tooltip_text == "Détecteur d'animaux", "Créatif: at the end of the Animals tab, after the eggs")
	w._update_detector(0.1)
	check(not is_instance_valid(w.detector_hud) or not w.detector_hud.visible, "not held: no compass")
	w.inventory.put("bar", w.inventory.selected(), {})
	w.inventory.put("bar", w.inventory.selected(), Inventory.catalog_item(Detector.ID))
	check(Detector.is_detector(w.inventory.held()), "held in hand")
	w._update_detector(0.1)
	var hud = w.detector_hud
	var first := str(Detector.shown(w.detector_ranked, w.detector_species)[1])
	check(is_instance_valid(hud) and hud.visible and hud.portrait.texture != null and hud.distance.text.ends_with(" m") and not first.is_empty(), "held: the compass, the picture of the nearest species (%s) and its distance (%s)" % [first, hud.distance.text])
	var count: int = w.detector_ranked.size()
	var seen := [first]
	for step in range(count):
		var handled: bool = w.feed_aimed_animal()
		if step == 0:
			check(handled and Detector.is_detector(w.inventory.held()), "right click: handled, the detector stays in hand (never placed)")
		w._update_detector(0.0)
		seen.append(str(Detector.shown(w.detector_ranked, w.detector_species)[1]))
	var distinct := {}
	for kind in seen.slice(0, count):
		distinct[kind] = true
	check(count >= 3 and distinct.size() == count and seen[count] == first, "%d species, one after the other, then back to the nearest (%s)" % [count, ", ".join(seen)])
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
