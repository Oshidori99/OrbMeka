// 0.0.9.7 (#249) : oiseaux d'ambiance, dessinés en série (scripts/nature/nature_life.gd). Modèle de Blender
// (sources_blender/animaux/oiseaux.py) : ses ailes à demi ouvertes commencent à « wing_from » m du milieu. Ici, par la
// carte graphique : posé, l'oiseau replie ses ailes le long du corps ; en vol, elles battent vite. Les couleurs du modèle
// (couleurs des sommets) sont multipliées par celle de chaque oiseau (moineau, merle, mésange…).
// INSTANCE_CUSTOM : r = vol (0 posé, 1 en vol), g = décalage du battement.
// La chouette (shaders, même fichier : « head_from » > 0) : la tête tourne doucement (b : angle voulu, en tours).
shader_type spatial;
render_mode cull_back;

uniform float wing_from = 0.021;
uniform float wing_pivot_y = 0.056;
uniform float head_from = 0.0;

varying vec3 tint;

void vertex() {
	// Avec une MultiMesh, Godot a déjà multiplié COLOR par la couleur de l'oiseau.
	tint = COLOR.rgb;
	float flying = INSTANCE_CUSTOM.r;
	if (head_from > 0.0) {
		if (VERTEX.y > head_from) {
			float turn = (INSTANCE_CUSTOM.b + 0.08 * sin(TIME * 0.7 + INSTANCE_CUSTOM.g * 6.0)) * 6.2831853;
			float c = cos(turn);
			float s = sin(turn);
			VERTEX.xz = vec2(VERTEX.x * c + VERTEX.z * s, -VERTEX.x * s + VERTEX.z * c);
			NORMAL.xz = vec2(NORMAL.x * c + NORMAL.z * s, -NORMAL.x * s + NORMAL.z * c);
		}
	} else if (abs(VERTEX.x) > wing_from) {
		float side = sign(VERTEX.x);
		float beat = sin(TIME * 34.0 + INSTANCE_CUSTOM.g * 6.2831853);
		// Posé : ailes repliées (trois fois moins larges, un peu tombantes, rangées vers l'arrière) ; en vol : battement
		// de -0,7 à +0,9 rad.
		float angle = mix(-0.5, 0.1 + 0.8 * beat, flying);
		float c = cos(angle);
		float s = sin(angle);
		float reach = abs(VERTEX.x) - wing_from;
		vec2 arm = vec2(reach * mix(0.3, 1.0, flying), VERTEX.y - wing_pivot_y);
		vec2 turned = vec2(arm.x * c - arm.y * s, arm.x * s + arm.y * c);
		VERTEX.x = side * (wing_from + turned.x);
		VERTEX.y = wing_pivot_y + turned.y;
		VERTEX.z -= (1.0 - flying) * 0.7 * reach;
	}
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 0.8;
}
