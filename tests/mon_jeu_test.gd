extends SceneTree
# 0.1.3.6 (#448) : « Mon jeu », l'instance par défaut : chaque façon d'ouvrir le jeu, deux programmes au même moment, Windows qui refuse, les mondes du
# dossier OrbMeka proposés et copiés (place, coupure, reprise, ancienne version ouverte, liste perdue), le passage à une version plus récente. Tout dans un dossier
# d'essai ; aucun programme du jeu n'est lancé, sauf celui-ci une deuxième fois (« --depart », sans fenêtre).
const Launcher = preload("res://scripts/menus/launcher.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Page = preload("res://scripts/launcher/launcher_page.gd")
const InstancesPage = preload("res://scripts/launcher/launcher_instances.gd")
const Copies = preload("res://scripts/world/world_copies.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Shelves = preload("res://scripts/world/world_shelves.gd")
const Repair = preload("res://scripts/launcher/repair.gd")
const Essais = preload("res://tools/essais.gd")
const TOGETHER := "--depart"
var checks := 0
var failures := 0
var trial := ""
# Court : les effets et les mondes d'une instance ont des adresses longues.
var trial_name := "mj%d" % OS.get_process_id()
var usual_root := Launcher.root
var current := Launcher.current_version()
var page: Control
# Ce que la page a demandé d'ouvrir ensuite.
var opened := []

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

func idle() -> void:
	await wait_for(func() -> bool: return not page.busy() and not page._next.is_valid())
	await process_frame

func put(path: String, words: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(words)
	file.close()

func text(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "(absent)"

# {fichier: empreinte} : tout ce que contient un dossier, sans passer par un lien.
func files(place: String, inside := "") -> Dictionary:
	var result := {}
	var dir := DirAccess.open(place.path_join(inside))
	if dir != null:
		for name in dir.get_files():
			result[inside.path_join(name)] = FileAccess.get_md5(place.path_join(inside).path_join(name))
		for name in dir.get_directories():
			if not dir.is_link(name):
				result.merge(files(place, inside.path_join(name)))
	return result

# Le même, sans ce que le launcher y ajoute.
func old_files() -> Dictionary:
	var result := files(Instances.common)
	for name: String in result.keys():
		if name.begins_with("launcher/") or name.begins_with("logs/") or name.begins_with("shader_cache/") or name.begins_with("vulkan/") or name == Instances.WARNING:
			result.erase(name)
	return result

func note_of(path: String) -> Dictionary:
	return Folders.read(path.path_join(Instances.NOTE))

func kept() -> Dictionary:
	return Folders.read(Instances.root.path_join(Instances.CHOICE))

func names(place := Instances.root) -> Array:
	return Instances.Folders.names_in(place)

# --- Comme un programme qui vient de s'ouvrir ---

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
	Instances.program_path = OS.get_executable_path()
	Launcher.root = usual_root
	Launcher.home = ""
	Launcher.notes = ""

# Les données d'un joueur, dans leur propre dossier ; rien n'est encore ouvert.
func player(name: String) -> String:
	forget()
	var home := trial.path_join(name)
	OS.set_environment("APPDATA", home.replace("/", "\\"))
	var common := home.path_join(Instances.TAIL)
	DirAccess.make_dir_recursive_absolute(common)
	return common

# version : celle de ce programme.
func open_program(version := current) -> void:
	var common := Instances.common
	forget()
	if not common.is_empty():
		OS.set_environment("APPDATA", common.trim_suffix("/" + Instances.TAIL).replace("/", "\\"))
	ProjectSettings.set_setting("application/config/version", version)
	Instances.begin()

# Les mondes du dossier OrbMeka (player vient d'y mener user://).
func old_worlds(count: int) -> Array:
	var catalog: RefCounted = Catalog.new()
	var ids := []
	for name: String in ["Vallée", "Lac", "Château", "Montagne", "Trésor", "Forêt"].slice(0, count):
		var id: String = catalog.create_world(name, "12").id
		ids.append(id)
		put(catalog.world_folder(id).path_join("zones/zone_0_0_0.bin"), "zone de " + name)
	if count >= 5:
		# Rangés comme en 0.1.3.5 : un sous-dossier, « Versions sécurisées » et « Sécurisés ».
		var shelves: RefCounted = Shelves.new(catalog)
		shelves.create_folder("default", "En famille")
		shelves.put_in_folder(ids[2], "En famille")
		shelves.move_world(ids[3], "versions")
		shelves.move_world(ids[4], "secure")
	return ids

func window_in(path: String) -> FileAccess:
	var file := path.path_join("launcher/%s-1.txt" % Folders.OPEN_FILE)
	put(file, "")
	return FileAccess.open(file, FileAccess.READ)

func _run() -> void:
	if TOGETHER in OS.get_cmdline_user_args():
		_open_together(OS.get_cmdline_user_args())
		return
	root.size = Vector2i(1280, 720)
	var real := OS.get_environment("APPDATA")
	trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
	_check_made()
	await _check_examples()
	if Launcher.supported():
		_check_new_player()
		_check_old_player()
		_check_other_ways()
		_check_versions()
		_check_lost_note()
		_check_lost_more()
		_check_moved_away()
		_check_restored()
		_check_window()
		_check_refused()
		_check_drafts()
		await _check_together()
		await _check_question()
		await _check_cut()
		await _check_choice()
		await _check_left_out()
		await _check_no_false_alarm()
		await _check_made_after()
		await _check_upgrade()
		await _check_old_launcher()
	else:
		print("(opening the game: Windows only)")
	forget()
	ProjectSettings.set_setting("application/config/version", current)
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	print("RESULT: %d mon jeu checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# Comme si rien n'y avait bougé depuis une heure.
func grow_old(path: String) -> void:
	OS.execute("powershell", ["-NoProfile", "-Command", "$old = (Get-Date).AddHours(-1); Get-ChildItem -LiteralPath '%s' -Recurse -Force | ForEach-Object { $_.LastWriteTime = $old }; (Get-Item -LiteralPath '%s' -Force).LastWriteTime = $old" % [path, path]])

# --- La faire, la retrouver ---

func _check_made() -> void:
	var common := player("m")
	Instances.common = common
	Instances.root = common.get_base_dir().path_join(Instances.FOLDER)
	Launcher.root = common.path_join("launcher")
	check(Instances.default_instance().is_empty(), "nothing yet: no default instance")
	# Une instance du joueur a déjà ce nom : elle reste à lui.
	var own := Instances.create("", "Mon jeu", "0.1.3.5", Instances.FRESH)
	check(Instances.default_instance().is_empty(), "an instance the player named « Mon jeu » is not it")
	put(common.path_join("parametres/video.json"), "{\"text_px\": 20}")
	put(common.path_join("controles.json"), "{\"ancien\": 1}")
	# Un programme arrêté en route, il y a longtemps ; un autre qui démarre en ce moment.
	put(Instances.root.path_join(Instances.DRAFT + "1/instance.json"), "{}")
	var made := Instances.make_default()
	check(made == Instances.root.path_join("Mon jeu (2)") and note_of(own).get("par_defaut") == null, "so the default one is « Mon jeu (2) »")
	var note := note_of(made)
	check(note.par_defaut == true and note.version == current and note.rangement == 1.0 and note.launcher == float(Instances.DESK) and not str(note.creation).is_empty(), "marked, in the version of this program, laid out like the others")
	check(text(made.path_join("parametres").path_join(Instances.SettingsFiles.PLACES["video.json"])) == "{\"text_px\": 20}" and text(made.path_join("parametres").path_join(Instances.SettingsFiles.PLACES["controles.json"])) == "{\"ancien\": 1}",
		"with the settings of the OrbMeka folder, even those from before 0.0.4.22")
	check(Folders.once(made) and names().filter(func(name: String) -> bool: return name.begins_with(".")) == [Instances.DRAFT + "1"], "real folders for its worlds; the draft of a program that is starting stays")
	check(Instances.make_default() == made and Instances.default_instance() == made and kept().mon_jeu == "Mon jeu (2)", "asked again: the same one")
	# Renommée et rangée, ici ou dans l'explorateur : la marque la suit.
	var shelf := Instances.create_folder("", "Rangées")
	made = Instances.arrange(made, "À moi", shelf)
	check(Instances.default_instance() == made and kept().mon_jeu == "Rangées/À moi", "renamed and moved here: followed")
	DirAccess.rename_absolute(made, Instances.root.path_join("Ailleurs"))
	made = Instances.root.path_join("Ailleurs")
	check(Instances.default_instance() == made and Instances.make_default() == made and kept().mon_jeu == "Ailleurs", "in the explorer: found by its mark")
	# Copiée dans l'explorateur : deux marques.
	var copy := Instances.root.path_join("Ailleurs - Copie")
	put(copy.path_join(Instances.NOTE), JSON.stringify(note_of(made).merged({"creation": "2020-01-01T00:00:00"}, true)))
	check(Instances.default_instance() == made, "copied in the explorer: the one it knows")
	Instances._keep({"mon_jeu": "Partie"})
	check(Instances.default_instance() == copy, "it knows neither: the oldest")
	put(copy.path_join(Instances.NOTE), JSON.stringify(note_of(copy).merged({"rangement": 99}, true)))
	check(Instances.default_instance() == made, "never one laid out by a newer launcher")
	check(not Instances.opens_here("") and Instances.version_of("") == "0.1.3.5", "the worlds of the OrbMeka folder are only for 0.1.3.5 and before")
	Instances._keep({"jouee": current, "programme": "0.1.3.5"})
	check(Instances.version_of("") == "0.1.3.5", "even if a 0.1.3.5 launcher has played a newer one there")
	Instances._keep({"jouee": "0.1.2.6"})
	check(Instances.version_of("") == "0.1.2.6", "the last old one played there")

# Sur le Web, la page Instances à regarder : des exemples, sans rien lire.
func _check_examples() -> void:
	var before := files(trial)
	var said := "une nouvelle à dire plus tard"
	Instances.news = said
	_make_page()
	var shown: Control = InstancesPage.new()
	shown.launcher_page = page
	shown.examples = [
		{"path": "", "name": Instances.MAIN, "depth": 0, "folder": false, "version": "0.1.3.5", "worlds": 5, "numbers": [1, 3, false], "here": false, "mine": false},
		{"path": "exemple/Mon jeu", "name": "Mon jeu", "depth": 0, "folder": false, "version": "0.9.9", "worlds": 4, "numbers": [1, 3, false], "here": true, "mine": true},
		{"path": "exemple/Famille", "name": "Famille", "depth": 0, "folder": true, "count": 1},
		{"path": "exemple/Famille/Une", "name": "Une", "depth": 1, "folder": false, "version": "0.9.9", "worlds": 1, "numbers": [1, 2, false], "here": false, "mine": false}]
	var full := []
	shown.filled = func() -> void: full.append(shown.rows.size())
	root.add_child(shown)
	shown.open("à ne pas dire")
	shown.focus_first()
	for index in range(4):
		await process_frame
	check(shown.rows.keys() == ["", "exemple/Mon jeu", "exemple/Famille", "exemple/Famille/Une"] and full == [4], "examples: these lines and no real instance, then it says that it is filled")
	check(shown.rows["exemple/Mon jeu"].under.text == "Dernière version du jeu jouée : 0.9.9 · instance n° 1 · 4 mondes" and shown.rows[""].under.text.ends_with("0.1.3.5 · 5 mondes") and shown.rows["exemple/Famille"].under.text == "Dossier · 1 instance", "each with what it is said to hold")
	check(shown.rows["exemple/Famille/Une"].under.text.contains("instance n° 1 · ") and not shown.rows["exemple/Famille/Une"].under.text.contains("bureau"), "last opened by a 0.1.3.5: the number of its desk is not shown")
	check(shown.rows["exemple/Mon jeu"].here and not shown.rows["exemple/Mon jeu"].has("enter") and not shown.rows[""].here and root.gui_get_focus_owner() == shown.rows["exemple/Mon jeu"].row, "« Tu es ici » on the one that says it")
	shown.toggle("exemple/Famille")
	check(shown.rows.size() == 4 and shown._counter == null and shown._to_count.is_empty() and Instances.news == said and shown.status.text == "Organisation des instances : %d" % Instances.LAYOUT, "nothing is counted, folded or said")
	check(files(trial) == before, "not a file has changed")
	Instances.news = ""
	shown.free()
	page.free()

# --- Ouvrir le jeu ---

func _check_new_player() -> void:
	player("n")
	open_program()
	var mine := Instances.root.path_join("Mon jeu")
	check(Instances.here == mine and Instances.chosen == mine and not Instances.alone, "a new player: straight into « Mon jeu »")
	check(Instances.after.is_empty() and Instances.news.is_empty() and not Instances.old_worlds_left(), "no question: there is no old world")
	check(names() == ["Mon jeu"] and kept().vue == current and kept().choisie == "Mon jeu", "one instance, no draft left, and this version is known")
	check(ProjectSettings.globalize_path("user://x").begins_with(Instances.common.path_join("launcher/liens")), "the game reads its data")
	check(text(Instances.common.path_join(Instances.WARNING)).contains("anciennes versions du jeu"), "the text left in the OrbMeka folder says what it is for")
	open_program()
	check(Instances.here == mine and names() == ["Mon jeu"], "opened again: the same one")

func _check_old_player() -> void:
	var common := player("o")
	old_worlds(5)
	put(common.path_join("parametres/video.json"), "{}")
	Instances.common = common
	var before := old_files()
	open_program()
	var mine := Instances.here
	check(mine.get_file() == "Mon jeu" and Instances.after == Instances.OLD_WORLDS and Instances.old_worlds_left(), "worlds in the OrbMeka folder: « Mon jeu », then the question")
	check(old_files() == before, "nothing changes in the OrbMeka folder")
	open_program()
	check(Instances.here == mine and Instances.after == Instances.OLD_WORLDS, "closed without an answer: asked again")
	Instances.answer_old_worlds("plus_tard")
	open_program()
	check(Instances.after.is_empty() and Instances.old_worlds_left(), "« Plus tard »: never asked again by itself, the button stays in Mes mondes")
	Instances.answer_old_worlds("copies")
	check(not Instances.old_worlds_left(), "all copied: no button")
	# Une liste illisible n'est pas « aucun monde ».
	Instances._note(mine, {Instances.OLD_WORLDS_KEY: ""})
	for file: String in Instances.LISTS:
		put(Instances.common.path_join(file), "{abîmé")
	open_program()
	check(Instances.after == Instances.OLD_WORLDS and Instances.worlds_in("").unsure, "unreadable lists: not taken for « no world »")

func _check_other_ways() -> void:
	# Lancé par une 0.1.3.5 dans le jeu principal : sa note, et rien dans ORBMEKA_INSTANCE.
	var common := player("p")
	old_worlds(1)
	var playing := common.path_join("launcher").path_join(Page.MAIN_PLAYING_FILE)
	put(playing, JSON.stringify({"programme": OS.get_process_id(), "version": current}))
	put(common.get_base_dir().path_join(Instances.FOLDER).path_join(Instances.CHOICE), JSON.stringify({"choisie": "", "jouee": current, "programme": "0.1.3.5", "inconnu": 7}))
	OS.set_environment(Instances.GIVEN_COMMON, common)
	OS.set_environment(Instances.GIVEN_INSTANCE, "")
	open_program()
	var mine := Instances.here
	check(mine.get_file() == "Mon jeu" and Instances.after == Instances.OLD_WORLDS and Instances.common == common, "launched by 0.1.3.5 in the main game: « Mon jeu », never the OrbMeka worlds")
	check(FileAccess.file_exists(playing) and OS.get_environment(Instances.GIVEN_COMMON).is_empty() and kept().inconnu == 7.0, "its note waits for it, and what this version does not know stays")
	# La dernière choisie.
	var other := Instances.create("", "Autre", current)
	Instances.choose(other)
	open_program()
	check(Instances.here == other and Instances.after.is_empty(), "opened by itself: the last instance chosen")
	Instances.choose("")
	check(Instances.here.is_empty() and not Instances.opens_here(), "« Anciennes versions du jeu » chosen: this program opens no world")
	open_program()
	check(Instances.here == mine, "and the next start is in « Mon jeu »")
	Instances.choose(other)
	var program := other.path_join(Instances.VERSIONS).path_join(current).path_join("OrbMeka.exe")
	put(program, "programme")
	Instances.choose(mine)
	# Jamais ouverte sur ce PC : « Mon jeu », même si une autre était choisie.
	Instances.choose(other)
	Instances._keep({"vue": "0.1.3.5"})
	open_program()
	check(Instances.here == mine and kept().vue == current, "a version never opened on this PC starts in « Mon jeu »")
	Instances.choose(other)
	forget()
	Instances.common = common
	DirAccess.rename_absolute(other, other + " partie")
	DirAccess.remove_absolute((other + " partie").path_join(Instances.NOTE))
	open_program()
	check(Instances.here == mine, "the last one is gone: « Mon jeu »")
	DirAccess.rename_absolute(other + " partie", other)
	put(other.path_join(Instances.NOTE), JSON.stringify({"version": current, "rangement": 1}))
	# Un double-clic dans une instance.
	forget()
	OS.set_environment("APPDATA", common.trim_suffix("/" + Instances.TAIL).replace("/", "\\"))
	Instances.program_path = program
	Instances.begin()
	check(Instances.here == other and Instances.after.is_empty(), "double-clicked in an instance: that one")
	Instances._note(other, {"version": "0.1.3.99"})
	forget()
	OS.set_environment("APPDATA", common.trim_suffix("/" + Instances.TAIL).replace("/", "\\"))
	Instances.program_path = program
	Instances.begin()
	check(Instances.chosen == other and Instances.here.is_empty() and Instances.after == Instances.OWN, "last played in another version: asked")
	# L'instance annoncée n'est plus là : jamais rien au bout de son vieux lien.
	var link := Instances.home_of(other)
	Instances.choose(mine)
	forget()
	OS.set_environment(Instances.GIVEN_COMMON, common)
	OS.set_environment(Instances.GIVEN_INSTANCE, other + " ailleurs")
	OS.set_environment("APPDATA", link.replace("/", "\\"))
	Instances.begin()
	check(Instances.common == common and Instances.here == mine and not DirAccess.dir_exists_absolute(link.path_join("Godot/app_userdata/OrbMeka-bureau")), "launched in an instance that has moved: « Mon jeu », in the usual place")

func _check_versions() -> void:
	player("v")
	open_program()
	var mine := Instances.here
	var other := Instances.create("", "Autre", current)
	Instances.choose(other)
	open_program("0.1.3.99")
	check(Instances.chosen == mine and Instances.here.is_empty() and Instances.after == Instances.UPGRADE, "a newer program: « Mon jeu » passes to its version by itself")
	check(Instances.version_of(mine) == current and not Instances.opens_here(Instances.here), "not before its worlds are copied, and no world opens meanwhile")
	open_program("0.1.3.99")
	check(Instances.after == Instances.UPGRADE, "closed before: tried again")
	Instances._note(mine, {"version": "0.1.3.99"})
	open_program()
	check(Instances.chosen == mine and Instances.here.is_empty() and Instances.after == Instances.OWN, "an older program: asked first")
	check(names().size() == 2, "never a second « Mon jeu »")

# Sa fiche abîmée, tenue ou effacée : jamais une deuxième « Mon jeu », vide, à côté de la vraie.
func _check_lost_note() -> void:
	for how: String in ["zeros", "cut", "gone"]:
		player("n-" + how)
		old_worlds(1)
		open_program()
		var mine := Instances.here
		Instances.answer_old_worlds("copies")
		put(mine.path_join("mondes/Vallée/monde.json"), "le sien")
		put(mine.path_join("parametres/essai.txt"), "le sien")
		var note := mine.path_join(Instances.NOTE)
		forget()
		match how:
			"zeros":
				var file := FileAccess.open(note, FileAccess.WRITE)
				var zeros := PackedByteArray()
				zeros.resize(200)
				file.store_buffer(zeros)
				file.close()
			"cut":
				put(note, text(note).left(20))
			"gone":
				DirAccess.remove_absolute(note)
		Instances.common = trial.path_join("n-" + how).path_join(Instances.TAIL)
		open_program("0.1.3.99")
		check(names() == ["Mon jeu"] and Instances.default_instance() == mine and Instances.chosen == mine, "its note is lost (%s): the same « Mon jeu », never a second one: %s" % [how, names()])
		check(Instances.after == Instances.UPGRADE and Instances.unsure(mine) and Instances.here.is_empty() and not Instances.opens_here(), "its worlds are copied before this program opens them (%s)" % how)
		open_program("0.1.3.99")
		check(Instances.after == Instances.UPGRADE and Instances.here.is_empty(), "closed before: the same again (%s)" % how)
		check(note_of(mine).get(Instances.MINE_KEY) == true and note_of(mine).rangement == 1.0 and Instances.old_worlds_answer() == "choisis", "its note is written again, and the old worlds are not asked about again (%s)" % how)
		check(text(mine.path_join("mondes/Vallée/monde.json")) == "le sien" and text(mine.path_join("parametres/essai.txt")) == "le sien", "its worlds and settings do not move (%s)" % how)

# Un fichier plein de zéros : courant coupé pendant qu'il s'écrivait.
func zeros(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	var words := PackedByteArray()
	words.resize(200)
	file.store_buffer(words)
	file.close()

# Un autre programme qui ne laisse personne lire ces fichiers, jusqu'à let_go.
func hold(paths: Array) -> int:
	var sign := trial.path_join("tenu.txt")
	DirAccess.remove_absolute(sign)
	var list := ", ".join(paths.map(func(path: String) -> String: return "'%s'" % path.replace("/", "\\").replace("'", "''")))
	var pid := OS.create_process("powershell.exe", ["-NoProfile", "-Command", "$all = @(%s) | ForEach-Object { [IO.File]::Open($_, 'Open', 'ReadWrite', 'None') }; Set-Content -LiteralPath '%s' 'oui'; Start-Sleep 60" % [list, sign.replace("/", "\\").replace("'", "''")]])
	var start := Time.get_ticks_msec()
	while not FileAccess.file_exists(sign) and Time.get_ticks_msec() - start < 20000:
		OS.delay_msec(20)
	return pid

func let_go(pid: int) -> void:
	OS.kill(pid)
	OS.delay_msec(300)

# Un joueur avec « Mon jeu » et un monde dedans. Rien n'est ouvert ensuite.
func with_mine(name: String) -> String:
	var common := player(name)
	open_program()
	var mine := Instances.here
	Instances.answer_old_worlds("copies")
	put(mine.path_join("mondes/Vallée/monde.json"), "le sien")
	forget()
	Instances.common = common
	return mine

# Ce qui peut encore arriver à sa fiche, trouvé par la relecture : toujours la même « Mon jeu », et son monde.
func _check_lost_more() -> void:
	var same := func(mine: String, label: String) -> void:
		check(names() == [mine.get_file()] and Instances.default_instance() == mine and Instances.chosen == mine and text(mine.path_join("mondes/Vallée/monde.json")) == "le sien", label + ": %s, %s" % [names(), Instances.chosen.get_file()])
	var choice := func(mine: String) -> String: return mine.get_base_dir().path_join(Instances.CHOICE)
	# 1. Les deux fiches abîmées ensemble.
	var mine := with_mine("l1")
	zeros(mine.path_join(Instances.NOTE))
	zeros(choice.call(mine))
	open_program("0.1.3.99")
	same.call(mine, "both notes are lost")
	check(kept().get("mon_jeu") == "Mon jeu" and note_of(mine).get(Instances.MINE_KEY) == true and Instances.after == Instances.UPGRADE, "both are written again, and its worlds are copied first")
	# 2. Refaite sans sa marque par une 0.1.3.5.
	mine = with_mine("l2")
	put(mine.path_join(Instances.NOTE), JSON.stringify({"version": current, "rangement": 1, "launcher": 2}))
	open_program("0.1.3.99")
	same.call(mine, "its mark is gone, written again by 0.1.3.5")
	check(note_of(mine).get(Instances.MINE_KEY) == true and Instances.after == Instances.UPGRADE, "its mark is back")
	# À la Poubelle : une instance refaite sous son nom n'est pas elle.
	mine = with_mine("l2b")
	open_program()
	var other := Instances.create("", "Autre", current)
	Instances.choose(other)
	check(Instances.trash(mine) and kept().get("mon_jeu") == "", "in the Bin: no longer noted (%s)" % Instances.last_error)
	var named := Instances.create("", "Mon jeu", current)
	check(Instances.default_instance().is_empty(), "another one made with its name is not it: %s" % named.get_file())
	# 3. Tenue pendant qu'elle change de version : refusé, rien n'est récrit.
	mine = with_mine("l3")
	open_program()
	var before := text(mine.path_join(Instances.NOTE))
	var pid := hold([mine.path_join(Instances.NOTE)])
	check(Instances.set_version(mine, "0.1.3.99").is_empty() and Instances.last_error.contains("tient la fiche"), "held while its version changes: refused, and said: " + Instances.last_error)
	check(not Instances._note(mine, {"essai": 1}), "held: nothing is added either")
	let_go(pid)
	check(text(mine.path_join(Instances.NOTE)) == before and note_of(mine).get(Instances.MINE_KEY) == true and not str(note_of(mine).get("creation")).is_empty(), "nothing of it is lost")
	check(Instances.set_version(mine, "0.1.3.99") == mine and note_of(mine).version == "0.1.3.99" and note_of(mine).get(Instances.MINE_KEY) == true, "free again: it changes, with all it said")
	# 4. Seul celui d'à côté, entier mais tenu.
	mine = with_mine("l4")
	DirAccess.rename_absolute(mine.path_join(Instances.NOTE), mine.path_join(Instances.NOTE + ".tmp"))
	pid = hold([mine.path_join(Instances.NOTE + ".tmp")])
	open_program("0.1.3.99")
	check(names() == ["Mon jeu"] and Instances.here.is_empty() and not Instances.alone and Instances.after == "instances" and Instances.news.contains("tient la fiche"), "only its .tmp, held: nothing opens instead, and it is said: " + Instances.news)
	let_go(pid)
	open_program("0.1.3.99")
	same.call(mine, "free again")
	# Les deux fiches tenues : pareil.
	mine = with_mine("l4b")
	pid = hold([mine.path_join(Instances.NOTE), choice.call(mine)])
	open_program("0.1.3.99")
	check(names() == ["Mon jeu"] and Instances.default_instance() == mine, "both notes are held: never a second one")
	let_go(pid)
	check(note_of(mine).get(Instances.MINE_KEY) == true and kept().get("mon_jeu") == "Mon jeu" and kept().has("choisie"), "and nothing they said is lost: %s" % kept())
	# 5. Effacée, sans aucun monde dans mondes/.
	for inside: String in ["parametres/essai.txt", "mondes-copies/Vieux/copies.json", "copie-des-mondes/Vieux/copies.json", "mondes-securises/Trésor/monde.json"]:
		mine = with_mine("l5" + inside.left(9))
		DirAccess.remove_absolute(mine.path_join("mondes/Vallée/monde.json"))
		DirAccess.remove_absolute(mine.path_join("mondes/Vallée"))
		put(mine.path_join(inside), "le sien")
		DirAccess.remove_absolute(mine.path_join(Instances.NOTE))
		open_program("0.1.3.99")
		check(names() == ["Mon jeu"] and Instances.chosen == mine and text(mine.path_join(inside)) == "le sien", "no note and no world, but %s: the same one" % inside)
	# 6. Renommée dans l'explorateur, sa fiche abîmée.
	mine = with_mine("l6")
	zeros(mine.path_join(Instances.NOTE))
	DirAccess.rename_absolute(mine, mine.get_base_dir().path_join("À moi"))
	mine = mine.get_base_dir().path_join("À moi")
	open_program("0.1.3.99")
	same.call(mine, "renamed, its note lost")
	# 7. Une autre instance, jamais jouée, sa fiche abîmée : ses mondes d'abord copiés.
	mine = with_mine("l7")
	open_program()
	other = Instances.create("", "Autre", current)
	put(other.path_join("mondes/Lac/monde.json"), "le sien")
	zeros(other.path_join(Instances.NOTE))
	check(Instances.unsure(other) and not Instances.opens_here(other), "another one, its note lost: not opened before its worlds are copied")
	Instances.choose(other)
	check(Instances.here.is_empty() and Instances.chosen == other and Instances.unsure(other), "chosen: still not opened, and it does not forget why")
	check(Instances.set_version(other, current) == other and Instances.opens_here(other) and not Instances.unsure(other), "passed to this version: opened as usual")
	# Sans aucun monde, il n'y a rien à perdre.
	var empty := Instances.create("", "Vide", current)
	zeros(empty.path_join(Instances.NOTE))
	check(not Instances.unsure(empty) and Instances.opens_here(empty), "with no world in it, nothing to copy")
	# 8. Coupée : ce qui s'y lit encore compte ; en zéros : la plus récente ouverte ici.
	for how: String in ["cut", "zeros"]:
		mine = with_mine("l8" + how)
		open_program("0.1.3.99")
		Instances.set_version(mine, "0.1.3.99")
		put(mine.path_join("launcher/versions-jouees.json"), JSON.stringify([current]))
		if how == "cut":
			put(mine.path_join(Instances.NOTE), text(mine.path_join(Instances.NOTE)).strip_edges().trim_suffix("}"))
		else:
			zeros(mine.path_join(Instances.NOTE))
		open_program()
		check(Instances.version_of(mine) == "0.1.3.99" and Instances.here.is_empty() and Instances.after == Instances.OWN, "its note is lost (%s): an older program still asks first: %s" % [how, Instances.version_of(mine)])
	mine = with_mine("l8r")
	put(mine.path_join(Instances.NOTE), '{"version": "0.1.9", "rangement": 2, "launcher": 9, "anciennes')
	Instances.common = mine.get_base_dir().get_base_dir().get_base_dir().path_join("OrbMeka")
	check(Instances.layout_of(mine) == 2 and not Instances._is_marked(mine), "cut, arranged by a newer launcher: still said")

# « Mon jeu » déplacée, effacée ou copiée dans l'explorateur : la dernière jouée s'ouvre, et ce qui manque est dit, une seule fois.
func _check_moved_away() -> void:
	# Sortie du dossier des instances.
	var mine := with_mine("j1")
	OS.set_environment("APPDATA", trial.path_join("j1").replace("/", "\\"))
	old_worlds(1)
	var top := mine.get_base_dir()
	DirAccess.rename_absolute(mine, top.get_base_dir().path_join("Mon jeu"))
	open_program()
	check(names() == ["Mon jeu"] and Instances.here == mine and Instances.after == "instances" and Instances.news.contains("Une nouvelle, vide") and Instances.news.contains("sous un autre nom"), "moved out in the explorer: a new one, and it is said before anything else: " + Instances.news)
	open_program()
	check(Instances.news.is_empty() and Instances.after == Instances.OLD_WORLDS, "once; then the old worlds are offered")
	forget()
	DirAccess.rename_absolute(top.get_base_dir().path_join("Mon jeu"), top.path_join("Retrouvée"))
	Instances.common = trial.path_join("j1").path_join(Instances.TAIL)
	open_program()
	check(Instances.here == mine and Instances.news.is_empty() and Instances.is_instance(top.path_join("Retrouvée")) and text(top.path_join("Retrouvée/mondes/Vallée/monde.json")) == "le sien", "put back under another name, as it says: it is there, with its world")
	# Son contenu, posé directement dans le dossier des instances.
	mine = with_mine("j2")
	top = mine.get_base_dir()
	for name: String in names(mine) + Folders.names_in(mine, true):
		DirAccess.rename_absolute(mine.path_join(name), top.path_join(name))
	DirAccess.remove_absolute(mine)
	open_program()
	check(Instances.here == mine and Instances.after == "instances" and Instances.news.contains("posé directement") and Instances.news.contains("« copie-des-mondes »") and text(top.path_join("mondes/Vallée/monde.json")) == "le sien", "its content beside the instances: said, and nothing moves by itself: " + Instances.news)
	# Copiée, jouée encore, puis renommée : pas la vieille copie.
	mine = with_mine("j3")
	top = mine.get_base_dir()
	var copy := top.path_join("Mon jeu - Copie")
	copy_all(mine, copy)
	OS.delay_msec(2100)
	put(mine.path_join("mondes/Château/monde.json"), "{\"nom\": \"Château\"}")
	DirAccess.rename_absolute(mine, top.path_join("Partie"))
	open_program()
	check(Instances.here == top.path_join("Partie") and Instances.after == "instances" and Instances.news.contains("« Partie »") and Instances.news.contains("« Mon jeu - Copie »"), "copied, played again, then renamed: the last one played, and it is said: " + Instances.news)
	open_program()
	check(Instances.here == top.path_join("Partie") and Instances.news.is_empty() and Instances.after.is_empty(), "once")
	# Il ne reste que la copie.
	Instances.choose("")
	DirAccess.rename_absolute(top.path_join("Partie"), top.get_base_dir().path_join("Partie"))
	open_program()
	check(Instances.here == copy and Instances.after == "instances" and Instances.news.contains("sa copie"), "only its copy is left: opened, and said: " + Instances.news)
	# Renommée et rangée : c'est bien elle, rien à dire.
	mine = with_mine("j4")
	top = mine.get_base_dir()
	DirAccess.make_dir_recursive_absolute(top.path_join("Rangées"))
	DirAccess.rename_absolute(mine, top.path_join("Rangées/À moi"))
	open_program()
	check(Instances.here == top.path_join("Rangées/À moi") and Instances.news.is_empty() and Instances.after.is_empty(), "renamed and put in a folder: opened, nothing to say")
	# Partie, et une autre instance a sa fiche abîmée : jamais prise pour elle.
	for how: String in ["zeros", "cut"]:
		mine = with_mine("j5" + how)
		open_program()
		var other := Instances.create("", "Vieille", "0.1.2.6")
		put(other.path_join("mondes/Ferme/monde.json"), "le sien")
		var note := text(other.path_join(Instances.NOTE))
		forget()
		DirAccess.rename_absolute(mine, mine.get_base_dir().get_base_dir().path_join("Mon jeu"))
		if how == "zeros":
			zeros(other.path_join(Instances.NOTE))
		else:
			put(other.path_join(Instances.NOTE), note.left(note.length() / 2))
		note = text(other.path_join(Instances.NOTE))
		Instances.common = trial.path_join("j5" + how).path_join(Instances.TAIL)
		open_program()
		check(Instances.here == mine and Instances.mine_moved() and text(other.path_join(Instances.NOTE)) == note and not Folders.once(other), "another one, its note lost (%s): not taken for it, nothing changes in it" % how)

# Comme l'explorateur : tout le dossier d'une instance, copié à la place de son lien.
func double(mine: String) -> String:
	var link := Instances._link_of(mine)
	DirAccess.remove_absolute(link)
	copy_all(mine, link)
	return link

func copy_all(from: String, to: String) -> void:
	DirAccess.make_dir_recursive_absolute(to)
	var dir := DirAccess.open(from)
	for name in dir.get_files():
		DirAccess.copy_absolute(from.path_join(name), to.path_join(name))
	for name in dir.get_directories():
		if not dir.is_link(name):
			copy_all(from.path_join(name), to.path_join(name))

# Une sauvegarde de toutes les données, remise en place par l'explorateur : il copie ce qu'il y a derrière les liens, et le lien d'une instance est alors un
# vrai dossier. On n'y joue jamais ; ce qui y a été joué (0.1.3.3 à 0.1.3.5) devient une instance, à côté.
func _check_restored() -> void:
	# 1. Rien de plus dedans : mis de côté, et le lien revient.
	var mine := with_mine("r1")
	var link := double(mine)
	var aside := mine.get_base_dir().get_base_dir().get_base_dir().path_join(Instances.ASIDE)
	open_program()
	check(names() == ["Mon jeu"] and Instances.here == mine and Instances._is_link(link), "a backup put back: played in the instance, by its link again")
	put(ProjectSettings.globalize_path(link).path_join("mondes/Vallée/joueur.json"), "tour 50")
	check(text(mine.path_join("mondes/Vallée/joueur.json")) == "tour 50", "what is played there is in the instance")
	var kept := DirAccess.get_directories_at(aside)
	check(kept.size() == 1 and text(aside.path_join(kept[0]).path_join("mondes/Vallée/monde.json")) == "le sien" and Instances.news.contains(Instances.ASIDE) and Instances.after.is_empty(), "its double is kept aside, and said: " + Instances.news)
	open_program()
	check(DirAccess.get_directories_at(aside).size() == 1 and Instances.news.is_empty(), "once")
	# 2. Une 0.1.3.5 y a joué, et y a fait un monde.
	mine = with_mine("r2")
	link = double(mine)
	put(link.path_join("mondes/Vallée/joueur.json"), "tour 50")
	put(link.path_join("mondes/Neuf/monde.json"), "neuf")
	open_program()
	var found := mine.get_base_dir().path_join("Mon jeu (retrouvée)")
	check(names() == ["Mon jeu", "Mon jeu (retrouvée)"] and Instances.here == mine and Instances._is_link(link), "played by an older version: a second instance, beside: %s" % [names()])
	check(text(found.path_join("mondes/Vallée/joueur.json")) == "tour 50" and text(found.path_join("mondes/Neuf/monde.json")) == "neuf" and not FileAccess.file_exists(mine.path_join("mondes/Neuf/monde.json")), "with all that was played; the first one did not change")
	check(Instances.default_instance() == mine and not Instances._is_marked(found) and Instances._is_marked(mine), "never two « Mon jeu »")
	check(Instances.after == "instances" and Instances.news.contains("Mon jeu (retrouvée)"), "shown, and said: " + Instances.news)
	check(not Instances.address(found).is_empty() and Instances._is_link(Instances._link_of(found)) and Instances.version_of(found) == current, "it opens like any other")
	# Encore une sauvegarde remise en place : un autre nom, rien n'est remplacé.
	link = double(mine)
	put(link.path_join("mondes/Vallée/joueur.json"), "tour 70")
	open_program()
	check(names().size() == 3 and text(found.path_join("mondes/Vallée/joueur.json")) == "tour 50" and text(found + " (2)/mondes/Vallée/joueur.json") == "tour 70", "again: another name, nothing is replaced: %s" % [names()])
	# 3. Renommée depuis, puis supprimée : son double, plus relié à rien, revient quand même.
	mine = with_mine("r3")
	link = double(mine)
	put(link.path_join("mondes/Vallée/joueur.json"), "tour 50")
	DirAccess.rename_absolute(mine, mine.get_base_dir().path_join("Ma partie"))
	open_program()
	check(text(mine.get_base_dir().path_join("Ma partie (retrouvée)/mondes/Vallée/joueur.json")) == "tour 50" and not DirAccess.dir_exists_absolute(link), "the instance renamed since: found by its date: %s" % [names()])
	mine = with_mine("r4")
	open_program()
	var other := Instances.create("", "Aventure", current)
	put(other.path_join("mondes/Île/monde.json"), "le sien")
	# Faite un autre jour que « Mon jeu » : la date dit de laquelle il est le double.
	Instances._note(other, {"creation": "2026-12-01T10:00:00"})
	link = double(other)
	DirAccess.rename_absolute(other, trial.path_join("jetée"))
	open_program()
	check(text(mine.get_base_dir().path_join("Retrouvée/mondes/Île/monde.json")) == "le sien", "the instance is gone: its worlds come back: %s" % [names()])
	# 4. Un programme joue encore dans le double : rien ne bouge, c'est dit, et aucun autre monde ne s'ouvre à la place.
	mine = with_mine("r5")
	link = double(mine)
	put(link.path_join("mondes/Vallée/joueur.json"), "tour 50")
	var playing := FileAccess.open(link.path_join("mondes/Vallée/joueur.json"), FileAccess.READ)
	open_program()
	check(names() == ["Mon jeu"] and Instances.here.is_empty() and not Instances.alone and Instances.after == "instances" and Instances.news.contains("ferme toutes les fenêtres"), "its double is open: nothing opens instead, and it is said: " + Instances.news)
	playing = null
	open_program()
	check(Instances.here == mine and text(mine.get_base_dir().path_join("Mon jeu (retrouvée)/mondes/Vallée/joueur.json")) == "tour 50", "closed: found, and « Mon jeu » opens")

func _check_window() -> void:
	player("w")
	old_worlds(1)
	open_program()
	var mine := Instances.here
	forget()
	Instances.common = mine.get_base_dir().get_base_dir().get_base_dir().path_join("OrbMeka")
	var window := window_in(mine)
	open_program()
	check(Instances.here.is_empty() and Instances.after == "instances" and Instances.news.contains("autre fenêtre"), "open in another window: said on the Instances page")
	check(Instances.chosen == mine and not Instances.opens_here(Instances.here) and names() == ["Mon jeu"], "nothing opens instead, neither the OrbMeka worlds nor a second « Mon jeu »")
	window = null
	check(Instances.choose(mine) and Instances.here == mine, "closed there: « Jouer » enters it")

func _check_refused() -> void:
	# Un disque sans liens : un fichier à la place de leur dossier.
	var common := player("r")
	old_worlds(1)
	put(common.path_join("launcher/liens"), "")
	open_program()
	check(Instances.alone and Instances.here.is_empty() and Instances.chosen.is_empty() and Instances.opens_here() and Instances.opens_here(Instances.here), "Windows refuses the links: the game opens as before, in the OrbMeka folder")
	check(Instances.after == "instances" and Instances.news.contains("Windows") and names().is_empty(), "said, and nothing half made is left: " + str(names()))
	check(Instances.version_of("") == current, "with this version of the game")
	open_program()
	check(Instances.alone and Instances.after.is_empty(), "said only once")
	DirAccess.remove_absolute(common.path_join("launcher/liens"))
	open_program()
	check(not Instances.alone and Instances.here.get_file() == "Mon jeu" and Instances.after == Instances.OLD_WORLDS, "allowed again: « Mon jeu »")
	check(Instances.news.is_empty(), "and nothing else: these worlds are about to be offered")
	# Refusés plus tard, une fois tous les anciens mondes copiés : ce qui est joué alors dans le dossier OrbMeka n'est pas dans « Mon jeu ».
	Instances.answer_old_worlds("copies")
	var links := common.path_join("launcher/liens")
	DirAccess.rename_absolute(links, links + " ailleurs")
	put(links, "")
	open_program()
	var refused := Instances.alone and names() == ["Mon jeu"] and not Instances.news.is_empty()
	DirAccess.remove_absolute(links)
	DirAccess.rename_absolute(links + " ailleurs", links)
	open_program()
	check(refused and Instances.here.get_file() == "Mon jeu" and Instances.after == "instances" and Instances.news.contains("Anciennes versions du jeu") and not Instances.old_worlds_left(), "refused again once all are copied: what was played in the OrbMeka folder is still there, and it is said: " + Instances.news)
	open_program()
	check(Instances.after.is_empty() and Instances.news.is_empty(), "only once")
	# Un dossier interdit.
	common = player("q")
	put(common.get_base_dir().path_join("OrbMeka-bureau"), "")
	open_program()
	check(Instances.alone and Instances.opens_here() and not Instances.news.is_empty(), "nowhere to put it: the game opens too")

# OrbMeka tué pendant qu'il préparait « Mon jeu » : ce qui reste s'en va à une prochaine ouverture, même si elle existe déjà.
func _check_drafts() -> void:
	var common := player("k")
	open_program()
	var draft := func(name: String) -> String:
		var path := Instances.root.path_join(Instances.DRAFT + name)
		put(path.path_join("parametres/video.json"), "{}")
		put(path.path_join("mondes/dossier.json"), "{}")
		return path
	var left: String = draft.call("11")
	put(left.path_join(Instances.NOTE), "{}")
	# Tué avant même d'écrire sa note.
	var bare: String = draft.call("12")
	var world: String = draft.call("13")
	put(world.path_join("mondes/Gardé/monde.json"), "{}")
	var copies: String = draft.call("18")
	put(copies.path_join("copie-des-mondes/Gardé/une copie/monde.json"), "{}")
	var linked: String = draft.call("14")
	var away := trial.path_join("ailleurs")
	put(away.path_join("à moi.txt"), "à moi")
	Instances._link(linked.path_join("shader_cache"), away)
	var outside := Instances.root.path_join(Instances.DRAFT + "15")
	Instances._link(outside, away)
	for path: String in [left, bare, world, copies, linked]:
		grow_old(path)
	var starting: String = draft.call("16")
	put(starting.path_join(Instances.NOTE), "{}")
	var empty := Instances.root.path_join(Instances.DRAFT + "17")
	DirAccess.make_dir_absolute(empty)
	open_program()
	check(Instances.here.get_file() == "Mon jeu" and not DirAccess.dir_exists_absolute(left) and not DirAccess.dir_exists_absolute(bare), "what a killed program left is removed at the next start, « Mon jeu » already there")
	check(DirAccess.dir_exists_absolute(starting) and FileAccess.file_exists(starting.path_join("parametres/video.json")) and DirAccess.dir_exists_absolute(empty), "never the one of a program that is starting, even before its note")
	check(text(world.path_join("mondes/Gardé/monde.json")) == "{}" and FileAccess.file_exists(world.path_join("parametres/video.json")), "never one with a world in it")
	check(text(copies.path_join("copie-des-mondes/Gardé/une copie/monde.json")) == "{}", "nor one with the copies of a world")
	check(not DirAccess.dir_exists_absolute(linked) and text(away.path_join("à moi.txt")) == "à moi" and DirAccess.dir_exists_absolute(outside), "a link of Windows: the link alone, never through it")
	DirAccess.remove_absolute(outside)
	for path: String in [starting, empty]:
		grow_old(path)
	Instances.make_default()
	check(names().filter(func(name: String) -> bool: return name.begins_with(".")) == [Instances.DRAFT + "13", Instances.DRAFT + "18"] and Instances.common == common, "later, they go too")

# --- Deux programmes au même moment ---

# L'autre programme : il s'ouvre à l'heure dite, dit où il est, et attend un peu.
func _open_together(args: PackedStringArray) -> void:
	var at := float(args[args.find(TOGETHER) + 1])
	while Time.get_unix_time_from_system() < at:
		OS.delay_msec(1)
	Instances.begin()
	put(args[args.find(TOGETHER) + 2], JSON.stringify({"here": Instances.here, "chosen": Instances.chosen, "alone": Instances.alone, "after": Instances.after}))
	await wait_for(func() -> bool: return FileAccess.file_exists(args[args.find(TOGETHER) + 2] + ".fini"), 15000)
	quit()

func _check_together() -> void:
	for turn in range(3):
		var common := player("t%d" % turn)
		DirAccess.make_dir_recursive_absolute(common.path_join("logs"))
		var at := Time.get_unix_time_from_system() + 4.0
		var said := trial.path_join("autre%d.json" % turn)
		var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/mon_jeu_test.gd", "--", TOGETHER, "%f" % at, said])
		while Time.get_unix_time_from_system() < at:
			OS.delay_msec(1)
		open_program()
		await wait_for(func() -> bool: return FileAccess.file_exists(said) and not Folders.read(said).is_empty(), 15000)
		var other := Folders.read(said)
		var mine := Instances.root.path_join("Mon jeu")
		check(names() == ["Mon jeu"] and not Instances.alone and other.get("alone") == false, "two programs in the same second: one « Mon jeu » (%s)" % str(names()))
		var inside := [Instances.here, other.get("here")]
		check(inside.count(mine) == 1 and inside.count("") == 1 and Instances.chosen == mine and other.get("chosen") == mine, "only one of them is in it, the other says why: " + str(inside.map(func(path: Variant) -> String: return str(path).get_file())))
		put(said + ".fini", "")
		await wait_for(func() -> bool: return not OS.is_process_running(pid), 15000)

# --- La question, et la copie ---

func _make_page() -> void:
	page = Page.new()
	page.online = false
	page.run_version = func(_version: String) -> int: return -1
	page.note_open = func(_note: String) -> bool: return false
	page.worlds_index = Instances.index_of(Instances.chosen)
	opened = []
	page.instance_chosen.connect(func(moved: bool, then: String) -> void: opened.append([moved, then]))
	root.add_child(page)

func ask() -> void:
	page.ask_old_worlds(func() -> void: opened.append("then"))
	await idle()

# Les gros boutons de la question.
func choices() -> Array:
	return page.worlds.rows.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return not button.is_queued_for_deletion())

# Le texte sous ces boutons.
func said() -> String:
	return page.worlds.rows.get_child(-1).text

func press(start: String) -> bool:
	for button: Button in page.worlds.find_children("*", "Button", true, false):
		if not button.is_queued_for_deletion() and (button.accessibility_name if button.text.is_empty() else button.text).begins_with(start):
			if button.toggle_mode:
				button.button_pressed = true
			button.pressed.emit()
			return true
	return false

# Les mondes de « Mon jeu » : {nom: dossier où il est rangé}.
func worlds_here() -> Dictionary:
	var result := {}
	for each: Dictionary in Copies.entries(Instances.index_of(Instances.here), true):
		result[each.item.name + (" (en double)" if result.has(each.item.name) else "")] = each.inside
	return result

func content(index: String) -> Dictionary:
	var result := {}
	for each: Dictionary in Copies.entries(index, true):
		result[each.item.id] = Copies._played_print(Copies._lines(each.folder))
	return result

const PLACES := {"Vallée": "", "Lac": "", "Château": "En famille", "Montagne": "Versions sécurisées", "Trésor": "Sécurisés"}

func _check_question() -> void:
	var common := player("a")
	var ids := old_worlds(5)
	# Des copies de sécurité : jamais comptées, jamais copiées.
	put(Catalog.new().world_folder(ids[0]).path_join("copies/une/gros.bin"), "x".repeat(300000))
	Instances.common = common
	var before := old_files()
	open_program()
	_make_page()
	await ask()
	var shown := choices().map(func(button: Button) -> String: return button.accessibility_name)
	check(page.worlds.visible and shown.size() == 3 and shown[0].begins_with("Copier tous tes mondes, 5 mondes · ") and shown[1] == "Choisir lesquels" and shown[2].begins_with("Plus tard"), "three big buttons, with how many worlds and how much room: " + str(shown))
	check(shown[0].ends_with(" Ko") and int(shown[0].get_slice("· ", 1)) < 290, "without their safety copies")
	check(choices().all(func(button: Button) -> bool: return button.find_children("*", "TextureRect", true, false)[0].texture != null) and page.worlds.safe_button == choices()[2], "each with its image; the keyboard starts on the one that changes nothing")
	check(said().contains("les originaux restent"), "and it says that the originals stay")
	# Pas assez de place.
	var space: Callable = page.space_left
	page.space_left = func(_path: String) -> int: return 100 * 1048576
	press("Copier tous")
	await idle()
	check(page.worlds.visible and page.worlds.message.text.contains("Il manque 10") and worlds_here().is_empty() and Instances.old_worlds_answer().is_empty(), "not enough room: how much is missing, and nothing starts: " + page.worlds.message.text)
	page.space_left = space
	# Une ancienne version joue avec ces mondes.
	var note := common.path_join("launcher").path_join(Page.RETURN_FILE)
	put(note, JSON.stringify({"programme": 4242, "version": "0.1.3.3"}))
	page.note_open = func(path: String) -> bool: return path == note
	press("Copier tous")
	await idle()
	check(page.worlds.visible and page.worlds.message.text.contains("encore ouverte") and worlds_here().is_empty(), "an old version is playing there: said, and nothing starts")
	page.note_open = func(_note: String) -> bool: return false
	DirAccess.remove_absolute(note)
	press("Copier tous")
	check(page.moving and page.worlds.visible and page.worlds.safe_button.text == "Arrêter", "while it copies: a bar, and a button to stop")
	await idle()
	check(opened == ["then"] and not page.worlds.visible and Instances.old_worlds_answer() == "copies" and not Instances.old_worlds_left(), "all copied: what was asked goes on, never asked again")
	check(worlds_here() == PLACES, "each world in its place: " + str(worlds_here()))
	check(content(Instances.index_of(Instances.here)) == content(common.path_join("worlds.json")), "whole, with the same identifiers")
	check(old_files() == before, "the originals: not a single file has changed")
	page.free()
	open_program()
	check(Instances.after.is_empty(), "next start: no question")

func _check_cut() -> void:
	var common := player("b")
	old_worlds(5)
	Instances.common = common
	open_program()
	_make_page()
	# Un monde abîmé au milieu : les autres se copient quand même.
	var base := common.path_join("mondes/Lac/monde.json")
	DirAccess.rename_absolute(base, base + ".caché")
	# Sa ligne ne dit pas non plus sa graine ; avec elle, sa fiche serait refaite dans la copie.
	var index := common.path_join("worlds.json")
	var listed: Dictionary = JSON.parse_string(text(index))
	for line: Dictionary in listed.worlds:
		if line.name == "Lac":
			line.erase("seed")
	put(index, JSON.stringify(listed))
	await ask()
	press("Copier tous")
	await idle()
	await idle()
	var left := PLACES.duplicate()
	left.erase("Lac")
	check(worlds_here() == left and opened.is_empty() and Instances.old_worlds_answer().is_empty(), "one fails: the others are there, whole, and it is not taken for finished")
	check(page.worlds.visible and choices()[0].accessibility_name.begins_with("Copier ton monde, 1 monde") and page.worlds.message.text.begins_with("1 monde n'a pas été copié"), "asked again, only for that one, with the reason: " + page.worlds.message.text)
	DirAccess.rename_absolute(base + ".caché", base)
	press("Copier ton monde")
	await idle()
	check(worlds_here() == PLACES and Instances.old_worlds_answer() == "copies" and opened == ["then"], "tried again: all there, none twice: " + str(worlds_here()))
	page.free()
	# Arrêté par le joueur, puis programme tué pendant la copie d'un monde.
	common = player("c")
	old_worlds(5)
	Instances.common = common
	open_program()
	_make_page()
	await ask()
	press("Copier tous")
	press("Arrêter")
	await idle()
	await idle()
	var some := worlds_here().size()
	check(some < 5 and page.worlds.visible and Instances.old_worlds_answer().is_empty() and choices()[0].accessibility_name.contains("%d mondes" % (5 - some)), "stopped: the question comes back for the others (%d copied)" % some)
	page.free()
	var mine := Instances.here
	put(mine.path_join("mondes/.en-cours/monde.json"), "{coupé")
	put(mine.path_join("mondes/En famille/.en-cours/zones/x.bin"), "coupé")
	Instances.note_copying(mine, true)
	open_program()
	check(Instances.after == Instances.OLD_WORLDS and worlds_here().size() == some, "killed in the middle of a world: asked again, the half copied one is not a world")
	_make_page()
	await ask()
	press("Copier tous")
	await idle()
	check(worlds_here() == PLACES and content(Instances.index_of(mine)) == content(common.path_join("worlds.json")) and not DirAccess.dir_exists_absolute(mine.path_join("mondes/.en-cours")), "it goes on without copying any of them twice")
	check(not Instances.numbers_of(mine)[2], "and the instance is no longer said to be unfinished")
	page.free()

func _check_choice() -> void:
	var common := player("d")
	old_worlds(5)
	Instances.common = common
	open_program()
	_make_page()
	await ask()
	press("Choisir lesquels")
	check(page.worlds.title.text.begins_with("Quels mondes") and not choices().any(func(button: Button) -> bool: return button.is_visible_in_tree() and button.text.begins_with("Mon jeu")), "the usual list, without asking where")
	press("Retour")
	check(choices().size() == 3 and choices()[0].accessibility_name.begins_with("Copier tous"), "« Retour »: the three buttons again")
	press("Choisir lesquels")
	press("Lac")
	press("Château")
	# Autre chose se finit encore : la copie attend, la question ne se referme pas pour rien.
	page._work(func() -> bool:
		OS.delay_msec(300)
		return true
	, func(_ok: bool) -> void: pass)
	press("Copier dans")
	await idle()
	check(worlds_here() == {"Lac": "", "Château": "En famille"} and Instances.old_worlds_answer() == "choisis" and opened == ["then"], "only those: " + str(worlds_here()))
	check(Instances.old_worlds_left(), "the button stays in Mes mondes for the others")
	await ask()
	check(choices()[0].accessibility_name.contains("3 mondes"), "which only offers the others")
	press("Plus tard")
	check(not page.worlds.visible and Instances.old_worlds_answer() == "choisis" and opened.size() == 2, "« Plus tard » changes nothing")
	await ask()
	press("Copier tous")
	await idle()
	check(worlds_here() == PLACES and Instances.old_worlds_answer() == "copies", "then all of them")
	await ask()
	check(choices().size() == 1 and said().contains("déjà tous copiés") and press("D'accord") and not page.worlds.visible and opened.size() == 4, "nothing left: said, then back")
	page.free()
	# Une liste illisible : ses mondes seraient oubliés sans le dire.
	common = player("e")
	old_worlds(5)
	put(common.path_join("mondes-securises.json"), "{abîmé")
	Instances.common = common
	open_program()
	_make_page()
	await ask()
	check(not choices().any(func(button: Button) -> bool: return button.accessibility_name.begins_with("Copier tous")) and said().contains("illisible"), "an unreadable list: never « all your worlds »")
	press("Plus tard")
	check(Instances.old_worlds_answer() == "plus_tard" and opened == ["then"], "« Plus tard » is kept")
	page.free()

# Un fichier d'OrbMeka récrit ("" : effacé), seulement dans le dossier d'essai : une adresse vide voudrait dire la racine du projet.
func spoil(path: String, words := "") -> void:
	if not Essais.dedans(path, trial):
		check(false, "never outside the trial folder: « %s »" % path)
	elif words.is_empty():
		DirAccess.remove_absolute(path)
	else:
		put(path, words)

# Ses lignes, changées : change(lignes) -> lignes.
func change_list(path: String, change: Callable) -> void:
	var data := Folders.read(path)
	data.worlds = change.call(data.worlds)
	spoil(path, JSON.stringify(data))

# Un monde est sur le disque, mais aucune liste ne le donne : toujours dit, et jamais « tout est copié ».
func _check_left_out() -> void:
	# worlds.json a disparu : trois mondes sur cinq.
	var common := player("f")
	old_worlds(5)
	spoil(common.path_join("worlds.json"))
	Instances.common = common
	var before := old_files()
	open_program()
	_make_page()
	await ask()
	check(choices().size() == 3 and choices()[0].accessibility_name.begins_with("Copier tous tes mondes, 2 mondes") and said().contains("3 de tes anciens mondes") and said().contains("« Réparer »") and said().contains("les originaux restent"), "a list is gone: its worlds are said, the others are still offered: " + said())
	press("Copier tous")
	await idle()
	check(worlds_here() == {"Montagne": "Versions sécurisées", "Trésor": "Sécurisés"} and Instances.old_worlds_answer() == "choisis" and Instances.old_worlds_left() and opened == ["then"], "those are copied; the button stays: " + Instances.old_worlds_answer())
	var after := old_files()
	check(after == before, "looking for them changes nothing in OrbMeka: %s" % [(before.keys() + after.keys()).filter(func(name: String) -> bool: return before.get(name) != after.get(name))])
	page.free()
	open_program()
	check(Instances.after.is_empty() and Instances.old_worlds_left(), "next start: not asked again, the button is still there")
	_make_page()
	await ask()
	check(page.worlds.visible and choices().size() == 1 and said().contains("3 de tes anciens mondes"), "the button: nothing to copy, and still said")
	press("Plus tard")
	Repair.running = func() -> Dictionary: return {}
	Repair.fix(Repair.look())
	Repair.running = Callable()
	await ask()
	check(choices().size() == 3 and choices()[0].accessibility_name.begins_with("Copier tous tes mondes, 3 mondes") and not said().contains("Réparer"), "after « Réparer », they are offered in turn: " + said())
	press("Copier tous")
	await idle()
	check(worlds_here() == PLACES and Instances.old_worlds_answer() == "copies" and not Instances.old_worlds_left(), "then all of them are there: %s" % worlds_here())
	page.free()
	# Les trois listes ont disparu.
	common = player("i")
	old_worlds(5)
	for file: String in Instances.LISTS:
		spoil(common.path_join(file))
	Instances.common = common
	open_program()
	check(Instances.after == Instances.OLD_WORLDS and Instances.worlds_in("").unsure, "no list at all: the question comes all the same")
	_make_page()
	await ask()
	check(page.worlds.visible and choices().size() == 1 and said().contains("5 de tes anciens mondes") and said().contains("« Réparer »"), "with what is on the disk: " + said())
	press("Plus tard")
	check(Instances.old_worlds_answer() == "plus_tard" and Instances.old_worlds_left() and opened == ["then"], "and the button stays")
	page.free()
	# Une ligne perdue, puis deux lignes au même identifiant : la deuxième n'est jamais copiée.
	common = player("s")
	old_worlds(5)
	var list := common.path_join("worlds.json")
	change_list(list, func(rows: Array) -> Array: return rows.filter(func(row: Dictionary) -> bool: return row.name != "Lac"))
	Instances.common = common
	open_program()
	_make_page()
	await ask()
	check(choices()[0].accessibility_name.begins_with("Copier tous tes mondes, 4 mondes") and said().contains("« Lac » n'est plus dans la liste"), "one line is lost: its world is named: " + said())
	spoil(common.path_join("mondes/Vallée bis/monde.json"), text(common.path_join("mondes/Vallée/monde.json")))
	spoil(common.path_join("mondes/Vallée bis/zones/zone_0_0_0.bin"), "une autre partie")
	change_list(list, func(rows: Array) -> Array: return rows + [rows[0].merged({"name": "Vallée bis", "folder": "Vallée bis"}, true)])
	await ask()
	check(choices()[0].accessibility_name.begins_with("Copier tous tes mondes, 4 mondes") and said().contains("2 de tes anciens mondes"), "two lines with the same identifier: the second one is said too: " + said())
	press("Copier tous")
	await idle()
	check(worlds_here().size() == 4 and Instances.old_worlds_answer() == "choisis" and Instances.old_worlds_left(), "never taken for finished")
	page.free()

# Rien de tout cela pour ce qui n'est pas un monde oublié.
func _check_no_false_alarm() -> void:
	var common := player("u")
	DirAccess.make_dir_recursive_absolute(common.path_join("mondes/Vide"))
	spoil(common.path_join("mondes/Coupé/monde.json"), "{\"id\": \"12")
	spoil(common.path_join("mondes/Sans numéro/monde.json"), "{\"nom\": \"Sans numéro\"}")
	Instances.common = common
	open_program()
	check(Instances.after.is_empty() and not Instances.old_worlds_left() and not Instances.worlds_in("").unsure, "folders that are not worlds: no question")
	common = player("x")
	var ids := old_worlds(5)
	spoil(common.path_join("mondes/Coupé/monde.json"), "{\"id\": \"12")
	# Un déplacement coupé au milieu : la ligne est dans deux listes, et une ancienne version du jeu a refait un dossier vide.
	var list := common.path_join("worlds.json")
	var moved: Dictionary = Folders.read(common.path_join("mondes-versions.json")).worlds[0]
	change_list(list, func(rows: Array) -> Array: return rows + [moved])
	spoil(common.path_join("mondes/Montagne/monde.json"), text(common.path_join("mondes-versions/Montagne/monde.json")))
	Instances.common = common
	open_program()
	_make_page()
	await ask()
	check(choices()[0].accessibility_name.begins_with("Copier tous tes mondes, 5 mondes") and not said().contains("Réparer"), "a world restarted empty by an old version: not another world: " + said())
	press("Copier tous")
	await idle()
	check(worlds_here() == PLACES and Instances.old_worlds_answer() == "copies", "all of them are there: %s" % worlds_here())
	# Déjà copié, il n'a plus besoin de sa ligne.
	change_list(list, func(rows: Array) -> Array: return rows.filter(func(row: Dictionary) -> bool: return row.id != ids[1]))
	opened.clear()
	await ask()
	check(page.worlds.visible and choices().size() == 1 and said().contains("déjà tous copiés") and said().contains("Anciennes versions du jeu") and Instances.old_worlds_answer() == "copies", "its line lost once it is copied: nothing new, and the button says so: " + said())
	press("D'accord")
	check(not page.worlds.visible and opened == ["then"], "then back to where it was pressed")
	page.free()

# Tous copiés, puis une ancienne version du jeu crée un monde dans le dossier OrbMeka : le bouton de Mes mondes revient pour lui, sans la question.
func _check_made_after() -> void:
	var common := player("y")
	var ids := old_worlds(5)
	Instances.common = common
	open_program()
	_make_page()
	await ask()
	press("Copier tous")
	await idle()
	page.free()
	check(not Instances.old_worlds_left() and not Shelves.open(common.path_join("worlds.json")).create_world("Né après", "77").is_empty(), "all copied, then another one is made there")
	open_program()
	check(Instances.after.is_empty() and Instances.old_worlds_left(), "no question, but the button is back for it")
	_make_page()
	await ask()
	check(choices()[0].accessibility_name.begins_with("Copier ton monde, 1 monde"), "it is offered, alone")
	press("Copier ton")
	await idle()
	check(worlds_here().size() == 6 and not Instances.old_worlds_left(), "copied: the button goes away")
	check(Shelves.open(Instances.index_of(Instances.here)).delete_world(ids[0]) and worlds_here().size() == 5 and not Instances.old_worlds_left(), "one thrown away on purpose from « Mon jeu »: it does not come back for that one")
	page.free()

# --- Une version plus récente ---

func _check_upgrade() -> void:
	var common := player("g")
	old_worlds(5)
	Instances.common = common
	open_program()
	var mine := Instances.here
	_make_page()
	await ask()
	press("Copier tous")
	await idle()
	page.free()
	var before := content(Instances.index_of(mine))
	forget()
	Instances.common = common
	var window := window_in(mine)
	open_program("0.1.3.99")
	_make_page()
	page.upgrade_mine("play")
	check(page.worlds.visible and page.worlds.title.text.contains("passe à la version du jeu 0.1.3.99"), "« Mon jeu » passes to the newer version: said while it copies")
	await idle()
	check(Instances.version_of(mine) == current and page.worlds.visible and page.worlds.title.text.contains("reste dans la version") and opened.is_empty(), "open in another window: it stays as it is, and says why")
	window = null
	press("Réessayer")
	await idle()
	check(Instances.version_of(mine) == "0.1.3.99" and opened == [[true, "play"]] and Instances.here == mine and not page.worlds.visible, "tried again: passed, and what was asked goes on: " + str(opened))
	check(Instances.news.contains("0.1.3.99"), "and the Instances page says it")
	var worlds := Copies.entries(Instances.index_of(mine), true)
	check(worlds.size() == 5 and worlds.all(func(each: Dictionary) -> bool: return Copies.count(each.folder) == 1), "a safety copy of each world was made before")
	check(content(Instances.index_of(mine)) == before and worlds_here() == PLACES, "and every world is still whole, in its place")
	page.free()
	# Les anciens mondes pas encore demandés : juste après.
	Instances._note(mine, {Instances.OLD_WORLDS_KEY: ""})
	open_program("0.1.3.100")
	_make_page()
	page.upgrade_mine()
	await idle()
	check(opened == [[true, Instances.OLD_WORLDS]], "the question on the old worlds, if it has no answer yet, comes next")
	page.free()
	# Sa fiche en zéros, dans la même version du jeu : copiés d'abord aussi, puis elle s'ouvre.
	open_program("0.1.3.100")
	var copied := Copies.entries(Instances.index_of(mine), true).map(func(each: Dictionary) -> int: return Copies.count(each.folder))
	for each: Dictionary in Copies.entries(Instances.index_of(mine), true):
		put(each.folder.path_join("joueur.json"), "{\"note\": \"plus tard\"}")
	zeros(mine.path_join(Instances.NOTE))
	forget()
	Instances.common = common
	open_program("0.1.3.100")
	check(Instances.after == Instances.UPGRADE and Instances.here.is_empty(), "its note lost, same version: not opened yet")
	_make_page()
	page.upgrade_mine("play")
	await idle()
	var now := Copies.entries(Instances.index_of(mine), true).map(func(each: Dictionary) -> int: return Copies.count(each.folder))
	check(opened == [[true, "play"]] and Instances.here == mine and Instances.version_of(mine) == "0.1.3.100" and not Instances.unsure(mine), "then it opens: %s" % str(opened))
	check(now.size() == 5 and range(5).all(func(index: int) -> bool: return now[index] == copied[index] + 1), "after one more copy of each world: %s, %s" % [copied, now])
	page.free()

# --- Le launcher des anciennes versions du jeu ---

func _check_old_launcher() -> void:
	player("h")
	open_program()
	var mine := Instances.here
	Instances.choose("")
	_make_page()
	page.open()
	await idle()
	page._show_pick()
	check(page.status.text.begins_with("Dernière version du jeu : 0.1.3.5\nLauncher : %s · " % current), "at the bottom, the version of the game played here, then this launcher: " + page.status.text)
	check(page.big_version() == "0.1.3.5" and page.title_text.text.contains("anciennes versions du jeu"), "its big button: the last old version")
	check(not page.tools.worlds.visible and not page.tools.settings.visible, "neither its worlds nor its settings open with this program")
	page.play_version(current)
	check(page.worlds.visible and page.worlds.title.text.contains("se joue dans « Mon jeu »") and opened.is_empty(), "a new version never plays there: it offers to go into « Mon jeu »")
	press("Aller dans")
	check(Instances.here == mine and opened == [[true, "play"]], "and goes there")
	page.free()
	# À la Poubelle, sauf celle où l'on est.
	var other := Instances.create("", "À jeter", current)
	put(other.path_join(Instances.VERSIONS).path_join("0.1.3.5/OrbMeka.exe"), "programme")
	put(other.path_join("shader_cache_garde.txt"), "x")
	check(not Instances.trash(mine) and Instances.last_error == Instances.INSIDE and Instances.is_instance(mine), "the one we are in is never thrown away")
	put(other.path_join(Instances.NOTE), JSON.stringify(note_of(other).merged({"rangement": 99}, true)))
	var all := files(other)
	check(not Instances.trash(other) and Instances.last_error.contains("plus récente du launcher") and files(other) == all, "laid out by a newer launcher: refused, and nothing of it is removed, not even its versions of the game")
	put(other.path_join(Instances.NOTE), JSON.stringify(note_of(other).merged({"rangement": Instances.LAYOUT}, true)))
	check(Instances.trash(other) and not DirAccess.dir_exists_absolute(other), "another one goes to the Poubelle: " + Instances.last_error)
	var bin := Instances.common.get_base_dir().path_join("OrbMeka-bureau/applications/poubelle/contenu")
	var kept_files := files(bin).keys()
	check(kept_files.any(func(name: String) -> bool: return name.ends_with("À jeter/instance.json")) and not kept_files.any(func(name: String) -> bool: return name.ends_with("OrbMeka.exe")), "whole, without its versions of the game")
	# Supprimée dans l'explorateur pendant qu'on y est : une autre, sans jamais ouvrir le dossier OrbMeka.
	Instances._stay_in("")
	Instances.chosen = mine
	DirAccess.rename_absolute(mine, trial.path_join("partie"))
	check(Instances.gone(Instances.chosen) and Instances.choose_default() and Instances.here == Instances.default_instance() and Instances.here.get_file() == "Mon jeu", "« Mon jeu » deleted in the explorer: a new one")
