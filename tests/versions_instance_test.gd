extends SceneTree
# 0.1.3.5 (#445) : un launcher par instance : ses versions du jeu dans son dossier, reprises de ce PC sans téléchargement, le double-clic bloqué pour les
# anciennes (OrbMeka.jeu), la case qui les autorise, l'instance reconnue à la place du programme, sa bibliothèque, ce qui part avec elle, et la note du
# retour dans le dossier OrbMeka. Tout dans un dossier d'essai ; les « programmes » sont de petits fichiers, aucun n'est lancé.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Library = preload("res://scripts/launcher/launcher_library.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Page = preload("res://scripts/launcher/launcher_page.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Essais = preload("res://tools/essais.gd")
# Plus récente que ce programme : elle connaît sa place. OLD et OLDER : non.
# Plus récente que toutes : jamais à refaire quand le jeu change de numéro.
const NEXT := "99.0"
const OLD := "0.1.3.4"
const OLDER := "0.1.2.6"
var checks := 0
var failures := 0
var trial := ""
var trial_name := "vi%d" % OS.get_process_id()
var page: Control
var launched := []
# Là où cherche un programme qui vient de s'ouvrir, avant de savoir où il est.
var usual_root := ""

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func wait_for(done: Callable, most := 30000) -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < most:
		if done.call():
			return true
		await process_frame
	return false

func idle() -> void:
	await wait_for(func() -> bool: return not page.busy() and not page._next.is_valid())
	await process_frame

func put(path: String, words: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(words)
	file.close()

func text(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "(absent)"

# Une version « installée » : un petit programme, ses licences et sa dll.
func install(place: String, version: String, program := "OrbMeka.exe") -> void:
	put(place.path_join(version).path_join(program), "programme " + version)
	put(place.path_join(version).path_join("LICENCES.txt"), "licences " + version)
	put(place.path_join(version).path_join("orbmeka_demarrage.dll"), "dll")

func files(place: String) -> Array:
	return Array(DirAccess.get_files_at(place)) if DirAccess.dir_exists_absolute(place) else []

func note_of(path: String) -> Dictionary:
	return Instances._read(path.path_join(Instances.NOTE))

# Le bouton de la question qui porte ces mots.
func answer(words: String) -> bool:
	for button: Button in page.worlds.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and button.text == words:
			button.pressed.emit()
			return true
	return false

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var real := OS.get_environment("APPDATA")
	trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
	Instances.common = trial.path_join("a/Godot/app_userdata/OrbMeka")
	Instances.root = Instances.common.get_base_dir().path_join(Instances.FOLDER)
	usual_root = Launcher.root
	Launcher.root = Instances.common.path_join("launcher")
	Launcher.sources = Instances.sources
	DirAccess.make_dir_recursive_absolute(Launcher.root)
	OS.set_environment("APPDATA", trial.path_join("a").replace("/", "\\"))
	_check_bring()
	_check_box()
	_check_place()
	_check_moved()
	_check_library()
	_check_removed()
	_check_interrupted()
	if Launcher.supported():
		await _check_page()
		await _check_main_note()
		await _check_elsewhere()
		await _check_desk()
	else:
		print("(playing another version: Windows only)")
	Instances.choose("")
	OS.set_environment("APPDATA", real)
	Launcher.sources = Callable()
	Essais.effacer(trial_name)
	print("RESULT: %d instance versions checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# --- Ses versions du jeu ---

func _check_bring() -> void:
	install(Launcher.root, OLDER)
	install(Launcher.root, NEXT)
	var path := Instances.create("", "Test", NEXT)
	check(path == Instances.root.path_join("Test") and Instances.name_of(path) == "Test" and Instances.version_of(path) == NEXT, "a new instance: a folder with its name alone")
	check(note_of(path).launcher == float(Instances.DESK) and note_of(path).rangement == 1.0 and Instances.launcher_of(path) == 3, "it keeps the number of the desk (still under « launcher », which 0.1.3.5 reads), and of how it is laid out")
	Instances.choose(path)
	var place := path.path_join("launcher/versions")
	check(Launcher.home == Instances.versions_of(path) and Launcher.home != Launcher.root and Launcher.installed().is_empty() and Launcher.executable(OLDER).is_empty(), "its launcher only has its own versions: none yet")
	var launcher := Launcher.new()
	var asked := [0]
	var internet := func(_version: String, _path: String) -> bool:
		asked[0] += 1
		return false
	check(launcher.install_with(NEXT, internet) and asked[0] == 0, "a version already in the main game: taken from there, nothing downloaded")
	check(files(place.path_join(NEXT)) == ["LICENCES.txt", "OrbMeka.exe", "orbmeka_demarrage.dll"] and text(place.path_join(NEXT).path_join("OrbMeka.exe")) == "programme " + NEXT, "a folder for this version, with its program and what goes with it")
	check(launcher.install_with(OLDER, internet) and asked[0] == 0 and files(place.path_join(OLDER)) == ["LICENCES.txt", "OrbMeka.jeu", "orbmeka_demarrage.dll"], "an old one: its program cannot be opened with a double click")
	check(Launcher.executable(OLDER).get_file() == "OrbMeka.jeu" and Launcher.installed_size(OLDER) > 0 and Launcher.installed().size() == 2, "the launcher finds it anyway")
	check(files(Launcher.root.path_join(OLDER)) == ["LICENCES.txt", "OrbMeka.exe", "orbmeka_demarrage.dll"], "the main game keeps its own, with its usual name")
	check(Array(DirAccess.get_directories_at(place)).size() == 2 and launcher.step.is_empty() and launcher.error.is_empty(), "no draft left")
	# Enlevée d'ici, elle reste là-bas.
	check(Launcher.remove_version(OLDER) and not DirAccess.dir_exists_absolute(place.path_join(OLDER)) and text(Launcher.root.path_join(OLDER).path_join("OrbMeka.exe")) == "programme " + OLDER, "removed from the instance: still whole in the main game")
	# D'une instance vers le dossier OrbMeka : le nom habituel revient.
	install(place, "0.1.1.1", "OrbMeka.jeu")
	Instances.choose("")
	check(Launcher.home.is_empty() and Launcher.installed().size() == 2 and Launcher.executable("0.1.1.1").is_empty(), "the main game does not have the versions of an instance")
	check(Instances.versions_on_pc().has("0.1.1.1") and Instances.versions_on_pc().has(OLDER), "but knows they are on this PC")
	check(launcher.install_with("0.1.1.1", internet) and asked[0] == 0 and files(Launcher.root.path_join("0.1.1.1")).has("OrbMeka.exe"), "taken from an instance, under its usual name")
	# Nulle part : Internet, et le même nom bloqué dans une instance.
	Instances.choose(path)
	var zip := trial.path_join("jeu.zip")
	var packer := ZIPPacker.new()
	packer.open(zip)
	packer.start_file("OrbMeka.exe")
	packer.write_file("téléchargée".to_utf8_buffer())
	packer.close_file()
	packer.close()
	check(launcher.install_with("0.1.0.1", func(_version: String, to: String) -> bool: return DirAccess.copy_absolute(zip, to) == OK), "nowhere on this PC: downloaded")
	check(files(place.path_join("0.1.0.1")) == ["OrbMeka.jeu"] and text(place.path_join("0.1.0.1/OrbMeka.jeu")) == "téléchargée", "an old one is blocked too when it comes from the Internet")
	check(not launcher.install_with("0.1.0.2", internet) and asked[0] == 1 and not DirAccess.dir_exists_absolute(place.path_join("0.1.0.2")), "a download that fails: nothing left")
	# Sans lien possible (autre disque, autre système) : une vraie copie.
	var pairs := [[Launcher.root.path_join(NEXT).path_join("OrbMeka.exe"), trial.path_join("copie.exe")]]
	put(trial.path_join("copie.exe"), "avant")
	check(launcher._copy_files(pairs) and text(trial.path_join("copie.exe")) == "programme " + NEXT, "without links: a real copy")
	Launcher.remove_version("0.1.0.1")
	Launcher.remove_version("0.1.1.1")
	Instances.choose("")
	Launcher.remove_version("0.1.1.1")

# --- La case ---

func _check_box() -> void:
	var path := Instances.root.path_join("Test")
	check(not Instances.allows_old(path) and note_of(path)[Instances.OLD_KEY] == false, "old versions: not allowed at first")
	check(Instances.allow_old(path, true) and Instances.allows_old(path) and Instances.version_of(path) == NEXT, "allowed: written in instance.json, nothing else changes")
	check(Instances.allow_old(path, false) and not Instances.allows_old(path), "and back")
	var old := Instances.create("", "Vieille", OLDER)
	check(Instances.allows_old(old), "made for an old version: allowed at once")
	Instances._write(old.path_join(Instances.NOTE), {"version": OLD, "rangement": 1, "autre": 3})
	check(Instances.allows_old(old), "made by an older launcher, in an old version: allowed too")
	old = Instances.set_version(old, NEXT)
	check(Instances.allows_old(old) and Instances.version_of(old) == NEXT and note_of(old).autre == 3.0, "still allowed after a newer version; what is not known stays")
	Instances._write(old.path_join(Instances.NOTE), {"version": NEXT, "rangement": 1})
	check(not Instances.allows_old(old), "never ticked, never old: not allowed")
	check(Instances.allows_old(""), "the main game has its own warning")
	Instances._write(old.path_join(Instances.NOTE), {"version": NEXT, "rangement": 99})
	check(not Instances.allow_old(old, true) and not Instances.last_error.is_empty() and note_of(old).size() == 2, "laid out by a newer launcher: never touched")
	Instances._write(old.path_join(Instances.NOTE), {"version": OLD, "rangement": 1})
	# L'ancien nom d'un dossier, avec sa version, se lit toujours ; il s'en va au changement de version.
	var before := Instances.root.path_join("Avant - " + OLD)
	DirAccess.rename_absolute(old, before)
	check(Instances.name_of(before) == "Avant" and Instances.version_of(before) == OLD, "the old name of a folder, with its version")
	var after := Instances.set_version(before, NEXT)
	check(after == Instances.root.path_join("Avant") and Instances.version_of(after) == NEXT, "its next version takes the number away")
	# Un nom qui finit par un numéro, choisi par le joueur : il le garde.
	var named := Instances.create("", "Course - 2.0", NEXT)
	check(Instances.name_of(named) == "Course - 2.0", "a number the player wrote stays in the name")
	# instance.json abîmé, sans version dans le nom : la dernière jouée ici.
	put(named.path_join("launcher/versions-jouees.json"), JSON.stringify([OLDER, OLD]))
	put(named.path_join(Instances.NOTE), "abîmé")
	check(Instances.version_of(named) == OLD, "damaged note: the last version played there, never this program's")
	Essais._remove_folder(ProjectSettings.localize_path(named))
	Essais._remove_folder(ProjectSettings.localize_path(after))
	Instances._sweep()

# --- Un double-clic dans l'instance ---

func _check_place() -> void:
	var path := Instances.root.path_join("Test")
	var program := path.path_join("launcher/versions").path_join(NEXT).path_join("OrbMeka.exe")
	check(Instances.home_of_program(program) == path, "a program in an instance knows it")
	check(Instances.home_of_program(program.replace("/", "\\")) == path, "whatever the slashes")
	check(Instances.home_of_program(path.path_join("versions-du-jeu").path_join(NEXT).path_join("OrbMeka.exe")) == path, "where the 0.1.3.5 keeps it too")
	check(Instances.home_of_program(path.path_join(Instances.TRIED_VERSIONS).path_join(NEXT).path_join("OrbMeka.exe")) == path, "and where it was for a day")
	check(Instances.home_of_program(path.path_join("versions").path_join(NEXT).path_join("OrbMeka.exe")).is_empty(), "a folder « versions » of the player is not that place")
	# Sous Linux (l'Action GitHub), des majuscules font un autre dossier.
	if OS.has_feature("windows"):
		check(Instances.home_of_program(program.to_upper().replace("/", "\\")).to_lower() == path.to_lower(), "whatever the capitals")
	check(Instances.home_of_program(Launcher.root.path_join(NEXT).path_join("OrbMeka.exe")).is_empty(), "in the main game: no instance")
	check(Instances.home_of_program(path.path_join("OrbMeka.exe")).is_empty() and Instances.home_of_program(trial.path_join("versions-du-jeu/1.0/OrbMeka.exe")).is_empty() and Instances.home_of_program("OrbMeka.exe").is_empty(), "anywhere else: no instance")
	check(not Instances._begin_at_home(), "this very program is not in an instance")
	Instances.choose(path)
	check(Page.runs_from(NEXT, program) and Page.runs_from(NEXT, Launcher.executable(NEXT)) and not Page.runs_from(OLDER, program), "its own version is never offered for removal, opened from its folder or by the launcher")
	Instances.choose("")

# --- Venues de l'ancienne place (0.1.3.6) ---

func _check_moved() -> void:
	var path := Instances.create("", "D'avant", NEXT)
	var old := path.path_join("versions-du-jeu")
	var new := path.path_join("launcher/versions")
	install(old, "0.1.3.5")
	install(old, NEXT)
	install(old, OLDER, "OrbMeka.jeu")
	put(old.path_join("mes notes/a.txt"), "à moi")
	if OS.has_feature("windows"):
		var used := FileAccess.open(old.path_join(NEXT).path_join("OrbMeka.exe"), FileAccess.READ)
		Instances.choose(path)
		check(not DirAccess.dir_exists_absolute(new) and Launcher.home.ends_with("/versions-du-jeu") and not Launcher.home.ends_with("launcher/versions") and Launcher.installed().size() == 3, "one of them still open: they stay there this time, and all work")
		used.close()
	Instances.choose("")
	Instances.choose(path)
	check(not DirAccess.dir_exists_absolute(old) and Launcher.home.ends_with("/launcher/versions") and Launcher.installed().size() == 3, "then they are with its launcher")
	check(files(new.path_join(NEXT)).has("OrbMeka.exe") and text(new.path_join("0.1.3.5/OrbMeka.jeu")) == "programme 0.1.3.5" and files(new.path_join("0.1.3.5")).size() == 3 and files(new.path_join(OLDER)).has("OrbMeka.jeu"), "the 0.1.3.5 would not know its instance there: no double click")
	check(text(new.path_join("mes notes/a.txt")) == "à moi", "what the player put there came along")
	# Une 0.1.3.5 jouée là en remet à l'ancienne place.
	install(old, NEXT)
	install(old, OLD)
	Instances.choose("")
	check(Instances.versions_on_pc().has(OLD), "known before they move")
	Instances.choose(path)
	check(not DirAccess.dir_exists_absolute(old) and Launcher.installed().size() == 4 and text(new.path_join(NEXT).path_join("OrbMeka.exe")) == "programme " + NEXT and files(new.path_join(OLD)).has("OrbMeka.jeu"), "only the missing one comes, the other was there twice")
	install(old, OLD)
	put(old.path_join(OLD).path_join("sous-dossier/b.txt"), "à moi aussi")
	Instances.choose("")
	Instances.choose(path)
	check(text(old.path_join(OLD).path_join("sous-dossier/b.txt")) == "à moi aussi" and Launcher.home.ends_with("/launcher/versions"), "never a file of the player")
	# Une version du jeu d'avant les instances, jouée là, les télécharge directement dans launcher/ ; ses fichiers à elle restent.
	var launcher := path.path_join("launcher")
	install(launcher, "0.1.2.5")
	install(launcher, NEXT)
	put(launcher.path_join("0.1.2.4/reste.zip"), "pas fini")
	Instances.choose("")
	Instances.choose(path)
	check(files(new.path_join("0.1.2.5")).has("OrbMeka.jeu") and not DirAccess.dir_exists_absolute(launcher.path_join("0.1.2.5")) and not DirAccess.dir_exists_absolute(launcher.path_join(NEXT)) and text(new.path_join(NEXT).path_join("OrbMeka.exe")) == "programme " + NEXT, "the ones an old version put beside come too, once each")
	check(text(launcher.path_join("0.1.2.4/reste.zip")) == "pas fini", "not a folder without its program")
	if OS.has_feature("windows"):
		_check_links(path, launcher, new)
		_check_playing(path, old, new)
	Instances.choose("")
	check(Instances._remove_versions(path) and not DirAccess.dir_exists_absolute(new.path_join(NEXT)) and text(new.path_join("mes notes/a.txt")) == "à moi", "all erased with it, from both places")
	Essais._remove_folder(ProjectSettings.localize_path(path))
	Instances._sweep()

# Une version joue pendant qu'une autre fenêtre s'ouvre : Windows laisserait renommer son programme, et même l'effacer (liens physiques), mais jamais bouger son
# dossier. Un fichier tenu ouvert dedans fait pareil ici.
func _check_playing(path: String, old: String, new: String) -> void:
	var again := func() -> void:
		Instances.choose("")
		Instances.choose(path)
	install(old, "0.1.3.5")
	put(old.path_join("0.1.3.5/ma capture.png"), "à moi")
	install(path.path_join("launcher"), "0.1.2.1")
	var before := [files(old.path_join("0.1.3.5")), files(path.path_join("launcher/0.1.2.1")), files(new.path_join("0.1.3.5"))]
	var used := [FileAccess.open(old.path_join("0.1.3.5/LICENCES.txt"), FileAccess.READ), FileAccess.open(path.path_join("launcher/0.1.2.1/LICENCES.txt"), FileAccess.READ)]
	again.call()
	check(before[0].has("OrbMeka.exe") and [files(old.path_join("0.1.3.5")), files(path.path_join("launcher/0.1.2.1")), files(new.path_join("0.1.3.5"))] == before, "the ones that play keep their program, with its name")
	for file: FileAccess in used:
		file.close()
	# Une autre fenêtre range au même moment : une seule le fait.
	var other := FileAccess.open(path.path_join("launcher/versions-1.txt"), FileAccess.WRITE)
	again.call()
	check(files(old.path_join("0.1.3.5")) == before[0], "another window is doing it: not both")
	other.close()
	again.call()
	check(files(old.path_join("0.1.3.5")) == ["ma capture.png"] and files(new.path_join("0.1.3.5")) == before[2] and files(new.path_join("0.1.2.1")).has("OrbMeka.jeu"), "then they are all there once, and what the player put beside stays: %s" % [files(old.path_join("0.1.3.5"))])
	check(not files(path.path_join("launcher")).any(func(name: String) -> bool: return name.begins_with("versions-") and name.ends_with(".txt")), "nothing left behind")
	# Arrêté juste entre le déplacement et le nouveau nom.
	DirAccess.rename_absolute(new.path_join("0.1.2.1/OrbMeka.jeu"), new.path_join("0.1.2.1/OrbMeka.exe"))
	again.call()
	check(files(new.path_join("0.1.2.1")).has("OrbMeka.jeu"), "stopped halfway: finished the next time")
	# Mal nommée et en train de jouer, là où elle doit être : son programme ne bouge pas.
	DirAccess.rename_absolute(new.path_join("0.1.2.1/OrbMeka.jeu"), new.path_join("0.1.2.1/OrbMeka.exe"))
	var plays := FileAccess.open(new.path_join("0.1.2.1/LICENCES.txt"), FileAccess.READ)
	again.call()
	check(files(new.path_join("0.1.2.1")) == ["LICENCES.txt", "OrbMeka.exe", "orbmeka_demarrage.dll"], "a badly named one that plays keeps its name: %s" % [files(new.path_join("0.1.2.1"))])
	plays.close()
	again.call()
	check(files(new.path_join("0.1.2.1")).has("OrbMeka.jeu") and folders_from(new, "0.1.2.1") == ["0.1.2.1"], "and is renamed once closed")
	_check_stopped_apart(path, old, new, again)
	# Supprimée dans le launcher pendant qu'elle joue ; un vieux téléchargement pas fini ne gêne pas.
	put(new.path_join("0.1.2.1" + Launcher.DRAFT_SUFFIX).path_join("reste.zip"), "pas fini")
	var playing := FileAccess.open(new.path_join("0.1.2.1/LICENCES.txt"), FileAccess.READ)
	check(not Launcher.remove_version("0.1.2.1") and files(new.path_join("0.1.2.1")).size() == 3, "removed while it plays: refused, nothing moved")
	playing.close()
	check(Launcher.remove_version("0.1.2.1") and folders_from(new, "0.1.2.1").is_empty(), "then removed: %s" % [folders_from(new, "0.1.2.1")])

# Le programme s'arrête pendant qu'un dossier de version est écarté : ce que le joueur y a mis n'est jamais pris pour un téléchargement pas fini.
func _check_stopped_apart(path: String, old: String, new: String, again: Callable) -> void:
	var launcher := path.path_join("launcher")
	Essais._remove_folder(ProjectSettings.localize_path(old))
	install(old, "0.1.3.5")
	install(launcher, "0.1.1.9")
	install(new, "0.1.1.8", "OrbMeka.jeu")
	for folder: String in [old.path_join("0.1.3.5"), launcher.path_join("0.1.1.9"), new.path_join("0.1.1.8")]:
		put(folder.path_join("ma capture.png"), "à moi")
		check(not Instances._apart(folder).is_empty() and not DirAccess.dir_exists_absolute(folder), "stopped with « %s » apart" % folder.get_file())
	Launcher.clean_drafts(-10)
	again.call()
	Launcher.clean_drafts(-10)
	check(files(old.path_join("0.1.3.5")) == ["ma capture.png"] and folders_from(old, "") == ["0.1.3.5"], "a double: only what the player put there stays, under its name: %s" % [folders_from(old, "")])
	check(files(new.path_join("0.1.1.9")).has("ma capture.png") and files(new.path_join("0.1.1.9")).has("OrbMeka.jeu") and folders_from(launcher, "0.1.1").is_empty(), "one put beside: it comes with the others, whole: %s" % [folders_from(launcher, "0.1.1")])
	check(files(new.path_join("0.1.1.8")).size() == 4 and not folders_from(new, "").any(func(name: String) -> bool: return name.contains(Instances.APART)), "one in its place: its name is back")
	# Le même nom aux deux places, deux textes différents.
	put(old.path_join("0.1.3.5/notes.txt"), "notes du mardi")
	put(new.path_join("0.1.3.5/notes.txt"), "notes du lundi")
	put(old.path_join("0.1.3.5/LICENCES.txt"), "licences 0.1.3.5")
	again.call()
	check(text(old.path_join("0.1.3.5/notes.txt")) == "notes du mardi" and text(new.path_join("0.1.3.5/notes.txt")) == "notes du lundi" and not FileAccess.file_exists(old.path_join("0.1.3.5/LICENCES.txt")), "same name, other words: both stay; the same file goes")
	# À lui, malgré leur nom.
	for name: String in ["versions-préférées.txt", Folders.OPEN_FILE + "-notes.txt", Folders.TURN_FILE + "-idées.txt"]:
		put(launcher.path_join(name), "à moi")
	install(old, "0.1.1.7")
	again.call()
	Instances.held(path)
	Instances._others_in(launcher)
	check(["versions-préférées.txt", Folders.OPEN_FILE + "-notes.txt", Folders.TURN_FILE + "-idées.txt"].all(func(name: String) -> bool: return text(launcher.path_join(name)) == "à moi") and files(new.path_join("0.1.1.7")).has("OrbMeka.jeu"), "text files of the player beside the launcher's own: never erased")
	for name: String in ["versions-préférées.txt", Folders.OPEN_FILE + "-notes.txt", Folders.TURN_FILE + "-idées.txt"]:
		DirAccess.remove_absolute(launcher.path_join(name))
	# Tout le dossier est un raccourci vers les versions du dossier OrbMeka : leurs programmes gardent leur nom.
	var shared := Instances.create("", "Partagée", NEXT)
	install(Launcher.root, "0.1.2.0")
	DirAccess.make_dir_recursive_absolute(shared.path_join("launcher"))
	Instances._link(shared.path_join(Instances.VERSIONS), Launcher.root)
	Instances._settle_versions(shared)
	check(Instances._is_link(shared.path_join(Instances.VERSIONS)) and files(Launcher.root.path_join("0.1.2.0")).has("OrbMeka.exe"), "a link to the versions of the OrbMeka folder: they keep their names")
	DirAccess.remove_absolute(shared.path_join(Instances.VERSIONS))
	Essais._remove_folder(ProjectSettings.localize_path(shared))
	# Là où elles étaient pendant les essais de la 0.1.3.6.
	Instances.choose("")
	Essais._remove_folder(ProjectSettings.localize_path(old))
	var before := files_in(new)
	DirAccess.rename_absolute(new, path.path_join(Instances.TRIED_VERSIONS))
	var used := FileAccess.open(path.path_join(Instances.TRIED_VERSIONS).path_join("0.1.1.8/LICENCES.txt"), FileAccess.READ)
	Instances.choose(path)
	check(not DirAccess.dir_exists_absolute(new) and Launcher.home.ends_with(Instances.TRIED_VERSIONS) and files_in(path.path_join(Instances.TRIED_VERSIONS)) == before, "one of them plays: they stay where they were tried, and all work")
	used.close()
	again.call()
	check(not DirAccess.dir_exists_absolute(path.path_join(Instances.TRIED_VERSIONS)) and Launcher.home.ends_with("/" + Instances.VERSIONS) and files_in(new) == before, "then they come, all the same")

# [version/fichier…]
func files_in(place: String) -> Array:
	var result := []
	for name: String in folders_from(place, ""):
		result.append_array(files(place.path_join(name)).map(func(file: String) -> String: return name + "/" + file))
	return result

func folders_from(place: String, start: String) -> Array:
	return Array(DirAccess.get_directories_at(place)).filter(func(name: String) -> bool: return name.begins_with(start))

# Des raccourcis de dossier (liens de Windows) posés par le joueur : ranger ou supprimer ne touche jamais à ce qu'ils montrent.
func _check_links(path: String, launcher: String, new: String) -> void:
	var there := path.get_base_dir().path_join("ailleurs")
	for version: String in ["0.1.2.3", "0.1.2.2"]:
		install(there, version)
		put(there.path_join(version).path_join("sous-dossier/a.txt"), "à moi")
	var before := [files(there.path_join("0.1.2.3")), files(there.path_join("0.1.2.2"))]
	var whole := func() -> bool: return [files(there.path_join("0.1.2.3")), files(there.path_join("0.1.2.2"))] == before and text(there.path_join("0.1.2.3/sous-dossier/a.txt")) == "à moi" and text(there.path_join("0.1.2.2/sous-dossier/a.txt")) == "à moi"
	Instances._link(launcher.path_join("0.1.2.3"), there.path_join("0.1.2.3"))
	Instances._link(new.path_join("0.1.2.2"), there.path_join("0.1.2.2"))
	Instances.choose("")
	Instances.choose(path)
	check(Instances._is_link(new.path_join("0.1.2.3")) and not Instances._is_link(launcher.path_join("0.1.2.3")) and before[0].has("OrbMeka.exe") and whole.call(), "a link comes too, and the program it shows keeps its name")
	check(Launcher.remove_version("0.1.2.3") and not DirAccess.dir_exists_absolute(new.path_join("0.1.2.3")) and whole.call(), "removed from the launcher: only the link goes")
	check(Instances._remove_version_in(new.path_join("0.1.2.2")) and not DirAccess.dir_exists_absolute(new.path_join("0.1.2.2")) and whole.call(), "removed with the instance: only the link goes")
	Essais._remove_folder(ProjectSettings.localize_path(there))

# --- Sa bibliothèque ---

func _check_library() -> void:
	var path := Instances.root.path_join("Test")
	Launcher.note_played(OLDER)
	var main := Library.new()
	main.toggle_saved(OLDER)
	Instances.choose(path)
	var library := Library.new()
	check(library.saved.is_empty() and not OLDER in library.played, "an instance starts with its own library")
	library.note_played(NEXT)
	library.add_folder("À moi")
	check(FileAccess.file_exists(path.path_join("launcher/bibliotheque.json")) and Launcher.played() == [NEXT], "kept in the instance")
	Instances.choose("")
	main.reload()
	check(main.is_saved(OLDER) and main.folders.is_empty() and main.last_played(1) == [OLDER], "the main game's library did not move")

# --- Ce qui part avec elle ---

func _check_removed() -> void:
	var path := Instances.create("", "À jeter", NEXT)
	Instances.choose(path)
	Launcher.new().install_with(NEXT, func(_version: String, _path: String) -> bool: return false)
	Instances.choose("")
	var place := path.path_join("launcher/versions")
	put(place.path_join("mes notes/a.txt"), "à moi")
	put(path.path_join("mondes/Lac/monde.json"), "{}")
	# Encore ouverte : Windows refuse d'effacer son programme, et rien d'autre ne part.
	if OS.has_feature("windows"):
		var held := FileAccess.open(place.path_join(NEXT).path_join("OrbMeka.exe"), FileAccess.READ)
		check(not Instances.trash(path) and Instances.last_error.contains("autre programme") and files(place.path_join(NEXT)).size() == 3 and Instances.is_instance(path), "a version still open: nothing goes away")
		held.close()
	check(Instances._remove_versions(path) and not DirAccess.dir_exists_absolute(place.path_join(NEXT)), "its versions of the game are erased, never sent to the bin with its worlds")
	check(text(place.path_join("mes notes/a.txt")) == "à moi" and text(path.path_join("mondes/Lac/monde.json")) == "{}", "what is not a version stays")
	check(text(Launcher.root.path_join(NEXT).path_join("OrbMeka.exe")) == "programme " + NEXT, "and the main game keeps its own")
	Essais._remove_folder(ProjectSettings.localize_path(path))
	Instances._sweep()

# --- Arrêté en route ---

func _check_interrupted() -> void:
	# Le moteur enlève l'ancien fichier juste avant de poser le nouveau : arrêté entre les deux, il ne reste que celui d'à côté.
	var path := Instances.create("", "Coupée", OLD)
	var note := path.path_join(Instances.NOTE)
	var words := text(note)
	DirAccess.rename_absolute(note, note + ".tmp")
	check(Instances.is_instance(path) and Instances.version_of(path) == OLD and Instances.scan().any(func(entry: Dictionary) -> bool: return entry.path == path and not entry.folder), "instance.json cut while written: still an instance, with its version")
	check(not Instances.remove_folder(path) and Instances.is_instance(path), "never taken for a plain folder")
	check(Instances.allow_old(path, false) and FileAccess.file_exists(note) and not FileAccess.file_exists(note + ".tmp") and note_of(path).creation == JSON.parse_string(words).creation, "and whole again as soon as it is written")
	Instances.note_copying(path, true)
	check(Instances.numbers_of(path) == [Instances.LAYOUT, Instances.DESK, true], "worlds on their way: noted, so that a closed window does not hide it")
	Instances.note_copying(path, false)
	check(Instances.numbers_of(path)[2] == false, "all there: forgotten")
	# Une liste abîmée du dossier OrbMeka : ses mondes ne seraient ni comptés, ni copiés. Sous Linux, user:// ne suit pas APPDATA : la liste
	# d'essai n'y serait pas celle de ce dossier.
	if not OS.has_feature("windows"):
		return
	var list := Instances.common.path_join("mondes-versions.json")
	page = Page.new()
	var before := Instances.scan().size()
	put(list, "{ coup")
	check(not page.copies().lists_readable(Instances.index_of("")) and page.copy_everything("Tout", "", Callable()).contains("illisible") and Instances.scan().size() == before and text(list) == "{ coup", "an unreadable list: nothing is copied, nothing is created")
	DirAccess.remove_absolute(list)
	check(page.copies().lists_readable(Instances.index_of("")), "without it: readable")
	# 0.1.3.7 (#470) : un monde là, mais dans aucune liste, est dit au lieu d'être oublié.
	var lost := Instances.common.path_join("mondes/Oublié-essai")
	put(lost.path_join("monde.json"), JSON.stringify({"id": "oublie-essai", "nom": "Oublié-essai", "graine": 7}))
	if Instances.has_worlds("") and page.copies().entries(Instances.index_of(""), true).is_empty():
		check(page.copy_everything("Tout", "", Callable()).contains("Oublié-essai") and Instances.scan().size() == before, "a world in no list: said, and nothing is created for nothing")
	else:
		check("Oublié-essai" in Instances.unlisted(page.copies().entries(Instances.index_of(""), true)), "a world in no list: seen")
	Essais._remove_folder(ProjectSettings.localize_path(lost))
	page.free()

# Le fichier que tient une autre fenêtre du jeu, ouverte dans cette instance. À lâcher (null) à la fin.
func window_in(path: String, name := Folders.OPEN_FILE, number := 1) -> FileAccess:
	var file := path.path_join("launcher/%s-%d.txt" % [name, number])
	put(file, "")
	return FileAccess.open(file, FileAccess.READ)

# --- La même instance, deux programmes ---

# Les copies de sécurité, avec ce qui arrive pendant qu'elles se font.
func slow_copies(meanwhile: Callable) -> GDScript:
	var script := GDScript.new()
	script.source_code = "extends 'res://scripts/world/world_copies.gd'\nstatic var meanwhile: Callable\nstatic func protect(_index: String, _why: String) -> bool:\n\tmeanwhile.call()\n\treturn true\n"
	script.reload()
	script.meanwhile = meanwhile
	return script

func _check_elsewhere() -> void:
	var mine := Launcher.current_version()
	var path := Instances.create("", "Deux", mine)
	Instances.choose("")
	var window := [window_in(path)]
	check(not Instances.choose(path) and Instances.here.is_empty() and Instances.chosen.is_empty() and Instances.last_error.contains("autre fenêtre"), "open in another window: not entered, two programs would write the same worlds")
	check(not Instances._enter(path) and Instances.news.contains("autre fenêtre") and Instances.after == "instances" and Instances.here.is_empty() and Instances.chosen == path and not Instances.opens_here(Instances.here), "opened by a double-click: said, and no other worlds open in its place")
	Instances.news = ""
	Instances.after = ""
	window[0] = null
	check(Instances.choose(path) and Instances.here == path, "closed there: entered")
	Instances.choose("")
	# Par son lien : un programme épinglé à la barre des tâches.
	check(Instances.home_of_program(Instances.versions_of(path).path_join(mine).path_join("OrbMeka.exe")) == path, "through its link: the instance itself, not « OrbMeka »")
	# Lancée par un autre launcher pendant que ses mondes se copient : sa version ne change pas sous elle.
	_make_page()
	page._copies = slow_copies(func() -> void: window[0] = window_in(path))
	page.change_version(path, NEXT)
	await idle()
	check(window[0] != null and Instances.version_of(path) == mine, "opened during the copies: its version does not change under it")
	window[0] = null
	page.change_version(path, OLDER)
	await idle()
	check(window[0] != null and Instances.version_of(path) == mine and not Folders.unsettled(path), "nor to an older one: its worlds do not move")
	window[0] = null
	# Rien ne doit rester d'une fonction de ce test dans un script : le moteur s'arrêterait brutalement en se fermant.
	page._copies.meanwhile = Callable()
	page._copies = null
	# Lancer une version : jamais par-dessus une fenêtre ouverte, ni un rangement.
	install(path.path_join(Instances.VERSIONS), NEXT)
	page.change_version(path, NEXT)
	await idle()
	Instances.choose(path)
	page.worlds_index = Instances.index_of(path)
	launched.clear()
	window[0] = window_in(path)
	page.play_version(NEXT)
	await idle()
	check(launched.is_empty(), "already open elsewhere: nothing is launched on its worlds")
	window[0] = window_in(path, Folders.TURN_FILE)
	check(Instances.launch(NEXT) == -1 and Instances.last_error.contains("rangés par un autre"), "being arranged: not launched either")
	window[0] = null
	page.play_version(NEXT)
	await wait_for(func() -> bool: return not launched.is_empty())
	await idle()
	check(launched.size() == 1, "free again: launched")
	await _check_one_play(path)
	page.free()
	Instances.choose("")
	launched.clear()
	_check_begin(path)

# « Jouer » dans deux fenêtres au même instant : celle qui lance garde la place, jusqu'à ce que le jeu lancé y soit lui-même.
func _check_one_play(path: String) -> void:
	var file := path.path_join("launcher/%s-%d.txt" % [Folders.OPEN_FILE, OS.get_process_id()])
	var playing := [true]
	var kept := []
	page.run_version = func(_version: String) -> int:
		kept.append(FileAccess.file_exists(file))
		return 4242 if playing[0] else -1
	page.still_running = func(_pid: int) -> bool: return playing[0]
	page.play_version(NEXT)
	await wait_for(func() -> bool: return page.child != -1)
	await process_frame
	check(kept == [true] and FileAccess.file_exists(file), "launching: the place is kept for the game, no other window can launch it too")
	var window := [window_in(path)]
	# Au plus un dixième de seconde plus tard (launcher_page.gd : PLACE_MS).
	var began := Time.get_ticks_msec()
	await wait_for(func() -> bool: return not FileAccess.file_exists(file))
	check(not FileAccess.file_exists(file) and Time.get_ticks_msec() - began < 2000, "the game is in it: the place is its own")
	window[0] = null
	playing[0] = false
	await idle()
	page.play_version(NEXT)
	await wait_for(func() -> bool: return kept.size() == 2)
	await idle()
	check(kept == [true, true] and not FileAccess.file_exists(file), "closed: launched again at once; a launch that fails keeps nothing")
	# Une autre fenêtre l'a lancé pendant la question des copies, ici ou dans le dossier OrbMeka.
	for place: String in [path, ""]:
		Instances.choose(place)
		window[0] = window_in(Instances.data_of(place))
		page._copy_and_launch(NEXT, {"needed": false, "risk": []}, false)
		check(kept.size() == 2 and page.status.text.contains("autre fenêtre"), "launched in another window in the meantime: not twice, and said")
	Instances.choose(path)
	Instances.choose("")
	check(Instances.last_error.is_empty() and Instances.chosen.is_empty(), "leaving an instance never waits for that")
	window[0] = null
	page.run_version = Callable()
	page.still_running = Callable()

# Une version du jeu d'avant les instances, lancée dans celle-ci, ouvre elle-même ce programme : elle lui passe ce que le launcher lui avait donné.
func _check_begin(path: String) -> void:
	var kept := [Instances.common, Instances.root, Launcher.root]
	var app_data := OS.get_environment("APPDATA")
	for version: String in [NEXT, Launcher.current_version()]:
		Instances._note(path, {"version": version})
		OS.set_environment("APPDATA", Instances.home_of(path).replace("/", "\\"))
		OS.set_environment(Instances.GIVEN_COMMON, kept[0])
		OS.set_environment(Instances.GIVEN_INSTANCE, path)
		Instances.common = ""
		Instances.here = ""
		Launcher.root = usual_root
		Instances.begin()
		var same: bool = version == Launcher.current_version()
		check([Instances.common, Instances.root, Launcher.root] == kept and Instances.chosen == path, "launched in an instance: the common data are found")
		if same:
			check(Instances.here == path and Instances.after.is_empty(), "its version: straight into it")
		else:
			check(Instances.here.is_empty() and Instances.after == Instances.OWN and ProjectSettings.globalize_path("user://parametres/a").trim_suffix("/parametres/a") == Instances.common, "opened by an older version of the game that still plays there: its worlds are not touched, and it asks")
		Instances.after = ""
		Instances.choose("")
	# Le launcher qui l'a lancé y est encore (0.1.3.4, 0.1.3.5), ou lui garde la place : il entre. Une deuxième fenêtre y est : ses mondes ne s'ouvrent pas
	# deux fois.
	var windows := []
	for number: int in [1, 2]:
		windows.append(window_in(path, Folders.OPEN_FILE, number))
		OS.set_environment("APPDATA", Instances.home_of(path).replace("/", "\\"))
		OS.set_environment(Instances.GIVEN_COMMON, kept[0])
		OS.set_environment(Instances.GIVEN_INSTANCE, path)
		Instances.common = ""
		Instances.here = ""
		Launcher.root = usual_root
		Instances.begin()
		if windows.size() == 1:
			check(Instances.here == path and Instances.after.is_empty() and Instances.news.is_empty(), "only the launcher that opened it is there: straight into it")
		else:
			check(Instances.here.is_empty() and Instances.chosen == path and Instances.after == "instances" and Instances.news.contains("autre fenêtre"), "another window is there too: its worlds do not open twice, and it is said")
		Instances.after = ""
		Instances.news = ""
		Instances.choose("")
	windows.clear()
	OS.set_environment("APPDATA", app_data)

# --- Le jeu s'ouvre : l'instance choisie est passée à sa version dans une autre fenêtre. Depuis la 0.1.3.9 (#237), sans panneaux : il dit seulement pourquoi il attend ---

func _check_desk() -> void:
	var path := Instances.create("", "Bureau", NEXT)
	Instances.choose(path)
	var desk: Node = load("res://scenes/start.tscn").instantiate()
	desk.online = false
	root.add_child(desk)
	await process_frame
	check(Instances.chosen == path and Instances.here.is_empty(), "in another version: this program still reads the main game")
	Instances._note(path, {"version": Launcher.current_version()})
	var window := window_in(path)
	desk.choose("play")
	var words := "" if desk.phrase == null or not desk.phrase.visible else " ".join(desk.phrase.find_children("*", "RichTextLabel", true, false).map(func(label: RichTextLabel) -> String: return label.text))
	check(words.contains("autre fenêtre") and desk.wanted.is_empty() and Instances.here.is_empty(), "changed and still open in another window: the main game's worlds do not open in its place, and it is said: " + words)
	window = null
	desk.choose("play")
	check(Instances.here == path and Instances.after == "play" and desk.wanted.is_empty(), "closed there: this program enters it first, then plays")
	# Sans ouvrir le jeu : l'écran refait reste sur le bureau.
	Instances.after = ""
	await process_frame
	await process_frame
	for node in root.get_children():
		if node.name.begins_with("StartScreen"):
			# Les menus se lisent sur un autre fil : attendus, comme quand le jeu se ferme.
			node._finish_reading()
			node.free()
	Instances.choose("")

# --- La page ---

func _make_page() -> void:
	page = Page.new()
	page.online = false
	page.run_version = func(version: String) -> int:
		launched.append([version, Instances.chosen, Launcher.executable(version).get_file()])
		return 4242
	page.still_running = func(_pid: int) -> bool: return false
	page.note_open = func(_note: String) -> bool: return false
	# La question du panneau d'attention (0.1.3.6) : dans launcher_panneaux_test.gd.
	page._told = {NEXT: true, "0.1.3.3": true}
	page.worlds_index = Instances.index_of(Instances.chosen)
	# Ce que fait l'écran de départ quand une instance est choisie (sans refaire l'écran).
	page.instance_chosen.connect(func(_moved: bool, then: String) -> void:
		page.worlds_index = Instances.index_of(Instances.chosen)
		page.change_place()
		if then == "play":
			page.open(false, Instances.version_of(Instances.chosen))
		else:
			page.open())
	root.add_child(page)

func _check_page() -> void:
	var path := Instances.root.path_join("Test")
	Instances.choose(path)
	Launcher.remove_version(NEXT)
	Instances.choose("")
	_make_page()
	page.open()
	await idle()
	check(page.latest_button.text.begins_with("Jouer — " + Instances.main_version()) and Launcher.older(Instances.main_version(), Instances.MINE_SINCE), "the big button of the old versions: the last one that opens these worlds")
	check(page.title_text.text == "Launcher des anciennes versions du jeu" and not page.old_box.visible, "the main game's launcher: its name, no box")
	page.choose_instance(path, "launcher")
	await idle()
	check(not page.old_box.visible, "the box is not in « Jouer »")
	page.show_tab("add")
	check(page.title_text.text == "Launcher de « Test »" and page.old_box.visible and not page.old_box.button_pressed, "an instance's launcher: its name, and the box, not ticked")
	check(FileAccess.file_exists(path.path_join("launcher/versions").path_join(NEXT).path_join("OrbMeka.exe")), "its version, already on this PC, is put in its folder without asking")
	page.show_tab("play")
	check(page.last_played()[0] == NEXT, "its version is among the ones played")
	check(NEXT != page.latest_version() and page.latest_button.text.begins_with("Jouer — " + NEXT), "an instance's big button: its own version, never another one in a single click")
	# Une ancienne, sans la case.
	page.play_version(OLDER)
	check(page.worlds.visible and page.worlds.title.text.contains("peut abîmer les mondes") and launched.is_empty() and not page.busy(), "an old version: asked before anything")
	var big: Array = page.worlds.rows.find_children("*", "Button", true, false).map(func(button: Button) -> String: return button.text)
	var small: Array = page.worlds.buttons.get_children().map(func(button: Button) -> String: return button.text)
	check(big == ["D'accord, créer une instance à part"] and small == ["Non, je veux rester dans cette instance", "Annuler"], "one big safe button, a small one to stay, and cancel: " + str([big, small]))
	answer("Annuler")
	check(not page.worlds.visible and not Instances.allows_old(path) and not page.busy(), "cancelled: nothing changes")
	page.download_version(OLDER)
	check(page.worlds.visible and Launcher.executable(OLDER).is_empty(), "adding it without playing: asked too")
	answer("Annuler")
	# À part : la question d'une nouvelle instance, avec les mondes de celle-ci d'abord.
	page.play_version(OLDER)
	answer("D'accord, créer une instance à part")
	check(page.worlds.visible and page.worlds.title.text.contains(OLDER) and not Instances.allows_old(path), "apart: a new instance for it; the box here stays as it was")
	page.worlds.close()
	# On reste : la case se coche, la version arrive et se lance.
	page.play_version(OLDER)
	answer("Non, je veux rester dans cette instance")
	await wait_for(func() -> bool: return not launched.is_empty())
	await idle()
	check(launched == [[OLDER, path, "OrbMeka.jeu"]] and Instances.allows_old(path) and Instances.version_of(path) == OLDER, "staying: ticked, added from this PC, and played here: " + str(launched))
	check(page.old_box.button_pressed, "the box shows it")
	check(page.latest_button.text.begins_with("Jouer — " + Instances.version_of(path)) and page.latest_button.text.contains(OLDER), "the big button follows the last version played")
	# Une autre version de la même instance : sans question, et c'est la dernière jouée.
	page.play_version(NEXT)
	await wait_for(func() -> bool: return launched.size() == 2)
	await idle()
	check(launched.size() == 2 and launched[1] == [NEXT, path, "OrbMeka.exe"] and not page.worlds.visible and Instances.version_of(path) == NEXT, "another of its versions: played without a question, and remembered")
	check(Instances.chosen == path and path == Instances.root.path_join("Test"), "the instance keeps its folder")
	# La case décochée : demandé à nouveau. Cochée à la main : l'écran prévient d'abord.
	page.tick_old(false)
	check(not Instances.allows_old(path), "unticked")
	page.tick_old(true)
	check(page.worlds.visible and not Instances.allows_old(path) and not page.old_box.button_pressed, "ticking it warns first")
	answer("Non, je veux rester dans cette instance")
	check(Instances.allows_old(path) and page.old_box.button_pressed and not page.busy(), "then it is ticked, and nothing is played")
	page.tick_old(false)
	page.tick_old(true)
	answer("D'accord, créer une instance à part")
	check(page.picking.has("here") and page.pick_text.visible and not page.old_box.visible, "apart, no version yet: chosen here")
	check(page.stop_pick() and page.picking.is_empty() and page.old_box.visible and not page.stop_pick(), "back: still in this launcher")
	# Encore ouverte ailleurs : aucune autre version n'entre dans ses mondes.
	page.note_open = func(_note: String) -> bool: return true
	put(path.path_join("launcher").path_join(Page.PLAYING_FILE), JSON.stringify({"programme": 77, "lignes": {}, "version": NEXT}))
	page.play_version(Launcher.current_version())
	await idle()
	check(launched.size() == 2 and Instances.version_of(path) == NEXT, "one version at a time in an instance")
	DirAccess.remove_absolute(path.path_join("launcher").path_join(Page.PLAYING_FILE))
	page.note_open = func(_note: String) -> bool: return false
	# Le double-clic d'une autre version que la dernière jouée : demandé.
	page.ask_own_version()
	check(page.worlds.visible and page.worlds.title.text.contains(Launcher.current_version()) and page.worlds.text.text.contains(NEXT), "opened from its folder in another version: asked which one")
	var desk := [0]
	page.desk_wanted.connect(func() -> void: desk[0] += 1)
	answer("Rester dans la " + NEXT)
	check(desk[0] == 1 and Instances.version_of(path) == NEXT, "staying in the last one: back to the desk")
	page.free()
	launched.clear()

# --- Dans le dossier OrbMeka : la note du retour ne bloque plus les versions qui la lisent (0.1.3.2 et plus) ---

func _check_main_note() -> void:
	Instances.choose("")
	install(Launcher.root, "0.1.3.3")
	Catalog.new(Instances.common.path_join("worlds.json")).create_world("Lac", "12")
	_make_page()
	page.open()
	await idle()
	var back := Launcher.root.path_join(Page.RETURN_FILE)
	var playing := Launcher.root.path_join(Page.MAIN_PLAYING_FILE)
	var open := [true]
	page.still_running = func(_pid: int) -> bool: return open[0]
	page.note_open = func(note: String) -> bool: return open[0] and int(Folders.read(note).get("programme", 0)) == 4242
	page.play_version("0.1.3.3")
	await wait_for(func() -> bool: return page.child != -1)
	check(page.child == 4242 and not FileAccess.file_exists(back) and int(Folders.read(playing).get("programme", 0)) == 4242 and Folders.read(playing).get("lignes", {}).size() == 1, "0.1.3.3 in the main game: it finds no note about itself, the launcher keeps its own")
	check(page.worlds_taken(), "and this launcher still knows it is open")
	open[0] = false
	await wait_for(func() -> bool: return page.child == -1)
	await idle()
	check(not FileAccess.file_exists(playing) and not page.worlds_taken(), "closed: read, and gone")
	# Fermée après en avoir ouvert une autre avec son propre launcher, qui joue encore : rien n'est relu sous elle.
	open[0] = true
	page.play_version("0.1.3.3")
	await wait_for(func() -> bool: return page.child != -1)
	Folders.write(back, {"version": "0.1.3.2", "programme": 5151, "lignes": {}, "mondes": {}, "choix": []})
	var other := [true]
	page.note_open = func(note: String) -> bool: return other[0] and int(Folders.read(note).get("programme", 0)) == 5151
	open[0] = false
	await wait_for(func() -> bool: return page.child == -1)
	await idle()
	check(FileAccess.file_exists(playing) and FileAccess.file_exists(back) and page.worlds_taken(), "closed, but the one it opened still plays: nothing is read, the worlds stay taken")
	other[0] = false
	page.read_worlds_quietly()
	await idle()
	check(not FileAccess.file_exists(playing) and not page.worlds_taken(), "that one closed too: read")
	page.note_open = func(note: String) -> bool: return open[0] and int(Folders.read(note).get("programme", 0)) == 4242
	# Une version qui ne lit pas cette note : son nom habituel, pour les launchers d'avant.
	open[0] = true
	page.play_version(OLDER)
	await wait_for(func() -> bool: return page.child != -1)
	check(page.child == 4242 and FileAccess.file_exists(back) and not FileAccess.file_exists(playing), "an older one: the usual note, that every launcher knows")
	open[0] = false
	await wait_for(func() -> bool: return page.child == -1)
	await idle()
	# Écrite par le launcher qui a ouvert ce programme-ci.
	Folders.write(playing, {"version": NEXT, "programme": OS.get_process_id(), "lignes": {"x": {"id": "x"}}, "mondes": {}, "choix": []})
	page.note_open = func(_note: String) -> bool: return true
	check(not page.worlds_taken() and not page._still_playing(Launcher.root), "a note about this very program does not block it")
	page._bring_note_back()
	check(FileAccess.file_exists(playing), "and stays for the launcher that wrote it")
	DirAccess.remove_absolute(playing)
	page.free()
