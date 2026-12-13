// 0.0.9.7 (#328) : la Ronronnelle, plante préférée de Brioche. Image faite dans Blender (assets/plants/ronronnelle.png) sur
// trois plaques croisées, comme les autres plantes ; le haut de la plante frémit doucement, comme un ronron (petit
// tremblement rapide qui enfle et retombe au rythme d'une respiration) et se balance un peu. Tout est fait ici, par la carte
// graphique : rien à calculer pour le jeu, même pour toutes les touffes dessinées en série.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint = vec3(1.08, 1.12, 0.85);
uniform float tremble = 0.006;
uniform float sway = 0.018;

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float phase = origin.x * 1.7 + origin.z * 2.3;
	float top = pow(clamp(1.0 - UV.y, 0.0, 1.0), 2.0);
	float breath = 0.55 + 0.45 * sin(TIME * 2.6 + phase);
	float purr = sin(TIME * 52.0 + phase * 3.0) * tremble * breath;
	float lean = sin(TIME * 1.1 + phase) * sway;
	VERTEX.x += (purr + lean) * top;
	VERTEX.z += (purr * 0.7 + lean * 0.5) * top;
}

void fragment() {
	vec4 color = texture(picture, UV);
	ALBEDO = color.rgb * tint;
	ALPHA = color.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 0.85;
}
