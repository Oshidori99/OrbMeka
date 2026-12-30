extends "res://scripts/menus/settings/settings_sound.gd"
# Paramètres → Vidéo → Qualité : les qualités du joueur (0.1.4, #488), à la suite des préréglages, dans la même liste ; leurs fichiers : video_qualities.gd.
# Mêmes gestes que les pinceaux (brush_menu.gd) : un clic sur un dossier le sélectionne et l'ouvre, un de plus le ferme ; renommer, ranger et supprimer
# s'occupent du dossier sélectionné, sinon de la qualité choisie. Un réglage changé à la main ne s'enregistre jamais tout seul dans une qualité : elle est
# « modifiée », et un bouton propose de l'y enregistrer.
const Qualities = preload("res://scripts/menus/video_qualities.gd")
const QUALITY_PAGE := "Qualité"
const QUALITY_IMAGE := 24.0
# Ce qui tient sur un bouton ; le nom entier : au survol.
const QUALITY_NAME_SHOWN := 24

var qualities: RefCounted
# Le dossier ouvert, et celui qui est sélectionné (« » : aucun).
var quality_folder := ""
var quality_held := ""
# Ce qu'on est en train de faire : « nouvelle », « renommer », « dossier » (un nom à écrire), « ranger », « supprimer » (une question) ou « ».
var quality_doing := ""
# Un dossier est créé pour y ranger ce qui est choisi.
var _quality_putting := false
var quality_field: LineEdit
var quality_flow: HFlowContainer
# « d:adresse » (un dossier), « q:adresse » (une qualité), « r:adresse » (où ranger) → son bouton.
var quality_buttons: Dictionary = {}
var quality_tools: Dictionary = {}
var quality_save_row: HBoxContainer
var quality_save_button: Button
var quality_question: VBoxContainer
var _quality_extra: Array[Control] = []

func _build_qualities() -> void:
	qualities = Qualities.new(settings.qualities_path())
	settings_pages.video[QUALITY_PAGE].opened = _open_qualities
	quality_flow = choice_buttons.quality.balanced.get_parent()
	# Presque toute la largeur : il peut y en avoir beaucoup.
	quality_flow.size_flags_stretch_ratio = 4.0
	setting_resets.quality.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var line: Control = quality_flow.get_parent()
	var box := VBoxContainer.new()
	_sep(box, 8)
	line.get_parent().add_child(box)
	line.get_parent().move_child(box, line.get_index() + 1)
	quality_save_row = HBoxContainer.new()
	_sep(quality_save_row, 10)
	box.add_child(quality_save_row)
	_explanation(quality_save_row, "")
	var note: Control = quality_save_row.get_child(0)
	note.theme_type_variation = "OrbNote"
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	quality_save_button = _button("", quality_save_row, save_quality)
	quality_save_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_min_size(quality_save_button, Vector2(300, 0))
	_quality_icon(quality_save_button, "qualite_enregistrer")
	var bar := HFlowContainer.new()
	bar.alignment = FlowContainer.ALIGNMENT_END
	box.add_child(bar)
	_quality_tool("nouvelle", "qualite_nouvelle", bar, _ask_quality.bind("nouvelle"))
	_quality_tool("renommer", "pinceau_renommer", bar, _ask_quality.bind("renommer"))
	_quality_tool("ranger", "qualite_dossier", bar, _ask_quality.bind("ranger"))
	_quality_tool("dossier", "pinceau_dossier_plus", bar, _ask_quality.bind("dossier"))
	_quality_tool("ouvrir", "launcher_ouvrir_dossier", bar, _show_quality_files)
	_quality_tool("supprimer", "launcher_corbeille", bar, _ask_quality.bind("supprimer"))
	quality_tools.ouvrir.visible = not OS.has_feature("web")
	quality_question = VBoxContainer.new()
	_sep(quality_question, 8)
	box.add_child(quality_question)
	var asked := _text_label()
	asked.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quality_question.add_child(asked)
	var answers := HFlowContainer.new()
	answers.alignment = FlowContainer.ALIGNMENT_END
	quality_question.add_child(answers)
	_quality_icon(_button("Supprimer", answers, delete_quality), "launcher_corbeille")
	_button("Annuler", answers, _stop_quality)
	_refresh_named()

func _quality_icon(button: Button, image: String) -> void:
	button.icon = MenuImages.texture(image)
	button.add_theme_constant_override("icon_max_width", roundi(QUALITY_IMAGE * _element_scale()))
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func _quality_tool(id: String, image: String, parent: Node, action: Callable) -> void:
	var button := _button("", parent, action)
	_quality_icon(button, image)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_min_size(button, Vector2(48, 0))
	quality_tools[id] = button

# --- La liste ---

# La page s'ouvre : les fichiers sont relus (une qualité copiée à la main est là), et le dossier de celle qui est choisie s'ouvre.
func _open_qualities() -> void:
	quality_doing = ""
	quality_held = ""
	qualities.read_all()
	quality_folder = qualities.find(settings.named_shown()).get("folder", "")
	_show_qualities()
	_tell_aside()

func _tell_aside() -> void:
	if not qualities.aside.is_empty():
		settings_message.text = "Illisible, mise de côté dans son dossier : « %s »." % " », « ".join(qualities.aside)

# Le joueur revient de l'explorateur.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_IN and qualities != null and quality_doing.is_empty() and quality_flow.is_visible_in_tree():
		qualities.read_all()
		_show_qualities()
		_tell_aside()

# La ligne refaite, après chaque geste ; focus : le bouton à garder choisi au clavier.
func _show_qualities(focus := "") -> void:
	# « Qualité d'affichage » : jamais un mot coupé en deux (très grand texte).
	var label: RichTextLabel = quality_flow.get_parent().get_child(0)
	label.custom_minimum_size.x = ceilf(Array(label.text.split(" ")).map(func(word: String) -> float: return label.get_theme_font("normal_font").get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("normal_font_size")).x).max()) + 1.0
	for each in _quality_extra:
		for node: Node in [each] + each.find_children("*", "Control", true, false):
			scaled_sizes.erase(node)
		quality_flow.remove_child(each)
		each.queue_free()
	_quality_extra.clear()
	quality_buttons.clear()
	quality_field = null
	if not quality_folder in qualities.folders:
		quality_folder = ""
	if not quality_held in qualities.folders:
		quality_held = ""
	if quality_doing == "ranger":
		_show_places()
	else:
		_show_list()
	_refresh_named()
	if quality_field != null:
		quality_field.grab_focus()
		quality_field.select_all()
		_bring_quality(quality_field)
	elif quality_doing == "supprimer":
		quality_question.get_child(1).get_child(1).grab_focus()
		_bring_quality(quality_question)
	elif quality_doing == "ranger" and not quality_buttons.is_empty():
		_bring_quality(quality_buttons.values()[0])
	elif quality_buttons.has(focus):
		quality_buttons[focus].grab_focus()
		_bring_quality(quality_buttons[focus])
	elif quality_tools.has(focus) and not quality_tools[focus].disabled:
		quality_tools[focus].grab_focus()
	_queue_fit()

# La page va jusqu'à ce qui vient de s'ouvrir, une fois les lignes placées (petite fenêtre, très grand texte).
func _bring_quality(what: Control) -> void:
	for i in 2:
		await get_tree().process_frame
	if is_instance_valid(what) and what.is_visible_in_tree():
		settings_scroll.ensure_control_visible(what)

static func _quality_way(path: String) -> String:
	return path.replace("/", " / ")

func _show_list() -> void:
	var renaming := quality_doing == "renommer"
	if not quality_folder.is_empty():
		if renaming and quality_held == quality_folder:
			_quality_name(quality_folder.get_file())
		else:
			_quality_button("d:" + quality_folder, "qualite_dossier_sortir", quality_folder.get_file(), ("Fermer « %s »" if quality_held == quality_folder else "Sélectionner « %s »") % _quality_way(quality_folder), _leave_quality_folder)
	for each: String in qualities.folders_in(quality_folder):
		if renaming and quality_held == each:
			_quality_name(each.get_file())
			continue
		var many: int = qualities.count_in(each)
		_quality_button("d:" + each, "qualite_dossier", each.get_file(), "Ouvrir « %s » · %s" % [each.get_file(), "vide" if many == 0 else ("1 qualité" if many == 1 else "%d qualités" % many)], _enter_quality_folder.bind(each), " (%d)" % many if many > 0 else "")
	if quality_doing == "dossier":
		_quality_name(qualities.free_name(quality_folder, "Dossier", true))
	for entry: Dictionary in qualities.inside(quality_folder):
		if renaming and quality_held.is_empty() and entry.path == settings.named_shown():
			_quality_name(entry.name)
			continue
		_quality_button("q:" + entry.path, "qualite_perso", entry.name, "« %s » : %s" % [entry.name, Qualities.HELD if entry.held else "une de tes qualités"], take_quality.bind(entry.path))
	if quality_doing == "nouvelle":
		_quality_name(qualities.free_name(quality_folder, "Ma qualité"))

# Où ranger ce qui est choisi : hors des dossiers (« »), ou dans l'un d'eux ; jamais un dossier dans lui-même.
func _quality_places() -> Array[String]:
	var what := _quality_target()
	var places: Array[String] = []
	if not what.get_base_dir().is_empty():
		places.append("")
	for each: String in qualities.folders:
		if each != what.get_base_dir() and (quality_held.is_empty() or not (each + "/").begins_with(quality_held + "/")):
			places.append(each)
	return places

func _show_places() -> void:
	for each in _quality_places():
		if each.is_empty():
			_quality_button("r:", "qualite_dossier_sortir", "Aucun dossier", "Hors des dossiers", put_quality.bind(""))
		else:
			_quality_button("r:" + each, "qualite_dossier", _quality_way(each), "Ranger dans « %s »" % _quality_way(each), put_quality.bind(each))

static func _quality_short(name: String) -> String:
	var short: String = Qualities.Files.short(name, QUALITY_NAME_SHOWN)
	return name if short == name else short.strip_edges() + "…"

func _quality_button(id: String, image: String, name: String, tip: String, action: Callable, after := "") -> void:
	var button := _button(_quality_short(name) + after, quality_flow, action)
	button.theme_type_variation = "OrbTab"
	button.toggle_mode = true
	button.tooltip_text = tip
	button.set_meta("words", button.text)
	_quality_icon(button, image)
	quality_buttons[id] = button
	_quality_extra.append(button)

# Le nom s'écrit à sa place dans la liste : Entrée le garde, Échap l'oublie.
func _quality_name(text: String) -> void:
	var box := HBoxContainer.new()
	quality_flow.add_child(box)
	_quality_extra.append(box)
	quality_field = LineEdit.new()
	quality_field.text = text
	quality_field.max_length = Qualities.NAME_MAX
	_min_size(quality_field, Vector2(210, 40))
	box.add_child(quality_field)
	quality_field.text_submitted.connect(func(_text: String) -> void: commit_quality_name())
	var keep := _button("OK", box, commit_quality_name)
	keep.tooltip_text = "Garder ce nom (Entrée)"

# Ce qui est choisi, modifié ou possible : à chaque réglage changé, donc rien n'est relu ni refait ici.
func _refresh_named() -> void:
	if quality_question == null:
		return
	var chosen: String = settings.named_shown()
	var shown: String = settings.preset_shown()
	for option: String in choice_buttons.quality:
		choice_buttons.quality[option].set_pressed_no_signal(option == shown)
	var entry: Dictionary = qualities.find(chosen)
	var modified := quality_modified()
	for id: String in quality_buttons:
		var button: Button = quality_buttons[id]
		var mine: bool = not chosen.is_empty() and id == "q:" + chosen
		button.set_pressed_no_signal(mine if quality_held.is_empty() else id == "d:" + quality_held)
		var words: String = button.get_meta("words") + (" · modifiée" if mine and modified else "")
		if button.text != words:
			button.text = words
	var away: bool = not entry.is_empty() and entry.folder != quality_folder
	quality_save_row.visible = modified or away
	quality_save_button.visible = modified
	if quality_save_row.visible:
		var where: String = ", dans « %s »" % _quality_way(entry.folder) if away and not entry.folder.is_empty() else ""
		quality_save_row.get_child(0).text = ("« %s »%s : modifiée, pas encore enregistrée." if modified else "Choisie : « %s »%s.") % [entry.name, where]
		quality_save_button.text = "Enregistrer dans « %s »" % _quality_short(entry.name)
	var target := _quality_target()
	var what := "le dossier « %s »" % quality_held.get_file() if not quality_held.is_empty() else "« %s »" % entry.get("name", "")
	var none := " : choisis d'abord une de tes qualités, ou un dossier"
	var here := "" if quality_folder.is_empty() else ", dans « %s »" % quality_folder.get_file()
	_quality_tip("nouvelle", "Nouvelle qualité, avec les réglages du moment" + here, false)
	_quality_tip("renommer", "Renommer " + what if not target.is_empty() else "Renommer" + none, target.is_empty())
	_quality_tip("ranger", "Ranger %s dans un dossier" % what if not target.is_empty() else "Ranger" + none, target.is_empty())
	_quality_tip("dossier", "Nouveau dossier" + here, false)
	_quality_tip("ouvrir", "Voir ces fichiers dans l'explorateur", false)
	_quality_tip("supprimer", "Supprimer " + what if not target.is_empty() else "Supprimer" + none, target.is_empty())
	quality_question.visible = quality_doing == "supprimer" and not target.is_empty()

func _quality_tip(id: String, tip: String, off: bool) -> void:
	var button: Button = quality_tools[id]
	button.disabled = off
	button.tooltip_text = tip
	button.accessibility_name = tip

# Le dossier sélectionné, sinon la qualité choisie si on la voit ; « » : rien.
func _quality_target() -> String:
	if not quality_held.is_empty():
		return quality_held
	var entry: Dictionary = qualities.find(settings.named_shown())
	return entry.path if not entry.is_empty() and entry.folder == quality_folder else ""

# Un de ses réglages n'est plus ce que dit son fichier.
func quality_modified() -> bool:
	var entry: Dictionary = qualities.find(settings.named_shown())
	return not entry.is_empty() and not entry.held and not UserSettings.same_quality(entry.values, settings.quality_now())

# --- Les gestes ---

func _enter_quality_folder(path: String) -> void:
	quality_doing = ""
	quality_folder = path
	quality_held = path
	_show_qualities("d:" + path)

func _leave_quality_folder() -> void:
	quality_doing = ""
	var was := quality_folder
	if quality_held == quality_folder:
		quality_folder = quality_folder.get_base_dir()
	else:
		quality_held = quality_folder
	_show_qualities("d:" + was)

# Déjà choisie, mais modifiée : elle redevient ce que dit son fichier. Un dossier était sélectionné : elle reprend seulement sa place.
func take_quality(path: String) -> void:
	quality_doing = ""
	var back: bool = path == settings.named_shown() and not quality_held.is_empty()
	quality_held = ""
	if back:
		_show_qualities("q:" + path)
		return
	var entry: Dictionary = qualities.load_one(path)
	var why: String = qualities.last_error
	if not entry.is_empty():
		why = "" if settings.choose_named(path, entry.values) else settings.last_error
	qualities.read_all()
	_show_qualities("q:" + path)
	if why.is_empty():
		_settings_changed()
	else:
		settings_message.text = why

func _ask_quality(what: String) -> void:
	# Le même bouton une deuxième fois : on arrête.
	if quality_doing == what:
		_stop_quality()
		return
	_quality_putting = false
	quality_doing = what
	settings_message.text = ""
	if what == "ranger" and _quality_places().is_empty():
		# Aucun dossier où ranger : en faire un d'abord.
		_quality_putting = true
		quality_doing = "dossier"
	elif what == "supprimer":
		quality_question.get_child(0).text = _quality_words()
	_show_qualities()

func _quality_words() -> String:
	if quality_held.is_empty():
		return "Supprimer « %s » ?\n%s" % [qualities.find(_quality_target()).get("name", ""), qualities.question()]
	var above := quality_held.get_base_dir()
	return "Supprimer le dossier « %s » ?\nAucune qualité n'est supprimée : ce qu'il contient passe %s." % [quality_held.get_file(), "hors des dossiers" if above.is_empty() else "dans « %s »" % above.get_file()]

func _stop_quality() -> void:
	var was := quality_doing
	quality_doing = ""
	_quality_putting = false
	settings_message.text = ""
	_show_qualities(was)

# Échap : d'abord ce qui est en train de se faire ici.
func leave_settings() -> void:
	if quality_doing.is_empty() or not quality_flow.is_visible_in_tree():
		super()
	else:
		_stop_quality()

func commit_quality_name() -> void:
	var text := quality_field.text
	var made := ""
	var focus := ""
	match quality_doing:
		"nouvelle":
			var said: Dictionary = settings.quality_seen()
			made = qualities.create(quality_folder, text, said)
			focus = "q:" + made
			if not made.is_empty():
				quality_held = ""
				# En réglages légers (après un plantage) : elle est faite, sans remplacer les vrais réglages du joueur.
				if not settings.is_light():
					_note_quality(made, said)
		"renommer":
			var was := _quality_target()
			if was.is_empty():
				_stop_quality()
				return
			made = qualities.rename(was, text) if quality_held.is_empty() else qualities.rename_folder(was, text)
			focus = ("q:" if quality_held.is_empty() else "d:") + made
			if not made.is_empty():
				_quality_moved(was, made)
		"dossier":
			made = qualities.make_folder(quality_folder, text)
			focus = "d:" + made
			if not made.is_empty() and _quality_putting:
				qualities.read_all()
				put_quality(made)
				return
			if not made.is_empty():
				quality_held = made
	if made.is_empty():
		settings_message.text = qualities.last_error
		quality_field.grab_focus()
		quality_field.select_all()
		return
	quality_doing = ""
	qualities.read_all()
	_show_qualities(focus)
	settings_message.text = "Enregistré."

# Une adresse a changé : ce qui est ouvert, sélectionné ou choisi suit.
func _quality_moved(was: String, now: String) -> void:
	quality_folder = Qualities.follow(quality_folder, was, now)
	quality_held = Qualities.follow(quality_held, was, now)
	var chosen := str(settings.named.get("choisie", ""))
	if not chosen.is_empty() and Qualities.follow(chosen, was, now) != chosen:
		_note_quality(Qualities.follow(chosen, was, now), settings.named.reglages)

# Le fichier des réglages tenu à cet instant : noté quand même ici, et écrit au prochain changement.
func _note_quality(path: String, said: Dictionary) -> void:
	if not settings.note_named(path, said):
		settings.named = {"choisie": path, "reglages": said}

func put_quality(folder: String) -> void:
	var was := _quality_target()
	if was.is_empty():
		_stop_quality()
		return
	var made: String = qualities.move(was, folder) if quality_held.is_empty() else qualities.move_folder(was, folder)
	var why: String = qualities.last_error
	quality_doing = ""
	_quality_putting = false
	if not made.is_empty():
		_quality_moved(was, made)
		quality_folder = folder
	qualities.read_all()
	_show_qualities(("q:" if quality_held.is_empty() else "d:") + made)
	settings_message.text = why if made.is_empty() else "Rangé."

func save_quality() -> void:
	var chosen: String = settings.named_shown()
	var said: Dictionary = settings.quality_now()
	var done: bool = qualities.save_into(chosen, said)
	var why: String = qualities.last_error
	if done:
		_note_quality(chosen, said)
	quality_doing = ""
	qualities.read_all()
	_show_qualities("q:" + chosen)
	settings_message.text = "Enregistré dans « %s »." % qualities.find(chosen).get("name", "") if done else why

func delete_quality() -> void:
	var what := _quality_target()
	if what.is_empty():
		_stop_quality()
		return
	var why := ""
	if not quality_held.is_empty():
		var moved: Dictionary = qualities.remove_folder(what)
		why = qualities.last_error
		if why.is_empty():
			quality_folder = what.get_base_dir()
			quality_held = ""
		for each: String in moved:
			_quality_moved(each, moved[each])
	elif not qualities.remove(what):
		why = qualities.last_error
	elif not settings.forget_named():
		settings.named = {"choisie": "", "reglages": settings.quality_now()}
	quality_doing = ""
	qualities.read_all()
	_show_qualities("nouvelle")
	_refresh_custom()
	settings_message.text = why if not why.is_empty() else "Supprimé."

func _show_quality_files() -> void:
	if not qualities.show(quality_folder):
		settings_message.text = "Impossible d'ouvrir ce dossier ici."
