extends SceneTree
# 0.0.8.61 (#265, signalé par l'utilisateur : « parfois on n'arrive pas à poser un morceau de pierre sur un autre, surtout
# des pierres différentes ») : on pose des poignées de pierre de sortes différentes les unes sur les autres, en visant
# comme le joueur (un vrai rayon vers la pierre posée), sous plusieurs angles ; chaque pose doit marcher, sinon un message
# dit pourquoi.
const Essais = preload("res://tools/essais.gd")
const Store = preload("res://scripts/world/world_store.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const WorldScene = preload("res://scenes/world.tscn")
const FOLDER := "res://.godot/essais/tests/pierre_sur_pierre/pierre-sur-pierre-test-monde"
var checks := 0
var failures := 0

func _initialize() -> void:
	Essais.du_test("pierre_sur_pierre")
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
		await physics_frame

# Visée réelle : un rayon depuis « from » vers « to » (le terrain posé a sa collision).
func ray(world: Node3D, from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [world.player.get_rid()]
	return world.get_world_3d().direct_space_state.intersect_ray(query)

func _run() -> void:
	Store.delete_folder(FOLDER)
	var world: Node3D = WorldScene.instantiate()
	world.terrain_seed = 4321
	world.save_folder = FOLDER
	world.load_distance = 6
	root.add_child(world)
	await frames(5)
	world.finish_terrain()
	await frames(5)
	world.player.set_physics_process(false)
	world.player.brush = 0
	world.player.brush_size = 0
	var kinds := [SmoothTerrain.STONE, SmoothTerrain.DARK_STONE, SmoothTerrain.LIMESTONE, SmoothTerrain.FLINT, SmoothTerrain.STONE, SmoothTerrain.DARK_STONE]
	var columns := [Vector3(3.25, 0.0, 3.25), Vector3(5.25, 0.0, 3.25), Vector3(3.25, 0.0, 5.25)]
	var angles := [Vector3(0.0, 1.0, 0.0), Vector3(0.7, 1.0, 0.0), Vector3(0.0, 0.6, -0.9)]
	var placed := 0
	var tries := 0
	var silent := 0
	for column_index in range(columns.size()):
		var base: Vector3 = columns[column_index]
		var direction: Vector3 = (angles[column_index] as Vector3).normalized()
		for step in range(kinds.size()):
			# Le joueur un peu plus loin ; il vise le sommet de la pile (de dessus ou de biais).
			world.player.global_position = base + Vector3(2.0, 0.0, 0.0)
			# Le haut réel de la pile (dernière sous-cellule pleine de la colonne).
			var cell := SmoothTerrain.point_of(base)
			while world.terrain.density(cell + Vector3i.UP) > 0.0:
				cell += Vector3i.UP
			var top: Vector3 = Vector3(base.x, cell.y * SmoothTerrain.STEP + 0.2, base.z)
			var hit := ray(world, top + direction * 1.4, top - direction * 2.0)
			tries += 1
			world.notice = ""
			if hit.is_empty():
				print("RAYON VIDE colonne %d pierre %d, haut %s" % [column_index, step, str(top)])
				continue
			var count_before: int = world.terrain.changes.size()
			var done: bool = world.place_target(hit, kinds[step])
			await frames(2)
			if done:
				placed += 1
			elif world.notice.is_empty():
				silent += 1
				print("REFUS SILENCIEUX colonne %d pierre %d : %s" % [column_index, step, str(hit.position)])
			else:
				print("REFUS colonne %d pierre %d : %s" % [column_index, step, world.notice])
	check(silent == 0, "never refused without a message (%d silent refusals)" % silent)
	check(placed == tries, "stone of every kind placed on stone of another kind, from above and at an angle (%d of %d)" % [placed, tries])
	root.remove_child(world)
	world.queue_free()
	await frames(2)
	Store.delete_folder(FOLDER)
	print("RESULT: %d stone on stone checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
