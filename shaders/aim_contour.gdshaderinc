// 0.0.8.103 (#311, demande de l'utilisateur : « seulement la surface visible où on creuse ») : le contour de visée est
// dessiné sur le sol lui-même (et sur l'herbe, les rochers, les cailloux qui s'y trouvent) : seulement les surfaces
// visibles, jamais un cube dans le vide. world.gd (_update_aim_box) donne jusqu'à 4 sous-cellules du geste :
// aim_cell_a à d (centre en mètres, w à 1 si utilisée), leur demi-taille commune (aim_half.xyz ; w à 1 : contour montré)
// (w : 0 rien, sinon 1 + l'axe visé : 1 x, 2 y, 3 z) et la teinte (aim_tint : rgb, a = part du fond). Variables globales (project.godot, [shader_globals]) : un seul réglage
// pour tous les shaders, sur PC comme sur le Web.
global uniform vec4 aim_cell_a;
global uniform vec4 aim_cell_b;
global uniform vec4 aim_cell_c;
global uniform vec4 aim_cell_d;
global uniform vec4 aim_half;
global uniform vec4 aim_tint;

// Part du trait blanc (bord de la zone), très léger.
const float AIM_LINE = 0.32;

bool aim_in_cell(vec3 q, vec4 cell, vec3 half_size) {
	return cell.w > 0.5 && all(lessThanEqual(abs(q - cell.xyz), half_size));
}

bool aim_inside(vec3 q, vec3 half_size) {
	return aim_in_cell(q, aim_cell_a, half_size) || aim_in_cell(q, aim_cell_b, half_size)
		|| aim_in_cell(q, aim_cell_c, half_size) || aim_in_cell(q, aim_cell_d, half_size);
}

// Couleur avec le contour : fond teinté à l'intérieur, trait blanc fin au bord (width : épaisseur en mètres).
vec3 aim_apply_size(vec3 color, vec3 q, float width, vec3 half_size) {
	if (!aim_inside(q, half_size)) {
		return color;
	}
	// Pas de trait sur l'axe visé (le dessus et le dessous de la zone ne sont pas son bord).
	float axis = floor(aim_half.w + 0.5);
	float wx = axis == 1.0 ? 0.0 : width;
	float wy = axis == 2.0 ? 0.0 : width;
	float wz = axis == 3.0 ? 0.0 : width;
	bool edge = !aim_inside(q + vec3(wx, 0.0, 0.0), half_size) || !aim_inside(q - vec3(wx, 0.0, 0.0), half_size)
		|| !aim_inside(q + vec3(0.0, wy, 0.0), half_size) || !aim_inside(q - vec3(0.0, wy, 0.0), half_size)
		|| !aim_inside(q + vec3(0.0, 0.0, wz), half_size) || !aim_inside(q - vec3(0.0, 0.0, wz), half_size);
	color = mix(color, aim_tint.rgb, aim_tint.a);
	return edge ? mix(color, vec3(1.0), AIM_LINE) : color;
}

vec3 aim_apply(vec3 color, vec3 q, float width) {
	if (aim_half.w < 0.5) {
		return color;
	}
	return aim_apply_size(color, q, width, aim_half.xyz);
}

// Brins d'herbe : seulement la place au sol (x, z), toute leur hauteur.
vec3 aim_apply_ground(vec3 color, vec3 q, float width) {
	if (aim_half.w < 0.5) {
		return color;
	}
	return aim_apply_size(color, q, width, vec3(aim_half.x, 100.0, aim_half.z));
}
