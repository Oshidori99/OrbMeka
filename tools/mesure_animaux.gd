extends SceneTree
# 0.0.9.51 (optimisation des animaux) : l'ancien code des animaux et celui du jeu vivent côte à côte dans le MÊME monde, aux
# mêmes images : même graine, même hasard, même joueur, même heure. À chaque image, tout est comparé, au bit près : chaque
# animal (place, état, humeur, but…), le tirage au hasard, les familles, les cris et les coups, ce qui est dessiné, ce qui
# serait enregistré. « Même comportement » se prouve ; et chacun est chronométré : le gain aussi.
#   .\tools\mesurer.ps1 -Animaux C:\dossier\de\l\ancien\scripts\animals -Carte 0
# Variables : ANCIEN (dossier des anciens fichiers .gd de scripts/animals ; vide : ceux du jeu, un témoin : aucun écart, même
# vitesse), GRAINE, QUALITE, ETAPES_ANIMAUX (défaut : toutes), SUIVI (1 : le numéro de chaque image, pour trouver un arrêt).
const Generation = preload("res://scripts/terrain/world_generation.gd")
const UserSettings = preload("res://scripts/menus/user_settings.gd")
const Essais = preload("res://tools/essais.gd")
const Diagnostic = preload("res://scripts/diagnostic/diagnostic.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const SOURCE := "res://scripts/animals/"
const DT := 1.0 / 30.0
const SHOWN_GAPS := 12

var app: Control
var world: Node3D
var old_one: Node3D
var new_one: Node3D
var gaps := 0
var frame_count := 0
var times := [PackedInt32Array(), PackedInt32Array()]
var stage := ""
var signals := [[], []]
var animal_fields: Array = []
var family_fields: Array = []
var rng := RandomNumberGenerator.new()
# Champs qui n'ont pas à être pareils : des liens vers d'autres familles (comparés par leur numéro), des caches, la place d'un
# modèle animé (une place en vaut une autre : ce qui est dessiné est comparé animal par animal).
const SKIPPED := ["host", "members", "info", "source", "trees", "tree", "slot"]

func _env(name: String, fallback: String) -> String:
	var value := OS.get_environment(name)
	return fallback if value.is_empty() else value

func report(key: String, value: Variant) -> void:
	print("MESURE %s = %s" % [key, str(value)])

func _initialize() -> void:
	process_frame.connect(_every_frame)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	root.gui_disable_input = true
	root.set_disable_input(true)
	AudioServer.set_bus_mute(0, true)
	call_deferred("_run")

func _every_frame() -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not AudioServer.is_bus_mute(0):
		AudioServer.set_bus_mute(0, true)
	if DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0

func _wait(count: int) -> void:
	for index in range(count):
		await process_frame

func _wait_built() -> void:
	await _wait(10)
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 30000 and not Diagnostic.built(world):
		await process_frame

# --- Les deux codes ---

# L'ancien code, copié à part, ses « preload » ramenés à sa copie : les deux vivent ensemble sans se mélanger.
func _load_old() -> GDScript:
	var from := _env("ANCIEN", "")
	if from.is_empty():
		from = ProjectSettings.globalize_path(SOURCE)
	var folder := Essais.dossier("animaux-anciens")
	for name in DirAccess.get_files_at(from):
		if not name.ends_with(".gd"):
			continue
		var text := FileAccess.get_file_as_string(from.path_join(name)).replace(SOURCE, folder + "/")
		var file := FileAccess.open(folder.path_join(name), FileAccess.WRITE)
		file.store_string(text)
		file.close()
	return load(folder.path_join("animals.gd"))

func _make(script: GDScript, side: int) -> Node3D:
	var made: Node3D = script.new()
	made.setup(world, world.terrain, world.terrain_seed, world.animal_versions, world.is_compat(), true, {})
	made.name = "AnimauxAnciens" if side == 0 else "AnimauxDuJeu"
	for name in ["ate", "attacked", "defeated", "roused", "voiced", "ball_brought"]:
		if made.has_signal(name):
			made.connect(name, _heard.bind(name, side) if name != "ate" else _heard.bind(name, side))
	made.ball_take = func(_animal, _family) -> bool: return true
	made.ball_drop = func(_animal, _family, at: Vector3, _push: Vector3) -> void: made.ball_at = at
	world.add_child(made)
	return made

# Un cri, un coup, un repas : noté pour chacun des deux, et comparé.
func _heard(a = null, b = null, c = null, d = null, e = null, f = null) -> void:
	var values := [a, b, c, d, e, f].filter(func(value) -> bool: return value != null)
	var side: int = values.pop_back()
	var words := PackedStringArray()
	for value in values:
		words.append("%s:%d" % [value.get("species") if value.get("species") != null else "rang", int(value.get("id")) if value.get("id") != null else int(value.get("rank"))] if value is RefCounted else str(value))
	signals[side].append(" ".join(words))

static func _fields(thing: RefCounted) -> Array:
	var names := []
	for property: Dictionary in thing.get_property_list():
		if int(property.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and not property.name in SKIPPED:
			names.append(property.name)
	return names

# --- Comparer ---

func _gap(what: String, one: Variant, two: Variant) -> void:
	gaps += 1
	if gaps <= SHOWN_GAPS:
		report("ecart", "%s, image %d : %s : %s contre %s" % [stage, frame_count, what, str(one).left(300), str(two).left(300)])

func _same(what: String, one: Variant, two: Variant) -> void:
	if typeof(one) != typeof(two) or one != two:
		if one is float and two is float and is_nan(one) and is_nan(two):
			return
		_gap(what, one, two)

func _compare(every: bool) -> void:
	_same("hasard", old_one.rng.state, new_one.rng.state)
	for name in ["clock", "thinks", "picks", "births", "caught_up", "dirty", "observer", "observer_speed", "observer_holds", "ball_at", "ground_food", "_far_at", "_level_wait", "meetings", "gone_trees"]:
		_same(name, old_one.get(name), new_one.get(name))
	_same("familles proches", old_one.near.map(_number), new_one.near.map(_number))
	_same("familles lointaines", old_one.far.map(_number), new_one.far.map(_number))
	_same("mordeurs", old_one._biters.size(), new_one._biters.size())
	_same("cris et coups", signals[0], signals[1])
	signals = [[], []]
	if every:
		_same("nombre de familles", old_one.families.size(), new_one.families.size())
		for index in range(mini(old_one.families.size(), new_one.families.size())):
			_family(old_one.families[index], new_one.families[index])
	else:
		for index in range(mini(old_one.near.size(), new_one.near.size())):
			_family(old_one.near[index], new_one.near[index])
	_drawing()

func _number(family) -> String:
	return "%s %d" % [family.species, family.id]

func _family(one, two) -> void:
	for name in family_fields:
		_same("%s, %s" % [_number(one), name], one.get(name), two.get(name))
	_same("%s, hôte" % _number(one), _number(one.host) if one.host != null else "", _number(two.host) if two.host != null else "")
	_same("%s, membres" % _number(one), one.members.size(), two.members.size())
	for index in range(mini(one.members.size(), two.members.size())):
		var a = one.members[index]
		var b = two.members[index]
		for name in animal_fields:
			if a.get(name) != b.get(name):
				_same("%s, animal %d, %s" % [_number(one), index, name], a.get(name), b.get(name))
		if a.tree != b.tree:
			_gap("%s, animal %d, arbre" % [_number(one), index], a.tree, b.tree)

# Les modèles animés se comparent par animal : une place en vaut une autre.
func _animated(view: Node3D) -> Dictionary:
	var ranked := {}
	for slot: Dictionary in view.slots:
		if slot.animal != null:
			ranked["%s, animal %d" % [_number(slot.family), slot.animal.rank]] = slot
	var names := ranked.keys()
	names.sort()
	var found := {}
	for name: String in names:
		found[name] = ranked[name]
	return found

func _lit(slot: Dictionary) -> bool:
	return bool(slot.models[slot.species].get("lit", false))

# Ce qui est dessiné : les modèles animés (place, animation, vitesse) et les séries (place et couleur de chacun).
func _drawing() -> void:
	var one: Node3D = old_one.view
	var two: Node3D = new_one.view
	_same("dessin, places", one.slots.size(), two.slots.size())
	var animated := [_animated(one), _animated(two)]
	_same("dessin, animés", animated[0].keys(), animated[1].keys())
	for who: String in animated[0]:
		if not animated[1].has(who):
			continue
		var a: Dictionary = animated[0][who]
		var b: Dictionary = animated[1][who]
		_same("dessin, %s, espèce" % who, a.species, b.species)
		_same("dessin, %s, animation" % who, a.clip, b.clip)
		if not is_equal_approx(a.rate, b.rate):
			_gap("dessin, %s, vitesse" % who, a.rate, b.rate)
		_same("dessin, %s, visible" % who, a.node.visible, b.node.visible)
		_same("dessin, %s, où" % who, a.node.transform, b.node.transform)
		var red := [_lit(a), _lit(b)]
		_same("dessin, %s, éclat rouge" % who, red[0], red[1])
	var series := [one, two].map(func(view: Node3D) -> Dictionary:
		var found := {}
		for child in view.get_children():
			# Vide : créée d'avance, ou plus personne : rien de dessiné.
			if child is MultiMeshInstance3D and child.multimesh.visible_instance_count > 0:
				found[str(child.name)] = child
		return found)
	var names := [series[0].keys(), series[1].keys()]
	names[0].sort()
	names[1].sort()
	_same("dessin, séries", names[0], names[1])
	for name in series[0]:
		if not series[1].has(name):
			continue
		var a: MultiMesh = series[0][name].multimesh
		var b: MultiMesh = series[1][name].multimesh
		var used := a.visible_instance_count
		_same("dessin, %s, nombre" % name, used, b.visible_instance_count)
		# Une noisette portée suit la gueule, donc l'instant de l'animation du modèle (une autre place : un autre instant).
		if used <= 0 or DisplayServer.get_name() == "headless" or name == "Noisettes portées":
			continue
		var stride := 12 + (4 if a.use_custom_data else 0) + (4 if a.use_colors else 0)
		_same("dessin, %s, places" % name, a.buffer.slice(0, used * stride), b.buffer.slice(0, used * stride))

# --- Une image ---

func _step(delta: float) -> void:
	frame_count += 1
	var player: CharacterBody3D = world.player
	var before := player.global_position
	var after := []
	# Un coup l'un d'abord, un coup l'autre : ce que le premier garde en mémoire (sol, arbres) sert au second.
	var order := [0, 1] if frame_count % 2 == 0 else [1, 0]
	for side: int in order:
		player.global_position = before
		var one: Node3D = old_one if side == 0 else new_one
		var start := Time.get_ticks_usec()
		one.update(delta)
		times[side].append(Time.get_ticks_usec() - start)
		after.append(player.global_position)
	_same("joueur repoussé", after[0], after[1])
	_compare(frame_count % 30 == 0)

func _both(action: Callable) -> void:
	_same("réponse", action.call(old_one), action.call(new_one))

# Le même animal des deux côtés : le plus proche du joueur, d'une espèce donnée ou non.
func _nearest(species := "") -> Array:
	var best := [-1, -1]
	var best_gap := INF
	for at in range(old_one.near.size()):
		var family = old_one.near[at]
		if not species.is_empty() and family.species != species:
			continue
		for rank in range(family.members.size()):
			var gap: float = family.members[rank].position.distance_to(world.player.global_position)
			if gap < best_gap and family.members[rank].dying <= 0.0:
				best_gap = gap
				best = [at, rank]
	return best

func _pair(found: Array, one: Node3D) -> Array:
	var family = one.near[found[0]]
	return [family.members[found[1]], family]

func _put(at: Vector2, look := Vector2.INF) -> void:
	world.player.global_position = Vector3(at.x, world.terrain.height_at(at.x, at.y) + 0.05, at.y)
	if look != Vector2.INF and look.distance_to(at) > 0.01:
		var direction := (look - at).normalized()
		world.player.rotation.y = atan2(-direction.x, -direction.y)
		world.player.camera.rotation.x = -0.12

func _hold(item: String) -> void:
	world.inventory.put("bar", 0, {})
	if not item.is_empty():
		world.inventory.put("bar", 0, {"objet": item, "pile": [{}]})
	world.inventory.select(0)

# --- Les étapes ---

func _stage(name: String, frames: int, body: Callable) -> void:
	var wanted := _env("ETAPES_ANIMAUX", "").split(",", false)
	if not wanted.is_empty() and not name in wanted:
		return
	stage = name
	times = [PackedInt32Array(), PackedInt32Array()]
	var known := gaps
	var animals_seen := 0
	for index in range(frames):
		if not _env("SUIVI", "").is_empty():
			print("%s %d" % [name, index])
		await body.call(index)
		_step([DT, DT, DT, DT * 0.5, DT, DT * 2.5][index % 6] if name != "marche" else DT)
		for family in new_one.near:
			animals_seen += family.members.size()
		await process_frame
	report("%s.images" % name, frames)
	report("%s.animaux_proches" % name, "%.0f" % (float(animals_seen) / frames))
	var old_time := _times(times[0])
	var new_time := _times(times[1])
	report("%s.ancien_ms" % name, "%.3f (images ordinaires %.3f, plus de 2 ms : %d, la plus longue %.1f)" % old_time)
	report("%s.nouveau_ms" % name, "%.3f (images ordinaires %.3f, plus de 2 ms : %d, la plus longue %.1f), gain %.0f %%, images ordinaires %.0f %%" % (new_time + [100.0 * (1.0 - new_time[0] / maxf(old_time[0], 0.001)), 100.0 * (1.0 - new_time[1] / maxf(old_time[1], 0.001))]))
	report("%s.ecarts" % name, gaps - known)

# Moyenne, moyenne sans les 5 % les plus longues, nombre au-delà de 2 ms, la plus longue (ms).
static func _times(list: PackedInt32Array) -> Array:
	var sorted := list.duplicate()
	sorted.sort()
	var kept := maxi(roundi(sorted.size() * 0.95), 1)
	var total := 0
	var plain := 0
	var long := 0
	for index in range(sorted.size()):
		total += sorted[index]
		if index < kept:
			plain += sorted[index]
		if sorted[index] > 2000:
			long += 1
	return [total / 1000.0 / maxi(sorted.size(), 1), plain / 1000.0 / kept, long, sorted[sorted.size() - 1] / 1000.0]

# Le trajet de mesure_tout.gd : départ → forêt → bord du lac, à 6 m/s.
func _walk(index: int) -> void:
	var stops: Array = []
	for name in ["depart", "foret", "lac"]:
		stops.append(Diagnostic.spot_target(world, name)[0])
	var done := index * 6.0 * DT
	var first: float = (stops[0] as Vector2).distance_to(stops[1])
	var from: Vector2 = stops[0] if done < first else stops[1]
	var to: Vector2 = stops[1] if done < first else stops[2]
	var along := done if done < first else done - first
	_put(from.lerp(to, clampf(along / maxf(from.distance_to(to), 0.01), 0.0, 1.0)), to + (to - from))

# La nuit dans la forêt, à pas lents, en tournant.
func _night(index: int) -> void:
	world.day_cycle = "cycle"
	world.day_time = 60.0 + index * 0.02
	var center: Vector2 = Diagnostic.spot_target(world, "foret")[0]
	_put(center + Vector2.from_angle(index * 0.01) * 14.0, center)

# Tout près des animaux : accroupi, une noisette ou une pomme en main, des caresses, des coups, une balle, des œufs.
func _close(index: int) -> void:
	world.day_time = 600.0 + index * 0.5
	world.player.crouching = index % 200 < 100
	if index % 150 == 0:
		var species: String = ["ecureuil", "renard", "sphere", "rat_demon", "brioche", "ecureuil"][(index / 150) % 6]
		_hold(["noisette", "pomme", "noisette", "", "ronronnelle", ""][(index / 150) % 6])
		var ahead: Vector3 = world.player.global_position - world.player.global_transform.basis.z * 2.5
		ahead.y = world.terrain.height_at(ahead.x, ahead.z)
		_both(func(one: Node3D) -> bool: return one.place_animal(species, ahead))
	var found := _nearest()
	if found[0] < 0:
		return
	if index % 25 == 0:
		var animal = _pair(found, old_one)[0]
		_put(Vector2(animal.position.x, animal.position.z) + Vector2.from_angle(index) * 1.6, Vector2(animal.position.x, animal.position.z))
	var item: String = str(world.inventory.held().get("objet", ""))
	match index % 60:
		10:
			_both(func(one: Node3D) -> bool: return one.pet(_pair(found, one)[0], _pair(found, one)[1]))
		20:
			_both(func(one: Node3D) -> bool: return one.feed(_pair(found, one)[0], _pair(found, one)[1], item))
		30:
			_both(func(one: Node3D) -> String: return one.strike(_pair(found, one)[0], _pair(found, one)[1], 6, world.player.global_position))
		40:
			var toy: Vector3 = world.player.global_position + Vector3(2.0, 0.0, 1.0)
			_both(func(one: Node3D) -> bool: one.ball_thrown(toy); return true)
		50:
			_both(func(one: Node3D) -> bool: return not one.animal_on_ray(world.player.camera.global_position, -world.player.camera.global_transform.basis.z, 12.0).is_empty())
	if index % 400 == 399:
		_both(func(one: Node3D) -> bool: one.remove_animal(_pair(found, one)[0], _pair(found, one)[1]); return true)

# Creuser et poser sous eux, un arbre coupé.
func _dig(index: int) -> void:
	world.day_time = 700.0
	var found := _nearest("ecureuil" if index % 80 < 40 else "")
	if found[0] < 0:
		return
	var animal = _pair(found, old_one)[0]
	if index % 40 == 0:
		_put(Vector2(animal.position.x, animal.position.z) + Vector2(6.0, 2.0), Vector2(animal.position.x, animal.position.z))
		var base: Vector3i = SmoothTerrain.point_of(animal.position)
		var updates := {}
		for dx in range(-2, 3):
			for dz in range(-2, 3):
				for dy in range(0, 4):
					updates[base + Vector3i(dx, -dy if index % 80 == 0 else dy, dz)] = [world.terrain.DUG, -1] if index % 80 == 0 else [world.terrain.ADDED, world.terrain.DIRT]
		world._apply_terrain(updates)
		_both(func(one: Node3D) -> bool: one.terrain_changed(updates.keys()); return true)
	if index % 90 == 45:
		var trees: Array = old_one.territory_trees(_pair(found, old_one)[1])
		# Les deux la demandent (elle garde le moment où elle a été faite).
		new_one.territory_trees(_pair(found, new_one)[1])
		if not trees.is_empty():
			var id := str(trees[0].id)
			_both(func(one: Node3D) -> bool: one.gone_trees[id] = true; return true)

# Sauts d'un bout à l'autre du monde : familles qui naissent, s'éloignent, se rattrapent.
func _jumps(index: int) -> void:
	world.day_time = fposmod(index * 7.0, 1440.0)
	# Un nombre impair : chacun des deux passe le premier un saut sur deux (il lit alors les arbres pour l'autre).
	if index % 61 == 0:
		_put(Vector2(rng.randf_range(-330.0, 330.0), rng.randf_range(-330.0, 330.0)))

# Au bord des lacs : bancs de piranhas, le joueur dans l'eau.
func _lakes(index: int) -> void:
	world.day_time = 500.0
	if index % 100 == 0:
		for family in old_one.by_species.get("piranha", []).slice((index / 100) % 3, (index / 100) % 3 + 1):
			_put(family.home, family.home + Vector2.RIGHT)
			world.player.global_position.y = old_one._surface(family.home.x, family.home.y) - 1.2

# Ce que le jeu prépare d'avance derrière l'écran de chargement (animal_view.gd, warm_next) : une chose par image. L'ancien
# code le créait à l'image où l'animal apparaissait.
func _prepare() -> void:
	if not new_one.view.has_method("warm_next"):
		return
	var steps := PackedInt32Array()
	while steps.size() < 200:
		var start := Time.get_ticks_usec()
		var more: bool = new_one.view.warm_next()
		steps.append(Time.get_ticks_usec() - start)
		if not more:
			break
		await process_frame
	var time := _times(steps)
	report("prepare", "%d choses, %.1f ms en tout, la plus longue %.1f" % [steps.size() - 1, time[0] * steps.size(), time[3]])

func _run() -> void:
	var started := Time.get_ticks_msec()
	rng.seed = 4242
	report("version", ProjectSettings.get_setting("application/config/version", ""))
	report("carte", RenderingServer.get_video_adapter_name())
	report("ancien", _env("ANCIEN", "(témoin : le même code)"))
	var fixture := Essais.dossier("mesure-animaux").path_join("essai.json")
	app = load("res://scenes/main.tscn").instantiate()
	app.settings = UserSettings.new(fixture)
	app.settings.quality_hint_done = true
	app.catalog = load("res://scripts/world/world_catalog.gd").new(fixture + ".worlds")
	app.settings.values.merge(UserSettings.preset_values(_env("QUALITE", "balanced"), false), true)
	root.add_child(app)
	await _wait(5)
	var item: Dictionary = app.catalog.create_world("Animaux", _env("GRAINE", "3463503054"), "default", false, Generation.defaults())
	app.catalog.set_time_option(item.id, "day_cycle", "day")
	app.open_world_loading(item.id)
	while not (is_instance_valid(app.active_world) and app.page == "playing"):
		await process_frame
	world = app.active_world
	world.player.set_physics_process(false)
	world.set_game_mode("survival")
	# Les animaux du monde laissent la place aux deux codes à comparer.
	var kept: Node3D = world.animals
	world.animals = null
	kept.queue_free()
	await _wait(2)
	old_one = _make(_load_old(), 0)
	new_one = _make(load(SOURCE + "animals.gd"), 1)
	animal_fields = _fields(old_one.get_script().Animal.new())
	family_fields = _fields(old_one.get_script().Family.new())
	report("champs_compares", "%d par animal, %d par famille" % [animal_fields.size(), family_fields.size()])
	await _wait_built()
	await _prepare()
	await _stage("marche", 1130, _walk)
	await _stage("nuit", 500, _night)
	await _stage("pres", 900, _close)
	await _stage("creuser", 400, _dig)
	await _stage("sauts", 600, _jumps)
	await _stage("lacs", 300, _lakes)
	stage = "fin"
	_same("ce qui est enregistré", old_one.to_data(), new_one.to_data())
	report("ecarts_en_tout", gaps)
	report("duree_s", (Time.get_ticks_msec() - started) / 1000.0)
	app.return_to_worlds()
	await _wait(5)
	Essais.effacer("mesure-animaux")
	Essais.effacer("animaux-anciens")
	report("fini", 1)
	quit(0 if gaps == 0 else 1)
