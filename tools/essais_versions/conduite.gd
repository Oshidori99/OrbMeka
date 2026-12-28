extends SceneTree
# 0.1.3.4 (#441) : conduit le VRAI code des mondes d'une version du jeu (ancienne ou actuelle), sans fenêtre, sur un dossier de données d'essai.
# Lancé par essais.py, jamais à la main : il prépare le faux APPDATA et le code de chaque version.
#   Godot --headless --path <code d'une version> --script <ce fichier> -- <demande.json>
# demande.json : {"sortie": réponse à écrire, "numero": numéro de version à prendre ("" : celui de project.godot), "actions": [{"faire": "lister"}, {"faire": "creer", "nom": "T1", "graine": 111}…]}
# Réponse : {"version", "donnees", "resultats": un par action}. Chaque action rouvre les listes, comme un jeu qui vient de démarrer.
# Aucune imitation : seulement les fonctions de cette version. Deux exceptions, faute de pouvoir ouvrir les menus ou la partie 3D sans fenêtre ni images :
# « jouer » (les écritures de world.gd : save_now, avec les fonctions de cette version) et « vider_supprime » (les lignes de app_copies.gd, recopiées).
# « ecran_… » (0.1.3.5, #445) : le vrai écran de départ, avec ses pages Launcher et Instances ; il va jusqu'au moment où le jeu (main.tscn) se charge.
# « bureau » (dans la demande, 0.1.3.9, #237) : ce programme est OrbMeka Bureau (desk.gd : forced), à part du jeu. Il n'entre dans aucune instance, et lance le jeu dans un
# autre programme. Sans effet pour une version qui n'a pas desk.gd. Son gardien, et le bureau que celui-ci rouvre, passent aussi par ce fichier (_beside_desk).
# « vieux_… » (0.1.3.11, #492) : un monde des « Anciennes versions du jeu » à la Poubelle, et retour ; « jours » avance l'horloge de la Poubelle, pour ce programme seulement.
# « tuer_au_depart » (dans la demande) : pareil que « tuer », mais dès l'ouverture, avant même qu'il ne choisisse son instance.
# Sécurité : arrêt immédiat si les données, le dossier courant ou un chemin reçu ne sont pas dans les dossiers du banc : <projet>/.godot/essais/v/ (les boîtes)
# et anciennes/ (le code des versions). Une adresse vide veut dire le dossier courant (le 26.12, un essai a effacé onze fichiers du projet) : refusée partout.
const BOXES := "v"
const CODES := "anciennes"
# Ce qui doit être une adresse complète, et les actions qui changent l'instance reçue.
const WHOLE := ["sortie", "signe", "fin", "journal", "demande", "existe", "absent", "dossiers"]
const ON_INSTANCE := ["instance_ranger", "instance_version", "instance_preparer", "instance_jeter", "instance_maison"]
# Des noms : jamais vides, jamais « .. ».
const NAMES := ["monde", "nom", "copie", "dossier"]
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
# Vrai : ce programme est OrbMeka Bureau.
var desk := false

func _initialize() -> void:
	data = OS.get_user_data_dir().replace("\\", "/")
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or args[0].begins_with("--"):
		await _beside_desk(args)
		return
	# « --path » : le code de la version est le dossier courant ; ce qu'une adresse vide du jeu abîmerait serait là, et essais.py le verrait.
	var current := DirAccess.open(".").get_current_dir()
	if not _safe(data) or args.is_empty() or not _safe(args[0]) or not (_safe(current + "/x", CODES) or _safe(current + "/x")):
		printerr("ARRET : pas un dossier d'essai : ", data, " ; ", current)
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
	var mine := _script("desk.gd")
	if asked.get("bureau", false) and mine != null:
		mine.forced = true
		desk = true
	Catalog = _script("world_catalog.gd")
	Store = _script("world_store.gd")
	Shelves = _script("world_shelves.gd")
	Metadata = _script("world_metadata.gd")
	Copies = _script("world_copies.gd")
	Instances = _script("instances.gd")
	# Comme l'écran de départ de cette version, avant tout le reste (start_screen.gd).
	if Instances != null:
		if asked.has("tuer_au_depart"):
			if not _unsafe_value(asked.tuer_au_depart).is_empty() or not _unsafe_keys(asked.tuer_au_depart).is_empty():
				printerr("ARRET : chemin hors des essais.")
				quit(3)
				return
			_arm(asked.tuer_au_depart)
		Instances.begin()
		# 0.1.3.7 : la question « Attention » arrête begin ; ici, « Continuer sans sauvegarder ». Ce script sert aussi à des versions qui ne la posent pas.
		if Instances.get("waiting") == true:
			Instances.call("go_on")
		_disarm()
		if desk and not Instances.on():
			printerr("ARRET : OrbMeka Bureau ne s'ouvre pas : ", Instances.get("refused"))
			quit(3)
			return
		data = OS.get_user_data_dir().replace("\\", "/")
		if not _safe(data) or (Instances.on() and not _safe(Instances.common)):
			printerr("ARRET : instances hors des essais : ", Instances.common)
			quit(3)
			return
	var results := []
	for action: Dictionary in asked.actions:
		var wrong := _unsafe_action(action)
		if not wrong.is_empty():
			printerr("ARRET : chemin hors des essais, ou vide : ", wrong)
			quit(3)
			return
		if action.has("tuer"):
			_arm(action.tuer)
		if action.faire == "vieux_page":
			# Une page n'est prête qu'une fois l'arbre en route.
			await process_frame
		var start := Time.get_ticks_usec()
		var result: Variant = null
		if str(action.faire).begins_with("ecran"):
			result = await _on_screen(action)
		elif action.get("si_ouvert", false) and not _game_wanted():
			result = {"ok": false, "erreur": "le jeu ne s'est pas ouvert"}
		else:
			result = _do(action)
		if result is Dictionary:
			result["duree_us"] = Time.get_ticks_usec() - start
		_disarm()
		_close()
		results.append(result if result is Dictionary else {"ok": false, "erreur": "erreur de script dans « %s »" % action.faire})
	var file := FileAccess.open(asked.sortie, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": _version(), "donnees": data, "resultats": results}, "\t"))
	file.close()
	if desk:
		# Comme sa croix (start_screen.gd : _exit_tree) : il rend son signe.
		Instances.leave_desk()
	quit(0)

# --- À côté du bureau (0.1.3.9, #237) : son gardien, le vrai (desk_guard.gd : run), puis le bureau qu'il rouvre, seulement noté ---

func _beside_desk(words: PackedStringArray) -> void:
	var box := OS.get_environment("APPDATA").replace("\\", "/")
	var mine := _script("desk.gd")
	if not _safe(data) or not _safe(box + "/x") or mine == null:
		printerr("ARRET : pas un dossier d'essai : ", data, " ; ", box)
		quit(3)
		return
	if words.is_empty() or words[0] != mine.GUARD:
		_leave_note(box + "/bureau-rouvert.json", {"mots": words})
		quit(0)
		return
	mine.forced = true
	var guard := _script("desk_guard.gd")
	# Jamais une fenêtre à l'écran.
	guard.engine = ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", get_script().resource_path]
	var note := box + "/gardien-%s.json" % words[1]
	_leave_note(note, {"gardien": OS.get_process_id(), "fini": false})
	await guard.run(self)
	_leave_note(note, {"gardien": OS.get_process_id(), "fini": true})
	quit(0)

func _leave_note(path: String, what: Dictionary) -> void:
	var file := FileAccess.open(path + ".ecrit", FileAccess.WRITE)
	file.store_string(JSON.stringify(what))
	file.close()
	DirAccess.rename_absolute(path + ".ecrit", path)

# --- Sécurité ---

# Une adresse complète, à l'intérieur du dossier d'essai du banc (trouvé depuis ce fichier-ci : tools/essais_versions/).
func _safe(path: String, place := BOXES) -> bool:
	var whole := path.replace("\\", "/").to_lower()
	var ours: String = (get_script().resource_path.get_base_dir().get_base_dir().get_base_dir() + "/.godot/essais/%s/" % place).to_lower()
	return ours.substr(1, 2) == ":/" and whole.begins_with(ours) and whole.length() > ours.length() and not whole.contains("..")

# "" : rien à redire.
func _unsafe_action(action: Dictionary) -> String:
	var name := str(action.get("faire", ""))
	if name in ON_INSTANCE and not _safe(str(action.get("instance", ""))):
		return "%s, instance « %s »" % [name, action.get("instance", "")]
	# Recevoir un monde : "" est le jeu principal (Instances.index_of), un faux lui aussi ; sinon, une adresse complète.
	if name == "instance_recevoir" and not (action.get("instance") is String and (action.instance.is_empty() or _safe(action.instance))):
		return "%s, instance « %s »" % [name, action.get("instance", "")]
	if name == "appeler" and action.get("avec", []).any(func(each: Variant) -> bool: return each is String and each.strip_edges().is_empty()):
		return "%s, un argument vide" % action.get("fonction", "")
	for part: Variant in [action, action.get("tuer", {})]:
		var wrong := _unsafe_keys(part)
		if not wrong.is_empty():
			return "%s, %s" % [name, wrong]
	return _unsafe_value(action)

func _unsafe_keys(asked: Dictionary) -> String:
	for key: String in asked:
		var said := str(asked[key])
		if (key in WHOLE and not _safe(said)) or (key in NAMES and (said.strip_edges().is_empty() or said.contains(".."))):
			return "%s « %s »" % [key, said]
	return ""

# Le mot « ARRET » fait échouer l'essai (banc.py : _relire).
func _refused(path: String) -> Dictionary:
	printerr("ARRET : hors des essais, ou vide : « %s »" % path)
	return {"ok": false, "erreur": "hors des essais : « %s »" % path}

# Un chemin complet (C:/…, C:\…) n'importe où dans la demande.
func _unsafe_value(value: Variant) -> String:
	if value is String and value.substr(1, 1) == ":" and not _safe(value) and not _safe(value, CODES):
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

func _arm(rule: Dictionary) -> void:
	_stop = false
	_killer = Thread.new()
	_killer.start(_kill_when.bind(rule))

func _disarm() -> void:
	if _killer != null:
		_stop = true
		_killer.wait_to_finish()
		_killer = null

# {"apres_us": microsecondes} ; {"existe": fichier ou dossier} ; {"absent": fichier} ; {"dossiers": dossier, "nombre": combien il en contient}. Rien n'est fermé proprement.
func _kill_when(rule: Dictionary) -> void:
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

# Avant la 0.0.6 : une seule liste, sans sous-dossiers.
class OneList:
	extends RefCounted
	var catalogs := {}
	var folders := {}
	var exceptions := []
	func _init(only: RefCounted) -> void:
		catalogs = {"default": only}
	func folder_of(_id: String) -> String:
		return ""

# Comme app.gd à l'ouverture de Mes mondes.
func _open() -> void:
	# À partir de la 0.1.3.4, world_shelves.gd choisit : trois listes, ou de vrais dossiers dans une instance.
	var chooses := _has(Shelves, "open") and _has(Shelves, "of")
	catalog = Shelves.open() if chooses else Catalog.new()
	shelves = OneList.new(catalog) if Shelves == null else Shelves.of(catalog) if chooses else Shelves.new(catalog)
	tree = catalog.get("places") is Dictionary

# Les listes se tiennent l'une l'autre : séparées, elles s'effacent de la mémoire (app_copies.gd : reload_worlds).
func _close() -> void:
	if shelves != null:
		for each: RefCounted in shelves.catalogs.values():
			each.set("siblings", [])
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
			# Une fonction statique de cette version : {"script", "fonction", "avec": [arguments], "lire": [ses variables à rendre aussi]}.
			var script := _script(action.script)
			if script == null or not _has(script, action.fonction):
				return {"ok": false, "erreur": "%s n'existe pas dans cette version" % action.fonction}
			var said: Variant = script.callv(action.fonction, action.get("avec", []))
			var kept := {}
			for name: String in action.get("lire", []):
				kept[name] = script.get(name)
			return {"ok": true, "rendu": said, "variables": kept, "erreur": str(script.get("last_error"))}
		"tout_sauvegarder":
			# Le bouton du launcher : un zip « à garder » depuis la 0.1.3.10 (zip_backup.gd : OWN), un dossier avant.
			var zip := _script("zip_backup.gd")
			var whole := _script("backup.gd")
			var own := zip != null and zip.get_script_constant_map().has("OWN")
			var saved: String = zip.make(Callable(), true) if own else whole.make()
			return {"ok": not saved.is_empty(), "rendu": saved, "erreur": str((zip if own else whole).last_error)}
		"regarder", "reparer":
			return _repair(str(action.faire) == "reparer")
		"attendre":
			# Ce programme reste ouvert, et le dit (« signe »), jusqu'à ce que « fin » existe ; 60 s au plus.
			FileAccess.open(action.signe, FileAccess.WRITE).close()
			var since := Time.get_ticks_msec()
			while not FileAccess.file_exists(action.fin) and Time.get_ticks_msec() - since < LONGEST_MS:
				OS.delay_msec(20)
			return {"ok": FileAccess.file_exists(action.fin), "erreur": ""}
	if str(action.faire).begins_with("vieux"):
		return _old_worlds(action)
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
		"anciens":
			# « Versions sécurisées » d'un vrai dossier : "" (Non), « oui » ou « principale ».
			if not tree:
				return {"ok": false, "erreur": "inconnu de cette version"}
			if catalog.folder_named(action.dossier).is_empty():
				catalog.create_folder(action.dossier.get_base_dir(), action.dossier.get_file())
			return {"ok": catalog.set_old(action.dossier, action.get("valeur", "oui")), "erreur": catalog.last_error}
		"dossier_ranger":
			# « Renommer ou ranger » un vrai dossier : son nouveau nom, et le dossier au-dessus.
			if not tree:
				return {"ok": false, "erreur": "inconnu de cette version"}
			var now: String = catalog.arrange_folder(action.dossier, action.nom, action.get("dans", ""))
			return {"ok": not now.is_empty(), "adresse": now, "erreur": catalog.last_error}
		"proteges":
			# Ce que cette version croit protégé, monde par monde : {identifiant: vrai ou faux}.
			var all := {}
			for item: Dictionary in catalog.worlds if tree else []:
				all[item.id] = catalog.guarded(item.id)
			return {"ok": tree, "proteges": all, "erreur": "" if tree else "inconnu de cette version"}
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
	if not _safe(world.dossier):
		return _refused(world.dossier)
	var from: RefCounted = world.catalogue
	match str(action.faire):
		"jouer":
			return _play(world, int(action.get("marque", 1)))
		"renommer":
			return {"ok": from.rename_world(world.id, action.nom), "erreur": from.last_error, "dossier": from.world_folder(world.id)}
		"supprimer":
			return {"ok": from.delete_world(world.id, true) if action.get("garder_copies", false) else from.delete_world(world.id), "erreur": from.last_error}
		"jeter":
			# À la Poubelle (0.1.3.6, #444).
			if not from.has_method("trash_world"):
				return {"ok": false, "erreur": "inconnu de cette version"}
			return {"ok": from.trash_world(world.id, action.get("garder_copies", false)), "erreur": from.last_error, "id": world.id}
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
			entry.statistiques = Metadata.read_stats(entry.dossier) if _has(Metadata, "read_stats") else {}
			lines.append(entry)
		result.listes[list] = {"mondes": lines, "avis": str(from.get("load_notice")) if from.get("load_notice") != null else "", "illisible": from.load_error, "repare": from.repair_note, "lignes_illisibles": from.get("unreadable_worlds")}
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
	if action.dossier.is_empty() or not _safe(ProjectSettings.globalize_path(folder)):
		return _refused(folder)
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
	var stats: Dictionary = Metadata.opened(folder) if _has(Metadata, "opened") else {}
	var player: Dictionary = Store.read_json(folder.path_join(Store.PLAYER_FILE), Store.valid_player)
	var objects: Dictionary = Store.read_json(folder.path_join(Store.OBJECTS_FILE), func(read: Dictionary) -> bool: return read.get("format") == 1.0 and read.get("cailloux_casses", []) is Array)
	var before: Variant = player.data.position[0] if player.has("data") else null
	var ok: bool = Store.write_json(folder.path_join(Store.PLAYER_FILE), {"format": Store.FORMAT, "position": [float(mark), 20.0, 0.0], "regard_horizontal": 0.0, "regard_vertical": 0.0, "vie": 20, "heure": 600.0, "jour": mark})
	stats.temps_de_jeu = float(stats.get("temps_de_jeu", 0.0)) + 60.0
	if _has(Metadata, "write_stats"):
		ok = Metadata.write_stats(folder, stats) and ok
	var kept: Dictionary = objects.get("data", {"format": 1})
	kept.cailloux_casses = kept.get("cailloux_casses", []) + ["essai-%s-%d" % [_version(), mark]]
	ok = Store.write_json(folder.path_join(Store.OBJECTS_FILE), kept) and ok
	var zones := _script("world_zones.gd")
	var zone := Vector3i(mark % 40, 0, 0)
	if _has(zones, "write_zone"):
		ok = zones.write_zone(folder.path_join(zones.zone_file(zone)), zones.zone_data(zone, [[zone.x * 8, 1, 1, 1]], [])) and ok
	return {"ok": ok, "dossier_present": there, "position_avant": before, "ouvertures": stats.get("ouvertures"), "marques": kept.cailloux_casses, "erreur": str(player.get("error", "")) + str(objects.get("error", ""))}

# Les mondes des « Anciennes versions du jeu » (0.1.3.11, #492 : old_worlds.gd, trash_bin.gd). Seule la Poubelle, elle, existe depuis la 0.1.3.6.
func _old_worlds(action: Dictionary) -> Dictionary:
	var bin := _script("trash_bin.gd")
	var old := _script("old_worlds.gd")
	if bin == null:
		return {"ok": false, "erreur": "inconnu de cette version"}
	bin.clock = int(action.get("jours", 0)) * 86400
	if old != null:
		_only_this_box(old, str(Instances.common).get_base_dir().get_base_dir().get_base_dir())
	var name := str(action.get("monde", ""))
	match str(action.faire):
		"vieux_liste":
			return {"ok": old != null, "mondes": old.list().map(func(world: Dictionary) -> Dictionary: return world.merged({"pourquoi": old.why_not(world)}))}
		"vieux_supprimer":
			var found: Array = old.list().filter(func(world: Dictionary) -> bool: return world.name == name)
			var why: String = old.remove(found[0]) if found.size() == 1 else "monde introuvable"
			return {"ok": why.is_empty(), "erreur": why}
		"vieux_poubelle":
			return {"ok": true, "choses": bin.items(), "erreur": bin.last_error}
		"vieux_remettre":
			# monde : ce que montre la Poubelle de cette version.
			var there: Array = bin.items().filter(func(item: Dictionary) -> bool: return item.name == name)
			var back: String = bin.restore(there[0].id) if there.size() == 1 else ""
			return {"ok": not back.is_empty(), "rendu": back, "erreur": bin.last_error if there.size() == 1 else "pas dans la Poubelle"}
		"vieux_page":
			# La vraie page Poubelle de cette version : les boutons que le joueur a, ligne par ligne.
			var page: Control = _script("trash_page.gd").new()
			root.add_child(page)
			page.open()
			var lines := []
			for row: Dictionary in page.rows.values():
				lines.append({"nom": row.item.name, "remettre": row.get("restore") != null, "effacer": row.get("erase") != null})
			page.free()
			return {"ok": true, "lignes": lines}
		"vieux_vider":
			return {"ok": bin.erase_all(), "erreur": bin.last_error}
		"vieux_ouverture":
			bin.tidy()
			return {"ok": true, "erreur": bin.last_error}
	return {"ok": false, "erreur": "action inconnue : %s" % action.faire}

# « Réparer » (0.1.3.6, #450) : regarder ne change rien, même pas une date (« touches » : ce qui a bougé quand même) ; réparer, puis regarder encore (« reste »).
func _repair(now: bool) -> Dictionary:
	var script := _script("repair.gd")
	if script == null:
		return {"ok": false, "erreur": "inconnu de cette version"}
	var place := data if Instances == null or not Instances.on() else str(Instances.common)
	place = place.get_base_dir()
	_only_this_box(script, place.get_base_dir().get_base_dir())
	# Les dates sont à la seconde près.
	OS.delay_msec(1100)
	var before := {}
	_dates(place, before)
	var found: Array = script.look()
	var after := {}
	_dates(place, after)
	var touched := (before.keys() + after.keys()).filter(func(path: String) -> bool: return before.get(path) != after.get(path))
	var once := {}
	for path: String in touched:
		once[path.trim_prefix(place + "/")] = true
	var result := {"ok": true, "vu": found, "touches": once.keys(), "erreur": str(script.get("last_error"))}
	if now:
		result.fait = script.fix(found, func(_a: Variant = null, _b: Variant = null, _c: Variant = null) -> void: pass)
		result.reste = script.look()
	return result

# « Réparer » cherche « orbmeka » parmi tous les programmes de Windows. Celui d'une autre boîte, d'un autre essai ou du joueur n'est pas sur ce PC-ci : seulement ceux lancés
# depuis cette boîte (vu le 27.12 : le bureau essayé à côté faisait répondre « Une autre fenêtre d'OrbMeka est ouverte »). Les noms et les heures restent ceux de Windows.
func _only_this_box(script: GDScript, box: String) -> void:
	var output := []
	OS.execute("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command",
		"Get-Process | ForEach-Object { $t = 0; try { $t = ([DateTimeOffset]$_.StartTime).ToUnixTimeSeconds() } catch {}; '{0}|{1}|{2}|{3}' -f $_.Id, $t, $_.ProcessName, $_.Path }"], output)
	var names := {}
	var starts := {}
	for line in "".join(output).split("\n", false):
		var parts := line.strip_edges().split("|")
		if parts.size() != 4:
			continue
		var name := parts[2].to_lower() + ".exe"
		if name.contains("orbmeka") and not (parts[3].replace("\\", "/").to_lower() + "/").begins_with(box.to_lower() + "/"):
			continue
		names[int(parts[0])] = name
		starts[int(parts[0])] = float(parts[1])
	if names.is_empty():
		printerr("ARRET : Windows ne dit pas quels programmes sont ouverts.")
	script.set("running", func() -> Dictionary: return names)
	if "started" in script:
		script.set("started", func(id: int) -> float: return starts.get(id, 0.0))

# {adresse: [date, empreinte]} de tout ce qui est là, liens de Windows jamais suivis ; un dossier : seulement sa présence.
func _dates(folder: String, result: Dictionary) -> void:
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	dir.include_hidden = true
	for name in dir.get_files():
		var path := folder.path_join(name)
		# Les journaux de ce programme-ci s'écrivent tout seuls.
		if not path.contains("/OrbMeka/logs/"):
			result[path] = [FileAccess.get_modified_time(path), FileAccess.get_md5(path)]
	for name in dir.get_directories():
		if not dir.is_link(name) and not name in ["shader_cache", "vulkan"]:
			result[folder.path_join(name)] = []
			_dates(folder.path_join(name), result)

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
		"instances_tout":
			# Tout ce que ce launcher voit : ses lignes (dossiers compris), où ranger, d'où copier des réglages.
			return {"ok": true, "lignes": Instances.scan(), "dossiers": Instances.folders(), "reglages": Instances.settings_sources(), "dans_la_version": Instances.with_version(action.version),
				"choisie": Instances.chosen, "ici": Instances.here, "donnees": OS.get_user_data_dir()}
		"instance_dossier":
			var folder: String = Instances.create_folder(str(action.get("dans", "")), action.nom)
			return {"ok": not folder.is_empty(), "chemin": folder, "erreur": Instances.last_error}
		"instance_ranger":
			# « Renommer ou ranger » (launcher_instances.gd : edit) : le nom et la place d'un coup.
			var there: String = Instances.arrange(path, action.nom, action.get("dans", ""))
			return {"ok": not there.is_empty(), "chemin": there, "nom": Instances.name_of(there), "version": Instances.version_of(there), "erreur": Instances.last_error}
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
		"instance_jeter":
			return {"ok": Instances.trash(path), "erreur": Instances.last_error}
		"instance_recevoir":
			# Copier un monde du jeu principal (ou d'une autre instance : « depuis ») dans celle-ci.
			var from: String = Instances.index_of(str(action.get("depuis", "")))
			var found: Array = Copies.worlds_of(from).filter(func(each: Dictionary) -> bool: return each.name == action.monde or each.id == action.monde)
			if found.is_empty():
				return {"ok": false, "erreur": "monde introuvable : %s" % action.monde}
			var there: String = Copies.send(from, found[0].id, Instances.index_of(path), Instances.version_of(path))
			return {"ok": not there.is_empty(), "nom": there, "erreur": Copies.last_error}
	return {"ok": false, "erreur": "action inconnue : %s" % name}

# --- L'écran de départ, le vrai (0.1.3.1 et plus ; pages Launcher et Instances : 0.1.3.3 et plus), sans fenêtre, sans Internet et sans images (0.1.3.5, #445) ---

const CALM_FRAMES := 12
const LONGEST_MS := 60000

# Il se refait en entier quand on entre dans une instance (start_screen.gd : _restart) : toujours celui de maintenant.
func _screen() -> Node:
	var script := _script("start_screen.gd")
	for each in root.get_children():
		if script != null and each.get_script() == script and not each.is_queued_for_deletion():
			return each
	return null

# « Jouer » ou « Mondes » est accepté : le jeu se charge (ici, il n'y a rien à charger).
func _game_wanted() -> bool:
	return _screen() != null and not str(_screen().wanted).is_empty()

# Plus aucun travail en route (fils du launcher, comptage des mondes), plusieurs images de suite.
func _calm() -> bool:
	var start := Time.get_ticks_msec()
	var quiet := 0
	while quiet < CALM_FRAMES:
		if Time.get_ticks_msec() - start > LONGEST_MS:
			return false
		await process_frame
		var screen := _screen()
		var page: Control = screen.launcher_page if screen != null else null
		var list: Control = screen.get("instances_page") if screen != null else null
		var working: bool = screen == null or (page != null and (page.thread != null or page.get("moving") == true)) or (list != null and list.get("_counter") != null and list._counter.is_alive())
		# Les pages de la 0.1.3.6 (Poubelle, Réparer) : tout fil encore en route.
		working = working or _pages().any(_has_thread)
		quiet = 0 if working else quiet + 1
	return true

func _pages() -> Array:
	var screen := _screen()
	var more: Variant = screen.get("option_pages") if screen != null else null
	return [screen, screen.get("trash_page")].filter(func(page: Variant) -> bool: return page is Node) + (more.values() if more is Dictionary else []) if screen != null else []

func _has_thread(page: Node) -> bool:
	return page.get_property_list().any(func(each: Dictionary) -> bool:
		if not each.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			return false
		var value: Variant = page.get(each.name)
		return value is Thread and value.is_alive())

# Le premier bouton visible dont le texte, le nom d'accessibilité ou un texte posé dessus commence ainsi (les gros boutons avec image, 0.1.3.6).
func _press(inside: Node, words: String) -> bool:
	for button: Button in inside.find_children("*", "Button", true, false):
		if not button.is_visible_in_tree() or button.disabled:
			continue
		var said := [button.text, button.accessibility_name] + button.find_children("*", "", true, false).filter(func(node: Node) -> bool: return node is Label or node is RichTextLabel).map(func(node: Node) -> String: return node.text)
		if said.any(func(each: String) -> bool: return each.begins_with(words)):
			if button.toggle_mode:
				button.button_pressed = not button.button_pressed
			button.pressed.emit()
			return true
	return false

# Ce qu'une page montre : ses textes et ses boutons, pour dire quelle question reste sans réponse.
func _words(inside: Node) -> Array:
	return inside.find_children("*", "", true, false).filter(func(node: Node) -> bool: return (node is Label or node is RichTextLabel or node is Button) and node.is_visible_in_tree() and not node.text.is_empty()).map(func(node: Node) -> String: return node.text)

func _on_screen(action: Dictionary) -> Dictionary:
	var script := _script("start_screen.gd")
	if script == null:
		return {"ok": false, "erreur": "pas d'écran de départ dans cette version"}
	if _screen() == null:
		node_added.connect(_guard_page)
		var made: Node = script.new()
		made.online = false
		root.add_child(made)
		if not await _calm():
			return {"ok": false, "erreur": "l'écran de départ travaille encore"}
	var screen := _screen()
	var result := {"ok": true, "erreur": ""}
	match str(action.faire):
		"ecran_ouvrir":
			# Une nouvelle version ouverte d'un double-clic : le zip se fait avant que « Mon jeu » y passe (0.1.3.8, #482), et le joueur continue.
			if _question() != null and _words(_question()).has(SAVED):
				if not _press(_question(), "Continuer") or not await _calm():
					return {"ok": false, "erreur": "« Continuer » ne marche pas après la sauvegarde"}
				screen = _screen()
				result.sauvegarde = true
		"ecran_cliquer":
			# Un panneau du bureau : « play », « launcher », « instances ».
			screen.choose(action.quoi)
		"ecran_demander":
			# Un bouton de la page Launcher : « worlds », « settings ».
			screen.ask(action.quoi)
		"ecran_repondre":
			# Un bouton de la question à l'écran, ou de la page : le début de son texte ; plusieurs, l'un après l'autre. s_il_faut : rien, si rien n'est demandé.
			if action.get("s_il_faut", false) and _question() == null:
				action.mots = []
			for words: String in action.mots if action.mots is Array else [action.mots]:
				var asked: Control = _question()
				if not (asked != null and _press(asked, words)) and not _press(_screen().root, words):
					return {"ok": false, "erreur": "pas de bouton « %s » : %s" % [words, _words(asked if asked != null else _screen().root)]}
				if not await _calm():
					return {"ok": false, "erreur": "l'écran de départ travaille encore"}
		"ecran_anciens_mondes":
			# « Reprendre mes anciens mondes », dans Mes mondes (0.1.3.6, #448).
			if not screen.has_method("take_old_worlds"):
				return {"ok": false, "erreur": "inconnu de cette version"}
			screen.take_old_worlds()
		"ecran_entrer":
			if _is_door(screen):
				return NOT_HERE
			# La porte, sur la ligne de l'instance ("" : le jeu principal).
			screen.choose("instances")
			if not await _calm() or not screen.instances_page.rows.has(action.instance):
				return {"ok": false, "erreur": "pas de ligne pour cette instance"}
			# « Tu es ici » : la dernière instance ouverte est déjà celle-là, sa ligne n'a pas de porte.
			if screen.instances_page.rows[action.instance].has("enter"):
				screen.instances_page.rows[action.instance].enter.pressed.emit()
			await process_frame
		"ecran_version":
			if _is_door(screen):
				return NOT_HERE
			result = await _change_on_screen(action)
		"ecran_jouer":
			if _is_door(screen):
				return NOT_HERE
			# « Jouer » la version de ce programme, depuis la page Launcher.
			result.questions = await _play_on_screen(action.version)
		"ecran_lancer":
			if _is_door(screen):
				return NOT_HERE
			result = await _launch_on_screen(action)
	if not await _calm():
		return {"ok": false, "erreur": "l'écran de départ travaille encore"}
	data = OS.get_user_data_dir().replace("\\", "/")
	if not _safe(data):
		printerr("ARRET : données hors des essais : ", data)
		quit(3)
		return {"ok": false, "erreur": "hors des essais"}
	result.merge(_seen())
	return result

# Le jeu sur Windows, à partir de la 0.1.3.9 : une porte, sans panneaux ni launcher. Ces actions-là sont pour OrbMeka Bureau (banc.py : AU_BUREAU).
const NOT_HERE := {"ok": false, "erreur": "le jeu n'a plus de launcher : demander à OrbMeka Bureau"}

func _is_door(screen: Node) -> bool:
	return screen.get("_door") == true

func _seen() -> Dictionary:
	var screen := _screen()
	var page: Control = screen.launcher_page
	var list: Control = screen.get("instances_page")
	var seen := {"page": screen.page, "voulu": screen.wanted, "dit": page.status.text if page != null else "", "mondes_pris": page.worlds_taken() if page != null else false, "donnees": data}
	if Instances != null:
		seen.merge({"choisie": Instances.chosen, "ici": Instances.here})
	var asked := _question()
	seen.question = _words(asked) if asked != null else []
	if list != null:
		seen.dit_instances = list.status.text
		seen.lignes = {}
		for path: String in list.rows:
			seen.lignes[path] = list.rows[path].row.accessibility_name
	return seen

# Celle qui est à l'écran, sur la page Launcher ou Instances ; null : aucune.
func _question() -> Control:
	var screen := _screen()
	var list: Control = screen.get("instances_page")
	# « phrase » (0.1.3.9) : pourquoi le jeu ne s'ouvre pas, par-dessus tout.
	for each: Variant in [screen.get("phrase"), screen.launcher_page.get("worlds") if screen.launcher_page != null else null, list.get("questions") if list != null else null]:
		if each is Control and each.is_visible_in_tree():
			return each
	return null

# « Changer de version » d'une ligne, puis le choix sur la page Launcher, puis « Passer à la … » si ce launcher pose la question.
func _change_on_screen(action: Dictionary) -> Dictionary:
	_screen().choose("instances")
	if not await _calm() or not _screen().instances_page.rows.has(action.instance):
		return {"ok": false, "erreur": "pas de ligne pour cette instance"}
	var screen := _screen()
	var before: Dictionary = Instances._read(str(action.instance).path_join(Instances.NOTE))
	screen.instances_page.rows[action.instance].version.pressed.emit()
	if not await _calm() or screen.launcher_page.picking.is_empty():
		return {"ok": false, "erreur": "la page n'attend pas de version : " + screen.instances_page.status.text}
	screen.launcher_page.play_version(action.version)
	var asked := false
	# Celle où l'on est : elle change de version, donc l'écran entier est refait dans d'autres données.
	if await _calm() and _screen().instances_page != null:
		asked = _press(_screen().instances_page.questions, "Passer à la")
	if not await _calm():
		return {"ok": false, "erreur": "encore en train de changer de version"}
	# Son dossier a pu changer de nom : la même, à sa date de création et à son signe d'essai.
	var found: Array = Instances.scan().filter(func(entry: Dictionary) -> bool:
		var note: Dictionary = Instances._read(entry.path.path_join(Instances.NOTE))
		return not entry.folder and note.get("creation") == before.get("creation") and note.get("essai") == before.get("essai"))
	if found.size() != 1:
		return {"ok": false, "erreur": "%d instances à sa place" % found.size()}
	var now: String = found[0].path
	return {"ok": found[0].version == action.version, "question": asked, "chemin": now, "nom": found[0].name, "maison": Instances.home_of(now), "commun": Instances.common, "erreur": _screen().instances_page.status.text if _screen().instances_page != null else ""}

# Ce que le joueur répond pour jouer quand même.
const ANSWERS := ["Jouer ici quand même", "Passer à la", "Jouer à la", "Tout garder et jouer", "Jouer sans tout sauvegarder", "OrbMeka sauvegarde tout avant", "L'endroit proposé"]
# Le zip d'avant une version risquée (0.1.3.8, #482) : fait pour de vrai, dans la boîte de l'essai ; « Jouer » ensuite. Raté : l'essai s'arrête là, et le montre.
const SAVED := "Tout est sauvegardé"
# Au retour d'une autre version, une question par monde : elle passe avant le lancement, il faut ensuite redemander à jouer.
const KEEP := "Garder ce que je viens de jouer"

# « Jouer » une version sur la page Launcher, et les questions de ce launcher. L'écran peut se refaire en route.
func _play_on_screen(version: String) -> Array:
	_screen().choose("launcher")
	await _calm()
	var zip := _script("zip_backup.gd")
	if zip != null:
		var user := str(Instances.common).get_base_dir().get_base_dir().get_base_dir().path_join("Utilisateur")
		if _safe(user):
			DirAccess.make_dir_recursive_absolute(user)
			zip.home = user
	_screen().launcher_page.play_version(version)
	var asked := []
	var again := false
	while await _calm() and _screen().launcher_page != null and _screen().launcher_page.child == -1 and asked.size() < 40:
		if _press(_screen().launcher_page.worlds, KEEP):
			asked.append(KEEP)
			again = true
			continue
		if _question() != null and _words(_question()).has(SAVED) and _press(_question(), "Jouer"):
			asked.append(SAVED)
			continue
		var found := ANSWERS.filter(func(words: String) -> bool: return _press(_screen().launcher_page.worlds, words))
		if found.is_empty():
			if not again or not str(_screen().wanted).is_empty():
				break
			again = false
			_screen().launcher_page.play_version(version)
		asked.append_array(found)
	return asked

# Rien ne se lance sans les options du moteur (sans fenêtre, et le code de cette version) : chaque page Launcher les reçoit dès qu'elle existe.
var _engine := []

# Jamais Internet : une version publiée que le banc n'a pas posée ne se télécharge pas (vu le 27.12 : la 0.1.3.8, à peine publiée, prise sur GitHub à la place du dépôt).
const OFFLINE := """extends "%s"
func install(version: String) -> bool:
	return install_with(version, func(_version: String, _path: String) -> bool:
		error = "Pas d'Internet dans cet essai."
		return false)
"""
var _offline: GDScript

func _guard_page(node: Node) -> void:
	if node.get_script() != null and node.get_script() == _script("launcher_page.gd"):
		if _offline == null:
			_offline = GDScript.new()
			_offline.source_code = OFFLINE % _script("launcher.gd").resource_path
			_offline.reload()
		if node.launcher.get_script() != _offline:
			node.launcher = _offline.new()
		node.run_version = func(version: String) -> int: return Instances.launch(version, _engine) if Instances != null and not _engine.is_empty() else -1

# Le vrai launcher lance une version pour de vrai (Instances.launch, note du retour, numéro du programme), attend qu'elle se ferme, puis relit les mondes.
# Seules les options du moteur s'ajoutent (« engine », prévu pour ça).
# note : le nom que prend la note du retour pendant la partie (la correction de la 0.1.3.5, avant qu'elle ne soit écrite).
func _launch_on_screen(action: Dictionary) -> Dictionary:
	_engine = ["--headless", "--log-file", action.journal, "--path", action.code, "--script", get_script().resource_path, "--", action.demande]
	if _screen().launcher_page != null:
		_guard_page(_screen().launcher_page)
	if _script("launcher.gd").executable(action.version).is_empty():
		return {"ok": false, "erreur": "cette version n'est pas installée ici"}
	var asked := await _play_on_screen(action.version)
	var page: Control = _screen().launcher_page
	if page == null or page.child == -1:
		return {"ok": false, "erreur": "rien n'a été lancé ; répondu %s ; à l'écran %s" % [asked, _words(page.worlds) if page != null else []]}
	var folder := ProjectSettings.globalize_path(page.Launcher.notes_folder())
	if not _safe(folder):
		return _refused(folder)
	if not str(action.get("note", "")).is_empty() and FileAccess.file_exists(folder.path_join("retour.json")):
		DirAccess.rename_absolute(folder.path_join("retour.json"), folder.path_join(action.note))
	var notes := ["retour.json", "retour-en-cours.json", "partie-en-cours.json"].filter(func(name: String) -> bool: return FileAccess.file_exists(folder.path_join(name)))
	var note := folder.path_join(notes[0]) if notes.size() == 1 else ""
	var read_note := func() -> String: return FileAccess.get_file_as_string(note) if FileAccess.file_exists(note) else ""
	var result := {"ok": true, "questions": asked, "programme": page.child, "notes": notes, "note_ecrite": read_note.call(), "erreur": ""}
	# La note juste après la fermeture, avant que ce launcher ne la relise.
	page.still_running = func(pid: int) -> bool:
		var on := OS.is_process_running(pid)
		if not on:
			result.note_a_la_fin = read_note.call()
		return on
	var start := Time.get_ticks_msec()
	# gardien : le bureau se ferme dès que le jeu a pris sa place, et son gardien, un vrai programme, attend la fin de la partie (start_screen.gd : _played).
	var closed := [false]
	if action.has("gardien"):
		_screen().close_program = func() -> void: closed[0] = true
		# Sous son vrai nom : d'autres versions cherchent « orbmeka » parmi les programmes ouverts.
		_script("desk_guard.gd").program = action.gardien
		_script("desk_guard.gd").engine = ["--log-file", action.journal + ".gardien", "--path", ProjectSettings.globalize_path("res://"), "--script", get_script().resource_path]
	while page.child != -1:
		if closed[0]:
			result.ferme = true
			return result
		if Time.get_ticks_msec() - start > LONGEST_MS:
			# Seulement le programme lancé ici.
			OS.kill(page.child)
			return {"ok": false, "erreur": "la version lancée ne se ferme pas"}
		await process_frame
	await _calm()
	result.choix = page.copies().pending().size()
	return result
