extends RefCounted
# La place prise par OrbMeka (0.1.3.10, #458, demande de l'utilisateur) : tout OrbMeka, ce qui en prend, et le cache à vider. La page : storage_page.gd.
# - measure : dans un fil ; seulement lu. « stopping » l'arrête au fichier suivant.
# - Jamais à travers un lien de Windows (launcher/liens, shader_cache d'une instance) : ce qu'il y a derrière est compté à sa vraie place, ou n'est pas à OrbMeka.
# - Une version du jeu montrée à plusieurs endroits (liens physiques) est un seul fichier sur le disque : comptée une seule fois dans les totaux.
# - empty_cache n'efface que ce que le jeu refait tout seul (CACHE).
# - 0.1.3.11 (#492) : measure donne aussi chaque chose, endroit par endroit ; remove_… les suppriment, toujours par la suppression qui existe déjà (world_tree.gd, world_copies.gd,
#   instances.gd, trash_bin.gd, launcher.gd), avec ses protections. why_not… : la raison à montrer sur place, "" si rien ne l'empêche ; relue juste avant d'agir.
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
const TREE := "res://scripts/world/world_tree.gd"
# Les mondes du dossier OrbMeka : le seul à savoir les supprimer.
const OLD_WORLDS := "res://scripts/launcher/old_worlds.gd"
# Les raccourcis de mondes d'une instance (#451) : une porte, jamais le monde.
const SHORTCUTS := "res://scripts/launcher/world_shortcuts.gd"
const VERSIONS := "versions"
const INSTANCES := "instances"
const WORLDS := "worlds"
const COPIES := "copies"
const LINKS := "links"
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
const PLAYING_OTHER := "Le jeu est ouvert chez un autre joueur : ferme-le d'abord."
const IN_GAME := "Le cache se vide dans OrbMeka Bureau, le jeu fermé."
const LEFT := "Un autre programme se sert d'une partie du cache : le reste est vidé."

const ONLY_DESK := "Ça se supprime dans OrbMeka Bureau."
const COUNTED := "Comptés seulement : OrbMeka n'y touche pas."
const WITH_WORLD := "Elles s'en vont avec leur monde."
const GONE := "Ce n'est plus là."
# Dits de l'instance (remarque de l'utilisateur, 28.12) : son nom, sa version du jeu.
const OLD_LISTS := "« %s » est dans la version du jeu %s : avant la 0.1.3.4, ses mondes se suppriment dans le jeu."
const OLD_ORDER := "« %s » range encore ses mondes comme avant la version du jeu 0.1.3.4 : ils se suppriment dans le jeu."
const NEWER := "« %s » est dans la version du jeu %s, plus récente qu'OrbMeka Bureau : ses mondes se suppriment dans le jeu."
const UNSETTLED := "Ses mondes ne sont pas encore rangés : ouvre une fois cette instance."
const TO_READ := "Le launcher de « %s » doit d'abord relire ses mondes : ouvre-le une fois."
const WAITED := "Un choix t'attend pour ce monde dans le launcher : réponds-y d'abord."
const DAMAGED := "Ce monde ne se lit pas bien : essaie « Réparer »."
const GUARDED := "Dans un dossier protégé."
const NESTED := "Un autre monde est dans son dossier : sors-le d'abord."
const STILL_OPEN := "La version du jeu %s est encore ouverte (%s) : ferme-la d'abord."
const HALF_GONE := "Une partie de la version du jeu %s n'a pas pu s'effacer (%s) : un autre programme s'en sert."
const NEWER_LINK := "Écrit par une version plus récente : à supprimer avec elle."
const OF_ANOTHER := "C'est à un autre joueur."
const LINKED := "Rangé ailleurs par un lien de Windows : OrbMeka n'y touche pas."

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
# {dossier: ce qu'il pèse en tout}, pour chaque dossier regardé.
var _sizes := {}
# Chaque fichier des versions du jeu : [adresse, la première adresse du même fichier, octets].
var _programs := []

# « 1,00 sur 3 Go », puis seulement « 5,00 Go ».
static func total_text(bytes: int) -> String:
	var words := ("%.2f" % (bytes / float(GIGA))).replace(".", ",")
	return words + (" sur %d Go" % WARNING if bytes <= WARNING * GIGA else " Go")

# --- Compter ---

# Dans un fil. say.call(octets déjà comptés). {"total", "parts": {PARTS: octets}, "other", "places": [{"path": "" pour les anciennes versions du jeu, "name", et ce qu'il y a dans
# chacun : versions, worlds, copies, cache, other}], "saves": voir saves, "aside": ce que « Réparer » a mis de côté, "missing": l'endroit des zips, s'il n'est pas là,
# "autos": combien de zips automatiques comptent dans ceux gardés, "unsure": un dossier n'est pas compté (illisible, ou derrière un lien de Windows),
# "bin": la Poubelle (trash_bin.gd : items, avec leur taille)}. Chaque endroit a aussi ses « items » et ses « why » (_list_things). Arrêté : {}.
func measure(say := Callable()) -> Dictionary:
	_found = {"total": 0, "parts": {}, "other": 0, "places": [], "saves": [], "aside": 0, "missing": "", "autos": 0, "unsure": false, "bin": []}
	for part: String in PARTS:
		_found.parts[part] = 0
	_seen = {}
	_sizes = {}
	_programs = []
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
	# Ce que le jeu y a mis est à côté (0.1.4).
	_found.parts[BIN] = _apart_size(load(TRASH).folder()) + _apart_size(load(TRASH).game_folder())
	_found.aside = _apart_size(base.path_join(Instances.ASIDE))
	_count_saves()
	# Le programme : ses versions peuvent être le même fichier, elles aussi.
	_found.other += _apart_size(base.path_join(Desk.PLACE), true)
	var rest := {OTHER: 0}
	for folder: String in [bureau, base.path_join(Instances.OLD_PLACE)]:
		if _can_count(folder):
			_walk(folder, rest, OTHER)
	_found.other += rest.other
	for place: Dictionary in _found.places:
		_list_things(place)
	_list_links()
	_list_versions()
	_list_bin()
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
	var place := {"path": path, "name": Instances.name_of(path), VERSIONS: 0, WORLDS: 0, COPIES: 0, CACHED: 0, OTHER: 0, "items": {VERSIONS: [], WORLDS: [], COPIES: [], LINKS: []}, "why": {}, "counted": false, "hidden": not Instances.shown(path), "homes": []}
	_found.places.append(place)
	var data := Instances.common if path.is_empty() else path
	if not _can_count(data):
		return
	place.counted = true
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
			# Seulement ce que empty_cache viderait.
			_walk(folder, place, OTHER if not path.is_empty() and Instances.too_new(path) else CACHED)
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

# Tout ce qu'il y a dans un dossier s'ajoute à to[key]. once : des programmes, qui peuvent être le même fichier ailleurs. Rend ce que pèse ce dossier.
func _walk(folder: String, to: Dictionary, key: String, once := false) -> int:
	if stopping:
		return 0
	# Au-delà, le moteur croirait ce dossier vide.
	var dir := DirAccess.open(folder) if Folders.wide(folder) <= Folders.DEEPEST else null
	if dir == null:
		_found.unsure = true
		return 0
	dir.include_hidden = true
	var files := dir.get_files()
	var whole := _walk_files(folder, files, to, key, once, dir)
	for name in dir.get_directories():
		var inside := folder.path_join(name)
		if not dir.is_link(name) and not inside in _apart:
			# Les copies de sécurité d'un monde sont dans son dossier, avant la 0.1.3.4.
			whole += _walk(inside, to, COPIES if key == WORLDS and name == Folders.COPIES_INSIDE and Folders.BASE in files else key, once)
	_sizes[folder] = whole
	return whole

func _walk_files(folder: String, files: Array, to: Dictionary, key: String, once := false, dir := DirAccess.open(folder)) -> int:
	var whole := 0
	for name: String in files:
		if stopping or dir == null:
			return whole
		if dir.is_link(name):
			continue
		var file := folder.path_join(name)
		var size := FileAccess.get_size(file)
		if size < 0:
			_found.unsure = true
			continue
		whole += size
		var same := _first_of(file, size) if once else file
		var first := same == file
		if key == VERSIONS:
			_programs.append([file, same, size])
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
	return whole

# L'adresse sous laquelle ce fichier est déjà compté ; la sienne : pas encore.
func _first_of(file: String, size: int) -> String:
	var same: Array = _seen.get_or_add(size, [])
	for other: String in same if size > 0 else []:
		if _dir.is_equivalent(file, other):
			return other
	same.append(file)
	return file

# --- Chaque chose, endroit par endroit (0.1.3.11, #492) ---

# Seulement lu, une fois tout compté. place.items : {VERSIONS: voir _list_versions, WORLDS: [{"id", "name", "inside": son adresse dans mondes/, "folder", "size", "why"}],
# COPIES: [{"world": le monde, "folder": le sien, ou celui de copies restées seules, "home": où elles sont, "id": de quel monde, "gone": monde supprimé,
# "copies": [{"name", "date", "version", "size", "why"}]}]} ;
# LINKS: voir _list_links ; place.hidden : à un autre joueur (#271), compté, jamais montré ni touché ; place.why : {partie: pourquoi rien ne s'y supprime} ; INSTANCES : pourquoi celle-ci ne s'en va pas.
func _list_things(place: Dictionary) -> void:
	if stopping or not place.counted:
		return
	var path: String = place.path
	var data := Instances.common if path.is_empty() else path
	var copies: GDScript = load(WORLD_COPIES)
	var why: Dictionary = place.why
	var known := []
	var real := Folders.on(data)
	why[VERSIONS] = _why_not_there(path)
	if path.is_empty():
		why[COPIES] = WITH_WORLD
		if not has_old_worlds():
			why[WORLDS] = COUNTED
			why[COPIES] = COUNTED
	else:
		why[INSTANCES] = why_not_instance(path)
		why[WORLDS] = why_not_worlds(path)
		why[COPIES] = _why_not_there(path)
	for part: String in why.keys():
		if why[part].is_empty():
			why.erase(part)
	for world: Dictionary in _worlds_in(path, data):
		if stopping:
			return
		known.append(world.id)
		var inside: int = _sizes.get(world.folder.path_join(Folders.COPIES_INSIDE), 0) if not real else 0
		world.size = _sizes.get(world.folder, 0) - inside
		place.items[WORLDS].append(world)
		_add_copies(place, copies, world.folder, world.name, false)
	if real:
		for home: Dictionary in copies.removed_from(data, known):
			_add_copies(place, copies, home.path, home.name, true)

func _add_copies(place: Dictionary, script: GDScript, folder: String, world: String, gone: bool) -> void:
	var list: Array = script.list(folder, false)
	if list.is_empty():
		return
	var home: String = script.home(folder)
	# Un monde copié dans l'explorateur : les deux ont les mêmes copies, montrées une fois.
	if place.items[COPIES].any(func(each: Dictionary) -> bool: return each.home == home):
		return
	place.items[COPIES].append({"world": world, "folder": folder, "home": home, "id": _whose_copies(home), "gone": gone, "copies": list.map(func(copy: Dictionary) -> Dictionary:
		return {"name": copy.name, "date": copy.date, "version": copy.version, "why": copy.why, "size": _sizes.get(home.path_join(copy.name), 0)})})

static func _whose_copies(home: String) -> String:
	return str(Folders.read(home.path_join(Folders.COPIES_NOTE)).get("id", ""))

# Les raccourcis de chaque instance : [{"name", "file", "where": l'instance du vrai monde, "at": son adresse, "id": ce monde, "state": voir world_shortcuts.gd (find), "why"}] ; et, à l'inverse, "homes" d'un
# monde (de WORLDS) ou de son instance : là où des raccourcis y mènent, à dire avant de le supprimer.
func _list_links() -> void:
	var shortcuts: GDScript = load(SHORTCUTS)
	var cache := {}
	var some := false
	for place: Dictionary in _found.places:
		if stopping:
			return
		for each: Dictionary in shortcuts.list(place.path) if place.counted and not place.path.is_empty() else []:
			some = true
			var found: Dictionary = shortcuts.find(each, cache)
			place.items[LINKS].append({"name": found.name, "file": each.file, "where": found.instance_name, "at": found.instance, "id": each.id, "state": found.state, "why": NEWER_LINK if each.state == shortcuts.NEWER else ""})
	for place: Dictionary in _found.places if some else []:
		if stopping:
			return
		var to: Array = shortcuts.to(place.path, "", cache) if not place.path.is_empty() else []
		place.homes = shortcuts.homes_of(to.filter(func(each: Dictionary) -> bool: return each.home != place.path))
		for world: Dictionary in place.items[WORLDS]:
			world.homes = shortcuts.homes_of(to.filter(func(each: Dictionary) -> bool: return each.id == world.id))

static func has_old_worlds() -> bool:
	return ResourceLoader.exists(OLD_WORLDS)

func _worlds_in(path: String, data: String) -> Array:
	var result := []
	if path.is_empty() and has_old_worlds():
		for world: Dictionary in load(OLD_WORLDS).list():
			result.append(world.merged({"inside": world.folder.get_file(), "why": ""}))
	elif not path.is_empty() and Folders.on(data):
		var seen := Folders.scan(data)
		var guards := Folders.guards(seen.folders)
		for each: Dictionary in seen.worlds:
			var why := ""
			if not each.state.is_empty():
				why = DAMAGED
			elif Folders.holds(guards, each.inside):
				why = GUARDED
			elif seen.worlds.any(func(other: Dictionary) -> bool: return other.path.begins_with(each.path + "/")):
				why = NESTED
			result.append({"id": str(each.base.get("id", "")), "name": str(each.base.get("nom", each.path.get_file())), "inside": each.path, "folder": Folders.worlds_root(data).path_join(each.path), "why": why})
	else:
		for at: Dictionary in load(WORLD_COPIES).entries(data.path_join("worlds.json")):
			if not at.folder.is_empty() and DirAccess.dir_exists_absolute(at.folder):
				result.append({"id": str(at.item.id), "name": str(at.item.get("name", at.folder.get_file())), "inside": at.folder.get_file(), "folder": at.folder, "why": ""})
	return result

# Les dossiers où un endroit peut avoir ses versions du jeu ; by_address : par l'adresse courte d'une instance, pour y agir.
static func _version_places(path: String, by_address := false) -> Array:
	if path.is_empty():
		return [Instances.common.path_join("launcher")]
	var data := Instances.data_of(path, by_address)
	return [] if data.is_empty() else Instances.ALL_VERSIONS.map(func(name: String) -> String: return data.path_join(name))

# [{"version", "size": ce qu'elle pèse, "frees": la place rendue en la supprimant ici, "all": en la supprimant de partout, "shared": un de ses fichiers est aussi ailleurs,
# "also": les autres endroits où elle est, "others": aussi chez un autre joueur, où elle reste, "mine": celle de cette instance}], la plus récente d'abord.
func _list_versions() -> void:
	# {dossier d'une version: [endroit, version]}.
	var folders := {}
	for place: Dictionary in _found.places:
		for top: String in _version_places(place.path) if place.counted else []:
			if DirAccess.dir_exists_absolute(top) and _straight(top):
				for name: String in Folders.names_in(top):
					if Launcher.valid_version(name):
						folders[top.path_join(name)] = [place, name]
	# {premier fichier: {dossier d'une version, ou "": les autres}}.
	var users := {}
	var files := {}
	for each: Array in _programs:
		var folder: String = each[0].get_base_dir()
		while not folders.has(folder) and folder.length() > 3 and folder != folder.get_base_dir():
			folder = folder.get_base_dir()
		if not folders.has(folder):
			folder = ""
		users.get_or_add(each[1], {})[folder] = true
		files.get_or_add(folder, {})[each[1]] = each[2]
	var with_it := {}
	for folder: String in folders:
		# « De partout » : jamais chez un autre joueur.
		if not folders[folder][0].hidden:
			with_it.get_or_add(folders[folder][1], []).append(folder)
	for folder: String in folders:
		if stopping:
			return
		var place: Dictionary = folders[folder][0]
		var version: String = folders[folder][1]
		if place.hidden:
			continue
		var all: Array = with_it[version]
		var item := {"version": version, "size": _sizes.get(folder, 0), "frees": 0, "all": 0, "shared": false, "mine": not place.path.is_empty() and version == Instances.version_of(place.path), "also": [],
			"others": folders.keys().any(func(other: String) -> bool: return folders[other][0].hidden and folders[other][1] == version)}
		for other: String in all:
			if folders[other][0] != place and not folders[other][0].path in item.also:
				item.also.append(folders[other][0].path)
		for file: String in files.get(folder, {}):
			if users[file].size() == 1:
				item.frees += files[folder][file]
			else:
				item.shared = true
		var counted := {}
		for other: String in all:
			for file: String in files.get(other, {}):
				if not counted.has(file) and users[file].keys().all(func(user: String) -> bool: return user in all):
					counted[file] = true
					item.all += files[other][file]
		place.items[VERSIONS].append(item)
	for place: Dictionary in _found.places:
		place.items[VERSIONS].sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Launcher.older(b.version, a.version))

func _list_bin() -> void:
	var bin: GDScript = load(TRASH)
	if stopping or not bin.on() or not _straight(bin.folder()):
		return
	_found.bin = bin.items()
	for item: Dictionary in _found.bin:
		item.size = _sizes.get(bin.place_of(item.id), maxi(item.size, 0))

# --- Supprimer (0.1.3.11, #492) : dans un fil ; "" : c'est fait, sinon pourquoi non ---

# Le jeu est ouvert dans cet endroit ; "" : non. Une version du jeu d'avant la 0.1.3.4 ne pose pas de signe : seule la note de son launcher le dit (launcher_page.gd : _why_wait_all).
func why_open(path: String) -> String:
	var launcher := (Instances.common if path.is_empty() else path).path_join("launcher")
	return PLAYING % Instances.name_of(path) if Files.held(launcher, Folders.OPEN_FILE) or LauncherPage.notes_in(launcher).any(note_open) else ""

# Ce qui empêche de toucher à cet endroit, tant que le joueur n'y change rien.
static func _why_not_there(path: String) -> String:
	if not Desk.on():
		return ONLY_DESK
	if Instances.bureau_too_new():
		return Instances.BUREAU_TOO_NEW
	if path.is_empty():
		return ""
	if Instances.gone(path) or Instances.too_new(path):
		return Instances.last_error
	if not Instances.shown(path):
		return OF_ANOTHER
	return "" if _straight(path) else LINKED

static func why_not_instance(path: String) -> String:
	return Instances.INSIDE if path == Instances.chosen else _why_not_there(path)

# Les mondes d'une instance. Le catalogue d'ici ne lit que des mondes déjà rangés pour lui : jamais ceux d'une version du jeu plus récente, ni à ranger d'abord.
static func why_not_worlds(path: String) -> String:
	var wrong := _why_not_there(path)
	if not wrong.is_empty():
		return wrong
	var version := Instances.version_of(path)
	if not Folders.knows(version):
		return OLD_LISTS % [Instances.name_of(path), version]
	if not Folders.on(path):
		return OLD_ORDER % Instances.name_of(path)
	if Launcher.older(Launcher.current_version(), version):
		return NEWER % [Instances.name_of(path), version]
	return "" if Instances.worlds_settled(path, version) else UNSETTLED

# Le retour d'une autre version du jeu n'est pas encore lu, ou un choix attend cette copie, ou ce monde (world_copies.gd : pending).
static func _why_wait(path: String, id: String, copies: Array) -> String:
	for note: String in LauncherPage.notes_in(path.path_join("launcher")):
		var data := Folders.read(note)
		if data.has("lignes"):
			return TO_READ % Instances.name_of(path)
		var choices: Variant = data.get("choix")
		if choices is Array and choices.any(func(each: Variant) -> bool: return each is Dictionary and ((not id.is_empty() and str(each.get("id", "")) == id) or str(each.get("copie", "")) in copies)):
			return WAITED
	return ""

# world : une ligne de « items ». À regarder avant de demander.
func why_not_world(path: String, world: Dictionary) -> String:
	if path.is_empty():
		if not has_old_worlds():
			return COUNTED
		var never := _why_not_there("")
		return never if not never.is_empty() else load(OLD_WORLDS).why_not(world)
	var wrong := why_not_worlds(path)
	if wrong.is_empty():
		wrong = why_open(path)
	if not wrong.is_empty():
		return wrong
	# Relu : il a pu s'abîmer, bouger, ou en recevoir un autre depuis le comptage.
	var now := _worlds_in(path, path).filter(func(each: Dictionary) -> bool: return each.inside == world.inside)
	if now.is_empty():
		return GONE
	return now[0].why if not now[0].why.is_empty() else _why_wait(path, world.id, [])

func remove_world(path: String, world: Dictionary) -> String:
	var wrong := why_not_world(path, world)
	if not wrong.is_empty():
		return wrong
	if path.is_empty():
		return load(OLD_WORLDS).remove(world)
	# Le signe de celui qui range ses mondes, le temps d'y toucher : ni un jeu, ni un autre launcher ne s'y met.
	return load(TRASH)._in_instance(path, func(data: String) -> String:
		var tree: RefCounted = load(TREE).new(data.path_join("worlds.json"))
		if not tree.load_error.is_empty():
			return tree.load_error
		# Celui que le joueur a vu, et à la même place.
		if world.id.is_empty() or tree.world_folder(world.id) != Folders.worlds_root(data).path_join(world.inside):
			return DAMAGED if DirAccess.dir_exists_absolute(world.folder) else GONE
		return "" if tree.trash_world(world.id) else tree.last_error)

# Le raccourci seul (file : son fichier) ; le vrai monde n'est jamais touché.
func remove_link(path: String, file: String) -> String:
	var wrong := GONE if path.is_empty() else _why_not_there(path)
	if wrong.is_empty():
		wrong = why_open(path)
	if not wrong.is_empty():
		return wrong
	return load(TRASH)._in_instance(path, func(_data: String) -> String:
		var shortcuts: GDScript = load(SHORTCUTS)
		for each: Dictionary in shortcuts.list(path):
			if each.file == file:
				return "" if shortcuts.remove(each) else shortcuts.last_error
		return GONE)

# Un monde et tous ses raccourcis (#502, demande de l'utilisateur). Ceux d'un autre joueur restent chez lui, sans rien ouvrir. À regarder avant de demander.
func why_not_original(path: String, world: Dictionary) -> String:
	var wrong := why_not_world(path, world)
	for each: Dictionary in _links_to(path, world) if wrong.is_empty() else []:
		wrong = _why_not_there(each.home)
		if wrong.is_empty():
			wrong = why_open(each.home)
		if not wrong.is_empty():
			break
	return wrong

func _links_to(path: String, world: Dictionary) -> Array:
	return load(SHORTCUTS).to(path, world.id).filter(func(each: Dictionary) -> bool: return each.shown) if not path.is_empty() and not world.id.is_empty() else []

func remove_original(path: String, world: Dictionary) -> String:
	var wrong := why_not_original(path, world)
	if not wrong.is_empty():
		return wrong
	# Cherchés avant : une fois le monde parti, ils ne mènent plus à lui.
	var links := _links_to(path, world)
	wrong = remove_world(path, world)
	# Un raccourci qui reste (un antivirus) n'ouvre rien : il se montre au prochain comptage, « dans la Poubelle ».
	for each: Dictionary in links if wrong.is_empty() else []:
		remove_link(each.home, each.file)
	return wrong

# id : le monde de ces copies, quand elles ont été comptées ; le jeu a pu en mettre un autre à ce nom depuis.
func why_not_copies(path: String, folder: String, names: Array, id := "") -> String:
	if path.is_empty():
		return WITH_WORLD
	var wrong := _why_not_there(path)
	if wrong.is_empty():
		wrong = why_open(path)
	if wrong.is_empty() and not id.is_empty() and _whose_copies(load(WORLD_COPIES).home(folder)) != id:
		wrong = GONE
	return wrong if not wrong.is_empty() else _why_wait(path, "", names)

# Effacées pour toujours : une copie ne passe pas par la Poubelle.
func remove_copies(path: String, folder: String, names: Array, id := "") -> String:
	var wrong := why_not_copies(path, folder, names, id)
	if not wrong.is_empty():
		return wrong
	if not folder.begins_with(path + "/") or folder != folder.simplify_path():
		return GONE
	return load(TRASH)._in_instance(path, func(data: String) -> String:
		var copies: GDScript = load(WORLD_COPIES)
		var there := data.path_join(folder.trim_prefix(path + "/"))
		var whole := true
		for name: String in names:
			whole = copies.remove(there, name) and whole
		# Plus aucune : leur dossier vide s'en va aussi.
		if whole and copies.count(there) == 0:
			copies.keep_last(there, 0)
		Folders.forget_copies(data)
		return "" if whole else "Une copie n'a pas pu s'effacer en entier : un autre programme s'en sert.")

func remove_instance(path: String) -> String:
	var wrong := why_not_instance(path)
	if wrong.is_empty():
		wrong = why_open(path)
	if not wrong.is_empty():
		return wrong
	return "" if Instances.trash(path) else Instances.last_error

# La même version du jeu, dans un ou plusieurs endroits. Un lien physique de moins n'abîme jamais les autres : le fichier reste tant qu'il en a un.
func remove_version(paths: Array, version: String) -> String:
	var wrong := []
	for path: String in paths:
		var why := _remove_version(path, version)
		if not why.is_empty() and not why in wrong:
			wrong.append(why)
	_clean_drafts()
	return "\n".join(wrong)

# Un effacement ou un téléchargement coupé (<version>-en-cours) est compté sans être montré, et le launcher ne nettoie que l'endroit où il est : ici, partout, avec le
# même délai que lui (un autre launcher télécharge peut-être).
static func _clean_drafts() -> void:
	for path: String in [""] + _all():
		for top: String in _version_places(path) if _why_not_there(path).is_empty() else []:
			for name: String in Folders.names_in(top) if _straight(top) else []:
				var draft := top.path_join(name)
				if not name.ends_with(Launcher.DRAFT_SUFFIX) or not Launcher.valid_version(name.trim_suffix(Launcher.DRAFT_SUFFIX)) or Instances._is_link(draft):
					continue
				var last := FileAccess.get_modified_time(draft)
				for file: String in Folders.names_in(draft, true):
					last = maxi(last, FileAccess.get_modified_time(draft.path_join(file)))
				if last > 0 and Time.get_unix_time_from_system() - last > Launcher.DRAFT_AGE:
					Launcher._remove_tree(draft)

func _remove_version(path: String, version: String) -> String:
	var wrong := _why_not_there(path)
	if not wrong.is_empty():
		return wrong
	if not Launcher.valid_version(version):
		return GONE
	if path == Instances.chosen:
		# Elle garde sa place dans les listes de ce launcher, comme s'il l'enlevait lui-même (launcher_page.gd : remove_version).
		LauncherPage.Library.new()._save()
	for top: String in _version_places(path, true):
		var folder := ProjectSettings.globalize_path(top.path_join(version))
		if Instances._is_link(top) or not DirAccess.dir_exists_absolute(folder):
			continue
		# Un dossier posé en raccourci : lui seul s'en va.
		if Launcher._is_link(folder):
			if not Launcher._remove_tree(folder):
				return HALF_GONE % [version, Instances.name_of(path)]
			continue
		var aside := Launcher._aside(folder)
		if aside.is_empty():
			return STILL_OPEN % [version, Instances.name_of(path)]
		if not Launcher._remove_tree(aside):
			return HALF_GONE % [version, Instances.name_of(path)]
	return ""

# Ce que job met à la Poubelle s'ajoute à arrived : [{"id", "size"}]. kind, name : ce qu'on y attend ; un autre programme peut y mettre autre chose au même moment.
static func noting(job: Callable, kind: String, name: String, size: int, arrived: Array) -> String:
	var bin: GDScript = load(TRASH)
	var before: Array = bin.items().map(func(item: Dictionary) -> String: return item.id)
	var wrong: String = job.call()
	if not wrong.is_empty():
		return wrong
	var fresh: Array = bin.items().filter(func(item: Dictionary) -> bool: return not item.id in before and item.kind == kind)
	if fresh.size() > 1:
		fresh = fresh.filter(func(item: Dictionary) -> bool: return item.name == name)
	arrived.append_array(fresh.map(func(item: Dictionary) -> Dictionary: return {"id": item.id, "size": size}))
	return ""

# De la Poubelle, pour toujours : seulement ceux-là.
static func erase(ids: Array) -> String:
	if not Desk.on():
		return ONLY_DESK
	var bin: GDScript = load(TRASH)
	# Déjà reprise, ou effacée ailleurs : passée.
	return "" if bin.erase_all(ids) else bin.last_error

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
	# Jamais celui d'une instance rangée par un bureau plus récent : ce nom y veut peut-être dire autre chose.
	for data: String in [Instances.common] + _all().filter(func(path: String) -> bool: return not Instances.too_new(path)):
		for name: String in CACHE:
			var folder := data.path_join(name)
			if DirAccess.dir_exists_absolute(folder) and _straight(folder):
				result.append(folder)
	return result

# Dans un fil. "" : vidé ; sinon, pourquoi pas, ou pas en entier. Jamais pendant une partie : le jeu y écrit. Les dossiers eux-mêmes restent : ceux des instances y mènent.
func empty_cache() -> String:
	if not Desk.on():
		return IN_GAME
	if Instances.bureau_too_new():
		return Instances.BUREAU_TOO_NEW
	for data: String in [""] + _all():
		var playing := why_open(data)
		if not playing.is_empty():
			return playing if data.is_empty() or Instances.shown(data) else PLAYING_OTHER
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
