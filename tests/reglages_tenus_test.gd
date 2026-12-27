extends SceneTree
# 0.1.3.10 (#484) : un fichier de réglages qu'un autre programme tient un instant (antivirus, sauvegarde) n'est jamais pris pour un fichier vide, ni récrit sans
# avoir été relu. Tenu pour de vrai, sans partage, par PowerShell : Windows seulement. Et les réglages légers (#313) : pour une partie, jamais enregistrés.
const Settings = preload("res://scripts/menus/user_settings.gd")
const Controls = preload("res://scripts/menus/controls.gd")
const Essais = preload("res://tools/essais.gd")
const SettingsFiles = preload("res://scripts/menus/settings_files.gd")
const Brush = preload("res://scripts/player/brush.gd")
const BrushFiles = preload("res://scripts/player/brush_files.gd")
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

func text(path: String) -> String:
	return FileAccess.get_file_as_string(path)

func json(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(text(path))
	return data if data is Dictionary else {}

func put(path: String, words: String) -> void:
	if Essais.dedans(path, folder):
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(words)
		file.close()

# Un seul programme les tient tous, jusqu'à let_go.
func hold(paths: Array) -> bool:
	var sign := ProjectSettings.globalize_path(folder.path_join("tenus.txt"))
	if FileAccess.file_exists(sign) and Essais.dedans(sign, folder):
		DirAccess.remove_absolute(sign)
	var list := ",".join(paths.map(func(path: String) -> String: return "'%s'" % ProjectSettings.globalize_path(path).replace("'", "''")))
	holder = OS.create_process("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", "$held = @(%s) | ForEach-Object { [IO.File]::Open($_, 'Open', 'Read', 'None') }; Set-Content -LiteralPath '%s' 'oui'; Start-Sleep 60" % [list, sign.replace("'", "''")]])
	var start := Time.get_ticks_msec()
	while not FileAccess.file_exists(sign) and Time.get_ticks_msec() - start < 20000:
		OS.delay_msec(20)
	return paths.all(func(path: String) -> bool: return FileAccess.file_exists(path) and FileAccess.open(path, FileAccess.READ) == null)

func let_go() -> void:
	OS.kill(holder)
	holder = -1
	OS.delay_msec(400)

func all_paths(settings: RefCounted) -> Array:
	return Settings.FILES.keys().map(settings.file_path) + [settings.controls_path(), settings.menus_path()]

func texts_of(paths: Array) -> Array:
	return paths.map(text)

# Les réglages d'un joueur, et dans chaque fichier un réglage d'une version plus récente.
func player(name: String) -> RefCounted:
	var settings := Settings.new(folder.path_join(name + ".json"))
	settings.values.merge({"mouse_sensitivity": 150.0, "music_volume": 15.0, "fov": 90.0, "text_px": 17.0, "theme_mode": "light", "character": "fox", "jump_height": 3.0}, true)
	settings.values.merge(Settings.preset_values("beauty"), true)
	settings.values.quality = "beauty"
	settings.save_values()
	settings.set_control("jump", key(KEY_K))
	settings.set_control_option("crouch_mode", "toggle")
	settings.set_menu_folded(["un", "deux"])
	settings.set_sound_output("Casque")
	settings.set_quality_hint_done()
	for path: String in all_paths(settings):
		var data := json(path)
		data["plus_tard"] = "gardé"
		put(path, JSON.stringify(data, "\t"))
	return Settings.new(folder.path_join(name + ".json"))

func key(code: Key) -> Dictionary:
	return Controls.normalize({"options": [{"steps": [[{"key": code}]]}]})

# Ce que fait Paramètres : tous les réglages actuels, et ce que le joueur vient de changer.
func change(settings: RefCounted, changes: Dictionary) -> bool:
	return settings.apply_texts(settings.values.merged(changes, true))

func same_but(settings: RefCounted, before: RefCounted, changed: Array) -> bool:
	var other: Array = before.values.keys().filter(func(each: String) -> bool: return settings.values[each] != before.values[each])
	if other != changed:
		print("  changed: ", other)
	return other == changed

func _run() -> void:
	var trial := "reglages-tenus-%d" % OS.get_process_id()
	folder = Essais.dossier(trial)
	_check_free()
	_check_light()
	_check_cut_arranging()
	if OS.has_feature("windows"):
		_check_held()
		_check_one_held()
		_check_old_files()
		_check_brushes()
		_check_arranged()
		_check_not_arranged()
		await _check_game()
	else:
		print("SKIP: only Windows lets a program refuse that a file be read")
	Essais.effacer(trial)
	print("RESULT: %d held settings checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _check_held() -> void:
	var real := player("a")
	var paths := all_paths(real)
	var before := texts_of(paths)
	check(real.values.fov == 90.0 and real.controls.jump == key(KEY_K) and real.sound_output == "Casque" and before.all(func(words: String) -> bool: return words.contains("plus_tard")), "the player's settings, in six files")
	check(hold(paths), "held by another program: they cannot even be read")
	var settings := Settings.new(real.storage_path)
	var second := Settings.new(real.storage_path)
	change(settings, {"fov": 70.0})
	settings.set_control("crouch", key(KEY_L))
	let_go()
	check(texts_of(paths) == before, "still held: nothing is written over them")
	# Libres de nouveau : le premier enregistrement gardait les réglages de départ.
	check(second.save_values() and same_but(Settings.new(real.storage_path), real, []), "free again, saved: every setting is the player's")
	check(change(settings, {"fov": 75.0}), "one setting changed")
	var after := Settings.new(real.storage_path)
	check(same_but(after, real, ["fov"]) and after.values.fov == 75.0, "only this one has changed")
	check(settings.set_sound_output("Haut-parleurs") and settings.set_control_option("run_mode", Controls.OPTIONS.run_mode.options.keys()[-1]), "the sound and a choice of the controls")
	after = Settings.new(real.storage_path)
	check(after.controls == real.controls and after.control_options.crouch_mode == "toggle" and after.chosen_controls == real.chosen_controls, "the keys are the player's")
	check(after.menu_folded == ["un", "deux"] and after.quality_hint_done and after.sound_output == "Haut-parleurs", "the choices of the menus too")
	check(paths.all(func(path: String) -> bool: return json(path).get("plus_tard") == "gardé"), "what a newer version added is still there")

# Rien n'est tenu : aucune attente. Resté en .tmp, un fichier compte quand même ; abîmé, comme avant.
func _check_free() -> void:
	var real := player("libre")
	var best := 1000000
	for turn in range(5):
		var start := Time.get_ticks_usec()
		Settings.new(real.storage_path)
		best = mini(best, Time.get_ticks_usec() - start)
	print("  read in %.1f ms" % (best / 1000.0))
	check(best < 100000, "nothing is held: nothing waits")
	var video: String = real.file_path("video")
	DirAccess.rename_absolute(ProjectSettings.globalize_path(video), ProjectSettings.globalize_path(video + ".tmp"))
	var settings := Settings.new(real.storage_path)
	check(same_but(settings, real, []) and not FileAccess.file_exists(video), "only its .tmp is left: read there, and nothing moves")
	check(change(settings, {"fov": 80.0}) and same_but(Settings.new(real.storage_path), real, ["fov"]) and json(video).get("plus_tard") == "gardé" and not FileAccess.file_exists(video + ".tmp"), "then saved in its place")
	put(video, "{ abîmé")
	settings = Settings.new(real.storage_path)
	check(settings.values.fov == Settings.default_of("fov") and settings.values.mouse_sensitivity == 150.0 and not settings.load_notice.is_empty() and settings.save_values() and json(video).get("fov") == 60.0, "a damaged file: the defaults, as before")

func _check_light() -> void:
	check(not Settings.light, "light settings: only when asked")
	var real := player("leger")
	var paths := all_paths(real)
	var before := texts_of(paths)
	Settings.light = true
	var settings := Settings.new(real.storage_path)
	var ultra := Settings.preset_values("ultra")
	check(ultra.keys().all(func(each: String) -> bool: return settings.values[each] == ultra[each]) and settings.values.quality == "ultra" and settings.values.fov == 90.0, "the lightest quality, for this game")
	check(texts_of(paths) == before and settings.save_values(), "nothing is written by opening; then saved")
	Settings.light = false
	check(same_but(Settings.new(real.storage_path), real, []), "saved: the player's own quality")
	check(change(settings, {"fov": 70.0}) and same_but(Settings.new(real.storage_path), real, ["fov"]) and settings.values.quality == "ultra", "another setting changed: the same")
	check(change(settings, {"view_distance": 9.0}) and change(settings, {"view_distance": 5.0}), "the player sets one of them, then again")
	var after := Settings.new(real.storage_path)
	check(same_but(after, real, ["fov", "view_distance", "quality"]) and after.values.view_distance == 5.0 and after.values.quality == "custom", "this one is kept, the others are still the player's")
	check(change(settings, {"quality": "ultra", "quality_chosen": true}) and Settings.new(real.storage_path).values.quality == "ultra", "the player picks this quality: kept")
	# Déjà plus léger sur un point : sa valeur reste.
	real = player("tres-leger")
	real.values.merge({"view_distance": 3.0, "resolution_3d": 50.0, "grass_zones": 6.0}, true)
	real.save_values()
	real = Settings.new(real.storage_path)
	Settings.light = true
	settings = Settings.new(real.storage_path)
	Settings.light = false
	check(settings.values.view_distance == 3.0 and settings.values.resolution_3d == 50.0 and settings.values.grass_zones == 2.0 and settings.values.shadows == "off" and settings.values.quality == "ultra", "never heavier than the player's own values")
	check(change(settings, {"fov": 70.0}) and settings.values.quality == "ultra" and same_but(Settings.new(real.storage_path), real, ["fov"]), "and these are saved as they were")

# Seulement la vidéo : le reste s'enregistre, elle attend.
func _check_one_held() -> void:
	var real := player("b")
	var video: String = real.file_path("video")
	var words := text(video)
	check(hold([video, real.controls_path()]), "only the video settings and the keys are held")
	Settings.light = true
	var light := Settings.new(real.storage_path)
	Settings.light = false
	var settings := Settings.new(real.storage_path)
	var other := Settings.new(real.storage_path)
	check(settings.values.mouse_sensitivity == 150.0 and settings.load_notice == Settings.WAITING, "the others are read, and the player is told")
	check(change(settings, {"mouse_sensitivity": 120.0}) and json(settings.file_path("general")).mouse_sensitivity == 120.0, "another file is saved")
	check(not change(settings, {"fov": 75.0}) and settings.last_error == Settings.HELD, "this one is not, and it is said")
	check(not change(settings, {"quality": "balanced", "quality_chosen": true}), "nor a quality, even the one shown for now")
	check(not settings.set_keyboard("azerty") and settings.last_error == Settings.HELD and settings.set_control("jump", key(KEY_L)).is_empty() and settings.last_error == Settings.HELD, "nor the keys")
	settings.enter_world_attributes({"jump_height": 5.0}, true, false)
	check(not settings.catch_up(), "asked again: still held")
	let_go()
	check(text(video) == words, "nothing was written there")
	check(settings.catch_up() and settings.load_notice.is_empty() and settings.values.fov == 90.0 and settings.values.quality == "beauty" and settings.values.mouse_sensitivity == 120.0 and settings.controls == real.controls, "free: all the settings are back, with what has changed since")
	check(settings.values.jump_height == 5.0 and settings.global_attributes.jump_height == 3.0, "the open world keeps its own attributes")
	settings.leave_world_attributes()
	check(settings.save_values() and same_but(Settings.new(real.storage_path), real, ["mouse_sensitivity"]), "saved: nothing lost")
	other.values.show_coords = "off"
	check(other.save_values() and same_but(Settings.new(real.storage_path), real, ["show_coords"] if json(real.file_path("general")).mouse_sensitivity == 150.0 else ["mouse_sensitivity", "show_coords"]), "changed before it could be read: this change, and all the rest")
	check(light.catch_up() and light.values.quality == "ultra" and light.values.fov == 90.0 and light.save_values() and Settings.new(real.storage_path).values.quality == "beauty", "light settings, read late: the same rules")
	# Lu, puis tenu au moment d'enregistrer.
	settings = Settings.new(real.storage_path)
	words = text(video)
	check(hold([video]) and not change(settings, {"fov": 100.0}) and settings.last_error == Settings.HELD and settings.values.fov == 90.0, "held while saving: refused, and said")
	let_go()
	check(text(video) == words and change(settings, {"fov": 100.0}) and json(video).get("plus_tard") == "gardé", "nothing lost, then saved")

# L'ancien fichier unique, et ceux d'avant le dossier parametres/.
func _check_old_files() -> void:
	var old := folder.path_join("ancien.json")
	put(old, "{\"fov\": 95, \"mouse_sensitivity\": 140}")
	var from := folder.path_join("avant")
	var to := from.path_join(Settings.FOLDER)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(to))
	put(from.path_join("video.json"), "{\"fov\": 85}")
	check(hold([old, from.path_join("video.json")]), "older files, held")
	var settings := Settings.new(old)
	check(not change(settings, {"fov": 75.0}) and not FileAccess.file_exists(settings.file_path("video")), "the single file of before: nothing takes its place")
	check(Settings.copy_old_files(from, to).is_empty() and Settings._look(to.path_join("video.json")).has("held"), "not copied yet: held, not missing")
	let_go()
	check(change(settings, {"text_px": 15.0}) and settings.values.fov == 95.0 and settings.values.mouse_sensitivity == 140.0 and json(settings.file_path("video")).fov == 95.0, "free: its settings are kept")
	check(Settings._look(to.path_join("video.json")).get("data", {}).get("fov") == 85.0 and FileAccess.file_exists(to.path_join("video.json")), "copied then")

# Une instance change de version du jeu pendant que ses pinceaux sont tenus : le rangement est refusé, rien ne s'en va, et il se fait ensuite.
func _check_arranged() -> void:
	var place := folder.path_join("rangement/parametres")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(place))
	var old := place.path_join("pinceaux.json")
	put(old, JSON.stringify({"version": 1, "choisi": -1, "en_cours": {}, "dossiers": [], "pinceaux": [{"forme": "cube", "nom": "Mur"}]}))
	put(place.path_join("video.json"), "{\"fov\": 85}")
	var words := text(old)
	check(hold([old]) and not SettingsFiles.arrange(place, true), "brushes held while an instance is arranged: refused")
	let_go()
	check(text(old) == words and FileAccess.file_exists(place.path_join("video.json")), "nothing has left its place")
	check(SettingsFiles.arrange(place, true) and not FileAccess.file_exists(old) and BrushFiles.read(place.path_join(SettingsFiles.PLACES["pinceaux.json"]), {}).pinceaux.size() == 1, "free: arranged, with its brush")

# Les réglages d'une instance d'essai, rangés par thème.
class Inside extends Settings:
	func place(name: String) -> String:
		return SettingsFiles.path_in(storage_path.get_base_dir().path_join(FOLDER), name)
	func file_path(menu: String) -> String:
		return place(FILES[menu])
	func controls_path() -> String:
		return place(CONTROLS_FILE)
	func menus_path() -> String:
		return place(MENUS_FILE)

func brushes_text(names: Array) -> String:
	return JSON.stringify({"version": 1, "choisi": -1, "en_cours": {}, "dossiers": [], "pinceaux": names.map(func(name: String) -> Dictionary: return {"forme": Brush.BOX, "nom": name})})

func names_in(path: String) -> Array:
	return opened(path).saved.map(func(each: Dictionary) -> String: return each.nom)

# Le rangement par thème n'a pas pu se faire, et le jeu s'ouvre quand même : rien n'est pris pour absent, et chaque fichier se range dès qu'il est libre.
# Et la liste des pinceaux déjà pleine, relue après coup.
func _check_not_arranged() -> void:
	var top := folder.path_join("instance-tenue")
	var place := top.path_join("parametres")
	var full := folder.path_join("pleins/pinceaux.json")
	for each: String in [place, full.get_base_dir()]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(each))
	put(top.path_join("instance.json"), "{}")
	var old := {"video.json": "{\"fov\": 85}", "parametres-generaux.json": "{\"mouse_sensitivity\": 140}", "controles.json": text(player("touches").controls_path()), "menus.json": "{\"sortie_son\": \"Casque\"}", "pinceaux.json": brushes_text(["Mur"])}
	for name: String in old:
		put(place.path_join(name), old[name])
	put(full, brushes_text(range(Brush.BRUSHES_MAX).map(func(index: int) -> String: return "n%d" % index)))
	check(hold(old.keys().filter(func(name: String) -> bool: return name != "menus.json").map(func(name: String) -> String: return place.path_join(name)) + [full]) and not SettingsFiles.arrange(place, true), "an instance is not arranged yet: held")
	var tidy := SettingsFiles.path_in(place, "pinceaux.json")
	var settings := Inside.new(top.path_join("settings.json"))
	var brush := opened(tidy)
	check(settings.load_notice == Settings.WAITING and settings.sound_output == "Casque" and brush.unread, "the game opens: held, not missing; what is free is arranged and read")
	check(not change(settings, {"fov": 70.0}) and settings.set_control("crouch", key(KEY_L)).is_empty() and not brush.save() and not FileAccess.file_exists(tidy), "nothing is written in their place")
	var late := opened(full)
	late.set_keep(true)
	late.keep_as("Neuf")
	late.set_box(Vector3i(3, 2, 1))
	var said := []
	if late.has_signal("left_out"):
		late.connect("left_out", func(names: Array) -> void: said.append_array(names))
	let_go()
	check(change(settings, {"text_px": 15.0}) and settings.values.fov == 85.0 and settings.values.mouse_sensitivity == 140.0, "free: the settings are the player's")
	settings.catch_up()
	check(settings.controls.jump == key(KEY_K), "the keys too")
	check(brush.save() and names_in(tidy) == ["Mur"], "and the brushes")
	check(old.keys().all(func(name: String) -> bool: return FileAccess.file_exists(place.path_join(SettingsFiles.PLACES[name])) and not FileAccess.file_exists(place.path_join(name))), "each one is in its place, only once")
	var before := names_in(full)
	check(late.save() and late.saved.size() == Brush.BRUSHES_MAX and names_in(full) == before and before.size() == Brush.BRUSHES_MAX, "the list is full: none of its brushes goes away")
	var after := opened(full)
	check(after.chosen == -1 and after.current.nom == "Neuf" and after.sizes() == late.sizes() and not after.is_auto() and said == ["Neuf"], "the new one stays in hand, and it is said")

# Arrêté en route, puis refait : aucun pinceau en double, et l'original reste jusqu'au bout.
func _check_cut_arranging() -> void:
	var place := folder.path_join("coupe/parametres")
	var tidy := place.path_join(SettingsFiles.PLACES["pinceaux.json"])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(tidy))
	var old := place.path_join("pinceaux.json")
	var words := brushes_text(["A", "B"])
	put(old, words)
	var saved := tidy.get_base_dir().path_join(BrushFiles.SAVED)
	# Un dossier à la place de la liste : elle ne peut pas s'écrire.
	check(not SettingsFiles.arrange(place, true) and text(old) == words, "stopped halfway: the original stays")
	check(not DirAccess.dir_exists_absolute(saved) or DirAccess.get_files_at(saved).is_empty(), "what was made is taken away")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tidy))
	# Coupure de courant : un pinceau déjà fait est resté.
	var alone := folder.path_join("seul/parametres")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(alone))
	put(alone.path_join("pinceaux.json"), brushes_text(["A"]))
	check(SettingsFiles.arrange(alone, true), "arranged elsewhere")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(saved))
	put(saved.path_join("A.json"), text(alone.path_join("pinceaux").path_join(BrushFiles.SAVED).path_join("A.json")))
	check(SettingsFiles.arrange(place, true) and names_in(tidy) == ["A", "B"] and DirAccess.get_files_at(saved).size() == 2, "again: no brush twice")

func opened(path: String) -> RefCounted:
	var brush: RefCounted = Brush.new()
	brush.open(path)
	return brush

func everything(brush: RefCounted) -> Array:
	return [brush.saved, brush.folders, brush.chosen, brush.current]

# Les pinceaux, dans leurs deux rangements : tout dans un fichier (le jeu principal), un fichier par pinceau (une instance).
func _check_brushes() -> void:
	var paths := [folder.path_join("principal/pinceaux.json"), folder.path_join("instance/" + BrushFiles.TIDY)]
	var files := []
	var real := []
	for path: String in paths:
		var brush := opened(path)
		brush.toggle("frapper")
		brush.add_folder("Quoi ?")
		brush.add_folder("Vide")
		brush.keep_as("Grand")
		brush.set_box(Vector3i(4, 4, 2))
		brush.keep_as("Escalier: 1/2", "Quoi ?")
		check(brush.save(), "brushes kept: " + path.get_file())
		real.append(everything(opened(path)))
		files.append(path)
	var saved := folder.path_join("instance").path_join(BrushFiles.SAVED)
	files.append_array([saved.path_join("Grand.json"), saved.path_join("Quoi _/Escalier_ 1_2.json")])
	var words := texts_of(files)
	var ready := paths.map(opened)
	# D'abord un seul pinceau tenu, puis tout.
	check(hold([files[3]]), "one brush is held")
	var one := opened(paths[1])
	check(not one.save() and text(paths[1]) == words[1], "nothing is written: it would lose its place and its name")
	let_go()
	check(one.save() and everything(opened(paths[1])) == real[1], "free: nothing lost")
	words = texts_of(files)
	check(hold(files), "all the brushes are held")
	var late := paths.map(opened)
	var busy := paths.map(opened)
	for brush: RefCounted in busy:
		brush.toggle("poser" if Brush.ACTIONS.has("poser") else "objets")
		brush.add_folder("QUOI ?")
		brush.keep_as("Neuf", "QUOI ?")
	for brush: RefCounted in ready:
		brush.rename(0, "Large")
	check((late + busy + ready).all(func(brush: RefCounted) -> bool: return not brush.save()), "held: nothing can be saved")
	let_go()
	check(texts_of(files) == words and not FileAccess.file_exists(saved.path_join("Large.json")), "and nothing has changed")
	for index in range(2):
		var name: String = paths[index].get_file()
		check(late[index].save() and everything(opened(paths[index])) == real[index], "free: every brush, folder and choice is there: " + name)
		check(busy[index].save(), "saved with what was made since: " + name)
		var after := opened(paths[index])
		check(after.saved.map(func(each: Dictionary) -> Array: return [each.nom, each.dossier]) == [["Grand", ""], ["Escalier: 1/2", "Quoi ?"], ["Neuf", "Quoi ?"]] and after.folders == ["Quoi ?", "Vide"] and after.chosen == 2 and after.current.nom == "Neuf", "the new one comes after the others: " + name)

# Le jeu lui-même : il les relit tout seul, et les applique. Un monde développeur d'avant la 0.0.8.101 attend les attributs du joueur.
func _check_game() -> void:
	var real := player("jeu")
	var brush := opened(real.brushes_path())
	brush.keep_as("Grand")
	brush.save()
	var catalog: RefCounted = load("res://scripts/world/world_catalog.gd").new(folder.path_join("mondes.json"))
	var id: String = catalog.create_world("Ancien", "8", catalog.MODE_DEVELOPER).id
	catalog.find_world(id).erase("attributes")
	check(hold(all_paths(real) + [real.brushes_path()]), "the game starts while everything is held")
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = Settings.new(real.storage_path)
	app.catalog = catalog
	app._world_asked = true
	root.add_child(app)
	current_scene = app
	await process_frame
	app.open_world(id)
	await process_frame
	app._store_world_attributes()
	check(not catalog.find_world(id).has("attributes") and app.active_world.player.gestures.unread, "the world does not keep the starting attributes")
	var start := Time.get_ticks_msec()
	app._reread_held()
	print("  asked again in %d ms" % (Time.get_ticks_msec() - start))
	check(Time.get_ticks_msec() - start < 100 and app.settings.load_notice == Settings.WAITING and not app._held_timer.is_stopped(), "still held: no waiting in the game, asked again later")
	let_go()
	start = Time.get_ticks_msec()
	while app.settings.load_notice == Settings.WAITING and Time.get_ticks_msec() - start < 10000:
		await process_frame
	check(app.settings.values.fov == 90.0 and app.active_world.player.camera.fov == 90.0 and app.setting_fields.fov.text.to_float() == 90.0 and app.layout_values.text_px == 17.0, "free: the game takes them by itself")
	check(InputMap.action_get_events("jump").any(func(event: InputEvent) -> bool: return event is InputEventKey and event.physical_keycode == KEY_K), "the keys too")
	check(is_equal_approx(app.settings.values.jump_height, 3.0) and is_equal_approx(catalog.find_world(id).get("attributes", {}).get("jump_height", 0.0), 3.0), "the world has the player's attributes")
	check(app.active_world.player.gestures.saved.size() == 1 and app._held_timer.is_stopped(), "the brushes are back; nothing runs any more")
	app.return_to_worlds()
	root.remove_child(app)
	app.queue_free()
	await process_frame
	check(same_but(Settings.new(real.storage_path), real, []), "and nothing is lost")
