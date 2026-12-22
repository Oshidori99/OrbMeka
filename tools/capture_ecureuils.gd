extends SceneTree
# 0.0.9.2 (#324 animaux : la base) : les écureuils du monde vus dans le jeu, pour juger modèles et animations :
# - une planche par animation (repos, guet, marche, saut, mange, dort) : 4 moments de chacune, vus de près, sans
#   l'herbe (cachée le temps des planches : elle est plus haute qu'eux) ;
# - la famille entière à 6 m (taille réelle : 35 cm), puis à 25 m ;
# - les mêmes dessinés en série (modèles figés « Assis » et « Court », ceux du lointain), de près et à 25 m.
# Le joueur reste à 14 m (les écureuils ne fuient pas) ; une caméra à part s'approche. Rien n'est enregistré.
# Fenêtre hors écran, petite, sans clavier ni souris (jamais capturée) :
#   & '<Godot console>' --path . --position 20000,20000 --resolution 480x270 --script res://tools/capture_ecureuils.gd -- <dossier>
# Sans dossier donné : res://.godot/essais/captures/ (tools/essais.gd), jamais dans user://.
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const Species = preload("res://scripts/animals/animal_species.gd")
const SEED := 1864659616
var w: Node3D
var camera: Camera3D
var folder := ""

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

func wait(seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame

func grab() -> Image:
	await process_frame
	await process_frame
	var image: Image = root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image

func grass(shown: bool) -> void:
	for patch in w.find_children("*Grass*", "GeometryInstance3D", true, false):
		patch.visible = shown

func save(image: Image, name: String) -> void:
	image.save_png(folder.path_join(name + ".png"))
	print("CAPTURE ", name)

# La caméra regarde l'animal, de trois quarts face, à « distance » mètres.
func look(animal, distance: float, height: float = 0.22, side: float = 0.6) -> void:
	var forward := Vector3(sin(animal.heading + side), 0.0, cos(animal.heading + side))
	camera.global_position = animal.position + forward * distance + Vector3.UP * height
	camera.look_at(animal.position + Vector3.UP * 0.15, Vector3.UP)

func still(animal, state: int, seconds: float = 600.0) -> void:
	animal.state = state
	animal.time_left = seconds
	animal.speed = 0.0
	animal.fleeing = false
	animal.leaping = false
	animal.startled = false
	animal.detour = false
	animal.hemmed = 0

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() > 0 else Essais.captures()
	DirAccess.make_dir_recursive_absolute(folder)
	w = load("res://scenes/world.tscn").instantiate()
	w.terrain_seed = SEED
	w.generation_options = Generation.defaults()
	root.add_child(w)
	await frames(60)
	w.player.set_physics_process(false)
	w.day_time = 600.0
	w._update_day(0.0)
	var manager = w.animals
	var info: Dictionary = Species.SPECIES.ecureuil
	# La famille la plus proche du centre du monde dont le nid est dégagé (aucun arbre à moins de 2,5 m).
	var family = null
	var best := INF
	for candidate in manager.families:
		var zone := Vector2i(floori(candidate.home.x / 8.0), floori(candidate.home.y / 8.0))
		var clear := true
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				for tree: Dictionary in w.terrain.trees_in_zone(zone + Vector2i(dx, dz)):
					clear = clear and Vector2(tree.x, tree.z).distance_to(candidate.home) >= 2.5
		if clear and candidate.home.length() < best:
			best = candidate.home.length()
			family = candidate
	if family == null:
		push_error("Aucune famille au nid dégagé")
		quit(1)
		return
	var stand: Vector2 = family.home + Vector2(14.0, 0.0)
	w.player.global_position = Vector3(stand.x, w.terrain.height_at(stand.x, stand.y) + 0.05, stand.y)
	await frames(40)
	w.finish_terrain()
	await frames(20)
	camera = Camera3D.new()
	camera.fov = 40.0
	camera.near = 0.03
	root.add_child(camera)
	camera.current = true
	# La caméra tout de suite près d'eux : les animaux se dessinent autour de l'œil (animal_view.gd).
	look(family.members[0], 0.9, 0.3)
	await wait(1.0)
	print("FAMILLE %d : %d membres, centre %s, rayon %.1f m ; animés %d, en série %d" % [family.id, family.members.size(), family.home, family.radius, manager.view.animated_count(), manager.view.series_count()])
	var star = family.members[0]
	# Les autres au nid, au repos, un peu derrière.
	for other in family.members:
		var nest: Vector2 = manager._nest(family, other) + (Vector2(-1.6, 0.0) if other != star else Vector2.ZERO)
		other.position = Vector3(nest.x, w.terrain.height_at(nest.x, nest.y), nest.y)
		other.heading = PI * 0.5
		still(other, Species.REST)
	# --- Une planche par animation : 4 moments. ---
	grass(false)
	var lengths := {"repos": 4.0, "guet": 2.0, "marche": 0.5, "saut": 0.4, "mange": 2.0, "dort": 4.0}
	for state in range(Species.STATE_CLIPS.size()):
		var clip: String = Species.STATE_CLIPS[state]
		var board := Image.create(960, 540, false, Image.FORMAT_RGB8)
		var start := Vector2(family.home.x, family.home.y)
		star.position = Vector3(start.x, w.terrain.height_at(start.x, start.y), start.y)
		star.heading = PI * 0.5
		var moving := state == Species.WALK or state == Species.BOUND
		if moving:
			# Il part vers le joueur (terrain dégagé jusqu'à lui), la caméra le suit.
			manager._go(star, start + Vector2(9.0, 0.0), state, float(info.walk) if state == Species.WALK else float(info.run), Species.REST, 600.0)
			star.think = 600.0
		else:
			still(star, state)
		look(star, 0.9, 0.3)
		await wait(0.6)
		for moment in range(4):
			look(star, 0.9, 0.3)
			var image: Image = await grab()
			image.resize(480, 270, Image.INTERPOLATE_LANCZOS)
			board.blit_rect(image, Rect2i(0, 0, 480, 270), Vector2i(480 * (moment % 2), 270 * (moment / 2)))
			if moving:
				# Entre deux images : un quart de boucle (plus un tour entier), la caméra toujours sur lui.
				var until := Time.get_ticks_msec() + int(float(lengths[clip]) * 1.25 * 1000.0)
				while Time.get_ticks_msec() < until:
					look(star, 0.9, 0.3)
					await process_frame
			else:
				await wait(float(lengths[clip]) * 0.25)
		save(board, "ecureuil_%s" % clip)
		star.think = 0.2
	# --- La famille, dans l'herbe : chacun dans un état, à 6 m puis à 25 m. ---
	grass(true)
	var poses := [Species.WATCH, Species.EAT, Species.REST, Species.SLEEP]
	for index in range(family.members.size()):
		var member = family.members[index]
		var at: Vector2 = family.home + Vector2(0.0, (index - 1.5) * 0.7)
		member.position = Vector3(at.x, w.terrain.height_at(at.x, at.y), at.y)
		member.heading = PI * 0.5 + (index - 1.5) * 0.25
		still(member, poses[index % poses.size()])
	await wait(1.0)
	look(family.members[1], 2.4, 0.5, 0.0)
	save(await grab(), "ecureuil_famille_pres")
	look(family.members[1], 6.0, 1.2, 0.0)
	save(await grab(), "ecureuil_famille_6m")
	look(family.members[1], 25.0, 1.7, 0.0)
	save(await grab(), "ecureuil_famille_25m")
	# --- Les mêmes dessinés en série (modèles du lointain) : deux assis, deux qui courent. ---
	manager.view.max_animated = 0
	manager.view._wait = 0.0
	for index in range(family.members.size()):
		var member = family.members[index]
		if index % 2 == 1:
			manager._go(member, Vector2(member.position.x + 30.0, member.position.z), Species.BOUND, 0.0001, Species.REST, 600.0)
			member.time_left = 600.0
			member.think = 600.0
			member.heading = PI * 0.5
	await wait(0.6)
	print("EN SÉRIE : animés %d, en série %d" % [manager.view.animated_count(), manager.view.series_count()])
	look(family.members[1], 2.4, 0.5, 0.0)
	save(await grab(), "ecureuil_serie_pres")
	look(family.members[1], 25.0, 1.7, 0.0)
	save(await grab(), "ecureuil_serie_25m")
	quit(0)
