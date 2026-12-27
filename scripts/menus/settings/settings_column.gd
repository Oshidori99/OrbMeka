extends "res://scripts/menus/app_base.gd"
# Paramètres : la page et sa colonne de gauche (0.1.2.1, #424, demande de l'utilisateur).
# Colonne normale : les dossiers (SETTINGS_SECTIONS). Un clic sur un dossier qui a des sous-menus : la colonne montre
# « ← Retour », le nom du dossier, puis ses sous-menus ; le premier s'ouvre tout de suite. Retour (ou Échap) ramène la colonne normale.
# « ← Retour » et le nom du dossier sont à part, toujours visibles en haut (demande de l'utilisateur) : les sous-menus et le contenu
# défilent, chacun de leur côté (_fit_settings) ; le titre et le bouton du bas ne bougent pas non plus.
# La flèche « › » à droite d'un dossier : « Tout voir » (0.1.3.10), tous ses sous-menus sur une page, la colonne reste normale.
# Un dossier de plus : une ligne dans SETTINGS_SECTIONS et son fichier dans scripts/menus/settings/, avec _build_<dossier>_section(parent).
# Un sous-menu de plus : _settings_page() dans le fichier du dossier.

# Menu latéral de Paramètres : sections dans l'ordre des boutons ; la première s'ouvre par défaut.
# 0.0.7 : Monde (réglages du monde en cours, dont le mode de jeu) tout en haut, seulement en partie.
# 0.1.2.3 (#199, demande de l'utilisateur) : Commandes, seulement en partie aussi : pas un dossier, il ouvre le panneau de
# commandes (celui d'Alt + C) à la place des Paramètres.
const SETTINGS_SECTIONS := {"world": "Monde", "general": "Paramètres généraux", "video": "Vidéo", "sound": "Son", "controls": "Contrôles", "commands": "Commandes", "character": "Personnage", "attributes": "Attributs", "help": "Aide et info"}
const SECTION_IMAGES := {"world": "reglage_monde", "general": "reglage_generaux", "video": "reglage_video", "sound": "reglage_son", "controls": "reglage_controles", "commands": "reglage_vitesses",
	"character": "reglage_personnage", "attributes": "reglage_attributs", "help": "reglage_aide"}
const NAV_IMAGE := 28.0
const BACK_TEXT := "← Retour"
const CLOSE_TEXT := "Fermer les Paramètres"
# « Tout voir » (0.1.3.10, #446) : à droite de ces dossiers, une flèche montre tous leurs sous-menus sur une seule page. Même signe et même
# nom au survol que dans le panneau de commandes (command_panel.gd). Pas Contrôles : ses sous-menus se partagent déjà une seule liste.
const ALL_SECTIONS := ["general", "video", "sound", "attributes"]
const ALL_ARROW := "›"
const ALL_TIP := "Tous les réglages de « %s »"

# Sous-menus : dossier → {nom → {"box": son contenu, "tab": son bouton, "opened": appelé quand il s'ouvre}}.
var settings_pages: Dictionary = {}
var settings_page := ""
# Dossier dont la colonne montre les sous-menus (« » : colonne normale).
var settings_entered := ""
var settings_main: VBoxContainer
var settings_columns: Dictionary = {}
var settings_column_title: RichTextLabel
var settings_column_back: Button
var settings_body: HBoxContainer
var settings_nav_scroll: ScrollContainer
var settings_scroll: ScrollContainer
var _nav_images: Array[Button] = []
var settings_all := false
var settings_arrows: Dictionary = {}
# Dossier → ce qui ne se voit que dans « Tout voir » : traits, images et titres des sous-menus.
var _all_marks: Dictionary = {}

# Définies plus loin ; ici pour que la navigation et les dossiers puissent les appeler.
func open_help_topic(_topic: String) -> void:
	pass

func _add_setting_category(_parent: Node, _category: String, _data: Dictionary) -> void:
	pass

func _restore_fields() -> void:
	pass

func open_commands() -> void:
	pass

func _build_settings_page(stack: Node) -> void:
	var page_box := _page(stack, "Paramètres")
	_sep(page_box, 10)
	pages.settings = _page_root(page_box)
	settings_body = HBoxContainer.new()
	_sep(settings_body, 16)
	page_box.add_child(settings_body)
	settings_nav = VBoxContainer.new()
	_sep(settings_nav, 6)
	settings_body.add_child(settings_nav)
	settings_column_back = _button(BACK_TEXT, settings_nav, leave_settings_section)
	settings_column_back.visible = false
	settings_column_title = _text_label()
	settings_column_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	settings_column_title.theme_type_variation = "OrbSection"
	settings_column_title.visible = false
	settings_nav.add_child(settings_column_title)
	settings_nav_scroll = _settings_scroll(settings_nav)
	settings_scroll = _settings_scroll(settings_body)
	# La place de sa barre est toujours gardée : une page longue ne décale rien.
	settings_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	var content: Node = settings_scroll.get_child(0)
	settings_main = VBoxContainer.new()
	_sep(settings_main, 6)
	settings_nav_scroll.get_child(0).add_child(settings_main)
	var group := ButtonGroup.new()
	for section in SETTINGS_SECTIONS:
		if section == "commands":
			var tab := _nav_button(settings_main, SETTINGS_SECTIONS.commands, SECTION_IMAGES.commands, null, open_commands)
			tab.toggle_mode = false
			settings_tabs[section] = tab
			continue
		var line: Node = settings_main
		if section in ALL_SECTIONS:
			line = HBoxContainer.new()
			line.add_theme_constant_override("separation", 0)
			settings_main.add_child(line)
		settings_tabs[section] = _nav_button(line, SETTINGS_SECTIONS[section], SECTION_IMAGES[section], group, show_settings_section.bind(section))
		# Tout le dossier : ce qui est commun à ses sous-menus, et leurs contenus.
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_sep(box, 10)
		content.add_child(box)
		settings_sections[section] = box
		call("_build_%s_section" % section, box)
		# Un dossier sans sous-menus (Son sur certains navigateurs) montre déjà tout.
		if section in ALL_SECTIONS and settings_pages.has(section):
			_build_arrow(section, line)
	# Message commun : enregistrement automatique à chaque changement (0.0.3.8).
	settings_message = _text_label()
	settings_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page_box.add_child(settings_message)
	settings_back_button = _button(CLOSE_TEXT, page_box, close_settings)

# Une zone qui défile (de haut en bas seulement), avec sa boîte.
func _settings_scroll(parent: Node) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	parent.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	box.minimum_size_changed.connect(_queue_fit)
	return scroll

func _fit_height() -> void:
	if page == "settings" and is_inside_tree():
		_fit_settings()
	super()

# Hauteur de la colonne et du contenu : toute la fenêtre, toujours la même (« ← Retour » ne bouge pas d'un sous-menu à l'autre) ;
# ce qui dépasse défile. L'aide seule, depuis l'accueil, ne prend que sa place.
func _fit_settings() -> void:
	# La largeur du sous-menu le plus large du dossier, pour tous : le panneau ne bouge pas de l'un à l'autre (très grand texte).
	var widest := 0.0
	for entry in settings_pages.get(settings_section, {}).values():
		widest = maxf(widest, entry.box.get_combined_minimum_size().x)
	settings_scroll.get_child(0).custom_minimum_size.x = widest
	settings_scroll.custom_minimum_size.y = 0.0
	var fixed := menu_stack.get_combined_minimum_size().y - settings_body.get_combined_minimum_size().y
	var height := _available_height() - fixed
	if help_alone:
		height = minf(height, settings_scroll.get_child(0).get_combined_minimum_size().y)
	settings_scroll.custom_minimum_size.y = maxf(height, SCROLL_MIN_HEIGHT)
	# De côté : le panneau s'élargit ; il défile seulement s'il dépassait la fenêtre (cartes de Personnage en très grand texte).
	var wanted: float = settings_nav.get_combined_minimum_size().x if settings_nav.visible else 0.0
	wanted += settings_body.get_theme_constant("separation") + settings_scroll.get_child(0).get_combined_minimum_size().x
	for box in [menu_panel.get_theme_stylebox("panel"), menu_root.theme.get_stylebox("panel", "OrbInset")]:
		wanted += box.get_minimum_size().x
	var too_wide: bool = wanted > get_viewport().get_visible_rect().size.x - 2.0 * WINDOW_MARGIN
	settings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if too_wide else ScrollContainer.SCROLL_MODE_DISABLED

func _nav_button(parent: Node, text: String, image: String, group: ButtonGroup, action: Callable) -> Button:
	var tab := _button(text, parent, action)
	tab.theme_type_variation = "OrbTab"
	tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
	tab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tab.toggle_mode = true
	tab.button_group = group
	tab.icon = MenuImages.texture(image)
	tab.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_nav_images.append(tab)
	return tab

func apply_appearance() -> void:
	super()
	_fit_nav_buttons()

# Taille des images, et la même largeur pour tous les boutons : au moins le mot le plus long, jamais coupé en deux.
func _fit_nav_buttons() -> void:
	if _nav_images.is_empty():
		return
	var image := roundi(NAV_IMAGE * _element_scale())
	var first := _nav_images[0]
	var font := first.get_theme_font("font")
	var font_size := first.get_theme_font_size("font_size")
	var word := 0.0
	for tab in _nav_images:
		tab.add_theme_constant_override("icon_max_width", image)
		for part in tab.text.split(" "):
			word = maxf(word, font.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	var arrow_width := 0.0
	for arrow: Button in settings_arrows.values():
		_style_arrow(arrow)
		arrow_width = maxf(arrow_width, arrow.get_combined_minimum_size().x)
	var width := ceilf(word) + image + first.get_theme_constant("h_separation") + first.get_theme_stylebox("normal").get_minimum_size().x + 1.0
	for tab in _nav_images:
		# La place de la flèche est comptée partout : la colonne garde sa largeur en entrant dans un dossier.
		tab.custom_minimum_size.x = width if tab.get_parent() is HBoxContainer else width + arrow_width

func _build_arrow(section: String, line: Node) -> void:
	settings_tabs[section].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var arrow := _button(ALL_ARROW, line, show_all_settings.bind(section))
	arrow.toggle_mode = true
	arrow.tooltip_text = ALL_TIP % SETTINGS_SECTIONS[section]
	arrow.accessibility_name = arrow.tooltip_text
	_font_size(arrow, 24)
	settings_arrows[section] = arrow

# Tout étroite, comme dans le panneau de commandes : la place va au nom du dossier.
func _style_arrow(arrow: Button) -> void:
	arrow.custom_minimum_size.x = roundi(20 * _element_scale())
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box: StyleBoxFlat = UiTheme._tab_box(UiTheme.palette(settings.values.theme_mode), state)
		box.border_width_left = box.border_width_right
		box.content_margin_left = roundi(3 * _element_scale())
		box.content_margin_right = box.content_margin_left
		# Rien au-dessus ni au-dessous : en très grand texte, le signe ne rend pas la ligne plus haute.
		box.content_margin_top = 0.0
		box.content_margin_bottom = 0.0
		arrow.add_theme_stylebox_override(state, box)

# Un sous-menu du dossier : son bouton dans la colonne, et la boîte à remplir. « box » : une boîte déjà faite (partagée par
# plusieurs sous-menus) ; « opened » : appelé à chaque ouverture.
func _settings_page(section: String, page_name: String, image: String, box: VBoxContainer = null, opened := Callable()) -> VBoxContainer:
	if not settings_columns.has(section):
		_build_settings_column(section)
	var column: VBoxContainer = settings_columns[section]
	if box == null:
		box = VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_sep(box, 10)
		settings_sections[section].add_child(box)
	var tab := _nav_button(column, page_name, image, column.get_meta("group"), show_settings_page.bind(page_name))
	settings_pages[section][page_name] = {"box": box, "tab": tab, "opened": opened}
	return box

func _build_settings_column(section: String) -> void:
	var column := VBoxContainer.new()
	column.visible = false
	column.set_meta("group", ButtonGroup.new())
	_sep(column, 6)
	settings_nav_scroll.get_child(0).add_child(column)
	settings_columns[section] = column
	settings_pages[section] = {}

# Les sous-menus faits seulement de catégories de réglages : nom → [image, {catégorie → {"keys", "help"}}].
func _build_category_pages(section: String, list: Dictionary) -> void:
	for page_name in list:
		var box := _settings_page(section, page_name, list[page_name][0])
		for category in list[page_name][1]:
			_add_setting_category(box, category, list[page_name][1][category])

# enter = false : le dossier est montré à droite, mais la colonne reste normale (à l'ouverture de Paramètres).
func show_settings_section(section: String, enter := true) -> void:
	# Changer de dossier ne change rien : chaque réglage est déjà enregistré (0.0.3.8).
	settings_section = section
	_restore_fields()
	_set_all("")
	for key in settings_sections:
		settings_sections[key].visible = key == section
		settings_tabs[key].set_pressed_no_signal(key == section)
	settings_page = ""
	open_help_topic("")
	if settings_pages.has(section):
		show_settings_page(settings_pages[section].keys()[0])
	_show_settings_column(section if enter and settings_pages.has(section) else "")

func show_settings_page(page_name: String) -> void:
	settings_page = page_name
	_restore_fields()
	_set_all("")
	var list: Dictionary = settings_pages[settings_section]
	for key in list:
		list[key].box.visible = false
		list[key].tab.set_pressed_no_signal(key == page_name)
	list[page_name].box.visible = true
	if list[page_name].opened.is_valid():
		list[page_name].opened.call()
	_scroll_settings_top()

# --- « Tout voir » (0.1.3.10, #446) : les sous-menus eux-mêmes, tous montrés à la fois : une seule barre par réglage ---
func show_all_settings(section: String) -> void:
	if not settings_arrows.has(section):
		return
	show_settings_section(section, false)
	settings_page = ""
	if not _all_marks.has(section):
		_build_all_marks(section)
	_set_all(section)
	for entry: Dictionary in settings_pages[section].values():
		entry.box.visible = true
		if entry.opened.is_valid():
			entry.opened.call()
	_scroll_settings_top()

# Le dossier montré en entier (« » : aucun).
func _set_all(section: String) -> void:
	settings_all = not section.is_empty()
	for key: String in settings_arrows:
		settings_arrows[key].set_pressed_no_signal(key == section)
		for mark: Control in _all_marks.get(key, []):
			mark.visible = key == section

# Faits à la première ouverture seulement. Un sous-menu d'une seule catégorie a déjà son titre : son image s'y ajoute.
func _build_all_marks(section: String) -> void:
	var marks: Array[Control] = []
	for page_name: String in settings_pages[section]:
		var entry: Dictionary = settings_pages[section][page_name]
		if not marks.is_empty():
			var separator := HSeparator.new()
			separator.theme_type_variation = "OrbRowLine"
			marks.append(separator)
			_put_before(separator, entry.box)
		var image := TextureRect.new()
		image.texture = entry.tab.icon
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_min_size(image, Vector2(36, 30))
		# À la hauteur du titre, pas du bouton ↻.
		image.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var reset: Button = category_resets.get(page_name)
		if reset != null and entry.box.is_ancestor_of(reset):
			reset.get_parent().add_child(image)
			reset.get_parent().move_child(image, 0)
			marks.append(image)
			continue
		var row := HBoxContainer.new()
		_sep(row, 10)
		row.add_child(image)
		var title := _text_label()
		title.text = page_name
		title.theme_type_variation = "OrbTitle"
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_font_size(title, 24)
		row.add_child(title)
		marks.append(row)
		_put_before(row, entry.box)
	_all_marks[section] = marks

func _put_before(mark: Control, box: Control) -> void:
	box.get_parent().add_child(mark)
	box.get_parent().move_child(mark, box.get_index())

func _show_settings_column(section: String) -> void:
	# La même colonne reste où elle est : la flèche ou le dossier choisi tout en bas ne sort pas de la vue.
	if settings_entered != section:
		settings_nav_scroll.scroll_vertical = 0
	settings_entered = section
	settings_main.visible = section.is_empty()
	settings_column_title.visible = not section.is_empty()
	settings_column_title.text = SETTINGS_SECTIONS.get(section, "")
	settings_column_back.visible = not section.is_empty()
	for key in settings_columns:
		settings_columns[key].visible = key == section
	if not section.is_empty() and settings_nav.is_visible_in_tree():
		settings_pages[section][settings_page].tab.grab_focus()
	_queue_fit()

func _scroll_settings_top() -> void:
	menu_scroll.scroll_vertical = 0
	settings_scroll.scroll_vertical = 0
	_queue_fit()

# « ← Retour » : la colonne normale ; à droite, le sous-menu reste affiché.
func leave_settings_section() -> void:
	_show_settings_column("")
	settings_tabs[settings_section].grab_focus()

func open_pause_settings() -> void:
	if page != "pause" or not is_instance_valid(active_world):
		return
	show_page("settings")

# Échap dans Paramètres : comme « ← Retour » dans un sous-menu, sinon ferme les Paramètres.
func leave_settings() -> void:
	if settings_entered.is_empty():
		close_settings()
	else:
		leave_settings_section()

# 0.1.2.3 (#199) : où l'on en est dans Paramètres, et y revenir (en quittant le panneau de commandes).
func settings_place() -> Dictionary:
	return {"section": settings_section, "page": settings_page, "all": settings_all, "topic": help_topic}

func return_to_settings(place: Dictionary) -> void:
	show_page("settings")
	show_settings_section(place.section, false)
	if place.all:
		show_all_settings(place.section)
	elif not str(place.page).is_empty():
		show_settings_page(place.page)
	if not str(place.topic).is_empty():
		open_help_topic(place.topic)
	settings_tabs.commands.grab_focus()

# Bouton du bas : vers la pause en partie, sinon vers l'accueil.
func close_settings() -> void:
	# 0.1.1.2 (#285) : un sujet d'Aide et info ouvert : d'abord ses cases.
	if settings_section == "help" and not help_topic.is_empty():
		var topic := help_topic
		open_help_topic("")
		help_buttons[topic].grab_focus()
		return
	var from_home := help_alone
	show_page("pause" if is_instance_valid(active_world) else "home")
	if from_home:
		information_button.grab_focus()

# Le bouton du bas dit où il mène : « Retour » depuis un sujet d'aide, ou de l'aide seule vers l'accueil.
func _refresh_close_button() -> void:
	settings_back_button.text = "Retour" if help_alone or not help_topic.is_empty() else CLOSE_TEXT
