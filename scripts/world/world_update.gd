extends RefCounted
# « Mettre à jour ce monde » (0.1.4, #260, demande de l'utilisateur) : un nouveau monde, dans la génération d'aujourd'hui, avec l'inventaire d'un ancien.
# L'ancien monde n'est JAMAIS changé : rien ici n'écrit, ne renomme ni n'efface chez lui (world_store.gd : read_json met de côté un fichier abîmé, il ne sert
# donc pas ici). Le carnet de route et la fiche des animaux viennent aussi (choix de l'utilisateur, 30.12), et l'attente du cadeau de Nekoshi (0.1.4.1, #530) ; ni les
# constructions et le terrain creusé (#261), ni la carte et ses repères, ni les animaux eux-mêmes. Orbes de retour : world_survival.gd, give_start_orbs.
# - à la création (world_catalog.gd : carrying) : read, puis CARRIED_FILE écrit dans le nouveau dossier, avant son monde.json ;
# - à la première ouverture (world.gd) : waiting, give, puis done une fois objets.json et joueur.json enregistrés.
const Inventory = preload("res://scripts/items/inventory.gd")
const Store = preload("res://scripts/world/world_store.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const WorldMetadata = preload("res://scripts/world/world_metadata.gd")
const Files = Store.Files

# L'inventaire qui attend dans le nouveau monde : {"format", "inventaire": comme dans joueur.json, "mode": celui de l'ancien monde, "sacs_contenus": comme dans
# objets.json, "en_plus": objets sans case, "inconnus": combien ne sont pas venus, "carnet": {"cases", "vu", "ouvert", "animaux": les rencontres}, "vient_de": {"id",
# "nom", "version"}, "cadeau_reel": le dernier cadeau de Nekoshi, s'il y en a eu un}.
const CARRIED_FILE := "inventaire-repris.json"
# Dans joueur.json : cet inventaire a été donné (jamais deux fois).
const GIVEN := "inventaire_repris"
# Ce que cette version du jeu ne connaît pas, gardé tel quel à côté : jamais effacé par le jeu.
const APART_FILE := "objets-inconnus.json"
# Dans monde.json et la liste, pour toujours : le monde d'où celui-ci vient, {"id", "nom", "version", "date"} (pour #522). Un double et une copie la gardent.
const FROM := "vient_de"
const FORMAT := 1
# L'heure réelle du dernier cadeau, le même nom que dans joueur.json (« brioche »).
const GIFT := "cadeau_reel"

# La table de conversion : ce qui a changé de nom ou disparu, version par version. « avant » : pour un monde joué en dernier avant cette version-là (ou on ne sait
# pas) ; « epais » : ce qu'il devient à partir de THICK cm. Rien d'autre n'a disparu depuis la 0.0.7.2 (vérifié le 30.12.2026, dans tout l'historique).
const CHANGES := [
	{"avant": "0.0.8.30", "objet": "rameau", "devient": "branche", "epais": "tronc"},
]
const THICK := 4.0

# Les bornes de chaque caractéristique (inventory.gd : INSTANCE_FIELDS) ; ce qui dépasse est ramené au bord, l'objet reste.
const LIMITS := {"taille": [1, 7], "couleur": [0, 4], "essence": [0, 3], "lien": [0, 3], "pierre": [0, 1], "age": [1, 5], "souplesse": [1, 5], "rangees": [6, 10], "bretelle": [0, 1],
	"tas": [1, Inventory.LEAF_PILE], "ecorcage": [0, Inventory.BARK_MOST], "plantee": [0, 2], "reste": [0, 100], "solidite": [1.0, 100.0], "tours": [0, 99], "coups": [0, 9999], "forme": [0, 9999],
	"morte": [0, 1], "tordue": [0, 1], "pourrie": [0, 1], "rejet": [0, 1], "fendue": [0, 1], "relie": [0, 1], "durci": [0, 1], "ecorce": [0, 1], "allume": [0, 1], "servi": [0, 1], "brulee": [0, 1],
	"brule": [0.0, 100000.0], "longueur": [0.01, 100.0], "epaisseur": [0.1, 1000.0], "fin": [0.1, 1000.0], "diametre": [0.001, 10.0], "poids": [0.1, 1000000.0]}
# Un nombre écrit à la main ne remplit pas la mémoire : des objets uniques, au plus autant ; des poignées, bien plus.
const MOST_OBJECTS := 9999
const MOST_MATTER := 999999999
# Les sacs repris ont des numéros à eux, jamais ceux d'un monde déjà ouvert.
const FIRST_BAG := 100000
const DEEPEST := 8

# --- Lire l'ancien monde, sans rien y changer ---

static func _look(path: String) -> Dictionary:
	var place := Files.found(path)
	if place.is_empty():
		return {"missing": true}
	var file := Files.open_read(place)
	if file == null:
		return {"held": true} if Files.was_held() else {"damaged": true}
	var parser := JSON.new()
	return {"data": parser.data} if parser.parse(file.get_as_text()) == OK and parser.data is Dictionary else {"damaged": true}

const HELD := "« %s » : un autre programme s'en sert. Réessaie dans un instant."
const DAMAGED := "« %s » : son inventaire ne se lit pas (%s est abîmé). Rien n'est créé. Reprends d'abord une de ses copies (🗂️)."
const WAITS := "Ouvre d'abord « %s » une fois : l'inventaire qu'il a repris l'attend."
const GONE := "Le dossier de « %s » n'est plus là."

# Ce que l'ancien monde donne, prêt à écrire (CARRIED_FILE), avec en plus « apart » (APART_FILE) ; {"error"} : pourquoi rien ne peut venir ; « bare » : aucun objet ;
# « book » : quelque chose dans le carnet ou la fiche des animaux. item : sa ligne dans la liste ; folder : son dossier.
static func read(item: Dictionary, folder: String) -> Dictionary:
	if folder.is_empty() or not DirAccess.dir_exists_absolute(folder):
		return {"error": GONE % item.get("name", "")}
	var version := WorldMetadata.world_version(WorldMetadata.read_stats(folder))
	var result := {"format": FORMAT, "mode": Inventory.SURVIVAL if item.get("game_mode") == Catalog.GAME_SURVIVAL else Inventory.CREATIVE, "vient_de": {"id": item.id, "nom": item.name, "version": version}}
	var player := _look(folder.path_join(Store.PLAYER_FILE))
	if player.has("held") or player.has("damaged"):
		return {"error": HELD % item.name if player.has("held") else DAMAGED % [item.name, Store.PLAYER_FILE]}
	var data: Dictionary = player.get("data", {})
	# Lui-même mis à jour, et jamais ouvert depuis.
	if not _look(folder.path_join(CARRIED_FILE)).has("missing") and not Store.is_true(data.get(GIVEN)):
		return {"error": WAITS % item.name}
	var saved: Variant = data.get("inventaire", {})
	if not saved is Dictionary:
		return {"error": DAMAGED % [item.name, Store.PLAYER_FILE]}
	var objects := _look(folder.path_join(Store.OBJECTS_FILE))
	var converted := convert_items(saved, objects.get("data", {}).get("sacs_contenus"), result.mode, version)
	# Un sac posé plein garde ce qu'il contient dans l'autre fichier : illisible, il arriverait vide.
	if converted.bags_asked and (objects.has("held") or objects.has("damaged")):
		return {"error": HELD % item.name if objects.has("held") else DAMAGED % [item.name, Store.OBJECTS_FILE]}
	result.merge({"inventaire": converted.inventaire, "sacs_contenus": converted.sacs_contenus, "en_plus": converted.en_plus, "inconnus": converted.apart.size(), "apart": converted.apart})
	result.carnet = _book(data, item.name)
	if gift_time(data.get("brioche")) > 0.0:
		result[GIFT] = gift_time(data.brioche)
	result.bare = _count(result) == 0 and converted.apart.is_empty()
	result.book = not result.carnet.cases.is_empty() or not result.carnet.animaux.is_empty()
	return result

# Le carnet de route et les rencontres d'animaux, tels quels : le jeu ignore en les lisant ce qu'il ne connaît pas (carnet.gd, animals.gd). Abîmés : laissés, jamais une
# raison de ne pas créer le monde. Chaque rencontre garde le nom de son monde : son « jour 37 » n'est pas un jour du nouveau.
static func _book(data: Dictionary, from: String) -> Dictionary:
	var met := {}
	var saved: Variant = data.get("animaux")
	for species: String in saved if saved is Dictionary else {}:
		if saved[species] is Dictionary:
			met[species] = saved[species].duplicate(true)
			if not met[species].get("monde") is String or met[species].monde.is_empty():
				met[species].monde = from
	var ticks: Variant = data.get("carnet")
	return {"cases": ticks.filter(func(id: Variant) -> bool: return id is String) if ticks is Array else [], "vu": Store.is_true(data.get("carnet_vu")),
		"ouvert": Store.is_true(data.get("carnet_ouvert", not data.is_empty())), "animaux": met}

# Le dernier cadeau de Nekoshi, d'après « brioche » de joueur.json ou l'inventaire qui attend (0.1.4.1, #530) ; 0 : jamais, ou illisible.
static func gift_time(saved: Variant) -> float:
	var at: Variant = saved.get(GIFT) if saved is Dictionary else null
	return float(at) if (at is float or at is int) and is_finite(at) else 0.0

# Combien de cases viennent.
static func _count(carried: Dictionary) -> int:
	var total: int = carried.en_plus.size()
	for store: Variant in carried.inventaire.values():
		if store is Dictionary:
			for cells: Variant in store.values():
				total += cells.filter(func(cell: Variant) -> bool: return cell is Dictionary and not cell.is_empty()).size() if cells is Array else 0
	return total

# --- Convertir ---

var _version := ""
var _changes: Array = []
var _stored := {}
var _bags := {}
var _bag_ids := {}
var _asked := false
var _apart: Array = []
var _more: Array = []

# saved : « inventaire » de joueur.json ; stored : « sacs_contenus » de objets.json ; mode : celui de l'ancien monde ; changes : la table (essais).
static func convert_items(saved: Dictionary, stored: Variant, mode: String, version := "", changes := CHANGES) -> Dictionary:
	var work := new()
	work._version = version
	work._changes = changes
	work._stored = stored if stored is Dictionary else {}
	var stores := {"format": Inventory.FORMAT}
	var entry: bool = mode == Inventory.CREATIVE and saved.get("creatif_entree") is Dictionary
	for key: String in Inventory.SAVE_NAMES:
		var name: String = Inventory.SAVE_NAMES[key]
		# En Survie, ce que le Créatif a gardé de son côté (avant la 0.0.9.13) n'est pas au joueur.
		if saved.get(name) is Dictionary and (key == mode or mode == Inventory.CREATIVE):
			stores[name] = work._store(saved[name], key == Inventory.SURVIVAL)
	if entry:
		# Seulement pour comparer (inventory.gd : _back_to_survival) : rien de plus à dire.
		var told: Array = work._apart.duplicate()
		var more: Array = work._more.duplicate()
		stores.creatif_entree = work._store(saved.creatif_entree, false)
		work._apart = told
		work._more = more
	return {"inventaire": stores, "sacs_contenus": work._bags, "en_plus": work._more, "apart": work._apart, "bags_asked": work._asked}

const SIZES := {"grille": Inventory.GRID_SIZE, "barre": Inventory.BAR_SIZE, "sac": Inventory.BAG_SLOTS}

func _store(saved: Dictionary, survival: bool) -> Dictionary:
	var result := {}
	for name: String in SIZES:
		if not saved.get(name) is Array:
			continue
		var cells: Array = saved[name].map(func(cell: Variant) -> Variant: return _cell(cell, survival))
		# Plus de cases qu'aujourd'hui : ce qu'elles ont vient quand même.
		_more.append_array(cells.slice(SIZES[name]).filter(func(cell: Variant) -> bool: return cell != null))
		result[name] = cells.slice(0, SIZES[name])
	if saved.get("sacs") is Array:
		result.sacs = [null, null]
		for index in range(saved.sacs.size()):
			var worn := Inventory._read(_cell(saved.sacs[index], true))
			if worn.is_empty():
				continue
			if index < 2 and Inventory.is_bag(worn) and Inventory.count(worn) == 1 and not worn.pile[0].has("sac_id"):
				result.sacs[index] = Inventory.flat(worn.objet, worn.pile[0])
			else:
				_more.append(Inventory._saved(worn))
	for name: String in ["main", "rangement", "sac2_barre"]:
		if saved.has(name):
			result[name] = saved[name]
	return result

func _applies(change: Dictionary) -> bool:
	return _version.is_empty() or WorldMetadata.Launcher.older(_version, change.avant)

# Une case, prête pour inventory.gd (_read, qui jette sans rien dire ce qu'il ne comprend pas) ; null : vide, ou gardée de côté (_apart).
func _cell(value: Variant, survival: bool, deep := 0) -> Variant:
	if value == null or (value is Dictionary and value.is_empty()):
		return null
	if not value is Dictionary or not value.get("objet") is String:
		_apart.append(value)
		return null
	var id: String = value.objet
	var pile: Variant = value.get("pile")
	for change: Dictionary in _changes:
		if change.objet == id and _applies(change):
			var first: Variant = pile[0] if pile is Array and not pile.is_empty() else value
			var thick: Variant = first.get("epaisseur") if first is Dictionary else null
			id = change.epais if change.has("epais") and (thick is float or thick is int) and thick >= THICK else change.devient
	if not Inventory.ITEMS.has(id):
		_apart.append(value.duplicate(true))
		return null
	var kept := {"objet": id}
	var amount := 1
	if pile is Array:
		amount = pile.size()
	elif value.get("nombre") is float or value.get("nombre") is int:
		amount = int(clampf(float(value.nombre), 0.0, MOST_MATTER))
	elif not survival:
		# « Illimité », en Créatif seulement.
		kept.merge(_traits(id, value, deep))
		return kept
	if amount <= 0:
		return null
	if not Inventory.is_object(kept):
		kept.nombre = amount
	elif pile is Array:
		kept.pile = pile.map(func(unit: Variant) -> Dictionary: return _traits(id, unit if unit is Dictionary else {}, deep))
	else:
		var one := _traits(id, value, deep)
		kept.pile = range(mini(amount, MOST_OBJECTS)).map(func(_unit: int) -> Dictionary: return one.duplicate())
	return kept

# Les caractéristiques d'un objet : du bon genre et dans leurs bornes. Une que cette version ne connaît pas ferait jeter tout l'objet : elle seule s'en va.
func _traits(id: String, raw: Dictionary, deep: int) -> Dictionary:
	var kept := {}
	for field: String in Inventory.INSTANCE_FIELDS:
		var value: Variant = raw.get(field)
		if value is bool:
			value = int(value)
		if not (value is int or value is float) or not is_finite(float(value)) or field == "sac_id":
			continue
		var whole: bool = Inventory.INSTANCE_FIELDS[field] == TYPE_INT
		if LIMITS.has(field):
			value = clampf(float(value), LIMITS[field][0], LIMITS[field][1])
		kept[field] = int(value) if whole else float(value)
	if id in ["pomme", "pomme_epluchee"] and kept.has("taille"):
		kept.taille = mini(kept.taille, Inventory.APPLE_SIZES.size())
	# Coups ou usages qui restent : au moins un, au plus ceux d'un neuf.
	if kept.has("usure"):
		var item := Inventory.flat(id, kept)
		var most := Inventory.tool_durability(item) if Inventory.is_stone_tool(item) else Inventory.helper_uses(item)
		kept.usure = clampi(kept.usure, 1, most) if most > 0 else maxi(kept.usure, 0)
	if id == Inventory.BAG_ID and raw.has("sac_id"):
		var bag := _bag(str(int(raw.sac_id)) if raw.sac_id is float or raw.sac_id is int else str(raw.sac_id), deep)
		if bag > 0:
			kept.sac_id = bag
	return kept

# Ce qu'un sac posé plein contient ; son nouveau numéro, ou 0 : vide.
func _bag(id: String, deep: int) -> int:
	if _bag_ids.has(id):
		return _bag_ids[id]
	_asked = true
	_bag_ids[id] = 0
	var slots: Variant = _stored.get(id)
	if not slots is Array or deep >= DEEPEST:
		return 0
	var cells: Array = slots.map(func(cell: Variant) -> Variant: return _cell(cell, true, deep + 1))
	_more.append_array(cells.slice(Inventory.BAG_SLOTS).filter(func(cell: Variant) -> bool: return cell != null))
	cells = cells.slice(0, Inventory.BAG_SLOTS)
	if cells.all(func(cell: Variant) -> bool: return cell == null):
		return 0
	_bag_ids[id] = FIRST_BAG + _bags.size()
	_bags[str(_bag_ids[id])] = cells.map(func(cell: Variant) -> Dictionary: return {} if cell == null else cell)
	return _bag_ids[id]

# --- Écrire dans le nouveau monde ---

# Pour world_catalog.gd (carrying) : l'ancien monde relu à cet instant, puis écrit dans le nouveau dossier ; rend "" ou ce qui l'empêche.
static func write(item: Dictionary, from: String, to: String) -> String:
	if _same_place(from, to):
		return GONE % item.get("name", "")
	var carried := read(item, from)
	if carried.has("error"):
		return carried.error
	if carried.bare and not carried.book and not carried.has(GIFT):
		return ""
	var apart: Array = carried.apart
	for only_here: String in ["apart", "bare", "book"]:
		carried.erase(only_here)
	var whole := Store.write_json(to.path_join(CARRIED_FILE), carried, true)
	if whole and not apart.is_empty():
		whole = Store.write_json(to.path_join(APART_FILE), {"format": FORMAT, "vient_de": carried.vient_de, "objets": apart}, true)
	return "" if whole else "L'inventaire n'a pas pu être copié : " + Files.why_not(to)

static func _same_place(from: String, to: String) -> bool:
	return ProjectSettings.globalize_path(from).simplify_path().to_lower() == ProjectSettings.globalize_path(to).simplify_path().to_lower()

# Une création arrêtée net avant monde.json laisse un dossier qui n'a que ces fichiers : ce n'est pas un monde, et l'ancien a toujours tout. Enlevé à la mise à
# jour suivante au même endroit ; au moindre autre fichier ou dossier, rien n'est touché.
static func sweep(home: String) -> void:
	var ours := [CARRIED_FILE, CARRIED_FILE + ".tmp", APART_FILE, APART_FILE + ".tmp"]
	for name in DirAccess.get_directories_at(home) if DirAccess.dir_exists_absolute(home) else PackedStringArray():
		var dir := DirAccess.open(home.path_join(name))
		if dir == null:
			continue
		dir.include_hidden = true
		var files := Array(dir.get_files())
		if files.is_empty() or not dir.get_directories().is_empty() or not files.all(func(file: String) -> bool: return file in ours):
			continue
		if files.all(func(file: String) -> bool: return Time.get_unix_time_from_system() - FileAccess.get_modified_time(home.path_join(name).path_join(file)) > 60.0):
			Store.delete_folder(home.path_join(name))

# --- Ce que la page de création reprend ---

# Tous les réglages de l'ancien monde, sauf ce qui est propre au nouveau ; un réglage ajouté plus tard vient sans y penser.
const NEW_KEYS := ["id", "name", "created", "folder", "seed", "generation", "animals", "mode", "developer_used", "creative_used", FROM]

static func settings(item: Dictionary, folder: String) -> Dictionary:
	var result := {FROM: {"id": item.id, "nom": item.name, "version": WorldMetadata.world_version(WorldMetadata.read_stats(folder)), "date": Time.get_datetime_string_from_system()}}
	for key: String in item:
		if not key in NEW_KEYS:
			result[key] = item[key].duplicate(true) if item[key] is Dictionary or item[key] is Array else item[key]
	# Les deux mentions « déjà utilisé » suivent : l'inventaire en vient.
	if Catalog.creative_used(item):
		result.creative_used = true
	if Store.is_true(item.get("developer_used")):
		result.developer_used = true
	return result

# Un monde personnalisé garde ses choix, là où le même réglage existe encore ; {} : génération standard. Avant la version 6, les réglages d'origine ont trop changé.
static func generation(item: Dictionary) -> Dictionary:
	var old: Dictionary = item.get("generation", {})
	var version := int(old.get("version", 0))
	if version < 6:
		return {}
	var result := Generation.defaults()
	var now := Generation.specs_for(Generation.VERSION)
	for spec: Dictionary in Generation.specs_for(version):
		if spec in now and old.has(spec.key) and int(old[spec.key]) != int(spec.default) and not (spec.get("optional", false) and int(old[spec.key]) == 0):
			result[spec.key] = int(old[spec.key])
	return {} if result == Generation.defaults() else result

# « T5 » → « T5 (nouveau) », puis « T5 (nouveau 2) » ; mis à jour une deuxième fois : jamais « (nouveau) (nouveau) ». names : ceux qui sont pris.
static func free_name(name: String, names: Array) -> String:
	var taken := names.map(func(each: String) -> String: return each.to_lower())
	var base := RegEx.create_from_string(" \\(nouveau( \\d+)?\\)$").sub(name, "")
	var number := 1
	while true:
		var suffix := " (nouveau)" if number == 1 else " (nouveau %d)" % number
		var result := base.left(Catalog.MAX_NAME_LENGTH - suffix.length()).strip_edges() + suffix
		if not result.to_lower() in taken:
			return result
		number += 1
	return ""

# --- Donner l'inventaire, à la première ouverture ---

# Ce qui attend dans ce monde ; {} : rien (ou déjà donné : le fichier resté là s'en va) ; {"held"} : pas lisible maintenant, il viendra à la prochaine ouverture ;
# {"error"} : abîmé, il reste là. saved_player : joueur.json, déjà lu.
static func waiting(folder: String, saved_player: Dictionary) -> Dictionary:
	if folder.is_empty():
		return {}
	var path := folder.path_join(CARRIED_FILE)
	if Files.found(path).is_empty():
		return {}
	if Store.is_true(saved_player.get(GIVEN)):
		done(folder)
		return {}
	var found := _look(path)
	if found.has("held"):
		return found
	var data: Dictionary = found.get("data", {})
	var format: Variant = data.get("format")
	if not (format is float or format is int) or format > FORMAT or not data.get("inventaire") is Dictionary or not data.get("mode") in [Inventory.SURVIVAL, Inventory.CREATIVE]:
		return {"error": "L'inventaire repris ne se lit pas (%s). Ton ancien monde, lui, a toujours tout." % CARRIED_FILE}
	return data

# Donné et enregistré : il n'attend plus. Tenu par un autre programme : GIVEN, dans joueur.json, empêche de le donner deux fois.
static func done(folder: String) -> void:
	for file: String in [CARRIED_FILE, CARRIED_FILE + ".tmp"]:
		if not folder.is_empty() and FileAccess.file_exists(folder.path_join(file)):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(folder.path_join(file)))

# Donne tout à cet inventaire, déjà dans le mode de jeu du monde et avec ses règles. En Créatif : tout, grille comprise. En Survie : les mains, les poches et les
# sacs, jamais la grille du Créatif. Rend ce qui ne tient pas, à poser aux pieds du joueur : [[case, combien sont déjà rangés], …], comme Inventory.carry_to.
static func give(inventory: Inventory, carried: Dictionary) -> Array:
	var mode: String = inventory.mode
	var had := _take_all(inventory)
	var bags := Inventory.valid_stored(carried.get("sacs_contenus"))
	for id: int in bags:
		Inventory.stored_bags[id] = bags[id]
	var saved: Dictionary = carried.inventaire.duplicate(true)
	var more: Array = carried.get("en_plus", []).duplicate(true) if carried.get("en_plus") is Array else []
	if carried.mode == Inventory.SURVIVAL:
		# Lu comme du Créatif, puis rangé par la règle du jeu (carry_to) : ce qui dépasse aujourd'hui des mains ou des poches va ailleurs.
		var store: Dictionary = saved.get("survie", {})
		_pockets_back(store)
		saved = {"creatif": store}
	else:
		if mode == Inventory.SURVIVAL and saved.get("creatif") is Dictionary:
			saved.creatif.erase("grille")
		# Avant la 0.0.9.13, chaque mode avait son inventaire : celui de la Survie, resté derrière, vient aussi.
		if not saved.has("creatif_entree") and saved.get("survie") is Dictionary:
			_pockets_back(saved.survie)
			for name: String in ["sacs", "barre", "sac", "grille"]:
				more.append_array(saved.survie[name] if saved.survie.get(name) is Array else [])
			saved.erase("survie")
	inventory.mode = Inventory.CREATIVE
	Inventory.current_mode = Inventory.CREATIVE
	inventory.from_dict(saved)
	var left := inventory.carry_to(Inventory.SURVIVAL) if mode == Inventory.SURVIVAL else []
	# Une case qui ne sert plus (celles d'un sac qu'on n'a pas) : son objet ailleurs.
	var values := []
	for area: String in ["bar", "sac"]:
		for index in range(inventory.size_of(area)):
			if not inventory.usable(area, index) and not inventory.item(area, index).is_empty():
				values.append(inventory.item(area, index))
				inventory._store()[area][index] = {}
	for value: Dictionary in values + more.map(func(cell: Variant) -> Dictionary: return Inventory._read(cell)) + had:
		if value.is_empty():
			continue
		value = Inventory.real_stack(value)
		if inventory.wear_bag(value) >= 0:
			continue
		var added := inventory.add(value)
		if added < Inventory.count(value):
			left.append([value, added])
	return left

# Le carnet et la fiche des animaux, réunis avec ceux que ce monde a déjà : ses « carnet », « carnet_vu », « carnet_ouvert » et « animaux », comme dans joueur.json. À
# donner en même temps que l'inventaire : la même marque (GIVEN), le même enregistrement.
static func notebook(carried: Dictionary, saved_player: Dictionary) -> Dictionary:
	var book: Dictionary = carried.carnet if carried.get("carnet") is Dictionary else {}
	var ticks: Array = saved_player.carnet.duplicate() if saved_player.get("carnet") is Array else []
	for id: Variant in book.cases if book.get("cases") is Array else []:
		if not id in ticks:
			ticks.append(id)
	var met: Dictionary = saved_player.animaux.duplicate(true) if saved_player.get("animaux") is Dictionary else {}
	var brought: Dictionary = book.animaux if book.get("animaux") is Dictionary else {}
	for species: String in brought:
		if brought[species] is Dictionary:
			met[species] = _both(brought[species], met[species] if met.get(species) is Dictionary else {})
	return {"carnet": ticks, "carnet_vu": Store.is_true(book.get("vu")) or Store.is_true(saved_player.get("carnet_vu")),
		"carnet_ouvert": Store.is_true(book.get("ouvert")) or Store.is_true(saved_player.get("carnet_ouvert", not saved_player.is_empty())), "animaux": met}

# Une espèce rencontrée dans les deux mondes : la première rencontre est celle de l'ancien, le reste s'ajoute.
static func _both(old: Dictionary, new: Dictionary) -> Dictionary:
	var result := old.duplicate(true)
	for key: String in new:
		var value: Variant = new[key]
		var had: Variant = result.get(key)
		if key == "repas":
			result.repas = _both(had if had is Dictionary else {}, value if value is Dictionary else {})
		elif not had is float and not had is int:
			result[key] = value
		elif (value is float or value is int) and not key in ["premier_jour", "premiere_heure"]:
			result[key] = minf(had, value) if key == "confiance_min" else maxf(had, value) if key == "confiance_max" else had + value
	return result

# S + H (le 2e sac dans la barre, à la place des poches) : chacun à sa place, avant de tout ranger.
static func _pockets_back(store: Dictionary) -> void:
	if not Store.is_true(store.get("sac2_barre")) or not store.get("barre") is Array or not store.get("sac") is Array:
		return
	store.erase("sac2_barre")
	store.barre.resize(Inventory.BAR_SIZE)
	store.sac.resize(Inventory.BAG_SLOTS)
	for at in range(Inventory.POCKETS.size()):
		var kept: Variant = store.barre[Inventory.POCKETS[at]]
		store.barre[Inventory.POCKETS[at]] = store.sac[at]
		store.sac[at] = kept

# Ce que le joueur a déjà (monde ouvert une fois sans que le fichier se lise) : tout, sacs portés compris.
static func _take_all(inventory: Inventory) -> Array:
	var values := []
	for which in [1, 0]:
		var worn := inventory.take_off_bag(which)
		if not worn.is_empty():
			values.append(Inventory.single(worn))
	for area: String in ["bar", "sac", "grid"]:
		for index in range(inventory.size_of(area)):
			if not inventory.item(area, index).is_empty():
				values.append(inventory.item(area, index))
	return values

# Ce que le jeu dit une fois l'inventaire donné.
static func told(carried: Dictionary, left: Array) -> String:
	var from: Variant = carried.get(FROM)
	var book: Variant = carried.get("carnet")
	var noted: bool = book is Dictionary and not (book.get("cases", []) is Array and book.get("cases", []).is_empty() and book.get("animaux", {}) is Dictionary and book.get("animaux", {}).is_empty())
	var words := ("Ton inventaire et ton carnet de « %s » sont là." if noted else "Ton inventaire de « %s » est là.") % (str(from.get("nom", "")) if from is Dictionary else "")
	if not left.is_empty():
		words += " Ce qui ne tient pas est à tes pieds."
	return (words + " " + unknown_text(int(carried.get("inconnus", 0)))).strip_edges()

static func unknown_text(count: int) -> String:
	return "" if count <= 0 else ("1 objet inconnu de cette version" if count == 1 else "%d objets inconnus de cette version" % count) + (" est gardé" if count == 1 else " sont gardés") + " de côté."
