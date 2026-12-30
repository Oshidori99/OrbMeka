extends RefCounted
# « Tout sauvegarder » (0.1.3.6, demande de l'utilisateur) : une copie de tous les dossiers du jeu, avant une version qui les range autrement.
# Depuis la 0.1.3.10 (#483), le bouton du launcher en fait un zip (zip_backup.gd), à partir du brouillon d'ici. Seule la page « Attention » (update_page.gd), sans launcher,
# fait encore un dossier. Les anciens dossiers restent : « Réparer » les lit, et le joueur les supprime lui-même dans « Stockage » (remove).
# - OrbMeka-bureau/sauvegardes/completes/<date> - version <X.Y.Z>/ : OrbMeka/ (anciennes versions du jeu), instances/, bureau/, NOTE et README.
# - Pas dedans, car refaits ou retéléchargés tout seuls : versions du jeu, OrbMeka Bureau, liens, effets préparés, cache, journaux (SKIPPED, _skips) ; ni ce
#   qui est dans la Poubelle, ni les autres sauvegardes.
# - Une adresse trop longue une fois ici : à part, dans ASIDE/<numéro>, un monde ou une copie de sécurité en entier (_settle). NOTE et README disent d'où il vient.
# Sécurité des mondes :
# - ce qui est copié est seulement lu ; un lien n'est jamais suivi (ceux laissés de côté sont écrits dans NOTE et README) ;
# - tout s'écrit dans un brouillon (DRAFT), chaque fichier est relu, puis le dossier reçoit son nom d'un coup : jamais une sauvegarde à moitié faite ;
# - ce qui s'enregistre pendant la copie est repris, même deux fois dans la même seconde (_mixed) : jamais deux moments d'un monde mêlés ;
# - rien ne s'efface hors d'un brouillon (_erase), et une sauvegarde finie seulement si le joueur le demande (remove).
# « Réparer un autre dossier » copie par le même code (repair_elsewhere.gd) : _copy_same, et des brouillons du même nom parmi les instances.
# Rien du jeu ici : l'écran de départ s'en sert.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Files = preload("res://scripts/launcher/safe_files.gd")
const CrashSign = preload("res://scripts/diagnostic/crash_sign.gd")
const FOLDER := Instances.ALL_SAVED
const NOTE := "sauvegarde.json"
const README := "LISEZ-MOI.txt"
const DRAFT := ".en-cours-"
# Dans le brouillon, tenu par le programme qui le remplit (safe_files.gd : hold).
const HOLD := "en-cours"
# Secondes avant d'effacer le brouillon d'un programme arrêté.
const DRAFT_AGE := 600.0
const OLD_PART := "OrbMeka"
const INSTANCES_PART := "instances"
const SETTINGS_PART := "bureau"
# Celles d'un dossier qui n'a pas encore pu bouger (instances.gd : other_root).
const OTHERS_PART := "autres-instances"
# Ce que les versions 0.1.3.3 à 0.1.3.5 ont mis de côté, et que le jeu déplacera (instances.gd : _bring).
const FOUND_PART := "a-retrouver"
const ASIDE := "adresses-longues"
# Un dossier qui contient l'un d'eux reste entier : un monde, une copie de sécurité, les copies d'un monde.
const WHOLE := [Folders.BASE, Folders.COPY_NOTE, Folders.COPIES_NOTE]
# Directement dans un dossier de données (celui d'OrbMeka, ou une instance) ; ailleurs, ce sont des noms choisis par le joueur.
# Les sauvegardes de partie (0.1.4, #196) : refaites à chaque partie, jusqu'à plusieurs fois la place de leur monde ; lui et ses copies de sécurité y sont.
const SKIPPED := [Instances.OLD_VERSIONS, "shader_cache", "vulkan", "cache", "logs", "sauvegardes-de-partie"]
# À garder libre sur le disque, comme pour « Copier tous tes mondes » (launcher_page.gd : ROOM).
const MARGIN := 200 * 1048576
const TIMES := 3
const PIECE := 4 * 1048576
# Windows ne date qu'à la seconde, et un .tmp prend sa place un peu après : un fichier plus jeune que ça quand il est lu peut changer sans changer de date.
const YOUNG := 5
# Un petit fichier prend au moins 4 Ko sur le disque.
const BLOCK := 4096

const NOWHERE := "Impossible de tout sauvegarder ici : il n'y a pas de dossier d'instances."
const BUSY := "Une sauvegarde est déjà en cours."
const STOPPED := "Sauvegarde arrêtée."
const NOTHING := "Il n'y a rien à sauvegarder."
const NO_ROOM := "Il manque %s sur le disque : rien n'est sauvegardé."
const LINKED := "« %s » est un lien vers un autre endroit : la sauvegarde ne le suit pas."
const CLOSED := "Windows ne laisse pas lire « %s »."
const USED := "« %s » est utilisé par un autre programme : ferme-le, puis réessaie."
const MOVING := "« %s » change sans arrêt : ferme toutes les fenêtres du jeu, puis réessaie."
const TOO_LONG := "L'adresse de « %s » est trop longue pour Windows : raccourcis un nom de dossier, puis réessaie."
const NOT_WRITTEN := "Impossible d'écrire la copie de « %s »."
const NOT_REMOVED := "« %s » n'a pas pu s'effacer : ferme l'explorateur et les autres fenêtres, puis réessaie."
const NOT_NAMED := "Windows n'a pas laissé finir la sauvegarde (un antivirus ?) : réessaie."

static var last_error := ""
# Mis à vrai depuis un autre fil (« Arrêter », jeu fermé) : make s'arrête au fichier suivant, et le brouillon s'en va ; déjà vrai, elle n'écrit rien. Seul l'écran
# le remet à faux, juste avant de lancer le fil (launcher_page.gd : back_up) : un clic avant que le fil démarre n'est pas perdu.
static var stopping := false
# Essais : la place libre, et ce qui arrive à chaque étape (nom, adresse) ; vrai : comme un programme tué là, rien n'est rangé.
static var free_space := Callable()
static var at_step := Callable()
# Un monde qui s'enregistre écrit plusieurs fichiers : tant de secondes sans rien de neuf avant de croire qu'il a fini (0 : seulement pour les essais).
static var calm := 2.0
static var _turn := Mutex.new()
const KILLED := "tué"

# "" sans instances : jamais une adresse à partir de la racine du projet.
static func folder() -> String:
	if not Instances.on() or not Instances.common.is_absolute_path() or Instances.common.contains("://"):
		return ""
	return Instances.common.get_base_dir().path_join(FOLDER)

# La place qu'elle prendra sur le disque, en octets.
static func size() -> int:
	return 0 if folder().is_empty() else _look("").size

# Les sauvegardes finies, la plus récente d'abord : [{"path", "date": « 2026-12-26T14:05:33 », "version", "size", "links": ce qui n'est pas dedans}].
static func made() -> Array:
	var result := []
	var home := folder()
	for name: String in Folders.names_in(home) if not home.is_empty() else []:
		var path := home.path_join(name)
		if name.begins_with(".") or Instances._is_link(path) or not FileAccess.file_exists(path.path_join(NOTE)):
			continue
		var note := Folders.read(path.path_join(NOTE))
		var place: Variant = note.get("taille", 0)
		var links: Variant = note.get("liens")
		if not note.is_empty():
			result.append({"path": path, "date": str(note.get("date", "")), "version": str(note.get("version", "")), "size": int(place) if place is float else 0, "links": links if links is Array else []})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.path.naturalnocasecmp_to(b.path) > 0 if a.date == b.date else a.date > b.date)
	return result

# Dans un fil. progress.call(fait, total), en octets. Le dossier fait, ou "" (last_error) : rien n'a changé.
# finish (0.1.3.8, #482 : zip_backup.gd) : appelé avec ce travail et son nom, à la place de donner ce nom au brouillon, qui s'en va ensuite ; il rend "", ou pourquoi il n'a
# pas pu, et met dans work.path ce qui est rendu.
static func make(progress := Callable(), finish := Callable()) -> String:
	if not _turn.try_lock():
		last_error = BUSY
		return ""
	last_error = ""
	var work := {"draft": "", "path": "", "hold": null, "progress": progress, "done": 0, "total": 0, "told": 0, "numbers": {}, "sum": ""}
	var wrong := _make(work, finish)
	if wrong == KILLED:
		if work.hold != null:
			work.hold.close()
	else:
		Files.release(work.hold)
		if not work.draft.is_empty() and (not wrong.is_empty() or finish.is_valid()):
			_erase(work.draft)
	last_error = wrong
	_turn.unlock()
	return work.path if wrong.is_empty() else ""

static func _make(work: Dictionary, finish: Callable) -> String:
	if stopping:
		return STOPPED
	var home := folder()
	if home.is_empty():
		return NOWHERE
	if Instances._is_link(home):
		return LINKED % home.get_file()
	# Rangé autrement : ce programme ne saurait pas si tout y est.
	if Instances.bureau_too_new():
		return Instances.BUREAU_TOO_NEW
	clean_drafts()
	var date := Time.get_datetime_string_from_system()
	var name := "%s %sh%s - version %s" % [date.left(10), date.substr(11, 2), date.substr(14, 2), Launcher.current_version()]
	var seen := _look(name, true, work.numbers)
	var wrong := _wrong_in(seen)
	if not wrong.is_empty():
		return wrong
	if seen.files.is_empty():
		return NOTHING
	var space := _space(home)
	if space >= 0 and space < seen.size + MARGIN:
		return NO_ROOM % _size_text(seen.size + MARGIN - space)
	work.total = seen.size
	if not _new_draft(work, home):
		return NOT_WRITTEN % home.get_file()
	if _step("draft", work.draft):
		return KILLED
	var kept := {}
	wrong = _copy_same(work, seen, _look.bind(name, true, work.numbers), kept)
	if not wrong.is_empty():
		return wrong
	seen = work.seen
	wrong = _check(work.draft, kept)
	if not wrong.is_empty():
		return wrong
	var note := {"date": date, "version": Launcher.current_version(), "taille": seen.size, "fichiers": kept.files.size(), "liens": seen.links.map(_where), "adresses_longues": seen.aside}
	if not Folders.write(work.draft.path_join(NOTE), note) or Folders.read(work.draft.path_join(NOTE)).get("fichiers") != float(note.fichiers):
		return _not_written(work.draft, NOTE, BLOCK)
	if _step("note", work.draft):
		return KILLED
	if not _write_readme(work.draft.path_join(README), note):
		return _not_written(work.draft, README, BLOCK)
	if _step("readme", work.draft):
		return KILLED
	if finish.is_valid():
		work.kept = kept
		return finish.call(work, name)
	# Encore ouvert dedans, Windows refuserait de lui donner son nom.
	Files.release(work.hold)
	work.hold = null
	if _step("released", work.draft):
		return KILLED
	wrong = _name(work, home.path_join(name))
	if wrong.is_empty():
		work.done = work.total
		_tell(work, 0, true)
		if _step("named", work.path):
			return KILLED
	return wrong

# Copie tout ce que look rend (seen : son premier regard), puis regarde encore : ce qui a bougé pendant la copie est repris. À la fin, work.seen : le dernier regard,
# et kept, ce qui est dans le brouillon : "files" {adresse: [taille, date, où]}, "folders" {dossier: où}, "young" {adresse: son empreinte} pour ceux dont la date ne
# suffit pas (YOUNG).
static func _copy_same(work: Dictionary, seen: Dictionary, look: Callable, kept: Dictionary) -> String:
	kept.merge({"files": {}, "folders": {}, "young": {}})
	var started := int(Time.get_unix_time_from_system())
	for time in range(TIMES + 1):
		var wrong := _copy_all(work, seen, kept)
		if not wrong.is_empty():
			return wrong
		seen = look.call()
		wrong = _wrong_in(seen)
		if not wrong.is_empty():
			return wrong
		var moved := _moved(seen, kept)
		if moved.is_empty() and _wait(seen, started):
			# Un enregistrement commencé pendant la copie est fini, maintenant.
			seen = look.call()
			wrong = _wrong_in(seen)
			if not wrong.is_empty():
				return wrong
			moved = _moved(seen, kept)
		if moved.is_empty():
			break
		if time == TIMES:
			return MOVING % _where(moved)
	work.seen = seen
	return KILLED if _step("copied", work.draft) else ""

static func _step(name: String, path: String) -> bool:
	return at_step.is_valid() and at_step.call(name, path) == true

# --- Ce qu'il y a à copier ---

# Où l'on est pendant la lecture : parmi les instances, dans un dossier de données, dans son launcher, ou plus loin.
enum {AMONG, DATA, LAUNCHER, INSIDE, BUREAU}

# {"files": {adresse dans la sauvegarde: [d'où, taille, date, où]}, "folders": {adresse: où}, "links": les liens laissés de côté, "data": les instances vues,
# "aside": {numéro: adresse}, "size", "wrong"}. « où » : la même adresse, ou sa place dans ASIDE.
# name : le nom de la sauvegarde, pour la longueur des adresses ("" : pas regardée) ; stops : « Arrêter » compte ; numbers : ceux déjà donnés dans ASIDE.
static func _look(name: String, stops := false, numbers := {}) -> Dictionary:
	var seen := _nothing(stops)
	# « (99) » en plus : une autre de la même minute.
	seen.room = Folders.DEEPEST - (0 if name.is_empty() else Folders.wide(folder()) + Folders.wide(name) + 7)
	var parts := {OLD_PART: [Instances.common, DATA], INSTANCES_PART: [Instances.root, AMONG], SETTINGS_PART: [Instances.bureau(), BUREAU]}
	if not Instances.other_root().is_empty():
		parts[OTHERS_PART] = [Instances.other_root(), AMONG]
	var found := Instances.common.get_base_dir().path_join(Instances.OLD_ASIDE)
	if Instances._is_link(found) or Instances._is_link(found.get_base_dir()):
		# Le joueur l'a rangé ailleurs, et rien n'y bougera : dit, pas suivi.
		if DirAccess.dir_exists_absolute(found):
			seen.links.append(FOUND_PART)
	elif not (Folders.names_in(found).is_empty() and Folders.names_in(found, true).is_empty()):
		parts[FOUND_PART] = [found, INSIDE]
	for part: String in parts:
		var from: String = parts[part][0]
		# Le suivre est interdit, et l'oublier ferait croire que tout est sauvegardé.
		if Instances._is_link(from):
			_blame(seen, LINKED % from.get_file())
		elif from.is_absolute_path() and DirAccess.dir_exists_absolute(from):
			seen.folders[part] = part
			_look_in(from, part, parts[part][1], seen)
	if seen.far and not name.is_empty():
		_settle(seen, numbers)
	return seen

# longest : {dossier qui reste entier: la longueur de sa plus longue adresse} ; far : au moins une est trop longue. easy : un dossier que Windows ne laisse pas lire
# n'arrête pas tout, il est dans closed.
static func _nothing(stops: bool, easy := false) -> Dictionary:
	return {"files": {}, "folders": {}, "links": [], "data": [], "aside": {}, "longest": {}, "far": false, "size": 0, "wrong": "", "stops": stops, "room": Folders.DEEPEST, "easy": easy, "closed": []}

# whole : le dossier à garder entier où l'on est ; "" : aucun.
static func _look_in(from: String, inside: String, where: int, seen: Dictionary, whole := "") -> void:
	if seen.stops and stopping:
		return
	# Au-delà, le moteur croirait ce dossier vide.
	if Folders.wide(from) > Folders.DEEPEST:
		_blame(seen, TOO_LONG % _where(inside))
		return
	var dir := DirAccess.open(from)
	if dir == null:
		# Parti entre-temps : le regard d'après le dira.
		if DirAccess.dir_exists_absolute(from):
			if seen.easy:
				seen.closed.append(inside)
			else:
				_blame(seen, CLOSED % _where(inside))
		return
	dir.include_hidden = true
	var files := dir.get_files()
	if WHOLE.any(func(name: String) -> bool: return name in files):
		whole = inside
	# Un sous-dossier compte lui-même la sienne : une copie trop longue ne fait pas partir tout ce qui est autour.
	var longest := Folders.wide(inside)
	for name in dir.get_directories():
		var place := inside.path_join(name)
		if _skips(where, from, name):
			continue
		if dir.is_link(name):
			seen.links.append(place)
			continue
		var next := _next_place(where, from.path_join(name), name)
		if next == DATA:
			seen.data.append(from.path_join(name))
		seen.folders[place] = place
		_look_in(from.path_join(name), place, next, seen, whole)
	for name in files:
		var place := inside.path_join(name)
		# Posés par un programme ouvert, le temps qu'il est là.
		if where == LAUNCHER and (Files.is_sign(name, Folders.OPEN_FILE) or Files.is_sign(name, Folders.TURN_FILE) or Files.is_sign(name, CrashSign.NAME)):
			continue
		if dir.is_link(name):
			seen.links.append(place)
			continue
		var file := from.path_join(name)
		var bytes := FileAccess.get_size(file)
		if bytes < 0 and Folders.wide(file) > Folders.DEEPEST:
			_blame(seen, TOO_LONG % _where(place))
		bytes = maxi(bytes, 0)
		seen.files[place] = [file, bytes, FileAccess.get_modified_time(file), place]
		seen.size += _place(bytes)
		longest = maxi(longest, Folders.wide(place))
	seen.far = seen.far or longest > seen.room
	if not whole.is_empty():
		seen.longest[whole] = maxi(seen.longest.get(whole, 0), longest)

# Où va chaque chose quand des adresses sont trop longues : un dossier emmène ce qu'il contient (seen.folders : toujours lui avant). Un monde ou une copie dont un
# fichier ne tient pas part en entier ; sinon, le premier dossier trop long, ou le fichier seul.
static func _settle(seen: Dictionary, numbers: Dictionary) -> void:
	for place: String in seen.folders:
		seen.folders[place] = _settled(seen, numbers, place, maxi(seen.longest.get(place, 0) - Folders.wide(place), 0))
	for place: String in seen.files:
		seen.files[place][3] = _settled(seen, numbers, place, 0)

# more : ce qu'il lui faut de lettres en plus de la sienne.
static func _settled(seen: Dictionary, numbers: Dictionary, place: String, more: int) -> String:
	var parent := place.get_base_dir()
	var to: String = place if parent.is_empty() else seen.folders[parent].path_join(place.get_file())
	if Folders.wide(to) + more <= seen.room:
		return to
	# Déjà à part avec son dossier, ou trop grand même à part : il reste, et seul ce qui dépasse s'en va.
	var number: int = numbers.get(place, numbers.size() + 1)
	var apart := ASIDE.path_join(str(number))
	if Folders.wide(to) <= seen.room and Folders.wide(apart) + more > seen.room:
		return to
	numbers[place] = number
	seen.aside[str(number)] = place
	return apart

static func _skips(where: int, from: String, name: String) -> bool:
	match where:
		AMONG:
			return from in [Instances.root, Instances.other_root()] and (name.begins_with(Instances.DRAFT) or name.begins_with(DRAFT))
		DATA:
			return name.to_lower() in SKIPPED
		LAUNCHER:
			# Dans le dossier OrbMeka, un dossier « versions » serait au joueur : les versions du jeu y sont directement dans launcher/.
			return name.to_lower() == Instances.LINKS or Launcher.valid_version(name.trim_suffix(Launcher.DRAFT_SUFFIX)) or \
					(from.get_base_dir() != Instances.common and "launcher/" + name.to_lower() in Instances.ALL_VERSIONS)
		BUREAU:
			# Les instances ont leur part à elles. OrbMeka Bureau (0.1.3.9) se retélécharge, et refait ses journaux.
			var base := Instances.common.get_base_dir()
			return from.path_join(name) in [base.path_join(Instances.FOLDER), base.path_join(Desk.PLACE), base.path_join(Desk.ENGINE), Instances.bureau().path_join(Instances.SAVES), load(Instances.TRASH).folder(), load(Instances.TRASH).game_folder()]
	return false

# Une instance à sa fiche (ou à celle d'à côté), ou à ses versions du jeu si elle l'a perdue. Regardé ici, sans is_instance : lui remet parfois un fichier en place.
static func _next_place(where: int, path: String, name: String) -> int:
	if where == AMONG:
		var known: bool = [Instances.NOTE, Instances.NOTE + ".tmp"].any(func(file: String) -> bool: return FileAccess.file_exists(path.path_join(file)))
		return DATA if known or Instances.ALL_VERSIONS.any(func(folder: String) -> bool: return DirAccess.dir_exists_absolute(path.path_join(folder))) else AMONG
	return BUREAU if where == BUREAU else (LAUNCHER if where == DATA and name.to_lower() == "launcher" else INSIDE)

static func _blame(seen: Dictionary, wrong: String) -> void:
	if seen.wrong.is_empty():
		seen.wrong = wrong

# Des mondes en train d'être rangés par un autre programme seraient copiés à deux endroits, ou à aucun.
static func _wrong_in(seen: Dictionary) -> String:
	if stopping:
		return STOPPED
	if not seen.wrong.is_empty():
		return seen.wrong
	for data: String in seen.data:
		if Files.held(data.path_join("launcher"), Folders.TURN_FILE):
			return Instances._who(data, Instances.BEING_ARRANGED)
	return ""

# La première chose qui n'est plus comme dans le brouillon ; "" : tout y est.
static func _moved(seen: Dictionary, kept: Dictionary) -> String:
	var mixed := _mixed(seen, kept)
	if not mixed.is_empty():
		return mixed
	for place: String in seen.files:
		if kept.files.get(place) != seen.files[place].slice(1):
			return place
	for place: String in kept.files:
		if not seen.files.has(place):
			return place
	for place: String in seen.folders:
		if kept.folders.get(place) != seen.folders[place]:
			return place
	for place: String in kept.folders:
		if not seen.folders.has(place):
			return place
	return ""

# Enregistré encore dans la même seconde, avec la même taille : seul son contenu le dit. Tous relus maintenant, après la dernière copie : s'ils sont encore comme
# dans le brouillon, tout le brouillon vient du même moment. Ceux qui ne le sont plus en sortent (_copy_all les reprend).
static func _mixed(seen: Dictionary, kept: Dictionary) -> String:
	var first := ""
	for place: String in kept.young:
		if not stopping and kept.files.has(place) and seen.files.has(place) and FileAccess.get_md5(seen.files[place][0]) != kept.young[place]:
			kept.files.erase(place)
			first = place if first.is_empty() else first
	return first

# Vrai : quelque chose s'est écrit depuis le début de la sauvegarde, il y a un instant ; attendu jusqu'à ce que plus rien ne bouge depuis calm secondes.
static func _wait(seen: Dictionary, started: int) -> bool:
	var last := 0
	for place: String in seen.files:
		last = maxi(last, seen.files[place][2])
	var until := last + calm
	if last < started or calm <= 0.0 or until <= Time.get_unix_time_from_system():
		return false
	# Une date dans le futur (horloge changée) ne fait pas attendre plus longtemps.
	var end := Time.get_ticks_msec() + int(calm * 1000.0)
	while not stopping and Time.get_ticks_msec() < end and Time.get_unix_time_from_system() < until:
		OS.delay_msec(50)
	return true

# --- Copier ---

static func _copy_all(work: Dictionary, seen: Dictionary, kept: Dictionary) -> String:
	# Parti pendant la copie, ou à mettre ailleurs : parti du brouillon, les dossiers après ce qu'ils contiennent.
	for place: String in kept.files.keys():
		if not seen.files.has(place) or seen.files[place][3] != kept.files[place][2]:
			_erase(work.draft.path_join(kept.files[place][2]))
			kept.files.erase(place)
	var folders: Array = kept.folders.keys()
	folders.reverse()
	for place: String in folders:
		if seen.folders.get(place) != kept.folders[place]:
			_erase(work.draft.path_join(kept.folders[place]))
			kept.folders.erase(place)
	if seen.aside.is_empty():
		_erase(work.draft.path_join(ASIDE))
	elif DirAccess.make_dir_recursive_absolute(work.draft.path_join(ASIDE)) != OK:
		return _not_written(work.draft, ASIDE, BLOCK)
	for place: String in seen.folders:
		if not kept.folders.has(place):
			if not Files.make_dirs(work.draft.path_join(seen.folders[place])):
				return _not_written(work.draft, place, BLOCK)
			kept.folders[place] = seen.folders[place]
	for place: String in seen.files:
		var from: Array = seen.files[place]
		if kept.files.get(place) == from.slice(1):
			continue
		kept.files.erase(place)
		kept.young.erase(place)
		var before: int = work.done
		var opened := int(Time.get_unix_time_from_system())
		var wrong := _copy(work, from[0], place, from[3])
		if wrong == GONE:
			continue
		# Un disque abîmé ne doit pas empêcher de reprendre le reste : lost (repair_elsewhere.gd), ce qui ne s'est pas lu.
		if work.has("lost") and wrong in [USED % _where(place), CLOSED % _where(place)]:
			_erase(work.draft.path_join(from[3]))
			work.lost[place] = true
			continue
		if not wrong.is_empty():
			return wrong
		kept.files[place] = from.slice(1)
		if from[2] >= opened - YOUNG:
			kept.young[place] = work.sum
		work.done = before + _place(from[1])
		_tell(work, 0)
		if _step("file", from[0]):
			return KILLED
	return ""

const GONE := "parti"

# Un fichier, relu : la copie, puis encore l'original. Changé entre-temps : recopié. at : où, dans le brouillon.
static func _copy(work: Dictionary, from: String, place: String, at: String) -> String:
	var to: String = work.draft.path_join(at)
	var wrong := ""
	var before: int = work.done
	for time in range(TIMES):
		work.done = before
		if stopping:
			return STOPPED
		if not FileAccess.file_exists(from):
			_erase(to)
			return GONE
		var source := Files.open_read(from)
		if source == null:
			wrong = USED % _where(place)
			continue
		var copy := FileAccess.open(to, FileAccess.WRITE)
		if copy == null:
			return _not_written(work.draft, place, source.get_length())
		var sum := HashingContext.new()
		sum.start(HashingContext.HASH_MD5)
		var bytes := 0
		while true:
			var piece := source.get_buffer(PIECE)
			if piece.is_empty():
				break
			sum.update(piece)
			copy.store_buffer(piece)
			bytes += piece.size()
			_tell(work, piece.size())
			if _step("piece", from) or stopping:
				# Refermés d'abord : Windows garderait le brouillon.
				source.close()
				copy.close()
				return STOPPED
		source.close()
		copy.flush()
		copy.close()
		var read := sum.finish().hex_encode()
		if _step("read", from):
			return KILLED
		if FileAccess.get_size(to) != bytes or FileAccess.get_md5(to) != read:
			wrong = _not_written(work.draft, place, bytes)
		elif FileAccess.get_size(from) > bytes and FileAccess.get_md5(from) in ["", read]:
			# Lu seulement en partie : le disque est abîmé.
			wrong = CLOSED % _where(place)
		elif FileAccess.get_size(from) != bytes or FileAccess.get_md5(from) != read:
			wrong = MOVING % _where(place)
		else:
			work.sum = read
			return ""
	return wrong

# Disque plein, ou autre chose.
static func _not_written(draft: String, place: String, bytes: int) -> String:
	var space := _space(draft)
	var missing := bytes + MARGIN - space
	return NO_ROOM % _size_text(missing) if space >= 0 and missing > 0 else NOT_WRITTEN % _where(place)

# Tout y est, à la bonne taille, et rien d'autre.
static func _check(draft: String, kept: Dictionary, parts := [OLD_PART, INSTANCES_PART, SETTINGS_PART, OTHERS_PART, FOUND_PART, ASIDE]) -> String:
	var there := _nothing(true)
	for part: String in parts:
		if DirAccess.dir_exists_absolute(draft.path_join(part)):
			_look_in(draft.path_join(part), part, INSIDE, there)
	if stopping:
		return STOPPED
	for place: String in kept.files:
		var at: String = kept.files[place][2]
		if not there.files.has(at) or there.files[at][1] != kept.files[place][0]:
			return NOT_WRITTEN % _where(place)
	return "" if there.files.size() == kept.files.size() else NOT_NAMED

static func _tell(work: Dictionary, bytes: int, now := false) -> void:
	work.done += bytes
	if work.progress.is_valid() and (now or Time.get_ticks_msec() - work.told >= 50):
		work.told = Time.get_ticks_msec()
		work.progress.call(mini(work.done, work.total), work.total)

# --- Le brouillon, puis son nom ---

static func _new_draft(work: Dictionary, home: String) -> bool:
	DirAccess.make_dir_recursive_absolute(home)
	for number in range(1, 100):
		var path := home.path_join(DRAFT + str(OS.get_process_id()) + ("" if number == 1 else "-%d" % number))
		if not DirAccess.dir_exists_absolute(path) and DirAccess.make_dir_absolute(path) == OK:
			work.draft = path
			work.hold = Files.hold(path, HOLD)
			return work.hold != null
	return false

# Un antivirus tient souvent un fichier tout neuf un instant : réessayé, 3 s environ.
static func _name(work: Dictionary, wanted: String) -> String:
	var number := 1
	for time in range(100):
		if stopping:
			return STOPPED
		var to := wanted if number == 1 else "%s (%d)" % [wanted, number]
		if DirAccess.dir_exists_absolute(to) or FileAccess.file_exists(to):
			number += 1
			continue
		if DirAccess.rename_absolute(work.draft, to) == OK:
			work.path = to
			return ""
		OS.delay_msec(30)
	return NOT_NAMED

# Ceux d'un programme arrêté en route : plus de 10 minutes, et plus personne dedans.
# home : celui des sauvegardes, ou celui des instances (repair_elsewhere.gd).
static func clean_drafts(home := folder()) -> void:
	if home.is_empty() or Instances._is_link(home):
		return
	for name: String in Folders.names_in(home):
		var path := home.path_join(name)
		if not name.begins_with(DRAFT) or Instances._is_link(path):
			continue
		var last := FileAccess.get_modified_time(path)
		for file: String in Folders.names_in(path, true) + Folders.names_in(path):
			last = maxi(last, FileAccess.get_modified_time(path.path_join(file)))
		if last > 0 and Time.get_unix_time_from_system() - last > DRAFT_AGE and not Files.held(path, HOLD):
			_erase(path)

# Dans un fil. Une sauvegarde finie, choisie par le joueur dans « Stockage », qui a confirmé. Elle redevient d'abord un brouillon : arrêtée au milieu, elle ne ressemble
# plus jamais à une bonne, et clean_drafts finit. Faux (last_error) : rien n'a changé, ou il en reste un morceau.
static func remove(path: String) -> bool:
	last_error = ""
	if Instances.bureau_too_new():
		last_error = Instances.BUREAU_TOO_NEW
	elif not _turn.try_lock():
		last_error = BUSY
	else:
		if not _remove(path):
			last_error = NOT_REMOVED % path.get_file()
		_turn.unlock()
	return last_error.is_empty()

static func _remove(path: String) -> bool:
	if not made().any(func(each: Dictionary) -> bool: return each.path == path) or Instances._is_link(folder()):
		return false
	var draft := ""
	for number in range(1, 100):
		draft = folder().path_join("%s%d-%d" % [DRAFT, OS.get_process_id(), number])
		if not DirAccess.dir_exists_absolute(draft):
			break
	if DirAccess.rename_absolute(path, draft) != OK:
		return false
	_erase(draft)
	return not DirAccess.dir_exists_absolute(draft)

# Seulement un brouillon, ou ce qu'il contient ; d'un lien, le lien seul. Toute autre adresse est refusée (vide : la racine du projet).
static func _erase(path: String) -> void:
	if _may_erase(path):
		_erase_in(path)

static func _may_erase(path: String) -> bool:
	if folder().is_empty() or path != path.simplify_path():
		return false
	return [folder(), Instances.root].any(func(home: String) -> bool:
		if not home.is_absolute_path() or not path.begins_with(home.path_join(DRAFT)) or Instances._is_link(home):
			return false
		var top := home.path_join(path.trim_prefix(home + "/").get_slice("/", 0))
		return top != home.path_join(DRAFT) and not Instances._is_link(top))

static func _erase_in(path: String) -> void:
	if DirAccess.dir_exists_absolute(path) and not Instances._is_link(path):
		for name: String in Folders.names_in(path, true):
			DirAccess.remove_absolute(path.path_join(name))
		for name: String in Folders.names_in(path):
			_erase_in(path.path_join(name))
	if DirAccess.dir_exists_absolute(path) or FileAccess.file_exists(path) or Instances._is_link(path):
		DirAccess.remove_absolute(path)

# --- Textes ---

static func _write_readme(path: String, note: Dictionary) -> bool:
	var day: PackedStringArray = note.date.left(10).split("-")
	var there := func(place: String) -> String: return place.trim_prefix(Instances.common.get_base_dir() + "/").replace("/", "\\")
	var others := []
	if DirAccess.dir_exists_absolute(path.get_base_dir().path_join(OTHERS_PART)):
		others = ["- %s : celles qui étaient encore dans un autre dossier (%s)." % [OTHERS_PART, there.call(Instances.other_root())]]
	if DirAccess.dir_exists_absolute(path.get_base_dir().path_join(FOUND_PART)):
		others.append("- %s : ce que des versions d'avant avaient mis de côté (%s)." % [FOUND_PART, Instances.OLD_ASIDE.replace("/", "\\")])
	var lines := ["Sauvegarde d'OrbMeka du %s.%s.%s à %s h %s, faite avec la version du jeu %s." % [day[2], day[1], day[0], note.date.substr(11, 2), note.date.substr(14, 2), note.version], "",
		"Dedans :",
		"- OrbMeka : les mondes et les réglages des anciennes versions du jeu (0.1.3.5 et avant) ;",
		"- instances : « Mon jeu » et tes autres instances ;",
		"- bureau : les réglages du bureau et de ses applications."] + others + [
		"Les versions du jeu et le programme OrbMeka Bureau n'y sont pas : ils se retéléchargent.", "",
		"Le plus simple : dans OrbMeka, « Réparer », puis « Un autre dossier » : il sait reprendre toute cette sauvegarde.", "",
		"Pour remettre quelque chose toi-même :",
		"1. Ferme toutes les fenêtres d'OrbMeka.",
		"2. Dans l'explorateur, ouvre %APPDATA%\\Godot\\app_userdata (colle cette adresse en haut de la fenêtre).",
		"   Leurs places là-bas : OrbMeka ; %s pour « instances » ; %s pour « bureau »." % [there.call(Instances.root), Instances.BUREAU],
		"3. Copie seulement ce que tu veux, à la même place. Par exemple un monde : son dossier, dans « mondes ».",
		"   Ce monde y est encore ? Donne d'abord un autre nom au dossier qui est là-bas (« Lac » devient « Lac récent »), puis copie celui d'ici : tu auras les deux.",
		"   N'accepte jamais de remplacer ses fichiers : les deux mondes se mélangeraient, et ce que tu as fait depuis serait perdu.",
		"4. Il n'est pas dans la liste du jeu ? « Réparer », sur le bureau, l'y remet.", "",
		"Ne remplace jamais tout d'un coup : garde d'abord une copie de ce qu'il y a maintenant."]
	if not note.adresses_longues.is_empty():
		lines += ["", "Dans « %s » : ce que Windows ne laissait pas à sa place ici, car son adresse était trop longue." % ASIDE, "Pour remettre un numéro, copie-le là-bas à sa place, puis donne-lui le dernier nom de sa ligne :"]
		for number: String in note.adresses_longues:
			lines.append("- %s : %s" % [number, note.adresses_longues[number].replace("/", "\\")])
	if not note.liens.is_empty():
		lines += ["", "Pas dans cette sauvegarde, car ce sont des liens vers un autre endroit :"] + note.liens.map(func(place: String) -> String: return "- " + place)
	var text := "\r\n".join(lines) + "\r\n"
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	return FileAccess.get_file_as_bytes(path) == text.to_utf8_buffer()

# « instances/Mon jeu/mondes/Lac » : « Mon jeu › mondes › Lac » ; une longue adresse perd son milieu.
static func _where(place: String) -> String:
	var parts := Array(place.split("/"))
	if parts.size() > 1 and parts[0] in [INSTANCES_PART, OTHERS_PART]:
		parts.remove_at(0)
	elif parts[0] == OLD_PART:
		parts[0] = Instances.MAIN
	elif parts[0] == SETTINGS_PART:
		parts[0] = "Paramètres du bureau"
	elif parts[0] == FOUND_PART:
		parts[0] = Instances.OLD_ASIDE.get_file()
	var text := " › ".join(parts)
	return text if text.length() <= 120 else text.left(60) + "…" + text.right(55)

static func _place(bytes: int) -> int:
	return ceili(bytes / float(BLOCK)) * BLOCK

static func _size_text(bytes: int) -> String:
	return "%d Mo" % ceili(bytes / 1048576.0) if bytes < 1073741824 else ("%.1f Go" % (bytes / 1073741824.0)).replace(".", ",")

# Sur le disque de ce dossier, ou du plus proche au-dessus s'il n'est pas encore fait ; -1 : on ne sait pas.
static func _space(place: String) -> int:
	if free_space.is_valid():
		return free_space.call()
	var path := place
	while not DirAccess.dir_exists_absolute(path) and path != path.get_base_dir():
		path = path.get_base_dir()
	var dir := DirAccess.open(path)
	return -1 if dir == null else dir.get_space_left()
