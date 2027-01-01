extends SceneTree
# 0.1.3.3 (#442) : les instances : dossiers à part, noms, rangement, choix (ce programme passe dans leurs données), copie d'un monde,
# version trop ancienne, page et écran de départ. Tout dans un dossier d'essai ; aucun programme n'est lancé, rien ne va à la corbeille.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Copies = preload("res://scripts/world/world_copies.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Essais = preload("res://tools/essais.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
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

# Tout ce qu'il y a dedans, sans passer à travers un lien.
func tree_of(place: String) -> Array:
	var result: Array = Instances.Folders.names_in(place, true).map(func(name: String) -> String: return place.path_join(name))
	var dir := DirAccess.open(place)
	for name: String in Instances.Folders.names_in(place):
		result.append(place.path_join(name) + "/")
		if not dir.is_link(name):
			result.append_array(tree_of(place.path_join(name)))
	return result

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
	# Une version du jeu à ajouter vient de cet essai, jamais d'Internet.
	Launcher.sources = Instances.sources
	OS.set_environment("APPDATA", trial.path_join("a").replace("/", "\\"))
	_check_folders()
	_check_known()
	_check_old_names()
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

# organisation.json : une ligne par version du jeu qui s'en sert, à sa date.
func _check_story(path: String) -> void:
	var before := FileAccess.get_file_as_string(path)
	Instances._note_bureau()
	check(FileAccess.get_file_as_string(path) == before, "the same version again: nothing is written")
	put(path, JSON.stringify({"organisation": 1, "autre": "gardé", "historique": [{"date": "2026-01-01 10:00:00", "jeu": "0.0.1", "organisation": 1}]}))
	var words := FileAccess.get_file_as_string(path)
	Instances._note_bureau()
	check(FileAccess.get_file_as_string(path) == words, "another version of the game, the same organisation: no line")
	put(path, JSON.stringify({"organisation": 0, "autre": "gardé", "historique": [{"date": "2026-01-01 10:00:00", "jeu": "0.0.1", "organisation": 0}]}))
	Instances._note_bureau()
	var note := Instances._read(path)
	check(note.autre == "gardé" and note.historique.size() == 2 and note.historique[0].date == "2026-01-01 10:00:00" and note.historique[1].jeu == Launcher.current_version() and note.historique[1].organisation == 1.0 and not "1.0" in FileAccess.get_file_as_string(path), "a new organisation: one more line, the others stay")
	put(path, JSON.stringify({"organisation": 1}))
	Instances._note_bureau()
	check(Instances._read(path).historique.size() == 1, "made before it had a story: it begins one")
	put(path, "{abîmé")
	Instances._note_bureau()
	check(FileAccess.get_file_as_string(path) == "{abîmé", "unreadable: left as it is")
	put(path, before)

func _check_folders() -> void:
	check(Instances.FOLDER == "OrbMeka-bureau/instances" and Instances.root.get_base_dir().get_base_dir() == Instances.common.get_base_dir(), "the instances are in OrbMeka-bureau, next to the game's own folder")
	Instances._leave_warning()
	check(FileAccess.get_file_as_string(Instances.common.path_join("NE PAS SUPPRIMER.txt")).contains("OrbMeka-bureau"), "the OrbMeka folder says it must not be deleted")
	check(Instances.scan().is_empty() and not DirAccess.dir_exists_absolute(Instances.root), "nothing is created before the player asks")
	# Ce que les versions 0.1.3.3 à 0.1.3.5 laissent là : des dossiers vides.
	var beside := Instances.common.get_base_dir().path_join("OrbMeka-versions")
	for name: String in ["bureau", "instances", "launcher", "poubelle", "rapport-de-plantage"]:
		DirAccess.make_dir_recursive_absolute(beside.path_join("OrbMeka-parametres").path_join(name))
	Instances._make_own_folders()
	var own := Instances.common.get_base_dir().path_join("OrbMeka-bureau")
	var own_folders := Array(DirAccess.get_directories_at(own)) + Array(DirAccess.get_directories_at(own.path_join("applications")))
	check(own_folders == ["applications", "parametres", "sauvegardes", "instances", "launcher", "poubelle", "rapport-de-plantage", "reparer"] and Instances.scan().is_empty(), "one folder for the desk, one inside for each of its applications, never listed with the instances: %s" % [own_folders])
	var laid := Instances._read(own.path_join("organisation.json"))
	check(laid.organisation == 1.0 and laid.historique.size() == 1 and laid.historique[0].jeu == Launcher.current_version() and laid.historique[0].organisation == 1.0 and laid.historique[0].date.length() == 19 and not Instances.bureau_too_new(), "it says how it is laid out, since when and by which version")
	_check_story(own.path_join("organisation.json"))
	check(Array(DirAccess.get_directories_at(own.path_join("sauvegardes"))) == ["avant-reparation", "completes"], "where both kinds of backups go, there from the start")
	# LISEZ-MOI.txt : chaque dossier du bureau y est, et ce que le jeu met dans une instance.
	var words := FileAccess.get_file_as_string(own.path_join("LISEZ-MOI.txt"))
	var missing := (Instances.Folders.names_in(own) + Instances.Folders.names_in(own.path_join("sauvegardes")) + ["organisation.json", Instances.NOTE, Instances.Folders.WORLDS, Instances.Folders.COPIES, Instances.Folders.OLD_COPIES, "parametres", "launcher", Instances.VERSIONS.get_file(), "worlds.json", "mondes-versions.json", "cache", "logs", "shader_cache", "vulkan"]).filter(func(name: String) -> bool: return not words.contains(name))
	check(missing.is_empty() and words.contains("\r\n"), "a text tells what each folder is; missing: %s" % [missing])
	check(not DirAccess.dir_exists_absolute(beside), "the empty folders of the versions before are gone")
	put(beside.path_join("OrbMeka-parametres/launcher/à moi.txt"), "à moi")
	DirAccess.make_dir_recursive_absolute(beside.path_join("OrbMeka-parametres/bureau"))
	Instances._make_own_folders()
	check(FileAccess.get_file_as_string(beside.path_join("OrbMeka-parametres/launcher/à moi.txt")) == "à moi" and not DirAccess.dir_exists_absolute(beside.path_join("OrbMeka-parametres/bureau")), "a file someone put there stays")
	for path: String in ["OrbMeka-parametres/launcher/à moi.txt", "OrbMeka-parametres/launcher", "OrbMeka-parametres", ""]:
		DirAccess.remove_absolute(beside.path_join(path))
	# Rangé par une version plus récente : rien n'y est créé ni récrit.
	put(own.path_join("organisation.json"), JSON.stringify({"organisation": 2, "autre": "gardé"}))
	DirAccess.remove_absolute(own.path_join("applications/launcher"))
	Instances._make_own_folders()
	check(Instances.bureau_too_new() and not DirAccess.dir_exists_absolute(own.path_join("applications/launcher")) and FileAccess.get_file_as_string(own.path_join("organisation.json")).contains("gardé"), "laid out by a newer version: left as it is")
	put(own.path_join("organisation.json"), JSON.stringify({"organisation": 1}))
	Instances._make_own_folders()
	var settings := Instances.common.path_join("parametres")
	DirAccess.make_dir_recursive_absolute(settings)
	put(settings.path_join("video.json"), "{\"a\": 1}")
	var souvenirs := Instances.create_folder("", "Souvenirs")
	var old := Instances.create(souvenirs, "Mes débuts", "0.0.9.8")
	check(old == Instances.root.path_join("Souvenirs/Mes débuts") and Instances.is_instance(old) and not Instances.is_instance(souvenirs), "a real folder with its name alone, known by its instance.json")
	check(FileAccess.get_file_as_string(old.path_join("parametres/video.json")) == "{\"a\": 1}" and Instances.count_worlds(old) == 0, "settings copied, no world")
	# D'où viennent les réglages : une autre instance, ou de nulle part.
	put(old.path_join("parametres/video.json"), "{\"a\": 2}")
	var sources: Array = Instances.settings_sources().map(func(source: Dictionary) -> String: return source.name)
	check(sources == [Instances.MAIN, "Mes débuts", "Réglages neufs"], "settings from the main game, an instance, or new ones: " + str(sources))
	var taken := Instances.create("", "Comme elle", "0.0.9.7", old)
	var bare := Instances.create("", "Neuve", "0.0.9.7", Instances.FRESH)
	check(FileAccess.get_file_as_string(taken.path_join("parametres/video.json")) == "{\"a\": 2}", "the settings of the instance that was chosen")
	check(Instances.is_instance(bare) and not FileAccess.file_exists(bare.path_join("parametres/video.json")), "new settings: nothing copied")
	check(Instances.create("", "Perdue", "0.0.9.7", old + "x").is_empty() and not Instances.last_error.is_empty() and not DirAccess.dir_exists_absolute(Instances.root.path_join("Perdue")), "settings from an instance that has gone: said, nothing made")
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
	Instances.set_version(old, "0.0.9.8")
	check(Instances._read(old.path_join(Instances.NOTE)).rangement == 1.0 and not Instances.too_new(old), "instance.json keeps the number of how it is laid out")
	Instances._write(old.path_join(Instances.NOTE), {"version": "0.0.9.8", "rangement": 99, "inconnu": 5})
	check(Instances.too_new(old) and not Instances.choose(old) and Instances.chosen.is_empty() and Instances.set_version(old, "0.1.0").is_empty() and Instances._read(old.path_join(Instances.NOTE)).inconnu == 5.0, "laid out by a newer launcher: shown, never touched")
	Instances._write(old.path_join(Instances.NOTE), {"version": "0.0.9.8", "rangement": 1})

# too_new répond sans known_layout.gd quand sa réponse est sûre : toujours la même que lui.
func _check_known() -> void:
	var known: GDScript = load(Instances.KNOWN)
	var path := Instances.root.path_join("Fiches")
	var refused := 0
	var numbers := ["", "\"rangement\": 1", "\"rangement\": 1.0", "\"rangement\": 0", "\"rangement\": 2", "\"rangement\": 99", "\"rangement\": \"1\"", "\"rangement\": \"deux\"", "\"rangement\": null", "\"rangement\": true", "\"rangement\": [1]"]
	for version: String in ["\"version\": \"0.0.9.8\"", "\"version\": \"%s\"" % Launcher.current_version(), "\"version\": \"9.9.9.9\"", "\"version\": \"plus tard\"", "\"version\": 3", ""]:
		for number: String in numbers:
			for since: String in ["", "\"%s\": 1" % Instances.READABLE, "\"%s\": 2" % Instances.READABLE, "\"%s\": \"1\"" % Instances.READABLE]:
				var whole := "{%s}" % ", ".join([version, number, since].filter(func(each: String) -> bool: return not each.is_empty()))
				# Entière, puis coupée avant la fin.
				for words: String in [whole, whole.left(-1), whole.left(-3)]:
					put(path.path_join(Instances.NOTE), words)
					var why: String = known.why_not(path)
					refused += 0 if why.is_empty() else 1
					Instances.last_error = "avant"
					if Instances.too_new(path) == why.is_empty() or (Instances.last_error == "avant") != why.is_empty():
						check(false, "« %s »: too_new says %s, known_layout.gd « %s »" % [words, Instances.too_new(path), why])
	check(refused > 100, "too_new says the same as known_layout.gd, for every kind of note (%d refused)" % refused)
	Essais._remove_folder(ProjectSettings.localize_path(path))

# Faite avant la 0.1.3.5 : « nom - version du jeu ». Toujours lue ; le numéro s'en va avec la prochaine version du jeu, s'il le peut.
func _check_old_names() -> void:
	var made := Instances.create("", "Test", "0.1.3.4", Instances.FRESH)
	var old := Instances.root.path_join("Test - 0.1.3.4")
	DirAccess.rename_absolute(made, old)
	put(old.path_join("mondes/Vallée/monde.json"), "{\"id\": \"7\", \"nom\": \"Vallée\", \"graine\": 5}")
	var entry: Dictionary = Instances.scan().filter(func(each: Dictionary) -> bool: return each.path == old)[0]
	check(entry.name == "Test" and entry.version == "0.1.3.4" and Instances.name_of(old) == "Test" and Instances.count_worlds(old) == 1, "an old folder « Test - 0.1.3.4 »: still read, shown as « Test »")
	put(old.path_join(Instances.NOTE), "abîmé")
	check(Instances.version_of(old) == "0.1.3.4" and Instances.is_instance(old), "damaged note: the version comes from the folder's name")
	# Le nom sans numéro est déjà pris : elle garde le sien, et on ne les confond pas.
	var other := Instances.create("", "Test", "0.1.3.4", Instances.FRESH)
	check(Instances.set_version(old, "0.1.3.5") == old and Instances.version_of(old) == "0.1.3.5" and Instances.name_of(old) == "Test - 0.1.3.4" and Instances.count_worlds(old) == 1, "its short name is taken: it keeps the long one, with its world")
	check(Instances.is_instance(other) and Instances.version_of(other) == "0.1.3.4" and Instances.count_worlds(other) == 0, "the other one did not change")
	Essais._remove_folder(ProjectSettings.localize_path(other))
	Instances._write(old.path_join(Instances.NOTE), {"version": "0.1.3.4", "rangement": 1})
	var place := Instances.create_folder("", "Rangées")
	var moved := Instances.move_to(old, place)
	check(moved == place.path_join("Test - 0.1.3.4"), "only its place changes: its folder keeps its name")
	moved = Instances.set_version(moved, "0.1.3.5")
	check(moved == place.path_join("Test") and Instances.count_worlds(moved) == 1, "its next version of the game: its name alone")
	DirAccess.rename_absolute(moved, old)
	Instances._write(old.path_join(Instances.NOTE), {"version": "0.1.3.4", "rangement": 1})
	moved = Instances.rename(old, "Autre")
	check(moved == Instances.root.path_join("Autre") and Instances.count_worlds(moved) == 1, "renamed: its new name alone")
	Essais._remove_folder(ProjectSettings.localize_path(moved))
	Instances.remove_folder(place)
	Instances._sweep()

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
	check(one.ends_with("Dedans/Deux") and Instances.version_of(one) == "0.0.9.9", "renamed: its version does not change")
	one = Instances.move_to(one, "")
	check(one.get_base_dir() == Instances.root and Instances.is_instance(one), "put at the top")
	one = Instances.move_to(one, inside)
	one = Instances.set_version(one, "0.1.0")
	check(one == inside.path_join("Deux") and Instances.version_of(one) == "0.1.0", "another version: the same folder")
	check(Instances.remove_folder(inside) and Instances.is_instance(place.path_join("Deux")), "a folder goes away, never its instances: they go up one level")
	check(not Instances.trash(place) and not Instances.trash("") and not Instances.trash(trial), "only an instance can go to the recycle bin")
	check(Instances.remove_folder(place) and Instances.is_instance(Instances.root.path_join("Deux")), "again: at the top")
	# Nom et place d'un coup : tout, ou rien.
	var top := Instances.root.path_join("Deux")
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
	# Pas un vrai dossier de rangement (un fichier du joueur, un monde collé là, une instance qui a perdu sa fiche) : rien ne bouge, et c'est dit.
	var world := Instances.create_folder(place, "Vallée")
	put(world.path_join("monde.json"), "{}")
	put(world.path_join("zones/zone_0_0_0.bin"), "zone")
	var lost := Instances.create(place, "Abîmée", "0.1.0")
	put(lost.path_join("mondes/Grotte/monde.json"), "{}")
	DirAccess.remove_absolute(lost.path_join(Instances.NOTE))
	for folder: String in [world, lost, place]:
		var before := tree_of(place)
		check(not Instances.remove_folder(folder) and Instances.last_error.contains("« Réparer »") and tree_of(place) == before, "« %s »: not a plain folder, nothing moves" % folder.get_file())
	Essais._remove_folder(ProjectSettings.localize_path(world))
	Essais._remove_folder(ProjectSettings.localize_path(lost))
	put(place.path_join("notes.txt"), "à moi")
	check(not Instances.remove_folder(place) and FileAccess.file_exists(place.path_join("notes.txt")) and Instances.is_instance(place.path_join("Trois")), "a folder with the player's own file stays as it is, and it is said")
	DirAccess.remove_absolute(place.path_join("notes.txt"))
	# Ce que l'explorateur y pose tout seul ne compte pas.
	put(place.path_join("desktop.ini"), "")
	check(Instances.remove_folder(place) and Instances.is_instance(Instances.root.path_join("Trois")) and not DirAccess.dir_exists_absolute(place), "a real one still goes away")

func _check_choice() -> void:
	var current := Launcher.current_version()
	check(Instances.main_version() == Instances.LAST_OLD, "never played with the worlds of the OrbMeka folder: the last version that opens them")
	Instances.note_played("0.0.9.8")
	check(Instances.main_version() == "0.0.9.8", "« Jouer » opens the last played version, even an old one")
	Instances._keep({"programme": "0.1.0"})
	check(Instances.main_version() == "0.0.9.8", "a newer program has just been opened: still that one")
	Instances._keep({"jouee": current})
	check(Instances.main_version() == Instances.LAST_OLD and not Instances.opens_here(""), "never one that no longer opens them (0.1.3.6)")
	var same := Instances.create("", "Pareil", current)
	var old := Instances.with_version("0.0.9.8")
	check(old.size() == 1, "the instances of a version")
	check(not Instances.choose(old[0]) and Instances.chosen == old[0] and Instances.here.is_empty() and not Instances.opens_here(), "an older instance: chosen, but this program stays in the main folder")
	check(Launcher.notes_folder() == Instances.data_of(old[0], true).path_join("launcher") and Launcher.root == Instances.common.path_join("launcher"), "its own note for the return; installed versions stay common")
	check(not Instances.trash(old[0]) and Instances.last_error == Instances.INSIDE, "the one you are in never goes to the Poubelle")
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
	check(Instances._read(Instances.root.path_join(Instances.CHOICE)).choisie == "Ouverte", "kept for the next start")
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
	check(not Instances.trash(other) and Instances.is_instance(other) and Instances.last_error.contains("autre fenêtre"), "never in the Poubelle either")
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
	var aside := Instances.common.get_base_dir().path_join(Instances.ASIDE)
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
	check(back == folders and Instances.count_worlds(back) == 1 and Instances.worlds_settled(back, "0.0.9.8") and Copies.worlds_of(Instances.index_of(back))[0].id == id, "an older version of the game still finds it")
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
	var place := func(path: String, name: String, version: String) -> Dictionary: return {"path": path, "name": name, "version": version, "image": "launcher_instance", "shows": false}
	asked.ask_copy(place.call("", "Ici", "0.0.9.32"), [place.call("a", "A", "0.0.9.32"), place.call("b", "B", "0.1.3.3")], func(path: String) -> Array: return worlds if path.is_empty() else [], func(from: String, to: String, picked: Dictionary, link: bool) -> void: sent.append([from, to, picked.keys(), link]))
	var shown := func() -> Array:
		return asked._world_panel.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button.text.contains(" → ")).map(func(button: Button) -> String: return button.text.get_slice(" · ", 0))
	var press := func(start: String) -> void:
		var button: Button = asked.rows.find_children("*", "Button", true, false).filter(func(each: Button) -> bool: return each.text.begins_with(start))[0]
		button.button_pressed = true
		button.pressed.emit()
	check(shown.call() == ["Joué ici", "Fait ici", "Vieux 2", "Vieux", "Sans note", "▲ Récent", "▲ Abîmé"], "every world, in this order: " + str(shown.call()))
	check(asked._world_panel.find_children("*", "HSeparator", true, false).size() == 1, "a line before the newer ones")
	var words: Array = asked.foot.find_children("*", "Label", true, false).filter(func(label: Label) -> bool: return label.is_visible_in_tree()).map(func(label: Label) -> String: return label.text)
	check(asked.foot.visible and words == ["Même version", "Rejoué depuis", "Plus ancien", "▲ Plus récent", "Création du monde → Joué en dernier"] and not asked.scroll.is_ancestor_of(asked.foot), "what the colors mean, always in view under the list")
	press.call("Fait ici")
	check(asked._warning.visible and not asked._warning.text.contains("▲"), "made in it, played since in a newer one: only a word, no ▲")
	asked._ticked[""].clear()
	press.call("▲ Récent")
	check(asked._warning.visible and asked._warning.text.contains("« A » est dans la version du jeu 0.0.9.32, trop ancienne pour « Récent »"), "a newer world ticked: the warning says it is the instance: " + asked._warning.text)
	press.call("Versions sécurisées")
	check(shown.call() == ["Vieux"] and asked._warning.visible, "one folder of worlds: only its worlds, those ticked elsewhere stay")
	press.call("B · ")
	check(not asked._warning.visible and shown.call() == ["Vieux"], "another place, another version: no more danger there")
	press.call("Tous les dossiers")
	check(shown.call().size() == 7, "all the folders again")
	check(not asked.pair.visible and asked.buttons.get_child(0).text == "Copier dans « B »", "from the old versions of the game: only copies")
	asked.buttons.get_child(0).pressed.emit()
	check(sent == [["", "b", [ids["Récent"]], false]], "copied where it was chosen")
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

# Les panneaux, la page Instances et le launcher sont dans OrbMeka Bureau (0.1.3.9) : Desk.forced. Le jeu, un autre programme, à la fin (_check_game).
func _check_screen() -> void:
	var current := Launcher.current_version()
	Desk.forced = true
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
	check(places.instances.end.y < places.repair.position.y and absf(places.repair.size.y - places.play.size.y) < 4.0 and places.repair.end.y > 680.0 and places.crash.end.y < places.trash.position.y and places.trash.end.y < places.mods.position.y and places.mods.end.y > 680.0 and places.launcher.end.y < places.play.position.y and absf(places.play.size.y / (places.play.size.y + places.launcher.size.y) - 0.25) < 0.03 and places.instances.end.x < places.launcher.position.x and places.launcher.end.x < places.crash.position.x, "three columns: Instances with a small « Réparer » under it; Launcher with a small Jouer under it; Rapport de plantage, the Poubelle and a small Mods under it")
	check(screen.tile_notes.play.text == "Dernière version du jeu : " + Instances.LAST_OLD and screen.tile_notes.instances.text == "Instance : Anciennes versions du jeu\nVersion du jeu : %s\nInstances : %s" % [Instances.LAST_OLD, Desk.APPS.instances] and screen.tile_notes.launcher.text == "Instance : Anciennes versions du jeu\nVersion du jeu : %s\nLauncher : %s" % [Instances.LAST_OLD, Desk.APPS.launcher] and not screen.tile_notes.crash.visible, "the version under Jouer, the instance and its version under Launcher and Instances")
	tiles.instances.pressed.emit()
	var page: Control = screen.instances_page
	check(screen.page == "instances" and page.is_visible_in_tree() and page.rows[""].here and not page.rows[""].has("enter") and not page.rows[""].has("remove"), "the page: « Tu es ici » on the main one, and it cannot be removed")
	check(page.folder_button.is_visible_in_tree() and page.folder_button.get_index() == page.add_folder_button.get_index() - 1 and page.rows[""].has("folder") and DirAccess.dir_exists_absolute(Instances.root_folder()), "one button for the folder of all the instances, left of the new folder; the main game keeps its own")
	check(page.add_button.icon.resource_path.ends_with("launcher_plus.png") and page.add_folder_button.icon.resource_path.ends_with("pinceau_dossier_plus.png") and page.add_button.text.is_empty(), "a plain green plus for an instance, the folder with its plus")
	await process_frame
	await process_frame
	check(screen.quit_button.tooltip_text == "Fermer OrbMeka Bureau" and page.desk_button.tooltip_text.contains("bureau") and page.desk_button.get_global_rect().end.x > 1230.0, "the cross at the top right, on every page")
	page.desk_button.pressed.emit()
	check(screen.page == "start", "it goes back to the desk")
	screen.open("instances")
	page.gear_button.pressed.emit()
	check(screen.page == "options" and screen.options_title.text == "Paramètres d'OrbMeka Bureau" and page.gear_button.get_index() == 2, "the gear, right of the arrow and of the title: the settings of the instances")
	await press_escape()
	check(screen.page == "instances" and page.visible, "Escape: back to the instances")
	check(screen.OPTIONS.keys() == Instances.OWN_FOLDERS.keys(), "one folder for each")
	check(page.status.text == "Organisation des instances : %d" % Instances.LAYOUT and page.rows.values().any(func(row: Dictionary) -> bool: return row.row.accessibility_name.contains("instance n° %d · " % Instances.LAYOUT) and not row.row.accessibility_name.contains("bureau n°")), "how each instance is laid out, never the number of the desk")
	await _check_lines(page)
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
		await _close(screen)
		Desk.forced = null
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
	check(boxes.call("Anciennes versions du jeu (1)").size() == 1, "how many are ticked, next to where they come from")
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
	var fresh := made.path_join("Avec un monde")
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
	# « Jouer » la lance dans sa version, dans ses données. Cette version du jeu est déjà sur ce PC : elle est ajoutée à l'instance.
	var launched := []
	var run := func(version: String) -> int:
		launched.append([version, Instances.chosen])
		return -1
	launcher.run_version = run
	for version: String in ["0.0.9.7", "0.0.9.8"]:
		put(Launcher.root.path_join(version).path_join("OrbMeka.exe"), "x")
	screen.open("start")
	check(screen.tile_notes.play.text == "Version du jeu : 0.0.9.7" and screen.tile_notes.launcher.text == "Instance : Avec un monde\nVersion du jeu : 0.0.9.7\nLauncher : " + Desk.APPS.launcher and screen.tile_notes.instances.text == "Instance : Avec un monde\nVersion du jeu : 0.0.9.7\nInstances : " + Desk.APPS.instances, "said on the start screen")
	tiles.play.pressed.emit()
	await wait_for(func() -> bool: return not launched.is_empty())
	check(launched == [["0.0.9.7", fresh]] and screen.page == "launcher" and not launcher.tools.worlds.visible, "Jouer: its version, in its data")
	await wait_for(func() -> bool: return not launcher.busy())
	# Une autre version du jeu de la même instance : ses mondes sont copiés avant, dans le même dossier.
	var world: Dictionary = Copies.worlds_of(launcher.worlds_index)[0]
	Copies.Store.write_json(Copies.find(launcher.worlds_index, world.id).folder.path_join("joueur.json"), {"a": 1})
	launcher.play_version("0.0.9.8")
	await wait_for(func() -> bool: return launched.size() == 2 and not launcher.busy())
	check(launched.back() == ["0.0.9.8", fresh] and Instances.version_of(fresh) == "0.0.9.8" and Instances.chosen == fresh and Copies.count(Copies.find(launcher.worlds_index, world.id).folder) == 2, "another version of the game: the same instance, its worlds copied before")
	launched.clear()
	await _check_buttons(screen, fresh, launched)
	# Un monde introuvable n'arrête pas les autres ; pendant une copie, le jeu ne s'ouvre pas.
	var results := []
	launcher.send_worlds([[fresh, "absent"], [fresh, world.id]], fresh, func(wrong: String) -> void: results.append(wrong))
	screen.ask("home")
	check(launcher.moving and screen.page == "instances" and screen.wanted.is_empty() and screen.app == null, "worlds being copied: the game waits")
	await wait_for(func() -> bool: return not results.is_empty())
	check(not launcher.moving and not results[0].is_empty() and Instances.count_worlds(fresh) == 3, "a missing world is said, the others are copied all the same")
	# Son dossier, avec un fichier du joueur dedans : dit, et rien ne bouge. Puis enlevé pour de bon : elle change d'adresse, le launcher suit.
	put(made.path_join("notes.txt"), "à moi")
	page.remove_folder(made)
	check(Instances.chosen == fresh and Instances.is_instance(fresh) and page.status.text.contains("rien n'a bougé"), "its folder holds something else: said, nothing moves")
	DirAccess.remove_absolute(made.path_join("notes.txt"))
	page.remove_folder(made)
	fresh = Instances.root.path_join("Avec un monde")
	check(Instances.chosen == fresh and launcher.worlds_index == Instances.index_of(fresh) and not DirAccess.dir_exists_absolute(made), "its folder removed: its worlds are still the ones protected")
	# Partie dans l'explorateur pendant que le launcher est ouvert.
	DirAccess.rename_absolute(fresh, trial.path_join("partie"))
	screen.open("start")
	check(Instances.chosen == Instances.default_instance() and Instances.here.is_empty() and Instances.chosen.get_file() == "Mon jeu" and screen.page == "instances" and page.status.text.contains("plus à sa place") and not DirAccess.dir_exists_absolute(fresh), "gone: « Mon jeu » instead, and it is said")
	DirAccess.rename_absolute(trial.path_join("partie"), fresh)
	# Les anciennes versions du jeu, et une trop ancienne pour leurs mondes.
	page.enter("")
	check(Instances.chosen.is_empty() and page.rows[""].here, "back in the main game, on the same screen: the desk is in no instance")
	launched.clear()
	screen.open("launcher")
	launcher = screen.launcher_page
	launcher.run_version = run
	launcher.play_version("0.0.9.8")
	await wait_for(func() -> bool: return launcher.worlds.visible)
	var words: Array = launcher.worlds.buttons.get_children().map(func(button: Button) -> String: return button.text)
	check(launched.is_empty() and launcher.worlds.title.text.contains("zone dangereuse") and words.back() == "Annuler" and words.has("Créer une instance pour elle") and words.has("Jouer ici quand même") and words.has("Jouer dans « Avec un monde »"), "too old for these worlds: warned, with an instance as the first way out")
	check(root.gui_get_focus_owner() == launcher.worlds.safe_button, "the keyboard starts on « Annuler »")
	launcher.worlds.buttons.get_child(words.find("Jouer ici quand même")).pressed.emit()
	await wait_for(func() -> bool: return not launched.is_empty())
	check(launched == [["0.0.9.8", ""]], "« Jouer ici quand même »: copied, then launched")
	await wait_for(func() -> bool: return not launcher.busy())
	# Une instance de la version du jeu publiée avec ce bureau : comme les autres, le bureau reste dans ses données à lui.
	var same: String = Instances.with_version(current)[0]
	screen.open("instances")
	page.rows[same].enter.pressed.emit()
	check(Instances.chosen == same and Instances.here.is_empty() and current_scene == screen and screen.page == "instances" and page.rows[same].here and page.status.text.contains("Tu es dans"), "same version of the game: chosen, and the desk stays out of it, on the same page")
	check(_data() != Instances.data_of(same, true) and screen.app == null, "its own data are not those of the instance, and there is no game in it")
	await _close(screen)
	await _check_game(same)

# Le jeu, dans l'instance choisie : seulement une porte, puis son accueil.
func _check_game(same: String) -> void:
	Instances.leave_desk()
	Desk.forced = false
	Instances.choose(same)
	var screen: Node = load("res://scenes/start.tscn").instantiate()
	screen.online = false
	root.add_child(screen)
	current_scene = screen
	await wait_for(func() -> bool:
		screen = current_scene
		return screen != null and screen.app != null and not screen.layer.visible)
	check(Instances.here == same and screen.app != null and not screen.home.visible, "the game opens in it, without any panel")
	check(_data() == Instances.data_of(same, true), "really there")
	if screen.app != null:
		screen.app._world_asked = true
		check(screen.app.catalog.worlds.is_empty(), "the game sees only the worlds of this instance")
		check(screen.app.page == "home" and screen.app.menu_root.visible, "straight to the game's home")
		screen.app.show_page("settings")
		check(screen.app.desk_button.is_visible_in_tree() and screen.app.desk_button.tooltip_text == "Quitter le jeu", "the same cross in the game's menus: it leaves the game")
		screen.app.show_page("delete")
		check(not screen.app.desk_button.visible, "not over a question")
		screen.app.show_page("home")
		screen.app.active_world = Node3D.new()
		screen.app._show_desk_button()
		check(not screen.app.desk_button.visible, "never while a world is open: one leaves from the game's home only")
		screen.app.active_world.free()
		screen.app.active_world = null
	await _close(screen)
	Desk.forced = null

# Les images des boutons d'une ligne, de gauche à droite.
func images(row: Dictionary) -> Array:
	var buttons: Array = row.line.get_children().filter(func(node: Node) -> bool: return node is Button)
	buttons.sort_custom(func(a: Button, b: Button) -> bool: return a.global_position.x < b.global_position.x)
	return buttons.map(func(button: Button) -> String: return button.icon.resource_path.get_file().get_basename())

# Une ligne de la page (0.1.3.5, #445) : ses six boutons, toujours dans le même ordre et les mêmes colonnes, et ce qui est écrit dessous.
func _check_lines(page: Control) -> void:
	var wide := Instances.create("", "W".repeat(Instances.MAX_NAME), "0.0.9.8", Instances.FRESH)
	var longest := Instances.root.path_join("Un nom fait dans l'explorateur, bien plus long que tous ceux que la page accepte, et même un peu plus que ça")
	DirAccess.rename_absolute(Instances.create("", "Long", "0.1.3.4", Instances.FRESH), longest)
	var old := Instances.root.path_join("Test - 0.1.3.4")
	DirAccess.rename_absolute(Instances.create("", "Test", "0.1.3.4", Instances.FRESH), old)
	# Une question arrête le comptage (un fichier lu ne se déplace pas) ; refermée, il reprend.
	page.fill()
	page.copy_worlds("")
	check(page.questions.visible and page._counter == null and page.rows[old].under.text.ends_with("…"), "a question stops the count")
	page.questions.close()
	await wait_for(func() -> bool: return page._counts.has(wide) and page._counts.has(longest) and page._counts.has(old))
	check(page.rows.values().all(func(row: Dictionary) -> bool: return not row.under.text.ends_with("…")), "closed: every line has its number of worlds")
	for index in range(3):
		await process_frame
	check(images(page.rows[""]) == ["launcher_jouer", "launcher_fusee", "reglage_mondes", "launcher_tout_copier", "launcher_ouvrir_dossier"], "the main game, where you are: play, its launcher, copy worlds, copy everything, its folder: %s" % [images(page.rows[""])])
	var instances: Array = page.rows.keys().filter(func(path: String) -> bool: return not path.is_empty() and page.rows[path].has("here"))
	check(instances.size() >= 5 and instances.all(func(path: String) -> bool: return images(page.rows[path]) == ["launcher_jouer", "launcher_entrer", "launcher_fusee", "reglage_mondes", "pinceau_renommer", "launcher_corbeille_rouge"]), "every instance: play, the door, its launcher, copy worlds, rename, Poubelle")
	check(page.rows.values().all(func(row: Dictionary) -> bool: return not row.has("version")), "no more button to change the version")
	# Au même endroit, même pour la plus longue et la plus enfoncée ; rien ne sort de la page.
	var main: Dictionary = page.rows[""]
	var end := main.folder.get_global_rect().end.x as float
	# En colonnes (OrbMeka Bureau 0.4, #500) : celles de gauche ont les mêmes boutons, serrés au bout de leur moitié.
	check(end < 1260.0 and instances.any(func(path: String) -> bool: return page.rows[path].row.get_global_rect().end.x > end) and instances.all(func(path: String) -> bool:
		var row: Dictionary = page.rows[path]
		if row.row.get_global_rect().end.x < end:
			return absf(row.row.get_global_rect().end.x - row.remove.get_global_rect().end.x - (main.row.get_global_rect().end.x - end)) < 1.0
		return [[row.play, main.play], [row.launcher, main.launcher], [row.worlds, main.worlds], [row.edit, main.copy_all], [row.remove, main.folder]].all(func(pair: Array) -> bool:
			return absf(pair[0].get_global_rect().position.x - pair[1].get_global_rect().position.x) < 1.0)), "the same columns on every line, all of them on a 1280 px screen (%d)" % end)
	check(instances.all(func(path: String) -> bool: return page.rows[path].row.get_global_rect().encloses(page.rows[path].remove.get_global_rect())), "inside their line")
	var under := "Dernière version du jeu jouée : 0.1.3.4 · instance n° 1 · aucun monde"
	check(page.rows[old].under.text in [under, "0.1.3.4 · aucun monde"] and page.rows[old].row.tooltip_text.begins_with("Test\n" + under + "\nCréée le ") and Instances.made_at(old) > 0 and Instances.made_at("") == 0 and page.rows[old].row.accessibility_name == "Test, " + under, "under its name: " + page.rows[old].under.text)
	check(page.rows[longest].row.tooltip_text.begins_with(longest.get_file()), "a name too long for the line: whole when hovered")
	check(main.under.text == "0.1.3.5 ou avant · dernière version du jeu jouée : %s · %s" % [Instances.main_version(), page.worlds_text(Instances.count_worlds(""))] and main.row.accessibility_name.ends_with(", tu es ici"), "the main game: " + main.under.text)
	check(page.rows[old].play.tooltip_text == "Jouer à « Test » (version du jeu 0.1.3.4)" and page.rows[old].launcher.tooltip_text == "Ouvrir le launcher de « Test »" and main.launcher.tooltip_text == "Ouvrir le launcher des anciennes versions du jeu", "each button says what it does, and in which version of the game")
	page.remove(old)
	check(page.questions.title.text.contains("à la Poubelle") and page.questions.text.text.contains("tu peux la remettre") and page.questions.text.text.contains("Elle y reste 60 jours : ça se règle dans la Poubelle.") and page.questions.text.text.contains("versions du jeu sont effacées directement"), "before the Poubelle: what can come back, how long, and what cannot: " + page.questions.text.text)
	page.questions.close()
	check(Instances.is_instance(old), "« Annuler »: still there")
	for path: String in [wide, longest, old]:
		Essais._remove_folder(ProjectSettings.localize_path(path))
	Instances._sweep()
	page.fill()

# Le triangle et la fusée. fresh : l'instance où l'on est, d'une autre version du jeu que ce programme.
func _check_buttons(screen: Node, fresh: String, launched: Array) -> void:
	var page: Control = screen.instances_page
	var launcher: Control = screen.launcher_page
	screen.open("instances")
	page.enter("")
	check(Instances.chosen.is_empty() and page.is_visible_in_tree(), "back in the main game")
	page.rows[fresh].play.pressed.emit()
	await wait_for(func() -> bool: return not launched.is_empty() and not launcher.busy())
	check(launched == [["0.0.9.8", fresh]] and Instances.chosen == fresh, "the green triangle: the last version played, in this instance")
	# La fusée : le launcher de cette instance, puis retour aux instances.
	launched.clear()
	screen.open("instances")
	page.enter("")
	page.rows[fresh].launcher.pressed.emit()
	await wait_for(func() -> bool: return not launcher.busy())
	check(screen.page == "launcher" and Instances.chosen == fresh and launcher.title_text.text == "Launcher de « Avec un monde »" and launched.is_empty(), "the rocket: the launcher of this instance, nothing launched")
	check(Launcher.place() == Instances.versions_of(fresh) and launcher.last_played()[0] == "0.0.9.8", "with its own versions of the game")
	await press_escape()
	check(screen.page == "instances" and page.rows[fresh].here, "Escape: back to the instances")
	page.rows[""].launcher.pressed.emit()
	await wait_for(func() -> bool: return not launcher.busy())
	check(screen.page == "launcher" and Instances.chosen.is_empty() and launcher.title_text.text == "Launcher des anciennes versions du jeu" and Launcher.place() == Launcher.root, "the main game has its own")
	screen._go_back()
	check(screen.page == "instances", "the arrow goes back there too")
	# Du bureau, le retour va au bureau.
	screen.tiles.launcher.pressed.emit()
	await press_escape()
	check(screen.page == "start", "opened from the desk: back to the desk")
	# Ouverte dans une autre fenêtre : le triangle ne lance rien.
	screen.open("instances")
	put(fresh.path_join("launcher/ouverte-1.txt"), "")
	var window := FileAccess.open(fresh.path_join("launcher/ouverte-1.txt"), FileAccess.READ)
	page.rows[fresh].play.pressed.emit()
	check(page.status.text.contains("autre fenêtre") and screen.page == "instances" and launched.is_empty() and Instances.chosen.is_empty(), "open in another window: not launched, and said")
	window = null
	page.enter(fresh)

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
