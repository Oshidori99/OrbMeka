extends RefCounted
# 0.0.9.6 (#326, décisions de l'utilisateur du 12.12) : les premières viandes du jeu, laissées par les hostiles battus :
# « Viande de rat démon » et « Filet de piranha », crues ou cuites au feu (clic droit maintenu sur un feu allumé, la
# viande en main, COOK_SECONDS par morceau : world_survival.gd fire_use). Cuites, elles nourrissent bien plus (health.gd FOOD :
# crue 25, cuite 40 ; une pomme 15). Le filet flotte (il remonte quand le piranha est battu).
#
# Modèle au sol et en main : fait ici, une fois par sorte (léger : une boule aplatie, un petit os pour la viande de rat,
# un filet plat avec sa peau argentée), couleurs des sommets ; dessiné en série au sol comme les autres objets.
const COOK_SECONDS := 6.0
const COOKED := {"viande_rat_demon": "viande_rat_demon_cuite", "filet_piranha": "filet_piranha_cuit"}
const ALL := ["viande_rat_demon", "viande_rat_demon_cuite", "filet_piranha", "filet_piranha_cuit"]
const FLOATING := ["filet_piranha", "filet_piranha_cuit"]
# Couleurs : chair, gras ou peau, os.
const LOOKS := {
	"viande_rat_demon": [Color("#a8455c"), Color("#e2b7c4"), Color("#efe6d6")],
	"viande_rat_demon_cuite": [Color("#7a4225"), Color("#a86a3c"), Color("#e8dcc4")],
	"filet_piranha": [Color("#eda58a"), Color("#b9bec7"), Color("#ffffff")],
	"filet_piranha_cuit": [Color("#d39550"), Color("#8f8a80"), Color("#ffffff")],
}
# Longueur au sol (m).
# 0.0.9.7 (signalé par l'utilisateur : morceaux trop petits) : 13 → 20 cm, 15 → 22 cm (poids et vie rendue inchangés).
const SIZES := {"viande_rat_demon": 0.2, "viande_rat_demon_cuite": 0.18, "filet_piranha": 0.22, "filet_piranha_cuit": 0.2}
static var _meshes := {}
static var _material: StandardMaterial3D

static func is_meat(id: String) -> bool:
	return id in ALL

static func cooked_of(id: String) -> String:
	return str(COOKED.get(id, ""))

static func floats(id: String) -> bool:
	return id in FLOATING

static func size_of(id: String) -> float:
	return float(SIZES.get(id, 0.12))

# Hauteur du centre au-dessus du sol (le modèle fait 1 de long).
static func lift(id: String) -> float:
	return size_of(id) * (0.2 if id.begins_with("viande") else 0.08)

static func material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.roughness = 0.6
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		# Couleurs des sommets données en sRGB (comme les couleurs de l'inventaire).
		_material.vertex_color_is_srgb = true
	return _material

# Modèle d'une sorte (longueur 1 le long de x, posé à plat, centre à l'origine).
static func mesh(id: String) -> ArrayMesh:
	if _meshes.has(id):
		return _meshes[id]
	var look: Array = LOOKS.get(id, LOOKS.viande_rat_demon)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	if id.begins_with("viande"):
		# Un morceau charnu (bombé, un peu irrégulier), une bande de gras sur un côté, le bout d'un petit os.
		_blob(tool, Vector3(-0.06, 0.0, 0.0), Vector3(0.82, 0.4, 0.62), look[0], look[1], 0.35, 0.08)
		_blob(tool, Vector3(0.36, 0.02, 0.0), Vector3(0.3, 0.12, 0.12), look[2], look[2], 0.0, 0.0)
	else:
		# Un filet plat, en amande, la peau argentée dessous et sur un bord.
		_blob(tool, Vector3.ZERO, Vector3(1.0, 0.16, 0.46), look[0], look[1], -0.2, 0.05)

	_meshes[id] = tool.commit()
	return _meshes[id]

# Boule aplatie (demi-axes : size / 2) ; « second » colore les sommets du côté où side (−1 à 1, en z) est dépassé
# (side < 0 : le dessous) ; bumps : bosses.
static func _blob(tool: SurfaceTool, center: Vector3, size: Vector3, first: Color, second: Color, side: float, bumps: float) -> void:
	var rings := 7
	var around := 12
	var points: Array = []
	for ring in range(rings + 1):
		var lat := PI * float(ring) / rings - PI * 0.5
		var row: Array = []
		for step in range(around):
			var lon := TAU * float(step) / around
			var unit := Vector3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon))
			var swell := 1.0 + bumps * sin(lon * 3.0 + lat * 2.0)
			row.append(center + unit * size * 0.5 * swell)
		points.append(row)
	for ring in range(rings):
		for step in range(around):
			var next := (step + 1) % around
			var quad: Array = [points[ring][step], points[ring + 1][step], points[ring + 1][next], points[ring][next]]
			for corner: int in [0, 1, 2, 0, 2, 3]:
				var at: Vector3 = quad[corner]
				var local := (at - center) / (size * 0.5)
				var other := (local.z > side) if side > 0.0 else (local.y < side if side < 0.0 else false)
				tool.set_color(second if other else first)
				tool.set_normal((local / (size * 0.5)).normalized())
				tool.add_vertex(at)
