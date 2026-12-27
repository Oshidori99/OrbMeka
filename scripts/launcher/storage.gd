extends RefCounted
# La place prise par OrbMeka (0.1.3.10, #458, demande de l'utilisateur) : tout OrbMeka, ce qui en prend, et le cache à vider. La page : storage_page.gd.
# - measure : dans un fil ; seulement lu. « stopping » l'arrête au fichier suivant.
# - Jamais à travers un lien de Windows (launcher/liens, shader_cache d'une instance) : ce qu'il y a derrière est compté à sa vraie place, ou n'est pas à OrbMeka.
# - Une version du jeu montrée à plusieurs endroits (liens physiques) est un seul fichier sur le disque : comptée une seule fois dans les totaux.
# - empty_cache n'efface que ce que le jeu refait tout seul (CACHE). Tout le reste se supprime dans la page qui sait le faire, avec ses protections.
# Rien du jeu ici : le bureau s'en sert.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Files = preload("res://scripts/launcher/safe_files.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Backup = preload("res://scripts/launcher/backup.gd")
const ZipBackup = preload("res://scripts/launcher/zip_backup.gd")
const LauncherPage = preload("res://scripts/launcher/launcher_page.gd")
const WORLD_COPIES := "res://scripts/world/world_copies.gd"
const TRASH := "res://scripts/launcher/trash_bin.gd"
const VERSIONS := "versions"
const INSTANCES := "instances"
const WORLDS := "worlds"
const COPIES := "copies"
const SAVES := "saves"
const BIN := "trash"
const CACHED := "cache"
const PARTS := [VERSIONS, INSTANCES, WORLDS, COPIES, SAVES, BIN, CACHED]
# Le reste : réglages, journaux, OrbMeka Bureau lui-même.
const OTHER := "other"
# Dans un dossier de données : les plans des graines, et les effets préparés par la carte graphique. Pas « logs » : le rapport de plantage les lit.
const CACHE := ["cache", "shader_cache", "vulkan"]
# Les mondes, sous leurs noms de toutes les versions du jeu (world_shelves.gd).
const WORLD_FOLDERS := [Folders.WORLDS, "mondes-securises", "mondes-versions"]
const GIGA := 1073741824
# Un avertissement, jamais une limite (choix de l'utilisateur).
const WARNING := 3
const TELL_MS := 200

const PLAYING := "Le jeu est ouvert dans « %s » : ferme-le d'abord."
const IN_GAME := "Le cache se vide dans OrbMeka Bureau, le jeu fermé."
const LEFT := "Un autre programme se sert d'une partie du cache : le reste est vidé."

var stopping := false
# Cette note dit-elle qu'une version du jeu joue encore (launcher_page.gd : note_open) ? Les essais donnent leur réponse.
var note_open := func(note: String) -> bool: return load(WORLD_COPIES).still_open(note)
var _found := {}
# Les programmes déjà comptés : {taille: [adresses]}.
var _seen := {}
var _dir: DirAccess
var _say := Callable()
var _told := 0
# Comptés à part : à passer en regardant le reste.
var _apart := []

# « 1,00 sur 3 Go », puis seulement « 5,00 Go ».
static func total_text(bytes: int) -> String:
	var words := ("%.2f" % (bytes / float(GIGA))).replace(".", ",")
	return words + (" sur %d Go" % WARNING if bytes <= WARNING * GIGA else " Go")

# --- Compter ---

# Dans un fil. say.call(octets déjà comptés). {"total", "parts": {PARTS: octets}, "other", "places": [{"path": "" pour les anciennes versions du jeu, "name", et ce qu'il y a dans
# chacun : versions, worlds, copies, cache, other}], "saves": voir saves, "aside": ce que « Réparer » a mis de côté, "missing": l'endroit des zips, s'il n'est pas là,
# "autos": combien de zips automatiques comptent dans ceux gardés, "unsure": un dossier n'est pas compté (illisible, ou derrière un lien de Windows)}. Arrêté : {}.
func measure(say := Callable()) -> Dictionary:
	_found = {"total": 0, "parts": {}, "other": 0, "places": [], "saves": [], "aside": 0, "missing": "", "autos": 0, "unsure": false}
	for part: String in PARTS:
		_found.parts[part] = 0
	_seen = {}
	_say = say
	if not Instances.on() or not Instances.common.is_absolute_path():
		return _found
	var base := Instances.common.get_base_dir()
	_dir = DirAccess.open(base)
	_apart = []
	_count_place("")
	for path: String in _all():
		if _can_count(path):
			_apart.append(path)
			_count_place(path)
	for place: Dictionary in _found.places:
		_found.parts[WORLDS] += place.worlds
		_found.parts[COPIES] += place.copies
		_found.parts[CACHED] += place.cache
		_found.other += place.other
		if not place.path.is_empty():
			_found.parts[INSTANCES] += place.worlds + place.copies + place.other
	var bureau := Instances.bureau()
	_found.parts[BIN] = _apart_size(load(TRASH).folder())
	_found.aside = _apart_size(base.path_join(Instances.ASIDE))
	_count_saves()
	# Le programme : ses versions peuvent être le même fichier, elles aussi.
	_found.other += _apart_size(base.path_join(Desk.PLACE), true)
	var rest := {OTHER: 0}
	for folder: String in [bureau, base.path_join(Instances.OLD_PLACE)]:
		if _can_count(folder):
			_walk(folder, rest, OTHER)
	_found.other += rest.other
	return {} if stopping else _found

# Les instances, où qu'elles soient, même derrière un lien (_straight).
static func _all() -> Array:
	var found := Instances._all()
	if not Instances.other_root().is_empty():
		found += Instances._all(Instances.other_root())
	return found

# Vrai : ni ce dossier, ni un de ceux au-dessus, jusqu'à celui de toutes les données, n'est un lien de Windows.
static func _straight(path: String) -> bool:
	var base := Instances.common.get_base_dir()
	while path.begins_with(base + "/"):
		if Instances._is_link(path):
			return false
		path = path.get_base_dir()
	return path == base

func _can_count(folder: String) -> bool:
	if not DirAccess.dir_exists_absolute(folder):
		return false
	var straight := _straight(folder)
	_found.unsure = _found.unsure or not straight
	return straight

# Un dossier à compter à part.
func _apart_size(folder: String, once := false) -> int:
	_apart.append(folder)
	var size := {OTHER: 0}
	if _can_count(folder):
		_walk(folder, size, OTHER, once)
	return size.other

# Celui des anciennes versions du jeu (""), ou une instance.
func _count_place(path: String) -> void:
	var place := {"path": path, "name": Instances.name_of(path), VERSIONS: 0, WORLDS: 0, COPIES: 0, CACHED: 0, OTHER: 0}
	_found.places.append(place)
	var data := Instances.common if path.is_empty() else path
	if not _can_count(data):
		return
	_walk_files(data, Folders.names_in(data, true), place, OTHER)
	for name: String in Folders.names_in(data):
		var folder := data.path_join(name)
		if Instances._is_link(folder):
			continue
		if name in WORLD_FOLDERS:
			_walk(folder, place, WORLDS)
		elif name in [Folders.COPIES, Folders.OLD_COPIES]:
			_walk(folder, place, COPIES)
		elif name in CACHE:
			_walk(folder, place, CACHED)
		elif name == Instances.OLD_VERSIONS and not path.is_empty():
			_walk(folder, place, VERSIONS, true)
		elif name == "launcher":
			_count_launcher(folder, place)
		else:
			_walk(folder, place, OTHER)

# Les versions du jeu : directement dedans (le dossier OrbMeka), ou dans un dossier à elles (une instance).
func _count_launcher(launcher: String, place: Dictionary) -> void:
	_walk_files(launcher, Folders.names_in(launcher, true), place, OTHER)
	for name: String in Folders.names_in(launcher):
		var game: bool = Launcher.valid_version(name.trim_suffix(Launcher.DRAFT_SUFFIX)) or (not place.path.is_empty() and "launcher/" + name in Instances.ALL_VERSIONS)
		if not Instances._is_link(launcher.path_join(name)):
			_walk(launcher.path_join(name), place, VERSIONS if game else OTHER, game)

# Tout ce qu'il y a dans un dossier s'ajoute à to[key]. once : des programmes, qui peuvent être le même fichier ailleurs.
func _walk(folder: String, to: Dictionary, key: String, once := false) -> void:
	if stopping:
		return
	# Au-delà, le moteur croirait ce dossier vide.
	var dir := DirAccess.open(folder) if Folders.wide(folder) <= Folders.DEEPEST else null
	if dir == null:
		_found.unsure = true
		return
	dir.include_hidden = true
	var files := dir.get_files()
	_walk_files(folder, files, to, key, once, dir)
	for name in dir.get_directories():
		var inside := folder.path_join(name)
		if not dir.is_link(name) and not inside in _apart:
			# Les copies de sécurité d'un monde sont dans son dossier, avant la 0.1.3.4.
			_walk(inside, to, COPIES if key == WORLDS and name == Folders.COPIES_INSIDE and Folders.BASE in files else key, once)

func _walk_files(folder: String, files: Array, to: Dictionary, key: String, once := false, dir := DirAccess.open(folder)) -> void:
	for name: String in files:
		if stopping or dir == null:
			return
		if dir.is_link(name):
			continue
		var file := folder.path_join(name)
		var size := FileAccess.get_size(file)
		if size < 0:
			_found.unsure = true
			continue
		var first := not once or _first_time(file, size)
		# Chaque endroit montre toutes ses versions du jeu ; les totaux, eux, une seule fois chacune.
		if first or key == VERSIONS:
			to[key] += size
		if not first:
			continue
		_found.total += size
		if key == VERSIONS:
			_found.parts[VERSIONS] += size
	if _say.is_valid() and Time.get_ticks_msec() - _told >= TELL_MS:
		_told = Time.get_ticks_msec()
		_say.call(_found.total)

# Faux : ce fichier est déjà compté, sous une autre adresse.
func _first_time(file: String, size: int) -> bool:
	var same: Array = _seen.get_or_add(size, [])
	if size > 0 and same.any(func(other: String) -> bool: return _dir.is_equivalent(file, other)):
		return false
	same.append(file)
	return true

# --- Les sauvegardes ---

# Celles de « Tout sauvegarder » (zips, et dossiers d'avant la 0.1.3.10), puis les zips automatiques, les plus récentes d'abord :
# [{"path", "date", "version", "size", "auto": faite d'office, "folder": un ancien dossier}].
static func saves() -> Array:
	var result := []
	for each: Dictionary in ZipBackup.asked_for() + ZipBackup.made():
		result.append({"path": each.path, "date": each.date, "version": each.version, "size": each.size, "auto": ZipBackup._pattern.search(each.path.get_file()) != null, "folder": each.path.get_extension() != "zip"})
	return result

func _count_saves() -> void:
	_found.saves = saves()
	_found.autos = ZipBackup._counted().size()
	_found.missing = ZipBackup.place() if ZipBackup.missing() else ""
	var size := 0
	for each: Dictionary in _found.saves:
		if not each.folder:
			size += each.size
			_found.total += each.size
	_found.parts[SAVES] = size + _apart_size(Backup.folder()) + _found.aside

# Dans un fil. "" : supprimée pour toujours ; sinon, pourquoi non. Seulement une de celles de « saves ».
static func remove_save(path: String) -> String:
	if path.get_extension() == "zip":
		return "" if ZipBackup.remove(path) else ZipBackup.last_error
	return "" if Backup.remove(path) else Backup.last_error

# --- Le cache ---

# Où il est vraiment : celui des instances est souvent un lien vers celui du dossier OrbMeka.
static func cache_folders() -> Array:
	var result := []
	if not Instances.on() or not Instances.common.is_absolute_path():
		return result
	for data: String in [Instances.common] + _all():
		for name: String in CACHE:
			var folder := data.path_join(name)
			if DirAccess.dir_exists_absolute(folder) and _straight(folder):
				result.append(folder)
	return result

# Dans un fil. "" : vidé ; sinon, pourquoi pas, ou pas en entier. Jamais pendant une partie : le jeu y écrit. Les dossiers eux-mêmes restent : ceux des instances y mènent.
func empty_cache() -> String:
	if not Desk.on():
		return IN_GAME
	for data: String in [""] + _all():
		var launcher := (Instances.common if data.is_empty() else data).path_join("launcher")
		# Une version du jeu d'avant la 0.1.3.4 ne pose pas de signe : seule la note de son launcher le dit (launcher_page.gd : _why_wait_all).
		if Files.held(launcher, Folders.OPEN_FILE) or LauncherPage.notes_in(launcher).any(note_open):
			return PLAYING % Instances.name_of(data)
	var whole := true
	var folders := cache_folders()
	for folder: String in folders:
		whole = _empty(folder, folders) and whole
	return "" if whole or stopping else LEFT

# Ce qu'il y a dans ce dossier ; d'un lien, le lien seul. folders : ceux du cache ; toute autre adresse est refusée (un monde peut s'appeler « cache » ; vide : la racine du projet).
func _empty(folder: String, folders: Array) -> bool:
	if stopping or not Instances.common.is_absolute_path() or not folder.begins_with(Instances.common.get_base_dir() + "/") or folder != folder.simplify_path() \
			or not folders.any(func(top: String) -> bool: return folder == top or folder.begins_with(top + "/")):
		return false
	var whole := true
	for name: String in Folders.names_in(folder, true):
		whole = DirAccess.remove_absolute(folder.path_join(name)) == OK and whole
	for name: String in Folders.names_in(folder):
		var inside := folder.path_join(name)
		if not Instances._is_link(inside):
			whole = _empty(inside, folders) and whole
		whole = DirAccess.remove_absolute(inside) == OK and whole
	return whole
