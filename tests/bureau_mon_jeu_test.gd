extends SceneTree
# 0.1.3.6 (#444, #448) : tout le chemin d'un joueur, avec le vrai écran de départ et les vrais menus : premier départ, la question sur ses anciens mondes,
# Jouer, « Reprendre mes anciens mondes », un monde jeté puis remis, une instance perdue, une version plus récente. Tout dans un dossier d'essai ; Windows.
# Depuis la 0.1.3.9 (#237), deux programmes à tour de rôle : le jeu (seulement une porte, puis son accueil) et OrbMeka Bureau (Desk.forced).
const Launcher = preload("res://scripts/menus/launcher.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Repair = preload("res://scripts/launcher/repair.gd")
const Essais = preload("res://tools/essais.gd")
var checks := 0
var failures := 0
var trial := ""
var trial_name := "bm%d" % OS.get_process_id()
var usual_root := Launcher.root
var current := Launcher.current_version()
var common := ""
var screen: Node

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

# L'écran de départ d'un programme qui s'ouvre ; il est parfois refait en entier (une autre instance) : toujours le dernier.
func open_program(version := current, desk := false) -> void:
	if screen != null:
		root.remove_child(screen)
		screen.free()
	Instances.leave_desk()
	Desk.forced = desk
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
	OS.set_environment("APPDATA", trial.replace("/", "\\"))
	ProjectSettings.set_setting("application/config/version", version)
	screen = load("res://scenes/start.tscn").instantiate()
	screen.online = false
	root.add_child(screen)
	current_scene = screen
	await settle()

func settle() -> void:
	await wait_for(func() -> bool:
		screen = current_scene
		return screen != null and (screen.launcher_page == null or not (screen.launcher_page.busy() or screen.launcher_page._next.is_valid())))
	await process_frame
	screen = current_scene

func question() -> Control:
	return screen.launcher_page.worlds

# Pourquoi le jeu ne s'ouvre pas.
func phrase_text() -> String:
	return "" if screen.phrase == null else "\n".join(screen.phrase.find_children("*", "RichTextLabel", true, false).map(func(label: RichTextLabel) -> String: return label.text))

func press(start: String) -> bool:
	for button: Button in question().find_children("*", "Button", true, false):
		if not button.is_queued_for_deletion() and (button.accessibility_name if button.text.is_empty() else button.text).begins_with(start):
			button.pressed.emit()
			return true
	return false

func game_open(page: String) -> bool:
	return await wait_for(func() -> bool:
		screen = current_scene
		return screen.app != null and not screen.layer.visible and screen.app.page == page)

func world_names() -> Array:
	var names: Array = screen.app.catalog.worlds.map(func(item: Dictionary) -> String: return item.name)
	names.sort()
	return names

func old_files(place := common, inside := "") -> Dictionary:
	var result := {}
	for name in DirAccess.get_files_at(place.path_join(inside)):
		if inside.begins_with("mondes") or name.begins_with("worlds") or name.begins_with("mondes"):
			result[inside.path_join(name)] = FileAccess.get_md5(place.path_join(inside).path_join(name))
	for name in DirAccess.get_directories_at(place.path_join(inside)):
		if not inside.is_empty() or name.begins_with("mondes"):
			result.merge(old_files(place, inside.path_join(name)))
	return result

func _run() -> void:
	root.size = Vector2i(1280, 720)
	if Launcher.supported():
		var real := OS.get_environment("APPDATA")
		trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
		common = trial.path_join(Instances.TAIL)
		DirAccess.make_dir_recursive_absolute(common)
		await _play_through()
		if screen != null:
			root.remove_child(screen)
			screen.free()
		Instances.leave_desk()
		Desk.forced = null
		Instances._stay_in("")
		ProjectSettings.set_setting("application/config/version", current)
		OS.set_environment("APPDATA", real)
		Essais.effacer(trial_name)
	else:
		print("(instances: Windows only)")
	Repair.running = Callable()
	print("RESULT: %d desk checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _play_through() -> void:
	OS.set_environment("APPDATA", trial.replace("/", "\\"))
	var old: RefCounted = load("res://scripts/world/world_catalog.gd").new()
	for name: String in ["Vallée", "Lac"]:
		old.create_world(name, "12")
	var before := old_files()
	check(before.size() >= 3, "two worlds of an older version of the game")
	# Le premier départ du jeu : la question, seule, puis le jeu.
	await open_program()
	var mine := Instances.here
	check(mine.get_file() == "Mon jeu" and screen.page == "launcher" and question().visible and question().title.text.begins_with("Reprendre"), "first start: « Mon jeu », and the question on the old worlds")
	check(not screen.home.visible and not screen.launcher_page.get_child(0).visible, "alone: neither the panels nor the launcher behind it")
	press("Plus tard")
	check(await game_open("home") and Instances.here == mine and screen.app.real_folders, "« Plus tard »: the game, in « Mon jeu »")
	# OrbMeka Bureau, un autre programme : il dit où l'on joue, et ne redemande rien.
	await open_program(current, true)
	check(screen.page == "start" and screen.home.visible and Instances.chosen == mine and Instances.here.is_empty(), "the desk: not asked again, and it is in no instance")
	check(screen.tile_notes.instances.text.begins_with("Instance : Mon jeu\n"), "it says where one plays")
	check(not screen.tile_notes.trash.visible, "nothing in the Poubelle: nothing written under it")
	# Le jeu, puis Mes mondes : le bouton est là tant qu'il reste des anciens mondes.
	await open_program()
	check(await game_open("home") and Instances.here == mine, "next start: not asked again, straight to the game")
	screen.app.show_page("worlds")
	check(world_names().is_empty() and screen.app.old_worlds_button.is_visible_in_tree(), "no world yet, and the button to take the old ones")
	screen.app.old_worlds_button.pressed.emit()
	await settle()
	check(screen.page == "launcher" and question().visible, "it asks the same question again")
	press("Copier tous")
	await settle()
	check(await game_open("worlds"), "copied: straight back to Mes mondes")
	check(world_names() == ["Lac", "Vallée"] and not screen.app.old_worlds_button.is_visible_in_tree(), "both worlds are there, the button is gone: " + str(world_names()))
	check(old_files() == before, "the originals have not changed")
	# Un monde jeté dans le jeu, puis remis depuis le bureau.
	var app: Control = screen.app
	var lake: Dictionary = app.catalog.worlds.filter(func(item: Dictionary) -> bool: return item.name == "Lac")[0]
	var place := ProjectSettings.globalize_path(app.catalog.world_folder(lake.id))
	app.refresh_world_list(lake.id)
	app.request_delete()
	check(app.delete_message.text.contains("Poubelle") and app.delete_message.text.contains("60 jours"), "deleting says where it goes, and for how long")
	app.confirm_delete()
	check(world_names() == ["Vallée"] and not DirAccess.dir_exists_absolute(place), "the world is gone from the list and from its folder")
	await open_program(current, true)
	check(screen.tile_notes.trash.visible and screen.tile_notes.trash.text.begins_with("1 "), "the desk says that something is in the Poubelle")
	screen.choose("trash")
	await wait_for(func() -> bool: return screen.trash_page.rows.size() == 1)
	check(screen.page == "trash" and screen.trash_page.rows.size() == 1, "and it is there")
	screen.trash_page.restore(screen.trash_page.rows.keys()[0])
	await wait_for(func() -> bool: return screen.trash_page.rows.is_empty())
	check(DirAccess.dir_exists_absolute(place), "put back: in its folder")
	# « Réparer » (#450), sur le bureau (#479) : des réglages abîmés de l'instance choisie. La page dit ce qu'elle a fait ; l'écran est refait en la quittant.
	var video: String = mine.path_join("parametres").path_join(Instances.SettingsFiles.PLACES["video.json"])
	DirAccess.make_dir_recursive_absolute(video.get_base_dir())
	var broken := FileAccess.open(video, FileAccess.WRITE)
	broken.store_string("{\"text_px\": 18, \"theme_mo")
	broken.close()
	screen.open("start")
	screen.tiles.repair.pressed.emit()
	var repair: Control = screen.option_pages.repair
	# Le faux jeu d'un autre essai, lancé en même temps, ne compte pas.
	Repair.running = func() -> Dictionary: return {}
	repair.look()
	check(screen._repairing(), "while it looks, nothing else reads the worlds")
	await wait_for(func() -> bool: return not repair.working)
	check(repair.state == repair.FOUND and repair.shown.size() == 1 and repair.shown[0].can, "broken settings are found: " + str(repair.shown.map(func(each: Dictionary) -> String: return each.words)))
	repair.fix()
	await wait_for(func() -> bool: return not repair.working)
	check(repair.state == repair.DONE and repair.shown[0].done and current_scene == screen and screen.page == "options", "repaired, and the page says so")
	var was := screen
	screen.open("start")
	await wait_for(func() -> bool: return current_scene != was)
	await settle()
	check(screen != was and screen.page == "start" and Instances.chosen == mine and is_equal_approx(screen.settings.values.text_px, 18.0), "leaving it: the desk is made again, with the repaired settings")
	# Au calme : la Poubelle est rangée une fois, sur un autre fil ; dans le bureau, et à l'accueil du jeu.
	screen._last_action = -screen.QUIET_MS
	check(await wait_for(func() -> bool: return screen._tidied, 5000), "the Poubelle is tidied while nothing moves")
	screen._tidied = false
	await open_program()
	check(await game_open("home") and world_names() == ["Lac", "Vallée"], "and the worlds are all there in the game, the one put back too")
	check(await wait_for(func() -> bool: return screen._tidied, 5000), "the game tidies the Poubelle too: one may never open the desk")
	# Le dossier OrbMeka choisi : ce programme n'y ouvre rien.
	screen._build_launcher()
	screen.launcher_page.choose_instance("", "start")
	await settle()
	check(Instances.here.is_empty() and Instances.chosen.is_empty() and screen.app == null, "« Anciennes versions du jeu »: the game of this program is closed")
	screen.ask("worlds")
	await settle()
	check(screen.phrase.visible and phrase_text().contains("Choisis une instance") and not screen._asked, "its worlds never open here, and it is said: " + phrase_text())
	# Une instance d'une autre version, choisie dans le bureau, puis disparue dans l'explorateur.
	var other := Instances.create("", "Autre", "0.1.3.5", Instances.FRESH)
	await open_program(current, true)
	screen._build_launcher()
	await settle()
	screen.launcher_page.choose_instance(other, "start")
	await settle()
	check(Instances.chosen == other and screen.page == "start" and screen.tile_notes.play.text.contains("0.1.3.5"), "the desk chooses any instance")
	await open_program()
	check(screen.phrase.visible and phrase_text().contains("0.1.3.5") and screen.app == null and not screen._asked, "an instance of another version: never opened by this program: " + phrase_text())
	# OrbMeka Bureau n'est pas sur ce PC : le jeu dit où le prendre, au lieu de se taire.
	var asked := []
	screen.open_address = func(address: String) -> Error:
		asked.append(address)
		return ERR_UNAVAILABLE
	for button: Button in screen.phrase.find_children("*", "Button", true, false):
		if button.accessibility_name.begins_with("Télécharger OrbMeka Bureau"):
			button.pressed.emit()
			break
	check(asked == [screen.LauncherPage.Launcher.DOWNLOADS] and screen.phrase.visible and phrase_text().contains(asked[0]), "the desk is not on this PC: its page, and its address if it does not open: " + phrase_text())
	DirAccess.rename_absolute(other, other + " ailleurs")
	screen.phrase.close()
	screen.open("start")
	await settle()
	check(await game_open("home") and Instances.here == mine and screen.app.home_news.text.contains("n'est plus à sa place"), "gone: « Mon jeu » instead, and it is said: " + screen.app.home_news.text)
	DirAccess.rename_absolute(other + " ailleurs", other)
	await open_program(current, true)
	screen._build_launcher()
	await settle()
	screen.launcher_page.choose_instance(other, "start")
	await settle()
	DirAccess.rename_absolute(other, other + " ailleurs")
	screen.open("start")
	await settle()
	check(Instances.chosen == mine and screen.page == "instances" and screen.instances_page.status.text.contains("n'est plus à sa place"), "the desk says it too: " + screen.instances_page.status.text)
	# Pareil, « Mon jeu » étant ouverte dans une autre fenêtre : jamais en rond.
	DirAccess.rename_absolute(other + " ailleurs", other)
	screen.launcher_page.choose_instance(other, "start")
	await settle()
	await open_program()
	var window_file := mine.path_join("launcher/%s-1.txt" % Instances.Folders.OPEN_FILE)
	FileAccess.open(window_file, FileAccess.WRITE).close()
	var window := FileAccess.open(window_file, FileAccess.READ)
	DirAccess.rename_absolute(other, other + " ailleurs")
	screen.phrase.close()
	screen.open("start")
	await settle()
	check(Instances.here.is_empty() and Instances.chosen.is_empty() and screen.phrase.visible and phrase_text().contains("autre fenêtre"), "and if « Mon jeu » is open elsewhere: said, nothing opens: " + phrase_text())
	window = null
	DirAccess.remove_absolute(window_file)
	var retry: Button = screen.phrase.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button.accessibility_name == "Réessayer")[0]
	retry.pressed.emit()
	check(await game_open("home") and Instances.here == mine, "the other window closed, « Réessayer »: the game opens")
	# Lancé avec « Jouer » par un launcher, dans une version plus récente : « Mon jeu » y passe, puis le jeu s'ouvre.
	screen._play_after = true
	await open_program("0.1.3.99")
	await wait_for(func() -> bool: return Instances.version_of(mine) == "0.1.3.99")
	check(await game_open("home") and Instances.here == mine, "a newer version: « Mon jeu » passes to it, then the game asked for opens")
	check(world_names() == ["Lac", "Vallée"], "with its worlds")
	check(old_files() == before, "and still nothing has changed in the OrbMeka folder")
