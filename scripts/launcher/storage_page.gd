extends Control
# L'application « Stockage » d'OrbMeka Bureau (0.1.3.11, #491 ; avant, dans ses paramètres : #458) : la place prise par tout OrbMeka, et de quoi en libérer, tout sur une page.
# 0.1.3.11 (#492, demande de l'utilisateur) : une image choisit ce qu'on regarde ; dessous, une liste à déplier par endroit, où chaque chose a sa taille et sa corbeille.
# Deux corbeilles (demande de l'utilisateur, 28.12) : la grise enlève seulement ici, rien n'est perdu (version du jeu aussi ailleurs, raccourci de monde) ; la rouge, la vraie chose,
# avec un petit monde dedans si c'est un monde.
# Toujours une question avant ; quand c'est impossible, pourquoi, sur place. Le calcul et les suppressions : storage.gd, dans un fil. Posée par start_screen.gd sous le titre.
# En quittant (leave), une seule question, si quelque chose est allé à la Poubelle pendant cette visite : la vider, de ça seulement, ou le garder.
const Storage = preload("res://scripts/launcher/storage.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Files = preload("res://scripts/launcher/safe_files.gd")
const ZipBackup = preload("res://scripts/launcher/zip_backup.gd")
const TrashPage = preload("res://scripts/launcher/trash_page.gd")
const Notes = preload("res://scripts/launcher/launcher_notes.gd")
const Worlds = preload("res://scripts/launcher/launcher_worlds.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const ListBar = preload("res://scripts/launcher/list_bar.gd")
const ListColumns = preload("res://scripts/launcher/list_columns.gd")
# Ce qui se trie et se filtre (OrbMeka Bureau 0.4, #500), selon ce qu'on regarde.
const SORTS := ["nom", "taille", "date", "version", "mondes"]
const FILTERS := {Storage.VERSIONS: ["version", "taille"], Storage.INSTANCES: ["mondes", "taille"], Storage.WORLDS: ["taille"], Storage.COPIES: ["version", "date", "taille"], Storage.BIN: ["genre", "taille"]}
# {partie: [image, nom, au survol]}.
const TILES := {
	Storage.VERSIONS: ["launcher_sur_pc", "Versions du jeu", "Elles se retéléchargent"],
	Storage.INSTANCES: ["launcher_depart_instances", "Instances", "Avec leurs mondes, leurs copies et leurs réglages, sans leurs versions du jeu"],
	Storage.WORLDS: ["reglage_monde", "Mondes", "Ceux de tes instances et des anciennes versions du jeu"],
	Storage.COPIES: ["launcher_copier_mondes", "Copies", "Les copies de sécurité de tes mondes"],
	Storage.SAVES: ["launcher_tout_sauvegarder", "Sauvegardes", "« Tout sauvegarder », les zips automatiques, et ce que « Réparer » a mis de côté"],
	Storage.BIN: ["launcher_depart_poubelle", "Poubelle", "Ce que tu as supprimé"],
	Storage.CACHED: ["launcher_vider", "Cache", "Le jeu le refait tout seul : à vider ici"],
}
const NOTE := "3 Go : un repère, pas une limite. Rien ne s'efface à cause de la place."
const KINDS := {"monde": ["Mondes", "reglage_monde", "monde", "mondes"], "instance": ["Instances", "launcher_instance", "instance", "instances"],
	"sauvegarde": ["Sauvegardes de partie", "pause_sauvegarder", "sauvegarde", "sauvegardes"], "pinceau": ["Pinceaux", "pinceau_perso", "pinceau", "pinceaux"], "qualite": ["Qualités vidéo", "qualite_perso", "qualité", "qualités"],
	"personne": ["Réglages de personnes", "launcher_joueur", "personne", "personnes"], "": ["Autres", "launcher_dossier", "chose", "choses"]}
const COUNTED := {Storage.VERSIONS: ["version", "versions"], Storage.INSTANCES: ["instance", "instances"], Storage.WORLDS: ["monde", "mondes"], Storage.COPIES: ["copie", "copies"], Storage.BIN: ["chose", "choses"]}
const HERE_BIN := "launcher_corbeille"
const REAL_BIN := "launcher_corbeille_rouge"
const WORLD_BIN := "launcher_corbeille_original"
# Où en est le vrai monde d'un raccourci (world_shortcuts.gd), quand il ne peut pas s'ouvrir.
const LINK_STATES := {"poubelle": "son monde est dans la Poubelle", "introuvable": "son monde est introuvable", "autre joueur": "chez un autre joueur", "plus tard": "son monde ne se lit pas maintenant"}
const OTHERS := "Autres joueurs"
const EMPTY := "Rien ici."
const NO_BIN := "Elle ne s'efface pas : OrbMeka ne la reconnaît pas."
const SECTION := 64.0
const INSIDE := 40
const NOT_KEPT := "Ce choix n'a pas pu être enregistré. Réessaie."
const PICTURE := 78.0
const ROW := 66.0
const MOST := 99

# « launcher » (ses versions installées ; instance : son adresse, vide pour celui des anciennes versions du jeu) ou « trash ».
signal go(page: String, instance: String)
# Ce qu'on vient d'y mettre est effacé de la Poubelle, la page déjà quittée.
signal emptied
# « Tout sauvegarder » (launcher_page.gd : back_up).
signal back_up_wanted

# Relie les sons des menus à un bouton.
var attach_sound := Callable():
	set(value):
		attach_sound = value
		if questions != null:
			questions.attach_sound = value
# Sur le Web, à regarder seulement (windows_preview.gd) : ce que donnerait storage.gd ; filled : appelé quand la page est remplie.
var examples := {}
var filled := Callable()
var scroll: ScrollContainer
var total: Label
var bar: ProgressBar
var note: Label
# {partie: {"button", "size"}}.
var tiles := {}
var save_button: Button
var saves: VBoxContainer
# Le nombre de zips automatiques gardés.
var fewer: Button
var more: Button
var all_button: Button
var number: Label
var number_words: Label
var number_note: Label
# « Tout sauvegarder », le nombre de zips et les sauvegardes : montrés ensemble.
var saving: VBoxContainer
# Ce qu'on regarde, endroit par endroit ; et {clé: ce qu'on peut y toucher : "open" (déplier), "bin" (supprimer), "wrong" (pourquoi non)}.
var lists: ListColumns
var sorting: ListBar
var _tools_line: HBoxContainer
# {clé d'une liste repliée pendant qu'un filtre est là} : il les déplie toutes, pour montrer ce qu'il a trouvé.
var _shut := {}
var rows := {}
var shown_part := Storage.VERSIONS
# {clé d'une liste dépliée}.
var opened := {}
var questions: ColorRect
var status: Label
# Ce que storage.gd a compté ; {} : pas encore.
var found := {}
# Pour quel joueur : le suivant ne doit rien en voir.
var _whose := ""
# Vrai : quelque chose se supprime.
var busy := false
# Ce que font le launcher et la Poubelle en ce moment, "" : rien (start_screen.gd) : un zip en cours lit peut-être ce qui s'en irait.
var occupied := func() -> String: return ""
const OCCUPIED := "OrbMeka est en train de %s : réessaie juste après."
# Ce qui n'a pas marché, une fois la page quittée (start_screen.gd : _went_wrong).
var wrong := ""
# Allé à la Poubelle pendant cette visite : [{"id", "size"}].
var thrown := []
# {clé: pourquoi ça n'a pas pu se supprimer}, et ce qui vient de partir, en attendant le prochain comptage.
var _refused := {}
var _gone := {}
# Demandé pendant que quelque chose allait à la Poubelle : quitter, une fois fini.
var _then := Callable()
var _throwing := false
var _storage := Storage.new()
var _worker: Thread
# Un comptage de plus : la réponse d'un ancien, arrivée trop tard, ne compte pas.
var _turn := 0
var _doing := ""
# Le dernier nombre choisi, à retrouver après « Tous ».
var _number := ZipBackup.KEPT
# Le choix d'aujourd'hui ; 0 : tous.
var _kept := ZipBackup.KEPT
# Des comptages arrêtés, qui attendent encore une réponse d'un disque endormi.
var _late: Array[Thread] = []
# Au-delà, l'écran n'attend plus la fin d'un comptage arrêté.
const WAIT_MS := 100

func _ready() -> void:
	name = "StoragePage"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var column := _page()
	scroll = column.get_parent().get_parent()
	total = _label(column, true)
	bar = ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = Storage.WARNING * Storage.GIGA
	bar.custom_minimum_size = Vector2(620, 18)
	bar.size_flags_horizontal = SIZE_SHRINK_CENTER
	column.add_child(bar)
	note = _label(column, true)
	note.text = NOTE
	var flow := _flow(column, HFlowContainer.ALIGNMENT_CENTER)
	for part: String in TILES:
		_add_tile(part, flow)
	status = _label(column, true)
	saving = VBoxContainer.new()
	saving.add_theme_constant_override("separation", 12)
	column.add_child(saving)
	var top := _flow(saving, HFlowContainer.ALIGNMENT_BEGIN)
	save_button = _button("Tout sauvegarder", top, func() -> void: back_up_wanted.emit(), "Mes mondes, mes instances et mes réglages dans un zip, gardé tant que je ne le supprime pas")
	save_button.icon = MenuImages.texture("launcher_tout_sauvegarder")
	save_button.add_theme_constant_override("icon_max_width", 40)
	save_button.custom_minimum_size = Vector2(260, 56)
	save_button.size_flags_vertical = SIZE_SHRINK_BEGIN
	_add_number(top)
	saves = VBoxContainer.new()
	saves.add_theme_constant_override("separation", 6)
	saving.add_child(saves)
	_tools_line = HBoxContainer.new()
	_tools_line.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(_tools_line)
	sorting = ListBar.new()
	sorting.attach_sound = attach_sound
	sorting.setup("stockage", SORTS, FILTERS[shown_part], examples.is_empty())
	_tools_line.add_child(sorting.tools)
	column.add_child(sorting)
	sorting.changed.connect(_sort_again)
	lists = ListColumns.new()
	lists.row_gap = 8.0
	column.add_child(lists)
	_show_part()
	questions = Worlds.new()
	questions.attach_sound = attach_sound
	add_child(questions)
	questions.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# Windows ne déplace pas un dossier en train d'être lu : plus rien n'est compté dès que la page n'est plus là.
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			_stop_measuring())

# --- Petits outils ---

func _page() -> VBoxContainer:
	var place := ScrollContainer.new()
	place.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	place.follow_focus = true
	add_child(place)
	place.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 22)
	place.offset_top = 0
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 12)
	# La barre qui défile a sa place à elle, à droite.
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_child(column)
	place.add_child(margin)
	return column

func _flow(parent: Node, side: FlowContainer.AlignmentMode) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.alignment = side
	flow.add_theme_constant_override("h_separation", 12)
	flow.add_theme_constant_override("v_separation", 12)
	parent.add_child(flow)
	return flow

func _label(parent: Node, wraps := false) -> Label:
	var label := Label.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	if wraps:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func _button(words: String, parent: Node, action: Callable, tip: String) -> Button:
	var button := Button.new()
	button.text = words
	button.tooltip_text = tip
	button.accessibility_name = words if not words.is_empty() else tip
	button.pressed.connect(action)
	parent.add_child(button)
	if attach_sound.is_valid():
		attach_sound.call(button)
	return button

func _picture(image: String, size: float) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = MenuImages.texture(image)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(size, size)
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	return picture

# Selon le thème choisi : kind, un type de texte des menus.
func _style(label: Label, kind: String, bigger := 1.0) -> void:
	label.add_theme_font_size_override("font_size", roundi(get_theme_font_size("normal_font_size", kind) * bigger))
	label.add_theme_color_override("font_color", get_theme_color("default_color", kind))

func _clear(box: Node, kept := 0) -> void:
	for node: Node in box.get_children().slice(kept):
		box.remove_child(node)
		node.queue_free()

func _add_tile(part: String, parent: Node) -> void:
	var button := _button("", parent, choose.bind(part), TILES[part][2])
	button.theme_type_variation = "LauncherTile"
	button.disabled = true
	# Le cache n'a pas de liste : un clic demande s'il faut le vider.
	button.toggle_mode = part != Storage.CACHED
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 2)
	button.add_child(column)
	column.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 10)
	column.add_child(_picture(TILES[part][0], PICTURE))
	var words := _label(column)
	words.text = TILES[part][1]
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var size := _label(column)
	size.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var fit := func() -> void: button.custom_minimum_size = Vector2(maxf(162.0, column.get_combined_minimum_size().x + 24.0), column.get_combined_minimum_size().y + 20.0)
	column.minimum_size_changed.connect(fit)
	fit.call()
	tiles[part] = {"button": button, "words": words, "size": size}

# « Zips automatiques gardés : − 10 + Tous ».
func _add_number(parent: Node) -> void:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 4)
	parent.add_child(box)
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_END
	line.add_theme_constant_override("separation", 8)
	box.add_child(line)
	number_words = _label(line)
	number_words.text = "Zips automatiques gardés :"
	fewer = _button("−", line, func() -> void: keep(_number - 1), "En garder un de moins")
	number = _label(line)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.custom_minimum_size.x = 44
	more = _button("+", line, func() -> void: keep(_number + 1), "En garder un de plus")
	all_button = _button("Tous", line, func() -> void: keep(_number if _kept == 0 else 0), "Aucun ne s'efface tout seul")
	all_button.toggle_mode = true
	for button: Button in [fewer, more, all_button]:
		button.custom_minimum_size = Vector2(46 if button != all_button else 84, 46)
	number_note = _label(box)
	number_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	number_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

# --- Afficher ---

var _mode := "dark"

func use_theme(made: Theme, mode: String) -> void:
	theme = made
	_mode = mode
	_style(total, "RichTextLabel", 2.0)
	for label: Label in [note, status, number_note]:
		_style(label, "OrbNote")
	_style(number, "RichTextLabel", 1.3)
	_style(number_words, "RichTextLabel")
	for tile: Dictionary in tiles.values():
		_style(tile.words, "RichTextLabel")
		_style(tile.size, "OrbNote", 1.1)
	if is_visible_in_tree() and not found.is_empty():
		_show()

func open() -> void:
	var now := str(Instances.Players.view().get("now", "")) if examples.is_empty() else ""
	if now != _whose:
		_whose = now
		found = {}
		_show_part()
		_show_busy()
	if busy:
		return
	questions.close()
	wrong = ""
	_refused = {}
	_say("")
	_show_number()
	if not examples.is_empty():
		found = examples
		_show()
		return
	_measure()

func focus_first() -> void:
	if questions.visible:
		questions.focus_first()
		return
	var first: Button = tiles[shown_part].button
	if not first.disabled:
		first.grab_focus()
	elif save_button.is_visible_in_tree():
		save_button.grab_focus()

# La flèche, ou Échap. Faux : rien à refermer.
func back() -> bool:
	if questions.visible:
		questions.safe_button.pressed.emit()
		return true
	return sorting.back()

func busy_with() -> String:
	return _doing if busy else ""

func _say(words: String) -> void:
	status.text = words
	status.visible = not words.is_empty()

func _show_total(bytes: int, sure := true) -> void:
	total.text = Storage.total_text(bytes) + ("" if sure else "…")
	bar.value = bytes

func _show() -> void:
	_show_total(found.total)
	note.text = " ".join([NOTE] + (["Un dossier n'est pas compté : il ne se lit pas, ou il est rangé ailleurs par un lien de Windows."] if found.unsure else []))
	for part: String in tiles:
		var size: String = TrashPage.size_text(found.parts[part])
		tiles[part].size.text = size
		tiles[part].button.accessibility_name = "%s, %s" % [TILES[part][1], size]
	_show_saves()
	_show_number()
	_show_part()
	_show_busy()
	if filled.is_valid():
		filled.call()

func _show_busy() -> void:
	for part: String in tiles:
		tiles[part].button.disabled = found.is_empty()
	tiles[Storage.CACHED].button.disabled = busy or found.is_empty()
	save_button.disabled = busy
	for button: Button in saves.find_children("*", "Button", true, false):
		button.disabled = busy
	for row: Dictionary in rows.values():
		for what: String in ["bin", "all"]:
			if row.has(what):
				row[what].disabled = busy

# Une ligne : image, nom, petite ligne dessous ; parent : la liste, ou un bouton à remplir.
func _fill_row(row: Control, image: String, words: String, under: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 12)
	row.add_child(line)
	if row is Button:
		line.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 12)
		line.minimum_size_changed.connect(func() -> void: row.custom_minimum_size.y = maxf(ROW, line.get_combined_minimum_size().y + 24.0))
	line.add_child(_picture(image, 46.0))
	var column := VBoxContainer.new()
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.size_flags_vertical = SIZE_SHRINK_CENTER
	column.add_theme_constant_override("separation", 0)
	line.add_child(column)
	for each: Array in [[words, "RichTextLabel", 1.15], [under, "OrbNote", 1.0]]:
		var label := _label(column)
		label.text = each[0]
		label.visible = not each[0].is_empty()
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_style(label, each[1], each[2])
		label.set_meta("fits", true)
	return line

# La largeur où ses deux textes se lisent en entier (list_columns.gd) ; node : toute la ligne.
func _needs(node: Control, line: Control) -> float:
	var words := 0.0
	for label: Label in line.find_children("*", "Label", true, false):
		if label.has_meta("fits"):
			words = maxf(words, ListColumns.text_width(label))
	# Le contenu d'un bouton ne compte pas dans sa taille.
	return words + 2.0 + node.get_combined_minimum_size().x + (line.get_combined_minimum_size().x + 24.0 if line.get_parent() is Button else 0.0)

func _size_label(line: Node, bytes: int) -> void:
	var label := _label(line)
	label.text = TrashPage.size_text(bytes)
	label.size_flags_vertical = SIZE_SHRINK_CENTER
	_style(label, "RichTextLabel", 1.15)

# --- Les sauvegardes ---

static func date_text(date: String) -> String:
	return "%s/%s/%s à %sh%s" % [date.substr(8, 2), date.substr(5, 2), date.left(4), date.substr(11, 2), date.substr(14, 2)] if date.length() >= 16 else "Date inconnue"

func _show_saves() -> void:
	_clear(saves)
	for each: Dictionary in found.saves:
		var kind := "Zip automatique" if each.auto else ("Ancien dossier" if each.folder else "Tout sauvegarder")
		_add_save("launcher_dossier" if each.folder else "launcher_tout_sauvegarder", date_text(each.date), "%s · version du jeu %s" % [kind, each.version], each.size, each.path, ask_remove.bind(each))
	if found.aside > 0:
		_add_save("launcher_reparer", "Mis de côté par « Réparer »", "Avant de changer quelque chose", found.aside, Instances.common.get_base_dir().path_join(Instances.ASIDE), Callable())
	if not found.missing.is_empty():
		var label := _label(saves, true)
		label.text = "« %s » n'est pas là (clé USB retirée ?) : ses zips ne sont pas comptés." % found.missing.replace("/", "\\")
		_style(label, "OrbNote")

func _add_save(image: String, words: String, under: String, size: int, path: String, remove: Callable) -> void:
	var panel := PanelContainer.new()
	saves.add_child(panel)
	var line := _fill_row(panel, image, words, under)
	_size_label(line, size)
	var buttons := [["launcher_ouvrir_dossier", "Ouvrir le dossier : " + words, func() -> void: Files.show(path if DirAccess.dir_exists_absolute(path) else path.get_base_dir())]]
	if remove.is_valid():
		buttons.append([_bin_image(REAL_BIN), "Supprimer : " + words, remove])
	for each: Array in buttons:
		_icon(each[0], line, each[2], each[1])

func ask_remove(save: Dictionary) -> void:
	questions.ask("Supprimer cette sauvegarde pour toujours ?", "Celle du %s (%s). Tes mondes et tes instances ne changent pas." % [date_text(save.date), TrashPage.size_text(save.size)],
		[["Supprimer pour toujours", _remove.bind(save)]])

func _remove(save: Dictionary) -> void:
	_work("supprimer une sauvegarde", "La sauvegarde s'efface…", Storage.remove_save.bind(save.path), _tell.bind("Sauvegarde supprimée."))

func _tell(why: String, done: String) -> void:
	_say(done if why.is_empty() else why)

# --- Combien de zips automatiques garder ---

# Moins qu'avant n'efface rien maintenant : c'est dit, et le prochain zip automatique le fera.
func keep(count: int) -> void:
	var done := ZipBackup.set_kept(clampi(count, 0, MOST))
	_show_number()
	if not done:
		number_note.text = NOT_KEPT

func _show_number() -> void:
	_kept = ZipBackup.kept()
	if _kept > 0:
		_number = _kept
	number.text = str(_number) if _kept > 0 else "—"
	fewer.disabled = _kept <= 1
	more.disabled = _kept == 0 or _kept >= MOST
	all_button.set_pressed_no_signal(_kept == 0)
	# Compté avec le reste, dans le fil : le disque des zips peut dormir.
	var going := ZipBackup.going(_kept, found.get("autos", 0))
	var words := "Aucun ne s'efface tout seul." if _kept == 0 else ("Au prochain, les plus anciens en trop s'effaceront." if found.is_empty() else "")
	if going == 1:
		words = "Au prochain, le plus ancien s'effacera."
	elif going > 1:
		words = "Rien ne s'efface maintenant. Au prochain, les %d plus anciens s'effaceront." % going
	number_note.text = (words + " Ceux de « Tout sauvegarder » ne comptent pas.").strip_edges()

# --- Un clic sur une image ---

func choose(part: String) -> void:
	if part == Storage.CACHED:
		ask_cache()
		return
	shown_part = part
	_shut = {}
	sorting.change_filters(FILTERS.get(part, []))
	_show_part()
	_show_busy()
	# Remplie autrement : sur le Web, ses boutons aussi ne sont qu'à regarder.
	if filled.is_valid():
		filled.call()

static func _size_in(part: String, place: Dictionary) -> int:
	return place.worlds + place.copies + place.other if part == Storage.INSTANCES else place[part]

func _places_of(part: String) -> Array:
	var there: Array = found.places.filter(func(place: Dictionary) -> bool: return not place.path.is_empty() if part == Storage.INSTANCES else _size_in(part, place) > 0 or not place["items"][part].is_empty() or (part == Storage.WORLDS and not place["items"].get(Storage.LINKS, []).is_empty()))
	there = there.filter(func(place: Dictionary) -> bool: return not place.get("hidden", false))
	there = there.filter(func(place: Dictionary) -> bool: return not _gone.has(_key([Storage.INSTANCES, place.path])))
	there.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _size_in(part, a) > _size_in(part, b))
	return sorting.sort.order(there.map(_facts_of_place.bind(part))).map(func(at: int) -> Dictionary: return there[at])

# --- Trier et filtrer (OrbMeka Bureau 0.4, #500) : les endroits, puis ce qu'il y a dans chacun ---

func _filtering() -> bool:
	return sorting.sort.filters() > 0

func _sort_again() -> void:
	if not _filtering():
		_shut = {}
	_show_part()
	_show_busy()
	if filled.is_valid():
		filled.call()

static func _facts_of_place(place: Dictionary, part: String) -> Dictionary:
	return {"nom": place.name, "taille": _size_in(part, place), "mondes": place["items"].worlds.size() if part == Storage.INSTANCES else -1}

# Une version, un monde, un raccourci, les copies d'un monde, une copie, ou une chose de la Poubelle.
static func _facts(item: Dictionary) -> Dictionary:
	# Un monde des « Anciennes versions du jeu » a aussi « copies » : l'adresse de leur dossier, pas une liste (old_worlds.gd).
	var size: int = item.get("size", -1) if not item.get("copies") is Array else item.copies.reduce(func(sum: int, copy: Dictionary) -> int: return sum + copy.size, 0)
	return {"nom": str(item.get("name", item.get("world", item.get("version", "")))) if not item.has("date") else "", "taille": size, "version": str(item.get("version", "")), "date": _seconds(str(item.get("date", ""))), "sorte": str(item.get("kind", ""))}

# Une date écrite à l'heure de ce PC.
static func _seconds(date: String) -> int:
	return 0 if date.length() < 16 else int(Time.get_unix_time_from_datetime_string(date)) - int(Time.get_time_zone_from_system().bias) * 60

# Ce qui reste, dans l'ordre. named : ce qui les contient a le nom cherché, il n'est donc plus à chercher dans chacune.
func _in_order(items: Array, named := "") -> Array:
	var now := int(Time.get_unix_time_from_system())
	var left := items.filter(func(item: Dictionary) -> bool:
		var facts := _facts(item)
		return sorting.sort.suits(facts, now) or (not named.is_empty() and sorting.sort.suits(facts.merged({"nom": named}, true), now))) if _filtering() else items
	return sorting.sort.order(left.map(_facts)).map(func(at: int) -> Dictionary: return left[at])

# Les copies qui conviennent ; celles d'un monde dont aucune ne convient partent avec lui.
func _homes(homes: Array, place: Dictionary) -> Array:
	var there := homes.filter(func(home: Dictionary) -> bool: return not _shown_copies(home, place).is_empty())
	return sorting.sort.order(there.map(_facts)).map(func(at: int) -> Dictionary: return there[at])

func _shown_copies(home: Dictionary, place: Dictionary) -> Array:
	return _in_order(_left(home), home.world + " " + place.name)

static func _key(parts: Array) -> String:
	return "|".join(parts)

# Ce qui se lit sans rien toucher : sur le Web, ça marche aussi (windows_preview.gd).
func free_buttons() -> Array:
	return tiles.keys().filter(func(part: String) -> bool: return part != Storage.CACHED).map(func(part: String) -> Button: return tiles[part].button) + rows.values().filter(func(row: Dictionary) -> bool: return row.has("open")).map(func(row: Dictionary) -> Button: return row.open)

# Refait en gardant où l'on en était : le défilement, et le bouton choisi au clavier.
func _show_part() -> void:
	for part: String in tiles:
		tiles[part].button.set_pressed_no_signal(part == shown_part)
	var at := scroll.scroll_vertical
	var focused := []
	for key: String in rows:
		for what: String in ["open", "bin", "all"]:
			if rows[key].has(what) and rows[key][what].has_focus():
				focused = [key, what]
	saving.visible = shown_part == Storage.SAVES
	lists.visible = not saving.visible
	_tools_line.visible = lists.visible and not found.is_empty()
	sorting.visible = false
	rows = {}
	_clear(lists)
	if found.is_empty() or saving.visible:
		return
	_offer()
	if shown_part == Storage.BIN:
		_list_bin()
	else:
		for place: Dictionary in _places_of(shown_part):
			_list_place(shown_part, place)
		var hidden: Array = found.places.filter(func(place: Dictionary) -> bool: return place.get("hidden", false) and _size_in(shown_part, place) > 0)
		if not hidden.is_empty() and not _filtering():
			# Une seule ligne, sans nom : ni combien d'instances, ni lesquelles.
			_item(lists, _key([shown_part, OTHERS]), "launcher_joueurs", OTHERS, "", hidden.reduce(func(sum: int, place: Dictionary) -> int: return sum + _size_in(shown_part, place), 0), "")
	if lists.get_child_count() == 0:
		_note(lists, EMPTY if not _filtering() else "Rien ne correspond au filtre.")
	elif shown_part == Storage.VERSIONS and lists.get_child_count() > 1:
		_note(lists, "La même version du jeu à plusieurs endroits ne prend sa place qu'une fois : %s en tout." % TrashPage.size_text(found.parts[Storage.VERSIONS]))
	_keep_place(at, focused)

# Ce que la barre peut proposer, et combien de choses restent.
func _offer() -> void:
	var all := []
	var left := 0
	var now := int(Time.get_unix_time_from_system())
	if shown_part == Storage.BIN:
		all = found.bin.filter(func(item: Dictionary) -> bool: return not _gone.has(_key([Storage.BIN, item.id])))
		left = _in_order(all).size()
	else:
		for place: Dictionary in _places_of(shown_part):
			var things: Array = [place] if shown_part == Storage.INSTANCES else _things(shown_part, place)
			if shown_part == Storage.COPIES:
				for home: Dictionary in things:
					all.append_array(_left(home))
					left += _shown_copies(home, place).size()
				continue
			all.append_array(things)
			left += int(sorting.sort.suits(_facts_of_place(place, shown_part), now)) if shown_part == Storage.INSTANCES else _in_order(things, place.name).size()
	var kinds := {}
	for kind: String in KINDS if shown_part == Storage.BIN else {}:
		if all.any(func(item: Dictionary) -> bool: return item.kind == kind):
			kinds[kind] = KINDS[kind][0]
	sorting.offer(all.size(), all.map(func(item: Dictionary) -> String: return str(item.get("version", ""))) if "version" in FILTERS[shown_part] else [], kinds)
	sorting.count(left, COUNTED[shown_part][0], COUNTED[shown_part][1])

func _things(part: String, place: Dictionary) -> Array:
	return place["items"].get(part, []).filter(func(item: Dictionary) -> bool: return not _gone.has(_key_of(part, place, item)))

func _keep_place(at: int, focused: Array) -> void:
	if not is_inside_tree():
		return
	if not focused.is_empty() and rows.has(focused[0]):
		var row: Dictionary = rows[focused[0]]
		var button: Button = row.get(focused[1], row.get("open"))
		if button != null:
			button.grab_focus()
	elif not focused.is_empty():
		tiles[shown_part].button.grab_focus()
	# Une fois la liste mesurée : avant, elle est trop courte pour y revenir.
	get_tree().process_frame.connect(func() -> void: scroll.scroll_vertical = at, CONNECT_ONE_SHOT)

func _note(parent: Node, words: String) -> void:
	var label := _label(parent, true)
	label.text = words
	_style(label, "OrbNote")

# Une liste à déplier. remove : la corbeille de tout ce qu'elle contient (une instance, les copies d'un monde). Rend où mettre ses lignes ; null : repliée.
func _section(parent: Node, key: String, image: String, words: String, under: String, size: int, tip := "", remove := Callable()) -> ListColumns:
	var on: bool = opened.has(key) if not _filtering() else not _shut.has(key)
	# Repliée, elle peut être à côté d'une autre ; dépliée, elle a toute la ligne (list_columns.gd).
	var whole := VBoxContainer.new()
	whole.add_theme_constant_override("separation", 6)
	parent.add_child(whole)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	whole.add_child(line)
	var button := _button("", line, _fold.bind(key), "Replier" if on else "Déplier")
	button.theme_type_variation = "LauncherTab"
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.custom_minimum_size.y = SECTION
	button.accessibility_name = "%s, %s, %s" % [words, under, TrashPage.size_text(size)]
	var inside := _fill_row(button, image, words, under)
	var chevron := _picture("launcher_chevron_ouvert" if on else "launcher_chevron", 22.0)
	inside.add_child(chevron)
	inside.move_child(chevron, 0)
	_size_label(inside, size)
	if not on:
		whole.set_meta("needs", _needs.bind(whole, inside))
	rows[key] = {"open": button}
	if remove.is_valid():
		_bin_button(line, key, tip, remove)
	_add_wrong(whole, key)
	if not on:
		return null
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", INSIDE)
	whole.add_child(margin)
	var box := ListColumns.new()
	margin.add_child(box)
	return box

func _fold(key: String) -> void:
	var some := _shut if _filtering() else opened
	if not some.erase(key):
		some[key] = true
	_show_part()
	_show_busy()
	if filled.is_valid():
		filled.call()

# Une chose : sa taille, et sa corbeille ; why : elle ne se supprime pas, et pourquoi.
func _item(parent: Node, key: String, image: String, words: String, under: String, size: int, why: String, tip := "", remove := Callable(), bin := REAL_BIN) -> HBoxContainer:
	var panel := PanelContainer.new()
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	panel.add_child(column)
	var line := _fill_row(column, image, words, under)
	panel.set_meta("needs", _needs.bind(panel, line))
	# Un raccourci n'a pas de taille : son monde est compté là où il est.
	if size >= 0:
		_size_label(line, size)
	rows[key] = {"line": line}
	if why.is_empty() and remove.is_valid():
		_bin_button(line, key, tip, remove, bin)
	elif not why.is_empty():
		_reason(column, why, "OrbNote")
	_add_wrong(column, key)
	return line

func _bin_button(line: Node, key: String, tip: String, remove: Callable, image := REAL_BIN) -> void:
	rows[key].bin = _icon(_bin_image(image), line, remove, tip)

static func _bin_image(image: String) -> String:
	return image if MenuImages.texture(image) != null else HERE_BIN

func _icon(image: String, parent: Node, action: Callable, tip: String) -> Button:
	var button := _button("", parent, action, tip)
	button.theme_type_variation = "LauncherIcon"
	button.icon = MenuImages.texture(image)
	button.expand_icon = true
	button.custom_minimum_size = Vector2(46, 46)
	button.size_flags_vertical = SIZE_SHRINK_CENTER
	return button

func _reason(parent: Node, words: String, kind: String) -> Label:
	var label := _label(parent)
	label.text = words
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style(label, kind)
	return label

func _add_wrong(parent: Node, key: String) -> void:
	if _refused.has(key):
		var label := _reason(parent, _refused[key], "RichTextLabel")
		label.add_theme_color_override("font_color", LauncherTheme.RED[int(_mode == "light")])
		rows[key].wrong = label

static func _count(number: int, one: String, many: String) -> String:
	return "%d %s" % [number, one if number == 1 else many]

static func _image_of(place: Dictionary) -> String:
	return "launcher_anciennes" if place.path.is_empty() else ("launcher_mon_jeu" if place.name == Instances.MINE else "launcher_instance")

func _name_at(path: String) -> String:
	for place: Dictionary in found.places:
		if place.path == path:
			return place.name
	return path.get_file()

func _names_at(paths: Array) -> String:
	return ", ".join(paths.map(func(path: String) -> String: return "« %s »" % _name_at(path)))

func _list_place(part: String, place: Dictionary) -> void:
	var key := _key([part, place.path])
	var things := _things(part, place)
	if part == Storage.INSTANCES:
		if not sorting.sort.suits(_facts_of_place(place, part), int(Time.get_unix_time_from_system())):
			return
	else:
		things = _homes(things, place) if part == Storage.COPIES else _in_order(things, place.name)
	var why: String = place.why.get(part, "")
	var size := _size_in(part, place)
	match part:
		Storage.INSTANCES:
			# Celles du même nom, dans deux dossiers.
			var inside: String = place.path.trim_prefix(Instances.root + "/").get_base_dir() if Instances.on() else ""
			var words := " · ".join(["" if not examples.is_empty() or inside.is_absolute_path() else inside.replace("/", " › "), _count(place["items"].worlds.size(), "monde", "mondes"), why].filter(func(each: String) -> bool: return not each.is_empty()))
			var box := _section(lists, key, _image_of(place), place.name, words, size, "Supprimer : " + place.name, ask_instance.bind(place) if why.is_empty() else Callable())
			if box != null:
				for each: Array in [["reglage_monde", "Mondes", place.worlds], ["launcher_copier_mondes", "Copies", place.copies], ["reglage_generaux", "Réglages et le reste", place.other]]:
					if each[2] > 0:
						_item(box, _key([key, each[1]]), each[0], each[1], "", each[2], "")
		Storage.VERSIONS:
			if _filtering() and things.is_empty():
				return
			var box := _section(lists, key, _image_of(place), place.name, _count(things.size(), "version", "versions"), size)
			var launcher := _icon("launcher_fusee", rows[key].open.get_parent(), func() -> void: go.emit("launcher", place.path), "Ouvrir son launcher")
			rows[key].launcher = launcher
			for item: Dictionary in things if box != null else []:
				_version_row(box, place, item)
		Storage.WORLDS:
			var links: Array = place["items"].get(Storage.LINKS, []).filter(func(link: Dictionary) -> bool: return not _gone.has(_link_key(place, link)))
			links = _in_order(links, place.name)
			if _filtering() and things.is_empty() and links.is_empty():
				return
			var words := _count(things.size(), "monde", "mondes") + (" · " + _count(links.size(), "raccourci", "raccourcis") if not links.is_empty() else "")
			var box := _section(lists, key, _image_of(place), place.name, words, size)
			if box != null and not why.is_empty():
				_reason(box, why, "OrbNote")
			for item: Dictionary in things if box != null else []:
				var inside: String = item.inside.get_base_dir().replace("/", " › ")
				_item(box, _key_of(part, place, item), "reglage_monde", item.name, inside, item.size, item.why, ("Supprimer : " if item.get("homes", []).is_empty() else "Supprimer l'original : ") + item.name, ask_world.bind(place, item) if why.is_empty() else Callable(), WORLD_BIN)
			for link: Dictionary in links if box != null else []:
				_link_row(box, place, link, place.why.get(Storage.VERSIONS, ""))
		Storage.COPIES:
			var number: int = things.reduce(func(sum: int, home: Dictionary) -> int: return sum + _shown_copies(home, place).size(), 0)
			if _filtering() and number == 0:
				return
			var box := _section(lists, key, _image_of(place), place.name, _count(number, "copie", "copies"), size)
			if box != null and not why.is_empty():
				_reason(box, why, "OrbNote")
			for home: Dictionary in things if box != null else []:
				_list_copies(box, place, home, why)

static func _link_key(place: Dictionary, link: Dictionary) -> String:
	return _key([Storage.LINKS, place.path, link.file])

func _link_row(box: Node, place: Dictionary, link: Dictionary, why: String) -> void:
	var where: String = LINK_STATES.get(link.state, "dans « %s »" % link.where)
	var line := _item(box, _link_key(place, link), "launcher_monde_raccourci", link.name, "Raccourci · " + where, -1, why if link.why.is_empty() else link.why, "Enlever le raccourci : " + link.name, ask_link.bind(place, link), HERE_BIN)
	# La rouge, juste à côté : le vrai monde, et donc tous ses raccourcis.
	var real := _original_of(link)
	if rows[_link_key(place, link)].has("bin") and not real.is_empty():
		rows[_link_key(place, link)].all = _icon(_bin_image(WORLD_BIN), line, ask_original.bind(place, link, real), "Supprimer l'original et ses raccourcis : " + link.name)
	line.get_parent().get_parent().tooltip_text = "Son vrai monde : " + where

# {"place", "world"} : la ligne du vrai monde de ce raccourci ; {} : il n'est pas là, ou ne peut pas se supprimer.
func _original_of(link: Dictionary) -> Dictionary:
	for place: Dictionary in found.places if not str(link.get("at", "")).is_empty() else []:
		if place.path == link.at and place.why.get(Storage.WORLDS, "").is_empty():
			for world: Dictionary in place["items"].worlds:
				if world.id == link.id and world.why.is_empty() and not _gone.has(_key_of(Storage.WORLDS, place, world)):
					return {"place": place, "world": world}
	return {}

static func _key_of(part: String, place: Dictionary, item: Dictionary) -> String:
	return _key([part, place.path, item.version if part == Storage.VERSIONS else item.folder])

func _version_row(box: Node, place: Dictionary, item: Dictionary) -> void:
	var image := "launcher_version_partagee" if item.shared else "launcher_version_ici"
	if MenuImages.texture(image) == null:
		image = "launcher_tout_copier" if item.shared else "launcher_sur_pc"
	var words := ["Partagée" if item.shared else "Seulement ici" if item.also.is_empty() and not item.get("others", false) else "Une copie à part"]
	if not item.also.is_empty():
		words.append("aussi dans " + _names_at(item.also))
	if item.get("others", false):
		words.append("un autre joueur l'utilise encore")
	var key := _key_of(Storage.VERSIONS, place, item)
	var why: String = place.why.get(Storage.VERSIONS, "")
	# Encore ailleurs : seulement ici, ou de partout. Sinon, elle s'en va vraiment.
	var elsewhere: bool = not item.also.is_empty()
	var stays: bool = elsewhere or item.get("others", false)
	var line := _item(box, key, image, item.version, "Celle de cette instance" if item.mine else "", item.size, why, "Supprimer seulement ici : " + item.version if stays else "Supprimer cette version : " + item.version, ask_version.bind(place, item, false), HERE_BIN if stays else REAL_BIN)
	if elsewhere and why.is_empty():
		rows[key].all = _icon(_bin_image(REAL_BIN), line, ask_version.bind(place, item, true), "Supprimer de partout : " + item.version)
	line.get_parent().get_parent().tooltip_text = " · ".join(words)

func _left(home: Dictionary) -> Array:
	return home.copies.filter(func(copy: Dictionary) -> bool: return not _gone.has(_key([home.folder, copy.name])))

func _list_copies(box: Node, place: Dictionary, home: Dictionary, why: String) -> void:
	var copies := _shown_copies(home, place)
	if copies.is_empty():
		return
	# Un filtre en cache : la corbeille du monde n'efface que ce qui se voit, donc elle attend.
	var whole := copies.size() == _left(home).size()
	var key := _key_of(Storage.COPIES, place, home)
	var remove := func(some: Array) -> Callable: return ask_copies.bind(place, home, some) if why.is_empty() else Callable()
	var words := _count(copies.size(), "copie", "copies") + (" · monde supprimé" if home.gone else "")
	var size: int = copies.reduce(func(sum: int, copy: Dictionary) -> int: return sum + copy.size, 0)
	var inside := _section(box, key, "launcher_copier_mondes", home.world, words, size, "Supprimer toutes les copies : " + home.world, remove.call(copies) if whole else Callable())
	for copy: Dictionary in copies if inside != null else []:
		_item(inside, _key([home.folder, copy.name]), "launcher_copier_mondes", date_text(copy.date), " · ".join(["version du jeu " + copy.version, copy.why].filter(func(each: String) -> bool: return not each.is_empty() and each != "version du jeu ")), copy.size, "", "Supprimer cette copie", remove.call([copy]))

func _list_bin() -> void:
	var items: Array = found.bin.filter(func(item: Dictionary) -> bool: return not _gone.has(_key([Storage.BIN, item.id])))
	if items.is_empty():
		return
	var top := _flow(lists, HFlowContainer.ALIGNMENT_BEGIN)
	var empty := _button("Vider la Poubelle", top, ask_empty.bind(items), "Tout ce qu'elle contient s'efface pour toujours")
	empty.icon = MenuImages.texture("launcher_vider")
	var take := _button("Reprendre quelque chose", top, func() -> void: go.emit("trash", ""), "Ouvrir la Poubelle")
	take.icon = MenuImages.texture("launcher_remettre")
	for button: Button in [empty, take]:
		button.add_theme_constant_override("icon_max_width", 40)
		button.custom_minimum_size = Vector2(260, 56)
	rows[Storage.BIN] = {"bin": empty}
	# Un filtre en cache : tout vider effacerait aussi ce qui ne se voit pas.
	empty.visible = not _filtering()
	_add_wrong(lists, Storage.BIN)
	for kind: String in KINDS:
		var there := _in_order(items.filter(func(item: Dictionary) -> bool: return item.kind == kind))
		if there.is_empty():
			continue
		var box := _section(lists, _key([Storage.BIN, "", kind]), KINDS[kind][1], KINDS[kind][0], _count(there.size(), KINDS[kind][2], KINDS[kind][3]), there.reduce(func(sum: int, item: Dictionary) -> int: return sum + item.size, 0))
		for item: Dictionary in there if box != null else []:
			_item(box, _key([Storage.BIN, item.id]), KINDS[kind][1], item.name, item.from, item.size, NO_BIN if kind.is_empty() else "", "Effacer pour toujours : " + item.name, ask_erase.bind(item), WORLD_BIN if kind == "monde" else REAL_BIN)

# --- Supprimer : regardé d'abord (dans un fil), demandé, puis fait ---

# Une action de storage.gd, avec un compteur à elle, gardé jusqu'au bout.
static func _on(name: StringName, with: Array) -> Callable:
	return func() -> String: return Storage.new().callv(name, with)

# check() -> String : "" si on peut ; sinon, dit sur sa ligne, sans rien demander.
func _first(key: String, check: Callable, then: Callable) -> void:
	if busy:
		return
	_refused.erase(key)
	_work("", "", check, func(why: String) -> void:
		if not why.is_empty():
			_refuse(key, why)
		elif is_visible_in_tree():
			then.call())

func _refuse(key: String, why: String) -> void:
	_refused[key] = why
	_show_part()
	_show_busy()

# keys : ce qui quitte la liste tout de suite, sans attendre le prochain comptage.
func _delete(doing: String, words: String, job: Callable, key: String, keys: Array, done: String) -> void:
	var other: String = occupied.call()
	if not other.is_empty():
		_throwing = false
		_refuse(key, OCCUPIED % other)
		return
	_work(doing, words, job, func(why: String) -> void:
		if why.is_empty():
			for each: String in keys:
				_gone[each] = true
			_say(done)
		else:
			_refuse(key, why))

# everywhere : dans tous ses endroits, d'un coup ; jamais chez un autre joueur.
func ask_version(place: Dictionary, item: Dictionary, everywhere: bool) -> void:
	var places: Array = [place.path] + (item.also if everywhere else [])
	var stays: Array = item.also if not everywhere else []
	var words := []
	if everywhere:
		words.append("Elle part de : %s." % _names_at(places))
	elif not stays.is_empty():
		words.append("Elle reste dans : %s." % _names_at(stays))
	if item.get("others", false):
		words.append("Un autre joueur l'utilise encore : elle reste chez lui.")
	var freed: int = item.all if everywhere else item.frees
	words.append("%s de libérés." % TrashPage.size_text(freed) if freed > 0 else "Ça ne libère rien : c'est le même fichier qu'ailleurs.")
	# Elle reste ailleurs sur ce PC : le launcher la reprend de là.
	var users := places.filter(func(path: String) -> bool: return found.places.any(func(each: Dictionary) -> bool: return each.path == path and each["items"].versions.any(func(one: Dictionary) -> bool: return one.version == item.version and one.mine)))
	if not users.is_empty():
		words.append("C'est la version du jeu de %s : à retélécharger avant d'y rejouer%s." % [_names_at(users), ", si elle n'est plus ailleurs" if not stays.is_empty() else ""])
	words.append("Tes mondes restent, et elle se retélécharge.")
	questions.ask("Supprimer la version du jeu %s%s ?" % [item.version, " de partout" if everywhere else " seulement ici" if not stays.is_empty() else ""], "\n".join(words),
		[["Supprimer de partout" if everywhere else "Supprimer ici" if not stays.is_empty() else "Supprimer", _remove_version.bind(places, place, item)]], "Annuler", _bin_image(REAL_BIN if stays.is_empty() else HERE_BIN))

func ask_link(place: Dictionary, link: Dictionary) -> void:
	var key := _link_key(place, link)
	questions.ask("Enlever le raccourci « %s » ?" % link.name, "De « %s ». Seulement le raccourci : son vrai monde ne change pas." % place.name,
		[["Enlever", _delete.bind("enlever un raccourci", "Le raccourci s'enlève…", _on(&"remove_link", [place.path, link.file]), key, [key], "Raccourci enlevé.")]], "Annuler", "launcher_monde_raccourci")

# place, link : là où l'on a cliqué ; real : _original_of.
func ask_original(place: Dictionary, link: Dictionary, real: Dictionary) -> void:
	var key := _link_key(place, link)
	var world: Dictionary = real.world
	_first(key, _on(&"why_not_original", [real.place.path, world]), func() -> void:
		var keys := [key, _key_of(Storage.WORLDS, real.place, world)]
		var homes := []
		for each: Dictionary in found.places:
			for other: Dictionary in each["items"].get(Storage.LINKS, []):
				if other.at == link.at and other.id == link.id and other.why.is_empty():
					keys.append(_link_key(each, other))
					homes.append(each.path)
		questions.ask("Mettre l'original de « %s » à la Poubelle ?" % world.name, "Monde de « %s »%s : %s.\n%s\nSes raccourcis s'enlèvent aussi, dans : %s. S'il est repris de la Poubelle, ils seront à refaire." % [real.place.name, _with_copies(real.place, world), TrashPage.size_text(world.size), _days(), _names_at(homes) + (" (celui d'un autre joueur reste chez lui, sans rien ouvrir)" if "chez un autre joueur" in world.get("homes", []) else "")],
			[["À la Poubelle", _throw.bind("monde", world.name, world.size, _on(&"remove_original", [real.place.path, world]), key, keys)]], "Annuler", "launcher_depart_poubelle"))

# Les raccourcis qui mènent à ce qui s'en va.
static func _led(homes: Array) -> String:
	return "" if homes.is_empty() else "\nDes raccourcis y mènent, dans : %s. Ils restent, sans rien ouvrir." % ", ".join(homes)

func _remove_version(paths: Array, place: Dictionary, item: Dictionary) -> void:
	_delete("supprimer une version du jeu", "La version du jeu s'efface…", _on(&"remove_version", [paths, item.version]), _key_of(Storage.VERSIONS, place, item),
		paths.map(func(path: String) -> String: return _key([Storage.VERSIONS, path, item.version])), "Version du jeu %s supprimée." % item.version)

static func _days() -> String:
	var days: int = load(Storage.TRASH).days()
	return "Il y reste jusqu'à ce que tu l'effaces." if days == 0 else "Il y reste %d jours : tu peux l'y reprendre." % days

# Ses copies de sécurité s'en vont avec lui.
static func _with_copies(place: Dictionary, world: Dictionary) -> String:
	var copies := 0
	for home: Dictionary in place["items"].copies:
		copies += home.copies.size() if home.folder == world.folder else 0
	return "" if copies == 0 else ", avec " + ("sa copie" if copies == 1 else "ses %d copies" % copies)

func ask_world(place: Dictionary, world: Dictionary) -> void:
	var key := _key_of(Storage.WORLDS, place, world)
	_first(key, _on(&"why_not_world", [place.path, world]), func() -> void:
		questions.ask(("Mettre « %s » à la Poubelle ?" if world.get("homes", []).is_empty() else "Mettre l'original de « %s » à la Poubelle ?") % world.name, "Monde de « %s »%s : %s.\n%s%s" % [place.name, _with_copies(place, world), TrashPage.size_text(world.size), _days(), _led(world.get("homes", []))],
			[["À la Poubelle", _throw.bind("monde", world.name, world.size, _on(&"remove_world", [place.path, world]), key)]], "Annuler", "launcher_depart_poubelle"))

func ask_instance(place: Dictionary) -> void:
	var key := _key([Storage.INSTANCES, place.path])
	_first(key, func() -> String:
		var why := Storage.why_not_instance(place.path)
		return why if not why.is_empty() else Storage.new().why_open(place.path), func() -> void:
		questions.ask("Mettre l'instance « %s » à la Poubelle ?" % place.name, "Avec %s, ses copies et ses réglages. Ses versions du jeu s'effacent : elles se retéléchargent.\n%s%s" % [
			"son monde" if place["items"].worlds.size() == 1 else "ses %d mondes" % place["items"].worlds.size(), _days().replace("Il ", "Elle "), _led(place.get("homes", []))],
			[["À la Poubelle", _throw.bind("instance", place.name, _size_in(Storage.INSTANCES, place), _on(&"remove_instance", [place.path]), key)]], "Annuler", "launcher_depart_poubelle"))

# Vers la Poubelle, et noté pour la question en quittant.
# keys : tout ce qui quitte la liste ; [] : seulement key.
func _throw(kind: String, name: String, size: int, job: Callable, key: String, keys := []) -> void:
	if busy:
		return
	_throwing = true
	var arrived := []
	_delete("mettre « %s » à la Poubelle" % name, "« %s » va à la Poubelle…" % name, func() -> String: return Storage.noting(job, kind, name, size, arrived), key, [key] if keys.is_empty() else keys, "« %s » est dans la Poubelle." % name)
	_arrived = arrived

var _arrived := []

# Ce que devient le monde : regardé maintenant, il a pu être supprimé depuis le comptage.
func _after_copies(place: Dictionary, home: Dictionary, all: bool) -> String:
	if home.gone or (examples.is_empty() and not DirAccess.dir_exists_absolute(home.folder)):
		return " Ce monde est supprimé : il n'en resterait rien." if all else ""
	if place["items"].worlds.any(func(world: Dictionary) -> bool: return world.folder == home.folder and world.get("why", "") == Storage.DAMAGED):
		return " Attention : ce monde ne se lit pas bien, et une copie peut servir à le réparer."
	return " Le monde ne change pas."

func ask_copies(place: Dictionary, home: Dictionary, copies: Array) -> void:
	var one := copies.size() == 1
	var key := _key([home.folder, copies[0].name]) if one and opened.has(_key_of(Storage.COPIES, place, home)) else _key_of(Storage.COPIES, place, home)
	var names := copies.map(func(copy: Dictionary) -> String: return copy.name)
	var what := [place.path, home.folder, names, home.get("id", "")]
	_first(key, _on(&"why_not_copies", what), func() -> void:
		var size: int = copies.reduce(func(sum: int, copy: Dictionary) -> int: return sum + copy.size, 0)
		questions.ask("Supprimer pour toujours %s de « %s » ?" % ["cette copie" if one else "les %d copies" % copies.size(), home.world],
			"%s%s\nUne copie ne passe pas par la Poubelle.%s" % [("Celle du %s, " % date_text(copies[0].date)) if one else "", TrashPage.size_text(size) + ".", _after_copies(place, home, copies.size() == _left(home).size())],
			[["Supprimer pour toujours", _delete.bind("supprimer des copies", "Ça s'efface…", _on(&"remove_copies", what), key,
				names.map(func(name: String) -> String: return _key([home.folder, name])), "Copie supprimée." if one else "Copies supprimées.")]], "Annuler", "launcher_copier_mondes"))

func ask_erase(item: Dictionary) -> void:
	questions.ask("Effacer « %s » pour toujours ?" % item.name, "%s. Plus rien ne pourra le reprendre." % TrashPage.size_text(item.size), [["Effacer pour toujours", _erase.bind([item], _key([Storage.BIN, item.id]))]], "Annuler", "launcher_vider")

func ask_empty(items: Array) -> void:
	var some := items.filter(func(item: Dictionary) -> bool: return not item.kind.is_empty())
	questions.ask("Vider la Poubelle ?", "%s, %s : effacé pour toujours." % [_count(some.size(), "chose", "choses"), TrashPage.size_text(some.reduce(func(sum: int, item: Dictionary) -> int: return sum + item.size, 0))],
		[["Tout effacer pour toujours", _erase.bind(some, Storage.BIN)]], "Annuler", "launcher_vider")

func _erase(items: Array, key: String) -> void:
	var ids := items.map(func(item: Dictionary) -> String: return item.id)
	_delete("vider la Poubelle", "Ça s'efface…", Storage.erase.bind(ids), key, ids.map(func(id: String) -> String: return _key([Storage.BIN, id])), "Effacé pour toujours.")

# --- Quitter ---

# On quitte cette page (ou OrbMeka Bureau) : vrai, tout de suite ; faux : une question d'abord, puis then. Une seule fois, et seulement si quelque chose est allé à la Poubelle.
func leave(then: Callable) -> bool:
	if _throwing:
		_then = then
		return false
	if thrown.is_empty():
		questions.close()
		return true
	var ids := thrown.map(func(each: Dictionary) -> String: return each.id)
	var size: int = thrown.reduce(func(sum: int, each: Dictionary) -> int: return sum + each.size, 0)
	var asked := questions.visible and _then.is_valid()
	_then = then
	# Encore demandé (la croix une deuxième fois) : gardé.
	if asked or busy:
		_leave_now()
		return false
	questions.ask("Ce que tu as supprimé est dans la Poubelle (%s). La vider maintenant ?" % TrashPage.size_text(size), "Seulement ce que tu viens de supprimer ici, pour toujours. Sinon, la place se libère quand la Poubelle se vide.",
		[["Vider", func() -> void:
			# La page s'en va tout de suite ; ça finit de s'effacer derrière, même si OrbMeka Bureau se ferme (busy_with).
			_work("vider la Poubelle", "Ça s'efface…", Storage.erase.bind(ids), func(why: String) -> void:
				wrong = why
				_say(why)
				emptied.emit())
			_leave_now()]], "Garder", "launcher_depart_poubelle")
	questions.safe_button.pressed.connect(_leave_now)
	return false

func _leave_now() -> void:
	thrown = []
	questions.close()
	var then := _then
	_then = Callable()
	if then.is_valid():
		then.call()

# --- Le cache ---

func ask_cache() -> void:
	questions.ask("Vider le cache (%s) ?" % TrashPage.size_text(found.parts[Storage.CACHED]),
		"Le jeu le refait tout seul : son prochain départ sera plus long, une seule fois. Tes mondes et tes réglages ne changent pas.\nUne version du jeu d'avant la 0.1.3.3 peut s'arrêter à ce premier départ : relance-la.",
		[["Vider le cache", _empty_cache]], "Annuler", "launcher_vider")

func _empty_cache() -> void:
	if busy:
		return
	_stop_measuring()
	_storage = Storage.new()
	_work("vider le cache", "Le cache se vide…", _storage.empty_cache, _tell.bind("Cache vidé."))

# --- Dans un fil ---

func _measure() -> void:
	_stop_measuring()
	# Un neuf : celui d'avant finit peut-être encore de s'arrêter.
	_storage = Storage.new()
	var storage := _storage
	_show_total(0, false)
	_show_busy()
	_turn += 1
	var turn := _turn
	_worker = Thread.new()
	_worker.start(func() -> void:
		var seen := storage.measure(func(bytes: int) -> void: _counted.call_deferred(bytes, turn))
		_measured.call_deferred(seen, turn))

func _counted(bytes: int, turn: int) -> void:
	if turn == _turn:
		_show_total(bytes, false)

func _measured(seen: Dictionary, turn: int) -> void:
	if turn != _turn:
		return
	_worker.wait_to_finish()
	_worker = null
	found = seen
	_gone = {}
	thrown = thrown.filter(func(each: Dictionary) -> bool: return found.bin.any(func(item: Dictionary) -> bool: return item.id == each.id))
	_show()
	if get_viewport().gui_get_focus_owner() == null:
		focus_first()

# Il s'arrête au fichier suivant : presque toujours tout de suite.
func _stop_measuring() -> void:
	if _worker == null or busy:
		return
	_storage.stopping = true
	_turn += 1
	var end := Time.get_ticks_msec() + WAIT_MS
	while _worker.is_alive() and Time.get_ticks_msec() < end:
		OS.delay_msec(1)
	_late.append(_worker)
	_worker = null
	_end_late()

func _end_late(wait := false) -> void:
	for thread: Thread in _late.duplicate():
		if wait or not thread.is_alive():
			thread.wait_to_finish()
			_late.erase(thread)

func _process(_delta: float) -> void:
	if not _late.is_empty():
		_end_late()

# job() -> String : "" si tout va bien, sinon pourquoi ; done(pourquoi), ensuite, ici. doing : pour « Je finis de … » ; "" : rien d'important.
func _work(doing: String, words: String, job: Callable, done: Callable) -> void:
	if busy:
		return
	# Un comptage coupé, ou quelque chose de changé : à recompter après.
	var again := _worker != null or not doing.is_empty()
	_stop_measuring()
	busy = true
	_doing = doing
	_say(words)
	_show_busy()
	_worker = Thread.new()
	_worker.start(func() -> void: _worked.call_deferred(job.call(), done, again))

func _worked(why: String, done: Callable, again: bool) -> void:
	_worker.wait_to_finish()
	_worker = null
	busy = false
	_throwing = false
	thrown.append_array(_arrived)
	_arrived = []
	done.call(why)
	_show_busy()
	if is_visible_in_tree() and (again or found.is_empty()):
		_show_part()
		_measure()
	if _then.is_valid() and leave(_then):
		_leave_now()

# OrbMeka se ferme : une sauvegarde qui s'efface finit de s'effacer, le reste s'arrête.
func _exit_tree() -> void:
	if _worker != null:
		_storage.stopping = true
		_worker.wait_to_finish()
		_worker = null
	_end_late(true)

# --- L'exemple, sur le Web ---

static func example() -> Variant:
	var mega := 1048576
	var now := str(ProjectSettings.get_setting("application/config/version", ""))
	var here := "exemple/Mon jeu"
	var other := "exemple/Exemple"
	var version := func(number: String, size: int, also: Array, mine: bool) -> Dictionary:
		return {"version": number, "size": size * mega, "frees": 0 if not also.is_empty() else size * mega, "all": size * mega, "shared": not also.is_empty(), "also": also, "mine": mine}
	var world := func(name: String, inside: String, size: int) -> Dictionary:
		return {"id": name, "name": name, "inside": inside.path_join(name), "folder": "exemple/mondes".path_join(inside).path_join(name), "size": size * mega, "why": ""}
	var copy := func(date: String, size: int, why: String) -> Dictionary: return {"name": date, "date": date, "version": now, "why": why, "size": size * mega}
	return {"total": 1024 * mega, "parts": {Storage.VERSIONS: 610 * mega, Storage.INSTANCES: 97 * mega, Storage.WORLDS: 74 * mega, Storage.COPIES: 41 * mega, Storage.SAVES: 58 * mega, Storage.BIN: 21 * mega, Storage.CACHED: 205 * mega},
		"other": 15 * mega, "aside": 0, "missing": "", "autos": 1, "unsure": false,
		"places": [
			{"path": "", "name": Instances.MAIN, "versions": 310 * mega, "worlds": 19 * mega, "copies": 0, "cache": 205 * mega, "other": 0, "counted": true, "why": {}, "items": {
				"versions": [version.call("0.1.3.5", 104, [here], false), version.call("0.1.2.6", 103, [], false), version.call("0.1.1.3", 103, [], false)],
				"worlds": [world.call("Premier monde", "", 12), world.call("Île aux renards", "", 7)], "copies": []}},
			{"path": here, "name": Instances.MINE, "versions": 404 * mega, "worlds": 40 * mega, "copies": 30 * mega, "cache": 0, "other": mega, "counted": true, "why": {Storage.INSTANCES: Instances.INSIDE}, "items": {
				"versions": [version.call(now, 152, [other], true), version.call("0.1.3.9", 148, [], false), version.call("0.1.3.5", 104, [""], false)],
				"worlds": [world.call("Vallée du lac", "En famille", 26).merged({"homes": ["« Instance d'exemple »"]}), world.call("Petite cabane", "", 14)],
				"copies": [{"world": "Vallée du lac", "folder": "exemple/mondes/En famille/Vallée du lac", "gone": false, "copies": [copy.call("2026-12-27T18:20:00", 16, ""), copy.call("2026-12-20T10:05:00", 14, "avant de jouer dans la 0.1.3.5")]}]}},
			{"path": other, "name": "Instance d'exemple", "versions": 152 * mega, "worlds": 15 * mega, "copies": 11 * mega, "cache": 0, "other": 0, "counted": true, "why": {}, "items": {
				"links": [{"name": "Vallée du lac", "file": "exemple/raccourcis/Vallée du lac", "where": Instances.MINE, "at": here, "id": "Vallée du lac", "state": "là", "why": ""}],
				"versions": [version.call(now, 152, [here], true)], "worlds": [world.call("Course", "", 15)],
				"copies": [{"world": "Course", "folder": "exemple/mondes/Course", "gone": false, "copies": [copy.call("2026-12-24T15:40:00", 11, "")]}]}}],
		"bin": [
			{"id": "1", "kind": "monde", "name": "Monde d'exemple", "from": "Mon jeu", "size": 12 * mega},
			{"id": "2", "kind": "monde", "name": "Un autre exemple", "from": "Mon jeu", "size": 9 * mega}],
		"saves": [
			{"path": "exemple/b.zip", "date": "2026-12-27T14:05:00", "version": now, "size": 30 * mega, "auto": false, "folder": false},
			{"path": "exemple/a.zip", "date": "2026-12-20T18:30:00", "version": now, "size": 28 * mega, "auto": true, "folder": false}]}
