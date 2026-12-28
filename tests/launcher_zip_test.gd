extends "res://tests/launcher_panneaux_test.gd"
# 0.1.3.8 (#482, demande de l'utilisateur) : le launcher fait tout seul un zip de tous les dossiers d'OrbMeka avant une version du jeu risquée : quand il le fait et quand
# il ne le fait pas, où le ranger, « Arrêter », ce qui se passe s'il rate, un seul zip par clic, et rien qui se lance sans le joueur. Puis les deux lignes du bureau et du
# launcher (#237). Le zip lui-même : sauvegarde_zip_test.gd. Tout dans un dossier d'essai, aucune version du jeu n'est lancée.
const Desk = preload("res://scripts/launcher/desk.gd")
const Zip = preload("res://scripts/launcher/zip_backup.gd")
const LATER := "Plus tard, Rien ne change"
const WHERE := "L'endroit proposé, Dans ton dossier de Windows"
const ELSEWHERE := "Choisir un autre endroit…, Un autre disque, une clé USB"
# Sans panneau d'attention, l'une plus ancienne que l'autre.
const CALM := "0.1.4.3"
const CALM_BEFORE := "0.1.4.2"
var user := ""
# Le jeu lancé joue-t-il encore ?
var playing := [false]

func _run() -> void:
	root.size = Vector2i(1280, 720)
	trial_name = "lz%d" % OS.get_process_id()
	if not Launcher.supported():
		print("RESULT: 0 launcher zip checks, 0 failures (Windows only)")
		quit()
		return
	var real := OS.get_environment("APPDATA")
	trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
	Instances.common = trial.path_join("a/Godot/app_userdata/OrbMeka")
	Instances.root = Instances.common.get_base_dir().path_join(Instances.FOLDER)
	Launcher.root = Instances.common.path_join("launcher")
	Launcher.sources = Instances.sources
	DirAccess.make_dir_recursive_absolute(Launcher.root)
	OS.set_environment("APPDATA", trial.path_join("a").replace("/", "\\"))
	user = trial.path_join("Utilisateur")
	DirAccess.make_dir_recursive_absolute(user)
	Backup.calm = 0.0
	for version: String in [OLDER, "0.1.3.5", CALM, CALM_BEFORE]:
		install(Launcher.root, version)
	_new_world("Lac", "0.1.3.5")
	for part: Callable in [_check_no_folder, _check_when, _check_place_question, _check_zip_then_play, _check_same_zip, _check_change, _check_download, _check_gone, _check_failure, _check_stopped, _check_refused, _check_left, _check_own, _check_double_click, _check_back_up, _check_two_lines]:
		var start := Time.get_ticks_msec()
		await part.call()
		print("  (%s : %.1f s)" % [part.get_method(), (Time.get_ticks_msec() - start) / 1000.0])
	Backup.free_space = Callable()
	Backup.stopping = false
	Zip.home = ""
	Page.zipped = {}
	Instances.choose("")
	OS.set_environment("APPDATA", real)
	Launcher.sources = Callable()
	Essais.effacer(trial_name)
	check(not DirAccess.dir_exists_absolute(trial), "nothing of this test is left")
	print("RESULT: %d launcher zip checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# --- Outils ---

# Jamais hors du dossier d'essai : une adresse vide veut dire la racine du projet.
func put(path: String, words: String) -> void:
	if Essais.dedans(path, trial):
		super.put(path, words)
	else:
		check(false, "written only in the trial folder: « %s »" % path)

# Un monde de la liste du dossier OrbMeka, joué en dernier dans cette version du jeu.
func _new_world(name: String, version: String) -> void:
	var catalog := Catalog.new(Instances.index_of(""))
	var made: Dictionary = catalog.create_world(name, "12") if Essais.dedans(ProjectSettings.globalize_path(catalog.storage_path), trial) else {}
	var folder := ProjectSettings.globalize_path(catalog.world_folder(made.get("id", "")))
	check(not made.is_empty() and Essais.dedans(folder, trial), "a world, in the trial folder: " + folder)
	put(folder.path_join("monde.json"), JSON.stringify({"id": made.id, "name": name, "seed": 12}))
	put(folder.path_join("statistiques.json"), JSON.stringify({"version_creation": version, "version_ouverture": version}))

# Une page toute neuve, dans cette instance ; tout ce qu'elle lance est noté.
func open_in(path: String) -> void:
	if is_instance_valid(page):
		page.free()
	Instances.choose(path)
	_make_page()
	page._told = {}
	page.still_running = func(_pid: int) -> bool: return playing[0]
	page.ask_folder = func(_then: Callable) -> void: check(false, "the Windows folder dialog was not expected")
	launched.clear()
	page.open()
	await idle()

func wait_for(done: Callable, most := 8000) -> bool:
	return await super.wait_for(done, most)

func zips(folder := user.path_join(Zip.NAME)) -> Array:
	return files(folder).filter(func(name: String) -> bool: return name.ends_with(".zip"))

func title() -> String:
	return page.worlds.title.text if page.worlds.visible else ""

func press(words: String) -> void:
	check(answer(words), "« %s » can be clicked: %s" % [words, shown_words()])

func zipped() -> bool:
	return await wait_for(func() -> bool: return title() == "Tout est sauvegardé" and not page.busy())

func working() -> bool:
	return await wait_for(func() -> bool: return title() == "Sauvegarde de tout OrbMeka")

func played(count := 1) -> bool:
	var done := await wait_for(func() -> bool: return launched.size() >= count)
	await idle()
	return done and launched.size() == count

# Quelques images pour que ce qui ne devrait pas se lancer ait le temps de le faire.
func nothing_starts() -> bool:
	for index in range(12):
		await process_frame
	await idle()
	return launched.is_empty() and page.child == -1

# --- Essais ---

# Un essai sans dossier d'essai : rien ne s'écrit chez le joueur. L'écran, lui, tient sans endroit à proposer.
func _check_no_folder() -> void:
	await open_in("")
	check(Zip.proposed().is_empty() and not page.can_zip() and not page._risky("", OLDER), "a trial without its own folder never makes one")
	var stayed := []
	page._ask_zip_place({"path": "", "version": OLDER, "chosen": "", "go_on": "Jouer", "then": func() -> void: pass, "stay": func(why: String) -> void: stayed.append(why)})
	check(title() == "Où ranger tes sauvegardes ?" and shown_words() == [ELSEWHERE, LATER], "no place to offer: only « Choisir un autre endroit… »: " + str(shown_words()))
	press(LATER)
	check(stayed == [""] and not page.worlds.visible, "« Plus tard »: closed")
	Zip.home = user
	check(page.can_zip(), "with a folder: it can")

# Ce qui est risqué : un panneau, ou plus ancienne que la dernière jouée ici ; jamais la dernière jouée.
func _check_when() -> void:
	await open_in("")
	page.library.note_played("0.1.3.5")
	page.fill()
	check(not page._risky("", "0.1.3.5") and not page.sign_of("0.1.3.5").is_empty(), "the last one played here: never, even with its sign")
	check(page._risky("", "0.1.3.3") and page._risky("", OLDER), "a sign, or older: yes")
	page._newest = ""
	check(page.sign_of("0.0.5.1").is_empty() and page._risky("", "0.0.5.1"), "very old, without any sign: yes")
	check(page.sign_of(CALM).is_empty() and not page._risky("", CALM), "newer, without a sign: no")
	page.play_version("0.1.3.5")
	check(await played() and zips().is_empty() and Zip.place().is_empty(), "played again: nothing asked, no zip")

func _check_place_question() -> void:
	await open_in("")
	var before := dated(Instances.common.get_base_dir())
	page.play_version(OLDER)
	await idle()
	check(title().contains("zone dangereuse") and not shown_words().any(func(words: String) -> bool: return words.contains("auvegarder")), "too old for these worlds: warned as before, nothing more to choose: " + str(shown_words()))
	press("Jouer ici quand même")
	await idle()
	check(title() == "Où ranger tes sauvegardes ?" and shown_words() == [WHERE, ELSEWHERE, LATER] and launched.is_empty(), "the first time: where to keep them: " + str(shown_words()))
	var words: String = " ".join(page.worlds.rows.get_children().filter(func(node: Node) -> bool: return node is RichTextLabel).map(func(label: RichTextLabel) -> String: return label.text))
	check(words.contains(Zip.proposed().replace("/", "\\")), "with its address: " + words)
	check(root.gui_get_focus_owner() == page.worlds.safe_button and words_of(page.worlds.safe_button) == LATER, "the keyboard starts on « Plus tard »")
	press(LATER)
	check(await nothing_starts() and Zip.place().is_empty() and files(user).is_empty() and dated(Instances.common.get_base_dir()) == before, "« Plus tard »: nothing is launched, nothing changes")
	# Un autre endroit : la réponse de Windows peut venir trop tard, être vide, ou ne pas aller.
	var answers := []
	page.ask_folder = func(then: Callable) -> void: answers.append(then)
	page.play_version(OLDER)
	await idle()
	press("Jouer ici quand même")
	await idle()
	press(ELSEWHERE)
	press(LATER)
	answers[0].call(user)
	check(await nothing_starts() and Zip.place().is_empty() and not page.worlds.visible, "chosen after « Plus tard »: too late, nothing starts")
	page.play_version(OLDER)
	await idle()
	press("Jouer ici quand même")
	await idle()
	press(ELSEWHERE)
	answers[1].call("")
	check(title() == "Où ranger tes sauvegardes ?" and Zip.place().is_empty(), "cancelled in Windows: the question stays")
	press(ELSEWHERE)
	answers[2].call(Instances.common)
	check(title() == "Où ranger tes sauvegardes ?" and page.worlds.message.visible and page.worlds.message.text == Zip.INSIDE and Zip.place().is_empty() and launched.is_empty(), "inside the folders of OrbMeka: refused, said, and asked again: " + page.worlds.message.text)
	press(LATER)

func _check_zip_then_play() -> void:
	page.play_version(OLDER)
	await idle()
	press("Jouer ici quand même")
	await idle()
	press(WHERE)
	check(page.moving and page.busy() and shown_words() == ["Arrêter"] and title() == "Sauvegarde de tout OrbMeka", "being made: the game does not open, only « Arrêter »: " + str(shown_words()))
	page.play_version("0.1.3.5")
	page.choose_instance("")
	check(launched.is_empty() and title() == "Sauvegarde de tout OrbMeka", "nothing else starts meanwhile")
	check(page.worlds.text.text.ends_with("Dans : " + Zip.place().replace("/", "\\")), "it says where the zip goes while it is being made: " + page.worlds.text.text)
	check(await zipped() and zips().size() == 1 and launched.is_empty() and not page.moving, "all saved, and nothing is launched yet: " + str(zips()))
	var words: String = " ".join(page.worlds.rows.get_children().filter(func(node: Node) -> bool: return node is RichTextLabel).map(func(label: RichTextLabel) -> String: return label.text))
	check(words.contains(zips()[0]) and words.contains(Zip.place().replace("/", "\\")), "it says where: " + words)
	check(shown_words() == ["Jouer", "Voir la sauvegarde", "Plus tard"] and words_of(page.worlds.safe_button) == "Plus tard", "one big button to play: " + str(shown_words()))
	press("Voir la sauvegarde")
	check(title() == "Tout est sauvegardé", "seeing it closes nothing")
	var copies_before: int = _copies_of("Lac")
	press("Jouer")
	check(await played() and launched[0][0] == OLDER and _copies_of("Lac") == copies_before + 1 and not page.worlds.visible, "then played, its worlds copied before as always: " + str(launched))
	check(zips().size() == 1 and Page.zipped.is_empty(), "one zip; the next risky version will have its own")

func _copies_of(name: String) -> int:
	var at: Array = page.copies().entries(Instances.index_of(""), true).filter(func(each: Dictionary) -> bool: return each.item.name == name)
	return -1 if at.is_empty() else page.copies().count(at[0].folder)

# Rien n'a changé depuis le dernier zip : pas de nouveau, on joue directement, et c'est dit en bas.
func _check_same_zip() -> void:
	page.library.note_played("0.1.3.5")
	page.fill()
	launched.clear()
	page.play_version("0.1.3.3")
	await idle()
	# Pas installée ni publiée : rien ne se télécharge dans un essai.
	page.worlds.close()
	page.stop_job()
	install(Launcher.root, "0.1.3.3")
	page.fill()
	page.play_version("0.1.3.3")
	await idle()
	if title().begins_with("⚠"):
		press(PLAY)
	await idle()
	check(await zipped() and zips().size() == 2, "its worlds were copied since: a new zip: " + title())
	press("Plus tard")
	check(await nothing_starts() and page.status.text.contains("Launcher : "), "« Plus tard » after the zip: nothing is launched")
	playing[0] = true
	page.play_version("0.1.3.3")
	await wait_for(func() -> bool: return page.child != -1)
	check(launched.size() == 1 and zips().size() == 2 and not page.worlds.visible and page.status.text.contains("Déjà sauvegardé le ") and page.status.text.begins_with("Version du jeu 0.1.3.3 ouverte"), "nothing changed since: played at once, and it says so: " + page.status.text)
	playing[0] = false
	await idle()

# Une instance change de version du jeu, puis y joue : un seul zip, avant que ses mondes bougent.
func _check_change() -> void:
	var path := Instances.create("", "Course", CALM)
	for version: String in [CALM, CALM_BEFORE, "0.1.3.5", "0.1.3.3"]:
		install(Instances.versions_of(path), version)
	put(path.path_join("parametres/video.json"), "{}")
	await open_in(path)
	page.play_version(CALM)
	check(await played() and zips().size() == 2, "without a sign, and nothing newer was played there: no zip")
	launched.clear()
	page.play_version(CALM_BEFORE)
	await idle()
	check(await zipped() and Instances.version_of(path) == CALM and launched.is_empty(), "older than the last one played there: the zip first, its version has not changed yet")
	press("Plus tard")
	check(await nothing_starts() and Instances.version_of(path) == CALM and page.status.text.contains("reste dans la version du jeu " + CALM), "« Plus tard »: it stays as it was: " + page.status.text)
	var count := zips().size()
	put(path.path_join("parametres/video.json"), "{\"a\": 1}")
	page.play_version(CALM_BEFORE)
	check(await zipped() and shown_words()[0] == "Jouer", "asked again: a new one")
	press("Jouer")
	check(await played() and Instances.version_of(path) == CALM_BEFORE and zips().size() == count + 1, "changed, then played, with one zip only: " + str([launched, zips().size() - count]))
	# Seulement choisie, sans y jouer : le zip attend qu'on y joue, sauf si ses mondes changent de place.
	launched.clear()
	page.change_version(path, "0.1.3.5", "instances")
	await idle()
	check(Instances.version_of(path) == "0.1.3.5" and zips().size() == count + 1 and not page.worlds.visible, "chosen without playing: not yet")
	page.play_version("0.1.3.5")
	check(await zipped() and zips().size() == count + 2 and launched.is_empty(), "it is made when it is played")
	press("Jouer")
	check(await played(), "then played")
	put(path.path_join("mondes/Île/monde.json"), JSON.stringify({"id": "ile", "name": "Île", "seed": 5}))
	page.change_version(path, "0.1.3.3", "instances")
	check(await zipped() and shown_words()[0] == "Continuer" and Instances.version_of(path) == "0.1.3.5" and zips().size() == count + 3, "its worlds would move: the zip first, even without playing: " + str(shown_words()))
	press("Continuer")
	await idle()
	check(Instances.version_of(path) == "0.1.3.3", "then it changes")

# Téléchargée d'abord, puis le zip, puis jouée.
func _check_download() -> void:
	var path := Instances.create("", "Neuve", CALM)
	install(Instances.versions_of(path), CALM)
	await open_in(path)
	page.library.note_played(CALM)
	page.play_version(CALM_BEFORE)
	check(not page.job.is_empty() and zips().size() > 0, "not there yet: brought first")
	var count := zips().size()
	check(await zipped() and not Launcher.executable(CALM_BEFORE).is_empty() and zips().size() == count + 1 and launched.is_empty(), "then the zip")
	press("Jouer")
	check(await played() and launched[0][0] == CALM_BEFORE and zips().size() == count + 1, "then played: " + str(launched))

# La clé USB retirée.
func _check_gone() -> void:
	var key := trial.path_join("cle")
	DirAccess.make_dir_recursive_absolute(key)
	check(Zip.set_place(key) == "" and Zip.place() == key.path_join(Zip.NAME), "another place")
	if Essais.dedans(key, trial):
		DirAccess.remove_absolute(key.path_join(Zip.NAME))
		DirAccess.remove_absolute(key)
	launched.clear()
	page.library.note_played(CALM)
	page.play_version(CALM_BEFORE)
	await idle()
	var retry := "Réessayer, La clé USB est remise"
	check(title() == "Les sauvegardes ne sont plus là" and shown_words() == [retry, WHERE, ELSEWHERE, LATER], "gone: said, and asked again: " + str(shown_words()))
	press(retry)
	check(title() == "Les sauvegardes ne sont plus là" and launched.is_empty(), "still not there")
	DirAccess.make_dir_recursive_absolute(key)
	press(retry)
	check(await zipped() and zips(key.path_join(Zip.NAME)).size() == 1, "back: the zip is made there")
	press("Plus tard")
	check(Zip.set_place(user) == "" and await nothing_starts(), "back to the usual place")

func _check_failure() -> void:
	var count := zips().size()
	Backup.free_space = func() -> int: return 1048576
	put(Instances.data_of(Instances.chosen).path_join("parametres/video.json"), "{\"b\": 2}")
	page.play_version(CALM_BEFORE)
	await wait_for(func() -> bool: return title() == "Rien n'a été sauvegardé")
	var four := ["Réessayer", "Changer d'endroit", "Jouer sans sauvegarde", LATER]
	check(shown_words() == four and launched.is_empty() and zips().size() == count and page.worlds.rows.get_child(1).text == Zip.last_error and not Zip.last_error.is_empty(), "it failed: why, and four ways on: %s, %s" % [shown_words(), Zip.last_error])
	press("Changer d'endroit")
	check(title() == "Où ranger tes sauvegardes ?" and shown_words().back() == LATER, "« Changer d'endroit »")
	press(LATER)
	check(await nothing_starts(), "« Plus tard »: nothing is launched")
	page.play_version(CALM_BEFORE)
	await wait_for(func() -> bool: return title() == "Rien n'a été sauvegardé")
	press("Jouer sans sauvegarde")
	check(await played() and zips().size() == count, "played without it, because the player wants to")
	launched.clear()
	page.library.note_played(CALM)
	page.play_version(CALM_BEFORE)
	await wait_for(func() -> bool: return title() == "Rien n'a été sauvegardé")
	Backup.free_space = Callable()
	press("Réessayer")
	check(await zipped() and zips().size() == count + 1, "« Réessayer »: made")
	press("Plus tard")
	await idle()

func _check_stopped() -> void:
	var count := zips().size()
	var all := files(user.path_join(Zip.NAME))
	for number in range(200):
		put(Instances.common.path_join("mondes/Grand/zones/zone_%d.bin" % number), "x".repeat(2000))
	page.play_version(CALM_BEFORE)
	check(await working() and shown_words() == ["Arrêter"], "a long work: only « Arrêter »")
	# Échap : pareil.
	var escape := InputEventAction.new()
	escape.action = "ui_cancel"
	escape.pressed = true
	page.worlds._input(escape)
	check(await nothing_starts() and zips().size() == count and files(user.path_join(Zip.NAME)) == all and not page.moving and not page.worlds.visible and page.status.text.contains("Sauvegarde arrêtée"), "stopped: nothing is launched, nothing half made: " + page.status.text)
	check(Instances.version_of(Instances.chosen) == CALM_BEFORE and Page.zipped.is_empty(), "and nothing changed")

# Le zip fait, l'instance s'ouvre dans une autre fenêtre : refusé. On y joue là-bas, puis « Jouer » ici : ce zip-là ne suffit plus.
func _check_refused() -> void:
	var note := Instances.data_of(Instances.chosen).path_join("launcher").path_join(Page.PLAYING_FILE)
	page.play_version(CALM_BEFORE)
	check(await zipped(), "the zip is made")
	put(note, "{}")
	page.note_open = func(_note: String) -> bool: return true
	press("Jouer")
	check(await nothing_starts() and Page.zipped.is_empty() and page.status.text.contains("encore ouverte"), "open in another window since: refused, " + page.status.text)
	page.note_open = func(_note: String) -> bool: return false
	if Essais.dedans(note, trial):
		DirAccess.remove_absolute(note)
	var count := zips().size()
	put(Instances.data_of(Instances.chosen).path_join("parametres/video.json"), "{\"joué là-bas\": 3}")
	page.play_version(CALM_BEFORE)
	check(await zipped() and zips().size() == count + 1 and launched.is_empty(), "played there since: a new zip before playing here")
	press("Plus tard")
	await idle()

# Une autre page, une autre instance, la fenêtre fermée : rien ne se lance tout seul, rien n'est à moitié fait.
func _check_left() -> void:
	put(Instances.common.path_join("mondes/Grand/zones/zone_0.bin"), "z")
	page.play_version(CALM_BEFORE)
	check(await working(), "one more")
	page.hide()
	check(await zipped() and launched.is_empty(), "left during the zip: nothing starts")
	page.show()
	var other := Instances.chosen
	Instances.choose("")
	answer("Jouer")
	check(await nothing_starts() and not page.worlds.visible, "another instance chosen since: « Jouer » no longer starts that one")
	Instances.choose(other)
	page.worlds_index = Instances.index_of(other)
	# Déjà fait, et la page quittée : la suite directe ne part pas non plus.
	page.play_version(CALM_BEFORE)
	check(await working(), "looking at what changed")
	page.hide()
	check(await nothing_starts() and not page.worlds.visible, "already saved, but left: not launched either")
	page.show()
	var count := zips().size()
	put(Instances.common.path_join("mondes/Grand/zones/zone_1.bin"), "y")
	page.play_version(CALM_BEFORE)
	check(await working(), "and another one")
	page.free()
	check(zips().size() == count and files(user.path_join(Zip.NAME)).size() == count and launched.is_empty(), "the window closed during it: no half zip, nothing launched")

# Le panneau de cette version du jeu, quel que soit son numéro du moment.
func _calm_or_risky(version: String, risky: bool) -> void:
	page.launcher.entry_of(version)
	page.launcher.entries[version] = {"title": "Essai", "points": ["Fichiers (panneau orange) : ils bougent."] if risky else ["Un point."], "more": []}

# Ce programme ouvert d'un double-clic dans une instance d'une autre version du jeu, et « Mon jeu » qui le suit.
func _check_own() -> void:
	var path := Instances.create("", "Suivie", "0.1.3.6")
	await open_in(path)
	page.library.note_played("0.1.3.6")
	var mine := Launcher.current_version()
	_calm_or_risky(mine, false)
	check(page.can_zip() and not page._risky(path, mine) and Instances.worlds_settled(path, mine), "a version without a sign, and nothing to move: no zip first (0.1.3.10, #487); its worlds are still copied")
	_calm_or_risky(mine, true)
	page.ask_own_version()
	press("Passer à la " + mine)
	check(await zipped() and shown_words()[0] == "Continuer" and Instances.version_of(path) == "0.1.3.6", "this program is a risky version too: the zip first")
	press("Plus tard")
	check(await nothing_starts() and Instances.version_of(path) == "0.1.3.6", "« Plus tard »: it stays")
	page.upgrade_mine("start")
	await wait_for(func() -> bool: return not page.busy() or page._already != "")
	await idle()
	check(Instances.version_of(path) == mine and page._upgrading.is_empty() and not page.worlds.visible, "« Mon jeu » follows this program: already saved, it goes on by itself")
	var again := Instances.create("", "Encore", "0.1.3.6")
	await open_in(again)
	_calm_or_risky(mine, true)
	Backup.free_space = func() -> int: return 1048576
	page.upgrade_mine("start")
	await wait_for(func() -> bool: return title() == "Rien n'a été sauvegardé")
	check("Continuer sans sauvegarde" in shown_words(), "it failed: " + str(shown_words()))
	press(LATER)
	check(page._upgrading.is_empty() and Instances.version_of(again) == "0.1.3.6" and page.status.text.contains("reste dans la version du jeu 0.1.3.6") and not page.worlds.visible, "« Plus tard »: no other question, and it says so: " + page.status.text)
	Backup.free_space = Callable()

# Le deuxième clic d'un double clic tombe sur la question qui vient d'arriver : il ne compte pas.
func _check_double_click() -> void:
	page.library.note_played("0.1.3.5")
	page.ask_folder = func(_then: Callable) -> void: pass
	page._ask_zip_place({"path": "", "version": OLDER, "chosen": Instances.chosen, "go_on": "Jouer", "then": func() -> void: launched.append("oui"), "stay": func(_why: String) -> void: pass})
	for index in range(3):
		await process_frame
	var button: Button = page.worlds.safe_button
	var click := func(double: bool) -> void:
		for pressed: bool in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = button.get_global_rect().get_center()
			event.global_position = event.position
			event.double_click = double and pressed
			event.pressed = pressed
			root.push_input(event)
	click.call(true)
	check(page.worlds.visible, "the second click of a double click does nothing")
	page.worlds._shown_at -= page.worlds.DOUBLE_CLICK_MS
	click.call(true)
	check(not page.worlds.visible, "later, a click is a click")

# « Tout sauvegarder » (0.1.3.10, #483) : le même zip, demandé par le joueur ; toujours un nouveau, et rien ne se lance ensuite.
func _check_back_up() -> void:
	page.worlds.close()
	page.ask_folder = func(_then: Callable) -> void: check(false, "the Windows folder dialog was not expected")
	launched.clear()
	Page.zipped = {}
	var kept: Array = [Zip.place(), zips(), Backup.made().size()]
	Zip._keep({Zip.PLACE_KEY: ""})
	page.back_up()
	check(title() == "Où ranger tes sauvegardes ?" and shown_words() == [WHERE, ELSEWHERE, LATER], "no place yet: asked, as for the automatic zip: " + str(shown_words()))
	press(LATER)
	check(await nothing_starts() and Zip.place().is_empty() and zips() == kept[1], "« Plus tard »: nothing changes")
	page.back_up()
	press(WHERE)
	check(await working() and shown_words() == ["Arrêter"] and page.moving and page.busy_with().begins_with(Page.TO_SAVE), "being made: the game does not open, « Arrêter » only")
	check(await wait_for(func() -> bool: return title() == "Tout est sauvegardé" and not page.busy()) and Zip.made(true).size() == 1 and shown_words() == ["Voir la sauvegarde", "Fermer"], "made: " + str(shown_words()))
	var made: String = Zip.made(true)[0].path.get_file()
	check(page.worlds.text.text.contains(made) and page.worlds.text.text.contains(Zip.place().replace("/", "\\")) and Backup.made().size() == kept[2] and Zip.made().size() == kept[1].size(), "it says where; no folder, and no automatic zip gone: " + page.worlds.text.text)
	press("Fermer")
	check(await nothing_starts() and Page.zipped.is_empty() and not page.moving, "nothing is launched")
	page.back_up()
	check(await wait_for(func() -> bool: return title() == "Tout est sauvegardé" and not page.busy()) and Zip.made(true).size() == 2, "nothing changed since: a new one all the same, the player asked for it")
	press("Fermer")
	# Le disque plein, puis réessayé.
	Backup.free_space = func() -> int: return 1048576
	page.back_up()
	await wait_for(func() -> bool: return title() == "Rien n'a été sauvegardé")
	check(shown_words() == ["Réessayer", "Changer d'endroit", LATER] and page.wrong.contains(Zip.last_error) and Zip.made(true).size() == 2, "it failed: why, and what to do; nothing about playing: " + str(shown_words()))
	Backup.free_space = Callable()
	press("Réessayer")
	check(await wait_for(func() -> bool: return title() == "Tout est sauvegardé" and not page.busy()) and Zip.made(true).size() == 3 and page.wrong.is_empty(), "« Réessayer »: made")
	press("Fermer")
	page.back_up()
	press("Arrêter")
	await wait_for(func() -> bool: return not page.busy())
	await idle()
	check(Zip.made(true).size() == 3 and not page.worlds.visible and page.status.text.contains("Sauvegarde arrêtée. Rien n'a changé.") and not page.moving, "stopped: nothing half made, and it says so: " + page.status.text)
	check(await nothing_starts(), "still nothing launched")

# La version du jeu de l'instance, puis celle de ce programme : au bureau et dans le launcher.
# Depuis la 0.1.3.9 (#237), ces panneaux ne sont que dans OrbMeka Bureau, un autre programme ; le jeu n'a qu'une porte.
func _check_two_lines() -> void:
	var path := Instances.root.path_join("Course")
	Desk.forced = true
	await open_in(path)
	var version := Instances.version_of(path)
	var mine: String = Desk.APPS.launcher
	check(version != Launcher.current_version() and page.status.text.begins_with("Instance : Course · Version du jeu : %s\nLauncher : %s · " % [version, mine]), "in the launcher: " + page.status.text)
	page.free()
	var screen := _open_screen()
	check(screen.tile_notes.launcher.text == "Instance : Course\nVersion du jeu : %s\nLauncher : %s" % [version, mine] and screen.tile_notes.play.text == "Version du jeu : " + version, "on the desk: " + screen.tile_notes.launcher.text.replace("\n", " / "))
	for size: Array in [[Vector2i(1280, 720), 14.0, path], [Vector2i(800, 450), 14.0, path], [Vector2i(1280, 720), 27.0, path], [Vector2i(800, 450), 27.0, ""]]:
		root.size = size[0]
		screen.settings.values.text_px = size[1]
		Instances.chosen = size[2]
		screen.open("start")
		for index in range(6):
			await process_frame
		var out: Array = screen.tiles.keys().filter(func(id: String) -> bool: return [screen.tile_names[id], screen.tile_notes[id]].any(func(label: Label) -> bool: return label.visible and not screen.tiles[id].get_global_rect().encloses(label.get_global_rect())))
		check(out.is_empty(), "nothing leaves its panel at %s, text %d, « %s »: %s" % [size[0], size[1], screen.tile_notes.play.text, out])
	screen.free()
	# Le jeu s'ouvre : le zip d'avant ne compte plus.
	Desk.forced = null
	Instances.chosen = path
	screen = _open_screen()
	Page.zipped = {"path": "", "version": OLDER}
	screen.app = load("res://tests/launcher_zip_test.gd").Stand.new()
	screen.wanted = "home"
	screen._leave()
	check(Page.zipped.is_empty() and screen.app.left == ["home"], "playing here: the next risky version has its own zip")
	screen.app.free()
	screen.app = null
	root.size = Vector2i(1280, 720)
	screen.free()

func _open_screen() -> Node:
	var screen: Node = load("res://scenes/start.tscn").instantiate()
	screen.online = false
	screen.settings = load("res://scripts/menus/user_settings.gd").new(trial.path_join("reglages.json"))
	root.add_child(screen)
	current_scene = screen
	screen.set_process(false)
	return screen

# À la place des menus du jeu.
class Stand extends Control:
	var left := []
	func leave_start(what: String) -> void:
		left.append(what)
