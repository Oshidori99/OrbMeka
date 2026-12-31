extends RefCounted
# 0.0.6 : trois listes de mondes (Paramètres généraux → Mondes) : « Par défaut » (worlds.json, user://mondes),
# « Sécurisés » (choisis par le joueur) et « Versions sécurisées » (ancien terrain ou anciens animaux). Chaque liste a son
# propre index et son propre dossier : les anciennes versions du jeu ne lisent que worlds.json, elles ne voient
# donc jamais les mondes mis en sécurité et ne peuvent pas les abîmer. Sous-dossiers (un seul niveau) et
# exceptions dans mondes-dossiers.json, que les anciennes versions ignorent aussi.
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Store = preload("res://scripts/world/world_store.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const Copies = preload("res://scripts/world/world_copies.gd")
const AnimalSpecies = preload("res://scripts/animals/animal_species.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const LISTS := ["default", "secure", "versions"]
const NAMES := Copies.LIST_NAMES
const ICONS := {"default": "🌍", "secure": "🔒", "versions": "🕰️"}
const HELP := {
	"default": "Mondes visibles par toutes les versions du jeu.",
	"secure": "Mondes mis à l'abri : seules les versions qui connaissent ces dossiers les voient, aucune ancienne version ne peut les modifier.",
	"versions": "Mondes dont le terrain ou les animaux sont d'une ancienne version, mis à l'abri de la même façon ; les ramener dans « Par défaut » en fait une exception. Aussi les mondes venus d'une version plus récente que ce jeu.",
}
const HELP_INSTANCE := "Les mondes de cette instance : les autres instances et les anciennes versions du jeu ne les voient pas."
const MAX_FOLDER_NAME := 32

# 0.1.3.3 : dans une instance (scripts/launcher/instances.gd), les mondes ne sont qu'à elle.
static func help(list: String) -> String:
	return HELP_INSTANCE if list == "default" and FileAccess.file_exists("user://instance.json") else HELP[list]

var catalogs := {}
# Sous-dossiers de chaque liste, monde → sous-dossier, mondes anciens gardés dans « Par défaut » (exceptions).
var folders := {"default": [], "secure": [], "versions": []}
var placed := {}
var exceptions: Array = []
var organization_path: String
var last_error := ""

# 0.1.3.4 (#441) : dans une instance, de vrais dossiers (world_tree.gd, tree_shelves.gd) ; le jeu principal garde ses trois listes.
const TREE := "res://scripts/world/world_tree.gd"
const TREE_SHELVES := "res://scripts/world/tree_shelves.gd"

# Le catalogue des mondes de ce dossier de données, et ce qui les range.
static func open(path := "user://worlds.json") -> RefCounted:
	return load(TREE).new(path) if Folders.on(path.get_base_dir()) else Catalog.new(path, Copies.places(path).default.root)

static func of(catalog: RefCounted) -> RefCounted:
	return load(TREE_SHELVES).new(catalog) if catalog.get("places") is Dictionary else load("res://scripts/world/world_shelves.gd").new(catalog)

func _init(default_catalog: Catalog = null) -> void:
	if default_catalog == null:
		return
	var path: String = default_catalog.storage_path
	var places := Copies.places(path)
	catalogs.default = default_catalog
	catalogs.secure = Catalog.new(places.secure.index, places.secure.root)
	catalogs.versions = Catalog.new(places.versions.index, places.versions.root)
	organization_path = Copies.folders_file(path)
	for list in LISTS:
		catalogs[list].siblings = LISTS.filter(func(other): return other != list).map(func(other): return catalogs[other])
	_read()

# Règle (22.12, #396) : une nouveauté réservée aux nouveaux mondes a toujours un numéro regardé ici.
static func is_old(item: Dictionary) -> bool:
	return not item.is_empty() and (old_terrain(item) or not old_animals(item).is_empty())

static func old_terrain(item: Dictionary) -> bool:
	return int(item.get("generation", {}).get("version", 0)) < Generation.VERSION

# 0.0.9.44 (#396) : espèces dont ce monde garde une ancienne version d'apparition. Une espèce absente ne compte pas :
# elle prend la version actuelle à l'ouverture ; une espèce inconnue vient d'une version plus récente du jeu.
static func old_animals(item: Dictionary) -> Array:
	var saved: Variant = item.get("animals")
	if not saved is Dictionary:
		return []
	return AnimalSpecies.SPECIES.keys().filter(func(species): return int(saved.get(species, AnimalSpecies.SPECIES[species].version)) < int(AnimalSpecies.SPECIES[species].version))

# Ce qui est ancien, pour le message à l'ouverture.
static func old_text(item: Dictionary) -> String:
	var lines: Array = []
	if old_terrain(item):
		lines.append("Terrain : génération version %d ; cette version du jeu utilise la version %d." % [int(item.get("generation", {}).get("version", 0)), Generation.VERSION])
	var animals := old_animals(item)
	if not animals.is_empty():
		lines.append("Animaux d'une version plus ancienne : %s." % ", ".join(animals.map(func(species): return str(AnimalSpecies.SPECIES[species].name).to_lower())))
	return "\n".join(lines)

# --- 0.1.3.2 (#440) : la version de chaque monde, comparée à celle du jeu ---

# La version la plus récente du jeu qui a ouvert ce monde (« » : jamais notée).
func version_of(id: String) -> String:
	return _read_versions(id)[1]

# Celle qui l'a créé (0.1.3.3 ; « » : avant la 0.0.7.10, jamais notée).
func made_with(id: String) -> String:
	return _read_versions(id)[0]

func _read_versions(id: String) -> Array:
	if not _versions.has(id):
		var list := list_of(id)
		var stats: Dictionary = {} if list.is_empty() else Copies.WorldMetadata.read_stats(catalogs[list].world_folder(id))
		_versions[id] = [str(stats.get("version_creation", "")), Copies.WorldMetadata.world_version(stats)]
		_stats[id] = stats
	return _versions[id]

# Lues une fois par affichage de la liste (un petit fichier par monde).
var _versions := {}
var _stats := {}

# Tout ce que ce fichier dit, pour trier et filtrer (0.1.4.1, #529).
func stats_of(id: String) -> Dictionary:
	_read_versions(id)
	return _stats[id]

func forget_versions() -> void:
	_versions = {}
	_stats = {}

# Le monde, quelle que soit sa liste ; {} s'il n'existe pas.
func world_of(id: String) -> Dictionary:
	var list := list_of(id)
	return {} if list.is_empty() else catalogs[list].find_world(id)

func is_newer(id: String) -> bool:
	return Copies.WorldMetadata.compared(version_of(id)) == "newer"

# Les mondes montrés dans une liste : un monde de « Par défaut » venu d'une version plus récente se montre dans « Versions
# sécurisées », sans que ses fichiers bougent : dans la bonne version du jeu, il est à sa place habituelle.
func shown_in(list: String) -> Array:
	if list == "secure":
		return catalogs.secure.worlds
	var newer: Array = catalogs.default.worlds.filter(func(item: Dictionary) -> bool: return is_newer(item.id))
	if list == "default":
		return catalogs.default.worlds.filter(func(item: Dictionary) -> bool: return not item in newer)
	return catalogs.versions.worlds + newer

# Mondes au terrain d'une version plus récente (toutes les listes) : [{"list", "item"}].
func future_worlds() -> Array:
	var result := []
	for list: String in LISTS:
		for item: Dictionary in catalogs[list].future_worlds():
			result.append({"list": list, "item": item})
	return result

# Mondes supprimés dont les copies sont gardées, dans une liste.
func removed_in(list: String) -> Array:
	var worlds: Catalog = catalogs[list]
	# Liste illisible : tous ses mondes passeraient pour supprimés.
	if not worlds.load_error.is_empty():
		return []
	return Copies.removed_worlds(worlds.worlds_root, (worlds.worlds + worlds.unreadable_worlds.filter(func(item: Variant) -> bool: return item is Dictionary)).map(func(item: Dictionary) -> String: return str(item.get("folder", item.get("id", "")))))

func list_of(id: String) -> String:
	for list in LISTS:
		if not catalogs[list].find_world(id).is_empty():
			return list
	return ""

# Sous-dossier d'un monde dans sa liste ("" : à la racine, aussi si le dossier n'existe plus).
func folder_of(id: String) -> String:
	var folder: String = placed.get(id, "")
	return folder if folder in folders.get(list_of(id), []) else ""

func worlds_in(list: String, folder: String) -> Array:
	return catalogs[list].worlds.filter(func(item): return folder_of(item.id) == folder)

func create_folder(list: String, raw_name: String) -> bool:
	last_error = ""
	var clean := raw_name.strip_edges()
	if clean.is_empty() or clean.length() > MAX_FOLDER_NAME:
		last_error = "Saisissez un nom de dossier de 1 à %d caractères." % MAX_FOLDER_NAME
		return false
	for folder in folders[list]:
		if folder.nocasecmp_to(clean) == 0:
			last_error = "Un dossier porte déjà ce nom."
			return false
	folders[list].append(clean)
	return _write()

# Seulement un dossier vide : aucun monde n'est jamais supprimé ici.
func delete_folder(list: String, folder: String) -> bool:
	last_error = ""
	if not worlds_in(list, folder).is_empty():
		last_error = "Ce dossier contient encore des mondes."
		return false
	folders[list].erase(folder)
	return _write()

func put_in_folder(id: String, folder: String) -> bool:
	last_error = ""
	if not folder.is_empty() and not folder in folders.get(list_of(id), []):
		last_error = "Ce dossier n'existe plus."
		return false
	if folder.is_empty():
		placed.erase(id)
	else:
		placed[id] = folder
	return _write()

# Déplace un monde (son dossier sur le disque et sa ligne d'index) d'une liste à l'autre. En cas d'échec,
# tout revient comme avant ; jamais rien d'effacé.
func move_world(id: String, to: String) -> bool:
	last_error = ""
	var from := list_of(id)
	if from.is_empty() or not to in LISTS:
		last_error = "Ce monde n'existe plus."
		return false
	if from == to:
		return true
	var source: Catalog = catalogs[from]
	var target: Catalog = catalogs[to]
	if not source.load_error.is_empty() or not target.load_error.is_empty():
		last_error = source.load_error if not source.load_error.is_empty() else target.load_error
		return false
	var index := -1
	for each in range(source.worlds.size()):
		if source.worlds[each].id == id:
			index = each
	var original: Dictionary = source.worlds[index]
	for item in target.worlds + target.unreadable_worlds:
		if item is Dictionary and (item.get("id") == id or str(item.get("name", "")).nocasecmp_to(original.name) == 0):
			last_error = "« %s » existe déjà dans « %s » : renommez-le d'abord." % [original.name, NAMES[to]]
			return false
	var item: Dictionary = original.duplicate(true)
	item.folder = Store.unique_folder_name(item.name, target._taken_folders())
	var from_folder := source._item_folder(original)
	var to_folder := target.worlds_root.path_join(item.folder)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(target.worlds_root))
	var moved := DirAccess.dir_exists_absolute(from_folder)
	if moved and DirAccess.rename_absolute(ProjectSettings.globalize_path(from_folder), ProjectSettings.globalize_path(to_folder)) != OK:
		last_error = "Impossible de déplacer le dossier du monde."
		return false
	target.worlds.append(item)
	var saved := target._save_worlds()
	if saved:
		source.worlds.remove_at(index)
		saved = source._save_worlds()
		if not saved:
			source.worlds.insert(index, original)
			target.worlds.pop_back()
			target._save_worlds()
	else:
		target.worlds.pop_back()
	if not saved:
		if moved:
			DirAccess.rename_absolute(ProjectSettings.globalize_path(to_folder), ProjectSettings.globalize_path(from_folder))
		last_error = "Impossible d'enregistrer le déplacement ; le monde reste où il était."
		return false
	placed.erase(id)
	# Un monde ancien ramené dans « Par défaut » devient une exception : il n'est plus rangé automatiquement.
	if to == "default" and is_old(item):
		if not id in exceptions:
			exceptions.append(id)
	else:
		exceptions.erase(id)
	_write()
	return true

# Paramètres → Mondes : range les mondes anciens de « Par défaut » dans « Versions sécurisées », sauf les exceptions.
func auto_secure() -> int:
	var count := 0
	for item in catalogs.default.worlds.duplicate():
		if is_old(item) and not item.id in exceptions and move_world(item.id, "versions"):
			count += 1
	return count

func _read() -> void:
	var result := Store.read_json(organization_path, func(data): return data is Dictionary)
	if not result.has("data"):
		return
	var data: Dictionary = result.data
	var saved_folders: Variant = data.get("folders", {})
	if saved_folders is Dictionary:
		for list in LISTS:
			for folder in saved_folders.get(list, []) if saved_folders.get(list) is Array else []:
				if folder is String and not folder.strip_edges().is_empty() and folder.length() <= MAX_FOLDER_NAME and not folder in folders[list]:
					folders[list].append(folder)
	var saved_placed: Variant = data.get("placed", {})
	if saved_placed is Dictionary:
		for id in saved_placed:
			if id is String and saved_placed[id] is String:
				placed[id] = saved_placed[id]
	var saved_exceptions: Variant = data.get("exceptions", [])
	if saved_exceptions is Array:
		exceptions = saved_exceptions.filter(func(id): return id is String)

func _write() -> bool:
	if Store.write_json(organization_path, {"version": 1, "folders": folders, "placed": placed, "exceptions": exceptions}):
		return true
	last_error = "Impossible d'enregistrer les dossiers des mondes."
	return false
