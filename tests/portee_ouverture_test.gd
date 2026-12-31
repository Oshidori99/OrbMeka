extends "res://tests/portee_loin_test.gd"
# 0.1.4.1 (#528) : la distance de modification du Créatif, 20 m d'office, dans un monde qui vient de s'ouvrir. À part de portee_loin : il est déjà long.
const Settings = preload("res://scripts/menus/user_settings.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")

# 0.1.4.1 (#528) : 20 m d'office en Créatif : un monde neuf, ouvert par l'écran de chargement. Dès la première image de la partie, tout ce qui se voit se vise.
func _run() -> void:
	var folder := Essais.du_test("portee_ouverture")
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = Settings.new(folder.path_join("reglages.json"))
	app.catalog = Catalog.new(folder.path_join("mondes.json"))
	root.add_child(app)
	current_scene = app
	await process_frame
	var item: Dictionary = app.catalog.create_world("Neuf", "78")
	app.catalog.set_game_mode(item.id, Inventory.CREATIVE)
	app.open_world_loading(item.id)
	var started := Time.get_ticks_msec()
	while app.page != "playing" and Time.get_ticks_msec() - started < 60000:
		await process_frame
	world = app.active_world
	player = world.player
	player.set_physics_process(false)
	var late := waiting(3)
	var total := [0, 0, 0]
	# Le joueur arrive pile sur une ligne du maillage : un regard exactement le long de ses arêtes passe entre deux triangles, à tout moment. Un centimètre à côté.
	player.global_position += Vector3(0.011, 0.0, 0.017)
	for image in 4:
		for flat in [3.0, 9.0, 14.0, 18.5]:
			add(total, compare(circle(flat)))
		await process_frame
	check(app.page == "playing" and player.break_reach == 20.0 and player.place_reach == 20.0 and world.collision_rings == 3, "a new world in Creative, opened by the loading screen (%d ms): 20 m at once" % (Time.get_ticks_msec() - started))
	check(total[0] > 300 and total[1] == 0 and total[2] == 0, "from its first image, %d zones not solid yet: %d aims, %d through the ground, %d refused" % ([late] + total))
	app.return_to_worlds()
	await frames(2)
	app.queue_free()
	await frames(2)
	print("RESULT: %d reach checks in a world just opened, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
