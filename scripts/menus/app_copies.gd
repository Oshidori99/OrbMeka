extends "res://scripts/menus/app_keyboard.gd"
# Menus du jeu (0.1.3.2, #440) : la version de chaque monde dans « Mes mondes », le monde venu d'une version plus récente (bloqué tant
# qu'une copie n'est pas faite) et la page « Copies ». Les copies elles-mêmes : scripts/world/world_copies.gd.
const Copies = preload("res://scripts/world/world_copies.gd")
# Lignes de la liste qui ne sont pas un monde à ouvrir : supprimé mais copies gardées ; terrain d'une version plus récente.
const REMOVED_ENTRY := "supprime:"
const FUTURE_ENTRY := "futur:"
# Couleur de la version : plus récente que ce jeu, la même, plus ancienne ou inconnue (thèmes sombres, thème clair).
const VERSION_COLORS := LauncherTheme.VERSION_COLORS
const VERSION_SIGNS := {"newer": "▲ ", "same": "", "older": "", "unknown": ""}

# Ligne de détails du monde choisi, sous la liste.
var world_line: RichTextLabel
var copy_button: Button
var delete_keep_button: Button
var delete_confirm_button: Button
var copies_button: Button
var worlds_folder_button: Button
# Versions affichées à droite de la liste : une par ligne, {"text", "state"} ; {} : rien. "place", pour un raccourci (#451) : l'instance du vrai monde, à gauche des versions.
var world_marks: Array = []
# La largeur des plus longues versions d'un raccourci : les noms d'instances s'arrêtent avant.
const PLACE_GAP := 24.0
var place_edge := 0.0
var world_names: Array = []
# Lignes en gris (REMOVED_ENTRY, FUTURE_ENTRY) → leur monde, noté à l'affichage de la liste (selected_place).
var special_places := {}
var copies_title: RichTextLabel
var copies_list: VBoxContainer
var copies_scroll: ScrollContainer
var copies_message: RichTextLabel
var copies_make: Button
var copies_keep: Button
var copies_clear: Button
var copies_back: Button
# Le monde dont on regarde les copies : {"list", "id" ("" : supprimé), "folder", "folder_name", "name"}.
var copied := {}
var question_message: RichTextLabel
var question_choices: VBoxContainer
var question_cancel: Button
var question_back := Callable()

func _build_copies(stack: Node) -> void:
	var page_box := _page(stack, "Copies du monde")
	pages.copies = _page_root(page_box)
	_sep(page_box, 10)
	copies_title = _text_label()
	copies_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page_box.add_child(copies_title)
	copies_scroll = ScrollContainer.new()
	copies_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	copies_scroll.follow_focus = true
	menu_reserved_heights[copies_scroll] = 400.0
	page_box.add_child(copies_scroll)
	copies_list = VBoxContainer.new()
	copies_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sep(copies_list, 6)
	copies_scroll.add_child(copies_list)
	copies_message = _text_label()
	copies_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page_box.add_child(copies_message)
	var row := HBoxContainer.new()
	_sep(row, 8)
	page_box.add_child(row)
	copies_make = _button("💾 Faire une copie", row, func() -> void: ask_copy(copied, "", show_copies))
	copies_make.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copies_keep = _button("Garder les 3 dernières", row, func() -> void: ask_remove_copies(Copies.MANY, show_copies))
	copies_clear = _icon_button("🗑️", "Supprimer toutes les copies", row, func() -> void: ask_remove_copies(0, show_copies))
	_icon_button("📂", "Ouvrir le dossier des copies", row, open_copies_folder).visible = not OS.has_feature("web")
	copies_back = _button("Retour", page_box, func() -> void: show_page("worlds"))
	# Une question claire, des boutons, et « Annuler » par défaut.
	var question := _page(stack, "Attention")
	pages.copies_question = _page_root(question)
	question_message = _text_label()
	question_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	question.add_child(question_message)
	question_choices = VBoxContainer.new()
	_sep(question_choices, 8)
	question.add_child(question_choices)
	question_cancel = _button("Annuler", question, leave_question)

# choices : [[texte, action]] ; back : où revenir en annulant.
func ask_question(words: String, choices: Array, back: Callable) -> void:
	question_message.text = words
	question_back = back
	for child in question_choices.get_children():
		question_choices.remove_child(child)
		child.queue_free()
	for choice: Array in choices:
		_button(choice[0], question_choices, choice[1])
	show_page("copies_question")

func leave_question() -> void:
	question_back.call()

# --- La version de chaque monde ---

static func version_text(version: String) -> String:
	return "version inconnue" if version.is_empty() else version

func version_color(state: String) -> Color:
	return VERSION_COLORS[state][1 if settings.theme() == "light" else 0]

# 0.1.3.3 (demande de l'utilisateur) : « version de création → version la plus récente » ; un seul numéro si c'est la même.
static func versions_text(version: String, made: String, state: String) -> String:
	var newest: String = VERSION_SIGNS[state] + version_text(version)
	return newest if version.is_empty() or made == version else "%s → %s" % [made if not made.is_empty() else "inconnue", newest]

# 0.1.3.4 (demande de l'utilisateur) : la version du jeu d'où vient un monde qui ne peut pas s'ouvrir ici ("" : pas notée, ou pas plus récente).
static func newer_version(folder: String) -> String:
	var version: String = Copies.WorldMetadata.world_version(Copies.WorldMetadata.read_stats(folder))
	return version if Copies.WorldMetadata.compared(version) == "newer" else ""

static func newer_text(folder: String) -> String:
	var version := newer_version(folder)
	var from := "d'une version du jeu plus récente que celle-ci" if version.is_empty() else "de la version du jeu %s, plus récente que celle-ci" % version
	return "Ce monde vient %s (%s) : il ne peut pas s'ouvrir ici. Il est gardé intact." % [from, Copies.WorldMetadata.game_version()]

func add_mark(version: String, words := "", made := "") -> void:
	var state := Copies.WorldMetadata.compared(version)
	world_marks.append({"text": words if not words.is_empty() else versions_text(version, made, state), "state": state})

# Un nom trop long laisse la place à sa version ; le nom entier au survol.
func fit_world_names() -> void:
	if world_list.size.x < 200.0 or world_marks.size() != world_list.item_count:
		return
	var font := world_list.get_theme_font("font")
	var font_size := world_list.get_theme_font_size("font_size")
	var wide := func(text: String) -> float: return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	place_edge = world_marks.reduce(func(most: float, mark: Dictionary) -> float: return maxf(most, wide.call(mark.text)) if mark.has("place") else most, 0.0)
	for index in range(world_list.item_count):
		var mark: Dictionary = world_marks[index]
		var taken: float = 0.0 if mark.is_empty() else (place_edge + PLACE_GAP + wide.call(mark.place) if mark.has("place") else wide.call(mark.text))
		var room := world_list.size.x - 70.0 - (0.0 if world_list.get_item_icon(index) == null else world_list.fixed_icon_size.x + 6.0) - taken
		var name: String = world_names[index]
		if font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > room:
			while name.length() > 3 and font.get_string_size(name + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > room:
				name = name.left(-1)
			name = name.strip_edges() + "…"
		if world_list.get_item_text(index) != name:
			world_list.set_item_text(index, name)

# « 24/12/2026 à 18h05 » à partir de « 2026-12-24T18:05:00 ».
static func short_date(date: String) -> String:
	return "%s/%s/%s à %sh%s" % [date.substr(8, 2), date.substr(5, 2), date.left(4), date.substr(11, 2), date.substr(14, 2)] if date.length() >= 16 else "date inconnue"

static func copies_text(count: int) -> String:
	return "aucune copie" if count == 0 else ("1 copie" if count == 1 else "%d copies" % count)

func world_line_text(place: Dictionary) -> String:
	if place.is_empty():
		return ""
	var count := Copies.count(place.folder)
	if place.id.is_empty():
		return "Monde supprimé, %s : « Copies » pour le reprendre." % ("sa copie est gardée" if count == 1 else "ses %d copies sont gardées" % count)
	var stats := Copies.WorldMetadata.read_stats(place.folder)
	var made := str(stats.get("version_creation", ""))
	var opened := str(stats.get("derniere_ouverture", ""))
	var words := "Créé avec la %s" % made if not made.is_empty() else "Version de création inconnue"
	words += " · ouvert le %s avec la %s" % [short_date(opened), str(stats.get("version_ouverture", "?"))] if not opened.is_empty() else ""
	words += " · " + copies_text(count)
	if place.get("future", false):
		return newer_text(place.folder) + "\n" + words
	if Copies.WorldMetadata.compared(Copies.WorldMetadata.world_version(stats)) == "newer":
		return "Déjà ouvert avec la %s, plus récente que ce jeu (%s).\n" % [Copies.WorldMetadata.world_version(stats), Copies.WorldMetadata.game_version()] + words
	return words

# --- Le monde choisi dans la liste, supprimé ou futur compris ---

func selected_place() -> Dictionary:
	var entry := _selected_entry()
	if entry.is_empty() or entry.begins_with(FOLDER_ENTRY) or entry == UP_ENTRY:
		return {}
	if entry.begins_with(REMOVED_ENTRY):
		# Ses copies ont pu être effacées à la main depuis l'affichage de la liste : il n'y a alors plus rien à reprendre.
		var place: Dictionary = special_places.get(entry, {})
		return {} if place.is_empty() or Copies.count(place.folder) == 0 else place
	return special_places.get(entry, {}) if entry.begins_with(FUTURE_ENTRY) else place_of(entry)

func place_of(id: String) -> Dictionary:
	var shelf := _shelves()
	var list: String = shelf.list_of(id)
	if list.is_empty():
		return {}
	var item: Dictionary = shelf.catalogs[list].find_world(id)
	return {"list": list, "id": id, "folder": shelf.catalogs[list].world_folder(id), "folder_name": str(item.get("folder", id)), "name": item.name}

# De vrais dossiers : un autre monde a pu prendre sa place dans l'explorateur pendant la question (app_folders.gd).
func still_there(_place: Dictionary) -> bool:
	return true

# --- Faire une copie ---

func worlds_index() -> String:
	return _shelves().catalogs.default.storage_path

# « Faire une copie » du menu des mondes : le message arrive sous la liste.
func copy_selected_world() -> void:
	var place := selected_place()
	if place.is_empty() or place.id.is_empty():
		return
	var entry := _selected_entry()
	ask_copy(place, "", func() -> void: _show_worlds(entry, copies_message.text))

# Copie d'un monde, puis « then » ; dès 3 copies, on demande d'abord. always : même s'il n'a pas changé depuis sa dernière copie.
func ask_copy(place: Dictionary, why: String, then: Callable) -> void:
	copies_message.text = ""
	var found := Copies.same(place.folder)
	if not found.is_empty():
		copies_message.text = "« %s » n'a pas changé depuis sa copie « %s » : pas besoin d'une autre." % [place.name, found]
		then.call()
		return
	var count := Copies.count(place.folder)
	if count < Copies.MANY:
		_copy_now(place, why, 0, then)
		return
	var back := _where_from()
	ask_question("« %s » a déjà %d copies (%s en tout).\nTout garder, ou supprimer les plus anciennes ?" % [place.name, count, Catalog.Store.size_text(Copies.size(place.folder))], [
		["Tout garder, et faire la copie", func() -> void: _copy_now(place, why, 0, then)],
		["Faire la copie, et ne garder que les %d dernières" % Copies.MANY, func() -> void:
			ask_question("« %s » : les %d copies les plus anciennes seront supprimées pour toujours.\nLe monde lui-même ne change pas." % [place.name, count + 1 - Copies.MANY], [["🗑️ Confirmer", func() -> void: _copy_now(place, why, Copies.MANY, then)]], back)],
	], back)

# La page d'où vient la question : « Copies », ou la liste des mondes.
func _where_from() -> Callable:
	return show_copies if page == "copies" else func() -> void: show_page("worlds")

func _copy_now(place: Dictionary, why: String, kept: int, then: Callable) -> void:
	if not still_there(place):
		return
	var made := Copies.make(place.folder, Copies.find(worlds_index(), place.id).get("item", {}), why)
	if made.is_empty():
		if not leaves_visit(Copies.last_error):
			show_page("worlds")
			list_message.text = Copies.last_error
		return
	var removed := Copies.keep_last(place.folder, kept) if kept > 0 else 0
	copies_message.text = "Copie de « %s » faite : %s.%s" % [place.name, made, "" if removed == 0 else " Copies supprimées : %d." % removed]
	then.call()

# --- La page « Copies » ---

func open_copies() -> void:
	copied = selected_place()
	if copied.is_empty():
		return
	copies_message.text = ""
	show_copies()

func show_copies() -> void:
	for child in copies_list.get_children():
		copies_list.remove_child(child)
		child.queue_free()
	var copies := Copies.list(copied.folder)
	var gone: bool = copied.id.is_empty()
	# Déjà mesurées par Copies.list : leur dossier n'est pas relu en entier une deuxième fois.
	var size := 0
	for copy: Dictionary in copies:
		size += copy.size
	copies_title.text = "« %s »%s : %s%s" % [copied.name, " (supprimé)" if gone else "", copies_text(copies.size()), "" if copies.is_empty() else ", " + Catalog.Store.size_text(size)]
	for copy: Dictionary in copies:
		var row := HBoxContainer.new()
		_sep(row, 8)
		copies_list.add_child(row)
		var words := _text_label()
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		words.append_text("")
		words.add_text(short_date(copy.date) if not copy.date.is_empty() else copy.name)
		words.add_text(" · ")
		words.push_color(version_color(Copies.WorldMetadata.compared(copy.version)))
		words.add_text(version_text(copy.version))
		words.pop()
		words.add_text(" · " + Catalog.Store.size_text(copy.size) + ("" if copy.why.is_empty() else "\n" + copy.why))
		row.add_child(words)
		_button("Reprendre", row, ask_restore.bind(copy)).tooltip_text = "Le monde redevient cette copie"
		_icon_button("🗑️", "Supprimer cette copie", row, ask_remove_copy.bind(copy))
	copies_make.visible = not gone
	copies_keep.disabled = copies.size() <= Copies.MANY
	copies_clear.disabled = copies.is_empty()
	show_page("copies")

func ask_restore(copy: Dictionary) -> void:
	var gone: bool = copied.id.is_empty()
	ask_question("Reprendre « %s » du %s (%s) ?\n%s" % [copied.name, short_date(copy.date), version_text(copy.version), "Le monde revient dans sa liste." if gone else "Le monde d'aujourd'hui est d'abord gardé en copie : rien n'est perdu."], [
		["Reprendre cette copie", func() -> void: restore_copy(copy.name)]], show_copies)

func restore_copy(name: String) -> void:
	var id: String = copied.id
	var ok := false
	if id.is_empty():
		id = Copies.revive(worlds_index(), copied.list, copied.folder_name, name)
		ok = not id.is_empty()
	else:
		ok = Copies.restore(worlds_index(), id, name)
	var said := "« %s » est revenu à la copie « %s »." % [copied.name, name] if ok else Copies.last_error
	if not real_folders:
		reload_worlds()
	_show_worlds(id, said, ok)

# La liste des mondes, cette ligne choisie, et ce message dessous. follow : dans de vrais dossiers, celui où est ce monde s'ouvre (app_folders.gd).
func _show_worlds(chosen: String, words := "", _follow := false) -> void:
	show_page("worlds")
	refresh_world_list(chosen)
	if not words.is_empty():
		list_message.text = words

func ask_remove_copy(copy: Dictionary) -> void:
	ask_question("Supprimer pour toujours la copie de « %s » du %s ?\n%s" % [copied.name, short_date(copy.date), _after_removal(1)], [
		["🗑️ Confirmer", func() -> void:
			if not still_there(copied):
				return
			var gone := Copies.remove(copied.folder, copy.name)
			copies_message.text = "Copie supprimée." if gone else "Cette copie n'a pas pu être supprimée en entier : un autre programme l'utilise peut-être. Réessayer."
			_after_copies_removed()]], show_copies)

# kept : combien de copies garder (0 : aucune).
func ask_remove_copies(kept: int, back: Callable) -> void:
	var count := Copies.count(copied.folder) - kept
	if count <= 0:
		return
	ask_question("Supprimer pour toujours %s de « %s » ?\n%s" % ["les %d copies les plus anciennes" % count if kept > 0 else ("la copie" if count == 1 else "les %d copies" % count), copied.name, _after_removal(count)], [
		["🗑️ Confirmer", func() -> void:
			if not still_there(copied):
				return
			copies_message.text = "Copies supprimées : %d." % Copies.keep_last(copied.folder, kept)
			_after_copies_removed()]], back)

func _after_removal(count: int) -> String:
	if not copied.id.is_empty():
		return "Le monde lui-même ne change pas."
	return "Ce monde est déjà supprimé : il n'en restera rien." if Copies.count(copied.folder) <= count else "Il en restera pour le reprendre."

# Un monde supprimé qui n'a plus aucune copie : son dossier vide s'en va avec elles. Ce que le joueur y a mis reste, et le dossier avec.
func _after_copies_removed() -> void:
	if copied.id.is_empty() and Copies.count(copied.folder) == 0:
		# Ce que le jeu y a laissé d'abord : dans de vrais dossiers, la note qui dit de quel monde elles étaient.
		Copies.keep_last(copied.folder, 0)
		if WorldShelves.Folders.names_in(copied.folder).is_empty() and WorldShelves.Folders.names_in(copied.folder, true).is_empty():
			Catalog.Store.delete_folder(copied.folder)
		show_page("worlds")
		return
	show_copies()

func open_copies_folder() -> void:
	var path: String = Copies.home(copied.folder)
	WorldShelves.Folders.Files.show(path if DirAccess.dir_exists_absolute(path) else copied.folder)

# Le dossier, sur le PC, des mondes de la liste affichée.
func worlds_folder() -> String:
	return _shelves().catalogs[world_list_name].worlds_root

func open_worlds_folder() -> void:
	var path := worlds_folder()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	WorldShelves.Folders.Files.show(path)

# --- Un monde venu d'une version plus récente ---

func is_newer_world(id: String) -> bool:
	return Copies.WorldMetadata.compared(Copies.WorldMetadata.world_version(Copies.WorldMetadata.read_stats(place_of(id).get("folder", "")))) == "newer"

func warn_newer_world(id: String) -> void:
	var place := place_of(id)
	var version := Copies.WorldMetadata.world_version(Copies.WorldMetadata.read_stats(place.folder))
	var here := Copies.WorldMetadata.game_version()
	ask_question("« %s » vient d'une version plus récente du jeu.\nCe monde : %s · ce jeu : %s\n\nEn l'ouvrant ici, tout ce que la %s ne connaît pas (objets, réglages…) sera perdu dans ce monde. Mieux vaut le jouer avec la %s ou une plus récente.\n\nUne copie est faite avant de l'ouvrir." % [place.name, version, here, here, version], [
		["Faire une copie, puis ouvrir quand même", func() -> void: ask_copy(place, "avant de l'ouvrir dans la " + here, func() -> void: open_world_loading(id))]],
		func() -> void: show_page("worlds"))

# Les listes relues sur le disque : une copie reprise, ou une autre version du jeu y a joué (0.1.3.2 ; avant, le jeu gardait son
# ancienne liste et l'écrivait par-dessus : un monde créé là-bas en disparaissait).
func reload_worlds() -> void:
	if is_instance_valid(active_world):
		return
	var list := world_list_name
	var folder := world_subfolder
	var old := _shelves()
	catalog = WorldShelves.open(worlds_index())
	# Les anciennes listes se tenaient l'une l'autre : séparées, elles s'effacent de la mémoire.
	for each: RefCounted in old.catalogs.values():
		each.siblings = []
	shelves = null
	_shelves()
	world_list_name = list
	world_subfolder = folder
	if page == "worlds":
		refresh_world_list()

# Définies plus loin (app.gd).
func refresh_world_list(_preferred_id := "") -> void:
	pass

func _selected_entry() -> String:
	return ""

func open_world_loading(_id: String) -> void:
	pass
