extends "res://tests/poubelle_test.gd"
# 0.1.3.11 (#492) : un monde des « Anciennes versions du jeu » (dossier OrbMeka, trois listes) va à la Poubelle depuis « Stockage », et en revient (scripts/launcher/
# old_worlds.gd, trash_bin.gd). Ce qui compte : jamais une ligne sans son dossier (une ancienne version le referait vide), jamais un monde perdu ni doublé, et tout
# revient octet pour octet. Les listes sont lues par le vrai code des trois listes. Coupures et refus : poubelle_anciens_coupures_test.gd.
# Avec les vraies anciennes versions du jeu et les vrais anciens bureaux : tools/essais_versions/essais.py --partie 9.
const Old = preload("res://scripts/launcher/old_worlds.gd")
const NAMES := ["Racine", "Plage", "Exception", "Secret", "Coffre", "Vieux", "Ancien"]
# Les programmes ouverts sur ce faux PC.
var programs := {4: "System", 77: "explorer.exe"}

func _run() -> void:
	var wanted := OS.get_cmdline_user_args()
	var real_root: String = Launcher.root
	if (wanted.is_empty() and _all_lists in _parts()) or "_old_page" in wanted:
		_fresh()
		print("--- _old_page")
		await _old_page()
	Launcher.root = real_root
	await super()
	# Une fonction gardée là par ce test arrêterait mal le moteur.
	Old.running = Callable()
	Desk.forced = null

func _parts() -> Array:
	return [_all_lists, _alone_again, _somebody_plays, _in_use, _not_clear, _changed_since, _same_name_since, _reopened, _kept_apart, _not_alone_in, _folder_gone, _links_there, _old_days, _lost_note, _by_explorer, _renamed_there, _switched_off, _shortcuts]

func _fresh() -> void:
	place = ProjectSettings.globalize_path(Essais.dossier(PLACE))
	_write(place.path_join(STARTED), "")
	Instances.common = place.path_join("Godot/app_userdata/OrbMeka")
	Instances.root = Instances.common.get_base_dir().path_join(Instances.FOLDER)
	Instances.here = ""
	Instances.chosen = ""
	Launcher.root = Instances.common.path_join("launcher")
	DirAccess.make_dir_recursive_absolute(Launcher.root)
	DirAccess.make_dir_recursive_absolute(Instances.root)
	Folders.during = ""
	Bin.clock = 0
	Bin._announced.clear()
	ids = {}
	files = {}
	_play_as(now)
	data = Instances.common
	programs = {4: "System", 77: "explorer.exe", 78: "OrbMeka-Bureau.exe"}
	Old.running = func() -> Dictionary: return programs
	Old.allowed = true
	Old._seen = {}
	Desk.forced = true

# Comme rangement_mondes_test.gd : les trois listes, des sous-dossiers, une exception, des copies de sécurité ; et ce que cette version ne connaît pas.
func _build() -> void:
	var shelves := _old()
	_world(shelves, "Racine")
	_world(shelves, "Plage", "default", "Souvenirs: été")
	_world(shelves, "Exception", "default", "", _generation(30))
	shelves.exceptions.append(ids.Exception)
	shelves.create_folder("default", "Vide")
	_world(shelves, "Secret", "secure")
	_world(shelves, "Coffre", "secure", "Souvenirs: été")
	_world(shelves, "Vieux", "versions", "", _generation(30))
	_world(shelves, "Ancien", "versions", "Première", _generation(20))
	for name: String in ["Racine", "Plage", "Vieux"]:
		var list := shelves.list_of(ids[name])
		Copies.make(shelves.catalogs[list].world_folder(ids[name]), shelves.world_of(ids[name]), "à la main")
	var saved := _read(data.path_join("worlds.json"))
	saved.worlds.append({"id": "5", "name": "Du futur", "seed": 7, "generation": {"version": 9999}, "folder": "Du futur", "nouveau": [1.5, "é"]})
	saved.plus_tard = {"a": 0.1}
	Store.write_json(data.path_join("worlds.json"), Copies._whole(saved), true)
	_play(data.path_join("mondes/Du futur"), "du futur")

const SEEN := {"Racine": "default/", "Plage": "default/Souvenirs: été", "Exception": "default/", "Secret": "secure/", "Coffre": "secure/Souvenirs: été", "Vieux": "versions/", "Ancien": "versions/Première"}

# Tout le dossier OrbMeka, sauf « launcher » (signes des programmes).
func _all_files() -> Dictionary:
	var result := _everything(data)
	for name: String in result.keys():
		if name.begins_with("launcher/"):
			result.erase(name)
	return result

# Deux photos de ce dossier : ce qui a changé.
func _moved(got: Dictionary, wanted: Dictionary) -> Array:
	return wanted.keys().filter(func(name: String) -> bool: return not got.has(name)).map(func(name: String) -> String: return name + " absent") \
		+ got.keys().filter(func(name: String) -> bool: return not wanted.has(name)).map(func(name: String) -> String: return name + " en trop") \
		+ wanted.keys().filter(func(name: String) -> bool: return got.has(name) and got[name] != wanted[name]).map(func(name: String) -> String: return name + " changé")

func _world_of(name: String) -> Dictionary:
	for world: Dictionary in Old.list():
		if world.name == name:
			return world
	return {}

func _why(name: String) -> String:
	Old._seen = {}
	return Old.why_not(_world_of(name))

# Refusé, dit, et rien n'a bougé ; pareil quand la page demande.
func _refuses(name: String, words: String, label: String, asks := true) -> void:
	var world := _world_of(name)
	var there := _all_files()
	var said := _why(name) if asks else words
	var wrong := Old.remove(world)
	check(wrong == words and said == words and _bin_names().is_empty() and _moved(_all_files(), there).is_empty(), "%s: %s" % [label, wrong if wrong == said else "%s / %s" % [wrong, said]])

# --- Les parties ---

func _all_lists() -> void:
	check(Old.list().is_empty() and Old.remove({}) == Old.GONE, "no world yet: nothing to show")
	_build()
	var there := _all_files()
	var listed := Old.list()
	check(listed.map(func(world: Dictionary) -> String: return world.name) == ["Racine", "Plage", "Exception", "Du futur", "Secret", "Coffre", "Vieux", "Ancien"], "every world of the three lists: %s" % [listed.map(func(world: Dictionary) -> String: return world.name)])
	check(_world_of("Plage") == {"id": ids.Plage, "name": "Plage", "folder": data.path_join("mondes/Plage"), "list": "default", "copies": data.path_join("mondes/Plage/copies")} and _world_of("Secret").copies.is_empty()
		and _world_of("Coffre").folder == data.path_join("mondes-securises/Coffre") and _world_of("Vieux").list == "versions", "where it is, its list, its safety copies")
	check(listed.all(func(world: Dictionary) -> bool: return Old.why_not(world).is_empty()) and _all_files() == there, "each can go, and looking changes nothing")
	for name: String in NAMES + ["Du futur"]:
		var world := _world_of(name)
		check(Old.remove(world).is_empty() and not DirAccess.dir_exists_absolute(world.folder), "« %s » goes in the bin: %s" % [name, Bin.last_error])
		var item := _item(name)
		var left := SEEN.duplicate()
		left.erase(name)
		# Le vrai code des trois listes, comme une ancienne version qui s'ouvre : il refait vide un monde listé sans dossier.
		clean(_ghosts() + _differences(_seen(OLD), left) + _whole(data.get_base_dir()) + (["refait vide"] if DirAccess.dir_exists_absolute(world.folder) else []), "the others are still there, and an old version does not make it again")
		check(item.kind == "monde" and item.old and not item.damaged and item.days_left == 60 and item.from.begins_with("Anciennes versions du jeu") and item.from.ends_with({"Plage": "› Souvenirs: été", "Coffre": "› Souvenirs: été", "Ancien": "› Première"}.get(name, "jeu")), "known: " + item.from)
		check(not _return(item).is_empty() and Bin.last_error.is_empty() and Bin.landed.path == world.folder, "and it comes back")
		clean(_moved(_all_files(), there), "the whole folder, byte for byte")
		check(_bin_names().is_empty(), "nothing left in the bin")

# Plusieurs partis, revenus dans un autre ordre.
func _alone_again() -> void:
	_build()
	var there := _all_files()
	var order := ["Plage", "Racine", "Vieux", "Exception", "Coffre"]
	for name: String in order:
		check(Old.remove(_world_of(name)).is_empty(), "« %s » goes" % name)
	check(Bin.items().size() == 5 and Bin.summary() == "5 choses", "five in the bin")
	Bin.tidy()
	check(_item("Racine").size > 100 and Bin.items().size() == 5, "at rest: counted, all still there")
	for name: String in ["Coffre", "Racine", "Exception", "Vieux", "Plage"]:
		_return(_item(name))
	clean(_moved(_all_files(), there), "back in another order: every file, and the lists in the same order")
	order.reverse()
	for name: String in ["Racine", "Exception", "Plage"]:
		Old.remove(_world_of(name))
	for name: String in ["Plage", "Exception", "Racine"]:
		_return(_item(name))
	clean(_moved(_all_files(), there), "the last one first: byte for byte again")

# Une ancienne version du jeu garde ses listes en mémoire : rien pendant qu'elle tourne.
func _somebody_plays() -> void:
	_build()
	for name: String in ["OrbMeka.exe", "OrbMeka.jeu", "OrbMeka-0.1.2.6-windows.exe"]:
		programs[99] = name
		_refuses("Racine", Old.PLAYING, "« %s » is open" % name)
	programs.erase(99)
	programs[OS.get_process_id()] = "OrbMeka.exe"
	check(_why("Racine").is_empty(), "this program itself, and OrbMeka Bureau, are not the game")
	programs = {}
	_refuses("Racine", Old.NOT_SURE, "Windows does not say: in doubt, no")
	programs = {4: "System"}
	Desk.forced = false
	_refuses("Racine", Old.IN_GAME, "only from OrbMeka Bureau")
	Desk.forced = true
	# Ouvert juste après que le monde a quitté sa liste : il a encore l'ancienne en mémoire.
	var there := _all_files()
	var asked := [0]
	Old.running = func() -> Dictionary:
		asked[0] += 1
		return {4: "System"} if asked[0] <= 1 else {4: "System", 99: "OrbMeka.exe"}
	check(Old.remove(_world_of("Racine")) == Old.PLAYING and Bin.items().is_empty(), "opened in between: the world does not move")
	clean(_moved(_all_files(), there), "and its line is back")
	Old.running = func() -> Dictionary: return programs
	Bin.tidy()
	check(_bin_names().is_empty(), "the note goes at the next start")
	clean(_moved(_all_files(), there), "nothing else moved")
	# Pareil au retour.
	Old.remove(_world_of("Racine"))
	programs[99] = "OrbMeka.exe"
	check(Bin.restore(_item("Racine").id).is_empty() and Bin.last_error == Old.PLAYING and not _item("Racine").is_empty(), "the game is open: not restored, said")
	asked[0] = 0
	Old.running = func() -> Dictionary:
		asked[0] += 1
		return {4: "System"} if asked[0] <= 1 else {4: "System", 99: "OrbMeka.exe"}
	check(not Bin.restore(_item("Racine").id).is_empty() and Bin.last_error == Bin.LATER % "Racine", "opened while it comes back: said")
	# Il récrit sa liste sans lui.
	var saved := _read(data.path_join("worlds.json"))
	saved.worlds = saved.worlds.filter(func(row: Dictionary) -> bool: return row.name != "Racine")
	Store.write_json(data.path_join("worlds.json"), Copies._whole(saved), true)
	Bin.tidy()
	check(_bin_names().size() == 1, "as long as it is open, nothing more")
	Old.running = func() -> Dictionary: return {4: "System"}
	Bin.tidy()
	check(_bin_names().is_empty(), "closed: finished")
	clean(_moved(_all_files(), there), "and the world is in its list again")

# Ce que Windows tient.
func _in_use() -> void:
	if not windows:
		print("    Windows seulement")
		return
	_build()
	var there := _all_files()
	for sign_name: String in [Folders.OPEN_FILE, Folders.TURN_FILE]:
		var held := FileAccess.open(data.path_join("launcher/%s-999999.txt" % sign_name), FileAccess.WRITE)
		_refuses("Racine", Old.PLAYING if sign_name == Folders.OPEN_FILE else Old.ARRANGED, "« %s »: somebody is there" % sign_name)
		held.close()
	_write(data.path_join("logs/godot.log"), "journal")
	var file := FileAccess.open(data.path_join("logs/godot.log"), FileAccess.WRITE)
	file.store_string("en cours")
	file.flush()
	check(_why("Racine") == Old.PLAYING and Old.remove(_world_of("Racine")) == Old.PLAYING, "an old version under any other name: it holds its log")
	file.close()
	check(_why("Racine").is_empty() and _names(data.path_join("logs")).is_empty() and Folders.names_in(data.path_join("logs"), true) == ["godot.log"] and FileAccess.get_file_as_string(data.path_join("logs/godot.log")) == "en cours", "closed: yes, and its log did not change")
	DirAccess.remove_absolute(data.path_join("logs/godot.log"))
	DirAccess.remove_absolute(data.path_join("logs"))
	file = FileAccess.open(data.path_join("mondes/Racine/joueur.json"), FileAccess.READ)
	check(Old.remove(_world_of("Racine")) == Bin.USED % "Racine" and _bin_names().is_empty(), "one of its files is open elsewhere: it stays, said")
	file.close()
	clean(_moved(_all_files(), there), "exactly where it was, in its list")
	# Sa liste ne s'écrit pas.
	DirAccess.make_dir_absolute(data.path_join("worlds.json.tmp"))
	check(Old.remove(_world_of("Racine")) == Bin.NO_ROOM and Bin.items().is_empty(), "its list cannot be written: it stays, said")
	DirAccess.remove_absolute(data.path_join("worlds.json.tmp"))
	Bin.tidy()
	check(_bin_names().is_empty(), "nothing left")
	clean(_moved(_all_files(), there), "exactly as it was")
	Old.remove(_world_of("Racine"))
	file = FileAccess.open(Bin.place_of(_item("Racine").id).path_join(Bin.OLD_HOME).path_join("Racine/joueur.json"), FileAccess.READ)
	check(Bin.restore(_item("Racine").id).is_empty() and Bin.last_error == Bin.USED % "Racine" and not _item("Racine").is_empty(), "open in the explorer: not restored, said")
	file.close()
	DirAccess.make_dir_absolute(data.path_join("worlds.json.tmp"))
	check(not Bin.restore(_item("Racine").id).is_empty() and Bin.last_error == Bin.LATER % "Racine", "back, but its list cannot be written: said")
	DirAccess.remove_absolute(data.path_join("worlds.json.tmp"))
	Bin.tidy()
	check(_bin_names().is_empty(), "finished at the next start")
	clean(_moved(_all_files(), there), "exactly as it was")

# Dans le doute, rien ne bouge.
func _not_clear() -> void:
	_build()
	var lists := {"worlds.json": "default", "mondes-securises.json": "secure", "mondes-versions.json": "versions"}
	for name: String in lists:
		var good := FileAccess.get_file_as_string(data.path_join(name))
		var world := _world_of("Racine")
		for words: String in ["{cassé", "", "[]", "{\"version\": 2, \"worlds\": []}", "{\"version\": \"1\", \"worlds\": []}", "{\"version\": 1}"]:
			_write(data.path_join(name), words)
			Old._seen = {}
			if Old.why_not(world) != Old.UNREADABLE or Old.remove(world) != Old.UNREADABLE or FileAccess.get_file_as_string(data.path_join(name)) != words:
				check(false, "%s « %s »: refused" % [name, words])
		_write(data.path_join(name), good)
		check(_bin_names().is_empty(), "%s cannot be read: nothing leaves, whatever its list" % name)
	Old.remove(_world_of("Secret"))
	var there := _all_files()
	_write(data.path_join("worlds.json"), "{cassé")
	check(Bin.restore(_item("Secret").id).is_empty() and Bin.last_error == Old.UNREADABLE and not _item("Secret").is_empty(), "nor comes back")
	_write(data.path_join("worlds.json"), there["worlds.json"].get_string_from_utf8())
	check(not _return(_item("Secret")).is_empty(), "readable again: it does")
	# Noté deux fois : dans une autre liste, ou un autre dossier au même identifiant (une ancienne version l'a recommencé).
	var twin := _read(data.path_join("mondes-securises.json"))
	var good := FileAccess.get_file_as_string(data.path_join("mondes-securises.json"))
	twin.worlds.append(_read(data.path_join("worlds.json")).worlds[0])
	_write(data.path_join("mondes-securises.json"), JSON.stringify(twin))
	_refuses("Racine", Old.TWICE, "in two lists")
	_write(data.path_join("mondes-securises.json"), good)
	_write(data.path_join("mondes/%s/monde.json" % ids.Racine), JSON.stringify({"id": ids.Racine, "nom": "Racine", "graine": 42}))
	_refuses("Racine", Old.TWICE, "two folders say they are this world")
	check(_why("Plage").is_empty(), "the others can still go")
	Store.delete_folder(data.path_join("mondes").path_join(ids.Racine))
	# Deux dossiers échangés dans l'explorateur.
	var folder := data.path_join("mondes")
	for step: Array in [["Racine", "x"], ["Plage", "Racine"], ["x", "Plage"]]:
		DirAccess.rename_absolute(folder.path_join(step[0]), folder.path_join(step[1]))
	_refuses("Racine", Old.NOT_HIS, "its folder is another world's")
	for step: Array in [["Racine", "x"], ["Plage", "Racine"], ["x", "Plage"]]:
		DirAccess.rename_absolute(folder.path_join(step[0]), folder.path_join(step[1]))
	DirAccess.rename_absolute(folder.path_join("Racine"), folder.path_join("Ailleurs"))
	_refuses("Racine", Old.NO_FOLDER, "its folder is not there")
	DirAccess.rename_absolute(folder.path_join("Ailleurs"), folder.path_join("Racine"))
	# Le launcher doit encore relire une partie.
	for note: Dictionary in [{"version": "0.1.2.6", "lignes": {ids.Racine: {}}}, {"mondes": {ids.Racine: {}}}, {"choix": [{"id": ids.Racine, "copie": "x"}]}]:
		_write(data.path_join("launcher/retour.json"), JSON.stringify(note))
		_refuses("Racine", Old.WAITING, "a game played there is not read back yet")
	DirAccess.remove_absolute(data.path_join("launcher/retour.json"))
	var gone := _world_of("Racine")
	gone.id = "123"
	check(Old.remove(gone) == Old.GONE and Old.remove({}) == Old.GONE and Old.remove({"id": ids.Racine, "list": "default", "folder": data.path_join("mondes/../mondes/Racine")}) == Old.GONE, "a world that is not there, or said to be elsewhere")
	check(not Bin.put_world(data, data.path_join("mondes/Racine"), "", _read(data.path_join("worlds.json")).worlds[0]), "and never by any other way")
	clean(_whole(data.get_base_dir()) + _ghosts(), "nothing moved")

# Quelque chose a pris sa place pendant son absence : jamais rien d'écrasé.
func _changed_since() -> void:
	_build()
	Old.remove(_world_of("Plage"))
	var shelves := _old()
	_world(shelves, "Nouveau")
	check(not _return(_item("Plage")).is_empty(), "a new world meanwhile: it comes back")
	check(_read(data.path_join("worlds.json")).worlds.map(func(row: Dictionary) -> String: return row.name) == ["Racine", "Plage", "Exception", "Nouveau", "Du futur"], "at its place in the list")
	clean(_differences(_seen(OLD), SEEN.merged({"Nouveau": "default/"})) + _whole(data.get_base_dir()), "and in its sub-folder")
	# Son nom, son dossier et son identifiant.
	Old.remove(_world_of("Plage"))
	var old: String = ids.Plage
	shelves = _old()
	_world(shelves, "Plage", "secure")
	_world(shelves, "plage 9")
	DirAccess.rename_absolute(data.path_join("mondes/plage 9"), data.path_join("mondes/Plage"))
	var saved := _read(data.path_join("worlds.json"))
	for row: Dictionary in saved.worlds:
		if row.name == "plage 9":
			row.merge({"folder": "Plage", "id": old}, true)
	Store.write_json(data.path_join("worlds.json"), Copies._whole(saved), true)
	_edit(data.path_join("mondes/Plage/monde.json"), func(base: Dictionary) -> void: base.id = old)
	files.clear()
	var other := _everything(data.path_join("mondes/Plage"))
	var back := _return(_item("Plage"))
	var base := _read(back.path_join("monde.json"))
	check(back == data.path_join("mondes/Plage (2)") and Bin.landed.name == "Plage (2)" and base.nom == "Plage (2)" and base.id != old and not base.has("dossier"), "its name, folder and number are taken: others, said: " + back)
	check(_everything(data.path_join("mondes/Plage")) == other and _seen(OLD).get("Plage (2)") == "default/Souvenirs: été" and _seen(OLD).get("plage 9") == "default/Souvenirs: été", "the other one did not move; it is in the same sub-folder: %s" % [_seen(OLD)])
	check(Copies.count(back) == 1 and _bin_names().is_empty(), "with its safety copies")
	# Le sous-dossier enlevé entre-temps : tout en haut de sa liste.
	Old.remove(_world_of("Ancien"))
	shelves = _old()
	check(shelves.delete_folder("versions", "Première"), "its sub-folder is deleted meanwhile")
	_return(_item("Ancien"))
	check(_seen(OLD).get("Ancien") == "versions/", "back at the top of its list")
	# Une ancienne exception oubliée : elle revient avec lui, sinon le jeu le rangerait ailleurs.
	Old.remove(_world_of("Exception"))
	var organization := data.path_join("mondes-dossiers.json")
	_edit(organization, func(kept: Dictionary) -> void: kept.exceptions = [])
	_return(_item("Exception"))
	check(_read(organization).exceptions == [ids.Exception], "an old world kept there on purpose still is")
	# Un dossier que personne ne connaît a pris sa place, et sa liste n'a pas changé d'une lettre : elle ne revient pas telle quelle, elle dirait que le monde est dans l'autre.
	Old.remove(_world_of("Racine"))
	_write(data.path_join("mondes/Racine/à moi.txt"), "à moi")
	var apart := _return(_item("Racine"))
	var line: Array = _read(data.path_join("worlds.json")).worlds.filter(func(row: Dictionary) -> bool: return row.id == ids.Racine)
	check(apart == data.path_join("mondes/Racine (2)") and line.size() == 1 and line[0].get("folder") == "Racine (2)" and _everything(data.path_join("mondes/Racine")).size() == 1, "a folder took its place, its list is the same: beside it, and its line says where: %s" % [line])
	clean(_ghosts(), "no line without its folder")

# Sorti de sa liste, puis coupé avant de bouger : une ancienne version s'ouvre, et le joueur, qui ne le voit plus, en refait un du même nom. De deux mondes du même nom dans une
# liste, le jeu n'en montre qu'un (world_catalog.gd : _load_worlds).
func _same_name_since() -> void:
	_build()
	Old.remove(_world_of("Plage"))
	var at: String = Bin.place_of(_item("Plage").id)
	_edit(at.path_join(Bin.NOTE), func(note: Dictionary) -> void: note.etat = Bin.COMING)
	DirAccess.rename_absolute(at.path_join(Bin.OLD_HOME).path_join("Plage"), data.path_join("mondes/Plage"))
	_world(_old(), "plage")
	Bin.tidy()
	var seen := _seen(OLD)
	check(seen.size() == 8 and seen.get("plage") == "default/" and seen.get("Plage (2)") == "default/Souvenirs: été" and _old().catalogs.default.unreadable_worlds.size() == 1, "both are shown, under two names: %s" % [seen.keys()])
	check(_read(data.path_join("mondes/Plage/monde.json")).nom == "Plage (2)" and _bin_names().is_empty(), "its own file says so too")
	clean(_ghosts() + _whole(data.get_base_dir()), "both whole")

# Une ancienne version ouverte, puis refermée, entre deux regards : elle a récrit la liste qu'elle avait lue avant.
func _reopened() -> void:
	_build()
	var there := _all_files()
	var list := data.path_join("worlds.json")
	var asked := [0]
	var saves := func(text: String) -> Callable:
		asked[0] = 0
		return func() -> Dictionary:
			asked[0] += 1
			if asked[0] == 2:
				_write(list, text)
			return programs
	Old.running = saves.call(FileAccess.get_file_as_string(list))
	check(Old.remove(_world_of("Racine")) == Old.PLAYING and _ghosts().is_empty() and _bin_names().is_empty(), "its line is back in the list: the world does not go")
	clean(_moved(_all_files(), there), "nothing moved")
	Old.running = func() -> Dictionary: return programs
	Old.remove(_world_of("Racine"))
	Old.running = saves.call(FileAccess.get_file_as_string(list))
	check(not _return(_item("Racine")).is_empty() and Bin.last_error.is_empty() and _bin_names().is_empty(), "written again without it while it comes back: " + Bin.last_error)
	Old.running = func() -> Dictionary: return programs
	clean(_moved(_all_files(), there), "its line is there all the same")

# Un monde de la Poubelle n'est pas pris pour celui d'une instance, et il va où il faut, même avec une vieille ligne.
func _kept_apart() -> void:
	_build()
	# D'avant la 0.0.5.20 : son dossier est son identifiant, et rien dans la liste ne le dit.
	var saved := _read(data.path_join("worlds.json"))
	saved.worlds[0].erase("folder")
	Store.write_json(data.path_join("worlds.json"), Copies._whole(saved), true)
	DirAccess.rename_absolute(data.path_join("mondes/Racine"), data.path_join("mondes").path_join(ids.Racine))
	# monde.json abîmé : tel quel, le jeu le refera d'après la liste.
	_write(data.path_join("mondes/Plage/monde.json"), "{abîmé")
	var there := _all_files()
	for name: String in ["Racine", "Plage"]:
		check(Old.remove(_world_of(name)).is_empty(), "« %s » goes: %s" % [name, Bin.last_error])
	var path_before := Instances.create("", "Essai", now, Instances.FRESH)
	Bin.tidy()
	for name: String in ["Racine", "Plage"]:
		check(_return(_item(name)).begins_with(data + "/mondes/") and not Bin.needs_place, "« %s » comes back in this folder, not in an instance" % name)
	clean(_moved(_all_files(), there), "byte for byte, damaged file included")
	check(_names(path_before.path_join("mondes")).is_empty(), "nothing in the instance")

# Un autre monde, glissé dans son dossier dans l'explorateur : il ne part jamais avec, sans rien dire.
func _not_alone_in() -> void:
	_build()
	var inside := data.path_join("mondes/Plage/Souvenir")
	_copy_all(data.path_join("mondes/Racine"), inside)
	_edit(inside.path_join("monde.json"), func(base: Dictionary) -> void: base.merge({"id": "424242", "nom": "Souvenir"}, true))
	_refuses("Plage", Old.NESTED, "another world is inside")
	Store.delete_folder(inside)
	check(_why("Plage").is_empty(), "taken out: it can go")

# Le dossier OrbMeka a disparu, puis il est de retour, rempli à nouveau.
func _folder_gone() -> void:
	_build()
	for name: String in ["Plage", "Coffre"]:
		Old.remove(_world_of(name))
	var there := _all_files()
	# Une ligne sans son dossier : une ancienne version referait le monde vide. Elle ne revient jamais seule, même quand rien ne demande d'être sûr.
	for name: String in _bin_names():
		var note: Dictionary = Bin._look(name).note
		for sure: bool in [false, true]:
			check(Old.bring_line(note, Old.home_of(note), sure) and not Old.added and _all_files() == there, "« %s » is not at its place: its line does not come back alone" % note.nom)
	DirAccess.rename_absolute(data, place.path_join("ailleurs"))
	Bin.tidy()
	check(Bin.items().size() == 2 and not DirAccess.dir_exists_absolute(data), "the folder is gone: they stay in the bin, nothing is made")
	check(_return(_item("Plage")) == data.path_join("mondes/Plage") and _seen(OLD) == {"Plage": "default/"}, "one comes back, alone in its list")
	DirAccess.rename_absolute(data, place.path_join("neuf"))
	DirAccess.rename_absolute(place.path_join("ailleurs"), data)
	check(_return(_item("Coffre")) == data.path_join("mondes-securises/Coffre") and _bin_names().is_empty(), "the folder is back: the other one goes home")
	var changed := _moved(_all_files(), there).filter(func(what: String) -> bool: return not what.begins_with("mondes-securises"))
	clean(changed + _ghosts(), "nothing else moved")

# Des raccourcis de dossier de Windows : jamais suivis pour effacer, jamais pris pour un monde.
func _links_there() -> void:
	if not windows:
		print("    Windows seulement")
		return
	_build()
	_write(place.path_join("photos/a.txt"), "à garder")
	_link(data.path_join("mondes/Racine/photos"), place.path_join("photos"))
	check(Old.remove(_world_of("Racine")).is_empty() and Bin.erase(_item("Racine").id) and _bin_names().is_empty() and FileAccess.file_exists(place.path_join("photos/a.txt")), "a link inside a world: erased with it, never what it shows")
	for name: String in ["mondes/Plage", "mondes"]:
		var far := place.path_join("loin")
		DirAccess.rename_absolute(data.path_join(name), far)
		_link(data.path_join(name), far)
		check(_why("Plage") == Old.LINKED and Old.remove(_world_of("Plage")) == Old.LINKED and _bin_names().is_empty(), "%s is a link: refused" % name)
		DirAccess.remove_absolute(data.path_join(name))
		DirAccess.rename_absolute(far, data.path_join(name))
	check(_why("Plage").is_empty(), "no longer a link: yes")

func _old_days() -> void:
	_build()
	Old.remove(_world_of("Racine"))
	Old.remove(_world_of("Secret"))
	var there := _all_files()
	Bin.clock = 61 * DAY
	_open_again()
	check(_item("Racine").announced, "announced first")
	Bin.clock += DAY + 60
	_open_again()
	check(_bin_names().is_empty(), "then erased, another day")
	clean(_moved(_all_files(), there), "nothing else is touched")
	Bin.clock = 0
	Old.remove(_world_of("Vieux"))
	_write(Bin.place_of(_item("Vieux").id).path_join(Bin.OLD_HOME).path_join("à moi.txt"), "à moi")
	check(not Bin.erase(_item("Vieux").id) and Bin.last_error == Bin.OTHERS % "à moi.txt", "something of the player beside it: not erased, said")

# Sa note ne se lit plus : il va dans une instance choisie, comme les autres mondes.
func _lost_note() -> void:
	_build()
	var home := Instances.create("", "Essai", now, Instances.FRESH)
	Old.remove(_world_of("Plage"))
	_write(_note_of(_item("Plage")), "{cassé")
	var item := _item("Plage")
	check(item.kind == "monde" and item.damaged and not item.old and Bin.restore(item.id).is_empty() and Bin.needs_place, "still a world; the page asks where")
	Bin.clock = 5000 * DAY
	_open_again()
	Bin.clock += 5 * DAY
	_open_again()
	check(not _item("Plage").is_empty(), "never erased by itself")
	check(_return(_item("Plage"), home) == home.path_join("mondes/Plage") and _bin_names().is_empty(), "put in the chosen instance")
	check(_files(home.path_join("mondes/Plage")) == files[ids.Plage] and _ghosts().is_empty(), "every file is there")

# Le joueur l'a remis lui-même dans l'explorateur.
func _by_explorer() -> void:
	_build()
	var there := _all_files()
	Old.remove(_world_of("Plage"))
	DirAccess.rename_absolute(Bin.place_of(_item("Plage").id).path_join(Bin.OLD_HOME).path_join("Plage"), data.path_join("mondes/Plage"))
	check(Bin.items().is_empty(), "no longer in the bin")
	Bin.tidy()
	check(_bin_names().is_empty(), "its note goes at the next start")
	clean(_moved(_all_files(), there), "and its line is back too")
	Old.remove(_world_of("Plage"))
	DirAccess.rename_absolute(Bin.place_of(_item("Plage").id).path_join(Bin.OLD_HOME).path_join("Plage"), place.path_join("Plage"))
	Bin.tidy()
	check(_bin_names().is_empty() and _ghosts().is_empty() and not _seen(OLD).has("Plage"), "put anywhere else: no line without its folder")
	# Sa fiche s'est abîmée : sa ligne est la seule à savoir sa graine, elle ne part jamais sans être revenue.
	Old.remove(_world_of("Racine"))
	var home: String = Bin.place_of(_item("Racine").id).path_join(Bin.OLD_HOME)
	_harm(home.path_join("Racine/monde.json"), "zeros")
	DirAccess.rename_absolute(home.path_join("Racine"), data.path_join("mondes/Racine"))
	Bin.tidy()
	check(_seen(OLD).get("Racine") == "default/" and int(_read(data.path_join("mondes/Racine/monde.json")).get("graine", 0)) == 42 and _bin_names().is_empty(), "its file is damaged: its line comes back, and the game makes it again with its seed")

# Renommé dans la Poubelle même, ou remplacé : toujours montré, jamais effacé à la place d'un autre.
func _renamed_there() -> void:
	_build()
	var there := _all_files()
	Old.remove(_world_of("Plage"))
	var home: String = Bin.place_of(_item("Plage").id).path_join(Bin.OLD_HOME)
	DirAccess.rename_absolute(home.path_join("Plage"), home.path_join("À garder"))
	Bin.tidy()
	check(Bin.items().size() == 1 and _item("Plage").kind == "monde", "renamed there: still shown")
	check(_return(_item("Plage")) == data.path_join("mondes/Plage") and _bin_names().is_empty(), "and it goes home under its own name")
	clean(_moved(_all_files(), there), "byte for byte")
	Old.remove(_world_of("Plage"))
	DirAccess.rename_absolute(home.path_join("Plage"), place.path_join("Plage"))
	_write(home.path_join("Photos/a.txt"), "à garder")
	var item := _item("Plage")
	check(item.kind == "" and not Bin.erase(item.id) and Bin.last_error == Bin.UNKNOWN and not Bin.erase_all() and Bin.restore(item.id).is_empty(), "something else at its place: shown, neither erased nor put anywhere")
	Bin.clock = 500 * DAY
	_open_again()
	Bin.clock += 5 * DAY
	_open_again()
	check(FileAccess.file_exists(home.path_join("Photos/a.txt")), "not even after its days")

# Une seule constante arrête tout.
func _switched_off() -> void:
	_build()
	Old.remove(_world_of("Racine"))
	Old.allowed = false
	_refuses_all(Old.OFF)
	check(Old.list().size() == 7 and not _return(_item("Racine")).is_empty() and _seen(OLD).has("Racine"), "switched off: still shown, and one already in the bin can come back")

func _refuses_all(words: String) -> void:
	var there := _all_files()
	check(Old.list().all(func(world: Dictionary) -> bool: return Old.why_not(world) == words and Old.remove(world) == words) and _moved(_all_files(), there).is_empty(), "each one refused: " + words)

# Les raccourcis de mondes (#451) : jamais vers un monde de ce dossier ; et une instance jetée puis reprise garde les siens.
func _shortcuts() -> void:
	var Shortcuts: GDScript = load("res://scripts/launcher/world_shortcuts.gd")
	_build()
	var aimed := Instances.create("", "Aventure", now, Instances.FRESH)
	var home := Instances.create("", "Famille", now, Instances.FRESH)
	# Une copie du même monde, au même identifiant, dans une instance : elle, on peut y mener.
	_copy_all(data.path_join("mondes/Racine"), aimed.path_join("mondes/Racine"))
	check(Shortcuts.make(home, data, ids.Racine).is_empty() and not Shortcuts.last_error.is_empty() and Shortcuts.list(home).is_empty(), "never to a world of the old versions: " + Shortcuts.last_error)
	check(not Shortcuts.make(home, aimed, ids.Racine).is_empty(), "one to the copy, in an instance: " + Shortcuts.last_error)
	_write(Shortcuts.folder(home).path_join("Perdu.raccourci.json"), JSON.stringify({"format": 1, "monde": "123", "instance": "2020-01-01T00:00:00", "nom": "Perdu", "instance_nom": "Partie", "vient_de": "Partie", "place": "Perdu", "dossier": ""}))
	var written := _everything(Shortcuts.folder(home))
	var leads := func() -> Array:
		var states: Array = Shortcuts.list(home).map(func(each: Dictionary) -> String: return Shortcuts.find(each).state)
		states.sort()
		return states
	var before_states: Array = leads.call()
	check(before_states.size() == 2 and Shortcuts.THERE in before_states and Shortcuts.GONE in before_states, "one leads there, the other is lost: %s" % [before_states])
	Old.remove(_world_of("Racine"))
	check(leads.call() == before_states, "its twin of the old versions in the bin changes nothing: %s" % [leads.call()])
	_return(_item("Racine"))
	check(leads.call() == before_states and _everything(Shortcuts.folder(home)) == written, "nor its return")
	check(Bin.put_instance(home), "the instance goes in the bin: " + Bin.last_error)
	var there := Bin.place_of(_item("Famille").id).path_join("Famille").path_join(Shortcuts.FOLDER)
	check(_everything(there) == written, "with its shortcuts")
	Bin.tidy()
	check(_return(_item("Famille")) == home and _everything(Shortcuts.folder(home)) == written and leads.call() == before_states, "taken back: the same, byte for byte, leading to the same places")

# --- La page ---

func _old_page() -> void:
	root.size = Vector2i(1280, 720)
	_build()
	var there := _all_files()
	Old.remove(_world_of("Plage"))
	var page: Control = load("res://scripts/launcher/trash_page.gd").new()
	root.add_child(page)
	page.open()
	var row := _row_of(page, "Plage")
	check(row.row.accessibility_name.begins_with("Plage, Monde · Anciennes versions du jeu › Souvenirs: été · "), "it says where it comes from: " + row.row.accessibility_name)
	var changed := []
	page.worlds_changed.connect(func(where: String) -> void: changed.append(where))
	row.restore.pressed.emit()
	await _done(page)
	check(page.empty.visible and changed.is_empty() and page.status.text.begins_with("« Plage » est revenu dans les « Anciennes versions du jeu »."), "one click brings it back: " + page.status.text)
	clean(_moved(_all_files(), there), "byte for byte")
	page.free()
