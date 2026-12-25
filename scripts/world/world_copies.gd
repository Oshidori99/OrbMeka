extends RefCounted
# Copies des mondes (0.1.3.2, #440) : dans le dossier du monde, une copie par dossier :
#   <monde>/copies/<date> <heure> - version <X.Y.Z>/   (tout le monde, sauf « copies »), et copie.json : date, version, raison,
#   la ligne du monde dans la liste (réglages) et l'empreinte de ses fichiers (une copie identique n'est jamais refaite).
# Jamais effacées toutes seules. Une copie effacée à la main dans l'explorateur disparaît simplement de la liste.
# Dans une instance en 0.1.3.4 ou plus (#441), les copies sont à part, dans mondes-copies/<monde>/ (home ; format : world_folders.gd), et un monde peut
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

static func _read(path: String) -> Dictionary:
	var parser := JSON.new()
	if FileAccess.file_exists(path) and parser.parse(Store.Files.text_of(path)) == OK and parser.data is Dictionary:
		return parser.data
	return {}

# Faux : une de ses listes est là mais ne se lit pas (abîmée) ; ses mondes ne sont alors dans aucun compte.
static func lists_readable(index_path: String) -> bool:
	return not places(index_path).values().any(func(place: Dictionary) -> bool: return FileAccess.file_exists(place.index) and not _read(place.index).get("worlds") is Array)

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

# Tous les mondes : [{"list", "index", "root", "item", "folder"}] ; dans de vrais dossiers, aussi "inside" (son dossier dans mondes/). hidden : aussi ceux
# d'un dossier protégé, dans une instance revenue à une version du jeu qui ne les voit pas. each_line : un monde dans deux listes (déplacement coupé
# au milieu) y est deux fois.
static func entries(index_path: String, hidden := false, each_line := false) -> Array:
	var result := []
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
			if not seen.has(item.id) or (each_line and not real):
				seen[item.id] = true
				result.append({"list": list_name, "index": all[list_name].index, "root": all[list_name].root, "item": item, "folder": _folder(all[list_name].root, item)})
	if hidden and not real and Folders.once(data):
		_from_folders(result, seen, all.default, {}, data, true)
	return result

static func _from_folders(result: Array, seen: Dictionary, place: Dictionary, lines: Dictionary, data: String, only_inside: bool) -> void:
	for each: Dictionary in Folders.scan(data).worlds:
		if each.state != "" or seen.has(each.base.id) or (only_inside and each.inside.is_empty()):
			continue
		var item := Store.item_of(each.base)
		if each.inside.is_empty():
			item.merge(lines.get(item.id, {}), true)
		item.folder = each.path.get_file()
		seen[item.id] = true
		result.append({"list": "default", "index": place.index, "root": place.root, "item": item, "folder": Folders.worlds_root(data).path_join(each.path), "inside": each.inside})

# Un seul monde de entries (hidden compris), ou {}.
static func find(index_path: String, id: String) -> Dictionary:
	for each: Dictionary in entries(index_path, true):
		if each.item.id == id:
			return each
	return {}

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
			data.worlds[index] = item
	return _write_index(at.index, data)

# Tout ce qu'il faut savoir d'un monde dans son monde.json ; récrit seulement s'il change.
static func write_whole(folder: String, item: Dictionary) -> bool:
	var path := folder.path_join(Store.BASE_FILE)
	var base := _read(path)
	var wanted := Store.full_base(item, Store.extras_of(base))
	return Store.same_json(base, wanted) or Store.write_json(path, _whole(wanted), true)

# Avant de changer un monde de place sous un autre nom de dossier : coupé entre les deux, ce n'est pas le joueur qui l'a renommé (world_tree.gd : _name_of).
static func note_next(folder: String, name: String) -> bool:
	var path := folder.path_join(Store.BASE_FILE)
	var base := _read(path)
	if not base.get(Store.PLACE) is String or base[Store.PLACE] == name:
		return true
	base[Store.NEXT] = name
	return Store.write_json(path, _whole(base), true)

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
	var root := home(folder)
	if folder.is_empty() or not DirAccess.dir_exists_absolute(root):
		return 0
	return Array(DirAccess.get_directories_at(root)).filter(func(name: String) -> bool: return not name.begins_with(".") and FileAccess.file_exists(root.path_join(name).path_join(Store.BASE_FILE))).size()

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
	if not folder.is_empty() and not _note_home(folder, item):
		last_error = "La copie n'a pas pu être faite (place sur le disque ?)."
		return ""
	var root := home(folder)
	var draft := root.path_join(DRAFT)
	if from.is_empty() or folder.is_empty() or not FileAccess.file_exists(from.path_join(Store.BASE_FILE)):
		last_error = "Le dossier du monde est introuvable."
		return ""
	Store.delete_folder(draft)
	var date := Time.get_datetime_string_from_system()
	var lines := _lines(from)
	var note := {"date": date, "instant": Time.get_unix_time_from_system(), "version": version, "raison": why, "empreinte": _print(lines), "monde": _whole(item)}
	# Dans une instance seulement : la même tant que le monde n'a pas été ouvert, même si monde.json change de forme (listes, ou vrais dossiers).
	if _loose(folder):
		note.partie = _played_print(lines)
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
		Store.delete_folder(home(folder))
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
	# Pendant la reprise, le monde n'a plus son monde.json : le dossier de ses copies (source) est cherché une seule fois, et noté.
	if not _note_home(folder, item):
		return false
	var root := source.get_base_dir()
	var back := root.path_join(BACK)
	if not recover(folder, root):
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
		at = _damaged(index_path, id, name)
	if at.is_empty() or at.folder.is_empty() or not FileAccess.file_exists(path_of(at.folder, name).path_join(Store.BASE_FILE)):
		last_error = "Cette copie n'existe plus."
		return false
	recover(at.folder)
	# Un monde sans monde.json (abîmé) se reprend aussi : le jeu l'aurait refait de la même façon à l'ouverture.
	if not FileAccess.file_exists(at.folder.path_join(Store.BASE_FILE)) and at.item.has("seed"):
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
		if each.state != "damaged" or not id in [each.path, str(each.base.get("id", ""))]:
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

# Dans de vrais dossiers : [{"folder": le dossier de ses copies dans mondes-copies/, "name", "count", "path": son adresse}] ; known : identifiants des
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
		var path := data.path_join(Folders.COPIES).path_join(name)
		var copies := list(path, false)
		if not copies.is_empty():
			result.append({"folder": name, "name": str(copies[0].item.get("name", copy.name)), "count": copies.size(), "path": path})
	return result

# Un monde supprimé revient là où il était rangé, ou directement dans mondes/ si son dossier n'existe plus.
static func _revive_there(index_path: String, home_name: String, name: String) -> String:
	var data := index_path.get_base_dir()
	var from := data.path_join(Folders.COPIES).path_join(home_name)
	if home_name.is_empty() or home_name != home_name.get_file() or not FileAccess.file_exists(path_of(from, name).path_join(Store.BASE_FILE)):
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

# --- De <monde>/copies à mondes-copies/<monde>, et l'inverse (0.1.3.4, #441) ---

# Les reprises coupées au milieu, dans une instance aux vrais dossiers : le monde n'a alors peut-être plus de monde.json.
static func recover_all(data: String) -> void:
	Folders.forget_copies(data)
	var kept := Folders.known_copies(data)
	for name: String in kept.homes:
		var root := data.path_join(Folders.COPIES).path_join(name)
		if [BEFORE, READY, TRASH].any(func(part: String) -> bool: return DirAccess.dir_exists_absolute(root.path_join(part))):
			recover(Folders.worlds_root(data).path_join(kept.homes[name].place), root)
	Folders.forget_copies(data)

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
	var from: String = data.path_join(Folders.COPIES).path_join(kept.ids[id])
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
	for name in [DRAFT, BACK]:
		Store.delete_folder(from.path_join(name))
	for name in DirAccess.get_directories_at(from):
		# Un monde ou un dossier du joueur n'est pas une copie : il reste là.
		if not Folders.is_copy(from.path_join(name)):
			continue
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(to))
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
	if FileAccess.file_exists(folder.path_join(Store.BASE_FILE)):
		return true
	var item := {}
	for name in DirAccess.get_directories_at(inside):
		if item.is_empty() and not name.begins_with("."):
			item = _dictionary(_read(inside.path_join(name).path_join(NOTE)).get("monde"))
	var known := Folders.known_copies(data)
	var home_name: String = known.ids.get(str(item.get("id", "")), "")
	if home_name.is_empty():
		home_name = Folders.free_name(known.names, path.get_file())
	if not Folders.write_copies_note(data, home_name, str(item.get("id", "")), str(item.get("name", path.get_file())), path) or not _gather(inside, data.path_join(Folders.COPIES).path_join(home_name)):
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
	for at: Dictionary in entries(index_path, true, true):
		# Une ligne au dossier impossible : rien à copier, et elle ne bloque pas les autres.
		if at.folder.is_empty():
			continue
		if not recover(at.folder):
			last_error = "« %s » : la copie reprise n'a pas pu être finie." % at.item.name
			return false
		# Celles qu'une autre version a mises dans son dossier comptent aussi.
		if (at.has("inside") or not Folders.during.is_empty()) and not take_inside(at.folder, at.item):
			return false
		if FileAccess.file_exists(at.folder.path_join(Store.BASE_FILE)) and ensure(at.folder, at.item, why).is_empty():
			last_error = "« %s » : %s" % [at.item.name, last_error]
			return false
	return true

# Avant la 0.0.5.20, le dossier d'un monde est son identifiant : un autre nom y serait recommencé vide.
const NAMED_FOLDERS := "0.0.5.20"

# version : celle de l'instance d'arrivée. Renvoie le nom du monde là-bas (« Nom (2) » s'il était pris), ou "" (last_error).
# Ses copies de sécurité restent avec l'original.
# batch : le même {} pour tous les mondes d'une même copie : les listes ne se relisent pas à chacun (84 mondes : 13 à 34 s avant). "up" : ceux dont le
# dossier serait trop profond, posés directement dans mondes/.
static func send(from_index: String, id: String, to_index: String, version: String, batch := {}) -> String:
	last_error = ""
	if not batch.has(from_index):
		batch[from_index] = {}
		for each: Dictionary in entries(from_index, true):
			batch[from_index][each.item.id] = each
	var at: Dictionary = batch[from_index].get(id, {})
	if at.is_empty() or at.folder.is_empty() or not recover(at.folder) or not FileAccess.file_exists(at.folder.path_join(Store.BASE_FILE)):
		last_error = "Le dossier de ce monde est introuvable."
		return ""
	var place: Dictionary = places(to_index).default
	# De vrais dossiers à l'arrivée : le monde y garde sa place, et sa liste ne nomme que ceux posés directement dans mondes/.
	var there := to_index.get_base_dir()
	var real := Folders.on(there)
	var layout: GDScript = load(LAYOUT) if real else null
	# Jamais ouverte par le jeu, l'instance n'a pas encore son mondes/dossier.json : une version plus ancienne ne chercherait pas ses mondes (Folders.once).
	if real and (not Folders.set_property(there, "", {}) or not layout.settle(there)):
		last_error = layout.last_error if not layout.last_error.is_empty() else "Impossible d'écrire dans l'instance d'arrivée."
		return ""
	var data := _read(place.index)
	if not data.get("worlds") is Array:
		if FileAccess.file_exists(place.index):
			last_error = "La liste des mondes d'arrivée est illisible ; le fichier est conservé."
			return ""
		data = {"version": 1, "worlds": []}
	if not batch.has("ids"):
		batch.merge({"ids": {}, "names": [], "places": {}, "up": []})
		for other: Dictionary in entries(to_index, true):
			batch.ids[other.item.id] = true
			batch.names.append(str(other.item.name).to_lower())
		if real:
			batch.paths = Folders.scan(there).worlds.filter(func(each: Dictionary) -> bool: return not each.inside.is_empty()).map(func(each: Dictionary) -> String: return each.path)
	var ids: Dictionary = batch.ids
	var names: Array = batch.names
	var inside: String = layout.place_in(there, from_index, at, batch.places) if real else ""
	# Trop profond, il ne se verrait plus : directement dans mondes/.
	if not inside.is_empty() and Folders.too_deep(place.root.path_join(inside).path_join("n".repeat(48))):
		inside = ""
		batch.up.append(at.item.name)
	var root: String = place.root.path_join(inside) if not inside.is_empty() else place.root
	var item: Dictionary = at.item.duplicate(true)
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
	var draft: String = root.path_join(DRAFT)
	Store.delete_folder(draft)
	var whole := Store.copy_folder(at.folder, draft, [FOLDER]) and fingerprint(draft) == fingerprint(at.folder)
	if whole and real:
		whole = write_whole(draft, item)
	elif whole and (item.id != at.item.id or item.name != at.item.name):
		var base := _read(draft.path_join(Store.BASE_FILE))
		base.id = item.id
		base.nom = item.name
		whole = Store.write_json(draft.path_join(Store.BASE_FILE), _whole(base), true)
	if not whole or not _rename(draft, root.path_join(folder_name)):
		Store.delete_folder(draft)
		last_error = "« %s » n'a pas pu être copié (place sur le disque ?)." % at.item.name
		return ""
	ids[item.id] = true
	names.append(item.name.to_lower())
	if not inside.is_empty():
		batch.paths.append(inside.path_join(folder_name))
		Folders.write_names(there, batch.paths)
		return item.name
	data.worlds.append(item)
	if not _write_index(place.index, data):
		Store.delete_folder(root.path_join(folder_name))
		last_error = "La liste des mondes d'arrivée n'a pas pu être enregistrée."
		return ""
	if real:
		layout.keep_exception(there, from_index, at, item.id)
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
	for at: Dictionary in entries(index_path, false, true):
		var folder: String = at.folder
		recover(folder)
		if folder.is_empty() or not FileAccess.file_exists(folder.path_join(Store.BASE_FILE)):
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
	# Un retour jamais traité (launcher fermé entre-temps) d'abord : ses réglages notés ne doivent pas se perdre.
	if _read(return_path()).has("lignes"):
		after_return(index_path)
	last_error = ""
	# S'il n'a pas pu l'être (liste illisible), ses lignes restent notées.
	var lines := _dictionary(_read(return_path()).get("lignes"))
	var folders := {}
	# Un monde dans deux listes (déplacement coupé en 0.1.3.3) : la dernière, comme avant ; la première peut être son dossier refait vide.
	for at: Dictionary in entries(index_path, false, true):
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
	var whole := lists_readable(index_path)
	for at: Dictionary in entries(index_path, false, true):
		var item: Dictionary = at.item
		here.append(item.id)
		var line := _dictionary(lines.get(item.id))
		if line.is_empty():
			continue
		var changed := not at.has("inside") and _folder_back(at.root, item, line, version)
		changed = _settings_back(item, line, version) or changed
		var folder: String = at.folder if at.has("inside") else _folder(at.root, item)
		if changed and not _store(at, item):
			whole = false
		var note := _dictionary(worlds.get(item.id))
		if note.is_empty() or folder.is_empty() or _played_print(_lines(folder)) == str(note.get("empreinte")):
			continue
		_version_back(folder, str(note.get("version", "")))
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
