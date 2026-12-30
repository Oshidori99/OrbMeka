extends SceneTree
# 0.1.4 (#488) : les qualités vidéo du joueur (video_qualities.gd, settings_qualities.gd) : un fichier chacune, dans de vrais dossiers ; jamais une perdue, écrasée
# ou enregistrée toute seule ; « Personnalisé » reste ce qu'il était ; une 0.1.3.11 qui passe par là n'abîme rien. Mises à la Poubelle : poubelle_jeu_test.gd.
const Settings = preload("res://scripts/menus/user_settings.gd")
const SettingsFiles = preload("res://scripts/menus/settings_files.gd")
const Qualities = preload("res://scripts/menus/video_qualities.gd")
const Essais = preload("res://tools/essais.gd")
var checks := 0
var failures := 0
var folder := ""
var holder := -1

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func json(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}

func put(path: String, words: String) -> void:
	if Essais.dedans(path, folder):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(words)
		file.close()

func quality(changes := {}) -> Dictionary:
	return Settings.preset_values("beauty").merged(changes, true)

func change(settings: RefCounted, changes: Dictionary) -> bool:
	return settings.apply_texts(settings.values.merged(changes, true))

func choose(settings: RefCounted, name: String) -> bool:
	return settings.apply_texts(settings.values.merged({"quality": name, "quality_chosen": true}, true))

func quality_of(settings: RefCounted) -> Dictionary:
	return Settings._quality_part(settings.values)

func paths(from: RefCounted) -> Array:
	from.read_all()
	return from.list.map(func(entry: Dictionary) -> String: return entry.path)

func _run() -> void:
	folder = Essais.du_test("qualites_video")
	_check_files()
	_check_names()
	_check_folders()
	_check_order()
	_check_by_hand()
	_check_chosen()
	_check_older()
	_check_light()
	_check_instances()
	if OS.has_feature("windows"):
		_check_held()
	await _check_page()
	print("RESULT: %d video quality checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _check_files() -> void:
	var all := Qualities.new(folder.path_join("fichiers"))
	check(paths(all).is_empty() and not DirAccess.dir_exists_absolute(all.root), "none yet: nothing is written")
	check(all.create("", "Nuit", quality()) == "Nuit" and all.create("", "Jour", quality({"shadows": "off"})) == "Jour", "two made: " + all.last_error)
	check(paths(all) == ["Jour", "Nuit"] and all.find("Nuit").values == quality() and all.find("Jour").values.shadows == "off", "both read again, in order, with their own settings")
	check(json(all.file_of("Nuit")).nom == "Nuit" and json(all.file_of("Nuit")).reglages.size() == Settings.QUALITY_KEYS.size(), "a clear file each")
	check(all.create("", "nuit", quality()).is_empty() and all.last_error == Qualities.TAKEN and all.find("Nuit").values == quality(), "the same name, other capitals: refused, nothing replaced")
	var data := json(all.file_of("Nuit"))
	data["plus_tard"] = "gardé"
	data.reglages["nuages"] = "beaucoup"
	put(all.file_of("Nuit"), JSON.stringify(data))
	check(all.save_into("Nuit", quality({"view_distance": 11.0})), "saved into it: " + all.last_error)
	data = json(all.file_of("Nuit"))
	check(data.reglages.view_distance == 11.0 and data.plus_tard == "gardé" and data.reglages.nuages == "beaucoup", "what a later version put there stays")
	check(all.rename("Nuit", "Soir") == "Soir" and paths(all) == ["Jour", "Soir"] and all.find("Soir").values.view_distance == 11.0 and json(all.file_of("Soir")).nom == "Soir", "renamed, its settings too")
	check(all.rename("Soir", "SOIR") == "SOIR" and paths(all) == ["Jour", "SOIR"], "only its capitals")
	check(all.rename("SOIR", "Jour").is_empty() and all.last_error == Qualities.TAKEN and paths(all) == ["Jour", "SOIR"], "a name already taken: refused, both are there")
	check(all.question() == Qualities.FOR_GOOD, "outside an instance: deleted for good, and said")
	put(all.file_of("Jour") + ".tmp", FileAccess.get_file_as_string(all.file_of("Jour")))
	check(all.remove("Jour") and paths(all) == ["SOIR"], "deleted, and an old .tmp beside does not bring it back")
	check(all.save_into("Jour", quality()) == false and all.last_error == Qualities.GONE and paths(all) == ["SOIR"], "saving into one that left: said, nothing written")

func _check_names() -> void:
	var all := Qualities.new(folder.path_join("noms"))
	for name: String in ["CON", "nul.1", "Nuit ? 4:3", "a/b\\c", ".caché", "Fin...", "Émoji 🌙", "aux"]:
		var path := all.create("", name, quality())
		all.read_all()
		var file := path + ".json"
		check(not path.is_empty() and not path.contains("/") and file in Array(DirAccess.get_files_at(all.root)) and all.find(path).get("name") == name, "« %s »: a file Windows accepts (%s), shown as written (%s)" % [name, file, all.find(path).get("name", all.last_error)])
	var count := paths(all).size()
	check(count == 8 and all.create("", "nuit _ 4_3", quality()).is_empty() and all.last_error == Qualities.TAKEN, "two names for the same file: refused")
	for name: String in ["", "   ", "\n"]:
		check(all.create("", name, quality()).is_empty() and all.last_error == Qualities.NO_NAME, "no name: refused")
	check(all.create("", "x".repeat(200), quality()).length() == Qualities.NAME_MAX, "a very long name: cut")
	var deep := ""
	var made := 0
	while made < 40:
		var next := all.make_folder(deep, "d".repeat(30))
		if next.is_empty():
			break
		deep = next
		made += 1
	check(made > 0 and made < 40 and all.last_error == Qualities.TOO_LONG, "folder in folder: stopped before Windows cannot read it (%d)" % made)
	check(not all.create(deep, "Loin", quality()).is_empty() and deep.path_join("Loin") in paths(all), "in the deepest one, a quality still fits")
	check(all.create(deep, "x".repeat(40), quality()).is_empty() and all.last_error == Qualities.TOO_LONG, "a longer name there: refused")
	# Le nom le plus long qui y tient : plus aucune lettre de libre, où que soit le projet sur le disque.
	var longest := 40
	while longest > 1 and all.create(deep, "y".repeat(longest), quality()).is_empty():
		longest -= 1
	all.read_all()
	check(all.rename_folder(deep.get_slice("/", 0), "d".repeat(40)).is_empty() and all.last_error == Qualities.TOO_LONG and deep.path_join("Loin") in paths(all), "a longer name for the first folder: refused, all still read")

func _check_folders() -> void:
	var all := Qualities.new(folder.path_join("dossiers"))
	check(all.make_folder("", "Été") == "Été" and all.make_folder("Été", "Plage") == "Été/Plage" and all.make_folder("", "été").is_empty() and all.last_error == Qualities.TAKEN, "a folder in a folder; the same name twice: refused")
	all.create("", "Nuit", quality())
	all.create("Été", "Nuit", quality({"shadows": "off"}))
	all.create("Été/Plage", "Midi", quality())
	check(paths(all).size() == 3 and all.find("Nuit").values.shadows == "far" and all.find("Été/Nuit").values.shadows == "off", "the same name in two folders: two qualities")
	check(all.folders == ["Été", "Été/Plage"] and all.folders_in("") == ["Été"] and all.folders_in("Été") == ["Été/Plage"] and all.count_in("Été") == 2 and all.inside("Été").size() == 1, "each folder knows what it holds")
	check(all.move("Nuit", "Été").is_empty() and all.last_error == Qualities.TAKEN and paths(all).size() == 3, "put where that name is taken: refused, nothing replaced")
	check(all.move("Nuit", "Été/Plage") == "Été/Plage/Nuit" and "Été/Plage/Nuit" in paths(all) and not "Nuit" in paths(all), "put in a folder")
	check(all.move("Été/Plage/Nuit", "") == "Nuit" and "Nuit" in paths(all), "and out of it")
	check(all.rename_folder("Été", "ÉTÉ") == "ÉTÉ" and all.rename_folder("ÉTÉ", "Vacances") == "Vacances" and "Vacances/Plage/Midi" in paths(all), "a folder renamed, all inside follows")
	check(Qualities.follow("Été/Plage/Midi", "Été", "Vacances") == "Vacances/Plage/Midi" and Qualities.follow("Étéindre", "Été", "X") == "Étéindre", "and so do their addresses")
	all.make_folder("", "Hiver")
	paths(all)
	check(all.move_folder("Hiver", "Vacances") == "Vacances/Hiver" and all.move_folder("Vacances", "Vacances/Hiver") == "Vacances" and "Vacances/Plage/Midi" in paths(all), "a folder in another, never in itself")
	put(all.root.path_join("Vacances/lisez.txt"), "à moi")
	all.create("Vacances", "Seule", quality())
	paths(all)
	var moved := all.remove_folder("Vacances")
	check(all.last_error.is_empty() and moved.get("Vacances/Nuit") == "Nuit 2" and moved.get("Vacances/Seule") == "Seule", "a folder deleted: what it held goes up, « Nuit 2 » beside « Nuit » (%s)" % all.last_error)
	var left := paths(all)
	left.sort()
	check(left == ["Nuit", "Nuit 2", "Plage/Midi", "Seule"] and all.folders == ["Hiver", "Plage"] and FileAccess.file_exists(all.root.path_join("lisez.txt")), "no quality lost, nor the player's own file: %s" % [left])
	check(all.find("Nuit").values.shadows == "far" and all.find("Nuit 2").values.shadows == "off" and all.find("Nuit 2").name == "Nuit 2", "each keeps its settings")

func _check_by_hand() -> void:
	var all := Qualities.new(folder.path_join("main"))
	all.create("", "Nuit", quality())
	put(all.root.path_join("Reçues/De Paul/Nuit - Copie.json"), FileAccess.get_file_as_string(all.file_of("Nuit")))
	check(paths(all).has("Reçues/De Paul/Nuit - Copie") and all.find("Reçues/De Paul/Nuit - Copie").name == "Nuit - Copie" and all.folders == ["Reçues", "Reçues/De Paul"], "copied by hand: there, under its file's name")
	put(all.root.path_join("Bornes.json"), JSON.stringify({"reglages": {"view_distance": 5000, "far_extra": -3, "grass_zones": 2.4, "resolution_3d": 71, "shadows": "énormes", "shadow_size": 2048, "antialiasing": null, "grass_density": "low"}}))
	paths(all)
	check(all.find("Bornes").values == {"view_distance": 32.0, "far_extra": 0.0, "grass_zones": 2.0, "resolution_3d": 70.0, "grass_density": "low"}, "out of bounds: brought back; unknown: left out (%s)" % all.find("Bornes").values)
	var words := {"Liste.json": "[1, 2]", "Autre.json": "{\"nom\": \"rien à voir\"}", "Vide.json": "{\"reglages\": {}}", "Faux.json": "{\"reglages\": \"non\"}", "note.txt": "{"}
	for name: String in words:
		put(all.root.path_join(name), words[name])
	put(all.root.path_join("Reçues/Abîmée.json"), "{\"reglages\": {\"view_dist")
	put(all.root.path_join("Entière.json.tmp"), FileAccess.get_file_as_string(all.file_of("Nuit")))
	put(all.root.path_join("Coupée.json.tmp"), "{\"reglages\": {")
	var found := paths(all)
	found.sort()
	check(found == ["Bornes", "Entière", "Nuit", "Reçues/De Paul/Nuit - Copie"], "only real ones are shown, a whole .tmp left alone too: %s" % [found])
	check(words.keys().all(func(name: String) -> bool: return FileAccess.get_file_as_string(all.root.path_join(name)) == words[name]), "other files are not touched")
	var there := Array(DirAccess.get_files_at(all.root.path_join("Reçues")))
	check(all.aside.size() <= 1 and there.size() == 1 and there[0].begins_with("Abîmée.json.illisible-"), "a damaged one is set aside, never deleted: %s" % [there])
	check(paths(all).size() == 4 and all.aside.is_empty(), "and said only once")

func _check_chosen() -> void:
	var path := folder.path_join("choisie.json")
	var settings := Settings.new(path)
	check(change(settings, {"view_distance": 9.0, "shadows": "off"}) and settings.values.quality == "custom", "my own settings, by hand")
	var mine := quality_of(settings)
	var night := quality({"view_distance": 21.0})
	check(settings.choose_named("Nuit", night) and quality_of(settings) == night and settings.named_shown() == "Nuit" and settings.preset_shown().is_empty(), "a quality of mine chosen: its settings, all of them")
	check(settings.custom_quality == mine, "« Personnalisé » did not change")
	settings = Settings.new(path)
	check(quality_of(settings) == night and settings.named_shown() == "Nuit" and settings.custom_quality == mine, "the game closed and opened again: the same")
	check(change(settings, {"music_volume": 12.0}) and settings.named_shown() == "Nuit" and settings.custom_quality == mine, "another setting, not of the quality: nothing moves")
	check(change(settings, {"far_extra": 3.0}) and settings.named_shown() == "Nuit" and settings.custom_quality == quality_of(settings), "a setting changed by hand: still that one, and « Personnalisé » takes it, as today")
	settings = Settings.new(path)
	check(settings.named_shown() == "Nuit" and settings.values.far_extra == 3.0 and settings.named.reglages == night, "opened again: still chosen, still changed")
	check(settings.choose_named("Demi", {"view_distance": 4.0}) and settings.values.view_distance == 4.0 and settings.values.far_extra == 3.0, "one that says little: only that changes")
	var custom: Dictionary = settings.custom_quality
	check(settings.forget_named() and settings.named_shown().is_empty() and settings.preset_shown().is_empty() and settings.values.view_distance == 4.0 and settings.custom_quality == custom, "deleted: my settings stay, and « Personnalisé » too")
	settings = Settings.new(path)
	check(settings.named_shown().is_empty() and settings.preset_shown().is_empty() and settings.custom_quality == custom, "opened again: the same")
	check(change(settings, {"grass_zones": 7.0}) and settings.preset_shown() == "custom" and settings.custom_quality == quality_of(settings), "a setting changed by hand then: « Personnalisé » again")
	settings.choose_named("Nuit", night)
	check(choose(settings, "balanced") and settings.named_shown().is_empty() and settings.preset_shown() == "balanced" and not json(settings.file_path("video")).has(Settings.NAMED_KEY), "a ready-made one chosen: mine is no longer")
	settings.choose_named("Nuit", night)
	check(choose(settings, "custom") and settings.values.grass_zones == 7.0 and settings.preset_shown() == "custom", "« Personnalisé » chosen: its settings are back")
	check(settings.choose_named("Pareille", Settings.preset_values("beauty")) and settings.named_shown() == "Pareille" and settings.preset_shown().is_empty() and settings.values.quality == "beauty", "one just like « Beauté »: mine is shown, and the game keeps what goes with « Beauté »")

# Le vrai code de la 0.1.3.11, avec les fichiers de cette version.
func _check_older() -> void:
	var output := []
	if OS.execute("git", ["-C", ProjectSettings.globalize_path("res://"), "show", "v0.1.3.11:scripts/menus/user_settings.gd"], output) != 0:
		print("  no v0.1.3.11 here: not checked")
		return
	var older := GDScript.new()
	older.source_code = output[0].replace("\r\n", "\n")
	if older.reload() != OK:
		check(false, "the code of 0.1.3.11")
		return
	var night := quality({"view_distance": 21.0})
	for name: String in ["ouvert", "autre réglage", "réglage de qualité", "préréglage"]:
		var path := folder.path_join("ancienne-%s.json" % name)
		var settings := Settings.new(path)
		change(settings, {"view_distance": 9.0, "shadows": "off"})
		var mine := quality_of(settings)
		settings.choose_named("Été/Nuit", night)
		var before: RefCounted = older.new(path)
		check(Settings._quality_part(before.values) == night and before.values.quality == "custom", name + ": 0.1.3.11 reads the same settings")
		match name:
			"ouvert":
				before.save_values()
			"autre réglage":
				change(before, {"music_volume": 5.0})
				change(before, {"fov": 80.0})
			"réglage de qualité":
				change(before, {"far_extra": 1.0})
			"préréglage":
				choose(before, "performance")
		settings = Settings.new(path)
		match name:
			"ouvert", "autre réglage":
				check(settings.named_shown() == "Été/Nuit" and quality_of(settings) == night and settings.custom_quality == mine, name + ": back here, the quality is still chosen, and « Personnalisé » is mine again")
				settings.save_values()
				check(Settings.new(path).custom_quality == mine and Settings.new(path).named_shown() == "Été/Nuit", name + ": and stays so")
			"réglage de qualité":
				check(settings.named_shown().is_empty() and settings.values.far_extra == 1.0 and settings.preset_shown() == "custom" and settings.custom_quality == quality_of(settings), name + ": « Personnalisé », as that version did")
			"préréglage":
				check(settings.named_shown().is_empty() and settings.preset_shown() == "performance" and settings.custom_quality == mine, name + ": that one, and « Personnalisé » is mine")

func _check_light() -> void:
	var path := folder.path_join("legers.json")
	var night := quality({"view_distance": 21.0})
	Settings.new(path).choose_named("Nuit", night)
	Settings.light = true
	var light := Settings.new(path)
	check(light.is_light() and light.named_shown().is_empty() and light.preset_shown() == "ultra" and light.quality_seen() == Settings.preset_values("ultra") and light.quality_now() == night, "after a crash: light settings are shown, mine are kept")
	change(light, {"music_volume": 5.0})
	Settings.light = false
	check(Settings.new(path).named_shown() == "Nuit" and quality_of(Settings.new(path)) == night, "the next time: my quality again")
	Settings.light = true
	light = Settings.new(path)
	check(light.choose_named("Nuit", night) and not light.is_light() and light.named_shown() == "Nuit" and quality_of(light) == night, "chosen by hand in light settings: really chosen")
	Settings.light = false

func _check_instances() -> void:
	var from := ProjectSettings.globalize_path(folder.path_join("principal/parametres"))
	var to := ProjectSettings.globalize_path(folder.path_join("instance/parametres"))
	put(from.path_join("video.json"), JSON.stringify({"view_distance": 9.0}))
	var all := Qualities.new(from.path_join(SettingsFiles.QUALITIES))
	all.create("", "Nuit", quality())
	all.make_folder("", "Vide")
	all.make_folder("", "Été")
	all.create("Été", "Midi", quality({"shadows": "off"}))
	check(SettingsFiles.copy(from, to, true) != null and FileAccess.file_exists(to.path_join("video/affichage-et-qualite.json")), "settings copied to an instance")
	var there := Qualities.new(to.path_join(SettingsFiles.QUALITIES))
	check(paths(there) == ["Été/Midi", "Nuit"] and there.folders == ["Été", "Vide"] and there.find("Été/Midi").values.shadows == "off" and paths(all).size() == 2, "the qualities follow, in their folders, and stay here too")
	there.save_into("Nuit", quality({"view_distance": 3.0}))
	check(SettingsFiles.copy(from, to, true) != null and paths(there).size() == 2 and there.find("Nuit").values.view_distance == 3.0, "copied again: the one already there is not replaced")
	for tidy: bool in [false, true]:
		check(SettingsFiles.arrange(to, tidy) and paths(there).size() == 2 and there.folders.size() == 2 and FileAccess.file_exists(to.path_join("video/affichage-et-qualite.json" if tidy else "video.json")), "an instance going to an older version, then back: they do not move")

func hold(list: Array) -> bool:
	var sign := ProjectSettings.globalize_path(folder.path_join("tenus.txt"))
	if FileAccess.file_exists(sign) and Essais.dedans(sign, folder):
		DirAccess.remove_absolute(sign)
	var names := ",".join(list.map(func(path: String) -> String: return "'%s'" % ProjectSettings.globalize_path(path).replace("'", "''")))
	holder = OS.create_process("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", "$held = @(%s) | ForEach-Object { [IO.File]::Open($_, 'Open', 'Read', 'None') }; Set-Content -LiteralPath '%s' -Value 'ok'; Start-Sleep -Seconds 60" % [names, sign.replace("'", "''")]])
	var start := Time.get_ticks_msec()
	while not FileAccess.file_exists(sign) and Time.get_ticks_msec() - start < 20000:
		OS.delay_msec(20)
	return list.all(func(path: String) -> bool: return FileAccess.open(path, FileAccess.READ) == null)

# Un autre programme (un antivirus) tient des fichiers : ni abîmés, ni mis de côté, ni remplacés.
func _check_held() -> void:
	var from := ProjectSettings.globalize_path(folder.path_join("tenue/parametres"))
	var to := ProjectSettings.globalize_path(folder.path_join("tenue-instance/parametres"))
	var all := Qualities.new(from.path_join(SettingsFiles.QUALITIES))
	all.create("", "Tenue", quality())
	all.create("", "Libre", quality())
	all.make_folder("", "Été")
	var before := FileAccess.get_file_as_string(all.file_of("Tenue"))
	if not hold([all.file_of("Tenue")]):
		check(false, "the file is held")
		OS.kill(holder)
		return
	check(paths(all) == ["Libre", "Tenue"] and all.find("Tenue").held and all.aside.is_empty(), "held: still in the list, not set aside")
	check(all.load_one("Tenue").is_empty() and all.last_error == Qualities.HELD, "chosen: said, nothing changes")
	check(not all.save_into("Tenue", quality({"shadows": "off"})) and all.last_error == Qualities.HELD, "saved into: refused, and said")
	check(all.rename("Tenue", "Autre").is_empty() and all.last_error == Qualities.HELD and all.move("Tenue", "Été").is_empty() and not all.remove("Tenue") and all.last_error == Qualities.HELD, "renamed, put away, deleted: refused, and said")
	check(all.create("", "tenue", quality()).is_empty() and all.last_error == Qualities.TAKEN, "its name stays taken")
	check(SettingsFiles.copy(from, to, true) == null, "copied to an instance: asked again later, never forgotten")
	OS.kill(holder)
	OS.delay_msec(400)
	check(FileAccess.get_file_as_string(all.file_of("Tenue")) == before and paths(all) == ["Libre", "Tenue"] and all.find("Tenue").values == quality(), "let go: exactly as it was")
	check(SettingsFiles.copy(from, to, true) != null and paths(Qualities.new(to.path_join(SettingsFiles.QUALITIES))).size() == 2, "and copied this time, both")

# Accents et majuscules sans effet, les nombres dans l'ordre.
func _check_order() -> void:
	var wanted := ["Abri 2", "abri 10", "Ecran", "Été", "été 2", "Étude", "Forêt", "Œuvre", "Orage", "Vacances", "Vacances/Train", "Vacances 2", "Zoo"]
	var mixed: Array = wanted.duplicate()
	mixed.reverse()
	mixed.sort_custom(Qualities.before)
	check(mixed == wanted, "« Été » is at E, 2 before 10, a folder before what it holds: " + str(mixed))
	check(Qualities.before("E\u0301te\u0301", "Fin") and Qualities.before("Ete", "Été") and not Qualities.before("Été", "Ete") and not Qualities.before("Été", "Été"), "an accent written apart, and always the same order")
	var all := Qualities.new(folder.path_join("ordre/parametres/video/qualites"))
	for name: String in ["Zoo", "Nuit 10", "Été", "nuit 2"]:
		all.create("", name, quality())
	all.read_all()
	check(paths(all) == ["Été", "nuit 2", "Nuit 10", "Zoo"], "and so is the list")

# En très grand texte, ce qui s'ouvre se voit en entier sans descendre soi-même.
func _check_in_sight(app: Control) -> void:
	var size: float = app.settings.values.text_px
	app.settings.values.text_px = 27.0
	app.apply_layout()
	for i in 6:
		app.qualities.create("", "Longue liste %d" % i, app.settings.quality_now())
	app.qualities.read_all()
	app.take_quality("Longue liste 5")
	for what: String in ["nouvelle", "renommer", "supprimer"]:
		app.settings_scroll.scroll_vertical = 0
		app._ask_quality(what)
		for i in 5:
			await process_frame
		var there: Rect2 = (app.quality_question if what == "supprimer" else app.quality_field).get_global_rect()
		check(app.settings_scroll.get_global_rect().grow(1.0).encloses(there), "very large text, « %s »: in sight %s" % [what, there])
	app._stop_quality()
	for i in 6:
		app.qualities.remove("Longue liste %d" % i)
	app.settings.values.text_px = size
	app.apply_layout()
	app.qualities.read_all()
	app._show_qualities()

func _check_page() -> void:
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = Settings.new(folder.path_join("page.json"))
	app.catalog = load("res://scripts/world/world_catalog.gd").new(folder.path_join("mondes.json"))
	app._world_asked = true
	root.add_child(app)
	current_scene = app
	await process_frame
	app.show_page("settings")
	app.show_settings_section("video")
	app.show_settings_page("Qualité")
	await process_frame
	var tools: Dictionary = app.quality_tools
	check(app.quality_buttons.is_empty() and tools.renommer.disabled and tools.ranger.disabled and tools.supprimer.disabled and not tools.nouvelle.disabled and not app.quality_question.visible and not app.quality_save_row.visible, "none yet: only « Nouvelle » and « Nouveau dossier »")
	app._choose("shadows", "far")
	tools.nouvelle.pressed.emit()
	check(app.quality_field != null and app.quality_field.text == "Ma qualité" and app.quality_field.has_focus(), "« Nouvelle »: a name to write, one ready")
	app.leave_settings()
	check(app.page == "settings" and app.settings_entered == "video" and app.quality_field == null and app.qualities.list.is_empty(), "Escape: only the name is forgotten")
	tools.nouvelle.pressed.emit()
	app.quality_field.text = "Nuit"
	app.quality_field.text_submitted.emit("Nuit")
	check(app.settings.named_shown() == "Nuit" and app.quality_buttons["q:Nuit"].button_pressed and app.quality_buttons["q:Nuit"].get_parent() == app.choice_buttons.quality.balanced.get_parent(), "made: chosen, in the same list as « Équilibré »")
	check(app.choice_buttons.quality.values().all(func(button: Button) -> bool: return not button.button_pressed) and not app.quality_modified(), "and only that one")
	var file: String = app.qualities.file_of("Nuit")
	var before := FileAccess.get_file_as_string(file)
	app._choose("shadows", "off")
	check(app.quality_modified() and app.quality_save_row.is_visible_in_tree() and app.quality_save_button.text == "Enregistrer dans « Nuit »" and app.quality_buttons["q:Nuit"].text.contains("modifiée"), "a setting changed: « modifiée », and a button to save it")
	check(FileAccess.get_file_as_string(file) == before, "never saved by itself")
	app.quality_buttons["q:Nuit"].pressed.emit()
	check(app.settings.values.shadows == "far" and app.choice_buttons.shadows.far.button_pressed and not app.quality_modified() and app.settings.custom_quality.shadows == "off", "a click on it: as saved again, my change is in « Personnalisé »")
	app.setting_sliders.view_distance.value = 13.0
	app.quality_save_button.pressed.emit()
	check(json(file).reglages.view_distance == 13.0 and not app.quality_modified() and not app.quality_save_row.visible, "saved with the button")
	app._choose("quality", "performance")
	check(app.choice_buttons.quality.performance.button_pressed and not app.quality_buttons["q:Nuit"].button_pressed and tools.supprimer.disabled, "« Performance »: mine is no longer chosen")
	app.quality_buttons["q:Nuit"].pressed.emit()
	check(app.settings.values.view_distance == 13.0 and app.setting_fields.view_distance.text == Settings.field_text("view_distance", 13.0), "mine again: the page shows its settings")
	# Ranger, sans dossier : en faire un d'abord.
	tools.ranger.pressed.emit()
	check(app.quality_doing == "dossier" and app.quality_field.text == "Dossier", "« Ranger » without any folder: make one")
	app.quality_field.text = "Portable"
	app.commit_quality_name()
	check(app.settings.named_shown() == "Portable/Nuit" and app.quality_folder == "Portable" and app.quality_buttons["q:Portable/Nuit"].button_pressed and not app.quality_modified() and FileAccess.file_exists(app.qualities.file_of("Portable/Nuit")), "put in it, still chosen")
	tools.renommer.pressed.emit()
	app.quality_field.text = "Nuit ?"
	app.commit_quality_name()
	check(app.settings.named_shown() == "Portable/Nuit _" and app.qualities.find("Portable/Nuit _").name == "Nuit ?" and app.quality_doing.is_empty(), "renamed, still chosen")
	app.quality_buttons["d:Portable"].pressed.emit()
	check(app.quality_held == "Portable" and app.quality_folder == "Portable", "a click on the open folder: selected")
	tools.renommer.pressed.emit()
	app.quality_field.text = "Bureau"
	app.commit_quality_name()
	check(app.settings.named_shown() == "Bureau/Nuit _" and app.quality_folder == "Bureau" and app.quality_held == "Bureau", "the folder renamed: what is chosen follows")
	app.quality_buttons["d:Bureau"].pressed.emit()
	check(app.quality_folder.is_empty() and app.quality_held == "Bureau" and app.quality_save_row.is_visible_in_tree() and not app.quality_save_button.visible, "closed: which one is chosen is still said")
	app.quality_buttons["d:Bureau"].pressed.emit()
	tools.supprimer.pressed.emit()
	check(app.quality_question.visible and app.quality_question.get_child(0).text.contains("Aucune qualité n'est supprimée"), "deleting the folder: asked first")
	app.leave_settings()
	check(not app.quality_question.visible and app.qualities.folders == ["Bureau"], "Escape: nothing deleted")
	tools.supprimer.pressed.emit()
	app.delete_quality()
	check(app.qualities.folders.is_empty() and app.settings.named_shown() == "Nuit _" and app.quality_buttons["q:Nuit _"].button_pressed, "deleted: the quality went up, still chosen")
	# Une copie à la main, vue en revenant dans la page.
	put(app.qualities.root.path_join("De Paul.json"), FileAccess.get_file_as_string(app.qualities.file_of("Nuit _")))
	app.show_settings_page("Distances")
	app.show_settings_page("Qualité")
	check(app.quality_buttons.has("q:De Paul"), "copied by hand: there without starting again")
	put(app.qualities.root.path_join("Ratée.json"), "{ raté")
	app.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	check(app.settings_message.text.contains("Ratée") and not app.quality_buttons.has("q:Ratée"), "back from the explorer: read again, the damaged one is said")
	var now: Dictionary = app.settings.quality_now()
	tools.supprimer.pressed.emit()
	check(app.quality_question.get_child(0).text == "Supprimer « Nuit ? » ?\n" + Qualities.FOR_GOOD, "deleting a quality: asked, and what it means")
	app.quality_question.get_child(1).get_child(0).pressed.emit()
	check(not app.quality_buttons.has("q:Nuit _") and app.settings.named_shown().is_empty() and app.settings.quality_now() == now and app.settings.custom_quality == now and app.choice_buttons.quality.custom.button_pressed, "deleted: my settings do not move; they are the last ones set by hand, so « Personnalisé »")
	app.quality_buttons["q:De Paul"].pressed.emit()
	app._choose("quality", "performance")
	app._choose("quality", "custom")
	check(app.settings.quality_now() == now, "and still there after others")
	await _check_in_sight(app)
	app.show_all_settings("video")
	check(app.quality_buttons.has("q:De Paul") and app.quality_flow.is_visible_in_tree(), "« Tout voir » shows them too")
	app.reset_category("Qualité")
	check(app.settings.preset_shown() == Settings.choice_default("quality") and app.quality_buttons.has("q:De Paul"), "↻: the default quality, mine stay in the list")
	app.queue_free()
	await process_frame
