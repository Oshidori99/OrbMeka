extends RefCounted
# Original world-space procedural materials; no imported bitmap or save-data change.
const SURFACE = preload("res://shaders/terrain_surface.gdshader")

# 0.0.7.23 : qualité Performance : sol simplifié (terrain_surface.gdshader, simple_look) pour les matières créées ensuite.
static var simple := false
static var _made: Array = []

# 0.0.7.24 : sol simplifié changé en jeu (qualité) : appliqué tout de suite à toutes les matières du sol déjà faites.
static func set_simple(value: bool) -> void:
	simple = value
	var alive := []
	for ref: WeakRef in _made:
		var material: ShaderMaterial = ref.get_ref()
		if material != null:
			material.set_shader_parameter("simple_look", value)
			alive.append(ref)
	_made = alive

# 0.0.9.55 (#406) : les deux petites images de hasard du sol (terrain_surface.gdshader) : grains (32 × 32 × 32, un nombre par
# case) et cailloux plats du gravier (64 × 64 × 64 : place et taille de chacun) ; 1 Mo en tout. Toujours les mêmes (graine
# fixe), faites une seule fois, à la première matière du sol (l'accueil).
static var _grain: ImageTexture3D
static var _pebbles: ImageTexture3D

static func random_image(side: int, format: Image.Format, seed_number: int) -> ImageTexture3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_number
	var slice_bytes := side * side * (4 if format == Image.FORMAT_RGBA8 else 1)
	var slices: Array[Image] = []
	for z in range(side):
		var numbers := PackedInt32Array()
		numbers.resize(slice_bytes / 4)
		for at in range(numbers.size()):
			numbers[at] = rng.randi()
		slices.append(Image.create_from_data(side, side, false, format, numbers.to_byte_array()))
	var made := ImageTexture3D.new()
	made.create(format, side, side, side, false, slices)
	return made

static func surface(ground := false, dirt := false) -> ShaderMaterial:
	if _grain == null:
		_grain = random_image(32, Image.FORMAT_R8, 7)
		_pebbles = random_image(64, Image.FORMAT_RGBA8, 11)
	var material := ShaderMaterial.new()
	material.shader = SURFACE
	material.set_shader_parameter("ground_surface",ground)
	material.set_shader_parameter("dirt_surface",dirt)
	material.set_shader_parameter("simple_look", simple)
	material.set_shader_parameter("grain_noise", _grain)
	material.set_shader_parameter("pebble_table", _pebbles)
	_made.append(weakref(material))
	return material

# 0.0.5.4 : gazon dense, regroupé en carrés de 50 cm (PATCH). 0.0.5.7 : brins 8 fois plus longs,
# de 24 à 56 cm (environ 40 cm), un peu plus larges et plus penchés, et deux fois plus nombreux.
# Densité (Paramètres → Vidéo → Densité de l'herbe) : brins par carré, donc par m² × 4.
const GRASS_SHADER = preload("res://shaders/grass_blades.gdshader")
const PATCH := 0.5
# 0.0.7.21 : « reduced » (Équilibré, défaut sur PC) : un peu moins dense que « medium » (Beauté), même portée.
const BLADES := {"minimal": 40, "low": 80, "reduced": 140, "medium": 200, "high": 440}
# Herbe visible jusqu'à cette distance (m) ; au-delà, la surface verte du sol suffit.
const GRASS_RANGE := 36.0
const GRASS_NEAR := 16.0
static var grass_range := GRASS_RANGE
static var density := "medium"
static var _patches := {}
static var _blade_material: ShaderMaterial

# Carré de 50 cm rempli de brins : un triangle effilé par brin, penché au hasard (toujours le même).
static func grass_mesh(far := false) -> ArrayMesh:
	var key := density + ("_loin" if far else "")
	if _patches.has(key):
		return _patches[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5_000_004
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 0.0.5.25 : version lointaine : 3 fois moins de brins, plus larges (on voit la même herbe, pour bien moins de calcul).
	var blades: int = BLADES.get(density, BLADES.medium)
	for index in range(blades / 3 if far else blades):
		var base := Vector3(rng.randf_range(-PATCH, PATCH) * 0.5, 0.0, rng.randf_range(-PATCH, PATCH) * 0.5)
		var facing := rng.randf() * TAU
		var side := Vector3(cos(facing), 0.0, sin(facing)) * rng.randf_range(0.004, 0.008) * (1.8 if far else 1.0)
		var lean := Vector3(-sin(facing), 0.0, cos(facing)) * rng.randf_range(-0.15, 0.15)
		var tip := base + lean + Vector3(0.0, rng.randf_range(0.24, 0.56), 0.0)
		var normal := Vector3(-sin(facing), 0.4, cos(facing)).normalized()
		for point in [[base - side, 0.0], [tip, 1.0], [base + side, 0.0]]:
			tool.set_normal(normal)
			tool.set_uv(Vector2(0.5, point[1]))
			tool.add_vertex(point[0])
	_patches[key] = tool.commit()
	return _patches[key]

static func grass_instance(points: Array[Vector3], terrain_seed: int) -> MultiMeshInstance3D:
	return grass_node(grass_buffer(points, terrain_seed)) if not points.is_empty() else null

# 0.0.6.2 : toutes les données d'un coup (une seule copie vers la carte graphique, au lieu de deux appels par carré
# d'herbe puis d'une relecture) : bien plus rapide. Mêmes tirages, même herbe. Par carré : 3 lignes de 4 nombres
# (rotation et taille, puis position), puis la couleur.
# 0.0.9.53 (optimisation) : séparé des nœuds, pour être calculé aussi par un fil de calcul (terrain_workers.gd _lawn).
static func grass_buffer(points: Array[Vector3], terrain_seed: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = terrain_seed
	var buffer := PackedFloat32Array()
	buffer.resize(points.size() * 16)
	for index in range(points.size()):
		var size := rng.randf_range(0.85, 1.15)
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.0, size, 1.0))
		var tint := rng.randf_range(0.85, 1.1)
		var at := points[index]
		var base := index * 16
		buffer[base] = basis.x.x
		buffer[base + 1] = basis.y.x
		buffer[base + 2] = basis.z.x
		buffer[base + 3] = at.x
		buffer[base + 4] = basis.x.y
		buffer[base + 5] = basis.y.y
		buffer[base + 6] = basis.z.y
		buffer[base + 7] = at.y
		buffer[base + 8] = basis.x.z
		buffer[base + 9] = basis.y.z
		buffer[base + 10] = basis.z.z
		buffer[base + 11] = at.z
		buffer[base + 12] = tint
		buffer[base + 13] = tint
		buffer[base + 14] = tint
		buffer[base + 15] = 1.0
	return buffer

# Les brins d'herbe de ces carrés (grass_buffer, jamais vide).
static func grass_node(buffer: PackedFloat32Array) -> MultiMeshInstance3D:
	var count := buffer.size() / 16
	var node := MultiMeshInstance3D.new()
	node.name = "GrassDetail"
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = grass_mesh()
	multi.instance_count = count
	multi.buffer = buffer
	if _blade_material == null:
		_blade_material = ShaderMaterial.new()
		_blade_material.shader = GRASS_SHADER
	# 0.0.5.25 : herbe complète de près (GrassNear) ; plus loin, mêmes carrés avec moins de brins (GrassDetail).
	var far_multi := MultiMesh.new()
	far_multi.transform_format = MultiMesh.TRANSFORM_3D
	far_multi.use_colors = true
	far_multi.mesh = grass_mesh(true)
	far_multi.instance_count = count
	far_multi.buffer = buffer
	node.multimesh = far_multi
	node.material_override = _blade_material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end_margin = 4.0
	node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	var near := MultiMeshInstance3D.new()
	near.name = "GrassNear"
	near.multimesh = multi
	near.material_override = _blade_material
	near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(near)
	set_patch_range(node, grass_range)
	return node

static func set_patch_range(node: MultiMeshInstance3D, distance: float) -> void:
	node.visibility_range_begin = GRASS_NEAR
	node.visibility_range_end = maxf(distance, GRASS_NEAR)
	node.get_node("GrassNear").visibility_range_end = minf(distance, GRASS_NEAR)

# Carrés de 50 cm sur une case de 1 m (sommet de bloc ou sol), un peu décalés pour éviter une grille visible.
static func _cell_patches(points: Array[Vector3], corner: Vector3, rng: RandomNumberGenerator) -> void:
	for a in range(2):
		for b in range(2):
			points.append(corner + Vector3((a + 0.5) * PATCH + rng.randf_range(-0.08, 0.08), 0.0, (b + 0.5) * PATCH + rng.randf_range(-0.08, 0.08)))

static func section_grass(blocks: Dictionary, section: Vector3i, size: int) -> MultiMeshInstance3D:
	var points: Array[Vector3] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(section)
	var origin := section*size
	for x in range(size):
		for y in range(size):
			for z in range(size):
				var cell := origin+Vector3i(x,y,z)
				if blocks.get(cell,-1) != 2 or blocks.has(cell+Vector3i.UP):
					continue
				_cell_patches(points, Vector3(cell) + Vector3(0, 1.001, 0), rng)
	return grass_instance(points,hash(section))

# Sol plat : une pelouse par carré de 8 m (chacun masqué au loin séparément).
# 0.0.5.8 : skip(position) écarte les carrés d'herbe là où le terrain lisse a été sculpté ; chaque carré
# de 8 m a sa propre graine, pour être refait seul après un geste (lawn_tile).
# 0.0.5.14 : height(x, z) pose l'herbe sur les collines (sinon à Y 0).
static func ground_grass(blocks: Dictionary, terrain_seed: int, sand_center := Vector2.ZERO, sand_radius := 0.0, skip := Callable(), height := Callable()) -> Node3D:
	var lawn := Node3D.new()
	lawn.name = "Lawn"
	for tile_x in range(-8, 8):
		for tile_z in range(-8, 8):
			var tile := lawn_tile(Vector2i(tile_x, tile_z), blocks, terrain_seed, sand_center, sand_radius, skip, height)
			if tile != null:
				lawn.add_child(tile)
	return lawn

static func lawn_tile(tile: Vector2i, blocks: Dictionary, terrain_seed: int, sand_center := Vector2.ZERO, sand_radius := 0.0, skip := Callable(), height := Callable()) -> MultiMeshInstance3D:
	return lawn_node(tile, lawn_buffer(tile, blocks, terrain_seed, sand_center, sand_radius, skip, height))

# Les nombres d'une dalle (sans aucun nœud), puis ses brins (null : aucune herbe).
static func lawn_buffer(tile: Vector2i, blocks: Dictionary, terrain_seed: int, sand_center := Vector2.ZERO, sand_radius := 0.0, skip := Callable(), height := Callable()) -> PackedFloat32Array:
	return grass_buffer(lawn_points(tile, blocks, terrain_seed, sand_center, sand_radius, skip, height), terrain_seed + tile.x * 31 + tile.y)

static func lawn_node(tile: Vector2i, buffer: PackedFloat32Array) -> MultiMeshInstance3D:
	if buffer.is_empty():
		return null
	var node := grass_node(buffer)
	node.set_meta("tile", tile)
	return node

# Emplacements des carrés d'herbe d'un carré de 8 m (séparés pour les tests : sans fenêtre, Godot ne garde pas les brins).
static func lawn_points(tile: Vector2i, blocks: Dictionary, terrain_seed: int, sand_center := Vector2.ZERO, sand_radius := 0.0, skip := Callable(), height := Callable()) -> Array[Vector3]:
	var rng := RandomNumberGenerator.new()
	rng.seed = terrain_seed + tile.x * 7919 + tile.y * 104729
	var points: Array[Vector3] = []
	for x in range(tile.x * 8, tile.x * 8 + 8):
		for z in range(tile.y * 8, tile.y * 8 + 8):
			if not blocks.has(Vector3i(x, 0, z)):
				_cell_patches(points, Vector3(x, 0.001, z), rng)
	# Pas d'herbe sur la plage (bord du sable un peu irrégulier dans la matière du sol).
	# 0.0.8.94 (optimisation F2, même herbe) : une dalle tout entière hors de la plage n'est pas triée (ses carrés d'herbe
	# sont dans la dalle) ; tri et hauteurs sur place, sans fonction intermédiaire par carré.
	if sand_radius > 0.0:
		var nearest := Vector2(clampf(sand_center.x, tile.x * 8.0, tile.x * 8.0 + 8.0), clampf(sand_center.y, tile.y * 8.0, tile.y * 8.0 + 8.0))
		if nearest.distance_to(sand_center) <= sand_radius:
			points = points.filter(func(at: Vector3): return Vector2(at.x, at.z).distance_to(sand_center) > sand_radius - 0.2)
	if skip.is_valid():
		var kept: Array[Vector3] = []
		for at: Vector3 in points:
			if not skip.call(at):
				kept.append(at)
		points = kept
	if height.is_valid():
		for index in range(points.size()):
			var at := points[index]
			points[index] = Vector3(at.x, height.call(at.x, at.z) + 0.001, at.z)
	return points
