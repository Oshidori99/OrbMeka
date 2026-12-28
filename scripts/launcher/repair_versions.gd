extends RefCounted
# « Réparer » : de quelle version du jeu viennent ces fichiers, et pour laquelle les remettre en ordre (0.1.3.7, #477, demande de l'utilisateur). Des règles fixes,
# sans IA ; la page est dans repair_page.gd.
# - guess : ne fait que lire, pas même une date. Sa réponse est seulement une information : aucune réparation ne s'en sert, fausse elle n'abîme rien.
# - allowed : une version plus ancienne abîmerait-elle un monde ? Alors c'est refusé (choix de l'utilisateur). La même règle que le launcher avant de lancer une
#   ancienne version (world_copies.gd : group_for, at_risk).
# Dans une version du jeu plus récente que ce bureau (0.1.3.11, #495) : l'instance, ou sa copie réparée, y reste ; jamais rabaissée, et ses mondes jamais rangés par
# un programme qui ne les connaît pas tout à fait (known_layout.gd).
# - turn : met l'instance dans l'autre version, par le même chemin que le launcher (launcher_page.gd : change_version) : chaque monde copié d'abord.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const SettingsFiles = preload("res://scripts/menus/settings_files.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Files = preload("res://scripts/launcher/safe_files.gd")
const Repair = preload("res://scripts/launcher/repair.gd")
# Le jeu lui-même : seulement au moment utile (tests/ecran_depart_test.gd).
const COPIES := "res://scripts/world/world_copies.gd"
const LISTED := ["mondes-securises", "mondes-versions"]
# Le terrain de la 0.0.7.26 : à partir de la 0.0.7.10, un monde a toujours ses statistiques ; sans elles, elles se sont perdues.
const NOTED_TERRAIN := 33
# Les notes du retour, dans launcher/ (launcher_page.gd).
const NOTES := ["retour.json", "retour-en-cours.json", "partie-en-cours.json"]

const NOT_MAIN := "« %s » garde ses fichiers comme ils sont : les anciennes versions du jeu les cherchent là." % Instances.MAIN
const NO_VERSION := "Ce n'est pas une version du jeu."
const Known = preload("res://scripts/launcher/known_layout.gd")
const UNKNOWN := "La version du jeu %s est plus récente que cet OrbMeka Bureau : il n'y met pas une instance qui n'y est pas déjà."
const KEEPS := "« %s » reste dans la version du jeu %s : ses fichiers viennent d'elle, une autre pourrait les abîmer."
const YOUNGER := "%s : ouvert par une version du jeu plus récente que la %s, qui pourrait l'abîmer."
const YOUNGERS := "%s : ouverts par une version du jeu plus récente que la %s, qui pourrait les abîmer."
const USED := "« %s » est utilisé par un autre programme : ferme-le (l'explorateur aussi), puis réessaie."
const NOT_ALL := "Ses mondes ne sont pas encore tous rangés : %s Rien n'est perdu, le jeu réessaiera à l'ouverture."
const LOST := "%s : on ne sait plus quelle version du jeu l'a ouvert en dernier. La %s pourrait l'abîmer."
const HIDDEN := "%s : dans un dossier « Protégé ». La version %s ne le verrait pas."
const HIDDENS := "%s : dans un dossier « Protégé ». La version %s ne les verrait pas."

static var last_error := ""
static var _copies: GDScript

# À appeler avant de lancer le reste dans un fil : ce qui vient du jeu se charge ici.
static func ready() -> void:
	if _copies == null:
		_copies = load(COPIES)

# --- D'où viennent-ils ? ---

# folder : une instance, un dossier OrbMeka, un monde ; "" : celui des anciennes versions du jeu. {"source": version du jeu ("" : on ne sait pas), "target":
# celle pour laquelle les remettre en ordre, "sure": rien ne dit le contraire}.
static func guess(folder: String) -> Dictionary:
	ready()
	var before := Folders.still
	Folders.still = true
	var result := _guess(folder)
	Folders.still = before
	return result

static func _guess(folder: String) -> Dictionary:
	var data := Instances.common if folder.is_empty() else folder
	var note := Instances._read_note(data) if not folder.is_empty() else {}
	var said := _valid(note.get("version"))
	var worlds := worlds_in(data)
	var shape := _shape(data)
	var result := {"source": said, "sure": not said.is_empty()}
	if said.is_empty():
		var seen := _traces(data, worlds)
		result.source = "" if seen.is_empty() else seen[0]
		# Deux traces différentes qui disent pareil.
		result.sure = seen.size() > 1 and seen[1] == seen[0]
	else:
		result.sure = worlds.all(func(world: Dictionary) -> bool: return world.version.is_empty() or not Launcher.older(said, world.version))
	# Rangés comme seule une version plus récente le fait ; sauf une instance revenue exprès en arrière (PLAN : « pret »).
	if not shape.is_empty() and (result.source.is_empty() or Launcher.older(result.source, shape)) and not _read(data.path_join(Folders.PLAN)).has("pret"):
		result = {"source": shape, "sure": false}
	result.target = _target(folder, said, result.source)
	return result

static func _target(folder: String, said: String, source: String) -> String:
	if folder.is_empty():
		return Instances.version_of("")
	var mine := Instances.on() and folder.begins_with(Instances.root + "/")
	if mine and not said.is_empty():
		return said
	# Sa fiche est perdue : « Réparer » la refait dans la version où elle était.
	if mine and not source.is_empty():
		return source
	return said if Known.later(said) else Launcher.current_version()

# Les versions du jeu qui ont laissé une trace, la plus sûre d'abord : le dernier monde ouvert, le dernier « Jouer », le nom du dossier, la dernière copie.
static func _traces(data: String, worlds: Array) -> Array:
	var last := {"played": "", "opened": ""}
	for world: Dictionary in worlds:
		if world.played > last.played and not world.opened.is_empty():
			last = world
	var newest := ""
	for world: Dictionary in worlds:
		if not world.version.is_empty() and (newest.is_empty() or Launcher.older(newest, world.version)):
			newest = world.version
	var played: Variant = _parsed(data.path_join("launcher/versions-jouees.json"))
	var named := Instances._with_version.search(data.get_file())
	var result: Array = [last.opened if not last.opened.is_empty() else newest, _valid(played[-1]) if played is Array and not played.is_empty() else "",
		_valid(named.get_string(2)) if named != null and named.get_string(2).count(".") >= 2 else ""]
	if result.count("") == result.size():
		result.append(_copied(data, worlds))
	return result.filter(func(version: String) -> bool: return not version.is_empty())

# La version de la plus récente de ses copies de sécurité, d'après leurs notes.
static func _copied(data: String, worlds: Array) -> String:
	var roots: Array = worlds.map(func(world: Dictionary) -> String: return world.path.path_join(Folders.COPIES_INSIDE))
	for name: String in [Folders.COPIES, Folders.OLD_COPIES]:
		roots.append_array(Folders.names_in(data.path_join(name)).map(func(home: String) -> String: return data.path_join(name).path_join(home)))
	var last := {"date": "", "version": ""}
	for copy: String in [data] + roots.reduce(func(all: Array, root: String) -> Array: return all + Folders.names_in(root).map(func(name: String) -> String: return root.path_join(name)), []):
		var note := _read(copy.path_join(Folders.COPY_NOTE))
		if str(note.get("date", "")) > last.date and not _valid(note.get("version")).is_empty():
			last = {"date": str(note.date), "version": str(note.version)}
	return last.version

# La plus ancienne version du jeu qui range ses fichiers ainsi ; "" : la forme ne dit rien.
static func _shape(data: String) -> String:
	if DirAccess.dir_exists_absolute(data.path_join(Folders.COPIES)):
		return Folders.NAMED_SINCE
	if Folders.once(data) or DirAccess.dir_exists_absolute(data.path_join(Folders.OLD_COPIES)):
		return Folders.SINCE
	var settings := data.path_join("parametres")
	return SettingsFiles.SINCE if SettingsFiles.PLACES.values().any(func(name: String) -> bool: return FileAccess.file_exists(settings.path_join(name))) else ""

# --- Ses mondes, tels qu'ils sont ---

# Tous ceux de ce dossier, ou lui-même si c'en est un : [{"path", "name", "id", "made": la version qui l'a créé, "version": la plus récente qui l'a ouvert, "opened": la
# dernière, "played": quand, "lost": on ne sait plus, "hidden": dans un dossier « Protégé »}]. Regardés un par un : ses listes peuvent être abîmées.
static func worlds_in(folder: String) -> Array:
	ready()
	if FileAccess.file_exists(folder.path_join(Folders.BASE)):
		return [_world(folder)]
	var result := worlds_under(Folders.worlds_root(folder))
	for name: String in LISTED:
		for each: String in Folders.names_in(folder.path_join(name)):
			var path := folder.path_join(name).path_join(each)
			if not each.begins_with(".") and not Instances._is_link(path) and Folders.is_world(path):
				result.append(_world(path))
	return result if not result.is_empty() or not Folders.is_world(folder) else [_world(folder)]

# Ceux de mondes/, ou d'un de ses dossiers.
static func worlds_under(root: String) -> Array:
	ready()
	var found := {"worlds": [], "folders": [], "copies": []}
	if DirAccess.dir_exists_absolute(root):
		Folders._scan(root, "", found)
	var guards := Folders.guards(found.folders)
	return found.worlds.map(func(each: Dictionary) -> Dictionary: return _world(root.path_join(each.path), Folders.holds(guards, each.inside)))

static func _world(path: String, hidden := false) -> Dictionary:
	var stats: Dictionary = _copies.WorldMetadata.read_stats(path)
	var base := Folders.read(path.path_join(Folders.BASE))
	var terrain: Variant = base.generation.get("version") if base.get("generation") is Dictionary else null
	var file: bool = FileAccess.file_exists(path.path_join(_copies.WorldMetadata.STATS_FILE))
	# Sans statistiques, un monde est d'avant la 0.0.7.10, sauf si son terrain ou ses animaux disent le contraire.
	var recent: bool = base.has("animaux") or ((terrain is float or terrain is int) and terrain >= NOTED_TERRAIN)
	return {"path": path, "name": str(base.get("nom", path.get_file())), "id": str(base.get("id", "")), "made": str(stats.get("version_creation", "")),
		"version": _copies.WorldMetadata.world_version(stats), "opened": _valid(stats.get("version_ouverture")), "played": str(stats.get("derniere_ouverture", "")),
		"lost": stats.is_empty() and (file or recent), "hidden": hidden}

# --- Cette version-là convient-elle ? ---

# {"ok", "why": pourquoi non, en une phrase, "worlds": les noms de ceux qu'elle abîmerait ou ne verrait pas}. Ne change rien.
static func allowed(folder: String, version: String) -> Dictionary:
	ready()
	var before := Folders.still
	Folders.still = true
	var data := Instances.common if folder.is_empty() else folder
	var note := Instances._read_note(data) if not folder.is_empty() else {}
	var result: Dictionary
	var said := _valid(note.get("version"))
	var unknown := "" if folder.is_empty() else Known.why_not_note(note, said, data.get_file())
	if not unknown.is_empty():
		result = {"ok": false, "why": unknown, "worlds": []}
	elif not Launcher.valid_version(version):
		result = {"ok": false, "why": NO_VERSION, "worlds": []}
	elif Known.later(said) and said != version:
		result = {"ok": false, "why": KEEPS % [data.get_file(), said], "worlds": []}
	elif said == version:
		# Elle y est déjà : rien ne change pour ses mondes.
		result = {"ok": true, "why": "", "worlds": []}
	else:
		result = judge(worlds_in(data), version)
	Folders.still = before
	return result

# Pareil, pour des mondes déjà regardés (worlds_in).
static func judge(worlds: Array, version: String) -> Dictionary:
	ready()
	if Known.later(version):
		return {"ok": false, "why": UNKNOWN % version, "worlds": []}
	# Ses statistiques sont perdues : pour ce programme, comme d'habitude (elles se réparent) ; pour une version plus ancienne, il est peut-être trop récent.
	var lost := _names(worlds.filter(func(world: Dictionary) -> bool: return world.lost)) if version != Launcher.current_version() else []
	if not lost.is_empty():
		return {"ok": false, "why": LOST % [_told(lost), version], "worlds": lost}
	# « made » : créé dans cette version, mais joué depuis dans une plus récente : lui aussi y perdrait quelque chose.
	var younger := _names(worlds.filter(func(world: Dictionary) -> bool: return not world.lost and _copies.group_for(world, version) in ["newer", "made"]))
	if not younger.is_empty():
		return {"ok": false, "why": (YOUNGER if younger.size() == 1 else YOUNGERS) % [_told(younger), version], "worlds": younger}
	var hidden := _names(worlds.filter(func(world: Dictionary) -> bool: return world.hidden)) if not Folders.knows(version) else []
	if not hidden.is_empty():
		return {"ok": false, "why": (HIDDEN if hidden.size() == 1 else HIDDENS) % [_told(hidden), version], "worlds": hidden}
	return {"ok": true, "why": "", "worlds": []}

static func _names(worlds: Array) -> Array:
	return worlds.map(func(world: Dictionary) -> String: return world.name)

# « Lac », « Pré » et 3 autres.
static func _told(names: Array) -> String:
	var first := names.slice(0, 3 if names.size() == 3 else 2).map(func(name: String) -> String: return "« %s »" % name)
	if names.size() > first.size():
		first.append("%d autres" % (names.size() - first.size()))
	return first[0] if first.size() == 1 else ", ".join(first.slice(0, -1)) + " et " + first[-1]

# --- L'y mettre ---

# Dans un fil, après la réparation. Son adresse (un ancien nom perd sa version), ou "" (last_error) : elle est restée comme avant. Une adresse et last_error : elle a
# changé de version, mais ses mondes ne sont pas tous rangés ; rien n'est perdu, le jeu réessaie à l'ouverture.
static func turn(path: String, version: String) -> String:
	ready()
	last_error = NOT_MAIN if path.is_empty() else ""
	if path.is_empty():
		return ""
	if Instances.gone(path) or Instances.too_new(path):
		last_error = Instances.last_error
		return ""
	var found := allowed(path, version)
	if not found.ok:
		last_error = found.why
		return ""
	var before := Instances.version_of(path)
	var index := Instances.index_of(path)
	if index.is_empty() or _in_use(path, index):
		last_error = Instances.last_error
		return ""
	if before == version and not Instances.unsure(path):
		# Rien ne change, sauf un rangement de ses mondes qui n'était pas fini ; plus récente que ce bureau, elle le finit elle-même en s'ouvrant.
		if Known.later(version) or Instances.worlds_settled(path, version) or Instances.arrange_worlds(path, version):
			return path
		last_error = Instances.last_error
		return ""
	# Un seul monde tenu, et le rangement s'arrêterait au milieu : regardé avant de toucher à quoi que ce soit.
	var taken := _taken(index.get_base_dir())
	if not taken.is_empty():
		last_error = USED % taken
		return ""
	_read_waiting(path, index, before)
	if not _copies.protect(index, "avant de passer à la " + version):
		last_error = _copies.last_error
		return ""
	var note := FileAccess.get_file_as_bytes(path.path_join(Instances.NOTE))
	# Une version qui ne connaît que les listes les trouve prêtes en arrivant ; dans de vrais dossiers, ils y vont après.
	var to_lists := not Folders.knows(version)
	if _in_use(path, index) or (to_lists and not Instances.arrange_worlds(path, version)):
		last_error = Instances.last_error
		Instances.arrange_worlds(path, before)
		return ""
	var now := Instances.set_version(path, version)
	if now.is_empty():
		last_error = Instances.last_error
		Instances.arrange_worlds(path, before)
		return ""
	if to_lists or Instances.arrange_worlds(now, version):
		return now
	var why := Instances.last_error
	# Déjà dans un dossier « Protégé », un monde sécurisé ne se verrait plus dans la version d'avant : elle garde alors la nouvelle.
	if judge(worlds_in(now), before).ok and _back(now, path, before, note):
		last_error = why
		return ""
	last_error = NOT_ALL % why
	return now

# Le premier monde qu'un autre programme tient ; "" : aucun. Windows refuse alors de renommer son dossier, même du même nom ; sinon rien ne change.
static func _taken(data: String) -> String:
	for world: Dictionary in worlds_in(data):
		if DirAccess.rename_absolute(world.path, world.path) != OK:
			return world.name
	return ""

# Ses mondes n'ont pas pu être rangés : sa version, ses réglages, sa fiche et son nom d'avant reviennent. Faux : elle garde la nouvelle.
static func _back(now: String, path: String, before: String, note: PackedByteArray) -> bool:
	if not Instances.arrange_worlds(now, before):
		Instances.arrange_worlds(now, Instances.version_of(now))
		return false
	var there := Instances.set_version(now, before)
	if there.is_empty():
		return false
	var file := there.path_join(Instances.NOTE)
	if not note.is_empty() and FileAccess.get_file_as_bytes(file) != note:
		var out := FileAccess.open(file + ".tmp", FileAccess.WRITE)
		if out != null:
			out.store_buffer(note)
			out.close()
			if FileAccess.get_file_as_bytes(file + ".tmp") == note:
				Files.replace(file + ".tmp", file)
	if there != path:
		Instances._move(there, path)
	return true

# Ouverte dans une autre fenêtre, ou quelqu'un y joue (Instances.last_error).
static func _in_use(path: String, index: String) -> bool:
	if Instances.held(path):
		return true
	var folder := index.get_base_dir().path_join("launcher") if path != Instances.here else Launcher.notes_folder()
	var playing: bool = NOTES.any(func(name: String) -> bool:
		var id: Variant = _read(folder.path_join(name)).get("programme")
		return (id is float or id is int) and int(id) != OS.get_process_id() and _copies.still_open(folder.path_join(name)))
	if playing:
		Instances.last_error = Instances._who(path, Instances.OPEN_ELSEWHERE)
	return playing

# Une partie jouée dans une autre version, jamais relue, l'est tant que ses mondes sont là où elle les a laissés. Sinon sa note attend, et suit l'instance.
static func _read_waiting(path: String, index: String, before: String) -> void:
	var notes := Launcher.notes
	if path != Instances.here:
		Launcher.notes = index.get_base_dir().path_join("launcher")
	if _copies.waiting() and Instances.worlds_settled(path, before):
		_copies.after_return(index)
	Launcher.notes = notes

# --- Lire ---

static func _valid(version: Variant) -> String:
	return version if version is String and Launcher.valid_version(version) else ""

static func _read(path: String) -> Dictionary:
	return Folders.read(path)

# Sans message d'erreur dans le journal si le fichier est abîmé.
static func _parsed(path: String) -> Variant:
	var parser := JSON.new()
	return parser.data if FileAccess.file_exists(path) and parser.parse(Files.text_of(path)) == OK else null
