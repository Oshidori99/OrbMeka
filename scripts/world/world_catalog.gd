extends RefCounted
# Index des mondes (worlds.json, gardé tel quel : identifiant, nom, graine, mode). 0.0.5 : chaque monde a
# aussi son dossier (world_store.gd), avec monde.json, joueur.json et zones/ ; créé ici, copié, supprimé.
const Store = preload("res://scripts/world/world_store.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const WorldMetadata = preload("res://scripts/world/world_metadata.gd")
const Copies = preload("res://scripts/world/world_copies.gd")
const MAX_NAME_LENGTH := 48
const MAX_SEED := 4294967295
# Mode du monde : « default » garde les attributs par défaut ; « developer » utilise les
# réglages globaux (Paramètres → Attributs). 0.0.4.10 : retour au mode par défaut possible ; « developer_used »
# (mode développeur utilisé au moins une fois) reste alors vrai, définitivement (Informations du monde).
const MODE_DEFAULT := "default"
const MODE_DEVELOPER := "developer"
const MODE_NAMES := {MODE_DEFAULT: "Par défaut", MODE_DEVELOPER: "Mode développeur"}
# 0.0.7 : mode de jeu du monde (Paramètres → Monde, en partie), propre à chaque monde ; pour l'instant
# seulement enregistré. Monde sans ce champ (d'avant 0.0.7) : créatif, comme il se jouait jusque-là.
const GAME_SURVIVAL := "survival"
const GAME_CREATIVE := "creative"
const GAME_MODES := {GAME_SURVIVAL: "Survie", GAME_CREATIVE: "Créatif"}
# 0.0.8.1 (#205, demande de l'utilisateur) : objets à la mort, propre à chaque monde (Survie) : ils tombent sur place
# (par défaut, à récupérer, gardés pour toujours) ou on les garde. Choisi à la création, modifiable dans Paramètres → Monde.
const DEATH_DROP := "drop"
const DEATH_KEEP := "keep"
const DEATH_ITEMS := {DEATH_DROP: "Tombent sur place", DEATH_KEEP: "Gardés"}
# 0.0.8.43 (demandes de l'utilisateur) : le jour et la nuit, propres à chaque monde (Paramètres → Monde) : jour et nuit
# ou toujours le jour, durée d'une journée (minutes réelles), cycle de la lune (jours de jeu ; en vrai environ 29,5).
# 0.0.9.2 (#159 monde vivant, décision du 12.12) : « Rattraper le temps » : au retour dans un endroit quitté, les animaux
# ont continué leur vie (Oui, par défaut) ou sont retrouvés tels quels (Non). Choisi à la création, modifiable ensuite.
const TIME_OPTIONS := {"day_cycle": {"label": "Jour et nuit", "options": {"cycle": "Jour et nuit", "day": "Toujours le jour"}, "default": "cycle"},
	"day_length": {"label": "Durée d'une journée", "options": {"12": "12 min", "24": "24 min", "48": "48 min"}, "default": "24",
		# 0.1.2.4 (#199) : dans le panneau de commandes, n'importe quel nombre entier de minutes.
		"range": Vector2i(6, 120)},
	"moon_cycle": {"label": "Pleine lune", "options": {"28": "Tous les 28 jours", "8": "Tous les 8 jours"}, "default": "28"},
	"catch_up": {"label": "Rattraper le temps", "options": {"yes": "Oui", "no": "Non"}, "default": "yes"},
	# 0.0.9.12 (#333, décisions de l'utilisateur du 12.12) : difficulté du monde (Moyen par défaut ; world.gd).
	"difficulty": {"label": "Difficulté", "options": {"celeste": "Céleste", "paix": "Paix", "facile": "Facile", "moyen": "Moyen", "difficile": "Difficile"}, "default": "moyen"}}

static func valid_option(key: String, choice: Variant) -> bool:
	var spec: Dictionary = TIME_OPTIONS.get(key, {})
	if spec.is_empty() or not choice is String:
		return false
	return spec.options.has(choice) or (spec.has("range") and choice.is_valid_int() and choice == str(int(choice)) and int(choice) >= spec.range.x and int(choice) <= spec.range.y)

static func option_text(key: String, choice: String) -> String:
	return TIME_OPTIONS[key].options.get(choice, choice + " min")

var worlds: Array[Dictionary] = []
var last_error := ""
var load_error := ""
# 0.0.5.37 : mondes illisibles (par exemple créés par une version plus récente) : gardés tels quels dans le fichier,
# sans bloquer les autres ; leurs dossiers ne sont jamais touchés.
var unreadable_worlds: Array = []
var load_notice := ""
var storage_path: String
# Dossier des mondes : user://mondes ; à côté de l'index pour les tests (ex. « …-test-mondes »).
var worlds_root: String
# Message de réparation (monde.json illisible mis de côté et recréé), affiché dans Mes mondes.
var repair_note := ""
var rng := RandomNumberGenerator.new()
# 0.0.6 : les autres listes de mondes (world_shelves.gd) : un nom reste unique dans toutes.
var siblings: Array = []

# 0.0.6 : root choisi pour les listes mises en sécurité (world_shelves.gd).
func _init(path: String = "user://worlds.json", root: String = "") -> void:
	storage_path = path
	worlds_root = root if not root.is_empty() else (Store.ROOT if path == "user://worlds.json" else path.get_basename() + "-mondes")
	rng.randomize()
	_load_worlds()
	if load_error.is_empty():
		_migrate_folders()

# 0.0.5.20 : dossier au nom du monde (« folder », nettoyé par world_store.gd) ; anciens mondes : identifiant.
func world_folder(id: String) -> String:
	if not Store.valid_id(id):
		return ""
	for item in worlds:
		if item.id == id:
			return _item_folder(item)
	return Store.folder(worlds_root, id)

func _item_folder(item: Dictionary) -> String:
	return _home(item).path_join(item.get("folder", item.id))

# Où est rangé le dossier d'un monde (0.1.3.4 : dans une instance, un vrai dossier ; world_tree.gd).
func _home(_item: Dictionary) -> String:
	return worlds_root

# Dossiers déjà pris : ceux des mondes et ceux présents sur le disque (jamais réutilisés ni effacés).
func _taken_folders(except_id: String = "") -> Array:
	var taken: Array = []
	if DirAccess.dir_exists_absolute(worlds_root):
		taken.append_array(Array(DirAccess.get_directories_at(worlds_root)))
	for item in worlds:
		if item.id != except_id:
			taken.append(item.get("folder", item.id))
		else:
			taken.erase(item.get("folder", item.id))
	return taken


# Migration (0.0.5) : un monde sans dossier reçoit son monde.json, sans rien perdre de l'index.
func _migrate_folders() -> void:
	for item in worlds:
		if not Store.valid_id(item.id):
			continue
		# 0.1.3.2 (#440) : une reprise de copie coupée au milieu est d'abord finie, ou annulée.
		Copies.recover(world_folder(item.id))
		var result := Store.read_json(world_folder(item.id).path_join(Store.BASE_FILE), Store.valid_base)
		# 0.1.3.6 : tenu par un autre programme : ni abîmé ni absent, il n'est pas récrit.
		if result.has("held"):
			continue
		if result.has("error"):
			repair_note = "« %s » : %s ; recréé depuis la liste des mondes." % [item.name, result.error]
		elif result.has("data"):
			item["created"] = str(result.data.get("creation", ""))
			item["generation"] = Generation.normalized(result.data.get("generation", {}))
			# 0.0.9.2 : versions d'apparition des animaux notées dans monde.json mais absentes de la liste : reprises.
			if not item.has("animals") and result.data.get("animaux") is Dictionary and not result.data.animaux.is_empty():
				item["animals"] = clean_animals(result.data.animaux)
			continue
		# Ancien monde sans date : conserver l'inconnu, jamais la date de migration.
		_write_base(item)
	_name_folders()

# 0.0.5.20 : les dossiers des mondes (identifiant avant) prennent le nom du monde ; si le renommage du dossier
# échoue, le monde garde son ancien dossier (rien n'est perdu).
func _name_folders() -> void:
	var changed := false
	for item in worlds:
		if not Store.valid_id(item.id) or item.has("folder"):
			continue
		var wanted := Store.unique_folder_name(item.name, _taken_folders(item.id))
		var from := _item_folder(item)
		var to := worlds_root.path_join(wanted)
		if DirAccess.dir_exists_absolute(from) and not DirAccess.dir_exists_absolute(to):
			if DirAccess.rename_absolute(ProjectSettings.globalize_path(from), ProjectSettings.globalize_path(to)) != OK:
				continue
		elif DirAccess.dir_exists_absolute(to):
			continue
		item.folder = wanted
		changed = true
	if changed:
		_save_worlds()

# Change le dossier d'un monde renommé (même nettoyage) ; garde l'ancien si c'est impossible.
func _rename_folder(item: Dictionary) -> void:
	var wanted := Store.unique_folder_name(item.name, _taken_folders(item.id))
	var from := _item_folder(item)
	if wanted == item.get("folder", item.id):
		return
	var to := _home(item).path_join(wanted)
	if DirAccess.dir_exists_absolute(from) and DirAccess.rename_absolute(ProjectSettings.globalize_path(from), ProjectSettings.globalize_path(to)) != OK:
		return
	item.folder = wanted

# Ce que fait action a déjà commencé sur le disque : un antivirus peut tenir un instant les fichiers tout neufs. Insiste 2 s avant de le dire raté (0.1.3.7, #470).
func _insist(action: Callable) -> bool:
	var start := Time.get_ticks_msec()
	while not action.call():
		if Time.get_ticks_msec() - start > 2000:
			return false
		OS.delay_msec(100)
	last_error = ""
	return true

func _write_base(item: Dictionary) -> bool:
	return Store.valid_id(item.id) and Store.write_json(_item_folder(item).path_join(Store.BASE_FILE), Store.base_data(item))

func _write_base_for(id: String) -> void:
	for item in worlds:
		if item.id == id:
			_write_base(item)

func world_size(id: String) -> int:
	var path := world_folder(id)
	# 0.1.3.2 (#440) : ses copies à part.
	return 0 if path.is_empty() else Store.folder_size(path) - Copies.size(path)

# Tous les noms pris, ceux des mondes illisibles compris (pas de conflit quand une version plus récente les relira).
# 0.0.7.10 : nom donné à un monde créé sans nom : « T » suivi du plus grand numéro déjà pris + 1 (T1 au début).
func next_auto_name() -> String:
	var highest := 0
	var pattern := RegEx.create_from_string("^[Tt]([0-9]{1,6})$")
	for item in _named_worlds():
		var found := pattern.search(str(item.get("name", "")).strip_edges())
		if found != null:
			highest = maxi(highest, found.get_string(1).to_int())
	return "T%d" % (highest + 1)

func _named_worlds() -> Array:
	var others: Array = []
	for sibling in siblings:
		others.append_array(sibling.worlds)
	return worlds + others + unreadable_worlds.filter(func(item): return item is Dictionary and item.get("id") is String and item.get("name") is String)

# Réglages connus qui peuvent manquer à un monde : absents, ou illisibles et donc oubliés exprès.
const KNOWN_KEYS := ["creative_used", "attributes", "rules", "animals", "folder"]

# 0.1.3.2 (#440) : mondes gardés dont le terrain vient d'une version plus récente du jeu : montrés, jamais ouverts.
func future_worlds() -> Array:
	return unreadable_worlds.filter(func(item: Variant) -> bool:
		if not item is Dictionary or not item.get("id") is String or not item.get("name") is String or not item.get("generation") is Dictionary:
			return false
		var version: Variant = item.generation.get("version")
		return (version is int or version is float) and version > Generation.VERSION and Store.valid_folder_name(str(item.get("folder", item.id))))

func _load_worlds() -> void:
	if not FileAccess.file_exists(storage_path):
		return
	var file := FileAccess.open(storage_path, FileAccess.READ)
	if file == null:
		load_error = "La liste des mondes ne peut pas être lue."
		return
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		load_error = "La liste des mondes est illisible ; le fichier est conservé."
		return
	var data: Variant = parser.data
	if not data is Dictionary or data.get("version") != 1 or not data.get("worlds") is Array:
		load_error = "La liste des mondes est illisible ; le fichier est conservé."
		return
	var loaded: Array[Dictionary] = []
	var ids: Array[String] = []
	var names: Array[String] = []
	for item in data.worlds:
		var entry := _entry(item)
		if entry.is_empty() or ids.has(entry.id) or names.has(entry.name.to_lower()):
			unreadable_worlds.append(item)
			continue
		ids.append(entry.id)
		names.append(entry.name.to_lower())
		loaded.append(entry)
	worlds = loaded
	if not unreadable_worlds.is_empty():
		load_notice = "%d monde(s) illisible(s) par cette version : conservé(s), mais pas affiché(s)." % unreadable_worlds.size()

# Une ligne de la liste, vérifiée et complétée ; {} : cette version ne sait pas la lire (elle est alors gardée telle quelle).
static func _entry(item: Variant) -> Dictionary:
	if not item is Dictionary or not item.get("id") is String or not item.get("name") is String:
		return {}
	var seed_value: Variant = item.get("seed")
	if not (seed_value is int or seed_value is float):
		return {}
	# Monde d'avant 0.0.3 (sans mode) : par défaut.
	var mode: Variant = item.get("mode", MODE_DEFAULT)
	if not MODE_NAMES.has(mode):
		return {}
	var clean_name: String = item.name.strip_edges()
	if item.id.is_empty() or clean_name.is_empty() or clean_name.length() > MAX_NAME_LENGTH or float(seed_value) != float(int(seed_value)) or seed_value < 0 or seed_value > MAX_SEED:
		return {}
	if not Generation.valid(item.get("generation", {})):
		return {}
	# Avant 0.0.4.10 (sans developer_used) : utilisé si le monde est en mode développeur.
	var used: bool = Store.is_true(item.get("developer_used")) or mode == MODE_DEVELOPER
	var entry := {"id": item.id, "name": clean_name, "seed": int(seed_value), "mode": mode, "developer_used": used, "created": str(item.get("created", "")), "generation": Generation.normalized(item.get("generation", {}))}
	entry.game_mode = item.get("game_mode") if GAME_MODES.has(item.get("game_mode")) else GAME_CREATIVE
	if Store.is_true(item.get("creative_used")):
		entry.creative_used = true
	entry.death_items = item.get("death_items") if DEATH_ITEMS.has(item.get("death_items")) else DEATH_DROP
	for key in TIME_OPTIONS:
		entry[key] = item.get(key) if valid_option(key, item.get(key)) else TIME_OPTIONS[key].default
	# 0.0.8.101 : attributs du monde (seulement ceux qui ne sont pas au défaut) ; absent : monde d'avant 0.0.8.101.
	if item.get("attributes") is Dictionary:
		entry.attributes = clean_attributes(item.attributes)
	# 0.1.2.4 (#199) : réglages du panneau de commandes ; absent : aucun changé.
	var rules := clean_attributes(item.rules) if item.get("rules") is Dictionary else {}
	if not rules.is_empty():
		entry.rules = rules
	# 0.0.9.2 : versions d'apparition des animaux ; absent : monde pas encore ouvert depuis 0.0.9.2.
	if item.get("animals") is Dictionary:
		entry.animals = clean_animals(item.animals)
	# 0.0.5.20 : dossier au nom du monde, refusé s'il n'est pas propre (jamais de chemin dangereux).
	if item.has("folder"):
		if not item.folder is String or not Store.valid_folder_name(item.folder):
			return {}
		entry.folder = item.folder
	# 0.1.3.2 (#440) : un réglage que cette version ne connaît pas (monde d'une version plus récente) est gardé tel quel.
	for key in item:
		if not entry.has(key) and not key in KNOWN_KEYS:
			entry[key] = item[key]
	return entry

func _save_worlds() -> bool:
	return _write_list(worlds + unreadable_worlds)

static func _list_text(lines: Array) -> String:
	return JSON.stringify({"version": 1, "worlds": lines}, "	", true, true)

func _write_list(lines: Array) -> bool:
	var temporary := storage_path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		last_error = "Impossible d'enregistrer la liste des mondes."
		return false
	var text := _list_text(lines)
	file.store_string(text)
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK or not Store.Files.whole(temporary, text):
		last_error = "L'enregistrement de la liste a échoué."
		return false
	if not Store.Files.replace(temporary, storage_path):
		last_error = "Impossible de remplacer la liste des mondes."
		return false
	return true

# 0.1.4 (#260) : « Mettre à jour ce monde » : ce que le prochain monde créé reprend d'un ancien (scripts/world/world_update.gd) : {"settings": ses réglages, "write": écrit
# son inventaire dans le nouveau dossier (son adresse), et rend "" ou ce qui l'empêche}. Vide : un monde ordinaire.
var carrying := {}

# 0.0.5.17 : un nouveau monde garde toujours ses réglages de génération (standard : Generation.defaults()) ;
# seuls les mondes d'avant 0.0.5.16 n'en ont pas (génération de 0.0.5.15).
func create_world(raw_name: String, raw_seed: String = "", mode: String = MODE_DEFAULT, developer_used: bool = false, generation: Dictionary = Generation.defaults()) -> Dictionary:
	last_error = ""
	if not Generation.valid(generation):
		last_error = "Paramètres de génération invalides."
		return {}
	if not MODE_NAMES.has(mode):
		last_error = "Mode de monde inconnu."
		return {}
	if not load_error.is_empty():
		last_error = load_error
		return {}
	var world_name := raw_name.strip_edges()
	# 0.0.7.10 (demande de l'utilisateur) : sans nom, le suivant de la série « T » (T56 après T55).
	if world_name.is_empty():
		world_name = next_auto_name()
	if world_name.length() > MAX_NAME_LENGTH:
		last_error = "Le nom doit contenir au maximum 48 caractères."
		return {}
	for item in _named_worlds():
		if item.name.nocasecmp_to(world_name) == 0:
			last_error = "Un monde porte déjà ce nom."
			return {}
	var seed_text := raw_seed.strip_edges()
	var terrain_seed: int = rng.randi()
	if not seed_text.is_empty():
		if not seed_text.is_valid_int() or seed_text.length() > 10:
			last_error = "La graine doit être un entier de 0 à %d." % MAX_SEED
			return {}
		terrain_seed = seed_text.to_int()
		if terrain_seed < 0 or terrain_seed > MAX_SEED:
			last_error = "La graine doit être un entier de 0 à %d." % MAX_SEED
			return {}
	# World identity is independent of seed: identical terrain can have multiple entries.
	var used_ids := worlds.map(func(item: Dictionary): return item.id)
	var world_id := str(rng.randi())
	while used_ids.has(world_id):
		world_id = str(rng.randi())
	var item := {"id": world_id, "name": world_name, "seed": terrain_seed, "mode": mode, "developer_used": developer_used or mode == MODE_DEVELOPER, "created": Time.get_datetime_string_from_system(), "generation": Generation.normalized(generation)}
	# 0.0.9.2 : un nouveau monde note tout de suite la version d'apparition de chaque espèce d'animal.
	item.animals = AnimalSpecies.current_versions()
	# 0.0.5.20 : dossier au nom du monde, jamais un dossier déjà présent (rien à effacer, rien de repris).
	item.folder = Store.unique_folder_name(world_name, _taken_folders())
	if not carrying.is_empty():
		item.merge(carrying.settings, true)
		# Avant monde.json : arrêté net ici, ce dossier n'est pas encore un monde ; aucun n'arrive dans la liste sans l'inventaire qu'il devait avoir.
		var wrong: String = carrying.write.call(_item_folder(item))
		if not wrong.is_empty():
			Store.delete_folder(_item_folder(item))
			last_error = wrong
			return {}
	if not _write_base(item):
		if not carrying.is_empty():
			Store.delete_folder(_item_folder(item))
		last_error = "Impossible de créer le dossier du monde."
		return {}
	# 0.0.7.10 : statistiques : la version du jeu qui a créé ce monde.
	WorldMetadata.start_stats(_item_folder(item))
	worlds.append(item)
	if not _insist(_save_worlds):
		worlds.pop_back()
		Store.delete_folder(_item_folder(item))
		return {}
	carrying = {}
	return item.duplicate()

func find_world(id: String) -> Dictionary:
	for item in worlds:
		if item.id == id:
			return item.duplicate()
	return {}
func rename_world(id: String, raw_name: String) -> bool:
	last_error = ""
	if not load_error.is_empty():
		last_error = load_error
		return false
	var clean_name := raw_name.strip_edges()
	if clean_name.is_empty() or clean_name.length() > MAX_NAME_LENGTH:
		last_error = "Saisissez un nom de 1 à 48 caractères."
		return false
	for item in _named_worlds():
		if item.id != id and item.name.nocasecmp_to(clean_name) == 0:
			last_error = "Un monde porte déjà ce nom."
			return false
	for index in range(worlds.size()):
		if worlds[index].id == id:
			var before: Dictionary = worlds[index].duplicate()
			worlds[index].name = clean_name
			# 0.0.5.20 : le dossier suit le nom du monde.
			_rename_folder(worlds[index])
			if not _insist(_save_worlds):
				# 0.1.3.2 : le dossier aussi reprend son nom, sinon la liste gardée sur le disque ne le retrouverait plus.
				var now := _item_folder(worlds[index])
				if now == _item_folder(before) or DirAccess.rename_absolute(ProjectSettings.globalize_path(now), ProjectSettings.globalize_path(_item_folder(before))) == OK:
					worlds[index] = before
					_write_base_for(id)
					return false
			# 0.1.3.7 : il ne peut pas le reprendre, un de ses fichiers est tenu : c'est donc fait. Ce qui manque se note au prochain enregistrement.
			_write_base_for(id)
			last_error = ""
			return true
	last_error = "Ce monde n'existe plus."
	return false

# Mode développeur ; la mention « utilisé au moins une fois » est définitive.
func enable_developer_mode(id: String) -> bool:
	last_error = ""
	if not load_error.is_empty():
		last_error = load_error
		return false
	for index in range(worlds.size()):
		if worlds[index].id == id:
			if worlds[index].get("mode", MODE_DEFAULT) == MODE_DEVELOPER:
				return true
			var before: Dictionary = worlds[index].duplicate()
			worlds[index]["mode"] = MODE_DEVELOPER
			worlds[index]["developer_used"] = true
			if not _save_worlds():
				worlds[index] = before
				return false
			_write_base_for(id)
			return true
	last_error = "Ce monde n'existe plus."
	return false

# 0.0.4.10 : retour au mode par défaut ; developer_used reste vrai.
func disable_developer_mode(id: String) -> bool:
	last_error = ""
	if not load_error.is_empty():
		last_error = load_error
		return false
	for index in range(worlds.size()):
		if worlds[index].id == id:
			if worlds[index].get("mode", MODE_DEFAULT) == MODE_DEFAULT:
				return true
			worlds[index]["mode"] = MODE_DEFAULT
			if not _save_worlds():
				worlds[index]["mode"] = MODE_DEVELOPER
				return false
			_write_base_for(id)
			return true
	last_error = "Ce monde n'existe plus."
	return false

# 0.1.2.4 (demande de l'utilisateur) : ce monde est-il passé au moins une fois en Créatif ? Définitif, comme « developer_used ».
static func creative_used(item: Dictionary) -> bool:
	return Store.is_true(item.get("creative_used")) or item.get("game_mode", GAME_CREATIVE) == GAME_CREATIVE

# 0.0.7 : mode de jeu (Survie ou Créatif) du monde, enregistré dans worlds.json et monde.json.
func set_game_mode(id: String, game_mode: String) -> bool:
	last_error = ""
	if not load_error.is_empty():
		last_error = load_error
		return false
	if not GAME_MODES.has(game_mode):
		last_error = "Mode de jeu inconnu."
		return false
	for index in range(worlds.size()):
		if worlds[index].id == id:
			# Un monde tout juste créé n'a pas encore de mode : le Créatif par défaut ne compte pas comme un passage.
			if worlds[index].get("game_mode", "") == game_mode:
				return true
			var before: Dictionary = worlds[index].duplicate()
			if game_mode == GAME_CREATIVE or before.get("game_mode", "") == GAME_CREATIVE:
				worlds[index]["creative_used"] = true
			worlds[index]["game_mode"] = game_mode
			if not _save_worlds():
				worlds[index] = before
				return false
			_write_base_for(id)
			return true
	last_error = "Ce monde n'existe plus."
	return false

# 0.0.8.1 (#205) : objets à la mort du monde (DEATH_ITEMS), enregistré dans worlds.json et monde.json.
func set_death_items(id: String, value: String) -> bool:
	last_error = ""
	if not load_error.is_empty():
		last_error = load_error
		return false
	if not DEATH_ITEMS.has(value):
		last_error = "Choix inconnu."
		return false
	for index in range(worlds.size()):
		if worlds[index].id == id:
			var before: String = worlds[index].get("death_items", DEATH_DROP)
			if before == value:
				return true
			worlds[index]["death_items"] = value
			if not _save_worlds():
				worlds[index]["death_items"] = before
				return false
			_write_base_for(id)
			return true
	last_error = "Ce monde n'existe plus."
	return false

# keep_copies (0.1.3.2, #440) : ses copies restent, pour pouvoir le reprendre un jour.
func delete_world(id: String, keep_copies := false) -> bool:
	last_error = ""
	if not load_error.is_empty():
		last_error = load_error
		return false
	for index in range(worlds.size()):
		if worlds[index].id == id:
			var removed: Dictionary = worlds[index]
			var removed_folder := _item_folder(removed)
			worlds.remove_at(index)
			# Only rewrite this catalog; never derive a file path from a world name.
			if not _save_worlds():
				worlds.insert(index, removed)
				return false
			# 0.0.5 : dossier du monde supprimé (chemin tiré de l'identifiant, jamais du nom).
			if keep_copies and Copies.count(removed_folder) > 0:
				for sub in DirAccess.get_directories_at(removed_folder):
					if sub != Copies.FOLDER:
						Store.delete_folder(removed_folder.path_join(sub))
				for file in DirAccess.get_files_at(removed_folder):
					DirAccess.remove_absolute(ProjectSettings.globalize_path(removed_folder.path_join(file)))
			else:
				Store.delete_folder(removed_folder)
			return true
	last_error = "Ce monde n'existe plus."
	return false

# Ce qui reste propre à la copie : tout le reste d'un monde est repris, un nouveau réglage compris, sans y penser (0.1.2.4, #431).
const OWN_KEYS := ["id", "name", "created", "folder"]
const OWN_FILES := [Store.BASE_FILE, WorldMetadata.STATS_FILE, Copies.FOLDER]

func duplicate_world(id: String) -> Dictionary:
	var original := find_world(id)
	if original.is_empty():
		last_error = "Ce monde n'existe plus."
		return {}
	var names := _named_worlds().map(func(item: Dictionary) -> String: return str(item.name).to_lower())
	var number := 1
	var copy_name := ""
	while copy_name.is_empty() or copy_name.to_lower() in names:
		var suffix := " (copie)" if number == 1 else " (copie %d)" % number
		copy_name = original.name.left(MAX_NAME_LENGTH - suffix.length()) + suffix
		number += 1
	var copy := create_world(copy_name, str(original.seed), original.get("mode", MODE_DEFAULT), original.get("developer_used", false), original.get("generation", {}))
	if copy.is_empty():
		return {}
	var kept := {}
	for key: String in original:
		if not key in OWN_KEYS:
			kept[key] = original[key]
	# Tout le dossier du monde (terrain, joueur, objets, eau, animaux…), sauf les fichiers propres à la copie.
	var from := world_folder(id)
	var whole := not DirAccess.dir_exists_absolute(from) or Store.copy_folder(from, world_folder(copy.id), OWN_FILES)
	if not whole or not _insist(_change.bind(copy.id, kept)):
		var gone := delete_world(copy.id)
		if gone or not whole:
			last_error = "La copie a échoué : le monde d'origine n'a pas changé." + ("" if gone else " « %s » n'est pas entier : le supprimer." % copy_name)
			return {}
		# 0.1.3.7 (#470) : un de ses fichiers est tenu trop longtemps. Elle est là, entière ; ses réglages se notent au prochain enregistrement.
		for item in worlds:
			if item.id == copy.id:
				item.merge(kept, true)
		last_error = ""
	# 0.1.3.2 (#440) : ce que la copie contient vient peut-être d'une version plus récente que ce jeu.
	var stats := WorldMetadata.read_stats(world_folder(copy.id))
	var newest := WorldMetadata.world_version(WorldMetadata.read_stats(from))
	if WorldMetadata.compared(newest) == "newer":
		stats.version_monde = newest
		WorldMetadata.write_stats(world_folder(copy.id), stats)
	return find_world(copy.id)

# Change des réglages d'un monde (une valeur nulle : le réglage n'est plus gardé), dans worlds.json et monde.json.
func _change(id: String, values: Dictionary) -> bool:
	last_error = ""
	if not load_error.is_empty():
		last_error = load_error
		return false
	for index in range(worlds.size()):
		if worlds[index].id == id:
			var before: Dictionary = worlds[index]
			var after := before.duplicate()
			for key: String in values:
				if values[key] == null:
					after.erase(key)
				else:
					after[key] = values[key].duplicate(true) if values[key] is Dictionary else values[key]
			if after == before:
				return true
			worlds[index] = after
			if not _save_worlds():
				worlds[index] = before
				return false
			_write_base_for(id)
			return true
	last_error = "Ce monde n'existe plus."
	return false

# 0.1.2.4 (#199) : réglages du panneau de commandes (rules.gd) : nom → nombre, seulement ceux qui ne sont pas d'origine.
func set_rules(id: String, rules: Dictionary) -> bool:
	var clean := clean_attributes(rules)
	return _change(id, {"rules": null if clean.is_empty() else clean})

# Tous les réglages du panneau vers un autre monde, ceux de RULE_OPTIONS compris ; ils remplacent les siens.
const RULE_OPTIONS := ["day_length"]
func copy_rules(from: String, to: String) -> bool:
	var source := find_world(from)
	if source.is_empty():
		last_error = "Ce monde n'existe plus."
		return false
	var values := {"rules": source.get("rules")}
	for key: String in RULE_OPTIONS:
		values[key] = source.get(key, TIME_OPTIONS[key].default)
	return _change(to, values)

# 0.0.9.2 (#324) : versions d'apparition des animaux d'un monde : espèce → entier ≥ 1, rien d'autre. Une espèce que
# cette version du jeu ne connaît pas est gardée telle quelle (monde ouvert par une version plus récente).
const AnimalSpecies = preload("res://scripts/animals/animal_species.gd")
const ANIMALS_FILE := "animaux.bin"

static func clean_animals(raw: Dictionary) -> Dictionary:
	var result := {}
	for key in raw:
		var value: Variant = raw[key]
		if key is String and not key.is_empty() and key.length() <= 32 and (value is float or value is int) and float(value) == float(int(value)) and int(value) >= 1 and int(value) <= 9999:
			result[key] = int(value)
	return result

# Notées à la première ouverture du monde depuis 0.0.9.2 (app.gd), puis à chaque espèce ajoutée : dans worlds.json et
# monde.json. Un numéro déjà noté ne change jamais.
func set_animals(id: String, versions: Dictionary) -> bool:
	last_error = ""
	if not load_error.is_empty():
		last_error = load_error
		return false
	var clean := clean_animals(versions)
	for index in range(worlds.size()):
		if worlds[index].id == id:
			var had: bool = worlds[index].has("animals")
			var before: Dictionary = worlds[index].get("animals", {})
			for species: String in before:
				clean[species] = before[species]
			if had and before == clean:
				return true
			worlds[index]["animals"] = clean
			if not _save_worlds():
				if had:
					worlds[index]["animals"] = before
				else:
					worlds[index].erase("animals")
				return false
			_write_base_for(id)
			return true
	last_error = "Ce monde n'existe plus."
	return false

# 0.0.8.101 : attributs d'un monde : nom → nombre, rien d'autre.
static func clean_attributes(raw: Dictionary) -> Dictionary:
	var result := {}
	for key in raw:
		var value: Variant = raw[key]
		if key is String and (value is float or value is int) and is_finite(float(value)):
			result[key] = float(value)
	return result

# 0.0.8.101 : les attributs d'un monde (UserSettings.world_attributes), enregistrés dans worlds.json et monde.json.
func set_attributes(id: String, attributes: Dictionary) -> bool:
	last_error = ""
	if not load_error.is_empty():
		last_error = load_error
		return false
	var clean := clean_attributes(attributes)
	for index in range(worlds.size()):
		if worlds[index].id == id:
			var had: bool = worlds[index].has("attributes")
			var before: Dictionary = worlds[index].get("attributes", {})
			if had and before == clean:
				return true
			worlds[index]["attributes"] = clean
			if not _save_worlds():
				if had:
					worlds[index]["attributes"] = before
				else:
					worlds[index].erase("attributes")
				return false
			_write_base_for(id)
			return true
	last_error = "Ce monde n'existe plus."
	return false

# 0.0.8.43 : un réglage du jour et de la nuit d'un monde (TIME_OPTIONS), enregistré dans worlds.json et monde.json.
func set_time_option(id: String, key: String, value: String) -> bool:
	last_error = ""
	if not load_error.is_empty():
		last_error = load_error
		return false
	if not valid_option(key, value):
		last_error = "Choix inconnu."
		return false
	for index in range(worlds.size()):
		if worlds[index].id == id:
			var before: String = worlds[index].get(key, TIME_OPTIONS[key].default)
			if before == value:
				return true
			worlds[index][key] = value
			if not _save_worlds():
				worlds[index][key] = before
				return false
			_write_base_for(id)
			return true
	last_error = "Ce monde n'existe plus."
	return false
