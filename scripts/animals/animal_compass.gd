extends Control
# 0.0.9.40 (#391) : la boussole des animaux à l'écran (animal_detector.gd), vue de face ; les aiguilles tournent avec le
# regard, la distance est dessous.
# - Boussole d'une espèce : son image au centre, une aiguille.
# - Boussole de tous les animaux : une aiguille par espèce, sa petite image au bout ; au centre, la patte (tous : la plus
#   proche passe devant, entourée d'ambre, c'est sa distance) ou l'espèce choisie, qui passe devant toutes les autres.
# Et la liste des animaux, montrée un moment après Tab, ou tant qu'on y choisit (clic droit). Redessinée seulement quand
# quelque chose change.
const AnimalDetector = preload("res://scripts/animals/animal_detector.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
# Molette, la liste ouverte au clic droit (comme le menu B + T) : l'animal d'après (1) ou d'avant (-1).
signal moved(step: int)
const DIAL := 112.0
# Mesures du modèle (generer_boussole.py), en part de l'image du cadran.
const NEEDLE := 0.782
const CENTRE := 0.436
const PEEK_SECONDS := 2.5
const OPEN_SECONDS := 5.0
const TURN_SPEED := 14.0
# Les petites images au bout des aiguilles, posées sur le cercle de bois : place (part du cadran) et tailles.
const BUBBLE_AT := 0.5
const BUBBLE := 23.0
const BUBBLE_MAIN := 32.0
var text_scale := 1.0
var species := ""
var picture: Texture2D
var distance := ""
# Boussole d'une seule espèce (sinon : de tous les animaux) ; all : « tous » (la patte), aucune espèce choisie.
var alone := false
var all := false
# L'animal dont on donne la distance existe dans ce monde.
var found := false
# Direction de chaque espèce montrée (0 : devant, positif : à droite) et ordre du dessin (la dernière devant).
var angles := {}
var order: Array = []
var list := Choices.new()
var list_left := 0.0
# Liste ouverte au clic droit : la molette y choisit (sinon elle change de case, comme d'habitude).
var choosing := false

func _init() -> void:
	name = "BoussoleAnimaux"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(list)
	list.visible = false
	resize_to(1.0)

func resize_to(value: float) -> void:
	text_scale = value
	custom_minimum_size = Vector2.ONE * DIAL * text_scale
	size = custom_minimum_size
	list.resize_to(text_scale)
	list.position = Vector2((size.x - list.size.x) * 0.5, size.y + 44.0 * text_scale)
	queue_redraw()

# Ce que les images du bout des aiguilles prennent au-dessus du cadran.
func margin() -> float:
	return 0.0 if alone else (BUBBLE_MAIN * 0.5 + 2.0 - (0.5 - BUBBLE_AT) * DIAL) * text_scale

# ranked : le classement (animal_detector.gd) ; wanted : l'espèce voulue ("" : tous) ; single : la boussole d'une seule
# espèce ; toward : la direction de chaque espèce à montrer. Les aiguilles y vont en glissant un peu, comme des vraies.
func show_animals(ranked: Array, wanted: String, single: bool, toward: Dictionary, delta: float) -> void:
	var entry := AnimalDetector.shown(ranked, wanted)
	var seen := str(entry[1]) if not entry.is_empty() else wanted
	var text := "%d m" % roundi(float(entry[0])) if not entry.is_empty() else "—"
	# De la plus lointaine à la plus proche ; celle qu'on suit en dernier : devant les autres.
	var rows: Array = ranked.map(func(row: Array) -> String: return str(row[1])).filter(func(kind: String) -> bool: return toward.has(kind))
	rows.reverse()
	if rows.has(seen):
		rows.erase(seen)
		rows.append(seen)
	var changed := seen != species or text != distance or alone != single or all != wanted.is_empty() or found == entry.is_empty() or rows != order
	if picture == null or seen != species or all != wanted.is_empty():
		picture = AnimalDetector.centre("" if wanted.is_empty() else seen)
	var share := 1.0 - exp(-TURN_SPEED * delta) if delta > 0.0 else 1.0
	for kind: String in toward:
		var turned: float = lerp_angle(angles[kind], toward[kind], share) if angles.has(kind) else toward[kind]
		if not angles.has(kind) or absf(angle_difference(turned, angles[kind])) >= 0.002:
			angles[kind] = turned
			changed = true
	for kind: String in angles.keys():
		if not toward.has(kind):
			angles.erase(kind)
	if not changed:
		return
	species = seen
	distance = text
	alone = single
	all = wanted.is_empty()
	found = not entry.is_empty()
	order = rows
	queue_redraw()

func show_list(ranked: Array, chosen: String, choose: bool) -> void:
	choosing = choose
	list_left = OPEN_SECONDS if choose else PEEK_SECONDS
	list.show_choices(ranked, chosen)
	list.visible = true

func close_list() -> void:
	choosing = false
	list.visible = false

# Liste ouverte au clic droit : la molette y choisit, un clic ou Échap la ferme (Échap n'ouvre pas la pause).
func _input(event: InputEvent) -> void:
	if not choosing or not is_visible_in_tree():
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			moved.emit(-1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			moved.emit(1)
		else:
			close_list()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]:
		close_list()
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not list.visible:
		return
	list_left -= delta
	if list_left <= 0.0 or not visible:
		close_list()

func _draw() -> void:
	var side := DIAL * text_scale
	var middle := Vector2.ONE * side * 0.5
	var dial := MenuImages.texture("boussole_cadran")
	if dial != null:
		draw_texture_rect(dial, Rect2(Vector2.ZERO, Vector2.ONE * side), false)
	var blade := MenuImages.texture("boussole_aiguille")
	for kind: String in order:
		if blade != null and kind == species and not all:
			draw_set_transform(middle, angles[kind])
			draw_texture_rect(blade, Rect2(-Vector2.ONE * side * NEEDLE * 0.5, Vector2.ONE * side * NEEDLE), false)
			draw_set_transform(Vector2.ZERO)
		else:
			_small_blade(middle, side, angles[kind])
	if picture != null:
		var wide := side * CENTRE
		draw_texture_rect(picture, Rect2(middle - Vector2.ONE * wide * 0.5, Vector2.ONE * wide), false, Color.WHITE if found else Color(0.5, 0.5, 0.5))
	if not alone:
		for kind: String in order:
			_bubble(kind, middle + Vector2.UP.rotated(angles[kind]) * side * BUBBLE_AT, kind == species)
	# La distance, sur une plaquette de bois en bas du cadran (sous les images, sur la boussole de tous les animaux).
	var font := ThemeDB.fallback_font
	var px := roundi(15 * text_scale)
	var text_width := font.get_string_size(distance, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var plate := Rect2(middle.x - text_width * 0.5 - 8.0 * text_scale, side + (-14.0 * text_scale if alone else margin()), text_width + 16.0 * text_scale, 21.0 * text_scale)
	var wood := StyleBoxFlat.new()
	wood.bg_color = Color("#4a2f1a")
	wood.border_color = Color("#d8a94a")
	wood.set_border_width_all(maxi(1, roundi(1.5 * text_scale)))
	wood.set_corner_radius_all(roundi(9 * text_scale))
	draw_style_box(wood, plate)
	draw_string(font, Vector2(plate.position.x + 8.0 * text_scale, plate.end.y - 5.5 * text_scale), distance, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("#ffe9c0"))

# Une petite lame de laiton, du centre vers le bord (deux faces, bord sombre).
func _small_blade(middle: Vector2, side: float, angle: float) -> void:
	var way := Vector2.UP.rotated(angle)
	var across := Vector2.RIGHT.rotated(angle)
	var foot := middle + way * side * CENTRE * 0.47
	var tip := middle + way * side * NEEDLE * 0.5
	var wide := side * 0.055
	draw_colored_polygon(PackedVector2Array([foot - across * wide, tip, foot]), Color("#ffe9b0"))
	draw_colored_polygon(PackedVector2Array([foot, tip, foot + across * wide]), Color("#d8a94a"))
	draw_polyline(PackedVector2Array([foot - across * wide, tip, foot + across * wide]), Color("#4a2f0c"), 1.5 * text_scale, true)

# L'image d'une espèce au bout de son aiguille ; celle qu'on suit, plus grande et entourée d'ambre.
func _bubble(kind: String, at: Vector2, main: bool) -> void:
	var wide := (BUBBLE_MAIN if main else BUBBLE) * text_scale
	draw_circle(at, wide * 0.5 + (2.5 if main else 1.5) * text_scale, Color("#ffc766") if main else Color("#4a2f1a"), true, -1.0, true)
	var texture := AnimalDetector.centre(kind)
	if texture != null:
		draw_texture_rect(texture, Rect2(at - Vector2.ONE * wide * 0.5, Vector2.ONE * wide), false)

# La liste : la patte (tous), puis chaque espèce ; celle qu'on suit entourée d'ambre, sa distance dessous ; les absentes de
# ce monde en gris.
class Choices extends Control:
	const ICON := 46.0
	const GAP := 6.0
	const EDGE := 8.0
	var text_scale := 1.0
	var chosen := ""
	var distances := {}

	func _init() -> void:
		name = "ListeAnimaux"
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func resize_to(value: float) -> void:
		text_scale = value
		var count := AnimalDetector.choices().size()
		size = Vector2(EDGE * 2.0 + count * ICON + (count - 1) * GAP, EDGE * 2.0 + ICON + 14.0) * text_scale
		queue_redraw()

	func show_choices(ranked: Array, current: String) -> void:
		chosen = current
		distances = {}
		for entry: Array in ranked:
			distances[str(entry[1])] = roundi(float(entry[0]))
		queue_redraw()

	func present(species: String) -> bool:
		return species.is_empty() or distances.has(species)

	func _draw() -> void:
		var back := StyleBoxFlat.new()
		back.bg_color = Color(0.16, 0.1, 0.06, 0.86)
		back.border_color = Color("#7a5230")
		back.set_border_width_all(maxi(1, roundi(2 * text_scale)))
		back.set_corner_radius_all(roundi(12 * text_scale))
		draw_style_box(back, Rect2(Vector2.ZERO, size))
		var font := ThemeDB.fallback_font
		var px := roundi(11 * text_scale)
		var at := Vector2.ONE * EDGE * text_scale
		var side := ICON * text_scale
		for species: String in AnimalDetector.choices():
			var here := present(species)
			var texture: Texture2D = AnimalDetector.centre(species)
			if texture != null:
				draw_texture_rect(texture, Rect2(at, Vector2.ONE * side), false, Color.WHITE if here else Color(0.45, 0.45, 0.45, 0.45))
			if species == chosen:
				draw_arc(at + Vector2.ONE * side * 0.5, side * 0.5 + 1.5 * text_scale, 0.0, TAU, 40, Color("#ffc766"), 3.0 * text_scale, true)
			var text := "%d m" % int(distances[species]) if distances.has(species) else ("" if species.is_empty() else "—")
			var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			draw_string(font, Vector2(at.x + (side - wide) * 0.5, at.y + side + 12.5 * text_scale), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("#ffe9c0") if here else Color(1, 1, 1, 0.4))
			at.x += side + GAP * text_scale
