extends SceneTree
# 0.0.9.12 (#333, décisions de l'utilisateur du 12.12) : difficulté du monde : Céleste, Paix, Facile, Moyen, Difficile.
# - Réglage du monde : Moyen par défaut (mondes d'avant compris), choisi à la création, modifiable dans Paramètres → Monde,
#   gardé dans la liste des mondes et monde.json (« difficulte »).
# - Facile / Moyen / Difficile : tous les dégâts reçus ×0,5 / ×1 / ×1,5 ; mordeurs en même temps 2 / 3 / 4 ; éclair de
#   Brioche céleste 50 puis la mort / 70 puis la mort / la mort tout de suite.
# - Paix : personne n'attaque (rats qui voient le joueur : rien ; un neutre frappé ne se fâche pas) ; on peut attaquer.
# - Céleste : comme Paix ; un coup sur un céleste devient une caresse (pas de tape comptée) ; les célestes acceptent
#   toujours (ni fuite, ni refus) ; cadeau de Brioche toujours possible (toutes les 12 heures réelles).
# - Créatif : aucun dégât, quelle que soit la difficulté.
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const Species = preload("res://scripts/animals/animal_species.gd")
const Animals = preload("res://scripts/animals/animals.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Store = preload("res://scripts/world/world_store.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const Health = preload("res://scripts/player/health.gd")
const WorldScene = preload("res://scenes/world.tscn")
const FOLDER := "res://.godot/essais/tests/difficulte/difficulte-test-monde"
const CATALOG_PATH := "res://.godot/essais/tests/difficulte/difficulte-test-mondes.json"
# Graine des tests des animaux : rats démons, renards, écureuils.
const SEED := 1864659616
const DT := 1.0 / 30.0
var checks := 0
var failures := 0
var w: Node3D

func _initialize() -> void:
	Essais.du_test("difficulte")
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

func lost_for(level: String, points: int) -> int:
	w.set_world_difficulty(level)
	w.health.value = Health.MAX
	return w.hurt(points, "essai")

func _run() -> void:
	# --- A. Réglage du monde. ---
	var spec: Dictionary = Catalog.TIME_OPTIONS.difficulty
	check(spec.default == "moyen" and spec.options.keys() == ["celeste", "paix", "facile", "moyen", "difficile"], "five levels: Céleste, Paix, Facile, Moyen, Difficile ; Moyen by default")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CATALOG_PATH))
	Store.delete_folder(CATALOG_PATH.get_basename() + "-mondes")
	var catalog := Catalog.new(CATALOG_PATH)
	var made: Dictionary = catalog.create_world("Difficulté essai", "4242")
	var base_path: String = catalog.world_folder(made.id).path_join(Store.BASE_FILE)
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base_path))
	check(made.get("difficulty", "moyen") == "moyen" and base.get("difficulte") == "moyen", "a new world is Moyen (list of worlds and monde.json)")
	check(catalog.set_time_option(made.id, "difficulty", "difficile") and Catalog.new(CATALOG_PATH).find_world(made.id).difficulty == "difficile" and JSON.parse_string(FileAccess.get_file_as_string(base_path)).get("difficulte") == "difficile" and not catalog.set_time_option(made.id, "difficulty", "extreme"), "it is saved with the world")
	# Création du monde et Paramètres → Monde.
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = load("res://scripts/menus/user_settings.gd").new("res://.godot/essais/tests/difficulte/difficulte-test-reglages.json")
	app.catalog = catalog
	root.add_child(app)
	await process_frame
	app.show_page("create")
	check(app.create_difficulty == "moyen" and app.create_difficulty_buttons.moyen.button_pressed and app.create_difficulty_buttons.size() == 5 and app.create_difficulty_buttons.celeste.is_visible_in_tree(), "world creation offers the difficulty, on Moyen")
	app.create_difficulty_buttons.paix.pressed.emit()
	var chose: bool = app.create_difficulty == "paix"
	app.show_page("worlds")
	app.show_page("create")
	check(chose and app.create_difficulty == "moyen", "Paix can be chosen ; the next creation starts on Moyen again")
	app.current_world_id = made.id
	app.set_world_time_option("difficulty", "facile")
	check(app.time_buttons.has("difficulty") and app.time_buttons.difficulty.facile.button_pressed and catalog.find_world(made.id).difficulty == "facile" and app.settings_message.text.contains("Difficulté"), "Paramètres → Monde changes it for this world")
	root.remove_child(app)
	app.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CATALOG_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("res://.godot/essais/tests/difficulte/difficulte-test-reglages.json"))
	Store.delete_folder(CATALOG_PATH.get_basename() + "-mondes")

	# --- B. Dans le monde. ---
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
	w.set_game_mode(Inventory.SURVIVAL)
	check(w.difficulty == "moyen", "a world opens on Moyen (worlds from before too)")
	check(lost_for("facile", 10) == 5 and lost_for("moyen", 10) == 10 and lost_for("difficile", 10) == 15 and lost_for("facile", 1) == 1, "all damage taken: ×0.5, ×1, ×1.5 (at least 1)")
	# 0.0.9.60 (choix de l'utilisateur) : Paix ×0,5 ; Céleste : aucun dégât (chute, orties, feu, arbre).
	check(lost_for("paix", 10) == 5 and lost_for("celeste", 10) == 0 and lost_for("celeste", 1) == 0 and lost_for("celeste", Health.MAX * 2) == 0 and not w.death_open, "Paix: ×0.5 ; Céleste: no damage at all")
	w.set_world_difficulty("facile")
	var biters := [w.animals.max_biters]
	w.set_world_difficulty("moyen")
	biters.append(w.animals.max_biters)
	w.set_world_difficulty("difficile")
	biters.append(w.animals.max_biters)
	check(biters == [2, 3, 4], "animals biting at the same time: 2, 3, 4")
	# L'éclair de Brioche céleste.
	var bolts := {}
	for level: String in ["facile", "moyen", "difficile", "paix"]:
		w.set_world_difficulty(level)
		w.health.value = Health.MAX
		w.celeste_bolts = 0
		w.celeste_bolt_at = -100000.0
		w._on_celeste_struck()
		bolts[level] = Health.MAX - w.health.value
		if w.death_open:
			w.death_open = false
	check(bolts.facile == 50 and bolts.moyen == 70 and bolts.difficile >= Health.MAX and bolts.paix == 0, "Brioche céleste's bolt: 50, 70, fatal ; Paix: it falls beside you (%s)" % str(bolts))
	w.set_world_difficulty("facile")
	w.health.value = Health.MAX
	w._on_celeste_struck()
	check(w.health.value <= 0 or w.death_open, "the second bolt of the day is fatal")
	w.death_open = false
	w.health.value = Health.MAX
	# Paix : les rats qui voient le joueur ne l'attaquent pas.
	var manager = w.animals
	var hits := [0]
	manager.attacked.connect(func(_a, _f, _d, _p): hits[0] += 1)
	w.set_world_difficulty("paix")
	var rats = family_of("rat_demon")
	jump_to(rats.home + Vector2(30.0, 0.0))
	run(0.3)
	jump_to(rats.home + Vector2(4.0, 0.0))
	run(0.2)
	for rat in rats.members:
		rat.state = Species.WATCH
		rat.time_left = 0.0
		rat.think = 0.0
		rat.angry = 0.0
		rat.position = Vector3(rats.home.x, w.terrain.height_at(rats.home.x, rats.home.y), rats.home.y)
	var from: Vector3 = w.player.global_position
	var angry := 0
	for step in range(300):
		manager._read_observer()
		w.player.global_position = from
		manager.update(DT)
	for rat in rats.members:
		angry += 1 if rat.angry > 0.0 else 0
	check(hits[0] == 0 and angry == 0 and manager._biters.is_empty(), "Paix: the demon rats see the player and leave him alone")
	# On peut toujours attaquer ; il ne se fâche pas.
	var target = rats.members[0]
	var health_before: float = target.health
	var struck: String = w.hit_animal(target, rats, 5, w.player.global_position)
	check(struck == "touche" and target.health < health_before and target.angry == 0.0, "Paix: we can still attack ; it does not fight back")
	# Les mêmes rats en Moyen : ils attaquent.
	w.set_world_difficulty("moyen")
	for rat in rats.members:
		rat.angry = 0.0
		rat.think = 0.0
	for step in range(300):
		manager._read_observer()
		w.player.global_position = from
		manager.update(DT)
	check(hits[0] > 0, "Moyen: the same rats bite")
	# Céleste : un coup sur un céleste devient une caresse.
	w.set_world_difficulty("celeste")
	var squirrels = family_of("ecureuil")
	jump_to(squirrels.home + Vector2(3.0, 0.0))
	run(0.5)
	var squirrel = squirrels.members[0]
	squirrel.trust = 0.0
	squirrel.grudge = 0.0
	squirrel.state = Species.REST
	squirrel.airborne = false
	squirrel.leaping = false
	var taps_before: int = w.celeste_taps
	var result: String = w.hit_animal(squirrel, squirrels, 5, w.player.global_position)
	check(result == "caresse" and squirrel.state == Species.CARESS and w.celeste_taps == taps_before, "Céleste: a blow on a celestial becomes a caress (no tap counted)")
	check(manager.accepts(squirrel, squirrels) and manager.trusts_always(squirrels) and not manager.trusts_always(family_of("renard")), "Céleste: celestials always accept the player (even with no trust)")
	check(w.gift_ready(0.0) == (absf(Time.get_unix_time_from_system() - w.gift_at) >= w.GIFT_EVERY), "Céleste: Brioche's gift is always possible (every 12 real hours)")
	check(manager.peaceful and not manager.observer_vulnerable, "Céleste: nobody attacks either")
	w.set_world_difficulty("moyen")
	check(not manager.peaceful and not manager.celestial_mode and not manager.accepts(squirrel, squirrels), "back on Moyen: as before")
	# Créatif : aucun dégât.
	w.set_game_mode(Inventory.CREATIVE)
	check(lost_for("difficile", 10) == 0, "Créatif: no damage, whatever the difficulty")
	root.remove_child(w)
	w.free()
	Store.delete_folder(FOLDER)
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
