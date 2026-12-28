extends SceneTree
# Launcher : lecture des versions et de l'historique (0.0.4, 0.1.1.2), puis sa page à part (0.1.3.1, #251) : quatre onglets, une
# ligne par version (chevron, titre, sur ce PC, « i », signet, jouer), dossiers, recherche, séries, suppression.
# Sans GitHub ni téléchargement : la liste est donnée par le test.
# 0.1.3.2 : télécharger sans jouer et la barre (#273), nouveautés en court sous le chevron, mondes protégés autour d'une autre version
# (#440). Faux téléchargements, faux programmes : rien n'est lancé pour de vrai.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Library = preload("res://scripts/launcher/launcher_library.gd")
const Page = preload("res://scripts/launcher/launcher_page.gd")
const Notes = preload("res://scripts/launcher/launcher_notes.gd")
const Copies = preload("res://scripts/world/world_copies.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Essais = preload("res://tools/essais.gd")

# Un téléchargement sans Internet : il attend « go », puis réussit ou échoue.
class FakeLauncher extends "res://scripts/menus/launcher.gd":
	var go := false
	var problem := ""
	var asked := []

	func install(version: String) -> bool:
		asked.append(version)
		cancelled = false
		error = ""
		step = "download"
		total = 85 * 1048576
		got = 36 * 1048576
		while not go and not cancelled:
			OS.delay_msec(2)
		go = false
		step = ""
		if cancelled or not problem.is_empty():
			error = "" if cancelled else problem
			return false
		put_program(version)
		return true

	static func put_program(version: String) -> void:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder(version)))
		var file := FileAccess.open(folder(version).path_join("OrbMeka.exe"), FileAccess.WRITE)
		file.store_buffer(PackedByteArray([1, 2, 3]))
		file.close()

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
	var damaged := FileAccess.get_file_as_string(Library.path())
	Library.new().toggle_saved("0.0.3.2")
	var folder := ProjectSettings.globalize_path(Library.path()).get_base_dir()
	var aside := Array(DirAccess.get_files_at(folder)).filter(func(name: String) -> bool: return name.begins_with(Library.FILE + ".illisible-"))
	check(Library.new().is_saved("0.0.3.2") and aside.size() == 1 and FileAccess.get_file_as_string(folder.path_join(aside[0])) == damaged, "written again: what could not be read is kept beside")
	for name: String in aside:
		DirAccess.remove_absolute(folder.path_join(name))
	await _check_held_library(folder)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Library.path()))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Launcher.played_path()))

# 0.1.3.9 : le jeu et le bureau lisent et écrivent ce fichier, un antivirus le tient parfois : ce qui ne se lit pas maintenant n'est jamais pris pour une liste vide.
func _check_held_library(folder: String) -> void:
	var file := folder.path_join(Library.FILE)
	var library := Library.new()
	library.add_folder("Souvenirs")
	library.put_in("0.0.3.2", "Souvenirs")
	# Programme arrêté pendant l'écriture : il ne reste que le brouillon, entier.
	DirAccess.rename_absolute(file, file + ".tmp")
	check(Library.new().saved == {"0.0.3.2": "Souvenirs"}, "only its draft is left: it is read")
	check(Library.new().toggle_saved("0.0.3.3") and Library.new().saved == {"0.0.3.2": "Souvenirs", "0.0.3.3": ""}, "and written again without losing anything")
	library.reload()
	if not OS.has_feature("windows"):
		return
	var sign := folder.path_join("tenu.txt")
	var pid := OS.create_process("powershell.exe", ["-NoProfile", "-Command", "$held = [IO.File]::Open('%s', 'Open', 'Read', 'None'); Set-Content -LiteralPath '%s' 'oui'; Start-Sleep 30" % [file.replace("/", "\\"), sign.replace("/", "\\")]])
	await wait_for(func() -> bool: return FileAccess.file_exists(sign))
	library.reload()
	var fresh := Library.new()
	check(library.saved.size() == 2 and library.folders == ["Souvenirs"], "held by another program: the screen keeps its bookmarks and folders")
	check(not library.toggle_saved("0.0.3.4") and not library.last_error.is_empty() and library.saved.size() == 2 and not fresh.add_folder("Autre") and not fresh._save(), "nothing is written over it, and it is said: " + library.last_error)
	OS.kill(pid)
	await wait_for(func() -> bool: return FileAccess.open(file, FileAccess.READ) != null)
	fresh.note_played("0.0.3.6")
	check(fresh.saved.size() == 2 and Library.new().saved == {"0.0.3.2": "Souvenirs", "0.0.3.3": ""} and Library.new().last_played(1) == ["0.0.3.6"], "free again: read first, then written, nothing is lost")
	check(library.toggle_saved("0.0.3.4") and Library.new().saved.size() == 3, "the bookmark can be put now")
	DirAccess.remove_absolute(sign)

# 0.1.3.2 (#273) : un point réduit à son mot-clé et à sa première phrase.
func _check_short_points() -> void:
	for pair: Array in [
		["Pinceau (Alt + B) : un panneau (en images (petites)) monte. Il remplace l'ancien.", "Pinceau : un panneau monte."],
		["Launcher : depuis la 0.1.3.1, une page à part. Avant : une liste.", "Launcher : depuis la 0.1.3.1, une page à part."],
		["Suite de la 0.1.3.1. Autre chose.", "Suite de la 0.1.3.1."],
		["Un point sans mot-clé. Et sa suite.", "Un point sans mot-clé."],
		["Objets : pierre, bois, etc. et le reste. Fin.", "Objets : pierre, bois, etc. et le reste."],
		["Objets : pierre, bois, etc. Fin.", "Objets : pierre, bois, etc."],
		["Images : partout, ex. Les mains. Fin.", "Images : partout, ex. Les mains."],
		["Question : « Prêt ? » demande le jeu. Fin.", "Question : « Prêt ? » demande le jeu."],
		["Jouer : le dernier monde ; la première fois, l'accueil.", "Jouer : le dernier monde."],
		["Mal fermé (ici : tout reste", "Mal fermé (ici : tout reste"],
		["(tout entre parenthèses)", "(tout entre parenthèses)"],
		["Balises : [b]rien[/b] n'est lu", "Balises : [b]rien[/b] n'est lu"],
	]:
		check(Notes.short_point(pair[0]) == pair[1], "short point: « %s » → « %s »" % [pair[0], Notes.short_point(pair[0])])
	check(Notes._keyword_end("Même fenêtre (avant : deux).") == 0 and Notes._keyword_end("Pinceau (Alt + B) : un panneau.") == 17, "a « : » inside brackets ends no keyword: nothing is coloured up to the middle of them")
	var whole := 0
	var short := 0
	var read := Launcher.entries_from_history(FileAccess.get_file_as_string(Launcher.LOCAL_HISTORY))
	for version: String in read:
		for point: String in read[version].points:
			whole += point.length()
			short += Notes.short_point(point).length()
	check(short < whole * 0.62 and short > whole * 0.3, "the real history: about half as long (%d %%)" % roundi(short * 100.0 / whole))

func wait_for(done: Callable) -> bool:
	for index in range(1500):
		if done.call():
			return true
		await process_frame
		OS.delay_msec(1)
	return false

func quiet_page() -> bool:
	return await wait_for(func() -> bool: return page.thread == null)

func _check_downloads() -> void:
	check(Page.progress_text(36 * 1048576, 85 * 1048576, 5.6 * 1048576) == "42 % · 36 / 85 Mo · 5,6 Mo/s · encore 9 s", "progress: %s" % Page.progress_text(36 * 1048576, 85 * 1048576, 5.6 * 1048576))
	check(Page.progress_text(0, 0, 0.0) == "Téléchargement…" and Page.progress_text(3 * 1048576, 0, 51200.0) == "3 Mo · 50 Ko/s" and Page.progress_text(1048576, 85 * 1048576, 524288.0).ends_with("0,5 Mo/s · encore 3 min"), "progress: only what is known")
	check(Page.runs_from("0.0.2.6", ProjectSettings.globalize_path(Launcher.folder("0.0.2.6")).path_join("OrbMeka.exe")) and not Page.runs_from("0.0.2.6", ProjectSettings.globalize_path(Launcher.folder("0.0.2.60")).path_join("OrbMeka.exe")) and not Page.runs_from("0.0.2.6"), "the running program: from its version's folder or not")
	var fake := FakeLauncher.new()
	fake.versions = page.launcher.versions
	page.launcher = fake
	var launched := []
	page.run_version = func(version: String) -> int:
		launched.append(version)
		return 4242
	page.show_tab("played")
	shown()
	var current := Launcher.current_version()
	check(page.rows["0.0.2.6"].download != null and page.rows[current].download != null and page.rows["0.0.3.1"].download == null, "« Télécharger sans jouer »: on published versions not on this PC, the open one included")
	check(page.rows[current].download.tooltip_text == "Télécharger sans jouer" and page.rows[current].download.icon != null, "a picture, its name on hover")
	# Télécharger seulement.
	var kept: Control = page.rows["0.0.3.1"].panel
	page.rows["0.0.2.6"].download.pressed.emit()
	await settle()
	page._measured_at = -1000
	await process_frame
	check(page.job_box.is_visible_in_tree() and page.job_text.text.contains("42 % · 36 / 85 Mo") and is_equal_approx(page.job_bar.value / page.job_bar.max_value, 36.0 / 85.0), "a bar at the bottom while it downloads (%s)" % page.job_text.text)
	check(page.rows["0.0.2.6"].play.disabled and page.rows[current].download.disabled and page.latest_button.disabled and page.rows["0.0.3.1"].panel == kept, "nothing else can start meanwhile, and the list does not move")
	fake.go = true
	await quiet_page()
	check(launched.is_empty() and page.child == -1 and page.status.text == "Version 0.0.2.6 prête : le triangle vert la lance." and not page.job_box.visible, "downloaded, not played: said")
	check(page.rows["0.0.2.6"].download == null and not page.rows["0.0.2.6"].play.disabled and page.rows["0.0.2.6"].play.tooltip_text == "Jouer" and page.list.get_children().has(kept), "its row is ready to play, the others were not built again")
	# Annuler.
	page.download_version(current)
	page.job_stop.pressed.emit()
	await quiet_page()
	check(fake.cancelled and not page.job_box.visible and page.status.text == "Téléchargement annulé." and Launcher.executable(current).is_empty(), "« Annuler » stops it")
	# Raté, puis « Réessayer » : la même chose.
	fake.problem = "Pas d'Internet."
	page.download_version(current)
	fake.go = true
	await quiet_page()
	check(page.job_text.text == "Pas d'Internet." and page.job_retry.is_visible_in_tree() and page.job_stop.text == "Fermer" and not page.job_bar.visible and not page.busy(), "an error: said, with « Réessayer »")
	fake.problem = ""
	page.job_retry.pressed.emit()
	fake.go = true
	await quiet_page()
	check(launched.is_empty() and fake.asked.slice(-2) == [current, current] and not Launcher.executable(current).is_empty(), "« Réessayer » does the same again: download only")
	# La version ouverte, téléchargée depuis Godot : sa copie peut être supprimée.
	if not page.open_versions.has(current):
		page.toggle_version(current)
	check(is_instance_valid(page.rows[current].remove), "the open version can be removed when the program is not the one of its folder")
	page.rows[current].remove.pressed.emit()
	shown()
	check(Launcher.executable(current).is_empty() and page.rows[current].download != null, "removed: it can be downloaded again")
	# Partie ailleurs pendant le téléchargement : rien ne se lance par-dessus.
	Launcher.remove_version("0.0.2.6")
	page.play_version("0.0.2.6")
	check(page.job.play, "the green triangle of a missing version downloads it first")
	page.visible = false
	fake.go = true
	await quiet_page()
	await settle()
	check(launched.is_empty() and not Launcher.executable("0.0.2.6").is_empty(), "launcher left meanwhile: downloaded, never launched over the game")
	page.visible = true
	page.open_versions = {}

# 0.1.3.2 (#440) : les mondes, avant et après une partie dans une autre version.
func _check_worlds(trial: String) -> void:
	var catalog := Catalog.new(trial.path_join("mondes.json"))
	page.worlds_index = catalog.storage_path
	var current := Launcher.current_version()
	var ids := []
	for name in ["Vallée", "Île [b]", "Vieux"]:
		var id: String = catalog.create_world(name, "12").id
		ids.append(id)
		Catalog.WorldMetadata.write_stats(catalog.world_folder(id), {"version_creation": current if name != "Vieux" else "0.0.2.6", "version_ouverture": current if name != "Vieux" else "0.0.2.6"})
	var folder: String = catalog.world_folder(ids[0])
	var other: String = catalog.world_folder(ids[1])
	var launched := []
	var running := [true]
	page.run_version = func(version: String) -> int:
		launched.append(version)
		return 4242
	page.still_running = func(_pid: int) -> bool: return running[0]
	var changed := [0]
	page.worlds_changed.connect(func() -> void: changed[0] += 1)
	check(Page.RETURN_FILE == Copies.RETURN_FILE and load(Page.COPIES) == Copies, "the page knows where the copies script is, without reading it")
	# Une version plus ancienne : les mondes qu'elle peut abîmer sont copiés, puis elle est lancée.
	page.play_version("0.0.2.6")
	check(page.status.text == "Copie des mondes…" and launched.is_empty(), "before an older version: the worlds are copied first, and it is said")
	await wait_for(func() -> bool: return page.child != -1)
	check(launched == ["0.0.2.6"] and page.child == 4242 and Copies.count(folder) == 1 and Copies.count(other) == 1 and Copies.count(catalog.world_folder(ids[2])) == 0, "copied, then launched; a world it already knows is not copied")
	# Rien joué là-bas : pas de question, mais les listes sont relues.
	running[0] = false
	await wait_for(func() -> bool: return page.child == -1 and page.thread == null)
	check(changed[0] == 1 and not page.worlds.visible and not Copies.waiting(), "back without playing: no question, the lists are read again")
	# Joués là-bas : un choix par monde.
	running[0] = true
	page.play_version("0.0.2.6")
	await wait_for(func() -> bool: return page.child != -1)
	check(Copies.count(folder) == 1, "a world that did not change is not copied twice")
	for place: String in [folder, other]:
		Copies.Store.write_json(place.path_join("joueur.json"), {"ailleurs": true})
	running[0] = false
	await wait_for(func() -> bool: return page.child == -1 and page.thread == null)
	await settle()
	check(page.worlds.is_visible_in_tree() and page.worlds.title.text == "Mondes joués dans la 0.0.2.6" and page.worlds.rows.get_child_count() == 2 and root.gui_get_focus_owner() == page.worlds.safe_button, "worlds played there: one line each, « Décider plus tard » has the keyboard")
	var choices: Array = page.worlds.rows.find_children("*", "Button", true, false)
	check(choices.map(func(button: Button) -> String: return button.text) == ["Garder ce que je viens de jouer", "Revenir à avant", "Garder ce que je viens de jouer", "Revenir à avant"] and choices[1].tooltip_text.begins_with("Copie du ") and choices[1].tooltip_text.ends_with("version " + current), "two clear buttons, the copy's date and version on hover")
	check(page.worlds.rows.find_children("*", "RichTextLabel", true, false).any(func(label: RichTextLabel) -> bool: return label.get_parsed_text() == "Île [b]"), "a world's name is never read as markup")
	await press_escape()
	check(not page.worlds.visible and page.is_visible_in_tree() and Copies.pending().size() == 2, "Escape: the page stays, nothing is lost")
	page.open(true)
	await quiet_page()
	check(not page.worlds.visible, "back from Mondes or Paramètres: not asked again")
	page.open()
	await quiet_page()
	check(page.worlds.visible, "next time the launcher opens: asked again")
	var before: int = changed[0]
	page.choose_world(ids[0], true)
	await quiet_page()
	check(not FileAccess.file_exists(folder.path_join("joueur.json")) and Copies.count(folder) == 2 and changed[0] == before + 1 and page.worlds.visible and page.worlds.rows.get_child_count() == 1, "« Revenir à avant »: the world is back, what was played is kept as a copy, its line goes away")
	page.choose_world(ids[1], false)
	await quiet_page()
	check(FileAccess.file_exists(other.path_join("joueur.json")) and not page.worlds.visible and Copies.pending().is_empty(), "« Garder »: nothing changes, and no line left closes the panel")
	# Trop de copies : une seule question pour tous ces mondes.
	for place: String in [folder, other]:
		for number in range(4 - Copies.count(place)):
			Copies.Store.write_json(place.path_join("joueur.json"), {"tour": number})
			Copies.make(place, {})
		Copies.Store.write_json(place.path_join("joueur.json"), {"tour": 9})
	launched.clear()
	running[0] = true
	page.play_version("0.0.2.6")
	await quiet_page()
	await settle()
	check(page.worlds.is_visible_in_tree() and launched.is_empty() and page.worlds.rows.get_child_count() == 2 and page.worlds.rows.get_child(0).text == "« Vallée » : 4 copies", "many copies: one question for all these worlds, nothing launched yet")
	check(page.worlds.buttons.get_children().map(func(button: Button) -> String: return button.text) == ["Tout garder et jouer", "Ne garder que les 3 dernières et jouer", "Annuler"] and root.gui_get_focus_owner() == page.worlds.safe_button and page.worlds.safe_button.text == "Annuler", "three choices, « Annuler » has the keyboard")
	await press_escape()
	check(not page.worlds.visible and launched.is_empty() and Copies.count(folder) == 4 and not page.busy(), "« Annuler »: nothing copied, nothing launched")
	page.play_version("0.0.2.6")
	await quiet_page()
	page.worlds.buttons.get_child(1).pressed.emit()
	check(page.worlds.visible and launched.is_empty() and page.worlds.text.text.contains("définitif") and page.worlds.text.text.begins_with("4 copies en tout"), "keeping only the last ones: asked twice, « définitif » is said")
	await press_escape()
	check(page.worlds.visible and page.worlds.buttons.get_child_count() == 3, "Escape there: back to the first question")
	page.worlds.buttons.get_child(1).pressed.emit()
	page.worlds.buttons.get_child(0).pressed.emit()
	await wait_for(func() -> bool: return page.child != -1)
	check(launched == ["0.0.2.6"] and Copies.count(folder) == 3 and Copies.count(other) == 3, "confirmed: the last three stay, then it is launched")
	# Le launcher fermé entre-temps, un monde disparu, et quatre copies après un retour.
	Copies.Store.write_json(folder.path_join("joueur.json"), {"tour": 20})
	Copies.Store.write_json(other.path_join("joueur.json"), {"tour": 20})
	page.child = -1
	page._message = ""
	catalog = Catalog.new(page.worlds_index)
	catalog.delete_world(ids[1])
	Copies.note_process(0)
	page.open()
	await quiet_page()
	check(page.worlds.visible and page.worlds.rows.get_child_count() == 1, "launcher closed meanwhile: asked when it opens; a world that is gone has no choice left")
	page.choose_world(ids[0], true)
	await quiet_page()
	check(not page.worlds.visible and page.status.text == "« Vallée » a maintenant 4 copies : les gérer dans Mondes → Copies.", "four copies or more: said, with where to manage them (%s)" % page.status.text)
	# Une copie impossible : rien n'est lancé.
	launched.clear()
	var seen := {"needed": true, "risk": Copies.at_risk(page.worlds_index, "0.0.2.6")}
	seen.risk[0].same = ""
	var base := ProjectSettings.globalize_path(folder.path_join("monde.json"))
	DirAccess.rename_absolute(base, base + ".ailleurs")
	page._copy_and_launch("0.0.2.6", seen, false)
	await quiet_page()
	DirAccess.rename_absolute(base + ".ailleurs", base)
	check(seen.risk.size() == 1 and launched.is_empty() and page.child == -1 and page.status.text.begins_with("« Vallée » : ") and not page.busy(), "a copy that fails: nothing launched, and said (%s)" % page.status.text)
	# Plus récente que le jeu ouvert, aucun monde en danger : ni copie ni note.
	FakeLauncher.put_program("9.9.9.1")
	page.play_version("9.9.9.1")
	await wait_for(func() -> bool: return page.child != -1)
	check(launched == ["9.9.9.1"] and Copies.count(folder) == 4 and not Copies.waiting(), "a newer version: launched at once, nothing to copy")
	before = changed[0]
	running[0] = false
	await wait_for(func() -> bool: return page.child == -1 and page.thread == null)
	check(changed[0] == before + 1, "the lists are read again after any other version")
	running[0] = true
	# Le programme ne se lance pas : la note pour le retour s'en va.
	page.run_version = func(_version: String) -> int: return -1
	page.play_version("0.0.2.6")
	await quiet_page()
	await quiet_page()
	check(page.child == -1 and not Copies.waiting() and page.status.text.begins_with("Impossible de lancer"), "a program that does not start: said, nothing left to decide")

# OrbMeka Bureau 0.3 : pendant une question, un autre monde est joué ailleurs dans la version d'aujourd'hui. Il est copié aussi avant de lancer l'ancienne.
func _check_played_meanwhile(trial: String) -> void:
	var catalog := Catalog.new(trial.path_join("pendant.json"))
	page.worlds_index = catalog.storage_path
	var often: String = catalog.world_folder(catalog.create_world("Très copié", "12").id)
	var other: String = catalog.world_folder(catalog.create_world("Autre", "12").id)
	var play := func(folder: String, version: String, turn: int) -> void:
		Copies.Store.write_json(folder.path_join("joueur.json"), {"tour": turn})
		Catalog.WorldMetadata.write_stats(folder, {"version_creation": version, "version_ouverture": version})
	play.call(other, "0.0.2.6", 0)
	for turn in range(Copies.MANY + 1):
		play.call(often, Launcher.current_version(), turn)
		if turn < Copies.MANY:
			Copies.make(often, {})
	var seen := {"needed": true, "crowded": [], "risk": Copies.at_risk(page.worlds_index, "0.0.2.6")}
	var copied := []
	page.run_version = func(_version: String) -> int:
		copied.append(Copies.count(other))
		return -1
	page.play_version("0.0.2.6")
	await quiet_page()
	check(page.worlds.visible and copied.is_empty() and seen.risk.size() == 1, "one world has many copies: asked, the other one is in no danger")
	play.call(other, Launcher.current_version(), 1)
	page.worlds.buttons.get_child(0).pressed.emit()
	await wait_for(func() -> bool: return not copied.is_empty())
	await quiet_page()
	check(copied == [1], "played during the question about copies: copied too before the launch: " + str(copied))
	page._ask_danger("0.0.2.6", seen)
	play.call(other, Launcher.current_version(), 2)
	for button: Button in page.worlds.buttons.get_children():
		if button.text == "Jouer ici quand même":
			button.pressed.emit()
			break
	await wait_for(func() -> bool: return copied.size() > 1)
	await quiet_page()
	check(copied == [1, 2], "and during « zone dangereuse »: " + str(copied))

# « Automatique » (#485) : Windows passe du sombre au clair pendant une question ; un nom gardait sa couleur claire, illisible.
func _check_question_colors() -> void:
	var colors := func() -> Array:
		return page.worlds.box.find_children("*", "Label", true, false).map(func(label: Label) -> Color: return label.get_theme_color("font_color"))
	var found := {}
	for mode: String in ["dark", "light"]:
		page.use_theme(load("res://scripts/launcher/launcher_theme.gd").build(1.0, mode), mode)
		# Le nom et la petite ligne d'un gros bouton, les mots du code couleur des mondes, le dossier d'un monde.
		page.worlds.ask_big("Où ?", "", [["launcher_dossier", "Ici", "À côté", page.worlds.close], ["launcher_plus_tard", "Plus tard", "", page.worlds.close]])
		page.worlds._world_box()
		page.worlds._show_place(page.worlds._button("Lac", page.worlds.close, page.worlds.rows), "En famille")
		found[mode] = colors.call()
		if mode == "dark":
			page.use_theme(load("res://scripts/launcher/launcher_theme.gd").build(1.0, "light"), "light")
			found.turned = colors.call()
	page.worlds.close()
	page.use_theme(load("res://scripts/launcher/launcher_theme.gd").build(1.0, "dark"), "dark")
	check(found.light.size() >= 8 and found.dark != found.light and found.turned == found.light, "Windows turns light during a question: every word of it follows (%d)" % range(found.light.size()).filter(func(at: int) -> bool: return found.turned[at] != found.light[at]).size())

# Pareil pour les mots-clés, dans le « i » et sous une version dépliée.
class Read extends RefCounted:
	var color := Callable()
	var last := Color.BLACK
	func notes_of(version: String) -> Array:
		return [version]
	func title_of(_version: String) -> String:
		return "Titre"
	func entry_of(_version: String) -> Dictionary:
		last = color.call()
		return {"title": "Titre", "points": ["Pinceau : un panneau."], "more": []}

func _check_keyword_colors() -> void:
	var version: String = page.rows.keys()[0]
	if not page.open_versions.has(version):
		page.toggle_version(version)
	var before: Control = page.rows[version].details
	var read := Read.new()
	read.color = func() -> Color: return page.notes.section_color
	page.notes.open(read, "1")
	var dark := read.last
	page.use_theme(load("res://scripts/launcher/launcher_theme.gd").build(1.0, "light"), "light")
	check(read.last != dark and page.notes.text.get_parsed_text().contains("Pinceau : un panneau."), "and the keywords of the open « i », written again")
	check(page.rows[version].details != before and page.rows[version].details.is_visible_in_tree(), "and those under an unfolded version")
	page.notes.close()
	page.use_theme(load("res://scripts/launcher/launcher_theme.gd").build(1.0, "dark"), "dark")
	page.toggle_version(version)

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
	await _check_library()
	_check_short_points()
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
	page.worlds_index = trial.path_join("mondes.json")
	page.launcher.versions = list
	for name: String in ["play_here", "settings_wanted", "worlds_wanted", "back_wanted"]:
		page.connect(name, func() -> void: asked.append(name))
	root.add_child(page)
	page.use_theme(load("res://scripts/launcher/launcher_theme.gd").build(1.0, "dark"), "dark")
	check(not ResourceLoader.has_cached(Page.SHORTCUTS), "the shortcuts of worlds are read only when a new instance needs them")
	page.open()
	await settle()
	check(page.tab_buttons.values().map(func(button: Button) -> String: return button.text) == ["Jouer", "Versions jouées", "Versions installées", "Versions enregistrées", "Ajouter"] and page.tab == "play" and page.tab_buttons.play.button_pressed, "five tabs, « Jouer » first")
	page.use_theme(load("res://scripts/launcher/launcher_theme.gd").build(2.0, "dark"), "dark")
	page.set_anchors_preset(Control.PRESET_TOP_LEFT)
	page.size = Vector2(1024, 500)
	page._fit_tabs()
	check(page.tab_buttons.installed.text == "Installées" and page.tab_buttons.installed.accessibility_name == "Versions installées" and page.tab_buttons.play.get_parent().get_combined_minimum_size().x <= 1024 - 44, "a small window with a big text: shorter names, all of them visible")
	page.use_theme(load("res://scripts/launcher/launcher_theme.gd").build(1.0, "dark"), "dark")
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page._fit_tabs()
	check(page.tab_buttons.installed.text == "Versions installées", "and back")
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
	check(line.find(row.chevron) == 0 and line[1].text == current + " — " + page.launcher.title_of(current) and line.slice(-4 if Launcher.supported() else -3) == ([row.info, row.save, row.download, row.play] if Launcher.supported() else [row.info, row.save, row.play]), "chevron, number and title, then « i », bookmark, download only and play")
	check(page.rows["0.0.2.6"].panel.find_children("*", "TextureRect", true, false).size() == 1 and row.panel.find_children("*", "TextureRect", true, false).is_empty(), "a small mark only on the versions kept on this PC")
	# Le chevron : les informations sous la ligne, les autres versions restent.
	page.rows["0.0.2.6"].chevron.pressed.emit()
	await settle()
	check(is_instance_valid(page.rows["0.0.2.6"].details) and page.rows["0.0.2.6"].details.is_visible_in_tree() and page.rows.size() == 5, "the chevron unfolds the information, the other rows stay")
	page.toggle_version(current)
	var points: Array = page.launcher.entry_of(current).points
	var unfolded: Array = page.rows[current].details.find_children("*", "RichTextLabel", true, false).map(func(label: RichTextLabel) -> String: return label.get_parsed_text())
	check(points.is_empty() or points.all(func(point: String) -> bool: return unfolded[-1].contains(Notes.short_point(point))), "the chevron of a recent version: each of its %d points, short" % points.size())
	page.toggle_version(current)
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
	if Launcher.supported():
		await _check_downloads()
		await _check_worlds(trial)
		await _check_played_meanwhile(trial)
		page.show_tab("played")
		shown()
	page.rows[current].play.pressed.emit()
	page.tools.settings.pressed.emit()
	page.tools.worlds.pressed.emit()
	page.back_button.pressed.emit()
	check(asked == ["play_here", "settings_wanted", "worlds_wanted", "back_wanted"], "the open version, Paramètres, Mondes and back: asked to the game (%s)" % str(asked))
	_check_question_colors()
	_check_keyword_colors()
	# Rien de coupé, même avec un grand texte.
	page.use_theme(load("res://scripts/launcher/launcher_theme.gd").build(1.5, "light"), "light")
	await settle()
	var window := root.get_visible_rect()
	check([page.tools.settings, page.back_button, page.status].all(func(node: Control) -> bool: return window.encloses(node.get_global_rect())), "large text: everything stays inside the window")
	# 0.1.3.2 : la barre ratée et les deux questions, avec beaucoup de mondes aux longs noms.
	page.job = {"version": "0.0.2.6", "play": false, "error": "Téléchargement impossible : pas d'Internet, ou GitHub ne répond pas. ".repeat(2)}
	page._show_job()
	await settle()
	check([page.job_text, page.job_retry, page.job_stop, page.status].all(func(node: Control) -> bool: return window.encloses(node.get_global_rect())), "large text: a long download error stays inside the window")
	page.stop_job()
	var many_worlds := []
	for index in range(12):
		many_worlds.append({"id": str(index), "name": "Un monde au très long nom, vraiment très long %d" % index, "count": 5, "version": "0.0.2.6", "before": "Copie"})
	page.worlds.show_choices(many_worlds, func(_id: String, _back: bool) -> void: pass, "« Un monde » a maintenant 4 copies : les gérer dans Mondes → Copies.")
	await settle()
	check(window.encloses(page.worlds.box.get_global_rect()) and page.worlds.scroll.size.y > 100.0 and page.worlds.box.get_global_rect().encloses(page.worlds.safe_button.get_global_rect()), "large text, twelve worlds: the choices scroll inside the window")
	page.worlds.close()
	page.worlds.ask_copies(many_worlds, "0.0.2.6", 3, "48 Mo", func(_only_last: bool) -> void: pass)
	await settle()
	check(window.encloses(page.worlds.box.get_global_rect()) and page.worlds.scroll.size.y > 100.0 and page.worlds.box.get_global_rect().encloses(page.worlds.safe_button.get_global_rect()), "large text, twelve worlds: the question about copies too")
	page.worlds.close()
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "verification never captures pointer")
	root.remove_child(page)
	page.free()
	await process_frame
	Essais.effacer("launcher-test")
	print("RESULT: %d launcher checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
