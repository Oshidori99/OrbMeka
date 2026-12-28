extends SceneTree
# 0.1.3.2 (#440) : copies des mondes, version de chaque monde, passage par une version plus ancienne et retour. Tout se passe dans
# un dossier d'essai (jamais user://) ; les anciennes versions sont imitées par ce qu'elles font aux fichiers (_old_game).
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Shelves = preload("res://scripts/world/world_shelves.gd")
const Copies = preload("res://scripts/world/world_copies.gd")
const Metadata = preload("res://scripts/world/world_metadata.gd")
const Store = preload("res://scripts/world/world_store.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Essais = preload("res://tools/essais.gd")
# Un dossier par essai : deux lancés en même temps se gênaient.
var PLACE := "copies-mondes-%d" % OS.get_process_id()
const NOW := "0.1.3.2"
const OLD := "0.0.9.8"
var failures := 0
var checks := 0
var place := ""
var index_path := ""

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)
	else:
		print("PASS: " + label)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var real_root: String = Launcher.root
	var real_version := Metadata.game_version()
	for part: Callable in [_versions, _making, _keeping, _restoring, _interrupted, _removed, _settings, _shelves, _risk, _twice, _old_trip, _choices, _very_old, _broken, _held_worlds, _held_lists, _half_back, _half_removed, _asked, _reserved, _own_things, _measure]:
		_fresh()
		part.call()
	Launcher.root = real_root
	_play_as(real_version)
	Essais.effacer(PLACE)
	check(not DirAccess.dir_exists_absolute(place), "nothing is left behind")
	print("RESULT: %d world copies checks, %d failures" % [checks, failures])
	quit(failures)

# --- Outils ---

func _fresh() -> void:
	place = Essais.dossier(PLACE)
	index_path = place.path_join("mondes.json")
	Launcher.root = place.path_join("launcher")
	_play_as(NOW)

func _play_as(version: String) -> void:
	ProjectSettings.set_setting("application/config/version", version)

func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func _write_bytes(path: String, bytes: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()

func _json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

# Un monde déjà joué : joueur, objets, zones et eau.
func _world(catalog: Catalog, name: String, options := {}) -> Dictionary:
	var item: Dictionary = catalog.create_world(name, "42", Catalog.MODE_DEFAULT, false, options if not options.is_empty() else Generation.defaults())
	_play(catalog.world_folder(item.id), "début de " + name)
	return item

func _play(folder: String, words: String) -> void:
	_write(folder.path_join("joueur.json"), JSON.stringify({"position": [1, 2, 3], "note": words}))
	_write(folder.path_join("objets.json"), JSON.stringify({"objets": words}))
	_write(folder.path_join("eau/lacs.json"), "{}")
	_write_bytes(folder.path_join("zones/zone_0_0_0.bin"), PackedByteArray([0, 255, 10, 13, 26, 0]) + words.to_utf8_buffer())
	Metadata.opened(folder)

# Tous les fichiers d'un dossier : chemin → contenu. Les copies à part.
func _files(folder: String, inside := "") -> Dictionary:
	var result := {}
	for name in DirAccess.get_files_at(folder.path_join(inside)):
		result[inside.path_join(name)] = FileAccess.get_file_as_bytes(folder.path_join(inside).path_join(name))
	for name in DirAccess.get_directories_at(folder.path_join(inside)):
		if not (inside.is_empty() and name == Copies.FOLDER):
			result.merge(_files(folder, inside.path_join(name)))
	return result

func _leftovers(folder: String) -> bool:
	return [Copies.DRAFT, Copies.BACK, Copies.BEFORE, Copies.READY, Copies.TRASH].any(func(name: String) -> bool: return DirAccess.dir_exists_absolute(folder.path_join(Copies.FOLDER).path_join(name)))

func _names(folder: String) -> Array:
	return Copies.list(folder).map(func(copy: Dictionary) -> String: return copy.name)

func _line(id: String) -> Dictionary:
	return Copies.find(index_path, id).get("item", {})

func _edit_lines(edit: Callable) -> void:
	var data := _json(index_path)
	edit.call(data.worlds)
	_write(index_path, JSON.stringify(data, "\t"))

# Ce qu'une ancienne version garde d'une ligne (lu dans le code de la 0.0.9.8) : ses réglages à elle, rien d'autre.
const OLD_KEYS := ["id", "name", "seed", "mode", "developer_used", "created", "generation", "game_mode", "death_items", "day_cycle", "day_length", "moon_cycle", "catch_up", "attributes", "animals", "folder"]
func _old_game(keys := OLD_KEYS) -> void:
	_edit_lines(func(worlds: Array) -> void:
		for item: Dictionary in worlds:
			for key: String in item.keys():
				if not key in keys:
					item.erase(key)
			if item.has("day_length") and not item.day_length in ["12", "24", "48"]:
				item.day_length = "24")

# Un monde ouvert là-bas : ses statistiques sont réécrites, le champ inconnu reste.
func _old_play(folder: String, version: String, words: String) -> void:
	_play(folder, words)
	var stats := Metadata.read_stats(folder)
	stats.version_ouverture = version
	Metadata.write_stats(folder, stats)

# --- Les parties ---

func _versions() -> void:
	check(Metadata.world_version({}) == "" and Metadata.world_version({"version_creation": "n'importe quoi", "version_ouverture": 12}) == "", "no usable number: unknown version")
	check(Metadata.world_version({"version_creation": "0.0.9.9", "version_ouverture": "0.0.9.10"}) == "0.0.9.10", "versions compare as numbers, not text")
	check(Metadata.world_version({"version_creation": "0.0.8.1", "version_ouverture": "0.0.9.8", "version_monde": "0.1.3.2"}) == "0.1.3.2", "the newest version wins over the last one")
	check(Metadata.compared("") == "unknown" and Metadata.compared("0.1.3.10") == "newer" and Metadata.compared("0.1.3") == "older" and Metadata.compared(NOW) == "same", "compared with this game")
	var folder := place.path_join("un monde")
	check(not Metadata.write_stats(folder, {}) and not DirAccess.dir_exists_absolute(folder), "statistics never create a missing world folder")
	_write(folder.path_join(Metadata.STATS_FILE), JSON.stringify({"version_creation": "0.0.8.1", "champ_futur": {"a": 1}}))
	Metadata.opened(folder)
	_play_as(OLD)
	var stats := Metadata.opened(folder)
	check(stats.version_ouverture == OLD and stats.version_monde == NOW and Metadata.world_version(Metadata.read_stats(folder)) == NOW, "an older game opening the world does not lower its version")
	check(Metadata.read_stats(folder).champ_futur == {"a": 1.0} and int(stats.ouvertures) == 2, "an unknown field stays in the statistics")

func _making() -> void:
	var catalog := Catalog.new(index_path)
	var item := _world(catalog, "Précieux")
	var folder := catalog.world_folder(item.id)
	_write(folder.path_join("objets.json.tmp"), "coupé")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder.path_join("zones/copies")))
	_write(folder.path_join("zones/copies/a.bin"), "sous-dossier du même nom")
	var before := _files(folder)
	var first := Copies.make(folder, _line(item.id), "à la main")
	check(not first.is_empty() and first.ends_with("- version " + NOW) and not first.contains(":"), "a copy is named by date and version")
	var copied := _files(Copies.path_of(folder, first))
	check(copied.has(Copies.NOTE) and copied.has("zones/zone_0_0_0.bin") and copied.has("eau/lacs.json") and copied.has("zones/copies/a.bin"), "it holds zones, water and binary files")
	copied.erase(Copies.NOTE)
	before.erase("objets.json.tmp")
	check(copied == before, "every byte is the same, without half-written files")
	check(not DirAccess.dir_exists_absolute(Copies.path_of(folder, first).path_join(Copies.FOLDER)), "a copy never holds the copies")
	var entry: Dictionary = Copies.list(folder)[0]
	check(entry.version == NOW and entry.why == "à la main" and entry.item.id == item.id and int(entry.item.seed) == 42 and entry.size > 0, "it knows its version, reason and world")
	check(Copies.same(folder) == first and Copies.ensure(folder, item) == first and Copies.count(folder) == 1, "nothing changed: no second copy")
	check(catalog.world_size(item.id) + Copies.size(folder) == Store.folder_size(folder), "the size of a world leaves its copies out")
	var second := Copies.make(folder, item)
	var third := Copies.make(folder, item)
	check(second != first and third != second and Copies.count(folder) == 3 and _names(folder)[2] == first, "copies made in the same minute all stay, newest first")
	_write(folder.path_join("objets.json"), "changé")
	check(Copies.same(folder).is_empty(), "one changed file is enough for a new copy")
	var fourth := Copies.ensure(folder, item)
	check(not fourth.is_empty() and Copies.count(folder) == 4 and _names(folder)[0] == fourth, "and that copy is made")
	# Copie abîmée à la main : jamais prise pour une bonne copie.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Copies.path_of(folder, fourth).path_join("zones/zone_0_0_0.bin")))
	check(Copies.same(folder).is_empty(), "a copy with a missing file no longer counts as identical")
	# Coupée au milieu, ou sans monde.json.
	_write(folder.path_join(Copies.FOLDER).path_join(Copies.DRAFT).path_join(Store.BASE_FILE), "{}")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder.path_join("copies/vide")))
	check(Copies.count(folder) == 4 and Copies.list(folder).size() == 4, "an interrupted copy or a stray folder is never listed")
	check(not Copies.make(folder, item).is_empty() and not _leftovers(folder), "the next copy clears it")
	Store.delete_folder(Copies.path_of(folder, first))
	check(not first in _names(folder) and Copies.count(folder) == 4, "a copy deleted by hand just leaves the list")
	check(Copies.make(place.path_join("absent"), item).is_empty() and not Copies.last_error.is_empty() and not DirAccess.dir_exists_absolute(place.path_join("absent")), "no copy of a missing world, and nothing created")

func _keeping() -> void:
	var catalog := Catalog.new(index_path)
	var item := _world(catalog, "Rangé")
	var folder := catalog.world_folder(item.id)
	var made := []
	for number in range(5):
		_write(folder.path_join("objets.json"), str(number))
		made.append(Copies.make(folder, item))
	var world := _files(folder)
	for trap: String in ["", ".", "..", "../..", "../zones", "..\\zones", "x/y", made[0] + "/zones", Copies.DRAFT, ProjectSettings.globalize_path(folder)]:
		check(not Copies.remove(folder, trap), "refused as a copy name: « %s »" % trap)
	check(not Copies.remove("", made[0]) and Copies.count(folder) == 5 and _files(folder) == world, "nothing was deleted")
	check(Copies.keep_last(folder, 7) == 0 and Copies.keep_last(folder, 3) == 2, "only the extra copies go")
	check(_names(folder) == [made[4], made[3], made[2]], "the newest three stay")
	check(Copies.remove(folder, made[3]) and _names(folder) == [made[4], made[2]], "one chosen copy can go")
	check(Copies.keep_last(folder, 0) == 2 and not DirAccess.dir_exists_absolute(folder.path_join(Copies.FOLDER)) and _files(folder) == world, "none kept: the world itself is untouched")

func _restoring() -> void:
	var catalog := Catalog.new(index_path)
	var item := _world(catalog, "Voyage")
	var other := _world(catalog, "Voisin")
	catalog.set_rules(item.id, {"faim": 0.123456789012345})
	catalog.set_time_option(item.id, "day_length", "60")
	var folder := catalog.world_folder(item.id)
	var before := _files(folder)
	var line := _line(item.id)
	var name := Copies.make(folder, line)
	_play(folder, "plus tard")
	_write(folder.path_join("zones/zone_9_9_9.bin"), "nouvelle zone")
	_write(folder.path_join("nouveau/fichier.bin"), "nouveau dossier")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder.path_join("eau/lacs.json")))
	catalog.set_rules(item.id, {})
	catalog.set_game_mode(item.id, "survival")
	var later := _files(folder)
	var neighbour := _files(catalog.world_folder(other.id))
	check(Copies.restore(index_path, item.id, name), "a copy is taken back")
	check(_files(folder) == before, "the files are exactly those of the copy")
	check(_line(item.id) == line, "so are the settings, decimals included")
	check(Copies.count(folder) == 2 and not _leftovers(folder) and _files(Copies.path_of(folder, name)).size() == before.size() + 1, "the copies are still there")
	var kept := _files(Copies.path_of(folder, _names(folder)[0]))
	kept.erase(Copies.NOTE)
	check(kept == later, "what was there before is a copy too")
	check(_files(catalog.world_folder(other.id)) == neighbour and Catalog.new(index_path).worlds.size() == 2, "the other world did not move")
	check(Copies.restore(index_path, item.id, _names(folder)[0]) and _files(folder) == later and Copies.count(folder) == 2, "and one can go back, without a useless copy")
	# Renommé depuis.
	catalog = Catalog.new(index_path)
	catalog.rename_world(item.id, "Nouveau nom")
	folder = catalog.world_folder(item.id)
	check(Copies.count(folder) == 2 and Copies.restore(index_path, item.id, name), "a renamed world keeps its copies")
	catalog = Catalog.new(index_path)
	var now := catalog.find_world(item.id)
	check(now.name == "Nouveau nom" and now.folder == "Nouveau nom" and now.day_length == "60" and _json(folder.path_join(Store.BASE_FILE)).nom == "Nouveau nom", "today's name stays, with the old settings")
	check(not Copies.restore(index_path, item.id, "absente") and not Copies.restore(index_path, item.id, "..") and not Copies.restore(index_path, "0", name) and not Copies.last_error.is_empty(), "an unknown copy or world is refused")
	# Note effacée : la ligne vient de monde.json. Monde sans monde.json : reprenable aussi.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Copies.path_of(folder, name).path_join(Copies.NOTE)))
	catalog.set_time_option(item.id, "day_length", "12")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder.path_join(Store.BASE_FILE)))
	check(Copies.restore(index_path, item.id, name) and _line(item.id).day_length == "60" and _line(item.id).name == "Nouveau nom", "a copy without its note, for a damaged world, still works")

func _interrupted() -> void:
	var catalog := Catalog.new(index_path)
	var item := _world(catalog, "Coupé")
	var folder := catalog.world_folder(item.id)
	var copies := folder.path_join(Copies.FOLDER)
	var name := Copies.make(folder, _line(item.id))
	var old := _files(folder)
	_play(folder, "plus tard")
	var later := _files(folder)
	if OS.has_feature("windows"):
		# Un fichier tenu ouvert par un autre programme : Windows refuse de le déplacer.
		var held := FileAccess.open(folder.path_join("zones/zone_0_0_0.bin"), FileAccess.READ)
		check(not Copies.restore(index_path, item.id, name) and not Copies.last_error.is_empty(), "a locked file stops the restoration")
		held.close()
		check(_files(folder) == later and not _leftovers(folder), "the world is whole, as before")
		check(Copies.restore(index_path, item.id, name) and _files(folder) == old, "trying again works")
		_play(folder, "plus tard")
		later = _files(folder)
	# Coupé pendant que l'ancien est mis à part : annulé.
	Store.copy_folder(Copies.path_of(folder, name), copies.path_join(Copies.BACK), [Copies.NOTE])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(copies.path_join(Copies.BEFORE)))
	for entry: String in ["zones", Store.BASE_FILE]:
		Copies._rename(folder.path_join(entry), copies.path_join(Copies.BEFORE).path_join(entry))
	catalog = Catalog.new(index_path)
	check(_files(folder) == later and catalog.repair_note.is_empty(), "cut before the copy was in: the world comes back when the game starts")
	# Coupé pendant que la copie se met en place : fini.
	Copies._move(folder, copies.path_join(Copies.BEFORE))
	Store.delete_folder(copies.path_join(Copies.BACK))
	Store.copy_folder(Copies.path_of(folder, name), copies.path_join(Copies.READY), [Copies.NOTE])
	Copies._rename(copies.path_join(Copies.READY).path_join("zones"), folder.path_join("zones"))
	check(Copies.at_risk(index_path, OLD).size() == 1 and _files(folder) == old and not _leftovers(folder), "cut while the copy was going in: finished by the launcher")
	# Coupé à la toute fin : l'ancien ne revient jamais par-dessus.
	Store.copy_folder(folder, copies.path_join(Copies.TRASH), [Copies.FOLDER])
	_write(copies.path_join(Copies.TRASH).path_join("joueur.json"), "ancien")
	check(Copies.recover(folder) and _files(folder) == old and not _leftovers(folder), "cut at the very end: only the leftovers go")
	# Copie incomplète (monde.json illisible) : refusée avant de toucher au monde.
	_write(Copies.path_of(folder, name).path_join(Store.BASE_FILE), "{abîmé")
	check(not Copies.restore(index_path, item.id, name) and _files(folder) == old and not _leftovers(folder), "a damaged copy is refused, the world untouched")

func _removed() -> void:
	var catalog := Catalog.new(index_path)
	var item := _world(catalog, "Perdu")
	var folder := catalog.world_folder(item.id)
	var files := _files(folder)
	var line := _line(item.id)
	var name := Copies.make(folder, line)
	check(catalog.delete_world(item.id, true) and catalog.worlds.is_empty() and _files(folder).is_empty() and Copies.count(folder) == 1, "deleted, only its copies stay")
	var gone := Copies.removed_worlds(catalog.worlds_root, [])
	check(gone.size() == 1 and gone[0].name == "Perdu" and gone[0].count == 1 and gone[0].folder == "Perdu", "it can still be listed")
	check(Shelves.new(catalog).removed_in("default").size() == 1 and Shelves.new(catalog).removed_in("secure").is_empty(), "in its own list only")
	# Son nom repris par un autre monde, son identifiant aussi.
	var newer := _world(catalog, "perdu")
	check(catalog.world_folder(newer.id) != folder and Copies.count(folder) == 1 and Copies.count(catalog.world_folder(newer.id)) == 0, "a new world never takes its folder")
	_edit_lines(func(worlds: Array) -> void: worlds[0].id = item.id)
	var id := Copies.revive(index_path, "default", "Perdu", name)
	catalog = Catalog.new(index_path)
	var back := catalog.find_world(id)
	check(not id.is_empty() and id != item.id and catalog.worlds.size() == 2 and catalog.unreadable_worlds.is_empty(), "it comes back beside the world that took its place")
	check(back.name == "Perdu (2)" and back.seed == 42 and back.folder == "Perdu" and Copies.count(folder) == 1, "with a free name, its seed, its folder and its copies")
	var files_now := _files(folder)
	files_now.erase(Store.BASE_FILE)
	files.erase(Store.BASE_FILE)
	check(files_now == files and _json(folder.path_join(Store.BASE_FILE)).id == id, "and all its files")
	check(Copies.revive(index_path, "default", "Perdu", name).is_empty() and Copies.revive(index_path, "default", "PERDU", name).is_empty() and _files(folder).size() == files.size() + 1, "a world still in the list is never revived over itself")
	check(Copies.removed_worlds(catalog.worlds_root, ["PERDU", newer.folder]).is_empty(), "upper and lower case are the same folder")
	check(Copies.revive(index_path, "default", "..", name).is_empty() and Copies.revive(index_path, "ailleurs", "Perdu", name).is_empty() and Copies.revive(index_path, "default", "Perdu", "..").is_empty(), "trapped names are refused")
	# Sans note : monde.json suffit.
	catalog.delete_world(id, true)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Copies.path_of(folder, name).path_join(Copies.NOTE)))
	id = Copies.revive(index_path, "default", "Perdu", name)
	check(Catalog.new(index_path).find_world(id).get("seed") == 42 and Catalog.new(index_path).find_world(id).generation == Catalog.new(index_path).find_world(newer.id if newer.id != item.id else id).get("generation", back.generation), "a copy without its note is still a world")
	# Pas supprimé : seulement sa ligne perdue. Ce qui a été joué depuis la copie est copié avant de la reprendre.
	folder = Catalog.new(index_path).world_folder(id)
	for whole in [true, false]:
		_write(folder.path_join("joueur.json"), "joué depuis (%s)" % whole)
		if not whole:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(folder.path_join(Store.BASE_FILE)))
		_edit_lines(func(worlds: Array) -> void: worlds.assign(worlds.filter(func(each: Dictionary) -> bool: return each.id != id)))
		var count := Copies.count(folder)
		id = Copies.revive(index_path, "default", "Perdu", name)
		check(not id.is_empty() and FileAccess.get_file_as_string(folder.path_join("joueur.json")) != "joué depuis (%s)" % whole and Copies.count(folder) == count + 1 and Copies.list(folder, false).any(func(copy: Dictionary) -> bool: return FileAccess.get_file_as_string(Copies.path_of(folder, copy.name).path_join("joueur.json")) == "joué depuis (%s)" % whole), "only its line was lost (%s): what was played since is copied first" % ("monde.json there" if whole else "without monde.json"))
	# Sans garder les copies : plus rien.
	catalog = Catalog.new(index_path)
	check(catalog.delete_world(id) and not DirAccess.dir_exists_absolute(folder), "deleted without keeping: everything goes")
	var plain := _world(catalog, "Sans copie")
	var plain_folder := catalog.world_folder(plain.id)
	check(catalog.delete_world(plain.id, true) and not DirAccess.dir_exists_absolute(plain_folder), "no copy to keep: no empty folder left")

func _settings() -> void:
	var catalog := Catalog.new(index_path)
	var item := _world(catalog, "Futur")
	_edit_lines(func(worlds: Array) -> void:
		worlds[0].reglage_futur = {"vent": 0.25, "liste": [1, "a"]}
		worlds[0].rules = "illisible")
	var again := Catalog.new(index_path)
	check(again.set_time_option(item.id, "difficulty", "facile") and _line(item.id).reglage_futur == {"vent": 0.25, "liste": [1.0, "a"]}, "a setting from a newer version stays in the list after a save")
	check(not _line(item.id).has("rules"), "a known setting, unreadable, is still dropped")
	Metadata.write_stats(again.world_folder(item.id), {"version_creation": "0.9.1", "version_ouverture": OLD})
	Copies.make(again.world_folder(item.id), _line(item.id))
	var twin := again.duplicate_world(item.id)
	var twin_folder := again.world_folder(twin.id)
	check(twin.has("reglage_futur") and Copies.count(twin_folder) == 0 and not DirAccess.dir_exists_absolute(twin_folder.path_join(Copies.FOLDER)), "a duplicate takes the unknown setting, not the copies")
	check(Metadata.world_version(Metadata.read_stats(twin_folder)) == "0.9.1", "and it is still a world of the newer version")
	var files := _files(again.world_folder(item.id))
	for file: String in files:
		if not file in Catalog.OWN_FILES:
			check(FileAccess.get_file_as_bytes(twin_folder.path_join(file)) == files[file], "duplicated: " + file)
	# Renommer sans pouvoir enregistrer : le dossier reprend son nom.
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(index_path + ".tmp"))
	check(not again.rename_world(item.id, "Autre") and again.find_world(item.id).name == "Futur" and FileAccess.file_exists(again.world_folder(item.id).path_join("joueur.json")) and Catalog.new(index_path).world_folder(item.id).get_file() == "Futur", "a rename that cannot be saved leaves name and folder as they were")

func _shelves() -> void:
	var catalog := Catalog.new(index_path)
	var fresh := _world(catalog, "Du jour")
	var newer := _world(catalog, "Plus récent")
	var future := _world(catalog, "Terrain futur")
	var folder := catalog.world_folder(newer.id)
	Metadata.write_stats(folder, {"version_creation": "0.2.1", "version_ouverture": NOW})
	_edit_lines(func(worlds: Array) -> void: worlds[2].generation.version = Generation.VERSION + 1)
	var files := _files(folder)
	catalog = Catalog.new(index_path)
	var shelves := Shelves.new(catalog)
	var ids := func(list: String) -> Array: return shelves.shown_in(list).map(func(item: Dictionary) -> String: return item.id)
	check(ids.call("default") == [fresh.id] and ids.call("versions") == [newer.id] and ids.call("secure").is_empty(), "a newer world shows in secured versions only")
	check(shelves.is_newer(newer.id) and shelves.list_of(newer.id) == "default" and shelves.world_of(newer.id).name == "Plus récent" and _files(folder) == files, "its files and its line did not move")
	Metadata.write_stats(folder, {"version_creation": NOW})
	shelves.forget_versions()
	check(ids.call("default") == [fresh.id, newer.id], "back to its place in the right version of the game")
	var waiting := shelves.future_worlds()
	check(waiting.size() == 1 and waiting[0].list == "default" and waiting[0].item.id == future.id, "a world with an unknown terrain is shown apart")
	catalog.set_time_option(fresh.id, "difficulty", "facile")
	check(int(_line(future.id).generation.version) == Generation.VERSION + 1 and _line(future.id).name == "Terrain futur", "and its line survives a save")
	var future_folder: String = Copies.find(index_path, future.id).folder
	var name := Copies.make(future_folder, _line(future.id))
	var future_files := _files(future_folder)
	_write(future_folder.path_join("joueur.json"), "autre")
	check(not name.is_empty() and shelves.removed_in("default").is_empty() and Copies.restore(index_path, future.id, name) and _files(future_folder) == future_files, "it can be copied and taken back, and never passes for deleted")

func _risk() -> void:
	var catalog := Catalog.new(index_path)
	var shelves := Shelves.new(catalog)
	var plain := _world(catalog, "Commun")
	var safe := _world(catalog, "Abrité")
	var stored := _world(catalog, "Rangé")
	var old := _world(catalog, "Vieux")
	var nameless := _world(catalog, "Sans numéro")
	var broken := _world(catalog, "Statistiques abîmées")
	shelves.move_world(safe.id, "secure")
	shelves.move_world(stored.id, "versions")
	Metadata.write_stats(catalog.world_folder(old.id), {"version_creation": "0.0.8.1", "version_ouverture": OLD})
	DirAccess.remove_absolute(ProjectSettings.globalize_path(catalog.world_folder(nameless.id).path_join(Metadata.STATS_FILE)))
	_write(catalog.world_folder(broken.id).path_join(Metadata.STATS_FILE), "{coupé")
	var names := func(version: String) -> Array:
		var result := Copies.at_risk(index_path, version).map(func(each: Dictionary) -> String: return each.name)
		result.sort()
		return result
	check(names.call(NOW) == ["Statistiques abîmées"], "same version: only the world whose version is lost")
	check(names.call(OLD) == ["Abrité", "Commun", "Rangé", "Statistiques abîmées"], "older version: newer worlds of all three lists")
	check(names.call("0.0.7.4").size() == 6, "before versions were noted: a world without a number too")
	var risk := Copies.at_risk(index_path, OLD)
	check(risk.all(func(each: Dictionary) -> bool: return each.same.is_empty() and each.count == 0) and Copies.crowded(risk).is_empty(), "no copy yet, nothing crowded")
	check(Copies.before_launch(index_path, OLD, risk) and Copies.at_risk(index_path, OLD).all(func(each: Dictionary) -> bool: return not each.same.is_empty() and each.count == 1), "each one gets its copy")
	Copies.before_launch(index_path, OLD, Copies.at_risk(index_path, OLD))
	check(Copies.at_risk(index_path, OLD).all(func(each: Dictionary) -> bool: return each.count == 1), "unchanged worlds are not copied again")
	Copies.after_return(index_path)
	var folder := catalog.world_folder(plain.id)
	for number in range(3):
		_write(folder.path_join("objets.json"), str(number))
		Copies.make(folder, plain)
	_write(folder.path_join("objets.json"), "encore")
	risk = Copies.at_risk(index_path, OLD)
	check(Copies.crowded(risk).map(func(each: Dictionary) -> String: return each.name) == ["Commun"], "one copy too many is announced")
	check(Copies.before_launch(index_path, OLD, risk, true) and Copies.count(folder) == Copies.MANY and not Copies.same(folder).is_empty(), "only the last ones kept, the new one included")
	# Monde changé, ou copie effacée, entre la question et le lancement.
	risk = Copies.at_risk(index_path, OLD)
	_write(folder.path_join("objets.json"), "changé entre-temps")
	check(Copies.before_launch(index_path, OLD, risk) and not Copies.same(folder).is_empty(), "a world changed since the question is copied as it is now")
	risk = Copies.at_risk(index_path, OLD)
	Copies.keep_last(folder, 0)
	check(Copies.before_launch(index_path, OLD, risk) and Copies.count(folder) == 1, "a copy deleted since the question is made again")
	# Une copie impossible : pas de lancement.
	_write(folder.path_join("objets.json"), "dernier")
	Store.delete_folder(folder.path_join(Copies.FOLDER))
	_write(folder.path_join(Copies.FOLDER), "un fichier à la place du dossier")
	check(not Copies.before_launch(index_path, OLD, Copies.at_risk(index_path, OLD)) and Copies.last_error.contains("Commun"), "a failed copy stops the launch and names the world")

# Le même monde dans deux listes, le premier dossier refait vide (déplacement coupé en 0.1.3.3) : c'est le vrai qui a sa copie avant une vieille version.
func _twice() -> void:
	var catalog := Catalog.new(index_path)
	var shelves := Shelves.new(catalog)
	var item := _world(catalog, "Double")
	var first := catalog.world_folder(item.id)
	shelves.move_world(item.id, "versions")
	var true_folder: String = shelves.catalogs.versions.world_folder(item.id)
	var row: Dictionary = _json(shelves.catalogs.versions.storage_path).worlds[0]
	Store.write_json(index_path, {"version": 1, "worlds": [row]}, true)
	Store.write_json(first.path_join(Store.BASE_FILE), Store.base_data(item))
	var risk := Copies.at_risk(index_path, OLD)
	check(Copies.before_launch(index_path, OLD, risk) and Copies.count(true_folder) == 1 and Copies.count(first) == 0, "a world in two lists: the real one gets its copy")
	Copies.after_return(index_path)
	check(Copies.count(true_folder) == 1 and FileAccess.file_exists(true_folder.path_join(Store.PLAYER_FILE)), "and it is still there on the way back")
	# 0.1.3.6 (#448) : « Copier tous tes mondes » prend lui aussi le vrai, dans un sens comme dans l'autre.
	var one := func() -> Array: return Copies.entries(index_path, true).filter(func(each: Dictionary) -> bool: return each.item.id == item.id).map(func(each: Dictionary) -> String: return each.folder)
	check(one.call() == [true_folder] and Copies.find(index_path, item.id).list == "versions", "counted once: the real one, not the empty one before it")
	DirAccess.rename_absolute(ProjectSettings.globalize_path(first), ProjectSettings.globalize_path(first + " vide"))
	DirAccess.rename_absolute(ProjectSettings.globalize_path(true_folder), ProjectSettings.globalize_path(first))
	DirAccess.rename_absolute(ProjectSettings.globalize_path(first + " vide"), ProjectSettings.globalize_path(true_folder))
	check(one.call() == [first] and Copies.find(index_path, item.id).list == "default", "the other way round too")

func _old_trip() -> void:
	var options := Generation.defaults()
	var catalog := Catalog.new(index_path)
	var played := _world(catalog, "Joué", options)
	var quiet := _world(catalog, "Tranquille", options)
	var renamed := _world(catalog, "Avant", options)
	var deleted := _world(catalog, "Supprimé", options)
	for each: Dictionary in [played, quiet, renamed, deleted]:
		catalog.set_game_mode(each.id, "survival")
		catalog.set_rules(each.id, {"faim": 0.5})
	catalog.set_time_option(quiet.id, "day_length", "60")
	catalog._change(played.id, {"creative_used": true})
	# Ouvert en dernier par une version qui ne notait pas encore « version_monde ».
	Metadata.write_stats(catalog.world_folder(played.id), {"version_creation": "0.0.9.2", "version_ouverture": "0.1.3.1"})
	var before := _files(catalog.world_folder(played.id))
	# Tous les réglages écrits, ceux d'origine compris (le jeu les écrit dès qu'il relit sa liste).
	Catalog.new(index_path)._save_worlds()
	var lines := {}
	for each: Dictionary in [played, quiet, renamed]:
		lines[each.id] = _line(each.id)
	check(Copies.before_launch(index_path, OLD, Copies.at_risk(index_path, OLD)) and Copies.waiting(), "ready to launch the old version")
	Copies.note_process(1234)
	check(int(_json(Copies.return_path()).programme) == 1234 and _json(Copies.return_path()).lignes.size() == 4, "the program is noted, the rest stays")
	# Là-bas : la liste réécrite, un monde joué, un renommé, un supprimé, un créé.
	_old_game()
	check(not _line(played.id).has("rules") and _line(quiet.id).day_length == "24", "the old version forgets what it does not know")
	_play_as(OLD)
	_old_play(catalog.world_folder(played.id), OLD, "joué là-bas")
	var there := _files(catalog.world_folder(played.id))
	var old_catalog := Catalog.new(index_path)
	old_catalog.rename_world(renamed.id, "Après")
	old_catalog.delete_world(deleted.id)
	var made := _world(old_catalog, "Créé là-bas")
	_play_as(NOW)
	var choices := Copies.after_return(index_path)
	check(choices.size() == 1 and choices[0].id == played.id and choices[0].version == OLD, "only the world played there asks for a choice")
	check(_line(played.id) == lines[played.id] and _line(quiet.id) == lines[quiet.id], "forgotten settings are back, the custom day length too")
	check(_line(renamed.id).name == "Après" and _line(renamed.id).folder == "Après" and _line(renamed.id).rules == lines[renamed.id].rules, "the new name stays, with the settings")
	check(_line(deleted.id).is_empty() and _line(made.id).name == "Créé là-bas", "a world deleted there stays deleted, one made there stays")
	catalog = Catalog.new(index_path)
	var folder := catalog.world_folder(played.id)
	check(Metadata.world_version(Metadata.read_stats(folder)) == "0.1.3.1", "the newest version of the world is not forgotten")
	check(Copies.waiting() and Copies.pending() == choices and not _json(Copies.return_path()).has("lignes"), "only the choice is still noted")
	check(Copies.after_return(index_path) == choices, "asking again changes nothing")
	# Reprendre la copie d'avant.
	check(Copies.choose(index_path, played.id, true) and _files(folder) == before and _line(played.id) == lines[played.id], "going back gives the world as it was")
	var kept := _files(Copies.path_of(folder, _names(folder)[0]))
	check(kept["zones/zone_0_0_0.bin"] == there["zones/zone_0_0_0.bin"] and Copies.list(folder)[0].why.contains(OLD), "what was played there is a copy")
	check(not Copies.waiting() and Copies.pending().is_empty() and not Copies.choose(index_path, played.id, true), "nothing left to choose")
	# Rien joué : rien à choisir. Une version qui connaît le panneau peut enlever ses réglages.
	check(Copies.before_launch(index_path, "0.1.2.5", Copies.at_risk(index_path, "0.1.2.5")), "a version that knows the panel")
	catalog = Catalog.new(index_path)
	catalog.set_rules(quiet.id, {})
	check(Copies.after_return(index_path).is_empty() and not _line(quiet.id).has("rules") and not Copies.waiting(), "settings removed on purpose stay removed")

func _choices() -> void:
	var catalog := Catalog.new(index_path)
	var item := _world(catalog, "Deux fois")
	var other := _world(catalog, "Effacé")
	var folder := catalog.world_folder(item.id)
	var before := _files(folder)
	Copies.before_launch(index_path, OLD, Copies.at_risk(index_path, OLD))
	_old_play(folder, OLD, "première partie")
	_old_play(catalog.world_folder(other.id), OLD, "aussi")
	check(Copies.after_return(index_path).size() == 2, "two worlds to choose for")
	var first: String = Copies.pending().filter(func(each: Dictionary) -> bool: return each.id == item.id)[0].copie
	# Pas de choix, et une autre version ; trop de copies : celle qui attend un choix reste.
	for number in range(3):
		_write(folder.path_join("objets.json"), str(number))
		Copies.make(folder, _line(item.id))
	_old_play(folder, OLD, "entre les deux")
	check(Copies.before_launch(index_path, "0.0.9.20", Copies.at_risk(index_path, "0.0.9.20"), true) and Copies.pending().size() == 2, "the choices wait through another launch")
	check(first in _names(folder) and Copies.count(folder) == Copies.MANY + 1, "cleaning keeps the copy a choice may still need")
	_old_play(folder, "0.0.9.20", "deuxième partie")
	catalog.delete_world(other.id)
	var choices := Copies.after_return(index_path)
	check(choices.size() == 1 and choices[0].id == item.id and choices[0].copie == first, "played twice: still the copy from before the first time; deleted world: no choice left")
	check(Copies.choose(index_path, item.id, true) and _files(folder) == before, "it gives back the world from before both")
	# L'autre sens : garder.
	Copies.before_launch(index_path, OLD, Copies.at_risk(index_path, OLD))
	_old_play(folder, OLD, "gardée")
	var there := _files(folder)
	Copies.after_return(index_path)
	there[Metadata.STATS_FILE] = _files(folder)[Metadata.STATS_FILE]
	var count := Copies.count(folder)
	check(Copies.choose(index_path, item.id, false) and _files(folder) == there and Copies.count(folder) == count and not Copies.waiting(), "keeping the game changes nothing, the copy stays")
	# Retour jamais traité avant un nouveau lancement (launcher fermé).
	catalog = Catalog.new(index_path)
	catalog.set_rules(item.id, {"faim": 2.0})
	Copies.before_launch(index_path, OLD, Copies.at_risk(index_path, OLD))
	_old_game()
	_old_play(folder, OLD, "launcher fermé")
	Copies.before_launch(index_path, "0.0.9.20", Copies.at_risk(index_path, "0.0.9.20"))
	check(_line(item.id).rules == {"faim": 2.0} and Copies.pending().size() == 1, "a return never handled is handled before the next launch")
	# Choix fait pendant qu'une autre version est notée : les réglages notés restent.
	check(Copies.choose(index_path, item.id, true) and _json(Copies.return_path()).lignes.has(item.id), "choosing then does not forget the noted settings")
	_old_game()
	check(Copies.after_return(index_path).is_empty() and _line(item.id).rules == {"faim": 2.0} and not Copies.waiting(), "they come back, and the restored world asks nothing")

# Avant la 0.0.5.20 : « folder » et « generation » oubliés, chaque monde recommencé dans un dossier à son identifiant.
func _very_old() -> void:
	var catalog := Catalog.new(index_path)
	var played := _world(catalog, "Très vieux")
	var quiet := _world(catalog, "Pas ouvert")
	var folder := catalog.world_folder(played.id)
	var files := _files(folder)
	var line := _line(played.id)
	Copies.before_launch(index_path, "0.0.5.15", Copies.at_risk(index_path, "0.0.5.15"))
	_old_game(["id", "name", "seed", "mode", "developer_used", "created"])
	for each: Dictionary in [played, quiet]:
		_write(catalog.worlds_root.path_join(each.id).path_join(Store.BASE_FILE), JSON.stringify({"format": 1, "id": each.id, "nom": each.name, "graine": 42}))
	_write(catalog.worlds_root.path_join(played.id).path_join("joueur.json"), "joué là-bas")
	check(Copies.after_return(index_path).is_empty() and _line(played.id) == line and _files(folder) == files, "the world finds its own folder again, untouched")
	check(Copies.count(folder) == 2 and Copies.list(folder)[0].why.contains("0.0.5.15") and _files(Copies.path_of(folder, _names(folder)[0]))["joueur.json"].get_string_from_utf8() == "joué là-bas", "what was played there is one of its copies")
	check(not DirAccess.dir_exists_absolute(catalog.worlds_root.path_join(played.id)) and not DirAccess.dir_exists_absolute(catalog.worlds_root.path_join(quiet.id)) and Copies.count(catalog.world_folder(quiet.id)) == 1, "no stray folder, no copy of a world never opened there")
	check(Catalog.new(index_path).worlds.size() == 2 and Copies.restore(index_path, played.id, _names(folder)[0]) and Catalog.new(index_path).world_folder(played.id) == folder and Catalog.new(index_path).find_world(played.id).generation.get("version", 0) == 0, "that game can be taken back, with its old terrain")
	# Le jeu d'aujourd'hui ouvert avant le launcher : il a déjà donné un nom au dossier recommencé.
	catalog = Catalog.new(index_path)
	files = _files(folder)
	Copies.before_launch(index_path, "0.0.5.15", Copies.at_risk(index_path, "0.0.5.15"))
	_old_game(["id", "name", "seed", "mode", "developer_used", "created"])
	_write(catalog.worlds_root.path_join(played.id).path_join(Store.BASE_FILE), JSON.stringify({"format": 1, "id": played.id, "nom": played.name, "graine": 42}))
	_write(catalog.worlds_root.path_join(played.id).path_join("joueur.json"), "encore là-bas")
	var strayed := Catalog.new(index_path).world_folder(played.id)
	var count := Copies.count(folder)
	Copies.after_return(index_path)
	check(strayed != folder and not DirAccess.dir_exists_absolute(strayed) and Catalog.new(index_path).world_folder(played.id) == folder and _files(folder) == files and Copies.count(folder) == count + 1, "even when the new game was opened before the launcher")

func _broken() -> void:
	var catalog := Catalog.new(index_path)
	var item := _world(catalog, "Fragile")
	var folder := catalog.world_folder(item.id)
	catalog.set_rules(item.id, {"faim": 0.5})
	var name := Copies.make(folder, _line(item.id))
	# retour.json abîmé, ou d'une forme inattendue.
	_write(Copies.return_path(), "{coupé")
	check(Copies.pending().is_empty() and Copies.after_return(index_path).is_empty() and not Copies.waiting() and FileAccess.file_exists(Copies.return_path() + ".illisible"), "an unreadable return file is set aside")
	_write(Copies.return_path(), JSON.stringify({"version": 3, "mondes": [], "lignes": "x", "choix": [1, {"id": 2}, {"id": "x"}]}))
	check(Copies.after_return(index_path).is_empty() and not Copies.waiting() and _line(item.id).rules == {"faim": 0.5}, "one with the wrong shape does no harm")
	check(not Copies.still_open(), "no program noted: nothing is open")
	# worlds.json abîmé pendant le passage : rien d'écrit, et ce qui est noté reste.
	Copies.before_launch(index_path, OLD, Copies.at_risk(index_path, OLD))
	var good := FileAccess.get_file_as_string(index_path)
	_write(index_path, "{abîmé")
	var files := _files(folder)
	check(Copies.after_return(index_path).is_empty() and Copies.waiting(), "unreadable list: the return waits")
	check(Copies.at_risk(index_path, OLD).is_empty() and Copies.before_launch(index_path, OLD, []) and _json(Copies.return_path()).lignes.has(item.id), "even through another launch")
	check(not Copies.restore(index_path, item.id, name) and Copies.revive(index_path, "default", "Fragile", name).is_empty() and Copies.last_error.contains("illisible"), "nothing is taken back into an unreadable list")
	check(Shelves.new(Catalog.new(index_path)).removed_in("default").is_empty(), "its worlds do not pass for deleted")
	check(FileAccess.get_file_as_string(index_path) == "{abîmé" and _files(folder) == files, "the list and the world were not touched")
	_write(index_path, good)
	_old_game()
	check(Copies.after_return(index_path).is_empty() and _line(item.id).rules == {"faim": 0.5} and not Copies.waiting(), "list repaired: the settings come back")
	# Un choix en attente et une liste illisible : il n'est pas oublié.
	Copies.before_launch(index_path, OLD, Copies.at_risk(index_path, OLD))
	_old_play(folder, OLD, "là-bas")
	good = FileAccess.get_file_as_string(index_path)
	_write(index_path, "{abîmé")
	Copies.after_return(index_path)
	_write(index_path, good)
	check(Copies.after_return(index_path).size() == 1, "a world played there still asks once the list is repaired")
	_write(index_path, "{abîmé")
	check(not Copies.choose(index_path, item.id, false) and Copies.after_return(index_path).size() == 1 and Copies.pending().size() == 1, "a choice is not dropped because the list is unreadable")
	_write(index_path, good)
	check(Copies.choose(index_path, item.id, false) and not Copies.waiting(), "and can be made afterwards")
	# OrbMeka Bureau 0.3 : la note tenue un instant par un autre programme, qui la laisse renommer mais pas lire (un antivirus) : elle attend, elle n'est pas abîmée.
	if OS.has_feature("windows"):
		Copies.before_launch(index_path, OLD, Copies.at_risk(index_path, OLD))
		_old_game()
		var aside := Copies.return_path() + ".illisible"
		DirAccess.remove_absolute(_safe(ProjectSettings.globalize_path(aside)))
		var sign := _safe(ProjectSettings.globalize_path(index_path.get_base_dir().path_join("tenue.txt")))
		var holder := OS.create_process("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", "$held = [IO.File]::Open('%s', 'Open', 'Read', 'Delete'); Set-Content -LiteralPath '%s' 'oui'; Start-Sleep 30" % [ProjectSettings.globalize_path(Copies.return_path()).replace("'", "''"), sign.replace("'", "''")]])
		var start := Time.get_ticks_msec()
		while not FileAccess.file_exists(sign) and Time.get_ticks_msec() - start < 20000:
			OS.delay_msec(20)
		check(FileAccess.open(Copies.return_path(), FileAccess.READ) == null and Copies.after_return(index_path).is_empty() and Copies.waiting() and not FileAccess.file_exists(aside) and not _line(item.id).has("rules"), "held for a moment: the note waits, it is not taken for a damaged one")
		OS.kill(holder)
		OS.delay_msec(400)
		check(Copies.after_return(index_path).is_empty() and _line(item.id).rules == {"faim": 0.5} and not Copies.waiting(), "let go: the settings come back")
		DirAccess.remove_absolute(sign)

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

# OrbMeka Bureau 0.3 : un fichier tenu au moment où il est lu n'est jamais pris pour absent ou vide. Rien ne se fait sans ce monde, rien n'est récrit, et c'est dit.
func _held_worlds() -> void:
	if not OS.has_feature("windows"):
		return
	_play_as("0.1.3.11")
	var data := place.path_join("instance")
	_write(data.path_join("instance.json"), JSON.stringify({"version": "0.1.3.11", "rangement": 1}))
	index_path = data.path_join("worlds.json")
	var tree: Catalog = load("res://scripts/world/world_tree.gd").new(index_path)
	var item := _world(tree, "Tenu")
	var folder := tree.world_folder(item.id)
	var base := folder.path_join(Store.BASE_FILE)
	var content := _json(base)
	content.nouveau = {"b": 3}
	_write(base, JSON.stringify(content, "\t"))
	var line := _line(item.id)
	var before := "0.1.3.6"
	var risk := []
	_held([base], func() -> void:
		risk.append_array(Copies.at_risk(index_path, before))
		check(not Copies.before_launch(index_path, before, risk) and Copies.last_error.contains("« Tenu »"), "monde.json held: an older version is not launched without a copy of this world: " + Copies.last_error)
		check(not Copies.protect(index_path, "avant") and Copies.last_error.contains("« Tenu »"), "nor is « all copied » said")
		check(not Copies.write_whole(folder, line.merged({"name": "Autre"}, true)) and not Copies.note_next(folder, "Autre"), "it is not written over"))
	check(_json(base).get("nouveau") == {"b": 3.0} and _json(base).nom == "Tenu", "what a newer version said is still there")
	check(not Copies.before_launch(index_path, before, risk) and Copies.count(folder) == 0, "free again: what was looked at while it was held is not enough")
	check(Copies.before_launch(index_path, before, Copies.at_risk(index_path, before)) and Copies.count(folder) == 1, "looked at again: copied, then launched")
	_old_play(folder, before, "là-bas")
	var stats := Metadata.read_stats(folder)
	stats.temps_de_jeu = 36000.0
	stats.erase("version_monde")
	Metadata.write_stats(folder, stats)
	var note := FileAccess.get_file_as_string(Copies.return_path())
	_held([base], func() -> void: check(Copies.after_return(index_path).is_empty() and _json(Copies.return_path()).has("mondes"), "back from there, monde.json held: the note waits"))
	_write(Copies.return_path(), note)
	_held([folder.path_join(Metadata.STATS_FILE)], func() -> void: Copies.after_return(index_path))
	check(Metadata.read_stats(folder).get("temps_de_jeu") == 36000.0, "its statistics held: not written over")
	check(Copies.after_return(index_path).size() == 1 and Metadata.world_version(Metadata.read_stats(folder)) == "0.1.3.11" and Metadata.read_stats(folder).get("temps_de_jeu") == 36000.0, "free again: everything is done")
	_held([base], func() -> void: check(not Copies.choose(index_path, item.id, false) and Copies.pending().size() == 1, "the choice waits too"))
	check(Copies.choose(index_path, item.id, false) and Copies.pending().is_empty(), "and can be made afterwards")

func _held_lists() -> void:
	if not OS.has_feature("windows"):
		return
	var catalog := Catalog.new(index_path)
	var item := _world(catalog, "Listé")
	var folder := catalog.world_folder(item.id)
	_held([index_path], func() -> void: check(not Copies.before_launch(index_path, OLD, Copies.at_risk(index_path, OLD)), "the list held: an older version is not launched without copies"))
	Copies.before_launch(index_path, OLD, Copies.at_risk(index_path, OLD))
	var note := FileAccess.get_file_as_string(Copies.return_path())
	_held([Copies.return_path()], func() -> void: check(not Copies.before_launch(index_path, OLD, []) or FileAccess.get_file_as_string(Copies.return_path()) == note, "the note of the return held: not written over"))
	check(FileAccess.get_file_as_string(Copies.return_path()) == note, "it still says the same")
	# Une version d'avant « folder » a recommencé le monde ailleurs, et le vrai monde.json est tenu au retour.
	DirAccess.remove_absolute(_safe(Copies.return_path()))
	Copies.before_launch(index_path, "0.0.5.15", Copies.at_risk(index_path, "0.0.5.15"))
	_old_game(["id", "name", "seed", "mode", "developer_used", "created"])
	_held([folder.path_join(Store.BASE_FILE)], func() -> void: check(Copies.after_return(index_path).is_empty() and Copies.waiting(), "the monde.json of its real folder held: the note waits"))
	Copies.after_return(index_path)
	check(Catalog.new(index_path).world_folder(item.id) == folder, "free again: the world finds its own folder")

# Une reprise coupée qui ne peut pas se finir : il manque des fichiers au monde.
func _half_back() -> void:
	if not OS.has_feature("windows"):
		return
	var catalog := Catalog.new(index_path)
	var item := _world(catalog, "Repris")
	var folder := catalog.world_folder(item.id)
	var name := Copies.make(folder, _line(item.id))
	_play(folder, "plus tard")
	var root := folder.path_join(Copies.FOLDER)
	Copies._move(folder, root.path_join(Copies.BEFORE))
	Store.copy_folder(Copies.path_of(folder, name), root.path_join(Copies.READY), [Copies.NOTE])
	var held := FileAccess.open(root.path_join(Copies.READY).path_join("objets.json"), FileAccess.READ)
	check(Copies.make(folder, _line(item.id)).is_empty() and Copies.count(folder) == 1, "half taken back: no copy of what is left of it: " + Copies.last_error)
	check(not Copies.before_launch(index_path, OLD, Copies.at_risk(index_path, OLD)), "not launched in an older version")
	check(not Copies.restore(index_path, item.id, name) and Copies.last_error.contains("« Repris »"), "nor taken back again: " + Copies.last_error)
	held.close()
	check(Copies.recover(folder) and _files(folder)["objets.json"].get_string_from_utf8().contains("début") and not _leftovers(folder), "free again: it is finished")

# Une copie s'en va d'un coup, ou reste entière : à moitié effacée, elle se reprenait encore.
func _half_removed() -> void:
	var catalog := Catalog.new(index_path)
	var item := _world(catalog, "Gardé")
	var folder := catalog.world_folder(item.id)
	var root := folder.path_join(Copies.FOLDER)
	var name := Copies.make(folder, _line(item.id))
	var path := Copies.path_of(folder, name)
	var files := _files(path)
	if OS.has_feature("windows"):
		var held := FileAccess.open(path.path_join("monde.json"), FileAccess.READ)
		check(not Copies.remove(folder, name) and _files(path) == files and Copies.count(folder) == 1, "a file of it open elsewhere: it stays, whole")
		held.close()
	# Programme arrêté pendant l'effacement : le reste ne se voit plus, et part avec la copie suivante.
	var left := root.path_join(Copies.DRAFT + "-1-2")
	Store.copy_folder(path, left)
	check(_names(folder) == [name] and Copies.path_of(folder, left.get_file()).is_empty(), "what is left of a removed copy is never shown nor taken back")
	check(Copies.remove(folder, name) and Copies.count(folder) == 0 and DirAccess.get_directories_at(root).is_empty(), "removed: nothing is left, the old remains neither %s" % [DirAccess.get_directories_at(root)])

# Windows n'a pas répondu : pas « ne joue plus », sauf là où il ne répond jamais.
func _asked() -> void:
	if not OS.has_feature("windows"):
		return
	_write(Copies.return_path(), JSON.stringify({"version": OLD, "programme": 4}))
	check(not Copies.still_open(), "the program noted is not the game")
	var script: GDScript = Copies
	var before: Variant = script.get("task_list")
	# Il s'ouvre, mais refuse ces mots.
	script.set("task_list", "whoami.exe")
	check(Copies.still_open(), "Windows could not be asked: it may still be open")
	script.set("_answers", false)
	check(not Copies.still_open(), "where it never answers, nothing stays closed for ever")
	script.set("task_list", before)
	script.set("_answers", true)
	check(not Store.same_json("42", 42) and Store.same_json(42, 42.0) and Store.same_json({"graine": 42}, {"graine": 42.0}), "a text and a number are compared without stopping")

# Une adresse de ce dossier d'essai, avant d'effacer ou de relier ; sinon tout s'arrête, sur une adresse sans danger.
func _safe(path: String) -> String:
	if Essais.dedans(path, place):
		return ProjectSettings.globalize_path(path)
	check(false, "outside of the trial folder: « %s »" % path)
	quit(9)
	return ProjectSettings.globalize_path(place.path_join("refusé"))

# 0.1.3.6 : une instance où arrivent des mondes n'est qu'à une copie à la fois ; un monde changé pendant ce temps n'est pas copié.
func _reserved() -> void:
	var catalog := Catalog.new(index_path)
	var ids := ["Un", "Deux", "Trois"].map(func(name: String) -> String: return _world(catalog, name).id)
	for version: String in ["0.1.3.3", "0.1.3.6"]:
		var data := place.path_join("instances/" + version)
		var to := data.path_join("worlds.json")
		var places := data.path_join("launcher")
		_write(data.path_join("instance.json"), JSON.stringify({"version": version}))
		var batch := {}
		# Ranger l'instance reprend puis rend le même fichier : ouvert, seul Windows refuse de l'effacer (les instances n'existent que là).
		check(Copies.send(index_path, ids[0], to, version, batch) == "Un" and (DirAccess.get_files_at(places).size() == 1 or not OS.has_feature("windows")), version + ": reserved during the copy")
		# Refait sous le même nom dans une autre fenêtre, puis sans monde.json dès le départ.
		var base: String = catalog.world_folder(ids[1]).path_join(Store.BASE_FILE)
		var kept := FileAccess.get_file_as_string(base)
		_write(base, kept.replace(ids[1], "777"))
		check(Copies.send(index_path, ids[1], to, version, batch).is_empty() and Copies.last_error.contains("« Deux » a changé"), version + ": another world in its place: " + Copies.last_error)
		batch = {}
		check(DirAccess.get_files_at(places).is_empty(), version + ": free again at the end")
		DirAccess.remove_absolute(_safe(base))
		check(Copies.send(index_path, ids[1], to, version) == "Deux" and _json(data.path_join("mondes/Deux/monde.json")).graine == 42 and not FileAccess.file_exists(base), version + ": without monde.json, made again in the copy only")
		_write(base, kept)
		# Un fichier ouvert ne retient les autres que sous Windows, où sont les instances.
		if OS.has_feature("windows"):
			var other := FileAccess.open(places.path_join("rangement-1.txt"), FileAccess.WRITE)
			check(Copies.send(index_path, ids[2], to, version).is_empty() and Copies.last_error.contains("Un autre programme"), version + ": another copy there: " + Copies.last_error)
			other = FileAccess.open(places.path_join("ouverte-1.txt"), FileAccess.WRITE)
			check(Copies.send(index_path, ids[2], to, version).is_empty() and Copies.last_error.contains("Le jeu est ouvert"), version + ": open in another window: " + Copies.last_error)
			var mine := Store.Files.hold(places, "ouverte")
			check(Copies.send(index_path, ids[2], to, version) == "Trois", version + ": this program is in it: the other is its launcher")
			Store.Files.release(mine)
			other.close()

# 0.1.3.6 : supprimer toutes les copies ne prend que celles du jeu, jamais ce que le joueur a mis à côté ou derrière un raccourci.
func _own_things() -> void:
	var catalog := Catalog.new(index_path)
	var item := _world(catalog, "Rangé")
	var folder := catalog.world_folder(item.id)
	var root := folder.path_join(Copies.FOLDER)
	var outside := place.path_join("ailleurs")
	var made := Copies.make(folder, item)
	_write(outside.path_join("photo.txt"), "à moi")
	_write(root.path_join("notes.txt"), "à moi")
	_write(root.path_join("Château/monde.json"), "{}")
	var Instances: GDScript = load("res://scripts/launcher/instances.gd")
	Instances._link(_safe(root.path_join("Raccourci")), _safe(outside))
	Instances._link(_safe(root.path_join(made + " (9)")), _safe(root.path_join(made)))
	check(Copies.count(folder) == 2 and not Copies.remove(folder, "Château") and not Copies.remove(folder, "Raccourci"), "a world or a folder of the player is not a copy")
	check(Copies.remove(folder, made + " (9)") and Copies.same(folder) == made, "a shortcut to a copy goes alone")
	check(Copies.keep_last(folder, 0) == 1 and Array(DirAccess.get_directories_at(root)) == ["Château", "Raccourci"] and FileAccess.file_exists(root.path_join("notes.txt")) and FileAccess.file_exists(outside.path_join("photo.txt")), "the copies go, what the player put there stays")
	DirAccess.remove_absolute(_safe(root.path_join("Raccourci")))

# 84 petits mondes de 30 Ko : le temps avant de lancer (noté seulement, jamais jugé).
func _measure() -> void:
	var catalog := Catalog.new(index_path)
	for number in range(84):
		var item := _world(catalog, "M%d" % number)
		for zone in range(8):
			var bytes := PackedByteArray()
			bytes.resize(3600)
			bytes.fill(number)
			_write_bytes(catalog.world_folder(item.id).path_join("zones/zone_%d_0_0.bin" % zone), bytes)
	var start := Time.get_ticks_msec()
	var risk := Copies.at_risk(index_path, OLD)
	var asked := Time.get_ticks_msec()
	var ok := Copies.before_launch(index_path, OLD, risk)
	var copied := Time.get_ticks_msec()
	var again := Copies.at_risk(index_path, OLD)
	var seen := Time.get_ticks_msec()
	ok = Copies.before_launch(index_path, OLD, again) and ok
	var ready := Time.get_ticks_msec()
	Copies.after_return(index_path)
	var back := Time.get_ticks_msec()
	check(ok and risk.size() == 84 and again.all(func(each: Dictionary) -> bool: return each.count == 1), "84 worlds copied once")
	print("MESURE 84 mondes : at_risk %d ms, before_launch avec copies %d ms ; déjà copiés : %d + %d ms ; retour %d ms" % [asked - start, copied - asked, seen - copied, ready - seen, back - ready])
	Shelves.new(Catalog.new(index_path)).shown_in("versions")
	print("MESURE listes ouvertes et versions lues : %d ms" % (Time.get_ticks_msec() - back))
