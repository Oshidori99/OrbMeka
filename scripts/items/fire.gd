extends RefCounted
# 0.0.8.44 (#214, #209, demandes de l'utilisateur) : le feu de camp et les torches. Modèles simples faits ici (les beaux
# modèles viendront de Blender, plus tard), lumières, durées. Une durée se compte en minutes du jeu (24 min réelles = une
# journée de 1 440 minutes, réglable par monde) :
# - torche : 10 heures de jeu, lumière jusqu'à 8 m ; torche forte (écorce de pin résineuse) : 5 heures, 2 fois plus de
#   lumière et 2 fois plus loin (16 m) ;
# - feu de camp : monté avec des cailloux, du bois et de l'amadou (O + F → Monter un feu), posé au sol (clic droit),
#   allumé à l'archet à feu (clic droit maintenu FIRE_LIGHT_SECONDS), nourri avec du bois ou du charbon (plus long) ;
#   éteint quand il n'a plus rien à brûler (on le nourrit et on le rallume).
# Ce sont les temps d'origine : chaque monde peut les changer (FIRE_RULES et BURN_RULES, plus bas).
const Rules = preload("res://scripts/world/rules.gd")
const Meat = preload("res://scripts/items/meat.gd")
const TORCH_MINUTES := {"torche": 600.0, "torche_forte": 300.0}
const TORCH_RANGE := {"torche": 8.0, "torche_forte": 16.0}
const TORCH_ENERGY := {"torche": 1.6, "torche_forte": 3.2}
# Le feu éclaire plus que la torche simple (demande de l'utilisateur), moins loin que la torche forte.
const FIRE_RANGE := 14.0
const FIRE_ENERGY := 3.0
# Ce qu'un feu neuf a à brûler (le bois de sa fabrication), puis ce qu'ajoute chaque morceau (minutes de jeu).
const FIRE_START := 120.0
# 0.0.8.65 : ce qui nourrit le feu ; ce que chaque morceau ajoute : Inventory.fuel_minutes (selon son poids).
const FUEL := {"branche": true, "tronc": true, "charbon": true, "ecorce": true, "ecorce_pin": true, "sac_casse": true, "herbe_arrachee": true, "feuilles": true}
# 0.0.8.65 (demande de l'utilisateur) : un feu peut avoir 24 h de bois au plus (avant 12 h).
const FIRE_MAX := 1440.0
# 0.0.8.66 : le feu prend en 7 s à l'archet (avant 10 s).
# 0.0.8.79 (demande de l'utilisateur) : un peu plus vite en Survie (avant 7 s) ; en Créatif, tout de suite (world_survival.gd fire_seconds).
const FIRE_LIGHT_SECONDS := 3.5
const TORCH_LIGHT_SECONDS := 1.0
const FEED_SECONDS := 0.5
# 0.0.8.83 : durcir la pointe d'un épieu au-dessus d'un feu allumé (clic droit maintenu en visant le feu).
const HARDEN_SECONDS := 5.0
# 0.1.2.5 (#274) : les temps du panneau de commandes (rules_player.gd, « Feu et torches ») : clé, nom, image ; durées de world_survival.gd,
# fire_seconds (l'action : allumer, allumer_torche…).
const FIRE_RULES := {
	"allumer": ["feu/allumer", "Allumer un feu à l'archet", "archet", FIRE_LIGHT_SECONDS], "allumer_torche": ["feu/allumer_torche", "Allumer une torche au feu", "torche_allumee", TORCH_LIGHT_SECONDS],
	"nourrir": ["feu/nourrir", "Nourrir le feu", "branche", FEED_SECONDS], "durcir": ["feu/durcir", "Durcir un épieu", "epieu_durci", HARDEN_SECONDS],
	"cuire": ["feu/cuire", "Cuire un morceau de viande", "viande_rat_demon_cuite", Meat.COOK_SECONDS],
}
# Ce que dure la flamme, en minutes réelles (une minute réelle = 60 minutes du jeu, day_night.gd) : lu avec Rules.value, sans le facteur
# des temps. Le jeu lit torch_minutes, start_minutes et max_minutes.
const REAL_MINUTE := 60.0
const BURN_RULES := {
	"torche": ["feu/duree_torche", "Une torche brûle", "torche_allumee", TORCH_MINUTES.torche / REAL_MINUTE], "torche_forte": ["feu/duree_torche_forte", "Une torche forte brûle", "torche_forte_allumee", TORCH_MINUTES.torche_forte / REAL_MINUTE],
	"feu_camp": ["feu/duree_feu", "Un feu neuf brûle", "feu", FIRE_START / REAL_MINUTE], "plein": ["feu/duree_plein", "Un feu brûle au plus", "charbon", FIRE_MAX / REAL_MINUTE],
}
const FLAME := Color("#ffb062")
# Au plus ce nombre de lumières de feux et de torches posés à la fois (les plus proches ; le Web compte chaque lumière).
const MAX_LIGHTS := 8
const LIGHT_FADE_BEGIN := 30.0
const LIGHT_FADE_LENGTH := 15.0

# 0.1.2.5 (#274) : en minutes du jeu, réglage compris : une torche qu'on allume, un feu qu'on fabrique (jamais plus que le maximum), le
# maximum d'un feu.
static func torch_minutes(id: String) -> float:
	return _burn_minutes(id if TORCH_MINUTES.has(id) else "torche")

static func start_minutes() -> float:
	return minf(_burn_minutes("feu_camp"), max_minutes())

static func max_minutes() -> float:
	return _burn_minutes("plein")

static func _burn_minutes(thing: String) -> float:
	var rule: Array = BURN_RULES[thing]
	return Rules.value(rule[0], rule[3]) * REAL_MINUTE

static func is_lit(value: Dictionary) -> bool:
	return int(value.get("allume", 0)) == 1

static func is_torch(value: Dictionary) -> bool:
	return value.get("objet", "") in TORCH_MINUTES

static func is_fire(value: Dictionary) -> bool:
	return value.get("objet", "") == "feu_camp"

# Lumière d'un feu ou d'une torche allumés (portée, force).
static func light_spec(value: Dictionary) -> Vector2:
	if is_fire(value):
		return Vector2(FIRE_RANGE, FIRE_ENERGY)
	var id: String = value.get("objet", "torche")
	return Vector2(float(TORCH_RANGE.get(id, 8.0)), float(TORCH_ENERGY.get(id, 1.6)))

static func make_light(value: Dictionary) -> OmniLight3D:
	var made := OmniLight3D.new()
	made.name = "LumiereFeu"
	made.light_color = FLAME
	var spec := light_spec(value)
	made.omni_range = spec.x
	made.light_energy = spec.y
	made.shadow_enabled = false
	made.distance_fade_enabled = true
	made.distance_fade_begin = LIGHT_FADE_BEGIN
	made.distance_fade_length = LIGHT_FADE_LENGTH
	return made

# 0.0.8.51 (lot Ombres, demande de l'utilisateur : de vraies ombres, surtout sous terre et la nuit) : une lumière de feu ou
# de torche qui fait des ombres : sa lumière ne traverse plus la terre, les rochers ni les arbres (avant : tout était
# éclairé, même derrière un mur). Ombres en 2 vues (« double paraboloïde » : 3 fois moins de dessins qu'en cube),
# un peu floues comme celles d'une flamme. Le corps du joueur (sa copie pour l'ombre) n'en fait pas avec la torche tenue
# (hand) : elle est devant lui.
const SHADOW_BIAS := 0.06
const SHADOW_NORMAL_BIAS := 1.5
const SHADOW_BLUR := 1.6
const BODY_SHADOW_LAYER := 1 << 18  # player.gd BODY_SHADOW_LAYER
const ALL_LAYERS := (1 << 20) - 1

static func set_shadow(light: OmniLight3D, on: bool, hand := false) -> void:
	var fill: OmniLight3D = light.get_node_or_null("Rebond")
	if light.shadow_enabled == on:
		# Déjà réglée : seulement la force et la portée du rebond (la flamme vacille, la torche change).
		if on and fill != null:
			fill.omni_range = light.omni_range * FILL_RANGE
			fill.light_energy = light.light_energy * FILL_SHARE
		return
	light.shadow_enabled = on
	if fill != null:
		fill.visible = on
	if not on:
		return
	# Le rendu du Web (Compatibility) ne connaît que le cube.
	light.omni_shadow_mode = OmniLight3D.SHADOW_CUBE if RenderingServer.get_current_rendering_method() == "gl_compatibility" else OmniLight3D.SHADOW_DUAL_PARABOLOID
	light.shadow_bias = SHADOW_BIAS
	light.shadow_normal_bias = SHADOW_NORMAL_BIAS
	light.shadow_blur = SHADOW_BLUR
	light.shadow_caster_mask = ALL_LAYERS & ~BODY_SHADOW_LAYER if hand else ALL_LAYERS
	# Lumière renvoyée par les murs et le sol (sans ombre, faible) : dans l'ombre d'un pilier, on devine encore la roche
	# (sans elle : noir complet, comme jamais dans une vraie grotte éclairée).
	if fill == null:
		fill = OmniLight3D.new()
		fill.name = "Rebond"
		fill.light_color = FLAME.darkened(0.25)
		fill.shadow_enabled = false
		fill.light_specular = 0.0
		light.add_child(fill)
	fill.omni_range = light.omni_range * FILL_RANGE
	fill.light_energy = light.light_energy * FILL_SHARE
	fill.distance_fade_enabled = light.distance_fade_enabled
	fill.distance_fade_begin = light.distance_fade_begin
	fill.distance_fade_length = light.distance_fade_length
	fill.visible = true

# Part de la lumière renvoyée (rebond) : force et portée par rapport à la lumière du feu ou de la torche.
const FILL_SHARE := 0.16
const FILL_RANGE := 0.85

# Une torche allumée qui brûle « minutes » de jeu de plus : elle-même, ou le bâton brûlé quand elle est finie.
static func burn(value: Dictionary, minutes: float) -> Dictionary:
	if not is_lit(value):
		return value
	var made := value.duplicate(true)
	made.brule = maxf(float(value.get("brule", 0.0)) - minutes, 0.0)
	if made.brule > 0.0:
		return made
	if is_fire(made):
		made.allume = 0
		return made
	# La torche finie : un bâton brûlé (court, noirci).
	var stick := {"objet": "branche", "brulee": 1, "essence": int(value.get("essence", 1)), "epaisseur": float(value.get("epaisseur", 3.0)), "fin": float(value.get("fin", 2.6)), "longueur": snappedf(float(value.get("longueur", 0.55)) * 0.8, 0.01), "poids": snappedf(float(value.get("poids", 260.0)) * 0.6, 1.0)}
	return stick

# --- Modèles simples ---
static var _meshes := {}

# 0.0.8.91 : la forme simple est lue du côté du processeur (get_mesh_arrays), plus dans la carte graphique.
const MeshArrays = preload("res://scripts/terrain/mesh_arrays.gd")

static func _part(tool: SurfaceTool, mesh: PrimitiveMesh, place: Transform3D) -> void:
	tool.append_from(MeshArrays.Points.new(mesh.get_mesh_arrays()), 0, place)

# --- 0.0.8.53 (lot C1, demande de l'utilisateur) : modèles faits dans Blender (sources_blender/feu/generer_feu.py) ---
# Feu de camp (éteint : bûches neuves ; allumé : bûches noircies et braises, plus les flammes du jeu), têtes de torche
# (botte de fibres liée ; torche forte : lanières d'écorce de pin et résine) et archet à feu (branche courbée et
# cordelette). Têtes et archet dans le repère du bâton (rayon 0,5, hauteur 1, bout à +0,5) : à la taille de chaque objet,
# leur bois avec l'écorce de son essence. Sans les fichiers (tests sans fenêtre) : les modèles simples d'avant.
const CAMPFIRE_MODELS := {false: "res://assets/items/feu_camp.glb", true: "res://assets/items/feu_camp_braise.glb"}
const TORCH_HEADS := {"torche": "res://assets/items/torche_tete.glb", "torche_forte": "res://assets/items/torche_forte_tete.glb"}
const BOW_MODEL := "res://assets/items/archet.glb"
# Matière du bois de l'archet dans son modèle (remplacée par l'écorce de son essence).
const BOW_WOOD := "Archet_bois"

static func _model_mesh(path: String) -> Mesh:
	if _meshes.has(path):
		return _meshes[path]
	var found: Mesh = null
	if ResourceLoader.exists(path):
		var scene: PackedScene = load(path)
		if scene != null:
			var root := scene.instantiate()
			found = _first_mesh(root)
			root.free()
	_meshes[path] = found
	return found

static func _first_mesh(node: Node) -> Mesh:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		return (node as MeshInstance3D).mesh
	for child in node.get_children():
		var found := _first_mesh(child)
		if found != null:
			return found
	return null

# Copie les surfaces d'un modèle (avec leurs matières) dans « made » ; « wood » : matière à la place de BOW_WOOD.
# 0.0.9.60 : « burnt » : les matières de BURNT éteintes et noircies (feu ou torche qui a brûlé puis s'est éteint).
const BURNT := {"Feu_braise": Color("#2b2826"), "Torche_fibres": Color("#26211d"), "Torche_ecorce_pin": Color("#1d1a18"), "Torche_resine": Color("#17130f"), "Torche_lien": Color("#3a3029")}

static func _copy_surfaces(made: ArrayMesh, model: Mesh, wood: Material = null, burnt := false) -> void:
	for surface in range(model.get_surface_count()):
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, MeshArrays.of(model, surface))
		var paint: Material = model.surface_get_material(surface)
		if wood != null and paint != null and paint.resource_name == BOW_WOOD:
			paint = wood
		if burnt and paint != null and BURNT.has(paint.resource_name):
			paint = _material("brule/" + paint.resource_name, BURNT[paint.resource_name], false)
		made.surface_set_material(made.get_surface_count() - 1, paint)

# Éteint après avoir brûlé (« servi », #344).
static func is_spent(value: Dictionary) -> bool:
	return int(value.get("servi", 0)) == 1 and not is_lit(value)

# 0.0.8.83 (demande de l'utilisateur : les premières armes) : épieu (pointe taillée ; durci au feu : pointe brun sombre)
# et gourdin (poignée écorcée, tête renflée), faits dans Blender (sources_blender/armes/generer_armes.py), même repère.
const WEAPON_MODELS := {"epieu": "res://assets/items/epieu.glb", "epieu/durci": "res://assets/items/epieu_durci.glb", "gourdin": "res://assets/items/gourdin.glb"}
# Matière de l'écorce dans leurs modèles (remplacée par l'écorce de leur essence).
const WEAPON_BARK := "Arme_ecorce"

# Torche (tête de son modèle sur un bâton), archet ou arme (leur modèle) pour un objet « bois » ; null pour les autres.
static func wood_model(value: Dictionary) -> Mesh:
	var id: String = value.get("objet", "")
	if not TORCH_HEADS.has(id) and id != "archet" and not id in ["epieu", "gourdin"]:
		return null
	var essence := clampi(int(value.get("essence", 1)), 0, 3)
	var model_id := "epieu/durci" if id == "epieu" and int(value.get("durci", 0)) == 1 else id
	var burnt := TORCH_HEADS.has(id) and is_spent(value)
	var key := "bois/%s/%d%s" % [model_id, essence, "/eteinte" if burnt else ""]
	if _meshes.has(key):
		return _meshes[key]
	var bark: Material = load("res://scripts/nature/trees.gd").material(essence, "bark")
	var made: ArrayMesh = null
	if WEAPON_MODELS.has(model_id):
		var weapon := _model_mesh(WEAPON_MODELS[model_id])
		if weapon != null:
			made = ArrayMesh.new()
			for surface in range(weapon.get_surface_count()):
				made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, MeshArrays.of(weapon, surface))
				var paint: Material = weapon.surface_get_material(surface)
				if paint != null and paint.resource_name == WEAPON_BARK:
					paint = bark
				made.surface_set_material(made.get_surface_count() - 1, paint)
	elif id == "archet":
		var bow := _model_mesh(BOW_MODEL)
		if bow != null:
			made = ArrayMesh.new()
			_copy_surfaces(made, bow, bark)
	else:
		var head := _model_mesh(TORCH_HEADS[id])
		if head != null:
			made = ArrayMesh.new()
			var stick := CylinderMesh.new()
			stick.top_radius = 0.42
			stick.bottom_radius = 0.5
			stick.height = 1.0
			stick.radial_segments = 10
			stick.rings = 1
			made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, stick.get_mesh_arrays())
			made.surface_set_material(0, bark)
			_copy_surfaces(made, head, null, burnt)
	_meshes[key] = made
	return made

# Feu de camp : un cercle de pierres, trois bûches croisées ; allumé : des flammes au milieu ; éteint après avoir brûlé
# (spent, 0.0.9.60) : ses bûches noircies, sans braises ni flammes.
static func campfire_mesh(lit: bool, spent := false) -> ArrayMesh:
	spent = spent and not lit
	var key := "feu/%d%s" % [int(lit), "/eteint" if spent else ""]
	if _meshes.has(key):
		return _meshes[key]
	var model := _model_mesh(CAMPFIRE_MODELS[lit or spent])
	if model != null:
		var built := ArrayMesh.new()
		_copy_surfaces(built, model, null, spent)
		if lit:
			_add_flame(built, Vector3(0.0, 0.08, 0.0), 0.34)
		_meshes[key] = built
		return built
	var made := ArrayMesh.new()
	var stones := SurfaceTool.new()
	stones.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone := SphereMesh.new()
	stone.radius = 0.09
	stone.height = 0.12
	stone.radial_segments = 6
	stone.rings = 3
	for index in range(8):
		var angle := TAU * index / 8.0
		_part(stones, stone, Transform3D(Basis().scaled(Vector3(1.0, 0.8, 1.15)), Vector3(cos(angle) * 0.33, 0.04, sin(angle) * 0.33)))
	stones.generate_normals()
	stones.commit(made)
	var logs := SurfaceTool.new()
	logs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var log_mesh := CylinderMesh.new()
	log_mesh.top_radius = 0.035
	log_mesh.bottom_radius = 0.045
	log_mesh.height = 0.5
	log_mesh.radial_segments = 6
	log_mesh.rings = 1
	for index in range(3):
		var angle := TAU * index / 3.0
		var lean := Basis(Vector3(cos(angle), 0.0, sin(angle)).cross(Vector3.UP).normalized(), 1.15)
		_part(logs, log_mesh, Transform3D(Basis(Vector3.UP, -angle) * lean, Vector3(cos(angle) * 0.08, 0.1, sin(angle) * 0.08)))
	logs.generate_normals()
	logs.commit(made)
	made.surface_set_material(0, _material("pierre", Color("#7d7a75"), false))
	made.surface_set_material(1, _material("bois_brule" if lit or spent else "bois", Color("#3b2a1e") if lit or spent else Color("#6b4a2e"), false))
	if lit:
		_add_flame(made, Vector3(0.0, 0.08, 0.0), 0.34)
	_meshes[key] = made
	return made

# Flammes : trois cônes lumineux (sans ombre).
static func _add_flame(made: ArrayMesh, at: Vector3, height: float) -> void:
	var flames := SurfaceTool.new()
	flames.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = height * 0.32
	cone.height = height
	cone.radial_segments = 6
	cone.rings = 1
	for index in range(3):
		var angle := TAU * index / 3.0
		var shift := Vector3(cos(angle), 0.0, sin(angle)) * height * 0.12
		var tall := 1.0 - 0.18 * index
		_part(flames, cone, Transform3D(Basis().scaled(Vector3(1.0, tall, 1.0)), at + shift + Vector3.UP * height * 0.5 * tall))
	flames.generate_normals()
	flames.commit(made)
	made.surface_set_material(made.get_surface_count() - 1, _material("flamme", FLAME, true))

# Le bout d'une torche allumée (au bout du bâton, repère du bâton : y de 0 à 1) : une flamme.
static func torch_flame_mesh() -> ArrayMesh:
	if _meshes.has("torche"):
		return _meshes.torche
	var made := ArrayMesh.new()
	_add_flame(made, Vector3.ZERO, 0.16)
	_meshes.torche = made
	return made

static var _materials := {}

static func _material(key: String, color: Color, glowing: bool) -> StandardMaterial3D:
	if _materials.has(key):
		return _materials[key]
	var made := StandardMaterial3D.new()
	made.albedo_color = color
	made.roughness = 0.9
	if glowing:
		made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		made.emission_enabled = true
		made.emission = color
	_materials[key] = made
	return made
