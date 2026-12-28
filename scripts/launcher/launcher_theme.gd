extends RefCounted
# Aspect de l'écran de départ et du launcher (0.1.3.1, #251) : gris neutre, hors de l'ambiance violette du jeu, sombre ou clair
# selon Paramètres → Vidéo → Thème. Tailles et formes : le thème des menus (ui_theme.gd), avec d'autres couleurs.
const UiTheme = preload("res://scripts/menus/ui_theme.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")

const DARK := {
	"screen": UiTheme.LAUNCHER_SCREEN, "panel": UiTheme.LAUNCHER_PANEL, "field": Color("#121419"),
	"button": Color("#353943"), "hover": Color("#454a56"), "edge": Color("#5b616e"), "strong_edge": Color("#9aa0ad"),
	"text": Color("#e6e8ec"), "dim": Color("#a4aab6"), "section": Color("#7fd6c8"),
	"chosen": Color("#5a4a1e"), "chosen_edge": Color("#f0cf7f"), "chosen_text": Color("#ffe7ae"),
	"bar": Color("#4fb08a"),
}
const LIGHT := {
	"screen": Color("#e4e7ec"), "panel": Color("#f7f8fa"), "field": Color("#ffffff"),
	"button": Color("#d3d8e1"), "hover": Color("#c3cad6"), "edge": Color("#7d8593"), "strong_edge": Color("#4d5563"),
	"text": Color("#1b1e25"), "dim": Color("#4f5765"), "section": Color("#1d7468"),
	"chosen": Color("#ffe5a6"), "chosen_edge": Color("#8a5a00"), "chosen_text": Color("#4a2f00"),
	"bar": Color("#2f8a63"),
}

# Un monde par rapport à une version du jeu (sombre, clair) : dans Mes mondes comme dans le launcher.
# Un texte rouge bien lisible, en sombre et en clair (0.1.3.10 : « Mods », demande de l'utilisateur).
const RED := [Color("#ff7a70"), Color("#b3221a")]
const VERSION_COLORS := {"newer": [Color("#ff9d76"), Color("#b23c0a")], "same": [Color("#7ddc8a"), Color("#1c7a35")], "older": [Color("#8fc4f2"), Color("#1f5f9c")], "unknown": [Color("#b3a6c9"), Color("#5e5175")]}

static func palette(mode: String) -> Dictionary:
	return LIGHT if mode == "light" else DARK

# La croix de tout en haut à droite (0.1.3.3, demande de l'utilisateur), blanche sur fond rouge : elle ferme l'application où l'on est et
# ramène au bureau (l'écran de départ) ; sur le bureau, elle ferme OrbMeka. La même partout, menus du jeu compris.
# Sauf une (OrbMeka Bureau 0.3, #499, demande de l'utilisateur) : celle qui ferme OrbMeka Bureau est en bleu foncé, et lui seul a ce fond.
const TO_DESK := "Retour au bureau d'OrbMeka"
const CROSS := {"normal": Color("#c42b1c"), "hover": Color("#e5402f"), "pressed": Color("#8f1d12")}
const CROSS_CLOSES := {"normal": Color("#1c3f94"), "hover": Color("#2b57bf"), "pressed": Color("#122a66")}

static func cross(tip: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = "✕"
	button.tooltip_text = tip
	button.accessibility_name = tip
	button.custom_minimum_size = Vector2(54, 42)
	button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	paint_cross(button, CROSS)
	button.add_theme_stylebox_override("focus", UiTheme._box(Color.TRANSPARENT, 6, Color.WHITE, 2))
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		button.add_theme_color_override(state, Color.WHITE)
	button.add_theme_font_size_override("font_size", 24)
	button.pressed.connect(action)
	return button

static func paint_cross(button: Button, colors: Dictionary) -> void:
	for state: String in colors:
		button.add_theme_stylebox_override(state, UiTheme._box(colors[state], 6, Color("#ffffff", 0.35), 1))

# L'engrenage d'en haut à gauche (0.1.3.3, demande de l'utilisateur ; après la flèche et le titre, s'il y en a) : les paramètres de l'application où l'on est, pas ceux du jeu.
static func gear(tip: String, action: Callable) -> Button:
	var button := Button.new()
	button.theme_type_variation = "LauncherIcon"
	button.icon = MenuImages.texture("reglage_generaux")
	button.expand_icon = true
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	button.tooltip_text = tip
	button.accessibility_name = tip
	button.custom_minimum_size = Vector2(50, 50)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(action)
	return button

# Juste à droite du titre ; le reste de la ligne va au bout.
static func beside_title(title: RichTextLabel, button: Button) -> void:
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.fit_content = true
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_BEGIN

# Seul dans le coin (bureau, Rapport de plantage).
static func in_left_corner(button: Button) -> void:
	button.position = Vector2(22, 14)
	button.size = button.custom_minimum_size

# À la même place sur toutes les pages (celles qui ont une ligne de boutons en haut la mettent au bout).
static func in_corner(button: Button) -> void:
	button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE)
	button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	button.offset_right = -22
	button.offset_top = 14
	button.offset_bottom = 14 + button.get_combined_minimum_size().y

static func build(text_scale: float, mode: String, element_scale := 1.0) -> Theme:
	var theme := UiTheme.build(text_scale, mode, true, element_scale)
	var c := palette(mode)
	UiTheme.spacing = element_scale
	# Boutons, et onglets du haut (LauncherTab) : celui qui est choisi en ocre, comme dans tout le jeu.
	theme.set_type_variation("LauncherTab", "Button")
	for type in ["Button", "LauncherTab"]:
		theme.set_stylebox("normal", type, UiTheme._box(c.button, 6, c.edge, 1))
		theme.set_stylebox("hover", type, UiTheme._box(c.hover, 6, c.strong_edge, 1))
		theme.set_stylebox("pressed", type, UiTheme._box(c.chosen, 6, c.chosen_edge, 2))
		theme.set_stylebox("hover_pressed", type, UiTheme._box(c.chosen, 6, c.chosen_edge, 2))
		theme.set_stylebox("disabled", type, UiTheme._box(Color(c.button, 0.4), 6))
		theme.set_stylebox("focus", type, UiTheme._box(Color.TRANSPARENT, 6, c.chosen_edge, 2))
		for state in ["font_color", "font_hover_color", "font_focus_color"]:
			theme.set_color(state, type, c.text)
		for state in ["font_pressed_color", "font_hover_pressed_color"]:
			theme.set_color(state, type, c.chosen_text)
		theme.set_color("font_disabled_color", type, Color(c.text, 0.45))
		theme.set_font_size("font_size", type, UiTheme.scaled(20, text_scale))
	# Un monde à cocher (launcher_worlds.gd), du moins grave au plus grave : vert, vert-jaune, bleu, orange ; coché, il garde sa couleur.
	var light := 1 if mode == "light" else 0
	for each: Array in [["LauncherWorld_same", VERSION_COLORS.same[light]], ["LauncherWorld_made", [Color("#d3dc6a"), Color("#626a00")][light]], ["LauncherWorld_older", VERSION_COLORS.older[light]], ["LauncherWorld_newer", VERSION_COLORS.newer[light]]]:
		theme.set_type_variation(each[0], "LauncherTab")
		for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			theme.set_color(state, each[0], each[1])
	# Bouton en image d'une ligne : rien autour tant que la souris n'y est pas.
	theme.set_type_variation("LauncherIcon", "Button")
	var small := Vector2(5, 5)
	theme.set_stylebox("normal", "LauncherIcon", UiTheme._box(Color.TRANSPARENT, 6, Color.TRANSPARENT, 1, small))
	theme.set_stylebox("hover", "LauncherIcon", UiTheme._box(c.hover, 6, c.strong_edge, 1, small))
	theme.set_stylebox("pressed", "LauncherIcon", UiTheme._box(c.chosen, 6, c.chosen_edge, 1, small))
	theme.set_stylebox("hover_pressed", "LauncherIcon", UiTheme._box(c.chosen, 6, c.chosen_edge, 1, small))
	theme.set_stylebox("disabled", "LauncherIcon", UiTheme._box(Color.TRANSPARENT, 6, Color.TRANSPARENT, 1, small))
	theme.set_stylebox("focus", "LauncherIcon", UiTheme._box(Color.TRANSPARENT, 6, c.chosen_edge, 2, small))
	# Page Instances : la ligne cliquée, et celle où l'on est (en ocre, comme tout ce qui est choisi).
	for each: Array in [["LauncherPicked", c.hover, c.strong_edge], ["LauncherHere", c.chosen, c.chosen_edge]]:
		theme.set_type_variation(each[0], "Button")
		for state in ["normal", "hover", "pressed"]:
			theme.set_stylebox(state, each[0], UiTheme._box(each[1], 6, each[2], 2))
	# Une application de l'écran de départ.
	theme.set_type_variation("LauncherTile", "Button")
	var wide := Vector2(18, 18)
	theme.set_stylebox("normal", "LauncherTile", UiTheme._box(Color(c.panel, 0.75), 22, Color(c.edge, 0.6), 1, wide))
	theme.set_stylebox("hover", "LauncherTile", UiTheme._box(c.hover, 22, c.chosen_edge, 3, wide))
	theme.set_stylebox("pressed", "LauncherTile", UiTheme._box(c.chosen, 22, c.chosen_edge, 3, wide))
	theme.set_stylebox("focus", "LauncherTile", UiTheme._box(Color.TRANSPARENT, 22, c.chosen_edge, 3, wide))
	# Textes, encadrés et champs.
	for type in ["RichTextLabel", "OrbTitle"]:
		theme.set_color("default_color", type, c.text)
	theme.set_color("font_outline_color", "OrbTitle", c.screen)
	theme.set_color("default_color", "OrbNote", c.dim)
	for type in ["OrbSection", "OrbSubsection"]:
		theme.set_color("default_color", type, c.section)
	theme.set_color("font_shadow_color", "RichTextLabel", Color.TRANSPARENT)
	theme.set_stylebox("panel", "PanelContainer", UiTheme._box(c.panel, 8, Color(c.edge, 0.5), 1, Vector2(12, 10)))
	for state in ["normal", "read_only"]:
		theme.set_stylebox(state, "LineEdit", UiTheme._box(c.field, 6, c.edge, 1))
	theme.set_stylebox("focus", "LineEdit", UiTheme._box(Color.TRANSPARENT, 6, c.chosen_edge, 2))
	theme.set_color("font_color", "LineEdit", c.text)
	theme.set_color("font_placeholder_color", "LineEdit", c.dim)
	theme.set_color("caret_color", "LineEdit", c.text)
	theme.set_color("font_selected_color", "LineEdit", c.text)
	# 0.1.3.2 (#273) : la barre d'un téléchargement.
	theme.set_stylebox("background", "ProgressBar", UiTheme._box(c.field, 6, c.edge, 1, Vector2.ZERO))
	theme.set_stylebox("fill", "ProgressBar", UiTheme._box(c.bar, 6, Color.TRANSPARENT, 0, Vector2.ZERO))
	theme.set_stylebox("scroll", "VScrollBar", UiTheme._box(Color(c.field, 0.6), 3, Color.TRANSPARENT, 0, Vector2(4, 4)))
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		theme.set_stylebox(state, "VScrollBar", UiTheme._box(c.edge if state == "grabber" else c.strong_edge, 3))
	theme.set_color("font_color", "TooltipLabel", c.text)
	theme.set_stylebox("panel", "TooltipPanel", UiTheme._box(c.field, 4, c.edge, 1))
	UiTheme.spacing = 1.0
	return theme
