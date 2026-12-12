extends SceneTree
# 0.0.9.2 (#324 animaux : la base) : familles tirées de la graine, simulation proche et lointaine, sol réel, sauvegarde.
# - Tirage : même graine et même version d'apparition = mêmes familles et mêmes membres (sur un terrain neuf aussi) ;
#   une autre version d'apparition les placerait ailleurs ; 28 à 52 familles d'écureuils par monde, dans les forêts de
#   feuillus et les vergers, à 16 m au moins les unes des autres ; monde sans forêt : dans l'herbe.
# - Version d'apparition : notée dans monde.json à la création, ajoutée aux mondes d'avant, jamais changée ensuite.
# - Dans le monde : aucun animal sous terre ni en l'air (sol réel, au rayon), jamais dans l'eau, jamais de saut de
#   hauteur ; il fuit le joueur (moins vite repéré : joueur accroupi) ; le sol creusé sous lui : il tombe dessus ; de
#   la terre posée sur lui : il remonte dessus ; la nuit : il dort au nid.
# - Mises à jour étalées : réflexions et choix de chemin bornés par image.
# - Monde vivant (#159) : niveaux proche, lointaine (une fois par seconde), loin (rien ne tourne) ; au retour, le temps
#   passé est rattrapé (réglage du monde « Rattraper le temps », Oui par défaut : création du monde et Paramètres →
#   Monde ; sur Non, la famille est retrouvée telle quelle) ; une absence courte ne déplace que celui qui a fini ce
#   qu'il faisait ; la nuit tombée entretemps : endormis au nid ; naissances étalées (une famille lointaine par passage).
# - Sauvegarde : animaux.bin, seulement les familles simulées, petit ; rouvert : chacun à sa place, le temps de vie et
#   le moment où chaque famille a été quittée repris ; fichier illisible mis de côté.
# - Dessin : 16 animés au plus (12 sur le Web), les autres en série ; modèles et animations attendus présents.
const Generation = preload("res://scripts/world_generation.gd")
const SmoothTerrain = preload("res://scripts/smooth_terrain.gd")
const Species = preload("res://scripts/animal_species.gd")
const Animals = preload("res://scripts/animals.gd")
const AnimalView = preload("res://scripts/animal_view.gd")
const Catalog = preload("res://scripts/world_catalog.gd")
const Store = preload("res://scripts/world_store.gd")
const DayNight = preload("res://scripts/day_night.gd")
const WorldScene = preload("res://scenes/world.tscn")
const FOLDER := "res://.godot/animaux-test-monde"
const CATALOG_PATH := "res://.godot/animaux-test-mondes.json"
const SEED := 1864659616
const DT := 1.0 / 30.0
var checks := 0
var failures := 0
var w: Node3D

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

# Appui réel sous un point (terrain, rocher, caillou, bloc), au rayon depuis « top » ; NAN sans mesure.
func ground_y(x: float, z: float, top: float) -> float:
	var space: PhysicsDirectSpaceState3D = w.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(Vector3(x, top, z), Vector3(x, top - 30.0, z), 1)
	var excluded := [w.player.get_rid()]
	for attempt in range(8):
		query.exclude = excluded
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return NAN
		if is_instance_valid(hit.collider) and (hit.collider.is_in_group("ground") or hit.collider.is_in_group("rocks") or hit.collider.is_in_group("pebbles") or hit.collider.is_in_group("blocks")):
			return hit.position.y
		excluded.append(hit.rid)
	return NAN

func go_to(spot: Vector2) -> void:
	w.player.global_position = Vector3(spot.x, w.terrain.height_at(spot.x, spot.y) + 0.05, spot.y)
	await frames(30)
	w.finish_terrain()
	await frames(6)

func run(seconds: float) -> void:
	for index in range(roundi(seconds / DT)):
		w.animals.update(DT)

func dig(base: Vector3i, reach: int, down: int) -> void:
	var dug := []
	for dx in range(-reach, reach + 1):
		for dz in range(-reach, reach + 1):
			for dy in range(-down, 3):
				var point := base + Vector3i(dx, dy, dz)
				if w.terrain.density(point) > 0.0:
					w.terrain.set_density(point, SmoothTerrain.DUG)
					dug.append(point)
	w._refresh_terrain(dug)

func pile(base: Vector3i, reach: int, up: int, kind: int = SmoothTerrain.DIRT) -> void:
	var added := []
	for dx in range(-reach, reach + 1):
		for dz in range(-reach, reach + 1):
			for dy in range(-1, up + 1):
				var point := base + Vector3i(dx, dy, dz)
				if w.terrain.density(point) <= 0.0:
					w.terrain.set_density(point, SmoothTerrain.ADDED, kind)
					added.append(point)
	w._refresh_terrain(added)

func hold(animal, seconds := 1000.0) -> void:
	animal.state = Species.REST
	animal.time_left = seconds
	animal.speed = 0.0
	animal.fleeing = false
	animal.leaping = false
	animal.startled = false
	animal.detour = false
	animal.hemmed = 0

# Places dégagées du territoire (sol praticable, à peu près plat, ni rocher ni arbre à moins de 1,8 m), à 70 % du rayon,
# à 5 m au moins les unes des autres : le test y pose un animal (fuite, trou, butte) sans rien qui gêne.
func open_spots(family, info: Dictionary, wanted: int) -> Array:
	var trees := []
	var zone := Vector2i(floori(family.home.x / 8.0), floori(family.home.y / 8.0))
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			for tree: Dictionary in w.terrain.trees_in_zone(zone + Vector2i(dx, dz)):
				trees.append(Vector2(tree.x, tree.z))
	var found := []
	for turn in range(32):
		var tried: Vector2 = family.home + Vector2.from_angle(TAU * turn / 32.0) * family.radius * 0.7
		if not Species.spot_ok(w.terrain, tried, info, 1.5):
			continue
		if absf(w.terrain.height_at(tried.x + 1.5, tried.y) - w.terrain.height_at(tried.x - 1.5, tried.y)) > 0.5 or absf(w.terrain.height_at(tried.x, tried.y + 1.5) - w.terrain.height_at(tried.x, tried.y - 1.5)) > 0.5:
			continue
		var clear := true
		for tree: Vector2 in trees:
			clear = clear and tree.distance_to(tried) >= 1.8
		for other: Vector2 in found:
			clear = clear and other.distance_to(tried) >= 5.0
		if clear:
			found.append(tried)
		if found.size() == wanted:
			break
	return found

# Un animal posé à une place, immobile ; les autres au nid, immobiles eux aussi (loin du joueur du test).
func stage(family, animal, spot: Vector2) -> void:
	for other in family.members:
		if other != animal:
			var nest: Vector2 = w.animals._nest(family, other)
			other.position = Vector3(nest.x, w.terrain.height_at(nest.x, nest.y), nest.y)
		hold(other)
	animal.position = Vector3(spot.x, w.terrain.height_at(spot.x, spot.y), spot.y)

func place_player(spot: Vector2) -> void:
	w.player.global_position = Vector3(spot.x, w.terrain.height_at(spot.x, spot.y) + 0.05, spot.y)

# Le joueur déplacé d'un coup : les niveaux de simulation revus tout de suite (sans attendre le prochain passage).
func jump_to(spot: Vector2) -> void:
	place_player(spot)
	w.animals._read_observer()
	w.animals._update_levels()

# Temps du fil principal pour « seconds » de vie (microsecondes par image).
func timed_run(seconds: float) -> float:
	var count := roundi(seconds / DT)
	var started := Time.get_ticks_usec()
	for index in range(count):
		w.animals.update(DT)
	return float(Time.get_ticks_usec() - started) / maxf(count, 1.0)

func flat(position: Vector3) -> Vector2:
	return Vector2(position.x, position.z)

func _run() -> void:
	var info: Dictionary = Species.SPECIES.ecureuil
	# --- A. Versions d'apparition (monde.json). ---
	check(Species.current_versions() == {"ecureuil": 1} and Species.complete({}) == {"ecureuil": 1} and Species.complete(null) == {"ecureuil": 1}, "a world from before the animals takes the current appearance versions")
	check(Species.complete({"ecureuil": 1}, {"ecureuil": 3, "renard": 1}) == {"ecureuil": 1, "renard": 1}, "a noted version never changes ; a species added later takes its current version")
	check(Species.complete({"ecureuil": "x", "dragon": 2, "renard": 0, 7: 1}, {"ecureuil": 2, "renard": 4}) == {"ecureuil": 2, "renard": 4}, "anything that is not « known species → whole number ≥ 1 » is set aside")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CATALOG_PATH))
	Store.delete_folder(CATALOG_PATH.get_basename() + "-mondes")
	var catalog := Catalog.new(CATALOG_PATH)
	var made: Dictionary = catalog.create_world("Animaux essai", "4242")
	var base_path: String = catalog.world_folder(made.id).path_join(Store.BASE_FILE)
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base_path))
	check(made.get("animals") == {"ecureuil": 1} and base.get("animaux") == {"ecureuil": 1.0}, "a new world notes the appearance versions in monde.json at once")
	# #159 : « Rattraper le temps », réglage du monde : Oui par défaut, enregistré dans la liste et dans monde.json.
	check(Catalog.TIME_OPTIONS.catch_up.default == "yes" and Catalog.TIME_OPTIONS.catch_up.options.keys() == ["yes", "no"] and made.get("catch_up", "yes") == "yes" and base.get("rattraper_le_temps") == "yes", "« Rattraper le temps » is a setting of the world, Oui by default")
	check(catalog.set_time_option(made.id, "catch_up", "no") and Catalog.new(CATALOG_PATH).find_world(made.id).catch_up == "no" and JSON.parse_string(FileAccess.get_file_as_string(base_path)).get("rattraper_le_temps") == "no" and not catalog.set_time_option(made.id, "catch_up", "peut-etre"), "it is saved with the world (list of worlds and monde.json)")
	check(catalog.set_time_option(made.id, "catch_up", "yes"), "and can be changed back")
	# Proposé à la création d'un monde et dans Paramètres → Monde.
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = load("res://scripts/user_settings.gd").new("res://.godot/animaux-test-reglages.json")
	app.catalog = catalog
	root.add_child(app)
	await process_frame
	app.show_page("create")
	check(app.create_catch_up == "yes" and app.create_catch_up_buttons.yes.button_pressed and not app.create_catch_up_buttons.no.button_pressed and app.create_catch_up_buttons.yes.is_visible_in_tree(), "world creation offers « Rattraper le temps », on Oui")
	app.create_catch_up_buttons.no.pressed.emit()
	var chose_no: bool = app.create_catch_up == "no"
	app.show_page("worlds")
	app.show_page("create")
	check(chose_no and app.create_catch_up == "yes", "Non can be chosen ; the next creation starts on Oui again")
	app.current_world_id = made.id
	app.set_world_time_option("catch_up", "no")
	check(app.time_buttons.has("catch_up") and app.time_buttons.catch_up.no.button_pressed and catalog.find_world(made.id).catch_up == "no" and app.settings_message.text.contains("Rattraper le temps"), "Paramètres → Monde changes it for this world")
	catalog.set_time_option(made.id, "catch_up", "yes")
	root.remove_child(app)
	app.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path("res://.godot/animaux-test-reglages.json"))
	# Un monde d'avant 0.0.9.2 : rien de noté ; à sa première ouverture (app.gd), la version actuelle, pour toujours.
	catalog.worlds[0].erase("animals")
	catalog._save_worlds()
	catalog._write_base_for(made.id)
	var old_catalog := Catalog.new(CATALOG_PATH)
	check(not old_catalog.find_world(made.id).has("animals") and JSON.parse_string(FileAccess.get_file_as_string(base_path)).get("animaux") == {}, "a world from before 0.0.9.2 has nothing noted")
	check(old_catalog.set_animals(made.id, Species.complete(old_catalog.find_world(made.id).get("animals", {}))) and Catalog.new(CATALOG_PATH).find_world(made.id).get("animals") == {"ecureuil": 1} and JSON.parse_string(FileAccess.get_file_as_string(base_path)).get("animaux") == {"ecureuil": 1.0}, "first opening: the versions are written in the list of worlds and in monde.json")
	check(old_catalog.set_animals(made.id, {"ecureuil": 2, "renard": 5}) and old_catalog.find_world(made.id).animals == {"ecureuil": 1, "renard": 5}, "a noted version is kept for ever ; a new species is added")
	# monde.json fait foi si la liste des mondes a perdu la note.
	old_catalog.worlds[0].erase("animals")
	old_catalog._save_worlds()
	check(Catalog.new(CATALOG_PATH).find_world(made.id).get("animals") == {"ecureuil": 1, "renard": 5}, "versions missing from the list are read back from monde.json")
	# La copie d'un monde garde ses animaux (versions et familles enregistrées).
	var again_catalog := Catalog.new(CATALOG_PATH)
	var bin := FileAccess.open(again_catalog.world_folder(made.id).path_join(Animals.FILE), FileAccess.WRITE)
	bin.store_string("essai")
	bin.close()
	var copy: Dictionary = again_catalog.duplicate_world(made.id)
	check(copy.get("animals") == {"ecureuil": 1, "renard": 5} and FileAccess.get_file_as_string(again_catalog.world_folder(copy.id).path_join(Animals.FILE)) == "essai", "a copied world keeps its appearance versions and its saved families")
	Store.delete_folder(CATALOG_PATH.get_basename() + "-mondes")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CATALOG_PATH))
	catalog = null
	old_catalog = null
	again_catalog = null

	# --- B. Tirage des familles par la graine. ---
	var terrain := SmoothTerrain.new()
	terrain.setup(SEED, [], Generation.defaults())
	var started := Time.get_ticks_usec()
	var first: Array = Species.families(terrain, SEED, "ecureuil", 1)
	var cold_ms := (Time.get_ticks_usec() - started) / 1000.0
	started = Time.get_ticks_usec()
	var again: Array = Species.families(terrain, SEED, "ecureuil", 1)
	var warm_ms := (Time.get_ticks_usec() - started) / 1000.0
	var fresh_terrain := SmoothTerrain.new()
	fresh_terrain.setup(SEED, [], Generation.defaults())
	var fresh: Array = Species.families(fresh_terrain, SEED, "ecureuil", 1)
	check(first.size() > 0 and str(first) == str(again) and str(first) == str(fresh), "same seed, same families (%d), on a new terrain too" % first.size())
	var animals_total := 0
	var in_woods := true
	var apart := INF
	var spots_ok := true
	var ids_ok := true
	for index in range(first.size()):
		var family: Dictionary = first[index]
		animals_total += int(family.count)
		ids_ok = ids_ok and int(family.id) == index and int(family.count) >= 3 and int(family.count) <= 4 and float(family.radius) >= 8.0 and float(family.radius) <= 12.0
		var wood: Dictionary = terrain.forest_at(family.home)
		in_woods = in_woods and not wood.is_empty() and int(wood.forest.kind) != SmoothTerrain.FOREST_PINE
		spots_ok = spots_ok and Species.spot_ok(terrain, family.home, info)
		for other in range(index):
			apart = minf(apart, (family.home as Vector2).distance_to(first[other].home))
	print("MESURE: graine %d : %d familles, %d écureuils ; tirage %.1f ms la première fois (terrain jamais lu), %.1f ms ensuite ; écart le plus petit %.1f m" % [SEED, first.size(), animals_total, cold_ms, warm_ms, apart])
	check(first.size() >= 28 and first.size() <= 52 and animals_total >= 84 and animals_total <= 208, "about 40 families of squirrels in a world (%d families, %d animals)" % [first.size(), animals_total])
	check(ids_ok and in_woods and spots_ok and apart >= 16.0, "every family: 3 to 4 members, in a broadleaf forest or an orchard, on firm ground, 16 m apart at least")
	var moved_version: Array = Species.families(terrain, SEED, "ecureuil", 2)
	var same_homes := 0
	for index in range(mini(first.size(), moved_version.size())):
		if (first[index].home as Vector2).distance_to(moved_version[index].home) < 0.01:
			same_homes += 1
	check(not moved_version.is_empty() and same_homes == 0, "another appearance version would place the families elsewhere (existing worlds keep theirs)")
	# Membres : deux parents, des jeunes plus petits, près du centre, toujours les mêmes.
	var members_ok := true
	var members_same := true
	for family: Dictionary in first:
		var list: Array = Species.members(terrain, family)
		members_same = members_same and str(list) == str(Species.members(fresh_terrain, fresh[int(family.id)]))
		members_ok = members_ok and list.size() == int(family.count)
		for index in range(list.size()):
			var member: Dictionary = list[index]
			var sizes: Array = info.young_size if index >= 2 else info.adult_size
			members_ok = members_ok and bool(member.young) == (index >= 2) and float(member.size) >= sizes[0] and float(member.size) <= sizes[1] and (member.at as Vector2).distance_to(family.home) <= float(family.radius) * 0.6 + 0.01 and Species.spot_ok(terrain, member.at, info)
	check(members_ok and members_same, "members: two parents then smaller young ones, near the centre, on firm ground, the same every time")
	# D'autres graines : toujours entre les bornes.
	var counts := [first.size()]
	for other_seed: int in [12345, 99]:
		var other := SmoothTerrain.new()
		other.setup(other_seed, [], Generation.defaults())
		counts.append(Species.families(other, other_seed, "ecureuil", 1).size())
	check(counts.all(func(count: int) -> bool: return count >= 28 and count <= 52) and counts[1] != counts[0] or counts[2] != counts[0], "other seeds: other families, 28 to 52 of them (%s)" % str(counts))
	# Monde sans forêt (génération 23) : dans l'herbe, hors du sable.
	var old_options := {"version": 23}
	for spec: Dictionary in Generation.specs_for(23):
		old_options[spec.key] = spec.default
	var old_terrain := SmoothTerrain.new()
	old_terrain.setup(12345, [], old_options)
	var meadow: Array = Species.families(old_terrain, 12345, "ecureuil", 1)
	var meadow_ok: bool = Generation.valid(old_options) and old_terrain.forests().is_empty() and not meadow.is_empty()
	for family: Dictionary in meadow:
		meadow_ok = meadow_ok and Species.spot_ok(old_terrain, family.home, info) and not old_terrain.is_desert(family.home)
	check(meadow_ok and meadow.size() <= roundi(40.0 * pow(old_terrain.half_zones / 48.0, 2.0)) + 1, "a world without forests (generation 23, %d zones wide): %d families in the grass, none on sand" % [old_terrain.half_zones * 2, meadow.size()])
	# Sans monde : réglages du Web.
	var web := Animals.new()
	web.setup(null, terrain, SEED, {"ecureuil": 1}, true)
	check(web.near_zones == 6 and web.far_extra == 4 and web.view.max_animated == 12 and is_equal_approx(web.view.draw_distance, 40.0) and web.view.draw_distance < web.near_zones * 8.0, "Web: near simulation 6 zones, far +4, 12 animated at most, drawn up to 40 m")
	web.free()
	# Naissances étalées (#159) : les familles proches naissent tout de suite, les lointaines une par passage.
	var lone := Animals.new()
	lone.setup(null, terrain, SEED, {"ecureuil": 1}, false, false)
	var crowded: Vector2 = first[0].home
	var most_around := 0
	for family: Dictionary in first:
		var around := 0
		for other: Dictionary in first:
			var apart_here: float = (family.home as Vector2).distance_to(other.home)
			if apart_here > 104.0 and apart_here <= 176.0:
				around += 1
		if around > most_around:
			most_around = around
			crowded = family.home
	lone.observer = Vector3(crowded.x, terrain.height_at(crowded.x, crowded.y), crowded.y)
	lone.observer_active = false
	lone.update(DT)
	var first_births: int = lone.births
	var first_near: int = lone.near.size()
	var spread_ok := true
	for step in range(1, 30 * 30):
		var before_births: int = lone.births
		lone.update(DT)
		spread_ok = spread_ok and lone.births - before_births <= Animals.BIRTHS_PER_PASS
	var in_range := 0
	for family: Dictionary in first:
		if (family.home as Vector2).distance_to(crowded) <= 176.0:
			in_range += 1
	check(most_around >= 2 and first_births <= first_near + Animals.BIRTHS_PER_PASS and spread_ok and lone.near.size() + lone.far.size() == in_range and lone.births == in_range, "births are spread out: near families at once (%d), far ones one per pass (%d families in range, all there after 30 s)" % [first_near, in_range])
	var lone_started := Time.get_ticks_usec()
	for step in range(1800):
		lone.update(DT)
	print("MESURE: sans monde, %d familles proches et %d lointaines : %.1f µs par image au fil principal (vie comprise, sans dessin)" % [lone.near.size(), lone.far.size(), float(Time.get_ticks_usec() - lone_started) / 1800.0])
	lone.free()

	# --- C. Dans le monde. ---
	Store.delete_folder(FOLDER)
	w = WorldScene.instantiate()
	w.terrain_seed = SEED
	w.generation_options = Generation.defaults()
	w.save_folder = FOLDER
	w.load_distance = 4
	root.add_child(w)
	await frames(5)
	w.player.set_physics_process(false)
	var manager = w.animals
	check(manager != null and w.animal_versions == {"ecureuil": 1} and manager.families.size() >= 28 and manager.families.size() <= 52, "the world opens with its animals (%d families, drawn in %.1f ms)" % [manager.families.size() if manager != null else 0, manager.setup_ms if manager != null else 0.0])
	print("MESURE: tirage des familles à l'ouverture du monde : %.1f ms" % manager.setup_ms)
	check(not manager.view.is_queued_for_deletion() and manager.view.max_animated == 16 and is_equal_approx(manager.view.draw_distance, 70.0) and manager.near_zones == 12 and manager.far_extra == 10, "PC: near simulation 12 zones, far +10, 16 animated at most, drawn up to 70 m")
	check(w.get_world_info_text(1).contains("Animaux : ") and w.animals_text().contains("familles"), "world information (F3) has a line about the animals")
	# Une famille au territoire assez dégagé (trois places libres : la fuite, le trou, la butte) ; le joueur à 15 m du
	# centre (plus loin que la distance de fuite de chacun).
	var family = manager.families[0]
	var spots: Array = []
	for candidate in manager.families:
		if absf(candidate.home.x) < 300.0 and absf(candidate.home.y) < 300.0:
			var found: Array = open_spots(candidate, info, 3)
			if found.size() > spots.size() or spots.is_empty():
				family = candidate
				spots = found
			if spots.size() == 3:
				break
	var stand: Vector2 = family.home + Vector2(15.0, 0.0)
	await go_to(stand)
	run(1.0)
	check(family.level == Animals.NEAR and family.born and family.members.size() == family.count and manager.near.has(family), "a family near the player is simulated every frame (%d members)" % family.members.size())
	# 40 secondes de vie : jamais sous terre, jamais en l'air, jamais dans l'eau, jamais de saut de hauteur.
	var worst_under := 0.0
	var worst_over := 0.0
	var worst_wet := -INF
	var worst_jump := 0.0
	var worst_far := 0.0
	var states_seen := {}
	var travelled := 0.0
	var last := {}
	var measured := 0
	var life_usec := 0
	for step in range(1200):
		var update_started := Time.get_ticks_usec()
		manager.update(DT)
		life_usec += Time.get_ticks_usec() - update_started
		for near_family in manager.near:
			for animal in near_family.members:
				states_seen[animal.state] = true
				if last.has(animal):
					var before: Array = last[animal]
					travelled += flat(animal.position).distance_to(flat(before[0]))
					if not animal.airborne and not before[1]:
						worst_jump = maxf(worst_jump, absf(animal.position.y - before[0].y))
				last[animal] = [animal.position, animal.airborne]
		if step % 15 == 0:
			for near_family in manager.near:
				for animal in near_family.members:
					worst_far = maxf(worst_far, flat(animal.position).distance_to(near_family.home) - near_family.radius)
					if animal.airborne:
						continue
					var ground := ground_y(animal.position.x, animal.position.z, animal.position.y + 3.0) if animal.close else NAN
					if is_nan(ground):
						ground = w.terrain.height_at(animal.position.x, animal.position.z)
					measured += 1
					worst_under = maxf(worst_under, ground - animal.position.y)
					worst_over = maxf(worst_over, animal.position.y - ground)
					worst_wet = maxf(worst_wet, w.water_surface(flat(animal.position)) - ground)
	print("MESURE: 40 s de vie, %d familles proches, %d mesures : au plus %.1f cm sous le sol, %.1f cm au-dessus, saut de hauteur %.1f cm, %.1f m hors du territoire ; %.0f m parcourus ; réflexions par image %d au plus, choix de chemin %d" % [manager.near.size(), measured, worst_under * 100.0, worst_over * 100.0, worst_jump * 100.0, worst_far, travelled, manager.most_thinks, manager.most_picks])
	var near_animals := 0
	for near_family in manager.near:
		near_animals += near_family.members.size()
	print("MESURE: simulation proche, %d familles (%d animaux), %d lointaines : %.1f µs par image au fil principal (rayons du sol réel compris)" % [manager.near.size(), near_animals, manager.far.size(), life_usec / 1200.0])
	check(measured > 100 and worst_under <= 0.04 and worst_over <= 0.04, "40 s of life: no animal under the ground or in the air (%.1f cm under, %.1f cm above at most)" % [worst_under * 100.0, worst_over * 100.0])
	check(worst_wet <= float(info.wade) + 0.05 and worst_jump <= float(info.step_up) + 0.05, "never in water, never a jump in height (step of %.0f cm at most: %.1f cm)" % [float(info.step_up) * 100.0, worst_jump * 100.0])
	check(travelled > 20.0 and states_seen.has(Species.REST) and states_seen.has(Species.WATCH) and states_seen.has(Species.WALK) and states_seen.has(Species.BOUND) and states_seen.has(Species.EAT), "they rest, watch, walk, bound and eat (%.0f m travelled)" % travelled)
	check(worst_far <= 14.0, "they stay on their territory, or come back to it (%.1f m out at most)" % worst_far)
	check(manager.most_thinks <= maxi(Animals.THINKS_PER_FRAME, ceili(DT * 240.0)) and manager.most_picks <= Animals.PICKS_PER_FRAME, "updates are spread out: %d thoughts and %d path choice per frame at most" % [manager.most_thinks, manager.most_picks])
	# Un animal visé : son nom.
	var shown = family.members[0]
	var aim_from: Vector3 = shown.position + Vector3(0.0, 0.4, 2.0)
	var aim: Dictionary = manager.animal_on_ray(aim_from, (shown.position + Vector3.UP * 0.17 - aim_from).normalized(), 5.0)
	check(aim.get("name", "") == "Écureuil" and manager.animal_on_ray(aim_from, Vector3.UP, 5.0).is_empty() and manager.animal_on_ray(aim_from, (shown.position - aim_from).normalized(), 1.0).is_empty(), "aiming at an animal within reach gives its name")
	check(family.members[family.members.size() - 1].young and str(info.young_name) == "Jeune écureuil", "the young ones have their own name")

	# --- D. Fuite. ---
	# Trois places dégagées du territoire : la fuite, le trou, la butte.
	check(spots.size() == 3, "three clear places on the territory for the next checks (%d found)" % spots.size())
	while spots.size() < 3:
		spots.append(family.home + Vector2.from_angle(spots.size() * 2.1) * family.radius * 0.6)
	var runner = family.members[0]
	var outward: Vector2 = (spots[0] - family.home).normalized()
	stage(family, runner, spots[0])
	await go_to(spots[0] + outward * 11.0)
	stage(family, runner, spots[0])
	run(0.5)
	var calm_distance: float = flat(runner.position).distance_to(flat(w.player.global_position))
	check(not runner.fleeing and runner.state == Species.REST and calm_distance > 10.0, "a player 11 m away does not disturb")
	# Accroupi à 4 m : il ne fuit pas ; debout : il fuit.
	w.player.crouching = true
	place_player(spots[0] + outward * 4.0)
	hold(runner)
	run(1.0)
	check(not runner.fleeing and runner.state == Species.REST, "a crouching player can come to 4 m")
	w.player.crouching = false
	run(0.6)
	var fled: bool = runner.fleeing and runner.state == Species.BOUND and is_equal_approx(runner.speed, float(info.flee))
	# Les autres (au nid, à plus de 9 m du joueur) : dressés à regarder ; aucun ne reste à se reposer.
	var watchers := 0
	for other in family.members:
		if other != runner and other.state == Species.WATCH:
			watchers += 1
	run(4.0)
	var after_distance: float = flat(runner.position).distance_to(flat(w.player.global_position))
	check(fled and after_distance >= float(info.flee_at) + 3.0, "a standing player at 4 m: it bounds away (%.1f m away after 4 s)" % after_distance)
	check(watchers == family.members.size() - 1, "the rest of the family stands up and watches")
	# Acculé (perché sur un pilier de pierre de 4 m : aucun chemin, trop haut pour sauter) : il reste aux aguets, face au
	# joueur. La pierre posée sur lui : il est d'abord remonté dessus.
	stage(family, runner, spots[0])
	place_player(spots[0] + outward * 4.0)
	var pillar_foot: float = runner.position.y
	pile(SmoothTerrain.point_of(runner.position), 1, 8, SmoothTerrain.STONE)
	await frames(4)
	run(1.5)
	var cornered: bool = runner.state == Species.WATCH and not runner.fleeing and not runner.leaping and flat(runner.position).distance_to(spots[0]) < 0.01 and runner.position.y - pillar_foot > 3.2 and absf(angle_difference(runner.heading, atan2(outward.x, outward.y))) < 0.01
	check(cornered, "cornered (on a 4 m pillar: no path, too high to jump, %.1f m up): it stays on the watch, facing the player" % (runner.position.y - pillar_foot))
	# Redescendu par le test (3 m plus près du nid) pour la suite.
	stage(family, runner, spots[0] - outward * 3.0)
	# Le joueur parti : chacun revient sur le territoire.
	for animal in family.members:
		animal.time_left = 0.5
	await go_to(family.home + Vector2(40.0, 0.0))
	run(45.0)
	var back := true
	for animal in family.members:
		back = back and flat(animal.position).distance_to(family.home) <= family.radius + 1.0
	check(back, "the player gone, everyone comes back to the territory")

	# --- E. Gravité : le sol creusé sous un animal, puis de la terre posée sur lui. ---
	var sitter = family.members[1]
	stage(family, sitter, spots[1])
	await go_to(spots[1] + (spots[1] - family.home).normalized() * 9.0)
	stage(family, sitter, spots[1])
	run(0.5)
	var seat: Vector3 = sitter.position
	var seat_ground := ground_y(seat.x, seat.z, seat.y + 3.0)
	check(sitter.close and not is_nan(seat_ground) and absf(seat.y - seat_ground) <= 0.03, "near the player, an animal stands on the real ground (ray): %.1f cm" % (absf(seat.y - seat_ground) * 100.0))
	dig(SmoothTerrain.point_of(seat), 2, 3)
	await frames(4)
	hold(sitter)
	var landed := false
	for step in range(90):
		manager.update(DT)
		if not sitter.airborne and seat.y - sitter.position.y > 0.5:
			landed = true
			break
	var hole_ground := ground_y(seat.x, seat.z, seat.y + 3.0)
	check(landed and not is_nan(hole_ground) and seat.y - hole_ground > 0.8 and absf(sitter.position.y - hole_ground) <= 0.04 and flat(sitter.position).distance_to(flat(seat)) < 0.01, "ground dug under an animal: it falls onto the new ground (%.2f m lower, %.1f cm from it)" % [seat.y - sitter.position.y, absf(sitter.position.y - hole_ground) * 100.0])
	# Tombé de haut, il ne reste pas au fond : il ressort d'un grand bond.
	var out := false
	var out_after := 0.0
	var leapt_out := false
	for step in range(600):
		manager.update(DT)
		out_after += DT
		leapt_out = leapt_out or sitter.leaping
		if not sitter.leaping and not sitter.airborne and sitter.position.y - hole_ground > 0.8 and flat(sitter.position).distance_to(flat(seat)) > 1.5:
			out = true
			break
	var out_ground := ground_y(sitter.position.x, sitter.position.z, sitter.position.y + 3.0)
	check(out and leapt_out and not is_nan(out_ground) and absf(sitter.position.y - out_ground) <= 0.04, "then it leaps out of the hole, back on firm ground (after %.1f s, %.1f m from the hole)" % [out_after, flat(sitter.position).distance_to(flat(seat))])
	# De la terre posée sur lui (à une autre place dégagée) : il remonte dessus.
	stage(family, sitter, spots[2])
	await go_to(spots[2] + (spots[2] - family.home).normalized() * 9.0)
	stage(family, sitter, spots[2])
	run(0.5)
	var mound_at: Vector3 = sitter.position
	pile(SmoothTerrain.point_of(mound_at), 2, 3)
	await frames(4)
	hold(sitter)
	run(1.0)
	var pile_ground := ground_y(mound_at.x, mound_at.z, mound_at.y + 6.0)
	check(not is_nan(pile_ground) and pile_ground - mound_at.y > 0.8 and absf(sitter.position.y - pile_ground) <= 0.04 and flat(sitter.position).distance_to(flat(mound_at)) < 0.01, "earth put on an animal: it comes up on top (%.2f m higher, %.1f cm from the ground)" % [sitter.position.y - mound_at.y, absf(sitter.position.y - pile_ground) * 100.0])
	# Perché sur la butte, aucun chemin n'en descend : au troisième déplacement voulu resté sans chemin, il en saute.
	check(not manager._path_ok(sitter.position, family.home, info), "no path leads down from the mound")
	hold(sitter)
	sitter.hemmed = 2
	manager._hemmed(sitter, family, family.home, false)
	var jumped: bool = sitter.leaping
	for step in range(60):
		manager.update(DT)
		if not sitter.leaping:
			break
	var down_ground := ground_y(sitter.position.x, sitter.position.z, sitter.position.y + 3.0)
	check(jumped and not sitter.leaping and pile_ground - sitter.position.y > 0.8 and not is_nan(down_ground) and absf(sitter.position.y - down_ground) <= 0.04 and sitter.hemmed == 0, "perched on the mound: it jumps off, onto firm ground (%.2f m lower)" % (pile_ground - sitter.position.y))
	for animal in family.members:
		animal.time_left = 0.5

	# --- F. Eau et pentes : aucun chemin ne les traverse. ---
	var wet := Vector2.INF
	var steep := Vector2.INF
	for x in range(-44, 44):
		for z in range(-44, 44):
			var at := Vector2(x, z) * 8.0 + Vector2(4.0, 4.0)
			var column := Vector2i(roundi(at.x / 0.5), roundi(at.y / 0.5))
			var ground: float = w.terrain.ground_height(column)
			if wet == Vector2.INF and w.terrain.water_level_at(at) > ground + 0.4:
				wet = at
			if steep == Vector2.INF and absf(w.terrain.ground_height(column + Vector2i(2, 0)) - ground) > 1.6 and w.terrain.water_level_at(at) == -INF:
				steep = at
		if wet != Vector2.INF and steep != Vector2.INF:
			break
	var dry := wet
	for step in range(1, 60):
		dry = wet + Vector2(step, 0.0)
		if Species.spot_ok(w.terrain, dry, info):
			break
	check(wet != Vector2.INF and not Species.spot_ok(w.terrain, wet, info) and Species.spot_ok(w.terrain, dry, info) and not manager._path_ok(Vector3(dry.x, w.terrain.height_at(dry.x, dry.y), dry.y), wet, info), "no path goes into deep water")
	var foot := steep - Vector2(1.5, 0.0)
	check(steep != Vector2.INF and not Species.spot_ok(w.terrain, steep, info) and not manager._path_ok(Vector3(foot.x, w.terrain.height_at(foot.x, foot.y), foot.y), steep + Vector2(1.5, 0.0), info), "no path climbs a steep slope")

	# --- G. La nuit : au nid, endormis. ---
	await go_to(family.home + Vector2(30.0, 0.0))
	w.day_time = 60.0
	check(manager.is_night(), "1 o'clock in the morning is the night")
	run(50.0)
	var asleep := 0
	var at_nest := true
	for animal in family.members:
		if animal.state == Species.SLEEP:
			asleep += 1
		at_nest = at_nest and flat(animal.position).distance_to(family.home) <= 1.0
	check(asleep == family.members.size() and at_nest, "at night the whole family sleeps at the nest (%d of %d)" % [asleep, family.members.size()])
	w.day_time = 720.0
	run(45.0)
	var awake := 0
	for animal in family.members:
		if animal.state != Species.SLEEP:
			awake += 1
	check(awake == family.members.size(), "in the morning everyone wakes up")

	# --- H. Monde vivant (#159) : niveaux de simulation, rattrapage du temps. ---
	var far_spot: Vector2 = family.home + Vector2(130.0, 0.0)
	if absf(far_spot.x) > 370.0:
		far_spot = family.home - Vector2(130.0, 0.0)
	place_player(far_spot)
	run(1.2)
	check(family.level == Animals.FAR and manager.far.has(family) and not manager.near.has(family), "130 m away: far simulation")
	var far_before := {}
	for far_family in manager.far:
		for animal in far_family.members:
			far_before[animal] = animal.position
	var far_usec := timed_run(30.0)
	var far_moved := 0
	var far_valid := true
	var far_late := 0.0
	for far_family in manager.far:
		far_late = maxf(far_late, manager.clock - far_family.far_time)
		for animal in far_family.members:
			if far_before.has(animal) and animal.position.distance_to(far_before[animal]) > 0.5:
				far_moved += 1
			# Posé sur le sol (celui de la graine ; là où le test a creusé ou posé de la terre : le sol changé).
			var changed_ground: bool = flat(animal.position).distance_to(flat(seat)) < 4.0 or flat(animal.position).distance_to(flat(mound_at)) < 4.0 or flat(animal.position).distance_to(spots[0]) < 4.0
			var expected: float = manager._floor(animal.position.x, animal.position.z) if changed_ground else w.terrain.height_at(animal.position.x, animal.position.z)
			far_valid = far_valid and flat(animal.position).distance_to(far_family.home) <= far_family.radius + 0.01 and absf(animal.position.y - expected) <= 0.02 and animal.state != Species.WALK and animal.state != Species.BOUND
	print("MESURE: simulation lointaine, %d familles lointaines (%d proches) : %.1f µs par image au fil principal ; chaque famille revue toutes les %.1f s au plus" % [manager.far.size(), manager.near.size(), far_usec, far_late])
	check(manager.far.size() > 0 and far_late <= 1.5 and far_moved > 0 and far_valid, "far simulation: every family once a second (%.1f s at most), animals change place on their territory, on the ground (%d moved in 30 s)" % [far_late, far_moved])
	var away_spot: Vector2 = family.home + Vector2(200.0, 0.0)
	if absf(away_spot.x) > 370.0:
		away_spot = family.home - Vector2(200.0, 0.0)
	jump_to(away_spot)
	var left_when: float = manager.clock
	var frozen := []
	for animal in family.members:
		frozen.append(animal.position)
	run(5.0)
	var still := true
	for index in range(family.members.size()):
		still = still and family.members[index].position == frozen[index]
	check(family.level == Animals.AWAY and not manager.far.has(family) and not manager.near.has(family) and still and is_equal_approx(family.left_at, left_when), "200 m away: nothing runs (the moment the family was left is kept)")
	# Rattraper le temps (Oui, par défaut) : de retour après cinq minutes, chacun là où sa vie l'a mené.
	var caught_before: int = manager.caught_up
	manager.clock += 300.0
	jump_to(far_spot)
	var replaced := 0
	var on_territory := true
	for index in range(family.members.size()):
		if family.members[index].position.distance_to(frozen[index]) > 0.3:
			replaced += 1
		on_territory = on_territory and flat(family.members[index].position).distance_to(family.home) <= family.radius
	check(manager.catch_up and family.level == Animals.FAR and manager.caught_up > caught_before and replaced >= family.members.size() - 1 and on_territory and family.left_at < 0.0, "back after five minutes: the time is caught up, the family is elsewhere on its territory (%d of %d moved)" % [replaced, family.members.size()])
	# Une absence courte : celui qui se repose encore n'a pas bougé ; celui qui avait fini n'est pas allé loin.
	jump_to(away_spot)
	for animal in family.members:
		hold(animal, 100.0)
	family.members[0].time_left = 1.0
	var short_before := []
	for animal in family.members:
		short_before.append(animal.position)
	manager.clock += 4.0
	jump_to(far_spot)
	var resting_still := true
	for index in range(1, family.members.size()):
		resting_still = resting_still and family.members[index].position == short_before[index] and absf(family.members[index].time_left - 96.0) < 0.01
	var short_step: float = flat(family.members[0].position).distance_to(flat(short_before[0]))
	check(family.level == Animals.FAR and resting_still and short_step <= float(info.walk) * 4.0 * 0.33 + 0.5 + 0.01, "a short absence (4 s): those still resting have not moved, the one who had finished went %.2f m at most" % short_step)
	# La nuit tombée pendant l'absence : endormis au nid ; le jour revenu : réveillés.
	jump_to(away_spot)
	manager.clock += 600.0
	w.day_time = 60.0
	jump_to(far_spot)
	var night_nest := true
	for animal in family.members:
		night_nest = night_nest and animal.state == Species.SLEEP and flat(animal.position).distance_to(family.home) <= 0.5
	jump_to(away_spot)
	manager.clock += 600.0
	w.day_time = 720.0
	jump_to(far_spot)
	var day_awake := true
	for animal in family.members:
		day_awake = day_awake and animal.state != Species.SLEEP
	check(night_nest and day_awake, "night fell meanwhile: asleep at the nest ; day came back: awake")
	# Sur Non : la famille est retrouvée telle qu'on l'a quittée.
	jump_to(away_spot)
	w.set_world_catch_up(false)
	var kept_places := []
	for animal in family.members:
		kept_places.append([animal.position, animal.state])
	var caught_kept: int = manager.caught_up
	manager.clock += 300.0
	jump_to(far_spot)
	var as_left := true
	for index in range(family.members.size()):
		as_left = as_left and family.members[index].position == kept_places[index][0] and family.members[index].state == kept_places[index][1]
	check(not manager.catch_up and family.level == Animals.FAR and as_left and manager.caught_up == caught_kept, "« Rattraper le temps » on Non: the family is found as it was left")
	w.set_world_catch_up(true)
	check(manager.catch_up, "the setting of the world reaches the animals at once")

	# --- I. Dessin : les 16 plus proches animés, les autres en série. ---
	manager.near_zones = 30
	await go_to(stand)
	run(1.0)
	var moved_animals := []
	var ring := 0
	for near_family in manager.near:
		if moved_animals.size() >= 21:
			break
		for animal in near_family.members:
			var around := stand + Vector2.from_angle(ring * 0.7) * (8.0 + ring * 1.1)
			animal.position = Vector3(around.x, w.terrain.height_at(around.x, around.y), around.y)
			hold(animal)
			moved_animals.append(animal)
			ring += 1
	manager.view._choose()
	manager.view._place_animated()
	manager.view._place_series()
	var models_ready: bool = manager.view.model("ecureuil").scene != null and manager.view.model("ecureuil").poses.size() == 2
	var animated_far := 0.0
	var series_near := INF
	for animal in moved_animals:
		var distance: float = animal.position.distance_to(w.player.global_position)
		if animal.slot >= 0:
			animated_far = maxf(animated_far, distance)
		else:
			series_near = minf(series_near, distance)
	check(models_ready, "squirrel models are there (animated one, and the two still ones drawn in series)")
	check(moved_animals.size() >= 20 and manager.view.animated_count() == 16 and manager.view.series_count() >= moved_animals.size() - 16 and animated_far <= series_near + 0.01, "20 animals around: the 16 nearest are animated, the others drawn in series (%d animated, %d in series)" % [manager.view.animated_count(), manager.view.series_count()])
	if models_ready:
		var model: Dictionary = manager.view.model("ecureuil")
		var probe: Node = (model.scene as PackedScene).instantiate()
		var player: AnimationPlayer = probe.find_child("AnimationPlayer", true, false)
		var skeleton: Skeleton3D = probe.find_child("Skeleton3D", true, false)
		var clips_ok := player != null
		for clip: String in Species.STATE_CLIPS:
			clips_ok = clips_ok and player.has_animation(clip) and player.get_animation(clip).loop_mode == Animation.LOOP_LINEAR and player.get_animation(clip).length >= 0.3
		var bones_ok := skeleton != null
		for bone: String in ["Corps", "Tete", "Bras.G", "Bras.D", "Patte.G", "Patte.D", "Queue1", "Queue2", "Queue3", "Gland"]:
			bones_ok = bones_ok and skeleton.find_bone(bone) >= 0
		var mesh: ArrayMesh = model.mesh
		var triangles := 0
		for surface in range(mesh.get_surface_count()):
			triangles += mesh.surface_get_array_index_len(surface) / 3
		var far_triangles := 0
		for pose: String in model.poses:
			var far_mesh: ArrayMesh = model.poses[pose].mesh
			far_triangles = maxi(far_triangles, far_mesh.surface_get_array_index_len(0) / 3)
		print("MESURE: écureuil animé %d triangles, %d surface(s), %d os ; modèles figés %d triangles au plus ; hauteur du modèle %.2f" % [triangles, mesh.get_surface_count(), skeleton.get_bone_count() if skeleton != null else 0, far_triangles, float(model.top)])
		check(clips_ok and bones_ok, "animated squirrel: its six looping animations (repos, guet, marche, saut, mange, dort) and its bones")
		# Le gland (brun) : tenu seulement quand il mange, caché le reste du temps (son os réduit à presque rien).
		var gland_scales := {}
		if clips_ok and bones_ok:
			root.add_child(probe)
			var gland := skeleton.find_bone("Gland")
			for clip: String in Species.STATE_CLIPS:
				player.play(clip)
				player.advance(0.25)
				gland_scales[clip] = skeleton.get_bone_pose_scale(gland).x
			player.stop()
			root.remove_child(probe)
		var gland_ok := gland_scales.size() == Species.STATE_CLIPS.size()
		for clip: String in gland_scales:
			gland_ok = gland_ok and ((float(gland_scales[clip]) > 0.9) if clip == "mange" else (float(gland_scales[clip]) < 0.05))
		check(gland_ok, "the acorn is held only while eating, hidden in the other animations (%s)" % str(gland_scales))
		check(mesh.get_surface_count() == 1 and triangles <= 2600 and far_triangles <= 600 and far_triangles > 0, "light models: %d triangles animated, %d at most drawn in series" % [triangles, far_triangles])
		probe.free()
		# Taille dans le monde : 35 cm pour un adulte.
		var slot: Dictionary = manager.view.slots[moved_animals[0].slot] if moved_animals[0].slot >= 0 else {}
		var scale_seen: float = (slot.node as Node3D).transform.basis.get_scale().y * float(model.top) / moved_animals[0].size if not slot.is_empty() else 0.0
		check(is_equal_approx(snappedf(scale_seen, 0.001), 0.35), "an adult squirrel is 35 cm tall in the world (%.3f m)" % scale_seen)
	manager.near_zones = 12

	# --- J. Sauvegarde. ---
	await go_to(stand)
	run(1.0)
	var saved_places := []
	for animal in family.members:
		hold(animal)
		saved_places.append([animal.position, animal.heading, animal.size, animal.young])
	check(w.save_now(), "the world is saved")
	var path := FOLDER.path_join(Animals.FILE)
	var size := FileAccess.get_file_as_bytes(path).size() if FileAccess.file_exists(path) else 0
	var touched := 0
	for other in manager.families:
		if other.touched:
			touched += 1
	print("MESURE: animaux.bin : %d octets pour %d familles simulées sur %d (%.0f octets par famille)" % [size, touched, manager.families.size(), float(size) / maxf(touched, 1.0)])
	check(size > 0 and size < 4096 and touched > 0 and touched < manager.families.size(), "animaux.bin: only the families already simulated (%d of %d), %d bytes" % [touched, manager.families.size(), size])
	check(not manager.dirty and w.save_now() and FileAccess.get_file_as_bytes(path).size() == size, "nothing moved: nothing written again")
	var data: Dictionary = manager.to_data()
	check(Animals.valid_data(data) and int(data.format) == Animals.FORMAT and int(data.especes.ecureuil.apparition) == 1 and (data.especes.ecureuil.familles as Array).size() == touched and is_equal_approx(float(data.temps), manager.clock), "numbered format, appearance version and the animals' life time kept with the families")
	var family_id: int = family.id
	var total_families: int = manager.families.size()
	# Une famille quittée (loin) : le moment où on l'a quittée est enregistré avec elle.
	var left_id := -1
	var left_time := 0.0
	for other in manager.families:
		if other.born and other.level == Animals.AWAY and other.left_at >= 0.0:
			left_id = other.id
			left_time = other.left_at
			break
	var saved_clock: float = manager.clock
	root.remove_child(w)
	w.free()
	w = WorldScene.instantiate()
	w.terrain_seed = SEED
	w.generation_options = Generation.defaults()
	w.save_folder = FOLDER
	w.load_distance = 4
	root.add_child(w)
	manager = w.animals
	var reopened = manager.by_species.ecureuil[family_id]
	var kept := 0
	for other in manager.families:
		if not other.saved.is_empty():
			kept += 1
	check(manager.families.size() == total_families and kept == touched and not reopened.born and reopened.touched, "world opened again: the saved families are read (%d), the others come from the seed" % kept)
	check(left_id >= 0 and is_equal_approx(manager.clock, saved_clock) and absf(manager.by_species.ecureuil[left_id].left_at - left_time) <= 0.51 and absf(reopened.left_at - saved_clock) <= 0.51, "the animals' life time goes on from one game to the next ; each family keeps the moment it was left (to catch up later)")
	manager._born(reopened)
	var same_places: bool = reopened.members.size() == saved_places.size()
	var worst_place := 0.0
	for index in range(mini(reopened.members.size(), saved_places.size())):
		var animal = reopened.members[index]
		var place: Array = saved_places[index]
		worst_place = maxf(worst_place, flat(animal.position).distance_to(flat(place[0])))
		same_places = same_places and flat(animal.position).distance_to(flat(place[0])) <= 0.011 and absf(animal.position.y - place[0].y) <= 0.05 and absf(angle_difference(animal.heading, place[1])) <= 0.03 and absf(animal.size - place[2]) <= 0.006 and animal.young == place[3]
	check(same_places, "every animal is back at its place, to the centimetre (%.1f cm at most), same heading and size" % (worst_place * 100.0))
	await frames(3)
	w.player.set_physics_process(false)
	run(1.0)
	check(w.save_now() and FileAccess.get_file_as_bytes(path).size() >= size - 8, "saved again: the families not met this time are kept in the file")
	# Une autre version d'apparition, un format plus récent : rien n'est relu, sans erreur.
	var strict := Animals.new()
	strict.setup(null, w.terrain, SEED, {"ecureuil": 2}, false, false)
	strict.from_data(data)
	var newer: Dictionary = data.duplicate(true)
	newer.format = Animals.FORMAT + 1
	var later := Animals.new()
	later.setup(null, w.terrain, SEED, {"ecureuil": 1}, false, false)
	later.from_data(newer)
	var plain := Animals.new()
	plain.setup(null, w.terrain, SEED, {"ecureuil": 1}, false, false)
	plain.from_data(data)
	check(strict.families.all(func(other) -> bool: return other.saved.is_empty()) and later.families.all(func(other) -> bool: return other.saved.is_empty()) and plain.families.any(func(other) -> bool: return not other.saved.is_empty()), "families saved under another appearance version or a newer format are not read")
	strict.free()
	later.free()
	plain.free()
	# Fichier illisible : mis de côté, le monde s'ouvre avec les animaux de la graine.
	root.remove_child(w)
	w.free()
	var broken := FileAccess.open(path, FileAccess.WRITE)
	broken.store_string("ceci n'est pas un fichier d'animaux")
	broken.close()
	w = WorldScene.instantiate()
	w.terrain_seed = SEED
	w.generation_options = Generation.defaults()
	w.save_folder = FOLDER
	w.load_distance = 4
	root.add_child(w)
	var set_aside := false
	for file_name in DirAccess.get_files_at(FOLDER):
		set_aside = set_aside or file_name.begins_with(Animals.FILE + ".illisible-")
	check(w.animals != null and w.animals.families.size() == total_families and w.animals.families.all(func(other) -> bool: return other.saved.is_empty()) and set_aside and not FileAccess.file_exists(path), "unreadable file: set aside, never overwritten ; the world opens with the animals of the seed")
	root.remove_child(w)
	w.free()
	Store.delete_folder(FOLDER)
	print("RESULT: %d animal checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
