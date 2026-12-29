extends RefCounted
# Les raccourcis de mondes (OrbMeka Bureau 0.3, #451, demande de l'utilisateur) : le même monde, montré dans plusieurs instances. Un raccourci est une porte : le monde
# reste dans son instance, et ne s'ouvre jamais que là, avec elle. Ici, seulement les petits fichiers : lire, écrire, retrouver le vrai monde, dire qui y mène.
# - <instance>/raccourcis/<nom>.raccourci.json, un fichier à nous, jamais un lien de Windows (une ancienne version effacerait le vrai monde en le suivant). Hors de
#   mondes/ et des listes : aucune version d'avant ne le voit, ne le prend pour un monde, ni n'en refait un vide à sa place ;
# - dedans : {"format", "monde": l'identifiant du monde, "instance": la date de création de la sienne}, qui le désignent ; puis des indices, remis à jour en passant :
#   "nom", "instance_nom", "vient_de": l'adresse de l'instance à partir de Instances.root, "place": celle du monde dans mondes/ ; et "dossier": où le montrer ici.
# Sécurité des mondes : rien ici n'écrit dans l'instance du vrai monde, ni même n'y remet un .tmp à sa place (Folders.still) ; introuvable, un monde n'est jamais
# refait ; supprimer un raccourci n'enlève que son fichier. Une copie garde l'identifiant du monde : l'instance compte autant que lui.
# Rien du jeu n'est chargé ici : le bureau s'en sert aussi. Une instance : toujours l'adresse de son vrai dossier.
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Files = preload("res://scripts/launcher/safe_files.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const TRASH := "res://scripts/launcher/trash_bin.gd"
const FOLDER := "raccourcis"
const ENDING := ".raccourci.json"
# Plus grand : une version plus récente l'a écrit autrement. Montré, jamais suivi, récrit ni supprimé ici.
const FORMAT := 1
const MAX_NAME := 40

# Où en est le vrai monde (find). THERE : à sa place, il peut s'ouvrir là-bas.
const THERE := "là"
# Lui, ou son instance ("whole"), est dans la Poubelle.
const BINNED := "poubelle"
const GONE := "introuvable"
# Un dossier copié dans l'explorateur : plusieurs sont peut-être le bon ("choices"), au joueur de dire lequel.
const TWINS := "en double"
# Un disque débranché, un fichier tenu : rien n'est perdu, réessayer.
const LATER := "plus tard"
# Il est là, et ne peut pas s'ouvrir tel quel : son instance le dira mieux (« Réparer », ranger plus haut).
const DAMAGED := "abîmé"
# Chez un autre joueur (#271) : rien n'en est dit de plus.
const HIDDEN := "autre joueur"
# Son instance est revenue à une version d'avant les vrais dossiers de mondes, qui ne dit pas quand elle est ouverte : seulement par OrbMeka Bureau.
const OLD := "trop ancienne"
# Son instance, ou ce raccourci, a été rangé par une version plus récente.
const NEWER := "plus récente"
const UNREADABLE := "illisible"

# La première version du jeu qui les montre dans « Mes mondes » (#497). OrbMeka Bureau 0.3 sort avant elle : dans une instance plus ancienne, on ne les voit
# que dans « Stockage » (#502, choix de l'utilisateur, 29.12 : « Instances » ne montre pas les mondes). Le jour où elle y passe, ils apparaissent dans le jeu.
const SHOWN_SINCE := "0.1.3.11"

const NOT_KEPT := "Impossible d'écrire le raccourci : disque plein, antivirus ou droits du dossier."

const NOT_OLD := "Pas de raccourci vers les mondes des anciennes versions du jeu : seulement une copie."

static var last_error := ""

static func _said(wrong: String) -> bool:
	last_error = wrong
	return wrong.is_empty()

# Regarder sans rien remettre à sa place : l'autre instance est peut-être ouverte.
static func _still(action: Callable) -> Variant:
	var before := Folders.still
	Folders.still = true
	var result: Variant = action.call()
	Folders.still = before
	return result

# --- Les raccourcis d'une instance ---

static func folder(home: String) -> String:
	return home.path_join(FOLDER)

# Le dossier remplacé par un lien : ce qu'il y a derrière n'est pas à nous.
static func _usable(home: String) -> bool:
	return Instances.on() and home.begins_with(Instances.root + "/") and not Instances._is_link(folder(home))

# Par nom : [{"file": son adresse, "id", "born", "name", "instance_name", "from", "place", "inside", "state": "", UNREADABLE ou NEWER}].
static func list(home: String) -> Array:
	if not _usable(home):
		return []
	# Arrêté juste avant de prendre sa place, un raccourci n'a que son .tmp : écrit en entier, il se lit aussi (Folders.read).
	var names := []
	for name: String in Folders.names_in(folder(home), true):
		if name.trim_suffix(".tmp").ends_with(ENDING) and not name.trim_suffix(".tmp") in names:
			names.append(name.trim_suffix(".tmp"))
	names.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	return _still(func() -> Array: return names.map(func(name: String) -> Dictionary: return _read(folder(home).path_join(name))))

static func _read(file: String) -> Dictionary:
	var note := Folders.read(file)
	var text := func(key: String) -> String: return note[key] if note.get(key) is String else ""
	var result := {"file": file, "id": text.call("monde"), "born": text.call("instance"), "name": text.call("nom"), "instance_name": text.call("instance_nom"),
		"from": text.call("vient_de"), "place": text.call("place"), "inside": text.call("dossier"), "state": ""}
	if Instances._layout_in(note, "format") > FORMAT:
		result.state = NEWER
	elif result.id.is_empty() or result.born.is_empty():
		result.state = UNREADABLE
	if result.name.is_empty():
		result.name = file.get_file().trim_suffix(ENDING)
	return result

# --- Retrouver le vrai monde ---

# cache : le même {} pour toute une liste ; chaque instance n'y est lue qu'une fois. Rend {"state", "whole", "instance": son adresse, "instance_name", "version": celle de
# l'instance, "folder": celui du monde, "name", "place", "trouble": pourquoi il est DAMAGED (world_folders.gd : scan), "choices": [{"instance", "instance_name", "folder", "name"}]}.
# choices, pour TWINS, GONE, et BINNED s'il en reste une copie : là où un monde a le même identifiant (une copie, sans doute) ; jamais pris sans que le joueur l'ait choisi (aim).
static func find(shortcut: Dictionary, cache := {}) -> Dictionary:
	var found := {"state": shortcut.state, "whole": false, "instance": "", "instance_name": shortcut.instance_name, "version": "", "folder": "", "name": shortcut.name, "place": shortcut.place,
		"trouble": "", "choices": []}
	if shortcut.state.is_empty():
		_still(_find.bind(shortcut, cache, found))
	return found

static func _find(shortcut: Dictionary, cache: Dictionary, found: Dictionary) -> void:
	var living := _living(cache)
	var address := Instances.root.path_join(shortcut.from) if not shortcut.from.is_empty() else ""
	var same := living.keys().filter(func(path: String) -> bool: return living[path] == shortcut.born)
	# Sa fiche refaite a perdu sa date : son adresse, et le monde dedans, la désignent encore. Une autre date : une autre instance, mise là depuis.
	if living.get(address, "?") == "":
		same.append(address)
	# Lu une seule fois : c'est lui, presque toujours.
	var worlds := {}
	for each: String in same:
		worlds[each] = _world(each, shortcut, cache)
	var holders := same.filter(func(each: String) -> bool: return not worlds[each].is_empty())
	var path := ""
	if address in holders:
		path = address
	elif holders.size() == 1 and same.size() == 1:
		# Une autre de cette date est dans la Poubelle : celle-ci en est une copie, faite dans l'explorateur. Proposée, jamais prise à sa place.
		var thrown := _in_bin(shortcut, cache)
		if not thrown.is_empty():
			found.state = BINNED
			found.whole = thrown == Instances.NOTE
			_offer(found, holders, shortcut, cache)
			return
		path = holders[0]
	if not path.is_empty():
		_tell(found, path, worlds[path])
		return
	if not holders.is_empty():
		found.state = TWINS
		_offer(found, holders, shortcut, cache)
		return
	var there: String = address if address in same else (same[0] if same.size() == 1 else "")
	if not there.is_empty():
		found.instance = there
		found.instance_name = Instances.name_of(there)
		# Son monde.json ne dit plus son identifiant, mais un monde est toujours là où il était.
		var hurt := _worlds(there, cache).filter(func(each: Dictionary) -> bool: return each.path == shortcut.place and each.state == "damaged")
		if not hurt.is_empty():
			_tell(found, there, hurt[0])
			return
	# Une fiche tenue à cet instant (un antivirus) ne dit pas sa date : c'est peut-être elle, déplacée.
	var silent := living.keys().any(func(each: String) -> bool: return living[each] == "" and Instances._held_file(each.path_join(Instances.NOTE)))
	if (not there.is_empty() and _closed(there)) or (there.is_empty() and (silent or Instances._is_away(address))):
		found.state = LATER
		return
	var binned := _in_bin(shortcut, cache)
	if not binned.is_empty():
		found.state = BINNED
		found.whole = binned == Instances.NOTE
		return
	found.state = GONE
	found.whole = there.is_empty()
	_offer(found, living.keys(), shortcut, cache)

# Ce qu'est ce monde, dans cette instance-là.
static func _tell(found: Dictionary, path: String, world: Dictionary) -> void:
	found.instance = path
	if not Instances.shown(path):
		found.merge({"state": HIDDEN, "instance": "", "instance_name": ""}, true)
		return
	found.merge({"instance_name": Instances.name_of(path), "version": Instances.version_of(path), "folder": Folders.worlds_root(path).path_join(world.path), "place": world.path}, true)
	if world.state != "damaged":
		found.name = str(world.base.get("nom", found.name))
	# Le numéro de rangement seul décide : une version du jeu plus récente que ce bureau est normale (#495).
	if not load(Instances.KNOWN).why_not(path).is_empty():
		found.state = NEWER
	elif Instances._held_file(path.path_join(Instances.NOTE)):
		found.state = LATER
	elif Instances.unsure(path) or not world.state.is_empty():
		found.state = DAMAGED
		found.trouble = world.state
	else:
		found.state = THERE if Folders.knows(found.version) else OLD

static func _offer(found: Dictionary, paths: Array, shortcut: Dictionary, cache: Dictionary) -> void:
	for path: String in paths:
		var world := _world(path, shortcut, cache)
		if not world.is_empty() and Instances.shown(path):
			found.choices.append({"instance": path, "instance_name": Instances.name_of(path), "folder": Folders.worlds_root(path).path_join(world.path), "name": str(world.base.get("nom", ""))})

# {chemin: sa date de création}, celles des autres joueurs aussi.
static func _living(cache: Dictionary) -> Dictionary:
	if not cache.has("living"):
		cache.living = {}
		for path: String in Instances._all():
			cache.living[path] = str(Instances._read_note(path).get("creation", ""))
	return cache.living

static func _worlds(path: String, cache: Dictionary) -> Array:
	var kept: Dictionary = cache.get_or_add("worlds", {})
	if not kept.has(path):
		kept[path] = Folders.scan(path).worlds
	return kept[path]

# Deux fois le même identifiant dans une instance (dossier copié dans l'explorateur) : là où il était d'abord ; le jeu, là-bas, décide lui-même qui le garde.
# wanted : son "id", et "place", où il était.
static func _world(path: String, wanted: Dictionary, cache: Dictionary) -> Dictionary:
	var there := _at_place(path, wanted)
	if not there.is_empty():
		return there
	var same := _worlds(path, cache).filter(func(each: Dictionary) -> bool: return str(each.base.get("id", "")) == wanted.id)
	for each: Dictionary in same:
		if each.path == wanted.get("place", ""):
			return each
	return same[0] if not same.is_empty() else {}

# Toujours là où il était, comme presque toujours : un seul fichier à lire, au lieu de tous les mondes de là-bas (5 raccourcis, 100 mondes : 70 ms). {} : à chercher.
# Un nom écrit à la main n'emmène jamais hors de mondes/, ni à travers un lien.
static func _at_place(path: String, wanted: Dictionary) -> Dictionary:
	var place := str(wanted.get("place", ""))
	var folder := Folders.worlds_root(path)
	if place.is_empty() or place.contains("\\") or place.contains(":") or place.get_file().to_lower() in Folders.PARTS:
		return {}
	for part: String in place.split("/"):
		folder = folder.path_join(part)
		if part.is_empty() or part.begins_with(".") or Instances._is_link(folder):
			return {}
	var base := Folders.read(folder.path_join(Folders.BASE))
	if base.get("id") != wanted.id or not base.get("nom") is String or not (base.get("graine") is float or base.get("graine") is int) or Folders.too_deep(folder):
		return {}
	return {"path": place, "inside": Folders.parent_of(place), "base": base, "state": ""}

# Là, mais ses mondes ne se lisent pas maintenant.
static func _closed(path: String) -> bool:
	var worlds := Folders.worlds_root(path)
	return Instances._held_file(path.path_join(Instances.NOTE)) or (DirAccess.dir_exists_absolute(worlds) and DirAccess.open(worlds) == null)

# Folders.BASE : lui seul ; Instances.NOTE : avec son instance ; "" : pas dans la Poubelle.
static func _in_bin(shortcut: Dictionary, cache: Dictionary) -> String:
	if not cache.has("bin"):
		var bin: GDScript = load(TRASH)
		cache.bin = bin._names().map(func(name: String) -> Dictionary: return bin._look(name)).filter(func(each: Dictionary) -> bool: return each.sure and not each.thing.is_empty())
		cache.bin = cache.bin.map(func(each: Dictionary) -> Array: return [each.note.genre == bin.INSTANCE, str(each.note.get("creation", "")), str(each.note.get("id", ""))])
	if [false, shortcut.born, shortcut.id] in cache.bin:
		return Folders.BASE
	return Instances.NOTE if cache.bin.any(func(each: Array) -> bool: return each[0] and each[1] == shortcut.born) else ""

# --- Qui mène à ce monde ? ---

# Les raccourcis vers ce monde, ou vers n'importe quel monde de cette instance (id : ""), pour le dire avant de supprimer, jeter ou déplacer : [{"file", "home",
# "home_name", "name", "id", "shown": faux chez un autre joueur}].
static func to(path: String, id := "", cache := {}) -> Array:
	var result := []
	# Pour tous les endroits de « Stockage » : les raccourcis lus, et chacun suivi, une seule fois.
	var lists: Dictionary = cache.get_or_add("lists", {})
	for home: String in _living(cache):
		if not lists.has(home):
			lists[home] = list(home)
		for shortcut: Dictionary in lists[home]:
			if shortcut.state.is_empty() and (id.is_empty() or shortcut.id == id) and _leads(shortcut, path, cache):
				result.append({"file": shortcut.file, "home": home, "home_name": Instances.name_of(home), "name": shortcut.name, "id": shortcut.id, "shown": Instances.shown(home)})
	return result

# Celui d'un autre joueur aussi : find ne dit pas où il mène, l'adresse et la date, si.
static func _leads(shortcut: Dictionary, path: String, cache: Dictionary) -> bool:
	var kept: Dictionary = cache.get_or_add("found", {})
	if not kept.has(shortcut.file):
		kept[shortcut.file] = find(shortcut, cache)
	var found: Dictionary = kept[shortcut.file]
	return found.instance == path or (found.state == HIDDEN and _living(cache).get(path, "") == shortcut.born)

# « Famille », « Essais » et une instance d'un autre joueur : les noms à dire. [] : aucun.
static func homes_of(shortcuts: Array) -> Array:
	var names := []
	for each: Dictionary in shortcuts:
		var name: String = "« %s »" % each.home_name if each.shown else "chez un autre joueur"
		if not name in names:
			names.append(name)
	return names

# À dire avant de supprimer ce monde ou cette instance ; "" : aucun raccourci n'y mène.
static func warning(path: String, id := "") -> String:
	var names := homes_of(to(path, id)) if Instances.on() and not path.is_empty() else []
	return "" if names.is_empty() else "Des raccourcis y mènent, dans : %s. Ils restent, sans rien ouvrir." % ", ".join(names)

# Une instance dans cette version du jeu montre-t-elle ses raccourcis ?
static func shown_in(version: String) -> bool:
	return Launcher.valid_version(version) and not Launcher.older(version, SHOWN_SINCE)

# --- Écrire ---

# Un raccourci dans l'instance home, vers le monde id de l'instance path. inside : le dossier de « Mes mondes » où le montrer. Renvoie son fichier, celui qui y est déjà
# si c'est le même monde, ou "" (last_error).
static func make(home: String, path: String, id: String, inside := "") -> String:
	var world := _aimed(home, path, id)
	if world.is_empty():
		return ""
	var born := str(Instances._read_note(path).get("creation", ""))
	for each: Dictionary in list(home):
		if each.state.is_empty() and each.id == id and each.born == born:
			return each.file
	var name := Files.allowed(Files.short(str(world.base.nom).strip_escapes().validate_filename().strip_edges(), MAX_NAME).strip_edges())
	var taken := Folders.names_in(folder(home), true).map(func(file: String) -> String: return file.to_lower())
	var file := ""
	for number in range(1, 1000):
		file = ("monde" if name.is_empty() else name) + ("" if number == 1 else " (%d)" % number) + ENDING
		if not file.to_lower() in taken and not (file + ".tmp").to_lower() in taken:
			break
	file = folder(home).path_join(file)
	if Folders.wide(file + ".tmp") > Folders.DEEPEST:
		_said("« %s » est dans trop de dossiers les uns dans les autres : la ranger plus haut." % Instances.name_of(home))
		return ""
	return file if _said("" if Folders.write(file, _note(path, id, born, world, inside)) else NOT_KEPT) else ""

# Le même raccourci mène maintenant à ce monde-là (TWINS, GONE : le joueur a choisi).
static func aim(shortcut: Dictionary, path: String, id: String) -> bool:
	var world := _aimed(shortcut.file.get_base_dir().get_base_dir(), path, id)
	if world.is_empty() or not _can_write(shortcut):
		return false
	return _said("" if Folders.write(shortcut.file, _note(path, id, str(Instances._read_note(path).get("creation", "")), world, shortcut.inside)) else NOT_KEPT)

static func _note(path: String, id: String, born: String, world: Dictionary, inside: String) -> Dictionary:
	return {"format": FORMAT, "monde": id, "instance": born, "nom": str(world.base.nom), "instance_nom": Instances.name_of(path), "vient_de": path.trim_prefix(Instances.root + "/"), "place": world.path,
		"dossier": inside}

# Le monde visé, ou {} (last_error) : rien n'est écrit.
static func _aimed(home: String, path: String, id: String) -> Dictionary:
	last_error = ""
	if not Instances.on() or path.is_empty() or not path.begins_with(Instances.root + "/"):
		# Les anciennes versions du jeu y écrivent sans dire qu'elles sont ouvertes.
		last_error = NOT_OLD
	elif Instances.gone(home) or Instances.too_new(home) or Instances.gone(path) or Instances.too_new(path):
		last_error = Instances.last_error
	elif not _usable(home):
		last_error = NOT_KEPT
	elif home == path:
		last_error = "Ce monde est déjà dans « %s »." % Instances.name_of(home)
	elif not Instances.shown(path):
		last_error = "« %s » est à un autre joueur." % Instances.name_of(path)
	elif not Folders.knows(Instances.version_of(path)):
		last_error = "« %s » est dans la version du jeu %s : il faut la %s ou plus pour un raccourci." % [Instances.name_of(path), Instances.version_of(path), Folders.SINCE]
	elif str(Instances._read_note(path).get("creation", "")).is_empty():
		last_error = "La fiche de « %s » est abîmée : « Réparer » d'abord." % Instances.name_of(path)
	if not last_error.is_empty():
		return {}
	var world: Dictionary = _still(_world.bind(path, {"id": id}, {}))
	if world.is_empty() or not world.state.is_empty():
		last_error = "Ce monde n'est plus dans « %s », ou il ne se lit pas." % Instances.name_of(path)
		return {}
	return world

# Le nom et l'adresse d'aujourd'hui, pour qu'il se retrouve et se dise encore s'il disparaît demain. Seulement s'ils ont changé.
static func refresh(shortcut: Dictionary, found: Dictionary) -> void:
	if found.state != THERE or str(Instances._read_note(found.instance).get("creation", "")) != shortcut.born:
		return
	var now := {"nom": found.name, "instance_nom": found.instance_name, "vient_de": found.instance.trim_prefix(Instances.root + "/"), "place": found.place}
	if [shortcut.name, shortcut.instance_name, shortcut.from, shortcut.place] != now.values():
		_change(shortcut, now)

# Un dossier de « Mes mondes » a changé de nom ou de place : ses raccourcis suivent. Pas suivi (une ancienne version l'a fait) : montré dans le plus proche qui existe.
static func follow(home: String, from: String, to_place: String) -> void:
	for each: Dictionary in list(home):
		if each.inside == from or each.inside.begins_with(from + "/"):
			_change(each, {"dossier": to_place + each.inside.trim_prefix(from)})

static func put(shortcut: Dictionary, inside: String) -> bool:
	return _said("" if _change(shortcut, {"dossier": inside}) else NOT_KEPT)

static func _change(shortcut: Dictionary, values: Dictionary) -> bool:
	if not shortcut.state.is_empty() or not _can_write(shortcut):
		return false
	# Relu : ce qu'il a de plus reste ; tenu ou abîmé à l'instant, il n'est pas récrit à moitié.
	var note := Folders.read(shortcut.file)
	return note.get("monde") == shortcut.id and Folders.write(shortcut.file, note.merged(values, true))

# Seulement un fichier de raccourci, dans une instance, et pas celui d'une version plus récente.
static func _can_write(shortcut: Dictionary) -> bool:
	var home: String = shortcut.file.get_base_dir().get_base_dir()
	if shortcut.state != NEWER and shortcut.file.ends_with(ENDING) and shortcut.file.get_base_dir() == folder(home) and _usable(home) and Instances.is_instance(home):
		return true
	return _said("Ce raccourci vient d'une version plus récente : utilise-la pour le changer." if shortcut.state == NEWER else NOT_KEPT)

# Seulement son petit fichier, jamais le monde. Le dossier s'en va avec le dernier.
static func remove(shortcut: Dictionary) -> bool:
	if not _can_write(shortcut):
		return false
	for file: String in [shortcut.file + ".tmp", shortcut.file]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	if FileAccess.file_exists(shortcut.file):
		return _said("« %s » est utilisé par un autre programme : réessaie." % shortcut.name)
	# Windows n'enlève qu'un dossier vide.
	DirAccess.remove_absolute(shortcut.file.get_base_dir())
	return _said("")
