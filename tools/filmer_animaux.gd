extends SceneTree
# 0.0.9.23 (#371, demande de l'utilisateur : il n'avait jamais vu le nid, la loge ni les cachettes) : un petit film des
# écureuils et des pics, avec le mode vidéo de Godot (image et son) :
# - une famille d'écureuils et une famille de pics voisines (graine du monde donné, sinon celle du jeu) ;
# - leurs travaux avancés de quelques jours (nid de feuilles : 2 jours, loge du pic : 3 jours, une cachette par jour) :
#   seul le « depuis quand » des travaux recule, comme si les jours avaient passé ;
# - des plans de quelques secondes, chacun avec une courte légende : l'arbre, le nid, un écureuil qui grimpe, les
#   cachettes, le pic qui creuse sa loge, la loge finie (et, si elle est assez près, les écureuils qui s'y installent).
# Le monde n'est jamais enregistré (aucun dossier de sauvegarde) : monde.json est seulement lu.
# Fenêtre hors écran, sans clavier ni souris (jamais capturée) ; le film commence après le chargement (écran noir) :
# la ligne « FILM_DEBUT <image> » dit où couper.
#   & '<Godot>' --path . --position 20000,20000 --resolution 960x540 --fixed-fps 30 --write-movie <film>.avi --script res://tools/filmer_animaux.gd -- [monde.json]
const Species = preload("res://scripts/animals/animal_species.gd")
const DayNight = preload("res://scripts/nature/day_night.gd")
const FPS := 30.0

var w: Node3D
var manager
var camera: Camera3D
var veil: ColorRect
var caption: Label
var squirrels = null
var pics = null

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

# Un plan : « seconds » secondes, la caméra placée à chaque image par « place » (t de 0 à 1).
func shot(text: String, seconds: float, place: Callable) -> void:
	caption.text = text
	var count := int(seconds * FPS)
	for index in range(count):
		place.call(float(index) / float(count))
		await process_frame

func grass(shown: bool) -> void:
	for patch in w.find_children("*Grass*", "GeometryInstance3D", true, false):
		patch.visible = shown

func aim(from: Vector3, at: Vector3) -> void:
	camera.global_position = from
	if (at - from).normalized().abs().y < 0.99:
		camera.look_at(at, Vector3.UP)

# Autour de « center », à « distance » m et « height » m plus haut, d'un angle à l'autre.
func orbit(center: Vector3, distance: float, height: float, from_angle: float, to_angle: float, t: float, look_up := 0.0) -> void:
	var angle := lerpf(from_angle, to_angle, t)
	aim(center + Vector3(cos(angle), 0.0, sin(angle)) * distance + Vector3.UP * height, center + Vector3.UP * look_up)

func _setup_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	veil = ColorRect.new()
	veil.color = Color.BLACK
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(veil)
	caption = Label.new()
	caption.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	caption.offset_top = -48.0
	caption.offset_bottom = -12.0
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 22)
	caption.add_theme_color_override("font_outline_color", Color.BLACK)
	caption.add_theme_constant_override("outline_size", 6)
	layer.add_child(caption)

# Une famille d'écureuils et une de pics voisines (au plus 25 m), près du départ ; mieux : la loge du pic assez près des
# écureuils pour qu'ils s'y installent une fois finie.
func _choose_pair() -> bool:
	var list: Array = manager.by_species.get("ecureuil", []).filter(func(f) -> bool: return not f.placed and f.home.length() < 300.0)
	list.sort_custom(func(a, b) -> bool: return a.home.length() < b.home.length())
	var best := INF
	for s in list.slice(0, 40):
		for p in manager.by_species.get("pic", []):
			var gap: float = p.home.distance_to(s.home)
			if p.placed or gap > 25.0:
				continue
			var score: float = gap + s.home.length() * 0.05
			var loge: Dictionary = manager.pic_loge(p)
			if loge.is_empty():
				continue
			if Vector2(loge.at.x, loge.at.z).distance_to(s.home) <= s.radius + 3.0:
				score -= 30.0
			if score < best:
				best = score
				squirrels = s
				pics = p
	return squirrels != null

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	w = load("res://scenes/world.tscn").instantiate()
	if args.size() > 0:
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
		if data is Dictionary:
			w.terrain_seed = int(data.graine)
			w.generation_options = (data.get("generation", {}) as Dictionary).duplicate(true)
			w.animal_versions = Species.complete(data.get("animaux", {}))
	_setup_overlay()
	root.add_child(w)
	await frames(60)
	w.player.set_physics_process(false)
	# Le personnage du joueur (user://parametres/personnage.json, seulement lu).
	var look: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://parametres/personnage.json"))
	if look is Dictionary:
		w.player.character = str(look.get("character", w.player.character))
		w.player.skin = str(look.get("skin", w.player.skin))
		w.player.body_key = ""
		w.player.sync_body()
	print("PERSONNAGE ", w.player.character, " ; graine ", w.terrain_seed)
	w.day_time = 600.0
	w._update_day(0.0)
	manager = w.animals
	if not _choose_pair():
		push_error("Aucune famille d'écureuils avec des pics à côté")
		quit(1)
		return
	# Le joueur à l'écart des deux (les écureuils fuient à 5 m), la caméra du film à part.
	var middle: Vector2 = (squirrels.home + pics.home) * 0.5
	var side: Vector2 = (pics.home - squirrels.home).orthogonal().normalized() if pics.home.distance_to(squirrels.home) > 0.5 else Vector2.RIGHT
	var stand: Vector2 = middle + side * 13.0
	w.player.global_position = Vector3(stand.x, w.terrain.height_at(stand.x, stand.y) + 0.05, stand.y)
	for child in w.get_children():
		if child is CanvasLayer:
			(child as CanvasLayer).visible = false
	camera = Camera3D.new()
	camera.fov = 55.0
	camera.near = 0.03
	root.add_child(camera)
	camera.current = true
	aim(Vector3(squirrels.home.x, w.terrain.height_at(squirrels.home.x, squirrels.home.y) + 3.0, squirrels.home.y + 6.0), Vector3(squirrels.home.x, w.terrain.height_at(squirrels.home.x, squirrels.home.y), squirrels.home.y))
	var waited := 0
	while waited < 900 and not (squirrels.born and pics.born):
		await process_frame
		waited += 1
	w.finish_terrain()
	await frames(30)
	# Les jours passés : nid fini (2 jours) et 5 cachettes ; loge presque finie (le pic y creuse encore).
	var now: float = manager.minutes_now()
	squirrels.work_from = now - 4.6 * DayNight.DAY
	pics.work_from = now - 2.6 * DayNight.DAY
	await frames(30)
	var den: Dictionary = manager.squirrel_home(squirrels)
	var loge: Dictionary = manager.pic_loge(pics)
	print("ÉCUREUILS %d (%d) au %s, rayon %.1f ; maison %s %s" % [squirrels.id, squirrels.members.size(), squirrels.home, squirrels.radius, den.get("kind", "?"), den.get("at", "?")])
	print("PICS %d (%d) au %s ; loge %s, %.0f %%" % [pics.id, pics.members.size(), pics.home, loge.get("at", "?"), float(loge.get("progress", 0.0)) * 100.0])
	print("CACHETTES %d" % manager.squirrel_caches(squirrels).size())
	# --- Le film. ---
	print("FILM_DEBUT ", Engine.get_frames_drawn())
	veil.visible = false
	var foot: Vector3 = den.tree.foot
	var out := Vector2(den.at.x - foot.x, den.at.z - foot.z)
	var out_angle := out.angle() if out.length() > 0.01 else 0.0
	# 1. L'arbre de la famille, de loin.
	await shot("Une famille d'écureuils et son arbre", 5.0, func(t: float) -> void:
		orbit(foot, 8.0, 2.2, out_angle - 0.6, out_angle + 0.2, t, 1.8))
	# 2. Le nid de feuilles, en haut du tronc.
	var nest_at: Vector3 = den.at
	await shot("Leur nid de feuilles, en haut du tronc (fait en 2 jours)", 6.0, func(t: float) -> void:
		var angle := out_angle + lerpf(-0.3, 0.3, t)
		var distance := lerpf(1.8, 1.1, t)
		aim(nest_at + Vector3(cos(angle), 0.0, sin(angle)) * distance - Vector3.UP * 0.9, nest_at))
	# 3. Un écureuil qui grimpe (calme : il monte, attend, redescend) : posé à 0,8 m du tronc de son nid, côté caméra.
	var climber = squirrels.members[0]
	var start: Vector2 = Vector2(foot.x, foot.z) + Vector2.from_angle(out_angle) * (float(den.tree.radius) + 0.8)
	climber.position = Vector3(start.x, manager._floor(start.x, start.y), start.y)
	manager._idle(climber, Species.WATCH, 30.0)
	await frames(3)
	# Le tronc de son nid (le nœud de l'arbre debout le plus proche du pied) : il y grimpe jusque sous le nid.
	var trunk_node: Node3D = null
	for node in w.get_tree().get_nodes_in_group("trees"):
		if node is Node3D and (trunk_node == null or Vector2(node.global_position.x, node.global_position.z).distance_to(Vector2(foot.x, foot.z)) < Vector2(trunk_node.global_position.x, trunk_node.global_position.z).distance_to(Vector2(foot.x, foot.z))):
			trunk_node = node
	var climbing := trunk_node != null and Vector2(trunk_node.global_position.x, trunk_node.global_position.z).distance_to(Vector2(foot.x, foot.z)) < 1.0
	if climbing:
		climber.tree = trunk_node
		climber.trunk = Vector2(trunk_node.global_position.x, trunk_node.global_position.z)
		climber.climb_phase = 1
		climber.climb_top = maxf(nest_at.y - foot.y - 0.45, 1.0)
		climber.climb_wait = 6.0
		climber.then = Species.WATCH
		climber.then_time = 0.2
		manager._arrive(climber, squirrels)
	print("GRIMPE %s (jusqu'à %.1f m)" % [climbing, climber.climb_top])
	grass(false)
	await shot("Un écureuil grimpe à un tronc (herbe cachée)" if climbing else "Un écureuil (herbe cachée)", 9.0, func(t: float) -> void:
		var at: Vector3 = climber.position
		aim(Vector3(foot.x, at.y, foot.z) + Vector3(cos(out_angle + 0.9), 0.0, sin(out_angle + 0.9)) * 2.0 + Vector3.UP * 0.4, at + Vector3.UP * 0.1))
	# 4. Les cachettes de noisettes au sol (herbe cachée : on les voit mal dedans, même en jouant).
	var caches: Array = manager.squirrel_caches(squirrels).filter(func(c: Dictionary) -> bool: return not c.trunk)
	for index in range(mini(caches.size(), 3)):
		var spot: Vector3 = caches[index].at
		await shot("Cachette de noisettes au sol (une par jour, herbe cachée) : %d noisettes" % int(caches[index].nuts), 2.5, func(t: float) -> void:
			orbit(spot, 0.9, 0.7, 0.3 + index, 0.8 + index, t))
	grass(true)
	# 5. Le pic qui creuse sa loge.
	var hole: Vector3 = loge.at
	var loge_angle := float(loge.angle)
	for animal in pics.members:
		var seat: Array = manager._loge_seat(loge, animal, false)
		animal.position = seat[0]
		animal.heading = seat[1]
		animal.perch_id = str(loge.tree.id)
		manager._idle(animal, Species.PECK if animal.rank == 0 else Species.REST, 30.0)
	await shot("Le pic creuse sa loge en tambourinant (3 jours)", 7.0, func(t: float) -> void:
		var angle := loge_angle + lerpf(-0.5, 0.5, t)
		aim(hole + Vector3(cos(angle), 0.0, sin(angle)) * 1.3 + Vector3.UP * 0.15, hole))
	# 6. La loge finie.
	pics.work_from = now - 4.0 * DayNight.DAY
	for animal in pics.members:
		if animal.rank > 0:
			var seat: Array = manager._loge_seat(manager.pic_loge(pics), animal, false)
			animal.position = seat[0]
			manager._idle(animal, Species.REST, 30.0)
		else:
			manager._pic_fly(animal, manager._tree_point(loge.tree, loge_angle + 2.0, 2.6, manager.PIC_BARK), manager._facing(loge_angle + 2.0), str(loge.tree.id), Species.PECK, 30.0)
	await frames(2)
	await shot("La loge finie : un trou dans le tronc", 5.0, func(t: float) -> void:
		var angle := loge_angle + lerpf(0.3, -0.3, t)
		aim(hole + Vector3(cos(angle), 0.0, sin(angle)) * lerpf(1.6, 0.9, t) + Vector3.UP * 0.1, hole))
	# 7. Assez près des écureuils : ils y habitent (une cachette sur trois dans le tronc).
	var home: Dictionary = manager.squirrel_home(squirrels)
	print("MAISON APRÈS LA LOGE ", home.get("kind", "?"))
	if home.get("kind", "") == "loge":
		await shot("Loge finie tout près : les écureuils y habitent (rien ne se voit encore)", 5.0, func(t: float) -> void:
			orbit(loge.tree.foot, 4.0, 1.2, loge_angle - 0.4, loge_angle + 0.4, t, 1.4))
	caption.text = ""
	print("FILM_FIN ", Engine.get_frames_drawn())
	quit(0)
