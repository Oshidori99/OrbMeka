extends Button
# 0.1.2.6 (#370) : une case du panneau du pinceau (brush_menu.gd) : son image et son nom, dessinés d'un coup (un seul nœud par
# case). Debout (l'image au-dessus du nom) ou couchée (l'image à gauche) ; sans image, le nom seul. Le fond et le bord sont ceux
# des boutons (ui_theme.gd).
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const YES := Color("#2fa35a")
# Une image sur Non : pâle, mais on voit encore ce qu'elle propose ; et celle d'une case qui ne sert pas maintenant.
const NO_IMAGE := Color(0.8, 0.8, 0.86, 0.62)
const DISABLED_IMAGE := Color(0.55, 0.55, 0.62, 0.38)
const STAR := "reglage_qualite"
const INK := Color("#2a1f3a")
const PAD := 6.0
# Entre le nom et le bord de sa case, de chaque côté.
const CAPTION_EDGE := 8.0
# Entre les mots ; un mot trop long pour sa case se coupe.
const BREAKS := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
# Les petits dessins faits ici (« vue » : une place, pour un dessin posé dessus) ; les autres noms : assets/ui/menus.
const GLYPHS := ["clic_gauche", "clic_droit", "garder_encore", "valider", "vue"]

var image := ""
var caption := ""
# Son image existe ; sinon, le nom prend toute la place.
var pictured := false
var side := 48.0
var font_px := 13
var wide := 0.0
var lying := false:
	set(value):
		lying = value
		fit()
# Une case Oui / Non : coche verte, ou image éteinte et rond vide.
var yes_no := false
var on := true
var star := false:
	set(value):
		star = value
		fit()
# Debout : les lignes gardées pour le nom.
var lines := 2:
	set(value):
		lines = value
		fit()
# En haut à droite : un petit chiffre (les pinceaux d'un dossier).
var badge := ""
# Le signe montré si l'image manque et que la case n'a pas de nom.
var spare := ""

func _init(image_name := "", text_shown := "", image_side := 48.0, text_px := 13) -> void:
	image = image_name
	caption = text_shown
	side = roundf(image_side)
	font_px = text_px
	toggle_mode = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pictured = not image.is_empty()
	check_image()

# Une image qui manque : le nom prend sa place. Pas pendant la lecture (read_ahead) : le panneau le redemande après.
func check_image() -> void:
	if pictured and not image in GLYPHS and not MenuImages.reading() and MenuImages.texture(image) == null:
		pictured = false
		if caption.is_empty():
			caption = spare
		fit()
	queue_redraw()

# Choisie ou non, sur Oui ou non ; faded : ce que fait Auto, un peu effacé.
func show_state(chosen: bool, yes := true, faded := false) -> void:
	set_pressed_no_signal(chosen)
	modulate.a = 0.7 if faded else 1.0
	if on != yes:
		on = yes
		queue_redraw()

func _line() -> float:
	return get_theme_default_font().get_height(font_px)

func _ready() -> void:
	fit()

# Sa place (un bouton ne connaît que son texte et son icône) ; jamais moins large que demandé (wide).
func fit() -> void:
	# Pas encore posée : _ready le fera, une seule fois et avec la bonne police.
	if not is_inside_tree():
		return
	custom_minimum_size = _needed().max(Vector2(wide, 0.0))
	queue_redraw()

func _needed() -> Vector2:
	if lying:
		var parts := PackedFloat32Array()
		if pictured:
			parts.append(side)
		if not caption.is_empty():
			parts.append(ceilf(get_theme_default_font().get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x))
		if star or yes_no:
			parts.append(font_px * 1.5)
		var long := PAD * (parts.size() + 1)
		for part in parts:
			long += part
		return Vector2(long, maxf(side, _line()) + PAD)
	return Vector2(side + PAD * 2.0, side + (_line() * lines if not caption.is_empty() else 0.0) + PAD * 1.5)

func _tint() -> Color:
	return DISABLED_IMAGE if disabled else (Color.WHITE if on else NO_IMAGE)

func _color() -> Color:
	return get_theme_color("font_disabled_color" if disabled else ("font_pressed_color" if button_pressed else "font_color"))

func _draw() -> void:
	var font := get_theme_default_font()
	if lying:
		var x := PAD
		if pictured:
			_picture(image, Rect2(x, (size.y - side) * 0.5, side, side), _tint())
			x += side + PAD
		draw_string(font, Vector2(x, (size.y - _line()) * 0.5 + font.get_ascent(font_px)), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, _color())
		var end := Vector2(size.x - PAD - font_px * 0.75, size.y * 0.5)
		if yes_no:
			_draw_mark(end, font_px * 0.72)
		elif star:
			_picture(STAR, Rect2(end - Vector2.ONE * font_px * 0.75, Vector2.ONE * font_px * 1.5), Color.WHITE)
		return
	var top := 0.0
	if pictured:
		_picture(image, Rect2((size.x - side) * 0.5, PAD * 0.5, side, side), _tint())
		top = PAD * 0.5 + side
	if not caption.is_empty():
		var room := size.x - CAPTION_EDGE * 2.0
		var tall := font.get_multiline_string_size(caption, HORIZONTAL_ALIGNMENT_CENTER, room, font_px, 2, BREAKS).y
		draw_multiline_string(font, Vector2(CAPTION_EDGE, top + (size.y - top - tall) * 0.5 + font.get_ascent(font_px)), caption, HORIZONTAL_ALIGNMENT_CENTER, room, font_px, 2, Color(_color(), 1.0 if on else 0.85), BREAKS)
	var corner := Vector2(size.x - font_px, font_px)
	if yes_no:
		_draw_mark(corner, font_px * 0.72)
	elif star:
		_picture(STAR, Rect2(corner - Vector2.ONE * font_px * 0.75, Vector2.ONE * font_px * 1.5), Color.WHITE)
	elif not badge.is_empty():
		var wide_badge := font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x
		draw_circle(corner, maxf(font_px * 0.75, wide_badge * 0.5 + 3.0), INK, true, -1.0, true)
		draw_string(font, corner + Vector2(-wide_badge * 0.5, (font.get_ascent(font_px) - font.get_descent(font_px)) * 0.5), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, Color.WHITE)

func _draw_mark(middle: Vector2, radius: float) -> void:
	if on:
		draw_circle(middle, radius + 1.5, Color.WHITE, true, -1.0, true)
		draw_circle(middle, radius, YES, true, -1.0, true)
		draw_polyline(_tick(middle, radius * 0.55), Color.WHITE, maxf(radius * 0.28, 1.5), true)
	else:
		draw_circle(middle, radius, Color(_color(), 0.55), false, 1.5, true)

static func _tick(middle: Vector2, half: float) -> PackedVector2Array:
	return [middle + Vector2(-0.85, 0.0) * half, middle + Vector2(-0.2, 0.65) * half, middle + Vector2(0.9, -0.65) * half]

func _picture(which: String, box: Rect2, tint: Color) -> void:
	var middle := box.get_center()
	var unit := box.size.x
	var line := maxf(unit * 0.05, 1.0)
	match which:
		"clic_gauche", "clic_droit":
			draw_mouse(self, middle, unit, which == "clic_droit")
		"valider":
			draw_polyline(_tick(middle, unit * 0.42), YES.lightened(0.2), maxf(unit * 0.14, 2.0), true)
		"garder_encore":
			var half := unit * 0.3
			var flag: PackedVector2Array = [middle + Vector2(-half, -unit * 0.46), middle + Vector2(half, -unit * 0.46), middle + Vector2(half, unit * 0.46), middle + Vector2(0, unit * 0.22), middle + Vector2(-half, unit * 0.46)]
			draw_colored_polygon(flag, Color("#ee8a3f"))
			flag.append(flag[0])
			draw_polyline(flag, INK, line, true)
			draw_polyline(_tick(middle - Vector2(0, unit * 0.1), unit * 0.2), Color.WHITE, maxf(unit * 0.1, 2.0), true)
		"vue":
			pass
		_:
			# Pas encore lue, ou absente : le panneau redemande la case dès que la lecture est finie (check_image).
			var texture: Texture2D = null if MenuImages.reading() else MenuImages.texture(which)
			if texture != null:
				draw_texture_rect(texture, box, false, tint)

# Une souris vue de dessus, le bouton du clic en couleur.
static func draw_mouse(on_what: CanvasItem, middle: Vector2, unit: float, right: bool) -> void:
	var half := Vector2(unit * 0.3, unit * 0.44)
	var line := maxi(roundi(unit * 0.05), 1)
	for part: Array in [["body", Rect2(middle - half, half * 2.0)], ["click", Rect2(middle + Vector2(0.0 if right else -half.x, -half.y), Vector2(half.x, half.y * 0.95))]]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("#efe8f7") if part[0] == "body" else Color("#ee7a2f")
		box.border_color = INK
		box.set_border_width_all(line)
		if part[0] == "body":
			box.set_corner_radius_all(roundi(half.x * 0.95))
		elif right:
			box.corner_radius_top_right = roundi(half.x * 0.95)
		else:
			box.corner_radius_top_left = roundi(half.x * 0.95)
		on_what.draw_style_box(box, part[1])
