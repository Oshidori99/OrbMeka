extends SceneTree
# Launcher : lecture des versions et de l'historique (0.0.4, 0.1.1.2), puis sa page à part (0.1.3.1, #251) : quatre onglets, une
# ligne par version (chevron, titre, sur ce PC, « i », signet, jouer), dossiers, recherche, séries, suppression.
# Sans GitHub ni téléchargement : la liste est donnée par le test.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Library = preload("res://scripts/launcher/launcher_library.gd")
const Page = preload("res://scripts/launcher/launcher_page.gd")
const Essais = preload("res://tools/essais.gd")
var checks := 0
var failures := 0
var page: Control
var asked := []

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

# 0.1.1.2 (#419) : les deux formats de l'historique, titres courts, texte du jeu ouvert d'abord, versions jamais publiées.
const HISTORY := "TITRE\r\n=== Thème ===\r\n\r\n0.1.1.3 — Clavier : outils et monde de test\r\n- Un : premier.\r\n- Deux : second.\r\n\r\n0.1.1.2 — Aide\n- Trois : l'aide.\n\n0.1.1.1 — Accueil\n- Quatre : l'accueil.\n\n0.0.9.61 — F2 : change de vue ; torches\n\n0.0.1 — Premier\nCiel bleu.\nDeux blocs."

func _check_history_texts(local: Dictionary, current: String) -> void:
	var read := Launcher.entries_from_history(HISTORY)
	check(read.keys() == ["0.1.1.3", "0.1.1.2", "0.1.1.1", "0.0.9.61", "0.0.1"] and read["0.1.1.3"] == {"title": "Clavier : outils et monde de test", "points": ["Un : premier.", "Deux : second."], "more": []}, "new format: a title, then every point (Windows line ends too)")
	check(read["0.0.9.61"] == {"title": "F2 : change de vue ; torches", "points": [], "more": []} and read["0.0.1"].more == ["Ciel bleu.", "Deux blocs."], "older versions keep their exact text")
	check(Launcher.short_title("F2 : change de vue ; torches") == "F2" and Launcher.short_title("Clavier : outils", true) == "Clavier : outils" and Launcher.short_title("Deux touches") == "Deux touches", "short title: an old line stops at its first colon, a new title is kept")
	var cut := Launcher.short_title("mot ".repeat(100))
	check(cut.length() <= Launcher.TITLE_MAX + 1 and cut.ends_with("mot…"), "a very long old title without a colon is cut between two words")
	check(local.keys().all(func(version: String) -> bool: return not Launcher.short_title(local[version]).is_empty()), "every version of the real history has a short title")
	var merged := Launcher.merged_entries("0.1.1.4 — Plus tard\n\n0.1.1.2 — Vieux texte : tout", HISTORY)
	check(merged["0.1.1.2"].points == ["Trois : l'aide."] and merged["0.1.1.4"].title == "Plus tard" and merged.has("0.0.1"), "the open game's text comes first, GitHub adds newer versions")
	check(Launcher.older("0.0.9.61", "0.1.1.2") and Launcher.older("0.0.9.9", "0.0.9.10") and Launcher.older("0.1", "0.1.1") and not Launcher.older("0.1.1.2", "0.1.1.2"), "versions compared number by number")
	var book := Launcher.new()
	book.entries = read
	book.versions = Launcher.build_list(["v0.1.1.3", "v0.1.1.1", "v0.0.1"], {})
	check(book.notes_of("0.1.1.3") == ["0.1.1.3", "0.1.1.2"] and book.notes_of("0.1.1.1") == ["0.1.1.1"] and book.notes_of("0.1.1.2") == ["0.1.1.2"] and book.notes_of("9.9").is_empty(), "a Release also shows the versions never published before it, from 0.1.1.2 on")
	check(not Launcher.new().entry_of(current).is_empty(), "no list read yet: the open game's own history")
	var series := Launcher.series_from_history("=== Thème « Jeu — Menus » (0.1.2) ===\n=== Thème « Optimisation » (0.0.8.90 et suivantes) ===\r\n=== Thème « Survie » (0.0.8) ===\n=== Thème « Monde » (0.0.5 et suivantes) ===")
	check(series == {"0.1.2": "Menus", "0.0.8": "Survie", "0.0.5": "Monde"}, "series named from the history (%s)" % series)

# Ce que le joueur garde, relu depuis le disque.
func _check_library() -> void:
	for version in ["0.0.3.1", "0.0.3.2", "0.0.3.3", "0.0.3.4", "0.0.3.5", "0.0.2.6"]:
		Launcher.note_played(version)
	check(Launcher.played() == ["0.0.3.1", "0.0.3.2", "0.0.3.3", "0.0.3.4", "0.0.3.5", "0.0.2.6"], "played versions: no duplicate, latest last")
	var library := Library.new()
	library.note_played("0.0.3.6")
	library.note_played("0.0.3.7")
	check(Launcher.played().size() == Launcher.PLAYED_MAX and Launcher.played()[-1] == "0.0.3.7", "the file of the older games still keeps the last six")
	check(Library.new().played == ["0.0.3.1", "0.0.3.2", "0.0.3.3", "0.0.3.4", "0.0.3.5", "0.0.2.6", "0.0.3.6", "0.0.3.7"], "every played version is kept, the last six included")
	Launcher.note_played("0.0.3.1")
	check(Library.new().last_played(3) == ["0.0.3.1", "0.0.3.7", "0.0.3.6"], "played from an older game: seen here too, latest first")
	check(library.add_folder("  Essais ") and library.folders == ["Essais"] and not library.add_folder("essais") and not library.last_error.is_empty() and not library.add_folder(" ") and not library.add_folder("x".repeat(40)), "folders: a clean name, never twice the same, never empty or too long")
	library.toggle_saved("0.0.3.2")
	library.toggle_saved("0.0.2.6")
	check(library.put_in("0.0.3.2", "Essais") and not library.put_in("0.0.3.2", "Inconnu") and not library.put_in("0.0.3.5", "Essais"), "only a saved version goes into a known folder")
	check(library.rename_folder("Essais", "Souvenirs"), "folder renamed")
	var again := Library.new()
	check(again.saved == {"0.0.3.2": "Souvenirs", "0.0.2.6": ""} and again.versions_in("Souvenirs") == ["0.0.3.2"] and again.versions_in("") == ["0.0.2.6"], "bookmarks and folders read back from the disk")
	again.remove_folder("Souvenirs")
	check(again.saved == {"0.0.3.2": "", "0.0.2.6": ""} and again.folders.is_empty(), "a removed folder never takes its versions with it")
	check(not again.toggle_saved("../../x") and Launcher.executable("0.0.3.2").is_empty(), "saving is not downloading, and only plain version numbers")
	# Fichier abîmé : rien ne casse, les dernières versions jouées restent.
	var file := FileAccess.open(Library.path(), FileAccess.WRITE)
	file.store_string("{\"jouees\": 3, \"enregistrees\": [1], \"dossiers\": \"x\"")
	file.close()
	check(Library.new().played == Launcher.played() and Library.new().saved.is_empty(), "a damaged file: no error, the last played versions stay")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Library.path()))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Launcher.played_path()))

func shown() -> Array:
	page.fill_more()
	return page.rows.keys()

func press_escape() -> void:
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	await process_frame

func settle() -> void:
	for index in range(4):
		await process_frame

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var trial := Essais.dossier("launcher-test")
	Launcher.root = trial.path_join("launcher")
	check(Launcher.group_of("0.0.3.27") == "0.0.3" and Launcher.group_of("0.0.2.14.2") == "0.0.2" and Launcher.group_of("0.0.3") == "0.0.3", "versions grouped by 0.0.x")
	var names := Launcher.names_from_history("TITRE\n0.0.3.27 — Deux touches\r\nTexte — pas une version\n0.0.2.14.2 — Raccourcis\n")
	check(names == {"0.0.3.27": "Deux touches", "0.0.2.14.2": "Raccourcis"}, "names read from the history")
	var local := Launcher.names_from_history(FileAccess.get_file_as_string(Launcher.LOCAL_HISTORY))
	check(local.has(Launcher.current_version()) and local.has("0.0.2.6"), "the game's own history names every version")
	var current := Launcher.current_version()
	var list := Launcher.build_list(["v9.9.9.1", "v" + current, "v0.0.2.6"], local)
	check(list[0] == {"version": "9.9.9.1", "name": ""} and list[1].name == local[current], "Release tags become versions with names")
	_check_history_texts(local, current)
	_check_library()
	# Installé : un .exe dans le dossier de la version (jamais le programme console).
	check(Launcher.executable("0.0.2.6").is_empty(), "not installed at first")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Launcher.folder("0.0.2.6")))
	for file_name in ["OrbMeka_console.exe", "OrbMeka.exe"]:
		var file := FileAccess.open(Launcher.folder("0.0.2.6").path_join(file_name), FileAccess.WRITE)
		file.store_buffer(PackedByteArray([1, 2, 3]))
		file.close()
	check(Launcher.executable("0.0.2.6").ends_with("/OrbMeka.exe") and Launcher.installed_size("0.0.2.6") == 6 and Launcher.installed_size("../x") == 0, "installed version found in its own folder, with its size")
	check(Library.new().played == ["0.0.2.6"], "an installed version counts as played")
	check(Page.size_text(152 * 1048576) == "152 Mo" and Page.size_text(1610612736) == "1,5 Go", "sizes in Mo, then Go")
	# La page.
	page = Page.new()
	page.online = false
	page.launcher.versions = list
	for name: String in ["play_here", "settings_wanted", "worlds_wanted", "back_wanted"]:
		page.connect(name, func() -> void: asked.append(name))
	root.add_child(page)
	page.use_theme(load("res://scripts/launcher/launcher_theme.gd").build(1.0, "dark"), "dark")
	page.open()
	await settle()
	check(page.tab_buttons.values().map(func(button: Button) -> String: return button.text) == ["Jouer", "Versions jouées", "Versions enregistrées", "Ajouter"] and page.tab == "play" and page.tab_buttons.play.button_pressed, "four tabs, « Jouer » first")
	check(page.latest_button.text.begins_with("Jouer — 9.9.9.1") and page.latest_button.is_visible_in_tree(), "the big green button is always the latest version")
	for version in ["0.0.3.1", "0.0.3.2", "0.0.3.3", current]:
		page.library.note_played(version)
	page.show_tab("play")
	check(shown() == [current, "0.0.3.3", "0.0.3.2"], "« Jouer »: only the last three played versions")
	page.tab_buttons.played.pressed.emit()
	check(shown() == [current, "0.0.3.3", "0.0.3.2", "0.0.3.1", "0.0.2.6"] and not page.latest_button.is_visible_in_tree(), "« Versions jouées »: all of them, latest first")
	# Une ligne : boutons en image, leur nom au survol.
	var row: Dictionary = page.rows[current]
	check([row.info, row.save, row.play, row.chevron].all(func(button: Button) -> bool: return button.text.is_empty() and button.icon != null and not button.tooltip_text.is_empty()), "row buttons: pictures only, their name on hover")
	var line: Array = row.panel.get_child(0).get_child(0).get_children()
	check(line.find(row.chevron) == 0 and line[1].text == current + " — " + page.launcher.title_of(current) and line.slice(-3) == [row.info, row.save, row.play], "chevron, number and title, then « i », bookmark and play")
	check(page.rows["0.0.2.6"].panel.find_children("*", "TextureRect", true, false).size() == 1 and row.panel.find_children("*", "TextureRect", true, false).is_empty(), "a small mark only on the versions kept on this PC")
	# Le chevron : les informations sous la ligne, les autres versions restent.
	page.rows["0.0.2.6"].chevron.pressed.emit()
	await settle()
	check(is_instance_valid(page.rows["0.0.2.6"].details) and page.rows["0.0.2.6"].details.is_visible_in_tree() and page.rows.size() == 5, "the chevron unfolds the information, the other rows stay")
	# Signet et dossiers.
	page.library.add_folder("Souvenirs")
	page.rows["0.0.2.6"].save.pressed.emit()
	page.rows["0.0.3.1"].save.pressed.emit()
	check(page.library.saved == {"0.0.2.6": "", "0.0.3.1": ""} and page.rows["0.0.3.1"].save.icon != page.rows["0.0.3.2"].save.icon, "the bookmark saves a version, on the PC or not, and it shows")
	page.put_in("0.0.2.6", "Souvenirs")
	page.show_tab("saved")
	check(shown() == ["0.0.2.6", "0.0.3.1"] and page.folder_row.is_visible_in_tree(), "« Versions enregistrées »: folder first, then the others")
	page.toggle_folder("Souvenirs")
	check(shown() == ["0.0.3.1"], "a folder folds")
	page.toggle_folder("Souvenirs")
	page.folder_field.text = "Souvenirs"
	page.add_folder()
	check(page.status.text == "Un dossier porte déjà ce nom." and page.library.folders.size() == 1, "a folder name already used: said, nothing changed")
	page.renaming = "Souvenirs"
	page.fill()
	page.rename_folder("Souvenirs", "Vieux")
	check(page.library.saved["0.0.2.6"] == "Vieux" and shown() == ["0.0.2.6", "0.0.3.1"], "a folder is renamed with its versions")
	# Ajouter : séries, recherche, longue liste remplie peu à peu.
	page.show_tab("add")
	check(shown() == ["9.9.9.1"], "« Ajouter »: by series, only the latest one unfolded")
	page.toggle_series("0.0.2")
	check(shown() == ["9.9.9.1", "0.0.2.6"], "a series unfolds")
	page.search.text = "0.0.2"
	page.search.text_changed.emit("0.0.2")
	check(shown() == ["0.0.2.6"], "search by number, in every series")
	page.search.text = Launcher.short_title(local["0.0.2.6"]).left(12).to_upper()
	page.fill()
	check("0.0.2.6" in shown(), "search by word, small or capital letters")
	page.search.text = "rien de tel"
	page.fill()
	check(shown().is_empty() and page.list.get_child_count() == 1, "nothing found: said")
	page.search.text = ""
	var many: Array = []
	for number in range(300, 0, -1):
		many.append({"version": "9.9.8.%d" % number, "name": "Essai"})
	page.launcher.versions = many
	page.open_series = {}
	page.fill()
	check(page.rows.size() < 300 and not page._left.is_empty(), "a long list is not built at once (%d rows)" % page.rows.size())
	for index in range(400):
		if page._left.is_empty():
			break
		await process_frame
	check(page.rows.size() == 300 and page.rows.keys()[0] == "9.9.8.300", "it fills up a little every image, latest first")
	page.toggle_version("9.9.8.299")
	check(is_instance_valid(page.rows["9.9.8.299"].details), "unfolding a row of a long list")
	page.launcher.versions = list
	page.show_tab("played")
	shown()
	# Le « i » : tout le contenu, par-dessus la page ; Échap et « Fermer » y reviennent.
	page.rows[current].info.pressed.emit()
	await settle()
	var entry: Dictionary = page.launcher.entry_of(current)
	var words: String = page.notes.text.get_parsed_text()
	check(page.notes.is_visible_in_tree() and page.notes.title.text.begins_with(current + " — ") and (entry.points if not entry.points.is_empty() else [entry.title]).all(func(point: String) -> bool: return words.contains(point)), "« i » shows every point of the version (%d)" % entry.points.size())
	check(root.get_visible_rect().encloses(page.notes.box.get_global_rect()) and page.notes.scroll.size.x > 400.0 and root.gui_get_focus_owner() == page.notes.close_button, "it fits the window, « Fermer » has the keyboard")
	await press_escape()
	check(not page.notes.visible and page.is_visible_in_tree(), "Escape closes it and stays on the launcher")
	page.open_notes("0.0.9.57")
	check(page.notes.text.get_parsed_text() == page.launcher.entry_of("0.0.9.57").title and page.notes.title.text == "0.0.9.57 — Menus immédiats", "an older version shows its whole line")
	page.notes.close_button.pressed.emit()
	check(not page.notes.visible, "« Fermer » closes it")
	var kept: Dictionary = page.launcher.entries
	page.launcher.entries = Launcher.entries_from_history(HISTORY.replace("- Un : premier.", "- Un : [b]premier[/b]." + "\n- Encore : une phrase.".repeat(80)))
	page.launcher.versions = Launcher.build_list(["v0.1.1.3", "v0.1.1.1"], {})
	page.open_notes("0.1.1.3")
	await settle()
	words = page.notes.text.get_parsed_text()
	check(words.contains("[b]premier[/b]") and words.count("Encore : une phrase.") == 80 and words.contains("0.1.1.2 — Aide") and words.contains("Trois : l'aide.") and not words.contains("Quatre"), "a Release lists the skipped version too, and nothing is read as markup")
	check(root.get_visible_rect().encloses(page.notes.box.get_global_rect()) and page.notes.scroll.get_v_scroll_bar().max_value > page.notes.scroll.size.y, "a long text scrolls inside the window")
	page.notes.close()
	page.launcher.entries = kept
	page.launcher.versions = list
	page.fill()
	shown()
	# Jouer, supprimer.
	if Launcher.supported():
		check([page.rows[current].play.tooltip_text, page.rows["0.0.2.6"].play.tooltip_text, page.rows["0.0.3.1"].play.tooltip_text] == ["Jouer", "Jouer", "Télécharger et jouer"], "open, installed and missing versions told apart")
		page.toggle_version("0.0.2.6")
		page.toggle_version("0.0.2.6")
		page.rows["0.0.2.6"].remove.pressed.emit()
		check(not "0.0.2.6" in Launcher.installed() and "0.0.2.6" in shown() and page.library.is_saved("0.0.2.6") and "0.0.2.6" in Library.new().played and page.status.text.contains("supprimée"), "removed from the PC: it stays in the lists and in its folder")
	else:
		check(page.rows["0.0.2.6"].play.disabled and not page.rows[current].play.disabled, "outside Windows: shown, but only the open version can be played")
		check(page.status.text.contains("Windows"), "outside Windows: said")
	page.rows[current].play.pressed.emit()
	page.tools.settings.pressed.emit()
	page.tools.worlds.pressed.emit()
	page.back_button.pressed.emit()
	check(asked == ["play_here", "settings_wanted", "worlds_wanted", "back_wanted"], "the open version, Paramètres, Mondes and back: asked to the game (%s)" % str(asked))
	# Rien de coupé, même avec un grand texte.
	page.use_theme(load("res://scripts/launcher/launcher_theme.gd").build(1.5, "light"), "light")
	await settle()
	var window := root.get_visible_rect()
	check([page.tools.settings, page.back_button, page.status].all(func(node: Control) -> bool: return window.encloses(node.get_global_rect())), "large text: everything stays inside the window")
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "verification never captures pointer")
	root.remove_child(page)
	page.free()
	await process_frame
	Essais.effacer("launcher-test")
	print("RESULT: %d launcher checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
