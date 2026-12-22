extends SceneTree
# 0.0.8.66 (demandes de l'utilisateur) : rééquilibrage (sac en filet : 4 cordelettes, 36 fibres ; 2 à 4 fibres par plante ;
# actions plus courtes) ; l'inventaire dit pourquoi un objet ne va pas dans une case (partie refusée, case pas
# disponible, plus de place : posé au sol).
const Inventory = preload("res://scripts/items/inventory.gd")
const Rules = preload("res://scripts/items/crafting_rules.gd")
const Fibers = preload("res://scripts/items/fibers.gd")
const Fire = preload("res://scripts/items/fire.gd")
var checks := 0
var failures := 0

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

func _run() -> void:
	check(Rules.NET_CORDS == 3 and (Rules.NET_CORDS + 1) * 3 * Rules.BRAID_FIBERS == 36, "net bag: 3 cords for the mesh + 1 for the strap = 36 fibres")
	check(Fibers.FIBERS_MIN == 2 and Fibers.FIBERS_MAX == 4, "a plant gives 2 to 4 fibres")
	check(Rules.ROW_SECONDS < 0.8 and Rules.BRAID_SECONDS == 2.0 and Rules.SPLIT_SECONDS == 3.0 and Rules.BARK_SECONDS == 2.0 and Rules.RELINK_SECONDS == 3.0 and Fibers.HARVEST_SECONDS == 2.0 and Fire.FIRE_LIGHT_SECONDS == 3.5, "shorter actions: knot rows, braid, split, bark, relink, harvest, light the fire")
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await frames(10)
	world.player.set_physics_process(false)
	world.set_game_mode(Inventory.SURVIVAL)
	var inv: RefCounted = world.inventory
	for index in Inventory.HANDS + Inventory.POCKETS:
		inv.put("bar", index, {})
	world.open_inventory()
	await frames(2)
	var ui: CanvasLayer = world.inventory_ui
	# 20 noisettes vers une poche (15 au plus) : 5 restent, le jeu le dit.
	var nuts := {"objet": "noisette", "pile": []}
	for i in range(20):
		nuts.pile.append({})
	ui.cursor_item = nuts
	ui._put_cursor("bar", Inventory.POCKETS[0])
	check(Inventory.count(ui.cursor_item) == 5 and ui.message.text.begins_with("5 restent sous la souris"), "part refused: says how many stay and why (%s)" % ui.message.text)
	# Une case du sac sans sac porté.
	ui._slot_click(MOUSE_BUTTON_LEFT, "bar", Inventory.BAG[0])
	check(ui.message.text.contains("portez un sac en filet"), "bag case without a bag: says why (%s)" % ui.message.text)
	# Trop lourd en échange.
	inv.put("bar", Inventory.POCKETS[1], {"objet": "pomme", "pile": [{"taille": 2}]})
	ui.cursor_item = {"objet": "caillou", "pile": [{"taille": 5}]}
	ui._put_cursor("bar", Inventory.POCKETS[1])
	check(ui.message.text.begins_with("Trop lourd"), "too heavy to swap into a pocket: says why (%s)" % ui.message.text)
	# 0.0.8.78 : trop lourd : de combien, et ce que porte l'endroit (sac, mains), aussi en ramassant.
	inv.wear_bag({"objet": "sac_filet", "lien": 1, "rangees": 10, "bretelle": 0, "poids": 90.0})
	var limit: float = inv.bag_limit(0)
	inv.put("bar", Inventory.BAG[0], {"objet": "caillou", "pile": [{"taille": 4, "poids": 1000.0}]})
	ui.cursor_item = {"objet": "caillou", "pile": [{"taille": 4, "poids": limit}]}
	ui._put_cursor("bar", Inventory.BAG[1])
	var said: String = ui.message.text
	check(said.contains("1,000 kg de trop") and said.contains("Ce sac porte " + Inventory.format_weight(limit) + " au plus") and said.contains("(déjà 1,000 kg)"), "too heavy for the bag: how much too heavy, what the bag carries, what it already holds (%s)" % said)
	for index in Inventory.HANDS:
		inv.put("bar", index, {})
	ui.cursor_item = {"objet": "caillou", "pile": [{"taille": 1, "poids": 6000.0}]}
	ui._put_cursor("bar", Inventory.HANDS[0])
	said = ui.message.text
	check(said.contains("6,000 kg) : 1,000 kg de trop") and said.contains("Les mains portent 5,000 kg au plus"), "too heavy for the hands: the same (%s)" % said)
	said = world._refused_message("lourd", {"objet": "caillou", "pile": [{"taille": 1, "poids": 10000.0}]})
	check(said.contains("10,00 kg") or said.contains("10,000 kg"), "picking up 10 kg: its weight (%s)" % said)
	check(said.contains("5,000 kg de trop") or said.contains("5,00 kg de trop"), "picking up 10 kg: 5 kg too much, hands carry 5 kg (%s)" % said)
	# 0.0.8.79 (#278) : le feu prend en 3,5 s en Survie, tout de suite en Créatif.
	check(is_equal_approx(world.fire_seconds("allumer"), 3.5), "Survie: the fire lights in 3.5 s")
	# 0.0.8.79 (#283) : la navette et les éclats s'usent (Survie) ; le silex tient plus que le calcaire.
	for index in Inventory.HANDS + Inventory.POCKETS:
		inv.put("bar", index, {})
	inv.put("bar", Inventory.HANDS[0], {"objet": "eclat_silex", "pile": [{"poids": 20.0}]})
	var flake := {"label": "Éclat", "value": Inventory.units(inv.item("bar", Inventory.HANDS[0]))[0], "area": "bar", "index": Inventory.HANDS[0], "unit": 0}
	flake = Rules.wear_helper(inv, flake, 1)
	check(Inventory.helper_left(flake.value) == 39 and Inventory.helper_left(Inventory.units(inv.item("bar", Inventory.HANDS[0]))[0]) == 39, "a silex flake: 40 uses, one used (39 left)")
	check(str(Inventory.detail_lines(flake.value)[1]).begins_with("Usure : 39 usages restants sur 40"), "flake details: wear right under the name (%s)" % str(Inventory.detail_lines(flake.value)[1]))
	flake = Rules.wear_helper(inv, flake, 39)
	check(flake.is_empty() and inv.item("bar", Inventory.HANDS[0]).is_empty(), "worn out, the flake is dull and gone")
	check(Inventory.HELPER_USES.eclat_silex > Inventory.HELPER_USES.eclat_calcaire, "silex lasts longer than limestone")
	inv.put("bar", Inventory.HANDS[0], {"objet": "navette", "pile": [{"essence": 1, "epaisseur": 1.8, "longueur": 0.3}]})
	var shuttle := {"label": "Navette", "value": Inventory.units(inv.item("bar", Inventory.HANDS[0]))[0], "area": "bar", "index": Inventory.HANDS[0], "unit": 0}
	shuttle = Rules.wear_helper(inv, shuttle, 8)
	check(Inventory.helper_left(shuttle.value) == Inventory.HELPER_USES.navette - 8, "the shuttle wears one per binding turn (8 turns)")
	world.set_game_mode(Inventory.CREATIVE)
	check(world.fire_seconds("allumer") == 0.0 and world.fire_seconds("allumer_torche") == 0.0, "Créatif: fire and torch light at once")
	var creative_inv: RefCounted = world.inventory
	creative_inv.put("bar", 0, {"objet": "navette", "pile": [{"essence": 1}]})
	var kept := {"label": "Navette", "value": Inventory.units(creative_inv.item("bar", 0))[0], "area": "bar", "index": 0, "unit": 0}
	check(Rules.wear_helper(creative_inv, kept, 8) == kept, "Créatif: nothing wears")
	world.queue_free()
	await frames(2)
	print("RESULT: %d rebalancing checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
