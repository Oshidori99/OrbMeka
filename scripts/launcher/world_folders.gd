extends RefCounted
# Les vrais dossiers de mondes d'une instance (0.1.3.4, #441, demande de l'utilisateur) : dans mondes/, des dossiers et des sous-dossiers, autant qu'on veut ;
# un monde est reconnu à son monde.json. Le jeu principal garde ses trois listes : rien ici ne le concerne.
# - mondes/<dossiers…>/<monde>/monde.json : tout ce qu'il faut savoir d'un monde (world_store.gd : full_base) ;
# - mondes/<dossiers…>/dossier.json : les propriétés d'un dossier, valables pour ses sous-dossiers : « versions_securisees » (« oui », ou
#   « principale » : un seul, les anciens mondes y vont tout seuls) et « protege ». Celui de mondes/ : « restent_ici » (anciens mondes ramenés là) ;
# - mondes-copies/<monde>/ : ses copies de sécurité, et copies.json (de quel monde) ;
# - worlds.json : seulement les mondes posés directement dans mondes/, les seuls qu'une autre version du jeu cherche ;
# - mondes-versions.json : seulement les noms des autres, jamais une vraie ligne : le launcher de la 0.1.3.3 les compte, il ne les ouvre pas.
# Le catalogue du jeu : scripts/world/world_tree.gd. Passer des listes aux dossiers, et l'inverse : scripts/world/world_layout.gd.
# Ici, seulement lire et noter, sans rien du jeu : l'écran de départ s'en sert avant tout le reste (instances.gd).
const Launcher = preload("res://scripts/menus/launcher.gd")
const Files = preload("res://scripts/launcher/safe_files.gd")
# Dans le dossier « launcher » d'une instance, un fichier tenu par chaque programme : ceux qui y sont entrés, et celui qui range ses mondes (safe_files.gd :
# hold). Chacun pose le sien, puis regarde celui de l'autre : jamais les deux en même temps.
const OPEN_FILE := "ouverte"
const TURN_FILE := "rangement"
const SINCE := "0.1.3.4"
const WORLDS := "mondes"
const COPIES := "mondes-copies"
const LIST := "worlds.json"
const NAMES := "mondes-versions.json"
const BASE := "monde.json"
const NOTE := "dossier.json"
const COPIES_NOTE := "copies.json"
# Dans chaque copie (world_copies.gd : NOTE).
const COPY_NOTE := "copie.json"
# Ce qui dit qu'un dossier de données est une instance (Instances.NOTE).
const INSTANCE := "instance.json"
const OLD := "versions_securisees"
const MAIN := "principale"
const YES := "oui"
const GUARD := "protege"
const STAY := "restent_ici"
# Le sous-dossier d'une ancienne liste d'où vient ce dossier, quand il a fallu un autre nom : {"dossier": le sien, "sous": celui d'avant} (world_layout.gd).
const BEFORE := "avant"
# Le nom du dossier « Versions sécurisées principale », fait la première fois qu'on en a besoin.
const OLD_NAME := "Versions sécurisées"
const SAFE_NAME := "Sécurisés"
# Les dossiers qu'un monde a dans le sien ; « copies » : ses copies de sécurité, là où les versions 0.1.3.2 et 0.1.3.3 les mettent.
const COPIES_INSIDE := "copies"
const PARTS := ["zones", "eau", COPIES_INSIDE]
# Un fichier d'un monde : sans monde.json, ou s'il est illisible, c'est quand même un monde (abîmé), pas un simple dossier.
const SIGNS := ["joueur.json", "objets.json", "statistiques.json", "animaux.bin"]
# Sans le réglage « chemins longs » de Windows, le moteur ne voit plus ce que contient un dossier dès 253 lettres d'adresse ; dans un monde, il en
# faut 31 de plus (/zones/zone_-48_-48_-48.bin.tmp).
const DEEPEST := 252
const ROOM := DEEPEST - 31

static func knows(version: String) -> bool:
	return not Launcher.older(version, SINCE)

static func read(path: String) -> Dictionary:
	var parser := JSON.new()
	var file := path
	if not FileAccess.file_exists(path):
		# Windows enlève l'ancien fichier juste avant de mettre le nouveau : arrêté entre les deux, il reste celui d'à côté, écrit en entier.
		file = path + ".tmp"
		if not FileAccess.file_exists(file):
			return {}
	if parser.parse(Files.text_of(file)) != OK or not parser.data is Dictionary:
		return {}
	# Écrit à l'instant, il est peut-être à un autre programme, qui va le mettre à sa place lui-même.
	if file != path and Time.get_unix_time_from_system() - FileAccess.get_modified_time(file) > 5.0:
		DirAccess.rename_absolute(ProjectSettings.globalize_path(file), ProjectSettings.globalize_path(path))
	return parser.data

# D'abord à côté, puis à sa place : jamais un fichier à moitié écrit.
static func write(path: String, data: Dictionary) -> bool:
	if not path.is_absolute_path():
		return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	var text := JSON.stringify(data, "\t")
	file.store_string(text)
	file.flush()
	var wrong := file.get_error()
	file.close()
	# Le moteur ne dit pas toujours qu'un petit fichier n'a pas pu s'écrire (disque plein) : sa taille le dit.
	if wrong != OK or not FileAccess.get_size(path + ".tmp") in [-1, text.to_utf8_buffer().size()]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + ".tmp"))
		return false
	return Files.replace(path + ".tmp", path)

# Pendant un changement de version, ce dossier de données est lu comme de vrais dossiers, quoi que dise instance.json (world_layout.gd).
static var during := ""

# Un dossier de données (celui de worlds.json) dont les mondes sont dans de vrais dossiers : une instance en 0.1.3.4 ou plus.
static func on(data: String) -> bool:
	if not during.is_empty() and data == during:
		return true
	var note := read(data.path_join(INSTANCE))
	if note.is_empty() and not FileAccess.file_exists(data.path_join(INSTANCE)):
		return false
	var version := str(note.get("version", ""))
	# Note abîmée : ce qui a déjà été rangé le dit.
	return knows(version) if Launcher.valid_version(version) else once(data)

# Déjà rangée ainsi un jour, même si elle est revenue à une version du jeu plus ancienne : tout le reste de ses dossiers est au joueur.
static func once(data: String) -> bool:
	return FileAccess.file_exists(data.path_join(WORLDS).path_join(NOTE))

# Le dossier de données d'où vient le dossier d'un monde (ou de ses copies), s'il est rangé ainsi ; "" sinon.
static func data_of(folder: String) -> String:
	var path := folder
	while true:
		var parent := path.get_base_dir()
		if parent == path or parent.is_empty():
			return ""
		if path.get_file() in [WORLDS, COPIES] and on(parent):
			return parent
		path = parent
	return ""

# Le dossier de données d'où vient le dossier d'un monde, si ses copies sont à part (mondes-copies/) : de vrais dossiers, ou une instance revenue à une
# version du jeu qui ne les cherche pas dans le monde (avant la 0.1.3.2 ; ou un dossier protégé, qu'aucune ne voit).
static func copies_data(folder: String) -> String:
	var data := data_of(folder)
	if not data.is_empty():
		return data
	data = instance_of(folder)
	# Pendant un changement de version, les mondes encore dans les anciennes listes ont déjà leurs copies à part.
	if not data.is_empty() and data == during:
		return data
	if data.is_empty() or not once(data):
		return ""
	if folder.begins_with(data.path_join(COPIES) + "/") or inside(data, folder).contains("/"):
		return data
	var ready: Variant = read(data.path_join(PLAN)).get("pret")
	return data if ready is String and not ready.is_empty() and ready != WITH_COPIES else ""

# Où sont les mondes pendant le séjour dans une version plus ancienne, et ce qu'elle cherche (world_layout.gd).
const PLAN := "mondes-places.json"
const WITH_COPIES := "listes et copies"

# L'instance qui contient ce dossier, quelle que soit sa version ; "" : le jeu principal.
static func instance_of(folder: String) -> String:
	var path := folder
	while true:
		var parent := path.get_base_dir()
		if parent == path or parent.is_empty():
			return ""
		if FileAccess.file_exists(parent.path_join(INSTANCE)):
			return parent
		path = parent
	return ""

# Dossiers et fichiers, les cachés de Windows aussi : jamais oubliés avant d'effacer ou de compter.
static func names_in(folder: String, files := false) -> Array:
	var dir := DirAccess.open(folder) if DirAccess.dir_exists_absolute(folder) else null
	if dir == null:
		return []
	dir.include_hidden = true
	return Array(dir.get_files() if files else dir.get_directories())

static func worlds_root(data: String) -> String:
	return data.path_join(WORLDS)

# « Souvenirs/Été/T5 » : l'adresse d'un monde ou d'un dossier dans mondes/ ("" : mondes/ lui-même).
static func inside(data: String, folder: String) -> String:
	return folder.trim_prefix(worlds_root(data) + "/") if folder.begins_with(worlds_root(data) + "/") else ("" if folder == worlds_root(data) else folder.get_file())

static func parent_of(path: String) -> String:
	return path.get_base_dir() if path.contains("/") else ""

static func too_deep(folder: String, most := ROOM) -> bool:
	return ProjectSettings.globalize_path(folder).length() > most

# Un dossier.json retouché à la main peut contenir n'importe quoi ; « oui » y vaut true.
static func guard_in(note: Dictionary) -> bool:
	var value: Variant = note.get(GUARD)
	return (value is bool and value) or (value is String and value.strip_edges().to_lower() == YES)

static func old_in(note: Dictionary) -> String:
	var value: Variant = note.get(OLD)
	return value if value is String and value in [YES, MAIN] else ""

# Le dossier d'un monde, même abîmé.
static func is_world(folder: String) -> bool:
	return FileAccess.file_exists(folder.path_join(BASE)) or _looks_like_world(folder)

# --- Lire les dossiers ---

# Tout ce qui est dans mondes/, par nom :
# - "worlds" : [{"path", "inside": son dossier ("" : mondes/), "base": monde.json, "state": "" (lisible), "damaged", "deep" ou "mixed"}] ;
# - "folders" : [{"path", "old": "", YES ou MAIN, "guard", "deep": trop profond, ce qu'il contient ne se voit pas}] ;
# - "copies" : dossiers qui contiennent encore des copies de sécurité rangées comme en 0.1.3.2 et 0.1.3.3 (<monde>/copies), sans leur monde.
# Un monde glissé dans le dossier d'un autre monde y est aussi : « inside » est alors ce monde.
static func scan(data: String) -> Dictionary:
	var result := {"worlds": [], "folders": [], "copies": []}
	if DirAccess.dir_exists_absolute(worlds_root(data)):
		_scan(worlds_root(data), "", result)
	return result

# within : dans le dossier d'un monde, seuls d'autres mondes comptent ; parts : juste sous lui, où « zones », « eau » et « copies » sont à lui.
static func _scan(root: String, place: String, result: Dictionary, within := false, parts := false) -> void:
	var here := root.path_join(place) if not place.is_empty() else root
	var dir := DirAccess.open(here)
	if dir == null:
		return
	dir.include_hidden = true
	var names := Array(dir.get_directories())
	names.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	var among_copies := within and place.get_file().to_lower() == COPIES_INSIDE
	for name: String in names:
		# Un lien peut ramener plus haut : jamais suivi.
		if name.begins_with(".") or dir.is_link(name):
			continue
		var path := place.path_join(name) if not place.is_empty() else name
		var folder := here.path_join(name)
		# Des copies ne sont jamais des mondes ; un simple dossier du joueur qui porterait ce nom, si.
		if among_copies and is_copy(folder):
			continue
		if parts and _is_part(folder):
			continue
		if not within and name.to_lower() == COPIES_INSIDE and not place.is_empty() and _are_copies(folder):
			result.copies.append(place)
			continue
		var base := read(folder.path_join(BASE))
		var whole: bool = base.get("id") is String and base.get("nom") is String and (base.get("graine") is float or base.get("graine") is int)
		if whole or _looks_like_world(folder):
			var state := "mixed" if parts and mixed(folder) else ("deep" if too_deep(folder) else ("" if whole else "damaged"))
			result.worlds.append({"path": path, "inside": place, "base": base, "state": state})
			if not within and names_in(folder).all(func(each: String) -> bool: return each.begins_with(".") or (each.to_lower() in PARTS and _is_part(folder.path_join(each)))):
				continue
			# D'autres dossiers dedans : peut-être un autre monde, glissé là dans l'explorateur ; seulement eux.
			var more := {"worlds": [], "folders": [], "copies": []}
			_scan(root, path, more, true, true)
			result.worlds.append_array(more.worlds)
			continue
		var note := read(folder.path_join(NOTE))
		var deep := too_deep(folder, DEEPEST)
		if not within:
			result.folders.append({"path": path, "old": old_in(note), "guard": guard_in(note), "deep": deep})
		if not deep:
			_scan(root, path, result, within)

# Une copie de sécurité : sa note, ou à défaut son nom (« 2026-12-25 14h30 - version 0.1.3.2 »).
static func is_copy(folder: String) -> bool:
	if FileAccess.file_exists(folder.path_join(COPY_NOTE)):
		return true
	if _copy_name == null:
		_copy_name = RegEx.create_from_string("^\\d{4}-\\d{2}-\\d{2} \\d{2}h\\d{2} - version ")
	return _copy_name.search(folder.get_file()) != null

static var _copy_name: RegEx = null

static func _are_copies(folder: String) -> bool:
	var names := names_in(folder)
	return not names.is_empty() and names.all(func(name: String) -> bool: return name.begins_with(".") or is_copy(folder.path_join(name)))

# « zones », « eau » ou « copies », juste sous un monde : à lui, et non un autre monde de ce nom glissé là dans l'explorateur.
static func _is_part(folder: String) -> bool:
	var name := folder.get_file().to_lower()
	if not name in PARTS or not read(folder.path_join(BASE)).is_empty():
		return false
	return name != COPIES_INSIDE or names_in(folder).is_empty() or _are_copies(folder)

# Un monde de ce nom, fondu par Windows avec le terrain ou l'eau de celui où il a été glissé : le déplacer les prendrait à l'autre.
static func mixed(folder: String) -> bool:
	match folder.get_file().to_lower():
		"zones":
			return names_in(folder, true).any(func(name: String) -> bool: return name.begins_with("zone_") or name == "modifications.json")
		"eau":
			return names_in(folder, true).any(func(name: String) -> bool: return name in ["lacs.json", "cases.json"])
	return false

# Combien de mondes glissés dans le dossier de celui-ci (explorateur), « zones » et « eau » compris.
static func worlds_inside(folder: String) -> int:
	return inner_worlds(folder).size() if not data_of(folder).is_empty() else 0

# Leurs adresses, à partir de ce dossier.
static func inner_worlds(folder: String) -> Array:
	var more := {"worlds": [], "folders": [], "copies": []}
	_scan(folder, "", more, true, true)
	for place: String in ["zones", "eau"]:
		if DirAccess.dir_exists_absolute(folder.path_join(place)) and _is_part(folder.path_join(place)):
			_scan(folder, place, more, true)
	return more.worlds.map(func(each: Dictionary) -> String: return each.path)

static func _looks_like_world(folder: String) -> bool:
	if SIGNS.any(func(name: String) -> bool: return FileAccess.file_exists(folder.path_join(name))):
		return true
	# Un dossier du joueur peut s'appeler « zones » : seulement s'il contient du terrain.
	var zones := folder.path_join("zones")
	return DirAccess.dir_exists_absolute(zones) and Array(DirAccess.get_files_at(zones)).any(func(name: String) -> bool: return name.begins_with("zone_") or name == "modifications.json")

# Les noms que le jeu donne lui-même à ce que contient un monde : jamais celui d'un nouveau monde ni d'un nouveau dossier (demande de l'utilisateur, 25.12).
static func reserved(name: String) -> bool:
	return name.strip_edges().to_lower() in PARTS

static func reserved_text(name: String) -> String:
	return "« %s » est réservé au jeu : essayez « %s- »." % [name.strip_edges(), name.strip_edges()]

# Les noms déjà pris dans un dossier, et ceux du jeu.
static func taken_in(folder: String) -> Array:
	return names_in(folder) + PARTS

# Combien de mondes, sans rien lire du jeu.
static func count(data: String) -> int:
	return scan(data).worlds.size()

# --- Les propriétés d'un dossier ---

static func property(data: String, path: String) -> Dictionary:
	return read(worlds_root(data).path_join(path).path_join(NOTE))

# values : seulement ce qui change ; null enlève. Ce que cette version ne connaît pas reste.
static func set_property(data: String, path: String, values: Dictionary) -> bool:
	var place := worlds_root(data).path_join(path)
	var note := read(place.path_join(NOTE))
	var before := note.duplicate()
	# Illisible, il est gardé à côté avant d'être récrit.
	if note.is_empty() and not values.is_empty() and FileAccess.file_exists(place.path_join(NOTE)):
		DirAccess.rename_absolute(ProjectSettings.globalize_path(place.path_join(NOTE)), ProjectSettings.globalize_path(place.path_join(NOTE) + ".illisible-" + Time.get_datetime_string_from_system().replace(":", "-")))
	for key: String in values:
		if values[key] == null:
			note.erase(key)
		else:
			note[key] = values[key]
	if note == before and FileAccess.file_exists(place.path_join(NOTE)):
		return true
	if not note.has("format"):
		note.format = 1
	return write(place.path_join(NOTE), note)

# --- Les copies de sécurité d'un monde ---

# Gardé d'une lecture à l'autre, tant que mondes-copies/ a les mêmes dossiers : {dossier de données: known_copies}.
static var _kept := {}

# {"names": dossiers de mondes-copies/, "ids": {identifiant du monde: dossier}, "worlds": {adresse du monde dans mondes/, en minuscules: dossier},
# "homes": {dossier: {"id", "name", "place": adresse du monde}}}.
static func known_copies(data: String) -> Dictionary:
	var root := data.path_join(COPIES)
	var names := Array(DirAccess.get_directories_at(root)) if DirAccess.dir_exists_absolute(root) else []
	names.sort()
	var kept: Dictionary = _kept.get(data, {})
	if not kept.is_empty() and kept.names == names:
		return kept
	kept = {"names": names, "ids": {}, "worlds": {}, "homes": {}}
	for name: String in names:
		var note := read(root.path_join(name).path_join(COPIES_NOTE))
		if not note.get("id") is String:
			# Note effacée à la main : chaque copie dit aussi de quel monde elle vient.
			for copy in DirAccess.get_directories_at(root.path_join(name)):
				var line: Variant = read(root.path_join(name).path_join(copy).path_join(COPY_NOTE)).get("monde")
				if line is Dictionary and line.get("id") is String:
					note = {"id": line.id, "monde": line.get("name", name), "dossier": name}
					break
		_learn(kept, name, note)
	_kept[data] = kept
	return kept

static func _learn(kept: Dictionary, name: String, note: Dictionary) -> void:
	var home := {"id": str(note.get("id", "")), "name": str(note.get("monde", name)), "place": str(note.get("dossier", name))}
	kept.homes[name] = home
	if not home.id.is_empty() and not kept.ids.has(home.id):
		kept.ids[home.id] = name
	kept.worlds[home.place.to_lower()] = name

static func forget_copies(data: String) -> void:
	_kept.erase(data)

# Un seul dossier de copies a changé (note) ou s'en va ({}) : le reste est encore bon (84 mondes relus à chaque monde : 3,7 s de trop).
static func _changed_copies(data: String, name: String, note := {}) -> void:
	var kept: Dictionary = _kept.get(data, {})
	if kept.is_empty():
		return
	for key: String in ["ids", "worlds"]:
		for each: String in kept[key].keys():
			if kept[key][each] == name:
				kept[key].erase(each)
	kept.homes.erase(name)
	if note.is_empty():
		kept.names.erase(name)
		return
	if not name in kept.names:
		kept.names.append(name)
		kept.names.sort()
	_learn(kept, name, note)

# Ce dossier de copies est vide et parti.
static func dropped_copies(data: String, name: String) -> void:
	if DirAccess.dir_exists_absolute(data.path_join(COPIES).path_join(name)):
		forget_copies(data)
	else:
		_changed_copies(data, name)

# Le dossier des copies d'un monde (folder : le sien, ou déjà celui de ses copies). Pas encore fait : là où il sera.
static func copies_of(data: String, folder: String) -> String:
	var root := data.path_join(COPIES)
	if folder.begins_with(root + "/"):
		return folder
	var id := str(read(folder.path_join(BASE)).get("id", ""))
	var kept := known_copies(data)
	# Sans monde.json : une reprise coupée au milieu, ou un monde abîmé ; ses copies savent où il est.
	var name: String = kept.ids.get(id, "") if not id.is_empty() else kept.worlds.get(inside(data, folder).to_lower(), "")
	return root.path_join(name if not name.is_empty() else free_name(kept.names, folder.get_file()))

# De quel monde sont ces copies : noté avant d'en faire une, et avant d'en reprendre une.
static func note_copies(data: String, folder: String, id: String, name: String) -> bool:
	if folder.begins_with(data.path_join(COPIES) + "/"):
		return true
	var kept := known_copies(data)
	var home: String = kept.ids.get(id, "")
	if home.is_empty():
		home = copies_of(data, folder).get_file()
	# Pendant le séjour dans une ancienne version, sa place d'avant reste notée.
	var known: Dictionary = kept.homes.get(home, {})
	return write_copies_note(data, home, id, name, str(known.get("place", inside(data, folder))) if data_of(folder).is_empty() else inside(data, folder))

static func write_copies_note(data: String, home: String, id: String, name: String, place: String) -> bool:
	var path := data.path_join(COPIES).path_join(home).path_join(COPIES_NOTE)
	var note := read(path)
	var wanted := {"id": id, "monde": name, "dossier": place}
	if wanted.keys().all(func(key: String) -> bool: return note.get(key) is String and note[key] == wanted[key]):
		return true
	note.merge(wanted, true)
	if not write(path, note):
		forget_copies(data)
		return false
	_changed_copies(data, home, note)
	return true

# Un dossier a changé de nom ou de place : les copies des mondes qui y sont, ou qui y étaient, le suivent.
static func move_copies(data: String, from: String, to: String) -> void:
	var homes: Dictionary = known_copies(data).homes
	for name: String in homes:
		var home: Dictionary = homes[name]
		if home.place.begins_with(from + "/"):
			write_copies_note(data, name, home.id, home.name, to + home.place.trim_prefix(from))

# « T5 », ou « T5 (2) »… ; 40 lettres au plus : l'adresse d'une copie reste courte.
static func free_name(taken: Array, name: String) -> String:
	var lowered := taken.map(func(each: String) -> String: return each.to_lower())
	var base := name.left(40).rstrip(" .")
	var result := base
	var number := 2
	while result.to_lower() in lowered:
		result = "%s (%d)" % [base, number]
		number += 1
	return result

# --- Pour le launcher de la 0.1.3.3 ---

# Les noms des mondes rangés dans des dossiers : il compte ce que contient cette liste, et n'ouvre que de vraies lignes.
static func write_names(data: String, paths: Array) -> bool:
	var path := data.path_join(NAMES)
	var kept: Variant = read(path).get("worlds")
	# De vraies lignes : des mondes d'une ancienne liste, pas encore rangés. Cette liste est la seule à les connaître.
	if kept is Array and kept.any(func(each: Variant) -> bool: return each is Dictionary):
		return true
	if paths.is_empty():
		return not FileAccess.file_exists(path) or DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK
	var names := paths.map(func(each: String) -> String: return each.replace("/", " › "))
	names.sort()
	return (kept is Array and kept == names) or write(path, {"version": 1, "worlds": names})

# D'après ce qui est sur le disque (après une copie venue d'une autre instance).
static func refresh_names(data: String) -> bool:
	return write_names(data, scan(data).worlds.filter(func(each: Dictionary) -> bool: return not each.inside.is_empty()).map(func(each: Dictionary) -> String: return each.path))

# Encore de vraies lignes, ou de vrais dossiers, à l'ancienne place : une instance pas encore rangée (world_layout.gd : settle).
static func unsettled(data: String) -> bool:
	if ["mondes-securises.json", "mondes-dossiers.json", PLAN].any(func(name: String) -> bool: return FileAccess.file_exists(data.path_join(name))):
		return true
	if FileAccess.file_exists(data.path_join(NAMES)):
		var kept: Variant = read(data.path_join(NAMES)).get("worlds")
		if not kept is Array or kept.any(func(each: Variant) -> bool: return not each is String):
			return true
	return ["mondes-securises", "mondes-versions"].any(func(name: String) -> bool:
		return not names_in(data.path_join(name)).is_empty())
