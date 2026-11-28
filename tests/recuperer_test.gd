extends SceneTree
# 0.0.8.62 (demandes de l'utilisateur) : le mode « Récupérer des objets » du clic gauche (menu B + T) : chaque clic ramasse
# l'objet visé, rien ne se casse ; et la case où vont les objets récupérés : S + E puis la molette (ou S + E sur une case
# de l'inventaire), entourée en turquoise ; pleine : ailleurs, avec un message ; enregistrée.
const Inventory = preload("res://scripts/inventory.gd")
const Controls = preload("res://scripts/controls.gd")
const ActionMenu = preload("res://scripts/action_menu.gd")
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
	check(ActionMenu.ROWS[0].has("Récupérer des objets"), "B + T: a left-click mode « Récupérer des objets »")
	# Règles seules.
	var inv := Inventory.new()
	inv.set_mode(Inventory.SURVIVAL)
	check(inv.destination().is_empty() and inv.destination_name() == "automatique", "automatic by default")
	inv.cycle_destination(1)
	inv.cycle_destination(1)
	inv.cycle_destination(1)
	check(inv.destination() == ["bar", Inventory.POCKETS[0]] and inv.destination_name() == "poche 1", "the wheel goes: automatic, right hand 1, right hand 2, pocket 1 (%s)" % inv.destination_name())
	var result: Dictionary = inv.add_to_selected({"objet": "caillou", "pile": [{"taille": 2}]})
	check(result.added == 1 and Inventory.count(inv.item("bar", Inventory.POCKETS[0])) == 1 and inv.item("bar", Inventory.HANDS[0]).is_empty(), "a picked-up pebble goes to the chosen pocket, not the hand")
	inv.add_to_selected({"objet": "caillou", "pile": [{"taille": 5}]})
	check(inv.destination_missed and Inventory.count(inv.item("bar", Inventory.HANDS[0])) == 1, "too heavy for the pocket: it goes elsewhere (the hand), and the game says so")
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
	world.player.left_mode = 4
	var spot: Vector3 = world.player.global_position - world.player.global_transform.basis.z * 1.2
	world.ground.drop({"objet": "caillou", "taille": 2}, spot + Vector3.UP * 0.5, spot, world._rest_height, 0.0)
	await frames(3)
	var changes_before: int = world.terrain.changes.size()
	var picked: bool = world.break_target({"collider": world.ground.bodies[0], "position": world.ground.entries[0].position, "normal": Vector3.UP}) == false and world.ground.entries.is_empty()
	check(picked and world.inventory.item("bar", 0).get("objet") == "caillou" and world.terrain.changes.size() == changes_before, "« Récupérer des objets »: a left click picks up the aimed pebble, nothing is dug")
	world.begin_destination()
	var selected_before: int = world.inventory.selected()
	world.cycle_slot(1)
	world.cycle_slot(1)
	world.cycle_slot(1)
	check(world.inventory.selected() == selected_before and world.inventory.destination() == ["bar", Inventory.POCKETS[0]], "after S + E, the wheel chooses where items go (pocket 1), not the item in hand")
	await create_timer(2.3).timeout
	world.cycle_slot(1)
	check(world.inventory.destination() == ["bar", Inventory.POCKETS[0]] and world.inventory.selected() != selected_before, "2 s later the choice stays, the wheel chooses the item in hand again")
	await frames(2)
	check(world.inventory_ui.hud_slots[Inventory.POCKETS[0]].target and not world.inventory_ui.hud_slots[0].target, "the chosen pocket is framed in turquoise in the bar")
	world.queue_free()
	await frames(2)
	print("RESULT: %d pick-up checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
