extends "res://scripts/world/world_terrain.gd"
# Le monde, partie 3 sur 8 (la première, world_base.gd, les présente) :
# rochers et décor : rochers, cailloux, plantes affichées, ce qui suit le sol quand il bouge, objets.json.

const PEBBLE_PIECES := ["eclat_pierre", "eclat_calcaire", "eclat_silex"]

# Hauteur du sol sous un point (collisions du terrain près du joueur, sinon le sol de la graine).
# 0.0.8.51 (trouvé avec le lot Ombres) : sol sous un point d'un bois posé : un rayon qui part de WOOD_RAY_UP au-dessus de
# lui (et non de 6 m : sous terre, il partait au-dessus du sol du monde et trouvait la surface), sans compter les faces vues
# par-dessous (un plafond bas traversé) ; sans rien trouver : comme avant (_ground_at).
const WOOD_RAY_UP := 1.5

func _wood_ground(spot: Vector3) -> float:
	if is_inside_tree():
		var query := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * WOOD_RAY_UP, spot + Vector3.DOWN * 6.0, 1)
		query.hit_back_faces = false
		if is_instance_valid(player):
			query.exclude = [player.get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and not (is_instance_valid(hit.collider) and hit.collider.is_in_group("trees")):
			return hit.position.y
	return _ground_at(spot)

# 0.1.4 (#515) : sous un plafond bas, le rayon part de la roche : le sol dessous compte, pas le dessous du plafond (hit_back_faces).
func _rest_height(spot: Vector3) -> float:
	if is_inside_tree():
		var query := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 1.5, spot + Vector3.DOWN * 6.0, 1)
		query.hit_back_faces = false
		if is_instance_valid(player):
			query.exclude = [player.get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			return hit.position.y
	return terrain.height_at(spot.x, spot.z)


# 0.0.8.9 (bug signalé par l'utilisateur : sur une pente, les objets posés étaient à moitié dans le sol) : la pente du sol
# sous un point (collisions du terrain, sinon le relief de la graine).
func _rest_normal(spot: Vector3) -> Vector3:
	if is_inside_tree():
		var query := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 1.5, spot + Vector3.DOWN * 6.0, 1)
		query.hit_back_faces = false
		if is_instance_valid(player):
			query.exclude = [player.get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and hit.normal.y > 0.3:
			return hit.normal
	var step := 0.25
	var dx := terrain.height_at(spot.x + step, spot.z) - terrain.height_at(spot.x - step, spot.z)
	var dz := terrain.height_at(spot.x, spot.z + step) - terrain.height_at(spot.x, spot.z - step)
	return Vector3(-dx, 2.0 * step, -dz).normalized()

# 0.0.8.15 : l'herbe enlevée (grow faux) ou qui repousse (vrai : gazon posé, même sur un sol creusé) autour de at.
func _set_grass(at: Vector3, grow: bool) -> void:
	var reach := ceili(Fibers.GRASS_RADIUS / SmoothTerrain.STEP)
	var center := Vector2i(roundi(at.x / SmoothTerrain.STEP), roundi(at.z / SmoothTerrain.STEP))
	var tiles := {}
	for dx in range(-reach, reach + 1):
		for dz in range(-reach, reach + 1):
			var cell := center + Vector2i(dx, dz)
			if (Vector2(cell) * SmoothTerrain.STEP).distance_to(Vector2(at.x, at.z)) > Fibers.GRASS_RADIUS:
				continue
			if grow:
				pulled_grass.erase(cell)
				turf_cells[cell] = true
			else:
				pulled_grass[cell] = true
				turf_cells.erase(cell)
			tiles[Vector2i(floori(cell.x * SmoothTerrain.STEP / SmoothTerrain.ZONE_SIZE), floori(cell.y * SmoothTerrain.STEP / SmoothTerrain.ZONE_SIZE))] = true
	for tile in tiles:
		if lawn_tiles.has(tile):
			_rebuild_lawn_tile(tile)
	objects_dirty = true


# 0.0.8.7 : morceaux de liane déjà pris sur un arbre (0 à Fibers.LIANE_PARTS ; anciens mondes : « true » = tout).
func vines_taken(id: String) -> int:
	var taken: Variant = cut_vines.get(id, 0)
	return Fibers.LIANE_PARTS if taken is bool and taken else int(taken)

# La liane du tronc selon ce qui reste : plus courte à chaque morceau pris, plus rien au dernier.
func _show_vine(tree: Node3D) -> void:
	var left := Fibers.LIANE_PARTS - vines_taken(str(tree.get_meta("id", "")))
	var climb: MeshInstance3D = tree.get_node_or_null("Modele/Liane")
	if left <= 0:
		tree.set_meta("liane", false)
		if climb != null:
			climb.queue_free()
		return
	if climb != null and left < Fibers.LIANE_PARTS:
		var base := Trees.trunk(int(tree.get_meta("kind", Trees.LINDEN)), int(tree.get_meta("size", 3)))
		climb.mesh = Plants.vine_mesh(base.x, (base.y + 1.5) * float(left) / Fibers.LIANE_PARTS)
func _refresh_column_plants(column: Vector2i) -> void:
	var kept: Array = []
	for node in column_objects.get(column, []):
		if is_instance_valid(node) and node.is_in_group("plants"):
			node.queue_free()
		else:
			kept.append(node)
	column_objects[column] = kept
	_show_column_plants(column)
const PLANT_ITEMS := ["plante_ortie", "plante_lin", "plante_herbe", "ronronnelle"]
const PLANT_GROUNDS := [-1, SmoothTerrain.DIRT, SmoothTerrain.NEEDLES, SmoothTerrain.CLAY, SmoothTerrain.MUD]
var removed_plants: Dictionary = {}
var planted_plants: Array = []
var plant_regrow: Dictionary = {}
var _regrow_check := 0.0

static func plant_column(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / SmoothTerrain.ZONE_SIZE), floori(z / SmoothTerrain.ZONE_SIZE))

# Plantes d'une colonne : celles de la graine (sans les arrachées) et celles plantées par le joueur.
func column_plants(column: Vector2i) -> Array:
	var list: Array = terrain.plants_in_zone(column).filter(func(plant: Dictionary): return not removed_plants.has(Fibers.plant_id(plant)))
	for plant: Dictionary in planted_plants:
		if plant_column(float(plant.x), float(plant.z)) == column:
			list.append(plant.duplicate())
	return list

func played_total() -> float:
	return float(world_stats.get("temps_de_jeu", 0.0)) + played_since_save

func _replant_column(column: Vector2i) -> void:
	_plant_cache.erase(column)
	if column_objects.has(column):
		_refresh_column_plants(column)

# Le sol visé convient-il à une plante ou au gazon (terre, herbe, pas sous l'eau, à portée) ? Message sinon.
func _plant_spot(hit: Dictionary, what: String) -> bool:
	if hit.is_empty() or not is_instance_valid(hit.get("collider")) or not hit.collider.is_in_group("ground") or hit.normal.y < 0.6:
		_notify("Visez la terre ou l'herbe pour %s." % what)
		return false
	if player.camera.global_position.distance_to(hit.position) > player.place_reach + 0.01:
		_notify("Trop loin : %s m au plus." % str(snappedf(player.place_reach, 0.1)).replace(".", ","))
		return false
	var at: Vector3 = hit.position
	# 0.1.1.3 (#289) : monde de test : rien ne pousse derrière le mur invisible.
	if maxf(absf(at.x), absf(at.z)) > terrain.walls:
		_notify("Trop près du mur invisible.")
		return false
	if water_surface(Vector2(at.x, at.z)) > at.y + 0.05:
		_notify("Pas sous l'eau.")
		return false
	if not ground_kind_under(at + Vector3.UP * 0.3) in PLANT_GROUNDS:
		_notify("Seulement dans la terre ou l'herbe.")
		return false
	return true

func _step_regrow(delta: float) -> void:
	if plant_regrow.is_empty():
		return
	_regrow_check += delta
	if _regrow_check < 2.0:
		return
	_regrow_check = 0.0
	var now := played_total()
	for id: String in plant_regrow.keys():
		if now < float(plant_regrow[id]):
			continue
		plant_regrow.erase(id)
		cut_plants.erase(id)
		objects_dirty = true
		for plant: Dictionary in planted_plants:
			if str(plant.id) == id:
				_replant_column(plant_column(float(plant.x), float(plant.z)))

# 0.0.5.13 : éclats de terre ou de pierre là où l'on vient de creuser (animation simple, une fois).
func _debris(at: Vector3, color: Color, amount: int = 14) -> void:
	var burst := CPUParticles3D.new()
	burst.name = "Debris"
	burst.one_shot = true
	burst.amount = amount
	burst.lifetime = 0.7
	burst.explosiveness = 1.0
	burst.direction = Vector3.UP
	burst.spread = 55.0
	burst.initial_velocity_min = 1.2
	burst.initial_velocity_max = 2.6
	burst.scale_amount_min = 0.6
	burst.scale_amount_max = 1.2
	var piece := BoxMesh.new()
	piece.size = Vector3.ONE * 0.06
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.95
	piece.material = material
	burst.mesh = piece
	burst.position = at + Vector3.UP * 0.05
	add_child(burst)
	burst.emitting = true
	burst.finished.connect(burst.queue_free)

# 0.0.5.18 : objets du monde (objets.json, dans son dossier) : rochers (taille et forme 1 à 7, position X Z,
# rotation) et étiquettes (textes flottants, pour les mondes d'essai). Posés sur le sol de la graine.
# 0.0.5.19 : rochers de la graine (génération version 4), affichés avec leur colonne ; rochers minés à la pioche
# gardés dans objets.json (« rochers_mines » : identifiants), jamais recréés.
var rocks_node: Node3D
var objects_data: Dictionary = {}
var mined_rocks: Dictionary = {}
var _rock_material: ShaderMaterial

static func valid_objects(data: Dictionary) -> bool:
	if data.get("format") != 1.0 and data.get("format") != 1:
		return false
	for rock in data.get("rochers", []):
		if not rock is Dictionary or not int(rock.get("taille", 0)) in range(1, 8) or not int(rock.get("forme", 0)) in range(1, 8):
			return false
		if not (rock.get("x") is float or rock.get("x") is int) or not (rock.get("z") is float or rock.get("z") is int):
			return false
	for label in data.get("etiquettes", []):
		if not label is Dictionary or not label.get("texte") is String:
			return false
	for id in data.get("rochers_mines", []):
		if not id is String:
			return false
	for id in data.get("cailloux_casses", []):
		if not id is String:
			return false
	# 0.0.6 : cubes retirés des rochers entamés : [x, y, z] entiers (sous-cellules du terrain).
	var carved: Variant = data.get("rochers_entames", {})
	if not carved is Dictionary:
		return false
	for id in carved:
		if not carved[id] is Array or not carved[id].all(func(entry): return entry is Array and entry.size() == 3 and entry.all(func(n): return (n is int or n is float) and float(n) == floorf(float(n)))):
			return false
	return true

# Lu avant d'afficher le terrain : les rochers minés ne doivent pas réapparaître avec leur colonne.
func _read_objects() -> void:
	if save_folder.is_empty():
		return
	var saved := Store.read_json(save_folder.path_join(Store.OBJECTS_FILE), valid_objects)
	if saved.has("error"):
		_notify(saved.error)
		notice_time = 8.0
	elif saved.has("held"):
		held_file = Store.OBJECTS_FILE
	if not saved.has("data"):
		return
	objects_data = saved.data
	for id in objects_data.get("rochers_mines", []):
		mined_rocks[id] = true
	_read_carved(objects_data)

func _read_carved(data: Dictionary) -> void:
	for id in data.get("cailloux_casses", []):
		broken_pebbles[id] = true
	# 0.0.7.8 : arbres tombés et arbres coupés.
	var fallen: Variant = data.get("arbres_tombes", {})
	if fallen is Dictionary:
		for id in fallen:
			if fallen[id] is Dictionary and fallen[id].get("direction") is Array and fallen[id].direction.size() == 2:
				fallen_trees[str(id)] = fallen[id]
	for id in data.get("arbres_coupes", []):
		cut_trees[str(id)] = true
	# 0.0.7.12 : coupes par branches et tiges (tree_cuts).
	var parts: Variant = data.get("arbres_branches", {})
	if parts is Dictionary:
		for id in parts:
			if parts[id] is Dictionary and parts[id].get("coupes") is Array and parts[id].get("morceaux") is Dictionary:
				tree_cuts[str(id)] = parts[id]
				# 0.0.8.23 : morceaux dont les feuilles sont tombées (nombres entiers ; lus en nombres à virgule).
				if parts[id].has("nus"):
					var bare: Variant = parts[id].nus
					parts[id].nus = bare.filter(func(value): return value is int or value is float).map(func(value): return int(value)) if bare is Array else []
	# 0.0.7.9 : appuis du terrain sur les rochers.
	for point in data.get("appuis", []):
		if point is Array and point.size() == 3:
			terrain.supports[Vector3i(int(point[0]), int(point[1]), int(point[2]))] = true
	# 0.1.4 (#156) : ce qui attendait en l'air ; réveillé quand le joueur s'en approche (_fall_around).
	terrain.read_waiting(data.get("sable_en_attente"))
	# 0.0.7.5 : fruits cueillis, par arbre (numéros des fruits du modèle, trees.gd fruit_spots).
	for id in data.get("branches_ramassees", []):
		picked_branches[str(id)] = true
	for cell in data.get("herbe_arrachee", []):
		if cell is Array and cell.size() == 2:
			pulled_grass[Vector2i(int(cell[0]), int(cell[1]))] = true
	for id in data.get("plantes_coupees", []):
		cut_plants[str(id)] = true
	# 0.0.8.15 (#239) : plantes arrachées, plantées, repousse, gazon posé.
	for id in data.get("plantes_arrachees", []):
		removed_plants[str(id)] = true
	for plant in data.get("plantes_plantees", []):
		if plant is Dictionary and plant.has("id") and plant.has("x") and plant.has("z"):
			planted_plants.append({"id": str(plant.id), "plante": Plants.kind_of(plant.get("plante", 0)), "x": float(plant.x), "z": float(plant.z), "taille": float(plant.get("taille", 1.0)), "rotation": float(plant.get("rotation", 0.0))})
	var regrow: Variant = data.get("plantes_repousse", {})
	if regrow is Dictionary:
		for id in regrow:
			plant_regrow[str(id)] = float(regrow[id])
	for cell in data.get("gazon_pose", []):
		if cell is Array and cell.size() == 2:
			turf_cells[Vector2i(int(cell[0]), int(cell[1]))] = true
	for id in data.get("lianes_coupees", []):
		cut_vines[str(id)] = Fibers.LIANE_PARTS
	# 0.0.8.7 : morceaux pris par arbre.
	var vines: Variant = data.get("lianes_recoltees", {})
	if vines is Dictionary:
		for id in vines:
			cut_vines[str(id)] = clampi(int(vines[id]), 0, Fibers.LIANE_PARTS)
	for id in data.get("rejets_casses", []):
		broken_shoots[str(id)] = true
	var picked: Variant = data.get("fruits_cueillis", {})
	if picked is Dictionary:
		for id in picked:
			if picked[id] is Array:
				picked_fruits[str(id)] = picked[id].filter(func(number): return number is int or number is float).map(func(number): return int(number))
	var carved: Dictionary = data.get("rochers_entames", {})
	for id in carved:
		carved_rocks[id] = carved[id].map(func(entry): return [int(entry[0]), int(entry[1]), int(entry[2])])

# Objets de la liste du monde (rochers et étiquettes des mondes d'essai), une fois le terrain prêt.
func _load_objects() -> void:
	if not objects_data.is_empty():
		place_objects(objects_data)

func _rocks_parent() -> Node3D:
	if not is_instance_valid(rocks_node):
		rocks_node = Node3D.new()
		rocks_node.name = "Rocks"
		add_child(rocks_node)
	return rocks_node

func _make_rock(rock: Dictionary, id: String) -> StaticBody3D:
	if _rock_material == null:
		_rock_material = TerrainMaterials.surface(true)
	var size := int(rock.taille)
	var shape := int(rock.forme)
	var body := Rocks.rock_body(size, shape, _rock_material)
	var x := float(rock.x)
	var z := float(rock.z)
	# 0.0.8.29 : descendu avec le sol si on a creusé sous tout son appui (_rock_drop).
	var drop := _rock_drop(x, z, size)
	body.position = Vector3(x, terrain.height_at(x, z) + Rocks.bottom_offset(size, shape) - drop, z)
	if drop > 0.0:
		body.set_meta("drop", drop)
	body.rotation.y = deg_to_rad(float(rock.get("rotation", 0.0)))
	body.set_meta("id", id)
	body.set_meta("hits", 0)
	# 0.0.6.4 : rocher de calcaire ; rognon de silex caché au milieu, visible quand on le creuse.
	body.set_meta("look", 1 if rock.get("calcaire", false) else 0)
	if rock.get("calcaire", false):
		for child in body.get_children():
			if child is MeshInstance3D:
				child.material_override = _kind_material(1)
	if rock.get("silex", false):
		var nodule := MeshInstance3D.new()
		nodule.name = "Silex"
		nodule.mesh = Rocks.pebble_mesh(1)
		nodule.scale = Vector3.ONE * minf(0.35, Rocks.SIZES[size - 1] * 0.3)
		nodule.material_override = _kind_material(2)
		body.add_child(nodule)
	_rocks_parent().add_child(body)
	if carved_rocks.has(id) and not _apply_carving(body):
		body.free()
		mined_rocks[id] = true
		return null
	return body

func place_objects(data: Dictionary) -> void:
	objects_data = data
	for id in data.get("rochers_mines", []):
		mined_rocks[id] = true
	_read_carved(data)
	var index := 0
	for rock in data.get("rochers", []):
		var id := "liste_%d" % index
		index += 1
		if not mined_rocks.has(id):
			_make_rock(rock, id)
	for label in data.get("etiquettes", []):
		var text := Label3D.new()
		text.text = label.texte
		text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		text.font_size = 64
		text.pixel_size = 0.006
		text.outline_size = 12
		var x := float(label.get("x", 0.0))
		var z := float(label.get("z", 0.0))
		text.position = Vector3(x, terrain.height_at(x, z) + float(label.get("hauteur", 1.5)), z)
		_rocks_parent().add_child(text)

# Rochers et lacs de la graine d'une colonne (affichés et retirés avec elle).
func _show_column_objects(column: Vector2i, progressive := false) -> void:
	_hide_column_objects(column)
	var at := Time.get_ticks_usec()
	_show_column_pebbles(column)
	if perf_on:
		at = _perf_next("objets_cailloux", at)
	_show_column_river(column)
	if perf_on:
		at = _perf_next("objets_riviere", at)
	for rock in terrain.rocks_in_zone(column):
		if not mined_rocks.has(rock.id):
			var made := _make_rock(rock, rock.id)
			if made != null:
				made.set_meta("column", column)
				_column_object(column, made)
	if perf_on:
		_perf("objets_rochers", at)
		at = Time.get_ticks_usec()
	# 0.0.6.9 (#149) : arbres fruitiers de la colonne (génération 21), détaillés de près, simplifiés au loin.
	var column_trees: Array = terrain.trees_in_zone(column)
	if perf_on:
		_perf("objets_arbres_liste", at)
		at = Time.get_ticks_usec()
	for tree in column_trees:
		# 0.0.7.20 : en se déplaçant, quelques arbres par image (tree_queue) : avant, tous ceux d'une colonne d'un coup
		# (jusqu'à 100 ms en forêt). À l'ouverture et autour du joueur, tout de suite.
		if progressive:
			tree_queue.append([column, tree])
		else:
			_make_column_tree(column, tree)
	if perf_on:
		at = _perf_next("objets_arbres", at)
	_rebuild_dirty_series()
	if perf_on:
		at = _perf_next("objets_arbres_series", at)
	# 0.0.6.16 (#182) : plantes à fibres de la colonne (génération 27). 0.0.7.25 : en se déplaçant, plus tard (detail_queue).
	if not progressive:
		_show_column_plants(column)
	if perf_on:
		_perf("objets_plantes", at)
	for lake in terrain.lakes_in_zone(column):
		var water := MeshInstance3D.new()
		water.name = "Lac"
		water.mesh = lake_water_mesh(terrain, lake)
		if _water_material == null:
			_water_material = ShaderMaterial.new()
			_water_material.shader = preload("res://shaders/water.gdshader")
			_water_material.set_shader_parameter("tone", 0.85 if is_compat() else 1.0)
			_clip_water()
		water.material_override = _water_material
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		water.position = Vector3(lake.center.x, flowing.lake_level_now(lake) if flowing != null else lake.level, lake.center.y)
		water.set_meta("lake_id", terrain.lake_id(lake))
		water.set_meta("column", column)
		water.add_to_group("water")
		_rocks_parent().add_child(water)
		_column_object(column, water)


# Arbres des colonnes à créer, [colonne, arbre de la graine], quelques-uns par image (TREE_BUDGET_USEC).
var tree_queue: Array = []


func _show_column_plants(column: Vector2i) -> void:
	var plant_list: Array = column_plants(column)
	if plant_list.is_empty():
		return
	for plant: Dictionary in plant_list:
		if cut_plants.has(Fibers.plant_id(plant)):
			plant.coupee = true
	for node in Plants.column_nodes(plant_list, terrain.height_at):
		node.set_meta("column", column)
		_rocks_parent().add_child(node)
		_column_object(column, node)

func _process_detail_queue(budget_usec: int) -> void:
	var deadline := Time.get_ticks_usec() + budget_usec
	while not detail_queue.is_empty() and Time.get_ticks_usec() < deadline:
		# La plus proche du joueur d'abord.
		var best := 0
		for index in range(1, detail_queue.size()):
			if Vector2(detail_queue[index] - view_center).length_squared() < Vector2(detail_queue[best] - view_center).length_squared():
				best = index
		var column: Vector2i = detail_queue[best]
		detail_queue.remove_at(best)
		if not built_columns.has(column):
			continue
		# Chantier d'optimisation (après 0.0.8.89) : chronomètres « herbe » et « plantes » (parts de « arbres_file »).
		var part_at := Time.get_ticks_usec() if perf_on else 0
		_rebuild_lawn_tile(column)
		if perf_on:
			part_at = _perf_next("herbe", part_at)
		_show_column_plants(column)
		if perf_on:
			_perf("plantes", part_at)
	# 0.0.7.26 : branches mortes et rejets après l'herbe et les plantes.
	while detail_queue.is_empty() and Time.get_ticks_usec() < deadline and _process_one_stick_column():
		pass


# 0.0.7.25 (mesures Web : la caméra entrait dans les troncs d'un arbre à plusieurs tiges) : une collision par tige
# principale et par grosse branche basse (sous BRANCH_COLLISION_TOP m, au moins BRANCH_COLLISION_RADIUS de rayon), le long
# de leur axe (squelette de tree_parts.gd), STEM_COLLISIONS_MAX au plus ; en plus du tronc au pied (Trees.tree_body).
# 0.0.8.11 (rapport Web : la caméra entrait encore dans les noisetiers, 9 à 11 tiges) : d'abord toutes les tiges, puis les
# branches basses (avant : dans l'ordre du squelette, 8 au plus : des tiges restaient sans collision).
const STEM_COLLISIONS_MAX := 12
const BRANCH_COLLISION_TOP := 2.2
const BRANCH_COLLISION_RADIUS := 0.05
const STEM_COLLISION_LENGTH := 2.5

# 0.0.9.21 (#327, F9) : tiges et formes de collision gardées par modèle (espèce, taille, forme) et partagées par tous
# les arbres pareils (avant : squelette copié et trié, une forme neuve par tige pour chaque arbre). Personne ne change
# ces formes : un arbre coupé ou couché en reçoit de neuves (_tree_collision).
static var _stem_models: Dictionary = {}

static func _stem_model(kind: int, size: int, form: int) -> Array:
	var key := Vector3i(kind, size, form)
	if _stem_models.has(key):
		return _stem_models[key]
	var pieces: Array = TreeParts.skeleton(kind, size, form).pieces.duplicate()
	pieces.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a.root and a.tip.y > 0.5) and not (b.root and b.tip.y > 0.5))
	var stems := []
	for piece: Dictionary in pieces:
		if stems.size() >= STEM_COLLISIONS_MAX:
			break
		var radius: float = maxf(piece.profile[0], piece.profile[1])
		var stem: bool = piece.root and piece.tip.y > 0.5
		var low_branch: bool = not piece.root and piece.start.y < BRANCH_COLLISION_TOP and radius >= BRANCH_COLLISION_RADIUS
		if not stem and not low_branch:
			continue
		var length := minf(float(piece.length), STEM_COLLISION_LENGTH)
		var direction: Vector3 = piece.direction
		var shape := CylinderShape3D.new()
		shape.radius = maxf(radius, 0.03)
		shape.height = length
		var basis := Basis(Quaternion(Vector3.UP, direction.normalized())) if absf(direction.normalized().dot(Vector3.UP)) < 0.9999 else Basis.IDENTITY
		stems.append([shape, Transform3D(basis, piece.start + direction * length * 0.5)])
	_stem_models[key] = stems
	return stems

func _add_stem_collisions(tree: Node3D) -> void:
	var model: Node3D = tree.get_node_or_null("Modele")
	if model == null:
		return
	for stem: Array in _stem_model(int(tree.get_meta("kind")), int(tree.get_meta("size")), int(tree.get_meta("form"))):
		var collision := CollisionShape3D.new()
		collision.name = "Tige"
		collision.shape = stem[0]
		collision.transform = model.transform * stem[1]
		tree.add_child(collision)

func _column_object(column: Vector2i, node: Node) -> void:
	if not column_objects.has(column):
		column_objects[column] = []
	column_objects[column].append(node)

# 0.0.6.3 : cailloux d'une colonne, dessinés d'un coup par forme ; chacun a une petite collision ronde pour la pioche,
# sur la couche 2 : le joueur passe sur les petits sans buter, les deux plus gros (couches 1 et 2) l'arrêtent.
# Cassés : objets.json, « cailloux_casses » (identifiants) ; coups déjà donnés : seulement pendant la partie.
var broken_pebbles: Dictionary = {}
# 0.0.7.5 : fruits cueillis : identifiant de l'arbre → numéros des fruits.
var picked_fruits: Dictionary = {}
var pebble_hits: Dictionary = {}

func _stone_material() -> ShaderMaterial:
	if _rock_material == null:
		_rock_material = TerrainMaterials.surface(true)
	return _rock_material

# 0.0.6.4 : calcaire (rochers) et silex (cailloux, rognons) : même matière, autre aspect (rock_kind 1 ou 2).
var _kind_materials: Dictionary = {}

func _kind_material(kind: int) -> ShaderMaterial:
	if not _kind_materials.has(kind):
		var made := TerrainMaterials.surface(true)
		made.set_shader_parameter("rock_kind", kind)
		_kind_materials[kind] = made
	return _kind_materials[kind]

func _show_column_pebbles(column: Vector2i) -> void:
	_hide_column_pebbles(column)
	# 0.0.6.18 (#175) : placements gardés par colonne et par forme ; dessinés par carré de 4 × 4 colonnes (avant : un dessin
	# par forme et par colonne, près de 2 000 dessins par image, les trois quarts de tous) ; collisions seulement près du joueur.
	var by_shape := {}
	var bodies := []
	# 0.0.9.53 (optimisation) : les cailloux reçus d'un fil de calcul avec la colonne (les mêmes : la graine seule en décide).
	var pebbles: Array = worker_pebbles[column] if worker_pebbles.has(column) else terrain.pebbles_in_zone(column)
	worker_pebbles.erase(column)
	for pebble in pebbles:
		if broken_pebbles.has(pebble.id):
			continue
		var size: int = pebble.taille
		var shape: int = pebble.forme
		# Rapetisse un peu à chaque coup déjà reçu.
		var shrink: float = 1.0 - 0.2 * pebble_hits.get(pebble.id, 0)
		var diameter: float = Rocks.PEBBLE_SIZES[size - 1] * shrink
		# 0.0.8.29 : sur le sol réel si on a creusé dessous (floor_at ; sans changement : le sol de la graine).
		var lift: float = Rocks.pebble_lift(size, shape) * shrink
		var at := Vector3(pebble.x, terrain.floor_at(pebble.x, pebble.z) + lift, pebble.z)
		# Formes 1 à 7 ; aspect de chacun dans la donnée du caillou (0 pierre, 1 calcaire, 2 silex : terrain_surface.gdshader).
		var group := shape
		var look := 2.0 if pebble.get("silex", false) else (1.0 if pebble.get("calcaire", false) else 0.0)
		var basis := Basis(Vector3.UP, deg_to_rad(pebble.rotation)).scaled(Vector3.ONE * diameter)
		var placed: PackedFloat32Array = by_shape.get(group, PackedFloat32Array())
		placed.append_array([basis.x.x, basis.y.x, basis.z.x, at.x, basis.x.y, basis.y.y, basis.z.y, at.y, basis.x.z, basis.y.z, basis.z.z, at.z, 1.0, 1.0, 1.0, 1.0, look, 0.0, 0.0, 0.0])
		by_shape[group] = placed
		# … puis sa forme, sa place dans le dessin de sa forme (hauteur à corriger, _snap_pebbles) et sa hauteur au-dessus du sol.
		bodies.append([pebble.id, size, shape, diameter, at, int(look), float(pebble.rotation), group, placed.size() / 20 - 1, lift])
	pebble_shapes[column] = by_shape
	pebble_bodies[column] = bodies
	_pebble_block_changed(column)
	if _pebble_near(column):
		_build_pebble_bodies(column)

# Petites collisions rondes des cailloux d'une colonne (pour la pioche ; les deux plus gros arrêtent le joueur).
static var _pebble_spheres: Dictionary = {}

func _build_pebble_bodies(column: Vector2i) -> void:
	if column_pebbles.has(column) or not pebble_bodies.has(column):
		return
	var nodes := []
	for spec: Array in pebble_bodies[column]:
		var size: int = spec[1]
		var body := StaticBody3D.new()
		body.name = "Caillou"
		body.add_to_group("pebbles")
		body.set_meta("id", spec[0])
		body.set_meta("pebble", Vector2i(size, spec[2]))
		body.set_meta("column", column)
		# 0.0.7.3 : aspect (0 pierre, 1 calcaire, 2 silex) : objet ramassé ou éclats.
		body.set_meta("look", spec[5] if spec.size() > 5 else 0)
		body.set_meta("rotation", spec[6] if spec.size() > 6 else 0.0)
		body.collision_layer = 3 if size >= 6 else 2
		body.collision_mask = 0
		var collision := CollisionShape3D.new()
		# 0.0.9.21 (#327, S7) : une boule par rayon, partagée (les tailles des cailloux sont peu nombreuses).
		var radius := maxf(float(spec[3]) * 0.42, 0.04)
		var sphere: SphereShape3D = _pebble_spheres.get(radius)
		if sphere == null:
			sphere = SphereShape3D.new()
			sphere.radius = radius
			_pebble_spheres[radius] = sphere
		collision.shape = sphere
		body.add_child(collision)
		body.position = spec[4]
		_rocks_parent().add_child(body)
		nodes.append(body)
	column_pebbles[column] = nodes
	# 0.0.8.29 : une fois les collisions du terrain prêtes, chaque caillou est posé sur le sol dessiné (_settle_objects).
	object_settle[column] = Engine.get_physics_frames()

func _hide_column_pebbles(column: Vector2i) -> void:
	for node in column_pebbles.get(column, []):
		if is_instance_valid(node):
			node.free()
	column_pebbles.erase(column)
	pebble_bodies.erase(column)
	if pebble_shapes.erase(column):
		_pebble_block_changed(column)

# Carrés de cailloux (4 × 4 colonnes) : un dessin par forme et par aspect, refait quand une de ses colonnes change.
const PEBBLE_BLOCK := 4
var pebble_shapes: Dictionary = {}
var pebble_blocks: Dictionary = {}
var changed_pebble_blocks: Dictionary = {}

func _pebble_near(column: Vector2i) -> bool:
	var here := _player_column()
	return maxi(absi(column.x - here.x), absi(column.y - here.y)) <= PEBBLE_REACH

var _pebbles_look: ShaderMaterial

func _pebble_material() -> ShaderMaterial:
	if _pebbles_look == null:
		_pebbles_look = TerrainMaterials.surface(true)
		_pebbles_look.set_shader_parameter("kind_per_instance", true)
	return _pebbles_look

func _pebble_block_changed(column: Vector2i) -> void:
	changed_pebble_blocks[Vector2i(floori(column.x / float(PEBBLE_BLOCK)), floori(column.y / float(PEBBLE_BLOCK)))] = true

func _update_pebble_blocks() -> void:
	for block: Vector2i in changed_pebble_blocks:
		_rebuild_pebble_block(block)
	changed_pebble_blocks.clear()

func _rebuild_pebble_block(block: Vector2i) -> void:
	for node in pebble_blocks.get(block, []):
		if is_instance_valid(node):
			node.free()
	pebble_blocks.erase(block)
	var by_shape := {}
	for x in range(block.x * PEBBLE_BLOCK, block.x * PEBBLE_BLOCK + PEBBLE_BLOCK):
		for z in range(block.y * PEBBLE_BLOCK, block.y * PEBBLE_BLOCK + PEBBLE_BLOCK):
			var shapes: Dictionary = pebble_shapes.get(Vector2i(x, z), {})
			for group: int in shapes:
				var placed: PackedFloat32Array = by_shape.get(group, PackedFloat32Array())
				placed.append_array(shapes[group])
				by_shape[group] = placed
	var nodes := []
	for group: int in by_shape:
		var buffer: PackedFloat32Array = by_shape[group]
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		# Couleur blanche (neutre) en plus de l'aspect : sans elle, le rendu Compatibility (Web) lisait l'aspect comme couleur.
		multi.use_colors = true
		multi.use_custom_data = true
		multi.mesh = Rocks.pebble_mesh(group)
		multi.instance_count = buffer.size() / 20
		multi.buffer = buffer
		var drawn := MultiMeshInstance3D.new()
		drawn.name = "Cailloux"
		drawn.multimesh = multi
		drawn.material_override = _pebble_material()
		# 0.0.8.11 : les petits cailloux ne projettent plus d'ombre (les rochers, si).
		drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rocks_parent().add_child(drawn)
		nodes.append(drawn)
	if not nodes.is_empty():
		pebble_blocks[block] = nodes

# whole : cassé d'un coup (Survie à mains nues, 0.0.7.28) ; pieces_drop faux : rien à récupérer. 0.1.2.6 (#370) : « Jeter » : les
# éclats restent au sol.
func strike_pebble(body: StaticBody3D, whole := false, pieces_drop := true) -> bool:
	var id: String = body.get_meta("id")
	var kind: Vector2i = body.get_meta("pebble")
	var column: Vector2i = body.get_meta("column")
	var at := body.global_position
	_debris(at, Color("#6f6b66"))
	_impact_sound(at)
	pebble_hits[id] = pebble_hits.get(id, 0) + 1
	if whole or pebble_hits[id] >= Rocks.PEBBLE_HITS[kind.x - 1]:
		pebble_hits.erase(id)
		broken_pebbles[id] = true
		objects_dirty = true
		# 0.0.7.3 : le caillou cassé donne des éclats (250 g au plus chacun), qui tombent à côté du joueur.
		var weight: float = Inventory.PEBBLE_WEIGHTS[kind.x - 1]
		var pieces := maxi(1, ceili(weight / 250.0))
		if pieces_drop:
			_give_pieces(PEBBLE_PIECES[int(body.get_meta("look", 0))], pieces, roundf(weight / pieces), at)
	_show_column_pebbles(column)
	# Colonne visée : ses collisions refaites tout de suite (elle est près du joueur).
	_build_pebble_bodies(column)
	return true

func _give_pieces(id: String, pieces: int, weight: float, from: Vector3) -> void:
	if player.gesture.get("garder", true):
		drop_pieces(id, pieces, weight, from)
	else:
		leave_pieces(id, pieces, weight, from)

func _hide_column_objects(column: Vector2i) -> void:
	for node in column_objects.get(column, []):
		if is_instance_valid(node):
			node.free()
	column_objects.erase(column)
	tree_queue = tree_queue.filter(func(next: Array): return next[0] != column)
	detail_queue.erase(column)
	for node in column_series.get(column, []):
		if is_instance_valid(node):
			node.free()
	column_series.erase(column)
	series_dirty.erase(column)
	_hide_column_pebbles(column)
	_hide_column_sticks(column)

# Coup de pioche sur un rocher : il se fend un peu à chaque coup ; au bout d'autant de coups que sa taille, il casse.
# Coups de pioche par sous-cellule selon la pierre (plus dure : plus de coups). Roche-mère : jamais (hors limites).
const STONE_HITS := {SmoothTerrain.STONE: 1, SmoothTerrain.DARK_STONE: 2, SmoothTerrain.LIMESTONE: 1, SmoothTerrain.COAL: 1, SmoothTerrain.FLINT: 2}
# 0.0.6.4 : éclats de la couleur de la matière frappée.
const STONE_DEBRIS := {SmoothTerrain.DARK_STONE: Color("#4a4744"), SmoothTerrain.LIMESTONE: Color("#c4bca8"), SmoothTerrain.COAL: Color("#141416"), SmoothTerrain.FLINT: Color("#2a2a2e")}
var stone_target := Vector3i(999999, 0, 0)
var stone_hits := 0

func _strike_stone(point: Vector3i, at: Vector3, normal: Vector3 = Vector3.UP) -> bool:
	var kind: int = terrain.materials.get(point, terrain.natural_kind(point))
	if point != stone_target:
		stone_target = point
		stone_hits = 0
	stone_hits += 1
	_debris(at, STONE_DEBRIS.get(kind, Color("#6f6b66")))
	_impact_sound(at)
	if stone_hits < STONE_HITS.get(kind, 1):
		return true
	stone_target = Vector3i(999999, 0, 0)
	stone_hits = 0
	# 0.0.8.61 (#267) : toute la taille du geste ; 0.1.2.6 (#370) : celui du pinceau, la terre à côté comprise s'il prend tout.
	var taken := _taken_at(point, normal, kind)
	var stones := _stone_kinds(taken.now)
	var done := _apply_terrain(dug_updates(taken.now, taken.placed), true)
	if done:
		_gesture_done(taken)
		# Un passage montré à la souris ou figé, en plusieurs coups : il reste jusqu'au dernier.
		if not gesture_passage() or taken.now.size() == taken.cells.size():
			player.forget_done()
	# 0.0.7.3 : la sous-cellule cassée donne sa matière (0.0.8.50), une poignée par sous-cellule (0.0.8.61).
	if done and player.gesture.get("matiere", true):
		_harvest_dug(stones, at)
	return done

# 0.0.6 : rocher creusé à la pioche, une sous-cellule de 50 cm par coup (cubes alignés sur le terrain) ;
# la forme se creuse là où l'on frappe. Sauvegarde : objets.json, « rochers_entames » (cubes retirés par rocher).
var carved_rocks: Dictionary = {}

# pieces_drop : faux en Survie à mains nues (0.0.7.28) : rien à récupérer.

# 0.0.8.29 : repère où le rocher a été taillé : sa place d'origine, avant d'être descendu avec le sol creusé dessous
# (« drop », m). Les coups de pioche enregistrés (sous-cellules du monde) restent ainsi justes quand il descend.
func _rock_frame(body: Node3D) -> Transform3D:
	return body.global_transform.translated(Vector3.UP * float(body.get_meta("drop", 0.0)))

# Petits cailloux (tailles 1 à 7) de l'aspect donné (0 pierre, 1 calcaire, 2 silex). to_hand : en Survie, d'abord dans
# la main choisie (comme les éclats) ; sinon, et pour ce qui ne tient pas, au sol près de « near ».
func drop_pebbles(look: int, sizes: Array, from: Vector3, near := Vector3.INF, to_hand := true) -> void:
	if not is_instance_valid(ground) or not is_instance_valid(player):
		return
	var id: String = PEBBLE_ITEMS[clampi(look, 0, 2)]
	for size in sizes:
		var instance := {"taille": clampi(int(size), 1, 7), "forme": ground.rng.randi_range(1, 7), "rotation": ground.rng.randf_range(0.0, TAU)}
		if to_hand and survival():
			# 0.1.4 (#515) : ce qui ne rentre pas : derrière le joueur.
			var pebble := {"objet": id, "pile": [instance]}
			if inventory.add_to_selected(pebble).added < 1:
				tell_full(put_behind(pebble, 0, from))
			continue
		var flat := instance.duplicate()
		flat.objet = id
		ground.drop(flat, from, clear_near(_beside_player() - player.global_position) if near == Vector3.INF else near, _rest_height, 0.25 if near == Vector3.INF else 0.45)

func mine_rock(body: StaticBody3D, hit: Dictionary = {}, pieces_drop := true) -> bool:
	var id: String = body.get_meta("id")
	var frame := _rock_frame(body)
	var lowered := Vector3.UP * float(body.get_meta("drop", 0.0))
	if not body.has_meta("grid"):
		var rock: Vector2i = body.get_meta("rock")
		body.set_meta("grid", Rocks.shape_grid(rock.x, rock.y, frame))
	var grid: Dictionary = body.get_meta("grid")
	var aim: Vector3 = hit.get("position", body.global_position)
	var normal: Vector3 = hit.get("normal", Vector3.UP)
	var removed: Array = carved_rocks.get(id, [])
	var rock_size: Vector2i = body.get_meta("rock")
	var noise := Rocks._noise_for(rock_size.x, rock_size.y)
	var inverse := frame.affine_inverse()
	# La sous-cellule visée, ou la suivante plus au fond si elle est déjà vide ou hors du rocher.
	var chosen := Vector3i(999999, 0, 0)
	for depth in [0.15, 0.4, 0.65, 0.9]:
		var point := SmoothTerrain.point_of(aim + lowered - normal * depth)
		if [point.x, point.y, point.z] in removed:
			continue
		if Rocks.shape_distance(inverse * (Vector3(point) * SmoothTerrain.STEP), rock_size.x, rock_size.y, noise) < 0.3:
			chosen = point
			break
	_debris(aim, Color("#6f6b66"))
	_impact_sound(aim)
	if chosen.x == 999999:
		return false
	removed.append([chosen.x, chosen.y, chosen.z])
	var look := int(body.get_meta("look", 0))
	# 0.0.8.29 (signalé par l'utilisateur : un bout de pierre restait en l'air, rien ne le retenait ; mesuré : 21 rochers
	# sur 21, dès le 1er au 44e coup) : ce qui ne tient plus au sol tombe en cailloux. Retirer ses cubes peut détacher
	# un autre bout : on recommence jusqu'à ce que tout tienne.
	var fallen_cells := 0
	var fallen_from := Vector3.ZERO
	for turn in range(FLOATING_ROCK_TURNS):
		var fallen := _floating_rock_cubes(body, removed)
		if fallen.is_empty():
			break
		for cube in fallen:
			removed.append(cube)
			fallen_from += Vector3(cube[0], cube[1], cube[2]) * SmoothTerrain.STEP
		fallen_cells += fallen.size()
	carved_rocks[id] = removed
	objects_dirty = true
	if pieces_drop:
		# 0.0.8.29 (demande de l'utilisateur : « des petits cailloux qui ressortent, pas juste des éclats ») : chaque coup
		# donne un petit caillou (tailles 1 à 3) et un éclat (avant : deux éclats).
		drop_pebbles(look, [ground.rng.randi_range(1, 3)] if is_instance_valid(ground) else [], aim, Vector3.INF, player.gesture.get("garder", true))
		_give_pieces("eclat_calcaire" if look == 1 else "eclat_pierre", 1, STONE_PIECE_WEIGHT, aim)
		if fallen_cells > 0 and is_instance_valid(ground):
			# Le bout tombé : 1 à 6 cailloux (tailles 2 à 4) selon sa grosseur, au sol sous lui.
			var from := fallen_from / fallen_cells - lowered
			var sizes := []
			for index in range(clampi(fallen_cells, 1, 6)):
				sizes.append(ground.rng.randi_range(2, 4))
			drop_pebbles(look, sizes, from, Vector3(from.x, _rest_height(from), from.z), false)
			show_choice("Un bout du rocher est tombé")
	if not _apply_carving(body):
		carved_rocks.erase(id)
		mined_rocks[id] = true
		body.queue_free()
		show_choice("Rocher cassé")
	_settle_on_rock(body)
	return true

# 0.1.2.2 (#427) : ce qui est posé sur un rocher taillé, cassé ou descendu se repose dessous (_settle_objects) ; avant, un
# caillou posé dessus restait en l'air jusqu'au prochain changement du terrain.
func _settle_on_rock(rock: Node3D) -> void:
	var size := int(rock.get_meta("rock", Vector2i(1, 1)).x)
	var reach: float = Rocks.SIZES[clampi(size, 1, Rocks.SIZES.size()) - 1] + 0.5
	var at := Vector2(rock.global_position.x, rock.global_position.z)
	for x in range(floori((at.x - reach) / SmoothTerrain.ZONE_SIZE), floori((at.x + reach) / SmoothTerrain.ZONE_SIZE) + 1):
		for z in range(floori((at.y - reach) / SmoothTerrain.ZONE_SIZE), floori((at.y + reach) / SmoothTerrain.ZONE_SIZE) + 1):
			object_settle[Vector2i(x, z)] = Engine.get_physics_frames()

const FLOATING_ROCK_TURNS := 8

# 0.0.8.29 : morceaux d'un rocher entamé qui ne touchent plus le sol (même par d'autres morceaux) : les cubes de 50 cm
# (sous-cellules, comme les coups de pioche) où ils sont, à retirer ([x, y, z], pas déjà retirés). Points de la grille du
# rocher (Rocks.shape_grid) encore dedans, reliés de proche en proche à ceux qui touchent le terrain ; les autres tombent
# (tous, si plus rien ne touche le sol : le rocher est alors cassé).
func _floating_rock_cubes(body: StaticBody3D, removed: Array) -> Array:
	if not body.has_meta("grid"):
		return []
	var grid: Dictionary = body.get_meta("grid")
	var values: PackedFloat32Array = Rocks.carved_values(grid, removed.map(func(entry): return Vector3(entry[0], entry[1], entry[2]) * SmoothTerrain.STEP))
	var count: int = grid.count
	var step: float = grid.step
	var origin: Vector3 = grid.origin
	var state := PackedByteArray()
	state.resize(count * count * count)
	var stack := PackedInt32Array()
	for x in range(count):
		for z in range(count):
			var ground := INF
			for y in range(count):
				var index := (x * count + y) * count + z
				if values[index] >= 0.0:
					continue
				state[index] = 1
				var at := origin + Vector3(x, y, z) * step
				if is_inf(ground):
					ground = terrain.height_at(at.x, at.z)
				if at.y <= ground + step * 1.5:
					state[index] = 2
					stack.append(index)
	while not stack.is_empty():
		var index: int = stack[stack.size() - 1]
		stack.resize(stack.size() - 1)
		var x := index / (count * count)
		var y := (index / count) % count
		var z := index % count
		for offset in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			var nx: int = x + offset.x
			var ny: int = y + offset.y
			var nz: int = z + offset.z
			if nx < 0 or ny < 0 or nz < 0 or nx >= count or ny >= count or nz >= count:
				continue
			var next := (nx * count + ny) * count + nz
			if state[next] == 1:
				state[next] = 2
				stack.append(next)
	var taken := {}
	for entry in removed:
		taken[Vector3i(int(entry[0]), int(entry[1]), int(entry[2]))] = true
	var cubes := {}
	for index in range(state.size()):
		if state[index] != 1:
			continue
		var at := origin + Vector3(index / (count * count), (index / count) % count, index % count) * step
		var cell := SmoothTerrain.point_of(at)
		if not taken.has(cell):
			cubes[cell] = true
	# Tout tient : ces distances servent telles quelles à refaire la forme (_apply_carving), sans les recalculer.
	if cubes.is_empty():
		_carved_ready = {"id": body.get_meta("id"), "cubes": removed.size(), "values": values}
	return cubes.keys().map(func(cell: Vector3i): return [cell.x, cell.y, cell.z])

var _carved_ready: Dictionary = {}

func _apply_carving(body: StaticBody3D) -> bool:
	if not body.has_meta("grid"):
		var rock: Vector2i = body.get_meta("rock")
		body.set_meta("grid", Rocks.shape_grid(rock.x, rock.y, _rock_frame(body)))
	var centers: Array = carved_rocks.get(body.get_meta("id"), []).map(func(entry): return Vector3(entry[0], entry[1], entry[2]) * SmoothTerrain.STEP)
	var grid: Dictionary = body.get_meta("grid")
	var ready: bool = _carved_ready.get("id", "") == body.get_meta("id") and int(_carved_ready.get("cubes", -1)) == centers.size()
	var faces := Rocks.carved_faces(grid, _carved_ready.values if ready else Rocks.carved_values(grid, centers))
	_carved_ready = {}
	if faces.is_empty():
		return false
	var inverse := _rock_frame(body).affine_inverse()
	var local := PackedVector3Array()
	local.resize(faces.size())
	for index in range(faces.size()):
		local[index] = inverse * faces[index]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_color(Color(1.0, 0.0, 1.0, 1.0))
	for vertex in local:
		tool.add_vertex(vertex)
	tool.index()
	tool.generate_normals()
	for child in body.get_children():
		if child is MeshInstance3D and child.name != "Silex":
			child.mesh = tool.commit()
		elif child is CollisionShape3D:
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = true
			shape.set_faces(local)
			child.shape = shape
	return true

# Petit choc de pioche : son fait ici (bruit bref et note sourde qui s'éteignent vite), aucun fichier externe.
static var _impact_stream: AudioStreamWAV

func _impact_sound(at: Vector3) -> void:
	if _impact_stream == null:
		var rate := 22050
		var data := PackedByteArray()
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var length := int(rate * 0.14)
		data.resize(length * 2)
		for index in range(length):
			var t := float(index) / rate
			var fade := exp(-t * 38.0)
			var sample := (rng.randf_range(-1.0, 1.0) * 0.55 + sin(TAU * 190.0 * t) * 0.45 + sin(TAU * 1300.0 * t) * 0.2 * exp(-t * 90.0)) * fade
			data.encode_s16(index * 2, int(clampf(sample, -1.0, 1.0) * 26000.0))
		_impact_stream = AudioStreamWAV.new()
		_impact_stream.format = AudioStreamWAV.FORMAT_16_BITS
		_impact_stream.mix_rate = rate
		_impact_stream.data = data
	var player_3d := AudioStreamPlayer3D.new()
	player_3d.stream = _impact_stream
	player_3d.pitch_scale = randf_range(0.9, 1.1)
	player_3d.volume_db = -6.0
	player_3d.bus = "Effets"
	add_child(player_3d)
	player_3d.global_position = at
	player_3d.finished.connect(player_3d.queue_free)
	player_3d.play()

func _save_objects() -> bool:
	if save_folder.is_empty() or not objects_dirty:
		return true
	# 0.0.9.20 (#327, S8) : plus de copies profondes (12 à 13 ms d'un coup à chaque sauvegarde automatique) : le fichier est
	# écrit tout de suite, rien n'est changé dans les listes du jeu ; une copie de surface suffit pour les clés ajoutées.
	var data := objects_data.duplicate()
	if data.is_empty():
		data = {"format": 1}
	data.rochers_mines = mined_rocks.keys()
	data.rochers_entames = carved_rocks
	data.cailloux_casses = broken_pebbles.keys()
	data.fruits_cueillis = picked_fruits
	# 0.0.7.26 (#212) : branches mortes de la graine ramassées, rejets cassés.
	data.branches_ramassees = picked_branches.keys()
	data.rejets_casses = broken_shoots.keys()
	# 0.0.8.4 (#213) : plantes à fibres récoltées et lianes récoltées (identifiant de l'arbre).
	data.plantes_coupees = cut_plants.keys()
	# 0.0.8.7 : morceaux de liane pris par arbre (avant : seulement les arbres, liane entière).
	data.erase("lianes_coupees")
	data.lianes_recoltees = cut_vines
	# 0.0.8.8 : herbe arrachée (cases de 50 cm).
	data.herbe_arrachee = pulled_grass.keys().map(func(cell): return [cell.x, cell.y])
	# 0.0.8.15 (#239) : plantes arrachées (de la graine), plantées par le joueur, leur repousse, gazon posé.
	data.plantes_arrachees = removed_plants.keys()
	data.plantes_plantees = planted_plants
	data.plantes_repousse = plant_regrow
	data.gazon_pose = turf_cells.keys().map(func(cell): return [cell.x, cell.y])
	data.arbres_tombes = fallen_trees
	data.arbres_coupes = cut_trees.keys()
	data.arbres_branches = tree_cuts
	data.appuis = terrain.supports.keys().map(func(point: Vector3i): return [point.x, point.y, point.z])
	# 0.1.4 (#156) : ce qui attend en l'air, trop loin du joueur. Une version plus ancienne ne lit pas cette clé : ce sable reste en l'air jusqu'à ce qu'on y touche.
	if terrain.waiting_count > 0:
		data.sable_en_attente = terrain.pack_waiting()
	else:
		data.erase("sable_en_attente")
	# 0.0.7.3 : objets posés au sol (ground_items.gd).
	if is_instance_valid(ground):
		# 0.1.4 (#515) : et ce qui dépasse des très gros tas de matière (ground_items.gd, SPELLED_MOST).
		var lists: Array = ground.saved_lists()
		data.objets_au_sol = lists[0] + balls_to_array()
		if lists[1].is_empty():
			data.erase("tas_au_sol")
		else:
			data.tas_au_sol = lists[1]
	# 0.0.8.41 : contenu des sacs posés pleins.
	data.sacs_contenus = {}
	for id in Inventory.stored_bags:
		data.sacs_contenus[str(id)] = Inventory.stored_bags[id].map(func(value): return Inventory._saved(value) if not value.is_empty() else {})
	var ok := Store.write_json(save_folder.path_join(Store.OBJECTS_FILE), data)
	if ok:
		objects_dirty = false
	return ok

# --- 0.0.8.29 (demande de l'utilisateur : rien ne reste en l'air sans appui ; mesuré : en creusant dessous, cailloux et
# rochers restaient de 1,4 à 2,8 m en l'air, rien ne les reposait) : ce qui est posé sur le sol le suit quand il change.
# Rien n'est calculé à chaque image : seulement là où le terrain vient de changer, ou quand une colonne arrive près du
# joueur. Rien n'est enregistré en plus pour les cailloux et les rochers : leur hauteur se déduit du terrain creusé.

# Appuis d'un rocher : son centre, puis deux cercles (au quart et à la moitié de son rayon).
const ROCK_REST_SPOTS := [Vector2(0, 0), Vector2(0.5, 0), Vector2(-0.5, 0), Vector2(0, 0.5), Vector2(0, -0.5), Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(0.7, 0.7), Vector2(-0.7, 0.7), Vector2(0.7, -0.7), Vector2(-0.7, -0.7)]

# De combien un rocher de la graine descend (m) : rigide, il repose sur l'appui resté le plus haut ; il ne descend que
# si on a creusé sous tout son appui (un trou plus petit que lui : il fait le pont). 0 tant que rien n'est creusé dessous.
func _rock_drop(x: float, z: float, size: int) -> float:
	var reach: float = Rocks.SIZES[clampi(size, 1, Rocks.SIZES.size()) - 1] * 0.25
	var least := INF
	for spot: Vector2 in ROCK_REST_SPOTS:
		var sx := x + spot.x * reach
		var sz := z + spot.y * reach
		var sink: float = terrain.height_at(sx, sz) - terrain.floor_at(sx, sz)
		if sink < 0.02:
			return 0.0
		least = minf(least, sink)
	return least

const SETTLE_WAIT_FRAMES := 2
const SETTLE_BUDGET_USEC := 1500

# Le terrain vient de changer en ces points : cailloux replacés (calcul), rochers descendus, objets à reposer.
func _objects_follow(points: Array) -> void:
	if points.is_empty():
		return
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	var columns := {}
	for point: Vector3i in points:
		var x := point.x * SmoothTerrain.STEP
		var z := point.z * SmoothTerrain.STEP
		low = Vector2(minf(low.x, x), minf(low.y, z))
		high = Vector2(maxf(high.x, x), maxf(high.y, z))
		for dx in [-1.0, 1.0]:
			for dz in [-1.0, 1.0]:
				columns[Vector2i(floori((x + dx) / SmoothTerrain.ZONE_SIZE), floori((z + dz) / SmoothTerrain.ZONE_SIZE))] = true
	for column: Vector2i in columns:
		if not pebble_bodies.get(column, []).is_empty():
			var near := column_pebbles.has(column)
			_show_column_pebbles(column)
			if near:
				_build_pebble_bodies(column)
		object_settle[column] = Engine.get_physics_frames()
	# Rochers dont l'appui touche la zone changée.
	if is_inside_tree():
		var area := Rect2(low, high - low).grow(3.5)
		for rock in get_tree().get_nodes_in_group("rocks"):
			if is_instance_valid(rock) and not rock.is_queued_for_deletion() and area.has_point(Vector2(rock.global_position.x, rock.global_position.z)):
				_rock_follows(rock)

func _rock_follows(rock: Node3D) -> void:
	var size := int(rock.get_meta("rock", Vector2i(1, 1)).x)
	var old := float(rock.get_meta("drop", 0.0))
	var drop := _rock_drop(rock.global_position.x, rock.global_position.z, size)
	# Jamais remonté pendant la partie.
	if drop < old + 0.02:
		return
	rock.set_meta("drop", drop)
	_shift_rock_supports(rock, drop - old)
	# Sa place d'arrivée (une chute déjà en cours est reprise de là où elle allait).
	var target: float = float(rock.get_meta("fall_to", rock.global_position.y)) - (drop - old)
	var running: Variant = rock.get_meta("fall") if rock.has_meta("fall") else null
	if running is Tween and running.is_valid():
		running.kill()
	rock.set_meta("fall_to", target)
	var fall := create_tween()
	fall.tween_property(rock, "global_position:y", target, clampf(sqrt(2.0 * (drop - old) / 9.8), 0.08, 0.6)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_callback(func() -> void:
		if is_instance_valid(rock):
			_impact_sound(rock.global_position)
			_settle_on_rock(rock))
	rock.set_meta("fall", fall)

# La matière posée sur un rocher (appuis, 0.0.7.9) descend avec lui : ses appuis baissent d'autant de points de 50 cm,
# et ce qui est au-dessus retombe dessus.
func _shift_rock_supports(rock: Node3D, lower: float) -> void:
	var steps := roundi(lower / SmoothTerrain.STEP)
	if steps <= 0 or terrain.supports.is_empty():
		return
	var size := int(rock.get_meta("rock", Vector2i(1, 1)).x)
	var reach: float = Rocks.SIZES[clampi(size, 1, Rocks.SIZES.size()) - 1] * 0.9 + 0.5
	var center: Vector3 = rock.global_position
	var moved := []
	for point: Vector3i in terrain.supports.keys():
		var at := Vector3(point) * SmoothTerrain.STEP
		if Vector2(at.x - center.x, at.z - center.z).length() <= reach and absf(at.y - center.y) <= reach + 1.0:
			moved.append(point)
	for point: Vector3i in moved:
		terrain.supports.erase(point)
	for point: Vector3i in moved:
		terrain.supports[point + Vector3i.DOWN * steps] = true
		terrain.wake(point + Vector3i.UP)
	if not moved.is_empty():
		objects_dirty = true

# Chaque image (appelé avec la chute du terrain) : les colonnes en attente dont les collisions sont prêtes.
func _settle_objects() -> void:
	if object_settle.is_empty() or _spread_shapes and not _spread.is_empty():
		return
	var frame := Engine.get_physics_frames()
	var started := Time.get_ticks_usec()
	for column: Vector2i in object_settle.keys():
		if frame < int(object_settle[column]) + SETTLE_WAIT_FRAMES:
			continue
		object_settle.erase(column)
		_snap_pebbles(column)
		_rest_items_again(column)
		_rest_trees_again(column)
		# 0.0.9.21 (#327, S7) : SETTLE_BUDGET_USEC par image (au moins une colonne) : avant, toutes les colonnes d'un
		# changement de colonne d'un coup.
		if Time.get_ticks_usec() - started > SETTLE_BUDGET_USEC:
			return

# Cailloux d'une colonne proche : chacun posé sur le sol dessiné (mesuré : 20 cailloux sur 878 étaient à plus de 1 cm
# en l'air, jusqu'à 23 cm, et 10 à moitié enterrés : le sol dessiné n'est pas exactement celui du calcul sur les reliefs
# vifs). Seulement près du joueur (là où il y a des collisions) ; au loin, quelques centimètres ne se voient pas.
func _snap_pebbles(column: Vector2i) -> void:
	if not is_inside_tree() or not column_pebbles.has(column) or not pebble_bodies.has(column):
		return
	var specs: Array = pebble_bodies[column]
	var nodes: Array = column_pebbles[column]
	var shapes: Dictionary = pebble_shapes.get(column, {})
	var changed := false
	for index in range(mini(specs.size(), nodes.size())):
		var spec: Array = specs[index]
		if spec.size() < 10:
			continue
		var at: Vector3 = spec[4]
		var lift := float(spec[9])
		var ground_y := _drawn_ground(at.x, at.z, at.y - lift)
		if is_nan(ground_y) or absf(ground_y + lift - at.y) < 0.004:
			continue
		at.y = ground_y + lift
		spec[4] = at
		if is_instance_valid(nodes[index]):
			nodes[index].position = at
		var placed: PackedFloat32Array = shapes.get(int(spec[7]), PackedFloat32Array())
		var slot := int(spec[8]) * 20 + 7
		if slot < placed.size():
			placed[slot] = at.y
			shapes[int(spec[7])] = placed
		changed = true
	if changed:
		_pebble_block_changed(column)
