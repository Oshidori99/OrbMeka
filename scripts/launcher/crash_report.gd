extends RefCounted
# « Rapport de plantage » (0.1.3.10, #313) : une partie qui s'est arrêtée d'un coup devient un petit texte, gardé sur ce PC, jamais envoyé.
# - Un plantage : le signe d'une partie est resté (scripts/diagnostic/crash_sign.gd) et Windows laisse le renommer, donc son programme n'est plus là. Encore ouvert,
#   dans cette fenêtre ou une autre, Windows refuse. Une version du jeu d'avant SINCE n'a pas de signe : jamais de rapport pour elle.
# - Pas un plantage : le PC éteint, redémarré ou à court de courant. Le journal de Windows le dit (lu sans droits particuliers). Un jeu arrêté depuis le Gestionnaire
#   des tâches n'y laisse rien, et un plantage pas toujours : on ne sait pas lequel des deux, les mots restent donc neutres (« s'est arrêté d'un coup »).
# - Rien de personnel dans le texte : adresses, nom d'utilisateur, nom du PC, noms des mondes et des instances (clean).
# - KEPT rapports au plus ; seuls ces fichiers-là s'effacent.
# Rien du jeu ici : OrbMeka Bureau et son gardien (desk_guard.gd) le chargent.
const Instances = preload("res://scripts/launcher/instances.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Files = preload("res://scripts/launcher/safe_files.gd")
const Sign = preload("res://scripts/diagnostic/crash_sign.gd")
const SINCE := "0.1.3.10"
const KEPT := 10
# Ce que la page montre à côté de chaque rapport, et ceux déjà vus. Perdu ou abîmé : refait d'après les rapports.
const LIST := "rapports.json"
# Les signes déjà lus : une sauvegarde remise en place, ou une instance copiée, peut en ramener un.
const DONE_KEPT := 40
# Un signe plus vieux ne dit plus rien d'utile.
const OLD_DAYS := 30
const LOG_LINES := 80
const LOG_BYTES := 262144
const NOTHING := "…"
const TITLE := "RAPPORT DE PLANTAGE D'ORBMEKA"

# Mis à vrai juste avant de relancer le jeu : la prochaine partie, et elle seule, en réglages légers (launcher.gd : _lightly).
static var light_once := false
# Les essais donnent les leurs : ce que dit Windows (journal, demande) → le texte de wevtutil, et l'heure.
static var ask_windows := Callable()
static var clock := 0

static var _name := RegEx.create_from_string("^rapport-(\\d{4})-(\\d\\d)-(\\d\\d)-(\\d\\d)-(\\d\\d)-(\\d\\d)(?:-\\d+)?\\.txt$")
static var _left := RegEx.create_from_string("^%s-\\d+-\\d+\\.txt$" % Sign.LEFT)

static func folder() -> String:
	return Instances.own_settings("crash")

static func now() -> int:
	return clock if clock > 0 else int(Time.get_unix_time_from_system())

# --- Ce que la page demande ---

# Le dernier plantage que le joueur n'a pas encore vu, dans n'importe quelle instance ; {} : aucun. ended : voir look.
static func waiting(ended := 0) -> Dictionary:
	look(ended)
	for report: Dictionary in all():
		if not report.seen:
			return report
	return {}

# Vu, et ceux d'avant avec lui : un seul écran, même après plusieurs plantages.
static func seen(report: Dictionary) -> void:
	if not _ready():
		return
	var list := _list()
	var changed := false
	for each: Dictionary in all():
		if not each.seen and each.date <= int(report.get("date", 0)):
			list.rapports.get_or_add(each.file, _guessed(each)).vu = true
			changed = true
	if changed:
		_keep(list)

# Ceux des instances d'un autre joueur ne se montrent pas (#271) : ils attendent qu'il soit là. look les écrit tous, et _names cache les noms de tous.
# Le plus récent d'abord : {"file", "path", "date", "version", "instance" (son dossier ; "" : aucune), "known" (elle est encore là), "world", "saved", "seen", "text"}.
static func all() -> Array:
	var result := []
	if not _ready():
		return result
	var list := _list()
	var players := Instances.Players.view()
	for file: String in _reports():
		var path := folder().path_join(file)
		var text := Files.text_of(path)
		var kept: Variant = list.rapports.get(file)
		var note: Dictionary = kept if kept is Dictionary else {}
		var inside := str(note.get("instance", ""))
		var instance := Instances.root.path_join(inside) if not inside.is_empty() else ""
		if not Instances._shown(instance, players):
			continue
		result.append({"file": file, "path": path, "text": text, "date": _whole(note.get("date"), _date_of(file)), "version": str(note.get("version", _line_of(text, VERSION_LINE))),
			"instance": instance, "known": not instance.is_empty() and Instances.is_instance(instance), "world": note.get("monde") == true, "saved": _whole(note.get("enregistre"), 0),
			# La liste a été perdue : seulement s'il vient d'arriver, sinon le bureau s'ouvrirait sur un vieux rapport.
			"seen": note.get("vu", now() - _date_of(file) > 3600) == true})
	return result

# Sur le Web, à regarder seulement.
static func example() -> Array:
	var date := int(Time.get_unix_time_from_system()) - 60
	var facts := {"version": Launcher.current_version(), "carte": "Carte graphique d'exemple", "dessin": "", "memoire": 17179869184, "systeme": "Windows 11", "processeur": "Processeur d'exemple",
		"debut": date - 1500, "vu": date, "ouvert": "un monde en mode Survie", "monde": "exemple", "enregistre": date - 60, "libre": 6442450944}
	return [{"file": "", "path": "", "date": date, "version": facts.version, "instance": "", "known": true, "world": true, "saved": facts.enregistre, "seen": true, "text": _text(facts, "", [])}]

static func _ready() -> bool:
	return Instances.on() and not Instances.waiting and not Instances.bureau_too_new()

# --- Chercher ---

# Chaque partie arrêtée d'un coup devient un rapport. ended : le numéro du jeu qui vient de finir à l'instant ; Windows le tient peut-être encore, lui seul est attendu.
static func look(ended := 0) -> void:
	if not _ready():
		return
	for place: Array in _places():
		for file: String in Folders.names_in(place[0], true):
			var path: String = place[0].path_join(file)
			if _left.search(file) != null:
				_read_sign(path, place[1])
			elif Files.is_sign(file, Sign.NAME):
				var aside := _set_aside(path, Files.TRIES * 4 if ended > 0 and file == "%s-%d.txt" % [Sign.NAME, ended] else 1)
				if not aside.is_empty():
					_read_sign(aside, place[1])

# [[son dossier de signes, l'instance]…]. Dans aucune instance : ici (instances.gd : _sign_game).
static func _places() -> Array:
	var result := [[folder(), ""]]
	for path: String in Instances._all():
		var data := Instances.data_of(path, true)
		if not data.is_empty():
			result.append([data.path_join("launcher"), path])
	return result

# Renommé : plus aucun programme ne le tient, et un seul lecteur l'obtient. "" : le jeu est encore ouvert.
static func _set_aside(path: String, tries: int) -> String:
	var number := path.get_file().trim_prefix(Sign.NAME + "-").trim_suffix(".txt")
	var to := path.get_base_dir().path_join("%s-%s-%d.txt" % [Sign.LEFT, number, FileAccess.get_modified_time(path)])
	for turn in range(tries):
		if DirAccess.rename_absolute(path, to) == OK:
			return to
		if turn < tries - 1:
			OS.delay_msec(Files.PAUSE)
	return ""

# Le signe s'en va une fois son rapport écrit ; sinon, il attend la prochaine fois.
static func _read_sign(path: String, instance: String) -> void:
	var lines := Files.text_of(path).split("\n")
	var facts := _object(lines[0])
	facts.merge(_object(lines[1] if lines.size() > 1 else ""), true)
	var list := _list()
	var id := str(facts.get("partie", ""))
	var last := _whole(facts.get("vu"), 0)
	var useful: bool = not id.is_empty() and last > 0 and facts.get("fini") != true and not id in list.deja and now() - last < OLD_DAYS * 86400
	if useful:
		var windows := _windows(_whole(facts.get("programme"), 0), _whole(facts.get("debut"), last), last)
		if not windows.off and not _write(facts, instance, windows.words, list):
			return
	DirAccess.remove_absolute(path)

static func _object(line: String) -> Dictionary:
	var parser := JSON.new()
	return parser.data if parser.parse(line.strip_edges()) == OK and parser.data is Dictionary else {}

static func _whole(value: Variant, other: int) -> int:
	return int(value) if value is float or value is int else other

# --- Ce que dit Windows ---

# {"off": le PC s'est éteint, "words": [ce qu'il a noté de ce plantage]}. Il ne répond pas : rien des deux.
static func _windows(pid: int, began: int, last: int) -> Dictionary:
	if not ask_windows.is_valid() and OS.get_name() != "Windows":
		return {"off": false, "words": []}
	var words := []
	for event: Dictionary in _events("Application", "(EventID=1000 or EventID=1002) and TimeCreated[@SystemTime>='%s']" % _utc(began)):
		if event.data.values().any(func(value: String) -> bool: return value.to_lower() in ["0x%x" % pid, "%x" % pid]) and pid > 0:
			words.append("Le programme ne répondait plus." if event.id == 1002 else "Une erreur a arrêté le programme.")
			for each: Array in [["ModuleName", "3", "Dans"], ["ExceptionCode", "6", "Code"]]:
				var value: String = event.data.get(each[0], event.data.get(each[1], ""))
				if event.id == 1000 and not value.is_empty():
					words.append("%s : %s" % [each[2], value.replace("\\", "/").get_file()])
			return {"off": false, "words": words}
	# Un arrêt demandé, ou la session fermée, juste à ce moment-là.
	var near := "Provider[@Name='User32' or @Name='Microsoft-Windows-Winlogon' or @Name='EventLog' or @Name='Microsoft-Windows-Kernel-Power'] and (EventID=1074 or EventID=7002 or EventID=6006 or EventID=109) and TimeCreated[@SystemTime>='%s' and @SystemTime<='%s']" % [_utc(last - 10), _utc(last + int(Sign.EVERY) + 70)]
	if not _events("System", near).is_empty():
		return {"off": true, "words": []}
	# Plus de courant : Windows ne l'écrit qu'au démarrage suivant. S'il a noté autre chose entre les deux, le PC marchait encore après le jeu.
	var cut := _events("System", "Provider[@Name='Microsoft-Windows-Kernel-Power'] and EventID=41 and TimeCreated[@SystemTime>='%s']" % _utc(last))
	if not cut.is_empty():
		var alive := "TimeCreated[@SystemTime>='%s' and @SystemTime<='%s']" % [_utc(last + int(Sign.EVERY) + 10), _utc(cut[0].time - 180)]
		return {"off": cut[0].time - 180 <= last + Sign.EVERY + 10 or _events("System", alive).is_empty(), "words": []}
	return {"off": false, "words": []}

static func _utc(time: int) -> String:
	return Time.get_datetime_string_from_unix_time(time) + ".000Z"

# Les plus anciens d'abord : [{"id", "time", "data": {son nom, ou son rang : sa valeur}}].
static func _events(journal: String, wanted: String) -> Array:
	var query := "*[System[%s]]" % wanted
	var text := ""
	if ask_windows.is_valid():
		text = ask_windows.call(journal, query)
	else:
		var output := []
		if OS.execute("wevtutil.exe", ["qe", journal, "/q:" + query, "/f:xml", "/c:50"], output) != 0:
			return []
		text = "".join(output)
	var result := []
	for part: String in text.split("<Event ", false).slice(0 if text.begins_with("<Event ") else 1):
		var id := RegEx.create_from_string("<EventID[^>]*>(\\d+)<").search(part)
		var time := RegEx.create_from_string("SystemTime=['\"]([\\d\\-]+T[\\d:]+)").search(part)
		if id == null or time == null:
			continue
		var data := {}
		for found: RegExMatch in RegEx.create_from_string("<Data(?: Name=['\"](\\w+)['\"])?>([^<]*)</Data>").search_all(part):
			data[found.get_string(1) if not found.get_string(1).is_empty() else str(data.size())] = found.get_string(2)
		result.append({"id": id.get_string(1).to_int(), "time": int(Time.get_unix_time_from_datetime_string(time.get_string(1))), "data": data})
	return result

# --- Le journal du moteur ---

# Les dernières lignes de celui de cette partie. Le moteur en garde plusieurs : le bon porte sa marque, même s'il a été renommé par une partie d'après.
static func _log(where: String, id: String) -> PackedStringArray:
	if not where.is_absolute_path() or not DirAccess.dir_exists_absolute(where):
		return []
	for name: String in Folders.names_in(where, true):
		if name.get_extension() != "log":
			continue
		var file := Files.open_read(where.path_join(name))
		if file == null or not file.get_buffer(mini(file.get_length(), LOG_BYTES)).get_string_from_utf8().contains("partie %s" % id):
			continue
		file.seek(maxi(file.get_length() - LOG_BYTES, 0))
		var lines := file.get_buffer(LOG_BYTES).get_string_from_utf8().replace("\r", "").strip_edges().split("\n")
		return lines.slice(maxi(lines.size() - LOG_LINES, 0))
	return []

# --- Rien de personnel ---

# (*UTF)(*UCP) : « É » et « é » sont la même lettre.
const ANY_CASE := "(*UTF)(*UCP)(?i)"
# Le nom d'un fichier du jeu ou de Windows peut rester ; tout le reste d'une adresse s'en va.
const FILE_NAME := "[\\w\\-.]+\\.(?:gd|gdc|gdshader|tscn|scn|res|tres|json|bin|cfg|log|dll|exe|sys|cpp|h|hlsl|glsl|import|ogg|png|webp|txt|cache)\\b"

# Une apostrophe ou un guillemet peut être dans le nom d'un dossier (« L'île d'Emma ») : l'adresse ne s'y arrête que si la suite n'en a pas l'air. Dans le doute, trop
# s'en va plutôt que pas assez. Jamais dans un nom, sous Windows : " : * ? < > |
const STOPS := "(?=[\\s.,;:!?)\\]}»\"']|$)"
const LETTER := "[^\"'«»\\r\\n:*?<>|]"
# Une barre plus loin : l'adresse continue (« D:/Les amis' jeux/x.json »).
const GOES_ON := "(?=[^\"\\r\\n:*?<>|]*[\\\\/])"
const ADDRESSES := {
	# C:/… jusqu'à la prochaine adresse
	"(?<![A-Za-z0-9])[A-Za-z]:[\\\\/]+": "",
	# \\serveur\… et //serveur/…, mais pas https://… ni un commentaire
	"(?<![\\\\/:\\w])[\\\\/]{2,}(?=[^\\s\\\\/\"'«»:*?<>|])": "",
	"(?:user|%s):/+" % NOTHING: "user://",
}

# names : ceux du joueur, en plus de ceux de son PC.
static func clean(text: String, names := []) -> String:
	text = _decode(text)
	text = _sub(text, "\\w[\\w.%+'\\-]*@[\\w\\-]+(?:\\.[\\w\\-]+)*\\.[^\\W\\d_]{2,}", NOTHING)
	# Les adresses connues d'abord, en entier : le nom d'un dossier peut contenir des espaces, un guillemet…
	for key: String in ["USERPROFILE", "APPDATA", "LOCALAPPDATA", "TEMP", "TMP", "OneDrive", "HOME"]:
		var place := OS.get_environment(key).replace("\\", "/").trim_suffix("/")
		if place.length() > 3:
			text = _sub(text, "[\\\\/]+".join(Array(place.split("/", false)).map(_plain)) + "(?![\\w~])", "C:/" + NOTHING)
	# Puis les noms, avant de raccourcir les adresses : ceux-là s'en vont, où que l'adresse s'arrête.
	for key: String in ["USERNAME", "COMPUTERNAME", "USERDOMAIN", "USERDNSDOMAIN", "LOGONSERVER"]:
		var value := OS.get_environment(key).trim_prefix("\\\\")
		if value.length() > 1:
			text = _sub(text, _alone(value), NOTHING)
	# Les plus longs d'abord : « Été » est aussi dans « Été chez Mamie ».
	var sorted := names.filter(func(name: String) -> bool: return not name.strip_edges().is_empty())
	sorted.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	for name: String in sorted:
		# Une ou deux lettres : seulement entre guillemets, sinon tout le texte y passerait.
		text = _sub(text, _alone(name) if name.length() > 2 else "(?<=[\"'/\\\\«])(\\s?)%s(?=\\s?[\"'/\\\\»])" % _plain(name), NOTHING if name.length() > 2 else "$1" + NOTHING)
	text = _sub(text, "([\\\\/](?:users|utilisateurs|documents and settings))[\\\\/]+(?:%s|['«»](?!%s)|['«»]%s)++" % [LETTER.replace("[^", "[^\\\\/"), STOPS, GOES_ON], "$1/" + NOTHING)
	# Seulement le nom du fichier, si c'en est un connu.
	for start: String in ADDRESSES:
		text = _shorten(text, start, ADDRESSES[start])
	# Les noms courts de Windows (ELODIE~1).
	return _sub(text, "[^\\s\\\\/\"'«»(]{1,8}~\\d{1,3}(?:\\.[^\\s\\\\/\"'«»)]{1,3})?", NOTHING)

# « C%3A%2FUsers » : une adresse codée, parfois deux fois. Seulement les signes qui se lisent, jamais une fin de ligne.
static func _decode(text: String) -> String:
	var coded := RegEx.create_from_string("(?i)(?:%[2-7][0-9a-f]|%[cd][0-9a-f]%[89ab][0-9a-f]|%e[0-9a-f](?:%[89ab][0-9a-f]){2}|%f[0-4](?:%[89ab][0-9a-f]){3})+")
	for time in range(3):
		var result := ""
		var at := 0
		for found: RegExMatch in coded.search_all(text):
			result += text.substr(at, found.get_start() - at) + found.get_string().uri_decode()
			at = found.get_end()
		if at == 0:
			break
		text = result + text.substr(at)
	return text

# Ce nom, tel quel, avec ou sans ses accents : « É » s'écrit aussi en deux signes (E, puis l'accent).
static func _plain(text: String) -> String:
	var result := ""
	for letter: String in text:
		var base := _base(letter)
		if base.is_empty():
			continue
		if _letters.has(base):
			result += "[%s]\\p{M}*+" % _letters[base]
		elif letter in ["'", "’"]:
			result += "['’]"
		elif letter in [" ", "\u00a0"]:
			result += "\\s+"
		else:
			result += RegEx.create_from_string("([\\\\^$.|?*+()\\[\\]{}\\-#/])").sub(letter, "\\$1", true)
	return result

static func _base(letter: String) -> String:
	return TextServerManager.get_primary_interface().strip_diacritics(letter).to_lower()

# {"e": "eéèêë…"} : les lettres latines qui ne diffèrent que par leur accent.
static var _letters := _all_letters()

static func _all_letters() -> Dictionary:
	var result := {}
	for code in range(97, 123):
		result[char(code)] = char(code)
	for part: Array in [[0xC0, 0x250], [0x1E00, 0x1F00]]:
		for code in range(part[0], part[1]):
			var base := _base(char(code))
			if result.has(base):
				result[base] += char(code)
	return result

static func _alone(name: String) -> String:
	return "(?<![\\w\\p{M}])%s(?![\\w\\p{M}])" % _plain(name)

static func _sub(text: String, pattern: String, by: String) -> String:
	return RegEx.create_from_string(ANY_CASE + pattern).sub(text, by, true)

static func _shorten(text: String, start: String, by: String) -> String:
	var next := "(?!\\s[A-Za-z]:[\\\\/])"
	# Ouverte par un guillemet : elle va jusqu'à celui qui la ferme ; sinon, jusqu'au premier qui n'en fait pas partie.
	var quoted := "(?<=')%s(?:%s%s|[«»]|'(?!%s)|'(?=[^\"'\\r\\n:*?<>|]*[\\\\/][^\"'\\r\\n:*?<>|]*'))*+" % [start, next, LETTER, STOPS]
	var free := "%s(?:%s%s|['«»](?!%s)|['«»]%s)*+" % [start, next, LETTER, STOPS, GOES_ON]
	var ends := RegEx.create_from_string(ANY_CASE + "^" + FILE_NAME)
	var result := ""
	var at := 0
	for found: RegExMatch in RegEx.create_from_string(ANY_CASE + "(?:%s|(?<!')%s)" % [quoted, free]).search_all(text):
		var last := found.get_string().get_file()
		result += text.substr(at, found.get_start() - at) + by + NOTHING + ("/" + last if ends.search(last) != null else "")
		at = found.get_end()
	return result + text.substr(at)

# Les noms que le joueur a donnés : les pseudos, ses instances, leurs dossiers, leurs raccourcis, ses mondes et les leurs, ses pinceaux et les leurs.
static func _names(world: String) -> Array:
	var result := {world: true}
	for player: Dictionary in Instances.Players.all():
		result[player.name] = true
	for path: String in Instances._all():
		for file: String in Folders.names_in(path.path_join("raccourcis"), true):
			result[file.get_slice(".raccourci.json", 0)] = true
		result[Instances.name_of(path)] = true
		for part: String in path.trim_prefix(Instances.root + "/").split("/"):
			result[part] = true
		_names_in(Instances.data_of(path, true), result)
	_names_in(Instances.common, result)
	result.erase("")
	return result.keys()

static func _names_in(data: String, result: Dictionary) -> void:
	if data.is_empty():
		return
	const People = Instances.SettingsFiles.People
	for person: Dictionary in People.all(data.path_join("parametres")):
		# « Première personne », son nom d'attente, n'est le nom de personne.
		if person.name != People.FIRST_NAME:
			result[person.name] = true
		var place := People.folder_of(data.path_join("parametres"), person.id)
		_names_of_brushes(place, result)
		_names_of_qualities(place.path_join(Instances.SettingsFiles.QUALITIES), 0, result)
	for file: String in Instances.LISTS:
		var rows: Variant = Folders.read(data.path_join(file)).get("worlds")
		for row: Variant in rows if rows is Array else []:
			for value: Variant in [row] if row is String else ([row.get("name"), row.get("nom"), row.get("folder")] if row is Dictionary else []):
				for part: String in str(value).split("/") if value is String else PackedStringArray():
					result[part] = true
	for name: String in Instances.LISTS.values():
		_names_of_folders(data.path_join(name), 0, result)

# Rangés par thème, ou tous dans un fichier (avant la 0.1.3.3).
static func _names_of_brushes(place: String, result: Dictionary) -> void:
	const Rules = Instances.SettingsFiles
	for file: String in [Rules.BRUSHES, Rules.PLACES[Rules.BRUSHES]]:
		var saved := Rules.BrushFiles.read(place.path_join(file), {})
		for brush: Variant in [saved.get("en_cours")] + (saved.pinceaux if saved.get("pinceaux") is Array else []):
			if brush is Dictionary:
				result[str(brush.get("nom", ""))] = true
		for folder: Variant in saved.dossiers if saved.get("dossiers") is Array else []:
			result[str(folder)] = true
	var tidy: String = place.path_join(Rules.PLACES[Rules.BRUSHES]).get_base_dir().path_join(Rules.BrushFiles.SAVED)
	for folder: String in Folders.names_in(tidy):
		result[folder] = true

# Les qualités vidéo du joueur : ses dossiers, et leurs fichiers.
static func _names_of_qualities(place: String, depth: int, result: Dictionary) -> void:
	for file: String in Folders.names_in(place, true):
		result[file.get_basename()] = true
	for name: String in Folders.names_in(place):
		result[name] = true
		if depth < 6:
			_names_of_qualities(place.path_join(name), depth + 1, result)

# Un dossier de mondes, pas l'intérieur d'un monde.
static func _names_of_folders(place: String, depth: int, result: Dictionary) -> void:
	for name: String in Folders.names_in(place):
		result[name] = true
		if depth < 6 and not FileAccess.file_exists(place.path_join(name).path_join("monde.json")):
			_names_of_folders(place.path_join(name), depth + 1, result)

# --- Écrire ---

static func _write(facts: Dictionary, instance: String, windows: Array, list: Dictionary) -> bool:
	var names := _names(str(facts.get("monde", "")))
	# Le journal est nettoyé d'un bloc : une adresse n'y est jamais coupée en deux.
	var log := clean("\n".join(_log(str(facts.get("journal", "")), str(facts.partie))), names)
	var text := _text(facts, clean("\n".join(windows), names), log.split("\n", false))
	var date := _whole(facts.get("vu"), now())
	var start := "rapport-" + _local(date).replace("T", "-").replace(":", "-")
	var file := start + ".txt"
	for number in range(2, 100):
		if not FileAccess.file_exists(folder().path_join(file)):
			break
		file = "%s-%d.txt" % [start, number]
	Files.make_dirs(folder())
	# D'abord à côté : jamais un rapport à moitié écrit.
	var draft := folder().path_join(file + ".tmp")
	var out := FileAccess.open(draft, FileAccess.WRITE)
	if out == null:
		return false
	out.store_string(text)
	out.close()
	if not Files.whole(draft, text) or not Files.replace(draft, folder().path_join(file)):
		DirAccess.remove_absolute(draft)
		return false
	list.rapports[file] = {"version": str(facts.get("version", "")), "date": date, "instance": instance.trim_prefix(Instances.root + "/"), "monde": not str(facts.get("monde", "")).is_empty(),
		"enregistre": _whole(facts.get("enregistre"), 0), "vu": false}
	list.deja.append(str(facts.partie))
	list.deja = list.deja.slice(-DONE_KEPT)
	for old: String in _reports().slice(KEPT):
		DirAccess.remove_absolute(folder().path_join(old))
		list.rapports.erase(old)
	_keep(list)
	return true

const VERSION_LINE := "Version du jeu : "

static func _text(facts: Dictionary, windows: String, log: Array) -> String:
	var date := _whole(facts.get("vu"), 0)
	var saved := _whole(facts.get("enregistre"), 0)
	var world := not str(facts.get("monde", "")).is_empty()
	var lines := [TITLE, "Rien n'est envoyé : ce texte reste sur ton PC. Les noms et les adresses de tes dossiers y sont remplacés par « %s »." % NOTHING, "",
		"Le jeu s'est arrêté d'un coup : %s" % date_text(date),
		VERSION_LINE + str(facts.get("version", "")),
		"Temps de jeu : %s" % span(date - _whole(facts.get("debut"), date)),
		"Ouvert : %s" % facts.get("ouvert", "les menus"),
		"Dernière sauvegarde : %s" % (("%s avant" % span(date - saved)) if saved > 0 else ("aucune depuis l'ouverture du monde" if world else "aucun monde ouvert"))]
	if facts.get("leger") == true:
		lines.append("Réglages légers : oui")
	lines.append_array(["", "Carte graphique : %s" % " ".join([str(facts.get("carte", "")), "(%s)" % str(facts.get("dessin", "")).strip_edges()]).replace(" ()", ""),
		"Mémoire : %s, dont %s libres juste avant" % [_giga(facts.get("memoire")), _giga(facts.get("libre"))],
		"Processeur : %s" % facts.get("processeur", ""),
		"Système : %s" % facts.get("systeme", "")])
	if not windows.is_empty():
		lines.append_array(["", "Ce que Windows a noté :", windows])
	lines.append_array(["", "Dernières lignes du journal du jeu :"])
	lines.append_array(log if not log.is_empty() else ["(aucune)"])
	return "\n".join(lines) + "\n"

static func _giga(bytes: Variant) -> String:
	return ("%.1f Go" % (float(bytes) / 1073741824.0)).replace(".", ",") if bytes is float or bytes is int else "?"

static func span(seconds: int) -> String:
	if seconds < 60:
		return "moins d'une minute"
	if seconds < 3600:
		return "%d min" % (seconds / 60)
	return "%d h %02d" % [seconds / 3600, seconds / 60 % 60] if seconds < 86400 else ("1 jour" if seconds < 172800 else "%d jours" % (seconds / 86400))

# À l'heure de ce PC.
static func _local(date: int) -> String:
	return Time.get_datetime_string_from_unix_time(date + int(Time.get_time_zone_from_system().bias) * 60)

static func date_text(date: int) -> String:
	var text := _local(date)
	return "%s/%s/%s à %s" % [text.substr(8, 2), text.substr(5, 2), text.left(4), text.substr(11, 5)]

# --- Ses fichiers ---

# Les siens seulement, le plus récent d'abord.
static func _reports() -> Array:
	var result := Folders.names_in(folder(), true).filter(func(file: String) -> bool: return _name.search(file) != null)
	result.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) > 0)
	return result

static func _date_of(file: String) -> int:
	var parts := _name.search(file)
	return int(Time.get_unix_time_from_datetime_string("%s-%s-%sT%s:%s:%s" % range(1, 7).map(parts.get_string))) - int(Time.get_time_zone_from_system().bias) * 60

static func _line_of(text: String, start: String) -> String:
	for line: String in text.split("\n"):
		if line.begins_with(start):
			return line.trim_prefix(start).strip_edges()
	return ""

static func _guessed(report: Dictionary) -> Dictionary:
	return {"version": report.version, "date": report.date, "instance": "", "monde": report.world, "enregistre": report.saved}

static func list_path() -> String:
	return folder().path_join(LIST)

# Abîmée : refaite, les rapports restent.
static func _list() -> Dictionary:
	var list := Folders.read(list_path())
	return {"rapports": list.get("rapports") if list.get("rapports") is Dictionary else {}, "deja": list.get("deja") if list.get("deja") is Array else []}

static func _keep(list: Dictionary) -> void:
	for file: String in list.rapports.keys():
		if not FileAccess.file_exists(folder().path_join(file)):
			list.rapports.erase(file)
	Folders.write(list_path(), list)
