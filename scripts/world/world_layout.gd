extends RefCounted
# Une instance qui change de version du jeu (0.1.3.4, #441) : ses mondes passent des trois listes d'avant (worlds.json, mondes-securises, mondes-versions,
# mondes-dossiers.json) à de vrais dossiers, et l'inverse pour une version plus ancienne. Jamais le jeu principal.
# Sécurité des mondes (demande de l'utilisateur) :
# - une copie de sécurité de chaque monde d'abord (celles qui existent déjà suffisent si rien n'a changé), puis un monde à la fois ;
# - vers les dossiers, un monde quitte sa liste avant de bouger ; vers les listes, il n'y entre qu'une fois arrivé : une ancienne version recrée vide un monde
#   de sa liste dont le dossier manque ;
# - tout se lit sur le disque : coupé au milieu (courant, jeu fermé), le suivant finit. mondes-places.json (PLAN) : la place de chaque monde dans les vrais
#   dossiers, écrite avant de les mettre dans les listes, relue au retour.
# Le launcher le charge seulement au moment utile.
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Store = preload("res://scripts/world/world_store.gd")
const Copies = preload("res://scripts/world/world_copies.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const TREE := "res://scripts/world/world_tree.gd"
const PLAN := Folders.PLAN
const OLD_FOLDERS := "mondes-dossiers.json"
# Les listes, à côté de « default » (worlds.json, mondes/).
const LISTS := {"secure": "mondes-securises", "versions": "mondes-versions"}
# Les trois listes existent depuis la 0.0.6 ; avant, seulement worlds.json. Les copies dans le dossier du monde : 0.1.3.2 et 0.1.3.3.
const SHELVES := "0.0.6"
const COPIES_SINCE := "0.1.3.2"
const WHY := "avant de ranger les mondes"
const MAX_SUB := 32

static var last_error := ""

# --- Ce que le launcher et le jeu demandent ---

static func arrange(data: String, version: String) -> bool:
	return _alone(data, func() -> bool:
		if Folders.Files.held(data.path_join("launcher"), Folders.OPEN_FILE):
			last_error = _who(data, "Cette instance est encore ouverte dans une autre fenêtre du jeu : la fermer d'abord.")
			return false
		_arranging = data
		var done := _arrange(data, version)
		if done and Folders.knows(version) and Folders.on(data):
			_name_copies(data, version)
			# La première lecture finit le travail : monde.json complets, copies de sécurité à leur place. Une version plus récente que ce programme la fait elle-même
			# en s'ouvrant (0.1.3.11, #495) : elle seule sait tout ce que disent ses mondes.
			if not Launcher.older(Launcher.current_version(), version):
				load(TREE).new(data.path_join(Folders.LIST))
		_arranging = ""
		return done)

static func _arrange(data: String, version: String) -> bool:
	if settled(data, version):
		return true
	_held = ""
	Folders.during = data
	var done := to_folders(data) and (Folders.copies_ready(data, version) or _name_copies(data, version) if Folders.knows(version) else to_lists(data, version))
	Folders.during = ""
	Folders.forget_copies(data)
	return done

# Un seul programme à la fois range une instance : à deux, chacun déplacerait les mondes de l'autre, ou récrirait sa liste. Chacun pose son fichier, puis
# regarde s'il est seul ; sinon il l'enlève et réessaie, 5 s environ. Faux (last_error) : rien n'a bougé.
static func _alone(data: String, action: Callable) -> bool:
	last_error = ""
	# Le jeu principal, ou un dossier d'essai : rien à ranger.
	if not FileAccess.file_exists(data.path_join(Folders.INSTANCE)):
		return action.call()
	var folder := data.path_join("launcher")
	for time in range(20):
		var mine := Folders.Files.hold(folder, Folders.TURN_FILE)
		if mine == null:
			last_error = Folders.Files.CLOSED % "cette instance"
			return false
		var free := not Folders.Files.held(folder, Folders.TURN_FILE)
		var done: bool = free and action.call()
		Folders.Files.release(mine)
		if free:
			return done
		OS.delay_msec(randi_range(100, 400))
	last_error = _who(data, "Un autre programme range déjà les mondes de cette instance : réessayer dans un instant.")
	return false

# Comme instances.gd (_who), qui charge ce fichier-ci : l'autre fenêtre, ou Windows qui empêche d'écrire (0.1.3.7, #470).
static func _who(data: String, words: String) -> String:
	return words if Folders.Files.can_write(data.path_join("launcher")) else Folders.Files.CLOSED % "cette instance"

# Rien à faire avant de lancer cette version ? Une instance jamais passée par la 0.1.3.4 est comme avant ; les autres notent pour quelles versions elles
# sont prêtes (PLAN : « pret »), en tout dernier, et l'oublient avant le premier déplacement.
static func settled(data: String, version: String) -> bool:
	if not FileAccess.file_exists(data.path_join(Folders.INSTANCE)):
		return true
	if Folders.knows(version):
		return not Folders.unsettled(data) and Folders.copies_ready(data, version)
	return not Folders.once(data) or str(Folders.read(data.path_join(PLAN)).get("pret", "")) == _kind(version)

# Ce que cherche une version d'avant : une seule liste, les trois, ou les trois avec les copies de sécurité dans chaque monde.
static func _kind(version: String) -> String:
	if Launcher.older(version, SHELVES):
		return "une liste"
	return "listes" if Launcher.older(version, COPIES_SINCE) else Folders.WITH_COPIES

# Cette instance est-elle dans une version du jeu plus récente que ce programme ?
static func later(data: String) -> bool:
	var version := str(Folders.read(data.path_join(Folders.INSTANCE)).get("version", ""))
	return Launcher.valid_version(version) and Launcher.older(Launcher.current_version(), version)

# Lire les mondes en gardant même les valeurs que ce programme ne comprend pas (world_tree.gd) : pendant un changement de version, d'où que vienne l'instance.
static func careful(data: String) -> bool:
	return _arranging == data or later(data)

static func settle(data: String) -> bool:
	return _alone(data, _arrange.bind(data, str(Folders.read(data.path_join(Folders.INSTANCE)).get("version", Folders.SINCE))))

# --- Le nom du dossier des copies de sécurité (0.1.3.6 : « copie-des-mondes », « mondes-copies » avant) ---

# L'instance que ce programme range en ce moment (dans un fil).
static var _arranging := ""

# À chaque lecture des mondes (world_tree.gd). Ouverte aussi dans une autre fenêtre, ou dans une partie : une autre fois.
static func name_copies(data: String) -> void:
	var version := str(Folders.read(data.path_join(Folders.INSTANCE)).get("version", ""))
	if _arranging == data or not FileAccess.file_exists(data.path_join(Folders.INSTANCE)) or Folders.misnamed_copies(data, version).is_empty() or Folders.Files.held(data.path_join("launcher"), Folders.OPEN_FILE):
		return
	_alone(data, _name_copies.bind(data, version))
	last_error = ""

# D'un seul coup : toutes sous le nouveau nom, ou toutes sous l'ancien. Un programme y écrit une copie, l'explorateur y est ouvert : Windows refuse, rien n'a bougé.
static func _name_copies(data: String, version: String) -> bool:
	var from := Folders.misnamed_copies(data, version)
	var to := data.path_join(Folders.copies_name(version))
	if from.is_empty() or (from.get_file() == Folders.OLD_COPIES and Folders.copies_too_long(data)):
		return true
	last_error = USED % from.get_file()
	Folders.forget_copies(data)
	# Vide, il laisse sa place ; un lien du joueur vers un autre disque, jamais.
	if DirAccess.dir_exists_absolute(to) and not DirAccess.open(data).is_link(to.get_file()) and (_names(to) + Folders.names_in(to, true)).is_empty():
		_remove(to)
	var done := _join_copies(from, to) if DirAccess.dir_exists_absolute(to) else _rename(from, to)
	Folders.forget_copies(data)
	if done:
		last_error = ""
	return done

# Les deux dossiers sont là (une sauvegarde remise à la main, une ancienne version du jeu) : ce que contient l'un rejoint l'autre, sans jamais rien remplacer.
static func _join_copies(from: String, to: String) -> bool:
	var homes := {}
	for name: String in _names(to):
		var id: Variant = Folders.read(to.path_join(name).path_join(Folders.COPIES_NOTE)).get("id")
		if id is String and not id.is_empty():
			homes[id] = name
	for name: String in _names(from):
		var home := from.path_join(name)
		var same: String = homes.get(str(Folders.read(home.path_join(Folders.COPIES_NOTE)).get("id", "")), "")
		# Une reprise arrêtée au milieu y a laissé une partie du monde : ce dossier vient entier, et elle se finira.
		if not same.is_empty() and not [Copies.BEFORE, Copies.READY].any(func(part: String) -> bool: return DirAccess.dir_exists_absolute(home.path_join(part))):
			if not Copies._gather(home, to.path_join(same)):
				return false
			_remove(home.path_join(Folders.COPIES_NOTE))
			_remove(home)
		# Le reste : les copies d'un autre monde, ou des fichiers du joueur.
		if DirAccess.dir_exists_absolute(home) and not _rename(home, to.path_join(Folders.free_home(_names(to), name))):
			return false
	_remove(from)
	return true

# --- Lire et écrire les anciennes listes, telles quelles ---

static func _index(data: String, list: String) -> String:
	return data.path_join(Folders.LIST if list == "default" else LISTS[list] + ".json")

static func _root(data: String, list: String) -> String:
	return Folders.worlds_root(data) if list == "default" else data.path_join(LISTS[list])

# Une liste, ou la fiche d'un monde, qu'un autre programme tient : lue vide, elle serait récrite sans ses mondes. Dès lors plus aucune liste ne s'écrit et le
# rangement s'arrête, raté ; il se refait la fois suivante.
static var _held := ""

static func _stuck() -> bool:
	if not _held.is_empty():
		last_error = USED % _held
	return not _held.is_empty()

# Tenu, ce fichier ne dit rien (read : ce qu'il a donné) ; oublié, il serait ensuite effacé.
static func _is_held(path: String, read: Dictionary, name := path.get_file()) -> bool:
	if read.is_empty() and Folders.Files.only_held(path):
		_held = name
	return _stuck()

static func _not_written() -> void:
	if not _stuck():
		last_error = FULL

static func _saved(data: String, list: String) -> Dictionary:
	var path := _index(data, list)
	var saved := Folders.read(path)
	# Rendue juste après : relue, elle dit tout.
	if saved.is_empty() and Folders.Files.only_held(path):
		saved = Folders.read(path)
		if saved.is_empty():
			_held = path.get_file()
	return saved

static func _rows(data: String, list: String) -> Array:
	var rows: Variant = _saved(data, list).get("worlds")
	return rows if rows is Array else []

static func _lines(data: String, list: String) -> Array:
	return _rows(data, list).filter(func(row: Variant) -> bool: return row is Dictionary and row.get("id") is String and row.get("name") is String)

# back : remettre une liste comme elle était juste avant ; ses lignes sont connues, même si elle ne se lit plus.
static func _write_rows(data: String, list: String, rows: Array, back := false) -> bool:
	var kept := _saved(data, list)
	if not back and _stuck():
		return false
	kept.merge({"version": 1}, false)
	kept.worlds = rows
	return Copies._write_index(_index(data, list), kept)

# Illisible, elle est gardée à côté : ses mondes se retrouvent par leurs dossiers.
static func _keep_unreadable(data: String, list: String) -> void:
	var path := _index(data, list)
	var saved := Folders.read(path)
	if FileAccess.file_exists(path) and not saved.get("worlds") is Array and not (saved.is_empty() and Folders.Files.only_held(path)):
		_rename(path, path + ".illisible-" + Time.get_datetime_string_from_system().replace(":", "-"))

static func _rename(from: String, to: String) -> bool:
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(from), ProjectSettings.globalize_path(to)) == OK

static func _remove(path: String) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

static func _names(folder: String) -> Array:
	return Folders.names_in(folder)

static func _dictionary(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}

static func _array(value: Variant) -> Array:
	return value if value is Array else []

const FULL := "La liste des mondes n'a pas pu être enregistrée."
const NOT_PUT := "« %s » n'a pas pu être rangé : %s"
const USED := "« %s » est utilisé par un autre programme : fermer l'explorateur, puis réessayer."

# --- Vers les vrais dossiers ---

# PLAN : {"mondes": {identifiant: {"dossier": son adresse dans mondes/ avant la version plus ancienne, "liste", "sous", "nom", "nom_la_bas"}}, "introuvables":
# lignes de mondes introuvables, "vers": {identifiant: {"dossier": où il va, "liste", "sous"}}, "dossiers": {"liste/sous-dossier": vrai dossier}, "pret"}.
static func to_folders(data: String) -> bool:
	if not Folders.unsettled(data):
		return true
	for list: String in ["default", "secure", "versions"]:
		_keep_unreadable(data, list)
	# Plus « prête » pour une version plus ancienne, même si la suite rate : le joueur peut ouvrir le jeu quand même, et ranger d'autres mondes.
	var before := Folders.read(data.path_join(PLAN))
	if _is_held(data.path_join(PLAN), before):
		return false
	if before.erase("pret") and not Store.write_json(data.path_join(PLAN), before, true):
		last_error = "Impossible d'écrire dans le dossier de l'instance."
		return false
	# Dès maintenant, une version plus ancienne attend que ses mondes, et leurs copies, soient remis à leur place (settled).
	if not _mark(data, "", {}):
		return false
	if not Copies.protect(data.path_join(Folders.LIST), WHY):
		last_error = Copies.last_error
		return false
	var kept := Folders.read(data.path_join(OLD_FOLDERS))
	var state := Folders.read(data.path_join(PLAN))
	if _is_held(data.path_join(OLD_FOLDERS), kept) or _is_held(data.path_join(PLAN), state):
		return false
	if not _decide(data, kept, state):
		return false
	var plan: Dictionary = state.mondes
	var targets: Dictionary = state.vers
	for list: String in ["versions", "secure", "default"]:
		for line: Dictionary in _lines(data, list):
			if not _to_folder(data, list, line, targets[line.id].dossier, _dictionary(plan.get(line.id))):
				return false
	if _stuck():
		return false
	# Ce qui reste sans ligne : un déplacement coupé au milieu, ou une liste illisible.
	for list: String in ["versions", "secure", "default"]:
		if not _sweep(data, list, kept, state):
			return false
	if not _settle_exceptions(data, kept, targets):
		return false
	# Une ligne sans dossier, ou que cette version ne sait pas lire : gardée dans la liste principale, montrée « introuvable ».
	for list: String in ["versions", "secure"]:
		if not _add_rows(data, _rows(data, list).filter(func(row: Variant) -> bool: return not row is String)):
			return false
		# Les noms déjà écrits pour le launcher de la 0.1.3.3 restent jusqu'à refresh_names : arrêté ici, il ne dirait pas l'instance vide.
		var named := _rows(data, list).filter(func(row: Variant) -> bool: return row is String and list == "versions")
		if FileAccess.file_exists(_index(data, list)) and not _write_rows(data, list, named):
			_not_written()
			return false
		if named.is_empty():
			_remove(_index(data, list))
		_remove(_root(data, list))
	if not _add_rows(data, _array(state.get("introuvables")).filter(func(line: Variant) -> bool: return line is Dictionary)):
		return false
	_remove(data.path_join(OLD_FOLDERS))
	_remove(data.path_join(PLAN))
	Folders.refresh_names(data)
	if Folders.unsettled(data):
		last_error = "Il reste des fichiers dans les anciens dossiers des mondes."
		return false
	return true

# Des lignes de plus dans la liste principale ; un monde qui y est déjà (rangement repris au milieu) n'y va pas deux fois.
static func _add_rows(data: String, more: Array) -> bool:
	var ids := _lines(data, "default").map(func(line: Dictionary) -> String: return line.id)
	var fresh := more.filter(func(row: Variant) -> bool: return not row is Dictionary or not str(row.get("id", "")) in ids)
	if fresh.is_empty() or _write_rows(data, "default", _rows(data, "default") + fresh):
		return true
	_not_written()
	return false

# Où va chaque monde : tout est décidé et noté avant le premier déplacement, un rangement coupé au milieu finit donc pareil.
static func _decide(data: String, kept: Dictionary, state: Dictionary) -> bool:
	var subs := _dictionary(kept.get("folders"))
	var plan := _dictionary(state.get("mondes"))
	var names := _dictionary(state.get("dossiers"))
	var targets := _dictionary(state.get("vers"))
	# Les sous-dossiers du joueur, même vides ; ceux que ce programme a faits lui-même pour une ancienne version (le plan) n'en sont pas.
	var made := plan.values().map(func(each: Variant) -> String: return "%s/%s" % [_dictionary(each).get("liste"), _dictionary(each).get("sous")])
	for list: String in ["default", "secure", "versions"]:
		for sub: Variant in _array(subs.get(list)):
			if sub is String and not list + "/" + sub in made and _place_for(data, names, list, sub).is_empty():
				return false
	for list: String in ["versions", "secure", "default"]:
		for line: Dictionary in _lines(data, list):
			var sub := _sub_of(kept, list, line.id)
			var was := _dictionary(targets.get(line.id))
			if was.get("dossier") is String and str(was.get("liste")) == list and str(was.get("sous")) == sub:
				continue
			var place: Variant = _return_place(data, names, plan, list, sub, line.id)
			if place == null:
				return false
			targets[line.id] = {"dossier": place, "liste": list, "sous": sub}
	if _stuck():
		return false
	state.merge({"format": 1, "mondes": plan, "dossiers": names, "vers": targets}, true)
	state.erase("pret")
	if not Store.write_json(data.path_join(PLAN), state, true):
		last_error = "Impossible d'écrire dans le dossier de l'instance."
		return false
	for key: String in names:
		var place: String = names[key]
		if not _make(data, place):
			return false
		# Il a fallu un autre nom : l'ancien se retrouve si l'instance revient à une ancienne version.
		var sub := key.get_slice("/", 0)
		sub = key.trim_prefix(sub + "/")
		if not key.begins_with("=") and place.get_file() != folder_name(sub) and not sub.is_empty() and not _mark(data, place, {Folders.BEFORE: {"dossier": place.get_file(), "sous": sub}}):
			return false
	return true

static func _sub_of(kept: Dictionary, list: String, id: String) -> String:
	var sub: Variant = _dictionary(kept.get("placed")).get(id)
	return sub if sub is String and sub in _array(_dictionary(kept.get("folders")).get(list)) else ""

# Le dossier d'un monde : celui qu'il avait avant de passer par une ancienne version, s'il n'y a pas été rangé ailleurs ; sinon celui de sa liste. null : erreur.
static func _return_place(data: String, names: Dictionary, plan: Dictionary, list: String, sub: String, id: String) -> Variant:
	var was := _dictionary(plan.get(id))
	if was.get("dossier") is String and str(was.get("liste")) == list and str(was.get("sous")) == sub:
		return _clear_place(data, names, Folders.parent_of(was.dossier))
	if list == "default" and sub.is_empty():
		return ""
	# Rangé là-bas avec des mondes qui viennent d'un vrai dossier : il les suit.
	for each: Variant in plan.values():
		var other := _dictionary(each)
		if not sub.is_empty() and other.get("dossier") is String and str(other.get("liste")) == list and str(other.get("sous")) == sub:
			return _clear_place(data, names, Folders.parent_of(other.dossier))
	var place := _place_for(data, names, list, sub)
	return null if place.is_empty() else place

# Ce dossier, ou un autre nom si un monde l'a pris entre-temps : jamais un monde dans le dossier d'un autre.
static func _clear_place(data: String, names: Dictionary, place: String) -> String:
	var path := ""
	for part in place.split("/", false):
		var next := part if path.is_empty() else path.path_join(part)
		if names.get("=" + next) is String:
			next = names["=" + next]
		elif Folders.is_world(Folders.worlds_root(data).path_join(next)):
			var free := Folders.free_name(_names(Folders.worlds_root(data).path_join(path)), part)
			names["=" + next] = free if path.is_empty() else path.path_join(free)
			next = names["=" + next]
		path = next
	return path

# « Versions sécurisées/Été » pour un sous-dossier de cette liste ; "" : erreur. Le même à chaque fois (names, noté dans PLAN).
static func _place_for(data: String, names: Dictionary, list: String, sub: String) -> String:
	var parent := ""
	if list != "default":
		parent = make_main(data) if list == "versions" else _make_safe(data)
		if parent.is_empty() or sub.is_empty():
			return parent
	var key := list + "/" + sub
	if names.get(key) is String:
		return names[key]
	var used := names.values().map(func(each: Variant) -> String: return str(each).to_lower())
	var wanted := folder_name(sub)
	var name := wanted
	var number := 2
	while _is_taken(data, parent, name, used):
		name = "%s (%d)" % [wanted, number]
		number += 1
	names[key] = name if parent.is_empty() else parent.path_join(name)
	return names[key]

# Un sous-dossier d'avant ne prend jamais la place d'un monde, ni celle d'un dossier qui a des propriétés : ses mondes deviendraient protégés sans que le
# joueur l'ait demandé ; ou, dans une exception (0.1.3.6), ne le seraient plus. Un simple dossier du même nom sert.
static func _is_taken(data: String, parent: String, name: String, used: Array) -> bool:
	var place := name if parent.is_empty() else parent.path_join(name)
	if place.to_lower() in used or (parent.is_empty() and name.to_lower() in [Folders.OLD_NAME.to_lower(), Folders.SAFE_NAME.to_lower()]):
		return true
	var note := Folders.property(data, place)
	var folder := Folders.worlds_root(data).path_join(place)
	if Folders.is_world(folder) or Folders.unsure(folder.path_join(Folders.NOTE)) or Folders.guard_in(note) or not Folders.old_in(note).is_empty() or note.has(Folders.EXCEPT):
		return true
	return parent.is_empty() and _lines(data, "default").any(func(line: Dictionary) -> bool: return str(line.get("folder", line.id)).to_lower() == name.to_lower())

static func _make(data: String, place: String) -> bool:
	var folder := Folders.worlds_root(data).path_join(place)
	if Folders.Files.make_dirs(folder) and DirAccess.dir_exists_absolute(folder):
		return true
	last_error = "Le dossier « %s » n'a pas pu être créé." % place.get_file()
	return false

# « Versions sécurisées principale » : là où les anciens mondes vont tout seuls. Son chemin, ou "" (last_error).
static func make_main(data: String) -> String:
	for each: Dictionary in Folders.scan(data).folders:
		if each.old == Folders.MAIN:
			return each.path
	var path := _new_folder(data, Folders.OLD_NAME)
	return path if _make(data, path) and _mark(data, path, {Folders.OLD: Folders.MAIN}) else ""

# « Sécurisés », protégé : la liste du même nom dans les versions d'avant.
static func _make_safe(data: String) -> String:
	for each: Dictionary in Folders.scan(data).folders:
		if each.guard and not each.path.contains("/") and each.path.begins_with(Folders.SAFE_NAME):
			return each.path
	var path := _new_folder(data, Folders.SAFE_NAME)
	return path if _make(data, path) and _mark(data, path, {Folders.GUARD: true}) else ""

static func _mark(data: String, path: String, values: Dictionary) -> bool:
	if Folders.set_property(data, path, values):
		return true
	last_error = "Impossible d'écrire dans le dossier « %s »." % path.get_file()
	return false

# Un dossier vide de ce nom sert (fait, puis coupé avant sa propriété) ; jamais le dossier d'un monde, ni un dossier où le joueur a rangé quelque chose.
static func _new_folder(data: String, name: String) -> String:
	var folder := Folders.worlds_root(data).path_join(name)
	return name if not DirAccess.dir_exists_absolute(folder) or (_names(folder).is_empty() and not Folders.is_world(folder)) else Folders.free_name(_names(Folders.worlds_root(data)), name)

# Un nom de sous-dossier d'avant (n'importe quelles lettres) → un nom que Windows accepte.
static func folder_name(raw: String) -> String:
	var name := ""
	for letter in raw.strip_edges().left(MAX_SUB):
		name += "_" if letter in ":/\\?*\"|%<>" or letter.unicode_at(0) < 32 else letter
	name = name.lstrip(".").rstrip(" .")
	if name.is_empty():
		name = "Dossier"
	return name + "_" if name.to_lower() == Folders.COPIES_INSIDE else Folders.Files.allowed(name)

# Un monde de cette liste va dans ce dossier de mondes/. Son dossier manque : sa ligne reste, rien n'est recréé. was : ce qu'en dit le plan ({} : rien).
static func _to_folder(data: String, list: String, line: Dictionary, place: String, was: Dictionary) -> bool:
	var name := str(line.get("folder", line.id))
	var from := _root(data, list).path_join(name)
	if name.is_empty() or name.begins_with(".") or name != name.get_file() or not DirAccess.dir_exists_absolute(from):
		return true
	# monde.json sait tout de lui avant que sa ligne ne s'en aille. Illisible : sa ligne en refait un, l'ancien est gardé à côté.
	var stays := list == "default" and place.is_empty()
	var base := Folders.read(from.path_join(Store.BASE_FILE))
	if stays and base.get(Store.PLACE) is String:
		return true
	if _is_held(from.path_join(Store.BASE_FILE), base, name):
		return false
	if base.is_empty() and FileAccess.file_exists(from.path_join(Store.BASE_FILE)):
		_rename(from.path_join(Store.BASE_FILE), from.path_join(Store.BASE_FILE) + ".illisible-" + Time.get_datetime_string_from_system().replace(":", "-"))
	var item := Store.item_of(base)
	item.merge(line, true)
	# Ce que cette version n'y comprend pas, une plus ancienne n'a pas pu le changer : monde.json a raison (0.1.3.11, #495).
	load(TREE).give_back(item, Store.item_of(base))
	item.folder = name
	# Pas renommé là-bas : il retrouve son nom et celui de son dossier, même si l'ancienne version n'en voulait pas.
	var wanted := name
	if was.get("nom") is String and str(was.get("nom_la_bas")) == line.name:
		item.name = was.nom
		if was.get("dossier") is String and Folders.parent_of(was.dossier) == place:
			wanted = was.dossier.get_file()
	if not Copies.write_whole(from, item):
		last_error = NOT_PUT % [line.name, Folders.Files.why_not(from)]
		return false
	if stays:
		return true
	# Son nom d'abord, sans rien d'autre, dans la liste que compte le launcher de la 0.1.3.3 : arrêté ici, il ne dirait pas l'instance vide.
	var named := _rows(data, "versions")
	var rows := _rows(data, list)
	var short := place.path_join(wanted).replace("/", " › ") if not place.is_empty() else wanted
	if (list != "versions" and not _write_rows(data, "versions", named + [short])) or not _write_rows(data, list,
			rows.filter(func(row: Variant) -> bool: return not row is Dictionary or str(row.get("id")) != line.id) + ([short] if list == "versions" else [])):
		_not_written()
		return false
	if _move(data, from, place, wanted):
		return true
	# Son dossier n'a pas bougé (ouvert ailleurs) : sa ligne revient, une ancienne version le voit encore.
	_write_rows(data, list, rows, true)
	if list != "versions":
		_write_rows(data, "versions", named, true)
	return false

# Un nom libre dans ce dossier ; ce n'est pas le joueur qui l'a renommé (note_next).
static func _move(data: String, from: String, place: String, wanted: String) -> bool:
	var home := Folders.worlds_root(data).path_join(place) if not place.is_empty() else Folders.worlds_root(data)
	var name := wanted
	if name.to_lower() in Folders.taken_in(home).map(func(each: String) -> String: return each.to_lower()):
		name = Folders.free_name(Folders.taken_in(home), name)
	if not _make(data, place):
		return false
	if name != from.get_file() and not Copies.note_next(from, name):
		last_error = NOT_PUT % [from.get_file(), Folders.Files.why_not(from)]
		return false
	if not _rename(from, home.path_join(name)):
		last_error = USED % from.get_file()
		return false
	return true

# Les mondes de cette liste qui n'ont pas de ligne : un déplacement coupé au milieu, dans un sens ou dans l'autre, ou une liste illisible.
static func _sweep(data: String, list: String, kept: Dictionary, state: Dictionary) -> bool:
	var listed := []
	for each: String in ["default", "secure", "versions"]:
		listed.append_array(_lines(data, each).map(func(line: Dictionary) -> String: return line.id))
	if _stuck():
		return false
	for name: String in _names(_root(data, list)):
		var from := _root(data, list).path_join(name)
		var base := Folders.read(from.path_join(Store.BASE_FILE))
		if _is_held(from.path_join(Store.BASE_FILE), base, name):
			return false
		var id := str(base.get("id", ""))
		var target := _dictionary(state.vers.get(id))
		var was := _dictionary(state.mondes.get(id))
		var place := ""
		if target.get("dossier") is String:
			place = target.dossier
		elif was.get("dossier") is String:
			place = _clear_place(data, state.dossiers, Folders.parent_of(was.dossier))
		elif list != "default" or not _sub_of(kept, list, id).is_empty():
			place = _place_for(data, state.dossiers, list, _sub_of(kept, list, id))
			if place.is_empty():
				return false
		if list == "default":
			# Directement dans mondes/ : un dossier du joueur, un monde de la liste, ou un monde à sa place.
			if id.is_empty() or id in listed or place.is_empty():
				continue
		elif _names(from).is_empty() and Folders.names_in(from, true).is_empty():
			_remove(from)
			continue
		if not _move(data, from, place, was.dossier.get_file() if was.get("dossier") is String and Folders.parent_of(was.dossier) == place else name):
			return false
	return true

# Les anciens mondes que le joueur a gardés dans « Par défaut » : ceux qui arrivent directement dans mondes/ y restent ; dans un dossier, rien ne les range.
static func _settle_exceptions(data: String, kept: Dictionary, targets: Dictionary) -> bool:
	var ids := _array(Folders.property(data, "").get(Folders.STAY))
	for id: Variant in _array(kept.get("exceptions")):
		if id is String and not id in ids and str(_dictionary(targets.get(id)).get("dossier", "")).is_empty():
			ids.append(id)
	return ids.is_empty() or _mark(data, "", {Folders.STAY: ids})

# --- Vers les trois listes, pour une version plus ancienne ---

static func to_lists(data: String, version: String) -> bool:
	# Le catalogue d'abord : identifiants tous différents, monde.json complets, copies à leur place.
	var tree: RefCounted = load(TREE).new(data.path_join(Folders.LIST))
	if not Copies.protect(data.path_join(Folders.LIST), WHY):
		last_error = Copies.last_error
		return false
	# Tenu par un autre programme, un monde n'est pas dans le catalogue : il resterait dans son dossier, où l'ancienne version ne le cherche pas. La liste non plus :
	# ses lignes sans dossier y resteraient, et seraient recommencées vides.
	if not tree.held.is_empty() or tree._list_held:
		last_error = USED % (Folders.LIST if tree.held.is_empty() else tree.held[0])
		return false
	# Un monde glissé dans le dossier d'un autre : une ancienne version ne le verrait pas, et l'effacerait avec l'autre.
	if not tree.take_out() or not _no_copies_folder(tree):
		last_error = tree.last_error
		return false
	var shelves := not Launcher.older(version, SHELVES)
	var state := {"format": 1, "mondes": {}, "introuvables": tree._lost}
	var subs := {"default": [], "secure": [], "versions": []}
	var placed := {}
	var names := {"default": [], "versions": []}
	var moves := []
	# Chemin d'un dossier → son nom dans une liste d'avant (un seul niveau).
	var flat := {}
	for item: Dictionary in tree.worlds:
		if tree.places[item.id].is_empty():
			names.default.append(item.name.to_lower())
	for each: Dictionary in _leaving(tree):
		var item: Dictionary = each.item
		var old: Dictionary = tree.old_of(each.place)
		var list := "versions" if shelves and not old.is_empty() else "default"
		var path: String = each.place
		if list == "versions" and old.value == Folders.MAIN:
			path = path.trim_prefix(old.from).trim_prefix("/")
		var sub: String = "" if path.is_empty() else flat.get(list + "/" + path, "")
		if sub.is_empty() and not path.is_empty():
			sub = _flat_name(data, each.place, path, subs[list])
			flat[list + "/" + path] = sub
			subs[list].append(sub)
		if not sub.is_empty():
			placed[item.id] = sub
		# Deux mondes du même nom dans une liste : une ancienne version n'en montrerait qu'un.
		var name := Copies._free_name(item.name, names[list])
		names[list].append(name.to_lower())
		state.mondes[item.id] = {"dossier": each.place.path_join(each.folder.get_file()), "liste": list, "sous": sub, "nom": item.name, "nom_la_bas": name}
		moves.append([item, list, each.folder, name])
	if _stuck():
		return false
	# Dans « Par défaut », la 0.1.3.3 rangerait ailleurs un ancien monde que le joueur a mis dans un de ses dossiers.
	var stays: Array = tree.stays + state.mondes.keys().filter(func(id: String) -> bool: return state.mondes[id].liste == "default" and not id in tree.stays)
	if not Store.write_json(data.path_join(PLAN), state, true) or not Store.write_json(data.path_join(OLD_FOLDERS), {"version": 1, "folders": subs, "placed": placed, "exceptions": stays}):
		last_error = "Impossible d'écrire dans le dossier de l'instance."
		return false
	# Un monde introuvable sort de la liste avant tout le reste : l'ancienne version le recréerait vide. Le plan le garde.
	var lost := _array(state.introuvables).map(func(line: Dictionary) -> String: return str(line.id))
	if not lost.is_empty() and not _write_rows(data, "default", _rows(data, "default").filter(func(row: Variant) -> bool: return not row is Dictionary or not str(row.get("id", "")) in lost)):
		_not_written()
		return false
	for each: Array in moves:
		if not _to_list(data, each[0], each[1], each[2], each[3]):
			return false
	# Les autres versions du jeu ne lisent que des noms de dossiers propres (« nul.1_ », donné par l'une d'elles, n'en est pas un : elles cacheraient ce monde).
	for item: Dictionary in tree.worlds:
		if tree.places[item.id].is_empty() and Store.clean_folder_name(item.folder) != item.folder and not _to_list(data, item, "default", tree.world_folder(item.id), item.name):
			return false
	# Les simples noms : seulement ceux que l'ancienne version ne verra pas (dossiers protégés).
	var hidden: Array = Folders.scan(data).worlds.filter(func(each: Dictionary) -> bool: return not each.inside.is_empty()).map(func(each: Dictionary) -> String: return each.path.replace("/", " › "))
	var rows := _lines(data, "versions")
	if (not (rows + hidden).is_empty() or FileAccess.file_exists(_index(data, "versions"))) and not _write_rows(data, "versions", rows + hidden):
		_not_written()
		return false
	if not Launcher.older(version, COPIES_SINCE):
		for list: String in ["default", "versions"]:
			for line: Dictionary in _lines(data, list):
				var folder := _root(data, list).path_join(str(line.get("folder", line.id)))
				if DirAccess.dir_exists_absolute(folder) and not Copies.put_inside(data, folder, line.id):
					last_error = Copies.last_error
					return false
	# Revenu dans son dossier entre-temps (une 0.1.3.3 ou l'explorateur) : l'ancienne version ne le verrait pas.
	for each: Array in moves:
		if FileAccess.file_exists(each[2].path_join(Store.BASE_FILE)):
			last_error = "« %s » est revenu dans son dossier pendant le rangement : réessayer." % each[0].name
			return false
	if _stuck():
		return false
	# En tout dernier : l'ancienne version peut ouvrir l'instance.
	state.pret = _kind(version)
	if not Store.write_json(data.path_join(PLAN), state, true):
		last_error = "Impossible d'écrire dans le dossier de l'instance."
		return false
	return true

# Un dossier nommé « copies » (fait dans l'explorateur) : la 0.1.3.2 et la 0.1.3.3 prennent ses mondes pour des copies de sécurité, et proposent de les effacer.
static func _no_copies_folder(tree: RefCounted) -> bool:
	while true:
		var found: Array = tree.folders.filter(func(each: Dictionary) -> bool: return each.path.get_file().to_lower() == Folders.COPIES_INSIDE)
		if found.is_empty():
			return true
		var path: String = found[0].path
		var beside: Array = tree.folders_in(Folders.parent_of(path)).map(func(other: Dictionary) -> String: return other.path.get_file())
		if tree.arrange_folder(path, Folders.free_name(beside, folder_name(path.get_file())), Folders.parent_of(path)).is_empty():
			return false
	return false

# Les mondes qui sortent de leur dossier : [{"item", "place", "folder"}]. Pas ceux d'un dossier protégé. Un monde d'une version plus récente, si : la
# 0.1.3.3 le montre aussi, sans l'ouvrir.
static func _leaving(tree: RefCounted) -> Array:
	var result := []
	for item: Dictionary in tree.worlds:
		if not tree.places[item.id].is_empty() and not tree.guarded(item.id):
			result.append({"item": item, "place": tree.places[item.id], "folder": tree.world_folder(item.id)})
	for each: Dictionary in tree.blocked:
		if each.why == "future" and not each.place.is_empty() and tree.guard_of(each.place).is_empty():
			var base := Folders.read(each.folder.path_join(Store.BASE_FILE))
			if base.is_empty():
				_held = each.name
				continue
			var item := Store.item_of(base)
			item.folder = each.folder.get_file()
			result.append({"item": item, "place": each.place, "folder": each.folder})
	return result

# « Souvenirs - Été », 32 lettres au plus, jamais deux fois le même ; ou le nom qu'il avait déjà dans cette liste.
static func _flat_name(data: String, place: String, path: String, taken: Array) -> String:
	var lowered := taken.map(func(each: String) -> String: return each.to_lower())
	var before := _dictionary(Folders.property(data, place).get(Folders.BEFORE))
	if not path.contains("/") and before.get("sous") is String and str(before.get("dossier")) == path and not before.sous.to_lower() in lowered:
		return before.sous
	var base := path.replace("/", " - ")
	var name := base.left(MAX_SUB).strip_edges()
	var number := 2
	while name.to_lower() in lowered:
		var end := " (%d)" % number
		name = base.left(MAX_SUB - end.length()) + end
		number += 1
	return name

# D'abord son dossier, puis sa ligne. name : le sien dans cette liste.
static func _to_list(data: String, item: Dictionary, list: String, from: String, name: String) -> bool:
	var root := _root(data, list)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(root))
	var line := item.duplicate(true)
	line.name = name
	line.folder = Store.unique_folder_name(name, _names(root))
	var rows := _rows(data, list)
	if _stuck():
		return false
	# Déjà dans cette liste, sous un nom que l'ancienne version refuserait : sa ligne s'en va d'abord.
	var others := rows.filter(func(row: Variant) -> bool: return not row is Dictionary or str(row.get("id")) != item.id)
	if others.size() != rows.size() and not _write_rows(data, list, others):
		_not_written()
		return false
	if not Copies.note_next(from, line.folder):
		last_error = NOT_PUT % [item.name, Folders.Files.why_not(from)]
		return false
	if not _rename(from, root.path_join(line.folder)):
		if others.size() != rows.size():
			_write_rows(data, list, rows, true)
		last_error = USED % item.name
		return false
	if not _write_rows(data, list, others + [line]):
		_not_written()
		return false
	return true

# --- Une copie venue d'ailleurs (world_copies.gd : send) : elle garde sa place ---

# Le dossier de mondes/ où elle va, fait s'il le faut ("" : directement dans mondes/).
# known : les places déjà trouvées pour les mondes d'avant, dans la même copie.
static func place_in(data: String, from_index: String, at: Dictionary, known_places := {}) -> String:
	if at.has("inside"):
		var where: String = from_index + "|" + at.inside
		if not known_places.has(where):
			known_places[where] = _same_place(data, from_index.get_base_dir(), at.inside)
		return known_places[where]
	var kept := Folders.read(Copies.folders_file(from_index))
	var sub: Variant = kept.placed.get(at.item.id, "") if kept.get("placed") is Dictionary else ""
	var known: Variant = kept.folders.get(at.list) if kept.get("folders") is Dictionary else null
	if not sub is String or not known is Array or not sub in known:
		sub = ""
	if at.list == "default" and sub.is_empty():
		return ""
	var key: String = "%s|%s/%s" % [from_index, at.list, sub]
	if not known_places.has(key):
		var place := _sent_place(data, at.list, sub)
		known_places[key] = place if _make(data, place) else ""
	return known_places[key]

# Le vrai dossier d'un sous-dossier d'une autre instance : celui d'une copie d'avant, ou un nouveau.
static func _sent_place(data: String, list: String, sub: String) -> String:
	var parent := "" if list == "default" else (make_main(data) if list == "versions" else _make_safe(data))
	var wanted := folder_name(sub) if not sub.is_empty() else ""
	if wanted.is_empty():
		return parent
	for each: Dictionary in Folders.scan(data).folders.filter(func(folder: Dictionary) -> bool: return folder.no.is_empty()):
		var before := _dictionary(Folders.property(data, each.path).get(Folders.BEFORE))
		if Folders.parent_of(each.path) == parent and str(before.get("sous", "")) == sub and str(before.get("dossier")) == each.path.get_file():
			return each.path
	var name := wanted
	var number := 2
	while _is_taken(data, parent, name, []):
		name = "%s (%d)" % [wanted, number]
		number += 1
	var place := name if parent.is_empty() else parent.path_join(name)
	if name != wanted and _make(data, place):
		_mark(data, place, {Folders.BEFORE: {"dossier": name, "sous": sub}})
	return place

static func _same_place(data: String, source: String, inside: String) -> String:
	if inside.is_empty():
		return ""
	var place := ""
	var path := ""
	for name in inside.split("/"):
		path = name if path.is_empty() else path.path_join(name)
		var property := Folders.property(source, path)
		if Folders.old_in(property) == Folders.MAIN:
			place = make_main(data)
			continue
		var next := name if place.is_empty() else place.path_join(name)
		# Un monde porte déjà ce nom là-bas : la copie s'arrête au dossier d'au-dessus.
		if Folders.is_world(Folders.worlds_root(data).path_join(next)):
			break
		var fresh := not DirAccess.dir_exists_absolute(Folders.worlds_root(data).path_join(next))
		if not _make(data, next):
			break
		if fresh:
			property.erase("format")
			property.erase(Folders.BEFORE)
			# Une exception qui vaut là-bas suit, avec sa nouvelle adresse.
			var found: Array = Folders.scan(source).folders if property.has(Folders.EXCEPT) else []
			property.merge(Folders.only_no(property, Folders.no_in(property, path).filter(func(key: String) -> bool: return Folders.rules(found, key).get(path, {}).get("no") == path), place), true)
			_mark(data, next, property)
		place = next
	return place

# Un ancien monde que le joueur garde exprès avec les autres le reste dans sa nouvelle instance.
static func keep_exception(data: String, from_index: String, at: Dictionary, id: String) -> void:
	var kept: Variant = Folders.property(from_index.get_base_dir(), "").get(Folders.STAY) if at.has("inside") else Folders.read(Copies.folders_file(from_index)).get("exceptions")
	if kept is Array and at.item.id in kept:
		var stays: Variant = Folders.property(data, "").get(Folders.STAY)
		Folders.set_property(data, "", {Folders.STAY: (stays if stays is Array else []) + [id]})
