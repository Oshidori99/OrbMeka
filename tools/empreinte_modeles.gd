extends SceneTree
# 0.0.8.115 (#315) : sans dossier donné, ses fichiers vont dans res://.godot/essais/ (tools/essais.gd), jamais dans user://.
const Essais = preload("res://tools/essais.gd")
# 0.0.8.91 (chantier d'optimisation) : empreinte de tous les modèles que le jeu fabrique (arbres, morceaux coupés,
# rochers, outils, têtes de pierre, feu, armes, icônes), pour prouver qu'un changement du code ne change aucune forme.
# Sans fenêtre, deux usages :
#   $env:SORTIE = "C:\…\avant.bin"  ; Godot --headless --path . --script res://tools/empreinte_modeles.gd   (une empreinte)
#   $env:AVANT = "…\avant.bin" ; $env:APRES = "…\apres.bin" ; même commande                                   (les comparer)
# Pour chaque modèle : une empreinte exacte (points, triangles, place dans l'image, couleurs : rien ne doit changer) et
# ses normales (comparées à part : la carte graphique les arrondit à 0,0001 près à chaque relecture).
# N'utilise que des fonctions publiques du jeu : le même outil tourne sur l'ancien code et sur le nouveau.

const Trees = preload("res://scripts/nature/trees.gd")
const TreeParts = preload("res://scripts/nature/tree_parts.gd")
const Rocks = preload("res://scripts/nature/rocks.gd")
const ToolModels = preload("res://scripts/items/tool_models.gd")
const StoneHeads = preload("res://scripts/items/stone_heads.gd")
const Fire = preload("res://scripts/items/fire.gd")
const ItemIcons = preload("res://scripts/items/item_icons.gd")

var found := {}

func _init() -> void:
	var before := OS.get_environment("AVANT")
	var after := OS.get_environment("APRES")
	if not before.is_empty() and not after.is_empty():
		quit(_compare(before, after))
		return
	_trees()
	_parts()
	_rocks()
	_tools()
	_fire()
	_icons()
	var path := OS.get_environment("SORTIE")
	if path.is_empty():
		path = Essais.garder("empreintes").path_join("empreinte_modeles.bin")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_var(found)
	file.close()
	print("Empreinte : %d éléments → %s" % [found.size(), path])
	quit()

func _digest(value: Variant) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(var_to_bytes(value))
	return context.finish().hex_encode()

# Un modèle : empreinte exacte de chaque surface, normales et tangentes à part.
func _mesh(name: String, made: Mesh) -> void:
	if made == null:
		found[name] = {"exact": "aucun"}
		return
	var exact := []
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	for surface in range(made.get_surface_count()):
		var arrays := made.surface_get_arrays(surface)
		var look: Material = made.surface_get_material(surface)
		exact.append([arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_TEX_UV], arrays[Mesh.ARRAY_TEX_UV2], arrays[Mesh.ARRAY_COLOR], arrays[Mesh.ARRAY_INDEX], look.resource_name if look != null else "", made.surface_get_format(surface)])
		if arrays[Mesh.ARRAY_NORMAL] != null:
			normals.append_array(arrays[Mesh.ARRAY_NORMAL])
		if arrays[Mesh.ARRAY_TANGENT] != null:
			tangents.append_array(arrays[Mesh.ARRAY_TANGENT])
	found[name] = {"exact": _digest(exact), "normales": normals, "tangentes": tangents, "surfaces": made.get_surface_count()}

func _value(name: String, value: Variant) -> void:
	found[name] = {"exact": _digest(value)}

func _trees() -> void:
	for kind in range(Trees.FILES.size()):
		_value("arbre/%d/plaque" % kind, Trees.leaf_plate(kind))
		for size in range(1, Trees.SIZES + 1):
			for form in range(Trees.FORMS):
				var name := "arbre/%d/%d/%d" % [kind, size, form]
				_mesh(name, Trees.mesh(kind, size, false, form))
				_mesh(name + "/loin", Trees.mesh(kind, size, true, form))
				var top: float = Trees.top(kind, size, form)
				_value(name + "/mesures", [Trees.triangles(Trees.mesh(kind, size, false, form)), Trees.fruit_spots(kind, size, form), Trees.leaf_share(kind, size, form, top * 0.2, top * 0.6), Trees.has_leaves(kind, size, form, 0.0, top * 0.3), Trees.is_bare_wood(kind, size, form, 0.0, top * 0.25), Trees.wood_thickness(kind, size, form, Vector3(0.0, top * 0.15, 0.0)), Trees.slice_rings(kind, size, form, top * 0.3)])
				if form == 0:
					_mesh(name + "/tranche", Trees.mesh_range(kind, size, form, top * 0.2, top * 0.55))
					_mesh(name + "/face", Trees.cut_faces(kind, size, form, top * 0.2))

# Morceaux coupés : le squelette (recalculé à partir du modèle), puis des coupes fixes et chaque morceau.
func _parts() -> void:
	for spec in [[Trees.APPLE, 3, 0], [Trees.HAZEL, 2, 1], [Trees.PINE, 4, 0], [Trees.LINDEN, 5, 2], [Trees.APPLE, 1, 0]]:
		var name := "morceaux/%d/%d/%d" % spec
		var computed: Dictionary = TreeParts.compute_skeleton(spec[0], spec[1], spec[2])
		var summary := []
		for piece in computed.pieces:
			summary.append([piece.start, piece.direction, piece.length, piece.surface, piece.triangles.size(), piece.corners])
		_value(name + "/squelette", [summary, computed.surfaces, computed.leaves, computed.fruits])
		var pieces: Array = TreeParts.skeleton(spec[0], spec[1], spec[2]).pieces
		var cuts := []
		for number in range(pieces.size()):
			if cuts.size() < 6 and float(pieces[number].length) > 0.3 and number % 3 == 0:
				cuts.append([number, snappedf(float(pieces[number].length) * 0.4, 0.001)])
		_value(name + "/coupes", [cuts, TreeParts.assignment(spec[0], spec[1], spec[2], cuts).parts])
		for part in range(cuts.size() + 1):
			_mesh("%s/morceau/%d" % [name, part], TreeParts.part_mesh(spec[0], spec[1], spec[2], cuts, part))
			_mesh("%s/morceau_nu/%d" % [name, part], TreeParts.part_mesh(spec[0], spec[1], spec[2], cuts, part, false))
			_mesh("%s/faces/%d" % [name, part], TreeParts.cut_faces(spec[0], spec[1], spec[2], cuts, part))
			_value("%s/mesures/%d" % [name, part], [TreeParts.leaf_share(spec[0], spec[1], spec[2], cuts, part), TreeParts.main_span(spec[0], spec[1], spec[2], cuts, part), TreeParts.hidden_fruits(spec[0], spec[1], spec[2], cuts, part)])

func _rocks() -> void:
	for size in range(1, 8):
		for shape in range(1, 8):
			_mesh("rocher/%d/%d" % [size, shape], Rocks.rock_mesh(size, shape))
			var body: StaticBody3D = Rocks.rock_body(size, shape, null)
			var collision: CollisionShape3D = body.get_child(1)
			_value("rocher/%d/%d/collision" % [size, shape], (collision.shape as ConvexPolygonShape3D).points)
			body.free()
	for shape in range(1, 5):
		_mesh("caillou/%d" % shape, Rocks.pebble_mesh(shape))

func _tools() -> void:
	for head in ["hache", "pioche"]:
		for step in [0, 4, 8]:
			_mesh("tete/%s/%d" % [head, step], StoneHeads.mesh(head, step / 8.0, 2))
	for id in ["hache", "pioche"]:
		for turns in [0, 1, 3, 5, 8]:
			for bind in [2, 3]:
				var value := {"objet": id, "pierre": 1 + turns % 2, "taille": 3 + turns % 3, "essence": turns % 4, "longueur": 0.5 + 0.05 * turns, "epaisseur": 3.0 + 0.3 * turns, "lien": bind, "tours": turns}
				_mesh("outil/%s/%d/%d" % [id, turns, bind], ToolModels.mesh(value))

func _fire() -> void:
	_mesh("feu/eteint", Fire.campfire_mesh(false))
	_mesh("feu/allume", Fire.campfire_mesh(true))
	_mesh("feu/flamme_torche", Fire.torch_flame_mesh())
	for id in ["torche", "torche_forte", "archet", "epieu", "gourdin"]:
		for essence in range(4):
			_mesh("bois/%s/%d" % [id, essence], Fire.wood_model({"objet": id, "essence": essence}))
	_mesh("bois/epieu/durci", Fire.wood_model({"objet": "epieu", "essence": 2, "durci": 1}))

func _icons() -> void:
	for id in ["natural", "tools", "inventory", "pebbles", "wood", "plants", "made", "equipment", "autre"]:
		_picture("icone/onglet/%s" % id, ItemIcons.tab(id, 40))
	for value in [{"objet": "torche", "allume": 1}, {"objet": "torche_forte", "allume": 1}, {"objet": "torche"}, {"objet": "epieu", "durci": 1}, {"objet": "pomme"}, {"objet": "caillou"}]:
		_picture("icone/objet/%s/%d" % [value.objet, int(value.get("allume", 0))], ItemIcons.for_value(value))

func _picture(name: String, shown: Texture2D) -> void:
	var image: Image = shown.get_image() if shown != null else null
	found[name] = {"exact": _digest([image.get_size(), image.get_format(), image.get_data()]) if image != null else "aucune"}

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
	var worst_normal := 0.0
	var worst_tangent := 0.0
	var moved_normals := 0
	var all_normals := 0
	for name in before:
		if not after.has(name) or after[name].exact != before[name].exact:
			different.append(name)
			continue
		var a: PackedVector3Array = before[name].get("normales", PackedVector3Array())
		var b: PackedVector3Array = after[name].get("normales", PackedVector3Array())
		if a.size() != b.size():
			different.append(name + " (normales)")
			continue
		all_normals += a.size()
		for index in range(a.size()):
			var gap := (a[index] - b[index]).length()
			if gap > 0.0:
				moved_normals += 1
				worst_normal = maxf(worst_normal, gap)
		var ta: PackedFloat32Array = before[name].get("tangentes", PackedFloat32Array())
		var tb: PackedFloat32Array = after[name].get("tangentes", PackedFloat32Array())
		for index in range(mini(ta.size(), tb.size())):
			worst_tangent = maxf(worst_tangent, absf(ta[index] - tb[index]))
	for name in after:
		if not before.has(name):
			different.append(name + " (nouveau)")
	print("Éléments comparés : %d ; formes différentes : %d" % [before.size(), different.size()])
	for name in different.slice(0, 40):
		print("  différent : ", name)
	print("Normales : %d sur %d bougent, écart le plus grand %.6f ; tangentes : écart le plus grand %.6f" % [moved_normals, all_normals, worst_normal, worst_tangent])
	return 1 if not different.is_empty() else 0
