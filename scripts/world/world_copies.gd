extends RefCounted
# Copies des mondes (0.1.3.2, #440) : dans le dossier du monde, une copie par dossier :
#   <monde>/copies/<date> <heure> - version <X.Y.Z>/   (tout le monde, sauf « copies »), et copie.json : date, version, raison,
#   la ligne du monde dans la liste (réglages) et l'empreinte de ses fichiers (une copie identique n'est jamais refaite).
# Jamais effacées toutes seules. Une copie effacée à la main dans l'explorateur disparaît simplement de la liste.
# Rien des menus ni du jeu ici : le launcher s'en sert aussi, avant de lancer une version plus ancienne et au retour. Les listes
# (worlds.json…) sont lues et écrites telles quelles : ce que cette version ne connaît pas y reste.
const Store = preload("res://scripts/world/world_store.gd")
const WorldMetadata = preload("res://scripts/world/world_metadata.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const FOLDER := "copies"
const NOTE := "copie.json"
const DRAFT := ".en-cours"
# Reprendre une copie, sans jamais laisser un monde à moitié effacé (_put_back, recover) : .reprise (copie en préparation, le monde
# n'a pas bougé), .avant (fichiers du monde mis à part), .neuf (la copie est prête et tout l'ancien est à part), .vieux (à jeter).
const BACK := ".reprise"
const BEFORE := ".avant"
const READY := ".neuf"
const TRASH := ".vieux"
# À partir de ce nombre de copies, une de plus prévient ; « garder les dernières » en laisse autant.
const MANY := 3
# Les versions du jeu notent leur numéro dans le monde depuis la 0.0.7.10 : sans numéro, la dernière ouverture est plus ancienne.
const BEFORE_NOTES := "0.0.7.9"
const RETURN_FILE := "retour.json"
# Les trois listes de mondes (world_shelves.gd), par leur nom dans Mes mondes.
const LIST_NAMES := {"default": "Par défaut", "secure": "Sécurisés", "versions": "Versions sécurisées"}
# Fin du dossier de données du jeu (instances.gd : TAIL).
const DATA := "/app_userdata/OrbMeka"

static var last_error := ""

# --- Où sont les mondes (les trois listes, à partir de worlds.json) ---

static func places(index_path: String) -> Dictionary:
	# 0.1.3.3 (#442) : les mondes d'une autre instance sont rangés comme ceux du jeu (l'adresse vient de instances.gd : index_of).
	var real := index_path == "user://worlds.json" or index_path.ends_with(DATA + "/worlds.json")
	var base := index_path.get_base_dir().path_join(Store.ROOT.get_file()) if real else index_path.get_basename()
	return {
		"default": {"index": index_path, "root": base if real else base + "-mondes"},
		"secure": {"index": base + "-securises.json", "root": base + "-securises"},
		"versions": {"index": base + "-versions.json", "root": base + "-versions"},
	}

# Les sous-dossiers des trois listes, et le monde rangé dans chacun (world_shelves.gd l'écrit).
static func folders_file(index_path: String) -> String:
	return places(index_path).secure.index.trim_suffix("-securises.json") + "-dossiers.json"

static func _read(path: String) -> Dictionary:
	var parser := JSON.new()
	if FileAccess.file_exists(path) and parser.parse(FileAccess.get_file_as_string(path)) == OK and parser.data is Dictionary:
		return parser.data
	return {}

static func _worlds(index_path: String) -> Array:
	var data := _read(index_path)
	return data.worlds.filter(func(item: Variant) -> bool: return item is Dictionary and item.get("id") is String and item.get("name") is String) if data.get("worlds") is Array else []

# JSON ne connaît que les nombres à virgule : les entiers le redeviennent avant d'écrire.
static func _whole(value: Variant) -> Variant:
	if value is float and is_finite(value) and value == floorf(value) and absf(value) < 9.0e15:
		return int(value)
	if value is Array:
		return value.map(_whole)
	if value is Dictionary:
		var result := {}
		for key in value:
			result[key] = _whole(value[key])
		return result
	return value

static func _write_index(path: String, data: Dictionary) -> bool:
	return Store.write_json(path, _whole(data), true)

static func _dictionary(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}

static func _number(value: Variant) -> float:
	return float(value) if value is float or value is int else 0.0

static func _rename(from: String, to: String) -> bool:
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(from), ProjectSettings.globalize_path(to)) == OK

static func _folder(root: String, item: Dictionary) -> String:
	var name := str(item.get("folder", item.id))
	return root.path_join(name) if Store.valid_folder_name(name) else ""

# {"list", "index", "root", "item", "folder"} d'un monde, ou {}.
static func find(index_path: String, id: String) -> Dictionary:
	var all := places(index_path)
	for list: String in all:
		for item: Dictionary in _worlds(all[list].index):
			if item.id == id:
				return {"list": list, "index": all[list].index, "root": all[list].root, "item": item, "folder": _folder(all[list].root, item)}
	return {}

# --- Les copies d'un monde ---

# La plus récente d'abord : {"name", "date", "version", "why", "size", "print", "item", "instant"}.
# sizes : sans elles (0), bien plus rapide.
static func list(folder: String, sizes := true) -> Array:
	var result := []
	var root := folder.path_join(FOLDER)
	if folder.is_empty() or not DirAccess.dir_exists_absolute(root):
		return result
	for name in DirAccess.get_directories_at(root):
		var path := root.path_join(name)
		if name.begins_with(".") or not FileAccess.file_exists(path.path_join(Store.BASE_FILE)):
			continue
		var note := _read(path.path_join(NOTE))
		result.append({"name": name, "date": str(note.get("date", "")), "version": str(note.get("version", "")), "why": str(note.get("raison", "")),
			"size": Store.folder_size(path) if sizes else 0, "print": str(note.get("empreinte", "")), "item": _dictionary(note.get("monde")), "instant": _number(note.get("instant"))})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.name > b.name if a.instant == b.instant else a.instant > b.instant)
	return result

static func count(folder: String) -> int:
	var root := folder.path_join(FOLDER)
	if folder.is_empty() or not DirAccess.dir_exists_absolute(root):
		return 0
	return Array(DirAccess.get_directories_at(root)).filter(func(name: String) -> bool: return not name.begins_with(".") and FileAccess.file_exists(root.path_join(name).path_join(Store.BASE_FILE))).size()

static func size(folder: String) -> int:
	return Store.folder_size(folder.path_join(FOLDER))

# Empreinte de tous les fichiers du monde, ses copies à part : la même tant que rien n'a changé.
static func fingerprint(folder: String) -> String:
	return "\n".join(_lines(folder)).md5_text()

static func _lines(folder: String) -> PackedStringArray:
	var lines: PackedStringArray = []
	_prints(folder, "", lines)
	lines.sort()
	return lines

# Empreinte sans monde.json (nom et réglages) : elle ne change que si le monde a été ouvert.
static func _played_print(lines: PackedStringArray) -> String:
	return "\n".join(Array(lines).filter(func(line: String) -> bool: return not line.begins_with(Store.BASE_FILE + " "))).md5_text()

static func _prints(folder: String, inside: String, lines: PackedStringArray) -> void:
	var dir := DirAccess.open(folder.path_join(inside))
	if dir == null:
		return
	for name in dir.get_files():
		if not name.ends_with(".tmp") and not (inside.is_empty() and name == NOTE):
			lines.append(inside.path_join(name) + " " + FileAccess.get_md5(folder.path_join(inside).path_join(name)))
	for name in dir.get_directories():
		if not (inside.is_empty() and name == FOLDER):
			_prints(folder, inside.path_join(name), lines)

# « 2026-12-25 14h30 - version 0.1.3.2 » (pas de « : » dans un nom de dossier).
static func copy_name(date: String, version: String) -> String:
	return "%s %sh%s - version %s" % [date.left(10), date.substr(11, 2), date.substr(14, 2), version if not version.is_empty() else "inconnue"]

# Fait une copie, même s'il en existe une identique ; renvoie son nom, ou "" (last_error).
static func make(folder: String, item: Dictionary, why := "") -> String:
	recover(folder)
	return _make(folder, folder, item, why, WorldMetadata.world_version(WorldMetadata.read_stats(folder)))

# from : le dossier à copier ; folder : le monde qui garde la copie (le même, sauf dans _folder_back).
static func _make(from: String, folder: String, item: Dictionary, why: String, version: String) -> String:
	last_error = ""
	var root := folder.path_join(FOLDER)
	var draft := root.path_join(DRAFT)
	if from.is_empty() or folder.is_empty() or not FileAccess.file_exists(from.path_join(Store.BASE_FILE)):
		last_error = "Le dossier du monde est introuvable."
		return ""
	Store.delete_folder(draft)
	var date := Time.get_datetime_string_from_system()
	var note := {"date": date, "instant": Time.get_unix_time_from_system(), "version": version, "raison": why, "empreinte": fingerprint(from), "monde": _whole(item)}
	# D'abord à côté, puis à sa place : une copie coupée au milieu n'est jamais prise pour une vraie.
	if not Store.copy_folder(from, draft, [FOLDER]) or not Store.write_json(draft.path_join(NOTE), note, true) or fingerprint(draft) != note.empreinte:
		Store.delete_folder(draft)
		last_error = "La copie n'a pas pu être faite (place sur le disque ?)."
		return ""
	var wanted := copy_name(date, version)
	var name := wanted
	var number := 2
	while DirAccess.dir_exists_absolute(root.path_join(name)):
		name = "%s (%d)" % [wanted, number]
		number += 1
	if not _rename(draft, root.path_join(name)):
		Store.delete_folder(draft)
		last_error = "La copie n'a pas pu être rangée."
		return ""
	return name

# La copie identique au monde tel qu'il est, ou "". Ses fichiers sont relus : une copie abîmée à la main ne compte pas.
static func same(folder: String) -> String:
	return "" if count(folder) == 0 else _same(folder, fingerprint(folder))

static func _same(folder: String, now: String) -> String:
	var root := folder.path_join(FOLDER)
	if folder.is_empty() or not DirAccess.dir_exists_absolute(root):
		return ""
	for name in DirAccess.get_directories_at(root):
		if not name.begins_with(".") and str(_read(root.path_join(name).path_join(NOTE)).get("empreinte", "")) == now and fingerprint(root.path_join(name)) == now:
			return name
	return ""

# Une copie du monde tel qu'il est : celle qui existe déjà, ou une nouvelle.
static func ensure(folder: String, item: Dictionary, why := "") -> String:
	var found := same(folder)
	return found if not found.is_empty() else make(folder, item, why)

static func path_of(folder: String, name: String) -> String:
	return folder.path_join(FOLDER).path_join(name) if not folder.is_empty() and not name.is_empty() and name == name.get_file() and not name.begins_with(".") else ""

static func remove(folder: String, name: String) -> bool:
	var path := path_of(folder, name)
	return not path.is_empty() and DirAccess.dir_exists_absolute(path) and Store.delete_folder(path)

# Garde les dernières copies (0 : aucune), et celle qu'un choix en attente peut encore reprendre ; renvoie combien ont été
# supprimées. Le monde lui-même n'est jamais touché.
static func keep_last(folder: String, kept: int) -> int:
	var removed := 0
	var waited := pending().map(func(choice: Dictionary) -> String: return choice.copie) if kept > 0 else []
	for copy: Dictionary in list(folder, false).slice(maxi(kept, 0)):
		if not copy.name in waited and remove(folder, copy.name):
			removed += 1
	if kept <= 0 and count(folder) == 0 and recover(folder):
		Store.delete_folder(folder.path_join(FOLDER))
	return removed

# --- Reprendre une copie ---

# Ce qui est à la racine d'un dossier, « copies » à part.
static func _entries(folder: String) -> Array:
	return Array(DirAccess.get_directories_at(folder)).filter(func(name: String) -> bool: return name != FOLDER) + Array(DirAccess.get_files_at(folder)) if DirAccess.dir_exists_absolute(folder) else []

static func _move(from: String, to: String) -> bool:
	for name: String in _entries(from):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(to))
		if DirAccess.dir_exists_absolute(to.path_join(name)):
			Store.delete_folder(to.path_join(name))
		if not _rename(from.path_join(name), to.path_join(name)):
			return false
	return true

# Une reprise coupée au milieu (jeu fermé, courant coupé) : finie si la copie était prête, annulée sinon. Vrai : rien ne traîne.
static func recover(folder: String) -> bool:
	var root := folder.path_join(FOLDER)
	if folder.is_empty() or not DirAccess.dir_exists_absolute(root):
		return true
	if DirAccess.dir_exists_absolute(root.path_join(READY)):
		return _finish(folder)
	if DirAccess.dir_exists_absolute(root.path_join(BEFORE)):
		if not _move(root.path_join(BEFORE), folder):
			return false
		Store.delete_folder(root.path_join(BEFORE))
	if DirAccess.dir_exists_absolute(root.path_join(TRASH)):
		Store.delete_folder(root.path_join(TRASH))
	return true

static func _finish(folder: String) -> bool:
	var root := folder.path_join(FOLDER)
	if not _move(root.path_join(READY), folder):
		return false
	# L'ancien n'est « à jeter » qu'une fois tout le neuf en place ; .neuf, vide, ne s'en va qu'après.
	Store.delete_folder(root.path_join(TRASH))
	if DirAccess.dir_exists_absolute(root.path_join(BEFORE)) and not _rename(root.path_join(BEFORE), root.path_join(TRASH)):
		return false
	Store.delete_folder(root.path_join(READY))
	Store.delete_folder(root.path_join(TRASH))
	return true

# Les fichiers d'une copie à la place de ceux du monde (ses copies restent) ; monde.json garde le nom et l'identifiant donnés.
# Tout se prépare à côté, puis change de place par de simples renommages ; un échec remet le monde comme il était.
static func _put_back(folder: String, name: String, item: Dictionary) -> bool:
	var root := folder.path_join(FOLDER)
	var back := root.path_join(BACK)
	var source := path_of(folder, name)
	if not recover(folder):
		return false
	Store.delete_folder(back)
	if not Store.copy_folder(source, back, [NOTE]) or fingerprint(back) != fingerprint(source):
		Store.delete_folder(back)
		return false
	var base := _read(back.path_join(Store.BASE_FILE))
	if base.is_empty():
		Store.delete_folder(back)
		return false
	# Récrit seulement s'il le faut : un monde identique à sa copie se reconnaît alors encore.
	if base.get("nom") != item.name or base.get("id") != item.id:
		base.nom = item.name
		base.id = item.id
		if not Store.write_json(back.path_join(Store.BASE_FILE), _whole(base), true):
			Store.delete_folder(back)
			return false
	if not _move(folder, root.path_join(BEFORE)) or not _rename(back, root.path_join(READY)):
		recover(folder)
		Store.delete_folder(back)
		return false
	if _move(root.path_join(READY), folder):
		_finish(folder)
		return true
	# Tout ce qui est dans le monde vient alors de la copie : ça repart, et l'ancien revient.
	if _move(folder, root.path_join(READY)) and _rename(root.path_join(READY), back):
		recover(folder)
		Store.delete_folder(back)
	return false

# Le monde redevient cette copie. Ce qu'il est maintenant est gardé d'abord en copie : rien ne se perd.
static func restore(index_path: String, id: String, name: String, why := "avant de reprendre une copie") -> bool:
	last_error = ""
	var at := find(index_path, id)
	if at.is_empty() or at.folder.is_empty() or not FileAccess.file_exists(path_of(at.folder, name).path_join(Store.BASE_FILE)):
		last_error = "Cette copie n'existe plus."
		return false
	recover(at.folder)
	# Un monde sans monde.json (abîmé) se reprend aussi : le jeu l'aurait refait de la même façon à l'ouverture.
	if not FileAccess.file_exists(at.folder.path_join(Store.BASE_FILE)) and at.item.has("seed"):
		Store.write_json(at.folder.path_join(Store.BASE_FILE), Store.base_data(at.item))
	if ensure(at.folder, at.item, why).is_empty():
		return false
	var item := _item_of(at.folder, name, at.item)
	if not _put_back(at.folder, name, item):
		last_error = "La copie n'a pas pu être reprise ; elle est toujours là, réessayez."
		return false
	var data := _read(at.index)
	if not data.get("worlds") is Array:
		last_error = "La liste des mondes est illisible ; le fichier est conservé."
		return false
	for index in range(data.worlds.size()):
		if data.worlds[index] is Dictionary and data.worlds[index].get("id") == id:
			data.worlds[index] = item
	if not _write_index(at.index, data):
		last_error = "La liste des mondes n'a pas pu être enregistrée."
		return false
	return true

# La ligne du monde au moment de la copie, avec son nom et son dossier d'aujourd'hui.
static func _item_of(folder: String, name: String, now: Dictionary) -> Dictionary:
	var note := _read(path_of(folder, name).path_join(NOTE))
	var item := _dictionary(note.get("monde")).duplicate(true)
	if not item.has("seed"):
		item = _item_from_base(path_of(folder, name))
	if not item.has("seed"):
		item = now.duplicate(true)
	for key in ["id", "name", "folder"]:
		if now.has(key):
			item[key] = now[key]
	# Un monde sans « folder » (très ancienne liste) a son dossier à son identifiant : jamais celui du moment de la copie.
	if now.has("id") and not now.has("folder"):
		item.erase("folder")
	return item

# Copie sans copie.json (effacé ou abîmé) : la ligne du monde relue dans son monde.json (Store.base_data).
const BASE_KEYS := {"id": "id", "nom": "name", "graine": "seed", "mode": "mode", "mode_developpeur_utilise": "developer_used", "creation": "created",
	"generation": "generation", "mode_de_jeu": "game_mode", "creatif_utilise": "creative_used", "objets_a_la_mort": "death_items", "jour_et_nuit": "day_cycle",
	"duree_jour": "day_length", "cycle_lune": "moon_cycle", "rattraper_le_temps": "catch_up", "difficulte": "difficulty", "attributs": "attributes",
	"animaux": "animals", "regles": "rules"}

static func _item_from_base(copy: String) -> Dictionary:
	var base := _read(copy.path_join(Store.BASE_FILE))
	var item := {}
	for key: String in BASE_KEYS:
		if base.has(key):
			item[BASE_KEYS[key]] = base[key]
	return item

# --- Monde supprimé dont on garde les copies : il n'est plus dans la liste, seul reste son dossier « copies » ---

# [{"folder": nom du dossier, "name", "count"}] ; known : dossiers des mondes de la liste.
static func removed_worlds(root: String, known: Array) -> Array:
	var result := []
	if not DirAccess.dir_exists_absolute(root):
		return result
	# Windows ne distingue pas « Nom » de « nom » : un monde de la liste ne doit jamais passer pour supprimé.
	var taken := known.map(func(name: String) -> String: return name.to_lower())
	for name in DirAccess.get_directories_at(root):
		if name.to_lower() in taken or not DirAccess.dir_exists_absolute(root.path_join(name).path_join(FOLDER)):
			continue
		var copies := list(root.path_join(name), false)
		if not copies.is_empty():
			result.append({"folder": name, "name": str(copies[0].item.get("name", name)), "count": copies.size()})
	return result

# Un monde supprimé revient dans sa liste, tel que dans cette copie ; renvoie son identifiant, ou "".
static func revive(index_path: String, list_name: String, folder_name: String, name: String) -> String:
	last_error = ""
	var all := places(index_path)
	if not all.has(list_name) or not Store.valid_folder_name(folder_name):
		last_error = "Cette copie n'existe plus."
		return ""
	var place: Dictionary = all[list_name]
	var folder: String = place.root.path_join(folder_name)
	if not FileAccess.file_exists(path_of(folder, name).path_join(Store.BASE_FILE)):
		last_error = "Cette copie n'existe plus."
		return ""
	var data := _read(place.index)
	if not data.get("worlds") is Array:
		# Une liste illisible n'est jamais remplacée par une liste neuve.
		if FileAccess.file_exists(place.index):
			last_error = "La liste des mondes est illisible ; le fichier est conservé."
			return ""
		data = {"version": 1, "worlds": []}
	for other: Variant in data.worlds:
		if other is Dictionary and str(other.get("folder", other.get("id", ""))).to_lower() == folder_name.to_lower():
			last_error = "Ce monde est déjà dans la liste."
			return ""
	var item := _item_of(folder, name, {"folder": folder_name})
	if not item.get("id") is String or not item.has("seed"):
		last_error = "Cette copie ne dit plus de quel monde elle vient."
		return ""
	if not item.get("name") is String or item.name.strip_edges().is_empty():
		item.name = folder_name
	var ids := []
	var names := []
	for each: String in all:
		for other: Dictionary in _worlds(all[each].index):
			ids.append(other.id)
			names.append(other.name.to_lower())
	while item.id in ids or not Store.valid_id(item.id):
		item.id = str(randi())
	item.name = _free_name(item.name, names)
	if not _put_back(folder, name, item):
		last_error = "La copie n'a pas pu être reprise ; elle est toujours là, réessayez."
		return ""
	data.worlds.append(item)
	if not _write_index(place.index, data):
		last_error = "La liste des mondes n'a pas pu être enregistrée."
		return ""
	return item.id

# --- Une copie dans une autre instance (0.1.3.3, #442) : l'original ne bouge pas ---

# Tous les mondes d'une instance : [{"id", "name", "made": la version qui l'a créé, "version": la plus récente qui l'a ouvert, "versions": « création →
# la plus récente », toujours les deux, "place": sa liste et son sous-dossier dans Mes mondes, "lost": statistiques illisibles}].
static func worlds_of(index_path: String) -> Array:
	var result := []
	var all := places(index_path)
	var kept := _read(folders_file(index_path))
	var folders := _dictionary(kept.get("folders"))
	var placed := _dictionary(kept.get("placed"))
	for list_name: String in all:
		for item: Dictionary in _worlds(all[list_name].index):
			var home := _folder(all[list_name].root, item)
			var stats := WorldMetadata.read_stats(home)
			var version := WorldMetadata.world_version(stats)
			var made := str(stats.get("version_creation", ""))
			var inside: Variant = placed.get(item.id)
			var known: bool = inside is String and folders.get(list_name) is Array and inside in folders[list_name]
			result.append({"id": item.id, "name": item.name, "made": made, "version": version, "place": LIST_NAMES[list_name] + (" › " + inside if known else ""),
				"versions": "%s → %s" % [made if not made.is_empty() else "inconnue", version if not version.is_empty() else "inconnue"],
				"lost": stats.is_empty() and FileAccess.file_exists(home.path_join(WorldMetadata.STATS_FILE))})
	return result

# Un monde de worlds_of, pour une version du jeu (demande de l'utilisateur) : « same », joué en dernier dans celle-ci ; « made », créé dans
# celle-ci mais joué depuis dans une plus récente ; « older », plus ancien, elle sait l'ouvrir ; « newer », plus récent. « newer » :
# la copie peut s'abîmer, ou ne pas s'ouvrir ; « made » : même terrain, seules des nouveautés peuvent manquer.
static func group_for(world: Dictionary, version: String) -> String:
	if world.lost:
		return "newer"
	if world.version == version:
		return "same"
	if not Launcher.older(version, world.version if not world.version.is_empty() else BEFORE_NOTES):
		return "older"
	return "made" if world.made == version else "newer"

# Une copie de sécurité de chaque monde, sauf ceux qui en ont déjà une identique. Faux : l'une a échoué (last_error).
static func protect(index_path: String, why: String) -> bool:
	for each: Dictionary in worlds_of(index_path):
		var at := find(index_path, each.id)
		if not recover(at.folder):
			last_error = "« %s » : la copie reprise n'a pas pu être finie." % each.name
			return false
		if FileAccess.file_exists(at.folder.path_join(Store.BASE_FILE)) and ensure(at.folder, at.item, why).is_empty():
			last_error = "« %s » : %s" % [each.name, last_error]
			return false
	return true

# Avant la 0.0.5.20, le dossier d'un monde est son identifiant : un autre nom y serait recommencé vide.
const NAMED_FOLDERS := "0.0.5.20"

# version : celle de l'instance d'arrivée. Renvoie le nom du monde là-bas (« Nom (2) » s'il était pris), ou "" (last_error).
# Ses copies de sécurité restent avec l'original.
static func send(from_index: String, id: String, to_index: String, version: String) -> String:
	last_error = ""
	var at := find(from_index, id)
	if at.is_empty() or at.folder.is_empty() or not recover(at.folder) or not FileAccess.file_exists(at.folder.path_join(Store.BASE_FILE)):
		last_error = "Le dossier de ce monde est introuvable."
		return ""
	var all := places(to_index)
	var place: Dictionary = all.default
	var data := _read(place.index)
	if not data.get("worlds") is Array:
		if FileAccess.file_exists(place.index):
			last_error = "La liste des mondes d'arrivée est illisible ; le fichier est conservé."
			return ""
		data = {"version": 1, "worlds": []}
	var ids := []
	var names := []
	for list_name: String in all:
		for other: Dictionary in _worlds(all[list_name].index):
			ids.append(other.id)
			names.append(other.name.to_lower())
	var item: Dictionary = at.item.duplicate(true)
	var taken: Array = Array(DirAccess.get_directories_at(place.root)) if DirAccess.dir_exists_absolute(place.root) else []
	while item.id in ids or item.id in taken or not Store.valid_id(item.id):
		item.id = str(randi())
	item.name = _free_name(item.name, names)
	var folder_name: String = item.id
	if Launcher.older(version, NAMED_FOLDERS):
		item.erase("folder")
	else:
		folder_name = Store.unique_folder_name(item.name, taken)
		item.folder = folder_name
	# D'abord à côté, relue, puis à sa place : jamais un monde à moitié copié dans la liste.
	var draft: String = place.root.path_join(DRAFT)
	Store.delete_folder(draft)
	var whole := Store.copy_folder(at.folder, draft, [FOLDER]) and fingerprint(draft) == fingerprint(at.folder)
	if whole and (item.id != at.item.id or item.name != at.item.name):
		var base := _read(draft.path_join(Store.BASE_FILE))
		base.id = item.id
		base.nom = item.name
		whole = Store.write_json(draft.path_join(Store.BASE_FILE), _whole(base), true)
	if not whole or not _rename(draft, place.root.path_join(folder_name)):
		Store.delete_folder(draft)
		last_error = "« %s » n'a pas pu être copié (place sur le disque ?)." % at.item.name
		return ""
	data.worlds.append(item)
	if not _write_index(place.index, data):
		Store.delete_folder(place.root.path_join(folder_name))
		last_error = "La liste des mondes d'arrivée n'a pas pu être enregistrée."
		return ""
	return item.name

# « Nom », ou « Nom (2) »… ; names : en minuscules.
static func _free_name(first: String, names: Array) -> String:
	var name := first
	var number := 2
	while name.to_lower() in names:
		var end := " (%d)" % number
		name = first.left(48 - end.length()) + end
		number += 1
	return name

# --- Launcher : avant de lancer une autre version, puis au retour ---

static func return_path() -> String:
	return Launcher.notes_folder().path_join(RETURN_FILE)

# Les mondes qu'une version peut abîmer : ouverts par une version plus récente qu'elle.
# [{"list", "id", "name", "folder", "item", "version", "count", "size", "same": copie identique ou "", "print": son empreinte}]
static func at_risk(index_path: String, version: String) -> Array:
	var result := []
	var all := places(index_path)
	for list_name: String in all:
		for item: Dictionary in _worlds(all[list_name].index):
			var folder := _folder(all[list_name].root, item)
			recover(folder)
			if folder.is_empty() or not FileAccess.file_exists(folder.path_join(Store.BASE_FILE)):
				continue
			var stats := WorldMetadata.read_stats(folder)
			var seen := WorldMetadata.world_version(stats)
			# Statistiques illisibles : la version est perdue, le monde est peut-être récent ; une copie, par prudence.
			var lost := stats.is_empty() and FileAccess.file_exists(folder.path_join(WorldMetadata.STATS_FILE))
			if lost or Launcher.older(version, seen if not seen.is_empty() else BEFORE_NOTES):
				var now := fingerprint(folder)
				result.append({"list": list_name, "id": item.id, "name": item.name, "folder": folder, "item": item, "version": seen, "count": count(folder), "size": size(folder), "same": _same(folder, now), "print": now})
	return result

# Ceux dont une copie de plus doit prévenir.
static func crowded(risk: Array) -> Array:
	return risk.filter(func(each: Dictionary) -> bool: return each.same.is_empty() and each.count >= MANY)

# Copie les mondes en danger et note les listes, pour le retour. Faux : une copie a échoué, ne pas lancer.
static func before_launch(index_path: String, version: String, risk: Array, only_last := false) -> bool:
	# Un retour jamais traité (launcher fermé entre-temps) d'abord : ses réglages notés ne doivent pas se perdre.
	if _read(return_path()).has("lignes"):
		after_return(index_path)
	last_error = ""
	# S'il n'a pas pu l'être (liste illisible), ses lignes restent notées.
	var lines := _dictionary(_read(return_path()).get("lignes"))
	var folders := {}
	var all := places(index_path)
	for list_name: String in all:
		for item: Dictionary in _worlds(all[list_name].index):
			lines[item.id] = item
			folders[item.id] = _folder(all[list_name].root, item)
	var worlds := {}
	for each: Dictionary in risk:
		var folder: String = folders.get(each.id, "")
		if folder.is_empty():
			continue
		var prints := _lines(folder)
		var name: String = each.same
		# Le monde ou sa copie ont pu changer depuis at_risk.
		if name.is_empty() or "\n".join(prints).md5_text() != str(each.get("print", "")) or not DirAccess.dir_exists_absolute(path_of(folder, name)):
			name = make(folder, lines[each.id], "avant de jouer dans la " + version)
			if name.is_empty():
				last_error = "« %s » : %s" % [each.name, last_error]
				return false
			if only_last and each.count >= MANY:
				keep_last(folder, MANY)
		worlds[each.id] = {"copie": name, "empreinte": _played_print(prints), "version": each.version}
	# Un choix d'avant, pas encore fait, reste à faire.
	if not Store.write_json(return_path(), {"version": version, "mondes": worlds, "lignes": _whole(lines), "choix": pending()}, true):
		last_error = "Le launcher n'a pas pu noter l'état des mondes."
		return false
	return true

# Le programme lancé (son numéro de processus) : pour savoir s'il tourne encore si le launcher a été fermé entre-temps.
static func note_process(pid: int) -> void:
	var data := _read(return_path())
	if not data.is_empty():
		data.programme = pid
		Store.write_json(return_path(), _whole(data), true)

static func waiting() -> bool:
	return FileAccess.file_exists(return_path())

# Le programme noté tourne-t-il encore ? Seulement après une fermeture du launcher (Windows).
static func still_open(note := return_path()) -> bool:
	var pid := int(_read(note).get("programme", 0))
	if pid <= 0 or not OS.has_feature("windows"):
		return false
	var output := []
	OS.execute("tasklist", ["/FI", "PID eq %d" % pid, "/FO", "CSV", "/NH"], output)
	return "".join(output).to_lower().contains("orbmeka")

# Au retour : les réglages que l'ancienne version ne connaissait pas (elle les a oubliés en réécrivant ses listes) reviennent,
# et les mondes joués là-bas attendent un choix. Renvoie les choix à faire. Une liste illisible, ou impossible à écrire : ce qui
# est noté reste, pour réessayer la prochaine fois.
static func after_return(index_path: String) -> Array:
	var data := _read(return_path())
	if data.is_empty():
		if waiting():
			_rename(return_path(), return_path() + ".illisible")
		return []
	var version := str(data.get("version", ""))
	var worlds := _dictionary(data.get("mondes"))
	var lines := _dictionary(data.get("lignes"))
	var choices := pending()
	var here := []
	var whole := true
	var all := places(index_path)
	for list_name: String in all:
		var index: String = all[list_name].index
		var saved := _read(index)
		if not saved.get("worlds") is Array:
			whole = whole and not FileAccess.file_exists(index)
			continue
		var changed := false
		for item: Variant in saved.worlds:
			if not item is Dictionary or not item.get("id") is String:
				continue
			here.append(item.id)
			var line := _dictionary(lines.get(item.id))
			if line.is_empty():
				continue
			changed = _folder_back(all[list_name].root, item, line, version) or changed
			changed = _settings_back(item, line, version) or changed
			var note := _dictionary(worlds.get(item.id))
			var folder := _folder(all[list_name].root, item)
			if note.is_empty() or folder.is_empty() or _played_print(_lines(folder)) == str(note.get("empreinte")):
				continue
			_version_back(folder, str(note.get("version", "")))
			# Joué deux fois sans choisir : la copie d'avant la première partie reste celle à reprendre, si elle existe encore.
			var asked := choices.filter(func(each: Dictionary) -> bool: return each.id == item.id and DirAccess.dir_exists_absolute(path_of(folder, each.copie)))
			if asked.is_empty():
				choices = choices.filter(func(each: Dictionary) -> bool: return each.id != item.id)
				if DirAccess.dir_exists_absolute(path_of(folder, str(note.get("copie", "")))):
					choices.append({"id": item.id, "copie": note.copie, "version": version})
		if changed and not _write_index(index, saved):
			whole = false
	if whole:
		# Un monde supprimé là-bas n'a plus de choix à faire.
		choices = choices.filter(func(each: Dictionary) -> bool: return each.id in here)
		data = {}
	data.choix = choices
	_save_return(data)
	return choices

# Les réglages oubliés. Exceptions : une version qui les connaît peut enlever exprès ceux du panneau de commandes ; avant lui,
# une durée du jour hors de ses trois choix redevenait 24 min.
const PANEL := "0.1.2.4"

static func _settings_back(item: Dictionary, line: Dictionary, version: String) -> bool:
	var changed := false
	var before_panel := Launcher.older(version, PANEL)
	for key: String in line:
		if key == "folder" or (key == "rules" and not before_panel):
			continue
		if not item.has(key) or (key == "day_length" and before_panel and item[key] == "24" and not line[key] in ["12", "24", "48"]):
			item[key] = line[key]
			changed = true
	return changed

# La version la plus récente du monde, oubliée si elle n'était que dans « version_ouverture » (mondes d'avant la 0.1.3.2).
static func _version_back(folder: String, seen: String) -> void:
	var stats := WorldMetadata.read_stats(folder)
	var now := WorldMetadata.world_version(stats)
	if Launcher.valid_version(seen) and (now.is_empty() or Launcher.older(now, seen)):
		stats.version_monde = seen
		WorldMetadata.write_stats(folder, stats)

# Avant la 0.0.5.20, le jeu ne connaissait pas « folder » : il a recommencé le monde dans un autre dossier (son identifiant). Le
# monde retrouve le sien, intact ; ce qui a été joué dans l'autre devient une de ses copies.
static func _folder_back(root: String, item: Dictionary, line: Dictionary, version: String) -> bool:
	var real := _folder(root, line)
	var other := _folder(root, item)
	if real.is_empty() or other == real or not line.get("folder") is String or _read(real.path_join(Store.BASE_FILE)).get("id") != item.id:
		return false
	if not other.is_empty() and DirAccess.dir_exists_absolute(other):
		var played := Array(_lines(other)).any(func(file: String) -> bool: return not file.begins_with(Store.BASE_FILE + " "))
		if not played or not _make(other, real, item, "joué dans la " + version, version).is_empty():
			Store.delete_folder(other)
	item.folder = line.folder
	return true

# [{"id", "copie": celle d'avant la partie, "version": où il a été joué}]
static func pending() -> Array:
	var choices: Variant = _read(return_path()).get("choix")
	return choices.filter(func(each: Variant) -> bool: return each is Dictionary and each.get("id") is String and each.get("copie") is String) if choices is Array else []

# Plus rien à retenir : le fichier s'en va.
static func _save_return(data: Dictionary) -> void:
	if data.choix.is_empty() and not data.has("lignes"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(return_path()))
	else:
		Store.write_json(return_path(), _whole(data), true)

# Choix d'un monde : reprendre la copie d'avant (ce qui vient d'être joué est gardé en copie), ou garder la partie (la copie reste).
static func choose(index_path: String, id: String, go_back: bool) -> bool:
	last_error = ""
	for choice: Dictionary in pending():
		if choice.id != id:
			continue
		# Monde introuvable parce qu'une liste est illisible : le choix reste à faire.
		if find(index_path, id).is_empty() and places(index_path).values().any(func(at: Dictionary) -> bool: return FileAccess.file_exists(at.index) and not _read(at.index).get("worlds") is Array):
			last_error = "La liste des mondes est illisible ; le fichier est conservé."
			return false
		if go_back and not restore(index_path, id, choice.copie, "joué dans la " + str(choice.get("version", ""))):
			return false
		var data := _read(return_path())
		data.choix = pending().filter(func(each: Dictionary) -> bool: return each.id != id)
		# Une autre version est lancée, son retour pas encore traité : ce qui est noté suit la reprise.
		if go_back and _dictionary(data.get("lignes")).has(id):
			var at := find(index_path, id)
			data.lignes[id] = at.item
			if _dictionary(data.get("mondes")).has(id):
				data.mondes[id].empreinte = _played_print(_lines(at.folder))
		_save_return(data)
		return true
	return false
