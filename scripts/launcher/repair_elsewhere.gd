extends RefCounted
# « Réparer un autre dossier » (0.1.3.7, #477, choix de l'utilisateur) : un dossier que le joueur choisit (une copie faite à la main, une sauvegarde, un ancien
# disque). La page est dans repair_page.gd.
# - examine : ce qu'il y a dedans, en lecture seule. Ce qui ne convient pas est refusé, et dit.
# - bring : le dossier choisi n'est JAMAIS changé. Il est copié dans un brouillon caché, parmi les instances (backup.gd : chaque fichier relu, ce qui bouge pendant
#   la copie repris), la copie est réparée (repair.gd), mise dans la version demandée (repair_versions.gd), puis devient d'un coup une nouvelle instance. Arrêté ou
#   tué avant : aucune instance, et le brouillon s'en va (clean_drafts).
# - bring_apart (0.1.3.8, #482, demande de l'utilisateur) : pareil, mais la copie réparée est posée à côté de l'original, « <nom> (réparé) », et rien ne va dans le jeu.
#   Elle garde sa version du jeu et sa façon de ranger. Sur un autre disque : copiée là-bas dans un brouillon, relue, puis nommée d'un coup.
# - Un zip (0.1.3.8, #482) vaut un dossier : ouvert une seule fois, dans un brouillon caché, gardé entre examine et bring ; forget l'enlève. Le zip ne change jamais.
# Une instance trouvée = une nouvelle instance : jamais deux mélangées. Rien n'est lancé, aucun lien n'est suivi. Pas copiés, car refaits ou retéléchargés : versions
# du jeu, liens, effets préparés, cache, journaux (Backup.SKIPPED, _skips).
const Launcher = preload("res://scripts/menus/launcher.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Files = preload("res://scripts/launcher/safe_files.gd")
const Backup = preload("res://scripts/launcher/backup.gd")
const Repair = preload("res://scripts/launcher/repair.gd")
const Versions = preload("res://scripts/launcher/repair_versions.gd")
const Known = preload("res://scripts/launcher/known_layout.gd")
const ZipFiles = preload("res://scripts/launcher/zip_files.gd")
const Shortcuts = preload("res://scripts/launcher/world_shortcuts.gd")
const USER_SETTINGS := "res://scripts/menus/user_settings.gd"
# Une copie du dossier OrbMeka commence dans la dernière version du jeu qui range ainsi ses mondes (trois listes) et ses réglages (sans dossiers).
const AS_LISTS := "0.1.3.2"
# Là où sont les instances dans un bureau, et dans celui d'avant la 0.1.3.6.
const HOMES := ["instances", "OrbMeka-instances-1"]
# Autour, sans compter : ce que Windows et les Mac posent tout seuls dans un dossier ou un zip.
const NOISE := ["desktop.ini", "thumbs.db", ".ds_store", "__macosx"]
# Ce que le bureau a en plus de ses instances ; depuis la 0.1.3.9, lui-même et ses journaux (desk.gd : PLACE, ENGINE).
const DESK_ONLY := ["applications", "parametres", "programme", "moteur", Instances.SAVES]
# À OrbMeka aussi, dans un bureau ou une sauvegarde complète : repris, ou dit autrement.
const BESIDE := HOMES + DESK_ONLY + [Instances.BUREAU, Instances.OLD_PLACE, "OrbMeka-a-retrouver", Instances.BUREAU_NOTE, Backup.NOTE, Backup.README, Backup.ASIDE,
	Backup.OLD_PART, Backup.INSTANCES_PART, Backup.OTHERS_PART, Backup.SETTINGS_PART, Backup.FOUND_PART]
# Dans les brouillons : le zip ouvert ; les parts réparées, remises ensemble ; et la copie faite sur un autre disque.
const OPENED := "z"
const TOGETHER := "ensemble"
const CARRIED := "copie-reparee"
const REPAIRED := " (réparé)"
# Ce qu'il faut de libre en plus sur l'autre disque : une clé USB est petite.
const SPARE := 16 * 1048576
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
const LONG_NAME := "Une adresse serait trop longue dans « %s » : choisis un nom plus court."
const NO_ROOM := "Il manque %s sur le disque : rien n'est copié."
const NO_DATES := "Windows n'a pas laissé garder les dates des fichiers : réessaie."
const NOT_NAMED := "Windows n'a pas laissé finir (un antivirus ?) : réessaie."
const OPEN := "OrbMeka est ouvert avec ces fichiers : ferme ses autres fenêtres, puis réessaie."
const NESTED := "Une autre instance est dedans : « %s ». Elle n'est pas reprise ici : choisis son dossier."
const ALONE := "« %s » : un monde hors d'une instance, pas repris ici. Choisis son dossier."
const LINKS_STAY := "Ses raccourcis de mondes mènent encore au monde d'origine, pas à sa copie. L'un d'eux est introuvable ? « Dire lequel », dans Mes mondes."
const MISSING := "« %s » manque dans cette sauvegarde."
const UNKNOWN := "Pas reconnu, et pas copié : %s."
const DESK_LEFT := "Seules les instances sont reprises : les réglages du bureau, la Poubelle et les sauvegardes restent dans l'original."
const GONE := "Cet endroit n'est plus là (clé USB retirée ?)."
const OURS := "C'est dans les dossiers d'OrbMeka : choisis un autre endroit, ou « Dans le jeu »."
const IN_IT := "C'est dans le dossier d'origine, qui ne doit pas changer : choisis un autre endroit."
const TOO_FAR := "L'adresse serait trop longue ici pour Windows : choisis un endroit plus court."
const NO_ROOM_THERE := "Il manque %s à cet endroit : rien n'y est laissé."
const CLOSED_THERE := "Windows ne laisse pas écrire à cet endroit (protégé ?) : choisis-en un autre."
const NOT_CARRIED := "La copie réparée n'a pas pu s'écrire à cet endroit : rien n'y est laissé."

static var last_error := ""
# Mis à vrai depuis un autre fil (« Arrêter », page fermée). Seule la page le remet à faux, juste avant de lancer le fil. Vaut aussi pour la copie et la réparation.
static var stopping := false:
	set(value):
		stopping = value
		Backup.stopping = value
		Repair.stopping = value

# À appeler avant de lancer le reste dans un fil.
static func ready() -> void:
	Repair.ready()
	Versions.ready()

# --- Regarder ---

# folder : un dossier, ou un zip (dans un fil : l'ouvrir prend du temps ; progress.call(part, ce qui se fait)). Ne change rien, pas même une date. {"kind": « data » (un
# dossier OrbMeka), « bureau », « instance », « world », « backup » (une sauvegarde complète), "" : refusé, "worlds": combien, "size": octets à copier, "source": version du
# jeu d'où il vient ("" : on ne sait pas), "why": pourquoi il est refusé, "parts": ce qui deviendra chacun une instance, [{"name", "worlds", "source"}], "zip": c'en est un,
# "from": le dossier regardé (ce que le zip contient), "whole": octets à copier à part, "longest": la plus longue adresse, à part}.
static func examine(folder: String, progress := Callable()) -> Dictionary:
	ready()
	var chosen := plain(folder)
	var opened := {"folder": chosen, "why": ""}
	if _is_zip(chosen):
		if Backup._turn.try_lock():
			opened = _open(chosen, progress)
			Backup._turn.unlock()
		else:
			opened.why = BUSY
	else:
		forget(true)
	var found := _quietly(_examine.bind(opened.folder, _called(chosen))) if opened.why.is_empty() else {"kind": "", "why": opened.why, "units": []}
	var result := {"kind": found.kind, "worlds": 0, "size": 0, "source": "", "why": found.why, "parts": [], "zip": _is_zip(chosen), "from": opened.folder, "whole": 0, "longest": 0}
	for unit: Dictionary in found.units if found.why.is_empty() else []:
		var source := str(_quietly(func() -> Dictionary: return Versions.guess(unit.from)).source)
		result.worlds += unit.worlds.size()
		result.size += unit.size
		result.parts.append({"name": unit.name, "worlds": unit.worlds.size(), "source": source})
		if not source.is_empty() and (result.source.is_empty() or Launcher.older(result.source, source)):
			result.source = source
	if not found.why.is_empty():
		forget(true)
		return result
	if found.units.size() == 1:
		result.from = found.units[0].from
	result.whole = result.size + found.rest.reduce(func(sum: int, unit: Dictionary) -> int: return sum + unit.size, 0)
	result.longest = found.longest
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

# --- Un zip (0.1.3.8, #482) ---

# Celui qui est ouvert : {"zip", "size", "date", "draft", "hold", "folder"} ; {} : aucun.
static var _opened := {}
static var _sweeper: Thread

static func _is_zip(path: String) -> bool:
	return path.get_extension().to_lower() == "zip" and path.is_absolute_path() and not path.contains("://") and FileAccess.file_exists(path)

# Le nom du dossier choisi, ou celui du zip sans « .zip ».
static func _called(chosen: String) -> String:
	var name := chosen.get_file()
	name = (name.get_basename() if _is_zip(chosen) else name).strip_edges().rstrip(" .")
	return name if not name.is_empty() else "OrbMeka"

# {"folder", "why"}. Le même zip, pas changé depuis : déjà ouvert.
static func _open(zip: String, progress := Callable()) -> Dictionary:
	var about := {"zip": zip, "size": FileAccess.get_size(zip), "date": FileAccess.get_modified_time(zip)}
	if not _opened.is_empty() and ["zip", "size", "date"].all(func(key: String) -> bool: return _opened[key] == about[key]) and DirAccess.dir_exists_absolute(_opened.folder):
		return {"folder": _opened.folder, "why": ""}
	forget(true)
	var why := _unpack(zip, about, progress)
	if not why in ["", STOPPED, Backup.KILLED] and not FileAccess.file_exists(zip):
		why = GONE
	if why == Backup.KILLED:
		about.hold.close()
	elif not why.is_empty() and about.has("draft"):
		_drop(about)
	elif why.is_empty():
		_opened = about
	return {"folder": about.get("folder", zip), "why": why}

static func _unpack(zip: String, about: Dictionary, progress: Callable) -> String:
	if stopping:
		return STOPPED
	if not Instances.on() or not Instances.root.is_absolute_path() or Instances._is_link(Instances.root):
		return NOWHERE
	if Instances._is_link(zip):
		return LINKED
	var inside := ZipFiles.look(zip)
	if not inside.why.is_empty():
		return inside.why
	# Le zip ouvert, puis sa copie réparée.
	var size := Backup.MARGIN
	for file: Dictionary in inside.files:
		size += Backup._place(file.size) * 2
	var space := Backup._space(Instances.root)
	if space >= 0 and space < size:
		return NO_ROOM % Backup._size_text(size - space)
	clean_drafts()
	DirAccess.make_dir_recursive_absolute(Instances.root)
	about.merge({"draft": "", "hold": null})
	if not Backup._new_draft(about, Instances.root):
		return Backup._not_written(Instances.root, Instances.FOLDER, Backup.BLOCK)
	# Ses fichiers sont juste à la racine du zip : le dossier qui les reçoit prend son nom, s'il a la place.
	var name: String = Repair._catalog.Store.unique_folder_name(_called(zip), [])
	var tops := {}
	for place: String in inside.files.map(func(file: Dictionary) -> String: return file.name) + inside.folders:
		tops[place.get_slice("/", 0).to_lower()] = true
	if tops.size() == 1 or name.is_empty() or Folders.wide(about.draft.path_join(name)) + 1 + inside.longest > Folders.DEEPEST:
		name = OPENED
	about.folder = about.draft.path_join(name)
	if not Files.make_dirs(about.folder):
		return Backup._not_written(about.draft, Instances.FOLDER, Backup.BLOCK)
	var killed := [false]
	var why := ZipFiles.unpack(zip, about.folder, func(done: int, all: int) -> void:
		if progress.is_valid():
			progress.call(done / maxf(all, 1.0), "Ouvre « %s »…" % zip.get_file())
	, func() -> bool:
		killed[0] = killed[0] or Backup._step("unpack", about.draft)
		return stopping or killed[0])
	if killed[0] or (why.is_empty() and Backup._step("opened", about.draft)):
		return Backup.KILLED
	if stopping or why == ZipFiles.STOPPED:
		return STOPPED
	space = Backup._space(Instances.root)
	return NO_ROOM % Backup._size_text(size - space) if why.begins_with(ZipFiles.NOT_WRITTEN.get_slice("%", 0)) and space >= 0 and space < Backup.MARGIN else why

# Le zip ouvert ne sert plus : son brouillon s'en va, dans un autre fil (des milliers de fichiers), ou tout de suite (now : déjà dans un fil, ou la page se ferme).
static func forget(now := false) -> void:
	var opened := _opened
	_opened = {}
	if _sweeper != null and (now or not opened.is_empty()):
		_sweeper.wait_to_finish()
		_sweeper = null
	if opened.is_empty():
		return
	if now:
		_drop(opened)
	else:
		_sweeper = Thread.new()
		_sweeper.start(_drop.bind(opened))

static func _drop(opened: Dictionary) -> void:
	Files.release(opened.hold)
	Backup._erase(opened.draft)

# Un seul dossier autour, et rien d'autre (un dossier mis dans un zip à la main, ou ouvert par l'Explorateur) : c'est ce qu'il y a dedans qui compte.
static func _top(folder: String) -> String:
	var path := folder
	var known := (HOMES + ["launcher", "parametres", Folders.COPIES, Folders.OLD_COPIES] + Instances.LISTS.values()).map(func(name: String) -> String: return name.to_lower())
	for time in range(4):
		var inside := Folders.names_in(path).filter(func(name: String) -> bool: return not name.to_lower() in NOISE)
		var files := Folders.names_in(path, true).filter(func(name: String) -> bool: return not name.to_lower() in NOISE)
		if inside.size() != 1 or not files.is_empty() or inside[0].to_lower() in known or Repair._is_draft(inside[0]) or Instances._is_link(path.path_join(inside[0])) or \
				Repair._like_an_instance(path) or Folders.is_world(path):
			break
		path = path.path_join(inside[0])
	return path

# --- Ce qu'il y a dedans ---

# {"kind", "why", "units", "rest", "left": ce qui ne sera pas copié, "others": ce qui est à côté, pas reconnu, "longest": la plus longue adresse, à part}.
# units : [{"kind": « data », « instance » ou « world »,
# "from", "name", "extra": ce qu'une sauvegarde a mis à part (« adresses-longues »), [{"from", "inside", "file"}], "worlds": repair_versions.gd : worlds_in, "note": sa
# fiche, "size", "place": son adresse dans la copie réparée à part ("" : c'est elle)}]. rest : pareil, ce qui n'a rien à réparer (« rest »), et ne va jamais dans le jeu.
# called : le nom de ce qui a été choisi.
static func _examine(chosen: String, called: String) -> Dictionary:
	var found := {"kind": "", "why": _refusal(chosen), "units": [], "rest": [], "left": [], "longest": 0, "desk": false, "backup": "", "others": []}
	if not found.why.is_empty():
		return found
	var folder := _top(chosen)
	found.kind = _kind(folder, found)
	if found.kind.is_empty():
		found.why = _hint(folder)
	for unit: Dictionary in found.units:
		_know(unit)
	# Ouvert sous un nom passe-partout : le zip donne quand même le sien.
	if chosen.get_file() == OPENED and not found.units.is_empty() and found.units[0].from == chosen:
		found.units[0].name = _unit("", called).name
	# Le dossier des anciennes versions du jeu est toujours là, souvent vide : pas une instance de plus pour rien.
	var empty: Array = found.units.filter(func(unit: Dictionary) -> bool: return unit.kind == "data" and unit.worlds.is_empty())
	if empty.size() < found.units.size():
		for unit: Dictionary in empty:
			found.units.erase(unit)
			unit.kind = "rest"
			found.rest.append(unit)
	if not found.units.is_empty() and found.units[0].from != folder:
		_look_beside(folder, found)
	var around := folder.trim_prefix(chosen).trim_prefix("/")
	while not around.is_empty() and around.get_slice("/", 0).to_lower() == called.to_lower():
		around = around.trim_prefix(around.get_slice("/", 0)).trim_prefix("/")
	var alone: bool = found.units.size() == 1 and found.rest.is_empty() and found.units[0].from == folder
	for unit: Dictionary in found.units + found.rest:
		unit.place = around if alone else around.path_join(unit.label)
		var seen := _seen(unit, unit.label, {})
		unit.size = seen.size
		if found.why.is_empty():
			found.why = seen.wrong
		var top := _inside(unit) if unit.kind == "world" else str(unit.label)
		for place: String in seen.folders.keys() + seen.files.keys():
			found.longest = maxi(found.longest, Folders.wide(unit.place + place.trim_prefix(top)))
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
	# Sans sa note, ses deux parts la disent encore.
	var parts := [Backup.OLD_PART, Backup.INSTANCES_PART].filter(func(name: String) -> bool: return DirAccess.dir_exists_absolute(folder.path_join(name)))
	if parts.size() == 2 or (parts.size() == 1 and FileAccess.file_exists(folder.path_join(Backup.NOTE))):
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
	# Sauf le dossier des instances lui-même : le joueur les y range dans des dossiers à lui.
	var home := HOMES.any(func(name: String) -> bool: return name.to_lower() == folder.get_file().to_lower())
	for name: String in _names_in(folder, "", found):
		var path := folder.path_join(name)
		if _is_one(path):
			found.units.append(_unit(_form(path), path, name))
		elif home and not Folders.is_world(path):
			_instances(path, name, found)
		else:
			_open_bureau(path, name, found)
	if not found.units.is_empty():
		return "bureau"
	found.left = []
	if Folders.is_world(folder):
		found.units = [_unit("world", folder)]
		return "world"
	return ""

# Ce que personne n'a pris juste dans ce dossier. Un monde seul est dit : sans ça, on le croirait repris avec le reste.
static func _look_beside(folder: String, found: Dictionary) -> void:
	var known: Array = (found.units + found.rest).map(func(unit: Dictionary) -> String: return unit.label.get_slice("/", 0)) + BESIDE
	for name: String in Folders.names_in(folder) + Folders.names_in(folder, true):
		var path := folder.path_join(name)
		if name in known or name.to_lower() in NOISE or Repair._is_draft(name) or Instances._is_link(path):
			continue
		var alone := [name]
		if not Folders.is_world(path):
			alone = Folders.names_in(path).filter(func(each: String) -> bool: return Folders.is_world(path.path_join(each))).map(func(each: String) -> String: return name.path_join(each))
		var lines := alone.map(func(place: String) -> String: return ALONE % place.replace("/", " › "))
		# Une instance à côté, ou rangée plus bas : ses mondes manqueraient sans un mot.
		for each: String in ([""] if _is_one(path) else Folders.names_in(path)) if not Folders.is_world(path) else []:
			if not Instances._is_link(path.path_join(each)) and _is_one(path.path_join(each)):
				lines.append(NESTED % (name if each.is_empty() else "%s › %s" % [name, each]))
		found.left.append_array(lines.filter(func(line: String) -> bool: return not line in found.left))
		if lines.is_empty():
			found.others.append(name)

static func _hint(folder: String) -> String:
	return ABOVE if Folders.names_in(folder).any(func(name: String) -> bool: return Folders.is_world(folder.path_join(name))) else NOTHING

static func _unit(kind: String, from: String, label := "") -> Dictionary:
	var old := Instances._with_version.search(from.get_file())
	return {"kind": kind, "from": from, "label": label if not label.is_empty() else from.get_file(), "name": old.get_string(1) if old != null else from.get_file(), "extra": [], "worlds": [], "note": {}, "size": 0,
		"place": "", "apart": false, "where": Backup.DATA}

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
			found.desk = found.desk or DESK_ONLY.any(func(other: String) -> bool: return DirAccess.dir_exists_absolute(folder.path_join(other)))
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
		elif Folders.is_world(path):
			found.left.append(ALONE % label.path_join(name).replace("/", " › "))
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
	# Rien à réparer dedans, mais la copie à part les garde.
	for part: String in [Backup.SETTINGS_PART, Backup.FOUND_PART]:
		if DirAccess.dir_exists_absolute(folder.path_join(part)) and not Instances._is_link(folder.path_join(part)):
			found.rest.append(_unit("rest", folder.path_join(part), part))
			found.rest[-1].where = Backup.INSIDE
	found.backup = folder
	var aside := folder.path_join(Backup.ASIDE)
	var places: Variant = Folders.read(folder.path_join(Backup.NOTE)).get("adresses_longues")
	var known: Dictionary = places if places is Dictionary else {}
	# Un dossier avant ce qu'il contient.
	var numbers: Array = (Folders.names_in(aside) + Folders.names_in(aside, true)).filter(func(number: String) -> bool:
		if not known.has(number):
			found.left.append("« %s › %s » : la sauvegarde ne dit plus d'où ça vient." % [Backup.ASIDE, number])
		return known.has(number) and not Instances._is_link(aside.path_join(number)))
	for number: String in known:
		if not number in numbers:
			found.left.append(MISSING % str(known[number]).replace("/", " › "))
	numbers.sort_custom(func(a: String, b: String) -> bool: return str(known[a]).length() < str(known[b]).length())
	for number: String in numbers:
		var place := str(known[number])
		var from := aside.path_join(number)
		var homes: Array = (found.rest + found.units).filter(func(unit: Dictionary) -> bool: return place.begins_with(unit.label + "/"))
		if not homes.is_empty():
			homes[-1].extra.append({"from": from, "inside": place.trim_prefix(homes[-1].label + "/"), "file": FileAccess.file_exists(from)})
		elif place.get_slice("/", 0) in [Backup.INSTANCES_PART, Backup.OTHERS_PART] and DirAccess.dir_exists_absolute(from):
			# Toute une instance, ou un dossier d'instances.
			if _is_one(from):
				found.units.append(_unit("instance", from, place))
				found.units[-1].name = _unit("", place).name
			else:
				_instances(from, place, found)
		else:
			found.left.append("« %s » n'est pas repris." % place.replace("/", " › "))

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
		Backup._look_in(unit.from, unit.label, unit.where, seen)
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
	# Sa fiche est récrite pour la nouvelle instance ; l'avertissement du dossier OrbMeka n'y a pas de sens. À part, tout reste.
	for name: String in [Instances.NOTE, Instances.NOTE + ".tmp", Instances.WARNING] if not unit.apart else []:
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

# La place d'un monde seul. Une copie de sécurité porte une date, et un zip le nom que le joueur lui a donné : il reprend le nom du monde.
static func _inside(unit: Dictionary) -> String:
	var name: String = unit.from.get_file()
	if (Folders.is_copy(unit.from) or unit.from == _opened.get("folder", "")) and not unit.worlds.is_empty():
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

# Dans un fil. folder : un dossier, ou un zip. name : celui de la nouvelle instance ; plusieurs : « nom - le sien » ; déjà pris : « nom (2) ». version : "" pour celle de
# ce programme ; une instance d'une version du jeu plus récente garde toujours la sienne (_for). progress.call(part de 0 à 1, ce qui se fait). {"made": leurs adresses, "worlds": combien, "left": ce qui n'a pas pu être retrouvé, en clair, "fixed": ce
# qui a été réparé, [{"where", "words", "why"}]} ; made vide (last_error) : rien n'a changé.
static func bring(folder: String, name: String, version := "", progress := Callable()) -> Dictionary:
	return _run(folder, progress, _bring.bind(name, version if not version.is_empty() else Launcher.current_version()))

# Pareil, mais la copie réparée est posée dans parent ("" : juste à côté de l'original) ; made : son adresse, une seule.
static func bring_apart(folder: String, parent := "", progress := Callable()) -> Dictionary:
	return _run(folder, progress, _bring_apart.bind(parent))

static func _run(folder: String, progress: Callable, work: Callable) -> Dictionary:
	ready()
	var job := {"made": [], "worlds": 0, "left": [], "fixed": [], "draft": "", "hold": null, "progress": progress, "units": [], "chosen": plain(folder), "share": 0.7, "skips": ["inside"]}
	if not Backup._turn.try_lock():
		last_error = BUSY
	else:
		last_error = work.call(job)
		if last_error == Backup.KILLED:
			for hold: FileAccess in [job.hold, _opened.get("hold")]:
				if hold != null:
					hold.close()
			_opened = {}
		else:
			Files.release(job.hold)
			if not job.draft.is_empty():
				Backup._erase(job.draft)
				Instances._sweep()
			forget(true)
		Backup._turn.unlock()
	if job.made.is_empty():
		job = {"made": [], "worlds": 0, "left": [], "fixed": []}
	return {"made": job.made, "worlds": job.worlds, "left": job.left, "fixed": job.fixed}

# Ce qu'il y a dedans, prêt à copier : {"why", …} (_examine).
static func _begin(job: Dictionary) -> Dictionary:
	if stopping:
		return {"why": STOPPED}
	if not Instances.on() or not Instances.root.is_absolute_path() or Instances._is_link(Instances.root):
		return {"why": NOWHERE}
	if Instances.bureau_too_new():
		return {"why": Instances.BUREAU_TOO_NEW}
	_say(job, 0.0, "Regarde ce dossier…")
	var opened := {"folder": job.chosen, "why": ""}
	if _is_zip(job.chosen):
		opened = _open(job.chosen, func(_part: float, words: String) -> void: _say(job, 0.0, words))
	if not opened.why.is_empty():
		return opened
	var found := _quietly(_examine.bind(opened.folder, _called(job.chosen)))
	job.units = found.units
	job.left = found.left
	return found

static func _bring(job: Dictionary, raw: String, version: String) -> String:
	var name := Instances.clean(raw)
	var wrong: String = Instances.last_error
	var found := _begin(job) if not name.is_empty() or stopping else {"why": wrong}
	if not found.why.is_empty():
		return found.why
	for unit: Dictionary in job.units:
		wrong = _unfit(unit, _for(unit, version))
		if not wrong.is_empty():
			return wrong
	clean_drafts()
	DirAccess.make_dir_recursive_absolute(Instances.root)
	wrong = _name_all(job, name)
	if wrong.is_empty():
		wrong = _room(job, version)
	if wrong.is_empty():
		wrong = _start_draft(job)
	if wrong.is_empty():
		wrong = _copy(job)
	for at: int in job.units.size() if wrong.is_empty() else 0:
		if wrong.is_empty():
			wrong = STOPPED if stopping else _prepare(job, job.units[at], _for(job.units[at], version), 0.75 + 0.25 * at / job.units.size())
	if not wrong.is_empty():
		return STOPPED if wrong == Backup.STOPPED else wrong
	return STOPPED if stopping else _show(job)

static func _start_draft(job: Dictionary) -> String:
	if not Backup._new_draft(job, Instances.root):
		return Backup._not_written(Instances.root, Instances.FOLDER, Backup.BLOCK)
	return Backup.KILLED if Backup._step("draft", job.draft) else ""

static func _say(job: Dictionary, part: float, words: String) -> void:
	if job.progress.is_valid():
		job.progress.call(part, words)

# La version du jeu de cette part, une fois ici : celle qui est demandée ; mais jamais plus ancienne que la sienne, si ce bureau ne la connaît pas.
static func _for(unit: Dictionary, version: String) -> String:
	var said := Versions._valid(unit.note.get("version"))
	return said if Known.later(said) else version

# La version du jeu la plus récente dont cette part garde une trace ; "" : aucune.
static func _seen_in(unit: Dictionary) -> String:
	var newest := Versions._valid(unit.note.get("version"))
	for version: String in [newest] if not newest.is_empty() else _quietly(func() -> Dictionary: return {"all": Versions._traces(unit.from, unit.worlds)}).all + unit.worlds.map(func(world: Dictionary) -> String: return world.version):
		if not version.is_empty() and (newest.is_empty() or Launcher.older(newest, version)):
			newest = version
	return newest

# Pourquoi cette part ne peut pas venir ici ; "" : elle peut. version : "" si elle garde la sienne.
static func _unfit(unit: Dictionary, version: String) -> String:
	# Un monde seul et le dossier OrbMeka n'ont pas de fiche : leurs mondes sont jugés un par un.
	var unknown := Known.why_not_note(unit.note, _seen_in(unit), unit.name) if unit.kind == "instance" else ""
	if not unknown.is_empty():
		return unknown
	# Elle y est déjà : rien ne change pour ses mondes.
	var there: bool = unit.kind == "instance" and Versions._valid(unit.note.get("version")) == version
	var fits := Versions.judge(unit.worlds, version) if not version.is_empty() and not there and not Known.later(version) else {"ok": true}
	if not fits.ok:
		return fits.why
	# Ceux de ce PC : quelqu'un y joue peut-être en ce moment.
	Repair._forget()
	return OPEN if _within(unit.from, Instances.common.get_base_dir()) and Repair._programs_in(unit.from).any(Repair._lives) else ""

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
		size += unit.size * (2 if unit.kind == "data" or str(unit.note.get("version", "")) != _for(unit, version) else 1)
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
		var tell := func(done: int, _total: int) -> void: _say(job, job.share * (start + done) / maxi(all, 1), "Copie « %s »…" % unit.name)
		var work := {"draft": job.draft, "progress": tell, "done": 0, "total": unit.size, "told": 0, "sum": "", "lost": lost}
		var look := func() -> Dictionary: return _quietly(_seen.bind(unit, unit.inner, lost))
		var kept := {}
		var wrong := Backup._copy_same(work, look.call(), look, kept)
		if wrong.is_empty():
			wrong = Backup._check(job.draft, kept, [unit.inner])
		# Sa clé USB retirée, tout a l'air effacé exprès : le brouillon n'est plus qu'un morceau.
		if not wrong in [Backup.KILLED, Backup.STOPPED] and not DirAccess.dir_exists_absolute(unit.from):
			wrong = GONE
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
	ZipFiles.put_dates(job.draft, dates)
	return "" if needed.all(func(each: Array) -> bool: return FileAccess.get_modified_time(each[1]) == each[0]) else NO_DATES

# « Lac › monde.json », sans le dossier choisi lui-même.
static func _told(unit: Dictionary, place: String) -> String:
	var inside := place.trim_prefix(unit.label).trim_prefix("/")
	return "« %s »" % (inside if not inside.is_empty() else unit.name).replace("/", " › ")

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
	# Le sien, s'il en a un : « lisible_des » peut permettre un numéro plus grand.
	note.merge({"rangement": Instances.LAYOUT})
	note[Instances.LAUNCHER_KEY] = Instances.DESK
	# Une date à elle, jamais celle de l'original, ni de sa voisine : c'est à elle qu'une instance se reconnaît (instances.gd : _doubled ; la Poubelle).
	note.creation = Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system()) + int(Time.get_time_zone_from_system().bias) * 60 + job.units.find(unit))
	note.merge({Instances.OLD_KEY: not Launcher.knows_its_place(version)})
	# À personne, ou à un joueur inconnu ici, tous la verraient : elle est à celui qui répare. Celle d'un autre lui reste, son code la protège peut-être.
	var view: Dictionary = Instances.Players.view()
	if not view.is_empty() and not view.ids.has(note.get(Instances.Players.KEY)):
		# Ouvert par le raccourci, sans aucun code : personne en particulier ne répare, elle est au premier joueur, comme tout ce qui n'est à personne.
		note[Instances.Players.KEY] = view.now if not Instances.Players.locked() else Instances.Players.first()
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
	# Aussi les copies de sécurité, et les fiches des mondes ; pour une version plus récente que ce bureau, le jeu le fait lui-même en s'ouvrant.
	if not Known.later(version) and not Instances.arrange_worlds(now, version):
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
		var seen := _seen_in(unit)
		return seen if Known.later(seen) else Launcher.current_version()
	var said := Versions._valid(unit.note.get("version"))
	if unit.kind == "instance" and not said.is_empty():
		return said
	var shape := Versions._shape(unit.from)
	return shape if not shape.is_empty() else AS_LISTS

static func _repair(job: Dictionary, unit: Dictionary, path: String) -> void:
	var found: Array = Repair._look_again(Repair._place(path)).filter(func(each: Dictionary) -> bool: return each.can and not each.id.get_slice("|", 1) in job.skips)
	for each: Dictionary in Repair.fix(found) if not found.is_empty() else []:
		if each.done:
			job.fixed.append({"where": unit.title, "words": each.words, "why": each.why})

# Ce qui ne va toujours pas, et les mondes qu'on ne voit plus.
static func _tell_left(job: Dictionary, unit: Dictionary, path: String) -> void:
	var lines := []
	for each: Dictionary in Repair._look_again(Repair._place(path)):
		var kind: String = each.id.get_slice("|", 1)
		# Sortie du brouillon, elle s'en irait avec lui.
		if kind == "inside":
			lines.append(NESTED % each.id.get_slice("|", 2))
		elif not kind in job.skips:
			lines.append("%s %s" % [each.words, each.why])
	var there := Versions.worlds_in(Instances.data_of(path, true))
	job.worlds += there.size()
	var ids := there.map(func(world: Dictionary) -> String: return world.id)
	# Un numéro perdu change, le nom reste. Mais un autre monde a souvent le même : il ne compte pas pour celui-ci.
	var known: Array = unit.worlds.map(func(world: Dictionary) -> String: return world.id)
	var names := there.filter(func(world: Dictionary) -> bool: return not world.id in known).map(func(world: Dictionary) -> String: return world.name)
	for world: Dictionary in unit.worlds.filter(func(world: Dictionary) -> bool: return not world.id in ids):
		if world.name in names:
			names.erase(world.name)
		else:
			lines.append("Le monde « %s » n'a pas été retrouvé." % world.name)
	# Un raccourci reconnaît une instance à sa date, et celle-ci en a une neuve (_prepare).
	if not unit.apart and not Folders.names_in(Shortcuts.folder(path), true).is_empty():
		lines.append(LINKS_STAY)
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

# --- À part, à côté de l'original (0.1.3.8, #482) ---

# Où ira la copie réparée. chosen : le dossier ou le zip choisi ; parent : un autre endroit, "" pour juste à côté ; longest : examine. {"path", "why": ce qui ne va pas à
# cet endroit, "" sinon}. N'écrit rien.
static func apart(chosen: String, parent := "", longest := 0) -> Dictionary:
	var from := plain(chosen)
	var home := plain(parent) if not parent.is_empty() else from.get_base_dir()
	# « D: » tout seul n'est pas une adresse pour le moteur.
	if home.ends_with(":"):
		home += "/"
	var wanted := home.path_join(Files.allowed(_called(from) + REPAIRED))
	var result := {"path": wanted, "why": ""}
	var number := 1
	while DirAccess.dir_exists_absolute(result.path) or FileAccess.file_exists(result.path):
		number += 1
		result.path = "%s (%d)" % [wanted, number]
	if not home.is_absolute_path() or home.contains("://") or not DirAccess.dir_exists_absolute(home):
		result.why = GONE
	elif _within(home, Instances.common.get_base_dir()):
		result.why = OURS
	elif not _is_zip(from) and _within(home, from):
		result.why = IN_IT
	elif maxi(Folders.wide(result.path), Folders.wide(home) + Backup.DRAFT.length() + CARRIED.length() + 14) + 1 + longest > Folders.DEEPEST:
		result.why = TOO_FAR
	return result

# Ce dossier, ou dedans, même par un raccourci de Windows, d'un côté ou de l'autre (AppData sur un autre disque).
static func _within(path: String, folder: String) -> bool:
	return (_real(path) + "/").to_lower().begins_with((_real(folder) + "/").to_lower())

# Sans raccourci de Windows dans l'adresse.
static func _real(path: String) -> String:
	for time in range(8):
		var above := path
		while above != above.get_base_dir() and not Instances._is_link(above):
			above = above.get_base_dir()
		if above == above.get_base_dir():
			break
		var dir := DirAccess.open(above.get_base_dir())
		var to := "" if dir == null else dir.read_link(above.get_file()).replace("\\", "/").trim_prefix("//?/")
		if not to.is_absolute_path():
			break
		path = to.simplify_path() + path.trim_prefix(above)
	return path

static func _bring_apart(job: Dictionary, parent: String) -> String:
	var there := apart(job.chosen, parent)
	if not there.why.is_empty() and not stopping:
		return there.why
	var found := _begin(job)
	if not found.why.is_empty():
		return found.why
	there = apart(job.chosen, parent, found.longest)
	if not there.why.is_empty():
		return there.why
	var home: String = there.path.get_base_dir()
	# Un ancien rangement n'est pas une panne : il reste comme il est.
	job.skips.append("update")
	if found.desk and found.backup.is_empty():
		job.left.append(DESK_LEFT)
	if not found.others.is_empty():
		job.left.append(UNKNOWN % Versions._told(found.others))
	if not found.backup.is_empty():
		job.left.erase(ASIDE % Backup.FOUND_PART)
	var wrong := ""
	var size := 0
	job.units = found.units + found.rest
	for at: int in job.units.size():
		var unit: Dictionary = job.units[at]
		wrong = _unfit(unit, "") if wrong.is_empty() and unit.kind != "rest" else wrong
		unit.apart = true
		unit.title = unit.name
		# Court : rien n'y est trop long pour Windows.
		unit.inner = str(at + 1)
		size += unit.size
	if not wrong.is_empty():
		return wrong
	clean_drafts()
	_clean_away(home)
	DirAccess.make_dir_recursive_absolute(Instances.root)
	var near := _near(Instances.root, home)
	job.share = 0.7 if near else 0.45
	for place: Array in [[Instances.root, size + Backup.MARGIN, NO_ROOM]] + ([] if near else [[home, size + SPARE, NO_ROOM_THERE]]):
		var space := Backup._space(place[0])
		if space >= 0 and space < place[1]:
			return place[2] % Backup._size_text(place[1] - space)
	if not Files.can_write(home):
		return CLOSED_THERE
	wrong = _start_draft(job)
	if wrong.is_empty():
		wrong = _copy(job)
	for at: int in job.units.size() if wrong.is_empty() else 0:
		if wrong.is_empty():
			wrong = STOPPED if stopping else _prepare_apart(job, job.units[at], job.share + (0.95 - job.share) * at / job.units.size() * (1.0 if near else 0.4))
	if wrong.is_empty() and not found.backup.is_empty():
		wrong = _write_note(job, found)
	if wrong.is_empty():
		wrong = STOPPED if stopping else _give(job, there.path, size)
	return STOPPED if wrong == Backup.STOPPED else wrong

# La réparation, encore dans le brouillon, sans rien changer à sa version du jeu ni à sa façon de ranger.
static func _prepare_apart(job: Dictionary, unit: Dictionary, part: float) -> String:
	var path: String = job.draft.path_join(unit.inner)
	unit.ready = path
	if unit.kind == "rest":
		return ""
	var file := path.path_join(Instances.NOTE)
	if unit.kind != "instance" or not FileAccess.file_exists(file) or Folders.read(file).is_empty():
		# Perdue ou coupée : refaite. Un dossier OrbMeka et un monde n'en ont pas : seulement le temps de réparer.
		var note: Dictionary = unit.note.duplicate(true)
		note.merge({"rangement": Instances.LAYOUT, Instances.LAUNCHER_KEY: Instances.DESK, "creation": Time.get_datetime_string_from_system()})
		note.version = _start(unit)
		if not Instances._write(file, note):
			return Backup._not_written(job.draft, unit.inner, Backup.BLOCK)
		if unit.kind == "instance":
			job.fixed.append({"where": unit.title, "words": "Sa fiche ne se lisait plus.", "why": "Elle est refaite."})
	if unit.kind == "world" and not Folders.set_property(path, "", {}):
		return Backup._not_written(job.draft, unit.inner, Backup.BLOCK)
	if Instances.address(path).is_empty():
		return _or(Instances.last_error)
	Folders.forget_copies(Instances.data_of(path, true))
	_say(job, part, "Répare « %s »…" % unit.name)
	_repair(job, unit, path)
	if Backup._step("repaired", path):
		return Backup.KILLED
	if stopping:
		return STOPPED
	_tell_left(job, unit, path)
	return _strip(unit, path)

# Ce qui n'était là que pour réparer s'en va ; d'un monde seul, il ne reste que lui.
static func _strip(unit: Dictionary, path: String) -> String:
	if unit.kind == "world":
		var home := Folders.worlds_root(path)
		var names := Folders.names_in(home)
		var name := _inside(unit).get_file()
		if not name in names:
			name = names[0] if names.size() == 1 else ""
		unit.ready = home.path_join(name)
		return "" if not name.is_empty() else NOT_NAMED
	if unit.kind == "data":
		for name: String in [Instances.NOTE, Instances.NOTE + ".tmp"]:
			Backup._erase(path.path_join(name))
			if FileAccess.file_exists(path.path_join(name)):
				return NOT_NAMED
	var launcher := path.path_join("launcher")
	if not DirAccess.dir_exists_absolute(unit.from.path_join("launcher")) and Folders.names_in(launcher).is_empty() and Folders.names_in(launcher, true).is_empty():
		Backup._erase(launcher)
	return ""

# La note d'une sauvegarde complète : ce qu'elle avait mis à part est revenu à sa place. Son texte aussi, s'il est encore vrai.
static func _write_note(job: Dictionary, found: Dictionary) -> String:
	var note := _quietly(func() -> Dictionary: return Folders.read(found.backup.path_join(Backup.NOTE)))
	if note.is_empty():
		return ""
	var places: Variant = note.get("adresses_longues")
	var around: String = found.units[0].place.trim_suffix(found.units[0].label).trim_suffix("/")
	job.files = {around.path_join(Backup.NOTE): job.draft.path_join(Backup.NOTE)}
	if (not places is Dictionary or places.is_empty()) and FileAccess.file_exists(found.backup.path_join(Backup.README)):
		job.files[around.path_join(Backup.README)] = job.draft.path_join(Backup.README)
		if DirAccess.copy_absolute(found.backup.path_join(Backup.README), job.draft.path_join(Backup.README)) != OK:
			return Backup._not_written(job.draft, Backup.README, Backup.BLOCK)
	note.adresses_longues = {}
	return "" if Folders.write(job.draft.path_join(Backup.NOTE), note) else Backup._not_written(job.draft, Backup.NOTE, Backup.BLOCK)

# Le même disque : renommer suffit. Essais : ce que dit other_disk.
static var other_disk := Callable()

static func _near(a: String, b: String) -> bool:
	if other_disk.is_valid():
		return not other_disk.call()
	return a.length() > 1 and a[1] == ":" and a.left(2).to_lower() == b.left(2).to_lower()

# Réparée, elle prend sa place et son nom d'un coup.
static func _give(job: Dictionary, wanted: String, size: int) -> String:
	if _near(job.draft, wanted):
		_say(job, 1.0, "")
		var ready := _together(job)
		var to := _name(ready, wanted) if not ready.is_empty() else ""
		if not to.is_empty():
			job.made = [to]
			return Backup.KILLED if Backup._step("named", to) else ""
		if ready.is_empty() or not DirAccess.dir_exists_absolute(wanted.get_base_dir()):
			return NOT_NAMED if ready.is_empty() else GONE
		# Un dossier d'un autre disque, monté dans celui-ci : copié.
	return _carry(job, wanted, size)

# Toutes les parts dans un seul dossier, avec leurs noms d'origine ; une seule qui est tout : elle-même. "" : impossible.
static func _together(job: Dictionary) -> String:
	if job.units.size() == 1 and job.units[0].place.is_empty():
		return job.units[0].ready
	var top: String = job.draft.path_join(TOGETHER)
	var parts: Array = job.units.map(func(unit: Dictionary) -> Array: return [unit.ready, unit.place])
	for place: String in job.get("files", {}):
		parts.append([job.files[place], place])
	for part: Array in parts:
		var to := top.path_join(part[1])
		if not Files.make_dirs(to.get_base_dir()) or _name(part[0], to) != to:
			return ""
	for unit: Dictionary in job.units:
		unit.ready = top.path_join(unit.place)
	for place: String in job.get("files", {}):
		job.files[place] = top.path_join(place)
	return top

# Sur un autre disque : copiée dans un brouillon là-bas, chaque fichier relu, puis nommée d'un coup.
static func _carry(job: Dictionary, wanted: String, size: int) -> String:
	var home := wanted.get_base_dir()
	# Un dossier parti ne se refait pas tout seul.
	if not DirAccess.dir_exists_absolute(home):
		return GONE
	var away := {"draft": "", "hold": null}
	var wrong := "" if Backup._new_draft(away, home) else NOT_CARRIED
	if wrong.is_empty():
		wrong = Backup.KILLED if Backup._step("away", away.draft) else _carry_in(job, away.draft, wanted, size)
	if wrong == Backup.KILLED:
		away.hold.close()
		return wrong
	_erase_away(away.draft, away.hold)
	if wrong in ["", STOPPED, Backup.STOPPED]:
		return wrong
	if not DirAccess.dir_exists_absolute(home):
		return GONE
	var space := Backup._space(home)
	return NO_ROOM_THERE % Backup._size_text(size + SPARE - space) if space >= 0 and space < SPARE else NOT_CARRIED

static func _carry_in(job: Dictionary, draft: String, wanted: String, size: int) -> String:
	var origins := {}
	var look := func() -> Dictionary:
		var seen := Backup._nothing(true)
		for unit: Dictionary in job.units:
			var place := CARRIED.path_join(unit.place) if not unit.place.is_empty() else CARRIED
			for above: String in _above(place, "") + [place]:
				seen.folders[above] = above
			Backup._look_in(unit.ready, place, Backup.INSIDE, seen)
			origins[place] = unit.ready
		for name: String in job.get("files", {}):
			var place := CARRIED.path_join(name)
			seen.files[place] = [job.files[name], FileAccess.get_size(job.files[name]), FileAccess.get_modified_time(job.files[name]), place]
		return seen
	var tell := func(done: int, total: int) -> void: _say(job, 0.65 + 0.35 * done / maxi(total, 1), "Copie à l'endroit choisi…")
	var kept := {}
	var wrong := Backup._copy_same({"draft": draft, "progress": tell, "done": 0, "total": size, "told": 0, "sum": ""}, look.call(), look, kept)
	if wrong.is_empty():
		wrong = Backup._check(draft, kept, [CARRIED])
	if not wrong.is_empty():
		return wrong
	var dates := PackedStringArray()
	for place: String in kept.files:
		dates.append("%d\t%s" % [kept.files[place][1], draft.path_join(place)])
	var folders: Array = kept.folders.keys()
	folders.reverse()
	for place: String in folders:
		for top: String in origins:
			if place == top or place.begins_with(top + "/"):
				dates.append("%d\t%s" % [FileAccess.get_modified_time(origins[top] + place.trim_prefix(top)), draft.path_join(place)])
	ZipFiles.put_dates(draft, dates)
	if Backup._step("carried", draft):
		return Backup.KILLED
	if stopping:
		return STOPPED
	_say(job, 1.0, "")
	var to := _name(draft.path_join(CARRIED), wanted)
	if to.is_empty():
		return NOT_CARRIED
	job.made = [to]
	return Backup.KILLED if Backup._step("named", to) else ""

static var _away := RegEx.create_from_string("^\\.en-cours-\\d+(-\\d+)?$")

# Un brouillon fait là-bas par _carry, et rien d'autre : son nom, et seulement ce qu'il y met. Toute autre adresse est refusée (vide : la racine du projet).
static func _may_erase_away(path: String) -> bool:
	if not path.is_absolute_path() or path.contains("://") or path != path.simplify_path() or _away.search(path.get_file()) == null or Instances._is_link(path):
		return false
	return Folders.names_in(path).all(func(name: String) -> bool: return name == CARRIED and not Instances._is_link(path.path_join(name))) and \
		Folders.names_in(path, true).all(func(name: String) -> bool: return Files.is_sign(name, Backup.HOLD) or name.begins_with(".dates-"))

static func _erase_away(path: String, hold: FileAccess) -> void:
	if _may_erase_away(path):
		Backup._erase_in(path.path_join(CARRIED))
		Files.release(hold)
		for name: String in Folders.names_in(path, true):
			DirAccess.remove_absolute(path.path_join(name))
		# Seulement s'il est vide.
		DirAccess.remove_absolute(path)
	Files.release(hold)

# Ceux d'un programme arrêté en route, au même endroit : plus de 10 minutes, et plus personne dedans.
static func _clean_away(home: String) -> void:
	for name: String in Folders.names_in(home):
		var path := home.path_join(name)
		var inside := Folders.names_in(path) + Folders.names_in(path, true)
		# Vide, rien ne dit qu'il est à nous.
		if _may_erase_away(path) and not inside.is_empty():
			var last := FileAccess.get_modified_time(path)
			for file: String in inside:
				last = maxi(last, FileAccess.get_modified_time(path.path_join(file)))
			if Time.get_unix_time_from_system() - last > Backup.DRAFT_AGE and not Files.held(path, Backup.HOLD):
				_erase_away(path, null)

# --- Ménage ---

# Les brouillons d'un programme arrêté en route : plus de 10 minutes, et plus personne dedans. À chaque bring, et au départ du jeu.
static func clean_drafts() -> void:
	if Instances.on() and Instances.root.is_absolute_path():
		# Le zip ouvert attend peut-être depuis longtemps la réponse du joueur : y écrire un instant le rajeunit.
		if not _opened.is_empty():
			Files.can_write(_opened.draft)
		Backup.clean_drafts(Instances.root)
