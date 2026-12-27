extends SceneTree
# 0.1.3.6 (#463) : les instances viennent dans « OrbMeka-bureau/instances ». Celles de l'ancien dossier (0.1.3.3 à 0.1.3.5) y sont amenées au départ, d'un seul
# coup, ou pas du tout : programme qui s'en sert, programme rangé dedans, bureau plus récent, anciennes versions revenues après. Aucun fichier perdu ni changé.
# Tout dans un dossier d'essai ; aucun programme du jeu n'est lancé.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Essais = preload("res://tools/essais.gd")
const OLD := "OrbMeka-versions/OrbMeka-instances-1"
const NEW := "OrbMeka-bureau/instances"

var checks := 0
var failures := 0
var trial := ""
var trial_name := "rb%d" % OS.get_process_id()
var usual_root := Launcher.root
var current := Launcher.current_version()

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
	# Sans instance ouverte, une adresse serait celle du projet (trouvé le 26.12 : un dossier mondes/ à sa racine).
	if not Essais.dedans(path, trial):
		check(false, "hors des essais : " + path)
		return
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(words)
	file.close()

func text(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "(absent)"

# {fichier: empreinte}, sans passer par un lien.
func files(place: String, inside := "") -> Dictionary:
	var result := {}
	for name: String in Folders.names_in(place.path_join(inside), true):
		result[inside.path_join(name)] = FileAccess.get_md5(place.path_join(inside).path_join(name))
	for name: String in Folders.names_in(place.path_join(inside)):
		if not Instances._is_link(place.path_join(inside).path_join(name)):
			result.merge(files(place, inside.path_join(name)))
	return result

func forget() -> void:
	Instances._stay_in("")
	Instances.common = ""
	Instances.root = ""
	Instances.chosen = ""
	Instances.after = ""
	Instances.news = ""
	Instances._stuck = {}
	Instances._brought = false
	Instances.last_error = ""
	Instances.alone = false
	Instances.waiting = false
	Instances.program_path = OS.get_executable_path()
	Launcher.root = usual_root
	Launcher.home = ""
	Launcher.notes = ""

func _run() -> void:
	var real := OS.get_environment("APPDATA")
	trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
	if Launcher.supported():
		_check_all_at_once()
		_check_trial_desk()
		_check_used()
		_check_inside()
		_check_later()
		_check_newer()
		_check_linked()
		_check_nothing()
	else:
		print("(instances: Windows only)")
	forget()
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	print("RESULT: %d rangement bureau checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# Le dossier app_userdata d'un joueur, avec deux instances faites par une 0.1.3.5 ; rien n'est encore ouvert.
func player(name: String, made := true) -> String:
	forget()
	var base := trial.path_join(name).path_join(Instances.TAIL).get_base_dir()
	put(base.path_join("OrbMeka/worlds.json"), "{\"worlds\": []}")
	put(base.path_join("OrbMeka/mondes/Ancien/monde.json"), "l'ancien")
	if made:
		instance(base, "Test", "Vallée")
		instance(base, "Été/Test 4", "Lac")
		put(base.path_join(OLD).path_join(Instances.CHOICE), JSON.stringify({"choisie": "Test", "jouee": "0.1.2.6", "programme": "0.1.3.5"}))
	return base

func instance(base: String, name: String, world: String, version := "0.1.3.5") -> String:
	var path := base.path_join(OLD).path_join(name)
	put(path.path_join(Instances.NOTE), JSON.stringify({"version": version, "creation": "2026-12-25T10:00:00", "rangement": 1, "launcher": 2}))
	put(path.path_join("mondes").path_join(world).path_join("monde.json"), "monde " + world)
	put(path.path_join("mondes").path_join(world).path_join("zones/zone_0_0_0.bin"), "zones de " + world)
	return path

# Le lien par où une ancienne version y entrait.
func link_to(base: String, path: String) -> String:
	var link := base.path_join("OrbMeka/launcher").path_join(Instances.LINKS).path_join(path.md5_text().left(8)).path_join(Instances.TAIL)
	DirAccess.make_dir_recursive_absolute(link.get_base_dir())
	Instances._link(link, path)
	return link

func open_program(base: String, program := "", instance_given := "") -> void:
	forget()
	OS.set_environment("APPDATA", base.get_base_dir().get_base_dir().replace("/", "\\"))
	if not program.is_empty():
		Instances.program_path = program
	if not instance_given.is_empty():
		OS.set_environment(Instances.GIVEN_COMMON, base.path_join("OrbMeka"))
		OS.set_environment(Instances.GIVEN_INSTANCE, instance_given)
		OS.set_environment("APPDATA", link_to(base, instance_given).trim_suffix("/" + Instances.TAIL).replace("/", "\\"))
	Instances.begin()
	# Depuis la 0.1.3.7, le joueur est prévenu avant (tests/anciens_fichiers_test.gd) : ici, il continue toujours.
	Instances.go_on()

# Tout ce qui était dans l'ancien dossier est ici, pareil (le reste est ce que « Mon jeu » ajoute).
func same(before: Dictionary, place: String) -> bool:
	var now := files(place)
	return not before.is_empty() and before.keys().all(func(name: String) -> bool: return name.get_file() == Instances.CHOICE or now.get(name) == before[name])

func _check_all_at_once() -> void:
	var base := player("t")
	var old := base.path_join(OLD)
	var before := files(old)
	var links := [link_to(base, old.path_join("Test")), link_to(base, old.path_join("Été/Test 4"))]
	for name: String in Instances.OLD_FOLDERS:
		DirAccess.make_dir_recursive_absolute(base.path_join(Instances.OLD_SETTINGS).path_join(name))
	put(base.path_join(Instances.OLD_ASIDE).path_join("2026-12-25T10-00-00/mondes/Égaré/monde.json"), "égaré")
	var usual := files(base.path_join("OrbMeka"))
	open_program(base)
	var new := base.path_join(NEW)
	check(Instances.root == new and same(before, new) and Folders.names_in(new) == ["Mon jeu", "Test", "Été"], "everything is in the new folder, each file the same: %s" % [Folders.names_in(new)])
	check(Folders.names_in(base) == ["OrbMeka", "OrbMeka-bureau"], "the old folder is gone: %s" % [Folders.names_in(base)])
	check(Folders.names_in(base.path_join("OrbMeka-bureau")) == ["applications", "instances", "parametres", "sauvegardes"] and Folders.names_in(base.path_join("OrbMeka-bureau"), true) == ["LISEZ-MOI.txt", "organisation.json"], "one folder for everything")
	check(Instances.here == new.path_join("Mon jeu") and Instances.news.is_empty() and Instances.main_version() == "0.1.2.6", "the game opens as usual, nothing to say, and the old choice came along")
	check(text(base.path_join(Instances.ASIDE).path_join("2026-12-25T10-00-00/mondes/Égaré/monde.json")) == "égaré", "what the 0.1.3.5 had put aside is with the rest")
	var now := files(base.path_join("OrbMeka"))
	check(usual.keys().all(func(name: String) -> bool: return now.get(name) == usual[name]), "the OrbMeka folder did not move")
	# Une 0.1.3.3 encore ouverte dedans écrit toujours au bon endroit.
	put(links[0].path_join("mondes/Vallée/joueur.json"), "écrit après")
	check(Instances._is_link(links[0]) and Instances._is_link(links[1]) and text(new.path_join("Test/mondes/Vallée/joueur.json")) == "écrit après" and text(links[1].path_join("mondes/Lac/monde.json")) == "monde Lac", "the links from before lead to the new place")
	var pinned: String = links[0].path_join("versions-du-jeu/%s/OrbMeka.exe" % current)
	check(Instances.home_of_program(pinned) == new.path_join("Test"), "an icon pinned from before still opens its instance")
	Instances._note(new.path_join("Test"), {"version": current})
	Instances.choose(new.path_join("Test"))
	open_program(base)
	check(Instances.root == new and Instances.here == new.path_join("Test") and Instances._is_link(links[0]), "then as usual: the last one opened")

# Les essais de la 0.1.3.6, avant ce changement : « Mon jeu » et le bureau étaient déjà là, à l'ancienne place.
func _check_trial_desk() -> void:
	var base := player("e")
	var mine := instance(base, "Mon jeu", "Plage", current)
	put(mine.path_join(Instances.NOTE), JSON.stringify({"version": current, "rangement": 1, Instances.MINE_KEY: true, Instances.OLD_WORLDS_KEY: "copies"}))
	put(base.path_join(OLD).path_join(Instances.CHOICE), JSON.stringify({"choisie": "Mon jeu", "mon_jeu": "Mon jeu", "vue": current}))
	put(base.path_join(Instances.OLD_BUREAU).path_join("applications/poubelle/contenu/1/Jeté/monde.json"), "jeté")
	put(base.path_join(Instances.OLD_BUREAU).path_join("organisation.json"), JSON.stringify({"organisation": 1}))
	open_program(base)
	check(Instances.here == base.path_join(NEW).path_join("Mon jeu") and Folders.names_in(Instances.root) == ["Mon jeu", "Test", "Été"] and text(Instances.here.path_join("mondes/Plage/monde.json")) == "monde Plage", "the same « Mon jeu », with its world: %s" % [Folders.names_in(Instances.root)])
	check(text(load(Instances.TRASH).folder().path_join("1/Jeté/monde.json")) == "jeté" and Folders.names_in(base) == ["OrbMeka", "OrbMeka-bureau"], "and the bin")

# Un programme s'en sert : rien ne bouge, tout marche là-bas, et ça vient la fois d'après.
func _check_used() -> void:
	var base := player("u")
	var old := base.path_join(OLD)
	var before := files(old)
	put(old.path_join("Été/Test 4/logs/godot.log"), "")
	var used := FileAccess.open(old.path_join("Été/Test 4/logs/godot.log"), FileAccess.READ)
	open_program(base)
	check(Instances.root == old and same(before, old) and not DirAccess.dir_exists_absolute(base.path_join(NEW)), "a program uses one of them: none has moved")
	check(Instances.here == old.path_join("Mon jeu") and Instances.scan().size() == 4 and Instances.after == "instances" and "pas encore changé de place" in Instances.news, "all of them work there, and it is said: " + Instances.news)
	open_program(base)
	check(Instances.root == old and Instances.after != "instances" and Instances.news.is_empty(), "only once: then the game opens as usual")
	put(Instances.here.path_join("mondes/Plage/monde.json"), "fait là-bas")
	used.close()
	open_program(base)
	check(Instances.root == base.path_join(NEW) and same(before, Instances.root) and Instances.here == Instances.root.path_join("Mon jeu") and text(Instances.here.path_join("mondes/Plage/monde.json")) == "fait là-bas" and Folders.names_in(base) == ["OrbMeka", "OrbMeka-bureau"], "the next time, all of them")

# Ce programme est rangé dans une instance de l'ancien dossier, ou lancé par une 0.1.3.5 dans l'une d'elles.
func _check_inside() -> void:
	var base := player("d")
	var test := base.path_join(OLD).path_join("Test")
	put(test.path_join(Instances.NOTE), JSON.stringify({"version": current, "rangement": 1}))
	var program := test.path_join("versions-du-jeu/%s/OrbMeka.exe" % current)
	put(program, "")
	open_program(base, program)
	check(Instances.here == test and Instances.root == base.path_join(OLD) and not DirAccess.dir_exists_absolute(base.path_join(NEW)), "double-clicked in an instance: that one, where it is")
	open_program(base, program, test)
	check(Instances.here == test and Instances.root == base.path_join(OLD), "launched in it by a 0.1.3.5: the same")
	open_program(base, "", test)
	check(Instances.here == test and Instances.root == base.path_join(OLD), "even by a program kept elsewhere")
	open_program(base)
	check(Instances.root == base.path_join(NEW) and Folders.names_in(Instances.root) == ["Test", "Été"] and Instances.here == Instances.root.path_join("Test"), "opened from elsewhere: they come")
	var there := Instances.root.path_join("Test")
	open_program(base, there.path_join("versions-du-jeu/%s/OrbMeka.exe" % current), there)
	check(Instances.here == there and Instances.root == base.path_join(NEW), "launched in it at the new place")

# Une 0.1.3.5 ouverte toute seule après coup en fait d'autres à l'ancien endroit.
func _check_later() -> void:
	var base := player("a", false)
	open_program(base)
	var mine := Instances.here
	put(mine.path_join("mondes/Plage/monde.json"), "le sien")
	put(base.path_join(NEW).path_join("Test").path_join(Instances.NOTE), JSON.stringify({"version": current, "rangement": 1}))
	put(base.path_join(NEW).path_join("Test/mondes/Forêt/monde.json"), "déjà là")
	forget()
	instance(base, "Test", "Vallée")
	instance(base, "Été/Test 4", "Lac")
	# Une copie de « Mon jeu » faite à la main.
	put(base.path_join(OLD).path_join("Mon jeu").path_join(Instances.NOTE), JSON.stringify({"version": current, "rangement": 1, Instances.MINE_KEY: true}))
	put(base.path_join(OLD).path_join("Mon jeu/mondes/Double/monde.json"), "le double")
	put(base.path_join(OLD).path_join(Instances.CHOICE), JSON.stringify({"choisie": "Test", "jouee": "0.1.3.4", "programme": "0.1.3.5"}))
	put(base.path_join(OLD).path_join("Été/Test 4/logs/godot.log"), "")
	var used := FileAccess.open(base.path_join(OLD).path_join("Été/Test 4/logs/godot.log"), FileAccess.READ)
	open_program(base)
	var new := base.path_join(NEW)
	check(Instances.here == mine and Folders.names_in(new) == ["Mon jeu", "Mon jeu (2)", "Test", "Test (2)"], "beside the others, under a free name: %s" % [Folders.names_in(new)])
	check(text(new.path_join("Test/mondes/Forêt/monde.json")) == "déjà là" and text(new.path_join("Test (2)/mondes/Vallée/monde.json")) == "monde Vallée" and text(new.path_join("Mon jeu (2)/mondes/Double/monde.json")) == "le double" and text(mine.path_join("mondes/Plage/monde.json")) == "le sien", "every world is there")
	check(Instances.default_instance() == mine and not Instances._is_marked(new.path_join("Mon jeu (2)")) and Instances.main_version() == "0.1.3.4", "only one « Mon jeu »")
	check(text(base.path_join(OLD).path_join("Été/Test 4/mondes/Lac/monde.json")) == "monde Lac" and "« Été »" in Instances.news, "the one in use stays, and it is said: " + Instances.news)
	used.close()
	open_program(base)
	check(text(new.path_join("Été/Test 4/mondes/Lac/monde.json")) == "monde Lac" and Folders.names_in(base) == ["OrbMeka", "OrbMeka-bureau"] and Instances.news.is_empty(), "then it comes too")

# Rangé par une version plus récente : elle s'en occupera.
func _check_newer() -> void:
	var base := player("n")
	var before := files(base.path_join(OLD))
	put(base.path_join("OrbMeka-bureau/organisation.json"), JSON.stringify({"organisation": 2}))
	open_program(base)
	check(files(base.path_join(OLD)) == before and Instances.on(), "a desk laid out by a newer version: the old folder is left as it is")

# Le joueur a mis ses instances sur un autre disque, avec un lien à leur place.
func _check_linked() -> void:
	var base := player("l")
	var away := trial.path_join("l/ailleurs")
	DirAccess.rename_absolute(base.path_join(OLD), away)
	Instances._link(base.path_join(OLD), away)
	var before := files(away)
	open_program(base)
	check(Instances._is_link(base.path_join(NEW)) and same(before, away) and Folders.names_in(Instances.root) == ["Mon jeu", "Test", "Été"], "a link moves alone, what is behind it stays")

func _check_nothing() -> void:
	var base := player("r", false)
	open_program(base)
	check(Folders.names_in(base) == ["OrbMeka", "OrbMeka-bureau"] and Instances.here == base.path_join(NEW).path_join("Mon jeu"), "a new player never sees the old folder")
	# Ce qui reste d'un ancien dossier vide, et un nouveau dossier vide fait à la main.
	base = player("v")
	DirAccess.make_dir_recursive_absolute(base.path_join(NEW))
	open_program(base)
	check(Instances.root == base.path_join(NEW) and Folders.names_in(Instances.root) == ["Mon jeu", "Test", "Été"], "an empty new folder does not get in the way")
	DirAccess.make_dir_recursive_absolute(base.path_join(OLD))
	open_program(base)
	check(Folders.names_in(base) == ["OrbMeka", "OrbMeka-bureau"], "nor an empty old one")
