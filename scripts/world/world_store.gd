extends RefCounted
# 0.0.5 : un dossier par monde (user://mondes/<identifiant>/) :
#   monde.json            nom, graine, mode, date de création, version du format
#   joueur.json           position et regard
#   zones/modifications.json  blocs posés et cassés par rapport au terrain recalculé avec la graine
# Écriture sûre (fichier temporaire, puis remplacement). Un fichier illisible n'est jamais écrasé :
# il est renommé « <nom>.illisible-<date> » et gardé dans le dossier.
# Étapes suivantes du Monde : zones de 8 m (format 2), terrain lisse par densité (format 3).
const Files = preload("res://scripts/launcher/safe_files.gd")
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
	if not path.is_absolute_path():
		return false
	Files.make_dirs(path.get_base_dir())
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	var text := JSON.stringify(data, "	", true, exact)
	file.store_string(text)
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK or not Files.whole(temporary, text):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary))
		return false
	return Files.replace(temporary, path)

# Résultat : {"data": …} si lisible, {"missing": true} si absent, {"error": message} si illisible
# (le fichier est alors mis de côté, jamais supprimé), {"held": true} si un autre programme le tient (safe_files.gd : open_own).
static func read_json(path: String, check: Callable) -> Dictionary:
	var opened := Files.open_own(path)
	if not opened.has("file"):
		return opened
	var data: Variant = null
	if opened.file != null:
		var parser := JSON.new()
		if parser.parse(opened.file.get_as_text()) == OK:
			data = parser.data
		opened.file.close()
	if data is Dictionary and check.call(data):
		return {"data": data}
	var kept := Files.set_aside(path)
	return {"held": true} if kept.is_empty() else {"error": "Fichier illisible mis de côté : %s" % kept}

static func base_data(item: Dictionary) -> Dictionary:
	var data := {"format": FORMAT, "id": item.id, "nom": item.name, "graine": item.seed, "mode": item.get("mode", "default"),
		"mode_developpeur_utilise": item.get("developer_used", false), "creation": item.get("created", ""), "terrain": "blocs", "generation": item.get("generation", {}).duplicate(true),
		"mode_de_jeu": item.get("game_mode", "creative"),
		# 0.1.2.4 : passé au moins une fois en Créatif (définitif).
		"creatif_utilise": is_true(item.get("creative_used")) or item.get("game_mode", "creative") == "creative",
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

# --- 0.1.3.4 (#441) : dans une instance, monde.json dit tout d'un monde, comme sa ligne de worlds.json ---

# monde.json → la ligne du monde dans la liste (world_catalog.gd).
const BASE_KEYS := {"id": "id", "nom": "name", "graine": "seed", "mode": "mode", "mode_developpeur_utilise": "developer_used", "creation": "created",
	"generation": "generation", "mode_de_jeu": "game_mode", "creatif_utilise": "creative_used", "objets_a_la_mort": "death_items", "jour_et_nuit": "day_cycle",
	"duree_jour": "day_length", "cycle_lune": "moon_cycle", "rattraper_le_temps": "catch_up", "difficulte": "difficulty", "attributs": "attributes",
	"animaux": "animals", "regles": "rules"}
# Les réglages du monde que cette version du jeu ne connaît pas, gardés tels quels.
const OTHERS := "autres_reglages"
# Le nom de son dossier quand monde.json a été écrit : s'il a changé, le joueur l'a renommé dans l'explorateur.
const PLACE := "dossier"
# Le nom qu'il aura une fois déplacé, écrit juste avant : coupé entre les deux, ce n'est pas le joueur qui l'a renommé.
const NEXT := "dossier_suivant"

# Un fichier retouché à la main peut contenir n'importe quoi : « x == true » arrête le programme si x est un texte.
static func is_true(value: Variant) -> bool:
	return value is bool and value

static func item_of(base: Dictionary) -> Dictionary:
	var item := {}
	for key: String in BASE_KEYS:
		if base.has(key):
			item[BASE_KEYS[key]] = base[key]
	# Absents d'une ligne tant qu'il n'y a rien à dire.
	if not is_true(item.get("creative_used")):
		item.erase("creative_used")
	if item.get("animals") is Dictionary and item.animals.is_empty():
		item.erase("animals")
	if base.get(OTHERS) is Dictionary:
		item.merge(base[OTHERS])
	return item

# Ce que monde.json contient de plus que ce que cette version y écrit.
static func extras_of(base: Dictionary) -> Dictionary:
	var result := {}
	for key: String in base:
		if not BASE_KEYS.has(key) and not key in ["format", "terrain", OTHERS, PLACE, NEXT]:
			result[key] = base[key]
	# Écrits autrement par une version plus récente : ils restent.
	if (base.get("format") is float or base.get("format") is int) and base.format > FORMAT:
		result.format = base.format
	if base.get("terrain") is String and base.terrain != "blocs":
		result.terrain = base.terrain
	return result

static func full_base(item: Dictionary, extras := {}) -> Dictionary:
	var data := base_data(item)
	for key: String in {"attributs": "attributes", "animaux": "animals"}:
		if not item.has(BASE_KEYS[key]):
			data.erase(key)
	var others := {}
	for key: String in item:
		if key != "folder" and not key in BASE_KEYS.values():
			others[key] = item[key]
	if not others.is_empty():
		data[OTHERS] = others
	data[PLACE] = str(item.get("folder", item.id))
	data.merge(extras, true)
	return data

# Le même contenu, une fois écrit ? (JSON ne connaît que les nombres à virgule.) Dans une liste : un texte et un nombre ne se comparent pas seuls.
static func same_json(read: Variant, wanted: Variant) -> bool:
	return JSON.parse_string(JSON.stringify([wanted], "", true, true)) == JSON.parse_string(JSON.stringify([read], "", true, true))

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

# Les fichiers d'un dossier d'un monde : {leur nom: où les lire}. Un .tmp n'y est que s'il ne reste que lui, entier : il y a alors le nom de son fichier
# (0.1.3.6 ; safe_files.gd : found).
static func files_in(path: String) -> Dictionary:
	var result := {}
	var names := DirAccess.get_files_at(path) if path.is_absolute_path() and DirAccess.dir_exists_absolute(path) else PackedStringArray()
	for name in names:
		if not name.ends_with(".tmp"):
			result[name] = path.path_join(name)
	for name in names:
		var wanted := name.trim_suffix(".tmp")
		if wanted == name or result.has(wanted) or name.ends_with(Files.COPIED):
			continue
		# Le terrain de la 0.0.5, déjà réparti en zones, ne revient pas : il s'écrirait par-dessus elles (world.gd : _migrate_step1).
		if wanted == CHANGES_FILE.get_file() and names.size() > 1:
			continue
		var file := Files.found(path.path_join(wanted))
		if not file.is_empty():
			result[wanted] = file
	return result

# Un monde s'ouvre : avant sa première lecture, chaque .tmp resté seul reprend son nom ; lu comme absent, il serait écrasé au premier enregistrement.
# Renvoie le nom de celui qui ne le peut pas (tenu par un autre programme), ou "".
static func put_back(world: String) -> String:
	if world.is_empty():
		return ""
	for place: String in [world, world.path_join(ZONES_DIR), world.path_join("eau")]:
		var files := files_in(place)
		for name: String in files:
			if files[name].ends_with(".tmp") and not Files.put_back(place.path_join(name)):
				return name
	return ""

# skip : fichiers et sous-dossiers de ce dossier (pas plus bas) à ne pas copier.
static func copy_folder(from: String, to: String, skip: Array = []) -> bool:
	var dir := DirAccess.open(from)
	if dir == null:
		return false
	Files.make_dirs(to)
	for sub in dir.get_directories():
		if sub in skip:
			continue
		if not copy_folder(from.path_join(sub), to.path_join(sub)):
			return false
	var files := files_in(from)
	for name: String in files:
		if name in skip:
			continue
		if DirAccess.copy_absolute(ProjectSettings.globalize_path(files[name]), ProjectSettings.globalize_path(to.path_join(name))) != OK:
			return false
	return true

static func delete_folder(path: String) -> bool:
	# Garde-fou : une adresse vide, incomplète ou trop courte (C:/, C:/Users/quelqu'un) n'est jamais un dossier du jeu.
	var full := ProjectSettings.globalize_path(path).simplify_path().trim_suffix("/")
	if not path.is_absolute_path() or full.count("/") < (3 if full.contains(":") else 2):
		push_error("Effacement refusé : « %s »" % path)
		return false
	# Un lien (raccourci de dossier) : lui seul s'en va, jamais ce qu'il montre ; avant la 0.1.3.6, seulement ceux de l'intérieur. Impossible à savoir : pareil,
	# un dossier plein reste alors entier.
	var above := DirAccess.open(full.get_base_dir())
	if above == null or above.is_link(full.get_file()):
		return DirAccess.remove_absolute(full) == OK or not DirAccess.dir_exists_absolute(full)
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
# au bout, pas de nom réservé de Windows (safe_files.gd : refused), 48 caractères au plus ; « (2) », « (3) »… si déjà pris.
# before : comme avant la 0.1.3.6, où « nul.1 » donnait « nul.1_ », toujours refusé.
static func clean_folder_name(name: String, before := false) -> String:
	var result := _letters(name)
	if Files.refused(result):
		result = result + "_" if before else Files.allowed(result)
	return result.left(48).rstrip(" .")

static func _letters(name: String) -> String:
	var result := ""
	for character in name:
		var code := character.unicode_at(0)
		var allowed := character in " -_().'" or (code >= 48 and code <= 57) or (code >= 65 and code <= 90) or (code >= 97 and code <= 122) or code >= 192
		result += character if allowed else "_"
	result = result.strip_edges()
	while result.ends_with(".") or result.ends_with(" "):
		result = result.left(result.length() - 1)
	result = result.lstrip(" .")
	return "Monde" if result.is_empty() else result

# Le dossier d'un monde, lu dans une liste. Avant la 0.1.3.6, « nul.1 » donnait « nul.1_ », et « ... suite » « suite » avec une espace devant : refusés à la
# lecture, ces mondes n'étaient plus dans la liste. Un nom à donner, ou qu'une version d'avant doit accepter : clean_folder_name.
static func valid_folder_name(folder: String) -> bool:
	return not folder.is_empty() and folder.length() <= 48 and _letters(folder) == folder.lstrip(" ")

# 48 comme Windows les compte (0.1.3.7, #470) : avec 48 émojis, le jeu ne voyait plus ce que contient le dossier. Un nom plus long déjà donné reste lu.
static func unique_folder_name(name: String, taken: Array) -> String:
	var base := Files.short(clean_folder_name(name), 48).rstrip(" .")
	var lowered := taken.map(func(each: String): return each.to_lower())
	var candidate := base
	var number := 2
	while candidate.to_lower() in lowered:
		var suffix := " (%d)" % number
		candidate = Files.short(base, 48 - suffix.length()) + suffix
		number += 1
	return candidate
