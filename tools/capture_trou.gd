extends SceneTree
# 0.0.9.37 (#371) : les écureuils et leur trou, vus de près (scripts/animals/squirrel_life.gd) : monter avec une noisette et entrer,
# sortir la tête, redescendre la tête en bas, s'étirer ; les autres gestes ; se poursuivre. Une planche de 8 images par scène.
#   & '<Godot>' --path . --position 20000,20000 --resolution 480x300 --script res://tools/capture_trou.gd -- <dossier> <nid|loge> [scènes]
# Fenêtre petite, hors écran, sans clavier ni souris. Rien n'est enregistré. Sans dossier : res://.godot/essais/captures/.
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const Species = preload("res://scripts/animals/animal_species.gd")
const Life = preload("res://scripts/animals/squirrel_life.gd")
const DayNight = preload("res://scripts/nature/day_night.gd")
const SEED := 2114718997
var w: Node3D
var camera: Camera3D
var folder := ""
var kind := "nid"
var family
var one
var home := {}

func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	root.gui_disable_input = true
	root.set_disable_input(true)
	process_frame.connect(func() -> void:
		if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE)
	call_deferred("_run")

func frames(count: int) -> void:
	for index in range(count):
		await process_frame

func put(animal, at: Vector2) -> void:
	w.animals.squirrels.forget(animal)
	animal.tree = null
	animal.airborne = false
	animal.fleeing = false
	animal.startled = false
	animal.detour = false
	animal.trust = 1.0
	animal.toy = 0
	animal.position = Vector3(at.x, w.animals._floor(at.x, at.y), at.y)
	w.animals._idle(animal, Species.REST, 30.0)

func aim(at: Vector3, side: float, distance: float, height: float) -> void:
	var toward := Vector3(cos(float(home.angle) + side), 0.0, sin(float(home.angle) + side))
	camera.global_position = at + toward * distance + Vector3.UP * height
	camera.look_at(at, Vector3.UP)

# Une planche : « begin », puis une image à chacun de ces instants (s) ; la caméra suit l'animal (follow) ou ne bouge pas.
func sheet(name: String, moments: Array, begin: Callable, follow := false, turned := false) -> void:
	begin.call()
	var board := Image.create(480 * 4, 300 * 2, false, Image.FORMAT_RGB8)
	var started := Time.get_ticks_msec()
	for index in range(mini(moments.size(), 8)):
		while (Time.get_ticks_msec() - started) / 1000.0 < float(moments[index]):
			await process_frame
		if follow:
			aim(one.position + Vector3.UP * 0.15, 0.7, 0.85 if turned else 1.25, 0.25)
			if turned:
				one.heading = PI * 0.5 - float(home.angle) - 0.2
		await process_frame
		await RenderingServer.frame_post_draw
		var image: Image = root.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		image.resize(480, 300)
		board.blit_rect(image, Rect2i(0, 0, 480, 300), Vector2i((index % 4) * 480, (index / 4) * 300))
		print("  %s %s : den %d t %.2f etat %d haut %.2f taille %.2f flip %.2f noisette %s" % [name, moments[index], one.den, one.den_t, one.state, one.position.y - home.tree.foot.y, one.den_size, one.flip, one.carry])
	board.save_png(folder.path_join("%s_%s.png" % [kind, name]))
	print("CAPTURE ", kind, " ", name)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else Essais.captures()
	kind = args[1] if args.size() > 1 else "nid"
	var only: Array = Array(args[2].split(",")) if args.size() > 2 else []
	DirAccess.make_dir_recursive_absolute(folder)
	w = load("res://scenes/world.tscn").instantiate()
	w.terrain_seed = SEED
	w.generation_options = Generation.defaults()
	w.save_folder = "res://.godot/essais/monde-trou-" + kind
	w.load_distance = 3
	root.add_child(w)
	await frames(30)
	w.player.set_physics_process(false)
	w.day_time = 700.0
	w._update_day(0.0)
	var manager = w.animals
	var now: float = manager.minutes_now()
	for candidate in manager.by_species.ecureuil:
		candidate.work_from = now - 12.0 * DayNight.DAY
		home = manager.squirrel_home(candidate)
		if kind == "loge" and not home.is_empty():
			# Un couple de pics voisin, sa loge finie.
			var pics = manager.by_species.pic[0]
			pics.home = candidate.home
			pics.radius = candidate.radius
			pics.trees_at = -1000.0
			pics.work_tree = ""
			manager.pic_loge(pics)
			pics.work_from = now - 4.0 * DayNight.DAY
			home = manager.squirrel_home(candidate)
		if home.is_empty() or home.kind != kind:
			continue
		candidate.work_from = now - 12.0 * DayNight.DAY
		home = manager.squirrel_home(candidate)
		var foot2 := Vector2(home.tree.foot.x, home.tree.foot.z)
		var open := 0
		for turn in range(8):
			if manager._path_ok(home.tree.foot + Vector3(0.0, 0.05, 0.0), foot2 + Vector2.from_angle(TAU * turn / 8.0) * 4.0, candidate.info):
				open += 1
		if open >= 6 and float(home.tree.radius) > 0.18:
			family = candidate
			break
	if family == null:
		push_error("Aucune famille pour " + kind)
		quit(1)
		return
	var foot := Vector2(home.tree.foot.x, home.tree.foot.z)
	var out := Vector2.from_angle(float(home.angle))
	var stand := foot - out * 7.0
	w.player.global_position = Vector3(stand.x, w.terrain.height_at(stand.x, stand.y) + 0.05, stand.y)
	w.player.velocity = Vector3.ZERO
	camera = Camera3D.new()
	camera.fov = 45.0
	camera.near = 0.03
	root.add_child(camera)
	camera.current = true
	aim(home.at, 0.7, 2.0, 0.3)
	await frames(20)
	w.finish_terrain()
	await frames(20)
	for layer in w.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	for patch in w.find_children("*Grass*", "GeometryInstance3D", true, false):
		patch.visible = false
	one = family.members[0]
	print("TROU ", home.kind, " hauteur ", home.at.y - home.tree.foot.y, " tronc ", home.tree.radius, " arbre ", home.tree.kind, "/", home.tree.size)
	for index in range(family.members.size()):
		put(family.members[index], foot - out * (3.0 + index))
	var life = manager.squirrels
	var wanted := func(name: String) -> bool: return only.is_empty() or only.has(name)
	if wanted.call("monte"):
		aim(home.at - Vector3.UP * 0.35, 0.8, 2.3, 0.35)
		await sheet("monte", [0.35, 0.7, 1.0, 1.3, 1.6, 1.9, 2.2, 2.6], func() -> void:
			put(one, foot + out.rotated(1.3) * 1.9)
			one.carry = true
			one.nut = Life.PORTE
			life.go(one, family, "noisette"))
	if wanted.call("sort"):
		aim(home.at - Vector3.UP * 0.1, 0.4, 0.95, -0.1)
		await sheet("sort", [0.12, 0.3, 0.9, 1.5, 1.7, 1.9, 2.1, 2.5], func() -> void:
			put(one, foot + out * 2.0)
			one.den_home = home
			one.den_why = "dort"
			life._peek(one, 1.3))
	if wanted.call("pose"):
		await sheet("pose", [2.0, 2.5, 3.0, 3.3, 3.45, 3.6, 4.2, 5.2], func() -> void:
			put(one, foot + out * 2.0)
			one.den_home = home
			one.den_why = "dort"
			life._peek(one, 1.0), true)
	if wanted.call("gestes"):
		await sheet("gestes", [0.4, 0.9, 1.5, 2.4, 2.9, 3.6, 4.4, 5.1], func() -> void:
			put(one, foot + out * 2.5)
			one.think = 60.0
			w.animals._idle(one, Species.GROOM, 60.0)
			create_timer(1.6).timeout.connect(func() -> void: w.animals._idle(one, Species.STRETCH, 60.0))
			create_timer(3.0).timeout.connect(func() -> void:
				one.carry = true
				w.animals._idle(one, Species.DIG, 60.0))
			create_timer(4.0).timeout.connect(func() -> void: w.animals._idle(one, Species.FLAG, 60.0)), true, true)
	if wanted.call("poursuite"):
		one.think = 0.0
		var two = family.members[1]
		aim(Vector3(foot.x + out.x * 3.5, home.tree.foot.y + 0.2, foot.y + out.y * 3.5), 0.0, 5.0, 2.2)
		await sheet("poursuite", [0.4, 0.9, 1.4, 1.9, 2.6, 3.4, 4.2, 5.4], func() -> void:
			put(one, foot + out * 3.0)
			put(two, foot + out * 3.0 + out.orthogonal() * 1.2)
			life.start_chase(one, family))
	root.remove_child(w)
	w.free()
	Essais.effacer("monde-trou-" + kind)
	quit(0)
