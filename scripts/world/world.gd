extends "res://scripts/world/world_survival.gd"
# Le monde, partie 8 sur 8 (la première, world_base.gd, les présente) :
# partie : ouverture, écran de jeu, viser et poser, zones et blocs, sauvegarde, une image de jeu (_process).

func _ready() -> void:
	# 0.0.6 : taille du monde selon sa version de génération.
	Trees.detail_end = tree_detail_end
	base_size = Vector3(base_side(_half_zones()), 1, base_side(_half_zones()))
	build_limit = base_side(_half_zones()) / 2 - 3
	base_zones_low = Vector2i(-_half_zones(), -_half_zones())
	base_zones_high = Vector2i(_half_zones() - 1, _half_zones() - 1)
	_read_creation_date()
	_setup_inputs()
	_setup_environment()
	# 0.0.5.1 : une seule matière pour tous les blocs, couleur portée par les sommets de chaque section.
	TerrainMaterials.density = grass_density
	TerrainMaterials.simple = simple_ground
	TerrainMaterials.grass_range = grass_distance
	block_material = TerrainMaterials.surface()
	block_box = BoxShape3D.new()
	_create_ground()
	# 0.0.6.18 (#175) : modèles d'arbres lus d'avance (en arrière-plan sur PC) pendant que le terrain se prépare.
	if relief and int(generation_options.get("version", 0)) >= 21:
		TreeParts.read_ahead(Trees.FORMS if int(generation_options.get("version", 0)) >= 29 else 1)
	# 0.0.9.51 (optimisation) : ceux des animaux de ce monde aussi (animal_view.gd).
	if relief and not generation_options.is_empty():
		Animals.AnimalView.read_ahead(AnimalSpecies.complete(animal_versions))
	var saved_player := _read_saved_player()
	var start_at := Vector3.ZERO
	if not saved_player.is_empty():
		start_at = Vector3(float(saved_player.position[0]), 0.0, float(saved_player.position[2]))
	_create_terrain(start_at)
	_load_objects()
	_create_ground_items()
	_create_blocks()
	_migrate_step1()
	# Ouverture : zones autour du point d'arrivée chargées tout de suite (ensuite, étalées sur les images).
	var arrival := Vector3i(0, 0, 0)
	if not saved_player.is_empty():
		arrival = Vector3i(floori(saved_player.position[0]), floori(saved_player.position[1]), floori(saved_player.position[2]))
	update_zones(arrival, true)
	player = PlayerScript.new()
	player.name = "Player"
	player.position = spawn_position()
	if is_test_world():
		player.fly_ceiling = TestTerrain.FLY_CEILING
	add_child(player)
	_apply_saved_player(saved_player)
	# 0.0.8 (#171) : vie relue (ancien monde : pleine), dégâts de chute.
	health.load_value(saved_player.get("vie"))
	player.landed.connect(_on_landed)
	# 0.0.8.69 : les sons du jeu : pas (au rythme des jambes), saut, atterrissage, terrain, coups.
	sounds = GameSounds.new()
	add_child(sounds)
	player.stepped.connect(_on_step)
	player.jump_started.connect(_on_jump)
	# 0.0.8.76 : manger (chaque bouchée), prendre ou ranger dans une poche ou le sac.
	player.gesture_impact.connect(_on_hand_impact)
	saved_at = player.position
	# 0.0.7.2 : inventaire relu (ancien monde : vide, sans erreur), dans le mode de jeu du monde.
	inventory.mode = game_mode
	Inventory.current_mode = game_mode
	inventory.from_dict(saved_player.get("inventaire"))
	# 0.0.8.16 (#208) : Carnet de route relu (ancien monde : rien de coché, message du début à montrer).
	notebook.from_array(saved_player.get("carnet", []))
	notebook_seen = bool(saved_player.get("carnet_vu", false))
	# 0.0.8.35 : un monde déjà commencé compte comme ouvert (le rappel n'est que pour les nouveaux mondes).
	notebook_opened = bool(saved_player.get("carnet_ouvert", not saved_player.is_empty()))
	if is_instance_valid(notebook_reminder):
		notebook_reminder.visible = not notebook_opened
	# 0.0.9.9 (#335) : le détecteur d'objets (allumé ou non) et la dernière fabrication choisie.
	var detector: Variant = saved_player.get("detecteur", {})
	if detector is Dictionary:
		var saved_action := str(detector.get("action", ""))
		detector_action = saved_action if ObjectDetector.ROLES.has(saved_action) else ""
		detector_head = str(detector.get("tete", "hache"))
		detector_role = str(detector.get("role", ""))
		if not ObjectDetector.roles(detector_action).has(detector_role):
			detector_role = ""
		detector_on = bool(detector.get("allume", false)) and not detector_action.is_empty()
		# 0.0.9.40 (#391) : l'animal choisi sur la boussole des animaux ("" : tous).
		var followed := str(detector.get("boussole", ""))
		detector_species = followed if AnimalDetector.choices().has(followed) else ""
	brioche_load(saved_player.get("brioche", {}))
	_apply_saved_time(_read_time(saved_player))
	apply_day_light()
	apply_day_sky()
	# 0.0.8.28 (#154) : la carte (world_map.gd) ; les carrés déjà explorés, relus (redessinés peu à peu).
	world_map = WorldMap.new()
	world_map.setup(terrain, _half_zones() * 8.0)
	world_map.cut_trees = cut_trees
	world_map.far_surveys = _map_surveys()
	world_map.from_array(saved_player.get("carte", []))
	# 0.0.8.35 (#252) : les points de repère.
	world_map.waypoints_from_array(saved_player.get("reperes", []))
	inventory.changed.connect(_on_notebook_inventory)
	# 0.0.8.41 : le contenu des sacs posés pleins est enregistré avec les objets du monde.
	inventory.changed.connect(func(): if not Inventory.stored_bags.is_empty(): objects_dirty = true)
	inventory.changed.connect(apply_held)
	inventory.changed.connect(func(): inventory_unsaved = true)
	_create_selection()
	_create_hud()
	_give_carried(saved_player)
	# 0.0.8.2 (#231) : orbes de retour du début (Survie, une fois par monde ; ouvert en Créatif : jamais).
	start_orbs_given = saved_player.get("orbes_depart", false) == true or game_mode != Inventory.SURVIVAL
	give_start_orbs(_carried_waits)
	# 0.0.8.57 (2,5 kg par case de main, 5 kg à deux) : dans une partie d'avant, ce qui ne tient plus dans les mains est
	# posé aux pieds du joueur (rien n'est perdu).
	var spilled := inventory.hands_overflow()
	for value in spilled:
		_drop_units(value, 0)
	if not spilled.is_empty():
		inventory_unsaved = true
		_notify("Mains : 2,5 kg par case, 5 kg à deux. Ce qui était trop lourd est posé à vos pieds.")
		notice_time = 6.0
	apply_held()
	# 0.0.9.2 (#324) : les animaux du monde (familles tirées de la graine, relues de animaux.bin).
	# 0.0.9.3 : les rencontres d'animaux du joueur (joueur.json « animaux »), relues avec les animaux.
	_saved_meetings = saved_player.get("animaux", {})
	_create_animals()
	_warm_shaders()
	# 0.0.7.26 : branches mortes et rejets des colonnes déjà construites (les objets au sol n'existaient pas encore).
	_refresh_sticks()
	_count_opening()
	# 0.1.4 (#260) : tout de suite, pas au premier enregistrement automatique (il peut être réglé sur « jamais »).
	_save_carried()

# 0.1.4 (#260) : « Mettre à jour ce monde » : l'inventaire de l'ancien monde attend dans celui-ci (world_update.gd) ; il est donné à la première ouverture, une
# seule fois : « inventaire_repris », dans joueur.json. Ce qui ne tient pas : aux pieds du joueur.
const WorldUpdate = preload("res://scripts/world/world_update.gd")
var carried_given := false
# Donné, pas encore enregistré en entier.
var _carried_waits := false

func _give_carried(saved_player: Dictionary) -> void:
	carried_given = Store.is_true(saved_player.get(WorldUpdate.GIVEN))
	if not held_file.is_empty():
		return
	var carried := WorldUpdate.waiting(save_folder, saved_player)
	if carried.has("held"):
		held_file = WorldUpdate.CARRIED_FILE
	elif carried.has("error"):
		_notify(carried.error)
		notice_time = 8.0
	elif not carried.is_empty():
		var left := WorldUpdate.give(inventory, carried)
		for each: Array in left:
			_drop_units(each[0], int(each[1]))
		# Le carnet et la fiche des animaux, réunis avec ceux de ce monde ; les rencontres se lisent plus bas (_saved_meetings), dans saved_player.
		var book := WorldUpdate.notebook(carried, saved_player)
		saved_player.merge(book, true)
		notebook.from_array(book.carnet)
		# Ses objets cochent leurs cases sans message : il chasserait celui qui dit ce qui est aux pieds.
		if game_mode == Inventory.SURVIVAL:
			notebook.check_inventory(inventory)
		notebook_seen = book.carnet_vu
		notebook_opened = book.carnet_ouvert
		if is_instance_valid(notebook_reminder):
			notebook_reminder.visible = not notebook_opened
		carried_given = true
		_carried_waits = true
		gift_at = maxf(gift_at, WorldUpdate.gift_time(carried))
		inventory_unsaved = true
		objects_dirty = true
		_notify(WorldUpdate.told(carried, left))
		notice_time = 8.0

# Ce qui est aux pieds d'abord (objets.json), puis le joueur et sa marque, et seulement alors le fichier s'en va : arrêté au milieu, l'inventaire est redonné ; au
# pire, ce qui était tombé est en double, jamais perdu.
func _save_carried() -> bool:
	if not _carried_waits:
		return true
	if save_folder.is_empty() or not held_file.is_empty() or not _follow_folder():
		return false
	settle_all()
	if not _save_objects() or not _write_player():
		return false
	_carried_waits = false
	WorldUpdate.done(save_folder)
	return true

# 0.1.4 (#456) : l'heure et le jour sont au monde, pas au joueur (world_time_file.gd : lesquels comptent).
const TimeFile = preload("res://scripts/world/world_time_file.gd")
# Une copie de sécurité de ce monde a été faite avant que son heure ne passe dans son propre fichier (app.gd). Faux : tout reste comme avant, dans joueur.json.
var time_copied := false
var time_apart := false

func _read_time(saved_player: Dictionary) -> Dictionary:
	if save_id.is_empty() or save_folder.is_empty():
		return TimeFile.part_of(saved_player)
	time_apart = time_copied or not TimeFile.first_time(save_folder)
	var saved := TimeFile.read(save_folder, saved_player)
	if saved.has("held"):
		held_file = TimeFile.FILE
	elif not saved.get("error", "").is_empty():
		_notify(saved.error)
		notice_time = 8.0
	return saved.time

func _apply_saved_time(saved: Dictionary) -> void:
	# 0.0.8.27 (#160) : l'heure relue (ancien monde ou nouveau : 6 h 30 depuis 0.0.9.6.3, 8 h avant).
	# 0.0.9.6.3 : un nouveau monde a un premier jour plus long (DayNight.first_day_sun) ; les mondes déjà commencés non.
	long_first_day = bool(saved.get("premier_jour_long", saved.is_empty()))
	var saved_time: Variant = saved.get("heure", DayNight.START)
	day_time = DayNight.day_wrap(float(saved_time)) if saved_time is float or saved_time is int else DayNight.START
	# 0.0.8.43 : jours passés (la lune).
	var saved_days: Variant = saved.get("jour", 0)
	day_count = maxi(int(saved_days), 0) if saved_days is float or saved_days is int else 0
	# 0.0.8.85 : l'heure normale d'un jour figé (ancien monde : celle de l'horloge).
	var saved_normal: Variant = saved.get("heure_normale", day_time)
	normal_time = DayNight.day_wrap(float(saved_normal)) if saved_normal is float or saved_normal is int else day_time
	var saved_normal_day: Variant = saved.get("jour_normal", day_count)
	normal_day = maxi(int(saved_normal_day), 0) if saved_normal_day is float or saved_normal_day is int else day_count
	_was_frozen = bool(saved.get("jour_fige", false))
	# 0.1.2.3 (#199) : l'écart avec le temps d'origine (heure ou jour réglés ; ancien monde : aucun), jamais avant le jour 1.
	var saved_shift: Variant = saved.get("temps_decale", 0)
	time_shift = int(saved_shift) if (saved_shift is float or saved_shift is int) and is_finite(float(saved_shift)) else 0
	# 0.1.2.4 (#199) : heure figée : l'heure affichée et le temps d'origine sont relus tels quels, l'écart en découle.
	time_held = saved.get("heure_figee", false) == true and not _was_frozen
	if time_held:
		_measure_shift()
	elif _was_frozen:
		time_shift = maxi(time_shift, -floori(normal_day * DayNight.DAY + normal_time))
	else:
		time_shift = mini(time_shift, floori(day_count * DayNight.DAY + day_time))
	if time_shift != 0 and not _was_frozen and not time_held:
		normal_time = origin_time()
		normal_day = origin_day()

# 0.1.3.6 : tout est lu. L'ouverture ne se compte (statistiques.json) que maintenant : si un autre programme tient un fichier (held_file), ce monde ne s'ouvre
# pas, et rien n'a été écrit.
func _count_opening() -> void:
	if animals != null and animals.file_held:
		held_file = Animals.FILE
	if not save_folder.is_empty() and Store.Files.busy(save_folder.path_join(WorldMetadata.STATS_FILE)):
		held_file = WorldMetadata.STATS_FILE
	Store.Files.insist(false)
	if held_file.is_empty():
		world_stats = WorldMetadata.opened(save_folder)

# Relevés du terrain au loin que la carte peut reprendre : aucun dans les tout premiers mondes (sans réglages de génération), où
# le bord des déserts dépend de l'ordre des calculs (terrain_workers.gd _column) : leur carte est calculée comme avant.
func _map_surveys() -> Dictionary:
	return {} if generation_options.is_empty() else far_surveys

# 0.0.7.20 : shaders compilés pendant l'ouverture (surtout sur le Web, qui les compile au premier affichage : à-coup en
# découvrant de l'eau, un rocher ou un arbre d'une autre espèce) : une copie minuscule de chaque sorte de modèle
# (terrain, herbe, eau, rivière, lointain, rochers, plantes, arbres de chaque espèce, faces coupées), collée devant la
# caméra pendant WARM_FRAMES images, puis retirée. Invisible (plus petite qu'un pixel).
const WARM_FRAMES := 3
var warm_node: Node3D

func _warm_shaders() -> void:
	# Seulement en rendu Compatibility (Web, vieux PC) : sur PC (Forward+), Godot prépare déjà les shaders d'avance
	# (mesuré : ici, une image de 0,7 s de plus à l'ouverture, sans rien gagner ensuite).
	if not is_compat() or not is_instance_valid(player) or player.camera == null:
		return
	warm_node = Node3D.new()
	warm_node.name = "Prechauffage"
	warm_node.position = Vector3(0.0, 0.0, -0.5)
	warm_node.scale = Vector3.ONE * 0.0005
	player.camera.add_child(warm_node)
	_warm_collect()
	# Ce qui n'est pas encore autour : arbres de chaque espèce (de près et de loin), faces coupées, eau, rivière.
	if relief and int(generation_options.get("version", 0)) >= 21:
		for kind in range(Trees.FILES.size()):
			for far in [false, true]:
				var tree := MeshInstance3D.new()
				tree.mesh = Trees.mesh(kind, 1, far)
				warm_pending.append(tree)
	var plane := QuadMesh.new()
	for material: Material in [Trees.cut_material(), _water_or_new(), _river_or_new(), FarTerrain.material()]:
		var flat := MeshInstance3D.new()
		flat.mesh = plane
		flat.material_override = material
		warm_pending.append(flat)
	# 0.0.8.11 (rapport Web : gels de 4,5 à 5 s à la première ouverture) : les objets de la série 0.0.8, en main (modèle
	# seul) et au sol (en série) : orbe, fibres, liane, ficelle, têtes, outils ficelés, et une matière simple (mains).
	var simple := StandardMaterial3D.new()
	simple.roughness = 0.7
	var ball := SphereMesh.new()
	ball.material = simple
	for mesh: Mesh in [ball, ReturnOrb.mesh(), Fibers.bundle_mesh(), Fibers.coil_mesh(), Fibers.cord_mesh(), StoneHeads.mesh("hache", 1.0), ToolModels.mesh({"objet": "hache_pierre", "lien": 3, "tours": 4}), ToolModels.mesh({"objet": "pioche_pierre", "lien": 0, "tours": 4})]:
		var held := MeshInstance3D.new()
		held.mesh = mesh
		warm_pending.append(held)
		var series := MultiMesh.new()
		series.transform_format = MultiMesh.TRANSFORM_3D
		series.use_colors = true
		series.mesh = mesh
		series.instance_count = 1
		var lying := MultiMeshInstance3D.new()
		lying.multimesh = series
		warm_pending.append(lying)
	# 0.0.9.2 : les modèles des animaux (animé et en série) : aucun n'est encore là à l'ouverture.
	if animals != null and animals.view != null:
		warm_pending.append_array(animals.view.warm_copies())
	# Lueur des orbes posées (Survie : une près du départ) : chaque matière éclairée par une petite lumière se dessine une
	# fois de plus, avec son propre shader (rendu Compatibility).
	if survival() or not ground_orb_lights().is_empty():
		var glow := OmniLight3D.new()
		glow.name = "LumierePrechauffage"
		glow.omni_range = 0.3
		glow.layers = WARM_LAYER
		glow.position = Vector3(0.0, 0.0, -0.4)
		player.camera.add_child(glow)
		warm_light = glow
	warm_left = WARM_FRAMES
	# 0.0.8.11 (rapport Web : 10 à 15 s pour ouvrir un monde) : derrière l'écran de chargement, la caméra ne dessine que les
	# copies (WARM_LAYER) : plus de monde dessiné pour rien à chaque image (le rendu prenait une bonne part de l'image sur
	# une petite carte graphique), et chaque shader se prépare à son tour au lieu de tous d'un coup à la première image.
	# Le reste (terrain, herbe, plantes, rochers, objets construits entre-temps) : second passage quand la vue est construite.
	if behind_loading:
		warm_waiting_late = true
		loading_cull = true
		player.camera.cull_mask = WARM_LAYER
		if sun_light != null:
			sun_light.layers |= WARM_LAYER

# Couche des copies du préchauffage (seule dessinée derrière l'écran de chargement, rendu Compatibility).
const WARM_LAYER := 1 << 19
var warm_seen := {}
var warm_waiting_late := false
var loading_cull := false
var warm_light: OmniLight3D

func ground_orb_lights() -> Array:
	return ground._orb_lights if is_instance_valid(ground) else []

# Une copie de chaque sorte de modèle du monde pas encore vue (le joueur et ses mains : même cachés).
func _warm_collect() -> void:
	var own: Array = player.find_children("*", "GeometryInstance3D", true, false) if is_instance_valid(player) else []
	for node in find_children("*", "GeometryInstance3D", true, false):
		if is_instance_valid(warm_node) and warm_node.is_ancestor_of(node):
			continue
		var key := _warm_key(node, own.has(node))
		if key.is_empty() or warm_seen.has(key):
			continue
		warm_seen[key] = true
		var copy: GeometryInstance3D = null
		if node is MultiMeshInstance3D and node.multimesh != null and node.multimesh.mesh != null:
			var series := MultiMesh.new()
			series.transform_format = node.multimesh.transform_format
			series.use_colors = node.multimesh.use_colors
			series.use_custom_data = node.multimesh.use_custom_data
			series.mesh = node.multimesh.mesh
			series.instance_count = 1
			copy = MultiMeshInstance3D.new()
			copy.multimesh = series
		elif node is MeshInstance3D and node.mesh != null:
			copy = MeshInstance3D.new()
			copy.mesh = node.mesh
			for surface in range(node.get_surface_override_material_count()):
				copy.set_surface_override_material(surface, node.get_surface_override_material(surface))
		if copy == null:
			continue
		copy.material_override = node.material_override
		copy.cast_shadow = node.cast_shadow
		warm_pending.append(copy)

# Sorte de modèle : format de ses sommets et matières (une copie suffit pour chaque sorte).
func _warm_key(node: GeometryInstance3D, even_hidden := false) -> String:
	var mesh: Mesh = null
	if node is MultiMeshInstance3D and node.multimesh != null:
		mesh = node.multimesh.mesh
	elif node is MeshInstance3D:
		mesh = node.mesh
	if mesh == null or not (even_hidden or node.is_visible_in_tree()):
		return ""
	var parts := [node.get_class(), node.material_override.get_instance_id() if node.material_override != null else 0]
	for surface in range(mesh.get_surface_count()):
		var material: Material = node.get_surface_override_material(surface) if node is MeshInstance3D and surface < node.get_surface_override_material_count() else null
		if material == null:
			material = mesh.surface_get_material(surface)
		var format: int = mesh.surface_get_format(surface) if mesh is ArrayMesh else 0
		parts.append([format, material.get_instance_id() if material != null else 0])
	return str(parts)

func _end_warm() -> void:
	# Monde montré : la caméra dessine de nouveau tout.
	if loading_cull and not behind_loading:
		loading_cull = false
		if is_instance_valid(player) and player.camera != null:
			player.camera.cull_mask = ALL_LAYERS
		if sun_light != null:
			sun_light.layers &= ~WARM_LAYER
		_restore_warm_shadows()
	# 0.0.7.24 : quelques copies par image (WARM_PER_FRAME) : la compilation des shaders étalée (mesures Web : 11 et 8 s
	# figées d'un coup à la première ouverture).
	if not warm_pending.is_empty():
		if not is_instance_valid(warm_node):
			warm_pending.clear()
			return
		var count := 1 if get_process_delta_time() > WARM_SLOW_FRAME else WARM_PER_FRAME
		for index in range(mini(count, warm_pending.size())):
			var copy: GeometryInstance3D = warm_pending.pop_front()
			copy.layers = WARM_LAYER
			warm_node.add_child(copy)
		return
	# 0.0.8.11 : second passage, quand les colonnes, leurs arbres et leurs détails sont construits (ou le monde déjà montré).
	if warm_waiting_late:
		if behind_loading and not (terrain_queue.is_empty() and tree_queue.is_empty() and detail_queue.is_empty()):
			return
		warm_waiting_late = false
		if is_instance_valid(warm_node):
			_warm_collect()
			warm_left = WARM_FRAMES
		return
	if warm_left <= 0:
		return
	warm_left -= 1
	if warm_left == 0:
		# 0.0.8.11 (rapport Web : gels de 4 à 20 s) : toutes les copies encore une fois, ombres du soleil dans l'autre état
		# (activées si elles sont coupées, coupées sinon) : changer les ombres en jeu ne prépare plus rien d'un coup. Seulement
		# derrière l'écran de chargement (rien ne se voit).
		if not warm_flipped and loading_cull and sun_light != null and is_instance_valid(warm_node):
			warm_flipped = true
			warm_shadows_changed = true
			if shadow_quality == "off":
				sun_light.shadow_enabled = true
				sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
				sun_light.directional_shadow_max_distance = SHADOW_DISTANCES.near
			else:
				sun_light.shadow_enabled = false
			for child in warm_node.get_children():
				warm_node.remove_child(child)
				warm_pending.append(child)
			warm_left = WARM_FRAMES
			return
		_restore_warm_shadows()
		if is_instance_valid(warm_node):
			warm_node.queue_free()
		warm_node = null
		if is_instance_valid(warm_light):
			warm_light.queue_free()
		warm_light = null

var warm_flipped := false
var warm_shadows_changed := false

func _restore_warm_shadows() -> void:
	if warm_shadows_changed:
		warm_shadows_changed = false
		set_shadows(shadow_quality)

const WARM_PER_FRAME := 4
# 0.0.8.11 : après une image lente (un shader préparé pour la première fois : jusqu'à plusieurs secondes sur le Web), une
# seule copie à la fois.
const WARM_SLOW_FRAME := 0.2
var warm_pending: Array = []

# Ouverture prête (écran de chargement, app.gd) : shaders préparés, colonnes autour construites, arbres créés.
func opening_progress(near_only: bool = false) -> float:
	# 0.0.7.25 : toute la vue proche construite (mesures Web : 10 à 15 s saccadées juste après l'arrivée quand l'écran se
	# retirait à 3 × 3 colonnes), arbres, herbe et plantes faits, shaders préparés, lointain fait.
	# 0.0.7.34 (demande de l'utilisateur : le chargement était long après 81 %) : near_only (PC) : seulement les colonnes à
	# NEAR_REVEAL_ZONES zones au plus, leurs arbres, herbe et plantes, et les shaders ; le reste se construit en jouant.
	# 0.1.4.1 (#373) : 5 × 5 zones (avant : 9 × 9), sans attendre le lointain : une brume les cache (arrival.gd) ; en plus : les grottes
	# autour de celui qui était sous terre, et ce qui serait calculé d'un coup à la première image (_settle_in).
	var columns := _ground_share(near_only)
	var warm := 1.0 if warm_pending.is_empty() and warm_left <= 0 and not warm_waiting_late else (0.5 if warm_pending.is_empty() else 0.0)
	var details_left := tree_queue.size() + detail_queue.size()
	if near_only:
		details_left = tree_queue.filter(func(entry): return _ring(entry[0]) <= NEAR_REVEAL_ZONES).size() + detail_queue.filter(func(column): return _ring(column) <= NEAR_REVEAL_ZONES).size()
	var details := 1.0 if details_left == 0 else 0.5
	# Toute la vue (Web) : le lointain (horizon) prêt avant de montrer le monde.
	var far := 1.0 if near_only or far_queue.is_empty() else 0.5
	# 0.0.9.54 (optimisation) : et l'inventaire, la fabrication et le carnet préparés d'avance (world_items.gd _step_ui_prewarm).
	var screens := 1.0 if ui_prewarm_left == 0 else 0.9
	var settled := 1.0 if _settled_in else 0.95
	return (columns * 0.6 + warm * 0.15 + details * 0.15 + far * 0.1) * screens * settled

# Part des zones voulues dont le sol est construit.
func _ground_share(near_only: bool) -> float:
	var built := 0
	var wanted := 0
	for column: Vector2i in _near_columns() if near_only else shown_columns.keys():
		wanted += 1
		if built_columns.has(column):
			built += 1
	return built / float(maxi(wanted, 1))

# Zones affichées, à NEAR_REVEAL_ZONES au plus : sans parcourir toute la vue (4225 zones au plus) trois fois par image de la barre.
func _near_columns() -> Array:
	var near := []
	for x in range(-NEAR_REVEAL_ZONES, NEAR_REVEAL_ZONES + 1):
		for z in range(-NEAR_REVEAL_ZONES, NEAR_REVEAL_ZONES + 1):
			if shown_columns.has(view_center + Vector2i(x, z)):
				near.append(view_center + Vector2i(x, z))
	return near

# 0.1.4.1 (#408) : pour la barre (scripts/menus/loading_progress.gd) : l'étape en cours et sa part faite, d'après ce qui reste dans les files.
var _most_left := 1
var _most_warm := 1

func opening_stage(near_only: bool) -> Array:
	var ground := _ground_share(near_only)
	if ground < 1.0:
		return [LoadingProgress.GROUND, ground]
	if not _settled_in:
		return [LoadingProgress.ARRIVAL, 0.0]
	var left := _near_left() if near_only else tree_queue.size() + detail_queue.size() + far_queue.size()
	_most_left = maxi(_most_left, left)
	_most_warm = maxi(_most_warm, warm_pending.size())
	var warm_done := 1.0 if warm_pending.is_empty() and warm_left <= 0 and not warm_waiting_late else 1.0 - (warm_pending.size() + 1.0) / (_most_warm + 1.0)
	# Trois écrans à préparer, puis UI_PREWARM_FRAMES images à dessiner ; à la dernière, il ne reste plus rien à faire.
	var images := 3.0 + UI_PREWARM_FRAMES
	var screens := (images - ui_prewarm_left + 1.0 if ui_prewarm_left >= 0 else float(ui_prewarm_step)) / images
	return [LoadingProgress.DETAILS, minf((1.0 - left / float(_most_left)) * 0.5 + warm_done * 0.2 + minf(screens, 1.0) * 0.3, 1.0)]

# --- 0.1.4.1 (#373, demande de l'utilisateur) : tant que la barre n'est pas finie, rien ne bouge ---
# L'arbre est en pause (app.gd, _open_behind_loading) : ni joueur, ni animaux, ni objets, ni eau, ni heure, ni temps de jeu, ni sons. app.gd appelle ceci à
# chaque image : construire, préparer, et rien d'autre.
var _settled_in := false

func step_opening(delta: float) -> void:
	if not is_instance_valid(player):
		return
	frame_usec = lerpf(frame_usec, maxf(delta * 1_000_000.0 - last_work_usec, 1000.0), 0.1)
	_end_warm()
	_step_ui_prewarm()
	process_zone_queue()
	_update_collisions()
	var work_at := Time.get_ticks_usec()
	_process_background_work()
	last_work_usec = Time.get_ticks_usec() - work_at
	if perf_on:
		_perf("travail_de_fond", work_at)
	# Ce qui est posé près du joueur, sur le sol dessiné (comme en jeu).
	_settle_objects()
	_update_pebble_blocks()
	_warm_models()
	# Le sol est là : avant les arbres et l'herbe, pour que cette image, la plus longue, ne soit pas la dernière (#408).
	if not _settled_in and _ground_share(true) >= 1.0 and _caves_left().is_empty():
		_settled_in = true
		_settle_in()

# Zones proches (NEAR_REVEAL_ZONES) pas encore finies : sol, puis arbres, herbe et plantes.
func _near_left() -> int:
	var left := 0
	for column: Vector2i in terrain_queue:
		if _ring(column) <= NEAR_REVEAL_ZONES:
			left += 1
	for entry: Array in tree_queue:
		if _ring(entry[0]) <= NEAR_REVEAL_ZONES:
			left += 1
	for column: Vector2i in detail_queue:
		if _ring(column) <= NEAR_REVEAL_ZONES:
			left += 1
	return left

# Ce que la première image de jeu ferait d'un coup, ou montrerait en train de changer : la lumière là où il est (une grotte s'assombrit en 5 s), l'eau
# au-dessus de sa tête, les animaux d'autour, chacun là où il était.
func _settle_in() -> void:
	var at := Time.get_ticks_usec()
	_sky_target = sky_visible_share(player.camera.global_position)
	sky_open = _sky_target
	_update_underwater()
	apply_day_light()
	_update_animals(0.0)
	if animals != null:
		animals.place()
	if perf_on:
		_perf("arrivee", at)

# Zones de grotte à une zone au plus du joueur, s'il est sous terre : son sol, ses murs et son plafond. Vide au soleil : le sol y est déjà.
func _caves_left() -> Array:
	if cave_queue.is_empty() or not is_instance_valid(player) or player.position.y > terrain.height_at(player.position.x, player.position.z) - 2.0:
		return []
	var here := Vector3i((player.position / SmoothTerrain.ZONE_SIZE).floor())
	return cave_queue.filter(func(zone: Vector3i) -> bool: return maxi(maxi(absi(zone.x - here.x), absi(zone.z - here.z)), absi(zone.y - here.y)) <= 1 and not terrain_pieces.has(zone))

# Le reste arrive pendant qu'il joue (arrival.gd) : d'abord là où il regarde, la brume devant.
func _begin_arrival() -> void:
	# Seulement à l'ouverture d'un coup : en jeu, le lointain ne prend pas deux fois son temps.
	far_opening = false
	arrival = Arrival.new(self)
	if arrival.is_done():
		arrival = null
	_update_fog()

func _step_arrival(delta: float) -> void:
	if arrival == null:
		return
	if not arrival.step(delta, fog_reach()):
		arrival = null
	_update_fog()

const MapUI = preload("res://scripts/world/map_ui.gd")
const CrashSign = preload("res://scripts/diagnostic/crash_sign.gd")
const ItemIcons = preload("res://scripts/items/item_icons.gd")
var tree_detail_end := Trees.DETAIL_END
# 0.0.8.11 (rapport Web : 10 à 15 s pour ouvrir un monde) : 80 ms par image sur le Web aussi (avant 40) : la caméra n'y
# dessine plus le monde derrière l'écran (préchauffage), chaque image en moins est du temps gagné ; la barre avance
# encore une dizaine de fois par seconde.
const LOADING_WORK_USEC := 80000
# 0.1.4.1 (#408) : sur PC, des images plus courtes (avant : 80 ms) pour que la barre avance sans saut.
const LOADING_WORK_PC_USEC := 33000
# Gestes de terrain (0.0.5.8, pinceaux en 0.0.5.9). Clic gauche : creuser ; clic droit : le pinceau
# choisi avec B + T (poser, aplanir, lisser). Taille (B + molette) : 1/8, 1/4 ou 1/2 bloc, soit 1, 2 ou
# 4 sous-cellules de 50 cm ; aplanir et lisser agissent autour, sur 50 cm, 1 m ou 1,5 m.
# 0.0.8.3 (demande de l'utilisateur) : « Manger » au bout de la ligne du clic droit (EAT_BRUSH).
const BRUSH_NAMES := ["Poser", "Aplanir", "Lisser", "Manger"]
# Matières qu'on peut poser. 0.0.7.2 : plus pierre, calcaire, pierre sombre et silex (inventaire, Matériaux naturels) ;
# 0.0.7.6 : plus le gravier (oublié en 0.0.7.3) : toutes les matières de l'inventaire se posent.
const PLACEABLE := [0, 2, SmoothTerrain.CLAY, SmoothTerrain.MUD, SmoothTerrain.STONE, SmoothTerrain.LIMESTONE, SmoothTerrain.DARK_STONE, SmoothTerrain.FLINT, SmoothTerrain.GRAVEL]

func begin_destination() -> void:
	destination_time = DESTINATION_SECONDS
	show_choice("Objets récupérés : %s (molette pour changer ; la croix : automatique)" % inventory.destination_name())
	if is_instance_valid(inventory_ui):
		inventory_ui.show_destination_choice(true)

func _step_destination(delta: float) -> void:
	if destination_time > 0.0:
		destination_time -= delta
		if destination_time <= 0.0:
			show_choice("Objets récupérés : %s" % inventory.destination_name())
			if is_instance_valid(inventory_ui):
				inventory_ui.show_destination_choice(false)
	if inventory.destination_missed:
		inventory.destination_missed = false
		if not inventory.destination().is_empty():
			_notify("Case choisie pour les objets récupérés (%s) : %s. Rangé ailleurs." % [inventory.destination_name(), inventory.destination_refusal_text()])
const NOTEBOOK_REMINDER := "C : carnet de route"


# --- 0.0.7.8 : anneau de chargement, abattre et couper les arbres (demande de l'utilisateur) ---
const ProgressRing = preload("res://scripts/items/progress_ring.gd")

# Message quand rien n'a pu être pris (inventory.add_to_selected).
func _refused_message(reason: String, value: Dictionary) -> String:
	match reason:
		"occupee":
			return "Case choisie occupée : choisissez une case vide (molette ou chiffres)."
		"lourd":
			# 0.0.8.78 (demande de l'utilisateur) : de combien c'est trop lourd, et ce que porte l'endroit. Plus lourd que
			# les deux mains : la règle des mains (aucun endroit ne le prendrait) ; sinon, le dernier endroit essayé.
			if Inventory.stack_weight(value) > Inventory.HANDS_LIMIT + 0.001:
				return Inventory.weight_text(value, 0.0, Inventory.HANDS_LIMIT, "Les mains portent %s au plus à deux (plus lourd : à couper)")
			var precise: String = inventory.heavy_text(value)
			if not precise.is_empty():
				return precise
			return "Trop lourd (%s) : 2,5 kg par case de main, 5 kg à deux (plus lourd : à couper), 1 kg dans les poches." % Inventory.format_weight(Inventory.unit_weight(value))
		# 0.0.7.19 : volume et nombre.
		"encombrant":
			var first: Dictionary = value.pile[-1] if value.has("pile") and not value.pile.is_empty() else value
			return "Trop encombrant (%s) : 1,5 L par main, 3 L à deux mains, 0,5 L dans les poches." % Inventory.format_volume(Inventory.instance_volume(value.get("objet", ""), first))
		"prises":
			return "Mains prises (%s) : posez ou rangez ce que tient l'une d'elles." % Inventory.item_name(value)
		"nombre":
			return Inventory.count_rule(value)
		# 0.0.8.21 (#207) : ce qui passe entre les mailles du sac.
		"mailles":
			return "%s passe entre les mailles du sac : gardez-le en main ou en poche." % Inventory.item_name(value)
		# 0.0.9.8 (#337) : le feu de camp, seulement dans les mains.
		"mains":
			return "%s : seulement dans les mains, et elles sont prises." % Inventory.item_name(value)
	return "Inventaire plein." if game_mode == Inventory.CREATIVE else ("Mains, poches et sacs pleins." if inventory.bag_worn(0) else "Mains et poches pleines.")

# 0.0.8.19 : en Créatif, ce que vise la molette dans le monde (objet du catalogue, illimité) ; {} si rien.
# --- 0.0.8.25 (#140) : affichage de ce qu'on regarde ---
# En haut au centre, le nom de ce qu'on vise à portée : arbre (et sa pièce, couché, sans feuilles), objet au sol (tas de
# feuilles : combien), caillou, rocher, plante, matière du sol. Recalculé LOOKED_EVERY s (léger : une visée par fois).
const LOOKED_EVERY := 0.15

func _update_looked(delta: float) -> void:
	if not is_instance_valid(looked_label):
		return
	_looked_wait -= delta
	if _looked_wait > 0.0:
		return
	_looked_wait = LOOKED_EVERY
	var busy: bool = inventory_open or crafting_open or notebook_open or death_open or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
	var target: Dictionary = {} if busy else player.get_target()
	looked_label.text = "" if busy else looked_text(target)
	if is_instance_valid(looked_icon):
		var id := "" if looked_label.text.is_empty() else looked_item(target)
		looked_icon.texture = ItemIcons.texture(id) if not id.is_empty() else null
		# 0.0.9.3 : un animal visé : son portrait.
		if not looked_label.text.is_empty() and id.is_empty():
			var seen := aimed_animal(target)
			if not seen.is_empty():
				looked_icon.texture = animal_portrait(seen.family.species)
		looked_icon.visible = looked_icon.texture != null
	# 0.0.9.9 (#335) : infos du bois visé et marque du détecteur.
	var value: Dictionary = {} if looked_label.text.is_empty() else looked_value(target)
	if is_instance_valid(looked_info):
		looked_info.text = ObjectDetector.wood_info(value)
		looked_info.visible = not looked_info.text.is_empty()
	var verdict: Dictionary = ObjectDetector.judge(detector_action, detector_head, value, detector_role) if detector_on else {}
	if is_instance_valid(looked_mark):
		looked_mark.visible = not verdict.is_empty()
		if not verdict.is_empty():
			looked_mark.set_ok(bool(verdict.ok))
	if is_instance_valid(looked_reason):
		looked_reason.text = "" if verdict.is_empty() or verdict.ok else str(verdict.raison)
		looked_reason.visible = not looked_reason.text.is_empty()

# 0.0.9.9 (#335) : l'objet que donnerait ce qu'on vise (à plat) : un objet au sol tel qu'il est, un caillou, un rejet
# debout (comme cassé), une branche d'arbre (le bois qu'on aurait en la cassant là où l'on vise ; couchée : sa pièce
# entière) ; {} sinon (animal, sol, plante…). Une branche d'arbre est gardée en mémoire (même visée : même bois).
var _looked_wood_cache: Dictionary = {}

func looked_value(hit: Dictionary) -> Dictionary:
	if not is_instance_valid(player) or not aimed_animal(hit).is_empty():
		return {}
	var shoot := shoot_in_aim(hit)
	if shoot != null:
		return shoot_item(shoot.get_meta("shoot"))
	var wood := aimed_wood(hit)
	if not wood.is_empty():
		return _aimed_wood_value(wood)
	if hit.is_empty() or not is_instance_valid(hit.get("collider")):
		return {}
	if player.camera.global_position.distance_to(hit.position) > player.break_reach + 0.01:
		return {}
	var collider: Node = hit.collider
	if collider.is_in_group("ground_items"):
		var index: int = ground.index_of(collider)
		if index < 0:
			return {}
		var item: Dictionary = ground.entries[index].item
		return Inventory.flat(str(item.get("objet", "")), item.pile[-1]) if item.has("pile") and item.pile is Array and not item.pile.is_empty() else item
	if collider.is_in_group("pebbles") and collider.has_meta("pebble"):
		return {"objet": PEBBLE_ITEMS[clampi(int(collider.get_meta("look", 0)), 0, 2)], "taille": int(collider.get_meta("pebble").x)}
	return {}

func _aimed_wood_value(aim: Dictionary) -> Dictionary:
	var tree: Node3D = aim.tree
	var part := int(tree.get_meta("part", 0))
	var key := "%s/%d/%d/%d/%d" % [str(tree.get_meta("id", "")), part, int(aim.piece), roundi(float(aim.t) * 20.0), _cuts_of(tree).size()]
	if _looked_wood_cache.has(key):
		return _looked_wood_cache[key]
	var kind := int(tree.get_meta("kind", 0))
	var size := int(tree.get_meta("size", 3))
	var form := int(tree.get_meta("form", 0))
	var value := {}
	if _tree_is_lying(tree):
		for each: Array in _part_wood_items(tree, part):
			if int(each[2]) == int(aim.piece):
				value = each[0]
	else:
		var piece: Dictionary = TreeParts.skeleton(kind, size, form).pieces[int(aim.piece)]
		var spans: Dictionary = TreeParts.assignment(kind, size, form, _cuts_of(tree)).ranges[part]
		var span: Vector2 = spans.get(int(aim.piece), Vector2(0.0, float(piece.length)))
		var low := clampf(float(aim.t), span.x, span.y)
		var scale := tree.scale.x
		var length := (span.y - low) * scale
		if length >= MIN_WOOD_PIECE:
			var ends := wood_ends(piece, low, span.y)
			var big := ends.x * scale
			var small := ends.y * scale
			var thickness := maxf(big, small)
			var rng := RandomNumberGenerator.new()
			rng.seed = 1
			value = Inventory.wood_piece("tronc" if thickness >= 0.04 else "branche", kind, (big + small) * 50.0, length, rng, Inventory.tree_wood(str(tree.get_meta("id", "")), kind))
			value.epaisseur = snappedf(thickness * 100.0, 0.1)
			value.fin = snappedf(maxf(minf(big, small) * 100.0, WOOD_TIP_CM), 0.1)
	if _looked_wood_cache.size() > 64:
		_looked_wood_cache.clear()
	_looked_wood_cache[key] = value
	return value

# 0.1.1.3 (signalé par l'utilisateur) : matières du sol sans objet à prendre : leur nom quand on les vise.
const BARE_GROUND_NAMES := {SmoothTerrain.SNOW: "Neige", SmoothTerrain.COAL: "Charbon", SmoothTerrain.MOTHER_ROCK: "Roche-mère (incassable)"}

func _seen_ground_kind(hit: Dictionary) -> int:
	return seen_kind_for(dig_center(hit), seen_kind(hit.position - hit.normal * 0.1))

func looked_text(hit: Dictionary) -> String:
	if not is_instance_valid(player):
		return ""
	# 0.0.9.2 : un animal devant ce qu'on vise : son nom.
	var seen := aimed_animal(hit)
	if not seen.is_empty():
		return str(seen.name)
	# 0.0.9.11 (#189) : une cachette d'écureuil.
	var cache := aimed_cache(hit)
	if not cache.is_empty():
		return "Cachette d'écureuil%s (%d noisettes)" % [" dans le tronc" if cache.trunk else "", int(cache.nuts)]
	# 0.0.9.8 (#340) : un rejet visé (même tout près du tronc) : son nom, pas celui du noisetier.
	if shoot_in_aim(hit) != null:
		return "Rejet de noisetier"
	var wood := aimed_wood(hit)
	if not wood.is_empty():
		var tree: Node3D = wood.tree
		var kind := int(tree.get_meta("kind", 0))
		var piece: Dictionary = TreeParts.skeleton(kind, int(tree.get_meta("size", 3)), int(tree.get_meta("form", 0))).pieces[int(wood.piece)]
		var name: String = Trees.KIND_NAMES[clampi(kind, 0, 3)].capitalize()
		var what := ("tige" if kind == Trees.HAZEL else "tronc") if piece.root else "branche"
		var state := ""
		if _tree_is_lying(tree):
			state = ", couché" + (", sans feuilles" if _stripped(tree) else "")
		return "%s (%s%s)" % [name, what, state]
	if hit.is_empty() or not is_instance_valid(hit.get("collider")):
		return ""
	if player.camera.global_position.distance_to(hit.position) > player.break_reach + 0.01:
		return ""
	var collider: Node = hit.collider
	if collider.is_in_group("ground_items"):
		var index: int = ground.index_of(collider)
		if index < 0:
			return ""
		var item: Dictionary = ground.entries[index].item
		# 0.1.4 (#515) : un tas de matière aussi dit combien de poignées il a.
		if item.get("objet", "") == "feuilles" or int(item.get("tas", 1)) > 1:
			return "%s (%d)" % [Inventory.item_name(item), int(item.get("tas", 1))]
		return Inventory.item_name(item)
	if collider.is_in_group("pebbles"):
		return "Caillou"
	if collider.is_in_group("rocks"):
		return "Rocher"
	var copy := aimed_copy(hit)
	if not copy.is_empty():
		return Inventory.item_name(copy)
	return BARE_GROUND_NAMES.get(_seen_ground_kind(hit), "") if collider.is_in_group("ground") else ""

# 0.0.8.35 : l'objet dont on montre l'image à côté du nom de ce qu'on vise (ItemIcons) ; "" sans image.
func looked_item(hit: Dictionary) -> String:
	# 0.0.9.2 : un animal visé n'est pas un objet (0.0.9.3 : son portrait, _update_looked).
	if not aimed_animal(hit).is_empty():
		return ""
	if shoot_in_aim(hit) != null:
		return "branche"
	var wood := aimed_wood(hit)
	if not wood.is_empty():
		var tree: Node3D = wood.tree
		var piece: Dictionary = TreeParts.skeleton(int(tree.get_meta("kind", 0)), int(tree.get_meta("size", 3)), int(tree.get_meta("form", 0))).pieces[int(wood.piece)]
		return "tronc" if piece.root else "branche"
	if hit.is_empty() or not is_instance_valid(hit.get("collider")):
		return ""
	var collider: Node = hit.collider
	if collider.is_in_group("ground_items"):
		var index: int = ground.index_of(collider)
		return str(ground.entries[index].item.get("objet", "")) if index >= 0 else ""
	if collider.is_in_group("pebbles"):
		return PEBBLE_ITEMS[clampi(int(collider.get_meta("look", 0)), 0, 2)]
	return str(aimed_copy(hit).get("objet", ""))

func aimed_copy(hit: Dictionary) -> Dictionary:
	if hit.is_empty() or not is_instance_valid(hit.get("collider")) or not is_instance_valid(player):
		return {}
	if player.camera.global_position.distance_to(hit.position) > player.break_reach + 0.01:
		return {}
	var plant := aimed_plant(hit)
	if not plant.is_empty():
		return Inventory.catalog_item(PLANT_ITEMS[clampi(int(plant.plant.plante), 0, 2)])
	var collider: Node = hit.collider
	if collider.is_in_group("trees") and collider.has_meta("kind"):
		return Inventory.catalog_item("tronc:%d" % clampi(int(collider.get_meta("kind")), 0, 3))
	if collider.is_in_group("rocks"):
		return Inventory.catalog_item("pierre")
	if not collider.is_in_group("ground"):
		return {}
	if not aimed_grass(hit).is_empty():
		return Inventory.catalog_item(TURF_ITEM)
	var kind := _seen_ground_kind(hit)
	var id: String = {SmoothTerrain.SAND: "sable", SmoothTerrain.DIRT: "terre", SmoothTerrain.CLAY: "argile", SmoothTerrain.MUD: "boue", SmoothTerrain.GRAVEL: "gravier", SmoothTerrain.NEEDLES: "terre", SmoothTerrain.STONE: "pierre", SmoothTerrain.LIMESTONE: "calcaire", SmoothTerrain.DARK_STONE: "pierre_sombre", SmoothTerrain.FLINT: "silex"}.get(kind if kind >= 0 else SmoothTerrain.DIRT, "")
	return Inventory.catalog_item(id) if not id.is_empty() else {}


# Apparition au centre de la case X 0, Z 0, pieds posés sur le sol.
# 0.1.2.2 (#427) : sur le sol réel, au-dessus de ce qu'on a construit là (avant : à la hauteur du début ; dans la matière, on
# tombait jusqu'à la Roche-mère), au fond d'un trou creusé là, ou à la surface s'il est plein d'eau. Le corps (32 cm autour)
# doit tenir entier : la plus haute des 9 colonnes de 50 cm qu'il touche.
func spawn_position() -> Vector3:
	var top := -INF
	for x in range(3):
		for z in range(3):
			top = maxf(top, terrain.column_top(Vector2i(x, z), build_height() + 5.0))
	for cell: Vector3i in blocks:
		if cell.x == 0 and cell.z == 0:
			top = maxf(top, cell.y + 1)
	return Vector3(0.5, maxf(top, water_surface(Vector2(0.5, 0.5)) - 1.2) + 0.01, 0.5)

# Coordonnées affichées : case des pieds, en blocs. Y = hauteur des pieds au-dessus du sol plat
# (0.0.3.22 ; Y 1 au sol avant) : Y 0 au sol, Y 2 sur 2 blocs empilés.
func player_coordinates() -> Vector3i:
	var feet: Vector3 = player.position
	return Vector3i(floori(feet.x), floori(feet.y + 0.001), floori(feet.z))

# Textes communs (0.0.3.22) : mêmes repères que les coordonnées affichées, pour Comment jouer,
# Informations du monde (F3) et Accueil → Informations.
const COORDINATES_NOTE := WorldBasics.COORDINATES_NOTE

func _create_blocks() -> void:
	pass

# Blocs de départ (aucun depuis 0.0.5.5), rangés par zone.
# Il ne change pas avec le découpage : même graine, même monde. Seules les différences sont enregistrées.
func _generate_block(cell: Vector3i, kind: int) -> void:
	if generated.has(cell) or generated.size() >= MAX_BLOCKS:
		return
	generated[cell] = kind
	var zone := Zones.zone_of(cell)
	if not generated_by_zone.has(zone):
		generated_by_zone[zone] = []
	generated_by_zone[zone].append(cell)

# Le temps du monde (0.1.4, #456 : à part du joueur).
func time_data() -> Dictionary:
	return {
		# 0.0.8.27 (#160) : l'heure du jour (minutes).
		"heure": _saved_minutes(day_time),
		# 0.0.8.43 : jours passés (la lune).
		"jour": day_count,
		# 0.0.9.6.3 : premier jour plus long (nouveaux mondes seulement).
		"premier_jour_long": long_first_day,
		# 0.0.8.85 : jour figé : l'heure et le jour normaux (repris quand le temps repart).
		# 0.1.2.5 (#432) : _was_frozen : « Toujours le jour » enlevé en pause, le temps n'est pas encore reparti : à l'ouverture, il repart d'elle.
		"heure_normale": _saved_minutes(normal_time), "jour_normal": normal_day, "jour_fige": _was_frozen or day_cycle == "day",
		# 0.1.2.3 (#199) : heure ou jour réglés : minutes d'écart avec le temps d'origine.
		"temps_decale": time_shift,
		# 0.1.2.4 (#199) : l'heure était figée (« Toujours le jour » passe avant).
		"heure_figee": time_held and can_set_time()}

# joueur.json garde aussi l'heure du monde, pour une version du jeu plus ancienne (TimeFile.save).
func player_data() -> Dictionary:
	# 0.0.8.1 (#205) : enregistré pendant l'écran de mort (on quitte, on met en pause) : déjà réapparu, au départ, vie pleine.
	var at: Vector3 = spawn_position() if death_open else player.position
	return {"format": Store.FORMAT, "position": [at.x, at.y, at.z],
		"regard_horizontal": player.rotation.y, "regard_vertical": player.camera.rotation.x,
		# 0.0.7.2 : inventaire (Survie et Créatif), barre d'objets et case en main.
		"inventaire": inventory.to_dict(),
		# 0.0.8 (#171) : points de vie (Survie).
		"vie": Health.MAX if death_open else health.value,
		# 0.0.8.2 (#231) : orbes de retour du début déjà données (ou monde ouvert en Créatif : jamais).
		"orbes_depart": start_orbs_given,
		# 0.0.8.16 (#208) : Carnet de route : cases et étapes cochées, message du début déjà montré.
		"carnet": notebook.to_array(), "carnet_vu": notebook_seen, "carnet_ouvert": notebook_opened,
		# 0.0.9.9 (#335) : le détecteur d'objets et la dernière fabrication choisie (O + F).
		"detecteur": {"action": detector_action, "tete": detector_head, "role": detector_role, "allume": detector_on, "boussole": detector_species},
		# 0.0.9.10 (#60) : petites tapes sur les célestes, éclairs de Brioche céleste, dernier cadeau de Brioche.
		"brioche": brioche_save(),
		# 0.0.9.58 : quitté en plein vol (Créatif) : on y revient.
		"vole": player.flying and game_mode == Inventory.CREATIVE and not death_open,
		# 0.0.8.28 (#154) : les carrés de la carte explorés.
		"carte": world_map.to_array() if world_map != null else [],
		# 0.0.8.35 (#252) : les points de repère.
		"reperes": world_map.waypoints_to_array() if world_map != null else [],
		# 0.0.9.3 (#324) : les animaux rencontrés, par espèce (vus, approchés, nourris ; touchés, caressés : plus tard).
		"animaux": animals.meetings_to_data() if animals != null else (_saved_meetings.duplicate(true) if _saved_meetings is Dictionary else {})}.merged(time_data()).merged({WorldUpdate.GIVEN: true} if carried_given else {})

# Au dixième, sans jamais passer à la minute suivante (23 h 59 et 58 s devenait 0 h, un jour en arrière).
static func _saved_minutes(minutes: float) -> float:
	return minf(snappedf(minutes, 0.1), floorf(minutes) + 0.9)

func _read_saved_player() -> Dictionary:
	if save_folder.is_empty():
		return {}
	var saved := Store.read_json(save_folder.path_join(Store.PLAYER_FILE), Store.valid_player)
	if saved.has("error"):
		_notify(saved.error)
		notice_time = 8.0
	elif saved.has("held"):
		held_file = Store.PLAYER_FILE
	return saved.get("data", {})

func _go_to_start() -> void:
	player.actions.cancel()
	# 0.1.2.2 (#427) : les blocs du départ (anciens mondes), lus même si on revient de loin.
	for zone: Vector3i in zone_files:
		if zone.x == 0 and zone.z == 0:
			load_zone(zone)
	player.position = spawn_position()
	player.velocity = Vector3.ZERO
	player.airborne = false
	_build_around_now()

# 0.0.8.11 (rapport Web : après « Revenir au point de départ », quelques secondes de relief simplifié seul, sans arbres ni
# rochers) : la vue suit tout de suite, et les 3 × 3 colonnes autour du joueur sont construites aussitôt, avec leurs
# arbres, leur herbe et leurs plantes ; le reste par la file, comme en marchant.
func _build_around_now() -> void:
	if not is_inside_tree() or not is_instance_valid(player):
		return
	_spread_step(true)
	var center := Vector2i(floori(player.position.x / SmoothTerrain.ZONE_SIZE), floori(player.position.z / SmoothTerrain.ZONE_SIZE))
	update_terrain_view(false, center)
	var near := {}
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var column := center + Vector2i(dx, dz)
			near[column] = true
			if shown_columns.has(column) and not built_columns.has(column):
				terrain_queue.erase(column)
				column_height_rows.erase(column)
				_show_column(column)
	var others: Array = []
	for entry: Array in tree_queue:
		if near.has(entry[0]) and built_columns.has(entry[0]):
			_make_column_tree(entry[0], entry[1])
		else:
			others.append(entry)
	tree_queue = others
	_rebuild_dirty_series()
	for column: Vector2i in near:
		if detail_queue.has(column):
			detail_queue.erase(column)
			_rebuild_lawn_tile(column)
			_show_column_plants(column)
	# 0.1.4.1 (#373) : emmené loin d'un coup (retour au départ, près de Nekoshi) : la même brume qu'à l'arrivée dans le monde.
	if not behind_loading and player.is_inside_tree():
		_begin_arrival()

# 0.0.8.1 (#188) : Créatif : revenir au point de départ (touche H par défaut, ou bouton de la pause).
func go_home() -> bool:
	if game_mode != Inventory.CREATIVE:
		_notify("En Survie : l'orbe de retour en main, clic droit maintenu.")
		return false
	_go_to_start()
	_notify("Retour au point de départ.")
	return true

func _apply_saved_player(data: Dictionary) -> void:
	if data.is_empty():
		return
	player.position = Vector3(float(data.position[0]), float(data.position[1]), float(data.position[2]))
	player.rotation.y = float(data.regard_horizontal)
	player.camera.rotation.x = clampf(float(data.regard_vertical), deg_to_rad(-89.0), deg_to_rad(89.0))
	player.flying = data.get("vole", false) == true and game_mode == Inventory.CREATIVE

# Migration de l'étape 1 (0.0.5) : zones/modifications.json réparti en fichiers de zone ;
# l'ancien fichier est gardé (renommé) une fois toutes les zones écrites.
func _migrate_step1() -> void:
	if save_folder.is_empty() or not held_file.is_empty() or not FileAccess.file_exists(save_folder.path_join(Store.CHANGES_FILE)):
		return
	var old := Store.read_json(save_folder.path_join(Store.CHANGES_FILE), Store.valid_changes)
	if old.has("error"):
		_notify(old.error)
		notice_time = 8.0
	elif old.has("held"):
		held_file = Store.CHANGES_FILE
	if not old.has("data"):
		return
	var by_zone := {}
	for entry in old.data.poses + old.data.casses:
		var cell := Vector3i(int(entry[0]), int(entry[1]), int(entry[2]))
		var zone := Zones.zone_of(cell)
		if not by_zone.has(zone):
			by_zone[zone] = [[], []]
		if entry.size() == 4:
			by_zone[zone][0].append([cell.x, cell.y, cell.z, int(entry[3])])
		else:
			by_zone[zone][1].append([cell.x, cell.y, cell.z])
	for zone: Vector3i in by_zone:
		if not Zones.write_zone(save_folder.path_join(Zones.zone_file(zone)), Zones.zone_data(zone, by_zone[zone][0], by_zone[zone][1])):
			_notify("Conversion en zones impossible : l'ancien fichier est gardé.")
			return
		zone_files[zone] = true
	DirAccess.rename_absolute(ProjectSettings.globalize_path(save_folder.path_join(Store.CHANGES_FILE)), ProjectSettings.globalize_path(save_folder.path_join(Zones.STEP1_KEPT)))

# Zones voulues autour d'une case : distance de chargement en zones, dans les limites de construction.
func wanted_zones(center: Vector3i) -> Dictionary:
	var result := {}
	var here := Zones.zone_of(center)
	var low := Zones.zone_of(Vector3i(-build_limit, 0, -build_limit))
	var high := Zones.zone_of(Vector3i(build_limit, build_height() - 1, build_limit))
	for x in range(maxi(low.x, here.x - load_distance), mini(high.x, here.x + load_distance) + 1):
		for y in range(maxi(low.y, here.y - load_distance), mini(high.y, here.y + load_distance) + 1):
			for z in range(maxi(low.z, here.z - load_distance), mini(high.z, here.z + load_distance) + 1):
				result[Vector3i(x, y, z)] = true
	return result

# Met en file les zones à charger (les plus proches d'abord) et à décharger ; now : tout de suite.
func update_zones(center: Vector3i, now: bool = false) -> void:
	zone_center = Zones.zone_of(center)
	# 0.0.6.18 (#175) : mêmes zones que wanted_zones, comparées à leurs bornes (avant : un dictionnaire de 1 500 zones refait
	# et filtré à chaque zone traversée, plus de 3 ms en vol).
	var here := Zones.zone_of(center)
	var limit_low := Zones.zone_of(Vector3i(-build_limit, 0, -build_limit))
	var limit_high := Zones.zone_of(Vector3i(build_limit, build_height() - 1, build_limit))
	var low := Vector3i(maxi(limit_low.x, here.x - load_distance), maxi(limit_low.y, here.y - load_distance), maxi(limit_low.z, here.z - load_distance))
	var high := Vector3i(mini(limit_high.x, here.x + load_distance), mini(limit_high.y, here.y + load_distance), mini(limit_high.z, here.z + load_distance))
	zone_queue = zone_queue.filter(func(item: Array): return item[0] == "section")
	for zone: Vector3i in loaded_zones:
		if zone.x < low.x or zone.y < low.y or zone.z < low.z or zone.x > high.x or zone.y > high.y or zone.z > high.z:
			zone_queue.append(["unload", zone])
	var missing: Array = []
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			for z in range(low.z, high.z + 1):
				var zone := Vector3i(x, y, z)
				if not loaded_zones.has(zone):
					missing.append(zone)
	missing.sort_custom(func(a: Vector3i, b: Vector3i): return (a - zone_center).length_squared() < (b - zone_center).length_squared())
	for zone in missing:
		zone_queue.append(["load", zone])
	if now:
		while not zone_queue.is_empty():
			_run_queue_item(zone_queue.pop_front())

# Travail étalé : quelques zones ou sections par image, dans un budget de temps.
func process_zone_queue(budget_usec: int = 3000, max_items: int = -1) -> void:
	var started := Time.get_ticks_usec()
	var done := 0
	while not zone_queue.is_empty() and Time.get_ticks_usec() - started < budget_usec and done != max_items:
		done += 1
		_run_queue_item(zone_queue.pop_front())

func _run_queue_item(item: Array) -> void:
	if item[0] == "load":
		load_zone(item[1])
	elif item[0] == "unload":
		unload_zone(item[1])
	elif loaded_zones.has(Zones.zone_of(item[1] * Zones.SECTION_SIZE)):
		rebuild_section(item[1])

func load_zone(zone: Vector3i) -> void:
	if loaded_zones.has(zone):
		return
	var started := Time.get_ticks_usec()
	var saved := {}
	# 0.0.6.18 (#175) : fichiers de zone connus depuis l'ouverture (avant : deux vérifications sur le disque par zone chargée).
	if zone_files.has(zone):
		if followed_frame != Engine.get_process_frames() and (_folder_there or Time.get_ticks_msec() >= _folder_again):
			followed_frame = Engine.get_process_frames()
			_folder_there = _follow_folder()
			_folder_again = Time.get_ticks_msec() + 500
		# 0.1.4 : dossier introuvable : la zone attend, elle sera redemandée. Chargée sans ses changements, elle les écraserait une fois le dossier revenu.
		if not _folder_there and is_instance_valid(player):
			return
		saved = Zones.read_zone(save_folder.path_join(Zones.zone_file(zone)))
		# 0.1.3.6 : tenue par un autre programme : pas chargée, elle sera redemandée (update_zones) ; à l'ouverture (pas encore de joueur), le monde ne s'ouvre pas.
		if saved.has("held"):
			if not is_instance_valid(player):
				held_file = Zones.zone_file(zone)
			return
	for cell: Vector3i in generated_by_zone.get(zone, []):
		blocks[cell] = generated[cell]
	if zone_files.has(zone):
		if saved.has("data"):
			for entry in saved.data.casses:
				blocks.erase(Vector3i(entry[0], entry[1], entry[2]))
			for entry in saved.data.poses:
				blocks[Vector3i(entry[0], entry[1], entry[2])] = entry[3]
		elif saved.has("error"):
			_notify(saved.error)
			notice_time = 8.0
	loaded_zones[zone] = true
	# Zone vide (ni terrain ni fichier) : rien à afficher, le cas le plus courant en hauteur.
	if generated_by_zone.has(zone) or zone_files.has(zone):
		for section in Zones.zone_sections(zone):
			rebuild_section(section)
	last_zone_load_ms = (Time.get_ticks_usec() - started) / 1000.0

func unload_zone(zone: Vector3i) -> void:
	if not loaded_zones.has(zone):
		return
	# 0.1.3.6 : pas enregistrée (fichier tenu, disque plein) : elle reste en mémoire, avec ses changements, jusqu'au prochain essai.
	# 0.1.4 (#197) : sans sauvegarde automatique, pareil jusqu'à celle du joueur : une zone enregistrée seule n'irait pas avec le reste.
	if dirty_zones.has(zone) and (not _saves_alone() or not _save_zone(zone)):
		return
	for cell: Vector3i in blocks.keys():
		if Zones.zone_of(cell) == zone:
			blocks.erase(cell)
	loaded_zones.erase(zone)
	for section in Zones.zone_sections(zone):
		if sections.has(section):
			sections[section].free()
			sections.erase(section)
	# Les faces des zones voisines cachées par celle-ci réapparaissent (0.0.6.18 : rien à refaire sans aucun bloc).
	for face in Zones.FACES if not blocks.is_empty() else []:
		if loaded_zones.has(zone + face[0]):
			for section in Zones.zone_sections(zone + face[0]):
				zone_queue.append(["section", section])

func rebuild_section(section: Vector3i) -> void:
	var started := Time.get_ticks_usec()
	if sections.has(section):
		sections[section].free()
		sections.erase(section)
	var body := Zones.build_section(blocks, section, BLOCK_COLORS, block_material, block_box)
	if body != null:
		add_child(body)
		sections[section] = body
	last_section_ms = (Time.get_ticks_usec() - started) / 1000.0

func section_body(cell: Vector3i) -> StaticBody3D:
	return sections.get(Zones.section_of(cell))

func _zone_changes(zone: Vector3i) -> Array:
	var placed: Array = []
	var removed: Array = []
	for cell: Vector3i in blocks:
		if Zones.zone_of(cell) == zone and generated.get(cell, -1) != blocks[cell]:
			placed.append([cell.x, cell.y, cell.z, blocks[cell]])
	for cell: Vector3i in generated_by_zone.get(zone, []):
		if not blocks.has(cell):
			removed.append([cell.x, cell.y, cell.z])
	return [placed, removed]

# Une zone revenue au terrain de la graine n'a plus de fichier.
func _save_zone(zone: Vector3i) -> bool:
	if saves != null:
		saves.settle()
	if save_folder.is_empty():
		dirty_zones.erase(zone)
		return true
	# Un autre monde a pu prendre sa place dans l'explorateur : regardé à chaque écriture.
	if not _follow_folder():
		return false
	var path := save_folder.path_join(Zones.zone_file(zone))
	# 0.0.5.8 : même fichier pour les blocs et le terrain ; zone de blocs pas chargée : ses blocs sont relus.
	var changes := [[], []]
	if loaded_zones.has(zone):
		changes = _zone_changes(zone)
	else:
		var saved := Zones.read_zone(path)
		# 0.1.3.6 : tenue par un autre programme : récrite maintenant, elle perdrait ses blocs ; elle attend le prochain enregistrement.
		if saved.has("held"):
			return false
		if saved.has("data"):
			changes = [saved.data.poses, saved.data.casses]
	var dense := terrain.zone_entries(zone)
	var ok := true
	if changes[0].is_empty() and changes[1].is_empty() and dense.is_empty():
		# Son .tmp aussi, s'il en reste un : seul, il reviendrait à la prochaine ouverture (world_store.gd : put_back).
		for file: String in [path + ".tmp", path]:
			if ok and FileAccess.file_exists(file):
				ok = DirAccess.remove_absolute(ProjectSettings.globalize_path(file)) == OK
		if ok:
			zone_files.erase(zone)
	else:
		ok = Zones.write_zone(path, Zones.zone_data(zone, changes[0], changes[1], dense))
		if ok:
			zone_files[zone] = true
	if ok:
		dirty_zones.erase(zone)
		terrain_dirty.erase(zone)
	return ok

# 0.1.4 (#196) : les sauvegardes de cette partie (données par app.gd) ; null : pas ici (dossier OrbMeka, monde de test, essais).
const Saves = preload("res://scripts/world/session_saves.gd")
var saves: RefCounted
# Quand ce monde a été enregistré pour la dernière fois (heure universelle) ; 0 : pas encore dans cette partie.
var saved_instant := 0.0
# Secondes jouées dans cette partie, sans le temps passé dans les menus ; et combien au dernier enregistrement.
var played := 0.0
var saved_played := 0.0
var _point_time := 0.0
# Le joueur choisit une sauvegarde où revenir (app.gd : show_page) : le jeu peut continuer derrière, aucune nouvelle ne vient chasser celles qu'il voit.
var saves_wait := false

# Sur le Web, un onglet se ferme sans prévenir : un changement s'enregistre toujours aussitôt.
func _instant_saves() -> bool:
	return OS.has_feature("web") or web_save_test

# 0.1.4 (#197) : ce monde s'enregistre-t-il sans que le joueur le demande ?
func _saves_alone() -> bool:
	return autosave_mode != "off" or _instant_saves()

# D'où vient l'enregistrement qui arrive tout seul. Web : la plupart ne sont pas des sauvegardes où revenir (une par changement), seulement une toutes les
# autosave_minutes. PC : avant l'heure, c'est un très grand geste (world_terrain.gd).
func _due_kind() -> String:
	if autosave_mode != "off" and _point_time >= autosave_seconds() and not saves_wait:
		return Saves.AUTO
	return "" if _instant_saves() else Saves.PASSING

# Web : la sauvegarde se copie par petits bouts, une image après l'autre (PC : dans un fil à part).
const SAVES_USEC := 2000
func _pump_saves() -> void:
	if saves != null:
		saves.pump(SAVES_USEC)

# Au retour aux mondes, à la pause, à la fermeture et toutes les autosave_minutes : joueur et zones modifiées.

# 0.0.7.23 : sur le Web, aussi WEB_SAVE_DELAY s après un changement (arbre coupé, terrain, objet, inventaire), une fois
# que plus rien ne tombe : le navigateur recopie ses fichiers dans son stockage un peu après coup ; enregistré seulement en
# fermant l'onglet, le dernier changement pouvait être perdu (mesures Web du 17.11.2026 : un arbre coupé revenu debout).
const WEB_SAVE_DELAY := 0.5
const WEB_MOVE_SAVE := 8.0
var saved_at := Vector3.ZERO
var unsaved_time := 0.0
const FALL_SAVE_WAIT := 45.0

func _save_due(delta: float) -> bool:
	# 0.0.9.58 : un animal battu finit de s'éteindre (1,6 s) avant l'enregistrement automatique.
	# 0.1.3.11 : enregistrer finit d'un coup ce qui tombe encore (settle_all) : 6 s d'arrêt pour un mur de sable de 2048 sous-cellules. On attend
	# qu'il soit tombé, FALL_SAVE_WAIT secondes de plus au plus.
	# 0.1.4 (#196, #197) : réglé par le joueur, ou jamais ; la sauvegarde d'avant se copie encore (très gros monde) : à l'image suivante.
	if autosave_mode != "off" and not saves_wait and autosave_time >= autosave_seconds() + (0.0 if terrain.unstable.is_empty() else FALL_SAVE_WAIT):
		return (animals == null or not animals.fading()) and (saves == null or not saves.busy())
	if not _instant_saves():
		return false
	# 0.0.7.25 (mesures Web) : aussi le terrain creusé ou posé (terrain_dirty, oublié avant : un trou perdu même 10 s après),
	# et la place du joueur dès qu'il a bougé de WEB_MOVE_SAVE mètres.
	var moved: bool = is_instance_valid(player) and player.global_position.distance_to(saved_at) > WEB_MOVE_SAVE
	if objects_dirty or not dirty_zones.is_empty() or not terrain_dirty.is_empty() or inventory_unsaved or moved:
		unsaved_time += delta
		# 0.0.7.24 : 0,5 s (avant 2 s : une coupe perdue en rechargeant tout de suite, mesures Web) ; un arbre qui tombe
		# n'attend plus (il est enregistré couché) ; le sable qui coule, si (l'enregistrement le poserait d'un coup).
		return unsaved_time >= WEB_SAVE_DELAY and terrain.unstable.is_empty() and (animals == null or not animals.fading())
	unsaved_time = 0.0
	return false

# Introuvable : cherché de nouveau deux fois par seconde au plus.
var _folder_there := true
var _folder_again := 0

# 0.1.3.4 (#441) : ce monde a pu être déplacé ou renommé dans l'explorateur pendant la partie : le retrouver par son identifiant, au lieu de refaire
# un dossier vide à l'ancienne place. Faux : introuvable, rien n'est écrit.
func _follow_folder() -> bool:
	if save_id.is_empty() or str(Folders.read(save_folder.path_join(Store.BASE_FILE)).get("id", "")) == save_id:
		return true
	var data := Folders.data_of(save_folder)
	var found: Array = Folders.scan(data).worlds.filter(func(each: Dictionary) -> bool: return str(each.base.get("id", "")) == save_id)
	# 0.1.4 : celui où cette partie s'est écrite en dernier, jamais une copie d'avant faite par le joueur.
	if saves != null:
		found = found.filter(func(each: Dictionary) -> bool: return saves.is_mine(Folders.worlds_root(data).path_join(each.path)))
	if found.size() == 1:
		save_folder = Folders.worlds_root(data).path_join(found[0].path)
		return true
	# 0.1.4 : copié, puis bougé : rien ne dit lequel est celui de cette partie. Écrire dans l'autre abîmerait la copie du joueur.
	if found.size() > 1:
		save_error = "Deux dossiers sont ce même monde : remettre celui où tu joues à sa place, « %s ». La partie n'est pas enregistrée." % Folders.inside(data, save_folder)
		_notify(save_error)
		notice_time = 8.0
		return false
	# Toujours là, sans son monde.json (effacé ou abîmé à la main) : c'est bien lui.
	if Folders.is_world(save_folder) and not Folders.read(save_folder.path_join(Store.BASE_FILE)).has("id"):
		return true
	save_error = "Le dossier de ce monde est introuvable : le remettre dans « mondes ». La partie n'est pas enregistrée."
	_notify(save_error)
	notice_time = 8.0
	return false

# Tests : comme sur le Web.
var web_save_test := false

func _write_player() -> bool:
	var ok := TimeFile.save(save_folder, player_data(), time_apart)
	if saves != null:
		saves.folder = save_folder
		saves.written()
	return ok

# kind (0.1.4, #196) : une sauvegarde de la partie, où « Quitter sans sauvegarder » peut revenir (session_saves.gd : AUTO, PASSING, ASKED) ; "" : seulement
# l'enregistrement (Web, à chaque changement ; le monde se ferme).
func save_now(kind := "") -> bool:
	autosave_time = 0.0
	unsaved_time = 0.0
	inventory_unsaved = false
	# 0.1.3.6 : un de ses fichiers n'a pas pu être lu : ce monde n'est pas ouvert (held_file), rien ne s'écrit.
	if save_folder.is_empty() or not held_file.is_empty() or not is_instance_valid(player):
		return true
	if saves != null:
		saves.settle()
	if not _follow_folder():
		return false
	saved_at = player.global_position
	# 0.0.5.11 : ce qui tombe encore est posé à sa place avant d'enregistrer.
	settle_all()
	if animals != null:
		animals.finish_defeated()
	# 0.1.4 (#260) : pas encore enregistré à l'ouverture (disque plein…) : dans son ordre à lui.
	var given := _save_carried()
	# 0.1.4 (#456) : l'heure à part, avant lui.
	var ok := given and _write_player()
	world_stats.temps_de_jeu = float(world_stats.get("temps_de_jeu", 0.0)) + played_since_save
	played_since_save = 0.0
	ok = WorldMetadata.write_stats(save_folder, world_stats) and ok
	# 0.0.5.19 : rochers minés.
	ok = _save_objects() and ok
	# 0.0.6.6 : eau (niveaux des lacs, eau libre), seulement si elle a bougé.
	if flowing != null:
		ok = flowing.save(save_folder) and ok
	# 0.0.9.2 : animaux (seulement les familles déjà simulées, si elles ont bougé).
	if animals != null:
		ok = animals.save(save_folder) and ok
	for zone: Vector3i in dirty_zones.keys():
		if loaded_zones.has(zone) and not _save_zone(zone):
			ok = false
	for zone: Vector3i in terrain_dirty.keys():
		if not _save_zone(zone):
			ok = false
	save_error = "" if ok else "Sauvegarde impossible : regarde s'il reste de la place sur le disque."
	if ok:
		CrashSign.saved()
		# Web : l'enregistrement de chaque changement n'est pas une sauvegarde où revenir.
		if saves == null or not kind.is_empty():
			saved_instant = Time.get_unix_time_from_system()
			saved_played = played
		if saves != null and not kind.is_empty():
			saves.point(kind, played)
			_point_time = 0.0
	else:
		_notify(save_error)
	return ok

func add_block(cell: Vector3i, kind: int) -> bool:
	if blocks.has(cell) or blocks.size() >= MAX_BLOCKS:
		return false
	if kind < 0 or kind >= BLOCK_COLORS.size():
		return false
	blocks[cell] = kind
	for section in Zones.touched_sections(cell):
		rebuild_section(section)
	return true

# 0.0.5.8 : clic gauche : creuser le terrain lisse (les blocs posés avant restent, sans casse ni pose).
func break_target(hit: Dictionary) -> bool:
	# 0.0.8.9 : modes « arracher » et « récupérer des objets » : l'herbe visée s'arrache (step_weed), on ne creuse pas.
	if is_instance_valid(player) and player.left_mode in [1, 3] and not aimed_grass(hit).is_empty():
		return false
	# 0.0.6.9 : les arbres ne se coupent pas (série 0.0.6).
	if not hit.is_empty() and is_instance_valid(hit.get("collider")) and hit.collider.is_in_group("trees"):
		return false
	# 0.0.7.14 (l'utilisateur : « quand j'essaie de casser des troncs, parfois ça creuse ») : bois au sol visé, ou branche
	# devant le sol visé : on casse (step_chop), on ne creuse jamais.
	if _ground_wood(hit) >= 0 or not aimed_wood(hit).is_empty():
		return false
	# 0.0.7.17 : prendre une poignée : step_gather. 0.0.9.47 : « Frapper » ne casse rien non plus.
	if player.left_mode in [Brush.MATTER, Brush.STRIKE]:
		return false
	# 0.0.7.27 (#217) : en Créatif, les mains cassent tout, comme la pioche.
	var pickaxe: bool = player.selected_type == PICKAXE or not survival()
	var body: Node = hit.collider if not hit.is_empty() and is_instance_valid(hit.get("collider")) else null
	# 0.0.5.19 : un rocher se mine. 0.0.6.3 : un caillou se casse en 1 à 3 coups selon sa taille.
	# 0.0.7.28 : en Survie, en maintenant le clic (step_dig), à la main ou avec la pioche en pierre.
	if body != null and (body.is_in_group("pebbles") or body.is_in_group("rocks")):
		if not pickaxe or not _valid_hit(hit, player.break_reach):
			return false
		var pieces: bool = player.gesture.get("matiere", true)
		return strike_pebble(body, false, pieces) if body.is_in_group("pebbles") else mine_rock(body, hit, pieces)
	# 0.0.8.107 : un objet au sol (pas du bois) ne se casse pas : il se ramasse.
	if body != null and body.is_in_group("ground_items"):
		if player.left_mode != Brush.TAKE:
			_notify("Un objet se ramasse avec R, ou d'un clic court.")
		return false
	# 0.0.7.17 : ramasser, arracher : le terrain ne se creuse pas.
	if player.left_mode == Brush.TAKE or (player.left_mode == Brush.PULL and survival()):
		return false
	# 0.0.7.27 (#217) : en Survie, le sol se creuse en maintenant le clic (step_dig, durée selon la matière) ; le clic seul dit
	# seulement pourquoi rien ne se passe.
	if not pickaxe:
		if _aimed_ground(hit, player.break_reach):
			var taken := gesture_taken(hit)
			if taken.now.is_empty():
				_notify(taken.why if not taken.why.is_empty() else "Rien à creuser ici.")
		return false
	# 0.0.6 : pierre visée : pierre sombre et silex, 2 coups. 0.1.2.6 (#370) : trop grand, ou rien à prendre : on dit pourquoi (sculpt).
	var stone := not hit.is_empty() and terrain.is_stone(dig_center(hit))
	if stone and _aimed_ground(hit, player.break_reach) and not gesture_taken(hit).now.is_empty():
		return _strike_stone(dig_center(hit), hit.position, hit.normal)
	var done := sculpt(hit, false)
	if done:
		_debris(hit.position, Color("#6f6b66") if stone else Color("#6b4a2e"))
	return done

# Legacy domain operation for saved-data/constraint regression tests; not player input.
func _edit_break_target(hit: Dictionary) -> bool:
	if not _valid_hit(hit, player.break_reach):
		return false
	var collider: Node = hit.collider
	if not collider.is_in_group("blocks"):
		_notify("Le sol est indestructible. Visez un bloc.")
		return false
	var cell := hit_cell(hit)
	if not blocks.has(cell):
		return false
	blocks.erase(cell)
	_changed(cell)
	return true

# Case du bloc visé : juste derrière la face touchée (ou « cell » donné par une visée simulée).
static func hit_cell(hit: Dictionary) -> Vector3i:
	if hit.has("cell"):
		return hit.cell
	var point: Vector3 = hit.position - hit.normal * 0.02
	return Vector3i(floori(point.x), floori(point.y), floori(point.z))

# Clic droit : le pinceau choisi (B + T), avec la matière choisie (sable ou terre) et la taille (B + molette).
func place_target(hit: Dictionary, kind: int) -> bool:
	if not hit.is_empty() and is_instance_valid(hit.get("collider")) and hit.collider.is_in_group("trees"):
		return false
	# 0.0.8.3 : clic droit « Manger » : il ne pose jamais rien.
	if player.brush == EAT_BRUSH:
		return false
	# 0.0.8.15 (#239) : une plante en main se plante, une motte de gazon se pose (l'herbe repousse).
	var held_form: String = Inventory.ITEMS.get(inventory.held().get("objet", ""), {}).get("forme", "")
	if player.brush == 0 and held_form == "plante":
		return plant_held(hit)
	if player.brush == 0 and held_form == "gazon":
		return lay_turf(hit)
	# 0.0.7.4 : un objet en main (caillou, éclat…) se pose au sol là où l'on vise.
	if player.brush == 0 and Inventory.is_object(inventory.held()):
		return put_down_held(hit)
	# 0.0.7.2 : poser seulement ce qu'on a en main (barre d'objets) ; aplanir et lisser n'ajoutent pas de matière.
	if player.brush == 0 and not kind in PLACEABLE:
		_notify("Rien à poser : prenez une matière en main (inventaire : I)." if game_mode == Inventory.CREATIVE else "Rien à poser en main.")
		return false
	var cells: int = SIZE_CELLS[player.brush_size]
	match player.brush:
		1:
			return flatten(hit, cells)
		2:
			return smooth(hit, cells)
	# 0.1.3.11 (#439) : une forme choisie dans le pinceau, avec la même règle : une poignée par sous-cellule posée (place_shape).
	if places_shape():
		return place_shape(hit, kind)
	# 0.0.7.3 : en Survie, poser utilise ce qu'on tient (une poignée par sous-cellule) ; en Créatif, illimité.
	var limit := -1
	if game_mode == Inventory.SURVIVAL:
		limit = Inventory.count(inventory.held())
		cells = mini(cells, limit)
		if cells <= 0:
			_notify("Rien à poser en main.")
			return false
	# 0.0.7.32 : les joints sous la terre posée sur un rocher comptent aussi (une poignée chacun).
	var done := sculpt(hit, true, kind, cells, limit)
	if done and game_mode == Inventory.SURVIVAL:
		inventory.use_held(last_gesture_points)
	return done

func _edit_place_target(hit: Dictionary, kind: int) -> bool:
	if not _valid_hit(hit, player.place_reach):
		return false
	var point: Vector3 = hit.position + hit.normal * 0.02
	var cell := Vector3i(floori(point.x), floori(point.y), floori(point.z))
	if cell.y < 0 or cell.y >= build_height() or absi(cell.x) > build_limit or absi(cell.z) > build_limit:
		_notify("Limite de construction atteinte.")
		return false
	if player.overlaps_cell(cell):
		_notify("Reculez un peu pour poser ce bloc.")
		return false
	if blocks.size() >= MAX_BLOCKS:
		_notify("Limite de 1200 blocs atteinte : cassez-en quelques-uns.")
		return false
	if not add_block(cell, kind):
		return false
	dirty_zones[Zones.zone_of(cell)] = true
	return true

# --- 0.0.8.100 (#311, demande de l'utilisateur) : contour de visée ---
# Ce que le geste va toucher (creuser, récupérer, poser), à la taille du geste (B + molette) : un trait blanc fin et un fond
# translucide teinté selon le geste (orange : creuser ou casser, vert : récupérer, bleu : poser). Version légère : un seul
# contour réutilisé, refait seulement quand la visée, la taille ou le geste changent (aim_key).
# 0.0.8.103 : part de la teinte sur la surface visée (l'utilisateur : « plus transparent »).
# 0.1.2.6 (#370) : rouge : trop grand pour ce qu'on tient (gesture_too_big), le clic ne fera rien. 0.1.3.11 : rouge aussi si la forme n'a
# pas la place (impossible) : elle se voit toujours, avant elle disparaissait.
const AIM_COLORS := {"creuser": Color(1.0, 0.55, 0.2, 0.16), "recuperer": Color(0.35, 0.9, 0.4, 0.16), "poser": Color(0.35, 0.65, 1.0, 0.16),
	"trop_grand": Color(1.0, 0.12, 0.08, 0.4), "impossible": Color(1.0, 0.12, 0.08, 0.4)}
var aim_key := ""
# Dernier contour montré (pour les tests) : {"gesture", "aabb", "cells"} ou {}.
var aim_shown: Dictionary = {}

func _create_selection() -> void:
	selection = MeshInstance3D.new()
	var mesh := ImmediateMesh.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.no_depth_test = true
	material.render_priority = 1
	# 0.0.8.103 : seulement pour les objets (cailloux, rochers, objets au sol) : traits très pâles, sans fond.
	material.albedo_color = Color(1.0, 1.0, 1.0, 0.28)
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, material)
	for axis in range(3):
		for a in [-1.0, 1.0]:
			for b in [-1.0, 1.0]:
				var start := Vector3.ZERO
				var finish := Vector3.ZERO
				start[axis] = -0.5
				finish[axis] = 0.5
				start[(axis + 1) % 3] = a * 0.5
				finish[(axis + 1) % 3] = a * 0.5
				start[(axis + 2) % 3] = b * 0.5
				finish[(axis + 2) % 3] = b * 0.5
				mesh.surface_add_vertex(start)
				mesh.surface_add_vertex(finish)
	mesh.surface_end()
	selection.mesh = mesh
	selection.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	selection.visible = false
	add_child(selection)

# 0.1.3.11 : une grande forme à poser (2048 : 2,7 ms à calculer, 2,4 ms à dessiner) : son dessin se fait à l'image d'après, jamais les deux
# ensemble.
const GHOST_LATER := 512
var _ghost_waits := false

func _update_aim_box(hit: Dictionary, captured: bool) -> void:
	player.step_frozen()
	var key := _aim_key(hit, captured)
	if _ghost_waits:
		_ghost_waits = false
		if not key.is_empty():
			_show_ghost(aim_shown)
			return
	if key == aim_key:
		return
	aim_key = key
	aim_shown = {} if key.is_empty() else aim_box(hit)
	# 0.0.8.103 (demande de l'utilisateur) : le sol visé se teinte lui-même (seulement sa surface visible, shaders
	# aim_contour.gdshaderinc) ; le cube ne sert plus qu'aux objets (cailloux, rochers, objets au sol), très pâle.
	var on_ground: bool = aim_shown.has("cells")
	_set_aim_surface(aim_shown if on_ground else {})
	_ghost_waits = aim_shown.get("ghost", false) and aim_shown.gesture == "poser" and aim_shown.cells.size() > GHOST_LATER
	if not _ghost_waits:
		_show_ghost(aim_shown)
	# 0.0.8.114 (demande de l'utilisateur : « on voit un carré blanc » sur les rochers) : plus de cube sur un rocher visé ;
	# les cailloux et les objets au sol le gardent.
	var on_rock: bool = not aim_shown.is_empty() and is_instance_valid(hit.get("collider")) and (hit.collider as Node).is_in_group("rocks")
	selection.visible = not aim_shown.is_empty() and not on_ground and not on_rock
	if not selection.visible:
		return
	var box: AABB = aim_shown.aabb
	selection.global_position = box.get_center()
	selection.scale = box.size + Vector3.ONE * 0.02

# Contour du sol : les sous-cellules du geste, dans une petite image lue par les shaders (aim_contour.gdshaderinc) : un point
# par colonne (x, z), un bit par hauteur. 0.1.2.6 (#370) : 32 × 32 × 32 (avant : 4 sous-cellules, une variable chacune). 0.1.3.11 : à la
# suite, de la taille du geste (30 marches de 2 m et leur passage : 120 × 6, 128 de haut) : les colonnes l'une après l'autre, puis les 32 du
# dessus. 16 Ko envoyés à la carte graphique seulement quand le contour change.
const AIM_SIDE := 64
const AIM_TALL := 128
static var _aim_image: Image
static var _aim_texture: ImageTexture
var aim_surface: Dictionary = {}

func _set_aim_surface(shown: Dictionary) -> void:
	aim_surface = shown
	var cells: Array = shown.get("cells", [])
	if cells.is_empty():
		RenderingServer.global_shader_parameter_set("aim_low", Vector4.ZERO)
		return
	var low: Vector3i = cells[0]
	var high := low
	for cell: Vector3i in cells:
		low = low.min(cell)
		high = high.max(cell)
	# Ce qui n'y tient pas (trop grand) : le bas seulement.
	var wide := high.x - low.x + 1
	var layer := wide * (high.z - low.z + 1)
	high.y = mini(high.y, low.y + mini(AIM_TALL, AIM_SIDE * AIM_SIDE / layer * 32) - 1)
	var columns := PackedInt32Array()
	columns.resize(AIM_SIDE * AIM_SIDE)
	for cell: Vector3i in cells:
		if cell == cell.min(high):
			var at := cell - low
			columns[at.z * wide + at.x + (at.y >> 5) * layer] |= 1 << (at.y & 31)
	var bytes := columns.to_byte_array()
	if _aim_texture == null:
		_aim_image = Image.create_from_data(AIM_SIDE, AIM_SIDE, false, Image.FORMAT_RGBA8, bytes)
		_aim_texture = ImageTexture.create_from_image(_aim_image)
	else:
		_aim_image.set_data(AIM_SIDE, AIM_SIDE, false, Image.FORMAT_RGBA8, bytes)
		_aim_texture.update(_aim_image)
	var tint: Color = AIM_COLORS[shown.gesture]
	RenderingServer.global_shader_parameter_set("aim_map", _aim_texture.get_rid())
	RenderingServer.global_shader_parameter_set("aim_low", Vector4(low.x, low.y, low.z, -1.0 if shown.gesture == "poser" else 1.0))
	RenderingServer.global_shader_parameter_set("aim_high", Vector4(high.x, high.y, high.z, 0.0))
	RenderingServer.global_shader_parameter_set("aim_tint", Vector4(tint.r, tint.g, tint.b, tint.a))

# 0.1.3.11 (#439) : une forme à poser n'est presque pas sur le sol : elle se voit en transparent, avec un trait à ses bords (seulement
# les faces du dehors). Un seul modèle, refait quand le contour change ; trop grande : la boîte entière, en rouge.
const GHOST_FACE := 0.2
const GHOST_LINE := 0.55
var ghost: MeshInstance3D

func _show_ghost(shown: Dictionary) -> void:
	if not shown.get("ghost", false):
		if ghost != null:
			ghost.visible = false
		return
	if ghost == null:
		ghost = MeshInstance3D.new()
		ghost.name = "PlaceGhost"
		ghost.mesh = ArrayMesh.new()
		ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ghost)
	var faces := PackedVector3Array()
	var lines := PackedVector3Array()
	var colors := PackedColorArray()
	if shown.gesture == "trop_grand":
		_ghost_box(shown.aabb, faces, lines)
	else:
		_ghost_cells(shown.cells, faces, lines, shown.get("kinds", []), colors)
	var mesh: ArrayMesh = ghost.mesh
	mesh.clear_surfaces()
	for part: Array in [[faces, Mesh.PRIMITIVE_TRIANGLES, GHOST_FACE], [lines, Mesh.PRIMITIVE_LINES, GHOST_LINE]]:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = part[0]
		var painted: bool = not colors.is_empty() and part[1] == Mesh.PRIMITIVE_TRIANGLES
		if painted:
			arrays[Mesh.ARRAY_COLOR] = colors
		mesh.add_surface_from_arrays(part[1], arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _ghost_material("matieres" if painted else shown.gesture, part[2]))
	ghost.visible = true

static var _ghost_materials := {}

static func _ghost_material(gesture: String, share: float) -> StandardMaterial3D:
	var key := [gesture, share]
	if not _ghost_materials.has(key):
		var made := StandardMaterial3D.new()
		made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		made.cull_mode = BaseMaterial3D.CULL_DISABLED
		made.disable_fog = true
		if gesture == "matieres":
			made.vertex_color_use_as_albedo = true
			made.vertex_color_is_srgb = true
		else:
			var tint: Color = AIM_COLORS[gesture]
			made.albedo_color = Color(tint if share < 0.5 else tint.lerp(Color.WHITE, 0.7), share)
			# Souvent dans le sol (un escalier descendant) : ses traits se voient à travers.
			made.no_depth_test = gesture == "impossible"
		_ghost_materials[key] = made
	return _ghost_materials[key]

const GHOST_SIDES := [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP, Vector3i.DOWN, Vector3i.BACK, Vector3i.FORWARD]
# Une fois pour toutes, chaque face autour du centre de sa sous-cellule : [vers où, ses deux triangles, ses quatre bords : [la voisine à côté,
# celle au-dessus d'elle, le trait]].
static var _ghost_sides: Array = _make_ghost_sides()

static func _make_ghost_sides() -> Array:
	var half := SmoothTerrain.STEP * 0.5
	return GHOST_SIDES.map(func(side: Vector3i) -> Array:
		# one, two : les deux sens le long de cette face.
		var one := Vector3i(side.y, side.z, side.x).abs()
		var two := Vector3i(side.z, side.x, side.y).abs()
		var middle := Vector3(side) * half
		var a := Vector3(one) * half
		var b := Vector3(two) * half
		var edges := [[one, a, b], [-one, -a, b], [two, b, a], [-two, -b, a]].map(func(edge: Array) -> Array:
			return [edge[0], edge[0] + side, middle + edge[1] - edge[2], middle + edge[1] + edge[2]])
		return [side, PackedVector3Array([middle - a - b, middle + a - b, middle + a + b, middle - a - b, middle + a + b, middle - a + b]), edges])

# La couleur d'une matière, celle de son objet.
const GHOST_MATTER := 0.6
static var _matter_colors := {}

static func _matter_color(kind: int) -> Color:
	if _matter_colors.is_empty():
		for id: String in Inventory.ITEMS:
			if Inventory.ITEMS[id].has("matiere"):
				_matter_colors[Inventory.ITEMS[id].matiere] = Color(Inventory.ITEMS[id].couleur, GHOST_MATTER)
	return _matter_colors.get(kind, Color(AIM_COLORS.poser, GHOST_MATTER))

const GHOST_BITS := 62
# kinds : la matière de chaque sous-cellule, s'il y en a plusieurs : chacune a sa couleur.
static func _ghost_cells(cells: Array, faces: PackedVector3Array, lines: PackedVector3Array, kinds: Array, colors: PackedColorArray) -> void:
	var full := {}
	# Une grande forme est surtout de l'intérieur, sans face à dessiner : ses sous-cellules entourées se trouvent d'un coup, un bit par
	# hauteur dans chaque colonne (2048 : 3 fois plus vite).
	var columns := {}
	var foot: int = cells.reduce(func(low: int, cell: Vector3i) -> int: return mini(low, cell.y), cells[0].y)
	for cell: Vector3i in cells:
		full[cell] = true
		# 62 de haut au plus par nombre (30 marches de 2 m : 120).
		var column := Vector3i(cell.x, (cell.y - foot) / GHOST_BITS, cell.z)
		columns[column] = columns.get(column, 0) | 1 << (cell.y - foot) % GHOST_BITS
	var inner := {}
	for column: Vector3i in columns:
		var bits: int = columns[column]
		inner[column] = bits & bits << 1 & bits >> 1 & columns.get(column + Vector3i.LEFT, 0) & columns.get(column + Vector3i.RIGHT, 0) & columns.get(column + Vector3i.FORWARD, 0) & columns.get(column + Vector3i.BACK, 0)
	var painted := kinds.any(func(kind: int) -> bool: return kind != kinds[0])
	for index in cells.size():
		var cell: Vector3i = cells[index]
		if inner[Vector3i(cell.x, (cell.y - foot) / GHOST_BITS, cell.z)] >> (cell.y - foot) % GHOST_BITS & 1:
			continue
		var color := _matter_color(kinds[index]) if painted else Color.WHITE
		var at := Vector3(cell) * SmoothTerrain.STEP
		for side: Array in _ghost_sides:
			if full.has(cell + side[0]):
				continue
			faces.append_array(Transform3D(Basis.IDENTITY, at) * (side[1] as PackedVector3Array))
			if painted:
				for corner in 6:
					colors.append(color)
			# Un trait seulement où la surface s'arrête ou tourne.
			for edge: Array in side[2]:
				if not full.has(cell + edge[0]) or full.has(cell + edge[1]):
					lines.append(at + edge[2])
					lines.append(at + edge[3])

static func _ghost_box(box: AABB, faces: PackedVector3Array, lines: PackedVector3Array) -> void:
	for axis in 3:
		var a := Vector3.ZERO
		var b := Vector3.ZERO
		a[(axis + 1) % 3] = box.size[(axis + 1) % 3]
		b[(axis + 2) % 3] = box.size[(axis + 2) % 3]
		var deep := Vector3.ZERO
		deep[axis] = box.size[axis]
		for from: Vector3 in [box.position, box.position + deep]:
			faces.append_array([from, from + a, from + a + b, from, from + a + b, from + b])
			lines.append_array([from, from + a, from + a, from + a + b, from + a + b, from + b, from + b, from])

# Survie : la forme demande plus que ce que tient la main (ou les cases qui servent) : dit avant de poser, une fois par quantité.
var _short_told := 0

func _tell_short(need: int, held: int) -> void:
	if need > held and held != _short_told:
		_notify("Il faut %d poignées, %d %s : seul le début sera posé." % [need, held, "en tout" if mixes_matter() else "en main"])
	_short_told = held if need > held else 0

# Clic droit « Poser » avec une matière en main : le contour montre la pose ; sinon, le geste du clic gauche.
# 0.1.3.11 (demande de l'utilisateur) : la surbrillance est celle du dernier onglet d'Alt + B ; au départ, le clic droit, comme avant.
var aims_right := true

func _aim_places() -> bool:
	return aims_right and player.brush == 0 and player.selected_type in PLACEABLE

# Rien ne va ici : la forme entière, en rouge, et la raison, dite une fois par réglage. Pas pour le geste simple d'Auto (un cube), ni pendant un clic maintenu.
var _blocked_told := []

func _aim_blocked(hit: Dictionary, for_right: bool, why: String) -> Dictionary:
	var brush: Brush = player.gestures.right if for_right else player.gestures
	if brush.is_auto() and brush.is_solid() or not for_right and held_gesture() != NOT_HELD:
		return {}
	var told := [why, player.gestures.current.hash()]
	if told != _blocked_told and not why.is_empty() and not brush_open:
		_blocked_told = told
		_notify(why)
	return _aim_ghost("impossible", wished_cells(place_center(hit) if for_right else dig_center(hit), hit.normal, for_right))

# « Figer » : la forme, là où elle est ; ce que le clic y fera vraiment.
func _frozen_box() -> Dictionary:
	var for_right: bool = player.frozen.droit
	var cells: Array = player.corner_cells(for_right)
	var hit := frozen_hit()
	if player.frozen.bloque or hit.is_empty():
		return _aim_ghost("impossible", cells)
	if not for_right:
		if gesture_too_big():
			return _aim_cells("trop_grand", cells)
		var taken := gesture_taken(hit)
		if player.frozen.is_empty():
			return {}
		return _aim_ghost("impossible", cells) if taken.cells.is_empty() else _aim_cells("creuser" if player.left_mode == Brush.DIG else "recuperer", taken.cells)
	if place_too_big():
		return _aim_ghost("trop_grand", cells)
	# Main vide : ce qui sera posé, sans matière.
	if not player.selected_type in PLACEABLE:
		return _aim_ghost("poser", cells.filter(func(cell: Vector3i) -> bool: return terrain.density(cell) <= 0.0))
	var placed := gesture_placed(hit, player.selected_type)
	if survival():
		_tell_short(placed.need, placed.held)
	if placed.cells.is_empty():
		return _aim_ghost("impossible", cells)
	var made := _aim_ghost("poser", placed.cells)
	made.kinds = placed.kinds
	return made

# Ce qui décide du contour, sans rien calculer de lourd : vide si rien à montrer.
# 0.1.2.6 (#370) : derrière le panneau du pinceau (souris libre), il reste et suit les réglages.
func _aim_key(hit: Dictionary, captured: bool) -> String:
	if not (captured or brush_open) or inventory_open or crafting_open or notebook_open or death_open:
		return ""
	# « Figer » : ce qu'on vise ne compte plus.
	if not player.frozen.is_empty():
		return "f" + str([player.corner_version, terrain_edits, gesture_limit(), place_limit(), _player_cells(), player.left_mode, player.selected_type, inventory.selected(),
			place_stock(player.selected_type), game_mode, player.gestures.takes_all(survival())])
	# Zone choisie à la souris (player.corner_cells) : ses deux coins et son nombre de sous-cellules suffisent.
	var zone: Array = player.corner_cells(player.picking_right if player.picking else _aim_places())
	var zone_key := [] if zone.is_empty() else [zone[0], zone[-1], zone.size(), player.corner_version]
	if player.picking:
		return "" if zone.is_empty() else "z" + str([zone_key, gesture_limit(), place_limit(), player.pick_blocked()])
	if hit.is_empty() or not is_instance_valid(hit.get("collider")):
		return ""
	var place := _aim_places()
	if player.camera.global_position.distance_to(hit.position) > (player.place_reach if place else player.break_reach) + 0.01:
		return ""
	var body: Object = hit.collider
	var held: String = inventory.held().get("objet", "")
	if body.is_in_group("ground") or (place and (body.is_in_group("rocks") or body.is_in_group("pebbles") or body.is_in_group("blocks"))):
		# 0.0.8.101 : la vraie sous-cellule visée (dig_center), et terrain_edits : tout changement du sol refait le contour.
		var center := SmoothTerrain.point_of(hit.position + hit.normal * 0.15) if place else dig_center(hit)
		var normal: Vector3 = hit.normal
		# 0.0.8.101 (signalé par l'utilisateur : jeu figé après avoir ramassé un caillou) : str() d'une liste, jamais « %d »
		# (une valeur qui n'est pas un nombre faisait une erreur à chaque image).
		var gestures: Brush = player.gestures
		if place and places_shape():
			# 0.1.3.11 (#439) : la forme, sa place, le regard, et les sous-cellules du joueur (jamais de matière sur lui) ; un escalier part
			# de ses pieds.
			return "p" + str([center, terrain_edits, Shapes.axis_of(normal), body.is_in_group("ground"), gestures.right.current.hash(), place_limit(),
				inventory.selected(), place_stock(player.selected_type), player.brush_size, game_mode, Shapes.heading(_look()), Shapes.axis_of(_look()) if gestures.right.follows_look() else Vector3i.ZERO, _player_cells(), Vector3i.ZERO if gestures.right.is_solid() else feet_cell(), zone_key])
		var feet := feet_cell() if gesture_passage() else Vector3i.ZERO
		return "t" + str([center, terrain_edits, normal.abs().max_axis_index(), player.left_mode, player.brush, player.brush_size, player.selected_type, held, game_mode,
			gestures.shape(), gestures.size(), gestures.step(), gestures.is_auto(), gestures.takes_all(survival()), gesture_limit(), Shapes.heading(_look()), feet,
			gestures.offset(tight()), gestures.turns(), gestures.is_inverted(), gestures.starts_at_feet(), _look().abs().max_axis_index() if gestures.follows_look() else -1, signf(_look().y) if gestures.follows_look() else 0.0, held_gesture(), zone_key])
	return "o" + str([body.get_instance_id(), player.left_mode, player.selected_type, held])

# Le contour du geste visé : {"gesture": creuser, recuperer, poser ou trop_grand, "aabb": la boîte, "cells": ses sous-cellules (le
# sol)} ; {} si rien à montrer.
func aim_box(hit: Dictionary) -> Dictionary:
	if not player.frozen.is_empty():
		return _frozen_box()
	if player.picking:
		if player.pick_blocked():
			return _aim_ghost("impossible", player.corner_cells(player.picking_right))
		if player.picking_right:
			return _aim_ghost("trop_grand" if place_too_big() else "poser", player.corner_cells(true))
		return _aim_cells("trop_grand" if gesture_too_big() else "creuser", player.corner_cells())
	if hit.is_empty() or not is_instance_valid(hit.get("collider")):
		return {}
	var body: Object = hit.collider
	# Le bois (arbre, branche, bois au sol) se coupe pièce par pièce : pas de contour.
	if body.is_in_group("trees") or _ground_wood(hit) >= 0 or not aimed_wood(hit).is_empty():
		return {}
	var place := _aim_places()
	# 0.0.9.47 : « Frapper » ne touche à rien : pas de contour.
	if player.left_mode == player.STRIKE_MODE and not place:
		return {}
	if body.is_in_group("ground") or (place and (body.is_in_group("rocks") or body.is_in_group("pebbles") or body.is_in_group("blocks"))):
		if place and places_shape():
			if place_too_big():
				return _aim_ghost("trop_grand", placed_cells(place_center(hit), hit.normal))
			var placed := gesture_placed(hit, player.selected_type)
			if survival():
				_tell_short(placed.need, placed.held)
			if placed.cells.is_empty():
				return _aim_blocked(hit, true, placed.why)
			var made := _aim_ghost("poser", placed.cells)
			if not made.is_empty():
				made.kinds = placed.kinds
			return made
		if place:
			var cells: int = SIZE_CELLS[player.brush_size]
			var spot := place_center(hit)
			var limit := -1
			if game_mode == Inventory.SURVIVAL:
				limit = Inventory.count(inventory.held())
				cells = mini(cells, limit)
			if cells <= 0:
				return {}
			# 0.0.8.101 : seulement les sous-cellules que le geste remplira vraiment (vides, pas dans le joueur), comme sculpt.
			var free := gesture_points(spot, hit.normal, cells).filter(func(point: Vector3i) -> bool: return _in_terrain_limits(point) and terrain.density(point) <= 0.0 and not _inside_player(point))
			if limit >= 0:
				free = free.slice(0, limit)
			return _aim_cells("poser", free)
		var center := dig_center(hit)
		if not _in_terrain_limits(center) or terrain.density(center) <= 0.0:
			return {}
		# 0.0.8.101 (l'utilisateur : « elle vise du vide parfois ») : seulement les sous-cellules pleines, celles qui se creusent.
		# 0.1.2.6 (#370) : tout le passage, même s'il se creuse en plusieurs gestes (gesture_taken).
		var digs: bool = player.left_mode == Brush.DIG
		if player.left_mode == Brush.MATTER and survival():
			# 0.0.8.107 : prendre une poignée ; une pioche en main : la pierre que le geste cassera.
			digs = terrain.is_stone(center)
			if digs and tool_speed("pierre") <= 1.0:
				return {}
			# 0.0.8.106 : toutes les sous-cellules que le geste prendra (une seule pour une motte de gazon).
			if not digs and not (gesture_too_big() and aimed_grass(hit).is_empty()):
				return _aim_cells("recuperer", [center] if not aimed_grass(hit).is_empty() else gather_points(hit, center))
			digs = true
		if not digs:
			return {}
		if gesture_too_big():
			# Toute la forme, sans regarder ce qui est plein (la surface seule se teinte) ; un cube : ses premiers 2 m de profondeur.
			var size: Vector3i = player.gestures.size()
			return _aim_cells("trop_grand", _shape_cells(center, hit.normal, size if gesture_passage() else size.min(Vector3i(size.x, size.y, 4))))
		var taken := gesture_taken(hit)
		if taken.cells.is_empty():
			return _aim_blocked(hit, false, taken.why)
		return _aim_cells("creuser" if player.left_mode == Brush.DIG else "recuperer", taken.cells)
	if body is Node and (body.is_in_group("pebbles") or body.is_in_group("rocks") or body.is_in_group("ground_items")):
		# 0.0.8.107 : un objet ramassé dans cette image (corps pas encore effacé) : plus de contour.
		if body.is_in_group("ground_items") and ground.index_of(body) < 0:
			return {}
		var box := shape_box(body)
		if box.size.length() < 0.01:
			return {}
		# 0.0.8.107 : « Récupérer des matériaux » : seulement un rocher ou un caillou, une pioche en main (Survie).
		if player.left_mode == Brush.MATTER:
			if game_mode != Inventory.SURVIVAL or body.is_in_group("ground_items") or tool_speed("pierre") <= 1.0:
				return {}
			return {"gesture": "recuperer", "aabb": box}
		return {"gesture": "recuperer" if player.left_mode == Brush.TAKE else "creuser", "aabb": box}
	return {}

func _aim_cells(gesture: String, cells: Array) -> Dictionary:
	return {} if cells.is_empty() else {"gesture": gesture, "aabb": points_box(cells), "cells": cells}

# Une forme à poser : aussi en transparent dans l'air (_show_ghost).
func _aim_ghost(gesture: String, cells: Array) -> Dictionary:
	var made := _aim_cells(gesture, cells)
	if not made.is_empty():
		made.ghost = true
	return made

# Boîte de sous-cellules de 50 cm (centre de chacune : son point × STEP).
static func points_box(points: Array) -> AABB:
	var low: Vector3i = points[0]
	var high := low
	for point: Vector3i in points:
		low = low.min(point)
		high = high.max(point)
	return AABB((Vector3(low) - Vector3.ONE * 0.5) * SmoothTerrain.STEP, Vector3(high - low + Vector3i.ONE) * SmoothTerrain.STEP)

# Boîte d'un objet (caillou, rocher, objet au sol), d'après sa forme de collision (gardée en mémoire, jamais relue dans la
# carte graphique) ; vide si sa forme n'est pas connue.
static func shape_box(body: Node) -> AABB:
	for child in body.get_children():
		if not child is CollisionShape3D or child.shape == null or child.disabled:
			continue
		var shape: Shape3D = child.shape
		var form: Transform3D = child.global_transform
		if shape is ConvexPolygonShape3D:
			var points: PackedVector3Array = shape.points
			if points.is_empty():
				continue
			var box := AABB(form * points[0], Vector3.ZERO)
			for point in points:
				box = box.expand(form * point)
			return box
		var half := Vector3.ZERO
		if shape is BoxShape3D:
			half = shape.size * 0.5
		elif shape is SphereShape3D:
			half = Vector3.ONE * shape.radius
		elif shape is CapsuleShape3D or shape is CylinderShape3D:
			half = Vector3(shape.radius, shape.height * 0.5, shape.radius)
		else:
			continue
		var b := form.basis
		var reach := Vector3(absf(b.x.x) * half.x + absf(b.y.x) * half.y + absf(b.z.x) * half.z,
			absf(b.x.y) * half.x + absf(b.y.y) * half.y + absf(b.z.y) * half.z,
			absf(b.x.z) * half.x + absf(b.y.z) * half.y + absf(b.z.z) * half.z)
		return AABB(form.origin - reach, reach * 2.0)
	return AABB()
# --- 0.1.2.6 (#370) : le panneau du pinceau (Alt + B, scripts/items/brush_menu.gd), à la place du menu des actions ---
const BrushMenu = preload("res://scripts/items/brush_menu.gd")

static func action_hint(title: String, brush: int) -> String:
	return "Clic gauche : %s · clic droit : %s · pinceau : Alt + B · taille : B + molette · inventaire : I" % ["Auto (creuse, casse, ramasse)" if title == "Auto" else title, BRUSH_NAMES[clampi(brush, 0, BRUSH_NAMES.size() - 1)].to_lower()]

# L'ouvre, ou le ferme. Le monde et le contour de visée restent visibles au-dessus ; la souris est libre, comme pour la fabrication.
# right : sur l'onglet du clic droit (0.1.3.11) ; sans rien dire : sur le dernier onglet.
func open_action_menu(right: Variant = null) -> void:
	if brush_open:
		close_brush_menu()
		return
	if death_open or gift_open or not is_instance_valid(player):
		return
	if inventory_open:
		close_inventory(false)
	if crafting_open:
		close_crafting(false)
	if notebook_open:
		close_notebook(false)
	if map_open:
		close_map(false)
	if not is_instance_valid(brush_menu):
		brush_menu = BrushMenu.new()
		brush_menu.setup(self, player)
		brush_menu.closed.connect(close_brush_menu)
		add_child(brush_menu)
	brush_open = true
	notebook_mark("actions")
	play_ui("inventaire_ouvrir")
	player.release_controls()
	_show_aim(false)
	brush_menu.text_scale = text_scale
	aims_right = brush_menu.right_tab if right == null else right
	brush_menu.open(aims_right)

# Le panneau couvre le bas de l'écran, et donc ce qu'on vise : tant qu'il est ouvert, l'image monte, la visée au milieu de ce qui
# reste visible. Seule l'image glisse (comme l'objectif décentré d'un appareil photo) : ni la caméra ni la visée ne bougent.
const VIEW_RISE_SPEED := 4.0
var _view_rise := 0.0

func _raise_view(delta: float) -> void:
	var wanted := 0.0
	if brush_open and is_instance_valid(brush_menu) and is_instance_valid(brush_menu.panel):
		wanted = minf(brush_menu.panel.size.y / get_viewport().get_visible_rect().size.y, 0.8)
	if _view_rise == 0.0 and wanted == 0.0:
		return
	_view_rise = move_toward(_view_rise, wanted, delta * VIEW_RISE_SPEED)
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	if _view_rise == 0.0:
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		return
	var half := camera.near * tan(deg_to_rad(camera.fov) * 0.5)
	camera.set_frustum(half * 2.0, Vector2(0.0, -half * _view_rise), camera.near, camera.far)

# Aussi appelé par le panneau lui-même (closed). Une page du menu ouverte : la souris reste libre (take_mouse).
func close_brush_menu() -> void:
	if not brush_open:
		return
	brush_open = false
	brush_menu.close()
	play_ui("inventaire_fermer")
	_show_aim(true)
	var exploration: Label = find_child("ExplorationNotice", true, false)
	if exploration != null:
		exploration.text = action_hint(player.gestures.title(), player.brush)
	take_mouse()

func _create_hud() -> void:
	var layer := CanvasLayer.new()
	hud_layer = layer
	add_child(layer)
	var left := VBoxContainer.new()
	left.name = "LeftHUD"
	left.position = Vector2(18,18)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_theme_constant_override("separation",roundi(5 * text_scale))
	layer.add_child(left)
	# 0.0.7.2 : plus de « Bloc sélectionné » en haut à gauche : l'objet en main se voit dans la barre d'objets.
	var exploration := Label.new()
	exploration.name = "ExplorationNotice"
	exploration.text = action_hint("Auto", 0)
	exploration.add_theme_font_size_override("font_size",roundi(14 * text_scale))
	exploration.add_theme_color_override("font_shadow_color",Color.BLACK)
	exploration.add_theme_constant_override("shadow_outline_size",3)
	exploration.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 0.0.8.35 (demande de l'utilisateur) : l'aide (clic gauche, clic droit, B + T…) n'est plus affichée : elle est dans le
	# carnet de route (C). Gardée cachée (le texte suit encore le choix du menu d'actions).
	exploration.visible = false
	left.add_child(exploration)
	fps_label = Label.new()
	fps_label.name = "FPS"
	fps_label.text = "FPS : —"
	fps_label.add_theme_font_size_override("font_size",roundi(20 * text_scale))
	fps_label.add_theme_color_override("font_color",Color(1,1,1,1))
	fps_label.add_theme_color_override("font_shadow_color",Color.BLACK)
	fps_label.add_theme_constant_override("shadow_outline_size",4)
	fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(fps_label)
	var crosshair := Label.new()
	crosshair.text = "+"
	crosshair.add_theme_font_size_override("font_size", 30)
	crosshair.add_theme_color_override("font_shadow_color", Color.BLACK)
	crosshair.add_theme_constant_override("shadow_outline_size", 3)
	crosshair.name = "Crosshair"
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.offset_left = -20
	crosshair.offset_right = 20
	crosshair.offset_top = -24
	crosshair.offset_bottom = 24
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(crosshair)
	# 0.0.7.8 : anneau de chargement autour de la croix (abattre, couper, récupérer).
	ring = ProgressRing.new()
	layer.add_child(ring)
	# 0.0.7.2 : barre d'objets en bas au centre, écran d'inventaire (inventory_ui.gd) ; les messages juste au-dessus.
	inventory_ui = InventoryUI.new()
	add_child(inventory_ui)
	inventory_ui.setup(inventory, text_scale)
	inventory_ui.overflow.connect(drop_items)
	# 0.0.8.72 : les sons de l'inventaire (ouvrir, fermer, prendre, poser, jeter, refus), au volume des menus.
	inventory_ui.sounded.connect(play_ui)
	# 0.0.9.3 (#324) : onglet Animaux du Créatif : le portrait choisi, puis clic droit sur le sol pour poser l'animal.
	inventory_ui.animal_chosen.connect(choose_animal_brush)
	hint = Label.new()
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_bottom = -inventory_ui.hud_height() - 8
	hint.offset_top = hint.offset_bottom - 40
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", roundi(19 * text_scale))
	hint.add_theme_color_override("font_shadow_color", Color.BLACK)
	hint.add_theme_constant_override("shadow_outline_size", 4)
	layer.add_child(hint)
	# 0.0.9.19 (#361) : la recherche lancée par la loupe « Trouver » (O + F) : juste au-dessus, une loupe, l'objet cherché,
	# où le trouver ou comment le faire, et la touche pour arrêter (O + D) ; tant que la recherche dure.
	find_bar = PanelContainer.new()
	find_bar.name = "Recherche"
	var find_style := StyleBoxFlat.new()
	find_style.bg_color = Color(0.08, 0.07, 0.16, 0.72)
	find_style.set_corner_radius_all(8)
	find_style.set_content_margin_all(roundf(6 * text_scale))
	find_style.content_margin_left = roundf(10 * text_scale)
	find_style.content_margin_right = roundf(12 * text_scale)
	find_bar.add_theme_stylebox_override("panel", find_style)
	find_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	find_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	find_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	find_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	find_bar.offset_bottom = hint.offset_top - 2
	find_bar.offset_top = find_bar.offset_bottom
	find_bar.visible = false
	layer.add_child(find_bar)
	var find_row := HBoxContainer.new()
	find_row.add_theme_constant_override("separation", roundi(8 * text_scale))
	find_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	find_bar.add_child(find_row)
	var lens := CraftingUI.FindButton.new()
	lens.flat = true
	lens.disabled = true
	lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lens.custom_minimum_size = Vector2(24, 24) * text_scale
	find_row.add_child(lens)
	find_label = Label.new()
	find_label.name = "Texte"
	find_label.add_theme_font_size_override("font_size", roundi(15 * text_scale))
	find_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	find_label.add_theme_constant_override("shadow_outline_size", 3)
	find_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	find_row.add_child(find_label)
	# Coordonnées (0.0.3.14) : en haut à droite, sous les rappels F1 à F3, si activées dans Vidéo.
	coordinates_label = Label.new()
	coordinates_label.name = "Coordinates"
	coordinates_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	coordinates_label.offset_left = -280
	coordinates_label.offset_right = -18
	coordinates_label.offset_top = 18 + roundi(80 * text_scale)
	coordinates_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	coordinates_label.add_theme_font_size_override("font_size", roundi(16 * text_scale))
	coordinates_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	coordinates_label.add_theme_constant_override("shadow_outline_size", 3)
	coordinates_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coordinates_label.visible = false
	layer.add_child(coordinates_label)
	# 0.0.8.28 (#154) : la mini-carte, en haut à droite ; l'heure et les coordonnées dessous (_place_under_map).
	minimap = MapUI.new()
	minimap.name = "MiniCarte"
	minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimap.setup(world_map, player)
	minimap.set_options("medium", "2", "fixed")
	layer.add_child(minimap)
	# 0.0.8.27 (#160) : l'heure, en haut à droite sous les coordonnées (0.0.8.28 : sous la mini-carte).
	clock_label = Label.new()
	clock_label.name = "Heure"
	clock_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	clock_label.offset_left = -280
	clock_label.offset_right = -18
	clock_label.offset_top = 18 + roundi(104 * text_scale)
	clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	clock_label.add_theme_font_size_override("font_size", roundi(18 * text_scale))
	clock_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	clock_label.add_theme_constant_override("shadow_outline_size", 3)
	clock_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock_label.text = clock_text()
	layer.add_child(clock_label)
	_place_under_map()
	# 0.0.8.25 (#140) : ce qu'on regarde (à portée). 0.0.8.35 (demande de l'utilisateur) : en haut à droite, un peu à
	# gauche de la mini-carte, avec à droite du texte une petite image de ce que c'est (_place_under_map).
	looked_box = HBoxContainer.new()
	looked_box.name = "RegardCadre"
	looked_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	looked_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	looked_box.alignment = BoxContainer.ALIGNMENT_END
	looked_box.add_theme_constant_override("separation", roundi(8 * text_scale))
	looked_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(looked_box)
	# 0.0.9.9 (#335) : la marque du détecteur (petite, dessinée), juste à gauche du nom.
	looked_mark = ObjectDetector.Mark.new()
	looked_mark.name = "Detecteur"
	looked_mark.custom_minimum_size = Vector2.ONE * roundi(18 * text_scale)
	looked_mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	looked_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	looked_mark.visible = false
	looked_box.add_child(looked_mark)
	var looked_lines := VBoxContainer.new()
	looked_lines.name = "RegardLignes"
	looked_lines.add_theme_constant_override("separation", 0)
	looked_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	looked_box.add_child(looked_lines)
	looked_label = Label.new()
	looked_label.name = "Regard"
	looked_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	looked_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	looked_label.add_theme_font_size_override("font_size", roundi(17 * text_scale))
	looked_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	looked_label.add_theme_constant_override("shadow_outline_size", 3)
	looked_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	looked_lines.add_child(looked_label)
	looked_info = Label.new()
	looked_info.name = "RegardInfos"
	looked_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	looked_info.add_theme_font_size_override("font_size", roundi(13 * text_scale))
	looked_info.add_theme_color_override("font_color", Color(0.88, 0.9, 0.84))
	looked_info.add_theme_color_override("font_shadow_color", Color.BLACK)
	looked_info.add_theme_constant_override("shadow_outline_size", 3)
	looked_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	looked_info.visible = false
	looked_lines.add_child(looked_info)
	looked_reason = Label.new()
	looked_reason.name = "RegardRaison"
	looked_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	looked_reason.add_theme_font_size_override("font_size", roundi(13 * text_scale))
	looked_reason.add_theme_color_override("font_color", Color(1.0, 0.62, 0.55))
	looked_reason.add_theme_color_override("font_shadow_color", Color.BLACK)
	looked_reason.add_theme_constant_override("shadow_outline_size", 3)
	looked_reason.mouse_filter = Control.MOUSE_FILTER_IGNORE
	looked_reason.visible = false
	looked_lines.add_child(looked_reason)
	looked_icon = TextureRect.new()
	looked_icon.name = "RegardImage"
	looked_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	looked_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	# 0.0.9.3 : le portrait d'un animal (256 points) réduit proprement.
	looked_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	looked_icon.custom_minimum_size = Vector2.ONE * roundi(30 * text_scale)
	looked_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	looked_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	looked_box.add_child(looked_icon)
	# 0.0.8.35 (demande de l'utilisateur) : dans un nouveau monde, « C : carnet de route » en bas, bien visible,
	# jusqu'à la première ouverture du carnet dans ce monde (notebook_opened, joueur.json « carnet_ouvert »).
	notebook_reminder = Label.new()
	notebook_reminder.name = "RappelCarnet"
	notebook_reminder.text = NOTEBOOK_REMINDER
	notebook_reminder.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	notebook_reminder.grow_horizontal = Control.GROW_DIRECTION_BOTH
	notebook_reminder.grow_vertical = Control.GROW_DIRECTION_BEGIN
	# 0.1.2.2 (#427) : au-dessus du message du bas et de la recherche (avant : par-dessus le message).
	notebook_reminder.offset_bottom = find_bar.offset_bottom - roundi(52 * text_scale)
	notebook_reminder.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notebook_reminder.add_theme_font_size_override("font_size", roundi(24 * text_scale))
	notebook_reminder.add_theme_color_override("font_color", Color("#ffe08a"))
	notebook_reminder.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	notebook_reminder.add_theme_constant_override("outline_size", roundi(6 * text_scale))
	notebook_reminder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notebook_reminder.visible = not notebook_opened
	layer.add_child(notebook_reminder)
	_place_under_map()
	_create_health_hud(layer)

func set_coordinates_visible(on: bool) -> void:
	coordinates_label.visible = on
	_update_coordinates()

func coordinates_text() -> String:
	var at := player_coordinates()
	return "X %d · Y %d · Z %d" % [at.x, at.y, at.z]

# 0.0.8.99 (P3) : le texte seulement quand le bloc change (avant : refait à chaque image).
var _shown_coordinates := Vector3i(999999, 0, 0)

func _update_coordinates() -> void:
	if is_instance_valid(coordinates_label) and coordinates_label.visible and is_instance_valid(player):
		var at := player_coordinates()
		if at != _shown_coordinates:
			_shown_coordinates = at
			coordinates_label.text = coordinates_text()

# Taille du texte changée en pause (Paramètres, 0.0.3.9) : textes du jeu mis à jour aussitôt.
func apply_text_scale(scale: float) -> void:
	# 0.0.8.99 (S4) : carnet fait d'avance mais encore jamais ouvert : refait à la prochaine ouverture, à la nouvelle taille
	# (comme avant, où il était fait à la première ouverture).
	if is_instance_valid(notebook_ui) and not notebook_open and not is_equal_approx(scale, text_scale):
		notebook_ui.queue_free()
		notebook_ui = null
	text_scale = scale
	if is_instance_valid(hint):
		hint.add_theme_font_size_override("font_size", roundi(19 * text_scale))
		coordinates_label.add_theme_font_size_override("font_size", roundi(16 * text_scale))
		coordinates_label.offset_top = 18 + roundi(80 * text_scale)
		var exploration: Label = find_child("ExplorationNotice",true,false)
		exploration.add_theme_font_size_override("font_size",roundi(14 * text_scale))
		fps_label.add_theme_font_size_override("font_size",roundi(20 * text_scale))
		fps_label.get_parent().add_theme_constant_override("separation",roundi(5 * text_scale))

func _process(delta: float) -> void:
	if not is_instance_valid(player) or behind_loading:
		return
	# 0.0.7.24 : sans le travail de fond de l'image d'avant (sinon le budget, un quart de l'image, se nourrissait de lui-même :
	# 90 à 110 ms par image mesurées sur le Web).
	frame_usec = lerpf(frame_usec, maxf(delta * 1_000_000.0 - last_work_usec, 1000.0), 0.1)
	_step_destination(delta)
	_end_warm()
	_step_ui_prewarm()
	if perf_on:
		_process_measured(delta)
		return
	_update_fps(delta)
	_update_ring()
	_update_day(delta)
	_update_fire(delta)
	_update_bags(delta)
	_update_map(delta)
	_update_looked(delta)
	_update_health(delta)
	if not sliding_trees.is_empty():
		_update_slides(delta)
	_update_collisions()
	_update_underwater()
	_update_water(delta)
	_update_animals(delta)
	animal_gesture.update(delta)
	_update_pelote(delta)
	_update_ball(delta)
	# Sauvegarde régulière (petits fichiers, seulement les zones modifiées : pas de saccade).
	played_since_save += delta
	if not menu_open:
		played += delta
	_step_regrow(delta)
	_step_stuck_spears(delta)
	_step_notebook()
	autosave_time += delta
	_point_time += delta
	if _save_due(delta):
		save_now(_due_kind())
	_pump_saves()
	notice_time = maxf(0.0, notice_time - delta)
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var hit: Dictionary = player.get_target()
	_update_aim_box(hit, captured)
	_raise_view(delta)
	# Zones autour du joueur : file mise à jour en changeant de zone, travail étalé sur les images.
	var here := player_coordinates()
	if Zones.zone_of(here) != zone_center:
		update_zones(here)
	process_zone_queue()
	_settle_terrain(delta)
	_process_hide_queue()
	update_terrain_view(false, Vector2i(floori(player.position.x / SmoothTerrain.ZONE_SIZE), floori(player.position.z / SmoothTerrain.ZONE_SIZE)))
	_step_arrival(delta)
	var work_at := Time.get_ticks_usec()
	_process_background_work()
	last_work_usec = Time.get_ticks_usec() - work_at
	_update_pebble_blocks()
	_warm_models()
	hint.text = notice if notice_time > 0.0 else (ground_wood_hint(hit) if captured else "")
	_update_find_bar()
	_update_coordinates()


# Un modèle de plus préparé d'avance. Image calme (rien à construire) : d'abord les arbres (0.0.9.54 : avec leurs squelettes et
# les plantes), puis les animaux. 0.0.9.51 : ceux des animaux aussi derrière l'écran de chargement, à chaque image (le premier
# d'une sorte peut coûter 30 ms).
func _warm_models() -> void:
	var calm := terrain_queue.is_empty() and far_queue.is_empty() and tree_queue.is_empty()
	if calm and TreeParts.warm_next():
		return
	if (calm or behind_loading) and animals != null and animals.view != null:
		animals.view.warm_next()

# 0.0.7.21 : travail de fond (terrain, arbres, lointain) dans un seul budget par image, selon la limite d'images par
# seconde : l'image garde le temps du rendu et du jeu (FRAME_BASE_USEC). Avant : chaque file avait le sien (jusqu'à
# 15 ms en tout : images sous 100 par seconde en marchant). Terrain la moitié, arbres jusqu'aux trois quarts, lointain
# le reste ; s'il reste du temps, encore du terrain. Ouverture du monde : le plus grand budget.
const FRAME_BASE_USEC := 5000
const WORK_MIN_USEC := 1500
const WORK_MAX_USEC := 8000
const SLOW_WORK_MAX_USEC := 30000
# Durée moyenne d'une image (µs), pour le budget à petit nombre d'images.
var frame_usec := 16_000.0
var last_work_usec := 0.0
# 0.0.7.24 : plafond du budget à petit nombre d'images sur le Web (rendu Compatibility).
const SLOW_WORK_MAX_WEB_USEC := 15000

func work_budget() -> int:
	if behind_loading:
		return LOADING_WORK_USEC if is_compat() else LOADING_WORK_PC_USEC
	if opening_columns:
		return WORK_MAX_USEC
	var fps: int = Engine.max_fps if Engine.max_fps > 0 else 144
	var budget := int(1_000_000.0 / fps) - FRAME_BASE_USEC
	# 0.0.7.23 : sous 30 images par seconde (PC bon marché, Web : 8 à 13 mesurées), un quart de la durée réelle de l'image,
	# au plus SLOW_WORK_MAX_USEC : à 8 images par seconde, le monde se construisait 6 à 7 fois moins vite qu'à 60.
	if frame_usec > 33_000.0:
		budget = maxi(budget, mini(int(frame_usec * 0.25), SLOW_WORK_MAX_WEB_USEC if is_compat() else SLOW_WORK_MAX_USEC))
		return budget
	# Web (rendu Compatibility) : le rendu y prend bien plus de l'image.
	if is_compat():
		budget = mini(budget, 4000)
	return clampi(budget, WORK_MIN_USEC, WORK_MAX_USEC)


# 0.0.7.22 (demande de l'utilisateur) : sol de cette place construit ? Colonne affichée mais pas encore construite : non,
# et elle passe en tête de la file (le joueur attend au bord, player._stay_on_loaded_ground). Hors de la vue ou du
# monde : oui (rien à attendre).
func ground_ready(at: Vector3) -> bool:
	var column := Vector2i(floori(at.x / SmoothTerrain.ZONE_SIZE), floori(at.z / SmoothTerrain.ZONE_SIZE))
	if built_columns.has(column) or not shown_columns.has(column):
		return cave_queue.is_empty() or not _cave_missing(at)
	var index := terrain_queue.find(column)
	if index > 0:
		terrain_queue.remove_at(index)
		terrain_queue.push_front(column)
	elif index < 0:
		terrain_queue.push_front(column)
	return false

# 0.1.4.1 (#373) : la grotte où sont ses pieds, ou celle juste dessous (il tombe), pas encore construite : avant, on passait à travers. Elle passe devant tout
# le reste (_process_background_work), et le joueur attend sur place, comme au bord d'une colonne.
const CAVE_BELOW := 1.5
var _cave_held := Vector3i.MAX

func _cave_missing(at: Vector3) -> bool:
	for feet: float in [at.y, at.y - CAVE_BELOW]:
		var zone := Vector3i((Vector3(at.x, feet, at.z) / SmoothTerrain.ZONE_SIZE).floor())
		if not terrain_pieces.has(zone) and cave_queue.has(zone):
			_cave_held = zone
			return true
	return false

func _process_background_work() -> void:
	var budget := work_budget()
	var start := Time.get_ticks_usec()
	var at := start
	if _cave_held != Vector3i.MAX:
		while cave_queue.has(_cave_held) and Time.get_ticks_usec() - start < budget:
			_cave_step(_cave_held)
		_cave_held = Vector3i.MAX
	# Une colonne à 2 zones ou moins attend (la file va des plus proches aux plus loin) : surtout le terrain.
	if not terrain_queue.is_empty():
		var first: Vector2i = terrain_queue[0]
		var ring := maxi(absi(first.x - view_center.x), absi(first.y - view_center.y))
		# 0.0.7.34 : derrière l'écran de chargement sur PC, les colonnes proches (NEAR_REVEAL_ZONES) d'abord, presque tout le budget ;
		# leurs arbres, herbe et plantes avec le reste ; le lointain ensuite (avant : partagé, 22 colonnes par seconde).
		if behind_loading and not is_compat() and ring <= NEAR_REVEAL_ZONES:
			_process_terrain_queue(budget * 7 / 8)
			_process_tree_queue(maxi(start + budget * 15 / 16 - Time.get_ticks_usec(), 300))
			_process_detail_queue(maxi(start + budget - Time.get_ticks_usec(), 300))
			if perf_on:
				_perf("terrain_file", at)
			return
		# Colonnes proches faites : leurs détails (0.1.4.1, #373 : et rien de plus loin, ni horizon : _held_back).
		if behind_loading and not is_compat():
			# Les fils de calcul reçoivent la suite ; sous terre, les grottes tout autour, une à la fois.
			_process_terrain_queue(1)
			while not _caves_left().is_empty() and Time.get_ticks_usec() - start < budget / 2:
				_process_terrain_queue(1)
			_process_tree_queue(maxi(budget / 2, 300))
			_process_detail_queue(maxi(start + budget - Time.get_ticks_usec(), 300))
			return
		# 0.1.4.1 (#373) : à l'arrivée, dans l'ordre où cela se voit (arrival.gd) : les zones devant soi, leurs arbres et leur herbe avec elles, l'horizon
		# derrière elles, puis ce qui est dans le dos.
		if arrival != null and not arrival.columns.is_empty():
			# Pas les deux à la fois : les fils de calcul font toujours les zones avant l'horizon.
			if arrival.far_turn and ring > NEAR_REVEAL_ZONES and not cave_underground:
				_process_far_queue(budget * 3 / 4)
			else:
				_process_terrain_queue(budget * 3 / 4)
			_process_tree_queue(maxi(start + budget * 7 / 8 - Time.get_ticks_usec(), 300))
			_process_detail_queue(maxi(start + budget - Time.get_ticks_usec(), 300))
			if perf_on:
				_perf("terrain_file", at)
			return
		if ring <= 2:
			# Juste à côté du joueur : trois quarts du budget pour le terrain, le reste pour le lointain (0.0.7.24 : avant,
			# tout pour le terrain ; en vol rapide, il y a toujours une colonne proche en attente, le lointain n'avançait
			# plus et le paysage disparaissait, mesures Web). Les arbres attendent.
			_process_terrain_queue(budget * 3 / 4)
			if perf_on:
				_perf("terrain_file", at)
				at = Time.get_ticks_usec()
			_process_far_queue(maxi(start + budget - Time.get_ticks_usec(), FAR_MIN_USEC))
			if perf_on:
				_perf("lointain", at)
			return
	_process_terrain_queue(budget / 2)
	if perf_on:
		_perf("terrain_file", at)
		at = Time.get_ticks_usec()
	_process_tree_queue(maxi(start + budget * 5 / 8 - Time.get_ticks_usec(), 300))
	_process_detail_queue(maxi(start + budget * 3 / 4 - Time.get_ticks_usec(), 300))
	if perf_on:
		_perf("arbres_file", at)
		at = Time.get_ticks_usec()
	_process_far_queue(maxi(start + budget - Time.get_ticks_usec(), FAR_MIN_USEC))
	if perf_on:
		_perf("lointain", at)
		at = Time.get_ticks_usec()
	var left := start + budget - Time.get_ticks_usec()
	if left > 500 and not terrain_queue.is_empty():
		_process_terrain_queue(left)
		if perf_on:
			_perf("terrain_file", at)

# Même chose que _process, chaque tâche chronométrée à part (mesures seulement : tools/mesure_tout.gd, mesure_perf.gd).
# Chantier d'optimisation (après 0.0.8.89) : une ligne par tâche (avant : sept tâches comptées ensemble, et _update_looked
# et _step_stuck_spears, ajoutées depuis, manquaient) ; tests/mesure_test.gd vérifie que les deux fonctions font les mêmes
# appels. Une tâche ajoutée à _process s'ajoute ici aussi.
func _process_measured(delta: float) -> void:
	var at := Time.get_ticks_usec()
	_update_fps(delta)
	at = _perf_next("compteur_images", at)
	_update_ring()
	at = _perf_next("anneau", at)
	_update_day(delta)
	at = _perf_next("jour_nuit", at)
	_update_fire(delta)
	at = _perf_next("feu", at)
	_update_bags(delta)
	at = _perf_next("sacs", at)
	_update_map(delta)
	at = _perf_next("carte", at)
	_update_looked(delta)
	at = _perf_next("regard", at)
	_update_health(delta)
	at = _perf_next("vie", at)
	if not sliding_trees.is_empty():
		_update_slides(delta)
		at = _perf_next("arbres_qui_glissent", at)
	_update_collisions()
	at = _perf_next("collisions", at)
	_update_underwater()
	at = _perf_next("sous_l_eau", at)
	_update_water(delta)
	at = _perf_next("eau", at)
	_update_animals(delta)
	animal_gesture.update(delta)
	at = _perf_next("animaux", at)
	_update_pelote(delta)
	_update_ball(delta)
	at = _perf_next("animaux", at)
	played_since_save += delta
	if not menu_open:
		played += delta
	_step_regrow(delta)
	at = _perf_next("repousse", at)
	_step_stuck_spears(delta)
	at = _perf_next("epieux_plantes", at)
	_step_notebook()
	at = _perf_next("carnet", at)
	autosave_time += delta
	_point_time += delta
	if _save_due(delta):
		at = Time.get_ticks_usec()
		save_now(_due_kind())
		at = _perf_next("sauvegarde", at)
	_pump_saves()
	notice_time = maxf(0.0, notice_time - delta)
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var hit: Dictionary = player.get_target()
	_update_aim_box(hit, captured)
	_raise_view(delta)
	at = _perf_next("visee", at)
	var here := player_coordinates()
	if Zones.zone_of(here) != zone_center:
		update_zones(here)
	at = _perf_next("zones_liste", at)
	process_zone_queue()
	at = _perf_next("zones_file", at)
	_settle_terrain(delta)
	at = _perf_next("gravite", at)
	_process_hide_queue()
	at = _perf_next("cacher", at)
	update_terrain_view(false, Vector2i(floori(player.position.x / SmoothTerrain.ZONE_SIZE), floori(player.position.z / SmoothTerrain.ZONE_SIZE)))
	at = _perf_next("terrain_vue", at)
	_step_arrival(delta)
	at = _perf_next("brume", at)
	var work_at := Time.get_ticks_usec()
	_process_background_work()
	last_work_usec = Time.get_ticks_usec() - work_at
	at = _perf_next("travail_de_fond", at)
	_update_pebble_blocks()
	at = _perf_next("cailloux", at)
	_warm_models()
	at = _perf_next("arbres_avance", at)
	# Le texte du bois visé : en jeu, calculé seulement souris capturée. La fenêtre de mesure ne la capture jamais : ici il
	# est toujours calculé (pour être compté), et affiché comme en jeu.
	var wood_hint := ground_wood_hint(hit)
	hint.text = notice if notice_time > 0.0 else (wood_hint if captured else "")
	at = _perf_next("indice_bois", at)
	# 0.0.9.21 : la barre « Trouver » (0.0.9.19, #361) aussi.
	_update_find_bar()
	at = _perf_next("trouver", at)
	_update_coordinates()
	_perf("coordonnees", at)

# level : 0 = −, 1 = Par défaut, 2 = + (textes complets d'avant 0.0.3.3), selon Synthèse des textes.
# 0.0.5.11 : plus affiché (page Comment jouer retirée) ; gardé comme résumé des commandes, vérifié par les tests.
static func get_help_text(level: int = 2) -> String:
	if level == 0:
		return "ZQSD : marcher. ↑ ↓ + A : vitesse (⌫ ⌫ : défaut). Espace : sauter ; deux fois : voler. Clic gauche : creuser ; droit : poser, aplanir ou lisser (Alt + B).
Molette ou 1 à 0 : barre d'objets ; I : inventaire ; B + molette : taille. Échap : pause. F1 : mondes. F2 : vue."
	if level == 1:
		return "ZQSD / WASD : marcher (← → : de côté). Souris : regarder. Espace : sauter.
Y : se baisser. Ctrl : courir, Maj sur le Web (mode dans Contrôles).
↑ ↓ + A : tout le déplacement plus ou moins vite ; + W : marche, + Ctrl : course,
⌫ + touche : par défaut ; ⌫ deux fois : tout.
Espace deux fois : voler (Espace monte, Y descend) ; encore deux fois : arrêter.
Pinceau (Alt + B) : creuser, casser, ramasser, poser… la forme et la taille ; Alt + molette : Auto et vos favoris ;
B + molette : taille. Molette ou 1 à 0 : barre d'objets. I : inventaire.
Échap : pause. F1 : liste des mondes. F3 : Informations.
F2 : vue (première personne, de derrière, de devant).
Portée : %d blocs. Maximum : %d blocs, hauteur %d (Y 0 sur le sol plat).
Sauvegarde : toute seule (à régler dans Paramètres généraux), ou par le menu Échap.
Touches modifiables : Paramètres → Contrôles." % [int(PlayerScript.REACH), MAX_BLOCKS, MAX_BUILD_HEIGHT]
	return "ZQSD / WASD : marcher ; ← → : aller de côté. Souris : regarder. Espace : sauter.
Y : se baisser. Ctrl : courir (Maj sur le Web). Modes dans Contrôles : Maintenir, Basculer,
et pour courir Maintenir conditionnel (un appui lance la course ; s'arrêter,
sauter, se baisser ou la pause l'arrêtent, puis il faut réappuyer sur Ctrl).
↑ + A maintenus : tout le déplacement (marche, course, baissé, vol) de plus en plus rapide ;
↓ + A : de plus en plus lent. ↑ ou ↓ avec W : la marche seule ; avec Ctrl : la course seule ;
avec clic gauche ou droit : rien pour l'instant (un clic = un geste sur le terrain).
Ces touches font bouger les barres de Paramètres → Attributs elles-mêmes : chacune s'arrête au bord du rouge
dans un monde par défaut, au bout de la barre en mode développeur.
Les barres restent comme ça (enregistrées avec le monde). A ou W tenus avec ↑, ↓ ou ⌫ ne font pas bouger.
⌫ + la même touche (A, W, R, clic) : cette valeur par défaut ;
⌫ deux fois : tout par défaut.
Voler : Espace deux fois (rapidement) ; en vol, pas de gravité, Espace maintenu monte,
Y maintenu descend ; Espace deux fois à nouveau : on retombe. Vitesses dans Attributs → Voler,
↑ ↓ comptent aussi en vol. R en vol : voler vite.
Nager : dans l'eau profonde, on flotte ; Espace maintenu monte, Y maintenu plonge (ou avancer en regardant en bas) ;
R : nager vite ; Espace contre la rive : sortir de l'eau. Les rivières emportent doucement vers l'aval.

Terrain lisse (sous-cellules de 50 cm, 8 par bloc de 1 m). Pinceau (Alt + B) : clic gauche, quoi faire (creuser, casser,
ramasser…), la forme et la taille ; clic droit : Poser (la matière en main), Aplanir (sol mis à la hauteur visée)
ou Lisser (formes adoucies). Alt + molette : Auto et vos favoris. B + molette : taille ; trop grand pour ce qu'on tient : contour rouge.
Le choix s'affiche en bas quand on le change. Poser : jusqu'à 40 blocs de haut.
Sous le gazon : 5 m de terre qu'on peut creuser, 10 m de pierre et 10 m de pierre sombre (à la pioche), puis la Roche-mère, incassable.
Les blocs posés avant sont conservés ; plus de casse ni de pose de blocs pour l'instant.

Barre d'objets (molette ou 1 à 0) : l'objet en main. I : inventaire (Créatif : Matériaux naturels, Outils ; Survie : 4 cases). Avec la pioche, le clic gauche casse aussi la pierre.
Le sable reste immobile, même sans support.

Échap : pause et souris libre. Reprendre / Échap : retour direct au jeu.
Le clic de capture ne casse ni ne pose. F1 : liste des mondes.
F3 : Informations du monde (jeu en pause).
F2 : changer de vue, première personne, de derrière, puis de devant (on voit son personnage).

Portée : %d blocs. Base protégée. Maximum : %d blocs présents.
Hauteur maximale : %d blocs au-dessus du sol plat (sommet à Y %d).
Construction : %s.
%s

Sauvegarde : toute seule (à régler dans Paramètres généraux), par le menu Échap, et en quittant le monde.
Touches modifiables (clavier, clics, molette) : Paramètres → Contrôles, aussi depuis la pause." % [int(PlayerScript.REACH), MAX_BLOCKS, MAX_BUILD_HEIGHT, MAX_BUILD_HEIGHT, build_range_text(), COORDINATES_NOTE]

func get_world_info_text(level: int = 2) -> String:
	# Position du joueur (0.0.3.14), en tête, à tous les niveaux de détail.
	var who: String = CharacterPreview.CHARACTERS.get(player.character, CharacterPreview.CHARACTERS.boy14).name
	if CharacterPreview.is_human(player.character):
		who += ", " + CharacterPreview.SKINS.get(player.skin, CharacterPreview.SKINS.light).name.to_lower()
	return "Votre position actuelle : %s
Personnage : %s
%s
%s
%s
%s" % [coordinates_text(), who, _stats_text(), zones_text(), animals_text(), _world_info_body(level)]

func _stats_text() -> String:
	# 0.1.1.3 (#289) : le monde de test n'a ni date de création ni ouvertures comptées.
	if is_test_world():
		return "Temps de jeu : %s" % WorldMetadata.duration_text(played_since_save)
	return WorldMetadata.stats_text(creation_text, world_stats, float(world_stats.get("temps_de_jeu", 0.0)) + played_since_save)

# 0.0.5.1 : mesures en direct (aussi dans le navigateur) : zones, temps de chargement et de recalcul, images/s.
func zones_text() -> String:
	return "Zones de %d m chargées : %d (distance %d) · zone : %.1f ms · recalcul : %.1f ms · %d images/s" % [Zones.ZONE_SIZE, loaded_zones.size(), load_distance, last_zone_load_ms, last_section_ms, Engine.get_frames_per_second()]

# Lignes ajoutées au mode quand le mode développeur, ou le Créatif (0.1.2.4), a déjà servi (vide sinon).
func _used_note() -> String:
	return ("\n" + DEVELOPER_USED_NOTE if developer_used else "") + ("\n" + CREATIVE_USED_NOTE if creative_used and not is_test_world() else "")

# Le compteur ne refait son texte que deux fois par seconde pendant le jeu.
func _update_fps(delta: float) -> void:
	fps_elapsed += delta
	if fps_elapsed < FPS_INTERVAL:
		return
	fps_elapsed = fmod(fps_elapsed,FPS_INTERVAL)
	fps_label.text = "FPS : %d" % Engine.get_frames_per_second()

# 0.1.1.2 (#415) : le menu s'ouvre et la partie continue (ou l'option vient d'être activée dans le menu) : le geste en cours
# s'arrête, sans son effet (rien de mangé, lancé ni posé) ; le panneau du pinceau et la liste de la boussole se ferment ; un cadeau
# ouvert se referme et revient après. Vraie pause : rien ne change, le jeu reprend où il était.
func _on_menu_opened() -> void:
	_stop_gestures.call_deferred()

func _stop_gestures() -> void:
	if not menu_open or not is_inside_tree() or get_tree().paused or not is_instance_valid(player):
		return
	eat_time = -1.0
	eat_chain = false
	player.stop_gestures()
	animal_gesture.stop()
	close_brush_menu()
	if is_instance_valid(detector_hud) and detector_hud.choosing:
		detector_hud.close_list()
	if gift_open:
		close_gift()
		_gift_when_free()

func _notification(what: int) -> void:
	if what == NOTIFICATION_UNPAUSED and menu_open:
		_on_menu_opened()
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and not save_id.is_empty():
		_follow_folder()
	# 0.0.8.13 : monde fermé : les fils de calcul du terrain s'arrêtent.
	if what == NOTIFICATION_PREDELETE and terrain_workers != null:
		terrain_workers.stop()
		terrain_workers = null
	if is_instance_valid(fps_label) and what in [NOTIFICATION_PAUSED,NOTIFICATION_UNPAUSED]:
		fps_label.visible = what == NOTIFICATION_UNPAUSED
		fps_elapsed = 0.0

func _read_creation_date() -> void:
	# 0.1.3.6 : avant toute lecture, un .tmp resté seul reprend son nom ; un fichier tenu par un autre programme : on insiste, 2,5 s au plus en tout.
	Store.Files.insist(not save_folder.is_empty())
	held_file = Store.put_back(save_folder)
	if not save_folder.is_empty() and Store.Files.busy(save_folder.path_join(Store.BASE_FILE)):
		held_file = Store.BASE_FILE
	save_id = "" if save_folder.is_empty() or Folders.data_of(save_folder).is_empty() else str(Folders.read(save_folder.path_join(Store.BASE_FILE)).get("id", ""))
	creation_text = WorldMetadata.read_creation(save_folder)
	world_stats = WorldMetadata.read_stats(save_folder)

static func format_creation_date(value: Variant) -> String:
	return WorldMetadata.format_creation_date(value)

func _world_info_body(level: int) -> String:
	if is_test_world():
		return "Monde de test : 64 × 64 m, entouré d'un mur invisible.
Tout y est au moins une fois : arbres, plantes, rochers, matières du sol, étang, colline, grotte et animaux.
Tout neuf à chaque entrée : rien n'est enregistré.
Mode : %s" % world_mode_text + _used_note()
	if level == 0:
		return "Monde : %s · Graine : %d
Mode : %s" % [world_name, terrain_seed, world_mode_text] + _used_note()
	if level == 1:
		return "Monde : %s
Graine : %d
Mode : %s
Base %d × %d, plage de sable d'environ %d m².
Constructions sauvegardées." % [world_name, terrain_seed, world_mode_text, int(base_size.x), int(base_size.z), sand_area()] + _used_note()
	var mode_line := "Mode : %s — %s" % [world_mode_text, "attributs de Paramètres → Attributs" if developer_mode else "attributs par défaut, non modifiables"]
	mode_line += _used_note()
	return "Monde : %s
Graine : %d
%s

Relief selon la graine : collines jusqu'à 3 m, petites bosses, parfois une crête abrupte ou un trou,
petits et grands déserts de sable ; plat autour de l'apparition ; en herbe ;
une plage de sable d'environ %d m² à une dizaine de mètres de l'apparition.
Sous-sol : %s (à casser à la pioche), puis la Roche-mère incassable.

Base plate : largeur %d × longueur %d blocs (%s), sol à Y 0
Construction : hauteur maximale %d blocs au-dessus du sol plat (sommet à Y %d), %s.
%s

Nom, graine, mode, constructions et position sauvegardés." % [world_name, terrain_seed, mode_line, sand_area(), ("5 m de terre, 20 m de pierre et 20 m de pierre sombre" if int(generation_options.get("version", 0)) >= 19 else "5 m de terre, 10 m de pierre et 10 m de pierre sombre"), int(base_size.x), int(base_size.z), base_range_text(_half_zones()), MAX_BUILD_HEIGHT, MAX_BUILD_HEIGHT, build_range_text(_half_zones()), COORDINATES_NOTE]
# 0.0.7.24 : le lointain avance toujours un peu à chaque image (jamais affamé par le terrain).
const FAR_MIN_USEC := 800

func _set_hud_visible(on: bool) -> void:
	if is_instance_valid(hud_layer):
		hud_layer.visible = on
	if is_instance_valid(inventory_ui):
		inventory_ui.visible = on

func _exit_tree() -> void:
	GameSounds.set_muffle(0.0)
	if _cave_reverb != null:
		for bus_name: String in CAVE_ECHO_BUSES:
			var bus := AudioServer.get_bus_index(bus_name)
			for index in range(AudioServer.get_bus_effect_count(bus) - 1, -1, -1):
				if AudioServer.get_bus_effect(bus, index) == _cave_reverb:
					AudioServer.remove_bus_effect(bus, index)
		_cave_reverb = null
