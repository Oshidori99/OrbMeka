extends ShaderMaterial
# 0.0.9.50 : la matière du ciel du monde (shaders/sky.gdshader). Le ciel qu'on voit suit le soleil à chaque image
# (show_sun). Ses reflets (sur l'eau, le sol, tout ce qui brille un peu) ne sont refaits que par paint(), si quelque chose a
# changé : écrire un réglage de cette matière fait refaire à Godot toute la carte des reflets (huit images de suite, environ
# 4 ms chacune sur un PC bon marché). Jour figé : plus rien à refaire.
const SHADER := preload("res://shaders/sky.gdshader")
# Pas de soleil (la nuit).
const NONE := Vector4.ZERO

var sky_top_color := Color.BLACK
var sky_horizon_color := Color.BLACK
# Soleil montré : vers lui (w : taille du disque, radians) et sa lumière (couleur ; w : force, 0 : pas de soleil).
var shown_toward := Vector4(0.0, 1.0, 0.0, 0.0)
var shown_light := NONE
# Combien de fois les reflets ont été refaits (tests et mesures).
var refreshes := 0
var _painted: Array = []

func _init() -> void:
	shader = SHADER
	_send()

# Direction et taille d'un soleil, comme le ciel de Godot les donne à son shader.
static func toward_of(direction: Vector3, disc_degrees: float) -> Vector4:
	var to := direction.normalized()
	return Vector4(to.x, to.y, to.z, tan(deg_to_rad(disc_degrees)))

# La lumière d'un soleil, elle aussi comme Godot : le rendu Web (compat) garde la couleur telle quelle.
static func light_of(color: Color, energy: float, compat: bool) -> Vector4:
	var seen := color if compat else color.srgb_to_linear()
	return Vector4(seen.r, seen.g, seen.b, energy)

func _send() -> void:
	RenderingServer.global_shader_parameter_set(&"sky_sun_toward", shown_toward)
	RenderingServer.global_shader_parameter_set(&"sky_sun_light", shown_light)

# Le soleil du ciel qu'on voit, à chaque image (envoyé seulement s'il a changé). Ne touche pas aux reflets.
func show_sun(toward: Vector4, light: Vector4) -> void:
	if toward == shown_toward and light == shown_light:
		return
	shown_toward = toward
	shown_light = light
	_send()

# Les couleurs du ciel et le soleil de ses reflets, seulement si l'un d'eux a changé.
func paint(top: Color, horizon: Color, toward: Vector4, light: Vector4) -> void:
	var wanted := [top, horizon, toward if light.w > 0.0 else NONE, light]
	if wanted == _painted:
		return
	_painted = wanted
	refreshes += 1
	sky_top_color = top
	sky_horizon_color = horizon
	set_shader_parameter(&"sky_top_color", top)
	set_shader_parameter(&"sky_horizon_color", horizon)
	set_shader_parameter(&"reflected_sun", toward)
	set_shader_parameter(&"reflected_light", light)
