extends ColorRect
# 0.1.3.2 (#440) : les deux questions du launcher sur les mondes, par-dessus la page, comme le « i » (launcher_notes.gd) :
# - avant de jouer dans une version plus ancienne, si des mondes ont déjà beaucoup de copies : tout garder, ou les dernières ;
# - au retour : pour chaque monde joué là-bas, garder la partie ou revenir à avant.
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
