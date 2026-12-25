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

# --- Dire aux autres programmes qu'on est là ---

# Un fichier ouvert ne peut être effacé par personne, et Windows refuse de renommer, déplacer ou jeter le dossier où il est. Un par programme
# (« <nom>-<numéro>.txt »). Fermé ou planté, le programme le libère : le suivant qui regarde (held) l'efface. Windows seulement, comme les instances.
static func _held_name(name: String) -> String:
	return "%s-%d.txt" % [name, OS.get_process_id()]

# À garder tant qu'on est là, puis à rendre (release) ; null : impossible à écrire.
static func hold(folder: String, name: String) -> FileAccess:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	return FileAccess.open(folder.path_join(_held_name(name)), FileAccess.WRITE)

static func release(file: FileAccess) -> void:
	if file != null and file.is_open():
		var path := file.get_path_absolute()
		file.close()
		DirAccess.remove_absolute(path)

# Vrai : un autre programme y est.
static func held(folder: String, name: String) -> bool:
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(folder)):
		return false
	for file in DirAccess.get_files_at(folder):
		if file.begins_with(name + "-") and file.ends_with(".txt") and file != _held_name(name):
			var path := ProjectSettings.globalize_path(folder.path_join(file))
			if DirAccess.remove_absolute(path) != OK and FileAccess.file_exists(path):
				return true
	return false
