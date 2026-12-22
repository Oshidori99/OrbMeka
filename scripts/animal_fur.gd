extends RefCounted
# 0.0.9.35 (#388) : la fourrure d'un animal (pièce « Poils » de son modèle : quatre coques de poils courts posées sur la
# peau, sources_blender/animaux/nekoshi/fourrure.py). Une matière ordinaire, partagée : l'image des brins × la couleur
# des sommets (leur alpha dit jusqu'où les brins montent), coupée net : pas de tri, pas de calcul de plus par image.
# De près seulement (FAR ; sur le Web : FAR_WEB) : plus loin, la peau seule, de la même couleur.
const PICTURE := "res://assets/animals/poils.png"
const PIECE := "Poils"
const FAR := 9.0
const FAR_WEB := 5.0
# Le bâton céleste et la couronne : pièces à part du même modèle.
const STAFF := "Baton"
const CROWN := "Couronne"

# Rendu Compatibility (Web, vieux PC) : le soleil y brûle le blanc ; un animal blanc à fourrure y est un peu moins clair.
const SOFT_WHITE := Color(0.62, 0.62, 0.62)
static var WEB_LOOK := RenderingServer.get_current_rendering_method() == "gl_compatibility"
static var _under: StandardMaterial3D
static var _skin: StandardMaterial3D
static var _fur: StandardMaterial3D
static var _gold: StandardMaterial3D

# La peau de tous les animaux : la couleur vient des sommets (peinte dans Blender).
static func skin() -> StandardMaterial3D:
	if _skin == null:
		_skin = StandardMaterial3D.new()
		_skin.vertex_color_use_as_albedo = true
		_skin.roughness = 0.85
		_skin.metallic_specular = 0.25
	return _skin

# La peau sous une fourrure : la même, adoucie sur le Web.
static func under_fur() -> StandardMaterial3D:
	if not WEB_LOOK:
		return skin()
	if _under == null:
		_under = skin().duplicate()
		_under.albedo_color = SOFT_WHITE
	return _under

static func fur() -> StandardMaterial3D:
	if _fur == null:
		_fur = StandardMaterial3D.new()
		_fur.vertex_color_use_as_albedo = true
		_fur.albedo_texture = load(PICTURE)
		_fur.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_fur.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_fur.alpha_scissor_threshold = 0.5
		if WEB_LOOK:
			_fur.albedo_color = SOFT_WHITE
		_fur.roughness = 0.95
		_fur.metallic_specular = 0.15
	return _fur

# 0.0.9.13 : or brillant (la couronne de Nekoshi) : ses couleurs gardées, métal poli.
static func gold() -> StandardMaterial3D:
	if _gold == null:
		_gold = StandardMaterial3D.new()
		_gold.vertex_color_use_as_albedo = true
		_gold.albedo_color = Color(1.0, 0.86, 0.45)
		_gold.metallic = 0.9
		_gold.roughness = 0.22
		_gold.metallic_specular = 0.8
	return _gold

# Prépare la pièce « Poils » (look : une autre matière, ex. Nekoshi céleste) : pas d'ombre (la peau fait déjà la sienne).
# far : jusqu'où elle se voit (m ; 0 : toujours, ex. un aperçu).
static func dress(part: MeshInstance3D, far: float = FAR, look: Material = null) -> void:
	part.material_override = look if look != null else fur()
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.visibility_range_end = far
	part.visibility_range_end_margin = 0.5 if far > 0.0 else 0.0

static func reach() -> float:
	return FAR_WEB if WEB_LOOK else FAR

# Un modèle entier hors du monde (vitrine, personnage jouable, aperçu) : le bâton enlevé, la couronne en or, les poils.
static func dress_all(model: Node, far: float) -> void:
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		match str(part.name):
			STAFF:
				part.get_parent().remove_child(part)
				part.free()
			CROWN:
				part.material_override = gold()
			PIECE:
				dress(part, far)
			_:
				part.material_override = under_fur()
