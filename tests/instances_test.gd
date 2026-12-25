extends SceneTree
# 0.1.3.3 (#442) : les instances : dossiers à part, noms, rangement, choix (ce programme passe dans leurs données), copie d'un monde,
# version trop ancienne, page et écran de départ. Tout dans un dossier d'essai ; aucun programme n'est lancé, rien ne va à la corbeille.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Copies = preload("res://scripts/world/world_copies.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Essais = preload("res://tools/essais.gd")
var checks := 0
var failures := 0
var trial := ""
# Un dossier par essai : deux lancés en même temps se gênaient, et laissaient des fichiers à la racine du projet.
var trial_name := "instances-test-%d" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

# En temps, pas en images : sans fenêtre et sur un PC chargé, 2 000 images passent avant la fin d'une copie.
func wait_for(done: Callable) -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 20000:
		if done.call():
			return true
		await process_frame
	return false

# Le dossier de données du moment.
func _data() -> String:
	return ProjectSettings.globalize_path("user://parametres/video.json").get_base_dir().get_base_dir()

# Fermé aussitôt : une écriture en une ligne gardait le fichier ouvert jusqu'à la fin de la fonction.
func put(path: String, words: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(words)
	file.close()

func press_escape() -> void:
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	await process_frame

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var real := OS.get_environment("APPDATA")
	trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
	Instances.common = trial.path_join("a/Godot/app_userdata/OrbMeka")
	Instances.root = Instances.common.get_base_dir().path_join(Instances.FOLDER)
	Launcher.root = Instances.common.path_join("launcher")
	DirAccess.make_dir_recursive_absolute(Launcher.root)
	OS.set_environment("APPDATA", trial.path_join("a").replace("/", "\\"))
	_check_folders()
	_check_names()
	_check_moves()
	_check_choice()
	_check_worlds()
	_check_deep()
	_check_players_files()
	await _check_screen()
	Instances.choose("")
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	print("RESULT: %d instances checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _check_folders() -> void:
	check(Instances.FOLDER == "OrbMeka-versions/OrbMeka-instances-1" and Instances.root.get_base_dir().get_base_dir() == Instances.common.get_base_dir(), "the instances are in OrbMeka-versions, one folder for each way of laying them out, next to the game's own folder")
	Instances._leave_warning()
	check(FileAccess.get_file_as_string(Instances.common.path_join("NE PAS SUPPRIMER.txt")).contains("OrbMeka-versions"), "the main folder says it must not be deleted")
	check(Instances.scan().is_empty() and not DirAccess.dir_exists_absolute(Instances.root), "nothing is created before the player asks")
	Instances._make_own_folders()
	var own := Instances.common.get_base_dir().path_join("OrbMeka-versions/OrbMeka-parametres")
	var own_folders := Array(DirAccess.get_directories_at(own))
	own_folders.sort()
	check(own_folders == ["bureau", "instances", "launcher", "rapport-de-plantage"] and Instances.scan().is_empty(), "a folder for the settings of the desk and of its applications, never listed with the instances")
	var settings := Instances.common.path_join("parametres")
	DirAccess.make_dir_recursive_absolute(settings)
	put(settings.path_join("video.json"), "{\"a\": 1}")
	var souvenirs := Instances.create_folder("", "Souvenirs")
	var old := Instances.create(souvenirs, "Mes débuts", "0.0.9.8")
	check(old == Instances.root.path_join("Souvenirs/Mes débuts - 0.0.9.8") and Instances.is_instance(old) and not Instances.is_instance(souvenirs), "a real folder « name - version », known by its instance.json")
	check(FileAccess.get_file_as_string(old.path_join("parametres/video.json")) == "{\"a\": 1}" and Instances.count_worlds(old) == 0, "settings copied, no world")
	# D'où viennent les réglages : une autre instance, ou de nulle part.
	put(old.path_join("parametres/video.json"), "{\"a\": 2}")
	var sources: Array = Instances.settings_sources().map(func(source: Dictionary) -> String: return source.name)
	check(sources == [Instances.MAIN, "Mes débuts", "Réglages neufs"], "settings from the main game, an instance, or new ones: " + str(sources))
	var taken := Instances.create("", "Comme elle", "0.0.9.7", old)
	var bare := Instances.create("", "Neuve", "0.0.9.7", Instances.FRESH)
	check(FileAccess.get_file_as_string(taken.path_join("parametres/video.json")) == "{\"a\": 2}", "the settings of the instance that was chosen")
	check(Instances.is_instance(bare) and not FileAccess.file_exists(bare.path_join("parametres/video.json")), "new settings: nothing copied")
	check(Instances.create("", "Perdue", "0.0.9.7", old + "x").is_empty() and not Instances.last_error.is_empty() and not DirAccess.dir_exists_absolute(Instances.root.path_join("Perdue - 0.0.9.7")), "settings from an instance that has gone: said, nothing made")
	# Rangés par thème à partir de la 0.1.3.3, comme avant pour les versions plus anciennes, dans les deux sens.
	var tidy := Instances.create("", "Rangée", "0.1.3.3", old)
	var by_theme := "parametres/video/affichage-et-qualite.json"
	check(FileAccess.get_file_as_string(tidy.path_join(by_theme)) == "{\"a\": 2}" and not FileAccess.file_exists(tidy.path_join("parametres/video.json")), "from 0.1.3.3: one folder for each theme")
	var untidy := Instances.create("", "Pas rangée", "0.1.3.2", tidy)
	check(FileAccess.get_file_as_string(untidy.path_join("parametres/video.json")) == "{\"a\": 2}" and FileAccess.file_exists(tidy.path_join(by_theme)), "an older version finds the names it knows; the first instance did not move")
	tidy = Instances.set_version(tidy, "0.1.3.2")
	check(FileAccess.get_file_as_string(tidy.path_join("parametres/video.json")) == "{\"a\": 2}" and not DirAccess.dir_exists_absolute(tidy.path_join("parametres/video")), "back to an older version: the names of before")
	tidy = Instances.set_version(tidy, "0.1.3.3")
	check(FileAccess.get_file_as_string(tidy.path_join(by_theme)) == "{\"a\": 2}" and not FileAccess.file_exists(tidy.path_join("parametres/video.json")), "a newer version: by theme again")
	check(FileAccess.get_file_as_string(settings.path_join("video.json")) == "{\"a\": 1}" and DirAccess.get_directories_at(settings).is_empty(), "the main game keeps its own names")
	Essais._remove_folder(ProjectSettings.localize_path(tidy))
	Essais._remove_folder(ProjectSettings.localize_path(untidy))
	Essais._remove_folder(ProjectSettings.localize_path(taken))
	Essais._remove_folder(ProjectSettings.localize_path(bare))
	check(not DirAccess.dir_exists_absolute(old.path_join("Godot")) and Instances.data_of(old) == old, "its worlds and settings are right in its folder, next to instance.json")
	var entries := Instances.scan()
	check(entries.size() == 2 and entries[0].folder and entries[0].count == 1 and entries[1].depth == 1 and entries[1].name == "Mes débuts" and entries[1].version == "0.0.9.8", "the list: folders first, with how many instances")
	check(Instances.scan({souvenirs: true}).size() == 1, "a closed folder hides what it holds")
	# Windows ne fait pas de différence entre majuscules et minuscules ; GitHub (Linux), si.
	check(Instances.create(souvenirs, "mes Débuts" if OS.has_feature("windows") else "Mes débuts", "0.0.9.8").is_empty() and Instances.last_error.contains("existe déjà"), "the same name twice in one folder: refused")
	# Fait à la main dans l'explorateur : renommé, note abîmée.
	DirAccess.rename_absolute(old, souvenirs.path_join("Autre nom"))
	check(Instances.scan()[1].name == "Autre nom" and Instances.scan()[1].version == "0.0.9.8", "renamed in the explorer: found again, its version comes from instance.json")
	DirAccess.rename_absolute(souvenirs.path_join("Autre nom"), old)
	put(old.path_join(Instances.NOTE), "abîmé")
	check(Instances.version_of(old) == "0.0.9.8" and Instances.is_instance(old), "damaged note: the version comes from the folder's name")
	Instances.set_version(old, "0.0.9.8")
	check(Instances._read(old.path_join(Instances.NOTE)).rangement == 1.0 and not Instances.too_new(old), "instance.json keeps the number of how it is laid out")
	Instances._write(old.path_join(Instances.NOTE), {"version": "0.0.9.8", "rangement": 99, "inconnu": 5})
	check(Instances.too_new(old) and not Instances.choose(old) and Instances.chosen.is_empty() and Instances.set_version(old, "0.1.0").is_empty() and Instances._read(old.path_join(Instances.NOTE)).inconnu == 5.0, "laid out by a newer launcher: shown, never touched")
	Instances._write(old.path_join(Instances.NOTE), {"version": "0.0.9.8", "rangement": 1})

func _check_names() -> void:
	for wrong: String in ["", "   ", "a/b", "..", "nul", "COM1", "a:b", "fin.", ".x", "x".repeat(33)]:
		check(Instances.clean(wrong).is_empty() and not Instances.last_error.is_empty(), "name refused: « %s »" % wrong.left(8))
	check(Instances.clean("  Île (été) & l'hiver ") == "Île (été) & l'hiver", "accents, spaces and signs are fine")
	check(Instances.create("", "X", "../x").is_empty(), "never a version that is not a number")

func _check_moves() -> void:
	var place := Instances.create_folder("", "Déplacer")
	var inside := Instances.create_folder(place, "Dedans")
	var one := Instances.create(inside, "Un", "0.0.9.9")
	check(Instances.move_to(place, inside).is_empty(), "a folder never goes into itself")
	check(Instances.move_to(inside, one).is_empty(), "nothing is put inside an instance")
	one = Instances.rename(one, "Deux")
	check(one.ends_with("Dedans/Deux - 0.0.9.9"), "renamed: the version stays in the folder's name")
	one = Instances.move_to(one, "")
	check(one.get_base_dir() == Instances.root and Instances.is_instance(one), "put at the top")
	one = Instances.move_to(one, inside)
	one = Instances.set_version(one, "0.1.0")
	check(one.ends_with("Deux - 0.1.0") and Instances.version_of(one) == "0.1.0", "another version: its folder's name follows")
	check(Instances.remove_folder(inside) and Instances.is_instance(place.path_join("Deux - 0.1.0")), "a folder goes away, never its instances: they go up one level")
	check(not Instances.trash(place) and not Instances.trash("") and not Instances.trash(trial), "only an instance can go to the recycle bin")
	check(Instances.remove_folder(place) and Instances.is_instance(Instances.root.path_join("Deux - 0.1.0")), "again: at the top")
	# Nom et place d'un coup : tout, ou rien.
	var top := Instances.root.path_join("Deux - 0.1.0")
	place = Instances.create_folder("", "Pris")
	Instances.create(place, "Trois", "0.1.0")
	check(Instances.arrange(top, "Trois", place).is_empty() and Instances.is_instance(top), "name and place at once: the place is taken, nothing moves, not even the name")
	var long := Instances.root.path_join("Un nom bien trop long, fait dans l'explorateur - 0.1.0")
	DirAccess.rename_absolute(top, long)
	var moved := Instances.arrange(long, Instances.name_of(long).left(Instances.MAX_NAME), place)
	check(moved == place.path_join(long.get_file()), "a long name made in the explorer is not cut when only its place changes")
	# Partie dans l'explorateur : rien n'est refait à sa place.
	var away := trial.path_join("ailleurs")
	DirAccess.rename_absolute(moved, away)
	check(Instances.gone(moved) and not Instances.choose(moved) and not Instances.last_error.is_empty() and Instances.chosen.is_empty() and Instances.index_of(moved).is_empty(), "moved away in the explorer: said, never opened")
	Instances.chosen = moved
	check(Instances.launch("0.1.0") == -1 and not DirAccess.dir_exists_absolute(moved), "nothing launched there, no empty folder left behind")
	Instances.chosen = ""
	# Un dossier avec un fichier du joueur : l'instance remonte, le fichier reste.
	put(place.path_join("notes.txt"), "à moi")
	check(not Instances.remove_folder(place) and FileAccess.file_exists(place.path_join("notes.txt")) and Instances.is_instance(Instances.root.path_join("Trois - 0.1.0")), "a folder with the player's own file stays, and it is said")

func _check_choice() -> void:
	var current := Launcher.current_version()
	check(Instances.main_version() == current, "never played: the open version")
	Instances.note_played("0.0.9.8")
	check(Instances.main_version() == "0.0.9.8", "« Jouer » opens the last played version, even an old one")
	Instances._keep({"programme": "0.1.0"})
	check(Instances.main_version() == current, "a newer program has just been opened: that one")
	Instances.note_played(current)
	var same := Instances.create("", "Pareil", current)
	var old := Instances.with_version("0.0.9.8")
	check(old.size() == 1, "the instances of a version")
	check(not Instances.choose(old[0]) and Instances.chosen == old[0] and Instances.here.is_empty() and not Instances.opens_here(), "an older instance: chosen, but this program stays in the main folder")
	check(Launcher.notes_folder() == Instances.data_of(old[0], true).path_join("launcher") and Launcher.root == Instances.common.path_join("launcher"), "its own note for the return; installed versions stay common")
	check(not Instances.trash(old[0]) and Instances.last_error == Instances.INSIDE, "the one you are in never goes to the recycle bin")
	var ready := Instances.common.path_join("shader_cache/Essai")
	DirAccess.make_dir_recursive_absolute(ready)
	put(ready.path_join("a.cache"), "prêt")
	check(Instances.choose(same) and Instances.here == same and Instances.opens_here(), "same version: this program goes into its data")
	var shared := Instances.data_of(same, true).path_join("shader_cache")
	check(FileAccess.get_file_as_string(shared.path_join("Essai/a.cache")) == "prêt", "the effects already prepared are shared with the main one")
	DirAccess.remove_absolute(shared)
	check(not DirAccess.dir_exists_absolute(shared) and FileAccess.file_exists(ready.path_join("a.cache")), "a link only: removed, the main one keeps its own")
	Instances.prepare_folders(Instances.data_of(same, true))
	check(FileAccess.file_exists(shared.path_join("Essai/a.cache")), "and made again when needed")
	if OS.has_feature("windows"):
		check(_data() == Instances.data_of(same, true), "the game's data follows (%s)" % _data())
	same = Instances.rename(same, "Ouverte")
	check(Instances.chosen == same and Instances.here == same and Instances.is_instance(same), "renamed while open: everything follows")
	var links := Instances.common.path_join("launcher").path_join(Instances.LINKS)
	check(Array(DirAccess.get_directories_at(links)).all(func(name: String) -> bool: return Instances.is_instance(links.path_join(name).path_join(Instances.TAIL))), "the links of moved instances are gone, the others lead to theirs")
	check(Instances._read(Instances.root.path_join(Instances.CHOICE)).choisie == "Ouverte - " + current, "kept for the next start")
	var choice := Instances.root.path_join(Instances.CHOICE)
	var words := FileAccess.get_file_as_string(choice)
	DirAccess.rename_absolute(choice, Instances.root.path_join(Instances.OLD_CHOICE))
	Instances._rename_choice()
	check(Instances.CHOICE == "derniere-instance-ouverte.json" and FileAccess.get_file_as_string(choice) == words and not FileAccess.file_exists(Instances.root.path_join(Instances.OLD_CHOICE)), "its old name is replaced, the choice stays")
	_check_windows(same)
	check(Instances.choose("") and Instances.here.is_empty() and Launcher.notes_folder() == Launcher.root, "back to the main one")
	check(DirAccess.get_files_at(same.path_join("launcher")).is_empty(), "nothing left open behind")

# Deux fenêtres du jeu ouvertes : same est celle où l'on est.
func _check_windows(same: String) -> void:
	var folder := same.path_join("launcher")
	var mine := "%s-%d.txt" % [Instances.Folders.OPEN_FILE, OS.get_process_id()]
	check(Array(DirAccess.get_files_at(folder)) == [mine] and not Instances.held(same), "this window says it is here, and does not stop itself")
	put(folder.path_join("ouverte-1.txt"), "")
	check(not Instances.held(same) and Array(DirAccess.get_files_at(folder)) == [mine], "a window that crashed: forgotten")
	# Le reste tient à Windows : un fichier ouvert n'y est ni effacé, ni déplacé avec son dossier. Les instances n'existent que là.
	if not OS.has_feature("windows"):
		return
	var other := Instances.create("", "Deux fenêtres", Launcher.current_version())
	put(other.path_join("launcher/ouverte-1.txt"), "")
	var window := FileAccess.open(other.path_join("launcher/ouverte-1.txt"), FileAccess.READ)
	check(Instances.held(other) and Instances.last_error.contains("autre fenêtre"), "open in another window: seen")
	check(Instances.rename(other, "Ailleurs").is_empty() and Instances.is_instance(other), "never renamed while it is open there: " + Instances.last_error)
	check(not Instances.trash(other) and Instances.is_instance(other) and Instances.last_error.contains("autre fenêtre"), "never in the recycle bin either")
	check(not Instances.arrange_worlds(other, "0.0.9.8") and Instances.last_error.contains("autre fenêtre"), "its worlds are not moved for another version either: " + Instances.last_error)
	window = null
	check(not Instances.held(other), "closed: free again")
	# Ses mondes sont en train d'être rangés par un autre programme : on n'y entre pas, on reste où l'on est.
	put(other.path_join("launcher/rangement-1.txt"), "")
	window = FileAccess.open(other.path_join("launcher/rangement-1.txt"), FileAccess.READ)
	check(not Instances.choose(other) and Instances.here == same and Instances.chosen == same and Instances.last_error.contains("rangés par un autre") and _data() == Instances.data_of(same, true), "being arranged elsewhere: not entered")
	check(Array(DirAccess.get_files_at(folder)) == [mine] and DirAccess.get_files_at(other.path_join("launcher")).size() == 1, "this window still says where it is, only there")
	window = null
	other = Instances.rename(other, "Ailleurs")
	check(Instances.is_instance(other), "and renamed")
	# Un monde créé dans un faux dossier, à la place du lien (0.1.3.3) : retrouvé, dit, jamais effacé ; l'instance s'ouvre.
	var link := Instances.address(other)
	DirAccess.remove_absolute(link)
	put(link.path_join("mondes/Perdu/monde.json"), "{}")
	Instances.news = ""
	var aside := Instances.root.get_base_dir().path_join(Instances.ASIDE)
	check(Instances.address(other) == link and Instances.is_instance(link), "a real folder in the way of the link: the instance opens again")
	var kept := DirAccess.get_directories_at(aside)
	check(kept.size() == 1 and FileAccess.file_exists(aside.path_join(kept[0]).path_join("mondes/Perdu/monde.json")) and Instances.news.contains(Instances.ASIDE), "its world is kept, and said: " + Instances.news)
	# Pareil pour une instance partie ailleurs : son nom d'avant ne revient peut-être jamais.
	var gone := Instances.common.path_join("launcher").path_join(Instances.LINKS).path_join("0123abcd").path_join(Instances.TAIL)
	put(gone.path_join("mondes/Seul/monde.json"), "{}")
	OS.delay_msec(1100)
	Instances._sweep()
	check(DirAccess.get_directories_at(aside).size() == 2 and not DirAccess.dir_exists_absolute(gone) and Instances.is_instance(link), "found again when the launcher tidies, the right links stay")
	Instances.news = ""
	for name in DirAccess.get_directories_at(aside):
		Copies.Store.delete_folder(aside.path_join(name))
	DirAccess.remove_absolute(aside)
	DirAccess.remove_absolute(link)
	Copies.Store.delete_folder(other)
	Instances._sweep()

func _check_worlds() -> void:
	var main := trial.path_join("a/Godot/app_userdata/OrbMeka/worlds.json")
	check(Copies.places(main).default.root == Instances.common.path_join("mondes") and Copies.places(main).secure.index == Instances.common.path_join("mondes-securises.json") and Copies.places(Instances.index_of("")).default.root == Copies.Store.ROOT, "the worlds of an instance are where the game puts them")
	var catalog := Catalog.new(main, Instances.common.path_join("mondes"))
	var id: String = catalog.create_world("Vallée", "12").id
	var folder: String = catalog.world_folder(id)
	Copies.make(folder, catalog.find_world(id))
	var before := Copies.fingerprint(folder)
	var target: String = Instances.with_version("0.0.9.8")[0]
	var index := Instances.index_of(target)
	check(Copies.send(main, id, index, "0.0.9.8") == "Vallée" and Instances.count_worlds(target) == 1, "a world copied into an instance")
	var there := Copies.find(index, id)
	check(Copies.fingerprint(there.folder) == before and Copies.count(there.folder) == 0 and Copies.fingerprint(folder) == before and Copies.count(folder) == 1, "the same files; the original and its safety copies stay")
	check(Copies.send(main, id, index, "0.0.9.8") == "Vallée (2)" and Instances.count_worlds(target) == 2, "again: « (2) »")
	# De vrais dossiers de mondes à partir de la 0.1.3.4 (#441) ; tout le reste : tests/launcher_dossiers_test.gd.
	var folders := Instances.create("", "Vrais dossiers", "0.1.3.4")
	check(FileAccess.file_exists(folders.path_join("mondes/dossier.json")) and not FileAccess.file_exists(target.path_join("mondes/dossier.json")), "0.1.3.4 or newer: its worlds are in real folders from the start; never an older one")
	Copies.send(main, id, Instances.index_of(folders), "0.1.3.4")
	check(Instances.count_worlds(folders) == 1 and Instances.has_worlds(folders) and Instances.worlds_settled(folders, "0.1.3.4"), "a world copied there")
	var back := Instances.set_version(folders, "0.0.9.8")
	check(back.ends_with("Vrais dossiers - 0.0.9.8") and Instances.count_worlds(back) == 1 and Instances.worlds_settled(back, "0.0.9.8") and Copies.worlds_of(Instances.index_of(back))[0].id == id, "an older version of the game still finds it")
	var second: Dictionary = Copies.worlds_of(index)[1]
	var base: Dictionary = Copies._read(Copies.find(index, second.id).folder.path_join("monde.json"))
	check(second.id != id and base.nom == "Vallée (2)" and base.id == second.id, "with its own name and number inside")
	var ancient := Instances.create("", "Très vieux", "0.0.2.10")
	var ancient_index := Instances.index_of(ancient)
	Copies.send(main, id, ancient_index, "0.0.2.10")
	var line: Dictionary = Copies.find(ancient_index, id)
	check(not line.item.has("folder") and line.folder.get_file() == id and FileAccess.file_exists(line.folder.path_join("monde.json")), "before 0.0.5.20: the folder is the number, or it would start again empty")
	put(ancient_index, "abîmé")
	check(Copies.send(main, id, ancient_index, "0.0.2.10").is_empty() and FileAccess.get_file_as_string(ancient_index) == "abîmé", "an unreadable list is never replaced")
	check(Copies.protect(main, "essai") and Copies.count(folder) == 1, "protect: no second copy of the same thing")
	_check_groups()

# Les mondes à copier : rangés par rapport à la version, et leurs dossiers de Mes mondes.
func _check_groups() -> void:
	var index := trial.path_join("groupes/worlds.json")
	DirAccess.make_dir_recursive_absolute(index.get_base_dir())
	var catalog := Catalog.new(index, Copies.places(index).default.root)
	var ids := {}
	for each: Array in [["Récent", "0.1.0", "0.1.2.6"], ["Vieux", "0.0.6.4", "0.0.7.12"], ["Vieux 2", "0.0.8", "0.0.9.8"], ["Fait ici", "0.0.9.32", "0.1.2.6"], ["Joué ici", "0.0.9.8", "0.0.9.32"], ["Sans note", "", ""], ["Abîmé", "", ""]]:
		ids[each[0]] = catalog.create_world(each[0], "12").id
		var home: String = catalog.world_folder(ids[each[0]])
		if each[0] == "Abîmé":
			put(home.path_join("statistiques.json"), "{")
		elif each[1].is_empty():
			DirAccess.remove_absolute(home.path_join("statistiques.json"))
		else:
			Copies.WorldMetadata.write_stats(home, {"version_creation": each[1], "version_ouverture": each[2]})
	var shelves: RefCounted = load("res://scripts/world/world_shelves.gd").new(catalog)
	check(shelves.create_folder("default", "En famille") and shelves.put_in_folder(ids["Joué ici"], "En famille") and shelves.move_world(ids["Vieux"], "versions"), "a folder of worlds, and one in « Versions sécurisées »")
	var worlds: Array = Copies.worlds_of(index)
	var groups := {}
	var places := {}
	for world: Dictionary in worlds:
		groups[world.name] = Copies.group_for(world, "0.0.9.32")
		places[world.name] = world.place
	check(groups == {"Récent": "newer", "Vieux": "older", "Vieux 2": "older", "Fait ici": "made", "Joué ici": "same", "Sans note": "older", "Abîmé": "newer"}, "last played in it, made in it, older, newer: " + str(groups))
	check(places["Joué ici"] == "Par défaut › En famille" and places["Vieux"] == "Versions sécurisées" and places["Récent"] == "Par défaut", "in which folder of Mes mondes: " + str(places))
	var asked: ColorRect = load("res://scripts/launcher/launcher_worlds.gd").new()
	root.add_child(asked)
	var sent := []
	asked.ask_copy_to("Ici", worlds, [{"path": "a", "name": "A", "version": "0.0.9.32"}, {"path": "b", "name": "B", "version": "0.1.3.3"}], func(to: String, picked: Array) -> void: sent.append([to, picked]))
	var shown := func() -> Array:
		return asked._world_panel.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button.text.contains(" → ")).map(func(button: Button) -> String: return button.text.get_slice(" · ", 0))
	var press := func(start: String) -> void:
		var button: Button = asked.rows.find_children("*", "Button", true, false).filter(func(each: Button) -> bool: return each.text.begins_with(start))[0]
		button.button_pressed = true
		button.pressed.emit()
	check(shown.call() == ["Joué ici", "Fait ici", "Vieux 2", "Vieux", "Sans note", "▲ Récent", "▲ Abîmé"], "every world, in this order: " + str(shown.call()))
	check(asked._world_panel.find_children("*", "HSeparator", true, false).size() == 1, "a line before the newer ones")
	var words: Array = asked.foot.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	check(asked.foot.visible and words == ["Même version", "Rejoué depuis", "Plus ancien", "▲ Plus récent", "Création du monde → Joué en dernier"] and not asked.scroll.is_ancestor_of(asked.foot), "what the colors mean, always in view under the list")
	press.call("Fait ici")
	check(asked._warning.visible and not asked._warning.text.contains("▲"), "made in it, played since in a newer one: only a word, no ▲")
	asked._ticked[""].clear()
	press.call("▲ Récent")
	check(asked._warning.visible and asked._warning.text.contains("Récent"), "a newer world ticked: the warning")
	press.call("Versions sécurisées")
	check(shown.call() == ["Vieux"] and asked._warning.visible, "one folder of worlds: only its worlds, those ticked elsewhere stay")
	press.call("B · ")
	check(not asked._warning.visible and shown.call() == ["Vieux"], "another place, another version: no more danger there")
	press.call("Tous les dossiers")
	check(shown.call().size() == 7, "all the folders again")
	asked.buttons.get_child(0).pressed.emit()
	check(sent == [["b", [ids["Récent"]]]], "copied where it was chosen")
	asked.ask("Question", "", [])
	check(not asked.foot.visible and asked.foot.get_child_count() == 0, "no color code on the other questions")
	asked.free()

# Une instance s'ouvre toujours par un lien court, même rangée très profond.
func _check_deep() -> void:
	var parent := ""
	for index in range(12):
		var made := Instances.create_folder(parent, "Dossier numéro %d" % index)
		if made.is_empty():
			check(Instances.last_error.contains("raccourcir"), "too deep: said, nothing created")
			break
		parent = made
	parent = parent.get_base_dir()
	var deep := Instances.create(parent, "Profond", "0.0.9.8")
	check(not deep.is_empty() and deep.length() > 150, "an instance %d letters deep" % deep.length())
	if deep.is_empty():
		return
	var short := Instances.address(deep)
	check(short.length() < 200 and short != deep and Instances.is_instance(short) and short == Instances.address(deep), "opened through a short address (%d letters)" % short.length())
	check(short.ends_with(Instances.TAIL) and DirAccess.get_directories_at(short).has("parametres"), "what it holds is seen through it")
	DirAccess.remove_absolute(short)
	check(Instances.is_instance(deep) and DirAccess.dir_exists_absolute(deep.path_join("parametres")), "the link goes away, never the instance")

# Question de l'utilisateur (25.12) : des dossiers et des fichiers ajoutés à la main par le joueur, un peu partout.
func _check_players_files() -> void:
	var place := Instances.create_folder("", "Avec mes fichiers")
	var one := Instances.create(place, "Mienne", "0.0.9.8")
	var data := Instances.data_of(one, true)
	var index := Instances.index_of(one)
	var main := Instances.common.path_join("worlds.json")
	var catalog := Catalog.new(main, Instances.common.path_join("mondes"))
	var mine: Dictionary = catalog.create_world("Avec des fichiers", "5")
	var there: String = mine.id
	check(Copies.send(main, there, index, "0.0.9.8") == "Avec des fichiers" and Instances.count_worlds(one) == 1, "a world in this instance")
	var world: String = Copies.find(index, there).folder
	var notes := []
	for folder: String in [Instances.root, place, one, one.path_join("mondes"), one.path_join("parametres"), one.path_join("mondes").path_join(world.get_file())]:
		var made := folder.path_join("Mes idées & plans")
		DirAccess.make_dir_recursive_absolute(made)
		for path: String in [folder.path_join("à lire.txt"), made.path_join("photo.png"), made.path_join("monde.json")]:
			put(path, "à moi")
			notes.append(path)
	var kept := func(from: String, to: String) -> bool:
		return notes.all(func(path: String) -> bool: return FileAccess.get_file_as_string(to + path.trim_prefix(from) if path.begins_with(from + "/") else path) == "à moi")
	var entries := Instances.scan().filter(func(entry: Dictionary) -> bool: return entry.path.begins_with(place))
	check(entries.filter(func(entry: Dictionary) -> bool: return not entry.folder).size() == 1 and Instances.version_of(one) == "0.0.9.8", "the player's folders are never taken for instances")
	check(Instances.count_worlds(one) == 1 and Copies.worlds_of(index).size() == 1, "nor for worlds")
	var after := Catalog.new(index, data.path_join("mondes"))
	check(after.worlds.size() == 1 and after.worlds[0].name == "Avec des fichiers" and after.load_error.is_empty(), "the game reads its worlds as before")
	check(not Copies.make(world, Copies.find(index, there).item).is_empty() and Copies.count(world) == 1, "a safety copy is still made")
	check(kept.call(one, one), "nothing of the player's has been touched")
	var moved := Instances.arrange(one, "Renommée", "")
	check(not moved.is_empty() and kept.call(one, moved), "renamed and moved: the player's files follow")
	var newer := Instances.set_version(moved, "0.1.0")
	check(not newer.is_empty() and kept.call(one, newer) and Instances.count_worlds(newer) == 1, "another version: they are still there")
	check(not Instances.remove_folder(place) and FileAccess.file_exists(place.path_join("à lire.txt")) and not Instances.last_error.is_empty(), "a folder with the player's files is not deleted, and it is said")
	check(kept.call(one, newer), "all of them are still there at the end")
	catalog.delete_world(mine.id)
	Essais._remove_folder(ProjectSettings.localize_path(newer))
	Essais._remove_folder(ProjectSettings.localize_path(place))
	Essais._remove_folder(ProjectSettings.localize_path(Instances.root.path_join("Mes idées & plans")))
	DirAccess.remove_absolute(Instances.root.path_join("à lire.txt"))

func _check_screen() -> void:
	var current := Launcher.current_version()
	Instances.choose("")
	var screen: Node = load("res://scenes/start.tscn").instantiate()
	screen.online = false
	root.add_child(screen)
	current_scene = screen
	await process_frame
	await process_frame
	var tiles: Dictionary = screen.tiles
	var places := {}
	for id: String in tiles:
		places[id] = tiles[id].get_global_rect()
	check(places.instances.size.y > 600.0 and places.crash.size.y > 600.0 and places.launcher.end.y < places.play.position.y and absf(places.play.size.y / (places.play.size.y + places.launcher.size.y) - 0.25) < 0.03 and places.instances.end.x < places.launcher.position.x and places.launcher.end.x < places.crash.position.x, "three columns: Instances; Launcher with a small Jouer under it; Rapport de plantage")
	check(screen.tile_notes.play.text == "Dernière version : " + current and screen.tile_notes.instances.text == "Jeu principal" and screen.tile_notes.launcher.text == "Instance : Jeu principal\nVersion " + current and not screen.tile_notes.crash.visible, "the version under Jouer and Launcher, the instance under Instances")
	tiles.instances.pressed.emit()
	var page: Control = screen.instances_page
	check(screen.page == "instances" and page.is_visible_in_tree() and page.rows[""].here and not page.rows[""].has("enter") and not page.rows[""].has("remove"), "the page: « Tu es ici » on the main one, and it cannot be removed")
	check(page.folder_button.is_visible_in_tree() and page.folder_button.get_index() == page.add_folder_button.get_index() - 1 and page.rows[""].has("folder") and DirAccess.dir_exists_absolute(Instances.root_folder()), "one button for the folder of all the instances, left of the new folder; the main game keeps its own")
	check(page.add_button.icon.resource_path.ends_with("launcher_plus.png") and page.add_folder_button.icon.resource_path.ends_with("pinceau_dossier_plus.png") and page.add_button.text.is_empty(), "a plain green plus for an instance, the folder with its plus")
	await process_frame
	await process_frame
	check(screen.quit_button.tooltip_text == "Fermer OrbMeka" and page.desk_button.tooltip_text.contains("bureau") and page.desk_button.get_global_rect().end.x > 1230.0, "the cross at the top right, on every page")
	page.desk_button.pressed.emit()
	check(screen.page == "start", "it goes back to the desk")
	screen.open("instances")
	page.gear_button.pressed.emit()
	check(screen.page == "options" and screen.options_title.text == "Paramètres des instances" and page.gear_button.get_index() == 2, "the gear, right of the arrow and of the title: the settings of the instances")
	await press_escape()
	check(screen.page == "instances" and page.visible, "Escape: back to the instances")
	check(screen.OPTIONS.keys() == Instances.OWN_FOLDERS.keys(), "one folder for each")
	check(page.status.text.contains("Launcher %d" % Instances.LAUNCHER) and page.rows.values().any(func(row: Dictionary) -> bool: return row.row.accessibility_name.contains("organisation %d" % Instances.LAYOUT)), "the launcher's own number, and how each instance is laid out")
	# Un nouveau dossier.
	page.add_folder_button.pressed.emit()
	var flow: Control = page.questions.rows.get_children().back()
	check(not flow.visible and page.questions.rows.find_children("*", "RichTextLabel", true, false).any(func(label: RichTextLabel) -> bool: return label.text == "Dans : Sans dossier"), "where it goes: one line, not the whole list")
	page.questions.place_button.pressed.emit()
	check(flow.visible, "« Changer de lieu » shows it")
	page.questions.name_field.text = "Souvenirs"
	page.questions.buttons.get_child(0).pressed.emit()
	check(page.questions.visible and page.questions.message.text.contains("existe déjà"), "a name already taken: said, the question stays")
	page.questions.name_field.text = "Rangement"
	page.questions.buttons.get_child(0).pressed.emit()
	var made := Instances.root.path_join("Rangement")
	check(not page.questions.visible and page.rows.has(made), "a new folder, shown at once")
	# Un dossier dans un dossier : par sa ligne, ou en le sélectionnant puis par le bouton du haut (demande de l'utilisateur).
	check(page.rows[made].add_folder.is_visible_in_tree() and page.rows[made].add_folder.icon.resource_path.ends_with("pinceau_dossier_plus.png"), "a folder's line can make a folder in it")
	page.rows[made].add_folder.pressed.emit()
	check(page.questions.visible and page.questions._place == made, "it goes in this folder")
	page.questions.name_field.text = "Dedans"
	page.questions.buttons.get_child(0).pressed.emit()
	var inner := made.path_join("Dedans")
	check(page.rows.has(inner) and DirAccess.dir_exists_absolute(inner), "a folder in a folder, shown at once")
	page.rows[made].row.pressed.emit()
	check(page.picked == made and page.rows[made].row.theme_type_variation == "LauncherPicked" and not page.rows.has(inner), "a click on a folder selects it, and folds it")
	page.add_folder_button.pressed.emit()
	check(page.questions._place == made, "the button at the top follows the selected folder")
	page.questions.name_field.text = "Aussi"
	page.questions.buttons.get_child(0).pressed.emit()
	check(page.rows.has(inner) and page.rows.has(made.path_join("Aussi")), "the folder opens to show the new one")
	Instances.remove_folder(inner)
	Instances.remove_folder(made.path_join("Aussi"))
	page.fill()
	# Une nouvelle instance : la version se choisit dans le launcher, puis son nom et ses mondes.
	page.rows[made].add.pressed.emit()
	var launcher: Control = screen.launcher_page
	check(screen.page == "launcher" and launcher.pick_text.visible and not launcher.tools.worlds.visible and launcher.tab == "add", "a new instance: its version is chosen in the launcher")
	await press_escape()
	check(screen.page == "instances" and launcher.picking.is_empty(), "Escape: back to the instances, nothing made")
	page.rows[made].add.pressed.emit()
	launcher.play_version("0.0.9.7")
	check(screen.page == "launcher" and not launcher.picking.is_empty(), "a version that cannot be downloaded is not chosen")
	launcher.launcher.versions = [{"version": "0.0.9.7", "name": ""}]
	launcher.play_version("0.0.9.7")
	check(screen.page == "instances" and page.questions.visible and page.questions._place == made, "then its name, in the right folder")
	if not OS.has_feature("windows"):
		# Les instances n'existent que sous Windows : ailleurs, les données du jeu ne suivent pas APPDATA et la suite n'a pas de sens.
		page.questions.close()
		await wait_for(func() -> bool: return screen.app != null)
		if screen.app != null:
			screen.app._world_asked = true
		await _close(screen)
		return
	check(page.questions._settings_from.is_empty() and page.questions.rows.find_children("*", "RichTextLabel", true, false).any(func(label: RichTextLabel) -> bool: return label.text.ends_with("depuis : " + Instances.MAIN)) and page.questions.settings_button.is_visible_in_tree(), "where the settings come from is written: where you are, « Changer » next to it")
	page.questions.name_field.text = "Avec un monde"
	var boxes := func(start: String) -> Array:
		return page.questions.rows.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button.text.begins_with(start) and not button.is_queued_for_deletion())
	var world_boxes: Array = boxes.call("▲ Vallée")
	check(world_boxes.size() == 1 and not world_boxes[0].button_pressed and world_boxes[0].text == "▲ Vallée · %s → %s" % [current, current] and world_boxes[0].theme_type_variation == "LauncherWorld_newer", "the worlds of the main game first: none ticked, the version that made it, then the last one that played it")
	check(not page.questions._warning.visible, "no warning before a tick")
	world_boxes[0].button_pressed = true
	check(page.questions._warning.visible and page.questions._warning.text.contains("0.0.9.7"), "a world newer than the version: said at once, still copied")
	check(boxes.call("Jeu principal (1)").size() == 1, "how many are ticked, next to where they come from")
	# D'une autre instance aussi : ceux d'avant le restent.
	boxes.call("Mes débuts").back().pressed.emit()
	world_boxes = boxes.call("▲ Vallée")
	check(world_boxes.size() == 2, "« Copier depuis » another instance: its worlds")
	world_boxes[1].button_pressed = true
	check(page.questions._all_ticked().size() == 2, "worlds from two places at once")
	check(page.questions._settings_from.is_empty() and boxes.call("Réglages neufs")[0].is_visible_in_tree() == false, "the settings of where you are, unless you change")
	page.questions.settings_button.pressed.emit()
	boxes.call("Réglages neufs")[0].pressed.emit()
	check(page.questions._settings_from == Instances.FRESH and page.questions.rows.find_children("*", "RichTextLabel", true, false).any(func(label: RichTextLabel) -> bool: return label.text.ends_with("depuis : Réglages neufs")), "« Changer »: other settings, written on the line")
	page.questions.buttons.get_child(0).pressed.emit()
	var fresh := made.path_join("Avec un monde - 0.0.9.7")
	await wait_for(func() -> bool: return Instances.count_worlds(fresh) == 2 and not launcher.busy())
	check(Instances.chosen.is_empty() and page.rows.has(fresh) and page.rows[fresh].has("enter") and page.status.text.contains("prête"), "made, with its two worlds; you are not in it yet")
	check(not FileAccess.file_exists(fresh.path_join("parametres/video.json")), "with new settings, as asked")
	page.rows[fresh].row.pressed.emit()
	check(page.picked == fresh and page.rows[fresh].row.theme_type_variation == "LauncherPicked" and Instances.chosen.is_empty(), "a click on its line only lights it up")
	check(not page.rows[fresh].has("folder") and not page.rows[made].has("folder"), "no folder button on the lines any more")
	page.rows[fresh].enter.pressed.emit()
	check(Instances.chosen == fresh and screen.page == "instances" and page.rows[fresh].here and launcher.worlds_index == Instances.index_of(fresh) and page.status.text.contains("Tu es dans"), "« Entrer »: in it, still on the same page, nothing launched")
	page.rows[fresh].remove.pressed.emit()
	check(page.questions.visible and page.questions.title.text == Instances.INSIDE and page.questions.buttons.get_child_count() == 1, "« Tu es dans cette instance, tu ne peux pas la supprimer »")
	page.questions.close()
	# « Jouer » la lance dans sa version, dans ses données.
	var launched := []
	launcher.run_version = func(version: String) -> int:
		launched.append([version, Instances.chosen])
		return -1
	DirAccess.make_dir_recursive_absolute(Launcher.folder("0.0.9.7"))
	FileAccess.open(Launcher.folder("0.0.9.7").path_join("OrbMeka.exe"), FileAccess.WRITE).store_8(1)
	screen.open("start")
	check(screen.tile_notes.play.text == "Version 0.0.9.7" and screen.tile_notes.instances.text == "Avec un monde", "said on the start screen")
	tiles.play.pressed.emit()
	await wait_for(func() -> bool: return not launched.is_empty())
	check(launched == [["0.0.9.7", fresh]] and screen.page == "launcher" and not launcher.tools.worlds.visible, "Jouer: its version, in its data")
	await wait_for(func() -> bool: return not launcher.busy())
	# Une autre version que la sienne : demandé, rien ne se lance.
	launcher.play_version("0.0.9.8")
	check(launcher.worlds.visible and launcher.worlds.title.text.contains("0.0.9.7") and launched.size() == 1, "another version: asked first")
	launcher.worlds.close()
	# Changer de version : les mondes copiés avant.
	var world: Dictionary = Copies.worlds_of(launcher.worlds_index)[0]
	Copies.Store.write_json(Copies.find(launcher.worlds_index, world.id).folder.path_join("joueur.json"), {"a": 1})
	launcher.change_version(fresh, "0.0.9.8")
	await wait_for(func() -> bool: return not launcher.busy() and Instances.version_of(Instances.chosen) == "0.0.9.8")
	fresh = Instances.chosen
	check(fresh.ends_with("Avec un monde - 0.0.9.8") and Copies.count(Copies.find(launcher.worlds_index, world.id).folder) == 2, "its version changed, its worlds copied before")
	# Un monde introuvable n'arrête pas les autres ; pendant une copie, le jeu ne s'ouvre pas.
	var results := []
	launcher.send_worlds([[fresh, "absent"], [fresh, world.id]], fresh, func(wrong: String) -> void: results.append(wrong))
	screen.ask("home")
	check(launcher.moving and screen.page == "instances" and screen.wanted.is_empty() and page.status.text.contains("se copient"), "worlds being copied: the game waits")
	await wait_for(func() -> bool: return not results.is_empty())
	check(not launcher.moving and not results[0].is_empty() and Instances.count_worlds(fresh) == 3, "a missing world is said, the others are copied all the same")
	# Son dossier enlevé avec un fichier du joueur dedans : elle change d'adresse, le launcher suit.
	put(made.path_join("notes.txt"), "à moi")
	page.remove_folder(made)
	fresh = Instances.root.path_join("Avec un monde - 0.0.9.8")
	check(Instances.chosen == fresh and launcher.worlds_index == Instances.index_of(fresh) and page.status.text.contains("autres fichiers"), "its folder half removed: said, and its worlds are still the ones protected")
	# Partie dans l'explorateur pendant que le launcher est ouvert.
	DirAccess.rename_absolute(fresh, trial.path_join("partie"))
	screen.open("start")
	check(Instances.chosen.is_empty() and screen.page == "instances" and page.status.text.contains("plus à sa place") and not DirAccess.dir_exists_absolute(fresh), "gone: back to the main one, and it is said")
	DirAccess.rename_absolute(trial.path_join("partie"), fresh)
	# La principale, et une version trop ancienne pour ses mondes.
	page.enter("")
	launched.clear()
	DirAccess.make_dir_recursive_absolute(Launcher.folder("0.0.9.8"))
	FileAccess.open(Launcher.folder("0.0.9.8").path_join("OrbMeka.exe"), FileAccess.WRITE).store_8(1)
	screen.open("launcher")
	launcher.play_version("0.0.9.8")
	await wait_for(func() -> bool: return launcher.worlds.visible)
	var words: Array = launcher.worlds.buttons.get_children().map(func(button: Button) -> String: return button.text)
	check(launched.is_empty() and launcher.worlds.title.text.contains("zone dangereuse") and words.back() == "Annuler" and words.has("Créer une instance pour elle") and words.has("Jouer ici quand même") and words.has("Jouer dans « Avec un monde »"), "too old for these worlds: warned, with an instance as the first way out")
	check(root.gui_get_focus_owner() == launcher.worlds.safe_button, "the keyboard starts on « Annuler »")
	launcher.worlds.buttons.get_child(words.find("Jouer ici quand même")).pressed.emit()
	await wait_for(func() -> bool: return not launched.is_empty())
	check(launched == [["0.0.9.8", ""]], "« Jouer ici quand même »: copied, then launched")
	await wait_for(func() -> bool: return not launcher.busy())
	# Une instance de la même version : tout est refait dans ses données.
	var same: String = Instances.with_version(current)[0]
	screen.open("instances")
	page.rows[same].enter.pressed.emit()
	var first := screen.get_instance_id()
	await wait_for(func() -> bool: return is_instance_valid(current_scene) and current_scene.get_instance_id() != first and is_instance_valid(current_scene) and current_scene.page == "instances")
	screen = current_scene
	check(Instances.here == same and screen.page == "instances" and screen.instances_page.rows[same].here and screen.instances_page.status.text.contains("Tu es dans"), "same version: the screen starts again in its data, on the same page")
	if OS.has_feature("windows"):
		check(_data() == Instances.data_of(same, true), "really there")
	await wait_for(func() -> bool: return screen.app != null)
	if screen.app != null:
		screen.app._world_asked = true
		if OS.has_feature("windows"):
			check(screen.app.catalog.worlds.is_empty(), "the game sees only the worlds of this instance")
		screen.open("start")
		screen.tiles.play.pressed.emit()
		check(screen.app.page == "home" and screen.app.menu_root.visible, "Jouer: the game's home")
		screen.app.show_page("settings")
		check(screen.app.desk_button.is_visible_in_tree(), "the same cross in the game's menus")
		screen.app.desk_button.pressed.emit()
		check(screen.page == "start" and screen.layer.visible and screen.app.page == "home" and not screen.app.menu_root.visible, "from the settings straight back to the desk")
		screen.app.show_page("delete")
		check(not screen.app.desk_button.visible, "not over a question")
		screen.app.show_page("home")
		screen.app.active_world = Node3D.new()
		screen.app._show_desk_button()
		check(not screen.app.desk_button.visible, "never while a world is open: one leaves from the game's home only")
		screen.app.active_world.free()
		screen.app.active_world = null
	await _close(screen)

func _close(screen: Node) -> void:
	# Le code du monde se lit peut-être encore sur un autre fil : fermer au milieu donnait des erreurs.
	if ResourceLoader.load_threaded_get_status("res://scenes/world.tscn") == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		ResourceLoader.load_threaded_get("res://scenes/world.tscn")
	# Une image au moins entre Paramètres ouverts et l'application fermée, comme pour un joueur : dans la même image, le
	# moteur (4.7.2) s'arrête parfois d'un coup (5 fois sur 18 ; 0 sur 54 avec une image d'écart).
	await process_frame
	await process_frame
	root.remove_child(screen)
	screen.free()
	await process_frame
