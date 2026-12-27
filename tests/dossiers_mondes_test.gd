extends SceneTree
# 0.1.3.4 (#441) : les vrais dossiers de mondes d'une instance. Un seul but : aucun monde perdu, caché, recréé vide, mélangé ou renommé à tort, quoi que fasse
# le joueur dans le jeu ou dans l'explorateur, et même si tout s'arrête au milieu. Tout se passe dans un dossier d'essai (jamais user://).
# Après chaque action, _look relit tout comme un jeu qui vient de s'ouvrir, et compare (_problem).
const Shelves = preload("res://scripts/world/world_shelves.gd")
const Tree_ = preload("res://scripts/world/world_tree.gd")
const Copies = preload("res://scripts/world/world_copies.gd")
const Metadata = preload("res://scripts/world/world_metadata.gd")
const Store = preload("res://scripts/world/world_store.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const Layout = preload("res://scripts/world/world_layout.gd")
const Zones = preload("res://scripts/terrain/world_zones.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Essais = preload("res://tools/essais.gd")
const NOW := "0.1.3.6"
const MAIN_NAME := "Versions sécurisées"
var failures := 0
var checks := 0
# Un dossier par programme : deux essais lancés en même temps ne se mélangent pas.
var essai := "dossiers-mondes-%d" % OS.get_process_id()
var place := ""
var data := ""
var index_path := ""
var top := ""
# Ce que chaque monde doit toujours contenir : {identifiant: ce qu'on y a joué}.
var marks := {}

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)
	else:
		print("PASS: " + label)

func _initialize() -> void:
	call_deferred("_run")

# Ce qui est abîmé, coupé au milieu ou repris d'une copie : tests/dossiers_mondes_abimes_test.gd.
func _parts() -> Array:
	return [_creating, _settings, _unknown_settings, _moving, _renaming, _duplicating, _deleting, _folders, _folder_names, _refused_names, _refused_names_in_lists, _links, _properties, _old_worlds, _shelf,
		_seen_renamed, _seen_copied, _seen_inside, _seen_inside_named, _seen_mixed, _seen_swapped, _seen_moved, _seen_gone, _seen_late, _player_files, _hidden, _deep, _sent, _measure]

func _run() -> void:
	var real_root: String = Launcher.root
	var real_version := Metadata.game_version()
	for part: Callable in _parts():
		_fresh()
		var start := Time.get_ticks_msec()
		part.call()
		print("TEMPS %s : %d ms" % [part.get_method(), Time.get_ticks_msec() - start])
	Launcher.root = real_root
	ProjectSettings.set_setting("application/config/version", real_version)
	_fresh()
	Essais.effacer(essai)
	check(not DirAccess.dir_exists_absolute(place), "nothing is left behind")
	print("RESULT: %d world folders checks, %d failures" % [checks, failures])
	quit(failures)

# --- Outils ---

func _fresh() -> void:
	place = Essais.dossier(essai)
	data = place.path_join("instance")
	index_path = data.path_join("worlds.json")
	top = data.path_join("mondes")
	marks = {}
	Launcher.root = place.path_join("launcher")
	ProjectSettings.set_setting("application/config/version", NOW)
	_write(data.path_join("instance.json"), JSON.stringify({"version": NOW, "creation": "2026-12-25T10:00:00", "rangement": 1}))

# Un jeu qui vient de s'ouvrir : rien en mémoire.
func _open() -> Tree_:
	Folders._kept = {}
	return Shelves.open(index_path)

func _write(path: String, text: String) -> void:
	_dir(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func _text(path: String) -> String:
	return FileAccess.get_file_as_string(path)

func _dir(path: String) -> void:
	Folders.Files.make_dirs(path)

func _json(path: String) -> Dictionary:
	return Folders.read(path)

# Ce que fait l'explorateur : déplacer ou renommer.
func _shift(from: String, to: String) -> void:
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(from), ProjectSettings.globalize_path(to)) != OK:
		push_error("test: « %s » not moved" % from)

func _remove(path: String) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _edit(path: String, change: Callable) -> void:
	var content := _json(path)
	change.call(content)
	_write(path, JSON.stringify(content, "\t", true, true))

func _play(folder: String, words: String) -> void:
	_write(folder.path_join("joueur.json"), JSON.stringify({"position": [1, 2, 3], "note": words}))
	_write(folder.path_join("objets.json"), JSON.stringify({"objets": words}))
	_write(folder.path_join("eau/lacs.json"), "{}")
	_write(folder.path_join("zones/zone_0_0_0.bin"), "terrain de " + words)
	Metadata.opened(folder)

# Un monde déjà joué, dans ce dossier ; renvoie son identifiant.
func _world(tree: Tree_, name: String, where := "", options := {}) -> String:
	tree.create_in = where
	var item: Dictionary = tree.create_world(name, "42", Tree_.MODE_DEFAULT, false, options if not options.is_empty() else Generation.defaults())
	tree.create_in = ""
	if item.is_empty():
		push_error("test: « %s » not created: %s" % [name, tree.last_error])
		return ""
	_play(tree.world_folder(item.id), "début de " + name)
	marks[item.id] = "début de " + name
	return item.id

func _old() -> Dictionary:
	var options := Generation.defaults()
	options.version = Generation.VERSION - 1
	return options

# Tous les fichiers d'un dossier : chemin → contenu.
func _files(folder: String, inside := "") -> Dictionary:
	var result := {}
	var here := folder.path_join(inside) if not inside.is_empty() else folder
	for name in DirAccess.get_files_at(here):
		result[inside.path_join(name) if not inside.is_empty() else name] = FileAccess.get_file_as_bytes(here.path_join(name))
	for name in DirAccess.get_directories_at(here):
		result.merge(_files(folder, inside.path_join(name) if not inside.is_empty() else name))
	return result

# Sans monde.json, dont le nom ou la place peut changer.
func _played(folder: String) -> Dictionary:
	var result := _files(folder)
	for name: String in result.keys():
		if name.begins_with(Store.BASE_FILE) or name == Copies.NOTE:
			result.erase(name)
	return result

func _named(tree: Tree_, name: String) -> Array:
	return tree.worlds.filter(func(item: Dictionary) -> bool: return item.name == name)

func _blocked(tree: Tree_, why: String) -> Array:
	return tree.blocked.filter(func(each: Dictionary) -> bool: return each.why == why)

func _listed() -> Array:
	return _json(index_path).get("worlds", []).map(func(line: Variant) -> String: return str(line.get("id")) if line is Dictionary else "?")

# Ce que compte le launcher de la 0.1.3.3 (instances.gd : count_worlds).
func _counted_before() -> int:
	var count := 0
	for name in ["worlds.json", "mondes-securises.json", "mondes-versions.json"]:
		var worlds: Variant = _json(data.path_join(name)).get("worlds")
		count += worlds.size() if worlds is Array else 0
	return count

func _why(tree: Tree_) -> String:
	return " [%s]" % tree.last_error if not tree.last_error.is_empty() else ""

# Ce qui ne va pas entre ce que le jeu croit (tree), le disque, et un jeu qui s'ouvre ; "" : tout va bien.
func _problem(tree: Tree_) -> String:
	# La première lecture range ce qui a changé ; la suivante ne touche plus à rien.
	_open()
	var before := _files(data)
	var again := _open()
	var after := _files(data)
	for path: String in after:
		if before.get(path) != after[path]:
			return "reading again changed « %s »" % path
	if before.size() != after.size():
		return "reading again removed a file"
	for id: String in marks:
		var folder := again.world_folder(id)
		if folder.is_empty():
			return "world « %s » is gone" % marks[id]
		if _json(folder.path_join("joueur.json")).get("note") != marks[id] or _text(folder.path_join("zones/zone_0_0_0.bin")) != "terrain de " + str(marks[id]):
			return "world « %s » is empty or mixed up" % marks[id]
	if tree.worlds.size() != again.worlds.size() or tree.blocked.size() != again.blocked.size():
		return "%d + %d worlds in memory, %d + %d on the disk" % [tree.worlds.size(), tree.blocked.size(), again.worlds.size(), again.blocked.size()]
	for item: Dictionary in tree.worlds:
		var other := again.find_world(item.id)
		if other.is_empty() or other.name != item.name or tree.places[item.id] != again.places[item.id] or tree.world_folder(item.id) != again.world_folder(item.id):
			return "« %s » (%s) is read as « %s » (%s)" % [item.name, tree.places[item.id], other.get("name", "nothing"), again.places.get(item.id, "")]
		if not Store.same_json(Store.full_base(item), Store.full_base(other)):
			return "« %s » has other settings" % item.name
	if tree.folders != again.folders or tree.stays != again.stays:
		return "folders differ: %s / %s" % [tree.folders, again.folders]
	var lines: Variant = _json(index_path).get("worlds")
	if not lines is Array:
		return "no worlds.json"
	for line: Dictionary in lines:
		if again.places.get(line.id, "") != "":
			return "worlds.json names « %s », which is in a folder" % line.name
		if _blocked(again, "lost").all(func(each: Dictionary) -> bool: return each.id != line.id) and not DirAccess.dir_exists_absolute(top.path_join(str(line.folder))):
			return "worlds.json names « %s », without its folder" % line.name
	var names: Variant = _json(data.path_join(Folders.NAMES)).get("worlds", [])
	if not names is Array or names.any(func(each: Variant) -> bool: return not each is String):
		return "mondes-versions.json holds more than names"
	if _counted_before() != again.worlds.size() + again.blocked.size():
		return "the 0.1.3.3 launcher counts %d worlds instead of %d" % [_counted_before(), again.worlds.size() + again.blocked.size()]
	if FileAccess.file_exists(index_path + ".tmp"):
		return "a half-written file is left"
	return ""

func _look(tree: Tree_, label: String) -> void:
	var wrong := _problem(tree)
	check(wrong.is_empty(), label + " — nothing lost" + (": " + wrong if not wrong.is_empty() else ""))

# --- Dans le jeu ---

func _creating() -> void:
	var tree := _open()
	check(tree.get_script() == Tree_ and tree.worlds.is_empty() and tree.folders.is_empty(), "an instance in 0.1.3.4 opens with real folders")
	check(FileAccess.file_exists(top.path_join(Folders.NOTE)), "mondes/ is marked as arranged this way")
	var first := _world(tree, "T1")
	check(tree.create_folder("", "Souvenirs") == "Souvenirs" and tree.create_folder("Souvenirs", "Été") == "Souvenirs/Été", "a folder, and one inside")
	var second := _world(tree, "T2", "Souvenirs/Été")
	check(FileAccess.file_exists(top.path_join("T1/monde.json")) and FileAccess.file_exists(top.path_join("Souvenirs/Été/T2/monde.json")), "each world is where it was created")
	check(_listed() == [first] and _json(data.path_join(Folders.NAMES)).worlds == ["Souvenirs › Été › T2"], "the list names the first, the names file the second")
	_look(tree, "created")
	var again := _open()
	check(again.worlds_in("").size() == 1 and again.worlds_in("Souvenirs").is_empty() and again.worlds_in("Souvenirs/Été").size() == 1 and again.count_in("Souvenirs") == 1 and again.count_in("") == 2, "counted where they are")
	check(again.next_auto_name() == "T3", "the next automatic name knows the worlds in folders")
	again.create_in = "Souvenirs"
	check(again.create_world("t2").is_empty() and again.create_world("T1").is_empty() and again.worlds.size() == 2, "one name, one world, even in another folder")
	again.create_in = "Ailleurs"
	check(again.create_world("Perdu").is_empty() and not DirAccess.dir_exists_absolute(top.path_join("Ailleurs")), "no world in a folder that is not there")
	again.create_in = "T1"
	check(again.create_world("Dedans").is_empty() and not DirAccess.dir_exists_absolute(top.path_join("T1/Dedans")), "no world inside a world")
	# Ce nom de dossier est déjà pris sur le disque par un dossier du joueur.
	_write(top.path_join("Photos/lac.png"), "image")
	again = _open()
	var photo := _world(again, "Photos")
	check(again.world_folder(photo) == top.path_join("Photos (2)") and _text(top.path_join("Photos/lac.png")) == "image", "a world never takes a folder of the player")
	_look(again, "beside a folder of the player")
	# Les noms de ce que contient un monde sont refusés (demande de l'utilisateur, 25.12).
	for name: String in ["copies", "zones", "eau", "Copies", " ZONES ", "Eau"]:
		for where in ["", "Souvenirs"]:
			again.create_in = where
			check(again.create_world(name).is_empty() and again.last_error == "« %s » est réservé au jeu : essayez « %s- »." % [name.strip_edges(), name.strip_edges()], "no new world named « %s » in « %s »: %s" % [name, where, again.last_error])
		again.create_in = ""
		check(not again.rename_world(first, name) and again.last_error.contains("réservé") and again.find_world(first).name == "T1", "nor renamed to it")
	check(again.worlds.size() == 3 and DirAccess.get_directories_at(top).size() == 4, "nothing was made")
	var near := _world(again, "copies-")
	check(again.rename_world(near, "zones-") and again.rename_world(near, "eau.") and not again.world_folder(near).get_file().to_lower() in ["eau", "zones", "copies"], "« copies- », « zones- » and « eau. » are accepted, the folder never takes the name (%s)" % again.world_folder(near).get_file())
	_look(again, "names close to them")
	# Des mondes qui portaient déjà ces noms, faits par une autre version : ils les gardent.
	var odd := _world(again, "Bizarre")
	var inner := _world(again, "Étrange", "Souvenirs")
	_shift(top.path_join("Bizarre"), top.path_join("copies"))
	_shift(top.path_join("Souvenirs/Étrange"), top.path_join("Souvenirs/Zones"))
	again = _open()
	check(again.find_world(odd).get("name") == "copies" and again.find_world(inner).get("name") == "Zones" and again.places.get(inner) == "Souvenirs", "worlds that already have these names keep them")
	Copies.make(again.world_folder(odd), again.find_world(odd))
	_look(again, "worlds named « copies » and « Zones »")
	check(second in again.places and again.set_time_option(odd, "difficulty", "facile") and again.put(odd, "Souvenirs") and again.put(inner, "") and again.put(odd, "") and Copies.count(again.world_folder(odd)) == 1, "they are worlds like the others")
	_look(again, "moved")
	check(again.find_world(odd).name == "copies" and again.rename_world(odd, "Normal") and again.world_folder(odd) == top.path_join("Normal"), "and can take another name")
	_look(again, "renamed")

func _settings() -> void:
	var tree := _open()
	tree.create_folder("", "Souvenirs")
	for where in ["", "Souvenirs"]:
		var id := _world(tree, "Réglé " + where, where)
		var label := "in a folder" if not where.is_empty() else "in mondes/"
		check(tree.set_game_mode(id, "survival") and _open().find_world(id).get("creative_used", false) == false, "a new Survival world was never in Creative, " + label)
		check(tree.set_death_items(id, "keep") and tree.set_time_option(id, "day_length", "61") and tree.set_time_option(id, "difficulty", "facile") and tree.set_time_option(id, "catch_up", "no"), "settings " + label)
		check(tree.set_rules(id, {"faim": 0.123456789012345}) and tree.set_attributes(id, {"vitesse": 1.7}) and tree.enable_developer_mode(id) and tree.disable_developer_mode(id), "rules and attributes " + label)
		_look(tree, "settings " + label)
		var item := _open().find_world(id)
		check(item.game_mode == "survival" and item.death_items == "keep" and item.day_length == "61" and item.difficulty == "facile" and item.catch_up == "no" and item.rules == {"faim": 0.123456789012345}
				and item.attributes == {"vitesse": 1.7} and item.mode == "default" and item.developer_used and item.seed == 42 and item.animals == tree.find_world(id).animals, "all of them are read again, " + label)
	# Sans la liste : monde.json seul dit tout.
	var before := _open()
	_remove(index_path)
	var after := _open()
	check(before.worlds.size() == 2 and before.worlds.all(func(item: Dictionary) -> bool: return Store.same_json(Store.full_base(item), Store.full_base(after.find_world(item.id)))), "without worlds.json, monde.json still knows everything")

# Une version plus récente a écrit des réglages que celle-ci ne connaît pas.
func _unknown_settings() -> void:
	var tree := _open()
	tree.create_folder("", "Souvenirs")
	for where in ["", "Souvenirs"]:
		var label := "in a folder" if not where.is_empty() else "in mondes/"
		var id := _world(tree, "Futur " + where, where)
		var base: String = tree.world_folder(id).path_join(Store.BASE_FILE)
		_edit(base, func(content: Dictionary) -> void:
			content.climat = {"vent": 0.25, "pluie": [1, "a"]}
			content[Store.OTHERS] = {"saison": "été"})
		if where.is_empty():
			_edit(index_path, func(content: Dictionary) -> void: content.worlds[0].profil = "Léa")
		tree = _open()
		check(tree.set_time_option(id, "difficulty", "facile") and tree.rename_world(id, "Renommé " + where), "changed " + label)
		var content := _json(tree.world_folder(id).path_join(Store.BASE_FILE))
		check(content.climat == {"vent": 0.25, "pluie": [1.0, "a"]} and content[Store.OTHERS].saison == "été" and (not where.is_empty() or content[Store.OTHERS].profil == "Léa"), "unknown settings stay in monde.json, " + label)
		_look(tree, "unknown settings " + label)
		var to := "Souvenirs" if where.is_empty() else ""
		check(tree.put(id, to) and _json(tree.world_folder(id).path_join(Store.BASE_FILE)).get("climat") == {"vent": 0.25, "pluie": [1.0, "a"]}, "and follow the world, from " + label)
		var twin := tree.duplicate_world(id)
		marks[twin.id] = marks[id]
		content = _json(tree.world_folder(twin.id).path_join(Store.BASE_FILE))
		check(content.get(Store.OTHERS, {}).get("saison") == "été", "a duplicate has the settings of the list, " + label)
		check(content.get("climat") == {"vent": 0.25, "pluie": [1.0, "a"]}, "a duplicate has the unknown settings of monde.json too, " + label)
		_look(tree, "unknown settings, moved and duplicated, " + label)
	# Un choix de plus dans un réglage connu : seulement lire ne l'efface pas.
	var other := _world(tree, "Autre choix", "Souvenirs")
	var file: String = tree.world_folder(other).path_join(Store.BASE_FILE)
	_edit(file, func(content: Dictionary) -> void: content.difficulte = "cauchemar")
	tree = _open()
	check(not tree.find_world(other).is_empty() and _json(file).difficulte == "cauchemar", "only reading a world does not reset a choice of a newer version")
	# Un terrain plus récent : montré, intact, là où il est.
	for where in ["", "Souvenirs"]:
		var label := "in a folder" if not where.is_empty() else "in mondes/"
		var id := _world(tree, "Demain " + where, where)
		marks.erase(id)
		file = tree.world_folder(id).path_join(Store.BASE_FILE)
		_edit(file, func(content: Dictionary) -> void: content.generation.version = Generation.VERSION + 1)
		if where.is_empty():
			_edit(index_path, func(content: Dictionary) -> void:
				for line: Dictionary in content.worlds:
					if line.id == id:
						line.generation.version = Generation.VERSION + 1
						line.reglage_de_demain = 1)
		var bytes := _files(tree.world_folder(id))
		var folder := tree.world_folder(id)
		tree = _open()
		var seen := _blocked(tree, "future").filter(func(each: Dictionary) -> bool: return each.id == id)
		check(seen.size() == 1 and seen[0].name.begins_with("Demain"), "a world of a newer game is shown, " + label)
		check(_files(folder) == bytes, "and not touched, " + label)
		_look(tree, "a world of a newer game " + label)
		check(tree.find_world(id).is_empty() and not tree.delete_world(id) and _files(folder) == bytes, "it cannot be opened nor deleted here, " + label)
		if where.is_empty():
			check(id in _listed(), "its line stays in worlds.json, with what only the list knows")
	var there := tree.count_in("Souvenirs")
	check(tree.put(_blocked(tree, "future")[0].id, "") and tree.count_in("") >= there, "it can still be put elsewhere")
	_look(tree, "a newer world, moved")

func _moving() -> void:
	var tree := _open()
	var id := _world(tree, "Voyageur")
	var other := _world(tree, "Autre")
	for name in ["A", "B"]:
		tree.create_folder("", name)
	tree.create_folder("A", "C")
	var files := _played(tree.world_folder(id))
	for to in ["A", "A/C", "B", "", "A/C", ""]:
		check(tree.put(id, to) and tree.places[id] == to and _played(tree.world_folder(id)) == files, "moved to « %s »" % to + _why(tree))
		check((id in _listed()) == to.is_empty() and other in _listed(), "in the list only in mondes/")
		_look(tree, "moved to « %s »" % to)
	check(tree.put(id, "") and not tree.put(id, "Nulle part") and tree.places[id] == "" and not tree.put("999", "A") and not tree.last_error.is_empty(), "an unknown folder or world is refused")
	check(not tree.put(id, "Autre") and not tree.put(id, "Voyageur"), "a world is not a folder")
	# Le même nom de dossier là-bas (un dossier du joueur) : rien d'écrasé, le monde garde son nom.
	_write(top.path_join("A/Voyageur/note.txt"), "à moi")
	tree = _open()
	check(tree.put(id, "A") and tree.world_folder(id) == top.path_join("A/Voyageur (2)") and _text(top.path_join("A/Voyageur/note.txt")) == "à moi", "the place is taken: beside it")
	check(_open().find_world(id).name == "Voyageur", "and the world keeps its name")
	_look(tree, "beside another folder")

func _renaming() -> void:
	var tree := _open()
	tree.create_folder("", "Souvenirs")
	for where in ["", "Souvenirs"]:
		var label := "in a folder" if not where.is_empty() else "in mondes/"
		var id := _world(tree, "Avant " + where, where)
		Copies.make(tree.world_folder(id), tree.find_world(id))
		check(tree.rename_world(id, "Île : n°1 / été? " + where) and tree.find_world(id).name == ("Île : n°1 / été? " + where).strip_edges(), "any name, " + label)
		_look(tree, "a name Windows refuses, " + label)
		check(tree.rename_world(id, "CON") and tree.rename_world(id, "Après" + where), "renamed, " + label)
		check(tree.rename_world(id, "APRÈS" + where) and DirAccess.get_directories_at(top.path_join(where) if not where.is_empty() else top).has("APRÈS" + where), "only capital letters, " + label)
		check(Copies.count(tree.world_folder(id)) == 1, "its copies follow, " + label)
		_look(tree, "renamed " + label)
	var third := _world(tree, "Troisième")
	check(not tree.rename_world(third, "aprèssouvenirs") and not tree.rename_world(third, "  ") and not tree.rename_world("12", "X") and tree.find_world(third).name == "Troisième", "a taken name, an empty one, an unknown world: refused")
	_look(tree, "renaming refused")

func _duplicating() -> void:
	var tree := _open()
	tree.create_folder("", "Souvenirs")
	tree.create_folder("Souvenirs", "Été")
	var id := _world(tree, "Modèle", "Souvenirs/Été")
	tree.set_rules(id, {"faim": 0.5})
	Copies.make(tree.world_folder(id), tree.find_world(id))
	var twin := tree.duplicate_world(id)
	marks[twin.id] = marks[id]
	check(twin.name == "Modèle (copie)" and tree.places[twin.id] == "Souvenirs/Été" and twin.rules == {"faim": 0.5} and Copies.count(tree.world_folder(twin.id)) == 0, "a duplicate goes beside the original, without its copies")
	_look(tree, "duplicated")
	var away := tree.duplicate_to(id, "")
	marks[away.id] = marks[id]
	check(away.name == "Modèle (copie 2)" and tree.places[away.id] == "" and away.id in _listed() and tree.create_in == "", "or in mondes/")
	_look(tree, "duplicated elsewhere")
	check(tree.duplicate_to(id, "Nulle part").is_empty() and tree.duplicate_world("77").is_empty() and tree.worlds.size() == 3, "never in a folder that is not there")
	_look(tree, "duplicate refused")

func _deleting() -> void:
	var tree := _open()
	tree.create_folder("", "Souvenirs")
	var kept := _world(tree, "Gardé", "Souvenirs")
	for where in ["", "Souvenirs"]:
		var id := _world(tree, "À jeter " + where, where)
		var folder := tree.world_folder(id)
		check(tree.delete_world(id) and not DirAccess.dir_exists_absolute(folder), "deleted from « %s »" % where)
		marks.erase(id)
		_look(tree, "deleted from « %s »" % where)
	check(not tree.delete_world("12") and not tree.delete_world("") and tree.worlds.size() == 1 and DirAccess.dir_exists_absolute(tree.world_folder(kept)), "an unknown world deletes nothing")
	# Protégé, aussi par le dossier du dessus.
	tree.create_folder("Souvenirs", "Dedans")
	var deep := _world(tree, "Au fond", "Souvenirs/Dedans")
	tree.set_guard("Souvenirs", true)
	for id: String in [kept, deep]:
		check(not tree.delete_world(id) and not tree.delete_world(id, true) and tree.last_error.contains("protégé"), "a protected world is never deleted")
	_look(tree, "protected")
	tree.set_guard("Souvenirs", false)
	check(tree.delete_world(deep), "no longer protected: possible again")
	marks.erase(deep)
	_look(tree, "after protection")

func _folders() -> void:
	var tree := _open()
	var ids := {}
	tree.create_folder("", "Un")
	tree.create_folder("Un", "Deux")
	tree.create_folder("Un/Deux", "Trois")
	tree.create_folder("", "Un bis")
	for where in ["", "Un", "Un/Deux", "Un/Deux/Trois", "Un bis"]:
		ids[where] = _world(tree, "M " + where.replace("/", " "), where)
	check(tree.folders_in("").map(func(each: Dictionary) -> String: return each.path) == ["Un", "Un bis"] and tree.folders_in("Un").size() == 1, "folders in order")
	_look(tree, "folders")
	# Windows ne fait pas de différence entre majuscules et minuscules ; GitHub (Linux), si.
	var windows := OS.has_feature("windows")
	check(tree.create_folder("", "un" if windows else "Un").is_empty() and tree.create_folder("Un", "DEUX" if windows else "Deux").is_empty() and tree.create_folder("", "M ").is_empty(), "a name already there, whatever the capital letters")
	check(tree.create_folder("Nulle part", "X").is_empty() or tree.folder_named("Nulle part/X").path == "Nulle part/X", "an unknown parent does no harm")
	tree = _open()
	check(tree.arrange_folder("Un", "Premier", "") == "Premier" and tree.places[ids["Un/Deux/Trois"]] == "Premier/Deux/Trois" and tree.places[ids["Un bis"]] == "Un bis", "a renamed folder takes its worlds, not its neighbour's")
	_look(tree, "folder renamed")
	check(tree.arrange_folder("Premier", "PREMIER", "") == "PREMIER" and "PREMIER" in DirAccess.get_directories_at(top), "only capital letters")
	_look(tree, "folder in capital letters")
	check(tree.arrange_folder("PREMIER/Deux", "Deux", "Un bis") == "Un bis/Deux", "moved into another")
	_look(tree, "folder moved")
	check(tree.arrange_folder("Un bis/Deux/Trois", "Haut", "") == "Haut", "renamed and moved at once")
	_look(tree, "folder moved up")
	for wrong: Array in [["Un bis", "Un bis", "Un bis"], ["Un bis", "X", "Un bis/Deux"], ["Absent", "X", ""], ["Haut", "Haut", "Absent"], ["Haut", "un BIS" if windows else "Un bis", ""], ["Haut", "copies", ""], ["Haut", "a/b", ""]]:
		check(tree.arrange_folder(wrong[0], wrong[1], wrong[2]).is_empty() and not tree.last_error.is_empty(), "refused: %s" % [wrong])
	_look(tree, "refused moves")
	# Le dossier ouvert à l'écran suit.
	tree.create_in = "Un bis/Deux"
	tree.arrange_folder("Un bis", "Autre", "")
	check(tree.create_in == "Autre/Deux", "the open folder follows")
	tree.create_in = ""
	for path in ["PREMIER", "Autre", "Autre/Deux", "Haut"]:
		check(not tree.delete_folder(path) and not tree.last_error.is_empty(), "« %s » holds a world: not deleted" % path)
	tree.create_folder("", "Vide")
	tree.create_folder("Vide", "Vide aussi")
	tree.set_guard("Vide", true)
	check(tree.delete_folder("Vide") and not DirAccess.dir_exists_absolute(top.path_join("Vide")) and not tree.delete_folder("Vide") and not tree.delete_folder(""), "an empty one goes, once")
	tree.create_folder("", "Notes")
	_write(top.path_join("Notes/Sous/idées.txt"), "à moi")
	check(not tree.delete_folder("Notes") and _text(top.path_join("Notes/Sous/idées.txt")) == "à moi", "a file of the player keeps its folder")
	# Un monde arrivé par l'explorateur depuis la dernière lecture.
	tree.create_folder("", "Tard")
	_shift(tree.world_folder(ids["Haut"] if ids.has("Haut") else ids["Un/Deux/Trois"]), top.path_join("Tard/Arrivé"))
	check(not tree.delete_folder("Tard") and FileAccess.file_exists(top.path_join("Tard/Arrivé/monde.json")), "a world that has just arrived is not deleted with it")
	_look(_open(), "after folders")

func _folder_names() -> void:
	var tree := _open()
	for name: String in ["copies", "Copies", " COPIES ", "zones", "Eau", "CON", "con", "nul.txt", "COM1", "lpt9", "a/b", "a\\b", "..", ".", ".caché", "fin.", "fin. ", "a:b", "a*b", "a?b", "a\"b", "a|b", "a<b", "a>b", "", "   ", "x".repeat(33)]:
		check(tree.create_folder("", name).is_empty() and not tree.last_error.is_empty(), "refused: « %s »" % name)
	check(tree.folders.is_empty() and DirAccess.get_directories_at(top).is_empty(), "nothing was made")
	for name: String in ["mondes", "zones-", "Été d'août (2)", "é".repeat(32), "copies 2", "console", "a.b", "T5 #1 ✨"]:
		check(tree.create_folder("", name) == name, "accepted: « %s »" % name + _why(tree))
	# Un dossier du joueur qui s'appelle déjà « zones » et « eau », fait dans l'explorateur.
	_dir(top.path_join("zones/eau"))
	tree = _open()
	var id := _world(tree, "Dans zones", "zones/eau")
	var other := _world(tree, "Dans mondes", "mondes")
	Copies.make(tree.world_folder(other), tree.find_world(other))
	check(Copies.count(tree.world_folder(other)) == 1 and Copies.home(tree.world_folder(other)).begins_with(data.path_join("copie-des-mondes/")), "a folder named « mondes » does not mislead the copies")
	check(tree.places.get(id) == "zones/eau", "a folder named « zones » is a folder")
	check(tree.arrange_folder("mondes", "eau", "").is_empty() and tree.last_error.contains("réservé") and tree.arrange_folder("zones", "Vraies zones", "") == "Vraies zones", "no folder is renamed to it, one that has it can take another")
	_look(tree, "odd folder names")

# Ce que le jeu enregistre quand on creuse : une zone, l'eau. Jamais à une adresse vide, qui serait le dossier du projet.
func _digs(folder: String) -> bool:
	var zone := folder.path_join("zones/zone_5_0_5.bin")
	return Essais.dedans(folder, place) and Zones.write_zone(zone, Zones.zone_data(Vector3i(5, 0, 5), [[1, 2, 3, 8]], [])) and Zones.read_zone(zone).has("data") \
		and Store.write_json(folder.path_join("eau/cases.json"), {"format": 1}) and not _json(folder.path_join("eau/cases.json")).is_empty()

# Un monde renommé « nul.1 » par une version d'avant la 0.1.3.6 : son dossier est « nul.1_ ». L'eau n'y a pas encore bougé : eau/ reste à faire.
func _named_before(folder: String, name: String, list := "", called := "") -> String:
	if called.is_empty():
		called = name + "_"
	var after := folder.get_base_dir().path_join(called)
	if Essais.dedans(folder, place):
		Store.delete_folder(folder.path_join("eau"))
	_edit(folder.path_join("monde.json"), func(base: Dictionary) -> void:
		base.nom = name
		if base.has("dossier"):
			base.dossier = called)
	if not list.is_empty():
		_edit(list, func(content: Dictionary) -> void:
			for line: Dictionary in content.worlds:
				if line.folder == folder.get_file():
					line.merge({"name": name, "folder": called}, true))
	_shift(folder, after)
	return after

# 0.1.3.6 : les noms que le moteur refuse à un dossier (aux, con, nul, com1…), même suivis d'un point : rien de ce qu'on creusait dans « nul.1 » ne s'enregistrait.
func _refused_names() -> void:
	var tree := _open()
	tree.create_folder("", "Souvenirs")
	for names: Array in [["nul.1", "nul.2"], ["Aux. champs", "Aux. prés"], ["COM0", "LPT0"], ["Con." + "x".repeat(44), "Prn." + "y".repeat(44)]]:
		check(_digs(tree.world_folder(_world(tree, names[0]))), "a new world « %s » keeps what is dug" % names[0])
		# Jamais creusé avant : zones/ reste à faire.
		tree.create_in = "Souvenirs"
		var id: String = tree.create_world("Avant " + names[1].left(8), "42").id
		tree.create_in = ""
		check(tree.rename_world(id, names[1]) and _digs(tree.world_folder(id)) and tree.find_world(id).name == names[1], "renamed « %s », it does too" % names[1])
	check(tree.world_folder(_named(tree, "nul.1")[0].id).get_file() == "_nul.1", "« nul.1 » is in « _nul.1 »")
	for name: String in ["Aux", "Aux champs"]:
		check(tree.world_folder(_world(tree, name)).get_file() == ("Aux_" if name == "Aux" else name), "« %s » has the same folder as before" % name)
	_look(tree, "names that Windows refuses")
	# Déjà nommés ainsi par une version d'avant : montrés sous leur nom, et tout s'y enregistre.
	var old := {_world(tree, "Vieux haut"): "nul.3", _world(tree, "Vieux rangé", "Souvenirs"): "Aux. bois", _world(tree, "De l'explorateur", "Souvenirs"): "Con.b"}
	for id: String in old:
		var folder := _named_before(tree.world_folder(id), old[id], index_path)
		if old[id] == "Con.b":
			_edit(folder.path_join("monde.json"), func(base: Dictionary) -> void: base.erase("dossier"))
	tree = _open()
	for id: String in old:
		check(tree.find_world(id).name == old[id] and tree.world_folder(id).get_file() == old[id] + "_", "« %s », named by an older version, is shown under its name" % old[id])
		check(_digs(tree.world_folder(id)) and not Copies.make(tree.world_folder(id), tree.find_world(id)).is_empty(), "it keeps what is dug, and can be copied: « %s » [%s]" % [old[id], Copies.last_error])
	_look(tree, "named by an older version")
	# Ouvert, il quitte ce nom ; un autre monde n'en a pas besoin.
	var files := _files(data)
	tree.leave_refused_name(_named(tree, "nul.1")[0].id)
	check(_files(data) == files, "a world with a good folder does not move")
	for id: String in old:
		var before := _played(tree.world_folder(id))
		tree.leave_refused_name(id)
		check(tree.world_folder(id).get_file() == "_" + old[id] and tree.find_world(id).name == old[id] and _played(tree.world_folder(id)) == before and Copies.count(tree.world_folder(id)) == 1, "opened, its folder is « _%s », the rest is the same" % old[id])
	_look(tree, "after opening")
	# « ... suite » : une espace restait devant le nom de son dossier, refusé lui aussi à la lecture d'une liste.
	var spaced := _world(tree, "Suite", "Souvenirs")
	_edit(_named_before(tree.world_folder(spaced), "... suite", index_path, " suite").path_join("monde.json"), func(base: Dictionary) -> void: base.erase("dossier"))
	tree = _open()
	check(tree.find_world(spaced).name == "... suite" and tree.world_folder(spaced).get_file() == " suite" and Store.valid_folder_name(" suite") and Store.clean_folder_name("... suite") == "suite", "« ... suite » keeps its name")
	# Un dossier de mondes nommé ainsi par la 0.1.3.4 ou la 0.1.3.5.
	check(Layout.folder_name("Aux. été") == "_Aux. été" and Layout.folder_name("Aux") == "Aux_", "a folder made from an old list has a good name")
	_shift(top.path_join("Souvenirs"), top.path_join("Aux. été_"))
	tree = _open()
	check(tree.worlds_in("Aux. été_").size() == 7 and tree.worlds_in("Aux. été_").all(func(item: Dictionary) -> bool: return _digs(tree.world_folder(item.id))) and Layout._make(data, "Aux. été_"), "every world in an old folder keeps what is dug")
	check(_digs(tree.world_folder(_world(tree, "Neuf", "Aux. été_"))), "a new one there too")
	_look(tree, "in an old folder")
	# Vers une version plus ancienne, qui cache un monde dont le dossier s'appelle encore « nul.4_ » : un autre nom.
	_named_before(tree.world_folder(_named(tree, "nul.3")[0].id), "nul.4", index_path)
	var count := _open().worlds.size()
	check(Layout.arrange(data, "0.1.3.3"), "back to an older version [%s]" % Layout.last_error)
	var lines := []
	for name: String in ["worlds.json", "mondes-versions.json", "mondes-securises.json"]:
		for line: Variant in _json(data.path_join(name)).get("worlds", []):
			lines.append([line, data.path_join(name.trim_suffix(".json") if name != "worlds.json" else "mondes").path_join(str(line.folder))])
	check(lines.size() == count and lines.all(func(each: Array) -> bool: return not each[0].folder.get_slice(".", 0).to_lower() in ["nul", "aux", "con", "prn", "com0", "lpt0"] and Store.valid_folder_name(each[0].folder) and _digs(each[1])),
		"every line names a folder that the older version accepts: %s" % [lines.map(func(each: Array) -> String: return each[0].folder)])
	check(Layout.arrange(data, NOW), "and forth [%s]" % Layout.last_error)
	_look(_open(), "back from an older version")

# 0.1.3.6 : effacer un lien de Windows (raccourci de dossier) enlève le lien seul, à tous les niveaux ; ce qu'il montre est au joueur.
func _links() -> void:
	var kept := place.path_join("au joueur")
	var folder := place.path_join("à effacer")
	_write(kept.path_join("photo.txt"), "à garder")
	_write(folder.path_join("dedans/x.txt"), "x")
	var links := [place.path_join("lien"), folder.path_join("lien"), folder.path_join("dedans/lien")]
	for link: String in links:
		load("res://scripts/launcher/instances.gd")._link(ProjectSettings.globalize_path(link), ProjectSettings.globalize_path(kept))
	check(links.all(func(link: String) -> bool: return _text(link.path_join("photo.txt")) == "à garder"), "three links to a folder of the player")
	check(Store.delete_folder(links[0]) and not DirAccess.dir_exists_absolute(links[0]) and _text(kept.path_join("photo.txt")) == "à garder", "deleted: the link goes, not what it shows")
	check(Store.delete_folder(folder) and not DirAccess.dir_exists_absolute(folder) and _text(kept.path_join("photo.txt")) == "à garder", "links inside a deleted folder: the same")

# Dans le dossier OrbMeka (les trois listes) : le monde se montre, s'enregistre et se copie, mais rien n'y est renommé.
func _refused_names_in_lists() -> void:
	var from := place.path_join("OrbMeka/worlds.json")
	var ids := {}
	for name: String in ["nul.1", "Aux. champs"]:
		Folders._kept = {}
		var before: RefCounted = Shelves.open(from)
		var id: String = before.create_world("Avant " + name, "42").id
		_play(before.world_folder(id), "début de " + name)
		_named_before(before.world_folder(id), name, from)
		ids[id] = name
	var catalog: RefCounted = Shelves.open(from)
	check(catalog.worlds.map(func(item: Dictionary) -> String: return item.name) == ids.values() and catalog.load_notice.is_empty(), "a world named by an older version is in the list again")
	for id: String in ids:
		check(_digs(catalog.world_folder(id)) and not Copies.make(catalog.world_folder(id), catalog.find_world(id)).is_empty(), "it keeps what is dug, and can be copied: « %s »" % ids[id])
		check(catalog.set_death_items(id, "keep"), "its settings can change")
	var files := _files(from.get_base_dir())
	for id: String in ids:
		check(Copies.send(from, id, index_path, NOW) == ids[id], "copied to an instance: « %s » [%s]" % [ids[id], Copies.last_error])
		marks[id] = "début de " + ids[id]
	check(_files(from.get_base_dir()) == files and ids.keys().all(func(id: String) -> bool: return _json(catalog.worlds_root.path_join(ids[id] + "_/monde.json")).get("id") == id), "nothing changes there, nothing is renamed")
	var tree := _open()
	check(ids.keys().all(func(id: String) -> bool: return tree.find_world(id).get("name") == ids[id] and tree.world_folder(id).get_file() == "_" + ids[id] and _digs(tree.world_folder(id))), "it arrives under its name, in a good folder")
	_look(tree, "copied from the main folder")

func _properties() -> void:
	var tree := _open()
	for path: Array in [["", "Vieux"], ["Vieux", "Très vieux"], ["", "Autre"], ["Autre", "Sous"]]:
		tree.create_folder(path[0], path[1])
	var id := _world(tree, "Ancien", "Vieux/Très vieux")
	check(tree.old_of("Vieux").is_empty() and tree.guard_of("Vieux").is_empty() and tree.main_folder() == "", "no property at first")
	check(tree.set_old("Vieux", Folders.YES) and tree.old_of("Vieux/Très vieux") == {"value": Folders.YES, "from": "Vieux"} and tree.old_of("Autre").is_empty(), "inherited by what is inside")
	check(tree.set_guard("Vieux", true) and tree.guard_of("Vieux/Très vieux") == {"value": true, "from": "Vieux"} and tree.guarded(id) and tree.guard_of("Autre/Sous").is_empty(), "so is protection")
	_look(tree, "properties")
	check(tree.set_old("Vieux", Folders.MAIN) and tree.main_folder() == "Vieux", "a main one")
	check(tree.set_old("Autre", Folders.MAIN) and tree.main_folder() == "Autre" and tree.folder_named("Vieux").old == Folders.YES, "only one at a time; the other stays « Versions sécurisées »")
	check(not tree.set_old("Autre", "") and not tree.set_old("Autre", Folders.YES) and tree.main_folder() == "Autre", "the main one cannot just stop being it")
	check(tree.set_old("Vieux", "") and tree.old_of("Vieux/Très vieux").is_empty() and tree.guarded(id), "removed, the protection stays")
	check(not tree.set_old("Absent", Folders.YES) and not tree.set_guard("Absent", true) and not DirAccess.dir_exists_absolute(top.path_join("Absent")) and not tree.set_guard("", true), "no property for a folder that is not there")
	check(tree.arrange_folder("Vieux/Très vieux", "Très vieux", "Autre/Sous") == "Autre/Sous/Très vieux" and not tree.guarded(id) and tree.old_of(tree.places[id]).from == "Autre", "moved elsewhere: the properties of there")
	_look(tree, "properties moved")
	# Ce qu'une version plus récente y a noté reste.
	_edit(top.path_join("Autre/dossier.json"), func(note: Dictionary) -> void:
		note.couleur = "bleu"
		note.format = 2)
	tree = _open()
	tree.set_guard("Autre", true)
	var note := _json(top.path_join("Autre/dossier.json"))
	check(note.couleur == "bleu" and note.versions_securisees == "principale" and note.protege == true, "an unknown property stays")
	check(note.format == 2, "and the format number of a newer version is not lowered")
	# Le dossier principal copié dans l'explorateur.
	Store.copy_folder(top.path_join("Autre"), top.path_join("Autre - Copie"))
	tree = _open()
	check(tree.folders.filter(func(each: Dictionary) -> bool: return each.old == Folders.MAIN).size() == 1 and tree.main_folder() == "Autre", "copied in the explorer: still only one main folder, the first one")
	check(tree.worlds.size() == 2 and _named(tree, "Ancien").size() >= 1, "its worlds are shown twice")
	_look(tree, "main folder copied")

func _old_worlds() -> void:
	var tree := _open()
	var shelf: RefCounted = Shelves.of(tree)
	check(shelf.auto_secure() == 0 and tree.folders.is_empty(), "no old world: no folder made")
	tree.create_folder("", "Souvenirs")
	tree.create_folder("Souvenirs", "Dedans")
	var fresh := _world(tree, "Neuf")
	var old := _world(tree, "Vieux", "", _old())
	var placed := _world(tree, "Vieux rangé", "Souvenirs", _old())
	var deeper := _world(tree, "Vieux au fond", "Souvenirs/Dedans", _old())
	var animal := _world(tree, "Vieux chat")
	tree.set_animals(animal, {})
	tree._change(animal, {"animals": {"brioche": 1}})
	check(shelf.auto_secure() >= 1 and tree.places[old] == MAIN_NAME and tree.main_folder() == MAIN_NAME, "the old world goes to « %s », made for it" % MAIN_NAME)
	check(tree.places[fresh] == "" and tree.places[placed] == "Souvenirs" and tree.places[deeper] == "Souvenirs/Dedans", "never a new world, nor one put away by the player")
	_look(tree, "old worlds")
	check(shelf.auto_secure() == 0 and Shelves.of(_open()).auto_secure() == 0, "once is enough")
	check(tree.put(old, "") and shelf.auto_secure() == 0 and Shelves.of(_open()).auto_secure() == 0 and _open().places[old] == "", "brought back by the player: it stays")
	_look(tree, "an exception")
	var twin := tree.duplicate_world(old)
	marks[twin.id] = marks[old]
	check(shelf.auto_secure() == 0 and tree.places[twin.id] == "", "so does its duplicate")
	tree.rename_world(old, "Vieux nom")
	check(Shelves.of(_open()).auto_secure() == 0 and _open().places[old] == "", "renamed, still an exception")
	check(tree.put(old, "Souvenirs") and not old in _open().stays and tree.put(old, "") and old in _open().stays, "put away then back again")
	# La principale est un autre dossier, renommé puis déplacé.
	tree.set_old("Souvenirs/Dedans", Folders.MAIN)
	tree.arrange_folder("Souvenirs/Dedans", "Grenier", "")
	var more := _world(tree, "Encore un vieux", "", _old())
	check(Shelves.of(tree).auto_secure() == 1 and tree.places[more] == "Grenier", "they follow the main folder")
	_look(tree, "another main folder")
	# Un monde porte le nom du dossier.
	_fresh()
	tree = _open()
	var trap := _world(tree, MAIN_NAME)
	old = _world(tree, "Vieux", "", _old())
	check(Shelves.of(tree).auto_secure() == 1 and tree.places[old] == MAIN_NAME + " (2)" and tree.places[trap] == "", "a world with that very name is never used as a folder")
	_look(tree, "a world named like the folder")
	# Un simple fichier du même nom : rien ne bouge.
	_fresh()
	tree = _open()
	_write(top.path_join(MAIN_NAME), "un fichier")
	old = _world(tree, "Vieux", "", _old())
	Shelves.of(tree).auto_secure()
	check(DirAccess.dir_exists_absolute(tree.world_folder(old)) and _text(top.path_join(MAIN_NAME)) == "un fichier", "a file with that name: the world is safe")
	_look(tree, "a file named like the folder")

# Le code commun des menus ne sait rien des dossiers.
func _shelf() -> void:
	var tree := _open()
	tree.create_folder("", "Souvenirs")
	var id := _world(tree, "Commun", "Souvenirs")
	var other := _world(tree, "Autre")
	var shelf: RefCounted = Shelves.of(tree)
	check(shelf.get("tree") == tree and shelf.list_of(id) == "default" and shelf.list_of("12") == "" and shelf.folder_of(id) == "Souvenirs" and shelf.shown_in("default").size() == 2 and shelf.shown_in("versions").is_empty(), "one list, with real folders")
	check(shelf.version_of(id) == NOW and shelf.made_with(id) == NOW and not shelf.is_newer(id) and shelf.world_of(id).name == "Commun", "versions are read in the folders")
	check(shelf.put_in_folder(other, "Souvenirs") and shelf.move_world(id, "default") and tree.places == {id: "", other: "Souvenirs"}, "the common names move worlds")
	check(shelf.create_folder("default", "Été") and shelf.delete_folder("default", "Été") and not shelf.create_folder("default", "copies") and not shelf.last_error.is_empty() and shelf.worlds_in("default", "Souvenirs").size() == 1, "and folders")
	_look(tree, "common functions")

# --- Dans l'explorateur ---

func _seen_renamed() -> void:
	var tree := _open()
	tree.create_folder("", "Souvenirs")
	for where in ["", "Souvenirs"]:
		var label := "in a folder" if not where.is_empty() else "in mondes/"
		var home := top.path_join(where) if not where.is_empty() else top
		tree = _open()
		var id := _world(tree, "Ancien nom " + where, where)
		var line := tree.find_world(id)
		Copies.make(tree.world_folder(id), line)
		_shift(tree.world_folder(id), home.path_join("Nouveau nom #1 " + where + "!"))
		tree = _open()
		check(tree.find_world(id).name == "Nouveau nom #1 " + where + "!" and tree.places[id] == where and Copies.count(tree.world_folder(id)) == 1, "a renamed folder renames its world, " + label)
		_look(tree, "folder renamed " + label)
		check(_json(tree.world_folder(id).path_join(Store.BASE_FILE)).nom == "Nouveau nom #1 " + where + "!", "monde.json knows it, " + label)
		var to := "Souvenirs" if where.is_empty() else ""
		check(tree.put(id, to) and tree.find_world(id).name == "Nouveau nom #1 " + where + "!" and _open().find_world(id).name == "Nouveau nom #1 " + where + "!", "and moved, it keeps that name, " + label)
		_look(tree, "renamed then moved " + label)
		# Très long, puis seulement des majuscules.
		_shift(tree.world_folder(id), tree.world_folder(id).get_base_dir().path_join("n".repeat(60) + where))
		tree = _open()
		check(tree.find_world(id).name == "n".repeat(48), "a very long name is cut, " + label)
		_look(tree, "very long name " + label)
	# Un nom avec des lettres que Windows refuse garde ses lettres tant que son dossier ne change pas.
	var odd := _world(tree, "Lac : nord ?", "Souvenirs")
	check(_open().find_world(odd).name == "Lac : nord ?", "a name is not taken from its folder without reason")
	_shift(top.path_join("Souvenirs"), top.path_join("Rangé"))
	tree = _open()
	check(tree.places[odd] == "Rangé" and tree.find_world(odd).name == "Lac : nord ?", "a renamed player folder renames no world")
	_look(tree, "player folder renamed")
	# Écrit par une version d'avant : pas de « dossier » dans monde.json.
	_edit(tree.world_folder(odd).path_join(Store.BASE_FILE), func(base: Dictionary) -> void: base.erase(Store.PLACE))
	check(_open().find_world(odd).name == "Lac : nord ?", "nor does a monde.json from an older version")

func _seen_copied() -> void:
	var tree := _open()
	tree.create_folder("", "Souvenirs")
	var id := _world(tree, "T5")
	tree.set_rules(id, {"faim": 0.5})
	Copies.make(tree.world_folder(id), tree.find_world(id))
	Store.copy_folder(top.path_join("T5"), top.path_join("T5 - Copie"))
	Store.copy_folder(top.path_join("T5"), top.path_join("Souvenirs/T5"))
	Store.copy_folder(top.path_join("T5"), top.path_join("A avant"))
	tree = _open()
	check(tree.worlds.size() == 4 and tree.world_folder(id) == top.path_join("T5") and tree.find_world(id).name == "T5", "copies are shown beside the original, which keeps its identity")
	var ids := tree.worlds.map(func(item: Dictionary) -> String: return item.id)
	check(ids.all(func(each: String) -> bool: return ids.count(each) == 1 and Store.valid_id(each)) and tree.worlds.all(func(item: Dictionary) -> bool: return item.rules == {"faim": 0.5}), "each has its own number, and the settings")
	for item: Dictionary in tree.worlds:
		marks[item.id] = marks[id]
		check(_json(tree.world_folder(item.id).path_join(Store.BASE_FILE)).id == item.id, "written in « %s »" % item.folder)
	check(Copies.count(top.path_join("T5")) == 1 and Copies.count(top.path_join("T5 - Copie")) == 0, "the safety copies stay with the original")
	_look(tree, "copied in the explorer")
	# Chacun vit sa vie.
	var twin: String = tree.worlds.filter(func(item: Dictionary) -> bool: return item.folder == "T5 - Copie")[0].id
	_play(tree.world_folder(twin), "autre partie")
	marks[twin] = "autre partie"
	check(tree.set_time_option(twin, "difficulty", "facile") and tree.find_world(id).get("difficulty", "moyen") == "moyen", "a setting of one is not a setting of the other")
	_look(tree, "each with its own game")
	check(tree.delete_world(twin) and DirAccess.dir_exists_absolute(top.path_join("T5")), "deleting the copy leaves the original")
	marks.erase(twin)
	_look(tree, "copy deleted")
	# Un dossier entier, copié : deux mondes du même nom ; ensuite dans la même liste.
	Store.copy_folder(top.path_join("Souvenirs"), top.path_join("Souvenirs - Copie"))
	tree = _open()
	check(tree.worlds.size() == 4, "a copied folder brings its worlds")
	for item: Dictionary in tree.worlds:
		marks[item.id] = marks[id]
	_look(tree, "a whole folder copied")
	for item: Dictionary in tree.worlds.duplicate():
		tree.put(item.id, "")
	_look(tree, "all in mondes/")
	# Une ancienne version refuse la deuxième ligne d'un même nom : le monde y serait caché.
	var lines: Array = _json(index_path).worlds.map(func(line: Dictionary) -> String: return line.name.to_lower())
	check(lines.all(func(name: String) -> bool: return lines.count(name) == 1), "worlds.json never holds the same name twice (an older game would hide one): %s" % [lines])
	# Un monde recréé vide par une ancienne version, au même numéro.
	_fresh()
	tree = _open()
	tree.create_folder("", "Souvenirs")
	id = _world(tree, "T5", "Souvenirs")
	_write(top.path_join("T5/monde.json"), JSON.stringify({"format": 1, "id": id, "nom": "T5", "graine": 42, "generation": Generation.defaults()}))
	_write(index_path, JSON.stringify({"version": 1, "worlds": [{"id": id, "name": "T5", "seed": 42, "folder": "T5", "generation": Generation.defaults()}]}))
	tree = _open()
	check(tree.worlds.size() == 2 and tree.world_folder(id) == top.path_join("Souvenirs/T5"), "a world made again empty by an older game never takes the place of the real one")
	_look(tree, "an empty twin")

func _seen_inside() -> void:
	var tree := _open()
	tree.create_folder("", "Souvenirs")
	var outer := _world(tree, "Dehors", "Souvenirs")
	var inner := _world(tree, "Dedans")
	_shift(top.path_join("Dedans"), top.path_join("Souvenirs/Dehors/Dedans"))
	tree = _open()
	check(tree.worlds.size() == 2 and tree.worlds_in("Souvenirs").size() == 2 and tree.inner_worlds(outer).size() == 1 and tree.inner_worlds(inner).is_empty(), "a world dropped into another is shown beside it")
	_look(tree, "one inside the other")
	check(not tree.delete_world(outer) and not tree.delete_world(outer, true) and not tree.put(outer, "") and tree.last_error.contains("Dehors"), "the outer one is neither deleted nor moved")
	var copy := Copies.make(tree.world_folder(outer), tree.find_world(outer))
	check(not Copies.restore(index_path, outer, copy) and Copies.last_error.contains("Dehors"), "nor taken back from a copy")
	_look(tree, "refused")
	# Renommer celui du dehors : l'autre suit, jamais recréé vide à l'ancienne place.
	var renamed := tree.rename_world(outer, "Autre nom")
	check(DirAccess.dir_exists_absolute(tree.world_folder(inner)), "the outer one renamed (%s), the game still finds the inner one" % renamed)
	check(tree.set_time_option(inner, "difficulty", "facile") and not DirAccess.dir_exists_absolute(top.path_join("Souvenirs/Dehors")) or not renamed, "and does not make it again, empty, at the old place")
	_look(tree, "outer one renamed")
	tree = _open()
	var twin := tree.duplicate_world(outer)
	if not twin.is_empty():
		marks[twin.id] = marks[outer]
	_look(tree, "outer one duplicated")
	tree = _open()
	check(tree.put(inner, "") and tree.places[inner] == "" and tree.inner_worlds(outer).is_empty() and tree.put(outer, ""), "taken out, everything is possible again")
	_look(tree, "taken out")
	# La copie faite quand l'autre était dedans le contient aussi : reprise après, l'autre monde garde son numéro, sa place et sa partie.
	_play(tree.world_folder(inner), "plus tard")
	marks[inner] = "plus tard"
	check(Copies.restore(index_path, outer, copy), "that copy can be taken back now [%s]" % Copies.last_error)
	tree = _open()
	check(tree.world_folder(inner) == top.path_join("Dedans") and _json(top.path_join("Dedans/joueur.json")).note == "plus tard", "and the other world is still itself (%s)" % tree.world_folder(inner).trim_prefix(top))
	_look(tree, "copy taken back")
	# Glissé plus profond, dans un des dossiers du monde.
	for part: String in ["zones", "eau", "mes choses"]:
		_dir(top.path_join("Dehors profond").path_join(part))
	tree = _open()
	outer = _world(tree, "Coffre")
	# Dans zones/ ou eau/, il est « introuvable », mais jamais effacé avec l'autre.
	for part: String in ["zones", "eau", "mes choses"]:
		inner = _world(tree, "Trésor " + part)
		_dir(tree.world_folder(outer).path_join(part))
		_shift(tree.world_folder(inner), tree.world_folder(outer).path_join(part).path_join("Trésor"))
		tree = _open()
		tree.delete_world(outer)
		check(FileAccess.file_exists(top.path_join("Coffre").path_join(part).path_join("Trésor/zones/zone_0_0_0.bin")), "a world dropped into « %s » of another is not deleted with it" % part)
		marks.erase(inner)
		if tree.find_world(outer).is_empty():
			marks.erase(outer)
			outer = _world(tree, "Coffre")
		else:
			_shift(top.path_join("Coffre").path_join(part).path_join("Trésor"), top.path_join("Sorti " + part))
			tree = _open()

# Le monde glissé dans un autre s'appelle comme un des dossiers d'un monde : il reste un monde.
func _seen_inside_named() -> void:
	for where: String in ["Maison/copies", "Maison/à moi/copies", "Maison/à moi/zones", "Maison/à moi/eau", "Maison/zones", "Maison/eau"]:
		_fresh()
		var tree := _open()
		var played := where.count("/") > 1 or where.ends_with("copies")
		var outer: String = _world(tree, "Maison") if played else tree.create_world("Maison", "42").id
		var inner := _world(tree, "Invité")
		if played:
			Copies.make(tree.world_folder(outer), tree.find_world(outer))
		# Une copie laissée par la 0.1.3.3, avec le monde glissé dans le même dossier.
		if where == "Maison/copies":
			_dir(top.path_join(where))
			_shift(Copies.home(tree.world_folder(outer)).path_join(Copies.list(tree.world_folder(outer), false)[0].name), top.path_join(where).path_join("2026-12-24 10h00 - version 0.1.3.3"))
		_dir(top.path_join(where).get_base_dir())
		_merge(top.path_join("Invité"), top.path_join(where))
		tree = _open()
		check(tree.world_folder(inner) == top.path_join(where) and tree.places.get(inner) == where.get_base_dir(), "« %s »: the world inside is shown (%s)" % [where, tree.blocked.map(func(each: Dictionary) -> String: return each.name + " " + each.why)])
		check(FileAccess.file_exists(top.path_join(where).path_join("zones/zone_0_0_0.bin")) and FileAccess.file_exists(top.path_join(where).path_join("monde.json")), "« %s »: and not taken apart" % where)
		if played:
			check(Copies.count(top.path_join("Maison")) == 1 and Copies.count(top.path_join(where)) == 0, "« %s »: the copies are still those of the other" % where)
		_look(tree, where)
		check(not tree.delete_world(outer) and not tree.put(outer, "") or tree.last_error.is_empty(), "« %s »: the other is not deleted" % where)
		check(FileAccess.file_exists(top.path_join(where).path_join("monde.json")), "« %s »: nor deleted with the other" % where)
		check(tree.put(inner, "") and tree.places[inner] == "" and FileAccess.file_exists(tree.world_folder(inner).path_join("zones/zone_0_0_0.bin")) and tree.inner_worlds(outer).is_empty(), "« %s »: it can be taken out %s" % [where, tree.last_error])
		_look(tree, where + " taken out")
		check(tree.delete_world(outer), "« %s »: then the other can go" % where)
		marks.erase(outer)
		_look(tree, where + " without the other")

# Windows a fondu les deux dossiers de même nom : les fichiers du monde glissé sont parmi ceux de l'autre.
# Deux dossiers échangent leurs noms dans l'explorateur pendant que la liste est ouverte (une question posée, une partie) : rien ne touche l'autre monde.
func _seen_swapped() -> void:
	for where: String in ["", "Souvenirs"]:
		_fresh()
		var tree := _open()
		tree.create_folder("", "Souvenirs")
		var home := top if where.is_empty() else top.path_join(where)
		var first := _world(tree, "Alpha", where)
		var second := _world(tree, "Beta", where)
		_shift(home.path_join("Alpha"), home.path_join("un instant"))
		_shift(home.path_join("Beta"), home.path_join("Alpha"))
		_shift(home.path_join("un instant"), home.path_join("Beta"))
		var before := _files(home)
		var label := " (swapped, « %s »)" % where
		check(tree.away(first) and tree.last_error == Tree_.MOVED % "Alpha", "seen just before acting" + label)
		check(not tree.delete_world(first) and tree.last_error == Tree_.MOVED % "Alpha" and not tree.delete_world(second, true), "neither is deleted" + label)
		check(not tree.set_rules(first, {"faim": 0.5}) and tree.find_world(first).get("rules", {}).is_empty(), "no setting goes into the other" + label)
		check(not tree.rename_world(first, "Gamma") and tree.find_world(first).name == "Alpha", "not renamed" + label)
		check(not tree.put(first, "Souvenirs" if where.is_empty() else "") and tree.duplicate_world(second).is_empty(), "neither put away nor duplicated" + label)
		check(_files(home) == before, "every file is as it was" + label)
		tree = _open()
		check(tree.worlds.size() == 2 and tree.world_folder(first) == home.path_join("Beta") and tree.world_folder(second) == home.path_join("Alpha"), "read again, each is found where it is" + label)
		_look(tree, "swapped" + label)
		check(not tree.away(first) and tree.delete_world(first) and tree.worlds.size() == 1 and DirAccess.dir_exists_absolute(home.path_join("Alpha")), "then only the chosen one is deleted" + label)
	# Un monde.json effacé pendant ce temps : refait en écrivant, mais ce dossier-là ne s'efface pas.
	_fresh()
	var tree := _open()
	var id := _world(tree, "Seul")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tree.world_folder(id).path_join(Store.BASE_FILE)))
	check(not tree.delete_world(id) and DirAccess.dir_exists_absolute(top.path_join("Seul")), "a folder that no longer says who it is, is not deleted")
	check(tree.set_rules(id, {"faim": 0.5}) and _json(top.path_join("Seul").path_join(Store.BASE_FILE)).id == id, "its monde.json is written again")
	check(tree.delete_world(id), "then it can be")

func _seen_mixed() -> void:
	for part: String in ["zones", "eau"]:
		_fresh()
		var tree := _open()
		var outer := _world(tree, "Maison")
		var inner := _world(tree, "Invité")
		var copy := Copies.make(tree.world_folder(outer), tree.find_world(outer))
		_merge(top.path_join("Invité"), top.path_join("Maison").path_join(part))
		var before := _files(top)
		tree = _open()
		var shown := _blocked(tree, "damaged")
		check(shown.size() == 1 and shown[0].id == inner and tree.worlds.size() == 1, "mixed with « %s »: shown as damaged %s" % [part, tree.blocked])
		check(not tree.put(inner, "") and tree.last_error.contains("mélangés") and not tree.take_out() and tree.last_error.contains("mélangés"), "mixed with « %s »: never moved" % part)
		check(not tree.delete_world(outer) and not tree.delete_world(outer, true) and not tree.put(outer, "Ailleurs") and not Copies.restore(index_path, outer, copy), "mixed with « %s »: nor the other, nor deleted with it" % part)
		tree.delete_world(inner)
		tree.delete_world(inner, true)
		var after := _files(top)
		check(before.keys().all(func(path: String) -> bool: return path.ends_with("dossier.json") or after.get(path) == before[path]), "mixed with « %s »: every file of both is still there" % part)
		check(_text(top.path_join("Maison/zones/zone_0_0_0.bin")) == "terrain de début de Maison" and _open().find_world(outer).get("name") == "Maison", "mixed with « %s »: the ground of the other is whole" % part)
		# Le joueur les sépare, comme le message le dit.
		_dir(top.path_join("Invité"))
		for name: String in ["zones", "eau"]:
			_shift(top.path_join("Maison").path_join(part).path_join(name), top.path_join("Invité").path_join(name))
		for name in DirAccess.get_files_at(top.path_join("Maison").path_join(part)):
			if not name.begins_with("zone_") and name != "lacs.json":
				_shift(top.path_join("Maison").path_join(part).path_join(name), top.path_join("Invité").path_join(name))
		tree = _open()
		check(tree.worlds.size() == 2 and tree.blocked.is_empty() and tree.places.get(inner) == "", "mixed with « %s »: taken apart by hand, both open" % part)
		_look(tree, "mixed with « %s », taken apart" % part)

# Comme l'explorateur : un dossier déjà là reçoit les fichiers de l'autre.
func _merge(from: String, to: String) -> void:
	if not DirAccess.dir_exists_absolute(to):
		_shift(from, to)
		return
	for name in DirAccess.get_directories_at(from):
		_merge(from.path_join(name), to.path_join(name))
	for name in DirAccess.get_files_at(from):
		if not FileAccess.file_exists(to.path_join(name)):
			_shift(from.path_join(name), to.path_join(name))
	_remove(from)

func _seen_moved() -> void:
	var tree := _open()
	tree.create_folder("", "Souvenirs")
	tree.create_folder("Souvenirs", "Été")
	var up := _world(tree, "Monte", "Souvenirs/Été")
	var down := _world(tree, "Descend")
	Copies.make(tree.world_folder(down), tree.find_world(down))
	_shift(top.path_join("Souvenirs/Été/Monte"), top.path_join("Monte"))
	_shift(top.path_join("Descend"), top.path_join("Souvenirs/Descend"))
	tree = _open()
	check(tree.places[up] == "" and tree.places[down] == "Souvenirs" and _listed() == [up], "moved in the explorer: found at their new place, the list follows")
	check(Copies.count(tree.world_folder(down)) == 1, "the copies too")
	_look(tree, "moved in the explorer")
	# Échangés de place.
	_shift(top.path_join("Monte"), top.path_join("x"))
	_shift(top.path_join("Souvenirs/Descend"), top.path_join("Monte"))
	_shift(top.path_join("x"), top.path_join("Souvenirs/Descend"))
	tree = _open()
	check(tree.world_folder(up) == top.path_join("Souvenirs/Descend") and tree.world_folder(down) == top.path_join("Monte"), "swapped: each keeps its number and its content")
	check(Copies.count(tree.world_folder(down)) == 1 and Copies.count(tree.world_folder(up)) == 0, "and its own copies")
	_look(tree, "swapped in the explorer")
	# Un nouveau dossier, fait là-bas, avec tout dedans.
	_dir(top.path_join("Neuf/Encore"))
	_shift(top.path_join("Souvenirs"), top.path_join("Neuf/Encore/Souvenirs"))
	tree = _open()
	check(tree.places[up] == "Neuf/Encore/Souvenirs" and tree.folders.size() == 4, "a whole folder moved")
	_look(tree, "whole folder moved")
	# Réservé, mais fait dans l'explorateur : montré, avec ses mondes.
	_dir(top.path_join("Copies"))
	_shift(top.path_join("Monte"), top.path_join("Copies/Monte"))
	tree = _open()
	check(tree.places[down] == "Copies" and not tree.folder_named("Copies").is_empty(), "a folder named « Copies » in the explorer is shown with its world")
	check(tree.arrange_folder("Copies", "Mes copies", "") == "Mes copies" and tree.places[down] == "Mes copies", "and can be renamed")
	_look(tree, "a reserved name")

func _seen_gone() -> void:
	var tree := _open()
	tree.create_folder("", "Souvenirs")
	var id := _world(tree, "Parti")
	var other := _world(tree, "Resté")
	var copy := Copies.make(tree.world_folder(id), tree.find_world(id))
	tree.set_rules(id, {"faim": 0.5})
	_shift(top.path_join("Parti"), place.path_join("ailleurs"))
	var mark: String = marks[id]
	marks.erase(id)
	tree = _open()
	var lost := _blocked(tree, "lost")
	check(lost.size() == 1 and lost[0].name == "Parti" and lost[0].id == id and tree.worlds.size() == 1 and not DirAccess.dir_exists_absolute(top.path_join("Parti")), "a world of the list without its folder is shown as lost, never made again")
	_look(tree, "lost")
	check(not tree.rename_world(id, "X") and not tree.set_time_option(id, "difficulty", "facile") and tree.duplicate_world(id).is_empty() and not tree.put(id, "Souvenirs") and not DirAccess.dir_exists_absolute(top.path_join("Parti")), "nothing makes it again")
	tree.set_time_option(other, "difficulty", "facile")
	_look(tree, "still lost")
	# Un nouveau monde du même nom pendant ce temps, puis l'ancien revient.
	var same := _world(tree, "Parti")
	_look(tree, "a new world with that name")
	_shift(place.path_join("ailleurs"), top.path_join("Souvenirs/Parti"))
	marks[id] = mark
	tree = _open()
	check(tree.places.get(id) == "Souvenirs" and _blocked(tree, "lost").is_empty() and tree.find_world(id).rules == {"faim": 0.5} and tree.world_folder(same) == top.path_join("Parti"), "it comes back when its folder does, even elsewhere")
	check(Copies.count(tree.world_folder(id)) == 1 and Copies.list(tree.world_folder(id))[0].name == copy and Copies.count(tree.world_folder(same)) == 0, "with its copies")
	_look(tree, "back")
	# Oublier une ligne introuvable : ses copies restent.
	Store.delete_folder(tree.world_folder(same))
	marks.erase(same)
	Copies.make(tree.world_folder(other), tree.find_world(other))
	Store.delete_folder(tree.world_folder(other))
	marks.erase(other)
	tree = _open()
	check(_blocked(tree, "lost").size() == 2 and tree.delete_world(same) and _blocked(tree, "lost").size() == 1 and tree.delete_world(other), "a lost line can be forgotten")
	_look(tree, "forgotten")
	check(Shelves.of(tree).removed_in("default").size() == 1, "its safety copies are still offered")
	# Un dossier entier effacé : ses mondes ne sont pas recréés, les copies restent.
	Store.delete_folder(top.path_join("Souvenirs"))
	marks.erase(id)
	tree = _open()
	check(tree.worlds.is_empty() and tree.folders.is_empty() and not DirAccess.dir_exists_absolute(top.path_join("Souvenirs")) and Shelves.of(tree).removed_in("default").size() == 2, "a deleted folder: nothing made again, the copies are offered")
	_look(tree, "folder deleted")

# Le jeu est ouvert pendant que l'explorateur bouge un monde : la liste en mémoire a du retard.
func _seen_late() -> void:
	var tree := _open()
	tree.create_folder("", "Souvenirs")
	for action: Array in [["renaming", func(late: Tree_, id: String) -> void: late.rename_world(id, "Autre nom")], ["a setting", func(late: Tree_, id: String) -> void: late.set_time_option(id, "difficulty", "facile")],
			["moving", func(late: Tree_, id: String) -> void: late.put(id, "Souvenirs")], ["deleting", func(late: Tree_, id: String) -> void: late.delete_world(id)],
			["duplicating", func(late: Tree_, id: String) -> void: late.duplicate_world(id)], ["creating", func(late: Tree_, _id: String) -> void: late.create_world("Autre")]]:
		var id := _world(tree, "En retard")
		_dir(top.path_join("Déplacés"))
		_shift(top.path_join("En retard"), top.path_join("Déplacés/En retard"))
		action[1].call(tree, id)
		var again := _open()
		check(again.world_folder(id) == top.path_join("Déplacés/En retard") and FileAccess.file_exists(top.path_join("Déplacés/En retard/zones/zone_0_0_0.bin")), "moved in the explorer just before %s: the real world keeps its number" % action[0])
		var others := again.worlds.filter(func(item: Dictionary) -> bool: return item.id != id and item.name != "Autre")
		check(others.is_empty(), "and no empty one is made in its place (%s): %s" % [action[0], others.map(func(item: Dictionary) -> String: return str(again.places[item.id]).path_join(item.folder))])
		marks = {}
		for item: Dictionary in again.worlds.duplicate():
			again.delete_world(item.id)
		tree = _open()

# --- Abîmé ---

func _damaged() -> void:
	for how in ["broken", "missing", "empty", "half"]:
		for where in ["", "Souvenirs"]:
			_fresh()
			var tree := _open()
			tree.create_folder("", "Souvenirs")
			var label := "monde.json %s, %s" % [how, "in a folder" if not where.is_empty() else "in mondes/"]
			var id := _world(tree, "Fragile : 1", where)
			tree.set_rules(id, {"faim": 0.5})
			var other := _world(tree, "Voisin", where)
			var folder := tree.world_folder(id)
			var copy := Copies.make(folder, tree.find_world(id))
			var files := _played(folder)
			var base := folder.path_join(Store.BASE_FILE)
			match how:
				"broken": _write(base, "{abîmé")
				"missing": _remove(base)
				"empty": _write(base, "")
				"half": _write(base, JSON.stringify({"format": 1, "id": id, "nom": "Fragile : 1"}))
			tree = _open()
			check(_played(folder) == files and not tree.find_world(other).is_empty(), label + ": the files of the world are untouched")
			if where.is_empty():
				check(tree.find_world(id).get("name") == "Fragile : 1" and tree.find_world(id).rules == {"faim": 0.5}, label + ": the list makes it again as it was")
				check(how == "missing" or Array(DirAccess.get_files_at(folder)).any(func(name: String) -> bool: return name.begins_with("monde.json.illisible-")), label + ": the damaged file is kept beside")
				_look(tree, label)
			else:
				var seen := _blocked(tree, "damaged")
				check(seen.size() == 1 and seen[0].folder == folder and tree.find_world(id).is_empty() and tree.count_in("Souvenirs") == 2, label + ": shown, not opened")
				marks.erase(id)
				_look(tree, label)
				check(not tree.delete_folder("Souvenirs") and not tree.delete_world(seen[0].id) and _played(folder) == files, label + ": not deleted either")
				check(Copies.count(folder) == 1, label + ": its copies are still found")
				# Le bouton des copies marche pour un monde illisible : la reprise aussi.
				check(Copies.restore(index_path, seen[0].id, copy) and _open().find_world(id).get("name") == "Fragile : 1", label + ": taken back from its copy [%s]" % Copies.last_error)
				tree = _open()
				if not _blocked(tree, "damaged").is_empty():
					check(tree.put(_blocked(tree, "damaged")[0].id, "") and _played(top.path_join(folder.get_file())) == files, label + ": and can be put elsewhere")
					_look(tree, label + ", moved")

# Un fichier écrit à la main : n'importe quoi à la place d'une valeur. Chaque monde (un par réglage) est là, ou montré comme illisible, avec ses fichiers.
func _wrong_types() -> void:
	for value: Variant in ["oui", 1.5, true, [], {}]:
		_fresh()
		var tree := _open()
		var model := tree.create_world("Modèle", "42")
		var base := _json(top.path_join("Modèle/monde.json"))
		var expected := ["Modèle"]
		_play(top.path_join("Modèle"), "Modèle")
		var lines: Array = _json(index_path).worlds
		var made := {}
		# Un monde de plus : son dossier dans mondes/, et ce qui change dans son monde.json.
		var add := func(path: String, changed := {}) -> Dictionary:
			var content := base.duplicate(true)
			content.id = str(5000 + made.size())
			content.nom = path.get_file()
			content[Store.PLACE] = path.get_file()
			made[path] = content.id
			content.merge(changed, true)
			Store.write_json(top.path_join(path).path_join(Store.BASE_FILE), content, true)
			_write(top.path_join(path).path_join("joueur.json"), JSON.stringify({"note": path}))
			expected.append(path)
			return content
		for key: String in base.keys() + [Store.OTHERS, "regles"]:
			for where in ["", "B/"]:
				add.call(where + "M " + key, {key: value})
		for key: String in model.keys() + ["rules", "attributes", "game_mode", "creative_used"]:
			var line: Dictionary = lines[0].duplicate(true)
			line.id = add.call("L " + key).id
			line.name = "L " + key
			line.folder = "L " + key
			line[key] = value
			lines.append(line)
		for key: String in [Folders.OLD, Folders.GUARD, Folders.STAY, "format"]:
			add.call("D %s/Monde %s" % [key, key])
			_write(top.path_join("D " + key).path_join(Folders.NOTE), JSON.stringify({key: value}))
			_write(top.path_join(Folders.NOTE), JSON.stringify({key: value}))
		for key: String in ["id", "monde", "dossier"]:
			var content: Dictionary = add.call("C " + key)
			var note := {"id": content.id, "monde": content.nom, "dossier": content.nom}
			note[key] = value
			_write(data.path_join("copie-des-mondes").path_join("C " + key).path_join("copies.json"), JSON.stringify(note))
			_write(data.path_join("copie-des-mondes").path_join("C " + key).path_join("une copie/copie.json"), JSON.stringify({"date": value, "instant": value, "monde": value, "empreinte": value, "version": value}))
			Store.write_json(data.path_join("copie-des-mondes").path_join("C " + key).path_join("une copie/monde.json"), content)
			_write(top.path_join("C " + key).path_join("statistiques.json"), JSON.stringify({"version_creation": value, "version_monde": value, "ouvertures": value, "temps_de_jeu": value}))
		_write(index_path, JSON.stringify({"version": 1, "worlds": lines}))
		tree = _open()
		var shelf: RefCounted = Shelves.of(tree)
		shelf.auto_secure()
		shelf.removed_in("default")
		for item: Dictionary in tree.worlds:
			shelf.version_of(item.id)
		tree = _open()
		var shown := (tree.worlds.map(func(item: Dictionary) -> String: return tree.world_folder(item.id)) + tree.blocked.map(func(each: Dictionary) -> String: return each.folder)).map(func(folder: String) -> Variant:
			return _json(folder.path_join("joueur.json")).get("note") if not folder.is_empty() else null)
		var hidden := expected.filter(func(path: String) -> bool: return shown.count(path) != 1)
		check(hidden.is_empty(), "%d files with %s in place of a value: every world is shown once %s" % [expected.size(), JSON.stringify(value), hidden])
		check(tree.worlds.size() > expected.size() / 2, "and most still open (%d of %d)" % [tree.worlds.size(), expected.size()])

func _lists_damaged() -> void:
	for how in ["erased", "broken", "empty", "another shape", "older"]:
		_fresh()
		var tree := _open()
		tree.create_folder("", "Souvenirs")
		var old := _world(tree, "Exception", "", _old())
		tree.put(old, "Souvenirs")
		tree.put(old, "")
		var id := _world(tree, "Dans la liste")
		tree.set_rules(id, {"faim": 0.5})
		var before := _text(index_path)
		_world(tree, "Rangé", "Souvenirs")
		var last := _world(tree, "Dernier")
		match how:
			"erased": _remove(index_path)
			"broken": _write(index_path, before.left(before.length() / 2))
			"empty": _write(index_path, "")
			"another shape": _write(index_path, "[1, 2]")
			"older": _write(index_path, before)
		var again := _open()
		check(again.worlds.size() == 4 and again.blocked.is_empty() and again.find_world(id).rules == {"faim": 0.5} and again.places[last] == "" and again.load_error.is_empty(), "worlds.json %s: every world is found again" % how)
		check(old in again.stays and Shelves.of(again).auto_secure() == 0, "worlds.json %s: the exception stays one" % how)
		if how in ["broken", "another shape"]:
			check(Array(DirAccess.get_files_at(data)).any(func(name: String) -> bool: return name.begins_with("worlds.json.illisible-")) and not again.load_notice.is_empty(), "worlds.json %s: kept beside, and said" % how)
		check(again.create_world("Après") != {}, "worlds.json %s: a new world is possible" % how)
		_look(again, "worlds.json %s" % how)
	# Deux fois le même monde dans la liste, et une ligne qui n'en est pas une.
	_fresh()
	var tree := _open()
	tree.create_folder("", "Souvenirs")
	var id := _world(tree, "Double")
	_edit(index_path, func(content: Dictionary) -> void:
		content.worlds.append(content.worlds[0].duplicate(true)))
	tree = _open()
	check(tree.worlds.size() == 1 and tree.put(id, "Souvenirs") and not id in _listed(), "listed twice then put in a folder: no line is left behind")
	# Les autres fichiers.
	_fresh()
	tree = _open()
	tree.create_folder("", "Souvenirs")
	id = _world(tree, "Rangé", "Souvenirs")
	_world(tree, "Dans mondes")
	for text in ["{abîmé", "", "[]", JSON.stringify({"version": 1, "worlds": "x"})]:
		_write(data.path_join(Folders.NAMES), text)
		tree = _open()
		check(tree.worlds.size() == 2 and tree.places[id] == "Souvenirs", "mondes-versions.json damaged: no world moves")
		_look(tree, "mondes-versions.json « %s »" % text)
	_remove(data.path_join(Folders.NAMES))
	_look(_open(), "mondes-versions.json erased")
	_write(data.path_join("instance.json"), "{abîmé")
	tree = _open()
	check(tree.get("places") is Dictionary and tree.worlds.size() == 2 and tree.places[id] == "Souvenirs", "instance.json damaged: still real folders")

func _notes_damaged() -> void:
	var tree := _open()
	tree.create_folder("", "Coffre")
	tree.set_old("Coffre", Folders.MAIN)
	tree.set_guard("Coffre", true)
	var id := _world(tree, "Précieux", "Coffre")
	var old := _world(tree, "Exception", "", _old())
	tree.put(old, "Coffre")
	tree.put(old, "")
	var note := top.path_join("Coffre/dossier.json")
	for text in ["{abîmé", "", "[]", JSON.stringify({"versions_securisees": 3, "protege": "oui"}), JSON.stringify({"versions_securisees": true, "protege": 1})]:
		_write(note, text)
		tree = _open()
		check(tree.places.get(id) == "Coffre" and tree.folders.size() == 1 and _text(note) == text, "dossier.json « %s »: the folder and its world are there, the file untouched" % text)
		_look(tree, "dossier.json « %s »" % text)
	_write(note, "{\"protege\": true, \"mes notes\": \"important\"")
	tree = _open()
	tree.set_old("Coffre", Folders.YES)
	check(DirAccess.get_files_at(top.path_join("Coffre")).size() == 2, "a damaged dossier.json is kept beside before it is written again")
	# Celui de mondes/ : les exceptions.
	_write(top.path_join(Folders.NOTE), "{abîmé")
	tree = _open()
	check(tree.worlds.size() == 2, "dossier.json of mondes/ damaged: the worlds are there")
	_look(tree, "dossier.json of mondes/ damaged")
	_remove(top.path_join(Folders.NOTE))
	tree = _open()
	check(tree.worlds.size() == 2 and FileAccess.file_exists(top.path_join(Folders.NOTE)), "erased: made again")
	_look(tree, "dossier.json of mondes/ erased")

func _player_files() -> void:
	_write(top.path_join("lisez-moi.txt"), "à moi")
	_write(top.path_join("Photos/lac.png"), "image")
	_write(top.path_join("Projet/monde.json"), JSON.stringify({"titre": "mon projet à moi"}))
	_write(top.path_join("Projet 2/monde.json"), "[1, 2]")
	_write(top.path_join("Projet 3/monde.json"), "du texte")
	_write(top.path_join("Musique/copies/chanson.ogg"), "la la")
	_write(top.path_join("Musique/copies/brouillons/un.ogg"), "la")
	_write(data.path_join("copie-des-mondes/mes notes.txt"), "à moi")
	_write(data.path_join("copie-des-mondes/Dossier à moi/idée.txt"), "à moi")
	var files := _files(data)
	var tree := _open()
	check(tree.worlds.is_empty() and tree.blocked.is_empty(), "files of the player are not worlds")
	var after := _files(data)
	check(files.keys().all(func(path: String) -> bool: return after.get(path) == files[path]), "and none is touched")
	for path in ["Photos", "Projet", "Projet 2", "Projet 3", "Musique", "Musique/copies"]:
		check(not tree.folder_named(path).is_empty() and not tree.delete_folder(path), "« %s » is a folder that keeps its files" % path)
	var id := _world(tree, "Dans Projet", "Projet")
	check(tree.places[id] == "Projet", "a world can go there")
	_look(tree, "among files of the player")
	var copy := Copies.make(tree.world_folder(id), tree.find_world(id))
	tree.delete_world(id, true)
	var back := Copies.revive(index_path, "default", Shelves.of(tree).removed_in("default")[0].folder, copy)
	tree = _open()
	# Dans mondes/ si son dossier contient un monde.json qui n'en est pas un : sans danger.
	check(tree.places.get(back) in ["Projet", ""], "and come back")
	_look(tree, "back among them")
	Shelves.of(tree).auto_secure()
	after = _files(data)
	check(files.keys().all(func(path: String) -> bool: return after.get(path) == files[path]), "still none touched")
	# Un monde avec des fichiers du joueur dedans : ils suivent.
	_write(tree.world_folder(back).path_join("captures/un.png"), "image")
	check((tree.places[back] == "" or tree.put(back, "")) and _text(top.path_join("Dans Projet/captures/un.png")) == "image" and tree.rename_world(back, "Autre") and _text(top.path_join("Autre/captures/un.png")) == "image", "files put into a world follow it")
	_look(tree, "files in a world")

# Windows : un dossier marqué « Caché » ne se voit pas dans une lecture ordinaire.
func _hidden() -> void:
	if not OS.has_feature("windows"):
		return
	var tree := _open()
	for name in ["Souvenirs", "Notes", "Été"]:
		tree.create_folder("", name)
	var id := _world(tree, "Discret", "Souvenirs")
	var second := _world(tree, "Discret aussi")
	var folder := tree.world_folder(id)
	_hide(folder)
	_hide(tree.world_folder(second))
	_write(top.path_join("Notes/secret.txt"), "à moi")
	_hide(top.path_join("Notes/secret.txt"))
	tree = _open()
	check(not tree.find_world(id).is_empty(), "a hidden world in a folder is still shown")
	check(tree.find_world(second).size() > 0, "a hidden world in mondes/ too")
	var same: Dictionary = tree.create_world("Discret aussi")
	check(same.is_empty() or tree.world_folder(same.id) != top.path_join("Discret aussi"), "a new world never takes the folder of a hidden one")
	check(_text(top.path_join("Discret aussi/monde.json")).contains(second), "which is still itself")
	tree.delete_folder("Souvenirs")
	check(FileAccess.file_exists(folder.path_join("zones/zone_0_0_0.bin")), "a folder that holds a hidden world is not deleted with it")
	tree.delete_folder("Notes")
	check(FileAccess.file_exists(top.path_join("Notes/secret.txt")), "nor one that holds a hidden file of the player")
	for path in [folder, top.path_join("Discret aussi"), top.path_join("Notes/secret.txt")]:
		FileAccess.set_hidden_attribute(ProjectSettings.globalize_path(path), false)
	# Un monde caché, glissé dans un autre.
	var house := _world(tree, "Maison")
	var guest := _world(tree, "Invité")
	_shift(top.path_join("Invité"), top.path_join("Maison/Invité"))
	_hide(top.path_join("Maison/Invité"))
	tree = _open()
	check(tree.places.get(guest) == "Maison" and _blocked(tree, "lost").all(func(each: Dictionary) -> bool: return each.id != guest) and tree.inner_worlds(house).size() == 1, "a hidden world dropped into « Maison » is shown there, not as lost")
	check(not tree.delete_world(house) and FileAccess.file_exists(top.path_join("Maison/Invité/monde.json")), "and is not deleted with it")
	FileAccess.set_hidden_attribute(ProjectSettings.globalize_path(top.path_join("Maison/Invité")), false)
	# Un lien Windows vers un autre disque, par exemple : jamais rien d'effacé derrière.
	var outside := place.path_join("ailleurs")
	_write(outside.path_join("précieux.txt"), "à moi")
	_write(outside.path_join("zones/zone_0_0_0.bin"), "à moi")
	var linked := _world(tree, "Avec un lien")
	var output := []
	OS.execute("cmd.exe", ["/c", "mklink", "/J", ProjectSettings.globalize_path(tree.world_folder(linked).path_join("lien")).replace("/", "\\"), ProjectSettings.globalize_path(outside).replace("/", "\\")], output, true)
	if not FileAccess.file_exists(tree.world_folder(linked).path_join("lien/précieux.txt")):
		print("NOTE lien pas créé : %s" % [output])
		return
	tree = _open()
	check(not tree.find_world(linked).is_empty() and tree.delete_world(linked) and FileAccess.file_exists(outside.path_join("précieux.txt")) and FileAccess.file_exists(outside.path_join("zones/zone_0_0_0.bin")), "a deleted world does not take what is behind a Windows link")

func _hide(path: String) -> void:
	check(FileAccess.set_hidden_attribute(ProjectSettings.globalize_path(path), true) == OK and FileAccess.get_hidden_attribute(ProjectSettings.globalize_path(path)), "hidden: « %s »" % path.get_file())

func _deep() -> void:
	var tree := _open()
	var id := _world(tree, "Profond")
	var other := _world(tree, "Autre")
	var path := ""
	var long := "d".repeat(30)
	while not Folders.too_deep(top.path_join(path).path_join(long).path_join("Profond")):
		var next := tree.create_folder(path, long)
		if next.is_empty():
			break
		path = next
	check(not path.is_empty() and tree.put(id, path), "as deep as the game accepts" + _why(tree))
	_look(tree, "almost too deep")
	check(not tree.rename_world(id, "P".repeat(48)) and tree.find_world(id).name == "Profond", "a longer name would be too deep: refused")
	check(tree.create_folder(path, "e".repeat(32)).is_empty() or not tree.put(other, path.path_join("e".repeat(32))), "nor another world, deeper")
	tree.create_in = path
	check(tree.create_world("Q".repeat(48)).is_empty() and tree.worlds.size() == 2, "nor a new one")
	tree.create_in = ""
	check(tree.arrange_folder(path.get_slice("/", 0), "f".repeat(32), "").is_empty() or not Folders.too_deep(tree.world_folder(id)), "nor a folder above with a longer name")
	_look(tree, "refused, too deep")
	# Dans l'explorateur, rien ne l'interdit. De plus en plus profond : montré, jamais ouvert vide, jamais effacé.
	var home := tree.world_folder(id).get_base_dir()
	var length := ProjectSettings.globalize_path(home).length()
	marks.erase(id)
	for total in [224, 236, 246, 249, 251, 252]:
		var name := "P".repeat(total - length - 1)
		_shift(tree.world_folder(id) if not tree.world_folder(id).is_empty() else _blocked(tree, "deep")[0].folder, home.path_join(name))
		tree = _open()
		var seen := _blocked(tree, "deep")
		check(seen.size() == 1 and seen[0].folder == home.path_join(name) and tree.find_world(id).is_empty(), "%d letters: shown as too deep, not opened" % total)
		if seen.is_empty():
			print("NOTE %d : bloqués %s, dossiers %s" % [total, tree.blocked, tree.folders.map(func(each: Dictionary) -> Array: return [each.path.length(), each.deep])])
			check(not tree.delete_folder(path.path_join(name)) and FileAccess.file_exists(home.path_join(name).path_join("statistiques.json")), "%d letters: at least not deleted" % total)
			break
		_look(tree, "%d letters" % total)
	var deep := _blocked(tree, "deep")
	if not deep.is_empty():
		check(not tree.delete_folder(path) and tree.put(deep[0].id, ""), "it can be put higher" + _why(tree))
	else:
		_shift(home.path_join("P".repeat(251 - length - 1)), top.path_join("Remonté"))
	tree = _open()
	marks[id] = "début de Profond"
	check(tree.places.get(id) == "" and _played(tree.world_folder(id)).has("zones/zone_0_0_0.bin"), "and opened again, whole")
	_look(tree, "back from the deep")

# --- Copies de sécurité ---

func _copies() -> void:
	var tree := _open()
	tree.create_folder("", "Souvenirs")
	for where in ["", "Souvenirs"]:
		var label := "in a folder" if not where.is_empty() else "in mondes/"
		tree = _open()
		var id := _world(tree, "Lac : nord " + where, where)
		tree.set_rules(id, {"faim": 0.123456789012345})
		var folder := tree.world_folder(id)
		var files := _played(folder)
		var name := Copies.make(folder, tree.find_world(id), "à la main")
		check(not name.is_empty() and Copies.home(folder).begins_with(data.path_join("copie-des-mondes/")) and not DirAccess.dir_exists_absolute(folder.path_join("copies")) and Copies.same(folder) == name, "a copy, outside of the world, " + label)
		_look(tree, "copied " + label)
		check(Copies.count(folder) == 1 and Copies.same(folder) == name, "opening the game again does not change the world, " + label)
		tree.set_rules(id, {})
		_play(folder, "plus tard")
		var later := _played(folder)
		tree.rename_world(id, "Été ? " + where)
		tree.put(id, "Souvenirs" if where.is_empty() else "")
		folder = tree.world_folder(id)
		var away: String = tree.places[id]
		check(Copies.count(folder) == 1 and Copies.restore(index_path, id, name), "renamed and moved, taken back, " + label + " [%s]" % Copies.last_error)
		tree = _open()
		check(tree.find_world(id).name == ("Été ? " + where).strip_edges() and tree.places[id] == away and tree.world_folder(id) == folder and tree.find_world(id).rules == {"faim": 0.123456789012345} and _played(folder) == files, "today's name and place, with the old files and settings, " + label)
		check(Copies.count(folder) == 2 and _played(Copies.path_of(folder, Copies.list(folder)[0].name)) == later, "what was there before is a copy too, " + label)
		_look(tree, "taken back " + label)
		check(_json(Copies.home(folder).path_join(Folders.COPIES_NOTE)).get("dossier") == Folders.inside(data, folder), "the copies know where their world is, " + label)
	# La note des copies effacée, ou abîmée.
	var item: Dictionary = tree.worlds[0]
	for text in ["", "{abîmé"]:
		var note := Copies.home(tree.world_folder(item.id)).path_join(Folders.COPIES_NOTE)
		_write(note, text) if not text.is_empty() else _remove(note)
		tree = _open()
		check(Copies.count(tree.world_folder(item.id)) == 2 and _open().worlds.size() == 2, "copies.json « %s »: the copies still know their world" % text)

func _copies_of_removed() -> void:
	# Le dossier d'origine : encore là, renommé dans le jeu avant ou après, effacé.
	for how in ["still there", "renamed before", "renamed after", "gone", "in mondes/", "replaced by a world"]:
		_fresh()
		var tree := _open()
		tree.create_folder("", "Souvenirs")
		var where := "" if how == "in mondes/" else "Souvenirs"
		var id := _world(tree, "Perdu : 1", where)
		var other := _world(tree, "Autre", "")
		tree.set_rules(id, {"faim": 0.5})
		var files := _played(tree.world_folder(id))
		var name := Copies.make(tree.world_folder(id), tree.find_world(id))
		if how == "renamed before":
			tree.arrange_folder("Souvenirs", "Mémoire", "")
			where = "Mémoire"
		check(tree.delete_world(id, true) and tree.find_world(id).is_empty(), how + ": deleted, its copies kept")
		marks.erase(id)
		_look(tree, how + ", deleted")
		if how == "renamed after":
			tree.arrange_folder("Souvenirs", "Mémoire", "")
			where = "Mémoire"
		elif how == "gone":
			tree.delete_folder("Souvenirs")
			where = ""
		elif how == "replaced by a world":
			tree.delete_folder("Souvenirs")
			_world(tree, "Souvenirs")
			where = ""
		tree = _open()
		var gone: Array = Shelves.of(tree).removed_in("default")
		check(gone.size() == 1 and gone[0].name == "Perdu : 1" and gone[0].count == 1 and Copies.count(gone[0].path) == 1 and Copies.list(gone[0].path)[0].name == name, how + ": it can still be taken back")
		if gone.is_empty():
			continue
		check(Copies.revive(index_path, "default", gone[0].folder, "..").is_empty() and Copies.revive(index_path, "default", "../mondes", name).is_empty() and Copies.revive(index_path, "default", "", name).is_empty(), how + ": trapped names are refused")
		var back := Copies.revive(index_path, "default", gone[0].folder, name)
		if not back.is_empty():
			marks[back] = "début de Perdu : 1"
		tree = _open()
		check(back == id and tree.find_world(id).get("name") == "Perdu : 1" and tree.find_world(id).get("rules") == {"faim": 0.5} and _played(tree.world_folder(id)) == files, how + ": it is back, whole [%s]" % Copies.last_error)
		check(tree.places.get(id, "?") == where, how + ": at « %s », expected « %s »" % [tree.places.get(id, "?"), where])
		check(Copies.count(tree.world_folder(id)) == 1 and Shelves.of(tree).removed_in("default").is_empty() and not tree.find_world(other).is_empty(), how + ": with its copies")
		_look(tree, how + ", back")
	# Sans garder les copies : plus rien d'elles ; et sans copie, aucun dossier vide.
	_fresh()
	var tree := _open()
	var id := _world(tree, "Fini")
	var kept := _world(tree, "Gardé")
	Copies.make(tree.world_folder(id), tree.find_world(id))
	Copies.make(tree.world_folder(kept), tree.find_world(kept))
	check(tree.delete_world(id) and DirAccess.get_directories_at(data.path_join("copie-des-mondes")).size() == 1 and Copies.count(tree.world_folder(kept)) == 1, "deleted without keeping: only its own copies go")
	marks.erase(id)
	_look(tree, "without keeping")

# Le nom d'un monde supprimé repris par un autre, au même endroit : « T5 », supprimé, puis le « T5 » suivant.
func _copies_same_place() -> void:
	for where in ["", "Souvenirs"]:
		_fresh()
		var label := "in a folder" if not where.is_empty() else "in mondes/"
		var tree := _open()
		tree.create_folder("", "Souvenirs")
		var first := _world(tree, "T5", where)
		var name := Copies.make(tree.world_folder(first), tree.find_world(first))
		var first_files := _played(tree.world_folder(first))
		tree.delete_world(first, true)
		var second := _world(tree, "T5", where)
		_play(tree.world_folder(second), "le deuxième")
		marks = {second: "le deuxième"}
		check(Copies.count(tree.world_folder(second)) == 0, "a new world does not take the copies of the one before, " + label)
		tree = _open()
		var gone: Array = Shelves.of(tree).removed_in("default")
		check(gone.size() == 1 and gone[0].name == "T5", "the deleted world is still offered beside the new one, " + label)
		var home := Copies.home(tree.world_folder(second))
		Copies.make(tree.world_folder(second), tree.find_world(second))
		check(Copies.home(tree.world_folder(second)) == home and Copies.count(home) == 1 and DirAccess.get_directories_at(data.path_join("copie-des-mondes")).size() == 2, "each has its own copies, " + label)
		_look(tree, "same place twice " + label)
		var second_files := _played(tree.world_folder(second))
		tree.delete_world(second, true)
		marks = {}
		tree = _open()
		gone = Shelves.of(tree).removed_in("default")
		check(gone.size() == 2, "both deleted: both offered, " + label)
		var back := Copies.revive(index_path, "default", "T5", name)
		tree = _open()
		check(back == first and _played(tree.world_folder(back)) == first_files, "the first one comes back with its own files, " + label + " [%s]" % Copies.last_error)
		check(not back.is_empty() and Shelves.of(tree).removed_in("default").size() == 1, "the second one is still offered, " + label)
		var other := Copies.revive(index_path, "default", "T5 (2)", Copies.list(data.path_join("copie-des-mondes/T5 (2)"))[0].name)
		tree = _open()
		check(other == second and _played(tree.world_folder(other)) == second_files and tree.find_world(other).name == "T5 (2)", "the second one too, beside it, " + label + " [%s]" % Copies.last_error)
		check(tree.worlds.size() == 2, "two worlds, " + label)
		_look(tree, "both back " + label)

# Tout ce que _put_back laisse sur le disque s'il est coupé : jusqu'à l'étape 3, le monde redevient ce qu'il était ; à partir de la 4, il est la copie.
func _cut(step: int, folder: String, home: String, copy: String) -> void:
	var back := home.path_join(Copies.BACK)
	var before := home.path_join(Copies.BEFORE)
	var ready := home.path_join(Copies.READY)
	if step == 0:
		_dir(back)
		DirAccess.copy_absolute(ProjectSettings.globalize_path(home.path_join(copy).path_join(Store.BASE_FILE)), ProjectSettings.globalize_path(back.path_join(Store.BASE_FILE)))
		return
	Store.copy_folder(home.path_join(copy), back, [Copies.NOTE])
	if step == 1:
		return
	if DirAccess.dir_exists_absolute(folder):
		_dir(before)
		for name: String in ["zones", Store.BASE_FILE] if step == 2 else Array(DirAccess.get_directories_at(folder)) + Array(DirAccess.get_files_at(folder)):
			_shift(folder.path_join(name), before.path_join(name))
	if step <= 3:
		return
	_shift(back, ready)
	if step == 4:
		return
	_dir(folder)
	for name: String in ["eau", "joueur.json"] if step == 5 else Array(DirAccess.get_directories_at(ready)) + Array(DirAccess.get_files_at(ready)):
		_shift(ready.path_join(name), folder.path_join(name))
	if step <= 6 or not DirAccess.dir_exists_absolute(before):
		return
	_shift(before, home.path_join(Copies.TRASH))
	if step == 8:
		Store.delete_folder(ready)

func _cut_restore() -> void:
	for where in ["", "Souvenirs"]:
		for step in [0, 2, 4, 5, 6, 8] if where.is_empty() else range(9):
			_fresh()
			var tree := _open()
			tree.create_folder("", "Souvenirs")
			var id := _world(tree, "Premier : nom", where)
			var old := _played(tree.world_folder(id))
			var copy := Copies.make(tree.world_folder(id), tree.find_world(id))
			# Renommé depuis : la reprise garde le nom d'aujourd'hui.
			tree.rename_world(id, "Lac : nord ?")
			var folder := tree.world_folder(id)
			_play(folder, "plus tard")
			var later := _played(folder)
			var home := Copies.home(folder)
			_cut(step, folder, home, copy)
			if step >= 4:
				# Le nom et le dossier d'aujourd'hui sont écrits dans la copie préparée.
				for each in [home.path_join(Copies.READY), folder]:
					if FileAccess.file_exists(each.path_join(Store.BASE_FILE)):
						_edit(each.path_join(Store.BASE_FILE), func(base: Dictionary) -> void:
							base.nom = "Lac : nord ?"
							base[Store.PLACE] = folder.get_file())
			tree = _open()
			var label := "cut at step %d, %s" % [step, "in a folder" if not where.is_empty() else "in mondes/"]
			marks[id] = "début de Premier : nom" if step >= 4 else "plus tard"
			check(tree.worlds.size() == 1 and tree.blocked.is_empty() and tree.world_folder(id) == folder and _played(folder) == (old if step >= 4 else later), label + ": the world is whole")
			check(tree.find_world(id).get("name") == "Lac : nord ?", label + ": with its name (%s)" % tree.find_world(id).get("name"))
			check(Copies.count(folder) == 1 and [Copies.BEFORE, Copies.READY, Copies.TRASH].all(func(name: String) -> bool: return not DirAccess.dir_exists_absolute(home.path_join(name))), label + ": its copy is there, nothing else is left")
			if step % 3 == 0:
				_look(tree, label)
			check(Copies.restore(index_path, id, copy) and _played(folder) == old, label + ": and can be taken back")

# Pareil, et la note de ses copies abîmée ou effacée : son dossier est alors seulement deviné. Jamais un monde coupé en deux.
func _cut_lost_note() -> void:
	for how: String in ["zeros", "gone"]:
		for where in ["", "Souvenirs"]:
			_fresh()
			var tree := _open()
			tree.create_folder("", "Souvenirs")
			var id := _world(tree, "Premier", where)
			var copy := Copies.make(tree.world_folder(id), tree.find_world(id))
			var folder := tree.world_folder(id)
			_play(folder, "plus tard")
			var later := _played(folder)
			var home := Copies.home(folder)
			_cut(2, folder, home, copy)
			var note := home.path_join(Folders.COPIES_NOTE)
			if how == "gone":
				DirAccess.remove_absolute(ProjectSettings.globalize_path(note))
			else:
				var file := FileAccess.open(note, FileAccess.WRITE)
				var zeros := PackedByteArray()
				zeros.resize(120)
				file.store_buffer(zeros)
				file.close()
			tree = _open()
			var label := "cut, and the note of its copies is lost (%s), %s" % [how, "in a folder" if not where.is_empty() else "in mondes/"]
			if where.is_empty():
				check(tree.worlds.size() == 1 and _played(folder) == later, label + ": the world is whole")
			else:
				check(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(data.path_join("mondes/Premier"))), label + ": nothing goes to a folder that is not its own")
				check(DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(home.path_join(Copies.BEFORE))) and Copies.count(folder) + Folders.names_in(home).size() >= 2, label + ": what waits stays where it is, with its copy")

# La note perdue, sa fiche encore chez lui, et un autre monde du même nom à l'adresse devinée : la reprise finit chez le bon.
func _cut_namesake() -> void:
	for whole in [true, false]:
		_fresh()
		var tree := _open()
		tree.create_folder("", "Souvenirs")
		var id := _world(tree, "Premier", "Souvenirs")
		var copy := Copies.make(tree.world_folder(id), tree.find_world(id))
		var folder := tree.world_folder(id)
		_play(folder, "plus tard")
		var later := _played(folder)
		var home := Copies.home(folder)
		_cut(2, folder, home, copy)
		if whole:
			_shift(home.path_join(Copies.BEFORE).path_join(Store.BASE_FILE), folder.path_join(Store.BASE_FILE))
		_remove(home.path_join(Folders.COPIES_NOTE))
		tree = null
		# Tout neuf : ni zones, ni joueur.json.
		var other := top.path_join("Premier")
		_write(other.path_join(Store.BASE_FILE), JSON.stringify({"format": 1, "id": "world-autre", "nom": "Premier", "graine": 7, "mode": "creatif", "generation": Generation.defaults()}))
		var others := _played(other)
		marks[id] = "plus tard"
		tree = _open()
		var label := "cut, its note lost, another world with its name (%s)" % ("its base there" if whole else "its base waits")
		check(_played(other) == others, label + ": the other one gets nothing: %s" % [_played(other).keys()])
		if whole:
			check(_played(folder) == later and tree.places.get(id) == "Souvenirs", label + ": it is whole")
		else:
			check(DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(home.path_join(Copies.BEFORE))), label + ": what waits stays there")

# La note de ses copies dit une adresse hors de mondes/, ou un simple dossier : la reprise ne va jamais là.
func _cut_wrong_place() -> void:
	for each: Array in [["../Dehors", true], ["../Dehors", false], ["Souvenirs/../../Dehors", true], ["C:/Dehors", true], [".", true], [".", false], ["Souvenirs/", false], ["Souvenirs", false]]:
		var place: String = each[0]
		var whole: bool = each[1]
		_fresh()
		var tree := _open()
		tree.create_folder("", "Souvenirs")
		var id := _world(tree, "Premier", "Souvenirs")
		var copy := Copies.make(tree.world_folder(id), tree.find_world(id))
		var folder := tree.world_folder(id)
		_play(folder, "plus tard")
		var later := _played(folder)
		var home := Copies.home(folder)
		_cut(2, folder, home, copy)
		if whole:
			_shift(home.path_join(Copies.BEFORE).path_join(Store.BASE_FILE), folder.path_join(Store.BASE_FILE))
		_edit(home.path_join(Folders.COPIES_NOTE), func(note: Dictionary) -> void: note.dossier = place)
		marks[id] = "plus tard"
		if place.contains("Dehors"):
			_dir(data.path_join("Dehors"))
		tree = _open()
		_remove(data.path_join("Dehors"))
		check(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(data.path_join("Dehors"))) and not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(top.path_join("zones"))) and not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(top.path_join("Souvenirs/zones"))), "« %s »: nothing goes out of its folder" % place)
		if whole:
			check(_played(folder) == later, "« %s »: its number finds it, and it is whole" % place)

# Une reprise coupée, puis le dossier du monde rangé ailleurs dans l'explorateur, avant de rouvrir le jeu.
func _cut_moved() -> void:
	for how: String in ["named", "nameless", "other", "swapped"]:
		_fresh()
		var tree := _open()
		tree.create_folder("", "Souvenirs")
		var id := _world(tree, "Premier", "Souvenirs")
		var other := _world(tree, "Voisin") if how in ["other", "swapped"] else ""
		var copy := Copies.make(tree.world_folder(id), tree.find_world(id))
		var folder := tree.world_folder(id)
		_play(folder, "plus tard")
		var later := _played(folder)
		var home := Copies.home(folder)
		_cut(2, folder, home, copy)
		if how in ["named", "swapped"]:
			_shift(home.path_join(Copies.BEFORE).path_join(Store.BASE_FILE), folder.path_join(Store.BASE_FILE))
		var moved := top.path_join("Premier")
		_shift(folder, moved)
		var others := {}
		if not other.is_empty():
			# Un autre monde a pris sa place et son nom.
			others = _played(tree.world_folder(other))
			_shift(tree.world_folder(other), folder)
		var waiting := _files(home)
		tree = _open()
		var label := "cut, then moved in the explorer (%s)" % how
		if how in ["named", "swapped"]:
			marks[id] = "plus tard"
			check(tree.find_world(id).get("folder") == "Premier" and tree.places.get(id) == "" and _played(moved) == later, label + ": whole, where the player put it")
		else:
			check(_files(home) == waiting, label + ": nobody can tell where the rest is, what waits stays there")
		if other.is_empty():
			check(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(folder)), label + ": no half of a world at its old place")
		else:
			check(_played(folder) == others and tree.places.get(other) == "Souvenirs", label + ": the other world does not change")

func _cut_revive() -> void:
	for where in ["", "Souvenirs"]:
		for step in [0, 1, 4, 5, 6]:
			_fresh()
			var tree := _open()
			tree.create_folder("", "Souvenirs")
			var id := _world(tree, "Lac : nord ?", where)
			var folder := tree.world_folder(id)
			var old := _played(folder)
			var copy := Copies.make(folder, tree.find_world(id))
			var home := Copies.home(folder)
			tree.delete_world(id, true)
			_cut(step, folder, home, copy)
			tree = _open()
			var label := "coming back, cut at step %d, %s" % [step, "in a folder" if not where.is_empty() else "in mondes/"]
			if step < 4:
				marks = {}
				check(tree.worlds.is_empty() and Shelves.of(tree).removed_in("default").size() == 1, label + ": still offered")
				_look(tree, label)
				check(Copies.revive(index_path, "default", home.get_file(), copy) == id, label + ": and possible")
				tree = _open()
			check(tree.find_world(id).get("name") == "Lac : nord ?" and tree.world_folder(id) == folder and _played(folder) == old and Copies.count(folder) == 1, label + ": it is back, whole")
			check(Shelves.of(tree).removed_in("default").is_empty(), label + ": no longer offered as deleted")
			_look(tree, label + ", back")

# Les copies de la 0.1.3.3 sont dans le dossier du monde.
func _copies_inside() -> void:
	for where in ["", "Souvenirs"]:
		_fresh()
		var label := "in a folder" if not where.is_empty() else "in mondes/"
		var tree := _open()
		tree.create_folder("", "Souvenirs")
		var id := _world(tree, "T5", where)
		var folder := tree.world_folder(id)
		var first := Copies.make(folder, tree.find_world(id))
		var second := Copies.make(folder, tree.find_world(id), "encore")
		# Comme elle les fait : l'une déjà à part, l'autre dans le monde, au même nom.
		_shift(Copies.home(folder).path_join(second), folder.path_join("copies_"))
		_dir(folder.path_join("copies"))
		_shift(folder.path_join("copies_"), folder.path_join("copies").path_join(first))
		_dir(folder.path_join("copies").path_join(Copies.DRAFT).path_join("zones"))
		tree = _open()
		check(Copies.count(folder) == 2 and not DirAccess.dir_exists_absolute(folder.path_join("copies")), "copies left inside the world join the others, " + label)
		_look(tree, "copies inside " + label)
		# Le monde copié dans l'explorateur avec ses copies dedans.
		_dir(folder.path_join("copies"))
		_shift(Copies.home(folder).path_join(first), folder.path_join("copies").path_join(first))
		Store.copy_folder(folder, top.path_join("Jumeau"))
		tree = _open()
		var twin: Array = _named(tree, "Jumeau")
		check(twin.size() == 1 and Copies.count(folder) == 2 and Copies.count(tree.world_folder(twin[0].id)) == 1 and twin[0].id != id, "a twin with copies inside gets its own, " + label)
		for each: Dictionary in twin:
			marks[each.id] = marks[id]
		_look(tree, "twin with copies " + label)
		# Une reprise coupée dans la 0.1.3.3 : l'ancien est dans <monde>/copies/.avant.
		for name: String in Array(DirAccess.get_directories_at(folder)) + Array(DirAccess.get_files_at(folder)):
			_dir(folder.path_join("copies").path_join(Copies.BEFORE))
			_shift(folder.path_join(name), folder.path_join("copies").path_join(Copies.BEFORE).path_join(name))
		tree = _open()
		check(tree.world_folder(id) == folder and not DirAccess.dir_exists_absolute(folder.path_join("copies")), "a restoration cut in 0.1.3.3 is finished, " + label)
		_look(tree, "cut in 0.1.3.3 " + label)

# Des mondes supprimés dans la 0.1.3.3, dont les copies restent dans mondes/<monde>/copies.
func _copies_left() -> void:
	var tree := _open()
	var ids := []
	for name in ["Parti", "Parti aussi", "Resté"]:
		ids.append(_world(tree, name))
		var folder := tree.world_folder(ids[-1])
		var copy := Copies.make(folder, tree.find_world(ids[-1]))
		_dir(folder.path_join("copies"))
		_shift(Copies.home(folder).path_join(copy), folder.path_join("copies").path_join(copy))
		Store.delete_folder(Copies.home(folder))
	for index in range(2):
		var folder := top.path_join(["Parti", "Parti aussi"][index])
		for name: String in Array(DirAccess.get_directories_at(folder)) + Array(DirAccess.get_files_at(folder)):
			if name != "copies":
				Store.delete_folder(folder.path_join(name)) if DirAccess.dir_exists_absolute(folder.path_join(name)) else _remove(folder.path_join(name))
		marks.erase(ids[index])
	_edit(index_path, func(content: Dictionary) -> void: content.worlds = content.worlds.filter(func(line: Dictionary) -> bool: return line.id == ids[2]))
	Folders._kept = {}
	tree = _open()
	check(tree.worlds.size() == 1 and tree.blocked.is_empty() and tree.folders.is_empty(), "the worlds deleted in 0.1.3.3 are neither worlds nor folders")
	var gone: Array = Shelves.of(tree).removed_in("default")
	check(gone.size() == 2 and gone.map(func(each: Dictionary) -> String: return each.name) == ["Parti", "Parti aussi"], "but they are still offered")
	_look(tree, "deleted in 0.1.3.3")
	var back := Copies.revive(index_path, "default", gone[0].folder, Copies.list(gone[0].path)[0].name)
	marks[back] = "début de Parti"
	tree = _open()
	check(back == ids[0] and tree.find_world(back).name == "Parti" and tree.places[back] == "", "and come back")
	_look(tree, "back from 0.1.3.3")
	# Un dossier « copies » fait par le joueur, avec un vrai monde et une copie sortie à la main.
	for where in ["", "Mélange"]:
		_fresh()
		var label := "in « %s »" % where
		tree = _open()
		var real := _world(tree, "Vrai monde")
		var source := _world(tree, "Source")
		var taken := Copies.make(tree.world_folder(source), tree.find_world(source))
		var mixed := top.path_join(where).path_join("copies") if not where.is_empty() else top.path_join("copies")
		_dir(mixed)
		_shift(top.path_join("Vrai monde"), mixed.path_join("Vrai monde"))
		Store.copy_folder(Copies.path_of(top.path_join("Source"), taken), mixed.path_join("à regarder"))
		tree = _open()
		check(not tree.find_world(real).is_empty(), "a real world in a folder named « copies », beside a safety copy, is still shown, " + label)
		check(not DirAccess.get_directories_at(data.path_join("copie-des-mondes")).has(taken) and not FileAccess.file_exists(data.path_join("copie-des-mondes/copies.json")), "and no copy is loose in copie-des-mondes/, " + label)

# D'une autre instance, ou d'une version d'avant avec ses trois listes : chaque monde garde sa place, l'original ne bouge pas.
func _sent() -> void:
	var from := place.path_join("autre/worlds.json")
	_write(from.get_base_dir().path_join("instance.json"), JSON.stringify({"version": "0.1.3.3", "rangement": 1}))
	Folders._kept = {}
	var catalog: RefCounted = Shelves.open(from)
	var shelf: RefCounted = Shelves.of(catalog)
	check(not catalog.get("places") is Dictionary, "an instance in 0.1.3.3 still has its three lists")
	var ids := {}
	for name in ["Simple", "Rangé", "Vieux", "Vieil été", "Coffre"]:
		ids[name] = catalog.create_world(name, "42").id
		_play(catalog.world_folder(ids[name]), "début de " + name)
	shelf.create_folder("default", "Souvenirs")
	shelf.create_folder("versions", "Été")
	shelf.put_in_folder(ids["Rangé"], "Souvenirs")
	for name in ["Vieux", "Vieil été"]:
		shelf.move_world(ids[name], "versions")
	shelf.put_in_folder(ids["Vieil été"], "Été")
	shelf.move_world(ids["Coffre"], "secure")
	_edit(from, func(content: Dictionary) -> void: content.worlds[0].profil = "Léa")
	var before := _files(from.get_base_dir())
	var tree := _open()
	_world(tree, "Déjà là")
	for name: String in ids:
		check(Copies.send(from, ids[name], index_path, NOW) == name, "copied from 0.1.3.3: « %s » [%s]" % [name, Copies.last_error])
		marks[ids[name]] = "début de " + name
	check(_files(from.get_base_dir()) == before, "the originals did not change")
	tree = _open()
	check(ids.keys().map(func(name: String) -> String: return tree.places.get(ids[name], "?")) == ["", "Souvenirs", MAIN_NAME, MAIN_NAME + "/Été", "Sécurisés"], "each keeps its place: %s" % tree.places)
	check(tree.main_folder() == MAIN_NAME and tree.guarded(ids["Coffre"]) and tree.find_world(ids["Simple"]).get("profil") == "Léa", "with the properties, and the unknown settings")
	_look(tree, "copied from 0.1.3.3")
	check(Copies.send(from, ids["Rangé"], index_path, NOW) == "Rangé (2)" and _open().worlds.size() == 7, "a second time: beside the first")
	# Puis vers une troisième, aussi en vrais dossiers.
	var third := place.path_join("troisième/worlds.json")
	_write(third.get_base_dir().path_join("instance.json"), JSON.stringify({"version": NOW}))
	before = _files(data)
	for name: String in ids:
		check(Copies.send(index_path, ids[name], third, NOW) == name, "copied between real folders: « %s » [%s]" % [name, Copies.last_error])
	Folders._kept = {}
	var there: Tree_ = Shelves.open(third)
	check(there.places == ids.values().reduce(func(all: Dictionary, id: String) -> Dictionary:
		all[id] = tree.places[id]
		return all, {}) and there.guarded(ids["Coffre"]) and there.main_folder() == MAIN_NAME, "same places there: %s" % there.places)
	check(ids.keys().all(func(name: String) -> bool: return _played(there.world_folder(ids[name])) == _played(tree.world_folder(ids[name]))) and _files(data) == before, "same files, the originals untouched")

# --- Tenu ouvert par un autre programme (Windows) ---

func _locked() -> void:
	if not OS.has_feature("windows"):
		return
	var tree := _open()
	tree.create_folder("", "Souvenirs")
	tree.create_folder("Souvenirs", "Été")
	for where in ["", "Souvenirs/Été"]:
		var label := "in a folder" if not where.is_empty() else "in mondes/"
		var id := _world(tree, "Tenu " + where.left(3), where)
		var folder := tree.world_folder(id)
		var files := _files(folder)
		var copy := Copies.make(folder, tree.find_world(id))
		var held := FileAccess.open(folder.path_join("zones/zone_0_0_0.bin"), FileAccess.READ)
		check(not tree.put(id, "Souvenirs") and tree.places[id] == where and _files(folder) == files and not tree.last_error.is_empty(), "held open: not moved, " + label)
		check((id in _listed()) == where.is_empty(), "still where the list says, " + label)
		tree.rename_world(id, "Autre nom " + where.left(3))
		check(_open().world_folder(id) == folder and _open().find_world(id).name == tree.find_world(id).name, "renamed: its folder keeps its name, " + label)
		check(not Copies.restore(index_path, id, copy) and _played(folder).size() == files.size() - 1, "not taken back, still whole, " + label)
		if not where.is_empty():
			check(tree.arrange_folder("Souvenirs", "Mémoire", "").is_empty() and not tree.folder_named("Souvenirs").is_empty() and tree.places[id] == where, "nor its folder")
		_look(tree, "held open " + label)
		var gone := tree.delete_world(id)
		var left := _played(folder)
		check(not gone and left.size() == files.size() - 1 or gone and left.is_empty(), "deleted or not, never half (said %s, %d files left of %d), %s" % [gone, left.size(), files.size() - 1, label])
		held.close()
		marks.erase(id)
		Store.delete_folder(folder)
		tree = _open()
		for each: Dictionary in tree.blocked.duplicate():
			tree.delete_world(each.id)
	_look(tree, "after held files")
	# worlds.json tenu ouvert (antivirus, sauvegarde) : rien ne se fait à moitié.
	var id := _world(tree, "Lac : nord")
	var placed := _world(tree, "Rangé", "Souvenirs")
	var held := FileAccess.open(index_path, FileAccess.READ)
	check(not tree.put(id, "Souvenirs") and not tree.rename_world(id, "Autre") and tree.create_world("Neuf").is_empty(), "the list held open: refused")
	check(tree.put(placed, "") and DirAccess.dir_exists_absolute(top.path_join("Rangé")), "the list held open: already moved, it is not said to have failed")
	held.close()
	var again := _open()
	check(again.worlds.size() == 2 and again.places[id] == "" and again.find_world(id).name == "Lac : nord", "the list held open: the world keeps its place and its name (%s)" % again.find_world(id).get("name"))
	_look(again, "the list held open")

# Coupé entre deux écritures d'un déplacement ou d'un changement de nom.
func _cut_moves() -> void:
	var tree := _open()
	tree.create_folder("", "Souvenirs")
	_write(top.path_join("Souvenirs/Lac _ nord/note.txt"), "à moi")
	tree = _open()
	var id := _world(tree, "Lac : nord")
	# De mondes/ à un dossier : sorti de la liste, pas encore bougé ; puis bougé, rien d'autre d'écrit.
	_edit(index_path, func(content: Dictionary) -> void: content.worlds = [])
	tree = _open()
	check(tree.places[id] == "" and tree.find_world(id).name == "Lac : nord" and id in _listed(), "cut before it moved: still in mondes/")
	_look(tree, "cut before the move")
	_edit(index_path, func(content: Dictionary) -> void: content.worlds = [])
	Copies.note_next(top.path_join("Lac _ nord"), "Lac _ nord (2)")
	tree = _open()
	check(tree.find_world(id).name == "Lac : nord" and tree.places[id] == "", "cut before the move, its next name noted: nothing changes")
	_edit(index_path, func(content: Dictionary) -> void: content.worlds = [])
	Copies.note_next(top.path_join("Lac _ nord"), "Lac _ nord (2)")
	_shift(top.path_join("Lac _ nord"), top.path_join("Souvenirs/Lac _ nord (2)"))
	tree = _open()
	check(tree.places[id] == "Souvenirs" and not id in _listed(), "cut just after: in its folder")
	check(tree.find_world(id).name == "Lac : nord", "with its own name, not the one of its folder (%s)" % tree.find_world(id).name)
	_look(tree, "cut after the move")
	# monde.json est écrit avant la liste : il est alors le plus à jour.
	var other := _world(tree, "Avant")
	var before := _text(index_path)
	tree.rename_world(other, "Après")
	tree.set_rules(other, {"faim": 0.5})
	_write(index_path, before)
	tree = _open()
	check(tree.find_world(other).name == "Après", "renamed, cut before the list: the new name (%s)" % tree.find_world(other).name)
	check(tree.find_world(other).get("rules") == {"faim": 0.5}, "a setting, cut before the list: the new one")
	_look(tree, "cut before the list")
	# Coupé entre l'ancien monde.json enlevé et le nouveau mis à sa place : il reste celui d'à côté, entier.
	for where in ["", "Souvenirs"]:
		var label := "in a folder" if not where.is_empty() else "in mondes/"
		var half := _world(tree, "Lac : sud " + where, where)
		tree.set_rules(half, {"faim": 0.5})
		var file := tree.world_folder(half).path_join(Store.BASE_FILE)
		_shift(file, file + ".tmp")
		tree = _open()
		check(tree.find_world(half).get("name") == ("Lac : sud " + where).strip_edges() and tree.find_world(half).get("rules") == {"faim": 0.5} and tree.places.get(half) == where and tree.blocked.is_empty(), "only a whole monde.json.tmp is left: the world opens as it was, " + label)
		tree.set_rules(half, {"faim": 0.25})
		check(FileAccess.file_exists(file) and _open().find_world(half).get("rules") == {"faim": 0.25}, "and can be changed again, " + label)
		_look(tree, "only monde.json.tmp, " + label)
		check(tree.delete_world(half), "deleted, " + label)
		marks.erase(half)
	# Coupé pendant la suppression : le reste ne revient pas comme un monde vide.
	var last := _world(tree, "Supprimé")
	_edit(index_path, func(content: Dictionary) -> void: content.worlds = content.worlds.filter(func(line: Dictionary) -> bool: return line.id != last))
	Store.delete_folder(top.path_join("Supprimé/zones"))
	_shift(top.path_join("Supprimé"), top.path_join(Tree_.GOING + last))
	marks.erase(last)
	tree = _open()
	check(tree.find_world(last).is_empty() and tree.blocked.is_empty() and tree.worlds.size() == 2 and not DirAccess.dir_exists_absolute(top.path_join(Tree_.GOING + last)), "cut while deleting: what is left goes, never shown as an empty world")
	# Un fichier à moitié écrit à côté.
	_write(tree.world_folder(id).path_join("monde.json.tmp"), "{\"id\"")
	_write(index_path + ".tmp", "{")
	_write(top.path_join("Souvenirs/dossier.json.tmp"), "{")
	tree = _open()
	check(tree.worlds.size() == 2 and tree.blocked.is_empty(), "half-written files are ignored")

# --- Beaucoup de mondes ---

func _measure() -> void:
	var tree := _open()
	for folder in range(10):
		tree.create_folder("", "Dossier %d" % folder)
	for number in range(100):
		var where := "Dossier %d" % (number / 10)
		var folder := top.path_join(where).path_join("Monde %d" % number)
		var item := {"id": str(1000 + number), "name": "Monde %d" % number, "seed": number, "mode": "default", "developer_used": false, "created": "2026-12-25T10:00:00", "generation": Generation.defaults(), "folder": "Monde %d" % number}
		Store.write_json(folder.path_join(Store.BASE_FILE), Store.full_base(item), true)
		for name in ["joueur.json", "zones/zone_0_0_0.bin", "eau/lacs.json"]:
			_write(folder.path_join(name), "monde %d" % number)
	var start := Time.get_ticks_usec()
	tree = _open()
	var first := Time.get_ticks_usec() - start
	check(tree.worlds.size() == 100, "100 worlds in 10 folders")
	for number in range(0, 100, 5):
		Copies.make(tree.world_folder(str(1000 + number)), tree.find_world(str(1000 + number)))
	tree = _open()
	start = Time.get_ticks_usec()
	tree = _open()
	var second := Time.get_ticks_usec() - start
	start = Time.get_ticks_usec()
	tree.reload()
	var third := Time.get_ticks_usec() - start
	start = Time.get_ticks_usec()
	Shelves.of(tree).removed_in("default")
	var removed := Time.get_ticks_usec() - start
	start = Time.get_ticks_usec()
	Folders.scan(data)
	var scan := Time.get_ticks_usec() - start
	start = Time.get_ticks_usec()
	tree.set_time_option("1000", "difficulty", "facile")
	var setting := Time.get_ticks_usec() - start
	tree.set_time_option("1000", "difficulty", "moyen")
	start = Time.get_ticks_usec()
	tree.put("1001", "Dossier 5")
	var moved := Time.get_ticks_usec() - start
	tree.put("1001", "Dossier 0")
	print("MESURE 100 mondes dans 10 dossiers (20 avec une copie) : première lecture %.1f ms, relecture %.1f ms, reload %.1f ms (dont scan %.1f ms), mondes supprimés %.1f ms, un réglage %.1f ms, un déplacement %.1f ms" % [first / 1000.0, second / 1000.0, third / 1000.0, scan / 1000.0, removed / 1000.0, setting / 1000.0, moved / 1000.0])
	# Les dates de Windows, à la seconde près : une relecture une seconde plus tard ne doit rien récrire.
	tree = _open()
	var dates := _dates(data)
	OS.delay_msec(1200)
	_open()
	var now := _dates(data)
	var rewritten := now.keys().filter(func(path: String) -> bool: return dates.get(path) != now[path])
	check(rewritten.is_empty(), "nothing changed: no file is written again (%s)" % [rewritten])
	check(_open().worlds.size() == 100 and range(100).all(func(number: int) -> bool: return _text(tree.world_folder(str(1000 + number)).path_join("joueur.json")) == "monde %d" % number), "100 worlds, each with its own files")

func _dates(folder: String) -> Dictionary:
	var result := {}
	for name in DirAccess.get_files_at(folder):
		result[folder.path_join(name).trim_prefix(data)] = FileAccess.get_modified_time(folder.path_join(name))
	for name in DirAccess.get_directories_at(folder):
		result.merge(_dates(folder.path_join(name)))
	return result
