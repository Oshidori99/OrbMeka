extends RefCounted
# Les sauvegardes d'une partie (0.1.4, #196, demande de l'utilisateur) : celle de l'ouverture et les 5 dernières, pour « Quitter sans sauvegarder ». Refaites à
# l'ouverture suivante. À part des copies de sécurité (world_copies.gd), auxquelles rien ici ne touche.
# - <données>/sauvegardes-de-partie/<identifiant du monde>/<numéro>/sauvegarde.json : la liste de ses fichiers, avec leur empreinte ; écrite en dernier, donc un
#   numéro sans elle est un brouillon. contenu/<empreinte> : les fichiers eux-mêmes, une seule fois chacun : une sauvegarde de plus ne coûte que ce qui a changé.
# - Aucun monde.json ici : ni le jeu, ni une version plus ancienne, ni OrbMeka Bureau n'y voit un monde. Seule une sauvegarde qui part à la Poubelle est d'abord
#   remise en entier dans son dossier.
# - Seulement dans une instance, et sur le Web : jamais dans le dossier OrbMeka (« Anciennes versions du jeu »).
# - Sur PC, tout se lit et se copie dans un fil à part, qui ne prend que les fonctions simples du moteur (jamais load(), ni safe_files.gd, dont l'attente est commune
#   à tout le jeu). Rien ne s'écrit dans le monde pendant ce temps : world.gd appelle settle() avant. Sur le Web, pas de fils : par petits bouts (pump).
const Store = preload("res://scripts/world/world_store.gd")
const Copies = preload("res://scripts/world/world_copies.gd")
const TrashBin = preload("res://scripts/launcher/trash_bin.gd")
const Folders = Copies.Folders
const FOLDER := TrashBin.SAVES
const CONTENTS := "contenu"
const NOTE := "sauvegarde.json"
const FORMAT := 1
# Avec celle de l'ouverture en plus.
const KEPT := 5
# D'où vient une sauvegarde.
const OPENING := "ouverture"
const AUTO := "auto"
const ASKED := "demande"
# En ouvrant le menu Échap ou en changeant de fenêtre. De deux à moins de SOON secondes de jeu l'une de l'autre, la plus ancienne s'en va quand il en vient une
# troisième, sinon elles chasseraient les autres ; jamais plus tôt : c'est peut-être celle d'avant le menu, où « Quitter sans sauvegarder » revient.
const PASSING := "passage"
const SOON := 60.0
# Un fichier tenu un instant par un antivirus.
const TRIES := 40
const PAUSE_MS := 50
# L'heure d'un fichier est à la seconde (2 sur certains disques) : plus récent que ça, son contenu est regardé.
const SURE := 2.0
const DEEPEST_FILE := "/zones/zone_-000_-000_-000.bin.tmp"

# Essais : comme sur le Web, sans fil et hors d'une instance.
static var as_web := false

var data := ""
var root := ""
# Le dossier du monde (il peut bouger pendant la partie : world.gd, _follow_folder), et sa ligne dans la liste, demandée à chaque sauvegarde.
var folder := ""
var line := Callable()
# De la plus ancienne (l'ouverture) à la plus récente : ce que dit sauvegarde.json. À lire seulement après settle().
var saves: Array = []
# La dernière n'a pas pu se faire (disque plein, fichier tenu) ; le monde, lui, est enregistré.
var failed := false
var last_error := ""

# Le menu Échap ouvert en ce moment (1, 2, 3…) ; 0 : on joue. Chaque sauvegarde dit pendant lequel elle s'est faite.
var menu := 0
var _menus := 0

var _thread: Thread
var _asked := {}
var _now := {}
var _stop := false
var _next := 1

# Les sauvegardes de ce monde ; null : pas ici (dossier OrbMeka, monde de test, adresse trop longue).
static func of(world: String, id: String, line_of: Callable) -> RefCounted:
	var place := Folders.data_of(world) if not world.is_empty() else ""
	if place.is_empty() and not world.is_empty() and (as_web or OS.has_feature("web")):
		place = world.get_base_dir().get_base_dir()
	if place.is_empty() or not Store.valid_id(id):
		return null
	var home := place.path_join(FOLDER).path_join(id)
	if Folders.wide(ProjectSettings.globalize_path(home.path_join("00000")) + DEEPEST_FILE) > Folders.DEEPEST:
		return null
	var result := new()
	result.data = place
	result.root = home
	result.folder = world
	result.line = line_of
	return result

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_stop = true
		if _thread != null:
			_thread.wait_to_finish()

static func _threads() -> bool:
	return not as_web and not OS.has_feature("web")

# --- Faire une sauvegarde ---

# Le monde vient d'être enregistré (ou, à l'ouverture, rien n'y a encore été écrit) : ses fichiers, tels qu'ils sont. played : secondes jouées dans cette partie.
func point(kind: String, played := 0.0) -> void:
	settle()
	var item: Dictionary = line.call()
	_asked = {"kind": kind, "instant": Time.get_unix_time_from_system(), "date": Time.get_datetime_string_from_system(false, true), "line": item.duplicate(true), "played": played, "menu": menu}
	again()

# La dernière demandée, ratée, essayée encore : le monde n'a pas changé depuis.
func again() -> void:
	settle()
	_now = _asked.merged({"step": 0, "at": 0, "files": {}, "size": 0})
	_stop = false
	if _threads():
		_thread = Thread.new()
		if _thread.start(_run, Thread.PRIORITY_LOW) != OK:
			_thread = null
			_run()

func menu_opens() -> void:
	if menu == 0:
		_menus += 1
		menu = _menus

func menu_closes() -> void:
	menu = 0

# Faite toute seule pendant que le menu Échap ouvert en ce moment l'est.
func by_menu(save: Dictionary) -> bool:
	return menu > 0 and int(save.menu) == menu and save.genre != ASKED

# Celle que « Quitter sans sauvegarder » propose (choix de l'utilisateur) : la dernière d'avant ce menu, ou celle qu'il vient d'y demander ; sinon l'ouverture.
func before_menu() -> Dictionary:
	for index in range(saves.size() - 1, 0, -1):
		if not by_menu(saves[index]):
			return saves[index]
	return saves[0] if not saves.is_empty() else {}

func busy() -> bool:
	return _thread.is_alive() if _thread != null else not _now.is_empty()

# Ce qui est commencé est fini avant de rendre la main : à appeler avant d'écrire dans le monde, et avant de lire saves.
func settle() -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	elif not _now.is_empty():
		_run()

# Le jeu se ferme : celle qui se fait s'arrête où elle en est (elle serait refaite à la prochaine ouverture).
func abandon() -> void:
	_stop = true
	settle()

# Web : un petit bout à chaque image.
func pump(budget_usec: int) -> void:
	if _thread != null or _now.is_empty():
		return
	var until := Time.get_ticks_usec() + budget_usec
	while not _now.is_empty() and Time.get_ticks_usec() < until:
		_step()

func _run() -> void:
	while not _now.is_empty():
		_step()

func _step() -> void:
	if _stop:
		_give_up()
	elif _now.step == 0:
		_prepare()
	elif _now.at < _now.todo.size():
		if _take(_now.todo[_now.at]):
			_now.at += 1
		else:
			_give_up()
	else:
		_finish()

func _give_up() -> void:
	failed = true
	# Celle de la partie d'avant ne sert qu'à ne rien recopier.
	if _now.kind == OPENING:
		saves = []
	_now = {}

static func _full(path: String) -> String:
	return ProjectSettings.globalize_path(path)

func _prepare() -> void:
	DirAccess.make_dir_recursive_absolute(_full(root.path_join(CONTENTS)))
	if _now.kind == OPENING:
		# La dernière de la partie d'avant : presque tout y est déjà, rien n'est recopié.
		for name in DirAccess.get_directories_at(root):
			if name.is_valid_int():
				_next = maxi(_next, name.to_int() + 1)
		saves = [_read_note(_next - 1)].filter(func(note: Dictionary) -> bool: return not note.is_empty())
	_now.known = saves.back().fichiers if not saves.is_empty() else {}
	_now.since = float(saves.back().instant) - SURE if not saves.is_empty() else 0.0
	var have := {}
	for name in DirAccess.get_files_at(root.path_join(CONTENTS)):
		if not name.ends_with(".tmp"):
			have[name] = true
	_now.have = have
	_now.todo = files_of(folder)
	_now.step = 1
	if not Store.BASE_FILE in _now.todo:
		_give_up()

func _read_note(number: int) -> Dictionary:
	var path := root.path_join(str(number)).path_join(NOTE)
	var parser := JSON.new()
	if number < 1 or not FileAccess.file_exists(path) or parser.parse(FileAccess.get_file_as_string(path)) != OK or not parser.data is Dictionary:
		return {}
	var note: Dictionary = parser.data
	var instant: Variant = note.get("instant")
	if note.get("format") != FORMAT or not note.get("fichiers") is Dictionary or not (instant is float or instant is int):
		return {}
	return note if note.fichiers.values().all(func(each: Variant) -> bool: return each is Array and each.size() == 3) else {}

# Les fichiers d'un monde, à partir de son dossier : ni ses copies, ni un .tmp, ni ce qu'un raccourci montre, ni un autre monde posé dedans.
static func files_of(world: String, inside := "") -> Array:
	var result := []
	var dir := DirAccess.open(world.path_join(inside))
	if dir == null:
		return result
	for name in dir.get_files():
		if not name.ends_with(".tmp"):
			result.append(inside.path_join(name))
	for name in dir.get_directories():
		if (inside.is_empty() and name == Copies.FOLDER) or dir.is_link(name) or FileAccess.file_exists(world.path_join(inside).path_join(name).path_join(Store.BASE_FILE)):
			continue
		result.append_array(files_of(world, inside.path_join(name)))
	return result

func _take(file: String) -> bool:
	var path := folder.path_join(file)
	for turn in range(TRIES):
		if _stop:
			return false
		var size := FileAccess.get_size(path)
		var changed := FileAccess.get_modified_time(path)
		var old: Variant = _now.known.get(file)
		if old != null and old[1] == size and old[2] == changed and changed < _now.since and _now.have.has(old[0]):
			_now.files[file] = old
			_now.size += size
			return true
		var sum := FileAccess.get_md5(path)
		if not sum.is_empty() and (_now.have.has(sum) or _keep(path, sum)):
			_now.files[file] = [sum, size, changed]
			_now.size += size
			return true
		OS.delay_msec(PAUSE_MS)
	return false

# Son contenu, gardé sous son empreinte : relu avant de prendre son nom.
func _keep(path: String, sum: String) -> bool:
	var place := root.path_join(CONTENTS).path_join(sum)
	if DirAccess.copy_absolute(_full(path), _full(place + ".tmp")) != OK or FileAccess.get_md5(place + ".tmp") != sum:
		DirAccess.remove_absolute(_full(place + ".tmp"))
		return false
	if DirAccess.rename_absolute(_full(place + ".tmp"), _full(place)) != OK:
		return false
	_now.have[sum] = true
	return true

func _finish() -> void:
	var item: Dictionary = _now.line
	var note := {"format": FORMAT, "numero": _next, "genre": _now.kind, "instant": _now.instant, "date": _now.date, "version": Copies.WorldMetadata.game_version(), "id": item.get("id", ""),
		"monde": item.get("name", ""), "taille": _now.size, "ligne": item, "jeu": _now.played, "menu": _now.menu, "fichiers": _now.files}
	var place := root.path_join(str(_next))
	DirAccess.make_dir_recursive_absolute(_full(place))
	var path := place.path_join(NOTE)
	var text := JSON.stringify(note, "", false)
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file != null:
		file.store_string(text)
		file.close()
	if file == null or FileAccess.get_md5(path + ".tmp") != text.md5_text() or DirAccess.rename_absolute(_full(path + ".tmp"), _full(path)) != OK:
		_give_up()
		return
	if _now.kind == OPENING:
		saves = []
	else:
		_make_room(note)
	saves.append(note)
	while saves.size() > KEPT + 1:
		saves.remove_at(1)
	_next += 1
	failed = false
	_now = {}
	_sweep_root()

func _make_room(note: Dictionary) -> void:
	# Le jeu peut continuer derrière le menu : une seule faite toute seule par menu, sinon elles chasseraient celles d'avant.
	if saves.size() > 1 and note.genre != ASKED and saves.back().genre != ASKED and note.menu > 0 and saves.back().menu == note.menu:
		saves.pop_back()
	if saves.size() < 3 or (note.menu > 0 and saves.back().menu == note.menu):
		return
	var older: Dictionary = saves[-2]
	if older.genre == PASSING and saves.back().genre == PASSING and saves.back().jeu - older.jeu < SOON:
		saves.erase(older)

# Les numéros et les contenus dont plus aucune sauvegarde ne se sert.
func _sweep_root() -> void:
	var numbers := saves.map(func(each: Dictionary) -> String: return str(int(each.numero)))
	for name in DirAccess.get_directories_at(root):
		if name == READY or (name.is_valid_int() and not name in numbers):
			Store.delete_folder(root.path_join(name))
	var used := {}
	for each: Dictionary in saves:
		for one: Array in each.fichiers.values():
			used[one[0]] = true
	for name in DirAccess.get_files_at(root.path_join(CONTENTS)):
		if not used.has(name):
			DirAccess.remove_absolute(_full(root.path_join(CONTENTS).path_join(name)))

# --- Revenir à une sauvegarde (le monde est fermé) ---

# Celles qui sont plus récentes : supprimées si l'on revient à celle-là.
func newer_than(save: Dictionary) -> Array:
	return saves.filter(func(each: Dictionary) -> bool: return each.numero > save.numero)

# Celles qu'il faut mettre à la Poubelle pour revenir à celle-ci : une seule fois chaque contenu, et pas ce qui est déjà pareil à elle.
func thrown(save: Dictionary) -> Array:
	var seen := [_contents(save)]
	return newer_than(save).filter(func(each: Dictionary) -> bool:
		var what := _contents(each)
		var fresh := not what in seen
		seen.append(what)
		return fresh)

static func _contents(save: Dictionary) -> Dictionary:
	var result := {}
	for file: String in save.fichiers:
		result[file] = save.fichiers[file][0]
	return result

# Le monde est-il déjà exactement comme cette sauvegarde ?
func same_as(save: Dictionary) -> bool:
	var files := files_of(folder)
	return files.size() == save.fichiers.size() and files.all(func(file: String) -> bool:
		var one: Variant = save.fichiers.get(file)
		return one != null and FileAccess.get_size(folder.path_join(file)) == one[1] and FileAccess.get_md5(folder.path_join(file)) == one[0])

# Tous les fichiers de cette sauvegarde, remis en entier dans un dossier vide, et relus.
func fill(save: Dictionary, to: String) -> bool:
	for file: String in save.fichiers:
		if _stop:
			return false
		var one: Array = save.fichiers[file]
		var path := to.path_join(file)
		DirAccess.make_dir_recursive_absolute(_full(path.get_base_dir()))
		if DirAccess.copy_absolute(_full(root.path_join(CONTENTS).path_join(one[0])), _full(path)) != OK or FileAccess.get_md5(path) != one[0]:
			return false
		_copied += 1
	return true

const NOT_BACK := "Le monde n'a pas pu revenir en arrière ; il est resté à sa dernière sauvegarde."
const LINE_LATE := "Il est bien revenu en arrière, mais la liste des mondes n'a pas pu s'enregistrer."
const OTHER_INSIDE := "Un autre monde est dans son dossier : le sortir d'abord. Il est resté à sa dernière sauvegarde."
# Le monde tel qu'il va redevenir, préparé ici (dans root), puis mis à sa place d'un simple changement de nom.
const READY := "retour"

var _back := {}
var _copied := 0

# Le monde redevient cette sauvegarde ; les plus récentes s'en vont. En deux temps : start_back prépare tout à côté (1 à 3 ms par fichier : dans un fil sur PC),
# sans rien changer ; end_back, une fois back_ready, ne fait plus que changer des noms. Faux : last_error dit pourquoi, et le monde n'a pas changé.
# L'ordre : d'abord les plus récentes à la Poubelle, ensuite seulement le retour, par le même chemin qu'une copie de sécurité (world_copies.gd : replace_by). Arrêté
# n'importe où, le monde est entier, comme avant ou comme après, et la suite de la partie est encore chez lui ou déjà dans la Poubelle.
func start_back(index_path: String, save: Dictionary) -> bool:
	settle()
	last_error = ""
	_back = {}
	var at := Copies.find(index_path, str(save.id))
	if at.is_empty() or at.folder.is_empty():
		last_error = NOT_BACK if Copies.held_there.is_empty() else Copies.HELD_THERE % save.monde
		return false
	folder = at.folder
	if Folders.worlds_inside(folder) > 0:
		last_error = OTHER_INSIDE
		return false
	_copied = 0
	_stop = false
	var gone := newer_than(save)
	_back = {"at": at, "save": save, "gone": gone, "trash": thrown(save) if TrashBin.takes(data) else [], "ok": false, "same": false}
	_back.total = maxi((_back.trash + [save]).reduce(func(sum: int, each: Dictionary) -> int: return sum + each.fichiers.size(), 0), 1)
	if _threads():
		_thread = Thread.new()
		if _thread.start(_make_ready) == OK:
			return true
		_thread = null
	_make_ready()
	return true

func _make_ready() -> void:
	Store.delete_folder(root.path_join(READY))
	_back.same = same_as(_back.save)
	for each: Dictionary in _back.trash:
		if not fill(each, _place_of(each)):
			return
	_back.ok = _back.same or fill(_back.save, root.path_join(READY))

func _place_of(save: Dictionary) -> String:
	return root.path_join(str(int(save.numero)))

func back_ready() -> bool:
	return _thread == null or not _thread.is_alive()

# De 0 à 1, pendant que start_back se fait.
func back_progress() -> float:
	return clampf(float(_copied) / _back.total, 0.0, 1.0) if _back.has("total") else 0.0

func end_back() -> bool:
	settle()
	var back := _back
	_back = {}
	if back.is_empty() or not back.ok:
		last_error = NOT_BACK
		return false
	# La plus ancienne d'abord : si une est refusée, la dernière est encore là.
	for each: Dictionary in back.trash:
		if not TrashBin.put_save(data, _place_of(each), {"monde": each.monde, "id": each.id, "version": each.version, "date": each.date, "taille": each.taille}):
			last_error = TrashBin.last_error + " Le monde est resté à sa dernière sauvegarde."
			return false
	if not back.same:
		var item := Copies.now_named(back.save.ligne, back.at.item)
		if not Copies.replace_by(folder, item, _put_ready):
			last_error = NOT_BACK
			return false
		if not Copies.keep_line(back.at, item):
			last_error = LINE_LATE
	saves = saves.filter(func(each: Dictionary) -> bool: return not each in back.gone)
	_sweep_root()
	return true

func _put_ready(to: String) -> bool:
	DirAccess.make_dir_recursive_absolute(_full(to.get_base_dir()))
	return DirAccess.rename_absolute(_full(root.path_join(READY)), _full(to)) == OK

# D'un coup (Web : tout est en mémoire).
func go_back(index_path: String, save: Dictionary) -> bool:
	return start_back(index_path, save) and end_back()

# --- Mots ---

static func ago(instant: float) -> String:
	var minutes := floori(maxf(Time.get_unix_time_from_system() - instant, 0.0) / 60.0)
	if minutes < 1:
		return "à l'instant"
	return "il y a %d min" % minutes if minutes < 60 else "il y a %d h %02d" % [minutes / 60, minutes % 60]

# « 14h32 » ; l'heure de l'ordinateur au moment de la sauvegarde.
static func hour(save: Dictionary) -> String:
	return "%sh%s" % [str(save.date).substr(11, 2), str(save.date).substr(14, 2)]

# --- Les mondes partis ---

# known : tous les mondes de ce dossier de données, seulement si la liste s'est lue en entier. Supprimé, déplacé dans une autre instance : ses sauvegardes de partie
# s'en vont (rien n'y est unique : elles sont refaites à chaque ouverture).
static func sweep(place: String, known: Array) -> void:
	var home := place.path_join(FOLDER)
	if place.is_empty() or not DirAccess.dir_exists_absolute(home):
		return
	for name in DirAccess.get_directories_at(home):
		if Store.valid_id(name) and not name in known:
			Store.delete_folder(home.path_join(name))
	if DirAccess.get_directories_at(home).is_empty() and DirAccess.get_files_at(home).is_empty():
		DirAccess.remove_absolute(_full(home))
