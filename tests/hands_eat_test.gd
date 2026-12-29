extends SceneTree
# 0.0.8.3 (demandes de l'utilisateur) : mains : objets comptés en nombre (pas en litres) : 2 pommes par main, 3 pour les
# deux mains ; 5 noisettes par main, 10 à deux mains ; poches : 15 noisettes au plus par poche. Manger : noisette 1 s,
# pomme 1,5 s (0.1.2.5) ; en restant appuyé, on mange le suivant ; « Manger » au bout de la ligne du clic droit (Alt + B) : il mange
# seulement, ne pose jamais. Barre en jeu : plus de nom sous les cases ; le nom s'affiche au-dessus quand on prend en main.
const Essais = preload("res://tools/essais.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const Health = preload("res://scripts/player/health.gd")
const BrushMenu = preload("res://scripts/items/brush_menu.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	Essais.du_test("hands_eat")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

static func apples(amount: int, size: int = 3) -> Dictionary:
	var value := {"objet": "pomme", "pile": []}
	for i in range(amount):
		value.pile.append({"taille": size, "couleur": 1})
	return value

static func nuts(amount: int) -> Dictionary:
	var value := {"objet": "noisette", "pile": []}
	for i in range(amount):
		value.pile.append({})
	return value

# 0.0.8.65 : une noisette avec sa coque fait perdre de la vie : on mange des noisettes décortiquées (+4).
static func shelled(amount: int) -> Dictionary:
	var value := nuts(amount)
	value.objet = "noisette_decortiquee"
	return value

static func survival() -> Inventory:
	var made := Inventory.new()
	made.mode = Inventory.SURVIVAL
	made.set_mode(Inventory.SURVIVAL)
	return made

func _run() -> void:
	# Mains : nombre, pas litres (grosses pommes : 1,15 L chacune).
	var inv := survival()
	inv.put("bar", 0, apples(2))
	check(Inventory.count(inv.item("bar", 0)) == 2 and not Inventory.needs_both_hands(inv.item("bar", 0)), "2 big apples in one hand (volume no longer blocks)")
	inv.put("bar", 1, apples(2))
	check(Inventory.count(inv.item("bar", 1)) == 1, "the other hand: only 1 more apple (3 for both hands)")
	inv = survival()
	inv.put("bar", 0, apples(4))
	check(Inventory.count(inv.item("bar", 0)) == 3 and inv.two_handed() == 0, "one pile with both hands: 3 apples at most")
	inv = survival()
	inv.put("bar", 0, nuts(8))
	check(Inventory.count(inv.item("bar", 0)) == 8 and inv.two_handed() == 0, "8 hazelnuts: held with both hands (5 per hand)")
	inv = survival()
	inv.put("bar", 0, nuts(5))
	inv.put("bar", 1, nuts(8))
	check(Inventory.count(inv.item("bar", 0)) == 5 and Inventory.count(inv.item("bar", 1)) == 5, "5 hazelnuts in each hand")
	inv.put("bar", 2, nuts(20))
	check(Inventory.count(inv.item("bar", 2)) == 15 and inv.last_refusal == "nombre", "a pocket: 15 hazelnuts at most")
	# Correction 0.0.8.3 : une noisette cueillie (dessinée grosse dans l'arbre) compte comme une vraie, environ 4 ml.
	var big := {"objet": "noisette", "pile": []}
	for i in range(15):
		big.pile.append({"diametre": 0.06})
	inv = survival()
	inv.put("bar", 3, Inventory.single({"objet": "orbe_retour"}))
	inv.put("bar", 2, big)
	check(Inventory.count(inv.item("bar", 2)) == 15 and absf(Inventory.instance_volume("noisette", {"diametre": 0.06}) - 0.0042) < 0.0005, "15 picked hazelnuts fit in a pocket next to the orb (about 4 ml each)")
	check(Inventory.count_rule({"objet": "noisette"}) == "5 noisettes au plus dans une main, 10 à deux mains, 15 par poche.", "refusal message: " + Inventory.count_rule({"objet": "noisette"}))
	check(Inventory.HAND_COUNTS.caillou == 4 and Inventory.both_hands_count("caillou") == 8, "pebbles unchanged: 4 per hand, 8 with both")
	# Manger : durées.
	check(Health.eat_seconds({"objet": "noisette"}) == 1.0 and Health.eat_seconds({"objet": "pomme"}) == 1.5, "hazelnut 1 s, apple 1.5 s")
	check(BrushMenu.RIGHT[3][0] == "Manger" and BrushMenu.RIGHT.size() == 4, "Alt + B: Manger at the end of the right-click choices")
	# En partie.
	root.size = Vector2i(1280, 720)
	var fixture := "res://.godot/essais/tests/hands_eat/hands-eat.json"
	var settings := Settings.new(fixture)
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = settings
	app.catalog = Catalog.new(fixture + ".worlds")
	var made: Dictionary = app.catalog.create_world("Manger", "77")
	app.catalog.set_game_mode(made.id, Catalog.GAME_SURVIVAL)
	root.add_child(app)
	current_scene = app
	await process_frame
	app.open_world(made.id)
	for i in range(5):
		await process_frame
	var world: Node3D = app.active_world
	# Barre : plus de nom sous les cases, seulement le poids.
	var slot: Control = world.inventory_ui.hud_slots[2]
	check(not slot.show_title and slot.title == "" and not slot.note.is_empty(), "hot bar: no name under the slot, only the weight")
	# Le nom en main : une seule fois, dans le message du bas (0.0.8.4 : plus d'étiquette en double au-dessus).
	world.inventory.put("bar", 1, shelled(5))
	world.select_slot(1)
	check(world.notice.begins_with("Noisette") and world.find_child("HeldName", true, false) == null, "name of the item taken in hand shown once, at the bottom (%s)" % world.notice)
	# Manger en continu, noisette rapide.
	world.health.value = 50
	check(world.eat_press(), "right click held: eating starts")
	for i in range(34):
		world.step_eat(0.1, true)
	check(world.health.value == 62 and Inventory.count(world.inventory.held()) == 2, "held 3.4 s: 3 shelled hazelnuts eaten one after the other (%d)" % world.health.value)
	world.eat_release({})
	check(Inventory.count(world.inventory.held()) == 2, "release after eating: nothing put down")
	# Clic droit « Manger » : jamais de pose, mange même d'un clic maintenu.
	world.player.brush = world.EAT_BRUSH
	check(world.hold_use() == "manger" and world.eat_press(), "Manger brush: right click eats")
	world.step_eat(0.1, true)
	world.eat_release({})
	check(Inventory.count(world.inventory.held()) == 2 and not world.place_target({}, -1), "Manger brush: a short click puts nothing down")
	world.inventory.put("bar", 1, {})
	check(world.eat_press() and world.eat_time < 0.0, "Manger brush with nothing to eat: nothing happens")
	world.player.brush = 0
	# 0.0.8.7 (#243) : un fruit en main, hors du mode « Manger » : viser une surface pose (à répétition en maintenant),
	# viser le vide mange.
	world.inventory.put("bar", 1, nuts(3))
	world.inventory.select(1)
	for i in range(30):
		await process_frame
	var pitch: float = world.player.camera.rotation.x
	world.player.camera.rotation.x = -1.3
	var surface: bool = world.aiming_surface()
	check(surface and world.hold_use() == "", "aiming at the ground: right click puts the fruit down (no eating)")
	world.player.brush = world.EAT_BRUSH
	check(world.hold_use() == "manger", "Manger mode: always eats, even aiming at the ground")
	world.player.brush = 0
	world.player.camera.rotation.x = 1.3
	check(not world.aiming_surface() and world.hold_use() == "manger", "aiming at the sky: right click eats")
	world.player.camera.rotation.x = pitch
	check(Inventory.POCKETS_LIMIT == 1000.0 and Inventory.PEBBLE_WEIGHTS == [125.0, 300.0, 625.0, 1000.0, 1750.0, 2750.0, 5000.0], "0.0.8.7: pockets 1 kg, pebbles 2.5 times heavier")
	var StoneHeads = load("res://scripts/items/stone_heads.gd")
	check(is_equal_approx(StoneHeads.scale_for("hache", 4) * 1.3, 0.18) and is_equal_approx(StoneHeads.scale_for("pioche", 5) * 1.8, 0.26), "#245: axe heads 15 to 22 cm, pickaxe heads 18 to 26 cm long")
	# Correction 0.0.8.3 : on mange aussi en Aplanir et en Lisser.
	world.inventory.put("bar", 1, shelled(3))
	world.health.value = 50
	for brush in [1, 2]:
		world.player.brush = brush
		check(world.hold_use() == "manger" and world.eat_press(), "right click mode %s: a fruit is still eaten" % world.BRUSH_NAMES[brush])
		for i in range(12):
			world.step_eat(0.1, true)
		world.eat_release({})
	check(world.health.value == 58, "one shelled hazelnut eaten in each mode (%d)" % world.health.value)
	app.return_to_worlds()
	root.remove_child(app)
	app.queue_free()
	await process_frame
	for menu in Settings.FILES:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(settings.file_path(menu)))
	print("RESULT: %d hands and eating checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
