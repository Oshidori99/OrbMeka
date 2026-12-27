extends Control
# L'application « Mods » (0.1.3.10, #443, choix de l'utilisateur) : elle annonce la version 0.2, rien d'autre. Aucun dossier n'est créé, rien n'est lu.
# Posée par start_screen.gd.
const Instances = preload("res://scripts/launcher/instances.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
# « Peut-être » : une idée, rien de promis (demande de l'utilisateur, 27.12). « version du jeu », comme partout : OrbMeka Bureau a ses propres numéros. « jeu » et le numéro ne se séparent pas en fin de ligne.
const SOON := "Peut-être disponible à partir de la version du jeu\u00a00.2"
const SOON_WEB := "Seulement sur Windows, peut-être à partir de la version du jeu\u00a00.2"
const PICTURE := 230.0

var words: Label

# Sur le panneau du bureau aussi.
static func when() -> String:
	return SOON if Instances.on() else SOON_WEB

func _ready() -> void:
	name = "ModsPage"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 22)
	center.add_child(column)
	var picture := TextureRect.new()
	picture.texture = MenuImages.texture("launcher_depart_mods")
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(PICTURE, PICTURE)
	column.add_child(picture)
	words = Label.new()
	words.text = when()
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(words)
	resized.connect(func() -> void: column.custom_minimum_size.x = minf(size.x - 44.0, 900.0))

func use_theme(made: Theme, mode: String) -> void:
	theme = made
	words.add_theme_color_override("font_color", LauncherTheme.RED[int(mode == "light")])
	words.add_theme_font_size_override("font_size", roundi(get_theme_font_size("normal_font_size", "RichTextLabel") * 1.4))
