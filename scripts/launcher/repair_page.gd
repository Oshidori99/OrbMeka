extends Control
# La page « Réparer » (0.1.3.6, #450), une application du bureau (#479). Deux choix :
# - « Organisation des fichiers » : regarder (rien ne change), voir ce qui ne va pas, réparer tout, une instance, ou une seule chose (0.1.3.7, #481), puis ce qui a été
#   fait et où sont les copies. Tout se voit en direct : chaque instance regardée, chaque chose trouvée, puis réparée. Les règles sont dans repair.gd ;
# - « Un autre dossier » (0.1.3.7, #477) : un dossier, ou un zip (0.1.3.8, #482), choisi par le joueur, jamais changé : une copie est réparée, et devient une nouvelle
#   instance, ou un dossier à part, à côté de l'original (repair_elsewhere.gd).
# Dans OrbMeka Bureau (0.1.3.9, #476), un bouton « Raccourci » : « Réparer » depuis Windows, sans passer par le reste (shortcut.gd). Conseillé tant que le joueur n'a pas répondu.
# Avant de commencer, toujours une question (repair_question.gd) : les versions du jeu devinées. Le travail se fait dans un fil : la page ne se fige pas. Posée par
# start_screen.gd sous le titre.
const Instances = preload("res://scripts/launcher/instances.gd")
const Repair = preload("res://scripts/launcher/repair.gd")
const Elsewhere = preload("res://scripts/launcher/repair_elsewhere.gd")
const Versions = preload("res://scripts/launcher/repair_versions.gd")
const Known = preload("res://scripts/launcher/known_layout.gd")
const Question = preload("res://scripts/launcher/repair_question.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const DeskOptions = preload("res://scripts/launcher/desk_options.gd")
const ShortcutFile = preload("res://scripts/launcher/shortcut.gd")

# Des mondes sont réparés : le jeu relit les siens.
signal worlds_changed
# Des réglages, la bibliothèque ou la fiche de l'instance ouverte ici sont réparés : ceux gardés en mémoire les écraseraient au prochain enregistrement.
signal restart_wanted
# « Voir mes instances », après un autre dossier.
signal instances_wanted
# « Versions d'OrbMeka Bureau » : une instance trop récente pour ce bureau (#495).
signal versions_wanted

# Les quatre derniers : un autre dossier, regardé, refusé, repris, puis devenu une instance.
enum {START, LOOKING, GOOD, FOUND, FIXING, DONE, EXAMINING, REFUSED, BRINGING, BROUGHT}
# « Arrêter » ou partir : rien n'a changé.
const CAN_STOP := [LOOKING, EXAMINING, BRINGING]
# Au départ, ce qui se répare (demande de l'utilisateur, #479) : un panneau par choix, comme sur le bureau : son nom, sa phrase, son image.
const FILES := ["Organisation des fichiers", "Un monde a disparu ?\nUne instance ne s'ouvre plus ?\nRegarder ne change rien.", "launcher_reparer"]
const OTHER := ["Un autre dossier", "Un dossier ou un zip : une sauvegarde, un ancien PC…\nIl n'est jamais changé : une copie est réparée.", "launcher_autre_dossier"]
const CHOICE_SIZE := Vector2(400, 400)
const HEADINGS := {LOOKING: "OrbMeka regarde…", GOOD: "Tout va bien : tes mondes et tes instances sont en ordre.", FIXING: "OrbMeka répare…",
	EXAMINING: "OrbMeka regarde ce dossier…", REFUSED: "Ce dossier n'a pas été repris.", BRINGING: "OrbMeka copie ce dossier, puis répare la copie…"}
const NOTES := {LOOKING: "Regarder ne change rien.", GOOD: "", FIXING: "Une copie de tout est faite avant. Rien n'est effacé.", EXAMINING: "Regarder ne change rien.",
	REFUSED: "Rien n'a changé.", BRINGING: "Le dossier choisi ne change pas.", BROUGHT: "Le dossier choisi n'a pas changé."}
# L'image d'un problème, d'après son genre (repair.gd) ; les autres : un monde.
const IMAGES := {"folder": "launcher_dossier", "subfolders": "launcher_dossier", "plan": "launcher_dossier", "arrange": "launcher_dossier", "note": "launcher_instance",
	"open": "launcher_instance", "newer": "launcher_instance", "version": "launcher_instance", "inside": "launcher_instance", "held": "launcher_instance", "settings": "reglage_generaux",
	"apart": "launcher_dossier", "turned": "launcher_instance", "brought": "launcher_instance", "left": "launcher_info",
	"launcher": "launcher_depart_launcher", "return": "launcher_depart_launcher", "waiting": "launcher_depart_launcher"}
# Pas abîmé : mal placé, ou encore à l'ancienne place.
const TO_TIDY := ["misplaced", "update"]
const IN_MEMORY := ["settings", "launcher", "note", "return", "turned"]
# L'image d'un endroit ; les autres : une instance.
const PLACE_IMAGES := {"": "launcher_anciennes", Repair.BUREAU_ID: "launcher_depart_instances", ASIDE_ID: "launcher_info", COPY_ID: "launcher_dossier"}
# Ce qui n'a pas pu être repris d'un autre dossier.
const ASIDE_ID := ":reste"
# La copie réparée, à part.
const COPY_ID := ":copie"
# La réponse au conseil, dans les réglages du bureau : "" (pas encore), « fait » ou « non ».
const SHORTCUT_KEY := "raccourci"
const SHORTCUT_TITLE := "Raccourci « %s »" % ShortcutFile.NAME
const SHORTCUT_WORDS := "Sur le bureau de Windows et dans le menu Démarrer. Il ouvre « Réparer » directement, pour le jour où le reste d'OrbMeka ne s'ouvre plus."
const EDGE := 22
# Au-delà, ce qui attend d'être montré vient d'un coup.
const WAITING_MOST := 12

# Elle regarde ou répare : rien d'autre ne doit toucher aux mondes ni aux réglages (start_screen.gd).
var working := false
# Vrai tant que le launcher copie ou range des mondes : elle attend.
var busy_elsewhere := Callable()
# Sur le Web, à regarder seulement (windows_preview.gd) : ces problèmes-là, sans rien lire sur le disque et sans fil. La forme de ceux de Repair.look :
# {"id": "<instance>|<genre>|<monde>" (le genre choisit l'image : base, list, settings…), "where": l'instance, "words": ce qui ne va pas, "why": ce qui sera
# fait, "can": réparable, "kind": « broken », « misplaced » ou « update »}. filled : appelé chaque fois que la page est remplie.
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
var other_button: Button
# Le raccourci, seulement dans OrbMeka Bureau : son bouton, et son panneau (à quoi il sert, puis ce qui a été fait). keep : « Créer » ou « Refaire » ; drop : « Non merci »
# ou « Enlever ».
var shortcut_button: Button
var shortcut_box: PanelContainer
var shortcut_title: Label
var shortcut_words: Label
var shortcut_keep: Button
var shortcut_drop: Button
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
var stop_button: Button
# Un autre dossier : en choisir un autre ; voir ce qu'il est devenu, dans le jeu ou à part.
var choose_button: Button
var instances_button: Button
var place_button: Button
# Ce qui demande un OrbMeka Bureau plus récent (#495) : {problème: son bouton, vers les versions}.
var update_buttons := {}
# Les clés : {problème: son bouton}, et {endroit: celui de tout l'endroit}.
var fix_buttons := {}
var place_buttons := {}
var question: ColorRect
# Demandent au joueur un dossier, un zip, ou un endroit où poser la copie réparée, puis appellent ce qu'on leur donne avec son adresse ; les essais mettent les leurs.
var ask_folder := _ask_windows.bind("Le dossier à réparer", false)
var ask_zip := _ask_windows.bind("Le zip à réparer", true)
var ask_place := _ask_windows.bind("Où poser la copie réparée ?", false)
# « Ouvrir mes dossiers », au choix et sous la liste.
var folder_buttons := []
# Sur tout l'écran pendant qu'elle répare : on ne part pas au milieu.
var cover: Control
var _worker: Thread
var _asking := false
# D'où viennent les fichiers de chaque endroit : {adresse: repair_versions.gd, guess}. Lu dans le fil, après avoir regardé.
var _guesses := {}
# Bon à savoir (Repair.notes), replié tant que le joueur ne l'ouvre pas.
var _notes := []
var _notes_open := false
# L'autre dossier : son adresse, et ce qu'il y a dedans (Elsewhere.examine).
var _folder := ""
var _heading := ""
# C'est un zip ; sa copie réparée va à part ; où elle est, une fois faite.
var _zip := false
var _apart := false
var _made := ""
# Ce que le fil a dit et qui n'est pas encore montré : [[quoi, problème]…] (« step » : la barre, dans le même ordre), dont _waiting lignes ; puis ce qu'il rend.
var _events := []
var _waiting := 0
var _result: Variant = null
var _next := 0.0
# {endroit: {"box", "mark"}} et {problème: sa ligne}.
var _groups := {}
var _lines := {}
# La première carte, en haut de l'écran.
var _first_card: Button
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
	question = Question.new()
	# Sur tout l'écran, titre compris, comme celles du launcher.
	question.top_level = true
	add_child(question)
	question.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# « Annuler » : le zip ouvert pour cette question ne sert plus.
	question.visibility_changed.connect(func() -> void:
		if not question.visible and not working:
			Elsewhere.forget())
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
	other_button = _choice(OTHER, choose_folder)
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 12)
	column.add_child(line)
	_folder_button(line)
	if Desk.on():
		_build_shortcut(line, column)

# Les dossiers du joueur, dans l'explorateur : OrbMeka et OrbMeka-bureau (demande de l'utilisateur, #479).
func _folder_button(parent: Node) -> Button:
	var button := _button("Ouvrir mes dossiers", parent, func() -> void: Instances.Folders.Files.show(Instances.common.get_base_dir()), "launcher_ouvrir_dossier")
	folder_buttons.append(button)
	return button

# --- Le raccourci (0.1.3.9, #476) ---

func _build_shortcut(line: Node, column: Node) -> void:
	shortcut_button = _button("Raccourci", line, func() -> void: _show_shortcut(not shortcut_box.visible), "launcher_raccourci")
	shortcut_button.tooltip_text = SHORTCUT_TITLE
	shortcut_box = PanelContainer.new()
	column.add_child(shortcut_box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	shortcut_box.add_child(row)
	row.add_child(_picture("launcher_raccourci", 64.0))
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	texts.add_theme_constant_override("separation", 0)
	row.add_child(texts)
	shortcut_title = _label(SHORTCUT_TITLE, texts)
	shortcut_words = _label("", texts)
	shortcut_keep = _button("", row, _make_shortcut, "")
	shortcut_drop = _button("", row, _drop_shortcut, "")
	for button: Button in [shortcut_keep, shortcut_drop]:
		button.custom_minimum_size.x = 130
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER

# Où il est : « sur le bureau de Windows et dans le menu Démarrer » ; "" : nulle part.
func _shortcut_place() -> String:
	return " et ".join(ShortcutFile.made().map(func(place: String) -> String: return ShortcutFile.PLACES[place]))

# said : ce qui vient de se passer ; sans lui, à quoi il sert, ou où il est.
func _show_shortcut(seen: bool, said := "") -> void:
	if shortcut_box == null:
		return
	shortcut_box.visible = seen
	if not seen:
		return
	var where := _shortcut_place()
	if said.is_empty():
		said = SHORTCUT_WORDS if where.is_empty() else "Il est %s." % where
	_dress(shortcut_title, "RichTextLabel", 1.15)
	_dress(shortcut_words, "OrbNote").text = said
	shortcut_keep.text = "Créer" if where.is_empty() else "Refaire"
	shortcut_drop.text = "Non merci" if where.is_empty() else "Enlever"
	for button: Button in [shortcut_keep, shortcut_drop]:
		button.accessibility_name = "%s : %s" % [button.text, SHORTCUT_TITLE]

func _make_shortcut() -> void:
	var wrong := ShortcutFile.make()
	var where := _shortcut_place()
	if where.is_empty():
		_show_shortcut(true, wrong)
		return
	DeskOptions.write(SHORTCUT_KEY, "fait")
	_show_shortcut(true, ("C'est fait : il est %s.\n%s" % [where, wrong]).strip_edges())

func _drop_shortcut() -> void:
	var was := not _shortcut_place().is_empty()
	var wrong := ShortcutFile.remove() if was else ""
	if _shortcut_place().is_empty():
		DeskOptions.write(SHORTCUT_KEY, "non")
	_show_shortcut(was, wrong if not wrong.is_empty() else "Il est enlevé.")
	if not was:
		shortcut_button.grab_focus()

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
	stop_button = _button("Arrêter", bottom, _stop, "")
	choose_button = _button("Choisir un autre dossier", bottom, choose_folder, "launcher_autre_dossier")
	instances_button = _button("Voir mes instances", bottom, func() -> void: instances_wanted.emit(), "launcher_instance")
	place_button = _button("Ouvrir l'endroit", bottom, func() -> void: Instances.Folders.Files.show(_made.get_base_dir()), "launcher_ouvrir_dossier")
	again_button = _button("Regarder encore", bottom, look, "")
	fix_button = _button("Tout réparer", bottom, func() -> void: ask(_reparable()), "launcher_reparer")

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
	if parent != null:
		parent.add_child(button)
	return button

# La clé : réparer ça. words : au survol, et lu à voix haute.
func _key(words: String, about: String, action: Callable) -> Button:
	var button := Button.new()
	button.theme_type_variation = "LauncherIcon"
	button.icon = MenuImages.texture("launcher_reparer")
	button.expand_icon = true
	button.custom_minimum_size = Vector2(54, 54)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.tooltip_text = words
	button.accessibility_name = "%s : %s" % [words, about]
	button.pressed.connect(action)
	return button

# --- Afficher ---

func open() -> void:
	question.close()
	if not examples.is_empty():
		shown = examples
		_show(FOUND)
	elif not working:
		_show(START)

# La flèche, ou Échap : d'abord revenir au choix. Faux : on y est déjà, la page peut se fermer.
func back() -> bool:
	if question.visible:
		question.close()
		return true
	if state == START or not examples.is_empty():
		return false
	if state in CAN_STOP and working:
		_stop()
	elif not working:
		_show(START)
		focus_first()
	return true

# Ce qui se fait s'arrête entre deux fichiers : rien n'a changé.
func _stop() -> void:
	# Pas encore commencé, il attend le launcher : « Arrêter » ne doit pas couper sa sauvegarde, qui s'arrête avec la même marque.
	if _worker == null:
		Repair.stopping = true
	else:
		Elsewhere.stopping = true
	stop_button.disabled = true

func focus_first() -> void:
	if question.visible:
		question.focus_first()
	elif state == START:
		files_button.grab_focus()
	elif state == GOOD:
		again_button.grab_focus()
	elif state in [FOUND, DONE, REFUSED, BROUGHT]:
		# Une carte, jamais « Réparer » ni une clé : Entrée ne doit rien lancer tout seul.
		if _first_card != null:
			_first_card.grab_focus()

func _show(next: int) -> void:
	state = next
	choices.visible = state == START
	results.visible = state != START
	cover.visible = state == FIXING
	for button: Button in folder_buttons:
		button.visible = not state in [FIXING, EXAMINING, BRINGING, REFUSED, BROUGHT] and not (state == DONE and not Repair.kept.is_empty())
		button.tooltip_text = Instances.common.get_base_dir()
	if state == START:
		for tile in choices_row.get_children():
			_dress(tile.get_child(0).get_child(1), "RichTextLabel", 1.5)
			_dress(tile.get_child(0).get_child(2), "OrbNote")
		# Le conseil : tant qu'il n'est ni fait, ni refusé.
		_show_shortcut(DeskOptions.read(SHORTCUT_KEY, "") == "" and _shortcut_place().is_empty())
	else:
		_fill()
	if filled.is_valid():
		filled.call()

func _reparable() -> Array:
	return shown.filter(func(each: Dictionary) -> bool: return each.get("can", false) and not each.has("done"))

func _heading_words(done: int, left: int, rest: int) -> String:
	if state == FOUND:
		return "Rien n'est abîmé, mais tout n'est pas à sa place :" if shown.all(func(each: Dictionary) -> bool: return each.get("kind", "") in TO_TIDY) else "Voilà ce qui ne va pas :"
	if state == BROUGHT:
		return _heading
	if state == REFUSED and _apart:
		return "La copie réparée n'a pas été faite."
	if state != DONE:
		return _of_zip(HEADINGS[state])
	var words := "C'est réparé." if left == 0 else ("Une partie est réparée." if done > 0 else "Rien n'a pu être réparé.")
	return words if rest == 0 else words + (" Il reste une chose." if rest == 1 else " Il reste %d choses." % rest)

# Le joueur a choisi un zip : on ne lui parle pas d'un dossier.
func _of_zip(words: String) -> String:
	return words.replace("e dossier", "e zip") if _zip and state in [EXAMINING, REFUSED, BRINGING, BROUGHT] else words

func _fill() -> void:
	var rest := _reparable().size()
	var done := shown.filter(func(each: Dictionary) -> bool: return each.get("done", false)).size()
	var left := shown.filter(func(each: Dictionary) -> bool: return not each.get("done", true)).size()
	_dress(heading, "RichTextLabel", 1.3).text = _heading_words(done, left, rest)
	if state in [GOOD, BROUGHT] or (state == DONE and left + rest == 0):
		heading.add_theme_color_override("font_color", _color(true))
	var words := "Une copie de tout est faite avant. Rien n'est effacé." if rest > 0 else "OrbMeka ne peut pas réparer ça tout seul."
	if state == DONE:
		words = "" if Repair.kept.is_empty() else "Les fichiers d'avant sont gardés, dans « %s »." % Instances.ASIDE
	_dress(note, "OrbNote").text = _of_zip(NOTES.get(state, words))
	bar.visible = state in [LOOKING, FIXING, EXAMINING, BRINGING]
	bar.indeterminate = state == EXAMINING and not _zip
	_dress(doing, "OrbNote").visible = bar.visible
	kept_button.visible = state == DONE and not Repair.kept.is_empty()
	kept_button.tooltip_text = Repair.kept
	again_button.visible = state in [GOOD, DONE] or (state == FOUND and rest == 0)
	fix_button.visible = state in [FOUND, DONE] and rest > 0
	fix_button.text = "Tout réparer" if state == FOUND else "Réparer le reste"
	stop_button.visible = state in CAN_STOP
	stop_button.disabled = false
	choose_button.visible = state in [REFUSED, BROUGHT]
	instances_button.visible = state == BROUGHT and not _apart
	place_button.visible = state == BROUGHT and _apart
	place_button.tooltip_text = _made.get_base_dir().replace("/", "\\")
	for node in list.get_children():
		list.remove_child(node)
		node.queue_free()
	_groups = {}
	_lines = {}
	fix_buttons = {}
	place_buttons = {}
	update_buttons = {}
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
	if state in [FOUND, DONE]:
		for place: String in _groups:
			_add_place_key(place)
	_first_card = null
	for place: Dictionary in _groups.values():
		if _first_card == null and place.box.get_child_count() > 1:
			_first_card = place.box.get_child(1)
	if state in [GOOD, FOUND, DONE] and not _notes.is_empty():
		_add_notes()

# Toute une instance d'un coup, depuis son titre (demande de l'utilisateur, #481), dès qu'elle a deux choses à réparer.
func _add_place_key(place: String) -> void:
	var its := _reparable().filter(func(each: Dictionary) -> bool: return each.id.get_slice("|", 0) == place)
	if its.size() < 2:
		return
	var line: HBoxContainer = _groups[place].line
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(space)
	var button := _button("Tout ici", line, ask.bind(its), "launcher_reparer")
	button.theme_type_variation = "LauncherTab"
	button.custom_minimum_size = Vector2(0, 46)
	button.add_theme_constant_override("icon_max_width", 34)
	button.tooltip_text = "Réparer tout « %s »" % its[0].where
	button.accessibility_name = button.tooltip_text
	place_buttons[place] = button

# Une ligne repliée, tout en bas : rien n'y est une panne.
func _add_notes() -> void:
	var button := _button("Bon à savoir", list, func() -> void: pass, "launcher_info")
	button.theme_type_variation = "LauncherTab"
	button.toggle_mode = true
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0, 46)
	button.add_theme_constant_override("icon_max_width", 30)
	button.set_pressed_no_signal(_notes_open)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.visible = _notes_open
	list.add_child(column)
	for each: Dictionary in _notes:
		_dress(_label("%s : %s" % [each.where, each.words], column), "OrbNote")
	button.toggled.connect(func(on: bool) -> void:
		_notes_open = on
		column.visible = on
		if on:
			_see(column))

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
		_groups[place] = {"box": box, "mark": _add_place(place, where, box), "line": box.get_child(0)}
	return _groups[place].box

# Son nom, et le dossier du joueur où elle est rangée.
func _add_place(place: String, where: String, box: Node) -> Label:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	box.add_child(line)
	line.add_child(_picture(PLACE_IMAGES.get(place, "launcher_mon_jeu" if where == Instances.MINE else "launcher_instance"), 40.0))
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
	line.add_child(_picture("launcher_a_ranger" if each.get("kind", "") in TO_TIDY and not each.id.get_slice("|", 1) == "turned" else IMAGES.get(each.id.get_slice("|", 1), "reglage_monde"), 54.0))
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
		if after.size() == said.size() and not after[index].is_empty():
			_dress(_label(after[index], column), "OrbNote")
	if after.size() != said.size():
		_dress(_label(each.why, column), "OrbNote")
	_lines[each.id] = line
	line.add_child(_mark(each))
	var button: Button = fix_buttons.get(each.id, update_buttons.get(each.id))
	if button != null:
		# Il est dans la carte : sans ça, les flèches du clavier ne le trouvent pas.
		card.focus_neighbor_right = card.get_path_to(button)
		button.focus_neighbor_left = button.get_path_to(card)
	var state_words := ("réparé" if each.done else "pas réparé") if each.has("done") else ("réparable" if each.can else "à savoir")
	card.accessibility_name = "%s, %s : %s %s" % [each.where, state_words, each.words, each.why]

# À droite d'un problème : réparé ou non, en cours, réparable, ou seulement à savoir.
func _mark(each: Dictionary) -> Control:
	if not each.has("done") and not each.has("now"):
		if not each.can:
			if not state in CAN_STOP + [FIXING] and (each.words + each.why).ends_with(Repair.UPDATE_DESK):
				update_buttons[each.id] = _update_key(each)
				return update_buttons[each.id]
			var picture := _picture("launcher_info", 44.0)
			# Elle a déjà cette image à gauche.
			picture.visible = each.id.get_slice("|", 1) != "left"
			return picture
		# Pendant qu'elle regarde ou répare, rien à cliquer.
		if not state in [FOUND, DONE]:
			return _picture("launcher_reparer", 44.0)
		fix_buttons[each.id] = _key("Réparer seulement ça", each.words, func() -> void: ask([each]))
		return fix_buttons[each.id]
	var mark := _dress(_label("…" if each.has("now") else ("✓" if each.done else "✕"), null), "RichTextLabel", 1.7)
	mark.autowrap_mode = TextServer.AUTOWRAP_OFF
	mark.custom_minimum_size.x = 44
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if each.has("done"):
		mark.add_theme_color_override("font_color", _color(each.done))
	return mark

# Vers « Versions d'OrbMeka Bureau », là où ce bureau se met à jour.
func _update_key(each: Dictionary) -> Button:
	var button := _button("Versions", null, func() -> void: versions_wanted.emit(), "launcher_sur_pc")
	button.theme_type_variation = "LauncherTab"
	button.custom_minimum_size = Vector2(0, 46)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_constant_override("icon_max_width", 34)
	button.tooltip_text = "Ouvrir « Versions d'OrbMeka Bureau »"
	button.accessibility_name = "%s : %s" % [button.tooltip_text, each.words]
	return button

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
		_work(LOOKING, _look_all.bind(_progress))

# Dans le fil (statiques : rien de la page n'y est tenu). Ce qui ne va pas, puis d'où viennent les fichiers des endroits à réparer, et ce qui est bon à savoir.
static func _look_all(progress: Callable) -> Dictionary:
	var found := Repair.look(progress)
	return {"found": found, "guesses": _guess_all(found), "notes": [] if Repair.stopping else Repair.notes()}

static func _guess_all(found: Array) -> Dictionary:
	var result := {}
	for each: Dictionary in found:
		if each.can and each.path != Instances.bureau() and not result.has(each.path) and not Repair.stopping:
			result[each.path] = Versions.guess(each.path)
	return result

# Avant de réparer : ce qui le sera, ce qui va avec, et les deux versions. Rien ne commence avant « D'accord » (#477).
func ask(wanted: Array) -> void:
	if working or not examples.is_empty() or wanted.is_empty():
		return
	var more := Repair.needed(_reparable(), wanted)
	var all := wanted + more
	var places := []
	for each: Dictionary in all:
		if each.path != Instances.bureau() and not places.any(func(place: Dictionary) -> bool: return place.path == each.path):
			places.append(_versions_of(each, all))
	var words := "Tout réparer ?"
	if wanted.size() == 1:
		words = ("Réparer seulement ça, dans « %s » ?" if more.is_empty() else "Réparer ça, dans « %s » ?") % wanted[0].where
	elif all.all(func(each: Dictionary) -> bool: return each.path == all[0].path):
		words = "Réparer tout « %s » ?" % all[0].where
	var told := func(each: Dictionary) -> String: return each.words.replace("\n", " ")
	# Dans l'ordre de l'écran.
	places.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.path.is_empty() and not b.path.is_empty())
	question.ask_repair(words, wanted.map(told) if wanted.size() == 1 else [], more.map(told), places, fix.bind(all, places))

# Les versions d'un endroit, telles que devinées (repair_question.gd : sentence).
func _versions_of(line: Dictionary, wanted: Array) -> Dictionary:
	var guess: Dictionary = _guesses.get(line.path, {})
	var target := str(guess.get("target", ""))
	if target.is_empty():
		target = Instances.version_of(line.path)
	var whole := _reparable().all(func(each: Dictionary) -> bool: return each.path != line.path or each in wanted)
	# Ouvert par son raccourci, sans code : réparer seulement. Changer la version d'une instance est à celui qui a le code.
	var closed: bool = Instances.Players.locked()
	return {"path": line.path, "where": line.where, "source": str(guess.get("source", "")), "target": target, "before": target, "free": whole and not line.path.is_empty() and not closed,
		"why_not": Versions.NOT_MAIN if line.path.is_empty() else "Pour changer sa version, ouvre OrbMeka Bureau avec ton code." if closed else "Pour changer sa version, répare d'abord toute l'instance.", "fits": func(version: String) -> Dictionary: return Versions.allowed(line.path, version)}

# wanted : les lignes à réparer (vide : toutes) ; places : leurs versions, si le joueur en a changé une.
func fix(wanted := [], places := []) -> void:
	if working or not examples.is_empty():
		return
	if wanted.is_empty():
		wanted = _reparable()
	var turns := places.filter(func(place: Dictionary) -> bool: return place.target != place.before)
	var rest := _reparable().any(func(each: Dictionary) -> bool: return not each in wanted)
	# Le fil lit les siens ; ceux-ci changent à l'écran. Ce qui a déjà été réparé, ou pas, est oublié.
	wanted = wanted.map(func(each: Dictionary) -> Dictionary: return each.duplicate())
	shown = shown.filter(func(each: Dictionary) -> bool: return not each.has("done")).map(func(each: Dictionary) -> Dictionary: return each.duplicate())
	_work(FIXING, _repair.bind(wanted, turns, rest, _progress))

# Dans le fil. S'il reste quelque chose, ou si une version change, tout est regardé encore : une réparation en a peut-être réglé une autre.
static func _repair(wanted: Array, turns: Array, rest: bool, progress: Callable) -> Dictionary:
	var done := Repair.fix(wanted, progress)
	if Repair.stopping or (turns.is_empty() and not rest):
		return {"done": done}
	Repair.live = Callable()
	progress.call(1.0, "OrbMeka regarde ce qu'il reste.")
	var left := Repair.look()
	for place: Dictionary in turns:
		_turn(place, left, done, progress)
	return {"done": done, "left": left, "guesses": _guess_all(left)}

# Mettre une instance dans la version choisie, une fois réparée. done : une ligne de plus.
static func _turn(place: Dictionary, left: Array, done: Array, progress: Callable) -> void:
	var its := done.filter(func(each: Dictionary) -> bool: return each.path == place.path)
	var id: String = its[0].id.get_slice("|", 0)
	# Une instance que son nom cachait vient d'en changer.
	var there: String = its[0].there
	var line := {"id": id + "|turned|", "kind": "update", "path": place.path, "where": place.where, "words": "Sa version du jeu : %s." % place.target,
		"why": "Pas encore : il reste des choses à réparer.", "done": false}
	done.append(line)
	if Repair.stopping or not its.all(func(each: Dictionary) -> bool: return each.done) or left.any(func(each: Dictionary) -> bool: return each.path == there and each.can):
		return
	progress.call(1.0, "Tes mondes sont copiés, puis rangés pour la version %s." % place.target)
	var now := Versions.turn(there, place.target)
	line.done = not now.is_empty()
	line.why = Versions.last_error if not Versions.last_error.is_empty() else "Tous ses mondes ont été copiés avant."
	if now.is_empty() or now == there:
		return
	# Un ancien nom perd sa version : tout ce qui parle d'elle suit.
	for each: Dictionary in its + [line] + left.filter(func(each: Dictionary) -> bool: return each.path == there):
		each.id = now.trim_prefix(Instances.root + "/") + each.id.substr(each.id.find("|"))
		each.path = now

# --- Un autre dossier (0.1.3.7, #477), ou un zip (0.1.3.8, #482) ---

func choose_folder() -> void:
	if not working and not _asking and examples.is_empty() and Instances.on():
		question.ask_what(_choose.bind(false), _choose.bind(true))

func _choose(zip: bool) -> void:
	question.close()
	_ask(ask_zip if zip else ask_folder, examine)

# Une seule fenêtre de Windows à la fois ; annulée, ou la page quittée entre-temps : rien.
func _ask(window: Callable, then: Callable) -> void:
	if _asking:
		return
	_asking = true
	window.call(func(path: String) -> void:
		_asking = false
		if not path.is_empty() and is_visible_in_tree():
			then.call(path))

# Le choix de dossier ou de fichier de Windows ; "" : annulé. Il se rappelle tout seul le dernier endroit.
func _ask_windows(then: Callable, title: String, zip: bool) -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE) or DisplayServer.file_dialog_show(title, "", "", false,
			DisplayServer.FILE_DIALOG_MODE_OPEN_FILE if zip else DisplayServer.FILE_DIALOG_MODE_OPEN_DIR, ["*.zip;Fichiers zip"] if zip else [],
			func(chosen: bool, paths: PackedStringArray, _filter: int) -> void: then.call(paths[0] if chosen and not paths.is_empty() else "")) != OK:
		then.call("")

func examine(folder: String) -> void:
	_folder = folder
	_zip = Elsewhere._is_zip(Elsewhere.plain(folder))
	_apart = false
	_work(EXAMINING, func() -> Dictionary: return Elsewhere.examine(folder, _progress))

func _examined(found: Dictionary) -> void:
	if not found.why.is_empty():
		_refuse(found.why)
		return
	_show(START)
	# Une instance d'une version du jeu plus récente que ce bureau garde la sienne ; dans un dossier de plusieurs, chacune aussi (repair_elsewhere.gd : _for).
	var target: String = found.source if found.kind == "instance" and Known.later(found.source) else Instances.Launcher.current_version()
	# apart, parent : ce que le joueur choisit (repair_question.gd) ; "" : juste à côté de l'original.
	var place := {"path": _folder, "where": Elsewhere._called(Elsewhere.plain(_folder)), "source": found.source, "target": target, "before": target, "free": true, "apart": false, "parent": "",
		"fits": func(version: String) -> Dictionary: return Versions.allowed(found.from, version) if found.kind in ["data", "instance", "world"] else {"ok": true, "why": ""}}
	var name: String = found.parts[0].name if found.parts.size() == 1 else place.where
	question.ask_folder(_folder, found, name.left(Instances.MAX_NAME - Elsewhere.REPAIRED.length()).strip_edges() + Elsewhere.REPAIRED, place,
		func() -> Dictionary: return Elsewhere.apart(_folder, place.parent, found.longest),
		func(then: Callable) -> void: _ask(ask_place, func(parent: String) -> void:
			if question.visible:
				then.call(parent)),
		func(words: String) -> String:
			_apart = place.apart
			if place.apart:
				_work(BRINGING, func() -> Dictionary: return Elsewhere.bring_apart(_folder, place.parent, _progress))
				return ""
			if Instances.clean(words).is_empty():
				return Instances.last_error
			_work(BRINGING, func() -> Dictionary: return Elsewhere.bring(_folder, words, place.target, _progress))
			return "")

func _refuse(why: String) -> void:
	if why == Elsewhere.STOPPED:
		_show(START)
		return
	state = REFUSED
	shown = [{"id": "%s|left|" % ASIDE_ID, "where": _folder.replace("\\", "/").get_file(), "words": _of_zip(why) if why in [Elsewhere.NOTHING, Elsewhere.NOT_THERE] else why, "why": "", "can": false}]
	_show(REFUSED)

func _brought(made: Dictionary) -> void:
	if made.made.is_empty():
		_refuse(Elsewhere.last_error)
		return
	_heading = "C'est réparé : %s." % ("1 monde retrouvé" if made.worlds == 1 else "%d mondes retrouvés" % made.worlds)
	shown = []
	var ids := {}
	if _apart:
		_made = made.made[0]
		shown.append({"id": COPY_ID + "|apart|", "where": _made.get_file(), "words": "Ta copie réparée est là. Rien n'a été mis dans le jeu.", "why": _made.replace("/", "\\"), "can": false, "done": true})
	else:
		for path: String in made.made:
			var where := Instances.name_of(path)
			ids[where] = path.trim_prefix(Instances.root + "/")
			var beside := "Nouvelle instance, à côté des autres." if Instances.shown(path) else "Nouvelle instance, chez un autre joueur : choisis-le pour la voir."
			shown.append({"id": ids[where] + "|brought|", "where": where, "words": beside, "why": "Version du jeu %s." % Instances.version_of(path), "can": false, "done": true})
	for each: Dictionary in made.fixed:
		shown.append({"id": "%s|fixed|%d" % [ids.get(each.where, each.where), shown.size()], "where": each.where, "words": each.words, "why": each.why, "can": false, "done": true})
	for words: String in made.left:
		shown.append({"id": "%s|left|%d" % [ASIDE_ID, shown.size()], "where": "Pas repris", "words": words, "why": "", "can": false})
	_show(BROUGHT)

func _work(next: int, job: Callable) -> void:
	if working or not examples.is_empty() or not Instances.on():
		return
	working = true
	Repair.stopping = false
	_result = null
	_events = []
	_waiting = 0
	if next != FIXING:
		shown = []
		looked = []
		_notes = []
	bar.value = 0.0
	doing.text = _folder.replace("\\", "/") if next in [EXAMINING, BRINGING] else ""
	_show(next)
	if next in CAN_STOP and is_visible_in_tree():
		stop_button.grab_focus()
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
	Elsewhere.ready()
	# Les trois ensemble, maintenant que le launcher a fini (sa sauvegarde s'arrête avec la même marque) ; « Arrêter » a pu être cliqué pendant l'attente.
	Elsewhere.stopping = Repair.stopping
	# Un brouillon se répare aussi (Elsewhere.bring) : ses pannes ne se montrent qu'à la fin.
	if next in [LOOKING, FIXING]:
		Repair.live = func(what: String, each: Dictionary) -> void: _hear.call_deferred(what, each)
	_next = 0.0
	set_process(true)
	_worker = Thread.new()
	_worker.start(func() -> void: _ended.call_deferred(job.call()))

func _ended(result: Dictionary) -> void:
	_result = result

func _progress(part: float, about: String) -> void:
	_hear.call_deferred("step", {"part": part, "about": about})

func _worked(result: Dictionary) -> void:
	if _worker == null:
		return
	_worker.wait_to_finish()
	_worker = null
	working = false
	set_process(false)
	Repair.live = Callable()
	var stopped := Repair.stopping
	Elsewhere.stopping = false
	if state == LOOKING:
		shown = result.found
		_guesses = result.guesses
		_notes = result.notes
		_show(START if stopped else (GOOD if shown.is_empty() else FOUND))
	elif state == EXAMINING:
		if stopped:
			_show(START)
		else:
			_examined(result)
	elif state == BRINGING:
		_brought(result)
	else:
		_fixed(result)
	# Arrêtée juste après l'avoir ouvert, ou refusée : sans question, le zip ouvert ne sert plus.
	if not question.visible:
		Elsewhere.forget()
	if is_visible_in_tree():
		focus_first()

func _fixed(result: Dictionary) -> void:
	var said := {}
	for each: Dictionary in result.done:
		said[each.id] = true
	# Ce qui n'était pas demandé, ou pas réparable, reste dit.
	var left: Array = result.get("left", shown)
	shown = result.done + left.filter(func(each: Dictionary) -> bool: return not said.has(each.id))
	for each: Dictionary in shown:
		each.erase("now")
	_guesses = result.get("guesses", _guesses)
	_show(DONE)
	_tell(result.done.filter(func(each: Dictionary) -> bool: return each.done))

func _tell(done: Array) -> void:
	if done.is_empty():
		return
	worlds_changed.emit()
	var open_here := [Instances.here, Instances.chosen].map(func(path: String) -> String: return path.trim_prefix(Instances.root + "/"))
	if done.any(func(each: Dictionary) -> bool: return each.id.get_slice("|", 0) in open_here and each.id.get_slice("|", 1) in IN_MEMORY):
		restart_wanted.emit()

# Partir pendant qu'elle regarde l'arrête : rien n'a changé. Partir avant d'avoir répondu : le zip ouvert pour la question s'en va aussi.
func _left() -> void:
	if is_visible_in_tree():
		return
	if state in CAN_STOP and working:
		_stop()
	elif not working:
		Elsewhere.forget()

# Pendant qu'elle répare, le clavier ne fait partir personne non plus.
func _input(event: InputEvent) -> void:
	if state == FIXING and (event is InputEventKey or event is InputEventJoypadButton):
		get_viewport().set_input_as_handled()

# OrbMeka se ferme : elle s'arrête entre deux fichiers, et la prochaine réparation reprend.
func _exit_tree() -> void:
	if _worker != null:
		Elsewhere.stopping = true
		_worker.wait_to_finish()
		_worker = null
		working = false
		Repair.live = Callable()
		Elsewhere.stopping = false
	Elsewhere.forget(true)
