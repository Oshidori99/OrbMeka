extends SubViewport
# 0.0.9.20 (#327, idée S5 du chantier d'optimisation) : la photo floutée de l'écran derrière la fabrication (O + F) et la
# pause, faite dans la carte graphique : avant, l'image de l'écran était relue par le processeur (get_image : le jeu
# attendait la fin de l'image en cours, 23 ms sur une carte rapide, 49 à 80 ms sur la Radeon 610M, à chaque ouverture),
# réduite puis floutée point par point. Ici, une petite vue (un huitième ou un sixième de l'écran) dessinée une seule fois
# (UPDATE_ONCE) : chaque point y est la moyenne de son carré de l'écran (8 × 8 ou 6 × 6 points, lus quatre par quatre en
# douceur), comme la réduction d'avant ; affichée agrandie et lissée (filtre linéaire). Elle lit l'image de l'écran déjà
# dans la carte graphique, celle d'avant (les vues secondaires sont dessinées avant l'écran) : la 3D peut s'arrêter dans
# la même image. Aucune relecture, aucun calcul sur le processeur.
const SHADER_CODE := "shader_type canvas_item;
render_mode unshaded;
uniform sampler2D shot : filter_linear, repeat_disable;
uniform vec2 texel = vec2(0.001);
uniform int taps = 4;
void fragment() {
	vec3 sum = vec3(0.0);
	float half_taps = float(taps - 1) * 0.5;
	for (int y = 0; y < taps; y++) {
		for (int x = 0; x < taps; x++) {
			sum += texture(shot, UV + (vec2(float(x), float(y)) - half_taps) * 2.0 * texel).rgb;
		}
	}
	COLOR = vec4(sum / float(taps * taps), 1.0);
}
"

static var _shader: Shader

# Une photo floutée de « source » (la texture de l'écran), réduite « divisor » fois (pair) ; ajoutée sous « parent ».
static func take(parent: Node, source: Texture2D, divisor: int) -> Texture2D:
	if source == null or parent == null or not parent.is_inside_tree():
		return null
	var full := Vector2i(source.get_width(), source.get_height())
	if full.x < 8 or full.y < 8:
		return null
	var shot: SubViewport = load("res://scripts/menus/frozen_shot.gd").new()
	shot.name = "PhotoFloue"
	shot.size = Vector2i(maxi(full.x / divisor, 8), maxi(full.y / divisor, 8))
	shot.transparent_bg = false
	shot.disable_3d = true
	shot.render_target_update_mode = SubViewport.UPDATE_ONCE
	shot.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER_CODE
	var picture := TextureRect.new()
	picture.texture = source
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.size = Vector2(shot.size)
	var look := ShaderMaterial.new()
	look.shader = _shader
	look.set_shader_parameter("shot", source)
	look.set_shader_parameter("texel", Vector2(1.0 / full.x, 1.0 / full.y))
	look.set_shader_parameter("taps", maxi(divisor / 2, 1))
	picture.material = look
	shot.add_child(picture)
	parent.add_child(shot)
	var texture := shot.get_texture()
	texture.set_meta("vue", shot)
	return texture

# La photo n'est plus montrée : sa petite vue est enlevée (« texture » : ce que take a rendu).
static func drop(texture: Texture2D) -> void:
	if texture is ViewportTexture:
		var shot: Node = (texture as ViewportTexture).get_meta("vue", null) if texture.has_meta("vue") else null
		if is_instance_valid(shot):
			shot.queue_free()
