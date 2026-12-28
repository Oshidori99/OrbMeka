extends RefCounted
# Les vrais dossiers de mondes d'une instance (0.1.3.4, #441, demande de l'utilisateur) : dans mondes/, des dossiers et des sous-dossiers, autant qu'on veut ;
# un monde est reconnu à son monde.json. Le jeu principal garde ses trois listes : rien ici ne le concerne.
# - mondes/<dossiers…>/<monde>/monde.json : tout ce qu'il faut savoir d'un monde (world_store.gd : full_base) ;
# - mondes/<dossiers…>/dossier.json : les propriétés d'un dossier, valables pour ses sous-dossiers : « versions_securisees » (« oui », ou
#   « principale » : un seul, les anciens mondes y vont tout seuls) et « protege ». Celui de mondes/ : « restent_ici » (anciens mondes ramenés là).
#   0.1.3.6 (#449) : un sous-dossier fait exception au dossier du dessus (« protege » : false, « versions_securisees » : « non », et « exception_dans ») ;
# - copie-des-mondes/<monde>/ (0.1.3.6 ; mondes-copies avant) : ses copies de sécurité, et copies.json (de quel monde) ;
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
const COPIES := "copie-des-mondes"
# Son nom pour les versions du jeu 0.1.3.4 et 0.1.3.5, et celles d'avant : une instance dans une de ces versions le garde (copies_name).
const OLD_COPIES := "mondes-copies"
const NAMED_SINCE := "0.1.3.6"
const INSTANCES := "res://scripts/launcher/instances.gd"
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
const NO := "non"
# L'adresse du dossier du dessus quand le joueur a choisi « Non » : l'exception ne vaut que là (no_in).
const EXCEPT := "exception_dans"
# Les deux propriétés dont un sous-dossier hérite : leur nom dans "folders" (scan) → dans dossier.json.
const PROPERTIES := {"guard": GUARD, "old": OLD}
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

# Vrai : seulement regarder (file_rules.gd : pending) ; read ne remet alors aucun .tmp à sa place.
static var still := false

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
	if file != path and not still and Time.get_unix_time_from_system() - FileAccess.get_modified_time(file) > 5.0:
		DirAccess.rename_absolute(ProjectSettings.globalize_path(file), ProjectSettings.globalize_path(path))
	return parser.data

# Là, mais read n'en tire rien : abîmé, ou tenu par un autre programme. Ce qu'il disait n'est plus connu (0.1.3.7, #470).
static func unsure(path: String) -> bool:
	var file := path if FileAccess.file_exists(path) else path + ".tmp"
	var parser := JSON.new()
	return FileAccess.file_exists(file) and (parser.parse(Files.text_of(file)) != OK or not parser.data is Dictionary)

# D'abord à côté, puis à sa place : jamais un fichier à moitié écrit.
static func write(path: String, data: Dictionary) -> bool:
	if not path.is_absolute_path():
		return false
	Files.make_dirs(path.get_base_dir())
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	# Tous les chiffres d'un nombre : une valeur d'une version plus récente était arrondie à 14.
	var text := JSON.stringify(data, "\t", true, true)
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
		if path.get_file() in [WORLDS, COPIES, OLD_COPIES] and on(parent):
			return parent
		path = parent
	return ""

# Le dossier de données d'où vient le dossier d'un monde, si ses copies sont à part (copie-des-mondes/) : de vrais dossiers, ou une instance revenue à une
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
	if in_copies(data, folder) or inside(data, folder).contains("/"):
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
	return wide(ProjectSettings.globalize_path(folder)) > most

# La longueur d'une adresse comme Windows la compte (0.1.3.7, #470) : un émoji y vaut deux lettres. À comparer à DEEPEST, ROOM ou Instances.MOST, jamais length().
static func wide(text: String) -> int:
	return text.to_utf16_buffer().size() / 2

# Un dossier.json retouché à la main peut contenir n'importe quoi ; « oui » y vaut true.
static func guard_in(note: Dictionary) -> bool:
	var value: Variant = note.get(GUARD)
	return (value is bool and value) or (value is String and value.strip_edges().to_lower() == YES)

static func old_in(note: Dictionary) -> String:
	var value: Variant = note.get(OLD)
	return value if value is String and value in [YES, MAIN] else ""

static func _says_no(value: Variant) -> bool:
	return (value is bool and not value) or (value is String and value.strip_edges().to_lower() == NO)

# Ce que ce dossier refuse du dossier du dessus : "guard", "old". Rangé ailleurs, même dans l'explorateur, il ne refuse plus rien : ses mondes ne
# deviennent jamais supprimables sans que le joueur l'ait choisi pour cet endroit-là. Avant la 0.1.3.6, le jeu lit ces « non » comme rien : protégé.
static func no_in(note: Dictionary, path: String) -> Array:
	var said: Variant = note.get(EXCEPT)
	if not said is String or said.is_empty() or said.to_lower() != parent_of(path).to_lower():
		return []
	return PROPERTIES.keys().filter(func(key: String) -> bool: return _says_no(note.get(PROPERTIES[key])))

# À écrire (set_property) pour que ce dossier refuse ces propriétés-là du dossier « above », et aucune autre.
static func only_no(note: Dictionary, keys: Array, above: String) -> Dictionary:
	var values := {EXCEPT: null if keys.is_empty() else above}
	for key: String in PROPERTIES:
		if key in keys:
			values[PROPERTIES[key]] = false if key == "guard" else NO
		elif _says_no(note.get(PROPERTIES[key])):
			values[PROPERTIES[key]] = null
	return values

# La seule règle d'héritage : un dossier a sa propriété, sinon celle du dossier du dessus, sauf s'il la refuse. key : "guard" ou "old" ; folders : ceux de
# scan, dans leur ordre. {adresse: {"from": le dossier d'où elle vient ("" : il ne l'a pas), "no": celui qui la refuse, lui ou un du dessus ("" : aucun)}}.
static func rules(folders: Array, key: String) -> Dictionary:
	var result := {}
	for each: Dictionary in folders:
		var above: Dictionary = result.get(parent_of(each.path), {"from": "", "no": ""})
		if (each[key] is bool and each[key]) or (each[key] is String and not each[key].is_empty()):
			result[each.path] = {"from": each.path, "no": ""}
		elif key in each.no and not above.from.is_empty():
			result[each.path] = {"from": "", "no": each.path}
		else:
			result[each.path] = above
	return result

# Quels dossiers sont protégés, exceptions comprises : {adresse: vrai ou faux}.
static func guards(folders: Array) -> Dictionary:
	return _given(rules(folders, "guard"))

# Pareil pour « Versions sécurisées » (principale comprise).
static func olds(folders: Array) -> Dictionary:
	return _given(rules(folders, "old"))

static func _given(found: Dictionary) -> Dictionary:
	var result := {}
	for path: String in found:
		result[path] = not found[path].from.is_empty()
	return result

# Un monde glissé dans le dossier d'un autre (« Souvenirs/T5 ») suit le vrai dossier où est cet autre. given : guards ou olds ; place : "inside" de scan.
static func holds(given: Dictionary, place: String) -> bool:
	var path := place
	while not path.is_empty() and not given.has(path):
		path = parent_of(path)
	return given.get(path, false)

# Le dossier d'un monde, même abîmé.
static func is_world(folder: String) -> bool:
	return FileAccess.file_exists(folder.path_join(BASE)) or _looks_like_world(folder)

# --- Lire les dossiers ---

# Tout ce qui est dans mondes/, par nom :
# - "worlds" : [{"path", "inside": son dossier ("" : mondes/), "base": monde.json, "state": "" (lisible), "damaged", "deep" ou "mixed",
#   "held": un autre programme tient son monde.json, qui n'est ni abîmé ni absent}] ;
# - "folders" : [{"path", "old": "", YES ou MAIN, "guard", "no": ce qu'il refuse du dossier du dessus (no_in), "deep": trop profond, ce qu'il contient ne se
#   voit pas, "unsure": son dossier.json ne se lit pas ; par prudence, il est protégé}] : ses propres propriétés ; ce qui vaut vraiment : guards, olds ;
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
		var held := base.is_empty() and Files.only_held(folder.path_join(BASE))
		if held:
			base = read(folder.path_join(BASE))
			held = base.is_empty()
		var whole: bool = base.get("id") is String and base.get("nom") is String and (base.get("graine") is float or base.get("graine") is int)
		if whole or held or _looks_like_world(folder):
			var state := "mixed" if parts and mixed(folder) else ("deep" if too_deep(folder) else ("" if whole else "damaged"))
			result.worlds.append({"path": path, "inside": place, "base": base, "state": state, "held": held})
			if not within and names_in(folder).all(func(each: String) -> bool: return each.begins_with(".") or (each.to_lower() in PARTS and _is_part(folder.path_join(each)))):
				continue
			# D'autres dossiers dedans : peut-être un autre monde, glissé là dans l'explorateur ; seulement eux.
			var more := {"worlds": [], "folders": [], "copies": []}
			_scan(root, path, more, true, true)
			result.worlds.append_array(more.worlds)
			continue
		var note := read(folder.path_join(NOTE))
		var lost := not within and note.is_empty() and unsure(folder.path_join(NOTE))
		var deep := too_deep(folder, DEEPEST)
		if not within:
			result.folders.append({"path": path, "old": old_in(note), "guard": guard_in(note) or lost, "no": no_in(note, path), "deep": deep, "unsure": lost})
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
	if note.is_empty() and unsure(place.path_join(NOTE)):
		var there := FileAccess.file_exists(place.path_join(NOTE))
		# Rien à y changer : il reste tel quel. Celui de mondes/ doit être là (once).
		if values.is_empty() and (there or not path.is_empty()):
			return true
		# Il est gardé à côté avant d'être récrit ; tenu par un autre programme, rien ne s'écrit par-dessus.
		if Files.set_aside(place.path_join(NOTE) + ("" if there else ".tmp")).is_empty():
			return false
		# Il disait peut-être « protégé » : le dossier le reste, sauf si c'est justement ce que le joueur change (0.1.3.7, #470).
		if not path.is_empty() and not values.has(GUARD):
			note[GUARD] = true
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

# Le nom de leur dossier, pour cette version du jeu. Dans l'ancien dossier des instances, une 0.1.3.5 les cherche encore.
static func copies_name(version: String) -> String:
	return OLD_COPIES if (Launcher.valid_version(version) and Launcher.older(version, NAMED_SINCE)) or load(INSTANCES).in_old_place() else COPIES

# Leur dossier : celui qui est là, quel que soit son nom ; sinon, là où il sera.
static func copies_root(data: String) -> String:
	var new := DirAccess.dir_exists_absolute(data.path_join(COPIES))
	if new != DirAccess.dir_exists_absolute(data.path_join(OLD_COPIES)):
		return data.path_join(COPIES if new else OLD_COPIES)
	return data.path_join(copies_name(str(read(data.path_join(INSTANCE)).get("version", ""))))

# Cette version peut-elle être lancée ? La 0.1.3.4 et la 0.1.3.5 ne connaissent que l'ancien nom. Depuis, les deux se lisent : le nouveau n'est jamais obligé.
static func copies_ready(data: String, version: String) -> bool:
	return copies_name(version) == COPIES or misnamed_copies(data, version).is_empty()

# Le nouveau nom a 3 lettres de plus. Un monde au nom très long, chez un joueur au nom très long : Windows ne lirait plus ses copies ; elles gardent l'ancien,
# exprès. 72 : la fin de la plus longue adresse, « /2026-12-26 14h30 - version 0.1.3.36 (12)/zones/zone_-48_-6_-48.bin.tmp ».
# seen_from : l'adresse par où le jeu les ouvre, si ce n'est pas data ; le lien d'une instance est souvent plus long que son vrai dossier.
static func copies_too_long(data: String, seen_from := "") -> bool:
	var whole := ProjectSettings.globalize_path(data if seen_from.is_empty() else seen_from)
	return not DirAccess.dir_exists_absolute(data.path_join(COPIES)) and names_in(data.path_join(OLD_COPIES)).any(func(name: String) -> bool:
		return wide(whole.path_join(COPIES).path_join(name)) + 72 > DEEPEST)

static func in_copies(data: String, folder: String) -> bool:
	return [COPIES, OLD_COPIES].any(func(name: String) -> bool: return folder.begins_with(data.path_join(name) + "/"))

# L'autre dossier, celui que cette version ne cherche pas, a encore des copies (world_layout.gd : name_copies) ; "" : tout est bien nommé.
static func misnamed_copies(data: String, version: String) -> String:
	var name := copies_name(version)
	var other := data.path_join(OLD_COPIES if name == COPIES else COPIES)
	if not DirAccess.dir_exists_absolute(other) or (DirAccess.dir_exists_absolute(data.path_join(name)) and names_in(other).is_empty()):
		return ""
	return other

# Gardé d'une lecture à l'autre, tant que copie-des-mondes/ a les mêmes dossiers : {dossier de données: known_copies}.
static var _kept := {}

# {"names": dossiers de copie-des-mondes/, "ids": {identifiant du monde: dossier}, "worlds": {adresse du monde dans mondes/, en minuscules: dossier},
# "homes": {dossier: {"id", "name", "place": adresse du monde, "sure": faux si cette adresse est seulement devinée}}}.
static func known_copies(data: String) -> Dictionary:
	var root := copies_root(data)
	var names := Array(DirAccess.get_directories_at(root)) if DirAccess.dir_exists_absolute(root) else []
	names.sort()
	var kept: Dictionary = _kept.get(data, {})
	if not kept.is_empty() and kept.names == names:
		return kept
	kept = {"names": names, "ids": {}, "worlds": {}, "homes": {}}
	for name: String in names:
		var note := read(root.path_join(name).path_join(COPIES_NOTE))
		var sure: bool = note.get("dossier") is String and _is_place(note.dossier)
		if note.has("dossier") and not sure:
			note.erase("dossier")
		if not note.get("id") is String:
			# Note effacée à la main : chaque copie dit aussi de quel monde elle vient.
			for copy in DirAccess.get_directories_at(root.path_join(name)):
				var line: Variant = read(root.path_join(name).path_join(copy).path_join(COPY_NOTE)).get("monde")
				if line is Dictionary and line.get("id") is String:
					note = {"id": line.id, "monde": line.get("name", name), "dossier": name}
					break
		_learn(kept, name, note)
		kept.homes[name].sure = sure
	_kept[data] = kept
	return kept

# Une adresse dans mondes/ : jamais plus haut, ni ailleurs (note abîmée ou changée à la main).
static func _is_place(place: String) -> bool:
	return not place.contains(":") and not place.contains("\\") and Array(place.split("/")).all(func(part: String) -> bool: return not part.strip_edges().trim_suffix(".").trim_suffix(".").is_empty())

static func _learn(kept: Dictionary, name: String, note: Dictionary) -> void:
	var home := {"id": str(note.get("id", "")), "name": str(note.get("monde", name)), "place": str(note.get("dossier", name)), "sure": true}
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
	if DirAccess.dir_exists_absolute(copies_root(data).path_join(name)):
		forget_copies(data)
	else:
		_changed_copies(data, name)

# Le dossier des copies d'un monde (folder : le sien, ou déjà celui de ses copies). Pas encore fait : là où il sera.
static func copies_of(data: String, folder: String) -> String:
	if in_copies(data, folder):
		return folder
	var id := str(read(folder.path_join(BASE)).get("id", ""))
	var kept := known_copies(data)
	# Sans monde.json : une reprise coupée au milieu, ou un monde abîmé ; ses copies savent où il est.
	var name: String = kept.ids.get(id, "") if not id.is_empty() else kept.worlds.get(inside(data, folder).to_lower(), "")
	return copies_root(data).path_join(name if not name.is_empty() else free_home(kept.names, Files.allowed(folder.get_file())))

# De quel monde sont ces copies : noté avant d'en faire une, et avant d'en reprendre une.
static func note_copies(data: String, folder: String, id: String, name: String) -> bool:
	if in_copies(data, folder):
		return true
	var kept := known_copies(data)
	var home: String = kept.ids.get(id, "")
	if home.is_empty():
		home = copies_of(data, folder).get_file()
	# Pendant le séjour dans une ancienne version, sa place d'avant reste notée.
	var known: Dictionary = kept.homes.get(home, {})
	return write_copies_note(data, home, id, name, str(known.get("place", inside(data, folder))) if data_of(folder).is_empty() else inside(data, folder))

static func write_copies_note(data: String, home: String, id: String, name: String, place: String) -> bool:
	var path := copies_root(data).path_join(home).path_join(COPIES_NOTE)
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
	var base := Files.short(name, 40).rstrip(" .")
	var result := base
	var number := 2
	while result.to_lower() in lowered:
		result = "%s (%d)" % [base, number]
		number += 1
	return result

# Pour un dossier de copies : 3 lettres de moins, celles que le nouveau nom de leur dossier a en plus ; la plus longue adresse reste la même.
static func free_home(taken: Array, name: String) -> String:
	return free_name(taken, Files.short(name, 40 - COPIES.length() + OLD_COPIES.length()))

# --- Pour le launcher de la 0.1.3.3 ---

# Les noms des mondes rangés dans des dossiers : il compte ce que contient cette liste, et n'ouvre que de vraies lignes.
static func write_names(data: String, paths: Array) -> bool:
	var path := data.path_join(NAMES)
	var kept: Variant = read(path).get("worlds")
	# De vraies lignes : des mondes d'une ancienne liste, pas encore rangés. Cette liste est la seule à les connaître.
	if kept is Array and kept.any(func(each: Variant) -> bool: return each is Dictionary):
		return true
	if kept == null and Files.only_held(path):
		return false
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
