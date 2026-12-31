extends Node
# L'écran de départ (0.1.3.1, #251, demande de l'utilisateur) : Instances à gauche (0.1.3.3, #442), Launcher au milieu avec un petit Jouer
# dessous (l'accueil du jeu, dans la dernière version jouée), et à droite, en petit : Rapport de plantage (0.1.3.10, #313), Poubelle (0.1.3.6,
# #444), Stockage (0.1.3.11, #491) et « Mods », qui annonce la 0.2 (0.1.3.10, #443) ; « Réparer » sous Instances (0.1.3.6, #479). Il ne lit rien du jeu : il s'affiche tout de suite, sur PC comme sur le
# Web. Ensuite, tant que le joueur ne fait rien, il prépare le launcher, puis le jeu (scenes/main.tscn) en dessous, caché.
# Un clic passe toujours avant : ce qui est demandé est préparé d'abord.
# 0.1.3.9 (#237, demande de l'utilisateur), trois cas :
# - le Web (et tout ce qui n'a pas d'instances) : comme avant ;
# - OrbMeka Bureau (desk.gd), un programme à part : tous ces panneaux, mais jamais le jeu, que le launcher ouvre dans son propre programme ;
# - le jeu sur Windows : seulement une porte (_door). Son accueil s'ouvre tout de suite ; s'il y a une question, elle se montre seule, puis le jeu s'ouvre.
const UiTheme = preload("res://scripts/menus/ui_theme.gd")
const UserSettings = preload("res://scripts/menus/user_settings.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
const LauncherPage = preload("res://scripts/launcher/launcher_page.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const InstancesPage = preload("res://scripts/launcher/launcher_instances.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const START := "res://scenes/start.tscn"
const GAME := "res://scenes/main.tscn"
const APPS := {
	"play": {"name": "Jouer", "image": "launcher_depart_jouer"},
	"instances": {"name": "Instances", "image": "launcher_depart_instances"},
	"launcher": {"name": "Launcher", "image": "launcher_depart_launcher"},
	"crash": {"name": "Rapport de plantage", "image": "launcher_depart_plantage"},
	"trash": {"name": "Poubelle", "image": "launcher_depart_poubelle"},
	"repair": {"name": "Réparer", "image": "launcher_reparer"},
	"storage": {"name": "Stockage", "image": "launcher_stockage"},
	"mods": {"name": "Mods", "image": "launcher_depart_mods"},
}
# Par colonne, de haut en bas ; celui du bas est aligné d'une colonne à l'autre. La troisième : quatre petits, de la même hauteur (0.1.3.11, #491).
const SMALL_IMAGE_MIN := 48.0
const COLUMNS := [["instances", "repair"], ["launcher", "play"], ["crash", "trash", "storage", "mods"]]
const SMALL := ["play", "repair", "crash", "trash", "storage", "mods"]
# Leurs paramètres (0.1.3.3) : un engrenage en haut à gauche de chacune. « repair » : l'application elle-même, sur la même page, sans rien à régler.
const OPTIONS := {"start": "Paramètres du bureau", "instances": "Paramètres des instances", "launcher": "Paramètres du launcher", "crash": "Paramètres du rapport de plantage", "trash": "Paramètres de la Poubelle", "repair": "Réparer"}
# Ce que ces pages contiennent, lu seulement en les ouvrant (Windows) ; les autres sont vides pour l'instant.
const OPTION_PAGES := {"repair": "res://scripts/launcher/repair_page.gd", "trash": "res://scripts/launcher/trash_options.gd"}
# « Stockage » (0.1.3.10, #458 ; une application à elle depuis la 0.1.3.11, #491).
const STORAGE_PAGE := "res://scripts/launcher/storage_page.gd"
# Sur le Web (0.1.3.6, demande de l'utilisateur) : leurs vrais menus à regarder, avec des exemples (windows_preview.gd). À compléter avec chaque nouvelle page.
const ONLY_WINDOWS := ["instances", "trash", "repair", "crash", "storage", "mods"]
const ONLY_WINDOWS_NOTE := "Seulement sur Windows"
const PREVIEW := "res://scripts/launcher/windows_preview.gd"
const MODS_PAGE := "res://scripts/launcher/mods_page.gd"
const CRASH_PAGE := "res://scripts/launcher/crash_page.gd"
# « Joueurs » (OrbMeka Bureau 0.3, #271) : chacun voit seulement ses instances.
const PLAYERS_PAGE := "res://scripts/launcher/players_page.gd"
# Les plantages notés par le jeu et par le gardien (Windows).
const CRASHES := "res://scripts/launcher/crash_report.gd"
# Les sons de ses boutons (OrbMeka Bureau seulement : ailleurs, ceux du jeu).
const SOUNDS := "res://scripts/launcher/desk_sounds.gd"
const TRASH_PAGE := "res://scripts/launcher/trash_page.gd"
const TRASH := "res://scripts/launcher/trash_bin.gd"
const UPDATE_PAGE := "res://scripts/launcher/update_page.gd"
# Windows seulement, lus quand il faut (0.1.3.9).
const LOOK := "res://scripts/menus/look.gd"
const DESK_OPTIONS := "res://scripts/launcher/desk_options.gd"
const VERSIONS := "res://scripts/launcher/desk_versions.gd"
const HEADER := "res://scripts/launcher/desk_header.gd"
const FINISH := "res://scripts/launcher/finish_first.gd"
const GUARD := "res://scripts/launcher/desk_guard.gd"
const GAME_DOOR := "res://scripts/launcher/game_door.gd"
const QUESTIONS := "res://scripts/launcher/launcher_worlds.gd"
# Dans le bureau, une seule page de paramètres pour ces trois-là.
const TOGETHER := ["start", "instances", "launcher"]
const DESK_TITLE := "Paramètres d'OrbMeka Bureau"
const TILE_TEXT := 34
# Un petit panneau : un quart de sa colonne ; et la petite ligne sous un nom.
const SMALL_TEXT := 26
const NOTE_TEXT := 20
const PLAY_SHARE := 0.25
const PLAY_SHARE_WEB := 0.5
# Les panneaux prennent presque tout l'écran ; en haut, juste la place de la croix.
const EDGE := 26
const TOP := 66
const TITLE_TEXT := 38
const GAP := 22
# L'image d'un panneau : une part de sa largeur et de sa hauteur, jamais plus grande que le fichier (384).
const IMAGE_SHARE := Vector2(0.74, 0.52)
const IMAGE_MAX := 384.0
# Entre l'image d'un grand panneau, son nom et sa petite ligne.
const LINE_GAP := 24
# Plus petite, une image ne se reconnaît plus : elle s'en va.
const IMAGE_MIN := 28.0
const QUIET_MS := 700

# Le jeu (app.gd), une fois prêt ; donné d'avance quand ce sont les menus qui créent cet écran (app_launcher.gd).
var app: Control
var settings: RefCounted
# Liste de mondes d'essai (tests, captures) ; sinon le jeu lit celle du joueur.
var catalog: RefCounted
var online := true
var layer: CanvasLayer
var root: Control
var background: ColorRect
var page := ""
var home: Control
# Ces deux-là : une flèche, un titre et la croix (_host), et leur page dessous, lue en l'ouvrant.
var crash: Control
var crash_page: Control
var mods: Control
var mods_page: Control
var storage: Control
var storage_page: Control
var storage_back: Button
var players: Control
var players_page: Control
var players_back: Button
var players_cross: Button
# En haut à gauche, à côté de l'engrenage : le joueur choisi.
var player_button: Button
var options: Control
# Les sons des boutons (OrbMeka Bureau) ; gardés quand cet écran est refait.
var sounds: Node
# Le bandeau des menus de Windows, sur le Web.
var preview: PanelContainer
var options_title: Label
var options_words: Label
# Le titre en haut et la page de OPTION_PAGES dessous, à la place du titre au milieu.
var options_top: Label
var option_pages := {}
var trash_page: Control
# « Attention », avant de ranger autrement les dossiers du joueur (0.1.3.7, #464) : seule à l'écran, rien d'autre ne se lit ni ne se prépare.
var update_page: Control
# L'application dont la page de paramètres est ouverte : la flèche y ramène.
var options_of := "start"
var tiles := {}
var tile_names := {}
var tile_notes := {}
var instances_page: Control
# Le launcher d'avant un changement d'instance : sa liste de versions n'est pas redemandée à GitHub.
var known: RefCounted
var titles := []
var launcher_page: Control
var quit_button: Button
var crash_back: Button
var mods_back: Button
var options_back: Button
var gears := {}
var waiting: Label
# Demandé avant que le jeu soit prêt : « home », « settings » ou « worlds ».
var wanted := ""
var alone := false
# La porte du jeu (Windows) : jamais les panneaux.
var _door := false
# Le nom et la version de l'application, en haut (le bureau).
var header: Control
# Une phrase à lui, par-dessus tout : ce que le changement de version a donné (le bureau), ou pourquoi le jeu ne s'ouvre pas (la porte).
var phrase: ColorRect
# Finit ce qui est important avant de fermer (finish_first.gd).
var finish: CanvasLayer
# Les essais mettent la leur.
var close_program := func() -> void: get_tree().quit()
var _going := false
var _asked := false
var _frames := 0
var _last_action := -QUIET_MS
var _theme_key := []

func _ready() -> void:
	name = "StartScreen"
	process_mode = Node.PROCESS_MODE_ALWAYS
	alone = app == null
	if alone:
		Instances.begin()
	_door = Instances.on() and not Desk.on()
	if alone:
		UiTheme.use_web_fonts()
		get_window().min_size = Vector2i(800, 450)
		if settings == null and Desk.on():
			# Jamais user:// : ce n'est que ce que le moteur écrit pour lui.
			settings = UserSettings.new(Instances.own_settings("start").path_join("affichage.json"))
		elif settings == null:
			# Rien ne s'écrit avant la réponse.
			if not Instances.waiting:
				UserSettings.copy_old_files("user://", "user://".path_join(UserSettings.FOLDER))
			settings = UserSettings.new()
	layer = CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	root = Control.new()
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if Desk.on():
		# Avant les boutons.
		if sounds == null:
			sounds = load(SOUNDS).new()
		add_child(sounds)
	background = ColorRect.new()
	root.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_home()
	if alone:
		_take_close()
	if alone and Instances.waiting:
		_ask_update()
		return
	if _door:
		_start_door()
		return
	_build_hosts()
	_build_options()
	_crash_due = Desk.on()
	if alone:
		# La question est peut-être chez les anciennes versions du jeu, où le bureau ne se met jamais tout seul.
		if Desk.on() and not _words_read and Desk.asked(Desk.BACK):
			load(GUARD).lead()
		open("start")
		var next := Instances.after
		Instances.after = ""
		if Desk.on():
			_show_news()
			if not _words_read:
				next = "repair" if Desk.asked(Desk.REPAIR) else "launcher" if Desk.asked(Desk.BACK) else next
			_words_read = true
		# Lancé par un autre launcher (0.1.3.3) : « Jouer » y a déjà été cliqué.
		if Instances.PLAY in OS.get_cmdline_user_args() and not _played_once:
			_play_after = true
		_played_once = true
		if next.is_empty() and _play_after:
			next = "play"
		if not next in [Instances.UPGRADE, Instances.OLD_WORLDS]:
			_play_after = false
		if not next.is_empty():
			choose(next)
			# Dite à l'instant (_show_news) : devant la page qui vient de s'ouvrir.
			if phrase != null and phrase.visible:
				_build_phrase()
				phrase.safe_button.grab_focus()
	else:
		layer.hide()

# Les mots donnés au bureau (« --reparer », « --retour ») : une seule fois, même si cet écran est refait.
static var _words_read := false

# Le bureau se devine derrière, sans rien à y cliquer (dans le jeu : rien que le fond). Une fois la réponse donnée, tout est refait, avec les bonnes données.
func _ask_update() -> void:
	page = "update"
	if Desk.on():
		# La question est à l'écran : cette version s'est bien ouverte, même si le joueur répond « Plus tard » (sans settle, elle passait pour ratée).
		load(VERSIONS)._clear_try(load(VERSIONS).mine)
	_dress()
	home.visible = not _door
	home.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	update_page = load(UPDATE_PAGE).new()
	root.add_child(update_page)
	update_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	update_page.answered.connect(func() -> void:
		Instances.go_on()
		_restart.call_deferred())
	update_page.later.connect(quit)
	OS.low_processor_usage_mode = true
	get_window().title = _program()
	update_page.open()

static var _played_once := false
# « Jouer » attend la fin d'une question (choose), même si cet écran est refait entre-temps.
static var _play_after := false

func _build_home() -> void:
	home = Control.new()
	root.add_child(home)
	home.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", GAP)
	home.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, EDGE)
	row.offset_top = TOP
	for id: String in APPS:
		tiles[id] = _panel(id, id in SMALL)
		tiles[id].size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Sur le Web aussi depuis la 0.1.3.6, avec ce qui n'y est qu'à regarder (ONLY_WINDOWS).
	for ids: Array in COLUMNS:
		var column := _column(row)
		var last: Button = tiles[ids[-1]]
		if ids.size() > 2:
			for id: String in ids:
				column.add_child(tiles[id])
			continue
		column.add_child(tiles[ids[0]])
		column.add_child(last)
		# Sur le Web, on vient surtout pour jouer ; « Réparer » garde la même taille.
		var share := PLAY_SHARE_WEB
		if Instances.on():
			# Celui du bas a exactement la hauteur d'un des quatre petits de la dernière colonne : trois écarts de moins à se partager, contre un.
			column.resized.connect(_align_small.bind(column, tiles[ids[0]], last))
			share = PLAY_SHARE
		tiles[ids[0]].size_flags_stretch_ratio = 1.0 - share
		last.size_flags_stretch_ratio = share
	quit_button = LauncherTheme.cross("Fermer " + _program(), func() -> void:
		if _just_came():
			return
		if sounds != null:
			sounds.press(quit_button)
		quit())
	if Desk.on():
		LauncherTheme.paint_cross(quit_button, LauncherTheme.CROSS_CLOSES)
	quit_button.visible = not OS.has_feature("web")
	home.add_child(quit_button)
	LauncherTheme.in_corner(quit_button)
	_add_gear("start", home)
	if Desk.on():
		player_button = LauncherTheme.gear("Joueurs", open.bind("players"))
		player_button.icon = MenuImages.texture("launcher_joueurs")
		# Un pseudo à côté : l'image garde sa taille.
		player_button.expand_icon = false
		player_button.add_theme_constant_override("icon_max_width", 42)
		home.add_child(player_button)
		LauncherTheme.in_left_corner(player_button)
		player_button.position.x += gears.start.custom_minimum_size.x + 8.0
	waiting = Label.new()
	waiting.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	waiting.text = OPENING
	waiting.visible = false
	root.add_child(waiting)
	waiting.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_KEEP_SIZE, 36)
	waiting.grow_vertical = Control.GROW_DIRECTION_BEGIN

# Quatre petits et trois écarts dans toute la hauteur : celui du bas prend la même.
func _align_small(column: Control, above: Control, last: Control) -> void:
	var small := (column.size.y - 3.0 * GAP) / 4.0
	if small <= 0.0:
		return
	last.size_flags_stretch_ratio = small
	above.size_flags_stretch_ratio = maxf(1.0, column.size.y - GAP - small)

func _column(parent: Node) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", GAP)
	parent.add_child(column)
	return column

const OPENING := "Ouverture du jeu…"

# Un panneau : un seul bouton, avec sa grande image, son nom et une petite ligne au milieu ; small : l'image à gauche, le reste à droite.
func _panel(id: String, small := false) -> Button:
	var tile := Button.new()
	tile.theme_type_variation = "LauncherTile"
	tile.accessibility_name = APPS[id].name
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.pressed.connect(func() -> void:
		_from = "start"
		choose(id))
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 0 if small else LINE_GAP)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: BoxContainer = HBoxContainer.new() if small else column
	if small:
		box.add_theme_constant_override("separation", 16)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
	# Très grand texte (0.1.3.8) : un peu trop haut, il prend sur les deux marges au lieu de sortir par le bas.
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	var image := TextureRect.new()
	image.texture = MenuImages.texture(APPS[id].image)
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(image)
	if small:
		box.add_child(column)
	var label := Label.new()
	label.text = APPS[id].name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if small else HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(label)
	tile_names[id] = label
	var note := Label.new()
	note.horizontal_alignment = label.horizontal_alignment
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.visible = false
	column.add_child(note)
	tile_notes[id] = note
	if small:
		var fit_small := _fit_small.bind(tile, image, [label, note])
		tile.resized.connect(fit_small)
		column.minimum_size_changed.connect(fit_small, CONNECT_DEFERRED)
		return tile
	var fit := _fit_image.bind(tile, image, column)
	tile.resized.connect(fit, CONNECT_DEFERRED)
	column.minimum_size_changed.connect(fit, CONNECT_DEFERRED)
	return tile

# Une longue petite ligne qui ne laisserait presque rien à l'image (très grand texte) : au survol seulement ; la page de l'application la dit aussi.
func _fit_small(tile: Control, image: Control, labels: Array) -> void:
	var note: Label = labels[1]
	note.visible = not note.text.is_empty()
	var side := _small_side(tile, labels)
	tile.tooltip_text = ""
	if side < SMALL_IMAGE_MIN and note.visible:
		tile.tooltip_text = note.text
		note.visible = false
		side = _small_side(tile, labels)
	image.custom_minimum_size = Vector2.ONE * maxf(0.0, side)

# Le côté de l'image pour que ces textes tiennent à côté ; moins de 0 : ils ne tiennent pas.
static func _small_side(tile: Control, labels: Array) -> float:
	var side := minf(tile.size.y - 28.0, tile.size.x * 0.34)
	while side >= 0.0 and _words_height(labels, tile.size.x - 44.0 - side) > tile.size.y - 6.0:
		side -= 8.0
	return side

# Avec un très grand texte, l'image laisse la place à son nom, puis les lignes se rapprochent : rien ne dépasse du panneau.
func _fit_image(tile: Control, image: Control, column: Control) -> void:
	var gaps := column.get_children().filter(func(part: Control) -> bool: return part.visible).size() - 1
	var words := column.get_combined_minimum_size().y - image.get_combined_minimum_size().y - gaps * column.get_theme_constant("separation")
	var gap := LINE_GAP if tile.size.y - 28.0 - words - gaps * LINE_GAP > 0.0 else 4
	if gap != column.get_theme_constant("separation"):
		column.add_theme_constant_override("separation", gap)
	words += gaps * gap
	var height := clampf(tile.size.y - 28.0 - words, 0.0, minf(IMAGE_MAX, minf(tile.size.x * IMAGE_SHARE.x, tile.size.y * IMAGE_SHARE.y)))
	if height < IMAGE_MIN:
		height = 0.0
	if not is_equal_approx(height, image.custom_minimum_size.y):
		image.custom_minimum_size.y = height

# La hauteur de ces textes, passés à la ligne dans cette largeur.
static func _words_height(labels: Array, width: float) -> float:
	var height := 0.0
	for label: Label in labels:
		if label.visible:
			height += label.get_theme_font("font").get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, width, label.get_theme_font_size("font_size")).y
	return height

func _add_gear(id: String, parent: Control) -> void:
	gears[id] = LauncherTheme.gear(_options_title(id), open_options.bind(id))
	parent.add_child(gears[id])
	LauncherTheme.in_left_corner(gears[id])

func _build_hosts() -> void:
	crash = _host("crash")
	crash_back = _arrow(crash)
	_add_gear("crash", crash)
	gears.crash.position.x += crash_back.custom_minimum_size.x + 12.0
	mods = _host("mods")
	mods_back = _arrow(mods)
	storage = _host("storage")
	storage_back = _arrow(storage)
	if Desk.on():
		players = Control.new()
		root.add_child(players)
		players.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		# Le code attendu, il n'y a pas de bureau où revenir : elle ferme.
		players_cross = LauncherTheme.cross(LauncherTheme.TO_DESK, func() -> void:
			if not _locked():
				open("start")
			elif not _just_came():
				quit())
		players.add_child(players_cross)
		LauncherTheme.in_corner(players_cross)
		players_back = _arrow(players)

# La place d'une page : son nom en haut (OrbMeka Bureau : dans son bandeau) et la croix.
func _host(id: String) -> Control:
	var made := Control.new()
	root.add_child(made)
	made.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not Desk.on():
		titles.append(_top_title(made, APPS[id].name))
	_desk_cross(made)
	return made

func _top_title(parent: Control, words := "") -> Label:
	var label := Label.new()
	label.text = words
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 14)
	return label

func _desk_cross(parent: Control) -> void:
	var cross := LauncherTheme.cross(LauncherTheme.TO_DESK, open.bind("start"))
	parent.add_child(cross)
	LauncherTheme.in_corner(cross)

func _arrow(parent: Control) -> Button:
	var button := Button.new()
	button.text = "←"
	button.tooltip_text = "Retour"
	button.accessibility_name = "Retour"
	button.custom_minimum_size = Vector2(46, 42)
	button.pressed.connect(_go_back)
	parent.add_child(button)
	LauncherTheme.in_left_corner(button)
	return button

func _put_page(made: Control, parent: Control) -> void:
	parent.add_child(made)
	made.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	made.offset_top = TOP
	made.use_theme(root.theme, settings.theme())

func _build_mods() -> void:
	if mods_page == null:
		mods_page = load(MODS_PAGE).new()
		_put_page(mods_page, mods)

func _build_storage() -> void:
	if storage_page != null:
		return
	storage_page = load(STORAGE_PAGE).new()
	if not Instances.on():
		_examples()
		storage_page.examples = storage_page.example()
	if app != null:
		storage_page.attach_sound = app._sounds().attach
	storage_page.occupied = func() -> String:
		for part: Control in [launcher_page, trash_page]:
			if part != null and not part.busy_with().is_empty():
				return part.busy_with()
		return ""
	storage_page.go.connect(_go_to)
	storage_page.back_up_wanted.connect(_back_up)
	storage_page.emptied.connect(func() -> void:
		if page == "start":
			_show_notes())
	_put_page(storage_page, storage)

func _build_players() -> void:
	if players_page != null:
		return
	players_page = load(PLAYERS_PAGE).new()
	players_page.why_wait = func() -> String:
		var why := _why_stay()
		return why if not why.is_empty() or _calm() else "Un instant : le launcher n'a pas fini."
	players_page.entered.connect(func() -> void:
		# then_code : la page se rouvre, pour demander son code au premier joueur.
		var next := "players" if players_page.then_code else _after_code
		_after_code = "start"
		_build_launcher()
		_instance_chosen(false, next))
	_put_page(players_page, players)

# Le bureau vient de s'ouvrir, et le dernier joueur a un code : rien d'autre ne se montre avant (open, choose). Ce qui était demandé attend.
var _after_code := "start"

func _locked() -> bool:
	return Desk.on() and Instances.Players.locked()

# « Réparer », par son raccourci : sans code (demande de l'utilisateur, 28.12), pour le jour où plus rien d'autre ne marche. Lui seul : le reste attend le code.
func _only_repairs(what: String) -> bool:
	return what == "repair" and Desk.asked(Desk.REPAIR)

# « Tout sauvegarder » : c'est le launcher qui le fait.
func _back_up() -> void:
	if _leaves_storage(_back_up):
		open("launcher")
		# Il lit peut-être la liste des versions du jeu.
		launcher_page._when_free(launcher_page.back_up)

# On quitte « Stockage » : faux, une question d'abord (ce qu'on vient d'y supprimer), puis then.
func _leaves_storage(then: Callable) -> bool:
	return page != "storage" or storage_page == null or not Instances.on() or storage_page.leave(then)

func _build_crash() -> void:
	if crash_page != null:
		return
	crash_page = load(CRASH_PAGE).new()
	if not Instances.on():
		_examples()
		crash_page.examples = crash_page.example()
	if app != null:
		crash_page.attach_sound = app._sounds().attach
	crash_page.relaunch.connect(_relaunch)
	_put_page(crash_page, crash)

func _only_windows(id: String) -> bool:
	return not Instances.on() and ONLY_WINDOWS.has(id)

# Sur le Web : un menu de Windows s'ouvre à regarder, sous son bandeau (windows_preview.gd).
var _previewed: Control

func _show_preview(next: String) -> void:
	if _previewed != null:
		_previewed.offset_top = 0.0
	_previewed = {"trash": trash_page, "instances": instances_page, "crash": crash, "storage": storage, "options": options if option_pages.has(options_of) else null}.get(next)
	if preview != null:
		preview.visible = _previewed != null
	if _previewed == null:
		return
	if next == "options":
		_hold(option_pages[options_of], [])
	elif next == "crash":
		_hold(crash_page, [])
	elif next == "storage":
		# Ses listes se déplient ici aussi.
		storage_page.filled = func() -> void: preview.hold(storage_page, storage_page.free_buttons())
	else:
		_hold(_previewed, [_previewed.back_button, _previewed.gear_button, _previewed.desk_button])
	preview.show_for(options_of if next == "options" else next)
	_place_preview()

func _hold(made: Control, free: Array) -> void:
	made.filled = func() -> void: preview.hold(made, free)

func _place_preview() -> void:
	if _previewed != null:
		_previewed.offset_top = preview.size.y

# Avant de créer une de ces pages : ses exemples ; {} sur Windows.
func _examples() -> Dictionary:
	if Instances.on():
		return {}
	if preview == null:
		preview = load(PREVIEW).new()
		root.add_child(preview)
		preview.hide()
		preview.use_theme(root.theme, settings.theme(), UiTheme.scaled(NOTE_TEXT, settings.values.text_px / UserSettings.BASE_TEXT_PX))
		preview.resized.connect(_place_preview)
	return load(PREVIEW).examples()

func _build_options() -> void:
	options = _empty_page("", NOTHING)
	options_title = titles.back()
	options_words = options_title.get_parent().get_child(1)
	options_top = _top_title(options)
	titles.append(options_top)
	options_back = _arrow(options)

const NOTHING := "Rien à régler pour l'instant."

func _options_title(id: String) -> String:
	return DESK_TITLE if Desk.on() and id in TOGETHER else OPTIONS[id]

func open_options(id: String) -> void:
	_back_to_repair = false
	options_of = id
	options_title.text = _options_title(id)
	options_top.text = options_title.text
	var made := _option_page(id)
	options_title.visible = made == null
	options_words.visible = made == null
	options_top.visible = made != null
	for each: Control in option_pages.values():
		each.visible = each == made
	open("options")
	if made != null:
		made.open()
		made.focus_first()

# La page des paramètres de cette application ; null : rien à régler.
func _option_page(id: String) -> Control:
	var together := Desk.on() and id in TOGETHER
	if together:
		id = "start"
	elif not OPTION_PAGES.has(id):
		return null
	if not option_pages.has(id):
		var made: Control = load(DESK_OPTIONS if together else OPTION_PAGES[id]).new()
		if _examples().has(id + "_options"):
			made.examples = _examples()[id + "_options"]
		options.add_child(made)
		made.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		made.offset_top = TOP
		made.use_theme(root.theme, settings.theme())
		if made.has_signal("worlds_changed"):
			made.worlds_changed.connect(_reload_worlds)
		if together:
			made.online = online
			made.why_stay = _why_stay
			made.titled.connect(func(words: String) -> void: options_top.text = words if not words.is_empty() else DESK_TITLE)
			made.moved.connect(func(_version: String) -> void: _end())
			made.volume_changed.connect(func(percent: float, still: bool) -> void:
				sounds.set_volume(percent)
				if still:
					sounds.play("click"))
			made.look_changed.connect(_look_changed)
		if id == "repair":
			made.restart_wanted.connect(func() -> void: _repaired = true)
			made.instances_wanted.connect(func() -> void: choose("instances"))
			if Desk.on() and made.has_signal("versions_wanted"):
				made.versions_wanted.connect(func() -> void:
					if _locked():
						choose("start")
						return
					open_options("start")
					if page == "options" and options_of == "start":
						option_pages.start.open_versions()
						_back_to_repair = true)
			made.busy_elsewhere = func() -> bool: return launcher_page != null and (launcher_page.busy() or launcher_page.moving)
		option_pages[id] = made
	return option_pages[id]

# Les versions d'OrbMeka Bureau, ouvertes depuis « Réparer » : le retour y ramène.
var _back_to_repair := false

# « Réparer » a remis des réglages, la bibliothèque ou la fiche de l'instance ouverte ici : ceux gardés en mémoire sont vieux. Cet écran est refait en entier,
# mais seulement en quittant la page : elle dit d'abord ce qu'elle a fait.
var _repaired := false

# Pendant qu'elle travaille, rien d'autre ne lit ni ne range les mondes ici.
func _repairing() -> bool:
	return option_pages.has("repair") and option_pages.repair.working

func _reload_worlds() -> void:
	if app != null:
		app.reload_worlds()

# Un titre et une ligne au milieu, la croix en haut à droite.
func _empty_page(title: String, words: String) -> Control:
	var made := Control.new()
	root.add_child(made)
	made.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	made.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 24)
	center.add_child(column)
	_desk_cross(made)
	for text: String in [title, words]:
		var label := Label.new()
		label.text = text
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)
		if label.get_index() == 0:
			titles.append(label)
	return made

# Les petites lignes sous chaque nom. 0.1.3.8 (#237, accord de l'utilisateur) : la version du jeu est celle de l'instance ; « Launcher », la sienne (Desk.APPS).
func _show_notes() -> void:
	var chosen := Instances.chosen
	var version := Instances.version_of(chosen) if Instances.on() else LauncherPage.Launcher.current_version()
	if player_button != null:
		# Son pseudo, seulement s'ils sont plusieurs.
		var one: Dictionary = Instances.Players.view()
		player_button.text = str(one.get("name", ""))
		player_button.accessibility_name = "Joueurs" if one.is_empty() else "Joueur : " + one.name
		player_button.tooltip_text = player_button.accessibility_name
		player_button.add_theme_font_size_override("font_size", UiTheme.scaled(NOTE_TEXT, settings.values.text_px / UserSettings.BASE_TEXT_PX))
		player_button.reset_size()
	var words := {"launcher": "Version du jeu : " + version}
	if Instances.on():
		words.play = ("Dernière version du jeu : " if chosen.is_empty() else "Version du jeu : ") + version
		# Une seule fois : chaque chose de la Poubelle a sa note à lire.
		var bin: String = load(TRASH).summary()
		if bin != "Vide":
			words.trash = bin
		# Les mêmes trois lignes : l'instance choisie, sa version du jeu, puis la version de l'application.
		var place := "Instance : %s\n%s\n" % [Instances.name_of(chosen), words.launcher]
		words.instances = place + "Instances : " + Desk.APPS.instances
		words.launcher = place + "Launcher : " + Desk.APPS.launcher
	for id: String in ONLY_WINDOWS:
		if _only_windows(id):
			words[id] = ONLY_WINDOWS_NOTE
	words.mods = load(MODS_PAGE).when()
	for id: String in tile_notes:
		tile_notes[id].text = words.get(id, "")
		tile_notes[id].visible = words.has(id)

func _build_launcher() -> void:
	if launcher_page != null:
		return
	launcher_page = LauncherPage.new()
	if known != null:
		launcher_page.launcher = known
		launcher_page.refreshed = true
	launcher_page.online = online
	if app != null:
		launcher_page.attach_sound = app._sounds().attach
	# 0.1.3.2 (#440) : la liste des mondes que le launcher protège, la même que celle du jeu.
	if catalog != null:
		launcher_page.worlds_index = catalog.storage_path
	elif app != null:
		launcher_page.worlds_index = app.worlds_index()
	if Instances.on():
		launcher_page.worlds_index = Instances.index_of(Instances.chosen)
	launcher_page.visible = false
	root.add_child(launcher_page)
	root.move_child(waiting, -1)
	launcher_page.use_theme(root.theme, settings.theme())
	launcher_page.back_wanted.connect(_go_back)
	launcher_page.desk_wanted.connect(open.bind("start"))
	launcher_page.options_wanted.connect(open_options.bind("launcher"))
	launcher_page.instance_chosen.connect(_instance_chosen)
	launcher_page.said.connect(func(words: String) -> void:
		if instances_page != null:
			instances_page.say(words))
	if Desk.on():
		launcher_page.gear_button.tooltip_text = DESK_TITLE
		launcher_page.gear_button.accessibility_name = DESK_TITLE
		launcher_page.played.connect(_played)
		launcher_page.comes_back = _game_over
		return
	launcher_page.play_here.connect(ask.bind("home"))
	launcher_page.settings_wanted.connect(ask.bind("settings"))
	launcher_page.worlds_wanted.connect(ask.bind("worlds"))
	launcher_page.worlds_changed.connect(_reload_worlds)
	if _door:
		# Elle ne sert qu'à poser ses questions : le reste ne se voit pas, et ne demande rien à Internet.
		launcher_page.get_child(0).hide()
		launcher_page.online = false

func _build_instances() -> void:
	_build_launcher()
	if instances_page != null:
		return
	instances_page = InstancesPage.new()
	instances_page.launcher_page = launcher_page
	instances_page.examples = _examples().get("instances", [])
	instances_page.visible = false
	root.add_child(instances_page)
	root.move_child(waiting, -1)
	if Desk.on():
		instances_page.gear_button.tooltip_text = DESK_TITLE
		instances_page.gear_button.accessibility_name = DESK_TITLE
	instances_page.back_wanted.connect(open.bind("start"))
	instances_page.desk_wanted.connect(open.bind("start"))
	instances_page.options_wanted.connect(open_options.bind("instances"))
	instances_page.opened.connect(open.bind("instances"))
	instances_page.pick_wanted.connect(func(words: String, image: String, done: Callable) -> void:
		launcher_page.pick(words, image, done)
		open("launcher"))

func _build_trash() -> void:
	if trash_page != null:
		return
	trash_page = load(TRASH_PAGE).new()
	trash_page.examples = _examples().get("trash", [])
	if app != null:
		trash_page.attach_sound = app._sounds().attach
	trash_page.visible = false
	root.add_child(trash_page)
	root.move_child(waiting, -1)
	trash_page.use_theme(root.theme, settings.theme())
	trash_page.back_wanted.connect(open.bind("start"))
	trash_page.desk_wanted.connect(open.bind("start"))
	trash_page.options_wanted.connect(open_options.bind("trash"))
	trash_page.worlds_changed.connect(func(path: String) -> void:
		if path == Instances.here:
			_reload_worlds())

# D'où l'on a ouvert le launcher : le bureau, ou la fusée d'une instance (0.1.3.5, #445). Gardé quand l'écran est refait.
static var _from := "start"

# Retour, ou Échap : on choisissait une version pour une instance, on revient aux instances.
func _go_back() -> void:
	if page == "options" and options_of == "repair":
		if not option_pages.repair.back():
			open("start")
	elif page == "options":
		if not (Desk.on() and options_of in TOGETHER and option_pages.start.back()):
			open(options_of)
		elif _back_to_repair and option_pages.start.scroll.visible:
			open_options("repair")
	elif (page == "crash" and crash_page.back()) or (page == "storage" and storage_page.back()) or (page == "players" and (players_page.back() or _locked())):
		pass
	elif page != "launcher":
		open("start")
	elif not launcher_page.stop_pick():
		open("instances" if not launcher_page.picking.is_empty() else _from)

# Une autre instance est choisie, ou elle a changé d'adresse. moved : le jeu préparé en dessous lisait d'autres données ; cet écran est
# refait en entier, avec lui.
func _instance_chosen(moved: bool, then: String) -> void:
	_from = "instances" if then == "launcher" else "start"
	if moved:
		Instances.after = then
		_restart.call_deferred()
		return
	launcher_page.worlds_index = Instances.index_of(Instances.chosen)
	launcher_page.change_place()
	choose(then)

func _restart() -> void:
	_finish_reading()
	var fresh: Node = load(START).instantiate()
	fresh.online = online
	if launcher_page != null and launcher_page.refreshed:
		fresh.known = launcher_page.launcher
	if sounds != null:
		# Le son du clic qui a mené ici finit.
		remove_child(sounds)
		fresh.sounds = sounds
		sounds = null
	var tree := get_tree()
	var parent := get_parent()
	var current := tree.current_scene == self
	parent.remove_child(self)
	parent.add_child(fresh)
	if current:
		tree.current_scene = fresh
	_came_at = Time.get_ticks_msec()
	queue_free()

# Thème et taille du texte de Paramètres → Vidéo ; refaits seulement s'ils ont changé.
func _dress() -> void:
	var key := [settings.theme(), settings.values.text_px, settings.values.element_scale]
	if key == _theme_key:
		return
	_theme_key = key
	var scale: float = settings.values.text_px / UserSettings.BASE_TEXT_PX
	root.theme = LauncherTheme.build(scale, key[0], key[2] / 100.0)
	background.color = LauncherTheme.palette(key[0]).screen
	for id: String in tile_names:
		tile_names[id].add_theme_font_size_override("font_size", UiTheme.scaled(SMALL_TEXT if id in SMALL and (Instances.on() or id != "play") else TILE_TEXT, scale))
		if _only_windows(id):
			tile_names[id].add_theme_color_override("font_color", LauncherTheme.palette(key[0]).dim)
		tile_notes[id].add_theme_font_size_override("font_size", UiTheme.scaled(NOTE_TEXT, scale))
		tile_notes[id].add_theme_color_override("font_color", LauncherTheme.RED[int(key[0] == "light")] if id == "mods" else LauncherTheme.palette(key[0]).dim)
	for title: Label in titles:
		# Déjà grand : au-delà, il passerait sous la page (TOP).
		title.add_theme_font_size_override("font_size", mini(UiTheme.scaled(TITLE_TEXT, scale), TITLE_TEXT))
	if _door:
		# Seul à l'écran.
		waiting.add_theme_font_size_override("font_size", UiTheme.scaled(SMALL_TEXT, scale))
	for made: Control in [launcher_page, trash_page, crash_page, mods_page, storage_page, players_page] + option_pages.values():
		if made != null:
			made.use_theme(root.theme, key[0])
	if finish != null:
		finish.use_theme(root.theme)
	if header != null:
		header.use_theme(root.theme, key[0], UiTheme.scaled(24, scale), LauncherTheme.palette(key[0]).text)
	if preview != null:
		preview.use_theme(root.theme, key[0], UiTheme.scaled(NOTE_TEXT, scale))

# L'instance choisie n'est plus à sa place (déplacée ou supprimée dans l'explorateur) : « Mon jeu » à la place, et c'est dit.
func _lost() -> bool:
	if not Instances.on() or not Instances.gone(Instances.chosen):
		return false
	var why := Instances.last_error
	var lost := Instances.chosen
	var moved := Instances.choose_default()
	if Instances.chosen == lost:
		# Elle est ouverte dans une autre fenêtre, ou Windows la refuse : aucune instance, sinon on tournerait en rond.
		why += "\n" + Instances.last_error
		moved = Instances.choose("")
	Instances.news = why
	_build_launcher()
	_instance_chosen(moved, "instances")
	return true

# « start », « launcher », « instances », « trash », « crash », « storage », « mods » ou « options » (open_options). play : le launcher lance cette version.
func open(next: String, play := "") -> void:
	if next != "players" and _locked() and not (next == "options" and _only_repairs(options_of)):
		next = "players"
	if next != "storage" and not _leaves_storage(open.bind(next, play)):
		return
	if _repaired and next != "options":
		_repaired = false
		# « Réparer » a pu la mettre dans une autre version du jeu (0.1.3.7) : ce programme n'y reste alors pas.
		if Instances.on():
			Instances.choose(Instances.chosen)
		_instance_chosen(true, next)
		return
	if _lost():
		return
	if _door:
		_open_door(next)
		return
	var arriving := not layer.visible or page.is_empty()
	var before := page
	page = next
	wanted = ""
	_show_waiting(false)
	if Desk.on():
		_follow_look()
	_dress()
	if next == "launcher":
		_build_launcher()
	elif next == "instances":
		_build_instances()
	elif next == "trash":
		_build_trash()
	elif next == "crash":
		_build_crash()
	elif next == "mods":
		_build_mods()
	elif next == "storage":
		_build_storage()
	elif next == "players":
		_build_players()
	elif next == "start":
		_show_notes()
	layer.show()
	if arriving:
		if app != null:
			app.go_under_start()
		# Rien ne bouge ici : l'image n'est redessinée que si elle change (moins de batterie).
		OS.low_processor_usage_mode = true
	home.visible = next == "start"
	crash.visible = next == "crash"
	mods.visible = next == "mods"
	storage.visible = next == "storage"
	options.visible = next == "options"
	if players != null:
		players.visible = next == "players"
		players_back.visible = not _locked()
		LauncherTheme.paint_cross(players_cross, LauncherTheme.CROSS_CLOSES if _locked() else LauncherTheme.CROSS)
		players_cross.tooltip_text = "Fermer " + _program() if _locked() else LauncherTheme.TO_DESK
		players_cross.accessibility_name = players_cross.tooltip_text
	if not Instances.on():
		_show_preview(next)
	if launcher_page != null:
		launcher_page.visible = next == "launcher"
		if next != "launcher":
			launcher_page.read_worlds_then(Callable())
			launcher_page.picking = {}
	if instances_page != null:
		instances_page.visible = next == "instances"
		if next == "instances":
			instances_page.open()
	if trash_page != null:
		trash_page.visible = next == "trash"
		if next == "trash":
			trash_page.open()
	if next == "crash":
		crash_page.open()
	elif next == "storage":
		storage_page.open()
	elif next == "players":
		players_page.open()
	var title: String = {"launcher": " — Launcher", "instances": " — Instances", "trash": " — Poubelle", "crash": " — Rapport de plantage", "mods": " — Mods", "storage": " — Stockage", "players": " — Joueurs", "options": " — Réparer" if options_of == "repair" else ""}.get(next, "")
	get_window().title = _program() + title
	if Desk.on():
		_show_header()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if next == "launcher":
		# arriving : on revient des Mondes ou des Paramètres.
		launcher_page.open(arriving, play)
		if _installed:
			launcher_page.show_tab("installed")
	_installed = false
	_focus()
	if not before.is_empty() and before != next:
		_came_at = Time.get_ticks_msec()

# Toutes les croix sont au même endroit : le deuxième clic d'un double-clic tombait sur celle qui ferme OrbMeka Bureau (#499). Elle ne répond pas tout de suite.
const PAUSE_MS := 500
# Gardé quand l'écran est refait (_restart).
static var _came_at := -PAUSE_MS

func _just_came() -> bool:
	return Desk.on() and Time.get_ticks_msec() - _came_at < PAUSE_MS

func _focus() -> void:
	if page == "launcher":
		launcher_page.focus_first()
	elif page == "instances":
		instances_page.focus_first()
	elif page == "trash":
		trash_page.focus_first()
	elif page == "crash":
		# Aucun rapport : il ne reste que la flèche.
		crash_back.grab_focus()
		crash_page.focus_first()
	elif page == "mods":
		mods_back.grab_focus()
	elif page == "storage":
		storage_back.grab_focus()
		storage_page.focus_first()
	elif page == "players":
		players_page.focus_first()
	elif page == "options":
		options_back.grab_focus()
	else:
		tiles.play.grab_focus()

func choose(id: String) -> void:
	if _locked() and not _only_repairs(id):
		_after_code = id if id != "players" else "start"
		open("players")
		return
	var again := _again
	_again = []
	if id == "play":
		_play_after = false
		if again.size() == 2 and again[0] == Instances.chosen:
			open("launcher", again[1])
		elif Desk.on():
			# La version du jeu de l'instance choisie, toujours dans son propre programme.
			open("launcher", Instances.version_of(Instances.chosen))
		else:
			_from_door("home")
	elif id in ["worlds", "settings"]:
		ask(id)
	elif id == Instances.OWN:
		open("launcher")
		launcher_page.ask_own_version()
	elif id == Instances.UPGRADE:
		open("launcher")
		launcher_page.upgrade_mine("play" if _play_after else "start")
	elif id == Instances.OLD_WORLDS:
		open("launcher")
		launcher_page.ask_old_worlds(func() -> void:
			choose("play" if _play_after else "start"))
	elif id == "repair":
		open_options(id)
	else:
		open(id)

# Mes mondes, « Reprendre mes anciens mondes » (0.1.3.6, #448) ; on y revient ensuite.
func take_old_worlds() -> void:
	_to = "worlds"
	open("launcher")
	launcher_page.ask_old_worlds(ask.bind("worlds"))

# L'instance choisie est passée à la version de ce programme dans une autre fenêtre, ou n'y est plus ouverte, et lui n'y est pas encore : il y entre d'abord.
func _come_in(what: String) -> bool:
	if not Instances.on() or Instances.here == Instances.chosen or not Instances.opens_here():
		return false
	var moved := Instances.choose(Instances.chosen)
	if not Instances.last_error.is_empty():
		_no_game(Instances.last_error)
	else:
		_build_launcher()
		_instance_chosen(moved, "play" if what == "home" else what)
	return true

# Ce programme n'ouvre jamais les mondes du dossier OrbMeka, gardés pour les anciennes versions du jeu (0.1.3.6, #448) : le jeu ne se prépare que dans une
# instance, sinon il lirait, et rangerait, leurs listes.
func _game_here() -> bool:
	return Instances.opens_here(Instances.here)

# Quelque chose du jeu : tout de suite s'il est prêt, sinon dès qu'il l'est.
# worlds_read : les mondes viennent d'être relus.
func ask(what: String, worlds_read := false) -> void:
	# OrbMeka Bureau n'ouvre jamais le jeu dans ce programme-ci.
	if Desk.on() or _lost() or _come_in(what):
		return
	if not _game_here() and Instances.unsure(Instances.chosen) and not _tried.has("unsure"):
		_tried.unsure = true
		# Sa fiche est abîmée : ses mondes sont copiés avant d'y jouer, quelle que soit la version du jeu.
		_play_after = what == "home"
		choose(Instances.UPGRADE if Instances.chosen == Instances.default_instance() else Instances.OWN)
		return
	if not _game_here():
		_no_game("Choisis une instance dans OrbMeka Bureau pour jouer." if Instances.chosen.is_empty()
			else "« %s » est dans la version du jeu %s : OrbMeka Bureau l'ouvre avec elle." % [Instances.name_of(Instances.chosen), Instances.version_of(Instances.chosen)])
		return
	# 0.1.3.2 (#440) : une autre version joue encore, ou vient de jouer : le launcher relit les mondes d'abord. La note de cette partie-ci n'en est pas une.
	if what in ["home", "worlds"] and not worlds_read and (launcher_page != null or not LauncherPage._to_read(LauncherPage.Launcher.notes_folder()).is_empty()):
		_build_launcher()
		if launcher_page.worlds_taken():
			if _tried.has("read"):
				_no_game("Une autre version du jeu est encore ouverte avec ces mondes : ferme-la, puis réessaie.")
				return
			if _door:
				_tried.read = true
			launcher_page.read_worlds_then(ask.bind(what, true))
			open("launcher")
			return
	# 0.1.3.4 (#441) : les mondes de cette instance d'abord dans leurs dossiers, sans figer l'écran.
	if _to_arrange():
		_build_launcher()
		launcher_page.arrange_here(func() -> void:
			_arranged = true
			ask(what, true))
		open("launcher")
		return
	wanted = what
	if app != null:
		_leave()
		return
	_show_waiting(true)
	_ask_game()

# Des mondes à ranger avant que le jeu ne se prépare (il le ferait lui-même, l'écran figé) ? Une fois rangés, plus regardé.
var _arranged := false

func _to_arrange() -> bool:
	if app == null and not _arranged and Instances.on():
		_arranged = Instances.worlds_settled(Instances.here, LauncherPage.Launcher.current_version())
		return not _arranged
	return false

# Le jeu demandé n'est pas encore prêt : dit sur le panneau Jouer, ou en bas du launcher.
func _show_waiting(on: bool) -> void:
	if _door:
		waiting.visible = on
		return
	waiting.visible = on and page != "start"
	tile_names.play.text = waiting.text if on and page == "start" else APPS.play.name

func _leave() -> void:
	var what := wanted
	wanted = ""
	_show_waiting(false)
	# On va jouer : le zip d'avant ne vaut plus pour la prochaine version du jeu risquée (0.1.3.8, #482).
	LauncherPage.zipped = {}
	if what == "home" or Instances.going.has("id"):
		var library: RefCounted = launcher_page.library if launcher_page != null else LauncherPage.Library.new()
		library.note_played(LauncherPage.Launcher.current_version())
		Instances.note_played(LauncherPage.Launcher.current_version())
	layer.hide()
	_to = "home"
	_tried = {}
	OS.low_processor_usage_mode = false
	get_viewport().disable_3d = false
	get_window().title = str(ProjectSettings.get_setting("application/config/name", "OrbMeka"))
	app.leave_start(what)

func _ask_game() -> void:
	if not _asked:
		_asked = true
		ResourceLoader.load_threaded_request(GAME)

const LOOK_MS := 1500
var _look_again := 0

func quiet() -> bool:
	return Time.get_ticks_msec() - _last_action >= QUIET_MS

func _input(event: InputEvent) -> void:
	if not layer.visible or update_page != null:
		return
	if event is InputEventMouseButton or event is InputEventKey:
		_last_action = Time.get_ticks_msec()
	if _door:
		return
	if event.is_action_pressed("ui_cancel") and not event.is_echo() and page != "start":
		get_viewport().set_input_as_handled()
		_go_back()

func _process(_delta: float) -> void:
	if not layer.visible and _door and app != null and not is_instance_valid(app.active_world):
		# À l'accueil du jeu : la Poubelle, même si OrbMeka Bureau ne s'ouvre jamais.
		_tidy_trash()
	# En train de se fermer : ne plus rien commencer.
	if not layer.visible or update_page != null or (finish != null and finish.on):
		return
	if _door and _door_waits():
		return
	if app != null:
		get_viewport().disable_3d = true
		if quiet() and not _repairing():
			_tidy_trash()
		return
	if Desk.on():
		_desk_step()
	if _repairing():
		return
	_frames += 1
	# Les premières images d'abord ; puis le launcher ; puis le jeu, lu sur un autre fil.
	if _frames <= 2 or not (quiet() or not wanted.is_empty()):
		return
	if launcher_page == null and wanted.is_empty():
		_build_launcher()
		launcher_page.bring_quietly()
		return
	# 0.1.3.2 (#440) : une autre version a joué, launcher fermé entre-temps : ses mondes d'abord. Encore ouverte : on regarde de temps en temps.
	if wanted.is_empty():
		_tidy_trash()
		if Time.get_ticks_msec() < _look_again:
			return
		if launcher_page.worlds_taken():
			_look_again = Time.get_ticks_msec() + LOOK_MS
			launcher_page.read_worlds_quietly()
			return
		# Un rangement en cours, ou raté : le jeu ne se prépare pas par-dessus.
		if launcher_page.moving or launcher_page.not_arranged:
			return
		if Desk.on():
			# Rien d'autre à préparer ici.
			_look_again = Time.get_ticks_msec() + LOOK_MS
			return
		if _to_arrange():
			launcher_page.arrange_here()
			return
		if not _game_here():
			# Une autre version du jeu est choisie : rien à préparer ici, donc regardé de temps en temps, pas à chaque image.
			_look_again = Time.get_ticks_msec() + LOOK_MS
			return
	_ask_game()
	if ResourceLoader.load_threaded_get_status(GAME) in [ResourceLoader.THREAD_LOAD_LOADED, ResourceLoader.THREAD_LOAD_FAILED]:
		_start_game(ResourceLoader.load_threaded_get(GAME))

# Le jeu est lu : ses menus sont construits ici, cachés, une seule fois.
func _start_game(scene: PackedScene) -> void:
	if scene == null:
		waiting.text = "Le jeu ne s'ouvre pas : fichier abîmé ?"
		_show_waiting(true)
		set_process(false)
		return
	var focus := get_viewport().gui_get_focus_owner()
	var made: Control = scene.instantiate()
	made.settings = settings
	if catalog != null:
		made.catalog = catalog
	made.start_screen = self
	made.under_start = true
	# Dès que le jeu est là, c'est lui qui répond à la croix de Windows (leaving.gd).
	_give_close()
	add_child(made)
	app = made
	app.go_under_start()
	for made_before: Control in [launcher_page, trash_page, crash_page, storage_page]:
		if made_before != null:
			made_before.attach_sound = app._sounds().attach
	get_window().title = "OrbMeka — Launcher" if page == "launcher" and not _door else "OrbMeka"
	if not wanted.is_empty():
		ask(wanted, true)
	elif is_instance_valid(focus) and focus.is_visible_in_tree():
		focus.grab_focus()

# Au calme, une fois par ouverture d'OrbMeka, sur un autre fil : la Poubelle finit ce qui a été coupé, annonce ce qui va s'effacer, et efface ce qui était
# annoncé depuis un jour (trash_bin.gd : tidy).
static var _tidied := false
var _tidying: Thread

func _tidy_trash() -> void:
	if _tidied or not Instances.on():
		return
	if _tidying == null:
		_tidying = Thread.new()
		_tidying.start(load(TRASH).tidy)
	elif not _tidying.is_alive():
		_tidying.wait_to_finish()
		_tidying = null
		_tidied = true
		if page == "start":
			_show_notes()

# Cet écran s'en va (une partie, une autre instance, ou OrbMeka se ferme) : un long effacement s'arrête, il reprendra au prochain calme.
func _exit_tree() -> void:
	if _tidying != null:
		var bin: GDScript = load(TRASH)
		bin.stopping = true
		_tidying.wait_to_finish()
		bin.stopping = false
		_tidying = null
	_give_close()
	if _going:
		get_window().gui_disable_input = false
		# Tout est fini, les pages aussi (elles s'en vont avant) : un autre bureau peut s'ouvrir.
		if _settling != null:
			_settling.wait_to_finish()
			_settling = null
		if finish != null:
			finish.release()
		Instances.leave_desk()

func _program() -> String:
	return "OrbMeka Bureau" if Desk.on() else "OrbMeka"

# --- Fermer (0.1.3.9, demande de l'utilisateur) : ce qui est important finit d'abord, en arrière-plan (finish_first.gd). La croix d'ici et celle de Windows ---

# Celle de Windows ferme sinon tout de suite. Rendue au jeu dès qu'il est là : lui aussi a de quoi finir.
var _closes := false
var _accepted := true

func _take_close() -> void:
	if not _closes and Instances.on():
		_closes = true
		_accepted = get_tree().auto_accept_quit
		get_tree().auto_accept_quit = false

func _give_close() -> void:
	if _closes:
		_closes = false
		get_tree().auto_accept_quit = _accepted

func quit() -> void:
	if not _leaves_storage(quit):
		return
	if not Instances.on():
		_finish_reading()
		get_tree().quit()
		return
	if app != null:
		app.quit_game()
		return
	if Desk.on() and update_page == null:
		# Fermé sitôt ouvert : il se range quand même (desk_versions.gd : settle), sinon une version choisie serait oubliée.
		_settle()
	if finish == null:
		finish = load(FINISH).new()
		finish.program = _program()
		finish.folder = Instances._desk_place() if Desk.on() else ""
		finish.busy = _busy_with
		finish.wrong = _went_wrong
		finish.asks = _question
		finish.pulse = _pulse
		finish.closing = _closing
		finish.end = _end
		finish.came_back.connect(func() -> void:
			if page != "launcher":
				open("launcher"))
		add_child(finish)
		finish.use_theme(root.theme)
	if finish.leave():
		_end()

# Ce qui doit finir avant de fermer : un verbe et sa suite ; "" : rien. Un téléchargement ou un regard dans les dossiers s'arrête, lui, sans rien abîmer.
func _busy_with() -> String:
	for part: Control in [update_page, launcher_page, trash_page, crash_page, storage_page]:
		if part != null and not part.busy_with().is_empty():
			return part.busy_with()
	if _repairing() and not option_pages.repair.state in [option_pages.repair.LOOKING, option_pages.repair.EXAMINING]:
		return "réparer tes dossiers"
	if Desk.on() and option_pages.has("start") and not option_pages.start.busy_with().is_empty():
		return option_pages.start.busy_with()
	return "ranger OrbMeka Bureau à sa place" if _settling != null and _settling.is_alive() else ""

func _went_wrong() -> String:
	for part: Control in [update_page, launcher_page, trash_page, storage_page]:
		if part != null and not part.wrong.is_empty():
			return part.wrong
	var repair: Control = option_pages.get("repair")
	if repair != null and repair.state == repair.DONE and repair.shown.any(func(each: Dictionary) -> bool: return each.get("done", true) == false):
		return "« Réparer » n'a pas pu tout remettre en ordre. Rien n'est perdu : regarde ce qu'il en dit."
	return ""

# Une question sur ses mondes, ou de quoi réessayer : jamais ratée parce que la fenêtre était réduite.
func _question() -> String:
	return launcher_page.worlds.title.text if launcher_page != null and launcher_page.worlds.visible else ""

func _pulse() -> Variant:
	var seen := []
	if launcher_page != null:
		seen = [launcher_page.status.text, launcher_page.worlds.message.text]
	if _repairing():
		seen.append_array([option_pages.repair.bar.value, option_pages.repair.doing.text])
	return seen

func _closing(on: bool) -> void:
	for part: Control in [update_page, launcher_page]:
		if part != null:
			part.closing = on

func _end() -> void:
	_going = true
	if Desk.on() and launcher_page != null and launcher_page.child != -1:
		_guard(launcher_page.child)
	_finish_reading()
	if sounds != null and sounds.sounding():
		# La croix se fait entendre, puis il se ferme.
		get_window().gui_disable_input = true
		await sounds.finish()
	close_program.call()

# --- OrbMeka Bureau (0.1.3.9, #237) ---

# Se ranger, une fois l'écran vraiment affiché (desk_versions.gd : settle), sur un autre fil. Statique : cet écran peut être refait entre-temps.
static var _settling: Thread
static var _settled := false
# Les essais mettent le leur.
static var settle := func() -> String: return load(VERSIONS).settle()

func _settle() -> void:
	if _settled:
		return
	if _settling == null:
		_settling = Thread.new()
		_settling.start(settle)
	elif not _settling.is_alive():
		var why: String = _settling.wait_to_finish()
		_settling = null
		_settled = true
		if not why.is_empty():
			# Tout marche quand même, de là où il est : dit sur la page « Versions d'OrbMeka Bureau ».
			push_warning(why)
			load(VERSIONS).news = why

func _desk_step() -> void:
	if launcher_page != null and launcher_page.child > 0:
		_game = launcher_page.child
	if _frames > 2:
		_settle()
		_look_for_crash()
	_forget_light()
	# Revenu réduit après une partie : seulement s'il y a une question, ou des mondes pas rangés.
	if _stays_small and not launcher_page.busy():
		if not _question().is_empty() or not launcher_page.wrong.is_empty():
			_stays_small = false
			if page != "launcher":
				open("launcher")
			_show_window()
		elif get_window().mode != Window.MODE_MINIMIZED:
			_stays_small = false

# Ce que le changement de version d'OrbMeka Bureau a donné, une fois.
func _show_news() -> void:
	var versions: GDScript = load(VERSIONS)
	if not versions.news.is_empty():
		_build_phrase()
		phrase.ask("OrbMeka Bureau", versions.news, [], "D'accord")
		versions.news = ""

func _build_phrase() -> void:
	if phrase == null:
		phrase = load(QUESTIONS).new()
		root.add_child(phrase)
		phrase.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.move_child(phrase, -1)

# La taille du texte et des zones est celle de l'instance choisie, comme avant ; seulement lue. Sombre ou clair : le choix du bureau (0.1.3.11, #485), ou Windows ;
# comme DeskOptions.look, sans charger cette page avant la première image.
func _follow_look() -> void:
	_read_look()
	var own := Instances.own_settings("start").path_join(load(VERSIONS).SETTINGS)
	settings.values.theme_mode = load(LOOK).resolve(load(LOOK).of_desk(Instances.Folders.read(own) if Instances.on() else {}))
	load(LOOK).watch(_look_changed)

# Un autre choix, ou Windows passe de sombre à clair : l'écran suit tout de suite, là où l'on est.
func _look_changed() -> void:
	if Desk.on() and update_page == null and not page.is_empty():
		_follow_look()
		_dress()

func _read_look() -> void:
	var folder := UserSettings.People.folder_now(Instances.data_of(Instances.chosen).path_join(UserSettings.FOLDER))
	for name: String in [UserSettings.SettingsFiles.PLACES["video.json"], "video.json"]:
		if FileAccess.file_exists(folder.path_join(name)):
			settings._read(folder.path_join(name))
			return

const LEFT := {"launcher": "gear_button", "instances": "gear_button", "trash": "gear_button"}

func _show_header() -> void:
	if header == null:
		header = load(HEADER).new()
		home.add_child(header)
		_theme_key = []
		_dress()
	var id := options_of if page == "options" else page
	var parent: Control = {"start": home, "crash": crash, "options": options, "launcher": launcher_page, "instances": instances_page, "trash": trash_page, "mods": mods, "storage": storage, "players": players}[page]
	if header.get_parent() != parent:
		header.reparent(parent, false)
	# Sous les questions de la page, qui assombrissent tout.
	parent.move_child(header, 1)
	header.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var named := page != "options" or id == "repair"
	header.line.visible = named
	options_top.visible = page == "options" and not named
	if not named:
		return
	var right: Control = {"start": quit_button, "launcher": launcher_page.tools.folder if launcher_page != null else null, "instances": instances_page.folder_button if instances_page != null else null,
		"trash": trash_page.desk_button if trash_page != null else null}.get(page)
	var left: Control = parent.gear_button if LEFT.has(page) else {"options": options_back, "mods": mods_back, "storage": storage_back, "players": players_back, "start": player_button}.get(page) if page in ["options", "mods", "storage", "players", "start"] else gears[page]
	header.show_for(id, left, right)
	if page in ["instances", "trash"]:
		# Le même nom est maintenant au milieu, avec sa version.
		parent.gear_button.get_parent().get_child(parent.gear_button.get_index() - 1).hide()

# Pourquoi ce bureau ne peut pas laisser sa place à une autre version maintenant ; "" : il peut.
func _why_stay() -> String:
	if launcher_page != null and launcher_page.child != -1:
		return "Le jeu est ouvert : ferme-le d'abord."
	var words := _busy_with()
	return "" if words.is_empty() else "Un instant : OrbMeka Bureau finit %s." % load(FINISH).of(words)

# Le jeu a pris sa place : le bureau se ferme, si le joueur l'a voulu, et son gardien attend la fin de la partie. Sinon il reste, réduit.
func _played(pid: int) -> void:
	if not load(DESK_OPTIONS).read(load(DESK_OPTIONS).CLOSES, true):
		return
	# Fermé par le jeu, pas par le joueur : son gardien garde le code donné pour celui qu'il rouvrira (#503).
	if not Instances.Players.entered.is_empty():
		OS.set_environment(Desk.ENTERED, Instances.Players.entered)
	var kept := _guard(pid)
	OS.unset_environment(Desk.ENTERED)
	if kept:
		quit()

var _guarded := -1

func _guard(pid: int) -> bool:
	if _guarded != pid and load(GUARD).start(pid) > 0:
		_guarded = pid
	return _guarded == pid

# Partie finie, ce bureau est resté ouvert : la fenêtre revient, ou reste réduite, sauf s'il y a une question (choix du joueur).
var _stays_small := false

func _game_over() -> void:
	_guarded = -1
	_crash_due = true
	_ended = _game
	if load(DESK_OPTIONS).read(load(DESK_OPTIONS).RETURNS, true):
		_show_window()
	else:
		_stays_small = true
	if Desk.on() and load(DESK_OPTIONS).read(load(DESK_OPTIONS).ASKS, false):
		Instances.Players.entered = ""
		if _locked():
			# Ce que dit le launcher attend derrière.
			_after_code = "launcher"
			open("players")

func _show_window() -> void:
	if get_window().mode == Window.MODE_MINIMIZED:
		get_window().mode = launcher_page.window_mode
	get_window().grab_focus()
	get_window().request_attention()

# --- Ce que demandent « Stockage » et « Rapport de plantage » (0.1.3.10, #458, #313) ---

# instance : son adresse ; "" : les anciennes versions du jeu. Pour « launcher », on y entre, et ses versions installées sont montrées (0.1.3.11, #492 : avant, « Jouer »).
func _go_to(next: String, instance: String) -> void:
	if not _leaves_storage(_go_to.bind(next, instance)):
		return
	_installed = next == "launcher"
	if next == "launcher" and instance != Instances.chosen:
		_enter(instance, next, _go_to.bind(next, instance))
		return
	open(next)

# Gardé si cet écran est refait en changeant d'instance ; une seule fois (open).
static var _installed := false

# Un plantage pas encore montré : cherché à l'ouverture du bureau et au retour d'une partie, une fois les mondes relus et leurs questions répondues.
var _crash_due := false
# Le jeu lancé d'ici, et celui qui vient de finir (0 : aucun).
var _game := 0
var _ended := 0

func _look_for_crash() -> void:
	if not _crash_due or not page in ["start", "launcher", "instances"] or not _calm() or (phrase != null and phrase.visible):
		return
	_crash_due = false
	# Un jeu qui vient de finir : Windows le tient peut-être encore un instant.
	var report: Dictionary = load(CRASHES).waiting(_ended)
	_ended = 0
	if report.is_empty():
		return
	_stays_small = false
	open("crash")
	crash_page.show_crash(report)
	crash_page.focus_first()
	if get_window().mode == Window.MODE_MINIMIZED:
		_show_window()

# Le launcher ne fait rien et n'attend aucune réponse.
func _calm() -> bool:
	return launcher_page == null or not (launcher_page.busy() or launcher_page.worlds.visible or launcher_page._next.is_valid() or launcher_page._then.is_valid() or launcher_page._opening.is_valid()
		or not launcher_page.picking.is_empty())

# Comme « Jouer », avec les mêmes copies et les mêmes questions. light : en réglages légers, pour cette fois.
static var _light := false

func _relaunch(version: String, instance: String, light: bool) -> void:
	_light = light
	load(CRASHES).light_once = light
	if instance != Instances.chosen:
		_again = [instance, version]
		_enter(instance, "play", _relaunch.bind(version, instance, light))
	else:
		open("launcher", version)

# [instance, version du jeu] : ce que « Relancer » demande, même si cet écran est refait en changeant d'instance (choose).
static var _again := []

# --- Les raccourcis de mondes (OrbMeka Bureau 0.3, #451) : ce programme passe dans l'instance du vrai monde, puis revient d'où il vient (Instances.going) ---

var _passing := false

# Le jeu d'ici est effacé d'abord, en entier : « user:// » mène ensuite ailleurs, et rien de lui ne doit plus pouvoir s'y écrire. Refusé au dernier moment : le jeu
# s'ouvre là où il était, et dit pourquoi.
func pass_to(path: String) -> void:
	if _passing:
		return
	_passing = true
	await _drop_game(_passing_words())
	var back: bool = path == Instances.going.back
	var file: String = Instances.going.file
	if Instances.visit(path):
		if back:
			Instances.going = {"file": file, "words": str(Instances.going.get("words", ""))}
	elif back:
		# Ouverte ailleurs ou partie entre-temps : il reste là où est le vrai monde, et rien n'est perdu.
		Instances.going = {"words": "%s\nTu es dans « %s »." % [Instances.last_error, Instances.name_of(Instances.here)]}
	else:
		Instances.going = {"file": file, "words": Instances.last_error}
	_restart()

# Le jeu préparé ici s'en va, en entier ; words : à l'écran pendant ce temps.
func _drop_game(words: String) -> void:
	set_process(false)
	page = "door"
	wanted = ""
	if launcher_page != null:
		launcher_page.hide()
	home.hide()
	_dress()
	waiting.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	waiting.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	waiting.text = words
	waiting.show()
	layer.show()
	var left := app
	app = null
	if left != null:
		get_viewport().disable_3d = true
		left.queue_free()
	# Une image de plus : le texte est à l'écran.
	await get_tree().process_frame
	while is_instance_valid(left):
		await get_tree().process_frame

# --- « Mes réglages » (0.1.4.1, #460) : quelqu'un d'autre joue. Déjà choisi (app_launcher.gd) ; le jeu est refait en entier avec ses réglages, sans fermer le programme.
# Celui d'avant est effacé d'abord : plus rien de lui ne doit s'écrire, surtout chez la personne à supprimer (gone ; "" : aucune) ---

func change_person(name_now: String, gone := "") -> void:
	if _passing:
		return
	_passing = true
	# Ce qui reste d'une partie à l'autre, et n'est qu'à lui : son pinceau copié, et la couleur de sa main.
	load("res://scripts/player/brush.gd").copied = {}
	await _drop_game("Les réglages de « %s »…" % name_now)
	MenuImages.skin = "light"
	var window: Node = load("res://scripts/menus/full_screen.gd").current
	if window != null:
		window.leave_person()
	if not gone.is_empty() and not UserSettings.People.remove("user://".path_join(UserSettings.FOLDER), gone):
		Instances.news = UserSettings.People.last_error
	# De retour à l'accueil du jeu, d'où l'on vient (sur le Web, sans repasser par le bureau).
	Instances.after = "play"
	_restart()

func _passing_words() -> String:
	return "Ouverture de « %s »…" % Instances.going.name if Instances.going.has("id") else "Retour à « Mes mondes »…"

# D'une autre page, entrer dans une instance. Le launcher finit quelque chose : then, après. Elle ne s'ouvre pas : le Launcher dit pourquoi.
func _enter(instance: String, next: String, then: Callable) -> void:
	_build_launcher()
	if launcher_page.busy():
		_again = []
		open("launcher")
		launcher_page._next = then
		return
	launcher_page.choose_instance(instance, next)
	if not Instances.last_error.is_empty():
		_again = []
		var why := Instances.last_error
		open("launcher")
		launcher_page.worlds.ask("Cette instance ne s'ouvre pas pour l'instant", why, [], "Fermer")

# Pas lancé finalement (une question refermée, un téléchargement arrêté) : la prochaine partie est normale.
func _forget_light() -> void:
	if _light and (page != "launcher" or _calm()):
		_light = false
		load(CRASHES).light_once = false

# --- La porte du jeu (0.1.3.9, #237) : le fond, « Ouverture du jeu… », et une question s'il y en a une ---

# Où aller ensuite : l'accueil, ou les Mondes (take_old_worlds).
var _to := "home"
# Déjà essayé, ou demandé, depuis le dernier clic : la même question ne revient pas sans fin.
var _tried := {}

func _start_door() -> void:
	home.hide()
	waiting.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	waiting.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if not alone:
		layer.hide()
		return
	page = "door"
	_dress()
	OS.low_processor_usage_mode = true
	get_window().title = _program()
	var next := Instances.after
	Instances.after = ""
	if not Instances.going.is_empty():
		_to = "worlds"
		waiting.text = _passing_words()
		_from_door(_to)
		return
	choose(next if next in [Instances.OWN, Instances.UPGRADE, Instances.OLD_WORLDS] else "play")

# « launcher » : la page qui pose les questions. Tout le reste (les panneaux, Instances…) : le jeu.
func _open_door(next: String) -> void:
	if next != "launcher":
		_from_door(_to)
		return
	var arriving := not layer.visible or page == "door"
	page = next
	wanted = ""
	_dress()
	_build_launcher()
	layer.show()
	if app != null and arriving:
		app.go_under_start()
	OS.low_processor_usage_mode = true
	get_window().title = _program()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	launcher_page.show()
	launcher_page.open(arriving)

func _from_door(what: String) -> void:
	if _door:
		_show_waiting(true)
	ask(what)

# Vrai : une question est à l'écran, ou un travail d'avant le jeu n'est pas fini. Sinon, plus rien ne le retient : il s'ouvre.
func _door_waits() -> bool:
	if phrase != null and phrase.visible:
		waiting.hide()
		return true
	if page != "launcher":
		return false
	var asks: bool = launcher_page.worlds.visible
	var works: bool = launcher_page.busy() or launcher_page.moving or launcher_page._next.is_valid() or launcher_page._opening.is_valid()
	waiting.visible = not asks
	var words := _busy_with()
	waiting.text = "Un instant : OrbMeka finit %s…" % load(FINISH).of(words) if not words.is_empty() else OPENING
	if asks or works:
		return true
	# « Annuler », après un rangement raté : le jeu réessaiera lui-même.
	_arranged = _arranged or launcher_page.not_arranged
	page = "door"
	launcher_page.hide()
	_from_door(_to)
	return page == "launcher" or _passing or (phrase != null and phrase.visible)

func _try_again() -> void:
	phrase.close()
	_tried = {}
	if Instances.chosen.is_empty() and not Instances.alone:
		if Instances.choose_default():
			_instance_chosen(true, "play")
			return
		if Instances.chosen.is_empty():
			_no_game(Instances.last_error)
			return
	_from_door(_to)

# Les essais mettent la leur.
var open_address := func(address: String) -> Error: return OS.shell_open(address)

# Le jeu ne s'ouvre pas ici, maintenant : pourquoi, et de quoi en sortir.
func _no_game(why: String) -> void:
	# Ce qui s'est passé en ouvrant explique mieux ; dit ici, le jeu ne le redira pas une fois ouvert.
	if not Instances.news.is_empty():
		why = Instances.news
		Instances.news = ""
	if launcher_page != null and not launcher_page.wrong.is_empty():
		why = launcher_page.wrong
	wanted = ""
	if Instances.going.has("back"):
		Instances.going.erase("id")
		Instances.going.words = why
		pass_to(Instances.going.back)
		return
	var again := ["launcher_jouer", "Réessayer", "", _try_again]
	var version := LauncherPage.Launcher.current_version()
	if not Instances.chosen.is_empty() and not Instances.too_new(Instances.chosen) and Instances.version_of(Instances.chosen) != version:
		again = ["launcher_jouer", "Passer à la version du jeu %s" % version, "Ses mondes sont copiés avant", func() -> void:
			phrase.close()
			_tried = {}
			open("launcher")
			launcher_page._when_free(launcher_page.change_version.bind(Instances.chosen, version, "start"))]
	var choices := [again]
	var door: GDScript = load(GAME_DOOR)
	if not door.desk().is_empty():
		choices.append(["launcher_depart_instances", "OrbMeka Bureau", "Instances, launcher, Réparer", func() -> void:
			if door.open_desk():
				quit()
			else:
				_no_game(door.last_error)])
	else:
		# Des dossiers rangés par une version plus récente, une instance d'une autre version du jeu : lui seul peut aider, et il n'est pas sur ce PC.
		choices.append(["launcher_telecharger", "Télécharger OrbMeka Bureau", "Ouvre la page officielle", func() -> void:
			if open_address.call(LauncherPage.Launcher.DOWNLOADS) != OK:
				_no_game("La page ne s'ouvre pas. Elle est là : " + LauncherPage.Launcher.DOWNLOADS)])
	choices.append(["launcher_plus_tard", "Fermer", "", quit])
	_build_phrase()
	phrase.ask_big("Le jeu ne s'ouvre pas pour l'instant", why, choices)
	waiting.hide()

# Fermer pendant que le jeu se lit sur un autre fil : on attend la fin (le moteur se fermait sinon avec une erreur).
func _finish_reading() -> void:
	if _asked and app == null and ResourceLoader.load_threaded_get_status(GAME) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		ResourceLoader.load_threaded_get(GAME)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if _closes:
			quit()
		else:
			_finish_reading()
