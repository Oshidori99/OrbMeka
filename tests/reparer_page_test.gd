extends "res://tests/reparer_ailleurs_test.gd"
# 0.1.3.7 (#481, #477) : la page « Réparer » (repair_page.gd) et sa question (repair_question.gd) : une seule chose, toute une instance, le reste ; ce qui va
# ensemble ; les deux versions devinées, « Changer », refusé si un monde y perdait ; un autre dossier, arrêté, refusé, repris. Rien ne commence avant « D'accord ».
# Mêmes données que reparer_ailleurs_test.gd. Une partie seulement : … -- _versions _other
const Page = preload("res://scripts/launcher/repair_page.gd")
const Rules = preload("res://scripts/launcher/file_rules.gd")
const ZipFiles = preload("res://scripts/launcher/zip_files.gd")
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
	var parts := [_choices, _one_by_one, _together, _versions, _hidden, _later, _open_one, _other, _someone_else, _apart, _stops, _notes]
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
	check(page.question.visible and page.question.safe_button.has_focus() and page.question.folder_button.accessibility_name.begins_with("Un dossier") and page.question.zip_button.accessibility_name.begins_with("Un fichier zip"), "a folder, or a zip: two pictures")
	page.question.safe_button.pressed.emit()
	check(not page.question.visible and page.state == Page.START and page.other_button.has_focus(), "« Annuler »: nothing happens")
	other("folder")
	check(page.state == Page.START and not page.working and page.other_button.has_focus(), "no folder chosen: nothing happens")
	# Pendant que la fenêtre de Windows est ouverte : une seule à la fois ; et la page a pu être quittée.
	var asked := []
	page.ask_folder = func(then: Callable) -> void: asked.append(then)
	other("folder")
	other("folder")
	page.hide()
	asked[0].call(far)
	check(asked.size() == 1 and page.state == Page.START and not page.working, "only one window at a time; left meanwhile: nothing begins")
	page.show()

# « Un autre dossier », puis l'une des deux images.
func other(what: String, button: Button = page.other_button) -> void:
	button.pressed.emit()
	if page.question.visible:
		page.question[what + "_button"].pressed.emit()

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

# Une version du jeu plus récente que ce bureau (#495) : réparée quand même, et elle y reste. Rangée autrement : dite, jamais touchée, et un bouton mène aux versions
# d'OrbMeka Bureau.
func _later() -> void:
	_fill_here()
	empty(alpha, ["A Un"])
	empty(beta, ["B Un"])
	var note := beta.path_join("instance.json")
	put(note, JSON.stringify(Instances._read_note(beta).merged({"version": "9.9.9"}, true)))
	await look()
	check(lines("Beta").size() == 1 and lines("Beta")[0].can and page.update_buttons.is_empty() and page.fix_buttons.size() == 2, "a later version of the game, arranged as today: repaired like the others: %s" % [lines()])
	var place: Dictionary = page._versions_of(lines("Beta")[0], lines("Beta"))
	check(place.target == "9.9.9" and not place.fits.call(now).ok and page.question.series("target", [place.source, place.before])["9.9.9"].has("9.9.9"), "it stays in its version: « %s »" % place.fits.call(now).why)
	# Par le raccourci « Réparer », sans code : réparer, oui ; changer la version du jeu de l'instance d'un joueur, non.
	var players: GDScript = Instances.Players
	var lea := Instances.add_player("Léa")
	check(place.free and players.set_code(lea, "1234") and players.pass_to(lea), "Léa, with a code " + Instances.last_error)
	players.entered = ""
	place = page._versions_of(lines("Beta")[0], lines("Beta"))
	check(players.locked() and not place.free and place.why_not.contains("code"), "her code not given: its version cannot be changed, and it is said: " + place.why_not)
	players.entered = lea
	check(page._versions_of(lines("Beta")[0], lines("Beta")).free, "given: as usual")
	players.pass_to(players.first())
	for path: String in [players.file(), players._code_file()]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	page.fix(lines("Beta"))
	await done()
	check(lines("Beta").all(func(each: Dictionary) -> bool: return each.get("done", false)) and Instances.version_of(beta) == "9.9.9" and FileAccess.get_file_as_string(beta.path_join("mondes/B Un/monde.json")).contains("B Un"), "repaired, and still in the 9.9.9")
	empty(beta, ["B Un"])
	put(note, JSON.stringify(Instances._read_note(beta).merged({"rangement": 99}, true)))
	var before := seen(beta)
	var asked := []
	page.versions_wanted.connect(func() -> void: asked.append(true))
	await look()
	var its := lines("Beta")
	check(its.size() == 1 and not its[0].can and its[0].why.ends_with(Repair.UPDATE_DESK) and page.update_buttons.keys() == [its[0].id] and page.fix_buttons.size() == 1, "one line, one button: %s" % [its])
	var button: Button = page.update_buttons[its[0].id]
	check(button.is_visible_in_tree() and button.focus_mode == Control.FOCUS_ALL and button.accessibility_name.contains("Versions d'OrbMeka Bureau") and button.get_node(button.focus_neighbor_left) is Button, "reached with the keyboard, and read aloud: " + button.accessibility_name)
	button.pressed.emit()
	check(asked.size() == 1 and page.state == Page.FOUND, "it asks for the versions of OrbMeka Bureau")
	page.fix(page._reparable())
	await done()
	check(page.state == Page.DONE and lines("Alpha").all(func(each: Dictionary) -> bool: return each.done) and seen(beta) == before and page.update_buttons.size() == 1, "the other one is repaired, this one is not touched")
	# Puis dans un autre dossier.
	var folder := trial.path_join("w/plus récent/Beta")
	copy(beta, folder)
	page.ask_folder = func(then: Callable) -> void: then.call(folder)
	page.open()
	other("folder")
	await done()
	page.question.yes_button.pressed.emit()
	await done()
	check(page.state == Page.REFUSED and page.update_buttons.size() == 1, "another folder, too recent: %s" % [lines()])

# Celle ouverte ici change de version : le bureau est refait, et n'y reste pas.
func _open_one() -> void:
	_fill_here()
	Launcher.sources = Instances.sources
	Instances._keep({"mon_jeu": "Alpha"})
	# 0.1.3.9 : les panneaux sont dans OrbMeka Bureau, qui n'est dans aucune instance.
	Desk.forced = true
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
	check(Instances.here.is_empty() and Instances.chosen == alpha and page.place_buttons.has("Alpha"), "the chosen instance has two things to repair")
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
	Desk.forced = null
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
	other("folder")
	check(page.state == Page.EXAMINING and page.stop_button.visible and page.stop_button.has_focus(), "it looks at this folder, and can be stopped")
	await done()
	check(page.question.visible and "4 mondes" in _all_words() and "0.1.2.6" in _all_words() and page.question.name_field.text == "OrbMeka (réparé)" and there().is_empty(), "what is inside is said, nothing is copied yet: " + _all_words())
	page.question.name_field.text = "  "
	page.question.yes_button.pressed.emit()
	check(page.question.visible and page.question.message.visible and not page.working, "no name: " + page.question.message.text)
	page.question.name_field.text = "Mes vieux mondes"
	page.question.name_field.text_changed.emit("Mes vieux mondes")
	page.question.change_buttons[0].pressed.emit()
	choose("0.1.2.2")
	check(page.question.message.visible, "too old for them: " + page.question.message.text)
	# Une image passe : l'ancienne question n'existe plus.
	await process_frame
	await process_frame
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
	other("folder", page.choose_button)
	await done()
	check(page.state == Page.REFUSED and page.shown[0].words == Elsewhere.NOTHING and page.choose_button.visible and there() == ["Mes vieux mondes"], "refused, and why: " + page.shown[0].words)
	check(page.back() and page.state == Page.START, "back to the choice")

# Plusieurs joueurs : la copie d'un autre va chez lui, et celui qui répare ne la verra pas. C'est dit.
func _someone_else() -> void:
	var mine := Instances.create("", "Au premier", now, Instances.FRESH)
	_fill(Instances.index_of(mine), "A")
	var lea := Instances.add_player("Léa")
	var places := {"Copie du premier": mine, "Copie sans joueur": far_tidy}
	for name: String in places:
		copy(places[name], trial.path_join("w/joueurs").path_join(name))
	check(Instances.choose_player(lea), "Léa plays: %s" % Instances.last_error)
	for name: String in places:
		page.ask_folder = func(then: Callable) -> void: then.call(trial.path_join("w/joueurs").path_join(name))
		other("folder", page.choose_button if page.state == Page.BROUGHT else page.other_button)
		await done()
		page.question.yes_button.pressed.emit()
		await done()
		var made := Instances.root.path_join(name + Elsewhere.REPAIRED)
		check(page.state == Page.BROUGHT and Instances.is_instance(made) and Instances.shown(made) == (name == "Copie sans joueur"), "« %s »: repaired %s" % [name, Elsewhere.last_error])
		check(page.shown[0].words == ("Nouvelle instance, à côté des autres." if Instances.shown(made) else "Nouvelle instance, chez un autre joueur : choisis-le pour la voir."), "and where it is: « %s »" % page.shown[0].words)
	Instances._stay_in("")

# --- À part, et un zip (0.1.3.8, #482) ---

func _apart() -> void:
	var folder := trial.path_join("w/disque/OrbMeka")
	copy(far, folder)
	empty(folder, ["P Un"])
	DirAccess.make_dir_recursive_absolute(trial.path_join("w/clé"))
	grow_old(folder)
	var before := seen(folder)
	var opened := [0]
	Backup.at_step = func(name: String, _path: String) -> bool:
		opened[0] += int(name == "opened")
		return false
	page.ask_folder = func(then: Callable) -> void: then.call(folder)
	other("folder")
	await done()
	var ask: Control = page.question
	check(ask.game_button.button_pressed and not ask.apart_button.button_pressed and ask.name_field.is_visible_in_tree(), "in the game first, as before")
	ask.name_field.text_changed.emit("Mon nom")
	ask.apart_button.pressed.emit()
	check(ask.apart_button.button_pressed and ask.apart_button.has_focus() and "« OrbMeka (réparé) »" in _all_words() and ask.change_buttons.is_empty() and "rien n'est mis dans le jeu" in ask.text.text and not ask.yes_button.disabled, "apart: where it goes, and no version to choose: " + _all_words())
	ask.game_button.pressed.emit()
	check(ask.name_field.text == "Mon nom" and ask.yes_button.visible, "and back: the name is still there")
	ask.apart_button.pressed.emit()
	page.ask_place = func(then: Callable) -> void: then.call(Instances.root)
	ask.place_chooser.pressed.emit()
	check(ask.message.visible and ask.message.text == Elsewhere.OURS and ask.yes_button.disabled, "a place that does not fit: said, and nothing can begin: " + ask.message.text)
	page.ask_place = func(then: Callable) -> void: then.call("")
	ask.place_chooser.pressed.emit()
	check(ask.yes_button.disabled, "no place chosen: nothing changes")
	page.ask_place = func(then: Callable) -> void: then.call(trial.path_join("w/clé").replace("/", "\\"))
	ask.place_chooser.pressed.emit()
	check(not ask.message.visible and not ask.yes_button.disabled, "another place")
	ask.yes_button.pressed.emit()
	check(page.state == Page.BRINGING and not ask.visible, "it begins")
	await done()
	var made := trial.path_join("w/clé/OrbMeka (réparé)")
	check(page.state == Page.BROUGHT and page.heading.text == "C'est réparé : 4 mondes retrouvés." and page.place_button.visible and not page.instances_button.visible and page.shown[0].why == made.replace("/", "\\"), "done, and where it is: " + page.heading.text + " " + Elsewhere.last_error)
	check(worlds(made).size() == 4 and there().is_empty() and seen(folder) == before and not FileAccess.file_exists(made.path_join("instance.json")), "nothing in the game, the original did not change")
	page.place_button.pressed.emit()
	# Un zip : ouvert une seule fois, et parti si on annule, ou si on quitte.
	var zip := trial.path_join("w/clé/Mes mondes.zip")
	ZipFiles.pack(far_old, zip)
	page.ask_zip = func(then: Callable) -> void: then.call(zip)
	for way: Callable in [func() -> void: ask.safe_button.pressed.emit(), func() -> void: page.hide(), func() -> void: page.back()]:
		other("zip", page.choose_button if page.state == Page.BROUGHT else page.other_button)
		check(page.state == Page.EXAMINING and "zip" in page.heading.text and not page.bar.indeterminate, "it opens the zip: " + page.heading.text)
		await done()
		check(ask.visible and ask.title.text == "Réparer ce zip ?" and "4 mondes" in _all_words() and there().size() == 1, "then it asks: " + ask.title.text)
		way.call()
		Elsewhere.forget(true)
		check(there().is_empty(), "left: the open zip goes")
		page.show()
		page.open()
	# « Arrêter », cliqué quand le zip vient d'être ouvert : lui aussi s'en va.
	other("zip")
	# La page se réveille en commençant : l'endormir après, sinon elle pose parfois sa question avant le clic.
	while page._worker == null:
		await process_frame
	page.set_process(false)
	while page._result == null:
		await process_frame
	page.stop_button.pressed.emit()
	page.set_process(true)
	await done()
	var closed := Elsewhere._opened.is_empty()
	Elsewhere.forget(true)
	check(closed and page.state == Page.START and not ask.visible and there().is_empty(), "stopped just after: the open zip goes %s" % [[closed, page.state, ask.visible, there()]])
	# Une sauvegarde commence juste avant « D'accord » : refusé, et rien ne traîne.
	other("zip")
	await done()
	Backup._turn.lock()
	ask.yes_button.pressed.emit()
	await done()
	Backup._turn.unlock()
	check(page.state == Page.REFUSED and page.shown[0].words == Elsewhere.BUSY and Elsewhere._opened.is_empty(), "something else is being done: said, and the open zip goes")
	Elsewhere.forget(true)
	# Le zip a disparu pendant la question.
	other("zip", page.choose_button)
	await done()
	if inside(zip):
		DirAccess.rename_absolute(zip, zip + ".parti")
	ask.yes_button.pressed.emit()
	await done()
	check(page.state == Page.REFUSED and page.shown[0].words == "Ce zip n'est pas là." and there().is_empty(), "the zip is gone: " + page.shown[0].words)
	DirAccess.rename_absolute(zip + ".parti", zip)
	opened[0] = 0
	other("zip", page.choose_button)
	await done()
	check(ask.name_field.text == "Mes mondes (réparé)", "the zip gives its name: " + ask.name_field.text)
	ask.apart_button.pressed.emit()
	ask.yes_button.pressed.emit()
	await done()
	check(page.state == Page.BROUGHT and opened[0] == 1 and worlds(trial.path_join("w/clé/Mes mondes (réparé)")) == worlds(far_old) and there().is_empty() and page.note.text == "Le zip choisi n'a pas changé.", "beside the zip, opened only once: " + page.note.text + " " + Elsewhere.last_error)
	put(trial.path_join("w/clé/faux.zip"), "pas un zip")
	page.ask_zip = func(then: Callable) -> void: then.call(trial.path_join("w/clé/faux.zip"))
	other("zip", page.choose_button)
	await done()
	check(page.state == Page.REFUSED and page.heading.text == "Ce zip n'a pas été repris." and page.shown[0].words == ZipFiles.BROKEN, "not a zip: " + page.shown[0].words)
	# Débranché pendant la question.
	page.ask_folder = func(then: Callable) -> void: then.call(folder)
	other("folder", page.choose_button)
	await done()
	ask.apart_button.pressed.emit()
	page.ask_place = func(then: Callable) -> void: then.call(trial.path_join("w/clé 2"))
	DirAccess.make_dir_recursive_absolute(trial.path_join("w/clé 2"))
	ask.place_chooser.pressed.emit()
	remove(trial.path_join("w/clé 2"))
	ask.yes_button.pressed.emit()
	await done()
	check(page.state == Page.REFUSED and page.heading.text == "La copie réparée n'a pas été faite." and page.shown[0].words == Elsewhere.GONE, "gone meanwhile: " + page.heading.text)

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
