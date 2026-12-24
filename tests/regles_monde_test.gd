extends SceneTree
# 0.1.2.4 (#199) : panneau de commandes, « Attributs du monde » › « Règles du monde » › « Dangers » : un facteur par cause de dégâts et le
# pouvoir « Invincible » (rules_world.gd, hurt dans world_survival.gd). Figer l'heure : tests/temps_regle_test.gd.
const Settings = preload("res://scripts/menus/user_settings.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Rules = preload("res://scripts/world/rules.gd")
const Health = preload("res://scripts/player/health.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const Species = preload("res://scripts/animals/animal_species.gd")
const Essais = preload("res://tools/essais.gd")
const FACTORS := ["chute", "arbre", "ortie", "feu", "mains", "animaux"]
var checks := 0
var failures := 0
var app: Control
var world: Node3D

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

# Réglages éveillés en Survie : le mode développeur.
func rules(values: Dictionary) -> void:
	Rules.enter(values, true)
	world._hurt_ahead.clear()
	calm()

func calm() -> void:
	world.health.reset()
	world.hurt_time = 0.0
	world.hurt_power = 0.0
	world.last_hurt_cause = ""
	world.notice_time = 0.0

func lost(points: int, cause: String, exact := false) -> int:
	world.health.reset()
	return world.hurt(points, cause, Vector3.ZERO, exact)

# Aucune trace d'un dégât : vie, voile rouge, cause ; et pas de recul.
func untouched(points: int, cause: String, exact := false) -> bool:
	calm()
	var speed: Vector3 = world.player.velocity
	var at: Vector3 = world.player.global_position
	var none: bool = world.hurt(points, cause, Vector3(1, 0, 0), exact) == 0
	return none and world.health.value == 100 and world.hurt_time == 0.0 and world.last_hurt_cause == "" and world.player.velocity == speed and world.player.global_position == at and not world.death_open

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var folder := Essais.dossier("regles-monde-test")
	app = load("res://scenes/main.tscn").instantiate()
	app.settings = Settings.new(folder.path_join("essai.json"))
	app.catalog = Catalog.new(folder.path_join("mondes.json"))
	root.add_child(app)
	current_scene = app
	await process_frame
	var made: Dictionary = app.catalog.create_world("Dangers", "73")
	app.open_world(made.id)
	world = app.active_world
	await frames(10)
	paused = true
	world.set_game_mode(Inventory.SURVIVAL)
	world.developer_mode = true
	_factors()
	_small()
	_invincible()
	_hits()
	_asleep()
	paused = false
	await _page()
	app.return_to_worlds()
	root.remove_child(app)
	app.queue_free()
	await frames(2)
	Rules.leave()
	Essais.effacer("regles-monde-test")
	print("RESULT: %d world rules checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func cause_of(danger: String) -> String:
	return "rat_demon" if danger == "animaux" else danger

func _factors() -> void:
	rules({})
	var origin := true
	for danger: String in FACTORS:
		origin = origin and lost(20, cause_of(danger)) == 20
	check(origin, "nothing set: the game's own damage")
	for danger: String in FACTORS:
		var key := "degats/" + danger
		rules({key: 3.0})
		var good := lost(20, cause_of(danger)) == 60 and lost(20, "essai") == 20
		for other: String in FACTORS:
			good = good and (other == danger or lost(20, cause_of(other)) == 20)
		rules({key: 0.5})
		good = good and lost(20, cause_of(danger)) == 10
		rules({key: 0.0})
		check(good and untouched(20, cause_of(danger)), "%s: × 3, × 0,5, × 0 (no trace at all), the others do not change" % danger)
	rules({"degats/animaux": 0.0})
	check(Species.SPECIES.keys().all(func(species: String) -> bool: return lost(5, species) == 0), "animals: every species")
	rules({"degats/chute": 2.0})
	calm()
	world.fall_ignored = false
	world._on_landed(6.0, 0.0)
	var twice: int = 100 - world.health.value
	rules({})
	world.fall_ignored = false
	world._on_landed(6.0, 0.0)
	check(twice > 0 and twice == 2 * (100 - world.health.value), "a real fall: twice as much (%d)" % twice)
	# Avec la difficulté.
	rules({"degats/feu": 2.0})
	world.set_world_difficulty("facile")
	var easy := lost(20, "feu")
	world.set_world_difficulty("difficile")
	var hard := lost(20, "feu")
	world.set_world_difficulty("celeste")
	check(easy == 20 and hard == 60 and lost(20, "feu") == 0, "with the difficulty: Facile × 2 = 20, Difficile × 2 = 60, Céleste none")
	world.set_world_difficulty("moyen")
	rules({"degats/animaux": 0.0, "degats/chute": 0.0})
	check(lost(30, "brioche_celeste", true) == 30 and lost(30, "chute", true) == 30, "an exact damage (lightning): no factor")

# Un petit dégât : jamais gratuit par arrondi, et le facteur compte vraiment à la longue.
func _small() -> void:
	for share: float in [0.25, 0.5, 0.75, 1.25, 1.5]:
		rules({"degats/ortie": share})
		var first := lost(1, "ortie")
		var total := first
		for turn in range(99):
			total += lost(1, "ortie")
		check(first >= 1 and total == roundi(100 * share), "nettles × %s: the first one hurts (%d), 100 of them: %d points" % [share, first, total])

func _invincible() -> void:
	rules({"pouvoirs/invincible": 1.0, "degats/feu": 3.0})
	var none := true
	for danger: String in FACTORS:
		none = none and untouched(500, cause_of(danger))
	check(none and untouched(500, "") and untouched(100000, "chute", true), "invincible: nothing, whatever the cause")
	calm()
	world.celeste_bolts = 1
	world.celeste_bolt_at = world.game_minutes()
	world._on_celeste_struck()
	check(world.health.value == 100 and not world.death_open and world.hurt_time == 0.0 and world.celeste_bolts == 2, "invincible: the lightning too")
	check(_eat_nut() == 0 and world.health.value == 100, "invincible: a hazelnut with its shell too")
	rules({})
	check(_eat_nut() == -2 and world.health.value == 98, "not invincible: the shell takes 2 points")

# 0.1.2.4 (demande de l'utilisateur) : les dégâts par coup de chaque animal, puis des autres dangers.
func _hits() -> void:
	rules({})
	var good := true
	for species: String in Species.SPECIES:
		var row: Dictionary = Rules.row_of("points/" + species)
		var gentle: bool = Species.SPECIES[species].kind == Species.CELESTIAL
		good = good and not row.is_empty() and (row.origin == 0.0 and row.high == 0.0 if gentle else row.origin > 0.0)
	check(good, "every animal has its line; the celestial ones: 0, nothing to set")
	check(world.animal_points("renard", 2) == 2 and world.animal_points("rat_demon", 1) == 1, "nothing set: the game's own hits")
	rules({"points/renard": 9.0, "points/rat_demon": 10.0, "points/piranha": 0.0})
	check(world.animal_points("renard", 2) == 9 and world.animal_points("rat_demon", 1) == 5 and world.animal_points("rat_demon", 2) == 10 and world.animal_points("piranha", 2) == 0 and world.animal_points("sphere", 6) == 6, "fox 9; rat 5 to 10; piranha none; the sphere unchanged")
	calm()
	world._on_animal_attacked({"position": Vector3.ZERO}, {"species": "renard", "info": Species.SPECIES.renard}, 2, Vector3.ZERO)
	check(world.health.value == 91, "a real bite of the fox: 9")
	rules({"points/chute_hauteur": 5.0, "points/chute_metre": 10.0})
	world.fall_ignored = false
	world._on_landed(7.0, 0.0)
	var soft: int = 100 - world.health.value
	check(soft == 20 or soft == roundi(20.0 * Health.SAND_FACTOR), "a fall of 7 m, safe up to 5, 10 a metre: %d" % soft)
	rules({"points/feu_camp": 8.0, "points/ortie_marcher": 4.0})
	check(Rules.points("points/feu_camp", world.FIRE_BURN) == 8 and Rules.points("points/torche", world.TORCH_BURN) == 1, "fire 8, torch unchanged")
	rules({"degats/animaux": 0.5})
	check(lost(world.animal_points("sphere", 6), "sphere") == 3, "with the factor of all the animals")
	rules({})

func _eat_nut() -> int:
	calm()
	var index: int = world.inventory.selected()
	world.inventory.put("bar", index, Inventory.single({"objet": "noisette"}))
	check(world.inventory.held().get("objet", "") == "noisette", "a hazelnut in hand")
	return world.eat_held()

func _asleep() -> void:
	rules({"pouvoirs/invincible": 1.0, "degats/feu": 0.0})
	world.creative_used = false
	world.developer_mode = false
	check(lost(20, "feu") == 20 and Rules.stored.size() == 2, "Survie without developer mode: asleep, not lost")
	world.developer_mode = true
	check(untouched(20, "feu"), "developer mode: awake")
	world.creative_used = true
	world.developer_mode = false
	check(untouched(20, "feu"), "Survie, a world that has been in Créatif once: awake too")
	world.developer_mode = true
	rules({})

func _page() -> void:
	app.open_commands()
	var panel: Control = app.commands_panel
	check(panel.open_folder("monde/regles") and panel.tiles.keys() == ["monde/regles/dangers"] and panel.folders["monde/regles"].name == "Règles du monde", "Attributs du monde › Règles du monde › Dangers")
	check(panel.open_folder("monde/regles/dangers") and panel.tiles.size() == 7, "Dangers: a sub-folder each")
	check(panel.open_folder("monde/regles/dangers", true), "its arrow: all of them")
	var page: Control = panel.rules_page
	check(page.rows.size() > 20 and page.rows[0].key == "pouvoirs/invincible" and page.rows[0].has("switch"), "Invincible first, then every danger")
	check(page.rows.filter(func(row: Dictionary) -> bool: return row.key.begins_with("degats/")).all(func(row: Dictionary) -> bool: return row.low == 0.0 and row.high == 3.0 and row.origin == 1.0 and row.step == 0.01), "from 0 to 300 %, by 1 or 10 %, 100 % at first")
	page.fields["pouvoirs/invincible"].button_pressed = true
	check(world.invincible() and lost(20, "feu") == 0, "the switch: at once")
	page.resets["pouvoirs/invincible"].pressed.emit()
	page.fields["degats/feu"].text = "85"
	page._commit(page.rows.filter(func(row: Dictionary) -> bool: return row.key == "degats/feu")[0])
	page.steps["degats/feu"][0].pressed.emit()
	check(not world.invincible() and page.fields["degats/feu"].text == "75 %" and lost(20, "feu") == 15, "−10 %: 75 % at once")
	panel.open_folder("monde/temps/journees")
	page = panel.rules_page
	page.fields["temps/figee"].button_pressed = true
	check(world.hour_frozen() and Rules.stored.get("temps/figee") == 1.0, "Journées: « Figer l'heure »")
	panel.open_folder("monde/temps/heure")
	check(panel.sources.monde.time_page.frozen_note.visible, "Heure et jour says it, even in pause")
	app.leave_commands()
