extends "res://scripts/launcher/players_page.gd"
# « Qui joue ? » (0.1.4.1, #460, demande de l'utilisateur) : les personnes d'une instance, chacune avec ses réglages (people.gd). La même page que « Joueurs » d'OrbMeka Bureau :
# une grande case par personne, avec son personnage du jeu, celle qui joue en ocre, et un « + » ; dessous, en petites images : renommer, supprimer (jamais la première).
# Au clavier : flèches, Entrée, Échap. Rien ne change de personne ici : la page le demande (picked), car les réglages d'avant doivent d'abord être enregistrés, et tout le
# jeu refait avec les nouveaux (start_screen.gd).
const People = preload("res://scripts/menus/people.gd")
const SettingsFiles = preload("res://scripts/menus/settings_files.gd")
const CharacterPreview = preload("res://scripts/player/character_preview.gd")
const TITLE := "Qui joue ?"
const MORE := "Une personne de plus"
const EACH_HAS := "Chacun a sa vidéo, son son, ses touches, son personnage et ses pinceaux. Les mondes sont les mêmes pour tous."
# Son personnage dans son rond : la part de la hauteur.
const CHARACTER_SHARE := 0.92

# Jouer avec elle ("" : la première). gone : celle qui jouait, à supprimer une fois partie ; "" : personne.
signal picked(id: String, gone: String)
# Rien à changer : la page s'en va.
signal left

# Le dossier parametres de l'instance, jamais celui d'une personne.
var settings := ""
var ground: ColorRect
var title: Label
var back_button: Button

func _ready() -> void:
	super()
	name = "PeoplePage"
	ground = ColorRect.new()
	add_child(ground)
	move_child(ground, 0)
	ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title = Label.new()
	title.text = TITLE
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.get_parent().add_child(title)
	note.get_parent().move_child(title, 0)
	back_button = Button.new()
	back_button.text = "←"
	back_button.tooltip_text = "Retour"
	back_button.accessibility_name = "Retour"
	back_button.custom_minimum_size = Vector2(54, 42)
	back_button.pressed.connect(left.emit)
	add_child(back_button)
	move_child(back_button, questions.get_index())
	LauncherTheme.in_left_corner(back_button)

func use_theme(made: Theme, mode: String) -> void:
	super(made, mode)
	ground.color = LauncherTheme.palette(mode).screen
	title.add_theme_font_size_override("font_size", roundi(get_theme_font_size("normal_font_size", "RichTextLabel") * 1.7))
	title.add_theme_color_override("font_color", get_theme_color("default_color", "RichTextLabel"))
	back_button.size = back_button.get_combined_minimum_size()

# Les questions, ses enfants, passent avant.
func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		left.emit()

func fill(words := "") -> void:
	tiles = {}
	for old in flow.get_children():
		flow.remove_child(old)
		old.queue_free()
	var closed := People.too_new(settings)
	var list := People.all(settings)
	for at in range(list.size()):
		_add_person(list[at], COLORS[at % COLORS.size()], closed)
	add_button = null
	if not closed and People.offered(settings):
		# Un seul mot : il tient dans la case, même en très grand.
		add_button = _tile("Ajouter", "launcher_plus", Color.TRANSPARENT, ask_new)
		add_button.tooltip_text = MORE
		add_button.accessibility_name = MORE
		flow.add_child(_with_icons(add_button, []))
	folder_button.hide()
	code_button.hide()
	note.text = words if not words.is_empty() else People.TOO_NEW if closed else EACH_HAS

func _add_person(one: Dictionary, color: Color, closed: bool) -> void:
	var tile := _tile(one.name, _person(), color, go_to.bind(one.id))
	tile.toggle_mode = true
	# Un clic ne la met pas en ocre : seulement une fois ses réglages ouverts.
	tile.button_pressed = one.now
	tile.toggled.connect(func(_on: bool) -> void: tile.set_pressed_no_signal(one.now))
	tile.accessibility_name = "%s%s" % [one.name, ", c'est toi" if one.now else ""]
	_show_character(tile, one.id)
	var row := {"tile": tile}
	var icons := []
	if not closed and People.offered(settings):
		row.rename = _icon("pinceau_renommer", "Changer le nom de « %s »" % one.name, ask_rename.bind(one))
		icons.append(row.rename)
		if not one.first:
			row.remove = _icon("launcher_corbeille", "Supprimer « %s »" % one.name, ask_remove.bind(one))
			icons.append(row.remove)
	tiles[one.id] = row
	flow.add_child(_with_icons(tile, icons))

# Son personnage, à la place de l'image de tout le monde ; pas encore choisi, ou inconnu ici : celui du début.
func _show_character(tile: Button, id: String) -> void:
	var said: Dictionary = People._read(SettingsFiles.path_in(People.folder_of(settings, id), "personnage.json"))
	var preview := CharacterPreview.new()
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.custom_minimum_size = Vector2(DISC * PICTURE_SHARE, DISC * CHARACTER_SHARE)
	var who: Variant = said.get("character")
	if who is String and CharacterPreview.CHARACTERS.has(who):
		preview.character = who
	else:
		preview.character = preview.character
	var tone: Variant = said.get("skin")
	if tone is String and CharacterPreview.SKINS.has(tone):
		preview.skin = tone
	var picture: Control = tile.find_children("*", "TextureRect", true, false)[0]
	var disc: PanelContainer = picture.get_parent()
	disc.get_theme_stylebox("panel").set_content_margin_all(0.0)
	disc.custom_minimum_size = Vector2(DISC, DISC)
	disc.remove_child(picture)
	picture.free()
	preview.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	preview.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	disc.add_child(preview)

# --- Agir ---

func go_to(id: String) -> void:
	if id == People.now_in(settings):
		left.emit()
	elif _waits():
		return
	elif People.too_new(settings):
		fill()
	elif not id.is_empty() and not People.there(settings, id):
		fill(People.NOBODY)
	else:
		picked.emit(id, "")

func ask_new() -> void:
	if _waits():
		return
	_ask_words(MORE, "", People.MAX_NAME, func(words: String) -> String:
		var id := People.create(settings, words)
		if id.is_empty():
			return People.last_error
		fill()
		_focus_on.call_deferred(id)
		return "", "Ajouter", People.GIVEN % People.name_of(settings, People.now_in(settings)))
	_name_it()

func ask_rename(one: Dictionary) -> void:
	_ask_words("Son nom", one.name, People.MAX_NAME, func(words: String) -> String:
		if not People.rename(settings, one.id, words):
			return People.last_error
		fill()
		_focus_on.call_deferred(one.id)
		return "", "Enregistrer")
	_name_it()

func _name_it() -> void:
	questions.name_field.placeholder_text = "Nom"
	questions.name_field.accessibility_name = "Nom"

func ask_remove(one: Dictionary) -> void:
	if _waits():
		return
	var next := "\n« %s » prendra sa place." % People.name_of(settings, "") if one.now else ""
	questions.ask("Supprimer « %s » ?" % one.name, People.question(settings) + next, [["Supprimer", _drop.bind(one)]], "Annuler", "launcher_corbeille")

func _drop(one: Dictionary) -> void:
	if _waits():
		return
	# Celle qui joue écrirait encore dans son dossier : elle s'en va d'abord.
	if one.id == People.now_in(settings):
		picked.emit("", one.id)
		return
	fill("« %s » n'est plus dans la liste." % one.name if People.remove(settings, one.id) else People.last_error)
	focus_first()
