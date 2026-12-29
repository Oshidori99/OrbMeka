extends SceneTree
# 0.0.9.8 (#60 Brioche, 1re partie) : Brioche, chat céleste, un seul par monde.
# - Espèce : céleste, unique, ne mange que la Ronronnelle ; ses animations (couché, assis, marche, trot, mange, dort, se
#   frotte, sursaute, feule) ; sa couronne cachée (Brioche céleste, 0.0.9.9) ; modèle lointain ; portrait.
# - Graine : une seule famille, d'un seul, dans son coin (à côté de la première touffe de Ronronnelle) ; aucune avant la
#   génération 35 ; même graine, même coin.
# - Dans le monde : un coup : il sursaute ; deux : il feule ; jamais blessé ; rancune oubliée en moins d'une journée de
#   jeu. Caresse (il accepte) : il se frotte, ronronne, confiance un peu plus haute (une fois par minute au plus) ; sinon
#   il s'éloigne. Humeur du jour. Il va manger à sa touffe. Créatif : celui du monde ne se pose ni ne se retire ; dans un
#   monde sans lui, un seul posé (le reposer le déplace). Sauvegarde : sa confiance reprise.
# - Partout : objet du Créatif, case du carnet, sons (miaou, grognements, ronron en boucle).
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const Species = preload("res://scripts/animals/animal_species.gd")
const Animals = preload("res://scripts/animals/animals.gd")
const AnimalView = preload("res://scripts/animals/animal_view.gd")
const Store = preload("res://scripts/world/world_store.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const Carnet = preload("res://scripts/items/carnet.gd")
const GameSounds = preload("res://scripts/sounds/game_sounds.gd")
const WorldScene = preload("res://scenes/world.tscn")
const FOLDER := "res://.godot/essais/tests/brioche/brioche-test-monde"
# Graine du test des plantes : des forêts de feuillus et une trentaine de touffes de Ronronnelle.
const SEED := 2114718997
const DT := 1.0 / 30.0
const CLIPS := ["couche", "assis", "marche", "trot", "mange", "dort", "frotte", "sursaut", "feule"]
var checks := 0
var failures := 0
var w: Node3D

func _initialize() -> void:
	Essais.du_test("brioche")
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
		await physics_frame

func go_to(spot: Vector2) -> void:
	w.player.global_position = Vector3(spot.x, w.terrain.height_at(spot.x, spot.y) + 0.05, spot.y)
	await frames(30)
	w.finish_terrain()
	await frames(6)

func run(seconds: float) -> void:
	for index in range(roundi(seconds / DT)):
		w.animals.update(DT)

# 0.0.9.39 (#394) : où l'on arrive : à 12 m au moins (18 au plus), sur une place libre, le regard vers lui.
func check_arrival(cat, family, label: String) -> void:
	var here: Vector3 = w.player.position
	var gap := Vector2(here.x - cat.position.x, here.z - cat.position.z).length()
	var ahead: Vector3 = -w.player.camera.global_transform.basis.z
	var toward: Vector3 = (cat.position + Vector3.UP * 0.2 - w.player.camera.global_position).normalized()
	check(gap >= w.ARRIVAL - 0.05 and gap <= w.ARRIVAL + 6.0 and w._arrival_free(Vector2(here.x, here.z)) and ahead.dot(toward) > 0.99, "%s: we arrive %.1f m from him, on a free spot, looking at him" % [label, gap])
	await frames(12)
	w.finish_terrain()
	await frames(6)
	var shape := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.radius = 0.3
	body.height = 1.5
	shape.shape = body
	shape.transform = Transform3D(Basis.IDENTITY, here + Vector3.UP * 1.1)
	shape.exclude = [w.player.get_rid()]
	check(w.get_world_3d().direct_space_state.intersect_shape(shape, 4).is_empty(), "%s: nothing in the way there (real collisions)" % label)

# 0.0.9.39 (#394) : la première rencontre n'est plus gâchée en arrivant ; elle se joue à moins de 10 m : accroupi, ou la
# Ronronnelle en main : 20 % → 50 % ; debout, rien. Il voit la Ronronnelle à 7 m, pas à 8.
func check_first_meeting(cat, family) -> void:
	var kept := [cat.met, cat.trust, cat.grudge]
	var from: Vector3 = w.player.position
	var place: Vector3 = cat.position
	var side := Vector3(from.x - place.x, 0.0, from.z - place.z).normalized()
	cat.met = false
	cat.trust = 0.2
	cat.grudge = 0.0
	# 0.0.9.54 : assis, comme à chaque essai plus bas : une fois sur vingt, il marchait déjà vers nous en arrivant (passé sous
	# 10 m : rencontré), ou fuyait encore l'endroit d'avant.
	cat.state = Species.WATCH
	cat.time_left = 5.0
	cat.fleeing = false
	run(3.0)
	check(not cat.met and not cat.fleeing and is_equal_approx(cat.trust, 0.2), "arrived at 12 m, standing: he stays, the first meeting is still to come")
	var results := []
	for way in ["debout", "accroupi", "ronronnelle"]:
		cat.met = false
		cat.trust = 0.2
		cat.position = place
		cat.state = Species.WATCH
		cat.time_left = 5.0
		w.player.crouching = way == "accroupi"
		w.inventory.put("bar", Inventory.HANDS[0], {"objet": "ronronnelle", "pile": [{}]} if way == "ronronnelle" else {})
		w.player.position = place + side * 12.0
		run(0.3)
		w.player.position = place + side * 9.0
		run(0.3)
		results.append(snappedf(cat.trust, 0.01) if cat.met else -1.0)
	check(results == [0.2, 0.5, 0.5], "first meeting at 9 m: standing 20 %%, crouching 50 %%, Ronronnelle in hand 50 %% (%s)" % str(results))
	w.player.crouching = false
	# Il l'aperçoit à 7 m : il vient ; à 8 m, il reste où il est.
	var came := []
	for gap: float in [8.0, 6.5]:
		cat.trust = 0.9
		cat.position = place
		cat.state = Species.WATCH
		cat.time_left = 5.0
		cat.airborne = false
		cat.fleeing = false
		w.player.position = place + side * gap
		run(1.2)
		came.append(cat.state == Species.WALK or cat.state == Species.BOUND or Vector2(cat.position.x - place.x, cat.position.z - place.z).length() > 0.3)
	check(came == [false, true] and float(family.info.beg_at) > float(family.info.flee_at) and float(family.info.beg_at) < float(family.info.calm_at), "he sees the Ronronnelle at 7 m, not at 8 (%s)" % str(came))
	w.inventory.put("bar", Inventory.HANDS[0], {})
	cat.position = place
	cat.state = Species.REST
	cat.met = kept[0]
	cat.trust = kept[1]
	cat.grudge = kept[2]
	w.player.position = from

func terrain_for(version: int) -> RefCounted:
	var options := Generation.defaults()
	options.version = version
	var terrain := SmoothTerrain.new()
	terrain.setup(SEED, [[Vector2(0.5, 0.5), 9.0]], options)
	return terrain

func open_world(version: int) -> void:
	Store.delete_folder(FOLDER)
	w = WorldScene.instantiate()
	w.terrain_seed = SEED
	w.generation_options = Generation.defaults()
	w.generation_options.version = version
	w.save_folder = FOLDER
	w.load_distance = 4
	root.add_child(w)
	await frames(5)
	w.player.set_physics_process(false)

func close_world() -> void:
	root.remove_child(w)
	w.free()

func _run() -> void:
	# --- A. L'espèce. ---
	var info: Dictionary = Species.SPECIES.brioche
	check(int(info.kind) == Species.CELESTIAL and bool(info.unique) and int(info.version) == 1 and Species.current_versions().get("brioche") == 1, "Brioche is celestial, one per world, appearance version 1")
	check(info.likes == ["ronronnelle"] and not info.has("meat") and not info.has("health") and not info.has("attack"), "he only eats Ronronnelle ; no health, no attack, no meat")
	var states_ok := Species.clip_of(info, Species.REST) == "couche" and Species.clip_of(info, Species.WATCH) == "assis" and Species.clip_of(info, Species.BOUND) == "trot" and Species.clip_of(info, Species.RUB) == "frotte" and Species.clip_of(info, Species.STARTLE) == "sursaut" and Species.clip_of(info, Species.HISS) == "feule"
	check(states_ok and Species.STATE_CLIPS.size() == 19, "his states: lying, sitting, trotting, rubbing, startled, hissing (0.0.9.10 : caresses, play ; 0.0.9.11 : peck, fly)")
	var scene: PackedScene = load(str(info.model))
	var probe: Node = scene.instantiate()
	var player: AnimationPlayer = probe.find_child("AnimationPlayer", true, false)
	var clips_ok := player != null
	for clip: String in CLIPS:
		clips_ok = clips_ok and player.has_animation(clip) and player.get_animation(clip).length >= 0.4
	var crown: Node = probe.find_child("Couronne", true, false)
	check(clips_ok and crown is MeshInstance3D, "model: skeleton with %d animations (%s), crown kept for Brioche céleste" % [CLIPS.size(), ", ".join(CLIPS)])
	# 0.0.9.13 (demandes de l'utilisateur) : sa couronne d'or toujours sur la tête ; plus rapide quand il nous suit, pas pour fuir.
	check(Array(info.get("gold", [])).has("Couronne") and float(info.get("follow_speed", 1.0)) >= 2.0 and float(info.flee) <= 1.6, "golden crown worn; twice as fast when following, flees as before")
	# 0.0.9.35 (#388) : refait : fourrure en coques (vers 80 000 triangles en tout), une matière coupée net, de près seulement ;
	# au loin deux modèles simples ; le même modèle pour le personnage jouable.
	const AnimalFur = preload("res://scripts/animals/animal_fur.gd")
	var triangles := {}
	for part: MeshInstance3D in probe.find_children("*", "MeshInstance3D", true, false):
		triangles[str(part.name)] = part.mesh.surface_get_array_index_len(0) / 3
	var total: int = int(triangles.get("Brioche", 0)) + int(triangles.get("Poils", 0)) + int(triangles.get("Couronne", 0)) + int(triangles.get("Coussin", 0))
	check(total > 70000 and total < 90000 and int(triangles.get("Poils", 0)) > 50000, "Nekoshi's new model: %d triangles with his fur" % total)
	var furry: MeshInstance3D = probe.find_child("Poils", true, false)
	AnimalFur.dress(furry, AnimalFur.reach())
	var fur: StandardMaterial3D = furry.material_override
	check(fur.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR and fur.albedo_texture != null and fur.albedo_texture.get_image().has_mipmaps() and furry.visibility_range_end <= 9.0 and furry.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "his fur: cut out (never sorted), near only, no shadow of its own")
	probe.free()
	var far_probe: Node = (load(str(info.far_model)) as PackedScene).instantiate()
	check(far_probe.find_children("*", "MeshInstance3D", true, false).all(func(part) -> bool: return part.mesh.surface_get_array_index_len(0) / 3 < 5000), "far away: two light still models, crown included")
	far_probe.free()
	const CharacterModel = preload("res://scripts/player/character_model.gd")
	var played: Node3D = CharacterModel.build("brioche", "")
	root.add_child(played)
	var rig: RefCounted = load("res://scripts/player/character_rig.gd").new()
	var moves: Array = []
	if rig.setup(played):
		for step: Array in [[0.0, false], [1.0, false], [4.5, false], [0.0, true]]:
			rig.crouching = step[1]
			rig.update(0.05, step[0], false)
			moves.append(str(rig.player.current_animation) if rig.player != null else "")
	check(moves == ["debout", "marche", "trot", "couche"] and played.find_child("Baton", true, false) == null and played.find_child("Poils", true, false).material_override == AnimalFur.fur(), "playable Nekoshi: the same cat (fur, crown, no staff): stands, walks, trots, lies down when crouching")
	played.free()
	var view := AnimalView.new()
	var entry: Dictionary = view.model("brioche")
	check(entry.scene != null and float(entry.top) > 0.55 and float(entry.top) < 0.65 and entry.poses.has("Assis") and entry.poses.has("Court"), "drawn: height from the body without the crown (%.2f m in the model), far model sitting and running" % float(entry.top))
	view.free()
	var portrait: Texture2D = load(str(info.portrait))
	check(portrait != null and portrait.get_width() == 256, "portrait made in Blender (Créatif, carnet)")

	# --- B. Son coin, tiré de la graine. ---
	var terrain := terrain_for(Generation.VERSION)
	var found: Array = Species.families(terrain, SEED, "brioche", 1)
	var home: Vector2 = terrain.brioche_home()
	var tuft: Vector2 = terrain.ronronnelle_tufts()[0].center
	check(found.size() == 1 and int(found[0].count) == 1 and found[0].home == home and found[0].tuft == tuft and home.distance_to(tuft) < 3.0, "one family of one, in his corner by the first Ronronnelle tuft (%.0f, %.0f)" % [home.x, home.y])
	var again: Array = Species.families(terrain_for(Generation.VERSION), SEED, "brioche", 1)
	check(again.size() == 1 and again[0].home == home and again[0].seed == found[0].seed, "same seed, same corner")
	check(Species.families(terrain_for(34), SEED, "brioche", 1).is_empty(), "generation 34 worlds (no Ronronnelle): no Brioche")

	# --- C. Dans le monde. ---
	await open_world(Generation.VERSION)
	var manager = w.animals
	check(manager != null and manager.by_species.get("brioche", []).size() == 1, "the world has its Brioche")
	await go_to(home + Vector2(5.0, 0.0))
	run(1.0)
	var family = manager.by_species.brioche[0]
	check(family.born and family.members.size() == 1 and manager.near.has(family) and not family.members[0].young, "near the player he is simulated (one adult)")
	var cat = family.members[0]
	var ground_y: float = w.terrain.height_at(cat.position.x, cat.position.z)
	check(Vector2(cat.position.x, cat.position.z).distance_to(home) < float(family.radius) + 2.0 and absf(cat.position.y - ground_y) < 0.6, "he is on the ground, in his corner")
	check(Animals.from_seed(family) and manager.unique_at("brioche").distance_to(cat.position) < 0.01, "the Brioche of the seed (Créatif: he cannot be removed nor moved)")
	# 0.0.9.13 (demande de l'utilisateur) : prendre Brioche dans le Créatif : il vit déjà ici ; on propose d'y aller ; clic
	# droit encore à temps : on y est.
	var before_tp: Vector3 = w.player.global_position
	w.animal_brush = "brioche"
	var aim := {"position": w.player.camera.global_position + Vector3(0.0, -1.5, -1.0), "normal": Vector3.UP}
	w.place_animal_brush(aim)
	var offered: bool = not w.unique_offer.is_empty()
	w.place_animal_brush(aim)
	var arrived: Vector3 = w.player.position
	check(offered and w.unique_offer.is_empty() and Vector2(arrived.x, arrived.z).distance_to(Vector2(cat.position.x, cat.position.z)) >= w.ARRIVAL - 0.05, "Brioche already lives here: asked, then a second right click takes us near him")
	await check_arrival(cat, family, "Créatif")
	w.animal_brush = ""
	w.player.position = before_tp
	# 0.0.9.16 (#352, choix de l'utilisateur) : en Survie, l'objet Brioche dit où il vit et propose d'y aller ; il est utilisé
	# dès qu'on a vu où il vit ; clic droit encore à temps : on y est (quoi qu'on tienne).
	w.set_game_mode(Inventory.SURVIVAL)
	w.inventory.select(Inventory.HANDS[0])
	w.inventory.put("bar", Inventory.HANDS[0], {})
	w.inventory.put("bar", Inventory.HANDS[0], {"objet": "animal_brioche", "pile": [{}]})
	w.animal_brush = "brioche"
	var families_before: int = manager.families.size()
	w.place_animal_brush(aim)
	var told: bool = not w.unique_offer.is_empty() and w.inventory.held().is_empty() and w.notice.contains("%d" % roundi(cat.position.x))
	w.animal_brush = ""
	w.place_animal_brush(aim)
	arrived = w.player.position
	check(told and manager.families.size() == families_before and w.unique_offer.is_empty() and Vector2(arrived.x, arrived.z).distance_to(Vector2(cat.position.x, cat.position.z)) >= w.ARRIVAL - 0.05, "Survie: the Brioche item tells where he lives (used once), a second right click takes us near him, no second Brioche")
	await check_first_meeting(cat, family)
	w.set_game_mode(Inventory.CREATIVE)
	w.player.position = before_tp
	# 0.0.9.39 (#394) : de très loin (sa famille pas simulée), on arrive aussi à 12 m de sa vraie place.
	var far_from: Vector3 = w.player.position
	var gaps := []
	for turn in range(6):
		await go_to(home + Vector2.from_angle(turn) * 230.0)
		run(2.0)
		w.day_time = [720.0, 60.0][turn % 2]
		w.unique_offer = {"species": "brioche", "at": manager.unique_at("brioche"), "until": Time.get_ticks_msec() + 5000}
		w.take_unique_offer()
		run(0.2)
		gaps.append(snappedf(Vector2(w.player.position.x - cat.position.x, w.player.position.z - cat.position.z).length() if family.members.has(cat) else -1.0, 0.1))
	check(gaps.all(func(gap: float) -> bool: return gap > 11.5 and gap < 18.5), "from far away, day and night: 12 m or a little more every time (%s)" % str(gaps))
	await check_arrival(cat, family, "from far away")
	w.player.position = far_from
	await go_to(Vector2(far_from.x, far_from.z))
	run(1.0)
	# Coups : un sursaut, puis il feule ; jamais blessé.
	cat.grudge = 0.0
	cat.hits = 0
	var cries := []
	manager.voiced.connect(func(_animal, _family, sound: String) -> void: cries.append(sound))
	var first: String = w.hit_animal(cat, family, 10, w.player.global_position)
	var after_one: float = cat.grudge
	check(first == "sursaut" and cat.state == Species.STARTLE and after_one > 0.0 and cat.dying <= 0.0 and cries == ["sursaut"], "one hit: he startles (and cries), a little grudge, never hurt")
	var second: String = w.hit_animal(cat, family, 15, w.player.global_position)
	check(second == "feule" and cat.state == Species.HISS and cat.grudge > after_one and cat.grudge <= Animals.GRUDGE_MAX and cat.dying <= 0.0 and cries.has("feule"), "two hits: he hisses (growls), more grudge")
	check(not manager.pet(cat, family), "while hissing, no caress")
	# Le joueur reste tout près : il feule encore (un grognement de temps en temps) ; loin : il se calme.
	w.player.global_position = cat.position + Vector3(1.2, 0.3, 0.0)
	var growls := cries.size()
	run(5.0)
	check(cat.state == Species.HISS and cries.size() > growls, "the player stays close: he keeps hissing, growling now and then")
	await go_to(home + Vector2(20.0, 0.0))
	run(12.0)
	check(cat.state != Species.HISS and cat.state != Species.STARTLE, "the player goes away: he calms down")
	var grudge: float = cat.grudge
	manager._forgive(cat, Animals.GRUDGE_FORGET * 0.5)
	var half: float = cat.grudge
	manager._forgive(cat, Animals.GRUDGE_FORGET)
	check(half < grudge and cat.grudge == 0.0 and Animals.GRUDGE_FORGET < 24.0 * 60.0, "the grudge fades away within a game day")
	# Humeur du jour : certains jours généreux, d'autres grognons.
	var moods := {}
	var mood_ok := true
	for day in range(40):
		w.day_count = day
		var mood: float = manager.day_mood(family)
		moods[mood] = true
		mood_ok = mood_ok and mood == manager.day_mood(family)
	check(moods.has(1.0) and moods.has(-1.0) and moods.has(0.0) and mood_ok, "his mood of the day: generous, grumpy or neither, the same all day")
	# Caresse : il accepte, il se frotte et ronronne, sa confiance monte un peu (une fois par minute au plus).
	await go_to(Vector2(cat.position.x, cat.position.z) + Vector2(1.0, 0.0))
	cat.trust = 0.95
	cat.grudge = 0.0
	cat.state = Species.WATCH
	cat.time_left = 0.0
	var before: int = int(manager.meeting_entry("brioche").get("caresses", 0))
	check(manager.pet(cat, family) and cat.state == Species.CARESS and is_equal_approx(cat.trust, 0.95 + Animals.PET_TRUST) and int(manager.meeting_entry("brioche").get("caresses", 0)) == before + 1, "a caress (0.0.9.10 : one of his three caresses): his trust grows a little")
	check(manager.purr_spots().size() == 1, "he purrs while being caressed (looping sound)")
	check(manager.pet(cat, family) and is_equal_approx(cat.trust, 0.95 + Animals.PET_TRUST), "a second caress at once: no more trust")
	run(4.0)
	check(cat.state != Species.CARESS and cat.state != Species.RUB and (manager.purr_spots().is_empty() or cat.state in [Species.REST, Species.EAT]), "then the caress ends (0.0.9.14 : he may purr on, resting by us or eating)")
	cat.trust = 0.0
	cat.grudge = Animals.GRUDGE_MAX
	check(not manager.pet(cat, family) and not cat.accepted, "he does not accept: no caress, he walks away")
	cat.grudge = 0.0
	# Il a faim : il va manger à sa touffe de Ronronnelle (rien d'autre).
	check(Animals.likes(family, "ronronnelle") and not Animals.likes(family, "pomme") and not Animals.likes(family, "noisette"), "he only likes Ronronnelle")
	cat.trust = 0.2
	await go_to(home + Vector2(30.0, 0.0))
	run(1.0)
	cat.state = Species.WATCH
	cat.time_left = 0.0
	manager.picks = 0
	var went: bool = manager._go_to_tuft(cat, family)
	var walk_ok: bool = went and (cat.state == Species.WALK or cat.state == Species.REST)
	var ate := false
	for step in range(roundi(40.0 / DT)):
		w.animals.update(DT)
		if cat.state == Species.EAT:
			ate = Vector2(cat.position.x, cat.position.z).distance_to(tuft) < 1.5
			break
	check(walk_ok and ate, "hungry, he walks to his Ronronnelle tuft and eats there")
	# 0.0.9.14 (#358, demande de l'utilisateur) : on l'entend : il ronronne en mangeant sa Ronronnelle, il grignote ; au
	# repos près de nous, en grande confiance, il ronronne aussi ; le ronron plus fort, entendu à 10 m.
	check(ate and manager.purr_spots().size() == 1 and manager.brioche_eating().size() == 1, "eating his Ronronnelle: he purrs, and is heard nibbling (#358)")
	cat.state = Species.REST
	cat.position = Vector3(manager.observer.x + 1.0, manager.observer.y - 1.5, manager.observer.z)
	cat.trust = 0.9
	var purr_rest: bool = manager.purr_spots().size() == 1 and manager.brioche_eating().is_empty()
	cat.trust = 0.3
	check(purr_rest and manager.purr_spots().is_empty(), "resting by us: he purrs if he trusts us a lot, not otherwise")
	check(w.PURR_DB > -6.0 and is_equal_approx(w.PURR_HEAR, 10.0) and w.BRIOCHE_NIBBLE_EVERY <= 1.5, "the purr louder, heard at 10 m; a nibble every 1.5 s")
	# 0.0.9.20 (#362, signalé par l'utilisateur : « il fuit et ça fait que la planter ») : la Ronronnelle en main, Brioche
	# visible tout près mais pas visé (trop loin pour la prendre) : elle ne se plante pas, un mot à la place ; loin de lui,
	# elle se plante comme avant.
	var eye: Vector3 = w.player.camera.global_position
	var ahead: Vector3 = -w.player.camera.global_transform.basis.z
	var side_dir := Vector3(ahead.x, 0.0, ahead.z).normalized().rotated(Vector3.UP, deg_to_rad(25.0))
	var near_spot := Vector2(eye.x, eye.z) + Vector2(side_dir.x, side_dir.z) * 4.0
	cat.position = Vector3(near_spot.x, eye.y - 1.4, near_spot.y)
	cat.state = Species.WATCH
	var hand_at: int = w.inventory.selected()
	var hand_before: Dictionary = w.inventory.held().duplicate(true)
	w.inventory.put("bar", hand_at, {})
	w.inventory.put("bar", hand_at, {"objet": "ronronnelle", "pile": [{}]})
	w.notice = ""
	var refused: bool = w.aimed_animal(w.player.get_target()).is_empty() and w.feed_aimed_animal() and w.notice.contains("a peur") and w.inventory.held().get("objet", "") == "ronronnelle"
	var far_spot := Vector2(eye.x, eye.z) + Vector2(side_dir.x, side_dir.z) * 20.0
	cat.position = Vector3(far_spot.x, eye.y - 1.4, far_spot.y)
	check(refused and not w.feed_aimed_animal() and w.liking_animal_near("ronronnelle").is_empty(), "#362: Ronronnelle in hand, Brioche near but out of reach: not planted, a short word (%s) ; far from him: planted as before" % w.notice)
	w.inventory.put("bar", hand_at, {})
	if not hand_before.is_empty():
		w.inventory.put("bar", hand_at, hand_before)
	# Créatif : celui du monde ne se pose pas ailleurs.
	check(not manager.place_animal("brioche", w.player.global_position) and manager.by_species.brioche.size() == 1 and manager.placed_count() == 0, "Créatif: placing Brioche in a world that has him: refused (he stays at home)")
	# Sauvegarde : sa confiance reprise.
	cat.trust = 0.77
	family.touched = true
	var data: Dictionary = manager.to_data()
	var record: PackedByteArray = data.especes.brioche.familles[0]
	family.saved = record
	var decoded = manager._decode(family)
	check(decoded is Array and decoded.size() == 1 and absf(float(decoded[0].trust) - 0.77) < 0.01, "saved: his trust is kept")
	close_world()

	# --- D. Monde sans Brioche (génération 34) : un seul posé en Créatif. ---
	await open_world(34)
	manager = w.animals
	check(manager != null and manager.by_species.get("brioche", []).is_empty(), "generation 34 world: no Brioche")
	var spot := Vector2(3.0, 3.0)
	await go_to(spot)
	var at_a := Vector3(spot.x + 2.0, w.terrain.height_at(spot.x + 2.0, spot.y), spot.y)
	var at_b := Vector3(spot.x - 2.0, w.terrain.height_at(spot.x - 2.0, spot.y), spot.y + 1.0)
	var placed_a: bool = manager.place_animal("brioche", at_a)
	var placed_b: bool = manager.place_animal("brioche", at_b)
	var placed: Array = manager.families.filter(func(other) -> bool: return other.placed and other.species == "brioche")
	check(placed_a and placed_b and placed.size() == 1 and placed[0].members.size() == 1 and placed[0].members[0].position.distance_to(at_b) < 0.01, "Créatif in a world without him: one Brioche placed ; placing him again moves him")
	check(not Animals.from_seed(placed[0]), "the placed one can be removed")
	close_world()
	Store.delete_folder(FOLDER)

	# --- E. Partout. ---
	check(Inventory.ITEMS.has("animal_brioche") and Inventory.animal_of({"objet": "animal_brioche"}) == "brioche", "Créatif: Brioche in the Animals tab")
	check(Carnet.NODES.any(func(node: Dictionary) -> bool: return node.id == "brioche" and node.parent == "ronronnelle"), "carnet: a Brioche case under the Ronronnelle")
	check(GameSounds.variants("brioche_miaou").size() >= 1 and GameSounds.variants("brioche_feule").size() == 3 and GameSounds.has_loop("brioche_ronron"), "sounds: meow, three growls, a looping purr (CC0 recordings)")
	print("RESULT: %d brioche checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
