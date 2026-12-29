extends SceneTree
# 0.0.9.5 (Combat et animaux neutres : #330 renard, #59 sphères, #150 écureuils) :
# - Tirage (version d'apparition 2 de l'écureuil : près des noisetiers ; renard 1 : au bord des forêts, environ 8
#   familles de 2 à 4 ; sphère 1 : environ 30 seules ou par deux, dans les prés, hors des forêts) ; couleurs des sphères
#   tirées de la graine.
# - Coups : mains 5, gourdin et épieu 10, épieu durci 15 ; un céleste (l'écureuil) ne se frappe pas ; la sphère
#   touchée se fâche, battue elle s'éteint (mort douce) et revient un jour plus tard ; le renard ne meurt jamais (à bout
#   de forces : il s'enfuit) ; en Créatif, un fâché ne riposte pas ; en Survie, la sphère fâchée roule sur le joueur.
# - Vies qui remontent peu à peu ; sauvegarde (format 3 : vies, battus) ; l'épieu lancé touche un animal ;
#   messages de mort ; dessin : sphères en série, terriers devant les familles de renards.
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const Species = preload("res://scripts/animals/animal_species.gd")
const Animals = preload("res://scripts/animals/animals.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const Store = preload("res://scripts/world/world_store.gd")
const WorldScript = preload("res://scripts/world/world.gd")
const WorldScene = preload("res://scenes/world.tscn")
const FOLDER := "res://.godot/essais/tests/combat/combat-test-monde"
const SEED := 1864659616
const DT := 1.0 / 30.0
var checks := 0
var failures := 0
var w: Node3D

func _initialize() -> void:
	Essais.du_test("combat")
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
	var squirrels: Array = Species.families(terrain, SEED, "ecureuil", 2)
	var foxes: Array = Species.families(terrain, SEED, "renard", 1)
	var spheres: Array = Species.families(terrain, SEED, "sphere", 1)
	check(squirrels.size() >= 20 and squirrels.size() <= 60, "squirrels (version 2): %d families" % squirrels.size())
	var near_hazel := 0
	for entry: Dictionary in squirrels:
		var at: Vector2 = entry.home
		var zone := Vector2i(floori(at.x / 8.0), floori(at.y / 8.0))
		var found := false
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				for tree: Dictionary in terrain.trees_in_zone(zone + Vector2i(dx, dz)):
					found = found or (int(tree.espece) == 1 and Vector2(tree.x, tree.z).distance_to(at) < 4.0)
		near_hazel += 1 if found else 0
	check(near_hazel >= squirrels.size() * 0.6, "squirrels live near hazel trees (%d / %d)" % [near_hazel, squirrels.size()])
	check(Species.families(terrain, SEED, "ecureuil", 2) == squirrels, "same seed, same version: same squirrel families")
	var fox_sizes := true
	for entry: Dictionary in foxes:
		fox_sizes = fox_sizes and int(entry.count) >= 2 and int(entry.count) <= 4
	check(foxes.size() >= 6 and foxes.size() <= 10 and fox_sizes, "foxes: %d families of 2 to 4" % foxes.size())
	var open := 0
	for entry: Dictionary in spheres:
		open += 1 if float(terrain.forest_at(entry.home).get("depth", 0.0)) <= 0.1 else 0
	check(spheres.size() >= 26 and spheres.size() <= 34 and open == spheres.size(), "spheres: %d families, all out of the forests" % spheres.size())
	# 0.0.9.32 (#383) : 1,5 m, plus nombreuses dans les nouveaux mondes seulement (version 2) ; la version 1 garde son tirage.
	var spheres_2: Array = Species.families(terrain, SEED, "sphere", 2)
	var open_2 := 0
	for entry: Dictionary in spheres_2:
		open_2 += 1 if float(terrain.forest_at(entry.home).get("depth", 0.0)) <= 0.1 else 0
	check(spheres_2.size() > spheres.size() * 2 and open_2 == spheres_2.size(), "#383: spheres version 2: %d families (version 1: %d), all out of the forests" % [spheres_2.size(), spheres.size()])
	check(Species.SPECIES.sphere.version == 2 and Species.density_info("sphere", 1) == Species.SPECIES.sphere and Species.families(terrain, SEED, "sphere", 1) == spheres, "#383: existing worlds (version 1) keep their sphere families")
	check(Species.SPECIES.sphere.height == 1.5 and Species.SPECIES.sphere.step_up > 0.5, "#383: spheres 1,5 m high, climbing higher steps")
	check(Species.sphere_color(SEED, 0) == Species.sphere_color(SEED, 0) and Species.sphere_color(SEED, 0) != Species.sphere_color(SEED + 1, 0), "sphere colours come from the seed")
	check(int(Species.SPECIES.renard.kind) == Species.NEUTRAL and int(Species.SPECIES.sphere.kind) == Species.NEUTRAL and int(Species.SPECIES.ecureuil.kind) == Species.CELESTIAL, "fox and sphere neutral, squirrel celestial")
	check(Inventory.ITEMS.has("animal_renard") and Inventory.ITEMS.has("animal_sphere"), "fox and sphere in the Creative animals tab")
	terrain = null

	# --- B. Dégâts et messages. ---
	check(WorldScript.strike_damage({}) == 5 and WorldScript.strike_damage({"objet": "gourdin"}) == 10 and WorldScript.strike_damage({"objet": "epieu"}) == 10 and WorldScript.strike_damage({"objet": "epieu", "durci": 1}) == 15, "damage: hands 5, club and spear 10, hardened spear 15")
	check(WorldScript.death_message("sphere").contains("sphère") and WorldScript.death_message("renard").contains("renard") and WorldScript.death_message("") == "", "death messages name the cause")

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
	var manager = w.animals
	check(manager.by_species.has("renard") and manager.by_species.has("sphere"), "the world has foxes and spheres")

	# Une sphère : le joueur à 4 m.
	var sphere_family = family_of("sphere")
	jump_to(sphere_family.home + Vector2(4.0, 0.0))
	run(0.5)
	check(sphere_family.level == Animals.NEAR and sphere_family.born, "the sphere family is simulated near the player")
	var sphere = sphere_family.members[0]
	check(is_equal_approx(sphere.health, 40.0), "a sphere has 40 health")
	manager.view.update(0.5)
	var drawn := false
	for entry: Array in manager.view.sphere_drawn:
		drawn = drawn or entry[0] == sphere
	check(drawn and sphere.slot < 0, "spheres are drawn in series (no skeleton)")
	var from: Vector3 = w.player.global_position
	check(w.hit_animal(sphere, sphere_family, 5, from) == "touche" and is_equal_approx(sphere.health, 35.0) and sphere.angry > 0.0, "a punch: 5 damage, the sphere gets angry")
	# Créatif : fâchée, elle ne riposte pas.
	w.set_game_mode(Inventory.CREATIVE)
	var hits := [0]
	var strongest := [0]
	manager.attacked.connect(func(_a, _f, d, _p):
		hits[0] += 1
		strongest[0] = maxi(strongest[0], d))
	sphere.position = Vector3(from.x + 1.5, from.y, from.z)
	run(4.0)
	check(hits[0] == 0, "in Creative an angry sphere never hurts")
	# Survie : elle roule sur le joueur.
	w.set_game_mode(Inventory.SURVIVAL)
	sphere.angry = 14.0
	sphere.position = Vector3(from.x + 2.5, w.terrain.height_at(from.x + 2.5, from.z), from.z)
	sphere.state = Species.WATCH
	sphere.time_left = 0.0
	sphere.bite_wait = 0.0
	for step in range(240):
		manager._read_observer()
		w.player.global_position = from
		manager.update(DT)
		if hits[0] > 0:
			break
	check(hits[0] > 0, "in Survival the angry sphere rolls over the player")
	# 0.0.9.33 : 6 points par choc, plus rares (3,5 s environ entre deux), avec plus d'élan (elle part de plus loin).
	check(strongest[0] == 6, "a sphere's hit: %d damage" % strongest[0])
	check(w.scaled_damage(6) == roundi(6.0 * float(WorldScript.DIFFICULTY_DAMAGE[w.difficulty])), "its damage follows the difficulty")
	var hit_times: Array = []
	var starts: Array = []
	var was_charging: bool = sphere.charging
	var known: int = hits[0]
	for step in range(900):
		sphere.angry = 14.0
		w.player.global_position = from
		manager.update(DT)
		if sphere.charging and not was_charging:
			starts.append(Vector2(sphere.position.x - from.x, sphere.position.z - from.z).length())
		was_charging = sphere.charging
		if hits[0] > known:
			known = hits[0]
			hit_times.append(step * DT)
	var shortest := INF
	for index in range(1, hit_times.size()):
		shortest = minf(shortest, hit_times[index] - hit_times[index - 1])
	print("MESURE: sphère fâchée 30 s, joueur immobile : %d chocs, %.1f s au moins entre deux, départs à %s m" % [hit_times.size(), shortest, starts.map(func(far): return snappedf(far, 0.1))])
	check(hit_times.size() >= 3 and hit_times.size() <= 10 and shortest >= 2.5, "rarer hits: %d in 30 s, %.1f s apart at least" % [hit_times.size(), shortest])
	check(not starts.is_empty() and starts.max() >= 6.0, "the sphere charges from farther away (%.1f m at most)" % (0.0 if starts.is_empty() else starts.max()))
	# 0.0.9.32 (#383) : calme, une grosse sphère ne se traverse pas : le joueur est repoussé à son bord.
	sphere.angry = 0.0
	sphere.charging = false
	sphere.state = Species.WATCH
	sphere.time_left = 5.0
	var ground_here: float = w.terrain.height_at(from.x + 0.3, from.z)
	sphere.position = Vector3(from.x + 0.3, ground_here, from.z)
	w.player.global_position = Vector3(from.x, ground_here + 0.05, from.z)
	manager._read_observer()
	manager._keep_out()
	var gap := Vector2(w.player.global_position.x - sphere.position.x, w.player.global_position.z - sphere.position.z).length()
	var room: float = float(sphere_family.info.height) * sphere.size * 0.5 + Animals.KEEP_OUT_GAP
	check(gap > room - 0.05, "#383: walking into a calm sphere: pushed to its edge (%.2f m from its centre, %.2f wanted)" % [gap, room])
	w.player.global_position = from
	# Vies qui remontent (pas tout de suite après le coup).
	sphere.angry = 0.0
	sphere.charging = false
	sphere.health = 10.0
	sphere.hurt_at = manager.clock
	manager._heal(sphere, sphere_family, 5.0)
	check(is_equal_approx(sphere.health, 10.0), "no healing right after a hit")
	manager.clock += Animals.REGEN_AFTER + 1.0
	manager._heal(sphere, sphere_family, 40.0)
	check(sphere.health > 10.0 and sphere.health <= 40.0, "health comes back slowly")
	# Sauvegarde : format 3 (vies, battus).
	sphere_family.beaten = 2
	sphere_family.return_day = 7
	sphere_family.saved = manager._encode(sphere_family)
	var decoded: Variant = manager._decode(sphere_family)
	check(decoded is Array and absf(float(decoded[0].health) - sphere.health / 40.0) < 0.01 and sphere_family.beaten == 2 and sphere_family.return_day == 7, "saved: health and beaten animals (format 3)")
	sphere_family.beaten = 0
	sphere_family.return_day = -1
	sphere_family.saved = PackedByteArray()
	# Épieu lancé : il touche la sphère sur son chemin.
	var center: Vector3 = sphere.position + Vector3.UP * 0.25
	var seen: Dictionary = manager.animal_on_segment(center + Vector3(-3.0, 0.0, 0.0), center + Vector3(3.0, 0.0, 0.0))
	check(not seen.is_empty() and seen.animal == sphere, "a thrown spear meets the animal on its way")
	# Battue : mort douce, puis elle revient un jour plus tard (pas sous les yeux du joueur).
	var count_before: int = sphere_family.members.size()
	var defeats := [0]
	manager.defeated.connect(func(_a, _f): defeats[0] += 1)
	check(w.hit_animal(sphere, sphere_family, 15, from) == "abattu" and sphere.dying > 0.0, "beaten: a soft death")
	check(manager.animal_on_ray(center + Vector3(-3.0, 0.0, 0.0), Vector3.RIGHT, 6.0).get("animal") != sphere, "a fading sphere cannot be hit again")
	run(Animals.DEFEAT_TIME + 0.5)
	check(defeats[0] == 1 and sphere_family.members.size() == count_before - 1 and sphere_family.beaten == 1, "it fades out and leaves its family")
	check(int(manager.meeting_entry("sphere").battus) == 1 and int(manager.meeting_entry("sphere").combattus) >= 2, "fights noted with the player (joueur.json)")
	jump_to(sphere_family.home + Vector2(Animals.RETURN_UNSEEN + 40.0, 0.0))
	manager._update_levels()
	check(sphere_family.beaten == 1, "it does not come back the same day")
	w.day_count += 1
	manager._update_levels()
	check(sphere_family.beaten == 0 and sphere_family.members.size() == count_before, "it comes back the next day")

	# Le renard : il se défend, ne meurt jamais.
	var fox_family = family_of("renard")
	jump_to(fox_family.home + Vector2(5.0, 0.0))
	run(0.5)
	var fox = fox_family.members[0]
	from = w.player.global_position
	check(is_equal_approx(fox.health, 20.0), "a fox has 20 health")
	check(w.hit_animal(fox, fox_family, 10, from) == "touche" and fox.angry > 0.0 and fox.bites_left >= 1 and fox.bites_left <= 2, "hit, the fox defends itself (one or two bites)")
	check(w.hit_animal(fox, fox_family, 15, from) == "fuit" and fox.health > 0.0 and fox.dying <= 0.0 and fox_family.members.has(fox) and fox.angry <= 0.0, "the fox never dies: worn out, it runs to its den")
	manager.view.update(0.5)
	check(manager.view.dens_drawn.has(fox_family), "the fox den is drawn")

	# Un céleste ne se frappe pas.
	var squirrel_family = family_of("ecureuil")
	jump_to(squirrel_family.home + Vector2(4.0, 0.0))
	run(0.5)
	var squirrel = squirrel_family.members[0]
	# 0.0.9.10 (#60) : une petite tape : il râle, jamais blessé.
	check(w.hit_animal(squirrel, squirrel_family, 15, w.player.global_position) == "tape" and squirrel.dying <= 0.0 and squirrel.angry <= 0.0 and squirrel.health >= float(squirrel_family.info.get("health", squirrel.health)), "a celestial animal cannot be hurt: a small tap, it grumbles")
	check(w.get_world_info_text(1).contains("Animaux : "), "F3 still has its line about the animals")

	w.queue_free()
	await frames(2)
	Store.delete_folder(FOLDER)
	print("%d/%d checks passed" % [checks - failures, checks])
	quit(1 if failures > 0 else 0)
