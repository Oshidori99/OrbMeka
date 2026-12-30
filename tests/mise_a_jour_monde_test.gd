extends SceneTree
# 0.1.4 (#260) : « Mettre à jour ce monde » : l'inventaire d'un ancien monde dans un nouveau (scripts/world/world_update.gd). La table de conversion, version par version ;
# ce qui dépasse ; ce qui est inconnu, gardé et dit ; le carnet de route et la fiche des animaux ; l'ancien monde identique octet par octet ; une création arrêtée ou refusée ; donner l'inventaire une seule
# fois ; la page. Tout dans un dossier d'essai.
const Essais = preload("res://tools/essais.gd")
const Update = preload("res://scripts/world/world_update.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Shelves = preload("res://scripts/world/world_shelves.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const Store = Catalog.Store
const TREE_FILE := "inventaire-repris.json"
var checks := 0
var failures := 0
var trial := ""
var app: Control

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func write(path: String, data: Variant) -> void:
	if not Essais.dedans(path, trial):
		check(false, "« %s » is in the trial folder" % path)
		return
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(data if data is String else JSON.stringify(data, "\t"))
	file.close()

# {chemin: [empreinte, date]} de tous les fichiers d'un dossier.
func file_prints(folder: String, inside := "", result := {}) -> Dictionary:
	for name in DirAccess.get_files_at(folder.path_join(inside)):
		var path := folder.path_join(inside).path_join(name)
		result[inside.path_join(name)] = [FileAccess.get_md5(path), FileAccess.get_modified_time(path)]
	for name in DirAccess.get_directories_at(folder.path_join(inside)):
		file_prints(folder, inside.path_join(name), result)
	return result

func player_file(inventory: Variant) -> Dictionary:
	return {"format": 1, "position": [1.0, 2.0, 3.0], "regard_horizontal": 0.0, "regard_vertical": 0.0, "inventaire": inventory}

func cells(count: int, values: Dictionary) -> Array:
	var result := []
	result.resize(count)
	for index: int in values:
		result[index] = values[index]
	return result

func old_options(version: int) -> Dictionary:
	var result := {"version": version}
	for spec: Dictionary in Generation.specs_for(version):
		result[spec.key] = spec.default
	return result

# Tout ce qu'un inventaire contient : {objet: nombre}, sacs portés et contenu des sacs enlevés compris.
func totals(inventory: Inventory) -> Dictionary:
	var result := {}
	var note := func(value: Dictionary) -> void:
		if value.is_empty():
			return
		result[value.objet] = result.get(value.objet, 0) + (maxi(Inventory.count(value), 1))
	for area: String in ["bar", "sac", "grid"]:
		for index in range(inventory.size_of(area)):
			note.call(inventory.item(area, index))
	for which in [0, 1]:
		note.call(inventory.bag(which))
	for slots: Array in Inventory.stored_bags.values():
		for value: Dictionary in slots:
			note.call(value)
	return result

func add_left(sums: Dictionary, left: Array) -> Dictionary:
	for each: Array in left:
		sums[each[0].objet] = sums.get(each[0].objet, 0) + Inventory.count(each[0]) - int(each[1])
	return sums

func fresh(mode: String) -> Inventory:
	Inventory.stored_bags = {}
	Inventory.next_bag_id = 1
	var inventory := Inventory.new()
	inventory.set_mode(mode)
	return inventory

func carried(saved: Dictionary, mode: String, stored: Variant = null, version := "") -> Dictionary:
	var made := Update.convert_items(saved, stored, mode, version)
	# Comme relu du disque.
	return JSON.parse_string(JSON.stringify({"format": 1, "mode": mode, "inventaire": made.inventaire, "sacs_contenus": made.sacs_contenus, "en_plus": made.en_plus, "inconnus": made.apart.size(), "vient_de": {"nom": "Vieux"}}))

func _run() -> void:
	root.size = Vector2i(1280, 720)
	trial = ProjectSettings.globalize_path(Essais.du_test("mise_a_jour_monde"))
	_check_conversions()
	_check_limits()
	_check_bags()
	_check_give()
	_check_book()
	_check_small()
	_check_catalog(false)
	_check_catalog(true)
	_check_waiting()
	await _check_menu(true)
	await _check_menu(false)
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "verification never captures pointer")
	print("RESULT: %d world update checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# --- La table, version par version ---

func _check_conversions() -> void:
	# 0.0.7.2 à 0.0.7.4 (formats 1 et 2) : un caillou avec « nombre », sans poids ni taille.
	var made := Update.convert_items({"format": 1, "survie": {"barre": cells(10, {0: {"objet": "caillou", "nombre": 3.0}, 2: {"objet": "terre", "nombre": 7.0}}), "main": 0}}, null, "survival", "0.0.7.4")
	check(made.inventaire.survie.barre[0] == {"objet": "caillou", "pile": [{}, {}, {}]} and made.inventaire.survie.barre[2] == {"objet": "terre", "nombre": 7} and made.apart.is_empty(), "0.0.7.4: pebbles kept as a number become a stack")
	# Avant la 0.0.8.30 : le rameau, selon son épaisseur.
	var twigs := {"format": 3, "survie": {"barre": cells(10, {0: {"objet": "rameau", "pile": [{"epaisseur": 2.0, "longueur": 1.0, "poids": 300.0}]}, 1: {"objet": "rameau", "pile": [{"epaisseur": 6.0, "poids": 900.0}]}})}}
	for version: String in ["0.0.7.12", "0.0.8.20", ""]:
		made = Update.convert_items(twigs, null, "survival", version)
		check(made.inventaire.survie.barre[0].objet == "branche" and made.inventaire.survie.barre[1].objet == "tronc" and made.inventaire.survie.barre[0].pile[0].longueur == 1.0 and made.apart.is_empty(), "world of « %s »: a leafy twig becomes a branch or a log, with what it was" % version)
	# Une table d'essai : un objet renommé dans une version, et seulement pour les mondes d'avant ; un nom repris depuis par autre chose ne change pas.
	var table := [{"avant": "0.1.2", "objet": "galet", "devient": "caillou"}, {"avant": "0.1.3", "objet": "pomme", "devient": "noisette"}]
	var saved := {"survie": {"barre": cells(10, {0: {"objet": "galet", "pile": [{"taille": 5}]}, 1: {"objet": "pomme", "pile": [{}]}})}}
	made = Update.convert_items(saved, null, "survival", "0.1.1.4", table)
	check(made.inventaire.survie.barre[0] == {"objet": "caillou", "pile": [{"taille": 5}]} and made.inventaire.survie.barre[1].objet == "noisette", "an older world: both renamed")
	made = Update.convert_items(saved, null, "survival", "0.1.2.6", table)
	check(made.inventaire.survie.barre[1].objet == "noisette" and made.apart.size() == 1 and made.apart[0].objet == "galet", "a world saved after the first change: only the second applies")
	made = Update.convert_items(saved, null, "survival", "0.1.3.11", table)
	check(made.inventaire.survie.barre[1].objet == "pomme", "a newer world: the name means what it means today")
	# Chaque ligne de la vraie table mène à un objet d'aujourd'hui.
	check(Update.CHANGES.all(func(change: Dictionary) -> bool: return Inventory.ITEMS.has(change.devient) and Inventory.ITEMS.has(change.get("epais", change.devient)) and Catalog.WorldMetadata.Launcher.valid_version(change.avant)), "every line of the table leads to an item of today")
	# Chaque objet et chaque caractéristique d'aujourd'hui passent sans rien perdre.
	var lost := []
	for id: String in Inventory.ITEMS:
		var whole := Inventory.catalog_item(id)
		var kept: Variant = Update.convert_items({"creatif": {"grille": [Inventory._saved(whole)]}}, null, "creative").inventaire.creatif.grille[0]
		if kept == null or (id != "rameau" and not Store.same_json(kept, Inventory._saved(whole))):
			lost.append(id)
	check(lost.is_empty(), "every item of today goes through unchanged %s" % [lost])
	check(Update.LIMITS.keys().all(func(field: String) -> bool: return Inventory.INSTANCE_FIELDS.has(field)), "limits only for real features")

# --- Ce qui dépasse, ce qui est inconnu ---

func _check_limits() -> void:
	var bar := cells(12, {
		0: {"objet": "hache_pierre", "pile": [{"pierre": 1, "taille": 9, "lien": 1, "tours": 8, "usure": 99999, "poids": 700.0}]},
		1: {"objet": "navette", "pile": [{"usure": -4, "poids": 60.0}]},
		2: {"objet": "terre", "nombre": 1e30},
		3: {"objet": "pomme", "pile": [{"taille": 7, "couleur": 12, "inconnue": 3.0}, {"taille": "grande"}, 5]},
		4: {"objet": "objet_du_futur", "pile": [{"eclat": 3}]},
		5: {"objet": "terre", "nombre": 0},
		6: "du texte",
		7: {"objet": "caillou", "pile": [{"poids": -3.0, "allume": true}]},
		8: {"objet": "caillou", "nombre": 1e12},
		11: {"objet": "liane", "pile": [{}]}})
	var made := Update.convert_items({"survie": {"barre": bar}}, null, "survival")
	var kept: Array = made.inventaire.survie.barre
	var axe: Dictionary = kept[0].pile[0]
	check(axe.taille == 7 and axe.usure == Inventory.tool_durability(Inventory.flat("hache_pierre", axe)), "wear above a new tool's: a new tool")
	check(kept[1].pile[0].usure == 1, "wear below zero: one use left, the tool stays")
	check(kept[2].nombre == Update.MOST_MATTER, "an absurd quantity stops at the edge")
	check(kept[3].pile == [{"taille": 3, "couleur": 4}, {}, {}], "a wrong feature goes, never the item (%s)" % [kept[3].pile])
	check(kept[4] == null and kept[6] == null and made.apart.size() == 2 and made.apart[0].objet == "objet_du_futur" and made.apart[0].pile[0].eclat == 3, "an unknown item is kept aside, as it was")
	check(kept[5] == null, "nothing in a stack of zero")
	check(kept[7].pile[0].poids > 0.0 and kept[7].pile[0].allume == 1, "a weight is above zero, yes or no is a number")
	check(kept[8].pile.size() == Update.MOST_OBJECTS, "a huge stack of single items does not fill the memory")
	check(kept.size() == 10 and made.en_plus.size() == 1 and made.en_plus[0].objet == "liane", "a slot too many: its item still comes")
	check(kept.all(func(cell: Variant) -> bool: return cell == null or Inventory.valid_item(cell)), "the game reads everything that is left")
	check(Update.unknown_text(0).is_empty() and Update.unknown_text(1).contains("1 objet inconnu") and Update.unknown_text(3).contains("3 objets inconnus"), "and it is told")

# --- Les sacs ---

func _check_bags() -> void:
	var stored := {"4": [{"objet": "caillou", "pile": [{"taille": 5, "poids": 1750.0}]}, {}, {"objet": "bidule"}, {"objet": "rameau", "pile": [{"epaisseur": 1.0, "poids": 90.0}]}], "9": [{"objet": "pomme", "pile": [{}]}, {}, {}, {}]}
	var saved := {"survie": {"barre": cells(10, {0: {"objet": "sac_filet", "pile": [{"lien": 1, "rangees": 10, "poids": 90.0, "sac_id": 4.0}]}, 1: {"objet": "sac_filet", "pile": [{"lien": 1, "rangees": 10, "poids": 90.0, "sac_id": 7.0}]}}),
		"sacs": [{"objet": "sac_filet", "lien": 0.0, "rangees": 8.0, "bretelle": 0.0, "poids": 90.0, "solidite": 55.5}, null], "sac": cells(4, {})}}
	var made := Update.convert_items(saved, stored, "survival", "0.0.8.24")
	var id: int = made.inventaire.survie.barre[0].pile[0].sac_id
	check(id >= Update.FIRST_BAG and made.sacs_contenus.keys() == [str(id)] and made.sacs_contenus[str(id)][0].pile[0].taille == 5 and made.sacs_contenus[str(id)][3].objet == "branche", "a full bag taken off comes with what it holds, converted too")
	check(made.apart.size() == 1 and made.apart[0].objet == "bidule", "an unknown item in a bag: aside, and told")
	check(not made.inventaire.survie.barre[1].pile[0].has("sac_id"), "an empty bag keeps no number that another could take")
	check(made.inventaire.survie.sacs[0].solidite == 55.5 and made.inventaire.survie.sacs[0].rangees == 8 and made.bags_asked, "a worn bag stays worn, with its wear")
	# Un sac dans lui-même (fichier abîmé) : ça finit.
	made = Update.convert_items({"survie": {"barre": [{"objet": "sac_filet", "pile": [{"sac_id": 1}]}]}}, {"1": [{"objet": "sac_filet", "pile": [{"sac_id": 1}]}]}, "survival")
	check(made.sacs_contenus.size() == 1, "a bag inside itself: no endless loop")

# --- Donner l'inventaire ---

const AXE := {"objet": "hache_pierre", "pile": [{"pierre": 1, "taille": 5, "essence": 1, "age": 3, "souplesse": 3, "epaisseur": 3.5, "longueur": 0.6, "lien": 1, "tours": 8, "poids": 700.0, "usure": 41}]}
const BAG := {"objet": "sac_filet", "lien": 1, "rangees": 10, "bretelle": 0, "poids": 90.0, "solidite": 61.0}

func _check_give() -> void:
	var survival := {"format": 4, "survie": {"grille": cells(50, {}), "barre": cells(10, {0: AXE, 2: {"objet": "noisette", "pile": [{}, {}, {}]}, 1: {"objet": "terre", "nombre": 2}, 6: {"objet": "caillou", "pile": [{"taille": 4, "poids": 1000.0}]}}),
		"main": 2, "sacs": [BAG, null], "sac": cells(4, {})}, "creatif": {"grille": cells(50, {0: {"objet": "silex"}}), "barre": cells(10, {}), "main": 0}}
	# Survie → Survie : chaque chose à sa place, avec son usure.
	var inventory := fresh("survival")
	var before := Inventory.current_mode
	var left := Update.give(inventory, carried(survival, "survival"))
	check(left.is_empty() and inventory.mode == "survival" and Inventory.current_mode == before, "Survival to Survival: everything fits, the mode does not change")
	check(inventory.item("bar", 0).pile[0].usure == 41 and Inventory.count(inventory.item("bar", 2)) == 3 and inventory.item("bar", 6).objet == "caillou" and inventory.item("bar", 1).get("nombre") == 2 and inventory.selected() == 2 and inventory.bag(0).solidite == 61.0, "each thing where it was, with its wear")
	check(not totals(inventory).has("silex"), "what Creative kept on its side was not the player's")
	# Survie → Créatif : tout aussi.
	inventory = fresh("creative")
	left = Update.give(inventory, carried(survival, "survival"))
	check(left.is_empty() and inventory.mode == "creative" and totals(inventory) == {"hache_pierre": 1, "noisette": 3, "caillou": 1, "terre": 2, "sac_filet": 1}, "Survival to Creative: everything too (%s)" % totals(inventory))
	# Créatif → Créatif : la grille vient ; vers la Survie : non.
	var creative := {"format": 4, "creatif": {"grille": cells(50, {0: {"objet": "silex"}, 30: {"objet": "liane", "pile": [{}, {}]}}), "barre": cells(10, {1: {"objet": "terre", "nombre": 4}}), "main": 1, "sacs": [BAG, null]}, "survie": {"grille": cells(50, {}), "barre": cells(10, {}), "main": 0}}
	inventory = fresh("creative")
	left = Update.give(inventory, carried(creative, "creative"))
	check(left.is_empty() and inventory.item("grid", 30).pile.size() == 2 and inventory.item("grid", 0).objet == "silex" and inventory.item("bar", 1).nombre == 4 and inventory.bag_worn(0), "Creative to Creative: the 50 slots come")
	inventory = fresh("survival")
	left = Update.give(inventory, carried(creative, "creative"))
	check(left.is_empty() and totals(inventory) == {"terre": 4, "sac_filet": 1} and inventory.mode == "survival", "Creative to Survival: hands, pockets and bags only (%s)" % totals(inventory))
	# Trop pour les mains d'aujourd'hui : rendu, jamais perdu.
	var heavy := {"survie": {"barre": cells(10, {0: {"objet": "pierre", "nombre": 30}, 1: {"objet": "caillou", "pile": [{"taille": 6, "poids": 2750.0}, {"taille": 6, "poids": 2750.0}]}, 7: {"objet": "liane", "pile": [{}]}})}}
	inventory = fresh("survival")
	left = Update.give(inventory, carried(heavy, "survival"))
	check(not left.is_empty() and add_left(totals(inventory), left) == {"pierre": 30, "caillou": 2, "liane": 1}, "too heavy, or in a slot that is gone: at the player's feet, nothing lost (%s)" % [left])
	check(range(Inventory.BAR_SIZE).all(func(index: int) -> bool: return inventory.usable("bar", index) or inventory.item("bar", index).is_empty()), "nothing hidden in a slot that does not show")
	# S + H : le 2e sac dans la barre.
	var swapped := {"survie": {"barre": cells(10, {2: {"objet": "caillou", "pile": [{"taille": 5, "poids": 1750.0}]}}), "sac": cells(4, {0: {"objet": "noisette", "pile": [{}]}}), "sacs": [BAG, BAG], "sac2_barre": true}}
	inventory = fresh("survival")
	left = Update.give(inventory, carried(swapped, "survival"))
	check(left.is_empty() and inventory.item("sac", 0).get("objet") == "caillou" and inventory.item("bar", 2).get("objet") == "noisette", "the second bag shown in the bar: each item back in its own place")
	# 0.0.8.61 à 0.0.9.12, enregistré en Créatif : la Survie gardée à part revient une seule fois.
	var trip := {"format": 4, "survie": {"grille": cells(50, {}), "barre": cells(10, {0: AXE}), "main": 0}, "creatif": {"grille": cells(50, {3: {"objet": "silex"}}), "barre": cells(10, {0: AXE, 2: {"objet": "terre", "nombre": 1}}), "main": 0}, "creatif_entree": {"grille": cells(50, {}), "barre": cells(10, {0: AXE})}}
	inventory = fresh("survival")
	left = Update.give(inventory, carried(trip, "creative", null, "0.0.9.5"))
	check(add_left(totals(inventory), left) == {"hache_pierre": 1, "terre": 1}, "saved in Creative in the middle of a trip: the axe once, not twice (%s)" % totals(inventory))
	# Avant la 0.0.8.25 : un inventaire par mode, celui de la Survie resté derrière.
	var apart := {"format": 3, "survie": {"barre": cells(10, {0: AXE})}, "creatif": {"grille": cells(50, {}), "barre": cells(10, {0: {"objet": "terre", "nombre": 5}})}}
	inventory = fresh("creative")
	left = Update.give(inventory, carried(apart, "creative", null, "0.0.7.20"))
	check(left.is_empty() and totals(inventory) == {"hache_pierre": 1, "terre": 5}, "an inventory per mode: the Survival one is not lost")
	# Un sac enlevé plein.
	var bag := {"survie": {"barre": cells(10, {0: {"objet": "sac_filet", "pile": [{"lien": 1, "rangees": 10, "bretelle": 0, "poids": 90.0, "sac_id": 2}]}})}}
	inventory = fresh("survival")
	left = Update.give(inventory, carried(bag, "survival", {"2": [{"objet": "liane", "pile": [{}]}, {}, {}, {}]}))
	check(add_left(totals(inventory), left) == {"sac_filet": 1, "liane": 1}, "a full bag in hand still holds its things")
	# Un monde déjà commencé sans que le fichier ait pu se lire : ce qu'on y a reste aussi.
	inventory = fresh("survival")
	inventory.add({"objet": "pomme", "pile": [{"taille": 2}]})
	inventory.wear_bag({"objet": "sac_filet", "pile": [{"lien": 0, "rangees": 9, "bretelle": 0, "poids": 90.0}]})
	inventory.put("bar", 6, {"objet": "liane", "pile": [{}]})
	left = Update.give(inventory, carried(survival, "survival"))
	check(add_left(totals(inventory), left) == {"hache_pierre": 1, "noisette": 3, "caillou": 1, "terre": 2, "sac_filet": 2, "pomme": 1, "liane": 1}, "given to a world already begun: both inventories (%s)" % add_left(totals(inventory), left))
	check(Update.told({"vient_de": {"nom": "T5"}, "inconnus": 2.0}, [[AXE, 0]]) == "Ton inventaire de « T5 » est là. Ce qui ne tient pas est à tes pieds. 2 objets inconnus de cette version sont gardés de côté.", "and the game says it")
	fresh("creative")

# --- Le carnet et la fiche des animaux ---

# Rencontré au jour 37 (36 pour le fichier).
const FOX := {"premier_jour": 36, "premiere_heure": 492, "vus": 4, "approches": 2, "nourris": 3, "touches": 0, "caresses": 0, "combattus": 1, "battus": 0, "jeux": 0, "balles": 2, "pelote": 0, "confiance_min": 0.1, "confiance_max": 0.8, "repas": {"noisette": 2, "pomme": 1}}

func _check_book() -> void:
	var folder := trial.path_join("carnet")
	var item := {"id": "7", "name": "Ma cabane", "game_mode": "survival"}
	var bare := {"format": 1, "position": [0, 0, 0], "inventaire": {}}
	write(folder.path_join("joueur.json"), bare.merged({"carnet": ["hache", "case_du_futur", 5], "carnet_vu": true, "carnet_ouvert": true, "animaux": {"renard": FOX, "animal_du_futur": {"vus": 1}, "pic": {"premier_jour": 2, "vus": 1, "monde": "Tout premier"}, "ecureuil": "?"}}))
	var made := Update.read(item, folder)
	check(made.bare and made.book and made.carnet.cases == ["hache", "case_du_futur"] and made.carnet.vu and made.carnet.ouvert and made.carnet.animaux.renard.repas.noisette == 2 and made.carnet.animaux.renard.monde == "Ma cabane", "no item, but its notebook and what was noted about animals")
	check(made.carnet.animaux.pic.monde == "Tout premier" and not made.carnet.animaux.has("ecureuil"), "met even before, in the world it comes from: that name stays; damaged: left")
	check(Update.write(item, folder, folder + "-neuf").is_empty() and not FileAccess.get_file_as_string((folder + "-neuf").path_join(TREE_FILE)).contains("\"book\""), "an empty inventory with a notebook: written all the same")
	for wrong: Dictionary in [{"carnet": "x", "animaux": 3, "carnet_vu": [], "carnet_ouvert": "oui"}, {"carnet": {}, "animaux": ["renard"]}, {}]:
		write(folder.path_join("joueur.json"), bare.merged(wrong))
		made = Update.read(item, folder)
		check(not made.has("error") and not made.book and made.bare, "damaged or missing notebook: no error, never a refusal %s" % [wrong])
	# Donné : réuni avec ce que le nouveau monde a déjà noté.
	var brought := {"carnet": {"cases": ["hache", "feu"], "vu": false, "ouvert": true, "animaux": {"renard": FOX.merged({"monde": "Ma cabane"}), "pic": {"vus": 1}}}}
	var alone := Update.notebook(brought, {})
	check(alone.carnet == ["hache", "feu"] and not alone.carnet_vu and alone.carnet_ouvert and alone.animaux == brought.carnet.animaux, "into a fresh world: as it was")
	var both := Update.notebook(brought, {"carnet": ["torche", "hache"], "carnet_vu": true, "carnet_ouvert": false, "animaux": {"renard": {"premier_jour": 0, "premiere_heure": 400, "vus": 1, "nourris": 1, "confiance_min": 0.05, "confiance_max": 0.4, "repas": {"noisette": 1, "liane": 1}}, "ecureuil": {"vus": 2}}})
	check(both.carnet == ["torche", "hache", "feu"] and both.carnet_vu and both.carnet_ouvert and both.animaux.ecureuil == {"vus": 2} and both.animaux.pic == {"vus": 1}, "into a world already begun: nothing it noted goes")
	var fox: Dictionary = both.animaux.renard
	check(fox.premier_jour == 36 and fox.premiere_heure == 492 and fox.monde == "Ma cabane" and fox.vus == 5 and fox.nourris == 4 and is_equal_approx(fox.confiance_min, 0.05) and is_equal_approx(fox.confiance_max, 0.8) and fox.repas == {"noisette": 3, "pomme": 1, "liane": 1}, "met in both: the first meeting is the old one, the rest adds up (%s)" % fox)
	for wrong: Variant in [null, 4, {"cases": 3, "animaux": "x"}, {"cases": [1, {}], "animaux": {"renard": 5}}]:
		check(Update.notebook({"carnet": wrong}, {}).animaux.is_empty(), "a damaged notebook in the waiting file: no error")
	# La page Animaux dit où.
	var page: HBoxContainer = load("res://scripts/items/carnet_animaux.gd").new()
	root.add_child(page)
	page.setup(1.0)
	page.refresh({"renard": FOX.merged({"monde": "Ma cabane"})}, false)
	check(page.details.get_node("Premiere").text == "Première rencontre : jour 37, 08h12, dans « Ma cabane »", "the page says in which world that day was")
	page.refresh({"renard": FOX}, false)
	check(page.details.get_node("Premiere").text == "Première rencontre : jour 37, 08h12", "an animal of this world: as before")
	page.free()

# --- Le nom, la génération, les réglages ---

func _check_small() -> void:
	check(Update.free_name("T5", ["T5"]) == "T5 (nouveau)" and Update.free_name("T5", ["T5", "t5 (NOUVEAU)"]) == "T5 (nouveau 2)" and Update.free_name("T5 (nouveau)", ["T5 (nouveau)"]) == "T5 (nouveau 2)", "a free name, never « (nouveau) (nouveau) »")
	var long := "a".repeat(48)
	check(Update.free_name(long, [long]).length() == 48 and Update.free_name(long, [long, Update.free_name(long, [])]).length() <= 48, "never too long")
	check(Update.generation({"generation": old_options(20)}).is_empty() and Update.generation({}).is_empty() and Update.generation({"generation": old_options(34)}).is_empty(), "a standard world stays standard")
	var custom := old_options(20)
	custom.mud_regions = 5
	custom.mountains = 9
	var made := Update.generation({"generation": custom})
	check(made.mud_regions == 5 and made.mountains == Generation.defaults().mountains and made.version == Generation.VERSION and Generation.valid(made), "a custom world keeps its choices, where they still mean the same")
	var kept := Update.settings({"id": "1", "name": "A", "seed": 3, "game_mode": "creative", "day_cycle": "day", "rules": {"poids": 2.0}, "attributes": {"break_reach": 12.0}, "animals": {"pic": 1}, "nouveaute": "oui", "vient_de": {"id": "0"}}, trial)
	var from: Dictionary = kept[Update.FROM]
	kept.erase(Update.FROM)
	check(from.id == "1" and from.nom == "A" and from.version == "" and from.date.begins_with("20"), "it says which world it comes from, not the one before")
	check(kept == {"game_mode": "creative", "day_cycle": "day", "rules": {"poids": 2.0}, "attributes": {"break_reach": 12.0}, "nouveaute": "oui", "creative_used": true}, "every setting comes, even one added later; not what belongs to the new world")

# --- Créer ---

func _new_catalog(folders: bool, name: String) -> RefCounted:
	var data := trial.path_join(name)
	if folders:
		write(data.path_join("instance.json"), {"version": Catalog.WorldMetadata.game_version(), "rangement": 1})
	else:
		DirAccess.make_dir_recursive_absolute(data)
	return Shelves.open(data.path_join("worlds.json"))

# Un ancien monde, comme sa version l'a laissé.
func _old_world(catalog: RefCounted, name: String, version := "0.0.8.50", generation := 34) -> Dictionary:
	var item: Dictionary = catalog.create_world(name, "777", "default", false, old_options(generation))
	catalog.set_game_mode(item.id, "survival")
	catalog.set_difficulty(item.id) if catalog.has_method("set_difficulty") else catalog.set_time_option(item.id, "difficulty", "facile")
	catalog.set_time_option(item.id, "day_length", "48")
	catalog.set_death_items(item.id, "keep")
	catalog.set_rules(item.id, {"poids": 3.0})
	catalog.set_attributes(item.id, {"walk_forward": 5.8, "break_reach": 12.0})
	var folder: String = catalog.world_folder(item.id)
	Catalog.WorldMetadata.write_stats(folder, {"version_creation": version, "version_monde": version, "ouvertures": 3})
	write(folder.path_join("joueur.json"), player_file({"format": 4, "survie": {"grille": cells(50, {}), "barre": cells(10, {0: AXE, 2: {"objet": "pierre", "nombre": 30}, 3: {"objet": "objet_du_futur", "nombre": 2}, 4: {"objet": "sac_filet", "pile": [{"sac_id": 1, "poids": 90.0, "rangees": 8, "lien": 0, "bretelle": 0}]}}), "main": 0}}).merged(
		{"carnet": ["hache", "cuire", "case_du_futur"], "carnet_vu": true, "carnet_ouvert": true, "carte": [[1, 2]], "reperes": [{"nom": "Grotte"}], "animaux": {"renard": FOX, "animal_du_futur": {"vus": 1}}}))
	write(folder.path_join("objets.json"), {"format": 1, "sacs_contenus": {"1": [{"objet": "liane", "pile": [{}]}, {}, {}, {}]}})
	write(folder.path_join("zones/zone_1_2_3.bin"), "terrain")
	return catalog.find_world(item.id)

func _prepare(catalog: RefCounted, item: Dictionary) -> void:
	var from: String = catalog.world_folder(item.id)
	catalog.carrying = {"settings": Update.settings(item, from), "write": func(to: String) -> String: return Update.write(item, from, to)}

func _line(catalog: RefCounted, id: String) -> Variant:
	for line: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(catalog.storage_path)).worlds:
		if line.id == id:
			return line
	return null

func _check_catalog(folders: bool) -> void:
	var kind := "real folders" if folders else "three lists"
	var catalog := _new_catalog(folders, "catalogue-" + str(folders))
	var old := _old_world(catalog, "Vieux")
	var from: String = catalog.world_folder(old.id)
	var before := file_prints(from)
	var line: Variant = _line(catalog, old.id)
	_prepare(catalog, old)
	var made: Dictionary = catalog.create_world("Vieux (nouveau)", "777")
	var to: String = catalog.world_folder(made.get("id", ""))
	check(not made.is_empty() and catalog.carrying.is_empty() and made.generation == Generation.defaults() and made.animals == Catalog.AnimalSpecies.current_versions() and made.seed == 777, "%s: a new world, with today's generation and animals" % kind)
	check(made.game_mode == "survival" and made.difficulty == "facile" and made.day_length == "48" and made.death_items == "keep" and made.rules == {"poids": 3.0} and made.attributes == {"walk_forward": 5.8, "break_reach": 12.0} and not made.has("creative_used"), "%s: every setting of the old one, already in the list" % kind)
	var file: Variant = JSON.parse_string(FileAccess.get_file_as_string(to.path_join(TREE_FILE)))
	check(file is Dictionary and int(file.format) == 1 and file.mode == "survival" and file.vient_de == {"id": old.id, "nom": "Vieux", "version": "0.0.8.50"} and file.inventaire.survie.barre[0].pile[0].usure == 41 and int(file.inconnus) == 1 and not file.has("apart") and file.sacs_contenus.size() == 1, "%s: its inventory waits in the new folder" % kind)
	check(file.carnet.cases == ["hache", "cuire", "case_du_futur"] and int(file.carnet.animaux.renard.vus) == 4 and not file.has("carte") and not file.has("reperes") and not file.has("bare") and not file.has("book"), "%s: with its notebook, without its map" % kind)
	var trace: Dictionary = made[Update.FROM]
	check(trace.id == old.id and trace.nom == "Vieux" and trace.version == "0.0.8.50" and Store.same_json(_line(catalog, made.id)[Update.FROM], trace) and Store.same_json(Shelves.open(catalog.storage_path).find_world(made.id)[Update.FROM], trace), "%s: which world it comes from is kept, read again too" % kind)
	var twin: Dictionary = catalog.duplicate_world(made.id)
	check(twin.get(Update.FROM) == trace and FileAccess.file_exists(catalog.world_folder(twin.get("id", "")).path_join(TREE_FILE)), "%s: a duplicate keeps it, and the waiting inventory" % kind)
	if folders:
		check(Store.same_json(JSON.parse_string(FileAccess.get_file_as_string(to.path_join("monde.json"))).get(Store.OTHERS, {}).get(Update.FROM), trace), "%s: in its monde.json" % kind)
	var aside: Variant = JSON.parse_string(FileAccess.get_file_as_string(to.path_join(Update.APART_FILE)))
	check(aside is Dictionary and aside.objets.size() == 1 and aside.objets[0].objet == "objet_du_futur", "%s: the unknown item is kept beside" % kind)
	check(not FileAccess.file_exists(to.path_join("joueur.json")) and not FileAccess.file_exists(to.path_join("objets.json")) and not DirAccess.dir_exists_absolute(to.path_join("zones")), "%s: neither the ground nor the rest came" % kind)
	check(file_prints(from) == before and Store.same_json(_line(catalog, old.id), line), "%s: the old world is the same, byte for byte, and its line too" % kind)
	check(Shelves.is_old(old) and not Shelves.is_old(made), "%s: the new one is not old" % kind)
	var ordinary: Dictionary = catalog.create_world("Ordinaire", "1")
	check(not FileAccess.file_exists(catalog.world_folder(ordinary.id).path_join(TREE_FILE)) and not ordinary.has("rules"), "%s: the next world is ordinary" % kind)
	# Un nom déjà pris, une graine refusée : rien de créé, et on peut recommencer.
	_prepare(catalog, old)
	var count: int = catalog.worlds.size()
	check(catalog.create_world("vieux", "777").is_empty() and catalog.create_world("Autre", "abc").is_empty() and catalog.worlds.size() == count and not catalog.carrying.is_empty(), "%s: a refused name or seed creates nothing, and it can be corrected" % kind)
	# joueur.json abîmé, absent, tenu ; objets.json abîmé alors qu'un sac en a besoin.
	var homes := DirAccess.get_directories_at(from.get_base_dir())
	var whole := FileAccess.get_file_as_string(from.path_join("joueur.json"))
	write(from.path_join("joueur.json"), whole.left(200))
	var damaged := file_prints(from)
	check(catalog.create_world("Abîmé", "777").is_empty() and catalog.last_error.contains("ne se lit pas") and catalog.last_error.contains("Vieux"), "%s: a damaged joueur.json is told (%s)" % [kind, catalog.last_error])
	check(file_prints(from) == damaged and DirAccess.get_directories_at(from.get_base_dir()) == homes and catalog.worlds.size() == count, "%s: nothing half made, and the damaged file is not even renamed" % kind)
	write(from.path_join("joueur.json"), whole)
	var objects := FileAccess.get_file_as_string(from.path_join("objets.json"))
	write(from.path_join("objets.json"), "{")
	check(catalog.create_world("Sac", "777").is_empty() and catalog.last_error.contains("objets.json"), "%s: what a full bag holds cannot be read: told, not lost in silence" % kind)
	write(from.path_join("objets.json"), objects)
	if OS.get_name() == "Windows":
		var at_rest := file_prints(from)
		for busy: String in ["joueur.json", "objets.json"]:
			var holder := _hold(from.path_join(busy))
			var refused: bool = catalog.create_world("Tenu", "777").is_empty()
			var still: bool = DirAccess.get_directories_at(from.get_base_dir()) == homes and catalog.worlds.size() == count
			_release(holder, from.path_join(busy))
			check(refused and still and catalog.last_error.contains("autre programme"), "%s: %s held by another program: told, nothing made (%s)" % [kind, busy, catalog.last_error])
		check(file_prints(from) == at_rest, "%s: and it is still the same" % kind)
	# Jamais joué : un nouveau monde, sans fichier.
	DirAccess.rename_absolute(from.path_join("joueur.json"), from.path_join("joueur.json.mis-de-cote"))
	_prepare(catalog, old)
	made = catalog.create_world("Jamais joué", "777")
	check(not made.is_empty() and Update.read(old, from).bare and not Update.read(old, from).book and not FileAccess.file_exists(catalog.world_folder(made.id).path_join(TREE_FILE)), "%s: never played: nothing to carry, and nothing waits" % kind)
	DirAccess.rename_absolute(from.path_join("joueur.json.mis-de-cote"), from.path_join("joueur.json"))
	# Son inventaire repris attend encore : l'ouvrir d'abord.
	check(Update.read({"id": "5", "name": "Attend"}, to).get("error", "").contains("Ouvre d'abord"), "%s: a world never opened since its own update: told" % kind)
	# Le disque refuse le fichier : rien ne reste.
	count = catalog.worlds.size()
	homes = DirAccess.get_directories_at(from.get_base_dir())
	catalog.carrying = {"settings": {}, "write": func(folder: String) -> String:
		write(folder.path_join(TREE_FILE), "{")
		return "raté"}
	check(catalog.create_world("Raté", "777").is_empty() and catalog.last_error == "raté" and catalog.worlds.size() == count and DirAccess.get_directories_at(from.get_base_dir()) == homes, "%s: a failed copy leaves nothing behind" % kind)
	catalog.carrying = {}
	# Arrêt net avant monde.json : un dossier avec ce seul fichier. Pas un monde, et enlevé plus tard ; jamais un dossier qui a autre chose.
	var home := from.get_base_dir()
	write(home.path_join("Coupé").path_join(TREE_FILE), "{}")
	write(home.path_join("Mélangé").path_join(TREE_FILE), "{}")
	write(home.path_join("Mélangé/joueur.json"), "{}")
	check(not Folders.is_world(home.path_join("Coupé")), "%s: cut before monde.json: not a world" % kind)
	Update.sweep(home)
	check(DirAccess.dir_exists_absolute(home.path_join("Coupé")), "%s: too fresh, perhaps another window's: left alone" % kind)
	if OS.get_name() == "Windows":
		OS.execute("powershell", ["-NoProfile", "-Command", "Get-ChildItem -LiteralPath '%s','%s' -File | ForEach-Object { $_.LastWriteTime = (Get-Date).AddHours(-1) }" % [home.path_join("Coupé"), home.path_join("Mélangé")]])
		var others := file_prints(home)
		Update.sweep(home)
		for name: String in others.keys():
			if name.begins_with("Coupé"):
				others.erase(name)
		check(not DirAccess.dir_exists_absolute(home.path_join("Coupé")) and file_prints(home) == others, "%s: later, only that one goes" % kind)

# --- La première ouverture ---

func _check_waiting() -> void:
	var folder := trial.path_join("attente")
	check(Update.waiting("", {}).is_empty() and Update.waiting(folder, {}).is_empty(), "an ordinary world: nothing waits")
	var data := carried({"survie": {"barre": cells(10, {0: AXE})}}, "survival")
	write(folder.path_join(TREE_FILE), data)
	check(Update.waiting(folder, {}).get("mode") == "survival" and Update.waiting(folder, {"position": [0, 0, 0]}).get("mode") == "survival", "waits until it is given")
	check(Update.waiting(folder, {"inventaire_repris": true}).is_empty() and not FileAccess.file_exists(folder.path_join(TREE_FILE)), "already given, the game stopped before removing it: never twice")
	write(folder.path_join(TREE_FILE), "{\"format\": 1, \"inv")
	check(Update.waiting(folder, {}).has("error") and FileAccess.file_exists(folder.path_join(TREE_FILE)), "damaged: told, and left there")
	Update.done(folder)
	write(folder.path_join(TREE_FILE + ".tmp"), data)
	check(Update.waiting(folder, {}).get("mode") == "survival", "only its .tmp left: it counts")
	Update.done(folder)
	check(DirAccess.get_files_at(folder).is_empty(), "done: nothing left")

# --- La page ---

func _start(catalog: RefCounted, name: String) -> void:
	app = load("res://scenes/main.tscn").instantiate()
	app.settings = load("res://scripts/menus/user_settings.gd").new(trial.path_join(name))
	app.catalog = catalog
	root.add_child(app)
	current_scene = app
	app._world_asked = true
	await process_frame

# Un vrai autre programme tient ce fichier, au plus 30 s ; rend son numéro.
func _hold(path: String) -> int:
	var sign := trial.path_join("tenu-%d.txt" % Time.get_ticks_usec())
	var pid := OS.create_process("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", "$ErrorActionPreference = 'Stop'; for ($i = 0; -not $file; $i++) { try { $file = [IO.File]::Open('%s', 'Open', 'Read', 'None') } catch { if ($i -ge 40) { exit 1 }; Start-Sleep -Milliseconds 100 } }; Set-Content -LiteralPath '%s' 'oui'; Start-Sleep 30" % [path.replace("'", "''"), sign.replace("'", "''")]])
	for turn in range(200):
		if FileAccess.file_exists(sign):
			return pid
		OS.delay_msec(50)
	check(false, "« %s » held" % path)
	return pid

# Le programme arrêté lâche le fichier un instant plus tard.
func _release(pid: int, path: String) -> void:
	OS.kill(pid)
	for turn in range(100):
		if FileAccess.open(path, FileAccess.READ) != null:
			return
		OS.delay_msec(50)

# Combien d'un objet dans un fichier du monde, où qu'il soit.
func _saved_count(data: Variant, id: String) -> int:
	var total := 0
	if data is Dictionary and data.get("objet") is String and data.objet == id:
		return data.pile.size() if data.get("pile") is Array else int(data.get("nombre", 1))
	for part: Variant in data.values() if data is Dictionary else (data if data is Array else []):
		total += _saved_count(part, id)
	return total

func _pick(id: String) -> void:
	app.refresh_world_list(id)
	check(app._selected_world_id() == id, "world %s chosen in the list" % id)

func _check_menu(folders: bool) -> void:
	var kind := "real folders" if folders else "three lists"
	var catalog := _new_catalog(folders, "menu-" + str(folders))
	var old := _old_world(catalog, "Vieux")
	var today: Dictionary = catalog.create_world("Neuf", "5")
	var from: String = catalog.world_folder(old.id)
	await _start(catalog, "reglages-%s.json" % folders)
	app.show_page("worlds")
	if folders:
		# Rangé tout seul dans « Versions sécurisées ».
		var place: String = app._tree().places[old.id]
		check(not place.is_empty(), "an old world is in « Versions sécurisées »")
		from = catalog.world_folder(old.id)
		app.enter_folder("")
		_pick(today.id)
		check(app.update_button.disabled and app.update_button.tooltip_text == app.UP_TO_DATE_TIP, "%s: greyed for a world of today, and it says why" % kind)
		app.enter_folder(place)
	else:
		_pick(today.id)
		check(app.update_button != null and app.update_button.disabled and app.update_button.tooltip_text == app.UP_TO_DATE_TIP, "%s: greyed for a world of today, and it says why" % kind)
	var before := file_prints(from)
	var line: Variant = _line(catalog, old.id)
	_pick(old.id)
	check(not app.update_button.disabled and app.update_button.icon != null and app.update_button.tooltip_text == app.UPDATE_TIP and app.update_button.get_index() == app.duplicate_button.get_index() + 1, "%s: offered for an old world, next to the other actions" % kind)
	var was: String = app.world_subfolder
	app.update_button.pressed.emit()
	check(app.page == "create" and app.name_field.text == "Vieux (nouveau)" and app.seed_field.text == "777" and app.create_game_mode == "survival" and app.create_difficulty == "facile" and app.create_death_items == "keep" and app.create_mode == "default" and app.create_attribute_wish == {"walk_forward": 5.8, "break_reach": 12.0}, "%s: the page is filled from the old world" % kind)
	check(app.update_panel.visible and app.update_title.text.contains("« Vieux » ne change pas") and app.update_comes.text.contains("mains, poches et sacs") and app.update_book.visible and app.update_note.text.contains("1 objet inconnu"), "%s: what stays, what comes, what is unknown" % kind)
	if folders:
		check(app.world_subfolder.is_empty() and app.create_place.visible and app.create_place.text.contains("« Mes mondes »"), "no longer old: in « Mes mondes », and it is said")
	# Annuler : rien de créé, la page suivante est ordinaire.
	var count: int = catalog.worlds.size()
	app._cancel_page()
	check(app.page == "worlds" and app.updating.is_empty() and catalog.carrying.is_empty() and catalog.worlds.size() == count and app.world_subfolder == was, "%s: Échap: nothing made, back where we were" % kind)
	check(not folders or app._selected_world_id() == old.id, "%s: the old world still chosen" % kind)
	app.show_page("create")
	check(not app.update_panel.visible and app.name_field.text.is_empty() and app.seed_field.text.is_empty(), "%s: then an ordinary creation" % kind)
	app.show_page("worlds")
	# Par « Monde personnalisé » et retour : toujours une mise à jour ; la ligne de l'inventaire suit le mode.
	_pick(old.id)
	app.update_button.pressed.emit()
	app.open_custom_world()
	app.show_page("create")
	check(app.update_panel.visible and app.name_field.text == "Vieux (nouveau)" and not catalog.carrying.is_empty(), "%s: back from the custom world: still the same" % kind)
	app.create_game_buttons.creative.pressed.emit()
	check(app.create_game_mode == "creative" and app.update_comes.text.contains("mains, poches et sacs"), "%s: another mode can be chosen" % kind)
	app.create_game_buttons.survival.pressed.emit()
	app.create_named_world()
	var made: Dictionary = catalog.find_world(app.loading_id)
	check(made.get("name") == "Vieux (nouveau)" and made.game_mode == "survival" and made.rules == {"poids": 3.0} and made.day_length == "48" and made.get("attributes") == old.attributes and FileAccess.file_exists(catalog.world_folder(made.id).path_join(TREE_FILE)) and not Shelves.is_old(made), "%s: created, its inventory waiting" % kind)
	check(file_prints(from) == before and Store.same_json(_line(catalog, old.id), line), "%s: the old world is the same, byte for byte" % kind)
	check(app.updating.is_empty() and catalog.carrying.is_empty(), "%s: the update is over" % kind)
	if folders:
		check(catalog.places[made.id].is_empty(), "it is in « Mes mondes »")
	var folder: String = catalog.world_folder(made.id)
	if OS.get_name() == "Windows":
		# Un autre programme tient l'inventaire qui attend : le monde ne s'ouvre pas sans lui, et il attend toujours.
		var holder := _hold(folder.path_join(TREE_FILE))
		app.finish_loading()
		await process_frame
		check(not is_instance_valid(app.active_world) and app.page == "worlds" and not FileAccess.file_exists(folder.path_join("joueur.json")), "%s: the waiting inventory is held: the world does not open without it" % kind)
		_release(holder, folder.path_join(TREE_FILE))
		check(Update.waiting(folder, {}).get("mode") == "survival", "%s: and it still waits" % kind)
		app.open_world_loading(made.id)
	# La première ouverture : tout y est, le fichier s'en va, joueur.json garde la marque ; rouvert, rien en double.
	app.finish_loading()
	var world: Node = app.active_world
	check(world != null and world.held_file.is_empty(), "%s: no file held (%s)" % [kind, world.held_file if world != null else "closed"])
	check(world.notebook.is_done("hache") and world.notebook.is_done("cuire") and not world.notebook.is_done("pioche") and world.notebook_seen and world.notebook_opened and not world.notebook_reminder.visible, "%s: the notebook came, nothing more is ticked" % kind)
	# Les objets reçus cochent leurs cases sans rien dire : leur message chasserait celui-ci.
	world.inventory.changed.emit()
	check(world.notice == "Ton inventaire et ton carnet de « Vieux » sont là. Ce qui ne tient pas est à tes pieds. 1 objet inconnu de cette version est gardé de côté.", "%s: and the game says it (%s)" % [kind, world.notice])
	var met: Dictionary = world.animals.meetings
	check(met.keys() == ["renard"] and met.renard.premier_jour == 36 and met.renard.vus == 4 and met.renard.repas == {"noisette": 2, "pomme": 1} and met.renard.get("monde") == "Vieux", "%s: what was noted about animals came (%s)" % [kind, met])
	check(world.world_map.waypoints_to_array().is_empty() and world.day_count == 0, "%s: neither the map nor the day" % kind)
	check(world.inventory.item("bar", 0).get("objet") == "hache_pierre" and world.inventory.item("bar", 0).pile[0].usure == 41 and totals(world.inventory).get("liane") == 1, "%s: opened: the inventory is there (%s)" % [kind, totals(world.inventory)])
	var sums := totals(world.inventory)
	app.return_to_worlds()
	await process_frame
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("joueur.json")))
	check(saved is Dictionary and saved.get(Update.GIVEN) == true and not FileAccess.file_exists(folder.path_join(TREE_FILE)) and FileAccess.file_exists(folder.path_join(Update.APART_FILE)), "%s: given and saved, the file is gone, the unknown item stays" % kind)
	check(saved.carnet.has("hache") and int(saved.animaux.renard.vus) == 4, "%s: saved with the inventory" % kind)
	var stones := _saved_count(JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("objets.json"))), "pierre")
	check(sums.get("pierre", 0) + stones == 30 and stones > 0, "%s: too heavy: at the player's feet, saved with the world, none lost (%d and %d)" % [kind, sums.get("pierre", 0), stones])
	app.open_world_loading(made.id)
	app.finish_loading()
	check(totals(app.active_world.inventory) == sums and app.active_world.animals.meetings.renard.vus == 4 and app.active_world.notebook.is_done("hache"), "%s: opened again: nothing twice, nothing lost" % kind)
	app.return_to_worlds()
	await process_frame
	check(file_prints(from) == before, "%s: the old world never moved" % kind)
	# Un ancien monde en Créatif : la ligne dit la grille, et suit le mode.
	catalog.set_game_mode(old.id, "creative")
	if folders:
		app.enter_folder(catalog.places[old.id])
	_pick(old.id)
	app.open_update(old.id)
	check(app.update_comes.text.contains("grille comprise"), "%s: Creative: the grid comes" % kind)
	app.create_game_buttons.survival.pressed.emit()
	check(app.update_comes.text.contains("pas la grille"), "%s: turned to Survival: it says the grid does not" % kind)
	app.show_page("worlds")
	# Abîmé : dit sous la liste, la page ne s'ouvre pas.
	write(from.path_join("joueur.json"), "{")
	_pick(old.id)
	app.open_update(old.id)
	check(app.page == "worlds" and app.list_message.text.contains("ne se lit pas") and app.updating.is_empty(), "%s: a damaged inventory: told, no page" % kind)
	root.remove_child(app)
	app.free()
	await process_frame
