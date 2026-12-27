extends SceneTree
# 0.1.3.7 (#464, #470) : mettre à jour les anciens fichiers. Avant de changer des dossiers de place, le joueur est prévenu : rien ne bouge et rien ne s'écrit avant
# sa réponse ; ce qui a été rangé est noté ; un fichier présent aux deux places est gardé deux fois. Puis les défauts d'instances.gd : double comparé sans figer,
# Windows qui empêche d'écrire, deux fenêtres au même instant, longueur d'une adresse avec un émoji.
# Un faux %APPDATA% dans res://.godot/essais, effacé à la fin.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Backup = preload("res://scripts/launcher/backup.gd")
const ZipBackup = preload("res://scripts/launcher/zip_backup.gd")
const ZipFiles = preload("res://scripts/launcher/zip_files.gd")
const Rules = preload("res://scripts/launcher/file_rules.gd")
const SettingsFiles = preload("res://scripts/menus/settings_files.gd")
const Essais = preload("res://tools/essais.gd")
const OLD := Instances.OLD_FOLDER
const NEW := Instances.FOLDER
var checks := 0
var failures := 0
var current := Launcher.current_version()
var trial := ""
var trial_name := "anf%d" % OS.get_process_id()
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

func put(path: String, words: String) -> void:
	if not Essais.dedans(path, trial):
		push_error("Hors des essais : " + path)
		return
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(words)
	file.close()

func text(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "(absent)"

# {fichier: empreinte et date}, sans passer par un lien.
func files(place: String, inside := "") -> Dictionary:
	var result := {}
	for name: String in Folders.names_in(place.path_join(inside), true):
		var path := place.path_join(inside).path_join(name)
		result[inside.path_join(name)] = "%s %d" % [FileAccess.get_md5(path), FileAccess.get_modified_time(path)]
	for name: String in Folders.names_in(place.path_join(inside)):
		result[inside.path_join(name) + "/"] = ""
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
	if TOGETHER in OS.get_cmdline_user_args():
		_other_window(OS.get_cmdline_user_args())
		return
	root.size = Vector2i(1280, 720)
	var real := OS.get_environment("APPDATA")
	trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
	if Launcher.supported():
		_check_question()
		_check_new_player()
		_check_refused()
		_check_warned()
		_check_twice()
		_check_rules()
		await _check_screen()
		await _check_saving()
		await _check_zip()
		_check_double()
		_check_closed()
		_check_two_windows()
		_check_long()
	else:
		print("(instances: Windows only)")
	forget()
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	print("RESULT: %d anciens fichiers checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# Le dossier app_userdata d'un joueur, avec deux instances faites par une 0.1.3.5 ; rien n'est encore ouvert.
func player(name: String, made := true) -> String:
	forget()
	var base := trial.path_join(name).path_join(Instances.TAIL).get_base_dir()
	put(base.path_join("OrbMeka/worlds.json"), "{\"worlds\": []}")
	put(base.path_join("OrbMeka/mondes/Ancien/monde.json"), "l'ancien")
	put(base.path_join("OrbMeka/parametres/video.json"), "{\"theme_mode\": \"light\"}")
	if made:
		instance(base.path_join(OLD).path_join("Test"), "Vallée")
		instance(base.path_join(OLD).path_join("Été/Test 4"), "Lac")
		put(base.path_join(OLD).path_join(Instances.CHOICE), JSON.stringify({"choisie": "Test", "jouee": "0.1.2.6", "programme": "0.1.3.5"}))
		put(base.path_join(Instances.OLD_ASIDE).path_join("2026-12-25T10-00-00/mondes/Égaré/monde.json"), "égaré")
	return base

func instance(path: String, world: String, version := "0.1.3.5") -> String:
	put(path.path_join(Instances.NOTE), JSON.stringify({"version": version, "creation": "2026-12-25T10:00:00", "rangement": 1, "launcher": 2}))
	put(path.path_join("mondes").path_join(world).path_join("monde.json"), "monde " + world)
	put(path.path_join("mondes").path_join(world).path_join("zones/zone_0_0_0.bin"), "zones de " + world)
	return path

func begin(base: String) -> void:
	forget()
	OS.set_environment("APPDATA", base.get_base_dir().get_base_dir().replace("/", "\\"))
	Instances.begin()

func ids(moves: Array) -> Array:
	return moves.map(func(each: Dictionary) -> String: return each.get("rule", each.get("regle", "")))

# --- La question ---

func _check_question() -> void:
	var base := player("q")
	# Écrit à côté et jamais mis à sa place : regarder n'y touche pas.
	DirAccess.rename_absolute(base.path_join(OLD).path_join("Test/instance.json"), base.path_join(OLD).path_join("Test/instance.json.tmp"))
	OS.delay_msec(5200)
	var before := files(base)
	begin(base)
	check(Instances.waiting and Instances.here.is_empty() and Instances.after.is_empty(), "folders are about to move: OrbMeka stops and asks first")
	check(ids(Rules.to_ask()) == ["instances", "found"], "what will move: %s" % [ids(Rules.to_ask())])
	check(files(base) == before, "before the answer, nothing moved and nothing was written")
	begin(base)
	check(Instances.waiting and files(base) == before, "« Plus tard »: the same question the next time")
	Instances.note_warned(current)
	check(files(base) == before, "and nothing can note an answer meanwhile")
	Instances.go_on()
	check(not Instances.waiting and Instances.root == base.path_join(NEW) and Instances.here == base.path_join(NEW).path_join("Mon jeu") and Instances.news.is_empty(), "answered: everything goes on as usual")
	check(text(base.path_join(NEW).path_join("Test/mondes/Vallée/zones/zone_0_0_0.bin")) == "zones de Vallée" and text(base.path_join(Instances.ASIDE).path_join("2026-12-25T10-00-00/mondes/Égaré/monde.json")) == "égaré" and Folders.names_in(base) == ["OrbMeka", "OrbMeka-bureau"], "every world is at its new place")
	var lines := Rules.tidied()
	check(ids(lines) == ["found", "instances"] and lines[1].de == OLD and lines[1].vers == NEW and lines[0].de.begins_with(Instances.OLD_ASIDE + "/") and lines[0].vers.begins_with(Instances.ASIDE + "/") and lines.all(func(line: Dictionary) -> bool: return line.jeu == current), "what was tidied is noted, the last one first: %s" % [lines])
	begin(base)
	check(not Instances.waiting and Rules.to_ask().is_empty() and Rules.tidied().size() == 2, "only once")

func _check_new_player() -> void:
	var base := player("n", false)
	begin(base)
	check(not Instances.waiting and Instances.here.get_file() == "Mon jeu" and Rules.tidied().is_empty() and Rules.pending().is_empty(), "a new player is never asked")
	# Un reste vide, ou un brouillon arrêté : rien au joueur.
	put(base.path_join(OLD).path_join(Instances.DRAFT + "12").path_join("parametres/video.json"), "{}")
	begin(base)
	check(not Instances.waiting and Rules.tidied().is_empty(), "nor for what holds nothing of the player")

# Windows refuse le déplacement : dit une fois, et pas de question en boucle.
func _check_refused() -> void:
	var base := player("r")
	put(base.path_join(OLD).path_join("Test/logs/godot.log"), "")
	var used := FileAccess.open(base.path_join(OLD).path_join("Test/logs/godot.log"), FileAccess.READ)
	begin(base)
	Instances.go_on()
	check(Instances.root == base.path_join(OLD) and text(base.path_join(OLD).path_join("Test/mondes/Vallée/monde.json")) == "monde Vallée" and "pas encore changé de place" in Instances.news and Instances.after == "instances", "Windows refuses: nothing moved, and it is said: " + Instances.news)
	check(not "instances" in ids(Rules.tidied()), "not noted as done")
	begin(base)
	check(not Instances.waiting and Instances.root == base.path_join(OLD) and Instances.news.is_empty(), "the same version of the game does not ask again")
	used.close()
	begin(base)
	check(not Instances.waiting and Instances.root == base.path_join(NEW) and "instances" in ids(Rules.tidied()) and text(base.path_join(NEW).path_join("Test/mondes/Vallée/monde.json")) == "monde Vallée", "and they come as soon as they can")

# Le launcher a déjà posé la question pour cette version.
func _check_warned() -> void:
	var base := player("w")
	put(base.path_join(OLD).path_join(Instances.CHOICE), JSON.stringify({"choisie": "Test", Instances.WARNED: current}))
	begin(base)
	check(not Instances.waiting and Instances.root == base.path_join(NEW), "the launcher asked already: not twice")
	base = player("w2")
	put(base.path_join(OLD).path_join(Instances.CHOICE), JSON.stringify({"choisie": "Test", Instances.WARNED: "0.1.3.5"}))
	begin(base)
	check(Instances.waiting, "for an older version: it does ask")
	Instances.go_on()
	Instances.note_warned("99.0")
	Instances.note_warned("0.0.1")
	check(Instances._warned() == "99.0", "the newest one is kept")

# --- Présent aux deux places ---

func _check_twice() -> void:
	var base := player("t", false)
	begin(base)
	var new := base.path_join(NEW)
	instance(new.path_join("Test"), "Forêt", current)
	put(new.path_join("Test/à moi.txt"), "ici")
	forget()
	instance(base.path_join(OLD).path_join("Test"), "Vallée")
	put(base.path_join(OLD).path_join("Test/à moi.txt"), "là-bas")
	put(base.path_join(OLD).path_join("Notes/liste.txt"), "ma liste")
	begin(base)
	check(Instances.waiting, "an old launcher made others since: asked too")
	Instances.go_on()
	check(text(new.path_join("Test/à moi.txt")) == "ici" and text(new.path_join("Test (2)/à moi.txt")) == "là-bas" and text(new.path_join("Test/mondes/Forêt/monde.json")) == "monde Forêt" and text(new.path_join("Test (2)/mondes/Vallée/monde.json")) == "monde Vallée" and text(new.path_join("Notes/liste.txt")) == "ma liste", "the same instance in both places: kept twice")
	var lines := Rules.tidied()
	check(lines.size() == 2 and lines.any(func(line: Dictionary) -> bool: return line.de == OLD + "/Test" and line.vers == NEW + "/Test (2)"), "and noted under its new name: %s" % [lines])
	# Un réglage aux deux places : celui rangé est lu, l'autre reste, et ce n'est plus à faire.
	var mine := new.path_join("Mon jeu")
	put(mine.path_join("parametres").path_join(SettingsFiles.PLACES["video.json"]), "{\"rangé\": 1}")
	put(mine.path_join("parametres/video.json"), "{\"pas rangé\": 1}")
	check(Rules.pending_in(mine).is_empty(), "a setting in both places: nothing left to do")
	begin(base)
	check(text(mine.path_join("parametres").path_join(SettingsFiles.PLACES["video.json"])) == "{\"rangé\": 1}" and text(mine.path_join("parametres/video.json")) == "{\"pas rangé\": 1}", "both are kept")

# --- Chaque règle ---

func _check_rules() -> void:
	var base := player("g", false)
	begin(base)
	var new := base.path_join(NEW)
	var path := instance(new.path_join("Test"), "Vallée", current)
	put(path.path_join("mondes/Vallée/monde.json"), JSON.stringify({"id": "v1", "name": "Vallée", "seed": 1}))
	put(path.path_join("worlds.json"), JSON.stringify({"worlds": [{"id": "v1", "name": "Vallée", "seed": 1, "folder": "Vallée"}]}))
	put(path.path_join("mondes-securises/Grotte/monde.json"), JSON.stringify({"id": "g1", "name": "Grotte", "seed": 2}))
	put(path.path_join("mondes-securises.json"), JSON.stringify({"worlds": [{"id": "g1", "name": "Grotte", "seed": 2, "folder": "Grotte"}]}))
	put(path.path_join("versions-du-jeu/0.1.3.5/OrbMeka.exe"), "le jeu")
	put(path.path_join("versions-du-jeu/0.1.3.5/à moi.txt"), "à moi")
	put(path.path_join("parametres/video.json"), "{\"theme_mode\": \"light\"}")
	var before := files(path)
	var found := Rules.pending_in(path)
	check(files(path) == before, "looking changes nothing")
	check(["versions", "worlds", "settings"].all(func(rule: String) -> bool: return rule in ids(found)) and Rules.to_ask().is_empty(), "an instance laid out as before: %s" % [ids(found)])
	for item: Dictionary in found:
		check(Rules.move(item), "%s: done %s" % [item.rule, Rules.last_error])
	check(Rules.pending_in(path).is_empty(), "nothing left: %s" % [Rules.pending_in(path)])
	check(text(path.path_join(Instances.VERSIONS).path_join("0.1.3.5/à moi.txt")) == "à moi" and text(path.path_join("parametres").path_join(SettingsFiles.PLACES["video.json"])) == "{\"theme_mode\": \"light\"}", "each file at its place")
	check(files(path.path_join("mondes")).keys().any(func(name: String) -> bool: return name.ends_with("Grotte/monde.json")) and files(path.path_join("mondes")).keys().any(func(name: String) -> bool: return name.ends_with("Vallée/monde.json")), "and both worlds")
	var noted := ids(Rules.tidied())
	check(["versions", "worlds", "settings"].all(func(rule: String) -> bool: return noted.count(rule) >= 1) and Rules.tidied().all(func(line: Dictionary) -> bool: return line.ou == "Test"), "noted, with the instance: %s" % [noted])
	# La même version aux deux places, avec un fichier du joueur dans l'ancienne : il reste, et ce n'est plus à faire.
	put(path.path_join("versions-du-jeu/0.1.3.5/OrbMeka.exe"), "le jeu")
	put(path.path_join("versions-du-jeu/0.1.3.5/autre.txt"), "encore à moi")
	Instances._settle_versions(path)
	check(text(path.path_join("versions-du-jeu/0.1.3.5/autre.txt")) == "encore à moi" and not "versions" in ids(Rules.pending_in(path)), "a file of the player in a double stays: %s" % [ids(Rules.pending_in(path))])
	# Un journal abîmé n'empêche rien.
	var journal := Instances.own_settings("repair").path_join(Rules.NOTE)
	put(journal, "{\"rang")
	Rules.note("settings", path, path, path)
	check(ids(Rules.tidied()) == ["settings"] and Folders.names_in(journal.get_base_dir(), true).any(func(name: String) -> bool: return name.begins_with(Rules.NOTE + ".illisible-") and text(journal.get_base_dir().path_join(name)) == "{\"rang"), "a damaged journal is kept aside, and a new one begins")
	# Dans un brouillon (« Un autre dossier ») : rien à dire, il aura un autre nom.
	Rules.note("settings", Instances.root.path_join(".en-cours-1/Test"), path, path)
	check(Rules.tidied().size() == 1, "nothing is said about a draft")
	# Des copies aux noms trop longs pour l'adresse par où le jeu les ouvre (son lien, plus long que son dossier) : le jeu les laisse, donc rien à proposer.
	var link := Instances.address(path)
	var room := Folders.DEEPEST - 72 - Folders.wide(link.path_join(Folders.COPIES)) - 1
	var both := [path.path_join(Folders.COPIES), path.path_join(Folders.OLD_COPIES)]
	if DirAccess.dir_exists_absolute(both[0]):
		DirAccess.rename_absolute(both[0], path.path_join("à part"))
	for more: int in [0, 1]:
		var name := "n".repeat(room + more)
		put(both[1].path_join(name).path_join("copies.json"), JSON.stringify({"id": "x", "monde": "X", "dossier": "X"}))
		var said := "copies" in ids(Rules.pending_in(path))
		check(room > 0 and Instances.arrange_worlds(path, Launcher.current_version()), "arranged " + Instances.last_error)
		check(said == (more == 0) and DirAccess.dir_exists_absolute(both[more].path_join(name)) and not "copies" in ids(Rules.pending_in(path)), "copies with a name of %d letters: what is proposed is what the game does" % name.length())
		DirAccess.rename_absolute(both[more], path.path_join("à part %d" % more))
	# to_ask ne regarde que le bureau.
	check(Rules.RULES.keys().filter(func(rule: String) -> bool: return Rules.RULES[rule].asks) == ["instances", "found"], "only the rules of the whole desktop ask")
	check(Instances.not_drafts([".mon-jeu-1", ".en-cours-2", "Test", ".Test"]) == ["Test", ".Test"], "a hidden instance is not a draft")

# --- L'écran ---

func screen_for(base: String, backup: GDScript = null) -> Node:
	forget()
	OS.set_environment("APPDATA", base.get_base_dir().get_base_dir().replace("/", "\\"))
	var screen: Node = load("res://scenes/start.tscn").instantiate()
	screen.online = false
	root.add_child(screen)
	current_scene = screen
	if screen.update_page != null:
		if backup != null:
			screen.update_page.backup = backup
		for each: Dictionary in screen.update_page.later.get_connections():
			screen.update_page.later.disconnect(each.callable)
	return screen

func until(done: Callable, most := 20.0) -> bool:
	var end := Time.get_ticks_msec() + most * 1000.0
	while not done.call():
		if Time.get_ticks_msec() > end:
			return false
		await process_frame
	return true

func asked(screen: Node) -> bool:
	return is_instance_valid(screen) and screen.update_page != null and tiles(screen).size() == 3

# L'écran est refait.
func again(before_id: int) -> bool:
	return current_scene != null and current_scene.get_instance_id() != before_id

func tiles(screen: Node) -> Array:
	return screen.update_page.questions.rows.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return not button.is_queued_for_deletion())

func leave(screen: Node) -> void:
	screen.set_process(false)
	root.remove_child(screen)
	screen.free()

func _check_screen() -> void:
	var base := player("s")
	var before := files(base)
	var screen := screen_for(base)
	check(screen.page == "update" and await until(asked.bind(screen)), "the start screen shows only the question")
	var names := tiles(screen).map(func(button: Button) -> String: return button.accessibility_name)
	check(names[0].begins_with("Tout sauvegarder, puis continuer, ") and names[0].length() > 36 and names[1] == "Continuer sans sauvegarder" and names[2].begins_with("Plus tard"), "three answers, with the size: %s" % [names])
	check(root.gui_get_focus_owner() == tiles(screen)[2] and root.get_visible_rect().encloses(screen.update_page.questions.box.get_global_rect()), "the keyboard starts on the one that changes nothing; all of it is visible")
	for index in range(120):
		await process_frame
	check(screen.launcher_page == null and screen.app == null and not screen._asked and files(base) == before, "nothing is prepared, nothing moved, nothing written")
	var said := [false]
	screen.update_page.later.connect(func() -> void: said[0] = true)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	await process_frame
	check(said[0] and screen.page == "update" and files(base) == before, "Escape: « Plus tard »")
	var before_id := screen.get_instance_id()
	tiles(screen)[1].pressed.emit()
	check(await until(func() -> bool: return again(before_id)), "« Continuer sans sauvegarder »: the screen is made again")
	var next: Node = current_scene
	next.set_process(false)
	check(next.update_page == null and next.page in ["launcher", "door"], "the game goes on, as usual (its door, or the question on the old worlds): " + next.page)
	check(Instances.root == base.path_join(NEW) and Folders.names_in(base.path_join("OrbMeka-bureau/sauvegardes/completes")).is_empty() and next.settings.values.theme_mode == "light", "moved, without a backup, with the player's settings")
	leave(next)

# Une fausse sauvegarde : arrêtée, ratée, ou trop longue.
func fake(body: String) -> GDScript:
	var made := GDScript.new()
	made.source_code = "extends RefCounted\nstatic var stopping := false\nstatic var last_error := \"\"\nstatic func size() -> int:\n\treturn 5000000\nstatic func make(progress := Callable()) -> String:\n\t" + body
	made.reload()
	return made

func _check_saving() -> void:
	# La vraie : tout est dans la sauvegarde avant que quoi que ce soit ne bouge.
	var base := player("v")
	var screen := screen_for(base)
	await until(asked.bind(screen))
	var before_id := screen.get_instance_id()
	tiles(screen)[0].pressed.emit()
	check(await until(func() -> bool: return again(before_id), 60.0), "« Tout sauvegarder, puis continuer »")
	var next: Node = current_scene
	next.set_process(false)
	var saved := Folders.names_in(base.path_join(Instances.ALL_SAVED))
	check(saved.size() == 1 and files(base.path_join(Instances.ALL_SAVED)).keys().any(func(name: String) -> bool: return name.ends_with("Test/mondes/Vallée/zones/zone_0_0_0.bin")), "one backup, with the instances of before: %s" % [saved])
	check(Instances.root == base.path_join(NEW) and text(base.path_join(NEW).path_join("Test/mondes/Vallée/monde.json")) == "monde Vallée" and Folders.names_in(base) == ["OrbMeka", "OrbMeka-bureau"], "then everything moved")
	leave(next)
	# Ratée : dit, avec « Réessayer » ; rien n'a bougé.
	base = player("x")
	var before := files(base)
	screen = screen_for(base, fake("last_error = \"Il manque 3 Go sur le disque.\"\n\treturn \"\""))
	await until(asked.bind(screen))
	tiles(screen)[0].pressed.emit()
	check(await until(func() -> bool: return screen.update_page.questions.title.text == "Rien n'a été sauvegardé") and tiles(screen)[0].accessibility_name.begins_with("Réessayer") and tiles(screen).size() == 3 and files(base) == before and Instances.waiting, "a failed backup: said, try again, nothing moved")
	tiles(screen)[0].pressed.emit()
	check(screen.update_page.working() and await until(func() -> bool: return not screen.update_page.working()), "again")
	leave(screen)
	# Arrêtée, puis la croix de Windows en pleine sauvegarde.
	screen = screen_for(base, fake("while not stopping:\n\t\tprogress.call(1000000, 5000000)\n\t\tOS.delay_msec(10)\n\tlast_error = \"Sauvegarde arrêtée.\"\n\treturn \"\""))
	await until(asked.bind(screen))
	tiles(screen)[0].pressed.emit()
	check(await until(func() -> bool: return screen.update_page.questions.bar.value == 1000000.0) and screen.update_page.questions.safe_button.text == "Arrêter", "the bar moves, and it can be stopped")
	screen.update_page.questions.safe_button.pressed.emit()
	check(await until(asked.bind(screen)) and screen.update_page.questions.message.text == "Sauvegarde arrêtée. Rien n'a changé." and files(base) == before, "stopped: back to the question")
	tiles(screen)[0].pressed.emit()
	await process_frame
	leave(screen)
	check(Instances.waiting and Instances.here.is_empty() and files(base) == before, "closed while it saves: nothing moved")

# 0.1.3.10 (#483) : un endroit pour les zips est déjà choisi, et il est là. Sinon : un dossier, comme dans _check_saving, et rien chez le joueur.
func zip_place(base: String, user: String) -> void:
	put(base.path_join("OrbMeka-bureau/applications/launcher").path_join(ZipBackup.NOTE), JSON.stringify({ZipBackup.PLACE_KEY: user.path_join(ZipBackup.NAME)}))

func _check_zip() -> void:
	Backup.calm = 0.0
	var user := trial.path_join("Utilisateur")
	var place := user.path_join(ZipBackup.NAME)
	DirAccess.make_dir_recursive_absolute(place)
	var base := player("z")
	zip_place(base, user)
	# Le disque plein : dit, rien n'a bougé, rien n'est à moitié fait.
	var data := files(base.path_join(OLD))
	var screen := screen_for(base)
	await until(asked.bind(screen))
	Backup.free_space = func() -> int: return 1048576
	tiles(screen)[0].pressed.emit()
	check(await until(func() -> bool: return screen.update_page.questions.title.text == "Rien n'a été sauvegardé") and tiles(screen)[0].accessibility_name.begins_with("Réessayer") and screen.update_page.wrong.contains(ZipBackup.last_error) and not ZipBackup.last_error.is_empty() and files(place).is_empty() and files(base.path_join(OLD)) == data, "the zip failed: why, nothing half made: " + screen.update_page.wrong)
	Backup.free_space = Callable()
	# « Arrêter », pendant le zip.
	var page: Control = screen.update_page
	Backup.at_step = func(name: String, _path: String) -> bool:
		if name == "packed":
			Backup.stopping = true
		return false
	page.back_up()
	check(await until(func() -> bool: return not page.working()) and page.questions.message.text == "Sauvegarde arrêtée. Rien n'a changé." and files(place).is_empty() and files(base.path_join(OLD)) == data and Instances.waiting, "stopped: nothing is left, nothing moved: " + page.questions.message.text)
	# La fenêtre fermée pendant qu'il se fait : fini, dit où, et rien n'est rangé.
	Backup.at_step = Callable()
	page.closing = true
	page.back_up()
	check(await until(func() -> bool: return not page.working()) and page.questions.message.text.contains("- à garder.zip") and page.questions.message.text.contains(place.replace("/", "\\")) and files(base.path_join(OLD)) == data, "closed: it is finished, and says where: " + page.questions.message.text)
	check(page._step[0] == page._step[1] and page._step[1] < 100000, "the bar counts each file once: %s" % [page._step])
	page.closing = false
	var before_id := screen.get_instance_id()
	tiles(screen)[0].pressed.emit()
	check(await until(func() -> bool: return again(before_id), 60.0), "« Tout sauvegarder, puis continuer », with a zip")
	leave(current_scene)
	var made := ZipBackup.made(true)
	check(made.size() == 2 and ZipBackup.made().is_empty() and ZipBackup._ours().is_empty() and made.all(func(each: Dictionary) -> bool: return ZipFiles.whole(each.path) == "") and Folders.names_in(base.path_join(Instances.ALL_SAVED)).is_empty(), "two whole zips to keep, no folder: %s" % [files(place).keys()])
	check(ZipFiles.look(made[0].path).files.any(func(item: Dictionary) -> bool: return item.name.ends_with("Test/mondes/Vallée/zones/zone_0_0_0.bin")) and text(base.path_join(NEW).path_join("Test/mondes/Vallée/monde.json")) == "monde Vallée", "the instances of before are in it, then everything moved")
	# Choisi, mais plus là (la clé USB, ou seulement son dossier) : un dossier, et rien n'est refait chez le joueur.
	for gone: String in ["cle", "Vide"]:
		base = player("g" + gone)
		user = trial.path_join(gone)
		if gone == "Vide":
			DirAccess.make_dir_recursive_absolute(user)
		zip_place(base, user)
		screen = screen_for(base)
		await until(asked.bind(screen))
		before_id = screen.get_instance_id()
		tiles(screen)[0].pressed.emit()
		check(await until(func() -> bool: return again(before_id), 60.0) and Folders.names_in(base.path_join(Instances.ALL_SAVED)).size() == 1 and not DirAccess.dir_exists_absolute(user.path_join(ZipBackup.NAME)), "« %s » is not there: a folder, no question, nothing written there" % gone)
		leave(current_scene)
	# Là, mais Windows refuse d'y écrire : le dossier, sur ce PC, du premier coup.
	base = player("refus")
	user = trial.path_join("Refus")
	place = user.path_join(ZipBackup.NAME)
	DirAccess.make_dir_recursive_absolute(place)
	zip_place(base, user)
	deny(place, true)
	screen = screen_for(base)
	await until(asked.bind(screen))
	before_id = screen.get_instance_id()
	tiles(screen)[0].pressed.emit()
	var went_on: bool = await until(func() -> bool: return again(before_id), 60.0)
	deny(place, false)
	check(went_on and not ZipBackup.last_error.is_empty() and files(place).is_empty() and Folders.names_in(base.path_join(Instances.ALL_SAVED)).size() == 1, "the zip cannot be written there: a folder on this PC instead: " + ZipBackup.last_error)
	leave(current_scene)
	Backup.calm = 2.0

# --- Le double laissé par une sauvegarde remise en place (#470) ---

func copy_all(from: String, to: String) -> void:
	if not Essais.dedans(to, trial):
		return
	DirAccess.make_dir_recursive_absolute(to)
	for name: String in Folders.names_in(from, true):
		DirAccess.copy_absolute(from.path_join(name), to.path_join(name))
	for name: String in Folders.names_in(from):
		if not Instances._is_link(from.path_join(name)):
			copy_all(from.path_join(name), to.path_join(name))

# Comme l'explorateur : les dates restent.
func explorer_copy(from: String, to: String) -> void:
	if Essais.dedans(to, trial):
		OS.execute("robocopy.exe", [from.replace("/", "\\"), to.replace("/", "\\"), "/E", "/XJ", "/COPY:DAT", "/NFL", "/NDL", "/NJH", "/NJS"])

func double(mine: String, copy: Callable) -> String:
	var link := Instances._link_of(mine)
	DirAccess.remove_absolute(link)
	copy.call(mine, link)
	return link

func _check_double() -> void:
	var base := player("d", false)
	begin(base)
	var mine := Instances.here
	forget()
	put(mine.path_join("mondes/Grand/monde.json"), "grand")
	for index in range(2100):
		put(mine.path_join("mondes/Grand/zones/zone_%d.bin" % index), "zone %d" % index)
	Instances.common = base.path_join("OrbMeka")
	Instances.root = base.path_join(NEW)
	var link := double(mine, explorer_copy)
	var start := Time.get_ticks_msec()
	begin(base)
	var took := Time.get_ticks_msec() - start
	check(Instances._is_link(link) and "sans rien de plus" in Instances.news and Folders.names_in(Instances.root) == ["Mon jeu"], "a big double, the same dates: compared (%d ms)" % took)
	link = double(mine, copy_all)
	start = Time.get_ticks_msec()
	begin(base)
	took = Time.get_ticks_msec() - start
	check(Instances._is_link(link) and "sans rien de plus" in Instances.news and Folders.names_in(Instances.root) == ["Mon jeu"], "other dates, the same files: read, all the same (%d ms)" % took)
	# Un seul octet, au bout, même taille.
	link = double(mine, copy_all)
	put(link.path_join("mondes/Grand/zones/zone_999.bin"), "zone 998")
	begin(base)
	check(Folders.names_in(Instances.root) == ["Mon jeu", "Mon jeu (retrouvée)"] and text(Instances.root.path_join("Mon jeu (retrouvée)/mondes/Grand/zones/zone_999.bin")) == "zone 998", "one letter apart: both are kept")
	check(not "joué" in Instances.news and "pas tout à fait les mêmes" in Instances.news, "nobody is said to have played there: " + Instances.news)
	# Pas le temps : on ne sait pas, donc les deux.
	link = double(mine, copy_all)
	Instances.compare_ms = -1
	begin(base)
	Instances.compare_ms = 2500
	check(Folders.names_in(Instances.root).size() == 3 and "trop long à comparer" in Instances.news and Instances._is_link(link), "no time to compare: both are kept, and it is said: " + Instances.news)
	# Illisible des deux côtés : pas « pareil ».
	put(trial.path_join("d/a/x.bin"), "a")
	put(trial.path_join("d/b/x.bin"), "a")
	check(not Instances._same_file(trial.path_join("d/a"), trial.path_join("d/b")) and Instances._same_file(trial.path_join("d/a/x.bin"), trial.path_join("d/b/x.bin")), "what cannot be read is never the same")

# --- Windows empêche d'écrire (#470) ---

# Interdit à tous, puis permis de nouveau : seulement dans les essais.
func deny(path: String, on: bool) -> void:
	if Essais.dedans(path, trial):
		var place := path.replace("/", "\\")
		OS.execute("icacls.exe", [place, "/deny", "*S-1-1-0:(OI)(CI)(WD,AD,DE,DC)"] if on else [place, "/remove:d", "*S-1-1-0"])

func _check_closed() -> void:
	var base := player("i", false)
	begin(base)
	var mine := Instances.here
	forget()
	# Laissé par un programme arrêté.
	put(mine.path_join("launcher/ouverte-1.txt"), "")
	deny(mine.path_join("launcher"), true)
	begin(base)
	var news := Instances.news
	var here := Instances.here
	var held := Instances.held(mine) and "Windows empêche" in Instances.last_error
	deny(mine.path_join("launcher"), false)
	check(here.is_empty() and held and "Windows empêche OrbMeka d'écrire dans « Mon jeu »" in news and not "fenêtre" in news, "Windows refuses: no other window is blamed: " + news)
	begin(base)
	check(Instances.here == mine and Instances.news.is_empty(), "allowed again: it opens")
	forget()
	deny(mine.path_join("launcher"), true)
	begin(base)
	news = Instances.news
	here = Instances.here
	deny(mine.path_join("launcher"), false)
	check(here.is_empty() and "Windows empêche" in news, "the same without anything left behind")
	begin(base)
	check(Instances.here == mine and Array(DirAccess.get_files_at(mine.path_join("launcher"))).all(func(name: String) -> bool: return not name.begins_with("essai")), "and nothing of this test stays there")

# --- Deux fenêtres au même instant (#470) ---

# L'autre fenêtre : ce même essai, lancé en plus, qui fait la même chose à la même seconde.
const TOGETHER := "--ensemble"
const TURNS := 25
const NOTES := 40

func _other_window(args: PackedStringArray) -> void:
	var index := args.find(TOGETHER)
	Instances.common = args[index + 2]
	Instances.root = args[index + 3]
	var made := []
	for turn in range(TURNS):
		made.append(change(turn, float(args[index + 1])))
	note_all("autre", float(args[index + 1]))
	Folders.write(args[index + 4], {"made": made})
	quit()

# Le jeu et OrbMeka Bureau notent ce qu'ils rangent dans le même fichier (0.1.3.9).
func note_all(who: String, at: float) -> void:
	while Time.get_unix_time_from_system() < at + TURNS * 0.25 + 1.0:
		pass
	for number in range(NOTES):
		Rules.note("instances", "", who, "%s %d" % [who, number])

func change(turn: int, at: float) -> String:
	while Time.get_unix_time_from_system() < at + turn * 0.25:
		pass
	var path := Instances.root.path_join("I%d" % turn)
	return "" if Instances.set_version(path, current) == path else Instances.last_error + " ?"

func _check_two_windows() -> void:
	var base := player("f", false)
	begin(base)
	var names := SettingsFiles.PLACES.keys().filter(func(name: String) -> bool: return name.ends_with(".json") and name != SettingsFiles.BRUSHES)
	for turn in range(TURNS):
		var path := instance(Instances.root.path_join("I%d" % turn), "Vallée", "0.1.3.2")
		for name: String in names:
			put(path.path_join("parametres").path_join(name), "{\"%s\": %d}" % [name, turn])
		Instances.address(path)
	var said := trial.path_join("autre.json")
	var at := Time.get_unix_time_from_system() + 4.0
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/anciens_fichiers_test.gd", "--", TOGETHER, "%f" % at, Instances.common, Instances.root, said])
	var made := []
	for turn in range(TURNS):
		made.append(change(turn, at))
	note_all("moi", at)
	var end := Time.get_ticks_msec() + 20000
	while OS.is_process_running(pid) and Time.get_ticks_msec() < end:
		OS.delay_msec(20)
	var other: Variant = Folders.read(said).get("made", [])
	check(made.count("") == TURNS and other is Array and other.count("") == TURNS, "two windows change the version of the same instance at the same time: both succeed: %s %s" % [made, other])
	check(range(TURNS).all(func(turn: int) -> bool:
		var path := Instances.root.path_join("I%d" % turn)
		return Instances.version_of(path) == current and names.all(func(name: String) -> bool: return text(path.path_join("parametres").path_join(SettingsFiles.PLACES[name])) == "{\"%s\": %d}" % [name, turn])), "and no setting is lost")
	var told := Rules.tidied().map(func(line: Dictionary) -> String: return line.vers)
	var lost := ["moi", "autre"].map(func(who: String) -> int: return range(NOTES).filter(func(number: int) -> bool: return not "%s %d" % [who, number] in told).size())
	check(lost == [0, 0], "both write in the same note: no line is lost: %s" % [lost])
	check(not DirAccess.dir_exists_absolute(Instances._desk_place()), "and no folder is left for that")
	check(not "disque" in Instances._why_not(Instances.here), "the disk is not blamed when it has room: " + Instances._why_not(Instances.here))

func _check_long() -> void:
	var base := player("l", false)
	begin(base)
	# Deux lettres pour Windows, une pour length().
	var room := Instances.MOST - Folders.wide(Instances.root) - 1
	var name := "🌳".repeat(room / 2 + 1)
	check(name.length() + Instances.root.length() < Instances.MOST and not Instances._short_enough(Instances.here, Instances.root.path_join(name)) and Instances._short_enough(Instances.here, Instances.root.path_join("a".repeat(room))), "an emoji counts for two letters")
