extends Control
# 0.1.1.3 (#286, #287) : un petit clavier dessiné : la lettre de chaque touche pour le clavier dont le jeu se sert, la touche
# demandée (sable) et les touches reçues (turquoise). On voit tout de suite si le dessin ressemble à son clavier.
const Controls = preload("res://scripts/menus/controls.gd")
const UiTheme = preload("res://scripts/menus/ui_theme.gd")

# Rangées : [décalage à gauche, en touches, puis les places] ; WIDTHS : les touches plus larges.
const ROWS := [
	[1.5, KEY_Q, KEY_W, KEY_E, KEY_R, KEY_T, KEY_Y, KEY_U, KEY_I, KEY_O, KEY_P],
	[1.75, KEY_A, KEY_S, KEY_D, KEY_F, KEY_G, KEY_H, KEY_J, KEY_K, KEY_L, KEY_SEMICOLON],
	[0.0, KEY_SHIFT, KEY_Z, KEY_X, KEY_C, KEY_V, KEY_B, KEY_N, KEY_M],
	[0.0, KEY_CTRL, KEY_ALT, KEY_SPACE],
]
const WIDTHS := {KEY_SHIFT: 2.25, KEY_CTRL: 1.75, KEY_ALT: 1.5, KEY_SPACE: 5.0}
const COLUMNS := 11.75
const GAP := 0.1

var mode := "default"
# Places demandées et reçues : [KEY_W, …].
var wanted: Array = []
var held: Array = []

func show_keys(asked: Array, pressed: Array) -> void:
	wanted = asked
	held = pressed
	queue_redraw()

func _draw() -> void:
	var colors := UiTheme.palette(mode)
	var key := minf(size.x / COLUMNS, size.y / ROWS.size())
	var left := (size.x - key * COLUMNS) / 2.0
	var font := get_theme_default_font()
	var font_size := maxi(8, int(key * 0.42))
	for row in range(ROWS.size()):
		var x: float = left + ROWS[row][0] * key
		for place: int in ROWS[row].slice(1):
			var width: float = WIDTHS.get(place, 1.0) * key
			var box := StyleBoxFlat.new()
			box.set_corner_radius_all(int(key * 0.14))
			box.bg_color = colors.section if place in held else (colors.accent if place in wanted else colors.button)
			box.border_color = colors.button_edge
			box.border_width_bottom = maxi(1, int(key * 0.08))
			var rect := Rect2(x, row * key, width - key * GAP, key * (1.0 - GAP))
			draw_style_box(box, rect)
			var text := Controls.part_label({"key": place})
			# Sur le Web, seules les lettres sont connues : pas de nom inventé pour le reste.
			if text.length() == 1 or WIDTHS.has(place):
				var ink: Color = colors.title_outline if (place in held or place in wanted) and mode != "light" else (Color.WHITE if place in held or place in wanted else colors.text)
				draw_string(font, Vector2(rect.position.x, rect.position.y + rect.size.y / 2.0 + font_size * 0.36), text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, ink)
			x += width
