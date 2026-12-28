extends "res://scripts/world/world_catalog.gd"
# Le catalogue des mondes d'une instance (0.1.3.4, #441) : tous ses mondes, dans leurs vrais dossiers (format : scripts/launcher/world_folders.gd).
# Il se comporte comme celui du jeu principal (world_catalog.gd) : mêmes fonctions, mêmes lignes ; seule change la place de chaque monde.
# Règles (sécurité des mondes, demande de l'utilisateur) :
# - monde.json dit tout d'un monde, même ce que cette version ne connaît pas : il est écrit avant que la liste (worlds.json) ne change ;
# - un monde quitte la liste AVANT que son dossier ne bouge, et n'y entre qu'APRÈS : une ancienne version recrée vide un monde listé sans dossier ;
# - un monde introuvable, illisible ou trop profond est montré (blocked), jamais recréé, jamais effacé.
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Layout = preload("res://scripts/world/world_layout.gd")
const MAX_FOLDER := 32
# Un monde supprimé change d'abord de nom : coupé au milieu, il ne revient jamais à moitié effacé (fini à la prochaine lecture).
const GOING := ".supprime-"
const RESERVED := "^(?i)(con|prn|aux|nul|com\\d|lpt\\d)(\\..*)?$"

var data := ""
# Identifiant → dossier où il est rangé (« Souvenirs/Été » ; "" : directement dans mondes/).
var places := {}
# Tous les dossiers, dans l'ordre de l'écran : [{"path", "old", "guard", "no", "deep", "unsure"}] (leurs propres propriétés ; celles d'un parent : old_of, guard_of).
var folders: Array = []:
	set(value):
		folders = value
		_rules = {}
# Ce qui vaut vraiment pour chacun (Folders.rules), gardé tant qu'ils n'ont pas été relus : {"guard" ou "old": ...}.
var _rules := {}
# Ce qui est là, mais ne peut pas s'ouvrir ici : [{"id", "name", "place", "folder": son adresse ("" : introuvable), "why": "future", "damaged", "deep" ou "lost"}].
var blocked: Array = []
# Parmi eux, les noms de ceux dont un autre programme tient le monde.json : rien n'est changé, il se relira.
var held: Array = []
# La liste (worlds.json) était tenue pendant la lecture : jamais récrite avant d'être relue (_list_again).
var _list_held := false
# Où créer le prochain monde (le dossier ouvert à l'écran).
var create_in := ""
# Anciens mondes ramenés par le joueur directement dans mondes/ : jamais rangés tout seuls.
var stays: Array = []
# Lignes de worlds.json dont le dossier est introuvable : gardées, montrées.
var _lost: Array = []
# Celles des mondes posés dans mondes/ que cette version ne sait pas ouvrir : gardées telles quelles.
var _apart: Array = []
# Ce qui est écrit dans chaque monde.json : {identifiant: ligne} ; et ce qu'il contient que cette version ne connaît pas.
var _written := {}
var _extras := {}
# Les choix d'une version plus récente, montrés ici comme le choix d'origine, mais jamais oubliés : {identifiant: {réglage: [le vrai, celui qu'on montre]}}.
var _newer := {}
# Vrai : ces mondes viennent peut-être d'une version plus récente (world_layout.gd : careful). Tout ce que celle-ci ne comprend pas y reste, d'un genre inconnu compris
# (0.1.3.11, #495) : _bases, ce que disait chaque monde.json, et _said, chaque ligne de la liste.
var _careful := false
var _bases := {}
var _said := {}
# Vrai pendant la lecture : chaque monde vient d'être vu à sa place, mais son monde.json ne dit pas encore tout (identifiant en double, fichier refait).
var _reading := false

func _load_worlds() -> void:
	data = storage_path.get_base_dir()
	worlds_root = Folders.worlds_root(data)
	_careful = Layout.careful(data)
	if Folders.unsettled(data) and not Layout.settle(data):
		_tell("Des mondes ne sont pas encore rangés : %s Rien n'est perdu, le jeu réessaiera." % Layout.last_error)
	Layout.name_copies(data)
	Copies.recover_all(data)
	_read_folders()

func _migrate_folders() -> void:
	pass

# Un message de plus, jamais à la place d'un autre (0.1.3.7).
func _tell(words: String) -> void:
	if not words.is_empty() and not words in load_notice:
		load_notice = (load_notice + "\n" + words).strip_edges()

# Relit tout sur le disque (le joueur a pu ranger dans l'explorateur).
func reload() -> void:
	worlds = []
	unreadable_worlds = []
	load_error = ""
	load_notice = ""
	repair_note = ""
	_load_worlds()

func _read_folders() -> void:
	places = {}
	blocked = []
	held = []
	_list_held = false
	_lost = []
	_apart = []
	_written = {}
	_extras = {}
	_newer = {}
	_bases = {}
	Folders.set_property(data, "", {})
	for name: String in _names_at(worlds_root):
		if name.begins_with(GOING):
			Store.delete_folder(worlds_root.path_join(name))
	var found := Folders.scan(data)
	if not found.copies.is_empty():
		# Des mondes supprimés dans une autre version du jeu, dont les copies restent.
		for path: String in found.copies:
			Copies.take_removed(data, path)
		found = Folders.scan(data)
	folders = found.folders
	_one_main()
	var kept_there: Variant = Folders.property(data, "").get(Folders.STAY)
	stays = kept_there.filter(func(id: Variant) -> bool: return id is String) if kept_there is Array else []
	var lines := _lines()
	_said = lines if _careful else {}
	var ids := {}
	# Les mondes dont la fiche se lit en entier, où qu'ils soient : leur ligne n'est pour aucun autre (0.1.3.7, #470 : deux dossiers échangés dans l'explorateur).
	var known := {}
	for each: Dictionary in found.worlds:
		if each.state != "damaged":
			known[str(each.base.get("id", ""))] = true
	var loaded: Array[Dictionary] = []
	# Deux mondes au même identifiant (dossier copié dans l'explorateur, ou monde recréé vide par une ancienne version) : l'original le garde.
	for each: Dictionary in _originals_first(found.worlds, lines):
		var folder: String = worlds_root.path_join(each.path)
		var name: String = each.path.get_file()
		var at_root: bool = each.inside.is_empty()
		var base: Dictionary = each.base
		var line: Dictionary = lines.get(str(base.get("id", "")), {})
		if each.held:
			# Ni mis de côté, ni refait d'après sa ligne, qui dit moins que lui.
			line = _line_at(lines, name, ids.merged(known)) if at_root else {}
			held.append(str(line.get("name", name)))
			blocked.append({"id": str(line.get("id", each.path)), "name": held.back(), "place": each.inside, "folder": folder, "why": "damaged"})
			ids[blocked.back().id] = true
			if not line.is_empty():
				_apart.append(line)
			continue
		if each.state == "damaged" and at_root and _careful and not base.is_empty() and _is_later(folder):
			# Elle se lit, mais cette version ne la comprend pas : jamais refaite.
			line = {}
		elif each.state == "damaged" and at_root:
			line = _line_at(lines, name, ids.merged(known))
			_set_aside(folder, line)
		# La liste n'est plus à jour que ce monde que si une autre version l'a écrit (elle y garde ce que monde.json oublie).
		var whole := Store.item_of(base)
		if not _careful or not base.get(Store.PLACE) is String:
			whole.merge(line, at_root and not base.get(Store.PLACE) is String)
		var item := _item_from(whole)
		if each.state in ["deep", "mixed"] or item.is_empty() or not Store.valid_id(item.id):
			var id := str(base.get("id", line.get("id", "")))
			# Sans identifiant lisible, son adresse le désigne.
			blocked.append({"id": id if not id.is_empty() and not ids.has(id) else each.path, "name": str(base.get("nom", line.get("name", name))), "place": each.inside, "folder": folder, "why": _why(each, base)})
			if at_root and lines.has(id) and not ids.has(id):
				_apart.append(lines[id])
			ids[id] = true
			continue
		item.name = _name_of(base, name, item.name, line)
		if ids.has(item.id):
			item.id = _new_id(ids)
		ids[item.id] = true
		item.folder = name
		places[item.id] = each.inside
		_extras[item.id] = Store.extras_of(base)
		_newer[item.id] = _not_understood(whole, item) if _careful else _unknown_choices(whole, item)
		if _careful and each.state != "damaged":
			_bases[item.id] = base
		if Store.same_json(base, _whole(item)):
			_written[item.id] = item.duplicate(true)
		loaded.append(item)
	var order := lines.keys()
	var rank := func(item: Dictionary) -> int: return order.find(item.id) if item.id in order else order.size()
	var positions := {}
	for index in range(found.worlds.size()):
		positions[found.worlds[index].path] = index
	loaded.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var first: int = rank.call(a)
		var second: int = rank.call(b)
		return positions.get(_path_of(a), 0) < positions.get(_path_of(b), 0) if first == second else first < second)
	worlds = loaded
	for id: String in lines:
		if not ids.has(id):
			_lost.append(lines[id])
			blocked.append({"id": id, "name": str(lines[id].get("name", id)), "place": "", "folder": "", "why": "lost"})
	if not held.is_empty():
		_tell("« %s » : un autre programme s'en sert. Rien n'y est changé ; rouvre « Mes mondes » dans un instant." % " », « ".join(held))
	# Ce qui a changé dans l'explorateur est noté tout de suite : la liste ne nomme plus que ce qui est vraiment là.
	_reading = true
	if not _save_worlds():
		_tell(last_error)
	_reading = false
	var wrong := ""
	for item in worlds:
		if not Copies.take_inside(_item_folder(item), item):
			wrong = Copies.last_error
	_tell(wrong)
	var unsure := folders.filter(func(each: Dictionary) -> bool: return each.unsure).map(func(each: Dictionary) -> String: return "« %s »" % each.path.get_file())
	if not unsure.is_empty():
		_tell("%s : dossier.json ne se lit plus. Par prudence, ce dossier est protégé ; choisir « Protégé : Oui » ou « Non » le refait." % ", ".join(unsure))
	# Un dossier de mondes a toujours son dossier.json (celui du joueur, sans monde, reste tel quel) : sans lui, la 0.1.3.3 effacerait tout le dossier avec
	# des copies de sécurité qui s'y seraient perdues (essais du 25.12).
	for each: Dictionary in folders:
		if count_in(each.path) > 0:
			Folders.set_property(data, each.path, {})

func _path_of(item: Dictionary) -> String:
	return Folders.inside(data, _item_folder(item))

# Les lignes de worlds.json : {identifiant: ligne}. Illisible : mis de côté ; ici, chaque monde sait tout de lui-même.
func _lines() -> Dictionary:
	var result := {}
	if not FileAccess.file_exists(storage_path):
		return result
	var whole := Folders.read(storage_path)
	if whole.is_empty() and Store.Files.only_held(storage_path):
		whole = Folders.read(storage_path)
		_list_held = whole.is_empty()
		if _list_held:
			return result
	var saved: Variant = whole.get("worlds")
	if not saved is Array:
		var kept := storage_path + ".illisible-" + Time.get_datetime_string_from_system().replace(":", "-")
		DirAccess.rename_absolute(ProjectSettings.globalize_path(storage_path), ProjectSettings.globalize_path(kept))
		load_notice = "La liste des mondes était illisible : mise de côté (%s) et refaite d'après leurs dossiers." % kept.get_file()
		return result
	for line: Variant in saved:
		if not line is Dictionary or not line.get("id") is String or not line.get("name") is String:
			unreadable_worlds.append(line)
		elif not result.has(line.id):
			# Deux fois le même monde : une seule ligne, l'autre resterait quand il change de dossier.
			result[line.id] = line
	return result

# La ligne d'un monde posé dans mondes/ dont le monde.json manque ou ne se lit plus : la liste sait encore ce qu'il était.
static func _line_at(lines: Dictionary, folder: String, taken: Dictionary) -> Dictionary:
	for line: Dictionary in lines.values():
		if str(line.get("folder", line.id)).to_lower() == folder.to_lower() and not taken.has(line.id):
			return line
	return {}

# Un monde.json illisible n'est jamais effacé : mis de côté dans le dossier du monde, et refait d'après la liste, comme avant.
func _set_aside(folder: String, line: Dictionary) -> void:
	var path := folder.path_join(Store.BASE_FILE)
	if line.is_empty() or not FileAccess.file_exists(path):
		return
	var kept := path + ".illisible-" + Time.get_datetime_string_from_system().replace(":", "-")
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(kept)) == OK:
		repair_note = "« %s » : Fichier illisible mis de côté : %s ; recréé depuis la liste des mondes." % [line.name, kept.get_file()]

# D'abord l'original de chaque identifiant. Cette organisation note le nom du dossier (« dossier ») : un monde recréé vide par une ancienne version ne l'a
# pas ; puis celui que ses copies connaissent, celui qui a gardé son nom, celui de la liste.
func _originals_first(found: Array, lines: Dictionary) -> Array:
	var kept := Folders.known_copies(data)
	var points := {}
	var order := {}
	for index in range(found.size()):
		var each: Dictionary = found[index]
		var id := str(each.base.get("id", ""))
		var count := 0
		if each.base.get(Store.PLACE) is String:
			count += 8
		if kept.ids.has(id) and kept.homes[kept.ids[id]].place == each.path:
			count += 4
		if str(each.base.get(Store.PLACE, "")) == each.path.get_file():
			count += 2
		if each.inside.is_empty() and str(lines.get(id, {}).get("folder", "")) == each.path:
			count += 1
		points[each.path] = count
		order[each.path] = index
	var result := found.duplicate()
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return order[a.path] < order[b.path] if points[a.path] == points[b.path] else points[a.path] > points[b.path])
	return result

# La ligne d'un monde ; {} : illisible pour cette version.
static func _item_from(whole: Dictionary) -> Dictionary:
	var item := whole.duplicate()
	item.erase("folder")
	return _entry(item)

static func _unknown_choices(whole: Dictionary, item: Dictionary) -> Dictionary:
	var result := {}
	for key: String in ["game_mode", "death_items"] + TIME_OPTIONS.keys():
		if whole.get(key) is String and whole[key] != item.get(key):
			result[key] = [whole[key], item.get(key)]
	return result

# Pareil, pour tout ce que _entry change ou oublie : {réglage: [le vrai, celui qu'on montre]}, ou {réglage: {ce qu'il contient: [le vrai, celui qu'on montre]}}.
static func _not_understood(whole: Dictionary, item: Dictionary) -> Dictionary:
	var result := {}
	for key: String in whole:
		if key in ["id", "name", "folder"] or _same(whole[key], item.get(key)):
			continue
		if whole[key] is Dictionary and (item.get(key) is Dictionary or not item.has(key)):
			var shown: Dictionary = item.get(key, {})
			result[key] = {}
			for inside: Variant in whole[key]:
				if not shown.has(inside) or not _same(whole[key][inside], shown[inside]):
					result[key][inside] = [whole[key][inside], shown.get(inside)]
		else:
			result[key] = [whole[key], item.get(key)]
	return result

# Deux valeurs de genres différents ne se comparent pas : dans une liste, si.
static func _same(one: Variant, other: Variant) -> bool:
	return (typeof(one) == typeof(other) and one == other) or Store.same_json([one], [other])

static func _put_in(result: Dictionary, choices: Dictionary) -> void:
	for key: String in choices:
		if choices[key] is Array:
			if _same(result.get(key), choices[key][1]):
				result[key] = choices[key][0]
			continue
		if not result.has(key):
			result[key] = {}
		for inside: Variant in choices[key] if result[key] is Dictionary else {}:
			if _same(result[key].get(inside), choices[key][inside][1]):
				result[key][inside] = choices[key][inside][0]

# item : la ligne d'une ancienne liste ; said : ce que dit monde.json. Ce que cette version n'y comprend pas revient, sauf ce qui a été changé là-bas (world_layout.gd).
static func give_back(item: Dictionary, said: Dictionary) -> void:
	var understood := _item_from(said)
	if not understood.is_empty():
		_put_in(item, _not_understood(said, understood))

# Une version plus récente que celle-ci a ouvert ce monde, ou on ne le sait plus.
static func _is_later(folder: String) -> bool:
	var stats: Dictionary = Copies.WorldMetadata.read_stats(folder)
	var version: String = Copies.WorldMetadata.world_version(stats)
	return Layout.Launcher.older(Layout.Launcher.current_version(), version) if not stats.is_empty() else FileAccess.file_exists(folder.path_join(Copies.WorldMetadata.STATS_FILE))

# Un monde tel qu'il s'écrit : un choix d'une version plus récente reste, tant que le joueur n'en fait pas un autre.
func _as_kept(item: Dictionary) -> Dictionary:
	var result := item.duplicate(true)
	_put_in(result, _newer.get(item.id, {}))
	return result

# Le dossier principal copié dans l'explorateur : un seul le reste.
func _one_main() -> void:
	var main := ""
	for each: Dictionary in folders:
		if each.old == Folders.MAIN and main.is_empty():
			main = each.path
		elif each.old == Folders.MAIN and Folders.set_property(data, each.path, {Folders.OLD: Folders.YES}):
			each.old = Folders.YES
	_rules = {}

static func _why(each: Dictionary, base: Dictionary) -> String:
	if not each.state.is_empty():
		return "damaged" if each.state == "mixed" else each.state
	var version: Variant = base.generation.get("version") if base.get("generation") is Dictionary else null
	return "future" if (version is int or version is float) and version > Generation.VERSION else "damaged"

# Son dossier a été renommé dans l'explorateur : le monde prend ce nom (choix de l'utilisateur).
static func _name_of(base: Dictionary, folder: String, name: String, line: Dictionary) -> String:
	if base.get(Store.PLACE) is String:
		if base[Store.PLACE] == folder or str(base.get(Store.NEXT, "")) == folder:
			return name
	else:
		# Écrit par une autre version : son dossier vient de son nom, parfois avec un numéro (avant la 0.1.3.6, avec une espace devant pour « ... suite ») ; les
		# tout premiers, de leur identifiant.
		var clean := Store.clean_folder_name(name, Store.Files.refused(folder))
		var plain := folder.lstrip(" ")
		var short := RegEx.create_from_string(" \\(\\d+\\)$").sub(plain, "")
		if plain in [clean, Store.unique_folder_name(name, [])] or folder in [str(line.get("folder", "")), str(base.get("id", ""))] or (short != plain and clean.begins_with(short)):
			return name
	return folder.left(MAX_NAME_LENGTH).strip_edges()

func _new_id(taken: Dictionary) -> String:
	var id := str(rng.randi())
	while taken.has(id):
		id = str(rng.randi())
	return id

func _whole(item: Dictionary) -> Dictionary:
	if _bases.has(item.id):
		var base: Dictionary = _bases[item.id].duplicate()
		base.erase(Store.NEXT)
		return Copies.whole_base(_as_kept(item), base).merged(base)
	return Store.full_base(_as_kept(item), _extras.get(item.id, {}))

# --- Écrire ---

func _home(item: Dictionary) -> String:
	return worlds_root.path_join(places.get(item.id, create_in))

func _taken_folders(except_id: String = "") -> Array:
	var item := find_world(except_id) if not except_id.is_empty() else {}
	var home := _home(item) if not item.is_empty() else worlds_root.path_join(create_in)
	var taken := Folders.taken_in(home)
	if not item.is_empty():
		taken.erase(item.folder)
	return taken

static func _names_at(folder: String) -> Array:
	return Folders.names_in(folder)

func _write_base(item: Dictionary) -> bool:
	if _written.get(item.id) == item:
		return true
	# Déplacé dans l'explorateur depuis la dernière lecture : jamais refait vide à son ancienne place, ni écrit dans le monde qui l'a prise.
	if places.has(item.id) and not _reading and away(item.id):
		return false
	if not Store.valid_id(item.id) or not Store.write_json(_item_folder(item).path_join(Store.BASE_FILE), _whole(item), true):
		last_error = "Impossible d'enregistrer « %s »." % item.name
		return false
	_written[item.id] = item.duplicate(true)
	return true

# D'abord chaque monde qui a changé (monde.json), puis la liste des mondes posés dans mondes/, puis les noms des autres.
func _save_worlds() -> bool:
	for item in worlds:
		if not _write_base(item):
			return false
	return _write_list(_rows()) and _write_names() and _note_places()

# Les lignes de worlds.json. Deux mondes du même nom, dans des dossiers différents, sont permis ici ; une ancienne version n'en montrerait qu'un : la
# liste donne alors un autre nom au second. without : sauf ce monde.
func _rows(without := "") -> Array:
	var rows := []
	var names := []
	for item in worlds:
		if item.id != without and places.get(item.id, create_in).is_empty():
			var row := _as_kept(item)
			row.merge(_said.get(item.id, {}))
			row.name = Copies._free_name(row.name, names)
			names.append(row.name.to_lower())
			rows.append(row)
	return rows + (_apart + _lost + unreadable_worlds).filter(func(row: Variant) -> bool: return without.is_empty() or not row is Dictionary or str(row.get("id", "")) != without)

const LIST_HELD := "La liste des mondes est utilisée par un autre programme : réessaie dans un instant."

# Tenue pendant la lecture, la liste se lit-elle maintenant, sans rien dire de plus ? Ses lignes sans dossier, ou de mondes d'une version plus récente, ne sont
# gardées nulle part ailleurs : retrouvées ici, elles seront dans le prochain enregistrement.
func _list_again() -> bool:
	var saved: Variant = Folders.read(storage_path).get("worlds")
	if not saved is Array:
		if Store.Files.only_held(storage_path):
			return false
		if FileAccess.file_exists(storage_path):
			Store.Files.set_aside(storage_path)
		saved = []
	_list_held = false
	var before := (_apart + _lost + unreadable_worlds).size()
	for line: Variant in saved:
		if not line is Dictionary or not line.get("id") is String or not line.get("name") is String:
			unreadable_worlds.append(line)
		elif blocked.any(func(each: Dictionary) -> bool: return each.id == line.id):
			_apart.append(line)
		elif find_world(line.id).is_empty() and not DirAccess.dir_exists_absolute(worlds_root.path_join(str(line.get("folder", line.id)))):
			_lost.append(line)
	return (_apart + _lost + unreadable_worlds).size() == before

# Rien n'a changé : le fichier reste tel quel.
func _write_list(lines: Array) -> bool:
	if _list_held and not _list_again():
		last_error = LIST_HELD
		return false
	if _careful:
		# Ce que la liste dit d'autre reste aussi. Une version d'avant les vrais dossiers refuse un autre numéro que 1.
		var kept := Folders.read(storage_path)
		if kept.is_empty() and Store.Files.only_held(storage_path):
			last_error = LIST_HELD
			return false
		var number: Variant = 1 if Folders.during == data else kept.get("version", 1)
		if FileAccess.file_exists(storage_path) and _same([kept.get("worlds"), kept.get("version")], [lines, number]):
			return true
		kept.merge({"version": number, "worlds": lines}, true)
		last_error = "Impossible d'enregistrer la liste des mondes."
		if not Copies._write_index(storage_path, kept):
			return false
		last_error = ""
		return true
	return (FileAccess.file_exists(storage_path) and FileAccess.get_file_as_string(storage_path) == _list_text(lines)) or super(lines)

# Les copies savent où est leur monde (il a pu changer de nom ou de dossier) : une reprise coupée au milieu s'en sert. Déjà noté ainsi : rien à relire (0.1.3.7,
# #470 : avec 400 mondes, 0,7 s à chaque changement d'un seul).
func _note_places() -> bool:
	var kept := Folders.known_copies(data)
	for item in worlds:
		if not kept.ids.has(item.id):
			continue
		var home: Dictionary = kept.homes[kept.ids[item.id]]
		var folder := _item_folder(item)
		if not (home.sure and home.name == item.name and home.place == Folders.inside(data, folder)) and not Folders.note_copies(data, folder, item.id, item.name):
			return false
	return true

func _write_names() -> bool:
	var paths: Array = []
	for item in worlds:
		if not places.get(item.id, create_in).is_empty():
			paths.append(Folders.inside(data, _item_folder(item)))
	# Un monde bloqué sans ligne aussi : une instance qui n'a que lui n'a pas l'air vide.
	var listed := _apart.map(func(row: Dictionary) -> String: return row.id)
	for each: Dictionary in blocked:
		if each.why != "lost" and not each.id in listed:
			paths.append(Folders.inside(data, each.folder))
	if Folders.write_names(data, paths):
		return true
	last_error = "Impossible d'enregistrer la liste des mondes."
	return false

func world_folder(id: String) -> String:
	for item in worlds:
		if item.id == id:
			return _item_folder(item)
	return ""

func world_size(id: String) -> int:
	return Store.folder_size(world_folder(id))

func future_worlds() -> Array:
	return []

func create_world(raw_name: String, raw_seed: String = "", mode: String = MODE_DEFAULT, developer_used: bool = false, generation: Dictionary = Generation.defaults()) -> Dictionary:
	if not create_in.is_empty() and (folder_named(create_in).is_empty() or Folders.too_deep(worlds_root.path_join(create_in).path_join(Store.unique_folder_name(raw_name, _taken_folders())))):
		last_error = "Ce dossier n'existe plus, ou il est rangé trop profond."
		return {}
	if Folders.reserved(raw_name):
		last_error = Folders.reserved_text(raw_name)
		return {}
	var item := super(raw_name, raw_seed, mode, developer_used, generation)
	if not item.is_empty():
		places[item.id] = create_in
	return item

func rename_world(id: String, raw_name: String) -> bool:
	var before := world_folder(id)
	var wanted := before.get_base_dir().path_join(Store.unique_folder_name(raw_name, _taken_folders(id)))
	if not before.is_empty() and Folders.too_deep(wanted) and Folders.wide(wanted) > Folders.wide(before):
		last_error = TOO_DEEP
		return false
	if not before.is_empty() and away(id):
		return false
	if Folders.reserved(raw_name) and find_world(id).get("name", "") != raw_name.strip_edges():
		last_error = Folders.reserved_text(raw_name)
		return false
	if not super(id, raw_name):
		return false
	# Un monde glissé dans son dossier suit.
	var after := world_folder(id)
	if after != before and _follow(Folders.inside(data, before), Folders.inside(data, after)):
		_note_places()
	return true

# Vrai : son dossier n'est plus à l'adresse de la dernière lecture, ou c'est celui d'un autre monde (dossiers échangés dans l'explorateur). Regardé sur le
# disque juste avant d'agir. sure : pour effacer, un monde.json qui ne dit pas qui il est ne suffit pas.
func away(id: String, sure := false) -> bool:
	var folder := world_folder(id)
	if not folder.is_empty() and DirAccess.dir_exists_absolute(folder):
		var there := str(Folders.read(folder.path_join(Store.BASE_FILE)).get("id", ""))
		if there == id or (there.is_empty() and not sure):
			return false
	last_error = MOVED % find_world(id).get("name", id)
	return true

const MOVED := "Le dossier de « %s » a bougé dans l'explorateur."
const INSIDE := "Un autre monde est dans le dossier de « %s » : le sortir d'abord."
const MIXED := "Les fichiers de « %s » sont mélangés à ceux du monde où il est : les séparer dans l'explorateur."
const TOO_DEEP := "Trop de dossiers les uns dans les autres : raccourcir un nom."
const GUARDED := "« %s » est dans un dossier protégé : le sortir d'abord de ce dossier."

func delete_world(id: String, keep_copies := false) -> bool:
	return _take_off(id, func(item: Dictionary, folder: String, kept: String) -> bool:
		var going := worlds_root.path_join(GOING + id)
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(folder), ProjectSettings.globalize_path(going)) != OK:
			last_error = "« %s » est utilisé par un autre programme : fermer l'explorateur, puis réessayer." % item.name
			return false
		Store.delete_folder(going)
		_stay(id, false)
		if not keep_copies or Copies.count(kept) == 0:
			Store.delete_folder(kept)
		return true)

# 0.1.3.6 (#444) : pareil, mais rien n'est effacé : le monde va à la Poubelle du bureau, avec ses copies de sécurité (keep_copies : elles restent ici). Un
# ancien monde gardé exprès directement dans mondes/ reste noté : remis à sa place, il ne se range pas tout seul.
func trash_world(id: String, keep_copies := false) -> bool:
	return _take_off(id, func(item: Dictionary, folder: String, kept: String) -> bool:
		var bin: GDScript = load("res://scripts/launcher/trash_bin.gd")
		var with_them := DirAccess.dir_exists_absolute(kept) and not (keep_copies and Copies.count(kept) > 0)
		if not bin.put_world(data, folder, kept if with_them else "", _as_kept(item)):
			last_error = bin.last_error
			return false
		Folders.forget_copies(data)
		return true)

# Un monde s'en va : les refus d'abord, puis sa ligne, puis action(monde, son dossier, celui de ses copies). Un échec laisse tout comme avant.
func _take_off(id: String, action: Callable) -> bool:
	last_error = ""
	var folder := world_folder(id)
	if folder.is_empty():
		return _forget_lost(id)
	var item := find_world(id)
	if guarded(id):
		last_error = GUARDED % item.name
		return false
	if away(id, true):
		return false
	# Relu sur le disque : il a pu y être glissé depuis la dernière lecture.
	if Folders.worlds_inside(folder) > 0:
		last_error = INSIDE % item.name
		return false
	var kept := Copies.home(folder)
	var index := range(worlds.size()).find_custom(func(at: int) -> bool: return worlds[at].id == id)
	var removed: Dictionary = worlds[index]
	worlds.remove_at(index)
	if not _save_worlds():
		worlds.insert(index, removed)
		return false
	if not action.call(item, folder, kept):
		var refused := last_error
		# Toujours à sa place : sa ligne revient. Sinon, jamais une ligne sans dossier : une ancienne version le recréerait vide.
		if DirAccess.dir_exists_absolute(folder):
			worlds.insert(index, removed)
			_save_worlds()
		last_error = refused
		return false
	_written.erase(id)
	_extras.erase(id)
	_newer.erase(id)
	places.erase(id)
	return true

# Une ligne dont le dossier est introuvable : seule la ligne s'en va.
func _forget_lost(id: String) -> bool:
	for line: Dictionary in _lost:
		if line.id == id:
			_lost.erase(line)
			blocked = blocked.filter(func(each: Dictionary) -> bool: return each.why != "lost" or each.id != id)
			return _save_worlds()
	last_error = "Ce monde n'existe plus."
	return false

# La copie va à côté de l'original ; place : ailleurs (« Protégé » : on joue sur une copie, posée dans mondes/).
func duplicate_world(id: String) -> Dictionary:
	return duplicate_to(id, places.get(id, ""))

func duplicate_to(id: String, place: String) -> Dictionary:
	last_error = ""
	var from := world_folder(id)
	if from.is_empty():
		last_error = "Ce monde n'existe plus."
		return {}
	if away(id):
		return {}
	if Folders.worlds_inside(from) > 0:
		last_error = INSIDE % find_world(id).name
		return {}
	var before := create_in
	create_in = place
	var copy := super.duplicate_world(id)
	create_in = before
	if copy.is_empty():
		return copy
	# Un ancien monde copié exprès dans mondes/ y reste.
	if place.is_empty() and (id in stays or not places.get(id, "").is_empty()):
		_stay(copy.id, true)
	# Ce que cette version ne connaît pas suit aussi.
	if not _extras.get(id, {}).is_empty() or not _newer.get(id, {}).is_empty():
		_extras[copy.id] = _extras.get(id, {}).duplicate(true)
		_newer[copy.id] = _newer.get(id, {}).duplicate(true)
		_written.erase(copy.id)
		_save_worlds()
	return copy

# --- Les dossiers ---

func folder_named(path: String) -> Dictionary:
	for each: Dictionary in folders:
		if each.path == path:
			return each
	return {}

# Dossiers et mondes directement dans celui-ci. Un monde glissé dans le dossier d'un autre se montre à côté de lui.
func folders_in(path: String) -> Array:
	return folders.filter(func(each: Dictionary) -> bool: return Folders.parent_of(each.path) == path)

func worlds_in(path: String) -> Array:
	return worlds.filter(func(item: Dictionary) -> bool: return shown_place(places.get(item.id, "")) == path)

func blocked_in(path: String) -> Array:
	return blocked.filter(func(each: Dictionary) -> bool: return shown_place(each.place) == path)

# Le vrai dossier le plus proche : « Souvenirs/T5 » (un monde) → « Souvenirs ».
func shown_place(path: String) -> String:
	var place := path
	while not place.is_empty() and folder_named(place).is_empty():
		place = Folders.parent_of(place)
	return place

# Combien de mondes en tout, sous-dossiers compris.
func count_in(path: String) -> int:
	var inside := func(place: String) -> bool: return path.is_empty() or place == path or place.begins_with(path + "/")
	return worlds.filter(func(item: Dictionary) -> bool: return inside.call(places.get(item.id, ""))).size() + blocked.filter(func(each: Dictionary) -> bool: return inside.call(each.place)).size()

# Les mondes glissés dans le dossier de celui-ci.
func inner_worlds(id: String) -> Array:
	var path := Folders.inside(data, world_folder(id))
	return worlds.filter(func(item: Dictionary) -> bool: return places.get(item.id, "") == path or places.get(item.id, "").begins_with(path + "/")) + blocked.filter(func(each: Dictionary) -> bool: return each.place == path or each.place.begins_with(path + "/")) if not path.is_empty() else []

# D'où vient une propriété, ce dossier ou un du dessus (la règle : Folders.rules) : {"value", "from": chemin} ({} : aucune).
func _property_of(path: String, key: String) -> Dictionary:
	var from: String = _rule_of(path, key).from
	return {} if from.is_empty() else {"value": folder_named(from)[key], "from": from}

func _rules_for(key: String) -> Dictionary:
	if not _rules.has(key):
		_rules[key] = Folders.rules(folders, key)
	return _rules[key]

func _rule_of(path: String, key: String) -> Dictionary:
	return _rules_for(key).get(shown_place(path), {"from": "", "no": ""})

func old_of(path: String) -> Dictionary:
	return _property_of(path, "old")

func guard_of(path: String) -> Dictionary:
	return _property_of(path, "guard")

# 0.1.3.6 (#449) : le dossier qui refuse cette propriété ("guard" ou "old") d'un dossier du dessus : celui-ci, ou un du dessus ; "" : aucun.
func exception_of(path: String, key: String) -> String:
	return _rule_of(path, key).no

# Les exceptions à ce que donne ce dossier : [chemins].
func exceptions_to(path: String, key: String) -> Array:
	var rules := _rules_for(key)
	return rules.keys().filter(func(each: String) -> bool: return rules[each].no == each and rules[Folders.parent_of(each)].from == path)

# Combien de mondes ne seraient plus protégés si ce dossier ne l'était plus : ceux des sous-dossiers qui le sont eux-mêmes n'en sont pas.
func exposed_by(path: String) -> int:
	var after := folders.duplicate(true)
	for each: Dictionary in after:
		if each.path == path:
			each.guard = false
			each.no = ["guard"]
	var now := Folders.guards(folders)
	var then := Folders.guards(after)
	var places_of: Array = worlds.map(func(item: Dictionary) -> String: return places[item.id]) + blocked.map(func(each: Dictionary) -> String: return each.place)
	return places_of.filter(func(place: String) -> bool: return Folders.holds(now, place) and not Folders.holds(then, place)).size()

func guarded(id: String) -> bool:
	return not guard_of(places.get(id, "")).is_empty()

# « Versions sécurisées principale » ; "" : pas encore faite.
func main_folder() -> String:
	for each: Dictionary in folders:
		if each.old == Folders.MAIN:
			return each.path
	return ""

# Un nom de dossier que Windows et les autres versions du jeu acceptent, ou "" (last_error).
func clean_folder(raw: String) -> String:
	last_error = ""
	var name := raw.strip_edges()
	if name.is_empty() or name.length() > MAX_FOLDER:
		last_error = "Le nom a de 1 à %d lettres." % MAX_FOLDER
	elif Folders.reserved(name):
		# « copies » surtout : la 0.1.3.3 prendrait ses mondes pour des copies de sécurité, et proposerait de les supprimer.
		last_error = Folders.reserved_text(name)
	elif not name.is_valid_filename() or name.begins_with(".") or name.ends_with(".") or RegEx.create_from_string(RESERVED).search(name) != null:
		last_error = "Ce nom ne va pas pour un dossier : pas de : / \\ ? * \" | % < >, ni de point au début ou à la fin."
	return name if last_error.is_empty() else ""

func _free_folder(path: String) -> bool:
	var folder := worlds_root.path_join(path)
	if DirAccess.dir_exists_absolute(folder) or FileAccess.file_exists(folder):
		last_error = "« %s » existe déjà ici." % path.get_file()
	elif Folders.too_deep(folder):
		last_error = TOO_DEEP
	return last_error.is_empty()

# Renvoie le chemin du nouveau dossier, ou "" (last_error).
func create_folder(parent: String, raw: String) -> String:
	var name := clean_folder(raw)
	if name.is_empty():
		return ""
	var path := name if parent.is_empty() else parent.path_join(name)
	if not _free_folder(path):
		return ""
	if not Folders.set_property(data, path, {}):
		last_error = "Impossible de créer ce dossier."
		return ""
	_refresh_folders()
	return path

# Nom et place d'un dossier d'un coup (tout ce qu'il contient suit) ; renvoie son nouveau chemin, ou "".
func arrange_folder(path: String, raw: String, parent: String) -> String:
	last_error = ""
	if folder_named(path).is_empty() or parent == path or parent.begins_with(path + "/") or (not parent.is_empty() and folder_named(parent).is_empty()):
		last_error = "Impossible de ranger un dossier dans lui-même."
		return ""
	if _gone(path) or (not parent.is_empty() and _gone(parent)):
		return ""
	var name := path.get_file() if raw.strip_edges() == path.get_file() else clean_folder(raw)
	if name.is_empty():
		return ""
	var to := name if parent.is_empty() else parent.path_join(name)
	if to == path:
		return path
	# Seulement des majuscules : Windows y voit le même dossier.
	if to.to_lower() != path.to_lower() and not _free_folder(to):
		return ""
	var longer := Folders.wide(to) - Folders.wide(path)
	if longer > 0:
		for item in worlds:
			if places[item.id] == path or places[item.id].begins_with(path + "/"):
				if Folders.wide(ProjectSettings.globalize_path(_item_folder(item))) + longer > Folders.ROOM:
					last_error = TOO_DEEP
					return ""
	var exceptions: Variant = _exceptions_in(path, Folders.parent_of(to) == Folders.parent_of(path))
	if exceptions == null:
		last_error = "Impossible d'écrire dans ce dossier."
		return ""
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(worlds_root.path_join(path)), ProjectSettings.globalize_path(worlds_root.path_join(to))) != OK:
		last_error = "« %s » est utilisé par un autre programme : fermer l'explorateur, puis réessayer." % path.get_file()
		return ""
	# Arrêté ici, ces exceptions ne valent plus : protégé, jamais l'inverse.
	for each: String in exceptions:
		var now := to + each.trim_prefix(path)
		Folders.set_property(data, now, Folders.only_no(Folders.property(data, now), exceptions[each], Folders.parent_of(now)))
	_follow(path, to)
	# Les copies des mondes supprimés aussi : ils reviennent là où ils étaient.
	Folders.move_copies(data, path, to)
	_refresh_folders()
	_write_names()
	return to

# Avant de changer un dossier de place : ce que lui et ses sous-dossiers refuseront encore après, {chemin: [propriétés]}. Seulement renommé : tout ;
# rangé ailleurs : seulement ce qui vient d'un dossier qui part avec eux, ils prennent le reste de leur nouvelle place. Une exception qui ne vaut déjà
# plus (déplacée dans l'explorateur) est oubliée maintenant : elle ne revient jamais toute seule. null : impossible de l'écrire.
func _exceptions_in(path: String, renamed: bool) -> Variant:
	var result := {}
	for each: Dictionary in folders:
		if each.path != path and not each.path.begins_with(path + "/"):
			continue
		var above := Folders.parent_of(each.path)
		var note := Folders.property(data, each.path)
		if note.has(Folders.EXCEPT) and not Folders.set_property(data, each.path, Folders.only_no(note, each.no, above)):
			return null
		if not each.no.is_empty():
			result[each.path] = each.no.filter(func(key: String) -> bool:
				return renamed or (_rule_of(above, key).from + "/").begins_with(path + "/"))
	return result

# Un dossier de mondes/ a changé d'adresse : tout ce qui est dedans suit. Vrai : quelque chose a suivi.
func _follow(path: String, to: String) -> bool:
	var before := places.duplicate()
	var moved := func(place: String) -> String: return to + place.trim_prefix(path) if place == path or place.begins_with(path + "/") else place
	for id: String in places:
		places[id] = moved.call(places[id])
	for each: Dictionary in blocked:
		each.place = moved.call(each.place)
		if not each.folder.is_empty():
			each.folder = worlds_root.path_join(moved.call(Folders.inside(data, each.folder)))
	create_in = moved.call(create_in)
	return places != before

# Seulement un dossier sans aucun monde ; les fichiers du joueur ne sont jamais effacés.
func delete_folder(path: String) -> bool:
	last_error = ""
	if folder_named(path).is_empty():
		last_error = "Ce dossier n'existe plus."
	elif count_in(path) > 0 or folder_named(path).deep:
		last_error = "Ce dossier contient encore des mondes."
	elif not _only_folders(worlds_root.path_join(path)):
		last_error = "Ce dossier contient d'autres fichiers : le supprimer dans l'explorateur."
	if not last_error.is_empty():
		return false
	Store.delete_folder(worlds_root.path_join(path))
	if create_in == path or create_in.begins_with(path + "/"):
		create_in = Folders.parent_of(path)
	_refresh_folders()
	return folder_named(path).is_empty()

static func _only_folders(folder: String) -> bool:
	return Folders.names_in(folder, true).all(func(name: String) -> bool: return name in [Folders.NOTE, "desktop.ini", "Thumbs.db"]) and Folders.names_in(folder).all(func(name: String) -> bool: return _only_folders(folder.path_join(name)))

# Renommé ou déplacé dans l'explorateur depuis la dernière lecture : jamais refait vide à son ancienne place.
func _gone(path: String) -> bool:
	if DirAccess.dir_exists_absolute(worlds_root.path_join(path)):
		return false
	last_error = MOVED % path.get_file()
	_refresh_folders()
	return true

func _refresh_folders() -> void:
	folders = Folders.scan(data).folders

# value : "" (rien), YES ou MAIN. Un seul dossier est le principal : on le change en en choisissant un autre.
func set_old(path: String, value: String) -> bool:
	last_error = ""
	var main := main_folder()
	if folder_named(path).is_empty() or (path == main and value != Folders.MAIN):
		last_error = "Les anciens mondes ont toujours un dossier : choisissez d'abord un autre dossier comme principal."
		return false
	if _gone(path):
		return false
	if not _set_own(path, "old", value, value.is_empty(), value == Folders.YES):
		last_error = "Impossible d'écrire dans ce dossier."
		return false
	if value == Folders.MAIN:
		for each: Dictionary in folders:
			if each.old == Folders.MAIN and each.path != path:
				Folders.set_property(data, each.path, {Folders.OLD: Folders.YES})
	_refresh_folders()
	return true

# « Non » (none) alors qu'un dossier du dessus dit « Oui » : ce dossier y fait exception (Folders.no_in) ; « Oui » de nouveau (back) : il hérite comme avant.
func _set_own(path: String, key: String, value: Variant, none: bool, back: bool) -> bool:
	var above := Folders.parent_of(path)
	var given: bool = not above.is_empty() and not _rule_of(above, key).from.is_empty()
	var note := Folders.property(data, path)
	var refused := Folders.no_in(note, path)
	var was := key in refused
	refused.erase(key)
	if none and given:
		refused.append(key)
	var values := Folders.only_no(note, refused, above)
	if not key in refused:
		values[Folders.PROPERTIES[key]] = null if none or (back and was and given) else value
	return Folders.set_property(data, path, values)

func set_guard(path: String, guard: bool) -> bool:
	last_error = ""
	if not folder_named(path).is_empty() and _gone(path):
		return false
	if folder_named(path).is_empty() or not _set_own(path, "guard", true, not guard, guard):
		last_error = "Impossible d'écrire dans ce dossier."
		return false
	_refresh_folders()
	return true

# --- Ranger un monde ---

# to : le dossier d'arrivée ("" : directement dans mondes/). Un échec laisse tout comme avant.
func put(id: String, to: String) -> bool:
	if not _put(id, to):
		return false
	# Un ancien monde ramené dans mondes/ par le joueur y reste ; rangé ailleurs, il n'a plus besoin d'exception.
	_stay(id, to.is_empty())
	return true

func _put(id: String, to: String) -> bool:
	last_error = ""
	var index := -1
	for each in range(worlds.size()):
		if worlds[each].id == id:
			index = each
	if index < 0:
		return _put_blocked(id, to)
	if not to.is_empty() and folder_named(to).is_empty():
		last_error = "Ce dossier n'existe plus."
		return false
	var from: String = places[id]
	var item: Dictionary = worlds[index]
	var refused := Store.Files.refused(item.folder)
	if from == to and not refused:
		return true
	var old_folder := _item_folder(item)
	if away(id):
		return false
	if Folders.worlds_inside(old_folder) > 0:
		last_error = INSIDE % item.name
		return false
	var home := worlds_root.path_join(to)
	var name := Store.unique_folder_name(item.name if refused else item.folder, Folders.taken_in(home)) if Store.valid_folder_name(item.folder) else Folders.free_name(Folders.taken_in(home), item.folder)
	if Folders.too_deep(home.path_join(name)):
		last_error = TOO_DEEP
		return false
	if name != item.folder and not Copies.note_next(old_folder, name):
		last_error = "Impossible d'enregistrer « %s »." % item.name
		return false
	# Il quitte la liste avant de bouger, et n'y entre qu'une fois arrivé.
	if from.is_empty() and not _write_list(_rows(id)):
		return false
	places[id] = to
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(old_folder), ProjectSettings.globalize_path(home.path_join(name))) != OK:
		places[id] = from
		_save_worlds()
		last_error = "« %s » est utilisé par un autre programme : fermer l'explorateur, puis réessayer." % item.name
		return false
	var after := item.duplicate(true)
	after.folder = name
	worlds[index] = after
	# Il y est : c'est fait (0.1.3.7, #470 : dit raté quand un antivirus tenait la liste toute neuve). Ce qui manque se note au prochain enregistrement.
	_insist(_save_worlds)
	last_error = ""
	return true

# Avant de l'ouvrir (0.1.3.6) : le dossier « nul.1_ » d'un monde devient « _nul.1 » ; une version plus ancienne n'enregistre rien de ce qu'on creuse dans le
# premier. Le monde garde son nom. Impossible (tenu par un autre programme) : son dossier reste comme il est, et cette version sait y écrire.
func leave_refused_name(id: String) -> void:
	if Store.Files.refused(find_world(id).get("folder", "")):
		_put(id, places[id])

# Un monde trop profond, abîmé ou d'une version plus récente : on peut encore le ranger ailleurs, ses fichiers ne changent pas.
func _put_blocked(id: String, to: String) -> bool:
	for each: Dictionary in blocked:
		if each.id != id or each.folder.is_empty():
			continue
		if not to.is_empty() and folder_named(to).is_empty():
			break
		if each.place == to:
			return true
		if Folders.mixed(each.folder):
			last_error = MIXED % each.name
			return false
		var home := worlds_root.path_join(to)
		var target := home.path_join(Folders.free_name(Folders.taken_in(home), each.folder.get_file()))
		if Folders.too_deep(target):
			last_error = TOO_DEEP
			return false
		# Son dossier prend un nom plus court (plein d'émojis, 0.1.3.7, #470) : lui garde le sien.
		if each.why == "deep" and target.get_file() != each.folder.get_file() and not Copies.note_next(each.folder, target.get_file()):
			last_error = "Impossible d'enregistrer « %s »." % each.name
			return false
		if each.place.is_empty() and not _write_list(_rows(id)):
			return false
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(each.folder), ProjectSettings.globalize_path(target)) != OK:
			_write_list(_rows())
			last_error = "« %s » est utilisé par un autre programme : fermer l'explorateur, puis réessayer." % each.name
			return false
		reload()
		return true
	last_error = "Ce monde, ou ce dossier, n'existe plus."
	return false

# Les mondes glissés dans le dossier d'un autre en sortent, juste à côté : avant une version du jeu qui les effacerait avec lui.
func take_out() -> bool:
	var again := true
	while again:
		again = false
		for each: Dictionary in worlds.map(func(item: Dictionary) -> Dictionary: return {"name": item.name, "folder": _item_folder(item)}) + blocked:
			var found := Folders.inner_worlds(each.folder) if not each.folder.is_empty() else []
			if Layout.later(data):
				# Du terrain sans fiche y est à ce monde, rangé comme cette version ne le connaît pas (0.1.3.11, #495).
				found = found.filter(func(path: String) -> bool: return not Folders.read(each.folder.path_join(path).path_join(Store.BASE_FILE)).is_empty())
			if found.is_empty():
				continue
			var from: String = each.folder.path_join(found[0])
			var home: String = each.folder.get_base_dir()
			var name := Folders.free_name(Folders.taken_in(home), from.get_file())
			if Folders.mixed(from):
				last_error = MIXED % from.get_file()
				return false
			if not Copies.note_next(from, name) or DirAccess.rename_absolute(ProjectSettings.globalize_path(from), ProjectSettings.globalize_path(home.path_join(name))) != OK:
				last_error = INSIDE % each.name
				return false
			again = true
			reload()
			break
	return true

func _stay(id: String, here: bool) -> void:
	if here == (id in stays):
		return
	if here:
		stays.append(id)
	else:
		stays.erase(id)
	Folders.set_property(data, "", {Folders.STAY: stays if not stays.is_empty() else null})

# Les anciens mondes posés directement dans mondes/ vont tout seuls dans « Versions sécurisées principale », faite s'il le faut ; jamais un monde rangé
# par le joueur, ni un monde qu'il a ramené là. is_old : world_shelves.gd. Renvoie combien ont bougé.
func tidy_old(is_old: Callable) -> int:
	last_error = ""
	var old: Array = worlds.filter(func(item: Dictionary) -> bool: return places[item.id].is_empty() and not item.id in stays and is_old.call(item))
	if old.is_empty():
		return 0
	var target := ready_main_folder()
	var count := 0
	for item: Dictionary in old:
		if not target.is_empty() and _put(item.id, target):
			count += 1
	return count

func ready_main_folder() -> String:
	var target := main_folder()
	if target.is_empty():
		target = Layout.make_main(data)
		_refresh_folders()
	return target
