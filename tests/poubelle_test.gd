extends "res://tests/rangement_mondes_test.gd"
# 0.1.3.6 (#444) : la Poubelle du bureau (scripts/launcher/trash_bin.gd). Trois buts : ce qui y va revient exactement comme avant ; coupée après chacune de ses
# écritures, ou avec un fichier refusé, rien n'est perdu ni doublé ; et rien ne s'efface tout seul sans avoir été annoncé, même avec une horloge fausse.
# Les coupures sont à part, pour rester court : poubelle_coupures_test.gd et poubelle_refus_test.gd. Tout dans un faux dossier de données. Une seule partie : … --script res://tests/poubelle_test.gd -- _days
const Instances = preload("res://scripts/launcher/instances.gd")
const Bin = preload("res://scripts/launcher/trash_bin.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Cuts = preload("res://tests/rangement_coupures_test.gd")
const DAY := 86400
# Un fichier ouvert n'empêche de rien déplacer sur Linux (l'Action GitHub).
var windows := OS.has_feature("windows")
var now := Metadata.game_version()
# Le vrai dossier de l'instance d'essai ; data : son adresse, par le lien, comme le jeu.
var path := ""
var before := {}

func _initialize() -> void:
	PLACE = "poubelle-%d" % OS.get_process_id()
	super()

# La page attend des images : avant les autres parties, qui n'en attendent pas.
func _run() -> void:
	var wanted := OS.get_cmdline_user_args()
	var real_root: String = Launcher.root
	if (wanted.is_empty() and _there_and_back in _parts()) or "_page" in wanted:
		_fresh()
		print("--- _page")
		await _page()
	Launcher.root = real_root
	super()

func _parts() -> Array:
	return [_there_and_back, _from_the_game, _taken, _damaged, _instances, _default_again, _elsewhere, _twin, _older, _days, _clock, _by_hand, _links, _deep, _in_use, _played, _no_room]

func _forget_old() -> void:
	for name in _names(Essais.ROOT):
		var started := FileAccess.get_modified_time(Essais.ROOT.path_join(name).path_join(STARTED))
		if name.begins_with("poubelle-") and started > 0 and Time.get_unix_time_from_system() - started > 3600.0:
			Essais.effacer(name)

# --- Outils ---

func _fresh() -> void:
	place = ProjectSettings.globalize_path(Essais.dossier(PLACE))
	_write(place.path_join(STARTED), "")
	Instances.common = place.path_join("Godot/app_userdata/OrbMeka")
	Instances.root = Instances.common.get_base_dir().path_join(Instances.FOLDER)
	Instances.here = ""
	Instances.chosen = ""
	Launcher.root = Instances.common.path_join("launcher")
	DirAccess.make_dir_recursive_absolute(Launcher.root)
	Folders.during = ""
	Bin.clock = 0
	Bin._announced.clear()
	ids = {}
	files = {}
	_play_as(now)
	path = Instances.create("", "Essai", now, Instances.FRESH)
	data = Instances.data_of(path, true)
	Folders.forget_copies(data)

# La version du jeu change ; le reste de instance.json ne bouge pas.
func _version(version: String, folder := data) -> void:
	_edit(folder.path_join(Folders.INSTANCE), func(note: Dictionary) -> void: note.version = version)
	_play_as(version)

func _add(tree: Tree_, name: String, inside := "") -> String:
	if not inside.is_empty() and tree.folder_named(inside).is_empty():
		tree.create_folder(Folders.parent_of(inside), inside.get_file())
	tree.create_in = inside
	var item := tree.create_world(name, "42")
	tree.create_in = ""
	_play(tree.world_folder(item.id), "début de " + name)
	ids[name] = item.id
	files[item.id] = _files(tree.world_folder(item.id))
	return item.id

# Trois mondes, chacun avec ses copies de sécurité : un directement dans mondes/, un dans un dossier, un voisin.
func _build() -> void:
	var tree := _tree()
	_add(tree, "Racine")
	_add(tree, "Plage", "Souvenirs/Été")
	_add(tree, "Voisin", "Souvenirs/Été")
	Copies.protect(data.path_join(Folders.LIST), "essai")
	Folders.forget_copies(data)

func _bin_names() -> Array:
	return _names(Bin.folder())

# Tout ce qui compte dans l'instance : où est chaque monde dans le jeu, ses fichiers, ses copies de sécurité, sa ligne.
func _state() -> Dictionary:
	Folders.forget_copies(data)
	var copies := {}
	var root := Folders.copies_root(data)
	for home: String in _names(root):
		var id := str(_read(root.path_join(home).path_join(Folders.COPIES_NOTE)).get("id", home))
		for name: String in _names(root.path_join(home)):
			copies[id + "/" + name] = _everything(root.path_join(home).path_join(name))
	var worlds := {}
	for id: String in files:
		for found: String in _on_disk().get(id, []):
			worlds[id] = _files(data.path_join(found))
			for name: String in _names(data.path_join(found).path_join(Copies.FOLDER)):
				copies[id + "/" + name] = _everything(data.path_join(found).path_join(Copies.FOLDER).path_join(name))
	return {"places": _placed() if Folders.on(data) else _seen(OLD), "worlds": worlds, "copies": copies, "ghosts": _ghosts()}

func _compare(got: Dictionary, wanted: Dictionary) -> Array:
	var problems: Array = _differences(got.places, wanted.places) + got.ghosts
	for id: String in wanted.worlds:
		if got.worlds.get(id) != wanted.worlds[id]:
			problems.append("%s : pas les mêmes fichiers" % _name_of(id))
	for copy: String in wanted.copies:
		if got.copies.get(copy) != wanted.copies[copy]:
			problems.append("copie %s perdue ou changée" % copy)
	if got.copies.size() != wanted.copies.size():
		problems.append("%d copies au lieu de %d" % [got.copies.size(), wanted.copies.size()])
	return problems

# Chaque monde une seule fois en comptant les instances et la Poubelle, tous ses fichiers intacts.
func _nowhere_else() -> Array:
	return _whole(Instances.root.get_base_dir())

# L'adresse du monde de ce nom dans la Poubelle ({} : il n'y est pas).
func _item(name: String) -> Dictionary:
	for item: Dictionary in Bin.items():
		if item.name == name:
			return item
	return {}

func _throw(name: String) -> bool:
	var tree := _tree()
	var done := tree.trash_world(ids[name])
	if not done:
		print("   ", tree.last_error)
	return done

func _return(item: Dictionary, to := "") -> String:
	var done := Bin.restore(item.get("id", ""), to)
	if done.is_empty():
		print("   ", "où ?" if Bin.needs_place else Bin.last_error)
	return done

func _note_of(item: Dictionary) -> String:
	return Bin.place_of(item.id).path_join(Bin.NOTE)

# Comme une autre ouverture du programme.
func _open_again() -> void:
	Bin._announced.clear()
	Bin.tidy()

# --- Les parties ---

func _there_and_back() -> void:
	# Chargée avant la première image du bureau : ce qui ne sert qu'aux « Anciennes versions du jeu » attend.
	check(not ResourceLoader.has_cached("res://scripts/launcher/old_worlds.gd"), "old_worlds.gd is not read until it is needed")
	_build()
	before = _state()
	check(before.places == {"Racine": "", "Plage": "Souvenirs/Été", "Voisin": "Souvenirs/Été"} and before.copies.size() == 3, "three worlds, one safety copy each")
	check(Bin.on() and Bin.items().is_empty() and Bin.used() == 0 and Bin.days() == 60 and not DirAccess.dir_exists_absolute(Bin.folder()), "at first: empty, 60 days, no folder made")
	check(Bin.folder() == Instances.common.get_base_dir().path_join("OrbMeka-bureau/applications/poubelle/contenu"), "beside the instances, on the same disk")
	check(_throw("Plage") and _throw("Racine"), "two worlds go in the bin")
	var gone := _state()
	check(gone.places == {"Voisin": "Souvenirs/Été"} and gone.copies.size() == 1 and gone.ghosts.is_empty(), "with their safety copies, and no line left behind")
	clean(_nowhere_else(), "nothing lost on the way")
	var item := _item("Plage")
	check(Bin.items().size() == 2 and item.kind == "monde" and item.from == "Essai › Souvenirs › Été" and item.version == now and item.days_left == 60 and not item.announced and not item.damaged, "known: a world, from where, its version, 60 days left: " + str(item))
	check(absf(item.date - Time.get_unix_time_from_system()) < 60 and item.size == -1, "its date; its size is counted later")
	Bin.tidy()
	check(_item("Plage").size > 100 and Bin.used() == _item("Plage").size + _item("Racine").size, "sizes counted at rest, and added up")
	check(Bin.items()[0].date >= Bin.items()[1].date, "the most recent first")
	for name: String in ["Racine", "Plage"]:
		var back := _return(_item(name))
		check(not back.is_empty() and Bin.last_error.is_empty() and Bin.landed.instance == path and Bin.landed.name == name and DirAccess.dir_exists_absolute(back), "« %s » comes back: %s" % [name, back.trim_prefix(path)])
	clean(_compare(_state(), before), "exactly as before: places, files, safety copies, list")
	check(_bin_names().is_empty(), "and the bin is empty")
	# Ses copies restent, si le joueur le veut.
	var tree := _tree()
	check(tree.trash_world(ids.Plage, true) and not DirAccess.dir_exists_absolute(Bin.place_of(_item("Plage").id).path_join(Bin.COPIES)) and _state().copies.size() == 3, "its safety copies can stay in the instance")
	check(not _return(_item("Plage")).is_empty(), "back again")
	clean(_compare(_state(), before), "and it finds them again")
	# Rien de ce que cette version ne connaît ne se perd.
	var base := data.path_join("mondes/Racine/monde.json")
	_edit(base, func(note: Dictionary) -> void: note.plus_tard = {"a": 1.5})
	var bytes := FileAccess.get_file_as_bytes(base)
	_throw("Racine")
	_return(_item("Racine"))
	check(FileAccess.get_file_as_bytes(base) == bytes, "monde.json comes back byte for byte")
	check(Bin.restore("1@00000000").is_empty() and Bin.last_error == Bin.GONE and not Bin.erase("../1@x") and not Bin.erase(""), "an item that is not there: said")
	check(not Bin.put_world(place.path_join("Godot/app_userdata/OrbMeka"), place.path_join("Godot/app_userdata/OrbMeka/mondes/T1"), "", {"id": "1", "name": "T1"}), "a world of the main game never goes in the bin")

# Comme dans le jeu : entré dans l'instance, il ne connaît ses mondes que par user://. Windows : ailleurs, user:// ne suit pas APPDATA.
func _from_the_game() -> void:
	if not windows:
		print("    Windows seulement")
		return
	_build()
	before = _state()
	var real := OS.get_environment("APPDATA")
	OS.set_environment("APPDATA", place.replace("/", "\\"))
	check(Instances.choose(path) and Instances.here == path and ProjectSettings.globalize_path("user://worlds.json").begins_with(Launcher.root), "the game is in the instance")
	var tree := Tree_.new()
	check(tree.data == "user://" and tree.trash_world(ids.Plage) and tree.trash_world(ids.Racine), "worlds thrown away from the game: " + tree.last_error)
	check(_item("Plage").from == "Essai › Souvenirs › Été" and _state().copies.size() == 1, "known, with their safety copies")
	check(not Bin.put_instance(path) and Bin.last_error == Instances.INSIDE, "not the instance we are in")
	for name: String in ["Plage", "Racine"]:
		check(_return(_item(name)).begins_with(path + "/mondes/"), "« %s » comes back in the instance that is open" % name)
	check(_placed(data, Tree_.new()).size() == 3, "the game sees them again")
	Instances.choose("")
	OS.set_environment("APPDATA", real)
	clean(_compare(_state(), before), "exactly as before")

func _taken() -> void:
	_build()
	_throw("Plage")
	var old: String = ids.Plage
	# Un autre du même nom, et du même identifiant (copié dans l'explorateur), a pris sa place.
	var tree := _tree()
	_add(tree, "Plage", "Souvenirs/Été")
	var folder := data.path_join("mondes/Souvenirs/Été/Plage")
	_edit(folder.path_join("monde.json"), func(note: Dictionary) -> void: note.id = old)
	files.clear()
	var other := _files(folder)
	var back := _return(_item("Plage"))
	check(back.get_file() == "Plage (2)" and Bin.landed.name == "Plage (2)", "its name is taken: « Plage (2) »: " + back)
	var base := _read(back.path_join("monde.json"))
	check(base.id != old and base.nom == "Plage (2)" and base.dossier == "Plage (2)" and _files(folder) == other, "and a new number; the other one did not move")
	check(_placed() == {"Racine": "", "Voisin": "Souvenirs/Été", "Plage": "Souvenirs/Été", "Plage (2)": "Souvenirs/Été"}, "the game shows both: " + str(_placed()))
	check(Copies.count(data.path_join("mondes/Souvenirs/Été/Plage (2)")) == 1, "its safety copies followed it")
	# Son dossier n'est plus là, ou un monde a pris ce nom.
	_throw("Voisin")
	Store.delete_folder(data.path_join("mondes/Souvenirs"))
	check(_return(_item("Voisin")) == path.path_join("mondes/Voisin") and _placed().get("Voisin") == "" and _read(data.path_join("worlds.json")).worlds.any(func(row: Dictionary) -> bool: return row.name == "Voisin"), "its folder is gone: directly with the worlds, and in the list")
	# Un ancien monde gardé exprès dans mondes/ le reste.
	Folders.set_property(data, "", {Folders.STAY: [ids.Racine]})
	_throw("Racine")
	_return(_item("Racine"))
	check(ids.Racine in Folders.property(data, "").get(Folders.STAY, []), "an old world kept in place on purpose still is")

func _instances() -> void:
	_build()
	before = _state()
	var folder := Instances.create_folder("", "Tests")
	path = Instances.move_to(path, folder)
	data = Instances.data_of(path, true)
	check(path == folder.path_join("Essai"), "an instance in a folder")
	Instances.here = path
	check(not Bin.put_instance(path) and Bin.last_error == Instances.INSIDE, "never the one we are in")
	Instances.here = ""
	check(not Bin.put_instance(folder) and not Bin.put_instance(Instances.common) and not Bin.put_instance(Instances.root.path_join("Rien")), "only an instance")
	check(Bin.put_instance(path) and not DirAccess.dir_exists_absolute(path) and Instances.scan().size() == 1, "in the bin: " + Bin.last_error)
	var item := _item("Essai")
	check(item.kind == "instance" and item.from == "Tests" and item.version == now, "known: an instance, its folder, its version")
	clean(_nowhere_else(), "with all its worlds")
	# Une autre, recréée sous le même nom.
	var other := Instances.create(folder, "Essai", now, Instances.FRESH)
	_write(other.path_join("mondes/repere.txt"), "autre")
	var back := _return(item)
	check(back == folder.path_join("Essai (2)") and FileAccess.get_file_as_string(other.path_join("mondes/repere.txt")) == "autre", "back beside the one made since: " + back)
	check(Instances.is_instance(Instances.data_of(back, true)) and Bin._is_link(Instances.address(back)) , "the game can enter it again")
	data = Instances.data_of(back, true)
	clean(_compare(_state(), before), "exactly as before")
	# Son dossier d'instances n'est plus là.
	check(Bin.put_instance(back), "again")
	check(Bin.put_instance(other), "the other one too")
	DirAccess.remove_absolute(folder)
	check(_return(_item("Essai (2)")) == Instances.root.path_join("Essai (2)"), "its folder is gone: at the top")
	# Faite par une version plus récente : elle ne bouge pas.
	path = Instances.root.path_join("Essai (2)")
	_edit(path.path_join("instance.json"), func(note: Dictionary) -> void: note.rangement = 99)
	check(not Bin.put_instance(path) and DirAccess.dir_exists_absolute(path) and not Bin.last_error.is_empty(), "laid out by a newer launcher: never touched")

# Un fichier plein de zéros, coupé, vide ou effacé (courant coupé, disque) ; seulement dans le dossier d'essai.
func _harm(file: String, how: String) -> void:
	if not Essais.dedans(file, place) or not FileAccess.file_exists(file):
		check(false, "a file to damage in the test folder: « %s »" % file)
		return
	var bytes := FileAccess.get_file_as_bytes(file)
	if how == "gone":
		DirAccess.remove_absolute(file)
		return
	bytes.resize(0 if how == "empty" else (bytes.size() / 2 if how == "half" else bytes.size()))
	if how == "zeros":
		bytes.fill(0)
	var opened := FileAccess.open(file, FileAccess.WRITE)
	opened.store_buffer(bytes)
	opened.close()

const HOMES := {"Plage": "mondes/Souvenirs/Été/Plage", "Racine": "mondes/Racine"}

func _base_of(name: String) -> Dictionary:
	return _read(data.path_join(HOMES[name]).path_join(Store.BASE_FILE))

# La fiche d'un monde (monde.json) s'abîme pendant qu'il est là : la note est la dernière à savoir sa graine, et ne part jamais sans l'avoir rendue.
func _damaged() -> void:
	_build()
	before = _state()
	for name: String in HOMES:
		var base := _base_of(name)
		for how: String in ["zeros", "half", "empty", "gone"]:
			_throw(name)
			_harm(Bin.place_of(_item(name).id).path_join(name).path_join(Store.BASE_FILE), how)
			var back := _return(_item(name))
			var kept := Folders.names_in(data.path_join(HOMES[name]), true).filter(func(each: String) -> bool: return each.begins_with(Store.BASE_FILE + "."))
			check(back == path.path_join(HOMES[name]) and Store.same_json(_base_of(name), base) and kept.size() == (0 if how == "gone" else 1), "« %s », its file is %s: made again from the note, the old one kept beside: %s" % [name, how, kept])
			for each: String in kept:
				DirAccess.remove_absolute(data.path_join(HOMES[name]).path_join(each))
			clean(_compare(_state(), before), "exactly as before")
	# Pas la place, ou un fichier tenu : rien ne bouge, et la note sait toujours la graine.
	var base := _base_of("Plage")
	_throw("Plage")
	var item := _item("Plage")
	var there := Bin.place_of(item.id)
	var file := there.path_join("Plage").path_join(Store.BASE_FILE)
	_harm(file, "zeros")
	var note := FileAccess.get_file_as_string(_note_of(item))
	DirAccess.make_dir_recursive_absolute(file + ".tmp")
	check(Bin.restore(item.id).is_empty() and Bin.last_error == Bin.NO_ROOM and FileAccess.file_exists(file) and FileAccess.get_file_as_string(_note_of(item)) == note, "it cannot be made again: the world stays, its note too")
	DirAccess.remove_absolute(file + ".tmp")
	if windows:
		var opened := FileAccess.open(file, FileAccess.READ)
		check(Bin.restore(item.id).is_empty() and Bin.last_error == Bin.USED % "Plage" and FileAccess.get_file_as_string(_note_of(item)) == note, "it is held: the same")
		opened.close()
	# Le courant coupé juste après le retour : la fiche toute neuve est pleine de zéros, et la note attendait encore de rendre les copies.
	var stop := there.path_join(Bin.COPIES).path_join(Folders.COPIES_NOTE + ".tmp")
	DirAccess.make_dir_recursive_absolute(stop)
	check(not _return(item).is_empty() and Bin.last_error == Bin.LATER % "Plage", "back, its copies not yet")
	_harm(data.path_join(HOMES.Plage).path_join(Store.BASE_FILE), "zeros")
	DirAccess.remove_absolute(stop)
	Bin.tidy()
	check(_bin_names().is_empty() and Store.same_json(_base_of("Plage"), base), "the next start gives it its seed again before the note goes")
	clean(_compare(_state(), before), "exactly as before")
	# Un autre monde a pris sa place, et son numéro : chacun garde sa graine.
	_throw("Plage")
	_harm(Bin.place_of(_item("Plage").id).path_join("Plage").path_join(Store.BASE_FILE), "zeros")
	var tree := _tree()
	tree.create_in = "Souvenirs/Été"
	tree.create_world("Plage", "7")
	_edit(data.path_join(HOMES.Plage).path_join(Store.BASE_FILE), func(other: Dictionary) -> void: other.id = ids.Plage)
	var made := _read(_return(_item("Plage")).path_join(Store.BASE_FILE))
	check(made.get("nom") == "Plage (2)" and made.get("graine") == base.graine and made.get("id") != ids.Plage and int(_base_of("Plage").graine) == 7, "another world has its place and its number: each one its own seed: " + str(made.get("graine")))
	# Dans une instance en listes, la ligne seule suffisait ; sa fiche revient aussi.
	base = _base_of("Racine")
	_throw("Racine")
	_change(OLD)
	_harm(Bin.place_of(_item("Racine").id).path_join("Racine").path_join(Store.BASE_FILE), "half")
	check(not _return(_item("Racine")).is_empty() and _seen(OLD).get("Racine") == "default/" and _base_of("Racine").get("graine") == base.graine, "an instance with lists: the same")

# « Mon jeu » était à la Poubelle, une autre a été faite depuis : une seule porte sa marque, sinon l'ancienne s'ouvrirait un jour à la place de la nouvelle.
func _default_again() -> void:
	var mine := Instances.make_default()
	check(Instances.trash(mine), "« Mon jeu » goes: " + Instances.last_error)
	check(_return(_item(Instances.MINE)) == mine and Instances.default_instance() == mine, "alone, it is « Mon jeu » again")
	_write(mine.path_join("mondes/repere.txt"), "l'ancienne")
	Instances.trash(mine)
	OS.delay_msec(1100)
	check(Instances.make_default() == mine and not FileAccess.file_exists(mine.path_join("mondes/repere.txt")), "a new one is made")
	var item := _item(Instances.MINE)
	var old := Bin.place_of(item.id).path_join(Instances.MINE)
	if windows:
		var opened := FileAccess.open(old.path_join("mondes/repere.txt"), FileAccess.READ)
		check(Bin.restore(item.id).is_empty() and Instances._is_marked(old), "held: it stays as it was")
		opened.close()
	var back := _return(item)
	check(back != mine and FileAccess.file_exists(back.path_join("mondes/repere.txt")) and Instances.is_instance(back) and not Instances._is_marked(back) and Instances._is_marked(mine), "the old one comes back as an ordinary instance: " + back.get_file())
	_write(Instances.root.path_join(Instances.CHOICE), "")
	check(Instances.default_instance() == mine, "the note of the choice is damaged: the new one still opens")

# L'instance d'un monde n'est plus là, ou a changé de nom.
func _elsewhere() -> void:
	_build()
	before = _state()
	_throw("Plage")
	path = Instances.rename(path, "Nouveau nom")
	data = Instances.data_of(path, true)
	check(_item("Plage").from == "Nouveau nom › Souvenirs › Été" and not _return(_item("Plage")).is_empty(), "the instance was renamed: found again")
	clean(_compare(_state(), before), "exactly as before")
	# Revenu, mais ses copies attendent encore, et son instance est emportée ailleurs pendant des mois : elles ne sont pas une chose jetée, leurs jours ne comptent pas.
	_throw("Plage")
	var waiting := Bin.place_of(_item("Plage").id).path_join(Bin.COPIES)
	var stop := waiting.path_join(Folders.COPIES_NOTE + ".tmp")
	DirAccess.make_dir_recursive_absolute(stop)
	_return(_item("Plage"))
	DirAccess.remove_absolute(stop)
	var copies := _everything(waiting)
	DirAccess.rename_absolute(path, place.path_join("emportée"))
	for days: int in [61, 63, 65, 400, 402]:
		Bin.clock = days * DAY
		_open_again()
	check(Bin.last_error == Bin.LATER % "Plage" and not copies.is_empty() and _everything(waiting) == copies, "back, its copies not yet, and its instance is away: they wait, even after their days")
	Bin.clock = 0
	DirAccess.rename_absolute(place.path_join("emportée"), path)
	_open_again()
	check(_bin_names().is_empty(), "the instance is back: they follow")
	clean(_compare(_state(), before), "exactly as before")
	_throw("Plage")
	Bin.put_instance(path)
	# Une autre du même nom n'est pas la sienne.
	OS.delay_msec(1100)
	var other := Instances.create("", "Nouveau nom", now, Instances.FRESH)
	var item := _item("Plage")
	check(Bin.restore(item.id).is_empty() and Bin.needs_place and Bin.last_error.is_empty() and not _item("Plage").is_empty(), "its instance is in the bin: the page asks where, nothing moves")
	var back := _return(item, other)
	check(back == other.path_join("mondes/Plage") and not Bin.needs_place, "put in another instance: " + back)
	check(_placed(Instances.data_of(other, true)) == {"Plage": ""} and Copies.count(Instances.data_of(other, true).path_join("mondes/Plage")) == 1, "and the game shows it there, with its safety copy")

# Une copie de l'instance faite dans l'explorateur a sa date de création : ce n'est pas la sienne, qui est dans la Poubelle.
func _twin() -> void:
	_build()
	var twin := path + " - Copie"
	_write(twin.path_join("x"), "")
	DirAccess.remove_absolute(twin.path_join("x"))
	check(Store.copy_folder(path, twin), "a copy of the whole instance, by hand")
	_throw("Plage")
	Bin.put_instance(path)
	var there := _everything(twin)
	check(Bin.restore(_item("Plage").id).is_empty() and Bin.needs_place and _everything(twin) == there, "its instance is in the bin: the page asks where, the copy does not change")
	check(_return(_item("Essai")) == path and _return(_item("Plage")).begins_with(path + "/"), "its instance is back: it goes there by itself")

# Une instance revenue à une version du jeu qui ne connaît que ses listes.
func _older() -> void:
	_build()
	_throw("Plage")
	_throw("Racine")
	check(_change(OLD) and not Folders.on(data), "the instance goes back to an older version")
	var list := FileAccess.get_file_as_bytes(data.path_join("worlds.json"))
	_write(data.path_join("worlds.json"), "{cassé")
	check(Bin.restore(_item("Plage").id).is_empty() and Bin.last_error.contains("illisible") and not _item("Plage").is_empty(), "a damaged list: refused, nothing moves")
	var file := FileAccess.open(data.path_join("worlds.json"), FileAccess.WRITE)
	file.store_buffer(list)
	file.close()
	for name: String in ["Plage", "Racine"]:
		check(_return(_item(name)) == path.path_join("mondes").path_join(name), "« %s » directly with the worlds" % name)
	var seen := _seen(OLD)
	check(seen.get("Plage") == "default/" and seen.get("Racine") == "default/" and _ghosts().is_empty(), "the older version shows them: " + str(seen))
	check(Copies.count(data.path_join("mondes/Plage")) == 1 and DirAccess.dir_exists_absolute(data.path_join("mondes/Plage/copies")), "safety copies where that version looks for them")
	clean(_whole(), "every file is the same")
	check(_change(now), "and forward again")
	check(_placed().size() == 3 and _state().copies.size() == 3, "three worlds, three copies")

# --- Les jours ---

func _days() -> void:
	_build()
	_throw("Plage")
	Bin.tidy()
	Bin.clock = 59 * DAY
	_open_again()
	check(_item("Plage").days_left == 1 and not _item("Plage").announced, "59 days later: one left")
	Bin.clock = 60 * DAY + 60
	check(_item("Plage").days_left == 0, "60 days")
	Bin.tidy()
	check(_item("Plage").announced, "the day it is due: announced, not erased")
	Bin.clock += 3 * DAY
	Bin.tidy()
	check(not _item("Plage").is_empty(), "never by the program that announced it, even left open for days")
	Bin.clock -= 3 * DAY
	Bin.clock += DAY / 2
	_open_again()
	check(not _item("Plage").is_empty(), "nor the same day")
	Bin.clock += DAY / 2 + 60
	_open_again()
	check(_item("Plage").is_empty() and _bin_names().is_empty(), "another day, another opening: erased")
	check(_placed() == {"Racine": "", "Voisin": "Souvenirs/Été"}, "nothing else is touched")
	# Le réglage.
	_throw("Voisin")
	Bin.clock += 10 * DAY
	check(Bin.set_days(7) and Bin.days() == 7 and _item("Voisin").days_left == 0 and not _item("Voisin").announced, "fewer days: nothing happens at once")
	_open_again()
	check(_item("Voisin").announced and Bin.set_days(30), "it is announced first")
	_open_again()
	check(not _item("Voisin").announced and _item("Voisin").days_left == 20, "more days again: the announcement is forgotten")
	Bin.set_days(0)
	Bin.clock += 4000 * DAY
	_open_again()
	Bin.clock += 2 * DAY
	_open_again()
	check(Bin.days() == 0 and _item("Voisin").days_left == -1 and not _item("Voisin").announced, "« Jamais »: never")
	var settings := Instances.own_settings("trash").path_join("poubelle.json")
	_edit(settings, func(note: Dictionary) -> void: note.plus_tard = "gardé")
	Bin.set_days(90)
	check(_read(settings).get("plus_tard") == "gardé" and Bin.days() == 90, "what this version does not know stays in the settings")
	for words: String in ["{cassé", "[]", "{\"jours\": \"7\"}", "{\"jours\": -3}", "{\"jours\": 1e30}"]:
		_write(settings, words)
		check(Bin.days() == 0, "damaged settings never erase anything: " + words)

	# Le bureau est rangé par une version plus récente : rien ne bouge dans la Poubelle.
	Bin.set_days(1)
	_open_again()
	Bin.clock += 40 * DAY
	var number := Instances.bureau().path_join("organisation.json")
	_write(number, "{\"organisation\": 2}")
	var there := _everything(Bin.folder())
	_open_again()
	Bin.clock += 2 * DAY
	_open_again()
	var id: String = _item("Voisin").id
	check(not Bin.set_days(7) and Bin.restore(id).is_empty() and not Bin.erase(id) and Bin.last_error == Instances.BUREAU_TOO_NEW and _everything(Bin.folder()) == there, "a desk laid out by a newer version: nothing thrown, taken back nor erased")
	_write(number, "{\"organisation\": 1}")
	check(not Bin.restore(id).is_empty(), "and back with the right number: " + Bin.last_error)

# Une horloge avancée de quatre ans, puis remise ; une pile usée qui la ramène en 2010.
func _clock() -> void:
	_build()
	_throw("Plage")
	Bin.clock = 1460 * DAY
	_open_again()
	check(_item("Plage").announced, "four years ahead: announced")
	Bin.clock = 0
	_open_again()
	check(not _item("Plage").announced and _item("Plage").days_left == 60, "set right again: all its days are back")
	Bin.clock = 1460 * DAY
	_throw("Racine")
	Bin.clock = 0
	check(_item("Racine").days_left == 60, "thrown away during that time: never more than 60 days")
	_open_again()
	check(absi(_item("Racine").date - int(Time.get_unix_time_from_system())) < 60, "and it starts from today")
	Bin.clock = -6000 * DAY
	_throw("Voisin")
	_open_again()
	Bin.clock = 0
	check(_item("Voisin").days_left >= 0 and not _item("Voisin").announced, "in 2010: nothing is announced")
	_open_again()
	Bin.clock = 2 * DAY
	_open_again()
	check(Bin.items().size() == 3 and _item("Voisin").days_left == 58, "and it has its 60 days once the clock is right")
	# Une annonce d'une horloge avancée n'en est pas une.
	Bin.clock = 61 * DAY
	_edit(_note_of(_item("Plage")), func(note: Dictionary) -> void: note.annonce = Bin._now() + 5 * DAY)
	_open_again()
	check(_item("Plage").announced and _number(_read(_note_of(_item("Plage"))).annonce) <= Bin._now(), "announced in the future: announced again, from zero")

func _number(value: Variant) -> int:
	return int(value)

# --- Ce que le joueur, ou autre chose, a changé dans l'explorateur ---

func _by_hand() -> void:
	_build()
	before = _state()
	for name: String in ["Plage", "Racine", "Voisin"]:
		_throw(name)
	var folders := {}
	for name: String in ["Plage", "Racine", "Voisin"]:
		folders[name] = Bin.place_of(_item(name).id)
	_write(folders.Plage.path_join(Bin.NOTE), "{cassé")
	DirAccess.remove_absolute(folders.Racine.path_join(Bin.NOTE))
	DirAccess.rename_absolute(folders.Voisin, Bin.folder().path_join("Mon tri"))
	Bin.clock = 400 * DAY
	_open_again()
	Bin.clock += 2 * DAY
	_open_again()
	check(Bin.items().size() == 3 and _item("Plage").damaged and _item("Racine").damaged and not _item("Voisin").damaged, "damaged or missing notes, a renamed folder: all still shown")
	check(_item("Plage").kind == "monde" and _item("Plage").days_left == -1 and _item("Racine").days_left == -1 and _item("Voisin").days_left == -1, "and never erased by itself")
	check(Bin.restore(_item("Racine").id).is_empty() and Bin.needs_place, "nothing says where it was: the page asks")
	for name: String in ["Racine", "Plage", "Voisin"]:
		check(not _return(_item(name), path).is_empty(), "« %s » comes back anyway" % name)
	check(_placed() == {"Racine": "", "Plage": "", "Voisin": "Souvenirs/Été"} and _state().copies.size() == 3 and _bin_names().is_empty(), "with their safety copies")
	clean(_whole(), "every file is the same")
	# Coupé en écrivant la toute première note : rien n'était encore arrivé.
	_write(Bin.folder().path_join("7").path_join(Bin.NOTE + ".tmp"), "{\"format\"")
	_write(Bin.folder().path_join("8").path_join(Bin.NOTE + ".tmp"), "{\"format\"")
	_write(Bin.folder().path_join("8/une.txt"), "à moi")
	_open_again()
	check(_bin_names() == ["8"] and FileAccess.file_exists(Bin.folder().path_join("8/une.txt")), "a number with half a note only: gone; with something else: kept: %s" % [_bin_names()])
	Store.delete_folder(Bin.folder().path_join("8"))
	# Un dossier inconnu, un dossier vide, un monde glissé là, autre chose à côté d'un monde.
	_write(Bin.folder().path_join("Photos/une.txt"), "à moi")
	_write(Bin.folder().path_join("libre.txt"), "à moi")
	DirAccess.rename_absolute(path.path_join("mondes/Plage"), Bin.folder().path_join("Plage"))
	_throw("Voisin")
	_write(Bin.place_of(_item("Voisin").id).path_join("note à moi.txt"), "à moi")
	_open_again()
	Bin.clock += 400 * DAY
	_open_again()
	Bin.clock += 2 * DAY
	_open_again()
	check(_item("Photos").kind == "" and _item("Plage").kind == "monde" and Bin.items().size() == 3, "an unknown folder and a world dropped there are shown: " + str(Bin.items().map(func(each: Dictionary) -> String: return each.name)))
	check(Bin.restore(_item("Photos").id).is_empty() and Bin.last_error == Bin.UNKNOWN, "the game does not know where to put the first one")
	check(not Bin.erase(_item("Voisin").id) and Bin.last_error.contains("note à moi.txt") and not _item("Voisin").is_empty(), "something of the player's is beside a world: nothing is erased, not even after its days")
	check(not Bin.erase_all() and Bin.items().size() == 2 and FileAccess.file_exists(Bin.folder().path_join("Photos/une.txt")) and FileAccess.file_exists(Bin.folder().path_join("libre.txt")), "« Tout vider » leaves what it does not know")
	check(not _return(_item("Voisin")).is_empty() and Bin.items().size() == 2, "the world comes back, the player's file stays: " + str(Bin.items()))
	# Repris dans l'explorateur, directement dans une instance.
	_throw("Racine")
	DirAccess.rename_absolute(Bin.place_of(_item("Racine").id).path_join("Racine"), path.path_join("mondes/Racine"))
	Bin.tidy()
	check(_placed().get("Racine") == "", "taken back in the explorer: the game shows it")
	var left := _item("Racine")
	check(not left.is_empty() and not _return(left).is_empty() and Copies.count(data.path_join("mondes/Racine")) >= 1, "its safety copies can still come back")
	# Le numéro repris par autre chose : une liste restée à l'écran n'y touche pas.
	_throw("Racine")
	left = _item("Racine")
	_return(left)
	_throw("Voisin")
	check(Bin.place_of(_item("Voisin").id).get_file() == left.id.get_slice("@", 0) and not Bin.erase(left.id) and not _item("Voisin").is_empty(), "same number, another world: an old list never erases it")

func _link(from: String, to: String) -> void:
	if windows:
		Instances._link(from, to)
	else:
		DirAccess.open(from.get_base_dir()).create_link(to, from)

func _links() -> void:
	_build()
	var mine := place.path_join("a-moi")
	_write(mine.path_join("dedans/photo.txt"), "à moi")
	var all := _everything(mine)
	_link(data.path_join("mondes/Racine/lien"), mine)
	check(FileAccess.file_exists(data.path_join("mondes/Racine/lien/dedans/photo.txt")), "a link inside a world")
	_throw("Racine")
	Bin.tidy()
	check(_item("Racine").size < 100000 and _item("Racine").size > 0, "its size does not count what the link shows")
	check(Bin.erase(_item("Racine").id) and _bin_names().is_empty() and _everything(mine) == all, "erased: only the link goes, never what it shows")
	# Un lien glissé dans la Poubelle, puis à la place d'un monde.
	_link(Bin.folder().path_join("5"), mine)
	_throw("Plage")
	check(Bin.items().size() == 1 and Bin.erase_all() and _everything(mine) == all and FileAccess.file_exists(Bin.folder().path_join("5/dedans/photo.txt")), "a link in the bin: not listed, not touched")
	DirAccess.remove_absolute(Bin.folder().path_join("5"))
	_throw("Voisin")
	var there := Bin.place_of(_item("Voisin").id)
	DirAccess.rename_absolute(there.path_join("Voisin"), place.path_join("ailleurs"))
	_link(there.path_join("Voisin"), mine)
	Bin.erase(Bin.items()[0].id if not Bin.items().is_empty() else "")
	Bin.tidy()
	check(_everything(mine) == all, "a link instead of a world: what it shows is still there")
	# La Poubelle elle-même est un lien.
	Store.delete_folder(Bin.folder())
	DirAccess.remove_absolute(Bin.folder())
	_link(Bin.folder(), mine)
	_add(_tree(), "Encore")
	check(not _tree().trash_world(ids.Encore) and _placed().get("Encore") == "" and Bin.items().is_empty() and _everything(mine) == all, "the bin itself is a link: refused, the world stays")
	Bin.tidy()
	check(not Bin.erase_all() or _everything(mine) == all, "nothing is erased through it")
	DirAccess.remove_absolute(Bin.folder())

# Au-delà de 252 lettres, le moteur croit un dossier vide.
func _deep() -> void:
	_build()
	var long := "d".repeat(90)
	_write(place.path_join("x").path_join("1").path_join(long).path_join("fin.txt"), "au fond")
	for level in range(3):
		var more := place.path_join("y%d" % level)
		DirAccess.make_dir_recursive_absolute(more.path_join(long))
		DirAccess.rename_absolute(place.path_join("x"), more.path_join(long).path_join("x"))
		DirAccess.rename_absolute(more, place.path_join("x"))
	check(DirAccess.rename_absolute(place.path_join("x"), path.path_join("mondes/Racine/x")) == OK, "folders far beyond what the engine can read, in a world")
	_throw("Racine")
	check(not _item("Racine").is_empty() and not _return(_item("Racine")).is_empty() and DirAccess.dir_exists_absolute(path.path_join("mondes/Racine/x")), "it goes in the bin and comes back")
	_throw("Racine")
	check(Bin.erase(_item("Racine").id) and _bin_names().is_empty(), "and erases completely: " + str(_bin_names()))
	# Trop profond pour revenir à sa place : directement avec les mondes.
	_throw("Plage")
	_edit(_note_of(_item("Plage")), func(note: Dictionary) -> void: note.dans = "Souvenirs/" + "e".repeat(60))
	DirAccess.make_dir_recursive_absolute(path.path_join("mondes/Souvenirs").path_join("e".repeat(60)))
	check(_return(_item("Plage")) == path.path_join("mondes/Plage"), "its folder is now too deep: directly with the worlds")

# Un fichier ouvert par un autre programme, un autre programme dans la Poubelle ou dans l'instance (Windows : un fichier ouvert y bloque tout déplacement).
func _in_use() -> void:
	if not windows:
		print("    Windows seulement")
		return
	_build()
	before = _state()
	var file := FileAccess.open(data.path_join("mondes/Racine/joueur.json"), FileAccess.READ)
	check(not _throw("Racine") and _bin_names().is_empty(), "a file of the world is open elsewhere: it stays")
	file.close()
	clean(_compare(_state(), before), "exactly where it was, in the list")
	var copies := Copies.home(data.path_join("mondes/Racine"))
	file = FileAccess.open(copies.path_join(_names(copies)[0]).path_join("monde.json"), FileAccess.READ)
	check(not _throw("Racine") and _bin_names().is_empty(), "one of its safety copies: the world goes back")
	file.close()
	clean(_compare(_state(), before), "exactly where it was, in the list")
	_throw("Racine")
	var item := _item("Racine")
	var there := Bin.place_of(item.id)
	file = FileAccess.open(there.path_join("Racine/joueur.json"), FileAccess.READ)
	check(Bin.restore(item.id).is_empty() and Bin.last_error == Bin.USED % "Racine" and not _item("Racine").is_empty(), "open in the explorer: not restored, said")
	check(not Bin.erase(item.id) and Bin.last_error == Bin.USED % "Racine", "not erased either")
	file.close()
	clean(_nowhere_else(), "not one of its files is gone")
	# Un autre programme touche à la Poubelle.
	file = FileAccess.open(Bin.folder().path_join("%s-999999.txt" % Bin.TURN), FileAccess.WRITE)
	check(not Bin.erase(item.id) and Bin.last_error == Bin.TAKEN and Bin.restore(item.id).is_empty() and not _throw("Plage"), "another window is using the bin: refused, said")
	Bin.tidy()
	file.close()
	check(Bin.items().size() == 1 and _placed().has("Plage"), "nothing moved")
	# L'instance est ouverte dans une autre fenêtre, ou en train d'être rangée.
	for name: String in [Folders.OPEN_FILE, Folders.TURN_FILE]:
		file = FileAccess.open(data.path_join("launcher").path_join(name + "-999999.txt"), FileAccess.WRITE)
		check(Bin.restore(item.id).is_empty() and Bin.last_error.contains("Essai") and not _item("Racine").is_empty(), "its instance is used elsewhere: refused, said: " + Bin.last_error)
		file.close()
	check(not _return(item).is_empty(), "free again: restored")
	clean(_compare(_state(), before), "exactly as before")
	# Une liste tenue : le monde est revenu, le reste suit au prochain départ.
	_throw("Racine")
	DirAccess.make_dir_recursive_absolute(data.path_join("worlds.json.tmp"))
	check(not _return(_item("Racine")).is_empty() and Bin.last_error.contains("prochain départ"), "the list cannot be written: the world is back, the rest is said")
	DirAccess.remove_absolute(data.path_join("worlds.json.tmp"))
	Bin.tidy()
	check(_bin_names().is_empty(), "and finished at the next start")
	clean(_compare(_state(), before), "exactly as before")
	# Un fichier en lecture seule.
	_throw("Racine")
	FileAccess.set_read_only_attribute(Bin.place_of(_item("Racine").id).path_join("Racine/joueur.json"), true)
	check(Bin.erase(_item("Racine").id) and _bin_names().is_empty(), "a read-only file is erased too")

# OrbMeka Bureau n'est dans aucune instance (0.1.3.9) : il ne jette pas un monde de celle où quelqu'un joue.
func _played() -> void:
	if not windows:
		print("    Windows seulement")
		return
	_build()
	before = _state()
	DirAccess.make_dir_recursive_absolute(data.path_join("launcher"))
	var game := FileAccess.open(data.path_join("launcher/%s-999999.txt" % Folders.OPEN_FILE), FileAccess.WRITE)
	Desk.forced = true
	check(not _throw("Racine") and _bin_names().is_empty() and Bin.last_error.contains("Essai"), "somebody plays there: OrbMeka Bureau throws nothing away: " + Bin.last_error)
	clean(_compare(_state(), before), "exactly where it was, in the list")
	Desk.forced = false
	check(_throw("Racine") and not _item("Racine").is_empty(), "the game itself, from its own window, still can")
	game.close()
	Desk.forced = true
	check(_throw("Plage") and not _return(_item("Plage")).is_empty() and not _return(_item("Racine")).is_empty(), "closed: OrbMeka Bureau can, and brings back")
	Desk.forced = null
	clean(_compare(_state(), before), "exactly as before")

# Plus de place, ou pas le droit d'écrire.
func _no_room() -> void:
	_build()
	before = _state()
	DirAccess.make_dir_recursive_absolute(Bin.folder().get_base_dir())
	_write(Bin.folder(), "un fichier à la place du dossier")
	check(not _throw("Plage") and not Bin.put_instance(path) and not Bin.last_error.is_empty(), "the bin cannot be made: refused, said")
	DirAccess.remove_absolute(Bin.folder())
	clean(_compare(_state(), before), "nothing moved")
	_throw("Plage")
	var item := _item("Plage")
	var note := _note_of(item)
	DirAccess.make_dir_recursive_absolute(note + ".tmp")
	check(Bin.restore(item.id).is_empty() and Bin.last_error == Bin.NO_ROOM and not _item("Plage").is_empty(), "its note cannot be written: it stays in the bin")
	Bin.clock = 100 * DAY
	_open_again()
	check(not _item("Plage").announced, "an announcement that cannot be written is not one")
	Bin.clock += 5 * DAY
	_open_again()
	check(not _item("Plage").is_empty(), "so nothing is erased")
	DirAccess.remove_absolute(note + ".tmp")
	check(not _return(item).is_empty(), "room again: it comes back")
	clean(_compare(_state(), before), "exactly as before")

# --- Coupée à chaque écriture ---

const CORE := ["launcher/trash_bin.gd", "launcher/world_folders.gd", "launcher/safe_files.gd", "world/world_copies.gd", "world/world_store.gd"]
static var _counted := {}

# Le même code, mais chaque écriture passe par un compteur (rangement_coupures_test.gd). Ici, une écriture refusée l'est à chaque nouvel essai, comme un
# fichier tenu par un autre programme.
func _counted_code() -> Dictionary:
	if not _counted.is_empty():
		return _counted
	var here := Essais.dossier(PLACE + "-code")
	_write(here.path_join(STARTED), "")
	_write(here.path_join("compteur.gd"), Cuts.COUNTER.replace("return done != left\n", "return what != last\n") + "static func make_dir_absolute(path: String) -> int:
	if DirAccess.dir_exists_absolute(path):
		return ERR_ALREADY_EXISTS
	return DirAccess.make_dir_absolute(path) if go(\"numéro \" + path.get_file()) else FAILED
")
	for each: String in CORE:
		var text := FileAccess.get_file_as_string("res://scripts/" + each)
		for other: String in CORE:
			text = text.replace("res://scripts/" + other, here.path_join(other.get_file()))
		for name: String in ["rename_absolute", "remove_absolute", "make_dir_recursive_absolute", "make_dir_absolute", "copy_absolute"]:
			text = text.replace("DirAccess." + name, "Compteur." + name)
		text = text.replace("FileAccess.open(", "Compteur.open(").replace("file.store_string(", "Compteur.store(file, ").replace("const PAUSE := 15", "const PAUSE := 0")
		var lines := text.split("\n")
		lines.insert(1, "const Compteur = preload(\"%s\")" % here.path_join("compteur.gd"))
		_write(here.path_join(each.get_file()), "\n".join(lines))
	_counted = {"counter": load(here.path_join("compteur.gd")), "bin": load(here.path_join("trash_bin.gd")), "folders": load(here.path_join("world_folders.gd"))}
	return _counted

# action, arrêtée après « steps » écritures (-1 : jusqu'au bout), ou avec cette écriture-là refusée (single). {"done": combien, "last", "result"}.
func _until(steps: int, single: bool, action: Callable) -> Dictionary:
	var code := _counted_code()
	code.counter.single = single
	code.counter.left = steps
	code.counter.done = 0
	code.counter.last = ""
	code.counter.journal = []
	code.folders.forget_copies(data)
	var result: Variant = action.call(code.bin)
	var end := {"done": code.counter.done, "last": code.counter.last, "result": result, "error": code.bin.last_error}
	code.counter.left = -1
	code.counter.single = false
	return end

# L'état de départ gardé à côté, remis avant chaque coupure.
func _keep() -> void:
	_copy_all(Instances.root.get_base_dir(), place.path_join("modele"))

func _again() -> void:
	Essais._remove_folder(ProjectSettings.localize_path(Instances.root.get_base_dir()))
	_copy_all(place.path_join("modele"), Instances.root.get_base_dir())
	Folders.forget_copies(data)

# Comme world_tree.gd (trash_world) : la ligne d'abord, puis le monde.
func _put(bin: GDScript, name: String) -> bool:
	var folder: String = data.path_join({"Racine": "mondes/Racine", "Plage": "mondes/Souvenirs/Été/Plage"}[name])
	var saved := _read(data.path_join(Folders.LIST))
	var item := Store.item_of(_read(folder.path_join(Store.BASE_FILE)))
	saved.worlds = saved.worlds.filter(func(row: Dictionary) -> bool: return row.id != item.id)
	Store.write_json(data.path_join(Folders.LIST), Copies._whole(saved), true)
	return bin.put_world(data, folder, Copies.home(folder), item)

# Chaque chose qui bouge, dans les deux sens : [ce que c'est, l'action].
func _moves() -> Array:
	return [
		["a world in a folder goes", func() -> void: pass, func(bin: GDScript) -> bool: return _put(bin, "Plage")],
		["a world directly in mondes/ goes", func() -> void: pass, func(bin: GDScript) -> bool: return _put(bin, "Racine")],
		["an instance goes", func() -> void: pass, func(bin: GDScript) -> bool: return bin.put_instance(path)],
		["a world in a folder comes back", func() -> void: _throw("Plage"), func(bin: GDScript) -> bool: return not bin.restore(_item("Plage").id).is_empty()],
		["a world directly in mondes/ comes back", func() -> void: _throw("Racine"), func(bin: GDScript) -> bool: return not bin.restore(_item("Racine").id).is_empty()],
		["an instance comes back", func() -> void: Bin.put_instance(path), func(bin: GDScript) -> bool: return not bin.restore(_item("Essai").id).is_empty()],
		["a world comes back in an older version", func() -> void:
			_throw("Racine")
			_change(OLD), func(bin: GDScript) -> bool: return not bin.restore(_item("Racine").id).is_empty()]]

# Après une coupure : rien de perdu ni de doublé tout de suite, le prochain départ remet de l'ordre, et tout peut revenir comme avant.
func _settled(wanted: Dictionary) -> Array:
	var problems: Array = _nowhere_else()
	Bin.tidy()
	problems += _nowhere_else()
	var items := Bin.items()
	if items.size() != _bin_names().size():
		problems.append("%d choses, %d dossiers dans la Poubelle" % [items.size(), _bin_names().size()])
	for item: Dictionary in items:
		if _return(item).is_empty():
			problems.append("« %s » ne revient pas" % item.name)
	problems += _compare(_state(), wanted)
	if not _bin_names().is_empty():
		problems.append("reste dans la Poubelle : %s" % [_bin_names()])
	return problems

func _cuts() -> void:
	_every_write(false)

# Le disque est plein, ou un fichier est tenu, juste à ce moment-là.
func _refusals() -> void:
	_every_write(true)

func _every_write(single: bool) -> void:
	for move: Array in _moves():
		_fresh()
		_build()
		move[1].call()
		_keep()
		# Une fois sans coupure : ce qu'il faut retrouver.
		var whole := _until(-1, single, move[2])
		var wanted_after := _settled_state()
		var problems := []
		if not whole.result:
			problems.append("sans coupure : " + whole.error)
		for step in range(1 if single else 0, whole.done + 1):
			_again()
			var end := _until(step, single, move[2])
			var found := _settled(wanted_after)
			if single and not end.result and end.error.is_empty():
				found.append("refusé sans le dire")
			if not found.is_empty():
				problems.append("%d (%s) : %s" % [step, end.last, " ; ".join(found.slice(0, 4))])
		clean(problems, "%s, %s each of its %d writes" % [move[0], "refused at" if single else "cut after", whole.done])
	_play_as(now)

# Ce que donne la même chose sans coupure : tout remis à sa place.
func _settled_state() -> Dictionary:
	Bin.tidy()
	for item: Dictionary in Bin.items():
		_return(item)
	return _state()

# Effacer, coupé partout : tout est encore là, ou tout est parti ; et rien d'autre n'a bougé.
func _erase_cuts() -> void:
	for single: bool in [false, true]:
		_fresh()
		_build()
		_throw("Plage")
		_throw("Racine")
		_keep()
		var action := func(bin: GDScript) -> bool: return bin.erase(_item("Plage").id)
		var instance := _everything(path)
		var other := _everything(Bin.place_of(_item("Racine").id))
		var plage := _everything(Bin.place_of(_item("Plage").id))
		var whole := _until(-1, single, action)
		var problems: Array = [] if whole.result and Bin.items().size() == 1 else ["sans coupure : " + whole.error]
		for step in range(1 if single else 0, whole.done + 1):
			_again()
			var end := _until(step, single, action)
			var found := []
			var item := _item("Plage")
			if not item.is_empty() and _everything(Bin.place_of(item.id)) != plage:
				found.append("à moitié effacé, encore dans la liste")
			Bin.tidy()
			if item.is_empty() and _bin_names().size() != 1:
				found.append("reste %s" % [_bin_names()])
			# Compté au calme : sa taille est dans sa note.
			var left := _everything(Bin.place_of(_item("Racine").id))
			left.erase(Bin.NOTE)
			var wanted := other.duplicate()
			wanted.erase(Bin.NOTE)
			if left != wanted or _everything(path) != instance:
				found.append("autre chose a bougé")
			if not found.is_empty():
				problems.append("%d (%s) : %s" % [step, end.last, " ; ".join(found)])
		clean(problems, "a world is erased, %s each of its %d writes" % ["refused at" if single else "cut after", whole.done])

# Revenir avec une fiche abîmée, coupé partout, ou chaque écriture refusée une fois : sa graine n'est jamais perdue.
func _damaged_cuts() -> void:
	for single: bool in [false, true]:
		_fresh()
		_build()
		before = _state()
		var base := _base_of("Plage")
		_throw("Plage")
		_harm(Bin.place_of(_item("Plage").id).path_join("Plage").path_join(Store.BASE_FILE), "zeros")
		_keep()
		var action := func(bin: GDScript) -> bool: return not bin.restore(_item("Plage").id).is_empty()
		var whole := _until(-1, single, action)
		var problems: Array = [] if whole.result else ["sans coupure : " + whole.error]
		for step in range(1 if single else 0, whole.done + 1):
			_again()
			var end := _until(step, single, action)
			Bin.tidy()
			var found := []
			for item: Dictionary in Bin.items():
				if _return(item).is_empty():
					found.append("« %s » ne revient pas" % item.name)
			found += _compare(_state(), before)
			if not Store.same_json(_base_of("Plage"), base):
				found.append("sa graine est perdue")
			if not _bin_names().is_empty():
				found.append("reste dans la Poubelle : %s" % [_bin_names()])
			if not found.is_empty():
				problems.append("%d (%s) : %s" % [step, end.last, " ; ".join(found.slice(0, 4))])
		clean(problems, "a world whose file is damaged comes back, %s each of its %d writes" % ["refused at" if single else "cut after", whole.done])

# --- La page ---

func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)
	await process_frame

func _done(page: Control) -> void:
	var start := Time.get_ticks_msec()
	while page.busy and Time.get_ticks_msec() - start < 20000:
		await process_frame
	await process_frame

func _row_of(page: Control, name: String) -> Dictionary:
	for row: Dictionary in page.rows.values():
		if row.item.name == name:
			return row
	return {}

func _answer(page: Control, start: String) -> void:
	for button: Button in page.questions.find_children("*", "Button", true, false):
		if button.text.begins_with(start) and not button.is_queued_for_deletion():
			button.pressed.emit()
			return
	check(false, "a button « %s »" % start)

func _throw_new(name: String) -> void:
	_add(_tree(), name)
	_throw(name)

func _page() -> void:
	root.size = Vector2i(1280, 720)
	_build()
	before = _state()
	var page: Control = load("res://scripts/launcher/trash_page.gd").new()
	root.add_child(page)
	page.open()
	page.focus_first()
	check(page.empty.visible and not page.scroll.visible and not page.empty_button.visible and page.back_button.has_focus() and Bin.summary() == "Vide", "empty: an image, a few words, nothing to click but « Retour »")
	for name: String in ["Plage", "Racine", "Voisin"]:
		_throw(name)
	var changed := []
	page.worlds_changed.connect(func(where: String) -> void: changed.append(where))
	page.open()
	page.focus_first()
	check(page.rows.size() == 3 and not page.empty.visible and Bin.summary() == "3 choses", "three worlds")
	var row := _row_of(page, "Plage")
	check(row.row.accessibility_name.begins_with("Plage, Monde · Essai › Souvenirs › Été · ") and row.row.accessibility_name.ends_with("encore 60 jours"), "a line says it all: " + row.row.accessibility_name)
	var start := Time.get_ticks_msec()
	while page.used_text() == "…" and Time.get_ticks_msec() - start < 20000:
		await process_frame
	check(page.status.text == "Place utilisée : " + page.size_text(Bin.used()), "the space used, counted aside: " + page.status.text)
	row.restore.pressed.emit()
	check(page.busy and page.bar.visible and row.erase.disabled, "while it moves: it is said, nothing else can be clicked")
	await _done(page)
	check(page.rows.size() == 2 and changed == [path] and page.status.text.begins_with("« Plage » est revenu dans « Essai »."), "back: " + page.status.text)
	# Effacer : toujours demandé, et Échap ne fait rien.
	row = _row_of(page, "Racine")
	row.erase.grab_focus()
	row.erase.pressed.emit()
	await process_frame
	check(page.questions.visible and page.questions.safe_button.has_focus() and page.questions.safe_button.text == "Annuler", "asked first, and the keyboard starts on « Annuler »")
	await _press(KEY_ESCAPE)
	check(not page.questions.visible and row.erase.has_focus() and Bin.items().size() == 2, "Échap: nothing is erased")
	row.erase.pressed.emit()
	_answer(page, "Effacer pour toujours")
	await _done(page)
	check(page.rows.size() == 1 and _item("Racine").is_empty() and page.rows.values()[0].row.has_focus(), "erased, and the keyboard goes on")
	# Son instance n'est plus là.
	var other := Instances.create("", "Autre", now, Instances.FRESH)
	_edit(_note_of(_item("Voisin")), func(note: Dictionary) -> void: note.creation = "jamais")
	page.open()
	_row_of(page, "Voisin").restore.pressed.emit()
	await _done(page)
	check(page.questions.visible and page.questions.title.text.contains("Dans quelle instance"), "its instance has gone: the page asks which one")
	_answer(page, "Autre")
	await _done(page)
	check(DirAccess.dir_exists_absolute(other.path_join("mondes/Voisin")) and changed.back() == other and page.empty.visible and _bin_names().is_empty(), "put there; the bin is empty")
	# Jeté dans le jeu, à côté, pendant que la question attend, et la page refaite (Windows change d'apparence) : la question ne l'a pas compté.
	_throw("Plage")
	page.open()
	page.ask_empty()
	_throw_new("Oublié")
	page.fill()
	check(page.questions.visible and page.rows.size() == 2, "the page is filled again behind the question")
	_answer(page, "Tout effacer")
	await _done(page)
	check(_item("Plage").is_empty() and not _item("Oublié").is_empty() and page.rows.size() == 1, "« Tout vider » only erases what the question counted: %s" % [Bin.items().map(func(item: Dictionary) -> String: return item.name)])
	Bin.erase_all()
	# Refermée au milieu d'un effacement : le prochain départ finit.
	_throw_new("Encore")
	page.open()
	page.ask_empty()
	_answer(page, "Tout effacer")
	page.free()
	Bin.tidy()
	check(not Bin.stopping and _bin_names().is_empty() and _placed().is_empty(), "closed while erasing: finished at the next start")
	var options: Control = load("res://scripts/launcher/trash_options.gd").new()
	root.add_child(options)
	options.open()
	options.focus_first()
	var texts: Array = options.choices.get_children().map(func(button: Button) -> String: return button.text)
	check(texts == ["7 jours", "30 jours", "60 jours", "90 jours", "1 an", "Jamais"] and options.choices.get_child(2).has_focus(), "the days, 60 at first")
	options.choices.get_child(5).pressed.emit()
	check(Bin.days() == 0 and options.note.text == "Rien ne s'efface tout seul.", "« Jamais »")
	Bin.set_days(45)
	options.open()
	check(options.choices.get_child(0).text == "45 jours" and options.choices.get_child(0).button_pressed, "a number written by hand is shown and kept")
	options.free()
