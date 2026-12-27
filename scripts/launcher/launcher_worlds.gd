extends ColorRect
# 0.1.3.2 (#440) : les deux questions du launcher sur les mondes, par-dessus la page, comme le « i » (launcher_notes.gd) :
# - avant de jouer dans une version plus ancienne, si des mondes ont déjà beaucoup de copies : tout garder, ou les dernières ;
# - au retour : pour chaque monde joué là-bas, garder la partie ou revenir à avant.
# Et celles des instances (0.1.3.3, #442) : version trop ancienne, nouvelle instance, nom et place, mondes à copier.
# 0.1.3.6 (#448) : trois gros boutons en image pour les anciens mondes, et la barre d'un long travail.
# 0.1.3.8 (#482) : où ranger les zips, et « Tout est sauvegardé ».
# Il ne fait que demander : les copies elles-mêmes sont faites par launcher_page.gd avec scripts/world/world_copies.gd.
# Échap et le bouton choisi au départ ne changent jamais rien.
const Notes = preload("res://scripts/launcher/launcher_notes.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const WIDTH := 0.76

# « Décider plus tard », ou Échap : les choix restent à faire.
signal dismissed

var box: PanelContainer
var title: RichTextLabel
var scroll: ScrollContainer
# Sous la liste, toujours visible même quand elle défile : le code couleur des mondes et l'avertissement ▲.
var foot: VBoxContainer
var text: RichTextLabel
var rows: VBoxContainer
var message: RichTextLabel
var buttons: HFlowContainer
# Le bouton qui ne change rien : le clavier commence sur lui.
var safe_button: Button
# Relie les sons des menus à un bouton (donné par la page).
var attach_sound := Callable()
var _back := Callable()
var _from: Control
# Le deuxième clic d'un double clic tomberait sur la question qui vient d'arriver sous la souris : il ne compte pas (0.1.3.8, #482).
const DOUBLE_CLICK_MS := 600
var _shown_at := 0

func _init() -> void:
	name = "WorldQuestions"
	color = Color(0.02, 0.025, 0.035, 0.75)
	visible = false
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box = PanelContainer.new()
	center.add_child(box)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	box.add_child(column)
	title = Notes._label()
	title.theme_type_variation = "OrbSection"
	column.add_child(title)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	rows = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 10)
	scroll.add_child(rows)
	foot = VBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	foot.hide()
	column.add_child(foot)
	text = Notes._label()
	column.add_child(text)
	message = Notes._label()
	column.add_child(message)
	buttons = HFlowContainer.new()
	buttons.alignment = FlowContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("h_separation", 10)
	buttons.add_theme_constant_override("v_separation", 8)
	column.add_child(buttons)
	# Le texte passe à la ligne selon la largeur : la hauteur suit, sans dépasser la fenêtre.
	for part: Control in [rows, foot, text, message, buttons]:
		part.minimum_size_changed.connect(_fit)
	resized.connect(_fit)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.double_click and is_visible_in_tree() and Time.get_ticks_msec() - _shown_at < DOUBLE_CLICK_MS:
		get_viewport().set_input_as_handled()
	elif is_visible_in_tree() and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		if not safe_button.disabled:
			safe_button.pressed.emit()

# crowded : les mondes en danger qui ont déjà beaucoup de copies (world_copies.gd) ; go(seulement les dernières : bool) : jouer.
func ask_copies(crowded: Array, version: String, kept: int, size: String, go: Callable) -> void:
	_clear("Une copie de plus avant de jouer dans la " + version)
	var removed := 0
	for each: Dictionary in crowded:
		_line("« %s » : %d copies" % [each.name, each.count])
		removed += each.count + 1 - kept
	text.text = "%s de copies en tout. Chaque monde est copié avant, pour ne rien perdre dans une version plus ancienne." % size
	_button("Tout garder et jouer", _answer.bind(go, false))
	_button("Ne garder que les %d dernières et jouer" % kept, func() -> void:
		_clear("Supprimer pour toujours les plus anciennes copies ?")
		for each: Dictionary in crowded:
			_line("« %s » : %d à supprimer" % [each.name, each.count + 1 - kept])
		text.text = "%s : c'est définitif. Les mondes eux-mêmes ne changent pas." % ("Une copie en tout" if removed == 1 else "%d copies en tout" % removed)
		_button("Supprimer et jouer", _answer.bind(go, true))
		_safe("Annuler", ask_copies.bind(crowded, version, kept, size, go))
		_show())
	_safe("Annuler", close)
	_show()

# choices : [{"id", "name", "version", "before": la copie d'avant en clair, ou "" si elle n'existe plus}] ; pick(id, revenir : bool).
func show_choices(choices: Array, pick: Callable, words := "") -> void:
	var versions := {}
	for choice: Dictionary in choices:
		versions[choice.version] = true
	_clear("Mondes joués dans la " + choices[0].version if versions.size() == 1 and not choices[0].version.is_empty() else "Mondes joués dans une autre version")
	for choice: Dictionary in choices:
		var panel := PanelContainer.new()
		rows.add_child(panel)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 8)
		panel.add_child(column)
		var label: RichTextLabel = Notes._label()
		label.text = choice.name + ("" if versions.size() == 1 else " · " + choice.version)
		column.add_child(label)
		var line := HFlowContainer.new()
		line.add_theme_constant_override("h_separation", 10)
		line.add_theme_constant_override("v_separation", 8)
		column.add_child(line)
		_button("Garder ce que je viens de jouer", pick.bind(choice.id, false), line).tooltip_text = "Le monde reste comme il est"
		var back := _button("Revenir à avant", pick.bind(choice.id, true), line)
		back.disabled = choice.before.is_empty()
		back.tooltip_text = choice.before if not back.disabled else "La copie d'avant n'existe plus"
	text.text = "L'autre reste dans les copies du monde (Mondes → Copies)."
	message.text = words
	message.visible = not words.is_empty()
	_safe("Décider plus tard", _dismiss)
	_show()

# --- Instances (0.1.3.3, #442) ---

# Une question simple : answers = [[texte, action, au survol (facultatif)]…] ; le dernier bouton, « Annuler », ne change rien.
# image : au-dessus du texte (le panneau d'attention d'une version, 0.1.3.6).
func ask(words: String, more: String, answers: Array, cancel := "Annuler", image := "") -> void:
	_clear(words)
	if not image.is_empty():
		_picture(image)
	text.text = more
	for answer: Array in answers:
		_button(answer[0], func() -> void:
			close()
			answer[1].call()).tooltip_text = answer[2] if answer.size() > 2 else ""
	_safe(cancel, close)
	_show()

func _picture(image: String) -> void:
	var picture := TextureRect.new()
	picture.texture = MenuImages.texture(image)
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size.y = 84
	rows.add_child(picture)

# Le zip est fait (0.1.3.8, #482) : où il est, et la suite en gros, loin de la place d'« Arrêter » ; look le montre sans rien refermer.
func show_saved(words: String, more: String, go_on: String, go: Callable, look: Callable, later: Callable) -> void:
	_clear(words)
	_picture("launcher_tout_sauvegarder")
	_line(more)
	var big := _button(go_on, go, rows)
	big.theme_type_variation = "OrbLaunch"
	big.custom_minimum_size.y = 72
	_button("Voir la sauvegarde", look)
	_safe("Plus tard", later)
	_show()

# Une ancienne version du jeu dans une instance (0.1.3.5, #445, textes et boutons choisis par l'utilisateur) : ce que ça risque, et le plus sûr en gros.
func ask_old_versions(since: String, apart: Callable, stay: Callable) -> void:
	_clear("⚠ Une ancienne version du jeu peut abîmer les mondes de cette instance")
	text.text = "Ancienne : plus ancienne que la version du jeu %s. Elle ne connaît pas tout ce que contiennent tes mondes.\nLance-la toujours avec le launcher, jamais depuis les fichiers : lui seul copie tes mondes avant." % since
	var big := _button("D'accord, créer une instance à part", func() -> void:
		close()
		apart.call(), rows)
	big.theme_type_variation = "OrbLaunch"
	big.custom_minimum_size.y = 72
	big.tooltip_text = "Avec une copie des mondes choisis ; ceux d'ici ne bougent pas"
	_button("Non, je veux rester dans cette instance", func() -> void:
		close()
		stay.call()).tooltip_text = "Les anciennes versions du jeu y seront autorisées"
	_safe("Annuler", close)
	_show()

# Des gros boutons en image, côte à côte (0.1.3.6, #448) : choices = [[image, texte, petite ligne, action]…] ; le dernier ne change rien. words : sous la
# question, ce qui n'a pas marché.
const BIG_IMAGE := 132.0

func ask_big(question: String, more: String, choices: Array, words := "") -> void:
	_clear(question)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	rows.add_child(line)
	for choice: Array in choices:
		safe_button = _button("", choice[3], line)
		safe_button.theme_type_variation = "LauncherTile"
		safe_button.accessibility_name = ", ".join([choice[1], choice[2]].filter(func(part: String) -> bool: return not part.is_empty()))
		safe_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_fill_big(safe_button, choice)
	# Avec les boutons : en grand texte, il défile sous eux au lieu de prendre leur place.
	_line(more)
	message.text = words
	message.visible = not words.is_empty()
	_show()

func _fill_big(button: Button, choice: Array) -> void:
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 6)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
	var picture := TextureRect.new()
	picture.texture = MenuImages.texture(choice[0])
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size.y = BIG_IMAGE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(picture)
	for part: Array in [[choice[1], 1.25, "RichTextLabel"], [choice[2], 1.0, "OrbNote"]]:
		var label := Label.new()
		label.text = part[0]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override("font_size", roundi(get_theme_font_size("normal_font_size", part[2]) * part[1]))
		label.add_theme_color_override("font_color", get_theme_color("default_color", part[2]))
		column.add_child(label)
	column.minimum_size_changed.connect(func() -> void: button.custom_minimum_size.y = column.get_combined_minimum_size().y + 28.0)
	button.custom_minimum_size.y = column.get_combined_minimum_size().y + 28.0

# Un long travail : une barre, et rien d'autre à cliquer que « Arrêter », si c'est possible (stop).
var bar: ProgressBar

func show_work(words: String, more: String, stop := Callable()) -> void:
	_clear(words)
	bar = ProgressBar.new()
	bar.show_percentage = false
	bar.indeterminate = true
	bar.custom_minimum_size.y = 18
	rows.add_child(bar)
	text.text = more
	_safe("Arrêter" if stop.is_valid() else "Un instant…", func() -> void:
		safe_button.disabled = true
		stop.call())
	safe_button.disabled = not stop.is_valid()
	_show()

# all à 0 : on ne sait pas combien.
func work_step(words: String, done: int, all: int) -> void:
	if visible and is_instance_valid(bar) and not bar.is_queued_for_deletion():
		message.text = words
		message.show()
		bar.indeterminate = all <= 0
		bar.max_value = maxi(1, all)
		bar.value = done

var name_field: LineEdit
var place_button: Button
var _place := ""
var settings_button: Button
var _settings_from := ""
# Mondes cochés, par endroit d'où ils viennent : {chemin de l'instance: {identifiant: le monde}}.
var _ticked := {}

# Le nom, et le dossier où ranger. folders : [{"path", "name"}] ; en haut de la liste : path "".
func _name_and_place(name: String, limit: int, folders: Array, place: String) -> void:
	name_field = LineEdit.new()
	name_field.text = name
	name_field.max_length = limit
	name_field.placeholder_text = "Nom"
	name_field.accessibility_name = "Nom"
	name_field.custom_minimum_size.y = 40
	rows.add_child(name_field)
	_place = place
	if folders.is_empty():
		return
	place_button = _one_of("Dans : ", [{"path": "", "name": "Sans dossier"}] + folders, place, "Changer de lieu", func(path: String) -> void: _place = path)

# Un choix déjà fait : une ligne, et la liste seulement si on la demande. options : [{"path", "name"}] ; pick(chemin).
func _one_of(before: String, options: Array, chosen: String, words: String, pick: Callable) -> Button:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	rows.add_child(line)
	var shown: RichTextLabel = Notes._label()
	shown.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	shown.autowrap_mode = TextServer.AUTOWRAP_OFF
	line.add_child(shown)
	var flow := _flow()
	var change := _button(words, func() -> void: flow.visible = not flow.visible, line)
	flow.hide()
	var group := ButtonGroup.new()
	for option: Dictionary in options:
		var button := _toggle(option.name, option.path == chosen, flow)
		button.button_group = group
		if option.path == chosen:
			shown.text = before + option.name
		button.pressed.connect(func() -> void:
			pick.call(option.path)
			shown.text = before + option.name
			flow.hide()
			change.grab_focus())
	return change

# Les mondes à cocher (demande de l'utilisateur) : d'abord les dossiers de mondes (« Par défaut », « Versions sécurisées »…), s'il y en a
# plusieurs, puis les mondes, rangés pour la version où ils iront (world_copies.gd : group_for), un groupe par ligne et par couleur ; les
# plus récents tout en bas, sous un trait, avec ▲ : les seuls vraiment risqués. Un monde créé dans cette version mais rejoué depuis en garde
# le terrain : seules des nouveautés peuvent lui manquer.
const GROUPS := ["same", "made", "older", "newer"]
const GROUP_TIPS := {"same": "Joué en dernier dans la %s", "made": "Créé dans la %s, mais joué depuis dans une version plus récente", "older": "Plus ancien que la %s : elle sait l'ouvrir",
	"newer": "Plus récent que la %s : sa copie peut perdre des choses, ou ne pas s'ouvrir"}
# Le code couleur, en mots-clés (demande de l'utilisateur).
const GROUP_WORDS := {"same": "Même version", "made": "Rejoué depuis", "older": "Plus ancien", "newer": "▲ Plus récent"}
const EVERYWHERE := "Tous les dossiers"
var _world_panel: PanelContainer
var _warning: RichTextLabel
# Le dossier de mondes montré, par endroit : {chemin de l'instance: nom}.
var _shown_place := {}
# « Tout cocher », ou « Tout décocher » (0.1.3.4, #441) : tous les mondes montrés, donc ceux du dossier de mondes choisi ; [[bouton, monde]…].
const TICK_ALL := "Tout cocher"
const UNTICK_ALL := "Tout décocher"
var tick_button: Button
var _shown := []

func _world_box() -> void:
	_world_panel = PanelContainer.new()
	rows.add_child(_world_panel)
	foot.show()
	foot.add_child(HSeparator.new())
	var code := HFlowContainer.new()
	code.alignment = FlowContainer.ALIGNMENT_CENTER
	code.add_theme_constant_override("h_separation", 28)
	# Les deux numéros écrits après chaque nom, juste dessous.
	var key := VBoxContainer.new()
	key.add_theme_constant_override("separation", 0)
	foot.add_child(key)
	key.add_child(code)
	var numbers := Label.new()
	numbers.text = "Création du monde → Joué en dernier"
	numbers.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.add_child(numbers)
	for group: String in GROUPS:
		var word := Label.new()
		word.text = GROUP_WORDS[group]
		word.add_theme_color_override("font_color", get_theme_color("font_color", "LauncherWorld_" + group))
		code.add_child(word)
	_warning = Notes._label()
	_warning.hide()
	foot.add_child(_warning)

# Chargé seulement ici : l'écran de départ s'affiche sans rien lire du jeu (tests/ecran_depart_test.gd).
var _copies: GDScript

func _group_of(world: Dictionary, version: String) -> String:
	if _copies == null:
		_copies = load("res://scripts/world/world_copies.gd")
	return _copies.group_for(world, version)

# worlds : world_copies.gd, worlds_of ; from : l'endroit d'où ils viennent ; changed : après chaque clic.
func _show_worlds(from: String, worlds: Array, version: String, changed := Callable()) -> void:
	for old in _world_panel.get_children():
		_world_panel.remove_child(old)
		old.queue_free()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_world_panel.add_child(column)
	if worlds.is_empty():
		_line("Aucun monde ici.").reparent(column)
		return
	var places := []
	for world: Dictionary in worlds:
		if not world.place in places:
			places.append(world.place)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	top.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(top)
	var tabs := _flow()
	tabs.reparent(top)
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tick_button = _button(TICK_ALL, func() -> void: _tick_all(from, version, changed), top)
	tick_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tick_button.visible = worlds.size() > 1
	top.visible = worlds.size() > 1
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	column.add_child(list)
	if not _shown_place.get(from, EVERYWHERE) in places:
		_shown_place[from] = EVERYWHERE
	var fill := func(place: String) -> void:
		_shown_place[from] = place
		_fill_worlds(list, from, worlds.filter(func(world: Dictionary) -> bool: return place in [EVERYWHERE, world.place]), version, changed)
	if places.size() > 1:
		var group := ButtonGroup.new()
		for place: String in [EVERYWHERE] + places:
			var button := _toggle(place, place == _shown_place[from], tabs)
			button.icon = MenuImages.texture("launcher_dossier")
			button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			button.expand_icon = true
			button.add_theme_constant_override("icon_max_width", 24)
			button.custom_minimum_size.x = button.get_theme_font("font").get_string_size(place, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x + 62.0
			button.button_group = group
			button.pressed.connect(fill.bind(place))
	else:
		tabs.hide()
	fill.call(_shown_place[from])

func _fill_worlds(list: VBoxContainer, from: String, worlds: Array, version: String, changed: Callable) -> void:
	for old in list.get_children():
		list.remove_child(old)
		old.queue_free()
	_shown = []
	var ticked: Dictionary = _ticked.get_or_add(from, {})
	for group: String in GROUPS:
		var found := worlds.filter(func(world: Dictionary) -> bool: return _group_of(world, version) == group)
		if found.is_empty():
			continue
		# Dans un groupe : la version la plus récente d'abord.
		found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.name.naturalnocasecmp_to(b.name) < 0 if a.version == b.version else Launcher.older(b.version, a.version))
		if group == "newer" and list.get_child_count() > 0:
			list.add_child(HSeparator.new())
		var flow := _flow()
		flow.reparent(list)
		for world: Dictionary in found:
			var button := _toggle("%s%s · %s" % ["▲ " if group == "newer" else "", world.name, world.versions], ticked.has(world.id), flow)
			button.theme_type_variation = "LauncherWorld_" + group
			button.tooltip_text = GROUP_TIPS[group] % version
			if Folders.knows(version):
				_show_place(button, place_text(world.place))
			_shorten(button)
			_shown.append([button, world])
			button.toggled.connect(func(on: bool) -> void:
				if on:
					ticked[world.id] = world
				else:
					ticked.erase(world.id)
				_ticks_changed(version, changed))
	_name_tick_all()
	_warn(version)

func _ticks_changed(version: String, changed: Callable) -> void:
	_name_tick_all()
	_warn(version)
	if changed.is_valid():
		changed.call()

func _all_shown_ticked() -> bool:
	return not _shown.is_empty() and _shown.all(func(each: Array) -> bool: return each[0].button_pressed)

func _name_tick_all() -> void:
	tick_button.text = UNTICK_ALL if _all_shown_ticked() else TICK_ALL

func _tick_all(from: String, version: String, changed: Callable) -> void:
	var on := not _all_shown_ticked()
	for each: Array in _shown:
		each[0].set_pressed_no_signal(on)
		if on:
			_ticked[from][each[1].id] = each[1]
		else:
			_ticked[from].erase(each[1].id)
	_ticks_changed(version, changed)

# Le dossier où ce monde sera, dans une instance aux vrais dossiers (0.1.3.4) : le même que là d'où il vient ; "" : directement dans « Mes mondes ».
static func place_text(place: String) -> String:
	for start: String in ["Par défaut", "Mes mondes"]:
		if place == start:
			return ""
		place = place.trim_prefix(start + " › ")
	return place

# Plus long que la fenêtre (grand texte) : coupé ici, entier au survol.
func _shorten(button: Button) -> void:
	var most := get_viewport_rect().size.x * WIDTH - 90.0
	if button.get_combined_minimum_size().x <= most:
		return
	for part: Control in button.get_children():
		part.hide()
	button.tooltip_text = button.text + "\n" + button.tooltip_text
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.custom_minimum_size.x = most

# En petit, à droite du nom.
func _show_place(button: Button, place: String) -> void:
	if place.is_empty():
		return
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_END
	line.add_theme_constant_override("separation", 5)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(line)
	var picture := TextureRect.new()
	picture.texture = MenuImages.texture("launcher_dossier")
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(20, 20)
	var words := Label.new()
	words.text = place
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.add_theme_font_size_override("font_size", roundi(button.get_theme_font_size("font_size") * 0.8))
	words.add_theme_color_override("font_color", get_theme_color("default_color", "OrbNote"))
	for part: Control in [picture, words]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		part.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(part)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_right = -12.0
	button.custom_minimum_size.x = button.get_minimum_size().x + line.get_combined_minimum_size().x + 14.0
	button.tooltip_text += "\nIl ira dans : " + place

# Un monde coché qui peut perdre quelque chose dans cette version : dit tout de suite, sans empêcher de le copier.
func _warn(version: String) -> void:
	var found := {"made": [], "newer": []}
	for from: String in _ticked:
		for world: Dictionary in _ticked[from].values():
			var group := _group_of(world, version)
			if found.has(group):
				found[group].append(world.name)
	var lines := []
	if found.newer.size() == 1:
		lines.append("▲ « %s » : trop récent pour la %s, sa copie peut s'abîmer." % [found.newer[0], version])
	elif not found.newer.is_empty():
		lines.append("▲ %d mondes trop récents pour la %s : leurs copies peuvent s'abîmer." % [found.newer.size(), version])
	if found.made.size() == 1:
		lines.append("« %s » : rejoué depuis, des nouveautés peuvent manquer dans sa copie." % found.made[0])
	elif not found.made.is_empty():
		lines.append("%d mondes rejoués depuis : des nouveautés peuvent manquer dans leurs copies." % found.made.size())
	_warning.text = "\n".join(lines)
	_warning.visible = not lines.is_empty()

# « Copier depuis » : sources : [{"path", "name"}], la première d'abord ; read(chemin) donne ses mondes. On peut en cocher à plusieurs
# endroits : ceux d'avant le restent, et leur nombre est écrit à côté du nom.
func _worlds_from(sources: Array, read: Callable, version: String) -> void:
	_line("Mondes à copier dedans (les originaux ne bougent pas) :" if sources.size() == 1 else "Copier des mondes depuis :")
	var tabs := _flow()
	tabs.visible = sources.size() > 1
	_world_box()
	var group := ButtonGroup.new()
	var buttons_of := {}
	var show := func(path: String) -> void:
		_show_worlds(path, read.call(path), version, func() -> void:
			for source: Dictionary in sources:
				var count: int = _ticked.get(source.path, {}).size()
				buttons_of[source.path].text = source.name + (" (%d)" % count if count > 0 else ""))
	for source: Dictionary in sources:
		var button := _toggle(source.name, source == sources[0], tabs)
		button.button_group = group
		button.pressed.connect(show.bind(source.path))
		buttons_of[source.path] = button
	show.call(sources[0].path)

func _flow() -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	rows.add_child(flow)
	return flow

func _toggle(words: String, on: bool, parent: Node) -> Button:
	var button := _button(words, func() -> void: pass, parent)
	button.theme_type_variation = "LauncherTab"
	button.toggle_mode = true
	button.set_pressed_no_signal(on)
	return button

func _ask_name() -> void:
	name_field.text_submitted.connect(func(_words: String) -> void: buttons.get_child(0).pressed.emit())
	_show()
	name_field.grab_focus()
	name_field.select_all()

# settings : d'où copier les réglages, [{"path", "name"}] ; settings_from : choisi au départ. sources, read : _worlds_from.
# go(nom, dossier, [[chemin, identifiant]…] cochés, d'où viennent les réglages) renvoie "" si c'est fait, sinon ce qui ne va pas (la
# question reste).
func ask_instance(version: String, name: String, limit: int, folders: Array, place: String, settings: Array, settings_from: String, sources: Array, read: Callable, go: Callable) -> void:
	_clear("Nouvelle instance · version du jeu " + version)
	_name_and_place(name, limit, folders, place)
	_settings_from = settings_from
	settings_button = _one_of("Réglages, touches et personnage copiés depuis : ", settings, settings_from, "Changer", func(path: String) -> void: _settings_from = path)
	_worlds_from(sources, read, version)
	_button("Créer", func() -> void: _try(go.bind(_all_ticked(), _settings_from)))
	_safe("Annuler", close)
	_ask_name()

# go(nom, dossier), pareil : renommer et ranger une instance ou un dossier ; un nouveau dossier. more : à lire avant, sous le titre.
func ask_name(words: String, name: String, limit: int, folders: Array, place: String, go: Callable, button := "Enregistrer", more := "") -> void:
	_clear(words)
	_name_and_place(name, limit, folders, place)
	text.text = more
	_button(button, func() -> void: _try(go))
	_safe("Annuler", close)
	_ask_name()

func _all_ticked() -> Array:
	var result := []
	for path: String in _ticked:
		for id: String in _ticked[path]:
			result.append([path, id, _ticked[path][id].name])
	return result

func _try(go: Callable) -> void:
	# bind ajoute à la fin : go(nom, dossier, mondes cochés).
	var wrong: String = go.call(name_field.text, _place)
	message.text = wrong
	message.visible = not wrong.is_empty()
	if wrong.is_empty():
		close()

# Copier des mondes : où, puis lesquels (rangés pour la version de l'endroit choisi). targets : [{"path", "name", "version"}] ;
# go(chemin, identifiants) ; back : la question d'avant, sinon tout se ferme.
func ask_copy_to(question: String, worlds: Array, targets: Array, go: Callable, back := Callable()) -> void:
	_clear(question)
	if worlds.is_empty() or targets.is_empty():
		_line("Aucun monde ici." if worlds.is_empty() else "Pour les copier ailleurs, créer d'abord une autre instance.")
		_safe("Fermer", close)
		_show()
		return
	if worlds.size() == 1:
		_ticked[""] = {worlds[0].id: worlds[0]}
	var where := _line("Copier les mondes cochés dans :")
	var tabs := _flow()
	where.visible = not back.is_valid()
	tabs.visible = where.visible
	_world_box()
	var group := ButtonGroup.new()
	var chosen := {}
	var copy := _button("Copier", func() -> void:
		var ids: Array = _ticked[""].keys()
		if ids.is_empty():
			message.text = "Cocher d'abord un monde."
			message.show()
			return
		close()
		go.call(chosen.path, ids))
	var choose := func(target: Dictionary) -> void:
		chosen.path = target.path
		copy.text = "Copier dans « %s »" % target.name
		_show_worlds("", worlds, target.version, message.hide)
	for target: Dictionary in targets:
		var button := _toggle("%s · %s" % [target.name, target.version], target == targets[0], tabs)
		button.button_group = group
		button.pressed.connect(choose.bind(target))
	choose.call(targets[0])
	text.text = "Les originaux ne bougent pas." if back.is_valid() else "Les originaux restent ici."
	_safe("Retour" if back.is_valid() else "Fermer", back if back.is_valid() else close)
	_show()

# Pendant qu'un choix se fait : plus rien à cliquer.
func wait(words: String) -> void:
	for button: Button in find_children("*", "Button", true, false):
		button.disabled = true
	message.text = words
	message.show()

func focus_first() -> void:
	safe_button.grab_focus()

func close() -> void:
	if not visible:
		return
	visible = false
	if is_instance_valid(_from) and _from.is_visible_in_tree():
		_from.grab_focus()

func _dismiss() -> void:
	close()
	dismissed.emit()

func _answer(go: Callable, only_last: bool) -> void:
	close()
	go.call(only_last)

func _clear(words: String) -> void:
	title.text = words
	message.text = ""
	message.hide()
	text.text = ""
	_ticked = {}
	_shown_place = {}
	foot.hide()
	for old in foot.get_children():
		foot.remove_child(old)
		old.queue_free()
	for parent: Node in [rows, buttons]:
		for child in parent.get_children():
			parent.remove_child(child)
			child.queue_free()

# Texte tel quel, jamais lu comme des balises : c'est le nom d'un monde.
func _line(words: String) -> RichTextLabel:
	var label: RichTextLabel = Notes._label()
	label.text = words
	rows.add_child(label)
	return label

func _button(words: String, action: Callable, parent: Node = buttons) -> Button:
	var button := Button.new()
	button.text = words
	button.pressed.connect(action)
	parent.add_child(button)
	if attach_sound.is_valid():
		attach_sound.call(button)
	return button

func _safe(words: String, action: Callable) -> void:
	safe_button = _button(words, action)

func _show() -> void:
	if not visible:
		_from = get_viewport().gui_get_focus_owner()
	visible = true
	_shown_at = Time.get_ticks_msec()
	text.visible = not text.text.is_empty()
	scroll.scroll_vertical = 0
	focus_first()
	_fit.call_deferred()

func _fit() -> void:
	if not visible:
		return
	var view := get_viewport_rect().size
	box.custom_minimum_size.x = view.x * WIDTH
	var around := box.get_combined_minimum_size().y - scroll.get_combined_minimum_size().y
	scroll.custom_minimum_size.y = minf(rows.get_combined_minimum_size().y, maxf(80.0, view.y * 0.92 - around))
