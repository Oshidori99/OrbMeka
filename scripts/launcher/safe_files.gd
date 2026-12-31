extends RefCounted
# 0.1.3.4 (#441) : lire et remplacer un fichier du joueur sans jamais le croire abîmé trop vite, ni garder une copie coupée à sa place.
# À part, sans rien du jeu : l'écran de départ le lit aussi (tests/ecran_depart_test.gd).

# Un antivirus, une sauvegarde ou l'explorateur peuvent tenir un instant un fichier tout neuf : réessayé, 0,2 s au plus, avant de le croire illisible.
const TRIES := 12
const PAUSE := 15
# Un monde qui s'ouvre insiste davantage (0.1.3.6) : tant de pauses en tout (2,5 s), pour tous ses fichiers, puis plus aucune ; rien n'attend quand rien n'est
# tenu. -1 : aucun monde ne s'ouvre (world.gd : _ready).
const OPENING := 165
static var patience := -1

static func insist(opening: bool) -> void:
	patience = OPENING if opening else -1

# Un dossier dans l'explorateur, à sa vraie adresse. Jamais pendant un essai ou une capture (--script) : une fenêtre s'ouvrirait devant celui qui travaille sur le PC.
static func show(path: String) -> bool:
	asked = ""
	var place := ProjectSettings.globalize_path(path).trim_suffix("/")
	if not place.is_absolute_path() or not DirAccess.dir_exists_absolute(place):
		return false
	asked = real_folder(place)
	return not trying() and OS.shell_open(asked) == OK

# Essais : l'adresse que show vient de demander ("" : aucune).
static var asked := ""

# 0.1.4.1 (#531) : le jeu entre dans une instance par un lien du launcher (OrbMeka/launcher/liens/…), et user:// en a l'adresse. La même, sans lien de Windows :
# OrbMeka-bureau/instances/<nom>/… Seulement lue. Celle d'aujourd'hui si la vraie ne s'ouvre pas (disque débranché) ou dépasse LONGEST lettres : l'explorateur la refuse,
# et le moteur, lui, l'ouvre sans rien dire.
const LONGEST := 252

static func real_folder(path: String) -> String:
	var place := path
	for time in range(8):
		var next := _past_link(place)
		if next == place or next.to_utf16_buffer().size() / 2 > LONGEST or DirAccess.open(next) == null:
			break
		place = next
	return place

# Le dernier lien de cette adresse, remplacé par le dossier où il mène.
static func _past_link(path: String) -> String:
	var above := path
	while above != above.get_base_dir():
		var dir := DirAccess.open(above.get_base_dir())
		if dir != null and dir.is_link(above.get_file()):
			var to := dir.read_link(above.get_file()).replace("\\", "/").trim_prefix("//?/").simplify_path()
			if to.is_absolute_path() and to.to_lower() != above.to_lower():
				var inside := path.substr(above.length() + 1)
				return to if inside.is_empty() else to.path_join(inside)
		above = above.get_base_dir()
	return path

static func trying() -> bool:
	return "--script" in OS.get_cmdline_args() or "-s" in OS.get_cmdline_args()

static func open_read(path: String, packed := false) -> FileAccess:
	var turn := 0
	while true:
		var file := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_DEFLATE) if packed else FileAccess.open(path, FileAccess.READ)
		turn += 1
		if file != null or not was_held() or patience == 0 or (patience < 0 and turn >= TRIES):
			return file
		if patience > 0:
			patience -= 1
		OS.delay_msec(PAUSE)
	return null

# Juste après un open_read sans résultat. Vrai : un autre programme tient ce fichier ; faux : c'est son contenu qui est abîmé.
static func was_held() -> bool:
	return not FileAccess.get_open_error() in [ERR_FILE_UNRECOGNIZED, ERR_FILE_CORRUPT]

# Là, mais un autre programme ne le laisse pas lire.
static func busy(path: String) -> bool:
	return FileAccess.file_exists(path) and open_read(path) == null

# Un .json vraiment abîmé : lu jusqu'au bout, et il ne dit rien. Tenu par un autre programme, il ne l'est pas : le laisser là, et le relire plus tard.
static func broken(path: String) -> bool:
	var file := open_read(path)
	var parser := JSON.new()
	return file != null and not (parser.parse(file.get_as_text()) == OK and parser.data is Dictionary)

# Juste après une lecture qui n'a rien donné. Vrai : un autre programme le tient, ou vient de le rendre ; ce qu'il dit n'est pas connu, et rien ne doit le prendre
# pour vide (OrbMeka Bureau 0.3 : une liste était récrite sans ses mondes, un monde partait sans copie de sécurité). Faux : absent, vide ou abîmé.
static func only_held(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var file := open_read(path)
	if file == null:
		return was_held()
	var parser := JSON.new()
	return parser.parse(file.get_as_text()) == OK and parser.data is Dictionary and not parser.data.is_empty()

# Un fichier d'un monde : {"file": ouvert, ou null s'il est abîmé}, {"missing": true}, ou {"held": true} : un autre programme le tient, il n'est ni abîmé ni
# absent, et rien ne doit s'écrire par-dessus (0.1.3.6 : pris pour abîmé, il était écrasé au premier enregistrement).
static func open_own(path: String, packed := false) -> Dictionary:
	var place := found(path)
	if place.is_empty():
		return {"missing": true}
	if place != path and not put_back(path):
		return {"held": true}
	var file := open_read(path, packed)
	return {"held": true} if file == null and was_held() else {"file": file}

# Abîmé : mis de côté, jamais effacé ni écrasé. Renvoie son nouveau nom, ou "" : impossible, un autre programme le tient.
static func set_aside(path: String) -> String:
	var kept := path + ".illisible-" + Time.get_datetime_string_from_system().replace(":", "-")
	return kept.get_file() if DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(kept)) == OK else ""

static func text_of(path: String) -> String:
	var file := open_read(path)
	return "" if file == null else file.get_as_text()

# Sous Windows, le moteur efface l'ancien avant de renommer le nouveau : si celui-ci est tenu à ce moment-là, il n'y a plus rien à la bonne place, et le jeu
# croirait le fichier absent. Une copie du nouveau y est alors mise (un fichier tenu se lit presque toujours), et l'on insiste plus longtemps (0.1.3.6).
const LONGER := 100
const COPIED := ".2.tmp"

static func replace(from: String, to: String) -> bool:
	for turn in range(TRIES + LONGER):
		# D'abord : sans nouveau fichier, le moteur effacerait quand même l'ancien.
		if not FileAccess.file_exists(from):
			return false
		# Pas même lisible (un antivirus) : renommer échouerait, une fois l'ancien effacé.
		if _opens(from) and DirAccess.rename_absolute(ProjectSettings.globalize_path(from), ProjectSettings.globalize_path(to)) == OK:
			return true
		if turn >= TRIES - 1:
			# L'ancien est tenu, pas le nouveau : rien n'a bougé.
			if FileAccess.file_exists(to):
				return false
			if _put_copy(from, to):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(from))
				return true
		OS.delay_msec(PAUSE)
	return false

# Refermé en sortant d'ici : encore ouvert, Windows refuserait de le renommer.
static func _opens(path: String) -> bool:
	return FileAccess.open(path, FileAccess.READ) != null

# D'abord à côté, relue : une copie coupée n'est jamais à la place du fichier.
static func _put_copy(from: String, to: String) -> bool:
	var beside := ProjectSettings.globalize_path(to + COPIED)
	if DirAccess.copy_absolute(ProjectSettings.globalize_path(from), beside) == OK and FileAccess.get_md5(from) == FileAccess.get_md5(beside) \
			and DirAccess.rename_absolute(beside, ProjectSettings.globalize_path(to)) == OK:
		return true
	if FileAccess.file_exists(beside):
		DirAccess.remove_absolute(beside)
	return false

# Disque plein, fichier tenu par un autre programme : le moteur ne dit pas toujours qu'un petit fichier n'a pas pu s'écrire. Sa taille le dit.
static func whole(path: String, text: String) -> bool:
	var size := FileAccess.get_size(path)
	return size < 0 or size == text.to_utf8_buffer().size()

# Rien n'a pu s'écrire là : la place n'est accusée que si elle manque vraiment (0.1.3.7, #470) ; deux fenêtres au même instant, un antivirus : c'est autre chose.
# needed : ce qu'il fallait y mettre.
static func why_not(folder: String, needed := 0) -> String:
	return "il n'y a plus assez de place sur le disque." if full(folder, needed) else "un autre programme s'en sert. Réessaie dans un instant."

# En plus du contenu : beaucoup de petits fichiers prennent plus que leur taille.
const SPARE := 16777216
# Essais : la place qui reste ; -1 : la vraie.
static var room := -1

static func full(folder: String, needed := 0) -> bool:
	var place := ProjectSettings.globalize_path(folder)
	# Pas encore fait : le dossier du dessus est sur le même disque.
	while not DirAccess.dir_exists_absolute(place) and place != place.get_base_dir():
		place = place.get_base_dir()
	var dir := DirAccess.open(place)
	return dir != null and (dir.get_space_left() if room < 0 else room) < needed + SPARE

# Un fichier compressé finit par la même marque qu'à son début : sans elle, il est coupé (disque plein), et ne remplace pas le bon.
static func ends_well(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 8:
		return file == null
	var start := file.get_buffer(4)
	file.seek_end(-4)
	return file.get_buffer(4) == start

# --- Un .tmp resté seul (0.1.3.6) ---

# Programme arrêté entre « l'ancien effacé » et « le nouveau renommé » (replace) : il ne reste d'un fichier que son .tmp, entier, qui compte alors comme lui.
# Coupé (écriture interrompue), ou à côté du vrai fichier, il ne compte jamais.

# Où lire ce fichier : lui-même, son .tmp s'il ne reste que lui, ou "" (absent). Rien ne bouge.
static func found(path: String) -> String:
	if FileAccess.file_exists(path):
		return path
	var beside := path + ".tmp"
	if FileAccess.file_exists(beside) and _reads(beside, path.get_extension() == "bin"):
		return beside
	# Remis à sa place à l'instant, par le programme qui l'écrivait.
	return path if FileAccess.file_exists(path) else ""

# Un .json se lit jusqu'au bout ; un .bin (zones, animaux) a sa marque au début et à la fin. Tenu par un autre programme, il compte : le copier échoue
# alors, et c'est dit, au lieu de l'oublier.
static func _reads(path: String, packed: bool) -> bool:
	if packed and not ends_well(path):
		return false
	var file := open_read(path, packed)
	if file == null:
		return was_held()
	if packed:
		return file.get_var() is Dictionary
	var parser := JSON.new()
	return parser.parse(file.get_as_text()) == OK and parser.data is Dictionary

# Il reprend son nom. Faux : impossible (tenu), ou rien à remettre.
static func put_back(path: String) -> bool:
	var beside := found(path)
	return beside == path or (not beside.is_empty() and not busy(beside) and replace(beside, path)) or FileAccess.file_exists(path)

# Avant d'écrire : un .tmp resté seul reprend d'abord son nom, écrire passe par ce même .tmp. Faux : un autre programme le tient.
static func can_replace(path: String) -> bool:
	return found(path).is_empty() or put_back(path)

# --- Faire un dossier (0.1.3.6) ---

# Les noms que le moteur refuse à un dossier. Il ne regarde que ce qui est avant le premier point : « nul.1 » autant que « nul ».
const REFUSED := ["con", "prn", "aux", "nul", "com0", "com1", "com2", "com3", "com4", "com5", "com6", "com7", "com8", "com9", "lpt0", "lpt1", "lpt2", "lpt3", "lpt4", "lpt5",
	"lpt6", "lpt7", "lpt8", "lpt9"]

static func refused(name: String) -> bool:
	return name.get_slice(".", 0).to_lower() in REFUSED

# « Aux » → « Aux_ », comme toujours ; « nul.1 » → « _nul.1 ».
static func allowed(name: String) -> String:
	if not refused(name):
		return name
	return "_" + name if name.contains(".") else name + "_"

# Le début d'un nom : most lettres au plus, comme Windows les compte. Un émoji en vaut deux, et n'est jamais coupé au milieu (0.1.3.7, #470).
static func short(name: String, most: int) -> String:
	var result := name.left(most)
	while result.to_utf16_buffer().size() / 2 > most:
		result = result.left(result.length() - 1)
	return result

# Ce dossier, et ceux du dessus qui manquent. Dans un monde, jamais make_dir_recursive_absolute : il refait chaque dossier de l'adresse, et s'arrête à un nom
# refusé, même déjà là ; rien de ce qu'on creusait dans un monde renommé « nul.1 » ne s'enregistrait.
static func make_dirs(path: String) -> bool:
	var folder := ProjectSettings.globalize_path(path).simplify_path()
	if not folder.is_absolute_path():
		return false
	if DirAccess.dir_exists_absolute(folder):
		return true
	var above := folder.get_base_dir()
	if above == folder or not make_dirs(above):
		return false
	if not refused(folder.get_file()):
		return DirAccess.make_dir_absolute(folder) in [OK, ERR_ALREADY_EXISTS]
	# Le moteur ne le fait pas, mais un dossier déjà là peut prendre ce nom.
	var other := above.path_join("_%s-%d" % [folder.get_file(), OS.get_process_id()])
	if DirAccess.make_dir_absolute(other) == OK and DirAccess.rename_absolute(other, folder) == OK:
		return true
	DirAccess.remove_absolute(other)
	return DirAccess.dir_exists_absolute(folder)

# --- Dire aux autres programmes qu'on est là ---

# Un fichier ouvert ne peut être effacé par personne, et Windows refuse de renommer, déplacer ou jeter le dossier où il est. Un par programme
# (« <nom>-<numéro>.txt »). Fermé ou planté, le programme le libère : le suivant qui regarde (held) l'efface. Windows seulement, comme les instances.
static func _held_name(name: String) -> String:
	return "%s-%d.txt" % [name, OS.get_process_id()]

# Un de ces fichiers, de n'importe quel programme : le nom, puis un numéro. « versions-préférées.txt » est au joueur.
static func is_sign(file: String, name: String) -> bool:
	return file.begins_with(name + "-") and file.ends_with(".txt") and file.trim_prefix(name + "-").trim_suffix(".txt").is_valid_int()

# À garder tant qu'on est là, puis à rendre (release) ; null : impossible à écrire.
static func hold(folder: String, name: String) -> FileAccess:
	make_dirs(folder)
	return FileAccess.open(folder.path_join(_held_name(name)), FileAccess.WRITE)

static func release(file: FileAccess) -> void:
	if file != null and file.is_open():
		var path := file.get_path_absolute()
		file.close()
		DirAccess.remove_absolute(path)

# Écrire là, et effacer : les deux. Sinon, un fichier laissé par un programme arrêté, que Windows empêche d'effacer, ressemble à celui d'une autre fenêtre (held) :
# ne jamais accuser l'autre fenêtre sans regarder ça (0.1.3.7, #470).
static func can_write(folder: String) -> bool:
	var file := hold(folder, TRY)
	if file == null:
		return false
	var path := file.get_path_absolute()
	release(file)
	return not FileAccess.file_exists(path)

const TRY := "essai"
const CLOSED := "Windows empêche OrbMeka d'écrire dans %s : regarde les droits de ce dossier, ou ton antivirus, puis réessaie."

# Vrai : un autre programme y est.
static func held(folder: String, name: String) -> bool:
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(folder)):
		return false
	for file in DirAccess.get_files_at(folder):
		# Resté là quand Windows empêchait d'effacer (can_write).
		if is_sign(file, TRY) and name != TRY:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(folder.path_join(file)))
		elif is_sign(file, name) and file != _held_name(name):
			var path := ProjectSettings.globalize_path(folder.path_join(file))
			if DirAccess.remove_absolute(path) != OK and FileAccess.file_exists(path):
				return true
	return false
