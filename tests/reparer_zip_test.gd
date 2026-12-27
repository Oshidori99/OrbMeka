extends "res://tests/reparer_ailleurs_test.gd"
# 0.1.3.8 (#482) : « Réparer » un zip, et la copie réparée posée à part, à côté de l'original (repair_elsewhere.gd : bring_apart). L'original, dossier ou zip, ne change
# jamais, pas même une date ; à part, tout garde sa version du jeu et sa façon de ranger ; arrêté, tué ou sans place n'importe où, rien n'est à moitié fait.
# Mêmes données que reparer_ailleurs_test.gd. Une partie seulement : … -- _zips _bad_zips
const ZipFiles = preload("res://scripts/launcher/zip_files.gd")

# « Clé USB » : là où sont les originaux.
var key := ""

# La réparation à part est dans un autre programme (reparer_a_part_test.gd) : les deux tournent ensemble.
func _parts() -> Array:
	return [_told, _zips, _hand_zips, _bad_zips, _zip_stopped]

func _run() -> void:
	if not OS.has_feature("windows"):
		print("(réservé à Windows)\nRESULT: 0 repair zip checks, 0 failures")
		quit()
		return
	trial_name = "rz%d" % OS.get_process_id()
	var real := OS.get_environment("APPDATA")
	var real_root := Launcher.root
	trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
	Backup.calm = 0.0
	Repair.running = func() -> Dictionary: return {}
	Elsewhere.ready()
	_build()
	var parts := _parts()
	var wanted := OS.get_cmdline_user_args()
	for part: Callable in parts.filter(func(each: Callable) -> bool: return wanted.is_empty() or each.get_method() in wanted):
		var start := Time.get_ticks_msec()
		here = "ici%d" % parts.find(part)
		key = trial.path_join("k%d" % parts.find(part))
		_point_at(here)
		part.call()
		Backup.at_step = Callable()
		Backup.free_space = Callable()
		Elsewhere.other_disk = Callable()
		Elsewhere.stopping = false
		check(Elsewhere._opened.is_empty() and not Backup._turn.try_lock() == false, "%s: nothing stays open" % part.get_method())
		Backup._turn.unlock()
		# Au fur et à mesure : tout relire, à la partie d'après, reste court.
		for place: String in [key, trial.path_join(here)]:
			if inside(place):
				_erase(place)
		print("  (%s : %.1f s)" % [part.get_method(), (Time.get_ticks_msec() - start) / 1000.0])
	Repair.running = Callable()
	Backup.calm = 2.0
	Instances.common = ""
	Instances.root = ""
	OS.set_environment("APPDATA", real)
	Launcher.root = real_root
	Essais.effacer(trial_name)
	check(not DirAccess.dir_exists_absolute(trial), "nothing of this test is left")
	print("RESULT: %d repair zip checks, %d failures" % [checks, failures])
	quit(mini(failures, 100))

# --- Outils ---

func apart(folder: String, parent := "") -> Dictionary:
	return Elsewhere.bring_apart(folder, parent)

# Ce qui se reprend d'un dossier OrbMeka ou d'une instance : ni versions du jeu, ni liens, ni ce qui se refait.
func kept_in(folder: String) -> Dictionary:
	var result := seen(folder)
	for name: String in result.keys():
		var parts := name.split("/")
		if parts[0] in ["cache", "logs", "shader_cache", "vulkan"] or (parts[0] == "launcher" and parts.size() > 1 and (parts[1] in ["0.1.2.6", "liens"])) or name.ends_with("@"):
			result.erase(name)
	return result

# Aucun brouillon, ni ici ni là-bas, et rien dans le jeu.
func clean() -> bool:
	return there().is_empty() and Folders.names_in(Instances.common.path_join("launcher/liens")).is_empty() and not Folders.names_in(key).any(func(name: String) -> bool: return name.begins_with("."))

func place_of(folder: String, name: String) -> String:
	return Versions.worlds_in(folder).filter(func(world: Dictionary) -> bool: return world.name == name)[0].path

# Les brouillons laissés par un programme tué : vieillis tous ensemble (seul compte ce qui est juste dedans), puis enlevés.
func sweep() -> void:
	var old := int(Time.get_unix_time_from_system()) - 3600
	var dates := PackedStringArray()
	for home: String in [Instances.root, key]:
		for name: String in Folders.names_in(home):
			var draft := home.path_join(name)
			if name.begins_with(".") and inside(draft):
				for each: String in Folders.names_in(draft) + Folders.names_in(draft, true):
					dates.append("%d\t%s" % [old, draft.path_join(each)])
				dates.append("%d\t%s" % [old, draft])
	ZipFiles.put_dates(trial, dates)
	Elsewhere.clean_drafts()
	Instances._sweep()

func pack(from: String, zip: String) -> void:
	if inside(zip):
		DirAccess.make_dir_recursive_absolute(zip.get_base_dir())
		var wrong := ZipFiles.pack(from, zip)
		if not wrong.is_empty():
			check(false, "packed: " + wrong)

func print_of(file: String) -> String:
	return "%s %d" % [FileAccess.get_md5(file), FileAccess.get_modified_time(file)]

# --- À part ---

func _apart() -> void:
	copy(far, key.path_join("OrbMeka"))
	copy(far_old, key.path_join("Vieille"))
	copy(far_tidy, key.path_join("Dossiers"))
	copy(Versions.worlds_in(far)[0].path, key.path_join("Mon lac à moi"))
	grow_old(key)
	var before := seen(key)
	for name: String in ["OrbMeka", "Vieille", "Dossiers", "Mon lac à moi"]:
		var told := []
		var result := Elsewhere.bring_apart(key.path_join(name), "", func(part: float, _words: String) -> void: told.append(part))
		check(result.made == [key.path_join(name + " (réparé)")] and result.worlds == (1 if name == "Mon lac à moi" else 4) and result.left.is_empty() and result.fixed.is_empty(), "« %s »: beside it, under its name %s %s %s" % [name, Elsewhere.last_error, result.left, result.fixed])
		if result.made.is_empty():
			continue
		var same := kept_in(key.path_join(name))
		var got := seen(result.made[0])
		check(got == same, "« %s »: the same files, dates and arrangement, nothing more: %s" % [name, _apart_from(same, got)])
		check(told[0] == 0.0 and told[-1] == 1.0 and range(1, told.size()).all(func(at: int) -> bool: return told[at] >= told[at - 1]), "the progress only goes up")
	check(clean(), "nothing in the game, no draft left: %s" % [there()])
	check(_only(before) == before, "the originals did not change, not even a date")
	check(apart(key.path_join("Vieille")).made == [key.path_join("Vieille (réparé) (2)")], "once more: beside, never over it")
	check(Elsewhere.examine(key.path_join("OrbMeka (réparé)")).kind == "data", "an OrbMeka folder is still one")

# Ce qui était déjà là, tel qu'il est maintenant.
func _only(before: Dictionary) -> Dictionary:
	var now_there := seen(key)
	var result := {}
	for name: String in before:
		result[name] = now_there.get(name)
	return result

func _apart_from(a: Dictionary, b: Dictionary) -> Array:
	return (a.keys() + b.keys()).filter(func(name: String) -> bool: return a.get(name) != b.get(name)).slice(0, 6).map(func(name: String) -> String: return "%s: %s / %s" % [name, a.get(name), b.get(name)])

func _apart_several() -> void:
	# Tout ce que l'autre PC avait, copié à la main ; et une instance dans une autre.
	copy(far, key.path_join("Vieux PC/OrbMeka"))
	copy(far_old, key.path_join("Vieux PC/OrbMeka-bureau/instances/Vieille"))
	copy(far_tidy, key.path_join("Vieux PC/OrbMeka-bureau/instances/Copains/Dossiers"))
	copy(far_old, key.path_join("Vieux PC/OrbMeka-bureau/instances/Copains/Dossiers/Perdue"))
	put(key.path_join("Vieux PC/OrbMeka-bureau/parametres/bureau.json"), "{}")
	var before := seen(key)
	var result := apart(key.path_join("Vieux PC"))
	var made := key.path_join("Vieux PC (réparé)")
	check(result.made == [made] and result.worlds == 12, "three parts, one folder %s %s" % [Elsewhere.last_error, result.left])
	check(Folders.names_in(made) == ["OrbMeka", "OrbMeka-bureau"] and seen(made.path_join("OrbMeka")) == kept_in(key.path_join("Vieux PC/OrbMeka")) and seen(made.path_join("OrbMeka-bureau/instances/Vieille")) == kept_in(key.path_join("Vieux PC/OrbMeka-bureau/instances/Vieille")), "with their names, each as it was")
	check(result.left.any(func(line: String) -> bool: return "Perdue" in line) and Elsewhere.DESK_LEFT in result.left, "what is not taken is said: %s" % [result.left])
	check(not FileAccess.file_exists(made.path_join("OrbMeka/instance.json")), "the OrbMeka folder did not become an instance")
	# Une instance dans une autre, prise dans le jeu : dite aussi, jamais perdue sans un mot.
	result = bring(key.path_join("Vieux PC/OrbMeka-bureau/instances/Copains/Dossiers"))
	check(result.made.size() == 1 and result.left.any(func(line: String) -> bool: return "Perdue" in line), "in the game too: %s" % [result.left])
	# Un dossier de plus autour, comme l'Explorateur en fait en ouvrant un zip.
	copy(key.path_join("Vieux PC/OrbMeka"), key.path_join("Copie/Copie/OrbMeka"))
	copy(far_old, key.path_join("Copie/Copie/instances/Vieille"))
	put(key.path_join("Copie/desktop.ini"), "")
	var found := Elsewhere.examine(key.path_join("Copie"))
	check(found.kind == "backup" and found.worlds == 8, "a folder too many around, and no note: both parts are seen %s" % [found])
	result = apart(key.path_join("Copie"))
	check(result.made == [key.path_join("Copie (réparé)")] and result.worlds == 8 and Folders.names_in(result.made[0]) == ["OrbMeka", "instances"], "without the folder too many %s %s" % [Elsewhere.last_error, Folders.names_in(key.path_join("Copie (réparé)"))])
	copy(far_old, key.path_join("Clé/Vieille"))
	result = apart(key.path_join("Clé"))
	check(result.made == [key.path_join("Clé (réparé)")] and Folders.names_in(result.made[0]) == ["Vieille"] and result.worlds == 4, "another name inside: it stays")
	check(_only(before) == before, "the originals did not change")

# Une sauvegarde complète de là-bas, faite une seule fois.
func whole_backup() -> String:
	var place := trial.path_join("w/tout")
	if not DirAccess.dir_exists_absolute(place):
		_point_at("là-bas")
		put(Instances.bureau().path_join("applications/launcher/essai.json"), "{\"a\": 1}")
		var saved := Backup.make()
		copy(saved, place)
		if inside(saved):
			_erase(saved)
		remove(Instances.bureau().path_join("applications/launcher/essai.json"))
		_point_at(here)
	return place

func _apart_backup() -> void:
	copy(whole_backup(), key.path_join("Sauvegarde"))
	put(key.path_join("Sauvegarde/a-retrouver/2026-12-25/essai.txt"), "retrouvé")
	var aside: Dictionary = Folders.read(key.path_join("Sauvegarde").path_join(Backup.NOTE)).get("adresses_longues", {})
	var before := seen(key)
	var result := apart(key.path_join("Sauvegarde"))
	var made := key.path_join("Sauvegarde (réparé)")
	check(result.made == [made] and result.worlds == 12 and result.left.is_empty(), "a complete backup: %s %s" % [Elsewhere.last_error, result.left])
	check(Folders.names_in(made) == ["OrbMeka", "a-retrouver", "bureau", "instances"], "all its parts: %s, long addresses back in place: %d" % [Folders.names_in(made), aside.size()])
	check(seen(made.path_join("bureau")) == seen(key.path_join("Sauvegarde/bureau")) and seen(made.path_join("a-retrouver")) == seen(key.path_join("Sauvegarde/a-retrouver")), "the settings of the desk too, as they were")
	check(worlds(made.path_join("OrbMeka")) == worlds(far) and worlds(made.path_join("instances/Vieille")) == worlds(far_old) and worlds(made.path_join("instances/Dossiers")) == worlds(far_tidy), "every world")
	check(copies(made) == copies(key.path_join("Sauvegarde")), "every safety copy: %d" % copies(made))
	check(Folders.read(made.path_join(Backup.NOTE)).adresses_longues.is_empty() and seen(key.path_join("Sauvegarde")) == _part(before, "Sauvegarde"), "its note is true, and the original did not change")
	var again := Elsewhere.examine(made)
	check(again.kind == "backup" and again.worlds == 12 and again.parts.size() == 3, "« Réparer » can still take it %s" % Elsewhere.last_error)

func _part(files: Dictionary, name: String) -> Dictionary:
	var result := {}
	for file: String in files:
		if file.begins_with(name + "/") and file != name + "/":
			result[file.trim_prefix(name + "/")] = files[file]
	return result

func _apart_broken() -> void:
	var folder := key.path_join("OrbMeka")
	copy(far, folder)
	var places := {}
	for world: Dictionary in Versions.worlds_in(folder):
		places[world.name] = world.path
	put(folder.path_join("mondes-securises.json"), "{\"version\": 1, \"wor")
	put(places["P Un"].path_join("monde.json"), "")
	put(places["P Deux"].path_join("zones/zone_0_0_0.bin"), "abîmé, sans copie")
	copy(far_tidy, key.path_join("Sans fiche"))
	remove(key.path_join("Sans fiche/instance.json"))
	copy(far_tidy, key.path_join("Coupée"))
	put(key.path_join("Coupée/instance.json"), "{\"vers")
	copy(place_of(far, "P Un"), key.path_join("Seul"))
	# Coupée : son numéro se lit encore, sa copie dit le reste.
	var id := str(Folders.read(key.path_join("Seul/monde.json")).id)
	put(key.path_join("Seul/monde.json"), "{\"id\": \"%s\", \"nom\": \"P U" % id)
	grow_old(key)
	var before := seen(key)
	var expected := worlds(far)
	var result := apart(folder)
	var made := key.path_join("OrbMeka (réparé)")
	check(result.made == [made] and result.fixed.size() >= 2 and result.left.any(func(line: String) -> bool: return "P Deux" in line), "damaged: repaired, and what could not is said %s: %s" % [Elsewhere.last_error, result.left])
	var got := worlds(made)
	check(got.size() == 4 and ["P Un", "P Trois", "P Quatre"].all(func(name: String) -> bool: return got.get(name) == expected[name]), "the worlds are back")
	check(["worlds.json", "mondes-securises.json", "mondes-versions.json"].all(func(name: String) -> bool: return FileAccess.file_exists(made.path_join(name))) and not FileAccess.file_exists(made.path_join("instance.json")) and not DirAccess.dir_exists_absolute(made.path_join("copie-des-mondes")), "still with its lists, as the versions of then read them")
	var catalog: RefCounted = Shelves.open(made.path_join("worlds.json"))
	check(catalog.load_error.is_empty() and not catalog.worlds.is_empty(), "the game reads them")
	result = apart(key.path_join("Sans fiche"))
	check(result.made.size() == 1 and worlds(result.made[0]) == worlds(far_tidy) and Launcher.valid_version(str(Folders.read(result.made[0].path_join("instance.json")).get("version", ""))), "no note: made again %s %s" % [Elsewhere.last_error, result.left])
	result = apart(key.path_join("Coupée"))
	check(result.made.size() == 1 and worlds(result.made[0]) == worlds(far_tidy) and Launcher.valid_version(str(Folders.read(result.made[0].path_join("instance.json")).get("version", ""))), "a cut one too %s %s" % [Elsewhere.last_error, result.left])
	result = apart(key.path_join("Seul"))
	check(result.made == [key.path_join("Seul (réparé)")] and worlds(result.made[0]).values() == [expected["P Un"]] and copies(result.made[0]) == copies(key.path_join("Seul")), "a world alone: %s %s %s" % [Elsewhere.last_error, result.left, worlds(result.made[0]).keys()])
	check(_only(before) == before and clean(), "the originals did not change")

# --- Où ---

func _places() -> void:
	copy(far_old, key.path_join("Vieille"))
	DirAccess.make_dir_recursive_absolute(key.path_join("Ailleurs"))
	Instances._link(key.path_join("Vers OrbMeka"), Instances.common.get_base_dir())
	Instances._link(key.path_join("Vers elle"), key.path_join("Vieille"))
	var deep := key.path_join("profond")
	while Folders.wide(deep) < 215:
		deep = deep.path_join("Un dossier")
	DirAccess.make_dir_recursive_absolute(deep)
	var mine := Instances.create("", "Ici", now, Instances.FRESH)
	_fill(Instances.index_of(mine), "I")
	var before := seen(trial)
	var cases := {Instances.root: Elsewhere.OURS, Instances.common.get_base_dir().to_upper(): Elsewhere.OURS, key.path_join("Vers OrbMeka"): Elsewhere.OURS, key.path_join("Vieille"): Elsewhere.IN_IT, key.path_join("Vieille/mondes"): Elsewhere.IN_IT,
		key.path_join("Vers elle"): Elsewhere.IN_IT, key.path_join("Partie"): Elsewhere.GONE, "Z:/Nulle part": Elsewhere.GONE, "res://scripts": Elsewhere.GONE, deep: Elsewhere.TOO_FAR}
	for parent: String in cases:
		var result := apart(key.path_join("Vieille"), parent)
		check(result.made.is_empty() and Elsewhere.last_error == cases[parent], "« %s »: refused, « %s »" % [parent.trim_prefix(trial), Elsewhere.last_error])
	check(apart(mine).made.is_empty() and Elsewhere.last_error == Elsewhere.OURS, "beside an instance of this PC: refused, « %s »" % Elsewhere.last_error)
	check(seen(trial) == before, "nothing was written anywhere")
	check(apart(mine, key.path_join("Ailleurs")).made == [key.path_join("Ailleurs/Ici (réparé)")] and worlds(key.path_join("Ailleurs/Ici (réparé)")) == worlds(mine), "but elsewhere: yes %s" % Elsewhere.last_error)
	put(key.path_join("Vieille (réparé)"), "un fichier de ce nom")
	check(Elsewhere.apart(key.path_join("Vieille")).path == key.path_join("Vieille (réparé) (2)") and apart(key.path_join("Vieille")).made == [key.path_join("Vieille (réparé) (2)")] and FileAccess.get_file_as_string(key.path_join("Vieille (réparé)")) == "un fichier de ce nom", "a file has this name: never over it")
	check(Elsewhere.apart("D:/Sauvegarde").path == "D:/Sauvegarde (réparé)" and Elsewhere.apart("D:\\Jeux\\nul").path.get_file() == "nul (réparé)", "at the root of a disk")
	# Windows n'y laisse pas écrire.
	var closed := key.path_join("Fermé")
	DirAccess.make_dir_recursive_absolute(closed)
	OS.execute("icacls.exe", [closed.replace("/", "\\"), "/deny", "*S-1-1-0:(WD,AD)"])
	check(apart(key.path_join("Vieille"), closed).made.is_empty() and Elsewhere.last_error == Elsewhere.CLOSED_THERE and Folders.names_in(closed).is_empty(), "a closed folder: said, nothing there (« %s »)" % Elsewhere.last_error)
	OS.execute("icacls.exe", [closed.replace("/", "\\"), "/remove:d", "*S-1-1-0"])
	remove(key.path_join("Vers OrbMeka"))
	remove(key.path_join("Vers elle"))

# --- Sur un autre disque ---

func _other_disk() -> void:
	copy(far, key.path_join("Tout/OrbMeka"))
	copy(far_old, key.path_join("Tout/instances/Vieille"))
	put(key.path_join("Tout/sauvegarde.json"), "{\"adresses_longues\": {}, \"version\": \"%s\"}" % now)
	put(key.path_join("Tout/LISEZ-MOI.txt"), "lis-moi")
	copy(place_of(far, "P Trois"), key.path_join("Lac"))
	grow_old(key)
	var before := seen(key)
	Elsewhere.other_disk = func() -> bool: return true
	var result := apart(key.path_join("Tout"))
	var made := key.path_join("Tout (réparé)")
	check(result.made == [made] and seen(made.path_join("OrbMeka")) == kept_in(key.path_join("Tout/OrbMeka")) and seen(made.path_join("instances/Vieille")) == kept_in(key.path_join("Tout/instances/Vieille")), "another disk: the same files, and their dates %s %s" % [Elsewhere.last_error, _apart_from(kept_in(key.path_join("Tout/OrbMeka")), seen(made.path_join("OrbMeka")))])
	check(FileAccess.get_file_as_string(made.path_join("LISEZ-MOI.txt")) == "lis-moi" and FileAccess.file_exists(made.path_join("sauvegarde.json")) and clean(), "with its texts, and no draft left")
	_erase(made)
	made = key.path_join("Lac (réparé)")
	# Arrêté, tué.
	for step: String in ["away", "carried"]:
		Backup.at_step = func(name: String, _path: String) -> bool:
			Elsewhere.stopping = Elsewhere.stopping or name == step
			return false
		check(apart(key.path_join("Lac")).made.is_empty() and Elsewhere.last_error == Elsewhere.STOPPED and clean() and seen(key) == before, "stopped at « %s »: nothing is left (« %s »)" % [step, Elsewhere.last_error])
		Elsewhere.stopping = false
	for step: String in ["away", "carried"]:
		Backup.at_step = func(name: String, _path: String) -> bool: return name == step
		check(apart(key.path_join("Lac")).made.is_empty() and not DirAccess.dir_exists_absolute(made) and _only(before) == before, "killed at « %s »: nothing that looks finished" % step)
	Backup.at_step = Callable()
	check(Folders.names_in(key).filter(func(name: String) -> bool: return name.begins_with(".")).size() == 2, "both drafts stay there")
	sweep()
	check(apart(key.path_join("Lac")).made == [made] and clean() and _only(before) == before, "the next one cleans, and works %s" % [Folders.names_in(key)])
	_erase(made)
	check(seen(key) == before, "the originals did not change")
	# Le brouillon là-bas : seulement les siens.
	for name: String in [".en-cours-12/copie-reparee/a.txt", ".en-cours-12/photo.png", ".en-cours-photos/copie-reparee/a.txt", ".en-cours-13/b.txt"]:
		put(key.path_join(name), "au joueur")
	grow_old(key)
	var his := seen(key)
	Elsewhere._clean_away(key)
	check(seen(key) == his and not Elsewhere._may_erase_away("") and not Elsewhere._may_erase_away("C:/") and not Elsewhere._may_erase_away(trial) and not Elsewhere._may_erase_away("res://.en-cours-12"), "what is not ours is never erased")
	for name: String in [".en-cours-12", ".en-cours-photos", ".en-cours-13"]:
		_erase(key.path_join(name))
	before = seen(key)
	# Plus de place : avant, puis au milieu.
	var asked := [0]
	Backup.free_space = func() -> int:
		asked[0] += 1
		return 1 << 40 if asked[0] == 1 else 1000
	check(apart(key.path_join("Lac")).made.is_empty() and "à cet endroit" in Elsewhere.last_error and clean(), "no room there: « %s »" % Elsewhere.last_error)
	Backup.free_space = Callable()
	# Débranchée au milieu.
	var stick := trial.path_join("k/clé")
	DirAccess.make_dir_recursive_absolute(stick)
	Backup.at_step = func(name: String, _path: String) -> bool:
		if name == "repaired":
			remove(stick)
		return false
	check(apart(key.path_join("Lac"), stick).made.is_empty() and Elsewhere.last_error == Elsewhere.GONE and clean() and not DirAccess.dir_exists_absolute(stick), "pulled out meanwhile: « %s »" % Elsewhere.last_error)
	DirAccess.make_dir_recursive_absolute(stick)
	var pulled := stick + " partie"
	Backup.at_step = func(name: String, path: String) -> bool:
		if name == "read" and Backup.DRAFT in path and not DirAccess.dir_exists_absolute(pulled) and inside(pulled):
			for each: String in Folders.names_in(stick):
				# Son brouillon y est encore ouvert : Windows ne laisse bouger que ce qu'il contient.
				if DirAccess.dir_exists_absolute(stick.path_join(each).path_join("copie-reparee")):
					DirAccess.rename_absolute(stick.path_join(each).path_join("copie-reparee"), pulled)
		return false
	check(apart(key.path_join("Lac"), stick).made.is_empty() and not Elsewhere.last_error.is_empty() and Folders.names_in(stick).is_empty(), "its draft gone meanwhile: said, nothing half made (« %s »)" % Elsewhere.last_error)
	Backup.at_step = Callable()
	check(seen(key) == before, "the originals did not change")

# --- Arrêté, tué, sans place, sur le même disque ---

func _apart_stopped() -> void:
	copy(place_of(far, "P Trois"), key.path_join("Vieille"))
	var before := seen(key)
	for step: String in ["draft", "piece", "read", "copied", "repaired"]:
		Backup.at_step = func(name: String, _path: String) -> bool:
			Elsewhere.stopping = Elsewhere.stopping or name == step
			return false
		check(apart(key.path_join("Vieille")).made.is_empty() and Elsewhere.last_error == Elsewhere.STOPPED and clean() and seen(key) == before, "stopped at « %s »: nothing is left (« %s »)" % [step, Elsewhere.last_error])
		Elsewhere.stopping = false
	for step: String in ["draft", "copied", "repaired", "named"]:
		Backup.at_step = func(name: String, _path: String) -> bool: return name == step
		apart(key.path_join("Vieille"))
		var made := key.path_join("Vieille (réparé)")
		check(DirAccess.dir_exists_absolute(made) == (step == "named") and _only(before) == before and Folders.names_in(key).size() == (2 if step == "named" else 1), "killed at « %s »: %s" % [step, "whole" if step == "named" else "nothing beside it"])
		if step == "named":
			check(seen(made) == kept_in(key.path_join("Vieille")), "the same files")
			_erase(made)
	Backup.at_step = Callable()
	check(there().size() == 4, "each left its draft")
	sweep()
	check(clean(), "they all go")
	Backup.free_space = func() -> int: return 1000
	check(apart(key.path_join("Vieille")).made.is_empty() and "Il manque" in Elsewhere.last_error and clean() and seen(key) == before, "no room: « %s »" % Elsewhere.last_error)

# L'original s'en va pendant la copie (clé USB retirée) : jamais ce qui reste, présenté comme une réparation finie.
func _pulled() -> void:
	copy(place_of(far, "P Trois"), key.path_join("clé/Lac"))
	copy(far_old, key.path_join("clé/Vieille"))
	for name: String in ["Lac", "Vieille"]:
		for step: String in ["read", "file"]:
			for way: String in ["apart", "bring"]:
				var folder := key.path_join("clé").path_join(name)
				var pulled := [false]
				Backup.at_step = func(at: String, _path: String) -> bool:
					if at == step and not pulled[0] and inside(folder):
						pulled[0] = DirAccess.rename_absolute(folder, folder + " partie") == OK
					return false
				var result: Dictionary = apart(folder) if way == "apart" else bring(folder)
				check(pulled[0] and result.made.is_empty() and Elsewhere.last_error == Elsewhere.GONE and clean() and Folders.names_in(key.path_join("clé")).size() == 2, "« %s » pulled out at « %s » (%s): said, nothing half made: « %s » %s" % [name, step, way, Elsewhere.last_error, result.left])
				DirAccess.rename_absolute(folder + " partie", folder)

# Ce qui n'est pas repris est toujours dit.
func _told() -> void:
	# Un monde seul à côté, ou parmi les instances ; et ce qui n'est pas à OrbMeka.
	copy(far, key.path_join("PC/OrbMeka"))
	put(key.path_join("PC/OrbMeka-bureau/parametres/bureau.json"), "{}")
	copy(place_of(far, "P Un"), key.path_join("PC/Mon lac"))
	copy(place_of(far, "P Un"), key.path_join("PC/Mes mondes/Pré"))
	copy(place_of(far, "P Un"), key.path_join("PC/OrbMeka-bureau/instances/Perdu"))
	put(key.path_join("PC/Photos/a.png"), "a")
	put(key.path_join("PC/notes.txt"), "n")
	for way: String in ["apart", "bring"]:
		var result: Dictionary = apart(key.path_join("PC")) if way == "apart" else bring(key.path_join("PC"))
		check(["« Mon lac »", "« Mes mondes › Pré »", "« OrbMeka-bureau › instances › Perdu »"].all(func(name: String) -> bool: return result.left.any(func(line: String) -> bool: return name in line)), "worlds beside an instance, not taken (%s): said %s" % [way, result.left])
		check(result.left.any(func(line: String) -> bool: return "« Photos »" in line and "« notes.txt »" in line) == (way == "apart"), "and what is not from OrbMeka, apart only")
		check(result.left.size() == (5 if way == "apart" else 3) and (Elsewhere.DESK_LEFT in result.left) == (way == "apart"), "and the settings of the desk; nothing else: %d" % result.left.size())
	# Deux dossiers OrbMeka vides : pas une réparation de rien.
	for name: String in ["OrbMeka", "OrbMeka - copie"]:
		put(key.path_join("Vides").path_join(name).path_join("worlds.json"), "{\"version\": 1, \"worlds\": []}")
	var found := Elsewhere.examine(key.path_join("Vides"))
	check(found.parts.size() == 2 and found.why.is_empty(), "two empty ones: both are seen %s" % [found])
	# Une sauvegarde : une adresse longue de « a-retrouver » y revient ; une qui manque est dite.
	var saved := key.path_join("Sauvegarde")
	copy(far_old, saved.path_join("instances/Vieille"))
	put(saved.path_join("a-retrouver/2026-12-25/a.txt"), "a")
	put(saved.path_join("bureau/b.json"), "{}")
	copy(place_of(far, "P Un"), saved.path_join("adresses-longues/1"))
	put(saved.path_join("adresses-longues/2"), "{\"c\": 1}")
	put(saved.path_join("sauvegarde.json"), JSON.stringify({"adresses_longues": {"1": "a-retrouver/2026-12-25/mondes/Loin", "2": "bureau/applications/c.json", "3": "instances/Vieille/mondes/Parti", "4": "instances/seul.txt"}}))
	put(saved.path_join("adresses-longues/4"), "seul")
	var result := apart(saved)
	var made := saved + " (réparé)"
	check(result.made == [made] and seen(made.path_join("a-retrouver/2026-12-25/mondes/Loin")).size() > 3 and FileAccess.file_exists(made.path_join("bureau/applications/c.json")), "long addresses go back everywhere, not only in the instances %s %s" % [Elsewhere.last_error, result.left])
	check(result.left.size() == 2 and "Vieille › mondes › Parti" in " ".join(result.left) and "seul.txt" in " ".join(result.left), "missing, or with no place: said %s" % [result.left])
	# Deux mondes du même nom, et un seul revient.
	copy(far_old, key.path_join("Jumeaux"))
	var twin := Folders.read(place_of(key.path_join("Jumeaux"), "V Deux").path_join("monde.json"))
	twin.nom = "V Un"
	put(place_of(key.path_join("Jumeaux"), "V Deux").path_join("monde.json"), JSON.stringify(twin))
	Backup.at_step = func(name: String, path: String) -> bool:
		if name == "repaired" and inside(path):
			for world: Dictionary in Versions.worlds_in(path):
				if world.id == twin.id:
					_erase(world.path)
		return false
	result = apart(key.path_join("Jumeaux"))
	check(result.worlds == 3 and result.left.any(func(line: String) -> bool: return "Le monde « V Un » n'a pas été retrouvé" in line), "one of two worlds with the same name is lost: said %d %s" % [result.worlds, result.left])
	Backup.at_step = Callable()
	# AppData sur un autre disque, par un raccourci de Windows : ce sont toujours nos dossiers.
	var real_common := Instances.common
	var real_place := Instances.root
	Instances._link(trial.path_join("appdata"), trial.path_join(here))
	Instances.common = trial.path_join("appdata").path_join(Instances.TAIL)
	Instances.root = Instances.common.get_base_dir().path_join(Instances.FOLDER)
	check(Elsewhere.apart(key.path_join("Jumeaux"), Instances.root).why == Elsewhere.OURS and Elsewhere.apart(key.path_join("Jumeaux"), real_place).why == Elsewhere.OURS and Elsewhere.apart(key.path_join("Jumeaux")).why.is_empty(), "the game's folders behind a link: still ours")
	Instances.common = real_common
	Instances.root = real_place
	remove(trial.path_join("appdata"))

# --- Les zips ---

# Celui d'OrbMeka : une sauvegarde complète, à la racine du zip.
func _zips() -> void:
	var zip := key.path_join("OrbMeka 2026-12-27 14h05 - version 0.1.3.8.zip")
	pack(whole_backup(), zip)
	var expected := {"OrbMeka": worlds(far), "instances/Vieille": worlds(far_old), "instances/Dossiers": worlds(far_tidy)}
	var all_copies := copies(whole_backup())
	var before := print_of(zip)
	var opened := [0]
	Backup.at_step = func(name: String, _path: String) -> bool:
		opened[0] += int(name == "opened")
		return false
	var parts := []
	var found := Elsewhere.examine(zip.replace("/", "\\"), func(part: float, _words: String) -> void: parts.append(part))
	check(found.kind == "backup" and found.worlds == 12 and found.zip and found.parts.map(func(part: Dictionary) -> String: return part.name) == ["OrbMeka", "Dossiers", "Vieille"], "a zip of OrbMeka: %s %s" % [found.parts, found.why])
	check(there().size() == 1 and there()[0].begins_with(Backup.DRAFT) and not parts.is_empty() and parts[-1] == 1.0, "opened in a hidden draft, that waits")
	# Le joueur réfléchit longtemps : le brouillon n'est pas pris pour celui d'un programme arrêté.
	grow_old(Instances.root.path_join(there()[0]))
	var result := bring(zip, "Z")
	check(opened[0] == 1 and result.made.size() == 3 and result.worlds == 12 and there().size() == 3, "three instances, and the zip was opened only once (%d) %s %s" % [opened[0], Elsewhere.last_error, there()])
	for each: Dictionary in expected.values():
		check(result.made.any(func(path: String) -> bool: return worlds(path) == each), "%s: back, whole" % [each.keys()])
	result = apart(zip)
	var made := zip.trim_suffix(".zip") + " (réparé)"
	check(opened[0] == 2 and result.made == [made] and expected.keys().all(func(place: String) -> bool: return worlds(made.path_join(place)) == expected[place]) and copies(made) == all_copies, "apart: beside the zip, all of it %s %s" % [Elsewhere.last_error, result.left])
	check(print_of(zip) == before and there().size() == 3 and Folders.names_in(key).size() == 1 and Folders.names_in(key, true).size() == 1, "the zip did not change, and nothing else is there")
	# Un autre zip prend sa place entre les deux : il est ouvert, lui.
	remove(zip)
	pack(place_of(far, "P Un"), zip)
	Elsewhere.examine(zip)
	pack(place_of(far, "P Trois"), zip.get_base_dir().path_join("autre.zip"))
	remove(zip)
	DirAccess.rename_absolute(zip.get_base_dir().path_join("autre.zip"), zip)
	result = bring(zip, "Autre")
	check(opened[0] == 4 and result.made.size() == 1 and worlds(result.made[0]) == {"P Trois": expected.OrbMeka["P Trois"]}, "changed meanwhile: the new one is opened (%d) %s %s" % [opened[0], Elsewhere.last_error, result])

# Fait à la main : un dossier à la racine, des accents ; ou ses fichiers directement.
func _hand_zips() -> void:
	copy(far_old, trial.path_join("w/z/Été à Zürich"))
	var made_by_windows := key.path_join("Été à Zürich.zip")
	DirAccess.make_dir_recursive_absolute(key)
	OS.execute("powershell.exe", ["-NoProfile", "-Command", "Compress-Archive -LiteralPath '%s' -DestinationPath '%s'" % [trial.path_join("w/z/Été à Zürich"), made_by_windows]])
	pack(far_tidy, key.path_join("Mes mondes à moi.zip"))
	copy(place_of(far, "P Un"), trial.path_join("w/zz/Le lac d'Œuf"))
	pack(trial.path_join("w/zz"), key.path_join("un monde.ZIP"))
	copy(far_tidy.path_join("mondes"), trial.path_join("w/zzz/mondes"))
	pack(trial.path_join("w/zzz"), key.path_join("Juste mes mondes.zip"))
	var before := seen(key)
	var found := Elsewhere.examine(made_by_windows)
	check(found.kind == "instance" and found.parts[0].name == "Été à Zürich" and found.worlds == 4 and found.source == "0.1.2.6", "made with Windows, a folder inside: %s" % [found])
	var result := apart(made_by_windows)
	check(result.made == [key.path_join("Été à Zürich (réparé)")] and worlds(result.made[0]) == worlds(far_old), "beside it, without the folder too many %s" % Elsewhere.last_error)
	found = Elsewhere.examine(key.path_join("Mes mondes à moi.zip"))
	check(found.kind == "instance" and found.parts[0].name == "Mes mondes à moi", "its files at the top: the zip gives its name: %s" % [found.parts])
	result = bring(key.path_join("Mes mondes à moi.zip"), "Mes mondes à moi (réparé)")
	check(result.made.size() == 1 and worlds(result.made[0]) == worlds(far_tidy), "in the game %s" % Elsewhere.last_error)
	result = apart(key.path_join("un monde.ZIP"))
	check(result.made == [key.path_join("un monde (réparé)")] and Folders.names_in(result.made[0]) == ["Le lac d'Œuf"] and worlds(result.made[0].path_join("Le lac d'Œuf")).get("P Un") == worlds(far)["P Un"], "a world alone %s %s" % [Elsewhere.last_error, result.left])
	found = Elsewhere.examine(key.path_join("Juste mes mondes.zip"))
	check(found.parts.size() == 1 and found.parts[0].name == "Juste mes mondes" and found.worlds == 4, "only its « mondes » folder: still the name of the zip: %s" % [found.parts])
	Elsewhere.forget(true)
	check(_only(before) == before and there().size() == 1, "the zips did not change, no draft left")

func _bad_zips() -> void:
	pack(far_old, key.path_join("bon.zip"))
	var bytes := FileAccess.get_file_as_bytes(key.path_join("bon.zip"))
	var write := func(name: String, data: PackedByteArray) -> void:
		if inside(key.path_join(name)):
			var file := FileAccess.open(key.path_join(name), FileAccess.WRITE)
			file.store_buffer(data)
			file.close()
	write.call("coupé.zip", bytes.slice(0, bytes.size() / 2))
	write.call("vide.zip", PackedByteArray())
	var broken := bytes.duplicate()
	var last: Dictionary = ZipFiles.look(key.path_join("bon.zip")).files[-1]
	broken[last.offset + 30 + last.name.to_utf8_buffer().size() + 9 + last.packed / 2] ^= 0x55
	write.call("abîmé.zip", broken)
	put(trial.path_join("w/rien/photos/chat.txt"), "miaou")
	pack(trial.path_join("w/rien"), key.path_join("photos.zip"))
	# Un mot de passe, un nom piégé : dans la liste de la fin, avec la même longueur.
	pack(trial.path_join("w/rien"), key.path_join("caché.zip"))
	var locked := FileAccess.get_file_as_bytes(key.path_join("caché.zip"))
	var trapped := locked.duplicate()
	for at in range(locked.size() - 46):
		if locked.decode_u32(at) == ZipFiles.ENTRY and locked.decode_u32(at + 24) > 0:
			locked[at + 8] |= 1
			for index in range(6):
				trapped[at + 46 + index] = "../../".unicode_at(index)
	write.call("caché.zip", locked)
	write.call("piégé.zip", trapped)
	put(key.path_join("faux.zip/monde.txt"), "un dossier")
	var before := seen(trial)
	for name: String in ["coupé.zip", "vide.zip", "abîmé.zip", "photos.zip", "caché.zip", "piégé.zip", "faux.zip", "absent.zip"]:
		var found := Elsewhere.examine(key.path_join(name))
		check(found.kind.is_empty() and not found.why.is_empty() and Elsewhere._opened.is_empty(), "« %s »: refused, « %s »" % [name, found.why])
		if name in ["abîmé.zip", "piégé.zip"]:
			check(bring(key.path_join(name)).made.is_empty() and Elsewhere.last_error == found.why and apart(key.path_join(name)).made.is_empty() and Elsewhere.last_error == found.why, "the same everywhere")
	check(there().is_empty() and _same_files(before), "nothing was written, the zips did not change")

# Les dossiers d'ici changent de date avec les brouillons qui passent.
func _same_files(before: Dictionary) -> bool:
	var now_there := seen(trial)
	return now_there.keys() == before.keys() and before.keys().all(func(name: String) -> bool: return name.ends_with("/") or before[name] == now_there[name])

func _zip_stopped() -> void:
	var zip := key.path_join("Un monde.zip")
	pack(place_of(far, "P Trois"), zip)
	var before := seen(key)
	for step: String in ["unpack", "opened"]:
		Backup.at_step = func(name: String, _path: String) -> bool:
			Elsewhere.stopping = Elsewhere.stopping or name == step
			return false
		check(Elsewhere.examine(zip).why == Elsewhere.STOPPED and clean(), "stopped at « %s »: nothing is left" % step)
		Elsewhere.stopping = false
	Backup.at_step = Callable()
	# Ouvert, puis : arrêté, refusé, annulé, un autre choisi.
	for step: String in ["draft", "repaired"]:
		Elsewhere.examine(zip)
		Backup.at_step = func(name: String, _path: String) -> bool:
			Elsewhere.stopping = Elsewhere.stopping or name == step
			return false
		check(apart(zip).made.is_empty() and clean(), "stopped later, at « %s »: the open zip goes too" % step)
		Elsewhere.stopping = false
		Backup.at_step = Callable()
	Elsewhere.examine(zip)
	check(apart(zip, Instances.root).made.is_empty() and Elsewhere.last_error == Elsewhere.OURS and clean(), "refused: it goes")
	Elsewhere.examine(zip)
	Elsewhere.forget()
	Elsewhere.forget(true)
	check(clean(), "cancelled: it goes")
	Elsewhere.examine(zip)
	Elsewhere.examine(far)
	check(clean(), "another one chosen: it goes")
	Backup.free_space = func() -> int: return 1000
	check("Il manque" in Elsewhere.examine(zip).why and clean(), "no room to open it: said, nothing is written")
	Backup.free_space = Callable()
	# Tué : en l'ouvrant, puis en réparant sa copie.
	var drafts := {"unpack": 1, "opened": 2, "copied": 4}
	for step: String in drafts:
		Backup.at_step = func(name: String, _path: String) -> bool: return name == step
		bring(zip)
		check(there().size() == drafts[step], "killed at « %s »: its drafts stay there (%d)" % [step, there().size()])
	Backup.at_step = Callable()
	sweep()
	check(clean(), "old ones go")
	check(seen(key) == before, "the zip did not change")
