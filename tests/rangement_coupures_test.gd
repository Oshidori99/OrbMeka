extends "res://tests/rangement_mondes_test.gd"
# 0.1.3.4 (#441) : le rangement des mondes d'une instance (scripts/world/world_layout.gd) coupé après chacune de ses écritures (courant, jeu fermé), puis repris dans
# un sens et dans l'autre ; ou une seule écriture refusée (fichier ouvert ailleurs). Outils, mondes et anciennes versions : tests/rangement_mondes_test.gd.
# D'ordinaire, chaque étape est reprise dans un sens, la suivante dans l'autre ; « -- tout » : chaque étape dans les deux sens, et chaque refus (3 min). À lancer
# quand world_layout.gd, world_copies.gd, world_folders.gd ou safe_files.gd changent.

func _parts() -> Array:
	return [_first_copies, _cuts, _refusals]

# La copie de sécurité d'avant, coupée au milieu.
func _first_copies() -> void:
	var shelves := _old()
	_world(shelves, "Seul", "versions", "Sous", _generation(30))
	_world(shelves, "Autre", "default", "Là")
	_lighten()
	_cut_everywhere(OLD, NEW, {"Seul": "Versions sécurisées/Sous", "Autre": "Là"}, {"Seul": "versions/Sous", "Autre": "default/Là"}, {"Seul": "versions/Sous", "Autre": "default/Là"}, "with its first copies", 2)

# --- Coupure à chaque étape ---

# Le même code, mais chaque écriture, renommage ou effacement passe par un compteur : au-delà, plus rien ne touche le disque, exactement comme un courant coupé.
const COUNTER := "extends RefCounted
static var left := -1
static var single := false
static var done := 0
static var last := \"\"
static var journal := []
static func go(what: String) -> bool:
	if single:
		done += 1
		if done == left:
			last = what
		return done != left
	if left >= 0 and done >= left:
		return false
	done += 1
	last = what
	journal.append(what)
	return true
static func rename_absolute(from: String, to: String) -> int:
	return DirAccess.rename_absolute(from, to) if go(\"renommer \" + from.get_file() + \" en \" + to.get_file()) else FAILED
static func remove_absolute(path: String) -> int:
	if not FileAccess.file_exists(path) and not DirAccess.dir_exists_absolute(path):
		return ERR_DOES_NOT_EXIST
	return DirAccess.remove_absolute(path) if go(\"enlever \" + path.get_file()) else FAILED
static func make_dir_recursive_absolute(path: String) -> int:
	if DirAccess.dir_exists_absolute(path):
		return OK
	return DirAccess.make_dir_recursive_absolute(path) if go(\"dossier \" + path.get_file()) else FAILED
static func copy_absolute(from: String, to: String) -> int:
	if go(\"copier \" + from.get_file()):
		return DirAccess.copy_absolute(from, to)
	if not single and left == done:
		last = \"copier à moitié \" + from.get_file()
		done += 1
		left = 0
		half(to, FileAccess.get_file_as_bytes(from))
	return FAILED
static func open(path: String, mode: int) -> FileAccess:
	if single and mode == FileAccess.WRITE:
		return FileAccess.open(path, mode) if go(\"écrire \" + path.get_file()) else null
	return FileAccess.open(path, mode) if mode == FileAccess.READ or left < 0 or done < left else null
static func store(file: FileAccess, text: String) -> void:
	if single or go(\"écrire \" + file.get_path().get_file()):
		file.store_string(text)
	elif left == done:
		last = \"écrire à moitié \" + file.get_path().get_file()
		done += 1
		left = 0
		file.store_string(text.left(text.length() / 2))
static func half(path: String, bytes: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_buffer(bytes.slice(0, bytes.size() / 2))
"
const CORE := ["world/world_layout.gd", "world/world_tree.gd", "world/world_copies.gd", "world/world_store.gd", "world/world_catalog.gd", "launcher/world_folders.gd", "launcher/safe_files.gd"]
# Compilé une seule fois.
static var _counted := {}

func _counted_core() -> Dictionary:
	if not _counted.is_empty():
		return _counted
	var here := Essais.dossier(PLACE + "-code")
	_write(here.path_join(STARTED), "")
	_write(here.path_join("compteur.gd"), COUNTER)
	for path: String in CORE:
		var text := FileAccess.get_file_as_string("res://scripts/" + path)
		for other: String in CORE:
			text = text.replace("res://scripts/" + other, here.path_join(other.get_file()))
		for name: String in ["rename_absolute", "remove_absolute", "make_dir_recursive_absolute", "copy_absolute"]:
			text = text.replace("DirAccess." + name, "Compteur." + name)
		text = text.replace("FileAccess.open(", "Compteur.open(").replace("file.store_string(", "Compteur.store(file, ")
		# Arrêté, un remplacement ne réussira plus : inutile d'attendre avant de réessayer.
		text = text.replace("const PAUSE := 15", "const PAUSE := 0")
		var lines := text.split("\n")
		# world_tree.gd l'a déjà de world_catalog.gd.
		if not path.ends_with("world_tree.gd"):
			lines.insert(1, "const Compteur = preload(\"%s\")" % here.path_join("compteur.gd"))
		_write(here.path_join(path.get_file()), "\n".join(lines))
	_counted = {"counter": load(here.path_join("compteur.gd")), "layout": load(here.path_join("world_layout.gd")), "folders": load(here.path_join("world_folders.gd"))}
	return _counted

# Le rangement, arrêté après « steps » écritures (-1 : jusqu'au bout) ; renvoie combien il en a fait.
func _arrange_until(folder: String, version: String, steps: int, single := false) -> int:
	var core := _counted_core()
	core.counter.single = single
	core.counter.left = steps
	core.counter.done = 0
	core.counter.journal = []
	core.folders.during = ""
	core.folders.forget_copies(folder)
	core.layout.arrange(folder, version)
	core.counter.left = -1
	core.counter.single = false
	Folders.forget_copies(folder)
	return core.counter.done

func _cuts() -> void:
	_build_small()
	# Les copies d'abord faites : la coupure tombe dans le rangement lui-même (celle des copies : _first_copies).
	Copies.protect(data.path_join("worlds.json"), "essai")
	var after := {"Racine": "", "Plage": "Lot", "Secret": "Sécurisés/Clé", "Vieux": "Versions sécurisées"}
	var lists := {"Racine": "default/", "Plage": "default/Lot", "Secret": "secure/Clé", "Vieux": "versions/"}
	var back := lists.duplicate()
	back.erase("Secret")
	_cut_everywhere(OLD, NEW, after, lists, back, "to folders", 2)
	# Le retour, depuis des dossiers imbriqués.
	_change(NEW)
	var tree := _tree()
	tree.create_folder("Lot", "Dedans")
	tree.put(ids.Racine, "Lot/Dedans")
	Copies.protect(data.path_join("worlds.json"), "essai")
	after.Racine = "Lot/Dedans"
	back.Racine = "default/Lot - Dedans"
	_cut_everywhere(NEW, OLD, after, back, back, "to the lists", 2)
	# Et l'aller qui suit un retour (la place de chaque monde vient de mondes-places.json).
	_change(OLD)
	Copies.protect(data.path_join("worlds.json"), "essai")
	_cut_everywhere(OLD, NEW, after, back, back, "to folders again", 3)

# Deux fichiers par monde : la coupure à chaque étape recopie tout des centaines de fois.
func _lighten() -> void:
	for id: String in files:
		var folder := data.path_join(_on_disk()[id][0])
		for name: String in ["objets.json", Metadata.STATS_FILE]:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(folder.path_join(name)))
		Store.delete_folder(folder.path_join(Store.ZONES_DIR))
		files[id] = _files(folder)

func _build_small() -> void:
	var shelves := _old()
	_world(shelves, "Racine")
	_world(shelves, "Plage", "default", "Lot")
	_world(shelves, "Secret", "secure", "Clé")
	_world(shelves, "Vieux", "versions", "", _generation(30))
	_lose(shelves, "Perdu", "default")
	_lose(shelves, "Perdu ailleurs", "versions")
	_lighten()
	Copies.make(shelves.catalogs.versions.world_folder(ids.Vieux), shelves.world_of(ids.Vieux), "à la main")

# data est prêt pour « from » ; le passage à « to » est coupé après chaque écriture, puis repris dans un sens et dans l'autre.
# every : d'ordinaire, une étape sur « every ». places : les dossiers en 0.1.3.4 ; before : ce qu'une ancienne version voit si rien n'a bougé ; back : ce qu'elle voit une fois l'instance passée par la 0.1.3.4.
func _cut_everywhere(from: String, to: String, places: Dictionary, before: Dictionary, back: Dictionary, label: String, every := 1) -> void:
	var start := Time.get_ticks_msec()
	_counted_core()
	var model := place.path_join("modele")
	Store.delete_folder(model)
	_copy_all(data, model)
	var cut := place.path_join("coupe")
	var again := place.path_join("reprise")
	Store.delete_folder(cut)
	var lost := ids.values().filter(func(id: String) -> bool: return not files.has(id))
	_copy_all(model, cut)
	_version(from, cut)
	# Une instance jamais passée par la 0.1.3.4 garde sa ligne perdue : la 0.1.3.3 la recrée déjà vide, comme avant.
	var known_lost := _ghosts(cut)
	var allowed := before.duplicate()
	for each: String in known_lost:
		allowed[each.get_slice(" (", 0)] = each.get_slice(" (", 1).trim_suffix(")") + "/"
	var copies := _by_hand(cut)
	var wanted_blocked := {}
	for id: String in lost:
		wanted_blocked[_name_of(id)] = "lost"
	var steps := _arrange_until(cut, to, -1)
	var journal: Array = _counted.counter.journal
	var problems := {"missing": [], "ghosts": [], "old_ready": [], "forward": [], "places": [], "backward": [], "lists": [], "round": [], "copies": []}
	var ordinary := not "tout" in OS.get_cmdline_user_args()
	var resumed := 0
	var changes := 0
	for step in range(steps + 1):
		# Un fichier écrit à côté (.tmp), une copie en préparation ou un dossier encore vide : rien n'a changé depuis l'étape d'avant, essayée avec ce fichier à moitié écrit.
		if ordinary and step > 0 and step < steps and ["écrire", "copier", "dossier"].any(func(word: String) -> bool: return journal[step - 1].begins_with(word)):
			continue
		changes += 1
		if ordinary and changes % every != 0:
			continue
		Store.delete_folder(cut)
		_copy_all(model, cut)
		_arrange_until(cut, to, step)
		var at: String = "%d (%s)" % [step, _counted.counter.last]
		var note := func(kind: String, found: Array) -> void:
			for each: String in found:
				problems[kind].append("étape %s : %s" % [at, each])
		note.call("missing", _whole(cut))
		note.call("ghosts", _ghosts(cut, lost))
		resumed += 1
		# Reprise vers les vrais dossiers (sauf « prête pour la 0.1.3.3 » : toujours vérifié, plus bas).
		if ordinary and resumed % 2 == 0 and not Layout.settled(cut, OLD):
			_finish(cut, places, wanted_blocked, copies, note)
			continue
		# Reprise vers les listes, puis l'aller.
		Store.delete_folder(again)
		_copy_all(cut, again)
		Folders.forget_copies(again)
		if Layout.settled(again, OLD):
			# Prête, dit-elle : la 0.1.3.3 peut être lancée tout de suite, il ne doit rien manquer.
			note.call("old_ready", _ghosts(again).filter(func(each: String) -> bool: return not each in known_lost))
			_version(OLD, again)
			var seen := _seen(OLD, again)
			note.call("old_ready", back.keys().filter(func(name: String) -> bool: return not seen.has(name)).map(func(name: String) -> String: return name + " absent"))
			note.call("old_ready", seen.keys().filter(func(name: String) -> bool: return seen[name] != back.get(name, "") and seen[name] != allowed.get(name, "")).map(func(name: String) -> String: return "%s dans « %s »" % [name, seen[name]]))
			note.call("old_ready", _whole(again))
			if ids.has("Vieux") and _by_hand(again.path_join("mondes-versions")) != 1:
				note.call("old_ready", ["les copies de Vieux ne sont pas dans son dossier"])
		else:
			if not Layout.arrange(again, OLD):
				note.call("backward", [Layout.last_error])
			_version(OLD, again)
			note.call("backward", _ghosts(again) + _whole(again))
			note.call("lists", _differences(_seen(OLD, again), back))
			if _by_hand(again) != copies:
				note.call("copies", ["%s au lieu de %s, dans les listes" % [_by_hand(again), copies]])
			# Et de nouveau vers les dossiers : l'état est alors celui d'un retour sans coupure.
			if not ordinary or resumed % 9 == 1:
				if not Layout.arrange(again, NEW):
					note.call("round", [Layout.last_error])
				_version(NEW, again)
				note.call("round", _differences(_placed(again), places) + _whole(again))
		if not ordinary:
			_finish(cut, places, wanted_blocked, copies, note)
	_version(from)
	print("   %s : %d étapes, %d reprises, %d ms" % [label, steps, resumed, Time.get_ticks_msec() - start])
	check(steps > 10 and resumed > 5, "cut %s: %d steps tried" % [label, steps])
	clean(problems.missing, "cut %s: every world is on the disk, whole, at each step" % label)
	clean(problems.ghosts, "cut %s: at no step does a list line name a missing folder" % label)
	clean(problems.old_ready, "cut %s: when 0.1.3.3 may start at once, it sees every world and creates none" % label)
	clean(problems.forward, "cut %s: finished to folders, nothing lost" % label)
	clean(problems.places, "cut %s: finished to folders, each world at its place" % label)
	clean(problems.backward, "cut %s: finished to the lists, nothing lost" % label)
	clean(problems.lists, "cut %s: finished to the lists, each world in its list" % label)
	clean(problems.round, "cut %s: and to folders again, each world at its place" % label)
	clean(problems.copies, "cut %s: the copies made by the player are all there, once" % label)

# Une seule écriture refusée (fichier ouvert ailleurs, antivirus), les suivantes marchent : au pire le rangement s'arrête, jamais il ne perd ou ne cache un monde.
func _refusals() -> void:
	_build_small()
	var after := {"Racine": "", "Plage": "Lot", "Secret": "Sécurisés/Clé", "Vieux": "Versions sécurisées"}
	var back := {"Racine": "default/", "Plage": "default/Lot", "Vieux": "versions/"}
	_refuse_everywhere(OLD, NEW, after, "to folders")
	_change(NEW)
	_refuse_everywhere(NEW, OLD, back, "to the lists")

func _refuse_everywhere(from: String, to: String, wanted: Dictionary, label: String) -> void:
	var start := Time.get_ticks_msec()
	var model := place.path_join("modele")
	var cut := place.path_join("coupe")
	var lost := ids.values().filter(func(id: String) -> bool: return not files.has(id))
	for folder: String in [model, cut]:
		Store.delete_folder(folder)
		_copy_all(data, folder)
	var steps := _arrange_until(cut, to, -1)
	var problems := []
	var stopped := 0
	for step in range(1, steps + 1, 1 if "tout" in OS.get_cmdline_user_args() else 6):
		Store.delete_folder(cut)
		_copy_all(model, cut)
		_arrange_until(cut, to, step, true)
		var found := _whole(cut) + _ghosts(cut, lost)
		if not Layout.settled(cut, to):
			stopped += 1
			if not Layout.arrange(cut, to):
				found.append(Layout.last_error)
		_version(to, cut)
		found.append_array(_differences(_placed(cut) if to == NEW else _seen(to, cut), wanted) + _whole(cut) + _ghosts(cut, lost))
		if _by_hand(cut) != 1:
			found.append("%d copies du joueur" % _by_hand(cut))
		problems.append_array(found.map(func(each: String) -> String: return "refus %d (%s) : %s" % [step, _counted.counter.last, each]))
	_version(from)
	print("   refus, %s : %d étapes, %d arrêts, %d ms" % [label, steps, stopped, Time.get_ticks_msec() - start])
	check(steps > 10 and stopped > 0, "one write refused, %s: %d steps tried" % [label, steps])
	clean(problems, "one write refused, %s: nothing lost or hidden, and the next time it is finished" % label)

func _finish(cut: String, places: Dictionary, wanted_blocked: Dictionary, copies: int, note: Callable) -> void:
	Folders.forget_copies(cut)
	if not Layout.arrange(cut, NEW):
		note.call("forward", [Layout.last_error])
	_version(NEW, cut)
	var tree := _tree(cut)
	note.call("places", _differences(_placed(cut, tree), places))
	note.call("forward", _differences(_blocked(tree), wanted_blocked) + _whole(cut))
	if _by_hand(cut) != copies:
		note.call("copies", ["%s au lieu de %s" % [_by_hand(cut), copies]])

# Les copies faites par le joueur, où qu'elles soient : jamais perdues, jamais en double.
func _by_hand(folder: String) -> int:
	var count := 0
	for name in _names(folder):
		if name == Store.ZONES_DIR:
			continue
		if str(_read(folder.path_join(name).path_join(Copies.NOTE)).get("raison", "")) == "à la main" and not name.begins_with("."):
			count += 1
		else:
			count += _by_hand(folder.path_join(name))
	return count
