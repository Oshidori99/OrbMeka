extends SceneTree
# 0.0.9.7 (#249 « Nature vivante ») : oiseaux de jour (surtout le matin) près des arbres, qui s'envolent quand on approche ;
# chouette (entendue, parfois visible) et rossignol la nuit ; grillons surtout la nuit dans l'herbe ; plus rien sous terre
# ni loin des arbres et de l'herbe. Avec un petit monde d'essai (rien à charger) : scripts/nature/nature_life.gd seul.
const NatureLife = preload("res://scripts/nature/nature_life.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const DT := 1.0 / 20.0
var checks := 0
var failures := 0

class FakeTerrain extends RefCounted:
	var kind := -1
	func height_at(_x: float, _z: float) -> float:
		return 0.0
	func ground_height(_column: Vector2i) -> float:
		return 0.0
	func surface_kind(_column: Vector2i) -> int:
		return kind
	func needle_floor(_column: Vector2i) -> bool:
		return false
	func is_desert(_at: Vector2) -> bool:
		return false

class FakeSounds extends Node:
	var played: Array = []
	var beds := {}
	func play(sound: String, at: Vector3, volume_db: float = 0.0, _delay: float = 0.0, bus: String = "Effets", reach: float = 0.0) -> void:
		played.append([sound, at, volume_db, bus, reach])
	func set_bed(sound: String, gain: float) -> void:
		beds[sound] = gain

class FakeWorld extends Node3D:
	var player := FakePlayer.new()
	var terrain := FakeTerrain.new()
	var sounds := FakeSounds.new()
	var minutes := 450.0
	var sky_open := 1.0
	var underwater := false
	var day_count := 0
	var terrain_seed := 4242
	var trees: Array = []
	func sun_time() -> float:
		return minutes
	func water_surface(_at: Vector2) -> float:
		return -10.0
	func standing_trees_near(_at: Vector3, _reach: float) -> Array:
		return trees

class FakePlayer extends Node3D:
	var crouching := false
	var velocity := Vector3.ZERO

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _initialize() -> void:
	call_deferred("_run")

func run(nature, seconds: float) -> void:
	for index in range(roundi(seconds / DT)):
		nature.update(DT)

func heard(world: FakeWorld, sound: String) -> int:
	return world.sounds.played.filter(func(entry: Array) -> bool: return entry[0] == sound).size()

func _run() -> void:
	var world := FakeWorld.new()
	root.add_child(world)
	world.add_child(world.player)
	world.add_child(world.sounds)
	for index in range(8):
		var at := Vector3.FORWARD.rotated(Vector3.UP, TAU * index / 8.0) * (14.0 + 2.0 * index)
		world.trees.append({"at": at, "trunk": 0.25, "branches": 3.0, "crown": 3.0})
	var nature = NatureLife.new()
	nature.setup(world, false)
	world.add_child(nature)
	await process_frame
	check(not (nature._bird_multi.mesh is BoxMesh) and not (nature._owl_node.multimesh.mesh is BoxMesh) and nature._bird_multi.instance_count == NatureLife.BIRDS_MAX, "the bird and the owl come from Blender, drawn in series (%d birds at most)" % NatureLife.BIRDS_MAX)
	# Le matin, près des arbres : des oiseaux se posent, chantent ; ils restent loin du joueur.
	run(nature, 30.0)
	var settled: Array = nature.birds.filter(func(bird: Dictionary) -> bool: return int(bird.state) == 0)
	var near_trees := settled.all(func(bird: Dictionary) -> bool: return world.trees.any(func(tree: Dictionary) -> bool: return Vector2((bird.at as Vector3).x - (tree.at as Vector3).x, (bird.at as Vector3).z - (tree.at as Vector3).z).length() < 5.0))
	check(settled.size() >= 4 and nature._bird_multi.visible_instance_count == nature.birds.size() and near_trees and settled.all(func(bird: Dictionary) -> bool: return absf((bird.at as Vector3).y) < 0.05), "morning: %d birds landed on the ground near the trees" % settled.size())
	check(heard(world, "oiseau_chant") >= 5 and world.sounds.played.all(func(entry: Array) -> bool: return entry[3] == "Ambiance"), "morning: birdsong from the trees (%d), on the « Ambiance » volume" % heard(world, "oiseau_chant"))
	# 0.0.9.19 (#351) : on les entend vraiment (avant : vers -28 dB pour un arbre à 30 m).
	var songs: Array = world.sounds.played.filter(func(entry: Array) -> bool: return entry[0] == "oiseau_chant")
	check(songs.all(func(entry: Array) -> bool: return float(entry[2]) >= -9.0 and float(entry[4]) >= 12.0), "0.0.9.19 (#351): birdsong loud enough to be heard from 30 m (-9 to -3 dB, full volume up to 14 m)")
	# On s'approche : il s'envole, loin du joueur et vers le haut, puis disparaît.
	var bird: Dictionary = settled[0]
	world.player.global_position = (bird.at as Vector3) + Vector3(1.5, 0.0, 0.0)
	var flaps := heard(world, "oiseau_envol")
	nature.update(DT)
	check(int(bird.state) == 2 and (bird.away as Vector3).y > 0.3 and (bird.away as Vector3).x < 0.0 and heard(world, "oiseau_envol") > flaps, "walking up to a bird: it flies off, away and up, with a flutter")
	run(nature, 8.0)
	check(not nature.birds.has(bird), "then it is gone")
	world.player.global_position = Vector3.ZERO
	# Midi : moins d'oiseaux que le matin ; le jour, un peu de grillons seulement dans les prairies.
	world.minutes = 780.0
	run(nature, 60.0)
	check(nature.birds.size() <= ceili(NatureLife.BIRDS_MAX * 0.6) and nature.cricket_gain == 0.0, "midday: fewer birds (%d), no night crickets" % nature.birds.size())
	# La nuit : plus d'oiseaux, des grillons partout dans l'herbe, la chouette (entendue) et parfois le rossignol.
	world.minutes = 60.0
	world.sounds.played.clear()
	run(nature, 240.0)
	check(nature.birds.is_empty() and heard(world, "oiseau_chant") == 0, "night: the birds are gone and silent")
	check(nature.cricket_gain > 0.8 and absf(float(world.sounds.beds.get(NatureLife.CRICKET_BED, 0.0)) - nature.cricket_gain) < 0.001 and nature._cricket_multi.visible_instance_count > 0, "night: crickets all around in the grass (%.2f), a few hopping close by" % nature.cricket_gain)
	check(heard(world, "chouette") >= 4 and heard(world, "rossignol") >= 1, "night: the owl hoots (%d), the nightingale sometimes (%d)" % [heard(world, "chouette"), heard(world, "rossignol")])
	# Une nuit sur deux, une chouette visible là où partent les branches d'un arbre, la tête tournée vers le joueur.
	var seen := 0
	var perched_ok := true
	for night in range(1, 13):
		world.day_count = night
		nature.owl = {}
		run(nature, 1.0)
		if not nature.owl.is_empty():
			seen += 1
			perched_ok = perched_ok and absf((nature.owl.at as Vector3).y - 3.0) < 0.01 and nature._owl_node.multimesh.visible_instance_count == 1
	check(seen >= 3 and seen <= 10 and perched_ok, "about one night in two an owl sits on a branch (%d of 12 nights)" % seen)
	if not nature.owl.is_empty():
		world.player.global_position = (nature.owl.at as Vector3) + Vector3(2.0, -3.0, 0.0)
		run(nature, 0.2)
		check(nature.owl.is_empty() and nature._owl_node.multimesh.visible_instance_count == 0, "coming too close: the owl flies away")
		world.player.global_position = Vector3.ZERO
	# Sous terre, sous l'eau, ou sans herbe : calme.
	world.sky_open = 0.0
	world.sounds.played.clear()
	run(nature, 60.0)
	check(nature.cricket_gain == 0.0 and world.sounds.played.is_empty(), "underground: no crickets, no calls")
	world.sky_open = 1.0
	world.terrain.kind = SmoothTerrain.STONE
	nature._grass_wait = 0.0
	run(nature, 3.0)
	check(nature.cricket_gain == 0.0 and nature._cricket_multi.visible_instance_count == 0, "on stone (mountains): no crickets")
	world.minutes = 450.0
	world.trees = []
	nature._trees_wait = 0.0
	run(nature, 30.0)
	check(nature.birds.filter(func(one: Dictionary) -> bool: return int(one.state) != 2).is_empty(), "no trees around: no birds")
	# Web : moins d'oiseaux.
	var light = NatureLife.new()
	light.setup(world, true)
	world.add_child(light)
	await process_frame
	check(light._bird_multi.instance_count == NatureLife.BIRDS_MAX_WEB, "Web: %d birds at most" % NatureLife.BIRDS_MAX_WEB)
	world.queue_free()
	await process_frame
	print("RESULT: %d nature checks, %d failures" % [checks, failures])
	quit(failures)
