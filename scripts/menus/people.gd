extends RefCounted
# « Mes réglages » (0.1.4.1, #460, demande de l'utilisateur) : plusieurs personnes dans la même instance, chacune avec sa vidéo et ses qualités, son son, ses touches, son
# personnage, ses menus et ses pinceaux. Les mondes sont les mêmes pour tous ; ce qui est dans un monde (ses attributs compris) reste avec lui.
# - La première personne : les fichiers d'avant, à leur place, dans parametres/. Une version plus ancienne du jeu, ou d'OrbMeka Bureau, ne connaît qu'eux, et n'y voit
#   aucune différence. Elle se renomme, elle ne se supprime pas.
# - Chaque autre : parametres/HOME/<numéro tiré au hasard>/, rangée par thème comme les réglages d'une instance (settings_files.gd : PLACES), avec sa fiche (CARD). Toujours
#   deux dossiers plus bas : « Réparer » d'OrbMeka Bureau 0.3 prend un fichier de réglages posé directement dans un dossier de parametres/ pour un fichier égaré, et le
#   déplacerait. Pour la même raison, jamais un des noms de PLACES directement dans HOME.
# - LIST : la dernière utilisée ("" : la première), et le nom de la première. Perdue ou abîmée : la première s'ouvre, les autres se retrouvent par leur dossier.
# Un nom n'est jamais celui d'un dossier, et ne va dans aucun journal. Rien n'est envoyé sur Internet.
# Dans une instance et sur le Web seulement : rien ne change dans le dossier OrbMeka (offered).
# Lu avant tout le reste du jeu (window_place.gd) : ce qui ne sert qu'à créer ou supprimer n'est chargé qu'à ce moment-là.
const Files = preload("res://scripts/launcher/safe_files.gd")
const SETTINGS_FILES := "res://scripts/menus/settings_files.gd"
const FOLDERS := "res://scripts/launcher/world_folders.gd"
const INSTANCES := "res://scripts/launcher/instances.gd"
const TRASH := "res://scripts/launcher/trash_bin.gd"
const ZIP := "res://scripts/launcher/zip_files.gd"
const HOME := "personnes"
const LIST := "personnes.json"
const CARD := "personne.json"
# Ce qui dit qu'un dossier de données est une instance (Instances.NOTE).
const NOTE := "instance.json"
const FIRST_NAME := "Première personne"
# Sa fiche ne se lit plus.
const NAMELESS := "Sans nom"
const MAX_NAME := 20
# Le numéro de cette liste. Plus grand : une version plus récente l'a écrite autrement ; lue, jamais récrite.
const FORMAT := 1
# Pas fini de créer, ou en train de s'effacer : jamais montré, enlevé à la prochaine création. Courts : une qualité à l'adresse trop longue ne suivrait pas.
const DRAFT := ".n-"
const ERASING := ".x-"
# La plus longue adresse d'une personne : un pinceau, dans un dossier, aux noms les plus longs (brush.gd : NAME_MAX).
const LONGEST := "pinceaux/pinceaux-enregistres/123456789012345678901234/123456789012345678901234.json"
# Dans OrbMeka-bureau/sauvegardes/ : les réglages d'avant la première création, en zip.
const COPIES := "avant-mes-reglages"

# --- Ce qu'une nouvelle personne reçoit de celle qui est là (choix du 31.12) ; tout le reste est neuf. Un seul endroit : ici. ---
# En entier : la vidéo, avec ses qualités (c'est le même PC) ; et les attributs de départ : un monde d'avant la 0.0.8.101 les prend une fois pour toutes en s'ouvrant, il ne
# doit pas changer selon qui l'ouvre.
const WHOLE := ["video.json", "attributs.json"]
# Seulement ces réglages-là de ces fichiers : ceux qui agissent sur les mondes, communs à tous (en ranger, en montrer, les enregistrer), et le conseil de qualité, déjà donné
# pour ce PC.
const PARTS := {
	"parametres-generaux.json": ["auto_secure_old", "world_shelves", "autosave", "autosave_minutes"],
	"menus.json": ["qualite_conseillee"],
}
# Dit avant de la créer (people_page.gd).
const GIVEN := "Ses réglages sont neufs, sauf la vidéo : celle de « %s ». Le nom reste sur ce PC."

const TOO_NEW := "Une version plus récente du jeu range les personnes autrement : fais-le avec elle."
const NOT_KEPT := "Ce choix n'a pas pu être enregistré : %s"
const STAYS := "La première personne reste : ses réglages sont ceux que lisent les autres versions du jeu."
const IN_USE := "« %s » est en train de jouer : choisis d'abord quelqu'un d'autre."
const NOBODY := "Cette personne n'est plus là."
const TOO_DEEP := "Cette instance est rangée trop profond pour Windows : raccourcis son nom, ou celui d'un de ses dossiers."
const NO_COPY := "Tes réglages d'aujourd'hui n'ont pas pu être copiés d'abord (%s). Rien n'a changé."
const FOR_GOOD := "Ses réglages, ses touches et ses pinceaux seront effacés pour toujours. Les mondes ne changent pas."

static var last_error := ""
# Les essais mettent le leur.
static var web := OS.has_feature("web")
# Au-delà, Windows ne lit plus un fichier.
static var deepest := 252

static func _said(wrong: String) -> bool:
	last_error = wrong
	return wrong.is_empty()

# --- Où est chacun ---

static func valid(id: String) -> bool:
	return id.length() == 8 and Array(id.split("")).all(func(letter: String) -> bool: return letter in "0123456789abcdef")

# Ce dossier est celui d'une personne (pas la première).
static func is_one(folder: String) -> bool:
	return valid(folder.get_file()) and folder.get_base_dir().get_file() == HOME

# Le numéro de la personne de ce dossier de réglages ; "" : la première.
static func who(folder: String) -> String:
	return folder.get_file() if is_one(folder) else ""

# Le dossier parametres d'où il vient.
static func settings_of(folder: String) -> String:
	return folder.get_base_dir().get_base_dir() if is_one(folder) else folder

static func folder_of(settings: String, id: String) -> String:
	return settings if id.is_empty() else settings.path_join(HOME).path_join(id)

static func offered(settings: String) -> bool:
	return web or FileAccess.file_exists(settings.get_base_dir().path_join(NOTE))

# --- Lire ---

# Coupé juste avant de mettre le nouveau à sa place, il ne reste que celui d'à côté : pris aussi. Rien n'est écrit ni remis en place ici.
static func _read(path: String) -> Dictionary:
	var place := Files.found(path)
	var parser := JSON.new()
	return parser.data if not place.is_empty() and parser.parse(Files.text_of(place)) == OK and parser.data is Dictionary else {}

static func _list(settings: String) -> Dictionary:
	return _read(settings.path_join(HOME).path_join(LIST))

static func _card(settings: String, id: String) -> Dictionary:
	return _read(folder_of(settings, id).path_join(CARD))

# Son dossier est là, à lui (pas un lien de Windows), et pas vide.
static func there(settings: String, id: String) -> bool:
	var home := settings.path_join(HOME)
	if not valid(id) or not DirAccess.dir_exists_absolute(home.path_join(id)):
		return false
	var dir := DirAccess.open(home)
	return dir != null and not dir.is_link(id) and not (DirAccess.get_files_at(home.path_join(id)).is_empty() and DirAccess.get_directories_at(home.path_join(id)).is_empty())

static func _ids(settings: String) -> Array:
	var home := settings.path_join(HOME)
	return Array(DirAccess.get_directories_at(home)).filter(func(id: String) -> bool: return there(settings, id)) if offered(settings) and DirAccess.dir_exists_absolute(home) else []

# La dernière utilisée ; "" : la première.
static func now_in(settings: String) -> String:
	if not offered(settings):
		return ""
	var id: Variant = _list(settings).get("derniere")
	return id if id is String and there(settings, id) else ""

# Le dossier de réglages à ouvrir. Demandé une fois par ouverture des réglages : ce qui est lu chez l'un ne s'écrit jamais chez un autre.
static func folder_now(settings: String) -> String:
	return folder_of(settings, now_in(settings))

static func _text(value: Variant, usual: String) -> String:
	return value if value is String and not value.is_empty() else usual

static func name_of(settings: String, id: String) -> String:
	return _text(_list(settings).get("premiere"), FIRST_NAME) if id.is_empty() else _text(_card(settings, id).get("nom"), NAMELESS)

# La première, puis les autres dans l'ordre où elles sont arrivées : [{"id", "name", "first", "now", "made"}].
static func all(settings: String) -> Array:
	var now := now_in(settings)
	var others := _ids(settings).map(func(id: String) -> Dictionary:
		var card := _card(settings, id)
		return {"id": id, "name": _text(card.get("nom"), NAMELESS), "first": false, "now": id == now, "made": _text(card.get("creation"), "")})
	others.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.made < b.made if a.made != b.made else a.id < b.id)
	return [{"id": "", "name": name_of(settings, ""), "first": true, "now": now.is_empty(), "made": ""}] + others

static func too_new(settings: String) -> bool:
	var number: Variant = _list(settings).get("version")
	return (number is float or number is int) and number > FORMAT

# --- Écrire ---

static func _why(settings: String) -> String:
	return Files.why_not(settings)

static func _sync() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.force_fs_sync()

# D'abord à côté, puis à sa place. Ce qu'une version plus récente y a ajouté reste.
static func _change(path: String, changes: Dictionary, settings: String) -> bool:
	# Tenu par un autre programme : ce qu'il dit n'est pas connu, et serait perdu.
	if Files.busy(path) or not load(FOLDERS).write(path, _read(path).merged(changes, true)):
		return _said(NOT_KEPT % _why(settings))
	_sync()
	return _said("")

static func _change_list(settings: String, changes: Dictionary) -> bool:
	return _change(settings.path_join(HOME).path_join(LIST), {"version": FORMAT}.merged(changes), settings)

# Faux (last_error) : rien ne doit s'écrire ici.
static func _may(settings: String) -> bool:
	if not offered(settings):
		return _said("Plusieurs personnes : seulement dans une instance d'OrbMeka Bureau.")
	return _said(TOO_NEW if too_new(settings) else "")

# Un nom qui va, ou "" (last_error). id : le sien peut rester ; null : personne encore.
static func clean(settings: String, raw: String, id: Variant = null) -> String:
	var name := raw.strip_escapes().strip_edges()
	if name.is_empty() or name.length() > MAX_NAME:
		_said("Un nom a de 1 à %d lettres." % MAX_NAME)
	elif all(settings).any(func(each: Dictionary) -> bool: return (id == null or each.id != id) and each.name.to_lower() == name.to_lower()):
		_said("« %s » est déjà pris." % name)
	else:
		_said("")
	return name if last_error.is_empty() else ""

# Il devient la dernière personne utilisée. Les réglages d'avant sont déjà enregistrés, et rouverts ensuite (start_screen.gd). Faux : rien n'a changé.
static func choose(settings: String, id: String) -> bool:
	if not _may(settings):
		return false
	if not id.is_empty() and not there(settings, id):
		return _said(NOBODY)
	return id == now_in(settings) or _change_list(settings, {"derniere": id})

static func rename(settings: String, id: String, raw: String) -> bool:
	if not _may(settings):
		return false
	if not id.is_empty() and not there(settings, id):
		return _said(NOBODY)
	var name := clean(settings, raw, id)
	if name.is_empty():
		return false
	if id.is_empty():
		return _change_list(settings, {"premiere": name})
	return _change(folder_of(settings, id).path_join(CARD), {"nom": name}, settings)

# --- Une personne de plus ---

# Son numéro, ou "" (last_error) : rien n'a changé. Pas encore choisie. Tout se prépare à côté, puis prend son nom d'un coup : coupé en route, elle n'existe pas.
static func create(settings: String, raw: String) -> String:
	if not _may(settings):
		return ""
	var name := clean(settings, raw)
	if name.is_empty():
		return ""
	var home := settings.path_join(HOME)
	var id := OS.get_entropy(4).hex_encode()
	while DirAccess.dir_exists_absolute(home.path_join(id)):
		id = OS.get_entropy(4).hex_encode()
	if not _short(settings, id):
		_said(TOO_DEEP)
		return ""
	if _ids(settings).is_empty():
		var wrong := _keep_copy(settings)
		if not wrong.is_empty():
			_said(NO_COPY % wrong.trim_suffix("."))
			return ""
	_sweep(home)
	var draft := home.path_join(DRAFT + id)
	Files.make_dirs(draft)
	# Au millième : c'est l'ordre de la page.
	var card := {"nom": name, "creation": "%s.%03d" % [Time.get_datetime_string_from_system(), int(Time.get_unix_time_from_system() * 1000.0) % 1000]}
	if not (_give(folder_now(settings), draft) and load(FOLDERS).write(draft.path_join(CARD), card) and _move(draft, home.path_join(id))):
		_said(NOT_KEPT % _why(settings))
		_delete(draft)
		return ""
	_sync()
	_said("")
	return id

# Ce qu'elle reçoit (WHOLE, PARTS). Faux : un fichier est tenu par un autre programme, ou ne s'écrit pas.
static func _give(from: String, to: String) -> bool:
	var rules: GDScript = load(SETTINGS_FILES)
	for name: String in WHOLE:
		if rules._copy_one(name, from, to, true) == null:
			return false
	if not rules._copy_qualities(from.path_join(rules.QUALITIES), to.path_join(rules.QUALITIES)):
		return false
	for name: String in PARTS:
		var source: String = from.path_join(rules.PLACES[name])
		if Files.found(source).is_empty():
			source = from.path_join(name)
		if Files.busy(source):
			return false
		var said := _read(source)
		var part := {}
		for key: String in PARTS[name]:
			if said.has(key):
				part[key] = said[key]
		if not part.is_empty() and not load(FOLDERS).write(to.path_join(rules.PLACES[name]), part):
			return false
	return true

# Le jeu entre dans une instance par une adresse courte (son lien) ; OrbMeka Bureau, lui, lit la vraie : trop longue, il ne pourrait plus la sauvegarder en entier.
static func _short(settings: String, id: String) -> bool:
	return [ProjectSettings.globalize_path(settings), "" if web else _real(settings)].all(func(place: String) -> bool:
		return place.path_join(HOME).path_join(id).path_join(LONGEST).to_utf16_buffer().size() / 2 <= deepest)

# La vraie adresse de ce dossier parametres ; "" : pas dans une instance.
static func _real(settings: String) -> String:
	var bin: GDScript = load(TRASH)
	var path: String = bin._instance_at(settings.get_base_dir()) if bin.on() else ""
	return "" if path.is_empty() else path.path_join(settings.get_file())

# Les réglages d'aujourd'hui, en zip, avant la première création : "" si c'est fait, sinon pourquoi. Sur le Web, pas de dossier où les mettre ; ils ne bougent pas non plus.
static func _keep_copy(settings: String) -> String:
	var real := "" if web else _real(settings)
	if real.is_empty():
		return "" if web else NOBODY
	var instances: GDScript = load(INSTANCES)
	var home: String = instances.bureau().path_join(instances.SAVES).path_join(COPIES)
	Files.make_dirs(home)
	var date := Time.get_datetime_string_from_system().left(16).replace("T", " ").replace(":", "h")
	var name: String = Files.allowed("%s - %s" % [instances.name_of(real.get_base_dir()), date])
	var zip := home.path_join(name + ".zip")
	var number := 2
	while FileAccess.file_exists(zip):
		zip = home.path_join("%s (%d).zip" % [name, number])
		number += 1
	return load(ZIP).pack(ProjectSettings.globalize_path(settings), zip, {}, [HOME])

# --- Supprimer ---

# À montrer dans la question.
static func question(settings: String) -> String:
	if web:
		return FOR_GOOD
	var bin: GDScript = load(TRASH)
	return "Ses réglages, ses touches et ses pinceaux. Les mondes ne changent pas.\n" + bin.question(bin.PERSON) if bin.takes(settings.get_base_dir()) else FOR_GOOD

# Dans la Poubelle ; sur le Web, pour de bon. Jamais la première, ni celle qui est là : elle écrirait encore dans son dossier. Faux (last_error) : elle est toujours là.
static func remove(settings: String, id: String) -> bool:
	if not _may(settings):
		return false
	if id.is_empty():
		return _said(STAYS)
	if not there(settings, id):
		return _said(NOBODY)
	if id == now_in(settings):
		return _said(IN_USE % name_of(settings, id))
	if not web:
		var bin: GDScript = load(TRASH)
		return _said("" if bin.put_person(settings.get_base_dir(), folder_of(settings, id), {"nom": name_of(settings, id)}) else bin.last_error)
	var going := settings.path_join(HOME).path_join(ERASING + id)
	if not _move(folder_of(settings, id), going):
		return _said(NOT_KEPT % _why(settings))
	_delete(going)
	_sync()
	return _said("")

# --- Une copie de toutes, pour une instance faite d'après une autre (instances.gd) ---

# Faux : un fichier manque ; à redemander. Déjà là : il reste comme il est.
static func copy_all(from: String, to: String) -> bool:
	return _copy_tree(from.path_join(HOME), to.path_join(HOME))

static func _copy_tree(from: String, to: String) -> bool:
	var dir := DirAccess.open(from) if DirAccess.dir_exists_absolute(from) else null
	if dir == null:
		return true
	Files.make_dirs(to)
	var done := true
	for file in dir.get_files():
		if not FileAccess.file_exists(to.path_join(file)) and DirAccess.copy_absolute(from.path_join(file), to.path_join(file)) != OK:
			# Une copie coupée passerait pour le vrai fichier.
			if FileAccess.file_exists(to.path_join(file)):
				DirAccess.remove_absolute(to.path_join(file))
			done = false
	for folder in dir.get_directories():
		if not dir.is_link(folder) and not folder.begins_with("."):
			done = _copy_tree(from.path_join(folder), to.path_join(folder)) and done
	return done

# --- Outils ---

static func _move(from: String, to: String) -> bool:
	if DirAccess.dir_exists_absolute(to):
		return false
	for turn in range(Files.TRIES):
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(from), ProjectSettings.globalize_path(to)) == OK:
			return true
		OS.delay_msec(Files.PAUSE)
	return false

# Ce qu'une création ou un effacement coupé a laissé.
static func _sweep(home: String) -> void:
	var dir := DirAccess.open(home) if DirAccess.dir_exists_absolute(home) else null
	if dir == null:
		return
	dir.include_hidden = true
	for name in dir.get_directories():
		if not dir.is_link(name):
			_delete(home.path_join(name))

# Seulement un brouillon, ou ce qui s'efface déjà ; jamais à travers un lien.
static func _delete(path: String, inside := false) -> void:
	if not inside and not (path.get_base_dir().get_file() == HOME and [DRAFT, ERASING].any(func(start: String) -> bool: return path.get_file().begins_with(start) and valid(path.get_file().trim_prefix(start)))):
		return
	var dir := DirAccess.open(path) if DirAccess.dir_exists_absolute(path) else null
	if dir == null:
		return
	dir.include_hidden = true
	for name in dir.get_directories():
		if dir.is_link(name):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path.path_join(name)))
		else:
			_delete(path.path_join(name), true)
	for name in dir.get_files():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path.path_join(name)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
