extends SceneTree
# 0.0.4.17 : corrections de la version Web. Couleurs : lumière baissée dans le rendu Compatibility
# (celui du navigateur) ; souris : mouvement réel (screen_relative), pas agrandi selon l'affichage ;
# symboles et emojis : polices de secours (voir licences_test.gd).
const WorldRules = preload("res://scripts/world/world.gd")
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

func _run() -> void:
	root.size = Vector2i(1280, 720)
	check(WorldRules.COMPAT_SUN == 0.65 and WorldRules.COMPAT_AMBIENT == 1.3 and WorldRules.PC_SUN == 0.42 and WorldRules.PC_AMBIENT == 0.42, "web renderer: sun and ambient light corrected (0.0.6.17 values, measured on captures)")
	check(load("res://scripts/menus/user_settings.gd").default_of("far_extra", true) == 7.0 and load("res://scripts/menus/user_settings.gd").default_of("view_distance", true) == 5.0 and load("res://scripts/menus/user_settings.gd").default_of("far_extra", false) == 16.0, "web: shorter distances by default")
	check(not WorldRules.is_compat() or RenderingServer.get_current_rendering_method() == "gl_compatibility", "compatibility renderer detected by its name")
	var showcase := FileAccess.get_file_as_string("res://scripts/menus/menu_showcase.gd")
	# 0.0.9.20 (D1) : la vitrine prend la correction dans world_basics.gd (sans lire tout le code du monde).
	check(showcase.contains("WorldBasics.apply_compat_light(environment, sun)"), "home showcase uses the same correction")
	# Souris.
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var player: CharacterBody3D = world.player
	player.rotation = Vector3.ZERO
	player.camera.rotation.x = 0.0
	player.turn_view(Vector2(100, 40))
	check(is_equal_approx(player.rotation.y, -100.0 * player.sensitivity) and is_equal_approx(player.camera.rotation.x, -40.0 * player.sensitivity), "view turns by the mouse movement times the sensitivity")
	var source := FileAccess.get_file_as_string("res://scripts/player/player.gd")
	check(source.contains("turn_view(event.screen_relative * (WEB_MOUSE_FACTOR if OS.has_feature(\"web\") else 1.0))") and not source.contains("event.relative.x") and player.WEB_MOUSE_FACTOR < 1.0, "real mouse movement, slowed down in the Web version only")
	root.remove_child(world)
	world.queue_free()
	await process_frame
	print("RESULT: %d web fix checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
