// 0.0.8.103 (#311, demande de l'utilisateur : « seulement la surface visible où on creuse ») : le contour de visée est
// dessiné sur le sol lui-même (et sur l'herbe, les rochers, les cailloux qui s'y trouvent) : seulement les surfaces
// visibles, jamais un cube dans le vide.
// 0.1.2.6 (#370) : autant de sous-cellules qu'on veut (tunnel, escalier, 2048 en Créatif ; avant : 4 au plus). world.gd
// (_set_aim_surface) les écrit dans une image de 64 × 64 points, refaite seulement quand la visée change : un point par
// colonne (x, puis z), l'une après l'autre, un bit par hauteur (32) ; puis les mêmes colonnes pour les 32 du dessus. Variables globales (project.godot, [shader_globals]), les mêmes sur PC et sur le Web :
// aim_low : la plus petite sous-cellule (xyz) ; w : 0 rien, 1 creuser (la matière sous la surface), -1 poser (l'air devant) ;
// aim_high : la plus grande (xyz) ; aim_tint : teinte (rgb) et part du fond (a).
global uniform sampler2D aim_map : filter_nearest, repeat_disable;
global uniform vec4 aim_low;
global uniform vec4 aim_high;
global uniform vec4 aim_tint;

// Part du trait blanc (bord de la zone), très léger.
const float AIM_LINE = 0.32;

// Le geste prend-il la sous-cellule (50 cm, autour de son point) où est p ?
bool aim_cell(vec3 p) {
	vec3 at = floor(p * 2.0 + 0.5);
	if (any(lessThan(at, aim_low.xyz)) || any(greaterThan(at, aim_high.xyz))) {
		return false;
	}
	ivec3 c = ivec3(at - aim_low.xyz + 0.5);
	ivec3 span = ivec3(aim_high.xyz - aim_low.xyz + 1.5);
	int column = c.x + span.x * (c.z + span.z * (c.y / 32));
	int bits = int(texelFetch(aim_map, ivec2(column % 64, column / 64), 0)[(c.y / 8) % 4] * 255.0 + 0.5);
	return ((bits >> (c.y % 8)) & 1) == 1;
}

// Loin du geste (ou rien à montrer) : aucune lecture.
bool aim_away(vec3 q) {
	return aim_low.w == 0.0 || any(lessThan(q * 2.0, aim_low.xyz - 2.0)) || any(greaterThan(q * 2.0, aim_high.xyz + 2.0));
}

// Fond teinté, trait blanc fin au bord.
vec3 aim_color(vec3 color, bool edge) {
	color = mix(color, aim_tint.rgb, aim_tint.a);
	return edge ? mix(color, vec3(1.0), AIM_LINE) : color;
}

// Une surface est 5 à 55 cm devant le point de sa sous-cellule : deux lectures, juste derrière elle et un peu plus loin.
bool aim_inside(vec3 q, vec3 inward) {
	return aim_cell(q + inward * 0.15) || aim_cell(q + inward * 0.4);
}

// L'axe le plus proche d'une normale, avec son sens.
vec3 aim_axis(vec3 n) {
	vec3 a = abs(n);
	return a.y >= a.x && a.y >= a.z ? vec3(0.0, sign(n.y), 0.0) : (a.x >= a.z ? vec3(sign(n.x), 0.0, 0.0) : vec3(0.0, 0.0, sign(n.z)));
}

// Le sol, un mur, un plafond (normale n). width : épaisseur du trait (m).
vec3 aim_apply(vec3 color, vec3 q, vec3 n, float width) {
	if (aim_away(q)) {
		return color;
	}
	vec3 out_axis = aim_axis(n);
	bool inside = aim_inside(q, out_axis * -aim_low.w);
	// Au fond d'un passage, le bord du geste est dans l'angle (la surface y tourne d'un quart) : le trait suit cet angle.
	vec3 other = aim_axis(n * (vec3(1.0) - abs(out_axis)));
	bool corner = abs(dot(n, out_axis)) - abs(dot(n, other)) < width * 1.6 && aim_inside(q, other * -aim_low.w) != inside;
	if (!inside) {
		return corner ? mix(color, vec3(1.0), AIM_LINE) : color;
	}
	vec3 inward = out_axis * -aim_low.w;
	vec3 side_a = out_axis.x != 0.0 ? vec3(0.0, width, 0.0) : vec3(width, 0.0, 0.0);
	vec3 side_b = out_axis.z != 0.0 ? vec3(0.0, width, 0.0) : vec3(0.0, 0.0, width);
	return aim_color(color, corner || !aim_inside(q + side_a, inward) || !aim_inside(q - side_a, inward)
		|| !aim_inside(q + side_b, inward) || !aim_inside(q - side_b, inward));
}

// Ce qui est posé sur le sol (brins d'herbe : q à leur pied ; cailloux, rochers) : la place au sol, si le geste est à cette hauteur.
bool aim_under(vec3 q) {
	return aim_cell(q) || aim_cell(q - vec3(0.0, 0.5, 0.0));
}

vec3 aim_apply_ground(vec3 color, vec3 q, float width) {
	if (aim_away(q)) {
		return color;
	}
	q.y -= 0.25 * aim_low.w;
	if (!aim_under(q)) {
		return color;
	}
	return aim_color(color, !aim_under(q + vec3(width, 0.0, 0.0)) || !aim_under(q - vec3(width, 0.0, 0.0))
		|| !aim_under(q + vec3(0.0, 0.0, width)) || !aim_under(q - vec3(0.0, 0.0, width)));
}
