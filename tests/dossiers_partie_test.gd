extends SceneTree
# 0.1.3.4 (#441) : un monde ouvert, pendant que son dossier bouge dans l'explorateur : la partie s'enregistre dans le vrai, jamais dans un dossier refait
# à l'ancienne place. Et les fichiers d'à côté (.tmp) d'un arrêt brutal, les vraies lignes d'une ancienne liste, un monde dans deux listes.
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const Store = preload("res://scripts/world/world_store.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Tree_ = preload("res://scripts/world/world_tree.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Copies = preload("res://scripts/world/world_copies.gd")
const Metadata = preload("res://scripts/world/world_metadata.gd")
var name_ := "dossiers-partie-%d" % OS.get_process_id()
var place := ""
var top := ""
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	for part: Callable in [_moving, _main_game, _half_written, _true_lines, _two_lists]:
		print("--- ", part.get_method())
		place = Essais.dossier(name_)
		top = place.path_join("mondes")
		part.call()
	Essais.effacer(name_)
	check(not DirAccess.dir_exists_absolute(place), "nothing is left behind")
	print("RESULT: %d open world checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func _shift(from: String, to: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(to.get_base_dir()))
	check(DirAccess.rename_absolute(ProjectSettings.globalize_path(from), ProjectSettings.globalize_path(to)) == OK, "moved: « %s »" % to.trim_prefix(place + "/"))

func _instance(version := "0.1.3.4") -> void:
	_write(place.path_join(Folders.INSTANCE), JSON.stringify({"nom": "Essai", "version": version, "rangement": 1}))

func _saved_x(folder: String) -> float:
	var saved := Folders.read(folder.path_join(Store.PLAYER_FILE))
	return snappedf(float(str(saved.get("position", [0.0])[0])), 0.5) if saved.get("position") is Array else -1.0

func _open(item: Dictionary, folder: String) -> Node3D:
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	world.generation_options = Generation.defaults()
	world.terrain_seed = item.seed
	world.save_folder = folder
	root.add_child(world)
	world.set_process(false)
	return world

func _moving() -> void:
	_instance()
	var tree := Tree_.new(place.path_join(Folders.LIST))
	var item: Dictionary = tree.create_world("Château", "42", Catalog.MODE_DEFAULT, false, Generation.defaults())
	var folder := top.path_join("Château")
	var world := _open(item, folder)
	check(world.save_id == item.id and world.save_now() and FileAccess.file_exists(folder.path_join(Store.PLAYER_FILE)), "the open world is saved in its folder")
	# Glissé dans un dossier, dans l'explorateur ; le jeu enregistre sans avoir repris la main.
	_shift(folder, top.path_join("Souvenirs/Château"))
	world.player.global_position.x = 12.0
	check(world.save_now() and not DirAccess.dir_exists_absolute(folder), "saved after it moved: no empty folder at its old place")
	check(world.save_folder == top.path_join("Souvenirs/Château") and _saved_x(world.save_folder) == 12.0, "but in the folder where it is now")
	# Renommé : retrouvé au retour de la fenêtre.
	_shift(top.path_join("Souvenirs/Château"), top.path_join("Le grand château"))
	world.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(world.save_folder == top.path_join("Le grand château"), "renamed: found again when the window comes back")
	# Une zone creusée, écrite seule quand on s'éloigne.
	_shift(top.path_join("Le grand château"), top.path_join("Souvenirs/Été/Château"))
	world.terrain_dirty[Vector3i(0, 0, 0)] = true
	check(world._save_zone(Vector3i(0, 0, 0)) and world.save_folder == top.path_join("Souvenirs/Été/Château") and not DirAccess.dir_exists_absolute(top.path_join("Le grand château")), "a zone alone follows too")
	# Un autre monde prend l'ancienne place.
	_shift(top.path_join("Souvenirs/Été/Château"), top.path_join("Ailleurs/Château"))
	tree = Tree_.new(place.path_join(Folders.LIST))
	var other: Dictionary = tree.create_world("Autre", "7", Catalog.MODE_DEFAULT, false, Generation.defaults())
	_shift(top.path_join("Autre"), top.path_join("Souvenirs/Été/Château"))
	world.player.global_position.x = 20.0
	check(world.save_now() and _saved_x(top.path_join("Ailleurs/Château")) == 20.0 and not FileAccess.file_exists(top.path_join("Souvenirs/Été/Château").path_join(Store.PLAYER_FILE)), "another world at its old place is left alone")
	check(other.id != item.id, "(they are two worlds)")
	# Les deux dossiers échangent leurs noms : une zone seule ne va pas dans l'autre monde.
	_shift(top.path_join("Ailleurs/Château"), top.path_join("Ailleurs/Échangé"))
	_shift(top.path_join("Souvenirs/Été/Château"), top.path_join("Ailleurs/Château"))
	world.terrain_dirty[Vector3i(0, 0, 0)] = true
	check(world._save_zone(Vector3i(0, 0, 0)) and world.save_folder == top.path_join("Ailleurs/Échangé") and not DirAccess.dir_exists_absolute(top.path_join("Ailleurs/Château/zones")), "swapped folders: a zone alone does not go into the other world")
	_shift(top.path_join("Ailleurs/Château"), top.path_join("Souvenirs/Été/Château"))
	_shift(top.path_join("Ailleurs/Échangé"), top.path_join("Ailleurs/Château"))
	# Parti de mondes/ : rien n'est écrit, c'est dit ; revenu : la partie s'enregistre de nouveau.
	_shift(top.path_join("Ailleurs/Château"), place.path_join("bureau/Château"))
	world.player.global_position.x = 30.0
	check(not world.save_now() and "introuvable" in world.save_error and not DirAccess.dir_exists_absolute(top.path_join("Ailleurs/Château")), "out of the worlds folder: said, nothing is written")
	_shift(place.path_join("bureau/Château"), top.path_join("Château"))
	check(world.save_now() and world.save_error.is_empty() and _saved_x(folder) == 30.0, "back again: saved")
	root.remove_child(world)
	world.free()
	tree = Tree_.new(place.path_join(Folders.LIST))
	check(tree.worlds.size() == 2 and tree.blocked.is_empty(), "two worlds, none in double, none damaged %s" % [tree.blocked])

# Le jeu principal : rien n'est cherché ailleurs.
func _main_game() -> void:
	var catalog := Catalog.new(place.path_join(Folders.LIST))
	var item: Dictionary = catalog.create_world("Château", "42", Catalog.MODE_DEFAULT, false, Generation.defaults())
	var world := _open(item, catalog.world_folder(item.id))
	check(world.save_id.is_empty() and world.save_now(), "main game: saved as before")
	root.remove_child(world)
	world.free()

func _half_written() -> void:
	_instance()
	var tree := Tree_.new(place.path_join(Folders.LIST))
	tree.create_folder("", "Souvenirs")
	tree.create_in = "Souvenirs"
	var item: Dictionary = tree.create_world("Lac", "42", Catalog.MODE_DEFAULT, false, Generation.defaults())
	var base := top.path_join("Souvenirs/Lac/monde.json")
	_shift(base, base + ".tmp")
	tree = Tree_.new(place.path_join(Folders.LIST))
	check(tree.find_world(item.id).get("name") == "Lac" and tree.blocked.is_empty(), "cut while monde.json was replaced: the world opens")
	check(Folders.read(base + ".tmp").get("id") == item.id, "written just now, it may belong to another program: left where it is")
	if OS.has_feature("windows"):
		OS.execute("powershell.exe", ["-NoProfile", "-Command", "(Get-Item -LiteralPath '%s').LastWriteTime = (Get-Date).AddMinutes(-2)" % ProjectSettings.globalize_path(base + ".tmp")])
		tree = Tree_.new(place.path_join(Folders.LIST))
		check(FileAccess.file_exists(base) and not FileAccess.file_exists(base + ".tmp") and tree.find_world(item.id).get("name") == "Lac", "later, it is put back in place")
	_write(top.path_join("Cassé/monde.json.tmp"), "{\"id\": \"12")
	check(Folders.read(top.path_join("Cassé/monde.json")).is_empty() and not FileAccess.file_exists(top.path_join("Cassé/monde.json")), "half written: never used")

# mondes-versions.json tient encore de vraies lignes (rangement raté, jeu ouvert quand même) : jamais remplacées par des noms.
func _true_lines() -> void:
	_instance()
	var path := place.path_join(Folders.NAMES)
	_write(path, JSON.stringify({"version": 1, "worlds": [{"id": "77", "name": "Vieux", "seed": 5}]}))
	var before := FileAccess.get_file_as_string(path)
	check(Folders.write_names(place, ["Souvenirs/Lac"]) and FileAccess.get_file_as_string(path) == before and Folders.write_names(place, []) and FileAccess.get_file_as_string(path) == before, "true lines of an old list stay")
	_write(path, JSON.stringify({"version": 1, "worlds": ["Ancien nom"]}))
	check(Folders.write_names(place, ["Souvenirs/Lac"]) and Folders.read(path).worlds == ["Souvenirs › Lac"], "names alone are replaced")

# Jeu principal, comme en 0.1.3.3 : un monde dans deux listes (déplacement coupé au milieu) est copié aux deux endroits.
func _two_lists() -> void:
	var catalog := Catalog.new(place.path_join(Folders.LIST))
	var item: Dictionary = catalog.create_world("Château", "42", Catalog.MODE_DEFAULT, false, Generation.defaults())
	var folder := catalog.world_folder(item.id)
	Metadata.write_stats(folder, {"derniere_version": Metadata.game_version()})
	var versions: Dictionary = Copies.places(place.path_join(Folders.LIST)).versions
	Store.copy_folder(folder, versions.root.path_join("Château"))
	_write(versions.index, FileAccess.get_file_as_string(place.path_join(Folders.LIST)))
	var lists := Copies.at_risk(place.path_join(Folders.LIST), "0.0.5.19").map(func(each: Dictionary) -> String: return each.list)
	lists.sort()
	check(lists == ["default", "versions"], "main game: a world in two lists is copied from both %s" % [lists])
