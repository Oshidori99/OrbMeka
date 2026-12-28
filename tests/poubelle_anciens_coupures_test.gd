extends "res://tests/poubelle_anciens_test.gd"
# La suite de poubelle_anciens_test.gd (0.1.3.11, #492), à part pour rester courte : un programme arrêté après chacune des écritures, puis chaque écriture refusée.
# Une ancienne version du jeu peut s'ouvrir juste après la coupure, avant même qu'OrbMeka Bureau ne finisse : elle ne doit jamais refaire un monde vide.
const OLD_CORE := ["launcher/trash_bin.gd", "launcher/old_worlds.gd", "launcher/world_folders.gd", "launcher/safe_files.gd", "world/world_copies.gd", "world/world_store.gd"]

func _run() -> void:
	await super()
	if not _counted.is_empty():
		_counted.old.running = Callable()
		_counted.clear()

func _parts() -> Array:
	return [_old_cuts, _old_refusals, _same_name_cuts, _erase_old_cuts]

# Comme poubelle_test.gd, avec old_worlds.gd en plus.
func _counted_code() -> Dictionary:
	if not _counted.is_empty():
		_counted.old.running = func() -> Dictionary: return programs
		return _counted
	var here := Essais.dossier(PLACE + "-code")
	_write(here.path_join(STARTED), "")
	_write(here.path_join("compteur.gd"), Cuts.COUNTER.replace("return done != left\n", "return what != last\n") + "static func make_dir_absolute(path: String) -> int:
	if DirAccess.dir_exists_absolute(path):
		return ERR_ALREADY_EXISTS
	return DirAccess.make_dir_absolute(path) if go(\"numéro \" + path.get_file()) else FAILED
")
	for each: String in OLD_CORE:
		var text := FileAccess.get_file_as_string("res://scripts/" + each)
		for other: String in OLD_CORE:
			text = text.replace("res://scripts/" + other, here.path_join(other.get_file()))
		for name: String in ["rename_absolute", "remove_absolute", "make_dir_recursive_absolute", "make_dir_absolute", "copy_absolute"]:
			text = text.replace("DirAccess." + name, "Compteur." + name)
		text = text.replace("FileAccess.open(", "Compteur.open(").replace("file.store_string(", "Compteur.store(file, ").replace("const PAUSE := 15", "const PAUSE := 0")
		var lines := text.split("\n")
		lines.insert(1, "const Compteur = preload(\"%s\")" % here.path_join("compteur.gd"))
		_write(here.path_join(each.get_file()), "\n".join(lines))
	_counted = {"counter": load(here.path_join("compteur.gd")), "bin": load(here.path_join("trash_bin.gd")), "folders": load(here.path_join("world_folders.gd")), "old": load(here.path_join("old_worlds.gd"))}
	_counted.old.running = func() -> Dictionary: return programs
	return _counted

func _again() -> void:
	Essais._remove_folder(ProjectSettings.localize_path(data.get_base_dir()))
	_copy_all(place.path_join("modele"), data.get_base_dir())

func _keep() -> void:
	Essais._remove_folder(ProjectSettings.localize_path(place.path_join("modele")))
	_copy_all(data.get_base_dir(), place.path_join("modele"))

# [ce que c'est, avant, l'action].
func _old_moves() -> Array:
	var result := []
	for name: String in ["Plage", "Coffre"]:
		result.append(["« %s » goes" % name, func() -> void: pass, func(bin: GDScript) -> bool: return bin.put_old_world(_world_of(name))])
		result.append(["« %s » comes back" % name, func() -> void: Old.remove(_world_of(name)), func(bin: GDScript) -> bool: return not bin.restore(_item(name).id).is_empty()])
	# Sa liste a changé, son nom et son identifiant sont pris, son exception est oubliée : le retour écrit alors tout ce qu'il peut écrire.
	result.append(["« Exception » comes back, its name and number are taken", func() -> void:
		Old.remove(_world_of("Exception"))
		_edit(data.path_join("mondes-dossiers.json"), func(kept: Dictionary) -> void: kept.exceptions = [])
		var shelves := _old()
		var first: String = ids.Exception
		_world(shelves, "exception", "secure")
		files.erase(ids["exception"])
		_edit(data.path_join("mondes-securises.json"), func(saved: Dictionary) -> void: saved.worlds[-1].id = first)
		_edit(data.path_join("mondes-securises/exception/monde.json"), func(base: Dictionary) -> void: base.id = first)
		ids.erase("exception")
		files.erase(first)
		ids.erase("Exception"), func(bin: GDScript) -> bool: return not bin.restore(_item("Exception").id).is_empty()])
	return result

func _old_cuts() -> void:
	_every_old_write(false)

func _old_refusals() -> void:
	_every_old_write(true)

# Les mondes que montre l'ancien code, chacun à sa place ; sans l'identifiant, tiré au hasard s'il était pris.
func _view() -> Dictionary:
	var result := _all_files()
	for name: String in result.keys():
		if name.get_file() in ["worlds.json", "monde.json", "mondes-dossiers.json"] and name.begins_with("mondes/Exception") or name in ["worlds.json", "mondes-dossiers.json"] and not ids.has("Exception"):
			result.erase(name)
	return result

func _every_old_write(single: bool) -> void:
	for move: Array in _old_moves():
		_fresh()
		_build()
		move[1].call()
		_keep()
		var whole := _until(-1, single, move[2])
		var problems := [] if whole.result else ["sans coupure : " + whole.error]
		Bin.tidy()
		for item: Dictionary in Bin.items():
			_return(item)
		var wanted := _view()
		var seen := _seen(OLD)
		for step in range(1 if single else 0, whole.done + 1):
			_again()
			var end := _until(step, single, move[2])
			var found := _ghosts() + _whole(data.get_base_dir())
			if single and not end.result and end.error.is_empty():
				found.append("refusé sans le dire")
			# Le vrai code des trois listes s'ouvre avant OrbMeka Bureau.
			_seen(OLD)
			found += _whole(data.get_base_dir())
			Bin.tidy()
			found += _ghosts() + _whole(data.get_base_dir())
			if Bin.items().size() != _bin_names().size():
				found.append("%d choses, %d dossiers dans la Poubelle" % [Bin.items().size(), _bin_names().size()])
			for item: Dictionary in Bin.items():
				if not item.old or _return(item).is_empty() or not Bin.last_error.is_empty():
					found.append("« %s » ne revient pas : %s" % [item.name, Bin.last_error])
			found += _moved(_view(), wanted) + _differences(_seen(OLD), seen)
			if not _bin_names().is_empty():
				found.append("reste dans la Poubelle : %s" % [_bin_names()])
			if not found.is_empty():
				problems.append("%d (%s) : %s" % [step, end.last, " ; ".join(found.slice(0, 4))])
		clean(problems, "%s, %s each of its %d writes" % [move[0], "refused at" if single else "cut after", whole.done])

# Pareil, et le joueur refait un monde du même nom avant qu'OrbMeka Bureau ne finisse : les deux se voient, aucun ne cache l'autre.
func _same_name_cuts() -> void:
	for move: Array in _old_moves().slice(0, 2):
		_fresh()
		_build()
		move[1].call()
		_keep()
		var known := ids.duplicate()
		var were := files.duplicate()
		var whole := _until(-1, false, move[2])
		var problems := [] if whole.result else ["sans coupure : " + whole.error]
		for step in range(whole.done + 1):
			_again()
			ids = known.duplicate()
			files = were.duplicate()
			var end := _until(step, false, move[2])
			var shelves := _old()
			var made: bool = not shelves.catalogs.default.worlds.any(func(item: Dictionary) -> bool: return item.name == "Plage")
			if made:
				_world(shelves, "plage")
			Bin.tidy()
			for item: Dictionary in Bin.items():
				if _return(item).is_empty():
					end.last += ", ne revient pas : " + Bin.last_error
			var found := _ghosts() + _whole(data.get_base_dir())
			if _seen(OLD).size() != (8 if made else 7) or _old().catalogs.default.unreadable_worlds.size() != 1 or not _bin_names().is_empty():
				found.append("vus : %s ; Poubelle : %s" % [_seen(OLD).keys(), _bin_names()])
			if not found.is_empty():
				problems.append("%d (%s) : %s" % [step, end.last, " ; ".join(found.slice(0, 4))])
		clean(problems, "%s, cut after each of its %d writes, then the same name again: both shown" % [move[0], whole.done])

# Effacé pour toujours, coupé en route : encore entier et repris, ou parti ; jamais une ligne sans son dossier, et les autres intacts.
func _erase_old_cuts() -> void:
	_fresh()
	_build()
	Old.remove(_world_of("Plage"))
	_keep()
	var erase := func(bin: GDScript) -> bool: return bin.erase(_item("Plage").id)
	var whole := _until(-1, false, erase)
	var id: String = ids.Plage
	var kept: Dictionary = files[id]
	files.erase(id)
	var without := _all_files()
	var problems := [] if whole.result and Bin.items().is_empty() else ["sans coupure : " + whole.error]
	for step in range(whole.done + 1):
		_again()
		_until(step, false, erase)
		_seen(OLD)
		Bin.tidy()
		var item := _item("Plage")
		var found := _ghosts() + _moved(_all_files(), without)
		if item.is_empty():
			if not _bin_names().is_empty():
				found.append("reste dans la Poubelle : %s" % [_bin_names()])
		else:
			var back := _return(item)
			if back.is_empty() or _files(back) != kept or not _seen(OLD).has("Plage"):
				found.append("ne revient pas entier : " + Bin.last_error)
		if not found.is_empty():
			problems.append("%d : %s" % [step, " ; ".join(found.slice(0, 4))])
	clean(problems, "erased for good, cut after each of its %d writes: whole or gone" % whole.done)
