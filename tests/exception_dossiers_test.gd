extends "res://tests/dossiers_mondes_test.gd"
# 0.1.3.6 (#449) : « Non » sur un sous-dossier d'un dossier « Protégé » ou « Versions sécurisées ». Deux buts : ses mondes, et eux seuls, se suppriment ; et
# jamais un monde supprimable sans que le joueur l'ait choisi, où que les dossiers aillent (jeu, explorateur, autre version du jeu, autre instance).
# À la fin, un monde supprimé qui va à la Poubelle (#444). Une seule partie : … --script res://tests/exception_dossiers_test.gd -- _moved
const Instances = preload("res://scripts/launcher/instances.gd")
const Bin = preload("res://scripts/launcher/trash_bin.gd")

func _parts() -> Array:
	var wanted := OS.get_cmdline_user_args()
	return [_refused, _levels, _worlds_moved, _moved, _moved_with_it, _in_the_explorer, _above_changed, _versions, _by_hand, _copies_first, _older_version, _older_trips, _other_instance, _trash].filter(func(part: Callable) -> bool: return wanted.is_empty() or part.get_method() in wanted)

# --- Outils ---

func _note(path: String) -> Dictionary:
	return _json(top.path_join(path).path_join(Folders.NOTE))

func _make(tree: Tree_, paths: Array) -> void:
	for path: String in paths:
		if tree.create_folder(Folders.parent_of(path), path.get_file()).is_empty():
			push_error("test: « %s » not made%s" % [path, _why(tree)])

# « Souvenirs » protégé, dedans « Essais » (Non) et « Voisin », un monde dans chacun : {dossier: identifiant}.
func _build(tree: Tree_) -> Dictionary:
	_make(tree, ["Souvenirs", "Souvenirs/Essais", "Souvenirs/Voisin"])
	var ids := {}
	for path: String in ["Souvenirs", "Souvenirs/Essais", "Souvenirs/Voisin"]:
		ids[path.get_file()] = _world(tree, "T " + path.get_file(), path)
	tree.set_guard("Souvenirs", true)
	tree.set_guard("Souvenirs/Essais", false)
	return ids

# Ce que dit la mémoire, un jeu qui vient de s'ouvrir, et la règle commune (launcher et Réparer) : les trois doivent être d'accord.
func _guarded(tree: Tree_, path: String) -> bool:
	var here := not tree.guard_of(path).is_empty()
	check(here == not _open().guard_of(path).is_empty() and here == Folders.guards(Folders.scan(data).folders).get(path, false), "« %s »: the same everywhere" % path)
	return here

func _version(version: String) -> void:
	_edit(data.path_join("instance.json"), func(note: Dictionary) -> void: note.version = version)
	ProjectSettings.set_setting("application/config/version", version)

func _change(version: String) -> bool:
	var done: bool = Layout.arrange(data, version)
	if done:
		_version(version)
	else:
		print("   arrange %s : %s" % [version, Layout.last_error])
	return done

# --- Les parties ---

func _refused() -> void:
	var tree := _open()
	var ids := _build(tree)
	check(_note("Souvenirs/Essais").get("protege") == false and _note("Souvenirs/Essais").get("exception_dans") == "Souvenirs", "« Non » is written in its dossier.json, with the folder above")
	check(_guarded(tree, "Souvenirs") and not _guarded(tree, "Souvenirs/Essais") and _guarded(tree, "Souvenirs/Voisin"), "only this one is not protected")
	check(tree.exception_of("Souvenirs/Essais", "guard") == "Souvenirs/Essais" and tree.exception_of("Souvenirs/Voisin", "guard") == "" and tree.exceptions_to("Souvenirs", "guard") == ["Souvenirs/Essais"], "and it is known as an exception")
	_look(tree, "an exception")
	for id: String in [ids.Souvenirs, ids.Voisin]:
		for each: Tree_ in [tree, _open()]:
			check(not each.delete_world(id) and not each.delete_world(id, true) and not each.trash_world(id) and each.last_error.contains("protégé") and FileAccess.file_exists(each.world_folder(id).path_join(Store.BASE_FILE)), "the folder above and the one beside: still not deleted")
	check(tree.delete_world(ids.Essais) and not DirAccess.dir_exists_absolute(top.path_join("Souvenirs/Essais/T Essais")), "its own world is")
	marks.erase(ids.Essais)
	_look(tree, "after deleting")
	# « Oui » de nouveau : comme avant l'exception.
	check(tree.set_guard("Souvenirs/Essais", true) and _guarded(tree, "Souvenirs/Essais") and tree.guard_of("Souvenirs/Essais").from == "Souvenirs" and _note("Souvenirs/Essais").keys() == ["format"], "« Oui » again: it follows the folder above, nothing left of the exception")
	check(tree.exposed_by("Souvenirs") == 2 and tree.exposed_by("Souvenirs/Voisin") == 1 and tree.exposed_by("Souvenirs/Essais") == 0, "how many worlds would stop being protected")
	tree.set_guard("Souvenirs/Voisin", false)
	check(tree.exposed_by("Souvenirs") == 1, "without those which are not already")

func _levels() -> void:
	var tree := _open()
	var ids := _build(tree)
	_make(tree, ["Souvenirs/Essais/Dedans", "Souvenirs/Essais/Dedans/Au fond"])
	var deep := _world(tree, "T fond", "Souvenirs/Essais/Dedans/Au fond")
	check(not _guarded(tree, "Souvenirs/Essais/Dedans/Au fond") and tree.exception_of("Souvenirs/Essais/Dedans", "guard") == "Souvenirs/Essais", "what is inside an exception takes its « Non »")
	check(tree.set_guard("Souvenirs/Essais/Dedans", true) and _guarded(tree, "Souvenirs/Essais/Dedans/Au fond") and tree.guard_of("Souvenirs/Essais/Dedans/Au fond").from == "Souvenirs/Essais/Dedans", "and can be « Oui » again")
	check(not tree.delete_world(deep) and tree.exposed_by("Souvenirs") == 2 and not _guarded(tree, "Souvenirs/Essais"), "then its worlds are kept, not those of the exception")
	check(tree.set_guard("Souvenirs/Essais/Dedans/Au fond", false) and not _guarded(tree, "Souvenirs/Essais/Dedans/Au fond"), "an exception in there too")
	_look(tree, "levels")
	check(tree.set_guard("Souvenirs/Essais/Dedans", false) and not _note("Souvenirs/Essais/Dedans").has("protege") and not _note("Souvenirs/Essais/Dedans").has("exception_dans"), "« Non » where nothing above is protected: nothing to refuse")
	check(tree.delete_world(ids.Essais) and tree.delete_world(deep) and not tree.delete_world(ids.Voisin), "each one as shown")

func _worlds_moved() -> void:
	var tree := _open()
	var ids := _build(tree)
	check(tree.put(ids.Voisin, "Souvenirs/Essais") and not tree.guarded(ids.Voisin) and tree.put(ids.Voisin, "Souvenirs/Voisin") and tree.guarded(ids.Voisin) and not tree.delete_world(ids.Voisin), "a world put in the exception, then out of it")
	check(tree.put(ids.Essais, "Souvenirs") and tree.guarded(ids.Essais) and _open().guarded(ids.Essais) and tree.put(ids.Essais, "Souvenirs/Essais") and not tree.guarded(ids.Essais), "the other way round")
	_look(tree, "worlds moved")
	# Un monde glissé dans le dossier d'un autre suit le dossier de cet autre.
	_shift(top.path_join("Souvenirs/T Souvenirs"), top.path_join("Souvenirs/Voisin/T Voisin/T Souvenirs"))
	tree = _open()
	check(tree.guarded(ids.Souvenirs) and Folders.holds(Folders.guards(tree.folders), "Souvenirs/Voisin/T Voisin") and not Folders.holds(Folders.guards(tree.folders), "Souvenirs/Essais/T Essais") and not Folders.holds(Folders.guards(tree.folders), ""), "a world inside another one is as protected as it")

func _moved() -> void:
	# [ce qui bouge, son nouveau nom, où, où est « Essais » ensuite, encore « Non » ?]
	for each: Array in [
			["Souvenirs/Essais", "Brouillons", "Souvenirs", "Souvenirs/Brouillons", true, "renamed in the same folder"],
			["Souvenirs/Essais", "ESSAIS", "Souvenirs", "Souvenirs/ESSAIS", true, "only its capital letters"],
			["Souvenirs", "Vieux souvenirs", "", "Vieux souvenirs/Essais", true, "the folder above renamed"],
			["Souvenirs", "Souvenirs", "Libre", "Libre/Souvenirs/Essais", true, "the whole protected folder moved"],
			["Souvenirs", "Autres", "Coffre", "Coffre/Autres/Essais", true, "moved into another protected one, and renamed"],
			["Souvenirs/Essais", "Essais", "Coffre", "Coffre/Essais", false, "put in another protected folder"],
			["Souvenirs/Essais", "Essais", "Souvenirs/Voisin", "Souvenirs/Voisin/Essais", false, "put deeper in the same one"]]:
		_fresh()
		var tree := _open()
		var ids := _build(tree)
		_make(tree, ["Libre", "Coffre"])
		tree.set_guard("Coffre", true)
		check(tree.arrange_folder(each[0], each[1], each[2]) == (each[1] if each[2].is_empty() else each[2].path_join(each[1])), each[5] + ": done" + _why(tree))
		check(tree.places[ids.Essais] == each[3] and _guarded(tree, each[3]) == not each[4], each[5] + (": still « Non »" if each[4] else ": protected again"))
		check(_note(each[3]).has("exception_dans") == each[4] and _note(each[3]).get("exception_dans", each[3].get_base_dir()) == each[3].get_base_dir(), each[5] + ": its note says so")
		check(tree.guarded(ids.Souvenirs) and tree.guarded(ids.Voisin) and tree.delete_world(ids.Essais) == each[4], each[5] + ": the others are still protected")
		if each[4]:
			marks.erase(ids.Essais)
		_look(tree, each[5])
	# Sorti d'un dossier protégé, puis remis : il ne redevient pas une exception tout seul.
	_fresh()
	var tree := _open()
	var ids := _build(tree)
	check(tree.arrange_folder("Souvenirs/Essais", "Essais", "") == "Essais" and not _guarded(tree, "Essais") and tree.arrange_folder("Essais", "Essais", "Souvenirs") == "Souvenirs/Essais" and _guarded(tree, "Souvenirs/Essais") and not tree.delete_world(ids.Essais), "taken out, then back in the protected folder: protected")

# Une exception dans un dossier qui bouge : gardée seulement si la protection qu'elle refuse bouge avec elle.
func _moved_with_it() -> void:
	var tree := _open()
	_make(tree, ["Coffre", "Haut", "Haut/Milieu", "Haut/Milieu/Bas", "Haut/Milieu/Bas/Fond"])
	tree.set_guard("Coffre", true)
	tree.set_guard("Haut", true)
	tree.set_guard("Haut/Milieu/Bas", false)
	var id := _world(tree, "T bas", "Haut/Milieu/Bas")
	check(tree.arrange_folder("Haut/Milieu", "Centre", "Haut") == "Haut/Centre" and not _guarded(tree, "Haut/Centre/Bas") and _note("Haut/Centre/Bas").exception_dans == "Haut/Centre", "the folder that holds it renamed: still « Non »")
	check(tree.arrange_folder("Haut/Centre", "Centre", "Coffre") == "Coffre/Centre" and _guarded(tree, "Coffre/Centre/Bas") and not tree.delete_world(id), "put in another protected folder: protected")
	_look(tree, "moved with the folder that holds it")
	tree.set_guard("Coffre/Centre", true)
	tree.set_guard("Coffre/Centre/Bas", false)
	tree.set_guard("Coffre/Centre/Bas/Fond", true)
	check(tree.arrange_folder("Coffre/Centre", "Centre", "Haut") == "Haut/Centre" and not _guarded(tree, "Haut/Centre/Bas") and _guarded(tree, "Haut/Centre/Bas/Fond"), "with the protected folder it comes from: still « Non », and « Oui » below")
	# Deux propriétés, venues de deux dossiers : seule celle qui bouge avec lui reste refusée.
	tree.set_old("Haut", Folders.YES)
	tree.set_old("Haut/Centre/Bas", "")
	check(tree.old_of("Haut/Centre/Bas").is_empty() and tree.arrange_folder("Haut/Centre", "Centre", "") == "Centre", "« Versions sécurisées » refused too, then moved")
	check(_note("Centre/Bas").get("protege") == false and not _note("Centre/Bas").has("versions_securisees") and not _guarded(tree, "Centre/Bas"), "each property on its own")
	_look(tree, "two properties")

func _in_the_explorer() -> void:
	# [de, vers, où est « Essais », encore « Non » ?]
	for each: Array in [["Souvenirs/Essais", "Coffre/Essais", "Coffre/Essais", false], ["Souvenirs/Essais", "Souvenirs/Brouillons", "Souvenirs/Brouillons", true],
			["Souvenirs", "Album", "Album/Essais", false], ["Souvenirs", "Coffre/Souvenirs", "Coffre/Souvenirs/Essais", false], ["Souvenirs/Essais", "Souvenirs/Voisin/Essais", "Souvenirs/Voisin/Essais", false]]:
		_fresh()
		var tree := _open()
		var ids := _build(tree)
		_make(tree, ["Coffre"])
		tree.set_guard("Coffre", true)
		_shift(top.path_join(each[0]), top.path_join(each[1]))
		tree = _open()
		check(_guarded(tree, each[2]) == not each[3] and tree.guarded(ids.Souvenirs) and tree.guarded(ids.Voisin), "« %s » → « %s » in the explorer: %s" % [each[0], each[1], "still « Non »" if each[3] else "protected"])
		check(tree.delete_world(ids.Essais) == each[3], "its world too")
		if each[3]:
			marks.erase(ids.Essais)
		_look(tree, "in the explorer")
	# Une exception qui ne vaut plus ne revient pas quand le jeu, lui, remet le dossier à la même adresse.
	_fresh()
	var tree := _open()
	var ids := _build(tree)
	_shift(top.path_join("Souvenirs"), top.path_join("Album"))
	tree = _open()
	check(tree.arrange_folder("Album", "Souvenirs", "") == "Souvenirs" and _guarded(tree, "Souvenirs/Essais") and not tree.delete_world(ids.Essais), "renamed back in the game: what was shown stays, protected")
	# Une ancienne exception d'une seule propriété ne se réveille pas avec l'autre.
	tree.set_guard("Souvenirs/Essais", false)
	_shift(top.path_join("Souvenirs"), top.path_join("Album"))
	tree = _open()
	tree.set_old("Album", Folders.YES)
	check(tree.set_old("Album/Essais", "") and tree.old_of("Album/Essais").is_empty() and _guarded(tree, "Album/Essais") and not _note("Album/Essais").has("protege"), "« Non » for one property does not bring back the other")
	# Le dossier protégé copié dans l'explorateur.
	tree.set_guard("Album/Essais", false)
	Store.copy_folder(top.path_join("Album"), top.path_join("Album - Copie"))
	tree = _open()
	check(not _guarded(tree, "Album/Essais") and _guarded(tree, "Album - Copie/Essais"), "copied: the exception stays with the original")

func _above_changed() -> void:
	var tree := _open()
	var ids := _build(tree)
	check(tree.set_guard("Souvenirs", false) and not _guarded(tree, "Souvenirs/Essais") and tree.exception_of("Souvenirs/Essais", "guard").is_empty(), "nothing protected above any more: no longer an exception")
	check(tree.set_guard("Souvenirs", true) and not _guarded(tree, "Souvenirs/Essais") and tree.exceptions_to("Souvenirs", "guard") == ["Souvenirs/Essais"] and tree.guarded(ids.Voisin), "protected again: the « Non » the player chose is still there, and it is known")
	tree.set_guard("Souvenirs", false)
	check(tree.set_guard("Souvenirs/Essais", true) and _guarded(tree, "Souvenirs/Essais") and _note("Souvenirs/Essais").get("protege") == true and not _guarded(tree, "Souvenirs"), "« Oui » by itself, under an ordinary folder")
	tree.set_guard("Souvenirs", true)
	check(tree.set_guard("Souvenirs/Essais", false) and not _guarded(tree, "Souvenirs/Essais") and tree.delete_world(ids.Essais), "« Oui » by itself, then « Non » under a protected one")
	marks.erase(ids.Essais)
	_look(tree, "the folder above changed")
	# Un dossier posé directement dans mondes/ n'a rien à refuser.
	check(tree.set_guard("Souvenirs", false) and not _note("Souvenirs").has("exception_dans"), "no exception at the top")

func _versions() -> void:
	for main: bool in [false, true]:
		_fresh()
		var tree := _open()
		var label := "« Versions sécurisées principale »" if main else "« Versions sécurisées »"
		_make(tree, ["Vieux", "Vieux/Essais", "Vieux/Essais/Dedans", "Vieux/Voisin"])
		tree.set_old("Vieux", Folders.MAIN if main else Folders.YES)
		var ids := {}
		for path: String in ["Vieux", "Vieux/Essais", "Vieux/Essais/Dedans", "Vieux/Voisin"]:
			ids[path] = _world(tree, "T " + path.get_file(), path, _old())
		check(tree.set_old("Vieux/Essais", "") and _note("Vieux/Essais").get("versions_securisees") == "non" and _note("Vieux/Essais").get("exception_dans") == "Vieux", label + ": « Non » is written")
		var olds := Folders.olds(Folders.scan(data).folders)
		check(olds == {"Vieux": true, "Vieux/Essais": false, "Vieux/Essais/Dedans": false, "Vieux/Voisin": true} and tree.old_of("Vieux/Essais/Dedans").is_empty() and tree.old_of("Vieux/Voisin").from == "Vieux", label + ": only for this one, and what is inside")
		var loose := _world(tree, "T racine", "", _old())
		for turn in range(3):
			tree = _open()
			Shelves.of(tree).auto_secure()
			check(ids.keys().all(func(path: String) -> bool: return tree.places[ids[path]] == path), label + ": the old worlds stay where they are, opening %d" % (turn + 1))
		check(tree.places[loose] == ("Vieux" if main else MAIN_NAME), label + ": one left in mondes/ still tidies itself")
		_look(tree, label)
		check(tree.set_old("Vieux/Essais", Folders.YES) and tree.old_of("Vieux/Essais").from == "Vieux" and _note("Vieux/Essais").keys() == ["format"], label + ": « Oui » again")
		# Les deux propriétés à la fois ; l'une change sans toucher à l'autre.
		tree.set_guard("Vieux", true)
		tree.set_guard("Vieux/Essais", false)
		tree.set_old("Vieux/Essais", "")
		check(tree.set_old("Vieux/Essais", Folders.YES) and not _guarded(tree, "Vieux/Essais") and tree.old_of("Vieux/Essais").from == "Vieux" and tree.set_old("Vieux/Essais", "") and tree.set_guard("Vieux/Essais", true) and _guarded(tree, "Vieux/Essais") and tree.old_of("Vieux/Essais").is_empty(), label + ": both, one at a time")
	# Une exception devient la principale : il n'y en a toujours qu'une.
	var tree := _open()
	check(tree.set_old("Vieux/Essais", Folders.MAIN) and tree.main_folder() == "Vieux/Essais" and _open().main_folder() == "Vieux/Essais" and tree.folder_named("Vieux").old == Folders.YES and not _note("Vieux/Essais").has("exception_dans"), "an exception can become the main one")
	_look(tree, "the main one changed")

# dossier.json retouché à la main, ou écrit par une autre version : dans le doute, protégé.
func _by_hand() -> void:
	var tree := _open()
	_build(tree)
	for each: Array in [[{"protege": false}, true, "without the folder above"], [{"protege": false, "exception_dans": ""}, true, "an empty address"], [{"protege": false, "exception_dans": 3}, true, "an address that is a number"],
			[{"protege": false, "exception_dans": "Ailleurs"}, true, "another folder"], [{"protege": 0, "exception_dans": "Souvenirs"}, true, "a number"], [{"protege": null, "exception_dans": "Souvenirs"}, true, "nothing"],
			[{"exception_dans": "Souvenirs"}, true, "only the address"], [{"protege": "Non", "exception_dans": "souvenirs"}, false, "« Non » in letters, other capitals"], [{"protege": true, "exception_dans": "Souvenirs"}, true, "« Oui »"]]:
		_write(top.path_join("Souvenirs/Essais/dossier.json"), JSON.stringify(each[0]))
		tree = _open()
		check(_guarded(tree, "Souvenirs/Essais") == each[1], "by hand, %s: %s" % [each[2], "protected" if each[1] else "not protected"])
	_write(top.path_join("Souvenirs/Essais/dossier.json"), JSON.stringify({"format": 2, "protege": false, "exception_dans": "Souvenirs", "couleur": "bleu"}))
	tree = _open()
	tree.arrange_folder("Souvenirs", "Album", "")
	var note := _note("Album/Essais")
	check(note.get("couleur") == "bleu" and note.get("format") == 2 and note.get("exception_dans") == "Album" and not _guarded(tree, "Album/Essais"), "what a newer version wrote there stays")
	_write(top.path_join("Album/Essais/dossier.json"), "{ abîmé")
	check(_guarded(_open(), "Album/Essais"), "unreadable: protected")

func _copies_first() -> void:
	var tree := _open()
	var ids := _build(tree)
	_make(tree, ["Souvenirs/Essais/Coffre"])
	tree.set_guard("Souvenirs/Essais/Coffre", true)
	ids.Coffre = _world(tree, "T Coffre", "Souvenirs/Essais/Coffre")
	# app_folders.gd (ready_to_open) demande guarded avant chaque partie.
	check(tree.guarded(ids.Souvenirs) and tree.guarded(ids.Voisin) and tree.guarded(ids.Coffre) and not tree.guarded(ids.Essais), "a copy before each game: where each folder says so")

# Une version du jeu à listes : l'exception y va comme un dossier ordinaire, le reste ne bouge pas ; au retour, tout revient, le « Non » aussi.
func _older_version() -> void:
	for version: String in ["0.1.3.3", "0.1.3.1", "0.0.6", "0.0.5.21"]:
		_fresh()
		var tree := _open()
		var ids := _build(tree)
		_make(tree, ["Vieux", "Vieux/Essais", "Souvenirs/Essais/Coffre"])
		tree.set_old("Vieux", Folders.MAIN)
		tree.set_old("Vieux/Essais", "")
		tree.set_guard("Souvenirs/Essais/Coffre", true)
		ids["Vieux"] = _world(tree, "T Vieux", "Vieux", _old())
		ids["Vieux essai"] = _world(tree, "T Vieux essai", "Vieux/Essais", _old())
		ids["Coffre"] = _world(tree, "T Coffre", "Souvenirs/Essais/Coffre")
		var places := tree.places.duplicate()
		var notes := {}
		for each: Dictionary in tree.folders:
			notes[each.path] = _note(each.path)
		var guards := Folders.guards(tree.folders)
		var guarded := tree.worlds.filter(func(item: Dictionary) -> bool: return Folders.holds(guards, tree.places[item.id])).size()
		check(guarded == 3 and _change(version), "%s: 3 protected worlds announced" % version)
		var there: Shelves = null if version == "0.0.5.21" else Shelves.new(Shelves.Catalog.new(index_path, top))
		var seen := {}
		for list: String in (["default"] if there == null else Shelves.LISTS):
			var catalog: RefCounted = Shelves.Catalog.new(index_path, top) if there == null else there.catalogs[list]
			for item: Dictionary in catalog.worlds:
				seen[item.id] = list
				check(_json(catalog.world_folder(item.id).path_join("joueur.json")).get("note") == marks[item.id], "%s: « %s » is whole there" % [version, item.name])
		check(seen == {ids.Essais: "default", ids["Vieux essai"]: "default", ids["Vieux"]: "default" if there == null else "versions"}, "%s: exactly those are not protected (%s)" % [version, seen])
		for id: String in [ids.Souvenirs, ids.Voisin, ids.Coffre]:
			check(DirAccess.dir_exists_absolute(top.path_join(places[id]).path_join(tree.find_world(id).folder)), "%s: the protected ones did not move" % version)
		if there != null:
			there.auto_secure()
			check(there.list_of(ids["Vieux essai"]) == "default", "%s: the old world of the exception does not tidy itself there" % version)
		_change(NOW)
		tree = _open()
		check(tree.places == places, "%s and back: every world where it was %s" % [version, tree.places])
		check(notes.keys().all(func(path: String) -> bool: return _note(path) == notes[path]) and Folders.guards(tree.folders) == guards, "%s and back: every « Non » too" % version)
		_look(tree, version + " and back")

# Plusieurs allers-retours, avec des changements là-bas.
func _older_trips() -> void:
	var tree := _open()
	var ids := _build(tree)
	for turn in range(3):
		check(_change("0.1.3.3"), "trip %d" % turn)
		var there := Shelves.new(Shelves.Catalog.new(index_path, top))
		var sub := there.folder_of(ids.Essais)
		check(sub == "Souvenirs - Essais", "trip %d: a subfolder with a clear name (%s)" % [turn, sub])
		if turn == 0:
			# Un nouveau monde à côté ; un autre mis en sécurité là-bas : il ne revient pas dans l'exception.
			var fresh: Dictionary = there.catalogs.default.create_world("Neuf", "5")
			_play(there.catalogs.default.world_folder(fresh.id), "début de Neuf")
			marks[fresh.id] = "début de Neuf"
			there.put_in_folder(fresh.id, sub)
			ids.Neuf = fresh.id
		if turn == 1:
			check(there.move_world(ids.Neuf, "secure"), "put in « Sécurisés » there")
		check(_change(NOW), "back %d" % turn)
		tree = _open()
		check(tree.places[ids.Essais] == "Souvenirs/Essais" and not _guarded(tree, "Souvenirs/Essais") and _guarded(tree, "Souvenirs"), "trip %d: the « Non » is still there" % turn)
		check(tree.guarded(ids.Neuf) == (turn > 0), "trip %d: the other world is as protected as the player wanted" % turn)
		_look(tree, "trip %d" % turn)
	# « Sécurisés » a un sous-dossier « Non » : un monde mis en sécurité là-bas, dans un sous-dossier de ce nom, n'y va pas.
	_make(tree, [Folders.SAFE_NAME + "/Été"])
	tree.set_guard(Folders.SAFE_NAME + "/Été", false)
	check(_change("0.1.3.3"), "one more")
	var there := Shelves.new(Shelves.Catalog.new(index_path, top))
	there.create_folder("secure", "Été")
	there.move_world(ids.Essais, "secure")
	there.put_in_folder(ids.Essais, "Été")
	check(_change(NOW), "and back")
	tree = _open()
	check(tree.guarded(ids.Essais) and tree.places[ids.Essais].begins_with(Folders.SAFE_NAME + "/") and not _guarded(tree, Folders.SAFE_NAME + "/Été"), "made safe there: never in a folder which is not (%s)" % tree.places[ids.Essais])
	_look(tree, "made safe there")

# Copié dans une autre instance : les mêmes dossiers, les mêmes propriétés.
func _other_instance() -> void:
	var tree := _open()
	var ids := _build(tree)
	_make(tree, ["Libre", "Libre/Essais"])
	ids.Libre = _world(tree, "T Libre", "Libre/Essais")
	# Une exception qui ne sert plus : rien n'est protégé au-dessus.
	tree.set_guard("Libre", true)
	tree.set_guard("Libre/Essais", false)
	tree.set_guard("Libre", false)
	var other := place.path_join("autre")
	_write(other.path_join("instance.json"), JSON.stringify({"version": NOW, "rangement": 1}))
	var there: Tree_ = Shelves.open(other.path_join("worlds.json"))
	# Là-bas, « Libre » existe déjà, protégé par le joueur.
	there.create_folder("", "Libre")
	there.set_guard("Libre", true)
	var batch := {}
	for id: String in ids.values():
		check(not Copies.send(index_path, id, other.path_join("worlds.json"), NOW, batch).is_empty(), "sent" + Copies.last_error)
	there = Shelves.open(other.path_join("worlds.json"))
	check(Folders.guards(there.folders) == {"Libre": true, "Libre/Essais": true, "Souvenirs": true, "Souvenirs/Essais": false, "Souvenirs/Voisin": true}, "the « Non » in use goes with its folder, an unused one does not (%s)" % Folders.guards(there.folders))
	check(there.worlds.size() == 4 and there.places.values().has("Souvenirs/Essais"), "every world is there")
	_look(tree, "the originals did not change")
	# « Sécurisés » d'une instance à listes : jamais dans un sous-dossier « Non » de celle-ci.
	var before := place.path_join("avant")
	_write(before.path_join("instance.json"), JSON.stringify({"version": "0.1.3.3", "rangement": 1}))
	var lists := Shelves.new(Shelves.Catalog.new(before.path_join("worlds.json"), before.path_join("mondes")))
	var made: Dictionary = lists.catalogs.secure.create_world("À l'abri", "5")
	lists.create_folder("secure", "Été")
	lists.put_in_folder(made.id, "Été")
	there.create_folder("", Folders.SAFE_NAME)
	there.set_guard(Folders.SAFE_NAME, true)
	there.create_folder(Folders.SAFE_NAME, "Été")
	there.set_guard(Folders.SAFE_NAME + "/Été", false)
	check(not Copies.send(before.path_join("worlds.json"), made.id, other.path_join("worlds.json"), NOW, {}).is_empty(), "sent from lists")
	there = Shelves.open(other.path_join("worlds.json"))
	var safe: Array = there.worlds.filter(func(item: Dictionary) -> bool: return item.name == "À l'abri")
	check(safe.size() == 1 and there.guarded(safe[0].id), "a safe world stays safe (%s)" % there.places.get(safe[0].id if not safe.is_empty() else "", ""))

# --- La Poubelle ---

# world_tree.gd : trash_world, avec la vraie Poubelle (la sienne : tests/poubelle_test.gd).
func _trash() -> void:
	# Instances et Poubelle : Windows seulement.
	if not OS.has_feature("windows"):
		return
	# Hors d'une instance rangée : refusé, et rien ne bouge.
	Instances.common = ProjectSettings.globalize_path(place.path_join("Godot/app_userdata/OrbMeka"))
	Instances.root = Instances.common.get_base_dir().path_join(Instances.FOLDER)
	var tree := _open()
	var id := _world(tree, "Seul")
	var before := _files(data)
	check(not tree.trash_world(id) and not tree.last_error.is_empty() and _files(data) == before and Bin.items().is_empty(), "not an instance of the launcher: refused, nothing changed (%s)" % tree.last_error)
	marks = {}
	data = Instances.root.path_join("Essai")
	index_path = data.path_join("worlds.json")
	top = data.path_join("mondes")
	_write(data.path_join("instance.json"), JSON.stringify({"version": NOW, "creation": "2026-12-25T10:00:00", "rangement": 1}))
	tree = _open()
	var ids := _build(tree)
	ids.Lac = _world(tree, "Lac")
	ids.Vieux = _world(tree, "Vieux", "", _old())
	tree.put(ids.Vieux, "Souvenirs/Essais")
	tree.put(ids.Vieux, "")
	_look(tree, "before the bin")
	# Les mêmes refus que pour une vraie suppression.
	before = _files(data)
	check(not tree.trash_world(ids.Voisin) and tree.last_error.contains("protégé") and _files(data) == before, "protected: refused")
	_shift(top.path_join("Lac"), top.path_join("Souvenirs/Essais/T Essais/Lac"))
	check(not tree.trash_world(ids.Lac) and tree.last_error == Tree_.MOVED % "Lac" and not tree.trash_world(ids.Essais) and tree.last_error == Tree_.INSIDE % "T Essais", "moved in the explorer, or with another world inside: refused")
	_shift(top.path_join("Souvenirs/Essais/T Essais/Lac"), top.path_join("Lac"))
	tree = _open()
	check(Bin.items().is_empty(), "nothing in the bin yet")
	# Posé dans mondes/, puis dans un dossier ; remis, chacun retrouve sa place.
	for name: String in ["Lac", "Vieux", "Essais"]:
		Copies.make(tree.world_folder(ids[name]), tree.find_world(ids[name]), "à la main")
		var folder := tree.world_folder(ids[name])
		var files := _files(folder)
		check(tree.trash_world(ids[name]) and tree.find_world(ids[name]).is_empty() and not DirAccess.dir_exists_absolute(folder) and not ids[name] in _listed(), "« %s » goes to the bin%s" % [name, _why(tree)])
		var items := Bin.items()
		check(items.size() == 1 and items[0].kind == Bin.WORLD and items[0].name == tree_name(name) and _files(Bin.place_of(items[0].id).path_join(folder.get_file())) == files, "« %s » is there, whole" % name)
		check(Copies.count(Folders.copies_root(data).path_join(tree_name(name))) == 0 and Shelves.of(tree).removed_in("default").is_empty(), "« %s »: its copies went with it" % name)
		var kept: String = marks[ids[name]]
		marks.erase(ids[name])
		_look(tree, "« %s » in the bin" % name)
		check(not Bin.restore(items[0].id).is_empty() and Bin.items().is_empty(), "« %s » put back%s" % [name, Bin.last_error])
		marks[ids[name]] = kept
		tree = _open()
		Shelves.of(tree).auto_secure()
		check(tree.world_folder(ids[name]) == folder and Copies.count(folder) == 1, "« %s » is where it was, with its copy" % name)
		_look(tree, "« %s » back" % name)
	# Ses copies restent ici : il se reprend aussi d'elles.
	check(tree.trash_world(ids.Lac, true) and Shelves.of(tree).removed_in("default").size() == 1 and Bin.items().size() == 1, "its copies stay when asked")
	marks.erase(ids.Lac)
	_look(tree, "copies kept here")
	# Un fichier tenu par un autre programme : il reste exactement où il était.
	for name: String in ["Vieux", "Essais"]:
		before = _files(data)
		var order := _listed()
		var held := FileAccess.open(tree.world_folder(ids[name]).path_join("joueur.json"), FileAccess.READ)
		check(not tree.trash_world(ids[name]) and tree.last_error.contains("utilisé") and not tree.find_world(ids[name]).is_empty(), "« %s » held by another program: refused" % name)
		held.close()
		check(_files(data) == before and _listed() == order and Bin.items().size() == 1, "« %s »: nothing changed" % name)
		_look(tree, "« %s » held" % name)
	Bin.erase_all()
	Instances.common = ""
	Instances.root = ""

func tree_name(name: String) -> String:
	return "T Essais" if name == "Essais" else name
