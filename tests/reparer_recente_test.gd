extends "res://tests/reparer_test.gd"
# 0.1.3.11 (#495) : une instance d'une version du jeu plus récente que cet OrbMeka Bureau, rangée comme aujourd'hui (known_layout.gd). Ce que cette version a ajouté,
# partout où elle peut le faire, n'est ni touché ni dit abîmé ; ce qui est vraiment abîmé revient. Rangée autrement, ou on ne sait pas : rien n'est touché. Pareil pour
# « Un autre dossier » et les zips : la copie garde sa version du jeu, et tout ce que ce bureau n'a pas réparé.
const Known = preload("res://scripts/launcher/known_layout.gd")
const Elsewhere = preload("res://scripts/launcher/repair_elsewhere.gd")
const Versions = preload("res://scripts/launcher/repair_versions.gd")
const Backup = preload("res://scripts/launcher/backup.gd")
const LATER_GAME := "0.1.9"

func _parts() -> Array:
	return [_answers, _nothing_wrong, _broken, _not_guessed, _left_to_the_game, _lost_note, _cut_card, _friendly, _one_later_world, _unsure_world, _another_folder]

# --- Une instance de la 0.1.9, qui a ajouté un peu de tout ---

func _change(path: String, more: Dictionary, erased := []) -> void:
	var data: Dictionary = _json(path)
	data.merge(more, true)
	for key: String in erased:
		data.erase(key)
	_write(path, JSON.stringify(data, "\t"))

func _note() -> String:
	return tidy.path_join("instance.json")

# Les copies de sécurité de ce monde : [leurs dossiers].
func _copies(name: String) -> Array:
	return Repair._copies_in(Folders.names_in(Folders.copies_root(tidy)).map(func(home: String) -> String: return Folders.copies_root(tidy).path_join(home)), ids[tidy][name])

func _grow() -> void:
	_change(_note(), {"version": LATER_GAME, "saison": "hiver"})
	for name: String in ["Un", "Deux", "Trois", "Quatre", "Cinq", "Six"]:
		var world := _world(tidy, name)
		_change(world.path_join(STATS), {"version_ouverture": LATER_GAME, "meteores": 4, "voyages": [1, 2]})
		_change(world.path_join("monde.json"), {"generation": {"version": 99, "nouveau": {"a": [1, 2]}}, "theme": "jamais vu", "mode": "exploration", "nouveau": {"b": 3}, "animaux": {"dragon": 12, "lapin": "beaucoup"}})
		_write(world.path_join("joueur.json"), JSON.stringify({"position": [1, 2, 3], "inventaire": [{"objet": "aimant", "nombre": 900, "charge": 0.5}], "monture": "dragon"}))
		_write(world.path_join("saisons.json"), "[1, 2, 3]")
		_write(world.path_join("tempete.bin"), "XYZT rien de connu")
		# Un deuxième terrain dans le même monde.
		_write_bytes(world.path_join("dessous/zones/zone_0_0_0.bin"), FileAccess.get_file_as_bytes(world.path_join("zones/zone_0_0_0.bin")))
	# « Un » : ses copies sont de la même version ; « Quatre » : d'avant.
	for copy: String in _copies("Un"):
		for file: String in ["monde.json", STATS, "joueur.json"]:
			_copy(_world(tidy, "Un").path_join(file), copy.path_join(file))
	# D'autres façons d'écrire, dans des fichiers connus.
	_write(_world(tidy, "Six").path_join("objets.json"), "[{\"nouveau\": 1}]")
	_write(_world(tidy, "Six").path_join("zones/zone_9_9_9.bin"), "ZSTD un autre format")
	_change(_world(tidy, "Cinq").path_join("monde.json"), {"id": "neuf-0001", "graine": "mille"})
	_write(tidy.path_join("mondes/En famille/dossier.json"), JSON.stringify({"format": 2, "protection": {"genre": "code"}, "icone": "x"}))
	_write(_settings_file(tidy, tidy, "controles.json"), JSON.stringify([{"touche": "F", "geste": "voler"}]))
	_write(tidy.path_join("parametres/meteo/parametres-meteo.json"), "{\"neige\": true}")
	_change(tidy.path_join("worlds.json"), {"version": 2})
	# Des dossiers à elle, qui ressemblent à des choses perdues.
	_write(tidy.path_join("modeles/Ile/monde.json"), FileAccess.get_file_as_string(_world(tidy, "Un").path_join("monde.json")))
	_write(tidy.path_join("mondes/.fabrique/monde.json"), "{\"id\": \"5\", \"nom\": \"Brouillon\", \"graine\": 5}")
	_write(tidy.path_join("mondes-generaux.json"), "{}")

const OWN := ["-misplaced", "-hidden"]

func _in_tidy(files: Dictionary) -> Dictionary:
	var start := tidy.trim_prefix(base + "/") + "/"
	var result := {}
	for path: String in files:
		if path.begins_with(start):
			result[path] = files[path]
	return result

# Réparé : dans l'instance, seuls ces fichiers-là ont changé. Leur contenu d'avant la panne revient, sauf s'il est attendu autrement.
func _mended(label: String, wanted: Array, paths: Array, whole: Dictionary, back := true) -> void:
	var fixed := Repair.fix(_look(label, wanted + OWN))
	var missed := fixed.filter(func(each: Dictionary) -> bool: return not each.done)
	check(fixed.size() == wanted.size() and missed.is_empty(), label + ": repaired " + _told(missed))
	var now := _in_tidy(_files())
	# Un .tmp repris reste à côté : le jeu l'écrase au prochain enregistrement.
	for path: String in paths:
		_erase(path + ".tmp")
		now.erase(path.trim_prefix(base + "/") + ".tmp")
	var names := paths.map(func(path: String) -> String: return path.trim_prefix(base + "/"))
	var wrong := (whole.keys() + now.keys()).filter(func(path: String) -> bool: return now.get(path) != whole.get(path) and (back or not path in names))
	check(wrong.is_empty(), "%s: everything else is the same, byte for byte%s" % [label, "" if wrong.is_empty() else " — different: " + ", ".join(wrong)])

func _answers() -> void:
	check(Known.why_not(tidy).is_empty() and Known.why_not(old).is_empty() and Known.why_not("").is_empty(), "arranged as today: yes")
	_change(old.path_join("instance.json"), {}, ["rangement"])
	check(Known.why_not(old).is_empty(), "an old instance without the number: arranged as always")
	_change(_note(), {"version": LATER_GAME})
	check(Known.later(LATER_GAME) and not Known.later(Launcher.current_version()) and not Known.later("") and Known.why_not(tidy).is_empty(), "a later version of the game, arranged as today: yes")
	for note: String in ["{\"version\": \"0.1.9\"}", "{\"version\": \"0.1.9\", \"rangement\": \"deux\"}", "{\"version\": \"0.1.9\", \"rang", "{\"version\": \"0.1.9\", \"rangement\": 2}", "{\"version\": \"0.1.2.6\", \"rangement\": 2}"]:
		_write(_note(), note)
		check(Known.why_not(tidy).ends_with(Known.UPDATE_DESK), "« %s »: not known: %s" % [note, Known.why_not(tidy)])

func _nothing_wrong() -> void:
	_grow()
	_look("a later version of the game, nothing broken", OWN)
	var before := _files(true)
	Repair.fix(Repair.look())
	check(_files(true) == before, "repairing everything there changes nothing, not even a date")

func _broken() -> void:
	_grow()
	var whole := _in_tidy(_files())
	var six := _world(tidy, "Six")
	var one := _world(tidy, "Un")
	for how: String in ["half", "empty", "zeros"]:
		# Un bon fichier est resté à côté : il revient, avec tout ce que ce bureau ne connaît pas.
		for path: String in [six.path_join("monde.json"), six.path_join("joueur.json"), six.path_join("zones/zone_0_0_0.bin"), tidy.path_join("mondes/En famille/dossier.json"), _settings_file(tidy, tidy, "parametres-generaux.json"), _note()]:
			if not FileAccess.file_exists(path):
				check(false, "there is a file to break: " + path)
				continue
			var kind: String = {"monde.json": "base", "dossier.json": "folder", "instance.json": "note", "parametres-generaux.json": "settings"}.get(path.get_file(), "files")
			_break(path, how + " + tmp")
			# La fiche de l'instance est récrite : les mêmes choses dedans, toutes.
			_mended("%s, %s with its .tmp" % [path.get_file(), how], [kind], [path], whole, kind != "note")
			if kind == "note":
				check(_json(path) == JSON.parse_string(whole[path.trim_prefix(base + "/")].get_string_from_utf8()), "its card says exactly the same things")
				_write_bytes(path, whole[path.trim_prefix(base + "/")])
		# Sinon, d'une copie faite dans la même version.
		for file: String in ["monde.json", "joueur.json"]:
			_break(one.path_join(file), how)
			_mended("%s, %s, from a copy of the same version" % [file, how], ["base" if file == "monde.json" else "files"], [one.path_join(file)], whole, false)
			var now: Dictionary = _json(one.path_join(file))
			check(now.get("nouveau") == {"b": 3.0} and now.generation.version == 99 and now.id == ids[tidy]["Un"] if file == "monde.json" else now.get("monture") == "dragon", file + ": what is new in it is back too")
			_write_bytes(one.path_join(file), whole[one.path_join(file).trim_prefix(base + "/")])
		# Coupées, elles ne disent plus leur version, et ce qui était écrit après manque : la copie faite dans la version de l'instance l'a encore.
		_break(one.path_join(STATS), how)
		_mended("%s, %s, from a copy of the same version" % [STATS, how], ["files"], [one.path_join(STATS)], whole, false)
		var stats: Variant = _json(one.path_join(STATS))
		check(stats is Dictionary and stats.get("voyages") == [1.0, 2.0] and stats.get("version_ouverture") == LATER_GAME and stats.has("version_creation"), "%s, %s: what was written last is back too: %s" % [STATS, how, stats])
		_write_bytes(one.path_join(STATS), whole[one.path_join(STATS).trim_prefix(base + "/")])
	# La fiche coupée après son numéro : refaite dans sa version.
	_write(_note(), "{\"rangement\": 1, \"version\": \"0.1.9\", \"creation\": \"2026")
	_mended("its card is cut", ["note"], [_note()], whole, false)
	check(Instances.version_of(tidy) == LATER_GAME and _json(_note()).rangement == 1, "it is still in the 0.1.9")

# Rien de sûr : c'est dit, et rien ne change.
func _not_guessed() -> void:
	var cases := {
		"a world without a copy": [["-seed"], func() -> void: _break(_world(tidy, "Six").path_join("monde.json"), "half")],
		"a world whose copy is older": [["-seed"], func() -> void: _break(_world(tidy, "Quatre").path_join("monde.json"), "half")],
		"a file whose copy is older": [["-broken"], func() -> void: _break(_world(tidy, "Quatre").path_join("joueur.json"), "half")],
		"the properties of a folder": [["-folder"], func() -> void: _break(tidy.path_join("mondes/En famille/dossier.json"), "half")],
		"a setting": [["-settings"], func() -> void: _break(_settings_file(tidy, tidy, "parametres-generaux.json"), "half")],
		"the library of its launcher": [["-launcher"], func() -> void: _break(tidy.path_join("launcher/bibliotheque.json"), "half")],
		"the versions it played": [["-launcher"], func() -> void: _write(tidy.path_join("launcher/versions-jouees.json"), "[\"0.1.3.10\", {\"version\": \"0.1.9\"}, \"0.1.")],
	}
	for label: String in cases:
		_grow()
		cases[label][1].call()
		_only_said("a later version of the game, " + label, cases[label][0] + OWN)
	# Ses statistiques, coupées, ne disent plus que la version où le monde est né : la copie de ce temps-là n'est pas de la même version.
	_grow()
	var four := _world(tidy, "Quatre")
	_write(four.path_join(STATS), "{\"version_creation\": \"%s\", \"vers" % Repair._version_in(_copies("Quatre")[0]))
	_break(four.path_join("joueur.json"), "half")
	var cut := FileAccess.get_file_as_bytes(four.path_join("joueur.json"))
	Repair.fix(_look("a file whose copy is older, the end of the statistics lost", ["-broken", "files"] + OWN))
	check(FileAccess.get_file_as_bytes(four.path_join("joueur.json")) == cut, "a file whose copy is older, the end of the statistics lost: not taken from it")
	_reset()

# Ce que le jeu finit lui-même en s'ouvrant.
func _left_to_the_game() -> void:
	_grow()
	_write(tidy.path_join(Folders.PLAN), "{\"etapes\": [1, 2]}")
	_only_said("an arrangement stopped halfway", ["-arrange"] + OWN)
	_grow()
	var world := _world(tidy, "Un")
	var home: String = _copies("Un")[0].get_base_dir()
	_make(home.path_join(Repair.CUT[0]))
	_rename(world.path_join("joueur.json"), home.path_join(Repair.CUT[0]).path_join("joueur.json"))
	_look("a copy half taken back", ["-restore"] + OWN)
	_reset()

# Plus rien ne dit comment elle est rangée, ou c'est autrement.
func _lost_note() -> void:
	for note: String in ["", "{\"version\": \"0.1.9\", \"rang", "{\"version\": \"0.1.9\", \"rangement\": 2}"]:
		_grow()
		_break(_world(tidy, "Un").path_join("monde.json"), "half")
		if note.is_empty():
			_erase(_note())
		else:
			_write(_note(), note)
		_told_to_update(_look("its card says « %s »" % note, ["-newer"]))
		_only_said("its card says « %s »" % note, ["-newer"])

	# Rangée autrement entre le regard et le clic : pas même un dossier de plus.
	_reset()
	_break(_world(tidy, "Six").path_join("joueur.json"), "half + tmp")
	_delete_folder(tidy.path_join("launcher"))
	var found := Repair.look()
	_change(_note(), {"version": LATER_GAME, "rangement": 2})
	var before := _files(true)
	var fixed := Repair.fix(found)
	check(fixed.size() == 1 and not fixed[0].done and _files(true) == before, "arranged otherwise in the meantime: nothing is made there: " + _told(fixed))

# Le launcher lit encore une fiche abîmée (Instances._read_note) : réparée, elle est dans la même version, au même joueur, et rien de nouveau n'est pris pour abîmé.
func _cut_card() -> void:
	var card := "{\"creation\": \"2026-12-01T10:00:00\", %s\"joueur\": \"ab12cd34\", \"launcher\": 3, \"rangement\": 1, \"version\": \"%s\""
	for version: String in [LATER_GAME, Launcher.current_version()]:
		for more: String in ["", "\"icone\": oups, "]:
			var label := "a card in the %s %s" % [version, "without its last letter" if more.is_empty() else "damaged in the middle"]
			_write(_note(), card % [more, version])
			var file := _world(tidy, "Un").path_join("objets.json")
			if version == LATER_GAME:
				_write(file, "[{\"nouveau\": 1}]")
			var whole := FileAccess.get_file_as_string(file)
			check(Instances.version_of(tidy) == version, label + ": the launcher still reads it")
			Repair.fix(_look(label, ["note"]))
			var now: Variant = _json(_note())
			check(now is Dictionary and now.get("version") == version and now.get("joueur") == "ab12cd34", "%s: repaired, the same version and the same player: %s" % [label, now])
			check(FileAccess.get_file_as_string(file) == whole, label + ": its worlds do not change")
			_reset()

# Un numéro plus grand, mais que ce bureau peut lire (« lisible_des ») : il le garde.
func _friendly() -> void:
	_grow()
	_change(_note(), {"rangement": 3, Instances.READABLE: 1})
	var whole := _in_tidy(_files())
	var path := _world(tidy, "Six").path_join("joueur.json")
	_break(path, "half + tmp")
	_mended("arranged with a greater number, readable here", ["files"], [path], whole)

# Un seul monde ouvert par une version plus récente, dans une instance d'aujourd'hui.
func _one_later_world() -> void:
	var world := _world(tidy, "Quatre")
	_change(world.path_join(STATS), {"version_monde": LATER_GAME})
	_change(world.path_join("monde.json"), {"nouveau": 1})
	_write(world.path_join("objets.json"), "[1]")
	_look("one world opened by a later version", [])
	_break(world.path_join("monde.json"), "half")
	_only_said("one world opened by a later version, its card cut", ["-seed"])

# Ses statistiques sont là, mais ne disent plus sa version : peut-être une plus récente. Ses fichiers écrits autrement ne reviennent pas d'une vieille copie.
func _unsure_world() -> void:
	var world := _world(tidy, "Quatre")
	var stats := world.path_join(STATS)
	var later := func() -> void:
		_change(stats, {"version_monde": LATER_GAME, "version_ouverture": LATER_GAME})
		_write(world.path_join("objets.json"), "[{\"nouveau\": 1}]")
		_write(world.path_join("zones/zone_0_0_0.bin"), "ZSTD un autre format")
	for how: String in ["half", "zeros", "empty"]:
		later.call()
		_break(stats, how)
		_only_said("one later world, its statistics lost (%s)" % how, ["-broken"])
	later.call()
	_write(stats, "ZSTD un autre format")
	_only_said("one later world, its statistics written otherwise", ["-broken"])
	later.call()
	_break(stats, "zeros")
	_break(world.path_join("monde.json"), "half")
	_break(world.path_join("joueur.json"), "half")
	_only_said("one later world, its statistics, its card and its player lost", ["-broken"])
	if OS.has_feature("windows"):
		later.call()
		_break(world.path_join("joueur.json"), "half")
		var before := _files()
		var program := await _grab([stats])
		var found := Repair.look()
		Repair.fix(found)
		await _let_go(program, [stats])
		check(_kinds(found) == ["-held"] and _files() == before, "one later world, its statistics held by another program: nothing is touched: " + _told(found))
		_reset()
	# Un monde d'aujourd'hui : coupées seules, ou avec d'autres fichiers coupés, elles reviennent comme avant.
	for files: Array in [[STATS], [STATS, "joueur.json"], [STATS, "joueur.json", "monde.json"]]:
		for how: String in ["half", "zeros"]:
			for file: String in files:
				_break(world.path_join(file), how)
			var fixed := Repair.fix(_look("a world of today, %s (%s)" % [files, how], ["files"] if files.size() < 3 else ["base", "files"]))
			check(fixed.all(func(each: Dictionary) -> bool: return each.done) and Repair.look().is_empty(), "a world of today, %s (%s): repaired: %s" % [files, how, _told(fixed)])
			_reset()

# --- Un autre dossier, un zip ---

# Ses fichiers, sans les liens, les journaux, ni ce qui n'est qu'à elle.
func _content(folder: String) -> Dictionary:
	var result := {}
	var start := folder.trim_prefix(base + "/") + "/"
	var all := _files(false, folder)
	for path: String in all:
		var inside := path.trim_prefix(start)
		if not path.ends_with("/") and not inside.get_slice("/", 0) in ["launcher", "cache", "logs", "shader_cache", "instance.json"]:
			result[inside] = all[path]
	return result

func _another_folder() -> void:
	if not OS.has_feature("windows"):
		return
	Elsewhere.ready()
	Backup.calm = 0.0
	_grow()
	var far := base.path_join("la-bas/Beta")
	_copy_folder(tidy, far)
	var whole := _content(far)
	_copy(far.path_join("mondes/D Six/joueur.json"), far.path_join("mondes/D Six/joueur.json.tmp"))
	_break(far.path_join("mondes/D Six/joueur.json"), "half")
	var source := _files(true, far)
	var found := Elsewhere.examine(far)
	check(found.why.is_empty() and found.source == LATER_GAME, "looked at: %s" % [found])
	for asked: String in ["", Launcher.current_version(), "0.1.3.5"]:
		var made := Elsewhere.bring(far, "Reprise", asked)
		check(made.made.size() == 1, "asked for « %s »: brought here: %s" % [asked, Elsewhere.last_error])
		if made.made.is_empty():
			continue
		var there: String = made.made[0]
		check(Instances.version_of(there) == LATER_GAME and _json(there.path_join("instance.json")).get("saison") == "hiver", "it stays in the 0.1.9, never lowered")
		_same(_content(there), whole, "brought here")
		_delete_folder(there)
	var beside := trial.path_join("a-part")
	_make(beside)
	var apart := Elsewhere.bring_apart(far, beside)
	check(apart.made.size() == 1, "repaired beside: " + Elsewhere.last_error)
	if not apart.made.is_empty():
		_same(_content(apart.made[0]), whole, "beside")
		check(_json(apart.made[0].path_join("instance.json")).version == LATER_GAME, "beside, still in the 0.1.9")
	# Le même, dans un zip.
	var zip := trial.path_join("Beta.zip")
	var packer := ZIPPacker.new()
	check(_in_trial(zip) and packer.open(zip) == OK, "a zip is made")
	var files := _files(false, far)
	for path: String in files:
		if not path.ends_with("/"):
			packer.start_file("Beta/" + path.trim_prefix(far.trim_prefix(base + "/") + "/"))
			packer.write_file(files[path])
			packer.close_file()
	packer.close()
	var opened := Elsewhere.bring(zip, "Du zip")
	check(opened.made.size() == 1, "from a zip: " + Elsewhere.last_error)
	if not opened.made.is_empty():
		_same(_content(opened.made[0]), whole, "from a zip")
		check(Instances.version_of(opened.made[0]) == LATER_GAME, "from a zip, still in the 0.1.9")
		_delete_folder(opened.made[0])
	# À côté d'une plus ancienne : chacune sa version.
	_copy_folder(old, base.path_join("la-bas/Alpha"))
	var both := Elsewhere.bring(base.path_join("la-bas"), "Deux")
	var versions: Array = both.made.map(func(path: String) -> String: return Instances.version_of(path))
	versions.sort()
	check(versions == [Launcher.current_version(), LATER_GAME], "two instances, each in its version: %s %s" % [versions, Elsewhere.last_error])
	for path: String in both.made:
		_delete_folder(path)
	check(_files(true, far) == source, "the chosen folder did not change, not even a date")
	# Dans une instance : jamais changée de version.
	check(Versions.guess(tidy).target == LATER_GAME and Versions.allowed(tidy, LATER_GAME).ok and not Versions.allowed(tidy, Launcher.current_version()).ok and not Versions.allowed(old, LATER_GAME).ok, "it keeps its version, and no other is put there")
	var before := _files(true, tidy)
	check(Versions.turn(tidy, Launcher.current_version()).is_empty() and Versions.turn(tidy, LATER_GAME) == tidy and _files(true, tidy) == before, "nothing moves: " + Versions.last_error)
	# On ne sait pas comment elle est rangée.
	for note: String in ["{\"version\": \"0.1.9\"}", "{\"version\": \"0.1.9\", \"rangement\": 2}"]:
		_write(far.path_join("instance.json"), note)
		check(Elsewhere.bring(far, "Reprise").made.is_empty() and Elsewhere.last_error.ends_with(Known.UPDATE_DESK) and Elsewhere.bring_apart(far, beside).made.is_empty(), "« %s »: refused: %s" % [note, Elsewhere.last_error])
	# Un monde seul ne dit pas de quelle organisation il vient : jamais mis dans une version plus ancienne que la sienne.
	check(Elsewhere.bring(far.path_join("mondes/D Un"), "Seul").made.is_empty() and not Elsewhere.last_error.contains(Known.UPDATE_DESK), "a world alone: refused: " + Elsewhere.last_error)
	Backup.calm = 2.0
	Elsewhere.forget(true)
	_delete_folder(beside)
	_erase(zip)

func _same(now: Dictionary, whole: Dictionary, label: String) -> void:
	var wrong := (whole.keys() + now.keys()).filter(func(path: String) -> bool: return now.get(path) != whole.get(path) and not path.ends_with("joueur.json.tmp"))
	check(wrong.is_empty(), "%s: repaired, and everything else is the same, byte for byte%s" % [label, "" if wrong.is_empty() else " — different: " + ", ".join(wrong)])
