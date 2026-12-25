extends Control
# La page « Instances » (0.1.3.3, #442) : le jeu principal, puis les instances et leurs dossiers, comme dans l'explorateur. Un clic sur
# une ligne la met seulement en surbrillance ; « Entrer » fait passer dans l'instance, sans lancer le jeu et sans quitter la page (on
# joue avec « Jouer », sur le bureau) ; « Tu es ici » là où l'on est. Puis, en image : changer de version, copier des mondes, nom et
# place, corbeille. En haut à droite : le dossier de toutes les instances, dans l'explorateur (un seul bouton, choix de l'utilisateur ; le
# jeu principal a le sien, il est rangé ailleurs), un dossier avec un petit plus vert, et un simple plus vert pour une nouvelle instance.
# Les dossiers eux-mêmes : instances.gd ; les mondes et le choix d'une version : launcher_page.gd.
const Instances = preload("res://scripts/launcher/instances.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Notes = preload("res://scripts/launcher/launcher_notes.gd")
const Worlds = preload("res://scripts/launcher/launcher_worlds.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const ICON := 32.0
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
# Lignes affichées : {chemin: {"row", "here", "enter", "version", "worlds", "folder", "edit", "remove"…}}.
var rows := {}
# La ligne en surbrillance (un clic).
var picked := ""
var closed := {}
# Les mondes de chaque instance, comptés à l'ouverture et après chaque action : {chemin: Instances.worlds_in}. Dans un fil : la page s'affiche tout de
# suite, même avec des centaines de mondes.
var _counts := {}
var _to_count := []
var _counter: Thread
var _counting := false
var _round := 0

func _ready() -> void:
	name = "InstancesPage"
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
	folder_button = _image_button("launcher_ouvrir_dossier", "Ouvrir le dossier des instances", top, func() -> void: OS.shell_open(Instances.root_folder()), 44.0)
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
	picked = Instances.chosen
	fill(words if not words.is_empty() else Instances.news)
	Instances.news = ""
	_ask_left()

func focus_first() -> void:
	if questions.visible:
		questions.focus_first()
	elif rows.has(Instances.chosen):
		rows[Instances.chosen].row.grab_focus()
	else:
		back_button.grab_focus()

# same : rien n'a changé, les mondes ne sont pas comptés à nouveau.
func fill(words := "", same := false) -> void:
	_stop_counting()
	rows = {}
	_to_count = []
	if not same:
		_counts = {}
	for node in list.get_children():
		list.remove_child(node)
		node.queue_free()
	_add_instance({"path": "", "name": Instances.MAIN, "depth": 0, "version": Instances.version_of("")})
	for entry: Dictionary in Instances.scan(closed):
		if entry.folder:
			_add_folder(entry)
		else:
			_add_instance(entry)
	status.text = words if not words.is_empty() else "Launcher %d · organisation des instances : %d" % [Instances.LAUNCHER, Instances.LAYOUT]
	_count()

func say(words: String) -> void:
	status.text = words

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
	var label: RichTextLabel
	for each: Array in [[entry.name, ""], [under, "OrbNote"]]:
		label = _text(each[0], words, each[1])
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.clip_contents = true
		label.selection_enabled = false
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if each[1].is_empty():
			label.add_theme_font_size_override("normal_font_size", roundi(label.get_theme_font_size("normal_font_size") * 1.3))
	return {"row": button, "line": line, "under": label}

# unsure : aucun trouvé, mais il y en a peut-être ; jamais annoncée vide.
static func worlds_text(count: int, unsure := false) -> String:
	if count == 0:
		return "mondes illisibles" if unsure else "aucun monde"
	return "1 monde" if count == 1 else "%d mondes" % count

const COUNTING := "…"

func _worlds_words(path: String) -> String:
	if path.is_empty() and not _counts.has(path):
		_counts[path] = Instances.worlds_in(path)
	if not _counts.has(path):
		_to_count.append(path)
		return COUNTING
	return worlds_text(_counts[path].count, _counts[path].unsure)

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
	var button: Button = rows[path].row
	rows[path].under.text = rows[path].under.text.trim_suffix(COUNTING) + _worlds_words(path)
	button.accessibility_name = button.accessibility_name.replace(COUNTING, _worlds_words(path))

# Avant de toucher aux dossiers : un fichier encore lu empêcherait de les déplacer.
func _stop_counting() -> void:
	_round += 1
	_counting = false
	if _counter != null:
		_counter.wait_to_finish()
		_counter = null

func _exit_tree() -> void:
	_stop_counting()

func _add_instance(entry: Dictionary) -> void:
	var path: String = entry.path
	var row := _row(entry, "launcher_depart_jouer" if path.is_empty() else "launcher_instance", ("Le jeu, comme toujours · version %s · %s" % [entry.version, _worlds_words(path)]) if path.is_empty() else "Instance · version %s · organisation %d · %s" % [entry.version, Instances.layout_of(path), _worlds_words(path)], highlight.bind(path), entry.name)
	row.here = path == Instances.chosen
	if row.here:
		row.row.theme_type_variation = "LauncherHere"
		var here := _text("Tu es ici", row.line)
		here.autowrap_mode = TextServer.AUTOWRAP_OFF
		here.fit_content = true
		here.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		here.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.row.accessibility_name += ", tu es ici"
	else:
		row.enter = _image_button("launcher_entrer", "Entrer dans « %s », sans lancer le jeu" % entry.name, row.line, enter.bind(path), 42.0)
	if path.is_empty():
		_gap(row.line)
	else:
		row.version = _image_button("launcher_changer_version", "Changer de version", row.line, change_version.bind(path))
	row.worlds = _image_button("reglage_mondes", "Copier des mondes dans une autre instance", row.line, copy_worlds.bind(path))
	if path.is_empty():
		row.folder = _image_button("launcher_ouvrir_dossier", "Ouvrir le dossier du jeu principal", row.line, func() -> void: OS.shell_open(Instances.data_of("")))
		_gap(row.line)
	else:
		row.edit = _image_button("pinceau_renommer", "Renommer ou ranger", row.line, edit.bind(path))
		row.remove = _image_button("launcher_corbeille", "Mettre à la corbeille", row.line, remove.bind(path))
	rows[path] = row
	_show_picked(path)

# La place d'un bouton que le jeu principal n'a pas : les autres restent alignés.
func _gap(line: HBoxContainer) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.x = ICON + 10.0
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(gap)

func _add_folder(entry: Dictionary) -> void:
	var path: String = entry.path
	var count: int = entry.count
	var row := _row(entry, "launcher_dossier", "Dossier · " + ("vide" if count == 0 else ("1 instance" if count == 1 else "%d instances" % count)), toggle.bind(path), "Déplier ou replier")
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
			wrong = "« %s » est encore ouverte dans une autre version du jeu : la fermer d'abord." % Instances.name_of(path)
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

func enter(path: String) -> void:
	if _busy() or _refused(path):
		return
	# Même version que ce programme : l'écran est refait dans ses données, et le dit en revenant ici.
	Instances.news = "Tu es dans « %s ». Pour y jouer : Jouer, sur le bureau." % Instances.name_of(path)
	launcher_page.choose_instance(path)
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

func change_version(path: String) -> void:
	if not _busy([path]) and not _refused(path):
		pick_wanted.emit("Choisir la version de « %s »" % Instances.name_of(path), "launcher_changer_version", func(version: String) -> void:
			opened.emit()
			if version != Instances.version_of(path):
				launcher_page.ask_change(path, version, questions))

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

# Les instances d'un dossier, ou elle-même.
func _inside(path: String) -> Array:
	return Instances.scan().filter(func(entry: Dictionary) -> bool: return not entry.folder and (entry.path + "/").begins_with(path + "/")).map(func(entry: Dictionary) -> String: return entry.path)

func remove(path: String) -> void:
	if _busy([path]):
		return
	if path == Instances.chosen:
		questions.ask(Instances.INSIDE, "Entre d'abord dans une autre instance, ou dans le jeu principal.", [], "D'accord")
		return
	questions.ask("Mettre « %s » à la corbeille ?" % Instances.name_of(path), "Avec %s et ses réglages. La corbeille de Windows permet de la reprendre, sauf si elle est désactivée ou trop petite." % its_worlds(Instances.worlds_in(path)), [
		["Mettre à la corbeille", func() -> void: fill("Mise à la corbeille." if Instances.trash(path) else Instances.last_error)]])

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

func copy_worlds(path: String) -> void:
	if _busy() or _refused(path):
		return
	var from := Instances.index_of(path)
	if from.is_empty():
		say(Instances.last_error)
		return
	# Le jeu principal s'ouvre avec ce programme, même si une version plus ancienne y a joué en dernier.
	var targets := [{"path": "", "name": Instances.MAIN, "version": Launcher.current_version()}] + Instances.scan().filter(func(entry: Dictionary) -> bool: return not entry.folder)
	targets = targets.filter(func(entry: Dictionary) -> bool: return entry.path != path and not Instances.too_new(entry.path))
	var worlds: Array = launcher_page.copies().worlds_of(from)
	var names := {}
	for world: Dictionary in worlds:
		names[world.id] = world.name
	questions.ask_copy_to(Instances.name_of(path), worlds, targets, func(to: String, ids: Array) -> void: _copy_to(path, to, ids, names))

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
			+ ("" if launcher_page.placed_up.is_empty() else " Directement dans Mes mondes, son dossier serait trop profond : %s." % _names(launcher_page.placed_up)))
		if is_visible_in_tree():
			_ask_left())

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
