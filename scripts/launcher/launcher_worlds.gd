extends ColorRect
# 0.1.3.2 (#440) : les deux questions du launcher sur les mondes, par-dessus la page, comme le « i » (launcher_notes.gd) :
# - avant de jouer dans une version plus ancienne, si des mondes ont déjà beaucoup de copies : tout garder, ou les dernières ;
# - au retour : pour chaque monde joué là-bas, garder la partie ou revenir à avant.
# Et celles des instances (0.1.3.3, #442) : version trop ancienne, nouvelle instance, nom et place, mondes à copier.
# Il ne fait que demander : les copies elles-mêmes sont faites par launcher_page.gd avec scripts/world/world_copies.gd.
# Échap et le bouton choisi au départ ne changent jamais rien.
const Notes = preload("res://scripts/launcher/launcher_notes.gd")
const WIDTH := 0.76

# « Décider plus tard », ou Échap : les choix restent à faire.
signal dismissed

var box: PanelContainer
var title: RichTextLabel
var scroll: ScrollContainer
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
	for part: Control in [rows, text, message, buttons]:
		part.minimum_size_changed.connect(_fit)
	resized.connect(_fit)

func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel") and not event.is_echo():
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

# Une question simple : buttons = [[texte, action]…] ; le dernier bouton, « Annuler », ne change rien.
func ask(words: String, more: String, answers: Array, cancel := "Annuler") -> void:
	_clear(words)
	text.text = more
	for answer: Array in answers:
		_button(answer[0], func() -> void:
			close()
			answer[1].call())
	_safe(cancel, close)
	_show()

var name_field: LineEdit
var place_button: Button
var _place := ""
# Mondes cochés, par endroit d'où ils viennent : {chemin de l'instance: {identifiant: true}}.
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
	# L'endroit est déjà choisi (le plus où l'on a cliqué) : une ligne, et la liste seulement si on la demande.
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	rows.add_child(line)
	var where: RichTextLabel = Notes._label()
	where.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	where.autowrap_mode = TextServer.AUTOWRAP_OFF
	line.add_child(where)
	var flow := _flow()
	flow.hide()
	place_button = _button("Changer de lieu", func() -> void: flow.visible = not flow.visible, line)
	var group := ButtonGroup.new()
	for folder: Dictionary in [{"path": "", "name": "Sans dossier"}] + folders:
		var button := _toggle(folder.name, folder.path == place, flow)
		button.button_group = group
		if folder.path == place:
			where.text = "Dans : " + folder.name
		button.pressed.connect(func() -> void:
			_place = folder.path
			where.text = "Dans : " + folder.name
			flow.hide()
			place_button.grab_focus())

# Les mondes à cocher d'un endroit : [{"id", "name", "versions"}] ; changed : après chaque clic.
func _worlds_to_tick(from: String, worlds: Array, flow: HFlowContainer, changed := Callable()) -> void:
	var ticked: Dictionary = _ticked.get_or_add(from, {})
	for world: Dictionary in worlds:
		_toggle("%s · %s" % [world.name, world.versions], ticked.has(world.id), flow).toggled.connect(func(on: bool) -> void:
			if on:
				ticked[world.id] = true
			else:
				ticked.erase(world.id)
			if changed.is_valid():
				changed.call())

# « Copier depuis » : sources : [{"path", "name"}], la première d'abord ; read(chemin) donne ses mondes. On peut en cocher à plusieurs
# endroits : ceux d'avant le restent, et leur nombre est écrit à côté du nom.
func _worlds_from(sources: Array, read: Callable) -> void:
	_line("Mondes à copier dedans (les originaux ne bougent pas) :" if sources.size() == 1 else "Copier des mondes depuis :")
	var tabs := _flow()
	tabs.visible = sources.size() > 1
	var panel := PanelContainer.new()
	rows.add_child(panel)
	var worlds := _flow()
	worlds.reparent(panel)
	var group := ButtonGroup.new()
	var buttons_of := {}
	var show := func(path: String) -> void:
		for old in worlds.get_children():
			worlds.remove_child(old)
			old.queue_free()
		var found: Array = read.call(path)
		_worlds_to_tick(path, found, worlds, func() -> void:
			for source: Dictionary in sources:
				var count: int = _ticked.get(source.path, {}).size()
				buttons_of[source.path].text = source.name + (" (%d)" % count if count > 0 else ""))
		if found.is_empty():
			var none: RichTextLabel = Notes._label()
			none.text = "Aucun monde ici."
			none.autowrap_mode = TextServer.AUTOWRAP_OFF
			worlds.add_child(none)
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

# sources, read : _worlds_from. go(nom, dossier, [[chemin, identifiant]…] cochés) renvoie "" si c'est fait, sinon ce qui ne va pas (la
# question reste).
func ask_instance(version: String, name: String, limit: int, folders: Array, place: String, sources: Array, read: Callable, go: Callable) -> void:
	_clear("Nouvelle instance · version " + version)
	_name_and_place(name, limit, folders, place)
	_worlds_from(sources, read)
	text.text = "Tes réglages, tes touches et ton personnage sont copiés aussi ; ensuite, chaque instance garde les siens."
	_button("Créer", func() -> void: _try(go.bind(_all_ticked())))
	_safe("Annuler", close)
	_ask_name()

# go(nom, dossier), pareil : renommer et ranger une instance ou un dossier ; un nouveau dossier.
func ask_name(words: String, name: String, limit: int, folders: Array, place: String, go: Callable, button := "Enregistrer") -> void:
	_clear(words)
	_name_and_place(name, limit, folders, place)
	text.text = ""
	_button(button, func() -> void: _try(go))
	_safe("Annuler", close)
	_ask_name()

func _all_ticked() -> Array:
	var result := []
	for path: String in _ticked:
		for id: String in _ticked[path]:
			result.append([path, id])
	return result

func _try(go: Callable) -> void:
	# bind ajoute à la fin : go(nom, dossier, mondes cochés).
	var wrong: String = go.call(name_field.text, _place)
	message.text = wrong
	message.visible = not wrong.is_empty()
	if wrong.is_empty():
		close()

# Copier des mondes : on coche, puis on clique sur l'instance d'arrivée. targets : [{"path", "name", "version"}] ; go(chemin, identifiants).
func ask_copy_to(name: String, worlds: Array, targets: Array, go: Callable) -> void:
	_clear("Mondes de « %s »" % name)
	if worlds.size() == 1:
		_ticked[""] = {worlds[0].id: true}
	_worlds_to_tick("", worlds, _flow())
	if worlds.is_empty():
		_line("Aucun monde ici.")
	elif targets.is_empty():
		_line("Pour les copier ailleurs, créer d'abord une autre instance.")
	else:
		_line("Copier les mondes cochés dans :")
		var flow := _flow()
		for target: Dictionary in targets:
			_button("%s · %s" % [target.name, target.version], func() -> void:
				var ids: Array = _ticked[""].keys()
				if ids.is_empty():
					message.text = "Cocher d'abord un monde."
					message.show()
					return
				close()
				go.call(target.path, ids), flow)
	text.text = "" if worlds.is_empty() or targets.is_empty() else "Les originaux restent ici."
	_safe("Fermer", close)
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
	for parent: Node in [rows, buttons]:
		for child in parent.get_children():
			parent.remove_child(child)
			child.queue_free()

# Texte tel quel, jamais lu comme des balises : c'est le nom d'un monde.
func _line(words: String) -> void:
	var label: RichTextLabel = Notes._label()
	label.text = words
	rows.add_child(label)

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
