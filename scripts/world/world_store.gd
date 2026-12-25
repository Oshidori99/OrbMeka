extends RefCounted
# 0.0.5 : un dossier par monde (user://mondes/<identifiant>/) :
#   monde.json            nom, graine, mode, date de création, version du format
#   joueur.json           position et regard
#   zones/modifications.json  blocs posés et cassés par rapport au terrain recalculé avec la graine
# Écriture sûre (fichier temporaire, puis remplacement). Un fichier illisible n'est jamais écrasé :
# il est renommé « <nom>.illisible-<date> » et gardé dans le dossier.
# Étapes suivantes du Monde : zones de 8 m (format 2), terrain lisse par densité (format 3).
const ROOT := "user://mondes"
const BASE_FILE := "monde.json"
const PLAYER_FILE := "joueur.json"
# 0.0.5.18 : objets posés dans le monde (rochers pour l'instant ; monde d'essai TestTailleRocher).
const OBJECTS_FILE := "objets.json"
const ZONES_DIR := "zones"
const CHANGES_FILE := "zones/modifications.json"
const FORMAT := 1
const CHANGES_FORMAT := 1

# Identifiants : chiffres seulement (jamais de chemin tiré d'un nom de monde).
static func valid_id(id: String) -> bool:
	return not id.is_empty() and id.is_valid_int() and not id.begins_with("-")

static func folder(root: String, id: String) -> String:
	return root.path_join(id)

# exact (0.1.3.2) : nombres à virgule écrits en entier, comme dans worlds.json.
static func write_json(path: String, data: Variant, exact := false) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data, "	", true, exact))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary))
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(path)) == OK

# Résultat : {"data": …} si lisible, {"missing": true} si absent, {"error": message} si illisible
# (le fichier est alors mis de côté, jamais supprimé).
static func read_json(path: String, check: Callable) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"missing": true}
	var file := FileAccess.open(path, FileAccess.READ)
	var data: Variant = null
	if file != null:
		var parser := JSON.new()
		if parser.parse(file.get_as_text()) == OK:
			data = parser.data
		file.close()
	if data is Dictionary and check.call(data):
		return {"data": data}
	var kept := path + ".illisible-" + Time.get_datetime_string_from_system().replace(":", "-")
	DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(kept))
	return {"error": "Fichier illisible mis de côté : %s" % kept.get_file()}

static func base_data(item: Dictionary) -> Dictionary:
	var data := {"format": FORMAT, "id": item.id, "nom": item.name, "graine": item.seed, "mode": item.get("mode", "default"),
		"mode_developpeur_utilise": item.get("developer_used", false), "creation": item.get("created", ""), "terrain": "blocs", "generation": item.get("generation", {}).duplicate(true),
		"mode_de_jeu": item.get("game_mode", "creative"),
		# 0.1.2.4 : passé au moins une fois en Créatif (définitif).
		"creatif_utilise": item.get("creative_used", false) == true or item.get("game_mode", "creative") == "creative",
		# 0.0.8.1 (#205) : objets à la mort : « drop » (tombent sur place) ou « keep » (gardés).
		"objets_a_la_mort": item.get("death_items", "drop"),
		# 0.0.8.43 : le jour et la nuit.
		"jour_et_nuit": item.get("day_cycle", "cycle"), "duree_jour": item.get("day_length", "24"), "cycle_lune": item.get("moon_cycle", "28"),
		# 0.0.9.2 (#159) : rattraper le temps passé loin d'un endroit : « yes » (par défaut) ou « no ».
		"rattraper_le_temps": item.get("catch_up", "yes"),
		# 0.0.9.12 (#333) : difficulté : « celeste », « paix », « facile », « moyen » (par défaut) ou « difficile ».
		"difficulte": item.get("difficulty", "moyen"),
		# 0.0.8.101 : attributs du monde (seulement ceux qui ne sont pas au défaut).
		"attributs": item.get("attributes", {}).duplicate(),
		# 0.0.9.2 (#324) : version d'apparition de chaque espèce d'animal dans ce monde (scripts/animals/animal_species.gd) :
		# gardée pour toujours, comme la génération du terrain ; vide tant que le monde n'a pas été ouvert depuis 0.0.9.2.
		"animaux": item.get("animals", {}).duplicate()}
	# 0.1.2.4 (#199) : réglages du panneau de commandes ; rien d'écrit pour un monde jamais réglé.
	if item.has("rules"):
		data.regles = item.rules.duplicate()
	return data

static func valid_base(data: Dictionary) -> bool:
	return preload("res://scripts/terrain/world_generation.gd").valid(data.get("generation", {})) and data.get("id") is String and data.get("nom") is String and (data.get("graine") is float or data.get("graine") is int)

static func valid_player(data: Dictionary) -> bool:
	var at: Variant = data.get("position")
	return at is Array and at.size() == 3 and at.all(func(v): return v is float or v is int) and (data.get("regard_horizontal") is float or data.get("regard_horizontal") is int) and (data.get("regard_vertical") is float or data.get("regard_vertical") is int)

static func valid_changes(data: Dictionary) -> bool:
	if data.get("format") != float(CHANGES_FORMAT) and data.get("format") != CHANGES_FORMAT:
		return false
	if not data.get("poses") is Array or not data.get("casses") is Array:
		return false
	for entry in data.poses:
		if not entry is Array or entry.size() != 4 or not entry.all(func(v): return v is float or v is int):
			return false
	for entry in data.casses:
		if not entry is Array or entry.size() != 3 or not entry.all(func(v): return v is float or v is int):
			return false
	return true

# skip : fichiers et sous-dossiers de ce dossier (pas plus bas) à ne pas copier ; un .tmp (écriture interrompue) ne l'est jamais.
static func copy_folder(from: String, to: String, skip: Array = []) -> bool:
	var dir := DirAccess.open(from)
	if dir == null:
		return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(to))
	for sub in dir.get_directories():
		if sub in skip:
			continue
		if not copy_folder(from.path_join(sub), to.path_join(sub)):
			return false
	for name in dir.get_files():
		if name in skip or name.ends_with(".tmp"):
			continue
		if DirAccess.copy_absolute(ProjectSettings.globalize_path(from.path_join(name)), ProjectSettings.globalize_path(to.path_join(name))) != OK:
			return false
	return true

static func delete_folder(path: String) -> bool:
	var dir := DirAccess.open(path)
	if dir == null:
		return not DirAccess.dir_exists_absolute(path)
	# Les fichiers cachés aussi (desktop.ini, noms en « . » sous Linux) : sinon le dossier resterait.
	dir.include_hidden = true
	for sub in dir.get_directories():
		delete_folder(path.path_join(sub))
	for name in dir.get_files():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path.path_join(name)))
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK

static func folder_size(path: String) -> int:
	var dir := DirAccess.open(path)
	if dir == null:
		return 0
	var total := 0
	for sub in dir.get_directories():
		total += folder_size(path.path_join(sub))
	for name in dir.get_files():
		# Sans ouvrir le fichier (0.1.3.2) : bien plus rapide sur beaucoup de petits fichiers.
		total += maxi(FileAccess.get_size(path.path_join(name)), 0)
	return total

static func size_text(bytes: int) -> String:
	if bytes < 1024:
		return "%d o" % bytes
	return ("%.1f Ko" % (bytes / 1024.0) if bytes < 1048576 else "%.1f Mo" % (bytes / 1048576.0)).replace(".", ",")

# 0.0.5.20 : dossier d'un monde nommé comme le monde (demande de l'utilisateur), nettoyé pour rester sûr :
# lettres, chiffres, espaces et - _ ( ) . ' gardés, le reste remplacé par « _ » ; pas de point ni d'espace
# au bout, pas de nom réservé de Windows, 48 caractères au plus ; « (2) », « (3) »… si déjà pris.
const RESERVED_NAMES := ["CON", "PRN", "AUX", "NUL", "COM1", "COM2", "COM3", "COM4", "COM5", "COM6", "COM7", "COM8", "COM9", "LPT1", "LPT2", "LPT3", "LPT4", "LPT5", "LPT6", "LPT7", "LPT8", "LPT9"]

static func clean_folder_name(name: String) -> String:
	var result := ""
	for character in name:
		var code := character.unicode_at(0)
		var allowed := character in " -_().'" or (code >= 48 and code <= 57) or (code >= 65 and code <= 90) or (code >= 97 and code <= 122) or code >= 192
		result += character if allowed else "_"
	result = result.strip_edges()
	while result.ends_with(".") or result.ends_with(" "):
		result = result.left(result.length() - 1)
	while result.begins_with("."):
		result = result.substr(1)
	if result.is_empty():
		result = "Monde"
	if result.to_upper() in RESERVED_NAMES or result.get_slice(".", 0).to_upper() in RESERVED_NAMES:
		result += "_"
	return result.left(48)

static func valid_folder_name(folder: String) -> bool:
	return not folder.is_empty() and clean_folder_name(folder) == folder

static func unique_folder_name(name: String, taken: Array) -> String:
	var base := clean_folder_name(name)
	var lowered := taken.map(func(each: String): return each.to_lower())
	var candidate := base
	var number := 2
	while candidate.to_lower() in lowered:
		var suffix := " (%d)" % number
		candidate = base.left(48 - suffix.length()) + suffix
		number += 1
	return candidate
