extends SceneTree
# 0.0.4 : « Aller au launcher » puis « Quitter le jeu » tout en bas de l'accueil ;
# page Launcher : Dernière version, versions groupées par 0.0.x avec leur nom.
# Sans GitHub ni téléchargement : la liste est donnée par le test.
const Launcher = preload("res://scripts/menus/launcher.gd")
var checks := 0
var failures := 0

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

# Le « i », tout à droite de chaque ligne : tout le contenu, par-dessus la page ; Échap et « Fermer » y reviennent.
func _check_info_button(app: Control, current: String, list: Array) -> void:
	var infos: Array = app.launcher_list.get_children().filter(func(node): return node is HBoxContainer).map(func(row): return row.get_child(-1))
	check(infos.size() == 3 and infos.all(func(button): return button.text == "i") and infos[2].disabled and not infos[1].disabled, "an « i » at the right end of every row (greyed when nothing is known)")
	check(app.notes_panel == null, "nothing is built before the first click")
	# Vraie liste : chaque point de la version ouverte, et l'ancienne ligne entière d'une ancienne version.
	infos[1].pressed.emit()
	await process_frame
	await process_frame
	var shown: String = app.notes_text.get_parsed_text()
	var entry: Dictionary = app.launcher.entry_of(current)
	check(app.notes_panel.is_visible_in_tree() and app.notes_title.text.begins_with(current + " — ") and (entry.points if not entry.points.is_empty() else [entry.title]).all(func(point: String) -> bool: return shown.contains(point)), "« i » shows every point of the version (%d)" % entry.points.size())
	var box: Rect2 = app.notes_box.get_global_rect()
	check(root.get_visible_rect().encloses(box) and app.notes_scroll.size.x > 400.0 and app.notes_scroll.size.y >= 60.0 and app.get_viewport().gui_get_focus_owner() == app.notes_close, "it fits the window, « Fermer » has the keyboard (%s)" % box)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	await process_frame
	check(app.page == "launcher" and not app.notes_panel.visible, "Escape closes it and stays on the launcher")
	app.open_version_notes("0.0.9.57")
	check(app.notes_text.get_parsed_text() == app.launcher.entry_of("0.0.9.57").title and app.notes_title.text == "0.0.9.57 — Menus immédiats", "an older version shows its whole line")
	app.notes_close.pressed.emit()
	check(app.page == "launcher" and not app.notes_panel.visible, "« Fermer » closes it")
	# Release après une version jamais publiée, et un texte très long : il défile, rien n'est lu comme une balise.
	var kept: Dictionary = app.launcher.entries
	app.launcher.entries = Launcher.entries_from_history(HISTORY.replace("- Un : premier.", "- Un : [b]premier[/b]." + "\n- Encore : une phrase.".repeat(80)))
	app.launcher.versions = Launcher.build_list(["v0.1.1.3", "v0.1.1.1"], {})
	app.open_version_notes("0.1.1.3")
	await process_frame
	await process_frame
	shown = app.notes_text.get_parsed_text()
	check(shown.contains("[b]premier[/b]") and shown.count("Encore : une phrase.") == 80 and shown.contains("0.1.1.2 — Aide") and shown.contains("Trois : l'aide.") and not shown.contains("Quatre"), "a Release lists the skipped version too, and nothing is read as markup")
	check(root.get_visible_rect().encloses(app.notes_box.get_global_rect()) and app.notes_scroll.get_v_scroll_bar().max_value > app.notes_scroll.size.y, "a long text scrolls inside the window")
	app.show_page("home")
	check(not app.notes_panel.visible, "leaving the page closes it")
	app.launcher.entries = kept
	app.launcher.versions = list
	app.open_launcher(false)
	app.show_all_versions(true)
	app.show_all_versions(false)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var fixture := "res://.godot/launcher-test-%d" % Time.get_ticks_usec()
	Launcher.root = fixture
	# Groupes, noms tirés de l'historique, liste des Releases.
	check(Launcher.group_of("0.0.3.27") == "0.0.3" and Launcher.group_of("0.0.2.14.2") == "0.0.2" and Launcher.group_of("0.0.3") == "0.0.3", "versions grouped by 0.0.x")
	var names := Launcher.names_from_history("TITRE\n0.0.3.27 — Deux touches\r\nTexte — pas une version\n0.0.2.14.2 — Raccourcis\n")
	check(names == {"0.0.3.27": "Deux touches", "0.0.2.14.2": "Raccourcis"}, "names read from the history")
	var local := Launcher.names_from_history(FileAccess.get_file_as_string(Launcher.LOCAL_HISTORY))
	check(local.has(Launcher.current_version()) and local.has("0.0.2.6"), "the game's own history names every version")
	var current := Launcher.current_version()
	var list := Launcher.build_list(["v9.9.9.1", "v" + current, "v0.0.2.6"], local)
	check(list[0] == {"version": "9.9.9.1", "name": ""} and list[1].name == local[current], "Release tags become versions with names")
	_check_history_texts(local, current)
	# Installé : un .exe dans le dossier de la version (jamais le programme console).
	check(Launcher.executable("0.0.2.6").is_empty(), "not installed at first")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Launcher.folder("0.0.2.6")))
	for file_name in ["OrbMeka_console.exe", "OrbMeka.exe"]:
		FileAccess.open(Launcher.folder("0.0.2.6").path_join(file_name), FileAccess.WRITE).close()
	check(Launcher.executable("0.0.2.6").ends_with("/OrbMeka.exe"), "installed version found in its own folder")
	# Accueil : launcher puis Quitter, tout en bas.
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.catalog = load("res://scripts/world/world_catalog.gd").new(fixture + ".worlds")
	app.settings = load("res://scripts/menus/user_settings.gd").new(fixture + ".json")
	app.launcher_online = false
	# 0.0.9.43 : ce test n'ouvre aucun monde : pas de lecture du monde en arrière-plan (app.gd _process). Fermés pendant qu'elle
	# finissait, les menus faisaient échouer la fermeture du moteur (erreur, blocage), surtout sur la machine lente de GitHub.
	app._world_asked = true
	root.add_child(app)
	current_scene = app
	await process_frame
	var buttons: Array = app.play_button.get_parent().get_children().filter(func(node): return node is Button)
	check(buttons.slice(-3) == [app.history_button, app.launcher_button, app.quit_button] and app.launcher_button.text == "Aller au launcher" and app.quit_button.text == "Quitter le jeu", "launcher just above Quitter, at the bottom of home")
	check(app.quit_button.visible, "Quitter shown outside a browser")
	# Page Launcher (0.0.4.1) : écran à part, versions jouées, gros Jouer vert et ▼.
	Launcher.note_played("0.0.2.6")
	for version in ["0.0.3.1", "0.0.3.2", "0.0.3.3", "0.0.3.4", "0.0.3.5", "0.0.2.6"]:
		Launcher.note_played(version)
	check(Launcher.played() == ["0.0.3.1", "0.0.3.2", "0.0.3.3", "0.0.3.4", "0.0.3.5", "0.0.2.6"], "played versions: no duplicate, latest last")
	Launcher.note_played("0.0.3.6")
	check(Launcher.played().size() == Launcher.PLAYED_MAX and Launcher.played()[0] == "0.0.3.2" and Launcher.played()[-1] == "0.0.3.6", "at most six played versions kept")
	app.launcher.versions = list
	app.open_launcher(false)
	check(app.page == "launcher" and app.get_viewport().gui_get_focus_owner() == app.launcher_latest_button and not app.launcher_latest_button.disabled, "launcher page opens on the big Jouer")
	check(app.launcher_screen.visible and app.get_window().title == "OrbMeka — Launcher" and app.menu_panel.has_theme_stylebox_override("panel"), "launcher looks outside the game")
	check(app.launcher_latest_button.theme_type_variation == "OrbLaunch" and app.launcher_arrow_button.theme_type_variation == "OrbLaunch" and app.launcher_arrow_button.text == "▼", "Jouer and ▼ are the green buttons")
	check(app.launcher_latest_button.text.begins_with("▶ Jouer — 9.9.9.1"), "Jouer is always the latest version")
	# 0.0.7.21 : dernière version au très long nom : Jouer passe à la ligne, la flèche ▼ reste dans la fenêtre.
	var long_list: Array = list.duplicate(true)
	long_list[0].name = "Qualité d'affichage en tête de Vidéo (Performance, Équilibré, Beauté), ombres et anticrénelage réglables, distance lointaine en plus, herbe réduite, travail de fond dans un budget par image, arbres en série"
	app.launcher.versions = long_list
	app.fill_launcher()
	await process_frame
	await process_frame
	var window_width: float = app.get_viewport().get_visible_rect().size.x
	var arrow_rect: Rect2 = app.launcher_arrow_button.get_global_rect()
	check(arrow_rect.end.x <= window_width + 0.5 and arrow_rect.position.x > app.launcher_latest_button.get_global_rect().position.x and app.launcher_latest_button.get_global_rect().end.x <= arrow_rect.position.x + 0.5, "a long version name wraps: ▼ stays visible on the right")
	# 0.0.9.57 (#409) : une longue liste repliée se remplit peu à peu, au calme ; dépliée avant la fin, tout de suite.
	var many: Array = []
	for number in range(300, 0, -1):
		many.append({"version": "9.9.8.%d" % number, "name": "Essai"})
	app.launcher.versions = many
	app.fill_launcher()
	check(app.launcher_play_buttons.is_empty() and app.launcher_rows_left.size() == 300, "a long folded list is not built at once")
	app._last_action = -app.QUIET_MS
	await process_frame
	await process_frame
	check(not app.launcher_play_buttons.is_empty(), "calm: the folded list fills up")
	app.show_all_versions(true)
	var long_rows: Array = app.launcher_list.get_children().filter(func(node): return node is HBoxContainer)
	check(app.launcher_rows_left.is_empty() and long_rows.size() == 300 and long_rows[-1].get_child(1) == app.launcher_play_buttons["9.9.8.300"] and long_rows[0].get_child(1) == app.launcher_play_buttons["9.9.8.1"], "unfolded early: every version at once, latest last")
	app.show_all_versions(false)
	app.launcher.versions = list
	app.fill_launcher()
	var page_items: Array = app.launcher_latest_button.get_parent().get_parent().get_children()
	# 0.0.4.16 : Jouer tout en bas de la page ; la liste ▼ juste au-dessus, les versions jouées plus haut.
	check(page_items.find(app.launcher_played) < page_items.find(app.launcher_scroll) and page_items.find(app.launcher_scroll) == page_items.find(app.launcher_latest_button.get_parent()) - 1 and page_items[-1] == app.launcher_latest_button.get_parent(), "played versions, then all versions, then Jouer at the very bottom")
	var played_rows: Array = app.launcher_played.get_children().filter(func(row): return row is HBoxContainer).map(func(row): return row.get_child(0).text.get_slice(" ", 0))
	var expected_played: Array = Launcher.played()
	check(played_rows == expected_played and played_rows[-1] == (current if Launcher.supported() else "0.0.3.6"), "played versions shown, last played at the bottom")
	check(not app.launcher_scroll.visible, "all versions folded at first")
	app.launcher_arrow_button.pressed.emit()
	check(app.launcher_scroll.visible and app.launcher_arrow_button.button_pressed, "▼ unfolds every version")
	var headings: Array = app.launcher_list.get_children().filter(func(node): return node is RichTextLabel).map(func(node): return node.text)
	check(headings == ["0.0.2", Launcher.group_of(current), "9.9.9"], "one heading per 0.0.x group, latest at the bottom")
	var rows: Array = app.launcher_list.get_children().filter(func(node): return node is HBoxContainer)
	check(rows.size() == 3 and rows[-1].get_child(1) == app.launcher_play_buttons["9.9.9.1"] and app.launcher_list.get_children().any(func(node): return not node is HBoxContainer and not node is RichTextLabel), "rows spaced between groups, latest version last")
	app.launcher_arrow_button.pressed.emit()
	check(not app.launcher_scroll.visible, "▼ again folds the list")
	var row_text: String = app.launcher_play_buttons[current].get_parent().get_child(0).text
	check(row_text == current + " — " + app.launcher.title_of(current) and not app.launcher.title_of(current).is_empty(), "each row shows the version and its short title")
	await _check_info_button(app, current, list)
	if Launcher.supported():
		check(app.launcher_play_buttons[current].text == "Ouverte" and app.launcher_play_buttons["0.0.2.6"].text == "Jouer" and app.launcher_play_buttons["9.9.9.1"].text == "Installer et jouer", "open, installed and missing versions told apart")
	else:
		check(app.launcher_play_buttons["0.0.2.6"].disabled and app.launcher_status.text.contains("Windows"), "outside Windows: shown, but cannot play")
	# La version ouverte : retour à l'accueil ; Échap aussi.
	app.launcher_play_buttons[current].pressed.emit()
	check(app.page == "home", "playing the open version goes back to home")
	app.launcher_button.pressed.emit()
	await process_frame
	check(app.page == "launcher", "home button opens the launcher")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	await process_frame
	check(app.page == "home", "Escape goes back to home")
	if app.launcher_thread != null:
		app.launcher_thread.wait_to_finish()
		app.launcher_thread = null
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "verification never captures pointer")
	root.remove_child(app)
	app.queue_free()
	await process_frame
	for path in [Launcher.played_path(), Launcher.folder("0.0.2.6").path_join("OrbMeka.exe"), Launcher.folder("0.0.2.6").path_join("OrbMeka_console.exe"), Launcher.folder("0.0.2.6"), fixture, fixture + ".worlds"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("RESULT: %d launcher checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
