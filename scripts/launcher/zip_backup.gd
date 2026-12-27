extends RefCounted
# Un zip de tous les dossiers d'OrbMeka, hors de ses dossiers, avant une version du jeu risquée (0.1.3.8, #482, demande de l'utilisateur) : si plus rien ne marche,
# « Réparer » le reprend (« Un autre dossier »).
# - Dedans : exactement une sauvegarde complète (backup.gd) : mondes, instances, réglages, copies de sécurité ; ni les versions du jeu, ni OrbMeka Bureau, qui se retéléchargent.
# - Le même code la copie d'abord dans son brouillon, chaque fichier relu et rien de mêlé ; le zip se fait à partir de là, à côté de sa place, puis il est relu en
#   entier et comparé, et seulement alors il reçoit son nom d'un coup : jamais un zip à moitié fait qui ressemble à un bon.
# - L'endroit est choisi par le joueur (NOTE), toujours hors des dossiers d'OrbMeka. Un sous-dossier NAME y est fait, pour ne rien mettre en vrac.
# - Les plus anciens s'en vont après chaque nouveau (KEPT), et seulement ceux qu'OrbMeka a faits sur ce PC (MADE_KEY) : un zip renommé, ou celui d'un autre PC dans le
#   même dossier (une clé USB qui sert aux deux), reste toujours.
# - « Tout sauvegarder » (0.1.3.10, #483) en fait un pareil, demandé par le joueur : même endroit, un autre nom (OWN), jamais dans MADE_KEY. Il ne compte pas dans KEPT et
#   ne s'efface jamais tout seul, même par le launcher de la 0.1.3.8 ou de la 0.1.3.9, ni par OrbMeka Bureau 0.1 : eux n'effacent que PATTERN, et ce qui est dans MADE_KEY.
# Rien du jeu ici : l'écran de départ s'en sert.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Files = preload("res://scripts/launcher/safe_files.gd")
const Backup = preload("res://scripts/launcher/backup.gd")
const ZipFiles = preload("res://scripts/launcher/zip_files.gd")

const NAME := "Sauvegardes OrbMeka"
# Dans les réglages du launcher (Instances.own_settings) : {"dossier", "garder", "dernier": {"fichier", "taille", "empreinte"}, "faits": {fichier: taille}}.
const NOTE := "sauvegardes-zip.json"
const PLACE_KEY := "dossier"
const KEEP_KEY := "garder"
const LAST_KEY := "dernier"
const MADE_KEY := "faits"
# Combien de zips automatiques garder ; 0 : tous (choix de l'utilisateur, 27.12). Se choisit dans la page « Stockage » (storage_page.gd).
const KEPT := 10
# « OrbMeka 2026-12-27 14h05 - version 0.1.3.8.zip », ou « … (2).zip » : une autre de la même minute.
const PATTERN := "^OrbMeka (\\d{4}-\\d\\d-\\d\\d) (\\d\\d)h(\\d\\d) - version (\\d+(?:\\.\\d+){1,5})(?: \\((\\d+)\\))?\\.zip$"
# Fait par « Tout sauvegarder » : « OrbMeka 2026-12-27 14h05 - version 0.1.3.10 - à garder.zip ». PATTERN ne le prend jamais pour l'un des siens ; ne pas rapprocher les deux.
const OWN := " - à garder"
const OWN_PATTERN := "^OrbMeka (\\d{4}-\\d\\d-\\d\\d) (\\d\\d)h(\\d\\d) - version (\\d+(?:\\.\\d+){1,5})" + OWN + "(?: \\((\\d+)\\))?\\.zip$"
# Ce qu'il faut de libre en plus du zip.
const SPARE := 16 * 1048576

const NOT_CHOSEN := "Choisis d'abord où ranger les sauvegardes."
const GONE := "« %s » n'est plus là (clé USB retirée ?)."
const NOT_THERE := "Ce dossier n'est pas là."
const INSIDE := "C'est dans les dossiers d'OrbMeka : choisis un autre endroit, pour que la sauvegarde reste si tout le reste est perdu."
const TOO_LONG := "Ce dossier est rangé trop profond pour Windows : choisis un endroit plus court."
const CANNOT := "Windows ne laisse pas écrire dans ce dossier : choisis-en un autre."
const NO_ROOM := "Il manque %s là où sont rangées les sauvegardes."
const NOT_WRITTEN := "Le zip n'a pas pu s'écrire dans « %s »."
const NOT_KEPT := "OrbMeka n'a pas pu retenir cet endroit : réessaie."
const NOT_ERASED := "« %s » n'a pas pu s'effacer : un autre programme s'en sert, ou Windows l'empêche."

static var last_error := ""
# Ce que le dernier zip n'a pas pris : des liens vers un autre endroit, en clair (backup.gd : _where).
static var left_out := []
# Essais : le dossier de l'utilisateur, à la place du vrai. Sans lui, un essai n'en reçoit aucun : il n'écrira jamais chez le joueur.
static var home := ""

# --- L'endroit ---

static func _note_path() -> String:
	return Instances.own_settings("launcher").path_join(NOTE) if Instances.on() and Instances.common.is_absolute_path() else ""

# Un zip qui se fait et la page « Stockage » : deux fils, une seule note. Celui qui l'écrit la relit d'abord, sans que l'autre passe entre les deux.
static var _lock := Mutex.new()

static func _note() -> Dictionary:
	_lock.lock()
	var note := {} if _note_path().is_empty() else Folders.read(_note_path())
	_lock.unlock()
	return note

# more et gone : les zips automatiques à ajouter dans MADE_KEY ({fichier: taille}) et à en enlever.
static func _keep(values: Dictionary, more := {}, gone := []) -> bool:
	_lock.lock()
	var kept_now := _write_note(values, more, gone)
	_lock.unlock()
	return kept_now

static func _write_note(values: Dictionary, more: Dictionary, gone: Array) -> bool:
	if _note_path().is_empty():
		return false
	var note := _note()
	# Tenue par un autre programme : jamais récrite sans le reste (l'endroit choisi, combien en garder).
	if note.is_empty():
		if [_note_path(), _note_path() + ".tmp"].any(Files.busy):
			return false
		note = _note()
	note.merge(values, true)
	if not more.is_empty() or not gone.is_empty():
		var ours: Dictionary = note[MADE_KEY] if note.get(MADE_KEY) is Dictionary else {}
		ours.merge(more, true)
		for name: String in gone:
			ours.erase(name)
		note[MADE_KEY] = ours
	return Folders.write(_note_path(), note)

# Le dossier choisi par le joueur ; "" : jamais demandé.
static func place() -> String:
	var path := str(_note().get(PLACE_KEY, ""))
	return path if path.is_absolute_path() and not path.contains("://") else ""

# Celui qu'on lui propose : « Sauvegardes OrbMeka », dans son dossier à lui ; "" : aucun (essai sans dossier donné).
static func proposed() -> String:
	var user := home if not home.is_empty() or Files.trying() else OS.get_environment("USERPROFILE")
	user = user.replace("\\", "/").trim_suffix("/")
	return user.path_join(NAME) if user.is_absolute_path() and not user.contains("://") and DirAccess.dir_exists_absolute(user) else ""

# folder : celui proposé, ou n'importe quel dossier ou disque. "" : retenu ; sinon pourquoi il ne va pas, en clair.
static func set_place(folder: String) -> String:
	var path := folder.strip_edges().trim_prefix("\"").trim_suffix("\"").replace("\\", "/")
	if not path.is_absolute_path() or path.contains("://"):
		return NOT_THERE
	path = path.simplify_path().trim_suffix("/")
	if path.get_file() != NAME:
		path = path.path_join(NAME)
	var above := path.get_base_dir()
	if not DirAccess.dir_exists_absolute(above):
		return NOT_THERE
	if _note_path().is_empty():
		return NOT_KEPT
	if _is_ours(path):
		return INSIDE
	if Folders.wide(path) + 72 > Folders.DEEPEST:
		return TOO_LONG
	if not Files.make_dirs(path) or not Files.can_write(path):
		return CANNOT
	return "" if _keep({PLACE_KEY: path}) else NOT_KEPT

# Parmi les dossiers d'OrbMeka (…/app_userdata/OrbMeka, OrbMeka-bureau…) : perdu avec eux, et mis lui-même dans la sauvegarde suivante. Par un lien aussi, même un lien
# vers un dossier du dessus.
static func _is_ours(path: String) -> bool:
	var ours := Instances.common.get_base_dir().to_lower() + "/"
	for time in range(8):
		if (path.to_lower() + "/").begins_with(ours):
			return true
		var above := path
		while above != above.get_base_dir() and not Instances._is_link(above):
			above = above.get_base_dir()
		var dir := DirAccess.open(above.get_base_dir()) if above != above.get_base_dir() else null
		var to := dir.read_link(above.get_file()).replace("\\", "/").trim_prefix("//?/") if dir != null else ""
		if not to.is_absolute_path():
			break
		path = to.simplify_path().trim_suffix("/") + path.trim_prefix(above)
	return false

# Choisi, mais plus là maintenant (clé USB retirée). Seulement effacé, son dossier se refait tout seul.
static func missing() -> bool:
	var path := place()
	return not path.is_empty() and not DirAccess.dir_exists_absolute(path) and not DirAccess.dir_exists_absolute(path.get_base_dir())

# Combien le joueur veut en garder ; 0 : tous, aussi quand son choix ne se lit pas.
static func kept() -> int:
	var note := _note()
	var value: Variant = note.get(KEEP_KEY)
	if value is float or value is int:
		return int(value) if value >= 0 else KEPT
	return 0 if note.is_empty() and Folders.unsure(_note_path()) else KEPT

static func set_kept(count: int) -> bool:
	return count >= 0 and _keep({KEEP_KEY: count})

# --- Ceux déjà faits ---

static var _pattern := RegEx.create_from_string(PATTERN)
static var _own_pattern := RegEx.create_from_string(OWN_PATTERN)

# Les zips automatiques, le plus récent d'abord : [{"path", "date": « 2026-12-27T14:05:00 », "version", "size", "number": 2 pour « (2) »}] ; own : ceux de « Tout sauvegarder ».
static func made(own := false) -> Array:
	var pattern := _own_pattern if own else _pattern
	var result := []
	var folder := place()
	for name: String in Folders.names_in(folder, true) if not folder.is_empty() else []:
		var about := pattern.search(name)
		if about != null:
			result.append({"path": folder.path_join(name), "date": "%sT%s:%s:00" % [about.get_string(1), about.get_string(2), about.get_string(3)], "version": about.get_string(4), "size": FileAccess.get_size(folder.path_join(name)), "number": maxi(int(about.get_string(5)), 1)})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.number > b.number if a.date == b.date else a.date > b.date)
	return result

# Tout ce que « Tout sauvegarder » a fait, le plus récent d'abord : ses zips, et ses dossiers d'avant la 0.1.3.10 (backup.gd).
static func asked_for() -> Array:
	var all := made(true) + Backup.made()
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.date > b.date)
	return all

# Combien de zips automatiques partiraient après le prochain, si l'on en gardait « most » (_drop_old) ; count : ceux qui comptent aujourd'hui (_counted).
static func going(most: int, count: int) -> int:
	return maxi(0, count + 1 - most) if most > 0 else 0

# Le dernier zip, si rien n'a changé depuis et s'il se relit en entier (une clé USB retirée trop tôt garde un zip de la bonne taille, troué) ; {} sinon. Dans un fil.
static func up_to_date() -> Dictionary:
	var last: Variant = _note().get(LAST_KEY)
	if not last is Dictionary:
		return {}
	for each: Dictionary in made() + made(true):
		if each.path.get_file() == str(last.get("fichier", "")) and each.size == int(last.get("taille", -1)):
			var seen := Backup._look("", true)
			return each if seen.wrong.is_empty() and _mark(seen) == str(last.get("empreinte", "")) and ZipFiles.whole(each.path, _stops).is_empty() else {}
	return {}

# L'empreinte de tout ce qui compte (seen : backup.gd, _look) : adresses, tailles et dates. Sans ce qui change à chaque ouverture du launcher (sa bibliothèque, ses
# notes, la dernière instance ouverte) : tout ça est quand même dans le zip.
static func _mark(seen: Dictionary) -> String:
	var apart: Array = (seen.data + [Instances.common]).map(func(data: String) -> String: return data.path_join("launcher") + "/")
	var sum := HashingContext.new()
	sum.start(HashingContext.HASH_MD5)
	var places: Array = seen.files.keys()
	places.sort()
	for file: String in places:
		var about: Array = seen.files[file]
		if apart.any(func(path: String) -> bool: return about[0].begins_with(path)) or about[0] in [_note_path(), _note_path() + ".tmp", Instances.root.path_join(Instances.CHOICE)]:
			continue
		sum.update(("%s|%d|%d\n" % [file, about[1], about[2]]).to_utf8_buffer())
	return sum.finish().hex_encode()

# --- En faire un ---

# Dans un fil. progress.call(fait, total). L'adresse du zip, ou "" (last_error) : rien n'a changé. S'arrête avec Backup.stopping. own : demandé par le joueur (OWN).
static func make(progress := Callable(), own := false) -> String:
	last_error = ""
	left_out = []
	var to := place()
	if to.is_empty():
		last_error = NOT_CHOSEN
	elif missing():
		last_error = GONE % to
	elif _is_ours(to):
		last_error = INSIDE
	elif not Files.make_dirs(to):
		last_error = CANNOT
	if not last_error.is_empty():
		return ""
	# La copie, le zip, puis sa relecture : trois fois la même quantité.
	var tell := func(part: int, done: int, all: int) -> void:
		if progress.is_valid():
			progress.call(all * part + done, all * 3)
	var path := Backup.make(func(done: int, all: int) -> void: tell.call(0, done, all), _finish.bind(to, tell, own))
	last_error = Backup.last_error
	return path

# work et name : ceux de backup.gd (make).
static func _finish(work: Dictionary, name: String, to: String, tell: Callable, own: bool) -> String:
	_clean(to)
	var space := Backup._space(to)
	if space >= 0 and space < work.seen.size + SPARE:
		return NO_ROOM % Backup._size_text(work.seen.size + SPARE - space)
	var draft := to.path_join("%s%d.zip" % [Backup.DRAFT, OS.get_process_id()])
	_erase(draft)
	var wrong := _write(work, draft, tell)
	if wrong.is_empty():
		wrong = _give_name(work, draft, to.path_join("OrbMeka %s%s.zip" % [name, OWN if own else ""]))
	if wrong == Backup.KILLED:
		return wrong
	if not wrong.is_empty():
		_erase(draft)
		return wrong
	var name_now: String = work.path.get_file()
	var size := FileAccess.get_size(work.path)
	var note := {LAST_KEY: {"fichier": name_now, "taille": size, "empreinte": _mark(work.seen)}}
	left_out = work.seen.links.map(Backup._where)
	if own:
		_keep(note)
		return ""
	_keep(note, {name_now: size})
	_drop_old(work.path)
	return ""

static func _stops() -> bool:
	return Backup.stopping

static func _write(work: Dictionary, draft: String, tell: Callable) -> String:
	# Tenu par ce programme tant que le brouillon sert : pas dans le zip.
	var skipped := [Files._held_name(Backup.HOLD)]
	var wrong := ZipFiles.pack(work.draft, draft, _dates(work), skipped, func(done: int, all: int) -> void: tell.call(1, done, all), _stops)
	if wrong.is_empty():
		if Backup._step("packed", draft):
			return Backup.KILLED
		wrong = ZipFiles.same(draft, work.draft, skipped, func(done: int, all: int) -> void: tell.call(2, done, all), _stops)
	if Backup.stopping:
		return Backup.STOPPED
	if wrong in [ZipFiles.BROKEN, ZipFiles.USED, ZipFiles.NOT_THERE] or wrong.begins_with(ZipFiles.NOT_WRITTEN.left(16)):
		# Vu d'ici : une clé pleine ou retirée, un antivirus.
		var space := Backup._space(draft.get_base_dir())
		return NO_ROOM % Backup._size_text(work.seen.size + SPARE - space) if space >= 0 and space < SPARE else NOT_WRITTEN % draft.get_base_dir()
	if wrong.is_empty() and Backup._step("checked", draft):
		return Backup.KILLED
	return wrong

# {adresse dans le zip: la date de l'original}, celles des dossiers aussi : « Réparer » s'en sert pour savoir lequel de deux fichiers est le plus récent.
static func _dates(work: Dictionary) -> Dictionary:
	var result := {}
	for place: String in work.kept.files:
		result[work.kept.files[place][2]] = work.kept.files[place][1]
	var parts := {Backup.OLD_PART: Instances.common, Backup.INSTANCES_PART: Instances.root, Backup.SETTINGS_PART: Instances.bureau(), Backup.OTHERS_PART: Instances.other_root(), Backup.FOUND_PART: Instances.common.get_base_dir().path_join(Instances.OLD_ASIDE)}
	for place: String in work.kept.folders:
		var part := place.get_slice("/", 0)
		var from: String = parts.get(part, "") + place.trim_prefix(part)
		var date := FileAccess.get_modified_time(from) if from.is_absolute_path() else 0
		if date > 0:
			result[work.kept.folders[place]] = date
	return result

# Un antivirus tient souvent un fichier tout neuf un instant : réessayé, 3 s environ. Jamais sur un zip déjà là.
static func _give_name(work: Dictionary, draft: String, wanted: String) -> String:
	var number := 1
	for time in range(100):
		if Backup.stopping:
			return Backup.STOPPED
		var to := wanted if number == 1 else "%s (%d).zip" % [wanted.trim_suffix(".zip"), number]
		if FileAccess.file_exists(to) or DirAccess.dir_exists_absolute(to):
			number += 1
		elif DirAccess.rename_absolute(draft, to) == OK:
			work.path = to
			return Backup.KILLED if Backup._step("zipped", to) else ""
		else:
			OS.delay_msec(30)
	return NOT_WRITTEN % wanted.get_base_dir()

# --- Effacer : ses brouillons et ses plus vieux zips ; et un seul, quand le joueur le demande ---

# Un zip d'OrbMeka, choisi par le joueur dans « Stockage », qui a confirmé. Faux : last_error.
static func remove(path: String) -> bool:
	last_error = ""
	_erase(path, _own_pattern if _own_pattern.search(path.get_file()) != null else _pattern)
	if not DirAccess.dir_exists_absolute(path.get_base_dir()):
		# La clé USB est retirée : le zip est toujours dessus.
		last_error = GONE % path.get_base_dir()
		return false
	if FileAccess.file_exists(path):
		last_error = NOT_ERASED % path.get_file()
		return false
	if _ours().has(path.get_file()):
		_keep({}, {}, [path.get_file()])
	return true

# Ceux faits sur ce PC : {fichier: taille}.
static func _ours() -> Dictionary:
	var ours: Variant = _note().get(MADE_KEY)
	return ours if ours is Dictionary else {}

# Les zips automatiques qui comptent dans KEPT : ceux de ce PC, encore là, le plus récent d'abord.
static func _counted() -> Array:
	var ours := _ours()
	return made().filter(func(each: Dictionary) -> bool: return ours.get(each.path.get_file()) == float(each.size))

# Les plus anciens, après un nouveau, qui reste toujours (une horloge du PC mal réglée pourrait le croire le plus vieux).
static func _drop_old(newest: String) -> void:
	var most := kept()
	var gone := []
	for each: Dictionary in _counted().slice(most) if most > 0 else []:
		if each.path != newest:
			_erase(each.path)
			# Tenu par un autre programme, ou la clé USB retirée : il compte toujours, et s'en ira une autre fois.
			if DirAccess.dir_exists_absolute(each.path.get_base_dir()) and not FileAccess.file_exists(each.path):
				gone.append(each.path.get_file())
	if not gone.is_empty():
		_keep({}, {}, gone)

# Ceux d'un programme arrêté en route : plus de 10 minutes.
static func _clean(folder: String) -> void:
	for name: String in Folders.names_in(folder, true):
		var path := folder.path_join(name)
		if name.begins_with(Backup.DRAFT) and Time.get_unix_time_from_system() - FileAccess.get_modified_time(path) > Backup.DRAFT_AGE:
			_erase(path)

# Un seul fichier, juste dans le dossier des zips, avec un nom qu'OrbMeka a donné. Toute autre adresse est refusée (vide : la racine du projet).
# pattern : les noms permis ; ceux de « Tout sauvegarder » seulement par remove.
static func _erase(path: String, pattern := _pattern) -> void:
	var folder := place()
	var name := path.get_file()
	if folder.is_empty() or path != folder.path_join(name) or not FileAccess.file_exists(path) or Instances._is_link(path):
		return
	if pattern.search(name) != null or (name.begins_with(Backup.DRAFT) and name.ends_with(".zip") and name.trim_prefix(Backup.DRAFT).trim_suffix(".zip").is_valid_int()):
		DirAccess.remove_absolute(path)
