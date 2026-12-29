extends SceneTree
# 0.0.4.17 : mentions de licence obligatoires (Godot, licence MIT, et ses composants) et sons CC0 :
# Paramètres → Licences (dernier onglet), polices de secours pour le Web, et docs/LICENCES.txt, copié à côté du jeu dans les zips et sur itch.io.
const Essais = preload("res://tools/essais.gd")
const Licences = preload("res://scripts/menus/licences.gd")
const UiTheme = preload("res://scripts/menus/ui_theme.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	Essais.du_test("licences")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var summary := Licences.summary()
	check(summary.contains("Godot Engine contributors") and summary.contains("Permission is hereby granted") and summary.contains("THE SOFTWARE IS PROVIDED \"AS IS\""), "Godot MIT notice in full")
	var license_file := FileAccess.get_file_as_string("res://LICENSE")
	check(summary.contains(Licences.IDEAS) and license_file.contains("Idées : vous pouvez reprendre") and license_file.contains("Ideas: you may"), "0.1.2.4: the ideas may be taken up, the game credited")
	check(summary.contains("IgnasD") and summary.contains("AntumDeluge") and summary.contains("Joseph Sardin") and summary.contains("CC0"), "CC0 sounds credited")
	# 0.0.8.69 : les sons du jeu (pas, terrain, coups) : chaque fichier de assets/sounds/effets/ a sa source dans CREDITS.txt.
	var credits := FileAccess.get_file_as_string("res://assets/sounds/CREDITS.txt")
	var uncredited := []
	var sound_files := []
	for folder in DirAccess.get_directories_at("res://assets/sounds/effets/"):
		sound_files.append_array(Array(DirAccess.get_files_at("res://assets/sounds/effets/" + folder)))
	check(sound_files.size() > 200, "game sounds found in their folders (%d files)" % sound_files.size())
	for file: String in sound_files:
		# Un clip : <nom>_<n>.ogg (son nom suivi de « _ » dans les crédits) ; une boucle : <nom>.ogg (son nom entier).
		var sound_name := file.get_basename()
		if sound_name.rsplit("_", true, 1)[-1].is_valid_int():
			sound_name = sound_name.rsplit("_", true, 1)[0] + "_"
		if file.ends_with(".ogg") and not credits.contains(sound_name):
			uncredited.append(file)
	check(summary.contains("Kenney") and summary.contains("Fantozzi") and credits.contains("kenney.nl/assets/impact-sounds") and credits.contains("bigsoundbank.com") and credits.contains("creativecommons.org/publicdomain/zero/1.0") and uncredited.is_empty(), "game sounds credited, all CC0, every file listed (%s)" % str(uncredited))
	# 0.0.8.71 : chaque musique a sa source dans les crédits.
	var music_missing := []
	for file in DirAccess.get_files_at("res://assets/sounds/musique/"):
		if file.ends_with(".ogg") and not credits.contains(file):
			music_missing.append(file)
	check(music_missing.is_empty() and summary.contains("Meadow Thoughts") and summary.contains("Cleyton Kauffman") and credits.contains("opengameart.org/content/lonely-echoes"), "music credited, all CC0 (%s)" % str(music_missing))
	check(not credits.to_lower().contains("by-nc") and not credits.to_lower().contains("by-sa") and not credits.to_lower().contains("noncommercial"), "no NC or SA sound")
	check(summary.contains("FreeType") and summary.count("\n· ") >= 20, "Godot components listed")
	# Le fichier livré avec le jeu doit suivre le texte du jeu : sinon, le refaire (voir scripts/menus/licences.gd).
	var file_text := FileAccess.get_file_as_string("res://docs/LICENCES.txt")
	check(file_text == Licences.full_text(), "docs/LICENCES.txt up to date with this Godot version")
	check(file_text.contains("=== TEXTES DES LICENCES ===") and file_text.contains("--- Expat ---") and file_text.contains("--- FTL ---"), "full license texts included")
	var build := FileAccess.get_file_as_string("res://.github/workflows/build.yml")
	var dev := FileAccess.get_file_as_string("res://.github/workflows/dev.yml")
	check(build.contains("LICENCES.txt") and dev.contains("cp docs/LICENCES.txt out/web/"), "LICENCES.txt put next to the game in zips and on itch.io")
	var fixture := "res://.godot/essais/tests/licences/licences.json"
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = load("res://scripts/menus/user_settings.gd").new(fixture)
	app.catalog = load("res://scripts/world/world_catalog.gd").new(fixture + ".worlds")
	root.add_child(app)
	current_scene = app
	await process_frame
	# 0.1.1.2 (#285) : Paramètres → Aide et info, dernier onglet (Windows et Web) → Licences.
	check(app.SETTINGS_SECTIONS.keys()[-1] == "help" and app.SETTINGS_SECTIONS.help == "Aide et info" and not app.SETTINGS_SECTIONS.has("licences"), "Aide et info: last tab of Paramètres, in place of Licences")
	app.show_page("settings")
	app.settings_tabs.help.pressed.emit()
	check(app.help_cards.is_visible_in_tree() and app.help_buttons.keys() == app.HELP_TOPICS.keys() and app.help_buttons.licences.text == "Licences" and not app.licences_text.is_visible_in_tree(), "Aide et info shows one case per subject")
	app.help_buttons.licences.pressed.emit()
	check(app.settings_sections.help.visible and not app.help_cards.visible and app.licences_text.text == summary and app.licences_text.is_visible_in_tree(), "its Licences case shows the whole notices, word for word")
	app.settings_back_button.pressed.emit()
	check(app.page == "settings" and app.help_cards.is_visible_in_tree() and not app.licences_text.is_visible_in_tree(), "Retour goes back to the cases")
	app.help_buttons.licences.pressed.emit()
	app._cancel_page()
	check(app.page == "settings" and app.help_cards.is_visible_in_tree(), "Escape too")
	app.help_buttons.licences.pressed.emit()
	app.settings_tabs.help.pressed.emit()
	check(app.help_cards.is_visible_in_tree(), "a click on the tab shows the cases again")
	app.settings_back_button.pressed.emit()
	check(app.page == "home", "Retour from the cases leaves Paramètres")
	# 0.1.1.3 (#423) : aussi depuis « Aide et info » de l'accueil ; Retour et Échap reviennent aux cases, puis à l'accueil.
	app.information_button.pressed.emit()
	app.help_buttons.licences.pressed.emit()
	check(app.licences_text.is_visible_in_tree() and app.licences_text.text == summary, "home: Aide et info shows the same Licences page")
	app._cancel_page()
	check(app.page == "settings" and app.help_cards.is_visible_in_tree(), "Escape: back to the cards")
	app._cancel_page()
	check(app.page == "home" and app.information_button.text == "Aide et info", "Escape again: home")
	app.show_page("home")
	# 0.1.2.3 (#428) : les textes lus par le jeu entrent dans les exports ; le texte public ne contient rien de privé.
	var exported: Array = load("res://addons/history_export/history_exporter.gd").TEXTS
	check(exported == [app.HISTORY_PATH, app.VERSIONS_PATH] and exported.all(func(path: String) -> bool: return FileAccess.file_exists(path)), "history and « Organisation des versions » added to the exports")
	var public_text := FileAccess.get_file_as_string(app.VERSIONS_PATH)
	check(public_text.length() > 1000 and not ["@", "http", "ITCH_TARGET", "C:", "Claude"].any(func(word: String) -> bool: return public_text.contains(word)), "« Organisation des versions »: no e-mail, address, secret nor PC folder")
	check(summary.contains("DejaVu Sans") and summary.contains("Noto Emoji") and file_text.contains("--- Police Noto Emoji ---") and file_text.contains("SIL OPEN FONT LICENSE"), "fonts credited, licence texts included")
	# Polices de secours : seulement dans un navigateur (ici forcées pour le test).
	UiTheme.use_web_fonts(true)
	var fallbacks: Array = ThemeDB.fallback_font.fallbacks
	check(fallbacks.size() == 2 and fallbacks[0].has_char(0x21BB) and fallbacks[0].has_char(0x232B) and fallbacks[0].has_char(0x25BE) and fallbacks[1].has_char(0x1F5D1) and fallbacks[1].has_char(0x1F4CB), "web: symbols (↻ ⌫ ▾) and emojis (🗑 📋) found in the fallback fonts")
	var missing := []
	for glyph in ["→", "↑", "↓", "←", "⌫", "↻", "−", "▼", "✕", "▶", "➕", "▾", "▸", "🗑", "✏", "📋", "™", "⚙", "…", "—"]:
		var code: int = String(glyph).unicode_at(0)
		if not (ThemeDB.fallback_font.has_char(code) or fallbacks.any(func(font): return font.has_char(code))):
			missing.append(glyph)
	check(missing.is_empty(), "every symbol of the menus can be drawn on the web (missing: %s)" % str(missing))
	root.remove_child(app)
	app.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture + ".worlds"))
	print("RESULT: %d licence checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
