extends RefCounted
# « Réparer un autre dossier » (0.1.3.7, #477, choix de l'utilisateur) : un dossier que le joueur choisit (une copie faite à la main, une sauvegarde, un ancien
# disque). La page est dans repair_page.gd.
# - examine : ce qu'il y a dedans, en lecture seule. Ce qui ne convient pas est refusé, et dit.
# - bring : le dossier choisi n'est JAMAIS changé. Il est copié dans un brouillon caché, parmi les instances (backup.gd : chaque fichier relu, ce qui bouge pendant
#   la copie repris), la copie est réparée (repair.gd), mise dans la version demandée (repair_versions.gd), puis devient d'un coup une nouvelle instance. Arrêté ou
#   tué avant : aucune instance, et le brouillon s'en va (clean_drafts).
# Une instance trouvée = une nouvelle instance : jamais deux mélangées. Rien n'est lancé, aucun lien n'est suivi. Pas copiés, car refaits ou retéléchargés : versions
# du jeu, liens, effets préparés, cache, journaux (Backup.SKIPPED, _skips).
const Launcher = preload("res://scripts/menus/launcher.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Files = preload("res://scripts/launcher/safe_files.gd")
const Backup = preload("res://scripts/launcher/backup.gd")
const Repair = preload("res://scripts/launcher/repair.gd")
const Versions = preload("res://scripts/launcher/repair_versions.gd")
const USER_SETTINGS := "res://scripts/menus/user_settings.gd"
# Une copie du dossier OrbMeka commence dans la dernière version du jeu qui range ainsi ses mondes (trois listes) et ses réglages (sans dossiers).
const AS_LISTS := "0.1.3.2"
# Là où sont les instances dans un bureau, et dans celui d'avant la 0.1.3.6.
const HOMES := ["instances", "OrbMeka-instances-1"]
# Dans le brouillon : les dates à remettre.
const DATES := "dates.txt"
# Leurs dates décident lequel est le plus récent (repair.gd : _is_latest, _look_restores).
const DATED := [".tmp", ".rep", ".neuf", ".avant"]
# Ce qui appartenait à l'instance d'origine : jamais deux « Mon jeu ».
const ONLY_ITS_OWN := [Instances.MINE_KEY, Instances.COPYING_KEY, Instances.OLD_WORLDS_KEY, Instances.OLD_SEEN_KEY]

const STOPPED := "Arrêté : rien n'a changé."
const NOWHERE := "Impossible ici : il n'y a pas de dossier d'instances."
const BUSY := "Une sauvegarde ou une réparation est déjà en cours."
const NOT_THERE := "Ce dossier n'est pas là."
const WHOLE_DISK := "C'est un disque entier : choisis un dossier."
const LINKED := "C'est un raccourci vers un autre endroit : choisis le vrai dossier."
const TOO_DEEP := "Ce dossier est rangé trop profond pour Windows : copie-le à un endroit plus court, puis choisis la copie."
const NOTHING := "Il n'y a ni monde ni instance d'OrbMeka dans ce dossier."
const ABOVE := "Ce sont des mondes : choisis le dossier qui les contient tous, ou un seul monde."
const ASIDE := "« %s » : mis de côté par une version d'avant, pas repris ici. Un monde dedans te manque ? Choisis son dossier."
const TOO_NEW := "« %s » vient d'une version du jeu plus récente (%s) : répare avec elle."
const NEW_LAYOUT := "« %s » est rangée par une version plus récente du jeu : répare avec elle."
const LONG_NAME := "Une adresse serait trop longue dans « %s » : choisis un nom plus court."
const NO_ROOM := "Il manque %s sur le disque : rien n'est copié."
const NO_DATES := "Windows n'a pas laissé garder les dates des fichiers : réessaie."
const NOT_NAMED := "Windows n'a pas laissé finir (un antivirus ?) : réessaie."
const OPEN := "OrbMeka est ouvert avec ces fichiers : ferme ses autres fenêtres, puis réessaie."

static var last_error := ""
# Mis à vrai depuis un autre fil (« Arrêter », page fermée). Seule la page le remet à faux, juste avant de lancer le fil. Vaut aussi pour la copie et la réparation.
static var stopping := false:
	set(value):
		stopping = value
		Backup.stopping = value
		Repair.stopping = value

# À appeler avant de lancer le reste dans un fil.
static func ready() -> void:
	Versions.ready()
	Repair.ready()

# --- Regarder ---

# Ne change rien, pas même une date. {"kind": « data » (un dossier OrbMeka), « bureau », « instance », « world », « backup » (une sauvegarde complète), "" : refusé,
# "worlds": combien, "size": octets à copier, "source": version du jeu d'où il vient ("" : on ne sait pas), "why": pourquoi il est refusé, "parts": ce qui
# deviendra chacun une instance, [{"name", "worlds", "source"}]}.
static func examine(folder: String) -> Dictionary:
	ready()
	var found := _quietly(_examine.bind(plain(folder)))
	var result := {"kind": found.kind, "worlds": 0, "size": 0, "source": "", "why": found.why, "parts": []}
	for unit: Dictionary in found.units if found.why.is_empty() else []:
		var source := str(_quietly(func() -> Dictionary: return Versions.guess(unit.from)).source)
		result.worlds += unit.worlds.size()
		result.size += unit.size
		result.parts.append({"name": unit.name, "worlds": unit.worlds.size(), "source": source})
		if not source.is_empty() and (result.source.is_empty() or Launcher.older(result.source, source)):
			result.source = source
	return result

# Folders.read ne remet alors aucun fichier à sa place.
static func _quietly(action: Callable) -> Dictionary:
	var before := Folders.still
	Folders.still = true
	var result: Dictionary = action.call()
	Folders.still = before
	return result

# Une adresse collée, avec ses guillemets ou ses « \ ».
static func plain(folder: String) -> String:
	var path := folder.strip_edges().trim_prefix("\"").trim_suffix("\"").replace("\\", "/")
	return path if path.is_empty() or path.contains("://") else path.simplify_path().trim_suffix("/")

# {"kind", "why", "units", "left": ce qui ne sera pas copié}. units : [{"kind": « data », « instance » ou « world », "from", "name", "extra": ce qu'une sauvegarde a mis à
# part (« adresses-longues »), [{"from", "inside", "file"}], "worlds": repair_versions.gd : worlds_in, "note": sa fiche, "size"}].
static func _examine(folder: String) -> Dictionary:
	var found := {"kind": "", "why": _refusal(folder), "units": [], "left": []}
	if not found.why.is_empty():
		return found
	found.kind = _kind(folder, found)
	if found.kind.is_empty():
		found.why = _hint(folder)
	for unit: Dictionary in found.units:
		_know(unit)
	# Le dossier des anciennes versions du jeu est toujours là, souvent vide : pas une instance de plus pour rien.
	if found.units.size() > 1:
		found.units = found.units.filter(func(unit: Dictionary) -> bool: return unit.kind != "data" or not unit.worlds.is_empty())
	for unit: Dictionary in found.units:
		var seen := _seen(unit, unit.label, {})
		unit.size = seen.size
		if found.why.is_empty():
			found.why = seen.wrong
	if stopping:
		found.why = STOPPED
	if not found.why.is_empty():
		found.kind = ""
	return found

static func _refusal(folder: String) -> String:
	if not folder.is_absolute_path() or folder.contains("://"):
		# « C: », sans rien derrière, n'est pas une adresse pour le moteur.
		return WHOLE_DISK if folder.length() == 2 and folder.ends_with(":") else NOT_THERE
	if folder.ends_with(":") or folder.get_base_dir() == folder or (folder.begins_with("//") and folder.count("/") < 4):
		return WHOLE_DISK
	if Folders.wide(folder) > Folders.DEEPEST:
		return TOO_DEEP
	if Instances._is_link(folder):
		return LINKED
	return "" if DirAccess.dir_exists_absolute(folder) else NOT_THERE

static func _kind(folder: String, found: Dictionary) -> String:
	if Repair._has(folder.path_join(Folders.BASE)):
		found.units = [_unit("world", folder)]
		return "world"
	if FileAccess.file_exists(folder.path_join(Backup.NOTE)) and [Backup.OLD_PART, Backup.INSTANCES_PART].any(func(name: String) -> bool: return DirAccess.dir_exists_absolute(folder.path_join(name))):
		_open_backup(folder, found)
		return "backup" if not found.units.is_empty() else ""
	if not Repair._has(folder.path_join(Instances.NOTE)):
		_open_bureau(folder, "", found)
		if not found.units.is_empty():
			return "bureau"
	if _is_one(folder):
		found.units = [_unit(_form(folder), folder)]
		return found.units[0].kind
	# Des dossiers copiés à la main côte à côte : OrbMeka et OrbMeka-bureau, ou plusieurs instances. Seulement juste dessous : ce peut être n'importe quel dossier.
	for name: String in _names_in(folder, "", found):
		var path := folder.path_join(name)
		if _is_one(path):
			found.units.append(_unit(_form(path), path, name))
		else:
			_open_bureau(path, name, found)
	if not found.units.is_empty():
		return "bureau"
	found.left = []
	if Folders.is_world(folder):
		found.units = [_unit("world", folder)]
		return "world"
	return ""

static func _hint(folder: String) -> String:
	return ABOVE if Folders.names_in(folder).any(func(name: String) -> bool: return Folders.is_world(folder.path_join(name))) else NOTHING

static func _unit(kind: String, from: String, label := "") -> Dictionary:
	var old := Instances._with_version.search(from.get_file())
	return {"kind": kind, "from": from, "label": label if not label.is_empty() else from.get_file(), "name": old.get_string(1) if old != null else from.get_file(), "extra": [], "worlds": [], "note": {}, "size": 0}

# Une instance, même sans sa fiche, ou un dossier OrbMeka ; pas un simple dossier qui en contient.
static func _is_one(folder: String) -> bool:
	return Repair._has(folder.path_join(Instances.NOTE)) or (Repair._like_an_instance(folder) and not Repair._holds_instance(folder))

# Le dossier OrbMeka n'a pas de fiche, et ses mondes sont dans des listes.
static func _form(folder: String) -> String:
	return "instance" if Repair._has(folder.path_join(Instances.NOTE)) or not Versions._shape(folder).is_empty() else "data"

# Un lien n'est jamais suivi, un brouillon jamais repris.
static func _names_in(folder: String, label: String, found: Dictionary) -> Array:
	return Folders.names_in(folder).filter(func(name: String) -> bool:
		if Instances._is_link(folder.path_join(name)):
			found.left.append(_link_words(label.path_join(name)))
			return false
		return not Repair._is_draft(name))

static func _link_words(place: String) -> String:
	return "« %s » est un raccourci vers un autre endroit : ce qu'il y a derrière n'est pas copié." % place.replace("/", " › ")

static func _open_bureau(folder: String, label: String, found: Dictionary) -> void:
	for name: String in HOMES:
		if DirAccess.dir_exists_absolute(folder.path_join(name)) and not Instances._is_link(folder.path_join(name)):
			_instances(folder.path_join(name), label.path_join(name) if not label.is_empty() else name, found)
	_leave_aside(folder, Instances.OLD_ASIDE.get_file(), found)

# Déjà à part avant : le mêler à une instance ferait des doubles. Mais c'est dit.
static func _leave_aside(folder: String, name: String, found: Dictionary) -> void:
	if not Folders.names_in(folder.path_join(name)).is_empty():
		found.left.append(ASIDE % name)

# Comme le launcher (Instances._all) : une instance n'en contient pas d'autre, un simple dossier peut en contenir.
static func _instances(root: String, label: String, found: Dictionary) -> void:
	if stopping or Folders.wide(root) > Folders.DEEPEST:
		found.why = found.why if stopping else TOO_DEEP
		return
	for name: String in _names_in(root, label, found):
		var path := root.path_join(name)
		if _is_one(path):
			found.units.append(_unit("instance", path, label.path_join(name)))
		else:
			_instances(path, label.path_join(name), found)

# Une sauvegarde complète (backup.gd) : ses parts, puis ce qu'elle a mis à part, remis dans l'instance d'où ça vient.
static func _open_backup(folder: String, found: Dictionary) -> void:
	var data := folder.path_join(Backup.OLD_PART)
	if DirAccess.dir_exists_absolute(data) and not Instances._is_link(data):
		found.units.append(_unit("data", data, Backup.OLD_PART))
	for part: String in [Backup.INSTANCES_PART, Backup.OTHERS_PART]:
		if DirAccess.dir_exists_absolute(folder.path_join(part)) and not Instances._is_link(folder.path_join(part)):
			_instances(folder.path_join(part), part, found)
	_leave_aside(folder, Backup.FOUND_PART, found)
	var aside := folder.path_join(Backup.ASIDE)
	var places: Variant = Folders.read(folder.path_join(Backup.NOTE)).get("adresses_longues")
	var known: Dictionary = places if places is Dictionary else {}
	# Un dossier avant ce qu'il contient.
	var numbers: Array = (Folders.names_in(aside) + Folders.names_in(aside, true)).filter(func(number: String) -> bool:
		if not known.has(number):
			found.left.append("« %s › %s » : la sauvegarde ne dit plus d'où ça vient." % [Backup.ASIDE, number])
		return known.has(number) and not Instances._is_link(aside.path_join(number)))
	numbers.sort_custom(func(a: String, b: String) -> bool: return str(known[a]).length() < str(known[b]).length())
	for number: String in numbers:
		var place := str(known[number])
		var from := aside.path_join(number)
		var homes: Array = found.units.filter(func(unit: Dictionary) -> bool: return place.begins_with(unit.label + "/"))
		if not homes.is_empty():
			homes[-1].extra.append({"from": from, "inside": place.trim_prefix(homes[-1].label + "/"), "file": FileAccess.file_exists(from)})
		elif place.get_slice("/", 0) in [Backup.INSTANCES_PART, Backup.OTHERS_PART] and DirAccess.dir_exists_absolute(from):
			# Toute une instance, ou un dossier d'instances.
			if _is_one(from):
				found.units.append(_unit("instance", from, place))
				found.units[-1].name = _unit("", place).name
			else:
				_instances(from, place, found)

# Ses mondes et sa fiche.
static func _know(unit: Dictionary) -> void:
	unit.worlds = Versions.worlds_in(unit.from)
	for extra: Dictionary in unit.extra:
		if not extra.file and extra.inside.get_slice("/", 0) in Instances.LISTS.values() and not "/%s/" % Folders.COPIES_INSIDE in extra.inside + "/":
			unit.worlds += Versions.worlds_in(extra.from) if Folders.is_world(extra.from) else Versions.worlds_under(extra.from)
	unit.note = Instances._read_note(unit.from) if unit.kind != "world" else {}

# Ce qu'il y a à copier (backup.gd : _look), en ce moment. inner : le nom de son dossier dans le brouillon ; lost : ce qui ne s'est pas lu.
static func _seen(unit: Dictionary, inner: String, lost: Dictionary) -> Dictionary:
	var seen := Backup._nothing(true, true)
	seen.folders[unit.label] = unit.label
	if unit.kind == "world":
		seen.folders[unit.label.path_join(Folders.WORLDS)] = ""
		seen.folders[_inside(unit)] = ""
		Backup._look_in(unit.from, _inside(unit), Backup.INSIDE, seen)
		# Une copie de sécurité choisie comme monde : c'en est un, maintenant.
		seen.files.erase(_inside(unit).path_join(Folders.COPY_NOTE))
	else:
		Backup._look_in(unit.from, unit.label, Backup.DATA, seen)
	for extra: Dictionary in unit.extra:
		var place: String = unit.label.path_join(extra.inside)
		for above: String in _above(place, unit.label):
			seen.folders[above] = ""
		if extra.file:
			if FileAccess.file_exists(extra.from):
				seen.files[place] = [extra.from, FileAccess.get_size(extra.from), FileAccess.get_modified_time(extra.from), ""]
				seen.size += Backup._place(FileAccess.get_size(extra.from))
		else:
			seen.folders[place] = ""
			Backup._look_in(extra.from, place, Backup.LAUNCHER if extra.inside == "launcher" else Backup.INSIDE, seen)
	# Sa fiche est récrite pour la nouvelle instance ; l'avertissement du dossier OrbMeka n'y a pas de sens.
	for name: String in [Instances.NOTE, Instances.NOTE + ".tmp", Instances.WARNING]:
		seen.files.erase(unit.label.path_join(name))
	for place: String in lost:
		seen.files.erase(place)
	for place: String in seen.folders:
		seen.folders[place] = inner + place.trim_prefix(unit.label)
	for place: String in seen.files:
		seen.files[place][3] = inner + place.trim_prefix(unit.label)
	return seen

static func _above(place: String, top: String) -> Array:
	var result := []
	var path := place.get_base_dir()
	while path.length() > top.length():
		result.push_front(path)
		path = path.get_base_dir()
	return result

# La place d'un monde seul. Une copie de sécurité porte une date : elle reprend le nom du monde.
static func _inside(unit: Dictionary) -> String:
	var name: String = unit.from.get_file()
	if Folders.is_copy(unit.from) and not unit.worlds.is_empty():
		name = Repair._catalog.Store.unique_folder_name(unit.worlds[0].name, [])
	return unit.label.path_join(Folders.WORLDS).path_join(name)

# D'où vient ce dossier du brouillon.
static func _origin(unit: Dictionary, place: String) -> String:
	var parts: Array = unit.extra.map(func(extra: Dictionary) -> Array: return [unit.label.path_join(extra.inside), extra.from])
	parts.reverse()
	parts.append([_inside(unit), unit.from] if unit.kind == "world" else [unit.label, unit.from])
	for part: Array in parts:
		if place == part[0] or place.begins_with(part[0] + "/"):
			return part[1] + place.trim_prefix(part[0])
	return ""

# --- En faire une instance ---

# Dans un fil. name : celui de la nouvelle instance ; plusieurs : « nom - le sien » ; déjà pris : « nom (2) ». version : "" pour celle de ce programme.
# progress.call(part de 0 à 1, ce qui se fait). {"made": leurs adresses, "worlds": combien, "left": ce qui n'a pas pu être retrouvé, en clair, "fixed": ce qui a été
# réparé, [{"where", "words", "why"}]} ; made vide (last_error) : rien n'a changé.
static func bring(folder: String, name: String, version := "", progress := Callable()) -> Dictionary:
	ready()
	var job := {"made": [], "worlds": 0, "left": [], "fixed": [], "draft": "", "hold": null, "progress": progress, "units": []}
	if not Backup._turn.try_lock():
		last_error = BUSY
	else:
		last_error = _bring(job, plain(folder), name, version if not version.is_empty() else Launcher.current_version())
		if last_error == Backup.KILLED:
			if job.hold != null:
				job.hold.close()
		else:
			Files.release(job.hold)
			if not job.draft.is_empty():
				Backup._erase(job.draft)
				Instances._sweep()
		Backup._turn.unlock()
	if job.made.is_empty():
		job = {"made": [], "worlds": 0, "left": [], "fixed": []}
	return {"made": job.made, "worlds": job.worlds, "left": job.left, "fixed": job.fixed}

static func _bring(job: Dictionary, folder: String, raw: String, version: String) -> String:
	if stopping:
		return STOPPED
	if not Instances.on() or not Instances.root.is_absolute_path() or Instances._is_link(Instances.root):
		return NOWHERE
	if Instances.bureau_too_new():
		return Instances.BUREAU_TOO_NEW
	var name := Instances.clean(raw)
	if name.is_empty():
		return Instances.last_error
	_say(job, 0.0, "Regarde ce dossier…")
	var found := _quietly(_examine.bind(folder))
	if not found.why.is_empty():
		return found.why
	job.units = found.units
	job.left = found.left
	for unit: Dictionary in job.units:
		var wrong := _unfit(unit, version)
		if not wrong.is_empty():
			return wrong
	clean_drafts()
	DirAccess.make_dir_recursive_absolute(Instances.root)
	var wrong := _name_all(job, name)
	if wrong.is_empty():
		wrong = _room(job, version)
	if not wrong.is_empty():
		return wrong
	if not Backup._new_draft(job, Instances.root):
		return Backup._not_written(Instances.root, Instances.FOLDER, Backup.BLOCK)
	if Backup._step("draft", job.draft):
		return Backup.KILLED
	wrong = _copy(job)
	for at: int in job.units.size() if wrong.is_empty() else 0:
		if wrong.is_empty():
			wrong = STOPPED if stopping else _prepare(job, job.units[at], version, 0.75 + 0.25 * at / job.units.size())
	if not wrong.is_empty():
		return STOPPED if wrong == Backup.STOPPED else wrong
	return STOPPED if stopping else _show(job)

static func _say(job: Dictionary, part: float, words: String) -> void:
	if job.progress.is_valid():
		job.progress.call(part, words)

# Pourquoi cette part ne peut pas venir ici ; "" : elle peut.
static func _unfit(unit: Dictionary, version: String) -> String:
	if Instances._layout_in(unit.note) > Instances.LAYOUT:
		return NEW_LAYOUT % unit.name
	var said := Versions._valid(unit.note.get("version"))
	if not said.is_empty() and Launcher.older(Launcher.current_version(), said):
		return TOO_NEW % [unit.name, said]
	var fits := Versions.judge(unit.worlds, version)
	if not fits.ok:
		return fits.why
	# Ceux de ce PC : quelqu'un y joue peut-être en ce moment.
	Repair._forget()
	return OPEN if (unit.from + "/").begins_with(Instances.common.get_base_dir() + "/") and Repair._programs_in(unit.from).any(Repair._lives) else ""

# Le nom de chacune, libre, et celui de son dossier dans le brouillon.
static func _name_all(job: Dictionary, name: String) -> String:
	var taken := (Folders.names_in(Instances.root) + Folders.names_in(Instances.root, true) + [Backup.ASIDE]).map(func(each: String) -> String: return each.to_lower())
	for at: int in job.units.size():
		var unit: Dictionary = job.units[at]
		var first := name if job.units.size() == 1 else ("%s - %s" % [name, unit.name]).left(Instances.MAX_NAME)
		first = first.rstrip(" .")
		unit.title = first
		var number := 2
		while unit.title.to_lower() in taken:
			var end := " (%d)" % number
			unit.title = first.left(Instances.MAX_NAME - end.length()).strip_edges() + end
			number += 1
		taken.append(unit.title.to_lower())
		var seen := _quietly(_seen.bind(unit, unit.title, {}))
		var longest := 0
		for place: String in seen.files.values().map(func(file: Array) -> String: return file[3]) + seen.folders.values():
			longest = maxi(longest, Folders.wide(place.trim_prefix(unit.title)))
		var left: int = Folders.DEEPEST - Folders.wide(Instances.root) - 1 - longest
		if Folders.wide(unit.title) > left or Folders.wide(Instances.root.path_join(unit.title)) > Instances.MOST:
			return LONG_NAME % unit.title
		# « .en-cours-12345-12/ » en plus, le temps du brouillon : un numéro si son nom n'y tient pas.
		left -= Backup.DRAFT.length() + 16
		unit.inner = unit.title if Folders.wide(unit.title) <= left else str(at + 1)
		if unit.inner.length() > left:
			return TOO_DEEP
	return ""

# Une autre version, ou des mondes à mettre dans de vrais dossiers : chacun est encore copié avant (Copies.protect).
static func _room(job: Dictionary, version: String) -> String:
	var size := Backup.MARGIN
	for unit: Dictionary in job.units:
		size += unit.size * (2 if unit.kind == "data" or str(unit.note.get("version", "")) != version else 1)
	var space := Backup._space(Instances.root)
	return NO_ROOM % Backup._size_text(size - space) if space >= 0 and space < size else ""

static func _copy(job: Dictionary) -> String:
	var all := 0
	for unit: Dictionary in job.units:
		all += unit.size
	var before := 0
	var dates := PackedStringArray()
	var needed := []
	for unit: Dictionary in job.units:
		var lost := {}
		var start := before
		var tell := func(done: int, _total: int) -> void: _say(job, 0.7 * (start + done) / maxi(all, 1), "Copie « %s »…" % unit.name)
		var work := {"draft": job.draft, "progress": tell, "done": 0, "total": unit.size, "told": 0, "sum": "", "lost": lost}
		var look := func() -> Dictionary: return _quietly(_seen.bind(unit, unit.inner, lost))
		var kept := {}
		var wrong := Backup._copy_same(work, look.call(), look, kept)
		if wrong.is_empty():
			wrong = Backup._check(job.draft, kept, [unit.inner])
		if not wrong.is_empty():
			return wrong
		before += unit.size
		for place: String in lost:
			job.left.append("%s ne se lit pas : un autre programme le tient, ou le disque est abîmé." % _told(unit, place))
		for place: String in work.seen.closed:
			job.left.append("Windows ne laisse pas ouvrir %s." % _told(unit, place))
		for place: String in work.seen.links:
			job.left.append(_link_words(_told(unit, place).trim_prefix("« ").trim_suffix(" »").replace(" › ", "/")))
		for place: String in kept.files:
			dates.append("%d\t%s" % [kept.files[place][1], job.draft.path_join(kept.files[place][2])])
			if DATED.any(func(end: String) -> bool: return place.ends_with(end)):
				needed.append([kept.files[place][1], job.draft.path_join(kept.files[place][2])])
		# Un dossier change de date avec ce qu'il contient : du plus profond au plus haut.
		var folders: Array = kept.folders.keys()
		folders.reverse()
		for place: String in folders:
			var date := FileAccess.get_modified_time(_origin(unit, place)) if not _origin(unit, place).is_empty() else 0
			if date > 0:
				dates.append("%d\t%s" % [date, job.draft.path_join(kept.folders[place])])
				if DATED.any(func(end: String) -> bool: return place.ends_with(end)):
					needed.append([date, job.draft.path_join(kept.folders[place])])
	_put_dates(job.draft.path_join(DATES), dates)
	return "" if needed.all(func(each: Array) -> bool: return FileAccess.get_modified_time(each[1]) == each[0]) else NO_DATES

# « Lac › monde.json », sans le dossier choisi lui-même.
static func _told(unit: Dictionary, place: String) -> String:
	var inside := place.trim_prefix(unit.label).trim_prefix("/")
	return "« %s »" % (inside if not inside.is_empty() else unit.name).replace("/", " › ")

# Le moteur ne sait pas donner une date à un fichier. Un seul programme pour toutes ; les adresses sont lues dans un fichier, jamais comme une commande.
static func _put_dates(list: String, dates: PackedStringArray) -> void:
	var file := FileAccess.open(list, FileAccess.WRITE)
	if file == null or not OS.has_feature("windows"):
		return
	file.store_string("\n".join(dates))
	file.close()
	OS.execute("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", "foreach ($line in [IO.File]::ReadAllLines('%s')) { $each = $line.Split([char]9); try { $date = [DateTimeOffset]::FromUnixTimeSeconds([long]$each[0]).UtcDateTime; if ([IO.Directory]::Exists($each[1])) { [IO.Directory]::SetLastWriteTimeUtc($each[1], $date) } else { [IO.File]::SetLastWriteTimeUtc($each[1], $date) } } catch { } }" % list.replace("'", "''")])

# Sa fiche, la réparation, puis la version demandée : encore dans le brouillon, où personne d'autre ne regarde.
static func _prepare(job: Dictionary, unit: Dictionary, version: String, part: float) -> String:
	var path: String = job.draft.path_join(unit.inner)
	if unit.kind == "data":
		# Ceux d'avant la 0.0.4.22, posés directement dans le dossier OrbMeka.
		load(USER_SETTINGS).copy_old_files(path, path.path_join("parametres"))
	var note: Dictionary = unit.note.duplicate(true)
	for key: String in ONLY_ITS_OWN:
		note.erase(key)
	note.version = _start(unit)
	note.rangement = Instances.LAYOUT
	note[Instances.LAUNCHER_KEY] = Instances.DESK
	# Une date à elle, jamais celle de l'original, ni de sa voisine : c'est à elle qu'une instance se reconnaît (instances.gd : _doubled ; la Poubelle).
	note.creation = Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system()) + int(Time.get_time_zone_from_system().bias) * 60 + job.units.find(unit))
	note.merge({Instances.OLD_KEY: not Launcher.knows_its_place(version)})
	if not Instances._write(path.path_join(Instances.NOTE), note):
		return Backup._not_written(job.draft, unit.inner, Backup.BLOCK)
	if unit.kind == "world" and not Folders.set_property(path, "", {}):
		return Backup._not_written(job.draft, unit.inner, Backup.BLOCK)
	# Son lien d'abord : son adresse est courte, tout s'y voit.
	if Instances.address(path).is_empty():
		return _or(Instances.last_error)
	# Un autre brouillon a pu avoir la même adresse : ce qu'on savait de ses copies n'est plus vrai.
	Folders.forget_copies(Instances.data_of(path, true))
	_say(job, part, "Répare « %s »…" % unit.name)
	_repair(job, unit, path)
	if Backup._step("repaired", path):
		return Backup.KILLED
	if stopping:
		return STOPPED
	_say(job, part, "Range les mondes de « %s »…" % unit.name)
	var now := Versions.turn(path, version)
	if now.is_empty() or not Versions.last_error.is_empty():
		return _or(Versions.last_error)
	# Aussi les copies de sécurité, et les fiches des mondes.
	if not Instances.arrange_worlds(now, version):
		return _or(Instances.last_error)
	if Backup._step("turned", now):
		return Backup.KILLED
	# Ce que seul le nouveau rangement montre.
	_repair(job, unit, now)
	_tell_left(job, unit, now)
	unit.ready = now
	return ""

# Un refus sans raison reste un refus : "" voudrait dire que c'est fait.
static func _or(why: String) -> String:
	return why if not why.is_empty() else NOT_NAMED

# La version du jeu où sa copie commence : celle de sa fiche, sinon la plus ancienne qui range ses fichiers ainsi.
static func _start(unit: Dictionary) -> String:
	if unit.kind == "world":
		return Launcher.current_version()
	var said := Versions._valid(unit.note.get("version"))
	if unit.kind == "instance" and not said.is_empty():
		return said
	var shape := Versions._shape(unit.from)
	return shape if not shape.is_empty() else AS_LISTS

static func _repair(job: Dictionary, unit: Dictionary, path: String) -> void:
	var found: Array = Repair._look_again(Repair._place(path)).filter(func(each: Dictionary) -> bool: return each.can)
	for each: Dictionary in Repair.fix(found) if not found.is_empty() else []:
		if each.done:
			job.fixed.append({"where": unit.title, "words": each.words, "why": each.why})

# Ce qui ne va toujours pas, et les mondes qu'on ne voit plus.
static func _tell_left(job: Dictionary, unit: Dictionary, path: String) -> void:
	var lines := []
	for each: Dictionary in Repair._look_again(Repair._place(path)):
		lines.append("%s %s" % [each.words, each.why])
	var there := Versions.worlds_in(Instances.data_of(path, true))
	job.worlds += there.size()
	var ids := there.map(func(world: Dictionary) -> String: return world.id)
	var names := there.map(func(world: Dictionary) -> String: return world.name)
	for world: Dictionary in unit.worlds:
		if not world.id in ids and not world.name in names:
			lines.append("Le monde « %s » n'a pas été retrouvé." % world.name)
	job.left.append_array(lines.map(func(line: String) -> String: return line if job.units.size() == 1 else "%s : %s" % [unit.title, line]))

# Chacune reçoit son nom d'un coup. La première nommée, on va au bout : elles sont toutes prêtes.
static func _show(job: Dictionary) -> String:
	_say(job, 1.0, "")
	for unit: Dictionary in job.units:
		var to := _name(unit.ready, Instances.root.path_join(unit.title))
		if to.is_empty():
			if job.made.is_empty():
				return NOT_NAMED
			job.left.append("« %s » n'a pas pu recevoir son nom : recommence." % unit.title)
			continue
		job.made.append(to)
		if Backup._step("named", to):
			return Backup.KILLED
		Instances.address(to)
	return ""

# Un antivirus tient souvent un fichier tout neuf un instant : réessayé, 3 s environ.
static func _name(from: String, wanted: String) -> String:
	var number := 1
	for time in range(100):
		var to := wanted if number == 1 else "%s (%d)" % [wanted, number]
		if DirAccess.dir_exists_absolute(to) or FileAccess.file_exists(to):
			number += 1
		elif DirAccess.rename_absolute(from, to) == OK:
			return to
		else:
			OS.delay_msec(30)
	return ""

# Les brouillons d'un programme arrêté en route : plus de 10 minutes, et plus personne dedans. À chaque bring, et au départ du jeu.
static func clean_drafts() -> void:
	if Instances.on() and Instances.root.is_absolute_path():
		Backup.clean_drafts(Instances.root)
