extends "res://tests/bureau_jouer_test.gd"
# 0.1.3.9 (#237) : le gardien d'OrbMeka Bureau (desk_guard.gd). Bureau fermé pendant une partie, il attend la fin sans rien charger ni écrire, finit le travail du launcher,
# rouvre le bureau s'il le faut, et s'arrête toujours. Coupé à chaque étape, le suivant finit : les mondes sont comparés fichier par fichier à ceux d'un retour jamais coupé.
# Chaque gardien est un vrai programme à part (ce test une deuxième fois) ; le « bureau » qu'il rouvre est un petit script de Windows qui note ses mots.
const Guard = preload("res://scripts/launcher/desk_guard.gd")
const Options = preload("res://scripts/launcher/desk_options.gd")
const Versions = preload("res://scripts/launcher/desk_versions.gd")
const Finish = preload("res://scripts/launcher/finish_first.gd")
const WorldTree = preload("res://scripts/world/world_tree.gd")
const PROBE := "ORBMEKA_ESSAI_SONDE"
var wanted := {}
# La même, « Mes mondes » ouvert ensuite ; et où elle est.
var wanted_opened := {}
var example := ""

func _name() -> String:
	return "desk guard"

func _as_other() -> bool:
	if not Desk.asked(Desk.GUARD):
		return super()
	_be_guard()
	return true

func _be_guard() -> void:
	Desk.forced = true
	Guard.program = OS.get_environment(PROBE)
	Guard.engine = []
	await Guard.run(self)
	quit()

func _checks() -> void:
	trial_name = "ga%d" % OS.get_process_id()
	Essais.effacer(trial.get_file())
	trial = ProjectSettings.globalize_path(Essais.ROOT).path_join(trial_name)
	Essais.dossier(trial_name)
	_check_names()
	make_pc(pc(BASE))
	_play_base()
	forget()
	await _check_wait()
	await _check_replaced()
	await _check_returns()
	await _check_player()
	await _check_others()
	await _check_old()
	await _check_ends()
	await _check_wrong()
	await _check_guard_cuts()

# --- Les noms écrits deux fois, et ce qu'il charge ---

func _check_names() -> void:
	check(Guard.DATA == Instances.TAIL and Guard.LINKS == "launcher/" + Instances.LINKS and Guard.OPEN_FILE == Folders.OPEN_FILE and Guard.DESK_SIGN == Instances.DESK_SIGN, "the same names as the instances")
	check(Guard.NOTES == [Page.MAIN_PLAYING_FILE, Page.PLAYING_FILE, Page.RETURN_FILE] and Guard.FINISHES == Finish.FINISHES and Guard.WAITS == Finish.WAITS, "the same notes as the launcher, the same signs as the desk that finishes")
	check(load("res://scripts/launcher/desk_door.gd").FINISHES == Finish.FINISHES, "and the door, which does not load all of it to know")
	var preloads := Array(text("res://scripts/launcher/desk_guard.gd").split("\n")).filter(func(line: String) -> bool: return line.contains("preload(")).map(func(line: String) -> String: return line.get_slice("\"", 1).get_file())
	check(preloads == ["desk.gd", "safe_files.gd"], "waiting, it has loaded nothing of the screen: " + str(preloads))
	check(not text("res://scripts/launcher/desk.gd").contains("preload(") and not text("res://scripts/launcher/safe_files.gd").contains("preload("), "nor have these two")

# --- Une partie dans une ancienne version du jeu, sa version changée depuis par un ancien launcher : des mondes à ranger, des réglages oubliés, un monde joué ---

func _play_base() -> void:
	var path := mine()
	Instances._note(path, {Instances.OLD_KEY: true})
	Instances.arrange_worlds(path, OLD)
	Instances._note(path, {"version": OLD})
	check(_moved(path) == 2, "two worlds have left their folders")
	var index := Instances.index_of(path)
	check(Copies.before_launch(index, OLD, Copies.at_risk(index, OLD)), "ready to play an old version: " + Copies.last_error)
	DirAccess.rename_absolute(launcher_of(path).path_join(Page.RETURN_FILE), launcher_of(path).path_join(Page.PLAYING_FILE))
	# Elle a enregistré « Vallée », et récrit sa liste sans ce qu'elle ne connaît pas.
	for each: Dictionary in Copies.entries(index, true):
		if each.item.name == "Vallée":
			put(each.folder.path_join("zones/zone_0_0_0.bin"), "joué ici")
	var list := Folders.read(index)
	for line: Dictionary in list.worlds:
		line.erase("created")
	Folders.write(index, list)
	Instances._note(path, {"version": current})

# Le PC, au moment où le jeu vient d'être lancé par un bureau. pid : le jeu. asks : la partie a changé un monde.
func playing(name: String, pid: int, asks := true) -> String:
	var path := from_base(name)
	var note := Folders.read(launcher_of(path).path_join(Page.PLAYING_FILE))
	note.programme = pid
	if not asks:
		note.mondes = {}
	Folders.write(launcher_of(path).path_join(Page.PLAYING_FILE), note)
	return path

func probe(name: String) -> String:
	var file := trial.path_join(name).path_join("sonde.cmd")
	put(file, "@echo(%%%s%%> \"%%~dp0joueur.txt\"\r\n@echo(%%* >> \"%%~dp0ouvert.txt\"\r\n" % Desk.ENTERED)
	return file

# La même, toute neuve, tenue 3 secondes par un autre programme : personne ne peut l'ouvrir.
func _held_probe(name: String) -> void:
	var file := trial.path_join(name).path_join("sonde.cmd")
	var fresh := file + ".neuve"
	put(fresh, text(file))
	OS.create_process("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", "$words = [IO.File]::ReadAllBytes('%s'); $new = [IO.File]::Open('%s', 'Create', 'Write', 'None'); $new.Write($words, 0, $words.Length); $new.Flush($true); [Threading.Thread]::Sleep(3000); $new.Close()" % [
		ProjectSettings.globalize_path(fresh), ProjectSettings.globalize_path(file)]])

# Combien de bureaux il a ouverts, et avec quels mots.
func desks(name: String) -> Array:
	var said := text(trial.path_join(name).path_join("ouvert.txt"))
	return [] if said == "(absent)" else Array(said.strip_edges().split("\n")).map(func(line: String) -> String: return line.strip_edges())

# Le bureau qu'il vient d'ouvrir : le gardien n'attend pas qu'il ait écrit ses mots.
func opened_desks(name: String) -> Array:
	await wait_for(func() -> bool: return not text(trial.path_join(name).path_join("ouvert.txt")) in ["", "(absent)"], 10000)
	return desks(name)

# Le bureau lance le gardien, puis se ferme.
func guard(name: String, pid: int) -> int:
	OS.set_environment(PROBE, probe(name))
	Guard.program = OS.get_executable_path()
	Guard.engine = ["--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/gardien_test.gd"]
	var made := Guard.start(pid)
	began.append(made)
	forget()
	return made

func ended(pid: int, most := 30000) -> bool:
	return await wait_for(func() -> bool: return not OS.is_process_running(pid), most)

func programs(name: String) -> String:
	return trial.path_join(name).path_join("Godot/app_userdata").path_join(Desk.PLACE)

func desk_sign(name: String, sign: String, number := 1) -> FileAccess:
	var file := programs(name).path_join("%s-%d.txt" % [sign, number])
	put(file, "")
	return FileAccess.open(file, FileAccess.READ)

# Le retour est fait comme par la page, jamais coupé.
func reference() -> Dictionary:
	if wanted.is_empty():
		var path := playing("exemple", 1)
		var before := everywhere(path)
		var seen := Page.read_return(Instances.index_of(path), func(_note: String) -> bool: return false)
		check(seen == {"open": false, "wrong": ""} and Instances.worlds_settled(path, current) and Instances._kept_file == null, "the shared work, as the page does it: " + str(seen))
		check(gap(everywhere(path), before).is_empty() and before.size() == WORLDS.size() and Copies.pending().size() == 1, "each world is whole, one choice waits")
		var line: Dictionary = Copies.entries(Instances.index_of(path), true).filter(func(each: Dictionary) -> bool: return each.item.name == "Vallée")[0].item
		check(line.has("created"), "what the old version had forgotten is back")
		wanted = shape(path)
		example = path
		forget()
	return wanted

# worlds_of, sans la date et l'heure des copies : deux retours pareils n'ont pas lieu à la même minute.
func shape(path: String) -> Dictionary:
	var dated := RegEx.create_from_string("/\\d{4}-\\d\\d-\\d\\d \\d\\dh\\d\\d( - version [\\d.]+)?(?: \\(\\d+\\))?")
	var result := {}
	var all := worlds_of(path)
	for name: String in all:
		var said: String = all[name]
		if name.get_file() == Copies.NOTE:
			var note := Folders.read(path.path_join(name))
			said = str([note.get("version"), note.get("raison"), note.get("empreinte")])
		elif name.trim_suffix(".tmp") == Folders.LIST:
			# Refaite après une coupure (il n'en restait que le .tmp), elle dit la même chose de chaque monde, parfois dans un autre ordre (0.1.3.10).
			var lines: Array = Folders.read(path.path_join(Folders.LIST)).get("worlds", []).map(func(line: Dictionary) -> String: return JSON.stringify(line, "", true))
			lines.sort()
			said = "\n".join(lines)
		# Coupé juste avant qu'il ne reprenne son nom : lu quand même (safe_files.gd : found).
		var place := dated.sub(name if all.has(name.trim_suffix(".tmp")) else name.trim_suffix(".tmp"), "/copie$1", true)
		result[place] = result.get(place, []) + [said]
		result[place].sort()
	return result

# Coupé juste après le dernier monde, il ne reste que des aides à refaire (la liste, l'endroit noté à côté des copies) : la première lecture de « Mes mondes » les refait
# (world_layout.gd : arrange). Tout est donc comparé après elle, des deux côtés.
func opened_shape(path: String) -> Dictionary:
	WorldTree.new(path.path_join(Folders.LIST))
	return shape(path)

func finished_once_opened(path: String) -> String:
	reference()
	if wanted_opened.is_empty():
		wanted_opened = opened_shape(example)
	return notes_left(path) + gap(opened_shape(path), wanted_opened)

func finished(path: String) -> String:
	return gap(shape(path), reference()) + notes_left(path)

func notes_left(path: String) -> String:
	var notes := Page.notes_in(launcher_of(path)).map(func(note: String) -> String: return note.get_file())
	return ("" if notes == [Page.RETURN_FILE] and not Folders.read(launcher_of(path).path_join(Page.RETURN_FILE)).has("lignes") else " note : " + str(notes))

# --- Attendre, puis finir ---

func _check_wait() -> void:
	reference()
	var game := start_game()
	var path := playing("attend", game)
	var window := window_in(path, game)
	var began_at := Time.get_ticks_msec()
	var pid := guard("attend", game)
	check(pid > 0, "the guard starts")
	await wait_for(func() -> bool: return Time.get_ticks_msec() - began_at > 2500)
	var before := tree_of(trial.path_join("attend"))
	await wait_for(func() -> bool: return Time.get_ticks_msec() - began_at > 6000)
	var now := tree_of(trial.path_join("attend"))
	for name: String in now.keys():
		if name.contains("/logs"):
			now.erase(name)
			before.erase(name)
	check(OS.is_process_running(pid) and gap(now, before).is_empty() and desks("attend").is_empty(), "while the game plays, it only waits: nothing is written" + gap(now, before))
	check(not has_sign(programs("attend"), Instances.DESK_SIGN) and not has_sign(programs("attend"), Finish.FINISHES), "and another desk can open meanwhile")
	window = null
	await stop(game)
	check(await ended(pid), "the game is closed: it ends by itself")
	check(finished(path).is_empty(), "the worlds are arranged and the note is read, exactly as the page does: " + finished(path))
	check(await opened_desks("attend") == ["-- --retour"], "a world was played there: the desk opens with its question: " + str(desks("attend")))
	check(not has_sign(programs("attend"), Instances.DESK_SIGN) and not has_sign(programs("attend"), Finish.FINISHES) and not has_sign(launcher_of(path), Folders.OPEN_FILE), "no sign is left")
	open_desk(trial.path_join("attend"))
	check(Instances.chosen == path and Copies.pending().size() == 1, "the desk that opens is on that instance, and the choice waits there")
	forget()

# Une version plus récente prend sa place pendant la partie : il ne peut plus lire ses scripts, c'est elle qui garde. Toute neuve, un autre programme (un antivirus) la tient encore 3 secondes.
func _check_replaced() -> void:
	var game := start_game()
	var path := playing("remplace", game)
	var window := window_in(path, game)
	var before := worlds_of(path)
	var began_at := Time.get_ticks_msec()
	var pid := guard("remplace", game)
	await wait_for(func() -> bool: return Time.get_ticks_msec() - began_at > 4000)
	check(OS.is_process_running(pid) and desks("remplace").is_empty(), "it waits")
	_held_probe("remplace")
	check(await ended(pid, 15000) and await opened_desks("remplace") == ["--headless -- %s %d" % [Desk.GUARD, game]], "its program is replaced while the game plays: the new one waits instead: " + str(desks("remplace")))
	check(OS.is_process_running(game) and gap(worlds_of(path), before).is_empty() and Page.notes_in(launcher_of(path)).size() == 1, "and nothing else has moved")
	window = null
	await stop(game)

# --- « Revenir à OrbMeka Bureau quand je quitte le jeu » ---

func _check_returns() -> void:
	for each: Array in [["oui", null, false, ["-- " + Versions.AFTER_GAME]], ["oui-choisi", true, false, ["-- " + Versions.AFTER_GAME]], ["non", false, false, []], ["non-question", false, true, ["-- --retour"]]]:
		var game := start_game()
		var path := playing(each[0], game, each[2])
		if each[1] != null:
			check(Options.write(Options.RETURNS, each[1]), "the setting is kept")
		var pid := guard(each[0], game)
		await stop(game)
		check(await ended(pid) and (desks(each[0]) if each[3].is_empty() else await opened_desks(each[0])) == each[3], "%s: %s" % [each[0], str(desks(each[0]))])
		check(gap(everywhere(path), everywhere(trial.path_join("exemple").path_join(path.trim_prefix(trial.path_join(each[0]) + "/")))).is_empty() and (each[2] or Page.notes_in(launcher_of(path)).is_empty()), "%s: the work is done all the same" % each[0])

# Le joueur dont le code était donné (#503) passe au bureau rouvert, sauf si le code doit être redemandé ; jamais sur le disque.
func _check_player() -> void:
	for asks: bool in [false, true]:
		var name := "joueur-" + ("redemande" if asks else "garde")
		var game := start_game()
		playing(name, game)
		check(Options.write(Options.ASKS, asks), "the setting is kept")
		OS.set_environment(Desk.ENTERED, "abc123")
		var pid := guard(name, game)
		OS.unset_environment(Desk.ENTERED)
		await stop(game)
		check(await ended(pid) and (await opened_desks(name)).size() == 1, "%s: the desk opens again" % name)
		check(text(trial.path_join(name).path_join("joueur.txt")).strip_edges() == ("" if asks else "abc123"), "%s: %s" % [name, "nobody is in" if asks else "the player is still in"])
		var home := trial.path_join(name).path_join("Godot")
		check(not tree_of(home).keys().any(func(file: String) -> bool: return FileAccess.file_exists(home.path_join(file)) and FileAccess.get_file_as_bytes(home.path_join(file)).get_string_from_ascii().contains("abc123")), "and it is written nowhere")

# --- Un autre bureau, une autre fenêtre du jeu ---

func _check_others() -> void:
	# Un bureau ouvert : il a tout à faire lui-même.
	var game := start_game()
	var path := playing("deja", game)
	var before := worlds_of(path)
	var pid := guard("deja", game)
	var desk := desk_sign("deja", Instances.DESK_SIGN)
	await stop(game)
	check(await ended(pid) and desks("deja").is_empty() and gap(worlds_of(path), before).is_empty() and Page.notes_in(launcher_of(path)).size() == 1, "a desk is already open: the work is left to it, no second one")
	desk = null
	# Il se ferme, et finit d'abord autre chose, fenêtre réduite.
	game = start_game()
	path = playing("finit", game)
	pid = guard("finit", game)
	desk = desk_sign("finit", Instances.DESK_SIGN)
	var finishing := desk_sign("finit", Finish.FINISHES)
	await stop(game)
	check(not await ended(pid, 9000) and desks("finit").is_empty(), "a desk that is closing finishes its own work: waited for")
	finishing = null
	desk = null
	check(await ended(pid) and finished(path).is_empty() and await opened_desks("finit") == ["-- --retour"], "then it is the guard's turn: " + finished(path))
	# Le joueur en ouvre un pendant le travail du gardien : il attend déjà.
	game = start_game()
	path = playing("attendu", game)
	pid = guard("attendu", game)
	var waiting := desk_sign("attendu", Finish.WAITS)
	await stop(game)
	check(await ended(pid) and finished(path).is_empty() and desks("attendu").is_empty(), "a desk waits for it: the work is done, and never two desks")
	waiting = null
	# Le jeu rouvert d'un double-clic juste après : il relit la note lui-même.
	game = start_game()
	path = playing("rouvert", game)
	before = worlds_of(path)
	var window := window_in(path, game)
	var other := window_in(path, 5151)
	pid = guard("rouvert", game)
	window = null
	await stop(game)
	check(await ended(pid) and desks("rouvert").is_empty() and gap(worlds_of(path), before).is_empty(), "the game is open there in another window: nothing is touched, no desk over it")
	other = null

# --- Les anciennes versions du jeu : sans signe, et dans le dossier OrbMeka ---

func _check_old() -> void:
	var game := start_game()
	var path := playing("ancienne", game)
	var pid := guard("ancienne", game)
	await wait_for(func() -> bool: return false, 7000)
	check(OS.is_process_running(pid) and Page.notes_in(launcher_of(path)).size() == 1, "no sign: Windows says that it still plays")
	await stop(game)
	check(await ended(pid, 40000) and finished(path).is_empty() and await opened_desks("ancienne") == ["-- --retour"], "then the same work: " + finished(path))
	# Son launcher à elle a ouvert une autre version du jeu avant de se fermer.
	game = start_game()
	var next := start_game()
	path = playing("autre-version", next)
	put(launcher_of(path).path_join(Folders.OPEN_FILE + "-%d.txt" % game), "")
	var window := window_in(path, next)
	pid = guard("autre-version", game)
	await stop(game)
	check(not await ended(pid, 6000) and desks("autre-version").is_empty(), "it had opened another version of the game before closing: that one is waited for")
	window = null
	await stop(next)
	check(await ended(pid) and finished(path).is_empty(), "then the work: " + finished(path))
	# Dans le dossier OrbMeka, que le bureau ne choisit jamais tout seul.
	game = start_game()
	from_base("principal")
	Instances.choose("")
	var index := Instances.index_of("")
	Copies.before_launch(index, OLD, Copies.at_risk(index, OLD))
	Copies.note_process(game)
	DirAccess.rename_absolute(Copies.return_path(), Copies.return_path().get_base_dir().path_join(Page.MAIN_PLAYING_FILE))
	for each: Dictionary in Copies.entries(index, true):
		if each.item.name == "Lac":
			put(each.folder.path_join("zones/zone_0_0_0.bin"), "joué ici")
	Instances.choose(mine())
	pid = guard("principal", game)
	await stop(game)
	check(await ended(pid) and await opened_desks("principal") == ["-- --retour anciennes"], "played with the old worlds: the desk is told where the question is: " + str(desks("principal")))
	open_desk(trial.path_join("principal"), [Desk.BACK, Guard.OLD_GAMES])
	Guard.lead()
	check(Instances.chosen.is_empty() and Copies.pending().size() == 1, "and it goes there")
	open_desk(trial.path_join("principal"), [Desk.BACK])
	Guard.lead()
	check(not Instances.chosen.is_empty(), "without that word, the desk never opens there")
	forget()

# --- Jamais un gardien oublié ---

func _check_ends() -> void:
	# Planté : son signe est resté.
	var game := start_game()
	var path := playing("plante", game)
	put(launcher_of(path).path_join("%s-%d.txt" % [Folders.OPEN_FILE, game]), "")
	await stop(game)
	var pid := guard("plante", game)
	check(await ended(pid) and finished(path).is_empty() and not has_sign(launcher_of(path), Folders.OPEN_FILE), "the game has crashed, its sign stayed: the work is done, the sign goes: " + finished(path))
	# Windows a redonné son numéro à un programme qui n'est pas le jeu, ou au bureau.
	for name: String in ["Autre.exe", "OrbMeka-Bureau.exe"]:
		game = start_game(name)
		path = playing("numero-" + name.get_basename(), game)
		pid = guard("numero-" + name.get_basename(), game)
		check(await ended(pid) and finished(path).is_empty() and OS.is_process_running(game), "its number belongs to %s now: not waited for: %s" % [name, finished(path)])
		await stop(game)
	# Rien à garder.
	for number: int in [999999, 0]:
		path = playing("rien%d" % number, 1234)
		var before := tree_of(path)
		pid = guard("rien%d" % number, number)
		check(await ended(pid, 10000) and desks("rien%d" % number).is_empty() and gap(tree_of(path), before).is_empty(), "a number that says nothing (%d): it ends at once, nothing changes" % number)
	# Une version plus récente du bureau a rangé ses dossiers autrement.
	game = start_game()
	path = playing("recent", game)
	Folders.write(Instances.bureau().path_join(Instances.BUREAU_NOTE), {Instances.BUREAU_KEY: 99, Instances.READABLE: 99})
	var kept := worlds_of(path)
	pid = guard("recent", game)
	await stop(game)
	check(await ended(pid) and desks("recent").is_empty() and gap(worlds_of(path), kept).is_empty() and Page.notes_in(launcher_of(path)).size() == 1, "folders arranged by a newer desk: nothing is touched, the note waits")

# --- Un échec ne se cache pas ---

func _check_wrong() -> void:
	var game := start_game()
	var path := playing("rate", game, false)
	Options.write(Options.RETURNS, false)
	var stuck := FileAccess.open(path.path_join("mondes-versions/Montagne/joueur.json"), FileAccess.READ)
	var worlds := everywhere(path)
	var pid := guard("rate", game)
	await stop(game)
	check(await ended(pid, 60000) and stuck != null and await opened_desks("rate") == ["-- --retour"], "a world cannot be moved: the desk opens to say it, even with « Non »: " + str(desks("rate")))
	check(gap(everywhere(path), worlds).is_empty() and Page.notes_in(launcher_of(path)).size() == 1, "nothing is lost, the note waits")
	stuck = null
	open_desk(trial.path_join("rate"))
	var seen := Page.read_return(Instances.index_of(path), func(_note: String) -> bool: return false)
	check(seen.wrong.is_empty() and Page.notes_in(launcher_of(path)).is_empty() and gap(everywhere(path), worlds).is_empty(), "and the desk finishes it")
	forget()

# --- Coupé à chaque étape ---

func _check_guard_cuts() -> void:
	var steps := {
		"it waits": func(path: String, _place: String) -> bool: return Time.get_ticks_msec() - _cut_from > 1500 and not path.is_empty(),
		"it says that it finishes": func(_path: String, place: String) -> bool: return has_sign(place, Finish.FINISHES),
		"it takes the desk's place": func(_path: String, place: String) -> bool: return has_sign(place, Instances.DESK_SIGN),
		"it holds the instance": func(path: String, _place: String) -> bool: return has_sign(launcher_of(path), Folders.OPEN_FILE),
		"it arranges the worlds": func(path: String, _place: String) -> bool: return has_sign(launcher_of(path), Folders.TURN_FILE),
		"a first world has moved": func(path: String, _place: String) -> bool: return _moved(path) < 2,
		"the last one has moved": func(path: String, _place: String) -> bool: return _moved(path) == 0,
		"the note has its name back": func(path: String, _place: String) -> bool: return FileAccess.file_exists(launcher_of(path).path_join(Page.RETURN_FILE)),
		# Écrite en entier, à sa place (0.1.3.10). Coupé entre l'ancienne et la nouvelle (un instant), il ne reste que son .tmp, qui ne compte exprès jamais (world_copies.gd :
		# _read_note) : les mondes sont entiers, seule la question au joueur manque. L'essai tombait parfois là.
		"the note is read": func(path: String, _place: String) -> bool: return not FileAccess.file_exists(launcher_of(path).path_join(Page.PLAYING_FILE)) and _is_read(text(launcher_of(path).path_join(Page.RETURN_FILE))),
	}
	for step: String in steps:
		var name := "garde%d" % steps.keys().find(step)
		var game := start_game()
		var path := playing(name, game)
		var before := everywhere(path)
		var pid := guard(name, game)
		_cut_from = Time.get_ticks_msec()
		if step != "it waits":
			await stop(game)
		var reached := moment(func() -> bool: return steps[step].call(path, programs(name)), pid)
		await cut(pid, trial.path_join(name))
		await stop(game)
		check(reached and gap(everywhere(path), before).is_empty(), "cut when %s: every world is somewhere, whole%s" % [step, gap(everywhere(path), before)])
		# Le prochain bureau, comme s'il venait d'être ouvert par le joueur.
		open_desk(trial.path_join(name))
		check(Instances.refused.is_empty() and Instances.chosen == path, "cut when %s: the next desk opens" % step)
		make_page()
		page.open()
		await idle()
		var left := finished_once_opened(path)
		check(left.is_empty() and page.worlds.visible and page.wrong.is_empty(), "cut when %s: the next desk finishes, exactly as if nothing had been cut, and asks: %s" % [step, left + page.wrong])
		close_page()
		forget()

var _cut_from := 0

# Entière : pendant qu'elle est remplacée, elle est un instant absente ou vide.
func _is_read(note: String) -> bool:
	return note.begins_with("{") and note.strip_edges().ends_with("}") and not note.contains("lignes")
