extends SceneTree
# 0.0.8.62 (demande de l'utilisateur ; le mode « Récupérer des objets » du clic gauche a été retiré en 0.0.8.63) :
# la case où vont les objets récupérés : S + E puis la molette (ou S + E sur une case
# de l'inventaire), entourée en turquoise ; pleine : ailleurs, avec un message ; enregistrée.
const Inventory = preload("res://scripts/items/inventory.gd")
const Controls = preload("res://scripts/menus/controls.gd")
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

func _run() -> void:
	check(Controls.ACTIONS.has("choose_destination") and Controls.ACTIONS.choose_destination.default.key == KEY_S and Controls.ACTIONS.choose_destination.default.second.key == KEY_E, "S + E: where picked-up items go (can be changed in Controls)")
	# Règles seules.
	var inv := Inventory.new()
	inv.set_mode(Inventory.SURVIVAL)
	check(inv.destination().is_empty() and inv.destination_name() == "automatique", "automatic by default")
	inv.cycle_destination(1)
	inv.cycle_destination(1)
	inv.cycle_destination(1)
	check(inv.destination() == ["bar", Inventory.POCKETS[0]] and inv.destination_name() == "poche 1", "the wheel goes: automatic, right hand 1, right hand 2, pocket 1 (%s)" % inv.destination_name())
	# 0.0.8.82 : d'abord la case en main ; la case choisie seulement si celle-ci ne le prend pas.
	var first: Dictionary = inv.add_to_selected({"objet": "pomme", "pile": [{}]})
	check(first.added == 1 and inv.item("bar", Inventory.HANDS[0]).get("objet") == "pomme" and inv.item("bar", Inventory.POCKETS[0]).is_empty(), "0.0.8.82: the hand in use takes it first (the chosen pocket waits)")
	var result: Dictionary = inv.add_to_selected({"objet": "caillou", "pile": [{"taille": 2}]})
	check(result.added == 1 and Inventory.count(inv.item("bar", Inventory.POCKETS[0])) == 1 and inv.item("bar", Inventory.HANDS[1]).is_empty(), "the hand holds something else: the pebble goes to the chosen pocket, not the other hand")
	inv.add_to_selected({"objet": "caillou", "pile": [{"taille": 5}]})
	check(inv.destination_missed and Inventory.count(inv.item("bar", Inventory.HANDS[1])) == 1, "too heavy for the pocket: it goes elsewhere (the other hand), and the game says so")
	# Automatique : la case en main prise, l'autre main aussi : une place libre n'importe où (une poche).
	inv.clear_destination()
	var auto: Dictionary = inv.add_to_selected({"objet": "noisette", "pile": [{}]})
	check(auto.added == 1 and Inventory.POCKETS.any(func(i): return inv.item("bar", i).get("objet") == "noisette"), "automatic: both hands taken, it goes to a free pocket")
	inv.set_destination("bar", Inventory.POCKETS[0])
	var saved := Inventory.new()
	saved.from_dict(inv.to_dict())
	saved.set_mode(Inventory.SURVIVAL)
	check(saved.destination() == ["bar", Inventory.POCKETS[0]], "kept when the world is saved")
	for step in range(inv.destination_choices().size() - 3):
		inv.cycle_destination(1)
	check(inv.destination().is_empty(), "the wheel comes back to automatic")
	# En jeu.
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await frames(60)
	world.player.set_physics_process(false)
	world.set_game_mode(Inventory.SURVIVAL)
	for index in range(Inventory.BAR_SIZE):
		world.inventory._store().bar[index] = {}
	world.inventory.select(0)
	world.begin_destination()
	check(world.inventory_ui.hud_auto.visible and world.inventory_ui.hud_bar.get_child(0) == world.inventory_ui.hud_auto and world.inventory_ui.hud_auto.active, "0.0.8.82: during S + E, a cross cell on the left of the bar (automatic, chosen)")
	var selected_before: int = world.inventory.selected()
	world.cycle_slot(1)
	world.cycle_slot(1)
	world.cycle_slot(1)
	check(world.inventory.selected() == selected_before and world.inventory.destination() == ["bar", Inventory.POCKETS[0]], "after S + E, the wheel chooses where items go (pocket 1), not the item in hand")
	await create_timer(2.3).timeout
	world.cycle_slot(1)
	check(world.inventory.destination() == ["bar", Inventory.POCKETS[0]] and world.inventory.selected() != selected_before, "2 s later the choice stays, the wheel chooses the item in hand again")
	check(not world.inventory_ui.hud_auto.visible, "2 s later the cross cell goes away")
	await frames(2)
	check(world.inventory_ui.hud_slots[Inventory.POCKETS[0]].target and not world.inventory_ui.hud_slots[0].target, "the chosen pocket is framed in turquoise in the bar")
	world.queue_free()
	await frames(2)
	print("RESULT: %d pick-up checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
