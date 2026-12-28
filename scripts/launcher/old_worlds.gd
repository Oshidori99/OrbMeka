extends RefCounted
# Les mondes des « Anciennes versions du jeu » (dossier OrbMeka, trois listes : world_shelves.gd), pour « Stockage » (0.1.3.11, #492, demande de l'utilisateur) : les
# montrer, et en mettre un à la Poubelle du bureau (trash_bin.gd), un seul à la fois, le jeu fermé. Rien d'autre n'est jamais touché dans ce dossier.
# - Une version du jeu 0.0.5.20 à 0.1.3.3 refait VIDE un monde de sa liste dont le dossier n'est plus là : il quitte sa liste AVANT de bouger, et n'y revient
#   qu'APRÈS être arrivé (bring_line).
# - Une ancienne version ouverte garde ses listes en mémoire, et les récrit : jamais rien pendant qu'une d'elles tourne (open_by), regardé avant et après.
# - Ce qui n'est pas parfaitement clair (monde noté deux fois, deux dossiers, liste illisible…) se refuse, et dit pourquoi : « Réparer » d'abord.
# - Sous-dossier et exception (mondes-dossiers.json) sont notés par identifiant : ils restent là pendant son absence, comme quand le jeu supprime un monde.
# Rien du jeu ici : ce qui touche aux listes (world_copies.gd) n'est lu qu'au moment utile.
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Files = preload("res://scripts/launcher/safe_files.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const WORLD_COPIES := "res://scripts/world/world_copies.gd"
const TRASH := "res://scripts/launcher/trash_bin.gd"
# Faux : « Stockage » montre toujours ces mondes, mais aucun ne se supprime plus. Ceux déjà dans la Poubelle peuvent toujours revenir.
const ALLOWED := true
# Où une version du jeu lancée par un launcher est notée, et ce qui reste à relire après elle (launcher_page.gd : notes_in).
const NOTES := ["partie-en-cours.json", "retour-en-cours.json", "retour.json"]

const OFF := "Ces mondes se suppriment seulement dans les anciennes versions du jeu."
const IN_GAME := "Ça se fait dans OrbMeka Bureau, le jeu fermé."
const PLAYING := "Le jeu est ouvert : ferme-le d'abord."
const NOT_SURE := "Windows ne dit pas si le jeu est ouvert : réessaie dans un instant."
const ARRANGED := "Un autre programme s'occupe de ces mondes : réessaie dans un instant."
const WAITING := "Une partie jouée dans une ancienne version n'est pas encore relue : ouvre d'abord leur launcher."
const GONE := "Ce monde n'est plus là."
const UNREADABLE := "Une liste de ces mondes est illisible : passe d'abord par « Réparer »."
const HELD := "Un autre programme lit la liste de ces mondes : réessaie dans un instant."
const TWICE := "Ce monde est noté à deux endroits : passe d'abord par « Réparer »."
const NO_FOLDER := "Son dossier n'est pas là : passe d'abord par « Réparer »."
const NOT_HIS := "Son dossier est celui d'un autre monde : passe d'abord par « Réparer »."
const LINKED := "Son dossier est un raccourci de Windows : rien n'y est touché."
const NESTED := "Un autre monde est dans son dossier : sors-le d'abord dans l'explorateur."

# Essais : la constante, et les programmes ouverts ({numéro: nom}).
static var allowed := ALLOWED
static var running := Callable()

static func on() -> bool:
	return Instances.on() and Instances.common.is_absolute_path() and not FileAccess.file_exists(Instances.common.path_join(Folders.INSTANCE))

static func _index() -> String:
	return Instances.common.path_join(Folders.LIST)

# --- Montrer ---

# [{"id", "name", "folder": adresse complète ("" : illisible), "list": « default », « secure » ou « versions », "copies": ses copies de sécurité, "" : aucune}]. Seulement lu.
static func list() -> Array:
	var result := []
	if not on():
		return result
	var Copies: GDScript = load(WORLD_COPIES)
	for each: Dictionary in Copies.entries(_index()):
		var copies: String = each.folder.path_join(Copies.FOLDER) if not each.folder.is_empty() else ""
		result.append({"id": each.item.id, "name": each.item.name, "folder": each.folder, "list": each.list, "copies": copies if not Folders.names_in(copies).is_empty() else ""})
	return result

# --- Supprimer ---

# "" : on peut le supprimer ; sinon, la phrase à montrer. Ce que Windows et les listes ont dit sert 2 s : la page demande pour chaque monde.
const FRESH_MS := 2000
static var _seen := {}

static func why_not(world: Dictionary) -> String:
	if not allowed:
		return OFF
	if not on():
		return GONE
	if not Desk.on():
		return IN_GAME
	var seen := _seen
	if seen.get("common") != Instances.common or Time.get_ticks_msec() - int(seen.get("at", 0)) > FRESH_MS:
		seen = {"common": Instances.common, "open": open_by(), "lists": _read_lists()}
		seen.at = Time.get_ticks_msec()
		_seen = seen
	return seen.open if not seen.open.is_empty() else _look(world, seen.lists).wrong

# Vers la Poubelle ; dans un fil. "" : c'est fait ; sinon, pourquoi non, et rien n'a bougé.
static func remove(world: Dictionary) -> String:
	_seen = {}
	if not allowed:
		return OFF
	if not on():
		return GONE
	if not Desk.on():
		return IN_GAME
	var bin: GDScript = load(TRASH)
	var done: bool = bin.put_old_world(world)
	_seen = {}
	return "" if done else bin.last_error

# --- Personne d'autre n'y est ---

# action (rend ce qui ne va pas, ou "") pendant que ce dossier est à nous, le jeu fermé.
static func alone(action: Callable) -> String:
	if not on():
		return GONE
	var place := Instances.common.path_join("launcher")
	var mine := Files.hold(place, Folders.TURN_FILE)
	# Impossible à poser : jamais sans lui, deux programmes s'y croiraient seuls.
	var wrong: String = Files.CLOSED % ("« %s »" % Instances.MAIN) if mine == null else open_by()
	if wrong.is_empty():
		wrong = action.call()
	Files.release(mine)
	return wrong

# "" : aucun jeu n'est ouvert, où que ce soit ; sinon, ce qu'il faut dire. Une ancienne version ne laisse aucun signe dans ce dossier : son programme, sous tous les noms
# qu'OrbMeka lui donne, ou son journal, qu'elle tient ouvert même sous un autre nom. Dans le doute, c'est non.
static func open_by() -> String:
	var place := Instances.common.path_join("launcher")
	if Files.held(place, Folders.OPEN_FILE):
		return PLAYING
	if Files.held(place, Folders.TURN_FILE):
		return ARRANGED
	if OS.has_feature("windows") or running.is_valid():
		var programs := _programs()
		if programs.is_empty():
			return NOT_SURE
		for id: int in programs:
			if id != OS.get_process_id() and programs[id].to_lower().contains("orbmeka") and not Launcher.is_desk(programs[id]):
				return PLAYING
	return PLAYING if _log_held() else ""

static func _programs() -> Dictionary:
	if running.is_valid():
		return running.call()
	var output := []
	var result := {}
	OS.execute("tasklist", ["/FO", "CSV", "/NH"], output)
	for line in "".join(output).split("\n"):
		var parts := line.strip_edges().trim_prefix("\"").split("\",\"")
		if parts.size() > 1:
			result[int(parts[1])] = parts[0]
	return result

# Windows refuse de renommer un fichier qu'un programme tient : essayé, puis remis aussitôt. Le nôtre est ailleurs (instances.gd : begin_desk), sauf dans un essai.
static func _log_held() -> bool:
	var folder := Instances.common.path_join("logs")
	var file := folder.path_join("godot.log")
	if not FileAccess.file_exists(file) or OS.get_user_data_dir().replace("\\", "/").path_join("logs").to_lower() == folder.to_lower():
		return false
	var beside := folder.path_join("godot-essai-%d.log" % OS.get_process_id())
	if DirAccess.rename_absolute(file, beside) != OK:
		return true
	for turn in range(Files.TRIES):
		if DirAccess.rename_absolute(beside, file) == OK:
			break
		OS.delay_msec(Files.PAUSE)
	return false

# Le launcher doit encore relire ce monde, ou poser une question sur lui : parti maintenant, il ne retrouverait pas les réglages qu'une ancienne version a oubliés.
static func _awaited(id: String) -> bool:
	var Copies: GDScript = load(WORLD_COPIES)
	return NOTES.any(func(name: String) -> bool:
		var note: Dictionary = Copies._read_note(Instances.common.path_join("launcher").path_join(name))
		var asked: Variant = note.get("choix")
		return Copies._dictionary(note.get("lignes")).has(id) or Copies._dictionary(note.get("mondes")).has(id) or (asked is Array and asked.any(func(each: Variant) -> bool: return each is Dictionary and str(each.get("id", "")) == id)))

# --- Les trois listes ---

# {"wrong": pourquoi elles ne se lisent pas toutes, ou "", "lists": {liste: {"index", "root", "text": son texte ("" : absente), "exact": récrit, il redonne le même fichier, "data"}}}.
static func _read_lists() -> Dictionary:
	var Copies: GDScript = load(WORLD_COPIES)
	var result := {"wrong": "", "lists": {}}
	var places: Dictionary = Copies.places(_index())
	for name: String in places:
		var each := {"index": places[name].index, "root": places[name].root, "text": "", "exact": false, "data": {"version": 1, "worlds": []}}
		result.lists[name] = each
		if DirAccess.dir_exists_absolute(each.root) and Instances._is_link(each.root):
			result.wrong = LINKED
			return result
		var path := Files.found(each.index)
		if path.is_empty():
			# Il n'en reste qu'un brouillon coupé : ce qu'elle disait n'est plus connu.
			if FileAccess.file_exists(each.index + ".tmp"):
				result.wrong = UNREADABLE
				return result
			continue
		var file := Files.open_read(path)
		if file == null:
			result.wrong = HELD
			return result
		var bytes := file.get_buffer(file.get_length())
		file.close()
		each.text = bytes.get_string_from_utf8()
		each.exact = each.text.to_utf8_buffer() == bytes
		var parser := JSON.new()
		# Comme le jeu (world_catalog.gd : _load_worlds).
		if parser.parse(each.text) != OK or not parser.data is Dictionary or Copies._number(parser.data.get("version")) != 1.0 or not parser.data.get("worlds") is Array:
			result.wrong = UNREADABLE
			return result
		each.data = parser.data
	return result

# Les lignes de toutes les listes : [{"list", "rank", "row"}].
static func _rows(lists: Dictionary) -> Array:
	var result := []
	for name: String in lists.lists:
		var worlds: Array = lists.lists[name].data.worlds
		for rank in range(worlds.size()):
			if worlds[rank] is Dictionary:
				result.append({"list": name, "rank": rank, "row": worlds[rank]})
	return result

static func _place_of(row: Dictionary) -> String:
	return str(row.get("folder", row.get("id", "")))

# Les identifiants que disent les dossiers des trois listes : {adresse: identifiant}.
static func _on_disk(lists: Dictionary) -> Dictionary:
	var Copies: GDScript = load(WORLD_COPIES)
	var result := {}
	for each: Dictionary in lists.lists.values():
		for name: String in Folders.names_in(each.root):
			var said: Variant = Copies._read(each.root.path_join(name).path_join(Folders.BASE)).get("id")
			if said is String:
				result[each.root.path_join(name)] = said
	return result

# Tout ce qu'il faut savoir avant qu'il parte : {"wrong", "folder", "note": ce que la Poubelle doit garder de lui, "index", "after": le texte de sa liste sans lui}.
static func look(world: Dictionary) -> Dictionary:
	return _look(world, _read_lists())

static func _look(world: Dictionary, lists: Dictionary) -> Dictionary:
	var Copies: GDScript = load(WORLD_COPIES)
	var result := {"wrong": lists.wrong}
	if not result.wrong.is_empty():
		return result
	var id := str(world.get("id", ""))
	var rows := _rows(lists)
	var his := rows.filter(func(each: Dictionary) -> bool: return str(each.row.get("id", "")) == id)
	if id.is_empty() or his.size() != 1:
		result.wrong = GONE if his.is_empty() or id.is_empty() else TWICE
		return result
	var at: Dictionary = his[0]
	var place: Dictionary = lists.lists[at.list]
	var name := _place_of(at.row)
	var folder: String = place.root.path_join(name)
	if at.list != world.get("list") or not at.row.get("name") is String or not Copies.Store.valid_folder_name(name) or folder != world.get("folder"):
		result.wrong = GONE
	elif not DirAccess.dir_exists_absolute(folder):
		result.wrong = NO_FOLDER
	elif Instances._is_link(folder):
		result.wrong = LINKED
	elif rows.any(func(each: Dictionary) -> bool: return each != at and each.list == at.list and _place_of(each.row).to_lower() == name.to_lower()):
		result.wrong = TWICE
	elif _awaited(id):
		result.wrong = WAITING
	elif not Folders.inner_worlds(folder).is_empty():
		# Il partirait avec, sans que personne ne le dise.
		result.wrong = NESTED
	if not result.wrong.is_empty():
		return result
	var said := _on_disk(lists)
	if said.get(folder, id) != id:
		result.wrong = NOT_HIS
	elif said.keys().any(func(other: String) -> bool: return other != folder and said[other] == id):
		result.wrong = TWICE
	if not result.wrong.is_empty():
		return result
	var left: Dictionary = place.data.duplicate(true)
	left.worlds.remove_at(at.rank)
	var kept: Dictionary = Copies._read(Copies.folders_file(_index()))
	var exceptions: Variant = kept.get("exceptions")
	var metadata: GDScript = Copies.WorldMetadata
	result.merge({"folder": folder, "index": place.index, "after": _text_of(left)})
	result.note = {"nom": at.row.name, "dossier": name, "id": id, "liste": at.list, "rang": at.rank, "ligne": JSON.stringify(at.row, "", true, true), "version": metadata.world_version(metadata.read_stats(folder)),
		"sous_dossier": str(Copies._dictionary(kept.get("placed")).get(id, "")), "exception": exceptions is Array and id in exceptions,
		# La liste d'avant, lettre par lettre : si rien n'y a changé entre-temps, elle revient telle quelle.
		"liste_avant": place.text if place.exact else "", "liste_apres": result.after.md5_text()}
	return result

# Comme le jeu l'écrit (world_catalog.gd : _list_text).
static func _text_of(data: Dictionary) -> String:
	return JSON.stringify(load(WORLD_COPIES)._whole(data), "	", true, true)

# Le jeu fermé, sa liste relue : "" : il n'y est plus. Une ancienne version ouverte puis refermée juste avant a pu la récrire avec lui.
static func still_there(id: String) -> String:
	var lists := _read_lists()
	if not lists.wrong.is_empty():
		return lists.wrong
	return PLAYING if _rows(lists).any(func(each: Dictionary) -> bool: return str(each.row.get("id", "")) == id) else ""

static func write_list(index: String, text: String) -> bool:
	# Restée en .tmp, elle reprend d'abord son nom : écrire passe par ce même .tmp, et la seule bonne serait perdue.
	if not Files.can_replace(index):
		return false
	var file := FileAccess.open(index + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.flush()
	var wrong := file.get_error()
	file.close()
	if wrong != OK or not Files.whole(index + ".tmp", text):
		DirAccess.remove_absolute(index + ".tmp")
		return false
	return Files.replace(index + ".tmp", index) or _forget_draft(index)

# Un brouillon à côté de la vraie liste ne sert plus à rien. Toujours faux : la liste n'a pas changé.
static func _forget_draft(index: String) -> bool:
	if FileAccess.file_exists(index) and FileAccess.file_exists(index + ".tmp"):
		DirAccess.remove_absolute(index + ".tmp")
	return false

# --- Revenir ---

# Sa place d'avant.
static func home_of(note: Dictionary) -> Dictionary:
	return {"liste": note.liste, "dossier": note.dossier, "id": note.id, "nom": note.nom}

static func target(to: Dictionary) -> String:
	return load(WORLD_COPIES).places(_index())[to.liste].root.path_join(to.dossier)

# Où il peut revenir : {"wrong"} ou {"wrong": "", "to": sa place d'avant ; ce qui est pris entre-temps (nom, dossier, identifiant) change, jamais rien d'écrasé}.
static func landing(note: Dictionary) -> Dictionary:
	var lists := _read_lists()
	if not lists.wrong.is_empty():
		return {"wrong": lists.wrong}
	var Copies: GDScript = load(WORLD_COPIES)
	var rows := _rows(lists)
	var to := home_of(note)
	var place: Dictionary = lists.lists[to.liste]
	var there: Array = Folders.names_in(place.root) + Folders.names_in(place.root, true)
	var ids: Array = rows.map(func(each: Dictionary) -> String: return str(each.row.get("id", ""))) + _on_disk(lists).values() + there
	while to.id in ids:
		to.id = str(randi())
	to.nom = Copies._free_name(note.nom, rows.map(func(each: Dictionary) -> String: return str(each.row.get("name", "")).to_lower()))
	var taken: Array = there + rows.filter(func(each: Dictionary) -> bool: return each.list == to.liste).map(func(each: Dictionary) -> String: return _place_of(each.row))
	if to.nom != note.nom or taken.any(func(name: String) -> bool: return name.to_lower() == to.dossier.to_lower()):
		to.dossier = Copies.Store.unique_folder_name(to.nom, taken)
	return {"wrong": "", "to": to}

# Son nom et son identifiant dans monde.json, seulement s'ils changent. Abîmé : laissé tel quel, sa ligne suffit ; tenu par un autre programme : pas maintenant, il dirait
# encore l'ancien identifiant, et sa ligne ne reviendrait pas (bring_line).
static func name_base(folder: String, to: Dictionary) -> bool:
	var Copies: GDScript = load(WORLD_COPIES)
	var file := folder.path_join(Folders.BASE)
	var base: Dictionary = Copies._read(file)
	if base.is_empty() and Files.busy(file):
		return false
	if base.is_empty() or (str(base.get("id", "")) == to.id and str(base.get("nom", "")) == to.nom):
		return true
	base.merge({"id": to.id, "nom": to.nom}, true)
	return Copies._write_index(file, base)

# Après bring_line : elle vient d'écrire la liste.
static var added := false

# Le monde est à cette place : sa ligne revient dans sa liste. Vrai aussi quand il n'y a rien à y remettre (il n'est plus là, ou il y est déjà noté) ; faux : pas maintenant.
# sure : seulement si son dossier dit que c'est lui, ou si c'est un monde dont la fiche est abîmée : sa ligne est alors la seule à savoir sa graine.
static func bring_line(note: Dictionary, to: Dictionary, sure := false) -> bool:
	added = false
	var lists := _read_lists()
	if not lists.wrong.is_empty():
		return false
	var Copies: GDScript = load(WORLD_COPIES)
	var place: Dictionary = lists.lists[to.liste]
	var folder: String = place.root.path_join(to.dossier)
	var said: Variant = Copies._read(folder.path_join(Folders.BASE)).get("id")
	if not DirAccess.dir_exists_absolute(folder) or (said is String and said != to.id) or (sure and not said is String and not Folders.is_world(folder)):
		return true
	var rows := _rows(lists)
	if rows.any(func(each: Dictionary) -> bool: return str(each.row.get("id", "")) == to.id or (each.list == to.liste and _place_of(each.row).to_lower() == to.dossier.to_lower())):
		_forget_draft(place.index)
		return true
	if not _bring_place(note, to):
		return false
	var before := str(note.get("liste_avant", ""))
	if to == home_of(note) and not before.is_empty() and place.text.md5_text() == note.get("liste_apres"):
		added = write_list(place.index, before)
		return added
	# Refait sous le même nom entre-temps (coupé en route, une ancienne version s'est ouverte avant OrbMeka Bureau) : de deux mondes du même nom, le jeu n'en montre qu'un.
	var name: String = Copies._free_name(to.nom, rows.map(func(each: Dictionary) -> String: return str(each.row.get("name", "")).to_lower()))
	if name != to.nom:
		to = to.merged({"nom": name}, true)
		if not name_base(folder, to):
			return false
	var line: Variant = JSON.parse_string(str(note.get("ligne", "")))
	if not line is Dictionary:
		return false
	line.merge({"id": to.id, "name": to.nom}, true)
	if line.has("folder") or to.dossier != to.id:
		line.folder = to.dossier
	var worlds: Array = place.data.worlds
	worlds.insert(_rank(worlds, note, before), line)
	added = write_list(place.index, _text_of(place.data))
	return added

# Juste avant le premier de ceux qui le suivaient ; sinon à son rang d'avant.
static func _rank(worlds: Array, note: Dictionary, before: String) -> int:
	var rank := int(load(WORLD_COPIES)._number(note.get("rang")))
	var old: Variant = JSON.parse_string(before) if not before.is_empty() else null
	if old is Dictionary and old.get("worlds") is Array:
		var now := worlds.map(_id_of)
		for next: Variant in old.worlds.slice(rank + 1):
			var at := now.find(_id_of(next))
			if at >= 0:
				return at
		return worlds.size()
	return clampi(rank, 0, worlds.size())

static func _id_of(row: Variant) -> String:
	return str(row.get("id", "")) if row is Dictionary else ""

# Son sous-dossier (s'il existe toujours) et son exception, sous son identifiant : presque toujours encore là. Illisible : jamais touché.
static func _bring_place(note: Dictionary, to: Dictionary) -> bool:
	var Copies: GDScript = load(WORLD_COPIES)
	var file: String = Copies.folders_file(_index())
	var kept: Dictionary = Copies._read(file)
	if kept.is_empty() and FileAccess.file_exists(file):
		return true
	var inside := str(note.get("sous_dossier", ""))
	var folders: Variant = Copies._dictionary(kept.get("folders")).get(to.liste)
	var placed: Dictionary = Copies._dictionary(kept.get("placed"))
	var exceptions: Array = kept.exceptions if kept.get("exceptions") is Array else []
	var changed := false
	if not inside.is_empty() and folders is Array and inside in folders and placed.get(to.id) != inside:
		placed[to.id] = inside
		changed = true
	if note.get("exception") is bool and note.exception and not to.id in exceptions:
		exceptions.append(to.id)
		changed = true
	if not changed:
		return true
	kept.merge({"version": 1, "folders": {}}, false)
	kept.merge({"placed": placed, "exceptions": exceptions}, true)
	return Copies._write_index(file, kept)
