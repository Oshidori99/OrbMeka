extends RefCounted
# 0.1.4 (#488, demande de l'utilisateur) : les qualités vidéo du joueur : parametres/video/qualites/<dossiers>/<nom>.json, un fichier chacune, dans de vrais
# dossiers, autant qu'il veut. Copiés, renommés ou rangés dans l'explorateur, ils apparaissent tels quels : rien n'est gardé ailleurs, la liste se relit (read_all).
# Une adresse : « Dossier/Nom », sans « .json ». Dans le fichier : {"version", "nom", "reglages": les QUALITY_KEYS}. Celle qui est choisie : user_settings.gd, named.
const UserSettings = preload("res://scripts/menus/user_settings.gd")
const Files = preload("res://scripts/launcher/safe_files.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const BrushFiles = preload("res://scripts/player/brush_files.gd")
# Seulement s'il sert.
const BIN := "res://scripts/launcher/trash_bin.gd"
const END := ".json"
const VERSION := 1
const NAME_MAX := 40
# Un vrai fichier fait 400 octets.
const SIZE_MAX := 100000
const TAKEN := "Ce nom est déjà pris."
const NO_NAME := "Écris un nom."
const TOO_LONG := "Nom trop long, ou trop de dossiers l'un dans l'autre : Windows ne le lirait plus."
const HELD := "Un autre programme se sert de ce fichier : réessaie dans un instant."
const HELD_FOLDER := "Un autre programme se sert de ce dossier : réessaie dans un instant."
const GONE := "Elle n'est plus là : son fichier a été enlevé ou renommé."
const BROKEN := "Son fichier est illisible."
const FOR_GOOD := "Supprimée pour de bon."

var root := ""
# Leurs adresses ; les qualités : {"path", "folder", "name", "values", "held": un autre programme tient son fichier}.
var folders: Array[String] = []
var list: Array[Dictionary] = []
# Les illisibles mises de côté à la dernière lecture.
var aside: Array[String] = []
var last_error := ""

func _init(place: String) -> void:
	root = place

func file_of(path: String) -> String:
	return root.path_join(path + END)

func read_all() -> void:
	folders.clear()
	list.clear()
	aside.clear()
	_read_folder("")
	folders.sort_custom(before)
	list.sort_custom(func(one: Dictionary, two: Dictionary) -> bool: return before(one.name, two.name))

# « Été » se range à E, « 2 » avant « 10 », un dossier juste avant ce qu'il contient ; deux noms pareils aux accents près : toujours dans le même ordre.
static func before(one: String, two: String) -> bool:
	var order := _plain(one).naturalnocasecmp_to(_plain(two))
	return order < 0 if order != 0 else one.naturalcasecmp_to(two) < 0

static func _plain(name: String) -> String:
	return TextServerManager.get_primary_interface().strip_diacritics(name).replacen("œ", "oe").replacen("æ", "ae").replace("/", char(1))

func _read_folder(folder: String) -> void:
	var here := root.path_join(folder)
	var names := Folders.names_in(here, true)
	for file: String in names:
		# Un .tmp resté seul compte comme son fichier (safe_files.gd : found).
		var name := file.trim_suffix(".tmp")
		if name.begins_with(".") or name.get_extension().to_lower() != "json" or (name != file and name in names):
			continue
		var entry := _entry(folder.path_join(name.get_basename()))
		if entry.has("path"):
			list.append(entry)
		elif entry.has("broken") and not Files.set_aside(root.path_join(folder).path_join(name)).is_empty():
			aside.append(name.get_basename())
	var dir := DirAccess.open(here) if DirAccess.dir_exists_absolute(here) else null
	for name: String in Folders.names_in(here):
		# Un lien peut ramener plus haut : jamais suivi.
		if not name.begins_with(".") and not dir.is_link(name):
			folders.append(folder.path_join(name))
			_read_folder(folder.path_join(name))

# Une seule, relue à l'instant ; {} : absente, ou un .json qui n'est pas une qualité ; {"broken"} : illisible.
func _entry(path: String) -> Dictionary:
	var read := _read(path)
	if read.has("broken"):
		return read
	var result := {"path": path, "folder": path.get_base_dir(), "name": path.get_file(), "values": {}, "held": read.has("held")}
	if result.held:
		return result
	if not read.has("data"):
		return {}
	result.values = clean(read.data.get("reglages"))
	# « Nuit ? » ne s'écrit pas dans un nom de fichier ; renommé dans l'explorateur, c'est le nom du fichier qui compte.
	var said: Variant = read.data.get("nom")
	if said is String and clean_name(said) == said and BrushFiles.safe(said) == path.get_file():
		result.name = said
	return result if not result.values.is_empty() else {}

func _read(path: String) -> Dictionary:
	var opened := Files.open_own(file_of(path))
	if opened.has("missing"):
		return {}
	var file: FileAccess = opened.get("file")
	if file == null:
		return {"held": true}
	if file.get_length() > SIZE_MAX:
		return {}
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return {"broken": true}
	return {"data": parser.data} if parser.data is Dictionary else {}

# Ce qui se comprend, dans ses bornes et à son pas ; le reste est laissé de côté.
static func clean(data: Variant) -> Dictionary:
	var result := UserSettings.clean_quality(data)
	for key: String in result:
		var spec: Dictionary = UserSettings.SPECS.get(key, {})
		if spec.has("step"):
			result[key] = clampf(snappedf(result[key], spec.step), spec.min, spec.max)
	return result

func find(path: String) -> Dictionary:
	for entry in list:
		if entry.path == path and not path.is_empty():
			return entry
	return {}

# Pour la choisir : relue ; {} : pourquoi dans last_error.
func load_one(path: String) -> Dictionary:
	var entry := _entry(path)
	last_error = BROKEN if entry.has("broken") else (GONE if entry.is_empty() else (HELD if entry.held else ""))
	return entry if last_error.is_empty() else {}

func inside(folder: String) -> Array[Dictionary]:
	return list.filter(func(entry: Dictionary) -> bool: return entry.folder == folder)

func folders_in(folder: String) -> Array[String]:
	return folders.filter(func(each: String) -> bool: return each.get_base_dir() == folder)

# Combien, sous-dossiers compris.
func count_in(folder: String) -> int:
	return list.filter(func(entry: Dictionary) -> bool: return _under(entry.path, folder)).size()

static func _under(path: String, folder: String) -> bool:
	return path.begins_with(folder + "/")

# L'adresse d'une qualité ou d'un dossier, quand le dossier was est devenu now.
static func follow(path: String, was: String, now: String) -> String:
	return now + path.trim_prefix(was) if path == was or _under(path, was) else path

# --- Les noms ---

static func clean_name(name: String) -> String:
	return Files.short(name.strip_escapes().strip_edges(), NAME_MAX).strip_edges()

# Un nom pas encore pris : « Ma qualité 2 ».
func free_name(folder: String, base: String, of_folder := false) -> String:
	var name := base
	var number := 2
	while _taken(folder, name, of_folder):
		name = "%s %d" % [base, number]
		number += 1
	return name

# Sur le disque, sans regarder les majuscules (pour Windows, c'est le même nom), et même un fichier qui n'est pas une qualité.
func _taken(folder: String, name: String, of_folder := false) -> bool:
	var file := BrushFiles.safe(name).to_lower()
	var wanted := [file] if of_folder else [file + END, file + END + ".tmp"]
	return Folders.names_in(root.path_join(folder), not of_folder).any(func(each: String) -> bool: return each.to_lower() in wanted)

# Écrire passe par d'autres fichiers à côté, au nom un peu plus long. Un dossier : avec au moins la place d'un nom court.
func _fits(path: String, of_folder := false) -> bool:
	return Folders.wide(ProjectSettings.globalize_path(root.path_join(path)) + ("/Qualité" if of_folder else "") + END + Files.COPIED) <= Folders.DEEPEST

# Le nouveau nom, ou la nouvelle place, de path : son adresse, ou "" (last_error).
func _new_place(folder: String, name: String, of_folder: bool, path := "") -> String:
	last_error = ""
	if clean_name(name).is_empty():
		last_error = NO_NAME
		return ""
	var made := folder.path_join(BrushFiles.safe(name))
	if made.to_lower() != path.to_lower() and _taken(folder, name, of_folder):
		last_error = TAKEN
	elif not _fits(made, of_folder) or (of_folder and list.any(func(entry: Dictionary) -> bool: return _under(entry.path, path) and not _fits(follow(entry.path, path, made)))):
		last_error = TOO_LONG
	return made if last_error.is_empty() else ""

# --- Les qualités ---

# Faire, renommer, ranger : la nouvelle adresse, ou "" (last_error), et rien n'a bougé.
func create(folder: String, name: String, values: Dictionary) -> String:
	name = clean_name(name)
	var path := _new_place(folder, name, false)
	return path if not path.is_empty() and _store(path, {"version": VERSION, "nom": name, "reglages": values}) else ""

# Ce qu'une version plus récente y a mis reste.
func save_into(path: String, values: Dictionary) -> bool:
	var data := _data_of(path)
	if data.is_empty():
		return false
	data.reglages = (data.reglages if data.get("reglages") is Dictionary else {}).merged(values, true)
	return _store(path, data)

func _data_of(path: String) -> Dictionary:
	var read := _read(path)
	last_error = HELD if read.has("held") else (BROKEN if read.has("broken") else (GONE if not read.has("data") else ""))
	return read.get("data", {})

func rename(path: String, name: String) -> String:
	name = clean_name(name)
	var made := _move_file(path, _new_place(path.get_base_dir(), name, false, path))
	if made.is_empty():
		return ""
	# Sinon, le nom de son fichier, qui est déjà le bon.
	var data := _data_of(made)
	if not data.is_empty() and data.get("nom") != name:
		data.nom = name
		_store(made, data)
	last_error = ""
	return made

func move(path: String, folder: String) -> String:
	if path.get_base_dir() == folder:
		return path
	var entry := find(path)
	var made := folder.path_join(path.get_file())
	last_error = TAKEN if _taken(folder, path.get_file()) else ("" if _fits(made) else TOO_LONG)
	if entry.is_empty() or not last_error.is_empty():
		last_error = last_error if not last_error.is_empty() else GONE
		return ""
	return _move_file(path, made)

func _move_file(path: String, made: String) -> String:
	if made.is_empty() or made == path:
		return made
	last_error = GONE if Files.found(file_of(path)).is_empty() else ("" if Files.can_replace(file_of(path)) else HELD)
	if last_error.is_empty():
		_drop_beside(path)
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(file_of(path)), ProjectSettings.globalize_path(file_of(made))) != OK:
			last_error = HELD
	_sync()
	return made if last_error.is_empty() else ""

# Un .tmp à côté du vrai fichier ne compte pas ; resté seul, il ferait revenir une qualité partie.
func _drop_beside(path: String) -> void:
	var beside := ProjectSettings.globalize_path(file_of(path) + ".tmp")
	if FileAccess.file_exists(file_of(path)) and FileAccess.file_exists(beside):
		DirAccess.remove_absolute(beside)

func _store(path: String, data: Dictionary) -> bool:
	var place := file_of(path)
	var words := JSON.stringify(data, "\t")
	last_error = ""
	if not Files.make_dirs(place.get_base_dir()):
		last_error = "Impossible d'enregistrer : " + Files.why_not(root)
		return false
	if not Files.can_replace(place):
		last_error = HELD
		return false
	var beside := place + ".tmp"
	var file := FileAccess.open(beside, FileAccess.WRITE)
	var done := file != null
	if done:
		file.store_string(words)
		file.flush()
		done = file.get_error() == OK
		file.close()
	if done and Files.whole(beside, words) and Files.replace(beside, place):
		return true
	last_error = "Impossible d'enregistrer : " + Files.why_not(root, words.length())
	# Coupé, ou à côté du vrai : il ne sert à rien.
	if FileAccess.file_exists(beside):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(beside))
	return false

# --- Supprimer ---

# La Poubelle d'OrbMeka Bureau, si le jeu est dans une instance ; sinon null : supprimée pour de bon.
func _bin() -> GDScript:
	if OS.has_feature("web") or not root.ends_with("/" + UserSettings.SettingsFiles.QUALITIES) or _settings().get_file() != UserSettings.FOLDER:
		return null
	var bin: GDScript = load(BIN)
	return bin if bin.takes(_data()) else null

# Le dossier parametres, quelle que soit la personne (0.1.4.1, #460).
func _settings() -> String:
	return UserSettings.People.settings_of(root.trim_suffix("/" + UserSettings.SettingsFiles.QUALITIES))

func _data() -> String:
	return _settings().get_base_dir()

# À montrer en entier avant de supprimer (trash_bin.gd : question).
func question() -> String:
	var bin := _bin()
	return bin.question(bin.QUALITY, 1) if bin != null else FOR_GOOD

func remove(path: String) -> bool:
	last_error = ""
	if Files.found(file_of(path)).is_empty():
		return true
	if not Files.can_replace(file_of(path)):
		last_error = HELD
		return false
	_drop_beside(path)
	var bin := _bin()
	if bin != null:
		var entry := find(path)
		if not bin.put_quality(_data(), file_of(path), {"nom": entry.get("name", path.get_file()), "dossier": path.get_base_dir(), "date": Time.get_datetime_string_from_system()}):
			last_error = bin.last_error
	elif DirAccess.remove_absolute(ProjectSettings.globalize_path(file_of(path))) != OK:
		last_error = HELD
	_sync()
	return last_error.is_empty()

# --- Les dossiers ---

func make_folder(folder: String, name: String) -> String:
	var path := _new_place(folder, clean_name(name), true)
	if not path.is_empty() and not Files.make_dirs(root.path_join(path)):
		last_error = "Impossible de faire ce dossier : " + Files.why_not(root)
	_sync()
	return path if last_error.is_empty() else ""

func rename_folder(path: String, name: String) -> String:
	return _move_folder(path, _new_place(path.get_base_dir(), clean_name(name), true, path))

func move_folder(path: String, folder: String) -> String:
	if path.get_base_dir() == folder or folder == path or _under(folder, path):
		return path
	return _move_folder(path, _new_place(folder, path.get_file(), true, path))

func _move_folder(path: String, made: String) -> String:
	if made.is_empty() or made == path:
		return made
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(root.path_join(path)), ProjectSettings.globalize_path(root.path_join(made))) != OK:
		last_error = HELD_FOLDER
	_sync()
	return made if last_error.is_empty() else ""

# Le dossier s'en va ; tout ce qu'il contient passe dans celui du dessus, jamais par-dessus autre chose : « Nuit 2 ». Rend {ancienne adresse : nouvelle} ; arrêté en
# route (last_error), le reste est encore dans le dossier.
func remove_folder(path: String) -> Dictionary:
	last_error = ""
	var above := path.get_base_dir()
	var from := root.path_join(path)
	var moved := {}
	for of_folder: bool in [false, true]:
		for file: String in Folders.names_in(from, not of_folder):
			if file.begins_with(".") or file.to_lower() in ["desktop.ini", "thumbs.db"]:
				continue
			var is_quality := not of_folder and file.get_extension().to_lower() == "json"
			var name := file.get_basename() if is_quality else file
			var there := Folders.names_in(root.path_join(above)) + Folders.names_in(root.path_join(above), true)
			var end := "." + file.get_extension() if is_quality else ""
			var free := name
			var number := 2
			while there.any(func(each: String) -> bool: return each.to_lower() == (free + end).to_lower()):
				free = "%s %d" % [name, number]
				number += 1
			if DirAccess.rename_absolute(ProjectSettings.globalize_path(from.path_join(file)), ProjectSettings.globalize_path(root.path_join(above).path_join(free + end))) != OK:
				last_error = HELD_FOLDER
				_sync()
				return moved
			if is_quality or of_folder:
				moved[path.path_join(name)] = above.path_join(free)
	# Seulement vide : autre chose, caché, y reste.
	if DirAccess.remove_absolute(ProjectSettings.globalize_path(from)) != OK:
		last_error = "Il reste autre chose dans ce dossier : il n'a pas été enlevé."
	_sync()
	return moved

# Dans l'explorateur ; faux : impossible ici.
func show(folder: String) -> bool:
	return Files.make_dirs(root.path_join(folder)) and Files.show(root.path_join(folder))

# Le navigateur ne garde un fichier renommé ou effacé que si on le lui demande.
static func _sync() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.force_fs_sync()
