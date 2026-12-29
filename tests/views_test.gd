extends SceneTree
# 0.0.4.9 (#85) : trois vues avec F2 : première personne, de derrière, de devant.
# La visée reste celle des yeux ; corps entier visible hors première personne ; caméra rapprochée
# devant un bloc. F2 réservée, montrée dans Contrôles → Menus, Comment jouer et les rappels.
const Essais = preload("res://tools/essais.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const Controls = preload("res://scripts/menus/controls.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	Essais.du_test("views")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func press_view(player: CharacterBody3D) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_F2
	event.physical_keycode = KEY_F2
	event.pressed = true
	player._unhandled_input(event)

# 0.0.9.61 (#416) : F4 gardé dans un controles.json d'avant devient F2, une seule fois, sans toucher aux choix du joueur.
func _old_f4() -> void:
	var fixture := "res://.godot/essais/tests/views/vues-essai.json"
	var read := func(text: String) -> Settings:
		var path: String = Settings.new(fixture).controls_path()
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(text)
		file.close()
		var made := Settings.new(fixture)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		return made
	var f2: Dictionary = Controls.default_for("change_view")
	var f4 := Controls.normalize({"key": KEY_F4})
	check(read.call('{"version": 2, "change_view": {"key": %d}}' % KEY_F4).controls.change_view == f2, "old controles.json: F4 (former default) becomes F2")
	check(read.call('{"version": 3, "change_view": {"key": %d}}' % KEY_F4).controls.change_view == f4, "F4 chosen again by the player: kept")
	check(read.call('{"version": 2, "change_view": {"key": %d}}' % KEY_V).controls.change_view == Controls.normalize({"key": KEY_V}), "another key chosen: kept")
	var taken: Settings = read.call('{"version": 2, "change_view": {"key": %d}, "map": {"key": %d}}' % [KEY_F4, KEY_F2])
	# 0.1.1.1 (#369) : O + I, O + F et B + T deviennent I, F et Alt + B, une seule fois.
	var pair := func(first: int, second: int) -> String: return '{"key": %d, "second": {"key": %d}}' % [first, second]
	var before := '"inventory": %s, "crafting": %s, "brush_next": %s' % [pair.call(KEY_O, KEY_I), pair.call(KEY_O, KEY_F), pair.call(KEY_B, KEY_T)]
	var moved: Settings = read.call('{"version": 3, %s}' % before)
	check(["inventory", "crafting", "brush_next"].all(func(action: String) -> bool: return moved.controls[action] == Controls.default_for(action)) and Controls.label(moved.controls.inventory) == "I" and Controls.label(moved.controls.crafting) == "F" and Controls.label(moved.controls.brush_next) == "Alt + B", "old controles.json: I, F and Alt + B")
	var again: Settings = read.call('{"version": 4, %s}' % before)
	check(Controls.label(again.controls.inventory) == "O + I", "O + I chosen again by the player: kept")
	var busy: Settings = read.call('{"version": 3, %s, "map": {"key": %d}}' % [before, KEY_I])
	check(Controls.label(busy.controls.inventory) == "O + I" and Controls.label(busy.controls.crafting) == "F", "I already given to another action: the inventory keeps O + I")
	check(taken.controls.change_view == f4 and taken.controls.map == Controls.normalize({"key": KEY_F2}), "F2 already given to another action: nothing moves")

func _run() -> void:
	root.size = Vector2i(1280, 720)
	check(not KEY_F2 in Controls.RESERVED_KEYS and Controls.ACTIONS.change_view.default.key == KEY_F2 and Controls.GROUPS.Raccourcis.has("change_view"), "F2 by default (0.0.9.61, #416), changeable in Raccourcis (0.0.5.10)")
	_old_f4()
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var player: CharacterBody3D = world.player
	player.set_physics_process(false)
	var values := Settings.default_values()
	values.character = "boy14"
	player.apply_settings(values)
	# En l'air, loin des collines (une colline commence à 2 m derrière le départ).
	player.position = Vector3(0.5, 20.0, 8.5)
	player.rotation = Vector3.ZERO
	player.camera.rotation.x = 0.0
	await physics_frame
	check(player.view == "first" and player.camera.current and player.body.visible, "first person at start, cut body")
	var aim_before: Vector3 = player.camera.global_position
	press_view(player)
	await physics_frame
	player.update_view()
	check(player.view == "back" and player.view_camera.current, "F2: view from behind")
	check(absf(player.view_camera.position.z - player.VIEW_DISTANCE) < 0.01 and player.view_camera.global_position.z > player.camera.global_position.z + 3.9, "camera 4 m behind the eyes (%.2f)" % player.view_camera.position.z)
	check(not player.body.visible and player.body_shadow.find_children("*", "GeometryInstance3D", true, false).all(func(node): return node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON), "whole body visible, head included")
	check(player.camera.global_position == aim_before and player.view_camera.global_transform.basis.z.dot(player.camera.global_transform.basis.z) > 0.99, "aiming stays at the eyes, same direction")
	press_view(player)
	await physics_frame
	player.update_view()
	check(player.view == "front" and player.view_camera.current and player.view_camera.global_position.z < player.camera.global_position.z - 3.9, "F2 again: view from the front")
	check(player.view_camera.global_transform.basis.z.dot(player.camera.global_transform.basis.z) < -0.99, "front view looks back at the player")
	press_view(player)
	await physics_frame
	check(player.view == "first" and player.camera.current and player.body.visible and player.body_shadow.find_children("*", "GeometryInstance3D", true, false).all(func(node): return node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY), "F2 a third time: first person again")
	# Un bloc derrière : la caméra se rapproche.
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(4, 4, 0.5)
	wall.add_child(shape)
	world.add_child(wall)
	wall.global_position = player.camera.global_position + Vector3(0, 0, 2.0)
	await physics_frame
	await physics_frame
	player.set_view("back")
	check(player.view_camera.position.z < 2.0 and player.view_camera.position.z >= 0.3, "a block behind: camera comes closer (%.2f)" % player.view_camera.position.z)
	world.remove_child(wall)
	wall.queue_free()
	# Animal : pas de copie d'ombre, le corps reste visible dans chaque vue.
	values.character = "fox"
	player.apply_settings(values)
	player.set_view("front")
	check(player.body.visible, "animal body visible from the front")
	player.set_view("first")
	# FOV suivi.
	values.fov = 90.0
	player.apply_settings(values)
	check(player.view_camera.fov == 90.0, "third-person views follow the FOV")
	root.remove_child(world)
	world.queue_free()
	# Menus.
	var fixture := "res://.godot/essais/tests/views/views.json"
	var settings := Settings.new(fixture)
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = settings
	app.catalog = load("res://scripts/world/world_catalog.gd").new(fixture + ".worlds")
	root.add_child(app)
	await process_frame
	check(app.control_buttons.has("change_view") and not app.control_buttons.change_view.disabled, "Contrôles → Raccourcis: F2 editable (0.0.5.10)")
	check(app.shortcut_hints.text.contains("F2 : Changer de vue"), "shortcut reminder shows F2")
	var help: String = load("res://scripts/world/world.gd").get_help_text(2)
	check(help.contains("F2 : changer de vue") and load("res://scripts/world/world.gd").get_help_text(0).contains("F2"), "Comment jouer explains F2")
	root.remove_child(app)
	app.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture + ".worlds"))
	print("RESULT: %d view checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
