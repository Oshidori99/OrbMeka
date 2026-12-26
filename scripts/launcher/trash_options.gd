extends Control
# Les paramètres de la Poubelle (0.1.3.6, #444) : au bout de combien de jours une chose s'efface toute seule ; « Jamais » : seulement par le joueur.
# Moins de jours n'efface rien tout de suite (trash_bin.gd : _verdict). Posé par start_screen.gd sous le titre.
const Bin = preload("res://scripts/launcher/trash_bin.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const CHOICES := {7: "7 jours", 30: "30 jours", 60: "60 jours", 90: "90 jours", 365: "1 an", 0: "Jamais"}

# Sur le Web, à regarder seulement (windows_preview.gd).
var filled := Callable()
var choices: HFlowContainer
var words: Label
var note: Label

func _ready() -> void:
	name = "TrashOptions"
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 22)
	center.add_child(column)
	var picture := TextureRect.new()
	picture.texture = MenuImages.texture("launcher_depart_poubelle")
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(170, 170)
	column.add_child(picture)
	words = _label("Effacer pour toujours au bout de :", column)
	choices = HFlowContainer.new()
	choices.alignment = FlowContainer.ALIGNMENT_CENTER
	choices.add_theme_constant_override("h_separation", 10)
	choices.add_theme_constant_override("v_separation", 10)
	column.add_child(choices)
	note = _label("", column)
	resized.connect(func() -> void: column.custom_minimum_size.x = minf(size.x - 44.0, 900.0))

func _label(text: String, parent: Node) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func use_theme(made: Theme, _mode: String) -> void:
	theme = made
	note.add_theme_color_override("font_color", get_theme_color("default_color", "OrbNote"))

func open() -> void:
	for old in choices.get_children():
		choices.remove_child(old)
		old.queue_free()
	var now := Bin.days()
	# Un nombre écrit à la main dans le fichier reste, et se voit.
	var all := CHOICES.duplicate() if CHOICES.has(now) else {now: "%d jours" % now}.merged(CHOICES)
	var group := ButtonGroup.new()
	for days: int in all:
		var button := Button.new()
		button.text = all[days]
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = days == now
		button.custom_minimum_size = Vector2(126, 54)
		button.pressed.connect(choose.bind(days))
		choices.add_child(button)
	_show_note("")
	if filled.is_valid():
		filled.call()

func focus_first() -> void:
	for button: Button in choices.get_children():
		if button.button_pressed:
			button.grab_focus()

func choose(days: int) -> void:
	if Bin.set_days(days):
		_show_note("")
		return
	open()
	focus_first()
	_show_note(Bin.last_error)

func _show_note(wrong: String) -> void:
	note.text = wrong if not wrong.is_empty() else ("Rien ne s'efface tout seul." if Bin.days() == 0 else "Toujours annoncé avant, au moins un jour.")
