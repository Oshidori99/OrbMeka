extends Control
# 0.1.2.6 (#370, demandes de l'utilisateur) : le panneau du pinceau (Alt + B), depuis le bas de l'écran, seulement la hauteur
# nécessaire, un peu transparent : le monde reste visible. Très gros texte : il grandit jusqu'en haut, puis défile.
# De haut en bas : les deux clics (onglets) avec Auto, les dossiers et les pinceaux du joueur ; quoi faire (cases Oui / Non), et à
# part Récupérer / Jeter ; la forme, ses tailles (la marche d'un escalier dessous ; aussi à la souris) et son dessin, la limite ; la
# tourner (quarts de tour, à la vue, à la souris), la placer (à la souris, aux pieds, décalage) et tout remettre.
# Clic droit (0.1.3.11, #439, #504) : ses actions à la place de celles du gauche, puis les mêmes groupes aux mêmes places, qui règlent
# gestures.right (shown) ; Même matière / Matières différentes à la place de Même matière / Tout. Aplanir et Lisser n'ont qu'une largeur
# (player.brush_size), au même endroit que les tailles. Un pinceau gardé contient les deux clics.
# « Par défaut » (0.1.3.11) : la forme, ses tailles et sa place en gris, seules les actions se changent. Le dessin de la forme : clic, copier ;
# clic droit, coller (aussi Ctrl + C et Ctrl + V), d'un onglet ou d'un pinceau à l'autre.
# « Survie », entre lui et Auto, en Créatif seulement : un interrupteur, pas un pinceau : les limites de la Survie sur n'importe quel pinceau.
# Les temporaires (0.1.3.11) : après les pinceaux gardés, en gris. La ligne du haut a deux parties (demande de l'utilisateur) : les pinceaux et les
# dossiers, qui défilent de côté ; à droite, toujours là et aux mêmes places : « Garder » au-dessus de « Temporaire » (un clic, sans nom à écrire),
# l'encadré gris de ce qui change le pinceau en main (_tools_box), et l'engrenage, sans fond : combien de temps restent les temporaires, et « Tout supprimer ».
# Rien n'est caché derrière un bouton (demande de l'utilisateur) : ce qui ne se voit pas semble ne pas exister.
# Souris : clic. Clavier : flèches et Tab, Entrée ou Espace. Molette : d'une case à l'autre ; sur un nombre, elle le change.
# Les règles sont dans scripts/player/brush.gd (player.gestures) : ici, seulement les montrer et les changer. Rien n'est fait
# avant la première ouverture. Une case : brush_tile.gd ; le dessin de la forme : brush_shape_view.gd.
signal closed

const Brush = preload("res://scripts/player/brush.gd")
const Shapes = preload("res://scripts/terrain/gesture_shapes.gd")
const Tile = preload("res://scripts/items/brush_tile.gd")
const ShapeView = preload("res://scripts/items/brush_shape_view.gd")
const UiTheme = preload("res://scripts/menus/ui_theme.gd")
const Look = preload("res://scripts/menus/look.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const Inventory = preload("res://scripts/items/inventory.gd")

const ACTION_IMAGES := {"creuser": "creuser", "casser": "casser_objets", "materiaux": "pinceau_materiaux", "objets": "pinceau_objets",
	"transformations": "pinceau_transformations", "originaux": "pinceau_originaux", "frapper": "frapper"}
const KEEP := [[true, "Récupérer", "pinceau_recuperer", "Dans les mains et les poches"], [false, "Jeter", "pinceau_jeter", "Reste au sol, le même temps"]]
const SHAPES := {
	Shapes.CUBE: ["Cube", "Les trois côtés ensemble"],
	Brush.BOX: ["Pavé", "Largeur, hauteur et profondeur, chacune à part"],
	Shapes.STAIRS_UP: ["Escalier montant", "Des marches vers le haut"],
	Shapes.STAIRS_DOWN: ["Escalier descendant", "Des marches vers le bas"],
}
# 0.1.3.11 : au clic gauche, les deux escaliers enlèvent aussi celui qu'on vise (placed_steps.gd).
const TAKES_STAIRS := " ; sur un escalier posé : l'enlève"
# Dimension → [nom, image].
const DIMENSIONS := {"cote": ["Côté", "pinceau_cote"], "largeur": ["Largeur", "pinceau_largeur"], "hauteur": ["Hauteur", "pinceau_hauteur"],
	"profondeur": ["Profondeur", "pinceau_profondeur"], "marches": ["Nombre de marches", "pinceau_marches"],
	"marche_hauteur": ["Hauteur d'une marche", "pinceau_marche_hauteur"], "marche_longueur": ["Longueur d'une marche", "pinceau_marche_longueur"]}
# D'un escalier, « hauteur » est la place pour y passer, pas sa montée (demande de l'utilisateur).
const STAIRS_HEIGHT := ["Hauteur du passage", "pinceau_hauteur_passage"]
const MATTER := [[false, "Même matière", "pinceau_meme_matiere", "Seulement la matière visée"], [true, "Tout", "pinceau_tout", "Toutes les matières"]]
# Le décalage : axe de brush.gd → [image, au survol].
const OFFSETS := {"cote": ["pinceau_decaler_cote", "À gauche (−) ou à droite (+)"], "hauteur": ["pinceau_decaler_hauteur", "Plus bas (−) ou plus haut (+)"], "avant": ["pinceau_decaler_avant", "Plus près (−) ou plus loin (+)"]}
# Un quart de tour : nom → [sens vers la droite, sens vers le haut, nom montré], deux par ligne.
const TURNS := {"gauche": [-1, 0, "Gauche"], "droite": [1, 0, "Droite"], "haut": [0, 1, "Haut"], "bas": [0, -1, "Bas"]}
# Clic droit : dans l'ordre de player.brush.
const RIGHT := [["Auto / Poser", "poser", "Pose ce que tient la main"], ["Aplanir", "aplanir", "Rend le sol plat"], ["Lisser", "lisser", "Adoucit le sol"], ["Manger", "manger", "Mange ce que tient la main"]]
const MIXED := [[false, "Même matière", "pinceau_meme_matiere", "Seulement ce que tient la main"], [true, "Matières différentes", "pinceau_tout", "La main vide, continue avec les cases suivantes, en boucle"]]
const MIXED_CREATIVE := "En Créatif, rien ne s'épuise"
const IMAGES := ["creuser", "casser_objets", "pinceau_materiaux", "pinceau_objets", "pinceau_transformations", "pinceau_originaux", "frapper",
	"pinceau_recuperer", "pinceau_jeter", "pinceau_cube", "pinceau_pave", "pinceau_escalier_monte", "pinceau_escalier_descend",
	"pinceau_cote", "pinceau_largeur", "pinceau_hauteur", "pinceau_profondeur", "pinceau_marches", "pinceau_marche_hauteur", "pinceau_marche_longueur", "pinceau_hauteur_passage", "pinceau_reste", "pinceau_meme_matiere", "pinceau_tout",
	"pinceau_defaut", "pinceau_survie", "pinceau_auto", "pinceau_perso", "pinceau_garder", "pinceau_temporaire", "pinceau_garder_temporaire", "pinceau_reglages", "pinceau_duree", "pinceau_duree_jamais", "pinceau_renommer", "touche_supprimer", "reglage_qualite", "pinceau_dossier", "pinceau_dossier_plus",
	"pinceau_dossier_sortir", "pinceau_pieds", "pinceau_regard", "pinceau_figer", "pinceau_inverser", "pinceau_remettre", "pinceau_souris_coins", "pinceau_souris_sens", "pinceau_souris_placer", "pinceau_decaler_cote",
	"pinceau_decaler_hauteur", "pinceau_decaler_avant", "pinceau_tourner_gauche", "pinceau_tourner_droite", "pinceau_tourner_haut", "pinceau_tourner_bas",
	"poser", "aplanir", "lisser", "manger"]
# Aplanir et Lisser : pas de forme, seulement une largeur, en sous-cellules, dans l'ordre de player.brush_size (world_terrain.gd, flatten et
# smooth : la visée et 1, 2 ou 3 sous-cellules de chaque côté).
const ROUND := [1, 2]
const ROUND_WIDTHS := [3, 5, 7]
const RED := Color("#ff6257")
const GREY := Color(0.55, 0.55, 0.6)
const RED_DARK := Color("#5a1a1e")
# Toujours là, à droite de la ligne du haut ; deux petites images de l'encadré gris, l'une sur l'autre, ont la hauteur d'une case.
const FIXED := ["nouveau", "temporaire", "favori", "renommer", "ranger", "garder", "nouveau_dossier", "supprimer", "reglages"]
const TOOL_SIDE := 27.0
const SURE_SECONDS := 3.0
# La question avant de supprimer un pinceau (0.1.4, #521) : le temps de la lire.
const ASK_SECONDS := 10.0
const GAP := 6
# Cinq tailles l'une sous l'autre : des lignes basses et serrées ; leurs − et + restent larges. L'écart :
# texte normal, puis grand (la hauteur des chiffres laisse déjà un vide).
const SIZE_GAP := [2, 0]
const SIZE_TALL := 26.0
# Les cases couchées de « Tourner » et « Placer ».
const LYING := 38.0
# Le nom d'une case, avant la taille du texte (18 : celle des menus).
const CAPTION := 16
# Le fond et les cadres laissent voir le jeu (choix de l'utilisateur) ; les textes restent lisibles sur la neige comme dans la nuit
# (pinceau_menu_test.gd le calcule), avec un fin halo de la couleur du fond.
const SEE_THROUGH := {"dark": 0.64, "default": 0.68, "light": 0.74}
const FRAMES := 0.8
# Un groupe qui ne sert pas maintenant.
const UNUSED := 0.4
# Un − ou un + maintenu continue tout seul : au bout de…, puis toutes les… secondes.
const HOLD := [0.4, 0.06]
const STEP_STYLE := "Cran"

var world: Node
var player: Node
var gestures: Brush
var text_scale := 1.0
var right_tab := false
# Le dossier ouvert (« » : aucun), et le pinceau choisi en train d'être rangé dans un dossier.
var folder := ""
# Le dossier sélectionné (un clic dessus), ouvert ou non : l'encadré gris le renomme et le supprime, à la place du pinceau. Il se libère dès
# qu'on prend un pinceau ou qu'on change un réglage.
var held := ""
var putting := false
# Les réglages des temporaires, à la place des pinceaux.
var setting := false

# Par nom : « auto », « 0 »… (les pinceaux), « dossier_0 »…, « nouveau », « garder », « supprimer »…, et les cases.
var tiles := {}
# Les réglages à − et + : les dimensions, et « decaler_cote »…
var steppers := {}
var panel: PanelContainer
var scroll: ScrollContainer
var view: ShapeView
var gauge: Gauge
var limit_label: Label
var held_label: Label
var name_field: LineEdit
# Le nom qu'on écrit : « renommer », « nouveau_dossier » ou « dossier_renommer » ; sure : « supprimer », « supprimer_temporaires » ou
# « dossier_supprimer » attend son deuxième clic ; said : une phrase courte.
var naming := ""
var sure := ""
var said := ""
# Sous « supprimer » : où ira le pinceau, ou pourquoi il est encore là.
var asked := ""

var _layer: CanvasLayer
var _screen: Control
var _content: VBoxContainer
var _top: HBoxContainer
var _strip_scroll: ScrollContainer
var _strip: HBoxContainer
var _strip_shown := []
var _said_label: Label
var _ask_box: PanelContainer
var _ask_label: Label
var _tools_box: PanelContainer
# Le dernier pinceau amené en vue.
var _in_view := ""
# « Copié » ou « Collé », sur le dessin de la forme : là où l'on regarde.
var _copy_label: Label
var _action_page: HFlowContainer
var _shape_page: HFlowContainer
# Ce qui ne se montre que dans un des deux onglets.
var _left_groups: Array[Control] = []
var _right_groups: Array[Control] = []
var _shape_groups: Array[Control] = []
var _settings_group: Control
var _shape_lines: VBoxContainer
var _matter_group: Control
var _place_groups: Array[Control] = []
# Les noms des actions sur une ligne ou sur deux : les mêmes dans les deux onglets.
var _action_lines := 1
# [grille, largeur d'une case, nombre de cases]
var _grids: Array = []
var _built_for := []
var _colors := {}
var _wait: Tween
var _before := []
var _chosen_seen := -1
var _hold: Timer
var _held_button: Button
var _hold_step: Callable
var _held := false

func setup(world_node: Node, player_node: Node) -> void:
	world = world_node
	player = player_node
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_process(false)
	_hold = Timer.new()
	_hold.one_shot = true
	_hold.timeout.connect(_keep_stepping)
	add_child(_hold)

func is_open() -> bool:
	return visible

# Le clic qu'on règle : son onglet.
func shown() -> Brush:
	return gestures.right if right_tab else gestures

# En posant sans forme choisie, la main pose jusqu'à la plus grande des trois tailles, comme avant.
func _limit() -> int:
	if not right_tab:
		return world.gesture_limit()
	return maxi(world.place_limit(), world.SIZE_CELLS[-1]) if shown().is_auto() else world.place_limit()

func open(right := false) -> void:
	if visible:
		return
	gestures = player.gestures
	naming = ""
	sure = ""
	said = ""
	asked = ""
	putting = false
	setting = false
	held = ""
	right_tab = right
	_chosen_seen = -1
	_before = [gestures.title(), player.brush, gestures.as_survival]
	visible = true
	# Le fond laisse voir le monde : la barre d'objets et les poids se mêleraient aux cases.
	world._set_hud_visible(false)
	MenuImages.read_ahead(IMAGES)
	set_process(true)
	var wanted := [text_scale, Look.resolve(_setting("theme_mode", "default")), _setting("element_scale", 100.0)]
	if wanted != _built_for:
		_built_for = wanted
		_build()
	if _content.is_inside_tree():
		_show()
		return
	# La première fois : fabriqué dans cette image du jeu, posé dans la suivante (moins de 10 ms chacune, au lieu de 15 d'un coup).
	await get_tree().process_frame
	if visible and not _content.is_inside_tree():
		scroll.add_child(_content)
		_show()

func _show() -> void:
	_layer.visible = true
	gestures.changed.connect(_let_go)
	gestures.changed.connect(refresh)
	refresh()
	_arrange()
	scroll.scroll_vertical = 0
	focus(_chosen_id())

func close() -> void:
	if not visible:
		return
	visible = false
	_layer.visible = false
	world._set_hud_visible(true)
	_hold.stop()
	if gestures.changed.is_connected(refresh):
		gestures.changed.disconnect(refresh)
		gestures.changed.disconnect(_let_go)
	gestures.save()
	if _before[0] != gestures.title():
		world.show_choice("Pinceau : " + gestures.title())
	elif _before[2] != gestures.as_survival:
		world.show_choice("Limites de la Survie : " + ("oui" if gestures.as_survival else "non"))
	elif _before[1] != player.brush:
		world.show_choice("Clic droit : " + RIGHT[player.brush][0])
	closed.emit()

# À la première ouverture, les images arrivent d'autres fils, deux ou trois images plus tard, toutes ensemble.
func _process(_delta: float) -> void:
	if MenuImages.reading():
		return
	set_process(false)
	for tile: Button in tiles.values():
		if tile is Tile:
			tile.check_image()
	for id: String in steppers:
		_show_step_image(id)

# 0.1.3.9 (#486) : la partie se ferme : plus rien ne se lit derrière elle.
func _exit_tree() -> void:
	MenuImages.stop_reading()

func _show_step_image(id: String) -> void:
	if not MenuImages.reading():
		steppers[id].picture.texture = MenuImages.texture(steppers[id].image)

# Un réglage des menus (thème, taille des zones) ; monde sans menus autour (essais) : celui d'origine.
func _setting(key: String, origin: Variant) -> Variant:
	var app := world.get_parent()
	return app.settings.values.get(key, origin) if app != null and "settings" in app and app.settings != null else origin

func _survival() -> bool:
	return world.game_mode == Inventory.SURVIVAL

# --- Fabriquer le panneau : à la première ouverture, ou à une nouvelle taille du texte ---

func px(base: float) -> int:
	return roundi(base * text_scale)

func _build() -> void:
	if is_instance_valid(_layer):
		_layer.queue_free()
	tiles = {}
	steppers = {}
	_grids = []
	_shape_groups = []
	_left_groups = []
	_right_groups = []
	_strip_shown = []
	var mode: String = _built_for[1]
	_colors = UiTheme.palette(mode)
	_colors.inset.a *= FRAMES
	# Son propre calque, au-dessus de la barre d'objets et des messages.
	_layer = CanvasLayer.new()
	_layer.layer = 4
	_layer.visible = false
	add_child(_layer)
	_screen = Control.new()
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.theme = UiTheme.build(text_scale, mode, true, _built_for[2] / 100.0)
	# Un clic à côté du panneau : il se ferme (et le jeu ne reçoit pas ce clic).
	_screen.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			close())
	_layer.add_child(_screen)
	panel = PanelContainer.new()
	var back := UiTheme.panel_style(mode)
	back.bg_color.a = SEE_THROUGH[mode]
	back.shadow_size = 0
	back.set_corner_radius_all(0)
	back.corner_radius_top_left = 12
	back.corner_radius_top_right = 12
	back.set_border_width_all(0)
	back.border_width_top = 2
	back.content_margin_left = 14
	back.content_margin_right = 14
	back.content_margin_top = 8
	back.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", back)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_screen.add_child(panel)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	panel.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", GAP)
	# − et + : un seul style pour tous.
	_screen.theme.set_type_variation(STEP_STYLE, "Button")
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		_screen.theme.set_stylebox(state, STEP_STYLE, _box(state))
	_build_top()
	# Les actions, puis tout le reste, le même dans les deux onglets : les groupes à la suite, autant par ligne que la largeur le permet.
	_action_page = _flow(_content)
	_build_actions(_action_page)
	_shape_page = _flow(_content)
	_build_shapes(_shape_page)
	_build_place(_shape_page)
	_build_ask()
	_screen.resized.connect(_arrange)
	_content.minimum_size_changed.connect(_fit)

# Une bulle au-dessus du panneau : rien ne bouge dessous. Un clic dessus ne fait rien.
func _build_ask() -> void:
	_ask_box = PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#2b1115")
	box.border_color = RED
	box.set_border_width_all(2)
	box.set_corner_radius_all(8)
	box.set_content_margin_all(10)
	_ask_box.add_theme_stylebox_override("panel", box)
	_ask_box.visible = false
	_screen.add_child(_ask_box)
	var row := _row(_ask_box)
	row.add_theme_constant_override("separation", 10)
	var picture := TextureRect.new()
	picture.texture = MenuImages.texture("launcher_corbeille")
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(40.0, 40.0)
	row.add_child(picture)
	_ask_label = _label(row, 15)
	_ask_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_ask_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ask_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ask_label.add_theme_color_override("font_color", Color.WHITE)
	_ask_label.add_theme_constant_override("outline_size", 0)
	_ask_box.minimum_size_changed.connect(_place_ask)

# Sous la petite image « supprimer », sans sortir de la fenêtre.
func _place_ask() -> void:
	if not _ask_box.visible:
		return
	_ask_label.custom_minimum_size.x = minf(px(300.0), _screen.size.x - 90.0)
	_ask_box.reset_size()
	var there: Rect2 = tiles.supprimer.get_global_rect()
	var wanted := Vector2(there.end.x - _ask_box.size.x, there.end.y + 8.0)
	_ask_box.position = wanted.clamp(Vector2(8.0, 8.0), (_screen.size - _ask_box.size - Vector2(8.0, 8.0)).max(Vector2(8.0, 8.0)))

func _flow(parent: Node) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", GAP + 2)
	flow.add_theme_constant_override("v_separation", GAP)
	parent.add_child(flow)
	return flow

# Un groupe : ses cases dans un encadré creusé, sans titre.
func _group(parent: Node, separation := 12) -> HBoxContainer:
	var inset := PanelContainer.new()
	inset.add_theme_stylebox_override("panel", UiTheme.inset_style(_colors, Vector2(7, 4)))
	parent.add_child(inset)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", separation)
	inset.add_child(row)
	return row

# Les images grandissent moins vite que le texte : le panneau reste bas.
func _side(base: float) -> float:
	return roundf(base * (0.72 + 0.39 * text_scale))

func _long(text: String) -> float:
	return ceilf(_screen.get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px(CAPTION)).x) + Tile.CAPTION_EDGE * 2.0 + 2.0

# La largeur d'un nom coupé en deux lignes, au meilleur endroit.
func _long_on_two(text: String) -> float:
	var words := text.split(" ")
	var best := _long(text) if words.size() == 1 else INF
	for cut in range(1, words.size()):
		best = minf(best, maxf(_long(" ".join(words.slice(0, cut))), _long(" ".join(words.slice(cut)))))
	return best

# Des cases de la même largeur ; lines : 1 pour des noms sur une ligne, 2 pour les couper entre les mots ; even faux : chacune la
# largeur de son nom (_tile).
func _grid(parent: Node, captions: Array, side: float, lines := 2, even := true) -> GridContainer:
	var wide := side + 14.0
	var long := 0.0
	for caption: String in captions:
		long += _case(caption, side, lines)
		wide = maxf(wide, _case(caption, side, lines))
	if not even:
		wide = long / captions.size()
	var grid := GridContainer.new()
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.set_meta("case", wide if even else 0.0)
	grid.set_meta("lignes", lines)
	parent.add_child(grid)
	_grids.append([grid, wide, captions.size()])
	return grid

func _case(caption: String, side: float, lines: int) -> float:
	return maxf(side + 14.0, _long(caption) if lines == 1 else _long_on_two(caption))

func _tile(id: String, parent: Node, image: String, caption: String, help: String, side: float, pressed: Callable) -> Tile:
	var tile := Tile.new(image, caption, side, px(CAPTION))
	tile.tooltip_text = help
	tile.wide = parent.get_meta("case", 0.0)
	tile.lines = parent.get_meta("lignes", 2)
	if parent.get_meta("case", 1.0) == 0.0:
		tile.wide = _case(caption, side, tile.lines)
	tile.pressed.connect(func() -> void:
		world.play_ui("menu_clic")
		pressed.call()
		# Une case déjà choisie le reste.
		if visible:
			refresh())
	parent.add_child(tile)
	tiles[id] = tile
	return tile

# Une petite case couchée : une image, et un nom à droite s'il en faut un.
func _chip(id: String, image: String, caption: String, help: String, parent: Node, pressed: Callable, side := 33.0) -> Tile:
	var chip := _tile(id, parent, image, caption, help, _side(side), pressed)
	chip.lying = true
	return chip

func _build_top() -> void:
	_top = HBoxContainer.new()
	_top.add_theme_constant_override("separation", GAP + 6)
	_content.add_child(_top)
	# À gauche : la flèche rouge qui quitte (comme dans le panneau de commandes), au-dessus des deux clics.
	var corner := VBoxContainer.new()
	corner.add_theme_constant_override("separation", 4)
	corner.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_top.add_child(corner)
	var side := _side(33)
	var leave := Button.new()
	leave.text = "←"
	leave.tooltip_text = "Fermer (Échap)"
	leave.custom_minimum_size.y = side + Tile.PAD
	leave.add_theme_font_size_override("font_size", roundi(side * 0.68))
	leave.pressed.connect(close)
	for state: String in ["normal", "hover", "pressed"]:
		var red := _box(state)
		red.bg_color = Color("#2b1115") if state == "normal" else Color("#4a1c21")
		red.border_color = RED
		leave.add_theme_stylebox_override(state, red)
	for color: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		leave.add_theme_color_override(color, RED)
	corner.add_child(leave)
	tiles.quitter = leave
	var tabs := _row(corner)
	tabs.add_theme_constant_override("separation", 4)
	for right: bool in [false, true]:
		_chip("clic_droit" if right else "clic_gauche", "clic_droit" if right else "clic_gauche", "", "Clic droit" if right else "Clic gauche", tabs, func() -> void: show_tab(right))
	# Auto, les dossiers et les pinceaux : une seule ligne, qui défile de côté s'il y en a beaucoup.
	_strip_scroll = ScrollContainer.new()
	_strip_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_strip_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_strip_scroll.follow_focus = true
	_top.add_child(_strip_scroll)
	_strip = HBoxContainer.new()
	_strip.add_theme_constant_override("separation", GAP)
	_strip_scroll.add_child(_strip)
	_said_label = _label(_top, 18)
	_said_label.add_theme_color_override("font_color", _colors.text_strong)
	_build_fixed()

# À droite de la ligne du haut : jamais emporté quand elle défile.
func _build_fixed() -> void:
	var both := VBoxContainer.new()
	both.add_theme_constant_override("separation", 4)
	both.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_top.add_child(both)
	_chip("nouveau", "pinceau_garder", "Garder", "", both, _keep)
	_chip("temporaire", "pinceau_garder_temporaire", "Temporaire", "Une copie à changer, qui disparaît en quittant le monde", both, _add_temp)
	# Entouré de gris : d'autres boutons, pas des pinceaux.
	_tools_box = PanelContainer.new()
	var grey := StyleBoxFlat.new()
	grey.bg_color = Color(GREY, 0.28)
	grey.border_color = GREY
	grey.set_border_width_all(2)
	grey.set_corner_radius_all(6)
	grey.set_content_margin_all(5)
	_tools_box.add_theme_stylebox_override("panel", grey)
	_tools_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_top.add_child(_tools_box)
	var tools := _tools(_tools_box, 3)
	for each: Array in [
		["favori", "reglage_qualite", "Favori (Alt + molette)", _toggle_favorite],
		["renommer", "pinceau_renommer", "Renommer le pinceau", func() -> void: _ask_name("renommer" if held.is_empty() else "dossier_renommer")],
		["ranger", "pinceau_dossier", "Ranger le pinceau dans un dossier", _put_away],
		["garder", "garder_encore", "Garder les changements", func() -> void: gestures.update_chosen()],
		["nouveau_dossier", "pinceau_dossier_plus", "Un nouveau dossier", _ask_folder],
		["supprimer", "touche_supprimer", "Supprimer le pinceau (deux clics)", _remove],
	]:
		_chip(each[0], each[1], "", each[2], tools, each[3], TOOL_SIDE)
	# L'engrenage : pas de fond ; plus clair sous la souris.
	var edge := MarginContainer.new()
	edge.add_theme_constant_override("margin_right", 4)
	_top.add_child(edge)
	var gear := _chip("reglages", "pinceau_reglages", "", "", edge, func() -> void: _set_up(not setting), 46.0)
	gear.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		gear.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	gear.mouse_entered.connect(_light_gear)
	gear.mouse_exited.connect(_light_gear)

func _light_gear() -> void:
	tiles.reglages.self_modulate = Color(1.35, 1.35, 1.35) if tiles.reglages.is_hovered() or setting else Color.WHITE

# Ce que chaque bouton peut faire maintenant ; les autres restent à leur place, pâles.
func _refresh_fixed() -> void:
	# Un dossier sélectionné, ou un pinceau rangé dans un dossier fermé, qu'on ne voit pas : rien à changer sur le pinceau.
	var on_folder := not held.is_empty()
	var kept: bool = not on_folder and gestures.chosen >= 0 and (putting or gestures.saved[gestures.chosen].dossier == folder)
	var temporary := not on_folder and gestures.temp >= 0
	var busy := setting or putting
	tiles.nouveau.tooltip_text = "Garder ce pinceau, avec un nom trouvé tout seul" + ("" if folder.is_empty() else ", dans « %s »" % folder)
	tiles.nouveau.disabled = busy or gestures.saved.size() >= Brush.BRUSHES_MAX
	tiles.temporaire.disabled = busy or gestures.temps.size() >= Brush.TEMPS_MAX
	var liked: bool = kept and gestures.saved[gestures.chosen].favori
	tiles.favori.disabled = busy or not kept
	tiles.favori.show_state(false, liked or not kept)
	tiles.renommer.disabled = busy or not kept and not temporary and not on_folder
	tiles.renommer.tooltip_text = "Renommer le dossier « %s »" % held if on_folder else "Renommer le pinceau"
	tiles.ranger.disabled = setting or not kept
	tiles.garder.disabled = busy or not kept or not gestures.is_modified()
	tiles.nouveau_dossier.disabled = setting or gestures.folders.size() >= Brush.FOLDERS_MAX
	tiles.supprimer.disabled = busy or not kept and not temporary and not on_folder
	var twice := sure in ["supprimer", "dossier_supprimer"]
	tiles.supprimer.tooltip_text = "Enlever ce temporaire" if temporary else ("Encore un clic : supprimer" if twice else ("Supprimer le dossier « %s » (deux clics) ; ses pinceaux restent" % held if on_folder else "Supprimer le pinceau (deux clics)"))
	_redden(tiles.supprimer, twice)
	# Son image est dessinée (brush_tile.gd, GLYPHS) : pâle comme les autres.
	tiles.garder.self_modulate.a = 0.4 if tiles.garder.disabled else 1.0
	for id: String in FIXED:
		if id != "favori":
			tiles[id].show_state(id == "reglages" and setting or id == "ranger" and putting)
		tiles[id].queue_redraw()
	tiles.reglages.tooltip_text = "Revenir aux pinceaux (Échap)" if setting else "Combien de temps restent les temporaires, et les supprimer tous"
	_light_gear()

# Rouge : attend son deuxième clic.
func _redden(button: Button, red: bool) -> void:
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		if not red:
			button.remove_theme_stylebox_override(state)
			continue
		var box := _box(state)
		box.bg_color = RED_DARK
		box.border_color = RED
		button.add_theme_stylebox_override(state, box)

# Le fond d'un bouton du thème, sans marges, à recolorer.
func _box(state: String) -> StyleBoxFlat:
	var box: StyleBoxFlat = _screen.theme.get_stylebox(state, "Button").duplicate()
	box.set_content_margin_all(0)
	return box

func _build_actions(parent: Node) -> void:
	var side := _side(60)
	var names := Brush.ACTIONS.values().map(func(texts: Array) -> String: return texts[0])
	var keep_names := KEEP.map(func(each: Array) -> String: return each[1])
	# Les noms sur une ligne si tout tient sur la largeur (panneau plus bas), sinon sur deux, puis des cases moins larges.
	var long := func(lines: int) -> float:
		return GAP * (names.size() + keep_names.size() + 1) + 28.0 + [names, keep_names].reduce(func(total: float, list: Array) -> float:
			return total + list.size() * list.map(func(caption: String) -> float: return _case(caption, side, lines)).max(), 0.0)
	_action_lines = 1 if long.call(1) <= _room() else 2
	var grid := _grid(_group(parent), names, side, _action_lines, long.call(_action_lines) <= _room())
	_left_groups.append(grid.get_parent().get_parent())
	for action: String in Brush.ACTIONS:
		_tile(action, grid, ACTION_IMAGES[action], Brush.ACTIONS[action][0], Brush.ACTIONS[action][1], side, func() -> void: gestures.toggle(action)).yes_no = true
	var keep := _grid(_group(parent), keep_names, side, _action_lines)
	_left_groups.append(keep.get_parent().get_parent())
	for each: Array in KEEP:
		_tile("recuperer" if each[0] else "jeter", keep, each[2], each[1], each[3], side, func() -> void: gestures.set_keep(each[0]))

func _build_shapes(parent: Node) -> void:
	var side := _side(64)
	var grid := _grid(_group(parent), SHAPES.values().map(func(texts: Array) -> String: return texts[0]), side)
	for shape: String in SHAPES:
		_tile(shape, grid, "pinceau_" + shape, SHAPES[shape][0], SHAPES[shape][1], side, func() -> void: shown().set_shape(shape))
	var settings := _group(parent)
	# Les tailles, puis la hauteur et la longueur d'une marche (demande de l'utilisateur), en gris pour les autres formes.
	var gap: int = SIZE_GAP[0 if text_scale < 1.0 else 1]
	var column := _column(settings, gap)
	var lines := _column(column, gap)
	_shape_lines = lines
	for key: String in DIMENSIONS:
		_size_line(key, column if key in Brush.STEP_KEYS else lines)
	_stepper("largeur_ronde", lines, "pinceau_largeur", "Largeur", 96.0, func(way: int) -> void:
		player.brush_size = clampi(player.brush_size + way, 0, ROUND_WIDTHS.size() - 1)
		refresh(), SIZE_TALL)
	view = ShapeView.new()
	view.custom_minimum_size = Vector2(_side(166), _side(114))
	view.ghost_color = _colors.text_strong
	_copy_label = _label(view, 20)
	_copy_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_copy_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_copy_label.add_theme_constant_override("outline_size", 8)
	_copy_label.add_theme_color_override("font_outline_color", _colors.panel)
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	view.tooltip_text = "Clic : copier (forme, tailles et place)\nClic droit : coller, aussi dans l'autre clic ou un autre pinceau"
	view.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			copy_or_paste(event.button_index == MOUSE_BUTTON_RIGHT)
			view.accept_event())
	settings.add_child(view)
	var by_mouse := _grid(settings, ["Zone à la souris"], side)
	_tile("souris_zone", by_mouse, "pinceau_souris_coins", "Zone à la souris", "Dans le jeu : maintenir et glisser d'un coin à l'autre", side, func() -> void: _by_mouse(player.ZONE))
	var matter := _grid(_group(parent), _matter_names(), side)
	_grids[-1][2] = MATTER.size()
	for each: Array in MATTER:
		_tile("tout" if each[0] else "meme_matiere", matter, each[2], each[1], each[3], side, func() -> void: gestures.set_takes_all(each[0]))
	var group := _group(parent)
	var limit := VBoxContainer.new()
	limit.alignment = BoxContainer.ALIGNMENT_CENTER
	limit.add_theme_constant_override("separation", 2)
	group.add_child(limit)
	gauge = Gauge.new()
	gauge.custom_minimum_size = Vector2(_side(140), _side(62))
	gauge.empty_color = Color(_colors.button_edge, 0.55)
	limit.add_child(gauge)
	limit_label = _label(limit, 28)
	held_label = _label(limit, 17)
	_left_groups.append(matter.get_parent().get_parent())
	_shape_groups = [grid.get_parent().get_parent(), matter.get_parent().get_parent(), group.get_parent()]
	_settings_group = settings.get_parent()
	_matter_group = matter.get_parent().get_parent()

# La forme montrée, copiée ou remplacée par la copie ; un mot, et le dessin s'éclaire un instant.
func copy_or_paste(paste: bool) -> void:
	world.play_ui("menu_clic")
	var done := false
	if _is_round():
		_say("%s : pas de forme" % RIGHT[player.brush][0])
	elif not paste:
		shown().copy_shape()
		done = true
		_say("Copié")
	elif gestures.is_fixed():
		_say("« Par défaut » ne se change pas")
	else:
		done = shown().paste_shape()
		_say("Collé" if done else "Rien à coller : d'abord un clic gauche")
	refresh()
	if done:
		view.modulate = Color(1.7, 1.7, 1.7)
		view.create_tween().tween_property(view, "modulate", Color.WHITE, 0.35)

# Une dimension, et « Restant » : tout ce que la limite lui laisse encore.
func _size_line(key: String, parent: Node) -> void:
	# La place du plus long, « 15 · 7,5 m » : rien ne bouge.
	_stepper(key, parent, DIMENSIONS[key][1], DIMENSIONS[key][0], 96.0, func(way: int) -> void: step_size(key, way), SIZE_TALL)
	var rest := _chip(key + "_reste", "pinceau_reste", "", "", steppers[key].row, func() -> void: shown().set_rest(key, _limit()), SIZE_TALL - 6.0)
	rest.spare = "↦"
	steppers[key].rest = rest

# Des réglages l'un sous l'autre.
func _column(parent: Node, gap := 4) -> VBoxContainer:
	var lines := VBoxContainer.new()
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override("separation", gap)
	parent.add_child(lines)
	return lines

# La matière : des cases de la même largeur dans les deux onglets.
func _matter_names() -> Array:
	return (MATTER + MIXED).map(func(each: Array) -> String: return each[1])

func _label(parent: Node, size_px: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", px(size_px))
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color(_colors.panel, 0.7))
	parent.add_child(label)
	return label

# Un nombre à régler : son image, −, « 4 · 2 m », +.
func _stepper(id: String, parent: Node, image: String, help: String, wide: float, step: Callable, tall := 34.0) -> void:
	var row := _row(parent)
	row.add_theme_constant_override("separation", 4)
	var picture := TextureRect.new()
	picture.custom_minimum_size = Vector2(_side(34), _side(tall))
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(picture)
	var less := _step_button(id + "_moins", "−", row, step.bind(-1), tall)
	var texts := HBoxContainer.new()
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 0)
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.custom_minimum_size.x = px(wide)
	row.add_child(texts)
	var number := _label(texts, 22)
	var real := _label(texts, 17)
	real.add_theme_color_override("font_color", _colors.text)
	steppers[id] = {"row": row, "image": "", "picture": picture, "less": less, "number": number, "real": real, "more": _step_button(id + "_plus", "+", row, step.bind(1), tall), "step": step}
	_name_stepper(id, help, image)

func _name_stepper(id: String, help: String, image: String) -> void:
	var line: Dictionary = steppers[id]
	if line.image == image:
		return
	line.image = image
	line.row.tooltip_text = help + " (molette)"
	line.less.tooltip_text = help + " : − 1"
	line.more.tooltip_text = help + " : + 1"
	_show_step_image(id)

func _step_button(id: String, sign_shown: String, parent: Node, step: Callable, tall := 34.0) -> Button:
	var button := Button.new()
	button.text = sign_shown
	button.custom_minimum_size = Vector2(_side(32), _side(minf(tall, 32.0)))
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.theme_type_variation = STEP_STYLE
	button.button_down.connect(func() -> void:
		_held = false
		_held_button = button
		_hold_step = step
		_hold.start(HOLD[0]))
	button.button_up.connect(_hold.stop)
	button.pressed.connect(func() -> void:
		if not _held:
			world.play_ui("menu_clic")
			step.call()
		_held = false)
	parent.add_child(button)
	tiles[id] = button
	return button

func _keep_stepping() -> void:
	if visible and is_instance_valid(_held_button) and not _held_button.disabled:
		_held = true
		_hold_step.call()
		_hold.start(HOLD[1])

# Tourner et placer la forme, à la hauteur des dimensions ; très gros texte : les groupes passent à la ligne suivante.
func _build_place(parent: Node) -> void:
	var turning := _group(parent, GAP + 2)
	_word("Tourner", turning)
	# Deux lignes : les quarts de tour, puis à la vue et à la souris au bout.
	var turns := _tools(turning, 3)
	turns.add_theme_constant_override("h_separation", GAP)
	turns.add_theme_constant_override("v_separation", GAP)
	var ways := TURNS.keys()
	for line in 2:
		for way: String in ways.slice(line * 2, line * 2 + 2):
			_chip("tourner_" + way, "pinceau_tourner_" + way, TURNS[way][2], "Un quart de tour : " + way, turns, func() -> void: shown().turn(TURNS[way][0], TURNS[way][1]), LYING)
		if line == 0:
			var look := _chip("regard", "pinceau_regard", "À la vue", "Va là où je regarde, haut et bas compris", turns, func() -> void: shown().set_follows_look(not shown().follows_look()), LYING)
			look.yes_no = true
			look.fit()
		else:
			_chip("souris_sens", "pinceau_souris_sens", "Sens à la souris", "Dans le jeu : maintenir sur une surface et glisser vers où aller", turns, func() -> void: _by_mouse(player.DIRECTION), LYING)
	var moving := _group(parent, GAP + 2)
	_word("Placer", moving)
	var side := _side(64)
	# L'une sur l'autre, de la même largeur.
	var spots := _tools(moving, 1)
	spots.add_theme_constant_override("v_separation", GAP)
	_chip("souris_placer", "pinceau_souris_placer", "Placer à la souris", "", spots, func() -> void: _place_by_aim(), LYING)
	_chip("pieds", "pinceau_pieds", "Aux pieds", "Au niveau des pieds, assez grand pour passer", spots, func() -> void: shown().set_at_feet(not shown().starts_at_feet()), LYING).yes_no = true
	for id: String in ["souris_placer", "pieds"]:
		tiles[id].size_flags_horizontal = Control.SIZE_FILL
	# Trois lignes, comme les dimensions (demande de l'utilisateur).
	var lines := _column(moving)
	for axis: String in OFFSETS:
		_stepper("decaler_" + axis, lines, OFFSETS[axis][0], OFFSETS[axis][1], 62.0, func(way: int) -> void: step_offset(axis, way), SIZE_TALL)
	var back := _group(parent)
	_place_groups = [turning.get_parent(), moving.get_parent(), back.get_parent()]
	var last := _grid(back, ["Figer", "Inverser", "Remettre"], side, 1)
	_tile("figer", last, "pinceau_figer", "Figer", "", side, func() -> void: _freeze())
	_tile("inverser", last, "pinceau_inverser", "Inverser", "", side, func() -> void: shown().set_inverted(not shown().is_inverted()))
	_tile("remettre", last, "pinceau_remettre", "Remettre", "Ni aux pieds, ni décalé, ni tourné, ni inversé", side, func() -> void: shown().reset_place())

# « Placer à la souris » (0.1.3.11, demande de l'utilisateur) : plus aux pieds ; dans le jeu, la forme suit la visée, sans rien glisser.
func _place_by_aim() -> void:
	if shown().starts_at_feet():
		shown().set_at_feet(false)
	player.forget_corners()
	world.close_brush_menu()
	var empty: bool = right_tab and not player.selected_type in world.PLACEABLE
	world._notify("Prenez une matière en main : la forme se posera là où vous visez" if empty else ("Clic droit : poser là où vous visez" if right_tab else "Clic gauche : creuser là où vous visez"))

# « Figer » (0.1.3.11, demande de l'utilisateur) : un appui fige la surbrillance là où elle est, un autre la libère.
func _freeze() -> void:
	if player.is_frozen(right_tab):
		player.forget_corners()
	elif not player.freeze(right_tab):
		said = "Rien à figer : visez le sol, plus près"
		return
	said = ""

# Une forme figée garde sa place, avec les nouvelles limites.
func _switch_survival() -> void:
	gestures.set_as_survival(not gestures.as_survival)
	if not player.frozen.is_empty():
		player._refreeze()

# Choisir dans le jeu (player.gd) : la zone ou le sens ; le panneau revient ensuite sur le même onglet.
func _by_mouse(pick: String) -> void:
	world.close_brush_menu()
	player.start_corners(pick, right_tab)

# Ce que règle un groupe, en un mot devant lui.
func _word(text: String, parent: Node) -> void:
	var word := _label(parent, CAPTION)
	word.text = text
	word.add_theme_color_override("font_color", _colors.text)

# Au premier clic sur son onglet, à la place des cases du clic gauche.
func _build_right() -> void:
	var grid := _grid(_group(_action_page), RIGHT.map(func(each: Array) -> String: return each[0]), _side(60), _action_lines)
	for index in RIGHT.size():
		_tile("droit_%d" % index, grid, RIGHT[index][1], RIGHT[index][0], RIGHT[index][2], _side(60), func() -> void: player.brush = index)
	var side := _side(64)
	var matter := _grid(_group(_shape_page), _matter_names(), side)
	_grids[-1][2] = MIXED.size()
	for each: Array in MIXED:
		_tile("matieres_differentes" if each[0] else "matiere_en_main", matter, each[2], each[1], each[3], side, func() -> void: gestures.right.set_mixes(each[0]))
	var matter_group: Control = matter.get_parent().get_parent()
	_shape_page.move_child(matter_group, _matter_group.get_index())
	_shape_groups.insert(0, matter_group)
	_right_groups = [grid.get_parent().get_parent(), matter_group]

# --- Montrer ---

static func meters(cells: int) -> String:
	return "50 cm" if cells == 1 else ("%d m" % (cells / 2) if cells % 2 == 0 else "%d,5 m" % (cells / 2))

func show_tab(right: bool) -> void:
	right_tab = right
	world.aims_right = right
	naming = ""
	sure = ""
	asked = ""
	putting = false
	setting = false
	refresh()

func refresh() -> void:
	if not visible or not _content.is_inside_tree():
		return
	# Un autre pinceau choisi (Alt + molette…) : son dossier s'ouvre.
	if gestures.chosen != _chosen_seen:
		_chosen_seen = gestures.chosen
		putting = false
		if gestures.chosen >= 0:
			folder = gestures.saved[gestures.chosen].dossier
	if not folder in gestures.folders:
		folder = ""
	if not held in gestures.folders:
		held = ""
	tiles.clic_gauche.show_state(not right_tab)
	tiles.clic_droit.show_state(right_tab)
	if right_tab and _right_groups.is_empty():
		_build_right()
		_arrange()
	for group in _left_groups:
		group.visible = not right_tab
	for group in _right_groups:
		group.visible = right_tab
	_said_label.text = said
	_copy_label.visible = said in ["Copié", "Collé"]
	_copy_label.text = said
	_said_label.visible = not said.is_empty() and not _copy_label.visible
	_refresh_strip()
	_ask_box.visible = not asked.is_empty()
	if _ask_box.visible:
		_ask_label.text = asked
		_place_ask()
	for shape: String in SHAPES:
		tiles[shape].show_state(shown().form() == shape)
		tiles[shape].disabled = gestures.is_fixed()
		tiles[shape].tooltip_text = SHAPES[shape][1] + (TAKES_STAIRS if not right_tab and shape in [Shapes.STAIRS_UP, Shapes.STAIRS_DOWN] else "")
	if right_tab:
		for index in RIGHT.size():
			tiles["droit_%d" % index].show_state(player.brush == index)
		for each: Array in MIXED:
			var tile: Tile = tiles["matieres_differentes" if each[0] else "matiere_en_main"]
			tile.show_state((_survival() and shown().mixes()) == each[0])
			tile.disabled = not _survival()
			tile.tooltip_text = each[3] if _survival() else MIXED_CREATIVE
		_show_shape_parts(player.brush == 0)
		return
	var auto := gestures.is_auto()
	for action: String in Brush.ACTIONS:
		tiles[action].show_state(gestures.has(action), gestures.has(action), auto)
	tiles.recuperer.show_state(gestures.keeps(), true, auto)
	tiles.jeter.show_state(not gestures.keeps(), true, auto)
	var all := gestures.takes_all(_survival())
	tiles.tout.show_state(all)
	tiles.meme_matiere.show_state(not all)
	for id: String in ["tout", "meme_matiere"]:
		tiles[id].disabled = gestures.is_fixed()
	# Un pinceau qui ne creuse pas n'a pas de forme.
	_show_shape_parts(gestures.has("creuser"))

func _show_shape_parts(used: bool) -> void:
	for group in _shape_groups:
		# « Par défaut » : la matière du clic droit se change encore.
		group.modulate.a = 1.0 if used and (not gestures.is_fixed() or group in _right_groups) else UNUSED
	_settings_group.modulate.a = 1.0 if used and not gestures.is_fixed() or _is_round() else UNUSED
	_refresh_sizes()
	_refresh_place()

# Aplanir ou Lisser : seulement une largeur.
func _is_round() -> bool:
	return right_tab and player.brush in ROUND

func _refresh_sizes() -> void:
	var side := shown()
	var most := _limit()
	var fits := side.fits(most)
	var sizes := side.sizes()
	var bounds: Dictionary = Brush.SIZES[side.form()]
	var wanted := side.dimensions()
	var height: Array = DIMENSIONS.hauteur if side.is_solid() else STAIRS_HEIGHT
	_name_stepper("hauteur", height[0], height[1])
	for key: String in DIMENSIONS:
		var line: Dictionary = steppers[key]
		# En gris, à sa place : la marche des autres formes, et la hauteur du passage d'un escalier posé (il est plein).
		var idle: bool = key in Brush.STEP_KEYS and (_is_round() or side.is_solid()) or key == "hauteur" and not _is_round() and not key in wanted and not side.is_solid()
		line.row.modulate.a = UNUSED if idle else 1.0
		if idle:
			line.row.show()
			for button: Button in [line.less, line.more, line.rest]:
				button.disabled = true
			line.number.text = "–"
			line.real.text = ""
			continue
		line.row.visible = key in wanted and not _is_round()
		if key in wanted:
			line.number.text = str(sizes[key])
			line.real.text = " · " + meters(sizes[key]) if key != "marches" else (" marche" if sizes[key] == 1 else " marches")
			line.less.disabled = sizes[key] <= bounds[key][0]
			line.more.disabled = sizes[key] >= bounds[key][1]
			var rest := side.rest(key, most)
			line.rest.disabled = rest == sizes[key]
			line.rest.tooltip_text = "Restant : %d" % rest
			if gestures.is_fixed():
				for button: Button in [line.less, line.more, line.rest]:
					button.disabled = true
	steppers.largeur_ronde.row.visible = _is_round()
	# Il n'a pas de « Restant » : la même largeur que les autres.
	steppers.largeur_ronde.row.custom_minimum_size.x = steppers.largeur.row.get_combined_minimum_size().x
	steppers.largeur_ronde.number.text = str(ROUND_WIDTHS[player.brush_size])
	steppers.largeur_ronde.real.text = " · " + meters(ROUND_WIDTHS[player.brush_size])
	steppers.largeur_ronde.less.disabled = player.brush_size <= 0
	steppers.largeur_ronde.more.disabled = player.brush_size >= ROUND_WIDTHS.size() - 1
	# En Auto, le geste est réduit à la limite : le dessin montre ce qu'il prend vraiment.
	var taken := side.gesture_size(most)
	var used := side.volume() if right_tab else taken.x * taken.y * taken.z
	view.placing = right_tab or side.takes_steps()
	view.back = side.comes_back()
	view.one = side.step()
	if _is_round():
		var wide: int = ROUND_WIDTHS[player.brush_size]
		view.show_shape(Shapes.CUBE, Vector3i(wide, 1, wide), false)
	else:
		view.show_shape(side.run(), taken, not fits, side.size(), side.turns(), side.offset(world.tight()), side.follows_look())
	gauge.show_use(used, most, not fits, right_tab)
	_shape_groups[-1].tooltip_text = limit_help(used, most, fits, not side.is_solid())
	# En Survie, une poignée par sous-cellule : ce que tient la main, en rouge s'il en manque.
	held_label.visible = right_tab and _survival() and player.selected_type in world.PLACEABLE
	if held_label.visible:
		var held: int = world.place_stock(player.selected_type).reduce(func(total: int, each: Array) -> int: return total + each[2], 0)
		held_label.text = ("en tout : %d" if world.mixes_matter() else "en main : %d") % held
		held_label.add_theme_color_override("font_color", _colors.text if held >= used else _too_much())
	limit_label.text = "%d / %d" % [used, most]
	limit_label.add_theme_color_override("font_color", _colors.text_strong if fits else _too_much())

func _too_much() -> Color:
	return _colors.error if _built_for[1] == "light" else RED

static func limit_help(used: int, most: int, fits: bool, stairs := false) -> String:
	var now := "Un clic : %d sous-cellule%s de 50 cm" % [used, "s" if used > 1 else ""]
	if not fits:
		now = "Trop grand : le clic ne fait rien"
	elif used > most:
		now = "Une %s en %d gestes" % ["marche" if stairs else "tranche", ceili(used / float(most))]
	return now + "\nAu plus %d à la main, %d avec un outil en pierre, %d en Créatif" % [Brush.HAND_LIMIT, Brush.TOOL_LIMITS.pioche_pierre, Brush.CREATIVE_LIMIT]

# En Auto, tout est à zéro ; y toucher fait un pinceau à soi. Un escalier va où l'on regarde, à plat : ces cases-là en gris.
func _refresh_place() -> void:
	var side := shown()
	var solid := side.is_solid()
	tiles.souris_zone.show_state(false)
	var fixed := gestures.is_fixed()
	tiles.souris_zone.disabled = _is_round() or fixed
	for id: String in ["souris_placer", "pieds", "souris_sens", "inverser", "tourner_gauche", "tourner_droite"]:
		tiles[id].disabled = fixed
	tiles.souris_zone.tooltip_text = "Dans le jeu : maintenir et glisser d'un " + ("coin à l'autre" if solid else "bout à l'autre : sa largeur, ses marches et son sens")
	for group in _place_groups:
		group.modulate.a = UNUSED if fixed else _shape_groups[0].modulate.a
	tiles.souris_placer.show_state(false)
	tiles.souris_placer.tooltip_text = "Dans le jeu : la forme suit ce que je vise, un clic la " + ("pose" if right_tab else "creuse")
	tiles.pieds.show_state(side.starts_at_feet(), side.starts_at_feet())
	tiles.pieds.tooltip_text = "Part des pieds, et continue d'un clic à l'autre ; sinon, part de ce que je vise" if not solid else ("Le bas de la forme au niveau des pieds" if right_tab else "Au niveau des pieds, assez grand pour passer")
	tiles.regard.show_state(side.follows_look(), side.follows_look())
	tiles.regard.disabled = not solid or fixed
	tiles.regard.tooltip_text = "Va là où je regarde, haut et bas compris" if solid else "Un escalier va déjà devant soi"
	var moved := side.offset(world.tight()) / 2
	var most := Brush.offset_limit(world.tight())
	for index in Brush.OFFSETS.size():
		var line: Dictionary = steppers["decaler_" + Brush.OFFSETS[index]]
		line.number.text = "0" if moved[index] == 0 else ("+%d" if moved[index] > 0 else "−%d") % absi(moved[index])
		line.real.text = " m"
		line.less.disabled = fixed or moved[index] <= -most
		line.more.disabled = fixed or moved[index] >= most
	# Au niveau des pieds, et un escalier : à plat seulement.
	for way: String in ["haut", "bas"]:
		tiles["tourner_" + way].disabled = side.is_flat() or fixed
	for way: String in TURNS:
		tiles["tourner_" + way].show_state(false)
	tiles.souris_sens.show_state(false)
	var still: bool = player.is_frozen(right_tab)
	tiles.figer.show_state(still, still)
	# Figée avant d'aller dans « Par défaut » : elle se libère encore.
	tiles.figer.disabled = right_tab and player.brush != 0 or fixed and not still
	tiles.figer.tooltip_text = "Un autre appui : la forme suit de nouveau ce que je vise" if still else "La forme reste où elle est, même si je bouge ; un clic la " + ("pose" if right_tab else "creuse")
	tiles.inverser.show_state(side.is_inverted(), side.is_inverted())
	tiles.inverser.tooltip_text = "La forme vient vers soi, au lieu de s'éloigner" if solid else ("L'escalier arrive aux pieds, au lieu d'en partir" if right_tab else "À partir des pieds, enlève les marches posées ; utile si les viser ne marche pas")
	tiles.remettre.show_state(false)
	tiles.remettre.disabled = side.is_auto() or not side.is_moved()

# --- La ligne du haut : Auto, les dossiers et les pinceaux ; refaite seulement quand quelque chose y change ---

func _refresh_strip() -> void:
	var auto := gestures.is_plain()
	var fixed := gestures.is_fixed()
	var now := [auto, fixed, gestures.as_survival, _survival(), gestures.temps.map(func(each: Dictionary) -> String: return each.name), gestures.temp, gestures.minutes, setting, gestures.chosen, gestures.is_modified(), naming, sure, folder, held, putting, gestures.folders.duplicate(),
		gestures.saved.map(func(each: Dictionary) -> Array: return [each.nom, each.favori, each.dossier])]
	if now == _strip_shown:
		return
	_strip_shown = now
	var focused := ""
	var hidden := true
	for id: String in tiles.keys():
		if _strip.is_ancestor_of(tiles[id]):
			if tiles[id].has_focus():
				focused = id
				hidden = not tiles[id].has_focus(true)
			tiles.erase(id)
	for child in _strip.get_children():
		_strip.remove_child(child)
		child.queue_free()
	name_field = null
	if putting:
		_strip_folders_to_choose()
	elif setting:
		_strip_settings()
	else:
		_card("defaut", "pinceau_defaut", "Par défaut", "Toujours une seule sous-cellule, aux deux clics ; seules les actions se changent", _strip, _take.bind(Brush.SINGLE)).show_state(fixed and held.is_empty())
		if not _survival():
			var switch := _card("survie", "pinceau_survie", "Survie", "Les limites de la Survie sur ce pinceau : 2 sous-cellules à la main, 8 avec un outil en pierre, décalé de 2 m au plus", _strip, _switch_survival)
			switch.yes_no = true
			switch.show_state(gestures.as_survival, gestures.as_survival)
		_card("auto", "pinceau_auto", "Auto", "Le geste évident, selon ce qu'on vise et ce qu'on tient ; le clic droit a ses trois tailles", _strip, _take.bind(-1)).show_state(auto and held.is_empty())
		var place: Node = _strip if folder.is_empty() else _open_folder()
		if folder.is_empty():
			for index in gestures.folders.size():
				if naming == "dossier_renommer" and held == gestures.folders[index]:
					_name_box(place, held)
				else:
					_folder_card("dossier_%d" % index, gestures.folders[index], "Ouvrir", place, _enter.bind(gestures.folders[index]))
		for index: int in gestures.inside(folder):
			_brush_card(index, place)
		for index in gestures.temps.size():
			_temp_card(index, place)
	if naming == "nouveau_dossier":
		_name_box(_strip, "Dossier %d" % (gestures.folders.size() + 1))
	_refresh_fixed()
	# Le bouton qu'on vient d'utiliser ne sert plus : le clavier va au pinceau en main.
	if naming.is_empty() and FIXED.any(func(id: String) -> bool: return tiles[id].disabled and tiles[id].has_focus()):
		tiles[_chosen_id()].grab_focus(true)
	if tiles.has(focused):
		tiles[focused].grab_focus(hidden)
	elif not focused.is_empty() and naming.is_empty():
		tiles[_chosen_id()].grab_focus(hidden)
	_bring_into_view()

# Une case de la ligne : presque carrée, l'image au-dessus du nom.
func _card(id: String, image: String, caption: String, help: String, parent: Node, pressed: Callable) -> Tile:
	# « 4 × 2 × 1 » reste sur une ligne.
	caption = caption.replace(" × ", "\u00a0×\u00a0")
	var card := _tile(id, parent, image, caption, help, _side(40), pressed)
	card.wide = clampf(maxf(_long(caption) * 0.62, _long_on_two(caption)), _side(82), _side(170))
	card.fit()
	return card

func _brush_card(index: int, parent: Node) -> void:
	var each: Dictionary = gestures.saved[index]
	var chosen: bool = index == gestures.chosen
	if chosen and naming == "renommer":
		_name_box(parent, each.nom)
		return
	var card := _card(str(index), "pinceau_perso", each.nom, each.nom + ("\nFavori (Alt + molette)" if each.favori else ""), parent, _take.bind(index))
	card.star = each.favori
	card.show_state(chosen and held.is_empty())

func _temp_card(index: int, parent: Node) -> void:
	var name: String = gestures.temps[index].name
	if index == gestures.temp and naming == "renommer":
		_name_box(parent, name)
		return
	_card("temp_%d" % index, "pinceau_temporaire", name, name + "\nTemporaire : « Garder » pour ne pas le perdre", parent, _take.bind(Brush.temp_id(index))).show_state(index == gestures.temp and held.is_empty())

# Un clic sur un pinceau. Celui qu'on a déjà en main, un dossier sélectionné : il redevient seulement celui de l'encadré gris, sans perdre
# ce qu'on y a changé.
func _take(which: int) -> void:
	_forget()
	var same := _in_hand() == which
	if same and not held.is_empty():
		held = ""
		refresh()
	else:
		held = ""
		gestures.choose(which)

func _in_hand() -> int:
	if gestures.is_fixed():
		return Brush.SINGLE
	if gestures.temp >= 0:
		return Brush.temp_id(gestures.temp)
	return gestures.chosen

func _keep() -> void:
	_forget()
	gestures.keep(folder)
	focus(_chosen_id())

# Un nom à moitié écrit, une question restée sans réponse : un autre bouton les oublie.
func _forget() -> void:
	sure = ""
	asked = ""
	naming = ""

func _add_temp() -> void:
	_forget()
	gestures.add_temp()
	focus(_chosen_id())

# L'engrenage : combien de temps un temporaire reste sans servir, et les enlever tous (en deux clics).
func _set_up(on: bool) -> void:
	setting = on
	held = ""
	putting = false
	_forget()
	refresh()
	focus("reglages")

func _strip_settings() -> void:
	_word("Un temporaire inutilisé\ndisparaît après :", _strip)
	for each: int in Brush.MINUTES:
		_card("duree_%d" % each, "pinceau_duree" if each > 0 else "pinceau_duree_jamais", "%d min" % each if each > 0 else "Jamais", ("%d minutes de jeu sans servir, ou en quittant le monde" % each) if each > 0 else "Seulement en quittant le monde",
			_strip, func() -> void: gestures.set_minutes(each)).show_state(gestures.minutes == each)
	if not _asks_to_remove("supprimer_temporaires", _strip, _remove_temps):
		var all := _card("supprimer_temporaires", "touche_supprimer", "Tout supprimer", "Enlever tous les temporaires (deux clics) ; les pinceaux gardés restent", _strip, _remove_temps)
		all.badge = str(gestures.temps.size())
		all.disabled = gestures.temps.is_empty()

func _remove_temps() -> void:
	if _is_sure("supprimer_temporaires"):
		gestures.remove_temps()

func _folder_card(id: String, name: String, help: String, parent: Node, pressed: Callable) -> Tile:
	var inside := gestures.inside(name)
	var card := _card(id, "pinceau_dossier", name, "%s « %s »" % [help, name], parent, pressed)
	card.badge = str(inside.size())
	card.show_state(name == held)
	return card

# Un dossier ouvert : un encadré, lui, puis ses pinceaux. Le renommer et le supprimer : dans l'encadré gris (demande de l'utilisateur).
func _open_folder() -> Node:
	var inset := PanelContainer.new()
	inset.add_theme_stylebox_override("panel", UiTheme.inset_style(_colors, Vector2(6, 0)))
	_strip.add_child(inset)
	var place := _row(inset)
	place.add_theme_constant_override("separation", GAP)
	if naming == "dossier_renommer":
		_name_box(place, folder)
		return place
	var card := _card("sortir", "pinceau_dossier_sortir", folder, ("Fermer « %s »" if held == folder else "Sélectionner « %s »") % folder, place, _leave_folder)
	card.spare = "←"
	card.show_state(held == folder)
	return place

# Où ranger le pinceau choisi : lui, une flèche, puis chaque dossier.
func _strip_folders_to_choose() -> void:
	var each: Dictionary = gestures.saved[gestures.chosen]
	_card(str(gestures.chosen), "pinceau_perso", each.nom, "Annuler (Échap)", _strip, func() -> void: putting = false).show_state(true)
	_label(_strip, 34).text = "→"
	if not each.dossier.is_empty():
		_card("ranger_dehors", "pinceau_dossier_sortir", "Aucun dossier", "Le sortir de son dossier", _strip, _put_into.bind(""))
	for index in gestures.folders.size():
		if gestures.folders[index] != each.dossier:
			_folder_card("ranger_%d" % index, gestures.folders[index], "Le ranger dans", _strip, _put_into.bind(gestures.folders[index])).show_state(false)

func _chosen_id() -> String:
	if setting:
		return "reglages"
	if not held.is_empty():
		return "sortir" if held == folder else "dossier_%d" % gestures.folders.find(held)
	if gestures.is_fixed():
		return "defaut"
	if gestures.is_plain():
		return "auto"
	if gestures.temp >= 0:
		return "temp_%d" % gestures.temp
	return str(gestures.chosen) if tiles.has(str(gestures.chosen)) else "auto"

func _row(parent: Node) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	parent.add_child(row)
	return row

# De petites cases sur deux lignes, à la hauteur d'une grande.
func _tools(parent: Node, columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	parent.add_child(grid)
	return grid

# Le premier clic sur « supprimer » : une grande case rouge à la place des petites ; le deuxième supprime.
func _asks_to_remove(id: String, parent: Node, remove: Callable) -> bool:
	if sure != id:
		return false
	var card := _card(id, "touche_supprimer", "Supprimer ?", "Encore un clic", parent, remove)
	_redden(card, true)
	card.add_theme_color_override("font_color", Color.WHITE)
	return true

# La ligne défile jusqu'au pinceau qu'on vient de prendre ; sinon, jusqu'à la case du clavier. Une image plus tard : ses cases ont alors leur place.
func _bring_into_view() -> void:
	await get_tree().process_frame
	if not visible or not is_inside_tree():
		return
	var there := get_viewport().gui_get_focus_owner()
	var now := _chosen_id()
	if now != _in_view or there == null or not _strip.is_ancestor_of(there):
		there = tiles[now]
	_in_view = now
	if _strip.is_ancestor_of(there):
		_strip_scroll.ensure_control_visible(there)

func _toggle_favorite() -> void:
	_forget()
	if not gestures.set_favorite(gestures.chosen, not gestures.saved[gestures.chosen].favori):
		_say("%d favoris au plus" % Brush.FAVORITES)

func _is_sure(what: String) -> bool:
	var yes := sure == what
	sure = "" if yes else what
	if not yes:
		_later()
	return yes

func _remove() -> void:
	naming = ""
	if not held.is_empty():
		if _is_sure("dossier_supprimer"):
			gestures.remove_folder(held)
	elif gestures.temp >= 0:
		gestures.remove_temp(gestures.temp)
	elif _is_sure("supprimer"):
		asked = gestures.throw_away(gestures.chosen)
		if not asked.is_empty():
			_later(ASK_SECONDS)
			refresh()
	else:
		asked = "Encore un clic : supprimer « %s ».\n%s" % [gestures.saved[gestures.chosen].nom, gestures.question()]
		_later(ASK_SECONDS)

func _say(text: String) -> void:
	said = text
	_later()

# La phrase s'efface, et « Supprimer ? » redevient une petite image.
func _later(seconds := SURE_SECONDS) -> void:
	if _wait != null:
		_wait.kill()
	_wait = create_tween()
	_wait.tween_interval(seconds)
	_wait.tween_callback(func() -> void:
		said = ""
		asked = ""
		sure = ""
		refresh())

# --- Les dossiers ---

# Un clic sur un dossier le sélectionne et l'ouvre ; un clic de plus le ferme, toujours sélectionné.
func _enter(name: String) -> void:
	_forget()
	folder = name
	held = name
	refresh()
	focus("sortir")

func _leave_folder() -> void:
	_forget()
	if held == folder:
		folder = ""
	else:
		held = folder
	refresh()
	focus(_chosen_id())

func _let_go() -> void:
	if naming != "dossier_renommer":
		held = ""
	# Un autre pinceau, ou changé : la question d'avant ne compte plus.
	if sure == "supprimer":
		sure = ""
		asked = ""

# Aucun dossier encore : en créer un d'abord.
func _put_away() -> void:
	_forget()
	putting = not putting
	if not putting:
		return
	if gestures.folders.is_empty():
		_ask_name("nouveau_dossier")

# Un dossier de plus : à côté des autres, donc hors de celui qui est ouvert.
func _ask_folder() -> void:
	held = ""
	if not putting:
		folder = ""
	_ask_name("nouveau_dossier")

func _put_into(name: String) -> void:
	putting = false
	folder = name
	gestures.move_to(gestures.chosen, name)

# --- Écrire un nom ---

func _ask_name(what: String) -> void:
	sure = ""
	asked = ""
	naming = what
	refresh()
	name_field.grab_focus()
	name_field.select_all()

func _name_box(parent: Node, text: String) -> void:
	var box := _row(parent)
	name_field = LineEdit.new()
	name_field.text = text
	name_field.max_length = Brush.NAME_MAX
	name_field.context_menu_enabled = false
	name_field.custom_minimum_size.x = px(230)
	name_field.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_field.add_theme_font_size_override("font_size", px(18))
	name_field.text_submitted.connect(func(_text: String) -> void: commit_name())
	box.add_child(name_field)
	_chip("valider", "valider", "", "Garder ce nom (Entrée)", box, commit_name).size_flags_vertical = Control.SIZE_SHRINK_CENTER

func commit_name() -> void:
	var text := Brush.clean_name(name_field.text)
	var what := naming
	naming = ""
	var after := ""
	match what:
		"renommer":
			if gestures.temp >= 0:
				gestures.rename_temp(gestures.temp, text)
			else:
				gestures.rename(gestures.chosen, text)
		"nouveau_dossier":
			if gestures.add_folder(text):
				after = "dossier_%d" % (gestures.folders.size() - 1)
				if putting:
					_put_into(text)
					after = ""
			else:
				after = _refused(text, what)
		"dossier_renommer":
			var was := held
			var inside := folder == was
			var done := text != was and gestures.rename_folder(was, text)
			held = text if done else was
			if inside:
				folder = held
			if not done and text != was:
				after = _refused(text, what)
	# Un nom vide n'envoie pas de changement.
	refresh()
	if naming.is_empty():
		focus(after if not after.is_empty() else _chosen_id())
	elif name_field != null:
		name_field.grab_focus()
		name_field.select_all()

# Un nom de dossier déjà pris : on reste sur le nom, avec un mot.
func _refused(text: String, what: String) -> String:
	if not text.is_empty():
		naming = what
		_say("Ce nom est déjà pris")
	return "nouveau_dossier" if what == "nouveau_dossier" else ""

func _cancel_name() -> void:
	var what := naming
	naming = ""
	putting = false
	refresh()
	focus("renommer" if what == "dossier_renommer" else what)

# --- La hauteur ---

# La largeur pour les cases, dans les marges du panneau.
func _room() -> float:
	return _screen.size.x - 28.0

# Autant de cases par ligne que la largeur le permet ; sinon deux lignes égales.
func _arrange() -> void:
	for each: Array in _grids:
		var columns: int = each[2]
		while columns > 1 and columns * (each[1] + GAP) - GAP > _room() - 14.0 - 12.0:
			columns = ceili(columns / 2.0)
		each[0].columns = columns
	# Toujours la place de trois lignes (posées : leur vraie hauteur) : d'une forme ou d'un onglet à l'autre, rien ne bouge.
	_shape_lines.custom_minimum_size.y = steppers.largeur.row.get_combined_minimum_size().y * 3.0 + _shape_lines.get_theme_constant("separation") * 2.0
	_fit()

func _fit() -> void:
	var margins := panel.get_theme_stylebox("panel").get_minimum_size().y
	scroll.custom_minimum_size.y = minf(_content.get_combined_minimum_size().y, _screen.size.y - margins)

# --- Clavier et molette ---

func focus(id: String) -> void:
	tiles[id if tiles.has(id) else "auto"].grab_focus()

# Les cases où l'on peut aller, dans l'ordre de l'écran.
func stops() -> Array:
	return panel.find_children("*", "Control", true, false).filter(func(each: Control) -> bool:
		return (each is LineEdit or each is Button and not each.disabled) and each.is_visible_in_tree())

func move(step: int) -> void:
	var list := stops()
	var place := list.find(get_viewport().gui_get_focus_owner())
	list[wrapi(place + step, 0, list.size()) if place >= 0 else 0].grab_focus()

func step_size(key: String, way: int) -> void:
	shown().set_size(key, shown().sizes()[key] + way)

func step_offset(axis: String, way: int) -> void:
	shown().set_offset(axis, shown().offset(world.tight())[Brush.OFFSETS.find(axis)] / 2 + way, world.tight())

func _input(event: InputEvent) -> void:
	if not visible or not _content.is_inside_tree():
		return
	var writing := name_field != null and name_field.has_focus()
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if event.pressed:
			_wheel(event)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if not naming.is_empty():
			_cancel_name()
		elif putting:
			putting = false
			refresh()
		elif setting:
			_set_up(false)
		else:
			close()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_TAB:
		move(-1 if event.shift_pressed else 1)
	elif not writing and event is InputEventKey and event.pressed and event.ctrl_pressed and not event.alt_pressed and event.keycode in [KEY_C, KEY_V]:
		if not event.echo:
			copy_or_paste(event.keycode == KEY_V)
	elif not writing and event.is_action_pressed("brush_next"):
		close()
	else:
		return
	get_viewport().set_input_as_handled()

func _wheel(event: InputEventMouseButton) -> void:
	var up := event.button_index == MOUSE_BUTTON_WHEEL_UP
	# Alt + molette, comme dans le jeu : « Par défaut », Auto, puis les favoris.
	if event.alt_pressed:
		gestures.step_favorite(-1 if up else 1)
		return
	for id: String in steppers:
		var row: Control = steppers[id].row
		if row.is_visible_in_tree() and row.get_global_rect().has_point(event.position):
			if not (steppers[id].more if up else steppers[id].less).disabled:
				steppers[id].step.call(1 if up else -1)
			return
	move(-1 if up else 1)

# Ce que le panneau n'a pas pris n'arrive pas au jeu (I, F, C, les chiffres…).
func _unhandled_key_input(_event: InputEvent) -> void:
	if visible:
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventAction:
		get_viewport().set_input_as_handled()

# Ce que fait un clic, et la limite : une souris et ses petits cubes (ceux du geste en couleur). Trop grand : la souris barrée et
# tout en rouge, le clic ne fait rien. Une tranche de passage plus grande que la limite : le nombre de clics (« ×4 »).
class Gauge extends Control:
	var used := 0
	var most := 0
	var red := false
	# Le clic droit : l'autre bouton de la souris.
	var right := false
	var empty_color := Color.GRAY
	# Un carré par sous-cellule jusque-là ; au-dessus, une barre.
	const SQUARES := 256

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_use(now: int, limit: int, too_big: bool, for_right := false) -> void:
		if now != used or limit != most or too_big != red or for_right != right:
			right = for_right
			used = now
			most = limit
			red = too_big
			queue_redraw()

	# Trop de sous-cellules pour un carré chacune (Créatif) : une barre qui se remplit ; une seule se voit encore.
	func _draw_bar(place: Rect2, colors: Array) -> void:
		var tall := size.y * 0.34
		var bar := Rect2(place.position.x, (size.y - tall) * 0.5, place.size.x, tall).grow(-1.0)
		var filled := Rect2(bar.position, Vector2(clampf(bar.size.x * used / most, 3.0, bar.size.x), bar.size.y))
		draw_rect(filled, colors[1])
		draw_rect(Rect2(filled.position, Vector2(filled.size.x, filled.size.y * 0.28)), colors[0])
		draw_rect(bar, empty_color, false, 1.0)

	func _draw() -> void:
		var unit := minf(size.y, size.x * 0.34)
		var middle := Vector2(unit * 0.5, size.y * 0.5)
		Tile.draw_mouse(self, middle, unit * (0.8 if red else 1.0), right)
		if red:
			# La barre passe à côté du bouton de couleur : on voit encore quel clic c'est.
			var ring := unit * 0.45
			var slash := Vector2(1, -1).normalized() * ring
			for wide: float in [unit * 0.14, unit * 0.085]:
				var color := Color.WHITE if wide > unit * 0.1 else Color("#d3302b")
				draw_arc(middle, ring, 0.0, TAU, 40, color, wide, true)
				draw_line(middle - slash, middle + slash, color, wide, true)
		elif used > most:
			var font := get_theme_default_font()
			var times := "×%d" % ceili(used / float(most))
			var font_px := roundi(unit * 0.36)
			var wide := font.get_string_size(times, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x
			var badge := Rect2(middle + Vector2(-0.1, 0.08) * unit, Vector2(wide + unit * 0.16, unit * 0.42))
			draw_rect(badge, Tile.INK)
			draw_string(font, badge.position + Vector2(unit * 0.08, (badge.size.y + font.get_ascent(font_px) - font.get_descent(font_px)) * 0.5), times, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, Color.WHITE)
		var place := Rect2(unit * 1.15, 0.0, size.x - unit * 1.15, size.y)
		var colors: Array = ShapeView.RED if red else ShapeView.CLAY
		if most > SQUARES:
			_draw_bar(place, colors)
			return
		var columns := 16 if most > 32 else mini(most, 4)
		var rows := ceili(most / float(columns))
		var side := minf(minf(place.size.x / columns, place.size.y / rows), size.y * 0.5)
		var start := place.get_center() - Vector2(columns, rows) * side * 0.5
		for index in most:
			var box := Rect2(start + Vector2(index % columns, index / columns) * side, Vector2.ONE * side).grow(-side * 0.09)
			if index < used:
				draw_rect(box, colors[1])
				draw_rect(Rect2(box.position, Vector2(box.size.x, box.size.y * 0.28)), colors[0])
			else:
				draw_rect(box, empty_color, false, 1.0)
