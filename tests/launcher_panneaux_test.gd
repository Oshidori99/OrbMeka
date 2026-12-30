extends "res://tests/versions_instance_test.gd"
# 0.1.3.6 (demande de l'utilisateur) : dans le launcher, le panneau d'attention à droite d'une version du jeu (jaune, orange, rouge), sa question avant la
# première partie, « Tout sauvegarder », et l'onglet « Versions installées ». Les outils sont ceux de versions_instance_test.gd ; la sauvegarde elle-même :
# sauvegarde_complete_test.gd ; le zip fait d'office avant de jouer (0.1.3.8, #482) : launcher_zip_test.gd, ici il n'a pas de dossier d'essai et ne se fait pas.
const Signs = preload("res://scripts/launcher/version_signs.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
const Backup = preload("res://scripts/launcher/backup.gd")
const ZipOf = preload("res://scripts/launcher/zip_backup.gd")
const PLAY := "Jouer, OrbMeka sauvegarde tout avant"

func _run() -> void:
	root.size = Vector2i(1280, 720)
	_check_signs()
	var real := OS.get_environment("APPDATA")
	trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
	Instances.common = trial.path_join("a/Godot/app_userdata/OrbMeka")
	Instances.root = Instances.common.get_base_dir().path_join(Instances.FOLDER)
	Launcher.root = Instances.common.path_join("launcher")
	Launcher.sources = Instances.sources
	DirAccess.make_dir_recursive_absolute(Launcher.root)
	OS.set_environment("APPDATA", trial.path_join("a").replace("/", "\\"))
	if Launcher.supported():
		await _check_rows()
		await _check_question()
		await _check_too_old()
		await _check_stop()
		page.free()
	else:
		print("(the rows and the questions: Windows only)")
	Instances.choose("")
	OS.set_environment("APPDATA", real)
	Launcher.sources = Callable()
	Essais.effacer(trial_name)
	print("RESULT: %d launcher signs checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _check_signs() -> void:
	var entries := Launcher.entries_from_history(FileAccess.get_file_as_string(Launcher.LOCAL_HISTORY))
	for version: String in entries:
		if version.begins_with("0.1.3.") and version.get_slice(".", 3).to_int() <= Signs.LAST_LOT:
			var risk := Signs.of(version, entries[version].points)
			check(risk.get("level") in Signs.LEVELS and not risk.words.is_empty() and MenuImages.texture(Signs.IMAGES + risk.level) != null, "%s: %s, %s" % [version, risk.get("level"), risk.get("words")])
	check(Signs.of("0.1.3.6", entries["0.1.3.6"].points).level == "orange", "0.1.3.6: orange, said by its own history")
	check(Signs.of("0.1.3.9", []).level == "jaune" and Signs.of("0.1.3.8", ["autre chose"]).words == Signs.IN_WORKS, "up to 0.1.3.9 the series has one, even if its history says nothing")
	check(Signs.of("0.1.3.10", []).is_empty() and Signs.of("0.1.3.10", entries.get("0.1.3.10", {}).get("points", [])).is_empty() and Signs.of("0.1.3.11", ["Joueurs (panneau jaune) : essai."]).level == "jaune", "from 0.1.3.10 on, only if its history says so (#487)")
	check(Signs.of("0.1.2.6", entries["0.1.2.6"].points).is_empty() and Signs.of("0.1.4.1", ["Un point (panneau) : rien"]).is_empty() and Signs.of("0.1.30.1", []).is_empty(), "nothing on the others")
	# Une version plus récente que ce launcher : lue dans l'historique de GitHub.
	var later := Launcher.entries_from_history("0.1.4.2 — Plus tard\n- Un point.\n- Nouveaux dossiers (panneau jaune) : un dossier de plus.\n- Mondes (panneau rouge) : tout change de place.\n")
	var risk := Signs.of("0.1.4.2", later["0.1.4.2"].points)
	check(risk == {"level": "rouge", "words": "Tout change de place."}, "a later version says it itself; the most serious one wins: " + str(risk))

# Le bouton du panneau sur la ligne d'une version ; null : aucun.
func sign_on(version: String) -> Button:
	for button: Button in page.rows[version].panel.find_children("*", "Button", true, false):
		if button.icon != null and button.pressed.get_connections().any(func(each: Dictionary) -> bool: return each.callable.get_method() == &"show_sign"):
			return button
	return null

func level_on(version: String) -> String:
	var button := sign_on(version)
	return "" if button == null else Signs.LEVELS.filter(func(level: String) -> bool: return button.icon == MenuImages.texture(Signs.IMAGES + level))[0]

func shown_words() -> Array:
	return page.worlds.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button.is_visible_in_tree()).map(words_of)

# Un gros bouton en image n'a pas de texte à lui : son nom.
func words_of(button: Button) -> String:
	return button.text if not button.text.is_empty() else button.accessibility_name

func answer(words: String) -> bool:
	for button: Button in page.worlds.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and words_of(button) == words:
			button.pressed.emit()
			return true
	return false

func _check_rows() -> void:
	for version in [OLDER, "0.1.3.3", OLD, "0.1.3.5"]:
		install(Launcher.root, version)
	var path := Instances.create("", "Test", Launcher.current_version())
	Instances.choose(path)
	install(Instances.versions_of(path), "0.1.3.5")
	install(Instances.versions_of(path), OLD, "OrbMeka.jeu")
	_make_page()
	page._told = {}
	page.launcher.versions = [Launcher.current_version(), "0.1.3.5", OLD, "0.1.3.3", OLDER].map(func(version: String) -> Dictionary: return {"version": version, "name": ""})
	page.open()
	await idle()
	page.show_tab("add")
	page.open_series = {Launcher.group_of(Launcher.current_version()): true, "0.1.3": true, "0.1.2": true}
	page.fill()
	page.fill_more()
	check([level_on("0.1.3.5"), level_on(OLD), level_on("0.1.3.3"), level_on(OLDER)] == ["orange", "rouge", "rouge", "rouge"], "« Ajouter », in an instance: orange, and red for those too old for its worlds: " + str([level_on("0.1.3.5"), level_on(OLD), level_on("0.1.3.3"), level_on(OLDER)]))
	check(level_on(Launcher.current_version()) == page.sign_of(Launcher.current_version()).get("level", ""), "the open version has its own")
	await _check_aligned("« Ajouter »")
	page.library.note_played("0.1.3.5")
	page.show_tab("played")
	page.fill_more()
	check(page.rows.has("0.1.3.5") and level_on("0.1.3.5") == "orange", "« Versions jouées » too")
	await _check_aligned("« Versions jouées »")
	# Versions installées : celles d'ici seulement, de la plus récente à la plus ancienne.
	page.show_tab("installed")
	page.fill_more()
	check(page.rows.keys() == [Launcher.current_version(), "0.1.3.5", OLD], "« Versions installées »: those of this instance, newest first: " + str(page.rows.keys()))
	await _check_aligned("« Versions installées »")
	Instances.choose("")
	page.worlds_index = Instances.index_of("")
	page.change_place()
	page.library.played.clear()
	page.show_tab("installed")
	page.fill_more()
	check(page.rows.keys() == ["0.1.3.5", OLD, "0.1.3.3", OLDER], "the launcher of the old versions: its own, without this one, which does not play there: " + str(page.rows.keys()))
	check([level_on("0.1.3.5"), level_on(OLD), level_on("0.1.3.3"), level_on(OLDER)] == ["orange", "orange", "jaune", ""], "there, nothing newer was played: no red")
	await _check_aligned("one without a sign")
	page.library.note_played("0.1.3.5")
	page.fill()
	page.fill_more()
	check(level_on(OLDER) == "rouge" and level_on("0.1.3.3") == "jaune", "played since in a newer one: red for the one that does not protect worlds")
	# On choisit une version pour une nouvelle instance : rien à cliquer d'autre.
	page.pick("Laquelle ?", "launcher_instance", func(_version: String) -> void: pass)
	page.fill_more()
	check(page.rows.keys().all(func(version: String) -> bool: return sign_on(version) == null), "choosing a version for an instance: no sign in the way")
	page.picking = {}
	page._show_pick()
	Instances.choose(path)
	page.worlds_index = Instances.index_of(path)
	page.change_place()
	await idle()

# Chaque bouton à la même place sur toutes les lignes, qu'il y en ait un avant lui ou pas.
func _check_aligned(where: String) -> void:
	await idle()
	var places := {}
	for version: String in page.rows:
		var row: Dictionary = page.rows[version]
		var found := {"sign": sign_on(version), "info": row.info, "save": row.save, "download": row.download, "play": row.play}
		for name: String in found:
			if found[name] != null:
				places.get_or_add(name, {})[roundi(found[name].global_position.x)] = true
		for mark: Control in row.panel.find_children("*", "TextureRect", true, false):
			places.get_or_add("mark", {})[roundi(mark.global_position.x)] = true
	check(page.rows.size() > 1 and places.values().all(func(each: Dictionary) -> bool: return each.size() == 1), "%s: each button is at the same place on every line: %s" % [where, places])

func _check_question() -> void:
	var path := Instances.root.path_join("Test")
	put(Instances.data_of(path).path_join("parametres/video.json"), "{}")
	page.library.played.clear()
	page.show_tab("installed")
	page.fill_more()
	# Un clic sur le panneau.
	sign_on("0.1.3.5").pressed.emit()
	await idle()
	check(page.worlds.visible and page.worlds.title.text.contains("0.1.3.5") and shown_words().size() == 2 and shown_words()[0].begins_with("Tout sauvegarder (") and shown_words()[1] == "Fermer", "a click on the sign: why, and « Tout sauvegarder »: " + str(shown_words()))
	answer("Fermer")
	check(not page.worlds.visible and launched.is_empty() and ZipOf.asked_for().is_empty(), "closed: nothing happened")
	# Tout sauvegarder, sans jouer : un zip (0.1.3.10, #483), et dit où c'est.
	ZipOf.home = trial.path_join("Utilisateur")
	DirAccess.make_dir_recursive_absolute(ZipOf.home)
	ZipOf.set_place(ZipOf.proposed())
	sign_on("0.1.3.5").pressed.emit()
	await idle()
	answer(shown_words()[0])
	await wait_for(func() -> bool: return not page.busy())
	await idle()
	check(ZipOf.made(true).size() == 1 and page.worlds.visible and page.worlds.title.text == "Tout est sauvegardé" and page.worlds.text.text.contains(ZipOf.made(true)[0].path.get_file()) and "Voir la sauvegarde" in shown_words() and launched.is_empty(), "all saved, and it says where: " + page.worlds.text.text)
	answer("Fermer")
	sign_on("0.1.3.5").pressed.emit()
	await idle()
	check("Voir les sauvegardes (1)" in shown_words(), "the sign now shows the ones made: " + str(shown_words()))
	answer("Fermer")
	# Sans dossier d'essai, le zip d'avant de jouer ne se fait pas ici.
	ZipOf._keep({ZipOf.PLACE_KEY: ""})
	ZipOf.home = ""
	# Avant de jouer, la première fois : ce que dit le panneau, et rien à choisir pour la sauvegarde (0.1.3.8, #482).
	page.play_version("0.1.3.5")
	await idle()
	check(page.worlds.visible and launched.is_empty() and page.worlds.title.text.contains("0.1.3.5") and shown_words() == [PLAY, "Plus tard, Rien ne change"], "before playing: explained first: " + str(shown_words()))
	answer("Plus tard, Rien ne change")
	check(launched.is_empty() and not page.busy() and Instances.version_of(path) == Launcher.current_version(), "cancelled: nothing changes")
	page.play_version("0.1.3.5")
	await idle()
	answer(PLAY)
	await wait_for(func() -> bool: return not launched.is_empty())
	await idle()
	check(launched.size() == 1 and launched[0][0] == "0.1.3.5" and not page.moving and not page.worlds.visible, "then played: " + str(launched))
	page.play_version("0.1.3.5")
	await wait_for(func() -> bool: return launched.size() == 2)
	await idle()
	check(launched.size() == 2 and not page.worlds.visible, "the next times: no question")
	# Trop ancienne, dans une instance où elles sont permises : une seule question, celle qui dit où vont ses mondes.
	Instances.allow_old(path, true)
	page.play_version(OLD)
	await idle()
	var words := shown_words()
	if words.is_empty():
		check(launched.size() == 3, "nothing to say about where its worlds are: launched")
	else:
		check(not words.any(func(each: String) -> bool: return each.contains("sauvegarder")), "too old: nothing to choose there either: " + str(words))
		answer("Annuler")

# 0.1.3.7 (#462) : une version du jeu qui demande un launcher plus récent n'est ni téléchargée ni lancée, et rien n'est écrit.
func _check_too_old() -> void:
	check(Signs.needs(["Un point.", "Mondes (launcher 0.1.4.2 ou plus) : pourquoi.", "Autre (launcher 0.1.3.9 ou plus) : pourquoi."], Launcher.older) == "0.1.4.2" and Signs.needs(["Le launcher 0.1.4.2 ou plus."], Launcher.older).is_empty(), "the version says which launcher it needs: the most recent one asked for")
	launched.clear()
	var opened := []
	page.open_address = func(address: String) -> Error:
		opened.append(address)
		return OK
	page.launcher.entry_of("0.1.3.5")
	page.launcher.entries["0.9.9.9"] = {"title": "Plus tard", "points": ["Bureau (launcher 0.9.0.1 ou plus) : elle en a besoin."], "more": []}
	page.launcher.entries["0.9.9.8"] = {"title": "Plus tard", "points": ["Bureau (launcher %s ou plus) : elle en a besoin." % Launcher.current_version()], "more": []}
	var before := dated(Instances.common.get_base_dir())
	for action: Callable in [page.play_version.bind("0.9.9.9"), page.download_version.bind("0.9.9.9")]:
		action.call()
		await idle()
		check(page.worlds.visible and page.worlds.title.text.contains("trop ancien") and launched.is_empty() and page.job.is_empty() and not page.busy(), "too old a launcher: refused, and said: " + page.worlds.title.text)
		answer("Plus tard, Rien ne change")
	check(dated(Instances.common.get_base_dir()) == before, "refused: nothing was written")
	page.play_version("0.9.9.9")
	await idle()
	answer("Mettre à jour le launcher, Ouvre la page officielle")
	check(opened == [Launcher.DOWNLOADS] and not page.worlds.visible, "« Mettre à jour » opens the official page: " + str(opened))
	check(not page._refused("0.9.9.8") and not page._refused("0.1.3.5") and not page._refused("9.9.9.9"), "recent enough, or it says nothing: not refused")

# {fichier: [date, taille]}, sans passer par un lien.
func dated(place: String) -> Dictionary:
	var result := {}
	for name: String in Folders.names_in(place, true):
		result[place.path_join(name)] = [FileAccess.get_modified_time(place.path_join(name)), FileAccess.get_size(place.path_join(name))]
	for name: String in Folders.names_in(place):
		if not Instances._is_link(place.path_join(name)):
			result.merge(dated(place.path_join(name)))
	return result

func _check_stop() -> void:
	ZipOf.home = trial.path_join("Utilisateur")
	ZipOf.set_place(ZipOf.proposed())
	var before := ZipOf.made(true).size()
	for number in range(400):
		put(Instances.common.path_join("mondes/Grand/zones/zone_%d.bin" % number), "x".repeat(2000))
	page.back_up()
	check(page.worlds.visible and shown_words() == ["Arrêter"], "a long work: only « Arrêter »: " + str(shown_words()))
	answer("Arrêter")
	await wait_for(func() -> bool: return not page.busy())
	await idle()
	ZipOf.home = ""
	check(ZipOf.made(true).size() == before and not page.worlds.visible and page.status.text.contains("arrêtée") and not page.moving, "stopped: no half backup, and it says so: " + page.status.text)
