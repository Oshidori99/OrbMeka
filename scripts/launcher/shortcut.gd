extends RefCounted
# Le raccourci « Réparer OrbMeka » (0.1.3.9, #476, choix de l'utilisateur) : sur le bureau de Windows et dans le menu Démarrer, il ouvre OrbMeka Bureau directement
# sur « Réparer », pour le jour où plus rien d'autre ne marche. Et celui d'OrbMeka Bureau lui-même : sa place est dans un dossier caché de Windows, sans lui il faudrait
# garder le fichier téléchargé. Seulement après un clic (repair_page.gd, desk_options.gd).
# - Godot écrit lui-même le fichier .lnk : ni PowerShell, ni programme de plus, et tous les alphabets passent.
# - Il vise le programme à la place fixe, jamais celui de Téléchargements, que le joueur effacera.
# - Un fichier du même nom qui n'est pas à nous (MARK) n'est jamais remplacé ni enlevé.
const Desk = preload("res://scripts/launcher/desk.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Files = preload("res://scripts/launcher/safe_files.gd")

const NAME := "Réparer OrbMeka"
# Dans sa description : Windows la garde, même quand il récrit lui-même le raccourci.
const MARK := "Fait par OrbMeka Bureau"
const ABOUT := MARK + " : ouvre « Réparer », pour le jour où plus rien d'autre ne marche."
const WORDS := "-- " + Desk.REPAIR
# Les deux raccourcis : leur nom, leur description (avec MARK), et ce qu'ils disent au programme.
const REPAIR := "repair"
const DESK := "desk"
const KINDS := {
	REPAIR: {"name": NAME, "about": ABOUT, "words": WORDS},
	DESK: {"name": "OrbMeka Bureau", "about": MARK + " : tes instances, le launcher, la Poubelle et « Réparer ».", "words": ""},
}
# Où, tel qu'on le dit au joueur.
const PLACES := {"desktop": "sur le bureau de Windows", "start": "dans le menu Démarrer"}
const START_MENU := "Microsoft/Windows/Start Menu/Programs"
# Un raccourci ne pèse que 1 ou 2 Ko : rien de plus gros n'est à nous, ni lu.
const BIGGEST := 65536

const NOT_HERE := "Impossible ici : c'est OrbMeka Bureau, sous Windows, qui fait ce raccourci."
const SANDBOX := "OrbMeka Bureau est ouvert dans un dossier d'essai : il ne pose rien sur ton vrai bureau de Windows."
const NOT_READY := "OrbMeka Bureau n'a pas fini de se ranger à sa place : réessaie dans un instant."
const NOWHERE := "Pas %s : Windows ne dit pas où c'est."
const TAKEN := "Pas %s : un fichier du même nom y est déjà, et ce n'est pas OrbMeka qui l'a fait. Rien n'a changé."
const REFUSED := "Pas %s : Windows n'a pas laissé faire (un antivirus ?). Réessaie."

# Essais : {"desktop", "start"}, à la place des vrais. Sans eux, un essai n'en a aucun : il n'écrira jamais chez le joueur.
static var places := {}

# Le programme visé : toujours celui de la place fixe.
static func target() -> String:
	return Instances._desk_place().path_join(Desk.PROGRAM)

static func _file(place: String, kind := REPAIR) -> String:
	var folder := str(places.get(place, ""))
	if places.is_empty() and not Files.trying():
		# Demandé à Windows : le bureau peut être dans OneDrive. Le menu Démarrer suit APPDATA, le vrai : le bureau ne s'ouvre jamais avec celui d'une instance.
		folder = OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP) if place == "desktop" else Instances.home_of("").path_join(START_MENU)
	folder = folder.replace("\\", "/")
	return folder.path_join(KINDS[kind].name + ".lnk") if folder.is_absolute_path() and not folder.contains("://") and DirAccess.dir_exists_absolute(folder) else ""

# "" : on peut ; sinon pourquoi pas.
static func _why_not() -> String:
	if not Desk.on() or not Instances.on() or not Launcher.supported():
		return NOT_HERE
	# Le menu Démarrer serait celui de l'essai, mais Windows ne connaît qu'un seul bureau : le vrai.
	return SANDBOX if Desk.asked(Desk.SANDBOX) and places.is_empty() else ""

# Là où il est déjà : ["desktop", "start"], ou une partie.
static func made(kind := REPAIR) -> Array:
	return PLACES.keys().filter(func(place: String) -> bool: return is_ours(_file(place, kind))) if _why_not().is_empty() else []

static func is_ours(path: String) -> bool:
	if path.is_empty() or not FileAccess.file_exists(path) or FileAccess.get_size(path) > BIGGEST:
		return false
	return FileAccess.get_file_as_bytes(path).hex_encode().contains(MARK.to_utf16_buffer().hex_encode())

# Aux deux endroits ; un qui ne va pas n'empêche pas l'autre. "" : tout est fait ; sinon ce qui manque, et pourquoi.
static func make(kind := REPAIR) -> String:
	var why := _why_not()
	if why.is_empty() and not FileAccess.file_exists(target()):
		why = NOT_READY
	return why if not why.is_empty() else _each(kind, func(file: String) -> String: return _write(file, link(target(), kind)))

# Seulement les nôtres.
static func remove(kind := REPAIR) -> String:
	var why := _why_not()
	return why if not why.is_empty() else _each(kind, func(file: String) -> String:
		return "" if not is_ours(file) or DirAccess.remove_absolute(file) == OK else REFUSED)

static func _each(kind: String, action: Callable) -> String:
	var wrong := []
	for place: String in PLACES:
		var file := _file(place, kind)
		var why: String = NOWHERE if file.is_empty() else action.call(file)
		if not why.is_empty():
			wrong.append(why % PLACES[place])
	return "\n".join(wrong)

# À côté, relu, puis à sa place.
static func _write(file: String, bytes: PackedByteArray) -> String:
	if _is_taken(file):
		return TAKEN
	var draft := "%s.%d.tmp" % [file, OS.get_process_id()]
	var out := FileAccess.open(draft, FileAccess.WRITE)
	if out == null:
		return REFUSED
	out.store_buffer(bytes)
	out.close()
	# Regardé encore : le joueur a pu en poser un à l'instant.
	var why := TAKEN if _is_taken(file) else REFUSED
	if FileAccess.get_file_as_bytes(draft) == bytes and not _is_taken(file) and Files.replace(draft, file):
		return ""
	if FileAccess.file_exists(draft):
		DirAccess.remove_absolute(draft)
	return why

static func _is_taken(file: String) -> bool:
	return DirAccess.dir_exists_absolute(file) or (FileAccess.file_exists(file) and not is_ours(file))

# --- Le fichier .lnk (format publié par Microsoft : MS-SHLLINK) ---

# La place de l'adresse à la fin du fichier, en lettres, la dernière vide.
const ROOM := 260

# L'adresse du programme y est deux fois : dossier par dossier, comme l'explorateur l'écrit (le menu Démarrer et les propriétés la lisent là), puis en entier : avec elle,
# Windows le retrouve même s'il ne comprend pas la première.
static func link(program: String, kind := REPAIR) -> PackedByteArray:
	var path := program.replace("/", "\\")
	var out := StreamPeerBuffer.new()
	# Sur un serveur (« \\\\serveur\\… ») : seulement l'adresse entière.
	var on_disk := path.substr(1, 2) == ":\\"
	# Ce qu'il contient : une description (0x04), le dossier de travail (0x10), des mots s'il en a (0x20), une image (0x40), en Unicode (0x80), l'adresse (0x200), les dossiers (0x01).
	for number: int in [0x4C, 0x00021401, 0, 0x000000C0, 0x46000000, 0x2D4 + (0 if KINDS[kind].words.is_empty() else 0x20) + int(on_disk), 0x20]:
		out.put_u32(number)
	# Trois dates, la taille, le numéro de l'image : rien ; une fenêtre ordinaire ; pas de touche.
	for number: int in [0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0]:
		out.put_u32(number)
	if on_disk:
		var steps := _steps(path)
		out.put_u16(steps.size())
		out.put_data(steps)
	for words: String in [KINDS[kind].about, path.get_base_dir(), KINDS[kind].words, path]:
		if words.is_empty():
			continue
		var text := words.to_utf16_buffer()
		out.put_u16(text.size() / 2)
		out.put_data(text)
	out.put_u32(8 + ROOM * 3)
	out.put_u32(0xA0000001)
	# D'abord dans l'alphabet du PC, pour de très vieux Windows : vide.
	out.put_data(_wide("", ROOM / 2))
	out.put_data(_wide(path, ROOM))
	out.put_u32(0)
	return out.data_array

# « Ce PC », le disque, chaque dossier, puis le programme.
static func _steps(path: String) -> PackedByteArray:
	var out := StreamPeerBuffer.new()
	out.put_data("14001f50e04fd020ea3a6910a2d808002b30309d".hex_decode())
	var parts := path.split("\\", false)
	var disk := ("/%s\\" % parts[0]).to_ascii_buffer()
	disk.resize(0x17)
	out.put_u16(0x19)
	out.put_data(disk)
	for index in range(1, parts.size()):
		var last := index == parts.size() - 1
		var name := _wide(parts[index], parts[index].to_utf16_buffer().size() / 2 + 1)
		# Son nom court d'autrefois ne sert plus : Windows lit le vrai, dans la deuxième moitié, qui commence à 0x10.
		out.put_u16(0x10 + 0x14 + name.size() + 2)
		out.put_u16(0x32 if last else 0x31)
		out.put_u32(0)
		out.put_u32(0)
		out.put_u16(0x20 if last else 0x10)
		out.put_u16("_".unicode_at(0))
		for number: int in [0x14 + name.size() + 2, 3]:
			out.put_u16(number)
		for number: int in [0xBEEF0004, 0, 0, 0x14]:
			out.put_u32(number)
		out.put_data(name)
		out.put_u16(0x10)
	out.put_u16(0)
	return out.data_array

# room : combien de lettres, celles qui restent sont vides.
static func _wide(text: String, room: int) -> PackedByteArray:
	var result := text.to_utf16_buffer()
	var before := result.size()
	result.resize(room * 2)
	for index in range(before, result.size()):
		result[index] = 0
	return result
