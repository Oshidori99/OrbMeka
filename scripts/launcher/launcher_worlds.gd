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

# La couleur d'un autre style du thème, qui le suit : avec « Automatique » (#485), Windows en change pendant qu'une question ou une page est ouverte.
static func tint(label: Label, color: String, style: String) -> void:
	var dress := func() -> void:
		var now := label.get_theme_color(color, style)
		# Seulement si elle change : la poser prévient aussi « theme_changed ».
		if label.get_theme_color("font_color") != now:
			label.add_theme_color_override("font_color", now)
	label.theme_changed.connect(dress)
	# Déjà à l'écran : rien ne le préviendra avant le prochain changement.
	if label.is_inside_tree():
		dress.call()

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

func _fill_big(button: Button, choice: Array, side := BIG_IMAGE) -> void:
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
	picture.custom_minimum_size.y = side
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(picture)
	for part: Array in [[choice[1], 1.25, "RichTextLabel"], [choice[2], 1.0, "OrbNote"]]:
		var label := Label.new()
		label.text = part[0]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override("font_size", roundi(get_theme_font_size("normal_font_size", part[2]) * part[1]))
		tint(label, "default_color", part[2])
		column.add_child(label)
	column.minimum_size_changed.connect(func() -> void: button.custom_minimum_size.y = column.get_combined_minimum_size().y + 28.0)
	button.custom_minimum_size.y = column.get_combined_minimum_size().y + 28.0

# « Copier » ou « Raccourci » (OrbMeka Bureau 0.3, #451) : deux boutons en image, toujours en vue sous la liste. actions : ce que fait chacun. L'image à gauche des mots :
# au-dessus, ils cachaient la liste des mondes sur un écran de 720 points de haut.
const PAIR_IMAGE := 46.0
const PAIR := [["launcher_copier_mondes", "Copier", "Deux mondes à part"], ["launcher_monde_raccourci", "Raccourci", "Le même monde, partagé"]]
var pair: HBoxContainer

func _pair(actions: Array) -> void:
	pair = HBoxContainer.new()
	pair.add_theme_constant_override("separation", 14)
	foot.add_child(pair)
	for index in range(2):
		var button := _button("", actions[index], pair)
		button.theme_type_variation = "LauncherTile"
		button.accessibility_name = "%s, %s" % [PAIR[index][1], PAIR[index][2]]
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override("separation", 14)
		button.add_child(line)
		var picture := TextureRect.new()
		picture.texture = MenuImages.texture(PAIR[index][0])
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.custom_minimum_size = Vector2(PAIR_IMAGE, PAIR_IMAGE)
		line.add_child(picture)
		var words := VBoxContainer.new()
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_theme_constant_override("separation", 0)
		line.add_child(words)
		for part in range(1, 3):
			var label := Label.new()
			label.text = PAIR[index][part]
			words.add_child(label)
			if part == 2:
				tint(label, "default_color", "OrbNote")
		for each: Node in button.find_children("*", "Control", true, false):
			each.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
		button.custom_minimum_size = line.get_combined_minimum_size() + Vector2(24.0, 14.0)
		# Textes agrandis (Paramètres → Vidéo) : le bouton grandit avec eux.
		line.minimum_size_changed.connect(func() -> void: button.custom_minimum_size = line.get_combined_minimum_size() + Vector2(24.0, 14.0))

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
# Dit de l'instance, pas du monde (remarque de l'utilisateur, 28.12) : « trop récent » se lisait comme un défaut du monde.
const TOO_OLD := "« %s » est dans la version du jeu %s, trop ancienne pour"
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
# Où iront les mondes (ask_copy) : {"path", "name", "version", …} ; {} : une instance pas encore créée.
var _arrival := {}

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
		tint(word, "font_color", "LauncherWorld_" + group)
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
			button.tooltip_text = "Ses statistiques ne se lisent pas : sa copie peut perdre des choses, ou ne pas s'ouvrir" if world.lost else GROUP_TIPS[group] % version if group != "newer" or _arrival.get("path", "").is_empty() else TOO_OLD % [_arrival.name, version] + " ce monde : sa copie peut perdre des choses, ou ne pas s'ouvrir"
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
	tint(words, "default_color", "OrbNote")
	for part: Control in [picture, words]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		part.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(part)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_right = -12.0
	button.custom_minimum_size.x = button.get_minimum_size().x + line.get_combined_minimum_size().x + 14.0
	button.tooltip_text += "\nIl ira dans : " + place

# Un monde coché qui peut perdre quelque chose dans cette version : dit tout de suite, sans empêcher de le copier. Un raccourci ne le fait jamais changer de version.
func _warn(version: String) -> void:
	var found := {"made": [], "newer": []}
	var lost := []
	if choosing:
		_show_choice()
	for from: String in _ticked:
		if linked and _links_from(from):
			continue
		for world: Dictionary in _ticked[from].values():
			var group := _group_of(world, version)
			if world.lost:
				lost.append(world.name)
			elif found.has(group):
				found[group].append(world.name)
	var lines := []
	if not lost.is_empty():
		lines.append("▲ « %s » : ses statistiques ne se lisent pas, sa copie peut s'abîmer." % lost[0] if lost.size() == 1 else "▲ Les statistiques de %d de ces mondes ne se lisent pas : leurs copies peuvent s'abîmer." % lost.size())
	if not found.newer.is_empty():
		var place: String = "La version du jeu %s est trop ancienne pour" % version if _arrival.get("path", "").is_empty() else TOO_OLD % [_arrival.name, version]
		lines.append("▲ %s %s" % [place, "« %s » : sa copie peut s'abîmer." % found.newer[0] if found.newer.size() == 1 else "%d de ces mondes : leurs copies peuvent s'abîmer." % found.newer.size()])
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

# « Nouvelle instance » : des copies, ou des raccourcis ? Demandé seulement pour les mondes d'autres instances ; ceux des anciennes versions du jeu se copient toujours.
var choosing := false
var linked := false
# Le jeu d'avant la 0.1.3.11 ne montre pas les raccourcis : le bureau, si (choix de l'utilisateur, 28.12).
const ONLY_HERE := "En version du jeu %s, un raccourci se voit seulement dans « Stockage », pas encore dans « Mes mondes ». Pour jouer à ce monde, ouvre son instance."
var _only_here := ""

# D'où viennent les mondes de « Nouvelle instance » : [{"path", "name", "version"}].
var _sources := []

# Un raccourci peut-il mener là ? Jamais dans les anciennes versions du jeu, ni dans une instance d'avant la 0.1.3.4 : ses mondes se copient.
func _links_from(from: String) -> bool:
	return not from.is_empty() and _sources.any(func(each: Dictionary) -> bool: return each.path == from and Folders.knows(each.version))

func _choose_pair(on: bool, version: String) -> void:
	linked = on
	_warn(version)

func _show_choice() -> void:
	pair.visible = _ticked.keys().any(func(from: String) -> bool: return _links_from(from) and not _ticked[from].is_empty())
	for index in range(2):
		pair.get_child(index).set_pressed_no_signal(linked == (index == 1))
	var words := []
	if linked and pair.visible:
		var copied := _sources.filter(func(each: Dictionary) -> bool: return not _links_from(each.path) and not _ticked.get(each.path, {}).is_empty()).map(func(each: Dictionary) -> String: return "« %s »" % each.name)
		if not copied.is_empty():
			words.append("Les mondes de %s seront copiés : pas de raccourci vers eux." % ", ".join(copied))
		if not _only_here.is_empty():
			words.append(_only_here)
	text.text = " ".join(words)
	text.visible = not text.text.is_empty()

# settings : d'où copier les réglages, [{"path", "name"}] ; settings_from : choisi au départ. sources, read : _worlds_from, _sources.
# shows : cette version du jeu montre les raccourcis dans « Mes mondes » (world_shortcuts.gd : shown_in) ; sinon, c'est dit.
# go(nom, dossier, [[chemin, identifiant]…] cochés, d'où viennent les réglages, des raccourcis ?) renvoie "" si c'est fait, sinon ce qui ne va pas (la
# question reste).
func ask_instance(version: String, name: String, limit: int, folders: Array, place: String, settings: Array, settings_from: String, sources: Array, read: Callable, go: Callable, shows := false) -> void:
	_clear("Nouvelle instance · version du jeu " + version)
	_name_and_place(name, limit, folders, place)
	_settings_from = settings_from
	settings_button = _one_of("Réglages, touches et personnage copiés depuis : ", settings, settings_from, "Changer", func(path: String) -> void: _settings_from = path)
	_sources = sources
	_worlds_from(sources, read, version)
	_only_here = "" if shows else ONLY_HERE % version
	_pair([_choose_pair.bind(false, version), _choose_pair.bind(true, version)])
	for button: Button in pair.get_children():
		button.toggle_mode = true
	choosing = true
	_show_choice()
	_button("Créer", func() -> void: _try(go.bind(_all_ticked(), _settings_from, linked and pair.visible)))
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

# Lesquels de ces mondes copier dans target ({"path", "name", "version"}) ; go(identifiants) ; back : la question d'avant.
func ask_which(question: String, worlds: Array, target: Dictionary, go: Callable, back: Callable) -> void:
	_clear(question)
	if worlds.is_empty():
		_line("Aucun monde ici.")
		_safe("Fermer", close)
		_show()
		return
	_arrival = target
	if worlds.size() == 1:
		_ticked[""] = {worlds[0].id: worlds[0]}
	_world_box()
	_button("Copier dans « %s »" % target.name, func() -> void:
		if _some_ticked(""):
			var ids: Array = _ticked[""].keys()
			close()
			go.call(ids))
	_show_worlds("", worlds, target.version, message.hide)
	text.text = "Les originaux ne bougent pas."
	_safe("Retour", back)
	_show()

func _some_ticked(from: String) -> bool:
	if not _ticked.get(from, {}).is_empty():
		return true
	message.text = "Cocher d'abord un monde."
	message.show()
	return false

# --- Copier des mondes d'une instance à l'autre ---
# « On ne sait pas dans quel sens ça va » (remarque de l'utilisateur, 28.12) : envoyer ou apporter, puis d'où → vers où en images, la version du jeu sous chaque nom.
# L'instance se choisit avant les mondes : leurs couleurs en dépendent, et une longue liste ne la cache pas.
const SEND := "envoyer"
const TAKE := "apporter"
const SIDE := 48.0

# D'où → vers où : l'image, le nom et la version du jeu de chaque instance. Celle d'arrivée, plus ancienne que l'autre, est de la couleur des mondes trop récents.
func _show_ends(line: HBoxContainer, from: Dictionary, to: Dictionary) -> void:
	for old in line.get_children():
		line.remove_child(old)
		old.queue_free()
	_place_side(line, from, false)
	var arrow := Label.new()
	arrow.text = "→"
	arrow.add_theme_font_size_override("font_size", 52)
	line.add_child(arrow)
	tint(arrow, "font_color", "LauncherWorld_same")
	_place_side(line, to, Launcher.older(to.version, from.version))

func _place_side(parent: Node, place: Dictionary, older: bool) -> void:
	var picture := TextureRect.new()
	picture.texture = MenuImages.texture(place.image)
	picture.custom_minimum_size = Vector2(SIDE, SIDE)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	parent.add_child(picture)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	parent.add_child(words)
	var title_label := Label.new()
	title_label.text = place.name
	words.add_child(title_label)
	title_label.add_theme_font_size_override("font_size", roundi(title_label.get_theme_font_size("font_size") * 1.4))
	# Un nom très long : coupé, entier au survol ; les deux côtés et la flèche restent sur une ligne.
	var most := (get_viewport_rect().size.x * WIDTH - 2.0 * SIDE - 220.0) / 2.0
	if title_label.get_combined_minimum_size().x > most:
		title_label.clip_text = true
		title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		title_label.custom_minimum_size.x = most
		title_label.tooltip_text = place.name
		title_label.mouse_filter = Control.MOUSE_FILTER_PASS
	var version_label := Label.new()
	version_label.text = ("▲ " if older else "") + "version du jeu " + place.version
	words.add_child(version_label)
	tint(version_label, "font_color" if older else "default_color", "LauncherWorld_newer" if older else "OrbNote")

# here et others : {"path", "name", "version", "image", "shows": son jeu montre les raccourcis} ; others : dans l'ordre de la page, les anciennes versions du jeu en
# dernier, choisies d'avance seulement s'il n'y a rien d'autre. read(chemin) : ses mondes. go(d'où, vers où, {identifiant: monde} cochés, des raccourcis ?).
# way : SEND, TAKE, ou "" : apporter dans une instance vide, envoyer sinon.
func ask_copy(here: Dictionary, others: Array, read: Callable, go: Callable, way := "") -> void:
	_clear("Copier des mondes")
	if others.is_empty():
		_line("Pour les copier ailleurs, créer d'abord une autre instance.")
		_safe("Fermer", close)
		_show()
		return
	var own: Array = read.call(here.path)
	if way.is_empty():
		way = TAKE if own.is_empty() else SEND
	var sends := way == SEND
	var ways := _flow()
	ways.alignment = FlowContainer.ALIGNMENT_CENTER
	var two := ButtonGroup.new()
	for each: Array in [[SEND, "Envoyer les mondes de « %s »"], [TAKE, "Apporter des mondes dans « %s »"]]:
		var button := _toggle(each[1] % here.name, way == each[0], ways)
		button.button_group = two
		button.pressed.connect(func() -> void: ask_copy.call_deferred(here, others, read, go, each[0]))
	var panel := PanelContainer.new()
	rows.add_child(panel)
	var middle := HBoxContainer.new()
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.add_theme_constant_override("separation", 28)
	panel.add_child(middle)
	_line("1. Choisis où les envoyer :" if sends else "1. Choisis d'où ils viennent :")
	var tabs := _flow()
	_line("2. Coche les mondes à envoyer :" if sends else "2. Coche les mondes à apporter :")
	_world_box()
	var ends := {}
	var send := func(link: bool) -> void:
		if _some_ticked(ends.from.path):
			var picked: Dictionary = _ticked[ends.from.path]
			close()
			go.call(ends.from.path, ends.to.path, picked, link)
	_pair([send.bind(false), send.bind(true)])
	var copy := _button("", send.bind(false))
	var choose := func(other: Dictionary) -> void:
		ends.from = here if sends else other
		ends.to = other if sends else here
		_arrival = ends.to
		if not sends:
			# Un seul endroit à la fois : celui que montre la flèche.
			_ticked = {}
		_show_ends(middle, ends.from, ends.to)
		title.text = "Copier des mondes : « %s » → « %s »" % [ends.from.name, ends.to.name]
		copy.text = "Copier dans « %s »" % ends.to.name
		pair.visible = links(ends.from, ends.to)
		copy.visible = not pair.visible
		text.text = _about_links(ends.from, ends.to)
		var worlds: Array = own if sends else read.call(other.path)
		if worlds.size() == 1:
			_ticked[ends.from.path] = {worlds[0].id: worlds[0]}
		_show_worlds(ends.from.path, worlds, ends.to.version, message.hide)
	var start: Dictionary = others[0]
	for other: Dictionary in others:
		if not other.path.is_empty() and (not Launcher.older(other.version, here.version) if sends else not read.call(other.path).is_empty()):
			start = other
			break
	var group := ButtonGroup.new()
	for other: Dictionary in others:
		var button := _toggle("%s · %s" % [other.name, other.version], other == start, tabs)
		button.button_group = group
		button.icon = MenuImages.texture(other.image)
		button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		button.add_theme_constant_override("icon_max_width", 28)
		button.pressed.connect(choose.bind(other))
	choose.call(start)
	_safe("Fermer", close)
	_show()

# Un raccourci d'ici à là ? Jamais vers les mondes des anciennes versions du jeu, ni d'une instance d'avant les vrais dossiers de mondes (world_shortcuts.gd : _aimed).
static func links(from: Dictionary, to: Dictionary) -> bool:
	return not from.path.is_empty() and not to.path.is_empty() and Folders.knows(from.version)

static func _about_links(from: Dictionary, to: Dictionary) -> String:
	if links(from, to):
		return "Les originaux ne bougent pas." if to.shows else ONLY_HERE % to.version
	if from.path.is_empty() or to.path.is_empty():
		return "Avec les anciennes versions du jeu : seulement des copies. Les originaux ne bougent pas."
	return "Seulement des copies : pour un raccourci, « %s » doit être en version du jeu %s ou plus." % [from.name, Folders.SINCE]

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
	choosing = false
	linked = false
	_shown_place = {}
	_arrival = {}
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
