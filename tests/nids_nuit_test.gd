extends SceneTree
# 0.0.9.45 (#395) : la nuit, l'écureuil et le pic dorment DANS leur nid ou leur loge dès qu'on le voit (plus besoin
# d'attendre qu'il soit fini), même la première fois qu'on arrive dans leur coin, et même posés avec un œuf du Créatif.
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const Species = preload("res://scripts/animals/animal_species.gd")
const Animals = preload("res://scripts/animals/animals.gd")
const Store = preload("res://scripts/world/world_store.gd")
const DayNight = preload("res://scripts/nature/day_night.gd")
const WorldScene = preload("res://scenes/world.tscn")
const FOLDER := "res://.godot/essais/tests/nids_nuit/nids-nuit-test-monde"
const SEED := 2114718997
const DT := 1.0 / 30.0
var checks := 0
var failures := 0
var w: Node3D
var manager
var around := Vector2.ZERO

func _initialize() -> void:
	Essais.du_test("nids_nuit")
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
	await frames(6)

func hour(minutes: float) -> void:
	w.day_time = minutes
	manager.day_time = minutes

func run(seconds: float, until := Callable()) -> void:
	for index in range(roundi(seconds / DT)):
		manager.update(DT)
		if until.is_valid() and until.call():
			return

func inside(family) -> int:
	return family.members.filter(func(animal): return manager.inside(animal, family)).size()

func drawn(kind: String) -> int:
	manager.view._choose_works(w.player.global_position, 70.0 * 70.0)
	return manager.view.works_drawn[kind].filter(func(at): return Vector2(at.origin.x, at.origin.z).distance_to(around) < 14.0).size()

# Une famille de la graine, jamais vue, avec des arbres.
func fresh(species: String):
	for family in manager.by_species[species]:
		if not family.born and manager.territory_trees(family).size() >= 4:
			return family
	return null

func _run() -> void:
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
	manager = w.animals
	manager.rng.seed = 7

	# --- A. Premier jour, à midi : on découvre chaque famille ; le soir, elle rentre. ---
	for species: String in ["pic", "ecureuil"]:
		hour(720.0)
		var family = fresh(species)
		check(family != null, "%s: a family never seen before" % species)
		if family == null:
			continue
		around = family.home
		await go_to(family.home + Vector2(16.0, 0.0))
		run(1.0)
		check(drawn("loge" if species == "pic" else "nid") >= 1, "%s: its home is already begun and can be seen" % species)
		w.day_count += 1
		hour(60.0)
		run(90.0, func() -> bool: return inside(family) == family.members.size())
		check(inside(family) == family.members.size(), "%s: the first night they all sleep inside (%d of %d)" % [species, inside(family), family.members.size()])
		# Arrivée en pleine nuit dans un coin nouveau.
		var other = fresh(species)
		if other != null:
			await go_to(other.home + Vector2(16.0, 0.0))
			run(90.0, func() -> bool: return inside(other) == other.members.size())
			check(inside(other) == other.members.size(), "%s: a new place reached at night: all inside (%d of %d)" % [species, inside(other), other.members.size()])

	# --- B. Posés avec un œuf, loin des autres familles. ---
	hour(720.0)
	var spot := Vector2.INF
	for x in range(-300, 300, 12):
		for z in range(-300, 300, 12):
			var at := Vector2(x, z)
			var alone := true
			for species: String in ["pic", "ecureuil"]:
				for family in manager.by_species[species]:
					alone = alone and family.home.distance_to(at) > family.radius + 14.0
			if not alone or not Species.spot_ok(w.terrain, at, Species.SPECIES.ecureuil):
				continue
			var trees := 0
			for tree: Dictionary in manager._trees_of_zone(Vector2i(floori(at.x / 8.0), floori(at.y / 8.0))):
				if (tree.at as Vector2).distance_to(at) > 1.5:
					trees += 1
			if trees >= 2:
				spot = at
				break
		if spot != Vector2.INF:
			break
	check(spot != Vector2.INF, "a wood with neither squirrels nor woodpeckers")
	around = spot
	await go_to(spot + Vector2(14.0, 0.0))
	var placed: Array = []
	for species: String in ["pic", "ecureuil", "ecureuil"]:
		var at := spot + Vector2(0.4 * placed.size(), 0.0)
		check(manager.place_animal(species, Vector3(at.x, manager._floor(at.x, at.y), at.y)), "%s placed with an egg" % species)
		placed.append(manager.families[-1])
	run(1.0)
	check(drawn("loge") == 1 and drawn("nid") == 1, "their homes are seen: one hole, one nest for the two squirrels (%d, %d)" % [drawn("loge"), drawn("nid")])
	w.day_count += 1
	hour(60.0)
	run(120.0, func() -> bool: return placed.all(func(family): return inside(family) == 1))
	for family in placed:
		check(inside(family) == 1, "placed %s sleeps inside" % family.species)
	hour(720.0)
	run(90.0, func() -> bool: return placed.all(func(family): return inside(family) == 0))
	check(placed.all(func(family): return inside(family) == 0), "in the morning they come out")

	# --- C. Sauvegarde : même arbre, travail continué ; un ancien enregistrement (sans travaux) se relit. ---
	var data: Dictionary = manager.to_data()
	var copy := Animals.new()
	copy.setup(null, w.terrain, SEED, manager.versions, false, false)
	copy.from_data(data)
	var again: Array = copy.families.filter(func(family): return family.placed)
	check(again.size() == 3 and again[0].work_tree == placed[0].work_tree and absf(again[0].work_from - placed[0].work_from) < 0.01 and again[1].work_tree == placed[1].work_tree and not again[1].work_tree.is_empty(), "homes of placed animals saved")
	copy.free()
	for entry: Dictionary in data.posees:
		entry.erase("travaux")
	var old := Animals.new()
	old.setup(null, w.terrain, SEED, manager.versions, false, false)
	old.from_data(data)
	again = old.families.filter(func(family): return family.placed)
	check(again.size() == 3 and not Animals.work_started(again[0]) and not old.pic_loge(again[0]).is_empty(), "an older save still opens, and they make a home")
	old.free()
	# Le premier écureuil retiré : le second garde un nid.
	manager.remove_animal(placed[1].members[0], placed[1])
	check(not manager.squirrel_home(placed[2]).is_empty() and drawn("nid") == 1, "the first squirrel removed: the other one keeps a nest")

	root.remove_child(w)
	w.free()
	Store.delete_folder(FOLDER)
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "test never captures pointer")
	print("RESULT: %d night nest checks, %d failures" % [checks, failures])
	quit(failures)
