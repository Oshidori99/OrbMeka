extends RefCounted
# 0.0.9.20 (#327, idée D1 du chantier d'optimisation) : ce que l'accueil demande au monde avant même d'y entrer (lumière
# du PC ou du Web, carte des ombres, tailles du monde pour Accueil → Informations), sorti de world.gd : le premier menu
# n'attend plus la lecture de tout le code du monde (world.tscn et ses scripts : 1,4 s sur les 1,8 s du démarrage,
# mesuré sans fenêtre), lu ensuite en arrière-plan (app.gd). world.gd reprend tout d'ici (mêmes noms).
const Generation = preload("res://scripts/terrain/world_generation.gd")

# Lumière (0.0.5.30) : PC et Web rapprochés, lumière propre à chacun (voir world.gd).
const COMPAT_SUN := 0.65
const PC_SUN := 0.42
const COMPAT_AMBIENT := 1.3
const PC_AMBIENT := 0.42

static func apply_compat_light(environment: Environment, sun: DirectionalLight3D) -> void:
	if not is_compat():
		sun.light_energy *= PC_SUN
		environment.ambient_light_energy *= PC_AMBIENT
		return
	sun.light_energy *= COMPAT_SUN
	environment.ambient_light_energy *= COMPAT_AMBIENT
	environment.adjustment_enabled = true
	environment.adjustment_saturation = 0.68

static func is_compat() -> bool:
	return RenderingServer.get_current_rendering_method() == "gl_compatibility"

# Carte des ombres (0.0.8.14), pour tout le jeu, accueil compris.
const SHADOW_ATLAS_SIZES := [512, 1024, 2048, 4096, 8192]
const SHADOW_ATLAS_WEB_MAX := 4096
const POSITIONAL_ATLAS_MIN := 2048
static var shadow_atlas := 0

static func shadow_atlas_size(size: int) -> int:
	var chosen: int = size if size in SHADOW_ATLAS_SIZES else 2048
	return mini(chosen, SHADOW_ATLAS_WEB_MAX) if OS.has_feature("web") else chosen

static func apply_shadow_atlas(size: int) -> void:
	shadow_atlas = shadow_atlas_size(size)
	if DisplayServer.get_name() == "headless":
		return
	RenderingServer.directional_shadow_atlas_set_size(shadow_atlas, ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/16_bits", true))
	# 0.0.8.51 (lot Ombres) : carte des ombres des feux et des torches : de la même taille, 2048 au moins, 4096 au plus.
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		tree.root.positional_shadow_atlas_size = clampi(shadow_atlas, POSITIONAL_ATLAS_MIN, 4096)

# Tailles du monde (textes communs, 0.0.3.22).
const MAX_BUILD_HEIGHT := 25
const COORDINATES_NOTE := "Coordonnées en blocs (1 bloc = 1 m) : X largeur, Y hauteur des pieds (Y 0 sur le sol plat), Z longueur."
const SAND_CENTER := Vector2(11.0, 9.0)
const SAND_RADIUS := 2.6

static func cell_range(size: int) -> Vector2i:
	var low := -floori(size / 2.0)
	return Vector2i(low, low + size - 1)

static func base_side(half_zones: int = Generation.half_zones()) -> int:
	return half_zones * 16

static func base_range_text(half_zones: int = Generation.half_zones()) -> String:
	var base := cell_range(base_side(half_zones))
	return "X et Z de %d à %d" % [base.x, base.y]

static func build_range_text(half_zones: int = Generation.half_zones()) -> String:
	return "X et Z de %d à %d" % [3 - base_side(half_zones) / 2, base_side(half_zones) / 2 - 3]

static func sand_area() -> int:
	return roundi(PI * SAND_RADIUS * SAND_RADIUS)
