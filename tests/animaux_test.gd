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
# - 0.0.9.51 : prêts d'avance (modèles, dessins en série, naissances) : rien de montré, rien de changé.
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const Species = preload("res://scripts/animals/animal_species.gd")
const Animals = preload("res://scripts/animals/animals.gd")
const AnimalCard = preload("res://scripts/animals/animal_card.gd")
const AnimalView = preload("res://scripts/animals/animal_view.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Store = preload("res://scripts/world/world_store.gd")
const DayNight = preload("res://scripts/nature/day_night.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const ItemIcons = preload("res://scripts/items/item_icons.gd")
const GroundItems = preload("res://scripts/items/ground_items.gd")
const WorldScene = preload("res://scenes/world.tscn")
const FOLDER := "res://.godot/essais/tests/animaux/animaux-test-monde"
const CATALOG_PATH := "res://.godot/essais/tests/animaux/animaux-test-mondes.json"
const SEED := 1864659616
const DT := 1.0 / 30.0
# 0.0.9.5 : l'écureuil grimpe aussi (il ne mord jamais : céleste).
const SQUIRREL_CLIPS := ["repos", "guet", "marche", "saut", "mange", "dort", "grimpe"]
var checks := 0
var failures := 0
var w: Node3D

func _initialize() -> void:
	Essais.du_test("animaux")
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
	# 0.0.9.37 (#371) : ni noisette, ni poursuite, ni trou en cours.
	w.animals.squirrels.forget(animal)
	animal.tree = null
	animal.climb_phase = 0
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
func open_spots(family, info: Dictionary, wanted: int, reach := 0.7) -> Array:
	var trees := []
	var zone := Vector2i(floori(family.home.x / 8.0), floori(family.home.y / 8.0))
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			for tree: Dictionary in w.terrain.trees_in_zone(zone + Vector2i(dx, dz)):
				trees.append(Vector2(tree.x, tree.z))
	var found := []
	for turn in range(32):
		var tried: Vector2 = family.home + Vector2.from_angle(TAU * turn / 32.0) * family.radius * reach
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
	check(Species.current_versions() == {"ecureuil": 3, "renard": 2, "sphere": 2, "rat_demon": 2, "piranha": 2, "brioche": 1, "pic": 2} and Species.complete({}) == Species.current_versions() and Species.complete(null) == Species.current_versions(), "a world from before the animals takes the current appearance versions")
	# 0.0.9.28 (#378) : 2,5 fois plus de familles dans les nouveaux mondes ; les anciennes versions ne changent pas.
	var dense_fox: Dictionary = Species.density_info("renard", 2)
	check(Species.density_info("ecureuil", 2) == Species.SPECIES.ecureuil and Species.density_info("renard", 1) == Species.SPECIES.renard and Species.density_info("sphere", 1) == Species.SPECIES.sphere and Species.density_info("brioche", 1) == Species.SPECIES.brioche, "#378: older appearance versions keep their settings (same families)")
	check(int(dense_fox.highest) == 25 and int(dense_fox.lowest) == 15 and is_equal_approx(float(dense_fox.spacing), 70.0 / 1.6) and dense_fox.group == Species.SPECIES.renard.group, "#378: new versions: 2.5 times more families, spacing ÷ 1.6, groups unchanged")
	check(Species.complete({"ecureuil": 1}, {"ecureuil": 3, "renard": 1}) == {"ecureuil": 1, "renard": 1}, "a noted version never changes ; a species added later takes its current version")
	check(Species.complete({"ecureuil": "x", "dragon": 2, "renard": 0, 7: 1}, {"ecureuil": 2, "renard": 4}) == {"ecureuil": 2, "renard": 4}, "anything that is not « known species → whole number ≥ 1 » is set aside")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CATALOG_PATH))
	Store.delete_folder(CATALOG_PATH.get_basename() + "-mondes")
	var catalog := Catalog.new(CATALOG_PATH)
	var made: Dictionary = catalog.create_world("Animaux essai", "4242")
	var base_path: String = catalog.world_folder(made.id).path_join(Store.BASE_FILE)
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base_path))
	check(made.get("animals") == {"ecureuil": 3, "renard": 2, "sphere": 2, "rat_demon": 2, "piranha": 2, "brioche": 1, "pic": 2} and base.get("animaux") == {"ecureuil": 3.0, "renard": 2.0, "sphere": 2.0, "rat_demon": 2.0, "piranha": 2.0, "brioche": 1.0, "pic": 2.0}, "a new world notes the appearance versions in monde.json at once")
	# #159 : « Rattraper le temps », réglage du monde : Oui par défaut, enregistré dans la liste et dans monde.json.
	check(Catalog.TIME_OPTIONS.catch_up.default == "yes" and Catalog.TIME_OPTIONS.catch_up.options.keys() == ["yes", "no"] and made.get("catch_up", "yes") == "yes" and base.get("rattraper_le_temps") == "yes", "« Rattraper le temps » is a setting of the world, Oui by default")
	check(catalog.set_time_option(made.id, "catch_up", "no") and Catalog.new(CATALOG_PATH).find_world(made.id).catch_up == "no" and JSON.parse_string(FileAccess.get_file_as_string(base_path)).get("rattraper_le_temps") == "no" and not catalog.set_time_option(made.id, "catch_up", "peut-etre"), "it is saved with the world (list of worlds and monde.json)")
	check(catalog.set_time_option(made.id, "catch_up", "yes"), "and can be changed back")
	# Proposé à la création d'un monde et dans Paramètres → Monde.
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = load("res://scripts/menus/user_settings.gd").new("res://.godot/essais/tests/animaux/animaux-test-reglages.json")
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
	# 0.0.9.3 : Paramètres → Vidéo → Animaux : barres à deux poignées, animation ; débuts et apparition : développeur.
	app.show_page("settings")
	app.show_settings_section("video")
	await process_frame
	var rows: Dictionary = app.range_rows
	check(rows.has("animals_near") and rows.has("animals_far") and rows.has("animals_spawn_max") and app.choice_buttons.has("animal_animation") and app.setting_sliders.has("animals_near_min") and app.setting_fields.has("animals_far_min") and app.settings_pages.video.Animaux.box.is_ancestor_of(app.setting_fields.animals_far), "Vidéo → Animaux: near and far simulation (two-handle bars), animation of the animals")
	check(rows.animals_near.holder.visible and not rows.animals_near.start_field.visible and not rows.animals_spawn_max.holder.visible and not rows.animals_near.bar.start_enabled, "outside developer mode: the start handles and the appearance distance are hidden")
	check(app.settings.values.animals_near == 12.0 and app.settings.values.animals_far == 10.0 and app.settings.values.animal_animation == "balanced" and app.settings.values.animals_spawn_min == 3.0 and app.settings.values.animals_spawn_max == 20.0 and Settings.WEB_DEFAULTS.animals_near == 6.0 and Settings.WEB_DEFAULTS.animals_far == 4.0, "defaults: 0 to 12 zones, +0 to +10, Équilibré, appearance 3 to 20 zones (Web: 6, +4)")
	app.setting_sliders.animals_near.value = 8.0
	check(is_equal_approx(app.settings.values.animals_near, 8.0) and app.setting_fields.animals_near.text == Settings.field_text("animals_near", 8.0), "the bar sets the value (saved at once)")
	var range_bar = rows.animals_far.bar
	range_bar._dragging = 2
	range_bar._move(range_bar.x_of(6.0))
	range_bar._dragging = 0
	check(is_equal_approx(app.settings.values.animals_far, 6.0) and app.setting_fields.animals_far.text == "+6", "dragging the end handle: +6")
	app.reset_category("Animaux")
	check(is_equal_approx(app.settings.values.animals_near, 12.0) and is_equal_approx(app.settings.values.animals_far, 10.0) and app.settings.values.animal_animation == "balanced", "↻ of the category: back to 12, +10, Équilibré")
	root.remove_child(app)
	app.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path("res://.godot/essais/tests/animaux/animaux-test-reglages.json"))
	for menu: String in Settings.FILES.values():
		DirAccess.remove_absolute(ProjectSettings.globalize_path("res://.godot/essais/tests/animaux/animaux-test-reglages-" + menu))
	# Un monde d'avant 0.0.9.2 : rien de noté ; à sa première ouverture (app.gd), la version actuelle, pour toujours.
	catalog.worlds[0].erase("animals")
	catalog._save_worlds()
	catalog._write_base_for(made.id)
	var old_catalog := Catalog.new(CATALOG_PATH)
	check(not old_catalog.find_world(made.id).has("animals") and JSON.parse_string(FileAccess.get_file_as_string(base_path)).get("animaux") == {}, "a world from before 0.0.9.2 has nothing noted")
	check(old_catalog.set_animals(made.id, Species.complete(old_catalog.find_world(made.id).get("animals", {}))) and Catalog.new(CATALOG_PATH).find_world(made.id).get("animals") == Species.current_versions() and JSON.parse_string(FileAccess.get_file_as_string(base_path)).get("animaux") == {"ecureuil": 3.0, "renard": 2.0, "sphere": 2.0, "rat_demon": 2.0, "piranha": 2.0, "brioche": 1.0, "pic": 2.0}, "first opening: the versions are written in the list of worlds and in monde.json")
	check(old_catalog.set_animals(made.id, {"ecureuil": 9, "renard": 5, "sphere": 4}) and old_catalog.find_world(made.id).animals == Species.current_versions(), "a noted version is kept for ever")
	# monde.json fait foi si la liste des mondes a perdu la note.
	old_catalog.worlds[0].erase("animals")
	old_catalog._save_worlds()
	check(Catalog.new(CATALOG_PATH).find_world(made.id).get("animals") == Species.current_versions(), "versions missing from the list are read back from monde.json")
	# La copie d'un monde garde ses animaux (versions et familles enregistrées).
	var again_catalog := Catalog.new(CATALOG_PATH)
	var bin := FileAccess.open(again_catalog.world_folder(made.id).path_join(Animals.FILE), FileAccess.WRITE)
	bin.store_string("essai")
	bin.close()
	var copy: Dictionary = again_catalog.duplicate_world(made.id)
	check(copy.get("animals") == Species.current_versions() and FileAccess.get_file_as_string(again_catalog.world_folder(copy.id).path_join(Animals.FILE)) == "essai", "a copied world keeps its appearance versions and its saved families")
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
	# 0.0.9.3 : une famille jamais vue n'apparaît pas au-delà de la distance d'apparition (20 zones, 160 m).
	var in_range := 0
	for family: Dictionary in first:
		if (family.home as Vector2).distance_to(crowded) <= minf(176.0, lone.spawn_to * 8.0):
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
	# 0.0.9.5 : écureuils de la version 1 (ce test a été fait pour eux) ; renards et sphères : combat_test.gd.
	w.animal_versions = {"ecureuil": 1}
	w.load_distance = 4
	root.add_child(w)
	await frames(5)
	w.player.set_physics_process(false)
	var manager = w.animals
	check(manager != null and int(w.animal_versions.ecureuil) == 1 and manager.by_species.ecureuil.size() >= 28 and manager.by_species.ecureuil.size() <= 52, "the world opens with its animals (%d squirrel families, drawn in %.1f ms)" % [manager.by_species.ecureuil.size() if manager != null else 0, manager.setup_ms if manager != null else 0.0])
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
	# 0.0.9.32 : compté pendant la mesure seulement (avant, le monde a pu jouer des images plus longues, plus de réflexions permises).
	manager.most_thinks = 0
	manager.most_picks = 0
	for step in range(1200):
		var update_started := Time.get_ticks_usec()
		manager.update(DT)
		life_usec += Time.get_ticks_usec() - update_started
		for near_family in manager.near:
			# 0.0.9.11 (#189) : les pics vivent sur les troncs et volent (pics_test.gd).
			if bool(near_family.info.get("perches", false)):
				continue
			for animal in near_family.members:
				states_seen[animal.state] = true
				if last.has(animal):
					var before: Array = last[animal]
					travelled += flat(animal.position).distance_to(flat(before[0]))
					if not animal.airborne and not before[1] and animal.state != Species.CLIMB and not before[2]:
						# 0.0.9.27 : chaque espèce à sa propre marche (le renard monte 45 cm, l'écureuil 32) : on
						# mesure le dépassement de la marche de l'animal, ramené à celle de l'écureuil.
						var own_step := float(near_family.info.get("step_up", info.step_up))
						worst_jump = maxf(worst_jump, absf(animal.position.y - before[0].y) - own_step + float(info.step_up))
				last[animal] = [animal.position, animal.airborne, animal.state == Species.CLIMB]
		if step % 15 == 0:
			for near_family in manager.near:
				if bool(near_family.info.get("perches", false)):
					continue
				for animal in near_family.members:
					worst_far = maxf(worst_far, flat(animal.position).distance_to(near_family.home) - near_family.radius)
					# 0.0.9.19 (#351) : un écureuil sur son tronc (il grimpe enfin) n'est pas « en l'air ».
					# 0.0.9.37 : ni un animal en plein bond (il sort d'un endroit où il est coincé, arc de 35 cm).
					if animal.airborne or animal.leaping or animal.state == Species.CLIMB:
						continue
					var ground := ground_y(animal.position.x, animal.position.z, animal.position.y + 3.0) if animal.close else NAN
					if is_nan(ground):
						ground = w.terrain.height_at(animal.position.x, animal.position.z)
					measured += 1
					worst_under = maxf(worst_under, ground - animal.position.y)
					worst_over = maxf(worst_over, animal.position.y - ground)
					worst_wet = maxf(worst_wet, w.water_surface(flat(animal.position)) - ground - float(near_family.info.get("wade", info.wade)) + float(info.wade))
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
	# 0.0.9.37 (#371) : ou à l'abri dans son arbre.
	check(fled and (after_distance >= float(info.flee_at) + 3.0 or runner.state == Species.CLIMB), "a standing player at 4 m: it bounds away (%.1f m away after 4 s)" % after_distance)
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
		at_nest = at_nest and manager.inside(animal, family) # 0.0.9.45 (#395) : dans leur nid, dès la première nuit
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
		# 0.0.9.28 : un poisson au loin nage dans son lac, au-dessus du fond (plus de bancs depuis #378).
		# 0.0.9.11 (#189) : un pic au loin : posé sur un tronc de son territoire (pics_test.gd).
		if bool(far_family.info.get("perches", false)) or Species.swims(far_family.info):
			continue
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
		night_nest = night_nest and animal.state == Species.SLEEP and manager.inside(animal, family)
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
		for clip: String in SQUIRREL_CLIPS:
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
		check(clips_ok and bones_ok, "animated squirrel: its seven looping animations (repos, guet, marche, saut, mange, dort, grimpe) and its bones")
		# Le gland (brun) : tenu seulement quand il mange, caché le reste du temps (son os réduit à presque rien).
		var gland_scales := {}
		if clips_ok and bones_ok:
			root.add_child(probe)
			var gland := skeleton.find_bone("Gland")
			for clip: String in SQUIRREL_CLIPS:
				player.play(clip)
				player.advance(0.25)
				gland_scales[clip] = skeleton.get_bone_pose_scale(gland).x
			player.stop()
			root.remove_child(probe)
		var gland_ok := gland_scales.size() == SQUIRREL_CLIPS.size()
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

	# --- I bis. 0.0.9.51 (optimisation) : prêts d'avance : modèles, dessins en série et naissances. ---
	var early := AnimalView.new()
	early.setup(manager, false)
	root.add_child(early)
	early.prepare_all()
	var steps := 0
	while not early._to_warm.is_empty() and steps < 200:
		early.warm_next()
		steps += 1
	var animated_ready := true
	var hidden_ready := true
	for species: String in manager.by_species:
		if manager.by_species[species].is_empty() or Species.SPECIES[species].has("drawn"):
			continue
		animated_ready = animated_ready and early.series.has(species) and early.slots.any(func(slot: Dictionary) -> bool: return slot.models.has(species))
	for child in early.get_children():
		hidden_ready = hidden_ready and (child.multimesh.visible_instance_count == 0 if child is MultiMeshInstance3D else not child.visible and child.process_mode == Node.PROCESS_MODE_DISABLED)
	check(steps >= 10 and animated_ready and hidden_ready and early.slots.all(func(slot: Dictionary) -> bool: return slot.animal == null and slot.node == null), "ready ahead: %d things made one by one (a model and a series per species), nothing shown yet" % steps)
	early.queue_free()
	# Une place qui a déjà le modèle de l'espèce est prise d'abord (pas un modèle de plus) ; sinon, la première libre.
	var known := {}
	for slot: Dictionary in manager.view.slots:
		manager.view._rest_slot(slot)
		for species: String in slot.models:
			known[species] = true
	var reused: bool = not known.is_empty() and manager.view._free_slot("aucune") == 0
	for species: String in known:
		reused = reused and manager.view.slots[manager.view._free_slot(species)].models.has(species)
	manager.view._choose()
	check(reused and manager.view.animated_count() > 0, "an animal takes a place that already has its model first (%d species)" % known.size())
	# Naissance préparée d'avance : les mêmes membres que sans préparation, et rien pris au hasard commun.
	var unborn := []
	for any_family in manager.families:
		if not any_family.born and any_family.saved.is_empty() and not any_family.source.is_empty() and unborn.size() < 12:
			unborn.append(any_family)
	var luck: int = manager.rng.state
	var same_members := unborn.size() >= 5
	for any_family in unborn:
		var parts := 0
		while manager._prepare_part(any_family) and parts < 100:
			parts += 1
		same_members = same_members and any_family.prepared and not any_family.born and any_family.members.is_empty() and str(any_family.ready) == str(Species.members(w.terrain, any_family.source))
	check(same_members and manager.rng.state == luck, "births prepared ahead: the same members, the shared luck untouched (%d families)" % unborn.size())

	# --- K. 0.0.9.3 (#324 suite) : caractère, nourrir, Créatif, réglages, rencontres. ---
	await go_to(stand)
	run(1.0)
	var trusts_ok := true
	var starts := {}
	for any_family in manager.families:
		if any_family.species != "ecureuil":
			continue
		for animal in any_family.members:
			var start: float = Animals.first_trust(any_family, animal.rank)
			starts[snappedf(start, 0.01)] = true
			trusts_ok = trusts_ok and start >= float(info.trust) - float(info.shy) - 0.001 and start <= float(info.trust) + float(info.shy) + 0.001 and animal.trust >= 0.0 and animal.trust <= 1.0
	check(trusts_ok and starts.size() > 5 and Animals.first_trust(family, 0) == Animals.first_trust(family, 0), "each animal has its own starting trust, from its seed (%.2f ± %.2f)" % [float(info.trust), float(info.shy)])
	var friend = family.members[0]
	var moods := []
	for minutes: float in [0.0, 360.0, 720.0, 1080.0]:
		w.day_time = minutes
		moods.append(manager.mood_of(friend, family))
	w.day_time = 720.0
	var mood_now: float = manager.mood_of(friend, family)
	check(moods.all(func(mood: float) -> bool: return mood >= -1.0 and mood <= 1.0) and moods.max() - moods.min() > 0.2 and mood_now == manager.mood_of(friend, family) and mood_now != manager.mood_of(family.members[1], family), "the mood changes over the day, differs from one animal to the next, never saved (%s)" % str(moods))
	manager.observer_speed = 0.0
	manager.observer_quiet = false
	friend.trust = 0.15
	manager.observer_holds = ""
	var refuses_plain: bool = not manager.accepts(friend, family)
	manager.observer_holds = "noisette"
	friend.trust = 0.0
	var refuses_stranger: bool = not manager.accepts(friend, family)
	friend.trust = 0.5
	var accepts_food: bool = manager.accepts(friend, family)
	manager.observer_holds = "pomme"
	var refuses_apple: bool = not manager.accepts(friend, family)
	manager.observer_holds = ""
	friend.trust = 0.95
	var accepts_friend: bool = manager.accepts(friend, family)
	check(info.likes == ["noisette", "noisette_decortiquee"] and refuses_plain and refuses_stranger and accepts_food and refuses_apple and accepts_friend, "it decides: empty-handed, a stranger is refused ; with a hazelnut (what it likes) and some trust, accepted ; an apple is not enough ; a great trust is enough alone")
	# Dans le monde : une noisette en main, il ne fuit pas, il vient tout près et attend.
	w.inventory.put("bar", w.inventory.selected(), {"objet": "noisette", "nombre": 5})
	# Des places neuves (loin du pilier, du trou et de la butte des parties D et E).
	var fresh_spots: Array = []
	for candidate: Vector2 in open_spots(family, info, 8, 0.35) + open_spots(family, info, 8, 0.5) + open_spots(family, info, 8, 0.9):
		if [spots[0], spots[1], spots[2], flat(seat), flat(mound_at)].all(func(used: Vector2) -> bool: return used.distance_to(candidate) > 4.5) and fresh_spots.all(func(other: Vector2) -> bool: return other.distance_to(candidate) > 5.0):
			fresh_spots.append(candidate)
	check(fresh_spots.size() >= 2, "two other clear places on the territory (%d found)" % fresh_spots.size())
	while fresh_spots.size() < 2:
		fresh_spots.append(family.home + Vector2.from_angle(fresh_spots.size() * 2.9 + 1.0) * family.radius * 0.5)
	var outward_k: Vector2 = (fresh_spots[0] - family.home).normalized()
	stage(family, friend, fresh_spots[0])
	place_player(fresh_spots[0] + outward_k * 4.0)
	w.player.rotation.y = atan2(outward_k.x, outward_k.y)
	w.player.camera.rotation.x = -0.3
	friend.trust = 0.6
	friend.met = true
	run(0.1)
	manager.observer_speed = 0.0
	run(7.0)
	var beg_distance: float = flat(friend.position).distance_to(flat(w.player.global_position))
	check(str(w.inventory.held().get("objet", "")) == "noisette" and friend.accepted and not friend.fleeing and beg_distance < 1.3 and friend.state != Species.BOUND, "a hazelnut in hand: it does not flee, it comes close (%.2f m) and waits" % beg_distance)
	# Clic droit, visé : il prend la noisette et la mange ; sa confiance monte (la première fois, plus).
	var eye: Vector3 = w.player.camera.global_position
	var toward: Vector3 = friend.position + Vector3.UP * float(info.height) * friend.size * 0.5 - eye
	w.player.rotation.y = atan2(-toward.x, -toward.z)
	w.player.camera.rotation.x = asin(toward.normalized().y)
	var trust_before: float = friend.trust
	var fed_ok: bool = w.feed_aimed_animal()
	# 0.0.9.36 (#364) : la main se tend avant ; ici, il la prend tout de suite.
	w.animal_gesture.settle()
	check(fed_ok and friend.state == Species.EAT and friend.fed and is_equal_approx(friend.trust, minf(trust_before + Animals.FIRST_FEED_TRUST, 1.0)) and int(manager.meetings.ecureuil.nourris) == 1, "right click with the hazelnut, aiming at it: it takes it and eats it, its trust grows (%.2f → %.2f)" % [trust_before, friend.trust])
	# 0.0.9.23 (#381) : tout de suite après : il mange encore, on ne peut pas lui redonner (ni poser la noisette).
	var nuts_left := int(w.inventory.held().get("nombre", 1))
	var trust_fed: float = friend.trust
	var refed: bool = w.feed_aimed_animal()
	check(refed and manager.still_eating(friend) and w.notice.contains("mange encore") and int(w.inventory.held().get("nombre", 1)) == nuts_left and is_equal_approx(friend.trust, trust_fed),"#381: right after, it is still eating: nothing given, nothing put down (%s)" % w.notice)
	var second: bool = manager.feed(friend, family, "noisette")
	check(second and is_equal_approx(friend.trust, minf(trust_before + Animals.FIRST_FEED_TRUST + Animals.FEED_TRUST, 1.0)) and int(manager.meetings.ecureuil.nourris) == 2, "the next ones count less (%.2f)" % friend.trust)
	# 0.0.9.4 (demande de l'utilisateur) : une noisette posée par terre devant lui : il va la manger (comptée « nourri »).
	var heard := []
	var listen := func(animal, _family, given: bool) -> void: heard.append([animal, given])
	manager.ate.connect(listen)
	var hand_before: int = w.inventory.selected()
	# 0.0.9.14 (#356) : une case vide (en Créatif, sans sac : mains et poches seulement).
	w.inventory.select(w.inventory.bar_slots().filter(func(index): return w.inventory.item("bar", index).is_empty())[-1])
	# 0.0.9.37 : les autres restent tranquilles (l'un d'eux la mangeait parfois avant lui).
	for other in family.members:
		hold(other)
	friend.time_left = 0.0
	var toward_player: Vector2 = (flat(w.player.global_position) - flat(friend.position)).normalized()
	var nut_spot: Vector2 = flat(friend.position) + toward_player * 1.2
	var nut_at := Vector3(nut_spot.x, w.terrain.height_at(nut_spot.x, nut_spot.y), nut_spot.y)
	w.ground.add_at({"objet": "noisette", "diametre": 0.02}, nut_at)
	var fed_before: int = int(manager.meetings.ecureuil.nourris)
	var trust_ground: float = friend.trust
	var eaten := false
	for step in range(roundi(12.0 / DT)):
		manager.update(DT)
		if not w.ground.entries.any(func(entry: Dictionary) -> bool: return (entry.position as Vector3).distance_to(nut_at) < 0.05):
			eaten = true
			break
	run(0.2)
	check(eaten and int(manager.meetings.ecureuil.nourris) == fed_before + 1 and friend.trust > trust_ground and friend.state == Species.EAT and heard.any(func(pair: Array) -> bool: return pair[0] == friend and pair[1]), "a hazelnut put on the ground in front of it: it comes and eats it (fed, trust grows, heard as given)")
	# Un étranger (peu de confiance) ne vient pas la chercher sous le nez du joueur.
	var nut_shy := Vector3(nut_at.x, nut_at.y, nut_at.z)
	var stranger = family.members[family.members.size() - 1]
	stage(family, stranger, nut_spot - toward_player * 1.2)
	stranger.trust = 0.0
	friend.position = Vector3(family.home.x, w.terrain.height_at(family.home.x, family.home.y), family.home.y)
	hold(friend, 100.0)
	w.ground.add_at({"objet": "noisette", "diametre": 0.02}, nut_shy)
	manager.observer_quiet = true
	run(6.0)
	manager.observer_quiet = false
	var still_there: bool = w.ground.entries.any(func(entry: Dictionary) -> bool: return (entry.position as Vector3).distance_to(nut_shy) < 0.05)
	check(still_there and int(manager.meetings.ecureuil.nourris) == fed_before + 1, "a squirrel with no trust leaves it there")
	for index in range(w.ground.entries.size() - 1, -1, -1):
		if (w.ground.entries[index].position as Vector3).distance_to(nut_shy) < 0.05:
			w.ground.remove(index)
	w.inventory.select(hand_before)
	# Sons : il grignote (recette de secours si l'enregistrement manque), son petit cri content.
	check(w.sounds.MADE.has("grignoter") and w.sounds.MADE.has("ecureuil_content"), "the sounds of a squirrel eating and of its little happy cry exist")
	var natural := 0
	for step in range(roundi(30.0 / DT)):
		manager.update(DT)
	natural = heard.filter(func(pair: Array) -> bool: return not pair[1]).size()
	check(natural > 0, "squirrels eating on their own are heard too (%d times in the test)" % natural)
	manager.ate.disconnect(listen)
	# Noisette dessinée 1,5 fois plus grande (diamètre enregistré et poids inchangés).
	check(is_equal_approx(GroundItems.size_of({"objet": "noisette", "diametre": 0.02}), 0.02 * Inventory.HAZELNUT_LOOK) and is_equal_approx(GroundItems.size_of({"objet": "pomme", "diametre": 0.1}), 0.1) and Inventory.HAZELNUT_LOOK == 1.5, "0.0.9.4: hazelnuts drawn 1.5 times bigger (apples unchanged)")
	# Un animal du Créatif ne passe pas en Survie (les autres objets, si).
	var carried := Inventory.new()
	carried.set_mode(Inventory.CREATIVE)
	carried.put("bar", 0, Inventory.animal_item("ecureuil"))
	carried.put("bar", 1, {"objet": "noisette", "nombre": 1})
	carried.carry_to(Inventory.SURVIVAL)
	var kept_items := []
	for area: String in ["bar", "grid", "sac"]:
		for index in range(20):
			if carried.usable(area, index) and not carried.item(area, index).is_empty():
				kept_items.append(str(carried.item(area, index).objet))
	check(kept_items.has("animal_ecureuil") and kept_items.has("noisette"), "0.0.9.16 (#352): a squirrel of the Créatif goes into Survie too, like any item (%s)" % str(kept_items))
	var shy = family.members[1]
	stage(family, shy, fresh_spots[1])
	shy.trust = 0.0
	# 0.0.9.5 : il vient de voir un des siens nourri (rassuré) : on enlève ce réconfort pour ce test.
	shy.calm_left = 0.0
	shy.state = Species.REST
	manager.observer_quiet = false
	manager.observer_speed = 10.0
	var refused: bool = not manager.feed(shy, family, "noisette") and shy.fleeing and not manager.feed(shy, family, "pomme")
	manager.observer_speed = 0.0
	check(refused and int(manager.meetings.ecureuil.nourris) == fed_before + 1, "a stranger refuses the hazelnut and goes away ; an apple is never taken")
	# Rencontres : vus, approchés, nourris ; touchés et caressés prêts pour plus tard.
	var met: Dictionary = manager.meetings.get("ecureuil", {})
	check(int(met.get("vus", 0)) >= 1 and int(met.get("approches", 0)) >= 1 and met.has("premier_jour") and met.has("premiere_heure") and int(met.get("touches", -1)) == 0 and int(met.get("caresses", -1)) == 0, "meetings counted by species: seen (%d), approached (%d), fed (%d) ; touched and petted ready for later" % [int(met.get("vus", 0)), int(met.get("approches", 0)), int(met.get("nourris", 0))])
	var reread := Animals.new()
	reread.meetings_from({"ecureuil": {"vus": 3.0, "nourris": "x", "approches": -2}, "dragon": {"vus": 1}, "renard": 4})
	check(reread.meetings == {"ecureuil": {"premier_jour": 0, "premiere_heure": 0, "vus": 3, "approches": 0, "nourris": 0, "touches": 0, "caresses": 0, "combattus": 0, "battus": 0, "jeux": 0, "balles": 0, "pelote": 0}}, "meetings read back: known species and numbers only")
	# 0.1.1.1 (#325) : souvenirs : ce qu'il a mangé, la pire et la meilleure confiance.
	check(int(met.get("repas", {}).get("noisette", 0)) == int(met.nourris) and float(met.confiance_max) >= float(met.confiance_min) and float(met.confiance_max) >= friend.trust - 0.001, "memories: hazelnuts given (%s), best trust %.2f, worst %.2f" % [met.get("repas"), float(met.confiance_max), float(met.confiance_min)])
	reread.meetings_from({"renard": {"repas": {"pomme": 2.0, "pierre": -1, "x": "y"}, "confiance_min": 0.7, "confiance_max": 0.2, "balles": 3, "pelote": 1}})
	check(reread.meetings.renard.repas == {"pomme": 2} and reread.meetings.renard.confiance_min == 0.2 and reread.meetings.renard.confiance_max == 0.7 and reread.meetings.renard.balles == 3 and reread.meetings.renard.pelote == 1, "memories read back, cleaned")
	reread.free()
	# 0.0.9.19 (#354, demande de l'utilisateur) : la fiche d'un animal (O + A) : ce qu'on a fait avec lui, compté, et ce que
	# cela a changé à sa confiance (bornée : ce qui a vraiment changé) ; gardé dans animaux.bin (« fiches »).
	var noted = family.members[0]
	var notes_before: Dictionary = noted.notes.duplicate(true)
	var noted_trust: float = noted.trust
	var given_before: Dictionary = notes_before.get("confiance", {})
	noted.trust = 0.5
	manager._trust_by(noted, family, "caresses", 0.1)
	manager._count(noted, family, "caresses")
	manager._count(noted, family, "repas", "noisette")
	manager._trust_by(noted, family, "coups", -0.7)
	var card: Dictionary = manager.card_of(noted, family)
	check(int(card.caresses) == int(notes_before.get("caresses", 0)) + 1 and int(card.repas.get("noisette", 0)) == int((notes_before.get("repas", {}) as Dictionary).get("noisette", 0)) + 1 and is_equal_approx(float(card.confiance.caresses) - float(given_before.get("caresses", 0.0)), 0.1) and is_equal_approx(float(card.confiance.coups) - float(given_before.get("coups", 0.0)), -0.6) and float(card.trust) == 0.0, "0.0.9.19 (#354): the card counts caresses and meals (and what), and what each changed (a hit: only what was left, -0.6)")
	check(str(card.name) == str(info.young_name if noted.young else info.name) and int(card.kind) == int(info.kind) and ResourceLoader.exists(str(card.portrait)) and str(card.home.kind) in ["nid", "loge", "territoire"] and card.home.at is Vector3 and (card.likes as Array).has("noisette"), "the card: name, family, portrait, likes, where it lives (%s)" % str(card.home.kind))
	# L'écran de la fiche (O + A) : portrait, nom, confiance et ses raisons en images.
	var observer_was: Vector3 = manager.observer
	manager.observer = noted.position + Vector3(2.0, 0.0, 0.0)
	var sheet = AnimalCard.new()
	sheet.setup(manager, noted, family, 1.0)
	w.hud_layer.add_child(sheet)
	var sheet_texts: Array = sheet.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	var reasons: Node = sheet.find_child("Pourquoi", true, false)
	check(sheet_texts.has(str(card.name)) and sheet_texts.has("Confiance") and reasons != null and reasons.get_child_count() >= 4 and sheet_texts.any(func(text: String) -> bool: return text == "-60" or text.ends_with("-60")) and sheet.find_children("*", "TextureRect", true, false).size() >= 4, "the card on screen: name, trust, its reasons in pictures (%d), the hit: -60" % (reasons.get_child_count() if reasons != null else 0))
	# 0.0.9.23 (#372) : entière dans l'écran, même avec un très grand texte (réduite s'il le faut).
	var sheet_inside := true
	for big in [1.0, 3.0]:
		sheet.text_scale = big
		sheet.refresh()
		sheet._place()
		sheet_inside = sheet_inside and Rect2(Vector2.ZERO, sheet.get_viewport_rect().size).encloses(Rect2(sheet.position, sheet.size * sheet.scale))
	check(sheet_inside, "#372: the card always fits on screen (normal and very big text)")
	manager.observer = noted.position + Vector3(40.0, 0.0, 0.0)
	check(not sheet.still_there(), "far from it (more than 30 m): the card closes by itself")
	sheet.queue_free()
	manager.observer = observer_was
	var saved: Dictionary = manager.to_data()
	var note_key: String = Animals.note_key(family, noted.rank)
	check(saved.has("fiches") and int(saved.fiches.version) == 1 and saved.fiches.liste.has(note_key) and int(saved.fiches.liste[note_key].caresses) == int(card.caresses), "saved in animaux.bin (format 3, a « fiches » part, versioned)")
	var kept_notes: Dictionary = manager._saved_notes.duplicate(true)
	manager._saved_notes = {}
	manager.notes_from(saved.fiches, saved.especes)
	var read_back: bool = manager._saved_notes.has(note_key) and int(manager._saved_notes[note_key].repas.noisette) == int(card.repas.noisette)
	manager._saved_notes = {}
	manager.notes_from(null, saved.especes)
	manager.notes_from({"version": 1, "liste": {"x": 3, "ecureuil/0": {}, 4: {}, "dragon/1/2": {"caresses": 9}}}, saved.especes)
	check(read_back and manager._saved_notes.is_empty(), "read back ; an old save without cards, or a broken one: nothing, no error")
	manager._saved_notes = kept_notes
	noted.notes = notes_before
	noted.trust = noted_trust
	# Créatif : le portrait choisi (onglet Animaux), clic droit sur le sol : un écureuil apparaît ; clic gauche : retiré.
	check(ResourceLoader.exists(str(info.portrait)) and w.animal_portrait("ecureuil") != null, "the squirrel has its portrait (made in Blender)")
	var ui = w.inventory_ui
	ui.show_category(ui.ANIMALS_TAB)
	check(ui.tab_buttons[ui.ANIMALS_TAB].tooltip_text == "Animaux" and ui.animal_row.visible and not ui.catalog.visible and ui.animal_buttons.has("ecureuil") and ui.animal_buttons.ecureuil.texture_normal != null and ui.animal_buttons.ecureuil.tooltip_text == "Écureuil", "Créatif: an Animaux tab with the portraits (the name when hovering)")
	# 0.0.9.4 (demande de l'utilisateur) : l'animal va dans la case de la main ; ce qu'elle tenait part dans une case libre.
	var hand_slot: int = w.inventory.selected()
	var nuts_before: Dictionary = w.inventory.held().duplicate(true)
	# 0.0.9.19 (#360, demande de l'utilisateur) : les portraits comme les objets du Créatif : clic gauche, l'animal à la
	# souris (un de plus à chaque clic) ; clic droit, un de plus dans l'inventaire ; l'inventaire reste ouvert.
	ui.animal_buttons.ecureuil.pressed.emit()
	ui.animal_buttons.ecureuil.pressed.emit()
	check(ui.cursor_item.get("objet", "") == "animal_ecureuil" and Inventory.count(ui.cursor_item) == 2 and ui.cursor_catalog and w.inventory.held() == nuts_before, "0.0.9.19 (#360): left click on a portrait: the squirrel at the mouse, one more each click (the hand keeps its hazelnuts)")
	ui._drop_cursor()
	var found_added: Array = []
	ui._on_animal_portrait(MOUSE_BUTTON_RIGHT, "ecureuil")
	for area: String in ["bar", "grid"]:
		for index in range(Inventory.BAR_SIZE if area == "bar" else Inventory.COLUMNS * Inventory.ROWS):
			if w.inventory.item(area, index).get("objet", "") == "animal_ecureuil":
				found_added = [area, index]
	check(ui.cursor_item.is_empty() and not found_added.is_empty(), "0.0.9.19 (#360): right click on a portrait: one squirrel into the inventory")
	w.inventory.remove(found_added[0], found_added[1], true)
	w.choose_animal_brush("ecureuil")
	w._update_animals(DT)
	var nuts_moved := false
	for area: String in ["bar", "grid"]:
		for index in range(Inventory.BAR_SIZE if area == "bar" else Inventory.COLUMNS * Inventory.ROWS):
			if not (area == "bar" and index == hand_slot) and w.inventory.item(area, index) == nuts_before:
				nuts_moved = true
	check(str(nuts_before.get("objet", "")) == "noisette" and w.inventory.held().get("objet", "") == "animal_ecureuil" and Inventory.animal_of(w.inventory.held()) == "ecureuil" and nuts_moved and w.animal_brush == "ecureuil" and not w.inventory_open, "0.0.9.4: an animal chosen (choose_animal_brush): the squirrel goes in the slot of the hand, the hazelnuts it held go to a free slot")
	check(ItemIcons.texture("animal_ecureuil") == w.animal_portrait("ecureuil") and Inventory.item_name(w.inventory.held()) == "Œuf d'écureuil" and not Inventory.CATEGORIES.any(func(tab: Dictionary) -> bool: return tab.objets.has("animal_ecureuil")), "its picture in the slot: the portrait ; its name ; in no other tab")
	var entries_before: int = w.ground.entries.size()
	check(w.ground.drop(w.inventory.held(), w.player.global_position + Vector3.UP, w.player.global_position, w._rest_height) == -1 and w.ground.entries.size() == entries_before, "it never falls on the ground like an item")
	var ground_spot: Vector2 = flat(w.player.global_position) + Vector2(1.5, 0.0)
	var ground_point := Vector3(ground_spot.x, w.terrain.height_at(ground_spot.x, ground_spot.y), ground_spot.y)
	var families_before: int = manager.families.size()
	w.place_animal_brush({"position": ground_point, "normal": Vector3.UP})
	var placed = manager.families[manager.families.size() - 1]
	check(manager.families.size() == families_before + 1 and placed.placed and placed.born and placed.members.size() == 1 and manager.near.has(placed) and placed.members[0].position.distance_to(ground_point) < 0.01, "right click on the ground: a squirrel appears there (a family of one, simulated at once)")
	w.place_animal_brush({"position": ground_point + Vector3(0.0, 0.0, 30.0), "normal": Vector3.UP})
	w.place_animal_brush({"position": ground_point, "normal": Vector3.RIGHT})
	check(manager.families.size() == families_before + 1, "out of reach, or on a wall: nothing")
	w.inventory.select((hand_slot + 1) % 10)
	w._update_animals(DT)
	var brush_gone: bool = w.animal_brush.is_empty()
	w.inventory.select(hand_slot)
	w._update_animals(DT)
	check(brush_gone and w.animal_brush == "ecureuil", "another slot of the bar: no squirrel in hand ; back to its slot: in hand again")
	# 0.0.9.16 (#352, demande de l'utilisateur) : de vrais objets, empilables (1, 2, 3…), 1 kg chacun, utilisés aussi en
	# Survie : chaque animal posé en enlève un ; jeté (J) : il est lâché vivant à côté de nous.
	w.choose_animal_brush("ecureuil")
	check(Inventory.count(w.inventory.held()) == 2 and Inventory.unit_weight(w.inventory.held()) == 1000.0 and not Inventory.one_at_a_time("animal_ecureuil"), "chosen again: two squirrels in the same slot (1 kg each)")
	w.set_game_mode(Inventory.SURVIVAL)
	w.inventory.select(Inventory.HANDS[0])
	w.inventory.put("bar", Inventory.HANDS[0], {})
	w.inventory.put("bar", Inventory.HANDS[0], {"objet": "animal_ecureuil", "pile": [{}]})
	w.inventory.put("bar", Inventory.HANDS[1], {})
	w.inventory.put("bar", Inventory.HANDS[1], {"objet": "animal_ecureuil", "pile": [{}]})
	w._update_animals(DT)
	var survival_families: int = manager.families.size()
	w.place_animal_brush({"position": ground_point, "normal": Vector3.UP})
	check(w.animal_brush == "ecureuil" and manager.families.size() == survival_families + 1 and w.inventory.held().is_empty(), "Survie: a squirrel in hand, right click on the ground: it appears, one less in hand")
	w.inventory.select(Inventory.HANDS[1])
	w._update_animals(DT)
	check(w.throw_held(false) and manager.families.size() == survival_families + 2 and w.inventory.held().is_empty() and w.ground.entries.size() == entries_before, "J: the squirrel is let go, alive (never an item on the ground)")
	for extra in range(2):
		var last_family = manager.families[manager.families.size() - 1]
		manager.remove_animal(last_family.members[0], last_family)
	w.set_game_mode(Inventory.CREATIVE)
	w.inventory.select(hand_slot)
	w.inventory.put("bar", hand_slot, {})
	w.choose_animal_brush("ecureuil")
	w._update_animals(DT)
	var placed_animal = placed.members[0]
	manager.view._choose()
	manager.remove_animal(placed_animal, placed)
	check(not manager.families.has(placed) and not manager.near.has(placed) and placed_animal.slot < 0, "left click on it: it is removed (its family of one with it)")
	# Les autres familles : un membre retiré ne revient pas (enregistré, J).
	var removed_from = null
	for candidate in manager.families:
		if candidate != family and candidate.born and not candidate.placed and candidate.members.size() >= 2:
			removed_from = candidate
			break
	var removed_count: int = removed_from.members.size() - 1
	manager.remove_animal(removed_from.members[removed_from.members.size() - 1], removed_from)
	w.choose_animal_brush("")
	# Un animal posé pour la sauvegarde (J).
	manager.place_animal("ecureuil", ground_point)
	var placed_again = manager.families[manager.families.size() - 1]
	# Réglages (Paramètres → Vidéo) : hors mode développeur, les débuts à 0 et l'apparition par défaut.
	w.developer_mode = false
	w.set_animal_options({"animals_near_min": 2.0, "animals_near": 9.0, "animals_far_min": 3.0, "animals_far": 5.0, "animals_spawn_min": 1.0, "animals_spawn_max": 7.0, "animal_animation": "few"})
	var plain_ok: bool = manager.near_zones == 9 and manager.near_from == 0 and manager.far_extra == 5 and manager.far_from == 0 and manager.spawn_from == Animals.SPAWN_FROM and manager.spawn_to == Animals.SPAWN_TO and manager.view.max_animated == 8 and manager.view.slots.size() == 8
	w.developer_mode = true
	w.set_animal_options({"animals_near_min": 2.0, "animals_near": 9.0, "animals_far_min": 3.0, "animals_far": 5.0, "animals_spawn_min": 1.0, "animals_spawn_max": 7.0, "animal_animation": "many"})
	var developer_ok: bool = manager.near_from == 2 and manager.far_from == 3 and manager.spawn_from == 1 and manager.spawn_to == 7 and manager.view.max_animated == 24 and manager.view.slots.size() == 24
	check(plain_ok and developer_ok, "Vidéo settings reach the animals: near and far ends, animation (Peu 8, Beaucoup 24) ; the starts and the appearance distance only in developer mode")
	jump_to(family.home + Vector2(12.0, 0.0))
	check(family.level == Animals.AWAY and not manager.near.has(family), "closer than the start of the near simulation (2 zones): nothing runs (they would freeze: developer mode only)")
	w.developer_mode = false
	w.set_animal_options({"animal_animation": "balanced"})
	check(manager.near_zones == 12 and manager.far_extra == 10 and manager.near_from == 0 and manager.view.max_animated == 16, "back to the defaults: 12 zones, +10, 16 animated")
	# Distance d'apparition : une famille jamais vue n'apparaît pas sous le nez du joueur ; à l'ouverture ou après un saut,
	# si (personne ne la voit apparaître).
	var spawner := Animals.new()
	spawner.setup(null, w.terrain, SEED, {"ecureuil": 1}, false, false)
	spawner.observer_active = false
	var target = spawner.families[0]
	var far_corner: Vector2 = target.home + (Vector2(300.0, 0.0) if target.home.x < 0.0 else Vector2(-300.0, 0.0))
	spawner.observer = Vector3(far_corner.x, 0.0, far_corner.y)
	spawner.update(DT)
	var opened_far: bool = not target.born
	spawner.observer = Vector3(target.home.x + 10.0, 0.0, target.home.y)
	spawner._last_observer = spawner.observer
	spawner._level_wait = 0.0
	spawner.update(DT)
	var not_under_nose: bool = not target.born and target.level == Animals.AWAY
	spawner.observer = Vector3(target.home.x + 40.0, 0.0, target.home.y)
	spawner._last_observer = spawner.observer
	spawner._level_wait = 0.0
	spawner.update(DT)
	var born_at_distance: bool = target.born
	var other_target = spawner.families[1]
	for candidate in spawner.families:
		if candidate.home.distance_to(target.home) > other_target.home.distance_to(target.home):
			other_target = candidate
	spawner.observer = Vector3(other_target.home.x + 5.0, 0.0, other_target.home.y)
	spawner.update(DT)
	check(opened_far and not_under_nose and born_at_distance and other_target.born, "appearance distance: never under the player's nose (10 m: not yet ; 40 m: there) ; after a jump (orb), anywhere")
	spawner.free()
	# Retour près de la famille pour la sauvegarde.
	await go_to(stand)

	# --- J. Sauvegarde. ---
	await go_to(stand)
	run(1.0)
	var saved_places := []
	for animal in family.members:
		var was_up: bool = animal.state == Species.CLIMB or animal.climb_phase != 0
		# 0.0.9.42 : saisi en plein saut, ou debout sur un caillou, il revient posé au sol (même place) : 1 fois sur 100 environ.
		was_up = was_up or absf(animal.position.y - manager._rest_height(family, flat(animal.position))) > 0.05
		hold(animal)
		saved_places.append([animal.position, animal.heading, animal.size, animal.young, animal.trust, animal.met, animal.seen, animal.fed, was_up])
	check(w.save_now(), "the world is saved")
	var path := FOLDER.path_join(Animals.FILE)
	var size := FileAccess.get_file_as_bytes(path).size() if FileAccess.file_exists(path) else 0
	var touched := 0
	# Pas encore née, mais l'arbre de sa loge ou de son nid déjà choisi, de loin : rien d'autre à garder que cet arbre (« travaux »). Selon la vitesse du PC.
	var only_tree := []
	for other in manager.families:
		if other.touched and not other.placed:
			if other.born or not other.saved.is_empty():
				touched += 1
			else:
				only_tree.append([other.species, other.id, other.work_tree])
	print("MESURE: animaux.bin : %d octets pour %d familles simulées sur %d (%.0f octets par famille)" % [size, touched, manager.families.size(), float(size) / maxf(touched, 1.0)])
	check(size > 0 and size < 8192 and touched > 0 and touched < manager.families.size(), "animaux.bin: only the families already simulated (%d of %d), %d bytes" % [touched, manager.families.size(), size])
	check(not manager.dirty and w.save_now() and FileAccess.get_file_as_bytes(path).size() == size, "nothing moved: nothing written again")
	var data: Dictionary = manager.to_data()
	var saved_families := 0
	for saved_species: String in data.especes:
		saved_families += (data.especes[saved_species].familles as Array).size()
	check(Animals.valid_data(data) and int(data.format) == Animals.FORMAT and int(data.especes.ecureuil.apparition) == 1 and saved_families == touched and is_equal_approx(float(data.temps), manager.clock), "numbered format, appearance version and the animals' life time kept with the families")
	check(only_tree.all(func(each: Array) -> bool: return (data.travaux as Array).any(func(work: Array) -> bool: return work.slice(0, 3) == each)), "a family not born yet, its tree already chosen: the tree is saved (%d)" % only_tree.size())
	check((data.posees as Array).size() == 1 and str(data.posees[0].espece) == "ecureuil", "0.0.9.3: the squirrel placed in Créatif is saved apart")
	var player_file: Variant = JSON.parse_string(FileAccess.get_file_as_string(FOLDER.path_join(Store.PLAYER_FILE)))
	check(player_file is Dictionary and player_file.get("animaux") is Dictionary and int(player_file.animaux.ecureuil.nourris) == 3 and player_file.animaux.ecureuil.has("caresses") and player_file.animaux.ecureuil.has("touches"), "joueur.json: the meetings with the animals, by species")
	var family_id: int = family.id
	var removed_id: int = removed_from.id
	var placed_home: Vector2 = placed_again.home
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
	# 0.0.9.5 : écureuils de la version 1 (ce test a été fait pour eux) ; renards et sphères : combat_test.gd.
	w.animal_versions = {"ecureuil": 1}
	w.load_distance = 4
	root.add_child(w)
	manager = w.animals
	var reopened = manager.by_species.ecureuil[family_id]
	var kept := 0
	for other in manager.families:
		if not other.saved.is_empty() and not other.placed:
			kept += 1
	check(manager.families.size() == total_families and kept == touched and not reopened.born and reopened.touched, "world opened again: the saved families are read (%d), the others come from the seed" % kept)
	var placed_back = manager.families[manager.families.size() - 1]
	check(placed_back.placed and placed_back.home == placed_home and manager.placed_count() == 1, "0.0.9.3: the placed squirrel is back")
	var removed_back = manager.by_species.ecureuil[removed_id]
	manager._born(removed_back)
	check(removed_back.members.size() == removed_count, "0.0.9.3: an animal removed in Créatif does not come back (%d left)" % removed_back.members.size())
	check(int(manager.meetings.get("ecureuil", {}).get("nourris", 0)) == 3, "0.0.9.3: the meetings are read back with the player")
	check(left_id >= 0 and is_equal_approx(manager.clock, saved_clock) and absf(manager.by_species.ecureuil[left_id].left_at - left_time) <= 0.51 and absf(reopened.left_at - saved_clock) <= 0.51, "the animals' life time goes on from one game to the next ; each family keeps the moment it was left (to catch up later)")
	manager._born(reopened)
	var same_places: bool = reopened.members.size() == saved_places.size()
	var worst_place := 0.0
	for index in range(mini(reopened.members.size(), saved_places.size())):
		var animal = reopened.members[index]
		var place: Array = saved_places[index]
		worst_place = maxf(worst_place, flat(animal.position).distance_to(flat(place[0])))
		# 0.0.9.19 (#351) : un écureuil gardé en train de grimper revient au pied de son arbre (même place, au sol).
		same_places = same_places and flat(animal.position).distance_to(flat(place[0])) <= 0.011 and (absf(animal.position.y - place[0].y) <= 0.05 or place[8]) and absf(angle_difference(animal.heading, place[1])) <= 0.03 and absf(animal.size - place[2]) <= 0.006 and animal.young == place[3]
	check(same_places, "every animal is back at its place, to the centimetre (%.1f cm at most), same heading and size" % (worst_place * 100.0))
	var same_character: bool = reopened.members.size() == saved_places.size()
	for index in range(mini(reopened.members.size(), saved_places.size())):
		var animal = reopened.members[index]
		var place: Array = saved_places[index]
		same_character = same_character and absf(animal.trust - float(place[4])) <= 0.003 and animal.met == place[5] and animal.seen == place[6] and animal.fed == place[7]
	check(same_character and reopened.members[0].fed, "0.0.9.3 (format 2): each one keeps its trust, met, seen and fed")
	await frames(3)
	w.player.set_physics_process(false)
	run(1.0)
	# 0.0.9.58 : la taille compressée varie d'elle-même de −7 à +8 octets (animaux qui bougent) ; une famille perdue : environ 40.
	check(w.save_now() and FileAccess.get_file_as_bytes(path).size() >= size - 24, "saved again: the families not met this time are kept in the file")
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
	check(strict.families.all(func(other) -> bool: return other.saved.is_empty() or other.placed) and later.families.all(func(other) -> bool: return other.saved.is_empty()) and plain.families.any(func(other) -> bool: return not other.saved.is_empty()), "families saved under another appearance version or a newer format are not read")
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
	# 0.0.9.5 : écureuils de la version 1 (ce test a été fait pour eux) ; renards et sphères : combat_test.gd.
	w.animal_versions = {"ecureuil": 1}
	w.load_distance = 4
	root.add_child(w)
	var set_aside := false
	for file_name in DirAccess.get_files_at(FOLDER):
		set_aside = set_aside or file_name.begins_with(Animals.FILE + ".illisible-")
	check(w.animals != null and w.animals.families.size() == total_families - 1 and w.animals.families.all(func(other) -> bool: return other.saved.is_empty()) and set_aside and not FileAccess.file_exists(path), "unreadable file: set aside, never overwritten ; the world opens with the animals of the seed")
	root.remove_child(w)
	w.free()
	Store.delete_folder(FOLDER)
	print("RESULT: %d animal checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
