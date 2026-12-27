extends Node
# Le signe d'une partie en cours (0.1.3.10, #313) : « partie-<numéro>.txt », dans le dossier « launcher » de l'instance ouverte, gardé ouvert tant que le jeu tourne.
# Fermé normalement (Quitter, la croix, Alt + F4, une autre version), le jeu l'efface. S'il reste, avec un programme qui n'est plus là, la partie s'est arrêtée d'un
# coup : OrbMeka Bureau en fait un rapport (scripts/launcher/crash_report.gd).
# Léger : quelques lignes au départ, puis une seule, toujours la même, réécrite à sa place (EVERY, un monde ouvert ou enregistré). Rien n'attend à la fermeture.
const Files = preload("res://scripts/launcher/safe_files.gd")
const NAME := "partie"
# Mis de côté : son programme n'est plus là, le rapport reste à faire.
const LEFT := "arret"
const EVERY := 20.0
# La ligne réécrite a toujours cette longueur : jamais un reste de la précédente derrière elle.
const LINE := 700
const LIGHT := "--reglages-legers"

static var current: Node
# Les essais lancés par --script n'en écrivent pas ; tests/plantage_test.gd, si.
static var forced := false
# Lu avant qu'une instance ne change APPDATA : le journal du moteur reste où il était au départ.
static var log_folder := ProjectSettings.globalize_path(str(ProjectSettings.get_setting("debug/file_logging/log_path"))).get_base_dir()
static var began := Time.get_unix_time_from_system() - Time.get_ticks_msec() / 1000.0

var folder := ""
var _file: FileAccess
var _at := 0
var _now := {}

# Le même partout : dans le signe, dans le journal et dans la liste des rapports.
static func mark() -> String:
	return "%d-%d" % [OS.get_process_id(), int(began)]

# Ce programme joue maintenant avec les données de ce dossier (celui de ses signes). "" : nulle part.
static func follow(place: String) -> void:
	if current != null and current.folder == place:
		return
	if current != null:
		current._end()
	# Lancé depuis l'éditeur (F5), « Arrêter » y coupe le jeu : ce n'est pas un plantage.
	if place.is_empty() or (Files.trying() and not forced) or EngineDebugger.is_active():
		return
	if current == null:
		current = load("res://scripts/diagnostic/crash_sign.gd").new()
		(Engine.get_main_loop() as SceneTree).root.add_child(current)
		# Une erreur s'écrit tout de suite dans le journal : il est reconnu même si le jeu s'arrête à la seconde d'après.
		printerr("[OrbMeka] partie %s" % mark())
	current._begin(place)

# app.gd et world.gd le disent ; sans signe, rien.
static func say(what: String, world := "") -> void:
	if current != null:
		current._now.ouvert = what
		current._now.monde = world.left(60)
		# Un autre monde : l'enregistrement du précédent ne le concerne pas.
		if not world.is_empty():
			current._now.enregistre = 0
		current._write()

static func saved() -> void:
	if current != null:
		current._now.enregistre = int(Time.get_unix_time_from_system())
		current._write()

# Le jeu se ferme exprès sans passer par la sortie normale.
static func finish() -> void:
	if current != null:
		current._end()

func _init() -> void:
	name = "CrashSign"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_now = {"ouvert": "les menus", "monde": "", "enregistre": 0}
	var timer := Timer.new()
	timer.wait_time = EVERY
	timer.autostart = true
	timer.ignore_time_scale = true
	timer.timeout.connect(_write)
	add_child(timer)

func _exit_tree() -> void:
	_end()
	if current == self:
		current = null

func _begin(place: String) -> void:
	folder = place
	# Fini ailleurs (une autre instance, un dossier renommé) : ici, la partie continue.
	_now.erase("fini")
	var path := place.path_join("%s-%d.txt" % [NAME, OS.get_process_id()])
	# Un ancien programme arrêté d'un coup avait le même numéro : son signe d'abord mis de côté, jamais écrasé.
	if FileAccess.file_exists(path):
		DirAccess.rename_absolute(path, place.path_join("%s-%d-%d.txt" % [LEFT, OS.get_process_id(), FileAccess.get_modified_time(path)]))
	_file = Files.hold(place, NAME)
	if _file == null:
		return
	var card := RenderingServer.get_video_adapter_name()
	_file.store_line(JSON.stringify({"partie": mark(), "programme": OS.get_process_id(), "debut": int(began), "version": str(ProjectSettings.get_setting("application/config/version")),
		"carte": card, "dessin": "%s %s" % [RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_video_adapter_api_version()], "memoire": OS.get_memory_info().physical,
		"systeme": "%s %s" % [OS.get_name(), OS.get_version_alias()], "processeur": OS.get_processor_name(), "leger": LIGHT in OS.get_cmdline_user_args(), "journal": log_folder}))
	_at = _file.get_position()
	_write()

func _write() -> void:
	if _file == null or not _file.is_open():
		return
	_now.vu = int(Time.get_unix_time_from_system())
	var memory := OS.get_memory_info()
	_now.libre = memory.available if memory.free <= 0 else memory.free
	var bytes := JSON.stringify(_now).to_utf8_buffer()
	var spaces := PackedByteArray()
	spaces.resize(maxi(LINE - bytes.size(), 0))
	spaces.fill(32)
	_file.seek(_at)
	_file.store_buffer(bytes + spaces)
	_file.flush()

# « fini » d'abord : même si Windows empêche d'effacer le signe, ce n'est pas un plantage.
func _end() -> void:
	if _file != null and _file.is_open():
		_now.fini = true
		_write()
		Files.release(_file)
	_file = null
	folder = ""
