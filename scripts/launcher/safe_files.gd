extends RefCounted
# 0.1.3.4 (#441) : lire et remplacer un fichier du joueur sans jamais le croire abîmé trop vite, ni garder une copie coupée à sa place.
# À part, sans rien du jeu : l'écran de départ le lit aussi (tests/ecran_depart_test.gd).

# Un antivirus, une sauvegarde ou l'explorateur peuvent tenir un instant un fichier tout neuf : réessayé, 0,2 s au plus, avant de le croire illisible.
const TRIES := 12
const PAUSE := 15

static func open_read(path: String, packed := false) -> FileAccess:
	for turn in range(TRIES):
		var file := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_DEFLATE) if packed else FileAccess.open(path, FileAccess.READ)
		if file != null or FileAccess.get_open_error() in [ERR_FILE_UNRECOGNIZED, ERR_FILE_CORRUPT]:
			return file
		OS.delay_msec(PAUSE)
	return null

static func text_of(path: String) -> String:
	var file := open_read(path)
	return "" if file == null else file.get_as_text()

static func replace(from: String, to: String) -> bool:
	for turn in range(TRIES):
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(from), ProjectSettings.globalize_path(to)) == OK:
			return true
		if not FileAccess.file_exists(from):
			return false
		OS.delay_msec(PAUSE)
	return false

# Disque plein, fichier tenu par un autre programme : le moteur ne dit pas toujours qu'un petit fichier n'a pas pu s'écrire. Sa taille le dit.
static func whole(path: String, text: String) -> bool:
	var size := FileAccess.get_size(path)
	return size < 0 or size == text.to_utf8_buffer().size()

# Un fichier compressé finit par la même marque qu'à son début : sans elle, il est coupé (disque plein), et ne remplace pas le bon.
static func ends_well(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 8:
		return file == null
	var start := file.get_buffer(4)
	file.seek_end(-4)
	return file.get_buffer(4) == start
