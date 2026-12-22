extends SceneTree
# 0.0.8.115 (#315) : sans dossier donné, ses fichiers vont dans res://.godot/essais/ (tools/essais.gd), jamais dans user://.
const Essais = preload("res://tools/essais.gd")
# 0.0.8.92 (chantier d'optimisation, idée S2) : empreinte de la coupe et de la pose des arbres, pour prouver qu'un
# changement du code ne déplace rien : on abat, on coupe, on casse des branches (toujours les mêmes gestes, aux mêmes
# endroits), et après chaque geste on note pour chaque morceau sa place exacte, les points de son modèle (plié dans le
# sol), sa collision, ses fruits, et le bois tombé au sol.
# Sans fenêtre, deux usages (comme tools/empreinte_modeles.gd) :
#   $env:SORTIE = "C:\…\avant.bin" ; Godot --headless --fixed-fps 60 --path . --script res://tools/empreinte_poses.gd   (une empreinte)
#   $env:AVANT = "…\avant.bin" ; $env:APRES = "…\apres.bin" ; même commande                                  (les comparer)
const Trees = preload("res://scripts/nature/trees.gd")
const TreeParts = preload("res://scripts/nature/tree_parts.gd")
const Inventory = preload("res://scripts/items/inventory.gd")

var found := {}
var rng := RandomNumberGenerator.new()

func _initialize() -> void:
	var before := OS.get_environment("AVANT")
	var after := OS.get_environment("APRES")
	if not before.is_empty() and not after.is_empty():
		quit(_compare(before, after))
		return
	call_deferred("_run")

func frames(count: int) -> void:
	for index in range(count):
		await process_frame
		await physics_frame

func _digest(value: Variant) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(var_to_bytes(value))
	return context.finish().hex_encode()

func nodes_of(world: Node3D, id: String) -> Array:
	var list := []
	for nodes in world.column_objects.values():
		for node in nodes:
			if is_instance_valid(node) and not node.is_queued_for_deletion() and node.get_meta("id", "") == id:
				list.append(node)
	list.sort_custom(func(a, b): return int(a.get_meta("part", 0)) < int(b.get_meta("part", 0)))
	return list

func make(world: Node3D, id: String, kind: int, size: int, at: Vector3) -> Node3D:
	var tree: Node3D = Trees.tree_body(kind, size)
	tree.set_meta("id", id)
	var column: Vector2i = world._player_column()
	tree.set_meta("column", column)
	world._rocks_parent().add_child(tree)
	tree.global_position = Vector3(at.x, world.terrain.height_at(at.x, at.z) - 0.05, at.z)
	world.column_objects[column] = world.column_objects.get(column, []) + [tree]
	return tree

func clear(world: Node3D, id: String) -> void:
	for node in nodes_of(world, id):
		world.column_objects[node.get_meta("column")].erase(node)
		node.free()
	while not world.ground.entries.is_empty():
		world.ground.remove(0)
	world.tree_cuts.erase(id)
	world.fallen_trees.erase(id)

# Tout ce qui se voit et se touche d'un arbre et de ses morceaux, après un geste.
func note(world: Node3D, id: String, label: String) -> void:
	var parts := []
	for node in nodes_of(world, id):
		var seen := [int(node.get_meta("part", 0)), node.global_transform, node.has_meta("falling"), node.get_meta("fruit_spots", []), node.get_meta("fruit_hidden", []), node.get_meta("lie_angle", 0.0)]
		var model: Node3D = node.get_node_or_null("Modele")
		if model != null:
			for child in model.get_children():
				if child is MeshInstance3D and child.mesh != null:
					var shown: MeshInstance3D = child
					var surfaces := []
					for surface in range(shown.mesh.get_surface_count()):
						var arrays := shown.mesh.surface_get_arrays(surface)
						surfaces.append([arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_INDEX], arrays[Mesh.ARRAY_TEX_UV]])
					# Un modèle caché ne se voit pas : seuls ceux qu'on voit comptent.
					if shown.visible:
						seen.append([str(shown.name), shown.transform, surfaces, shown.cast_shadow, shown.visibility_range_end])
		for child in node.get_children():
			if child is CollisionShape3D:
				var shape: Shape3D = child.shape
				seen.append(["collision", child.transform, shape.get_class(), shape.get("radius"), shape.get("height")])
		parts.append(seen)
	var wood := []
	for entry in world.ground.entries:
		wood.append([entry.item, entry.position])
	# Trois empreintes à part : en cas d'écart, on sait où il est (les morceaux, ce qui est enregistré, le bois au sol).
	found["%s | %s" % [id, label]] = {"morceaux": _digest(parts), "enregistre": _digest([world.tree_cuts.get(id, {}), world.fallen_trees.get(id, {})]), "bois": _digest(wood), "nombres": [parts.size(), wood.size()]}

func trunk_of(made: Dictionary) -> int:
	var trunk := 0
	for number in range(made.pieces.size()):
		if made.pieces[number].root and made.pieces[number].length > made.pieces[trunk].length:
			trunk = number
	return trunk

func _run() -> void:
	rng.seed = 892
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await frames(60)
	var player: CharacterBody3D = world.player
	player.set_physics_process(false)
	world.set_game_mode(Inventory.CREATIVE)
	var feet: Vector3 = player.global_position
	# Trois endroits autour du joueur (le relief n'y est pas le même), et chaque espèce en plusieurs tailles.
	var spots := [feet + Vector3(0.0, 0.0, -4.0), feet + Vector3(9.0, 0.0, 3.0), feet + Vector3(-7.0, 0.0, 8.0)]
	var count := 0
	for kind in [Trees.APPLE, Trees.HAZEL, Trees.PINE, Trees.LINDEN]:
		for size in [1, 3, 4]:
			count += 1
			var spot: Vector3 = spots[count % spots.size()]
			var id := "pose-%d-%d" % [kind, size]
			# Le hasard des objets au sol (place, tour) : le même à chaque lancement.
			world.ground.rng.seed = 892 + count
			seed(892 + count)
			# --- A. Abattu en entier (depuis le pied). ---
			var whole := make(world, id + "-entier", kind, size, spot)
			world.picked_fruits[id + "-entier"] = [1, 3]
			await frames(3)
			world.fell_tree(whole)
			await frames(170)
			note(world, id + "-entier", "abattu")
			var lying: Array = nodes_of(world, id + "-entier")
			if not lying.is_empty():
				var made_whole: Dictionary = TreeParts.skeleton(kind, size, 0)
				var trunk_whole := trunk_of(made_whole)
				world.cut_wood(lying[0], trunk_whole, float(made_whole.pieces[trunk_whole].length) * 0.5, lying[0].global_position)
				await frames(8)
				note(world, id + "-entier", "tronc couché coupé en deux")
			clear(world, id + "-entier")
			# --- B. Coupé en hauteur : une souche reste, le haut tombe ; puis des coupes et des branches. ---
			var tree := make(world, id, kind, size, spot)
			await frames(3)
			var made: Dictionary = TreeParts.skeleton(kind, size, 0)
			var stem := trunk_of(made)
			if kind == Trees.HAZEL:
				for number in range(made.pieces.size()):
					if made.pieces[number].root and made.pieces[number].tip.y > 0.5:
						stem = number
						break
			world.cut_wood(tree, stem, clampf(float(made.pieces[stem].length) * 0.25, 0.6, 1.4), tree.global_position)
			note(world, id, "coupé en hauteur (pendant la chute)")
			await frames(170)
			note(world, id, "le haut posé")
			var top: Node3D = null
			for node in nodes_of(world, id):
				if int(node.get_meta("part", 0)) == 1:
					top = node
			if top != null:
				var span: Array = TreeParts.main_span(kind, size, 0, world.tree_cuts[id].coupes, 1)
				if not span.is_empty():
					var first: float = lerpf(float(span[1]), float(span[2]), 0.35)
					world.cut_wood(top, int(span[0]), first, top.global_position)
					await frames(8)
					note(world, id, "tronc couché recoupé")
			# Branche cassée sur la souche debout (elle tombe), puis trois sur les morceaux couchés.
			var standing_spans: Dictionary = TreeParts.assignment(kind, size, 0, world.tree_cuts[id].coupes).ranges[0]
			for number in standing_spans:
				if not made.pieces[number].root and standing_spans[number].y - standing_spans[number].x > 0.3:
					world.cut_wood(tree, number, lerpf(standing_spans[number].x, standing_spans[number].y, 0.3), tree.global_position)
					await frames(120)
					note(world, id, "branche tombée de la souche")
					break
			for attempt in range(3):
				var pieces_now: Array = nodes_of(world, id).filter(func(node): return world._tree_is_lying(node) and not node.has_meta("falling"))
				if pieces_now.is_empty():
					break
				var node: Node3D = pieces_now[rng.randi_range(0, pieces_now.size() - 1)]
				var spans: Dictionary = TreeParts.assignment(kind, size, 0, world.tree_cuts[id].coupes).ranges[int(node.get_meta("part", 0))]
				var branches: Array = spans.keys().filter(func(number): return not made.pieces[number].root and spans[number].y - spans[number].x > 0.2)
				branches.sort()
				if branches.is_empty():
					break
				var branch: int = branches[rng.randi_range(0, branches.size() - 1)]
				world.cut_wood(node, branch, lerpf(spans[branch].x, spans[branch].y, rng.randf_range(0.2, 0.6)), node.global_position)
				await frames(100)
				note(world, id, "branche cassée %d" % attempt)
			clear(world, id)
	var path := OS.get_environment("SORTIE")
	if path.is_empty():
		path = Essais.garder("empreintes").path_join("empreinte_poses.bin")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_var(found)
	file.close()
	print("Empreinte : %d gestes → %s" % [found.size(), path])
	root.remove_child(world)
	world.queue_free()
	await process_frame
	quit()

func _read(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		print("Fichier introuvable : ", path)
		return {}
	return file.get_var()

func _compare(before_path: String, after_path: String) -> int:
	var before := _read(before_path)
	var after := _read(after_path)
	var different := []
	for name in before:
		if not after.has(name):
			different.append(name + " (absent)")
			continue
		var where := []
		for key in ["morceaux", "enregistre", "bois", "nombres"]:
			if after[name][key] != before[name][key]:
				where.append(key)
		if not where.is_empty():
			different.append("%s : %s" % [name, ", ".join(where)])
	for name in after:
		if not before.has(name):
			different.append(name + " (nouveau)")
	print("Gestes comparés : %d ; différents : %d" % [before.size(), different.size()])
	for name in different.slice(0, 60):
		print("  différent : ", name)
	return 1 if different.is_empty() == false or before.is_empty() else 0
