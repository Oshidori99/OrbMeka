extends SceneTree
# 0.1.1.2 (#415, demande de l'utilisateur) : la partie peut continuer derrière le menu Échap. Partie « monde » : quand une page
# du menu la couvre (world.menu_open) sans arrêter le jeu, tout vit (heure, chute, vol, dégâts, mort), mais aucune touche, molette
# ni clic n'arrive au jeu ; le geste en cours s'arrête sans son effet. Vraie pause : rien ne bouge, aucun dégât.
const Essais = preload("res://tools/essais.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	Essais.du_test("pause_continue")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func frames(count: int) -> void:
	for i in range(count):
		await physics_frame
		await process_frame

func key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	return event

func click(button: MouseButton, pressed := true) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	return event

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var fixture := "res://.godot/essais/tests/pause_continue/pause-continue.json"
	var settings := Settings.new(fixture)
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = settings
	app.catalog = Catalog.new(fixture + ".worlds")
	app.catalog.worlds.append({"id": "pause-continue", "name": "Pause", "seed": 73})
	root.add_child(app)
	current_scene = app
	await process_frame
	app.open_world("pause-continue")
	var world: Node3D = app.active_world
	var player: CharacterBody3D = world.player
	await frames(30)

	# Sans menu : les touches arrivent (sinon la suite ne prouverait rien).
	world.set_game_mode(Inventory.CREATIVE)
	world.select_slot(0)
	player._unhandled_input(key(KEY_3))
	check(world.inventory.selected() == 2, "no menu: key 3 chooses the third slot")
	check(not world.menu_open and not player.under_menu(), "no menu by default")

	# Le menu couvre la partie, qui continue : ni chiffre, ni vue, ni molette, ni clic.
	player.velocity = Vector3.ZERO
	world.menu_open = true
	await frames(2)
	var view: String = player.view
	var mode := Input.mouse_mode
	var before := [world.inventory.selected(), player.left_mode, player.brush, player.brush_size]
	player._unhandled_input(key(KEY_5))
	var change := InputEventAction.new()
	change.action = "change_view"
	change.pressed = true
	player._unhandled_input(change)
	for button in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		player._unhandled_input(click(button))
		player._input(click(button, false))
	world.take_mouse()
	check(before == [world.inventory.selected(), player.left_mode, player.brush, player.brush_size] and player.view == view, "under the menu: keys, wheel and clicks change nothing")
	check(Input.mouse_mode == mode and not player.actions.breaking and not player.actions.placing, "under the menu: a click never takes the mouse back")
	for action in ["move_forward", "jump", "fly", "crouch", "break_block"]:
		Input.action_press(action)
	var spot: Vector3 = player.position
	await frames(10)
	check(Vector2(player.position.x - spot.x, player.position.z - spot.z).length() < 0.01 and not player.flying and not player.crouching and not player.actions.breaking, "under the menu: held keys do not move, fly, crouch or dig")
	for action in ["move_forward", "jump", "fly", "crouch", "break_block"]:
		Input.action_release(action)

	# Tout vit : l'heure avance, le joueur en l'air tombe, celui qui vole reste en vol.
	var clock: float = world.day_time
	var height: float = player.position.y
	player.position.y += 3.0
	await frames(20)
	check(world.day_time != clock and player.position.y < height + 3.0, "under the menu: the time goes on and gravity works")
	player.position.y = height + 4.0
	player.flying = true
	await frames(10)
	check(player.flying and absf(player.position.y - height - 4.0) < 0.05, "under the menu: a flying player keeps flying in place")
	player.flying = false
	world.menu_open = false
	await frames(60)

	# Le geste en cours s'arrête sans son effet : fruit à moitié mangé, coup, menu des actions.
	world.set_game_mode(Inventory.SURVIVAL)
	world.inventory.put("bar", 0, Inventory.single({"objet": "pomme", "taille": 2, "couleur": 1}))
	world.select_slot(0)
	world.eat_time = 0.05
	player.actions.set_break_pressed(true, true)
	world.open_action_menu()
	check(world.brush_open and world.brush_menu.is_open(), "the brush panel is open")
	world.menu_open = true
	await frames(2)
	var release := InputEventAction.new()
	release.action = "place_block"
	release.pressed = false
	player._input(release)
	check(world.eat_time < 0.0 and not world.inventory.item("bar", 0).is_empty() and not player.actions.breaking, "the menu opens: eating and hitting stop, the apple stays in hand")
	check(not world.brush_open and not world.brush_menu.is_open(), "the menu opens: the brush panel closes")
	world._gift_when_free()
	check(not world.gift_open, "a gift waits for the menu to close")

	# Blessé, mais pas pendant une vraie pause.
	world.health.reset()
	var full: int = world.health.value
	var lost: int = world.hurt(10, "ortie")
	check(lost > 0 and world.health.value < full, "under the menu: hurt in Survie (-%d)" % lost)
	paused = true
	await process_frame
	clock = world.day_time
	spot = player.position
	var life: int = world.health.value
	world.eat_time = 0.05
	player.velocity.y = 3.0
	await create_timer(0.3, true).timeout
	check(world.day_time == clock and player.position == spot and world.health.value == life and not world.can_process(), "real pause: nothing moves, no damage")
	check(world.eat_time == 0.05, "real pause: the game stays exactly as it was")
	# L'option activée dans le menu : la partie repart sous lui.
	paused = false
	await frames(3)
	check(world.eat_time < 0.0 and world.day_time != clock, "the game starts again under the menu: gestures stopped")

	# Mort derrière le menu.
	world.hurt(500, "feu")
	check(world.death_open and world.death_layer.visible and not world.death_cause.text.is_empty(), "death under the menu: its screen is shown")
	world.menu_open = false
	world.death_button.pressed.emit()
	check(not world.death_open and world.health.value == full, "Revenir au départ works afterwards")
	player._unhandled_input(key(KEY_2))
	check(world.inventory.selected() == 1, "menu closed: the keys work again")

	app.return_to_worlds()
	root.remove_child(app)
	app.queue_free()
	await process_frame
	for menu in Settings.FILES:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(settings.file_path(menu)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture + ".worlds"))
	print("RESULT: %d pause (game goes on) checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
