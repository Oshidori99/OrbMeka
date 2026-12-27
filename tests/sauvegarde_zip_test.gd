extends SceneTree
# 0.1.3.8 (#482, demande de l'utilisateur) : le zip de tous les dossiers d'OrbMeka (scripts/launcher/zip_backup.gd) et la lecture d'un zip (zip_files.gd) : contenu exact,
# relu par d'autres programmes, originaux jamais touchés, programme tué ou arrêté à chaque étape, endroit refusé ou disparu, noms piégés, zips abîmés, seulement
# les plus vieux effacés. Tout dans un dossier d'essai, jamais chez le joueur ; aucun autre programme du jeu.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Backup = preload("res://scripts/launcher/backup.gd")
const ZipBackup = preload("res://scripts/launcher/zip_backup.gd")
const ZipFiles = preload("res://scripts/launcher/zip_files.gd")
const Essais = preload("res://tools/essais.gd")
var checks := 0
var failures := 0
var trial := ""
var trial_name := "zp%d" % OS.get_process_id()
var usual_root := Launcher.root

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _run() -> void:
	if not OS.has_feature("windows"):
		print("(réservé à Windows)")
		print("RESULT: 0 sauvegarde zip checks, 0 failures")
		quit()
		return
	var real := OS.get_environment("APPDATA")
	trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
	Backup.calm = 0.0
	for part: Callable in [_check_nowhere, _check_place, _check_content, _check_same, _check_killed, _check_room, _check_keep, _check_own, _check_together, _check_other_pc, _check_held_note, _check_other_zips, _check_bad_zips, _check_traps, _check_many]:
		var start := Time.get_ticks_msec()
		part.call()
		Backup.at_step = Callable()
		Backup.free_space = Callable()
		Backup.stopping = false
		print("  (%s : %.1f s)" % [part.get_method(), (Time.get_ticks_msec() - start) / 1000.0])
	forget()
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	check(not DirAccess.dir_exists_absolute(trial), "nothing of this test is left")
	print("RESULT: %d sauvegarde zip checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# --- Outils ---

func put(path: String, bytes: PackedByteArray) -> void:
	if not Essais.dedans(path, trial):
		check(false, "written only in the trial folder: « %s »" % path)
		return
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()

func say(path: String, words: String) -> void:
	put(path, words.to_utf8_buffer())

func fresh(name: String) -> String:
	var path := trial.path_join(name)
	if Essais.dedans(path, trial):
		DirAccess.make_dir_recursive_absolute(path)
	return path

# {adresse: empreinte et date} ; un dossier finit par « / ».
func seen(place: String, dated := true, inside := "") -> Dictionary:
	var result := {}
	var here := place.path_join(inside) if not inside.is_empty() else place
	for name: String in Folders.names_in(here, true):
		var file := here.path_join(name)
		result[inside.path_join(name)] = FileAccess.get_md5(file) + (" %d" % FileAccess.get_modified_time(file) if dated else "")
	for name: String in Folders.names_in(here):
		result[inside.path_join(name) + "/"] = ""
		result.merge(seen(place, dated, inside.path_join(name)))
	return result

func forget() -> void:
	Launcher.root = usual_root
	Instances.common = ""
	Instances.root = ""
	Instances.chosen = ""
	Instances.here = ""
	ZipBackup.home = ""

# Un faux PC : OrbMeka avec deux mondes, « Mon jeu » avec un monde et un dossier vide, et un dossier d'utilisateur.
func pc(name: String) -> String:
	forget()
	var box := fresh(name)
	Instances.common = box.path_join("data/OrbMeka")
	Instances.root = box.path_join("data").path_join(Instances.FOLDER)
	Launcher.root = Instances.common.path_join("launcher")
	ZipBackup.home = fresh(name + "/Utilisateur")
	for world: String in ["Lac", "Forêt d'été 🌲"]:
		say(Instances.common.path_join("mondes/%s/monde.json" % world), JSON.stringify({"id": world, "name": world}))
		put(Instances.common.path_join("mondes/%s/zones/zone_1_0_2.bin" % world), noise(5000))
	say(Instances.common.path_join("worlds.json"), "{}")
	say(Instances.common.path_join("launcher/bibliotheque.json"), "{}")
	say(Instances.common.path_join("launcher/0.1.3.2/OrbMeka.exe"), "une version du jeu")
	say(Instances.root.path_join("Mon jeu/instance.json"), JSON.stringify({"version": "0.1.3.7", "rangement": 1}))
	say(Instances.root.path_join("Mon jeu/mondes/Île/monde.json"), JSON.stringify({"id": "ile", "name": "Île"}))
	say(Instances.root.path_join("Mon jeu/mondes/Île/joueur.json"), "a".repeat(20000))
	say(Instances.root.path_join("Mon jeu/launcher/versions/0.1.3.7/OrbMeka.exe"), "une version du jeu")
	say(box.path_join("data").path_join(Desk.PLACE).path_join(Desk.PROGRAM), "OrbMeka Bureau")
	say(box.path_join("data").path_join(Desk.ENGINE).path_join("logs/godot.log"), "journal")
	fresh(name + "/data/" + Instances.FOLDER + "/Mon jeu/mondes/Souvenirs")
	say(Instances.bureau().path_join("organisation.json"), JSON.stringify({"organisation": 1}))
	return box

func noise(count: int) -> PackedByteArray:
	var bytes := PackedByteArray()
	for index in range(count):
		bytes.append(randi() % 256)
	return bytes

func put_there() -> String:
	return ZipBackup.set_place(ZipBackup.proposed())

# Des zips comme ceux qu'OrbMeka fait ; mine : faits sur ce PC, donc à lui.
func pretend(names: Array, mine: bool) -> void:
	var ours := ZipBackup._ours()
	for name: String in names:
		say(ZipBackup.place().path_join(name), name)
		if mine:
			ours[name] = FileAccess.get_size(ZipBackup.place().path_join(name))
	ZipBackup._keep({ZipBackup.MADE_KEY: ours})

# Ce que Python lit dans ce zip : un programme qui n'est pas à nous. {adresse: empreinte}, ou {} s'il s'en plaint.
func by_python(zip: String) -> Dictionary:
	var code := "import zipfile,sys,json,hashlib;z=zipfile.ZipFile(sys.argv[1]);assert z.testzip() is None;print('LU'+json.dumps({i.filename:('' if i.is_dir() else hashlib.md5(z.read(i)).hexdigest()) for i in z.infolist()}))"
	var output := []
	OS.execute("py", ["-3.13", "-I", "-c", code, zip], output, true)
	var text: String = "".join(output)
	var data: Variant = JSON.parse_string(text.get_slice("LU", 1)) if text.begins_with("LU") else null
	return data if data is Dictionary else {}

# --- Essais ---

func _check_nowhere() -> void:
	forget()
	check(ZipBackup.proposed() == "", "a trial without a folder of its own is never offered the player's")
	check(ZipBackup.place() == "" and ZipBackup.made().is_empty() and ZipBackup.up_to_date().is_empty(), "no instances: nothing is known")
	check(ZipBackup.make() == "" and ZipBackup.last_error == ZipBackup.NOT_CHOSEN, "no place chosen: nothing is made")
	check(not ZipBackup.set_place(fresh("nulle part")).is_empty() and Folders.names_in(trial.path_join("nulle part")).is_empty(), "without instances, a place is refused and nothing is written")

func _check_place() -> void:
	var box := pc("place")
	check(ZipBackup.proposed() == box.path_join("Utilisateur/Sauvegardes OrbMeka"), "offered: « Sauvegardes OrbMeka » in the user's folder")
	for wrong: Array in [["", ZipBackup.NOT_THERE], ["user://", ZipBackup.NOT_THERE], ["relatif/ici", ZipBackup.NOT_THERE], [box.path_join("pas là"), ZipBackup.NOT_THERE],
			[Instances.common, ZipBackup.INSIDE], [Instances.common.to_upper(), ZipBackup.INSIDE], [Instances.root.path_join("Mon jeu"), ZipBackup.INSIDE], [Instances.bureau(), ZipBackup.INSIDE], [box.path_join("data"), ZipBackup.INSIDE]]:
		check(ZipBackup.set_place(wrong[0]) == wrong[1], "refused: « %s »" % wrong[0].get_file())
	check(ZipBackup.place() == "" and not DirAccess.dir_exists_absolute(Instances.common.path_join(ZipBackup.NAME)), "a refused place leaves nothing")
	OS.execute("cmd.exe", ["/c", "mklink", "/J", box.path_join("lien").replace("/", "\\"), Instances.bureau().replace("/", "\\")])
	check(Instances._is_link(box.path_join("lien")) and ZipBackup.set_place(box.path_join("lien")) == ZipBackup.INSIDE, "a link that leads into OrbMeka's folders is refused")
	DirAccess.remove_absolute(box.path_join("lien"))
	OS.execute("cmd.exe", ["/c", "mklink", "/J", box.path_join("haut").replace("/", "\\"), box.path_join("data").get_base_dir().replace("/", "\\")])
	check(ZipBackup.set_place(box.path_join("haut/data/OrbMeka")) == ZipBackup.INSIDE and ZipBackup.place() == "", "and a link to a folder above them, too")
	DirAccess.remove_absolute(box.path_join("haut"))
	check(ZipBackup.set_place("\"%s\\\"" % fresh("place/Clé USB").replace("/", "\\")) == "" and ZipBackup.place() == box.path_join("Clé USB/Sauvegardes OrbMeka"), "any folder: a subfolder is made in it")
	check(ZipBackup.set_place(ZipBackup.place()) == "" and ZipBackup.place() == box.path_join("Clé USB/Sauvegardes OrbMeka"), "the subfolder itself: not another one inside")
	DirAccess.remove_absolute(ZipBackup.place())
	check(not ZipBackup.missing() and not ZipBackup.make().is_empty(), "only the subfolder was deleted: made again")
	DirAccess.rename_absolute(box.path_join("Clé USB"), box.path_join("Clé partie"))
	check(ZipBackup.missing() and ZipBackup.make() == "" and ZipBackup.last_error == ZipBackup.GONE % ZipBackup.place(), "the USB key is gone: said, nothing made")
	check(not DirAccess.dir_exists_absolute(box.path_join("Clé USB")), "and nothing is written in its place")

func _check_content() -> void:
	var box := pc("contenu")
	# Des dossiers d'il y a longtemps : leur date compte aussi.
	var old := {"OrbMeka/mondes/Lac": 1600000000, "OrbMeka/mondes/Lac/zones": 1500000000, "instances/Mon jeu/mondes/Île": 1550000001}
	ZipFiles.put_dates(box, PackedStringArray(old.keys().map(func(place: String) -> String: return "%d\t%s" % [old[place], (Instances.root.get_base_dir() if place.begins_with("instances") else box.path_join("data")).path_join(place)])))
	var before := seen(box.path_join("data"))
	check(put_there() == "", "the offered folder is taken")
	var steps := []
	var path := ZipBackup.make(func(done: int, all: int) -> void: steps.append([done, all]))
	check(not path.is_empty() and ZipBackup.last_error == "" and path.get_base_dir() == ZipBackup.place(), "made: " + path.get_file())
	check(steps.all(func(step: Array) -> bool: return step[0] <= step[1]) and steps[-1][0] >= steps[0][0] and steps.size() > 3, "the bar moves forward")
	var after := seen(box.path_join("data"))
	after.erase("OrbMeka-bureau/applications/launcher/" + ZipBackup.NOTE)
	for more: String in ["OrbMeka-bureau/applications/", "OrbMeka-bureau/applications/launcher/", "OrbMeka-bureau/sauvegardes/", "OrbMeka-bureau/sauvegardes/completes/"]:
		after.erase(more)
	check(after == before, "the originals did not move, dates included, and no draft is left")
	check(Folders.names_in(ZipBackup.place(), true) == [path.get_file()] and Folders.names_in(ZipBackup.place()).is_empty(), "only the zip is there")
	var look := ZipFiles.look(path)
	var names: Array = look.files.map(func(item: Dictionary) -> String: return item.name)
	check(look.why == "" and "OrbMeka/mondes/Forêt d'été 🌲/zones/zone_1_0_2.bin" in names and "instances/Mon jeu/mondes/Île/joueur.json" in names and "instances/Mon jeu/mondes/Souvenirs" in look.folders and Backup.NOTE in names, "worlds, instances and an empty folder are in it")
	check(not names.any(func(name: String) -> bool: return name.ends_with(".exe") or name.begins_with(Backup.HOLD)), "no version of the game, and no file of ours")
	var out := fresh("contenu/ouvert")
	check(ZipFiles.unpack(path, out) == "", "opens again")
	var opened := seen(out)
	var same := true
	for name: String in before:
		var inside := name.replace(Instances.FOLDER + "/", "instances/") if name.begins_with(Instances.FOLDER + "/") else name
		if name.ends_with("/") or name.ends_with(".exe") or name.begins_with("OrbMeka-bureau/") and not name.begins_with(Instances.FOLDER):
			continue
		if opened.get(inside) != before[name]:
			same = false
			print("  différent : ", name, " ", before[name], " / ", opened.get(inside))
	check(same, "every file is the same, date included")
	check(old.keys().all(func(place: String) -> bool: return FileAccess.get_modified_time(out.path_join(place)) == old[place]), "the folders keep their dates too: " + str(old.keys().map(func(place: String) -> int: return FileAccess.get_modified_time(out.path_join(place)))))
	check(Folders.names_in(out, true) == [Backup.README, Backup.NOTE] or Folders.names_in(out, true) == [Backup.NOTE, Backup.README], "nothing else at the top: " + str(Folders.names_in(out, true)))
	var python := by_python(path)
	check(python.size() == names.size() + look.folders.size() and names.all(func(name: String) -> bool: return python.get(name) == FileAccess.get_md5(out.path_join(name))), "another program reads the same thing")
	var windows := fresh("contenu/windows")
	OS.execute("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", "Expand-Archive -LiteralPath '%s' -DestinationPath '%s'" % [path.replace("'", "''"), windows.replace("'", "''")]])
	check(seen(windows, false) == seen(out, false), "Windows opens it too")
	check(ZipFiles.unpack(path, out) == ZipFiles.NOT_WRITTEN % names[0] and seen(out) == opened, "never over a file already there")

func _check_same() -> void:
	pc("pareil")
	put_there()
	check(ZipBackup.up_to_date().is_empty(), "nothing made yet")
	var first := ZipBackup.make()
	check(ZipBackup.up_to_date().get("path", "") == first and not first.is_empty(), "nothing changed: the last one is enough")
	say(Instances.common.path_join("launcher/bibliotheque.json"), "{\"jouées\": []}")
	say(Instances.root.path_join("Mon jeu/launcher/retour.json"), "{}")
	say(Instances.root.path_join(Instances.CHOICE), "{}")
	check(ZipBackup.up_to_date().get("path", "") == first, "the launcher's own notes do not count")
	# OrbMeka Bureau écrit à chaque ouverture (0.1.3.9) : son programme, ses versions, ses journaux.
	for file: String in ["programme/OrbMeka-Bureau.exe", "programme/place.json", "programme/versions/0.2/OrbMeka-Bureau.exe", "moteur/logs/godot.log"]:
		say(Instances.bureau().path_join(file), "bureau")
	check(ZipBackup.up_to_date().get("path", "") == first, "nor OrbMeka Bureau and its logs")
	say(Instances.bureau().path_join("applications/programme/moteur/à moi.txt"), "à moi")
	check(ZipBackup.up_to_date().is_empty(), "the same names elsewhere do")
	DirAccess.remove_absolute(Instances.bureau().path_join("applications/programme/moteur/à moi.txt"))
	DirAccess.remove_absolute(Instances.bureau().path_join("applications/programme/moteur"))
	DirAccess.remove_absolute(Instances.bureau().path_join("applications/programme"))
	check(ZipBackup.up_to_date().get("path", "") == first, "gone again: the last one is enough")
	say(Instances.root.path_join("Mon jeu/mondes/launcher/monde.json"), "{}")
	check(ZipBackup.up_to_date().is_empty(), "a world called « launcher » does")
	var second := ZipBackup.make()
	check(second.ends_with(" (2).zip") or second.get_file() != first.get_file(), "a second one the same minute keeps the first: " + second.get_file())
	check(ZipBackup.made().map(func(each: Dictionary) -> String: return each.path) == [second, first] and ZipBackup.made()[0].version == Launcher.current_version(), "the newest first")
	check(ZipBackup.up_to_date().get("path", "") == second, "the new one counts")
	# La clé USB retirée trop tôt : la bonne taille, la bonne liste, mais un trou au milieu.
	var bytes := FileAccess.get_file_as_bytes(second)
	var holed := bytes.duplicate()
	for at in range(bytes.size() / 2 - 200, bytes.size() / 2 + 200):
		holed[at] = 0
	put(second, holed)
	check(ZipFiles.look(second).why == "" and ZipBackup.up_to_date().is_empty(), "a hole in it, with the right size: another one is needed")
	put(second, bytes)
	Backup.stopping = true
	check(ZipBackup.up_to_date().is_empty(), "stopped while looking: never « already saved »")
	Backup.stopping = false
	DirAccess.remove_absolute(second)
	check(ZipBackup.up_to_date().is_empty(), "deleted by the player: another one is needed")

func _check_killed() -> void:
	var box := pc("coupures")
	put_there()
	var kept := ZipBackup.make()
	var before := seen(box.path_join("data"))
	var zip := FileAccess.get_md5(kept)
	for step: String in ["draft", "copied", "readme", "packed", "checked", "zipped"]:
		Backup.at_step = func(name: String, _path: String) -> bool: return name == step
		var path := ZipBackup.make()
		Backup.at_step = Callable()
		check(path == "" and ZipBackup.last_error == Backup.KILLED, "killed at « %s »" % step)
		var there := ZipBackup.made().filter(func(each: Dictionary) -> bool: return each.path != kept)
		check(FileAccess.get_md5(kept) == zip and there.all(func(each: Dictionary) -> bool: return ZipFiles.look(each.path).why == ""), "the one before did not move, and what has a name is whole")
		for each: Dictionary in there:
			DirAccess.remove_absolute(each.path)
		check(not ZipBackup.make().is_empty(), "and the next one works")
		for each: Dictionary in ZipBackup.made():
			if each.path != kept and Essais.dedans(each.path, trial):
				DirAccess.remove_absolute(each.path)
	# « Arrêter » : tout ce qui était commencé s'en va.
	for step: String in ["draft", "file", "copied", "readme", "packed", "checked"]:
		for name: String in Folders.names_in(Backup.folder()):
			if name.begins_with(Backup.DRAFT) and Essais.dedans(Backup.folder().path_join(name), trial):
				Backup._erase(Backup.folder().path_join(name))
		Backup.at_step = func(name: String, _path: String) -> bool:
			if name == step:
				Backup.stopping = true
			return false
		var path := ZipBackup.make()
		Backup.at_step = Callable()
		Backup.stopping = false
		check(path == "" and ZipBackup.last_error == Backup.STOPPED and Folders.names_in(ZipBackup.place(), true) == [kept.get_file()] and Folders.names_in(Backup.folder()).is_empty(), "stopped at « %s »: nothing is left" % step)
	var after := seen(box.path_join("data"))
	for name: String in before.keys() + after.keys():
		if name.get_file() == ZipBackup.NOTE or name.contains("sauvegardes/"):
			before.erase(name)
			after.erase(name)
	check(before == after, "the originals never moved")

func _check_room() -> void:
	pc("disque")
	put_there()
	# Plus rien de libre une fois la copie faite.
	var full := [false]
	Backup.free_space = func() -> int: return 1048576 if full[0] else 1 << 40
	Backup.at_step = func(name: String, _path: String) -> bool:
		full[0] = full[0] or name == "readme"
		return false
	check(ZipBackup.make() == "" and ZipBackup.last_error.begins_with("Il manque ") and Folders.names_in(ZipBackup.place(), true).is_empty() and Folders.names_in(Backup.folder()).is_empty(), "no room where the zips are: " + ZipBackup.last_error)
	Backup.free_space = Callable()
	# Abîmé pendant l'écriture : jamais gardé.
	Backup.at_step = func(name: String, path: String) -> bool:
		if name == "packed" and Essais.dedans(path, trial):
			var file := FileAccess.open(path, FileAccess.READ_WRITE)
			file.seek(file.get_length() / 3)
			file.store_buffer(noise(64))
			file.close()
		return false
	check(ZipBackup.make() == "" and ZipBackup.last_error.begins_with("Le zip n'a pas pu s'écrire") and Folders.names_in(ZipBackup.place(), true).is_empty(), "a zip that reads badly is never kept")
	# Un antivirus enlève un fichier de la copie, juste avant le zip : jamais un zip où il manque quelque chose.
	Backup.at_step = func(name: String, path: String) -> bool:
		if name == "readme" and Essais.dedans(path, trial):
			DirAccess.remove_absolute(path.path_join("OrbMeka/mondes/Lac/zones/zone_1_0_2.bin"))
		return false
	check(ZipBackup.make() == "" and ZipBackup.last_error.contains("zone_1_0_2.bin") and Folders.names_in(ZipBackup.place(), true).is_empty(), "a file missing from it: no zip, and it says which: " + ZipBackup.last_error)

func _check_keep() -> void:
	pc("garder")
	put_there()
	check(ZipBackup.kept() == 10, "ten by default")
	var others := ["mes notes.txt", "OrbMeka 2020-01-01 10h00 - version 0.1.3.8 à garder.zip", "autre.zip"]
	for name: String in others:
		say(ZipBackup.place().path_join(name), name)
	pretend(range(1, 13).map(func(day: int) -> String: return "OrbMeka 2026-01-%02d 10h00 - version 0.1.3.8.zip" % day), true)
	var newest := ZipBackup.make()
	var left := ZipBackup.made().map(func(each: Dictionary) -> String: return each.date.left(10))
	check(left.size() == 10 and left[0] == newest.get_file().substr(8, 10) and left[1] == "2026-01-12" and left[9] == "2026-01-04", "only the oldest ones go: " + str(left))
	check(others.all(func(name: String) -> bool: return FileAccess.file_exists(ZipBackup.place().path_join(name))), "nothing else, and not a renamed zip")
	# Une horloge mal réglée : les autres semblent plus récents.
	pretend(range(1, 12).map(func(day: int) -> String: return "OrbMeka 2099-01-%02d 10h00 - version 0.1.3.8.zip" % day), true)
	newest = ZipBackup.make()
	check(FileAccess.file_exists(newest), "the one just made always stays")
	check(ZipBackup.set_kept(0) and ZipBackup.kept() == 0, "« all of them »")
	var count := ZipBackup.made().size()
	ZipBackup.make()
	check(ZipBackup.made().size() == count + 1, "then none goes")
	check(ZipBackup.set_kept(2) and ZipBackup.place() == ZipBackup.proposed(), "the number does not change the place")
	check(not ZipBackup.set_kept(-1) and ZipBackup.kept() == 2, "a wrong number is refused")
	for path: String in ["", "res://project.godot", ZipBackup.place(), ZipBackup.place().path_join("autre.zip"), Instances.common.path_join("OrbMeka 2026-01-01 10h00 - version 0.1.3.8.zip")]:
		ZipBackup._erase(path)
	check(FileAccess.file_exists("res://project.godot") and FileAccess.file_exists(ZipBackup.place().path_join("autre.zip")), "only its own zips can be erased")

# « Tout sauvegarder » (0.1.3.10, #483) : le même zip, au même endroit, qui ne compte pas dans ceux gardés et ne s'efface jamais tout seul.
func _check_own() -> void:
	var box := pc("à garder")
	put_there()
	ZipBackup.set_kept(2)
	var steps := []
	var before := seen(box.path_join("data"))
	var own := ZipBackup.make(func(done: int, all: int) -> void: steps.append([done, all]), true)
	check(own.get_file().ends_with(" - version %s - à garder.zip" % Launcher.current_version()) and own.get_base_dir() == ZipBackup.place() and ZipFiles.whole(own) == "" and steps.size() > 3, "made: " + own.get_file())
	var after := seen(box.path_join("data"))
	var moved := before.keys().filter(func(name: String) -> bool: return after.get(name) != before[name] and name.get_file() != ZipBackup.NOTE)
	check(moved.is_empty(), "the originals did not move: " + str(moved))
	var twin := ZipBackup.make(Callable(), true)
	check(twin != own and FileAccess.file_exists(own) and ZipBackup.made(true).size() == 2 and ZipBackup.made().is_empty(), "another one the same minute keeps the first: " + twin.get_file())
	check(ZipBackup._ours().is_empty() and ZipBackup._counted().is_empty(), "neither counts among the automatic ones")
	check(ZipBackup.up_to_date().get("path", "") == twin, "nothing changed since: the automatic zip is not needed")
	# Ce que lisent le launcher de la 0.1.3.8, celui de la 0.1.3.9 et OrbMeka Bureau 0.1, recopié ici pour toujours : ils n'effacent que ces noms-là.
	var theirs := RegEx.create_from_string("^OrbMeka (\\d{4}-\\d\\d-\\d\\d) (\\d\\d)h(\\d\\d) - version (\\d+(?:\\.\\d+){1,5})(?: \\((\\d+)\\))?\\.zip$")
	check([own, twin].all(func(path: String) -> bool: return theirs.search(path.get_file()) == null) and ZipBackup.PATTERN == theirs.get_pattern(), "the launchers of before never take them for theirs")
	# Même notés par erreur parmi les automatiques.
	ZipBackup._keep({ZipBackup.MADE_KEY: {own.get_file(): FileAccess.get_size(own), twin.get_file(): FileAccess.get_size(twin)}})
	pretend(range(1, 6).map(func(day: int) -> String: return "OrbMeka 2026-01-%02d 10h00 - version 0.1.3.8.zip" % day), true)
	check(ZipBackup._counted().size() == 5 and ZipBackup.going(2, 5) == 4 and ZipBackup.going(0, 5) == 0 and ZipBackup.going(10, 5) == 0, "what the next one would erase is known before")
	var auto := ZipBackup.make()
	check(ZipBackup.made().map(func(each: Dictionary) -> String: return each.path.get_file()) == [auto.get_file(), "OrbMeka 2026-01-05 10h00 - version 0.1.3.8.zip"] and ZipBackup.made(true).size() == 2, "the oldest automatic ones go, never the player's")
	for path: String in [own, twin]:
		ZipBackup._erase(path)
	check(FileAccess.file_exists(own) and FileAccess.file_exists(twin), "nothing but the player's own click erases them")
	# Arrêté, puis le disque plein : rien n'est à moitié fait.
	Backup.at_step = func(name: String, _path: String) -> bool:
		if name == "packed":
			Backup.stopping = true
		return false
	check(ZipBackup.make(Callable(), true) == "" and ZipBackup.last_error == Backup.STOPPED, "stopped")
	Backup.stopping = false
	Backup.at_step = Callable()
	check(ZipBackup.made(true).size() == 2 and Folders.names_in(ZipBackup.place(), true).size() == 4 and Folders.names_in(Backup.folder()).is_empty(), "stopped: nothing is left")
	# Le joueur en supprime un ; un ancien dossier est toujours dans la liste, avec eux.
	var folder := Backup.make()
	check(ZipBackup.asked_for().map(func(each: Dictionary) -> String: return each.path).has(folder) and ZipBackup.asked_for().size() == 3, "the old folders are listed with them")
	for path: String in ["", "res://project.godot", Instances.common.path_join(own.get_file()), ZipBackup.place()]:
		ZipBackup.remove(path)
	say(ZipBackup.place().path_join("mes photos.zip"), "x")
	check(FileAccess.file_exists("res://project.godot") and not ZipBackup.remove(ZipBackup.place().path_join("mes photos.zip")) and FileAccess.file_exists(ZipBackup.place().path_join("mes photos.zip")), "a zip that is not one of its own is refused: " + ZipBackup.last_error)
	check(ZipBackup.remove(own) and not FileAccess.file_exists(own) and FileAccess.file_exists(twin) and FileAccess.file_exists(auto), "removed when the player asks, and only that one")
	# La clé USB retirée entre la liste et « Supprimer » : le zip est toujours dessus.
	var ours := ZipBackup._ours()
	var away := ZipBackup.place() + " retirée"
	DirAccess.rename_absolute(ZipBackup.place(), away)
	check(not ZipBackup.remove(auto) and ZipBackup.last_error == ZipBackup.GONE % ZipBackup.place() and ZipBackup._ours() == ours and ours.has(auto.get_file()), "the key is gone: said, and it still counts: " + ZipBackup.last_error)
	DirAccess.rename_absolute(away, ZipBackup.place())
	check(ZipBackup.remove(auto) and not ZipBackup._ours().has(auto.get_file()), "an automatic one too, and it is no longer counted")

# Un zip se fait pendant que la page « Stockage » change quelque chose : la même note, deux fils.
func _check_together() -> void:
	pc("ensemble")
	put_there()
	ZipBackup._keep({}, {"ancien.zip": 1})
	var writes := func(who: int) -> int:
		var done := 0
		for time in range(60):
			done += int(ZipBackup._keep({"clé %d-%d" % [who, time]: time}, {"%d-%d.zip" % [who, time]: time}, ["%d-%d.zip" % [who, time - 1]]))
		return done
	var threads := [Thread.new(), Thread.new()]
	for who in range(2):
		threads[who].start(writes.bind(who))
	var done: Array = threads.map(func(thread: Thread) -> int: return thread.wait_to_finish())
	var note := ZipBackup._note()
	check(done == [60, 60] and range(120).all(func(at: int) -> bool: return note.has("clé %d-%d" % [at / 60, at % 60])), "two threads, one note: nothing is lost: %s" % [done])
	check(ZipBackup._ours().keys().size() == 3 and ZipBackup._ours().has_all(["ancien.zip", "0-59.zip", "1-59.zip"]) and not ZipBackup.place().is_empty(), "nor among the automatic ones: %s" % [ZipBackup._ours()])

# Une clé USB qui sert à deux PC : chacun n'enlève que les siens.
func _check_other_pc() -> void:
	pc("deux PC")
	put_there()
	var others := range(1, 13).map(func(day: int) -> String: return "OrbMeka 2026-02-%02d 10h00 - version 0.1.3.8.zip" % day)
	pretend(others, false)
	var mine := ["OrbMeka 2026-01-01 10h00 - version 0.1.3.8.zip", "OrbMeka 2026-01-02 10h00 - version 0.1.3.8.zip"]
	pretend(mine, true)
	ZipBackup.set_kept(2)
	# Refait par l'autre PC sous le même nom : plus le nôtre.
	pretend(["OrbMeka 2026-01-03 10h00 - version 0.1.3.8.zip"], true)
	say(ZipBackup.place().path_join("OrbMeka 2026-01-03 10h00 - version 0.1.3.8.zip"), "celui de l'autre PC")
	var newest := ZipBackup.make()
	var left := Folders.names_in(ZipBackup.place(), true)
	check(others.all(func(name: String) -> bool: return name in left) and "OrbMeka 2026-01-03 10h00 - version 0.1.3.8.zip" in left, "the ones of another PC all stay")
	check(newest.get_file() in left and mine[1] in left and not mine[0] in left and ZipBackup._ours().size() == 3, "only the oldest of its own goes: " + str(ZipBackup._ours().keys()))

# Un autre programme tient les réglages : l'endroit et le nombre ne se perdent pas, et rien ne s'efface.
func _check_held_note() -> void:
	pc("note tenue")
	put_there()
	ZipBackup.set_kept(0)
	var path := ZipBackup._note_path()
	var before := FileAccess.get_file_as_string(path)
	var ready := trial.path_join("tenue.txt")
	var pid := OS.create_process("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", "$f=[IO.File]::Open('%s','Open','Read','None'); Set-Content -LiteralPath '%s' -Value 1; Start-Sleep 20" % [path, ready]])
	var until := Time.get_ticks_msec() + 15000
	while not FileAccess.file_exists(ready) and Time.get_ticks_msec() < until:
		OS.delay_msec(50)
	check(FileAccess.file_exists(ready) and not ZipBackup._keep({"x": 1}) and ZipBackup.kept() == 0, "its note is held: not written over, and nothing would be erased")
	OS.kill(pid)
	until = Time.get_ticks_msec() + 5000
	while FileAccess.open(path, FileAccess.READ) == null and Time.get_ticks_msec() < until:
		OS.delay_msec(50)
	check(FileAccess.get_file_as_string(path) == before and ZipBackup.place() == ZipBackup.proposed(), "the place is still known")

# Faits par d'autres programmes.
func _check_other_zips() -> void:
	var from := fresh("autres/Mes mondes")
	say(from.path_join("Forêt/monde.json"), "{\"id\": \"é\"}")
	say(from.path_join("Forêt/vide.txt"), "")
	put(from.path_join("Forêt/zones/zone_0_0_0.bin"), noise(300000))
	say(from.path_join("Long.txt"), "la même chose ".repeat(100000))
	var expected := seen(from, false)
	var zips := {}
	zips["Windows"] = trial.path_join("autres/windows.zip")
	OS.execute("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", "Compress-Archive -LiteralPath '%s' -DestinationPath '%s'" % [from, zips["Windows"]]])
	zips["tar"] = trial.path_join("autres/tar.zip")
	OS.execute("tar.exe", ["-a", "-c", "-f", zips["tar"], "-C", from.get_base_dir(), from.get_file()])
	# Comme un vieux programme : pas compressé, noms en page 850, « \ » entre les dossiers.
	zips["old"] = trial.path_join("autres/vieux.zip")
	OS.execute("py", ["-3.13", "-I", "-c", "import zipfile,sys,os\nclass Old(zipfile.ZipInfo):\n def _encodeFilenameFlags(self): return self.filename.replace('/','\\\\').encode('cp850'),0\nroot=sys.argv[1]\nwith zipfile.ZipFile(sys.argv[2],'w') as z:\n for d,_,fs in os.walk(root):\n  for f in fs:\n   p=os.path.join(d,f); z.writestr(Old('Mes mondes/'+os.path.relpath(p,root).replace(os.sep,'/')),open(p,'rb').read())", from, zips["old"]])
	for kind: String in zips:
		var to := fresh("autres/vers " + kind)
		var wrong := ZipFiles.unpack(zips[kind], to)
		check(wrong == "" and seen(to.path_join("Mes mondes"), false) == expected, "a zip made by « %s » opens: %s" % [kind, wrong])
		if kind != "old":
			var gap := absi(FileAccess.get_modified_time(to.path_join("Mes mondes/Long.txt")) - FileAccess.get_modified_time(from.path_join("Long.txt")))
			check(gap <= 2, "with its date (%d s)" % gap)

func _check_bad_zips() -> void:
	var from := fresh("mauvais/source")
	say(from.path_join("monde.json"), "{\"id\": 1}".repeat(500))
	put(from.path_join("zone.bin"), noise(40000))
	var good := trial.path_join("mauvais/bon.zip")
	check(ZipFiles.pack(from, good) == "" and ZipFiles.same(good, from) == "", "a good one first")
	check(ZipFiles.pack(from, good) != "" and ZipFiles.same(good, from) == "", "never over another zip")
	var bytes := FileAccess.get_file_as_bytes(good)
	var number := [0]
	var refused := func(changed: PackedByteArray, label: String) -> void:
		number[0] += 1
		var zip := trial.path_join("mauvais/%d.zip" % number[0])
		put(zip, changed)
		var to := fresh("mauvais/vers %d" % number[0])
		var why := ZipFiles.unpack(zip, to)
		check(not why.is_empty(), "%s: %s" % [label, why])
	for cut: int in [0, 10, bytes.size() / 2, bytes.size() - 1, bytes.size() - 22]:
		refused.call(bytes.slice(0, cut), "cut at %d" % cut)
	# Un seul octet changé, n'importe où : refusé, ou sans effet (un nombre écrit deux fois dans le zip) ; jamais un autre contenu.
	var wrong_content := 0
	var said := 0
	for turn in range(60):
		var broken := bytes.duplicate()
		var at := turn * bytes.size() / 60
		broken[at] = broken[at] ^ 0xff
		var zip := trial.path_join("mauvais/octet.zip")
		put(zip, broken)
		var to := fresh("mauvais/octet %d" % turn)
		if ZipFiles.unpack(zip, to) != "":
			said += 1
		elif seen(to, false) != seen(from, false):
			wrong_content += 1
	check(wrong_content == 0 and said > 50, "one byte changed: %d refused out of 60, never another content" % said)
	refused.call("ceci n'est pas un zip".to_utf8_buffer(), "not a zip")
	# Noms piégés, faits ailleurs : rien ne doit être écrit, même les bons fichiers d'à côté.
	var outside := seen(trial.path_join("mauvais"), false).size()
	for name: String in ["../dehors.txt", "a/../../dehors.txt", "..\\dehors.txt", "/dehors.txt", "C:/dehors.txt", "C:dehors.txt", "nul", "a/aux.txt", "a./b", "a /b", "a//b", "que?.txt", "MONDE.JSON", "monde.json/a"]:
		number[0] += 1
		var zip := trial.path_join("mauvais/%d.zip" % number[0])
		OS.execute("py", ["-3.13", "-I", "-c", "import zipfile,sys\nz=zipfile.ZipFile(sys.argv[1],'w');z.writestr('monde.json','ok');i=zipfile.ZipInfo('x');i.filename=sys.argv[2];z.writestr(i,'piege');z.close()", zip, name])
		var to := fresh("mauvais/vers %d" % number[0])
		var why := ZipFiles.unpack(zip, to)
		check(why.begins_with("Ce zip contient un nom") and seen(to).is_empty(), "a trapped name « %s »: %s" % [name, why.left(60)])
	check(not FileAccess.file_exists(trial.path_join("mauvais/dehors.txt")) and not FileAccess.file_exists("C:/dehors.txt") and seen(trial.path_join("mauvais"), false).size() > outside, "nothing is ever written outside")
	# Mot de passe, autre compression : le drapeau, ou la sorte, dans les deux listes.
	for change: Array in [[8, 1, ZipFiles.PASSWORD], [10, 12, ZipFiles.UNKNOWN]]:
		var other := bytes.duplicate()
		var at := other.size() - 22
		at = other.decode_u32(at + 16)
		other.encode_u16(at + change[0], other.decode_u16(at + change[0]) | change[1] if change[0] == 8 else change[1])
		number[0] += 1
		var zip := trial.path_join("mauvais/%d.zip" % number[0])
		put(zip, other)
		check(ZipFiles.look(zip).why == change[2], change[2])
	check(ZipFiles.look(trial.path_join("mauvais/absent.zip")).why == ZipFiles.NOT_THERE, "not there")
	check(ZipFiles.look(from).why == ZipFiles.NOT_THERE, "a folder is not a zip")
	var stop := [0]
	var to := fresh("mauvais/arrêté")
	check(ZipFiles.unpack(good, to, Callable(), func() -> bool:
		stop[0] += 1
		return stop[0] > 1) == ZipFiles.STOPPED, "stopped when asked")

# Des nombres faux et des noms faits exprès : refusés avant de prendre de la mémoire, et jamais une commande.
func _check_traps() -> void:
	var from := fresh("pièges/source")
	for index in range(3):
		say(from.path_join("%d.txt" % index), str(index))
	var good := trial.path_join("pièges/bon.zip")
	check(ZipFiles.pack(from, good) == "" and ZipFiles.whole(good) == "", "a good one first")
	var bytes := FileAccess.get_file_as_bytes(good)
	bytes.encode_u16(bytes.size() - 12, 1)
	var zip := trial.path_join("pièges/piège.zip")
	put(zip, bytes)
	check(ZipFiles.look(zip).why == ZipFiles.BROKEN, "it says 1 file, and there are 3: refused, never 2 forgotten")
	for numbers: Array in [[70000, 0x6000000000000000, 0x6000000000000000], [-5, 0, 0], [70000, 1 << 62, 0]]:
		var end := ZipFiles._end(70000, 0, 0)
		end.encode_u64(32, numbers[0])
		end.encode_u64(40, numbers[1])
		end.encode_u64(48, numbers[2])
		put(zip, end)
		check(ZipFiles.look(zip).why == ZipFiles.BROKEN, "impossible numbers: " + str(numbers))
	var one := func(name: String, size: int, packed: int) -> void:
		var item := {"name": name.to_utf8_buffer(), "date": 0, "size": size, "crc": 0, "packed": packed, "packed_as": 8, "offset": 0, "folder": false}
		var head := ZipFiles._head(item, false)
		var line := ZipFiles._head(item, true)
		put(zip, head + noise(packed) + line + ZipFiles._end(1, head.size() + packed, head.size() + packed + line.size()))
	one.call("petit.txt", 4000000000, 100)
	check(ZipFiles.look(zip).why == ZipFiles.BROKEN, "4 Go in 100 bytes: impossible")
	one.call("a/".repeat(30000) + "f", 0, 0)
	var memory := OS.get_static_memory_peak_usage()
	var why: String = ZipFiles.look(zip).why
	check(why.begins_with("L'adresse de") and OS.get_static_memory_peak_usage() - memory < 16 * 1048576, "one name with 30 000 folders: refused at once, %d Mo" % ((OS.get_static_memory_peak_usage() - memory) / 1048576))
	# Le 31 d'un mois : ni la veille, ni refusé. Un 31 février n'est qu'une date fausse.
	var day := func(month: int, number: int) -> int: return ZipFiles._date(12 << 11, 46 << 9 | month << 5 | number)
	check(day.call(12, 31) - day.call(12, 30) == 86400 and day.call(4, 30) - day.call(4, 29) == 86400 and day.call(3, 1) - day.call(2, 28) == 86400, "the last day of a month keeps its date")
	# Une apostrophe courbe ferme aussi un texte de PowerShell.
	for name: String in ["L’été", "‘a’‚b‛", "a’)) {}; exit; foreach ($x in (‘"]:
		var to := fresh("pièges/" + name)
		check(ZipFiles.unpack(good, to) == "" and FileAccess.get_modified_time(to.path_join("0.txt")) == FileAccess.get_modified_time(from.path_join("0.txt")), "opened in « %s »" % name.left(12))
		ZipFiles.put_dates(to, PackedStringArray(["1500000000\t" + to.path_join("0.txt")]))
		check(FileAccess.get_modified_time(to.path_join("0.txt")) == 1500000000, "its dates are set: a folder's name is never a command")

# Plus de fichiers que ce qu'un vieux zip peut compter.
func _check_many() -> void:
	var list := []
	for index in range(3):
		list.append({"name": ("%d.txt" % index).to_utf8_buffer(), "date": 1700000000, "size": 0, "crc": 0, "packed": 0, "packed_as": 0, "offset": 5000000000 if index == 2 else 0, "folder": false})
	var bytes := PackedByteArray()
	for item: Dictionary in list:
		bytes.append_array(ZipFiles._head(item, true))
	var zip := trial.path_join("beaucoup.zip")
	put(zip, bytes + ZipFiles._end(70000, 0, bytes.size()))
	var file := FileAccess.open(zip, FileAccess.READ)
	var found := {"files": [], "folders": [], "dates": {}, "size": 0, "longest": 0}
	check(ZipFiles._list(file, found) == ZipFiles.BROKEN and found.files.size() == 2, "a place after the end is refused: %d" % found.files.size())
	file.close()
	# Les fichiers eux-mêmes ne sont jamais écrits un par un sur le disque : ce serait une minute pour rien.
	var many := trial.path_join("nombreux.zip")
	var heads := []
	var end := []
	var offset := 0
	for index in range(66000):
		var item := {"name": ("%d/%d.bin" % [index / 1000, index]).to_utf8_buffer(), "date": 1700000000 + index, "size": 0, "crc": 0, "packed": 0, "packed_as": 0, "offset": offset, "folder": false}
		heads.append(ZipFiles._head(item, false))
		end.append(ZipFiles._head(item, true))
		offset += heads[-1].size()
	var out := FileAccess.open(many, FileAccess.WRITE)
	for part: PackedByteArray in heads + end:
		out.store_buffer(part)
	out.store_buffer(ZipFiles._end(66000, offset, out.get_position()))
	out.close()
	var look := ZipFiles.look(many)
	check(look.why == "" and look.files.size() == 66000 and look.files[-1].name == "65/65999.bin" and look.files[-1].date == 1700065999, "66 000 files: all of them")
	check(by_python(many).size() == 66000, "another program finds them all")
	# Un vieux programme écrit alors 66 000 - 65 536 : 464 fichiers, et tous les autres étaient oubliés.
	var bytes_of_old := FileAccess.get_file_as_bytes(many)
	bytes_of_old = bytes_of_old.slice(0, bytes_of_old.size() - 98)
	var last := ZipFiles._end(464, offset, bytes_of_old.size())
	put(many, bytes_of_old + last)
	look = ZipFiles.look(many)
	check(look.why == "" and look.files.size() == 66000, "written by an old program that counts to 65 535: all of them too: %d" % look.files.size())
