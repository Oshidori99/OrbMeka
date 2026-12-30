extends "res://tests/reparer_test.gd"
# 0.1.3.7 (#464, #481, #470) : « Réparer », ce qui n'est pas abîmé mais mal placé, ou encore à la place d'une ancienne version ; réparer une seule chose, ou tout un
# endroit ; ce qui est bon à savoir. Avec les données et les outils de reparer_test.gd : regarder ne change rien, un monde déplacé revient exactement comme avant.
const Rules = preload("res://scripts/launcher/file_rules.gd")

func _parts() -> Array:
	return [_stray_worlds, _unknown_worlds, _doubts, _stray_versions, _desk_program, _just_opened, _stray_instances, _stray_copies, _two_copies, _long_copies, _stray_settings, _left_alone, _refused_moves, _updates, _unsure, _bureau_updates, _one_line, _two_lists, _one_place,
		_what_goes_with, _numbers, _protected_folder, _good_to_know, _on_the_page]

func _is_kind(found: Array, kind: String) -> bool:
	return found.all(func(each: Dictionary) -> bool: return each.kind == kind)

func _all_done(fixed: Array) -> bool:
	return not fixed.is_empty() and fixed.all(func(each: Dictionary) -> bool: return each.done)

# Un monde connu, sorti de son dossier : il y revient, et tout est exactement comme avant.
func _stray_worlds() -> void:
	for path: String in [tidy, old, stay]:
		var folder := _world(path, "Six")
		for to: String in ["D Six ailleurs", "launcher/Six", "parametres/Six", "Nouveau dossier/Six"]:
			var label := "%s, a world in « %s »" % [_short(path), to]
			_make(path.path_join(to).get_base_dir())
			_rename(folder, path.path_join(to))
			var found := _look(label, ["misplaced"])
			check(_is_kind(found, Repair.MISPLACED) and found[0].path == path, label + ": misplaced, not damaged")
			var fixed := Repair.fix(found)
			var changed := _changed(healthy).filter(func(each: String) -> bool: return not each.ends_with("/Nouveau dossier/"))
			check(_all_done(fixed) and changed.is_empty() and Repair.look().is_empty(), "%s: back exactly as before: %s %s" % [label, _told(fixed), changed])
			_read_by_game(label)
	# Rangé dans des dossiers : ses copies disent encore où il était.
	var at := Copies.find(Instances.index_of(tidy), ids[tidy]["Trois"])
	check(not Copies.make(at.folder, at.item, "essai").is_empty(), "D Trois has a safety copy")
	var before := _files()
	_rename(_world(tidy, "Trois"), tidy.path_join("Trois"))
	var fixed := Repair.fix(_look("a world of a folder", ["misplaced"]))
	check(_all_done(fixed) and _changed(before).is_empty(), "a world of a folder comes back to its folder: %s %s" % [_told(fixed), _changed(before)])
	_reset()

# Un monde que rien ne connaît ici : dans « mondes », sous un nom libre ; dans une liste, sa ligne vient avec lui.
func _unknown_worlds() -> void:
	for path: String in [tidy, old]:
		var letter: String = letters[path]
		var folder := path.path_join(letter + " Six")
		_copy_folder(_world(path, "Six"), folder)
		var data: Dictionary = _json(folder.path_join("monde.json"))
		_write(folder.path_join("monde.json"), JSON.stringify(Copies._whole(data.merged({"id": "777", "nom": "Venu"}, true)), "\t"))
		var label := "%s, a world nobody knows" % _short(path)
		var fixed := Repair.fix(_look(label, ["misplaced"]))
		var now := _files()
		var changed := healthy.keys().filter(func(file: String) -> bool: return now.get(file) != healthy[file] and not file.ends_with("/worlds.json"))
		check(_all_done(fixed) and fixed.size() == (1 if path == tidy else 2) and FileAccess.file_exists(path.path_join("mondes/%s Six (2)/joueur.json" % letter)) and changed.is_empty() and Repair.look().is_empty(),
			"%s: under a free name, nothing else moves: %s %s" % [label, _told(fixed), changed])
		var catalog: RefCounted = Shelves.open(Instances.index_of(path))
		check(catalog.worlds.any(func(world: Dictionary) -> bool: return world.id == "777" and world.seed == int(data.graine)), label + ": the game sees it, with its seed")
		_reset()

# Dans le doute, seulement dit.
func _doubts() -> void:
	var six := _world(tidy, "Six")
	_make(tidy.path_join("Mes essais/Autre"))
	_write(tidy.path_join("Mes essais/lisez-moi.txt"), "à moi")
	_rename(six, tidy.path_join("Mes essais/D Six"))
	_only_said("a world in a folder of the player", ["-lost", "-misplaced"])
	_copy_folder(six, tidy.path_join("D Six - copie"))
	_only_said("a copy of a world that is there", ["-misplaced"])
	_rename(six, tidy.path_join("D Six ailleurs"))
	_break(tidy.path_join("D Six ailleurs/monde.json"), "zeros")
	_only_said("a misplaced world, its note damaged", ["-lost", "-misplaced"])
	# On ne sait pas dans quelle instance.
	_copy_folder(six, Instances.bureau().path_join("D Six"))
	_copy_folder(old.path_join("mondes/V Un"), Instances.bureau().path_join("Boite/V Un"))
	_make_version(Instances.bureau().path_join("0.1.2.6"))
	var found := _look("a world and a version in the desk", ["-misplaced", "-misplaced", "-misplaced"])
	check(found.all(func(each: Dictionary) -> bool: return each.id.begins_with(Repair.BUREAU_ID + "|") and each.where == Instances.BUREAU and each.path == Instances.bureau()), "they are said for the desk")
	_reset()
	# Le dossier OrbMeka n'est pas regardé : rien n'y bouge.
	_copy_folder(_world("", "Six"), common.path_join("P Six"))
	_look("a world at the top of the OrbMeka folder", [])
	_reset()

func _make_version(folder: String, program := "OrbMeka.exe") -> void:
	_write(folder.path_join(program), "le jeu " + folder.get_file())
	_write(folder.path_join("LICENCES.txt"), "licences")

func _stray_versions() -> void:
	for from: String in ["0.1.2.6", "parametres/0.1.2.6", "Nouveau dossier/0.1.2.6"]:
		_make_version(tidy.path_join(from))
		var fixed := Repair.fix(_look("a version of the game in « %s »" % from, ["misplaced"]))
		var there := tidy.path_join("launcher/versions/0.1.2.6")
		check(_all_done(fixed) and not Launcher._program_in(there).is_empty() and FileAccess.get_file_as_string(Launcher._program_in(there)) == "le jeu 0.1.2.6" and FileAccess.file_exists(there.path_join("LICENCES.txt")) and not DirAccess.dir_exists_absolute(tidy.path_join(from)) and Repair.look().is_empty(),
			"a version of the game in « %s »: with the others: %s" % [from, _told(fixed)])
		check(Repair.kept.is_empty(), "a version of the game is never copied")
		_reset()
	_make_version(tidy.path_join("0.1.2.6"))
	_make_version(tidy.path_join("launcher/versions/0.1.2.6"))
	_only_said("a version that is already there", ["-misplaced"])
	# Un dossier du joueur qui porte un numéro.
	_write(tidy.path_join("1.2.3/outil.exe"), "autre chose")
	_only_said("another program in a folder named like a version", [])

# OrbMeka Bureau (0.1.3.9) : ses dossiers sont à leur place, et lui n'est jamais une version du jeu, ni le jeu.
const DESK_FILES := ["programme/OrbMeka-Bureau.exe", "programme/OrbMeka-Bureau.exe.tmp", "programme/OrbMeka-Bureau.exe.ancien-1", "programme/place.json", "programme/essai.json",
	"programme/versions-publiees.json", "programme/versions/0.1/OrbMeka-Bureau.exe", "programme/versions/0.2-en-cours/OrbMeka-Bureau.exe", "moteur/logs/godot.log", "moteur/shader_cache/x/a.bin"]

func _desk_program() -> void:
	for file: String in DESK_FILES:
		_write(Instances.bureau().path_join(file), "bureau")
	_only_said("OrbMeka Bureau at its place", [])
	# Posé ailleurs par le joueur : dans le doute, rien n'y touche.
	for to: String in ["OrbMeka-Bureau.exe", "Nouveau dossier/OrbMeka-Bureau.exe", "launcher/versions/OrbMeka-Bureau.exe"]:
		_write(tidy.path_join(to), "bureau")
		_only_said("OrbMeka Bureau in « %s »" % to, [])
	_write(Instances.bureau().path_join("OrbMeka-Bureau.exe"), "bureau")
	_only_said("OrbMeka Bureau at the top of its own folder", [])
	_write(tidy.path_join("0.1.2.6/OrbMeka-Bureau (1).exe"), "bureau")
	_only_said("OrbMeka Bureau alone in a folder named like a version", [])
	for at: String in [tidy, Instances.bureau()]:
		_make_version(at.path_join("0.1.2.6"))
		_write(at.path_join("0.1.2.6/OrbMeka-Bureau.exe"), "bureau")
		_only_said("OrbMeka Bureau with a version of the game, in « %s »" % at.get_file(), ["-misplaced"])
	# Ouvert : ce n'est pas le jeu, rien n'attend.
	_break(common.path_join("worlds.json"), "half")
	var note := old.path_join("launcher/ouverte-4242.txt")
	for each: Array in [["orbmeka.exe", ["-open"]], ["orbmeka-bureau.exe", ["list"]], ["orbmeka-bureau (1).exe", ["list"]]]:
		Repair.running = func() -> Dictionary: return {4242: each[0]}
		Repair.started = func(_id: int) -> float: return 0.0
		Repair._forget()
		_look("« %s » is open" % each[0], each[1])
		# Le jeu dit où il est ; le bureau a seulement reçu le numéro d'un jeu arrêté.
		_write(note, "")
		_look("« %s » is open, and a note has its number" % each[0], ["-open", "list"] if each[1] == ["-open"] else each[1])
		_erase(note)
	Repair.running = func() -> Dictionary: return {}
	Repair.started = Callable()
	Repair._forget()
	_reset()

# Le jeu s'ouvre entre le regard et le changement : rien ne bouge.
func _just_opened() -> void:
	if not OS.has_feature("windows"):
		return
	for path: String in ["", tidy]:
		var home := _data_of(path)
		_break(_world(path, "Un").path_join("joueur.json"), "zeros")
		var sign := home.path_join("launcher/%s-999999.txt" % Folders.OPEN_FILE)
		var before := _files()
		var game := []
		var found := _look("a damaged world in « %s »" % _short(path), ["files"])
		Repair.stop_before = func(_step: Dictionary) -> bool:
			if game.is_empty() and _in_trial(sign):
				game.append(FileAccess.open(sign, FileAccess.WRITE))
			return false
		var fixed := Repair.fix(found)
		Repair.stop_before = Callable()
		check(game.size() == 1 and fixed.size() == 1 and not fixed[0].done and fixed[0].why.contains(Repair.CLOSE_IT), "the game opens in « %s » just before: refused, said: %s" % [_short(path), _told(fixed)])
		game.clear()
		_erase(sign)
		var changed := _changed(before).filter(func(each: String) -> bool: return healthy.has(each))
		check(changed.is_empty(), "« %s »: nothing has moved: %s" % [_short(path), changed])
		check(_all_done(Repair.fix(Repair.look())) and Repair.look().is_empty(), "« %s »: closed, it is repaired" % _short(path))
		_reset()

func _stray_instances() -> void:
	var note: Dictionary = _json(old.path_join("instance.json"))
	for to: String in [tidy.path_join("Sortie"), tidy.path_join("launcher/Sortie"), Instances.bureau().path_join("Sortie"), Instances.bureau().path_join("Zip/Sortie")]:
		var label := "an instance in « %s »" % to.trim_prefix(Instances.bureau() + "/")
		_copy_folder(old, to)
		var its := _files(false, to).values()
		var found := _look(label, ["inside"])
		var fixed := Repair.fix(found)
		var home := Instances.root.path_join("Sortie")
		check(_is_kind(found, Repair.MISPLACED) and _all_done(fixed) and not DirAccess.dir_exists_absolute(to) and _files(false, home).values() == its and Repair.look().is_empty(), "%s: with the others, whole: %s" % [label, _told(fixed)])
		check(Instances.scan().any(func(each: Dictionary) -> bool: return each.path == home), label + ": the launcher sees it")
		_reset()
	# Son nom est pris.
	_copy_folder(old, tidy.path_join("Vieille"))
	var fixed := Repair.fix(_look("an instance inside, its name is taken", ["inside"]))
	check(_all_done(fixed) and Instances.is_instance(Instances.root.path_join("Vieille (2)")) and _changed(healthy).all(func(each: String) -> bool: return each.contains("Vieille (2)")), "an instance inside, its name is taken: a free one: " + _told(fixed))
	_reset()
	# Deux du même nom, à deux endroits : chacune le sien, rien n'est écrasé.
	_copy_folder(old, tidy.path_join("Sortie"))
	_copy_folder(stay, Instances.bureau().path_join("Sortie"))
	var its := [_files(false, tidy.path_join("Sortie")).values(), _files(false, Instances.bureau().path_join("Sortie")).values()]
	fixed = Repair.fix(_look("two misplaced instances with the same name", ["inside", "inside"]))
	var now := ["Sortie", "Sortie (2)"].map(func(name: String) -> Array: return _files(false, Instances.root.path_join(name)).values())
	check(_all_done(fixed) and now == its and _changed(healthy).all(func(each: String) -> bool: return each.contains("/instances/Sortie")) and Repair.look().is_empty(), "two misplaced instances with the same name: both come, whole: " + _told(fixed))
	_reset()
	# Une copie de « Mon jeu » : jamais deux.
	var mine := Instances.default_instance()
	_copy_folder(mine, Instances.bureau().path_join("Mon jeu"))
	fixed = Repair.fix(_look("a copy of « Mon jeu » in the desk", ["inside"]))
	check(_all_done(fixed) and Instances._is_marked(mine) and Instances.is_instance(mine + " (2)") and not Instances._is_marked(mine + " (2)") and Instances.default_instance() == mine, "one « Mon jeu » only: " + _told(fixed))
	_reset()
	for each: Array in [["arranged by a later launcher", JSON.stringify(note.merged({"rangement": 2}, true))], ["its note damaged", "{\"vers"]]:
		_copy_folder(old, tidy.path_join("Sortie"))
		_write(tidy.path_join("Sortie/instance.json"), each[1])
		_only_said("an instance inside, " + each[0], ["-inside"])
	_copy_folder(old, tidy.path_join("Sortie"))
	_write(tidy.path_join("Sortie/launcher/ouverte-4242.txt"), "")
	Repair.running = func() -> Dictionary: return {4242: "orbmeka.exe"}
	# Celle-là n'est pas avec les autres : le dossier OrbMeka attend aussi.
	var found := _look("an instance inside, open", ["-inside", "-open"])
	check(found.all(func(each: Dictionary) -> bool: return each.why.contains(Repair.CLOSE_IT)), "an instance inside, open: close it first")
	_reset()

func _stray_copies() -> void:
	var home: String = Folders.copies_root(tidy).path_join(Folders.known_copies(tidy).ids[ids[tidy]["Un"]])
	for to: String in ["Copies de Un", "launcher/%s" % home.get_file()]:
		_rename(home, tidy.path_join(to))
		var fixed := Repair.fix(_look("the copies of a world in « %s »" % to, ["misplaced"]))
		Folders.forget_copies(tidy)
		var there: Dictionary = Folders.known_copies(tidy)
		check(_all_done(fixed) and there.ids.has(ids[tidy]["Un"]) and not DirAccess.dir_exists_absolute(tidy.path_join(to)) and Repair.look().is_empty(), "the copies of a world in « %s »: with the others: %s" % [to, _told(fixed)])
		if to.begins_with("launcher/"):
			check(_changed(healthy).is_empty(), "the copies of a world: exactly as before: %s" % [_changed(healthy)])
		_reset()
	_copy_folder(home, tidy.path_join("Copies de Un"))
	_only_said("copies of a world that has some already", ["-misplaced"])

# Une ancienne version a refait « mondes-copies » à côté : ce qu'il y a dedans sert aussi, et la règle les réunit.
func _two_copies() -> void:
	var root := Folders.copies_root(tidy)
	var other := tidy.path_join(Folders.OLD_COPIES if root.get_file() == Folders.COPIES else Folders.COPIES)
	var home: String = Folders.known_copies(tidy).ids[ids[tidy]["Un"]]
	_make(other)
	_rename(root.path_join(home), other.path_join(home))
	var file := _world(tidy, "Un").path_join("joueur.json")
	_break(file, "zeros")
	var fixed := Repair.fix(_look("the copies in two folders", ["files", "update"]))
	Folders.forget_copies(tidy)
	check(_all_done(fixed) and Folders.copies_root(tidy).get_file() == Folders.COPIES and Folders.known_copies(tidy).ids.has(ids[tidy]["Un"]) and not DirAccess.dir_exists_absolute(tidy.path_join(Folders.OLD_COPIES)), "the copies in two folders: together again: " + _told(fixed))
	_is_back(file, "the copies in two folders: a file comes back from the other one")
	_read_by_game("the copies in two folders")

# Un nom trop long pour le nouveau dossier : le jeu garde exprès l'ancien, et ce n'est pas à mettre à jour.
func _long_copies() -> void:
	_rename(Folders.copies_root(tidy), tidy.path_join(Folders.OLD_COPIES))
	_look("the copies under their old name", ["update"])
	_rename(tidy.path_join(Folders.OLD_COPIES).path_join("D Un"), tidy.path_join(Folders.OLD_COPIES).path_join("D Un " + "x".repeat(clampi(Folders.DEEPEST - 50 - Folders.wide(Repair._data(tidy).path_join(Folders.OLD_COPIES)), 1, 90))))
	_look("the copies under their old name, too long for the new one", [])
	_reset()

func _stray_settings() -> void:
	var themes := tidy.path_join("parametres")
	for each: Array in [["video/affichage-et-qualite.json", "launcher/affichage-et-qualite.json"], ["video/affichage-et-qualite.json", "launcher/video.json"], ["controles/touches-et-souris.json", "parametres/Nouveau dossier/controles.json"],
			["menus/menus.json", "parametres/video/menus.json"], ["personnage/apparence-du-personnage.json", "apparence-du-personnage.json"]]:
		_make(tidy.path_join(each[1]).get_base_dir())
		_rename(themes.path_join(each[0]), tidy.path_join(each[1]))
		var fixed := Repair.fix(_look("settings in « %s »" % each[1], ["misplaced"]))
		var changed := _changed(healthy).filter(func(file: String) -> bool: return not file.ends_with("/Nouveau dossier/"))
		check(_all_done(fixed) and changed.is_empty() and Repair.look().is_empty(), "settings in « %s »: back exactly as before: %s %s" % [each[1], _told(fixed), changed])
		_reset()
	# Une ancienne version les lit sans dossiers.
	_rename(old.path_join("parametres/video.json"), old.path_join("launcher/video.json"))
	check(_all_done(Repair.fix(_look("settings of an old instance", ["misplaced"]))) and _changed(healthy).is_empty(), "settings of an old instance: back where it reads them")
	_reset()
	_copy(themes.path_join("video/affichage-et-qualite.json"), tidy.path_join("launcher/video.json"))
	_only_said("settings that are already there", ["-misplaced"])
	# À la racine, avec leur ancien nom : le jeu les reprend lui-même.
	_copy(old.path_join("parametres/video.json"), old.path_join("video.json"))
	_look("settings from before the settings folder", [])
	_reset()

# Les sauvegardes, la Poubelle, l'intérieur d'un monde, une copie de sécurité, ce qu'il y a derrière un lien : jamais.
func _left_alone() -> void:
	var six := _world(tidy, "Six")
	for folder: String in [Instances.bureau().path_join("sauvegardes/Mon monde"), Instances.bureau().path_join("applications/Mon monde"), Instances.bureau().path_join("parametres/Mon monde"), tidy.path_join("logs/Mon monde"),
			tidy.path_join("Dossier/Encore/Mon monde"), tidy.path_join(".cache/Mon monde")]:
		_copy_folder(six, folder)
	_copy_folder(old, Instances.bureau().path_join("sauvegardes/completes/Vieille"))
	var copy := _folder_of_copies(tidy, "Un")
	_copy_folder(copy, tidy.path_join(copy.get_file()))
	var away := base.path_join("Autre disque/Monde")
	_copy_folder(six, away)
	for link: String in [tidy.path_join("Raccourci"), Instances.bureau().path_join("Raccourci")]:
		if _in_trial(link) and _in_trial(away):
			Instances._link(link, away)
	_only_said("what is saved, thrown away, too deep, or behind a link", [])
	for link: String in [tidy.path_join("Raccourci"), Instances.bureau().path_join("Raccourci")]:
		_erase(link)
	check(FileAccess.file_exists(away.path_join("monde.json")) or not DirAccess.dir_exists_absolute(away), "nothing is taken from behind a link")
	_reset()

# La dernière copie de sécurité d'un monde.
func _folder_of_copies(path: String, name: String) -> String:
	var home: String = Folders.copies_root(path).path_join(Folders.known_copies(path).ids[ids[path][name]])
	return home.path_join(Folders.names_in(home)[0])

# Arrêtée juste avant, place prise au dernier moment, tenu par un autre programme : rien ne bouge.
func _refused_moves() -> void:
	var six := _world(tidy, "Six")
	var away := tidy.path_join("D Six ailleurs")
	_rename(six, away)
	var before := _files()
	Repair.stop_before = func(_step: Dictionary) -> bool: return true
	var fixed := Repair.fix(Repair.look())
	check(fixed.size() == 1 and not fixed[0].done and _changed(before).is_empty(), "stopped just before: nothing moves: %s" % [_changed(before)])
	Repair.stop_before = func(_step: Dictionary) -> bool:
		_write(six.path_join("repere.txt"), "à lui")
		return false
	fixed = Repair.fix(Repair.look())
	Repair.stop_before = Callable()
	check(fixed.size() == 1 and not fixed[0].done and FileAccess.file_exists(away.path_join("monde.json")) and Folders.names_in(six, true) == ["repere.txt"], "its place is taken at the last moment: nothing is written over: " + _told(fixed))
	_reset()
	if OS.has_feature("windows"):
		_rename(six, away)
		before = _files()
		var held := FileAccess.open(away.path_join("joueur.json"), FileAccess.READ)
		fixed = Repair.fix(Repair.look())
		held = null
		check(fixed.size() == 1 and not fixed[0].done and _changed(before).is_empty(), "held by another program: it stays whole where it is: %s %s" % [_told(fixed), _changed(before)])
		check(_all_done(Repair.fix(Repair.look())) and _changed(healthy).is_empty(), "free again: it comes back")
		_reset()

# Une instance dans la version d'aujourd'hui, encore rangée comme avant : chaque règle a sa ligne, et se répare seule.
func _updates() -> void:
	Instances._note(old, {"version": Launcher.current_version()})
	_make_version(old.path_join("launcher/0.1.2.6"))
	var broken := _files()
	var found := _look("an old arrangement", ["update", "update", "update"])
	check(_is_kind(found, Repair.UPDATE) and found.map(func(each: Dictionary) -> String: return each.id.get_slice("|", 2)) == ["versions", "worlds", "settings"], "an old arrangement: one line for each rule: %s" % [found.map(func(each: Dictionary) -> String: return each.id)])
	for rule: String in ["versions", "settings", "worlds"]:
		var one := Repair.look().filter(func(each: Dictionary) -> bool: return each.id.ends_with("|" + rule))
		var left := Repair.look().map(func(each: Dictionary) -> String: return each.id).filter(func(id: String) -> bool: return not id.ends_with("|" + rule))
		check(Repair.needed(found, one).is_empty(), "%s: nothing else is needed" % rule)
		var fixed := Repair.fix(one)
		check(fixed.size() == 1 and fixed[0].done and Repair.look().map(func(each: Dictionary) -> String: return each.id) == left, "%s: only this one is done: %s" % [rule, _told(fixed)])
	check(Rules.pending().is_empty() and Repair.look().is_empty() and FileAccess.file_exists(old.path_join("parametres/video/affichage-et-qualite.json")) and not Launcher._program_in(old.path_join("launcher/versions/0.1.2.6")).is_empty(), "an old arrangement: all is up to date")
	_check_kept("an old arrangement", broken, _files())
	_read_by_game("an old arrangement")
	# Pas encore rangé, et abîmé : réparé, puis rangé, d'un coup ; ce qui se lisait encore est là.
	var theme := tidy.path_join("parametres/video/affichage-et-qualite.json")
	_rename(theme, tidy.path_join("parametres/video.json"))
	_break(tidy.path_join("parametres/video.json"), "half")
	found = _look("damaged settings, at their old place", ["settings", "update"])
	check(Repair.needed(found, found.filter(func(each: Dictionary) -> bool: return each.kind == Repair.UPDATE)).size() == 1, "to arrange them, they must be repaired")
	var both := Repair.fix(found)
	check(_all_done(both) and not FileAccess.file_exists(tidy.path_join("parametres/video.json")) and _json(theme) is Dictionary and Repair.look().is_empty(), "damaged settings, at their old place: repaired, then arranged: " + _told(both))
	_reset()
	# Les deux à la fois : le jeu ne lit que les nouveaux, les anciens restent (file_rules.gd).
	_write(tidy.path_join("parametres/video.json"), "{\"a_premier\": 9}")
	_only_said("old settings beside the new ones", [])

# Une version devinée ne dit pas où est la bonne place : rien n'est proposé tant que la fiche n'est pas revenue.
func _unsure() -> void:
	for how: String in ["zeros", "missing"]:
		Instances._note(old, {"version": Launcher.current_version()})
		_break(old.path_join("instance.json"), how)
		check(Repair.look().all(func(each: Dictionary) -> bool: return each.kind != Repair.UPDATE), "its note is lost (%s): nothing to update yet" % how)
		_reset()
	Instances._note(old, {"version": Launcher.current_version(), "rangement": 2})
	_look("arranged by a later launcher: nothing to update", ["-newer"])
	_reset()

# L'ancien dossier des instances, revenu après coup.
func _bureau_updates() -> void:
	var before := common.get_base_dir().path_join(Instances.OLD_FOLDER)
	_copy_folder(old, before.path_join("Revenue"))
	_write(common.get_base_dir().path_join(Instances.OLD_ASIDE).path_join("2026-12-25/note.txt"), "mis de côté")
	_break(common.path_join("worlds.json"), "half")
	_break(_world(tidy, "Un").path_join("joueur.json"), "zeros")
	var its := _files(false, before.path_join("Revenue")).values()
	var found := _look("the old folder of the instances is back", ["files", "list", "update", "update"])
	found.reverse()
	var fixed := Repair.fix(found)
	check(_all_done(fixed) and fixed.size() == 4 and fixed[-1].path == Instances.bureau() and _files(false, Instances.root.path_join("Revenue")).values() == its and not DirAccess.dir_exists_absolute(before) and Repair.look().is_empty(), "the old folder of the instances: they come, the desk last: " + _told(fixed))
	check(FileAccess.get_file_as_string(common.get_base_dir().path_join(Instances.ASIDE).path_join("2026-12-25/note.txt")) == "mis de côté", "what was put aside comes too")
	_reset()

# Une seule ligne, chacune à son tour : les autres pannes restent exactement telles quelles.
func _one_line() -> void:
	_break_all()
	var broken := _files()
	var found := Repair.look()
	_reset()
	for one: Dictionary in found:
		_break_all()
		var asked := [one] + Repair.needed(found, [one])
		var others := found.filter(func(each: Dictionary) -> bool: return not asked.any(func(mine: Dictionary) -> bool: return mine.id == each.id))
		var fixed := Repair.fix(asked)
		var left := Repair.look()
		check(_all_done(fixed) and fixed.size() == asked.size(), "« %s » alone, with %d more: repaired: %s" % [one.id, asked.size() - 1, _told(fixed)])
		check(_sorted(left.map(func(each: Dictionary) -> String: return each.id + each.words)) == _sorted(others.map(func(each: Dictionary) -> String: return each.id + each.words)), "« %s » alone: the others are still there, the same" % one.id)
		# Un seul fichier d'une autre panne aurait bougé ?
		var now := _files()
		var touched := []
		for each: Dictionary in others:
			for step: Dictionary in each.steps:
				if step.do == "put" and now.get(step.to.trim_prefix(base + "/")) != broken.get(step.to.trim_prefix(base + "/")):
					touched.append(step.to)
		check(touched.is_empty(), "« %s » alone: no other damaged file is touched: %s" % [one.id, touched])
		check(not Repair.kept.is_empty() and DirAccess.dir_exists_absolute(Repair.kept), "« %s » alone: its copy is made all the same" % one.id)
		_reset()
	# Ce que la réparation découvre elle-même est fini : un monde mal placé, dans une liste.
	_break(old.path_join("launcher/bibliotheque.json"), "half")
	_copy_folder(_world(old, "Six"), old.path_join("Venu"))
	var data: Dictionary = _json(old.path_join("Venu/monde.json"))
	_write(old.path_join("Venu/monde.json"), JSON.stringify(Copies._whole(data.merged({"id": "777", "nom": "Venu"}, true)), "\t"))
	var fixed := Repair.fix(_look("a misplaced world and a damaged library", ["launcher", "misplaced"]).filter(func(each: Dictionary) -> bool: return each.kind == Repair.MISPLACED))
	check(_all_done(fixed) and fixed.size() == 2 and _kinds(Repair.look()) == ["launcher"] and _lines_at(old.path_join("worlds.json")).any(func(line: Dictionary) -> bool: return line.id == "777"), "its line comes with it, the library waits: " + _told(fixed))
	_reset()

# Tout un endroit d'un coup, et rien d'ailleurs.
func _one_place() -> void:
	for path: String in ["", old, tidy, stay]:
		_break_all()
		var found := Repair.look()
		var fixed := Repair.fix(found.filter(func(each: Dictionary) -> bool: return each.path == path))
		var left := Repair.look()
		check(_all_done(fixed) and fixed.all(func(each: Dictionary) -> bool: return each.path == path) and left.all(func(each: Dictionary) -> bool: return each.path != path) and left.size() == found.size() - fixed.size(), "%s, all at once: %d repaired, %d left elsewhere" % [_short(path), fixed.size(), left.size()])
		_reset()

# Un monde passé d'une liste à l'autre, sa ligne restée dans la première : réparée seule, arrêtée ou refusée au milieu, il est toujours dans une liste, avec sa ligne entière.
func _two_lists() -> void:
	var lists := [old.path_join("worlds.json"), old.path_join("mondes-versions.json")]
	var move := func() -> void:
		_edit_list(lists[0], func(worlds: Array) -> void: worlds[0]["jamais_vu"] = 5)
		_rename(_world(old, "Un"), old.path_join("mondes-versions/V Un"))
	var there := func() -> bool: return lists.any(func(list: String) -> bool: return _lines_at(list).any(func(line: Dictionary) -> bool: return line.id == ids[old]["Un"] and line.get("jamais_vu") == 5.0))
	move.call()
	var found := _look("a world moved to another list", ["list", "list"])
	for each: Dictionary in found:
		var fixed := Repair.fix([each] + Repair.needed(found, [each]))
		check(_all_done(fixed) and there.call() and _read_all()[old].has("V Un"), "« %s » alone: the world is still in a list, with its whole line: %s" % [each.id, _told(fixed)])
		_reset()
		move.call()
	# Un fichier ouvert ailleurs ne refuse d'être remplacé que sous Windows.
	for how: String in (["stopped", "held"] if OS.has_feature("windows") else ["stopped"]):
		var writes := [0]
		Repair.stop_before = func(_step: Dictionary) -> bool:
			writes[0] += 1
			return how == "stopped" and writes[0] == 2
		var holder := FileAccess.open(lists[1], FileAccess.READ) if how == "held" else null
		var fixed := Repair.fix(Repair.look())
		holder = null
		Repair.stop_before = Callable()
		check(not _all_done(fixed) and there.call(), "%s in the middle: the world is still in a list: %s" % [how, _told(fixed)])
		check(_all_done(Repair.fix(Repair.look())) and Repair.look().is_empty() and there.call() and _lines_at(lists[0]).all(func(line: Dictionary) -> bool: return line.id != ids[old]["Un"]) and _read_all()[old].has("V Un"), "%s in the middle: the next time finishes" % how)
		_reset()
		move.call()
	_reset()

func _what_goes_with() -> void:
	_break_all()
	var found := Repair.look()
	var kinds := func(path: String, kind: String) -> Array:
		return _sorted(Repair.needed(found, found.filter(func(each: Dictionary) -> bool: return each.path == path and each.id.get_slice("|", 1) == kind)).map(func(each: Dictionary) -> String: return each.id.get_slice("|", 1)))
	check(kinds.call("", "base") == ["list"] and kinds.call("", "list") == ["base"], "the note of a world and its list go together")
	check(kinds.call("", "settings").is_empty() and kinds.call("", "files").is_empty() and kinds.call(tidy, "base").is_empty(), "settings, files of a world, a world in real folders: alone")
	check(kinds.call(old, "files") == ["note"] and kinds.call(old, "restore") == ["list", "note"] and kinds.call(old, "note").is_empty(), "the note of an instance goes first, and needs nothing")
	check(Repair.needed(found, found).is_empty() and Repair.needed(found, []).is_empty(), "everything, or nothing: nothing more")
	_reset()

# Un numéro de programme que Windows a redonné à un autre (#470).
func _numbers() -> void:
	_break(old.path_join("worlds.json"), "half")
	var note := old.path_join("launcher/ouverte-4242.txt")
	_write(note, "")
	var written := FileAccess.get_modified_time(note)
	Repair.running = func() -> Dictionary: return {4242: "orbmeka.exe"}
	for each: Array in [[-3600, ["-open"]], [1, ["-open"]], [3600, ["-open", "list"]]]:
		Repair.started = func(_id: int) -> float: return float(written + each[0])
		_look("its program started %d s after its note" % each[0], each[1])
	# Celui-là n'est dans aucune instance : le dossier OrbMeka attend.
	Repair.started = func(_id: int) -> float: return 0.0
	_look("Windows does not say when it started", ["-open"])
	Repair.started = Callable()
	_erase(note)
	Repair.running = Callable()
	Repair._forget()
	if OS.has_feature("windows"):
		# Avec les vrais programmes : celui-ci, écrit par lui-même il y a un instant, ou par un autre avant lui.
		var me := OS.get_process_id()
		var start := Repair._start_of(me)
		check(absf(start - Time.get_unix_time_from_system()) < 900.0 and Repair._start_of(me) == start, "Windows says when a program started: %d s ago" % int(Time.get_unix_time_from_system() - start))
	_reset()

func _protected_folder() -> void:
	var file := tidy.path_join("mondes/En famille/dossier.json")
	_break(file, "zeros")
	var found := _look("a protected folder, its note damaged", ["folder"])
	check(found[0].words.contains("En famille") and found[0].words.contains("restent protégés"), "it says that its worlds stay protected: " + found[0].words)
	check(_all_done(Repair.fix(found)) and _json(file).get("protege") == true, "and they do")
	_reset()

func _good_to_know() -> void:
	check(Repair.notes().is_empty(), "nothing to know: %s" % [Repair.notes()])
	_make_version(common.path_join("launcher/0.1.2.6"))
	Rules.note("settings", tidy, tidy.path_join("parametres/video.json"), tidy.path_join("parametres/video/affichage-et-qualite.json"))
	Rules.note("settings", tidy, tidy.path_join("parametres/menus.json"), tidy.path_join("parametres/menus/menus.json"))
	Rules.note("instances", "", common.get_base_dir().path_join(Instances.OLD_FOLDER), Instances.root)
	var before := _files(true)
	var told := Repair.notes()
	check(_files(true) == before and _kinds(Repair.look()).is_empty(), "they are not failures, and reading them changes nothing")
	print("    " + "\n    ".join(told.map(func(each: Dictionary) -> String: return "[%s] %s" % [each.where, each.words])))
	check(told.size() == 3 and told[0].where == Instances.MAIN and told[0].words.contains("normal") and told[1].where == Instances.BUREAU and told[2].where == "Dossiers" and told[2].words.contains("ses réglages, dans « parametres ».") and told[1].words.contains(" : de « "), "the versions of the OrbMeka folder, then what was tidied, the latest first")
	_reset()

# La page d'aujourd'hui les montre et les répare telles quelles.
func _on_the_page() -> void:
	_copy_folder(old, Instances.bureau().path_join("Sortie"))
	_rename(_world(tidy, "Six"), tidy.path_join("D Six ailleurs"))
	_rename(_world(tidy, "Un").path_join("joueur.json"), _world(tidy, "Un").path_join("joueur.json.tmp"))
	var page := _open_page()
	page.look()
	await _wait(page)
	check(page.state == Page.FOUND and _cards(page).size() == 3 and page.fix_button.visible, "each has its card on the page")
	page.fix()
	await _wait(page)
	check(page.state == Page.DONE and page.shown.size() == 3 and page.shown.all(func(each: Dictionary) -> bool: return each.done) and page.heading.text == "C'est réparé.", "and all is repaired: " + page.heading.text)
	page.free()
	_reset()
