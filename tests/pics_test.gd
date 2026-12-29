extends SceneTree
# 0.0.9.11 (#189 « Animaux qui modifient le monde : pics et écureuils ») :
# - Le pic : céleste, une dizaine de couples par monde dans les feuillus ; son modèle (Blender), son portrait, ses états
#   (frapper, voler), dessiné en série ; il vit accroché aux troncs et vole d'arbre en arbre ; tapé : il s'envole plus
#   loin (une tape comptée pour Brioche céleste) ; la nuit, il dort à sa loge (finie : dedans, ni dessiné ni visé).
# - Sa loge : dans le plus gros arbre de son territoire, creusée en trois jours de jeu (même loin : le temps compte) ;
#   l'arbre coupé : une autre loge, recommencée.
# - L'écureuil : son nid (deux jours de jeu) dans un arbre, ou la loge finie d'un pic tout proche ; endormi, il est dedans ;
#   ses cachettes de noisettes (une par jour de jeu, six au plus ; une sur trois dans le tronc s'il vit dans une loge) ;
#   R : les noisettes, la cachette ne revient pas.
# - Sauvegarde : travaux et cachettes prises repris ; partout : objet du Créatif, case du carnet, sons.
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const Species = preload("res://scripts/animals/animal_species.gd")
const Animals = preload("res://scripts/animals/animals.gd")
const AnimalView = preload("res://scripts/animals/animal_view.gd")
const Store = preload("res://scripts/world/world_store.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const Carnet = preload("res://scripts/items/carnet.gd")
const GameSounds = preload("res://scripts/sounds/game_sounds.gd")
const Trees = preload("res://scripts/nature/trees.gd")
const DayNight = preload("res://scripts/nature/day_night.gd")
const WorldScene = preload("res://scenes/world.tscn")
const FOLDER := "res://.godot/essais/tests/pics/pics-test-monde"
# Graine du test de Brioche : des forêts de feuillus.
const SEED := 2114718997
const DT := 1.0 / 30.0
var checks := 0
var failures := 0
var w: Node3D

func _initialize() -> void:
	Essais.du_test("pics")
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

func run(seconds: float) -> void:
	for index in range(roundi(seconds / DT)):
		w.animals.update(DT)

func on_trunk(manager, family, bird) -> bool:
	var tree: Dictionary = manager._tree_by_id(family, bird.perch_id)
	if tree.is_empty():
		return false
	var axis := Vector2(bird.position.x - tree.foot.x, bird.position.z - tree.foot.z).length()
	var up: float = bird.position.y - float(tree.foot.y)
	return absf(axis - float(tree.radius) - Animals.PIC_BARK) < 0.02 and up > 0.7 and up < Animals.PIC_HIGH + 0.05

func _run() -> void:
	# --- A. L'espèce. ---
	var info: Dictionary = Species.SPECIES.pic
	check(int(info.kind) == Species.CELESTIAL and int(info.version) == 2 and Species.current_versions().get("pic") == 2 and str(info.habitat) == "feuillus", "the woodpecker is celestial, appearance version 2 (0.0.9.28: more of them), in broadleaf forests")
	check(bool(info.perches) and bool(info.loge) and str(info.drawn) == "pic" and not info.has("health") and info.likes.is_empty(), "it lives on trunks, digs a nest hole, drawn in series ; no health")
	check(Species.STATE_CLIPS.size() == 19 and Species.STATE_CLIPS[Species.PECK] == "frappe" and Species.STATE_CLIPS[Species.FLY] == "vol", "new states: peck, fly")
	check(bool(Species.SPECIES.ecureuil.get("nest", false)) and bool(Species.SPECIES.ecureuil.get("caches", false)) and int(Species.SPECIES.ecureuil.version) == 3, "squirrels make nests and caches (appearance version 3 since 0.0.9.28: more of them)")
	var mesh := AnimalView.pic_mesh()
	var box := mesh.get_aabb() if mesh != null else AABB()
	check(mesh != null and box.size.y > 0.19 and box.size.y < 0.26 and box.size.x < 0.2, "model made in Blender (%.2f m high, %.2f m wide)" % [box.size.y, box.size.x])
	var portrait: Texture2D = load(str(info.portrait))
	check(portrait != null and portrait.get_width() == 256, "portrait made in Blender (Créatif, carnet)")
	check(Inventory.ITEMS.has("animal_pic") and Inventory.animal_of({"objet": "animal_pic"}) == "pic", "Créatif: the woodpecker in the Animals tab")
	var node := {}
	for entry: Dictionary in Carnet.NODES:
		if entry.id == "cachette":
			node = entry
	check(not node.is_empty() and str(node.image) == "objet:animal_pic" and str(node.details).contains("loge"), "carnet: a case for woodpeckers, nests and caches")
	check(GameSounds.has("pic_tambour") and GameSounds.has("pic_cri"), "sounds: drumming, little cry")

	# --- B. Dans le monde. ---
	Store.delete_folder(FOLDER)
	w = WorldScene.instantiate()
	w.terrain_seed = SEED
	w.generation_options = Generation.defaults()
	w.save_folder = FOLDER
	w.load_distance = 4
	root.add_child(w)
	await frames(5)
	w.player.set_physics_process(false)
	w.day_time = 720.0
	var manager = w.animals
	var pics: Array = manager.by_species.get("pic", [])
	var pairs_ok := pics.size() >= 15 and pics.size() <= 45 # 0.0.9.28 (#378) : version 2, 2,5 fois plus (avant : 6 à 18)
	for family in pics:
		pairs_ok = pairs_ok and int(family.count) == 2
	check(pairs_ok, "%d couples of woodpeckers in this world" % pics.size())
	# Un couple dont le territoire a des arbres.
	var family = null
	var started := Time.get_ticks_usec()
	for candidate in pics:
		if manager.territory_trees(candidate).size() >= 4:
			family = candidate
			break
	print("Arbres des territoires : %.1f ms" % ((Time.get_ticks_usec() - started) / 1000.0))
	check(family != null, "a couple with trees in its territory")
	if family == null:
		_end()
		return
	await go_to(family.home + Vector2(9.0, 0.0))
	run(1.0)
	check(family.born and manager.near.has(family) and family.members.size() == 2, "near the player the couple is simulated")
	var both_ok := true
	for bird in family.members:
		both_ok = both_ok and on_trunk(manager, family, bird)
	check(both_ok, "both are on tree trunks, against the bark, 1 to 3.4 m up")
	# Ils frappent, volent, changent d'arbre.
	var states := {}
	var trees_seen := {}
	var flying_ok := true
	for step in range(60 * 30):
		w.animals.update(DT)
		for bird in family.members:
			states[bird.state] = true
			trees_seen[bird.perch_id] = true
			if bird.state != Species.FLY and bird.state != Species.SLEEP and not on_trunk(manager, family, bird):
				flying_ok = false
	check(states.has(Species.PECK) and states.has(Species.FLY), "in a minute they peck and fly")
	check(trees_seen.size() >= 2 and flying_ok, "they fly from tree to tree (%d trees) and always land on a trunk" % trees_seen.size())
	# Dessinés en série (pas parmi les animés).
	manager.view._choose()
	var drawn := 0
	for entry: Array in manager.view.pic_drawn:
		if entry[1] == family:
			drawn += 1
	check(drawn == 2, "drawn in series (pecking and wings in the graphics card)")
	# Une petite tape : il s'envole plus loin, la tape compte pour Brioche céleste.
	var bird = family.members[0]
	while bird.state == Species.FLY:
		w.animals.update(DT)
	var taps_before: int = w.celeste_taps
	var cries := []
	manager.voiced.connect(func(_animal, _family, sound: String) -> void: cries.append(sound))
	var result: String = w.hit_animal(bird, family, 5, bird.position + Vector3(1.0, -1.0, 0.0))
	check(result == "tape" and bird.state == Species.FLY and w.celeste_taps == taps_before + 1 and cries.has("rale"), "a little tap: it flies away (and the tap counts for Brioche céleste)")
	w.celeste_taps = 0

	# --- C. La loge. ---
	var loge: Dictionary = manager.pic_loge(family)
	var biggest := 0
	for tree: Dictionary in manager.territory_trees(family):
		biggest = maxi(biggest, int(tree.size))
	check(not loge.is_empty() and int(loge.tree.size) == biggest and absf(float(loge.progress) - Animals.HEAD_START) < 0.03 and Animals.work_started(family), "the nest hole is started in the biggest tree of the territory")
	var now: float = manager.minutes_now()
	family.work_from = now - 1.5 * DayNight.DAY
	check(absf(float(manager.pic_loge(family).progress) - 0.5) < 0.02, "dug in three game days (half after a day and a half)")
	manager.view._choose_works(w.player.global_position, 70.0 * 70.0)
	check(manager.view.works_drawn.loge.size() >= 1, "the hole is drawn on the bark")
	family.work_from = now - 3.8 * DayNight.DAY
	# La nuit : à la loge, dedans.
	w.day_time = 60.0
	for bird_at in family.members:
		bird_at.time_left = 0.0
	run(20.0)
	var asleep := 0
	for bird_at in family.members:
		if bird_at.state == Species.SLEEP and manager.inside(bird_at, family):
			asleep += 1
	check(asleep >= 1, "at night they sleep in their finished hole (%d inside)" % asleep)
	var hidden_ok := true
	manager.view._choose()
	for entry: Array in manager.view.pic_drawn:
		if manager.inside(entry[0], family):
			hidden_ok = false
	check(hidden_ok, "inside the hole: not drawn")
	w.day_time = 720.0
	# L'arbre coupé : une autre loge, recommencée.
	var old_tree := str(loge.tree.id)
	w.cut_trees[old_tree] = true
	family.trees_at = -1000.0
	var moved: Dictionary = manager.pic_loge(family)
	check(moved.is_empty() or (str(moved.tree.id) != old_tree and float(moved.progress) < 0.05), "its tree cut: a new hole, started again")
	w.cut_trees.erase(old_tree)
	family.trees_at = -1000.0

	# --- D. Les écureuils : nid, loge, cachettes. ---
	var squirrels = null
	for candidate in manager.by_species.get("ecureuil", []):
		if manager.territory_trees(candidate).size() >= 2:
			squirrels = candidate
			break
	check(squirrels != null, "a squirrel family with trees")
	if squirrels == null:
		_end()
		return
	await go_to(squirrels.home + Vector2(6.0, 0.0))
	run(1.0)
	# Pas de loge de pic à côté : leur nid.
	var den: Dictionary = manager.squirrel_home(squirrels)
	now = manager.minutes_now()
	if not den.is_empty() and den.kind == "nid":
		squirrels.work_from = now - 1.0 * DayNight.DAY
		check(absf(float(manager.squirrel_home(squirrels).progress) - 0.5) < 0.02, "the leaf nest is made in two game days")
		manager.view._choose_works(w.player.global_position, 70.0 * 70.0)
		check(manager.view.works_drawn.nid.size() >= 1 and float(den.at.y) > float(den.tree.foot.y) + 0.5, "the nest is drawn up in its tree")
	else:
		check(false, "the leaf nest is made in two game days (no nest: %s)" % str(den))
	squirrels.work_from = now - 3.7 * DayNight.DAY
	var caches: Array = manager.squirrel_caches(squirrels)
	check(caches.size() >= 3 and caches.size() <= 4, "one cache per game day (%d after 3.7 days)" % caches.size())
	squirrels.work_from = now - 12.0 * DayNight.DAY
	caches = manager.squirrel_caches(squirrels)
	var nuts_ok := caches.size() <= Animals.CACHE_KEEP and caches.size() >= 4
	for cache: Dictionary in caches:
		nuts_ok = nuts_ok and int(cache.nuts) >= 2 and int(cache.nuts) <= 5 and Vector2(cache.at.x, cache.at.z).distance_to(squirrels.home) <= squirrels.radius + 1.0
	check(nuts_ok, "six caches at most (the oldest eaten), 2 to 5 hazelnuts each, near home")
	manager.view._choose_works(w.player.global_position, 70.0 * 70.0)
	check(manager.view.works_drawn.cachette.size() >= 4, "caches drawn on the ground (little mounds)")
	# Visée et R : les noisettes.
	var ground_cache: Dictionary = {}
	for cache: Dictionary in caches:
		if not cache.trunk:
			ground_cache = cache
	var looked := {}
	if not ground_cache.is_empty():
		var eye: Vector3 = (ground_cache.at as Vector3) + Vector3(0.0, 1.5, 0.8)
		looked = manager.cache_on_ray(eye, ((ground_cache.at as Vector3) + Vector3.UP * 0.04 - eye).normalized(), 3.0)
	check(not looked.is_empty() and int(looked.index) == int(ground_cache.index), "a cache can be aimed at")
	var slot: int = w.inventory.selected()
	w.inventory.put("bar", slot, {})
	if not looked.is_empty():
		w._take_cache(looked)
	var after_caches: Array = manager.squirrel_caches(squirrels)
	var still_there := false
	for cache: Dictionary in after_caches:
		if int(cache.index) == int(ground_cache.index):
			still_there = true
	check(not still_there and squirrels.caches_taken.has(int(ground_cache.index)), "taken: its hazelnuts, and the cache is gone")
	var got: Dictionary = w.inventory.item("bar", slot)
	check(str(got.get("objet", "")) == "noisette" and Inventory.count(got) >= 1, "the hazelnuts are in the inventory (%d in hand)" % Inventory.count(got))
	# Endormi : dans son nid.
	squirrels.work_from = now - 12.0 * DayNight.DAY
	var sleeper = squirrels.members[0]
	var bed: Vector2 = manager._nest(squirrels, sleeper)
	sleeper.position = Vector3(bed.x, manager._floor(bed.x, bed.y), bed.y)
	sleeper.state = Species.SLEEP
	check(manager.inside(sleeper, squirrels), "asleep at the foot of its tree: in its nest (not drawn)")
	sleeper.state = Species.REST
	# Une loge de pic finie tout près : ils s'y installent, une cachette sur trois dans le tronc.
	var neighbours = pics[0] if pics[0] != family else pics[1]
	var kept_home: Vector2 = neighbours.home
	var kept_radius: float = neighbours.radius
	neighbours.home = squirrels.home
	neighbours.radius = squirrels.radius
	neighbours.trees_at = -1000.0
	neighbours.work_tree = ""
	neighbours.work_from = -1.0e9
	var pic_home: Dictionary = manager.pic_loge(neighbours)
	neighbours.work_from = now - 4.0 * DayNight.DAY
	den = manager.squirrel_home(squirrels)
	if not pic_home.is_empty() and Vector2(pic_home.at.x, pic_home.at.z).distance_to(squirrels.home) <= squirrels.radius + 3.0:
		var in_trunk := 0
		for cache: Dictionary in manager.squirrel_caches(squirrels):
			if cache.trunk:
				in_trunk += 1
		check(den.kind == "loge" and in_trunk >= 1, "a finished woodpecker hole close by: they live in it, caches in the trunk too (%d)" % in_trunk)
	else:
		print("(pas d'arbre pour une loge près des écureuils : essai sauté)")
	neighbours.home = kept_home
	neighbours.radius = kept_radius
	neighbours.trees_at = -1000.0
	neighbours.work_tree = ""
	neighbours.work_from = -1.0e9

	# --- E. Sauvegarde. ---
	var data: Dictionary = manager.to_data()
	check(int(data.format) == Animals.FORMAT and data.get("travaux") is Array and not (data.travaux as Array).is_empty(), "works saved (same file format)")
	var copy := Animals.new()
	copy.setup(null, w.terrain, SEED, manager.versions, false, false)
	copy.from_data(data)
	var restored = copy.by_species.ecureuil[squirrels.id]
	var restored_pic = copy.by_species.pic[family.id]
	check(restored.work_tree == squirrels.work_tree and absf(restored.work_from - squirrels.work_from) < 0.01 and restored.caches_taken.has(int(ground_cache.index)), "squirrel nest and taken caches restored")
	check(restored_pic.work_tree == family.work_tree and absf(restored_pic.work_from - family.work_from) < 0.01, "woodpecker hole restored")
	var other_versions: Dictionary = manager.versions.duplicate()
	other_versions.pic = 2
	var older := Animals.new()
	older.setup(null, w.terrain, SEED, manager.versions, false, false)
	data.especes.pic.apparition = 9
	older.from_data(data)
	check(not Animals.work_started(older.by_species.pic[family.id]), "another appearance version: works not read")
	copy.free()
	older.free()
	_end()

func _end() -> void:
	if w != null:
		root.remove_child(w)
		w.free()
	Store.delete_folder(FOLDER)
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
