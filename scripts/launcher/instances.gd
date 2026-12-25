extends RefCounted
# Instances (0.1.3.3, #442, demande de l'utilisateur) : chacune a sa version du jeu et ses propres données (mondes, réglages). Une
# ancienne version ne voit que les mondes de son instance. Windows seulement.
# - le jeu principal : le dossier de données habituel (…/app_userdata/OrbMeka), jamais déplacé ; son chemin ici est "" ;
# - les autres, à côté, dans « OrbMeka-versions/OrbMeka-instances-1 » (FOLDER) : de vrais dossiers et sous-dossiers, autant qu'on veut. Un dossier qui contient
#   instance.json est une instance ; sans lui, c'est un simple dossier. Son nom est celui du dossier (« nom - version ») : on peut le
#   renommer, le déplacer ou le copier dans l'explorateur. Mondes et réglages sont directement dedans ; le jeu, lui, y entre par un lien
#   (address : le moteur cherche toujours ses données dans Godot/app_userdata/OrbMeka) ;
# - à partir de la 0.1.3.5 (#445), chacune a son launcher : ses versions du jeu (versions_of), sa bibliothèque et sa note du retour (launcher.gd : home,
#   notes). Une version déjà sur ce PC y est reprise sans rien télécharger (sources).
# Une instance dans la version ouverte : le programme passe dans ses données (APPDATA), sans se relancer. Une autre version : ce
# programme-ci n'ouvre jamais ses mondes (il les rangerait à sa façon) ; il lance l'autre avec ses données.
# - à partir de la 0.1.3.4 (#441), ses mondes sont dans de vrais dossiers (world_folders.gd) ; une version plus ancienne les cherche dans trois
#   listes : ils changent de place avec elle, avant de la lancer (arrange_worlds).
# Rien du jeu ici : l'écran de départ le lit avant tout le reste.
const Launcher = preload("res://scripts/menus/launcher.gd")
const SettingsFiles = preload("res://scripts/menus/settings_files.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
# Ce qui range les mondes : du jeu, donc lu seulement au moment utile.
const ARRANGER := "res://scripts/world/world_layout.gd"
const NOTE := "instance.json"
# Numéro du rangement d'une instance, gardé dans instance.json (« rangement », demande de l'utilisateur) : ce qui est où, dans son
# dossier. Le rangement change dans une version future : un numéro de plus ici, donc un nouveau dossier à côté (FOLDER) ; y copier les
# instances du numéro d'avant, adaptées. Un ancien launcher ne voit jamais celles d'après ; une instance déplacée à la main, d'un numéro
# plus grand, est montrée mais il n'y touche pas.
# 1 : instance.json (version, creation, rangement), et à côté les données du jeu (worlds.json, mondes, parametres…). La 0.1.3.5 y ajoute
# versions-du-jeu/ et deux mots dans instance.json : les launchers d'avant les laissent tranquilles (tools/essais_versions, partie 3).
const LAYOUT := 1
# Le numéro du launcher lui-même (demande de l'utilisateur) : à part de la version du jeu, un de plus à chaque version qui change son
# organisation (pages, boutons, ce qu'il garde). 1 : la 0.1.3.3. 2 : la 0.1.3.5, un launcher par instance.
const LAUNCHER := 2
# Dans instance.json : le launcher qui l'a ouverte en dernier.
const LAUNCHER_KEY := "launcher"
# Dans une instance : une version du jeu par dossier.
const VERSIONS := "versions-du-jeu"
# Dans instance.json, la case « Autoriser les anciennes versions du jeu » (0.1.3.5, choix de l'utilisateur) : plus anciennes que Launcher.KNOWS_ITS_PLACE.
const OLD_KEY := "anciennes_versions"
const COPYING_KEY := "copie_en_cours"
# Un dossier par numéro de rangement (demande de l'utilisateur).
const FOLDER := "OrbMeka-versions/OrbMeka-instances-%d" % LAYOUT
# Les paramètres du bureau et de ses applications (0.1.3.3, demande de l'utilisateur) : un dossier chacun, vides pour l'instant. Les mêmes
# pour toutes les instances, et pour tous les rangements (FOLDER). Ceux du jeu restent dans le dossier parametres de ses données.
const OWN_SETTINGS := "OrbMeka-versions/OrbMeka-parametres"
const OWN_FOLDERS := {"start": "bureau", "instances": "instances", "launcher": "launcher", "crash": "rapport-de-plantage"}
# Dans FOLDER : l'instance choisie, et ce qui a été joué dans le jeu principal.
const CHOICE := "derniere-instance-ouverte.json"
# Son nom pendant les essais de la 0.1.3.3 : trop proche d'instance.json.
const OLD_CHOICE := "instances.json"
const MAIN := "Jeu principal"
# Où le moteur range ses données, à partir d'APPDATA : toutes les versions du jeu, même les anciennes.
const TAIL := "Godot/app_userdata/OrbMeka"
const MAX_NAME := 32
# Le moteur ne voit plus ce que contient un dossier dont l'adresse dépasse 252 lettres (mesuré, sans le réglage « chemins longs » de
# Windows) ; dans une instance, il en faut jusqu'à 118 (monde au nom le plus long, et sa copie). Son lien, lui, a toujours une adresse
# courte. MOST : au-delà, le launcher lui-même ne lirait plus les listes de ses mondes.
const MOST := 228
# Dans launcher/ : un dossier par instance ouverte, avec dedans TAIL, dont le dernier dossier est un lien vers elle.
const LINKS := "liens"
# Posé dans le dossier du jeu principal (demande de l'utilisateur), pour qui la trouve dans l'explorateur, à côté de FOLDER.
const WARNING := "NE PAS SUPPRIMER.txt"
const WARNING_TEXT := """NE PAS SUPPRIMER CE DOSSIER

C'est le jeu principal d'OrbMeka : tes mondes, tes réglages et les versions installées sont ici.

Ce n'est pas une instance. Son nom et sa place ne peuvent pas changer : toutes les versions du jeu, même les anciennes, le cherchent ici.
C'est pour ça qu'il n'est pas rangé avec les autres.

Les instances sont à côté, dans le dossier « OrbMeka-versions ».
"""
# Donnés au programme lancé : où sont les données communes, et l'instance où il est.
const GIVEN_COMMON := "ORBMEKA_COMMUN"
const GIVEN_INSTANCE := "ORBMEKA_INSTANCE"
const PLAY := "--jouer"

# Dossier de données du jeu principal ; vide : pas d'instances (Web, autres systèmes, essais).
static var common := ""
static var root := ""
# L'instance choisie, et celle dont ce programme lit les données (user://) : la même, ou le jeu principal si elle a une autre version.
static var chosen := ""
static var here := ""
# Ce que l'écran de départ doit ouvrir une fois refait dans une autre instance.
static var after := ""
static var last_error := ""
# À dire sur la page Instances à sa prochaine ouverture (l'écran de départ a pu être refait entre-temps).
static var news := ""

static func on() -> bool:
	return not common.is_empty()

# Au tout début, avant de lire le moindre réglage. Les essais donnent « common » et « root » eux-mêmes, ou changent Launcher.root.
static func begin() -> void:
	if on() or not Launcher.supported() or Launcher.root != "user://launcher":
		return
	var data := OS.get_user_data_dir()
	var given := OS.get_environment(GIVEN_COMMON).replace("\\", "/")
	var instance := OS.get_environment(GIVEN_INSTANCE).replace("\\", "/")
	OS.unset_environment(GIVEN_COMMON)
	OS.unset_environment(GIVEN_INSTANCE)
	var launched := not given.is_empty() and DirAccess.dir_exists_absolute(given)
	common = given if launched else data
	root = common.get_base_dir().path_join(FOLDER)
	Launcher.root = common.path_join("launcher")
	Launcher.sources = sources
	if launched and data_of(instance, true) == data:
		if not opens_here(instance):
			# Ouvert par une version du jeu d'avant les instances, qui joue encore là (son bouton « Jouer ») : ses mondes ne sont pas rangés pour ce
			# programme. Il reste dans le jeu principal, et demande.
			OS.set_environment("APPDATA", home_of("").replace("/", "\\"))
			if _enter(instance):
				after = OWN
			return
		chosen = instance
		_stay_in(instance)
		_note_return()
		_tidy_settings()
		return
	if launched:
		# Les données ne sont pas celles annoncées : on reste dans celles où l'on est, comme un programme lancé tout seul.
		common = data
		root = common.get_base_dir().path_join(FOLDER)
		Launcher.root = common.path_join("launcher")
	_leave_warning()
	_make_own_folders()
	_sweep()
	_rename_choice()
	if _begin_at_home():
		return
	var wanted := str(_read(root.path_join(CHOICE)).get("choisie", ""))
	if not wanted.is_empty() and is_instance(root.path_join(wanted)):
		_enter(root.path_join(wanted))

# Au départ : entrer dans cette instance. Faux : impossible (ouverte dans une autre fenêtre…), et c'est dit, jamais le jeu principal en silence.
static func _enter(path: String) -> bool:
	choose(path)
	if last_error.is_empty():
		return true
	news = last_error + " Tu es dans le jeu principal."
	after = "instances"
	return false

# L'instance où ce programme est rangé (…/<instance>/versions-du-jeu/<version>/OrbMeka.exe) ; "" : ailleurs.
static func home_of_program(program := OS.get_executable_path()) -> String:
	var place := program.replace("\\", "/").simplify_path().get_base_dir().get_base_dir()
	var path := place.get_base_dir()
	if place.get_file().to_lower() != VERSIONS or not is_instance(path):
		return ""
	# Par son lien (épinglé à la barre des tâches pendant qu'il jouait) : l'instance au bout, sinon elle s'appellerait « OrbMeka ».
	var links := common.path_join("launcher").path_join(LINKS) + "/"
	if path.to_lower().begins_with(links.to_lower()):
		var id := path.substr(links.length()).get_slice("/", 0).to_lower()
		for entry: Dictionary in scan():
			if not entry.folder and entry.path.md5_text().left(8) == id:
				return entry.path
		return ""
	# Windows ne fait pas de différence entre majuscules et minuscules ; les chemins comparés ici, si.
	return root + path.substr(root.length()) if (path + "/").to_lower().begins_with((root + "/").to_lower()) else path

# Ouvert d'un double-clic depuis son instance (0.1.3.5, #445) : jamais les mondes d'une autre, ni ceux du jeu principal sans le dire.
static func _begin_at_home() -> bool:
	var mine := home_of_program()
	if mine.is_empty():
		return false
	if _enter(mine) and not opens_here(mine):
		after = OWN
	return true

# Ce que l'écran de départ doit ouvrir (after) : demander si l'instance passe à la version de ce programme.
const OWN := "own"

# Le dossier des paramètres d'une application du bureau (« start » : le bureau).
static func own_settings(id: String) -> String:
	return common.get_base_dir().path_join(OWN_SETTINGS).path_join(OWN_FOLDERS[id])

static func _make_own_folders() -> void:
	for id: String in OWN_FOLDERS:
		DirAccess.make_dir_recursive_absolute(own_settings(id))

static func _rename_choice() -> void:
	if FileAccess.file_exists(root.path_join(OLD_CHOICE)) and not FileAccess.file_exists(root.path_join(CHOICE)):
		DirAccess.rename_absolute(root.path_join(OLD_CHOICE), root.path_join(CHOICE))

static func _leave_warning() -> void:
	var path := common.path_join(WARNING)
	var words := WARNING_TEXT.replace("\n", "\r\n")
	if not FileAccess.file_exists(path) or FileAccess.get_file_as_string(path) != words:
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file != null:
			file.store_string(words)

# --- Lire ---

# Arrêté pendant qu'il s'écrivait : celui d'à côté, écrit en entier, reprend sa place.
static func _read(path: String) -> Dictionary:
	return Folders.read(path)

# D'abord à côté, puis à sa place : jamais un fichier à moitié écrit.
static func _write(path: String, data: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	var text := JSON.stringify(data, "\t")
	file.store_string(text)
	file.close()
	if not FileAccess.get_size(path + ".tmp") in [-1, text.to_utf8_buffer().size()]:
		DirAccess.remove_absolute(path + ".tmp")
		return false
	return Folders.Files.replace(path + ".tmp", path)

static func is_instance(path: String) -> bool:
	return not path.is_empty() and (FileAccess.file_exists(path.path_join(NOTE)) or not _read(path.path_join(NOTE)).is_empty())

static func layout_of(path: String) -> int:
	var layout: Variant = _read(path.path_join(NOTE)).get("rangement", 1)
	return int(layout) if layout is float or layout is int else 1

# Vrai (et last_error) : déplacée, renommée ou supprimée dans l'explorateur entre-temps. Y écrire referait un dossier vide à sa place.
static func gone(path: String) -> bool:
	if path.is_empty() or is_instance(path):
		return false
	last_error = "« %s » n'est plus à sa place : déplacée ou supprimée dans l'explorateur ?" % path.get_file()
	return true

# Vrai (et last_error) : rangée par un launcher plus récent.
static func too_new(path: String) -> bool:
	if not is_instance(path) or layout_of(path) <= LAYOUT:
		return false
	last_error = "« %s » a été rangée par une version plus récente du launcher : l'ouvrir avec elle." % name_of(path)
	return true

static var _with_version := RegEx.create_from_string("^(.+) - (\\d+(?:\\.\\d+){1,5})$")

# Le nom du dossier, sans la version du jeu que les launchers d'avant la 0.1.3.5 y ajoutaient.
static func name_of(path: String) -> String:
	if path.is_empty():
		return MAIN
	var found := _with_version.search(path.get_file()) if is_instance(path) else null
	return found.get_string(1) if found != null and found.get_string(2) == version_of(path) else path.get_file()

# Celle de instance.json ; illisible : celle du nom du dossier (avant la 0.1.3.5), sinon la dernière jouée ici, sinon celle de
# ce programme.
static func version_of(path: String) -> String:
	if path.is_empty():
		return main_version()
	var version := str(_read(path.path_join(NOTE)).get("version", ""))
	if Launcher.valid_version(version):
		return version
	var found := _with_version.search(path.get_file())
	# « Course - 2.0 » : un nom choisi par le joueur, pas une version du jeu.
	if found != null and found.get_string(2).count(".") >= 2:
		return found.get_string(2)
	var played := Launcher.played(path.path_join("launcher/versions-jouees.json")).filter(Launcher.valid_version)
	return Launcher.current_version() if played.is_empty() else played[-1]

# Le numéro du launcher qui l'a ouverte en dernier.
static func launcher_of(path: String) -> int:
	var number: Variant = _read(path.path_join(NOTE)).get(LAUNCHER_KEY, 1) if not path.is_empty() else LAUNCHER
	return int(number) if number is float or number is int else 1

# Les deux d'un coup, pour sa ligne (launcher_instances.gd) : [rangement, launcher], instance.json lu une seule fois.
# Puis si une copie de mondes n'y est pas allée au bout.
static func numbers_of(path: String) -> Array:
	var note := _read(path.path_join(NOTE))
	return [note.get("rangement", 1), note.get(LAUNCHER_KEY, 1)].map(func(number: Variant) -> int: return int(number) if number is float or number is int else 1) + [note.get(COPYING_KEY) is bool and note[COPYING_KEY]]

# Des mondes y arrivent (launcher_page.gd : send_worlds) ; fenêtre fermée en route : sa ligne le dit, jusqu'à la prochaine copie finie.
static func note_copying(path: String, on_now: bool) -> void:
	if not path.is_empty():
		_note(path, {COPYING_KEY: on_now})

# --- Ses versions du jeu (0.1.3.5, #445) ---

# Leur dossier, par son lien : au bout d'une longue adresse, Windows ne lancerait pas le programme. Jeu principal : celui de toujours.
static func versions_of(path: String) -> String:
	if path.is_empty():
		return Launcher.root
	var data := data_of(path, true)
	return "" if data.is_empty() else data.path_join(VERSIONS)

# Où cette version est déjà sur ce PC : [[fichiers, le programme d'abord]…]. Le jeu principal, les instances, puis ce programme-ci (posé n'importe où :
# seulement ses fichiers à lui).
static func sources(version: String) -> Array:
	var result := []
	if not on() or not Launcher.valid_version(version):
		return result
	for place: String in _places():
		var folder := ProjectSettings.globalize_path(place.path_join(version))
		var program := Launcher._program_in(folder)
		if not program.is_empty():
			result.append([program] + Array(DirAccess.get_files_at(folder)).map(func(file: String) -> String: return folder.path_join(file)).filter(func(file: String) -> bool: return file != program))
	if version == Launcher.current_version() and OS.has_feature("template"):
		var program := OS.get_executable_path()
		result.append([program] + ["LICENCES.txt", "orbmeka_demarrage.dll"].map(func(file: String) -> String: return program.get_base_dir().path_join(file)).filter(func(file: String) -> bool: return FileAccess.file_exists(file)))
	return result

# Seulement les chemins : aucun instance.json lu.
static func _places() -> Array:
	var result := [Launcher.root]
	var left := [root] if DirAccess.dir_exists_absolute(root) else []
	while not left.is_empty():
		var place: String = left.pop_front()
		if place != root and is_instance(place):
			result.append(place.path_join(VERSIONS))
			continue
		for name in DirAccess.get_directories_at(place):
			if not name.begins_with("."):
				left.append(place.path_join(name))
	return result

# Toutes les versions du jeu sur ce PC, où qu'elles soient : {version: true}. Une seule lecture pour toute la liste du launcher.
static func versions_on_pc() -> Dictionary:
	var result := {}
	if on():
		for place: String in _places():
			for name in DirAccess.get_directories_at(place) if DirAccess.dir_exists_absolute(place) else PackedStringArray():
				if not result.has(name) and Launcher.valid_version(name) and not Launcher._program_in(place.path_join(name)).is_empty():
					result[name] = true
		if OS.has_feature("template"):
			result[Launcher.current_version()] = true
	return result

# La case « Autoriser les anciennes versions du jeu ». Jamais cochée ni décochée : oui si elle est déjà dans une ancienne version, elle continue de marcher.
static func allows_old(path: String) -> bool:
	if path.is_empty():
		return true
	var kept: Variant = _read(path.path_join(NOTE)).get(OLD_KEY)
	return kept if kept is bool else not Launcher.knows_its_place(version_of(path))

static func allow_old(path: String, on_now: bool) -> bool:
	return _note(path, {OLD_KEY: on_now})

static func _note(path: String, values: Dictionary) -> bool:
	last_error = ""
	if gone(path) or too_new(path):
		return false
	var note := _read(path.path_join(NOTE))
	if note.is_empty():
		# Abîmée : sa version vient alors du nom de son dossier.
		note = {"version": version_of(path), "rangement": LAYOUT}
	if values.keys().all(func(key: String) -> bool: return note.get(key) == values[key]):
		return true
	note.merge(values, true)
	if _write(path.path_join(NOTE), note):
		return true
	last_error = "Impossible d'écrire dans le dossier de l'instance."
	return false

# Jeu principal : la dernière version jouée, sauf si on vient d'ouvrir un programme plus récent.
static func main_version() -> String:
	var kept := _read(root.path_join(CHOICE))
	var played := str(kept.get("jouee", ""))
	var program := str(kept.get("programme", ""))
	if not Launcher.valid_version(played) or not Launcher.valid_version(program) or Launcher.older(program, Launcher.current_version()):
		return Launcher.current_version()
	return played

# Une version vient d'être jouée dans l'instance choisie.
static func note_played(version: String) -> void:
	if on() and chosen.is_empty():
		_keep({"jouee": version, "programme": Launcher.current_version()})

static func _keep(values: Dictionary) -> void:
	var kept := _read(root.path_join(CHOICE))
	kept.merge(values, true)
	_write(root.path_join(CHOICE), kept)

# Dossier de données ; by_address : tel que le jeu le voit, par son lien ("" : last_error).
static func data_of(path: String, by_address := false) -> String:
	if path.is_empty():
		return common
	return address(path) if by_address else path

# La liste des mondes d'une instance ; "" (last_error) : on ne peut pas l'ouvrir.
static func index_of(path: String) -> String:
	if gone(path):
		return ""
	if path == here:
		return "user://worlds.json"
	var data := data_of(path, true)
	return "" if data.is_empty() else data.path_join("worlds.json")

# Les dossiers où ranger, avec leur chemin écrit ; except : lui-même et ce qu'il contient n'en sont pas.
static func folders(except := "") -> Array:
	return scan().filter(func(entry: Dictionary) -> bool:
		return entry.folder and (except.is_empty() or not (entry.path + "/").begins_with(except + "/"))).map(func(entry: Dictionary) -> Dictionary:
			return {"path": entry.path, "name": entry.path.trim_prefix(root + "/").replace("/", " › ")})

# Tout ce qui est rangé, dans l'ordre de l'écran (dossiers d'abord, par nom) : [{"path", "name", "depth", "folder", "version", "count"}].
# closed : dossiers repliés {chemin: true}.
static func scan(closed := {}) -> Array:
	var result := []
	if on() and DirAccess.dir_exists_absolute(root):
		_scan(root, 0, closed, result)
	return result

static func _scan(place: String, depth: int, closed: Dictionary, result: Array) -> int:
	var folders := []
	var instances := []
	for name in DirAccess.get_directories_at(place):
		if not name.begins_with("."):
			(instances if is_instance(place.path_join(name)) else folders).append(name)
	for list: Array in [folders, instances]:
		list.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	var count := instances.size()
	for name: String in folders:
		var path := place.path_join(name)
		var entry := {"path": path, "name": name, "depth": depth, "folder": true, "version": "", "count": 0}
		var at := result.size()
		result.append(entry)
		entry.count = _scan(path, depth + 1, closed, result)
		if closed.has(path):
			result.resize(at + 1)
		count += entry.count
	for name: String in instances:
		var path := place.path_join(name)
		result.append({"path": path, "name": name_of(path), "depth": depth, "folder": false, "version": version_of(path), "count": 0})
	return count

# Le dossier de toutes les instances, pour l'ouvrir dans l'explorateur ; fait s'il n'y en a pas encore.
static func root_folder() -> String:
	DirAccess.make_dir_recursive_absolute(root)
	return root

# --- Choisir ---

# Dans la version de ce programme ? Alors seulement il ouvre ses mondes et ses réglages.
static func opens_here(path := chosen) -> bool:
	return not on() or path.is_empty() or version_of(path) == Launcher.current_version()

# Une instance d'une autre version : ce programme reste dans les données du jeu principal. Vrai : il lit maintenant d'autres
# données, l'écran de départ doit être refait. Impossible (last_error) : rien ne change.
static func choose(path: String) -> bool:
	last_error = ""
	if gone(path) or too_new(path) or (not path.is_empty() and address(path).is_empty()):
		return false
	var next := path if opens_here(path) else ""
	var moved := next != here
	# Déjà ouverte dans une autre fenêtre : deux programmes écriraient les mêmes mondes, et le dernier effacerait ce que l'autre a fait.
	if moved and held(next):
		return false
	if moved:
		var before := here
		_stay_in(next)
		if not next.is_empty() and Folders.Files.held(data_of(next, true).path_join("launcher"), Folders.TURN_FILE):
			_stay_in(before)
			last_error = BEING_ARRANGED % name_of(next)
			return false
		prepare_folders(data_of(next, true))
		OS.set_environment("APPDATA", home_of(next).replace("/", "\\"))
		_tidy_settings()
	_choose(path)
	return moved

# Ce programme lit les données de cette instance ("" : le jeu principal), et y garde un fichier ouvert : aucune autre fenêtre, ni l'explorateur, ne peut la
# renommer, la déplacer ou la jeter. Sinon son lien ne mène plus nulle part, et un monde créé ensuite irait dans un faux dossier à la place du lien.
static var _open_file: FileAccess

static func _stay_in(path: String) -> void:
	Folders.Files.release(_open_file)
	_open_file = null
	here = path
	if not path.is_empty():
		_open_file = Folders.Files.hold(data_of(path, true).path_join("launcher"), Folders.OPEN_FILE)

# Vrai (et last_error) : ouverte dans une autre fenêtre, même sans partie.
static func held(path: String) -> bool:
	if path.is_empty() or not is_instance(path) or not Folders.Files.held(data_of(path, true).path_join("launcher"), Folders.OPEN_FILE):
		return false
	last_error = OPEN_ELSEWHERE % name_of(path)
	return true

const OPEN_ELSEWHERE := "« %s » est encore ouverte dans une autre fenêtre du jeu : la fermer d'abord."

const BEING_ARRANGED := "Les mondes de « %s » sont en train d'être rangés par un autre programme : réessayer dans un instant."

# L'instance où l'on vient d'entrer, avant d'y lire le moindre réglage : rangée par thème (faite avant ce rangement, ou à la main).
static func _tidy_settings() -> void:
	if not here.is_empty():
		SettingsFiles.arrange(data_of(here, true).path_join("parametres"), true)

# Les instances rangées qui ont cette version : [chemins].
static func with_version(version: String) -> Array:
	return scan().filter(func(entry: Dictionary) -> bool: return not entry.folder and entry.version == version).map(func(entry: Dictionary) -> String: return entry.path)

# Les trois listes de mondes d'avant la 0.1.3.4, et le dossier de chacune.
const LISTS := {"worlds.json": "mondes", "mondes-securises.json": "mondes-securises", "mondes-versions.json": "mondes-versions"}

# Combien de mondes, sans rien lire du jeu.
static func count_worlds(path: String) -> int:
	return worlds_in(path).count

# Les mondes d'une instance (0.1.3.4, #441) : {"count", "inside": ceux rangés dans un dossier, "guarded": dans un dossier protégé, "unsure"}. Ceux de ses
# dossiers et ceux de ses listes, une fois chacun (par identifiant) : rangée, à moitié rangée ou abîmée, elle n'est jamais annoncée vide.
# unsure : aucun trouvé, mais il y en a peut-être (liste illisible, dossiers trop profonds, rangement d'un launcher plus récent).
static func worlds_in(path: String) -> Dictionary:
	return worlds_at(path, data_of(path, true))

# data : son adresse courte, donnée par data_of ; ne fait que lire, aussi dans un fil.
static func worlds_at(path: String, data: String) -> Dictionary:
	var result := {"count": 0, "inside": 0, "guarded": 0, "unsure": false}
	if path.is_empty():
		# Le jeu principal : ses listes, comme toujours.
		for file: String in LISTS:
			var worlds: Variant = _read(common.path_join(file)).get("worlds")
			result.count += worlds.size() if worlds is Array else 0
		return result
	# Par son lien : au bout d'une longue adresse, le moteur croirait ses dossiers vides.
	if data.is_empty():
		data = path
	var found := {}
	for file: String in LISTS:
		var rows: Variant = _read(data.path_join(file)).get("worlds")
		result.unsure = result.unsure or (FileAccess.file_exists(data.path_join(file)) and not rows is Array)
		# Les dossiers de ses lignes : un monde abîmé, sans identifiant lisible, n'est pas compté deux fois.
		var listed := {}
		for row: Variant in rows if rows is Array else []:
			# Un simple nom (write_names) : ce monde est compté dans son dossier.
			if row is String:
				result.unsure = true
				continue
			var id := str(row.get("id", "")) if row is Dictionary else ""
			found[id if not id.is_empty() else "%s %d" % [file, found.size()]] = true
			if row is Dictionary:
				listed[str(row.get("folder", id)).to_lower()] = true
		for each: Dictionary in _world_folders(data, LISTS[file], result):
			if not each.id.is_empty():
				found[each.id] = true
			elif not listed.has(each.path.to_lower()):
				found[LISTS[file].path_join(each.path)] = true
	result.count = found.size()
	result.unsure = result.count == 0 and (result.unsure or layout_of(path) > LAYOUT)
	return result

# Au moins un ? Ses listes le disent presque toujours, sans regarder ses dossiers.
static func has_worlds(path: String) -> bool:
	return LISTS.keys().any(func(file: String) -> bool:
		var rows: Variant = _read(data_of(path).path_join(file)).get("worlds")
		return rows is Array and not rows.is_empty()) or count_worlds(path) > 0

# [{"path", "id": "" s'il ne se lit pas}] ; mondes/ : tous ses dossiers ; à côté, les deux autres listes n'ont que des mondes.
static func _world_folders(data: String, root_name: String, result: Dictionary) -> Array:
	if root_name == Folders.WORLDS:
		var seen := Folders.scan(data)
		var guards := {}
		for folder: Dictionary in seen.folders:
			guards[folder.path] = folder.guard or guards.get(Folders.parent_of(folder.path), false)
			result.unsure = result.unsure or folder.deep
		for world: Dictionary in seen.worlds:
			result.inside += 0 if world.inside.is_empty() else 1
			result.guarded += 1 if guards.get(world.inside, false) else 0
		return seen.worlds.map(func(world: Dictionary) -> Dictionary: return {"path": world.path, "id": str(world.base.get("id", ""))})
	var place := data.path_join(root_name)
	if not DirAccess.dir_exists_absolute(place):
		return []
	return Array(DirAccess.get_directories_at(place)).filter(func(name: String) -> bool:
		return not name.begins_with(".") and FileAccess.file_exists(place.path_join(name).path_join(Folders.BASE))).map(func(name: String) -> Dictionary:
			return {"path": name, "id": str(_read(place.path_join(name).path_join(Folders.BASE)).get("id", ""))})

# --- Les mondes, là où une version du jeu les cherche (0.1.3.4, #441) ---

# Ses mondes vont dans de vrais dossiers : noté avant d'en mettre un (Folders.once), même si le jeu ne l'a encore jamais ouverte. Sinon une version plus
# ancienne serait lancée dessus sans les remettre dans ses listes.
static func mark(path: String) -> void:
	if not path.is_empty() and Folders.knows(version_of(path)) and not too_new(path):
		var data := data_of(path, true)
		if not data.is_empty() and not Folders.once(data):
			Folders.set_property(data, "", {})

# Ce qui vient d'être rangé, pour ne pas tout relire juste après : [chemin, version].
static var _arranged := []

# Rien à ranger avant de lancer cette version ? Le jeu principal ne change jamais.
static func worlds_settled(path: String, version: String) -> bool:
	if path.is_empty():
		return true
	var index := index_of(path)
	if index.is_empty():
		return false
	var data := index.get_base_dir()
	if Folders.knows(version):
		return not Folders.unsettled(data)
	return not Folders.once(data) or load(ARRANGER).settled(data, version)

# Range les mondes de cette instance pour cette version ; long : dans un fil. Faux (last_error) : rien n'est perdu, le suivant reprend.
static func arrange_worlds(path: String, version: String) -> bool:
	last_error = ""
	_arranged = []
	if path.is_empty():
		return true
	if too_new(path):
		return false
	var index := index_of(path)
	if index.is_empty():
		return false
	var arranger: GDScript = load(ARRANGER)
	if not arranger.arrange(index.get_base_dir(), version):
		last_error = arranger.last_error
		return false
	_arranged = [path, version]
	return true

# Jamais une version sur des mondes rangés pour une autre : elle les croirait partis, ou les recommencerait vides. Normalement déjà fait, dans un fil
# (launcher_page.gd). Faux : last_error.
static func _ready_for(path: String, version: String) -> bool:
	var done := _arranged == [path, version]
	_arranged = []
	return done or worlds_settled(path, version) or arrange_worlds(path, version)

static func _choose(path: String) -> void:
	chosen = path
	_note_return()
	if not path.is_empty() and launcher_of(path) < LAUNCHER:
		_note(path, {LAUNCHER_KEY: LAUNCHER})
	_keep({"choisie": path.trim_prefix(root + "/")})

# Le launcher est celui de l'instance choisie : sa note du retour et sa bibliothèque, ses versions du jeu.
static func _note_return() -> void:
	Launcher.notes = "" if chosen.is_empty() else data_of(chosen, true).path_join("launcher")
	Launcher.home = "" if chosen.is_empty() else versions_of(chosen)

# Les effets préparés par la carte graphique (shader_cache) : ceux du jeu principal, partagés par un lien. Rien à refaire ni à garder en
# double, et surtout : un départ sans aucun effet préparé arrête parfois le moteur d'un coup (mesuré, instances ou pas, 0.1.2.6 comprise).
# Le moteur crée ces dossiers une seule fois, à son départ : ils doivent exister avant que ce programme ne change de données.
static func prepare_folders(data: String) -> void:
	var shared := common.path_join("shader_cache")
	var place := data.path_join("shader_cache")
	if data != common and (not DirAccess.dir_exists_absolute(place) or DirAccess.get_directories_at(place).is_empty()):
		DirAccess.make_dir_recursive_absolute(shared)
		DirAccess.make_dir_recursive_absolute(data)
		# Seulement un dossier vide, ou un lien qui ne mène plus nulle part.
		DirAccess.remove_absolute(place)
		_link(place, shared)
	_make_same_folders(OS.get_user_data_dir().path_join("shader_cache"), data.path_join("shader_cache"))
	DirAccess.make_dir_recursive_absolute(data.path_join("vulkan"))

static func _make_same_folders(from: String, to: String) -> void:
	DirAccess.make_dir_recursive_absolute(to)
	if DirAccess.dir_exists_absolute(from):
		for name in DirAccess.get_directories_at(from):
			_make_same_folders(from.path_join(name), to.path_join(name))

# Ce que vaut APPDATA pour une instance.
static func home_of(path: String) -> String:
	return data_of(path, true).trim_suffix("/" + TAIL)

# Le lien par où le jeu ouvre une instance ; "" en cas d'échec. Le nom de son dossier vient du chemin : il mène toujours au même endroit.
static func address(path: String) -> String:
	var link := common.path_join("launcher").path_join(LINKS).path_join(path.md5_text().left(8)).path_join(TAIL)
	if is_instance(link):
		return link
	DirAccess.make_dir_recursive_absolute(link.get_base_dir())
	# Reste d'une instance partie ailleurs : seul le lien est enlevé (jamais ce qu'il y a derrière).
	DirAccess.remove_absolute(link)
	_set_aside(link)
	_link(link, path)
	if is_instance(link):
		return link
	last_error = "Windows n'a pas pu préparer « %s » : le disque de tes données accepte-t-il les liens ?" % name_of(path)
	return ""

# Un vrai dossier à la place d'un lien : la 0.1.3.3 pouvait y créer un monde, avec deux fenêtres ouvertes. Jamais effacé : mis où le joueur peut le
# retrouver, et dit sur la page Instances.
const ASIDE := "OrbMeka-a-retrouver"

static func _set_aside(link: String) -> void:
	if not DirAccess.dir_exists_absolute(link):
		return
	var kept := root.get_base_dir().path_join(ASIDE).path_join(Time.get_datetime_string_from_system().replace(":", "-"))
	DirAccess.make_dir_recursive_absolute(kept.get_base_dir())
	if DirAccess.rename_absolute(link, kept) == OK:
		news = "Des mondes enregistrés au mauvais endroit par une ancienne version du jeu ont été retrouvés. Rien n'est effacé : ils sont dans « %s »." % kept.trim_prefix(common.get_base_dir() + "/")

# Les liens des instances parties ailleurs s'en vont, avec leurs dossiers vides ; jamais ce qu'il y a derrière un lien.
static func _sweep() -> void:
	var place := common.path_join("launcher").path_join(LINKS)
	if not DirAccess.dir_exists_absolute(place):
		return
	for name in DirAccess.get_directories_at(place):
		var path := place.path_join(name).path_join(TAIL)
		if is_instance(path):
			continue
		DirAccess.remove_absolute(path)
		if DirAccess.dir_exists_absolute(path) and not (DirAccess.get_directories_at(path).is_empty() and DirAccess.get_files_at(path).is_empty()):
			_set_aside(path)
		while path != place:
			DirAccess.remove_absolute(path)
			path = path.get_base_dir()

# Une jonction de Windows, sans droits d'administrateur. Les chemins passent par des variables : un & ou un % dans un nom de dossier
# n'est jamais lu comme une commande.
static func _link(link: String, path: String) -> void:
	if not OS.has_feature("windows"):
		var dir := DirAccess.open(link.get_base_dir())
		if dir != null:
			dir.create_link(path, link)
		return
	OS.set_environment("ORBMEKA_LIEN", "\"%s\"" % link.replace("/", "\\"))
	OS.set_environment("ORBMEKA_BUT", "\"%s\"" % path.replace("/", "\\"))
	OS.execute("cmd.exe", ["/d", "/v:on", "/c", "mklink /J !ORBMEKA_LIEN! !ORBMEKA_BUT!"])
	OS.unset_environment("ORBMEKA_LIEN")
	OS.unset_environment("ORBMEKA_BUT")

# Lance une version dans l'instance choisie ; renvoie son numéro de processus, ou -1.
# engine : options du moteur, pour les essais (sans fenêtre).
static func launch(version: String, engine: Array = []) -> int:
	if not on():
		return Launcher.launch(version, engine)
	last_error = ""
	if gone(chosen):
		return -1
	if not chosen.is_empty() and Folders.Files.held(data_of(chosen, true).path_join("launcher"), Folders.TURN_FILE):
		last_error = BEING_ARRANGED % name_of(chosen)
		return -1
	if not _ready_for(chosen, version):
		return -1
	var home := home_of(chosen)
	if home.is_empty():
		return -1
	if not chosen.is_empty():
		prepare_folders(data_of(chosen, true))
	var before := OS.get_environment("APPDATA")
	OS.set_environment(GIVEN_COMMON, common)
	OS.set_environment(GIVEN_INSTANCE, chosen)
	OS.set_environment("APPDATA", home.replace("/", "\\"))
	var pid := Launcher.launch(version, engine + ["--", PLAY])
	OS.set_environment("APPDATA", before)
	OS.unset_environment(GIVEN_COMMON)
	OS.unset_environment(GIVEN_INSTANCE)
	return pid

# --- Créer, renommer, ranger, supprimer ---

const RESERVED := "^(?i)(con|prn|aux|nul|com\\d|lpt\\d)(\\..*)?$"

# Un nom de dossier que Windows accepte, ou "" (last_error).
static func clean(raw: String) -> String:
	last_error = ""
	var name := raw.strip_edges()
	if name.is_empty() or name.length() > MAX_NAME:
		last_error = "Le nom a de 1 à %d lettres." % MAX_NAME
	elif not name.is_valid_filename() or name.begins_with(".") or name.ends_with(".") or RegEx.create_from_string(RESERVED).search(name) != null:
		last_error = "Ce nom ne va pas pour un dossier : pas de : / \\ ? * \" | % < >, ni de point au début ou à la fin."
	return name if last_error.is_empty() else ""

# Vrai si ce chemin est libre et pas trop long.
static func _free(path: String) -> bool:
	if DirAccess.dir_exists_absolute(path) or FileAccess.file_exists(path):
		last_error = "« %s » existe déjà ici." % path.get_file()
	elif path.length() > MOST:
		last_error = "Trop de dossiers les uns dans les autres : raccourcir un nom."
	return last_error.is_empty()

static func create_folder(parent: String, raw: String) -> String:
	var name := clean(raw)
	var path := (root if parent.is_empty() else parent).path_join(name)
	if name.is_empty() or not _free(path):
		return ""
	if DirAccess.make_dir_recursive_absolute(path) != OK:
		last_error = "Impossible de créer ce dossier."
		return ""
	return path

# D'où copier les réglages d'une nouvelle instance (demande de l'utilisateur) : de nulle part, ils seront neufs.
const FRESH := "neufs"

# Le jeu principal, les instances (celles que ce launcher sait lire), puis des réglages neufs : [{"path", "name"}].
static func settings_sources() -> Array:
	return [{"path": "", "name": MAIN}] + scan().filter(func(entry: Dictionary) -> bool: return not entry.folder and not too_new(entry.path)).map(func(entry: Dictionary) -> Dictionary:
		return {"path": entry.path, "name": entry.name}) + [{"path": FRESH, "name": "Réglages neufs"}]

# Une nouvelle instance, avec une copie des réglages choisis (jamais les mondes : world_copies.gd copie ceux choisis).
static func create(parent: String, raw: String, version: String, settings_from := chosen) -> String:
	var name := clean(raw)
	if name.is_empty() or (settings_from != FRESH and gone(settings_from)):
		return ""
	if not Launcher.valid_version(version):
		last_error = "Numéro de version refusé."
		return ""
	# Son nom seul (0.1.3.5, choix de l'utilisateur ; avant : « nom - version ») : elle peut avoir plusieurs versions du jeu.
	var path := (root if parent.is_empty() else parent).path_join(name)
	if not _free(path):
		return ""
	if not _write(path.path_join(NOTE), {"version": version, "creation": Time.get_datetime_string_from_system(), "rangement": LAYOUT, LAUNCHER_KEY: LAUNCHER, OLD_KEY: not Launcher.knows_its_place(version)}):
		last_error = "Impossible de créer l'instance (place sur le disque ?)."
		return ""
	if address(path).is_empty():
		# Rien n'a encore été mis dedans : elle s'en va, vide.
		DirAccess.remove_absolute(path.path_join(NOTE))
		DirAccess.remove_absolute(path)
		return ""
	mark(path)
	if settings_from == FRESH:
		return path
	var settings := data_of(settings_from, true).path_join("parametres")
	last_error = ""
	var to := data_of(path, true).path_join("parametres")
	DirAccess.make_dir_recursive_absolute(to)
	SettingsFiles.copy(settings, to, SettingsFiles.knows(version))
	return path

# Le dossier change de place ou de nom ; ce qui est choisi ou ouvert dedans suit. Renvoie le nouveau chemin, ou "".
static func _move(path: String, to: String) -> String:
	last_error = ""
	if path == to:
		return path
	# Seulement des majuscules : Windows y voit le même dossier.
	if path.to_lower() != to.to_lower() and not _free(to):
		return ""
	if not _short_enough(path, to):
		last_error = "Trop de dossiers les uns dans les autres : raccourcir un nom."
		return ""
	var inside := not here.is_empty() and (here == path or here.begins_with(path + "/"))
	if inside:
		Folders.Files.release(_open_file)
	if DirAccess.rename_absolute(path, to) != OK:
		if inside:
			_stay_in(here)
		last_error = "« %s » est utilisé par un autre programme : fermer le jeu ou l'explorateur, puis réessayer." % path.get_file()
		if (home_of_program() + "/").begins_with(path + "/"):
			last_error = "OrbMeka est ouvert depuis « %s » : le fermer, puis l'ouvrir depuis le jeu principal pour la renommer ou la déplacer." % path.get_file()
		return ""
	var follows := func(place: String) -> String: return to + place.trim_prefix(path) if place == path or place.begins_with(path + "/") else place
	var next: String = follows.call(chosen)
	var now: String = follows.call(here)
	if now != here:
		if address(now).is_empty():
			DirAccess.rename_absolute(to, path)
			_stay_in(here)
			return ""
		_stay_in(now)
		OS.set_environment("APPDATA", home_of(here).replace("/", "\\"))
	if next != chosen:
		_choose(next)
	_sweep()
	return to

# Un dossier rangé plus profond emmène ses instances : aucune ne doit devenir invisible.
static func _short_enough(path: String, to: String) -> bool:
	if is_instance(path):
		return to.length() <= MOST
	var inside := []
	_scan(path, 0, {}, inside)
	return to.length() <= MOST and inside.all(func(entry: Dictionary) -> bool: return entry.path.length() - path.length() + to.length() <= MOST)

static func rename(path: String, raw: String) -> String:
	return arrange(path, raw, path.get_base_dir())

# parent : "" pour tout en haut.
static func move_to(path: String, parent: String) -> String:
	return arrange(path, name_of(path), parent)

# Nom et place d'un coup : tout change, ou rien. Un nom qui n'a pas changé reste tel quel, même plus long que MAX_NAME (fait dans
# l'explorateur, la question n'en montre que le début).
static func arrange(path: String, raw: String, parent: String) -> String:
	last_error = ""
	var to := root if parent.is_empty() else parent
	if path.is_empty() or to == path or to.begins_with(path + "/") or is_instance(to):
		last_error = "Impossible de ranger un dossier dans lui-même."
		return ""
	var name := path.get_file()
	if raw.strip_edges() != name_of(path) and raw.strip_edges() != name_of(path).left(MAX_NAME).strip_edges():
		name = clean(raw)
		if name.is_empty():
			return ""
	return _move(path, to.path_join(name))

# Une autre version pour cette instance ; un ancien nom de dossier perd sa version, s'il peut (instance.json dit toujours la vraie). Son chemin, ou "".
# Ses mondes (0.1.3.4) : remis dans les listes avant, pour une version qui ne connaît que ça ; dans de vrais dossiers après (arrange_worlds,
# demandé par launcher_page.gd ; sinon le jeu le fait en s'ouvrant).
static func set_version(path: String, version: String) -> String:
	last_error = ""
	if not is_instance(path) or not Launcher.valid_version(version) or too_new(path):
		return ""
	if not Folders.knows(version) and not _ready_for(path, version):
		return ""
	var name := name_of(path)
	# Ses réglages aussi, rangés comme cette version les cherche.
	var settings := data_of(path, true).path_join("parametres")
	var before := SettingsFiles.knows(version_of(path))
	if not SettingsFiles.arrange(settings, SettingsFiles.knows(version)):
		last_error = "Les réglages de cette instance n'ont pas pu être rangés (place sur le disque ?)."
		return ""
	var note := _read(path.path_join(NOTE))
	# Déjà dans une ancienne version : elle garde le droit d'y revenir.
	note[OLD_KEY] = allows_old(path)
	note.version = version
	note.rangement = layout_of(path)
	if not _write(path.path_join(NOTE), note):
		SettingsFiles.arrange(settings, before)
		last_error = "Impossible d'écrire dans le dossier de l'instance."
		return ""
	var moved := _move(path, path.get_base_dir().path_join(name))
	last_error = ""
	return moved if not moved.is_empty() else path

const INSIDE := "Tu es dans cette instance, tu ne peux pas la supprimer."

# Ses versions du jeu, effacées pour de bon (elles se retéléchargent) : seulement les dossiers au nom de version, et les fichiers posés directement
# dedans. Ce que le joueur aurait mis à côté va à la corbeille avec l'instance. Faux : l'une est encore ouverte, Windows refuse d'effacer son programme.
static func _remove_versions(path: String) -> bool:
	var data := data_of(path, true)
	if data.is_empty():
		return false
	var place := data.path_join(VERSIONS)
	if not DirAccess.dir_exists_absolute(place):
		return true
	for name in DirAccess.get_directories_at(place):
		if not Launcher.valid_version(name.trim_suffix(Launcher.DRAFT_SUFFIX)):
			continue
		var folder := place.path_join(name)
		var program := Launcher._program_in(folder)
		if not program.is_empty() and DirAccess.remove_absolute(program) != OK:
			return false
		for file in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(place)
	return true

# À la corbeille de Windows, jamais effacé pour de bon ici, sauf ses versions du jeu : avec elles, une corbeille trop petite effacerait aussi ses mondes.
# Le jeu principal et celle où l'on est restent.
static func trash(path: String) -> bool:
	last_error = ""
	if not is_instance(path) or not path.begins_with(root + "/"):
		return false
	if path == chosen:
		last_error = INSIDE
		return false
	if held(path):
		return false
	if not _remove_versions(path):
		last_error = "Une version du jeu de « %s » est encore ouverte, ou son dossier : fermer le jeu et l'explorateur, puis réessayer." % name_of(path)
		return false
	# Le lien vers les effets du jeu principal d'abord : la corbeille n'a rien à voir avec eux. Il est refait s'il le faut (prepare_folders).
	DirAccess.remove_absolute(path.path_join("shader_cache"))
	if OS.move_to_trash(path) != OK or DirAccess.dir_exists_absolute(path):
		last_error = "Windows n'a pas pu mettre « %s » à la corbeille : la supprimer dans l'explorateur." % name_of(path)
	_sweep()
	return last_error.is_empty()

# Un simple dossier s'en va ; ce qu'il contient remonte d'un niveau. Rien n'est supprimé.
static func remove_folder(path: String) -> bool:
	last_error = ""
	if is_instance(path) or not path.begins_with(root + "/"):
		return false
	var parent := path.get_base_dir()
	var names := DirAccess.get_directories_at(path)
	for name in names:
		if DirAccess.dir_exists_absolute(parent.path_join(name)):
			last_error = "« %s » existe déjà au-dessus : le renommer d'abord." % name
			return false
	for name in names:
		if _move(path.path_join(name), parent.path_join(name)).is_empty():
			return false
	if DirAccess.remove_absolute(path) != OK:
		last_error = "Ce dossier contient d'autres fichiers : le supprimer dans l'explorateur."
	return last_error.is_empty()
