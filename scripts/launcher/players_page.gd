extends Control
# « Joueurs » (OrbMeka Bureau 0.3, #271, demande de l'utilisateur) : une grande case par personne, celle qui est là en ocre, et un « + ». Un clic : on change de joueur,
# avec son code s'il en a un. Dessous, en petites images : renommer, code, supprimer. Posée par start_screen.gd sous le titre.
# La liste et les codes : players.gd ; à qui est chaque instance : instances.gd (« Les joueurs »).
# Qui peut quoi : chacun change son pseudo et son code ; le premier joueur aussi ceux des autres (il enlève un code, il ne le lit jamais), et lui seul supprime.
const Instances = preload("res://scripts/launcher/instances.gd")
const Players = preload("res://scripts/launcher/players.gd")
const Questions = preload("res://scripts/launcher/launcher_worlds.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const NAME := "Joueurs"
const TILE := Vector2(236, 236)
# Son rond, et la part qu'y prend l'image : sans lui, elle se perd sur un fond clair.
const DISC := 136.0
const PICTURE_SHARE := 0.72
const ICON := 34.0
# Derrière l'image de chacun, dans l'ordre de la liste : on se reconnaît sans lire.
const COLORS := [Color("#4fb0c4"), Color("#e08a4a"), Color("#7cb65a"), Color("#b07ad0"), Color("#e0b840"), Color("#d9667a"), Color("#5f86d8"), Color("#8a8f9c")]
const EXPLAIN := "Chacun voit seulement ses instances, donc ses mondes et ses réglages."
const DOOR := "Un code ferme la porte dans OrbMeka, pas dans Windows : les dossiers restent visibles dans l'explorateur. Ne reprends pas un vrai mot de passe."
const PASTE := "Tu peux coller ton code."
# Un conseil, jamais obligatoire : sans code au premier joueur, celui des autres ne sert à rien.
const OPEN_DOOR := "« %s », le premier joueur, n'a pas de code : n'importe qui peut prendre sa place, et entrer chez les autres."

# Un autre joueur est choisi, ou le bon code vient d'être donné : l'écran suit (start_screen.gd).
signal entered

# Pourquoi attendre (une copie, une partie…) ; "" : rien. Donné par start_screen.gd.
var why_wait := func() -> String: return ""
var attach_sound := Callable()
# {numéro: {"tile", "rename", "code", "remove"}} ; "code" et "remove" seulement s'ils servent.
var tiles := {}
var add_button: Button
var folder_button: Button
# Sous OPEN_DOOR : au premier joueur d'en mettre un. then_code : on passe d'abord à lui, puis cette page se rouvre et le lui demande (start_screen.gd).
var code_button: Button
var then_code := false
# Seules les cases défilent, à partir de quatre joueurs : la phrase et ses boutons restent en vue dessous.
var scroll: ScrollContainer
var flow: HFlowContainer
var note: Label
var questions: ColorRect

func _ready() -> void:
	name = "PlayersPage"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 26)
	add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 22)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	flow = HFlowContainer.new()
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 22)
	flow.add_theme_constant_override("v_separation", 18)
	scroll.add_child(flow)
	note = Label.new()
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(note)
	folder_button = Button.new()
	folder_button.text = "Ouvrir le dossier"
	folder_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	folder_button.pressed.connect(_show_folder)
	column.add_child(folder_button)
	code_button = Button.new()
	code_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	code_button.pressed.connect(_ask_leader_code)
	column.add_child(code_button)
	column.minimum_size_changed.connect(_fit)
	flow.minimum_size_changed.connect(_fit)
	resized.connect(_fit)
	questions = Questions.new()
	add_child(questions)
	questions.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Un code ne reste pas dans une question refermée, même annulée.
	questions.visibility_changed.connect(func() -> void:
		if not questions.visible and is_instance_valid(questions.name_field):
			questions.name_field.text = "")

func use_theme(made: Theme, _mode: String) -> void:
	theme = made
	note.add_theme_color_override("font_color", get_theme_color("default_color", "OrbNote"))

func _fit() -> void:
	var column := scroll.get_parent_control()
	var under := column.get_combined_minimum_size().y - scroll.get_combined_minimum_size().y
	scroll.custom_minimum_size.y = clampf(size.y - 44.0 - under, 0.0, flow.get_combined_minimum_size().y)

# --- Afficher ---

func open(words := "") -> void:
	questions.close()
	fill(words)
	if then_code:
		then_code = false
		var leader := _leader()
		if leader.get("now") == true and not Players.locked():
			ask_code(leader)

func fill(words := "") -> void:
	tiles = {}
	for old in flow.get_children():
		flow.remove_child(old)
		old.queue_free()
	var list := Players.all()
	var unreadable := Players.unreadable()
	var closed := Players.locked()
	# Seul, le joueur n'a encore rien fait ici : sa case est là, avec son nom d'attente.
	if list.is_empty() and not unreadable:
		list = [{"id": "", "name": Players.FIRST_NAME, "first": true, "now": true, "code": false}]
	var leads := list.any(func(each: Dictionary) -> bool: return each.now and each.first) and not closed
	for at in range(list.size()):
		_add_player(list[at], COLORS[at % COLORS.size()], closed, leads, list.size() > 1)
	add_button = null
	if not closed and not unreadable:
		add_button = _tile("Un joueur de plus", "launcher_plus", Color.TRANSPARENT, ask_new)
		flow.add_child(_with_icons(add_button, []))
	folder_button.visible = unreadable
	var usual := Players.UNREADABLE if unreadable else "Le code de « %s », ou choisis un autre joueur." % _now_name(list) if closed else EXPLAIN
	var bare: bool = words.is_empty() and not closed and not unreadable and list.any(func(each: Dictionary) -> bool: return each.code and not each.first) and not list[0].code
	code_button.visible = bare
	if bare:
		usual = OPEN_DOOR % list[0].name
		code_button.text = "Mettre un code" if list[0].now else "Passer à « %s » pour en mettre un" % list[0].name
	note.text = words if not words.is_empty() else usual

static func _now_name(list: Array) -> String:
	for each: Dictionary in list:
		if each.now:
			return each.name
	return ""

func _add_player(one: Dictionary, color: Color, closed: bool, leads: bool, several: bool) -> void:
	var tile := _tile(one.name, _person(), color, go_to.bind(one.id), one.code and several)
	tile.toggle_mode = true
	# Un clic ne la met pas en ocre : seulement une fois entré (fill).
	tile.button_pressed = one.now
	tile.toggled.connect(func(_on: bool) -> void: tile.set_pressed_no_signal(one.now))
	tile.accessibility_name = "%s%s%s" % [one.name, ", c'est toi" if one.now and not closed else "", ", avec un code" if one.code and several else ""]
	var icons := []
	var row := {"tile": tile}
	if not closed and (one.now or leads):
		row.rename = _icon("pinceau_renommer", "Changer le pseudo de « %s »" % one.name, ask_rename.bind(one))
		icons.append(row.rename)
		# Seul sur ce PC : un code ne serait jamais demandé.
		if several and (one.now or one.code):
			row.code = _icon(_lock(), ("Changer ou enlever ton code" if one.code else "Mettre un code") if one.now else "Enlever le code de « %s »" % one.name, ask_code.bind(one))
			icons.append(row.code)
		if leads and not one.first:
			row.remove = _icon("launcher_corbeille", "Supprimer le joueur « %s »" % one.name, ask_remove.bind(one))
			icons.append(row.remove)
	tiles[one.id] = row
	flow.add_child(_with_icons(tile, icons))

# Une seule personne, et un cadenas seul, dès que ces images existent.
static func _person() -> String:
	return "launcher_joueur" if MenuImages.texture("launcher_joueur") != null else "launcher_joueurs"

static func _lock() -> String:
	return "launcher_code" if MenuImages.texture("launcher_code") != null else "mondes_dossier_protege"

# La case, et ses petites images dessous ; la même hauteur sans images.
func _with_icons(tile: Button, icons: Array) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.add_child(tile)
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.custom_minimum_size.y = ICON + 10.0
	line.add_theme_constant_override("separation", 8)
	column.add_child(line)
	for icon: Button in icons:
		line.add_child(icon)
	return column

func _tile(words: String, image: String, color: Color, action: Callable, locked := false) -> Button:
	var button := Button.new()
	button.theme_type_variation = "LauncherTile"
	button.accessibility_name = words
	button.tooltip_text = words
	button.custom_minimum_size = TILE
	button.pressed.connect(action)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 12)
	button.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
	var disc := _disc(image, color, DISC)
	column.add_child(disc)
	if locked:
		var lock := _picture(_lock(), 40.0)
		lock.size_flags_horizontal = Control.SIZE_SHRINK_END
		lock.size_flags_vertical = Control.SIZE_SHRINK_END
		disc.add_child(lock)
	var label := Label.new()
	label.text = words
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", roundi(get_theme_font_size("normal_font_size", "RichTextLabel") * 1.2))
	Questions.tint(label, "default_color", "RichTextLabel")
	column.add_child(label)
	if attach_sound.is_valid():
		attach_sound.call(button)
	return button

func _disc(image: String, color: Color, side: float) -> PanelContainer:
	var disc := PanelContainer.new()
	var round_box := StyleBoxFlat.new()
	round_box.bg_color = Color(color, color.a * 0.5)
	round_box.set_corner_radius_all(ceili(side / 2.0))
	round_box.set_content_margin_all(side * (1.0 - PICTURE_SHARE) / 2.0)
	disc.add_theme_stylebox_override("panel", round_box)
	disc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disc.add_child(_picture(image, side * PICTURE_SHARE))
	return disc

func _picture(image: String, side: float) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = MenuImages.texture(image)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(side, side)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture

func _icon(image: String, tip: String, action: Callable) -> Button:
	var button := Button.new()
	button.theme_type_variation = "LauncherIcon"
	button.icon = MenuImages.texture(image)
	button.expand_icon = true
	button.tooltip_text = tip
	button.accessibility_name = tip
	button.custom_minimum_size = Vector2(ICON + 10.0, ICON + 10.0)
	button.pressed.connect(action)
	if attach_sound.is_valid():
		attach_sound.call(button)
	return button

func focus_first() -> void:
	if questions.visible:
		if is_instance_valid(questions.name_field) and questions.name_field.is_visible_in_tree():
			questions.name_field.grab_focus()
		else:
			questions.focus_first()
		return
	for row: Dictionary in tiles.values():
		if row.tile.button_pressed:
			row.tile.grab_focus()

func _focus_on(id: String) -> void:
	if tiles.has(id) and tiles[id].tile.is_visible_in_tree():
		tiles[id].tile.grab_focus()

# La flèche, ou Échap. Faux : rien à refermer, la page peut s'en aller.
func back() -> bool:
	if questions.visible:
		questions.close()
		return true
	return false

# --- Agir ---

func _waits() -> bool:
	var why: String = why_wait.call()
	if not why.is_empty():
		note.text = why
	return not why.is_empty()

# Le code n'est demandé que s'il y en a un, et jamais au premier joueur déjà entré ; déjà donné depuis l'ouverture du bureau : plus redemandé pour le même joueur.
func go_to(id: String) -> void:
	if id.is_empty() or _waits():
		return
	var one := _one(id)
	if one.is_empty():
		fill()
	elif one.now and not Players.locked():
		entered.emit()
	elif one.code and not Players.leads():
		_ask_the_code(one)
	else:
		_enter(id)

func _one(id: String) -> Dictionary:
	for each: Dictionary in Players.all():
		if each.id == id:
			return each
	return {}

func _enter(id: String) -> String:
	# Pendant la question du code, le launcher a pu se mettre au travail pour le joueur d'avant. Le même joueur entre : rien ne change sous lui.
	if not _one(id).get("now", false) and _waits():
		return note.text
	if not Instances.choose_player(id):
		fill(Instances.last_error)
		return Instances.last_error
	fill()
	entered.emit()
	return ""

func _ask_the_code(one: Dictionary) -> void:
	var leader: Dictionary = Players.all()[0]
	var more := ("Celui de « %s » marche aussi." % leader.name if leader.code else "Oublié ? « %s » peut l'enlever." % leader.name) if not one.first else ""
	more = (PASTE + "\n" + more).strip_edges()
	_ask_words("Le code de « %s »" % one.name, "", 0, func(words: String) -> String:
		return _enter(one.id) if Players.opens(one.id, words) else "Ce n'est pas ce code.", "Entrer", more, true)
	if one.first:
		questions._button("Code oublié ?", ask_forgotten)

# Le code ne protège pas les fichiers : l'enlever d'ici ouvrirait la porte à n'importe qui, l'enlever dans l'explorateur est à la portée de celui qui a le PC.
func ask_forgotten() -> void:
	questions.ask("Code oublié ?", "Efface « %s » dans le dossier qui s'ouvre, puis reviens ici : ton code est enlevé. Tes mondes ne changent pas." % Players.FIRST_CODE, [["Ouvrir le dossier", _show_folder]], "Fermer")

func _show_folder() -> void:
	Instances.Folders.Files.show(Players.folder())
	fill()

# limit : 0 pour un code. La case couperait sans rien dire un code collé trop long : c'est Players.set_code qui le refuse, avec une phrase.
# Une ligne à écrire. go(ce qui est écrit) : "" si c'est fait, sinon ce qui ne va pas. hidden : des points à la place des lettres.
func _ask_words(title: String, words: String, limit: int, go: Callable, button: String, more := "", hidden := false) -> void:
	questions.ask_name(title, words, limit, [], "", func(typed: String, _place: String) -> String:
		var wrong: String = go.call(typed)
		# Un code ne reste pas dans la question refermée.
		if wrong.is_empty() or hidden:
			questions.name_field.text = ""
		return wrong, button, more)
	questions.name_field.secret = hidden
	if limit == 0:
		# Au clic droit, seulement ce qui sert ici, en français (celui du moteur est en anglais).
		var menu: PopupMenu = questions.name_field.get_menu()
		for at in range(menu.item_count - 1, -1, -1):
			if menu.get_item_id(at) != LineEdit.MENU_PASTE:
				menu.remove_item(at)
		menu.set_item_text(0, "Coller")
	questions.name_field.placeholder_text = "Code" if hidden else "Pseudo"
	questions.name_field.accessibility_name = questions.name_field.placeholder_text

func ask_new() -> void:
	if _waits():
		return
	var more := "Un pseudo suffit. Il reste sur ce PC."
	if Players.view().is_empty():
		more += "\nLes instances d'aujourd'hui restent à « %s »." % (_now_name(Players.all()) if not Players.all().is_empty() else Players.FIRST_NAME)
	_ask_words("Un joueur de plus", "", Players.MAX_NAME, func(words: String) -> String:
		var id := Instances.add_player(words)
		if id.is_empty():
			return Instances.last_error
		var told := Instances.news
		Instances.news = ""
		fill(told)
		_focus_on.call_deferred(id)
		return "", "Ajouter", more)

func ask_rename(one: Dictionary) -> void:
	_ask_words("Pseudo", one.name if not one.id.is_empty() else "", Players.MAX_NAME, func(words: String) -> String:
		var done := Players.rename(one.id, words) if not one.id.is_empty() else (not Players.clean(words).is_empty() and not Players.ensure_first(words.strip_edges()).is_empty())
		if done:
			fill()
		return "" if done else Players.last_error, "Enregistrer")

func ask_code(one: Dictionary) -> void:
	if not one.now:
		questions.ask("Enlever le code de « %s » ?" % one.name, "On entre alors sans rien demander. « %s » peut en mettre un autre." % one.name, [["Enlever le code", _drop_code.bind(one.id)]])
		return
	var leader: Dictionary = Players.all()[0]
	var more := PASTE + "\n" + DOOR + ("\nOublié, il s'enlève : c'est expliqué ici." if one.first else "\n« %s », le premier joueur, peut entrer sans ce code, ou l'enlever%s." % [leader.name, "" if leader.code else " ; il n'a pas de code"])
	_ask_words("Ton nouveau code", "", 0, func(words: String) -> String:
		if words.strip_edges().is_empty():
			return "Écris un code."
		if not Players.set_code(one.id, words):
			return Players.last_error
		Players.entered = one.id
		fill()
		return "", "Enregistrer", more)
	# Écrit en clair : une faute de frappe enfermerait celui qui le choisit.
	questions.name_field.placeholder_text = "De %d à %d signes" % Players.CODE_LETTERS
	questions.name_field.accessibility_name = "Ton nouveau code"
	if one.code:
		questions._button("Enlever mon code", func() -> void:
			questions.close()
			_drop_code(one.id))

# Le premier joueur (Players.all : toujours en tête) ; {} : liste vide ou illisible.
func _leader() -> Dictionary:
	var list := Players.all()
	return list[0] if not list.is_empty() else {}

# Chacun choisit le sien : on devient d'abord le premier joueur, comme n'importe qui le pourrait.
func _ask_leader_code() -> void:
	var leader := _leader()
	if leader.is_empty() or leader.code:
		fill()
	elif leader.now:
		ask_code(leader)
	elif not _waits():
		then_code = true
		if not _enter(leader.id).is_empty():
			then_code = false

func _drop_code(id: String) -> void:
	fill("" if Players.set_code(id, "") else Players.last_error)

# Jamais ses instances sans le demander (choix de l'utilisateur).
func ask_remove(one: Dictionary) -> void:
	if _waits():
		return
	var count := Instances.instances_of(one.id).size()
	if count == 0:
		questions.ask("Supprimer le joueur « %s » ?" % one.name, "Il n'a aucune instance.", [["Supprimer", _remove.bind(one, false)]])
		return
	var leader: Dictionary = Players.all()[0]
	var its := "son instance" if count == 1 else "ses %d instances" % count
	questions.ask_big("Supprimer le joueur « %s » ?" % one.name, "Que faire de %s, avec ses mondes et ses réglages ?" % its, [
		[_person(), "Les donner à « %s »" % leader.name if count > 1 else "La donner à « %s »" % leader.name, "Conseillé : rien ne se perd", _remove.bind(one, false)],
		["launcher_corbeille", "Mettre à la Poubelle", "On peut encore les remettre" if count > 1 else "On peut encore la remettre", _remove.bind(one, true)],
		["launcher_plus_tard", "Annuler", "", questions.close]])
	# Le premier joueur, dans son rond à lui, à la place de l'image seule.
	for picture: TextureRect in questions.rows.find_children("*", "TextureRect", true, false):
		if picture.texture == MenuImages.texture(_person()):
			picture.texture = null
			var middle := CenterContainer.new()
			middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
			picture.add_child(middle)
			middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			middle.add_child(_disc(_person(), COLORS[0], picture.custom_minimum_size.y))
			break

func _remove(one: Dictionary, to_trash: bool) -> void:
	questions.close()
	if _waits():
		return
	fill("« %s » n'est plus dans la liste." % one.name if Instances.remove_player(one.id, to_trash) else Instances.last_error)
