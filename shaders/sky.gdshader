shader_type sky;
// 0.0.9.50 : le ciel du jeu. Mêmes formules que le ciel de Godot (ProceduralSkyMaterial, licence MIT) : même image. Une
// seule différence : le soleil n'est pas une lumière lue par le ciel. Godot refait la carte des reflets du ciel (sept couches
// floues, 4 ms par image sur un PC bon marché) dès qu'une lumière du ciel ou un réglage de cette matière change : le soleil
// avançant à chaque image, elle était refaite sans fin, tout le jour. Ici :
// - le ciel qu'on voit prend le soleil dans deux variables globales (project.godot, [shader_globals]) : exact à chaque
//   image, et les changer ne refait rien ;
// - les reflets prennent « reflected_sun » et « reflected_light », écrits de temps en temps (scripts/nature/sky.gd).
// sun_angle_max et inv_sun_curve : le halo (cosinus de 8°, et 1,6 / 0,06 puissance 1,4), comme Godot les calcule.
// La brume agit aussi sur le ciel : sous l'eau, il prend la couleur de l'eau.
render_mode use_debanding;
// xyz : vers le soleil ; w : taille du disque (radians).
global uniform vec4 sky_sun_toward;
// rgb : couleur ; a : force (0 : pas de soleil, la nuit).
global uniform vec4 sky_sun_light;
uniform vec4 reflected_sun = vec4(0.0, 1.0, 0.0, 0.0);
uniform vec4 reflected_light = vec4(0.0);
uniform vec4 sky_top_color : source_color = vec4(0.18, 0.47, 0.886, 1.0);
uniform vec4 sky_horizon_color : source_color = vec4(0.65, 0.827, 0.965, 1.0);
uniform float inv_sky_curve = 4.0;
uniform float sun_angle_max = 0.9902680516243;
uniform float inv_sun_curve = 82.1690444946289;

void sky() {
	// Sous l'horizon (au-delà du terrain affiché) : la couleur de l'horizon, comme la brume.
	vec3 color = sky_horizon_color.rgb;
	if (EYEDIR.y >= 0.0) {
		color = mix(sky_top_color.rgb, sky_horizon_color.rgb, clamp(pow(1.0 - clamp(EYEDIR.y, -1.0, 1.0), inv_sky_curve), 0.0, 1.0));
		vec4 toward = AT_CUBEMAP_PASS ? reflected_sun : sky_sun_toward;
		vec4 light = AT_CUBEMAP_PASS ? reflected_light : sky_sun_light;
		if (light.a > 0.0) {
			float sun_angle = dot(toward.xyz, EYEDIR);
			float sun_size = cos(toward.w);
			if (sun_angle > sun_size) {
				color = light.rgb * light.a;
			} else if (sun_angle > sun_angle_max) {
				float c2 = (sun_size - sun_angle) / (sun_size - sun_angle_max);
				color = mix(color, light.rgb * light.a, clamp(pow(1.0 - c2, inv_sun_curve), 0.0, 1.0));
			}
		}
	}
	COLOR = color;
}
