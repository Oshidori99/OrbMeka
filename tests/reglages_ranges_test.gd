extends SceneTree
# 0.1.3.3 : les réglages rangés par thème dans une instance (settings_files.gd), un fichier par pinceau gardé (brush_files.gd), et le
# retour aux noms d'avant pour les anciennes versions : rien de perdu, jamais un fichier du joueur effacé.
const Files = preload("res://scripts/menus/settings_files.gd")
const BrushFiles = preload("res://scripts/player/brush_files.gd")
const Brush = preload("res://scripts/player/brush.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const Essais = preload("res://tools/essais.gd")
var checks := 0
var failures := 0
var trial := ""

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func put(path: String, words: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	FileAccess.open(path, FileAccess.WRITE).store_string(words)

func text(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""

# Tous les fichiers d'un dossier : {chemin court: contenu}.
func all_in(folder: String, start := "") -> Dictionary:
	var found := {}
	for file in DirAccess.get_files_at(folder.path_join(start)):
		found[start.path_join(file) if not start.is_empty() else file] = text(folder.path_join(start).path_join(file))
	for each in DirAccess.get_directories_at(folder.path_join(start)):
		found.merge(all_in(folder, start.path_join(each) if not start.is_empty() else each))
	return found

func opened(path: String) -> RefCounted:
	var brush: RefCounted = Brush.new()
	brush.open(path)
	return brush

func names(brush: RefCounted) -> Array:
	return brush.saved.map(func(each: Dictionary) -> String: return (each.dossier + "/" if not each.dossier.is_empty() else "") + each.nom)

func _run() -> void:
	var trial_name := "reglages-ranges-test-%d" % OS.get_process_id()
	trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
	_check_places()
	_check_brushes()
	_check_arrange()
	Essais.effacer(trial_name)
	print("RESULT: %d tidy settings checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _check_places() -> void:
	var every: Array = Settings.FILES.values() + [Settings.CONTROLS_FILE, Settings.MENUS_FILE, Files.BRUSHES, "tri-des-mondes.json"]
	check(every.all(func(name: String) -> bool: return Files.PLACES.has(name)) and every.size() == Files.PLACES.size(), "every settings file has its place in an instance")
	var folder := trial.path_join("principal/parametres")
	check(Files.path_in(folder, "personnage.json") == folder.path_join("personnage.json"), "the main game: the names all the versions know")
	put(trial.path_join("instance/instance.json"), "{}")
	folder = trial.path_join("instance/parametres")
	check(Files.path_in(folder, "personnage.json") == folder.path_join("personnage/apparence-du-personnage.json") and Files.path_in(folder, "attributs.json") == folder.path_join("personnage/attributs-du-joueur.json") and Files.path_in(folder, "controles.json") == folder.path_join("controles/touches-et-souris.json"), "an instance: one folder for each theme, clearer names")
	check(Files.knows("0.1.3.3") and Files.knows("0.1.4") and not Files.knows("0.1.3.2") and not Files.knows("0.0.8.115"), "only from 0.1.3.3: before, the game does not know these names")

func _check_brushes() -> void:
	var path := trial.path_join("pinceaux").path_join(BrushFiles.TIDY)
	var saved := path.get_base_dir().path_join(BrushFiles.SAVED)
	var brush := opened(path)
	check(brush.current.auto and brush.saved.is_empty(), "nothing yet: Auto")
	brush.toggle("frapper")
	brush.set_box(Vector3i(4, 4, 2))
	brush.add_folder("Tunnels")
	brush.add_folder("Quoi ?")
	brush.keep_as("Grand", "Tunnels")
	brush.keep_as("Escalier: 1/2", "Quoi ?")
	brush.keep_as("grand", "Tunnels")
	brush.keep_as("Seul")
	check(brush.save(), "saved")
	var files := all_in(saved).keys()
	files.sort()
	check(files == ["Quoi _/Escalier_ 1_2.json", "Seul.json", "Tunnels/Grand.json", "Tunnels/grand (2).json"], "one file for each brush, in the player's folders: " + str(files))
	var again := opened(path)
	check(names(again) == ["Tunnels/Grand", "Quoi ?/Escalier: 1/2", "Tunnels/grand", "Seul"] and again.folders == brush.folders and again.chosen == 3 and again.saved == brush.saved and again.current == brush.current, "read again: the same, in the same order: " + str(names(again)))
	# Un seul fichier change ; ceux qui partent s'en vont, leur dossier vide aussi.
	put(saved.path_join("Tunnels/notes.txt"), "à moi")
	put(saved.path_join("Tunnels/pas-un-pinceau.json"), "{\"a\": 1}")
	again.rename(0, "Large")
	again.remove(1)
	again.remove_folder("Quoi ?")
	check(again.save(), "saved again")
	files = all_in(saved).keys()
	files.sort()
	check(files == ["Seul.json", "Tunnels/Large.json", "Tunnels/grand.json", "Tunnels/notes.txt", "Tunnels/pas-un-pinceau.json"] or files == ["Seul.json", "Tunnels/Large.json", "Tunnels/grand (2).json", "Tunnels/notes.txt", "Tunnels/pas-un-pinceau.json"], "renamed, removed: the player's own files stay: " + str(files))
	check(not DirAccess.dir_exists_absolute(saved.path_join("Quoi _")), "a folder removed in the game goes away, empty")
	check(names(opened(path)) == ["Tunnels/Large", "Tunnels/grand", "Seul"], "nothing else changed")
	# Dans l'explorateur : un pinceau copié, un autre renommé, un dossier ajouté.
	put(saved.path_join("De Paul/Le mien.json"), text(saved.path_join("Seul.json")))
	DirAccess.rename_absolute(saved.path_join("Seul.json"), saved.path_join("Tout seul.json"))
	var found := names(opened(path))
	found.sort()
	check(found == ["De Paul/Le mien", "Tout seul", "Tunnels/Large", "Tunnels/grand"], "copied or renamed in the explorer: seen in the game: " + str(found))
	# Seulement une autre casse : le fichier ne disparaît pas.
	var third := opened(path)
	third.rename(0, "LARGE")
	check(third.save() and "Tunnels/LARGE" in names(opened(path)), "only capitals change: nothing lost")
	# Trop de pinceaux dans le dossier : ceux en trop restent sur le disque.
	for index in range(60):
		put(saved.path_join("Autres/n%02d.json" % index), text(saved.path_join("Tout seul.json")))
	var many := opened(path)
	check(many.saved.size() == Brush.BRUSHES_MAX and many.save() and DirAccess.get_files_at(saved.path_join("Autres")).size() == 60, "too many: the others stay on the disk")
	put(path, "abîmé")
	check(opened(path).saved.size() == Brush.BRUSHES_MAX, "a damaged main file: the kept brushes are still there")

func _check_arrange() -> void:
	var folder := trial.path_join("b/parametres")
	for name: String in Files.PLACES:
		if name != Files.BRUSHES:
			put(folder.path_join(name), "{\"de\": \"%s\"}" % name)
	var brush := opened(folder.path_join(Files.BRUSHES))
	brush.toggle("frapper")
	brush.set_box(Vector3i(3, 2, 1))
	brush.add_folder("Vide")
	brush.add_folder("Tunnels")
	brush.keep_as("Un", "Tunnels")
	brush.keep_as("Deux")
	brush.save()
	put(folder.path_join("à moi.txt"), "à moi")
	var before := all_in(folder)
	# Une copie, ailleurs : l'original ne bouge pas.
	var other := trial.path_join("c/parametres")
	check(Files.copy(folder, other, true) != null and all_in(folder) == before, "copied elsewhere: the original does not move")
	check(text(other.path_join("video/affichage-et-qualite.json")).contains("video.json") and FileAccess.file_exists(other.path_join("pinceaux/pinceaux-enregistres/Tunnels/Un.json")) and not FileAccess.file_exists(other.path_join("video.json")), "one folder for each theme")
	check(Files.arrange(folder, true), "tidied in place")
	var tidy := all_in(folder)
	check(Files.PLACES.keys().all(func(name: String) -> bool: return FileAccess.file_exists(folder.path_join(Files.PLACES[name])) and not FileAccess.file_exists(folder.path_join(name))) and tidy["à moi.txt"] == "à moi", "never twice the same settings; the player's file stays")
	check(Files.arrange(folder, true) and all_in(folder) == tidy, "again: nothing changes")
	var kept := opened(folder.path_join(Files.PLACES[Files.BRUSHES]))
	check(names(kept) == ["Tunnels/Un", "Deux"] and kept.folders == ["Vide", "Tunnels"] and kept.saved == brush.saved and kept.current == brush.current and kept.chosen == 1, "the brushes are the same")
	# Retour à une ancienne version : ses noms à elle.
	put(folder.path_join("personnage/mon-dessin.png"), "à moi")
	check(Files.arrange(folder, false), "back to the names of before")
	var after := all_in(folder)
	check(before.keys().all(func(name: String) -> bool: return after.has(name) and (name == Files.BRUSHES or after[name] == before[name])), "every setting is back")
	var back := opened(folder.path_join(Files.BRUSHES))
	check(back.saved == brush.saved and back.folders == brush.folders and back.current == brush.current and back.chosen == brush.chosen, "the brushes too")
	var folders := Array(DirAccess.get_directories_at(folder))
	check(folders == ["personnage"] and after["personnage/mon-dessin.png"] == "à moi", "the empty folders go away, the one with the player's file stays: " + str(folders))
	# Illisible : laissé là, jamais remplacé.
	var broken := trial.path_join("d/parametres")
	put(broken.path_join(Files.BRUSHES), "abîmé")
	check(Files.arrange(broken, true) and text(broken.path_join(Files.BRUSHES)) == "abîmé", "unreadable brushes: left where they are")
