extends RefCounted
# Ce que le joueur garde dans le launcher (0.1.3.1, #251) : toutes les versions jouées, celles marquées d'un signet et leurs
# dossiers. Un seul petit fichier : user://launcher/bibliotheque.json ; chaque instance a le sien (0.1.3.5, #445). Enregistrer une version n'est pas
# la télécharger.
# versions-jouees.json (les 6 dernières, launcher.gd) reste écrit : les anciennes versions du jeu le lisent encore.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Files = preload("res://scripts/launcher/safe_files.gd")
const FILE := "bibliotheque.json"
const MAX_FOLDER_NAME := 32

# Versions jouées, la plus récente en dernier.
var played: Array = []
# Versions enregistrées : {version: nom de son dossier, ou "" sans dossier}.
var saved: Dictionary = {}
var folders: Array = []
# Ce qu'une version plus récente a ajouté à ce fichier : récrit tel quel.
var _more: Dictionary = {}
var last_error := ""

func _init() -> void:
	reload()

static func path() -> String:
	return Launcher.notes_folder().path_join(FILE)

func reload() -> void:
	played = []
	saved = {}
	folders = []
	_more = {}
	var parser := JSON.new()
	var data: Variant = parser.data if FileAccess.file_exists(path()) and parser.parse(FileAccess.get_file_as_string(path())) == OK else null
	if data is Dictionary:
		_more = data
		if data.get("dossiers") is Array:
			for name in data.dossiers:
				if name is String and not name.is_empty() and not name in folders:
					folders.append(name)
		if data.get("enregistrees") is Dictionary:
			for version in data.enregistrees:
				if version is String and Launcher.valid_version(version):
					saved[version] = data.enregistrees[version] if data.enregistrees[version] in folders else ""
		if data.get("jouees") is Array:
			for version in data.jouees:
				if version is String and Launcher.valid_version(version) and not version in played:
					played.append(version)
	# Avant ce fichier, une version installée avait toujours été jouée : au début de la liste, de la plus ancienne à la plus récente.
	# Depuis 0.1.3.2 (#273), une version peut être seulement téléchargée.
	if not (data is Dictionary and data.get("jouees") is Array):
		played = Launcher.installed().filter(func(version: String) -> bool: return not Launcher.executable(version).is_empty())
		played.sort_custom(Launcher.older)
	# Les dernières parties, notées aussi par les anciennes versions du jeu : leur ordre est le bon.
	for version in Launcher.played():
		if Launcher.valid_version(version):
			played.erase(version)
			played.append(version)

func _save() -> bool:
	last_error = ""
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path().get_base_dir()))
	# D'abord à côté, puis à sa place : une coupure de courant ne laisse jamais un fichier à moitié écrit.
	var draft := path() + ".tmp"
	var file := FileAccess.open(draft, FileAccess.WRITE)
	if file == null:
		last_error = "Impossible d'enregistrer la liste des versions."
		return false
	file.store_string(JSON.stringify(_more.merged({"jouees": played, "enregistrees": saved, "dossiers": folders}, true), "\t"))
	file.close()
	if not Files.replace(draft, path()):
		last_error = "Impossible d'enregistrer la liste des versions."
		return false
	return true

func note_played(version: String) -> void:
	if not Launcher.valid_version(version):
		return
	Launcher.note_played(version)
	played.erase(version)
	played.append(version)
	_save()

# Les dernières jouées, la plus récente d'abord.
func last_played(count := 0) -> Array:
	var list := played.duplicate()
	list.reverse()
	return list if count <= 0 else list.slice(0, count)

func is_saved(version: String) -> bool:
	return saved.has(version)

# Le signet : mis ou enlevé.
func toggle_saved(version: String) -> bool:
	if not Launcher.valid_version(version):
		return false
	if saved.has(version):
		saved.erase(version)
	else:
		saved[version] = ""
	return _save()

func put_in(version: String, folder: String) -> bool:
	if not saved.has(version) or not (folder.is_empty() or folder in folders):
		return false
	saved[version] = folder
	return _save()

# Versions d'un dossier ("" : sans dossier), la plus récente d'abord.
func versions_in(folder: String) -> Array:
	var list := saved.keys().filter(func(version: String) -> bool: return saved[version] == folder)
	list.sort_custom(func(a: String, b: String) -> bool: return Launcher.older(b, a))
	return list

func _clean_name(raw: String, except := "") -> String:
	var name := raw.strip_edges()
	last_error = ""
	if name.is_empty() or name.length() > MAX_FOLDER_NAME:
		last_error = "Le nom d'un dossier a de 1 à %d lettres." % MAX_FOLDER_NAME
	elif folders.any(func(other: String) -> bool: return other != except and other.to_lower() == name.to_lower()):
		last_error = "Un dossier porte déjà ce nom."
	return name if last_error.is_empty() else ""

func add_folder(raw: String) -> bool:
	var name := _clean_name(raw)
	if name.is_empty():
		return false
	folders.append(name)
	return _save()

func rename_folder(old: String, raw: String) -> bool:
	if not old in folders:
		return false
	var name := _clean_name(raw, old)
	if name.is_empty():
		return false
	folders[folders.find(old)] = name
	for version in saved:
		if saved[version] == old:
			saved[version] = name
	return _save()

# Le dossier disparaît, jamais ses versions : elles restent enregistrées, sans dossier.
func remove_folder(name: String) -> bool:
	if not name in folders:
		return false
	folders.erase(name)
	for version in saved:
		if saved[version] == name:
			saved[version] = ""
	return _save()
