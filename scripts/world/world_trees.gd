extends "res://scripts/world/world_rocks.gd"
# Le monde, partie 4 sur 8 (la première, world_base.gd, les présente) :
# arbres et bois : affichage des arbres, bâtons au sol, couper, faire tomber, coucher, morceaux de bois.

# Abattre : clic gauche maintenu sur un arbre debout, CHOP_SECONDS à mains nues (Créatif : CHOP_SECONDS_CREATIVE) ;
# il tombe vers le joueur (plus tard, avec la vie, il faudra se décaler : #229). Arbre tombé : le même geste le coupe en
# deux à l'endroit visé (0.0.7.9, cut_tree) ; le bois nu devient des troncs et des branches au sol, à ramasser avec R.
# 0.0.7.11 : 5 s par tranche de 10 cm (avant : 8 s) ; 0.0.7.13 : 2,5 s (demande de l'utilisateur, tailles justes).
const CHOP_SECONDS := 2.5
# 0.0.7.27 (#217) : Créatif : tout en 0,3 s (avant : 1 s pour le bois).
const CHOP_SECONDS_CREATIVE := 0.3
# 0.1.2.4 (#274) : les temps du panneau de commandes (rules_player.gd, « Bois ») : clé, nom, image.
const WOOD_RULES := {
	"couper": ["bois/couper", "Couper 10 cm de bois", "hache_pierre"], "rejet": ["bois/rejet", "Casser un rejet de noisetier", "branche"],
	"ecorce_pin": ["bois/ecorce_pin", "Écorce de pin", "ecorce_pin"],
}
# 0.1.2.5 (#435) : couper avec un outil : « bois/hache_pierre/couper » ; l'écorce de pin ne vient jamais à la main : la hache garde la clé
# d'avant (« bois/ecorce_pin »), une autre hache et les éclats (« bois/silex/ecorce_pin ») la suivent.
static func chop_tool_key(tool: String) -> String:
	return "bois/%s/couper" % tool

static func bark_key(tool: String) -> String:
	return WOOD_RULES.ecorce_pin[0] if tool == "hache_pierre" else "bois/%s/ecorce_pin" % tool
const TREE_FALL_SECONDS := 1.6
var chop_target: Node3D
var chop_time := 0.0
# 0.0.7.9 : épaisseur du bois visé (m) et temps de coupe (s) ; 0.1.2.5 (#435) : avec l'outil en main (chop_tool, vide à mains nues).
var chop_thickness := 0.0
var chop_seconds := 0.0
var chop_tool := {}
# Le même temps d'origine, sans les réglages du monde : c'est lui qui use la hache (0.1.2.4).
var chop_origin := 0.0
# 0.0.7.11 : 40 cm au plus à mains nues (avant : 30 cm) ; 0.0.7.14 : de nouveau 40 cm (80 cm rendait la future hache inutile).
const MAX_HAND_THICKNESS := 0.40
# 0.0.7.9 : écart entre deux morceaux d'un arbre coupé (la coupe se voit) ; 0.0.7.12 : 40 cm et 20° (12 cm : caché par les feuilles).
const CUT_GAP := 0.40
const CUT_TURN := 0.3490659  # 20°

# 0.1.2.5 (#435) : combien de fois plus vite un outil coupe le bois, sans sa qualité (1 : il n'est pas fait pour ça).
static func wood_tool_speed(id: String) -> float:
	return float(Inventory.TOOL_SPEEDS.get(id, {}).get("bois", 1.0))

# 0.1.2.4 (#274) : un temps de coupe d'origine à mains nues (minimum compris), changé dans la même proportion que « Couper 10 cm de bois ».
# 0.1.2.5 (#435) : avec un outil, celle de son propre temps (il suit la main tant qu'il n'est pas réglé), puis sa qualité.
static func ruled_chop(origin: float, tool := {}) -> float:
	var id: String = tool.get("objet", "")
	var speed := wood_tool_speed(id)
	if Rules.active.is_empty():
		return origin / Inventory.tool_speed(tool, "bois")
	var base := CHOP_SECONDS / speed
	var ruled := Rules.time(WOOD_RULES.couper[0], base) if speed <= 1.0 else Rules.tool_time(chop_tool_key(id), base, WOOD_RULES.couper[0], CHOP_SECONDS)
	origin /= speed
	return maxf(origin * ruled / base, minf(Rules.MIN_SECONDS, origin)) / (Inventory.tool_quality(tool) if speed > 1.0 else 1.0)

func _start_chop(origin: float) -> void:
	chop_origin = origin
	chop_tool = held_tool()
	chop_seconds = ruled_chop(origin, chop_tool)

# Le temps du travail en cours : celui de son début ; un autre outil en main : le sien.
func _chop_needed() -> float:
	if game_mode == Inventory.CREATIVE:
		return CHOP_SECONDS_CREATIVE
	if held_tool() != chop_tool:
		_start_chop(chop_origin)
	return chop_seconds

func step_chop(delta: float, holding: bool) -> bool:
	if not holding or not is_instance_valid(player):
		chop_target = null
		chop_time = 0.0
		chop_aim = {}
		return false
	var hit: Dictionary = player.get_target()
	# 0.0.7.26 (#212) : rejet de noisetier visé : cassé en maintenant.
	if not hit.is_empty() and is_instance_valid(hit.get("collider")) and hit.collider.is_in_group("shoots") and player.camera.global_position.distance_to(hit.position) <= player.break_reach + 0.01:
		return _step_break_shoot(delta, hit.collider)
	# 0.0.9.13 (#346) : « Casser / Arracher » et « Casser / Récupérer des objets » : le bas d'une tige visé avec de l'herbe
	# derrière : on désherbe (step_weed), la tige ne casse pas.
	if player.left_mode in [1, 3] and not aimed_grass(hit).is_empty():
		chop_target = null
		chop_time = 0.0
		return false
	# 0.0.9.8 (#340, signalé par l'utilisateur : viser un rejet cassait le tronc) : un rejet planté tout près du pied est
	# en partie dans le cylindre du tronc ; un rejet sur la ligne de visée, juste derrière ce qu'on touche, passe avant.
	var shoot_body := aimed_shoot(hit)
	if shoot_body != null:
		return _step_break_shoot(delta, shoot_body)
	var tree: Node3D = null
	if not hit.is_empty() and is_instance_valid(hit.get("collider")) and hit.collider.is_in_group("trees") and player.camera.global_position.distance_to(hit.position) <= player.break_reach + 0.01:
		# 0.0.7.9 : la tige de visée d'un morceau coupé renvoie à son arbre.
		tree = hit.collider.get_meta("arbre", hit.collider)
	# 0.0.7.12 : la branche ou la tige visée (tree_parts.gd) ; seuls les arbres coupés avant (coupes par hauteur, mondes
	# de 0.0.7.9 à 0.0.7.11) gardent l'ancienne façon.
	if tree == null or not _legacy_cut(tree):
		return _step_chop_parts(delta, hit)
	if tree == null or tree.has_meta("falling"):
		chop_target = null
		chop_time = 0.0
		return false
	var id := str(tree.get_meta("id", ""))
	var lying := fallen_trees.has(id)
	if tree != chop_target or chop_seconds <= 0.0:
		chop_target = tree
		_leave_series(tree)
		chop_time = 0.0
		# 0.0.7.11 : temps selon l'épaisseur du bois visé : 5 s par tranche de 10 cm (40 cm : 20 s) ; 40 cm au plus à mains nues.
		var model: Node3D = tree.get_node_or_null("Modele")
		var local: Vector3 = (tree.global_transform * (model.transform if model != null else Transform3D.IDENTITY)).affine_inverse() * hit.position
		# 0.0.7.10 : jamais plus bas que 30 cm au-dessus du pied (l'évasement des racines grossirait la mesure).
		local.y = maxf(local.y, 0.3)
		chop_thickness = Trees.wood_thickness(int(tree.get_meta("kind", 0)), int(tree.get_meta("size", 3)), int(tree.get_meta("form", 0)), local) * tree.scale.x
		_start_chop(maxf(CHOP_SECONDS * chop_thickness / 0.1 * big_wood_factor(chop_thickness), 0.5))
	if game_mode == Inventory.SURVIVAL and chop_thickness > max_chop_thickness() + 0.001:
		_notify(_too_thick_message())
		return false
	var seconds := _chop_needed()
	chop_time += delta
	var strikes := _strike_progress(chop_time - delta, chop_time, seconds, true, hit.position)
	show_ring(maxf(strikes[1], RING_START))
	if not strikes[0]:
		return false
	chop_target = null
	chop_time = 0.0
	use_tool("bois", chop_origin / tool_speed("bois"))
	if lying:
		cut_tree(tree, hit.position)
	else:
		fell_tree(tree)
	return true


# --- 0.0.7.26 (#212) : branches mortes au sol et rejets de noisetier (génération 33, smooth_terrain.gd) ---
# Montrés seulement dans les colonnes à STICK_RING zones ou moins du joueur (petits, visibles de près). Branches : objets au
# sol de la graine (ground_items.gd add_seeded), ramassées avec R ; rejets : debout au pied des noisetiers, cassés en
# maintenant le clic (SHOOT_SECONDS, bois vert). Enregistrés : seulement ceux ramassés ou cassés (objets.json).
const STICK_RING := 3
const SHOOT_SECONDS := 2.0
const SHOOT_SECONDS_CREATIVE := 0.3
var stick_columns: Dictionary = {}
var shoot_nodes: Dictionary = {}

func _in_stick_ring(column: Vector2i) -> bool:
	return maxi(absi(column.x - view_center.x), absi(column.y - view_center.y)) <= STICK_RING

# Colonnes autour du joueur : branches et rejets ajoutés aux colonnes construites qui entrent, retirés de celles qui sortent.
# Ajout par la file de fond (stick_queue, _process_detail_queue), une colonne à la fois, la plus proche d'abord.
var stick_queue: Array = []

func _refresh_sticks() -> void:
	# 0.0.9.52 (optimisation) : les colonnes qui sortent toutes ensemble : la liste des objets au sol n'est parcourue et
	# renumérotée qu'une fois par zone traversée (avant : une fois par colonne et une fois par branche retirée).
	var gone := {}
	for column: Vector2i in stick_columns.keys():
		if not built_columns.has(column) or not _in_stick_ring(column):
			gone[column] = true
	_hide_sticks(gone)
	for dx in range(-STICK_RING, STICK_RING + 1):
		for dz in range(-STICK_RING, STICK_RING + 1):
			_queue_sticks(view_center + Vector2i(dx, dz))

func _queue_sticks(column: Vector2i) -> void:
	if built_columns.has(column) and not stick_columns.has(column) and not stick_queue.has(column):
		stick_queue.append(column)

# Une colonne de la file (la plus proche du joueur) ; faux si la file est vide.
func _process_one_stick_column() -> bool:
	while not stick_queue.is_empty():
		var best := 0
		for index in range(1, stick_queue.size()):
			if Vector2(stick_queue[index] - view_center).length_squared() < Vector2(stick_queue[best] - view_center).length_squared():
				best = index
		var column: Vector2i = stick_queue[best]
		stick_queue.remove_at(best)
		if built_columns.has(column) and _in_stick_ring(column):
			var at := Time.get_ticks_usec()
			_show_column_sticks(column)
			if perf_on:
				_perf("batons", at)
			return true
	return false

func _show_column_sticks(column: Vector2i) -> void:
	if stick_columns.has(column) or not is_instance_valid(ground):
		return
	stick_columns[column] = true
	for branch: Dictionary in terrain.dead_branches_in_zone(column):
		if picked_branches.has(branch.id):
			continue
		var item := dead_branch_item(branch)
		var spot := Vector3(float(branch.x), 0.0, float(branch.z))
		# 0.0.8.29 : sur le sol de la graine, ou plus bas si on a creusé dessous (avant : un rayon lancé de la hauteur 0).
		ground.add_seeded(item, Vector3(spot.x, terrain.floor_at(spot.x, spot.z) + GroundItems.lift(item), spot.z), column)
	_build_shoots(column)

func _hide_column_sticks(column: Vector2i) -> void:
	_hide_sticks({column: true})

# Branches et rejets de ces colonnes retirés. 0.0.9.52 (optimisation) : les objets au sol ne sont regardés que si une de
# ces colonnes montrait ses branches (avant : à chaque colonne affichée ou retirée, même loin du joueur).
func _hide_sticks(columns: Dictionary) -> void:
	var shown := {}
	for column: Vector2i in columns:
		if stick_columns.erase(column):
			shown[column] = true
		if is_instance_valid(shoot_nodes.get(column)):
			shoot_nodes[column].queue_free()
		shoot_nodes.erase(column)
	if not shown.is_empty() and is_instance_valid(ground):
		ground.remove_columns_seeds(shown)

# Objet d'une branche morte : bois mort (léger, cassant), tordu ou droit, pourri ou sain ; l'épaisseur au gros bout.
static func dead_branch_item(branch: Dictionary) -> Dictionary:
	var thickness: float = branch.epaisseur
	var length: float = branch.longueur
	var rotten: bool = branch.pourrie
	var radius := thickness / 200.0
	var weight := PI * radius * radius * length * 750000.0 * (0.35 if rotten else 0.55)
	var size := Inventory.WOOD_SIZES.size()
	for index in range(Inventory.WOOD_SIZES.size()):
		if thickness <= Inventory.WOOD_SIZES[index]:
			size = index + 1
			break
	var item := {"objet": "branche", "taille": size, "epaisseur": snappedf(thickness, 0.1), "fin": snappedf(thickness * 0.6, 0.1), "longueur": length, "essence": int(branch.espece), "age": 5 if rotten else 4, "souplesse": 1, "poids": maxf(snappedf(weight, 1.0), 1.0), "forme": 1 + absi(hash(branch.id)) % 7, "rotation": float(branch.rotation), "morte": 1, "graine": str(branch.id)}
	if not branch.droite:
		item.tordue = 1
	if rotten:
		item.pourrie = 1
	return item

# 0.0.9.8 (#340) : rejet sur la ligne de visée, à portée, au plus SHOOT_BEHIND m derrière le premier obstacle touché
# (tronc ou branche d'un arbre, pas un rocher ni le sol) ; null sinon. Rayon sur la couche 2 seulement (rejets, objets).
const SHOOT_BEHIND := 0.6

func aimed_shoot(hit: Dictionary) -> Node3D:
	if hit.is_empty() or not is_instance_valid(player) or player.camera == null or not is_instance_valid(hit.get("collider")) or not hit.collider.is_in_group("trees"):
		return null
	var from: Vector3 = player.camera.global_position
	var first := from.distance_to(hit.position)
	var reach := minf(player.break_reach, first + SHOOT_BEHIND)
	var query := PhysicsRayQueryParameters3D.create(from, from - player.camera.global_transform.basis.z * reach, 2)
	var excluded: Array[RID] = [player.get_rid()]
	for attempt in range(4):
		query.exclude = excluded
		var found := get_world_3d().direct_space_state.intersect_ray(query)
		if found.is_empty() or not is_instance_valid(found.get("collider")):
			return null
		if found.collider.is_in_group("shoots"):
			return found.collider
		excluded.append(found.rid)
	return null

# Rejet visé, à portée : touché en premier, ou juste derrière le tronc (aimed_shoot) ; null sinon.
func shoot_in_aim(hit: Dictionary) -> Node3D:
	if hit.is_empty() or not is_instance_valid(hit.get("collider")) or not is_instance_valid(player):
		return null
	if hit.collider.is_in_group("shoots"):
		return hit.collider if player.camera.global_position.distance_to(hit.position) <= player.break_reach + 0.01 else null
	return aimed_shoot(hit)

# Rejets debout d'une colonne : un dessin pour tous (écorce de noisetier) et une petite collision chacun pour les viser
# (couche 2 : le joueur passe au travers).
func _build_shoots(column: Vector2i) -> void:
	if is_instance_valid(shoot_nodes.get(column)):
		shoot_nodes[column].free()
	shoot_nodes.erase(column)
	var shoots := terrain.hazel_shoots_in_zone(column).filter(func(shoot: Dictionary): return not broken_shoots.has(shoot.id))
	if shoots.is_empty():
		return
	var holder := Node3D.new()
	holder.name = "Rejets"
	var series := MultiMesh.new()
	series.transform_format = MultiMesh.TRANSFORM_3D
	series.mesh = _shoot_mesh()
	series.instance_count = shoots.size()
	for index in range(shoots.size()):
		var shoot: Dictionary = shoots[index]
		var foot := Vector3(float(shoot.x), terrain.height_at(float(shoot.x), float(shoot.z)) - 0.05, float(shoot.z))
		var lean := Basis(Vector3.UP.cross(Vector3.FORWARD.rotated(Vector3.UP, float(shoot.direction))).normalized(), float(shoot.penche)) if float(shoot.penche) > 0.0 else Basis.IDENTITY
		var shape_basis := lean * Basis.from_scale(Vector3(float(shoot.epaisseur) / 100.0, float(shoot.longueur), float(shoot.epaisseur) / 100.0))
		series.set_instance_transform(index, Transform3D(shape_basis, foot))
		var body := StaticBody3D.new()
		body.name = "Rejet"
		body.add_to_group("shoots")
		body.collision_layer = 2
		body.collision_mask = 0
		body.set_meta("shoot", shoot)
		body.set_meta("column", column)
		var collision := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.12, float(shoot.longueur), 0.12)
		collision.shape = box
		collision.position = Vector3(0.0, float(shoot.longueur) * 0.5, 0.0)
		body.add_child(collision)
		body.transform = Transform3D(lean, foot)
		holder.add_child(body)
	var drawn := MultiMeshInstance3D.new()
	drawn.multimesh = series
	drawn.material_override = Trees.material(Trees.HAZEL, "bark")
	drawn.visibility_range_end = Trees.detail_end
	holder.add_child(drawn)
	_rocks_parent().add_child(holder)
	shoot_nodes[column] = holder

# Tige de 1 m de haut et 1 cm de diamètre (agrandie pour chaque rejet), un peu plus fine en haut.
static var _shoot_shape: CylinderMesh

static func _shoot_mesh() -> CylinderMesh:
	if _shoot_shape == null:
		_shoot_shape = CylinderMesh.new()
		_shoot_shape.top_radius = 0.35
		_shoot_shape.bottom_radius = 0.5
		_shoot_shape.height = 1.0
		_shoot_shape.radial_segments = 6
		_shoot_shape.rings = 1
		_shoot_shape.cap_top = true
		_shoot_shape.cap_bottom = false
	return _shoot_shape

# Rejet visé, clic maintenu : cassé au bout de SHOOT_SECONDS (bois vert) ; il tombe au sol, à ramasser avec R.
func _step_break_shoot(delta: float, body: Node3D) -> bool:
	if body != chop_target:
		chop_target = body
		chop_time = 0.0
	var seconds := SHOOT_SECONDS_CREATIVE if game_mode == Inventory.CREATIVE else Rules.time(WOOD_RULES.rejet[0], SHOOT_SECONDS)
	chop_time += delta
	var strikes := _strike_progress(chop_time - delta, chop_time, seconds, true, body.global_position + Vector3(0.0, 0.3, 0.0))
	show_ring(maxf(strikes[1], RING_START))
	if not strikes[0]:
		return false
	chop_target = null
	chop_time = 0.0
	var shoot: Dictionary = body.get_meta("shoot")
	var column: Vector2i = body.get_meta("column")
	broken_shoots[str(shoot.id)] = true
	objects_dirty = true
	var item := shoot_item(shoot)
	var top: Vector3 = body.global_transform * Vector3(0.0, float(shoot.longueur) * 0.7, 0.0)
	ground.drop(item, top, body.global_position + Vector3(0.0, 0.0, 0.0), _rest_height, 0.15)
	_build_shoots(column)
	_impact_sound(top)
	show_choice("Rejet de noisetier au sol : à ramasser avec R")
	return true

# Objet d'un rejet cassé : bois vert de noisetier, droit et sain (le meilleur manche).
static func shoot_item(shoot: Dictionary) -> Dictionary:
	var thickness: float = shoot.epaisseur
	var length: float = shoot.longueur
	var radius := thickness / 200.0
	var size := Inventory.WOOD_SIZES.size()
	for index in range(Inventory.WOOD_SIZES.size()):
		if thickness <= Inventory.WOOD_SIZES[index]:
			size = index + 1
			break
	return {"objet": "branche", "taille": size, "epaisseur": snappedf(thickness, 0.1), "fin": snappedf(thickness * 0.55, 0.1), "longueur": length, "essence": Trees.HAZEL, "age": 2, "souplesse": 4, "poids": maxf(snappedf(PI * radius * radius * length * 750000.0 * 0.9, 1.0), 1.0), "forme": 1 + absi(hash(shoot.id)) % 7, "rejet": 1}
const MeshArrays = preload("res://scripts/terrain/mesh_arrays.gd")
const ROOT_CUT_HEIGHT := 0.5
const MIN_CUT_GAP := 0.05
var chop_aim: Dictionary = {}

func _legacy_cut(tree: Node3D) -> bool:
	return fallen_trees.get(str(tree.get_meta("id", "")), {}).has("cuts")

func _model_of(tree: Node3D) -> Transform3D:
	var model: Node3D = tree.get_node_or_null("Modele")
	return tree.global_transform * (model.transform if model != null else Transform3D.IDENTITY)

func _cuts_of(tree: Node3D) -> Array:
	return tree_cuts.get(str(tree.get_meta("id", "")), {}).get("coupes", [])

func _tree_is_lying(tree: Node3D) -> bool:
	return int(tree.get_meta("part", 0)) != 0 or fallen_trees.has(str(tree.get_meta("id", "")))

func _part_hidden_fruits(tree: Node3D) -> Array:
	var cuts := _cuts_of(tree)
	if cuts.is_empty():
		return []
	return TreeParts.hidden_fruits(int(tree.get_meta("kind", 0)), int(tree.get_meta("size", 3)), int(tree.get_meta("form", 0)), cuts, int(tree.get_meta("part", 0)))

# Branche ou tige visée : le rayon de visée contre les pièces des arbres proches, sans rien de solide devant.
func aimed_wood(hit: Dictionary) -> Dictionary:
	if not is_instance_valid(player):
		return {}
	var origin: Vector3 = player.camera.global_position
	var direction: Vector3 = -player.camera.global_transform.basis.z
	var reach: float = player.break_reach
	if not hit.is_empty() and is_instance_valid(hit.get("collider")) and not hit.collider.is_in_group("trees"):
		reach = minf(reach, origin.distance_to(hit.position) + 0.05)
	var best := {}
	var here := _player_column()
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for tree in column_objects.get(here + Vector2i(dx, dz), []):
				if not is_instance_valid(tree) or not tree.is_in_group("trees") or not tree.has_meta("kind") or tree.has_meta("falling") or _legacy_cut(tree):
					continue
				if tree.global_position.distance_to(origin) > reach + 30.0:
					continue
				var to_model := _model_of(tree).affine_inverse()
				var scale: float = tree.scale.x
				var from: Vector3 = to_model * origin
				var toward: Vector3 = (to_model.basis * direction).normalized()
				var detail: MeshInstance3D = tree.get_node_or_null("Modele/Detail")
				# 0.0.7.21 : arbre dessiné en série (sans modèle à lui) : la boîte de son modèle.
				var shown: Mesh = detail.mesh if detail != null else (Trees.mesh(int(tree.get_meta("kind", 0)), int(tree.get_meta("size", 3)), false, int(tree.get_meta("form", 0))) if tree.has_meta("series") else null)
				# 0.1.2.6 : seulement jusqu'à la portée (avant : tout arbre de la direction du regard était fouillé, même loin).
				if shown != null and shown.get_aabb().grow(0.3).intersects_segment(from, from + toward * reach / scale) == null:
					continue
				var kind := int(tree.get_meta("kind", 0))
				var size := int(tree.get_meta("size", 3))
				var form := int(tree.get_meta("form", 0))
				var found := TreeParts.ray(kind, size, form, _cuts_of(tree), int(tree.get_meta("part", 0)), from, toward, reach / scale)
				if found.is_empty():
					continue
				var distance: float = found.distance * scale
				if best.is_empty() or distance < best.distance:
					best = {"tree": tree, "piece": found.piece, "t": found.t, "distance": distance, "point": _model_of(tree) * (found.point as Vector3)}
	# Touffe visée entre ses tiges (collision du pied) : la tige la plus proche du point touché.
	if not hit.is_empty() and is_instance_valid(hit.get("collider")) and hit.collider.is_in_group("trees") and origin.distance_to(hit.position) <= reach + 0.01:
		var tree: Node3D = hit.collider.get_meta("arbre", hit.collider)
		if best.is_empty() or best.distance > origin.distance_to(hit.position) + 0.3:
			if tree.has_meta("kind") and not tree.has_meta("falling") and not _legacy_cut(tree):
				var local: Vector3 = _model_of(tree).affine_inverse() * (hit.position as Vector3)
				var found := TreeParts.nearest_in_part(int(tree.get_meta("kind", 0)), int(tree.get_meta("size", 3)), int(tree.get_meta("form", 0)), _cuts_of(tree), int(tree.get_meta("part", 0)), local, 0.35)
				if not found.is_empty():
					var piece: Dictionary = TreeParts.skeleton(int(tree.get_meta("kind", 0)), int(tree.get_meta("size", 3)), int(tree.get_meta("form", 0))).pieces[found.piece]
					best = {"tree": tree, "piece": found.piece, "t": found.t, "distance": origin.distance_to(hit.position), "point": _model_of(tree) * (piece.start + piece.direction * found.t)}
	return best

# Épaisseur visée (m) : tronc ou tige droite : la vraie tranche (Trees.wood_thickness, hors racines) ; branche : son profil.
func _aim_thickness(aim: Dictionary) -> float:
	var tree: Node3D = aim.tree
	var kind := int(tree.get_meta("kind", 0))
	var size := int(tree.get_meta("size", 3))
	var form := int(tree.get_meta("form", 0))
	var piece: Dictionary = TreeParts.skeleton(kind, size, form).pieces[aim.piece]
	# 0.0.8.22 : toujours la tranche de la pièce visée elle-même (avant, tige ou tronc droit : une tranche horizontale de
	# tout l'arbre, qui pouvait prendre une tige voisine) ; pied : au-dessus de l'évasement des racines.
	var t: float = aim.t
	if piece.root and absf(piece.direction.y) > 0.01 and (piece.start + piece.direction * t).y < ROOT_FLARE:
		t = clampf((ROOT_FLARE - piece.start.y) / piece.direction.y, t, piece.length)
	return TreeParts.true_thickness(piece, t) * tree.scale.x

func _step_chop_parts(delta: float, hit: Dictionary) -> bool:
	var aim := aimed_wood(hit)
	# 0.0.7.14 : bois au sol visé (tronc, branche, bâton, rameau) : le recasser là où on vise.
	var lying := _ground_wood(hit)
	if lying >= 0 and (aim.is_empty() or aim.distance > player.camera.global_position.distance_to(hit.position)):
		return _step_chop_ground(delta, lying, hit.position)
	if aim.is_empty():
		chop_target = null
		chop_time = 0.0
		chop_aim = {}
		return false
	if chop_aim.get("tree") != aim.tree or chop_aim.get("piece") != aim.piece or chop_seconds <= 0.0:
		chop_aim = aim
		chop_target = aim.tree
		chop_time = 0.0
		chop_thickness = _aim_thickness(aim)
		_start_chop(maxf(CHOP_SECONDS * chop_thickness / 0.1 * big_wood_factor(chop_thickness), 0.5))
	if game_mode == Inventory.SURVIVAL and chop_thickness > max_chop_thickness() + 0.001:
		_notify(_too_thick_message())
		return false
	# 0.0.9.58 : coupe impossible là : dit tout de suite, sans coup donné (avant : la hache s'usait pour rien).
	if _cut_refused(aim.tree, aim.piece, aim.t):
		_notify("Trop près d'une coupe ou du bout pour couper là.")
		chop_time = 0.0
		return false
	var seconds := _chop_needed()
	chop_time += delta
	var strikes := _strike_progress(chop_time - delta, chop_time, seconds, true, aim.point)
	show_ring(maxf(strikes[1], RING_START))
	if not strikes[0]:
		return false
	chop_target = null
	chop_time = 0.0
	chop_aim = {}
	use_tool("bois", chop_origin / tool_speed("bois"))
	hand_pain(chop_thickness)
	cut_wood(aim.tree, aim.piece, aim.t, aim.point)
	return true

# 0.0.9.30 (#390, choix de l'utilisateur : « si on essaie de casser un gros morceau de bois à la main, ça fait mal ») : en
# Survie, sans hache, casser un bois d'au moins HAND_PAIN_FROM fait un peu mal aux mains : 1 point, jusqu'à HAND_PAIN_MAX au
# plus gros cassable à mains nues (MAX_HAND_THICKNESS), sans recul ; en plus des dégâts d'une chute de bois. Rend les points perdus.
const HAND_PAIN_FROM := 0.15
const HAND_PAIN_MAX := 3

func hand_pain(thickness: float) -> int:
	if not survival() or tool_speed("bois") > 1.0 or thickness < HAND_PAIN_FROM:
		return 0
	var share := clampf((thickness - HAND_PAIN_FROM) / (MAX_HAND_THICKNESS - HAND_PAIN_FROM), 0.0, 1.0)
	# 0.1.2.4 : « Le plus gros bois » du panneau de commandes ; à 0, plus rien.
	var most := Rules.points("points/mains", HAND_PAIN_MAX)
	var lost := hurt(1 + roundi(share * float(most - 1)) if most > 0 else 0, "mains")
	if lost > 0 and not death_open:
		_notify("Gros bois à mains nues : vos mains ont un peu mal (−%d)." % lost)
	return lost

# --- 0.0.7.14 (demande de l'utilisateur) : recasser le bois au sol en deux, là où on vise ---
# Bois au sol visé (numéro de l'objet au sol), à portée, ou -1.
func _ground_wood(hit: Dictionary) -> int:
	if hit.is_empty() or not is_instance_valid(hit.get("collider")) or not hit.collider.is_in_group("ground_items") or not is_instance_valid(player):
		return -1
	if player.camera.global_position.distance_to(hit.position) > player.break_reach + 0.01:
		return -1
	var index: int = ground.index_of(hit.collider)
	if index < 0 or Inventory.ITEMS.get(ground.entries[index].item.get("objet", ""), {}).get("forme", "") != "bois":
		return -1
	# 0.0.8.83 : une arme posée ne se recoupe pas.
	if Inventory.is_weapon(str(ground.entries[index].item.get("objet", ""))):
		return -1
	return index

# Axe d'un bois au sol (du gros bout vers le petit bout) et part s (0 au gros bout, 1 au petit) du point visé.
func _wood_axis(entry: Dictionary) -> Vector3:
	var turn := float(entry.item.get("rotation", 0.0))
	return Vector3(sin(turn), 0.0, cos(turn))

func _wood_share(entry: Dictionary, point: Vector3) -> float:
	var length := float(entry.item.get("longueur", 1.0))
	return clampf((point - (entry.position as Vector3)).dot(_wood_axis(entry)) / maxf(length, 0.01) + 0.5, 0.0, 1.0)

func _step_chop_ground(delta: float, index: int, point: Vector3) -> bool:
	var entry: Dictionary = ground.entries[index]
	var item: Dictionary = entry.item
	var share := _wood_share(entry, point)
	var thick := float(item.get("epaisseur", 3.0))
	var thickness := lerpf(thick, float(item.get("fin", thick)), share) / 100.0
	if chop_aim.get("sol") != ground.bodies[index] or chop_seconds <= 0.0:
		chop_aim = {"sol": ground.bodies[index]}
		chop_target = null
		chop_time = 0.0
		chop_thickness = thickness
		_start_chop(ground_wood_seconds(item, thickness) * big_wood_factor(thickness))
	if game_mode == Inventory.SURVIVAL and chop_thickness > max_chop_thickness() + 0.001:
		_notify(_too_thick_message())
		return false
	# 0.0.9.58 : comme sur un arbre : trop près du bout, aucun coup n'est donné et la hache ne s'use pas.
	if _split_refused(item, share):
		_notify("Trop près du bout pour être coupé là.")
		chop_time = 0.0
		return false
	var seconds := _chop_needed()
	chop_time += delta
	var strikes := _strike_progress(chop_time - delta, chop_time, seconds, true, point)
	show_ring(maxf(strikes[1], RING_START))
	if not strikes[0]:
		return false
	chop_time = 0.0
	chop_aim = {}
	use_tool("bois", chop_origin / tool_speed("bois"))
	hand_pain(chop_thickness)
	return split_wood(index, point)

# 0.0.7.26 (#212) : durée pour recasser un bois au sol (Survie) : comme une branche (CHOP_SECONDS par 10 cm d'épaisseur),
# bois mort 0,4 fois, pourri 0,3 fois (cassants), rejet vert 1,5 fois (plie avant de casser). Temps d'origine (ruled_chop le règle).
static func ground_wood_seconds(item: Dictionary, thickness: float) -> float:
	var factor := 1.0
	if int(item.get("pourrie", 0)) == 1:
		factor = 0.3
	elif int(item.get("morte", 0)) == 1:
		factor = 0.4
	elif int(item.get("rejet", 0)) == 1:
		factor = 1.5
	return maxf(CHOP_SECONDS * thickness / 0.1 * factor, 0.2)

# 0.0.7.26 (#212) : bois au sol visé : les deux longueurs qu'il donnerait, cassé là, et le temps (ou trop épais).
func ground_wood_hint(hit: Dictionary) -> String:
	if not is_instance_valid(ground):
		return ""
	var index := _ground_wood(hit)
	if index < 0:
		return ""
	var entry: Dictionary = ground.entries[index]
	var item: Dictionary = entry.item
	var length := float(item.get("longueur", 1.0))
	var share := _wood_share(entry, hit.position)
	var thick := float(item.get("epaisseur", 3.0))
	var thickness := lerpf(thick, float(item.get("fin", thick)), share) / 100.0
	if share * length < MIN_WOOD_PIECE or (1.0 - share) * length < MIN_WOOD_PIECE:
		return "%s : trop près du bout pour casser là" % Inventory.item_name(item)
	# 0.0.8.46 : avec une hache, l'indication suit la hache (avant : toujours « trop épais à mains nues » au-delà de 40 cm, durée sans la hache).
	if game_mode == Inventory.SURVIVAL and thickness > max_chop_thickness() + 0.001:
		return "%s : trop épais (%d cm, %d cm au plus)" % [Inventory.item_name(item), roundi(thickness * 100.0), roundi(max_chop_thickness() * 100.0)]
	var seconds := CHOP_SECONDS_CREATIVE if game_mode == Inventory.CREATIVE else ruled_chop(ground_wood_seconds(item, thickness) * big_wood_factor(thickness), held_tool())
	return "Casser ici : %d cm et %d cm (%s s)" % [roundi(share * length * 100.0), roundi((1.0 - share) * length * 100.0), String.num(maxf(snappedf(seconds, 0.1), 0.1)).replace(".", ",")]

# Coupe un bois au sol en deux au point visé : chaque moitié garde sa vraie longueur, ses épaisseurs (gros bout, petit
# bout), son essence, son âge, sa souplesse ; poids selon son volume. Un rameau garde ses feuilles sur la moitié fine.
const MIN_WOOD_PIECE := 0.05

static func _split_refused(item: Dictionary, share: float) -> bool:
	var length := float(item.get("longueur", 1.0))
	return share * length < MIN_WOOD_PIECE or (1.0 - share) * length < MIN_WOOD_PIECE

func split_wood(index: int, point: Vector3) -> bool:
	var entry: Dictionary = ground.entries[index]
	var item: Dictionary = entry.item
	var length := float(item.get("longueur", 1.0))
	var share := _wood_share(entry, point)
	if _split_refused(item, share):
		_notify("Trop près du bout pour être coupé là.")
		return false
	var thick := float(item.get("epaisseur", 3.0))
	var thin := float(item.get("fin", thick))
	var middle := lerpf(thick, thin, share)
	var volume := func(a: float, b: float, l: float) -> float: return l * (a * a + a * b + b * b)
	var whole: float = volume.call(thick, thin, length)
	var axis := _wood_axis(entry)
	var big_end: Vector3 = (entry.position as Vector3) - axis * length * 0.5
	var halves := []
	for side in range(2):
		var piece := item.duplicate(true)
		var from := 0.0 if side == 0 else share
		var to := share if side == 0 else 1.0
		piece.longueur = snappedf((to - from) * length, 0.01)
		piece.epaisseur = snappedf(lerpf(thick, thin, from), 0.1)
		piece.fin = snappedf(lerpf(thick, thin, to), 0.1)
		piece.poids = maxf(snappedf(float(item.get("poids", 1.0)) * volume.call(piece.epaisseur, piece.fin, piece.longueur) / maxf(whole, 0.000001), 1.0), 1.0)
		piece.taille = Inventory.WOOD_SIZES.size()
		for size in range(Inventory.WOOD_SIZES.size()):
			if (piece.epaisseur + piece.fin) * 0.5 <= Inventory.WOOD_SIZES[size]:
				piece.taille = size + 1
				break
		# Rameau : les feuilles restent sur la moitié fine ; l'autre moitié devient un tronc ou une branche.
		if item.objet != "rameau" or side == 0:
			piece.objet = "tronc" if piece.epaisseur >= 4.0 else "branche"
		var spot: Vector3 = big_end + axis * ((from + to) * 0.5 * length + (side * 2 - 1) * 0.02)
		halves.append([piece, spot])
	ground.remove(index)
	for half in halves:
		ground.drop(half[0], half[1], half[1], _ground_at, 0.0)
	_impact_sound(point)
	show_choice("Coupé en deux : %s et %s" % [Inventory.item_name(halves[0][0]), Inventory.item_name(halves[1][0])])
	return true

# 0.0.7.15 (monde T56 : une coupe enregistrée deux fois, morceau vide) : pas deux coupes à moins de MIN_CUT_GAP sur la même
# pièce, ni tout au bout d'une pièce (rien à détacher).
static func _too_close(cuts: Array, piece: Dictionary, number: int, t: float) -> bool:
	return t > float(piece.length) - MIN_CUT_GAP or cuts.any(func(other): return int(other[0]) == number and absf(float(other[1]) - t) < MIN_CUT_GAP)

# 0.0.9.58 : ce que cut_wood refuserait (rien ne serait coupé), su avant le premier coup.
func _cut_refused(tree: Node3D, number: int, t: float) -> bool:
	var pieces: Array = TreeParts.skeleton(int(tree.get_meta("kind", 0)), int(tree.get_meta("size", 3)), int(tree.get_meta("form", 0))).pieces
	var piece: Dictionary = pieces[number]
	if piece.root and not _tree_is_lying(tree):
		var stems := pieces.filter(func(other): return other.root and other.tip.y > 0.5)
		if stems.size() <= 1 and (piece.tip.y <= 0.5 or (piece.start + piece.direction * t).y < ROOT_CUT_HEIGHT):
			return false
		if piece.tip.y <= 0.5:
			return true
		t = maxf(t, 0.03)
	return _too_close(tree_cuts.get(str(tree.get_meta("id", "")), {}).get("coupes", []), piece, number, t)

func cut_wood(tree: Node3D, number: int, t: float, point: Vector3) -> void:
	var id := str(tree.get_meta("id", ""))
	var kind := int(tree.get_meta("kind", 0))
	var size := int(tree.get_meta("size", 3))
	var form := int(tree.get_meta("form", 0))
	var pieces: Array = TreeParts.skeleton(kind, size, form).pieces
	var piece: Dictionary = pieces[number]
	var part := int(tree.get_meta("part", 0))
	var lying := _tree_is_lying(tree)
	if piece.root and not lying:
		var stems := pieces.filter(func(other): return other.root and other.tip.y > 0.5)
		var height: float = (piece.start + piece.direction * t).y
		# Racines, ou tronc unique visé près du pied : tout l'arbre tombe depuis la racine.
		if stems.size() <= 1 and (piece.tip.y <= 0.5 or height < ROOT_CUT_HEIGHT):
			fell_tree(tree)
			return
		if piece.tip.y <= 0.5:
			return
		t = maxf(t, 0.03)
	var entry: Dictionary = tree_cuts.get(id, {"coupes": [], "morceaux": {}, "v": 2})
	var cuts: Array = entry.coupes
	if _too_close(cuts, piece, number, t):
		_notify("Trop près d'une coupe ou du bout pour couper là.")
		return
	cuts.append([number, snappedf(t, 0.001)])
	entry.coupes = cuts
	tree_cuts[id] = entry
	objects_dirty = true
	var cut := cuts.size()
	# 0.0.8.23 : un bout coupé d'un morceau dont les feuilles sont tombées n'en a pas non plus.
	if lying and _stripped(tree):
		_mark_stripped(id, cut)
	# Chantier d'optimisation (après 0.0.8.89) : chronomètres de la coupe (« coupe_… », seulement pendant une mesure).
	var part_at := Time.get_ticks_usec() if perf_on else 0
	_show_part(tree, not lying)
	if perf_on:
		part_at = _perf_next("coupe_reste", part_at)
	if not piece.root and (not lying or _felled_trunk(tree)):
		# 0.0.8.22 (demandes de l'utilisateur) : la branche coupée tombe telle qu'elle est (ses branches, ses feuilles) et
		# reste couchée ainsi (_drop_branch) ; sur un arbre abattu aussi (l'utilisateur : « tombe entière » ; avant, elle
		# devenait tout de suite des bâtons à plat, ses feuilles disparues).
		_drop_branch(tree, cut, number, t)
		show_choice("Branche coupée : au sol, R fait tomber ses feuilles, puis son bois")
	elif not lying:
		_fall_part(tree, cut, number, t)
	elif _cut_to_wood_timed(tree, cut, number):
		# 0.0.8.22 (gels en recoupant) : le bout coupé devient son bois tout de suite, à sa place (sans construire d'abord
		# son morceau 3D, aussitôt défait).
		_part_to_wood(tree, cut, -1, false)
		show_choice(("Coupé en deux" if piece.root else "Branche coupée") + " : bois au sol, à ramasser avec R")
	else:
		# Le bout coupé, feuillu, se sépare et se pose dans le prolongement (tige, tronc, grosse branche).
		var made_at := Time.get_ticks_usec() if perf_on else 0
		var made := _part_node(tree, cut)
		if perf_on:
			_perf("coupe_bout_modele", made_at)
		_place_split(tree, made, number, t)
		show_choice("Coupé en deux")
	if perf_on:
		part_at = _perf_next("coupe_morceau", part_at)
	# 0.0.7.15 : le morceau couché qui reste se repose (il a pu perdre les branches qui le portaient).
	if lying:
		_rest_rigid(tree, true)
		_bend_into_ground(tree, _lying_direction(tree))
		_save_part(tree)
	if lying and _bare_to_wood(tree):
		show_choice("Coupé : bois au sol, à ramasser avec R")
	_all_wood(id)
	_impact_sound(point)
	if perf_on:
		_perf("coupe_fin", part_at)

func _lying_direction(tree: Node3D) -> Vector3:
	var along := tree.global_basis.y
	along.y = 0.0
	return along.normalized() if along.length() > 0.01 else Vector3.FORWARD

# Le morceau d'un nœud d'arbre : son modèle, ses faces coupées, ses fruits, sa collision (arbre debout : souche).
const SMALL_PART := 6.0
const SMALL_PART_RANGE := 70.0

# Ombre du modèle détaillé d'un morceau (Trees.own_shadow), sauf (0.0.8.22, perf : les branches couchées doublaient les
# dessins) un petit morceau couché (moins de SMALL_PART m de large) : pas d'ombre (posé au sol, elle se voit à peine),
# dessiné jusqu'à SMALL_PART_RANGE m.
func _part_shadow(tree: Node3D, standing: bool) -> void:
	var model: Node3D = tree.get_node_or_null("Modele")
	if model == null:
		return
	Trees.own_shadow(model)
	var detail: MeshInstance3D = model.get_node_or_null("Detail")
	if standing or detail == null or detail.mesh == null or int(tree.get_meta("part", 0)) == 0:
		return
	if detail.mesh.get_aabb().size.length() * tree.scale.x < SMALL_PART:
		detail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		detail.visibility_range_end = SMALL_PART_RANGE
func _show_part(tree: Node3D, standing: bool) -> void:
	_leave_series(tree)
	var cuts := _cuts_of(tree)
	var model: Node3D = tree.get_node_or_null("Modele")
	# 0.0.8.23 : un arbre abattu jamais coupé, mais dont les feuilles sont tombées : son modèle sans feuilles.
	var bare := _stripped(tree)
	if model == null or (cuts.is_empty() and not bare):
		return
	var kind := int(tree.get_meta("kind", 0))
	var size := int(tree.get_meta("size", 3))
	var form := int(tree.get_meta("form", 0))
	var part := int(tree.get_meta("part", 0))
	var detail: MeshInstance3D = model.get_node_or_null("Detail")
	if detail != null:
		detail.mesh = TreeParts.part_mesh(kind, size, form, cuts, part, not bare)
		# Le modèle simplifié de loin montrerait l'arbre entier : le morceau détaillé est gardé plus loin.
		detail.visibility_range_end = Trees.FAR_END
		_part_shadow(tree, standing)
	for name in ["Loin", "Liane"]:
		var other: Node3D = model.get_node_or_null(name)
		if other != null and (name == "Loin" or cuts.any(func(cut): return TreeParts.skeleton(kind, size, form).pieces[int(cut[0])].root)):
			other.visible = false
	for old in model.get_children():
		if old.name.begins_with("Coupe"):
			model.remove_child(old)
			old.queue_free()
	var faces := MeshInstance3D.new()
	faces.name = "Coupe"
	faces.mesh = TreeParts.cut_faces(kind, size, form, cuts, part)
	faces.visibility_range_end = Trees.FAR_END
	# 0.0.8.22 (perf) : les faces coupées (petits disques) ne portent pas d'ombre.
	faces.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(faces)
	var hidden: Array = picked_fruits.get(str(tree.get_meta("id", "")), []) + TreeParts.hidden_fruits(kind, size, form, cuts, part)
	tree.set_meta("fruit_hidden", hidden)
	Trees.apply_picked(tree, hidden)
	_part_collision(tree, standing)

func _part_collision(tree: Node3D, standing: bool) -> void:
	_leave_series(tree)
	var model: Node3D = tree.get_node_or_null("Modele")
	if model == null:
		return
	for child in tree.get_children():
		if child is CollisionShape3D or child.name == "Visee":
			tree.remove_child(child)
			child.free()
	var kind := int(tree.get_meta("kind", 0))
	var size := int(tree.get_meta("size", 3))
	var form := int(tree.get_meta("form", 0))
	var main := TreeParts.main_span(kind, size, form, _cuts_of(tree) if not _cuts_of(tree).is_empty() else [], int(tree.get_meta("part", 0)))
	if main.is_empty():
		return
	var piece: Dictionary = TreeParts.skeleton(kind, size, form).pieces[main[0]]
	var a: Vector3 = piece.start + piece.direction * float(main[1])
	var b: Vector3 = piece.start + piece.direction * float(main[2])
	var collision := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	if standing and piece.root:
		# Debout : le tronc comme avant (Trees.tree_body), jusqu'à la coupe.
		var foot := Trees.trunk(kind, size)
		shape.radius = foot.x
		shape.height = maxf(minf(foot.y, b.y), 0.05)
		collision.transform = model.transform * Transform3D(Basis.IDENTITY, Vector3(0.0, shape.height * 0.5, 0.0))
	else:
		shape.radius = TreeParts.true_thickness(piece, (float(main[1]) + float(main[2])) * 0.5) * 0.5
		if shape.radius * tree.scale.x < 0.03:
			return
		shape.height = maxf(a.distance_to(b), 0.05)
		var up: Vector3 = piece.direction
		var side: Vector3 = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
		collision.transform = model.transform * Transform3D(Basis(side, up, side.cross(up)).orthonormalized(), (a + b) * 0.5)
	collision.shape = shape
	tree.add_child(collision)

# Nouveau nœud pour le morceau « part » de cet arbre (même place pour l'instant).
func _part_node(tree: Node3D, part: int) -> Node3D:
	var made := Trees.tree_body(int(tree.get_meta("kind", 0)), int(tree.get_meta("size", 3)), false, int(tree.get_meta("form", 0)))
	made.set_meta("id", tree.get_meta("id", ""))
	made.set_meta("column", tree.get_meta("column", Vector2i(999999, 0)))
	made.set_meta("part", part)
	tree.get_parent().add_child(made)
	made.global_transform = tree.global_transform
	var column: Vector2i = made.get_meta("column")
	column_objects[column] = column_objects.get(column, []) + [made]
	_show_part(made, false)
	return made

# Arbre couché coupé : le bout détaché écarté de CUT_GAP le long de la pièce coupée et tourné de CUT_TURN autour de la coupe.
func _place_split(tree: Node3D, made: Node3D, number: int, t: float) -> void:
	_leave_series(tree)
	var piece: Dictionary = TreeParts.skeleton(int(tree.get_meta("kind", 0)), int(tree.get_meta("size", 3)), int(tree.get_meta("form", 0))).pieces[number]
	var at: Vector3 = piece.start + piece.direction * t
	var place := _model_of(tree)
	var pivot: Vector3 = place * at
	var along: Vector3 = (place.basis * piece.direction).normalized()
	var turned := Basis(Vector3.UP, CUT_TURN) * tree.global_basis
	made.global_basis = turned
	var model: Node3D = made.get_node("Modele")
	made.global_position = pivot + along * CUT_GAP - turned * (model.transform * at)
	# 0.1.1.3 (#289) : monde de test : contre le mur, le bout détaché tourne de l'autre côté.
	if terrain.walls < INF and _wall_excess(made) != Vector3.ZERO:
		made.global_basis = Basis(Vector3.UP, -CUT_TURN) * tree.global_basis
		made.global_position = pivot + along * CUT_GAP - made.global_basis * (model.transform * at)
	var part_at := Time.get_ticks_usec() if perf_on else 0
	_rest_rigid(made)
	_keep_inside(made)
	if perf_on:
		part_at = _perf_next("coupe_bout_pose", part_at)
	_bend_into_ground(made, _lying_direction(made))
	if perf_on:
		_perf("coupe_bout_plier", part_at)
	_save_part(made)

func _save_part(made: Node3D) -> void:
	var id := str(made.get_meta("id", ""))
	if not tree_cuts.has(id):
		return
	var basis := made.global_basis
	var spot := made.global_position
	tree_cuts[id].morceaux[str(int(made.get_meta("part", 0)))] = {"etat": "couche", "position": [spot.x, spot.y, spot.z], "base": [basis.x.x, basis.x.y, basis.x.z, basis.y.x, basis.y.y, basis.y.z, basis.z.x, basis.z.y, basis.z.z]}
	objects_dirty = true

# 0.0.8.22 (demandes de l'utilisateur) : une branche coupée sur un arbre debout tombe telle qu'elle est : elle part d'où
# elle était, descend en accélérant (comme un objet qui tombe) et se couche en tournant (sa pièce principale à plat,
# dans le sens où elle pointait), puis se pose (_rest_rigid). Elle reste couchée telle quelle, avec ses feuilles, même
# petite ; recoupée, seul le bout coupé change (_cut_to_wood, _lying_bare) ; R la défait en son bois.
const BRANCH_FALL_MIN := 0.25
const BRANCH_FALL_MAX := 1.4

func _drop_branch(tree: Node3D, part: int, number: int, t: float) -> void:
	_leave_series(tree)
	var id := str(tree.get_meta("id", ""))
	var kind := int(tree.get_meta("kind", 0))
	var size := int(tree.get_meta("size", 3))
	var form := int(tree.get_meta("form", 0))
	var made := _part_node(tree, part)
	made.set_meta("falling", true)
	if tree_cuts.has(id):
		tree_cuts[id].morceaux[str(part)] = {"etat": "chute"}
	var pieces: Array = TreeParts.skeleton(kind, size, form).pieces
	var main := TreeParts.main_span(kind, size, form, _cuts_of(made), part)
	var piece: Dictionary = pieces[int(main[0]) if not main.is_empty() else number]
	var middle_t: float = (float(main[1]) + float(main[2])) * 0.5 if not main.is_empty() else t
	var place := _model_of(made)
	var center: Vector3 = place * (piece.start + piece.direction * middle_t)
	var along: Vector3 = (place.basis * piece.direction).normalized()
	var flat := Vector3(along.x, 0.0, along.z)
	if flat.length() < 0.15:
		# Branche presque verticale : elle se couche en s'écartant du tronc.
		flat = center - tree.global_position
		flat.y = 0.0
	flat = flat.normalized() if flat.length() > 0.01 else Vector3.FORWARD
	var turn := Quaternion(along, flat) if along.dot(flat) > -0.999 else Quaternion(Vector3.UP, PI)
	var radius := TreeParts.true_thickness(piece, middle_t) * tree.scale.x * 0.5
	var end_center := Vector3(center.x, _ground_at(center, made) + radius, center.z)
	# 0.0.9.30 (#390, choix de l'utilisateur) : une petite branche (moins de BRANCH_ASIDE_MAX) tombe à côté du joueur,
	# jamais sur lui (on s'écarte, on la tire de côté) ; les grosses branches, les arbres entiers et les tiges tombent
	# toujours comme avant et peuvent blesser.
	var small := radius * 2.0 < BRANCH_ASIDE_MAX
	if small and is_instance_valid(player):
		var half := (float(main[2]) - float(main[1])) * 0.5 * tree.scale.x if not main.is_empty() else 0.5
		var aside := branch_aside(end_center, flat, half, player.global_position)
		if aside != Vector3.ZERO:
			end_center += aside
			end_center.y = _ground_at(end_center, made) + radius
	# 0.1.1.3 (#289) : monde de test : elle se couche en entier en dedans du mur invisible.
	if terrain.walls < INF:
		var reach := (float(main[2]) - float(main[1])) * 0.5 * tree.scale.x if not main.is_empty() else 0.5
		var inside := _branch_inside(tree, made, center, turn, end_center, flat, reach, small)
		turn = Quaternion(Vector3.UP, inside[0]) * turn
		flat = flat.rotated(Vector3.UP, inside[0])
		end_center += inside[1]
		end_center.y = _ground_at(end_center, made) + radius
	var drop_height := maxf(center.y - end_center.y, 0.05)
	var seconds := clampf(sqrt(2.0 * drop_height / 9.8), BRANCH_FALL_MIN, BRANCH_FALL_MAX)
	var start_basis := made.global_basis
	var start_offset := made.global_position - center
	var fall := func(s: float) -> void:
		if not is_instance_valid(made):
			return
		var turned := Basis(Quaternion.IDENTITY.slerp(turn, s))
		made.global_basis = turned * start_basis
		made.global_position = center.lerp(end_center, s * s) + turned * start_offset
	var landed := func() -> void:
		if not is_instance_valid(made):
			return
		made.remove_meta("falling")
		_rest_rigid(made)
		_keep_inside(made)
		_part_collision(made, false)
		_bend_into_ground(made, flat)
		_impact_sound(made.global_position)
		# 0.0.8.70 : la branche ou le tronc coupé touche le sol.
		play_sound("tronc_tombe" if drop_height > 1.5 else "branche_tombe", made.global_position, clampf(-8.0 + drop_height * 2.0, -8.0, 0.0))
		_save_part(made)
		if not small:
			_branch_hurts(made, part, drop_height)
	var motion := create_tween()
	motion.tween_method(fall, 0.0, 1.0, seconds)
	motion.tween_callback(landed)
	# (le bruit de la coupe : cut_wood ; celui de la chute : à l'arrivée)

# 0.0.8.22 (demande de l'utilisateur) : une branche qui tombe blesse en Survie celui qui est dessous à son arrivée, comme
# un arbre (Health.tree_damage : sa grosseur et l'endroit touché ; ses feuilles et ses branches : un peu), mais une
# branche fine bien moins (en proportion de son épaisseur sous Health.TREE_SMALL, 10 cm). Rend les points perdus.
# Et selon la hauteur de sa chute (« drop », mètres) : rien sous BRANCH_SAFE_DROP (une branche d'un arbre abattu, déjà
# presque au sol), tout dès BRANCH_FULL_DROP.
const BRANCH_SAFE_DROP := 0.3
const BRANCH_FULL_DROP := 1.5
# 0.0.9.30 (#390) : petite branche (diamètre sous 15 cm) : elle se pose à côté du joueur, à BRANCH_ASIDE_GAP au moins de
# lui (mesuré à plat jusqu'à la branche couchée, centre « middle », direction « along », demi-longueur « half »).
const BRANCH_ASIDE_MAX := 0.15
const BRANCH_ASIDE_GAP := 0.9

# Le déplacement (à plat) qui met la branche couchée à BRANCH_ASIDE_GAP du joueur ; zéro si elle y est déjà.
static func branch_aside(middle: Vector3, along: Vector3, half: float, at: Vector3) -> Vector3:
	var axis := Vector3(along.x, 0.0, along.z)
	axis = axis.normalized() if axis.length() > 0.001 else Vector3.FORWARD
	var from := Vector3(at.x, 0.0, at.z)
	var mid := Vector3(middle.x, 0.0, middle.z)
	var closest := mid + axis * clampf((from - mid).dot(axis), -half, half)
	var away := closest - from
	var distance := away.length()
	if distance >= BRANCH_ASIDE_GAP:
		return Vector3.ZERO
	if distance < 0.01:
		away = Vector3(-axis.z, 0.0, axis.x)
	return away.normalized() * (BRANCH_ASIDE_GAP - distance)

func _branch_hurts(made: Node3D, part: int, drop := BRANCH_FULL_DROP) -> int:
	var height_share := clampf((drop - BRANCH_SAFE_DROP) / (BRANCH_FULL_DROP - BRANCH_SAFE_DROP), 0.0, 1.0)
	if height_share <= 0.0:
		return 0
	if not survival() or not is_instance_valid(player) or death_open or not is_instance_valid(made):
		return 0
	var kind := int(made.get_meta("kind", 0))
	var size := int(made.get_meta("size", 3))
	var form := int(made.get_meta("form", 0))
	var main := TreeParts.main_span(kind, size, form, _cuts_of(made), part)
	if main.is_empty():
		return 0
	var piece: Dictionary = TreeParts.skeleton(kind, size, form).pieces[main[0]]
	var place := _model_of(made)
	var base: Vector3 = place * (piece.start + piece.direction * float(main[1]))
	var tip: Vector3 = place * (piece.start + piece.direction * float(main[2]))
	var direction := tip - base
	direction.y = 0.0
	if direction.length() < 0.05:
		return 0
	var diameter := TreeParts.true_thickness(piece, (float(main[1]) + float(main[2])) * 0.5) * made.scale.x
	var detail: MeshInstance3D = made.get_node_or_null("Modele/Detail")
	var spread := 0.0
	if detail != null and detail.mesh != null:
		var box: AABB = detail.mesh.get_aabb()
		spread = minf(maxf(maxf(box.size.x, box.size.y), box.size.z) * 0.5 * made.scale.x, 2.5)
	var points := Health.tree_damage(base, direction.normalized(), direction.length(), diameter, 0.0, spread, player.global_position)
	if points <= 0:
		return 0
	points = maxi(1, roundi(points * clampf(diameter / Health.TREE_SMALL, 0.05, 1.0) * height_share))
	var lost := hurt(points, "arbre", Vector3(direction.x, 0.0, direction.z).normalized() * TREE_KNOCK)
	if lost > 0 and not death_open:
		_notify("Une branche vous est tombée dessus : −%d." % lost)
	return lost

# Le haut d'un arbre (ou une tige) coupé debout tombe vers le joueur depuis la coupe, puis se couche à côté de la souche.
func _fall_part(tree: Node3D, part: int, number: int, t: float) -> void:
	_leave_series(tree)
	var made := _part_node(tree, part)
	made.set_meta("falling", true)
	var piece: Dictionary = TreeParts.skeleton(int(tree.get_meta("kind", 0)), int(tree.get_meta("size", 3)), int(tree.get_meta("form", 0))).pieces[number]
	var at: Vector3 = piece.start + piece.direction * t
	var model: Node3D = made.get_node("Modele")
	var local: Vector3 = model.transform * at
	var start: Vector3 = _model_of(tree) * at
	var toward := player.global_position - tree.global_position if is_instance_valid(player) else Vector3.FORWARD
	toward.y = 0.0
	var ahead: float = Trees.trunk(int(tree.get_meta("kind", 0)), int(tree.get_meta("size", 3))).x * tree.scale.x + 0.15
	var direction := _fall_inside(tree, toward.normalized() if toward.length() > 0.05 else Vector3.FORWARD, made, start, ahead)
	var axis := Vector3.UP.cross(direction).normalized()
	var upright: Basis = tree.global_basis
	made.set_meta("upright", upright)
	var radius := TreeParts.true_thickness(piece, t) * tree.scale.x * 0.5
	var beside: Vector3 = tree.global_position + direction * ahead
	var end := Vector3(beside.x, _ground_at(beside, tree) + radius, beside.z)
	# 0.0.8.2 (#229) : le haut coupé se couche depuis la souche : ce qui reste au-dessus de la coupe blesse aussi.
	var hit := _tree_hit(tree, beside, direction, maxf(start.y - tree.global_position.y, 0.0), radius * 2.0)
	var tilt := func(s: float) -> void:
		if is_instance_valid(made):
			var turned := Basis(axis, s * PI * 0.5) * upright
			made.global_basis = turned
			made.global_position = start.lerp(end, s * s) - turned * local
	# 0.0.8.70 : le morceau craque en partant, puis s'écrase (plus sourd et plus fort pour un gros bois).
	play_sound("arbre_craque", start + Vector3.UP, clampf(-10.0 + radius * 60.0, -10.0, 0.0))
	# 0.0.9.58 : une branche, ou un haut de tronc nu : des éclats seulement, pas de feuilles.
	var leafy: bool = piece.root and not Trees.is_bare_wood(int(tree.get_meta("kind", 0)), int(tree.get_meta("size", 3)), int(tree.get_meta("form", 0)), at.y, 1000.0)
	_tree_goes(start, start + Vector3.UP * hit.length * 0.5, hit.crown_radius, int(tree.get_meta("kind", 0)), leafy)
	var landed := func() -> void:
		_tree_hurts(hit)
		play_sound("arbre_tombe" if radius > 0.06 else "branche_tombe", end, clampf(-8.0 + radius * 60.0, -8.0, 2.0))
		if not is_instance_valid(made):
			return
		made.remove_meta("falling")
		var from: float = (made.global_basis * local).dot(direction)
		# Chantier d'optimisation (après 0.0.8.89) : chronomètres du morceau qui se pose (« pose_… », seulement pendant
		# une mesure).
		var part_at := Time.get_ticks_usec() if perf_on else 0
		_rest_pose(made, direction, maxf(from, 0.0), radius)
		if perf_on:
			part_at = _perf_next("pose_appuis", part_at)
		_rest_rigid(made)
		_keep_inside(made)
		if perf_on:
			part_at = _perf_next("pose_rigide", part_at)
		_part_collision(made, false)
		if perf_on:
			part_at = _perf_next("pose_collision", part_at)
		_bend_into_ground(made, direction)
		if perf_on:
			part_at = _perf_next("pose_plier", part_at)
		_save_part(made)
		_bare_to_wood(made)
		_all_wood(str(made.get_meta("id", "")))
		if perf_on:
			_perf("pose_bois", part_at)
	var fall := create_tween()
	fall.tween_method(tilt, 0.0, 1.0, TREE_FALL_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_callback(landed)
	tree_cuts[str(tree.get_meta("id", ""))].morceaux[str(part)] = {"etat": "chute"}

# 0.0.7.12 à 0.0.7.14 : un morceau tombé était ensuite soulevé d'un bloc (« posé sur ses branches ») : un bout pouvait
# rester en l'air. 0.0.7.15 : remplacé par de vrais appuis dans _rest_pose (léger : branches ; lourd : tronc).

# Morceau couché presque sans feuilles (_lying_bare) : il devient du bois au sol (jamais une souche debout), dessiné en
# série avec tous les bâtons (léger), à sa vraie taille et à sa place. Vrai s'il l'est devenu.
func _bare_to_wood(tree: Node3D) -> bool:
	if not is_instance_valid(tree) or not _tree_is_lying(tree):
		return false
	if _cuts_of(tree).is_empty() or not _lying_bare(tree):
		return false
	_part_to_wood(tree, int(tree.get_meta("part", 0)))
	return true

# 0.0.8.22 (l'utilisateur, sur un noisetier : « j'ai recassé un petit bout de la branche et le reste de la branche, toutes
# les feuilles ont disparu, et il s'est rapetissé beaucoup ») : avant, tout morceau couché qui portait moins de
# Trees.BARE_LEAF_SHARE (10 %) des feuilles de TOUT l'arbre devenait son bois au sol. Une tige de noisetier en porte à
# peine 10 % du buisson, une branche moins encore : recoupée d'un bout, elle devenait des bâtons posés à plat (plus de
# feuilles, plus de volume) ; une tige qui en portait moins devenait même du bois en tombant.
# 0.0.8.23 (« il faut qu'on enlève nous-mêmes les feuilles ») : un morceau couché qui a des feuilles reste tel qu'il est
# (branche, tige, arbre abattu) jusqu'à ce qu'on les fasse tomber (R, _strip_leaves) ; seul un morceau sans aucune
# feuille devient tout seul son bois (_lying_bare : le pied nu d'un arbre abattu). Ce qu'on coupe d'un morceau couché
# (_cut_to_wood) : une petite branche de côté d'une branche ou d'une tige devient son bois tout de suite (un rameau garde
# ses feuilles) ; coupé dans sa longueur, le bout garde sa forme et ses feuilles, sauf s'il n'est qu'une seule pièce (un
# bâton, un rameau) ou sans feuilles. Sur un arbre abattu, une branche tombe entière (cut_wood). Et quand un morceau
# devient du bois, ses feuilles tombent en tas (_part_to_wood) : aucune ne disparaît.

# Arbre abattu, ou son haut : la pièce principale du morceau est le tronc d'un arbre à un seul tronc (pas une tige de
# noisetier, qui est comme une branche).
func _felled_trunk(tree: Node3D) -> bool:
	var kind := int(tree.get_meta("kind", 0))
	var size := int(tree.get_meta("size", 3))
	var form := int(tree.get_meta("form", 0))
	var main := TreeParts.main_span(kind, size, form, _cuts_of(tree), int(tree.get_meta("part", 0)))
	if main.is_empty():
		return false
	var pieces: Array = TreeParts.skeleton(kind, size, form).pieces
	if int(pieces[main[0]].depth) != 0:
		return false
	return pieces.filter(func(other): return other.root and other.tip.y > 0.5).size() <= 1

# Morceau couché sans aucune feuille (voir plus haut) : il devient son bois tout seul.
func _lying_bare(tree: Node3D) -> bool:
	return _leaf_triangles(tree, int(tree.get_meta("part", 0))) == 0

# Triangles de feuilles du modèle dans un morceau (tombées ou non).
func _leaf_triangles(tree: Node3D, part: int) -> int:
	return int(TreeParts.assignment(int(tree.get_meta("kind", 0)), int(tree.get_meta("size", 3)), int(tree.get_meta("form", 0)), _cuts_of(tree)).leaves[part])

# Le bout « cut » qu'on vient de couper (sur la pièce « number ») du morceau couché « tree » devient-il tout de suite son
# bois (voir plus haut) ? (Arbre abattu : une branche est déjà tombée entière, cut_wood ; ici une racine ou le tronc.)
# 0.0.8.92 : le même choix, chronométré pendant une mesure (« coupe_choix »).
func _cut_to_wood_timed(tree: Node3D, cut: int, number: int) -> bool:
	var choice_at := Time.get_ticks_usec() if perf_on else 0
	var wood := _cut_to_wood(tree, cut, number)
	if perf_on:
		_perf("coupe_choix", choice_at)
	return wood

func _cut_to_wood(tree: Node3D, cut: int, number: int) -> bool:
	var main := TreeParts.main_span(int(tree.get_meta("kind", 0)), int(tree.get_meta("size", 3)), int(tree.get_meta("form", 0)), _cuts_of(tree), int(tree.get_meta("part", 0)))
	if main.is_empty() or number != int(main[0]):
		return true
	# 0.0.8.92 (à-coup en recoupant un tronc couché : 25 à 45 ms la première fois pour chaque modèle d'arbre) : les bois
	# du bout coupé sont seulement comptés (_part_wood_count), plus mesurés ni fabriqués pour être aussitôt jetés.
	return _leaf_triangles(tree, cut) == 0 or _part_wood_count(tree, cut) <= 1

# Combien de bois ferait le morceau « part » : les mêmes règles que _part_wood_items (une pièce assez longue, pas une
# racine), sans mesurer leur épaisseur ni les fabriquer (tests/tree_stress_test.gd vérifie que les deux s'accordent).
func _part_wood_count(tree: Node3D, part: int) -> int:
	var kind := int(tree.get_meta("kind", 0))
	var size := int(tree.get_meta("size", 3))
	var form := int(tree.get_meta("form", 0))
	var cuts := _cuts_of(tree)
	var pieces: Array = TreeParts.skeleton(kind, size, form).pieces
	var spans: Dictionary = TreeParts.assignment(kind, size, form, cuts).ranges[part]
	if spans.is_empty():
		return 0
	var main := TreeParts.main_span(kind, size, form, cuts, part)
	var scale := tree.scale.x
	var count := 0
	for number in spans:
		var piece: Dictionary = pieces[number]
		var span: Vector2 = spans[number]
		if (span.y - span.x) * scale < MIN_WOOD_PIECE:
			continue
		if piece.root and float(piece.tip.y) <= 0.5 and number != main[0]:
			continue
		count += 1
	return count

# --- 0.0.8.23 (demandes de l'utilisateur) : enlever soi-même les feuilles ---
# « Il faut qu'on enlève nous-mêmes les feuilles » ; « d'abord les feuilles tombent et on peut les récupérer avec R » ;
# « elles restent de la même taille » ; « quand le tas a 20 feuilles, un nouveau tas apparaît ». R sur une branche, une
# tige ou un arbre couchés qui ont leurs feuilles : elles tombent au sol en tas (ground_items.gd, Inventory.LEAF_PILE
# feuilles au plus), là où elles étaient ; le morceau reste, nu (tree_cuts[id].nus : ses morceaux nus ; un bout coupé
# d'un morceau nu l'est aussi). R sur un tas : on le ramasse (_pick_leaf_pile) ; R sur le morceau nu : il se défait en
# bois. Une feuille : une plaque du feuillage du modèle (LEAF_TRIANGLES triangles, une image de grappe de feuilles).
const LEAF_TRIANGLES := 2
# Cases (m) pour ranger les feuilles avant de les mettre en tas : un tas reprend des feuilles voisines.
const LEAF_CELL := 0.4
# 0.0.8.65 : un tas de feuilles tombe au moins à cette distance (m) de la ligne du morceau défeuillé.
const LEAF_ASIDE := 0.6

func _part_stripped(id: String, part: int) -> bool:
	for value in tree_cuts.get(id, {}).get("nus", []):
		if int(value) == part:
			return true
	return false

func _stripped(tree: Node3D) -> bool:
	return _part_stripped(str(tree.get_meta("id", "")), int(tree.get_meta("part", 0)))

func _mark_stripped(id: String, part: int) -> void:
	if not tree_cuts.has(id):
		tree_cuts[id] = {"coupes": [], "morceaux": {}, "v": 2}
	var list: Array = tree_cuts[id].get("nus", [])
	if not _part_stripped(id, part):
		list.append(part)
	tree_cuts[id].nus = list
	objects_dirty = true

# Rang d'une case dans une courbe qui serpente (Morton) : des cases voisines se suivent.
static func _morton(cell: Vector2i) -> int:
	var key := 0
	for bit in range(12):
		key |= ((cell.x >> bit) & 1) << (2 * bit)
		key |= ((cell.y >> bit) & 1) << (2 * bit + 1)
	return key

# Les feuilles d'un morceau (sauf celles des pièces de « skip ») tombent au sol en tas de Inventory.LEAF_PILE, là où elles
# étaient. Rend leur nombre.
func _drop_leaves(tree: Node3D, part: int, skip := {}) -> int:
	var kind := int(tree.get_meta("kind", 0))
	var size := int(tree.get_meta("size", 3))
	var form := int(tree.get_meta("form", 0))
	var made: Dictionary = TreeParts.skeleton(kind, size, form)
	var assigned: Dictionary = TreeParts.assignment(kind, size, form, _cuts_of(tree))
	var centers := _leaf_centers(kind, size, form)
	var place := _model_of(tree)
	var points := PackedVector3Array()
	for surface in centers:
		var of: PackedInt32Array = assigned.parts[surface]
		var owners = made.surfaces[surface].owner
		var list: PackedVector3Array = centers[surface]
		for at in range(0, list.size(), LEAF_TRIANGLES):
			if of[at] != part or (not skip.is_empty() and skip.has(int(owners[at]))):
				continue
			points.append(place * list[at])
	if points.is_empty():
		return 0
	# 0.0.8.65 (signalé par l'utilisateur : les feuilles tombées cachaient le bâton) : les tas tombent à côté du bois, pas
	# dessus : écartés d'au moins LEAF_ASIDE de la ligne du morceau (la direction où ses feuilles s'étalent le plus).
	var center := Vector3.ZERO
	for point in points:
		center += point
	center /= float(points.size())
	var cxx := 0.0
	var czz := 0.0
	var cxz := 0.0
	for point in points:
		var rel := point - center
		cxx += rel.x * rel.x
		czz += rel.z * rel.z
		cxz += rel.x * rel.z
	var angle := 0.5 * atan2(2.0 * cxz, cxx - czz)
	var side := Vector3(-sin(angle), 0.0, cos(angle))
	var low := Vector2(INF, INF)
	for point in points:
		low = Vector2(minf(low.x, point.x), minf(low.y, point.z))
	var order := []
	for index in range(points.size()):
		order.append([_morton(Vector2i(floori((points[index].x - low.x) / LEAF_CELL), floori((points[index].z - low.y) / LEAF_CELL))), index])
	order.sort_custom(func(a, b): return a[0] < b[0])
	var start := 0
	while start < order.size():
		var end := mini(start + Inventory.LEAF_PILE, order.size())
		var middle := Vector3.ZERO
		for at in range(start, end):
			middle += points[order[at][1]]
		middle /= float(end - start)
		var off := (middle - center).dot(side)
		var sign_of := 1.0 if off >= 0.0 else -1.0
		if absf(off) < LEAF_ASIDE:
			middle += side * sign_of * (LEAF_ASIDE - absf(off))
		ground.drop({"objet": "feuilles", "essence": clampi(kind, 0, 3), "tas": end - start}, middle, middle, _ground_at.bind(tree), 0.0)
		start = end
	return points.size()

# R sur un morceau couché qui a ses feuilles : elles tombent ; il reste, nu, et se repose (elles ne le portent plus).
func _strip_leaves(tree: Node3D) -> int:
	var part := int(tree.get_meta("part", 0))
	var count := _drop_leaves(tree, part)
	# 0.0.8.70 : les feuilles arrachées bruissent.
	if count > 0:
		play_sound("feuilles", tree.global_position + Vector3.UP * 0.5)
	_mark_stripped(str(tree.get_meta("id", "")), part)
	_show_part(tree, false)
	# 0.0.8.40 : la case « Défeuiller » du carnet.
	notebook_mark("defeuiller")
	_rest_rigid(tree)
	_bend_into_ground(tree, _lying_direction(tree))
	_save_part(tree)
	return count

# R sur un tas de feuilles : toutes celles qui tiennent (main choisie, l'autre main, les poches…) ; le reste reste en tas.
func _pick_leaf_pile(index: int) -> bool:
	var pile: Dictionary = ground.entries[index].item
	var count := clampi(int(pile.get("tas", 1)), 1, Inventory.LEAF_PILE)
	var leaves := []
	for leaf in range(count):
		leaves.append({"essence": clampi(int(pile.get("essence", 0)), 0, 3)})
	var value := {"objet": "feuilles", "pile": leaves}
	var result := inventory.add_to_selected(value)
	if result.added == 0:
		_notify(_refused_message(result.reason, value))
		return true
	ground.set_pile(index, count - int(result.added))
	show_choice("%s : %d (%s)" % [Inventory.item_name(value), int(result.added), Inventory.format_weight(Inventory.unit_weight(value) * int(result.added))])
	notebook_mark("ramasser")
	_grab_gesture(value, player.camera.global_position + player.camera.global_transform.basis.z * -1.2)
	return true

# 0.0.8.22 : un morceau couché devient son bois au sol (toutes ses pièces) et disparaît. keep : numéro d'une pièce dont le
# bois n'est pas posé mais rendu ([objet, milieu], pour la prendre en main) ; [] sinon. own_node faux : « tree » est le
# morceau d'où « part » vient d'être coupé (il reste ; « part » n'a jamais eu de nœud à lui).
func _part_to_wood(tree: Node3D, part: int, keep := -1, own_node := true) -> Array:
	var kept := []
	var id := str(tree.get_meta("id", ""))
	var items := _part_wood_items(tree, part)
	# 0.0.8.23 : ses feuilles ne disparaissent pas : elles tombent en tas. 0.0.8.30 : toutes (plus de rameau feuillu).
	if not _part_stripped(id, part):
		_drop_leaves(tree, part)
	for each in items:
		# 0.0.9.13 (#347) : keep -2 : la pièce principale (la première).
		if (int(each[2]) == keep or keep == -2) and kept.is_empty():
			kept = [each[0], each[1]]
			continue
		ground.drop(each[0], each[1], each[1], _ground_at.bind(tree), 0.0)
	if tree_cuts.has(id):
		tree_cuts[id].morceaux[str(part)] = {"etat": "bois"}
	objects_dirty = true
	if not own_node:
		return kept
	var column: Vector2i = tree.get_meta("column", Vector2i(999999, 0))
	if column_objects.has(column):
		column_objects[column].erase(tree)
	tree.queue_free()
	return kept

# Plus aucun morceau (tout est du bois au sol, et pas de souche) : l'arbre est entièrement coupé.
func _all_wood(id: String) -> void:
	var entry: Dictionary = tree_cuts.get(id, {})
	if entry.is_empty() or not fallen_trees.has(id):
		return
	for part in range(entry.coupes.size() + 1):
		if entry.morceaux.get(str(part), {}).get("etat", "") != "bois":
			return
	cut_trees[id] = true
	fallen_trees.erase(id)
	tree_cuts.erase(id)

# 0.0.8.22 (demandes de l'utilisateur : « le bâton ou la bûche qui tombe est ultra fin, par moments » ; garder la taille
# qu'il avait sur l'arbre) : le bois au sol d'un morceau, c'est TOUTES ses pièces (tronc ou tige, branches, rameaux),
# chacune un bois à sa vraie longueur et à ses vraies épaisseurs, posé là où elle était, dans son sens (gros bout vers
# le pied). Avant : seulement sa pièce principale (une branche de pommier de 8 pièces devenait un seul bâton) ; et les
# tiges et troncs droits étaient mesurés dans une tranche horizontale de TOUT l'arbre, qui prenait parfois l'anneau
# d'une tige ou d'une branche voisine (un bout ultra fin, ou trop gros). Posé par _part_to_wood.

# Bois de chaque pièce d'un morceau : [objet, milieu (monde), numéro de la pièce], la pièce principale (la plus proche
# du pied) d'abord.
func _part_wood_items(tree: Node3D, part: int) -> Array:
	var kind := int(tree.get_meta("kind", 0))
	var size := int(tree.get_meta("size", 3))
	var form := int(tree.get_meta("form", 0))
	var cuts := _cuts_of(tree)
	var made_skeleton: Dictionary = TreeParts.skeleton(kind, size, form)
	var pieces: Array = made_skeleton.pieces
	var assigned: Dictionary = TreeParts.assignment(kind, size, form, cuts)
	var spans: Dictionary = assigned.ranges[part]
	if spans.is_empty():
		return []
	# 0.0.8.30 (demande de l'utilisateur, sur le noisetier : « c'est plus possible d'avoir des bâtons : dès qu'on essaie
	# de casser des feuilles, ça nous fait des branches feuillées » ; mesuré : 55 bois sur 83 étaient des rameaux feuillus,
	# refusés pour fendre, faire un manche ou une navette) : une pièce fine qui porte des feuilles devient un bâton comme
	# les autres ; ses feuilles tombent à part, en tas (_part_to_wood). Plus aucun rameau feuillu ne sort d'un arbre.
	var main := TreeParts.main_span(kind, size, form, cuts, part)
	var order: Array = spans.keys()
	order.sort_custom(func(a, b): return (a == main[0]) if (a == main[0]) != (b == main[0]) else a < b)
	var scale := tree.scale.x
	var place := _model_of(tree)
	var tree_id := str(tree.get_meta("id", ""))
	var result := []
	for number in order:
		var piece: Dictionary = pieces[number]
		var span: Vector2 = spans[number]
		var length: float = (span.y - span.x) * scale
		if length < MIN_WOOD_PIECE:
			continue
		# Les racines (pièces du pied qui ne montent pas) ne font pas de bois : seulement la pièce principale.
		if piece.root and float(piece.tip.y) <= 0.5 and number != main[0]:
			continue
		var ends := wood_ends(piece, span.x, span.y)
		var big := ends.x * scale
		var small := ends.y * scale
		var thickness := maxf(big, small)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(tree_id + "_" + str(part) + "_" + str(number))
		var id: String = "tronc" if thickness >= 0.04 else "branche"
		var wood := Inventory.wood_piece(id, kind, (big + small) * 50.0, length, rng, Inventory.tree_wood(tree_id, kind))
		wood.epaisseur = snappedf(thickness * 100.0, 0.1)
		wood.fin = snappedf(maxf(minf(big, small) * 100.0, WOOD_TIP_CM), 0.1)
		# Le gros bout du côté du pied de la pièce (le dessin met le bout fin dans le sens de « rotation »).
		var along: Vector3 = (place.basis * piece.direction).normalized()
		if small > big:
			along = -along
		wood.rotation = atan2(along.x, along.z)
		var middle: Vector3 = place * (piece.start + piece.direction * ((span.x + span.y) * 0.5))
		result.append([wood, middle, number])
	return result

# Bout le plus fin d'un bois (cm) : la pointe d'une tige est presque nulle, le bois dessiné garde au moins ceci.
const WOOD_TIP_CM := 0.5
# Évasement des racines : pas de mesure sous cette hauteur (repère du modèle), comme pour abattre.
const ROOT_FLARE := 0.3

# 0.0.8.22 : épaisseurs (m, repère du modèle) aux deux bouts d'une pièce de « low » à « high » (mètres le long de la
# pièce) : la vraie tranche de SES triangles (TreeParts.true_thickness, jamais celle d'une voisine), mesurée tous les
# 10 % (hors évasement des racines), puis la droite la plus proche de ces mesures, prise à chaque bout : le bois au sol
# (un cône) suit au mieux la pièce. Vector2(bout de départ, bout de fin).
static func wood_ends(piece: Dictionary, low: float, high: float) -> Vector2:
	var xs := []
	var ys := []
	var flared := false
	for step in range(1, 10):
		var share := step / 10.0
		var t := lerpf(low, high, share)
		if piece.root and (piece.start + piece.direction * t).y < ROOT_FLARE:
			flared = true
			continue
		xs.append(share)
		ys.append(true_thickness_at(piece, t))
	if xs.size() < 2:
		# Morceau court tout près du sol : une seule mesure, juste au-dessus de l'évasement.
		var above := low
		if piece.root and absf(piece.direction.y) > 0.01:
			above = clampf((ROOT_FLARE - piece.start.y) / piece.direction.y, low, high)
		var one := true_thickness_at(piece, lerpf(above, high, 0.5) if above < high else high)
		return Vector2(one, one)
	var mean_x := 0.0
	var mean_y := 0.0
	for index in range(xs.size()):
		mean_x += xs[index]
		mean_y += ys[index]
	mean_x /= xs.size()
	mean_y /= ys.size()
	var top := 0.0
	var bottom := 0.0
	for index in range(xs.size()):
		top += (xs[index] - mean_x) * (ys[index] - mean_y)
		bottom += (xs[index] - mean_x) * (xs[index] - mean_x)
	var slope := top / maxf(bottom, 0.000001)
	# Bout dans l'évasement des racines : l'épaisseur juste au-dessus (pas la droite prolongée dans l'évasement).
	var start_share: float = xs[0] if flared else 0.0
	var at_start := mean_y + slope * (start_share - mean_x)
	var at_end := mean_y + slope * (1.0 - mean_x)
	var floor_m := WOOD_TIP_CM / 100.0
	return Vector2(maxf(at_start, floor_m), maxf(at_end, floor_m))

# 0.0.8.22 (gels en recoupant) : vraie épaisseur d'une pièce, lue sur son profil (TreeParts.true_thickness au milieu de
# chacune de ses TRUE_PROFILE_STEPS tranches, jamais tout au bout où la mesure est fausse ; mesuré une fois par pièce du
# modèle et gardé), entre deux mesures en ligne droite.
const TRUE_PROFILE_STEPS := 24

static func true_thickness_at(piece: Dictionary, t: float) -> float:
	var profile: PackedFloat32Array = piece.get("profil_vrai", PackedFloat32Array())
	if profile.is_empty():
		for step in range(TRUE_PROFILE_STEPS):
			profile.append(TreeParts.true_thickness(piece, float(piece.length) * (step + 0.5) / TRUE_PROFILE_STEPS))
		piece["profil_vrai"] = profile
	var at := clampf(t / maxf(float(piece.length), 0.0001) * TRUE_PROFILE_STEPS - 0.5, 0.0, TRUE_PROFILE_STEPS - 1.0)
	var below := mini(floori(at), TRUE_PROFILE_STEPS - 2)
	return lerpf(profile[below], profile[below + 1], at - below)

# Monde rouvert : morceaux d'un arbre coupé par branches (0.0.7.12).
func _restore_parts(tree: Node3D) -> void:
	var id := str(tree.get_meta("id", ""))
	var entry: Dictionary = tree_cuts.get(id, {})
	if entry.is_empty():
		return
	if entry.get("coupes", []).is_empty():
		# 0.0.8.23 : arbre abattu jamais coupé dont les feuilles sont tombées : nu, là où il s'est reposé.
		if fallen_trees.has(id) and _stripped(tree):
			_show_part(tree, false)
			var rest: Dictionary = entry.get("morceaux", {}).get("0", {})
			if rest.get("position") is Array and rest.get("base") is Array:
				var r: Array = rest.base
				tree.global_basis = Basis(Vector3(r[0], r[1], r[2]), Vector3(r[3], r[4], r[5]), Vector3(r[6], r[7], r[8]))
				tree.global_position = Vector3(float(rest.position[0]), float(rest.position[1]), float(rest.position[2]))
			_bend_into_ground(tree, _lying_direction(tree))
		return
	# 0.0.7.16 : sauvegarde d'avant (sans « v ») : les coupes restées vides avec l'ancienne règle sont retirées (morceaux
	# renumérotés) : l'arbre reste tel que le joueur le voyait.
	if int(entry.get("v", 1)) < 2:
		var empty: Array = TreeParts.old_empty_cuts(int(tree.get_meta("kind", 0)), int(tree.get_meta("size", 3)), int(tree.get_meta("form", 0)), entry.coupes)
		empty.reverse()
		for number in empty:
			entry.coupes.remove_at(number - 1)
			var shifted := {}
			for key in entry.morceaux:
				var part := int(key)
				if part < number:
					shifted[str(part)] = entry.morceaux[key]
				elif part > number:
					shifted[str(part - 1)] = entry.morceaux[key]
			entry.morceaux = shifted
		entry.v = 2
		objects_dirty = true
	var lying := fallen_trees.has(id)
	_show_part(tree, not lying)
	if lying:
		# 0.0.7.15 : sa place après s'être reposé (sinon : celle de sa chute).
		var own: Dictionary = entry.morceaux.get("0", {})
		if own.get("position") is Array and own.get("base") is Array:
			var c: Array = own.base
			tree.global_basis = Basis(Vector3(c[0], c[1], c[2]), Vector3(c[3], c[4], c[5]), Vector3(c[6], c[7], c[8]))
			tree.global_position = Vector3(float(own.position[0]), float(own.position[1]), float(own.position[2]))
		_bend_into_ground(tree, _lying_direction(tree))
	for part in range(1, entry.coupes.size() + 1):
		var saved: Dictionary = entry.morceaux.get(str(part), {})
		if saved.get("etat", "") != "couche" or not (saved.get("position") is Array) or not (saved.get("base") is Array):
			continue
		var made := _part_node(tree, part)
		var b: Array = saved.base
		made.global_basis = Basis(Vector3(b[0], b[1], b[2]), Vector3(b[3], b[4], b[5]), Vector3(b[6], b[7], b[8]))
		made.global_position = Vector3(float(saved.position[0]), float(saved.position[1]), float(saved.position[2]))
		_bend_into_ground(made, _lying_direction(made))
	if entry.morceaux.get("0", {}).get("etat", "") == "bois":
		var column: Vector2i = tree.get_meta("column", Vector2i(999999, 0))
		if column_objects.has(column):
			column_objects[column].erase(tree)
		tree.queue_free()

# 0.1.1.3 (#289) : monde de test : rien ne se couche à travers le mur invisible, couronne et feuilles comprises. Ailleurs
# (pas de mur), tout sort à la première ligne : rien n'est calculé, rien ne change.
const WALL_TURN := PI / 36.0
const WALL_SLICE := 0.5

# Un arbre qui tomberait par-dessus le bord tourne sa chute, juste assez pour se coucher en entier dedans. « made », « from »,
# « ahead » : pour le haut d'un arbre coupé debout, son morceau, le point de la coupe et de combien il part devant la souche.
func _fall_inside(tree: Node3D, direction: Vector3, made: Node3D = null, from := Vector3.INF, ahead := 0.0) -> Vector3:
	if terrain.walls == INF:
		return direction
	_leave_series(tree)
	var node := tree if made == null else made
	var start := tree.global_position if made == null else from
	# Couché, la hauteur devient la distance au pied, et la largeur reste sur les côtés : le plus grand rayon par tranche.
	var widths := {}
	for point in _placed_points(node):
		var slice := roundi((point.y - start.y) / WALL_SLICE)
		widths[slice] = maxf(widths.get(slice, 0.0), Vector2(point.x - start.x, point.z - start.z).length())
	var room: float = terrain.walls - _bend_room(node)
	var foot := tree.global_position
	var best := direction
	var least := INF
	for step in range(roundi(PI / WALL_TURN) + 1):
		for side: float in [1.0, -1.0]:
			var turned := direction.rotated(Vector3.UP, side * step * WALL_TURN)
			var out := 0.0
			for slice: int in widths:
				var along := ahead + slice * WALL_SLICE
				var width: float = widths[slice]
				out = maxf(out, absf(foot.x + turned.x * along) + absf(turned.z) * width + absf(turned.x) * WALL_SLICE * 0.5 - room)
				out = maxf(out, absf(foot.z + turned.z * along) + absf(turned.x) * width + absf(turned.z) * WALL_SLICE * 0.5 - room)
			if out <= 0.0:
				return turned
			if out < least:
				least = out
				best = turned
	return best

# Les points d'un arbre ou d'un morceau, à leur place dans le monde (points gardés, mesh_arrays.gd) ; son modèle de loin
# aussi, un peu plus large (caché pour un morceau).
func _placed_points(node: Node3D) -> PackedVector3Array:
	var result := PackedVector3Array()
	for name in ["Detail", "Loin"]:
		var shown: MeshInstance3D = node.get_node_or_null("Modele/" + name)
		if shown == null or shown.mesh == null or not shown.visible:
			continue
		for surface in range(shown.mesh.get_surface_count()):
			result.append_array(shown.global_transform * (MeshArrays.of(shown.mesh, surface)[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	return result

# De combien les branches du dessous s'écartent en touchant le sol (_bend_into_ground : son « spread_max », plus 5 cm).
func _bend_room(node: Node3D) -> float:
	return 0.15 if _light_tree(node) else 0.65

# Ce qu'il faut ajouter à la place d'une forme [coin bas, coin haut] (x, z) pour qu'elle soit dedans.
func _wall_shift(low: Vector2, high: Vector2, room: float) -> Vector2:
	return Vector2(minf(room - high.x, 0.0) + maxf(-room - low.x, 0.0), minf(room - high.y, 0.0) + maxf(-room - low.y, 0.0))

# De combien ramener cet arbre ou ce morceau couché pour qu'il soit dedans (zéro : il y est).
func _wall_excess(node: Node3D) -> Vector3:
	var low := Vector2(INF, INF)
	var high := -low
	for point in _placed_points(node):
		var flat := Vector2(point.x, point.z)
		low = low.min(flat)
		high = high.max(flat)
	if low.x > high.x:
		return Vector3.ZERO
	var shift := _wall_shift(low, high, terrain.walls - _bend_room(node))
	return Vector3(shift.x, 0.0, shift.y)

# Une fois posé : les quelques centimètres qui dépasseraient encore du mur (il a basculé sur ses appuis) sont repris.
func _keep_inside(node: Node3D) -> void:
	if terrain.walls < INF:
		node.global_position += _wall_excess(node)

# Une branche coupée qui se coucherait à travers le mur : [de combien elle se tourne en tombant (radians), de combien elle
# s'écarte]. Le plus petit mouvement, sans la coucher en travers du tronc encore debout ni (petite) sur le joueur.
func _branch_inside(tree: Node3D, made: Node3D, center: Vector3, turn: Quaternion, end_center: Vector3, flat: Vector3, half: float, small: bool) -> Array:
	var spots := PackedVector2Array()
	for point in Transform3D(Basis(turn), Vector3.ZERO) * (Transform3D(Basis.IDENTITY, -center) * _placed_points(made)):
		spots.append(Vector2(point.x, point.z))
	spots = Geometry2D.convex_hull(spots)
	var room: float = terrain.walls - _bend_room(made)
	var standing := not _tree_is_lying(tree)
	var clear := _tree_lift(tree) + 0.3
	var foot := Vector2(tree.global_position.x, tree.global_position.z)
	var best := [0.0, Vector3.ZERO]
	var least := INF
	for step in range(roundi(PI / WALL_TURN) + 1):
		for side: float in [1.0, -1.0]:
			var angle := side * step * WALL_TURN
			var low := Vector2(INF, INF)
			var high := -low
			for spot in spots:
				# Le même tour que Basis(Vector3.UP, angle).
				var at := spot.rotated(-angle)
				low = low.min(at)
				high = high.max(at)
			var middle := Vector2(end_center.x, end_center.z)
			var shift := _wall_shift(middle + low, middle + high, room)
			if step == 0 and shift == Vector2.ZERO:
				return best
			middle += shift
			var way := flat.rotated(Vector3.UP, angle)
			var reach := Vector2(way.x, way.z) * half
			var cost := shift.length() + absf(angle)
			if standing and Geometry2D.get_closest_point_to_segment(foot, middle - reach, middle + reach).distance_to(foot) < clear:
				cost += 4.0
			if small and is_instance_valid(player) and branch_aside(Vector3(middle.x, 0.0, middle.y), way, half, player.global_position) != Vector3.ZERO:
				cost += 2.0
			if cost < least:
				least = cost
				best = [angle, Vector3(shift.x, 0.0, shift.y)]
	return best

# Tombe vers le joueur, depuis sa base, en accélérant ; puis il se couche (et glisse si la pente est raide).
func fell_tree(tree: Node3D) -> void:
	var toward := player.global_position - tree.global_position
	toward.y = 0.0
	var direction := _fall_inside(tree, toward.normalized() if toward.length() > 0.05 else Vector3.FORWARD)
	var id := str(tree.get_meta("id", ""))
	fallen_trees[id] = {"direction": [direction.x, direction.z]}
	objects_dirty = true
	_leave_series(tree)
	tree.set_meta("falling", true)
	var upright: Basis = tree.global_basis
	tree.set_meta("upright", upright)
	var axis := Vector3.UP.cross(direction).normalized()
	var lift := _tree_lift(tree)
	var base := tree.global_position
	var hit := _tree_hit(tree, base, direction, 0.0)
	var tilt := func(t: float) -> void:
		if is_instance_valid(tree):
			tree.global_basis = Basis(axis, t * PI * 0.5) * upright
			tree.global_position = base + Vector3.UP * lift * t
	# 0.0.8.70 : l'arbre craque en partant, puis s'écrase (plus fort pour un grand arbre).
	var loud := clampf(-10.0 + int(tree.get_meta("size", 3)) * 2.5, -8.0, 3.0)
	var landed := func() -> void:
		_tree_hurts(hit)
		play_sound("arbre_tombe", base + direction * 2.0, loud)
		# 0.0.8.80 (#282) : la couronne qui s'écrase s'entend bien (avant : « feuilles », trop faible sous le choc).
		play_sound("chute_feuillage", base + direction * 3.5, loud + 2.0, 0.04)
		play_sound("feuilles", base + direction * 5.0, loud - 1.0, 0.3)
		if is_instance_valid(tree):
			tree.remove_meta("falling")
			_start_slide(tree, direction)
	var fall := create_tween()
	fall.tween_method(tilt, 0.0, 1.0, TREE_FALL_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_callback(landed)
	_impact_sound(base)
	play_sound("arbre_craque", base + Vector3.UP * 1.5, loud)
	_tree_goes(base + Vector3.UP * 0.4, base + Vector3.UP * (hit.length + hit.crown_from) * 0.5, hit.crown_radius, int(tree.get_meta("kind", 0)))

# 0.0.9.58 (demande de l'utilisateur : qu'on voie l'arbre partir, sans message ; au joueur de se décaler) : des éclats sautent
# à la coupe et des feuilles se détachent de la couronne pendant toute la chute.
const FALLING_LEAVES := 36
const LeafColors = preload("res://scripts/items/item_icons.gd")

func _tree_goes(cut: Vector3, crown: Vector3, radius: float, kind: int, leafy: bool = true) -> void:
	_debris(cut, CHIP_WOOD, 20)
	if not leafy:
		return
	var leaves := CPUParticles3D.new()
	leaves.name = "FeuillesQuiTombent"
	leaves.one_shot = true
	leaves.amount = FALLING_LEAVES
	leaves.lifetime = 2.4
	leaves.explosiveness = 0.35
	leaves.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	leaves.emission_sphere_radius = maxf(radius, 0.4)
	leaves.direction = Vector3.DOWN
	leaves.spread = 60.0
	leaves.gravity = Vector3(0.0, -2.2, 0.0)
	leaves.initial_velocity_min = 0.2
	leaves.initial_velocity_max = 0.9
	leaves.angular_velocity_min = -200.0
	leaves.angular_velocity_max = 200.0
	leaves.scale_amount_min = 0.7
	leaves.scale_amount_max = 1.3
	var leaf := BoxMesh.new()
	leaf.size = Vector3(0.025, 0.01, 0.16) if kind == 2 else Vector3(0.11, 0.01, 0.13)
	var material := StandardMaterial3D.new()
	material.albedo_color = LeafColors.LEAF_HEAP_COLORS[clampi(kind, 0, 3)]
	material.roughness = 0.9
	leaf.material = material
	leaves.mesh = leaf
	leaves.position = crown
	add_child(leaves)
	leaves.emitting = true
	leaves.finished.connect(leaves.queue_free)

# 0.0.8.2 (#229, demandes de l'utilisateur) : ce qui tombe blesse en Survie celui qui est dessous à la fin de la chute
# (Health.tree_damage : taille du tronc et endroit touché). cut : hauteur de la coupe (0 : tout l'arbre).
func _tree_hit(tree: Node3D, base: Vector3, direction: Vector3, cut: float, diameter: float = -1.0) -> Dictionary:
	var kind := int(tree.get_meta("kind", 0))
	var size := int(tree.get_meta("size", 3))
	var trunk := Trees.trunk(kind, size) * tree.scale.x
	var box := Trees.mesh(kind, size, false, int(tree.get_meta("form", 0))).get_aabb()
	return {"base": base, "direction": direction, "length": maxf(box.size.y * tree.scale.x - cut, 0.5),
		"diameter": trunk.x if diameter < 0.0 else diameter, "crown_from": maxf(trunk.y - cut, 0.0),
		"crown_radius": maxf(box.size.x, box.size.z) * 0.5 * tree.scale.x}

func _tree_hurts(hit: Dictionary) -> int:
	if not survival() or not is_instance_valid(player) or death_open:
		return 0
	var points := Health.tree_damage(hit.base, hit.direction, hit.length, hit.diameter, hit.crown_from, hit.crown_radius, player.global_position)
	var lost := hurt(points, "arbre", Vector3(hit.direction.x, 0.0, hit.direction.z).normalized() * TREE_KNOCK)
	if lost > 0 and not death_open:
		_notify("L'arbre vous est tombé dessus : −%d." % lost)
	return lost

# Le tronc couché repose sur le sol : son centre à la hauteur de son rayon.
func _tree_lift(tree: Node3D) -> float:
	return Trees.trunk(int(tree.get_meta("kind", 0)), int(tree.get_meta("size", 3))).x * tree.scale.x * 0.5

func _tree_length(tree: Node3D) -> float:
	return Trees.mesh(int(tree.get_meta("kind", 0)), int(tree.get_meta("size", 3)), false, int(tree.get_meta("form", 0))).get_aabb().size.y * tree.scale.x

# Glissade : sur une pente raide (plus de SLIDE_DEGREES sous le milieu du tronc), l'arbre couché glisse vers le bas,
# en accélérant puis freiné par le frottement ; il s'arrête sur un terrain plus plat ou après SLIDE_MAX_SECONDS.
const SLIDE_DEGREES := 25.0
const SLIDE_MAX_SECONDS := 4.0

func _start_slide(tree: Node3D, direction: Vector3) -> void:
	sliding_trees.append({"tree": tree, "direction": direction, "speed": Vector3.ZERO, "time": 0.0})
	_update_slides(0.0)

func _update_slides(delta: float) -> void:
	for slide in sliding_trees.duplicate():
		var tree: Node3D = slide.tree
		if not is_instance_valid(tree):
			sliding_trees.erase(slide)
			continue
		var middle: Vector3 = tree.global_position + slide.direction * _tree_length(tree) * 0.45
		var step := 0.5
		var gradient := Vector2(terrain.height_at(middle.x + step, middle.z) - terrain.height_at(middle.x - step, middle.z), terrain.height_at(middle.x, middle.z + step) - terrain.height_at(middle.x, middle.z - step)) / (2.0 * step)
		var slope := rad_to_deg(atan(gradient.length()))
		slide.time += delta
		if slope > SLIDE_DEGREES and slide.time < SLIDE_MAX_SECONDS:
			var downhill := Vector3(-gradient.x, 0.0, -gradient.y).normalized()
			var pull := 9.8 * (sin(deg_to_rad(slope)) - 0.45 * cos(deg_to_rad(slope)))
			slide.speed += downhill * pull * delta
		else:
			slide.speed = slide.speed.move_toward(Vector3.ZERO, 6.0 * delta)
		if slide.speed.length() > 0.01 and slide.time < SLIDE_MAX_SECONDS + 1.0:
			var moved: Vector3 = tree.global_position + slide.speed * delta
			moved.y = terrain.height_at(moved.x, moved.z) - 0.05 + _tree_lift(tree)
			tree.global_position = moved
			continue
		sliding_trees.erase(slide)
		_lay_down(tree, slide.direction)

# Arbre couché, arrêté : place gardée, branches et feuilles qui entreraient dans le sol repoussées au-dessus et sur
# les côtés (une seule fois), fruits déplacés avec elles.
# 0.0.8.33 (demande de l'utilisateur : un arbre abattu jamais dans le sol ; mesuré : la cime d'un pin jusqu'à 1,2 m sous
# le relief, l'axe du tronc jusqu'à 1,4 m sous le sol, le modèle aplati pour ne pas dépasser) : la pose ne mesurait le
# sol que sur les 60 premiers pour cent du tronc (_rest_pose). L'arbre abattu se pose ensuite comme tout morceau couché
# (_rest_rigid) : son tronc repose sur ses appuis sur toute sa longueur. Sa pose exacte est enregistrée (« base »).
func _lay_down(tree: Node3D, direction: Vector3) -> void:
	# Chantier d'optimisation (après 0.0.8.89) : chronomètres de l'arbre qui se pose (« pose_… », pendant une mesure).
	var part_at := Time.get_ticks_usec() if perf_on else 0
	_rest_pose(tree, direction)
	if perf_on:
		part_at = _perf_next("pose_appuis", part_at)
	_rest_rigid(tree)
	_keep_inside(tree)
	if perf_on:
		part_at = _perf_next("pose_rigide", part_at)
	tree.set_meta("lie_base", tree.global_position)
	_piece_collision(tree, _tree_range(tree))
	if perf_on:
		part_at = _perf_next("pose_collision", part_at)
	var id := str(tree.get_meta("id", ""))
	var place := tree.global_position
	var lying := tree.global_basis
	fallen_trees[id] = {"direction": [direction.x, direction.z], "position": [place.x, place.y, place.z], "angle": float(tree.get_meta("lie_angle", PI * 0.5)), "base": [lying.x.x, lying.x.y, lying.x.z, lying.y.x, lying.y.y, lying.y.z, lying.z.x, lying.z.y, lying.z.z]}
	objects_dirty = true
	_bend_into_ground(tree, direction)
	if perf_on:
		_perf("pose_plier", part_at)

# 0.0.7.9 : hauteur du vrai sol (terrain creusé ou posé, rochers compris) sous un point ; sans collision : le sol d'origine.
# 0.0.8.33 : ray_up, ray_down : d'où part le rayon au-dessus du point et jusqu'où il descend (m).
func _ground_at(point: Vector3, tree: Node3D = null, ray_up := 6.0, ray_down := 10.0) -> float:
	var natural := terrain.height_at(point.x, point.z)
	if not is_inside_tree():
		return natural
	var skip := []
	if is_instance_valid(player):
		skip.append(player.get_rid())
	if tree is CollisionObject3D:
		skip.append(tree.get_rid())
	var found := -INF
	# Un rayon pile sur la jointure de deux zones du terrain peut passer par une fente très fine : s'il tombe bien plus
	# bas que le sol d'origine, on mesure aussi 5 cm à côté et on garde le plus haut.
	for shift in [Vector3.ZERO, Vector3(0.05, 0.0, 0.05)]:
		var spot: Vector3 = point + shift
		var query := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * ray_up, spot + Vector3.DOWN * ray_down, 1)
		# Les arbres (debout, couchés, autres morceaux du même arbre) ne sont pas le sol : on passe au travers.
		for attempt in range(4):
			query.exclude = skip
			var hit := get_world_3d().direct_space_state.intersect_ray(query)
			if hit.is_empty():
				break
			if is_instance_valid(hit.collider) and hit.collider.is_in_group("trees"):
				skip.append(hit.rid)
				continue
			found = maxf(found, hit.position.y)
			break
		if found > natural - 0.5:
			break
	if found > natural - 0.5:
		return found
	# Bien plus bas que le sol d'origine : vrai trou creusé, ou zone dont la collision n'est pas encore prête (monde qui
	# s'ouvre). On descend dans les données du terrain (creusé, posé, appuis) jusqu'au premier point plein.
	var top: Vector3i = terrain.point_of(Vector3(point.x, maxf(natural, point.y) + 3.0, point.z))
	var bottom: int = terrain.point_of(Vector3(point.x, maxf(found, natural - 12.0), point.z)).y
	for y in range(top.y, bottom - 1, -1):
		var cell := Vector3i(top.x, y, top.z)
		if terrain.solid(cell):
			# Surface entre ce point plein et celui du dessus (selon leur densité, comme le terrain dessiné).
			var inside: float = terrain.density(cell)
			var above: float = terrain.density(cell + Vector3i.UP)
			var share := clampf(inside / (inside - above), 0.0, 1.0) if inside > 0.0 and above < inside else 1.0
			return maxf(found, (y + share) * terrain.STEP)
	return found if found > -INF else natural

# 0.0.7.9 (demande de l'utilisateur) : un tronc couché est rigide et repose sur ses points d'appui les plus hauts : on mesure
# le sol tout le long, puis on cherche la ligne la plus basse qui reste au-dessus partout (elle passe par deux appuis) ;
# l'arbre est incliné le long de cette ligne. Il ne rentre jamais dans le sol, même si une bosse ou un tas est sous lui.
# 0.0.7.12 : morceau tombé d'une souche : seulement à partir de « from » (m, depuis l'origine du modèle), rayon donné.
func _rest_pose(tree: Node3D, direction: Vector3, from := 0.0, given_radius := -1.0) -> void:
	var upright: Basis = tree.get_meta("upright", tree.global_basis)
	var axis := Vector3.UP.cross(direction).normalized()
	var length := _tree_length(tree) - from
	var base := tree.global_position
	# 0.0.8.92 : l'épaisseur du tronc n'est plus cherchée dans le modèle quand le rayon est donné (elle était jetée).
	var radius := given_radius
	if given_radius <= 0.0:
		radius = Trees.wood_thickness(int(tree.get_meta("kind", 0)), int(tree.get_meta("size", 3)), int(tree.get_meta("form", 0)), Vector3(0.0, 0.3, 0.0)) * tree.scale.x * 0.5
	var samples := []
	var step := 0.4
	var reach := maxf(length * 0.6, 1.0)
	var distance := 0.0
	while distance <= reach:
		var thickness := radius * (1.0 - 0.6 * distance / reach)
		if from > 0.0:
			samples.append(Vector2(from + distance, _ground_at(base + direction * (from + distance), tree) + thickness))
			distance += step
			continue
		samples.append(Vector2(distance, _ground_at(base + direction * distance, tree) + thickness))
		distance += step
	# 0.0.7.15 (demande de l'utilisateur, physique réelle) : un arbre léger (noisetier, taille 1) repose aussi sur ses
	# branches : il peut rester penché, un bout au sol et l'autre porté par ses branches (les feuilles s'écrasent un peu).
	# Un arbre lourd repose sur son tronc : ses branches du dessous s'écartent sur les côtés (_bend_into_ground).
	if _light_tree(tree):
		samples.append_array(_branch_supports(tree, axis, upright, base, direction))
	# Ligne d'appui : au-dessus de tous les points, la plus basse au tiers du tronc.
	var best_height := -INF
	var best_slope := 0.0
	var best_score := INF
	# 0.0.8.92 (même résultat, moins de calculs) : les lignes essayées dans le même ordre (à plat par chaque point, puis par
	# chaque paire), mais une ligne qui ne ferait pas mieux que la meilleure trouvée n'est plus comparée à tous les points.
	var target := from + reach * 0.35
	for i in range(samples.size()):
		for j in range(i, samples.size()):
			var start: float = samples[i].y
			var slope := 0.0
			if j > i:
				var raw: float = (samples[j].y - samples[i].y) / (samples[j].x - samples[i].x)
				start = samples[i].y - raw * samples[i].x
				slope = clampf(raw, -1.0, 1.0)
			var score := start + slope * target
			if not (score < best_score):
				continue
			var above := true
			for point in samples:
				if point.y > start + slope * point.x + 0.002:
					above = false
					break
			if not above:
				continue
			best_score = score
			best_height = start
			best_slope = slope
	if best_height == -INF:
		best_height = base.y
	# 0.0.7.15 (captures : petit pommier couché, le pied en l'air sur sa couronne) : arbre léger : son bout lourd (le pied,
	# ou le bout coupé) reste au sol ; il ne monte en pente qu'autant que ses branches l'exigent (au plus LIGHT_MAX_SLOPE,
	# environ 20° : au-delà, sous son poids, ses branches plient, _bend_into_ground ; à 45°, il paraissait encore debout).
	if _light_tree(tree) and not samples.is_empty():
		var foot: Vector2 = samples[0]
		for point in samples:
			if absf(point.x - from) < absf(foot.x - from):
				foot = point
		var slope := 0.0
		for point in samples:
			if point.x > foot.x + 0.3:
				slope = maxf(slope, (point.y - foot.y) / (point.x - foot.x))
		best_slope = minf(slope, LIGHT_MAX_SLOPE)
		best_height = foot.y - best_slope * foot.x
	var pitch := atan(best_slope)
	var angle := PI * 0.5 - pitch
	tree.global_basis = Basis(axis, angle) * upright
	# Le pied de l'arbre (axe du tronc) sur la ligne d'appui, déjà à un rayon au-dessus du sol.
	tree.global_position = Vector3(base.x, best_height, base.z)
	tree.set_meta("lie_angle", angle)

# 0.0.8.22 (l'utilisateur : « une tige de noisetier était vraiment dans le sol ; il faut que ce soit réaliste : sur le
# sol, et si des feuilles sont en dessous, qu'il tienne un peu en hauteur selon les feuilles qui le maintiennent ») :
# mesuré : l'axe d'une tige tombée jusqu'à 46 cm sous le sol en pente (11 cm sur le plat), le modèle écrasé contre le sol
# (_bend_into_ground). La pose ne mesurait le sol que sur une ligne partant du pied de l'arbre (pas sous la tige, à côté
# du centre du buisson), et un arbre léger ne penchait pas à plus de 20°.
# Maintenant, un morceau couché repose comme un corps rigide sur ses vrais appuis, mesurés sous lui :
# - son bois (des points tous les REST_WOOD_STEP m le long de chaque pièce, à son vrai rayon) ne passe jamais sous le sol ;
#   les brindilles (moins de THIN_WOOD) plient un peu (THIN_GIVE) ; arbre lourd : seulement sa pièce principale (ses
#   branches s'écartent, _bend_into_ground) ;
# - arbre léger (noisetier, petits arbres) : ses feuilles s'écrasent de LEAF_SQUASH au plus, puis le portent, selon
#   combien il y en a dessous (la médiane des feuilles de chaque tranche : quelques feuilles seules ne le portent pas) ;
# - la ligne d'appui la plus basse sous son centre de masse (il bascule jusqu'à toucher de part et d'autre), pente au plus
#   REST_MAX_SLOPE ; deux passes pour corriger la rotation, puis plus aucun point de bois dans le sol.
const REST_WOOD_STEP := 0.25
const REST_MAX_SLOPE := 1.8
const THIN_WOOD := 0.02
const THIN_GIVE := 0.06
const REST_PASSES := 3
static var _leaf_points: Dictionary = {}

# Centres des triangles de feuilles d'un modèle (repère du modèle), par surface ; gardés.
static func _leaf_centers(kind: int, size: int, form: int) -> Dictionary:
	var key := "%d_%d_%d" % [kind, size, form]
	if _leaf_points.has(key):
		return _leaf_points[key]
	var made: Dictionary = TreeParts.skeleton(kind, size, form)
	var full := Trees.mesh(kind, size, false, form)
	var centers := {}
	for surface in range(made.surfaces.size()):
		if not made.surfaces[surface].leaves or surface >= full.get_surface_count():
			continue
		var arrays := MeshArrays.of(full, surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var list := PackedVector3Array()
		list.resize(indices.size() / 3)
		for at in range(0, indices.size() - 2, 3):
			list[at / 3] = (points[indices[at]] + points[indices[at + 1]] + points[indices[at + 2]]) / 3.0
		centers[surface] = list
	_leaf_points[key] = centers
	return centers

# 0.0.8.31 (demande de l'utilisateur : « recouper une branche couchée ne change que le bout coupé » ; mesuré sur 84
# recoupes : le reste bougeait de 12 cm ou plus une fois sur 20, sans toujours avoir perdu un appui) : keep_if_held : le
# morceau garde exactement sa pose s'il tient encore (il devrait bouger de moins de REST_KEEP_HEIGHT et tourner de moins
# de REST_KEEP_SLOPE) ; il ne se repose que s'il a vraiment perdu un appui (il ne reste jamais en l'air).
const REST_KEEP_HEIGHT := 0.05
const REST_KEEP_SLOPE := 0.05

func _rest_rigid(node: Node3D, keep_if_held := false) -> void:
	# 0.1.2.2 (#427) : ni un morceau ramassé, qui disparaît à la fin de l'image.
	if not is_instance_valid(node) or node.is_queued_for_deletion() or node.get_node_or_null("Modele") == null:
		return
	_leave_series(node)
	var kind := int(node.get_meta("kind", 0))
	var size := int(node.get_meta("size", 3))
	var form := int(node.get_meta("form", 0))
	var part := int(node.get_meta("part", 0))
	var cuts := _cuts_of(node)
	var made: Dictionary = TreeParts.skeleton(kind, size, form)
	var pieces: Array = made.pieces
	var assigned: Dictionary = TreeParts.assignment(kind, size, form, cuts)
	var spans: Dictionary = assigned.ranges[part]
	var main := TreeParts.main_span(kind, size, form, cuts, part)
	if main.is_empty():
		return
	var light := _light_tree(node)
	var scale := node.scale.x
	var main_piece: Dictionary = pieces[main[0]]
	# 0.0.8.23 : ses feuilles tombées (R) ne le portent plus.
	var leaf_centers := _leaf_centers(kind, size, form) if light and not _stripped(node) else {}
	for attempt in range(REST_PASSES):
		var place := _model_of(node)
		var anchor: Vector3 = place * (main_piece.start + main_piece.direction * float(main[1]))
		var along: Vector3 = place.basis * (main_piece.direction as Vector3)
		along.y = 0.0
		if along.length() < 0.05:
			return
		along = along.normalized()
		# Chantier d'optimisation (après 0.0.8.89) : chronomètres « pose_rigide_… » (sol, bois, feuilles, ligne d'appui ;
		# seulement pendant une mesure).
		var part_at := Time.get_ticks_usec() if perf_on else 0
		var heights := _ground_grid(node)
		if perf_on:
			part_at = _perf_next("pose_rigide_sol", part_at)
		# Contraintes par tranche le long du morceau : de combien chaque tranche doit monter (bois : le plus ; feuilles :
		# la médiane), et le centre de masse (bois).
		var wood := {}
		var main_wood := {}
		var leaves := {}
		var mass := 0.0
		var mass_x := 0.0
		for number in spans:
			if not light and number != int(main[0]):
				continue
			var is_main: bool = number == int(main[0])
			var piece: Dictionary = pieces[number]
			var span: Vector2 = spans[number]
			var steps := maxi(1, ceili((span.y - span.x) * scale / REST_WOOD_STEP))
			for step in range(steps + 1):
				var t := lerpf(span.x, span.y, float(step) / steps)
				var radius := true_thickness_at(piece, t) * scale * 0.5
				var p: Vector3 = place * (piece.start + piece.direction * t)
				var x := (p - anchor).dot(along)
				var give := THIN_GIVE if radius * 2.0 < THIN_WOOD else 0.0
				var need: float = _grid_height(heights, p) - (p.y - radius) - give
				var bin := roundi(x / REST_WOOD_STEP)
				wood[bin] = maxf(float(wood.get(bin, -INF)), need)
				if is_main:
					main_wood[bin] = maxf(float(main_wood.get(bin, -INF)), need)
				var weight := radius * radius * (span.y - span.x) * scale / steps
				mass += weight
				mass_x += weight * x
		if perf_on:
			part_at = _perf_next("pose_rigide_bois", part_at)
		if light:
			for surface in leaf_centers:
				var of: PackedInt32Array = assigned.parts[surface]
				var list: PackedVector3Array = leaf_centers[surface]
				for at in range(0, list.size(), 2):
					if of[at] != part:
						continue
					var p: Vector3 = place * list[at]
					var bin := roundi((p - anchor).dot(along) / REST_WOOD_STEP)
					if not leaves.has(bin):
						leaves[bin] = []
					leaves[bin].append(_grid_height(heights, p) - p.y - LEAF_SQUASH)
		var needs := {}
		for bin in wood:
			needs[bin] = wood[bin]
		for bin in leaves:
			var list: Array = leaves[bin]
			list.sort()
			var middle: float = list[list.size() / 2]
			needs[bin] = maxf(float(needs.get(bin, -INF)), middle)
		if needs.is_empty() or main_wood.is_empty() or mass <= 0.0:
			return
		var center_x := mass_x / mass
		var all_points := []
		for bin in needs:
			all_points.append(Vector2(bin * REST_WOOD_STEP, needs[bin]))
		var main_points := []
		for bin in main_wood:
			main_points.append(Vector2(bin * REST_WOOD_STEP, main_wood[bin]))
		if perf_on:
			part_at = _perf_next("pose_rigide_feuilles", part_at)
		# Sa pièce principale seule suit le sol, quelle que soit la pente ; ses branches et ses feuilles ne la font pencher
		# que de LIGHT_MAX_SLOPE de plus (au-delà, sous son poids, elles plient : _bend_into_ground).
		# 0.0.8.92 : arbre lourd : ses seules contraintes sont celles de sa pièce principale (mêmes points, même ordre) :
		# la même ligne, cherchée une seule fois.
		var on_wood := _support_line(main_points, center_x)
		var best := _support_line(all_points, center_x) if light else on_wood
		if perf_on:
			_perf("pose_rigide_ligne", part_at)
		var clamped := clampf(best.y, on_wood.y - LIGHT_MAX_SLOPE, on_wood.y + LIGHT_MAX_SLOPE)
		if not is_equal_approx(clamped, best.y):
			var lowest := -INF
			for point in main_points:
				lowest = maxf(lowest, point.y - clamped * point.x)
			best = Vector2(lowest, clamped)
		if keep_if_held and attempt == 0 and absf(best.x) < REST_KEEP_HEIGHT and absf(best.y) < REST_KEEP_SLOPE:
			return
		if absf(best.x) < 0.003 and absf(best.y) < 0.002:
			break
		# Bascule autour d'un axe horizontal en travers du morceau, par son point d'ancrage ; puis la hauteur.
		var hinge := Vector3.UP.cross(along).normalized()
		var angle := atan(best.y)
		var turn := Basis(hinge, angle)
		if (turn * along).y * best.y < 0.0:
			turn = Basis(hinge, -angle)
		if absf(best.y) > 0.0005:
			node.global_transform = Transform3D(turn, anchor - turn * anchor) * node.global_transform
		node.global_position.y += best.x

# Ligne d'appui (hauteur à x = 0, pente) au-dessus de toutes les contraintes (x : le long du morceau, y : de combien il
# doit monter là), la plus basse sous le centre de masse ; pente au plus REST_MAX_SLOPE.
static func _support_line(points: Array, center_x: float) -> Vector2:
	var best := Vector2(INF, 0.0)
	var best_score := INF
	# 0.0.8.92 (même ligne trouvée, bien moins de calculs : toutes les lignes × tous les points à chaque passe) : les
	# lignes sont essayées dans le même ordre (à plat par chaque point, puis par chaque paire), mais une ligne qui ne
	# ferait pas mieux que la meilleure déjà trouvée n'est plus comparée aux points, et les points les plus hauts
	# (ceux qui écartent le plus de lignes) sont comparés d'abord.
	var highest_first := points.duplicate()
	highest_first.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y > b.y)
	for i in range(points.size()):
		var first: Vector2 = points[i]
		for j in range(i, points.size()):
			var line := Vector2(first.y, 0.0)
			if j > i:
				var second: Vector2 = points[j]
				if absf(second.x - first.x) < 0.01:
					continue
				var slope := clampf((second.y - first.y) / (second.x - first.x), -REST_MAX_SLOPE, REST_MAX_SLOPE)
				line = Vector2(first.y - slope * first.x, slope)
			var score: float = line.x + line.y * center_x
			if not (score < best_score):
				continue
			var above := true
			for point: Vector2 in highest_first:
				if point.y > line.x + line.y * point.x + 0.002:
					above = false
					break
			if not above:
				continue
			best_score = score
			best = line
	if best.x == INF:
		var highest := -INF
		for point in points:
			highest = maxf(highest, point.y)
		best = Vector2(highest, 0.0)
	return best

# 0.0.7.15 (test d'endurance : morceau couché en l'air après une coupe, il reposait sur des branches parties avec l'autre
# morceau) : un morceau couché se repose après chaque coupe, comme un objet rigide : il descend jusqu'à toucher (tronc,
# branches ; feuilles un peu écrasées ; arbre lourd : ses branches plient davantage), puis bascule autour de ce point
# jusqu'à ce que l'autre côté touche aussi. 0.0.8.22 : remplacé par _rest_rigid (gardé pour les arbres d'avant).
const SETTLE_MAX_TILT := 0.35
const LIGHT_MAX_SLOPE := 0.36

func _settle(node: Node3D) -> void:
	_leave_series(node)
	var detail: MeshInstance3D = node.get_node_or_null("Modele/Detail")
	if detail == null or detail.mesh == null:
		return
	var kind := int(node.get_meta("kind", 0))
	var size := int(node.get_meta("size", 3))
	var form := int(node.get_meta("form", 0))
	var light := _light_tree(node)
	var leaves := Trees.material(kind, "leaves")
	var main := TreeParts.main_span(kind, size, form, _cuts_of(node), int(node.get_meta("part", 0)))
	var model: Node3D = node.get_node("Modele")
	var axis_start := Vector3.ZERO
	var axis_dir := Vector3.UP
	var axis_radius := 0.1
	if not main.is_empty():
		var piece: Dictionary = TreeParts.skeleton(kind, size, form).pieces[main[0]]
		axis_start = piece.start
		axis_dir = piece.direction
		axis_radius = TreeParts.true_thickness(piece, (float(main[1]) + float(main[2])) * 0.5) * 0.5 + 0.05
	var heights := _ground_grid(node)
	var place: Transform3D = detail.global_transform
	var points := []
	for surface in range(detail.mesh.get_surface_count()):
		var is_leaf: bool = detail.mesh.surface_get_material(surface) == leaves
		if is_leaf and not light:
			continue
		var vertices: PackedVector3Array = MeshArrays.of(detail.mesh, surface)[Mesh.ARRAY_VERTEX]
		for index in range(0, vertices.size(), 2):
			var local: Vector3 = model.transform * vertices[index]
			var on_axis := (local - axis_start).length() if axis_dir == Vector3.ZERO else (local - axis_start - axis_dir * (local - axis_start).dot(axis_dir)).length()
			var trunk_point: bool = not is_leaf and on_axis <= axis_radius
			if not light and not trunk_point:
				continue
			var allow := LEAF_SQUASH if is_leaf else (0.02 if trunk_point else 0.05)
			var at: Vector3 = place * vertices[index]
			points.append([at, at.y - _grid_height(heights, at) + allow, trunk_point])
	if points.is_empty():
		return
	# Comme à la chute (_rest_pose) : le bout lourd (début de sa pièce principale : le bout coupé ou le pied) se pose sur
	# le sol (tronc seulement) ; le morceau ne penche qu'autant que ses appuis plus loin l'exigent (léger : branches et
	# feuilles ; lourd : son tronc seulement, ses branches plient), au plus SETTLE_MAX_TILT.
	var along := (node.global_basis * axis_dir)
	along.y = 0.0
	along = along.normalized() if along.length() > 0.05 else Vector3.FORWARD
	var anchor_world: Vector3 = node.global_transform * (model.transform * (axis_start + axis_dir * (float(main[1]) if not main.is_empty() else 0.0)))
	var lift := -INF
	for point in points:
		if point[2] and ((point[0] as Vector3) - anchor_world).dot(along) < 0.5:
			lift = maxf(lift, -float(point[1]))
	if lift == -INF:
		for point in points:
			lift = maxf(lift, -float(point[1]))
	var slope := -SETTLE_MAX_TILT
	for point in points:
		var x: float = ((point[0] as Vector3) - anchor_world).dot(along)
		if x > 0.3:
			slope = maxf(slope, (-float(point[1]) - lift) / x)
	# Pente finale (la sienne plus le changement) au plus SETTLE_MAX_TILT dans un sens ou dans l'autre.
	var axis_world: Vector3 = node.global_basis * axis_dir
	var current := axis_world.y / maxf(Vector2(axis_world.x, axis_world.z).length(), 0.05)
	slope = clampf(current + slope, -SETTLE_MAX_TILT, SETTLE_MAX_TILT) - current
	# Pente : rotation autour d'un axe horizontal en travers du morceau, au bout lourd ; puis la hauteur.
	var tilt := atan(absf(slope))
	var hinge := Vector3.UP.cross(along).normalized()
	var turn := Basis(hinge, tilt)
	if (turn * along).y * slope < 0.0:
		turn = Basis(hinge, -tilt)
	if absf(slope) > 0.0005:
		node.global_transform = Transform3D(turn, anchor_world - turn * anchor_world) * node.global_transform
	node.global_position.y += lift

# Arbre léger : noisetier ou plus petite taille (ses fines branches le portent).
func _light_tree(tree: Node3D) -> bool:
	return int(tree.get_meta("kind", 0)) == Trees.HAZEL or int(tree.get_meta("size", 3)) <= 1

# Appuis des branches d'un arbre léger couché : pour chaque tranche de 30 cm le long de la chute, la hauteur où doit être
# l'axe pour qu'aucune branche ne rentre dans le sol (feuilles : LEAF_SQUASH de plus, elles s'écrasent).
const LEAF_SQUASH := 0.12

func _branch_supports(tree: Node3D, axis: Vector3, upright: Basis, base: Vector3, direction: Vector3) -> Array:
	_leave_series(tree)
	var model: Node3D = tree.get_node_or_null("Modele")
	var detail: MeshInstance3D = tree.get_node_or_null("Modele/Detail")
	if model == null or detail == null or detail.mesh == null:
		return []
	var lying := Basis(axis, PI * 0.5) * upright
	# 0.0.8.22 : la grille du sol sous la place où il sera couché (pas sous sa pose actuelle).
	var heights := _ground_grid(tree, Transform3D(lying, base) * (model.transform * detail.mesh.get_aabb()))
	var leaves := Trees.material(int(tree.get_meta("kind", 0)), "leaves")
	var bins := {}
	for surface in range(detail.mesh.get_surface_count()):
		var squash := LEAF_SQUASH if detail.mesh.surface_get_material(surface) == leaves else 0.02
		var points: PackedVector3Array = MeshArrays.of(detail.mesh, surface)[Mesh.ARRAY_VERTEX]
		for index in range(0, points.size(), 2):
			var offset: Vector3 = lying * (model.transform * points[index])
			var along := offset.dot(direction)
			var need: float = _grid_height(heights, base + Vector3(offset.x, 0.0, offset.z)) - offset.y - squash
			var bin := roundi(along / 0.3)
			if not bins.has(bin) or need > bins[bin]:
				bins[bin] = need
	var supports := []
	for bin in bins:
		supports.append(Vector2(bin * 0.3, bins[bin]))
	return supports

func _bend_into_ground(tree: Node3D, direction: Vector3) -> void:
	_leave_series(tree)
	var model: Node3D = tree.get_node_or_null("Modele")
	if model == null:
		return
	var to_world := tree.global_transform * model.transform
	var to_local := to_world.affine_inverse()
	var base := tree.global_position
	var heights := _ground_grid(tree)
	# 0.0.7.15 : arbre lourd : les branches du dessous s'écartent nettement sur les côtés (léger : à peine).
	var spread := 0.15 if _light_tree(tree) else 0.6
	var spread_max := 0.1 if _light_tree(tree) else 0.6
	var push := func(point: Vector3) -> Vector3:
		var world_point: Vector3 = to_world * point
		var ground: float = _grid_top(heights, world_point) + 0.04
		if world_point.y >= ground:
			return point
		var sink := ground - world_point.y
		var side := world_point - base
		side -= direction * side.dot(direction)
		side.y = 0.0
		world_point.y = ground
		if side.length() > 0.01:
			world_point += side.normalized() * minf(sink * spread, spread_max)
			# 0.0.8.33 (mesuré : arbre lourd tombé en travers d'une pente, 9 à 27 % de son bois de 14 à 17 cm dans le sol) :
			# écarté sur le côté, le point peut se retrouver sous la pente : remis au-dessus du sol là où il arrive.
			world_point.y = maxf(world_point.y, _grid_top(heights, world_point) + 0.04)
		return to_local * world_point
	# 0.0.8.92 (à-coup de la pose : chaque point du modèle passait par « push », 8 000 à 14 000 appels) : même calcul,
	# écrit sur place ; tous les points sont d'abord placés dans le monde en une fois, et un point au-dessus du plus haut
	# coin de sa case du sol (donc au-dessus du sol : il ne bouge pas) n'est plus calculé. « tops » : ce plus haut coin
	# par case, NAN tant qu'il n'a pas servi.
	var columns: int = heights.columns
	var rows: int = heights.rows
	var origin: Vector2 = heights.origin
	var values: PackedFloat32Array = heights.values
	var tops := PackedFloat32Array()
	tops.resize(columns * rows)
	tops.fill(NAN)
	for part in ["Detail", "Loin"]:
		var shown: MeshInstance3D = model.get_node_or_null(part)
		# 0.0.8.92 : le modèle de loin d'un morceau coupé est caché pour toujours (_show_part) : il n'est plus plié.
		if shown == null or shown.mesh == null or not shown.visible:
			continue
		var bent := ArrayMesh.new()
		for surface in range(shown.mesh.get_surface_count()):
			# 0.0.8.91 : points gardés (plus de relecture dans la carte graphique) ; copiés avant d'être déplacés (ils sont
			# partagés avec le modèle d'origine) ; le modèle plié garde les siens, les autres tableaux restent en commun.
			var arrays: Array = MeshArrays.of(shown.mesh, surface)
			var points: PackedVector3Array = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
			var placed: PackedVector3Array = to_world * points
			for index in range(points.size()):
				var world_point := placed[index]
				var local: Vector2 = (Vector2(world_point.x, world_point.z) - origin) / 0.5
				var column := clampi(floori(local.x), 0, columns - 2)
				var row := clampi(floori(local.y), 0, rows - 2)
				var cell := row * columns + column
				var high := tops[cell]
				if is_nan(high):
					high = maxf(maxf(_grid_value(heights, values, cell), _grid_value(heights, values, cell + 1)), maxf(_grid_value(heights, values, cell + columns), _grid_value(heights, values, cell + columns + 1)))
					tops[cell] = high
				if world_point.y >= high + 0.04:
					continue
				var a := values[cell]
				var b := values[cell + 1]
				var c := values[cell + columns]
				var d := values[cell + columns + 1]
				var ground := high
				if high - minf(minf(a, b), minf(c, d)) <= GRID_STEEP:
					var fx := clampf(local.x - column, 0.0, 1.0)
					var fz := clampf(local.y - row, 0.0, 1.0)
					ground = lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fz)
				ground += 0.04
				if world_point.y >= ground:
					continue
				var sink := ground - world_point.y
				var side := world_point - base
				side -= direction * side.dot(direction)
				side.y = 0.0
				world_point.y = ground
				if side.length() > 0.01:
					world_point += side.normalized() * minf(sink * spread, spread_max)
					# Le sol là où il arrive (comme _grid_top, sur place) : rien à calculer s'il est déjà au-dessus du plus
					# haut coin de cette case.
					local = (Vector2(world_point.x, world_point.z) - origin) / 0.5
					column = clampi(floori(local.x), 0, columns - 2)
					row = clampi(floori(local.y), 0, rows - 2)
					cell = row * columns + column
					high = tops[cell]
					if is_nan(high):
						high = maxf(maxf(_grid_value(heights, values, cell), _grid_value(heights, values, cell + 1)), maxf(_grid_value(heights, values, cell + columns), _grid_value(heights, values, cell + columns + 1)))
						tops[cell] = high
					if world_point.y < high + 0.04:
						a = values[cell]
						b = values[cell + 1]
						c = values[cell + columns]
						d = values[cell + columns + 1]
						ground = high
						if high - minf(minf(a, b), minf(c, d)) <= GRID_STEEP:
							ground = lerpf(lerpf(a, b, clampf(local.x - column, 0.0, 1.0)), lerpf(c, d, clampf(local.x - column, 0.0, 1.0)), clampf(local.y - row, 0.0, 1.0))
						world_point.y = maxf(world_point.y, ground + 0.04)
				points[index] = to_local * world_point
			arrays[Mesh.ARRAY_VERTEX] = points
			bent.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			MeshArrays.keep(bent, arrays)
			bent.surface_set_material(surface, shown.mesh.surface_get_material(surface))
		shown.mesh = bent
	_part_shadow(tree, not _tree_is_lying(tree))
	# Fruits : déplacés comme les branches qui les portent.
	var kind := int(tree.get_meta("kind", 0))
	var spots := Trees.fruit_spots(kind, int(tree.get_meta("size", 3)), int(tree.get_meta("form", 0)))
	if not spots.is_empty():
		var moved := []
		for spot in spots:
			moved.append([push.call(spot[0]), spot[1], spot[2], spot[3]])
		tree.set_meta("fruit_spots", moved)
		# 0.0.7.9 : morceau d'arbre coupé : seulement les fruits de ce morceau.
		var hidden: Array = picked_fruits.get(str(tree.get_meta("id", "")), []).duplicate()
		if tree.has_meta("range"):
			var part: Array = tree.get_meta("range")
			for number in range(spots.size()):
				if spots[number][0].y < float(part[0]) or spots[number][0].y >= float(part[1]):
					hidden.append(number)
		# 0.0.7.12 : fruits des autres morceaux (branches et tiges coupées).
		hidden += _part_hidden_fruits(tree)
		tree.set_meta("fruit_hidden", hidden)
		Trees.apply_picked(tree, hidden)

# Hauteurs du sol sous l'arbre couché, tous les 50 cm (peu de calculs, même pour un grand arbre).
# Hauteur du sol tous les 50 cm sous un arbre couché ou un morceau. 0.0.8.22 (à-coups quand un morceau se pose : la
# grille couvrait ± la hauteur de tout l'arbre autour de son pied, 1 400 à 6 000 mesures du sol, 2 ou 3 fois par pose) :
# seulement sous le morceau (sa boîte dans le monde, ou « area »), plus GROUND_GRID_MARGIN.
const GROUND_GRID_MARGIN := 1.0

func _ground_grid(tree: Node3D, area: AABB = AABB()) -> Dictionary:
	var box := area if area.size != Vector3.ZERO else _world_box(tree)
	var center := tree.global_position
	if box.size == Vector3.ZERO:
		var reach := _tree_length(tree) + 3.0
		box = AABB(center - Vector3(reach, 0.0, reach), Vector3(reach * 2.0, 0.0, reach * 2.0))
	# 0.0.8.33 (mesuré : une branche de pin tombée sur un gros rocher finissait dedans, jusqu'à 4,2 m) : le sol est cherché
	# depuis le dessus du morceau (sa boîte), plus depuis l'origine de son nœud, qui
	# peut être plusieurs mètres sous lui (une branche garde l'origine de son arbre) : un rocher sous lui n'était pas vu.
	var level := box.position.y + box.size.y if box.size.y > 0.0 else center.y
	# Le rayon part de 9 m au-dessus du morceau (un grand rocher fait jusqu'à 8 m : parti de dedans, le rayon ne le
	# voyait pas) et descend jusqu'à 10 m sous sa boîte.
	var reach_down := box.size.y + 10.0
	var origin := Vector2(box.position.x - GROUND_GRID_MARGIN, box.position.z - GROUND_GRID_MARGIN)
	var columns := int(ceil((box.size.x + GROUND_GRID_MARGIN * 2.0) / 0.5)) + 2
	var rows := int(ceil((box.size.z + GROUND_GRID_MARGIN * 2.0) / 0.5)) + 2
	# 0.0.8.92 (à-coup de la pose : 300 à 1 200 rayons par grille, 2 à 4 grilles par pose, alors qu'un arbre lourd ne
	# regarde le sol que sous son tronc) : chaque hauteur n'est mesurée que lorsqu'elle est demandée (_grid_value), au
	# même point et de la même façon : mêmes valeurs, bien moins de rayons. Une case pas encore mesurée vaut NAN.
	var values := PackedFloat32Array()
	values.resize(columns * rows)
	values.fill(NAN)
	return {"origin": origin, "step": 0.5, "columns": columns, "rows": rows, "values": values, "arbre": tree, "niveau": level,
			"haut": 9.0 if box.size.y > 0.0 else 6.0, "bas": reach_down}

# Hauteur du sol au point « index » de la grille : mesurée à la première demande, puis gardée (0.0.8.92).
func _grid_value(grid: Dictionary, values: PackedFloat32Array, index: int) -> float:
	var value := values[index]
	if is_nan(value):
		var columns: int = grid.columns
		var at: Vector2 = grid.origin + Vector2(index % columns, index / columns) * 0.5
		values[index] = _ground_at(Vector3(at.x, grid.niveau, at.y), grid.arbre, grid.haut, grid.bas)
		value = values[index]
	return value

# Boîte (monde) du modèle détaillé d'un arbre ou d'un morceau ; vide sans modèle.
func _world_box(tree: Node3D) -> AABB:
	var detail: MeshInstance3D = tree.get_node_or_null("Modele/Detail")
	if detail == null or detail.mesh == null:
		return AABB()
	return detail.global_transform * detail.mesh.get_aabb()

# 0.0.8.33 (mesuré : 1 à 2 % du bois d'un grand arbre tombé vers l'amont restait jusqu'à 60 cm dans le sol, au bord
# d'un relief vif) : comme _grid_height, mais dans une case raide (plus de GRID_STEEP m entre ses coins : bord de
# talus, rocher) c'est son coin le plus haut. Un point remonté au-dessus du sol (_bend_into_ground) n'y reste jamais.
const GRID_STEEP := 0.25

func _grid_top(grid: Dictionary, point: Vector3) -> float:
	var columns: int = grid.columns
	var rows: int = grid.rows
	var local: Vector2 = (Vector2(point.x, point.z) - grid.origin) / grid.step
	var column := clampi(floori(local.x), 0, columns - 2)
	var row := clampi(floori(local.y), 0, rows - 2)
	var values: PackedFloat32Array = grid.values
	var a := _grid_value(grid, values, row * columns + column)
	var b := _grid_value(grid, values, row * columns + column + 1)
	var c := _grid_value(grid, values, (row + 1) * columns + column)
	var d := _grid_value(grid, values, (row + 1) * columns + column + 1)
	var high := maxf(maxf(a, b), maxf(c, d))
	if high - minf(minf(a, b), minf(c, d)) > GRID_STEEP:
		return high
	var fx := clampf(local.x - column, 0.0, 1.0)
	var fz := clampf(local.y - row, 0.0, 1.0)
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fz)

func _grid_height(grid: Dictionary, point: Vector3) -> float:
	var columns: int = grid.columns
	var rows: int = grid.rows
	var local: Vector2 = (Vector2(point.x, point.z) - grid.origin) / grid.step
	var column := clampi(floori(local.x), 0, columns - 2)
	var row := clampi(floori(local.y), 0, rows - 2)
	var fx := clampf(local.x - column, 0.0, 1.0)
	var fz := clampf(local.y - row, 0.0, 1.0)
	var values: PackedFloat32Array = grid.values
	var top := lerpf(_grid_value(grid, values, row * columns + column), _grid_value(grid, values, row * columns + column + 1), fx)
	var bottom := lerpf(_grid_value(grid, values, (row + 1) * columns + column), _grid_value(grid, values, (row + 1) * columns + column + 1), fx)
	return lerpf(top, bottom, fz)

# Arbre déjà tombé (monde rouvert, colonne revue) : couché tout de suite à sa place.
func _restore_fallen(tree: Node3D) -> void:
	var saved: Dictionary = fallen_trees.get(str(tree.get_meta("id", "")), {})
	if saved.is_empty():
		return
	var direction := Vector3(float(saved.direction[0]), 0.0, float(saved.direction[1])).normalized()
	if direction.length() < 0.5:
		direction = Vector3.FORWARD
	var axis := Vector3.UP.cross(direction).normalized()
	tree.set_meta("upright", tree.global_basis)
	var angle := float(saved.get("angle", PI * 0.5))
	tree.set_meta("lie_angle", angle)
	var base: Variant = saved.get("base")
	if base is Array and base.size() == 9:
		# 0.0.8.33 : sa pose exacte (posé sur ses appuis, _rest_rigid).
		tree.global_basis = Basis(Vector3(float(base[0]), float(base[1]), float(base[2])), Vector3(float(base[3]), float(base[4]), float(base[5])), Vector3(float(base[6]), float(base[7]), float(base[8])))
	else:
		tree.global_basis = Basis(axis, angle) * tree.global_basis
	if saved.has("position"):
		tree.global_position = Vector3(float(saved.position[0]), float(saved.position[1]), float(saved.position[2]))
	else:
		tree.global_position += Vector3.UP * _tree_lift(tree)
	tree.set_meta("lie_base", tree.global_position)
	_piece_collision(tree, _tree_range(tree))
	_bend_into_ground(tree, direction)

# 0.0.7.9 (demande de l'utilisateur) : couper un arbre couché EN DEUX, à l'endroit visé (plan à travers le tronc, à cette
# hauteur du modèle). Chaque morceau garde sa vraie forme et sa taille. Un morceau sans feuilles (bois nu) devient aussitôt
# un tronc ou une branche au sol, à ses dimensions exactes (dessinés en série : léger) ; un morceau avec branches et
# feuilles reste couché à sa place, avec sa forme, et peut être recoupé. Sauvegarde : fallen_trees[id].cuts (hauteurs des
# coupes) et .bois (morceaux déjà devenus du bois) ; les troncs au sol sont des objets au sol comme les autres.
func _tree_range(tree: Node3D) -> Array:
	return tree.get_meta("range", [-1.0, Trees.top(int(tree.get_meta("kind", 0)), int(tree.get_meta("size", 3)), int(tree.get_meta("form", 0))) + 1.0])

func cut_tree(tree: Node3D, at_world: Vector3) -> void:
	_leave_series(tree)
	var id := str(tree.get_meta("id", ""))
	var kind := int(tree.get_meta("kind", 0))
	var size := int(tree.get_meta("size", 3))
	var form := int(tree.get_meta("form", 0))
	var model: Node3D = tree.get_node_or_null("Modele")
	var to_world: Transform3D = tree.global_transform * (model.transform if model != null else Transform3D.IDENTITY)
	var span := _tree_range(tree)
	var height: float = (to_world.affine_inverse() * at_world).y
	if height <= span[0] + 0.08 or height >= span[1] - 0.08:
		_notify("Trop près du bout pour être coupé là.")
		return
	height = snappedf(height, 0.001)
	var saved: Dictionary = fallen_trees.get(id, {})
	var cuts: Array = saved.get("cuts", [])
	cuts.append(height)
	cuts.sort()
	saved.cuts = cuts
	fallen_trees[id] = saved
	objects_dirty = true
	var node_used := false
	var pieces := 0
	for part in [[span[0], height], [height, span[1]]]:
		# 0.0.7.11 : bois nu = presque sans feuilles (quelques rameaux bas ne suffisent plus à garder le tronc entier).
		if Trees.is_bare_wood(kind, size, form, part[0], part[1]):
			_drop_wood_part(tree, part, to_world)
			var wood: Array = saved.get("bois", [])
			wood.append(part)
			saved.bois = wood
			pieces += 1
		elif not node_used:
			_show_range(tree, part)
			node_used = true
		else:
			_piece_copy(tree, part)
	if not node_used:
		# Ce morceau n'existe plus que sous forme de bois au sol.
		var column: Vector2i = tree.get_meta("column", Vector2i(999999, 0))
		if column_objects.has(column):
			column_objects[column].erase(tree)
		tree.queue_free()
		# Plus aucun morceau feuillu de cet arbre : il est entièrement coupé.
		var bounds: Array = [-1.0] + cuts + [Trees.top(kind, size, form) + 1.0]
		var wood: Array = saved.get("bois", [])
		var left := false
		for index in range(bounds.size() - 1):
			if not wood.any(func(done): return absf(float(done[0]) - float(bounds[index])) < 0.002 and absf(float(done[1]) - float(bounds[index + 1])) < 0.002):
				left = true
		if not left:
			cut_trees[id] = true
			fallen_trees.erase(id)
	_impact_sound(at_world)
	show_choice("Coupé en deux" + (" : bois au sol, à ramasser avec R" if pieces > 0 else ""))

# Morceau de bois nu : un tronc (4 cm d'épaisseur et plus) ou une branche, à ses dimensions exactes, posé à sa place.
func _drop_wood_part(tree: Node3D, part: Array, to_world: Transform3D) -> void:
	var kind := int(tree.get_meta("kind", 0))
	var lo := maxf(float(part[0]), 0.0)
	var hi := minf(float(part[1]), Trees.top(kind, int(tree.get_meta("size", 3)), int(tree.get_meta("form", 0))))
	var scale := tree.scale.x
	var middle := (lo + hi) * 0.5
	# Ses deux vraies épaisseurs (à un cinquième de chaque bout, hors évasement des racines) : gros bout et petit bout ;
	# poids selon leur moyenne.
	var near_end := (hi - lo) * 0.2
	var size := int(tree.get_meta("size", 3))
	var form := int(tree.get_meta("form", 0))
	# 0.0.7.11 : gros bout jamais mesuré sous 30 cm (l'évasement des racines doublait l'épaisseur), comme pour abattre.
	var base_thick := Trees.wood_thickness(kind, size, form, Vector3(0.0, clampf(maxf(lo + near_end, 0.3), lo, hi), 0.0)) * scale
	var end_thick := Trees.wood_thickness(kind, size, form, Vector3(0.0, hi - near_end, 0.0)) * scale
	var thickness := maxf(base_thick, end_thick)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(tree.get_meta("id", "")) + str(part))
	var piece := Inventory.wood_piece("tronc" if thickness >= 0.04 else "branche", kind, (base_thick + end_thick) * 50.0, (hi - lo) * scale, rng, Inventory.tree_wood(str(tree.get_meta("id", "")), kind))
	piece.epaisseur = snappedf(thickness * 100.0, 0.1)
	piece.fin = snappedf(minf(base_thick, end_thick) * 100.0, 0.1)
	var along: Vector3 = (to_world.basis * Vector3.UP).normalized()
	piece.rotation = atan2(along.x, along.z)
	var spot: Vector3 = to_world * Vector3(0.0, middle, 0.0)
	ground.drop(piece, spot + Vector3.UP * 0.2, spot, _ground_at.bind(tree), 0.0)

# N'affiche que le morceau [lo, hi] de cet arbre (modèle découpé, branches au-dessus du sol, collision à sa mesure).
func _show_range(tree: Node3D, part: Array) -> void:
	_leave_series(tree)
	var kind := int(tree.get_meta("kind", 0))
	var size := int(tree.get_meta("size", 3))
	var form := int(tree.get_meta("form", 0))
	tree.set_meta("range", part)
	var model: Node3D = tree.get_node_or_null("Modele")
	if model == null:
		return
	var detail: MeshInstance3D = model.get_node_or_null("Detail")
	var cut_mesh := Trees.mesh_range(kind, size, form, float(part[0]), float(part[1]))
	if detail != null:
		detail.mesh = cut_mesh
		Trees.own_shadow(model)
	var far: Node3D = model.get_node_or_null("Loin")
	if far != null:
		far.visible = false
	# 0.0.7.11 : faces coupées en bois clair aux deux bouts du morceau (tronc, tiges et branches tranchés).
	for old in model.get_children():
		if old.name.begins_with("Coupe"):
			model.remove_child(old)
			old.queue_free()
	var top := Trees.top(kind, size, form)
	for height in [float(part[0]), float(part[1])]:
		if height <= 0.0 or height >= top:
			continue
		var face := MeshInstance3D.new()
		face.name = "Coupe"
		face.mesh = Trees.cut_faces(kind, size, form, height)
		face.visibility_range_end = Trees.detail_end
		model.add_child(face)
	_piece_collision(tree, part)
	# Fente visible : chaque morceau est décalé de CUT_GAP par coupe avant lui, le long du tronc couché ; 0.0.7.11 : et tourné
	# de CUT_TURN par coupe autour de son bout coupé (en perspective, les feuilles cachaient une simple fente : ouverture en V).
	if not tree.has_meta("lie_base"):
		tree.set_meta("lie_base", tree.global_position)
	if not tree.has_meta("lie_basis"):
		tree.set_meta("lie_basis", tree.global_basis)
	var saved: Dictionary = fallen_trees.get(str(tree.get_meta("id", "")), {})
	# Morceau après morceau, depuis le pied : bout du morceau précédent, fente, puis tour.
	var turned: Basis = tree.get_meta("lie_basis")
	var point: Vector3 = tree.get_meta("lie_base")
	var previous := 0.0
	var cuts: Array = saved.get("cuts", []).duplicate()
	cuts.sort()
	for cut in cuts:
		if float(cut) > float(part[0]) + 0.001:
			break
		point += turned * Vector3(0.0, float(cut) - previous, 0.0) + turned.y.normalized() * CUT_GAP
		turned = Basis(Vector3.UP, CUT_TURN) * turned
		previous = float(cut)
	tree.global_basis = turned
	tree.global_position = point - turned * Vector3(0.0, previous, 0.0)
	var direction := Vector3(float(saved.get("direction", [0.0, -1.0])[0]), 0.0, float(saved.get("direction", [0.0, -1.0])[1])).normalized()
	_bend_into_ground(tree, direction)

# Collisions d'un arbre couché ou d'un morceau [lo, hi] : tronc solide, tige de visée pour couper.
func _piece_collision(tree: Node3D, part: Array) -> void:
	_leave_series(tree)
	var kind := int(tree.get_meta("kind", 0))
	var size := int(tree.get_meta("size", 3))
	var form := int(tree.get_meta("form", 0))
	var model: Node3D = tree.get_node_or_null("Modele")
	if model == null:
		return
	for child in tree.get_children():
		if child is CollisionShape3D or child.name == "Visee":
			tree.remove_child(child)
			child.free()
	# 0.0.7.9 : seul le tronc reste solide (comme l'arbre entier couché) ; une tige invisible le long du morceau sert
	# seulement à viser pour recouper (couche 2, comme les objets au sol) : on passe à travers la couronne.
	var foot := Trees.trunk(kind, size)
	var top := minf(float(part[1]), Trees.top(kind, size, form))
	var low := maxf(float(part[0]), 0.0)
	var trunk_end := minf(top, foot.y)
	if trunk_end - low > 0.05:
		var solid := CylinderShape3D.new()
		solid.radius = foot.x
		solid.height = trunk_end - low
		var collision := CollisionShape3D.new()
		collision.shape = solid
		collision.transform = model.transform * Transform3D(Basis.IDENTITY, Vector3(0.0, (low + trunk_end) * 0.5, 0.0))
		tree.add_child(collision)
	if top - low > 0.05:
		var aim := StaticBody3D.new()
		aim.name = "Visee"
		aim.add_to_group("trees")
		aim.set_meta("arbre", tree)
		aim.collision_layer = 2
		aim.collision_mask = 0
		var stem := CylinderShape3D.new()
		stem.radius = maxf(foot.x, 0.12)
		stem.height = top - low
		var aim_shape := CollisionShape3D.new()
		aim_shape.shape = stem
		aim.add_child(aim_shape)
		aim.transform = model.transform * Transform3D(Basis.IDENTITY, Vector3(0.0, (low + top) * 0.5, 0.0))
		tree.add_child(aim)

# Un deuxième morceau feuillu : un nouvel arbre couché à la même place, qui n'affiche que son morceau.
func _piece_copy(tree: Node3D, part: Array) -> Node3D:
	var copy := Trees.tree_body(int(tree.get_meta("kind", 0)), int(tree.get_meta("size", 3)), false, int(tree.get_meta("form", 0)))
	copy.set_meta("id", tree.get_meta("id", ""))
	copy.set_meta("column", tree.get_meta("column", Vector2i(999999, 0)))
	copy.set_meta("upright", tree.get_meta("upright", tree.global_basis))
	copy.set_meta("lie_angle", tree.get_meta("lie_angle", PI * 0.5))
	copy.set_meta("lie_base", tree.get_meta("lie_base", tree.global_position))
	copy.set_meta("lie_basis", tree.get_meta("lie_basis", tree.global_basis))
	tree.get_parent().add_child(copy)
	copy.global_transform = tree.global_transform
	var column: Vector2i = copy.get_meta("column")
	column_objects[column] = column_objects.get(column, []) + [copy]
	_show_range(copy, part)
	return copy

# Morceaux feuillus encore là après des coupes (monde rouvert) : entre deux coupes, sauf ceux devenus du bois.
func _restore_pieces(tree: Node3D) -> void:
	var saved: Dictionary = fallen_trees.get(str(tree.get_meta("id", "")), {})
	var cuts: Array = saved.get("cuts", [])
	if cuts.is_empty():
		return
	var span := _tree_range(tree)
	var bounds: Array = [span[0]] + cuts + [span[1]]
	var wood: Array = saved.get("bois", [])
	var first := true
	for index in range(bounds.size() - 1):
		var part := [float(bounds[index]), float(bounds[index + 1])]
		if wood.any(func(done): return absf(float(done[0]) - part[0]) < 0.002 and absf(float(done[1]) - part[1]) < 0.002):
			continue
		if first:
			_show_range(tree, part)
			first = false
		else:
			_piece_copy(tree, part)

# Le plus gros bois qu'on coupe : 40 cm à mains nues ; une hache : 80 cm depuis 0.0.8.47 (avant : 1 m ; choix de
# l'utilisateur : les plus gros arbres, taille 5 et gros tilleuls, restent trop gros).
const MAX_AXE_THICKNESS := 0.80
func max_chop_thickness() -> float:
	return MAX_AXE_THICKNESS if tool_speed("bois") > 1.0 else MAX_HAND_THICKNESS

# 0.0.8.47 (demande de l'utilisateur) : au-delà de 40 cm (le plus gros à mains nues), la durée est encore multipliée par
# l'épaisseur / 40 cm : 80 cm à la hache, environ 13 s, plus long que 40 cm à mains nues (10 s). Usure selon la durée.
static func big_wood_factor(thickness: float) -> float:
	return maxf(thickness / MAX_HAND_THICKNESS, 1.0)

func _too_thick_message() -> String:
	return "Trop épais %s : %d cm (%d cm au plus)." % ["pour cette hache" if tool_speed("bois") > 1.0 else "à mains nues", roundi(chop_thickness * 100.0), roundi(max_chop_thickness() * 100.0)]

# 0.0.8.22 (demande de l'utilisateur) : R sur une branche ou une tige de noisetier couchée : elle se défait en ses bois au
# sol, pièce par pièce, et celui qu'on vise vient en main (main choisie, sinon l'autre main ou une poche), s'il n'est pas
# trop lourd ; sinon il reste au sol. 0.0.8.23 : d'abord ses feuilles tombent en tas (_strip_leaves, à ramasser avec R),
# le R suivant la défait ; un arbre abattu aussi (sa bûche reste au sol si elle est trop lourde). Faux si ce n'est pas

# 0.0.8.65 : le morceau de bois couché que cache un tas de feuilles visé (le rayon continue à travers les tas, 1 m au plus).
func _lying_wood_behind(hit: Dictionary) -> Dictionary:
	if not is_instance_valid(player):
		return {}
	var origin: Vector3 = player.camera.global_position
	var toward: Vector3 = (hit.position - origin).normalized()
	var skip: Array[RID] = [player.get_rid()]
	var space := player.get_world_3d().direct_space_state
	for attempt in range(4):
		var query := PhysicsRayQueryParameters3D.create(origin, hit.position + toward * 1.0)
		query.exclude = skip
		var next := space.intersect_ray(query)
		if next.is_empty() or not is_instance_valid(next.get("collider")):
			return {}
		var collider: Node = next.collider
		if collider.is_in_group("ground_items") and ground.index_of(collider) >= 0 and ground.entries[ground.index_of(collider)].item.get("objet", "") == "feuilles":
			skip.append(next.rid)
			continue
		if collider.is_in_group("trees"):
			var node: Node3D = collider.get_meta("arbre", collider)
			if is_instance_valid(node) and node.has_meta("kind") and _tree_is_lying(node):
				return next
		return {}
	return {}
# un morceau couché.
func _pick_lying_wood(hit: Dictionary) -> bool:
	var node: Node3D = hit.collider.get_meta("arbre", hit.collider)
	if not is_instance_valid(node) or not node.has_meta("kind") or not _tree_is_lying(node) or node.has_meta("falling") or _legacy_cut(node):
		return false
	if player.camera.global_position.distance_to(hit.position) > player.break_reach + 0.01:
		_notify("Trop loin : %s m au plus." % str(snappedf(player.break_reach, 0.1)).replace(".", ","))
		return true
	var kind := int(node.get_meta("kind", 0))
	var size := int(node.get_meta("size", 3))
	var form := int(node.get_meta("form", 0))
	var part := int(node.get_meta("part", 0))
	var cuts := _cuts_of(node)
	var id := str(node.get_meta("id", ""))
	if not _stripped(node) and _leaf_triangles(node, part) > 0:
		var fallen := _strip_leaves(node)
		show_choice("%d feuilles tombées : ramassez-les avec R" % fallen)
		_grab_gesture({"objet": "feuilles"}, hit.position)
		return true
	var local: Vector3 = _model_of(node).affine_inverse() * (hit.position as Vector3)
	var aimed := TreeParts.nearest_in_part(kind, size, form, cuts, part, local, 0.8)
	# Un arbre abattu jamais coupé : noté, pour qu'il soit bien fini une fois tout en bois (_all_wood).
	if not tree_cuts.has(id):
		tree_cuts[id] = {"coupes": [], "morceaux": {}, "v": 2}
	# 0.0.9.13 (#347, signalé par l'utilisateur : le bâton disparaissait) : aucune pièce visée de près : la pièce
	# principale vient quand même (avant : tout restait au sol, caché sous le tas de feuilles).
	var aimed_piece := int(aimed.get("piece", -1))
	var kept := _part_to_wood(node, part, aimed_piece if aimed_piece >= 0 else -2)
	_all_wood(id)
	if kept.is_empty():
		show_choice("Bois au sol : à ramasser avec R")
		return true
	var value := Inventory.single(kept[0])
	var result := inventory.add_to_selected(value)
	if result.added == 0:
		ground.drop(kept[0], kept[1], kept[1], _ground_at, 0.0)
		# 0.0.9.13 (#347) : il reste au sol, et on le dit (mains pleines, trop lourd…).
		_notify("%s reste au sol : %s" % [Inventory.item_name(value), _refused_message(result.reason, value)])
		notice_time = 5.0
		return true
	show_choice("%s (%s)" % [Inventory.item_name(value), Inventory.format_weight(Inventory.unit_weight(value))])
	notebook_mark("ramasser")
	_grab_gesture(value, hit.position)
	return true
const TREE_KNOCK := 0.6
const AnimalSpecies = preload("res://scripts/animals/animal_species.gd")
# 0.0.9.6 (#326) : les viandes (laissées par les hostiles, cuites au feu).
const Meat = preload("res://scripts/items/meat.gd")

# 0.0.9.7 (#249) : les arbres debout autour de « at » (pour les oiseaux et la chouette) : pied (« at »), rayon du tronc,
# hauteur où partent les branches, rayon de la couronne. Une requête physique (les arbres proches ont leur corps).
func standing_trees_near(at: Vector3, reach: float) -> Array:
	var found: Array = []
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if space == null:
		return found
	var query := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = reach
	query.shape = ball
	query.transform = Transform3D(Basis.IDENTITY, at)
	query.collide_with_areas = false
	for hit: Dictionary in space.intersect_shape(query, 48):
		var tree := hit.collider as Node3D
		if tree == null or not tree.is_in_group("trees") or not tree.has_meta("kind") or tree.has_meta("falling") or _tree_is_lying(tree):
			continue
		var crown := _tree_hit(tree, tree.global_position, Vector3.FORWARD, 0.0)
		found.append({"at": tree.global_position, "trunk": float(crown.diameter), "branches": float(crown.crown_from), "crown": float(crown.crown_radius)})
	return found
const TREE_BUDGET_USEC := 3000
func _process_tree_queue(budget_usec: int = TREE_BUDGET_USEC) -> void:
	var deadline := Time.get_ticks_usec() + budget_usec
	# Chantier d'optimisation (après 0.0.8.89) : chronomètres « arbres_creer » et « arbres_series » (parts de « arbres_file »).
	var part_at := Time.get_ticks_usec() if perf_on else 0
	while not tree_queue.is_empty() and Time.get_ticks_usec() < deadline:
		var next: Array = tree_queue.pop_front()
		if built_columns.has(next[0]):
			_make_column_tree(next[0], next[1])
	if perf_on:
		part_at = _perf_next("arbres_creer", part_at)
	_rebuild_dirty_series()
	if perf_on:
		_perf("arbres_series", part_at)

func _make_column_tree(column: Vector2i, tree: Dictionary) -> void:
	# 0.0.7.8 : arbre coupé : plus là.
	var id := str(tree.id)
	if cut_trees.has(id):
		return
	# 0.0.7.21 : arbre intact (ni tombé ni coupé) : dessiné en série avec ceux de sa colonne (_rebuild_series).
	var intact: bool = not fallen_trees.has(id) and tree_cuts.get(id, {}).get("coupes", []).is_empty()
	# 0.0.8.4 (#213) : liane récoltée : plus sur le tronc.
	var vine: bool = tree.get("liane", false) == true and vines_taken(id) < Fibers.LIANE_PARTS
	var made := Trees.tree_body(int(tree.espece), int(tree.get("classe", 3)), vine, int(tree.get("forme", 0)), intact)
	made.set_meta("liane", vine)
	made.position = Vector3(tree.x, terrain.height_at(tree.x, tree.z) - 0.05, tree.z)
	made.rotation.y = deg_to_rad(float(tree.rotation))
	made.scale = Vector3.ONE * float(tree.taille)
	made.set_meta("id", tree.id)
	# 0.0.8.7 : liane dont des morceaux ont été pris : plus courte.
	if vine and vines_taken(id) > 0:
		_show_vine(made)
	if picked_fruits.has(id):
		Trees.apply_picked(made, picked_fruits[id])
	made.set_meta("column", column)
	_rocks_parent().add_child(made)
	_column_object(column, made)
	if intact:
		_add_stem_collisions(made)
		series_dirty[column] = true
		return
	_restore_fallen(made)
	_restore_pieces(made)
	_restore_parts(made)

func _rebuild_series(column: Vector2i) -> void:
	series_dirty.erase(column)
	for node in column_series.get(column, []):
		if is_instance_valid(node):
			node.free()
	column_series.erase(column)
	var groups := {}
	for tree in column_objects.get(column, []):
		if not is_instance_valid(tree) or not tree.has_meta("series"):
			continue
		var key := Vector3i(int(tree.get_meta("kind")), int(tree.get_meta("size")), int(tree.get_meta("form")))
		if not groups.has(key):
			groups[key] = []
		var model: Node3D = tree.get_node("Modele")
		groups[key].append(tree.transform * model.transform)
	var made: Array = []
	for key: Vector3i in groups:
		for node in Trees.series_nodes(key.x, key.y, key.z, groups[key]):
			_rocks_parent().add_child(node)
			made.append(node)
	if not made.is_empty():
		column_series[column] = made

func _rebuild_dirty_series() -> void:
	for column: Vector2i in series_dirty.keys():
		_rebuild_series(column)

# L'arbre quitte la série (on le coupe, il tombe) : il reprend ses propres modèles, aussitôt dessinés à la même place.
func _leave_series(tree: Node3D) -> void:
	if not is_instance_valid(tree) or not tree.has_meta("series"):
		return
	tree.remove_meta("series")
	Trees.add_meshes(tree.get_node("Modele"), int(tree.get_meta("kind")), int(tree.get_meta("size")), int(tree.get_meta("form")))
	_rebuild_series(tree.get_meta("column", Vector2i(999999, 0)))

# 0.0.8.49 (demande de l'utilisateur, reste de la physique) : un arbre couché (ou un morceau couché) au-dessus d'une
# colonne où le sol a changé se repose sur ses appuis (_rest_rigid, « keep_if_held » : il ne bouge que s'il a vraiment
# perdu un appui, jamais en l'air) ; sa nouvelle pose est enregistrée.
func _rest_trees_again(column: Vector2i) -> void:
	if not is_inside_tree() or not _near_collision(Vector3i(column.x, 0, column.y)):
		return
	var center := Vector2((column.x + 0.5) * SmoothTerrain.ZONE_SIZE, (column.y + 0.5) * SmoothTerrain.ZONE_SIZE)
	for node: Node in get_tree().get_nodes_in_group("trees"):
		var tree := node as Node3D
		# 0.0.9.21 (#327, S7) : debout (presque tous) : écarté d'abord, sans chercher son modèle.
		if tree == null or tree.is_queued_for_deletion() or not _tree_is_lying(tree) or tree.get_node_or_null("Modele") == null or tree.has_meta("falling"):
			continue
		# Le long de l'arbre couché (du pied vers la cime) : touche-t-il cette colonne ?
		var foot := Vector2(tree.global_position.x, tree.global_position.z)
		var along := _lying_direction(tree)
		var tip := foot + Vector2(along.x, along.z) * _tree_length(tree)
		if Geometry2D.get_closest_point_to_segment(center, foot, tip).distance_to(center) > SmoothTerrain.ZONE_SIZE * 0.75:
			continue
		var before := tree.global_transform
		_rest_rigid(tree, true)
		if tree.global_transform.is_equal_approx(before):
			continue
		_bend_into_ground(tree, _lying_direction(tree))
		var id := str(tree.get_meta("id", ""))
		if int(tree.get_meta("part", 0)) == 0 and fallen_trees.has(id):
			var place := tree.global_position
			var lying := tree.global_basis
			fallen_trees[id].position = [place.x, place.y, place.z]
			fallen_trees[id].base = [lying.x.x, lying.x.y, lying.x.z, lying.y.x, lying.y.y, lying.y.z, lying.z.x, lying.z.y, lying.z.z]
			tree.set_meta("lie_base", place)
			objects_dirty = true
		_save_part(tree)

# 0.0.8.66 : 3 s à la hache (avant 4 s) ; plus long avec un éclat, selon sa sorte (PINE_BARK_BLADES).
const PINE_BARK_SECONDS := 3.0
# 0.1.2.5 (choix de l'utilisateur) : le silex coupe mieux que les autres éclats (avant : 6 s pour tous).
const PINE_BARK_BLADES := {"silex": 6.0, "eclat": 8.0}

# 0.1.2.5 (#435) : à la hache (n'importe laquelle) ou à l'éclat ; chacun suit la hache de pierre tant qu'il n'est pas réglé lui-même.
static func bark_seconds(id: String) -> float:
	var kind := Inventory.blade_kind(id)
	return Rules.tool_time(bark_key(id if kind.is_empty() else kind), PINE_BARK_BLADES.get(kind, PINE_BARK_SECONDS), WOOD_RULES.ecorce_pin[0], PINE_BARK_SECONDS)

func _step_pine_bark(delta: float, aimed: Dictionary) -> bool:
	var held := inventory.held()
	var id: String = held.get("objet", "")
	var with_axe := wood_tool_speed(id) > 1.0
	var with_flake: bool = Inventory.is_blade(id)
	if not with_axe and not with_flake and game_mode != Inventory.CREATIVE:
		gather_time = 0.0
		_notify("Il faut une hache (ou un éclat tranchant) pour prendre de l'écorce de pin.")
		return false
	var seconds := Rules.time(WOOD_RULES.ecorce_pin[0], PINE_BARK_SECONDS) if game_mode == Inventory.CREATIVE else bark_seconds(id)
	gather_time += delta
	if gather_time < seconds:
		show_ring(gather_time / seconds)
		return false
	gather_time = 0.0
	# 0.1.2.6 (#370) : un pinceau sur « Jeter » la laisse au sol (R + I la prend toujours).
	var keep: bool = player.gesture.garder or Input.is_action_pressed("gather")
	var taken := {"added": 0} if not keep else inventory.add_to_selected({"objet": "ecorce_pin", "pile": [{}]}) if game_mode != Inventory.CREATIVE else {"added": 1}
	if taken.added == 0 and keep:
		# 0.1.4 (#515) : plus de place : derrière le joueur.
		tell_full(put_behind({"objet": "ecorce_pin", "pile": [{}]}, 0, player.camera.global_position))
	elif taken.added == 0:
		var spot: Vector3 = player.global_position + player.global_transform.basis.x * 0.4
		ground.drop({"objet": "ecorce_pin"}, spot + Vector3.UP, spot, _rest_height)
	_impact_sound(player.camera.global_position + player.camera.global_transform.basis.z * -1.0)
	notebook_mark("ecorce")
	show_choice("Écorce de pin")
	return true
