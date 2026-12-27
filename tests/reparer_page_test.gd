extends "res://tests/reparer_ailleurs_test.gd"
# 0.1.3.7 (#481, #477) : la page « Réparer » (repair_page.gd) et sa question (repair_question.gd) : une seule chose, toute une instance, le reste ; ce qui va
# ensemble ; les deux versions devinées, « Changer », refusé si un monde y perdait ; un autre dossier, arrêté, refusé, repris. Rien ne commence avant « D'accord ».
# Mêmes données que reparer_ailleurs_test.gd. Une partie seulement : … -- _versions _other
const Page = preload("res://scripts/launcher/repair_page.gd")
const Rules = preload("res://scripts/launcher/file_rules.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")

var page: Control
# L'instance d'ici, dans cette version, et une autre plus ancienne.
var alpha := ""
var beta := ""

func _run() -> void:
	if not OS.has_feature("windows"):
		print("(réservé à Windows)\nRESULT: 0 repair page checks, 0 failures")
		quit()
		return
	trial_name = "rp%d" % OS.get_process_id()
	var real := OS.get_environment("APPDATA")
	var real_root := Launcher.root
	trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
	Backup.calm = 0.0
	Repair.young = -1.0
	Repair.running = func() -> Dictionary: return {}
	Elsewhere.ready()
	_build()
	var parts := [_choices, _one_by_one, _together, _versions, _hidden, _open_one, _other, _stops, _notes]
	var wanted := OS.get_cmdline_user_args()
	for part: Callable in parts.filter(func(each: Callable) -> bool: return wanted.is_empty() or each.get_method() in wanted):
		here = "ici%d" % parts.find(part)
		_point_at(here)
		page = Page.new()
		root.add_child(page)
		page.pace = 0.0
		page.use_theme(LauncherTheme.build(1.0, "dark"), "dark")
		page.open()
		page.focus_first()
		await part.call()
		Backup.at_step = Callable()
		check(not Elsewhere.stopping and not Repair.live.is_valid() and not Folders.still, "%s: nothing stays behind" % part.get_method())
		page.free()
	Repair.running = Callable()
	Repair.young = 5.0
	Backup.calm = 2.0
	Instances.common = ""
	Instances.root = ""
	OS.set_environment("APPDATA", real)
	Launcher.root = real_root
	Essais.effacer(trial_name)
	check(not DirAccess.dir_exists_absolute(trial), "nothing of this test is left")
	print("RESULT: %d repair page checks, %d failures" % [checks, failures])
	quit(mini(failures, 100))

func done() -> void:
	while page.working:
		await process_frame

func look() -> void:
	page.look()
	await done()

func place_of(folder: String, name: String) -> String:
	return Versions.worlds_in(folder).filter(func(world: Dictionary) -> bool: return world.name == name)[0].path

# Une fiche de monde vide : elle se refait d'après la liste, ou d'après la copie.
func empty(folder: String, names: Array) -> void:
	for name: String in names:
		put(place_of(folder, name).path_join("monde.json"), "")

func _fill_here() -> void:
	alpha = Instances.create("", "Alpha", now, Instances.FRESH)
	_fill(Instances.index_of(alpha), "A")
	beta = Instances.create("", "Beta", "0.1.2.6", Instances.FRESH)
	_fill(Instances.index_of(beta), "B")

func lines(of := "") -> Array:
	return page.shown.filter(func(each: Dictionary) -> bool: return of.is_empty() or each.where == of)

func _all_words() -> String:
	return " ".join(page.question.find_children("*", "RichTextLabel", true, false).filter(func(label: RichTextLabel) -> bool: return label.visible).map(func(label: RichTextLabel) -> String: return label.text))

# --- Au départ ---

func _choices() -> void:
	check(page.files_button.has_focus() and page.other_button.accessibility_name.begins_with("Un autre dossier"), "two choices, and the keyboard on the first")
	page.other_button.grab_focus()
	page.ask_folder = func(then: Callable) -> void: then.call("")
	page.other_button.pressed.emit()
	check(page.state == Page.START and not page.working and page.other_button.has_focus(), "no folder chosen: nothing happens")
	# Pendant que la fenêtre de Windows est ouverte : une seule à la fois ; et la page a pu être quittée.
	var asked := []
	page.ask_folder = func(then: Callable) -> void: asked.append(then)
	page.other_button.pressed.emit()
	page.other_button.pressed.emit()
	page.hide()
	asked[0].call(far)
	check(asked.size() == 1 and page.state == Page.START and not page.working, "only one window at a time; left meanwhile: nothing begins")
	page.show()

# --- Une chose, une instance, le reste ---

func _one_by_one() -> void:
	_fill_here()
	var before := [worlds(alpha), worlds(beta)]
	empty(alpha, ["A Un", "A Trois", "A Quatre"])
	empty(beta, ["B Un"])
	var files := seen(trial)
	await look()
	check(page.state == Page.FOUND and page.fix_buttons.size() == 4 and page.place_buttons.keys() == ["Alpha"] and seen(trial) == files, "a key for each, and one for the whole instance that has three")
	var card: Control = root.gui_get_focus_owner()
	check(card is Button and card.get_node_or_null(card.focus_neighbor_right) == page.fix_buttons[page.shown.filter(func(each: Dictionary) -> bool: return card.accessibility_name.contains(each.words))[0].id], "the arrow goes from the card to its key")
	check(page.fix_buttons.values().all(func(key: Button) -> bool: return key.focus_mode == Control.FOCUS_ALL and key.accessibility_name.begins_with("Réparer seulement ça : ")), "each key has a name that is read aloud")
	var first: Dictionary = lines("Alpha")[0]
	page.fix_buttons[first.id].grab_focus()
	page.fix_buttons[first.id].pressed.emit()
	check(page.question.visible and first.words in _all_words() and "version %s." % now in _all_words() and page.question.safe_button.has_focus() and seen(trial) == files, "it asks, with the version: nothing has begun — " + _all_words())
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	check(not page.question.visible and page.state == Page.FOUND and page.fix_buttons[first.id].has_focus() and seen(trial) == files, "« Annuler »: nothing changed, back on its key")
	page.fix_buttons[first.id].pressed.emit()
	check(page.back() and not page.question.visible and page.state == Page.FOUND, "the arrow closes only the question")
	page.fix_buttons[first.id].pressed.emit()
	page.question.yes_button.pressed.emit()
	check(page.working and not page.question.visible, "« D'accord »: it begins")
	await done()
	check(page.state == Page.DONE and lines("Alpha").filter(func(each: Dictionary) -> bool: return each.get("done", false)).size() == 1 and page.fix_buttons.size() == 3 and page.heading.text == "C'est réparé. Il reste 3 choses.", "only that one: " + page.heading.text)
	check(seen(beta) == _part_of(files, beta) and Repair.look().size() == 3, "the others are as they were")
	check(page.fix_button.visible and page.fix_button.text == "Réparer le reste", "the rest can follow")
	page.place_buttons["Alpha"].pressed.emit()
	check("Alpha" in page.question.title.text and not "Beta" in _all_words(), "the whole instance: " + page.question.title.text)
	page.question.yes_button.pressed.emit()
	await done()
	check(page.fix_buttons.size() == 1 and worlds(alpha) == before[0] and seen(beta) == _part_of(files, beta), "all of « Alpha », nothing of « Beta »")
	page.fix_button.pressed.emit()
	page.question.yes_button.pressed.emit()
	await done()
	check(page.state == Page.DONE and page.heading.text == "C'est réparé." and not page.fix_button.visible and worlds(beta) == before[1] and Repair.look().is_empty(), "then everything is repaired: " + page.heading.text)

func _part_of(files: Dictionary, folder: String) -> Dictionary:
	var result := {}
	var at := folder.trim_prefix(trial + "/") + "/"
	for name: String in files:
		if name.begins_with(at) and name != at:
			result[name.trim_prefix(at)] = files[name]
	return result

# --- Ce qui va ensemble ---

func _together() -> void:
	_fill_here()
	var before := worlds(beta)
	var file := place_of(beta, "B Un").path_join("monde.json")
	if inside(file):
		DirAccess.rename_absolute(file, file + ".tmp")
	put(beta.path_join("worlds.json"), "{\"version\": 1, \"wor")
	await look()
	var base: Array = lines("Beta").filter(func(each: Dictionary) -> bool: return each.id.get_slice("|", 1) == "base")
	var list: Array = lines("Beta").filter(func(each: Dictionary) -> bool: return each.id.get_slice("|", 1) == "list")
	check(base.size() == 1 and list.size() == 1, "a world and its list: %s" % [page.shown.map(func(each: Dictionary) -> String: return each.id)])
	page.fix_buttons[base[0].id].pressed.emit()
	check("Réparé en même temps" in _all_words() and list[0].words.replace("\n", " ") in _all_words(), "what goes with it is said: " + _all_words())
	page.question.yes_button.pressed.emit()
	await done()
	check(page.shown.size() == 2 and page.shown.all(func(each: Dictionary) -> bool: return each.done) and worlds(beta) == before, "never one half: both are repaired")

# --- Les versions du jeu ---

func choose(version: String) -> void:
	for button: Button in page.question.rows.find_children("*", "Button", true, false):
		if button.get_meta("series", "") == Launcher.group_of(version) and not button.button_pressed:
			button.set_pressed_no_signal(true)
			button.pressed.emit()
			break
	for button: Button in page.question.rows.find_children("*", "Button", true, false):
		if button.get_meta("version", "") == version:
			button.pressed.emit()
			return
	check(false, "the version %s is in the list" % version)

func _versions() -> void:
	_fill_here()
	var before := worlds(beta)
	empty(beta, ["B Un", "B Trois"])
	await look()
	var files := seen(beta)
	# Une seule des deux : sa version reste.
	page.fix_buttons[lines("Beta")[0].id].pressed.emit()
	page.question.change_buttons[0].pressed.emit()
	var tabs: Array = page.question.rows.get_child(1).get_children()
	check(tabs[1].disabled and "toute l'instance" in tabs[1].tooltip_text and tabs[0].button_pressed, "only one thing of an instance: its version cannot change (« %s »)" % tabs[1].tooltip_text)
	page.question.safe_button.pressed.emit()
	check(page.question.visible and page.question.yes_button.visible, "« Retour »: back to the question")
	page.question.close()
	page.place_buttons["Beta"].pressed.emit()
	check("viennent de la version 0.1.2.6" in _all_words() and "pour la version 0.1.2.6" in _all_words() and "même si elle n'est pas juste" in _all_words(), "both versions are guessed, and said: " + _all_words())
	page.question.change_buttons[0].pressed.emit()
	choose("0.1.2.2")
	check(page.question.message.visible and "0.1.2.2" in page.question.message.text and "pour la version 0.1.2.6" in _all_words(), "a version that would harm a world is refused: " + page.question.message.text)
	choose(now)
	check(not page.question.message.visible and "pour la version %s" % now in _all_words(), "this one is fine")
	page.question.rows.get_child(1).get_child(0).pressed.emit()
	choose("0.0.5.1")
	check("viennent de la version 0.0.5.1" in _all_words() and "pour la version %s" % now in _all_words(), "the version they come from: any of them, it is only said")
	page.question.safe_button.pressed.emit()
	check(seen(beta) == files, "nothing has begun")
	page.question.yes_button.pressed.emit()
	await done()
	var last: Dictionary = lines("Beta")[-1]
	check(page.state == Page.DONE and last.done and now in last.words and Instances.version_of(beta) == now and worlds(beta) == before, "repaired, then put in the other version, with every world: %s — %s" % [last.words, last.why])
	check(Repair.look().is_empty() and page.heading.text == "C'est réparé.", "nothing is left: " + page.heading.text)
	check(page.question.series("target").values().all(func(all: Array) -> bool: return not "0.1.2.1" in all) and page.question.series("source")["0.1.2"].has("0.1.2.1"), "a version that was never published can only be where they come from")

# Son nom la cachait (« .Beta ») : réparée, elle en change, et passe quand même à l'autre version.
func _hidden() -> void:
	_fill_here()
	var before := worlds(beta)
	var hidden := beta.get_base_dir().path_join(".Beta")
	check(DirAccess.rename_absolute(beta, hidden) == OK, "hidden")
	await look()
	var its: Array = page.shown.filter(func(each: Dictionary) -> bool: return each.path == hidden)
	check(not its.is_empty() and its.all(func(each: Dictionary) -> bool: return each.can), "seen: %s" % [its.map(func(each: Dictionary) -> String: return each.words)])
	var place := {"path": hidden, "where": its[0].where, "before": "0.1.2.6", "target": now}
	page.fix(its, [place])
	await done()
	var last: Dictionary = page.shown.filter(func(each: Dictionary) -> bool: return each.id.ends_with("|turned|"))[0]
	check(last.done and Instances.version_of(beta) == now and worlds(beta) == before and not DirAccess.dir_exists_absolute(hidden), "it has its name again, and the other version: %s — %s" % [last.words, last.why])

# Celle ouverte ici change de version : le bureau est refait, et n'y reste pas.
func _open_one() -> void:
	_fill_here()
	Launcher.sources = Instances.sources
	Instances._keep({"mon_jeu": "Alpha"})
	Instances.choose(alpha)
	empty(alpha, ["A Un", "A Trois"])
	page.hide()
	var screen: Node = load("res://scenes/start.tscn").instantiate()
	screen.online = false
	root.add_child(screen)
	screen.choose("repair")
	page.free()
	page = screen.option_pages.repair
	page.pace = 0.0
	await look()
	check(Instances.here == alpha and page.place_buttons.has("Alpha"), "the open instance has two things to repair")
	page.place_buttons["Alpha"].pressed.emit()
	page.question.change_buttons[0].pressed.emit()
	choose("0.1.3.5")
	page.question.safe_button.pressed.emit()
	page.question.yes_button.pressed.emit()
	await done()
	check(page.state == Page.DONE and Instances.version_of(alpha) == "0.1.3.5" and lines()[-1].done, "it is in the 0.1.3.5 now: %s" % lines()[-1].why)
	screen.open("start")
	for frame in range(4):
		await process_frame
	var fresh: Array = root.get_children().filter(func(node: Node) -> bool: return node is Node and node.get("option_pages") is Dictionary and not node.is_queued_for_deletion())
	check(fresh.size() == 1 and fresh[0] != screen and Instances.here.is_empty() and Instances.chosen == alpha, "back on the desk: a new screen, that does not stay in it (%s, « %s »)" % [fresh.size(), Instances.here])
	for node: Node in fresh:
		root.remove_child(node)
		node.free()
	page = Page.new()
	root.add_child(page)

# --- Un autre dossier ---

func _other() -> void:
	var folder := trial.path_join("w/mis de côté/OrbMeka")
	copy(far, folder)
	var expected := worlds(far)
	empty(folder, ["P Un"])
	grow_old(folder)
	var before := seen(folder)
	page.ask_folder = func(then: Callable) -> void: then.call(folder.replace("/", "\\"))
	page.other_button.pressed.emit()
	check(page.state == Page.EXAMINING and page.stop_button.visible and page.stop_button.has_focus(), "it looks at this folder, and can be stopped")
	await done()
	check(page.question.visible and "4 mondes" in _all_words() and "0.1.2.6" in _all_words() and page.question.name_field.text == "OrbMeka (réparé)" and there().is_empty(), "what is inside is said, nothing is copied yet: " + _all_words())
	page.question.name_field.text = "  "
	page.question.yes_button.pressed.emit()
	check(page.question.visible and page.question.message.visible and not page.working, "no name: " + page.question.message.text)
	page.question.name_field.text = "Mes vieux mondes"
	page.question.change_buttons[0].pressed.emit()
	choose("0.1.2.2")
	check(page.question.message.visible, "too old for them: " + page.question.message.text)
	page.question.safe_button.pressed.emit()
	check(page.question.name_field.text == "Mes vieux mondes", "the name stays after « Changer »")
	page.question.yes_button.pressed.emit()
	await done()
	var made := Instances.root.path_join("Mes vieux mondes")
	check(page.state == Page.BROUGHT and page.heading.text == "C'est réparé : 4 mondes retrouvés." and Instances.is_instance(made) and Instances.version_of(made) == now, page.heading.text + " " + Elsewhere.last_error)
	check(worlds(made) == expected and seen(folder) == before, "every world is there, and the chosen folder has not changed")
	check(Rules.tidied().all(func(line: Dictionary) -> bool: return not ".en-cours-" in line.de), "nothing is noted about its draft: %s" % [Rules.tidied()])
	check(page.shown[0].words.begins_with("Nouvelle instance") and page.shown.any(func(each: Dictionary) -> bool: return "P Un" in each.words and each.done), "what was repaired is said")
	var heard := [0]
	page.instances_wanted.connect(func() -> void: heard[0] += 1)
	page.instances_button.pressed.emit()
	check(heard[0] == 1, "« Voir mes instances »")
	# Rien d'OrbMeka dedans.
	put(trial.path_join("w/Photos/a.txt"), "rien")
	page.ask_folder = func(then: Callable) -> void: then.call(trial.path_join("w/Photos"))
	page.choose_button.pressed.emit()
	await done()
	check(page.state == Page.REFUSED and page.shown[0].words == Elsewhere.NOTHING and page.choose_button.visible and there() == ["Mes vieux mondes"], "refused, and why: " + page.shown[0].words)
	check(page.back() and page.state == Page.START, "back to the choice")

# « Arrêter », la flèche, ou partir : rien ne reste.
func _stops() -> void:
	Backup.at_step = func(_name: String, _path: String) -> bool:
		OS.delay_msec(60)
		return false
	var ways := {"« Arrêter »": func() -> void: page.stop_button.pressed.emit(), "the arrow": func() -> void: page.back(), "leaving": func() -> void: page.hide()}
	for way: String in ways:
		page.examine(far)
		await done()
		page.question.yes_button.pressed.emit()
		check(page.state == Page.BRINGING and page.stop_button.visible, "it copies")
		while page._worker == null:
			await process_frame
		ways[way].call()
		await done()
		page.show()
		page.open()
		check(page.state == Page.START and there().is_empty() and not Elsewhere.stopping, "%s: it stops, nothing is left (%s)" % [way, there()])
	page.examine(far)
	page.stop_button.pressed.emit()
	await done()
	check(page.state == Page.START and not page.question.visible and not Elsewhere.stopping, "stopped before it begins: nothing")
	# Elle attend le launcher, qui sauvegarde : « Arrêter » n'arrête qu'elle.
	var elsewhere := [true]
	page.busy_elsewhere = func() -> bool: return elsewhere[0]
	page.examine(far)
	for frame in range(4):
		await process_frame
	check(page.working and page._worker == null, "it waits for the launcher")
	page.stop_button.pressed.emit()
	check(not Backup.stopping, "« Arrêter » does not stop the backup of the launcher")
	await done()
	check(page.state == Page.START and not Elsewhere.stopping and not Repair.stopping, "only what was waiting")
	page.busy_elsewhere = Callable()

# --- Bon à savoir ---

func _notes() -> void:
	put(Instances.common.path_join("launcher/0.1.2.6/OrbMeka.exe"), "rien")
	_fill(Instances.common.path_join("worlds.json"), "P")
	await look()
	var button: Button = page.list.get_child(-2)
	check(page.state == Page.GOOD and button.text == "Bon à savoir" and not page.list.get_child(-1).visible, "all is well; good to know is folded: %s" % [page._notes])
	button.button_pressed = true
	check(page.list.get_child(-1).visible and page.list.get_child(-1).get_child_count() == page._notes.size(), "it opens")
