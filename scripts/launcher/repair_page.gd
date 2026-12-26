extends Control
# La page « Réparer » (0.1.3.6, #450), une application du bureau (#479) : choisir quoi (« Organisation des fichiers », seul pour l'instant), regarder (rien
# ne change), voir ce qui ne va pas, réparer d'un clic, puis ce qui a été fait et où sont les copies. Tout se voit en direct : chaque instance regardée,
# chaque chose trouvée, puis réparée. Les règles sont dans repair.gd, lancées dans un fil : la page ne se fige pas. Posée par start_screen.gd sous le titre.
const Instances = preload("res://scripts/launcher/instances.gd")
const Repair = preload("res://scripts/launcher/repair.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")

# Des mondes sont réparés : le jeu relit les siens.
signal worlds_changed
# Des réglages, la bibliothèque ou la fiche de l'instance ouverte ici sont réparés : ceux gardés en mémoire les écraseraient au prochain enregistrement.
signal restart_wanted

enum {START, LOOKING, GOOD, FOUND, FIXING, DONE}
# Au départ, ce qui se répare (demande de l'utilisateur, #479) : un panneau par choix, comme sur le bureau : son nom, sa phrase, son image.
const FILES := ["Organisation des fichiers", "Un monde a disparu ?\nUne instance ne s'ouvre plus ?\nRegarder ne change rien.", "launcher_reparer"]
const CHOICE_SIZE := Vector2(400, 400)
const HEADINGS := {LOOKING: "OrbMeka regarde…", GOOD: "Tout va bien : tes mondes et tes instances sont en ordre.", FOUND: "Voilà ce qui ne va pas :", FIXING: "OrbMeka répare…"}
const NOTES := {LOOKING: "Regarder ne change rien.", GOOD: "", FIXING: "Une copie de tout est faite avant. Rien n'est effacé."}
# L'image d'un problème, d'après son genre (repair.gd) ; les autres : un monde.
const IMAGES := {"folder": "launcher_dossier", "subfolders": "launcher_dossier", "plan": "launcher_dossier", "arrange": "launcher_dossier", "note": "launcher_instance",
	"open": "launcher_instance", "newer": "launcher_instance", "version": "launcher_instance", "inside": "launcher_instance", "held": "launcher_instance", "settings": "reglage_generaux",
	"launcher": "launcher_depart_launcher", "return": "launcher_depart_launcher", "waiting": "launcher_depart_launcher"}
const IN_MEMORY := ["settings", "launcher", "note", "return"]
const EDGE := 22
# Au-delà, ce qui attend d'être montré vient d'un coup.
const WAITING_MOST := 12

# Elle regarde ou répare : rien d'autre ne doit toucher aux mondes ni aux réglages (start_screen.gd).
var working := false
# Vrai tant que le launcher copie ou range des mondes : elle attend.
var busy_elsewhere := Callable()
# Sur le Web, à regarder seulement (windows_preview.gd) : ces problèmes-là, sans rien lire sur le disque et sans fil. La forme de ceux de Repair.look :
# {"id": "<instance>|<genre>|<monde>" (le genre choisit l'image : base, list, settings…), "where": l'instance, "words": ce qui ne va pas, "why": ce qui sera
# fait, "can": réparable}. filled : appelé chaque fois que la page est remplie.
var examples := []
var filled := Callable()
var state := START
# Les problèmes affichés ; "done" en plus, une fois réparés ou non ; "now" : en cours de réparation.
var shown := []
# Les endroits regardés : {"id", "where"} ; le dernier l'est encore, tant qu'elle regarde.
var looked := []
# Au moins ce temps (s) entre deux nouvelles lignes, pour les voir arriver ; le travail, lui, n'attend pas.
var pace := 0.12
var margin: MarginContainer
var choices: ScrollContainer
var choices_row: HBoxContainer
var files_button: Button
var results: VBoxContainer
var heading: Label
var bar: ProgressBar
var doing: Label
var scroll: ScrollContainer
var list: VBoxContainer
var note: Label
var kept_button: Button
var again_button: Button
var fix_button: Button
# « Ouvrir mes dossiers », au choix et sous la liste.
var folder_buttons := []
# Sur tout l'écran pendant qu'elle répare : on ne part pas au milieu.
var cover: Control
var _worker: Thread
# Ce que le fil a dit et qui n'est pas encore montré : [[quoi, problème]…] (« step » : la barre, dans le même ordre), dont _waiting lignes ; puis ce qu'il rend.
var _events := []
var _waiting := 0
var _result: Variant = null
var _next := 0.0
# {endroit: {"box", "mark"}} et {problème: sa ligne}.
var _groups := {}
var _lines := {}
var _mode := "dark"

func _ready() -> void:
	name = "RepairPage"
	# Les images sont bien plus grandes que leur place.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	margin = MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, EDGE)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_choices(margin)
	_build_results(margin)
	cover = Control.new()
	cover.top_level = true
	cover.mouse_default_cursor_shape = Control.CURSOR_WAIT
	add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visibility_changed.connect(_left)
	set_process(false)
	_show(START)

func _build_choices(parent: Node) -> void:
	choices = _scroll(parent)
	choices_row = HBoxContainer.new()
	choices_row.add_theme_constant_override("separation", EDGE)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", EDGE)
	_center(choices).add_child(column)
	column.add_child(choices_row)
	files_button = _choice(FILES, look)
	_folder_button(column).size_flags_horizontal = Control.SIZE_SHRINK_CENTER

# Les dossiers du joueur, dans l'explorateur : OrbMeka et OrbMeka-bureau (demande de l'utilisateur, #479).
func _folder_button(parent: Node) -> Button:
	var button := _button("Ouvrir mes dossiers", parent, func() -> void: Instances.Folders.Files.show(Instances.common.get_base_dir()), "launcher_ouvrir_dossier")
	folder_buttons.append(button)
	return button

func _choice(about: Array, action: Callable) -> Button:
	var tile := Button.new()
	tile.theme_type_variation = "LauncherTile"
	tile.accessibility_name = "%s : %s" % [about[0], about[1].replace("\n", " ")]
	tile.pressed.connect(action)
	choices_row.add_child(tile)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 14)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 18)
	column.add_child(_picture(about[2], 190.0))
	for index in range(2):
		_label(about[index], column).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Le panneau grandit avec ses textes.
	var fit := func() -> void: tile.custom_minimum_size = Vector2(CHOICE_SIZE.x, maxf(CHOICE_SIZE.y, column.get_combined_minimum_size().y + 36.0))
	column.minimum_size_changed.connect(fit)
	fit.call()
	return tile

func _center(parent: Node) -> CenterContainer:
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(center)
	return center

func _build_results(parent: Node) -> void:
	results = VBoxContainer.new()
	results.add_theme_constant_override("separation", 12)
	parent.add_child(results)
	heading = _label("", results)
	bar = ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.custom_minimum_size.y = 14
	results.add_child(bar)
	doing = _label("", results)
	scroll = _scroll(results)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 12)
	results.add_child(bottom)
	note = _label("", bottom)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_folder_button(bottom)
	kept_button = _button("Voir les copies", bottom, func() -> void: Instances.Folders.Files.show(Repair.kept), "launcher_ouvrir_dossier")
	again_button = _button("Regarder encore", bottom, look, "")
	fix_button = _button("Réparer", bottom, fix, "launcher_reparer")

func use_theme(made: Theme, mode: String) -> void:
	theme = made
	_mode = mode
	# Le titre posé au-dessus grandit avec le texte (Paramètres → Vidéo) : la page descend d'autant.
	margin.add_theme_constant_override("margin_top", maxi(0, roundi(get_theme_font_size("normal_font_size", "RichTextLabel") * 2.9) - 46))
	_show(state)

# --- Petits outils ---

func _scroll(parent: Node) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	parent.add_child(scroll)
	return scroll

func _label(text: String, parent: Node) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	if parent != null:
		parent.add_child(label)
	return label

# La taille et la couleur d'un texte du thème.
func _dress(label: Label, kind := "RichTextLabel", bigger := 1.0) -> Label:
	label.add_theme_font_size_override("font_size", roundi(get_theme_font_size("normal_font_size", kind) * bigger))
	label.add_theme_color_override("font_color", get_theme_color("default_color", kind))
	return label

func _picture(image: String, side: float) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = MenuImages.texture(image)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(side, side)
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture

func _button(text: String, parent: Node, action: Callable, image: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(190, 54)
	if not image.is_empty():
		button.icon = MenuImages.texture(image)
		button.add_theme_constant_override("icon_max_width", 40)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

# --- Afficher ---

func open() -> void:
	if not examples.is_empty():
		shown = examples
		_show(FOUND)
	elif not working:
		_show(START)

# La flèche, ou Échap : d'abord revenir au choix. Faux : on y est déjà, la page peut se fermer.
func back() -> bool:
	if state == START or not examples.is_empty():
		return false
	if state == LOOKING:
		Repair.stopping = true
	elif not working:
		_show(START)
		focus_first()
	return true

func focus_first() -> void:
	if state == START:
		files_button.grab_focus()
	elif state == GOOD:
		again_button.grab_focus()
	elif state in [FOUND, DONE]:
		# Une carte, jamais « Réparer » : Entrée ne doit rien lancer tout seul.
		for card in list.find_children("*", "Button", true, false):
			card.grab_focus()
			return

func _show(next: int) -> void:
	state = next
	choices.visible = state == START
	results.visible = state != START
	cover.visible = state == FIXING
	for button: Button in folder_buttons:
		button.visible = state != FIXING
		button.tooltip_text = Instances.common.get_base_dir()
	if state == START:
		for tile in choices_row.get_children():
			_dress(tile.get_child(0).get_child(1), "RichTextLabel", 1.5)
			_dress(tile.get_child(0).get_child(2), "OrbNote")
	else:
		_fill()
	if filled.is_valid():
		filled.call()

func _fill() -> void:
	var can := shown.any(func(each: Dictionary) -> bool: return each.get("can", false))
	var done := shown.filter(func(each: Dictionary) -> bool: return each.get("done", false)).size()
	var left := shown.filter(func(each: Dictionary) -> bool: return not each.get("done", true)).size()
	var well := state == GOOD or (state == DONE and left == 0)
	_dress(heading, "RichTextLabel", 1.3).text = HEADINGS.get(state, "C'est réparé." if left == 0 else ("Une partie est réparée." if done > 0 else "Rien n'a pu être réparé."))
	if well:
		heading.add_theme_color_override("font_color", _color(true))
	var words := "Une copie de tout est faite avant. Rien n'est effacé." if can else "OrbMeka ne peut pas réparer ça tout seul."
	if state == DONE:
		words = "" if Repair.kept.is_empty() else "Les fichiers d'avant sont gardés, dans « %s »." % Instances.ASIDE
	_dress(note, "OrbNote").text = NOTES.get(state, words)
	bar.visible = state in [LOOKING, FIXING]
	_dress(doing, "OrbNote").visible = bar.visible
	kept_button.visible = state == DONE and not Repair.kept.is_empty()
	kept_button.tooltip_text = Repair.kept
	again_button.visible = state in [GOOD, DONE] or (state == FOUND and not can)
	fix_button.visible = state == FOUND and can
	for node in list.get_children():
		list.remove_child(node)
		node.queue_free()
	_groups = {}
	_lines = {}
	# Le dossier des anciennes versions du jeu d'abord, puis chaque instance ; une fois tout regardé, celles qui n'ont rien à la fin.
	if state != LOOKING:
		for each: Dictionary in shown:
			if each.id.begins_with("|"):
				_group("", each.where)
	else:
		for place: Dictionary in looked:
			_group(place.id, place.where)
	for each: Dictionary in shown:
		_group(each.id.get_slice("|", 0), each.where)
	# Ce qui se répare d'abord.
	for first: bool in [true, false]:
		for each: Dictionary in shown:
			if (each.has("done") or each.can) == first:
				_add(each)
	if state in [LOOKING, GOOD, FOUND]:
		for place: Dictionary in looked:
			_group(place.id, place.where)
			_mark_place(place.id)

func _color(well: bool) -> Color:
	return LauncherTheme.VERSION_COLORS["same" if well else "newer"][1 if _mode == "light" else 0]

# « ✓ » : regardé, rien à dire ; « … » : c'est celui-là qu'elle regarde.
func _mark_place(place: String) -> void:
	var mark: Label = _groups[place].mark
	var busy: bool = state == LOOKING and looked[-1].id == place
	mark.text = "" if shown.any(func(each: Dictionary) -> bool: return each.id.get_slice("|", 0) == place) else ("…" if busy else "✓")
	mark.add_theme_color_override("font_color", get_theme_color("default_color", "OrbNote") if busy else _color(true))

# L'endroit, son nom, et ses problèmes dessous.
func _group(place: String, where: String) -> VBoxContainer:
	if not _groups.has(place):
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		list.add_child(box)
		_groups[place] = {"box": box, "mark": _add_place(place, where, box)}
	return _groups[place].box

# Son nom, et le dossier du joueur où elle est rangée.
func _add_place(place: String, where: String, box: Node) -> Label:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	box.add_child(line)
	line.add_child(_picture("launcher_anciennes" if place.is_empty() else ("launcher_mon_jeu" if where == Instances.MINE else "launcher_instance"), 40.0))
	var text := _dress(_label(where, line), "OrbSection")
	text.autowrap_mode = TextServer.AUTOWRAP_OFF
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if place.contains("/"):
		text = _dress(_label("dans « %s »" % place.get_base_dir().replace("/", " › "), line), "OrbNote")
		text.autowrap_mode = TextServer.AUTOWRAP_OFF
		text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var mark := _dress(_label("", line), "RichTextLabel", 1.5)
	mark.autowrap_mode = TextServer.AUTOWRAP_OFF
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return mark

func _add(each: Dictionary) -> void:
	# Un bouton qui ne fait rien : le clavier passe de l'un à l'autre, et la liste défile.
	var card := Button.new()
	card.theme_type_variation = "LauncherTab"
	_group(each.id.get_slice("|", 0), each.where).add_child(card)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 12)
	card.add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	# La carte grandit avec ses textes.
	line.minimum_size_changed.connect(func() -> void: card.custom_minimum_size.y = line.get_combined_minimum_size().y + 16.0)
	line.add_child(_picture(IMAGES.get(each.id.get_slice("|", 1), "reglage_monde"), 54.0))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(column)
	# Plusieurs choses sur la même liste de mondes : chaque phrase, avec ce qui sera fait dessous.
	var said: PackedStringArray = each.words.split("\n")
	var after: PackedStringArray = each.why.split("\n")
	for index in range(said.size()):
		_dress(_label(said[index], column), "RichTextLabel", 1.15)
		if after.size() == said.size():
			_dress(_label(after[index], column), "OrbNote")
	if after.size() != said.size():
		_dress(_label(each.why, column), "OrbNote")
	_lines[each.id] = line
	line.add_child(_mark(each))
	var state_words := ("réparé" if each.done else "pas réparé") if each.has("done") else ("réparable" if each.can else "à savoir")
	card.accessibility_name = "%s, %s : %s %s" % [each.where, state_words, each.words, each.why]

# À droite d'un problème : réparé ou non, en cours, réparable, ou seulement à savoir.
func _mark(each: Dictionary) -> Control:
	if not each.has("done") and not each.has("now"):
		return _picture("launcher_reparer" if each.can else "launcher_info", 44.0)
	var mark := _dress(_label("…" if each.has("now") else ("✓" if each.done else "✕"), null), "RichTextLabel", 1.7)
	mark.autowrap_mode = TextServer.AUTOWRAP_OFF
	mark.custom_minimum_size.x = 44
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if each.has("done"):
		mark.add_theme_color_override("font_color", _color(each.done))
	return mark

# --- En direct ---

func _hear(what: String, each: Dictionary) -> void:
	_events.append([what, each])
	_waiting += int(what != "step")

func _process(delta: float) -> void:
	_next -= delta
	while not _events.is_empty() and (_events[0][0] == "step" or _next <= 0.0 or _waiting > WAITING_MOST or Repair.stopping or not is_visible_in_tree()):
		var event: Array = _events.pop_front()
		if event[0] == "step":
			bar.value = event[1].part
			doing.text = event[1].about
			continue
		_waiting -= 1
		_play(event[0], event[1])
		_next = pace
	if _events.is_empty() and _result != null:
		_worked(_result)

func _play(what: String, each: Dictionary) -> void:
	if what == "place":
		looked.append(each)
		_group(each.id, each.where)
		for place: Dictionary in looked.slice(-2):
			_mark_place(place.id)
		_see(_groups[each.id].box)
		return
	var mine := shown.filter(func(one: Dictionary) -> bool: return one.id == each.id)
	if mine.is_empty():
		mine = [each]
		shown.append(each)
		_add(each)
		_groups[each.id.get_slice("|", 0)].mark.text = ""
	if what == "found":
		_see(_lines[each.id])
		return
	mine[0].erase("now")
	mine[0]["now" if what == "now" else "done"] = true
	var line: Control = _lines[each.id]
	var old := line.get_child(-1)
	line.remove_child(old)
	old.queue_free()
	line.add_child(_mark(mine[0]))
	_see(line)

func _see(node: Control) -> void:
	(func() -> void:
		if is_instance_valid(node) and node.is_inside_tree():
			scroll.ensure_control_visible(node)).call_deferred()

# --- Dans un fil ---

func look() -> void:
	if not working:
		_work(LOOKING, Repair.look.bind(_progress))

func fix() -> void:
	if working or not examples.is_empty():
		return
	var wanted := shown.filter(func(each: Dictionary) -> bool: return each.can)
	# Le fil lit les siens ; ceux-ci changent à l'écran.
	shown = shown.map(func(each: Dictionary) -> Dictionary: return each.duplicate())
	_work(FIXING, Repair.fix.bind(wanted, _progress))

func _work(next: int, job: Callable) -> void:
	if working or not examples.is_empty() or not Instances.on():
		return
	working = true
	Repair.stopping = false
	_result = null
	_events = []
	_waiting = 0
	if next == LOOKING:
		shown = []
		looked = []
	bar.value = 0.0
	doing.text = ""
	_show(next)
	# Cet écran se voit d'abord : ce qui vient du jeu (Repair.ready) met un instant à se charger.
	var frames := 2
	while frames > 0 or (busy_elsewhere.is_valid() and busy_elsewhere.call() and not Repair.stopping):
		if frames <= 0:
			doing.text = "Un instant : OrbMeka range tes mondes."
		frames -= 1
		await get_tree().process_frame
		if not is_inside_tree():
			working = false
			return
	Repair.ready()
	Repair.live = func(what: String, each: Dictionary) -> void: _hear.call_deferred(what, each)
	_next = 0.0
	set_process(true)
	_worker = Thread.new()
	_worker.start(func() -> void: _ended.call_deferred(job.call()))

func _ended(result: Array) -> void:
	_result = result

func _progress(part: float, about: String) -> void:
	_hear.call_deferred("step", {"part": part, "about": about})

func _worked(result: Array) -> void:
	if _worker == null:
		return
	_worker.wait_to_finish()
	_worker = null
	working = false
	set_process(false)
	Repair.live = Callable()
	var stopped := Repair.stopping
	Repair.stopping = false
	if state == LOOKING:
		shown = result
		_show(START if stopped else (GOOD if result.is_empty() else FOUND))
	else:
		# Ce qui n'était pas réparable reste dit.
		shown = result + shown.filter(func(each: Dictionary) -> bool: return not each.can)
		_show(DONE)
		_tell(result.filter(func(each: Dictionary) -> bool: return each.done))
	if is_visible_in_tree():
		focus_first()

func _tell(done: Array) -> void:
	if done.is_empty():
		return
	worlds_changed.emit()
	var open_here := [Instances.here, Instances.chosen].map(func(path: String) -> String: return path.trim_prefix(Instances.root + "/"))
	if done.any(func(each: Dictionary) -> bool: return each.id.get_slice("|", 0) in open_here and each.id.get_slice("|", 1) in IN_MEMORY):
		restart_wanted.emit()

# Partir pendant qu'elle regarde l'arrête : rien n'a changé.
func _left() -> void:
	if state == LOOKING and working and not is_visible_in_tree():
		Repair.stopping = true

# Pendant qu'elle répare, le clavier ne fait partir personne non plus.
func _input(event: InputEvent) -> void:
	if state == FIXING and (event is InputEventKey or event is InputEventJoypadButton):
		get_viewport().set_input_as_handled()

# OrbMeka se ferme : elle s'arrête entre deux fichiers, et la prochaine réparation reprend.
func _exit_tree() -> void:
	if _worker != null:
		Repair.stopping = true
		_worker.wait_to_finish()
		_worker = null
		working = false
		Repair.live = Callable()
		Repair.stopping = false
