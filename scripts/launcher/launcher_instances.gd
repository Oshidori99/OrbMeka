extends Control
# La page « Instances » (0.1.3.3, #442) : les anciennes versions du jeu (le dossier OrbMeka, #448), puis les instances et leurs dossiers, comme dans
# l'explorateur. Un clic sur une ligne la met seulement en surbrillance. Ses boutons, en image, toujours dans le même ordre (0.1.3.5, #445, son choix) :
# - le triangle vert joue tout de suite, dans la dernière version du jeu jouée ;
# - la porte fait passer dans l'instance, sans rien lancer et sans quitter la page (« Tu es ici » là où l'on est) ;
# - la fusée ouvre le launcher de l'instance, où l'on choisit la version du jeu ;
# - copier des mondes ; puis nom et place, Poubelle. Anciennes versions du jeu : tout copier dans une nouvelle instance, et leur dossier dans l'explorateur.
# En haut à droite : le dossier de toutes les instances, dans l'explorateur (un seul bouton, choix de l'utilisateur ; les anciennes versions ont le
# leur, il est rangé ailleurs), un dossier avec un petit plus vert, et un simple plus vert pour une nouvelle instance.
# Les dossiers eux-mêmes : instances.gd ; les mondes et le launcher de chacune : launcher_page.gd.
const Instances = preload("res://scripts/launcher/instances.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Notes = preload("res://scripts/launcher/launcher_notes.gd")
const Worlds = preload("res://scripts/launcher/launcher_worlds.gd")
# Lu seulement quand il sert : pas à l'ouverture du bureau.
const SHORTCUTS := "res://scripts/launcher/world_shortcuts.gd"
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const ICON := 32.0
# Jouer, entrer, ouvrir le launcher : les plus utiles, un peu plus grands.
const BIG := 42.0
const SHIFT := 46
const ROW := 74.0

signal back_wanted
signal desk_wanted
signal options_wanted
# Une version à choisir dans le launcher : (ce qui est demandé, l'image des boutons, ce qu'il faut en faire).
signal pick_wanted(words: String, image: String, done: Callable)
signal opened

# Le launcher, préparé par start_screen.gd : c'est lui qui copie et qui lance.
var launcher_page: Control
var back_button: Button
var desk_button: Button
var gear_button: Button
var folder_button: Button
var add_folder_button: Button
var add_button: Button
var list: VBoxContainer
var status: RichTextLabel
# Ce qui se fait sur les mondes d'une instance (0.1.3.4) : combien de faits, sur combien.
var bar: ProgressBar
var questions: ColorRect
# Lignes affichées, par chemin ("" : les anciennes versions du jeu). Une instance : {"row", "under", "name", "about", "here", "play", "enter" (sauf là où l'on est),
# "launcher", "worlds"}, puis {"edit", "remove"} ; anciennes versions : {"copy_all", "folder"}. Un dossier : {"row", "under", "add_folder", "add", "edit", "remove"}.
var rows := {}
# Les lignes des raccourcis de mondes, sous leur instance : {leur fichier: {"line", "play", "remove"}}.
var link_rows := {}
# Chaque instance n'est lue qu'une fois pour tous les raccourcis de la page (world_shortcuts.gd : find).
var _links_read := {}
# Les instances aux nombreux raccourcis (plus de LINKS_SHOWN) que le joueur a dépliées.
var unfolded := {}
# La ligne en surbrillance (un clic).
var picked := ""
var closed := {}
# Les mondes de chaque instance, comptés à l'ouverture et après chaque action : {chemin: Instances.worlds_in}. Dans un fil : la page s'affiche tout de
# suite, même avec des centaines de mondes.
var _counts := {}
# « Mon jeu » (0.1.3.6, #448) : elle a son image.
var _mine := ""
# Sur le Web, à regarder seulement (windows_preview.gd) : ces lignes-là, sans rien lire ; filled : appelé quand la page est remplie. Une ligne : {"path",
# "name", "depth", "folder", "count" (dossier)}, et pour une instance {"version", "worlds", "numbers" (Instances.numbers_of), "here", "mine"}.
var examples := []
var filled := Callable()
var _to_count := []
var _counter: Thread
var _counting := false
var _round := 0

func _ready() -> void:
	name = "InstancesPage"
	# Les images sont bien plus grandes que leur place : sans cela, un bord noir en pointillé en clair. Vaut pour toute la page.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22 if side in ["left", "right"] else 14)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	column.add_child(top)
	back_button = Button.new()
	back_button.text = "←"
	back_button.tooltip_text = "Retour"
	back_button.accessibility_name = back_button.tooltip_text
	back_button.custom_minimum_size = Vector2(46, 42)
	back_button.pressed.connect(func() -> void: back_wanted.emit())
	top.add_child(back_button)
	var title := _text("Instances", top, "OrbSection")
	gear_button = LauncherTheme.gear("Paramètres des instances", func() -> void: options_wanted.emit())
	top.add_child(gear_button)
	LauncherTheme.beside_title(title, gear_button)
	folder_button = _image_button("launcher_ouvrir_dossier", "Ouvrir le dossier des instances", top, func() -> void: Instances.Folders.Files.show(Instances.root_folder()), 44.0)
	add_folder_button = _image_button("pinceau_dossier_plus", "Nouveau dossier (dans celui qui est sélectionné)", top, func() -> void: new_folder(_picked_folder()), 44.0)
	add_button = _image_button("launcher_plus", "Nouvelle instance (dans le dossier sélectionné)", top, func() -> void: new_instance(_picked_folder()), 44.0)
	desk_button = LauncherTheme.cross(LauncherTheme.TO_DESK, func() -> void: desk_wanted.emit())
	top.add_child(desk_button)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	column.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	bar = ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 14
	bar.hide()
	column.add_child(bar)
	status = _text("", column, "OrbNote")
	if launcher_page != null:
		launcher_page.progress.connect(show_progress)
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			_stop_counting())
	questions = Worlds.new()
	add_child(questions)
	questions.visibility_changed.connect(func() -> void: _count_again.call_deferred())
	questions.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _text(words: String, parent: Node, kind := "") -> RichTextLabel:
	var label: RichTextLabel = Notes._label()
	label.text = words
	label.theme_type_variation = kind
	parent.add_child(label)
	return label

func _image_button(image: String, tip: String, parent: Node, action: Callable, size := ICON) -> Button:
	var button := Button.new()
	button.theme_type_variation = "LauncherIcon"
	button.icon = MenuImages.texture(image)
	button.expand_icon = true
	button.tooltip_text = tip
	button.accessibility_name = tip
	button.custom_minimum_size = Vector2(size + 10.0, size + 10.0)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(action)
	parent.add_child(button)
	if launcher_page != null and launcher_page.attach_sound.is_valid():
		launcher_page.attach_sound.call(button)
	return button

# --- Afficher ---

# Les dossiers sont relus à chaque ouverture : le joueur a pu les ranger dans l'explorateur.
func open(words := "") -> void:
	questions.close()
	picked = _here()
	if not examples.is_empty():
		fill()
		return
	var news := Instances.news
	Instances.news = ""
	fill(words if not words.is_empty() else news)
	_ask_left()

# La ligne « Tu es ici ».
func _here() -> String:
	for entry: Dictionary in examples:
		if entry.get("here", false):
			return entry.path
	return Instances.chosen

func focus_first() -> void:
	if questions.visible:
		questions.focus_first()
	elif rows.has(_here()):
		rows[_here()].row.grab_focus()
	else:
		back_button.grab_focus()

# same : rien n'a changé, les mondes ne sont pas comptés à nouveau.
func fill(words := "", same := false) -> void:
	_stop_counting()
	rows = {}
	link_rows = {}
	_to_count = []
	if not same:
		_links_read = {}
		_counts = {}
	for node in list.get_children():
		list.remove_child(node)
		node.queue_free()
	var entries := examples
	if entries.is_empty():
		_mine = Instances.default_instance()
		entries = [{"path": "", "name": Instances.MAIN, "depth": 0, "folder": false, "version": Instances.version_of("")}] + Instances.scan(closed)
	for entry: Dictionary in entries:
		if entry.folder:
			_add_folder(entry)
		else:
			_add_instance(entry)
			_add_links(entry)
	say(words)
	_count()
	if filled.is_valid():
		filled.call()
	if not examples.is_empty():
		return
	# Compter passe par le lien de chaque instance : des mondes mal rangés ont pu être retrouvés (instances.gd : _set_aside). Toujours dit.
	if not Instances.news.is_empty():
		say(" ".join([words, Instances.news]).strip_edges())
		Instances.news = ""

# Un message se lit bien ; sans message, discrètement, l'organisation des instances.
func say(words: String) -> void:
	# Plusieurs joueurs (0.3, #271) : à qui sont celles qui se voient.
	var view := Instances.Players.view() if words.is_empty() else {}
	status.text = words if not words.is_empty() else ("" if view.is_empty() else "Joueur : %s · " % view.name) + "Organisation des instances : %d" % Instances.LAYOUT
	status.theme_type_variation = "OrbNote" if words.is_empty() else ""

# all à 0 : on ne sait pas combien ; -1 : fini.
func show_progress(done: int, all: int) -> void:
	bar.visible = all >= 0
	bar.indeterminate = all <= 0
	bar.max_value = maxi(1, all)
	bar.value = done

# Une ligne : un grand bouton (le fond), et dessus l'image, le nom, une ligne dessous, puis les petits boutons.
func _row(entry: Dictionary, image: String, under: String, action: Callable, tip: String) -> Dictionary:
	var shift := MarginContainer.new()
	shift.add_theme_constant_override("margin_left", mini(entry.depth, 6) * SHIFT)
	list.add_child(shift)
	var button := Button.new()
	button.theme_type_variation = "LauncherTab"
	button.custom_minimum_size.y = ROW
	button.tooltip_text = tip
	button.accessibility_name = "%s, %s" % [entry.name, under]
	button.pressed.connect(action)
	shift.add_child(button)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 10)
	button.add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	# Textes agrandis (Paramètres → Vidéo) : la ligne grandit avec eux.
	line.minimum_size_changed.connect(func() -> void: button.custom_minimum_size.y = maxf(ROW, line.get_combined_minimum_size().y + 16.0))
	var picture := TextureRect.new()
	picture.texture = MenuImages.texture(image)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(54, 54)
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(picture)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(words)
	_short_text(entry.name, words, "RichTextLabel", 1.3)
	return {"row": button, "line": line, "under": _short_text(under, words, "OrbNote")}

# Une seule ligne, qui finit par « … » si la place manque : un RichTextLabel pousserait les boutons hors de l'écran. L'aspect de kind.
func _short_text(words: String, parent: Node, kind: String, bigger := 1.0) -> Label:
	var label := Label.new()
	label.text = words
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", roundi(get_theme_font_size("normal_font_size", kind) * bigger))
	_tint(label, kind)
	label.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	parent.add_child(label)
	return label

# La couleur de cet aspect-là, notée pour la remettre quand le thème change.
func _tint(label: Label, kind: String) -> void:
	label.set_meta("kind", kind)
	label.add_theme_color_override("font_color", get_theme_color("default_color", kind))

# Windows passe du sombre au clair, page ouverte (apparence « Automatique ») : seulement les couleurs. Rien n'est relu ; le défilement et le clavier ne bougent pas.
func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and is_instance_valid(list):
		for label: Label in list.find_children("*", "Label", true, false):
			if label.has_meta("kind"):
				_tint(label, label.get_meta("kind"))

# unsure : aucun trouvé, mais il y en a peut-être ; jamais annoncée vide.
static func worlds_text(count: int, unsure := false) -> String:
	if count == 0:
		return "mondes illisibles" if unsure else "aucun monde"
	return "1 monde" if count == 1 else "%d mondes" % count

func _worlds_words(path: String) -> String:
	if path.is_empty() and not _counts.has(path):
		_counts[path] = Instances.worlds_in(path)
	if not _counts.has(path):
		_to_count.append(path)
		return "…"
	return worlds_text(_counts[path].count, _counts[path].unsure)

# La petite ligne sous le nom, qui finit par ses mondes ; en entier au survol, même coupée à l'écran.
func _show_about(path: String) -> void:
	var row: Dictionary = rows[path]
	var words: String = row.about + _worlds_words(path)
	row.under.text = words
	row.row.tooltip_text = "%s\n%s" % [row.name, words]
	row.row.accessibility_name = "%s, %s%s" % [row.name, words, ", tu es ici" if row.here else ""]

func _count() -> void:
	if _to_count.is_empty():
		return
	var jobs := _to_count.map(func(path: String) -> Array: return [path, Instances.data_of(path, true)])
	var round_now := _round
	_counting = true
	_counter = Thread.new()
	_counter.start(func() -> void:
		for each: Array in jobs:
			if not _counting:
				return
			_counted.call_deferred(round_now, each[0], Instances.worlds_at(each[0], each[1])))

func _counted(round_then: int, path: String, found: Dictionary) -> void:
	if round_then != _round or not rows.has(path):
		return
	_counts[path] = found
	_show_about(path)

# Avant de toucher aux dossiers : un fichier encore lu empêcherait de les déplacer.
func _stop_counting() -> void:
	_round += 1
	_counting = false
	if _counter != null:
		_counter.wait_to_finish()
		_counter = null

# Une question refermée sans rien faire : les mondes pas encore comptés le sont, au lieu de rester à « … ».
func _count_again() -> void:
	if _counter == null and is_visible_in_tree() and not questions.visible and not launcher_page.busy():
		_to_count = _to_count.filter(func(path: String) -> bool: return rows.has(path) and not _counts.has(path))
		_count()

func _exit_tree() -> void:
	_stop_counting()

func _image_of(path: String) -> String:
	return "launcher_anciennes" if path.is_empty() else ("launcher_mon_jeu" if path == _mine else "launcher_instance")

func _add_instance(entry: Dictionary) -> void:
	var path: String = entry.path
	var main := path.is_empty()
	if entry.has("worlds"):
		_counts[path] = {"count": entry.worlds, "unsure": false}
	var row := _row(entry, "launcher_mon_jeu" if entry.get("mine", false) else _image_of(path), "", highlight.bind(path), "")
	row.name = entry.name
	if main:
		row.about = "%s ou avant · dernière version du jeu jouée : %s · " % [Instances.LAST_OLD, entry.version]
	else:
		var numbers: Array = entry.numbers if entry.has("numbers") else Instances.numbers_of(path)
		row.about = "Dernière version du jeu jouée : %s · instance n° %d · " % [entry.version, numbers[0]] + ("copie des mondes pas finie · " if numbers[2] else "")
	row.here = entry.get("here", path == Instances.chosen)
	if row.here:
		row.row.theme_type_variation = "LauncherHere"
		# Le gris des autres lignes se lit mal sur ce fond.
		_tint(row.under, "RichTextLabel")
		var here := _text("Tu es ici", row.line)
		here.autowrap_mode = TextServer.AUTOWRAP_OFF
		here.fit_content = true
		here.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		here.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.play = _image_button("launcher_jouer", "Jouer à « %s » (version du jeu %s)" % [entry.name, entry.version], row.line, play.bind(path), BIG)
	if row.here:
		# La place de la porte : les boutons restent alignés d'une ligne à l'autre.
		var door := Control.new()
		door.custom_minimum_size.x = BIG + 10.0
		door.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.line.add_child(door)
	else:
		row.enter = _image_button("launcher_entrer", "Entrer dans « %s », sans lancer le jeu" % entry.name, row.line, enter.bind(path), BIG)
	row.launcher = _image_button("launcher_fusee", "Ouvrir le launcher des anciennes versions du jeu" if main else "Ouvrir le launcher de « %s »" % entry.name, row.line, open_launcher.bind(path), BIG)
	row.worlds = _image_button("reglage_mondes", "Copier des mondes : en envoyer, ou en apporter", row.line, copy_worlds.bind(path))
	if main:
		row.copy_all = _image_button("launcher_tout_copier", COPY_ALL, row.line, copy_all)
		row.folder = _image_button("launcher_ouvrir_dossier", "Ouvrir le dossier des anciennes versions du jeu", row.line, func() -> void: Instances.Folders.Files.show(Instances.data_of("")))
	else:
		row.edit = _image_button("pinceau_renommer", "Renommer ou ranger", row.line, edit.bind(path))
		row.remove = _image_button("launcher_corbeille_rouge", "Mettre à la Poubelle", row.line, remove.bind(path))
	rows[path] = row
	_show_about(path)
	_show_picked(path)

# --- Les raccourcis de mondes d'une instance, juste dessous (#451 ; choix de l'utilisateur, 28.12) ---
# Le jeu ne les montre qu'à partir de la 0.1.3.11 (#497) ; ici, toujours. « Jouer » ouvre l'instance du vrai monde, comme sur sa ligne à elle : jamais une autre.
const LINKS_FOLDER := "raccourcis"
const LINKS_SHOWN := 4
const LINK_ROW := 46.0
# Pourquoi le vrai monde ne s'ouvre pas (world_shortcuts.gd : find).
const LINK_WORDS := {"poubelle": "dans la Poubelle", "introuvable": "introuvable", "en double": "dans plusieurs instances", "plus tard": "ne se lit pas maintenant", "abîmé": "abîmé : « Réparer »",
	"autre joueur": "chez un autre joueur", "plus récente": "rangé par une version plus récente", "illisible": "raccourci illisible"}

func _add_links(entry: Dictionary) -> void:
	# Presque toujours aucun : rien de plus à lire.
	if entry.path.is_empty() or not examples.is_empty() or not DirAccess.dir_exists_absolute(entry.path.path_join(LINKS_FOLDER)):
		return
	var links: Array = load(SHORTCUTS).list(entry.path)
	if links.size() > LINKS_SHOWN:
		var open_now := unfolded.has(entry.path)
		var line := _link_line(entry, "launcher_chevron_ouvert" if open_now else "launcher_chevron", "%d raccourcis de mondes" % links.size(), "")
		line.get_parent().tooltip_text = "Déplier ou replier"
		line.get_parent().pressed.connect(func() -> void:
			if not unfolded.erase(entry.path):
				unfolded[entry.path] = true
			fill("", true))
		if not open_now:
			return
	for link: Dictionary in links:
		_add_link(entry, link, load(SHORTCUTS).find(link, _links_read))

func _add_link(entry: Dictionary, link: Dictionary, found: Dictionary) -> void:
	var shortcuts: GDScript = load(SHORTCUTS)
	var opens: bool = found.state in [shortcuts.THERE, shortcuts.OLD]
	var where: String = "raccourci · dans « %s »" % found.instance_name if opens else LINK_WORDS.get(found.state, "")
	var line := _link_line(entry, "launcher_monde_raccourci", found.name, where)
	line.get_parent().tooltip_text = "%s\n%s" % [found.name, where]
	var play_button := _image_button("launcher_jouer", ("Jouer à « %s », dans « %s »" % [found.name, found.instance_name]) if opens else "Dire où est « %s »" % found.name, line, play_link.bind(link))
	play_button.disabled = not opens and found.choices.is_empty()
	var remove_button := _image_button("launcher_corbeille", "Enlever le raccourci : le vrai monde ne change pas", line, remove_link.bind(entry, link, found.name))
	remove_button.disabled = link.state == shortcuts.NEWER
	line.get_parent().pressed.connect(func() -> void: highlight(entry.path))
	link_rows[link.file] = {"line": line, "play": play_button, "remove": remove_button}

func _link_line(entry: Dictionary, image: String, words: String, more: String) -> HBoxContainer:
	var shift := MarginContainer.new()
	shift.add_theme_constant_override("margin_left", (mini(entry.depth, 6) + 1) * SHIFT)
	list.add_child(shift)
	var button := Button.new()
	button.theme_type_variation = "LauncherTab"
	button.flat = true
	button.accessibility_name = "%s, %s" % [words, more] if not more.is_empty() else words
	shift.add_child(button)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 10)
	button.add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	button.custom_minimum_size.y = LINK_ROW
	line.minimum_size_changed.connect(func() -> void: button.custom_minimum_size.y = maxf(LINK_ROW, line.get_combined_minimum_size().y + 8.0))
	var picture := TextureRect.new()
	picture.texture = MenuImages.texture(image)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(ICON, ICON)
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(picture)
	for each: Array in [[words, "RichTextLabel", 1.0], [more, "OrbNote", 1.0]]:
		var label := _short_text(each[0], line, each[1], each[2])
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return line

# Tout est regardé à cet instant : le monde ou son instance ont pu bouger depuis l'affichage.
func play_link(link: Dictionary) -> void:
	if _busy():
		return
	var shortcuts: GDScript = load(SHORTCUTS)
	var found: Dictionary = shortcuts.find(link)
	if not found.choices.is_empty():
		questions.ask("Où est « %s » ?" % found.name, "Le même monde, ou sa copie, est ici :", found.choices.map(func(choice: Dictionary) -> Array:
			return ["Dans « %s »" % choice.instance_name, func() -> void: fill("Le raccourci mène maintenant dans « %s »." % choice.instance_name if shortcuts.aim(link, choice.instance, link.id) else shortcuts.last_error)]),
			"Annuler", "launcher_monde_raccourci")
	elif found.state in [shortcuts.THERE, shortcuts.OLD]:
		questions.ask("Jouer à « %s » ?" % found.name, "Il est dans « %s » : c'est elle qui s'ouvre, avec ses réglages et son personnage.\nDans le jeu : Mes mondes, puis « %s »." % [found.instance_name, found.name],
			[["Jouer", play.bind(found.instance)]], "Annuler", "launcher_monde_raccourci")
	else:
		fill("« %s » : %s." % [found.name, LINK_WORDS.get(found.state, "introuvable")])

# name : le nom que montre sa ligne ; celui noté dans le raccourci peut être plus vieux.
func remove_link(entry: Dictionary, link: Dictionary, name: String) -> void:
	if _busy():
		return
	questions.ask("Enlever le raccourci « %s » ?" % name, "De « %s ». Seulement le raccourci : son vrai monde ne change pas." % entry.name, [["Enlever", func() -> void:
		if _busy([entry.path]) or _refused(entry.path):
			return
		# Comme dans « Stockage » : jamais pendant que cette instance est ouverte.
		var wrong: String = load("res://scripts/launcher/storage.gd").new().remove_link(entry.path, link.file)
		fill("Raccourci enlevé." if wrong.is_empty() else wrong)]], "Annuler", "launcher_monde_raccourci")

func _add_folder(entry: Dictionary) -> void:
	var path: String = entry.path
	var count: int = entry.count
	var holds := "1 instance" if count == 1 else "%d instances" % count
	if count == 0:
		# Pas « vide » : peut-être une instance ou un monde qui a perdu sa fiche.
		holds = "vide" if Instances.only_instances(path) else "aucune instance reconnue dedans"
	var row := _row(entry, "launcher_dossier", "Dossier · " + holds, toggle.bind(path), entry.name + "\nDéplier ou replier")
	row.row.flat = true
	var chevron := TextureRect.new()
	chevron.texture = MenuImages.texture("launcher_chevron" if closed.has(path) else "launcher_chevron_ouvert")
	chevron.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	chevron.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	chevron.custom_minimum_size = Vector2(22, 22)
	chevron.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.line.add_child(chevron)
	row.line.move_child(chevron, 0)
	row.add_folder = _image_button("pinceau_dossier_plus", "Nouveau dossier dans ce dossier", row.line, new_folder.bind(path))
	row.add = _image_button("launcher_plus", "Nouvelle instance dans ce dossier", row.line, new_instance.bind(path))
	row.edit = _image_button("pinceau_renommer", "Renommer ou ranger", row.line, edit.bind(path))
	row.remove = _image_button("launcher_corbeille", "Enlever le dossier ; ses instances restent", row.line, remove_folder.bind(path))
	rows[path] = row
	_show_picked(path)

# Un clic : la ligne se voit mieux, rien d'autre ne change.
func highlight(path: String) -> void:
	var before := picked
	picked = path
	for each: String in [before, path]:
		if rows.has(each):
			_show_picked(each)

func _show_picked(path: String) -> void:
	if not rows[path].has("here"):
		rows[path].row.flat = path != picked
		rows[path].row.theme_type_variation = "LauncherPicked" if path == picked else "LauncherTab"
	elif not rows[path].here:
		rows[path].row.theme_type_variation = "LauncherPicked" if path == picked else "LauncherTab"

# Un clic sur un dossier : il est sélectionné (les boutons du haut créent dedans), et se déplie ou se replie.
func toggle(path: String) -> void:
	if not examples.is_empty():
		return
	picked = path
	if closed.has(path):
		closed.erase(path)
	else:
		closed[path] = true
	fill("", true)
	if rows.has(path):
		rows[path].row.grab_focus()

# --- Agir ---

# Une copie ou une partie est en cours, ici ou dans une instance ouverte par un autre launcher (paths) : rien ne bouge.
func _busy(paths := []) -> bool:
	_stop_counting()
	var wrong := "Un instant : une copie, un téléchargement ou une partie est en cours." if launcher_page.busy() else ""
	for path: String in paths:
		if wrong.is_empty() and launcher_page.open_elsewhere(path):
			wrong = Instances._who(path, Instances.OPEN_ELSEWHERE)
	if not wrong.is_empty():
		say(wrong)
		return true
	return false

# Trop récente, ou partie ailleurs entre-temps.
func _refused(path: String) -> bool:
	if Instances.gone(path) or Instances.too_new(path):
		fill(Instances.last_error)
		return true
	return false

# Dans la dernière version du jeu jouée. Les mondes du dossier OrbMeka ouverts ailleurs : le launcher le voit lui-même avant de lancer (note du retour).
func play(path: String) -> void:
	_go(path, "play", "", [] if path.is_empty() else [path])

func enter(path: String) -> void:
	_go(path, "instances", "Tu es dans « %s ». Pour y jouer : le triangle vert, sur sa ligne." % Instances.name_of(path))

func open_launcher(path: String) -> void:
	_go(path, "launcher")

# then : ce qui s'ouvre ensuite (launcher_page.gd : choose_instance) ; news : à dire en revenant ici, même si l'écran est refait dans ses données
# (même version que ce programme) ; paths : _busy.
func _go(path: String, then: String, news := "", paths := []) -> void:
	if _busy(paths) or _refused(path):
		return
	Instances.news = news
	launcher_page.choose_instance(path, then)
	if not Instances.last_error.is_empty():
		Instances.news = ""
		say(Instances.last_error)

# Où créent les boutons du haut : dans le dossier sélectionné, sinon tout en haut.
func _picked_folder() -> String:
	return picked if rows.has(picked) and not rows[picked].has("here") else ""

func new_instance(place := "") -> void:
	if not _busy():
		pick_wanted.emit("Choisir la version de la nouvelle instance", "launcher_plus", func(version: String) -> void:
			opened.emit()
			launcher_page.ask_new_instance(version, "instances", questions, place))

const COPY_ALL := "Tout copier dans une nouvelle instance"

# Le dossier OrbMeka en entier (0.1.3.5, #445) : ses mondes, chacun à sa place, et ses réglages, dans une instance faite pour ça.
func copy_all() -> void:
	if _busy([""]):
		return
	# Une liste abîmée : ses mondes seraient oubliés sans que rien ne le dise.
	if not launcher_page.copies().lists_readable(Instances.index_of("")):
		questions.ask("Une liste des mondes des anciennes versions du jeu est illisible", "Rien n'est copié : des mondes seraient oubliés. Tes fichiers n'ont pas bougé.", [], "D'accord")
		return
	# La liste que le launcher copiera, un monde une seule fois.
	var count: int = launcher_page.copies().entries(Instances.index_of(""), true).size()
	if count == 0:
		questions.ask("Aucun monde trouvé dans les anciennes versions du jeu", "Rien à copier : aucune instance n'est créée.", [], "D'accord")
		return
	var taken := Instances.scan({}, true).map(func(entry: Dictionary) -> String: return entry.name.to_lower())
	var free_name := "Mes mondes"
	var number := 2
	while free_name.to_lower() in taken:
		free_name = "Mes mondes %d" % number
		number += 1
	var more := "Ton monde y est copié, à sa place, avec les réglages.\nC'est une copie : l'original reste" if count == 1 else "Tes %d mondes y sont tous copiés, chacun à sa place, avec les réglages.\nCe sont des copies : les originaux restent" % count
	var go := func(words: String, place: String) -> String: return launcher_page.copy_everything(words, place, _all_copied)
	questions.ask_name(COPY_ALL, free_name, Instances.MAX_NAME, Instances.folders(), "", go, "Tout copier", more + " dans les anciennes versions du jeu, et jouer d'un côté ne change pas l'autre.")

# path : la nouvelle instance ; wrong : ce qui n'a pas marché, ou "".
func _all_copied(path: String, wrong: String) -> void:
	var name := Instances.name_of(path)
	var more: String = _placed_up() + ("" if launcher_page.not_listed.is_empty() else " " + launcher_page.not_listed)
	if wrong.is_empty() and is_visible_in_tree():
		fill()
		_go(path, "instances", "Tu es dans « %s », avec une copie de tous les mondes des anciennes versions du jeu. Les originaux n'ont pas bougé.%s" % [name, more])
		return
	# Un monde manque : on n'y entre pas, l'écran refait oublierait lesquels. Page fermée entre-temps : c'est dit en y revenant.
	var failed: Array = launcher_page.failed
	if not failed.is_empty():
		launcher_page.left = {"to": path, "worlds": failed}
		Instances.news = "« %s » est créée, mais tous les mondes n'y sont pas. Les originaux n'ont pas bougé.%s" % [name, more]
	else:
		Instances.news = wrong if not wrong.is_empty() else "« %s » est prête, avec une copie de tous les mondes des anciennes versions du jeu : la porte, sur sa ligne, y fait entrer.%s" % [name, more]
	if is_visible_in_tree():
		open()

func new_folder(inside := "") -> void:
	if _busy():
		return
	questions.ask_name("Nouveau dossier", "", Instances.MAX_NAME, Instances.folders(), inside, func(words: String, place: String) -> String:
		var made := Instances.create_folder(place, words)
		if made.is_empty():
			return Instances.last_error
		# Le nouveau se voit : ce qui le contient se déplie.
		while place.length() > Instances.root.length():
			closed.erase(place)
			place = place.get_base_dir()
		fill()
		return "", "Créer")

func edit(path: String) -> void:
	if _busy(_inside(path)):
		return
	var parent := path.get_base_dir()
	var name := Instances.name_of(path)
	questions.ask_name("« %s »" % name, name, Instances.MAX_NAME, Instances.folders(path), "" if parent == Instances.root else parent, func(words: String, place: String) -> String:
		if Instances.arrange(path, words, place).is_empty():
			return Instances.last_error
		# Une instance ouverte ici change d'adresse : le launcher suit.
		launcher_page.instance_chosen.emit(false, "instances")
		return "")

# Les instances d'un dossier, ou elle-même ; celles des autres joueurs aussi : le dossier les emmène.
func _inside(path: String) -> Array:
	return Instances.scan({}, true).filter(func(entry: Dictionary) -> bool: return not entry.folder and (entry.path + "/").begins_with(path + "/")).map(func(entry: Dictionary) -> String: return entry.path)

func remove(path: String) -> void:
	if _busy([path]):
		return
	if path == Instances.chosen:
		questions.ask(Instances.INSIDE, "Entre d'abord dans une autre instance.", [], "D'accord")
		return
	var name := Instances.name_of(path)
	questions.ask("Mettre « %s » à la Poubelle ?" % name, "Avec %s et ses réglages : tu peux la remettre depuis la Poubelle, sur le bureau.%s\nSes versions du jeu sont effacées directement : elles se retéléchargent." % [its_worlds(Instances.worlds_in(path)), _days_words()] + _links_words(path), [
		["Mettre à la Poubelle", func() -> void: fill("« %s » est à la Poubelle." % name if Instances.trash(path) else Instances.last_error)]])

# Les raccourcis (#451) qui mènent à ses mondes.
static func _links_words(path: String) -> String:
	var words: String = load(SHORTCUTS).warning(path)
	return "" if words.is_empty() else "\n" + words

# Combien de temps elle y reste (trash_bin.gd ; 0 : toujours).
static func _days_words() -> String:
	if not ResourceLoader.exists(Instances.TRASH):
		return ""
	var days: int = load(Instances.TRASH).days()
	return " Elle y reste jusqu'à ce que tu l'effaces." if days <= 0 else " Elle y reste %s : ça se règle dans la Poubelle." % ("un jour" if days == 1 else "%d jours" % days)

# Sous-dossiers et dossiers protégés compris (0.1.3.4).
static func its_worlds(found: Dictionary) -> String:
	if found.count == 0:
		return "ses mondes (illisibles d'ici)" if found.unsure else "ses copies"
	var words := "son monde" if found.count == 1 else "ses %d mondes" % found.count
	return words if found.guarded == 0 else words + (", protégé," if found.count == 1 else ", dont %d protégé%s," % [found.guarded, "s" if found.guarded > 1 else ""])

func remove_folder(path: String) -> void:
	if _busy(_inside(path)):
		return
	# Même arrêté en route : ce qui est déjà remonté a changé d'adresse, le launcher suit.
	if not Instances.remove_folder(path):
		Instances.news = Instances.last_error
	launcher_page.instance_chosen.emit(false, "instances")

# En envoyer, ou en apporter (launcher_worlds.gd : ask_copy). « Anciennes versions du jeu » en dernier : un monde récent copié là peut s'abîmer.
func copy_worlds(path: String) -> void:
	if _busy() or _refused(path):
		return
	if Instances.index_of(path).is_empty():
		say(Instances.last_error)
		return
	var others := Instances.scan().filter(func(entry: Dictionary) -> bool: return not entry.folder) + [{"path": "", "name": Instances.MAIN, "version": Instances.version_of("")}]
	others = others.filter(func(entry: Dictionary) -> bool: return entry.path != path and not Instances.too_new(entry.path)).map(_end)
	questions.ask_copy(_end({"path": path, "name": Instances.name_of(path), "version": Instances.version_of(path)}), others, _worlds_of, _copy_or_link)

func _end(entry: Dictionary) -> Dictionary:
	return {"path": entry.path, "name": entry.name, "version": entry.version, "image": _image_of(entry.path), "shows": load(SHORTCUTS).shown_in(entry.version)}

func _worlds_of(path: String) -> Array:
	var index := Instances.index_of(path)
	return [] if index.is_empty() else launcher_page.copies().worlds_of(index)

# picked : {identifiant: monde}, ceux cochés.
func _copy_or_link(from: String, to: String, picked: Dictionary, link: bool) -> void:
	if link:
		_link_to(from, to, picked.keys())
		return
	var names := {}
	for id: String in picked:
		names[id] = picked[id].name
	_copy_to(from, to, picked.keys(), names)

# Des raccourcis au lieu de copies (#451) : le même monde, dans les deux instances. Rien n'est écrit dans celle du vrai monde.
func _link_to(path: String, to: String, ids: Array) -> void:
	if _busy([to]) or _refused(to) or _refused(path):
		return
	var wrong := []
	var made := 0
	for id: String in ids:
		if not load(SHORTCUTS).make(to, path, id).is_empty():
			made += 1
		elif not load(SHORTCUTS).last_error in wrong:
			wrong.append(load(SHORTCUTS).last_error)
	fill(" ".join(["%s dans « %s »." % ["Aucun raccourci" if made == 0 else ("1 raccourci" if made == 1 else "%d raccourcis" % made), Instances.name_of(to)]] + wrong))

# names : {identifiant: nom}, comme à l'écran.
func _copy_to(path: String, to: String, ids: Array, names: Dictionary) -> void:
	if _busy([to]) or _refused(to):
		return
	# Un deuxième essai ne double pas ceux qui y sont déjà sans le dire.
	var index := Instances.index_of(to)
	if index.is_empty():
		say(Instances.last_error)
		return
	var picked := ids.map(func(id: String) -> Array: return [path, id, names.get(id, "")])
	var known: Array = launcher_page.copies().worlds_of(index).map(func(world: Dictionary) -> String: return world.id)
	var there := picked.filter(func(each: Array) -> bool: return each[1] in known)
	if there.is_empty():
		_send(picked, to)
		return
	var others := picked.filter(func(each: Array) -> bool: return not each[1] in known)
	# Ceux qui y sont ne changent jamais : une copie de plus a un autre nom.
	var twin := "Une copie de plus s'appellera « %s (2) »." % there[0][2]
	var answers := [["Tout copier quand même", _send.bind(picked, to), twin]]
	var more := "Déjà là : %s. " % _names(there.map(func(each: Array) -> String: return each[2]))
	if others.is_empty():
		more += twin
	else:
		more += "À copier sans %s : %s." % ["lui" if there.size() == 1 else "eux", "1 monde" if others.size() == 1 else "%d mondes" % others.size()]
		answers.push_front(["Copier seulement les autres" if others.size() > 1 else "Copier seulement l'autre", _send.bind(others, to), _names(others.map(func(each: Array) -> String: return each[2]))])
	questions.ask(("%d monde%s sur %d %s déjà dans « %s »" % [there.size(), "s" if there.size() > 1 else "", picked.size(), "sont" if there.size() > 1 else "est", Instances.name_of(to)]) if picked.size() > there.size()
		else ("%s déjà dans « %s »" % ["Ce monde est" if there.size() == 1 else "Ces %d mondes sont" % there.size(), Instances.name_of(to)]), more, answers)

# Les premiers noms, puis combien d'autres.
static func _names(names: Array) -> String:
	var shown := names.slice(0, 4).map(func(name: String) -> String: return "« %s »" % name)
	return ", ".join(shown) + ("" if names.size() <= 4 else " et %d autres" % (names.size() - 4))

func _send(picked: Array, to: String) -> void:
	if _busy([to]) or _refused(to):
		return
	launcher_page.send_worlds(picked, to, func(wrong: String) -> void:
		var done: int = picked.size() - launcher_page.failed.size()
		launcher_page.left = {} if launcher_page.failed.is_empty() else {"to": to, "worlds": launcher_page.failed}
		fill(wrong if not wrong.is_empty() and launcher_page.failed.is_empty() else "%s dans « %s »." % ["Aucun monde copié" if done == 0 else ("1 monde copié" if done == 1 else "%d mondes copiés" % done), Instances.name_of(to)]
			+ _placed_up())
		if is_visible_in_tree():
			_ask_left())

# Ceux de la dernière copie qui n'ont pas pu garder leur dossier.
func _placed_up() -> String:
	return "" if launcher_page.placed_up.is_empty() else " Directement dans Mes mondes, son dossier serait trop profond : %s." % _names(launcher_page.placed_up)

# Ceux qui n'ont pas pu être copiés, et pourquoi : réessayer seulement eux.
func _ask_left() -> void:
	var left: Dictionary = launcher_page.left if launcher_page != null else {}
	if left.is_empty():
		return
	launcher_page.left = {}
	var worlds: Array = left.worlds
	var reasons := {}
	for each: Dictionary in worlds:
		reasons.get_or_add(each.why, []).append(each.name if not each.name.is_empty() else "Monde sans nom")
	# La raison dit parfois déjà le nom du monde.
	var lines := reasons.keys().map(func(why: String) -> String: return why if reasons[why].size() == 1 and why.contains(reasons[why][0]) else "%s : %s" % [_names(reasons[why]), why])
	questions.ask("%s dans « %s »" % ["1 monde n'a pas été copié" if worlds.size() == 1 else "%d mondes n'ont pas été copiés" % worlds.size(), Instances.name_of(left.to)],
		"\n".join(lines) + "\nLes originaux n'ont pas bougé.", [["Réessayer", _send.bind(worlds.map(func(each: Dictionary) -> Array: return [each.from, each.id, each.name]), left.to)]], "Fermer")
