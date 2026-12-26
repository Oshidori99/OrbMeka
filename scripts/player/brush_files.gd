extends RefCounted
# 0.1.3.3 (demande de l'utilisateur) : les fichiers du pinceau (brush.gd). Deux rangements, le même contenu :
# - le jeu principal : tout dans parametres/pinceaux.json, comme depuis la 0.1.2.6 ;
# - une instance : parametres/pinceaux/ : TIDY (le pinceau du moment, le choisi et l'ordre) et SAVED : les dossiers du joueur (un seul niveau,
#   comme dans le jeu), un fichier par pinceau dedans. Un pinceau copié là dans l'explorateur apparaît dans le jeu, sous le nom de son fichier.
# known : {fichier: contenu} lus ou écrits ici ; seuls ceux-là sont réécrits ou enlevés, jamais un autre fichier du joueur.
const Files = preload("res://scripts/launcher/safe_files.gd")
const TIDY := "pinceau-en-cours.json"
const SAVED := "pinceaux-enregistres"
const MOST := 48
const FOLDERS_MOST := 12
const VERSION := 1

# {"choisi": place, "en_cours", "dossiers": [noms], "pinceaux": [pinceaux]} ; {} : absent ou illisible.
# shapes : les formes connues ; un pinceau d'une autre forme (version plus récente) n'est pas lu, donc ni réécrit ni enlevé (0.1.3.6).
static func read(path: String, known: Dictionary, shapes := []) -> Dictionary:
	known.clear()
	var data := _json(path)
	if path.get_file() != TIDY:
		return data
	var place := path.get_base_dir().path_join(SAVED)
	if data.is_empty() and not DirAccess.dir_exists_absolute(place):
		return {}
	var result := {"version": VERSION, "choisi": -1, "en_cours": data.get("en_cours", {}), "dossiers": [], "pinceaux": []}
	# Le vrai dossier → son nom dans le jeu (« ? » ou « : » ne s'écrivent pas dans un nom de dossier).
	var folders := {}
	for each: Variant in data.get("dossiers", []) if data.get("dossiers") is Array else []:
		if each is Array and each.size() == 2 and _inside(str(each[0])) and DirAccess.dir_exists_absolute(place.path_join(str(each[0]))) and folders.size() < FOLDERS_MOST:
			folders[str(each[0])] = str(each[1])
	var files := []
	for each: Variant in data.get("ordre", []) if data.get("ordre") is Array else []:
		if each is String and each.split("/").size() <= 2 and Array(each.split("/")).all(_inside) and (not each.contains("/") or folders.has(each.get_base_dir())):
			files.append(each)
	var listed := files.size()
	var seen := files.map(func(each: String) -> String: return each.to_lower())
	# Ceux que le joueur a ajoutés ou renommés dans l'explorateur.
	var known_folders := folders.keys().map(func(each: String) -> String: return each.to_lower())
	for folder: String in [""] + Array(DirAccess.get_directories_at(place)):
		for file in DirAccess.get_files_at(place.path_join(folder)):
			var added := folder.path_join(file) if not folder.is_empty() else file
			if file.get_extension().to_lower() == "json" and not added.to_lower() in seen and _json(place.path_join(added)).get("forme") is String:
				if not folder.is_empty() and not folder.to_lower() in known_folders:
					if folders.size() >= FOLDERS_MOST:
						continue
					folders[folder] = folder
					known_folders.append(folder.to_lower())
				files.append(added)
	result.dossiers = folders.values()
	for index in files.size():
		var file: String = files[index]
		var words := FileAccess.get_file_as_string(place.path_join(file)) if FileAccess.file_exists(place.path_join(file)) else ""
		var brush: Dictionary = _json(place.path_join(file)) if not words.is_empty() else {}
		if not brush.get("forme") is String or result.pinceaux.size() >= MOST or not (shapes.is_empty() or brush.forme in shapes):
			continue
		if index >= listed or str(brush.get("nom", "")).strip_edges().is_empty():
			brush.nom = file.get_file().get_basename()
		brush.dossier = ""
		for folder: String in folders:
			if file.contains("/") and folder.to_lower() == file.get_base_dir().to_lower():
				brush.dossier = folders[folder]
		if data.get("choisi") is String and data.choisi == file:
			result.choisi = result.pinceaux.size()
		result.pinceaux.append(brush)
		known[file] = words
	return result

# Les nouveaux d'abord, puis l'ordre, et seulement alors ceux qui n'existent plus s'en vont : coupé au milieu, rien n'est perdu.
static func write(path: String, data: Dictionary, known: Dictionary) -> bool:
	if path.get_file() != TIDY:
		return _store(path, JSON.stringify(data, "\t"))
	var place := path.get_base_dir().path_join(SAVED)
	DirAccess.make_dir_recursive_absolute(place)
	var owned := known.keys().map(func(each: String) -> String: return each.to_lower())
	var used := {}
	var folders := []
	var folder_of := {"": ""}
	for name: Variant in data.get("dossiers", []) if data.get("dossiers") is Array else []:
		var folder := _free(safe(str(name)), "", func(each: String) -> bool: return folder_of.values().any(func(other: String) -> bool: return other.to_lower() == each.to_lower()))
		folder_of[str(name)] = folder
		folders.append([folder, str(name)])
		DirAccess.make_dir_recursive_absolute(place.path_join(folder))
	var order := []
	var words_of := {}
	var chosen := ""
	var brushes: Array = data.get("pinceaux", []) if data.get("pinceaux") is Array else []
	for index in brushes.size():
		if not brushes[index] is Dictionary:
			continue
		var brush: Dictionary = brushes[index].duplicate()
		var folder: String = folder_of.get(str(brush.get("dossier", "")), "")
		brush.erase("dossier")
		var start := folder + "/" if not folder.is_empty() else ""
		var file := _free(start + safe(str(brush.get("nom", ""))), ".json", func(each: String) -> bool:
			return used.has(each.to_lower()) or (FileAccess.file_exists(place.path_join(each)) and not each.to_lower() in owned))
		used[file.to_lower()] = true
		order.append(file)
		words_of[file] = JSON.stringify(brush, "\t")
		if data.get("choisi") is int and data.choisi == index or data.get("choisi") is float and int(data.choisi) == index:
			chosen = file
	for file: String in words_of:
		if known.get(file) != words_of[file] and not _store(place.path_join(file), words_of[file]):
			return false
	if not _store(path, JSON.stringify({"version": VERSION, "choisi": chosen, "en_cours": data.get("en_cours", {}), "dossiers": folders, "ordre": order}, "\t")):
		return false
	var left := {}
	for file: String in known:
		if not used.has(file.to_lower()) or (not words_of.has(file) and _two_files(place, file, words_of)):
			DirAccess.remove_absolute(place.path_join(file))
		if file.contains("/"):
			left[file.get_base_dir()] = true
	for folder: String in left:
		if not folders.any(func(each: Array) -> bool: return each[0].to_lower() == folder.to_lower()):
			# Seulement s'il est vide.
			DirAccess.remove_absolute(place.path_join(folder))
	known.clear()
	known.merge(words_of)
	return true

# « Grand » et « grand » : un seul fichier sous Windows, deux ailleurs ; l'ancien ne s'en va que si l'on voit vraiment les deux.
static func _two_files(place: String, file: String, words_of: Dictionary) -> bool:
	var there := DirAccess.get_files_at(place.path_join(file).get_base_dir())
	return file.get_file() in there and words_of.keys().any(func(each: String) -> bool: return each.to_lower() == file.to_lower() and each.get_file() in there)

# Un nom de fichier que Windows accepte.
static func safe(name: String) -> String:
	var made := name.strip_escapes().strip_edges()
	for sign: String in ["<", ">", ":", "\"", "/", "\\", "|", "?", "*"]:
		made = made.replace(sign, "_")
	made = made.rstrip(". ")
	if made.is_empty():
		return "Pinceau"
	return "_" + made if made.begins_with(".") or RegEx.create_from_string("^(?i)(con|prn|aux|nul|com\\d|lpt\\d)(\\..*)?$").search(made) != null else made

static func _free(name: String, end: String, taken: Callable) -> String:
	var made := name + end
	var number := 2
	while taken.call(made):
		made = "%s (%d)%s" % [name, number, end]
		number += 1
	return made

# Un seul nom, jamais un chemin qui sort du dossier.
static func _inside(name: String) -> bool:
	return not name.is_empty() and not name.begins_with(".") and not name.contains("/") and not name.contains("\\") and not name.contains(":")

static func _json(path: String) -> Dictionary:
	var parser := JSON.new()
	if FileAccess.file_exists(path) and parser.parse(FileAccess.get_file_as_string(path)) == OK and parser.data is Dictionary:
		return parser.data
	return {}

# D'abord à côté, puis à sa place : jamais un fichier à moitié écrit.
static func _store(path: String, words: String) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(words)
	var error := file.get_error()
	file.close()
	return error == OK and Files.replace(path + ".tmp", path)
