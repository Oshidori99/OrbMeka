extends SceneTree
# 0.1.3.11 (#496, demande de l'utilisateur) : n'importe quel OrbMeka-Bureau.exe ouvre la version la plus récente de ce PC, sans rien demander (ou la dernière utilisée). De
# vrais départs : des copies de Godot jouent les programmes, chacune passe par la vraie porte (desk_door.gd), se range, puis attend. À la place de l'écran, elle note qui
# elle est. Les 0.1 et 0.2 publiées passent par leur vrai code, repris dans Git (absent : seulement le code d'ici). Windows seulement.
# Quand une version ne s'ouvre pas : bureau_porte_ratee_test.gd.
const Versions = preload("res://scripts/launcher/desk_versions.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Essais = preload("res://tools/essais.gd")
# {version d'OrbMeka Bureau: la version du jeu avec laquelle elle est sortie}.
const PUBLISHED := {"0.1": "v0.1.3.9", "0.2": "v0.1.3.10"}
const PROGRAM := """extends SceneTree
const Desk = preload("res://scripts/launcher/desk.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
var door: Node
var box := "%s"

func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	var exe := OS.get_executable_path().replace("\\\\", "/")
	var version := exe.get_base_dir().get_file()
	if version == "programme":
		version = str(JSON.parse_string(FileAccess.get_file_as_string(exe.get_base_dir().path_join("place.json"))).version)
	var old := box.path_join("code").path_join(version)
	var usual := "res://scripts/launcher"
	var from := old if FileAccess.file_exists(old.path_join("desk_door.gd")) else usual
	Desk.forced = true
	var versions: GDScript = load(from.path_join("desk_versions.gd"))
	versions.mine = version
	# Une autre lettre : ce n'est plus « le programme de Godot », il peut se ranger.
	versions.program_path = exe[0].to_lower() + exe.substr(1) if exe[0] != exe[0].to_lower() else exe[0].to_upper() + exe.substr(1)
	versions.engine = ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", box.path_join("programme.gd")]
	if FileAccess.file_exists(box.path_join("rate-" + version)):
		quit()
		return
	door = Node.new()
	door.set_script(load(box.path_join("porte-ancienne-%%s.gd" %% version if from == old else "porte.gd")))
	door.box = box
	door.end = func() -> void: quit()
	root.add_child(door)
"""
# La porte, sans l'écran : elle note, se range, et reste ouverte jusqu'à « fermer ».
const DOOR := """extends "%s"
var box := ""

func say(what: String, news := "") -> void:
	var path := box.path_join("dit/%%s-%%d.json" %% [what, OS.get_process_id()])
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	file.store_string(JSON.stringify({"what": what, "pid": OS.get_process_id(), "version": load(VERSIONS).mine, "news": news, "words": OS.get_cmdline_user_args(), "from": OS.get_executable_path().replace("\\\\", "/")}))
	file.close()
	DirAccess.rename_absolute(path + ".tmp", path)

func _open() -> void:
	var versions: GDScript = load(VERSIONS)
	var news: String = versions.news
	if FileAccess.file_exists(box.path_join("tombe-" + versions.mine)):
		end.call()
		return
	var why: String = versions.settle()
	say("ouvert", news + why)
	while not FileAccess.file_exists(box.path_join("fermer")):
		await get_tree().create_timer(0.05).timeout
	load(INSTANCES).leave_desk()
	end.call()

func _refuse(why: String) -> void:
	say("refus", why)
	end.call()

func _build() -> void:
	super()
	if questions != null and questions.has_signal("visibility_changed"):
		_answer.call_deferred()

# Une question (la 0.1 et la 0.2 en posent une) : le premier bouton.
func _answer() -> void:
	if questions != null and questions.visible and questions.buttons.get_child_count() > 1:
		say("question")
		questions.buttons.get_child(0).pressed.emit()
"""

var checks := 0
var failures := 0
var trial := ""
var home := ""
var olds := false
var began := []

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func write(path: String, words: String) -> void:
	assert(Essais.dedans(path, trial))
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(words)
	file.close()

func erase(path: String) -> void:
	assert(Essais.dedans(path, trial))
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)

func note(name: String) -> String:
	var kept: Variant = JSON.parse_string(FileAccess.get_file_as_string(home.path_join(name))) if FileAccess.file_exists(home.path_join(name)) else null
	return str(kept.get("version", "")) if kept is Dictionary else ""

# Une copie de Godot. Une seule vraie : les autres sont le même fichier sous un autre nom (elles ne prennent pas de place), jamais le Godot du PC.
func copy(path: String) -> void:
	assert(Essais.dedans(path, trial))
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	erase(path)
	var whole := trial.path_join("godot.exe")
	if not FileAccess.file_exists(whole):
		DirAccess.copy_absolute(OS.get_executable_path(), whole)
	OS.execute("cmd", ["/c", "mklink", "/H", path.replace("/", "\\"), whole.replace("/", "\\")])
	assert(FileAccess.file_exists(path))

func download(version: String) -> String:
	var path := trial.path_join("Telechargements").path_join(version).path_join(Desk.PROGRAM)
	if not FileAccess.file_exists(path):
		copy(path)
	return path

# Ces versions-là sur le PC, et celle de la place fixe.
func pc(versions: Array, placed: String, last := false) -> void:
	assert(Essais.dedans(home, trial))
	for path: String in ["Roaming", "dit"]:
		Essais._remove_folder(Essais.ROOT.path_join(trial.get_file()).path_join(path))
	DirAccess.make_dir_recursive_absolute(trial.path_join("Roaming/Godot/app_userdata/OrbMeka"))
	for file: String in DirAccess.get_files_at(trial):
		if file.begins_with("rate-") or file.begins_with("tombe-"):
			erase(trial.path_join(file))
	for version: String in versions:
		copy(home.path_join("versions").path_join(version).path_join(Desk.PROGRAM))
	if not placed.is_empty():
		copy(place())
		write(home.path_join("place.json"), JSON.stringify({"version": placed}))
	if last:
		write(home.get_base_dir().path_join("parametres/bureau.json"), JSON.stringify({Versions.OPENING: Versions.OPEN_LAST, "autre": 3}))

func place() -> String:
	return home.path_join(Desk.PROGRAM)

func program(version: String) -> String:
	return home.path_join("versions").path_join(version).path_join(Desk.PROGRAM)

func start(path: String, words := []) -> void:
	began.append(OS.create_process(path, PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", trial.path_join("programme.gd"), "--"] + words)))

func said() -> Array:
	var result := []
	var files := Array(DirAccess.get_files_at(trial.path_join("dit"))).filter(func(name: String) -> bool: return name.ends_with(".json"))
	for name: String in files:
		result.append(JSON.parse_string(FileAccess.get_file_as_string(trial.path_join("dit").path_join(name))))
	return result

func of(what: String) -> Array:
	return said().filter(func(each: Dictionary) -> bool: return each.what == what)

func alive() -> Array:
	return began.filter(func(pid: int) -> bool: return OS.is_process_running(pid))

# Double-clic(s) sur ces programmes : ce qui s'ouvre, une fois tout calme ; puis tout se ferme. Rend « version », puis « version : phrase » s'il y en a une ; « + » entre deux.
func opens(paths: Array, words := [], more := 0) -> String:
	erase(trial.path_join("fermer"))
	Essais._remove_folder(Essais.ROOT.path_join(trial.get_file()).path_join("dit"))
	DirAccess.make_dir_recursive_absolute(trial.path_join("dit"))
	for path: String in paths:
		start(path, words)
	var until := Time.get_ticks_msec() + 40000
	while Time.get_ticks_msec() < until and (of("ouvert").is_empty() or of("ouvert").size() + of("refus").size() < 1 + more):
		await create_timer(0.05).timeout
	# Une deuxième fenêtre, une boucle : elles auraient le temps de venir.
	await create_timer(0.4).timeout
	began.append_array(said().map(func(each: Dictionary) -> int: return int(each.pid)))
	var result := " + ".join(of("ouvert").map(func(each: Dictionary) -> String: return each.version + ("" if each.news.is_empty() else " : " + each.news)))
	write(trial.path_join("fermer"), "")
	while Time.get_ticks_msec() < until + 20000 and (not alive().is_empty() or Versions.Files.held(home, Instances.DESK_SIGN)):
		await create_timer(0.05).timeout
	check(alive().is_empty() and not Versions.Files.held(home, Versions.PASSES), "  everything is closed")
	began.clear()
	return result

func _run() -> void:
	if not OS.has_feature("windows"):
		print("RESULT: 0 door checks, 0 failures")
		quit()
		return
	var name := "bureau-porte-test-%d" % OS.get_process_id()
	trial = ProjectSettings.globalize_path(Essais.dossier(name))
	home = trial.path_join("Roaming/Godot/app_userdata").path_join(Desk.PLACE)
	var real := OS.get_environment("APPDATA")
	OS.set_environment("APPDATA", trial.path_join("Roaming").replace("/", "\\"))
	write(trial.path_join("programme.gd"), PROGRAM % trial)
	write(trial.path_join("porte.gd"), DOOR % "res://scripts/launcher/desk_door.gd")
	_take_old_code()
	await _checks()
	OS.set_environment("APPDATA", real)
	# Le dernier programme arrêté tient encore un instant son journal.
	for time in range(20):
		Essais.effacer(name)
		if not DirAccess.dir_exists_absolute(trial):
			break
		await create_timer(0.2).timeout
	check(not DirAccess.dir_exists_absolute(trial), "nothing left behind by the test")
	print("RESULT: %d door checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _checks() -> void:
	await _check_newest()
	await _check_choice()

# Le vrai code publié, tel quel : seulement l'adresse de ses propres fichiers change.
func _take_old_code() -> void:
	olds = true
	for version: String in PUBLISHED:
		for file: String in ["desk_door.gd", "desk_versions.gd"]:
			var out := []
			if OS.execute("git", ["-C", ProjectSettings.globalize_path("res://"), "show", "%s:scripts/launcher/%s" % [PUBLISHED[version], file]], out) != 0:
				olds = false
				print("  no old code here (%s): skipped" % PUBLISHED[version])
				return
			var folder := trial.path_join("code").path_join(version)
			write(folder.path_join(file), out[0].replace("\r\n", "\n").replace("res://scripts/launcher/desk_versions.gd", folder.path_join("desk_versions.gd")))
		write(trial.path_join("porte-ancienne-%s.gd" % version), DOOR % trial.path_join("code").path_join(version).path_join("desk_door.gd"))

func _check_newest() -> void:
	pc([], "")
	check(await opens([download("0.3")]) == "0.3" and note("place.json") == "0.3" and FileAccess.file_exists(program("0.3")), "a new PC: it opens, and settles")
	pc(["0.3", "0.4"], "0.4")
	for each: String in [place(), download("0.3"), program("0.3"), download("0.4")]:
		check(await opens([each]) == "0.4", "the newest, without a question: " + each.trim_prefix(trial))
	check(await opens([download("0.3")], [Desk.REPAIR]) == "0.4" and of("ouvert")[0].words == [Desk.REPAIR], "with its words")
	check(await opens([download("0.3"), download("0.3")], [], 1) == "0.4" and of("refus").size() == 1 and of("refus")[0].news == Instances.DESK_OPEN, "two double-clicks at once: only one opens")
	pc(["0.3"], "0.3")
	check(await opens([download("0.5")]) == "0.5" and note("place.json") == "0.5", "newer than everything here: it opens itself, and settles")
	check(await opens([place()]) == "0.5", "then it is the newest")

func _check_choice() -> void:
	# Comme la page « Versions d'OrbMeka Bureau » : le choix, puis celle-là s'ouvre, puis ses parties.
	for last: bool in [false, true]:
		# La porte de la 0.1 et celle de la 0.2 sont la même : une pour chaque réglage.
		for old: String in ["0.2" if last else "0.1", "0.3"]:
			if not olds and PUBLISHED.has(old):
				continue
			var named := "%s, %s" % [old, "the last one used" if last else "the newest"]
			pc([old, "0.4"], "0.4", last)
			write(home.path_join("choix.json"), JSON.stringify({"version": old}))
			# Son gardien rouvre le programme d'où l'on a joué ; il n'a de mot que s'il y a une question, avant la 0.3.
			check(await opens([program(old)], [Desk.BACK]) == old and await opens([program(old)], [] if PUBLISHED.has(old) else [Versions.AFTER_GAME]) == old and note("choix.json") == old, named + ": it comes back after its games")
			check(await opens([place()], [Desk.BACK]) == old, named + ": from the fixed place too")
			check(await opens([place()]) == (old if last else "0.4") and note("choix.json") == (old if last else ""), named + ": at the next start")
			if last:
				check(await opens([download("0.3")]) == old and await opens([place()], [Desk.NEWEST]) == "0.4" and note("choix.json") == "" and await opens([download("0.3")]) == "0.4", named + ": from any file, until the newest is wanted")
			check(note("place.json") == "0.4", named + ": the fixed place never goes back")
