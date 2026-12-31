extends SceneTree
# 0.1.3.9 (#237) : OrbMeka Bureau ne se prend jamais pour le jeu : ses dossiers, le bac à sable, les données d'une instance prises pour les vraies, aucune instance où entrer,
# « Mon jeu » dans la bonne version, on ne touche pas à une instance où l'on joue, un seul bureau à la fois, la note que le jeu et lui écrivent. Et rien ne change pour le jeu.
# Tout dans un dossier d'essai. Les « programmes » lancés sont de petits scripts de Windows, ou ce test une deuxième fois (sans fenêtre).
const Launcher = preload("res://scripts/menus/launcher.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Copies = preload("res://scripts/world/world_copies.gd")
const Options = preload("res://scripts/launcher/desk_options.gd")
const Essais = preload("res://tools/essais.gd")
const TOGETHER := "--ensemble"
const OLD := "0.1.3.5"
const FIRST := "0.1.3.6"
# Plus récente que toutes : jamais à refaire quand le jeu change de numéro.
const NEXT := "99.0"
const KEYS := 40
var checks := 0
var failures := 0
var trial := ""
var trial_name := "ba%d" % OS.get_process_id()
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

func wait_for(done: Callable, most := 20000) -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < most:
		if done.call():
			return true
		await process_frame
	return false

func put(path: String, words: String) -> void:
	assert(Essais.dedans(path, Essais.ROOT.path_join(trial_name)))
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(words)
	file.close()

func text(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "(absent)"

# Tous les dossiers et les fichiers, avec leur contenu, sans passer par un lien.
func tree_of(place: String, inside := "") -> Dictionary:
	var result := {}
	var dir := DirAccess.open(place.path_join(inside))
	if dir != null:
		for name in dir.get_files():
			result[inside.path_join(name)] = FileAccess.get_md5(place.path_join(inside).path_join(name))
		for name in dir.get_directories():
			result[inside.path_join(name)] = "lien" if dir.is_link(name) else ""
			if not dir.is_link(name):
				result.merge(tree_of(place, inside.path_join(name)))
	return result

func appdata() -> String:
	return OS.get_environment("APPDATA").replace("\\", "/")

func kept() -> Dictionary:
	return Folders.read(Instances.root.path_join(Instances.CHOICE))

func signs() -> Array:
	return Folders.names_in(Instances._desk_place(), true)

# Comme un programme qui vient de s'ouvrir, avec ces données ; desk : c'est le bureau, avec ces mots.
func open_program(home: String, desk := true, words := [], program := "") -> void:
	forget()
	Desk.forced = desk
	Desk.words = PackedStringArray(words)
	OS.set_environment("APPDATA", home.replace("/", "\\"))
	if not program.is_empty():
		Instances.program_path = program
	Instances.begin()

func forget() -> void:
	Instances._stay_in("")
	Instances.let_go()
	Instances.leave_desk()
	Instances.common = ""
	Instances.root = ""
	Instances.chosen = ""
	Instances.after = ""
	Instances.news = ""
	Instances.refused = ""
	Instances.way_out = ""
	Instances._stuck = {}
	Instances._brought = false
	Instances.last_error = ""
	Instances.alone = false
	Instances.waiting = false
	Instances.program_path = OS.get_executable_path()
	Launcher.root = usual_root
	Launcher.home = ""
	Launcher.notes = ""
	Launcher.sources = Callable()

# Un PC : ce qui tient lieu d'APPDATA.
func pc(name: String) -> String:
	var home := trial.path_join(name)
	DirAccess.make_dir_recursive_absolute(home)
	return home

func install(place: String, version: String, program := "OrbMeka.exe") -> void:
	put(place.path_join(version).path_join(program), "programme " + version)

# Une fenêtre du jeu ouverte là.
func window_in(path: String) -> FileAccess:
	var file := path.path_join("launcher/%s-1.txt" % Folders.OPEN_FILE)
	put(file, "")
	return FileAccess.open(file, FileAccess.READ)

func _run() -> void:
	trial = ProjectSettings.globalize_path(Essais.ROOT).path_join(trial_name)
	if TOGETHER in OS.get_cmdline_user_args():
		await _other_program(OS.get_cmdline_user_args())
		return
	var real := OS.get_environment("APPDATA")
	Essais.dossier(trial_name)
	_check_programs()
	if Launcher.supported():
		_check_new_pc()
		_check_sandbox()
		_check_wrong_data()
		_check_never_inside()
		_check_mine()
		_check_playing()
		_check_one_desk()
		_check_newer()
		await _check_launch()
		await _check_open_desk()
		await _check_numbers()
		await _check_together()
		_check_game()
	else:
		print("(instances: Windows only)")
	forget()
	Desk.forced = null
	Desk.words = OS.get_cmdline_user_args()
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	print("RESULT: %d desk apart checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# --- Jamais une version du jeu ---

func _check_programs() -> void:
	var place := trial.path_join("programmes")
	for name: String in ["OrbMeka-Bureau.exe", "ORBMEKA-BUREAU.EXE", "OrbMeka-Bureau (1).exe"]:
		var folder := place.path_join(str(name.hash()))
		put(folder.path_join(name), "bureau")
		check(Launcher._program_in(folder).is_empty(), "never taken for the game: " + name)
		put(folder.path_join("OrbMeka.exe"), "jeu")
		check(Launcher._program_in(folder).get_file() == "OrbMeka.exe", "nor before the game beside it")
	check(not Launcher.is_desk("OrbMeka.exe") and not Launcher.is_desk("OrbMeka.jeu"), "the game is not the desk")

func _check_new_pc() -> void:
	var home := pc("neuf")
	open_program(home)
	var place := home.path_join("Godot/app_userdata")
	check(Instances.refused.is_empty() and Instances.common == place.path_join("OrbMeka") and Instances.root == place.path_join("OrbMeka-bureau/instances") and Launcher.root == place.path_join("OrbMeka/launcher"), "a new PC: its folders are worked out from APPDATA")
	var mine := Instances.root.path_join("Mon jeu")
	check(Instances.chosen == mine and Instances.here.is_empty() and Instances.version_of(mine) == current, "« Mon jeu » is made and chosen, in the version published with it; nobody is inside")
	check(Instances.after.is_empty() and Instances.news.is_empty() and not Instances.alone and appdata() == home, "nothing to ask, nothing to say")
	check(not kept().has("vue") and kept().mon_jeu == "Mon jeu", "it is not a version of the game: never noted as opened")
	check(signs() == ["ouvert-%d.txt" % OS.get_process_id()], "it says it is open: " + str(signs()))
	check(Folders.names_in(place) == ["OrbMeka", "OrbMeka-bureau"], "nothing beside them: " + str(Folders.names_in(place)))
	check(Folders.names_in(Launcher.root).filter(Launcher.valid_version).is_empty() and Folders.names_in(mine.path_join("launcher")).is_empty(), "never put away as a version of the game")
	var words := text(Instances.bureau().path_join(Instances.BUREAU_README))
	check(["programme", "moteur", "bureau.json", "contenu-du-jeu", "sauvegardes-de-partie", "avant-mes-reglages", "personnes", "(texte n° 8)"].all(func(name: String) -> bool: return words.contains(name)), "LISEZ-MOI.txt tells what its folders are")
	Instances.leave_desk()
	check(signs().is_empty(), "closed: it says so")

# --- Le bac à sable ---

func _check_sandbox() -> void:
	var home := pc("vrai")
	put(home.path_join("Godot/app_userdata/OrbMeka/worlds.json"), "{}")
	var box := pc("boîte à part")
	DirAccess.make_dir_recursive_absolute(box.path_join("Godot"))
	var before := tree_of(trial)
	DirAccess.make_dir_recursive_absolute(trial.path_join("vide"))
	before["vide"] = ""
	for wrong: Array in [[], [""], ["--retour"], [trial.path_join("absent")], ["boîte à part"], ["user://"], ["res://"], [trial.path_join("vide")], [home.path_join("Godot/app_userdata/OrbMeka/worlds.json")]]:
		open_program(home, true, [Desk.SANDBOX] + wrong)
		check(not Instances.refused.is_empty() and Instances.way_out.is_empty() and not Instances.on() and Instances.common.is_empty() and Launcher.root == usual_root and tree_of(trial) == before, "%s: nothing opens, nothing is written: %s" % [wrong, Instances.refused])
		check(not Instances.opens_here() and not Instances.opens_here(""), "and no world would open")
	open_program(home, true, [Desk.REPAIR, Desk.SANDBOX, box.replace("/", "\\") + "\\"])
	check(Instances.refused.is_empty() and Instances.bureau() == box.path_join("Godot/app_userdata/OrbMeka-bureau") and Instances.chosen.begins_with(box + "/") and Instances.home_of("") == box, "a good one: everything is in it: " + Instances.common)
	check(appdata() == home and tree_of(home) == {"Godot": "", "Godot/app_userdata": "", "Godot/app_userdata/OrbMeka": "", "Godot/app_userdata/OrbMeka/worlds.json": FileAccess.get_md5(home.path_join("Godot/app_userdata/OrbMeka/worlds.json"))}, "the real folders have not changed")

# --- Ouvert avec les données d'une instance ---

func _check_wrong_data() -> void:
	var home := pc("lien")
	open_program(home, false)
	var mine := Instances.here
	var inside := Instances.home_of(mine)
	check(not mine.is_empty() and inside.contains("/launcher/liens/"), "the game is in « Mon jeu », by its link")
	forget()
	var before := tree_of(trial)
	OS.set_environment(Instances.GIVEN_COMMON, home.path_join(Instances.TAIL))
	OS.set_environment(Instances.GIVEN_INSTANCE, mine)
	open_program(inside)
	check(not Instances.refused.is_empty() and Instances.way_out == home and not Instances.on() and tree_of(trial) == before, "opened by the game with its data: nothing is written, and it knows the way out: " + Instances.way_out)
	check(OS.get_environment(Instances.GIVEN_COMMON).is_empty() and OS.get_environment(Instances.GIVEN_INSTANCE).is_empty(), "the game's own words are not passed on")
	open_program(inside.to_upper())
	check(Instances.way_out == home.to_upper() and not Instances.on(), "in capitals too")
	open_program(home, true, [Desk.SANDBOX, inside])
	check(Instances.way_out == home and not Instances.on(), "given as a sandbox too")
	# Une instance à la place du dossier OrbMeka, par un autre chemin que son lien.
	var other := pc("détour")
	var above := other.path_join(Instances.TAIL).get_base_dir()
	DirAccess.make_dir_recursive_absolute(above)
	Instances._link(above.path_join("OrbMeka"), mine)
	open_program(other)
	check(Instances.way_out == home and not Instances.on() and Folders.names_in(above) == ["OrbMeka"], "an instance where the OrbMeka folder should be: " + Instances.way_out)
	DirAccess.remove_absolute(above.path_join("OrbMeka"))
	# Une fiche posée là par erreur : aucun autre dossier où aller, et jamais en rond.
	put(above.path_join("OrbMeka/instance.json"), "{}")
	open_program(other)
	check(Instances.way_out.is_empty() and Instances.refused.contains("instance.json") and Instances.reopen() == -1 and Folders.names_in(above) == ["OrbMeka"], "a stray instance.json: said, never in circles: " + Instances.refused)
	# Le moteur, lui, a eu le temps d'y faire ses dossiers.
	var engine := inside.path_join("Godot/app_userdata/OrbMeka-bureau/moteur/logs/godot.log")
	put(engine, "journal")
	open_program(home)
	check(Instances.chosen == mine and not DirAccess.dir_exists_absolute(inside.path_join("Godot/app_userdata/OrbMeka-bureau")) and Instances.is_instance(mine), "what the engine left behind the link goes at the next start, alone")
	put(engine, "journal")
	put(inside.path_join("Godot/app_userdata/OrbMeka-bureau/instances/Mon jeu/instance.json"), "{}")
	open_program(home)
	check(FileAccess.file_exists(engine), "with anything else beside it: nothing goes")
	Essais._remove_folder(ProjectSettings.localize_path(inside.path_join("Godot/app_userdata/OrbMeka-bureau")))

# --- Jamais dans une instance ---

func _check_never_inside() -> void:
	var home := pc("dedans")
	open_program(home)
	var mine := Instances.chosen
	var same := Instances.create("", "Pareil", current)
	var old := Instances.create("", "Vieille", OLD)
	for path: String in [same, old, "", mine, same]:
		check(not Instances.choose(path) and Instances.last_error.is_empty() and Instances.chosen == path and Instances.here.is_empty() and not Instances.opens_here() and appdata() == home, "« %s » chosen, never entered" % Instances.name_of(path))
		check(Instances.index_of(path) == (Instances.common if path.is_empty() else Instances.data_of(path, true)).path_join("worlds.json"), "its list of worlds is its own, never the one of this program")
	check(not DirAccess.dir_exists_absolute(same.path_join("launcher")) or Folders.names_in(same.path_join("launcher"), true).is_empty(), "nothing is held open in it")
	check(Launcher.notes_folder() == Instances.data_of(same, true).path_join("launcher") and Launcher.place() == Instances.versions_of(same), "but the launcher is the one of the instance chosen")
	var now := Instances.rename(same, "Autrement")
	check(now.get_file() == "Autrement" and Instances.chosen == now and Instances.here.is_empty() and appdata() == home, "renamed: still chosen, still not inside")
	open_program(home)
	check(Instances.chosen == now and Instances.here.is_empty() and Instances.after.is_empty(), "the next start: the last one chosen")
	Instances.choose("")
	check(Instances.only_old() and Instances.main_version() == Instances.LAST_OLD and Instances.worlds_in("").count == 0, "« Anciennes versions du jeu » as before")
	DirAccess.rename_absolute(now, now + " ailleurs")
	Instances._keep({"choisie": "Autrement"})
	open_program(home)
	check(Instances.chosen == mine, "gone: « Mon jeu »")
	# Son programme rangé par le joueur dans une instance : elle n'est pas la sienne pour autant.
	open_program(home, true, [], old.path_join("launcher/versions/0.1.3.9/OrbMeka-Bureau.exe"))
	check(Instances.chosen == mine and Instances.after.is_empty(), "opened from an instance's folder: no difference")

# --- « Mon jeu » ---

func _check_mine() -> void:
	for each: Array in [["m1", [OLD], current], ["m2", [OLD, FIRST], FIRST], ["m3", [FIRST, NEXT], NEXT]]:
		var home := pc(each[0])
		for version: String in each[1]:
			install(home.path_join(Instances.TAIL).path_join("launcher"), version)
		put(home.path_join(Instances.TAIL).path_join("launcher/%s/OrbMeka-Bureau.exe" % NEXT), "bureau")
		open_program(home)
		check(Instances.chosen.get_file() == "Mon jeu" and Instances.version_of(Instances.chosen) == each[2], "with %s on this PC, « Mon jeu » is made in the %s" % [each[1], Instances.version_of(Instances.chosen)])
		check(not Instances.versions_on_pc().has(NEXT) or NEXT in each[1], "the desk put there is not a version of the game")
	# Déjà là, plus ancienne : le bureau n'y touche pas ; le jeu, ouvert d'un double-clic, la fait passer à la sienne, comme avant.
	var home := pc("m2")
	var mine := home.path_join("Godot/app_userdata/OrbMeka-bureau/instances/Mon jeu")
	var note := text(mine.path_join(Instances.NOTE))
	open_program(home)
	check(Instances.after.is_empty() and text(mine.path_join(Instances.NOTE)) == note, "older than the desk: left in its version, nothing asked")
	open_program(home, false)
	check(Instances.after == Instances.UPGRADE and kept().vue == current, "the game itself passes it to its version, as before")
	# Des mondes dans le dossier OrbMeka : le bureau pose la question, sauf si l'on joue dans « Mon jeu » à cet instant.
	put(home.path_join(Instances.TAIL).path_join("worlds.json"), JSON.stringify({"worlds": [{"id": "a", "name": "Vallée"}]}))
	open_program(home)
	check(Instances.after == Instances.OLD_WORLDS and Instances.last_error.is_empty(), "old worlds: the desk asks too")
	var window := window_in(mine)
	open_program(home)
	check(Instances.after.is_empty() and Instances.chosen == mine and Instances.last_error.is_empty(), "not while the game is open there")
	# Sa fiche refaite sans sa marque, et d'un vieux launcher : rien ne s'y écrit non plus tant qu'on y joue.
	var bare := {"version": current, "rangement": 1, "launcher": 1}
	put(mine.path_join(Instances.NOTE), JSON.stringify(bare))
	open_program(home)
	check(Instances.chosen == mine and Folders.read(mine.path_join(Instances.NOTE)).size() == bare.size(), "its instance.json is not written either")
	window = null
	open_program(home)
	check(Instances.chosen == mine and Instances._is_marked(mine) and Instances.launcher_of(mine) == Instances.DESK, "the game closed: put right")

# --- Une instance où l'on joue ---

func _check_playing() -> void:
	var home := pc("joue")
	open_program(home)
	var place := Instances.create_folder("", "Rangement")
	var path := Instances.create(place, "Partie", current)
	install(path.path_join(Instances.OLD_VERSIONS), NEXT)
	var free := Instances.create("", "Libre", current)
	var window := window_in(path)
	var before := tree_of(Instances.root)
	var tries := {
		"renamed": func() -> bool: return not Instances.rename(path, "Ailleurs").is_empty(),
		"moved": func() -> bool: return not Instances.move_to(path, "").is_empty(),
		"its folder renamed": func() -> bool: return not Instances.rename(place, "Autre rangement").is_empty(),
		"its folder removed": func() -> bool: return Instances.remove_folder(place),
		"in the Poubelle": func() -> bool: return Instances.trash(path),
		"passed to another version": func() -> bool: return not Instances.set_version(path, NEXT).is_empty(),
		"passed to an old version": func() -> bool: return not Instances.set_version(path, "0.0.9.8").is_empty(),
		"its worlds arranged": func() -> bool: return Instances.arrange_worlds(path, "0.0.9.8"),
	}
	for name: String in tries:
		check(not tries[name].call() and Instances.last_error.contains("autre fenêtre"), "never %s while the game is open there: %s" % [name, Instances.last_error])
	Instances.last_error = ""
	Instances._settle_versions(path)
	check(Instances.last_error.is_empty() and not Instances.choose(path) and Instances.chosen == path and Instances.last_error.is_empty(), "it can be chosen all the same")
	Instances.choose(Instances.default_instance())
	var after := tree_of(Instances.root)
	for name: String in [Instances.CHOICE, "Rangement/Partie/instance.json"]:
		before.erase(name)
		after.erase(name)
	check(after == before, "and nothing in it has changed")
	# Le jeu entre pendant que le bureau regarde ailleurs : chaque changement le revoit.
	check(not Instances.rename(free, "Libre 2").is_empty(), "another one, where nobody plays: renamed")
	window = null
	check(Instances.set_version(path, NEXT) == path and Instances.version_of(path) == NEXT, "the game closed: everything is possible again")
	path = Instances.rename(path, "Ailleurs")
	check(path.get_file() == "Ailleurs" and Instances.trash(path) and not DirAccess.dir_exists_absolute(path), "renamed, then in the Poubelle")
	# « Jouer » garde sa place, comme avant.
	Instances.choose(Instances.root.path_join("Libre 2"))
	check(Instances.reserve() and FileAccess.file_exists(Instances.chosen.path_join("launcher/ouverte-%d.txt" % OS.get_process_id())), "« Jouer » holds the instance until the game is in it")
	Instances.hand_over()
	check(Instances._kept_file != null, "kept while the game has not come")
	window = window_in(Instances.chosen)
	Instances.hand_over()
	check(Instances._kept_file == null and not Instances.reserve(), "handed over as soon as it is there; nobody else can play in it")
	window = null

# --- Un seul bureau à la fois ---

func _check_one_desk() -> void:
	var home := pc("seul")
	open_program(home)
	Instances.leave_desk()
	var sign := Instances._desk_place().path_join("ouvert-1.txt")
	put(sign, "")
	var other := FileAccess.open(sign, FileAccess.READ)
	check(Instances.desk_open(), "another desk is open: seen")
	var before := tree_of(home)
	open_program(home)
	check(Instances.refused == Instances.DESK_OPEN and Instances.way_out.is_empty() and not Instances.on() and tree_of(home) == before, "the second one stops there, and writes nothing")
	open_program(home, false)
	check(not Instances.here.is_empty() and Instances.desk_open(), "the game opens as usual, and knows the desk is there")
	other = null
	open_program(home)
	check(Instances.refused.is_empty() and not Instances.desk_open() and signs() == ["ouvert-%d.txt" % OS.get_process_id()], "closed, or crashed: the next one opens")
	check(Instances.take_desk() and signs().size() == 1, "asked twice: still one sign")
	# Windows ne laisse pas écrire là : jamais « déjà ouvert ».
	var shut := pc("fermé")
	put(shut.path_join("Godot/app_userdata/OrbMeka-bureau/programme"), "")
	before = tree_of(shut)
	open_program(shut)
	check(not Instances.refused.is_empty() and Instances.refused != Instances.DESK_OPEN and not Instances.on() and tree_of(shut) == before, "its folder cannot be written: said, nothing opens: " + Instances.refused)

# Rangé par une version future du bureau : rien ne s'écrit.
func _check_newer() -> void:
	var home := pc("futur")
	open_program(home)
	var file := Instances.bureau().path_join(Instances.BUREAU_NOTE)
	Instances.leave_desk()
	put(file, JSON.stringify({"organisation": Instances.BUREAU_LAYOUT + 1}))
	var before := tree_of(home)
	open_program(home)
	check(Instances.refused.contains("plus récente") and not Instances.on() and tree_of(home) == before, "laid out by a newer desk: said, and left as it is")
	put(file, JSON.stringify({"organisation": Instances.BUREAU_LAYOUT + 1, Instances.READABLE: Instances.BUREAU_LAYOUT}))
	open_program(home)
	check(Instances.refused.is_empty() and Instances.on(), "unless it says this one can use it")

# --- Lancer le jeu, lancer le bureau ---

# Un faux programme : il écrit ce qu'on lui a donné.
func _probe(place: String) -> String:
	put(place.path_join("sonde.cmd"), "@echo %APPDATA%;%ORBMEKA_COMMUN%;%ORBMEKA_INSTANCE%;%* > \"%~dp0dit.tmp\"\r\n@move /y \"%~dp0dit.tmp\" \"%~dp0dit.txt\" > nul\r\n")
	return place.path_join("sonde.cmd")

# [APPDATA, ORBMEKA_COMMUN, ORBMEKA_INSTANCE, ses mots].
func _said(probe: String) -> Array:
	var file := probe.get_base_dir().path_join("dit.txt")
	await wait_for(func() -> bool: return FileAccess.file_exists(file), 10000)
	var words := Array(text(file).strip_edges().replace("\\", "/").split(";"))
	DirAccess.remove_absolute(file)
	return words

func _check_launch() -> void:
	var home := pc("lance")
	var box := pc("lance-boite")
	DirAccess.make_dir_recursive_absolute(box.path_join("Godot"))
	for words: Array in [[], [Desk.SANDBOX, box]]:
		open_program(home, true, words)
		var data := home if words.is_empty() else box
		var said := data.path_join("jeu.txt")
		# Le vrai lancement, avec l'invite de commandes de Windows à la place du jeu.
		var place := Instances.versions_of(Instances.chosen).path_join(current)
		DirAccess.make_dir_recursive_absolute(place)
		DirAccess.copy_absolute(OS.get_environment("ComSpec"), place.path_join("OrbMeka.exe"))
		put(Instances.versions_folder(Instances.chosen).path_join(current).path_join("OrbMeka-Bureau.exe"), "bureau")
		var pid := Instances.launch(current, ["/d", "/c", "(set & echo mots=%%cmdcmdline%%) > %s & rem" % said.replace("/", "\\")])
		await wait_for(func() -> bool: return text(said).contains("mots="), 10000)
		var lines := Array(text(said).replace("\\", "/").split("\n")).map(func(line: String) -> String: return line.strip_edges())
		check(pid > 0 and ("APPDATA=" + Instances.home_of(Instances.chosen)) in lines and Instances.home_of(Instances.chosen).begins_with(data + "/"), "the game is launched with the data of its instance (%s)" % data.get_file())
		check(("ORBMEKA_COMMUN=" + Instances.common) in lines and ("ORBMEKA_INSTANCE=" + Instances.chosen) in lines and lines.any(func(line: String) -> bool: return line.begins_with("mots=") and line.contains("-- --jouer")), "and with the same words as ever")
		check(("ORBMEKA_LANCEUR=%d %s" % [OS.get_process_id(), current]) in lines and OS.get_environment(Instances.GIVEN_LAUNCHER).is_empty(), "and it is told who launches it, and in which version")
		check(appdata() == home and OS.get_environment(Instances.GIVEN_COMMON).is_empty() and Instances.here.is_empty(), "the desk itself has not moved")

func _check_open_desk() -> void:
	var home := pc("ouvre")
	var probe := _probe(home.path_join("sonde"))
	# Depuis le jeu, dans une instance, même s'il a reçu les mots d'un launcher.
	open_program(home, false)
	check(appdata() == Instances.home_of(Instances.here) and appdata() != home, "the game is in its instance")
	OS.set_environment(Instances.GIVEN_COMMON, Instances.common)
	OS.set_environment(Instances.GIVEN_INSTANCE, Instances.here)
	var inside := appdata()
	check(Instances.run_desk(probe, [Desk.BACK]) > 0 and await _said(probe) == [home, "", "", "-- --retour"], "opened by the game: with the real data, and none of the game's words")
	check(appdata() == inside, "the game has not moved")
	check(Instances.run_desk(home.path_join("absent.exe")) == -1, "no program: -1")
	# Par lui-même : le gardien, une autre version.
	open_program(home)
	check(Instances.run_desk(probe, [Desk.GUARD, "12"], ["--headless"]) > 0 and await _said(probe) == [home, "", "", "--headless -- --gardien 12"], "the desk opens its guard")
	check(Instances.run_desk(probe) > 0 and await _said(probe) == [home, "", "", ""], "no word: none is invented")
	var box := pc("ouvre-boite")
	DirAccess.make_dir_recursive_absolute(box.path_join("Godot"))
	open_program(home, true, [Desk.SANDBOX, box])
	check(Instances.run_desk(probe, [Desk.GUARD, "12"]) > 0 and await _said(probe) == [home, "", "", "-- --gardien 12 --dossier " + box], "its sandbox goes with it")
	# Se relancer au bon endroit.
	open_program(home, false)
	inside = Instances.home_of(Instances.here)
	open_program(inside, true, [Desk.REPAIR], probe)
	check(Instances.reopen() > 0 and await _said(probe) == [home, "", "", "-- --reparer"], "opened with the data of an instance: opened again with the real ones, and the same words")
	open_program(home, true, [Desk.SANDBOX, inside, Desk.BACK], probe)
	check(Instances.reopen() > 0 and await _said(probe) == [home, "", "", "-- --dossier %s --retour" % home], "a sandbox which was one: the right one")
	open_program(home)
	check(Instances.reopen() == -1, "nothing wrong: nothing to open again")

# Windows redonne un jour le numéro du jeu fermé à un autre programme.
func _check_numbers() -> void:
	var home := pc("numero")
	for name: String in ["OrbMeka.exe", "OrbMeka-Bureau.exe"]:
		var program := home.path_join(name)
		DirAccess.copy_absolute(OS.get_environment("ComSpec"), program)
		var pid := OS.create_process(program, ["/d", "/c", "ping -n 30 127.0.0.1 > nul"])
		var note := home.path_join("retour.json")
		put(note, JSON.stringify({"programme": pid}))
		check(Copies.still_open(note) == (name == "OrbMeka.exe"), "%s at the number noted: %s" % [name, "the game is still open" if name == "OrbMeka.exe" else "not the game"])
		OS.kill(pid)
		await wait_for(func() -> bool: return not OS.is_process_running(pid), 5000)

# --- Deux programmes au même moment ---

func _start_other(what: String, home: String, at: float, said: String) -> int:
	return OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/bureau_apart_test.gd", "--", TOGETHER, what, home, "%f" % at, said])

# L'autre : à l'heure dite, il ouvre le bureau, ou écrit dans la note commune.
func _other_program(args: PackedStringArray) -> void:
	trial_name = args[2].trim_prefix(ProjectSettings.globalize_path(Essais.ROOT) + "/").get_slice("/", 0)
	trial = ProjectSettings.globalize_path(Essais.ROOT).path_join(trial_name)
	if args[1] == "bureau":
		_wait_until(float(args[3]))
		open_program(args[2])
	else:
		_write_keys(args[2], "autre", float(args[3]))
	put(args[4], JSON.stringify({"on": Instances.on(), "refused": Instances.refused}))
	await wait_for(func() -> bool: return FileAccess.file_exists(args[4] + ".fini"), 15000)
	forget()
	quit()

func _wait_until(at: float) -> void:
	while Time.get_unix_time_from_system() < at:
		OS.delay_msec(1)

var written := true

func _write_keys(home: String, name: String, at: float) -> void:
	forget()
	Desk.forced = name == "autre"
	Instances.common = home.path_join(Instances.TAIL)
	Instances.root = Instances.common.get_base_dir().path_join(Instances.FOLDER)
	_wait_until(at)
	for number in range(KEYS):
		Instances._keep({"%s%d" % [name, number]: number})
	# Les réglages du bureau, que le jeu montre aussi : ensemble de nouveau.
	_wait_until(at + 5.0)
	for number in range(KEYS):
		written = Options.write("%s%d" % [name, number], number) and written

func _check_together() -> void:
	for turn in range(3):
		var home := pc("t%d" % turn)
		var said := home.path_join("autre.json")
		var at := Time.get_unix_time_from_system() + 4.0
		var pid := _start_other("bureau", home, at, said)
		_wait_until(at)
		open_program(home)
		await wait_for(func() -> bool: return not Folders.read(said).is_empty())
		var other := Folders.read(said)
		check([Instances.on(), other.get("on")].count(true) == 1 and [Instances.refused, other.get("refused")].count(Instances.DESK_OPEN) == 1, "two desks in the same second: only one opens (%s)" % ("this one" if Instances.on() else "the other"))
		put(said + ".fini", "")
		await wait_for(func() -> bool: return not OS.is_process_running(pid))
	# Le jeu et le bureau écrivent la même note, sans relâche.
	var home := pc("note")
	var said := home.path_join("autre.json")
	DirAccess.make_dir_recursive_absolute(home.path_join(Instances.TAIL))
	var at := Time.get_unix_time_from_system() + 4.0
	var pid := _start_other("note", home, at, said)
	_write_keys(home, "jeu", at)
	await wait_for(func() -> bool: return not Folders.read(said).is_empty())
	put(said + ".fini", "")
	await wait_for(func() -> bool: return not OS.is_process_running(pid))
	var lost := range(KEYS).filter(func(number: int) -> bool: return not (kept().has("jeu%d" % number) and kept().has("autre%d" % number)))
	check(lost.is_empty(), "the game and the desk write the same note: nothing is lost (%d of %d)" % [lost.size(), KEYS])
	var options := Folders.read(Options._file())
	lost = range(KEYS).filter(func(number: int) -> bool: return not (options.has("jeu%d" % number) and options.has("autre%d" % number)))
	check(lost.is_empty() and written, "the settings of the desk too (%d of %d)" % [lost.size(), KEYS])
	check(not DirAccess.dir_exists_absolute(Instances._desk_place()), "and no folder is left for that")

# --- Et rien ne change pour le jeu ---

func _check_game() -> void:
	var home := pc("jeu")
	open_program(home, false)
	var mine := Instances.here
	check(mine.get_file() == "Mon jeu" and Instances.chosen == mine and Instances.opens_here() and appdata() == Instances.home_of(mine) and Instances.refused.is_empty(), "the game still goes into « Mon jeu »")
	check(Instances.version_of(mine) == current and kept().vue == current and Instances.index_of(mine) == "user://worlds.json", "in its own version, and noted")
	check(not DirAccess.dir_exists_absolute(Instances._desk_place()) and not DirAccess.dir_exists_absolute(Instances.bureau().path_join("moteur")), "no folder of the desk on a PC without it")
	install(Launcher.root, NEXT)
	forget()
	Essais._remove_folder(ProjectSettings.localize_path(mine))
	open_program(home, false, [Desk.SANDBOX, trial.path_join("absent"), Desk.GUARD, "3"])
	check(Instances.here == mine and Instances.version_of(mine) == current, "a new « Mon jeu » is in the game's own version, whatever is on the PC; the words of the desk mean nothing to it")
	# Ce que seul le bureau regarde.
	var other := Instances.create("", "Autre", current)
	var window := window_in(other)
	check(not Instances.busy(other) and Instances.set_version(other, NEXT) == other, "the checks of the desk are only for it")
	window = null
	Instances.choose("")
	check(Instances.here.is_empty() and Instances.index_of("") == "user://worlds.json" and appdata() == home, "back to the OrbMeka folder, as before")
