extends "res://tests/reparer_recente_test.gd"
# 0.1.3.11 (#495) : tout ce qu'OrbMeka Bureau fait, hors « Réparer », d'une instance dont la version du jeu est plus récente que lui : la lancer et revenir, changer sa version,
# copier ses mondes, les reprendre d'une copie, la renommer, la déplacer, la jeter, la sauvegarder, y mener un raccourci. Ce que cette version a ajouté est toujours là
# ensuite : fichiers, réglages, et valeurs d'un genre que ce bureau ne connaît pas.
const Guard = preload("res://scripts/launcher/desk_guard.gd")
const Rules = preload("res://scripts/launcher/file_rules.gd")
const Trash = preload("res://scripts/launcher/trash_bin.gd")
const Shortcuts = preload("res://scripts/launcher/world_shortcuts.gd")
const Storage = preload("res://scripts/launcher/storage.gd")
const EVEN_LATER := "0.1.10"

func _parts() -> Array:
	return [_play, _later_still, _back_to_this_one, _back_to_lists, _sent, _taken_back, _moved, _saved]

# --- Une 0.1.9 dont les mondes s'ouvriraient presque ici ---

const ODD := {"attributs": {"force": 2.0, "liste": [1.0, 2.0], "nom": "x"}, "regles": {"vol": true, "vent": 3.0}, "animaux": {"dragon": 12.0, "lapin": "beaucoup", "ours": 1.5},
	"mode_de_jeu": "expert", "objets_a_la_mort": {"genre": "coffre"}, "difficulte": 7.0, "cycle_lune": "lent", "creatif_utilise": "souvent", "nouveau": {"b": 3.0}, "autres_reglages": {"saison": [1.0]}}
const ODDER := {"attributs": [1.0, 2.0], "regles": "aucune", "animaux": "tous", "terrain": 4.0, "nouveau": null}

func _odd() -> void:
	_grow()
	var before: Dictionary = JSON.parse_string(_was(_world(tidy, "Deux").path_join("monde.json")).get_string_from_utf8())
	for name: String in ["Deux", "Trois", "Quatre", "Six"]:
		_change(_world(tidy, name).path_join("monde.json"), {"generation": before.generation, "mode": before.mode}.merged(ODDER if name == "Trois" else ODD), ["theme"])
	_change(_world(tidy, "Six").path_join("monde.json"), {"mode": "exploration"})
	var list := tidy.path_join("worlds.json")
	var lines: Dictionary = _json(list)
	lines.tri = "date"
	for line: Dictionary in lines.worlds:
		line.rang = 4.0
	_write(list, JSON.stringify(lines, "\t"))

func _data(path: String) -> String:
	return Instances.data_of(path, true)

# Ce que disent ses mondes, où qu'ils soient dans l'instance : {identifiant: {"base": monde.json, "files": les autres fichiers}} ; et ses copies de sécurité.
func _worlds_in(path: String) -> Dictionary:
	var result := {}
	for file: String in _files(false, path):
		if file.get_file() != "monde.json" or file.contains("/copie-des-mondes/") or file.contains("/mondes-copies/") or file.contains("/copies/") or file.contains("/."):
			continue
		var folder := base.path_join(file).get_base_dir()
		if not folder.contains("/mondes"):
			continue
		var files := {}
		var inside := _files(false, folder)
		for each: String in inside:
			var name := each.trim_prefix(folder.trim_prefix(base + "/") + "/")
			if not name.begins_with("copies/") and name != "monde.json":
				files[name] = inside[each]
		var said: Dictionary = _json(base.path_join(file))
		result[said.id] = {"base": said, "files": files}
	return result

# more : ce que l'opération a le droit de changer dans monde.json.
func _kept(label: String, now: Dictionary, before: Dictionary, more := []) -> void:
	var lost := []
	for id: String in before:
		if not now.has(id):
			lost.append("%s is gone" % before[id].base.nom)
			continue
		var name: String = before[id].base.nom
		for key: String in before[id].base:
			if not key in more and not (now[id].base.has(key) and Store.same_json([now[id].base[key]], [before[id].base[key]])):
				lost.append("%s, %s: %s → %s" % [name, key, before[id].base[key], now[id].base.get(key, "nothing")])
		if now[id].files != before[id].files:
			lost.append("%s: its files" % name)
	check(lost.is_empty(), label + ": its worlds say all they said" + ("" if lost.is_empty() else " — lost: " + " / ".join(lost)))

# Sans les notes du launcher, ni les copies de sécurité faites en plus.
func _same_there(label: String, whole: Dictionary, but := []) -> void:
	var now := _in_tidy(_files())
	var start := tidy.trim_prefix(base + "/") + "/"
	var wrong := (whole.keys() + now.keys()).filter(func(path: String) -> bool:
		var inside := path.trim_prefix(start)
		return now.get(path) != whole.get(path) and not inside.begins_with("launcher/") and not inside in but and not (inside.begins_with("copie-des-mondes/") and not whole.has(path)))
	check(wrong.is_empty(), "%s: the same, byte for byte%s" % [label, "" if wrong.is_empty() else " — different: " + ", ".join(wrong.slice(0, 8))])

func _all_copied(label: String, before: Dictionary) -> void:
	# Ce que dit chaque copie : il y en a une de l'état d'avant.
	var copies := []
	for file: String in _files(false, Folders.copies_root(tidy)):
		if file.get_file() == "monde.json":
			copies.append(_json(base.path_join(file)))
	var without := before.keys().filter(func(id: String) -> bool: return before[id].base.graine is float and not copies.any(func(copy: Dictionary) -> bool: return Store.same_json(copy, before[id].base)))
	check(without.is_empty(), label + ": each world was copied first%s" % ["" if without.is_empty() else " — not: %s" % [without]])

# --- Lancer, et revenir ---

func _play() -> void:
	_odd()
	var whole := _in_tidy(_files())
	var index := Instances.index_of(tidy)
	check(Instances.worlds_settled(tidy, LATER_GAME) and Rules.pending_in(tidy).is_empty(), "nothing to arrange before playing")
	check(Instances.arrange_worlds(tidy, LATER_GAME), "asked anyway: fine: " + Instances.last_error)
	_same_there("arranged for its own version", whole)
	Instances.chosen = tidy
	Instances._note_return()
	var risk := Copies.at_risk(index, LATER_GAME)
	check(risk.is_empty(), "played in its own version: no world in danger")
	check(Copies.before_launch(index, LATER_GAME, risk) and Copies.waiting(), "noted before the game opens")
	_same_there("before the game opens", whole)
	# Le jeu a joué « Deux », et ajouté un monde.
	_write(_world(tidy, "Deux").path_join("joueur.json"), "{\"position\": [9, 9, 9], \"monture\": \"tigre\"}")
	whole = _in_tidy(_files())
	check(Guard._read(Instances, tidy) == {"open": false, "stay": false} and not Copies.waiting(), "the guard reads the return, with nothing to ask")
	_same_there("back from the game, read by the guard", whole)
	Instances.chosen = ""
	Instances._note_return()

# --- Changer sa version ---

# Comme launcher_page.gd (change_version).
func _turn(version: String) -> bool:
	var index := Instances.index_of(tidy)
	if not Copies.protect(index, "avant de passer à la " + version):
		return false
	if not Folders.knows(version) and not Instances.arrange_worlds(tidy, version):
		return false
	return Instances.set_version(tidy, version) == tidy and (not Folders.knows(version) or Instances.arrange_worlds(tidy, version))

func _later_still() -> void:
	_odd()
	var whole := _in_tidy(_files())
	var before := _worlds_in(tidy)
	check(_turn(EVEN_LATER) and Instances.version_of(tidy) == EVEN_LATER, "to a later version still: " + Instances.last_error)
	_same_there("to a later version still", whole, ["instance.json"])
	check(_json(_note()).get("saison") == "hiver" and _json(_note()).rangement == 1, "its card keeps the rest")
	_all_copied("to a later version still", before)
	# D'une ancienne version à une plus récente que ce bureau : ses mondes quittent les listes, rien de plus.
	_reset()
	check(Instances.set_version(stay, LATER_GAME) == stay and Instances.arrange_worlds(stay, LATER_GAME) and Instances.worlds_settled(stay, LATER_GAME), "from the lists straight to a later version: " + Instances.last_error)
	check(_worlds_in(stay).size() == 6 and not DirAccess.dir_exists_absolute(stay.path_join("mondes-versions")), "its six worlds are in real folders")
	var read: Dictionary = _read_all()[stay]
	# L'ancienne version ne voyait pas celui du dossier protégé.
	check(read.size() == 6 and known[stay].keys().all(func(name: String) -> bool: return read.get(name) == known[stay][name]), "each with its name and its seed")

func _back_to_this_one() -> void:
	for version: String in [Launcher.current_version(), "0.1.3.5"]:
		_odd()
		var whole := _in_tidy(_files())
		var before := _worlds_in(tidy)
		check(_turn(version) and Instances.version_of(tidy) == version, "back to the %s: %s" % [version, Instances.last_error])
		_kept("back to the " + version, _worlds_in(tidy), before)
		var list: Dictionary = _json(tidy.path_join("worlds.json"))
		check(list.get("tri") == "date" and list.worlds.size() == 4 and list.worlds.all(func(line: Dictionary) -> bool: return line.get("rang") == 4.0), "back to the %s: its list keeps what it had: %s" % [version, list])
		if version != "0.1.3.5":
			_same_there("back to the " + version, whole, ["instance.json", "worlds.json", "mondes-versions.json"])
			_all_copied("back to the " + version, before)
		check(_turn(LATER_GAME), "and forth: " + Instances.last_error)
		_kept("and forth", _worlds_in(tidy), before)

func _back_to_lists() -> void:
	for version: String in ["0.1.3.3", "0.1.2.6", "0.0.5.20"]:
		_odd()
		var before := _worlds_in(tidy)
		check(_turn(version) and Instances.version_of(tidy) == version, "back to the %s: %s" % [version, Instances.last_error])
		_kept("back to the " + version, _worlds_in(tidy), before, ["dossier", "dossier_suivant"])
		check(_turn(LATER_GAME), "and forth: " + Instances.last_error)
		var now := _worlds_in(tidy)
		_kept("the %s, and forth" % version, now, before, ["dossier_suivant"])
		check(_json(tidy.path_join("worlds.json")).get("tri") == "date", "the %s, and forth: its list keeps what it had" % version)
		# Un réglage que l'ancienne version a vraiment changé reste changé.
		_odd()
		check(_turn(version), "again")
		for list: String in ["worlds.json", "mondes-versions.json"]:
			var lines: Variant = _json(tidy.path_join(list))
			if not lines is Dictionary:
				continue
			for line: Variant in lines.worlds:
				if line is Dictionary and line.id == ids[tidy]["Deux"]:
					line.game_mode = "survival"
					line.attributes = {"force": 5.0}
					_write(tidy.path_join(list), JSON.stringify(lines, "\t"))
		check(_turn(LATER_GAME), "and forth")
		var two: Dictionary = _worlds_in(tidy)[ids[tidy]["Deux"]].base
		check(two.mode_de_jeu == "survival" and two.attributs.force == 5.0 and two.attributs.get("liste") == [1.0, 2.0], "the %s changed a setting: it stays changed, the rest is there: %s %s" % [version, two.mode_de_jeu, two.attributs])

# --- Copier ses mondes ailleurs, et l'inverse ---

func _sent() -> void:
	for to: String in [stay, old]:
		_odd()
		var whole := _in_tidy(_files())
		var before := _worlds_in(tidy)
		var batch := {}
		var there: Array = _worlds_in(to).keys()
		for name: String in ["Un", "Deux", "Trois", "Quatre", "Six"]:
			var sent := Copies.send(Instances.index_of(tidy), ids[tidy][name], Instances.index_of(to), Instances.version_of(to), batch)
			check(not sent.is_empty(), "« %s » is copied to an older instance: %s" % [name, Copies.last_error])
		batch.clear()
		_same_there("copied to an older instance", whole)
		var now := _worlds_in(to)
		for id: String in there:
			now.erase(id)
		check(now.size() == 5, "five worlds arrived")
		_kept("copied to an older instance", now, before.duplicate().merged({}).keys().filter(func(id: String) -> bool: return id != "neuf-0001").reduce(func(some: Dictionary, id: String) -> Dictionary: return some.merged({id: before[id]}), {}), ["dossier"])
	# Un monde d'aujourd'hui dans la 0.1.9.
	_odd()
	var whole := _in_tidy(_files())
	var arrived := Copies.send(Instances.index_of(old), ids[old]["Six"], Instances.index_of(tidy), LATER_GAME)
	check(not arrived.is_empty(), "a world of today is copied into it: " + Copies.last_error)
	var list: Dictionary = _json(tidy.path_join("worlds.json"))
	check(list.tri == "date" and list.version == 2.0 and list.worlds.size() == 5, "its list has one more line, and all it had")
	var inside := Folders.inside(tidy, Copies.find(Instances.index_of(tidy), ids[old]["Six"]).folder)
	var start := tidy.trim_prefix(base + "/") + "/"
	var now := _in_tidy(_files())
	for path: String in now.keys():
		if path.begins_with(start + "mondes/" + inside + "/"):
			now.erase(path)
	var wrong := (whole.keys() + now.keys()).filter(func(path: String) -> bool: return whole.get(path) != now.get(path) and not path.begins_with(start + "launcher/") and path != start + "worlds.json")
	check(wrong.is_empty(), "nothing else moved in it: %s" % [wrong])

# --- Reprendre une copie de sécurité ---

func _taken_back() -> void:
	_odd()
	var index := Instances.index_of(tidy)
	# Du terrain rangé comme ce bureau ne le connaît pas : dans le doute, rien ne bouge.
	var two: String = Copies.find(index, ids[tidy]["Quatre"]).folder
	var untouched := _in_tidy(_files())
	check(not Copies.restore(index, ids[tidy]["Quatre"], Copies.list(two)[0].name), "a second ground in a world: refused: " + Copies.last_error)
	_same_there("a second ground in a world", untouched)
	for name: String in ["Deux", "Trois", "Quatre", "Six"]:
		_delete_folder(_world(tidy, name).path_join("dessous"))
	for name: String in ["Deux", "Trois", "Quatre", "Six"]:
		var id: String = ids[tidy][name]
		var before := _worlds_in(tidy)
		var folder: String = Copies.find(index, id).folder
		check(not Copies.ensure(folder, Copies.find(index, id).item, "essai").is_empty(), "%s: copied: %s" % [name, Copies.last_error])
		var copy: String = Copies.list(folder)[0].name
		_change(folder.path_join("monde.json"), {"nouveau": "autre", "attributs": {"force": 1}, "animaux": {}})
		_write(folder.path_join("saisons.json"), "[9]")
		check(Copies.restore(index, id, copy), "%s: taken back: %s" % [name, Copies.last_error])
		_kept("%s, taken back" % name, _worlds_in(tidy), before)
	var list: Dictionary = _json(tidy.path_join("worlds.json"))
	check(list.tri == "date" and list.version == 2.0 and list.worlds.size() == 4, "its list has all it had")

# --- Renommer, déplacer, jeter, reprendre ; un raccourci ---

func _moved() -> void:
	_odd()
	var whole := _content(tidy)
	Instances.choose("")
	var where := Instances.rename(tidy, "Plus tard")
	check(not where.is_empty() and where != tidy, "renamed: " + Instances.last_error)
	_same(_content(where), whole, "renamed")
	where = Instances.move_to(where, Instances.root.path_join("Souvenirs"))
	check(where.contains("Souvenirs"), "moved: " + Instances.last_error)
	_same(_content(where), whole, "moved")
	Desk.forced = true
	var made := Shortcuts.make(old_or_new(), where, ids[tidy]["Deux"])
	check(not made.is_empty(), "a shortcut leads to one of its worlds: " + Shortcuts.last_error)
	_same(_content(where), whole, "a shortcut leads there")
	check(Instances.trash(where), "in the bin: " + Instances.last_error + Trash.last_error)
	var bin: Array = Trash.items()
	check(bin.size() == 1 and Trash.restore(bin[0].id), "taken back from the bin: " + Trash.last_error)
	_same(_content(where), whole, "taken back from the bin")
	check(not Storage.why_not_worlds(where).is_empty(), "one of its worlds alone does not go to the bin: " + Storage.why_not_worlds(where))
	# Un de ses mondes, jeté par le jeu lui-même, puis remis par ce bureau.
	for name: String in ["Deux", "Trois", "Quatre", "Six"]:
		var at := Copies.find(Instances.index_of(where), ids[tidy][name])
		var said := FileAccess.get_file_as_bytes(at.folder.path_join("monde.json"))
		check(Trash.put_world(_data(where), at.folder, "", at.item) and not DirAccess.dir_exists_absolute(at.folder), "« %s » goes to the bin: %s" % [name, Trash.last_error])
		check(not Trash.restore(Trash.items()[0].id).is_empty() and FileAccess.get_file_as_bytes(at.folder.path_join("monde.json")) == said, "« %s » is taken back, its card untouched: %s" % [name, Trash.last_error])
	Desk.forced = false
	check(Instances.move_to(where, "") != "" and not Instances.rename(Instances.root.path_join("Plus tard"), "Dossiers").is_empty(), "back to its place")

const Desk = preload("res://scripts/launcher/desk.gd")

# Une instance où ranger le raccourci.
func old_or_new() -> String:
	return Instances._all().filter(func(path: String) -> bool: return Instances.name_of(path) == "Neuve")[0]

# --- « Tout sauvegarder », et le zip ---

func _saved() -> void:
	if not OS.has_feature("windows"):
		return
	_odd()
	Backup.calm = 0.0
	var whole := _content(tidy)
	Desk.forced = true
	var saved := Backup.make()
	check(not saved.is_empty(), "everything is saved: " + Backup.last_error)
	if not saved.is_empty():
		var copy: Array = _files(false, saved).keys().filter(func(path: String) -> bool: return path.ends_with("/Dossiers/instance.json"))
		check(copy.size() == 1, "it is in the save")
		if copy.size() == 1:
			# Trop profondes pour elle, les copies de sécurité y sont à part (backup.gd : ASIDE).
			var there := _content(base.path_join(copy[0]).get_base_dir())
			var every: Array = _files(false, saved).values()
			var missing := whole.keys().filter(func(path: String) -> bool: return there.get(path) != whole[path] and not (path.begins_with("copie-des-mondes/") and whole[path] in every))
			check(missing.is_empty(), "saved: the same, byte for byte: %s" % [missing])
	_same(_content(tidy), whole, "while saving")
	Desk.forced = false
	Backup.calm = 2.0
