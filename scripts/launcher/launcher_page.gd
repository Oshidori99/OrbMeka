extends Control
# Le launcher (0.1.3.1, #251, organisation choisie par l'utilisateur) : cinq onglets en haut (Jouer, Versions jouées, Versions
# installées depuis la 0.1.3.6, Versions enregistrées, Ajouter), une ligne par version avec ses boutons en image. Il ne connaît rien du jeu : il dit seulement ce qu'on
# lui demande (signaux), pour pouvoir devenir un programme à part (#237). Versions et téléchargement : scripts/menus/launcher.gd ;
# ce que le joueur garde : launcher_library.gd. 0.1.3.5 (#445) : c'est le launcher de l'instance choisie, avec ses versions du jeu à elle.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Library = preload("res://scripts/launcher/launcher_library.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
const Notes = preload("res://scripts/launcher/launcher_notes.gd")
const Worlds = preload("res://scripts/launcher/launcher_worlds.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Signs = preload("res://scripts/launcher/version_signs.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const TABS := {"play": "Jouer", "played": "Versions jouées", "installed": "Versions installées", "saved": "Versions enregistrées", "add": "Ajouter"}
# Petite fenêtre et grand texte : les cinq ne tiennent plus côte à côte.
const SHORT_TABS := {"played": "Jouées", "installed": "Installées", "saved": "Enregistrées"}
const LAST_PLAYED := 3
const ICON := 30.0
# Les longues listes (350 versions) se remplissent peu à peu : quelques millisecondes par image.
const FILL_BUDGET_USEC := 4000
# Les copies des mondes (0.1.3.2, #440) : lues seulement au moment utile, jamais au démarrage. RETURN_FILE : le même que là-bas.
const COPIES := "res://scripts/world/world_copies.gd"
const RETURN_FILE := "retour.json"
# La sauvegarde de tous les dossiers du jeu (0.1.3.6) : lue seulement si on la demande.
const BACKUP := "res://scripts/launcher/backup.gd"
# Leur zip (0.1.3.8, #482), fait d'office avant une version du jeu risquée, ou par « Tout sauvegarder » (0.1.3.10, #483) : pareil, lu seulement à ce moment-là.
const ZIP := "res://scripts/launcher/zip_backup.gd"
# Les raccourcis de mondes (#451) : pareil, seulement pour une nouvelle instance.
const SHORTCUTS := "res://scripts/launcher/world_shortcuts.gd"
# La même note, tant qu'on joue dans une instance (0.1.3.4) : lancée là, une 0.1.3.2 ou une 0.1.3.3 y lisait son propre numéro de programme, se
# prenait pour une autre version encore ouverte et ne laissait pas jouer.
const PLAYING_FILE := "retour-en-cours.json"
# Pareil avec les mondes du dossier OrbMeka (0.1.3.5) ; un autre nom, parce que la 0.1.3.4 y lit aussi celui d'au-dessus.
const MAIN_PLAYING_FILE := "partie-en-cours.json"
# La barre d'un téléchargement (0.1.3.2, #273) : remise à jour quelques fois par seconde.
const BAR_MS := 200
# Avant cette version, le jeu ne regarde pas de quelle version vient un monde et peut lui faire perdre des choses (0.1.3.3, #442) : le
# launcher propose alors une instance à part. À partir d'elle, le jeu prévient lui-même.
const CAP := "0.1.3.2"
const COPYING := "Copie des mondes…"
const ARRANGING := "Rangement des mondes…"
# Les mêmes, après « Je finis de … » (busy_with).
const TO_COPY := "copier tes mondes"
const TO_ARRANGE := "ranger tes mondes"
const TO_READ := "relire tes mondes"
const TO_SAVE := "tout sauvegarder"
const TRASH := "res://scripts/launcher/trash_bin.gd"

# Jouer à la version ouverte ; ouvrir les Paramètres ou les Mondes du jeu ; revenir à l'écran de départ.
signal play_here
signal settings_wanted
signal worlds_wanted
signal back_wanted
# La croix (0.1.3.3) : retour au bureau, l'écran de départ.
signal desk_wanted
signal options_wanted
# Une autre version a pu changer les mondes, ou l'un d'eux est revenu à une copie : les relire (0.1.3.2, #440).
signal worlds_changed
# Une autre instance est choisie, ou sa version a changé (0.1.3.3, #442). moved : ce programme lit maintenant d'autres données, tout est
# à refaire ; then : ce qui s'ouvre ensuite (« play », « instances », « launcher »).
signal instance_chosen(moved: bool, then: String)
# Un travail sur les mondes d'une instance (0.1.3.4) : combien de faits, sur combien ; all à 0 : on ne sait pas ; -1 : fini.
signal progress(done: int, all: int)
# Dans OrbMeka Bureau seulement (0.1.3.9, #237) : le jeu lancé d'ici a pris sa place dans l'instance, ou il tourne depuis une minute. Le bureau peut se fermer.
signal played(pid: int)

var launcher := Launcher.new()
var library := Library.new()
# Faux : ne pas interroger GitHub (tests).
var online := true
# Relie les sons des menus à un bouton (donné par le jeu, quand il est là).
var attach_sound := Callable():
	set(value):
		attach_sound = value
		if worlds != null:
			worlds.attach_sound = value
var tab := "play"
var tab_buttons := {}
var tools := {}
var back_button: Button
var desk_button: Button
var gear_button: Button
var status: RichTextLabel
var play_box: VBoxContainer
var latest_button: Button
var search: LineEdit
# On choisit une version pour une instance : {"words", "image": celle des boutons, "done": Callable(version)} ; vide : on joue.
var picking := {}
var pick_text: RichTextLabel
var folder_row: HBoxContainer
var folder_field: LineEdit
var scroll: ScrollContainer
var list: VBoxContainer
var notes: ColorRect
var worlds: ColorRect
# Liste des mondes à protéger (start_screen.gd donne celle du jeu ; les essais, la leur).
var worlds_index := "user://worlds.json"
# Lancer une version et savoir si elle tourne encore (les essais ne lancent rien).
var open_address := func(address: String) -> Error: return OS.shell_open(address)
var run_version := func(version: String) -> int: return Instances.launch(version)
var still_running := func(pid: int) -> bool: return OS.is_process_running(pid)
# Le programme écrit dans cette note joue-t-il encore ? (0.1.3.4)
var note_open := func(note: String) -> bool: return copies().still_open(note)
# Téléchargement en cours ou raté : {"version", "play": jouer ensuite, "error": "" tant qu'il n'a pas raté}.
var job := {}
var job_box: VBoxContainer
var job_text: RichTextLabel
var job_bar: ProgressBar
var job_retry: Button
var job_stop: Button
# Lignes affichées : {version: {"row", "chevron", "info", "save", "play", "details" (créé au premier clic)}}.
var rows := {}
# Les versions du jeu déjà sur ce PC, ici ou ailleurs : {version: true}.
var on_pc := {}
# La case « Autoriser les anciennes versions du jeu » (0.1.3.5), dans une instance seulement.
var old_box: CheckButton
var title_text: RichTextLabel
# Séries dépliées dans « Ajouter », dossiers repliés dans « Versions enregistrées », versions dépliées partout.
var open_series := {}
var closed_folders := {}
var open_versions := {}
var renaming := ""
var thread: Thread
var child := -1
var window_mode := Window.MODE_WINDOWED
# Partie finie : le bureau s'occupe lui-même de sa fenêtre (réglage « Revenir à OrbMeka Bureau… »). Vide : elle revient devant.
var comes_back := Callable()
var refreshed := false
var _left: Array = []
var _sizes := {}
var _message := ""
var _copies: GDScript
var _cleaned := false
# La plus récente version du jeu jouée ici, et celles dont le panneau d'attention a déjà posé sa question.
var _newest := ""
var _told := {}
var _backing_up := false
# « Décider plus tard » : plus demandé jusqu'à la prochaine ouverture du launcher.
var _later := false
# Ce que le joueur voulait ouvrir (Jouer, Mondes) avant que les mondes soient relus.
var _then := Callable()
# Vitesse lissée, en octets par seconde, et la dernière mesure.
var _speed := 0.0
var _measured := 0
var _measured_at := 0

func _ready() -> void:
	name = "LauncherPage"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22 if side in ["left", "right"] else 14)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	# En haut, comme la page Instances : retour, son nom, l'engrenage du launcher, puis à droite le dossier, les Mondes et les Paramètres du
	# jeu ; dessous, les quatre onglets (0.1.3.3 ; avant : tout sur une ligne).
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	column.add_child(top)
	back_button = _button("←", top, func() -> void: back_wanted.emit(), "Retour")
	back_button.custom_minimum_size = Vector2(46, 42)
	title_text = _text("Launcher", top)
	title_text.theme_type_variation = "OrbSection"
	gear_button = LauncherTheme.gear("Paramètres du launcher", func() -> void: options_wanted.emit())
	top.add_child(gear_button)
	LauncherTheme.beside_title(title_text, gear_button)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	column.add_child(tabs)
	for id: String in TABS:
		var button := _button(TABS[id], tabs, show_tab.bind(id))
		button.theme_type_variation = "LauncherTab"
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 42
		tab_buttons[id] = button
	resized.connect(_fit_tabs)
	tools.folder = _image_button("launcher_ouvrir_dossier", "Ouvrir le dossier du jeu (mondes, réglages, versions)", top, open_game_folder, 38.0)
	tools.folder.visible = not OS.has_feature("web")
	tools.worlds = _image_button("reglage_mondes", "Mondes", top, func() -> void: worlds_wanted.emit(), 38.0)
	tools.settings = _image_button("reglage_generaux", "Paramètres du jeu", top, func() -> void: settings_wanted.emit(), 38.0)
	desk_button = LauncherTheme.cross(LauncherTheme.TO_DESK, func() -> void: desk_wanted.emit())
	top.add_child(desk_button)
	pick_text = _text("", column)
	pick_text.theme_type_variation = "OrbSection"
	pick_text.visible = false
	# « Jouer » : le gros bouton vert (big_version).
	play_box = VBoxContainer.new()
	play_box.add_theme_constant_override("separation", 14)
	column.add_child(play_box)
	latest_button = _button("Jouer", play_box, play_latest)
	latest_button.theme_type_variation = "OrbLaunch"
	latest_button.custom_minimum_size.y = 84
	latest_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var last_title := _text("Dernières versions jouées", play_box)
	last_title.theme_type_variation = "OrbSection"
	# « Ajouter » : la recherche.
	search = LineEdit.new()
	search.placeholder_text = "Chercher un numéro ou un mot"
	search.clear_button_enabled = true
	search.custom_minimum_size.y = 38
	search.text_changed.connect(func(_text: String) -> void: fill(true))
	column.add_child(search)
	# Là où l'on ajoute des versions (demande de l'utilisateur), dans une instance seulement.
	old_box = CheckButton.new()
	old_box.text = "Autoriser les anciennes versions du jeu"
	old_box.tooltip_text = "Plus anciennes que la %s : elles ne savent pas dans quelle instance elles sont" % Launcher.KNOWS_ITS_PLACE
	old_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	old_box.toggled.connect(tick_old)
	column.add_child(old_box)
	# « Versions enregistrées » : un nouveau dossier.
	folder_row = HBoxContainer.new()
	folder_row.add_theme_constant_override("separation", 8)
	column.add_child(folder_row)
	folder_field = LineEdit.new()
	folder_field.max_length = Library.MAX_FOLDER_NAME
	folder_field.placeholder_text = "Nom d'un nouveau dossier"
	folder_field.custom_minimum_size = Vector2(440, 38)
	folder_field.text_submitted.connect(func(_text: String) -> void: add_folder())
	folder_row.add_child(folder_field)
	_image_button("pinceau_dossier_plus", "Créer le dossier", folder_row, add_folder)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	column.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	_build_job(column)
	status = _text("", column)
	status.theme_type_variation = "OrbNote"
	notes = Notes.new()
	add_child(notes)
	notes.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	worlds = Worlds.new()
	worlds.attach_sound = attach_sound
	worlds.dismissed.connect(func() -> void: _later = true)
	progress.connect(func(done: int, all: int) -> void: worlds.work_step(_message, done, all))
	add_child(worlds)
	worlds.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	show_tab("play")

func _fit_tabs() -> void:
	if tab_buttons.is_empty():
		return
	for id: String in SHORT_TABS:
		tab_buttons[id].text = TABS[id]
	if tab_buttons.play.get_parent().get_combined_minimum_size().x > size.x - 44.0:
		for id: String in SHORT_TABS:
			tab_buttons[id].text = SHORT_TABS[id]

func use_theme(made: Theme, mode: String) -> void:
	theme = made
	_fit_tabs()
	# Ses deux lignes ont toujours leur place : la liste ne bouge pas quand un message les remplace.
	status.custom_minimum_size.y = 2.0 * ceilf(status.get_theme_font("normal_font").get_height(status.get_theme_font_size("normal_font_size")))
	var color: Color = LauncherTheme.palette(mode).section
	if color != notes.section_color:
		notes.section_color = color
		# Sous une version dépliée, les mots-clés sont déjà écrits dans l'autre couleur.
		for version: String in open_versions:
			_show_details(version, true)

# --- Petits outils ---

func _button(text: String, parent: Node, action: Callable, tip := "") -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tip
	button.accessibility_name = tip if not tip.is_empty() else text
	button.pressed.connect(action)
	parent.add_child(button)
	if attach_sound.is_valid():
		attach_sound.call(button)
	return button

# Un bouton en image, son nom au survol.
func _image_button(image: String, tip: String, parent: Node, action: Callable, size := ICON) -> Button:
	var button := _button("", parent, action, tip)
	button.theme_type_variation = "LauncherIcon"
	button.icon = MenuImages.texture(image)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	button.expand_icon = true
	button.custom_minimum_size = Vector2(size + 10.0, size + 10.0)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return button

func _text(words: String, parent: Node) -> RichTextLabel:
	var label: RichTextLabel = Notes._label()
	label.text = words
	parent.add_child(label)
	return label

static func size_text(bytes: int) -> String:
	if bytes < 1048576:
		return "%d Ko" % ceili(bytes / 1024.0)
	return "%d Mo" % roundi(bytes / 1048576.0) if bytes < 1073741824 else ("%.1f Go" % (bytes / 1073741824.0)).replace(".", ",")

func _size_of(version: String) -> int:
	if not _sizes.has(version):
		_sizes[version] = 0 if Launcher.executable(version).is_empty() else Launcher.installed_size(version)
	return _sizes[version]

# Des mondes ou une instance changent de place (0.1.3.3) : le jeu ne s'ouvre pas pendant ce temps.
var moving := false

func busy() -> bool:
	return thread != null or child != -1 or closing

# --- OrbMeka Bureau se ferme pendant un travail (0.1.3.9, #237, demande de l'utilisateur) : ce qui est commencé se finit, fenêtre réduite, puis il s'arrête ---

# Vrai : rien de nouveau ne commence, et le jeu ne se lance plus.
var closing := false:
	set(value):
		closing = value
		if closing:
			_next = Callable()
			_then = Callable()
			_opening = Callable()
# La dernière chose importante qui a raté, en une phrase. "" : tout s'est bien passé, ou une autre a commencé depuis.
var wrong := ""
var _doing := ""

# Ce qui touche aux mondes en ce moment, pour « Je finis de … ». "" : rien. Un téléchargement, une lecture ou une partie en cours ne comptent pas.
func busy_with() -> String:
	return _doing if thread != null else ""

# --- On joue ailleurs (0.1.3.9, #237) : le jeu tient l'instance où il est, le bureau n'est dans aucune. Demandé juste avant d'y changer quelque chose ---

# Pourquoi attendre ; "" : on n'y joue pas.
func _why_wait(path: String) -> String:
	return Instances._who(path, Instances.OPEN_ELSEWHERE) if Desk.on() and open_elsewhere(path) else ""

# Avant de tout sauvegarder, dans un fil : un monde que le jeu enregistre au même instant serait copié à moitié. Par les vrais dossiers : aucun lien n'est fait.
func _why_wait_all() -> String:
	for path: String in [""] + Instances._all() if Desk.on() else []:
		var folder := (Instances.common if path.is_empty() else path).path_join("launcher")
		if Folders.Files.held(folder, Folders.OPEN_FILE) or _still_playing(folder):
			return Instances._who(path, Instances.OPEN_ELSEWHERE)
	return ""

# --- La note du retour (world_copies.gd : before_launch), sous l'un de ses noms ---

static func notes_in(folder: String) -> Array:
	return [MAIN_PLAYING_FILE, PLAYING_FILE, RETURN_FILE].map(func(file: String) -> String: return folder.path_join(file)).filter(func(path: String) -> bool: return FileAccess.file_exists(path))

# Écrite par le launcher qui a ouvert ce programme-ci : il la lira lui-même, une fois ce programme fermé. Aucun n'ouvre le bureau : le même numéro, c'est Windows
# qui lui a redonné celui du jeu fermé.
static func _about_me(note: String) -> bool:
	return not Desk.on() and int(Folders.read(note).get("programme", 0)) == OS.get_process_id()

# Celles que ce launcher doit lire.
static func _to_read(folder: String) -> Array:
	return notes_in(folder).filter(func(note: String) -> bool: return not _about_me(note))

static func _playing_path(main := Instances.chosen.is_empty()) -> String:
	return Launcher.notes_folder().path_join(MAIN_PLAYING_FILE if main else PLAYING_FILE)

func _still_playing(folder: String) -> bool:
	return _to_read(folder).any(note_open)

# La partie commence : la note change de nom. Rien à noter (version plus récente) : au moins le programme, pour qu'aucun launcher ne touche aux mondes
# pendant qu'il joue. Celle du launcher qui a ouvert ce programme-ci y est déjà : les deux n'en font qu'une.
func _note_playing(pid: int, version: String) -> void:
	_copies.note_process(pid)
	# Dans le dossier OrbMeka, une version d'avant la note du retour (0.1.3.2) ne la lit pas : elle garde son nom habituel, que tous les launchers trouvent.
	if Instances.chosen.is_empty() and Launcher.older(version, CAP):
		return
	var playing := _playing_path()
	var note := Folders.read(playing)
	if note.is_empty() and _copies.waiting():
		_rename(_copies.return_path(), playing)
		return
	note = joined(note, Folders.read(_copies.return_path()))
	note.programme = pid
	if _copies.Store.write_json(playing, _copies._whole(note), true) and _copies.waiting():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_copies.return_path()))

# Ce programme-là est fermé : la note reprend son nom, avant d'être lue.
static func _bring_note_back(main := Instances.chosen.is_empty()) -> void:
	var playing := _playing_path(main)
	if not FileAccess.file_exists(playing) or _about_me(playing):
		return
	var copies: GDScript = load(COPIES)
	var wanted: String = copies.return_path()
	var note := Folders.read(playing)
	if not FileAccess.file_exists(wanted):
		_rename(playing, wanted)
	elif note.is_empty():
		# Illisible, elle ne remplace jamais une note qui se lit ; tenue par un autre programme, elle attend.
		if Folders.Files.broken(playing):
			_rename(playing, playing + ".illisible")
	elif copies.Store.write_json(wanted, copies._whole(joined(note, Folders.read(wanted))), true):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(playing))

static func _rename(from: String, to: String) -> bool:
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(from), ProjectSettings.globalize_path(to)) == OK

# Deux parties jamais relues : une seule note. La première d'abord (les réglages d'avant les deux, la plus ancienne copie à reprendre), puis ce que
# seule la suivante sait ; la version la plus ancienne des deux est celle qui a pu oublier le plus de choses.
static func joined(first: Dictionary, second: Dictionary) -> Dictionary:
	var note := first.duplicate(true)
	for key: String in second:
		if not note.has(key):
			note[key] = second[key]
		elif note[key] is Dictionary and second[key] is Dictionary:
			note[key].merge(second[key])
		elif note[key] is Array and second[key] is Array:
			var known: Array = note[key].map(func(each: Variant) -> Variant: return each.get("id") if each is Dictionary else each)
			note[key].append_array(second[key].filter(func(each: Variant) -> bool: return not (each.get("id") if each is Dictionary else each) in known))
	if second.has("programme"):
		note.programme = second.programme
	if Launcher.valid_version(str(second.get("version", ""))) and (not Launcher.valid_version(str(note.get("version", ""))) or Launcher.older(second.version, note.version)):
		note.version = second.version
	return note

# Une partie est finie, dans l'instance choisie : ses mondes à leur place, puis la note relue. Dans un fil. Sans rien de l'écran : le gardien (desk_guard.gd) fait
# le même travail, bureau fermé. index : la liste des mondes ; playing(note) : le programme noté joue-t-il encore ; say(mots) : l'étape.
# {"open": vrai : on y joue encore, ou un autre programme y travaille ; "wrong": pourquoi les mondes ne sont pas rangés}. Dans les deux cas, la note attend.
static func read_return(index: String, playing: Callable, say := Callable()) -> Dictionary:
	var chosen := Instances.chosen
	var folder := Launcher.notes_folder()
	# Ce programme-là a pu en lancer un autre avant de se fermer : tant qu'il joue, rien n'est relu.
	# « Mon jeu » choisie, mais ouverte dans une autre fenêtre (Instances._enter) : elle les relira elle-même.
	if (chosen != Instances.here and Instances.held(chosen)) or _to_read(folder).any(playing):
		return {"open": true, "wrong": ""}
	# Un seul à la fois (0.1.3.9) : la place est tenue comme pour lancer le jeu, sinon le bureau, son gardien ou un jeu qui s'ouvre liraient la même note ensemble.
	if not Instances.reserve():
		return _not_free()
	var result := {"open": _to_read(folder).any(playing), "wrong": ""}
	if not result.open:
		# Sa version changée ailleurs entre-temps (0.1.3.4, #441) : ses mondes d'abord à leur place, sinon ceux qui n'y sont pas perdraient ce qui est noté.
		if Instances.on() and not Instances.worlds_settled(chosen, Instances.version_of(chosen)):
			if say.is_valid():
				say.call(ARRANGING)
			if not Instances.arrange_worlds(chosen, Instances.version_of(chosen)):
				result.wrong = Instances.last_error
		if result.wrong.is_empty():
			_bring_note_back()
			load(COPIES).after_return(index)
	Instances.let_go()
	return result

# La place vient d'être refusée (Instances.reserve) : un autre programme y est, ou l'instance n'est plus là, et pourquoi.
static func _not_free() -> Dictionary:
	var why := Instances.last_error
	var there := not Instances.gone(Instances.chosen) and not Instances.data_of(Instances.chosen, true).is_empty()
	return {"open": there, "wrong": "" if there else why}

# Une instance où joue encore une version lancée par un autre launcher, ou ouverte dans une autre fenêtre.
func open_elsewhere(path: String) -> bool:
	return Instances.held(path) or _still_playing(Instances.data_of(path, true).path_join("launcher"))

# Les mondes servent-ils à une autre version, ou attendent-ils d'être relus après elle ? Le jeu ne les ouvre pas avant : deux
# versions écriraient les mêmes fichiers. (Des choix remis à plus tard n'empêchent pas de jouer.)
func worlds_taken() -> bool:
	return child != -1 or _to_read(Launcher.notes_folder()).any(func(note: String) -> bool: return note.get_file() != RETURN_FILE or Folders.read(note).has("lignes"))

# Au calme, page cachée : les mondes relus avant que le jeu ne lise leur liste ; les choix seront demandés à l'ouverture.
func read_worlds_quietly() -> void:
	if busy() or not_arranged or Time.get_ticks_msec() < _look_again:
		return
	_later = true
	# Le bureau, à côté d'une partie : son signe suffit à le savoir, sans rien faire bouger à l'écran.
	if Desk.on() and Instances.held(Instances.chosen):
		return
	_read_return(true)

# Une version du jeu d'avant la 0.1.3.4 ne pose pas de signe : il faut demander à Windows si elle joue encore, de temps en temps seulement.
const LOOK_AGAIN_MS := 10000
var _look_again := 0

# La page s'ouvre pour les relire ; ensuite, sans question à poser, ce qui était demandé continue.
func read_worlds_then(then: Callable) -> void:
	_then = then
	_opening = Callable()
	_next = Callable()

# --- Les mondes de l'instance ouverte ici, pas encore rangés pour ce programme (0.1.3.4, #441) : sa version changée par le launcher de la 0.1.3.3,
# ou un rangement coupé en route. Avant que le jeu ne se prépare : lui le ferait sans rien montrer, l'écran figé ---

# Ce que le joueur veut ouvrir une fois les mondes rangés.
var _opening := Callable()
# Un rangement a raté : réessayé seulement si le joueur le demande.
var not_arranged := false

# then : ce qui s'ouvre ensuite ; sans lui, au calme.
func arrange_here(then := Callable()) -> void:
	if then.is_valid():
		_opening = then
	if busy():
		return
	copies()
	_wait(ARRANGING, func() -> bool: return Instances.arrange_worlds(Instances.here, Launcher.current_version()), func(ok: bool) -> void:
		var next := _opening
		_opening = Callable()
		var why := Instances.last_error
		not_arranged = not ok
		if not ok:
			wrong = NOT_ARRANGED % why
		_show_all_ready()
		_refresh_status()
		if not next.is_valid():
			return
		if ok:
			next.call()
		else:
			worlds.ask("Des mondes ne sont pas encore rangés", why + "\nRien n'est perdu.", [["Réessayer", arrange_here.bind(next)], ["Ouvrir le jeu quand même", next]])
	, TO_ARRANGE)

const NOT_ARRANGED := "Des mondes ne sont pas encore rangés : %s Rien n'est perdu."

# --- Ouvrir, choisir un onglet ---

# again : on revient des Mondes ou des Paramètres du jeu (une question remise à plus tard n'est pas reposée).
# play : cette version est lancée dès que possible (0.1.3.3 : « Jouer » de l'écran de départ, instance d'une autre version).
func open(again := false, play := "") -> void:
	if not _cleaned and Launcher.supported():
		_cleaned = true
		Launcher.clean_drafts()
	if not again:
		_later = false
	on_pc = Instances.versions_on_pc()
	if play.is_empty():
		bring_quietly()
	elif busy():
		# « Jouer », pendant qu'autre chose se finit au calme.
		_next = play_version.bind(play)
	if not busy():
		if not _to_read(Launcher.notes_folder()).is_empty():
			if not play.is_empty():
				_then = play_version.bind(play)
			_read_return()
		elif play.is_empty() or (Launcher.executable(play).is_empty() and online and not refreshed):
			# À télécharger : la liste d'abord, avec les empreintes qui vérifient le fichier.
			_read_versions(play)
	_show_pick()
	fill()
	if not play.is_empty() and not busy():
		play_version(play)

# Une autre instance est choisie, sans que cet écran soit refait (0.1.3.5, #445) : ses versions du jeu, sa bibliothèque.
func change_place() -> void:
	library.reload()
	picking = {}
	open_versions = {}
	_later = false
	# Chaque instance a son dossier de versions, avec ses téléchargements abandonnés.
	_cleaned = false

# La version du jeu de cette instance, déjà ailleurs sur ce PC : mise dans son dossier sans rien demander ; elle y est alors aussi pour un double-clic.
var _brought := ""

func bring_quietly() -> void:
	var chosen := Instances.chosen
	if chosen.is_empty() or busy() or _brought == chosen:
		return
	_brought = chosen
	var version := Instances.version_of(chosen)
	if not Launcher.executable(version).is_empty() or Instances.sources(version).is_empty():
		return
	_work(func() -> bool: return launcher.bring(version, Launcher.place()), func(_ok: bool) -> void:
		if is_visible_in_tree():
			fill()
			_read_versions())

# Lit les versions sur GitHub, une fois par ouverture du jeu ; en attendant (ou sans Internet) : l'historique du jeu ouvert.
func _read_versions(play := "") -> void:
	if refreshed or not online or not Launcher.supported() or busy():
		return
	refreshed = true
	_message = "Recherche des versions…"
	_work(func() -> bool: return launcher.refresh(), func(_ok: bool) -> void:
		_message = ""
		fill()
		if not play.is_empty() and is_visible_in_tree():
			play_version(play))

# Choisir une version pour une instance : la même page, mais ses boutons choisissent au lieu de jouer (0.1.3.3, #442).
func pick(words: String, image: String, done: Callable) -> void:
	picking = {"words": words, "image": image, "done": done}
	show_tab("add")

func _show_pick() -> void:
	pick_text.visible = not picking.is_empty()
	pick_text.text = str(picking.get("words", ""))
	gear_button.visible = picking.is_empty()
	# Sans l'engrenage, c'est le titre qui pousse le reste au bout de la ligne.
	title_text.size_flags_horizontal = Control.SIZE_FILL if gear_button.visible else Control.SIZE_EXPAND_FILL
	if Instances.on() and picking.is_empty():
		title_text.text = "Launcher des anciennes versions du jeu" if Instances.chosen.is_empty() else "Launcher de « %s »" % Instances.name_of(Instances.chosen)
	else:
		title_text.text = "Launcher"
	_show_old_box()
	# Les mondes et les réglages d'une instance d'une autre version ne s'ouvrent pas avec ce programme.
	for id in ["worlds", "settings"]:
		tools[id].visible = picking.is_empty() and Instances.opens_here()

# Retour pendant un choix commencé ici (pick, « here ») : on reste dans ce launcher. Faux : rien de tel.
func stop_pick() -> bool:
	if not picking.has("here"):
		return false
	picking = {}
	_show_pick()
	fill()
	return true

# --- Les anciennes versions du jeu dans une instance (0.1.3.5, #445, choix de l'utilisateur) : seulement si la case est cochée ---

func _show_old_box() -> void:
	var inside := not Instances.chosen.is_empty() and picking.is_empty()
	old_box.visible = inside and tab == "add"
	if inside:
		old_box.set_pressed_no_signal(Instances.allows_old(Instances.chosen))

func tick_old(on: bool) -> void:
	var playing := _why_wait(Instances.chosen)
	if not playing.is_empty():
		_say(playing)
		_show_old_box()
		return
	if not on:
		if not Instances.allow_old(Instances.chosen, false):
			_say(Instances.last_error)
		_show_old_box()
		return
	# Pas encore cochée : c'est la réponse qui la coche.
	_show_old_box()
	worlds.ask_old_versions(Launcher.KNOWS_ITS_PLACE, _pick_apart, _allow_old)

func _allow_old(then := Callable()) -> void:
	var done := Instances.allow_old(Instances.chosen, true)
	_show_old_box()
	if not done:
		_say(Instances.last_error)
	elif then.is_valid():
		then.call()

# Une instance à part, sans savoir encore pour quelle version du jeu : la choisir ici d'abord.
func _pick_apart() -> void:
	pick("Quelle version du jeu pour l'instance à part ?", "launcher_instance", func(version: String) -> void:
		_show_pick()
		fill()
		ask_new_instance(version, "launcher", worlds, "", Instances.chosen))
	picking.here = true
	_show_pick()

# Vrai : ancienne, et pas autorisée dans cette instance ; la question est posée, puis then si on reste ici.
func _ask_old(version: String, then: Callable) -> bool:
	if Instances.chosen.is_empty() or Launcher.knows_its_place(version) or Instances.allows_old(Instances.chosen):
		return false
	worlds.ask_old_versions(Launcher.KNOWS_ITS_PLACE, ask_new_instance.bind(version, "play", worlds, "", Instances.chosen), _allow_old.bind(then))
	return true

func show_tab(id: String) -> void:
	tab = id
	renaming = ""
	for other: String in tab_buttons:
		tab_buttons[other].set_pressed_no_signal(other == id)
	play_box.visible = id == "play"
	search.visible = id == "add"
	_show_old_box()
	folder_row.visible = id == "saved"
	scroll.scroll_vertical = 0
	fill()

func focus_first() -> void:
	if worlds.visible:
		worlds.focus_first()
	elif tab == "play" and not latest_button.disabled:
		latest_button.grab_focus()
	else:
		tab_buttons[tab].grab_focus()

# Toutes les versions connues, de la plus récente à la plus ancienne.
func all_versions() -> Array:
	if not launcher.versions.is_empty():
		return launcher.versions.map(func(item: Dictionary) -> String: return item.version)
	launcher.entry_of("")
	return launcher.entries.keys()

func latest_version() -> String:
	return Launcher.current_version() if launcher.versions.is_empty() else launcher.versions[0].version

# Celle du gros bouton : dans une instance, sa dernière jouée, pour ne pas la changer de version d'un seul clic ; avec les mondes du dossier OrbMeka, la
# dernière ancienne version jouée ; sans instances, la plus récente.
func big_version() -> String:
	return latest_version() if not picking.is_empty() or (Instances.chosen.is_empty() and not Instances.only_old()) else Instances.version_of(Instances.chosen)

# Dans le launcher des anciennes versions du jeu, une version trop récente pour y jouer (0.1.3.6, #448).
func not_here(version: String) -> bool:
	return picking.is_empty() and Instances.only_old() and not Launcher.older(version, Instances.MINE_SINCE)

func _title(version: String) -> String:
	return launcher.title_of(version, launcher.published.get(version, ""))

# --- Remplir ---

# same_sizes : une lettre de plus dans la recherche ; les versions du PC ne sont pas mesurées à nouveau.
func fill(same_sizes := false) -> void:
	if list == null:
		return
	_left = []
	rows = {}
	if not same_sizes:
		_sizes = {}
	for node in list.get_children():
		list.remove_child(node)
		node.queue_free()
	_newest = last_played().reduce(func(best: String, each: String) -> String: return each if best.is_empty() or Launcher.older(best, each) else best, "")
	var latest := big_version()
	var title := _title(latest)
	latest_button.text = ("Jouer — " if picking.is_empty() else "Choisir — ") + latest + (" · " + title if not title.is_empty() else "")
	latest_button.disabled = busy()
	match tab:
		"play":
			_add_versions(last_played().slice(0, LAST_PLAYED), "Aucune version jouée pour l'instant.")
		"played":
			_add_versions(last_played(), "Aucune version jouée pour l'instant.")
		"installed":
			_add_versions(installed_versions(), "Aucune version du jeu installée ici : « Ajouter » en télécharge une." if Launcher.supported() else "Installer une version : seulement dans le jeu pour Windows.")
		"saved":
			_fill_saved()
		"add":
			_fill_all()
	_refresh_status()
	fill_more(FILL_BUDGET_USEC)

# La plus récente d'abord. Une instance pas encore jouée ici a déjà la sienne.
func last_played() -> Array:
	var versions := library.last_played()
	if not Instances.chosen.is_empty():
		var mine := Instances.version_of(Instances.chosen)
		if not mine in versions:
			versions.push_front(mine)
	return versions

# Ce programme est cette version du jeu : il l'ouvre lui-même. Le bureau (0.1.3.9) n'en est aucune, même pas celle publiée avec lui : elle se télécharge et se lance.
static func is_mine(version: String) -> bool:
	return not Desk.on() and version == Launcher.current_version()

# De la plus récente à la plus ancienne ; celle qui est ouverte y est toujours, même lancée d'ailleurs (zip, itch.io).
func installed_versions() -> Array:
	var versions := Launcher.installed().filter(func(version: String) -> bool: return not Launcher.executable(version).is_empty())
	if Launcher.supported() and not Desk.on() and not Launcher.current_version() in versions and not not_here(Launcher.current_version()):
		versions.append(Launcher.current_version())
	versions.sort_custom(func(a: String, b: String) -> bool: return Launcher.older(b, a))
	return versions

func _add_versions(versions: Array, nothing: String) -> void:
	if versions.is_empty():
		_left.append(func() -> void: _text(nothing, list))
	for version: String in versions:
		_left.append(_add_row.bind(version, list))

func _fill_saved() -> void:
	if library.saved.is_empty() and library.folders.is_empty():
		_left.append(func() -> void: _text("Le signet d'une version la garde ici, même si elle n'est pas sur le PC.", list))
		return
	for folder: String in library.folders:
		_left.append(_add_folder_heading.bind(folder))
		if not closed_folders.has(folder):
			for version: String in library.versions_in(folder):
				_left.append(_add_row.bind(version, list))
	var loose := library.versions_in("")
	if not loose.is_empty() and not library.folders.is_empty():
		_left.append(func() -> void: _text("Sans dossier", list).theme_type_variation = "OrbSection")
	for version: String in loose:
		_left.append(_add_row.bind(version, list))

# Par série, la plus récente en haut et dépliée ; une recherche montre tout ce qu'elle trouve.
func _fill_all() -> void:
	var words := search.text.strip_edges().to_lower()
	var series := {}
	for version: String in all_versions():
		if words.is_empty() or version.contains(words) or _title(version).to_lower().contains(words):
			series.get_or_add(Launcher.group_of(version), []).append(version)
	if series.is_empty():
		_left.append(func() -> void: _text("Aucune version ne correspond.", list))
		return
	if open_series.is_empty():
		open_series[series.keys()[0]] = true
	var names := Launcher.series_from_history(FileAccess.get_file_as_string(Launcher.LOCAL_HISTORY))
	for group: String in series:
		var open: bool = not words.is_empty() or open_series.get(group, false)
		_left.append(_add_series_heading.bind(group, names.get(group, ""), series[group].size(), open))
		if open:
			for version: String in series[group]:
				_left.append(_add_row.bind(version, list))

# Le reste de la liste (budget en µs ; 0 : tout).
func fill_more(budget := 0) -> void:
	var start := Time.get_ticks_usec()
	while not _left.is_empty() and (budget == 0 or Time.get_ticks_usec() - start < budget):
		_left.pop_front().call()

func _refresh_status() -> void:
	if not launcher.error.is_empty():
		status.text = launcher.error
	elif not _message.is_empty():
		status.text = _message
	elif not Launcher.supported():
		status.text = "Installer une version : seulement dans le jeu pour Windows."
	else:
		var total := 0
		var kept := Launcher.installed()
		for version: String in kept:
			total += _size_of(version)
		# Deux lignes (0.1.3.8, #237, accord de l'utilisateur) : la version du jeu où l'on joue ici, et celle de ce programme, le launcher. Avant, « version ouverte »
		# faisait croire que l'instance était dans la version du launcher.
		status.text = "%s\nLauncher : %s · Versions du jeu %s : %s" % [_game_words(), Desk.APPS.launcher if Desk.on() else Launcher.current_version(), _here_words(), size_text(total)]

func _game_words() -> String:
	if not Instances.on():
		return "Version du jeu : " + Launcher.current_version()
	var version := Instances.version_of(Instances.chosen)
	return "Dernière version du jeu : " + version if Instances.chosen.is_empty() else "Instance : %s · Version du jeu : %s" % [Instances.name_of(Instances.chosen), version]

func _here_words() -> String:
	return "sur ce PC" if Instances.chosen.is_empty() else "dans cette instance"

# --- Une ligne : chevron, numéro et titre, marque « sur ce PC », puis panneau d'attention, « i », signet, télécharger et jouer ---
# Chacun à la même place sur toutes les lignes (demande de l'utilisateur, 26.12) : celui qui manque laisse la sienne vide.

func _add_row(version: String, parent: Node) -> void:
	var panel := PanelContainer.new()
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	column.add_child(row)
	var chevron := _chevron(row, toggle_version.bind(version), "Voir les informations de cette version")
	var title := _title(version)
	var label := _text(version + (" — " + title if not title.is_empty() else ""), row)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var size := _size_of(version)
	if size > 0:
		var mark := TextureRect.new()
		mark.texture = MenuImages.texture("launcher_sur_pc")
		mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mark.custom_minimum_size = Vector2(26, 26)
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mark.tooltip_text = "Sur ce PC" if Instances.chosen.is_empty() else "Dans cette instance"
		row.add_child(mark)
		var size_label := _text(size_text(size), row)
		size_label.theme_type_variation = "OrbNote"
		size_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		size_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		size_label.custom_minimum_size.x = size_label.get_theme_font("normal_font").get_string_size("888 Mo", HORIZONTAL_ALIGNMENT_LEFT, -1, size_label.get_theme_font_size("normal_font_size")).x + 2.0
	var risk := sign_of(version) if picking.is_empty() else {}
	var no_sign := _empty_place(row) if risk.is_empty() and picking.is_empty() else null
	if not risk.is_empty():
		_image_button(Signs.IMAGES + risk.level, SIGN_TITLES[risk.level] % version, row, show_sign.bind(version))
	var info := _image_button("launcher_info", "Nouveautés de cette version", row, open_notes.bind(version))
	info.disabled = launcher.entry_of(version).is_empty()
	info.modulate.a = 0.35 if info.disabled else 1.0
	var save := _image_button("launcher_signet", "", row, toggle_saved.bind(version))
	var download: Button = null
	# Déjà ailleurs sur ce PC (le dossier OrbMeka, une autre instance) : ajoutée ici sans rien télécharger.
	var near := size == 0 and on_pc.has(version)
	if size == 0 and picking.is_empty() and not not_here(version) and Launcher.supported() and (near or is_published(version)):
		download = _image_button("launcher_plus" if near else "launcher_telecharger", ("Ajouter %s : déjà sur ce PC, rien à télécharger" % ("ici" if Instances.chosen.is_empty() else "à cette instance")) if near else "Télécharger sans jouer", row, download_version.bind(version))
	var no_download := _empty_place(row) if download == null and picking.is_empty() and Launcher.supported() else null
	var play := _image_button("launcher_jouer" if picking.is_empty() else picking.image, "", row, play_version.bind(version))
	var here := is_mine(version)
	play.tooltip_text = "Jouer" if here or size > 0 or near else ("Télécharger et jouer" if Launcher.supported() else "Seulement dans le jeu pour Windows")
	if not picking.is_empty():
		play.tooltip_text = "Choisir cette version"
	elif not_here(version):
		play.tooltip_text = "Se joue dans « %s »" % Instances.MINE
	play.accessibility_name = play.tooltip_text
	for place: Control in [no_sign, no_download]:
		if place != null:
			place.custom_minimum_size = info.get_combined_minimum_size()
	rows[version] = {"panel": panel, "column": column, "chevron": chevron, "info": info, "save": save, "download": download, "play": play, "details": null, "remove": null}
	_show_ready(version)
	_show_saved(version)
	if open_versions.has(version):
		_show_details(version, true)

# La place d'un bouton que cette version n'a pas.
func _empty_place(row: Node) -> Control:
	var place := Control.new()
	place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(place)
	return place

func is_published(version: String) -> bool:
	return launcher.published.has(version)

# Pendant un téléchargement ou une partie, rien d'autre ne se lance : ses boutons pâlissent, la liste ne bouge pas.
func _show_ready(version: String) -> void:
	var row: Dictionary = rows[version]
	for button: Variant in [row.play, row.download, row.remove]:
		if is_instance_valid(button):
			button.disabled = busy() or (button == row.play and version != Launcher.current_version() and not Launcher.supported())
			button.modulate.a = 0.35 if button.disabled else 1.0

func _show_all_ready() -> void:
	latest_button.disabled = busy()
	for version: String in rows:
		_show_ready(version)

# Une seule ligne refaite à sa place (elle vient d'arriver sur le PC).
func _renew_row(version: String) -> void:
	_sizes.erase(version)
	if not rows.has(version):
		return
	var old: Control = rows[version].panel
	var place := old.get_index()
	var focus := get_viewport().gui_get_focus_owner()
	var held := focus != null and old.is_ancestor_of(focus)
	list.remove_child(old)
	old.queue_free()
	_add_row(version, list)
	list.move_child(rows[version].panel, place)
	if held:
		rows[version].play.grab_focus()

func _chevron(parent: Node, action: Callable, tip: String, open := false) -> Button:
	return _image_button("launcher_chevron_ouvert" if open else "launcher_chevron", tip, parent, action, 22.0)

func _show_saved(version: String) -> void:
	var button: Button = rows[version].save
	var kept := library.is_saved(version)
	button.icon = MenuImages.texture("launcher_signet_plein" if kept else "launcher_signet")
	button.tooltip_text = "Enregistrée : cliquer pour l'enlever" if kept else "Enregistrer"
	button.accessibility_name = button.tooltip_text

func toggle_saved(version: String) -> void:
	library.toggle_saved(version)
	_say(library.last_error)
	if tab == "saved":
		fill()
	elif rows.has(version):
		_show_saved(version)
		if open_versions.has(version):
			_show_details(version, true)

func toggle_version(version: String) -> void:
	if open_versions.has(version):
		open_versions.erase(version)
	else:
		open_versions[version] = true
	_show_details(version, open_versions.has(version))

# Sous la ligne : si elle est sur le PC, son dossier, et la supprimer du PC ; puis ses nouveautés en court (0.1.3.2, #273), ou le
# titre entier d'une ancienne version.
func _show_details(version: String, open: bool) -> void:
	# Pas encore affichée (longue liste) : elle s'ouvrira en arrivant.
	if not rows.has(version):
		return
	var row: Dictionary = rows[version]
	row.chevron.icon = MenuImages.texture("launcher_chevron_ouvert" if open else "launcher_chevron")
	if is_instance_valid(row.details):
		row.column.remove_child(row.details)
		row.details.queue_free()
		row.details = null
	if not open:
		return
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	row.column.add_child(box)
	row.details = box
	var entry: Dictionary = launcher.entry_of(version)
	if not entry.is_empty() and entry.points.is_empty():
		_text(entry.title, box)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	box.add_child(line)
	var size := _size_of(version)
	var where_kept := "Sur ce PC" if Instances.chosen.is_empty() else "Dans cette instance"
	var place := where_kept + " : " + size_text(size) if size > 0 else "Pas " + where_kept.left(1).to_lower() + where_kept.substr(1)
	if is_mine(version):
		place = "La version de ce launcher" + ("" if size == 0 else " · " + place)
	if not Instances.chosen.is_empty() and version == Instances.version_of(Instances.chosen):
		place = "La version du jeu de cette instance · " + place
	var words := _text(place + ("" if entry.is_empty() or entry.points.is_empty() else " · %d nouveautés" % entry.points.size()), line)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if size > 0:
		row.open_folder = _image_button("launcher_ouvrir_dossier", "Ouvrir le dossier de cette version", line, open_version_folder.bind(version))
		if not is_mine(version) or not runs_from(version):
			row.remove = _image_button("launcher_corbeille", ("Supprimer du PC (%s) ; elle reste dans vos listes" if Instances.chosen.is_empty() else "Enlever de cette instance (%s) ; elle reste dans ses listes") % size_text(size), line, remove_version.bind(version))
			_show_ready(version)
	if library.is_saved(version) and not library.folders.is_empty():
		var choices := HFlowContainer.new()
		box.add_child(choices)
		var where := _text("Rangée dans :", choices)
		where.autowrap_mode = TextServer.AUTOWRAP_OFF
		where.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for folder: String in [""] + library.folders:
			var choice := _button(folder if not folder.is_empty() else "Sans dossier", choices, put_in.bind(version, folder))
			choice.theme_type_variation = "LauncherTab"
			choice.toggle_mode = true
			choice.set_pressed_no_signal(library.saved[version] == folder)
	if not entry.is_empty() and not entry.points.is_empty():
		var points := _text("", box)
		points.push_list(0, RichTextLabel.LIST_DOTS, false)
		for number in range(entry.points.size()):
			if number > 0:
				points.add_text("\n")
			Notes.add_point(points, Notes.short_point(entry.points[number]), notes.section_color)
		points.pop()

# Le programme ouvert est-il celui du dossier de cette version ? Non dans Godot : sa copie téléchargée peut alors être supprimée.
static func runs_from(version: String, program := OS.get_executable_path()) -> bool:
	# Dans une instance : par son lien, ou d'un double-clic dans son vrai dossier.
	return [Launcher.folder(version), Instances.versions_folder(Instances.chosen).path_join(version)].any(func(folder: String) -> bool:
		return program.simplify_path().to_lower().begins_with(ProjectSettings.globalize_path(folder).simplify_path().to_lower() + "/"))

func put_in(version: String, folder: String) -> void:
	library.put_in(version, folder)
	_say(library.last_error)
	if tab == "saved":
		fill()
	else:
		_show_details(version, true)

func open_notes(version: String) -> void:
	notes.open(launcher, version)

# --- Titres : une série (Ajouter), un dossier (Versions enregistrées) ---

func _heading(words: String, count: int, open: bool, action: Callable, image := "") -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	list.add_child(row)
	_chevron(row, action, "Déplier ou replier", open)
	if not image.is_empty():
		var picture := TextureRect.new()
		picture.texture = MenuImages.texture(image)
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.custom_minimum_size = Vector2(ICON, ICON)
		row.add_child(picture)
	var label := _text("%s (%d)" % [words, count], row)
	label.theme_type_variation = "OrbSection"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	label.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			action.call_deferred())
	return row

func _add_series_heading(group: String, words: String, count: int, open: bool) -> void:
	_heading(group + (" — " + words if not words.is_empty() else ""), count, open, toggle_series.bind(group))

func toggle_series(group: String) -> void:
	open_series[group] = not open_series.get(group, false)
	fill()

func _add_folder_heading(folder: String) -> void:
	if renaming == folder:
		var row := HBoxContainer.new()
		list.add_child(row)
		var field := LineEdit.new()
		field.text = folder
		field.max_length = Library.MAX_FOLDER_NAME
		field.custom_minimum_size = Vector2(320, 38)
		field.text_submitted.connect(func(words: String) -> void: rename_folder(folder, words))
		row.add_child(field)
		_button("Renommer", row, func() -> void: rename_folder(folder, field.text))
		field.grab_focus()
		field.select_all()
		return
	var heading := _heading(folder, library.versions_in(folder).size(), not closed_folders.has(folder), toggle_folder.bind(folder), "launcher_dossier")
	_image_button("pinceau_renommer", "Renommer le dossier", heading, func() -> void:
		renaming = folder
		fill())
	_image_button("launcher_corbeille", "Enlever le dossier ; ses versions restent enregistrées", heading, remove_folder.bind(folder))

func toggle_folder(folder: String) -> void:
	if closed_folders.has(folder):
		closed_folders.erase(folder)
	else:
		closed_folders[folder] = true
	fill()

func add_folder() -> void:
	if library.add_folder(folder_field.text):
		folder_field.clear()
	_after_library()

func rename_folder(folder: String, words: String) -> void:
	if words.strip_edges() == folder or library.rename_folder(folder, words):
		renaming = ""
		library.last_error = ""
	_after_library()

func remove_folder(folder: String) -> void:
	library.remove_folder(folder)
	_after_library()

func _after_library() -> void:
	_message = library.last_error
	fill()
	_message = ""

func _say(words: String) -> void:
	if not words.is_empty():
		status.text = words

# --- Jouer, télécharger, supprimer ---

func play_latest() -> void:
	play_version(big_version())

# La version ouverte : le jeu. Une autre : ajoutée ou téléchargée au besoin, puis lancée ; cette fenêtre se réduit et revient ensuite. Dans une instance,
# ses mondes sont les mêmes pour toutes ses versions du jeu : copiés, puis rangés pour celle-ci (change_version).
func play_version(version: String) -> void:
	if _refused(version):
		return
	if not picking.is_empty():
		if not is_mine(version) and not on_pc.has(version) and Launcher.executable(version).is_empty() and not is_published(version):
			_say("La version %s ne se télécharge pas." % version)
			return
		var done: Callable = picking.done
		picking = {}
		done.call(version)
		return
	if not_here(version):
		_ask_mine(version)
		return
	var other := not Instances.chosen.is_empty() and version != Instances.version_of(Instances.chosen)
	if is_mine(version) and not other:
		play_here.emit()
		return
	if busy() or not Launcher.supported() or _ask_old(version, func() -> void:
		_told[version] = true
		play_version(version)):
		return
	if _ask_backup(version, play_version.bind(version)):
		return
	if not is_mine(version) and Launcher.executable(version).is_empty():
		download_version(version, true)
	elif other:
		_change_and_play(version)
	else:
		_start(version)

# --- Télécharger (0.1.3.2, #273) : la barre en bas de la page ---

func _build_job(parent: Node) -> void:
	job_box = VBoxContainer.new()
	job_box.add_theme_constant_override("separation", 6)
	job_box.visible = false
	parent.add_child(job_box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	job_box.add_child(row)
	job_text = _text("", row)
	job_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	job_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	job_retry = _button("Réessayer", row, func() -> void: download_version(job.version, job.play))
	job_stop = _button("Annuler", row, stop_job)
	job_bar = ProgressBar.new()
	job_bar.show_percentage = false
	job_bar.custom_minimum_size.y = 14
	job_box.add_child(job_bar)

# play : jouer dès que c'est prêt ; sinon rien n'est lancé.
func download_version(version: String, play := false) -> void:
	if _refused(version):
		return
	if busy() or not Launcher.supported() or _ask_old(version, download_version.bind(version, play)):
		return
	job = {"version": version, "play": play, "error": ""}
	_speed = 0.0
	_measured = 0
	_measured_at = Time.get_ticks_msec()
	launcher.step = "download"
	launcher.got = 0
	launcher.total = 0
	_work(func() -> bool: return launcher.install(version), _downloaded)
	job_stop.disabled = false
	_show_job()
	_show_all_ready()
	_refresh_status()

func _downloaded(ok: bool) -> void:
	var done := job
	if ok or launcher.cancelled:
		job = {}
	else:
		job.error = launcher.error if not launcher.error.is_empty() else "Téléchargement impossible."
	launcher.error = ""
	_show_job()
	if ok:
		# Écrite sans elle : téléchargée n'est pas jouée.
		library._save()
		on_pc[done.version] = true
		_renew_row(done.version)
	_show_all_ready()
	_refresh_status()
	# Partie ailleurs entre-temps (le jeu, les Mondes) : rien ne se lance tout seul par-dessus.
	if ok and done.play and not launcher.cancelled and is_visible_in_tree():
		play_version(done.version)
	elif ok:
		_say("Version %s prête : le triangle vert la lance." % done.version)
	elif job.is_empty():
		_say("Téléchargement annulé.")

# « Annuler » pendant un téléchargement ; « Fermer » quand il a raté.
func stop_job() -> void:
	if thread != null:
		job_stop.disabled = true
		launcher.cancel()
		return
	job = {}
	_show_job()

func _show_job() -> void:
	job_box.visible = not job.is_empty()
	if job.is_empty():
		return
	var failed: bool = not job.error.is_empty()
	job_retry.visible = failed
	job_bar.visible = not failed
	job_stop.text = "Fermer" if failed else "Annuler"
	job_stop.accessibility_name = job_stop.text
	if failed:
		job_stop.disabled = false
		job_text.text = job.error
		return
	var unpacking: bool = launcher.step == "unpack"
	job_text.text = "Version %s : %s" % [job.version, "Reprise de ce PC…" if launcher.step == "bring" else ("Décompression…" if unpacking else progress_text(launcher.got, launcher.total, _speed))]
	job_bar.indeterminate = launcher.total <= 0
	job_bar.max_value = maxf(1.0, launcher.total)
	job_bar.value = launcher.got

# Vitesse lissée : une mesure compte pour un quart ; un téléchargement qui repart de zéro la recommence.
func _measure(now: int) -> void:
	var got: int = launcher.got
	if got < _measured:
		_speed = 0.0
	elif got > 0 and now > _measured_at:
		var latest := (got - _measured) * 1000.0 / (now - _measured_at)
		_speed = latest if _speed <= 0.0 else lerpf(_speed, latest, 0.25)
	_measured = got
	_measured_at = now

# « 42 % · 36 / 85 Mo · 5,6 Mo/s · encore 9 s » ; ce qu'on ne sait pas encore n'y est pas.
static func progress_text(got: int, total: int, speed: float) -> String:
	if got <= 0:
		return "Téléchargement…"
	var parts: PackedStringArray = []
	if total > 0:
		parts.append("%d %%" % mini(100, int(got * 100.0 / total)))
		parts.append("%d / %d Mo" % [roundi(got / 1048576.0), roundi(total / 1048576.0)])
	else:
		parts.append(size_text(got))
	if speed >= 104857.6:
		parts.append(("%.1f Mo/s" % (speed / 1048576.0)).replace(".", ","))
	elif speed >= 1.0:
		parts.append("%d Ko/s" % ceili(speed / 1024.0))
	if total > got and speed >= 1.0:
		var left := ceili((total - got) / speed)
		parts.append("encore %d s" % left if left < 60 else ("encore %d min" % ceili(left / 60.0) if left < 3600 else "encore plus d'une heure"))
	return " · ".join(parts)

# --- Lancer une autre version ; les mondes sont copiés avant s'il le faut (0.1.3.2, #440) ---

func copies() -> GDScript:
	if _copies == null:
		_copies = load(COPIES)
	return _copies

func _start(version: String) -> void:
	copies()
	# Des mondes pas encore rangés pour elle le sont juste en dessous : le zip d'abord (0.1.3.8, #482).
	if _risky(Instances.chosen, version) and not Instances.worlds_settled(Instances.chosen, version) and _zip_first(Instances.chosen, version, PLAY, _start.bind(version), _fail):
		return
	if Instances.on():
		# Relue à chaque fois : c'est cette liste qui est protégée avant de lancer une autre version.
		var index := Instances.index_of(Instances.chosen)
		if index.is_empty():
			_fail(Instances.last_error)
			return
		worlds_index = index
	var seen := {}
	_wait(COPYING, func() -> bool:
		seen.merge(_look_at_worlds(version))
		return true
	, func(_ok: bool) -> void:
		if seen.read:
			worlds_changed.emit()
		if seen.open:
			_fail("Une autre version du jeu est encore ouverte : la fermer d'abord.")
		elif not seen.wrong.is_empty():
			_fail("Version %s pas lancée, les mondes ne sont pas encore rangés pour elle : %s Rien n'est perdu." % [version, seen.wrong], true)
		elif closing:
			_fail("")
		elif Instances.on() and Instances.chosen.is_empty() and not seen.risk.is_empty() and Launcher.older(version, CAP):
			_ask_danger(version, seen)
		else:
			_ask_copies(version, seen)
	, TO_ARRANGE)

func _ask_copies(version: String, seen: Dictionary) -> void:
	if seen.crowded.is_empty():
		_copy_and_launch(version, seen, false)
		return
	var size := 0
	for each: Dictionary in seen.crowded:
		size += each.size
	# Pendant la question, un monde a pu être joué ailleurs : ceux en danger sont regardés de nouveau.
	worlds.ask_copies(seen.crowded, version, _copies.MANY, size_text(size), func(only_last: bool) -> void: _copy_and_launch(version, seen.merged({"later": true}), only_last))

# --- Le panneau d'attention d'une version, et la sauvegarde de tous les dossiers (0.1.3.6, demande de l'utilisateur) ---

# Vrai : cette version du jeu demande un launcher plus récent que celui-ci (0.1.3.7, #462, demande de l'utilisateur), et c'est dit. Rien n'est téléchargé, copié ni
# écrit.
func _refused(version: String) -> bool:
	var needed := "" if version == Launcher.current_version() else Signs.needs(launcher.entry_of(version).get("points", []), Launcher.older)
	if needed.is_empty() or not Launcher.older(Launcher.current_version(), needed):
		return false
	if Desk.on():
		worlds.ask_big("Ton OrbMeka Bureau est trop ancien pour cette version du jeu", "La version du jeu %s demande un launcher plus récent. Le tien est le %s : le suivant vient avec OrbMeka Bureau.\nRien n'a changé : tes mondes et tes versions du jeu restent là." % [version, Desk.APPS.launcher], [
			["launcher_telecharger", "Mettre à jour OrbMeka Bureau", "Dans ses réglages", func() -> void:
				worlds.close()
				options_wanted.emit()],
			["launcher_plus_tard", "Plus tard", "Rien ne change", worlds.close]])
		return true
	worlds.ask_big("Ton launcher est trop ancien pour cette version du jeu", "La version du jeu %s demande le launcher de la %s, ou un plus récent. Le tien est celui de la %s.\nRien n'a changé : tes mondes et tes versions du jeu restent là." % [version, needed, Launcher.current_version()], [
		["launcher_telecharger", "Mettre à jour le launcher", "Ouvre la page officielle", func() -> void:
			worlds.close()
			if open_address.call(Launcher.DOWNLOADS) != OK:
				_say("La page ne s'ouvre pas ? " + Launcher.DOWNLOADS)],
		["launcher_plus_tard", "Plus tard", "Rien ne change", worlds.close]])
	return true

const SIGN_TITLES := {
	"jaune": "La version du jeu %s ajoute de nouveaux dossiers",
	"orange": "La version du jeu %s range tes fichiers autrement",
	"rouge": "La version du jeu %s est risquée pour tes mondes",
}
const TOO_OLD := "Elle est trop ancienne : elle ne connaît pas tout ce que contiennent les mondes d'ici, et peut leur faire perdre des choses. Le plus sûr : une instance à part."
const SAVE_ALL := "Tout sauvegarder"

# {"level": « jaune », « orange » ou « rouge », "words"} ; vide : aucun panneau.
func sign_of(version: String) -> Dictionary:
	var unsafe := Launcher.older(version, CAP) if Instances.chosen.is_empty() else not Launcher.knows_its_place(version)
	if unsafe and not _newest.is_empty() and Launcher.older(version, _newest):
		return {"level": "rouge", "words": TOO_OLD}
	return Signs.of(version, launcher.entry_of(version).get("points", []))

func can_back_up() -> bool:
	return Instances.on() and Launcher.supported()

# Un clic sur le panneau : ce que ça veut dire, et tout sauvegarder.
func show_sign(version: String) -> void:
	var risk := sign_of(version)
	if risk.is_empty() or busy():
		return
	var title: String = SIGN_TITLES[risk.level] % version
	if not can_back_up():
		worlds.ask(title, risk.words, [], "Fermer", Signs.IMAGES + risk.level)
		return
	_measure_all(func(size: String, made: Array) -> void:
		var answers := [["%s (%s au plus)" % [SAVE_ALL, size], back_up]]
		if not made.is_empty():
			answers.append(["Voir les sauvegardes (%d)" % made.size(), func() -> void: Folders.Files.show(made[0].path.get_base_dir())])
		worlds.ask(title, risk.words + "\n« %s » met tes mondes, tes instances et tes réglages dans un zip. Les versions du jeu, elles, se retéléchargent." % SAVE_ALL, answers, "Fermer", Signs.IMAGES + risk.level))

# Vrai : c'est la première fois ici, et ce que dit le panneau est montré ; then si on joue. Une fois par version du jeu, tant que le launcher est ouvert. 0.1.3.8
# (#482) : plus rien à choisir pour la sauvegarde, elle se fait d'office juste avant de jouer (_zip_first).
func _ask_backup(version: String, then: Callable) -> bool:
	var risk := sign_of(version)
	if risk.is_empty() or _told.has(version) or not can_back_up() or version in last_played():
		return false
	# Trop ancienne : une autre question vient, qui le dit aussi (_ask_danger, _change_and_play).
	if risk.level == "rouge" and (Instances.chosen.is_empty() or not back_words(Instances.chosen, version).is_empty()):
		return false
	worlds.ask_big("⚠ " + SIGN_TITLES[risk.level] % version, risk.words, [
		["launcher_jouer", PLAY, "OrbMeka sauvegarde tout avant", func() -> void:
			worlds.close()
			_told[version] = true
			then.call()],
		["launcher_plus_tard", "Plus tard", "Rien ne change", worlds.close]])
	return true

# La place que prendra la sauvegarde, avant d'être mise dans un zip, et celles déjà faites : lues dans un fil.
func _measure_all(then: Callable) -> void:
	var seen := {}
	_wait("Un instant…", func() -> bool:
		seen.size = load(BACKUP).size()
		seen.made = load(ZIP).asked_for()
		return true
	, func(_ok: bool) -> void:
		_show_all_ready()
		_refresh_status()
		then.call(size_text(seen.size), seen.made))

# « Tout sauvegarder » : le même zip que d'office (_zip), mais toujours un nouveau, qui ne s'efface jamais tout seul, et rien ne se lance ensuite. Demandé aussi par la page
# « Stockage » (back_up_wanted) : cette page-ci doit être à l'écran, c'est elle qui pose les questions.
func back_up() -> void:
	if busy():
		return
	var plan := {"own": true, "stay": func(why: String) -> void: _say(why + " Rien n'a changé." if not why.is_empty() else "")}
	# Regardé avant de demander où la ranger.
	var why := _why_wait_all()
	if why.is_empty():
		_zip(plan)
	else:
		_zip_failed(plan, why)

const NOT_SAVED := "Rien n'a été sauvegardé"

# Fini : où elle est, et ce qui n'y est pas.
func _backed_up(path: String, left: Array) -> void:
	worlds.ask("Tout est sauvegardé", "%s\nElle reste là tant que tu ne la supprimes pas." % _saved_words(path) + ("" if left.is_empty() else
		"\nPas dedans, car rangé ailleurs sur ce PC (un lien de Windows) : %s." % ", ".join(left)), [["Voir la sauvegarde", func() -> void: Folders.Files.show(path.get_base_dir())]], "Fermer", "launcher_tout_sauvegarder")

func _saved_words(path: String) -> String:
	return "« %s » (%s)\nDans : %s" % [path.get_file(), size_text(FileAccess.get_size(path)), _shown_address(path.get_base_dir())]

# --- Un zip de tous les dossiers d'OrbMeka, d'office, avant une version du jeu risquée (0.1.3.8, #482, demande de l'utilisateur) ---
# Tout passe par _zip_first, aux deux seuls endroits où quelque chose va changer : juste avant la copie des mondes et le lancement (_copy_and_launch), et avant de
# mettre une instance dans une autre version du jeu (change_version). « plan » : ce qui était demandé, à reprendre ensuite ; « own » : seulement sauvegarder (back_up).

const PLAY := "Jouer"
# Ce qui vient d'être sauvegardé, ou ce que le joueur a choisi de faire sans : {"path", "version"}. Pas deux zips pour un seul clic : changer l'instance de version du
# jeu, puis y jouer. Oublié dès qu'on joue ; static, car l'écran se refait en route quand on change d'instance.
static var zipped := {}
# Le choix de dossier de Windows (les essais donnent leur réponse).
var ask_folder := _ask_windows
# « Déjà sauvegardé le … », dit en bas avec la suite.
var _already := ""
# Une question de plus : la réponse à une ancienne (un choix de dossier resté ouvert) ne compte plus.
var _zip_turn := 0

# Un essai qui n'a pas donné de dossier n'en fait jamais : rien ne s'écrit chez le joueur.
func can_zip() -> bool:
	return can_back_up() and not (Folders.Files.trying() and load(ZIP).place().is_empty() and load(ZIP).proposed().is_empty())

# Elle a un panneau d'attention, ou elle est plus ancienne que la dernière jouée à cet endroit. Relancer celle-là ne l'est jamais.
func _risky(path: String, version: String) -> bool:
	if not can_zip():
		return false
	var played := Launcher.played() if path == Instances.chosen else Launcher.played(Instances.data_of(path).path_join("launcher/versions-jouees.json"))
	var last: String = "" if played.is_empty() else played[-1]
	return version != last and (not sign_of(version).is_empty() or Launcher.older(version, last if not last.is_empty() else Instances.version_of(path))) and not (last.is_empty() and _nothing_yet())

# Un nouveau joueur, dans le bureau (0.1.3.9) : aucun monde nulle part, rien dans la Poubelle. Sa toute première partie s'ouvre sans rien demander, comme quand le jeu
# s'ouvrait lui-même.
func _nothing_yet() -> bool:
	return Desk.on() and ([""] + Instances._all()).all(func(path: String) -> bool:
		var found := Instances.worlds_in(path)
		return found.count == 0 and not found.unsure) and load(TRASH).summary() == "Vide"

# Vrai : le zip se fait, ou une question est posée ; then ensuite, si le joueur continue ; stay(pourquoi) s'il s'arrête là. Faux : c'est déjà fait, continuer.
# go_on : le mot du gros bouton.
func _zip_first(path: String, version: String, go_on: String, then: Callable, stay: Callable) -> bool:
	if zipped == {"path": path, "version": version}:
		return false
	_already = ""
	# Encore ouverte dans une autre fenêtre : la suite la refuse, et le dit. Inutile de faire attendre pour ça.
	if not can_zip() or open_elsewhere(path):
		return false
	_zip({"path": path, "version": version, "chosen": Instances.chosen, "go_on": go_on, "then": then, "stay": stay})
	return true

func _zip(plan: Dictionary) -> void:
	var zip: GDScript = load(ZIP)
	if zip.place().is_empty() or zip.missing():
		_ask_zip_place(plan)
	else:
		_make_zip(plan)

# Où les ranger : la première fois, quand cet endroit n'est plus là, ou si le joueur veut en changer. words : ce qui n'a pas marché.
func _ask_zip_place(plan: Dictionary, words := "") -> void:
	var zip: GDScript = load(ZIP)
	_zip_turn += 1
	var turn := _zip_turn
	var take := func(folder: String) -> void:
		if folder.is_empty() or turn != _zip_turn or busy() or not worlds.is_visible_in_tree():
			return
		var why: String = zip.set_place(folder)
		if why.is_empty():
			_zip(plan)
		else:
			_ask_zip_place(plan, why)
	var place: String = zip.place()
	var proposed: String = zip.proposed()
	var gone: bool = zip.missing()
	var more := ("" if plan.has("own") else "Avant une version du jeu risquée, ") + "OrbMeka met tout dans un zip, hors de ses dossiers : tes mondes, tes instances et tes réglages."
	var choices := []
	if gone:
		more = "« %s » n'est plus là. Une clé USB retirée ? Remets-la, ou choisis un autre endroit." % _shown_address(place)
		choices.append(["launcher_tout_sauvegarder", "Réessayer", "La clé USB est remise", _zip.bind(plan)])
	if not proposed.is_empty() and proposed != place:
		more += "\nEndroit proposé : " + _shown_address(proposed)
		choices.append(["launcher_dossier", "L'endroit proposé", "Dans ton dossier de Windows", take.bind(proposed)])
	choices.append(["launcher_a_ranger", "Choisir un autre endroit…", "Un autre disque, une clé USB", func() -> void: ask_folder.call(take)])
	choices.append(["launcher_plus_tard", "Plus tard", "Rien ne change", _stay.bind(plan)])
	worlds.ask_big("Les sauvegardes ne sont plus là" if gone else "Où ranger tes sauvegardes ?", more, choices, words)

# "" : annulé. Il se rappelle tout seul le dernier endroit.
func _ask_windows(then: Callable) -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE) or DisplayServer.file_dialog_show("Où ranger les sauvegardes", "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_DIR, [],
			func(chosen: bool, paths: PackedStringArray, _filter: int) -> void: then.call(paths[0] if chosen and not paths.is_empty() else "")) != OK:
		then.call("")

static func _shown_address(path: String) -> String:
	return path.replace("/", "\\")

func _make_zip(plan: Dictionary) -> void:
	if busy():
		return
	var backup: GDScript = load(BACKUP)
	var zip: GDScript = load(ZIP)
	var own: bool = plan.has("own")
	var made := {"path": "", "why": "", "last": {}}
	_zip_turn += 1
	# Le jeu ne s'ouvre pas pendant ce temps : un monde en train d'être enregistré serait copié à moitié. Et « Arrêter » peut être cliqué avant que le fil commence.
	moving = true
	_backing_up = true
	backup.stopping = false
	_wait(ZIPPING, func() -> bool:
		made.why = _why_wait_all()
		if not made.why.is_empty():
			return false
		made.last = {} if own else zip.up_to_date()
		if made.last.is_empty():
			made.path = zip.make(func(done: int, all: int) -> void: _say_step.call_deferred("%s %d %%" % [ZIPPING, int(done * 100.0 / maxi(1, all))], done, all), own)
			made.why = zip.last_error
		return true
	, func(_ok: bool) -> void:
		moving = false
		_backing_up = false
		said.emit("")
		_show_all_ready()
		_refresh_status()
		if made.path.is_empty() and backup.stopping:
			_stay(plan, "Sauvegarde arrêtée.")
		elif not made.last.is_empty():
			_already = "Déjà sauvegardé le %s." % _date_text(made.last.date)
			_go_on(plan)
		elif made.path.is_empty():
			_zip_failed(plan, made.why)
		elif closing:
			_stay(plan)
		elif own:
			_backed_up(made.path, zip.left_out)
		else:
			worlds.show_saved("Tout est sauvegardé", _saved_words(made.path), plan.go_on, _go_on.bind(plan),
				func() -> void: Folders.Files.show(made.path.get_base_dir()), _stay.bind(plan))
	, TO_SAVE + " dans un zip")
	worlds.show_work("Sauvegarde de tout OrbMeka", "Tes mondes, tes instances et tes réglages vont dans un zip ; les originaux ne bougent pas.\nDans : " + _shown_address(zip.place()), func() -> void: backup.stopping = true)

const ZIPPING := "Sauvegarde dans un zip…"

func _zip_failed(plan: Dictionary, why: String) -> void:
	wrong = NOT_SAVED + " : " + why
	worlds.ask_big(NOT_SAVED, why, [
		["launcher_tout_sauvegarder", "Réessayer", "", back_up if plan.has("own") else _zip.bind(plan)],
		["launcher_a_ranger", "Changer d'endroit", "", _ask_zip_place.bind(plan)]] + ([] if plan.has("own") else [
		["launcher_jouer", plan.go_on + " sans sauvegarde", "", _go_on.bind(plan)]]) + [
		["launcher_plus_tard", "Plus tard", "Rien ne change", _stay.bind(plan)]])

# Sauvegardé, ou sans, si le joueur le veut. Parti ailleurs, ou une autre instance choisie entre-temps : rien ne se lance tout seul.
func _go_on(plan: Dictionary) -> void:
	if busy() or not is_visible_in_tree() or plan.chosen != Instances.chosen:
		_stay(plan)
		return
	_zip_turn += 1
	worlds.close()
	zipped = {"path": plan.path, "version": plan.version}
	plan.then.call()

func _stay(plan: Dictionary, why := "") -> void:
	_zip_turn += 1
	worlds.close()
	plan.stay.call(why)

func _with_already(words: String) -> String:
	return words if _already.is_empty() else words + " " + _already

# --- Instances (0.1.3.3, #442) ---

# Une version bien plus ancienne que les mondes du dossier OrbMeka : une instance pour elle, ou jouer ici quand même (mondes copiés avant).
func _ask_danger(version: String, seen: Dictionary) -> void:
	var answers := []
	for path: String in Instances.with_version(version).slice(0, 3):
		answers.append(["Jouer dans « %s »" % Instances.name_of(path), choose_instance.bind(path, "play")])
	answers.append(["Créer une instance pour elle", ask_new_instance.bind(version, "play")])
	answers.append(["Jouer ici quand même", _ask_copies.bind(version, seen.merged({"later": true}))])
	var count: int = seen.risk.size()
	worlds.ask("⚠ Attention, zone dangereuse", "La version du jeu %s est trop ancienne pour %s : elle peut %s faire perdre des choses.\nLe plus sûr : une instance à part, avec une copie des mondes choisis. Les originaux ne bougent pas.\n« Jouer ici quand même » sauvegarde tout avant, et copie chaque monde en danger." % [
		version, "« %s »" % seen.risk[0].name if count == 1 else "%d de tes mondes" % count, "lui" if count == 1 else "leur"], answers)

# Une autre version du jeu de la même instance : ses mondes sont copiés avant, sans question ; dit seulement s'ils changent de place.
func _change_and_play(version: String) -> void:
	var more := back_words(Instances.chosen, version)
	if more.is_empty():
		change_version(Instances.chosen, version, "play")
		return
	worlds.ask("Jouer à la version du jeu %s dans « %s » ?" % [version, Instances.name_of(Instances.chosen)], more, [
		["Jouer à la %s" % version, change_version.bind(Instances.chosen, version, "play")],
		["Créer une instance à part", ask_new_instance.bind(version, "play", worlds, "", Instances.chosen)]])

# Ce programme vient d'être ouvert d'un double-clic dans son instance, où l'on a joué en dernier dans une autre version du jeu.
func ask_own_version() -> void:
	if busy():
		_next = ask_own_version
		return
	var mine := Launcher.current_version()
	var last := Instances.version_of(Instances.chosen)
	if Instances.unsure(Instances.chosen):
		worlds.ask("La fiche de « %s » est abîmée" % Instances.name_of(Instances.chosen), "OrbMeka ne sait plus dans quelle version du jeu cette instance était. L'ouvrir dans la %s ? Ses mondes sont copiés avant." % mine, [
			["Ouvrir dans la %s" % mine, func() -> void: _when_free(change_version.bind(Instances.chosen, mine, "start"))]], "Plus tard")
		return
	worlds.ask("Tu viens d'ouvrir la version du jeu %s" % mine, "Dans « %s », tu as joué en dernier dans la %s. Passer à la %s ? Ses mondes sont copiés avant." % [Instances.name_of(Instances.chosen), last, mine], [
		["Passer à la %s" % mine, func() -> void: _when_free(change_version.bind(Instances.chosen, mine, "start"))],
		["Rester dans la %s" % last, func() -> void: desk_wanted.emit()]])

# --- « Mon jeu », l'instance par défaut (0.1.3.6, #448) ---

# Une version du jeu trop récente pour les mondes du dossier OrbMeka.
func _ask_mine(version: String) -> void:
	worlds.ask("La version du jeu %s se joue dans « %s »" % [version, Instances.MINE], "Ici, seulement les anciennes versions du jeu (%s ou avant), avec leurs mondes." % Instances.LAST_OLD, [
		["Aller dans « %s »" % Instances.MINE, func() -> void:
			var path := Instances.make_default()
			if path.is_empty():
				_say(Instances.last_error)
			else:
				choose_instance(path, "play" if Instances.version_of(path) == version else "launcher")]])

# « Mon jeu » passe toute seule à la version de ce programme (Instances.UPGRADE), par le même chemin que d'habitude : ses mondes sont copiés avant. then : ce
# qui s'ouvre ensuite, si les anciens mondes ne sont pas à demander.
var _upgrading := ""

func upgrade_mine(then := "start") -> void:
	if busy():
		_later = true
		_next = upgrade_mine.bind(then)
		return
	_upgrading = then
	var next := Instances.OLD_WORLDS if Instances.asks_old_worlds(Instances.chosen) else then
	change_version(Instances.chosen, Launcher.current_version(), "instances" if Instances.mine_moved() else next)

# À garder libre sur le disque, en plus des mondes à copier.
const ROOM := 200 * 1048576
# La place libre là où est ce dossier ; -1 : on ne sait pas (les essais en donnent une autre).
var space_left := func(path: String) -> int:
	var place := DirAccess.open(path)
	return -1 if place == null else place.get_space_left()
var _stopped := false

# Les mondes du dossier OrbMeka, proposés pour « Mon jeu » (Instances.OLD_WORLDS, et le bouton de Mes mondes) : tous, certains, ou plus tard. Seulement ceux
# qui n'y sont pas encore : une copie coupée au milieu reprend sans rien doubler. then : ce qui s'ouvre ensuite ; words : ce qui n'a pas marché.
func ask_old_worlds(then := Callable(), words := "") -> void:
	if busy():
		_later = true
		_next = ask_old_worlds.bind(then, words)
		return
	copies()
	var mine := Instances.default_instance()
	var from := Instances.index_of("")
	var to := Instances.index_of(mine)
	if mine.is_empty() or to.is_empty():
		_say(Instances.last_error)
		return
	# worlds : ceux qui manquent ; place : {identifiant: octets sur le disque} ; whole : aucune liste illisible ; unlisted : ceux que les listes ne donnent pas ;
	# seen : tous ceux qu'elles donnent.
	var found := {"mine": mine, "worlds": [], "place": {}, "whole": true, "unlisted": [], "seen": []}
	_wait("Lecture des mondes…", func() -> bool:
		found.seen = Instances.old_ids()
		# Une partie d'avant, jamais relue : elle l'est d'abord, sinon ce que cette version a oublié manquerait aussi dans la copie.
		if not open_elsewhere(""):
			_read_note_of("", from, Instances.main_version())
		found.whole = _copies.lists_readable(from)
		var known := {}
		for each: Dictionary in _copies.entries(to, true):
			known[each.item.id] = true
		found.worlds = _copies.worlds_of(from).filter(func(world: Dictionary) -> bool: return not known.has(world.id))
		var listed: Array = _copies.entries(from, true)
		var lists := {}
		for each: Dictionary in listed:
			lists[each.item.id] = each.list
			if not known.has(each.item.id):
				found.place[each.item.id] = _place_of(each.folder)
		# Un monde dans deux listes (déplacement coupé au milieu) : l'autre dossier a été recommencé vide, ce n'est pas un monde oublié.
		listed += _copies.entries(from, true, true).filter(func(each: Dictionary) -> bool: return each.list != lists[each.item.id])
		found.unlisted = Instances.unlisted(listed, known)
		return true
	, func(_ok: bool) -> void:
		_show_all_ready()
		_refresh_status()
		# Pas répondu : la question revient au prochain départ.
		if closing:
			worlds.close()
			return
		if not found.worlds.is_empty() or not found.whole or not found.unlisted.is_empty():
			_show_old_worlds(found, then, words)
			return
		# Déjà répondu : c'est le bouton de Mes mondes, et il n'y a rien de nouveau. Il le dit, au lieu de ne rien montrer.
		var pressed := not Instances.old_worlds_answer().is_empty()
		Instances.answer_old_worlds("copies", found.seen)
		var go_on := func() -> void:
			worlds.close()
			if then.is_valid():
				then.call()
		if pressed:
			worlds.ask_big("Rien de nouveau à reprendre", "Tes anciens mondes sont déjà tous copiés dans « %s ».\n%s" % [Instances.name_of(mine), Instances.STILL_THERE], [["launcher_mon_jeu", "D'accord", "", go_on]])
		else:
			go_on.call()
	, TO_READ)

func _show_old_worlds(found: Dictionary, then: Callable, words := "") -> void:
	var count: int = found.worlds.size()
	var choices := []
	if count > 0 and found.whole:
		choices.append(["launcher_copier_mondes", "Copier ton monde" if count == 1 else "Copier tous tes mondes", "%s · %s" % ["1 monde" if count == 1 else "%d mondes" % count, size_text(_place_for(found, found.place.keys()))], _copy_old.bind(found, found.place.keys(), then)])
	if count > 1 or (count == 1 and not found.whole):
		choices.append(["launcher_choisir_mondes", "Choisir lesquels", "", _choose_old.bind(found, then)])
	choices.append(["launcher_plus_tard", "Plus tard", "Un bouton reste dans Mes mondes", _answer_later.bind(then)])
	var more := "Les nouvelles versions du jeu jouent dans « %s ».\nTes mondes y sont copiés : les originaux restent, pour les anciennes versions du jeu." % Instances.name_of(found.mine)
	if not found.whole:
		more = "Une liste de tes anciens mondes est illisible : il en manque ici. « Réparer », sur le bureau, peut la remettre.\nRien n'est effacé."
	elif not found.unlisted.is_empty():
		var lost: String = "« %s » n'est plus dans la liste du jeu, mais il est sur ton PC. « Réparer », sur le bureau, peut l'y remettre : il sera alors proposé ici." % found.unlisted[0]
		if found.unlisted.size() > 1:
			lost = "%d de tes anciens mondes ne sont plus dans la liste du jeu, mais ils sont sur ton PC. « Réparer », sur le bureau, peut les y remettre : ils seront alors proposés ici." % found.unlisted.size()
		more = lost if count == 0 else lost + "\n" + more
	worlds.ask_big("Reprendre tes anciens mondes ?", more, choices, words)

func _answer_later(then: Callable) -> void:
	_next = Callable()
	# Une partie déjà copiée : la réponse d'avant reste.
	if Instances.old_worlds_answer().is_empty():
		Instances.answer_old_worlds("plus_tard")
	worlds.close()
	if then.is_valid():
		then.call()

func _choose_old(found: Dictionary, then: Callable) -> void:
	var target := {"path": found.mine, "name": Instances.name_of(found.mine), "version": Instances.version_of(found.mine)}
	worlds.ask_which("Quels mondes copier dans « %s » ?" % target.name, found.worlds, target, func(ids: Array) -> void: _copy_old(found, ids, then), _show_old_worlds.bind(found, then))

func _place_for(found: Dictionary, ids: Array) -> int:
	return ids.reduce(func(sum: int, id: String) -> int: return sum + int(found.place.get(id, 0)), 0)

func _copy_old(found: Dictionary, ids: Array, then: Callable) -> void:
	# Autre chose se finit : la copie commence juste après, au lieu d'une question refermée pour rien.
	if busy():
		_next = _copy_old.bind(found, ids, then)
		return
	var free: int = space_left.call(found.mine)
	var missing := _place_for(found, ids) + ROOM - free
	if open_elsewhere(""):
		_show_old_worlds(found, then, "Une ancienne version du jeu est encore ouverte avec ces mondes : ferme-la, puis réessaie.")
		return
	if free >= 0 and missing > 0:
		_show_old_worlds(found, then, "Il manque %s sur le disque : rien n'est copié." % size_text(missing))
		return
	var names := {}
	for world: Dictionary in found.worlds:
		names[world.id] = world.name
	_stopped = false
	worlds.show_work("Copie dans « %s »" % Instances.name_of(found.mine), "Les originaux ne bougent pas.", func() -> void: _stopped = true)
	send_worlds(ids.map(func(id: String) -> Array: return ["", id, names.get(id, "")]), found.mine, func(why: String) -> void:
		var whole := why.is_empty() and not _stopped
		_stopped = false
		if whole:
			Instances.answer_old_worlds("copies" if found.whole and found.unlisted.is_empty() and ids.size() == found.place.size() else "choisis", found.seen)
			worlds.close()
			if then.is_valid() and not closing:
				then.call()
			return
		# Ceux qui sont copiés le sont en entier ; la question revient pour les autres.
		var left_out := "" if failed.is_empty() else ("1 monde n'a pas été copié : " if failed.size() == 1 else "%d mondes n'ont pas été copiés : " % failed.size())
		ask_old_worlds(then, left_out + why))

# La place d'un monde sur le disque, ses copies à part : un petit fichier y prend au moins 4 Ko.
static func _place_of(folder: String, first := true) -> int:
	var dir := DirAccess.open(folder)
	if dir == null:
		return 0
	var total := 0
	for name in dir.get_files():
		total += ceili(maxi(FileAccess.get_size(folder.path_join(name)), 0) / 4096.0) * 4096
	for name in dir.get_directories():
		if not first or name != "copies":
			total += _place_of(folder.path_join(name), false)
	return total

# Dès que rien d'autre n'est en cours.
var _next := Callable()

func _when_free(action: Callable) -> void:
	if busy():
		_next = action
	else:
		action.call()

# Revenir à une version du jeu d'avant les vrais dossiers de mondes (0.1.3.4, #441) : ce qui leur arrive ; "" : rien à dire.
static func back_words(path: String, version: String) -> String:
	if path.is_empty() or Folders.knows(version) or not Folders.knows(Instances.version_of(path)):
		return ""
	var found := Instances.worlds_in(path)
	if found.count == 0 and not found.unsure:
		return ""
	return "Ses mondes sont copiés, puis remis là où cette version du jeu les cherche.\n%sTout revient à sa place au retour à la %s ou plus." % [
		"Ceux des dossiers « Protégé » (%d) restent où ils sont : elle ne les voit pas.\n" % found.guarded if found.guarded > 0 else "", Folders.SINCE]

func choose_instance(path: String, then := "instances") -> void:
	# Le bureau se ferme : la fin d'un travail note quand même où est l'instance, mais rien ne s'ouvre ensuite.
	if closing:
		then = "start"
	elif busy():
		return
	not_arranged = false
	var moved := Instances.choose(path)
	if Instances.last_error.is_empty():
		instance_chosen.emit(moved, then)
	else:
		_say(Instances.last_error)

# asked : la question par-dessus une autre page (Instances) ; sinon, par-dessus celle-ci. from : ses mondes sont proposés en premier.
func ask_new_instance(version: String, then := "instances", asked: ColorRect = worlds, place := "", from := "") -> void:
	copies()
	var name := "Instance"
	var number := 2
	var others := Instances.scan().filter(func(entry: Dictionary) -> bool: return not entry.folder)
	var names := others.map(func(entry: Dictionary) -> String: return entry.name.to_lower())
	while name.to_lower() in names:
		name = "Instance %d" % number
		number += 1
	# D'où viennent les mondes : le dossier OrbMeka d'abord (demande de l'utilisateur), puis les instances qui en ont.
	var sources := [{"path": "", "name": Instances.MAIN, "version": ""}] + others.filter(func(entry: Dictionary) -> bool: return not Instances.too_new(entry.path) and Instances.has_worlds(entry.path))
	sources = sources.filter(func(entry: Dictionary) -> bool: return entry.path == from) + sources.filter(func(entry: Dictionary) -> bool: return entry.path != from)
	var read := func(path: String) -> Array:
		var index := Instances.index_of(path)
		return [] if index.is_empty() else _copies.worlds_of(index)
	asked.ask_instance(version, name, Instances.MAX_NAME, Instances.folders(), place, Instances.settings_sources(), "" if Instances.gone(Instances.chosen) else Instances.chosen, sources, read, func(words: String, parent: String, picked: Array, settings: String, link: bool) -> String:
		if busy():
			return "Un instant : autre chose est en cours."
		var path := Instances.create(parent, words, version, settings)
		if path.is_empty():
			return Instances.last_error
		# Des raccourcis (#451) au lieu de copies ; les mondes des anciennes versions du jeu, et des instances d'avant la 0.1.3.4, sont toujours copiés.
		var unlinked := []
		if link:
			var shortcuts: GDScript = load(SHORTCUTS)
			var links := func(one: Array) -> bool: return not one[0].is_empty() and Instances.Folders.knows(Instances.version_of(one[0]))
			for each: Array in picked.filter(links):
				if shortcuts.make(path, each[0], each[1]).is_empty() and not shortcuts.last_error in unlinked:
					unlinked.append(shortcuts.last_error)
			picked = picked.filter(func(one: Array) -> bool: return not links.call(one))
		send_worlds(picked, path, func(why: String) -> void:
			why = " ".join(unlinked + ([] if why.is_empty() else [why]))
			if why.is_empty() and then != "instances":
				choose_instance(path, then)
			else:
				# Créée depuis sa page : on n'y entre pas tout seul. Un monde manque : rien n'est lancé, et on peut réessayer.
				if not failed.is_empty():
					left = {"to": path, "worlds": failed}
				Instances.news = why if not why.is_empty() else "« %s » est prête : la porte, sur sa ligne, y fait entrer." % Instances.name_of(path)
				instance_chosen.emit(false, "instances"))
		return "", load(SHORTCUTS).shown_in(version))

# « Tout copier dans une nouvelle instance » (0.1.3.5, #445) : tous les mondes du dossier OrbMeka, chacun à sa place, avec ses réglages ; les originaux
# restent. "" : c'est parti, puis done(son chemin, ce qui n'a pas marché ou "") ; sinon, pourquoi non.
# Ceux que le dernier copy_everything a laissés, faute d'être dans une liste : une phrase, ou "". Pas un échec : tous les autres sont copiés.
var not_listed := ""

func copy_everything(words: String, place: String, done: Callable) -> String:
	if busy():
		return "Un instant : autre chose est en cours."
	copies()
	var listed: Array = _copies.entries(Instances.index_of(""), true)
	var picked: Array = listed.map(func(each: Dictionary) -> Array: return ["", each.item.id, each.item.name])
	if not _copies.lists_readable(Instances.index_of("")):
		return "Une liste des mondes des anciennes versions du jeu est illisible : rien n'est copié."
	# Là, mais dans aucune liste (0.1.3.7, #470) : pas copiés, et c'est dit.
	var lost := Instances.unlisted(listed)
	var forgotten := "" if lost.is_empty() else "Pas copié : « %s » n'est plus dans la liste du jeu, mais il est sur ton PC. « Réparer », sur le bureau, peut l'y remettre." % lost[0]
	if lost.size() > 1:
		forgotten = "Pas copiés : %d mondes ne sont plus dans la liste du jeu, mais ils sont sur ton PC. « Réparer », sur le bureau, peut les y remettre." % lost.size()
	if picked.is_empty():
		return "Aucun monde à copier." if lost.is_empty() else forgotten
	# Celle de ce programme : jamais plus ancienne que celle où ils ont été joués (Instances.MINE_SINCE).
	var path := Instances.create(place, words, Launcher.current_version(), "")
	if path.is_empty():
		return Instances.last_error
	not_listed = forgotten
	send_worlds(picked, path, func(why: String) -> void: done.call_deferred(path, why))
	return ""

# Ce qui s'est passé pendant une action demandée ailleurs (page Instances).
signal said(words: String)

# Fenêtre fermée : la copie s'arrête après le monde en cours.
var _leaving := false
# Ce que le dernier send_worlds n'a pas pu copier : [{"from", "id", "name", "why"}].
var failed := []
# Ceux dont le dossier serait trop profond là-bas : posés directement dans mondes/ (leurs noms).
var placed_up := []
# Pareil, à montrer sur la page Instances, avec « Réessayer » : {"to": chemin, "worlds": failed} ; vide : rien.
var left := {}

# picked : [[chemin de l'instance d'où il vient, identifiant du monde, son nom]…] ; done("" si tout est copié, sinon ce qui ne va pas).
func send_worlds(picked: Array, path: String, done: Callable) -> void:
	copies()
	failed = []
	placed_up = []
	var to_index := Instances.index_of(path)
	if to_index.is_empty():
		done.call(Instances.last_error)
		return
	Instances.mark(path)
	var version := Instances.version_of(path)
	var indexes := {}
	for each: Array in picked:
		if not indexes.has(each[0]):
			indexes[each[0]] = {"index": Instances.index_of(each[0]), "why": Instances.last_error}
	moving = true
	if not picked.is_empty():
		Instances.note_copying(path, true)
	var missed := []
	var batch := {}
	_wait(COPYING, func() -> bool:
		# Un monde qui ne se copie pas n'arrête pas les autres.
		for number in range(picked.size()):
			var each: Array = picked[number]
			if _leaving or _stopped:
				return false
			if picked.size() > 1:
				_say_step.call_deferred("%s %d sur %d" % [COPYING, number + 1, picked.size()], number, picked.size())
			var from: Dictionary = indexes[each[0]]
			if each[0].is_empty() and Instances.on() and _still_playing(Instances.common.path_join("launcher")):
				from = {"index": "", "why": "une ancienne version du jeu vient de s'ouvrir avec ces mondes."}
			elif not each[0].is_empty() and not from.index.is_empty():
				from = {"index": from.index, "why": _why_wait(each[0])}
				if not from.why.is_empty():
					from.index = ""
			if from.index.is_empty() or _copies.send(from.index, each[1], to_index, version, batch).is_empty():
				missed.append({"from": each[0], "id": each[1], "name": each[2] if each.size() > 2 else "", "why": from.why if from.index.is_empty() else _copies.last_error})
		return missed.is_empty()
	, func(_ok: bool) -> void:
		moving = false
		if not picked.is_empty():
			Instances.note_copying(path, false)
		failed = missed
		placed_up = batch.get("up", [])
		_show_all_ready()
		_refresh_status()
		if path == Instances.here:
			worlds_changed.emit()
		var reasons := []
		for each: Dictionary in missed:
			if not each.why in reasons:
				reasons.append(each.why)
		if not reasons.is_empty():
			wrong = "%s : %s" % ["Un monde n'a pas été copié" if missed.size() == 1 else "%d mondes n'ont pas été copiés" % missed.size(), " ".join(reasons)]
		done.call(" ".join(reasons))
	, TO_COPY)

# Une autre version pour une instance : tous ses mondes sont copiés avant ; au retour d'une plus ancienne, le choix est le même
# que d'habitude. 0.1.3.4 (#441) : puis ils vont là où cette version les cherche ; avant d'écrire sa version si elle ne connaît que les listes, après sinon.
func change_version(path: String, version: String, then := "instances") -> void:
	if busy():
		return
	copies()
	var index := Instances.index_of(path)
	if index.is_empty() or Instances.too_new(path):
		_say(Instances.last_error)
		said.emit(Instances.last_error)
		_not_upgraded(Instances.last_error)
		return
	# Le zip d'abord (0.1.3.8, #482) : ses mondes vont être rangés autrement, ou elle est risquée et on y joue ensuite (celle de ce programme : sans repasser par ici).
	# Risquée, mais seulement choisie : il se fera en y jouant.
	if can_zip() and (not Instances.worlds_settled(path, version) or (_risky(path, version) and (then == "play" or is_mine(version)))) \
			and _zip_first(path, version, PLAY if then == "play" else "Continuer", change_version.bind(path, version, then), _stays.bind(path)):
		return
	if not _upgrading.is_empty():
		worlds.show_work("« %s » passe à la version du jeu %s" % [Instances.name_of(path), version], "Ses mondes sont copiés avant.")
	var before := Instances.version_of(path)
	var to_lists := not Folders.knows(version)
	var why := [""]
	# Regardé à chaque étape : les copies peuvent être longues, et un autre launcher y lancer une version entre-temps.
	var open_now := func(place: String) -> bool:
		if open_elsewhere(place):
			why[0] = Instances._who(place, Instances.OPEN_ELSEWHERE)
		return not why[0].is_empty()
	moving = true
	_wait(_with_already(COPYING), func() -> bool:
		if open_now.call(path):
			return false
		_read_note_of(path, index, before)
		if not _copies.protect(index, "avant de passer à la " + version):
			why[0] = _copies.last_error
		elif not open_now.call(path) and to_lists:
			_say_step.call_deferred(ARRANGING)
			if not Instances.arrange_worlds(path, version):
				why[0] = Instances.last_error
				Instances.arrange_worlds(path, before)
		return why[0].is_empty()
	, func(ok: bool) -> void:
		if not ok:
			_not_changed(path, why[0])
			return
		var was_chosen := path == Instances.chosen
		var now := Instances.set_version(path, version)
		if now.is_empty():
			var reason := Instances.last_error
			_wait(ARRANGING, func() -> bool: return Instances.arrange_worlds(path, before), func(_back: bool) -> void: _not_changed(path, reason), TO_ARRANGE)
			return
		var next := now if was_chosen else Instances.chosen
		if to_lists:
			_changed(now, next, then, "")
		else:
			_wait(ARRANGING, func() -> bool: return not open_now.call(now) and Instances.arrange_worlds(now, version), func(arranged: bool) -> void:
				_changed(now, next, then, "" if arranged else why[0] if not why[0].is_empty() else Instances.last_error)
			, TO_ARRANGE)
	, TO_COPY)

# Dans un fil : une partie d'avant, jamais relue, l'est d'abord, tant que ses mondes sont là où cette version-là les a laissés. Sinon sa note attend,
# et suit le dossier de l'instance.
func _read_note_of(path: String, index: String, version: String) -> void:
	var folder := index.get_base_dir().path_join("launcher") if path != Instances.here else Launcher.notes_folder()
	if _to_read(folder).is_empty() or not Instances.worlds_settled(path, version):
		return
	# Un seul la lit à la fois : la place est tenue, comme dans read_return. Un autre y est : elle attend. Dedans, ce programme la tient déjà.
	var inside := path == Instances.here and not path.is_empty()
	var place := null if inside else Folders.Files.hold(folder, Folders.OPEN_FILE)
	if inside or not Folders.Files.held(folder, Folders.OPEN_FILE):
		var before := Launcher.notes
		Launcher.notes = folder
		_bring_note_back(path.is_empty())
		if _copies.waiting():
			_copies.after_return(index)
		Launcher.notes = before
	Folders.Files.release(place)

# why : elle a sa nouvelle version, mais ses mondes ne sont pas tous rangés.
func _changed(path: String, next: String, then: String, why: String) -> void:
	moving = false
	_show_all_ready()
	_refresh_status()
	if not why.is_empty():
		wrong = "« %s » est maintenant dans la version du jeu %s." % [Instances.name_of(path), Instances.version_of(path)] + " Ses mondes ne sont pas encore tous rangés : %s Rien n'est perdu, le jeu réessaiera à l'ouverture." % why
		Instances.tell(wrong)
	elif not _upgrading.is_empty():
		Instances.tell("« %s » est passée à la version du jeu %s. Ses mondes ont été copiés avant." % [Instances.name_of(path), Instances.version_of(path)])
	if not _upgrading.is_empty():
		_upgrading = ""
		worlds.close()
	choose_instance(next, then)

# « Mon jeu » n'a pas pu passer à la version de ce programme : dit, et à réessayer.
func _not_upgraded(why: String) -> void:
	if _upgrading.is_empty():
		return
	var then := _upgrading
	_upgrading = ""
	worlds.ask("« %s » reste dans la version du jeu %s" % [Instances.name_of(Instances.chosen), Instances.version_of(Instances.chosen)], why + "\nRien n'est perdu.", [["Réessayer", upgrade_mine.bind(then)]], "Plus tard")

# Le zip n'a pas été fait, et le joueur s'arrête là : rien n'a bougé.
func _stays(why: String, path: String) -> void:
	_upgrading = ""
	_fail((why + " « %s » reste dans la version du jeu %s." % [Instances.name_of(path), Instances.version_of(path)]).strip_edges())

func _not_changed(path: String, why: String) -> void:
	moving = false
	zipped = {}
	_show_all_ready()
	_refresh_status()
	var words := "« %s » reste dans la version du jeu %s : %s" % [Instances.name_of(path), Instances.version_of(path), why]
	wrong = words
	_say(words)
	said.emit(words)
	_not_upgraded(why)
	# Ouverte ici : le jeu relit où sont ses mondes.
	if path == Instances.here:
		worlds_changed.emit()

# Dans un fil : les mondes en danger, et si une partie d'avant attend encore d'être relue.
func _look_at_worlds(version: String) -> Dictionary:
	var seen := {"open": false, "read": false, "wrong": "", "risk": [], "crowded": [], "needed": false}
	seen.open = _still_playing(Launcher.notes_folder()) or Instances.held(Instances.chosen)
	if seen.open:
		return seen
	# Un seul à la fois, comme read_return : un jeu qui s'ouvre lirait la même note, et ses mondes pendant qu'on les range.
	if Instances.reserve():
		# Lancé à l'instant par un autre, une version sans signe : seule sa note le dit.
		seen.open = _still_playing(Launcher.notes_folder())
		if not seen.open:
			_look_inside(version, seen)
		Instances.let_go()
	else:
		seen.merge(_not_free(), true)
	return seen

func _look_inside(version: String, seen: Dictionary) -> void:
	# 0.1.3.4 (#441) : là où cette version les cherche ; jamais ceux du dossier OrbMeka.
	if not Instances.worlds_settled(Instances.chosen, version):
		_say_step.call_deferred(ARRANGING)
		if not Instances.arrange_worlds(Instances.chosen, version):
			seen.wrong = Instances.last_error
			return
	_bring_note_back()
	if _copies.waiting():
		_copies.after_return(worlds_index)
		seen.read = true
	seen.risk = _copies.at_risk(worlds_index, version)
	seen.crowded = _copies.crowded(seen.risk)
	# Une version plus récente, et aucun monde en danger : rien à copier ni à noter. L'un d'eux n'a pas pu être regardé : before_launch le dira, et ne lancera rien.
	seen.needed = not seen.risk.is_empty() or not _copies.unseen.is_empty() or not Launcher.older(Launcher.current_version(), version)

func _copy_and_launch(version: String, seen: Dictionary, only_last: bool) -> void:
	if busy():
		return
	if _risky(Instances.chosen, version) and _zip_first(Instances.chosen, version, PLAY, _copy_and_launch.bind(version, seen.merged({"later": true}), only_last), _fail):
		return
	# La place d'abord (0.1.3.6) : une autre fenêtre a pu cliquer « Jouer » au même instant, ou pendant la question.
	if not Instances.reserve() or _still_playing(Launcher.notes_folder()):
		Instances.let_go()
		_fail(Instances.last_error if not Instances.last_error.is_empty() else "Une autre version du jeu est encore ouverte : la fermer d'abord.")
		return
	# Passée à une autre version du jeu ailleurs, pendant la question ou le zip : ce qui a été regardé ne vaut plus, tout est repris du début.
	if not Instances.chosen.is_empty() and Instances.version_of(Instances.chosen) != version:
		Instances.let_go()
		play_version(version)
		return
	if not seen.needed:
		_launch(version)
		return
	_wait(_with_already(COPYING), func() -> bool:
		# Le zip a pu être long, et une autre fenêtre jouer ici pendant ce temps.
		if seen.has("later"):
			seen.risk = _copies.at_risk(worlds_index, version)
		return _copies.before_launch(worlds_index, version, seen.risk, only_last)
	, func(ok: bool) -> void:
		if ok:
			_launch(version)
		else:
			Instances.let_go()
			_fail(_copies.last_error, true)
	, TO_COPY)

func _launch(version: String) -> void:
	# Partie ailleurs pendant la copie : rien ne se lance par-dessus le jeu.
	Instances.last_error = ""
	var pid: int = run_version.call(version) if is_visible_in_tree() and not closing else -1
	if pid == -1:
		# Pas de partie là-bas : ce qui vient d'être noté pour le retour s'en va.
		if _copies.waiting():
			_copies.after_return(worlds_index)
		Instances.let_go()
		_fail("" if closing else " ".join(["Impossible de lancer la version %s." % version, Instances.last_error]).strip_edges())
		return
	_note_playing(pid, version)
	library.note_played(version)
	Instances.note_played(version)
	child = pid
	_playing = version
	_told_played = false
	zipped = {}
	_message = _with_already("Version du jeu %s ouverte : ferme-la pour revenir ici." % version)
	_already = ""
	fill()
	window_mode = get_window().mode
	get_window().mode = Window.MODE_MINIMIZED

# important : un travail sur les mondes a raté ; le bureau, s'il se ferme, revient le dire.
func _fail(words: String, important := false) -> void:
	# Rien ne s'est lancé (encore ouverte ailleurs…) : la prochaine fois, le zip regarde encore si quelque chose a changé (0.1.3.8, #482).
	zipped = {}
	if important:
		wrong = words
	_show_all_ready()
	_refresh_status()
	_say(words)

# Le programme est fermé, ou il l'était peut-être déjà à l'ouverture du launcher : les mondes sont relus. quiet : personne ne l'a demandé.
func _read_return(quiet := false) -> void:
	copies()
	var early := _early
	_early = ""
	var seen := {}
	_wait("Lecture des mondes…", func() -> bool:
		seen.merge(read_return(worlds_index, note_open, func(words: String) -> void: _say_step.call_deferred(words)))
		return not seen.open
	, func(ok: bool) -> void:
		var then := _then
		_then = Callable()
		# Pas rangés : la note attend ; ce qui était demandé dira pourquoi.
		not_arranged = not seen.wrong.is_empty()
		if not_arranged:
			wrong = NOT_ARRANGED % seen.wrong
		elif not early.is_empty():
			wrong = early
		if not ok and quiet and Desk.on():
			# On y joue toujours : la liste ne se refait pas sous les yeux du joueur.
			_look_again = Time.get_ticks_msec() + LOOK_AGAIN_MS
			_show_all_ready()
			_refresh_status()
			return
		if ok:
			worlds_changed.emit()
			if not _later and not not_arranged:
				_ask_worlds()
		fill()
		# Une liste de mondes illisible laisse la note en place : ne pas tourner en rond, le jeu dira ce qui ne va pas.
		if ok and then.is_valid() and is_visible_in_tree() and not worlds.visible:
			then.call()
			return
		if is_visible_in_tree():
			_read_versions()
		if not ok:
			_say("Une autre version du jeu est encore ouverte : la fermer d'abord.")
		else:
			_say(seen.wrong if not_arranged else early)
	, TO_READ)

# Un choix par monde joué là-bas ; un monde qui n'est plus dans la liste n'a plus de choix à faire.
func _ask_worlds(words := "") -> void:
	var left := []
	for choice: Dictionary in _copies.pending():
		var at: Dictionary = _copies.find(worlds_index, choice.id)
		if at.is_empty():
			_copies.choose(worlds_index, choice.id, false)
			continue
		var before := ""
		for copy: Dictionary in _copies.list(at.folder, false):
			if copy.name == choice.copie:
				before = "Copie du %s, version %s" % [_date_text(copy.date), copy.version if not copy.version.is_empty() else "inconnue"]
		left.append({"id": choice.id, "name": at.item.name, "version": str(choice.get("version", "")), "before": before})
	if left.is_empty():
		worlds.close()
	else:
		worlds.show_choices(left, choose_world, words)

func choose_world(id: String, go_back: bool) -> void:
	if busy():
		return
	var playing := _why_wait(Instances.chosen)
	# La place est tenue jusqu'au bout : le jeu, ouvert d'un double-clic pendant ce temps, écrirait dans ce monde.
	if playing.is_empty() and not Instances.reserve():
		playing = Instances.last_error
	if not playing.is_empty():
		_ask_worlds(playing)
		_say(playing)
		return
	worlds.wait("Le monde revient à avant…" if go_back else "")
	_wait("", func() -> bool: return _copies.choose(worlds_index, id, go_back), func(ok: bool) -> void:
		Instances.let_go()
		var words: String = "" if ok else _copies.last_error
		wrong = words
		if go_back:
			worlds_changed.emit()
			var at: Dictionary = _copies.find(worlds_index, id)
			var count: int = 0 if at.is_empty() else _copies.count(at.folder)
			if ok and count > _copies.MANY:
				words = "« %s » a maintenant %d copies : les gérer dans Mondes → Copies." % [at.item.name, count]
		_ask_worlds(words)
		_show_all_ready()
		_refresh_status()
		_say(words)
	, "remettre un monde comme avant" if go_back else TO_READ)

# « 25/12/2026 à 14h30 » à partir de « 2026-12-25T14:30:00 ».
static func _date_text(date: String) -> String:
	return "%s/%s/%s à %sh%s" % [date.substr(8, 2), date.substr(5, 2), date.left(4), date.substr(11, 2), date.substr(14, 2)] if date.length() >= 16 else "date inconnue"

func remove_version(version: String) -> void:
	if busy():
		return
	# Elle garde sa place dans les listes, même si elle n'y était que parce qu'elle était installée.
	library._save()
	_message = (("Version %s supprimée du PC." if Instances.chosen.is_empty() else "Version %s enlevée de cette instance.") if Launcher.remove_version(version) else "Impossible de supprimer la version %s : encore ouverte ?") % version
	on_pc = Instances.versions_on_pc()
	fill()
	_message = ""

func open_version_folder(version: String) -> void:
	# Dans une instance : son vrai dossier, pas l'adresse de son lien.
	var place := Launcher.folder(version) if Instances.chosen.is_empty() else Instances.versions_folder(Instances.chosen).path_join(version)
	Folders.Files.show(place)

# #192 : le dossier du jeu sur l'ordinateur : mondes, réglages, versions installées.
func open_game_folder() -> void:
	Folders.Files.show(Instances.data_of(Instances.chosen) if Instances.on() else "user://")

# --- Travail long (Internet, décompression, copies) dans un fil à part ; done(résultat) ensuite, ici ---

func _work(work: Callable, done: Callable) -> void:
	launcher.error = ""
	thread = Thread.new()
	thread.start(func() -> void:
		var ok: bool = work.call()
		_finished.call_deferred(done, ok))

# Pareil, avec un message en bas tant que ça dure. what : important, le bureau ne se ferme pas avant la fin (busy_with).
func _wait(words: String, work: Callable, done: Callable, what := "") -> void:
	_message = words
	_doing = what
	if not what.is_empty():
		wrong = ""
	_work(work, func(ok: bool) -> void:
		_message = ""
		if moving:
			progress.emit(0, -1)
		done.call(ok))
	_show_all_ready()
	_say_step(words)

# Ce qui se fait en ce moment, en bas de cette page et, pour les mondes d'une instance, sur la page Instances (depuis un fil : call_deferred).
func _say_step(words: String, done := 0, all := 0) -> void:
	_message = words
	_refresh_status()
	if moving:
		said.emit(words)
		progress.emit(done, all)

func _finished(done: Callable, ok: bool) -> void:
	if thread == null:
		return
	thread.wait_to_finish()
	thread = null
	_doing = ""
	done.call(ok)

# La version du jeu lancée d'ici, si « played » est parti, et ce qu'il faut dire si elle s'est arrêtée avant.
var _playing := ""
var _told_played := false
var _early := ""
# La place gardée pour le jeu lancé : regardée 10 fois par seconde, pas à chaque image (elle relit un dossier).
const PLACE_MS := 100
var _place_at := 0

func _process(_delta: float) -> void:
	if is_visible_in_tree():
		fill_more(FILL_BUDGET_USEC)
	if thread != null and not job.is_empty() and Time.get_ticks_msec() - _measured_at >= BAR_MS:
		_measure(Time.get_ticks_msec())
		_show_job()
	# Demandé pendant qu'autre chose se finissait.
	if _opening.is_valid() and not busy() and not worlds.visible:
		arrange_here(_opening)
	if _next.is_valid() and not busy():
		var next := _next
		_next = Callable()
		next.call()
	if child == -1:
		return
	if Time.get_ticks_msec() >= _place_at:
		_place_at = Time.get_ticks_msec() + PLACE_MS
		Instances.hand_over()
	if still_running.call(child):
		# La place est rendue : le jeu y est, ou la minute est passée.
		if Desk.on() and not _told_played and Instances._kept_file == null:
			_told_played = true
			played.emit(child)
	else:
		child = -1
		# Fermé sans être jamais entré dans son instance, où il pose toujours son signe. Avant la 0.1.3.4, il n'en pose pas : rien à en dire.
		if Desk.on() and not _told_played and not Instances.chosen.is_empty() and Folders.knows(_playing):
			_early = "La version du jeu %s s'est fermée avant de s'ouvrir. Réessaie, ou télécharge-la à nouveau." % _playing
		Instances.let_go()
		if comes_back.is_valid():
			comes_back.call()
		else:
			get_window().mode = window_mode
			get_window().grab_focus()
		library.reload()
		_later = false
		_read_return()
		fill()

func _exit_tree() -> void:
	if thread != null:
		_leaving = true
		if not job.is_empty():
			launcher.cancel()
		if _backing_up:
			load(BACKUP).stopping = true
		thread.wait_to_finish()
		thread = null
	Instances.let_go()
