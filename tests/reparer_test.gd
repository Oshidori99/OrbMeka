extends SceneTree
# 0.1.3.6 (#450) : « Réparer » : chaque panne est faite exprès dans un dossier d'essai, puis :
# - regardée : aucun fichier ne change, pas même sa date ;
# - réparée : tous les fichiers de tous les mondes sont comparés avec ceux d'avant la panne, et ce qui a été récrit est dans les copies ;
# - regardée encore : plus rien à réparer ; puis relue par le vrai code du jeu : chaque monde a son nom et sa graine.
# Les pannes prévues (plan) qui ne se touchent pas sont faites ensemble, à la fin. « tout » : une par une, et de toutes les façons (une demi-heure) ; une partie seulement :
# … --script res://tests/reparer_test.gd -- tout _lists _bases
# En quatre programmes, pour aller plus vite : ici, les listes et les fiches ; reparer_fichiers_test.gd, reparer_reprises_test.gd et reparer_surete_test.gd ont
# chacun leur part (_parts), écrite ici aussi.
const Essais = preload("res://tools/essais.gd")
const Repair = preload("res://scripts/launcher/repair.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Layout = preload("res://scripts/world/world_layout.gd")
const Shelves = preload("res://scripts/world/world_shelves.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Store = preload("res://scripts/world/world_store.gd")
const Copies = preload("res://scripts/world/world_copies.gd")
const Metadata = preload("res://scripts/world/world_metadata.gd")
const Zones = preload("res://scripts/terrain/world_zones.gd")
const Page = preload("res://scripts/launcher/repair_page.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")

# Comment un fichier se casse (_break). « tmp » : programme tué pendant le remplacement, il ne reste que celui d'à côté ; « cut tmp » : pareil, mais coupé ;
# « … + tmp » : abîmé, un bon à côté ; « good + … » : bon, avec un reste à côté, ou des zéros après la fin.
const HOWS := ["half", "zeros", "tmp", "zeros + tmp", "good + cut tmp"]
const MORE_HOWS := ["empty", "tail", "dirt", "half + tmp", "good + tmp", "good + zeros"]
const STATS := "statistiques.json"
const PARTS := ["joueur.json", "objets.json", STATS, "animaux.bin", "zones/zone_0_0_0.bin", "eau/lacs.json", "eau/cases.json"]
const MYSELF := "res://tests/reparer_test.gd"

var checks := 0
var failures := 0
var trial := ""
var trial_name := "reparer-test-%d" % OS.get_process_id()
var base := ""
var common := ""
# Les instances d'essai : avant la 0.1.3.4 ; vrais dossiers ; vrais dossiers revenus à une version plus ancienne.
var old := ""
var tidy := ""
var stay := ""
var letters := {}
# L'état sans panne : {adresse: contenu}, et ce que le jeu y lit.
var healthy := {}
var known := {}
var ids := {}
var one_by_one := false
# Tous les fichiers au dernier regard (_look).
var seen := {}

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
	var wanted := Array(OS.get_cmdline_user_args())
	if not wanted.is_empty() and wanted[0] in ["_child", "_refused"]:
		call(wanted[0], wanted[1])
		return
	one_by_one = "tout" in wanted
	wanted.erase("tout")
	# Sans project.godot, le jeu n'a pas de version : aucune instance ne se crée, et leurs adresses sont vides.
	if not Launcher.valid_version(Launcher.current_version()):
		_give_up("the game has no version")
		return
	var real := OS.get_environment("APPDATA")
	var real_root := Launcher.root
	trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
	_point_at(trial)
	_build()
	if not refusals.is_empty():
		return
	var parts := _parts()
	if not wanted.is_empty():
		parts = (_every_part().filter(func(part: Callable) -> bool: return not part in parts) + parts).filter(func(part: Callable) -> bool: return part.get_method() in wanted)
		check(not parts.is_empty(), "there is something to try: %s" % [wanted])
	for part: Callable in parts + [_run_plans]:
		var start := Time.get_ticks_msec()
		print("--- ", part.get_method())
		_reset()
		await part.call()
		if one_by_one:
			_reset()
			_run_plans()
		print("    %d ms" % (Time.get_ticks_msec() - start))
	Repair.running = Callable()
	Repair.young = 5.0
	Instances.common = ""
	OS.set_environment("APPDATA", real)
	Launcher.root = real_root
	Essais.effacer(trial_name)
	check(not DirAccess.dir_exists_absolute(trial), "nothing is left behind")
	print("RESULT: %d repair checks, %d failures" % [checks, failures])
	quit(mini(failures, 100))

# Celles qui prévoient des pannes (plan) en dernier : faites toutes ensemble à la fin (_run_plans), sauf celles de _short_paths et de _together.
func _parts() -> Array:
	return [_protected, _healthy, _salvage, _by_itself, _lists, _lines, _bases, _notes]

func _every_part() -> Array:
	return [_protected, _healthy, _salvage, _restores_there, _by_itself, _deep, _short_paths, _family, _recent, _odd_places, _held, _not_touched, _never_said, _only_kept, _busy, _newest, _alone, _together, _stops,
		_killed, _no_room, _speed, _page, _on_the_web, _behind_a_link, _rivals, _hidden, _lists, _lines, _bases, _no_guess, _world_files, _restores, _played_since, _returns, _small_files, _folders, _plans, _notes]

# place : le dossier d'essai ; versions : là où sont les instances.
func _point_at(place: String, inside := "a/Godot/app_userdata", versions := Instances.FOLDER) -> void:
	trial = place
	base = place.path_join(inside)
	common = base.path_join("OrbMeka")
	if not _in_trial(common):
		return
	Instances.common = common
	Instances.root = base.path_join(versions)
	Launcher.root = common.path_join("launcher")
	Launcher.sources = Instances.sources
	OS.set_environment("APPDATA", place.path_join("a").replace("/", "\\"))
	_make(Launcher.root)
	_make(Instances.root)
	_calm()

# --- La protection ---

# Pour le moteur, une adresse vide ou incomplète part du dossier courant, la racine du projet : le 26.12, cet essai y a effacé onze fichiers. Tout ce qui écrit,
# vide, efface, copie ou renomme ici passe donc par _in_trial, et rien d'autre (_protected le vérifie). Hors du dossier d'essai, rien n'est touché et le programme
# s'arrête aussitôt, en échec : GDScript n'a pas d'exception, et la suite partirait d'une adresse fausse.
var refusals := []
# Faux : seulement noté (_protected).
var stops_here := true

func _in_trial(path: String) -> bool:
	if Essais.dedans(path, trial):
		return true
	_give_up("« %s » is outside the trial folder: not touched" % path)
	return false

func _give_up(why: String) -> void:
	refusals.append(why)
	if stops_here:
		push_error("FAIL: " + why)
		Essais.effacer(trial_name)
		OS.kill(OS.get_process_id())

func _make(path: String) -> void:
	if _in_trial(path):
		DirAccess.make_dir_recursive_absolute(path)

func _erase(path: String) -> void:
	if _in_trial(path):
		DirAccess.remove_absolute(path)

func _copy(from: String, to: String) -> void:
	if _in_trial(from) and _in_trial(to):
		DirAccess.copy_absolute(from, to)

func _rename(from: String, to: String) -> void:
	if _in_trial(from) and _in_trial(to):
		DirAccess.rename_absolute(from, to)

# Rien d'autre n'est ouvert, et un fichier d'à côté compte tout de suite.
func _calm() -> void:
	Repair.young = -1.0
	Repair.running = func() -> Dictionary: return {}
	Repair.free_space = Callable()
	Repair.stop_before = Callable()

# --- Des données comme celles d'un joueur, faites par le vrai code du jeu ---

func _build() -> void:
	_fill_data("", common.path_join("worlds.json"), "P")
	old = Instances.create("", "Vieille", "0.1.2.6")
	tidy = Instances.create("", "Dossiers", Launcher.current_version())
	stay = Instances.create("", "Retour", Launcher.current_version())
	if not [old, tidy, stay].all(_in_trial):
		return
	_fill_data(old, Instances.index_of(old), "V")
	_fill_data(tidy, Instances.index_of(tidy), "D")
	_fill_data(stay, Instances.index_of(stay), "R")
	Instances.create(Instances.create_folder("", "Souvenirs"), "Neuve", Launcher.current_version())
	# Une protection et une exception ; puis l'une des deux revient à une version plus ancienne.
	for path: String in [tidy, stay]:
		var data := Instances.data_of(path, true)
		check(Folders.set_property(data, "En famille", {Folders.GUARD: true}) and Folders.set_property(data, "En famille/Été", {Folders.EXCEPT: "En famille", Folders.GUARD: false}), "a protected folder, with an exception")
	check(Instances.arrange_worlds(stay, "0.1.3.3") and Instances._note(stay, {"version": "0.1.3.3"}), "an instance goes back to an older version")
	check(not Instances.make_default().is_empty(), "« Mon jeu » is ready")
	Launcher.note_played("0.1.3.5")
	letters = {"": "P", old: "V", tidy: "D", stay: "R"}
	healthy = _files()
	known = _read_all()
	_reset()

# Six mondes : à la racine, dans des sous-dossiers, dans les autres listes, avec des copies de sécurité ; et un monde supprimé dont les copies restent.
func _fill_data(path: String, index: String, letter: String) -> void:
	if not _in_trial(index):
		return
	var catalog: RefCounted = Shelves.open(index)
	var shelves: RefCounted = Shelves.of(catalog)
	var made := {}
	for name: String in ["Un", "Deux", "Trois", "Quatre", "Cinq", "Six", "Parti"]:
		var number := made.size() + letter.unicode_at(0) * 10
		var world: Dictionary = catalog.create_world("%s %s" % [letter, name], str(number))
		made[name] = world.id
		_fill_world(catalog.world_folder(world.id), number, name in ["Un", "Quatre", "Six"])
	ids[path] = made
	if catalog.get("places") is Dictionary:
		catalog.create_folder("", "En famille")
		catalog.create_folder("En famille", "Été")
		catalog.put(made["Deux"], "En famille")
		catalog.put(made["Trois"], "En famille/Été")
	else:
		shelves.create_folder("default", "En famille")
		shelves.put_in_folder(made["Deux"], "En famille")
		shelves.move_world(made["Quatre"], "secure")
		shelves.move_world(made["Cinq"], "versions")
	for name: String in ["Un", "Quatre", "Parti"]:
		var at := Copies.find(index, made[name])
		check(not Copies.make(at.folder, at.item, "essai").is_empty(), "%s %s has a safety copy" % [letter, name])
	catalog = Shelves.open(index)
	check(catalog.delete_world(made["Parti"], true), "%s Parti is deleted, its copies stay" % letter)
	for file: String in Instances.SettingsFiles.PLACES:
		_write(_settings_file(path, index.get_base_dir(), file), JSON.stringify({"a_premier": 1, "b_deux": [1, 2, 3], "c_trois": {"x": 1}, "version": 6}, "\t"))
	_write(index.get_base_dir().path_join("launcher/bibliotheque.json"), JSON.stringify({"dossiers": ["Vieux"], "enregistrees": {"0.1.2.6": "Vieux"}, "jouees": ["0.1.2.6"]}, "\t"))

func _settings_file(path: String, data: String, file: String) -> String:
	var by_theme: bool = not path.is_empty() and Instances.SettingsFiles.knows(Instances.version_of(path))
	return data.path_join("parametres").path_join(Instances.SettingsFiles.PLACES[file] if by_theme else file)

# whole : avec tous les fichiers qu'un monde peut avoir.
func _fill_world(folder: String, number: int, whole: bool) -> void:
	if not _in_trial(folder):
		return
	Store.write_json(folder.path_join("joueur.json"), {"position": [number, 2, 3], "regard_horizontal": 0.5, "regard_vertical": 0.25, "inventaire": [{"objet": "baton", "nombre": number}]})
	Metadata.write_stats(folder, {"version_creation": "0.1.2.%d" % (number % 7), "version_ouverture": "0.1.2.6", "ouvertures": number, "temps_de_jeu": number * 10.0})
	for zone: Vector3i in [Vector3i.ZERO, Vector3i(-1, 0, number)] if whole else [Vector3i.ZERO]:
		Zones.write_zone(folder.path_join("zones/zone_%d_%d_%d.bin" % [zone.x, zone.y, zone.z]), Zones.zone_data(zone, [[1, 2, 3, number]], [[0, 0, zone.x]]))
	if not whole:
		return
	Store.write_json(folder.path_join("objets.json"), {"format": 1, "rochers": [], "etiquettes": [], "rochers_mines": ["r%d" % number]})
	Store.write_json(folder.path_join("eau/lacs.json"), {"niveaux": {"1": number}})
	Store.write_json(folder.path_join("eau/cases.json"), {"cases": [[1, 2, number]]})
	var file := FileAccess.open_compressed(folder.path_join("animaux.bin"), FileAccess.WRITE, FileAccess.COMPRESSION_DEFLATE)
	file.store_var({"format": 1, "especes": {"lapin": {"familles": number}}, "temps": 12.5})
	file.close()

# --- Outils ---

func _write(path: String, text: String) -> void:
	_write_bytes(path, text.to_utf8_buffer())

func _write_bytes(path: String, bytes: PackedByteArray) -> void:
	if not _in_trial(path):
		return
	_make(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()

func _json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null

func _was(path: String) -> PackedByteArray:
	return healthy[path.trim_prefix(base + "/")]

# Le même fichier qu'avant la panne ?
func _is_back(path: String, label: String) -> void:
	check(FileAccess.file_exists(path) and FileAccess.get_file_as_bytes(path) == _was(path), label + ": exactly the same file as before")

# Tous les fichiers, sauf derrière un lien : {adresse: contenu} ; dates : {adresse: [contenu, date]}.
func _files(dates := false, folder := base, result := {}) -> Dictionary:
	var level: Array = [folder] if _in_trial(folder) else []
	var files := []
	while not level.is_empty():
		var inside := _each(level, _names)
		level = []
		for each: Array in inside:
			files += each[0]
			level += each[1]
		for path: String in level:
			result[path.trim_prefix(base + "/") + "/"] = [PackedByteArray(), 0] if dates else PackedByteArray()
	var read := _each(files, func(path: String) -> Variant: return [FileAccess.get_file_as_bytes(path), FileAccess.get_modified_time(path)] if dates else FileAccess.get_file_as_bytes(path))
	for index in range(files.size()):
		result[files[index].trim_prefix(base + "/")] = read[index]
	return result

# Sur plusieurs fils : tout est relu avant et après chaque panne.
func _each(list: Array, work: Callable) -> Array:
	var result := []
	result.resize(list.size())
	if not list.is_empty():
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(index: int) -> void: result[index] = work.call(list[index]), list.size(), -1, true))
	return result

# [ses fichiers, ses dossiers] ; un lien n'est pas suivi.
func _names(folder: String) -> Array:
	var result := [[], []]
	var dir := DirAccess.open(folder)
	if dir != null:
		dir.include_hidden = true
		dir.list_dir_begin()
		var name := dir.get_next()
		while not name.is_empty():
			if not dir.current_is_dir():
				result[0].append(folder.path_join(name))
			elif not dir.is_link(name):
				result[1].append(folder.path_join(name))
			name = dir.get_next()
	return result

# Tout redevient comme avant les pannes.
func _reset() -> void:
	var now := _files()
	var gone := now.keys().filter(func(path: String) -> bool: return not healthy.has(path))
	gone.sort()
	gone.reverse()
	for path: String in gone:
		_erase(base.path_join(path.trim_suffix("/")))
	for path: String in healthy:
		if path.ends_with("/") and not now.has(path):
			_make(base.path_join(path))
	for path: String in healthy:
		if not path.ends_with("/") and now.get(path) != healthy[path]:
			_write_bytes(base.path_join(path), healthy[path])
	for path: String in [old, tidy, stay]:
		Folders.forget_copies(Instances.data_of(path))
		Folders.forget_copies(Repair._data(path))
	_calm()

# Ce que le vrai code du jeu lit : {instance: {nom du monde: [graine, génération, identifiant]}}. Le catalogue répare en s'ouvrant : toujours à la fin d'un essai.
func _read_all() -> Dictionary:
	var result := {}
	for path: String in letters:
		Folders.forget_copies(Instances.data_of(path, true))
		var worlds := {}
		var catalog: RefCounted = Shelves.open(Instances.index_of(path) if not path.is_empty() else common.path_join("worlds.json"))
		var shelves: RefCounted = Shelves.of(catalog)
		var all: Array = [catalog] if catalog.get("places") is Dictionary else shelves.catalogs.values()
		for each: RefCounted in all:
			for item: Dictionary in each.worlds:
				worlds[item.name] = [item.seed, JSON.stringify(item.generation), item.id]
			each.set("siblings", [])
		result[path] = worlds
	return result

func _hows(more := []) -> Array:
	return HOWS + more + (MORE_HOWS if one_by_one else [])

# Des fichiers de la même sorte, cassés chacun à sa façon : [[passage, fichier, façon]…]. Chaque façon sert au moins une fois ; avec « tout », pour chaque fichier.
func _mix(files: Array, hows: Array) -> Array:
	var result := []
	for turn in range(hows.size() if one_by_one else ceili(float(hows.size()) / files.size())):
		for index in range(files.size()):
			result.append([turn, files[index], hows[(index + turn * (1 if one_by_one else files.size())) % hows.size()]])
	return result

func _is_fine(how: String) -> bool:
	return how.begins_with("good")

# Un bon fichier attend à côté : il revient exactement.
func _is_beside(how: String) -> bool:
	return how == "tmp" or (how.ends_with(" + tmp") and not _is_fine(how))

func _break(path: String, how: String) -> void:
	if how.contains("tmp"):
		_copy(path, path + ".tmp")
	if how in ["missing", "tmp", "cut tmp"]:
		_erase(path)
	if how.contains("cut tmp"):
		_break(path + ".tmp", "half")
	if how in ["missing", "tmp", "cut tmp", "good + tmp", "good + cut tmp"]:
		return
	var bytes := FileAccess.get_file_as_bytes(path)
	match how.get_slice(" ", 0):
		"empty": bytes.resize(0)
		"half": bytes.resize(bytes.size() / 2)
		"zeros": bytes.fill(0)
		# Une fin pleine de zéros, après le texte entier : le jeu la lit très bien.
		"good": bytes.resize(bytes.size() + 100)
		"tail":
			for index in range(bytes.size() * 2 / 3, bytes.size()):
				bytes[index] = 0
		"dirt":
			for index in range(bytes.size() / 2, mini(bytes.size() / 2 + 12, bytes.size())):
				bytes[index] = "\"]".unicode_at(index % 2)
	_write_bytes(path, bytes)

# Tout est lu avant d'écrire : la copie est parfois dans l'original (copies/.avant).
func _copy_folder(from: String, to: String) -> void:
	var files := _files(false, from)
	for path: String in files:
		var target := to + base.path_join(path).trim_prefix(from)
		if path.ends_with("/"):
			_make(target)
		else:
			_write_bytes(target, files[path])

func _delete_folder(path: String) -> void:
	if not _in_trial(path):
		return
	for name: String in Folders.names_in(path, true):
		_erase(path.path_join(name))
	for name: String in Folders.names_in(path):
		_delete_folder(path.path_join(name))
	_erase(path)

func _sorted(list: Array) -> Array:
	var result := list.duplicate()
	result.sort()
	return result

func _kinds(found: Array) -> Array:
	return _sorted(found.map(func(each: Dictionary) -> String: return ("" if each.can else "-") + each.id.get_slice("|", 1)))

func _told(found: Array) -> String:
	return " / ".join(found.map(func(each: Dictionary) -> String: return "[%s] %s → %s" % [each.where, each.words.replace("\n", " + "), each.why.replace("\n", " + ")]))

# Regarde : rien ne change, et ce sont ces problèmes-là (« - » : seulement dits).
func _look(label: String, wanted: Array) -> Array:
	var before := _files(true)
	seen = {}
	for path: String in before:
		seen[path] = before[path][0]
	var found := Repair.look()
	var now := _files(true)
	var moved := (before.keys() + now.keys()).filter(func(path: String) -> bool: return before.get(path) != now.get(path))
	check(moved.is_empty(), label + ": looking changes nothing" + ("" if moved.is_empty() else " — changed: " + ", ".join(moved)))
	var right := _kinds(found) == _sorted(wanted)
	check(right, "%s: %s%s" % [label, ", ".join(_sorted(wanted)) if not wanted.is_empty() else "nothing to say", "" if right else " — found: " + _told(found)])
	return found

# Ces pannes-là sont seulement dites : un clic ne change rien, nulle part.
func _only_said(label: String, wanted: Array) -> void:
	var found := _look(label, wanted)
	var before := _files(true)
	Repair.fix(found)
	var now := _files(true)
	var moved := (before.keys() + now.keys()).filter(func(path: String) -> bool: return before.get(path) != now.get(path))
	check(moved.is_empty(), label + ": nothing is touched" + ("" if moved.is_empty() else " — changed: " + ", ".join(moved)))
	_reset()

# Une panne prévue : "do" la fait, "wanted" : ce que look doit en dire ; "left" : ce qui reste dit une fois réparé ; "except" : les fichiers de mondes qui ne
# redeviennent pas exactement les mêmes (seulement dite, ils restent alors tels quels) ; "changed" : les mondes que le jeu ne relit pas pareil ; "then" : à vérifier
# une fois réparée. label commence par l'endroit qu'elle touche : son nom, ou la lettre de ses mondes.
var plans := []

func plan(group: String, label: String, wanted: Array, broken: Callable, more := {}) -> void:
	plans.append({"group": group, "label": label, "do": broken, "wanted": wanted, "left": [], "except": [], "changed": [], "then": Callable()}.merged(more, true))

# Celles d'un même groupe ne se touchent pas, celles de deux endroits non plus : chaque tour prend un groupe par endroit. Une par une avec « tout ».
func _run_plans() -> void:
	var trips := []
	for each: Dictionary in plans:
		var place := _place_in(each.label)
		var fits := trips.filter(func(trip: Dictionary) -> bool: return not place.is_empty() and not trip.places.has("") and trip.places.get(place, each.group) == each.group)
		if one_by_one or fits.is_empty():
			fits = [{"places": {}, "groups": [], "plans": []}]
			trips.append(fits[0])
		fits[0].places[place] = each.group
		fits[0].plans.append(each)
		if not each.group in fits[0].groups:
			fits[0].groups.append(each.group)
	for trip: Dictionary in trips:
		_trip("%s, %s" % [trip.groups[0], trip.plans[0].label] if one_by_one else " + ".join(trip.groups), trip.plans)
	plans = []

# "" : partout.
func _place_in(label: String) -> String:
	var first := label.get_slice(" ", 0).trim_suffix(",")
	for path: String in letters:
		if first in [letters[path], _short(path)]:
			return _short(path)
	return label

func _gather(together: Array, key: String) -> Array:
	return together.reduce(func(all: Array, each: Dictionary) -> Array: return all + each[key], [])

func _trip(label: String, together: Array) -> void:
	for each: Dictionary in together:
		each.do.call()
	var fixed := Repair.fix(_look(label, _gather(together, "wanted")))
	var missed := fixed.filter(func(each: Dictionary) -> bool: return not each.done)
	check(missed.is_empty(), label + ": repaired" + ("" if missed.is_empty() else " — left: " + _told(missed)))
	var now := _files()
	_check_kept(label, seen, now)
	_check_worlds(label, now, _gather(together, "except"))
	var said := _gather(together.filter(func(each: Dictionary) -> bool: return not each.wanted.is_empty() and each.wanted.all(func(kind: String) -> bool: return kind.begins_with("-"))), "except")
	var touched := (seen.keys() + now.keys()).filter(func(path: String) -> bool: return _is_world_file(path) and now.get(path) != seen.get(path) and said.any(func(part: String) -> bool: return path.contains(part)))
	check(touched.is_empty(), "%s: what is only said is not touched%s" % [label, "" if touched.is_empty() else " — changed: " + ", ".join(touched)])
	var left := _gather(together, "left")
	var again := Repair.look()
	var right := _kinds(again) == _sorted(left)
	check(right, "%s: looking again finds %s%s" % [label, ", ".join(_sorted(left)) if not left.is_empty() else "nothing", "" if right else " — found: " + _told(again)])
	for each: Dictionary in together:
		if each.then.is_valid():
			each.then.call()
	_read_by_game(label, _gather(together, "changed"))

# Ce qui a été changé ou enlevé est dans les copies : <date>/<numéro de l'endroit>/, puis la même adresse que chez lui (à part, si elle est trop longue).
func _check_kept(label: String, broken: Dictionary, now: Dictionary) -> void:
	var aside := Instances.common.get_base_dir().path_join(Instances.ASIDE).trim_prefix(base + "/") + "/"
	var saved := {}
	for path: String in now:
		if path.begins_with(aside):
			saved.get_or_add(now[path], []).append(path)
	# Mal placé, un fichier change de dossier, tel quel.
	var moved := {}
	for path: String in now:
		if not broken.has(path) and not path.ends_with("/") and not path.begins_with(aside):
			moved[now[path]] = true
	var missing := broken.keys().filter(func(path: String) -> bool:
		return not path.ends_with("/") and now.get(path) != broken[path] and not moved.has(broken[path]) and not saved.get(broken[path], []).any(func(copy: String) -> bool:
			var parts := copy.trim_prefix(aside).split("/", true, 2)
			var short := "/".join([parts[0], parts[1], _inside(path)])
			return copy.trim_suffix(" (2)") == aside + short or (parts[2].begins_with("adresses-longues/") and (base + "/" + aside + short).length() + 5 > Folders.DEEPEST)))
	check(missing.is_empty(), "%s: everything rewritten is kept%s" % [label, "" if missing.is_empty() else " — lost: " + ", ".join(missing)])

# Son adresse dans le dossier OrbMeka ou dans son instance.
func _inside(path: String) -> String:
	for place: String in letters:
		var start := _data_of(place).trim_prefix(base + "/") + "/"
		if path.begins_with(start):
			return path.trim_prefix(start)
	var inside := path.trim_prefix(Instances.root.trim_prefix(base + "/") + "/")
	var folder := Instances.root
	while inside.contains("/") and not FileAccess.file_exists(folder.path_join("instance.json")):
		folder = folder.path_join(inside.get_slice("/", 0))
		inside = inside.split("/", true, 1)[1]
	return inside

const WORLD_ROOTS := ["/mondes/", "/mondes-securises/", "/mondes-versions/", "/mondes-copies/", "/copie-des-mondes/"]

func _is_world_file(path: String) -> bool:
	return not path.begins_with(Instances.ASIDE + "/") and WORLD_ROOTS.any(func(part: String) -> bool: return path.contains(part)) and not path.ends_with("/")

func _check_worlds(label: String, now: Dictionary, except: Array) -> void:
	var wrong := healthy.keys().filter(func(path: String) -> bool: return _is_world_file(path) and now.get(path) != healthy[path] and not except.any(func(part: String) -> bool: return path.contains(part)))
	check(wrong.is_empty(), "%s: every other world file is as before%s" % [label, "" if wrong.is_empty() else " — different: " + ", ".join(wrong)])

# Le vrai code du jeu retrouve chaque monde. changed : les mondes dont le nom ou le numéro change.
func _read_by_game(label: String, changed := []) -> void:
	var now := _read_all()
	var wrong := []
	for path: String in known:
		for name: String in known[path]:
			if not name in changed and now[path].get(name) != known[path][name]:
				wrong.append("%s : %s au lieu de %s" % [name, now[path].get(name), known[path][name]])
	check(wrong.is_empty(), "%s: the game reads every world, with its name and seed%s" % [label, "" if wrong.is_empty() else " — " + " | ".join(wrong)])
	_reset()

func _data_of(path: String) -> String:
	return common if path.is_empty() else path

func _short(path: String) -> String:
	return "OrbMeka" if path.is_empty() else path.get_file()

# Le dossier d'un monde (sans sa lettre) du dossier OrbMeka ou d'une instance. Introuvable, l'essai s'arrête : personne ne doit recevoir une adresse vide.
func _world(path: String, name: String) -> String:
	for root: String in ["mondes", "mondes-securises", "mondes-versions", "mondes/En famille", "mondes/En famille/Été"]:
		var folder := _data_of(path).path_join(root).path_join("%s %s" % [letters[path], name])
		if DirAccess.dir_exists_absolute(folder):
			return folder
	_give_up("the world « %s » is nowhere in « %s »" % [name, path])
	return ""

func _edit_list(path: String, change: Callable) -> void:
	var data: Dictionary = _json(path)
	change.call(data.worlds)
	_write(path, Catalog._list_text(Copies._whole(data.worlds)))

func _lines_at(path: String) -> Array:
	return _json(path).worlds

# --- Les pannes ---

# La protection elle-même. Les adresses d'abord, sans toucher au disque ; puis chaque outil, sur un autre dossier d'essai : s'il en manquait une, seul lui serait
# abîmé. Et un vrai programme, qui doit s'arrêter au premier refus.
func _protected() -> void:
	stops_here = false
	var project := ProjectSettings.globalize_path("res://").trim_suffix("/")
	var all := ProjectSettings.globalize_path(Essais.ROOT)
	var bad := ["", " ", ".", "..", "/", "worlds.json", "mondes/P Un", "C:", "C:/", "res://", "res://project.godot", project, project + "/project.godot", all, all + "/autre/x", trial, trial + "/", trial + "/..",
		trial + "/../x", base + "/../../../../x", trial + "-2/x", trial.replace("/", "\\")]
	var good := [base, common, trial + "/x", trial + "/a/../x", (trial + "/x").replace("/", "\\")]
	var wrong := bad.filter(_in_trial) + good.filter(func(path: String) -> bool: return not _in_trial(path))
	var mine := trial
	for place: String in ["", ".", "/", "res://", project, all, all + "/..", all + "/x/../.."]:
		trial = place
		if _in_trial(place + "/x") or _in_trial(place.path_join("x")):
			wrong.append("the trial folder « %s »" % place)
	check(wrong.is_empty(), "it knows what is in the trial folder%s" % ("" if wrong.is_empty() else ", except: %s" % [wrong]))
	var name := "reparer-voisin-%d" % OS.get_process_id()
	var other := ProjectSettings.globalize_path(Essais.dossier(name))
	var beside := other.path_join("mondes")
	trial = other
	_write(beside.path_join("a.json"), "a")
	_write(beside.path_join("zones/b.bin"), "b")
	var before := _files(true, beside)
	trial = mine
	if wrong.is_empty():
		var file := beside.path_join("a.json")
		var kept := common.path_join("launcher")
		var tools := {"_write": [file, "x"], "_write_bytes": [beside.path_join("neuf/c"), PackedByteArray()], "_make": [beside.path_join("neuf")], "_erase": [file], "_delete_folder": [beside], "_only_copies": [beside],
			"_fill_world": [beside, 1, true], "_fill_data": [beside, beside.path_join("worlds.json"), "X"], "_copy_folder": [beside, kept.path_join("x")], "_files": [false, beside]}
		for tool: String in tools:
			refusals.clear()
			callv(tool, tools[tool])
			check(not refusals.is_empty(), tool + " refuses what is beside")
		for how: String in HOWS + MORE_HOWS + ["missing", "cut tmp"]:
			_break(file, how)
		for tool: Callable in [_copy, _rename, _copy_folder]:
			for pair: Array in [[file, kept.path_join("x")], [kept, beside.path_join("d")]]:
				refusals.clear()
				tool.call(pair[0], pair[1])
				check(not refusals.is_empty(), "%s refuses « %s » to « %s »" % [tool.get_method(), pair[0].get_file(), pair[1].get_file()])
		refusals.clear()
		check(_world("", "Personne").is_empty() and refusals.size() == 1, "a world that is not there stops everything")
		var output := []
		OS.execute(OS.get_executable_path(), ["--headless", "--path", project, "--script", MYSELF, "--", "_refused", file], output, true)
		check("FAIL: " in output[0] and file in output[0] and not "STILL THERE" in output[0], "a real program stops at once, and it is a failure: %s" % output[0].replace("FAIL:", "refused:"))
	trial = other
	var now := _files(true, beside)
	trial = mine
	check(now == before and not now.is_empty(), "nothing is changed beside: %s" % [now.keys()])
	var here := _files()
	# Sauf le journal du programme arrêté.
	var moved := (here.keys() + healthy.keys()).filter(func(path: String) -> bool: return here.get(path) != healthy.get(path) and not path.begins_with("OrbMeka/logs/"))
	check(moved.is_empty(), "nothing is changed here: %s" % [moved])
	Essais.effacer(name)
	refusals.clear()
	stops_here = true
	# Rien ne passe à côté : ces fonctions ne servent ici que dans leur outil.
	var text := FileAccess.get_file_as_string(MYSELF)
	for each: Array in [["rename", 1], ["remove", 1], ["copy", 1], ["make_dir", 0], ["make_dir_recursive", 1]]:
		check(text.count("DirAccess.%s_absolute(" % each[0]) == each[1], "DirAccess.%s: only in its tool" % each[0])
	check(text.count(", FileAccess.WRITE") == 3, "files are only written by their tools")

# Le programme de l'essai d'avant : il n'a pas de dossier d'essai, tout lui est refusé.
func _refused(path: String) -> void:
	_write(path, "x")
	print("STILL THERE")
	quit()

func _healthy() -> void:
	check(known.values().map(func(worlds: Dictionary) -> int: return worlds.size()) == [6, 6, 6, 5], "the trial worlds are all there")
	_look("healthy data", [])
	check(Repair.fix([]).is_empty() and Repair.kept.is_empty(), "nothing to repair: nothing happens")
	_read_by_game("healthy data")

func _salvage() -> void:
	var text := JSON.stringify({"a": 12, "b": {"x": [1, 2], "y": "é, }"}, "graine": 123456, "nom": "Un \"beau\" monde", "z": [1, 2, 3]}, "\t")
	var all: Dictionary = JSON.parse_string(text)
	check(Repair._salvage(text, 1).data == all and Repair._salvage(text, 1).closed, "a whole file is read whole")
	var wrong := []
	for length in range(text.length()):
		for depth in [1, 2, 3]:
			var read: Variant = Repair._salvage(text.left(length), depth).data
			for key: String in read if read != null else {}:
				if read[key] != all[key] and (depth == 1 or not key in ["b", "z"]):
					wrong.append("%d %s=%s" % [length, key, read[key]])
	check(wrong.is_empty(), "cut anywhere, it never gives a wrong value: %s" % [wrong.slice(0, 5)])
	check(not Repair._salvage(text.left(text.find("456")), 1).data.has("graine"), "half a number is not a number")
	check(Repair._salvage(text.replace("\"graine\": 123456", "\"graine\": 12x456"), 1).data == {"a": 12.0, "b": all.b}, "damaged in the middle: what comes before is read")
	check(Repair._salvage("", 1).data == null and Repair._salvage("}{", 1).data == null and Repair._salvage("[1, 2", 1).data == [1.0], "nothing, dirt, and a list")
	check(Repair._salvage(text + "zz", 1).data == all, "something after the end does not matter")

func _lists() -> void:
	for path: String in ["", old, stay]:
		for each: Array in _mix(Instances.LISTS.keys().filter(func(file: String) -> bool: return FileAccess.file_exists(_data_of(path).path_join(file))), _hows(["missing", "cut tmp"])):
			var list := _data_of(path).path_join(each[1])
			var how: String = each[2]
			# Sans aucun monde (ou seulement des noms, pour le launcher de la 0.1.3.3), une liste absente est normale.
			var normal: bool = _is_fine(how) or (how in ["missing", "cut tmp"] and not _lines_at(list).any(func(line: Variant) -> bool: return line is Dictionary))
			plan("lists, %d" % each[0], "%s %s, %s" % [_short(path), each[1], how], [] if normal else ["list"], _break.bind(list, how), {"then": _is_back.bind(list, "%s %s" % [_short(path), each[1]]) if _is_beside(how) else Callable()})
	# Le programme tué a écrit celle d'à côté avant le dernier monde : il est sur le disque, il revient dans la liste.
	for path: String in ["", old]:
		for file: String in Instances.LISTS:
			var list := _data_of(path).path_join(file)
			plan("lists, a .tmp without one of the worlds", _short(path) + " " + file, ["list"], func() -> void:
				_edit_list(list, func(worlds: Array) -> void: worlds.remove_at(0))
				_break(list, "tmp"))
	_write(common.path_join("worlds.json"), JSON.stringify({"version": 2, "worlds": []}))
	_look("a list from a later version", ["-newer"])

func _lines() -> void:
	var others := plans
	plans = []
	for path: String in ["", old]:
		var data := _data_of(path)
		var letter: String = letters[path]
		var main := path.is_empty()
		var name := _short(path)
		var list := data.path_join("worlds.json")
		var other := data.path_join("mondes-versions.json")
		var folder := _world(path, "Un")
		var moved := data.path_join("mondes-versions").path_join(letter + " Un")
		var gone := ["mondes/%s Un/" % letter]
		var told := {"except": gone, "left": ["-moved"] if main else [], "changed": [letter + " Un"] if main else []}
		plan("a world without its line", name, ["list"], _edit_list.bind(list, func(worlds: Array) -> void: worlds.remove_at(0)))
		plan("a folder renamed in the explorer", name, ["list"], _rename.bind(folder, folder + " bis"), {"except": gone, "then": func() -> void:
			check(_lines_at(list).any(func(line: Dictionary) -> bool: return line.name == letter + " Un" and line.folder == letter + " Un bis"), name + ": its line follows it")})
		plan("a folder renamed, the old one still there, empty", name, ["list"], func() -> void:
			_rename(folder, folder + " bis")
			_make(folder.path_join("copies")), {"except": gone, "then": func() -> void:
			check(_lines_at(list).any(func(line: Dictionary) -> bool: return line.name == letter + " Un" and line.folder == letter + " Un bis" and line.id == ids[path]["Un"]), name + ": its line follows its files")})
		plan("a folder renamed, monde.json cut before its number", name, ["base", "list"], func() -> void:
			_rename(folder, folder + " bis")
			var text := FileAccess.get_file_as_string(folder + " bis/monde.json")
			_write(folder + " bis/monde.json", text.left(text.find("\"id\""))), {"except": gone, "then": func() -> void:
			var its: Array = _lines_at(list).filter(func(line: Dictionary) -> bool: return line.name == letter + " Un")
			check(its.size() == 1 and its[0].folder == letter + " Un bis" and its[0].id == ids[path]["Un"] and _json(folder + " bis/monde.json").id == ids[path]["Un"], name + ": still the same world, with its line: %s" % [its])})
		# Un déplacement d'une liste à l'autre, coupé avant puis après l'écriture de la première liste.
		plan("moved to another list, no line there", name, ["list", "-moved" if main else "list"], _rename.bind(folder, moved), told.merged({"then": func() -> void:
			check(_lines_at(other).any(func(line: Dictionary) -> bool: return line.name == letter + " Un"), name + ": its line is where its folder is")
			check(_lines_at(list).any(func(line: Dictionary) -> bool: return line.name == letter + " Un") == main, name + ": the old line leaves, except in the OrbMeka folder")}))
		plan("moved to another list, a line in both", name, ["-moved" if main else "list"], func() -> void:
			_rename(folder, moved)
			var line: Dictionary = _lines_at(list)[0]
			_edit_list(other, func(worlds: Array) -> void: worlds.append(line)), told)
		# Cachés par le jeu : le même nom, le même numéro, une ligne incomplète.
		plan("two worlds with the same name", name, ["list"], _edit_list.bind(list, func(worlds: Array) -> void: worlds[1].name = worlds[0].name.to_upper()), {"changed": [letter + " Deux"], "then": func() -> void:
			var names: Array = _read_all()[path].keys()
			check(names.size() == 6 and names.any(func(each: String) -> bool: return each.ends_with(" (2)")), "%s: both are shown: %s" % [name, names])})
		plan("two worlds with the same number", name, ["list"], _edit_list.bind(list, func(worlds: Array) -> void: worlds[1].id = worlds[0].id), {"then": func() -> void:
			check(_lines_at(list)[1].id == ids[path]["Deux"], name + ": its own number, from its monde.json, comes back")})
		var second := _world(path, "Deux").path_join("monde.json")
		plan("two worlds with the same number everywhere", name, ["list"], func() -> void:
			_edit_list(list, func(worlds: Array) -> void: worlds[1].id = worlds[0].id)
			_write(second, FileAccess.get_file_as_string(second).replace(ids[path]["Deux"], ids[path]["Un"])), {"except": [letter + " Deux/monde.json"], "changed": [letter + " Deux"], "then": func() -> void:
			var its: String = _lines_at(list)[1].id
			check(its != ids[path]["Un"] and _json(second).id == its, name + ": the same new number in its line and in its monde.json")
			check(_read_all()[path].size() == 6, name + ": both are shown")})
		plan("a line without its seed", name, ["list"], _edit_list.bind(list, func(worlds: Array) -> void: worlds[0].erase("seed")))
		plan("two lines for one folder", name, ["-twice", "list"], _edit_list.bind(list, func(worlds: Array) -> void: worlds[1].folder = worlds[0].folder), {"left": ["-twice"], "except": [letter + " Deux/monde.json"], "changed": [letter + " Deux"]})
		plan("a line without its folder", name, ["-lost"], _delete_folder.bind(folder), {"left": ["-lost"], "except": gone})
		plan("a world older than the folders", name, [], _edit_list.bind(list, func(worlds: Array) -> void:
			var line: Dictionary = worlds[0].duplicate()
			line.merge({"id": "123", "name": "Très ancien"}, true)
			line.erase("folder")
			worlds.append(line)))
		plan("a folder name the game refuses", name, ["-name"], _copy_folder.bind(folder, folder.get_base_dir().path_join("Un & demi")), {"left": ["-name"]})
		plan("a folder copied in the explorer", name, ["list"], _copy_folder.bind(folder, folder + " - Copie"), {"then": func() -> void:
			var its: Array = _lines_at(list).filter(func(line: Dictionary) -> bool: return line.folder == letter + " Un - Copie")
			check(its.size() == 1 and its[0].id != ids[path]["Un"] and _json(folder + " - Copie/monde.json").id == its[0].id, name + ": its own number, in its line and in its monde.json")
			check(_read_all()[path].has(letter + " Un - Copie"), name + ": the copy is a world of its own")})
		# Ce dossier n'est pas celui de la ligne : un autre monde du même nom, ou le double dossier d'un zip.
		plan("another world in its folder", name, ["-other"], func() -> void:
			_write(folder.path_join("monde.json"), JSON.stringify(_json(folder.path_join("monde.json")).merged({"graine": 5, "id": "4321"}, true))), {"left": ["-other"], "except": [letter + " Un/monde.json"]})
		# Le jeu la cache, et l'ouvrirait avec la mauvaise graine : elle reste telle quelle.
		plan("a line without its name, with another seed", name, ["-other"], _edit_list.bind(list, func(worlds: Array) -> void:
			worlds[0].erase("name")
			worlds[0].seed = 999), {"left": ["-other"], "changed": [letter + " Un"], "then": func() -> void:
			check(_lines_at(list)[0].get("seed") == 999 and not _lines_at(list)[0].has("name") and not _read_all()[path].has(letter + " Un"), name + ": the game never opens it on another terrain")})
		# Deux dossiers échangés : le monde qui a perdu sa place garde son numéro, et rien ne s'ajoute à la liste, pour que tout revienne quand ils sont remis.
		plan("two folders exchanged", name, ["-lost", "-other"], func() -> void:
			_rename(folder, folder + " vieux")
			_rename(_world(path, "Deux"), folder), {"left": ["-lost", "-other"], "except": [letter + " Un", letter + " Deux/"], "changed": [letter + " Un", letter + " Deux"], "then": _is_back.bind(list, name + ": two folders exchanged")})
		plan("a world one folder too low", name, ["-low"], func() -> void:
			_rename(folder, folder + " bas")
			_make(folder)
			_rename(folder + " bas", folder.path_join(letter + " Un")), {"left": ["-low"], "except": gone})
		# Deux mondes de la même graine ; le dossier de l'un est parti, et l'autre n'a plus ni sa ligne, ni la fin de sa fiche : ses copies disent que ce n'est pas le premier.
		plan("two worlds of the same seed, one of them gone", name, ["-lost", "base", "list"], func() -> void:
			var note := _world(path, "Deux").path_join("monde.json")
			var first: Dictionary = _json(folder.path_join("monde.json"))
			_write(note, JSON.stringify(_json(note).merged({"graine": first.graine, "generation": first.generation}, true), "\t"))
			check(not Copies.make(note.get_base_dir(), Store.item_of(_json(note)), "essai").is_empty(), name + ": the second one has a safety copy")
			_write(note, FileAccess.get_file_as_string(note).left(FileAccess.get_file_as_string(note).find("\"id\"")))
			_delete_folder(folder)
			_edit_list(list, func(worlds: Array) -> void: worlds.remove_at(1)), {"left": ["-lost"], "except": gone + [letter + " Deux/"], "changed": [letter + " Un", letter + " Deux"], "then": func() -> void:
			var its: Array = _lines_at(list).filter(func(line: Dictionary) -> bool: return line.folder == letter + " Deux")
			check(its.size() == 1 and its[0].name == letter + " Deux" and its[0].id != ids[path]["Un"] and _lines_at(list)[0].folder == letter + " Un", name + ": it does not take the name nor the number of the other: %s" % [its])})
		# Recommencé vide par une ancienne version du jeu : jamais dans la liste.
		plan("an empty twin", name, [], func() -> void:
			var twin := data.path_join("mondes/%s Quatre/monde.json" % letter)
			_make(twin.get_base_dir())
			_copy(data.path_join("mondes-securises/%s Quatre/monde.json" % letter), twin))
		plan("a world from a later version", name, ["list"], func() -> void:
			var later: Dictionary = _json(folder.path_join("monde.json"))
			later.merge({"id": "777", "nom": "Futur", "generation": {"version": 99, "nouveau": 3}}, true)
			_copy_folder(folder, data.path_join("mondes/Futur"))
			_write(data.path_join("mondes/Futur/monde.json"), JSON.stringify(later)), {"then": func() -> void:
			check(_lines_at(list).any(func(line: Dictionary) -> bool: return line.id == "777" and line.generation.get("nouveau") == 3), name + ": its line is kept as it is")})
		# Il ne reste que ses copies de sécurité ; puis elles non plus ne se lisent plus.
		plan("a world of which only the copies are left", name, ["empty"], _only_copies.bind(folder))
		# Un fichier du joueur est encore là : il est dans les copies. Un dossier : peut-être tout son monde, rangé un cran plus bas.
		plan("only the copies and a file are left", name, ["empty"], func() -> void:
			_only_copies(folder)
			_write(folder.path_join("mes notes.txt"), "bonjour")
			_make(folder.path_join("zones")))
		plan("only the copies and a folder are left", name, ["-empty"], func() -> void:
			for file: String in PARTS + ["monde.json"]:
				_make(folder.path_join("ancien").path_join(file).get_base_dir())
				_rename(folder.path_join(file), folder.path_join("ancien").path_join(file))
			_delete_folder(folder.path_join("zones"))
			_delete_folder(folder.path_join("eau")), {"left": ["-empty"], "except": gone, "then": func() -> void:
			check(PARTS.all(func(file: String) -> bool: return FileAccess.get_file_as_bytes(folder.path_join("ancien").path_join(file)) == _was(folder.path_join(file))), name + ": its files are still in the folder of the player")})
		# Copié dans l'explorateur avant de se vider : sa copie a sa ligne à elle, et ne le remplace pas.
		plan("only the copies are left, and its number is also in another world", name, ["empty"], func() -> void:
			_copy_folder(folder, folder + " bis")
			_delete_folder(folder + " bis/copies")
			_edit_list(list, func(worlds: Array) -> void: worlds.append(worlds[0].merged({"id": "778", "name": letter + " Un bis", "folder": letter + " Un bis"}, true)))
			_only_copies(folder))
		plan("a world of which only damaged copies are left", name, ["-empty"], func() -> void:
			_only_copies(folder)
			for copy: String in Folders.names_in(folder.path_join("copies")):
				_break(folder.path_join("copies").path_join(copy).path_join("monde.json"), "zeros"), {"left": ["-empty"], "except": gone})
	# Le même code pour le dossier OrbMeka et pour l'instance, sauf un monde passé dans une autre liste : une panne dans l'un, la suivante dans l'autre.
	var groups: Array = plans.slice(0, plans.size() / 2).map(func(each: Dictionary) -> String: return each.group)
	plans = others + plans.filter(func(each: Dictionary) -> bool: return one_by_one or each.group.begins_with("moved") or (groups.find(each.group) % 2 == 0) == (each.label == _short("")))

# Un monde rangé sur un autre disque, un raccourci de Windows à sa place : le jeu l'ouvre très bien. Sa ligne ne va jamais à la vieille copie d'à côté, qui a le même
# numéro, même quand cet autre disque est débranché.
func _behind_a_link() -> void:
	var folder := _world("", "Un")
	var beside := folder + " - vieille copie"
	for plugged: bool in [true, false]:
		var label := "a world behind a link" + ("" if plugged else " that leads nowhere")
		var away := base.path_join("Autre disque/P Un")
		_copy_folder(folder, beside)
		_write(beside.path_join("joueur.json"), "{\"position\": [7]}")
		_make(away.get_base_dir())
		_rename(folder, away)
		if _in_trial(folder) and _in_trial(away):
			Instances._link(folder, away)
		check(FileAccess.file_exists(folder.path_join("monde.json")), label + ": it is read by its link")
		if not plugged:
			_rename(away, away + " parti")
		var before := _files()
		var fixed := Repair.fix(_look(label, ["list"] if plugged else ["-lost", "list"]))
		var its: Array = _lines_at(common.path_join("worlds.json")).filter(func(line: Dictionary) -> bool: return line.id == ids[""]["Un"])
		check(fixed.size() == 1 and fixed[0].done and its.size() == 1 and its[0].folder == "P Un", "%s: its line does not go to the old copy: %s" % [label, its])
		var now := _files()
		check(before.keys().all(func(path: String) -> bool: return not path.contains("Autre disque") or now.get(path) == before[path]), label + ": it is not touched")
		# Le lien seul, avant tout le reste.
		_erase(folder)
		_reset()

func _only_copies(folder: String) -> void:
	if not _in_trial(folder):
		return
	for name: String in Folders.names_in(folder, true):
		_erase(folder.path_join(name))
	for name: String in ["zones", "eau"]:
		_delete_folder(folder.path_join(name))

# Ce que dit monde.json, sans l'ordre ni la forme. Le nom de son dossier ne sert qu'aux vrais dossiers.
func _says_the_same(folder: String, label: String, only := []) -> void:
	var now: Variant = _json(folder.path_join("monde.json"))
	var before: Dictionary = JSON.parse_string(_was(folder.path_join("monde.json")).get_string_from_utf8())
	var wrong: Array = (before.keys() if only.is_empty() else only).filter(func(key: String) -> bool: return not now is Dictionary or not Store.same_json(now.get(key), before[key]))
	if not folder.begins_with(tidy):
		wrong.erase("dossier")
	check(wrong.is_empty(), "%s: monde.json says the same thing%s" % [label, "" if wrong.is_empty() else " — except " + ", ".join(wrong)])

func _bases() -> void:
	for path: String in letters:
		for each: Array in _mix(["Un", "Deux", "Trois", "Quatre"], _hows(["missing", "cut tmp"])):
			var folder := _world(path, each[1])
			var file := folder.path_join("monde.json")
			var label := "%s %s" % [letters[path], each[1]]
			var how: String = each[2]
			var group := "monde.json, %d" % each[0]
			if _is_fine(how) or (how == "tmp" and path == tidy):
				# Dans de vrais dossiers, le jeu reprend lui-même celui d'à côté.
				plan(group, label + ", " + how, [], _break.bind(file, how), {"except": [label + "/monde.json"]})
			elif _is_beside(how):
				plan(group, label + ", " + how, ["base"], _break.bind(file, how))
			elif not folder.get_base_dir().get_file() in Instances.LISTS.values():
				# Dans un sous-dossier, aucune ligne ne dit qui il est. Rien n'est inventé, même si des copies ont la même adresse.
				plan(group, label + ", " + how, ["-seed"], _break.bind(file, how), {"left": ["-seed"], "except": [label + "/monde.json"], "changed": [label]})
			else:
				plan(group, label + ", " + how, ["base"], _break.bind(file, how), {"except": [label + "/monde.json"], "then": _says_the_same.bind(folder, label)})
	# Coupé juste après la graine : le terrain est le même, son nom vient de son dossier.
	var lonely := _world(tidy, "Deux")
	plan("monde.json, cut after the seed", "D Deux", ["base"], func() -> void:
		var text := FileAccess.get_file_as_string(lonely.path_join("monde.json"))
		_write(lonely.path_join("monde.json"), text.left(text.find("\"id\""))), {"except": ["D Deux/monde.json"], "changed": ["D Deux"], "then": func() -> void:
		_says_the_same(lonely, "D Deux", ["graine", "generation", "nom", "creation"])
		check(_read_all()[tidy].has("D Deux"), "D Deux: the game opens it again")})
	# Sans sa ligne non plus, plus rien ne dit qui il est : ses copies sont peut-être celles d'un autre, rien n'est inventé.
	for name: String in ["Un", "Deux"]:
		var folder := _world("", name)
		plan("no line, no monde.json, " + name, "P " + name, ["-seed"], func() -> void:
			_break(folder.path_join("monde.json"), "zeros")
			_edit_list(common.path_join("worlds.json"), func(worlds: Array) -> void: worlds.assign(worlds.filter(func(line: Dictionary) -> bool: return line.name != "P " + name))),
			{"left": ["-seed"], "except": ["P %s/monde.json" % name], "changed": ["P " + name]})
	# Entière, mais le jeu ne sait pas la lire : il montre ce monde illisible.
	plan("a terrain nobody knows", "D Un", ["-odd"], func() -> void:
		var file := _world(tidy, "Un").path_join("monde.json")
		_write(file, JSON.stringify(_json(file).merged({"generation": "?"}, true))), {"left": ["-odd"], "except": ["D Un/monde.json"], "changed": ["D Un"]})
	# Ce qui se lit encore l'emporte sur une copie plus ancienne.
	plan("a newer seed than in the copy", "D Un", ["base"], func() -> void:
		var text := FileAccess.get_file_as_string(_world(tidy, "Un").path_join("monde.json"))
		_write(_world(tidy, "Un").path_join("monde.json"), text.replace("\"graine\": %d" % known[tidy]["D Un"][0], "\"graine\": 5").left(-3)), {"except": ["D Un/monde.json"], "changed": ["D Un"], "then": func() -> void:
		check(_json(_world(tidy, "Un").path_join("monde.json")).get("graine") == 5.0, "what is still readable wins over an older copy")})

# Dans le doute, rien n'est deviné : trouvé par son adresse, par son nom ou par un fichier pareil, ce n'est peut-être pas le même monde. Une graine fausse referait
# un autre terrain.
func _no_guess() -> void:
	for path: String in [tidy, old]:
		plan("copies of a deleted world that had the same name", letters[path], ["-seed", "-broken"], _reborn.bind(path), {"left": ["-seed", "-broken"], "except": ["/T1/"]})
	# La note du retour ne dit pas dans quel dossier était le monde : un autre peut avoir le même nom.
	var lonely := _world(tidy, "Deux").path_join("monde.json")
	var line: Dictionary = _lines_at(tidy.path_join("worlds.json"))[0].merged({"name": "D Deux", "folder": "D Deux"}, true)
	_write(tidy.path_join("launcher/retour.json"), JSON.stringify({"version": "0.1.2.6", "lignes": {line.id: line}, "mondes": {}, "choix": [], "programme": 0}))
	_break(lonely, "zeros")
	_only_said("another world of the same name in the note of the return", ["-seed"])
	# Le même nom, le même terrain creusé et le même joueur, ailleurs : autour du départ tout est plat, et les noms « T1 » sont partout les mêmes.
	_put_twin(_world(tidy, "Deux"), "D Deux", {"graine": 5, "id": "4444"})
	_break(lonely, "zeros")
	_only_said("a world that looks the same elsewhere", ["-seed"])
	# Un seul monde peut être le sien, mais aucune copie ne le confirme : son nom vient de la liste, et c'est dit.
	var renamed := _world("", "Trois")
	_rename(renamed, renamed + " bis")
	_write(renamed + " bis/monde.json", FileAccess.get_file_as_string(renamed + " bis/monde.json").split("\"id\"")[0])
	var said := _look("renamed and cut before its number, without copies", ["base", "list"])
	check(said.any(func(each: Dictionary) -> bool: return each.why.contains("vérifie son nom")), "its name comes from the list, and it is said: " + _told(said))
	_reset()
	# Une reprise coupée, la note de ses copies perdue avec, et deux dossiers de ce nom sans leur fiche (le deuxième est peut-être vide) : rien ne dit lequel est le sien.
	for how: String in ["zeros", "missing"]:
		var home := _stop_restore("Deux")
		_break(home.path_join("copies.json"), how)
		var second := tidy.path_join("mondes/En famille/Été/D Deux")
		_make(second)
		if how == "zeros":
			_write(second.path_join(STATS), "{}")
		_only_said("a restore cut, the note of its copies (%s), two folders of its name" % how, ["-restore", "-seed"] + (["-seed"] if how == "zeros" else []))

	# À la place notée, il n'y a plus qu'un simple dossier, avec un autre monde dedans.
	var folder := _world(tidy, "Deux")
	var home := _stop_restore("Deux")
	_rename(folder.path_join(STATS), home.path_join(".avant").path_join(STATS))
	_copy_folder(_world(tidy, "Trois"), folder.path_join("Autre"))
	_only_said("a restore cut, and a simple folder in its place", ["-restore"])
	# Son dossier est parti hors de l'instance, avec sa fiche : ce qui attend n'est qu'un demi-monde.
	home = _stop_restore("Deux")
	_rename(home.path_join(".avant/monde.json"), folder.path_join("monde.json"))
	_rename(folder, base.path_join("D Deux dehors"))
	_only_said("a restore cut before its monde.json, and its folder is away", ["-restore"])
	# Vide, il a été effacé : comme le jeu, rien ne revient tout seul, ses copies ont tout.
	home = _stop_restore("Deux")
	_rename(folder.path_join(STATS), home.path_join(".avant").path_join(STATS))
	_erase(folder)
	_only_said("a restore cut, and its empty folder erased", ["-restore"])
	# Coupée quand son eau seule était déjà revenue, et son dossier renommé depuis : rien ne se refait à l'ancienne adresse, sans elle.
	folder = _world(tidy, "Un")
	home = _stop_restore("Un")
	for part: String in ["animaux.bin", "objets.json", STATS]:
		_rename(folder.path_join(part), home.path_join(".avant").path_join(part))
	_copy_folder(home.path_join(".avant"), home.path_join(".neuf"))
	_rename(folder, folder + " bis")
	_only_said("a restore cut, only its water is in its renamed folder", ["-empty", "-restore"])
	# Un monde supprimé qui revenait d'une copie : son dossier n'est pas encore fait, il n'y a aucun doute.
	home = tidy.path_join("copie-des-mondes").path_join(Folders.known_copies(tidy).ids[ids[tidy]["Parti"]])
	for copy: String in Folders.names_in(home):
		_copy_folder(home.path_join(copy), home.path_join(".neuf"))
	_erase(home.path_join(".neuf").path_join(Folders.COPY_NOTE))
	var back := Repair.fix(_look("a deleted world was coming back", ["restore"]))
	check(back.size() == 1 and back[0].done and str(_json(tidy.path_join("mondes/D Parti/monde.json")).get("id", "")) == ids[tidy]["Parti"], "a deleted world was coming back: it is there: " + _told(back))
	_look("a deleted world was coming back: afterwards", [])
	_reset()

# Dans l'explorateur, un monde renommé, un autre mis à sa place, et sa fiche abîmée : la ligne de ce nom est au premier. Une graine fausse est pire qu'un monde
# bloqué : c'est dit, et rien n'est deviné.
func _rivals() -> void:
	for path: String in [tidy, old, ""]:
		var folder := _world(path, "Six")
		var other := _world(path, "Cinq")
		for how: String in ["zeros", "missing", "cut before its number"]:
			_rename(folder, folder + " vieux")
			_rename(other, folder)
			if how in ["zeros", "missing"]:
				_break(folder.path_join("monde.json"), how)
			else:
				_write(folder.path_join("monde.json"), "{\"format\": 1, \"ter")
			var found := Repair.look().filter(func(each: Dictionary) -> bool: return each.id.contains("|seed|"))
			check(found.size() == 1 and found[0].why.contains(letters[path] + " Six vieux"), "%s, the line of another world (%s): it says whose it is: %s" % [_short(path), how, _told(found)])
			_only_said("%s, the line of another world (%s)" % [_short(path), how], ["-seed", "-lost"])
	# Ses copies de sécurité, dans son dossier, disent qui il est : la seule ligne qui a perdu son dossier est la sienne. Les lignes, elles, restent (_check_lines).
	for path: String in [old, ""]:
		var folder := _world(path, "Un")
		var second := _data_of(path).path_join("mondes").path_join(letters[path] + " Second")
		var index := _data_of(path).path_join("worlds.json")
		var made: Dictionary = Shelves.open(index).create_world(letters[path] + " Second", "777")
		_fill_world(second, 777, false)
		var at := Copies.find(index, made.id)
		check(DirAccess.dir_exists_absolute(second) and not Copies.make(at.folder, at.item, "essai").is_empty(), "%s: a second world, with a safety copy" % _short(path))
		_rename(folder, folder + " vieux")
		_rename(second, folder)
		_break(folder.path_join("monde.json"), "zeros")
		var fixed := Repair.fix(_look("%s, the line of another world, but its copies say who it is" % _short(path), ["base", "-other", "-lost"]))
		var base_now: Dictionary = _json(folder.path_join("monde.json"))
		check(fixed.size() == 1 and fixed[0].done and base_now.get("graine") == made.seed and base_now.get("id") == made.id and _json(folder + " vieux/monde.json").id == ids[path]["Un"], "each one its own seed and number: " + _told(fixed))
		_look("%s: afterwards" % _short(path), ["-other", "-lost"])
		_reset()

# Un nom qui commence par un point cache un dossier au jeu : il en reprend un sans point, et ce qu'il contient ne bouge pas. Les brouillons du jeu restent.
func _hidden() -> void:
	var hide := func(folder: String) -> String: return folder.get_base_dir().path_join("." + folder.get_file())
	# Un monde, dans chaque sorte d'endroit : il revient exactement comme avant.
	for path: String in [tidy, stay, old, ""]:
		var folder := _world(path, "Six")
		_rename(folder, hide.call(folder))
		var label := "%s, a hidden world" % _short(path)
		_comes_back(label, Repair.fix(_look(label, ["hidden", "-lost"])))
	# Un dossier et ses mondes, puis un monde caché dans un dossier caché.
	var family := tidy.path_join("mondes/En famille")
	_rename(family, hide.call(family))
	_rename(hide.call(family).path_join("Été"), hide.call(family).path_join(".Été"))
	_comes_back("a hidden folder in a hidden folder", Repair.fix(_look("a hidden folder in a hidden folder", ["hidden"])), 2)
	# Son nom est pris : « (2) », et l'autre ne bouge pas.
	_rename(family, hide.call(family))
	_make(family.path_join("Autre"))
	_write(family.path_join("Autre/repere.txt"), "à lui")
	var other := Repair.fix(_look("its name is taken", ["hidden"]))
	check(other.size() == 1 and other[0].done and DirAccess.dir_exists_absolute(family + " (2)/Été") and FileAccess.get_file_as_string(family.path_join("Autre/repere.txt")) == "à lui", "its name is taken: another one, free: " + _told(other))
	_read_by_game("its name is taken")
	# Une instance, puis un dossier d'instances.
	for folder: String in [old, tidy, Instances.root.path_join("Souvenirs")]:
		_rename(folder, hide.call(folder))
		var label := "« .%s »" % folder.get_file()
		check(not Instances.scan().any(func(each: Dictionary) -> bool: return each.path.get_file() == "." + folder.get_file()), label + ": the launcher does not see it")
		_comes_back(label, Repair.fix(_look(label, ["hidden"])))
	# « Mon jeu » cachée, et une autre faite depuis : une seule garde la marque.
	var mine := Instances.default_instance()
	_rename(mine, hide.call(mine))
	check(Instances.default_instance().is_empty() and Instances.make_default() == mine, "a new « Mon jeu » is made")
	var two := Repair.fix(_look("« Mon jeu » is hidden, another one was made", ["hidden"]))
	check(two.size() == 1 and two[0].done and Instances.is_instance(mine + " (2)") and not Instances._is_marked(mine + " (2)") and Instances._is_marked(mine) and Instances.default_instance() == mine, "one mark only: " + _told(two))
	_reset()
	# Tenu par un autre programme : rien ne change, pas même la marque.
	if OS.has_feature("windows"):
		for folder: String in [_world("", "Six"), mine]:
			_rename(folder, hide.call(folder))
			if folder == mine:
				Instances.make_default()
			_write(hide.call(folder).path_join("repere.txt"), "")
			var before := _files()
			var held := FileAccess.open(hide.call(folder).path_join("repere.txt"), FileAccess.READ)
			var refused := Repair.fix(Repair.look())
			held = null
			check(refused.size() == 1 and not refused[0].done and _changed(before).is_empty(), "held: « %s » stays as it is: %s %s" % [hide.call(folder).get_file(), _told(refused), _changed(before)])
			check(Repair.fix(Repair.look()).all(func(each: Dictionary) -> bool: return each.done), "free again: it comes back")
			_reset()
	# Arrêté juste avant : rien ne change.
	_rename(family, hide.call(family))
	var cut := _files()
	Repair.stop_before = func(_step: Dictionary) -> bool: return true
	var stopped := Repair.fix(Repair.look())
	Repair.stop_before = Callable()
	check(stopped.size() == 1 and not stopped[0].done and _changed(cut).is_empty(), "stopped just before: nothing changed: %s" % [_changed(cut)])
	_reset()
	# Rangée par un launcher plus récent : seulement dit.
	_write(old.path_join("instance.json"), JSON.stringify(_json(old.path_join("instance.json")).merged({"rangement": 2}, true)))
	_rename(old, hide.call(old))
	_told_to_update(Repair.look())
	_only_said("hidden, and arranged by a later launcher", ["-hidden"])
	# Les brouillons du jeu, et ce qui n'a ni monde ni instance : rien à dire.
	for draft: String in Repair._drafts:
		var name := draft + ("123" if draft.ends_with("-") else "")
		_copy_folder(_world(tidy, "Un"), tidy.path_join("mondes").path_join(name))
		_copy_folder(_world("", "Un"), common.path_join("mondes").path_join(name))
		_copy_folder(old, Instances.root.path_join(name))
	for folder: String in [tidy.path_join("mondes/.notes"), Instances.root.path_join(".notes")]:
		_make(folder)
		_write(folder.path_join("liste.txt"), "à moi")
	_only_said("the drafts of the game: %s" % " ".join(Repair._drafts), [])

# Tout est réparé, et exactement comme avant la panne ; le jeu le relit.
func _comes_back(label: String, fixed: Array, count := 1) -> void:
	var changed := _changed(healthy)
	check(fixed.size() == count and fixed.all(func(each: Dictionary) -> bool: return each.done) and changed.is_empty() and Repair.look().is_empty(), "%s: exactly as before: %s%s" % [label, _told(fixed), "" if changed.is_empty() else " — changed: %s" % [changed]])
	_read_by_game(label)

# Ce qui n'est plus pareil, sans le dossier des copies d'avant, même vide.
func _changed(before: Dictionary) -> Array:
	var now := _files()
	var aside := (Instances.common.get_base_dir().path_join(Instances.ASIDE) + "/").trim_prefix(base + "/")
	return (before.keys() + now.keys()).filter(func(path: String) -> bool: return before.get(path) != now.get(path) and not path.begins_with(aside) and not aside.begins_with(path))

# Un monde supprimé, dont les copies restent ; un autre prend son nom et sa place, et ne sait plus qui il est.
func _reborn(path: String) -> void:
	var index := Instances.index_of(path)
	var folder := ""
	for number: int in [111, 222]:
		var world: Dictionary = Shelves.open(index).create_world("T1", str(number))
		if path == tidy:
			check(Shelves.open(index).put(world.id, "En famille/Été"), "T1 is in a folder")
		folder = Shelves.open(index).world_folder(world.id)
		_fill_world(folder, number, false)
		if number == 111:
			var at := Copies.find(index, world.id)
			check(not Copies.make(at.folder, at.item, "essai").is_empty() and Shelves.open(index).delete_world(world.id, true), "T1 is deleted, its copies stay")
	if path == old:
		_edit_list(index, func(worlds: Array) -> void: worlds.assign(worlds.filter(func(line: Dictionary) -> bool: return line.seed != 222)))
	for file: String in ["monde.json", "joueur.json"]:
		_break(folder.path_join(file), "zeros")

# Un monde des vrais dossiers, dont la reprise d'une copie s'est arrêtée pendant que l'ancien s'en va ; rend le dossier de ses copies.
func _stop_restore(name: String) -> String:
	var at := Copies.find(Instances.index_of(tidy), ids[tidy][name])
	check(not Copies.make(at.folder, at.item, "essai").is_empty(), "D %s has a safety copy" % name)
	Folders.forget_copies(tidy)
	Folders.forget_copies(Instances.data_of(tidy, true))
	var home := tidy.path_join("copie-des-mondes").path_join(Folders.known_copies(tidy).ids[ids[tidy][name]])
	_make(home.path_join(".avant"))
	for part: String in ["joueur.json", "zones", "monde.json"]:
		_rename(at.folder.path_join(part), home.path_join(".avant").path_join(part))
	return home

# Le même monde, dans le dossier OrbMeka.
func _put_twin(folder: String, name: String, more := {}) -> void:
	var twin := common.path_join("mondes").path_join(name)
	_copy_folder(folder, twin)
	var data: Dictionary = _json(twin.path_join("monde.json"))
	data.merge(more.merged({"nom": name}), true)
	_write(twin.path_join("monde.json"), JSON.stringify(Copies._whole(data), "\t"))
	var line: Dictionary = Store.item_of(data)
	line.folder = name
	_edit_list(common.path_join("worlds.json"), func(worlds: Array) -> void: worlds.append(line))

# Remis de celui d'à côté, ou de sa dernière copie de sécurité ; sans copie, seulement dit : « Six » n'en a pas, sauf dans l'instance revenue à une version plus
# ancienne (le rangement en a fait une). Une statistique coupée se lit en partie.
func _world_files() -> void:
	var hows := {"Un": ["tmp", "zeros + tmp", "missing", "good + cut tmp"], "Quatre": ["half", "zeros"], "Six": ["zeros", "half"]}
	if one_by_one:
		hows.Un.append_array(["half + tmp", "empty + tmp", "good + tmp"])
		hows.Quatre.append("empty")
		hows.Six.append("empty")
	for path: String in letters:
		for name: String in hows:
			var folder := _world(path, name)
			for turn in range(hows[name].size()):
				var how: String = hows[name][turn]
				var world := "%s %s" % [letters[path], name]
				for parts: Array in PARTS.map(func(part: String) -> Array: return [part]) if one_by_one else [PARTS]:
					var fine := _is_fine(how) or how == "missing"
					var beside := _is_beside(how)
					# Remises de ce qui se lit ou d'une copie, elles disent en plus la version de l'instance : le monde aurait l'air ancien, et la copie faite avant
					# de le jouer dans une ancienne version en dépend (Copies.at_risk).
					var stats := not fine and not beside and STATS in parts
					var version := Instances.LAST_OLD if path.is_empty() else Instances.version_of(path)
					var lost: Array = [] if fine or beside or name != "Six" or path == stay else parts.filter(func(part: String) -> bool: return not (part == STATS and how == "half"))
					var back := not fine and lost.size() < parts.size()
					var changed: Array = parts if how == "missing" else lost + ([STATS] if stats else [])
					plan("world files, %d" % turn, "%s, %s, %s" % [world, how, ", ".join(parts)], (["files"] if back else []) + ([] if lost.is_empty() else ["-broken"]), func() -> void:
						for part: String in parts:
							_break(folder.path_join(part), how), {"left": [] if lost.is_empty() else ["-broken"], "except": changed.map(func(part: String) -> String: return world + "/" + part), "then": func() -> void:
						for part: String in parts if beside else []:
							_is_back(folder.path_join(part), "%s %s" % [world, part])
						if stats and not STATS in lost:
							var now := Metadata.world_version(Metadata.read_stats(folder))
							check(now == version, "%s, damaged statistics (%s): the world is still a recent one: %s" % [world, how, now])})

	# Le jeu n'efface jamais ces deux-là : la dernière copie les a encore, ils sont donc perdus. Sauf si le monde a été repris d'une copie d'avant sa première partie.
	for path: String in letters:
		var both := ["joueur.json", "objets.json"].map(func(file: String) -> String: return "%s Un/%s" % [letters[path], file])
		plan("the player and the items are gone", "%s Un" % letters[path], ["-missing"], func() -> void:
			for file: String in ["joueur.json", "objets.json"]:
				_erase(_world(path, "Un").path_join(file)), {"left": ["-missing"], "except": both})
		plan("the player and the items are gone", "%s Quatre, never played yet" % letters[path], [], func() -> void:
			var folder := _world(path, "Quatre")
			Metadata.write_stats(folder, {"ouvertures": 0, "temps_de_jeu": 0.0})
			for file: String in ["joueur.json", "objets.json"]:
				_erase(folder.path_join(file)), {"except": ["joueur.json", "objets.json", STATS].map(func(file: String) -> String: return "%s Quatre/%s" % [letters[path], file])})

func _restores() -> void:
	for path: String in ["", old, tidy]:
		var letter: String = letters[path]
		var folder := _world(path, "Un")
		var home := folder.path_join("copies")
		if path == tidy:
			home = Folders.copies_root(_data_of(path)).path_join(Folders.known_copies(_data_of(path)).ids[ids[path]["Un"]])
		# Coupée pendant que l'ancien s'en va : il revient.
		plan("a restore cut before its end", letter, ["restore"], func() -> void:
			_make(home.path_join(".avant"))
			for name: String in ["joueur.json", "zones", "monde.json"]:
				_rename(folder.path_join(name), home.path_join(".avant").path_join(name)))
		# Coupée juste quand son dossier est vide : tout attend avec ses copies.
		plan("a restore cut while the folder is empty", letter, ["restore"], func() -> void:
			_make(home.path_join(".avant"))
			for name: String in Folders.names_in(folder, true) + Folders.names_in(folder):
				if name != "copies":
					_rename(folder.path_join(name), home.path_join(".avant").path_join(name)))
		# Coupée pendant que la copie prend sa place : elle est finie.
		plan("a restore cut while the copy comes", letter, ["restore"], func() -> void:
			for name: String in [".avant", ".neuf"]:
				_copy_folder(folder, home.path_join(name))
				_delete_folder(home.path_join(name).path_join("copies"))
			_write(home.path_join(".neuf/objets.json"), JSON.stringify({"format": 1, "rochers": [], "repris": true}))
			for name: String in ["animaux.bin", STATS]:
				_erase(home.path_join(".neuf").path_join(name))
			for name: String in ["eau", "zones"]:
				_delete_folder(home.path_join(".neuf").path_join(name))
			for name: String in ["joueur.json", "objets.json", "monde.json"]:
				_erase(folder.path_join(name)), {"except": [letter + " Un/objets.json"], "then": func() -> void:
			check(_json(folder.path_join("objets.json")).get("repris") == true and not DirAccess.dir_exists_absolute(home.path_join(".neuf")), letter + ": the copy is in place")})

# Une instance rangée en vrais dossiers, revenue à une version qui ne connaît pas les copies : elles restent à part, et la place qu'elles notent est celle d'avant.
# Une reprise coupée finit là où est le monde.
func _restores_there() -> void:
	# La note de ses copies perdue dans la même coupure de courant, ou son dossier rangé ailleurs depuis : un seul dossier de ce nom attend justement ces fichiers.
	# Un double fait dans l'explorateur a le même numéro, mais rien ne lui manque : ce n'est pas lui.
	# Une adresse changée à la main ne mène jamais hors de mondes/, ni dans un dossier de rangement.
	for how: String in ["zeros", "missing", "moved", "copied", "outside", "in a folder"]:
		var label := "a restore cut, and its folder or the note of its copies (%s)" % how
		var second := _world(tidy, "Deux")
		var twin := second + " - Copie"
		if how == "copied":
			_copy_folder(second, twin)
		var note := _stop_restore("Deux").path_join("copies.json")
		if how == "moved":
			_rename(second, tidy.path_join("mondes/D Deux"))
		elif how in ["outside", "in a folder"]:
			_write(note, JSON.stringify(_json(note).merged({"dossier": "../Dehors" if how == "outside" else "En famille"}, true)))
		elif how != "copied":
			_break(note, how)
		var fixed := Repair.fix(_look(label, ["restore"]))
		check(fixed.size() == 1 and fixed[0].done, "%s: %s" % [label, _told(fixed)])
		_check_worlds(label, _files(), ["copie-des-mondes/D Deux/"] + (["En famille/D Deux/"] if how == "moved" else []))
		if how in ["moved", "copied"]:
			var other := twin if how == "copied" else tidy.path_join("mondes/D Deux")
			check(["monde.json", "joueur.json", STATS].all(func(file: String) -> bool: return FileAccess.get_file_as_bytes(other.path_join(file)) == _was(second.path_join(file))), label + ": both halves are together, and nothing goes elsewhere")
		check(not DirAccess.dir_exists_absolute(tidy.path_join("Dehors")), label + ": nothing goes out of the worlds")
		_look(label + ": afterwards", [])
		if how == "copied":
			_delete_folder(twin)
		_read_by_game(label)
	# Vidé, dans une instance revenue à une version d'avant : il ne reste que ses copies, même quand sa reprise s'est coupée et que sa ligne est perdue.
	var emptied := _world(stay, "Quatre")
	_only_copies(emptied)
	var back := Repair.fix(_look("an older version, only the copies are left", ["empty"]))
	check(back.size() == 1 and back[0].done and FileAccess.get_file_as_bytes(emptied.path_join("joueur.json")) == _was(emptied.path_join("joueur.json")), "an older version, only the copies are left: it comes back: " + _told(back))
	_read_by_game("an older version, only the copies are left")
	_make(emptied.path_join("copies/.avant"))
	for part: String in ["animaux.bin", "eau", "joueur.json", "monde.json", "objets.json", STATS, "zones"]:
		_rename(emptied.path_join(part), emptied.path_join("copies/.avant").path_join(part))
	_edit_list(stay.path_join("worlds.json"), func(worlds: Array) -> void: worlds.assign(worlds.filter(func(line: Dictionary) -> bool: return line.name != "R Quatre")))
	Repair.fix(_look("an older version, a restore cut and its line gone", ["restore"]))
	_check_worlds("an older version, a restore cut and its line gone", _files(), [])
	_read_by_game("an older version, a restore cut and its line gone")
	var at := Copies.find(Instances.index_of(tidy), ids[tidy]["Trois"])
	check(not Copies.make(at.folder, at.item, "essai").is_empty(), "D Trois has a safety copy")
	check(Instances.arrange_worlds(tidy, "0.1.2.6") and Instances._note(tidy, {"version": "0.1.2.6"}), "back to a version without copies")
	Folders.forget_copies(tidy)
	var folder := _world(tidy, "Trois")
	var home := tidy.path_join("copie-des-mondes").path_join(Folders.known_copies(tidy).ids[ids[tidy]["Trois"]])
	check(folder.get_base_dir().get_file() != "Été" and FileAccess.file_exists(folder.path_join("monde.json")) and _json(home.path_join("copies.json")).dossier == "En famille/Été/D Trois", "its copies still say where it was, not where it is: %s" % folder)
	var before := _files()
	for how: String in ["cut before its end", "cut while the copy comes"]:
		_make(home.path_join(".avant"))
		if how == "cut before its end":
			for name: String in ["joueur.json", "zones", "monde.json"]:
				_rename(folder.path_join(name), home.path_join(".avant").path_join(name))
		else:
			_copy_folder(folder, home.path_join(".avant"))
			_make(home.path_join(".neuf"))
			for name: String in ["joueur.json", "monde.json"]:
				_rename(folder.path_join(name), home.path_join(".neuf").path_join(name))
		var fixed := Repair.fix(_look("an older version, a restore " + how, ["restore"]))
		var now := _files()
		var wrong := (before.keys() + now.keys()).filter(func(path: String) -> bool: return not _of_aside(path) and now.get(path) != before.get(path))
		check(fixed.size() == 1 and fixed[0].done and wrong.is_empty(), "an older version, a restore %s: the world is whole, where it is%s" % [how, "" if wrong.is_empty() else " — different: " + ", ".join(wrong)])
	# Sa ligne est perdue aussi : la fiche qui attend avec ses copies dit encore le nom de son dossier. Si elle ne se lit plus, c'est seulement dit.
	var list := tidy.path_join(folder.get_base_dir().get_file() + ".json" if folder.get_base_dir().get_file() != "mondes" else "worlds.json")
	for how: String in ["whole", "zeros"]:
		_edit_list(list, func(worlds: Array) -> void: worlds.assign(worlds.filter(func(line: Dictionary) -> bool: return line.name != "D Trois")))
		_make(home.path_join(".avant"))
		for name: String in ["joueur.json", "monde.json"]:
			_rename(folder.path_join(name), home.path_join(".avant").path_join(name))
		if how == "zeros":
			_break(home.path_join(".avant/monde.json"), how)
			_look("an older version, a restore cut, no line and no monde.json", ["-restore", "-seed"])
			continue
		Repair.fix(_look("an older version, a restore cut, and no line", ["restore"]))
		var now := _files()
		var wrong := before.keys().filter(func(path: String) -> bool: return base.path_join(path) != list and now.get(path) != before[path])
		check(wrong.is_empty() and _lines_at(list).any(func(line: Dictionary) -> bool: return line.id == ids[tidy]["Trois"] and line.folder == folder.get_file()), "an older version, a restore cut, and no line: it is whole, with its line%s" % ("" if wrong.is_empty() else " — different: " + ", ".join(wrong)))

# La date de ces fichiers ou de ces dossiers, en arrière : comme si tout s'était arrêté il y a longtemps.
func _age(paths: Array) -> void:
	if not paths.all(_in_trial):
		return
	if OS.has_feature("windows"):
		OS.execute("powershell.exe", ["-NoProfile", "-Command", "Get-Item -Force -LiteralPath '%s' | ForEach-Object { $_.LastWriteTime = (Get-Date).AddHours(-2) }" % "','".join(paths)])
	else:
		OS.execute("touch", ["-d", "2 hours ago"] + paths)
	check(paths.all(func(path: String) -> bool: return Time.get_unix_time_from_system() - FileAccess.get_modified_time(path) > 3600), "the leftovers are old")

# Une reprise coupée, puis le monde rejoué par une version qui ne la connaît pas (avant la 0.1.3.2) : ce qui attend est plus vieux que le monde.
func _played_since() -> void:
	for path: String in ["", old]:
		var folder := _world(path, "Un")
		var left := folder.path_join("copies").path_join(".avant" if path.is_empty() else ".neuf")
		plan("a restore cut, then played again", letters[path], ["-restore"], func() -> void:
			_make(left)
			_rename(folder.path_join("zones"), left.path_join("zones"))
			_age([left])
			_write_bytes(folder.path_join("zones/zone_0_0_0.bin"), _was(folder.path_join("zones/zone_0_0_0.bin"))), {"left": ["-restore"], "except": [letters[path] + " Un/"]})

# Un simple dossier d'instances où traînent des mondes n'en devient pas une : toutes celles qu'il contient disparaîtraient du launcher.
func _family() -> void:
	var box := Instances.root.path_join("Souvenirs")
	_copy_folder(_world(old, "Un"), box.path_join("mondes/V Un"))
	_only_said("worlds dropped in a folder of instances", ["-loose"])
	_make(Instances.root.path_join("Boite"))
	_rename(box, Instances.root.path_join("Boite/Souvenirs"))
	_write(Instances.root.path_join("Boite/worlds.json"), FileAccess.get_file_as_string(old.path_join("worlds.json")))
	_only_said("a list dropped higher up", ["-loose"])

# Une instance revenue exprès à une version plus ancienne le reste.
func _recent() -> void:
	var note := stay.path_join("instance.json")
	Metadata.write_stats(_world(stay, "Un"), {"version_ouverture": Launcher.current_version()})
	for played: String in ["0.1.2.6", Launcher.current_version()]:
		_write(stay.path_join("launcher/versions-jouees.json"), JSON.stringify([Launcher.current_version(), "0.1.3.1", played]))
		_break(note, "zeros")
		Repair.fix(_look("an instance back in an older version, its note lost", ["note"]))
		var version := str(_json(note).get("version"))
		check(version == played if played == "0.1.2.6" else not Folders.knows(version), "last played in %s: it stays in an older version: %s" % [played, version])

# Des mondes à des endroits étranges, après un geste dans l'explorateur.
func _odd_places() -> void:
	# De vrais dossiers qui ont perdu leurs deux notes : ses mondes, eux, sont encore dans des sous-dossiers.
	for how: String in ["zeros", "missing"]:
		_break(tidy.path_join("instance.json"), how)
		_break(tidy.path_join("mondes/dossier.json"), "missing")
		var found := _look("an instance without its two notes (%s)" % how, ["folder", "note"])
		var fixed := Repair.fix(found)
		check(fixed.all(func(each: Dictionary) -> bool: return each.done) and Folders.knows(str(_json(tidy.path_join("instance.json")).version)) and Repair.look().is_empty(), "an instance without its two notes (%s): it still has real folders: %s" % [how, _told(fixed)])
		_read_by_game("an instance without its two notes (%s)" % how)
	# Un dossier de monde nommé « zones », glissé dans un autre monde : Windows fond les deux.
	var into := _world(tidy, "Deux").path_join("zones")
	for file: String in ["monde.json", "joueur.json", STATS]:
		_copy(_world(tidy, "Trois").path_join(file), into.path_join(file))
	_only_said("a world mixed with the ground of another", ["-mixed"])

func _returns() -> void:
	for path: String in ["", old]:
		var data := _data_of(path)
		var letter: String = letters[path]
		var list := data.path_join("worlds.json")
		var noted := data.path_join("launcher/retour.json")
		var lines := {}
		for line: Dictionary in _lines_at(list):
			line.reglage_recent = "gardé"
			lines[line.id] = line
		var note := JSON.stringify({"version": "0.0.5.10", "lignes": lines, "mondes": {}, "choix": [], "programme": 0})
		# La liste se lit : son launcher s'en occupe.
		plan("a game waiting to be read again", letter, [], _write.bind(noted, note))
		plan("a game waiting, and a world without its line", letter, ["-waiting"], func() -> void:
			_write(noted, note)
			_edit_list(list, func(worlds: Array) -> void: worlds.remove_at(0)), {"left": ["-waiting"], "changed": [letter + " Un"]})
		# Elle ne se lit plus : les lignes notées servent en premier.
		plan("a game waiting, and a damaged list", letter, ["list"], func() -> void:
			_write(noted, note)
			_break(list, "zeros"), {"then": func() -> void:
			check(_lines_at(list).any(func(line: Dictionary) -> bool: return line.get("reglage_recent") == "gardé"), letter + ": the noted lines come back whole")})
		plan("the note of the return, only its .tmp", letter, ["return"], _write.bind(noted + ".tmp", note), {"then": func() -> void:
			check(FileAccess.get_file_as_string(noted) == note, letter + ": the note is back")})

# Chacun de son côté : les sous-dossiers, les réglages, la bibliothèque du launcher, les fiches des dossiers.
func _small_files() -> void:
	for each: Array in _mix(["", old], _hows()):
		var path: String = each[1]
		var file := _data_of(path).path_join("mondes-dossiers.json")
		plan("small files, %d" % each[0], "%s sub-folders, %s" % [_short(path), each[2]], [] if _is_fine(each[2]) else ["subfolders"], _break.bind(file, each[2]), {"then": _is_back.bind(file, _short(path) + " sub-folders") if _is_beside(each[2]) else Callable()})
	for each: Array in _mix(["", old, tidy], _hows()):
		var path: String = each[1]
		var how: String = each[2]
		var files: Array = Instances.SettingsFiles.PLACES.keys().map(func(name: String) -> String: return _settings_file(path, _data_of(path), name))
		plan("small files, %d" % each[0], "%s settings, %s" % [_short(path), how], [] if _is_fine(how) else ["settings"], func() -> void:
			for file: String in files:
				_break(file, how), {"then": func() -> void:
			for file: String in files:
				var now: Variant = _json(file)
				if _is_beside(how):
					_is_back(file, file.get_file())
				elif not _is_fine(how):
					check(now is Dictionary and (how in ["empty", "zeros"] or now.get("a_premier") == 1.0) and (not file.ends_with("controles.json") or now.is_empty() or now.get("version") == 6.0), "%s %s: what is readable stays: %s" % [file.get_file(), how, now])})
		# D'une autre façon que les réglages.
		how = _hows()[(_hows().find(how) + 1) % _hows().size()]
		var library := _data_of(path).path_join("launcher/bibliotheque.json")
		plan("small files, %d" % each[0], "%s library, %s" % [_short(path), how], [] if _is_fine(how) else ["launcher"], _break.bind(library, how), {"then": _is_back.bind(library, _short(path) + " library") if _is_beside(how) else Callable()})
	for name: String in ["En famille/dossier.json", "dossier.json"]:
		for each: Array in _mix([tidy, stay], _hows()):
			var path: String = each[1]
			var how: String = each[2]
			var file := path.path_join("mondes").path_join(name)
			var label := "%s %s, %s" % [letters[path], name, how]
			if how == "tmp" and path == tidy and name.contains("/"):
				# Dans de vrais dossiers, le jeu reprend lui-même celui d'à côté ; mais sans la fiche de « mondes », ses mondes n'auraient pas l'air rangés.
				plan("small files, %d" % each[0], label, [], _break.bind(file, how), {"except": [path.get_file() + "/mondes/" + name]})
				continue
			plan("small files, %d" % each[0], label, [] if _is_fine(how) else ["folder"], _break.bind(file, how), {"except": [] if _is_beside(how) else [path.get_file() + "/mondes/" + name], "then": func() -> void:
				check(not name.contains("/") or _json(file).get("protege") == true, label + ": still protected")})
	for path: String in ["", old, tidy]:
		var played := _data_of(path).path_join("launcher/versions-jouees.json")
		plan("played versions cut, a damaged brush", _short(path), ["launcher"], _write.bind(played, "[\"0.1.2.6\",\"0.1.3"), {"then": func() -> void: check(_json(played) == ["0.1.2.6"], _short(path) + ": the whole ones stay")})
	var brush := tidy.path_join("parametres/pinceaux/pinceaux-enregistres/Pentes/Douce.json")
	plan("played versions cut, a damaged brush", "Dossiers, a brush", ["settings"], func() -> void:
		_write(brush, JSON.stringify({"forme": "pente", "nom": "Douce", "taille": 3}, "\t"))
		_break(brush, "half"), {"then": func() -> void: check(_json(brush).get("forme") == "pente", "its shape is still known")})
	_write(brush, JSON.stringify({"forme": "pente", "nom": "Douce", "taille": 3}, "\t"))
	_look("a saved brush", [])

func _folders() -> void:
	for path: String in [tidy, stay]:
		var letter: String = letters[path]
		var file := path.path_join("mondes/En famille/dossier.json")
		# Coupé après « protege » : ce qu'il disait.
		plan("folder cut after its protection", letter, ["folder"], func() -> void:
			var text := JSON.stringify({"avant": {}, "format": 1, "protege": false, "versions_securisees": "oui"}, "\t", true)
			_write(file, text.left(text.find("\"versions_") + 3)), {"except": [path.get_file() + "/mondes/En famille/dossier.json"], "then": func() -> void:
			check(_json(file).get("protege") == false, letter + ": its protection is known, nothing is added")})
	plan("the top note is missing", "D", ["folder"], _break.bind(tidy.path_join("mondes/dossier.json"), "missing"), {"except": ["Dossiers/mondes/dossier.json"]})
	# Ce que le jeu refait seul : rien à dire, et il le refait (_read_by_game).
	for how: String in ["half", "missing", "tmp"]:
		for name: String in ["worlds.json", "mondes-versions.json"]:
			plan("real folders, %s: the game does it" % how, "D " + name, [], _break.bind(tidy.path_join(name), how))
	# Vidés, mais leurs dossiers sont encore là : l'un dans un sous-dossier, l'autre dans la liste.
	plan("real folders: only the copies are left", "D", ["-empty", "-empty"], func() -> void:
		var at := Copies.find(Instances.index_of(tidy), ids[tidy]["Trois"])
		check(not Copies.make(at.folder, at.item, "essai").is_empty(), "D Trois has a safety copy")
		for name: String in ["Un", "Trois"]:
			_only_copies(_world(tidy, name)), {"left": ["-empty", "-empty"], "except": ["D Un/", "D Trois/"], "changed": ["D Un", "D Trois"]})
	# Posé à côté de « mondes » (0.1.3.7) : il y revient, sous son nom. Sorti de l'instance, il n'est plus là pour personne.
	plan("real folders: a world left", "D", ["misplaced"], _rename.bind(_world(tidy, "Six"), tidy.path_join("D Six ailleurs")))
	plan("real folders: a world gone", "D", ["-lost"], _rename.bind(_world(tidy, "Six"), Instances.root.path_join("D Six ailleurs")), {"left": ["-lost"], "except": ["D Six/"], "changed": ["D Six"]})

# Tué pendant qu'il remplaçait un fichier, il ne reste que celui d'à côté : ceux-là, le jeu et le launcher les reprennent eux-mêmes (Folders.read). Rien à dire.
func _by_itself() -> void:
	var home: String = tidy.path_join("copie-des-mondes").path_join(Folders.known_copies(tidy).ids[ids[tidy]["Un"]])
	var files := [tidy.path_join("mondes/En famille/dossier.json"), _world(tidy, "Un").path_join("monde.json"), _world(tidy, "Deux").path_join("monde.json"), home.path_join("copies.json"),
		stay.path_join("mondes-places.json"), old.path_join("instance.json"), tidy.path_join("instance.json"), stay.path_join("instance.json")]
	for file: String in files + [tidy.path_join("worlds.json"), tidy.path_join("mondes-versions.json")]:
		_break(file, "tmp")
	_look("only their .tmp, what the game takes back itself", [])
	# Folders.read n'y croit qu'au bout de 5 s.
	_age(files.map(func(file: String) -> String: return file + ".tmp"))
	check([old, tidy, stay].all(func(path: String) -> bool: return Instances.is_instance(path)) and Layout.settled(stay, "0.1.3.3"), "only their .tmp: the launcher knows them all")
	_read_all()
	for file: String in files:
		_is_back(file, "only its .tmp: " + file.trim_prefix(Instances.root + "/"))
	_read_by_game("only their .tmp")

func _plans() -> void:
	var note := stay.path_join("mondes-places.json")
	check(FileAccess.file_exists(note) and _json(note).has("pret"), "an instance back in an older version keeps its plan")
	for how: String in ["half", "zeros"]:
		plan("the plan, " + how, "R", ["arrange", "plan"], _break.bind(note, how), {"except": ["Retour/"], "then": func() -> void:
			check(_json(note) is Dictionary and _json(note).has("pret"), "the plan %s: ready again" % how)})
	plan("a damaged plan and its .tmp", "R", ["plan"], _break.bind(note, "half + tmp"), {"then": _is_back.bind(note, "the plan")})
	plan("an arrangement stopped on the way", "R", ["arrange"], func() -> void:
		var data: Dictionary = _json(note)
		data.erase("pret")
		_write(note, JSON.stringify(data, "\t")), {"except": ["Retour/"]})
	# Pas encore commencé : pas une panne, mais à mettre à jour (0.1.3.7) : ses mondes et ses réglages.
	Instances._note(old, {"version": Launcher.current_version()})
	var found := _look("not arranged yet", ["update", "update"])
	check(found.all(func(each: Dictionary) -> bool: return each.kind == Repair.UPDATE), "not arranged yet: it is not a failure")

func _notes() -> void:
	for how: String in ["missing", "zeros", "half", "zeros + tmp"] + (["empty"] if one_by_one else []):
		for path: String in [old, tidy, stay]:
			var file := path.path_join("instance.json")
			var before: Dictionary = _json(file)
			plan("instance.json, " + how, _short(path), ["note"], _break.bind(file, how), {"then": func() -> void:
				var now: Dictionary = _json(file)
				check(Instances.is_instance(path) and Launcher.valid_version(str(now.get("version", ""))) and now.get("rangement") == 1.0 and Folders.knows(now.version) == Folders.knows(before.version), "%s is an instance: %s" % [_short(path), now])})
	# « Mon jeu » reste « Mon jeu ».
	var mine := Instances.default_instance()
	plan("Mon jeu, its note damaged", "Mon jeu", ["note"], func() -> void:
		_make(mine.path_join("mondes/Rangés"))
		_break(mine.path_join("instance.json"), "zeros"), {"then": func() -> void:
		check(Instances.old_worlds_answer() == "choisis", "« Mon jeu »: the question of the old worlds is not asked again")
		check(mine.get_file() == "Mon jeu" and Instances.default_instance() == mine, "it is still the default instance")})
	# Rien ne dit plus sa version, et elle a des mondes : pas inventée, le launcher les copie avant de les ouvrir.
	var fresh := Instances.root.path_join("Souvenirs/Neuve")
	plan("an instance that never told its version", "Neuve", ["note"], func() -> void:
		_make(fresh.path_join("mondes/Rangés"))
		_break(fresh.path_join("instance.json"), "zeros"), {"then": func() -> void:
		check(Instances.is_instance(fresh) and Instances.unsure(fresh), "its version is not made up: %s" % _json(fresh.path_join("instance.json")))})
	# Sans sa note, et sa liste est abîmée aussi : les deux d'un coup.
	plan("no note, and its list damaged", "Vieille", ["list", "note"], func() -> void:
		_break(old.path_join("instance.json"), "missing")
		_break(old.path_join("worlds.json"), "zeros"))
	# Un dossier du joueur n'est pas une instance.
	_write(Instances.root.path_join("Mes photos/mondes/image.txt"), "bonjour")
	_write(Instances.root.path_join("Mes photos/parametres/lisez-moi.txt"), "bonjour")
	_look("a folder of the player", [])

# Des adresses très longues, dans une instance jamais ouverte (sans son lien) : la copie d'avant est alors à part, là où Windows sait la lire, et son adresse est
# dans le texte. Plus longues encore : seulement dit.
func _deep() -> void:
	var links := common.path_join("launcher").path_join(Instances.LINKS)
	_rename(links, links + "-")
	var short := Instances.root.path_join("A")
	var from := _world(tidy, "Six")
	var zone := "zones/zone_-1_0_%d.bin" % (letters[tidy].unicode_at(0) * 10 + 5)
	for more: int in [0, 1]:
		_write(short.path_join("instance.json"), JSON.stringify({"version": Launcher.current_version(), "rangement": 1}))
		_write(short.path_join("mondes/dossier.json"), "{\"format\": 1}")
		var room := Folders.ROOM + more - short.length() - "/mondes///Loin".length()
		var folder := short.path_join("mondes/%s/%s/Loin" % ["a".repeat(room / 2), "b".repeat(room - room / 2)])
		_copy_folder(from, folder)
		_break(folder.path_join(zone), "zeros + tmp")
		var damaged := FileAccess.get_file_as_bytes(folder.path_join(zone))
		var fixed := Repair.fix(_look("an address of %d letters" % folder.length(), ["files"] if more == 0 else ["-deep"]))
		if more == 0:
			check(fixed.size() == 1 and fixed[0].done and FileAccess.get_file_as_bytes(folder.path_join(zone)) == _was(from.path_join(zone)), "a long address: repaired: " + _told(fixed))
			var copies := _files(false, Repair.kept)
			check(copies.values().has(damaged) and copies.keys().all(func(path: String) -> bool: return (base + "/" + path).length() <= Folders.DEEPEST), "a long address: its copy is kept, where Windows can read it")
			check(FileAccess.get_file_as_string(Repair.kept.path_join("A LIRE.txt")).contains("Loin\\" + zone.replace("/", "\\")), "a long address: the text says where it was")
		else:
			check(fixed.is_empty() and FileAccess.get_file_as_bytes(folder.path_join(zone)) == damaged, "too long: not touched")
		_delete_folder(short)
	_rename(links + "-", links)

# Des adresses courtes, comme sur un vrai PC : le dossier du projet allonge toutes celles d'ici, et bien des copies partiraient dans « adresses-longues ».
func _short_paths() -> void:
	var there := [old, tidy, stay, letters, healthy, known, ids, trial]
	var name := "r%d" % OS.get_process_id()
	ids = {}
	_point_at(ProjectSettings.globalize_path(Essais.dossier(name)), "app_userdata", "v/i")
	_build()
	plan("short addresses", "", _sorted(ALL + ["empty", "plan", "return", "subfolders", "-seed"]), func() -> void:
		_break_all()
		_only_copies(_world("", "Quatre"))
		_break(stay.path_join("mondes-places.json"), "zeros")
		_break(old.path_join("mondes-dossiers.json"), "zeros")
		_break(_world(tidy, "Deux").path_join("monde.json"), "zeros")
		_write(old.path_join("launcher/retour.json.tmp"), "{\"lignes\": {}}"), {"left": ["-seed"], "except": ALL_EXCEPT + ["D Deux/monde.json"], "changed": ["D Deux"]})
	for path: String in letters:
		plan("short addresses, instance.json", _short(path), ["note"] if not path.is_empty() else [], _break.bind(path.path_join("instance.json"), "zeros") if not path.is_empty() else func() -> void: pass)
	_run_plans()
	Essais.effacer(name)
	_point_at(there[7])
	old = there[0]
	tidy = there[1]
	stay = there[2]
	letters = there[3]
	healthy = there[4]
	known = there[5]
	ids = there[6]

# Des fichiers tenus par un vrai programme, pour lui seul ; à rendre (_let_go). Windows seulement : ailleurs, un fichier ouvert se lit et se remplace.
func _grab(files: Array) -> int:
	var ready := trial.path_join("tenu.txt")
	var program := OS.create_process("powershell.exe", ["-NoProfile", "-Command", "$a = @(%s) | ForEach-Object { [IO.File]::Open($_, 'Open', 'ReadWrite', 'None') }; Set-Content -LiteralPath '%s' ok; Start-Sleep 60" % [", ".join(files.map(func(file: String) -> String: return "'%s'" % file)), ready]])
	var start := Time.get_ticks_msec()
	while not FileAccess.file_exists(ready) and Time.get_ticks_msec() - start < 20000:
		await process_frame
	_erase(ready)
	return program

func _let_go(program: int, files: Array) -> void:
	if program > 0:
		OS.kill(program)
	# Windows ne les lâche qu'un instant après.
	while OS.is_process_running(program) or files.any(func(file: String) -> bool: return FileAccess.open(file, FileAccess.READ) == null):
		await process_frame

# Tenus par un autre programme : ce n'est pas une panne.
func _held() -> void:
	if not OS.has_feature("windows"):
		return
	var files := [common.path_join("worlds.json"), _world(tidy, "Un").path_join("joueur.json")]
	var program := await _grab(files)
	var found := Repair.look()
	check(_kinds(found) == ["-held", "-held"], "held by another program: " + _told(found))
	await _let_go(program, files)
	_look("free again", [])
	# Le brouillon tenu juste avant de prendre sa place : la liste d'avant est toujours là.
	var list := common.path_join("worlds.json")
	_write(list + Repair.DRAFT, "{}")
	program = await _grab([list + Repair.DRAFT])
	var wrong := Repair._put({"do": "put", "to": list, "from": list + Repair.DRAFT}) if _in_trial(list) else ""
	check(not wrong.is_empty(), "a draft held by another program: said")
	_is_back(list, "a draft held by another program")
	await _let_go(program, [list + Repair.DRAFT])
	_reset()

# Ce qui devait être réparé ne se voit plus au moment du clic : rien n'est fait, et ce n'est jamais dit « réparé ».
func _never_said() -> void:
	var list := common.path_join("worlds.json")
	var note := old.path_join("instance.json")
	_break(_world(old, "Un").path_join("joueur.json"), "zeros")
	var found := Repair.look()
	_write(note, JSON.stringify(_json(note).merged({"rangement": 2}, true)))
	var before := _files()
	var fixed := Repair.fix(found)
	check(fixed.size() == 1 and not fixed[0].done and _files() == before, "arranged by a later launcher in the meantime: " + _told(fixed))
	_reset()
	if not OS.has_feature("windows"):
		return
	# Sa liste, puis sa fiche, tenues par un autre programme.
	for held: String in [list, note]:
		_edit_list(list, func(worlds: Array) -> void: worlds.remove_at(0))
		_break(_world(old, "Un").path_join("joueur.json"), "zeros")
		found = Repair.look()
		before = _files()
		var program := await _grab([held])
		fixed = Repair.fix(found)
		await _let_go(program, [held])
		var there := "OrbMeka" if held == list else "Vieille"
		var wrong := fixed.filter(func(each: Dictionary) -> bool: return each.done == (each.where == (Instances.MAIN if held == list else "Vieille")))
		check(fixed.size() == 2 and wrong.is_empty(), "%s held at the time of the click: not said to be repaired: %s" % [there, _told(fixed)])
		check(FileAccess.get_file_as_bytes(held) == before[held.trim_prefix(base + "/")], "%s held at the time of the click: not changed" % there)
		check(Repair.fix(Repair.look()).all(func(each: Dictionary) -> bool: return each.done) and Repair.look().is_empty(), "%s free again: repaired" % there)
		_reset()

# Rien ne change sans sa copie d'avant : un fichier récrit entre cette copie et la réparation reste, et une étape inconnue ne se fait pas.
func _only_kept() -> void:
	var file := _world("", "Un").path_join("joueur.json")
	for name: String in ["joueur.json", "joueur.json.tmp"]:
		_break(file, "zeros")
		Repair.stop_before = func(step: Dictionary) -> bool:
			_write(step.to.get_base_dir().path_join(name), "{\"position\": [9]}")
			return false
		var fixed := Repair.fix(Repair.look())
		Repair.stop_before = Callable()
		check(fixed.size() == 1 and not fixed[0].done and FileAccess.get_file_as_string(file.get_base_dir().path_join(name)) == "{\"position\": [9]}", "%s written by someone else at the last moment: not touched: %s" % [name, _told(fixed)])
		_reset()
	var home := _world("", "Un").path_join("copies/.avant")
	_make(home)
	_rename(file, home.path_join("joueur.json"))
	Repair.stop_before = func(step: Dictionary) -> bool:
		_write(step.folder.path_join("zones/zone_9_9_9.bin"), "neuve")
		return false
	var fixed := Repair.fix(Repair.look())
	Repair.stop_before = Callable()
	check(fixed.size() == 1 and not fixed[0].done and FileAccess.file_exists(home.path_join("joueur.json")) and FileAccess.file_exists(_world("", "Un").path_join("zones/zone_9_9_9.bin")), "a file that was not there before the copy: not touched: " + _told(fixed))
	# Le monde est parti ailleurs entre la copie et la réparation : son ancien dossier ne revient pas, vide.
	for gone: String in ["joueur.json", "monde.json"]:
		_reset()
		var folder := file.get_base_dir()
		_break(folder.path_join(gone), "zeros" if gone == "joueur.json" else "missing")
		Repair.stop_before = func(_step: Dictionary) -> bool:
			_rename(folder, folder + " parti")
			return false
		fixed = Repair.fix(Repair.look())
		Repair.stop_before = Callable()
		check(fixed.size() == 1 and not fixed[0].done and not DirAccess.dir_exists_absolute(folder), "a world gone at the last moment (%s): nothing is written where it was: %s" % [gone, _told(fixed)])
	check(not str(Callable(Repair, "_keep").call(Repair._place(""), [{"where": "", "steps": [{"do": "?", "to": file}]}], {"number": 1, "places": []}, {})).is_empty(), "a step it does not know is refused")

# Un autre programme (antivirus, sauvegarde) tient ce que Réparer remplace, ou ce qu'il vient d'écrire.
func _busy() -> void:
	if not OS.has_feature("windows"):
		return
	var file := _world("", "Un").path_join("joueur.json")
	_break(file, "zeros")
	var damaged := FileAccess.get_file_as_bytes(file)
	var other := FileAccess.open(file, FileAccess.READ)
	var fixed := Repair.fix(Repair.look())
	other = null
	check(fixed.size() == 1 and not fixed[0].done and FileAccess.get_file_as_bytes(file) == damaged and not FileAccess.file_exists(file + Repair.DRAFT), "the old one is held: it stays, and no draft is left: " + _told(fixed))
	fixed = Repair.fix(Repair.look())
	check(fixed.size() == 1 and fixed[0].done, "then repaired: " + _told(fixed))
	_is_back(file, "the old one is free again")
	_reset()
	var list := common.path_join("worlds.json")
	var note := Instances.default_instance().path_join("instance.json")
	for target: String in [file, list, note]:
		_break(target, "half")
		if target == file:
			_break(target, "zeros")
		var thread := Thread.new()
		thread.start(_hold_draft.bind(target + Repair.DRAFT))
		fixed = Repair.fix(Repair.look())
		var seen_it: bool = thread.wait_to_finish()
		check(seen_it and fixed.size() == 1 and fixed[0].done and FileAccess.file_exists(target) and Repair.look().is_empty(), "%s: its draft is held for a moment, it is there all the same: %s" % [target.get_file(), _told(fixed)])
	check(Instances.default_instance() == note.get_base_dir(), "« Mon jeu » is still the same")
	_read_by_game("a draft held for a moment")

# Un autre fil ouvre le brouillon dès qu'il existe, et le garde un moment.
func _hold_draft(path: String) -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 10000:
		var file := FileAccess.open(path, FileAccess.READ) if FileAccess.file_exists(path) else null
		if file != null:
			OS.delay_msec(400)
			return true
	return false

# Un reste d'il y a longtemps à côté du fichier, puis une copie de sécurité plus récente : c'est elle qui revient.
func _newest() -> void:
	var folder := _world("", "Un")
	var file := folder.path_join("joueur.json")
	for end: String in [".tmp", Repair.DRAFT]:
		_write(file + end, "{\"tresors\": 1}")
		_age([file + end])
		_write(file, "{\"tresors\": 500}")
		var at := Copies.find(common.path_join("worlds.json"), ids[""]["Un"])
		check(not Copies.make(at.folder, at.item, "essai").is_empty(), "a copy of today")
		_break(file, "zeros")
		Repair.fix(_look("an old %s, a newer copy" % end, ["files"]))
		check(FileAccess.get_file_as_string(file) == "{\"tresors\": 500}", "an old %s, a newer copy: the newest comes back: %s" % [end, FileAccess.get_file_as_string(file)])
		_reset()
	# Sans copie, il vaut mieux que rien.
	file = _world("", "Six").path_join("joueur.json")
	_write(file + ".tmp", "{\"tresors\": 1}")
	_break(file, "zeros")
	Repair.fix(_look("an old .tmp, no copy", ["files"]))
	check(FileAccess.get_file_as_string(file) == "{\"tresors\": 1}", "an old .tmp, no copy: better than nothing")

# Un seul à la fois dans le même endroit, le dossier OrbMeka compris.
func _alone() -> void:
	var list := common.path_join("worlds.json")
	var mine := common.path_join("launcher/rangement-%d.txt" % OS.get_process_id())
	var theirs := common.path_join("launcher/rangement-4242.txt")
	_break(list, "half")
	var before := _files()
	var found := Repair.look()
	_write(theirs, "")
	Repair.running = func() -> Dictionary: return {4242: "orbmeka.exe"}
	var fixed := Repair.fix(found)
	check(fixed.size() == 1 and not fixed[0].done and FileAccess.get_file_as_bytes(list) == before["OrbMeka/worlds.json"], "another OrbMeka repairs there: nothing is done: " + _told(fixed))
	Repair.running = func() -> Dictionary: return {}
	if OS.has_feature("windows"):
		_write(theirs, "")
		var program := await _grab([theirs])
		fixed = Repair.fix(found)
		await _let_go(program, [theirs])
		check(fixed.size() == 1 and not fixed[0].done and FileAccess.get_file_as_bytes(list) == before["OrbMeka/worlds.json"], "its file is held: nothing is done: " + _told(fixed))
	# Fermé depuis : son fichier ne compte plus.
	var kept := {"mine": false}
	Repair.stop_before = func(_step: Dictionary) -> bool:
		kept.mine = FileAccess.file_exists(mine)
		return false
	fixed = Repair.fix(Repair.look())
	Repair.stop_before = Callable()
	check(fixed.size() == 1 and fixed[0].done and kept.mine and not FileAccess.file_exists(mine), "the OrbMeka folder is reserved while it is repaired, then given back: " + _told(fixed))

# 0.1.3.11 (#495) : « Réparer » n'est plus dans le jeu : c'est OrbMeka Bureau qui se met à jour, et il est dit où.
func _told_to_update(found: Array) -> void:
	check(found.all(func(each: Dictionary) -> bool: return each.why.ends_with(Repair.UPDATE_DESK) and not (each.words + each.why).contains("launcher")), "it says where OrbMeka Bureau is updated: " + _told(found))

func _not_touched() -> void:
	var list := old.path_join("worlds.json")
	var file := old.path_join("instance.json")
	_break(list, "half")
	var note: Dictionary = _json(file)
	_write(file, JSON.stringify(note.merged({"rangement": 2}, true)))
	_told_to_update(_look("arranged by a later launcher", ["-newer"]))
	_write(file, "{\"creation\": \"x\", \"rangement\": 2, \"vers")
	_told_to_update(_look("arranged by a later launcher, its note cut", ["-newer"]))
	# Une version du jeu plus récente (reparer_recente_test.gd), dont la fiche a perdu le numéro de son organisation : peut-être un plus grand.
	_write(file, "{\"creation\": \"x\", \"version\": \"9.9.9\", \"range")
	var later := _look("in a later version of the game, arranged we do not know how", ["-newer"])
	_told_to_update(later)
	check(later.all(func(each: Dictionary) -> bool: return each.words.contains("9.9.9")), "its version is said")
	_only_said("in a later version of the game, arranged we do not know how", ["-newer"])
	_reset()
	# Ouverte ailleurs, ou en train de jouer.
	_break(list, "half")
	_write(old.path_join("launcher/ouverte-4242.txt"), "")
	Repair.running = func() -> Dictionary: return {4242: "orbmeka.exe"}
	_look("open in another window", ["-open"])
	Repair.running = func() -> Dictionary: return {4242: "notepad.exe"}
	_look("its program is closed", ["list"])
	_erase(old.path_join("launcher/ouverte-4242.txt"))
	_write(old.path_join("launcher/partie-en-cours.json"), JSON.stringify({"programme": 777}))
	Repair.running = func() -> Dictionary: return {777: "orbmeka.exe"}
	_look("someone plays there", ["-open"])
	_reset()
	# Ouverte entre le regard et le clic : rien n'est fait.
	_break(list, "half")
	var found := Repair.look()
	Repair.running = func() -> Dictionary: return {4242: "orbmeka.exe"}
	_write(old.path_join("launcher/retour-en-cours.json"), JSON.stringify({"programme": 4242}))
	var before := _files()
	var fixed := Repair.fix(found)
	check(fixed.size() == 1 and not fixed[0].done and _files() == before, "opened in the meantime: nothing is done: " + _told(fixed))
	# Son dossier est parti entre-temps.
	_reset()
	_break(list, "half")
	found = Repair.look()
	_rename(old, old + " partie")
	fixed = Repair.fix(found)
	check(fixed.size() == 1 and not fixed[0].done, "gone in the meantime: " + _told(fixed))
	_rename(old + " partie", old)
	_reset()
	# Un autre OrbMeka ouvert, on ne sait où : le dossier OrbMeka attend. Dans une instance : elle seule attend.
	_break(common.path_join("worlds.json"), "half")
	Repair.running = func() -> Dictionary: return {999: "orbmeka.exe"}
	_look("another OrbMeka is open somewhere", ["-open"])
	_write(tidy.path_join("launcher/ouverte-999.txt"), "")
	_look("another OrbMeka is open in an instance", ["-open", "list"])
	_reset()
	# En train de s'écrire.
	_break(common.path_join("worlds.json"), "tmp")
	Repair.young = 60.0
	_look("a list being written right now", ["-held"])
	_reset()
	# Une instance dans une autre.
	_copy_folder(old, tidy.path_join("Vieille"))
	_look("an instance inside another", ["inside"])

# Plusieurs pannes, partout.
func _break_all() -> void:
	_break(common.path_join("worlds.json"), "half")
	_break(_world("", "Un").path_join("monde.json"), "zeros")
	_break(_world("", "Deux").path_join("joueur.json"), "tmp")
	_break(common.path_join("parametres/video.json"), "half")
	_break(old.path_join("mondes-securises.json"), "tmp")
	_break(old.path_join("instance.json"), "half")
	_break(_world(old, "Un").path_join("zones/zone_0_0_0.bin"), "half")
	_break(_world(tidy, "Quatre").path_join("monde.json"), "half")
	_break(tidy.path_join("mondes/En famille/dossier.json"), "zeros")
	_break(tidy.path_join("launcher/bibliotheque.json"), "half")
	var home: String = _world(old, "Quatre").path_join("copies/.avant")
	_make(home)
	_rename(_world(old, "Quatre").path_join("objets.json"), home.path_join("objets.json"))
	var data: Dictionary = _json(stay.path_join("mondes-places.json"))
	data.erase("pret")
	_write(stay.path_join("mondes-places.json"), JSON.stringify(data, "\t"))

const ALL := ["arrange", "base", "base", "files", "files", "folder", "launcher", "list", "list", "note", "restore", "settings"]
const ALL_EXCEPT := ["P Un/monde.json", "D Quatre/monde.json", "En famille/dossier.json", "Retour/"]

func _together() -> void:
	plan("twelve failures at once", "", ALL, _break_all, {"except": ALL_EXCEPT, "then": func() -> void:
		var note := FileAccess.get_file_as_string(Repair.kept.path_join("A LIRE.txt"))
		check([Instances.MAIN, "Vieille", "Dossiers", "Retour"].all(func(name: String) -> bool: return note.contains(name)), "the text beside the copies says which place each number is")})
	_run_plans()
	# Seulement ce qui est demandé.
	_break_all()
	var fixed := Repair.fix(Repair.look().filter(func(each: Dictionary) -> bool: return each.id.contains("|settings|")))
	check(fixed.size() == 1 and fixed[0].done and _kinds(Repair.look()).size() == ALL.size() - 1, "only what was asked is repaired")

# Arrêtée avant chaque écriture, l'une après l'autre : rien de pire, et la suivante finit.
func _stops() -> void:
	var at := 0
	while at < 80:
		_break_all()
		var broken := _files()
		var left := {"steps": at}
		Repair.stop_before = func(_step: Dictionary) -> bool:
			left.steps -= 1
			return left.steps < 0
		Repair.fix(Repair.look())
		Repair.stop_before = Callable()
		var now := _files()
		var worse := broken.keys().filter(func(path: String) -> bool: return _is_world_file(path) and now.get(path) != broken[path] and now.get(path) != healthy.get(path) and not ALL_EXCEPT.any(func(part: String) -> bool: return path.contains(part)))
		check(worse.is_empty(), "stopped after %d writes: nothing is worse%s" % [at, "" if worse.is_empty() else " — " + ", ".join(worse)])
		Repair.fix(Repair.look())
		_check_worlds("stopped after %d writes, then finished" % at, _files(), ALL_EXCEPT)
		var again := Repair.look()
		check(again.is_empty(), "stopped after %d writes: the next one finishes%s" % [at, "" if again.is_empty() else " — " + _told(again)])
		_read_by_game("stopped after %d writes" % at)
		if left.steps >= 0:
			break
		# Chaque arrêt avec « tout », un sur sept sinon.
		at += 1 if one_by_one else 7
	check(at > 8, "stopped at every write (%d)" % at)
	# Coupé entre les deux temps d'un remplacement : il ne reste que le brouillon.
	for file: String in [common.path_join("worlds.json"), _world("", "Un").path_join("joueur.json"), _world(tidy, "Six").path_join("monde.json"), tidy.path_join("mondes/En famille/dossier.json"), old.path_join("parametres/video.json")]:
		_rename(file, file + Repair.DRAFT)
	var fixed := Repair.fix(Repair.look())
	check(fixed.size() == 5 and fixed.all(func(each: Dictionary) -> bool: return each.done), "cut while replacing: the drafts take their place: " + _told(fixed))
	_check_worlds("cut while replacing", _files(), [])
	_read_by_game("cut while replacing")

# Un vrai programme, vraiment tué pendant qu'il répare.
func _killed() -> void:
	var said := trial.path_join("a/parti.txt")
	for wait: int in [150, 500, 1000, 1600] if one_by_one else [700]:
		_break_all()
		var program := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", MYSELF, "--", "_child", trial])
		var start := Time.get_ticks_msec()
		while not FileAccess.file_exists(said) and Time.get_ticks_msec() - start < 30000:
			await process_frame
		check(FileAccess.file_exists(said), "the other program repairs")
		OS.delay_msec(wait)
		# Pas parti, il n'a pas de numéro ; sous Linux, « -1 » les arrêterait tous.
		if program > 0:
			OS.kill(program)
		while OS.is_process_running(program):
			await process_frame
		OS.delay_msec(200)
		_erase(said)
		var left := Repair.look()
		var fixed := Repair.fix(left)
		check(left.size() > 0 and left.size() < ALL.size() + (1 if wait < 500 else 0) and fixed.all(func(each: Dictionary) -> bool: return each.done), "killed after %d ms, %d left: all repaired" % [wait, left.size()])
		_check_worlds("killed after %d ms" % wait, _files(), ALL_EXCEPT)
		check(Repair.look().is_empty(), "killed after %d ms: nothing left" % wait)
		_read_by_game("killed after %d ms" % wait)

func _child(place: String) -> void:
	_point_at(place)
	Repair.stop_before = func(_step: Dictionary) -> bool:
		OS.delay_msec(120)
		return false
	var found := Repair.look()
	_write(place.path_join("a/parti.txt"), "")
	Repair.fix(found)
	quit()

# Ce que « Réparer » garde, et les dossiers créés pour l'y mettre.
func _of_aside(path: String) -> bool:
	return path.contains(Instances.ASIDE) or path in ["OrbMeka-bureau/", "OrbMeka-bureau/sauvegardes/"]

func _no_room() -> void:
	_break_all()
	var before := _files()
	Repair.free_space = func() -> int: return 1000
	var fixed := Repair.fix(Repair.look())
	var now := _files()
	for path: String in now.keys():
		if path.ends_with("/") and _of_aside(path) and not before.has(path):
			now.erase(path)
	check(fixed.size() == ALL.size() and fixed.all(func(each: Dictionary) -> bool: return not each.done and each.why.contains("place sur le disque")) and now == before, "no room: nothing is done, and it is said: %s" % (fixed[0].why if not fixed.is_empty() else "?"))

# Beaucoup de mondes : le temps de regarder.
func _speed() -> void:
	var folder := _world("", "Deux")
	var lines := []
	for number in range(20):
		var name := "Beaucoup %d" % number
		var to := common.path_join("mondes").path_join(name)
		_copy_folder(folder, to)
		for zone in range(50):
			Zones.write_zone(to.path_join("zones/zone_%d_0_5.bin" % zone), Zones.zone_data(Vector3i(zone, 0, 5), [[1, 2, 3, 4]], []))
		var data: Dictionary = _json(to.path_join("monde.json"))
		data.merge({"id": str(9000 + number), "nom": name}, true)
		_write(to.path_join("monde.json"), JSON.stringify(data))
		var line: Dictionary = Store.item_of(data)
		line.folder = name
		lines.append(line)
	_edit_list(common.path_join("worlds.json"), func(worlds: Array) -> void: worlds.append_array(lines))
	var start := Time.get_ticks_msec()
	var found := Repair.look()
	print("20 worlds, 1000 zones more: %d ms" % (Time.get_ticks_msec() - start))
	check(found.is_empty(), "many worlds: nothing to say" + ("" if found.is_empty() else " — " + _told(found).left(400)))

# --- La page ---

func _open_page() -> Control:
	var page: Control = Page.new()
	root.add_child(page)
	page.use_theme(LauncherTheme.build(1.0, "dark"), "dark")
	page.open()
	page.focus_first()
	return page

func _wait(page: Control) -> void:
	while page.working:
		await process_frame

# Rangées par instance : dans l'ordre de l'écran. Pas les clés, ni « Tout ici », ni « Bon à savoir ».
func _cards(page: Control) -> Array:
	return page.list.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button.tooltip_text.is_empty() and not button.toggle_mode)

func _page() -> void:
	var page := _open_page()
	var heard := {"worlds": 0, "restart": 0}
	page.worlds_changed.connect(func() -> void: heard.worlds += 1)
	page.restart_wanted.connect(func() -> void: heard.restart += 1)
	check(page.state == Page.START and page.files_button.has_focus() and page.files_button.accessibility_name.begins_with("Organisation des fichiers") and page._worker == null and not page.results.visible and not page.back(), "the page opens on its choice, and looks at nothing yet")
	var before := _files(true)
	page.files_button.pressed.emit()
	check(page.state == Page.LOOKING and not page.choices.visible and page.bar.visible and page.results.visible and not page.again_button.visible, "it says that it looks")
	await _wait(page)
	check(page.state == Page.GOOD and page.again_button.has_focus() and page.shown.is_empty() and _files(true) == before, "all is well: " + page.heading.text)
	# La flèche : d'abord le choix, puis le bureau (start_screen.gd).
	check(page.back() and page.state == Page.START and page.files_button.has_focus() and not page.back(), "back to the choice, then out of the page")
	page.look()
	check(page.back(), "back while it looks")
	await _wait(page)
	check(page.state == Page.START and not Repair.stopping and _files(true) == before, "it stops, nothing changed")
	page.look()
	await _wait(page)
	_break_all()
	before = _files(true)
	page.again_button.pressed.emit()
	await _wait(page)
	check(page.state == Page.FOUND and _cards(page).size() == ALL.size() and page.fix_button.visible and _files(true) == before, "each problem has its card")
	check(_cards(page)[0].has_focus(), "the keyboard is on a card, not on « Réparer »")
	# Le texte agrandi, en clair : chaque écran se refait.
	page.use_theme(LauncherTheme.build(2.0, "light"), "light")
	check(_cards(page).size() == ALL.size(), "larger text, light colours: the same cards")
	# Le launcher range des mondes : elle attend.
	var busy := {"now": true}
	page.busy_elsewhere = func() -> bool: return busy.now
	page.fix_button.pressed.emit()
	check(page.question.visible and page.question.safe_button.has_focus() and not page.working and _files(true) == before, "it asks first, and nothing has begun")
	page.question.yes_button.pressed.emit()
	for frame in range(6):
		await process_frame
	check(page.working and page._worker == null and page.doing.text.contains("range tes mondes") and _files(true) == before, "it waits for the launcher")
	busy.now = false
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	check(page.cover.visible and root.is_input_handled(), "nobody leaves while it repairs")
	await _wait(page)
	check(page.state == Page.DONE and page.shown.all(func(each: Dictionary) -> bool: return each.done) and not page.cover.visible and page.heading.text == "C'est réparé.", "all is repaired: " + page.heading.text)
	check(page.kept_button.visible and DirAccess.dir_exists_absolute(Repair.kept) and page.kept_button.tooltip_text == Repair.kept, "it says where the copies are")
	check(heard == {"worlds": 1, "restart": 1}, "the game reads its worlds and settings again: %s" % heard)
	_read_by_game("repaired from the page")
	# Rien ne peut se faire : c'est dit, et personne ne relit rien.
	_break_all()
	Repair.free_space = func() -> int: return 1000
	page.look()
	await _wait(page)
	page.fix()
	await _wait(page)
	check(page.state == Page.DONE and page.heading.text == "Rien n'a pu être réparé." and not page.kept_button.visible and heard.worlds == 1, "no room: " + page.heading.text)
	Repair.free_space = Callable()
	# Partir pendant qu'elle regarde l'arrête.
	page.look()
	page.hide()
	await _wait(page)
	page.show()
	page.open()
	check(page.state == Page.START and not Repair.stopping, "left while it was looking: it stops, and starts again from its button")
	# OrbMeka se ferme pendant une réparation : elle s'arrête entre deux fichiers, une autre finit.
	page.look()
	await _wait(page)
	Repair.stop_before = func(_step: Dictionary) -> bool:
		OS.delay_msec(100)
		return false
	page.fix()
	while page._worker == null:
		await process_frame
	OS.delay_msec(400)
	page.free()
	Repair.stop_before = Callable()
	var left := Repair.look()
	check(not left.is_empty() and not Repair.stopping, "closed while it repairs: it stops at once, %d left" % left.size())
	page = _open_page()
	page.look()
	await _wait(page)
	page.fix()
	await _wait(page)
	check(page.shown.all(func(each: Dictionary) -> bool: return each.done) and Repair.look().is_empty(), "the next one finishes")
	page.free()

# Sur le Web : à regarder seulement, avec des exemples (windows_preview.gd), sans rien lire.
func _on_the_web() -> void:
	Instances.common = ""
	var before := _files(true)
	var page := _open_page()
	page.files_button.pressed.emit()
	check(page.state == Page.START and not page.working, "without instances: the button does nothing")
	page.free()
	page = Page.new()
	page.examples = [
		{"id": "exemple/Mon jeu|base|Monde d'exemple", "where": "Mon jeu", "words": "La fiche du monde « Monde d'exemple » est abîmée.", "why": "Elle est refaite d'après la liste des mondes.", "can": true},
		{"id": "exemple/Mon jeu|settings|", "where": "Mon jeu", "words": "Des réglages sont abîmés : l'image.", "why": "Ce qui se lit encore est gardé ; le reste redevient comme au début.", "can": true},
		{"id": "|lost|", "where": Instances.MAIN, "words": "Le dossier du monde « Un autre exemple » n'est plus là.", "why": "S'il a été déplacé, remets-le à sa place.", "can": false},
	]
	var calls := {"filled": 0}
	page.filled = func() -> void: calls.filled += 1
	root.add_child(page)
	page.use_theme(LauncherTheme.build(1.0, "dark"), "dark")
	calls.filled = 0
	page.open()
	check(page.state == Page.FOUND and _cards(page).size() == 3 and calls.filled == 1, "the examples are shown at once")
	page.fix_button.pressed.emit()
	page.again_button.pressed.emit()
	check(page.state == Page.FOUND and not page.working and page._worker == null and _files(true) == before, "nothing is read, written, nor repaired")
	page.free()
	Instances.common = common
