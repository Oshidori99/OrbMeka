extends RefCounted
# Les versions d'OrbMeka Bureau (0.1.3.9, #237, demande de l'utilisateur) : en changer dès la 0.1, vers une plus récente ou une plus ancienne, et toujours pouvoir
# revenir à la plus récente, même sans Internet. Une seule version pour le bureau et ses applications.
# - OrbMeka-bureau/programme/OrbMeka-Bureau.exe, la place fixe : la plus récente qui s'est déjà ouverte sur ce PC ; les raccourcis la visent ;
# - versions/<version>/OrbMeka-Bureau.exe : chacune, en entier ; place.json : laquelle est à la place fixe ; choix.json : celle choisie, plus ancienne ;
# - essai.json : la version qu'on vient d'ouvrir, tant qu'elle ne s'est pas rangée (settle), et celles qui ne se sont pas ouvertes (_failed) ;
# - passe-<programme>.txt : une version s'ouvre, ou laisse sa place à une autre (take_turn) ;
# - versions-publiees.json : ce que GitHub a répondu la dernière fois, avec les notes, pour les lire sans Internet.
# Ces noms ne changent plus : une version plus récente doit pouvoir laisser sa place à la 0.1, et l'inverse.
# N'importe quel OrbMeka-Bureau.exe ouvre la plus récente de ce PC, sans rien demander (0.1.3.11, #496, demande de l'utilisateur), ou la dernière utilisée (OPENING).
# Jamais de boucle : une version ouverte par une autre (Desk.PASSED), ou qui revient après une partie, s'ouvre toujours elle-même (desk_door.gd).
# Une nouvelle version ne prend la place fixe qu'elle-même, une fois ouverte (settle) : celle qui ne s'ouvre pas ne remplace jamais celle qui marche.
# Sans interface : le jeu s'en sert aussi, pour télécharger OrbMeka Bureau la première fois. La page : desk_versions_page.gd.
const Desk = preload("res://scripts/launcher/desk.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Files = preload("res://scripts/launcher/safe_files.gd")
const Zip = preload("res://scripts/launcher/zip_files.gd")
const HISTORY := "res://docs/BUREAU-HISTORIQUE.txt"
# Les essais mettent la leur : leurs fausses versions ont des numéros qui finissent par exister.
static var own_notes := HISTORY
const RAW_HISTORY := "https://raw.githubusercontent.com/%s/main/docs/BUREAU-HISTORIQUE.txt"
# Dans n'importe quelle Release, quel que soit son tag (.github/workflows/build.yml).
const PUBLISHED := "^OrbMeka-Bureau-(\\d+(?:\\.\\d+){1,5})\\.zip$"
const FROM := "https://github.com/" + Launcher.REPO + "/releases/download/"
const ZIP_NAME := "OrbMeka-Bureau-%s.zip"
# 100 Releases par page ; bien plus qu'il n'y en aura.
const PAGES := 60
# GitHub répond 60 fois par heure à un PC sans compte : une réponse de moins de 10 minutes suffit.
const FRESH := 600.0
const VERSIONS := "versions"
const CHOICE := "choix.json"
const PLACED := "place.json"
const TRIED := "essai.json"
const KEPT := "versions-publiees.json"
const DRAFT := "-en-cours"
const DOWNLOADING := "telechargement"
# Une version s'ouvre, ou laisse sa place à une autre : une seule à la fois (take_turn). Ne change plus non plus.
const PASSES := "passe"
const BESIDE := ".tmp"
const OLD := ".ancien-"
# Le premier départ d'un programme tout neuf est lent (un antivirus le lit en entier, sur un vieux disque) : tant qu'il tourne, il a ce temps pour se montrer.
# Arrêté, c'est vu tout de suite.
static var wait_ms := 90000

const NAME := "OrbMeka Bureau %s"
const NO_INTERNET := "Pas d'Internet, ou GitHub ne répond pas."
const TOO_MANY := "GitHub demande d'attendre un peu : réessaie dans une heure."
const NOT_THERE := NAME + " n'est pas sur GitHub."
const NO_PRINT := NAME + " ne peut pas être vérifié : GitHub ne donne pas son empreinte."
const CHANGED := "Fichier téléchargé abîmé ou modifié (empreinte différente) : " + NAME + " n'est pas installé."
const BROKEN := "Fichier téléchargé abîmé : " + NAME + " n'est pas installé."
const CUT := "Téléchargement coupé en route : la connexion s'est arrêtée."
const TWICE := NAME + " se télécharge déjà dans une autre fenêtre d'OrbMeka."
const NO_ROOM := "Plus assez de place sur le disque pour " + NAME + "."
const NOT_WRITTEN := "Impossible d'écrire dans « " + Desk.PLACE + " » : %s"
# Après une partie, sans question à poser (desk_guard.gd) : cette version-ci revient, même s'il y en a une plus récente. Avec une question, « --retour » le dit déjà.
const AFTER_GAME := "--apres-partie"
# « Version à l'ouverture d'OrbMeka Bureau », dans bureau.json (desk_options.gd). Absent, illisible ou autre chose : la plus récente. Les 0.1 et 0.2 gardent cette clé.
const OPENING := "version_a_l_ouverture"
const OPEN_NEWEST := "plus_recente"
const OPEN_LAST := "derniere_utilisee"
const SETTINGS := "bureau.json"
# Une version qui ne s'est pas ouverte n'est plus essayée toute seule avant un jour : l'antivirus a peut-être fini, ou le PC s'était éteint au mauvais moment.
const AGAIN := 86400.0
const DID_NOT_OPEN := NAME + " ne s'est pas ouvert : voici la plus récente."
const STAYED := NAME + " ne s'est pas ouvert : tu es dans la %s."
const GONE := NAME + " n'est plus sur ce PC : voici la plus récente."

# --- Où, et ce qu'il y a sur ce PC ---

# Ce programme, et sa version ; les essais en donnent de faux.
static var program_path := OS.get_executable_path()
static var mine := Desk.VERSION
# À dire au joueur à l'ouverture (door, go_through) ; "" : rien.
static var news := ""
static var last_error := ""

# Le dossier où sont OrbMeka et OrbMeka-bureau.
static func data() -> String:
	if Instances.on():
		return Instances.common.get_base_dir()
	# Tout au début du bureau, avant Instances.begin. Ouvert avec les données d'une instance : à lui de se relancer au bon endroit.
	var home := (Desk.given(Desk.SANDBOX) if Desk.asked(Desk.SANDBOX) else OS.get_environment("APPDATA")).replace("\\", "/")
	var place := home.path_join(Instances.TAIL)
	return place.get_base_dir() if home.is_absolute_path() and Instances._home_around(place).is_empty() else ""

# "" : pas de dossier, donc rien à lire ni à écrire.
static func folder() -> String:
	return "" if data().is_empty() else data().path_join(Desk.PLACE)

# Le programme à la place fixe, qu'il y soit ou non.
static func place() -> String:
	return "" if folder().is_empty() else folder().path_join(Desk.PROGRAM)

static func _home_of(version: String) -> String:
	return folder().path_join(VERSIONS).path_join(version) if Launcher.valid_version(version) and not folder().is_empty() else ""

# Celui de cette version ; "" : elle n'est pas sur ce PC.
static func program(version: String) -> String:
	var path := _home_of(version)
	return path.path_join(Desk.PROGRAM) if not path.is_empty() and FileAccess.file_exists(path.path_join(Desk.PROGRAM)) else ""

static func installed() -> Array:
	var path := "" if folder().is_empty() else folder().path_join(VERSIONS)
	if path.is_empty() or not DirAccess.dir_exists_absolute(path):
		return []
	return _newest_first(Array(DirAccess.get_directories_at(path)).filter(func(name: String) -> bool: return not program(name).is_empty()))

# Nombre par nombre : la 0.10 avant la 0.9.
static func _newest_first(list: Array) -> Array:
	list.sort_custom(func(a: String, b: String) -> bool: return Launcher.older(b, a))
	return list

# La version à la place fixe ; "" : aucune, ou on ne sait pas laquelle.
static func placed() -> String:
	if place().is_empty() or not FileAccess.file_exists(place()):
		return ""
	if _at_place():
		return mine
	var version := str(Folders.read(folder().path_join(PLACED)).get("version", ""))
	return version if Launcher.valid_version(version) else ""

# La plus récente de ce PC ; "" : aucune.
static func newest() -> String:
	var all := installed()
	if not placed().is_empty():
		all = _newest_first(all + [placed()])
	return "" if all.is_empty() else all[0]

# Une version plus récente que ce programme, sur ce PC : d'abord celle de la place fixe, qui s'est déjà ouverte. "" : aucune.
static func newer() -> String:
	for version: String in [placed(), newest()]:
		if not version.is_empty() and Launcher.older(mine, version):
			return version
	return ""

# Avant Instances.begin : les dossiers sont rangés par une version plus récente, autrement (Instances.bureau_too_new). Seulement lu.
static func arranged_newer() -> bool:
	if data().is_empty():
		return false
	var before := Folders.still
	Folders.still = true
	var note := Folders.read(data().path_join(Instances.BUREAU).path_join(Instances.BUREAU_NOTE))
	Folders.still = before
	return Instances._layout_in(note, Instances.BUREAU_KEY) > Instances.BUREAU_LAYOUT

static func _at_place() -> bool:
	return not place().is_empty() and _plain(program_path) == _plain(place())

static func _plain(path: String) -> String:
	return path.replace("\\", "/").simplify_path().to_lower()

static func size_of(version: String) -> int:
	return maxi(FileAccess.get_size(program(version)), 0) if not program(version).is_empty() else 0

# Jamais celle qui est ouverte, ni la plus récente : on doit toujours pouvoir y revenir sans Internet. Sauf si elle ne s'ouvre pas : la retélécharger la répare.
static func can_remove(version: String) -> bool:
	return not program(version).is_empty() and not version in [mine, placed()] and (version != newest() or _failed(version))

static func remove(version: String) -> bool:
	if not can_remove(version):
		return false
	# D'abord un autre nom : Windows le refuse si elle est encore ouverte, et rien n'a bougé.
	var aside := _home_of(version) + DRAFT
	if not Launcher._clear(aside) or DirAccess.rename_absolute(_home_of(version), aside) != OK:
		return false
	if chosen() == version:
		choose("")
	_clear_try(version)
	Launcher._clear(aside)
	return true

# --- La version choisie ---

static func chosen() -> String:
	var version := "" if folder().is_empty() else str(Folders.read(folder().path_join(CHOICE)).get("version", ""))
	return version if Launcher.valid_version(version) else ""

# "", ou celle de la place fixe : la plus récente, et celles qui viendront.
static func choose(version: String) -> bool:
	if folder().is_empty():
		return false
	if not version.is_empty() and version != placed():
		return not program(version).is_empty() and Folders.write(folder().path_join(CHOICE), {"version": version})
	return _forget(CHOICE)

static func _forget(name: String) -> bool:
	var path := folder().path_join(name)
	# L'autre aussi : resté seul, il compterait (world_folders.gd : read).
	return [path + BESIDE, path].all(func(file: String) -> bool: return Launcher._retry(func() -> bool: return not FileAccess.file_exists(file) or DirAccess.remove_absolute(file) == OK))

# --- Ouvrir une version ---

# Options du moteur, pour les essais ; et ce qui lance un programme : ils mettent le leur.
static var engine := []
static var launch := run

static func run(path: String, words: Array) -> int:
	return Instances.run_desk(path, words, engine)

# Lance cette version ("" : celle de la place fixe) avec ces mots, et rend son numéro, ou -1. Windows refuse un fichier abîmé : la même version est souvent aussi
# à l'autre endroit.
static func open(version: String, words := []) -> int:
	var paths := [program(version)]
	if version in ["", placed()]:
		paths.append(place())
	if version.is_empty():
		paths.append(program(newest()))
	for path: String in paths:
		var pid: int = launch.call(path, words) if not path.is_empty() and FileAccess.file_exists(path) else -1
		if pid > 0:
			return pid
	return -1

# Le programme lancé (son numéro, et depuis quand) : 1, il est là ; 0, pas encore ; -1, il ne viendra pas. Il pose son signe avant d'écrire quoi que ce soit :
# arrêté ici, il n'avait encore rien fait.
static func arrived(pid: int, since: int) -> int:
	if pid <= 0:
		return -1
	# D'abord held : il efface les signes laissés par des programmes arrêtés.
	if Files.held(folder(), Instances.DESK_SIGN) and FileAccess.file_exists(folder().path_join("%s-%d.txt" % [Instances.DESK_SIGN, pid])):
		return 1
	if not OS.is_process_running(pid):
		return -1
	if Time.get_ticks_msec() - since < wait_ms:
		return 0
	OS.kill(pid)
	return -1

# À attendre (await). Vrai : elle est ouverte, ce programme n'a plus qu'à s'arrêter. say : à dire au joueur par elle. Il a déjà rendu son signe (Instances.leave_desk) : un seul bureau à la fois.
static func pass_on(version: String, words: Array, tree: SceneTree, say := "") -> bool:
	# Enlevé par settle : encore là au départ suivant, elle s'est arrêtée juste après son signe (door).
	var tries := _tries()
	tries[version] = Time.get_unix_time_from_system()
	_note_tries(version, tries, say)
	# La page et la porte la tiennent déjà.
	var alone := _turn == null and take_turn()
	OS.set_environment(Desk.PASSED, str(OS.get_process_id()))
	# Vide : cette version ne fait que passer, celui qu'elle a reçu (Desk.ENTERED) suit tout seul.
	var entered: String = Instances.Players.entered
	if not entered.is_empty():
		OS.set_environment(Desk.ENTERED, entered)
	var pid := open(version, words)
	OS.unset_environment(Desk.PASSED)
	if not entered.is_empty():
		OS.unset_environment(Desk.ENTERED)
	var start := Time.get_ticks_msec()
	var here := arrived(pid, start)
	while here == 0:
		await tree.create_timer(0.05).timeout
		here = arrived(pid, start)
	if here != 1:
		_missed[version] = true
		# Le gardien ou un autre bureau tenait la place : elle n'y est pour rien, et reviendra au prochain départ.
		if Files.held(folder(), Instances.DESK_SIGN):
			tries.erase(version)
		_note_tries("", tries)
	if alone:
		leave_turn()
	return here == 1

# --- Celles qui ne se sont pas ouvertes ---

# essai.json : {"version": celle qui s'ouvre, "" si on sait ce que ça a donné ; "ratees": {version: quand} ; "dire": la phrase pour celle qui s'ouvre}. Les 0.1 et 0.2 n'y
# lisent et n'y écrivent que « version », et l'effacent en se rangeant : au pire, un essai de plus.
# Celles d'ici aussi, même si rien n'a pu s'écrire : jamais deux fois dans le même départ.
static var _missed := {}

static func _tries() -> Dictionary:
	var note := {} if folder().is_empty() else Folders.read(folder().path_join(TRIED))
	var now := Time.get_unix_time_from_system()
	var found: Variant = note.get("ratees")
	var result := {}
	for version: String in found if found is Dictionary else {}:
		if Launcher.valid_version(version) and found[version] is float and now - found[version] >= 0.0 and now - found[version] < AGAIN:
			result[version] = found[version]
	var last := str(note.get("version", ""))
	if Launcher.valid_version(last) and not result.has(last):
		result[last] = now
	return result

static func _note_tries(opening: String, tries: Dictionary, say := "") -> void:
	if folder().is_empty() or not DirAccess.dir_exists_absolute(folder()):
		return
	if tries.is_empty():
		_forget(TRIED)
		return
	var note := {"version": opening, "ratees": tries}
	if not say.is_empty():
		note["dire"] = say
	Folders.write(folder().path_join(TRIED), note)

static func _failed(version: String) -> bool:
	return _missed.has(version) or _tries().has(version)

# Elle s'est ouverte pour de bon, ou elle n'est plus là.
static func _clear_try(version: String) -> void:
	_missed.erase(version)
	if folder().is_empty() or not FileAccess.file_exists(folder().path_join(TRIED)):
		return
	var tries := _tries()
	tries.erase(version)
	var last := str(Folders.read(folder().path_join(TRIED)).get("version", ""))
	_note_tries("" if last == version else last, tries)

# --- Une seule porte ---

# Entre le moment où une version rend son signe et celui où l'autre pose le sien, un deuxième clic trouvait la place libre, et prenait celle de la version qui
# arrive. Chacun tient donc ce signe-là pour regarder, puis s'ouvrir ou en ouvrir une autre. Un programme arrêté net ne tient plus rien.
static var _turn: FileAccess

# Faux : un autre est à la porte. Réessayer ; jamais toujours au même rythme que lui (deux programmes ouverts ensemble).
static func take_turn() -> bool:
	# Pas encore de dossier : aucune version à qui laisser la place, et rien à créer avant Instances.begin.
	if _turn != null or folder().is_empty() or not DirAccess.dir_exists_absolute(folder()):
		return true
	if Files.held(folder(), PASSES):
		return false
	_turn = Files.hold(folder(), PASSES)
	if not Files.held(folder(), PASSES):
		return true
	leave_turn()
	return false

static func leave_turn() -> void:
	Files.release(_turn)
	_turn = null

# Lancé par un programme (son numéro, Desk.PASSED) qui lui tient la porte : ne pas l'attendre. Faux s'il ne la tient pas vraiment : un numéro resté d'avant.
static func let_in(number: String) -> bool:
	return number.is_valid_int() and int(number) != OS.get_process_id() and not folder().is_empty() \
		and Files.held(folder(), PASSES) and FileAccess.file_exists(folder().path_join("%s-%s.txt" % [PASSES, number]))

# --- La porte : quelle version ouvrir ---

# Lu avant Instances.begin (desk_door.gd) : ni les réglages du bureau, ni rien à écrire.
static func opens_last() -> bool:
	if data().is_empty():
		return false
	var before := Folders.still
	Folders.still = true
	var kept := Folders.read(data().path_join(Instances.BUREAU).path_join(Instances.OWN_FOLDERS.start).path_join(SETTINGS))
	Folders.still = before
	return str(kept.get(OPENING, "")) == OPEN_LAST

# Quelle autre version ouvrir ; "" : ce programme-ci. Un choix qui ne vaut plus est effacé ; une version qui ne s'est pas ouverte est passée, et _lost le retient.
static func door() -> String:
	# Un bureau déjà ouvert, ou des dossiers rangés par une version plus récente : c'est à ce programme-ci de le dire (Instances.begin).
	if folder().is_empty() or Desk.asked(Desk.GUARD) or Files.held(folder(), Instances.DESK_SIGN) or arranged_newer():
		return ""
	var back := Desk.asked(Desk.BACK) or Desk.asked(AFTER_GAME)
	if back and not _at_place():
		return ""
	var top := newest()
	# Plus récent que tout ce qu'il y a ici : il s'ouvre, puis se range (settle).
	if top.is_empty() or Launcher.older(top, mine):
		return ""
	if Desk.asked(Desk.NEWEST) or not (back or opens_last()):
		choose("")
	var wanted := chosen()
	if wanted == mine:
		return ""
	if not wanted.is_empty():
		var gone := program(wanted).is_empty()
		if not gone and not _failed(wanted):
			return "" if _mends() else wanted
		choose("")
		_lose(wanted, gone)
	# Après une partie : jamais une plus récente, seulement téléchargée.
	if back:
		return ""
	for version: String in _newest_first(installed() + [placed()]):
		if not Launcher.older(mine, version):
			break
		if not _failed(version):
			return version
		_lose(version)
		# Ouvert ailleurs qu'à la place fixe, ce fichier-ci marche : il suffit.
		if not _at_place():
			break
	return ""

# Ce fichier, venu d'ailleurs, est la plus récente, dont la copie rangée ici est abîmée : il s'ouvre, et la répare (settle).
static func _mends() -> bool:
	if _plain(program_path).begins_with(_plain(folder()) + "/") or mine != newest():
		return false
	return (not program(mine).is_empty() and _damaged(program(mine))) or (placed() == mine and _damaged(place()))

# La version voulue qui manque, à dire une fois, et si elle n'est plus là.
static var _lost := ""
static var _lost_gone := false

static func _lose(version: String, gone := false) -> void:
	if not gone:
		var note := Folders.read(folder().path_join(TRIED))
		# Déjà dit à un autre départ.
		if not _missed.has(version) and str(note.get("version", "")) != version:
			return
		_note_tries("", _tries())
	_lost = version
	_lost_gone = gone

static func _phrase(opened: String) -> String:
	if _lost.is_empty():
		return ""
	if _lost_gone or not Launcher.older(opened, newest()):
		return (GONE if _lost_gone else DID_NOT_OPEN) % _lost
	return STAYED % [_lost, opened]

# Au tout début du bureau, avant Instances.begin ; à attendre (await), en tenant la porte. Vrai : une autre version est ouverte, s'arrêter. Faux : continuer ; news dit
# pourquoi, si la version voulue ne s'est pas ouverte. sent : ouvert par une autre version ; il n'en ouvre jamais une autre.
static func go_through(tree: SceneTree, sent := false) -> bool:
	news = ""
	_lost = ""
	if sent:
		if Desk.asked(Desk.NEWEST):
			choose("")
		news = "" if folder().is_empty() else str(Folders.read(folder().path_join(TRIED)).get("dire", ""))
		return false
	while true:
		var other := door()
		news = _phrase(mine if other.is_empty() else other)
		if other.is_empty():
			return false
		# Ratée, elle est notée : la prochaine fois, la porte en donne une autre, ou celle-ci.
		if await pass_on(other, Array(Desk.words), tree, news):
			return true
	return false

# --- Se ranger ---

# Dans un fil, une fois le bureau ouvert pour de bon. Il se copie dans versions/ (il pourra être repris), et à la place fixe s'il est le plus récent. "", ou
# pourquoi pas : tout marche quand même, de là où il est.
static func settle() -> String:
	# Jamais le programme de Godot, ni celui du jeu.
	if program_path == OS.get_executable_path() and not OS.has_feature(Desk.MARK):
		return ""
	# Rangé par une version plus récente, autrement : ne rien écrire.
	if not Instances.on() or Instances.bureau_too_new():
		return ""
	_clear_try(mine)
	_sweep()
	var why := _keep_mine() if program(mine).is_empty() or _damaged(program(mine)) else ""
	var there := placed()
	if _at_place():
		_note_place(mine)
		return why
	if FileAccess.file_exists(place()):
		if there == mine:
			# Un ancien choix reste : la version, elle, ne change pas.
			var wrong_copy := _take_place() if _damaged(place()) else ""
			return why if wrong_copy.is_empty() else wrong_copy
		# On ne sait pas laquelle c'est : seulement si celle-ci est la plus récente de toutes.
		if Launcher.older(mine, there if not there.is_empty() else newest()):
			return why
	var wrong := _take_place()
	if wrong.is_empty():
		_note_place(mine)
		# Ouverte exprès : un ancien choix ne la cache pas au prochain départ.
		choose("")
		return why
	# L'ancienne y est encore : elle ouvrira celle-ci, qui réessaiera.
	if FileAccess.file_exists(place()):
		choose(mine)
	return wrong

static func _note_place(version: String) -> void:
	var path := folder().path_join(PLACED)
	if str(Folders.read(path).get("version", "")) != version:
		Folders.write(path, {"version": version})

# Ce qu'un départ d'avant a laissé : l'ancien programme, que Windows ne laissait pas effacer tant qu'il tournait, et des copies pas finies.
static func _sweep() -> void:
	for file: String in Folders.names_in(folder(), true):
		# Sans regarder les majuscules : pendant qu'un programme s'efface, Windows peut le montrer en « ORBMEKA-BUREAU.EXE.ANCIEN-1.tmp ».
		if file == Desk.PROGRAM + BESIDE or file.to_lower().begins_with((Desk.PROGRAM + OLD).to_lower()):
			DirAccess.remove_absolute(folder().path_join(file))
	for name: String in Folders.names_in(folder().path_join(VERSIONS)):
		var path := folder().path_join(VERSIONS).path_join(name)
		if name.ends_with(DRAFT) and Launcher.valid_version(name.trim_suffix(DRAFT)) and not Files.held(path, DOWNLOADING):
			Launcher._remove_tree(path)

static func _keep_mine() -> String:
	var draft := _home_of(mine) + DRAFT
	# Le jeu est en train de la télécharger.
	if Files.held(draft, DOWNLOADING):
		return ""
	var why := _copy(draft.path_join(Desk.PROGRAM))
	if why.is_empty() and not (Launcher._clear(_home_of(mine)) and Launcher._retry(func() -> bool: return DirAccess.rename_absolute(draft, _home_of(mine)) == OK)):
		why = NOT_WRITTEN % Files.why_not(folder())
	Launcher._clear(draft)
	return why

# À côté, puis deux changements de nom. Windows laisse renommer un programme ouvert, pas l'effacer : ce sera au départ suivant (_sweep).
static func _take_place() -> String:
	var beside := place() + BESIDE
	var why := _copy(beside)
	if not why.is_empty():
		return why
	var old := ""
	if FileAccess.file_exists(place()):
		var number := 1
		while FileAccess.file_exists(place() + OLD + str(number)):
			number += 1
		old = place() + OLD + str(number)
		if not Launcher._retry(func() -> bool: return DirAccess.rename_absolute(place(), old) == OK):
			DirAccess.remove_absolute(beside)
			return NOT_WRITTEN % "un autre programme se sert d'%s." % Desk.PROGRAM
	if Launcher._retry(func() -> bool: return DirAccess.rename_absolute(beside, place()) == OK):
		if not old.is_empty():
			DirAccess.remove_absolute(old)
		return ""
	if not old.is_empty():
		Launcher._retry(func() -> bool: return DirAccess.rename_absolute(old, place()) == OK)
	DirAccess.remove_absolute(beside)
	return NOT_WRITTEN % Files.why_not(folder())

# Le même numéro, mais pas les mêmes octets que ce programme, qui, lui, s'est ouvert : abîmé. Ouvert depuis la place fixe, rien n'est relu : ce serait à chaque départ.
static func _damaged(path: String) -> bool:
	if _at_place() or _plain(path) == _plain(program_path):
		return false
	return FileAccess.get_size(path) != FileAccess.get_size(program_path) or FileAccess.get_md5(path) != FileAccess.get_md5(program_path)

# Ce programme, copié là et comparé.
static func _copy(to: String) -> String:
	var size := FileAccess.get_size(program_path)
	if size <= 0 or not Files.make_dirs(to.get_base_dir()):
		return NOT_WRITTEN % Files.why_not(folder())
	if Files.full(folder(), size):
		return NO_ROOM % mine
	if DirAccess.copy_absolute(program_path, to) == OK and FileAccess.get_size(to) == size and FileAccess.get_md5(to) == FileAccess.get_md5(program_path):
		return ""
	DirAccess.remove_absolute(to)
	return NOT_WRITTEN % Files.why_not(folder(), size)

# --- Les versions publiées ---

# De la plus récente à la plus ancienne : {"version", "name": son titre, "size": octets à télécharger, "on_pc"}. Celles de ce PC y sont toujours, publiées ou non.
var versions: Array = []
# Les notes de chacune, comme launcher.gd : {version: {"title", "points", "more"}}.
var entries: Dictionary = {}
# Les essais mettent les leurs : demander une adresse ({"code", "body"}), et mettre un zip sur le disque (_download).
var ask := _answer
var fetch := _download
# {version: {"url", "size", "digest"}}, et quand GitHub l'a dit (0 : jamais, ou à redemander).
var _published := {}
var _read_at := 0.0

func _init() -> void:
	var kept := {} if folder().is_empty() else Folders.read(folder().path_join(KEPT))
	var list: Variant = kept.get("versions")
	for version: Variant in list if list is Dictionary else {}:
		_add(_published, str(version), list[version])
	if kept.get("lu") is float:
		_read_at = kept.lu
	_read_notes(str(kept.get("notes", "")))
	renew()

# Lu sur Internet ou sur le disque : seulement ce qui a la bonne forme, et l'adresse d'une Release du projet.
static func _add(found: Dictionary, version: String, about: Variant) -> void:
	if not Launcher.valid_version(version) or found.has(version) or not about is Dictionary or not str(about.get("url", "")).begins_with(FROM):
		return
	var size: Variant = about.get("size", 0)
	found[version] = {"url": str(about.url), "size": maxi(int(size), 0) if size is float or size is int else 0, "digest": str(about.get("digest", ""))}

# Les textes de GitHub, complétés et corrigés par ceux de ce programme (absents du jeu).
func _read_notes(online: String) -> void:
	entries = Launcher.merged_entries(online, FileAccess.get_file_as_string(own_notes) if FileAccess.file_exists(own_notes) else "")

# La liste, refaite avec ce qu'il y a maintenant sur ce PC.
func renew() -> void:
	var here := installed()
	if not placed().is_empty():
		here.append(placed())
	if Desk.on():
		here.append(mine)
	var all := {}
	for version: String in here + _published.keys():
		all[version] = true
	versions = _newest_first(all.keys()).map(func(version: String) -> Dictionary:
		return {"version": version, "name": title_of(version), "size": _published.get(version, {}).get("size", 0), "on_pc": version in here})

func entry_of(version: String) -> Dictionary:
	return entries.get(version, {})

# Ces deux-là pour la page des notes (launcher_notes.gd).
func title_of(version: String, _name := "") -> String:
	return str(entry_of(version).get("title", ""))

func notes_of(version: String) -> Array:
	return [] if entry_of(version).is_empty() else [version]

# La plus récente à télécharger ; "" : aucune, ou GitHub n'a jamais répondu.
func latest() -> String:
	return "" if _published.is_empty() else _newest_first(_published.keys())[0]

# Dans un fil. Faux (last_error) : la liste d'avant reste. again : redemander, même si la réponse est toute récente.
func refresh(again := false) -> bool:
	last_error = ""
	cancelled = false
	var age := Time.get_unix_time_from_system() - _read_at
	if not again and age >= 0.0 and age < FRESH:
		renew()
		return true
	var found := {}
	for page in range(1, PAGES + 1):
		var answer: Dictionary = ask.call(Launcher.API_RELEASES % [Launcher.REPO, page])
		var releases: Variant = JSON.parse_string(answer.body.get_string_from_utf8()) if answer.code == 200 else null
		if not releases is Array:
			last_error = TOO_MANY if answer.code in [403, 429] else NO_INTERNET
			renew()
			return false
		read_releases(releases, found)
		if releases.size() < 100:
			break
	var history: Dictionary = ask.call(RAW_HISTORY % Launcher.REPO)
	var kept := {} if folder().is_empty() else Folders.read(folder().path_join(KEPT))
	var notes: String = history.body.get_string_from_utf8() if history.code == 200 else str(kept.get("notes", ""))
	_published = found
	_read_at = Time.get_unix_time_from_system()
	_read_notes(notes)
	renew()
	# Rien n'est gardé là où il n'y a pas encore de bureau : regarder ne crée aucun dossier.
	if not folder().is_empty() and DirAccess.dir_exists_absolute(folder()):
		Folders.write(folder().path_join(KEPT), {"lu": _read_at, "versions": found, "notes": notes})
	return true

# Comme Launcher.http_get, mais cancel l'arrête : fermer le bureau n'attend pas GitHub.
func _answer(url: String) -> Dictionary:
	var answer := Launcher._open(url, is_cancelled)
	var body := PackedByteArray()
	while answer.code != 0:
		var piece := Launcher._next_chunk(answer.client, is_cancelled)
		if piece.is_empty():
			answer.client.close()
			break
		body.append_array(piece)
	return {"code": 0 if cancelled else answer.code, "body": body}

# Une page de Releases, de la plus récente à la plus ancienne : le même numéro publié deux fois, la dernière compte.
static func read_releases(releases: Array, found: Dictionary) -> void:
	var pattern := RegEx.create_from_string(PUBLISHED)
	for release: Variant in releases:
		if not release is Dictionary or not release.get("assets") is Array or release.get("draft") == true:
			continue
		for asset: Variant in release.assets:
			var name := pattern.search(str(asset.get("name", ""))) if asset is Dictionary else null
			if name != null:
				_add(found, name.get_string(1), {"url": asset.get("browser_download_url", ""), "size": asset.get("size", 0), "digest": asset.get("digest", "")})

# --- Télécharger ---

# Lu par la page pendant que le fil travaille, comme dans launcher.gd : "", "download" ou "unpack" ; octets faits, et en tout (0 : inconnu).
var step := ""
var got := 0
var total := 0
var cancelled := false

# Demandé par le joueur : install (ou refresh) s'arrête tout de suite, efface ce qu'il a commencé, et rend faux ; install, sans last_error.
func cancel() -> void:
	cancelled = true

func is_cancelled() -> bool:
	return cancelled

# Dans un fil. Le zip, son empreinte, puis ce qu'il contient, tout dans versions/<version>-en-cours ; ce dossier-là ne compte jamais comme installé.
func install(version: String) -> bool:
	last_error = ""
	cancelled = false
	got = 0
	total = 0
	step = "download"
	var ok := _install(version)
	step = ""
	if cancelled and not ok:
		last_error = ""
	return ok

func _install(version: String) -> bool:
	if not program(version).is_empty():
		return true
	var about: Dictionary = _published.get(version, {})
	if about.is_empty() or folder().is_empty():
		last_error = NOT_THERE % version.left(40)
		return false
	if not about.digest.begins_with("sha256:"):
		last_error = NO_PRINT % version
		return false
	var draft := _home_of(version) + DRAFT
	if Files.held(draft, DOWNLOADING):
		last_error = TWICE % version
		return false
	if not Launcher._clear(draft) or not Files.make_dirs(draft):
		last_error = NOT_WRITTEN % Files.why_not(folder())
		return false
	var sign := Files.hold(draft, DOWNLOADING)
	var zip := draft.path_join(ZIP_NAME % version)
	var ok: bool = fetch.call(version, zip) and _check(version, zip) and _unpack(version, zip) and _publish(version)
	Files.release(sign)
	Launcher._clear(draft)
	return ok

func _download(version: String, zip: String) -> bool:
	var answer := Launcher._open(_published[version].url, is_cancelled)
	if cancelled:
		return false
	if answer.code != 200:
		last_error = NO_INTERNET if answer.code == 0 else (NOT_THERE % version if answer.code == 404 else "GitHub refuse le téléchargement pour le moment (code %d)." % answer.code)
		return false
	var client: HTTPClient = answer.client
	var ok := _receive(version, zip, maxi(client.get_response_body_length(), 0), func() -> PackedByteArray: return Launcher._next_chunk(client, is_cancelled))
	client.close()
	return ok

# Du réseau au disque, morceau par morceau (next ; vide : fini, ou coupé).
func _receive(version: String, zip: String, length: int, next: Callable) -> bool:
	total = length if length > 0 else _published[version].size
	if Files.full(zip.get_base_dir(), total):
		last_error = NO_ROOM % version
		return false
	var file := FileAccess.open(zip, FileAccess.WRITE)
	if file == null:
		last_error = NOT_WRITTEN % Files.why_not(folder())
		return false
	while true:
		var piece: PackedByteArray = next.call()
		if cancelled:
			return false
		if piece.is_empty():
			break
		if not file.store_buffer(piece):
			last_error = NO_ROOM % version
			return false
		got += piece.size()
	file.flush()
	if got == 0 or (total > 0 and got != total):
		last_error = CUT
		return false
	if file.get_length() != got:
		last_error = NO_ROOM % version
		return false
	return true

func _check(version: String, zip: String) -> bool:
	if cancelled:
		return false
	if Launcher.digest_matches(zip, _published[version].digest, is_cancelled):
		return true
	last_error = CHANGED % version
	# Peut-être republiée depuis : la prochaine fois, GitHub est redemandé.
	_read_at = 0.0
	return false

# Dans un dossier à part, à côté du zip : rien d'autre n'y est. Aucun sous-dossier dans ces zips.
func _unpack(version: String, zip: String) -> bool:
	got = 0
	total = 0
	step = "unpack"
	var found := Zip.look(zip)
	var names: Array = found.files.map(func(item: Dictionary) -> String: return item.name)
	if not found.why.is_empty() or not Desk.PROGRAM in names or not found.folders.is_empty() or names.any(func(name: String) -> bool: return name.contains("/")):
		last_error = BROKEN % version
		return false
	if Files.full(zip.get_base_dir(), found.size):
		last_error = NO_ROOM % version
		return false
	var inside := zip.get_basename()
	Files.make_dirs(inside)
	var why := Zip.unpack(zip, inside, func(done: int, all: int) -> void:
		got = done
		total = all
	, is_cancelled)
	if not why.is_empty():
		last_error = NO_ROOM % version if Files.full(zip.get_base_dir(), found.size - got) else BROKEN % version
	return why.is_empty() and not cancelled

# Entière : elle prend son nom, d'un coup.
func _publish(version: String) -> bool:
	var home := _home_of(version)
	var inside := (home + DRAFT).path_join((ZIP_NAME % version).get_basename())
	# Un dossier sans programme : le reste de quelque chose de raté.
	if program(version).is_empty() and not (Launcher._clear(home) and Launcher._retry(func() -> bool: return DirAccess.rename_absolute(inside, home) == OK, is_cancelled)):
		last_error = NOT_WRITTEN % Files.why_not(folder())
		return false
	return true
