extends RefCounted
# Copies des mondes (0.1.3.2, #440) : dans le dossier du monde, une copie par dossier :
#   <monde>/copies/<date> <heure> - version <X.Y.Z>/   (tout le monde, sauf « copies »), et copie.json : date, version, raison,
#   la ligne du monde dans la liste (réglages) et l'empreinte de ses fichiers (une copie identique n'est jamais refaite).
# Jamais effacées toutes seules. Une copie effacée à la main dans l'explorateur disparaît simplement de la liste.
# Dans une instance en 0.1.3.4 ou plus (#441), les copies sont à part, dans copie-des-mondes/<monde>/ (home ; format : world_folders.gd), et un monde peut
# être rangé dans un vrai dossier (entries) : tout le reste marche pareil.
# Rien des menus ni du jeu ici : le launcher s'en sert aussi, avant de lancer une version plus ancienne et au retour. Les listes
# (worlds.json…) sont lues et écrites telles quelles : ce que cette version ne connaît pas y reste.
const Store = preload("res://scripts/world/world_store.gd")
const WorldMetadata = preload("res://scripts/world/world_metadata.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const LAYOUT := "res://scripts/world/world_layout.gd"
const FOLDER := "copies"
const NOTE := "copie.json"
# Le brouillon d'une copie : « .en-cours-<numéro du programme> » (_draft) ; sans numéro avant la 0.1.3.6.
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

# Ce que la dernière lecture (entries) n'a pas pu lire parce qu'un autre programme le tient : noms des mondes, ou de leur liste. Ces mondes ne sont pas dans son
# résultat : ni supprimés, ni abîmés, et rien ne doit se faire sans eux (OrbMeka Bureau 0.3).
static var held_there := []
const HELD_THERE := "« %s » est utilisé par un autre programme : réessaie dans un instant."

static func _wait_for(names: Array) -> bool:
	if not names.is_empty():
		last_error = HELD_THERE % names[0]
	return not names.is_empty()

# --- Où sont les mondes (les trois listes, à partir de worlds.json) ---

static func places(index_path: String) -> Dictionary:
	# 0.1.3.3 (#442) : les mondes d'une autre instance sont rangés comme ceux du jeu (l'adresse vient de instances.gd : index_of).
	var real := index_path == "user://worlds.json" or index_path.ends_with(DATA + "/worlds.json") or (index_path.get_file() == Folders.LIST and FileAccess.file_exists(index_path.get_base_dir().path_join(Folders.INSTANCE)))
	var base := index_path.get_base_dir().path_join(Store.ROOT.get_file()) if real else index_path.get_basename()
	return {
		"default": {"index": index_path, "root": base if real else base + "-mondes"},
		"secure": {"index": base + "-securises.json", "root": base + "-securises"},
		"versions": {"index": base + "-versions.json", "root": base + "-versions"},
	}

# Les sous-dossiers des trois listes, et le monde rangé dans chacun (world_shelves.gd l'écrit).
static func folders_file(index_path: String) -> String:
	return places(index_path).secure.index.trim_suffix("-securises.json") + "-dossiers.json"

# Lui-même, ou son .tmp s'il ne reste que lui (0.1.3.6 ; safe_files.gd : found).
static func _read(path: String) -> Dictionary:
	return _parsed(Store.Files.found(path))

# Ce dossier a son monde.json, ou son .tmp resté seul.
static func _has_base(folder: String) -> bool:
	return not folder.is_empty() and not Store.Files.found(folder.path_join(Store.BASE_FILE)).is_empty()

# Une note du launcher (retour.json…) : effacée exprès, un vieux .tmp ne doit pas la faire revenir.
static func _read_note(path: String) -> Dictionary:
	return _parsed(path if FileAccess.file_exists(path) else "")

static func _parsed(path: String) -> Dictionary:
	var parser := JSON.new()
	if not path.is_empty() and parser.parse(Store.Files.text_of(path)) == OK and parser.data is Dictionary:
		return parser.data
	return {}

# Faux : une de ses listes est là mais ne se lit pas (abîmée) ; ses mondes ne sont alors dans aucun compte.
static func lists_readable(index_path: String) -> bool:
	return not places(index_path).values().any(func(place: Dictionary) -> bool: return FileAccess.file_exists(place.index) and not _read(place.index).get("worlds") is Array)

static func _worlds(index_path: String) -> Array:
	var data := _read(index_path)
	if data.is_empty() and Store.Files.only_held(index_path):
		held_there.append(index_path.get_file())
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
	# Resté en .tmp, il reprend d'abord son nom : écrire passe par ce même .tmp, et le seul bon serait perdu si le programme s'arrêtait là.
	Store.Files.put_back(path)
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

# Tous les mondes : [{"list", "index", "root", "item", "folder"}] ; dans de vrais dossiers, aussi "inside" (son dossier dans mondes/). hidden : aussi ceux
# d'un dossier protégé, dans une instance revenue à une version du jeu qui ne les voit pas. Un monde dans deux listes (déplacement coupé au milieu) : le plus
# gros de ses deux dossiers, l'autre a été recommencé vide ; each_line : les deux.
static func entries(index_path: String, hidden := false, each_line := false) -> Array:
	var result := []
	held_there = []
	var data := index_path.get_base_dir()
	var real := Folders.on(data)
	var all := places(index_path)
	var seen := {}
	if real:
		var lines := {}
		for item: Dictionary in _worlds(all.default.index):
			lines[item.id] = item
		_from_folders(result, seen, all.default, lines, data, false)
	for list_name: String in all:
		if real and list_name == "default":
			continue
		for item: Dictionary in _worlds(all[list_name].index):
			var at := {"list": list_name, "index": all[list_name].index, "root": all[list_name].root, "item": item, "folder": _folder(all[list_name].root, item)}
			if not seen.has(item.id) or (each_line and not real):
				seen[item.id] = result.size()
				result.append(at)
			elif not real and _own_size(at.folder) > _own_size(result[seen[item.id]].folder):
				result[seen[item.id]] = at
	if hidden and not real and Folders.once(data):
		_from_folders(result, seen, all.default, {}, data, true)
	return result

# Sans ses copies de sécurité.
static func _own_size(folder: String) -> int:
	return 0 if folder.is_empty() else Store.folder_size(folder) - Store.folder_size(folder.path_join(FOLDER))

static func _from_folders(result: Array, seen: Dictionary, place: Dictionary, lines: Dictionary, data: String, only_inside: bool) -> void:
	# Une version plus récente que ce programme (0.1.3.11, #495) : monde.json seul dit tout, comme pour elle ; sa liste peut dire autre chose.
	var version := str(Folders.read(data.path_join(Folders.INSTANCE)).get("version", ""))
	var later := Launcher.valid_version(version) and Launcher.older(Launcher.current_version(), version)
	for each: Dictionary in Folders.scan(data).worlds:
		if each.held and not (only_inside and each.inside.is_empty()):
			held_there.append(each.path.get_file())
		if each.state != "" or seen.has(each.base.id) or (only_inside and each.inside.is_empty()):
			continue
		var one := _folder_entry(place, each, lines, data, later)
		seen[one.item.id] = true
		result.append(one)

static func _folder_entry(place: Dictionary, each: Dictionary, lines: Dictionary, data: String, later: bool) -> Dictionary:
	var item := Store.item_of(each.base)
	if each.inside.is_empty() and not (later and each.base.get(Store.PLACE) is String):
		item.merge(lines.get(item.id, {}), true)
	item.folder = each.path.get_file()
	return {"list": "default", "index": place.index, "root": place.root, "item": item, "folder": Folders.worlds_root(data).path_join(each.path), "inside": each.inside, "later": later}

# Comme find, mais ce dossier-là et aucun autre, même si le joueur en a fait des copies dans l'explorateur (0.1.4, #196) ; {} : il n'est plus à cette adresse.
static func at_folder(index_path: String, id: String, folder: String) -> Dictionary:
	var data := index_path.get_base_dir()
	if not Folders.on(data):
		var found := find(index_path, id)
		return found if not found.is_empty() and _plain(found.folder) == _plain(folder) else {}
	held_there = []
	var base := _read(folder.path_join(Store.BASE_FILE))
	if base.is_empty() and Store.Files.only_held(folder.path_join(Store.BASE_FILE)):
		held_there.append(folder.get_file())
	if base.get("id") != id or not base.get("nom") is String or not (base.get("graine") is float or base.get("graine") is int) or not _plain(folder).begins_with(_plain(Folders.worlds_root(data)) + "/"):
		return {}
	var place: Dictionary = places(index_path).default
	var lines := {}
	for item: Dictionary in _worlds(place.index):
		lines[item.id] = item
	var path := _plain(folder, false).substr(_plain(Folders.worlds_root(data)).length() + 1)
	return _folder_entry(place, {"base": base, "path": path, "inside": Folders.parent_of(path)}, lines, data, false)

static func _plain(path: String, small := true) -> String:
	var full := ProjectSettings.globalize_path(path).replace("\\", "/").simplify_path()
	return full.to_lower() if small else full

# Un seul monde de entries (hidden compris), ou {}.
static func find(index_path: String, id: String) -> Dictionary:
	for each: Dictionary in entries(index_path, true):
		if each.item.id == id:
			return each
	return {}

# Les mondes de cet identifiant, par leur adresse dans mondes/ (de vrais dossiers seulement). Plusieurs : l'un est une copie faite dans l'explorateur, et tant que la liste
# n'est pas relue, rien ne dit lequel est lequel : ne rien y changer (0.1.4).
static func twins(index_path: String, id: String) -> Array:
	var data := index_path.get_base_dir()
	if not Folders.on(data):
		return []
	return Folders.scan(data).worlds.filter(func(each: Dictionary) -> bool: return str(each.base.get("id", "")) == id).map(func(each: Dictionary) -> String: return each.path)

const TWICE := "Deux dossiers sont ce même monde (« %s » et « %s ») : rien n'a changé. Mettre la copie ailleurs, puis réessayer."

static func keep_line(at: Dictionary, item: Dictionary) -> bool:
	return _store(at, item)

# La nouvelle ligne d'un monde de entries, là où elle est gardée : monde.json dans de vrais dossiers, et sa liste.
static func _store(at: Dictionary, item: Dictionary) -> bool:
	if at.has("inside"):
		if not write_whole(at.folder, item):
			return false
		if not at.inside.is_empty():
			return true
	var data := _read(at.index)
	if not data.get("worlds") is Array:
		# Dans de vrais dossiers, la liste se refait d'après eux.
		return at.has("inside")
	for index in range(data.worlds.size()):
		if data.worlds[index] is Dictionary and data.worlds[index].get("id") == item.id:
			# Ce que seule la liste d'une version plus récente disait de lui (0.1.3.11, #495).
			data.worlds[index] = item.merged(data.worlds[index]) if at.get("later", false) else item
	return _write_index(at.index, data)

# Tout ce qu'il faut savoir d'un monde dans son monde.json ; récrit seulement s'il change.
static func write_whole(folder: String, item: Dictionary) -> bool:
	var path := folder.path_join(Store.BASE_FILE)
	var base := _read(path)
	# Ce qu'il dit d'une version plus récente serait perdu.
	if base.is_empty() and Store.Files.only_held(path):
		return false
	var wanted := whole_base(item, base)
	return (FileAccess.file_exists(path) and Store.same_json(base, wanted)) or _write_index(path, wanted)

# monde.json pour cette ligne ; base : ce qu'il disait. Une valeur d'un genre que cette version n'y met jamais vient d'une plus récente (0.1.3.11, #495) : telle quelle.
const KINDS := {"creatif_utilise": [TYPE_BOOL], "terrain": [TYPE_STRING], "format": [TYPE_FLOAT, TYPE_INT]}

static func whole_base(item: Dictionary, base: Dictionary) -> Dictionary:
	var odd := {}
	var plain := item.duplicate()
	for key: String in ["generation", "attributs", "animaux", "regles"]:
		var name: String = Store.BASE_KEYS[key]
		if item.has(name) and not item[name] is Dictionary:
			odd[key] = item[name]
			plain.erase(name)
	for key: String in KINDS:
		if base.has(key) and not typeof(base[key]) in KINDS[key] and not (key == "creatif_utilise" and Store.is_true(item.get("creative_used"))):
			odd[key] = base[key]
	var data := Store.full_base(plain, Store.extras_of(base))
	data.merge(odd, true)
	return data

# Avant de changer un monde de place sous un autre nom de dossier : coupé entre les deux, ce n'est pas le joueur qui l'a renommé (world_tree.gd : _name_of).
static func note_next(folder: String, name: String) -> bool:
	var path := folder.path_join(Store.BASE_FILE)
	var base := _read(path)
	if base.is_empty() and Store.Files.only_held(path):
		return false
	if not base.get(Store.PLACE) is String or base[Store.PLACE] == name:
		return true
	base[Store.NEXT] = name
	return _write_index(path, base)

# --- Les copies d'un monde ---

# Le dossier des copies d'un monde. folder : le sien, ou, pour un monde supprimé d'une instance en 0.1.3.4 ou plus, déjà celui de ses copies.
static func home(folder: String) -> String:
	if folder.is_empty():
		return ""
	var data := Folders.copies_data(folder)
	return folder.path_join(FOLDER) if data.is_empty() else Folders.copies_of(data, folder)

# De quel monde seront les copies, noté avant d'y toucher (de vrais dossiers seulement).
static func _note_home(folder: String, item: Dictionary) -> bool:
	var data := Folders.copies_data(folder)
	return data.is_empty() or not item.get("id") is String or Folders.note_copies(data, folder, item.id, str(item.get("name", folder.get_file())))

# La plus récente d'abord : {"name", "date", "version", "why", "size", "print", "item", "instant"}.
# sizes : sans elles (0), bien plus rapide.
static func list(folder: String, sizes := true) -> Array:
	var result := []
	var root := home(folder)
	if folder.is_empty() or not DirAccess.dir_exists_absolute(root):
		return result
	for name: String in _copies_in(root):
		var path := root.path_join(name)
		var note := _read(path.path_join(NOTE))
		result.append({"name": name, "date": str(note.get("date", "")), "version": str(note.get("version", "")), "why": str(note.get("raison", "")),
			"size": Store.folder_size(path) if sizes else 0, "print": str(note.get("empreinte", "")), "item": _dictionary(note.get("monde")), "instant": _number(note.get("instant"))})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.name > b.name if a.instant == b.instant else a.instant > b.instant)
	return result

static func count(folder: String) -> int:
	var root := home(folder)
	if folder.is_empty() or not DirAccess.dir_exists_absolute(root):
		return 0
	return _copies_in(root).size()

# Un monde ou un dossier que le joueur a posé à côté d'elles n'est pas une copie : ni montré, ni repris, ni supprimé avec elles.
static func _copies_in(root: String) -> Array:
	return Array(DirAccess.get_directories_at(root)).filter(func(name: String) -> bool:
		return not name.begins_with(".") and FileAccess.file_exists(root.path_join(name).path_join(Store.BASE_FILE)) and Folders.is_copy(root.path_join(name)))

static func size(folder: String) -> int:
	return Store.folder_size(home(folder))

# Empreinte de tous les fichiers du monde, ses copies à part : la même tant que rien n'a changé.
static func fingerprint(folder: String) -> String:
	return _print(_lines(folder))

static func _print(lines: PackedStringArray) -> String:
	return "\n".join(lines).md5_text()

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
	# Un .tmp resté seul y est sous son vrai nom, comme dans la copie (Store.copy_folder).
	var files := Store.files_in(folder.path_join(inside))
	for name: String in files:
		if not (inside.is_empty() and name == NOTE):
			lines.append(inside.path_join(name) + " " + FileAccess.get_md5(files[name]))
	for name in dir.get_directories():
		if not (inside.is_empty() and name == FOLDER):
			_prints(folder, inside.path_join(name), lines)

# « 2026-12-25 14h30 - version 0.1.3.2 » (pas de « : » dans un nom de dossier).
static func copy_name(date: String, version: String) -> String:
	return "%s %sh%s - version %s" % [date.left(10), date.substr(11, 2), date.substr(14, 2), version if not version.is_empty() else "inconnue"]

# Fait une copie, même s'il en existe une identique ; renvoie son nom, ou "" (last_error).
static func make(folder: String, item: Dictionary, why := "") -> String:
	if not recover(folder):
		last_error = NOT_MADE + HALF_BACK
		return ""
	return _make(folder, folder, item, why, WorldMetadata.world_version(WorldMetadata.read_stats(folder)))

# Les brouillons des programmes arrêtés s'en vont, eux seuls : une copie de sécurité en cours tient un fichier du même nom à côté du sien (_make), et l'endroit
# où send copie n'est qu'à lui (_take_turn).
static func _clear_drafts(root: String) -> void:
	# Les fichiers des programmes arrêtés d'abord.
	Store.Files.held(root, DRAFT)
	for name: String in Folders.names_in(root):
		var draft := root.path_join(name)
		# Sans numéro : d'une version d'avant. Si elle y écrit en ce moment, Windows refuse de le renommer, et il reste.
		if name == DRAFT and Store.delete_folder(draft + "-0") and _rename(draft, draft + "-0"):
			draft += "-0"
		if draft.get_file().begins_with(DRAFT + "-") and not FileAccess.file_exists(draft + ".txt"):
			Store.delete_folder(draft)

# Où écrire une copie avant de lui donner son nom : à chaque programme le sien (0.1.3.6). Au même nom pour tous, deux copies au même endroit se vidaient l'une
# l'autre, et un monde dit « copié » arrivait coupé.
static func _draft(root: String) -> String:
	_clear_drafts(root)
	var draft := root.path_join("%s-%d" % [DRAFT, OS.get_process_id()])
	Store.delete_folder(draft)
	return draft

const NOT_MADE := "La copie n'a pas pu être faite : "
# Il manque des fichiers au monde : sa copie serait incomplète, et prise pour bonne.
const HALF_BACK := "la copie reprise n'a pas pu être finie."

# from : le dossier à copier ; folder : le monde qui garde la copie (le même, sauf dans _folder_back).
static func _make(from: String, folder: String, item: Dictionary, why: String, version: String) -> String:
	last_error = ""
	# Une autre fenêtre écrit peut-être cette note au même instant : la deuxième fois, elle y est.
	if not folder.is_empty() and not _note_home(folder, item) and not _note_home(folder, item):
		last_error = NOT_MADE + Store.Files.why_not(home(folder))
		return ""
	if from.is_empty() or folder.is_empty() or not _has_base(from):
		last_error = "Le dossier du monde est introuvable."
		return ""
	var root := home(folder)
	var mine := Store.Files.hold(root, DRAFT)
	var name := _make_in(root, from, folder, item, why, version)
	Store.Files.release(mine)
	return name

static func _make_in(root: String, from: String, folder: String, item: Dictionary, why: String, version: String) -> String:
	var draft := _draft(root)
	var date := Time.get_datetime_string_from_system()
	var lines := _lines(from)
	var note := {"date": date, "instant": Time.get_unix_time_from_system(), "version": version, "raison": why, "empreinte": _print(lines), "monde": _whole(item)}
	# Dans une instance seulement : la même tant que le monde n'a pas été ouvert, même si monde.json change de forme (listes, ou vrais dossiers).
	if _loose(folder):
		note.partie = _played_print(lines)
	# D'abord à côté, puis à sa place : une copie coupée au milieu n'est jamais prise pour une vraie.
	if not Store.copy_folder(from, draft, [FOLDER]) or not Store.write_json(draft.path_join(NOTE), note, true) or fingerprint(draft) != note.empreinte:
		Store.delete_folder(draft)
		last_error = NOT_MADE + Store.Files.why_not(root, Store.folder_size(from))
		return ""
	var wanted := copy_name(date, version)
	var name := wanted
	var number := 2
	# Une autre fenêtre peut prendre ce nom juste avant nous : alors le suivant.
	while DirAccess.dir_exists_absolute(root.path_join(name)) or not _rename(draft, root.path_join(name)):
		if not DirAccess.dir_exists_absolute(root.path_join(name)):
			Store.delete_folder(draft)
			last_error = "La copie n'a pas pu être rangée."
			return ""
		name = "%s (%d)" % [wanted, number]
		number += 1
	return name

# La copie identique au monde tel qu'il est, ou "". Ses fichiers sont relus : une copie abîmée à la main ne compte pas.
static func same(folder: String) -> String:
	return "" if count(folder) == 0 else _same(folder, _lines(folder))

static func _same(folder: String, lines: PackedStringArray) -> String:
	var root := home(folder)
	var now := _print(lines)
	var played := _played_print(lines)
	var loose := _loose(folder)
	if folder.is_empty() or not DirAccess.dir_exists_absolute(root):
		return ""
	for name in DirAccess.get_directories_at(root):
		if name.begins_with("."):
			continue
		var note := _read(root.path_join(name).path_join(NOTE))
		if str(note.get("empreinte", "")) == now and fingerprint(root.path_join(name)) == now:
			return name
		# Les mêmes réglages, écrits autrement (listes, ou vrais dossiers) : c'est le même monde.
		if loose and str(note.get("partie", played)) == played and _same_settings(folder, root.path_join(name)) and _played_print(_lines(root.path_join(name))) == played:
			return name
	return ""

# Une instance, où monde.json peut changer de forme sans que le monde change.
static func _loose(folder: String) -> bool:
	return not Folders.instance_of(folder).is_empty()

static func _same_settings(folder: String, copy: String) -> bool:
	var first := _read(folder.path_join(Store.BASE_FILE))
	var second := _read(copy.path_join(Store.BASE_FILE))
	return not first.is_empty() and Store.same_json([Store.item_of(first), Store.extras_of(first)], [Store.item_of(second), Store.extras_of(second)])

# Une copie du monde tel qu'il est : celle qui existe déjà, ou une nouvelle.
static func ensure(folder: String, item: Dictionary, why := "") -> String:
	var found := same(folder)
	return found if not found.is_empty() else make(folder, item, why)

static func path_of(folder: String, name: String) -> String:
	return home(folder).path_join(name) if not folder.is_empty() and not name.is_empty() and name == name.get_file() and not name.begins_with(".") else ""

# Seulement une copie faite par le jeu : un dossier du joueur posé à côté d'elles reste. Un raccourci de dossier : lui seul s'en va, jamais ce qu'il montre.
static func remove(folder: String, name: String) -> bool:
	var path := path_of(folder, name)
	if path.is_empty() or not DirAccess.dir_exists_absolute(path) or not Folders.is_copy(path):
		return false
	var root := DirAccess.open(path.get_base_dir())
	if root != null and root.is_link(name):
		return DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK
	# D'abord un nom de brouillon, que rien ne montre ni ne reprend : arrêtée au milieu, elle restait dans la liste, à moitié vide. Ouverte ailleurs, Windows
	# refuse, et elle reste entière. Ce qui n'a pas pu s'effacer part avec les prochains brouillons.
	if not _rename(path, path.get_base_dir().path_join("%s-%d-%d" % [DRAFT, OS.get_process_id(), Time.get_ticks_usec()])):
		return false
	_clear_drafts(path.get_base_dir())
	return true

# Garde les dernières copies (0 : aucune), et celle qu'un choix en attente peut encore reprendre ; renvoie combien ont été
# supprimées. Le monde lui-même n'est jamais touché.
static func keep_last(folder: String, kept: int) -> int:
	var removed := 0
	var waited := pending().map(func(choice: Dictionary) -> String: return choice.copie) if kept > 0 else []
	for copy: Dictionary in list(folder, false).slice(maxi(kept, 0)):
		if not copy.name in waited and remove(folder, copy.name):
			removed += 1
	if kept <= 0 and count(folder) == 0 and recover(folder):
		_drop_home(home(folder))
	return removed

# Plus aucune copie : ce que le jeu a laissé dans leur dossier s'en va, puis lui, s'il est vide. Ce que le joueur y a mis reste, et le dossier avec (0.1.3.6 :
# tout partait, même à travers un raccourci).
static func _drop_home(root: String) -> void:
	if not root.is_absolute_path():
		return
	_clear_drafts(root)
	Store.delete_folder(root.path_join(BACK))
	for name: String in [Folders.COPIES_NOTE, Folders.COPIES_NOTE + ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(root.path_join(name)))
	# Regardé d'abord : Windows enlève un raccourci de dossier même si ce qu'il montre n'est pas vide.
	if Folders.names_in(root).is_empty() and Folders.names_in(root, true).is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(root))

# --- Reprendre une copie ---

# Ce qui est à la racine d'un dossier, « copies » à part.
static func _entries(folder: String) -> Array:
	return Array(DirAccess.get_directories_at(folder)).filter(func(name: String) -> bool: return name != FOLDER) + Array(DirAccess.get_files_at(folder)) if DirAccess.dir_exists_absolute(folder) else []

static func _move(from: String, to: String) -> bool:
	for name: String in _entries(from):
		Store.Files.make_dirs(to)
		if DirAccess.dir_exists_absolute(to.path_join(name)):
			Store.delete_folder(to.path_join(name))
		if not _rename(from.path_join(name), to.path_join(name)):
			return false
	return true

# Une reprise coupée au milieu (jeu fermé, courant coupé) : finie si la copie était prête, annulée sinon. Vrai : rien ne traîne.
# root : ses copies, là où elles sont.
static func recover(folder: String, root := home(folder)) -> bool:
	if folder.is_empty() or not DirAccess.dir_exists_absolute(root):
		return true
	if DirAccess.dir_exists_absolute(root.path_join(READY)):
		return _finish(folder, root)
	if DirAccess.dir_exists_absolute(root.path_join(BEFORE)):
		if not _move(root.path_join(BEFORE), folder):
			return false
		Store.delete_folder(root.path_join(BEFORE))
	if DirAccess.dir_exists_absolute(root.path_join(TRASH)):
		Store.delete_folder(root.path_join(TRASH))
	return true

static func _finish(folder: String, root: String) -> bool:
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
static func _put_back(folder: String, name: String, item: Dictionary, source := path_of(folder, name)) -> bool:
	return _replace_by(folder, source.get_base_dir(), item, func(back: String) -> bool: return Store.copy_folder(source, back, [NOTE]) and fingerprint(back) == fingerprint(source))

# 0.1.4 (#196) : le même chemin pour revenir à une sauvegarde de la partie (session_saves.gd). fill : remplit le dossier donné avec tout le monde, et rend vrai si
# tout y est.
static func replace_by(folder: String, item: Dictionary, fill: Callable) -> bool:
	var root := home(folder)
	var done := _replace_by(folder, root, item, fill)
	# Un monde sans copie de sécurité : le dossier de ses copies n'a servi qu'à ça.
	if count(folder) == 0 and recover(folder, root):
		_drop_home(root)
	return done

static func _replace_by(folder: String, root: String, item: Dictionary, fill: Callable) -> bool:
	# Pendant la reprise, le monde n'a plus son monde.json : le dossier de ses copies (root) est cherché une seule fois, et noté.
	if not _note_home(folder, item):
		return false
	var back := root.path_join(BACK)
	if not recover(folder, root):
		return false
	Store.delete_folder(back)
	if not fill.call(back):
		Store.delete_folder(back)
		return false
	var base := _read(back.path_join(Store.BASE_FILE))
	if base.is_empty():
		Store.delete_folder(back)
		return false
	# Récrit seulement s'il le faut : un monde identique à sa copie se reconnaît alors encore.
	var real := not Folders.data_of(folder).is_empty()
	if str(base.get("nom")) != item.name or str(base.get("id")) != item.id or (real and str(base.get(Store.PLACE)) != folder.get_file()):
		base.nom = item.name
		base.id = item.id
		# De vrais dossiers : le nom du sien d'aujourd'hui, sinon il aurait l'air renommé par le joueur.
		if real:
			base[Store.PLACE] = folder.get_file()
			base.erase(Store.NEXT)
		if not Store.write_json(back.path_join(Store.BASE_FILE), _whole(base), true):
			Store.delete_folder(back)
			return false
	if not _move(folder, root.path_join(BEFORE)) or not _rename(back, root.path_join(READY)):
		recover(folder, root)
		Store.delete_folder(back)
		return false
	if _move(root.path_join(READY), folder):
		_finish(folder, root)
		return true
	# Tout ce qui est dans le monde vient alors de la copie : ça repart, et l'ancien revient.
	if _move(folder, root.path_join(READY)) and _rename(root.path_join(READY), back):
		recover(folder, root)
		Store.delete_folder(back)
	return false

# Le monde redevient cette copie. Ce qu'il est maintenant est gardé d'abord en copie : rien ne se perd.
static func restore(index_path: String, id: String, name: String, why := "avant de reprendre une copie") -> bool:
	last_error = ""
	var at := find(index_path, id)
	if at.is_empty():
		var held := held_there
		at = _damaged(index_path, id, name)
		if at.is_empty() and _wait_for(held):
			return false
	if at.is_empty() or at.folder.is_empty() or not _has_base(path_of(at.folder, name)):
		last_error = "Cette copie n'existe plus."
		return false
	var both := twins(index_path, id)
	if both.size() > 1:
		last_error = TWICE % [both[0], both[1]]
		return false
	if not recover(at.folder):
		last_error = "« %s » : %s" % [at.item.name, HALF_BACK]
		return false
	# Un monde sans monde.json (abîmé) se reprend aussi : le jeu l'aurait refait de la même façon à l'ouverture.
	if not _has_base(at.folder) and at.item.has("seed"):
		Store.write_json(at.folder.path_join(Store.BASE_FILE), Store.base_data(at.item))
	var inner := Folders.worlds_inside(at.folder)
	if inner > 0:
		last_error = "Un autre monde est dans le dossier de « %s » : le sortir d'abord." % at.item.name
		return false
	if ensure(at.folder, at.item, why).is_empty():
		return false
	var item := _item_of(at.folder, name, at.item)
	if not _put_back(at.folder, name, item):
		last_error = "La copie n'a pas pu être reprise ; elle est toujours là, réessayez."
		return false
	if not at.has("inside") and not _read(at.index).get("worlds") is Array:
		last_error = "La liste des mondes est illisible ; le fichier est conservé."
		return false
	if not _store(at, item):
		last_error = "La liste des mondes n'a pas pu être enregistrée."
		return false
	return true

# Un monde abîmé, dans de vrais dossiers : son monde.json ne dit plus rien, son adresse le désigne (world_tree.gd : blocked) et sa copie sait qui il est.
static func _damaged(index_path: String, id: String, name: String) -> Dictionary:
	var data := index_path.get_base_dir()
	if not Folders.on(data):
		return {}
	for each: Dictionary in Folders.scan(data).worlds:
		if each.state != "damaged" or each.held or not id in [each.path, str(each.base.get("id", ""))]:
			continue
		var folder := Folders.worlds_root(data).path_join(each.path)
		var item := _item_of(folder, name, {})
		if not item.get("id") is String or not Store.valid_id(item.id) or not item.get("name") is String or not item.has("seed"):
			return {}
		item.folder = folder.get_file()
		return {"list": "default", "index": index_path, "root": Folders.worlds_root(data), "item": item, "folder": folder, "inside": each.inside}
	return {}

# La ligne du monde au moment de la copie, avec son nom et son dossier d'aujourd'hui.
static func _item_of(folder: String, name: String, now: Dictionary) -> Dictionary:
	var note := _read(path_of(folder, name).path_join(NOTE))
	var item := _dictionary(note.get("monde")).duplicate(true)
	if not item.has("seed"):
		item = _item_from_base(path_of(folder, name))
	if not item.has("seed"):
		item = now.duplicate(true)
	return now_named(item, now)

static func now_named(line: Dictionary, now: Dictionary) -> Dictionary:
	var item := line.duplicate(true)
	for key in ["id", "name", "folder"]:
		if now.has(key):
			item[key] = now[key]
	# Un monde sans « folder » (très ancienne liste) a son dossier à son identifiant : jamais celui du moment de la copie.
	if now.has("id") and not now.has("folder"):
		item.erase("folder")
	return item

# Copie sans copie.json (effacé ou abîmé) : la ligne du monde relue dans son monde.json (Store.base_data).
static func _item_from_base(copy: String) -> Dictionary:
	return Store.item_of(_read(copy.path_join(Store.BASE_FILE)))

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

# Dans de vrais dossiers : [{"folder": le dossier de ses copies dans copie-des-mondes/, "name", "count", "path": son adresse}] ; known : identifiants des
# mondes qui sont là.
static func removed_from(data: String, known: Array) -> Array:
	var result := []
	var kept := Folders.known_copies(data)
	for name: String in kept.names:
		var copy: Dictionary = kept.homes.get(name, {})
		# À sa place, le même monde, ou un monde abîmé : il n'est pas supprimé. Un autre, qui a pris son nom depuis, ne compte pas.
		var there: String = Folders.worlds_root(data).path_join(copy.place)
		var other := str(_read(there.path_join(Store.BASE_FILE)).get("id", copy.id))
		if name.begins_with(".") or copy.id in known or (not copy.place.is_empty() and Folders.is_world(there) and other == copy.id):
			continue
		var path := Folders.copies_root(data).path_join(name)
		var copies := list(path, false)
		if not copies.is_empty():
			result.append({"folder": name, "name": str(copies[0].item.get("name", copy.name)), "count": copies.size(), "path": path})
	return result

# Un monde supprimé revient là où il était rangé, ou directement dans mondes/ si son dossier n'existe plus.
static func _revive_there(index_path: String, home_name: String, name: String) -> String:
	var data := index_path.get_base_dir()
	var from := Folders.copies_root(data).path_join(home_name)
	if home_name.is_empty() or home_name != home_name.get_file() or not _has_base(path_of(from, name)):
		last_error = "Cette copie n'existe plus."
		return ""
	var root := Folders.worlds_root(data)
	var copy: Dictionary = Folders.known_copies(data).homes.get(home_name, {})
	var place := Folders.parent_of(str(copy.get("place", "")))
	if not place.is_empty() and (not DirAccess.dir_exists_absolute(root.path_join(place)) or FileAccess.file_exists(root.path_join(place).path_join(Store.BASE_FILE))):
		place = ""
	var item := _item_of(from, name, {})
	if not item.get("id") is String or not item.has("seed"):
		last_error = "Cette copie ne dit plus de quel monde elle vient."
		return ""
	if not item.get("name") is String or item.name.strip_edges().is_empty():
		item.name = str(copy.get("name", home_name))
	var others := entries(index_path, true)
	var ids := others.map(func(each: Dictionary) -> String: return each.item.id)
	while item.id in ids or not Store.valid_id(item.id):
		item.id = str(randi())
	item.name = _free_name(item.name, others.map(func(each: Dictionary) -> String: return str(each.item.name).to_lower()))
	var home_folder := root.path_join(place)
	item.folder = Store.unique_folder_name(item.name, Folders.taken_in(home_folder))
	var folder := home_folder.path_join(item.folder)
	# D'abord noté : une reprise coupée au milieu se finit à la prochaine ouverture (recover_all).
	if not Folders.write_copies_note(data, home_name, item.id, item.name, Folders.inside(data, folder)) or not _put_back(folder, name, item, path_of(from, name)) or not write_whole(folder, item):
		last_error = "La copie n'a pas pu être reprise ; elle est toujours là, réessayez."
		return ""
	if place.is_empty():
		var saved := _read(index_path)
		if saved.get("worlds") is Array:
			saved.worlds.append(item)
			_write_index(index_path, saved)
	Folders.refresh_names(data)
	return item.id

# --- De <monde>/copies à copie-des-mondes/<monde>, et l'inverse (0.1.3.4, #441) ---

# Les reprises coupées au milieu, dans une instance aux vrais dossiers : le monde n'a alors peut-être plus de monde.json.
static func recover_all(data: String) -> void:
	Folders.forget_copies(data)
	var kept := Folders.known_copies(data)
	for name: String in kept.homes:
		var root := Folders.copies_root(data).path_join(name)
		if [BEFORE, READY].any(func(part: String) -> bool: return DirAccess.dir_exists_absolute(root.path_join(part))):
			var folder := _cut_home(data, kept.homes[name], root)
			if not folder.is_empty():
				recover(folder, root)
		elif DirAccess.dir_exists_absolute(root.path_join(TRASH)):
			Store.delete_folder(root.path_join(TRASH))
	Folders.forget_copies(data)

# Le dossier du monde dont la reprise est coupée ; "" : rien de sûr, rien ne bouge (« Réparer » le dit). Son adresse, notée ou devinée, ne suffit pas : dossier
# déplacé dans l'explorateur, note des copies abîmée, et une moitié du monde irait dans un nouveau dossier, ou dans un autre monde du même nom.
static func _cut_home(data: String, home: Dictionary, root: String) -> String:
	var worlds := Folders.worlds_root(data)
	var folder := worlds.path_join(home.place)
	# Sa fiche n'est pas encore partie, ou est déjà revenue : elle dit où il est.
	var same: Array = [] if home.id.is_empty() else Folders.scan(data).worlds.filter(func(each: Dictionary) -> bool: return str(each.base.get("id", "")) == home.id).map(func(each: Dictionary) -> String: return worlds.path_join(each.path))
	if not same.is_empty():
		return folder if home.sure and folder in same else (same[0] if same.size() == 1 else "")
	# Sinon elle attend avec le reste : le dossier noté, sauf si un autre monde y est, ou si c'est un dossier où ranger des mondes.
	if not _read(folder.path_join(Store.BASE_FILE)).is_empty() or FileAccess.file_exists(folder.path_join(Folders.NOTE)):
		return ""
	if home.sure or _in_list(data, home):
		# Plus là : déplacé par le joueur ; ou pas encore fait, pour un monde supprimé qui revient (il n'avait alors rien à mettre de côté).
		return folder if DirAccess.dir_exists_absolute(folder) or not DirAccess.dir_exists_absolute(root.path_join(BEFORE)) else ""
	return folder if _fits(folder, root) else ""

# Note abîmée : un monde rangé directement dans mondes/ a aussi sa ligne dans worlds.json, avec son identifiant et son dossier.
static func _in_list(data: String, home: Dictionary) -> bool:
	var lines: Variant = _read(data.path_join("worlds.json")).get("worlds")
	return not home.id.is_empty() and lines is Array and lines.any(func(line: Variant) -> bool: return line is Dictionary and str(line.get("id")) == home.id and str(line.get("folder")) == home.place)

# Adresse seulement devinée : ce dossier est là, et il y manque tout ce qui attend.
static func _fits(folder: String, root: String) -> bool:
	if DirAccess.dir_exists_absolute(root.path_join(READY)) or not DirAccess.dir_exists_absolute(folder):
		return false
	return _entries(root.path_join(BEFORE)).all(func(name: String) -> bool: return not DirAccess.dir_exists_absolute(folder.path_join(name)) and not FileAccess.file_exists(folder.path_join(name)))

# Les copies qu'une autre version (0.1.3.2, 0.1.3.3) a mises dans le dossier du monde rejoignent les autres. Faux : last_error, elles restent où elles sont.
static func take_inside(folder: String, item: Dictionary) -> bool:
	var inside := folder.path_join(FOLDER)
	if not DirAccess.dir_exists_absolute(inside):
		return true
	last_error = "Les copies de sécurité de « %s » n'ont pas pu être rangées ; elles sont toujours dans son dossier." % str(item.get("name", folder.get_file()))
	return recover(folder, inside) and _note_home(folder, item) and _gather(inside, home(folder))

# L'inverse, avant de jouer dans une version du jeu qui les cherche dans le monde.
static func put_inside(data: String, folder: String, id: String) -> bool:
	var kept := Folders.known_copies(data)
	if not kept.ids.has(id):
		return true
	var from: String = Folders.copies_root(data).path_join(kept.ids[id])
	last_error = "Les copies de sécurité de « %s » n'ont pas pu être rangées dans son dossier." % folder.get_file()
	if not recover(folder, from) or not _gather(from, folder.path_join(FOLDER)):
		return false
	if not Folders.names_in(from).is_empty():
		return true
	DirAccess.remove_absolute(ProjectSettings.globalize_path(from.path_join(Folders.COPIES_NOTE)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(from))
	Folders.dropped_copies(data, from.get_file())
	return true

static func _gather(from: String, to: String) -> bool:
	_clear_drafts(from)
	Store.delete_folder(from.path_join(BACK))
	for name in DirAccess.get_directories_at(from):
		# Un monde ou un dossier du joueur n'est pas une copie : il reste là.
		if not Folders.is_copy(from.path_join(name)):
			continue
		Store.Files.make_dirs(to)
		var wanted := name
		var number := 2
		var short := RegEx.create_from_string(" \\(\\d+\\)$").sub(name, "")
		while DirAccess.dir_exists_absolute(to.path_join(wanted)):
			wanted = "%s (%d)" % [short, number]
			number += 1
		if not _rename(from.path_join(name), to.path_join(wanted)):
			return false
	# Vide, il s'en va ; un fichier du joueur y resterait.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(from))
	last_error = ""
	return true

# Un monde supprimé dont une autre version a gardé les copies : mondes/<monde>/copies/, sans rien d'autre. path : ce dossier dans mondes/.
static func take_removed(data: String, path: String) -> bool:
	var folder := Folders.worlds_root(data).path_join(path)
	var inside := folder.path_join(FOLDER)
	if not recover(folder, inside):
		return false
	# Une reprise coupée au milieu l'a peut-être fait revenir : il est alors lu comme un monde.
	if _has_base(folder):
		return true
	var item := {}
	for name in DirAccess.get_directories_at(inside):
		if item.is_empty() and not name.begins_with("."):
			item = _dictionary(_read(inside.path_join(name).path_join(NOTE)).get("monde"))
	var known := Folders.known_copies(data)
	var home_name: String = known.ids.get(str(item.get("id", "")), "")
	if home_name.is_empty():
		home_name = Folders.free_home(known.names, path.get_file())
	if not Folders.write_copies_note(data, home_name, str(item.get("id", "")), str(item.get("name", path.get_file())), path) or not _gather(inside, Folders.copies_root(data).path_join(home_name)):
		return false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
	return true

# Un monde supprimé revient dans sa liste, tel que dans cette copie ; renvoie son identifiant, ou "".
static func revive(index_path: String, list_name: String, folder_name: String, name: String) -> String:
	last_error = ""
	if Folders.on(index_path.get_base_dir()):
		return _revive_there(index_path, folder_name, name)
	var all := places(index_path)
	if not all.has(list_name) or not Store.valid_folder_name(folder_name):
		last_error = "Cette copie n'existe plus."
		return ""
	var place: Dictionary = all[list_name]
	var folder: String = place.root.path_join(folder_name)
	if not _has_base(path_of(folder, name)):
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
	# Pas vraiment supprimé : seule sa ligne a disparu de la liste, ses fichiers sont là. Copiés d'abord, comme avant toute reprise.
	recover(folder)
	if not _entries(folder).is_empty():
		if not _has_base(folder):
			Store.write_json(folder.path_join(Store.BASE_FILE), Store.base_data(item))
		if ensure(folder, item, "avant de reprendre une copie").is_empty():
			return ""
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
	var kept := _read(folders_file(index_path))
	var folders := _dictionary(kept.get("folders"))
	var placed := _dictionary(kept.get("placed"))
	for each: Dictionary in entries(index_path, true):
		var item: Dictionary = each.item
		var stats := WorldMetadata.read_stats(each.folder)
		var version := WorldMetadata.world_version(stats)
		var made := str(stats.get("version_creation", ""))
		var place: String = LIST_NAMES[each.list]
		if each.has("inside"):
			place = "Mes mondes" if each.inside.is_empty() else each.inside.replace("/", " › ")
		else:
			var inside: Variant = placed.get(item.id)
			if inside is String and folders.get(each.list) is Array and inside in folders[each.list]:
				place += " › " + inside
		result.append({"id": item.id, "name": item.name, "made": made, "version": version, "place": place,
			"versions": "%s → %s" % [made if not made.is_empty() else "inconnue", version if not version.is_empty() else "inconnue"],
			"lost": stats.is_empty() and FileAccess.file_exists(each.folder.path_join(WorldMetadata.STATS_FILE))})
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
	var all := entries(index_path, true, true)
	if _wait_for(held_there):
		return false
	for at: Dictionary in all:
		# Une ligne au dossier impossible : rien à copier, et elle ne bloque pas les autres.
		if at.folder.is_empty():
			continue
		if not recover(at.folder):
			last_error = "« %s » : %s" % [at.item.name, HALF_BACK]
			return false
		# Celles qu'une autre version a mises dans son dossier comptent aussi.
		if (at.has("inside") or not Folders.during.is_empty()) and not take_inside(at.folder, at.item):
			return false
		if _has_base(at.folder) and ensure(at.folder, at.item, why).is_empty():
			last_error = "« %s » : %s" % [at.item.name, last_error]
			return false
	return true

# Avant la 0.0.5.20, le dossier d'un monde est son identifiant : un autre nom y serait recommencé vide.
const NAMED_FOLDERS := "0.0.5.20"

# Pendant toute une copie, l'instance d'arrivée n'est qu'à elle (0.1.3.6) : le même fichier que « Réparer », la Poubelle et world_layout.gd (_alone), que le launcher
# cherche avant d'y entrer ou d'y lancer une version du jeu (instances.gd). Ouvert, il empêche aussi Windows de la renommer, de la déplacer ou de la jeter.
# Gardé dans batch : il s'en va avec lui. Un programme arrêté le rend aussi (safe_files.gd : held).
class Turn:
	var file: FileAccess
	var instance := false
	# Les programmes notés là, déjà trouvés fermés.
	var closed := {}

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			Store.Files.release(file)

const TAKEN_THERE := "Un autre programme copie ou range déjà des mondes au même endroit : réessaie dans un instant."
const OPEN_THERE := "Le jeu est ouvert là où ces mondes doivent aller : ferme-le, puis réessaie."
const PLACE_THERE := "l'instance d'arrivée"
const GONE_THERE := "L'instance d'arrivée n'est plus à sa place : la copie s'arrête là."
const NO_FOLDER := "Le dossier de %s est introuvable."
const NOT_COPIED := "« %s » n'a pas pu être copié : "
const NOT_SAME := "« %s » n'a pas pu être copié : il a changé pendant la copie. Réessaie."
const NOT_ITS_OWN := "« %s » n'a pas été copié : le dossier à son nom semble être celui d'un autre monde (dossiers échangés dans l'explorateur ?). Remets chacun à sa place, puis réessaie."
const REPLACED := "« %s » a changé pendant la copie : réessaie."

# Faux (last_error) : rien n'a bougé, et les mondes suivants de cette copie ont la même réponse, sans attendre à chacun.
static func _take_turn(there: String, batch: Dictionary) -> bool:
	var wrong: String = batch.get("stop", "")
	if wrong.is_empty():
		wrong = _turn_there(there, batch)
	if wrong.is_empty():
		return true
	batch.erase("turn")
	batch.stop = wrong
	last_error = wrong
	return false

static func _turn_there(there: String, batch: Dictionary) -> String:
	# Une instance s'ouvre par un lien : partie ailleurs, il ne mène plus nulle part, et y écrire ferait un faux dossier à sa place. Jamais DirAccess.open pour le
	# savoir : il échoue aussi à l'instant où une autre fenêtre essaie de la renommer, et que Windows refuse.
	var instance := not Store.Files.found(there.path_join(Folders.INSTANCE)).is_empty()
	if not DirAccess.dir_exists_absolute(there) or (batch.has("turn") and batch.turn.instance and not instance):
		return GONE_THERE
	var place := there.path_join("launcher")
	if not batch.has("turn"):
		var turn := Turn.new()
		# 5 s environ, comme world_layout.gd.
		for time in range(20):
			turn.file = Store.Files.hold(place, Folders.TURN_FILE)
			if turn.file == null:
				return Store.Files.CLOSED % PLACE_THERE
			if not Store.Files.held(place, Folders.TURN_FILE):
				break
			Store.Files.release(turn.file)
			turn.file = null
			OS.delay_msec(randi_range(100, 400))
		if turn.file == null:
			return TAKEN_THERE if Store.Files.can_write(place) else Store.Files.CLOSED % PLACE_THERE
		turn.instance = instance
		batch.turn = turn
	if not _open_there(place, batch.turn.closed):
		return ""
	return OPEN_THERE if Store.Files.can_write(place) else Store.Files.CLOSED % PLACE_THERE

# Une autre fenêtre du jeu y est ouverte, ou une version lancée là par un launcher y joue encore (ses notes, comme trash_bin.gd : _playing).
static func _open_there(place: String, closed: Dictionary) -> bool:
	# Ce programme y est lui-même : l'autre ne peut être que le launcher qui l'a lancé (instances.gd : _take), resté ouvert derrière.
	if not FileAccess.file_exists(place.path_join(Store.Files._held_name(Folders.OPEN_FILE))) and Store.Files.held(place, Folders.OPEN_FILE):
		return true
	for name: String in ["partie-en-cours.json", "retour-en-cours.json", RETURN_FILE]:
		var program := int(_number(_read_note(place.path_join(name)).get("programme")))
		if program <= 0 or program == OS.get_process_id() or closed.has(program):
			continue
		if still_open(place.path_join(name)):
			return true
		closed[program] = true
	return false

# Le monde de ce dossier : [monde.json est là, son identifiant, sa graine] ; null : illisible, ou pas noté (très vieux monde).
static func _who(folder: String) -> Array:
	var base := _read(folder.path_join(Store.BASE_FILE)) if _has_base(folder) else {}
	return [_has_base(folder), base.get("id"), base.get("graine")]

# Un autre monde dans ce dossier depuis le début de la copie : supprimé, puis refait sous le même nom dans une autre fenêtre. Ce qui n'est pas noté ne dit rien.
static func _replaced(before: Array, now: Array) -> bool:
	return before[0] != now[0] or [1, 2].any(func(each: int) -> bool: return before[each] != null and now[each] != null and not Store.same_json(before[each], now[each]))

# Deux dossiers échangés dans l'explorateur (0.1.3.7, #470) : la ligne de l'un, qui ne connaît que le nom de son dossier, donnerait sa graine au terrain de l'autre.
# monde.json dit à qui est ce dossier ; abîmé ou perdu, c'est qu'un autre, ailleurs, dit être ce monde. Dans de vrais dossiers, chacun ne vient que de sa fiche.
static func _not_its_own(at: Dictionary, from_index: String) -> bool:
	if at.has("inside"):
		return false
	if at.who[1] is String:
		return at.who[1] != at.item.id
	return places(from_index).values().any(func(place: Dictionary) -> bool:
		return Folders.names_in(place.root).any(func(name: String) -> bool: return _read(place.root.path_join(name).path_join(Store.BASE_FILE)).get("id") == at.item.id))

# La liste d'arrivée. Illisible (last_error) : {}, elle n'est jamais remplacée par une liste neuve.
static func _list_there(index_path: String) -> Dictionary:
	var data := _read(index_path)
	if data.get("worlds") is Array:
		return data
	if FileAccess.file_exists(index_path):
		last_error = "La liste des mondes d'arrivée est illisible ; le fichier est conservé."
		return {}
	return {"version": 1, "worlds": []}

# Les lignes de cette copie, dans la liste d'arrivée relue au dernier moment : celle qu'un autre programme vient d'y mettre reste. Un jeu d'avant la 0.1.3.6, ouvert
# là malgré tout, récrit la sienne de mémoire : les mondes déjà copiés y reviennent, si leur dossier est toujours là.
static func _add_lines(place: Dictionary, lines: Array) -> bool:
	var data := _list_there(place.index)
	if data.is_empty():
		return false
	var known: Array = data.worlds.map(func(line: Variant) -> String: return str(line.get("id")) if line is Dictionary else "")
	for line: Dictionary in lines:
		var folder := _folder(place.root, line)
		if not line.id in known and DirAccess.dir_exists_absolute(folder) and _who(folder)[1] in [null, line.id]:
			data.worlds.append(line)
	last_error = "La liste des mondes d'arrivée n'a pas pu être enregistrée."
	if not _write_index(place.index, data):
		return false
	last_error = ""
	return true

# version : celle de l'instance d'arrivée. Renvoie le nom du monde là-bas (« Nom (2) » s'il était pris), ou "" (last_error).
# Ses copies de sécurité restent avec l'original.
# batch : le même {} pour tous les mondes d'une même copie : les listes ne se relisent pas à chacun (84 mondes : 13 à 34 s avant). "up" : ceux dont le
# dossier serait trop profond, posés directement dans mondes/. "turn" : l'arrivée réservée (Turn), tant que batch existe.
static func send(from_index: String, id: String, to_index: String, version: String, batch := {}) -> String:
	last_error = ""
	var there := to_index.get_base_dir()
	if not _take_turn(there, batch):
		return ""
	if not batch.has(from_index):
		batch[from_index] = {}
		for each: Dictionary in entries(from_index, true):
			each.who = _who(each.folder)
			batch[from_index][each.item.id] = each
	var at: Dictionary = batch[from_index].get(id, {})
	# Sans monde.json (très vieux monde, fichier perdu), sa ligne suffit : il est refait dans la copie, jamais dans l'original.
	if at.is_empty() or at.folder.is_empty() or not recover(at.folder) or not DirAccess.dir_exists_absolute(at.folder) or not (at.who[0] or at.item.has("seed")):
		last_error = NO_FOLDER % ("ce monde" if at.is_empty() else "« %s »" % at.item.name)
		return ""
	if _replaced(at.who, _who(at.folder)):
		last_error = REPLACED % at.item.name
		return ""
	if _not_its_own(at, from_index):
		last_error = NOT_ITS_OWN % at.item.name
		return ""
	var place: Dictionary = places(to_index).default
	# De vrais dossiers à l'arrivée : le monde y garde sa place, et sa liste ne nomme que ceux posés directement dans mondes/.
	var real := Folders.on(there)
	var layout: GDScript = load(LAYOUT) if real else null
	# Jamais ouverte par le jeu, l'instance n'a pas encore son mondes/dossier.json : une version plus ancienne ne chercherait pas ses mondes (Folders.once).
	if real and (not Folders.set_property(there, "", {}) or not layout.settle(there)):
		last_error = layout.last_error if not layout.last_error.is_empty() else "Impossible d'écrire dans l'instance d'arrivée."
		return ""
	var data := _list_there(place.index)
	if data.is_empty():
		return ""
	if not batch.has("ids"):
		batch.merge({"ids": {}, "names": [], "places": {}, "up": [], "lines": []})
		for other: Dictionary in entries(to_index, true):
			batch.ids[other.item.id] = true
			batch.names.append(str(other.item.name).to_lower())
		if real:
			var found := Folders.scan(there)
			batch.paths = found.worlds.filter(func(each: Dictionary) -> bool: return not each.inside.is_empty()).map(func(each: Dictionary) -> String: return each.path)
			# Une copie arrêtée dans un dossier où celle-ci n'ira pas y a peut-être laissé son brouillon.
			for each: Dictionary in found.folders:
				_clear_drafts(place.root.path_join(each.path))
	var ids: Dictionary = batch.ids
	var names: Array = batch.names
	# Ajoutés par un autre programme depuis le début de la copie.
	for other: Variant in data.worlds:
		if other is Dictionary and not ids.has(str(other.get("id"))):
			ids[str(other.get("id"))] = true
			names.append(str(other.get("name")).to_lower())
	var inside: String = layout.place_in(there, from_index, at, batch.places) if real else ""
	# Trop profond, il ne se verrait plus : directement dans mondes/.
	if not inside.is_empty() and Folders.too_deep(place.root.path_join(inside).path_join("n".repeat(48))):
		inside = ""
		batch.up.append(at.item.name)
	var root: String = place.root.path_join(inside) if not inside.is_empty() else place.root
	var item: Dictionary = at.item.duplicate(true)
	# Une ligne sans graine (liste abîmée) : la fiche du monde la complète.
	if not item.has("seed"):
		item.merge(Store.item_of(_read(at.folder.path_join(Store.BASE_FILE))))
	var taken: Array = Array(DirAccess.get_directories_at(root)) if DirAccess.dir_exists_absolute(root) else []
	while item.id in ids or item.id in taken or not Store.valid_id(item.id):
		item.id = str(randi())
	item.name = _free_name(item.name, names)
	var folder_name: String = item.id
	if Launcher.older(version, NAMED_FOLDERS):
		item.erase("folder")
	else:
		folder_name = Store.unique_folder_name(item.name, taken + Folders.PARTS if real else taken)
		item.folder = folder_name
	# D'abord à côté, relue, puis à sa place : jamais un monde à moitié copié dans la liste.
	var draft := _draft(root)
	var wrong := ""
	if not Store.copy_folder(at.folder, draft, [FOLDER]):
		wrong = NOT_COPIED if not _replaced(at.who, _who(at.folder)) else REPLACED
	elif _replaced(at.who, _who(draft)):
		wrong = REPLACED
	elif fingerprint(draft) != fingerprint(at.folder):
		wrong = NOT_SAME
	elif not _write_sent(draft, item, at.item, real) or not _rename(draft, root.path_join(folder_name)):
		wrong = NOT_COPIED
	if not wrong.is_empty():
		Store.delete_folder(draft)
		var needed := Store.folder_size(at.folder)
		if wrong == NOT_SAME and Store.Files.full(root, needed):
			wrong = NOT_COPIED
		last_error = wrong % at.item.name + (Store.Files.why_not(root, needed) if wrong == NOT_COPIED else "")
		return ""
	ids[item.id] = true
	names.append(item.name.to_lower())
	if not inside.is_empty():
		batch.paths.append(inside.path_join(folder_name))
		Folders.write_names(there, batch.paths)
		return item.name
	batch.lines.append(item)
	if not _add_lines(place, batch.lines):
		batch.lines.erase(item)
		Store.delete_folder(root.path_join(folder_name))
		return ""
	if real:
		layout.keep_exception(there, from_index, at, item.id)
	return item.name

# Le monde.json d'une copie, avec sa ligne de là-bas ; before : celle de l'original. Récrit seulement s'il le faut.
static func _write_sent(draft: String, item: Dictionary, before: Dictionary, real: bool) -> bool:
	if real:
		return write_whole(draft, item)
	var path := draft.path_join(Store.BASE_FILE)
	if FileAccess.file_exists(path) and item.id == before.id and item.name == before.name:
		return true
	var base := _read(path)
	if base.is_empty() and item.has("seed"):
		base = Store.base_data(item)
	base.id = item.id
	base.nom = item.name
	return _write_index(path, base)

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
# unseen : pourquoi l'un d'eux n'a pas pu être regardé ; "" : tous l'ont été. Il est peut-être en danger : before_launch refuse, même s'il se lit de nouveau.
static var unseen := ""

static func at_risk(index_path: String, version: String) -> Array:
	var result := []
	var all := entries(index_path, false, true)
	unseen = "" if held_there.is_empty() else HELD_THERE % held_there[0]
	for at: Dictionary in all:
		var folder: String = at.folder
		if not recover(folder):
			unseen = "« %s » : %s" % [at.item.name, HALF_BACK]
			continue
		if folder.is_empty() or not _has_base(folder):
			continue
		var stats := WorldMetadata.read_stats(folder)
		var seen := WorldMetadata.world_version(stats)
		# Statistiques illisibles : la version est perdue, le monde est peut-être récent ; une copie, par prudence.
		var lost := stats.is_empty() and FileAccess.file_exists(folder.path_join(WorldMetadata.STATS_FILE))
		if lost or Launcher.older(version, seen if not seen.is_empty() else BEFORE_NOTES):
			var lines := _lines(folder)
			result.append({"list": at.list, "id": at.item.id, "name": at.item.name, "folder": folder, "item": at.item, "version": seen, "count": count(folder), "size": size(folder), "same": _same(folder, lines), "print": _print(lines)})
	return result

# Ceux dont une copie de plus doit prévenir.
static func crowded(risk: Array) -> Array:
	return risk.filter(func(each: Dictionary) -> bool: return each.same.is_empty() and each.count >= MANY)

# Copie les mondes en danger et note les listes, pour le retour. Faux : une copie a échoué, ne pas lancer.
static func before_launch(index_path: String, version: String, risk: Array, only_last := false) -> bool:
	if not unseen.is_empty():
		last_error = unseen
		return false
	# Un retour jamais traité (launcher fermé entre-temps) d'abord : ses réglages notés ne doivent pas se perdre.
	if _read_note(return_path()).has("lignes"):
		after_return(index_path)
	last_error = ""
	# S'il n'a pas pu l'être (liste illisible), ses lignes restent notées.
	var before := _read_note(return_path())
	if before.is_empty() and Store.Files.only_held(return_path()):
		last_error = NOT_NOTED
		return false
	var lines := _dictionary(before.get("lignes"))
	var folders := {}
	# Un monde dans deux listes (déplacement coupé en 0.1.3.3) : la dernière, comme avant ; la première peut être son dossier refait vide.
	var all := entries(index_path, false, true)
	if _wait_for(held_there):
		return false
	for at: Dictionary in all:
		lines[at.item.id] = at.item
		folders[at.item.id] = at.folder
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
	if not Store.write_json(return_path(), {"version": version, "mondes": worlds, "lignes": _whole(lines), "choix": _choices(before)}, true):
		last_error = NOT_NOTED
		return false
	return true

const NOT_NOTED := "Le launcher n'a pas pu noter l'état des mondes."

# Le programme lancé (son numéro de processus) : pour savoir s'il tourne encore si le launcher a été fermé entre-temps.
static func note_process(pid: int) -> void:
	var data := _read_note(return_path())
	if not data.is_empty():
		data.programme = pid
		Store.write_json(return_path(), _whole(data), true)

static func waiting() -> bool:
	return FileAccess.file_exists(return_path())

# Essais : le programme de Windows qui dit ce qui tourne.
static var task_list := "tasklist"
# Il a déjà répondu à ce programme-ci.
static var _answers := false

# Le programme noté tourne-t-il encore ? Seulement après une fermeture du launcher (Windows).
static func still_open(note := return_path()) -> bool:
	var pid := int(_read_note(note).get("programme", 0))
	if pid <= 0 or not OS.has_feature("windows"):
		return false
	# Pas pu demander (trop de programmes à la fois) n'est pas « ne joue plus » : redemandé, puis tenu pour ouvert. Là où Windows ne répond jamais, comme avant : plus
	# rien ne pourrait s'y lancer.
	for time in range(3):
		var output := []
		if OS.execute(task_list, ["/FI", "PID eq %d" % pid, "/FO", "CSV", "/NH"], output) == 0:
			_answers = true
			# Windows redonne les numéros : celui du jeu fermé peut être aujourd'hui celui d'OrbMeka Bureau (0.1.3.9).
			var program := "".join(output)
			return program.to_lower().contains("orbmeka") and not Launcher.is_desk(program)
		OS.delay_msec(100)
	return _answers

# Au retour : les réglages que l'ancienne version ne connaissait pas (elle les a oubliés en réécrivant ses listes) reviennent,
# et les mondes joués là-bas attendent un choix. Renvoie les choix à faire. Une liste illisible, ou impossible à écrire : ce qui
# est noté reste, pour réessayer la prochaine fois.
static func after_return(index_path: String) -> Array:
	var data := _read_note(return_path())
	if data.is_empty():
		if waiting() and Store.Files.broken(return_path()):
			_rename(return_path(), return_path() + ".illisible")
		return []
	var version := str(data.get("version", ""))
	var worlds := _dictionary(data.get("mondes"))
	var lines := _dictionary(data.get("lignes"))
	var choices := _choices(data)
	var here := []
	var found := entries(index_path, false, true)
	var whole := held_there.is_empty() and lists_readable(index_path)
	# Un monde noté manque : supprimé là-bas, ou sa liste était tenue juste pendant sa lecture ? Relire le dit ; sinon, ce qui est noté serait oublié.
	var ids := found.map(func(at: Dictionary) -> String: return at.item.id)
	if whole and lines.keys().any(func(id: String) -> bool: return not id in ids):
		whole = entries(index_path, false, true).size() == found.size() and held_there.is_empty()
	for at: Dictionary in found:
		var item: Dictionary = at.item
		here.append(item.id)
		var line := _dictionary(lines.get(item.id))
		if line.is_empty():
			continue
		# Le monde.json de son vrai dossier est tenu : a-t-il été recommencé ailleurs ? La prochaine fois le dira.
		if not at.has("inside") and line.get("folder") is String and line.folder != item.get("folder", item.id):
			var there := _folder(at.root, line).path_join(Store.BASE_FILE)
			if _read(there).is_empty() and Store.Files.only_held(there):
				whole = false
				continue
		var changed := not at.has("inside") and _folder_back(at.root, item, line, version)
		changed = _settings_back(item, line, version) or changed
		var folder: String = at.folder if at.has("inside") else _folder(at.root, item)
		if changed and not _store(at, item):
			whole = false
		var note := _dictionary(worlds.get(item.id))
		if note.is_empty() or folder.is_empty() or _played_print(_lines(folder)) == str(note.get("empreinte")):
			continue
		if not _version_back(folder, str(note.get("version", ""))):
			whole = false
			continue
		# Joué deux fois sans choisir : la copie d'avant la première partie reste celle à reprendre, si elle existe encore.
		var asked := choices.filter(func(each: Dictionary) -> bool: return each.id == item.id and DirAccess.dir_exists_absolute(path_of(folder, each.copie)))
		if asked.is_empty():
			choices = choices.filter(func(each: Dictionary) -> bool: return each.id != item.id)
			if DirAccess.dir_exists_absolute(path_of(folder, str(note.get("copie", "")))):
				choices.append({"id": item.id, "copie": note.copie, "version": version})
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

# La version la plus récente du monde, oubliée si elle n'était que dans « version_ouverture » (mondes d'avant la 0.1.3.2). Faux : ses statistiques sont tenues par
# un autre programme ; récrites, elles perdraient tout le reste.
static func _version_back(folder: String, seen: String) -> bool:
	var stats := WorldMetadata.read_stats(folder)
	if stats.is_empty() and Store.Files.only_held(folder.path_join(WorldMetadata.STATS_FILE)):
		return false
	var now := WorldMetadata.world_version(stats)
	if Launcher.valid_version(seen) and (now.is_empty() or Launcher.older(now, seen)):
		stats.version_monde = seen
		WorldMetadata.write_stats(folder, stats)
	return true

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
	return _choices(_read_note(return_path()))

static func _choices(note: Dictionary) -> Array:
	var choices: Variant = note.get("choix")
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
		if find(index_path, id).is_empty() and _wait_for(held_there):
			return false
		if find(index_path, id).is_empty() and places(index_path).values().any(func(at: Dictionary) -> bool: return FileAccess.file_exists(at.index) and not _read(at.index).get("worlds") is Array):
			last_error = "La liste des mondes est illisible ; le fichier est conservé."
			return false
		if go_back and not restore(index_path, id, choice.copie, "joué dans la " + str(choice.get("version", ""))):
			return false
		var data := _read_note(return_path())
		if data.is_empty():
			last_error = HELD_THERE % RETURN_FILE
			return false
		data.choix = _choices(data).filter(func(each: Dictionary) -> bool: return each.id != id)
		# Une autre version est lancée, son retour pas encore traité : ce qui est noté suit la reprise.
		if go_back and _dictionary(data.get("lignes")).has(id):
			var at := find(index_path, id)
			data.lignes[id] = at.item
			if _dictionary(data.get("mondes")).has(id):
				data.mondes[id].empreinte = _played_print(_lines(at.folder))
		_save_return(data)
		return true
	return false
