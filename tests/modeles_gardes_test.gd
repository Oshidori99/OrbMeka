extends SceneTree
# 0.0.8.91 (chantier d'optimisation, idée S1, #302) : les points des modèles sont gardés du côté du processeur
# (scripts/terrain/mesh_arrays.gd) : le jeu ne relit plus un modèle dans la carte graphique (une image entière d'attente sur un PC
# bon marché). Vérifié ici : les points gardés sont exactement ceux du modèle ; s'en servir n'abîme jamais le modèle
# d'origine ; la forme de collision d'un rocher est la même qu'avant ; plus aucune relecture ailleurs dans le code.
# La preuve complète (541 modèles, avant / après) : tools/empreinte_modeles.gd.
const MeshArrays = preload("res://scripts/terrain/mesh_arrays.gd")
const Trees = preload("res://scripts/nature/trees.gd")
const TreeParts = preload("res://scripts/nature/tree_parts.gd")
const Rocks = preload("res://scripts/nature/rocks.gd")
const ToolModels = preload("res://scripts/items/tool_models.gd")
const StoneHeads = preload("res://scripts/items/stone_heads.gd")
const Fire = preload("res://scripts/items/fire.gd")
const ItemIcons = preload("res://scripts/items/item_icons.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

# Les points et les triangles gardés d'un modèle sont ceux que la carte graphique rendrait.
func same_points(made: Mesh) -> bool:
	if made == null or made.get_surface_count() == 0:
		return false
	for surface in range(made.get_surface_count()):
		if not MeshArrays.has(made, surface):
			return false
		var kept := MeshArrays.of(made, surface)
		var read := made.surface_get_arrays(surface)
		if kept[Mesh.ARRAY_VERTEX] != read[Mesh.ARRAY_VERTEX] or kept[Mesh.ARRAY_INDEX] != read[Mesh.ARRAY_INDEX] or kept[Mesh.ARRAY_TEX_UV] != read[Mesh.ARRAY_TEX_UV]:
			return false
	return true

func _run() -> void:
	# --- Le module lui-même ---
	var points := PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	var given := []
	given.resize(Mesh.ARRAY_MAX)
	given[Mesh.ARRAY_VERTEX] = points
	var plain := ArrayMesh.new()
	plain.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, given)
	check(not MeshArrays.has(plain, 0) and MeshArrays.of(plain, 0)[Mesh.ARRAY_VERTEX] == points and MeshArrays.has(plain, 0), "a model without kept points is read once, then kept")
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, given)
	MeshArrays.keep(made, given)
	var list := MeshArrays.of(made, 0)
	list[Mesh.ARRAY_VERTEX] = PackedVector3Array()
	check(MeshArrays.has(made, 0) and (MeshArrays.of(made, 0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() == 3 and MeshArrays.size_of(made) == 36, "kept at once; replacing an array in the returned list leaves the kept one alone")
	# --- Arbres : gardés au chargement, intacts après les découpes ---
	var models_ok := true
	for kind in range(Trees.FILES.size()):
		for far in [false, true]:
			models_ok = models_ok and same_points(Trees.mesh(kind, 3, far, 0))
	check(models_ok, "tree models keep their points when loaded (near and far, 4 species)")
	var slice := Trees.mesh_range(Trees.APPLE, 3, 0, 0.4, 1.6)
	var pieces: Array = TreeParts.skeleton(Trees.APPLE, 3, 0).pieces
	var cuts := []
	for number in range(pieces.size()):
		if cuts.size() < 4 and float(pieces[number].length) > 0.3:
			cuts.append([number, snappedf(float(pieces[number].length) * 0.4, 0.001)])
	var parts_ok := same_points(slice)
	for part in range(cuts.size() + 1):
		var piece := TreeParts.part_mesh(Trees.APPLE, 3, 0, cuts, part)
		if piece.get_surface_count() > 0:
			parts_ok = parts_ok and same_points(piece)
	Trees.leaf_share(Trees.APPLE, 3, 0, 0.5, 2.0)
	Trees.wood_thickness(Trees.APPLE, 3, 0, Vector3(0.0, 0.5, 0.0))
	TreeParts.compute_skeleton(Trees.APPLE, 3, 0)
	check(parts_ok and cuts.size() == 4, "a slice and every cut piece keep the points of their own model")
	check(same_points(Trees.mesh(Trees.APPLE, 3, false, 0)), "cutting, measuring and slicing leave the tree model untouched")
	check(Trees.triangles(Trees.mesh(Trees.PINE, 3, false, 0)) == Trees.mesh(Trees.PINE, 3, false, 0).surface_get_array_index_len(0) / 3 + Trees.mesh(Trees.PINE, 3, false, 0).surface_get_array_index_len(1) / 3 + Trees.mesh(Trees.PINE, 3, false, 0).surface_get_array_index_len(2) / 3, "triangles counted without reading the model back")
	# --- Rochers : même forme de collision qu'avec la relecture (0.0.9.52 : sommets partagés, donc remis triangle par triangle) ---
	var rocks_ok := true
	for spec in [Vector2i(1, 1), Vector2i(3, 4), Vector2i(5, 7), Vector2i(7, 2), Vector2i(4, 6)]:
		var whole := SurfaceTool.new()
		whole.create_from(Rocks.rock_mesh(spec.x, spec.y), 0)
		whole.deindex()
		var old: ConvexPolygonShape3D = whole.commit().create_convex_shape(true, false)
		var body: StaticBody3D = Rocks.rock_body(spec.x, spec.y, null)
		var shape: ConvexPolygonShape3D = (body.get_child(1) as CollisionShape3D).shape
		rocks_ok = rocks_ok and shape.points == old.points and shape.points.size() > 8
		body.free()
	check(rocks_ok, "rock collision shape made from kept points: the same points as before")
	# --- Outils, têtes de pierre, feu ---
	check(same_points(StoneHeads.mesh("hache", 1.0, 1)), "stone heads keep their points")
	var axe := ToolModels.mesh({"objet": "hache", "pierre": 1, "taille": 4, "essence": 1, "longueur": 0.6, "epaisseur": 3.5, "lien": 2, "tours": 6})
	check(axe.get_surface_count() == 3 and axe.surface_get_array_len(0) > 100 and axe.surface_get_array_len(1) == StoneHeads.mesh("hache", 1.0).surface_get_array_len(0) and axe.surface_get_array_len(2) > 100, "a bound axe is built whole (wood, stone, binding) from kept points")
	check(Fire.torch_flame_mesh().get_surface_count() == 1 and Fire.torch_flame_mesh().surface_get_array_len(0) > 30, "flames built from shapes read on the processor side")
	# --- Icônes : l'image rendue est une copie ---
	var shown: Texture2D = ItemIcons.texture("caillou")
	var size: Vector2i = ItemIcons._picture(shown).get_size()
	var copy: Image = ItemIcons._picture(shown)
	copy.resize(8, 8)
	check(size.x > 8 and ItemIcons._picture(shown).get_size() == size and ItemIcons.tab("pebbles", 20).get_size() == Vector2(20, 20) and ItemIcons._picture(shown).get_size() == size, "icons: the picture of a texture is a copy, shrinking it leaves the original alone")
	# --- Garde-fou : plus aucune relecture dans le code du jeu ---
	var allowed := {"mesh_arrays.gd": 2, "trees.gd": 1, "rocks.gd": 1}
	var surprises := []
	for path: String in scripts_in("res://scripts"):
		var file := path.get_file()
		if file == "diagnostic.gd":
			continue
		var text := FileAccess.get_file_as_string(path)
		var count := text.count("surface_get_arrays(") + text.count("create_convex_shape(") + text.count("create_trimesh_shape(") + text.count(".get_faces(")
		if count != int(allowed.get(file, 0)):
			surprises.append("%s : %d" % [file, count])
	check(surprises.is_empty(), "no script reads a model back from the graphics card any more (use mesh_arrays.gd) %s" % str(surprises))
	print("RESULT: %d kept model checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# Tous les scripts du jeu, sous-dossiers compris (0.0.9.42).
func scripts_in(folder: String) -> Array:
	var found := []
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			found.append(folder.path_join(file))
	for sub in DirAccess.get_directories_at(folder):
		found.append_array(scripts_in(folder.path_join(sub)))
	return found
