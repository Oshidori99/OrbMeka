extends SceneTree
# 0.1.3.10 (#458, demande de l'utilisateur) : la page « Stockage » (scripts/launcher/storage.gd et storage_page.gd) : chaque octet compté une fois et à sa place, une version du
# jeu en liens physiques une seule fois, rien à travers un lien de Windows, seul le cache s'efface (et jamais ce qu'il y a derrière un lien), les sauvegardes, le nombre de
# zips gardés. Supprimer pour de vrai : tests/stockage_supprimer_test.gd. Tout dans un dossier d'essai ; aucun autre programme du jeu.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Backup = preload("res://scripts/launcher/backup.gd")
const ZipBackup = preload("res://scripts/launcher/zip_backup.gd")
const Storage = preload("res://scripts/launcher/storage.gd")
const Page = preload("res://scripts/launcher/storage_page.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
const Essais = preload("res://tools/essais.gd")
var checks := 0
var failures := 0
var trial := ""
var trial_name := "tests/stockage/st%d" % OS.get_process_id()
var usual_root := Launcher.root
var base := ""
var mine := ""
var other := ""
var outside := ""
var page: Control
var went := []

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _run() -> void:
	_check_words()
	if not Launcher.supported():
		print("RESULT: %d stockage checks, %d failures (Windows only)" % [checks, failures])
		quit(0 if failures == 0 else 1)
		return
	Desk.forced = true
	Backup.calm = 0.0
	trial = ProjectSettings.globalize_path(Essais.ROOT.path_join(trial_name))
	_make_pc()
	_check_count()
	_check_deep()
	_check_behind()
	_check_stop()
	_check_saves()
	await _check_page()
	await _check_number()
	await _check_example()
	_check_cache()
	Desk.forced = null
	Launcher.root = usual_root
	Instances.common = ""
	Instances.root = ""
	ZipBackup.home = ""
	Essais._remove_folder(Essais.ROOT.path_join(trial_name))
	check(not DirAccess.dir_exists_absolute(trial), "nothing of this test is left")
	print("RESULT: %d stockage checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# --- Outils ---

func put(path: String, size: int) -> void:
	if not Essais.dedans(path, trial):
		check(false, "written only in the trial folder: « %s »" % path)
		return
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var bytes := PackedByteArray()
	bytes.resize(size)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()

func link(kind: String, at: String, to: String) -> void:
	if Essais.dedans(at, trial) and Essais.dedans(to, trial):
		DirAccess.make_dir_recursive_absolute(at.get_base_dir())
		OS.execute("cmd.exe", ["/c", "mklink", kind, at.replace("/", "\\"), to.replace("/", "\\")])

# Un faux PC. Chaque sorte de chose a sa taille à elle, pour voir où elle est comptée.
func _make_pc() -> void:
	base = trial.path_join("data")
	Instances.common = base.path_join("OrbMeka")
	Instances.root = base.path_join(Instances.FOLDER)
	Launcher.root = Instances.common.path_join("launcher")
	ZipBackup.home = trial.path_join("Utilisateur")
	DirAccess.make_dir_recursive_absolute(ZipBackup.home)
	mine = Instances.root.path_join("Mon jeu")
	other = Instances.root.path_join("Famille/Course")
	outside = trial.path_join("ailleurs")
	put(outside.path_join("photo.jpg"), 5000000)
	var common := Instances.common
	put(common.path_join("worlds.json"), 11)
	put(common.path_join("launcher/bibliotheque.json"), 13)
	put(common.path_join("launcher/0.1.3.5/OrbMeka.exe"), 100000)
	put(common.path_join("launcher/0.1.2.6/OrbMeka.exe"), 100000)
	put(common.path_join("logs/godot.log"), 17)
	put(common.path_join("mondes/Lac/monde.json"), 1000)
	put(common.path_join("mondes/Lac/copies/une/zones/a.bin"), 300)
	put(common.path_join("mondes-securises/Vieux/monde.json"), 2000)
	put(common.path_join("shader_cache/x/a.cache"), 40000)
	put(common.path_join("vulkan/b.cache"), 50000)
	put(common.path_join("cache/graines/1.bin"), 60000)
	for path: String in [mine, other]:
		put(path.path_join("instance.json"), 19)
		put(path.path_join("mondes/Île/monde.json"), 7000)
	# Des noms du joueur, pas ceux du cache ni des copies.
	put(mine.path_join("mondes/cache/monde.json"), 70)
	put(mine.path_join("mondes/En famille/copies/monde.json"), 71)
	put(mine.path_join("copie-des-mondes/Île/une/zones/a.bin"), 400)
	put(mine.path_join("cache/graines/2.bin"), 61)
	# La même version du jeu, sous un autre nom de programme : le même fichier. Et une copie, elle, prend sa place.
	link("/H", mine.path_join("launcher/versions/0.1.3.5/OrbMeka.jeu"), common.path_join("launcher/0.1.3.5/OrbMeka.exe"))
	link("/H", other.path_join("versions-du-jeu/0.1.3.5/OrbMeka.jeu"), common.path_join("launcher/0.1.3.5/OrbMeka.exe"))
	put(other.path_join("versions-du-jeu/0.1.3.4/OrbMeka.exe"), 100000)
	# Des liens de Windows : jamais suivis.
	link("/J", mine.path_join("shader_cache"), common.path_join("shader_cache"))
	link("/J", common.path_join("launcher/liens/abc/Godot/app_userdata/OrbMeka"), mine)
	link("/J", mine.path_join("mondes/lien"), outside)
	link("/J", common.path_join("cache/lien"), outside)
	put(Instances.bureau().path_join("organisation.json"), 23)
	put(Instances.bureau().path_join("applications/poubelle/contenu/x/contenu/monde.json"), 900)
	put(base.path_join(Instances.ASIDE).path_join("un/monde.json"), 800)
	put(base.path_join(Desk.PLACE).path_join("OrbMeka-Bureau.exe"), 3000)
	link("/H", base.path_join(Desk.PLACE).path_join("versions/0.1/OrbMeka-Bureau.exe"), base.path_join(Desk.PLACE).path_join("OrbMeka-Bureau.exe"))
	put(base.path_join(Desk.ENGINE).path_join("logs/godot.log"), 29)
	put(base.path_join("Autre jeu/sauvegarde.bin"), 999999)

func dated(place: String, result := {}) -> Dictionary:
	for name: String in Folders.names_in(place, true):
		result[place.path_join(name)] = [FileAccess.get_modified_time(place.path_join(name)), FileAccess.get_size(place.path_join(name))]
	for name: String in Folders.names_in(place):
		result[place.path_join(name)] = []
		if not Instances._is_link(place.path_join(name)):
			dated(place.path_join(name), result)
	return result

func place_of(found: Dictionary, path: String) -> Dictionary:
	return found.places.filter(func(place: Dictionary) -> bool: return place.path == path)[0]

# --- Essais ---

func _check_words() -> void:
	var giga := 1073741824
	for each: Array in [[0, "0,00 sur 3 Go"], [giga, "1,00 sur 3 Go"], [3 * giga, "3,00 sur 3 Go"], [3 * giga + 1, "3,00 Go"], [5 * giga, "5,00 Go"], [int(12.5 * giga), "12,50 Go"]]:
		check(Storage.total_text(each[0]) == each[1], "%d: %s" % [each[0], Storage.total_text(each[0])])

func _check_count() -> void:
	check(Instances._is_link(mine.path_join("shader_cache")) and Instances._is_link(mine.path_join("mondes/lien")) and Instances._is_link(Instances.common.path_join("launcher/liens/abc/Godot/app_userdata/OrbMeka")) and Instances._is_link(Instances.common.path_join("cache/lien")), "the links are there")
	check(FileAccess.get_size(mine.path_join("launcher/versions/0.1.3.5/OrbMeka.jeu")) == 100000 and FileAccess.get_size(other.path_join("versions-du-jeu/0.1.3.5/OrbMeka.jeu")) == 100000, "and the same program at three places")
	var before := dated(trial)
	var steps := []
	var found := Storage.new().measure(func(bytes: int) -> void: steps.append(bytes))
	check(dated(trial) == before, "counting changes nothing")
	var parts: Dictionary = found.parts
	check(parts.versions == 300000, "the same file at three places counts once, a real copy counts: %d" % parts.versions)
	check(parts.worlds == 1000 + 2000 + 7000 * 2 + 70 + 71, "worlds, old ones included, nothing through a link: %d" % parts.worlds)
	check(parts.copies == 300 + 400, "copies, inside a world too; a world folder called « copies » is not one: %d" % parts.copies)
	check(parts.cache == 40000 + 50000 + 60000 + 61, "the cache, once, and not a world called « cache »: %d" % parts.cache)
	check(parts.trash == 900 and parts.saves == 800 and found.aside == 800, "the bin, and what « Réparer » put aside: %d, %d" % [parts.trash, parts.saves])
	check(parts.instances == 7000 * 2 + 70 + 71 + 400 + 19 * 2, "the instances: worlds, copies and settings, without the versions of the game: %d" % parts.instances)
	check(found.other == 11 + 13 + 17 + 19 * 2 + 23 + 3000 + 29, "the rest, the desk counted once: %d" % found.other)
	check(found.total == parts.versions + parts.worlds + parts.copies + parts.cache + parts.trash + parts.saves + found.other, "every byte once: %d" % found.total)
	check(not found.unsure and found.places.size() == 3 and place_of(found, mine).versions == 100000 and place_of(found, "").worlds == 3000 and place_of(found, other).name == "Course", "place by place: " + str(found.places))
	check(steps.all(func(bytes: int) -> bool: return bytes <= found.total), "the number shown meanwhile never goes too far")

# Une adresse trop longue pour Windows : dit, jamais compté comme vide sans rien dire.
func _check_deep() -> void:
	var deep := mine.path_join("mondes/Long")
	while Folders.wide(deep) < 225:
		deep = deep.path_join("dossier")
	DirAccess.make_dir_recursive_absolute(deep)
	var inside := deep
	# Par un nom court, comme le ferait une version du jeu à travers son lien.
	link("/J", trial.path_join("court"), deep)
	DirAccess.make_dir_recursive_absolute(trial.path_join("court/" + "x".repeat(60)))
	put(trial.path_join("court/" + "x".repeat(60) + "/a.bin"), 10)
	check(Folders.wide(inside) + 61 > Folders.DEEPEST and Storage.new().measure().unsure, "too long an address: said")
	Essais._remove_folder(ProjectSettings.localize_path(trial.path_join("court/" + "x".repeat(60))))
	DirAccess.remove_absolute(trial.path_join("court"))
	Essais._remove_folder(ProjectSettings.localize_path(mine.path_join("mondes/Long")))
	check(not Storage.new().measure().unsure, "gone: everything is read again")

# Un groupe d'instances rangé ailleurs par un lien (relecture du 27.12) : ni compté, ni vidé.
func _check_behind() -> void:
	var real := outside.path_join("Groupe/Loin")
	put(real.path_join("instance.json"), 19)
	put(real.path_join("cache/graines/3.bin"), 5000)
	put(real.path_join("mondes/Loin/monde.json"), 6000)
	var before := Storage.new().measure()
	var group := Instances.root.path_join("Groupe")
	link("/J", group, outside.path_join("Groupe"))
	check(Instances._all().has(group.path_join("Loin")) and not Storage._straight(group.path_join("Loin/cache")) and Storage._straight(mine.path_join("cache")), "an instance behind a link is seen")
	var found := Storage.new().measure()
	check(found.total == before.total and found.places.size() == before.places.size() and found.unsure and not before.unsure, "not counted, and said")
	check(not Storage.cache_folders().any(func(path: String) -> bool: return path.begins_with(group)), "its cache is not to be emptied")
	var storage := Storage.new()
	storage._empty(group.path_join("Loin/cache"), Storage.cache_folders())
	check(FileAccess.get_size(real.path_join("cache/graines/3.bin")) == 5000, "nothing is erased there")
	DirAccess.remove_absolute(group)
	check(not DirAccess.dir_exists_absolute(group) and FileAccess.file_exists(real.path_join("instance.json")), "(only the link of this test goes)")

func _check_stop() -> void:
	var storage := Storage.new()
	storage.stopping = true
	var before := dated(trial)
	check(storage.measure().is_empty(), "stopped: no number that would be wrong")
	storage.empty_cache()
	check(dated(trial) == before, "and nothing is erased")

func _check_saves() -> void:
	check(Storage.saves().is_empty(), "no backup yet")
	# Un ancien dossier, un zip du joueur, et des zips automatiques.
	var folder := Backup.make()
	check(not folder.is_empty() and ZipBackup.set_place(ZipBackup.proposed()) == "", "an old folder: " + Backup.last_error)
	var own := ZipBackup.make(Callable(), true)
	var auto := ZipBackup.make()
	var saves := Storage.saves()
	check(saves.size() == 3 and saves.map(func(each: Dictionary) -> Array: return [each.path, each.auto, each.folder]).all(func(each: Array) -> bool: return each in [[folder, false, true], [own, false, false], [auto, true, false]]), "all three, each with its kind: " + str(saves))
	var found := Storage.new().measure()
	check(found.parts.saves == 800 + FileAccess.get_size(own) + FileAccess.get_size(auto) + dated(folder).values().reduce(func(sum: int, each: Array) -> int: return sum + (0 if each.is_empty() else each[1]), 0), "counted: %d" % found.parts.saves)
	var before := dated(trial)
	for path: String in ["", "res://project.godot", mine, base.path_join(Instances.ASIDE), Backup.folder(), ZipBackup.place(), folder.path_join("OrbMeka"), outside.path_join("photo.jpg"), folder + "/"]:
		Storage.remove_save(path)
	check(dated(trial) == before and FileAccess.file_exists("res://project.godot"), "anything else than a backup is refused")
	check(Storage.remove_save(folder) == "" and not DirAccess.dir_exists_absolute(folder) and Folders.names_in(Backup.folder()).is_empty(), "the old folder is gone, nothing half erased")
	var left := dated(trial)
	check(before.keys().all(func(path: String) -> bool: return left.has(path) or path == folder or path.begins_with(folder + "/")) and left.keys().all(func(path: String) -> bool: return left[path] == before.get(path)), "and only it")
	check(Storage.remove_save(own) == "" and not FileAccess.file_exists(own) and FileAccess.file_exists(auto), "then the player's zip")
	check(Storage.remove_save(auto) == "" and not FileAccess.file_exists(auto) and ZipBackup._ours().is_empty(), "then the automatic one")
	DirAccess.rename_absolute(ZipBackup.home, trial.path_join("Parti"))
	check(Storage.new().measure().missing == ZipBackup.place(), "the USB key is gone: said")
	DirAccess.rename_absolute(trial.path_join("Parti"), ZipBackup.home)

func ready() -> bool:
	var until := Time.get_ticks_msec() + 20000
	while (page._worker != null or page.busy) and Time.get_ticks_msec() < until:
		await process_frame
	return page._worker == null

func click(words: String) -> void:
	for button: Button in page.questions.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and button.text == words:
			button.pressed.emit()
			return
	check(false, "« %s » can be clicked" % words)

func item_of(path: String, part: String, version: String) -> Dictionary:
	return place_of(page.found, path)["items"][part].filter(func(item: Dictionary) -> bool: return item.version == version)[0]

func open_list(part: String, path: String) -> Dictionary:
	page.opened["%s|%s" % [part, path]] = true
	page.choose(part)
	return page.rows

func _check_page() -> void:
	root.size = Vector2i(1280, 720)
	page = Page.new()
	root.add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.use_theme(LauncherTheme.build(1.0, "dark"), "dark")
	page.go.connect(func(to: String, instance: String) -> void: went.append([to, instance]))
	var start := Time.get_ticks_msec()
	page.open()
	check(Time.get_ticks_msec() - start < 100 and page.tiles.versions.button.disabled and page.total.text.ends_with("…"), "opened at once, still counting")
	check(await ready() and page.total.text == Storage.total_text(page.found.total) and not page.tiles.versions.button.disabled, "counted: " + page.total.text)
	check(page.busy_with() == "", "counting is nothing important")
	page.focus_first()
	check(root.gui_get_focus_owner() == page.tiles.versions.button and page.shown_part == Storage.VERSIONS, "the versions of the game first")
	check(page.rows.size() == 3 and page.rows.has("versions|") and not page.rows.has("versions||0.1.3.5"), "one folded list for each place: " + str(page.rows.keys()))
	# Une liste dépliée au clavier : le choix y reste.
	page.rows["versions|"].open.grab_focus()
	page.rows["versions|"].open.pressed.emit()
	check(page.rows.has("versions||0.1.3.5") and page.rows.has("versions||0.1.2.6") and root.gui_get_focus_owner() == page.rows["versions|"].open, "unfolded: its versions, the keyboard stays there")
	var rows := open_list(Storage.VERSIONS, other)
	check(rows.has("versions||0.1.3.5") and rows.has("versions|%s|0.1.3.5" % other) and rows.has("versions|%s|0.1.3.4" % other), "several lists at once")
	page.ask_version(place_of(page.found, ""), item_of("", Storage.VERSIONS, "0.1.3.5"), false)
	var said: String = page.questions.find_children("*", "RichTextLabel", true, false).reduce(func(sum: String, label: RichTextLabel) -> String: return sum + label.get_parsed_text() + "\n", "")
	check(rows["versions||0.1.3.5"].has("all") and not rows["versions|%s|0.1.3.4" % other].has("all") and page.questions.visible and said.contains("ne libère rien") and said.contains("« Mon jeu »") and said.contains("« Course »") and said.contains("Tes mondes restent"), "a shared version: where, and what it frees: " + said)
	check(page.back() and not page.questions.visible and not page.back(), "back: the question only, then out")
	page.rows["versions|"].launcher.pressed.emit()
	check(went == [["launcher", ""]], "to the launcher of that place")
	rows = open_list(Storage.WORLDS, other)
	check(page.lists.get_child_count() > 0 and rows.has("worlds|" + other), "worlds, place by place")
	rows = open_list(Storage.INSTANCES, mine)
	check(not rows.has("instances|") and rows.has("instances|" + other), "instances: not the folder of the old versions")
	page.choose(Storage.SAVES)
	check(page.saving.visible and not page.lists.visible and page.save_button.is_visible_in_tree(), "the backups, with their button")
	var asked := []
	page.back_up_wanted.connect(func() -> void: asked.append(true))
	page.save_button.pressed.emit()
	check(asked == [true], "« Tout sauvegarder » is asked to the launcher")
	# Une sauvegarde, supprimée après avoir confirmé.
	var own := ZipBackup.make(Callable(), true)
	page.open()
	await ready()
	check(page.saves.get_child_count() == 2, "the backup and what was put aside are listed")
	page.ask_remove(page.found.saves[0])
	check(page.questions.visible and page.back() and FileAccess.file_exists(own), "asked first; « back » changes nothing")
	page.ask_remove(page.found.saves[0])
	click("Supprimer pour toujours")
	check(page.busy_with() == "supprimer une sauvegarde", "important while it lasts")
	page.open()
	await ready()
	check(not FileAccess.file_exists(own) and page.saves.get_child_count() == 1 and page.status.text == "Sauvegarde supprimée.", "gone, and said: " + page.status.text)
	# La page s'en va pendant le calcul.
	page.open()
	page.hide()
	check(page._worker == null, "hidden: nothing is read any more")
	# Un disque endormi : le comptage arrêté répond tard, l'écran ne l'attend pas.
	page.show()
	page._worker = Thread.new()
	page._worker.start(func() -> void: OS.delay_msec(1500))
	start = Time.get_ticks_msec()
	page.hide()
	check(page._worker == null and Time.get_ticks_msec() - start < 500 and page._late.size() == 1, "a sleeping disk: the screen does not wait: %d ms" % (Time.get_ticks_msec() - start))
	while Time.get_ticks_msec() - start < 5000 and not page._late.is_empty():
		await process_frame
	check(page._late.is_empty(), "and that one ends by itself")
	page.show()
	page.open()
	page.open()
	check(await ready() and not page.found.is_empty(), "opened twice in a row: counted once more")

func _check_number() -> void:
	for day in range(1, 13):
		var name := "OrbMeka 2026-01-%02d 10h00 - version 0.1.3.8.zip" % day
		put(ZipBackup.place().path_join(name), day)
		ZipBackup._keep({ZipBackup.MADE_KEY: ZipBackup._ours().merged({name: day})})
	page.open()
	await ready()
	check(page.number.text == "10" and page.number_note.text.contains("les 3 plus anciens"), "ten by default, and what the next one will erase: " + page.number_note.text)
	page.fewer.pressed.emit()
	check(ZipBackup.kept() == 9 and page.number.text == "9" and page.number_note.text.contains("les 4 plus anciens") and page.number_note.text.contains("Rien ne s'efface maintenant") and ZipBackup.made().size() == 12, "fewer: nothing goes now, and it says what will: " + page.number_note.text)
	# Un clic ne lit pas le disque des zips : le nombre vient du comptage.
	DirAccess.rename_absolute(ZipBackup.place(), ZipBackup.place() + " parti")
	page.more.pressed.emit()
	page.fewer.pressed.emit()
	check(page.found.autos == 12 and page.number_note.text.contains("les 4 plus anciens"), "the disk of the zips is not read again: " + page.number_note.text)
	DirAccess.rename_absolute(ZipBackup.place() + " parti", ZipBackup.place())
	page.all_button.pressed.emit()
	check(ZipBackup.kept() == 0 and page.number_note.text.begins_with("Aucun ne s'efface") and page.fewer.disabled and page.more.disabled, "all of them")
	page.all_button.pressed.emit()
	page.more.pressed.emit()
	check(ZipBackup.kept() == 10 and not page.all_button.button_pressed, "back to the number before, then one more")
	page.keep(1)
	check(ZipBackup.kept() == 1 and page.fewer.disabled, "never less than one")

func _check_example() -> void:
	page.free()
	var before := dated(trial)
	page = Page.new()
	page.examples = Page.example()
	var times := [0]
	page.filled = func() -> void: times[0] += 1
	root.add_child(page)
	page.use_theme(LauncherTheme.build(1.0, "light"), "light")
	page.open()
	check(page._worker == null and times[0] == 1 and page.total.text == "1,00 sur 3 Go" and page.saves.get_child_count() == 2, "on the Web: the examples, nothing is read")
	page.choose(Storage.WORLDS)
	page.rows["worlds|"].open.pressed.emit()
	check(page.rows.has("worlds||exemple/mondes/Premier monde") and page.free_buttons().size() == 6 + 3, "and its lists unfold: " + str(page.rows.keys()))
	page.free()
	await process_frame
	check(dated(trial) == before, "nothing is written")

func _check_cache() -> void:
	var before := dated(trial)
	var folders := Storage.cache_folders()
	check(folders.size() == 4 and not mine.path_join("shader_cache") in folders, "the real places of the cache only: " + str(folders))
	Desk.forced = false
	check(Storage.new().empty_cache() == Storage.IN_GAME and dated(trial) == before, "never from the game itself")
	Desk.forced = true
	# Un autre programme joue dans une instance.
	var ready_file := trial.path_join("tenue.txt")
	var sign_file := mine.path_join("launcher/%s-1.txt" % Folders.OPEN_FILE)
	put(sign_file, 1)
	var pid := OS.create_process("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", "$f=[IO.File]::Open('%s','Open','Read','Read'); Set-Content -LiteralPath '%s' -Value 1; Start-Sleep 30" % [sign_file, ready_file]])
	var until := Time.get_ticks_msec() + 15000
	while not FileAccess.file_exists(ready_file) and Time.get_ticks_msec() < until:
		OS.delay_msec(50)
	var why := Storage.new().empty_cache()
	check(why == Storage.PLAYING % "Mon jeu" and FileAccess.file_exists(Instances.common.path_join("shader_cache/x/a.cache")), "the game is open: refused, " + why)
	OS.kill(pid)
	until = Time.get_ticks_msec() + 5000
	while Folders.Files.held(sign_file.get_base_dir(), Folders.OPEN_FILE) and Time.get_ticks_msec() < until:
		OS.delay_msec(50)
	DirAccess.remove_absolute(ready_file)
	# Une version du jeu d'avant la 0.1.3.4, sans signe : la note de son launcher.
	var note := other.path_join("launcher/retour-en-cours.json")
	put(note, 1)
	var old_one := Storage.new()
	old_one.note_open = func(path: String) -> bool: return path == note
	check(old_one.empty_cache() == Storage.PLAYING % "Course" and FileAccess.file_exists(Instances.common.path_join("shader_cache/x/a.cache")), "an old version of the game plays: refused too")
	check(not Storage.new().note_open.call(note), "a note without a program does not say that it plays")
	DirAccess.remove_absolute(note)
	DirAccess.remove_absolute(note.get_base_dir())
	var storage := Storage.new()
	for path: String in ["", "res://", mine, mine.path_join("mondes/cache"), Instances.common, folders[0] + "/../mondes"]:
		storage._empty(path, folders)
	var now := dated(trial)
	var changed := (before.keys() + now.keys()).filter(func(path: String) -> bool: return before.get(path) != now.get(path))
	check(changed.is_empty(), "any other address is refused, a world called « cache » too: " + str(changed))
	check(storage.empty_cache() == "", "emptied")
	var after := dated(trial)
	var gone := before.keys().filter(func(path: String) -> bool: return not after.has(path))
	check(gone.all(func(path: String) -> bool: return folders.any(func(folder: String) -> bool: return path.begins_with(folder + "/"))) and gone.size() == 8, "only what was in the cache: " + str(gone))
	check(folders.all(DirAccess.dir_exists_absolute) and Instances._is_link(mine.path_join("shader_cache")), "its folders and the link to it stay")
	check(FileAccess.get_size(outside.path_join("photo.jpg")) == 5000000 and not DirAccess.dir_exists_absolute(Instances.common.path_join("cache/lien")), "a link in it: only the link goes, never what is behind it")
	check(Storage.new().measure().parts.cache == 0, "nothing left to empty")
