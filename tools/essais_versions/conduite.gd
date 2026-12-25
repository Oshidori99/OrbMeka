extends SceneTree
# 0.1.3.4 (#441) : conduit le VRAI code des mondes d'une version du jeu (ancienne ou actuelle), sans fenêtre, sur un dossier de données d'essai.
# Lancé par essais.py, jamais à la main : il prépare le faux APPDATA et le code de chaque version.
#   Godot --headless --path <code d'une version> --script <ce fichier> -- <demande.json>
# demande.json : {"sortie": réponse à écrire, "numero": numéro de version à prendre ("" : celui de project.godot), "actions": [{"faire": "lister"}, {"faire": "creer", "nom": "T1", "graine": 111}…]}
# Réponse : {"version", "donnees", "resultats": un par action}. Chaque action rouvre les listes, comme un jeu qui vient de démarrer.
# Aucune imitation : seulement les fonctions de cette version. Deux exceptions, faute de pouvoir ouvrir l'écran ou la partie 3D sans fenêtre ni images :
# « jouer » (les écritures de world.gd : save_now, avec les fonctions de cette version) et « vider_supprime » (les lignes de app_copies.gd, recopiées).
# Sécurité : arrêt immédiat si les données, ou un chemin reçu, ne sont pas dans .godot/essais/.
const SAFE := "/.godot/essais/"
const PLACES := ["res://scripts/world/", "res://scripts/launcher/", "res://scripts/menus/", "res://scripts/terrain/", "res://scripts/animals/", "res://scripts/"]
var data := ""
var Catalog: GDScript
var Store: GDScript
var Shelves: GDScript
var Metadata: GDScript
var Copies: GDScript
var Instances: GDScript
var catalog: RefCounted
var shelves: RefCounted
# Vrai : les mondes d'une instance rangés dans de vrais dossiers (0.1.3.4 ou plus : world_tree.gd).
var tree := false

func _initialize() -> void:
	data = OS.get_user_data_dir().replace("\\", "/")
	var args := OS.get_cmdline_user_args()
	if not _safe(data) or args.is_empty() or not _safe(args[0]):
		printerr("ARRET : pas un dossier d'essai : ", data)
		quit(3)
		return
	var asked: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	if not asked is Dictionary or not _safe(str(asked.get("sortie", ""))):
		printerr("ARRET : demande illisible.")
		quit(3)
		return
	# Le code du dépôt avant que project.godot ne change de numéro : seulement en mémoire.
	if not str(asked.get("numero", "")).is_empty():
		ProjectSettings.set_setting("application/config/version", asked.numero)
	Catalog = _script("world_catalog.gd")
	Store = _script("world_store.gd")
	Shelves = _script("world_shelves.gd")
	Metadata = _script("world_metadata.gd")
	Copies = _script("world_copies.gd")
	Instances = _script("instances.gd")
	# Comme l'écran de départ de cette version, avant tout le reste (start_screen.gd).
	if Instances != null:
		Instances.begin()
		data = OS.get_user_data_dir().replace("\\", "/")
		if not _safe(data) or (Instances.on() and not _safe(Instances.common)):
			printerr("ARRET : instances hors des essais : ", Instances.common)
			quit(3)
			return
	var results := []
	for action: Dictionary in asked.actions:
		var wrong := _unsafe_value(action)
		if not wrong.is_empty():
			printerr("ARRET : chemin hors des essais : ", wrong)
			quit(3)
			return
		if action.has("tuer"):
			_killer = Thread.new()
			_killer.start(_kill_when.bind(action.tuer))
		var start := Time.get_ticks_usec()
		var result: Variant = _do(action)
		if result is Dictionary:
			result["duree_us"] = Time.get_ticks_usec() - start
		if _killer != null:
			_stop = true
			_killer.wait_to_finish()
			_killer = null
		_close()
		results.append(result if result is Dictionary else {"ok": false, "erreur": "erreur de script dans « %s »" % action.faire})
	var file := FileAccess.open(asked.sortie, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": _version(), "donnees": data, "resultats": results}, "\t"))
	file.close()
	quit(0)

# --- Sécurité ---

func _safe(path: String) -> bool:
	return path.replace("\\", "/").contains(SAFE) and not path.contains("..")

# Un chemin complet (C:/…, C:\…) n'importe où dans la demande.
func _unsafe_value(value: Variant) -> String:
	if value is String and value.substr(1, 1) == ":" and not _safe(value):
		return value
	if value is Array or value is Dictionary:
		for each: Variant in value if value is Array else value.values():
			var wrong := _unsafe_value(each)
			if not wrong.is_empty():
				return wrong
	return ""

# --- Un programme tué au milieu d'une action (courant coupé, gestionnaire des tâches) ---

var _killer: Thread
var _stop := false

# {"apres_us": microsecondes} ; {"existe": fichier ou dossier} ; {"absent": fichier} ; {"dossiers": dossier, "nombre": combien il en contient}. Rien n'est fermé proprement.
func _kill_when(rule: Dictionary) -> void:
	_stop = false
	var start := Time.get_ticks_usec()
	while not _stop:
		var now := Time.get_ticks_usec() - start >= int(rule.get("apres_us", 0))
		if rule.has("existe"):
			now = now and (FileAccess.file_exists(rule.existe) or DirAccess.dir_exists_absolute(rule.existe))
		if rule.has("absent"):
			now = now and not FileAccess.file_exists(rule.absent)
		if rule.has("dossiers"):
			now = now and DirAccess.dir_exists_absolute(rule.dossiers) and DirAccess.get_directories_at(rule.dossiers).size() >= int(rule.nombre)
		if now:
			OS.kill(OS.get_process_id())
			return
		OS.delay_usec(50)

# --- Le code de cette version ---

func _script(name: String) -> GDScript:
	for place: String in PLACES:
		if ResourceLoader.exists(place + name):
			return load(place + name)
	return null

func _version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))

func _has(script: GDScript, method: String) -> bool:
	return script != null and script.get_script_method_list().any(func(each: Dictionary) -> bool: return each.name == method)

# Comme app.gd à l'ouverture de Mes mondes.
func _open() -> void:
	# À partir de la 0.1.3.4, world_shelves.gd choisit : trois listes, ou de vrais dossiers dans une instance.
	var chooses := _has(Shelves, "open") and _has(Shelves, "of")
	catalog = Shelves.open() if chooses else Catalog.new()
	shelves = Shelves.of(catalog) if chooses else Shelves.new(catalog)
	tree = catalog.get("places") is Dictionary

# Les listes se tiennent l'une l'autre : séparées, elles s'effacent de la mémoire (app_copies.gd : reload_worlds).
func _close() -> void:
	if shelves != null:
		for each: RefCounted in shelves.catalogs.values():
			each.siblings = []
	catalog = null
	shelves = null

# {"id", "nom", "graine", "liste", "sous_dossier", "dossier", "catalogue"} ; monde : identifiant ou nom.
func _find(world: String) -> Dictionary:
	var all: Dictionary = shelves.catalogs
	for by: String in ["id", "name"]:
		for list: String in all:
			for item: Dictionary in all[list].worlds:
				if item[by] == world:
					return _entry(all[list], list, item)
	return {}

func _entry(from: RefCounted, list: String, item: Dictionary) -> Dictionary:
	var inside: String = str(from.places.get(item.id, "")) if tree else shelves.folder_of(item.id)
	return {"id": item.id, "nom": item.name, "graine": item.seed, "liste": list, "sous_dossier": inside, "dossier": ProjectSettings.globalize_path(from.world_folder(item.id)), "catalogue": from}

# --- Les actions ---

func _do(action: Dictionary) -> Dictionary:
	match str(action.faire):
		"infos":
			_open()
			return {"ok": true, "version": _version(), "donnees": data, "arbre": tree, "copies": Copies != null, "instances": Instances != null and Instances.on()}
		"appeler":
			# Une fonction statique de cette version : {"script", "fonction", "avec": [arguments]} ; la suite du chantier s'en sert (world_layout.gd).
			var script := _script(action.script)
			if script == null or not _has(script, action.fonction):
				return {"ok": false, "erreur": "%s n'existe pas dans cette version" % action.fonction}
			var said: Variant = script.callv(action.fonction, action.get("avec", []))
			return {"ok": true, "rendu": said, "erreur": str(script.get("last_error"))}
	if str(action.faire).begins_with("instance") or str(action.faire).begins_with("partie"):
		return _launcher(action)
	_open()
	match str(action.faire):
		"lister":
			return _list_all()
		"creer":
			# « terrain » : le numéro de la génération (un monde plus ancien que cette version) ; « dans » : un vrai dossier.
			var generation: Dictionary = _script("world_generation.gd").defaults()
			generation.version = int(action.get("terrain", generation.get("version", 0)))
			if tree:
				catalog.create_in = str(action.get("dans", ""))
			var made: Dictionary = catalog.create_world(action.nom, str(int(action.get("graine", 0))), Catalog.MODE_DEFAULT, false, generation)
			return {"ok": not made.is_empty(), "erreur": catalog.last_error, "id": made.get("id", ""), "dossier": made.get("folder", "")}
		"ranger_anciens":
			return {"ok": true, "nombre": shelves.auto_secure(), "erreur": shelves.last_error}
		"proteger":
			if not tree:
				return {"ok": false, "erreur": "inconnu de cette version"}
			if catalog.folder_named(action.dossier).is_empty():
				catalog.create_folder(action.dossier.get_base_dir(), action.dossier.get_file())
			return {"ok": catalog.set_guard(action.dossier, action.get("oui", true)), "erreur": catalog.last_error}
		"supprimes":
			return {"ok": true, "supprimes": _removed()}
		"vider_supprime":
			return _empty_removed(action)
		"reprendre_supprime":
			if not _has(Copies, "revive"):
				return {"ok": false, "erreur": "inconnu de cette version"}
			var back: String = Copies.revive("user://worlds.json", action.get("liste", "default"), action.dossier, action.copie)
			return {"ok": not back.is_empty(), "id": back, "erreur": Copies.last_error}
	var world := _find(str(action.get("monde", "")))
	if world.is_empty():
		return {"ok": false, "erreur": "monde introuvable : %s" % action.get("monde", "")}
	var from: RefCounted = world.catalogue
	match str(action.faire):
		"jouer":
			return _play(world, int(action.get("marque", 1)))
		"renommer":
			return {"ok": from.rename_world(world.id, action.nom), "erreur": from.last_error, "dossier": from.world_folder(world.id)}
		"supprimer":
			return {"ok": from.delete_world(world.id, true) if action.get("garder_copies", false) else from.delete_world(world.id), "erreur": from.last_error}
		"dupliquer":
			var copy: Dictionary = from.duplicate_world(world.id)
			return {"ok": not copy.is_empty(), "erreur": from.last_error, "id": copy.get("id", ""), "nom": copy.get("name", "")}
		"deplacer":
			if tree:
				return {"ok": false, "erreur": "pas de listes dans une instance de cette version : « ranger »"}
			return {"ok": shelves.move_world(world.id, action.liste), "erreur": shelves.last_error}
		"ranger":
			return _put(world, str(action.sous_dossier))
		"mode":
			return {"ok": from.set_game_mode(world.id, action.mode), "erreur": from.last_error}
		"copier":
			if Copies == null:
				return {"ok": false, "erreur": "inconnu de cette version"}
			var made: String = Copies.make(from.world_folder(world.id), from.find_world(world.id), action.get("raison", "essai"))
			return {"ok": not made.is_empty(), "copie": made, "erreur": Copies.last_error}
		"copies":
			return {"ok": true, "copies": Copies.list(from.world_folder(world.id), false).map(func(each: Dictionary) -> String: return each.name) if Copies != null else []}
		"reprendre":
			return {"ok": Copies.restore("user://worlds.json", world.id, action.copie), "erreur": Copies.last_error}
	return {"ok": false, "erreur": "action inconnue : %s" % action.faire}

func _put(world: Dictionary, inside: String) -> Dictionary:
	# Vrais dossiers : « Souvenirs/Été ».
	if tree:
		if not inside.is_empty() and world.catalogue.folder_named(inside).is_empty():
			world.catalogue.create_folder(inside.get_base_dir(), inside.get_file())
		return {"ok": world.catalogue.put(world.id, inside), "erreur": world.catalogue.last_error}
	if not inside.is_empty() and not inside in shelves.folders[world.liste] and not shelves.create_folder(world.liste, inside):
		return {"ok": false, "erreur": shelves.last_error}
	return {"ok": shelves.put_in_folder(world.id, inside), "erreur": shelves.last_error}

# Tout ce que montre Mes mondes, avec l'empreinte de chaque fichier de chaque monde.
func _list_all() -> Dictionary:
	var result := {"ok": true, "arbre": tree, "listes": {}, "supprimes": _removed()}
	var all: Dictionary = shelves.catalogs
	for list: String in all:
		var from: RefCounted = all[list]
		var lines := []
		for item: Dictionary in from.worlds:
			var entry := _entry(from, list, item)
			entry.erase("catalogue")
			entry.empreintes = {}
			_prints(entry.dossier, "", entry.empreintes)
			entry.fichiers = entry.empreintes.size()
			entry.statistiques = Metadata.read_stats(entry.dossier)
			lines.append(entry)
		result.listes[list] = {"mondes": lines, "avis": from.load_notice, "illisible": from.load_error, "repare": from.repair_note, "lignes_illisibles": from.unreadable_worlds}
	result.sous_dossiers = catalog.folders if tree else shelves.folders
	result.exceptions = catalog.stays if tree else shelves.exceptions
	if tree:
		result.bloques = catalog.blocked
	if shelves.has_method("future_worlds"):
		result.plus_recents = shelves.future_worlds().map(func(each: Dictionary) -> String: return str(each.item.get("name")))
	return result

func _prints(folder: String, inside: String, result: Dictionary) -> void:
	var dir := DirAccess.open(folder.path_join(inside))
	if dir == null:
		return
	for name in dir.get_files():
		result[inside.path_join(name)] = FileAccess.get_md5(folder.path_join(inside).path_join(name))
	for name in dir.get_directories():
		_prints(folder, inside.path_join(name), result)

# Les lignes grises « supprimé, 1 copie » de Mes mondes (0.1.3.2 et plus).
func _removed() -> Dictionary:
	var result := {}
	if shelves.has_method("removed_in"):
		for list: String in shelves.catalogs:
			result[list] = shelves.removed_in(list)
	return result

# « Supprimer ses copies » d'un monde montré « supprimé » : app_copies.gd (ask_remove_copies puis _after_copies_removed), mêmes lignes.
func _empty_removed(action: Dictionary) -> Dictionary:
	if not _has(Copies, "removed_worlds") or tree:
		return {"ok": false, "erreur": "inconnu de cette version"}
	var folder: String = shelves.catalogs[action.get("liste", "default")].worlds_root.path_join(action.dossier)
	var count: int = Copies.keep_last(folder, 0)
	if Copies.count(folder) == 0:
		if DirAccess.get_files_at(folder).is_empty():
			Store.delete_folder(folder)
	return {"ok": true, "nombre": count}

# Une partie courte : ce qu'écrivent open_world (app.gd) puis save_now (world.gd), avec les fonctions de cette version. La marque se retrouve ensuite dans la
# position du joueur, dans une zone, et s'ajoute aux cailloux cassés : chaque partie jouée laisse la sienne, dans l'ordre.
func _play(world: Dictionary, mark: int) -> Dictionary:
	var folder: String = world.catalogue.world_folder(world.id)
	var there := DirAccess.dir_exists_absolute(folder)
	if world.catalogue.has_method("set_animals"):
		var species := _script("animal_species.gd")
		world.catalogue.set_animals(world.id, species.complete(world.catalogue.find_world(world.id).get("animals", {})))
	var stats: Dictionary = Metadata.opened(folder)
	var player: Dictionary = Store.read_json(folder.path_join(Store.PLAYER_FILE), Store.valid_player)
	var objects: Dictionary = Store.read_json(folder.path_join(Store.OBJECTS_FILE), func(read: Dictionary) -> bool: return read.get("format") == 1.0 and read.get("cailloux_casses", []) is Array)
	var before: Variant = player.data.position[0] if player.has("data") else null
	var ok: bool = Store.write_json(folder.path_join(Store.PLAYER_FILE), {"format": Store.FORMAT, "position": [float(mark), 20.0, 0.0], "regard_horizontal": 0.0, "regard_vertical": 0.0, "vie": 20, "heure": 600.0, "jour": mark})
	stats.temps_de_jeu = float(stats.get("temps_de_jeu", 0.0)) + 60.0
	ok = Metadata.write_stats(folder, stats) and ok
	var kept: Dictionary = objects.get("data", {"format": 1})
	kept.cailloux_casses = kept.get("cailloux_casses", []) + ["essai-%s-%d" % [_version(), mark]]
	ok = Store.write_json(folder.path_join(Store.OBJECTS_FILE), kept) and ok
	var zones := _script("world_zones.gd")
	var zone := Vector3i(mark % 40, 0, 0)
	ok = zones.write_zone(folder.path_join(zones.zone_file(zone)), zones.zone_data(zone, [[zone.x * 8, 1, 1, 1]], [])) and ok
	return {"ok": ok, "dossier_present": there, "position_avant": before, "ouvertures": stats.get("ouvertures"), "marques": kept.cailloux_casses, "erreur": str(player.get("error", "")) + str(objects.get("error", ""))}

# --- Le launcher (0.1.3.2 et plus ; instances : 0.1.3.3 et plus) ---

func _launcher(action: Dictionary) -> Dictionary:
	var name := str(action.faire)
	if name.begins_with("partie"):
		if not _has(Copies, "before_launch"):
			return {"ok": false, "erreur": "inconnu de cette version"}
		var index := str(action.get("liste_des_mondes", "user://worlds.json"))
		if Instances != null and action.has("instance"):
			index = Instances.index_of(action.instance)
		if name == "partie_avant":
			# launcher_page.gd : _look_at_worlds, puis _copy_and_launch.
			var risk: Array = Copies.at_risk(index, action.version)
			return {"ok": Copies.before_launch(index, action.version, risk), "en_danger": risk.map(func(each: Dictionary) -> String: return each.name), "erreur": Copies.last_error}
		return {"ok": true, "choix": Copies.after_return(index)}
	if Instances == null or not Instances.on():
		return {"ok": false, "erreur": "pas d'instances dans cette version"}
	var path := str(action.get("instance", ""))
	match name:
		"instances":
			return {"ok": true, "instances": Instances.scan().filter(func(entry: Dictionary) -> bool: return not entry.folder).map(func(entry: Dictionary) -> Dictionary:
				return {"nom": entry.name, "version": entry.version, "chemin": entry.path, "mondes": Instances.count_worlds(entry.path)})}
		"instance_creer":
			var made: String = Instances.create("", action.nom, action.version, Instances.FRESH)
			return {"ok": not made.is_empty(), "chemin": made, "maison": Instances.home_of(made) if not made.is_empty() else "", "commun": Instances.common, "erreur": Instances.last_error}
		"instance_maison":
			# Ce que vaut APPDATA pour une version lancée dans cette instance (Instances.launch).
			return {"ok": Instances.is_instance(path), "maison": Instances.home_of(path), "commun": Instances.common, "erreur": Instances.last_error}
		"instance_compter":
			return {"ok": Instances.is_instance(path), "mondes": Instances.count_worlds(path)}
		"instance_mondes":
			# La page « copier des mondes » : ceux qu'elle propose.
			return {"ok": true, "mondes": Copies.worlds_of(Instances.index_of(path)).map(func(each: Dictionary) -> String: return "%s (%s)" % [each.name, each.place])}
		"instance_version":
			# launcher_page.gd : change_version.
			var index: String = Instances.index_of(path)
			if index.is_empty() or not Copies.protect(index, "avant de passer à la " + str(action.version)):
				return {"ok": false, "erreur": Instances.last_error + Copies.last_error}
			var now: String = Instances.set_version(path, action.version)
			var wrong: String = Instances.last_error
			# Le launcher de la 0.1.3.4 : vers de vrais dossiers, les mondes sont rangés après (launcher_page.gd).
			if not now.is_empty() and _has(Instances, "arrange_worlds") and not Instances.arrange_worlds(now, action.version):
				return {"ok": false, "chemin": now, "erreur": Instances.last_error}
			return {"ok": not now.is_empty(), "chemin": now, "maison": Instances.home_of(now) if not now.is_empty() else "", "commun": Instances.common, "erreur": wrong}
		"instance_preparer":
			# Instances.launch, juste avant de lancer : rien à faire pour un launcher d'avant la 0.1.3.4.
			if not _has(Instances, "worlds_settled"):
				return {"ok": true, "deja": true}
			var settled: bool = Instances.worlds_settled(path, action.version)
			return {"ok": settled or Instances.arrange_worlds(path, action.version), "deja": settled, "erreur": Instances.last_error}
		"instance_recevoir":
			# Copier un monde du jeu principal (ou d'une autre instance : « depuis ») dans celle-ci.
			var from: String = Instances.index_of(str(action.get("depuis", "")))
			var found: Array = Copies.worlds_of(from).filter(func(each: Dictionary) -> bool: return each.name == action.monde or each.id == action.monde)
			if found.is_empty():
				return {"ok": false, "erreur": "monde introuvable : %s" % action.monde}
			var there: String = Copies.send(from, found[0].id, Instances.index_of(path), Instances.version_of(path))
			return {"ok": not there.is_empty(), "nom": there, "erreur": Copies.last_error}
	return {"ok": false, "erreur": "action inconnue : %s" % name}
