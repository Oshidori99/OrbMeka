extends SceneTree
# 0.1.3.6 (demande de l'utilisateur) : « Tout sauvegarder » (scripts/launcher/backup.gd) : contenu exact, sources jamais touchées, liens jamais suivis, programme
# tué à chaque étape, fichier tenu, disque plein, monde changé pendant la copie, « Arrêter ». Tout dans un dossier d'essai ; aucun autre programme du jeu.
# « -- --mesure » : seulement le temps et la taille avec 60 mondes.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Backup = preload("res://scripts/launcher/backup.gd")
const Essais = preload("res://tools/essais.gd")
var checks := 0
var failures := 0
var trial := ""
# Court : une sauvegarde ajoute une quarantaine de lettres aux adresses, et _check_address en compte.
var trial_name := "sv%d" % OS.get_process_id()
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
		print("RESULT: 0 sauvegarde complete checks, 0 failures")
		quit()
		return
	var real := OS.get_environment("APPDATA")
	trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
	# Chaque monde d'essai vient d'être écrit : attendre à chaque fois prendrait deux minutes (_check_same_second l'essaie).
	Backup.calm = 0.0
	if "--mesure" in OS.get_cmdline_user_args():
		_measure()
	else:
		for part: Callable in [_check_nowhere, _check_content, _check_links, _check_killed, _check_held, _check_room, _check_changes, _check_same_second, _check_drafts, _check_erase, _check_remove, _check_stop, _check_address, _check_name]:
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
	print("RESULT: %d sauvegarde complete checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# --- Outils ---

func put(path: String, words: String) -> void:
	if not Essais.dedans(path, trial):
		check(false, "written only in the trial folder: « %s »" % path)
		return
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(words)
	file.close()

func remove(path: String) -> void:
	if Essais.dedans(path, trial):
		DirAccess.remove_absolute(path)

func text(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "(absent)"

# {adresse: empreinte, avec la date si dated} ; un dossier finit par « / », un lien par « @ » (jamais suivi).
func seen(place: String, dated := false, inside := "") -> Dictionary:
	var result := {}
	var here := place.path_join(inside) if not inside.is_empty() else place
	var dir := DirAccess.open(here) if DirAccess.dir_exists_absolute(here) else null
	if dir == null:
		return result
	dir.include_hidden = true
	for name in dir.get_files():
		var file := here.path_join(name)
		result[inside.path_join(name)] = FileAccess.get_md5(file) + (" %d" % FileAccess.get_modified_time(file) if dated else "")
	for name in dir.get_directories():
		if dir.is_link(name):
			result[inside.path_join(name) + "@"] = ""
		else:
			result[inside.path_join(name) + "/"] = ""
			result.merge(seen(place, dated, inside.path_join(name)))
	return result

func without(all: Dictionary, starts: Array) -> Dictionary:
	var result := {}
	for name: String in all:
		if not starts.any(func(start: String) -> bool: return name.begins_with(start)):
			result[name] = all[name]
	return result

func forget() -> void:
	Instances._stay_in("")
	Instances.common = ""
	Instances.root = ""
	Instances.chosen = ""
	Instances.after = ""
	Instances.news = ""
	Instances.last_error = ""
	Instances.alone = false
	Launcher.root = usual_root
	Launcher.home = ""
	Launcher.notes = ""

# Les données d'un joueur qui ouvre le jeu : « Mon jeu » est faite, avec ses liens, et ouverte ici.
func player(name: String) -> String:
	forget()
	var home := trial.path_join(name)
	OS.set_environment("APPDATA", home.replace("/", "\\"))
	DirAccess.make_dir_recursive_absolute(home.path_join(Instances.TAIL))
	Instances.begin()
	return Instances.root.path_join("Mon jeu")

# Les mêmes, sans ouvrir le jeu.
func simple(name: String) -> String:
	forget()
	Instances.common = trial.path_join(name).path_join(Instances.TAIL)
	Instances.root = Instances.common.get_base_dir().path_join(Instances.FOLDER)
	var mine := Instances.root.path_join("Mon jeu")
	put(Instances.common.path_join("worlds.json"), "{}")
	put(mine.path_join(Instances.NOTE), "{\"version\": \"0.1.3.6\"}")
	world(mine.path_join("mondes/Lac"))
	world(mine.path_join("mondes/Pré"))
	DirAccess.make_dir_recursive_absolute(home().get_base_dir())
	return mine

func world(path: String) -> void:
	for file: String in ["monde.json", "joueur.json", "zones/zone_0_0_0.bin"]:
		put(path.path_join(file), path + file)

func home() -> String:
	return Instances.common.get_base_dir().path_join(Backup.FOLDER)

func drafts() -> Array:
	return Folders.names_in(home()).filter(func(name: String) -> bool: return name.begins_with("."))

func paths() -> Array:
	return Backup.made().map(func(item: Dictionary) -> String: return item.path)

# Un autre programme qui ne laisse personne lire ce fichier, jusqu'à let_go.
func hold(path: String) -> int:
	var sign := trial.path_join("tenu.txt")
	remove(sign)
	var names := [path, sign].map(func(each: String) -> String: return "'%s'" % each.replace("/", "\\").replace("'", "''"))
	var pid := OS.create_process("powershell.exe", ["-NoProfile", "-Command", "$held = [IO.File]::Open(%s, 'Open', 'ReadWrite', 'None'); Set-Content -LiteralPath %s 'oui'; Start-Sleep 60" % names])
	var start := Time.get_ticks_msec()
	while not FileAccess.file_exists(sign) and Time.get_ticks_msec() - start < 20000:
		OS.delay_msec(20)
	return pid

func let_go(pid: int) -> void:
	OS.kill(pid)
	OS.delay_msec(300)

# Comme si rien n'y avait bougé depuis une heure.
func grow_old(places: Array) -> void:
	var list := ", ".join(places.filter(func(path: String) -> bool: return Essais.dedans(path, trial)).map(func(path: String) -> String: return "'%s'" % path.replace("'", "''")))
	OS.execute("powershell", ["-NoProfile", "-Command", "$old = (Get-Date).AddHours(-1); foreach ($place in @(%s)) { Get-ChildItem -LiteralPath $place -Recurse -Force | ForEach-Object { $_.LastWriteTime = $old }; (Get-Item -LiteralPath $place -Force).LastWriteTime = $old }" % list])

# Rien de gardé, rien en trop, et la raison est dite.
func refused(path: String, why: String, kept: Dictionary, label: String) -> void:
	check(path.is_empty() and why in Backup.last_error and drafts().is_empty() and seen(home(), true) == kept, "%s (« %s »)" % [label, Backup.last_error])

# --- Essais ---

func _check_nowhere() -> void:
	forget()
	check(Backup.folder().is_empty() and Backup.size() == 0 and Backup.made().is_empty() and Backup.make().is_empty() and Backup.last_error == Backup.NOWHERE, "without instances: nothing, and never an address at the root of the project")
	simple("vide")
	remove(Instances.common.path_join("worlds.json"))
	DirAccess.rename_absolute(Instances.root, trial.path_join("vide/ailleurs"))
	check(Backup.make().is_empty() and Backup.last_error == Backup.NOTHING and not DirAccess.dir_exists_absolute(home()), "nothing to back up: said, no empty backup")
	# Une instance encore dans l'ancien dossier (instances.gd : _bring), l'autre dans le nouveau : les deux, où que soit ce programme.
	simple("deux")
	var old := Instances.common.get_base_dir().path_join(Instances.OLD_FOLDER)
	put(old.path_join("Test/instance.json"), "{\"version\": \"0.1.3.5\"}")
	world(old.path_join("Test/mondes/Vallée"))
	for place: String in [Instances.root, old]:
		var other := old if place != old else Instances.root
		Instances.root = place
		var path := Backup.make()
		check(seen(path.path_join("instances")) == seen(place) and seen(path.path_join(Backup.OTHERS_PART)) == seen(other) and not DirAccess.dir_exists_absolute(path.path_join("bureau/instances")), "instances in two folders: both are saved, once each " + Backup.last_error)
		check(text(path.path_join(Backup.README)).contains(other.trim_prefix(Instances.common.get_base_dir() + "/").replace("/", "\\")), "and where they were is said")

	# Ce que les versions d'avant ont mis de côté, et que le jeu déplacera au départ suivant (instances.gd : _bring).
	var aside := Instances.common.get_base_dir().path_join(Instances.OLD_ASIDE)
	DirAccess.make_dir_recursive_absolute(aside)
	var size := Backup.size()
	check(not DirAccess.dir_exists_absolute(Backup.make().path_join(Backup.FOUND_PART)), "nothing put aside: no empty part for it")
	world(aside.path_join("2026-12-25T10-00-00/mondes/Égaré"))
	put(aside.path_join("cache/à lire.txt"), "à moi")
	var before := seen(aside, true)
	var saved := Backup.make()
	check(seen(saved.path_join(Backup.FOUND_PART)) == seen(aside) and seen(saved.path_join(Backup.FOUND_PART)).has("2026-12-25T10-00-00/mondes/Égaré/monde.json") and seen(aside, true) == before, "what an older version put aside: saved, exactly, and not moved " + Backup.last_error)
	check(Backup.size() == size + 4 * Backup.BLOCK and int(Folders.read(saved.path_join(Backup.NOTE)).get("taille", 0)) == Backup.size(), "and counted in the size")
	check("- a-retrouver : " in text(saved.path_join(Backup.README)) and "(OrbMeka-versions\\OrbMeka-a-retrouver)" in text(saved.path_join(Backup.README)), "LISEZ-MOI.txt says where it was")
	var away := trial.path_join("mis de côté")
	if Essais.dedans(aside, trial) and Essais.dedans(away, trial):
		DirAccess.rename_absolute(aside, away)
	Instances._link(aside, away)
	before = seen(away, true)
	saved = Backup.make()
	check(not saved.is_empty() and Backup.size() == size and not DirAccess.dir_exists_absolute(saved.path_join(Backup.FOUND_PART)) and Backup.made()[0].links == ["OrbMeka-a-retrouver"] and seen(away, true) == before, "a link in its place: said, never followed %s" % Backup.last_error)
	remove(aside)

func _check_content() -> void:
	var mine := player("c")
	var common := Instances.common
	var others := common.get_base_dir()
	check(Instances.here == mine and FileAccess.file_exists(mine.path_join("launcher/%s-%d.txt" % [Folders.OPEN_FILE, OS.get_process_id()])), "« Mon jeu » is open here")
	# Le dossier OrbMeka.
	put(common.path_join("worlds.json"), "{\"worlds\": []}")
	for name: String in ["mondes/Vieux", "mondes/logs", "mondes/cache", "mondes-versions/Ancien"]:
		world(common.path_join(name))
	put(common.path_join("parametres/video.json"), "{}")
	put(common.path_join(".caché/secret.txt"), "à moi")
	put(common.path_join("vide.txt"), "")
	put(common.path_join("launcher/bibliotheque.json"), "{}")
	put(common.path_join("launcher/versions/à moi.txt"), "à moi")
	put(mine.path_join("launcher/%s-notes.txt" % Folders.OPEN_FILE), "à moi")
	DirAccess.make_dir_recursive_absolute(common.path_join("mondes-securises"))
	for file: String in ["launcher/0.1.3.5/OrbMeka.exe", "launcher/0.1.3.4-en-cours/OrbMeka.zip", "shader_cache/x/a.bin", "vulkan/b.bin", "cache/graines/12.bin", "logs/godot.log"]:
		put(common.path_join(file), "refait tout seul")
	# Les instances : à la racine, dans un dossier, sans sa fiche ; et un brouillon de « Mon jeu ».
	for name: String in ["mondes/Lac", "mondes/En famille/Été", "mondes/shader_cache", "mondes/versions-du-jeu", "mondes/versions", "copie-des-mondes/Lac/une copie"]:
		world(mine.path_join(name))
	put(mine.path_join(".notes/à lire.txt"), "à moi")
	put(mine.path_join("launcher/retour.json"), "{}")
	put(mine.path_join("launcher/%s-1.txt" % Folders.OPEN_FILE), "")
	var course := Instances.root.path_join("Famille/Course")
	put(course.path_join(Instances.NOTE), "{\"version\": \"0.1.3.5\"}")
	var lost := Instances.root.path_join("Perdue")
	var not_one := Instances.root.path_join("Famille/logs")
	put(not_one.path_join(Instances.NOTE), "{\"version\": \"0.1.3.6\"}")
	for path: String in [course, lost, not_one]:
		world(path.path_join("mondes/Forêt"))
	for path: String in [mine, course, lost]:
		for place: String in Instances.ALL_VERSIONS:
			put(path.path_join(place).path_join("0.1.3.6/OrbMeka.exe"), "programme")
		put(path.path_join("logs/godot.log"), "journal")
		put(path.path_join("cache/graines/1.bin"), "plan")
	world(Instances.root.path_join(Instances.DRAFT + "77/mondes/Brouillon"))
	# À côté.
	Instances._make_own_folders()
	put(others.path_join("OrbMeka-bureau/applications/poubelle/poubelle.json"), "{}")
	put(others.path_join("OrbMeka-bureau/applications/poubelle/contenu/1/Jeté/monde.json"), "jeté")
	put(others.path_join("OrbMeka-bureau/applications/launcher/contenu/sauvegardes/à lui.json"), "réglage")
	# 0.1.4 : ce que le jeu jette, et ses sauvegardes de partie, se refont ou sont déjà jetés ; ses qualités vidéo et l'heure d'un monde comptent. Un monde peut avoir ce nom.
	put(others.path_join("OrbMeka-bureau/applications/poubelle/contenu-du-jeu/1/Jeté/monde.json"), "jeté")
	put(mine.path_join("sauvegardes-de-partie/12/1/sauvegarde.json"), "{}")
	put(mine.path_join("sauvegardes-de-partie/12/contenu/abc"), "refait tout seul")
	world(mine.path_join("mondes/sauvegardes-de-partie"))
	put(mine.path_join("mondes/Lac/temps.json"), "{}")
	put(mine.path_join("mondes/Lac/inventaire-repris.json"), "{}")
	put(mine.path_join("parametres/video/qualites/Portable/Nuit.json"), "{}")
	put(others.path_join("OrbMeka-bureau/sauvegardes/avant-reparation/2026/a-retrouver.json"), "gardé")
	# OrbMeka Bureau (0.1.3.9) se retélécharge ; un dossier du même nom ailleurs, lui, compte.
	for file: String in ["programme/OrbMeka-Bureau.exe", "programme/place.json", "programme/versions/0.2/OrbMeka-Bureau.exe", "moteur/logs/godot.log", "moteur/shader_cache/a.bin"]:
		put(others.path_join("OrbMeka-bureau").path_join(file), "bureau")
	put(others.path_join("OrbMeka-bureau/applications/launcher/programme/à lui.json"), "réglage")
	world(mine.path_join("mondes/programme"))
	world(mine.path_join("mondes/moteur"))

	var base := common.get_base_dir()
	var before := seen(base, true)
	var told := []
	var wanted := Backup.size()
	var path := Backup.make(func(done: int, total: int) -> void: told.append([done, total]))
	var after := seen(base, true)
	var made := path.trim_prefix(base + "/")
	check(not path.is_empty() and Backup.last_error.is_empty() and path.begins_with(home() + "/20") and path.get_file().contains(" - version " + Launcher.current_version()), "made: « %s »" % path.get_file())
	check(without(after, ["OrbMeka-bureau/sauvegardes/completes"]) == without(before, ["OrbMeka-bureau/sauvegardes/completes"]), "what is copied did not move: same files, same dates, same links")
	check(seen(path.path_join("OrbMeka")) == without(seen(common), ["launcher/0.", "launcher/liens", "shader_cache", "vulkan", "cache", "logs"]), "the folder of the old versions, exactly")
	var skipped := [Instances.DRAFT]
	for name: String in ["Mon jeu", "Famille/Course", "Perdue"]:
		for each: String in Instances.ALL_VERSIONS + ["shader_cache", "vulkan", "cache", "logs", "launcher/ouverte-1.txt", "launcher/ouverte-%d.txt" % OS.get_process_id()]:
			skipped.append(name + "/" + each)
	skipped.append("Mon jeu/sauvegardes-de-partie")
	var there := seen(path.path_join("instances"))
	check(there == without(seen(Instances.root), skipped), "every instance, exactly")
	check(there.has("Mon jeu/mondes/shader_cache/monde.json") and there.has("Mon jeu/mondes/versions-du-jeu/zones/zone_0_0_0.bin") and there.has("Mon jeu/mondes/versions/monde.json") and there.has("Mon jeu/launcher/ouverte-notes.txt") and FileAccess.file_exists(path.path_join("OrbMeka/launcher/versions/à moi.txt")) and there.has("Famille/logs/mondes/Forêt/monde.json") and there.has("Mon jeu/.notes/à lire.txt")
		and FileAccess.file_exists(path.path_join("OrbMeka/mondes/logs/monde.json")) and FileAccess.file_exists(path.path_join("OrbMeka/mondes/cache/monde.json")) and DirAccess.dir_exists_absolute(path.path_join("OrbMeka/mondes-securises")), "a world or an instance with the name of something left out, a name in « . », an empty folder: all there")
	check(seen(path.path_join("bureau")) == without(seen(others.path_join("OrbMeka-bureau")), ["instances", "sauvegardes", "programme", "moteur", "applications/poubelle/contenu", "applications/poubelle/contenu-du-jeu"]) and FileAccess.file_exists(path.path_join("bureau/applications/launcher/programme/à lui.json")) and there.has("Mon jeu/mondes/programme/monde.json") and there.has("Mon jeu/mondes/moteur/monde.json") and FileAccess.file_exists(path.path_join("bureau/applications/launcher/contenu/sauvegardes/à lui.json")), "the desk, exactly, without what is in the Poubelle nor the backups")
	check(["mondes/sauvegardes-de-partie/monde.json", "mondes/Lac/temps.json", "mondes/Lac/inventaire-repris.json", "parametres/video/qualites/Portable/Nuit.json"].all(func(name: String) -> bool: return there.has("Mon jeu/" + name)), "the new files of the 0.1.4 are in it")
	var top := Folders.names_in(path) + Folders.names_in(path, true)
	top.sort()
	check(top == [Backup.README, "OrbMeka", "bureau", "instances", Backup.NOTE], "nothing else in it: %s" % [top])
	check(not after.keys().any(func(name: String) -> bool: return name.begins_with(made) and (name.ends_with(".exe") or name.ends_with(".zip") or name.ends_with(".log") or name.contains("Jeté") or name.contains("a-retrouver"))), "no program, no log, nothing of the trash")
	var note := Folders.read(path.path_join(Backup.NOTE))
	var count := 0
	for part: String in ["OrbMeka", "instances", "bureau"]:
		count += seen(path.path_join(part)).keys().filter(func(name: String) -> bool: return not name.ends_with("/")).size()
	check(note.version == Launcher.current_version() and int(note.taille) == wanted and wanted > 0 and int(note.fichiers) == count and note.liens == [], "its note: version, size (%d), files (%d)" % [wanted, count])
	var words := text(path.path_join(Backup.README))
	check("Ferme toutes les fenêtres d'OrbMeka" in words and "OrbMeka-bureau\\instances pour « instances »" in words and "Ne remplace jamais tout" in words and words.count("\n") == words.count("\r\n"), "LISEZ-MOI.txt says how to put something back")
	var steps := ["\r\n3. Copie", "Ce monde y est encore ? Donne d'abord un autre nom au dossier qui est là-bas", "N'accepte jamais de remplacer ses fichiers", "\r\n4. "].map(func(part: String) -> int: return words.find(part))
	check(steps[0] > 0 and range(1, 4).all(func(at: int) -> bool: return steps[at] > steps[at - 1]), "and, at step 3, what to do with a world that is still there: %s" % [steps])
	var rises := range(1, told.size()).all(func(at: int) -> bool: return told[at][0] >= told[at - 1][0])
	check(not told.is_empty() and rises and told[-1] == [wanted, wanted], "the progress goes up to the end (%d times)" % told.size())
	check(Backup.size() == wanted, "the backups are not in the next one")
	# La même minute, ou presque.
	var first := seen(path, true)
	var second := Backup.make()
	var third := Backup.make()
	check([path, second, third].all(func(each: String) -> bool: return DirAccess.dir_exists_absolute(each)) and second != path and third != second and (second.get_file() == path.get_file() + " (2)" or second.get_file().left(16) != path.get_file().left(16)), "again in the same minute: « %s », « %s »" % [second.get_file(), third.get_file()])
	check(seen(path, true) == first and without(seen(second), [Backup.NOTE, Backup.README]) == without(seen(third), [Backup.NOTE, Backup.README]), "the first one did not move")
	var list := Backup.made()
	check(paths() == [third, second, path] and list[2].size == wanted and list[2].version == Launcher.current_version() and list[2].date.length() == 19, "the list, the newest first")
	# Ce qui n'est pas une sauvegarde finie n'est pas dans la liste.
	DirAccess.make_dir_absolute(home().path_join("à moi"))
	put(home().path_join(Backup.DRAFT + "5/sauvegarde.json"), "{\"version\": \"1\"}")
	check(Backup.made().size() == 3, "neither a draft nor a folder of the player in the list")

func _check_links() -> void:
	var mine := simple("l")
	var away := trial.path_join("ailleurs")
	world(away.path_join("mondes/Loin"))
	put(away.path_join(Instances.NOTE), "{}")
	Instances._link(mine.path_join("mondes/Relié"), away.path_join("mondes"))
	Instances._link(Instances.root.path_join("Autre disque"), away)
	var before := seen(trial, true)
	var path := Backup.make()
	var links: Array = Backup.made()[0].links
	links.sort()
	check(not path.is_empty() and links == ["Autre disque", "Mon jeu › mondes › Relié"] and not seen(path).keys().any(func(name: String) -> bool: return name.contains("Loin") or name.contains("Relié") or name.contains("Autre disque")), "a link is never followed: %s" % [links])
	check("- Mon jeu › mondes › Relié" in text(path.path_join(Backup.README)), "and LISEZ-MOI.txt says what is not there")
	check(without(seen(trial, true), ["l/Godot/app_userdata/OrbMeka-bureau/sauvegardes/completes"]) == before, "nothing moved behind it")
	# Le dossier des sauvegardes, ou celui des instances, est un lien.
	simple("l2")
	DirAccess.make_dir_recursive_absolute(away.path_join("vide"))
	Instances._link(home(), away.path_join("vide"))
	check(Backup.make().is_empty() and "est un lien" in Backup.last_error and Folders.names_in(away.path_join("vide")).is_empty(), "the folder of the backups is a link: refused (« %s »)" % Backup.last_error)
	remove(home())
	Instances.root = Instances.root.get_base_dir().path_join("Lien")
	Instances._link(Instances.root, away)
	check(Backup.make().is_empty() and "est un lien" in Backup.last_error and not DirAccess.dir_exists_absolute(home()), "the folder of the instances is a link: refused, rather than a backup without them")

# Le programme est tué après chaque étape : jamais une sauvegarde à moitié faite sous un vrai nom.
func _check_killed() -> void:
	var mine := simple("t")
	var first := Backup.make()
	var kept := seen(first, true)
	var saves := ["Godot/app_userdata/OrbMeka-bureau/sauvegardes/completes"]
	var before := without(seen(trial.path_join("t"), true), saves)
	var steps := ["draft", "read", "file", "copied", "note", "readme", "released"]
	for step: String in steps:
		Backup.at_step = func(name: String, _path: String) -> bool: return name == step
		var path := Backup.make()
		check(path.is_empty() and paths() == [first] and seen(first, true) == kept, "killed at « %s »: no new backup, the old one is intact" % step)
	check(drafts().size() == steps.size(), "only drafts are left: %s" % [drafts()])
	Backup.at_step = func(name: String, _path: String) -> bool: return name == "named"
	Backup.make()
	Backup.at_step = Callable()
	var all := paths()
	check(all.size() == 2 and seen(all[0].path_join("instances")) == seen(Instances.root), "killed just after its name: it is whole")
	check(without(seen(trial.path_join("t"), true), saves) == before and FileAccess.file_exists(mine.path_join("mondes/Lac/monde.json")), "what is copied never moved")
	check(not Backup.make().is_empty() and drafts().size() == steps.size(), "the next one works, the drafts of less than 10 minutes stay")
	grow_old(drafts().map(func(name: String) -> String: return home().path_join(name)))
	check(not Backup.make().is_empty() and drafts().is_empty() and paths().size() == 4 and seen(first, true) == kept, "later, they go; never a finished one")

func _check_held() -> void:
	var mine := simple("h")
	Backup.make()
	var kept := seen(home(), true)
	var pid := hold(mine.path_join("mondes/Lac/zones/zone_0_0_0.bin"))
	refused(Backup.make(), "« Mon jeu › mondes › Lac › zones › zone_0_0_0.bin » est utilisé par un autre programme", kept, "a file held by another program: said")
	let_go(pid)
	check(not Backup.make().is_empty(), "let go: it works again")
	kept = seen(home(), true)
	# Un autre programme range les mondes de cette instance.
	var sign := mine.path_join("launcher/%s-1.txt" % Folders.TURN_FILE)
	put(sign, "")
	var turn := FileAccess.open(sign, FileAccess.READ)
	refused(Backup.make(), "en train d'être rangés", kept, "worlds being arranged by another program: refused")
	turn.close()
	# Il commence pendant la copie.
	var late := {}
	Backup.at_step = func(name: String, _path: String) -> bool:
		if name == "file" and late.is_empty():
			put(sign, "")
			late.file = FileAccess.open(sign, FileAccess.READ)
		return false
	refused(Backup.make(), "en train d'être rangés", kept, "arranging starts during the copy: refused too")
	late.file.close()
	Backup.at_step = Callable()
	# Laissé par un programme arrêté, et Windows ne laisse rien effacer là : ce n'est pas la faute d'une autre fenêtre.
	put(sign, "")
	blocked(sign.get_base_dir(), true)
	var made := Backup.make()
	blocked(sign.get_base_dir(), false)
	refused(made, "Windows empêche OrbMeka d'écrire dans « Mon jeu »", kept, "Windows refuses: no other program is blamed")
	check(not Backup.make().is_empty(), "allowed again: it works")

# Windows ne laisse plus rien écrire ni effacer dans ce dossier, puis de nouveau.
func blocked(place: String, on: bool) -> void:
	if Essais.dedans(place, trial):
		OS.execute("icacls.exe", [place, "/deny", "*S-1-1-0:(OI)(CI)(WD,AD,DE,DC)"] if on else [place, "/remove:d", "*S-1-1-0"])

func _check_room() -> void:
	var mine := simple("p")
	Backup.free_space = func() -> int: return 10 * 1048576
	check(Backup.make().is_empty() and "Il manque 191 Mo" in Backup.last_error and not DirAccess.dir_exists_absolute(home()), "not enough room: nothing is written (« %s »)" % Backup.last_error)
	Backup.free_space = func() -> int: return Backup.size() + Backup.MARGIN
	check(not Backup.make().is_empty(), "just enough room")
	var kept := seen(home(), true)
	# Le disque se remplit pendant la copie : la fin d'un fichier manque.
	var room := {"left": 1 << 40}
	Backup.free_space = func() -> int: return room.left
	Backup.at_step = func(name: String, path: String) -> bool:
		if name == "read" and path.ends_with("Pré/zones/zone_0_0_0.bin"):
			put(home().path_join(drafts()[0]).path_join("instances/Mon jeu/mondes/Pré/zones/zone_0_0_0.bin"), "cou")
			room.left = 0
		return false
	refused(Backup.make(), "Il manque", kept, "the disk fills up during the copy: the draft goes")
	Backup.at_step = func(name: String, _path: String) -> bool:
		if name == "copied":
			remove(home().path_join(drafts()[0]).path_join("instances/Mon jeu/mondes/Lac/monde.json"))
		return false
	room.left = 1 << 40
	refused(Backup.make(), "Mon jeu › mondes › Lac › monde.json", kept, "a file missing at the end: no backup")
	check(text(mine.path_join("mondes/Lac/monde.json")) != "(absent)", "the real one is there")

func _check_changes() -> void:
	var mine := simple("m")
	var lake := mine.path_join("mondes/Lac/zones/zone_0_0_0.bin")
	var state := {"times": 0}
	# Pendant sa propre copie.
	Backup.at_step = func(name: String, path: String) -> bool:
		if name == "read" and path == lake and state.times == 0:
			state.times += 1
			put(lake, "enregistré pendant la copie")
		return false
	var path := Backup.make()
	check(text(path.path_join("instances/Mon jeu/mondes/Lac/zones/zone_0_0_0.bin")) == "enregistré pendant la copie" and state.times == 1, "a file saved during its own copy: copied again")
	# Une fois déjà copié ; un monde de plus, un autre parti.
	state.times = 0
	Backup.at_step = func(name: String, file: String) -> bool:
		if name == "file" and file.ends_with("Pré/zones/zone_0_0_0.bin") and state.times == 0:
			state.times += 1
			put(lake, "enregistré après sa copie")
			world(mine.path_join("mondes/Neuf"))
			for each: String in ["Pré/zones/zone_0_0_0.bin", "Pré/zones", "Pré/monde.json", "Pré/joueur.json", "Pré"]:
				remove(mine.path_join("mondes").path_join(each))
		return false
	path = Backup.make()
	var there := seen(path.path_join("instances"))
	check(state.times == 1 and there == seen(Instances.root) and there.has("Mon jeu/mondes/Neuf/monde.json") and not there.has("Mon jeu/mondes/Pré/"), "worlds saved, made and removed during the copy: the backup is like them at the end")
	# Sans arrêt.
	var kept := seen(home(), true)
	state.times = 0
	Backup.at_step = func(name: String, file: String) -> bool:
		if name == "read" and file == lake:
			state.times += 1
			put(lake, "encore %d" % state.times)
		return false
	refused(Backup.make(), "change sans arrêt", kept, "a file that never stops changing: said")
	check(state.times == 3, "after 3 times")
	state.times = 0
	Backup.at_step = func(name: String, file: String) -> bool:
		if name == "file" and file == lake:
			state.times += 1
			put(lake, "a".repeat(state.times))
		return false
	refused(Backup.make(), "change sans arrêt", kept, "the same, between two looks")

# 0.1.3.7 (#470) : enregistré deux fois dans la même seconde, à la même taille : la date et la taille ne disent rien.
func _check_same_second() -> void:
	var mine := simple("d")
	var lake := mine.path_join("mondes/Lac")
	var files := ["zones/zone_0_0_0.bin", "joueur.json"]
	var save := func(number: int) -> void:
		for file: String in files:
			put(lake.path_join(file), "enregistrement %d" % number)
	var state := {"times": 0, "same": false}
	Backup.at_step = func(name: String, path: String) -> bool:
		# Entre les deux fichiers du même monde : le premier est déjà copié, pas l'autre.
		if name == "file" and path == lake.path_join(files[0]) and state.times == 0:
			state.times += 1
			var before := files.map(func(file: String) -> int: return FileAccess.get_modified_time(lake.path_join(file)))
			save.call(2)
			state.same = before == files.map(func(file: String) -> int: return FileAccess.get_modified_time(lake.path_join(file)))
		return false
	var path := ""
	for time in range(10):
		state.times = 0
		# Au début d'une seconde, pour y tenir en entier.
		while fmod(Time.get_unix_time_from_system(), 1.0) > 0.1:
			OS.delay_msec(5)
		save.call(1)
		path = Backup.make()
		if state.same:
			break
	var there := files.map(func(file: String) -> String: return text(path.path_join("instances/Mon jeu/mondes/Lac").path_join(file)))
	check(state.same and there == ["enregistrement 2", "enregistrement 2"], "saved twice in the same second, at the same size: never two moments of a world mixed: %s %s" % [there, Backup.last_error])
	# Un enregistrement commencé pendant la copie, et fini juste après : attendu.
	state.times = 0
	var threads := []
	Backup.calm = 1.0
	Backup.at_step = func(name: String, file: String) -> bool:
		if name == "file" and file == lake.path_join(files[0]) and state.times == 0:
			state.times += 1
			put(file, "enregistrement 3")
			var thread := Thread.new()
			thread.start(func() -> void:
				OS.delay_msec(600)
				put(lake.path_join(files[1]), "enregistrement 3"))
			threads.append(thread)
		return false
	path = Backup.make()
	for thread: Thread in threads:
		thread.wait_to_finish()
	there = files.map(func(file: String) -> String: return text(path.path_join("instances/Mon jeu/mondes/Lac").path_join(file)))
	check(there == ["enregistrement 3", "enregistrement 3"], "a world still saving at the end of the copy: the backup waits for it: %s" % [there])
	# Rien ne s'est écrit pendant la copie : aucune attente.
	Backup.at_step = Callable()
	OS.delay_msec(1100)
	var start := Time.get_ticks_msec()
	Backup.make()
	check(Time.get_ticks_msec() - start < 900, "nothing saved meanwhile: no wait (%d ms)" % (Time.get_ticks_msec() - start))
	Backup.calm = 0.0

func _check_drafts() -> void:
	simple("b")
	var draft := func(name: String) -> String:
		var path := home().path_join(name)
		put(path.path_join("instances/Mon jeu/monde.json"), "{}")
		return path
	var old: String = draft.call(Backup.DRAFT + "11")
	var recent: String = draft.call(Backup.DRAFT + "12")
	var used: String = draft.call(Backup.DRAFT + "13")
	var other: String = draft.call("en-cours-14")
	var close: String = draft.call(".en-cours")
	var away := trial.path_join("loin")
	put(away.path_join("à moi.txt"), "à moi")
	Instances._link(old.path_join("lien"), away)
	var linked := home().path_join(Backup.DRAFT + "15")
	Instances._link(linked, away)
	put(used.path_join(Backup.HOLD + "-1.txt"), "")
	var file := FileAccess.open(used.path_join(Backup.HOLD + "-1.txt"), FileAccess.READ)
	grow_old([old, used, other, close, away])
	check(not Backup.make().is_empty() and not DirAccess.dir_exists_absolute(old) and text(away.path_join("à moi.txt")) == "à moi", "an old draft goes, a link in it alone")
	check([recent, used, other, close].all(func(path: String) -> bool: return text(path.path_join("instances/Mon jeu/monde.json")) == "{}") and Instances._is_link(linked), "never a recent one, one still used, a link, or another name")
	file.close()
	remove(linked)

# Seulement les réponses : rien n'est effacé ici.
func _check_erase() -> void:
	simple("e")
	var path := Backup.make()
	var draft := home().path_join(Backup.DRAFT + "1")
	check([draft, draft.path_join("instances/a.bin")].all(Backup._may_erase), "a draft can be erased")
	var wrong := ["", "/", ".", "res://", "user:/" + "/", home(), home() + "/", home().path_join(Backup.DRAFT), path, path.path_join("instances"), draft + "/../../x", draft + "/..", draft + "/", Instances.root, Instances.common, Backup.FOLDER, "x/" + draft]
	check(not wrong.any(Backup._may_erase), "nothing else, and never an empty address")
	Instances.common = ""
	check(not ["", draft, "OrbMeka-bureau/sauvegardes/completes/.en-cours-1"].any(Backup._may_erase), "nothing at all without instances")

# 0.1.3.10 (#458) : une sauvegarde finie, supprimée par le joueur dans « Stockage ».
func _check_remove() -> void:
	simple("r")
	var first := Backup.make()
	var second := Backup.make()
	var kept := seen(second, true)
	var sources := without(seen(Instances.common, true), [])
	for path: String in ["", "res://", home(), first.path_join("OrbMeka"), first + "/", Instances.common, Instances.root]:
		check(not Backup.remove(path), "refused: « %s »" % path.get_file())
	# Tenue par un autre programme : elle reste entière.
	var all := seen(first, true)
	var held := FileAccess.open(first.path_join(Backup.NOTE), FileAccess.READ)
	check(not Backup.remove(first) and seen(first, true) == all and drafts().is_empty() and Backup.last_error.contains(first.get_file()), "in use: nothing changes, and it says so: " + Backup.last_error)
	held.close()
	check(Backup.remove(first) and not DirAccess.dir_exists_absolute(first) and drafts().is_empty(), "removed")
	check(seen(second, true) == kept and seen(Instances.common, true) == sources and paths() == [second], "the other one and the originals did not move")

func _check_stop() -> void:
	var mine := simple("s")
	var first := Backup.make()
	var kept := seen(home(), true)
	# Depuis un autre fil, comme le bouton « Arrêter ».
	var waits := {"reached": false}
	Backup.at_step = func(name: String, _path: String) -> bool:
		if name == "file" and not waits.reached:
			waits.reached = true
			while not Backup.stopping:
				OS.delay_msec(1)
		return false
	var thread := Thread.new()
	thread.start(Backup.make)
	while not waits.reached:
		OS.delay_msec(1)
	# Une deuxième pendant ce temps.
	check(Backup.make().is_empty() and Backup.last_error == Backup.BUSY, "one at a time")
	Backup.stopping = true
	var path: String = thread.wait_to_finish()
	refused(path, "Sauvegarde arrêtée.", kept, "stopped in the middle: nothing is left")
	check(Backup.last_error == "Sauvegarde arrêtée." and Backup.stopping and paths() == [first], "« stopping » stays for the screen, the earlier backup is intact")
	check(Backup.size() > 0, "the size is still read after a stop")
	# « Arrêter » avant que le fil démarre : seul l'écran remet stopping à faux.
	var steps := []
	Backup.at_step = func(name: String, _path: String) -> bool:
		steps.append(name)
		return false
	refused(Backup.make(), "Sauvegarde arrêtée.", kept, "stopped before it starts: nothing is written")
	check(steps.is_empty() and Backup.stopping, "not even a draft, and « stopping » is left alone")
	# Au milieu d'un gros fichier.
	var big := FileAccess.open(mine.path_join("mondes/Lac/gros.bin"), FileAccess.WRITE)
	var words := PackedByteArray()
	words.resize(10 * 1048576)
	big.store_buffer(words)
	big.close()
	var pieces := []
	Backup.stopping = false
	Backup.at_step = func(name: String, file: String) -> bool:
		if name == "piece" and file.ends_with("gros.bin"):
			pieces.append(name)
			Backup.stopping = true
		return false
	refused(Backup.make(), "Sauvegarde arrêtée.", kept, "stopped between two pieces of a big file")
	check(pieces.size() == 1, "at the first piece")
	for step: String in ["draft", "copied", "note", "released"]:
		Backup.stopping = false
		Backup.at_step = func(name: String, _path: String) -> bool:
			if name == step:
				Backup.stopping = true
			return false
		refused(Backup.make(), "Sauvegarde arrêtée.", kept, "stopped at « %s »" % step)
	Backup.at_step = Callable()
	Backup.stopping = false
	path = Backup.make()
	check(not path.is_empty() and seen(path.path_join("instances")) == seen(Instances.root), "the next one starts again from the beginning")

# Tout ce que contient une sauvegarde, chaque numéro d'« adresses-longues » remis à sa place : comme la source.
func put_back(path: String) -> Dictionary:
	var list: Dictionary = Folders.read(path.path_join(Backup.NOTE)).get("adresses_longues", {})
	var result := {}
	var all := seen(path)
	for name: String in all:
		if name.begins_with(Backup.ASIDE + "/"):
			var number := name.get_slice("/", 1)
			if not number.is_empty():
				result[str(list.get(number, "?")) + name.trim_prefix(Backup.ASIDE + "/" + number)] = all[name]
		elif name.begins_with("instances/"):
			result[name] = all[name]
	result.erase("instances/")
	return result

func instances() -> Dictionary:
	var all := seen(Instances.root)
	var result := {}
	for name: String in all:
		result["instances/" + name] = all[name]
	return result

# Un nom d'instance et un nom de monde longs, avec une copie de sécurité : elle tient dans l'instance, pas dans la sauvegarde.
func _check_address() -> void:
	simple("a")
	var course := Instances.root.path_join("Course de printemps en famille")
	put(course.path_join(Instances.NOTE), "{\"version\": \"0.1.3.6\"}")
	var castle := "Le grand château de la montagne"
	var copy := "copie-des-mondes/%s/2026-12-26 14h05 - version 0.1.3.6" % castle
	world(course.path_join("mondes/Lac"))
	world(course.path_join("mondes").path_join(castle))
	DirAccess.make_dir_recursive_absolute(course.path_join("mondes").path_join(castle).path_join("eau"))
	world(course.path_join(copy))
	put(course.path_join(copy).path_join("copie.json"), "{}")
	put(course.path_join(copy).get_base_dir().path_join("copies.json"), "{}")
	var before := seen(Instances.root, true)
	var path := Backup.make()
	var name := "instances/Course de printemps en famille/"
	var list: Dictionary = Folders.read(path.path_join(Backup.NOTE)).adresses_longues
	var places := list.values()
	places.sort()
	check(not path.is_empty() and places == [name + "copie-des-mondes/" + castle, name + "mondes/" + castle], "long names: it works, the world and its safety copies go aside, whole: %s" % [list])
	check(put_back(path) == instances() and seen(Instances.root, true) == before, "each number put back at its place: exactly the same, nothing moved")
	check(DirAccess.dir_exists_absolute(path.path_join("instances/Course de printemps en famille/mondes/Lac/zones")) and Folders.names_in(path.path_join(Backup.ASIDE)) == list.keys(), "the others are at their place, and the list is exact")
	check(seen(path).keys().all(func(each: String) -> bool: return (path + "/" + each.trim_suffix("/")).length() <= Folders.DEEPEST), "no address is too long in the backup")
	var words := text(path.path_join(Backup.README))
	check(list.keys().all(func(number: String) -> bool: return "- %s : %s\r\n" % [number, list[number].replace("/", "\\")] in words) and "donne-lui le dernier nom" in words, "LISEZ-MOI.txt says where each one goes")
	check(Backup.made()[0].path == path and Backup.made()[0].size == Backup.size(), "in the list, at its size")
	# Des dossiers simples, un fichier seul au nom long, un dossier vide.
	simple("a2")
	var deep := Instances.root.path_join("Mon jeu/mondes/Souvenirs de vacances/À la mer, tous ensemble/Vide et long à lire aussi")
	DirAccess.make_dir_recursive_absolute(deep)
	put(Instances.root.path_join("Mon jeu/parametres/%s.json" % "réglage".repeat(12)), "{}")
	path = Backup.make()
	list = Folders.read(path.path_join(Backup.NOTE)).adresses_longues
	check(list.size() == 2 and put_back(path) == instances() and FileAccess.get_file_as_string(path.path_join(Backup.ASIDE).path_join(str(list.find_key("instances/Mon jeu/parametres/%s.json" % "réglage".repeat(12))))) == "{}", "an empty folder and a lone file: aside alone, the rest does not move: %s" % [list])
	# Seule la copie de sécurité ne tient pas : le monde, et la note de ses copies, restent à leur place.
	simple("a5")
	castle = "Grand château"
	copy = "copie-des-mondes/%s/2026-12-26 14h05 - version 0.1.3.6" % castle
	world(Instances.root.path_join("Mon jeu/mondes").path_join(castle))
	world(Instances.root.path_join("Mon jeu").path_join(copy))
	put(Instances.root.path_join("Mon jeu").path_join(copy).get_base_dir().path_join("copies.json"), "{}")
	path = Backup.make()
	list = Folders.read(path.path_join(Backup.NOTE)).adresses_longues
	check(list == {"1": "instances/Mon jeu/" + copy} and put_back(path) == instances() and text(path.path_join(Backup.ASIDE).path_join("1/zones/zone_0_0_0.bin")) != "(absent)", "only a safety copy is too long: it goes aside alone, whole: %s" % [list])
	# 0.1.3.7 (#470) : un émoji vaut deux lettres pour Windows ; compté pour une, l'adresse semblait tenir, et la copie ratait.
	simple("a7")
	var foxes := "🦊".repeat(32)
	world(Instances.root.path_join("Mon jeu/mondes").path_join(foxes))
	path = Backup.make()
	list = Folders.read(path.path_join(Backup.NOTE)).get("adresses_longues", {})
	var full := path.path_join("instances/Mon jeu/mondes").path_join(foxes).path_join("zones/zone_0_0_0.bin")
	check(full.length() <= Folders.DEEPEST and Folders.wide(full) > Folders.DEEPEST and list == {"1": "instances/Mon jeu/mondes/" + foxes} and put_back(path) == instances(), "emojis count twice: the world goes aside whole (%d letters, %d for Windows) %s" % [full.length(), Folders.wide(full), Backup.last_error])
	# Un monde qui tenait ne tient plus : enregistré pendant la copie.
	simple("a3")
	var mine := Instances.root.path_join("Mon jeu/mondes/Le grand château de la montagne")
	world(mine)
	var state := {"times": 0}
	Backup.at_step = func(step: String, file: String) -> bool:
		if step == "file" and file.ends_with("Pré/zones/zone_0_0_0.bin") and state.times == 0:
			state.times += 1
			put(mine.path_join("zones/zone_-48_-48_-48 %s.bin" % "z".repeat(20)), "plus loin")
		return false
	path = Backup.make()
	Backup.at_step = Callable()
	list = Folders.read(path.path_join(Backup.NOTE)).adresses_longues
	check(list == {"1": "instances/Mon jeu/mondes/Le grand château de la montagne"} and put_back(path) == instances() and not DirAccess.dir_exists_absolute(path.path_join(list["1"])), "too long only since the copy began: moved aside whole, once")
	# « nul.1 » avant la 0.1.3.6 : le moteur ne sait pas refaire ce dossier, un nom gardé par Windows.
	simple("a6")
	var worlds := Instances.root.path_join("Mon jeu/mondes")
	world(worlds.path_join("Réservé"))
	DirAccess.rename_absolute(worlds.path_join("Réservé"), worlds.path_join("nul.1_"))
	path = Backup.make()
	check(DirAccess.dir_exists_absolute(worlds.path_join("nul.1_")) and not path.is_empty() and text(path.path_join("instances/Mon jeu/mondes/nul.1_/zones/zone_0_0_0.bin")) == "mondes/Réservézones/zone_0_0_0.bin".insert(0, Instances.root.path_join("Mon jeu") + "/"), "a world with a name kept by Windows is saved with the others: %s" % Backup.last_error)
	# L'adresse d'origine : au-delà, le moteur croirait ce dossier vide.
	simple("a4")
	Backup.make()
	var kept := seen(home(), true)
	var long := Instances.root.path_join("Mon jeu/mondes")
	while long.length() <= Folders.DEEPEST:
		long = long.path_join("Un dossier")
	if DirAccess.make_dir_recursive_absolute(long) != OK:
		print("(ce Windows refuse une adresse aussi longue : pas essayé)")
		return
	refused(Backup.make(), "trop longue pour Windows", kept, "too long where it is (%d letters): refused before anything is written" % long.length())
	check("Mon jeu › mondes › Un dossier" in Backup.last_error, "and it says where")

# Un antivirus tient un fichier du brouillon au moment de lui donner son nom.
func _check_name() -> void:
	simple("n")
	Backup.make()
	var state := {}
	var threads := []
	Backup.at_step = func(name: String, path: String) -> bool:
		if name == "released":
			state.file = FileAccess.open(path.path_join(Backup.NOTE), FileAccess.READ)
			var thread := Thread.new()
			thread.start(func() -> void:
				OS.delay_msec(400)
				state.file.close())
			threads.append(thread)
		return false
	var path := Backup.make()
	for thread: Thread in threads:
		thread.wait_to_finish()
	check(not path.is_empty() and drafts().is_empty(), "held a moment by an antivirus: it waits, then gets its name")
	var kept := seen(home(), true)
	Backup.at_step = func(name: String, draft: String) -> bool:
		if name == "released":
			state.file = FileAccess.open(draft.path_join("instances/Mon jeu/instance.json"), FileAccess.READ)
		return false
	path = Backup.make()
	check(path.is_empty() and Backup.last_error == Backup.NOT_NAMED and without(seen(home(), true), [Backup.DRAFT]) == kept and paths().size() == 2, "held too long: said, and no backup half made (« %s »)" % Backup.last_error)
	state.file.close()

# --- Le temps et la taille ---

func _measure() -> void:
	var mine := simple("x")
	var bytes := PackedByteArray()
	bytes.resize(3000)
	for number in range(60):
		var place := (mine if number % 2 == 0 else Instances.common).path_join("mondes/Monde %d" % number)
		DirAccess.make_dir_recursive_absolute(place.path_join("zones"))
		for at in range(100):
			bytes.encode_u32(at * 4, number * 1000 + at)
			var out := FileAccess.open(place.path_join("zones/zone_%d_0_0.bin" % at), FileAccess.WRITE)
			out.store_buffer(bytes)
			out.close()
		for name: String in ["monde.json", "joueur.json", "objets.json", "statistiques.json", "animaux.bin"]:
			put(place.path_join(name), "x".repeat(20000))
	var start := Time.get_ticks_msec()
	var size := Backup.size()
	print("MESURE: size() %d ms, %.1f Mo sur le disque" % [Time.get_ticks_msec() - start, size / 1048576.0])
	for time in range(2):
		start = Time.get_ticks_msec()
		var path := Backup.make()
		var spent := Time.get_ticks_msec() - start
		check(not path.is_empty(), "60 worlds: %.1f s, %d files" % [spent / 1000.0, int(Folders.read(path.path_join(Backup.NOTE)).get("fichiers", 0))])
	start = Time.get_ticks_msec()
	Backup.made()
	print("MESURE: made() %d ms" % (Time.get_ticks_msec() - start))
