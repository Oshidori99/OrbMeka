extends SceneTree
# 0.1.3.4 (#441) : une instance qui change de version du jeu : ses mondes passent des trois listes à de vrais dossiers, et l'inverse
# (scripts/world/world_layout.gd). Aucun monde ne doit être perdu, caché, recréé vide, doublé ou mal rangé, même coupé à n'importe quelle étape.
# Tout se passe dans un faux dossier de données (res://.godot/essais/, jamais user://). Les anciennes versions du jeu : les vraies classes des trois
# listes (world_catalog.gd et world_shelves.gd), le même code que la 0.1.3.3.
# Une seule partie : … --script res://tests/rangement_mondes_test.gd -- _stay ; « _measure » : 84 mondes au lieu de 6.
# La coupure à chaque étape : tests/rangement_coupures_test.gd, qui se sert des outils d'ici.
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Shelves = preload("res://scripts/world/world_shelves.gd")
const Tree_ = preload("res://scripts/world/world_tree.gd")
const Layout = preload("res://scripts/world/world_layout.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Copies = preload("res://scripts/world/world_copies.gd")
const Metadata = preload("res://scripts/world/world_metadata.gd")
const Store = preload("res://scripts/world/world_store.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Essais = preload("res://tools/essais.gd")
# Un dossier par programme : le même test peut tourner deux fois en même temps.
static var PLACE := "rangement-mondes-%d" % OS.get_process_id()
const STARTED := "debut.txt"
const NEW := "0.1.3.4"
const OLD := "0.1.3.3"
var failures := 0
var checks := 0
var place := ""
# Le dossier de données de l'instance d'essai.
var data := ""
# Les mondes fabriqués : {nom: identifiant}, et leurs fichiers au départ {identifiant: {chemin: octets}} (monde.json et copies à part).
var ids := {}
var files := {}

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)
	else:
		print("PASS: " + label)

# Rien dans la liste des problèmes ; sinon, ils sont écrits.
func clean(problems: Array, label: String) -> void:
	check(problems.is_empty(), label if problems.is_empty() else "%s : %s%s" % [label, " | ".join(problems.slice(0, 6)), " (et %d autres)" % (problems.size() - 6) if problems.size() > 6 else ""])

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var real_root: String = Launcher.root
	var real_version := Metadata.game_version()
	var wanted := OS.get_cmdline_user_args()
	_forget_old()
	for part: Callable in _parts():
		if wanted.is_empty() or wanted == PackedStringArray(["tout"]) or part.get_method() in wanted:
			_fresh()
			print("--- ", part.get_method())
			var start := Time.get_ticks_msec()
			part.call()
			print("    %d ms" % (Time.get_ticks_msec() - start))
	Launcher.root = real_root
	_play_as(real_version)
	Essais.effacer(PLACE)
	# Le cœur recopié par rangement_coupures_test.gd.
	Essais.effacer(PLACE + "-code")
	check(not DirAccess.dir_exists_absolute(place) and not DirAccess.dir_exists_absolute(place + "-code"), "nothing is left behind")
	print("RESULT: %d world layout checks, %d failures" % [checks, failures])
	quit(mini(failures, 100))

func _parts() -> Array:
	return [_forward, _back, _trips, _stay, _auto_secure, _names_and_places, _strange_lines, _unreadable, _held_lists, _only_root, _newer_worlds, _twins, _inside, _names_stay, _old_launcher, _old_versions, _locked, _together, _no_copy_possible, _copies_name, _copies_joined, _main_game, _measure]

# Les dossiers d'un essai arrêté brutalement, il y a plus d'une heure.
func _forget_old() -> void:
	for name in _names(Essais.ROOT):
		var started := FileAccess.get_modified_time(Essais.ROOT.path_join(name).path_join(STARTED))
		if name.begins_with("rangement-mondes-") and started > 0 and Time.get_unix_time_from_system() - started > 3600.0:
			Essais.effacer(name)

# --- Outils ---

func _fresh() -> void:
	place = Essais.dossier(PLACE)
	_write(place.path_join(STARTED), "")
	data = place.path_join("Instance - essai")
	Launcher.root = place.path_join("launcher")
	Folders.during = ""
	Folders.forget_copies(data)
	ids = {}
	files = {}
	_version(OLD)

func _play_as(version: String) -> void:
	ProjectSettings.set_setting("application/config/version", version)

# La version du jeu de cette instance, comme le launcher la note.
func _version(version: String, folder := data) -> void:
	_write(folder.path_join(Folders.INSTANCE), JSON.stringify({"version": version, "rangement": 1}))
	_play_as(version)

func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func _read(path: String) -> Dictionary:
	return Folders.read(path)

func _names(folder: String) -> Array:
	return Folders.names_in(folder)

# Les trois listes, comme une version du jeu avant la 0.1.3.4 qui vient de démarrer. shelves : false avant la 0.0.6.
func _old(folder := data) -> Shelves:
	return Shelves.new(Catalog.new(folder.path_join("worlds.json"), folder.path_join("mondes")))

func _tree(folder := data) -> Tree_:
	return Tree_.new(folder.path_join("worlds.json"))

func _generation(version: int) -> Dictionary:
	return Generation.normalized({"version": version})

# Un monde déjà joué, tous ses fichiers différents de ceux des autres.
func _world(shelves: Shelves, name: String, list := "default", sub := "", generation := Generation.defaults()) -> String:
	var catalog: Catalog = shelves.catalogs[list]
	var item := catalog.create_world(name, "42", Catalog.MODE_DEFAULT, false, generation)
	_play(catalog.world_folder(item.id), "début de " + name)
	if not sub.is_empty():
		if not sub in shelves.folders[list]:
			shelves.create_folder(list, sub)
		shelves.put_in_folder(item.id, sub)
	ids[name] = item.id
	files[item.id] = _files(catalog.world_folder(item.id))
	return item.id

func _play(folder: String, words: String) -> void:
	_write(folder.path_join("joueur.json"), JSON.stringify({"position": [1, 2, 3], "note": words}))
	_write(folder.path_join("objets.json"), JSON.stringify({"objets": words}))
	_write(folder.path_join("zones/zone_0_0_0.bin"), words)

# Tous les fichiers d'un monde : chemin → octets. monde.json et ses copies à part.
func _files(folder: String, inside := "") -> Dictionary:
	var result := {}
	for name in Folders.names_in(folder.path_join(inside), true):
		if not (inside.is_empty() and name.begins_with(Store.BASE_FILE)):
			result[inside.path_join(name)] = FileAccess.get_file_as_bytes(folder.path_join(inside).path_join(name))
	for name in Folders.names_in(folder.path_join(inside)):
		if not (inside.is_empty() and name == Copies.FOLDER):
			result.merge(_files(folder, inside.path_join(name)))
	return result

# Tout un dossier de données, octet par octet (dossiers vides compris).
func _everything(folder: String, inside := "") -> Dictionary:
	var result := {}
	for name in Folders.names_in(folder.path_join(inside), true):
		result[inside.path_join(name)] = FileAccess.get_file_as_bytes(folder.path_join(inside).path_join(name))
	for name in Folders.names_in(folder.path_join(inside)):
		result[inside.path_join(name) + "/"] = true
		result.merge(_everything(folder, inside.path_join(name)))
	return result

func _copy_all(from: String, to: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(to))
	for name in Folders.names_in(from, true):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(from.path_join(name)), ProjectSettings.globalize_path(to.path_join(name)))
	for name in Folders.names_in(from):
		_copy_all(from.path_join(name), to.path_join(name))

# Où est chaque monde sur le disque, quoi que disent les listes : {identifiant: [adresses dans le dossier de données]}. Les copies n'en sont pas.
func _on_disk(folder := data, inside := "") -> Dictionary:
	var result := {}
	for name in _names(folder.path_join(inside)):
		var path := inside.path_join(name)
		# « .en-cours » : une copie coupée au milieu, refaite la fois suivante.
		if path in [Folders.COPIES, Folders.OLD_COPIES] or name.begins_with(".") or FileAccess.file_exists(folder.path_join(path).path_join(Copies.NOTE)):
			continue
		var id := str(_read(folder.path_join(path).path_join(Store.BASE_FILE)).get("id", ""))
		if not id.is_empty():
			result[id] = result.get(id, []) + [path]
		var more := _on_disk(folder, path)
		for each: String in more:
			result[each] = result.get(each, []) + more[each]
	return result

func _name_of(id: String) -> String:
	return str(ids.find_key(id)) if ids.find_key(id) != null else id

# Chaque monde fabriqué est sur le disque une seule fois, tous ses fichiers intacts.
func _whole(folder := data) -> Array:
	var problems := []
	var found := _on_disk(folder)
	for id: String in files:
		var paths: Array = found.get(id, [])
		if paths.size() != 1:
			problems.append("%s : %s" % [_name_of(id), "disparu" if paths.is_empty() else "%d fois %s" % [paths.size(), paths]])
		elif _files(folder.path_join(paths[0])) != files[id]:
			problems.append("%s : fichiers changés (%s)" % [_name_of(id), paths[0]])
	return problems

# Les lignes d'une liste qui nomment un dossier absent : une ancienne version du jeu y recréerait un monde vide. except : introuvables depuis le début.
func _ghosts(folder := data, except := []) -> Array:
	var problems := []
	for list: String in ["default", "secure", "versions"]:
		var where: Dictionary = Copies.places(folder.path_join("worlds.json"))[list]
		var rows: Variant = _read(where.index).get("worlds")
		for row: Variant in rows if rows is Array else []:
			if row is Dictionary and not str(row.get("id", "")) in except and not DirAccess.dir_exists_absolute(where.root.path_join(str(row.get("folder", row.get("id", ""))))):
				problems.append("%s (%s)" % [str(row.get("name", "?")), list])
	return problems

# Ce qu'une ancienne version du jeu montre : {nom: « liste/sous-dossier »}. Avant la 0.0.6 : seulement worlds.json.
func _seen(version: String, folder := data) -> Dictionary:
	var result := {}
	if Launcher.older(version, "0.0.6"):
		for item: Dictionary in Catalog.new(folder.path_join("worlds.json"), folder.path_join("mondes")).worlds:
			result[item.name] = "default/"
		return result
	var shelves := _old(folder)
	for list: String in Shelves.LISTS:
		for item: Dictionary in shelves.catalogs[list].worlds:
			result[item.name] = result.get(item.name, "") + list + "/" + shelves.folder_of(item.id)
	return result

# Ce que montre une instance en 0.1.3.4 : {nom: dossier dans mondes/}.
func _placed(folder := data, tree := _tree(folder)) -> Dictionary:
	var result := {}
	for item: Dictionary in tree.worlds:
		result[item.name] = result.get(item.name, "") + tree.places[item.id]
	return result

# Ce qu'une instance en 0.1.3.4 montre sans pouvoir l'ouvrir : {nom: pourquoi} ; une ligne en double ou illisible s'y voit aussi.
func _blocked(tree: Tree_) -> Dictionary:
	var result := {}
	for each: Dictionary in tree.blocked:
		result[each.name] = result.get(each.name, "") + each.why
	for line: Variant in tree.unreadable_worlds:
		result["ligne " + str(line).left(60)] = "illisible"
	return result

func _differences(got: Dictionary, wanted: Dictionary) -> Array:
	var problems := []
	for key: Variant in wanted:
		if not got.has(key):
			problems.append("%s absent (attendu : « %s »)" % [key, wanted[key]])
		elif got[key] != wanted[key]:
			problems.append("%s : « %s » au lieu de « %s »" % [key, got[key], wanted[key]])
	for key: Variant in got:
		if not wanted.has(key):
			problems.append("%s en trop (« %s »)" % [key, got[key]])
	return problems

# La version du jeu change comme avec le launcher : ranger d'abord, noter la version ensuite.
func _change(version: String, folder := data) -> bool:
	var done := Layout.arrange(folder, version)
	if done:
		_version(version, folder)
	else:
		print("   arrange %s : %s" % [version, Layout.last_error])
	return done

func _edit(path: String, edit: Callable) -> void:
	var saved := _read(path)
	edit.call(saved)
	_write(path, JSON.stringify(saved, "\t"))

func _folder_of(name: String, folder := data) -> String:
	return folder.path_join(_on_disk(folder)[ids[name]][0])

# Une instance d'avant, avec un peu de tout.
func _build() -> void:
	var shelves := _old()
	_world(shelves, "Racine")
	_world(shelves, "Plage", "default", "Souvenirs: été")
	_world(shelves, "Exception", "default", "", _generation(30))
	shelves.exceptions.append(ids.Exception)
	shelves.create_folder("default", "Vide")
	_world(shelves, "Secret", "secure")
	_world(shelves, "Coffre", "secure", "Souvenirs: été")
	_world(shelves, "Vieux", "versions", "", _generation(30))
	_world(shelves, "Ancien", "versions", "Première", _generation(20))
	shelves.create_folder("versions", "Rien")
	# Copies de sécurité, dans le dossier de chaque monde comme en 0.1.3.3.
	for name: String in ["Racine", "Plage", "Vieux"]:
		var list := shelves.list_of(ids[name])
		Copies.make(shelves.catalogs[list].world_folder(ids[name]), shelves.world_of(ids[name]), "à la main")

const AFTER := {"Racine": "", "Plage": "Souvenirs_ été", "Exception": "", "Secret": "Sécurisés", "Coffre": "Sécurisés/Souvenirs_ été", "Vieux": "Versions sécurisées", "Ancien": "Versions sécurisées/Première"}
# Au retour, les protégés ne se voient pas.
const BACK := {"Racine": "default/", "Plage": "default/Souvenirs_ été", "Exception": "default/", "Vieux": "versions/", "Ancien": "versions/Première"}

# Un monde dont le dossier a disparu à la main : seule sa ligne reste.
func _lose(shelves: Shelves, name: String, list: String) -> void:
	_world(shelves, name, list)
	Store.delete_folder(shelves.catalogs[list].world_folder(ids[name]))
	files.erase(ids[name])

# --- Les parties ---

func _forward() -> void:
	_build()
	var shelves := _old()
	# Mondes supprimés dont les copies restent.
	for list: String in ["default", "versions"]:
		var name := "Supprimé " + list
		var id := _world(shelves, name, list)
		Copies.make(shelves.catalogs[list].world_folder(id), shelves.world_of(id), "avant")
		shelves.catalogs[list].delete_world(id, true)
		files.erase(id)
	# Un réglage que cette version ne connaît pas.
	_edit(data.path_join("mondes-versions.json"), func(saved: Dictionary) -> void:
		for line: Dictionary in saved.worlds:
			if line.name == "Vieux":
				line["reglage_futur"] = {"a": [1, 2.5]})
	var lines := {}
	for each: Dictionary in Copies.entries(data.path_join("worlds.json")):
		lines[each.item.id] = each.item
	check(not Layout.settled(data, NEW) and Layout.settled(data, OLD), "an instance of the game 0.1.3.3 still has to be arranged for 0.1.3.4, not for its own version")
	check(_change(NEW), "to real folders")
	clean(_whole(), "every world is there once, every byte the same")
	clean(_ghosts(), "no list line names a missing folder")
	clean(_differences(_placed(), AFTER), "each world is in the folder of its old list")
	check(Layout.settled(data, NEW), "then there is nothing left to do")
	var tree := _tree()
	check(tree.blocked.is_empty() and tree.load_notice.is_empty() and tree.unreadable_worlds.is_empty(), "nothing is blocked, no warning")
	check(["Vide", "Versions sécurisées/Rien", "Versions sécurisées/Première", "Souvenirs_ été", "Sécurisés/Souvenirs_ été"].all(func(path: String) -> bool: return not tree.folder_named(path).is_empty()), "the player's subfolders are real folders, even the empty ones")
	check(tree.main_folder() == "Versions sécurisées" and tree.guard_of("Sécurisés/Souvenirs_ été").get("from") == "Sécurisés", "« Versions sécurisées » is the main one, « Sécurisés » is protected")
	check(tree.stays == [ids.Exception] and tree.tidy_old(Shelves.is_old) == 0, "the exception stays where the player put it")
	for name: String in ["Racine", "Plage", "Vieux", "Coffre"]:
		var item: Dictionary = tree.find_world(ids[name])
		var line: Dictionary = lines[ids[name]].duplicate(true)
		line.erase("folder")
		# Les réglages absents de la ligne ont leur valeur par défaut, comme dans les listes.
		check(line.keys().all(func(key: String) -> bool: return Store.same_json([item.get(key)], [line[key]])), "%s keeps all its settings" % name)
	check(Store.same_json(tree.find_world(ids.Vieux).get("reglage_futur"), {"a": [1, 2.5]}), "an unknown setting too")
	for name: String in ["Racine", "Plage", "Vieux"]:
		var list := Copies.list(tree.world_folder(ids[name]))
		check(list.any(func(copy: Dictionary) -> bool: return copy.why == "à la main") and not DirAccess.dir_exists_absolute(tree.world_folder(ids[name]).path_join(Copies.FOLDER)), "%s keeps its copies, now apart" % name)
	var removed: Array = Shelves.of(tree).removed_in("default").map(func(each: Dictionary) -> String: return each.name)
	removed.sort()
	check(removed == ["Supprimé default", "Supprimé versions"], "deleted worlds can still be taken back from their copies %s" % [removed])
	check(["mondes-securises.json", "mondes-dossiers.json", "mondes-places.json"].all(func(name: String) -> bool: return not FileAccess.file_exists(data.path_join(name))) and not DirAccess.dir_exists_absolute(data.path_join("mondes-versions")) and not DirAccess.dir_exists_absolute(data.path_join("mondes-securises")), "the old lists and folders are gone")
	var names: Variant = _read(data.path_join("mondes-versions.json")).get("worlds")
	check(names is Array and names.size() == 5 and names.all(func(each: Variant) -> bool: return each is String), "the launcher 0.1.3.3 can still count the worlds in folders")
	var before := _everything(data)
	check(Layout.arrange(data, NEW) and _everything(data) == before, "arranging again changes nothing")

func _back() -> void:
	_build()
	_change(NEW)
	var before := _placed()
	var protected := _everything(data.path_join("mondes/Sécurisés"))
	check(not Layout.settled(data, OLD), "worlds in folders: not ready for the game 0.1.3.3")
	check(_change(OLD), "back to the three lists")
	clean(_ghosts(), "back: no list line names a missing folder")
	clean(_whole(), "back: every world is there once, every byte the same")
	check(Layout.settled(data, OLD) and not Layout.settled(data, NEW), "ready for 0.1.3.3, no longer for 0.1.3.4")
	check(_everything(data.path_join("mondes/Sécurisés")) == protected, "protected worlds did not move")
	clean(_differences(_seen(OLD), BACK), "the game 0.1.3.3 sees each world in its list and subfolder")
	var shelves := _old()
	check(Shelves.LISTS.all(func(list: String) -> bool: return shelves.catalogs[list].load_error.is_empty()) and shelves.catalogs.default.unreadable_worlds.is_empty() and shelves.catalogs.secure.unreadable_worlds.is_empty(), "and can read every line of its lists")
	var hidden: Array = shelves.catalogs.versions.unreadable_worlds
	check(hidden == ["Sécurisés › Secret", "Sécurisés › Souvenirs_ été › Coffre"], "« mondes-versions.json » only names the protected worlds besides, for the launcher 0.1.3.3 %s" % [hidden])
	check(ids.Exception in shelves.exceptions, "the exception is still one")
	for name: String in ["Racine", "Plage", "Vieux"]:
		var folder: String = shelves.catalogs[shelves.list_of(ids[name])].world_folder(ids[name])
		check(Copies.home(folder) == folder.path_join(Copies.FOLDER) and Copies.list(folder).any(func(copy: Dictionary) -> bool: return copy.why == "à la main"), "%s has its copies where 0.1.3.3 looks for them" % name)
	clean(_whole(), "opening the lists in 0.1.3.3 changed no world")
	check(_change(NEW), "and to folders again")
	clean(_differences(_placed(), before), "each world is back exactly where it was")
	clean(_whole(), "with all its files")

# Plusieurs allers et retours : rien ne grossit.
func _trips() -> void:
	_build()
	_change(NEW)
	var tree := _tree()
	tree.create_folder("", "Souvenirs")
	tree.create_folder("Souvenirs", "Été 2026, un nom vraiment long")
	tree.create_folder("Souvenirs", "Été")
	tree.create_folder("Souvenirs/Été", "Août")
	tree.put(ids.Racine, "Souvenirs/Été/Août")
	tree.create_folder("", "Autres vieux")
	tree.set_old("Autres vieux", Folders.YES)
	tree.put(ids.Ancien, "Autres vieux")
	# Aplatis, ces deux-là ont les mêmes 32 premières lettres.
	for name: String in ["Coffre", "Secret"]:
		var long := "Un dossier au nom vraiment long"
		if tree.folder_named(long).is_empty():
			tree.create_folder("", long)
		tree.create_folder(long, name)
		tree.put(ids[name], long.path_join(name))
	var places := _placed()
	var paths := _on_disk()
	var folders := tree.folders.map(func(each: Dictionary) -> String: return each.path)
	var sizes := []
	for trip in range(3):
		for version: String in [OLD, NEW]:
			if not _change(version):
				check(false, "trip %d to %s" % [trip, version])
				return
			var all := _everything(data).keys()
			sizes.append([all.size(), all.filter(func(path: String) -> bool: return path.ends_with(Copies.NOTE)).size()])
			if version == OLD:
				clean(_differences(_seen(OLD), {"Racine": "default/Souvenirs - Été - Août", "Plage": "default/Souvenirs_ été", "Exception": "default/", "Vieux": "versions/", "Ancien": "versions/Autres vieux", "Coffre": "default/Un dossier au nom vraiment long", "Secret": "default/Un dossier au nom vraiment l (2)"}), "trip %d: nested folders become one level" % trip)
	clean(_differences(_placed(), places), "after 3 trips, each world is at its place")
	clean(_differences(_on_disk(), paths), "in a folder of the same name")
	clean(_whole(), "with the same bytes")
	print("   fichiers et copies à chaque passage : ", sizes)
	check(sizes[0] == sizes[2] and sizes[2] == sizes[4] and sizes[1] == sizes[3] and sizes[3] == sizes[5], "nothing grows: neither folders, nor files, nor copies %s" % [sizes])
	var now := _tree().folders.map(func(each: Dictionary) -> String: return each.path)
	check(folders.size() == 15 and now == folders, "the same folders, none in double %s" % [now])

# Ce que le joueur fait dans l'ancienne version du jeu, entre l'aller et le retour.
func _stay() -> void:
	_build()
	var shelves := _old()
	for name: String in ["Renommé", "Effacé", "Déplacé", "Sorti", "Joué"]:
		_world(shelves, name, "default", "Lot")
	_world(shelves, "Ramené", "versions", "", _generation(30))
	_change(NEW)
	var tree := _tree()
	tree.create_folder("Lot", "Dedans")
	for name: String in ["Renommé", "Effacé", "Déplacé", "Sorti", "Joué"]:
		tree.put(ids[name], "Lot/Dedans")
	var expected := _placed()
	check(_change(OLD), "to 0.1.3.3 for a while")
	shelves = _old()
	var catalog: Catalog = shelves.catalogs.default
	check(catalog.rename_world(ids["Renommé"], "Nouveau nom"), "a world is renamed there")
	check(catalog.delete_world(ids["Effacé"]), "another one is deleted there")
	files.erase(ids["Effacé"])
	check(shelves.move_world(ids["Déplacé"], "secure"), "another one goes to « Sécurisés »")
	check(shelves.put_in_folder(ids["Sorti"], ""), "another one leaves its subfolder")
	check(shelves.move_world(ids["Ramené"], "default"), "an old world is brought back to « Par défaut »")
	_play(catalog.world_folder(ids["Joué"]), "joué là-bas")
	files[ids["Joué"]] = _files(catalog.world_folder(ids["Joué"]))
	_world(shelves, "Neuf")
	_world(shelves, "Neuf rangé", "default", "Tout neuf")
	_world(shelves, "Neuf avec les autres", "default", "Lot - Dedans")
	_world(shelves, "Neuf ancien", "versions", "", _generation(30))
	check(_change(NEW), "and back to 0.1.3.4")
	expected.erase("Effacé")
	expected.erase("Renommé")
	expected.merge({"Nouveau nom": "Lot/Dedans", "Déplacé": "Sécurisés", "Sorti": "", "Ramené": "", "Neuf": "", "Neuf rangé": "Tout neuf", "Neuf avec les autres": "Lot/Dedans", "Neuf ancien": "Versions sécurisées"}, true)
	clean(_differences(_placed(), expected), "each world is where it was, or where the player put it there")
	clean(_whole(), "no world lost, what was played there is kept")
	clean(_ghosts(), "no list line names a missing folder")
	tree = _tree()
	check(not DirAccess.dir_exists_absolute(data.path_join("mondes/Effacé")) and not tree.worlds.any(func(item: Dictionary) -> bool: return item.id == ids["Effacé"]) and tree.blocked.is_empty(), "the deleted world does not come back, and is not « introuvable »")
	tree.tidy_old(Shelves.is_old)
	check(tree.places[ids["Ramené"]] == "", "the old world the player brought back stays there (« %s »)" % tree.places[ids["Ramené"]])

# « Ranger les anciens mondes » (Paramètres généraux d'une ancienne version) ne doit pas défaire ce que le joueur a rangé dans ses dossiers.
func _auto_secure() -> void:
	_build()
	_change(NEW)
	var tree := _tree()
	tree.create_folder("", "Mes trésors")
	tree.put(ids.Vieux, "Mes trésors")
	tree.put(ids.Ancien, "")
	var places := _placed()
	_change(OLD)
	var shelves := _old()
	var moved := shelves.auto_secure()
	check(moved == 0, "0.1.3.3 does not tidy away old worlds the player has placed (%d moved)" % moved)
	_change(NEW)
	clean(_differences(_placed(), places), "they come back to their folder")

# Noms de sous-dossiers qui en rencontrent d'autres.
func _names_and_places() -> void:
	var shelves := _old()
	_world(shelves, "Forêt")
	_world(shelves, "Arbre", "default", "Forêt")
	_world(shelves, "Réservé", "default", "CON")
	_world(shelves, "Points", "default", "..")
	_world(shelves, "Copie", "default", "copies")
	_world(shelves, "Deux points", "default", "a:b")
	_world(shelves, "Question", "default", "a?b")
	_world(shelves, "Terrain", "versions", "Zones", _generation(30))
	_world(shelves, "Autre terrain", "versions", "", _generation(30))
	_world(shelves, "Eau douce", "secure", "eau")
	_world(shelves, "Versions sécurisées")
	check(_change(NEW), "names that meet: arranged")
	clean(_whole(), "names that meet: nothing lost")
	var tree := _tree()
	check(tree.blocked.is_empty(), "names that meet: nothing blocked %s" % [tree.blocked.map(func(each: Dictionary) -> String: return each.place + "/" + each.name + " " + each.why)])
	check(tree.worlds.size() == files.size(), "names that meet: all the worlds are shown (%d of %d)" % [tree.worlds.size(), files.size()])
	check(tree.worlds.all(func(item: Dictionary) -> bool: return tree.inner_worlds(item.id).is_empty()), "no world is inside the folder of another world %s" % [_on_disk().values()])
	var where := _placed()
	check(not tree.main_folder().is_empty() and Folders.parent_of(where.get("Terrain", "")) == tree.main_folder(), "a subfolder named « Zones » is a folder like any other (« %s »)" % where.get("Terrain", ""))
	check(tree.main_folder().begins_with("Versions sécurisées") and tree.old_of(where.get("Autre terrain", "")).get("value") == Folders.MAIN, "« Versions sécurisées » is still the main folder, even next to a world of that name")
	check(where.get("Deux points") != where.get("Question"), "two subfolders stay two folders (%s)" % where.get("Question"))
	check(_change(OLD), "names that meet: back")
	clean(_differences(_seen(OLD), {"Forêt": "default/", "Arbre": "default/Forêt", "Réservé": "default/CON_", "Points": "default/Dossier", "Copie": "default/copies_", "Deux points": "default/a_b", "Question": "default/a?b", "Terrain": "versions/Zones", "Autre terrain": "versions/", "Versions sécurisées": "default/"}), "names that meet: in 0.1.3.3, each world is in a subfolder of the same name, or of the name of its real folder")
	check(_change(NEW), "names that meet: and forth")
	clean(_whole(), "names that meet: nothing lost after a trip")
	clean(_differences(_placed(), where), "names that meet: same places after a trip")
	# Un monde du nom d'un dossier de monde : il garde son nom, partout ; le sous-dossier du même nom que lui est à côté (« eau (2) »).
	_fresh()
	shelves = _old()
	for name: String in ["zones", "eau", "copies"]:
		_world(shelves, name)
	_world(shelves, "Océan", "default", "eau")
	for trip in 2:
		check(_change(NEW), "worlds named « zones », « eau », « copies »: arranged")
		tree = _tree()
		clean(_differences(_placed(data, tree), {"zones": "", "eau": "", "copies": "", "Océan": "eau (2)"}), "worlds named « zones », « eau », « copies »: same names, same places")
		check(tree.blocked.is_empty() and tree.worlds.all(func(item: Dictionary) -> bool: return tree.inner_worlds(item.id).is_empty()), "worlds named « zones », « eau », « copies »: none hidden or inside another %s" % [_on_disk().values()])
		check(_change(OLD), "worlds named « zones », « eau », « copies »: back")
		clean(_differences(_seen(OLD), {"zones": "default/", "eau": "default/", "copies": "default/", "Océan": "default/eau"}) + _whole() + _ghosts(), "worlds named « zones », « eau », « copies »: 0.1.3.3 sees them all, whole")
	# Un sous-dossier de « Par défaut » du même nom que les deux dossiers du jeu.
	_fresh()
	shelves = _old()
	_world(shelves, "À moi", "default", "Sécurisés")
	_world(shelves, "À l'abri", "secure")
	_world(shelves, "Pas vieux", "default", "Versions sécurisées")
	_world(shelves, "Vieux", "versions", "", _generation(30))
	_change(NEW)
	tree = _tree()
	check(not tree.guarded(ids["À moi"]) and tree.guarded(ids["À l'abri"]), "a subfolder « Sécurisés » of « Par défaut » does not become protected")
	check(tree.old_of(tree.places[ids["Pas vieux"]]).is_empty(), "a subfolder « Versions sécurisées » of « Par défaut » does not become the main one")
	_change(OLD)
	clean(_differences(_seen(OLD), {"À moi": "default/Sécurisés", "Pas vieux": "default/Versions sécurisées", "Vieux": "versions/"}), "and 0.1.3.3 sees them where they were")

	# Là-bas, le dossier vide est effacé, et un monde prend son nom.
	_fresh()
	shelves = _old()
	_world(shelves, "Plage", "default", "Lot")
	_change(NEW)
	_change(OLD)
	Store.delete_folder(data.path_join("mondes/Lot"))
	shelves = _old()
	_world(shelves, "Lot")
	check(_change(NEW), "a world took the name of a folder: arranged")
	tree = _tree()
	check(tree.places.get(ids.Lot) == "" and tree.places.get(ids.Plage) == "Lot (2)" and tree.inner_worlds(ids.Lot).is_empty(), "a world took the name of a folder: the other one is beside it, not inside (« %s »)" % tree.places.get(ids.Plage))
	clean(_whole(), "a world took the name of a folder: nothing lost")

# Lignes abîmées ou bizarres.
func _strange_lines() -> void:
	_build()
	var shelves := _old()
	_lose(shelves, "Perdu", "default")
	_lose(shelves, "Perdu ailleurs", "versions")
	check(_change(NEW), "lines without their folder: arranged")
	var tree := _tree()
	var lost: Array = tree.blocked.map(func(each: Dictionary) -> String: return each.name + " " + each.why)
	lost.sort()
	check(lost == ["Perdu ailleurs lost", "Perdu lost"] and not DirAccess.dir_exists_absolute(data.path_join("mondes/Perdu")), "a missing world is shown, never created again %s" % [lost])
	clean(_differences(_placed(), AFTER), "the others are at their place")
	check(_change(OLD), "lines without their folder: back")
	clean(_ghosts(), "a missing world is in no list of an old version")
	clean(_differences(_seen(OLD), BACK), "0.1.3.3 creates no empty world")
	check(_change(NEW), "lines without their folder: again")
	tree = _tree()
	check(tree.blocked.size() == 2 and tree.unreadable_worlds.is_empty(), "the missing worlds are still shown, once each %s" % [tree.blocked.map(func(each: Dictionary) -> String: return each.name)])
	# Une ligne avec un nom de dossier impossible, une autre sans graine, des valeurs qui ne sont pas des lignes.
	_fresh()
	_build()
	_edit(data.path_join("mondes-versions.json"), func(saved: Dictionary) -> void:
		saved.worlds.append({"id": "77", "name": "Chemin piégé", "seed": 1, "folder": "../dehors"})
		saved.worlds.append({"id": "78", "name": "Sans graine", "folder": "Sans graine"})
		saved.worlds.append(12)
		saved.worlds.append({"nom": "ni identifiant ni nom"}))
	check(_change(NEW), "strange lines do not stop the others (%s)" % Layout.last_error)
	clean(_whole(), "strange lines: nothing lost")
	clean(_differences(_placed(), AFTER), "strange lines: the worlds are at their place")
	check(Layout.settled(data, NEW), "strange lines: settled")
	# Un monde dont le monde.json est illisible : sa ligne en refait un.
	_fresh()
	_build()
	_write(_folder_of("Vieux").path_join(Store.BASE_FILE), "{coupé")
	check(_change(NEW), "an unreadable monde.json does not stop the others")
	clean(_differences(_placed(), AFTER), "that world is read from its line")
	check(DirAccess.get_files_at(_folder_of("Vieux")).size() >= 4 and Array(DirAccess.get_files_at(_folder_of("Vieux"))).any(func(name: String) -> bool: return name.begins_with("monde.json.illisible")), "its unreadable file is kept")

func _unreadable() -> void:
	for list: String in ["worlds.json", "mondes-versions.json", "mondes-securises.json", "mondes-dossiers.json"]:
		_fresh()
		_build()
		_lose(_old(), "Perdu", "secure" if list != "mondes-securises.json" else "versions")
		_write(data.path_join(list), "{ pas une liste")
		var done := _change(NEW)
		check(done, "%s unreadable: arranged" % list)
		clean(_whole(), "%s unreadable: no world lost" % list)
		var tree := _tree()
		check(tree.worlds.size() == files.size(), "%s unreadable: all the worlds are shown" % list)
		if list != "mondes-dossiers.json":
			check(Array(DirAccess.get_files_at(data)).any(func(name: String) -> bool: return name.begins_with(list + ".illisible") and FileAccess.get_file_as_string(data.path_join(name)) == "{ pas une liste"), "%s unreadable: the file is kept beside" % list)
			var wanted := AFTER.duplicate()
			if list == "worlds.json":
				clean(_differences(_placed(), wanted), "%s unreadable: subfolders are still known" % list)
			else:
				check(tree.worlds.all(func(item: Dictionary) -> bool: return tree.places[item.id] == AFTER[item.name]), "%s unreadable: each world is still in the folder of its list" % list)

# Un autre programme ouvre ces fichiers (un antivirus) : impossibles à lire, mais ils se laissent remplacer, comme s'ils étaient rendus juste après la lecture.
func _held(paths: Array, action: Callable) -> void:
	var sign := ProjectSettings.globalize_path(place.path_join("tenus.txt"))
	DirAccess.remove_absolute(sign)
	var list := ", ".join(paths.map(func(path: String) -> String: return "'%s'" % ProjectSettings.globalize_path(path).replace("/", "\\").replace("'", "''")))
	var pid := OS.create_process("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", "$all = @(%s) | ForEach-Object { [IO.File]::Open($_, 'Open', 'Read', 'Delete') }; [IO.File]::WriteAllText('%s', 'oui'); [Threading.Thread]::Sleep(30000)" % [list, sign.replace("'", "''")]])
	var start := Time.get_ticks_msec()
	while not FileAccess.file_exists(sign) and Time.get_ticks_msec() - start < 20000:
		OS.delay_msec(10)
	check(paths.all(func(path: String) -> bool: return FileAccess.file_exists(path) and FileAccess.open(path, FileAccess.READ) == null), "held: %s" % [paths.map(func(path: String) -> String: return path.get_file())])
	action.call()
	OS.kill(pid)
	OS.delay_msec(200)

# OrbMeka Bureau 0.3 : tenue par un autre programme, une liste n'est ni vide ni abîmée. Le rangement s'arrête et le dit, puis se finit une fois le fichier rendu.
func _held_lists() -> void:
	if not OS.has_feature("windows"):
		return
	for lists: Array in [["worlds.json", "mondes-versions.json"], ["mondes-dossiers.json"]]:
		_fresh()
		_build()
		var list := " and ".join(lists)
		_lose(_old(), "Perdu", "versions" if lists.size() > 1 else "default")
		var paths := lists.map(func(name: String) -> String: return data.path_join(name))
		var before := paths.map(FileAccess.get_file_as_string)
		_held(paths, func() -> void: check(not _change(NEW) and lists.any(func(name: String) -> bool: return Layout.last_error.contains(name)), "%s held: not arranged, and it says why" % list))
		check(paths.map(FileAccess.get_file_as_string) == before, "%s held: not written over, moved nor removed" % list)
		check(_change(NEW), "%s free again: arranged" % list)
		clean(_whole(), "%s was held: no world lost" % list)
		clean(_differences(_placed(), AFTER), "%s was held: each world in the folder of its old list" % list)
		check(_blocked(_tree()) == {"Perdu": "lost"}, "%s was held: the line without a folder too %s" % [list, _blocked(_tree())])
	# L'autre sens : une ligne sans dossier reste dans la liste, une ancienne version y recommencerait un monde vide.
	_held([data.path_join("worlds.json")], func() -> void: check(not _change(OLD), "back to the lists, worlds.json held: not ready for the older version"))
	check(not Layout.settled(data, OLD) and _change(OLD), "free again: ready")
	clean(_whole(), "every world is there")
	clean(_ghosts(), "no list line names a missing folder")
	clean(_differences(_seen(OLD), BACK), "the older version sees all of them")
	check(_change(NEW) and _blocked(_tree()) == {"Perdu": "lost"}, "and the line without a folder comes back")

# Une instance en 0.1.3.4 sans aucun dossier : il y a quand même des choses à faire pour une ancienne version.
func _only_root() -> void:
	_version(NEW)
	var tree := _tree()
	for name: String in ["Un", "Perdu", "Spécial & rare"]:
		var item := tree.create_world(name, "42")
		_play(tree.world_folder(item.id), "début de " + name)
		ids[name] = item.id
	Copies.make(tree.world_folder(ids.Un), tree.find_world(ids.Un), "à la main")
	var old := tree.create_world("Vieux gardé", "42", Catalog.MODE_DEFAULT, false, _generation(30))
	ids["Vieux gardé"] = old.id
	tree.create_folder("", "Passage")
	tree.put(old.id, "Passage")
	tree.put(old.id, "")
	Store.delete_folder(tree.world_folder(ids.Perdu))
	# Renommé dans l'explorateur, avec une lettre que les anciennes versions refusent.
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tree.world_folder(ids["Spécial & rare"])), ProjectSettings.globalize_path(data.path_join("mondes/Sel & poivre")))
	tree = _tree()
	check(tree.find_world(ids["Spécial & rare"]).name == "Sel & poivre", "renamed in the explorer: the world has that name")
	for name: String in ["Un", "Spécial & rare", "Vieux gardé"]:
		files[ids[name]] = _files(tree.world_folder(ids[name]))
	check(not Layout.settled(data, OLD), "worlds only in mondes/: a missing world and copies still have to be dealt with")
	_change(OLD)
	clean(_ghosts(), "worlds only in mondes/: the missing world is in no list")
	clean(_differences(_seen(OLD), {"Un": "default/", "Sel & poivre": "default/", "Vieux gardé": "default/"}), "worlds only in mondes/: 0.1.3.3 sees them all")
	check(Copies.count(data.path_join("mondes/Un")) >= 1, "worlds only in mondes/: 0.1.3.3 finds the copies")
	check(_old().auto_secure() == 0, "worlds only in mondes/: the exception is known to 0.1.3.3")
	_change(NEW)
	clean(_differences(_placed(), {"Un": "", "Sel & poivre": "", "Vieux gardé": ""}), "worlds only in mondes/: same names and places after a trip")
	clean(_whole(), "worlds only in mondes/: same files")
	check(_tree().blocked.map(func(each: Dictionary) -> String: return each.name) == ["Perdu"], "worlds only in mondes/: the missing one is still shown")

# Un monde d'une version plus récente du jeu : jamais ouvert, jamais caché.
func _newer_worlds() -> void:
	_build()
	var shelves := _old()
	for list: String in ["default", "versions"]:
		var name := "Futur " + list
		var id := _world(shelves, name, list)
		var future := {"version": 999, "nouveaute": 3}
		var folder: String = shelves.catalogs[list].world_folder(id)
		_edit(folder.path_join(Store.BASE_FILE), func(base: Dictionary) -> void: base.generation = future)
		_edit(Copies.places(data.path_join("worlds.json"))[list].index, func(saved: Dictionary) -> void:
			for line: Dictionary in saved.worlds:
				if line.id == id:
					line.generation = future)
	check(_old().future_worlds().size() == 2, "0.1.3.3 shows two worlds of a newer game")
	check(_change(NEW), "newer worlds: arranged")
	clean(_whole(), "newer worlds: nothing lost")
	check(_tree().blocked.map(func(each: Dictionary) -> String: return each.why) == ["future", "future"], "0.1.3.4 shows them too")
	check(_change(OLD), "newer worlds: back")
	clean(_whole(), "newer worlds: nothing lost on the way back")
	check(_old().future_worlds().size() == 2, "0.1.3.3 still shows them (%d)" % _old().future_worlds().size())
	check(Layout.settled(data, OLD), "and does not have to be arranged at each start")
	check(_change(NEW), "newer worlds: again")
	clean(_whole(), "newer worlds: nothing lost after a trip")

# Deux mondes du même nom dans deux dossiers (copiés dans l'explorateur) : les anciennes versions n'en montrent qu'un par liste.
func _twins() -> void:
	_version(NEW)
	var tree := _tree()
	tree.create_folder("", "Un")
	tree.create_folder("", "Deux")
	tree.create_in = "Un"
	var item := tree.create_world("Jumeau", "42")
	_play(tree.world_folder(item.id), "le premier")
	_copy_all(data.path_join("mondes/Un/Jumeau"), data.path_join("mondes/Deux/Jumeau"))
	_write(data.path_join("mondes/Deux/Jumeau/objets.json"), "le second")
	tree = _tree()
	check(tree.worlds.size() == 2 and tree.worlds[0].id != tree.worlds[1].id, "a world copied in the explorer is a second world")
	for each: Dictionary in tree.worlds:
		ids["Jumeau " + tree.places[each.id]] = each.id
		files[each.id] = _files(tree.world_folder(each.id))
	_change(OLD)
	clean(_whole(), "twins: both are there")
	var shelves := _old()
	check(shelves.catalogs.default.worlds.size() == 2, "twins: 0.1.3.3 shows both (%d)" % shelves.catalogs.default.worlds.size())
	clean(_whole(), "twins: opening them there changes nothing")
	_change(NEW)
	tree = _tree()
	check(tree.worlds.size() == 2 and tree.places.get(ids["Jumeau Un"]) == "Un" and tree.places.get(ids["Jumeau Deux"]) == "Deux", "twins: each one is back in its folder")
	check(tree.worlds.all(func(each: Dictionary) -> bool: return each.name == "Jumeau"), "twins: with its name %s" % [tree.worlds.map(func(each: Dictionary) -> String: return each.name)])

# Un monde glissé dans le dossier d'un autre (explorateur) : une ancienne version qui supprime l'autre l'effacerait avec lui.
func _inside() -> void:
	_version(NEW)
	var tree := _tree()
	tree.create_folder("", "Lot")
	for name: String in ["Dehors", "Dedans", "Racine", "Glissé"]:
		tree.create_in = "Lot" if name in ["Dehors", "Dedans"] else ""
		var item := tree.create_world(name, "42")
		_play(tree.world_folder(item.id), "début de " + name)
		ids[name] = item.id
	DirAccess.rename_absolute(ProjectSettings.globalize_path(data.path_join("mondes/Lot/Dedans")), ProjectSettings.globalize_path(data.path_join("mondes/Lot/Dehors/Dedans")))
	DirAccess.rename_absolute(ProjectSettings.globalize_path(data.path_join("mondes/Glissé")), ProjectSettings.globalize_path(data.path_join("mondes/Racine/Glissé")))
	tree = _tree()
	check(tree.worlds.size() == 4 and tree.inner_worlds(ids.Dehors).size() == 1 and tree.inner_worlds(ids.Racine).size() == 1, "two worlds are inside the folder of another one")
	check(_change(OLD), "worlds inside another: to 0.1.3.3")
	var shelves := _old()
	check(shelves.catalogs.default.worlds.size() == 4, "worlds inside another: 0.1.3.3 sees the four (%s)" % [shelves.catalogs.default.worlds.map(func(item: Dictionary) -> String: return item.name)])
	for name: String in ["Dehors", "Racine"]:
		shelves.catalogs.default.delete_world(ids[name])
	check(_on_disk().has(ids.Dedans) and _on_disk().has(ids["Glissé"]), "worlds inside another: deleting the other one there does not take them away")
	check(_change(NEW), "worlds inside another: back")
	tree = _tree()
	check(tree.worlds.size() == 2 and FileAccess.file_exists(tree.world_folder(ids.Dedans).path_join("objets.json")), "worlds inside another: still whole (%d)" % tree.worlds.size())

# Le nom d'un monde n'est changé que par le joueur, même si son dossier a dû en prendre un autre.
func _names_stay() -> void:
	_version(NEW)
	var tree := _tree()
	tree.create_folder("", "Souvenirs")
	tree.create_in = "Souvenirs"
	var item := tree.create_world("Souvenirs", "42")
	_play(tree.world_folder(item.id), "du même nom que son dossier")
	ids.Souvenirs = item.id
	files[item.id] = _files(tree.world_folder(item.id))
	_change(OLD)
	var shelves := _old()
	check(shelves.catalogs.default.find_world(item.id).get("name") == "Souvenirs", "a world named like its folder keeps its name in 0.1.3.3")
	_change(NEW)
	check(_tree().find_world(item.id).name == "Souvenirs" and _on_disk()[item.id] == ["mondes/Souvenirs/Souvenirs"], "and back in 0.1.3.4, in the same folder %s" % [_on_disk()[item.id]])
	_change(OLD)
	shelves = _old()
	shelves.put_in_folder(item.id, "")
	_change(NEW)
	tree = _tree()
	check(tree.places.get(item.id) == "" and tree.find_world(item.id).name == "Souvenirs", "taken out of its subfolder there: at the root, with the same name (« %s »)" % tree.find_world(item.id).get("name"))
	clean(_whole(), "a world named like its folder: same files")

# Le launcher de la 0.1.3.3 ne sait pas ranger (limite acceptée) : il lance l'ancienne version telle quelle ; rien ne se perd, tout se retrouve ensuite.
func _old_launcher() -> void:
	_build()
	_change(NEW)
	var places := _placed()
	_version(OLD)
	var shelves := _old()
	check(shelves.catalogs.default.worlds.size() == 2 and shelves.catalogs.versions.worlds.is_empty(), "old launcher: only the worlds of mondes/ can be seen")
	_world(shelves, "Neuf")
	_world(shelves, "Neuf ancien", "versions", "Tout neuf", _generation(30))
	shelves.move_world(ids.Racine, "versions")
	clean(_whole(), "old launcher: nothing lost there")
	check(not Layout.settled(data, OLD) and not Layout.settled(data, NEW), "old launcher: still to arrange, for both versions")
	check(_change(OLD), "old launcher: then arranged for 0.1.3.3")
	var wanted := BACK.duplicate()
	wanted.merge({"Racine": "versions/", "Neuf": "default/", "Neuf ancien": "versions/Tout neuf"}, true)
	clean(_differences(_seen(OLD), wanted), "old launcher: 0.1.3.3 sees them all again")
	check(_change(NEW), "old launcher: then arranged for 0.1.3.4")
	places.merge({"Racine": "Versions sécurisées", "Neuf": "", "Neuf ancien": "Versions sécurisées/Tout neuf"}, true)
	clean(_differences(_placed(), places), "old launcher: each world at its place")
	clean(_whole(), "old launcher: every byte the same")

func _old_versions() -> void:
	for version: String in ["0.1.2.6", "0.0.8.115", "0.0.5.20"]:
		_fresh()
		_build()
		_change(NEW)
		var places := _placed()
		check(_change(version), "to the game %s" % version)
		check(Layout.settled(data, version), "%s: ready" % version)
		clean(_ghosts(), "%s: no list line names a missing folder" % version)
		var wanted := BACK.duplicate()
		if version == "0.0.5.20":
			# Une seule liste : tout y est, sauf les protégés.
			for name: String in wanted:
				wanted[name] = "default/"
		clean(_differences(_seen(version), wanted), "%s: every world but the protected ones is there" % version)
		clean(_whole(), "%s: every byte the same" % version)
		check(Array(DirAccess.get_directories_at(data.path_join("mondes/Racine"))) == ["zones"] and _names(Folders.copies_root(data)).size() >= 3, "%s: the copies stay apart, out of reach" % version)
		# Cette version efface un monde : ses copies restent.
		Store.delete_folder(data.path_join("mondes/Racine"))
		_edit(data.path_join("worlds.json"), func(saved: Dictionary) -> void: saved.worlds = saved.worlds.filter(func(line: Dictionary) -> bool: return line.name != "Racine"))
		files.erase(ids.Racine)
		places.erase("Racine")
		# Puis l'instance passe à une autre ancienne version, sans repasser par la 0.1.3.4.
		check(not Layout.settled(data, OLD), "%s then 0.1.3.3: the copies have to follow" % version)
		check(_change(OLD), "%s then 0.1.3.3: arranged" % version)
		clean(_ghosts(), "%s then 0.1.3.3: no list line names a missing folder" % version)
		wanted = BACK.duplicate()
		wanted.erase("Racine")
		clean(_differences(_seen(OLD), wanted), "%s then 0.1.3.3: each world is in its list" % version)
		check(Copies.count(_folder_of("Plage")) >= 1, "%s then 0.1.3.3: the copies are where it looks for them" % version)
		check(_change(NEW), "%s then 0.1.3.4 again" % version)
		clean(_differences(_placed(), places), "%s then 0.1.3.4: exactly at its place" % version)
		clean(_whole(), "%s then 0.1.3.4: every byte the same" % version)
		check(Shelves.of(_tree()).removed_in("default").any(func(each: Dictionary) -> bool: return each.name == "Racine"), "%s: the world deleted there can be taken back from its copies" % version)

# Un fichier tenu ouvert par un autre programme : Windows refuse de déplacer son dossier.
func _locked() -> void:
	if not OS.has_feature("windows"):
		return
	for name: String in ["Plage", "Vieux", "Coffre"]:
		_fresh()
		_build()
		var held := FileAccess.open(_folder_of(name).path_join("joueur.json"), FileAccess.READ)
		check(not Layout.arrange(data, NEW) and Layout.last_error.contains(name), "%s locked: it says so" % name)
		clean(_whole(), "%s locked: nothing lost" % name)
		clean(_ghosts(), "%s locked: no list line names a missing folder" % name)
		# L'instance reste en 0.1.3.3, et on peut vouloir y jouer tout de suite.
		var ready := Layout.settled(data, OLD) or Layout.arrange(data, OLD)
		if ready:
			clean(_differences(_seen(OLD), _lists_now()), "%s locked: if 0.1.3.3 can start, it sees every world" % name)
		held.close()
		check(_change(NEW), "%s free again: arranged" % name)
		clean(_differences(_placed(), AFTER), "%s free again: each world is at its place" % name)
		clean(_whole(), "%s free again: every byte the same" % name)
		if name == "Coffre":
			continue
		held = FileAccess.open(_folder_of(name).path_join("joueur.json"), FileAccess.READ)
		check(not Layout.arrange(data, OLD) and Layout.last_error.contains(name), "%s locked on the way back: it says so" % name)
		clean(_ghosts(), "%s locked on the way back: no list line names a missing folder" % name)
		check(not Layout.settled(data, OLD) and not Layout.settled(data, NEW), "%s locked on the way back: neither version may start before it is arranged" % name)
		held.close()
		check(_change(NEW), "%s free again: 0.1.3.4 after all" % name)
		clean(_differences(_placed(), AFTER), "%s free again: nothing has moved in the end" % name)
		clean(_whole(), "%s free again on the way back: every byte the same" % name)

# Un autre programme range la même instance : attendu un moment, puis rien ne bouge ici ; planté, son fichier ne compte plus.
func _together() -> void:
	_fresh()
	_build()
	var folder := data.path_join("launcher")
	var path := folder.path_join("%s-1.txt" % Folders.TURN_FILE)
	_write(path, "")
	if OS.has_feature("windows"):
		var other := FileAccess.open(path, FileAccess.READ)
		var before := _everything(data)
		check(not Layout.arrange(data, NEW) and Layout.last_error.contains("autre programme"), "another program is arranging: " + Layout.last_error)
		clean(_differences(_everything(data), before), "another program is arranging: nothing has moved here")
		other.close()
	check(_change(NEW), "alone again: arranged")
	clean(_differences(_placed(), AFTER), "alone again: each world is at its place")
	check(DirAccess.get_files_at(folder).is_empty(), "no file left to say it is arranging")

const NAMED := "0.1.3.6"
const BEFORE_NAMED := "0.1.3.5"

# Toutes les copies de sécurité, où qu'elles soient : {« dossier/copie/fichier »: octets}.
func _copies(root: String) -> Dictionary:
	return _everything(root)

# 0.1.3.6 (choix de l'utilisateur) : « mondes-copies » devient « copie-des-mondes », et reprend son nom pour la 0.1.3.4 et la 0.1.3.5.
func _copies_name() -> void:
	var old := data.path_join(Folders.OLD_COPIES)
	var new := data.path_join(Folders.COPIES)
	_build()
	check(_change(BEFORE_NAMED) and _names(old).size() >= 3 and not DirAccess.dir_exists_absolute(new), "in 0.1.3.5: the old name")
	# Une lecture de plus : la note de chaque monde dit où il est.
	_tree()
	var before := _copies(old)
	var counts := func() -> Array: return ids.keys().map(func(name: String) -> int: return Copies.count(_folder_of(name)))
	var many: Array = counts.call()
	check(many.all(func(count: int) -> bool: return count >= 1), "each world has a copy: %s" % [many])
	# Un fichier tenu (une copie en train de s'écrire, l'explorateur) : rien ne bouge, tout se lit, et la nouvelle version peut jouer.
	var inside := func(root: String) -> String:
		var home := root.path_join(_names(root)[0])
		return home.path_join(_names(home)[0]).path_join("joueur.json")
	var held := FileAccess.open(inside.call(old), FileAccess.READ)
	if OS.has_feature("windows"):
		check(_change(NAMED) and Layout.settled(data, NAMED) and not DirAccess.dir_exists_absolute(new) and _copies(old) == before, "held: the old name stays, whole")
		check(counts.call() == many and _placed().size() == AFTER.size(), "and everything is still read there")
		var made := Copies.make(_folder_of("Racine"), _tree().find_world(ids.Racine), "à la main")
		check(not made.is_empty() and not DirAccess.dir_exists_absolute(new), "a new copy goes with the others [%s]" % Copies.last_error)
		before = _copies(old)
		many = counts.call()
	held.close()
	# Ouverte dans une autre fenêtre : pas maintenant.
	_version(NAMED)
	var sign := data.path_join("launcher/%s-1.txt" % Folders.OPEN_FILE)
	_write(sign, "")
	held = FileAccess.open(sign, FileAccess.READ)
	if OS.has_feature("windows"):
		check(_placed().size() == AFTER.size() and not DirAccess.dir_exists_absolute(new), "opened in another window: another time")
	held.close()
	check(_placed().size() == AFTER.size() and _copies(new) == before and not DirAccess.dir_exists_absolute(old), "the next reading of the worlds gives the new name, every byte the same")
	clean(_differences(_placed(), AFTER) + _whole(), "no world has moved")
	check(counts.call() == many, "each world still has its copies")
	check(Copies.home(_folder_of("Plage")).begins_with(new + "/") and Folders.data_of(new.path_join("Plage")) == data and Folders.data_of(old.path_join("Plage")) == data, "both names are known")
	# De retour en 0.1.3.5 : elle ne connaît que l'ancien nom ; tant qu'il n'est pas revenu, elle ne peut pas partir.
	check(not Layout.settled(data, BEFORE_NAMED) and Layout.settled(data, NAMED), "the game 0.1.3.5 has to wait for the old name")
	held = FileAccess.open(inside.call(new), FileAccess.READ)
	if OS.has_feature("windows"):
		check(not Layout.arrange(data, BEFORE_NAMED) and Layout.last_error.contains(Folders.COPIES) and _copies(new) == before and not DirAccess.dir_exists_absolute(old), "held: refused, nothing has moved: " + Layout.last_error)
	held.close()
	check(_change(BEFORE_NAMED) and Layout.settled(data, BEFORE_NAMED) and _copies(old) == before and not DirAccess.dir_exists_absolute(new), "then it has them all")
	# Par une version aux listes, qui cherche les copies dans chaque monde.
	check(_change(NAMED) and _change(OLD) and Copies.count(_folder_of("Racine")) == many[0], "to 0.1.3.3 with its copies")
	check(_change(BEFORE_NAMED) and not DirAccess.dir_exists_absolute(new) and _names(old).size() >= 3, "then 0.1.3.5: the old name")
	check(_change(NAMED) and not DirAccess.dir_exists_absolute(old) and counts.call() == many, "then 0.1.3.6: the new one, no copy lost")
	clean(_whole() + _differences(_placed(), AFTER), "after all these trips: every byte the same")
	# Un nom si long que 3 lettres de plus ne tiendraient pas.
	check(_change(BEFORE_NAMED), "back once more")
	var long := "n".repeat(maxi(Folders.DEEPEST - 72 - ProjectSettings.globalize_path(new).length(), 1))
	_write(old.path_join(long).path_join(Folders.COPIES_NOTE), "{}")
	var there := data
	data = ProjectSettings.globalize_path(data)
	check(_change(NAMED) and DirAccess.dir_exists_absolute(old) and not DirAccess.dir_exists_absolute(new) and counts.call() == many, "3 letters too many: the old name stays, all is read")
	data = there
	Store.delete_folder(old.path_join(long))
	# Dans l'ancien dossier des instances, une 0.1.3.5 les voit : rien ne change de nom.
	var instances: GDScript = load(Folders.INSTANCES)
	var root: String = instances.root
	instances.root = "C:/essai/" + instances.OLD_FOLDER
	check(_placed().size() == AFTER.size() and DirAccess.dir_exists_absolute(old), "still in the old folder of the instances: the old name")
	instances.root = root
	check(_placed().size() == AFTER.size() and DirAccess.dir_exists_absolute(new), "brought: the new one")

# Les deux dossiers à la fois : tout se retrouve ensemble, rien n'est remplacé.
func _copies_joined() -> void:
	var old := data.path_join(Folders.OLD_COPIES)
	var new := data.path_join(Folders.COPIES)
	_build()
	check(_change(NAMED) and _tree().worlds.size() == AFTER.size() and not DirAccess.dir_exists_absolute(old), "in 0.1.3.6")
	# Une sauvegarde remise à la main : les mêmes copies sous l'ancien nom, une de plus, un autre monde, une reprise arrêtée, des fichiers du joueur.
	_copy_all(new, old)
	var racine := Copies.home(_folder_of("Racine")).get_file()
	var copy: String = _names(new.path_join(racine))[0]
	_copy_all(new.path_join(racine).path_join(copy), old.path_join(racine).path_join("2020-01-01 10h00 - version 0.1.3.4"))
	_copy_all(new.path_join(racine).path_join(copy), old.path_join("Ailleurs").path_join(copy))
	_write(old.path_join("Ailleurs").path_join(Folders.COPIES_NOTE), JSON.stringify({"id": "424242", "monde": "Ailleurs", "dossier": "Ailleurs"}))
	var plage := Copies.home(_folder_of("Plage")).get_file()
	_write(old.path_join(plage).path_join("Dossier à moi/idée.txt"), "à moi")
	_write(old.path_join("mes notes.txt"), "à moi")
	var all := func() -> Array:
		var result := []
		for root: String in [new, old]:
			var found := _everything(root)
			for path: String in found:
				if found[path] is PackedByteArray and not path.ends_with("/" + Folders.COPIES_NOTE):
					result.append(path.get_file() + " " + (found[path] as PackedByteArray).hex_encode().md5_text())
		result.sort()
		return result
	var before: Array = all.call()
	var count := Copies.count(_folder_of("Racine"))
	if OS.has_feature("windows"):
		var held := FileAccess.open(old.path_join("Ailleurs").path_join(copy).path_join("joueur.json"), FileAccess.READ)
		_tree()
		check(all.call() == before, "one of them held: not one file lost")
		held.close()
	_tree()
	check(all.call() == before and _names(old).is_empty(), "all joined, not one file lost: %s" % [_names(old)])
	check(Copies.count(_folder_of("Racine")) == count * 2 + 1 and Copies.count(new.path_join("Ailleurs")) == 1, "each world finds its own: %d" % Copies.count(_folder_of("Racine")))
	check(FileAccess.get_file_as_string(old.path_join("mes notes.txt")) == "à moi", "a file of the player stays where it is")
	var once := _everything(data)
	_tree()
	clean(_differences(_everything(data), once), "read again: nothing moves any more")
	check(_change(BEFORE_NAMED) and Copies.count(_folder_of("Racine")) == count * 2 + 1 and _names(new).is_empty() and all.call() == before, "and all go back together")
	# Une reprise arrêtée au milieu, dans le dossier qui n'est plus lu : elle se finit quand même.
	check(_change(NAMED) and _tree().worlds.size() == AFTER.size(), "again in 0.1.3.6")
	var home := old.path_join("Vieux coupé")
	var folder := _folder_of("Vieux")
	_write(home.path_join(Folders.COPIES_NOTE), JSON.stringify({"id": ids.Vieux, "monde": "Vieux", "dossier": Folders.inside(data, folder)}))
	DirAccess.make_dir_recursive_absolute(home.path_join(Copies.BEFORE))
	DirAccess.rename_absolute(folder.path_join("joueur.json"), home.path_join(Copies.BEFORE).path_join("joueur.json"))
	_tree()
	clean(_whole(), "a restoration cut there is finished: the world is whole again")

# La copie de sécurité d'avant ne peut pas se faire : rien ne bouge, même si le jeu s'ouvre quand même ; le rangement suivant finit.
func _no_copy_possible() -> void:
	var blocker := data.path_join(Folders.OLD_COPIES)
	var rows := func() -> Array:
		var all: Variant = _read(data.path_join("mondes-versions.json")).get("worlds")
		return all.filter(func(row: Variant) -> bool: return row is Dictionary) if all is Array else []
	# Un fichier à la place du dossier des copies.
	var block := func() -> void:
		if DirAccess.dir_exists_absolute(blocker):
			Store.delete_folder(blocker)
		_write(blocker, "")
	var unblock := func() -> void: DirAccess.remove_absolute(ProjectSettings.globalize_path(blocker))
	for way: String in [NEW, OLD]:
		_fresh()
		var shelves := _old()
		_world(shelves, "Plage", "default", "Lot")
		_world(shelves, "Vieux", "versions", "Première", _generation(30))
		_change(NEW)
		_change(OLD)
		check(Layout.settled(data, OLD), "no copy possible: ready for 0.1.3.3 at first")
		var before: Array = rows.call()
		block.call()
		check(not Layout.arrange(data, NEW) and not Layout.last_error.is_empty(), "no copy possible: 0.1.3.4 is refused, with a reason")
		check(rows.call() == before and before.size() == 1, "no copy possible: the lists are as before")
		_version(NEW)
		var tree := _tree()
		check(not tree.load_notice.is_empty(), "no copy possible, game opened anyway: it says that worlds are not arranged yet")
		check(rows.call() == before, "no copy possible, game opened anyway: the lines of « mondes-versions.json » are untouched %s" % [rows.call()])
		check(not Layout.settled(data, OLD) and not Layout.settled(data, NEW), "no copy possible, game opened anyway: to arrange again, for both versions")
		clean(_whole() + _ghosts(), "no copy possible, game opened anyway: nothing lost")
		unblock.call()
		check(_change(way), "copies possible again: arranged for %s" % way)
		clean(_differences(_placed() if way == NEW else _seen(OLD), {"Plage": "Lot", "Vieux": "Versions sécurisées/Première"} if way == NEW else {"Plage": "default/Lot", "Vieux": "versions/Première"}), "copies possible again: %s shows each world at its place" % way)
		clean(_whole(), "copies possible again: every byte the same")
	# En plus, le monde.json d'un monde est illisible, et il n'a aucune copie : seule sa ligne sait encore son nom et sa graine.
	_fresh()
	var shelves := _old()
	_world(shelves, "Vieux", "versions", "", _generation(30))
	_world(shelves, "Racine")
	_write(_folder_of("Vieux").path_join(Store.BASE_FILE), "{coupé")
	block.call()
	check(not Layout.arrange(data, NEW), "no copy possible, unreadable monde.json: refused")
	_version(NEW)
	_tree()
	_tree()
	var kept: Array = rows.call()
	check(kept.size() == 1 and kept[0].get("name") == "Vieux" and int(kept[0].get("seed", 0)) == 42 and kept[0].get("id") == ids.Vieux, "no copy possible, unreadable monde.json: its name and seed are still in the list %s" % [kept])
	unblock.call()
	check(_change(NEW), "copies possible again, unreadable monde.json: arranged")
	var tree := _tree()
	var item := tree.find_world(ids.Vieux)
	check(item.get("name") == "Vieux" and item.get("seed") == 42 and int(item.generation.version) == 30 and tree.places.get(ids.Vieux) == "Versions sécurisées" and tree.blocked.is_empty(), "copies possible again: that world is repaired, in its folder")
	clean(_whole(), "copies possible again, unreadable monde.json: every other byte the same")

# Tous les mondes qu'une ancienne version doit voir, qu'un passage par la 0.1.3.4 ait eu lieu ou non : les protégés seulement s'ils sont dans leur liste.
func _lists_now() -> Dictionary:
	var wanted := BACK.duplicate()
	if FileAccess.file_exists(data.path_join("mondes-dossiers.json")) and not FileAccess.file_exists(data.path_join(Layout.PLAN)):
		wanted.Plage = "default/Souvenirs: été"
	for name: String in ["Secret", "Coffre"]:
		if _on_disk()[ids[name]][0].begins_with("mondes-securises/"):
			wanted[name] = "secure/" if name == "Secret" else "secure/Souvenirs: été"
	return wanted

# Le jeu principal n'est pas une instance : jamais touché, octet pour octet.
func _main_game() -> void:
	_build()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(data.path_join(Folders.INSTANCE)))
	var main := place.path_join("app_userdata/OrbMeka")
	_copy_all(data, main)
	var before := _everything(main)
	for version: String in [NEW, OLD, "0.0.5.20"]:
		check(Layout.arrange(main, version) and Layout.settle(main), "main game, %s: nothing to do" % version)
		check(Layout.settled(main, version), "main game, %s: always settled" % version)
	check(_everything(main) == before, "main game: every byte is the same")
	var catalog := Shelves.open(main.path_join("worlds.json"))
	check(not catalog.get("places") is Dictionary, "main game: still the three lists")
	check(not Folders.on(main) and not Folders.once(main) and _everything(main.path_join("mondes-versions")).size() > 0, "main game: no real folder there")

# --- Mesures ---

func _measure() -> void:
	var shelves := _old()
	var many := 84 if "_measure" in OS.get_cmdline_user_args() else 6
	for number in range(many):
		var list: String = ["default", "default", "versions", "secure"][number % 4]
		var catalog: Catalog = shelves.catalogs[list]
		var item := catalog.create_world("Monde %d" % number, "42", Catalog.MODE_DEFAULT, false, Generation.defaults() if list != "versions" else _generation(30))
		var folder := catalog.world_folder(item.id)
		_play(folder, "monde %d" % number)
		for zone in range(20):
			_write(folder.path_join("zones/zone_%d_1_1.bin" % zone), "zone %d du monde %d " % [zone, number] + "x".repeat(2000))
		ids[item.name] = item.id
		files[item.id] = _files(folder)
		if number % 8 < 4:
			if shelves.folders[list].is_empty():
				shelves.create_folder(list, "Lot")
			shelves.put_in_folder(item.id, "Lot")
	check(files.size() == many, "%d worlds in the three lists" % many)
	var time := func(action: Callable) -> float:
		var start := Time.get_ticks_usec()
		action.call()
		return (Time.get_ticks_usec() - start) / 1000.0
	var settled := []
	var arranged := []
	for version: String in [NEW, OLD, NEW, OLD]:
		arranged.append(time.call(func() -> void: _change(version)))
		clean(_whole(), "%d worlds to %s: nothing lost" % [many, version])
		settled.append(time.call(func() -> void: check(Layout.settled(data, version), "%d worlds: ready for %s" % [many, version])))
	_change(NEW)
	var opening: Array = [time.call(func() -> void: _tree()), time.call(func() -> void: _tree())]
	print("MESURE: %d mondes de 24 fichiers. Ranger (ms) : 0.1.3.3 → 0.1.3.4 avec les premières copies %d, retour %d, aller %d, retour %d. settled (ms) : %s. Ouvrir les dossiers : %d ms, puis %d ms." % ([many] + arranged + [", ".join(settled.map(func(ms: float) -> String: return "%.1f" % ms))] + opening))
	check(settled.max() < 500.0, "settled stays fast")
