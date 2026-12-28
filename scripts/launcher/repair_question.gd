extends "res://scripts/launcher/launcher_worlds.gd"
# Les questions de « Réparer » (0.1.3.7, demandes de l'utilisateur, #477 et #481), avant que quoi que ce soit ne commence : ce qui va être réparé, de quelle version du
# jeu viennent les fichiers, et pour laquelle ils seront remis en ordre. « D'accord », « Changer » (les deux versions), ou « Annuler ». La page : repair_page.gd ;
# les règles des versions : repair_versions.gd. 0.1.3.8 (#482) : un dossier ou un zip ? Et sa copie réparée : dans le jeu, ou à part ?
const Instances = preload("res://scripts/launcher/instances.gd")
const Backup = preload("res://scripts/launcher/backup.gd")
const Known = preload("res://scripts/launcher/known_layout.gd")
const REASSURE := "La version d'origine est seulement une information pour aider : même si elle n'est pas juste, la réparation marche quand même."
const YES := "D'accord"
const CHANGE := "Changer"
# Sans Release : rien à lancer. Les plus anciennes d'avant la 0.0.9 non plus, pour beaucoup.
const TARGETS_SINCE := "0.0.9"
const NOT_PUBLISHED := ["0.1.1.2", "0.1.2.1"]
# Où va la copie réparée : [image, nom, petite ligne].
const IN_GAME := ["launcher_instance", "Dans le jeu", "Une nouvelle instance"]
const APART := ["launcher_ouvrir_dossier", "À part", "Un dossier réparé, hors du jeu"]
const WAY_IMAGE := 76.0
const SIDES := {"source": "D'où viennent les fichiers", "target": "Les remettre en ordre pour"}

var yes_button: Button
# « Changer » : un par endroit.
var change_buttons := []
# Un dossier, un zip ; puis « Dans le jeu », « À part », et « Autre endroit ».
var folder_button: Button
var zip_button: Button
var game_button: Button
var apart_button: Button
var place_chooser: Button
var _side := "target"
var _series := ""

# place : {"path", "where", "source": "" si on ne sait pas, "target", "free": la version de destination peut changer, "fits": Callable(version) -> {"ok", "why"}} ; ce que le
# joueur choisit y est écrit.
static func sentence(place: Dictionary) -> String:
	var from := "Nous ne savons pas de quelle version du jeu viennent ces fichiers." if place.source.is_empty() else "Nous pensons que ces fichiers viennent de la version %s." % place.source
	return from + "\nNous allons les remettre en ordre pour la version %s." % place.target

# lines : ce qui a été choisi, à redire ; more : ce qui se répare avec, sinon ce serait une moitié ; go(), une fois d'accord.
func ask_repair(words: String, lines: Array, more: Array, places: Array, go: Callable) -> void:
	_clear(words)
	for each: String in lines:
		_line(each)
	if not more.is_empty():
		_line("Réparé en même temps, car ça va ensemble :\n" + "\n".join(more.map(func(each: String) -> String: return "•  " + each)))
	var again := ask_repair.bind(words, lines, more, places, go)
	_versions(places, again)
	text.text = REASSURE if not places.is_empty() else ""
	_answers(places, again, func() -> void:
		close()
		go.call())
	_show()

# Windows a un choix pour les dossiers, et un autre pour les fichiers : deux images. folder() et zip() les ouvrent.
func ask_what(folder: Callable, zip: Callable) -> void:
	ask_big("Que veux-tu réparer ?", "Il n'est jamais changé : OrbMeka en répare une copie.", [
		["launcher_dossier", "Un dossier", "Une copie, un ancien disque…", folder],
		["launcher_tout_sauvegarder", "Un fichier zip", "Fait par OrbMeka, ou par toi", zip]])
	folder_button = rows.get_child(0).get_child(0)
	zip_button = rows.get_child(0).get_child(1)
	_safe("Annuler", close)
	focus_first()

# Un autre dossier, ou un zip : found, de repair_elsewhere.gd (examine). place.apart : le choix du joueur, « à part » ou dans le jeu ; at() : où elle irait, à part
# (repair_elsewhere.gd : apart) ; pick(puis) : lui demander un autre endroit. go(nom) rend ce qui ne va pas, ou "" (la question se ferme).
func ask_folder(folder: String, found: Dictionary, name: String, place: Dictionary, at: Callable, pick: Callable, go: Callable) -> void:
	_clear("Réparer ce zip ?" if found.zip else "Réparer ce dossier ?")
	_note_line(folder.replace("/", "\\"))
	for part: Dictionary in found.parts:
		_part(part)
	var again := ask_folder.bind(folder, found, name, place, at, pick, go)
	_ways(place, again)
	var it := "Ce zip" if found.zip else "Ce dossier"
	if place.apart:
		_ask_apart(it, found, place, at, pick, go, again)
		return
	_line("Nom de la nouvelle instance" if found.parts.size() == 1 else "Le nom devant chaque nouvelle instance")
	# Le nom déjà écrit reste, après « Changer », ou un tour par « À part ».
	_name_and_place(place.get("name", name), Instances.MAX_NAME, [], "")
	name_field.text_changed.connect(func(words: String) -> void: place.name = words)
	_versions([place], again)
	text.text = "%s n'est jamais changé : OrbMeka en répare une copie (%s), dans une nouvelle instance.\n%s" % [it, Backup._size_text(found.size), REASSURE]
	_answers([place], again, func() -> void: _try(func(words: String, _place: String) -> String: return go.call(words)))
	name_field.text_submitted.connect(func(_words: String) -> void: yes_button.pressed.emit())
	_show()

# Deux images côte à côte : celle qui est choisie est en couleur.
func _ways(place: Dictionary, again: Callable) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	rows.add_child(line)
	var group := ButtonGroup.new()
	var buttons_made := []
	for way: Array in [IN_GAME, APART]:
		var on: bool = place.apart == (way == APART)
		var button := _toggle("", on, line)
		button.theme_type_variation = "LauncherTile"
		button.button_group = group
		button.accessibility_name = "%s : %s" % [way[1], way[2]]
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_fill_big(button, way)
		button.get_child(0).get_child(0).custom_minimum_size.y = WAY_IMAGE
		button.pressed.connect(func() -> void:
			if not on:
				place.apart = way == APART
				again.call()
				(apart_button if place.apart else game_button).grab_focus())
		buttons_made.append(button)
	game_button = buttons_made[0]
	apart_button = buttons_made[1]

# À part : rien à choisir que l'endroit. Un endroit qui ne va pas est dit, et « D'accord » attend.
func _ask_apart(it: String, found: Dictionary, place: Dictionary, at: Callable, pick: Callable, go: Callable, again: Callable) -> void:
	change_buttons = []
	var there: Dictionary = at.call()
	var line := _row("launcher_dossier", "« %s »" % there.path.get_file())
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_theme_constant_override("separation", 0)
	line.get_child(1).reparent(column)
	line.add_child(column)
	_note_line("dans " + there.path.get_base_dir().replace("/", "\\")).reparent(column)
	place_chooser = _button("Autre endroit", func() -> void: pick.call(func(parent: String) -> void:
		place.parent = parent
		again.call()), line)
	place_chooser.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.text = "%s n'est jamais changé, et rien n'est mis dans le jeu. Sa copie réparée (%s) garde sa version du jeu.\nLes programmes du jeu n'y sont pas : le launcher les retélécharge." % [it, Backup._size_text(found.whole)]
	message.text = there.why
	message.visible = not there.why.is_empty()
	_answers([], again, func() -> void:
		message.text = go.call("")
		message.visible = not message.text.is_empty()
		if message.text.is_empty():
			close())
	yes_button.disabled = not there.why.is_empty()
	_show()

func _answers(places: Array, again: Callable, go: Callable) -> void:
	yes_button = _button(YES, go)
	if places.size() == 1:
		_change_button(places[0], again, buttons)
	_safe("Annuler", close)

func _note_line(words: String) -> Label:
	var label := Label.new()
	label.text = words
	label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	label.add_theme_font_size_override("font_size", get_theme_font_size("normal_font_size", "OrbNote"))
	label.add_theme_color_override("font_color", get_theme_color("default_color", "OrbNote"))
	rows.add_child(label)
	return label

func _row(image: String, words: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	rows.add_child(line)
	var picture := TextureRect.new()
	picture.texture = MenuImages.texture(image)
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(52, 52)
	line.add_child(picture)
	var label: RichTextLabel = Notes._label()
	label.text = words
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(label)
	return line

func _part(part: Dictionary) -> void:
	var worlds: String = "aucun monde" if part.worlds == 0 else ("1 monde" if part.worlds == 1 else "%d mondes" % part.worlds)
	_row("launcher_instance", "%s : %s%s" % [part.name, worlds, "" if part.source.is_empty() else ", version " + part.source])

# Un endroit : la phrase entière ; plusieurs : une ligne chacun, « d'où → pour ».
func _versions(places: Array, again: Callable) -> void:
	change_buttons = []
	if places.size() == 1:
		_row(_image_of(places[0]), sentence(places[0]))
		return
	if places.size() > 1:
		_line("Nous pensons savoir de quelle version du jeu viennent ces fichiers, et pour laquelle les remettre en ordre :")
	for place: Dictionary in places:
		var line := _row(_image_of(place), "%s\n%s  →  %s" % [place.where, "?" if place.source.is_empty() else place.source, place.target])
		_change_button(place, again, line)

# L'autre dossier devient une instance, lui aussi.
func _image_of(place: Dictionary) -> String:
	return "launcher_anciennes" if place.path.is_empty() else ("launcher_mon_jeu" if place.where == Instances.MINE else "launcher_instance")

func _change_button(place: Dictionary, again: Callable, parent: Node) -> void:
	var button := _button(CHANGE, func() -> void:
		_side = "target" if place.free else "source"
		_series = ""
		_ask_versions(place, again), parent)
	button.tooltip_text = "Choisir les versions du jeu pour « %s »" % place.where
	button.accessibility_name = button.tooltip_text
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	change_buttons.append(button)

# --- « Changer » : les deux versions ---

static var _known := []

# Les séries, la plus récente d'abord : {"0.1.3": ["0.1.3.7", "0.1.3.6"…]…}. its : celles de cet endroit ; plus récentes que ce bureau, elles y sont aussi (#495).
static func series(side: String, its := []) -> Dictionary:
	var now := Launcher.current_version()
	# Tout l'historique : lu une seule fois.
	if _known.is_empty():
		_known = Launcher.names_from_history(FileAccess.get_file_as_string(Launcher.LOCAL_HISTORY)).keys()
	var all := _known.filter(func(version: String) -> bool:
		return Launcher.valid_version(version) and Launcher.older(version, now) and (side == "source" or not (version in NOT_PUBLISHED or Launcher.older(version, TARGETS_SINCE))))
	all.append(now)
	for version: String in its:
		if Known.later(version) and not version in all:
			all.append(version)
	all.sort_custom(func(a: String, b: String) -> bool: return Launcher.older(b, a))
	var result := {}
	for version: String in all:
		result.get_or_add(Launcher.group_of(version), []).append(version)
	return result

func _ask_versions(place: Dictionary, again: Callable) -> void:
	_clear("« %s » : quelles versions du jeu ?" % place.where)
	var said := _line(sentence(place))
	var tabs := _flow()
	var choices := series(_side, [place.source, place.before])
	var chosen: String = place[_side]
	if not choices.has(_series):
		_series = Launcher.group_of(chosen) if choices.has(Launcher.group_of(chosen)) else choices.keys()[0]
	var redraw := func() -> void:
		_ask_versions(place, again)
		# Le clavier reste sur ce qui vient d'être choisi.
		for button: Button in rows.find_children("*", "Button", true, false):
			if button.button_pressed and button.has_meta("series"):
				button.grab_focus()
	var sides := ButtonGroup.new()
	for side: String in SIDES:
		var tab := _toggle(SIDES[side], side == _side, tabs)
		tab.button_group = sides
		tab.disabled = side == "target" and not place.free
		tab.tooltip_text = place.get("why_not", "") if tab.disabled else ""
		tab.pressed.connect(func() -> void:
			_side = side
			_series = ""
			redraw.call())
	var groups := _flow()
	var group := ButtonGroup.new()
	for name: String in choices:
		var button := _toggle(name, name == _series, groups)
		button.button_group = group
		button.set_meta("series", name)
		button.pressed.connect(func() -> void:
			_series = name
			redraw.call())
	rows.add_child(HSeparator.new())
	var versions := _flow()
	var one := ButtonGroup.new()
	for version: String in choices[_series]:
		var button := _toggle(version, version == chosen, versions)
		button.button_group = one
		button.set_meta("version", version)
		button.pressed.connect(func() -> void: _pick(place, version, versions, said))
	_safe("Retour", again)
	_show()

# Une version qui abîmerait un monde est refusée, et c'est dit : le choix d'avant reste.
func _pick(place: Dictionary, version: String, versions: Node, said: RichTextLabel) -> void:
	var fits: Dictionary = place.fits.call(version) if _side == "target" else {"ok": true, "why": ""}
	if fits.ok:
		place[_side] = version
	message.text = fits.why
	message.visible = not fits.ok
	said.text = sentence(place)
	for button: Button in versions.get_children():
		button.set_pressed_no_signal(button.get_meta("version") == place[_side])
