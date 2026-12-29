extends SceneTree
# 0.1.3.11 (#494, demande de l'utilisateur) : en plein écran, dans la pause et ses pages et à bout de forces, une croix rouge quand la souris monte tout en haut
# (leave_cross.gd). Un clic voulu enregistre le monde, puis ferme. Ni en fenêtre, ni en jouant, ni sur une question, ni sur le Web. La souris est imitée, le plein écran aussi.
const Essais = preload("res://tools/essais.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const LeaveCross = preload("res://scripts/menus/leave_cross.gd")
const Leaving = preload("res://scripts/menus/leaving.gd")
# Un monde imité, qui s'enregistre ou non.
const SlowWorld = preload("res://tests/jeu_direct_test.gd").SlowWorld
const CORNER := Vector2(1279, 0)
const MIDDLE := Vector2(640, 400)

var checks := 0
var failures := 0
var trial := ""
var app: Control
var cross: CanvasLayer
var world: Node3D
var full := true
var closed := 0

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

func wait_for(done: Callable, most := 15000) -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < most:
		if done.call():
			return true
		await process_frame
	return false

func pause_ms(ms: int) -> void:
	await create_timer(ms / 1000.0, true, false, true).timeout

func move(to: Vector2, held := false) -> void:
	var event := InputEventMouseMotion.new()
	event.position = to
	event.global_position = to
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(event, true)

func press(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	event.global_position = at
	event.pressed = down
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(event, true)

func click(at: Vector2) -> void:
	press(at, true)
	press(at, false)

# La souris redescend, puis remonte.
func up() -> bool:
	move(MIDDLE)
	move(CORNER)
	return cross.button.visible

# Montrée, et on a eu le temps de la voir.
func ready_cross() -> void:
	up()
	await pause_ms(LeaveCross.DOUBLE_CLICK_MS + 30)

func start_game(name: String, web := false) -> void:
	var home := trial.path_join(name)
	Instances.common = "" if web else home.path_join(Instances.TAIL)
	DirAccess.make_dir_recursive_absolute(home.path_join(Instances.TAIL))
	app = load("res://scenes/main.tscn").instantiate()
	app.settings = Settings.new(home.path_join("reglages.json"))
	app.catalog = Catalog.new(home.path_join("mondes.json"))
	root.add_child(app)
	current_scene = app
	app._world_asked = true
	cross = app.leave_cross
	if cross != null:
		cross.full = func() -> bool: return full
		app.leaving.close = func() -> void: closed += 1
	await frames(2)

func enter() -> void:
	world = SlowWorld.new()
	app.active_world = world
	app.add_child(world)
	app.page = "playing"
	app.menu_root.hide()

func close_game() -> void:
	paused = false
	AudioServer.set_bus_mute(0, false)
	root.remove_child(app)
	app.queue_free()
	await process_frame

func again() -> void:
	closed = 0
	app.leaving.on = false
	app.leaving._held = false
	app.leaving.questions.close()
	app.leaving.set_process(true)
	AudioServer.set_bus_mute(0, false)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	trial = ProjectSettings.globalize_path(Essais.du_test("croix_plein_ecran"))
	Desk.forced = false
	await start_game("web", true)
	check(cross == null, "Web: no such cross")
	await close_game()
	await start_game("pc")
	await _check_where()
	await _check_moves()
	await _check_click()
	await _check_failed()
	await _check_true_world()
	await close_game()
	Desk.forced = null
	Instances.common = ""
	print("RESULT: %d full screen cross checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _check_where() -> void:
	check(not up() and app.desk_button.is_visible_in_tree(), "home: only the cross already there")
	app.show_page("worlds")
	check(not up() and app.desk_button.is_visible_in_tree(), "Mondes: the same")
	app.show_page("home")
	enter()
	check(not up() and not cross.is_processing(), "playing: none, and nothing runs")
	app.pause_game()
	for page: String in ["pause", "world_info"]:
		app.show_page(page)
		check(up() and not app.desk_button.is_visible_in_tree(), "%s: the red cross, alone" % page)
	app.show_page("pause")
	var rect: Rect2 = cross.button.get_global_rect()
	check(rect.position.y == 0.0 and rect.end.x == root.get_visible_rect().size.x and rect.has_point(CORNER), "in the very corner (%s in %s)" % [rect, root.get_visible_rect()])
	check(cross.button.focus_mode == Control.FOCUS_NONE and app.resume_button.has_focus() and cross.button.tooltip_text.is_empty() and cross.button.accessibility_name == "Quitter le jeu", "the keyboard stays on « Reprendre », no tip over the cross")
	full = false
	await frames(2)
	check(not cross.button.visible and not up(), "in a window: Windows's own cross is enough")
	full = true
	up()
	app.resume_game()
	await frames(2)
	check(not cross.button.visible and not cross.is_processing(), "back to the game: gone, without moving the mouse")
	world.death_open = true
	check(up(), "« À bout de forces »: there")
	world.death_open = false
	await frames(2)
	check(not cross.button.visible, "back at the start: gone")
	world.inventory_open = true
	check(not up(), "not over the bag")
	world.inventory_open = false
	app.pause_game()
	app.capturing_action = "jump"
	check(not up(), "not while a key is being chosen")
	app.capturing_action = ""
	var asked := ConfirmationDialog.new()
	app.add_child(asked)
	up()
	asked.popup_centered()
	await frames(2)
	check(not cross.button.visible and not cross.allowed(), "never over a question")
	asked.free()

func _check_moves() -> void:
	move(MIDDLE)
	move(Vector2(200, LeaveCross.EDGE + 1.0))
	check(not cross.button.visible, "nearly at the top: not yet")
	move(Vector2(200, 0))
	check(cross.button.visible, "at the top, even on the left: there")
	move(Vector2(900, cross.button.size.y + LeaveCross.MARGIN - 2.0))
	check(cross.button.visible, "a bit lower on the way: still there")
	move(Vector2(900, cross.button.size.y + LeaveCross.MARGIN + 2.0))
	check(not cross.button.visible, "lower: gone")
	move(Vector2(640, 0), true)
	check(not cross.button.visible, "a button held (a slider being dragged): not now")

func _check_click() -> void:
	up()
	click(CORNER)
	check(closed == 0 and not app.is_leaving() and cross.button.visible, "a click at the end of the movement: nothing")
	await ready_cross()
	click(Vector2(300, 2))
	click(CORNER)
	check(not app.is_leaving(), "the second click of a double click: nothing")
	await ready_cross()
	press(Vector2(300, 2), true)
	move(CORNER, true)
	press(CORNER, false)
	check(not app.is_leaving(), "a click begun elsewhere: nothing")
	await ready_cross()
	press(CORNER, true)
	move(MIDDLE, true)
	press(MIDDLE, false)
	check(not app.is_leaving(), "released elsewhere: nothing")
	await ready_cross()
	var before: int = world.saves
	click(CORNER)
	check(app.is_leaving() and closed == 0 and world.saves == before and not cross.button.visible and not up(), "a true click: the world first, and no cross meanwhile")
	await wait_for(func() -> bool: return closed > 0)
	check(closed == 1 and world.saves == before + 1, "saved, then closed")
	again()

func _check_failed() -> void:
	paused = true
	app.show_page("pause")
	world.works = false
	world.terrain_dirty[Vector3i.ZERO] = true
	await ready_cross()
	click(CORNER)
	var questions: ColorRect = app.leaving.questions
	await wait_for(func() -> bool: return questions.visible and not questions.safe_button.disabled)
	var words: Array = questions.buttons.get_children().filter(func(button: Node) -> bool: return not button.is_queued_for_deletion()).map(func(button: Button) -> String: return button.text)
	check(questions.title.text == Leaving.NOT_SAVED and closed == 0 and words.has("Réessayer") and words.has("Fermer quand même"), "not saved: said, and not closed (%s)" % [words])
	check(not up(), "no cross over this question")
	questions.safe_button.pressed.emit()
	await frames(2)
	check(app.page == "pause" and not app.is_leaving() and up(), "« Revenir au jeu »: the pause, and the cross again")
	app.active_world = null
	world.free()

# Un vrai monde : ses Paramètres, ses commandes, et l'écran « À bout de forces ».
func _check_true_world() -> void:
	paused = false
	again()
	app.show_page("create")
	app.name_field.text = "Croix"
	app.seed_field.text = "73"
	app.create_named_world()
	check(await wait_for(func() -> bool: return is_instance_valid(app.active_world) and app.page == "playing", 90000), "a true world")
	check(not up(), "playing in it: none")
	app.pause_game()
	app.pause_settings_button.pressed.emit()
	check(app.page == "settings" and up(), "its Paramètres: the red cross")
	app.open_commands()
	check(app.page == "commands" and up(), "the commands panel: the red cross")
	app.show_page("pause")
	app.resume_game()
	app.active_world.set_game_mode("survival")
	app.active_world.hurt(500)
	await frames(2)
	check(app.active_world.death_open and up() and cross.layer > app.active_world.death_layer.layer, "a true « À bout de forces »: the red cross, above it")
	await ready_cross()
	click(CORNER)
	await wait_for(func() -> bool: return closed > 0, 60000)
	check(closed == 1 and app.active_world.save_error.is_empty(), "from there: saved, then closed")
