extends "res://scripts/menus/app_copies.gd"
# Menus du jeu (0.1.3.4, #441, demande de l'utilisateur) : « Mes mondes » dans une instance : de vrais dossiers, comme dans l'explorateur, à la
# place des trois listes. Un chemin en haut, puis les sous-dossiers, les mondes, ceux qui ne peuvent pas s'ouvrir et, à la racine, les mondes supprimés dont
# les copies restent. Le jeu principal ne passe jamais par ici (app_base.gd : real_folders). Les dossiers eux-mêmes : scripts/world/world_tree.gd.
const Folders = WorldShelves.Folders
const TOP := "Mes mondes"
# Une ligne qui ne peut pas s'ouvrir : suivie de l'adresse du monde (introuvable : de son identifiant).
const BLOCKED_ENTRY := "bloque:"
# Pourquoi : à droite de la ligne, puis en clair au survol et sous la liste (version plus récente : laquelle, newer_text de app_copies.gd).
const BLOCKED := {
	"future": ["▲ version plus récente", ""],
	"damaged": ["illisible", "Le fichier monde.json de ce monde est abîmé, ou il manque : il ne peut pas s'ouvrir. Rien n'y est changé."],
	"deep": ["trop profond", "Ce monde est dans trop de dossiers les uns dans les autres : le jeu n'en voit pas tout. Le ranger plus haut (📦) pour l'ouvrir."],
	"lost": ["introuvable", "Le dossier de ce monde n'est plus là : déplacé ou supprimé dans l'explorateur ? Il n'est jamais refait vide ; s'il revient, le monde aussi."],
}
const PROTECT_WHY := "avant de jouer (protégé)"
const RESERVED_TIP := "Le nom « %s » est réservé : une version du jeu plus ancienne prendrait ses mondes pour des copies de sécurité. Le renommer (✏️)."
const DEEP_TIP := "Ce dossier est dans trop d'autres : le jeu ne voit pas ce qu'il contient. Le ranger plus haut (📦)."
const LINE_IMAGE := 28
# Un raccourci de monde (OrbMeka Bureau 0.3, #451) : suivi de l'adresse de son fichier.
const Shortcuts = preload("res://scripts/launcher/world_shortcuts.gd")
const SHORTCUT_ENTRY := "raccourci:"
# Son monde ne peut pas s'ouvrir : à droite de la ligne, puis au survol et sous la liste.
const SHORTCUT_WORDS := {
	Shortcuts.BINNED: ["dans la Poubelle", "Dans la Poubelle, sur le bureau : repris là-bas, il s'ouvre de nouveau d'ici."],
	Shortcuts.GONE: ["introuvable", "Supprimé, ou déplacé dans l'explorateur ? S'il revient, ce raccourci le retrouve."],
	Shortcuts.TWINS: ["en double", "Son instance a été copiée dans l'explorateur : dire laquelle est la bonne."],
	Shortcuts.LATER: ["pas maintenant", "Un autre programme l'utilise, ou son disque est débranché. Réessaie dans un instant."],
	Shortcuts.DAMAGED: ["abîmé", "Il ne se lit pas là-bas : « Réparer », sur le bureau, regarde ce qu'il a."],
	Shortcuts.HIDDEN: ["autre joueur", "Son instance est à un autre joueur."],
	Shortcuts.OLD: ["ancienne version", "Son instance est dans une ancienne version du jeu : OrbMeka Bureau l'ouvre avec elle."],
	Shortcuts.NEWER: ["▲ version plus récente", "Rangé par une version plus récente : ouvre-le avec elle."],
	Shortcuts.UNREADABLE: ["illisible", "Ce raccourci est abîmé. Le supprimer ne touche pas au monde."],
}
const NAME_SHOWN := 26
# 0.1.4 (#260) : « Mettre à jour ce monde ».
const WorldUpdate = preload("res://scripts/world/world_update.gd")
const UPDATE_TIP := "Mettre à jour ce monde : un nouveau monde, avec ton inventaire"
const UP_TO_DATE_TIP := "Mettre à jour ce monde : il l'est déjà"
# Ce qui reste dans l'ancien monde : image, puis son nom dessous.
const STAYS_THERE := [["monde_constructions", "Constructions, trous"], ["reglage_carte", "Carte"], ["reglage_animaux", "Les animaux, Nekoshi"]]
# Et ce qui vient, avec l'inventaire : la fiche des animaux (ce qu'on sait d'eux) n'est pas les animaux.
const COMES_TOO := [["touche_carnet", "Carnet de route"], ["touche_fiche", "Fiche des animaux"]]

var folder_row: HBoxContainer
var path_box: HFlowContainer
var opened_settings_button: Button
# Ranger un monde, ou renommer et ranger un dossier : la même page. {"id", "name"} (un monde) ou {"folder"}.
var arranged := {}
var arrange_to := ""
var arrange_message: RichTextLabel
var arrange_name: LineEdit
var arrange_scroll: ScrollContainer
var arrange_list: VBoxContainer
var arrange_error: RichTextLabel
var arrange_button: Button
var arrange_cancel: Button
# Propriétés d'un dossier.
var shown_folder := ""
var folder_image_view: TextureRect
var folder_title: RichTextLabel
var folder_message: RichTextLabel
var folder_back: Button
# {"old" ou "guard": {"buttons": {valeur: bouton}, "text": explication}}
var folder_choices := {}
var create_place: RichTextLabel
# La ligne à choisir quand la liste s'affichera (le monde qui vient de s'ouvrir, un dossier renommé…) ; "" : celle d'avant. line_follows : le dossier où
# est ce monde s'ouvre aussi.
var next_line := ""
var line_follows := false
# Ce que la liste montre (_what_is_there) : au retour de la fenêtre, elle n'est refaite que si le disque dit autre chose.
var shown_state := 0
# Les raccourcis de cette instance, dans tous ses dossiers : [{"shortcut", "found"}] (world_shortcuts.gd : list, find).
var shortcuts: Array = []
# « Mettre à jour ce monde » : son bouton, l'ancien monde pendant qu'on prépare le nouveau ({"id", "name", "mode", "back": le dossier où il était, "list", "unknown",
# "bare", "book"} ; {} : une création ordinaire), et ce que la page de création dit en plus.
var update_button: Button
var updating := {}
var update_panel: PanelContainer
var update_title: RichTextLabel
var update_comes: RichTextLabel
var update_book: HFlowContainer
var update_note: RichTextLabel
# Trier et filtrer (0.1.4.1, #529). line_places : dans « Tous les dossiers », le dossier de chaque ligne.
var world_sorter: RefCounted
var line_places := {}
# Dit une fois : la page peut se refaire plusieurs fois dans la même image.
var tidied := ""
var tidied_at := -1

func _tree() -> RefCounted:
	return _shelves().tree

static func path_text(path: String) -> String:
	return TOP if path.is_empty() else TOP + " › " + path.replace("/", " › ")

static func folder_name(path: String) -> String:
	return TOP if path.is_empty() else path.get_file()

static func worlds_text(count: int) -> String:
	return "vide" if count == 0 else ("1 monde" if count == 1 else "%d mondes" % count)

# --- Ce qu'est un dossier ---

# Selon ce qui vaut vraiment : ses propriétés, ou celles d'un dossier du dessus.
func folder_image(path: String) -> Texture2D:
	if path.is_empty():
		return MenuImages.texture("reglage_mondes")
	var tree := _tree()
	var old: Dictionary = tree.old_of(path)
	var name := ""
	if not old.is_empty():
		name = "_principal" if _is_main(old, path) else "_versions"
	if not tree.guard_of(path).is_empty():
		name += "_protege"
	elif not tree.exception_of(path, "guard").is_empty():
		# 0.1.3.6 (#449) : « Non » dans un dossier protégé : un cadenas ouvert.
		name = "_exception" if name.is_empty() else "_versions_exception"
	return MenuImages.texture("launcher_dossier" if name.is_empty() else "mondes_dossier" + name)

# La principale est un seul dossier : ce qu'elle contient est seulement « Versions sécurisées ».
static func _is_main(old: Dictionary, path: String) -> bool:
	return old.value == Folders.MAIN and old.from == path

# « Versions sécurisées principale », « Protégé (vient du dossier « Souvenirs ») », « Pas protégé, même dans « Souvenirs » ».
func folder_words(path: String) -> PackedStringArray:
	var words: PackedStringArray = []
	var from := func(property: Dictionary) -> String: return "" if property.from == path else " (vient du dossier « %s »)" % folder_name(property.from)
	var old: Dictionary = _tree().old_of(path)
	if not old.is_empty():
		words.append("Versions sécurisées" + (" principale" if _is_main(old, path) else "") + from.call(old))
	var guard: Dictionary = _tree().guard_of(path)
	if not guard.is_empty():
		words.append("Protégé" + from.call(guard))
	for key: String in ["old", "guard"]:
		var no: String = _tree().exception_of(path, key)
		if not no.is_empty():
			words.append(("Pas protégé" if key == "guard" else "Pas « Versions sécurisées »") + (", même dans « %s »" % folder_name(_above(path, key)) if no == path else from.call({"from": no})))
	return words

# Le dossier du dessus qui donne cette propriété à ceux qu'il contient, quand celui-ci y fait exception.
func _above(path: String, key: String) -> String:
	var parent := Folders.parent_of(path)
	return (_tree().guard_of(parent) if key == "guard" else _tree().old_of(parent)).get("from", "")

static func reserved_name(path: String) -> bool:
	return path.get_file().to_lower() == Folders.COPIES_INSIDE

# Ce qui empêche de s'en servir ; "" : rien.
func folder_trouble(path: String) -> String:
	if _tree().folder_named(path).get("deep", false):
		return DEEP_TIP
	return RESERVED_TIP % path.get_file() if reserved_name(path) else ""

# Au survol, une ligne par mot.
func folder_tip(path: String, count: int) -> String:
	var trouble := folder_trouble(path)
	return trouble if not trouble.is_empty() else "\n".join(PackedStringArray([worlds_text(count)]) + folder_words(path))

# --- La page ---

static func _put_icon(button: Button, icon: Texture2D) -> void:
	button.icon = icon
	button.add_theme_constant_override("icon_max_width", LINE_IMAGE)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

# Un bouton en image, son nom au survol ; words : un emoji à la place de l'image.
func _set_picture(button: Button, image: String, tip: String, words := "") -> void:
	_put_icon(button, null if image.is_empty() else MenuImages.texture(image))
	button.text = words
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.tooltip_text = tip
	button.accessibility_name = tip

# Un dossier à choisir : son image et son nom.
func _folder_button(path: String, parent: Node, action: Callable) -> Button:
	var button := _button(folder_name(path), parent, action)
	button.theme_type_variation = "OrbTab"
	button.toggle_mode = true
	_put_icon(button, folder_image(path))
	return button

func _picture(parent: Node, side: float) -> TextureRect:
	var picture := TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_min_size(picture, Vector2(side, side))
	parent.add_child(picture)
	return picture

# Un texte qui passe à la ligne ; style : "OrbNote", en petit.
func _words(parent: Node, style := "") -> RichTextLabel:
	var label := _text_label()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.theme_type_variation = style
	parent.add_child(label)
	return label

func _clear(box: Node) -> void:
	for child in box.get_children():
		for node in [child] + child.find_children("*", "Control", true, false):
			scaled_sizes.erase(node)
		box.remove_child(child)
		child.queue_free()

# Le chemin tout en haut, et à droite ce qui concerne le dossier ouvert.
func _build_folder_row(list_page: Node) -> void:
	folder_row = HBoxContainer.new()
	_sep(folder_row, 8)
	list_page.add_child(folder_row)
	list_page.move_child(folder_row, 0)
	path_box = HFlowContainer.new()
	path_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	path_box.add_theme_constant_override("h_separation", 6)
	path_box.add_theme_constant_override("v_separation", 4)
	folder_row.add_child(path_box)
	opened_settings_button = _icon_button("", "", folder_row, func() -> void: show_folder_properties(world_subfolder))
	for button: Button in [new_folder_button, worlds_folder_button]:
		button.get_parent().remove_child(button)
		folder_row.add_child(button)
	for button: Button in [opened_settings_button, new_folder_button, worlds_folder_button]:
		button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		_min_size(button, Vector2(58, 46))
	_set_picture(new_folder_button, "pinceau_dossier_plus", "Créer un dossier ici")
	_set_picture(worlds_folder_button, "launcher_ouvrir_dossier", "Ouvrir ce dossier dans l'explorateur")
	list_tabs_row.visible = false
	list_help.visible = false
	world_list.fixed_icon_size = Vector2i(LINE_IMAGE, LINE_IMAGE)
	world_list.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func _build_folder_pages(stack: Node) -> void:
	pages.new_folder.get_child(0).text = "Nouveau dossier"
	# Dans quel dossier va le nouveau monde.
	create_place = _words(name_field.get_parent(), "OrbNote")
	create_place.get_parent().move_child(create_place, 0)
	var box := _page(stack, "Ranger")
	pages.arrange = _page_root(box)
	_sep(box, 10)
	arrange_message = _words(box)
	arrange_name = LineEdit.new()
	arrange_name.max_length = WorldShelves.MAX_FOLDER_NAME
	_min_size(arrange_name, Vector2(0, 46))
	box.add_child(arrange_name)
	arrange_name.text_submitted.connect(func(_text: String) -> void: confirm_arrange())
	arrange_scroll = ScrollContainer.new()
	arrange_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	arrange_scroll.follow_focus = true
	box.add_child(arrange_scroll)
	# Le contour du bouton choisi au clavier dépasse un peu : la place qu'il faut, et celle de la barre à droite.
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10 if side == "right" else 4)
	arrange_scroll.add_child(margin)
	arrange_list = VBoxContainer.new()
	_sep(arrange_list, 4)
	margin.add_child(arrange_list)
	arrange_error = _words(box)
	arrange_button = _button("", box, confirm_arrange)
	arrange_cancel = _button("Annuler", box, leave_folder_page)
	_build_properties(stack)

func _build_properties(stack: Node) -> void:
	var box := _page(stack, "Propriétés du dossier")
	pages.folder_properties = _page_root(box)
	_sep(box, 12)
	var header := HBoxContainer.new()
	_sep(header, 14)
	box.add_child(header)
	folder_image_view = _picture(header, 72)
	folder_title = _words(header)
	folder_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	folder_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_add_folder_choice(box, "old", "Versions sécurisées", "mondes_dossier_versions", {"": "Non", Folders.YES: "Oui", Folders.MAIN: "Principale"},
		{Folders.YES: "Pour garder d'anciens mondes", Folders.MAIN: "Les anciens mondes y vont tout seuls (un seul dossier)"})
	_add_folder_choice(box, "guard", "Protégé", "mondes_dossier_protege", {false: "Non", true: "Oui"},
		{true: "Ses mondes ne peuvent être ni supprimés, ni changés par une autre version du jeu"})
	folder_message = _words(box, "OrbNote")
	folder_back = _button("Retour", box, leave_folder_page)

func _add_folder_choice(parent: Node, key: String, title: String, image: String, options: Dictionary, tips: Dictionary) -> void:
	var inset := PanelContainer.new()
	inset.theme_type_variation = "OrbInsetDeep"
	parent.add_child(inset)
	var column := VBoxContainer.new()
	_sep(column, 8)
	inset.add_child(column)
	# Texte en grand : les choix passent sous le titre au lieu de le couper.
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	column.add_child(row)
	var heading := HBoxContainer.new()
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sep(heading, 8)
	row.add_child(heading)
	_picture(heading, 34).texture = MenuImages.texture(image)
	var label := _text_label()
	label.text = title
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.add_child(label)
	var choices := HBoxContainer.new()
	_sep(choices, 8)
	row.add_child(choices)
	var group := ButtonGroup.new()
	var buttons := {}
	for value: Variant in options:
		var button := _button(options[value], choices, func() -> void: choose_property(key, value))
		button.theme_type_variation = "OrbTab"
		button.toggle_mode = true
		button.button_group = group
		_min_size(button, Vector2(52, 0))
		button.tooltip_text = tips.get(value, "")
		buttons[value] = button
	folder_choices[key] = {"buttons": buttons, "text": _words(column, "OrbNote")}

# --- La liste ---

# Ses boutons se font la première fois que la liste se montre, dans de vrais dossiers ou dans les trois listes (app.gd : refresh_world_list).
func sorter() -> RefCounted:
	if world_sorter == null:
		world_sorter = preload("res://scripts/menus/world_sort_bar.gd").new()
		world_sorter.build(self)
	return world_sorter

func refresh_folders(preferred := "") -> void:
	var shelf := _shelves()
	# « Tous les dossiers » : les mondes de partout, à plat. Un dossier à montrer (il vient d'être créé, renommé…) n'y a pas de ligne : retour à celui où l'on est.
	var choice: Dictionary = sorter().sort.state
	if preferred.begins_with(FOLDER_ENTRY):
		choice.partout = false
	var everywhere: bool = choice.partout
	line_places = {}
	var tree: RefCounted = shelf.tree
	catalog = tree
	world_list_name = "default"
	shelf.forget_versions()
	# Les anciens mondes posés directement dans « Mes mondes » se rangent tout seuls ; dit cette fois-là seulement.
	# Un refus d'avant n'est pas celui de ce rangement.
	tree.last_error = ""
	var moved: int = shelf.auto_secure()
	if moved > 0:
		tidied = "%s dans « %s »." % ["Un ancien monde s'est rangé" if moved == 1 else "%d anciens mondes se sont rangés" % moved, path_text(tree.main_folder())]
		tidied_at = Engine.get_process_frames()
	# Le dossier ouvert a pu être renommé ou supprimé dans l'explorateur : le plus proche qui existe encore.
	world_subfolder = tree.shown_place(world_subfolder)
	world_list.clear()
	world_marks = []
	world_names = []
	special_places = {}
	shortcuts = _read_shortcuts()
	if not everywhere:
		for folder: Dictionary in tree.folders_in(world_subfolder):
			_add_folder_line(folder)
	var hide_old: bool = settings.values.get("hide_old_worlds", "off") == "on"
	var hides: bool = hide_old and tree.old_of(world_subfolder).get("value") == Folders.MAIN
	var hidden := 0
	for item: Dictionary in tree.worlds if everywhere else tree.worlds_in(world_subfolder):
		var place: String = tree.places[item.id]
		var here: String = tree.shown_place(place) if everywhere else world_subfolder
		# Seulement ceux de la principale : ailleurs, c'est le joueur qui les a rangés.
		if hide_old and is_old_world(item) and (tree.old_of(here).get("value") == Folders.MAIN if everywhere else hides):
			hidden += 1
			continue
		_add_list_entry(item.name, item.id)
		add_mark(shelf.version_of(item.id), "", shelf.made_with(item.id))
		line_places[item.id] = here
		world_list.set_item_tooltip(world_list.item_count - 1, item.name + ("" if place == here else "\n" + _inside_text(place)))
	for each: Dictionary in shortcuts:
		var here: String = tree.shown_place(each.shortcut.inside)
		if everywhere or here == world_subfolder:
			_add_shortcut_line(each)
			line_places[SHORTCUT_ENTRY + each.shortcut.file] = here
	for each: Dictionary in tree.blocked if everywhere else tree.blocked_in(world_subfolder):
		_add_blocked_line(each)
		line_places[world_list.get_item_metadata(world_list.item_count - 1)] = tree.shown_place(each.place)
	var removed := _removed_here()
	for each: Dictionary in removed:
		var entry: String = REMOVED_ENTRY + each.folder
		_add_list_entry(each.name, entry)
		special_places[entry] = {"list": "default", "id": "", "folder": each.path, "folder_name": each.folder, "name": each.name}
		add_mark("", "supprimé, " + copies_text(each.count))
		world_list.set_item_custom_fg_color(world_list.item_count - 1, version_color("unknown"))
	_show_path()
	_say_what_is_there(tree, shelf.last_error, hidden)
	sorter().take(preferred)
	fit_world_names()
	if world_list.item_count > 0:
		var index := maxi(range(world_list.item_count).find_custom(func(at: int) -> bool: return world_list.get_item_metadata(at) == preferred), 0)
		world_list.select(index)
		world_list.ensure_current_is_visible()
	_update_folder_actions()
	shown_state = _what_is_there(removed, shortcuts)

# Sous la liste : quoi faire, puis ce qu'il faut savoir.
func _say_what_is_there(tree: RefCounted, tidy_error: String, hidden: int) -> void:
	var lines: PackedStringArray = []
	if not tree.load_notice.is_empty():
		lines.append(tree.load_notice)
	elif world_list.item_count > 0:
		lines.append("Choisissez un monde à ouvrir.")
	elif world_subfolder.is_empty() or sorter().sort.state.partout:
		lines.append("Aucun monde. Créez votre premier monde.")
	elif hidden == 0:
		lines.append("Ce dossier est vide.")
	if not tree.repair_note.is_empty():
		lines.append(tree.repair_note)
	if tidied_at == Engine.get_process_frames():
		lines.append(tidied)
	if not tidy_error.is_empty():
		lines.append("Un ancien monde n'a pas pu être rangé : " + tidy_error)
	if hidden > 0:
		lines.append("%s (Paramètres généraux → Mondes)." % ("1 ancien monde caché" if hidden == 1 else "%d anciens mondes cachés" % hidden))
	for folder: Dictionary in tree.folders:
		if reserved_name(folder.path):
			lines.append("⚠ Le dossier « %s » est à renommer : ce nom est réservé." % path_text(folder.path))
	list_message.text = "\n".join(lines)

func _add_folder_line(folder: Dictionary) -> void:
	var path: String = folder.path
	var count: int = _tree().count_in(path)
	_add_list_entry(folder_name(path), FOLDER_ENTRY + path)
	var index := world_list.item_count - 1
	world_list.set_item_icon(index, folder_image(path))
	world_list.set_item_tooltip(index, folder_name(path) + "\n" + folder_tip(path, count))
	if folder.deep:
		world_marks.append({"text": BLOCKED.deep[0], "state": "newer"})
	elif reserved_name(path):
		world_marks.append({"text": "⚠ à renommer", "state": "newer"})
	else:
		var links := shortcuts.filter(func(each: Dictionary) -> bool: return (_tree().shown_place(each.shortcut.inside) + "/").begins_with(path + "/")).size()
		world_marks.append({"text": worlds_text(count) if count > 0 or links == 0 else ("1 raccourci" if links == 1 else "%d raccourcis" % links), "state": "unknown"})

func _add_blocked_line(each: Dictionary) -> void:
	var entry: String = BLOCKED_ENTRY + (each.folder if not each.folder.is_empty() else each.id)
	_add_list_entry(each.name, entry)
	special_places[entry] = {"list": "default", "id": each.id, "folder": each.folder, "folder_name": each.folder.get_file(), "name": each.name, "blocked": each.why}
	var version := newer_version(each.folder) if each.why == "future" else ""
	world_marks.append({"text": BLOCKED[each.why][0] + ("" if version.is_empty() else " : " + version), "state": "newer" if each.why == "future" else "unknown"})
	var index := world_list.item_count - 1
	world_list.set_item_custom_fg_color(index, version_color("unknown"))
	world_list.set_item_tooltip(index, each.name + "\n" + _blocked_text(each.why, each.folder))

static func _blocked_text(why: String, folder: String) -> String:
	return newer_text(folder) if why == "future" else BLOCKED[why][1]

# Un monde glissé dans le dossier d'un autre monde.
static func _inside_text(place: String) -> String:
	return "Dans le dossier du monde « %s » : à ranger ailleurs (📦)." % place.get_file()

# Chaque partie du chemin ouvre son dossier ; la dernière est celui où l'on est.
func _show_path() -> void:
	_clear(path_box)
	var paths: Array = [""]
	for name: String in world_subfolder.split("/", false):
		paths.append(name if paths.back().is_empty() else paths.back().path_join(name))
	for path: String in paths:
		if not path.is_empty():
			var arrow := Label.new()
			arrow.text = "›"
			arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			path_box.add_child(arrow)
		var button := _folder_button(path, path_box, enter_folder.bind(path))
		button.set_pressed_no_signal(path == world_subfolder and not sorter().sort.state.partout)
		button.tooltip_text = WorldShelves.HELP_INSTANCE if path.is_empty() else folder_tip(path, _tree().count_in(path))
	opened_settings_button.visible = not world_subfolder.is_empty()
	_set_picture(opened_settings_button, "mondes_dossier_reglages", "Propriétés du dossier ouvert, « %s »" % folder_name(world_subfolder))

func enter_folder(path: String, chosen := "") -> void:
	sorter().sort.state.partout = false
	world_subfolder = path
	refresh_world_list(chosen)
	if world_list.item_count > 0:
		world_list.grab_focus()
	else:
		new_world_button.grab_focus()

# « Retour » et Échap : un dossier plus haut, celui qu'on quitte reste choisi ; à la racine, dans « Tous les dossiers » et dans le jeu principal, l'accueil. Échap
# dans « Trier » ou « Filtrer » ferme d'abord leur panneau.
func leave_worlds() -> void:
	if sorter().back():
		return
	if real_folders and not world_subfolder.is_empty() and not sorter().sort.state.partout:
		enter_folder(Folders.parent_of(world_subfolder), FOLDER_ENTRY + world_subfolder)
	else:
		show_page("home")

# Le dossier choisi dans la liste, ou "".
func _selected_folder() -> String:
	var entry := _selected_entry()
	return entry.trim_prefix(FOLDER_ENTRY) if entry.begins_with(FOLDER_ENTRY) else ""

func selected_place() -> Dictionary:
	var entry := _selected_entry()
	if entry.begins_with(SHORTCUT_ENTRY):
		return {}
	return special_places.get(entry, {}) if entry.begins_with(BLOCKED_ENTRY) else super()

func world_line_text(place: Dictionary) -> String:
	if place.has("blocked"):
		return _blocked_text(place.blocked, place.folder)
	var words := super(place)
	if real_folders and not place.is_empty() and not place.id.is_empty():
		var inside: String = _tree().places.get(place.id, "")
		if _tree().shown_place(inside) != inside:
			words = _inside_text(inside) + "\n" + words
		if kept_from_here(place.id):
			words = "Protégé, et joué en dernier avec une autre version du jeu : ici, on y joue sur une copie.\n" + words
	return words

# Protégé, et joué en dernier dans une autre version du jeu (ou jamais noté) : rien ne le change ici.
func kept_from_here(id: String) -> bool:
	return _tree().guarded(id) and Copies.WorldMetadata.compared(_shelves().version_of(id)) != "same"

func _update_folder_actions() -> void:
	var shelf := _shelves()
	var tree: RefCounted = shelf.tree
	var entry := _selected_entry()
	var folder := _selected_folder()
	var link := _selected_shortcut()
	var place := selected_place()
	var why: String = place.get("blocked", "")
	var gone := entry.begins_with(REMOVED_ENTRY)
	var id: String = "" if gone or not why.is_empty() else str(place.get("id", ""))
	var fixed: bool = not id.is_empty() and (shelf.is_newer(id) or kept_from_here(id))
	if not link.is_empty():
		world_line.text = _shortcut_words(link)
	elif folder.is_empty():
		world_line.text = world_line_text(place)
	else:
		# Le nombre de mondes est déjà à droite de la ligne.
		var trouble := folder_trouble(folder)
		world_line.text = trouble if not trouble.is_empty() else " · ".join(folder_words(folder))
	world_line.visible = not world_line.text.is_empty()
	open_button.disabled = entry.is_empty() or not why.is_empty()
	open_button.text = "📂 Ouvrir le dossier" if not folder.is_empty() else ("🗂️ Voir ses copies" if gone else "▶ Ouvrir")
	rename_button.disabled = folder.is_empty() and (id.is_empty() or fixed)
	rename_button.tooltip_text = "Renommer" if folder.is_empty() else "Renommer ce dossier"
	duplicate_button.disabled = id.is_empty() or shelf.is_newer(id)
	copy_button.disabled = id.is_empty() and why != "future"
	copies_button.disabled = place.is_empty() or why in ["deep", "lost"]
	world_settings_button.disabled = folder.is_empty() and (id.is_empty() or fixed)
	if folder.is_empty():
		_set_picture(world_settings_button, "", "Paramètres du monde", "⚙️")
	else:
		_set_picture(world_settings_button, "mondes_dossier_reglages", "Propriétés de ce dossier")
	# Bloqué, un monde se range quand même ailleurs : ses fichiers ne changent pas.
	move_button.visible = true
	move_button.disabled = folder.is_empty() and id.is_empty() and (why.is_empty() or why == "lost")
	move_button.tooltip_text = "Ranger dans un autre dossier"
	# Un dossier seulement vide ; d'un monde introuvable, seulement sa ligne ; jamais un monde que cette version ne sait pas lire.
	if folder.is_empty():
		delete_button.disabled = id.is_empty() and not gone and why != "lost"
		delete_button.tooltip_text = "Supprimer"
	else:
		delete_button.disabled = tree.count_in(folder) > 0 or tree.folder_named(folder).get("deep", false)
		delete_button.tooltip_text = "Supprimer : seulement un dossier vide" if delete_button.disabled else "Supprimer ce dossier vide" + _with_empty_ones(folder)
	# Trois corbeilles (demande de l'utilisateur, 28.12) : celle d'un raccourci ou d'un dossier vide ne perd rien ; celle d'un monde, le vrai ; celle de ses copies.
	_put_icon(delete_button, MenuImages.texture("launcher_corbeille_original" if not id.is_empty() else ("launcher_corbeille_rouge" if gone else "launcher_corbeille")))
	delete_button.text = ""
	delete_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not link.is_empty():
		var which: bool = not link.found.choices.is_empty()
		open_button.disabled = link.found.state != Shortcuts.THERE and not which
		if which:
			open_button.text = "Dire lequel"
		move_button.disabled = not link.shortcut.state.is_empty()
		delete_button.disabled = link.shortcut.state == Shortcuts.NEWER
		delete_button.tooltip_text = "Supprimer le raccourci"
	show_update_action(id)

# Supprimer un dossier vide enlève aussi ceux qu'il contient, vides comme lui.
func _with_empty_ones(folder: String) -> String:
	return "" if _tree().folders_in(folder).is_empty() else ", avec ses sous-dossiers vides"

# --- Relire le disque : le joueur a pu ranger dans l'explorateur ---

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_IN and real_folders and page == "worlds" and is_instance_valid(menu_root) and menu_root.is_visible_in_tree():
		read_folders_again()

# Rien n'a bougé : la page ne change pas. Sinon, le même dossier et la même ligne restent choisis.
func read_folders_again() -> void:
	if is_instance_valid(active_world) or page == "loading":
		return
	_tree().reload()
	if page == "worlds" and shown_state != _what_is_there(_removed_here(), _read_shortcuts()):
		refresh_world_list(_selected_entry())

# La page s'ouvre : le disque relu, et la ligne à choisir.
func line_to_show() -> String:
	if not real_folders:
		return ""
	_tree().reload()
	var entry := next_line if not next_line.is_empty() else _selected_entry()
	if line_follows and _tree().find_world(entry).is_empty():
		# Sorti de « Mes mondes » : sa ligne « introuvable », là où l'on est.
		entry = BLOCKED_ENTRY + entry
	elif line_follows:
		world_subfolder = _shelves().folder_of(entry)
	next_line = ""
	line_follows = false
	return entry

# Les mondes supprimés dont les copies restent : une ligne chacun, à la racine.
func _removed_here() -> Array:
	return _shelves().removed_in("default") if world_subfolder.is_empty() or sorter().sort.state.partout else []

func _what_is_there(removed: Array, links: Array) -> int:
	var tree := _tree()
	return [tree.folders, tree.blocked, tree.load_notice, tree.worlds.map(func(item: Dictionary) -> Array: return [item.id, item.name, tree.places[item.id]]), removed, links].hash()

func reload_worlds() -> void:
	if real_folders:
		read_folders_again()
	else:
		super()

# Le dossier affiché, sur le PC.
func worlds_folder() -> String:
	return super() if not real_folders else _tree().worlds_root.path_join(world_subfolder).trim_suffix("/")

# --- Ouvrir ---

# Dossier ou ligne bloquée ; faux : c'est un monde (ou un monde supprimé), la suite est la même que dans le jeu principal.
func open_folder_line() -> bool:
	var folder := _selected_folder()
	if _selected_entry().begins_with(SHORTCUT_ENTRY):
		open_shortcut(_selected_shortcut())
		return true
	if folder.is_empty():
		return _selected_entry().begins_with(BLOCKED_ENTRY)
	var trouble := folder_trouble(folder)
	if trouble == DEEP_TIP:
		return true
	if not trouble.is_empty():
		ask_question(trouble, [
			["✏️ Le renommer", func() -> void: arrange_folder(folder)],
			["📂 L'ouvrir sans le renommer", func() -> void:
				world_subfolder = folder
				show_page("worlds")]], func() -> void: _show_worlds(FOLDER_ENTRY + folder))
		return true
	enter_folder(folder)
	return true

func _show_worlds(chosen: String, words := "", follow := false) -> void:
	if leaves_visit(words):
		return
	if not real_folders:
		super(chosen, words, follow)
		return
	next_line = chosen
	line_follows = follow
	show_page("worlds")
	if not words.is_empty():
		list_message.text = words + ("\n" + tidied if tidied_at == Engine.get_process_frames() else "")

# Les mondes de cette instance (le monde de test du clavier a son catalogue à lui).
func _in_folders() -> bool:
	return real_folders and catalog.has_method("guarded")

# Après un refus du catalogue. Vrai : le dossier de ce monde a bougé dans l'explorateur, ou un autre monde y a été glissé ; la liste, relue, le montre là où
# il est maintenant, avec le message.
func moved_away(id: String) -> bool:
	var item: Dictionary = catalog.find_world(id) if _in_folders() else {}
	if item.is_empty():
		return false
	var refused: String = catalog.last_error
	var words: String = catalog.last_error if catalog.away(id) else refused
	if not words in [catalog.MOVED % item.name, catalog.INSIDE % item.name]:
		return false
	_show_worlds(id, words, true)
	return true

func still_there(place: Dictionary) -> bool:
	if not _in_folders() or catalog.find_world(place.id).is_empty() or not catalog.away(place.id):
		return true
	_show_worlds(place.id, catalog.last_error, true)
	return false

# Passage obligé de toute ouverture (app.gd : open_world_loading) : un monde protégé est d'abord copié, sans question, et toutes ses copies restent ;
# joué en dernier dans une autre version du jeu, il ne s'ouvre jamais lui-même. Faux : il ne s'ouvre pas, et la page dit pourquoi.
func ready_to_open(id: String) -> bool:
	if not _in_folders():
		return true
	# Déplacé dans l'explorateur pendant une question : l'ouvrir le referait vide à son ancienne place.
	if catalog.away(id):
		_show_worlds(id, catalog.last_error, true)
		return false
	if catalog.guarded(id) and ask_play_copy(id):
		return false
	catalog.leave_refused_name(id)
	var place := place_of(id)
	if catalog.guarded(id) and Copies.ensure(place.folder, catalog.find_world(id), PROTECT_WHY).is_empty():
		_show_worlds(id, "« %s » est protégé, et sa copie de sécurité n'a pas pu se faire : il ne s'ouvre pas.\n%s" % [place.name, Copies.last_error])
		return false
	next_line = id
	return true

# Vrai : la question est posée.
func ask_play_copy(id: String) -> bool:
	if not _in_folders():
		return false
	_shelves().forget_versions()
	if not kept_from_here(id):
		return false
	var version: String = _shelves().version_of(id)
	var here := Copies.WorldMetadata.game_version()
	var words := "« %s » est protégé (dossier « %s »).\n" % [place_of(id).name, folder_name(catalog.guard_of(catalog.places.get(id, "")).from)]
	words += "On ne sait pas avec quelle version du jeu il a été joué en dernier." if version.is_empty() else "Joué en dernier avec la version du jeu %s ; ici, c'est la %s." % [version, here]
	words += "\n\nPour qu'il ne change pas, on joue sur une copie, rangée dans « %s »." % TOP
	if _shelves().is_newer(id):
		words += "\nCe que la version %s ne connaît pas (objets, réglages…) manquera dans la copie." % here
	ask_question(words, [["▶ Jouer sur une copie", func() -> void: play_on_copy(id)]], func() -> void: _show_worlds(id))
	return true

func play_on_copy(id: String) -> void:
	var copy: Dictionary = _tree().duplicate_to(id, "")
	if copy.is_empty():
		_show_worlds(id, _tree().last_error, true)
		return
	# Posée là exprès : la copie d'un ancien monde ne part pas toute seule dans « Versions sécurisées ».
	_tree().put(copy.id, "")
	world_subfolder = ""
	open_world_loading(copy.id)

# --- Créer, renommer, ranger, supprimer ---

# Page « Créer un monde » : le dossier où il ira, s'il y en a un d'ouvert.
func show_create_place() -> void:
	# Un monde mis à jour change parfois de dossier : toujours dit.
	create_place.visible = not world_subfolder.is_empty() or not updating.is_empty()
	create_place.text = "Dans « %s »." % path_text(world_subfolder)

func ask_new_folder() -> void:
	folder_name_field.text = ""
	new_folder_message.text = "Dans « %s »." % path_text(world_subfolder)
	show_page("new_folder")

func make_new_folder() -> void:
	var path: String = _tree().create_folder(world_subfolder, folder_name_field.text)
	if path.is_empty():
		new_folder_message.text = _tree().last_error
		return
	_show_worlds(FOLDER_ENTRY + path)

# Le monde, ou le dossier, choisi dans la liste.
func arrange_selected() -> void:
	var folder := _selected_folder()
	if not folder.is_empty():
		arrange_folder(folder)
		return
	var link := _selected_shortcut()
	if not link.is_empty():
		_arrange_shortcut(link.shortcut)
		return
	var place := selected_place()
	if not place.is_empty() and not place.id.is_empty():
		arrange_world(place.id, place.name, _selected_entry())

func arrange_world(id: String, name: String, entry := "") -> void:
	arranged = {"id": id, "name": name, "entry": entry if not entry.is_empty() else id}
	var now: String = _tree().places.get(id, "")
	for each: Dictionary in _tree().blocked:
		if each.id == id:
			now = each.place
	pages.arrange.get_child(0).text = "Ranger le monde"
	arrange_message.text = "Où ranger « %s » ?" % name
	arrange_name.visible = false
	arrange_button.text = "📦 Ranger ici"
	_fill_places(_tree().shown_place(now), "")
	show_page("arrange")

func arrange_folder(folder: String) -> void:
	arranged = {"folder": folder}
	pages.arrange.get_child(0).text = "Renommer ou ranger le dossier"
	arrange_message.text = "Son nom, et où il est rangé."
	arrange_name.visible = true
	arrange_name.text = folder.get_file()
	arrange_button.text = "✔ Enregistrer"
	_fill_places(Folders.parent_of(folder), folder)
	show_page("arrange")

# Tous les dossiers, avec leur retrait ; except : lui-même et ce qu'il contient n'en sont pas.
func _fill_places(now: String, except: String) -> void:
	arrange_error.text = ""
	arrange_to = now
	_clear(arrange_list)
	var group := ButtonGroup.new()
	var places := [""]
	for each: Dictionary in _tree().folders:
		if not each.deep and (except.is_empty() or not (each.path + "/").begins_with(except + "/")):
			places.append(each.path)
	for path: String in places:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		arrange_list.add_child(row)
		var gap := Control.new()
		_min_size(gap, Vector2(0.0 if path.is_empty() else 26.0 * (path.count("/") + 1), 0))
		row.add_child(gap)
		var button := _folder_button(path, row, func() -> void: arrange_to = path)
		button.button_group = group
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.tooltip_text = "\n".join(PackedStringArray([path_text(path)]) + folder_words(path))
		button.set_pressed_no_signal(path == now)
		button.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
				arrange_to = path
				confirm_arrange.call_deferred())
	# Six lignes et demie au plus, puis ça défile ; celle d'aujourd'hui est montrée (show_page).
	arrange_scroll.custom_minimum_size.y = minf(places.size(), 6.5) * 44.0 * _element_scale()

func focus_arrange() -> void:
	if arrange_name.visible:
		arrange_name.grab_focus()
		arrange_name.select_all()
		return
	for row in arrange_list.get_children():
		if row.get_child(1).button_pressed:
			row.get_child(1).grab_focus()

func confirm_arrange() -> void:
	if page != "arrange":
		return
	var tree := _tree()
	if arranged.has("folder"):
		var from: String = arranged.folder
		var free: bool = tree.guard_of(from).is_empty()
		var path: String = tree.arrange_folder(from, arrange_name.text, arrange_to)
		if path.is_empty():
			arrange_error.text = tree.last_error
			return
		# On était dedans : on y reste.
		if world_subfolder == from or world_subfolder.begins_with(from + "/"):
			world_subfolder = path + world_subfolder.trim_prefix(from)
		Shortcuts.follow(Instances.here, from, path)
		_show_worlds(FOLDER_ENTRY + path, "" if Folders.parent_of(path) == Folders.parent_of(from) else "« %s » est maintenant dans « %s »%s." % [folder_name(path), path_text(arrange_to), ", et protégé" if free and not tree.guard_of(path).is_empty() else ""])
		return
	if arranged.has("shortcut"):
		if not Shortcuts.put(arranged.shortcut, arrange_to):
			arrange_error.text = Shortcuts.last_error
			return
		_show_worlds(arranged.entry, "Le raccourci « %s » est maintenant dans « %s »." % [arranged.name, path_text(arrange_to)])
		return
	if not tree.put(arranged.id, arrange_to):
		if not moved_away(arranged.id):
			arrange_error.text = tree.last_error
		return
	_show_worlds(arranged.id, "« %s » est maintenant dans « %s »." % [arranged.name, path_text(arrange_to)])

func leave_folder_page() -> void:
	_show_worlds(FOLDER_ENTRY + shown_folder if page == "folder_properties" else (FOLDER_ENTRY + arranged.folder if arranged.has("folder") else str(arranged.get("entry", ""))))

# Faux : un monde ordinaire, ou un monde supprimé dont les copies restent : même suite que dans le jeu principal.
func delete_folder_line() -> bool:
	var tree := _tree()
	var folder := _selected_folder()
	if not folder.is_empty():
		var words := "Le dossier vide « %s » est supprimé%s." % [folder_name(folder), _with_empty_ones(folder)]
		if not tree.delete_folder(folder):
			words = tree.last_error
		else:
			# Ses raccourcis remontent d'un cran : un dossier du même nom, fait plus tard, ne les reprend pas.
			for each: Dictionary in shortcuts:
				if (each.shortcut.inside + "/").begins_with(folder + "/"):
					Shortcuts.put(each.shortcut, Folders.parent_of(folder))
		refresh_world_list(FOLDER_ENTRY + folder)
		list_message.text = words
		return true
	if _selected_entry().begins_with(SHORTCUT_ENTRY):
		_ask_remove_shortcut(_selected_shortcut())
		return true
	var place := selected_place()
	if place.get("blocked", "") == "lost":
		ask_question("« %s » est introuvable.\nEnlever sa ligne de la liste ? Rien n'est effacé sur l'ordinateur : si son dossier revient, le monde aussi." % place.name, [
			["Enlever la ligne", func() -> void: _show_worlds("", "" if tree.delete_world(place.id) else tree.last_error)]], func() -> void: _show_worlds(BLOCKED_ENTRY + place.id))
		return true
	if place.is_empty() or place.has("blocked"):
		return true
	if place.id.is_empty() or not tree.guarded(place.id):
		return false
	ask_question("« %s » est protégé (dossier « %s ») : on ne peut pas le supprimer.\nPour le supprimer quand même, le ranger d'abord dans un autre dossier." % [place.name, folder_name(tree.guard_of(tree.places[place.id]).from)], [
		["📦 Le ranger ailleurs", func() -> void: arrange_world(place.id, place.name)]], func() -> void: _show_worlds(place.id))
	return true

# --- Propriétés d'un dossier ---

func show_folder_properties(path: String) -> void:
	shown_folder = path
	folder_message.text = ""
	_show_properties()
	show_page("folder_properties")

func _show_properties() -> void:
	var tree := _tree()
	folder_image_view.texture = folder_image(shown_folder)
	folder_title.text = "%s\n%s" % [path_text(shown_folder), worlds_text(tree.count_in(shown_folder))]
	var old: Dictionary = tree.old_of(shown_folder)
	var from_above: bool = not old.is_empty() and old.from != shown_folder
	var value: String = "" if old.is_empty() else (Folders.YES if from_above else old.value)
	var words: String = {"": "Un dossier normal.", Folders.YES: "Pour garder d'anciens mondes : ils restent toujours visibles ici.",
		Folders.MAIN: "Les anciens mondes y vont tout seuls. Un seul dossier peut l'être : pour changer, choisir « Principale » dans un autre."}[value]
	_show_choice("old", value, (_from_text("old", old) + ("" if from_above else words)).strip_edges(), ["", Folders.YES] if value == Folders.MAIN else [])
	var guard: Dictionary = tree.guard_of(shown_folder)
	words = "Ses mondes se jouent et se suppriment normalement." if guard.is_empty() else "On ne peut pas y supprimer un monde.\nUne copie se fait avant chaque partie, si le monde a changé.\nUne autre version du jeu y joue sur une copie."
	var apart: Array = tree.exceptions_to(shown_folder, "guard")
	if not apart.is_empty():
		words += "\nSauf %s." % ", ".join(apart.map(func(path: String) -> String: return "« %s »" % folder_name(path)))
	_show_choice("guard", not guard.is_empty(), _from_text("guard", guard) + words, [])

# Une ligne : d'où vient ce qui vaut ici, si ce n'est pas de ce dossier ; ou à quoi il fait exception. property : old_of ou guard_of.
func _from_text(key: String, property: Dictionary) -> String:
	var no: String = _tree().exception_of(shown_folder, key)
	if no == shown_folder:
		return ("Fait exception : « %s », lui, est protégé.\n" if key == "guard" else "Fait exception au dossier « %s ».\n") % folder_name(_above(shown_folder, key))
	var from: String = no if not no.is_empty() else property.get("from", shown_folder)
	return "" if from == shown_folder else "Vient du dossier « %s », où il est rangé.\n" % folder_name(from)

func _show_choice(key: String, value: Variant, words: String, locked: Array) -> void:
	var choice: Dictionary = folder_choices[key]
	choice.text.text = words
	for each: Variant in choice.buttons:
		choice.buttons[each].set_pressed_no_signal(each == value)
		choice.buttons[each].disabled = each in locked

func choose_property(key: String, value: Variant) -> void:
	var tree := _tree()
	folder_message.text = ""
	# « Oui » déjà donné par le dossier du dessus, ou « Non » qui vaut déjà : rien à écrire dans celui-ci.
	var now: Dictionary = tree.old_of(shown_folder) if key == "old" else tree.guard_of(shown_folder)
	var given: bool = value in ["", false] if now.is_empty() else now.from != shown_folder and value in [Folders.YES, true]
	if key == "guard" and not value and not given:
		# Le bouton choisi reste « Oui » tant que le joueur n'a pas confirmé.
		_show_properties()
		_ask_unguard()
		return
	if not given:
		var main: String = tree.main_folder()
		if not (tree.set_old(shown_folder, value) if key == "old" else tree.set_guard(shown_folder, value)):
			folder_message.text = tree.last_error
		elif value is String and value == Folders.MAIN and not main.is_empty() and main != shown_folder:
			folder_message.text = "« %s » n'est plus la principale ; ses mondes y restent." % path_text(main)
	_show_properties()

# 0.1.3.6 (#449) : ses mondes deviennent supprimables, c'est demandé d'abord. Annuler : rien n'a changé, ni ici ni sur le disque.
func _ask_unguard() -> void:
	var tree := _tree()
	var count: int = tree.exposed_by(shown_folder)
	var above: String = _above(shown_folder, "guard")
	var back := func(focused: Variant) -> void:
		_show_properties()
		show_page("folder_properties")
		folder_choices.guard.buttons[focused].grab_focus()
	ask_question("Ne plus protéger « %s » ?\n%s et une autre version du jeu pourra %s changer.%s" % [folder_name(shown_folder),
		"On pourra supprimer ses mondes," if count == 0 else ("On pourra supprimer son monde," if count == 1 else "On pourra supprimer ses %d mondes," % count), "le" if count == 1 else "les",
		"" if above.is_empty() else "\n« %s », lui, reste protégé." % folder_name(above)], [
		["Ne plus protéger", func() -> void:
			if not tree.set_guard(shown_folder, false):
				folder_message.text = tree.last_error
			back.call(false)]], func() -> void: back.call(true))
	var button: Button = question_choices.get_child(0)
	_put_icon(button, MenuImages.texture("mondes_dossier_exception"))

# --- Raccourcis de mondes (OrbMeka Bureau 0.3, #451) ---

# Retrouvés à chaque fois que la liste se relit ; le nom et la place d'aujourd'hui sont gardés dans leurs petits fichiers.
func _read_shortcuts() -> Array:
	var cache := {}
	return Shortcuts.list(Instances.here).map(func(each: Dictionary) -> Dictionary:
		var found := Shortcuts.find(each, cache)
		Shortcuts.refresh(each, found)
		return {"shortcut": each, "found": found})

func _add_shortcut_line(each: Dictionary) -> void:
	var found: Dictionary = each.found
	_add_list_entry(found.name, SHORTCUT_ENTRY + each.shortcut.file)
	var index := world_list.item_count - 1
	world_list.set_item_icon(index, MenuImages.texture("launcher_monde_raccourci"))
	world_list.set_item_tooltip(index, "%s\n%s" % [found.name, _shortcut_words(each)])
	if found.state != Shortcuts.THERE:
		world_marks.append({"text": SHORTCUT_WORDS[found.state][0], "state": "newer" if found.state == Shortcuts.NEWER else "unknown"})
		world_list.set_item_custom_fg_color(index, version_color("unknown"))
		return
	# Les versions du vrai monde, comme pour les autres, et plus à gauche le nom de son instance (demande de l'utilisateur, 28.12).
	var place := Shortcuts.Files.short(found.instance_name, NAME_SHOWN)
	var stats: Dictionary = Copies.WorldMetadata.read_stats(found.folder)
	add_mark(Copies.WorldMetadata.world_version(stats), "", str(stats.get("version_creation", "")))
	world_marks[-1].place = place if place == found.instance_name else place.strip_edges() + "…"

# La version de l'instance seulement si le jeu ne peut pas y aller d'ici.
func _shortcut_words(each: Dictionary) -> String:
	if each.found.state != Shortcuts.THERE:
		return SHORTCUT_WORDS[each.found.state][1]
	return "Dans « %s »" % each.found.instance_name + ("" if Copies.WorldMetadata.compared(each.found.version) == "same" else ", version du jeu %s" % each.found.version)

func _selected_shortcut() -> Dictionary:
	var entry := _selected_entry()
	for each: Dictionary in shortcuts:
		if SHORTCUT_ENTRY + each.shortcut.file == entry:
			return each
	return {}

# Tout est regardé à cet instant : le monde ou son instance ont pu bouger depuis l'affichage.
func open_shortcut(each: Dictionary) -> void:
	if each.is_empty():
		return
	var shortcut: Dictionary = each.shortcut
	var entry: String = SHORTCUT_ENTRY + shortcut.file
	var found := Shortcuts.find(shortcut)
	if not found.choices.is_empty():
		_ask_which(shortcut, found)
	elif found.state != Shortcuts.THERE:
		_show_worlds(entry, SHORTCUT_WORDS[found.state][1])
	elif not Instances.opens_here(found.instance):
		_ask_other_version(shortcut, found)
	else:
		var go := func() -> void:
			var wrong := visit_world(shortcut, found)
			if not wrong.is_empty():
				_show_worlds(entry, wrong)
		var why := Instances.why_not_visit(found.instance)
		if not why.is_empty():
			_show_worlds(entry, why)
		elif Instances.visit_told():
			go.call()
		else:
			ask_question("Tu joues dans « %s », avec ses réglages et son personnage." % found.instance_name, [["▶ Ouvrir", func() -> void:
				Instances.note_visit_told()
				go.call()]], func() -> void: _show_worlds(entry))

# Une copie dans l'explorateur, ou un monde refait ailleurs : le joueur dit lequel est le bon.
func _ask_which(shortcut: Dictionary, found: Dictionary) -> void:
	var entry: String = SHORTCUT_ENTRY + shortcut.file
	var words: String = "« %s » est dans plusieurs instances. Où mène ce raccourci ?" if found.state == Shortcuts.TWINS else "« %s » n'est plus là où il était. Le même monde, ou sa copie, est ici :"
	ask_question(words % found.name, found.choices.map(func(choice: Dictionary) -> Array:
		return ["Dans « %s »" % choice.instance_name, func() -> void: _show_worlds(entry, "Le raccourci mène maintenant dans « %s »." % choice.instance_name if Shortcuts.aim(shortcut, choice.instance, shortcut.id) else Shortcuts.last_error)]),
		func() -> void: _show_worlds(entry))

# Jamais ouvert avec une autre version du jeu que celle de son instance. Une copie ici, sauf d'une version plus récente : elle perdrait des choses.
func _ask_other_version(shortcut: Dictionary, found: Dictionary) -> void:
	var entry: String = SHORTCUT_ENTRY + shortcut.file
	var choices := []
	if Copies.WorldMetadata.compared(found.version) == "older":
		choices.append(["Le copier ici", func() -> void: _copy_here(shortcut, found)])
	if not GameDoor.desk().is_empty():
		choices.append(["Ouvrir OrbMeka Bureau", func() -> void: _show_worlds(entry, "OrbMeka Bureau s'ouvre : « %s » y est dans « Instances »." % found.instance_name if GameDoor.open_desk() else GameDoor.last_error)])
	ask_question("« %s » est dans « %s », en version du jeu %s ; ici, c'est la %s." % [found.name, found.instance_name, found.version, Copies.WorldMetadata.game_version()], choices, func() -> void: _show_worlds(entry))

# Pas pendant qu'on y joue : il serait copié à moitié.
func _copy_here(shortcut: Dictionary, found: Dictionary) -> void:
	var entry: String = SHORTCUT_ENTRY + shortcut.file
	if Instances.gone(found.instance) or Instances.too_new(found.instance) or Instances.held(found.instance):
		_show_worlds(entry, Instances.last_error)
		return
	var index := Instances.index_of(found.instance)
	var name := "" if index.is_empty() else Copies.send(index, shortcut.id, worlds_index(), Copies.WorldMetadata.game_version())
	_show_worlds(entry, "« %s » est copié ici : ce sont maintenant deux mondes à part." % name if not name.is_empty() else (Instances.last_error if index.is_empty() else Copies.last_error))

func _arrange_shortcut(shortcut: Dictionary) -> void:
	arranged = {"shortcut": shortcut, "name": shortcut.name, "entry": SHORTCUT_ENTRY + shortcut.file}
	pages.arrange.get_child(0).text = "Ranger le raccourci"
	arrange_message.text = "Où ranger le raccourci « %s » ?" % shortcut.name
	arrange_name.visible = false
	arrange_button.text = "📦 Ranger ici"
	_fill_places(_tree().shown_place(shortcut.inside), "")
	show_page("arrange")

# Seulement son petit fichier : le vrai monde ne bouge pas.
func _ask_remove_shortcut(each: Dictionary) -> void:
	if each.is_empty():
		return
	var shortcut: Dictionary = each.shortcut
	ask_question("Enlever le raccourci « %s » ?\nSeulement le raccourci : son vrai monde ne change pas." % shortcut.name, [
		["Enlever", func() -> void: _show_worlds("", "Raccourci enlevé." if Shortcuts.remove(shortcut) else Shortcuts.last_error)]], func() -> void: _show_worlds(SHORTCUT_ENTRY + shortcut.file))
	_put_icon(question_choices.get_child(0), MenuImages.texture("launcher_corbeille"))

# Arrivé dans l'instance du vrai monde : il s'ouvre, avec les mêmes questions qu'ici. Revenu : la ligne du raccourci, et ce qu'il y a à dire.
func _arrive_by_shortcut() -> void:
	var going := Instances.going
	if not going.has("id"):
		Instances.going = {}
		# Le dossier où est sa ligne.
		for each: Dictionary in Shortcuts.list(Instances.here):
			if each.file == going.get("file", ""):
				world_subfolder = _tree().shown_place(each.inside)
		_show_worlds(SHORTCUT_ENTRY + str(going.get("file", "")), str(going.get("words", "")))
		return
	var id: String = going.id
	going.erase("id")
	if catalog.find_world(id).is_empty():
		var stuck: Array = _tree().blocked.filter(func(each: Dictionary) -> bool: return each.id == id)
		leaves_visit(("« %s » n'est plus dans « %s »." if stuck.is_empty() else "« %s », dans « %s » : " + _blocked_text(stuck[0].why, stuck[0].folder)) % [going.name, Instances.name_of(Instances.here)])
		return
	world_subfolder = _tree().shown_place(_tree().places.get(id, ""))
	open_checked_world(id)

# --- « Mettre à jour ce monde » (0.1.4, #260) ---

# id : le monde choisi ("" : aucun, ou une ligne qui n'en est pas un ; un raccourci mène chez une autre instance). Pareil dans les vrais dossiers et dans les trois
# listes (app.gd : _update_world_actions). Grisé, jamais caché : les autres boutons ne bougent pas d'une ligne à l'autre.
func show_update_action(id: String) -> void:
	if update_button == null:
		var row := duplicate_button.get_parent()
		update_button = _icon_button("", UPDATE_TIP, row, func() -> void: open_update(_selected_world_id()))
		row.move_child(update_button, duplicate_button.get_index() + 1)
		_set_picture(update_button, "monde_mettre_a_jour", UPDATE_TIP)
	var shelf := _shelves()
	var old: bool = not id.is_empty() and is_old_world(shelf.world_of(id)) and not shelf.is_newer(id)
	update_button.disabled = not old
	update_button.tooltip_text = UP_TO_DATE_TIP if not id.is_empty() and not old and not shelf.is_newer(id) else UPDATE_TIP

# La page de création, remplie d'après l'ancien monde ; tout peut encore changer. L'ancien est seulement lu.
func open_update(id: String) -> void:
	var item: Dictionary = _shelves().world_of(id)
	if item.is_empty() or not is_old_world(item) or not still_there({"id": id}):
		return
	var from: String = place_of(id).folder
	var carried := WorldUpdate.read(item, from)
	if carried.has("error"):
		list_message.text = carried.error
		return
	var next := {"id": id, "name": item.name, "mode": carried.mode, "back": world_subfolder, "list": world_list_name, "unknown": carried.inconnus, "bare": carried.bare, "book": carried.book}
	if real_folders:
		# À côté de l'ancien ; mais plus dans « Versions sécurisées » : il n'est plus ancien.
		var place: String = _tree().shown_place(_tree().places.get(id, ""))
		world_subfolder = place if _tree().old_of(place).is_empty() else ""
	# Remet d'abord tous les champs au départ.
	show_page("create")
	updating = next
	var target: RefCounted = _shelves().catalogs.default
	var home: String = target.worlds_root.path_join(world_subfolder) if real_folders else target.worlds_root
	target.carrying = {"settings": WorldUpdate.settings(item, from), "write": func(to: String) -> String:
		WorldUpdate.sweep(home)
		return WorldUpdate.write(item, from, to)}
	_build_update_panel()
	name_field.text = WorldUpdate.free_name(item.name, target._named_worlds().map(func(each: Dictionary) -> String: return str(each.name)))
	seed_field.text = str(item.seed)
	custom_generation = WorldUpdate.generation(item)
	custom_status.text = "Génération standard" if custom_generation.is_empty() else "Génération personnalisée, comme dans l'ancien monde"
	set_create_game_mode(item.get("game_mode", Catalog.GAME_CREATIVE))
	set_create_death_items(item.get("death_items", Catalog.DEATH_DROP))
	set_create_catch_up(item.get("catch_up", Catalog.TIME_OPTIONS.catch_up.default))
	set_create_difficulty(item.get("difficulty", Catalog.TIME_OPTIONS.difficulty.default))
	# Un monde d'avant la 0.0.8.101 n'a pas d'attributs à lui : ceux d'un nouveau monde.
	if item.has("attributes"):
		set("create_attribute_wish", item.attributes.duplicate())
	set_create_mode(item.get("mode", Catalog.MODE_DEFAULT))
	_show_update_panel()
	if real_folders:
		show_create_place()
	name_field.select_all()

# En haut de la page de création : l'ancien monde ne change pas ; ce qui vient ; ce qui reste là-bas.
func _build_update_panel() -> void:
	if update_panel != null:
		return
	var form := name_field.get_parent()
	update_panel = PanelContainer.new()
	update_panel.theme_type_variation = "OrbInsetDeep"
	form.add_child(update_panel)
	form.move_child(update_panel, 0)
	var column := VBoxContainer.new()
	_sep(column, 8)
	update_panel.add_child(column)
	update_title = _update_line(column, "monde_mettre_a_jour")
	update_comes = _update_line(column, "reglage_inventaire")
	update_book = _update_pictures(column, "Viennent aussi :", COMES_TOO, 1.0, "")
	_update_pictures(column, "Restent là-bas :", STAYS_THERE, 0.55, "OrbNote")
	update_note = _words(column, "OrbNote")
	# La ligne de l'inventaire suit le mode de jeu choisi.
	for game_mode: String in create_game_buttons:
		create_game_buttons[game_mode].pressed.connect(_show_update_panel)
	pages.create.visibility_changed.connect(_leave_update)

func _update_pictures(parent: Node, title: String, what: Array, alpha: float, style: String) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 14)
	row.add_theme_constant_override("v_separation", 6)
	parent.add_child(row)
	var words := _text_label()
	words.text = title
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	for each: Array in what:
		var box := HBoxContainer.new()
		_sep(box, 5)
		row.add_child(box)
		var picture := _picture(box, 30)
		picture.texture = MenuImages.texture(each[0])
		picture.modulate.a = alpha
		var label := _text_label()
		label.text = each[1]
		label.theme_type_variation = style
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		box.add_child(label)
	return row

func _update_line(parent: Node, image: String) -> RichTextLabel:
	var row := HBoxContainer.new()
	_sep(row, 10)
	parent.add_child(row)
	_picture(row, 38).texture = MenuImages.texture(image)
	var label := _words(row)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return label

func _show_update_panel() -> void:
	update_panel.visible = not updating.is_empty()
	if updating.is_empty():
		return
	update_title.text = "« %s » ne change pas. Voici un nouveau monde, à côté." % updating.name
	var words := "Ton inventaire vient avec toi : mains, poches et sacs."
	if updating.bare:
		words = "Ton inventaire est vide : aucun objet à emporter."
	elif updating.mode == Catalog.GAME_CREATIVE:
		words = "Tout ton inventaire vient avec toi, grille comprise." if create_game_mode == Catalog.GAME_CREATIVE else "Tes mains, tes poches et tes sacs viennent avec toi ; pas la grille du Créatif."
	update_comes.text = words
	update_book.visible = updating.book
	var unknown: String = WorldUpdate.unknown_text(updating.unknown)
	update_note.text = "Même graine, mais le terrain d'aujourd'hui : le relief peut être différent." + ("" if unknown.is_empty() else "\n" + unknown)

# La page de création quittée (créé, ou abandonné) : la prochaine est ordinaire. Revenu à la liste : le même dossier, et l'ancien monde choisi.
func _leave_update() -> void:
	if updating.is_empty() or page in ["create", "custom_world"]:
		return
	if page == "worlds" and real_folders:
		world_subfolder = updating.back
		next_line = updating.id
	elif page == "worlds":
		world_list_name = updating.list
	_shelves().catalogs.default.carrying = {}
	updating = {}
	update_panel.visible = false

# --- Définies plus loin (app.gd) ---

func _selected_world_id() -> String:
	return ""

func set_create_mode(_mode: String) -> void:
	pass

func set_create_game_mode(_game_mode: String) -> void:
	pass

func set_create_death_items(_choice: String) -> void:
	pass

func set_create_catch_up(_choice: String) -> void:
	pass

func set_create_difficulty(_choice: String) -> void:
	pass

func _add_list_entry(_text: String, _entry: String) -> void:
	pass

func open_checked_world(_id: String) -> void:
	pass
