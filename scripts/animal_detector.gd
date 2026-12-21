extends RefCounted
# 0.0.9.29 (#377, choix de l'utilisateur, 20 et 21.12) : le détecteur d'animaux, un orbe ambre de l'onglet Animaux du
# Créatif (aussi en Survie s'il est dans l'inventaire). Tenu en main : une boussole en haut de l'écran pointe vers
# l'animal le plus proche, avec l'image de son espèce (nom au survol) et sa distance en mètres. Clic droit : l'espèce
# suivante, de la plus proche à la plus lointaine (ex. renards à 10 m, puis rats démons à 20 m, puis piranhas à 200 m),
# autant de fois qu'on veut, puis on revient à la plus proche.
# Léger : la recherche se fait REFRESH fois par seconde (pas à chaque image) ; seule la flèche tourne à chaque image.
# Animaux connus du monde entier : les membres des familles déjà simulées (leur vraie place), sinon le centre du
# territoire de la famille (tiré de la graine). Dessin propre à OrbMeka (une boule et son anneau, comme l'orbe de retour).
const ID := "detecteur_animaux"
const COLOR := Color("#f2a93b")
const REFRESH := 0.25

static var _mesh: ArrayMesh

# Même forme que l'orbe de retour (boule cerclée d'un anneau doré), en ambre.
static func mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var base: ArrayMesh = load("res://scripts/return_orb.gd").mesh()
	_mesh = base.duplicate()
	var ball: StandardMaterial3D = base.surface_get_material(0).duplicate()
	ball.albedo_color = COLOR
	ball.emission = COLOR
	_mesh.surface_set_material(0, ball)
	return _mesh

static func is_detector(value: Dictionary) -> bool:
	return value.get("objet", "") == ID

# Espèces présentes, de la plus proche à la plus lointaine : [[distance, espèce, place (Vector3)]].
static func ranking(manager: Object, from: Vector3) -> Array:
	var best := {}
	if manager == null:
		return []
	for family in manager.families:
		var place := Vector3(family.home.x, from.y, family.home.y)
		var distance := Vector2(from.x, from.z).distance_to(family.home)
		if family.born and not family.members.is_empty():
			distance = INF
			for animal in family.members:
				var here: float = animal.position.distance_to(from)
				if here < distance:
					distance = here
					place = animal.position
		if not best.has(family.species) or distance < float(best[family.species][0]):
			best[family.species] = [distance, family.species, place]
	var result: Array = best.values()
	result.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] if a[0] != b[0] else str(a[1]) < str(b[1]))
	return result

# Après « current » dans le classement : l'espèce suivante (la plus proche après la fin du classement).
static func next_species(ranked: Array, current: String) -> String:
	if ranked.is_empty():
		return ""
	var index := -1
	for position in range(ranked.size()):
		if str(ranked[position][1]) == current:
			index = position
	return str(ranked[(index + 1) % ranked.size()][1])

# Ce que montre la boussole : l'espèce choisie, sinon la plus proche ([] : aucun animal).
static func shown(ranked: Array, chosen: String) -> Array:
	for entry: Array in ranked:
		if str(entry[1]) == chosen:
			return entry
	return ranked[0] if not ranked.is_empty() else []

# La boussole : image de l'espèce (nom au survol), flèche qui tourne avec le regard, distance dessous.
class Compass extends PanelContainer:
	var portrait := TextureRect.new()
	var arrow := Arrow.new()
	var distance := Label.new()

	func _init() -> void:
		name = "DetecteurAnimaux"
		mouse_filter = Control.MOUSE_FILTER_PASS
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.06, 0.05, 0.1, 0.72)
		style.border_color = COLOR
		style.set_border_width_all(2)
		style.set_corner_radius_all(14)
		style.set_content_margin_all(6)
		add_theme_stylebox_override("panel", style)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		add_child(row)
		portrait.custom_minimum_size = Vector2(52, 52)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.mouse_filter = Control.MOUSE_FILTER_STOP
		row.add_child(portrait)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 0)
		row.add_child(column)
		arrow.custom_minimum_size = Vector2(52, 34)
		column.add_child(arrow)
		distance.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		distance.add_theme_font_size_override("font_size", 15)
		distance.add_theme_color_override("font_color", Color(1, 0.94, 0.8))
		column.add_child(distance)

	# angle : direction de l'animal par rapport au regard (0 : devant, positif : à droite).
	func show_entry(entry: Array, angle: float) -> void:
		if entry.is_empty():
			portrait.texture = null
			portrait.tooltip_text = ""
			distance.text = "—"
			arrow.visible = false
			return
		var info: Dictionary = load("res://scripts/animal_species.gd").SPECIES.get(str(entry[1]), {})
		var path := str(info.get("portrait", ""))
		portrait.texture = load(path) if not path.is_empty() and ResourceLoader.exists(path) else null
		portrait.tooltip_text = "%s (clic droit : un autre animal)" % str(info.get("name", ""))
		distance.text = "%d m" % roundi(float(entry[0]))
		arrow.visible = true
		arrow.turn(angle)

class Arrow extends Control:
	var angle := 0.0

	func turn(value: float) -> void:
		if not is_equal_approx(value, angle):
			angle = value
			queue_redraw()

	func _draw() -> void:
		var middle := size * 0.5
		var reach := minf(size.x, size.y) * 0.46
		draw_arc(middle, reach, 0.0, TAU, 28, Color(COLOR, 0.45), 1.5, true)
		var tip := middle + Vector2.UP.rotated(angle) * reach
		var back := middle - Vector2.UP.rotated(angle) * reach * 0.45
		var side := Vector2.RIGHT.rotated(angle) * reach * 0.38
		draw_colored_polygon(PackedVector2Array([tip, middle + side * 0.9 - Vector2.UP.rotated(angle) * reach * 0.15, back, middle - side * 0.9 - Vector2.UP.rotated(angle) * reach * 0.15]), COLOR)
