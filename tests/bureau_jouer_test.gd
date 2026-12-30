extends SceneTree
# 0.1.3.9 (#237) : jouer depuis OrbMeka Bureau, un programme qui n'est jamais le jeu (launcher_page.gd) : toute version du jeu se télécharge et se lance, on ne touche pas à
# une instance où l'on joue, le bureau sait quand le jeu a pris sa place, il finit ce qui est commencé avant de se fermer, et coupé à n'importe quel moment, aucun monde
# ne se perd (comparés fichier par fichier). Tout dans un dossier d'essai ; le « jeu » est un petit programme de Windows. Le gardien : gardien_test.gd, qui se sert d'ici.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Page = preload("res://scripts/launcher/launcher_page.gd")
const Copies = preload("res://scripts/world/world_copies.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Shelves = preload("res://scripts/world/world_shelves.gd")
const Essais = preload("res://tools/essais.gd")
# Sans vrais dossiers de mondes, ni signe.
const OLD := "0.1.3.3"
# Le bureau lancé par cet essai, coupé en route.
const CUT := "--coupe"
# [nom, liste, sous-dossier] : dans une instance d'aujourd'hui, de vrais dossiers.
const WORLDS := [["Vallée", "default", ""], ["Lac", "default", ""], ["Château", "default", "En famille"], ["Montagne", "versions", ""], ["Forêt", "versions", "V"], ["Trésor", "secure", ""]]
const GAME := "Partie"
# Court, comme « V » : des mondes rangés trop profond iraient directement dans mondes/ (world_folders.gd : ROOM).
const BASE := "b"
var checks := 0
var failures := 0
var trial := ""
var trial_name := "bj%d" % OS.get_process_id()
var usual_root := Launcher.root
var current := Launcher.current_version()
# Plus récente que ce programme, dans la même série (la page n'ouvre que la plus récente).
var later := ".".join(current.split(".").slice(0, 3)) + ".99"
var page: Control
var launched := []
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

func wait_for(done: Callable, most := 30000) -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < most:
		if done.call():
			return true
		await process_frame
	return false

func inside(path: String) -> bool:
	return Essais.dedans(path, Essais.ROOT.path_join(trial_name))

func put(path: String, words: String) -> void:
	if not inside(path):
		check(false, "never outside the trial: " + path)
		return
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(words)
	file.close()

func text(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "(absent)"

# Tous les fichiers avec leur empreinte, et les dossiers, sans passer par un lien.
func tree_of(place: String, at := "") -> Dictionary:
	var result := {}
	var dir := DirAccess.open(place.path_join(at))
	if dir != null:
		dir.include_hidden = true
		for name in dir.get_files():
			result[at.path_join(name)] = FileAccess.get_md5(place.path_join(at).path_join(name))
		for name in dir.get_directories():
			result[at.path_join(name)] = "lien" if dir.is_link(name) else ""
			if not dir.is_link(name):
				result.merge(tree_of(place, at.path_join(name)))
	return result

# Ce qui est au joueur dans une instance : ses mondes, leurs copies, leurs listes. Pas les signes, les réglages ni les versions du jeu.
func worlds_of(path: String) -> Dictionary:
	var result := {}
	var all := tree_of(path)
	for name: String in all:
		if name.begins_with("mondes") or name.begins_with("copie") or name.begins_with("worlds"):
			result[name] = all[name]
	return result

# Ce qui n'est pas pareil, en court.
func gap(now: Dictionary, wanted: Dictionary) -> String:
	var result := []
	for name: String in wanted:
		if now.get(name) != wanted[name]:
			result.append(("- " if not now.has(name) else "~ ") + name)
	for name: String in now:
		if not wanted.has(name):
			result.append("+ " + name)
	return "" if result.is_empty() else "%d : %s" % [result.size(), ", ".join(result.slice(0, 4))]

# {identifiant: empreinte de tout le monde}, où qu'il soit rangé, dans l'instance ouverte.
func contents(path: String) -> Dictionary:
	var result := {}
	for each: Dictionary in Copies.entries(Instances.index_of(path), true):
		result[each.item.id] = Copies._played_print(Copies._lines(each.folder))
	return result

# Pareil sans demander à personne où ils sont : tous les dossiers de l'instance avec un monde.json, hors des copies. Même au milieu d'un rangement.
func everywhere(place: String) -> Dictionary:
	var result := {}
	for name: String in Folders.names_in(place):
		var folder := place.path_join(name)
		if name in ["launcher", "copies", Folders.COPIES, Folders.OLD_COPIES] or name.begins_with("."):
			continue
		if FileAccess.file_exists(folder.path_join("monde.json")):
			result[str(Folders.read(folder.path_join("monde.json")).get("id"))] = Copies._played_print(Copies._lines(folder))
		else:
			result.merge(everywhere(folder))
	return result

func copy_tree(from: String, to: String) -> void:
	if not inside(to):
		return
	DirAccess.make_dir_recursive_absolute(to)
	var dir := DirAccess.open(from)
	dir.include_hidden = true
	for name in dir.get_files():
		DirAccess.copy_absolute(from.path_join(name), to.path_join(name))
	for name in dir.get_directories():
		if not dir.is_link(name):
			copy_tree(from.path_join(name), to.path_join(name))

# Un bureau qui vient de s'ouvrir, avec ces données.
func open_desk(home: String, words := []) -> void:
	forget()
	Desk.forced = true
	Desk.words = PackedStringArray(words)
	OS.set_environment("APPDATA", home.replace("/", "\\"))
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
	Instances._arranged = []
	Instances.last_error = ""
	Instances.alone = false
	Instances.waiting = false
	Launcher.root = usual_root
	Launcher.home = ""
	Launcher.notes = ""
	Launcher.sources = Callable()
	Page.zipped = {}

func pc(name: String) -> String:
	var home := trial.path_join(name)
	DirAccess.make_dir_recursive_absolute(home)
	return home

func mine() -> String:
	return Instances.root.path_join(GAME)

func launcher_of(path: String) -> String:
	return path.path_join("launcher") if not path.is_empty() else Instances.common.path_join("launcher")

# Une fenêtre du jeu ouverte là : son signe, tenu par cet essai. À rendre avec null.
func window_in(path: String, number := 1, sign := Folders.OPEN_FILE) -> FileAccess:
	var file := launcher_of(path).path_join("%s-%d.txt" % [sign, number])
	put(file, "")
	return FileAccess.open(file, FileAccess.READ)

# Le « jeu » : un programme de Windows qui attend, sous ce nom. Arrêté à la fin de l'essai.
func start_game(name := "OrbMeka.exe") -> int:
	var program := trial.path_join("programmes").path_join(name)
	if not FileAccess.file_exists(program):
		DirAccess.make_dir_recursive_absolute(program.get_base_dir())
		DirAccess.copy_absolute(OS.get_environment("SystemRoot").replace("\\", "/").path_join("System32/ping.exe"), program)
	var pid := OS.create_process(program, ["-n", "900", "127.0.0.1"])
	began.append(pid)
	return pid

func stop(pid: int) -> void:
	if pid in began and OS.is_process_running(pid):
		OS.kill(pid)
	await wait_for(func() -> bool: return not OS.is_process_running(pid), 5000)

# Le dossier OrbMeka et l'instance « Partie », avec les mêmes mondes.
func make_pc(home: String) -> void:
	open_desk(home)
	var catalog := Catalog.new(Instances.common.path_join("worlds.json"))
	var shelves := Shelves.new(catalog)
	for each: Array in WORLDS:
		var world: Dictionary = catalog.create_world(each[0], "12")
		var folder := ProjectSettings.globalize_path(catalog.world_folder(world.id))
		put(folder.path_join("joueur.json"), "{\"a\": \"%s\"}" % each[0])
		put(folder.path_join("zones/zone_0_0_0.bin"), each[0].repeat(2000))
		if each[1] != "default":
			shelves.move_world(world.id, each[1])
		if not each[2].is_empty():
			shelves.create_folder(each[1], each[2])
			shelves.put_in_folder(world.id, each[2])
	var made := ProjectSettings.globalize_path(catalog.worlds_root)
	if made.get_file() != "mondes" and inside(made):
		DirAccess.rename_absolute(made, made.get_base_dir().path_join("mondes"))
	var path := Instances.create("", GAME, current, Instances.FRESH)
	var batch := {}
	for each: Dictionary in Copies.entries(Instances.index_of(""), true):
		if Copies.send(Instances.index_of(""), each.item.id, Instances.index_of(path), current, batch).is_empty():
			check(false, "a world to copy: " + Copies.last_error)
	batch.clear()
	check(DirAccess.dir_exists_absolute(path.path_join("mondes/Versions sécurisées/V/Forêt")) and DirAccess.dir_exists_absolute(path.path_join("mondes/En famille/Château")), "its worlds are in real folders")
	Instances.choose(path)

func install(path: String, version: String) -> void:
	put(path.path_join(Instances.VERSIONS).path_join(version).path_join("OrbMeka.exe"), "programme " + version)

# --- La page ---

# Jamais Internet : le téléchargement dure jusqu'à ce qu'on l'annule.
class NoInternet extends "res://scripts/menus/launcher.gd":
	func install(_version: String) -> bool:
		while not cancelled:
			OS.delay_msec(5)
		return false

func make_page() -> void:
	page = Page.new()
	page.online = false
	page.launcher = NoInternet.new()
	launched.clear()
	page.run_version = func(version: String) -> int:
		launched.append(version)
		return start_game()
	page._told = {later: true, OLD: true, current: true}
	page.worlds_index = Instances.index_of(Instances.chosen)
	page.instance_chosen.connect(func(_moved: bool, then: String) -> void:
		opened.append(then)
		page.worlds_index = Instances.index_of(Instances.chosen)
		page.change_place()
		if then == "play":
			page.open(false, Instances.version_of(Instances.chosen)))
	page.played.connect(func(pid: int) -> void: told.append(pid))
	page.play_here.connect(func() -> void: opened.append("ici"))
	root.add_child(page)

var opened := []
var told := []

func idle() -> void:
	await wait_for(func() -> bool: return page.thread == null and not page._next.is_valid())
	await process_frame

func close_page() -> void:
	page.free()
	page = null
	opened.clear()
	told.clear()

# Tout ce que la page dit en ce moment : la question par-dessus, et la ligne du bas.
func words_of() -> String:
	var result: String = page.status.text
	for label: RichTextLabel in page.worlds.find_children("*", "RichTextLabel", true, false) if page.worlds.visible else []:
		result += " " + label.text
	return result

func answer(words: String) -> bool:
	for button: Button in page.worlds.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and (button.text == words or button.accessibility_name.begins_with(words)):
			button.pressed.emit()
			return true
	return false

func _run() -> void:
	root.size = Vector2i(1280, 720)
	trial = ProjectSettings.globalize_path(Essais.ROOT).path_join(trial_name)
	if _as_other():
		return
	var real := OS.get_environment("APPDATA")
	Essais.dossier(trial_name)
	if Launcher.supported():
		await _checks()
	else:
		print("(instances: Windows only)")
	for pid: int in began:
		await stop(pid)
	forget()
	Desk.forced = null
	Desk.words = OS.get_cmdline_user_args()
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	check(not DirAccess.dir_exists_absolute(trial), "nothing is left behind")
	check(at_root().is_empty(), "nor in the project itself: " + str(at_root()))
	print("RESULT: %d %s checks, %d failures" % [checks, _name(), failures])
	quit(0 if failures == 0 else 1)

# Ce qu'une adresse de données vide mettrait à la racine du projet.
func at_root() -> Array:
	return ["launcher", "mondes", "parametres", "shader_cache", "vulkan", Instances.BUREAU].filter(func(name: String) -> bool: return DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://").path_join(name)))

func _name() -> String:
	return "desk play"

# Vrai : ce programme est l'autre, lancé par l'essai.
func _as_other() -> bool:
	var args := OS.get_cmdline_user_args()
	if not CUT in args:
		return false
	trial_name = args[1].trim_prefix(ProjectSettings.globalize_path(Essais.ROOT) + "/").get_slice("/", 0)
	trial = ProjectSettings.globalize_path(Essais.ROOT).path_join(trial_name)
	_play_and_wait(args[1], args[2], args[3])
	return true

func _checks() -> void:
	make_pc(pc(BASE))
	forget()
	await _check_new_player()
	await _check_versions()
	await _check_launch()
	await _check_playing()
	await _check_closing()
	await _check_failures()
	await _check_quiet()
	await _check_cuts()
	_check_nowhere()

func from_base(name: String) -> String:
	copy_tree(trial.path_join(BASE), trial.path_join(name))
	open_desk(trial.path_join(name))
	return mine()

# Un bureau qui n'a pas pu s'ouvrir (refused) ne sait pas où sont les données : rien ne s'écrit, ne se lie ni ne s'efface.
func _check_nowhere() -> void:
	var path := from_base("nulle-part")
	forget()
	check(not Instances.on() and Instances._link_of(path).is_empty() and Instances.address(path).is_empty() and Instances.data_of(path, true).is_empty(), "no data: an instance has no address")
	Instances._sweep()
	Instances._sweep_engine()
	Instances._keep({"vue": current})
	Instances._stay_in(path)
	Instances._stay_in("")
	Instances.prepare_folders(path)
	check(at_root().is_empty() and not DirAccess.dir_exists_absolute(path.path_join("shader_cache")), "and nothing is written: " + str(at_root()))

# --- La toute première partie ---

func _check_new_player() -> void:
	open_desk(pc("neuf"))
	var path := Instances.chosen
	check(path == Instances.default_instance() and Instances.version_of(path) == current, "a new player: the desk makes « Mon jeu »")
	install(path, current)
	make_page()
	# Un vrai joueur a un endroit pour ses zips ; les essais, non, et rien n'est alors demandé (can_zip).
	var zip: GDScript = load("res://scripts/launcher/zip_backup.gd")
	zip.home = trial.path_join("neuf-joueur")
	DirAccess.make_dir_recursive_absolute(zip.home)
	# La version ouverte n'a pas toujours de panneau (0.1.3.10, #487) : une d'avant, qui en a un.
	check(page.can_zip() and not page.sign_of("0.1.3.9").is_empty() and not page._risky(path, "0.1.3.9"), "no world anywhere: nothing to save before the first game")
	page._told = {}
	page.play_version(current)
	await wait_for(func() -> bool: return page.child != -1 or page.worlds.visible, 5000)
	check(launched == [current] and not page.worlds.visible, "one click plays, without any question: " + words_of())
	await stop(page.child)
	await idle()
	DirAccess.remove_absolute(launcher_of(path).path_join("versions-jouees.json"))
	Catalog.new(Instances.index_of("")).create_world("Lac", "12")
	check(page._risky(path, "0.1.3.9"), "a world, even in another place: everything is saved before, as always")
	close_page()
	zip.home = ""

# --- Le bureau n'est aucune version du jeu ---

func _check_versions() -> void:
	var path := from_base("versions")
	check(Instances.chosen == path and Instances.version_of(path) == current and Instances.here.is_empty(), "the desk opens on the instance, without going inside")
	make_page()
	page.launcher.versions = [later, current, OLD].map(func(version: String) -> Dictionary: return {"version": version, "name": ""})
	page.launcher.published = {later: "", current: "", OLD: ""}
	var asked := []
	page.launcher.error = ""
	check(not Page.is_mine(current) and page.installed_versions().is_empty(), "the version published with it is not on this PC: not shown as installed")
	page.show_tab("add")
	page.fill_more()
	check(page.rows[current].play.tooltip_text == "Télécharger et jouer" and page.rows[current].download != null, "it is downloaded like any other")
	check(page.status.text.contains("Launcher : %s ·" % Desk.APPS.launcher) and page.status.text.contains("Version du jeu : " + current), "the launcher has its own number, beside the one of the game: " + page.status.text.replace("\n", " / "))
	page.open_versions[current] = true
	page._show_details(current, true)
	check(not page.rows[current].details.find_children("*", "RichTextLabel", true, false).any(func(label: RichTextLabel) -> bool: return label.text.contains("ce launcher")), "never « La version de ce launcher »")
	page.play_version(current)
	check(page.job.get("version") == current and page.job.play and not "ici" in opened, "« Jouer »: it is downloaded, the desk never plays by itself")
	asked.append(page.busy_with())
	page.stop_job()
	await idle()
	check(asked == [""], "a download never keeps the desk open")
	page.job = {}
	page.launcher.error = ""
	install(path, current)
	page._sizes = {}
	page.show_tab("installed")
	page.fill_more()
	page._show_details(current, true)
	check(page.installed_versions() == [current] and page.rows[current].remove != null, "installed: shown, and it can be removed")
	page.play_version(current)
	await wait_for(func() -> bool: return page.child != -1)
	check(launched == [current] and not "ici" in opened, "installed: launched in its own program")
	await stop(page.child)
	await idle()
	# Un launcher plus récent demandé par les notes du jeu : comparé au numéro du jeu publié avec le bureau, dit avec celui du launcher.
	page.launcher.entries[later] = {"title": "Essai", "points": ["Les mondes (launcher %s ou plus) : ils changent de place." % later]}
	var wanted := []
	page.options_wanted.connect(func() -> void: wanted.append(1))
	page.play_version(later)
	var words := words_of()
	check(page.worlds.visible and words.contains("OrbMeka Bureau") and words.contains("Le tien est le %s" % Desk.APPS.launcher) and launched.size() == 1, "a version of the game that needs a newer launcher: refused, and said")
	check(answer("Mettre à jour OrbMeka Bureau") and wanted == [1] and not page.worlds.visible, "the button leads to its own versions")
	close_page()
	# Dans le jeu, rien n'a changé.
	Desk.forced = false
	check(Page.is_mine(current) and not Page.is_mine(later), "in the game: its own version is still itself")
	Desk.forced = true

# --- Lancer : quand le bureau peut se fermer ---

func _check_launch() -> void:
	var path := from_base("lance")
	install(path, current)
	Instances._note(path, {Instances.OLD_KEY: true})
	install(path, OLD)
	make_page()
	var before := worlds_of(path)
	page.play_version(current)
	check(page.busy_with() == Page.TO_ARRANGE, "its worlds are looked at first: the desk does not close under them")
	await wait_for(func() -> bool: return page.child != -1)
	var pid: int = page.child
	await process_frame
	await process_frame
	check(told.is_empty() and page.busy_with().is_empty() and FileAccess.file_exists(launcher_of(path).path_join("ouverte-%d.txt" % OS.get_process_id())), "launched, not in its place yet: nothing is told, the place is kept")
	check(int(Folders.read(launcher_of(path).path_join(Page.PLAYING_FILE)).get("programme", 0)) == pid, "its number is noted")
	var window := window_in(path, pid)
	await wait_for(func() -> bool: return not told.is_empty(), 3000)
	await process_frame
	check(told == [pid] and page.child == pid and not FileAccess.file_exists(launcher_of(path).path_join("ouverte-%d.txt" % OS.get_process_id())), "in its place: told once, with its number")
	window = null
	page.comes_back = func() -> void: opened.append("fenêtre")
	await stop(pid)
	await wait_for(func() -> bool: return page.child == -1)
	await idle()
	check(opened == ["fenêtre"] and told.size() == 1 and page.wrong.is_empty(), "closed: the desk takes care of its own window")
	check(Page.notes_in(launcher_of(path)).is_empty() and gap(worlds_of(path), before).is_empty(), "the note is read, no world has moved: " + gap(worlds_of(path), before))
	# Fermé avant d'avoir pris sa place.
	page.play_version(current)
	await wait_for(func() -> bool: return page.child != -1)
	await stop(page.child)
	await wait_for(func() -> bool: return page.child == -1)
	await idle()
	check(told.size() == 1 and opened == ["fenêtre", "fenêtre"] and page.status.text.contains("s'est fermée avant de s'ouvrir") and page.wrong == page.status.text, "closed before that: the desk is back and says it, nothing is told: " + page.status.text)
	# Une ancienne version du jeu ne pose aucun signe : une minute.
	page.play_version(OLD)
	await idle()
	answer("Jouer à la " + OLD)
	await wait_for(func() -> bool: return page.child != -1)
	for time in range(5):
		await process_frame
	check(launched[-1] == OLD and told.size() == 1 and Instances._kept_file != null, "an older version of the game says nothing: the place is kept for it")
	Instances._kept_until = 0
	await wait_for(func() -> bool: return told.size() == 2, 3000)
	check(told.size() == 2 and told[1] == page.child, "after a minute, it is told anyway")
	Instances._kept_until = 0
	await stop(page.child)
	await wait_for(func() -> bool: return page.child == -1)
	await idle()
	check(not page.status.text.contains("avant de s'ouvrir"), "and closing it is not a failure")
	close_page()

# --- On joue déjà là : rien n'y change ---

func _check_playing() -> void:
	var path := from_base("joue")
	install(path, later)
	make_page()
	page.space_left = func(_path: String) -> int: return -1
	var window := window_in(path, 77)
	var before := tree_of(path)
	var refused := func(what: Callable, label: String) -> void:
		page.status.text = ""
		what.call()
		await idle()
		check(gap(tree_of(path), before).is_empty() and words_of().contains("encore ouverte") and launched.is_empty(), "played in another window, %s: refused and said%s" % [label, gap(tree_of(path), before)])
		page.worlds.close()
	await refused.call(func() -> void: page.change_version(path, later), "another version of the game")
	await refused.call(func() -> void: page.play_version(later), "« Jouer »")
	await refused.call(func() -> void: page.tick_old(true), "the box for old versions")
	await refused.call(page.back_up, "saving everything")
	page.can_zip()
	await refused.call(func() -> void: page._make_zip({"path": path, "version": later, "chosen": path, "go_on": "Jouer", "then": Callable(), "stay": page._fail}), "the zip")
	await refused.call(func() -> void: page.choose_world("x", true), "going back to a copy")
	var other := Instances.create("", "Autre", current, Instances.FRESH)
	var ids: Array = Copies.entries(Instances.index_of(path), true).map(func(each: Dictionary) -> Array: return [path, each.item.id, each.item.name])
	before = tree_of(path)
	var said := []
	page.send_worlds(ids, other, func(why: String) -> void: said.append(why))
	check(page.busy_with() == Page.TO_COPY, "copying worlds is important")
	await idle()
	check(said.size() == 1 and said[0].contains("encore ouverte") and page.failed.size() == WORLDS.size() and contents(other).is_empty() and gap(tree_of(path), before).is_empty(), "its worlds are not copied while the game may be saving them")
	check(page.wrong.contains("%d mondes n'ont pas été copiés" % WORLDS.size()), "and it is kept to be told: " + page.wrong)
	window = null
	page.send_worlds(ids, other, func(why: String) -> void: said.append(why))
	await idle()
	check(said == [said[0], ""] and contents(other).size() == WORLDS.size() and page.wrong.is_empty(), "closed: all copied, nothing wrong any more")
	close_page()

# --- Fermer pendant un travail ---

func _check_closing() -> void:
	var path := from_base("ferme")
	install(path, later)
	install(path, current)
	install(path, OLD)
	Instances._note(path, {Instances.OLD_KEY: true})
	make_page()
	var worlds := contents(path)
	# Pendant qu'il regarde les mondes, puis pendant les copies d'avant : le jeu ne se lance plus.
	page.play_version(current)
	page.closing = true
	await idle()
	check(launched.is_empty() and page.busy_with().is_empty() and page.wrong.is_empty() and page.child == -1 and Instances._kept_file == null and Page.notes_in(launcher_of(path)).is_empty(), "closing while its worlds are looked at: not launched, nothing kept, nothing noted")
	page.closing = false
	Instances.reserve()
	page.worlds_index = Instances.index_of(path)
	# Comme quand on y arrive vraiment : l'instance est déjà dans la version qui se lance.
	Instances._note(path, {"version": OLD})
	page._copy_and_launch(OLD, {"needed": true, "risk": Copies.at_risk(page.worlds_index, OLD)}, false)
	check(page.busy_with() == Page.TO_COPY, "the copies before playing are important")
	page.closing = true
	await idle()
	check(launched.is_empty() and page.wrong.is_empty() and Page.notes_in(launcher_of(path)).is_empty() and Copies.pending().is_empty(), "closing during the copies: they are finished, the game is not launched, nothing waits")
	check(contents(path) == worlds, "and every world is the same")
	Instances._note(path, {"version": current})
	page.closing = false
	# Changer de version du jeu : fini jusqu'au bout, rien ne s'ouvre ensuite.
	opened.clear()
	page.change_version(path, OLD, "play")
	page.closing = true
	var seen := {}
	await wait_for(func() -> bool:
		if not page.busy_with().is_empty():
			seen[page.busy_with()] = true
		return page.thread == null)
	await process_frame
	check(Instances.version_of(path) == OLD and Instances.worlds_settled(path, OLD) and contents(path) == worlds, "closing while the version of the game changes: it is finished, each world is there")
	check(opened == ["start"] and launched.is_empty() and seen.has(Page.TO_COPY) and page.wrong.is_empty(), "and nothing opens afterwards: %s" % str([opened, seen.keys()]))
	page.closing = false
	page.change_version(path, later, "play")
	page.closing = true
	page._next = Callable()
	await wait_for(func() -> bool: return page.thread == null and page.busy_with().is_empty())
	check(Instances.version_of(path) == later and Instances.worlds_settled(path, later) and contents(path) == worlds, "the other way too, arranging included")
	# Rien de nouveau ne commence, même ce qui attendait son tour.
	page.back_up()
	page.download_version("0.1.3.8")
	page.choose_world("x", true)
	page.ask_old_worlds()
	check(page.thread == null and page.busy() and not page.latest_button.disabled == false, "closing: nothing new begins")
	page.closing = false
	check(not page.busy(), "it stays open after all: everything works again")
	page._next = Callable()
	page._next = page.back_up
	page.closing = true
	check(not page._next.is_valid(), "what was waiting for its turn is dropped")
	page.closing = false
	close_page()

# --- Ce qui rate est gardé pour être dit ---

func _check_failures() -> void:
	var path := from_base("rate")
	install(path, later)
	make_page()
	Instances.arrange_worlds(path, OLD)
	Instances._note(path, {"version": OLD})
	Copies.before_launch(Instances.index_of(path), OLD, [])
	Instances._note(path, {"version": current})
	var worlds := contents(path)
	# Un antivirus, l'explorateur : Windows ne laisse pas bouger ce monde.
	var stuck := FileAccess.open(path.path_join("mondes-versions/Montagne/joueur.json"), FileAccess.READ)
	page.open()
	check(page.busy_with() == Page.TO_READ, "reading after a game is important")
	await idle()
	check(page.wrong.begins_with("Des mondes ne sont pas encore rangés") and page.not_arranged and FileAccess.file_exists(launcher_of(path).path_join(Page.RETURN_FILE)), "worlds that cannot be arranged: kept to be told, the note waits: " + page.wrong)
	check(stuck != null and contents(path).size() == worlds.size() and Instances._kept_file == null, "no world is lost, the place is free")
	stuck = null
	page._read_return()
	await idle()
	check(page.wrong.is_empty() and Page.notes_in(launcher_of(path)).is_empty() and contents(path) == worlds, "then it works: nothing wrong any more")
	close_page()

# --- À côté d'une partie qu'il n'a pas lancée ---

func _check_quiet() -> void:
	var path := from_base("calme")
	make_page()
	page.open()
	page.fill_more()
	await idle()
	put(launcher_of(path).path_join(Page.PLAYING_FILE), JSON.stringify({"programme": 4242, "lignes": {}, "version": current}))
	var asked := [0]
	var open := [true]
	page.note_open = func(_note: String) -> bool:
		asked[0] += 1
		return open[0]
	var window := window_in(path, 4242)
	var first: Node = page.list.get_child(0)
	for time in range(5):
		page.read_worlds_quietly()
		await process_frame
	check(page.worlds_taken() and page.thread == null and asked[0] == 0, "the game's sign is enough: Windows is not even asked")
	window = null
	page.read_worlds_quietly()
	await idle()
	var once: int = asked[0]
	for time in range(5):
		page.read_worlds_quietly()
		await process_frame
	check(once > 0 and asked[0] == once and is_instance_valid(first) and first == page.list.get_child(0), "no sign: Windows is asked, but rarely, and the list does not move under the player")
	open[0] = false
	page._look_again = 0
	page.read_worlds_quietly()
	await idle()
	check(not page.worlds_taken() and Page.notes_in(launcher_of(path)).is_empty(), "closed: read without a word")
	# Windows a redonné à ce bureau le numéro du jeu fermé.
	put(launcher_of(path).path_join(Page.PLAYING_FILE), JSON.stringify({"programme": OS.get_process_id(), "lignes": {}, "version": current}))
	page.note_open = func(note: String) -> bool: return page.copies().still_open(note)
	check(page.worlds_taken(), "a note with the desk's own number is not about it")
	page.read_worlds_quietly()
	await idle()
	check(Page.notes_in(launcher_of(path)).is_empty(), "so it is read too")
	close_page()

# --- Coupé à chaque étape (le bureau s'arrête d'un coup) : le prochain finit, aucun monde ne manque ---

# L'autre programme : un bureau où l'on clique « Jouer » ; il dit quand le jeu est parti, puis attend d'être arrêté.
func _play_and_wait(home: String, version: String, said: String) -> void:
	open_desk(home)
	make_page()
	page.run_version = func(_version: String) -> int:
		put(said, "lancé")
		return int(OS.get_environment("ORBMEKA_ESSAI_JEU"))
	page.still_running = func(_pid: int) -> bool: return true
	page.play_version(version)
	await wait_for(func() -> bool: return answer("Jouer à la " + version), 3000)
	await wait_for(func() -> bool: return false, 60000)
	quit()

func start_other(words: Array) -> int:
	var pid := OS.create_process(OS.get_executable_path(), PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", get_script().resource_path, "--"] + words))
	began.append(pid)
	return pid

# Attend cet instant sans laisser passer une image : l'arrêt tombe juste après.
func moment(reached: Callable, pid: int, most := 40000) -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < most:
		if reached.call():
			return true
		if not OS.is_process_running(pid):
			return false
		OS.delay_usec(200)
	return false

# Arrêté d'un coup. Windows le dit arrêté un peu avant de lâcher ses fichiers (essayé : quelques millisecondes, plus si le PC est chargé) : jusque-là, le bureau suivant
# le croit encore ouvert.
func cut(pid: int, home: String) -> void:
	OS.kill(pid)
	await wait_for(func() -> bool: return not OS.is_process_running(pid) and not Folders.Files.held(home.path_join("Godot/app_userdata").path_join(Desk.PLACE), Instances.DESK_SIGN))

func has_sign(place: String, name: String) -> bool:
	return Array(DirAccess.get_files_at(place)).any(func(file: String) -> bool: return Folders.Files.is_sign(file, name)) if DirAccess.dir_exists_absolute(place) else false

# « Montagne » et « Forêt » : une version du jeu sans vrais dossiers les cherche hors de mondes/.
func _moved(path: String) -> int:
	return Folders.names_in(path.path_join("mondes-versions")).size()

func _check_cuts() -> void:
	forget()
	var steps := {
		"the place is taken": func(path: String, _said: String) -> bool: return has_sign(launcher_of(path), Folders.OPEN_FILE),
		"the worlds are being arranged": func(path: String, _said: String) -> bool: return has_sign(launcher_of(path), Folders.TURN_FILE),
		"a first world has moved": func(path: String, _said: String) -> bool: return _moved(path) > 0,
		"the last one has moved": func(path: String, _said: String) -> bool: return _moved(path) == 2,
		"the old lists are there": func(path: String, _said: String) -> bool: return FileAccess.file_exists(path.path_join("mondes-versions.json")),
		"a first copy is made": func(path: String, _said: String) -> bool: return not Folders.names_in(path.path_join("mondes/Lac/copies")).is_empty() or not Folders.names_in(path.path_join(Folders.COPIES)).is_empty(),
		"the note is written": func(path: String, _said: String) -> bool: return not Page.notes_in(launcher_of(path)).is_empty(),
		"the game has just been launched": func(_path: String, said: String) -> bool: return FileAccess.file_exists(said),
		"its number is noted": func(path: String, _said: String) -> bool: return FileAccess.file_exists(launcher_of(path).path_join(Page.PLAYING_FILE)),
	}
	for step: String in steps:
		var name := "coupe%d" % steps.keys().find(step)
		var path := from_base(name)
		install(path, OLD)
		Instances._note(path, {Instances.OLD_KEY: true})
		var worlds := contents(path)
		var home := trial.path_join(name)
		forget()
		# L'adresse, une fois le bureau fermé.
		Instances.common = home.path_join(Instances.TAIL)
		Instances.root = Instances.common.get_base_dir().path_join(Instances.FOLDER)
		var said := home.path_join("lancé.txt")
		var game := start_game()
		OS.set_environment("ORBMEKA_ESSAI_JEU", str(game))
		OS.set_environment("APPDATA", home.replace("/", "\\"))
		var pid := start_other([CUT, home, OLD, said])
		var reached := moment(func() -> bool: return steps[step].call(path, said), pid)
		await cut(pid, home)
		var version := Instances.version_of(path)
		check(gap(everywhere(path), worlds).is_empty(), "cut when %s: at that very moment, every world is somewhere, whole%s" % [step, gap(everywhere(path), worlds)])
		# Le jeu joue encore : le bureau suivant ne touche à rien.
		open_desk(home)
		check(reached and Instances.refused.is_empty() and Instances.chosen == path, "cut when %s: the next desk opens (%s)%s" % [step, version, " " + str([Instances.refused, Instances.chosen]) if reached else " never reached"])
		make_page()
		page.open()
		await idle()
		await stop(game)
		page._look_again = 0
		page.open()
		await idle()
		check(gap(everywhere(path), worlds).is_empty() and page.wrong.is_empty() and Page.notes_in(launcher_of(path)).is_empty(), "cut when %s: the game closed, every world is there, file by file, and the note is read%s" % [step, gap(everywhere(path), worlds) + page.wrong])
		# Et l'on peut y rejouer, dans la version d'aujourd'hui.
		page.closing = false
		page.change_version(path, current, "instances")
		await idle()
		await wait_for(func() -> bool: return page.thread == null)
		check(Instances.version_of(path) == current and Instances.worlds_settled(path, current) and contents(path) == worlds, "and they all come back to their folders")
		close_page()
		forget()
	OS.unset_environment("ORBMEKA_ESSAI_JEU")
