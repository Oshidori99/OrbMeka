extends "res://tests/poubelle_test.gd"
# 0.1.3.11 (#495) : un monde jeté par une version du jeu plus récente que ce bureau, puis repris : sa fiche revient à l'octet près, même si sa graine ou son identifiant ont une
# forme inconnue ; un identifiant ne le fait jamais sortir du dossier des mondes ; vraiment abîmée, elle est refaite d'après la note. Coupé partout, et chaque écriture refusée.
const LATER_GAME := "0.1.9"
const KNOWN_LAYOUT = preload("res://scripts/launcher/known_layout.gd")

func _parts() -> Array:
	return [_odd_seeds, _odd_names, _bad_names, _still_damaged, _in_lists, _odd_cuts]

# L'instance passe en 0.1.9, et ce monde y dit autre chose. less : ce qui n'y est plus.
func _grown(name: String, more := {}, less := []) -> PackedByteArray:
	_edit(data.path_join(Folders.INSTANCE), func(note: Dictionary) -> void: note.version = LATER_GAME)
	var folder := data.path_join(HOMES[name])
	_edit(folder.path_join(Copies.WorldMetadata.STATS_FILE), func(stats: Dictionary) -> void: stats.version_ouverture = LATER_GAME)
	var base := _base_of(name)
	base.merge({"nouveau": {"b": [1.5, "é"]}}, true)
	base.merge(more, true)
	for key: String in less:
		base.erase(key)
	_write(folder.path_join(Store.BASE_FILE), JSON.stringify(base, "  "))
	files[ids[name]] = _files(folder)
	Folders.forget_copies(data)
	return FileAccess.get_file_as_bytes(folder.path_join(Store.BASE_FILE))

# Comme la 0.1.9 le jetterait : sa ligne dit une graine que ce bureau comprend, le pire pour sa fiche.
func _toss_later(bin: GDScript, name: String) -> bool:
	var folder := data.path_join(HOMES[name])
	var id: Variant = _base_of(name).get("id")
	var list := data.path_join(Folders.LIST)
	_edit(list, func(saved: Dictionary) -> void: saved.worlds = saved.worlds.filter(func(row: Dictionary) -> bool: return row.get("folder", "") != name))
	return bin.put_world(data, folder, Copies.home(folder), {"id": id, "name": name, "seed": 42.0, "folder": name})

func _beside(name: String) -> Array:
	return Folders.names_in(data.path_join(HOMES[name]), true).filter(func(each: String) -> bool: return each.begins_with(Store.BASE_FILE + "."))

func _odd_seeds() -> void:
	check(KNOWN_LAYOUT.later(LATER_GAME) and not KNOWN_LAYOUT.later(now), "the 0.1.9 is later than this desk")
	for name: String in HOMES:
		for seed: Variant in ["mille", {"a": 1}, [4, 2], true, null, "gone"]:
			_fresh()
			_build()
			var gone := str(seed) == "gone"
			var said := _grown(name, {} if gone else {"graine": seed}, ["graine"] if gone else [])
			check(_toss_later(Bin, name) and _item(name).version == LATER_GAME, "« %s », seed %s: goes" % [name, seed])
			var back := _return(_item(name))
			check(back == path.path_join(HOMES[name]) and FileAccess.get_file_as_bytes(data.path_join(HOMES[name]).path_join(Store.BASE_FILE)) == said and _beside(name).is_empty() and _bin_names().is_empty(), "comes back, its card byte for byte")
	# Sa note ne dit pas cette version : statistiques.json abîmé, ou jamais ouvert dans la 0.1.9, seulement renommé. L'instance où il va la dit.
	for version: String in ["", now]:
		_fresh()
		_build()
		var said := _grown("Racine", {"graine": "mille"})
		_write(data.path_join("mondes/Racine").path_join(Copies.WorldMetadata.STATS_FILE), "" if version.is_empty() else JSON.stringify({"version_ouverture": version}))
		check(_toss_later(Bin, "Racine") and _item("Racine").version == version and not _return(_item("Racine")).is_empty() and FileAccess.get_file_as_bytes(data.path_join("mondes/Racine/monde.json")) == said, "its note says « %s »: its instance says the 0.1.9" % version)

# Un identifiant d'une forme nouvelle reste ; pris, il change, et l'autre monde garde le sien.
func _odd_names() -> void:
	for id: String in ["neuf-0001", "Été_3", "b7e23ec2-9a1c-4f0e-8d55-0a1b2c3d4e5f"]:
		_fresh()
		_build()
		var said := _grown("Plage", {"id": id})
		_toss_later(Bin, "Plage")
		check(not _return(_item("Plage")).is_empty() and FileAccess.get_file_as_bytes(data.path_join(HOMES.Plage).path_join(Store.BASE_FILE)) == said, "« %s » stays, its card byte for byte" % id)
	_fresh()
	_build()
	_grown("Plage", {"id": "neuf-0001"})
	_toss_later(Bin, "Plage")
	_edit(data.path_join("mondes/Racine/monde.json"), func(base: Dictionary) -> void: base.id = "neuf-0001")
	check(not _return(_item("Plage")).is_empty() and Store.valid_id(_base_of("Plage").id) and _base_of("Racine").id == "neuf-0001" and _base_of("Plage").nouveau == {"b": [1.5, "é"]}, "taken by another world: a new one, and the rest stays")

# Il en prend un en chiffres, et ne sort jamais de mondes/.
func _bad_names() -> void:
	for id: String in ["..", ".", "../../dehors", "a/b", "a\\b", "C:", "C:/dehors", "a:b", "nul", "com1.txt", "fin.", " a", "", "*", "x".repeat(300)]:
		_fresh()
		_build()
		_grown("Racine", {"id": id})
		var outside := _outside()
		_toss_later(Bin, "Racine")
		var back := _return(_item("Racine"))
		var base := _base_of("Racine")
		check(back == path.path_join("mondes/Racine") and Store.valid_id(str(base.get("id", ""))) and base.get("graine") == 42.0 and base.get("nouveau") == {"b": [1.5, "é"]}, "« %s »: another one, in its folder: %s" % [id.left(20), base.get("id")])
		clean(_moved(_outside(), outside), "nothing outside its folder")

# Tout ce qui n'est ni ce monde, ni ses copies, ni la Poubelle, ni la liste (launcher/ : noté pendant que la Poubelle travaille dans l'instance).
func _outside() -> Dictionary:
	var result := _everything(place)
	for name: String in result.keys():
		if name.contains("/mondes/Racine") or name.contains("/applications/poubelle") or name.ends_with("/applications/") or name.ends_with("/launcher/") or name.contains("/copie-des-mondes") or name.get_file() == Folders.LIST:
			result.erase(name)
	return result

func _moved(got: Dictionary, wanted: Dictionary) -> Array:
	return (wanted.keys() + got.keys().filter(func(name: String) -> bool: return not wanted.has(name))).filter(func(name: String) -> bool: return got.get(name) != wanted.get(name))

# Vraiment abîmée : la note est la dernière à savoir sa graine.
func _still_damaged() -> void:
	for how: String in ["zeros", "half", "empty", "gone"]:
		_fresh()
		_build()
		_grown("Racine")
		_toss_later(Bin, "Racine")
		_harm(Bin.place_of(_item("Racine").id).path_join("Racine/monde.json"), how)
		check(not _return(_item("Racine")).is_empty() and _base_of("Racine").get("graine") == 42.0 and _base_of("Racine").get("id") == ids.Racine, "its card is %s: made again from the note" % how)

# Son instance est revenue à une ancienne version du jeu, en listes : elle ne montre que des identifiants en chiffres.
func _in_lists() -> void:
	_build()
	_grown("Racine", {"id": "neuf-0001"})
	_toss_later(Bin, "Racine")
	_change(OLD)
	check(not _return(_item("Racine")).is_empty() and _seen(OLD).get("Racine") == "default/" and Store.valid_id(_base_of("Racine").id) and _ghosts().is_empty(), "back to an older version: a number it can read, and it shows the world")
	_play_as(now)

func _odd_cuts() -> void:
	for single: bool in [false, true]:
		_fresh()
		_build()
		var said := _grown("Plage", {"id": "neuf-0001", "graine": "mille"})
		var others := _everything(data.path_join("mondes/Racine"))
		_toss_later(Bin, "Plage")
		_keep()
		var action := func(bin: GDScript) -> bool: return not bin.restore(_item("Plage").id).is_empty()
		var whole := _until(-1, single, action)
		var problems: Array = [] if whole.result else ["sans coupure : " + whole.error]
		for step in range(1 if single else 0, whole.done + 1):
			_again()
			var end := _until(step, single, action)
			Bin.tidy()
			for item: Dictionary in Bin.items():
				_return(item)
			if FileAccess.get_file_as_bytes(data.path_join(HOMES.Plage).path_join(Store.BASE_FILE)) != said or not _beside("Plage").is_empty() or not _bin_names().is_empty() or _everything(data.path_join("mondes/Racine")) != others:
				problems.append("%d (%s) : %s, Poubelle %s" % [step, end.last, _base_of("Plage"), _bin_names()])
		clean(problems, "comes back, %s each of its %d writes: byte for byte" % ["refused at" if single else "cut after", whole.done])
