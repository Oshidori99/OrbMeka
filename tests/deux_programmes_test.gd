extends "res://tests/bureau_jouer_test.gd"
# 0.1.3.9 (#237) : le jeu et OrbMeka Bureau, ouverts au même moment sur la même instance. Un travail du bureau sur ses mondes garde le jeu dehors jusqu'à la fin, ce qui a
# été regardé avant une question est regardé à nouveau après, le jeu lancé n'entre pas à côté d'un autre jeu, et le lien d'une instance où l'on joue n'est jamais coupé.
# Le « jeu » qui veut entrer est un vrai deuxième programme (ce test une deuxième fois).
const GAME_OPENS := "--le-jeu-s-ouvre"

# Les copies de sécurité, arrêtées au bon moment : before est appelé avant chaque travail, dans son fil.
class Slow extends "res://scripts/world/world_copies.gd":
	static var before := Callable()
	static var many := false

	static func choose(index_path: String, id: String, go_back: bool) -> bool:
		before.call("choose")
		return Copies.choose(index_path, id, go_back)

	static func after_return(index_path: String) -> Array:
		before.call("after_return")
		return Copies.after_return(index_path)

	static func at_risk(index_path: String, version: String) -> Array:
		before.call("at_risk")
		return Copies.at_risk(index_path, version)

	# De quoi poser la question des copies.
	static func crowded(risk: Array) -> Array:
		return [{"name": "Lac", "count": 9, "size": 1}] if many else Copies.crowded(risk)

func _name() -> String:
	return "two programs"

func _as_other() -> bool:
	var args := OS.get_cmdline_user_args()
	if not GAME_OPENS in args:
		return false
	trial_name = args[1].trim_prefix(ProjectSettings.globalize_path(Essais.ROOT) + "/").get_slice("/", 0)
	trial = ProjectSettings.globalize_path(Essais.ROOT).path_join(trial_name)
	_be_game(args[1])
	return true

# D'un double-clic, au signal : où il entre, ou pourquoi il n'entre pas.
func _be_game(home: String) -> void:
	Desk.forced = false
	OS.set_environment("APPDATA", home.replace("/", "\\"))
	put(home.path_join("pret"), "")
	await wait_for(func() -> bool: return FileAccess.file_exists(home.path_join("go")), 60000)
	Instances.begin()
	put(home.path_join("dit.tmp"), JSON.stringify({"here": Instances.here, "news": Instances.news}))
	DirAccess.rename_absolute(home.path_join("dit.tmp"), home.path_join("dit"))
	await wait_for(func() -> bool: return FileAccess.file_exists(home.path_join("fini")), 60000)
	Instances._stay_in("")
	quit()

func _checks() -> void:
	trial_name = "dp%d" % OS.get_process_id()
	Essais.effacer(trial.get_file())
	trial = ProjectSettings.globalize_path(Essais.ROOT).path_join(trial_name)
	Essais.dossier(trial_name)
	make_pc(pc(BASE))
	forget()
	await _check_choice()
	await _check_late_answer()
	_check_launched()
	_check_links()
	await _check_look()
	Slow.before = Callable()

func my_sign(path: String) -> bool:
	return FileAccess.file_exists(launcher_of(path).path_join("%s-%d.txt" % [Folders.OPEN_FILE, OS.get_process_id()]))

# Un antivirus : ce fichier ne se lit plus. Le numéro du programme qui le tient.
func hold(file: String) -> int:
	var sign := ProjectSettings.globalize_path(trial.path_join("tenu.txt"))
	DirAccess.remove_absolute(sign)
	var pid := OS.create_process("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", "$held = [IO.File]::Open('%s', 'Open', 'Read', 'Delete'); [IO.File]::WriteAllText('%s', 'oui'); [Threading.Thread]::Sleep(30000)" % [
		ProjectSettings.globalize_path(file).replace("/", "\\").replace("'", "''"), sign.replace("'", "''")]])
	var start := Time.get_ticks_msec()
	while not FileAccess.file_exists(sign) and Time.get_ticks_msec() - start < 20000:
		OS.delay_msec(10)
	check(FileAccess.open(file, FileAccess.READ) == null, "held by another program: " + file.get_file())
	return pid

func world_named(path: String, name: String) -> Dictionary:
	for each: Dictionary in Copies.entries(Instances.index_of(path), true):
		if each.item.name == name:
			return each
	return {}

# --- « Revenir à avant », pendant que le jeu s'ouvre ---

func _check_choice() -> void:
	var path := from_base("choix")
	var home := trial.path_join("choix")
	# Le jeu est déjà venu sur ce PC : il s'ouvre dans l'instance choisie, pas dans « Mon jeu ».
	Instances._keep({"vue": current})
	make_page()
	var world := world_named(path, "Lac")
	var before := Copies._played_print(Copies._lines(world.folder))
	var name := Copies.make(world.folder, world.item, "essai")
	put(world.folder.path_join("joueur.json"), "{\"a\": \"joué ailleurs\"}")
	var choice := {"choix": [{"id": world.item.id, "copie": name, "version": OLD}]}
	Folders.write(Copies.return_path(), choice)
	start_other([GAME_OPENS, home])
	await wait_for(func() -> bool: return FileAccess.file_exists(home.path_join("pret")), 40000)
	# Le monde est en train de revenir : le jeu s'ouvre, et n'attend rien.
	page._copies = Slow
	Slow.before = func(_what: String) -> void:
		put(home.path_join("go"), "")
		var start := Time.get_ticks_msec()
		while not FileAccess.file_exists(home.path_join("dit")) and Time.get_ticks_msec() - start < 30000:
			OS.delay_msec(5)
	page.choose_world(world.item.id, true)
	check(my_sign(path), "a world goes back to a copy: the desk holds the instance")
	await idle()
	var said := Folders.read(home.path_join("dit"))
	check(said.get("here") == "" and str(said.get("news")).contains("autre fenêtre"), "the game opened at that moment stays outside, and says why: " + str(said))
	check(contents(path)[world.item.id] == before and Copies.count(world.folder) == 2 and page.wrong.is_empty(), "the world is back, whole, and what had been played is a copy")
	check(not my_sign(path) and not Instances.held(path), "done: the place is free")
	put(home.path_join("fini"), "")
	await stop(began[-1])
	# Raté : la place est rendue aussi.
	Folders.write(Copies.return_path(), choice)
	Slow.before = func(_what: String) -> void: Folders.write(Copies.return_path(), {"choix": [{"id": world.item.id, "copie": "plus là", "version": OLD}]})
	page.choose_world(world.item.id, true)
	await idle()
	check(not page.wrong.is_empty() and not my_sign(path), "it fails: said, and the place is free too: " + page.wrong)
	close_page()

# --- Une question reste à l'écran, et le jeu s'ouvre entre-temps dans sa version ---

func _check_late_answer() -> void:
	var path := from_base("tard")
	install(path, OLD)
	Instances._note(path, {Instances.OLD_KEY: true})
	make_page()
	var worlds := contents(path)
	page.change_version(path, OLD)
	await idle()
	await wait_for(func() -> bool: return page.thread == null and not page.moving)
	check(Instances.version_of(path) == OLD and Instances.worlds_settled(path, OLD), "in an old version, its worlds are in the lists")
	var data := Instances.index_of(path).get_base_dir()
	var arranger: GDScript = load("res://scripts/world/world_layout.gd")
	# Rangés à l'instant par ce programme, puis autrement par un autre.
	Instances.arrange_worlds(path, OLD)
	arranger.arrange(data, current)
	check(not Instances.worlds_settled(path, OLD), "another program put them back in folders")
	check(Instances.reserve() and Instances._ready_for(path, OLD) and Instances.worlds_settled(path, OLD), "the place taken, nothing remembered counts: they are arranged again")
	Instances.let_go()
	# Le même, avec la vraie question.
	var ready := []
	page.run_version = func(version: String) -> int:
		launched.append(version)
		ready.append([Instances._ready_for(path, version), Instances.worlds_settled(path, version), Instances.version_of(path)])
		return start_game()
	page._copies = Slow
	Slow.before = func(_what: String) -> void: pass
	Slow.many = true
	page.play_version(OLD)
	await idle()
	check(page.worlds.visible and launched.is_empty(), "too many copies: asked before playing")
	arranger.arrange(data, current)
	Instances._note(path, {"version": current})
	check(answer("Tout garder et jouer") and launched.is_empty() and not my_sign(path), "answered late, the instance is in another version now: not launched like that")
	check(answer("Jouer à la " + OLD), "the whole way again, with its question: " + words_of())
	await wait_for(func() -> bool: return page.thread == null and not page.moving and page.worlds.visible)
	answer("Tout garder et jouer")
	await wait_for(func() -> bool: return page.child != -1, 15000)
	check(ready == [[true, true, OLD]] and contents(path) == worlds, "then it is launched, on its worlds arranged for it, all there: " + str(ready))
	Slow.many = false
	await stop(page.child)
	await wait_for(func() -> bool: return page.child == -1)
	await idle()
	close_page()

# --- Le jeu lancé arrive après la minute, un autre jeu est entré ---

func open_launched(path: String, home: String, launcher: String) -> void:
	forget()
	Desk.forced = false
	var common := home.path_join(Instances.TAIL)
	Instances.common = common
	Instances.root = common.get_base_dir().path_join(Instances.FOLDER)
	OS.set_environment("APPDATA", Instances.home_of(path).replace("/", "\\"))
	Instances.common = ""
	OS.set_environment(Instances.GIVEN_COMMON, common)
	OS.set_environment(Instances.GIVEN_INSTANCE, path)
	if not launcher.is_empty():
		OS.set_environment("ORBMEKA_LANCEUR", launcher)
	Instances.begin()

func _check_launched() -> void:
	var path := from_base("lent")
	var home := trial.path_join("lent")
	var note := launcher_of(path).path_join(Page.PLAYING_FILE)
	put(note, JSON.stringify({"programme": 4242, "version": current, "lignes": {"a": {"id": "a"}}, "mondes": {}}))
	var kept := text(note)
	# [les fenêtres déjà là, ce que dit celui qui l'a lancé, il entre]
	for each: Array in [[[77], "77 " + current, true], [[], "77 " + current, true], [[78], "77 " + current, false], [[77, 78], "77 " + current, false],
			[[78], "77 " + OLD, true], [[78], "", true], [[78, 79], "", false], [[78], "n'importe quoi", true]]:
		var windows: Array = each[0].map(func(number: int) -> FileAccess: return window_in(path, number))
		open_launched(path, home, each[1])
		check((Instances.here == path) == each[2] and (each[2] or (Instances.chosen == path and Instances.news.contains("autre fenêtre"))), "launched by « %s », with %s there: %s" % [each[1], each[0], "straight into it" if each[2] else "it stays outside, and says it"])
		check(OS.get_environment("ORBMEKA_LANCEUR").is_empty() and text(note) == kept, "that word goes no further, and the note of the game waits as it was")
		windows.clear()
		forget()
	Desk.forced = true

# --- Le lien d'une instance où l'on joue ---

func _check_links() -> void:
	var path := from_base("lien")
	var other := Instances.create("", "Partie ailleurs", current, Instances.FRESH)
	var link := Instances.address(path)
	var gone := Instances.address(other)
	# Un antivirus tient sa fiche à l'instant où elle s'enregistre : pour les autres programmes, elle n'est pas là.
	var note := path.path_join(Instances.NOTE)
	var words := text(note)
	put(note, "")
	DirAccess.remove_absolute(note)
	DirAccess.rename_absolute(other, other + " 2")
	print("  a link that leads nowhere: dir_exists_absolute says ", DirAccess.dir_exists_absolute(gone))
	check(not Instances.is_instance(path) and Instances._is_link(link) and Instances._is_link(gone), "a note that cannot be read, and an instance gone elsewhere")
	Instances._sweep()
	check(Instances._is_link(link) and FileAccess.file_exists(link.path_join("worlds.json")), "a program that opens never cuts the link of an instance still there")
	check(not Instances._is_link(gone), "the link of the one that is gone goes away")
	check(Instances.address(path) == link and Instances._is_link(link), "asking for its address does not cut it either")
	check(Instances.address(other).is_empty(), "an instance that is gone has no address")
	put(note, words)
	check(Instances.is_instance(link) and Instances.address(path) == link, "its note is back: nothing has changed")

# --- La note du retour, lue par un seul programme à la fois ---

func _check_look() -> void:
	var path := from_base("regard")
	install(path, later)
	make_page()
	page._copies = Slow
	var held := {}
	Slow.before = func(what: String) -> void: held[what] = my_sign(path)
	Folders.write(Copies.return_path(), {"version": later, "mondes": {}, "lignes": {"x": {"id": "x"}}})
	var seen: Dictionary = page._look_at_worlds(current)
	check(held == {"after_return": true, "at_risk": true} and seen.read and not seen.open and not my_sign(path), "before playing, the note is read with the place taken, then given back: " + str(held))
	held.clear()
	Folders.write(Copies.return_path(), {"version": later, "mondes": {}, "lignes": {"x": {"id": "x"}}})
	page.change_version(path, later)
	await idle()
	await wait_for(func() -> bool: return page.thread == null and not page.moving)
	check(held == {"after_return": true} and Instances.version_of(path) == later and page.wrong.is_empty() and not my_sign(path), "the same before another version: " + str([held, page.wrong]))
	# Un monde n'a pas pu être regardé : même vers une version plus récente, la copie passe d'abord, et refuse.
	page._copies = Copies
	check(not page._look_at_worlds(later).needed, "a newer version: nothing to copy")
	var base: String = world_named(path, "Vallée").folder.path_join("monde.json")
	var words := text(base)
	var pid := hold(base)
	seen = page._look_at_worlds(later)
	OS.kill(pid)
	await wait_for(func() -> bool: return FileAccess.open(base, FileAccess.READ) != null)
	check(seen.needed and seen.risk.is_empty() and not Copies.before_launch(page.worlds_index, later, seen.risk) and Copies.last_error.contains("utilisé par un autre programme") and text(base) == words, "unless a world could not be looked at: " + Copies.last_error)
	page._copies = Slow
	# Un autre programme prend la place juste avant.
	Folders.write(Copies.return_path(), {"version": later, "mondes": {}, "lignes": {"x": {"id": "x"}}})
	held.clear()
	var window := window_in(path, 77)
	page._read_note_of(path, Instances.index_of(path), later)
	seen = page._look_at_worlds(later)
	check(held.is_empty() and seen.open and FileAccess.file_exists(Copies.return_path()), "somebody else is there: the note waits")
	window = null
	close_page()
