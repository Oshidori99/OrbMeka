extends SceneTree
# 0.1.4 (#196) : les sauvegardes d'une partie (session_saves.gd) et « Quitter sans sauvegarder » : celle de l'ouverture et les 5 dernières, chaque fichier relu octet
# par octet, le retour en arrière arrêté net à n'importe quel moment (un vrai deuxième programme, tué), la Poubelle, le Web, les copies de sécurité jamais touchées.
# Une seule partie : … --script res://tests/quitter_sans_test.gd -- _points
const Essais = preload("res://tools/essais.gd")
const Store = preload("res://scripts/world/world_store.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Tree_ = preload("res://scripts/world/world_tree.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Copies = preload("res://scripts/world/world_copies.gd")
const Saves = preload("res://scripts/world/session_saves.gd")
const TrashBin = preload("res://scripts/launcher/trash_bin.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const GO_BACK := "--reviens"
var name_ := "quitter-sans"
var place := ""
# L'instance d'essai.
var data := ""
var catalog: Catalog
var item := {}
var folder := ""
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if GO_BACK in args:
		_be_killed(args[1], args[2])
		return
	var real := [Instances.common, Instances.root, Launcher.root]
	for part: Callable in [_points, _before, _quick, _back, _nothing_to_do, _refused, _twin, _spoiled, _left_over, _full_disk, _killed, _web, _measure_web, _places, _gone_worlds, _measure, _measure_big]:
		if (not args.is_empty() and not part.get_method() in args) or (args.is_empty() and part == _measure_big):
			continue
		print("--- %s (%d s)" % [part.get_method(), Time.get_ticks_msec() / 1000])
		_fresh()
		part.call()
	Saves.as_web = false
	Essais.du_test(name_)
	Instances.common = real[0]
	Instances.root = real[1]
	Launcher.root = real[2]
	print("RESULT: %d session saves checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# --- Outils ---

func _set_pc() -> void:
	Instances.common = place.path_join("Godot/app_userdata/OrbMeka")
	Instances.root = Instances.common.get_base_dir().path_join(Instances.FOLDER)
	Instances.here = ""
	Launcher.root = Instances.common.path_join("launcher")
	data = Instances.root.path_join("Essai")

func _fresh() -> void:
	Saves.as_web = false
	place = ProjectSettings.globalize_path(Essais.du_test(name_))
	_set_pc()
	_write(data.path_join(Folders.INSTANCE), JSON.stringify({"nom": "Essai", "version": Copies.WorldMetadata.game_version(), "rangement": 1}))
	catalog = Tree_.new(data.path_join(Folders.LIST))
	_world("Lac")

func _world(name: String) -> void:
	item = catalog.create_world(name, "42")
	folder = catalog.world_folder(item.id)
	_play("départ", 12)

func _write(path: String, text: String) -> void:
	if not Essais.dedans(path, place):
		push_error("Hors de l'essai : " + path)
		return
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

# Ce que fait une partie : le joueur, les objets, et quelques zones.
func _play(words: String, zones := 1, first := 0) -> void:
	_write(folder.path_join("joueur.json"), JSON.stringify({"position": [1, 2, 3], "note": words}))
	_write(folder.path_join("objets.json"), JSON.stringify({"objets": words}))
	for index in range(first, first + zones):
		_write(folder.path_join("zones/zone_%d_0_0.bin" % index), "zone %d %s" % [index, words])

func _files(at: String, inside := "") -> Dictionary:
	var result := {}
	for name in DirAccess.get_files_at(at.path_join(inside)):
		result[inside.path_join(name)] = FileAccess.get_file_as_bytes(at.path_join(inside).path_join(name))
	for name in DirAccess.get_directories_at(at.path_join(inside)):
		result.merge(_files(at, inside.path_join(name)))
	return result

func _open() -> Saves:
	var saves: Saves = Saves.of(folder, item.id, func() -> Dictionary: return catalog.find_world(item.id))
	if saves != null:
		saves.point(Saves.OPENING)
	return saves

func _save(saves: Saves, words: String, kind := Saves.ASKED, zones := 1) -> Dictionary:
	_play(words, zones)
	saves.point(kind)
	saves.settle()
	return _files(folder)

func _numbers(saves: Saves) -> Array:
	return saves.saves.map(func(each: Dictionary) -> int: return int(each.numero))

func _on_disk(saves: Saves) -> Array:
	var names := Array(DirAccess.get_directories_at(saves.root)).filter(func(name: String) -> bool: return name.is_valid_int()).map(func(name: String) -> int: return name.to_int())
	names.sort()
	return names

# Tous les contenus gardés servent, et rien ne manque.
func _whole(saves: Saves) -> bool:
	var used := {}
	for each: Dictionary in saves.saves:
		for one: Array in each.fichiers.values():
			used[one[0]] = true
	var there := Array(DirAccess.get_files_at(saves.root.path_join(Saves.CONTENTS)))
	return there.size() == used.size() and there.all(func(name: String) -> bool: return used.has(name) and FileAccess.get_md5(saves.root.path_join(Saves.CONTENTS).path_join(name)) == name)

# Ce que la Poubelle a reçu : [les fichiers de chaque sauvegarde], de la plus ancienne à la plus récente.
func _in_trash() -> Array:
	var result := []
	var names := Array(DirAccess.get_directories_at(TrashBin.game_folder()))
	names.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	for name: String in names:
		for inner in DirAccess.get_directories_at(TrashBin.game_folder().path_join(name)):
			var files := _files(TrashBin.game_folder().path_join(name).path_join(inner))
			files.erase(Saves.NOTE)
			result.append(files)
	return result

func _read_list() -> void:
	catalog = Tree_.new(data.path_join(Folders.LIST))

func _worlds() -> Array:
	return Folders.scan(data).worlds.map(func(each: Dictionary) -> Array: return [each.path, each.state])

# --- Les parties ---

func _points() -> void:
	var saves := _open()
	saves.settle()
	check(_numbers(saves) == [1] and saves.saves[0].genre == Saves.OPENING and saves.saves[0].fichiers.size() == _files(folder).size() and _whole(saves), "opened: one save, every file of the world")
	check(_worlds() == [["Lac", ""]] or _worlds().size() == 1, "nothing there looks like another world: %s" % [_worlds()])
	for turn in range(1, 8):
		_save(saves, "tour %d" % turn)
	check(_numbers(saves) == [1, 4, 5, 6, 7, 8] and _on_disk(saves) == [1, 4, 5, 6, 7, 8], "the opening one and the last 5: %s, on the disk %s" % [_numbers(saves), _on_disk(saves)])
	check(_whole(saves), "each content once, nothing left over")
	# 12 zones, une seule change à chaque fois : le reste n'est pas recopié.
	check(DirAccess.get_files_at(saves.root.path_join(Saves.CONTENTS)).size() < 12 + 6 * 4 + 2, "only what changed is copied: %d files" % DirAccess.get_files_at(saves.root.path_join(Saves.CONTENTS)).size())
	# Le menu Échap et la fenêtre quittée ne chassent pas les autres.
	for turn in range(4):
		_save(saves, "passage %d" % turn, Saves.PASSING)
	check(_numbers(saves) == [1, 6, 7, 8, 11, 12] and saves.saves.back().genre == Saves.PASSING, "four times the menu in a minute: only the last two: %s" % [_numbers(saves)])
	# Un .tmp et une sauvegarde à moitié faite.
	DirAccess.make_dir_recursive_absolute(saves.root.path_join("13"))
	_write(saves.root.path_join(Saves.CONTENTS).path_join("abc.tmp"), "moitié")
	saves = _open()
	saves.settle()
	check(_numbers(saves) == [14] and _on_disk(saves) == [14] and _whole(saves), "opened again: made anew, the old ones and the drafts are gone: %s" % [_on_disk(saves)])
	check(_files(folder).keys().all(func(name: String) -> bool: return saves.saves[0].fichiers.has(name)), "every file is in it")

# Où « Quitter sans sauvegarder » revient d'office (choix de l'utilisateur) : avant le menu Échap ouvert en ce moment.
func _before() -> void:
	var saves := _open()
	saves.settle()
	saves.menu_opens()
	_step(saves, Saves.PASSING, 30.0)
	check(int(saves.before_menu().numero) == 1, "only the one this menu made: the opening")
	saves.menu_closes()
	_step(saves, Saves.AUTO, 60.0)
	saves.menu_opens()
	_step(saves, Saves.PASSING, 90.0)
	check(_numbers(saves) == [1, 2, 3, 4] and int(saves.before_menu().numero) == 3, "the last one before this menu")
	# Une autre fenêtre pendant qu'il est ouvert, le jeu qui continue derrière : une seule, quoi qu'il arrive.
	for kind: String in [Saves.PASSING, Saves.AUTO, Saves.AUTO, Saves.AUTO, Saves.AUTO, Saves.AUTO, Saves.PASSING]:
		_step(saves, kind, 90.0)
	check(_numbers(saves) == [1, 2, 3, 11] and int(saves.before_menu().numero) == 3 and saves.by_menu(saves.saves.back()), "whatever this menu saves by itself: one, never in place of those before: %s" % [_numbers(saves)])
	_step(saves, Saves.ASKED, 90.0)
	check(int(saves.before_menu().numero) == 12, "the one the player asked for in this menu")
	_step(saves, Saves.PASSING, 90.0)
	check(int(saves.before_menu().numero) == 12 and saves.saves.size() == 6, "still that one after another window")
	saves.menu_closes()
	check(int(saves.before_menu().numero) == 13, "the menu closed: simply the last one")
	# Échap, reprendre, jouer 40 s, Échap : la première est toujours là ; elle ne part qu'à la troisième.
	saves = _open()
	saves.settle()
	var first := int(saves.saves[0].numero)
	for turn in range(1, 5):
		saves.menu_opens()
		_step(saves, Saves.PASSING, 40.0 * turn)
		check(int(saves.before_menu().numero) == first + turn - 1 and saves.saves.size() == (2 if turn == 1 else 3), "menu %d, 40 s of play later: back to the one before, %s" % [turn, _numbers(saves)])
		saves.menu_closes()
	saves.menu_opens()
	_step(saves, Saves.PASSING, 400.0)
	saves.menu_closes()
	saves.menu_opens()
	_step(saves, Saves.PASSING, 800.0)
	check(_numbers(saves) == [first, first + 4, first + 5, first + 6], "far apart: all of them stay: %s" % [_numbers(saves)])
	# Rien ne change entre deux : une seule dans la Poubelle ; et rien du tout si elles sont pareilles à celle où l'on revient.
	saves = _open()
	saves.settle()
	saves.point(Saves.ASKED)
	saves.settle()
	saves.point(Saves.PASSING)
	saves.settle()
	check(saves.newer_than(saves.saves[0]).size() == 2 and saves.thrown(saves.saves[0]).is_empty() and saves.go_back(data.path_join(Folders.LIST), saves.saves[0]) and _in_trash().is_empty() and _numbers(saves).size() == 1, "saves just like it: nothing goes in the bin")
	var other := _save(saves, "autre")
	saves.point(Saves.PASSING)
	saves.settle()
	check(saves.go_back(data.path_join(Folders.LIST), saves.saves[0]) and _in_trash() == [other], "twice the same: once in the bin")

func _step(saves: Saves, kind: String, played: float) -> void:
	_play("%s %s %d" % [kind, played, checks + randi() % 100000])
	saves.point(kind, played)
	saves.settle()

# Deux changements dans la même seconde, de la même taille : l'heure du fichier ne suffit pas.
func _quick() -> void:
	var saves := _open()
	saves.settle()
	var states := []
	for turn in range(5):
		states.append(_save(saves, "vite %d" % turn))
	for index in range(5):
		var to := place.path_join("relu/%d" % index)
		check(saves.fill(saves.saves[index + 1], to) and _files(to) == states[index], "save %d made in the same second: the right contents" % index)

func _back() -> void:
	var made := Copies.make(folder, item, "à la main")
	var copies := _files(Folders.copies_root(data))
	check(not made.is_empty() and not copies.is_empty(), "a safety copy is there")
	var saves := _open()
	saves.settle()
	var opening := _files(folder)
	var first := _save(saves, "un", Saves.AUTO, 3)
	var second := _save(saves, "deux", Saves.AUTO, 14)
	var third := _save(saves, "trois")
	# Un réglage du monde changé depuis : il revient aussi.
	catalog.set_rules(item.id, {"faim": 0.5})
	check(saves.newer_than(saves.saves[1]).size() == 2, "two are newer")
	check(saves.go_back(data.path_join(Folders.LIST), saves.saves[1]), "back to the second one: " + saves.last_error)
	check(_files(folder) == first, "the world is exactly as it was then")
	check(_in_trash() == [second, third], "the two newer ones are in the bin, whole")
	check(_numbers(saves) == [1, 2] and _on_disk(saves) == [1, 2] and _whole(saves), "and no more among the saves")
	check(_files(Folders.copies_root(data)) == copies, "the safety copies did not change")
	_read_list()
	check(catalog.worlds.size() == 1 and catalog.blocked.is_empty() and catalog.find_world(item.id).get("name") == "Lac" and not catalog.find_world(item.id).has("rules"), "the list too: %s" % [catalog.find_world(item.id).get("rules")])
	check(saves.go_back(data.path_join(Folders.LIST), saves.saves[0]) and _files(folder) == opening and _in_trash().size() == 3, "then back to the opening one")
	check(_numbers(saves) == [1], "it is always there")
	# Renommé et déplacé pendant ce temps : il garde son nom et sa place.
	_save(saves, "quatre")
	catalog.rename_world(item.id, "Étang")
	folder = catalog.world_folder(item.id)
	saves.folder = folder
	check(saves.go_back(data.path_join(Folders.LIST), saves.saves[0]), "renamed since: back all the same: " + saves.last_error)
	_read_list()
	var now := _files(folder)
	now.erase("monde.json")
	opening.erase("monde.json")
	check(catalog.find_world(item.id).get("name") == "Étang" and catalog.worlds.size() == 1 and now == opening, "with the name it has now")
	# Sans aucune copie de sécurité : rien ne traîne.
	_world("Seul")
	saves = _open()
	saves.settle()
	opening = _files(folder)
	_save(saves, "x")
	check(saves.go_back(data.path_join(Folders.LIST), saves.saves[0]) and _files(folder) == opening and Copies.count(folder) == 0 and not DirAccess.dir_exists_absolute(Copies.home(folder)), "a world without a safety copy: no empty folder left behind")

func _nothing_to_do() -> void:
	var saves := _open()
	var last := _save(saves, "un")
	var times := Array(DirAccess.get_files_at(folder)).map(func(name: String) -> int: return FileAccess.get_modified_time(folder.path_join(name)))
	OS.delay_msec(1100)
	check(saves.go_back(data.path_join(Folders.LIST), saves.saves.back()) and _files(folder) == last, "back to the last one, already there")
	check(times == Array(DirAccess.get_files_at(folder)).map(func(name: String) -> int: return FileAccess.get_modified_time(folder.path_join(name))) and _in_trash().is_empty(), "nothing is written, nothing is thrown away")

# Un contenu abîmé, un monde glissé dedans, un monde parti : refusé, et rien ne change.
func _refused() -> void:
	var saves := _open()
	saves.settle()
	var last := _save(saves, "un", Saves.ASKED, 12)
	var hurt: String = saves.saves[0].fichiers["zones/zone_3_0_0.bin"][0]
	_write(saves.root.path_join(Saves.CONTENTS).path_join(hurt), "abîmé")
	check(not saves.go_back(data.path_join(Folders.LIST), saves.saves[0]) and not saves.last_error.is_empty() and _files(folder) == last, "a damaged save: refused, the world stays at its last one: " + saves.last_error)
	check(_in_trash().is_empty() and _numbers(saves) == [1, 2], "nothing was thrown away")
	_read_list()
	check(catalog.worlds.size() == 1 and catalog.blocked.is_empty(), "and the world is still whole in the list")
	_fresh()
	saves = _open()
	last = _save(saves, "un")
	_write(folder.path_join("Autre/monde.json"), FileAccess.get_file_as_string(folder.path_join("monde.json")))
	check(not saves.go_back(data.path_join(Folders.LIST), saves.saves[0]) and saves.last_error == Saves.OTHER_INSIDE and _in_trash().is_empty() and FileAccess.file_exists(folder.path_join("Autre/monde.json")), "another world inside: refused, nothing moved")
	_fresh()
	saves = _open()
	_save(saves, "un")
	var away := place.path_join("ailleurs")
	DirAccess.rename_absolute(folder, away)
	check(not saves.go_back(data.path_join(Folders.LIST), saves.saves[0]) and not DirAccess.dir_exists_absolute(folder) and _in_trash().is_empty(), "the world is gone: nothing is made again: " + saves.last_error)

# Le joueur copie, bouge ou échange le dossier du monde dans l'explorateur pendant la partie : seul celui où il joue revient en arrière, par son adresse ; ses copies
# restent pareilles, octet par octet. Parti, ou plus le même : rien ne change.
func _twin() -> void:
	for where: String in ["Archives/Lac", "Lac - Copie", "A/Lac"]:
		_fresh()
		var saves := _open()
		saves.settle()
		var opening := _files(folder)
		_save(saves, "milieu")
		var twin := data.path_join("mondes").path_join(where)
		_copy_tree(folder, twin)
		var kept := _files(twin)
		_save(saves, "fin")
		check(saves.doubt(_list(), saves.saves[0]).is_empty() and saves.go_back(_list(), saves.saves[0]), "« %s » copied meanwhile: the world goes back %s" % [where, saves.last_error])
		check(_files(folder) == opening and _files(twin) == kept and _in_trash().size() == 2, "it is as at the opening, the player's copy did not change by one byte")
		_read_list()
		check(catalog.worlds.size() == 2 and catalog.world_folder(item.id) == folder and catalog.blocked.is_empty(), "the list read again: two worlds, each its own")
	# L'original bougé : seul, ou avec une copie ailleurs.
	for copied: bool in [false, true]:
		_fresh()
		var saves := _open()
		var end := _save(saves, "un")
		var twin := data.path_join("mondes/Archives/Lac")
		if copied:
			_copy_tree(folder, twin)
		var away := data.path_join("mondes/Ailleurs/Lac")
		DirAccess.make_dir_recursive_absolute(away.get_base_dir())
		DirAccess.rename_absolute(folder, away)
		check(saves.doubt(_list(), saves.saves[0]) == Saves.NOT_MINE and not saves.go_back(_list(), saves.saves[0]), "moved%s: refused, and said: %s" % [" and copied" if copied else "", saves.last_error])
		check(_files(away) == end and (not copied or _files(twin) == end) and _in_trash().is_empty() and not DirAccess.dir_exists_absolute(folder), "nothing changed anywhere")
	# L'original bougé, une copie d'avant à sa place : ce n'est pas ce que le jeu a écrit en dernier.
	_fresh()
	var swapped := _open()
	_save(swapped, "un")
	var older := place.path_join("a-part")
	_copy_tree(folder, older)
	var last := _save(swapped, "deux")
	var gone := data.path_join("mondes/Ailleurs/Lac")
	DirAccess.make_dir_recursive_absolute(gone.get_base_dir())
	DirAccess.rename_absolute(folder, gone)
	var before := _files(older)
	DirAccess.rename_absolute(older, folder)
	check(not swapped.go_back(_list(), swapped.saves[0]) and swapped.last_error == Saves.NOT_MINE + Saves.STAYED and _files(folder) == before and _files(gone) == last and _in_trash().is_empty(), "an older copy in its place: refused, nothing changed")
	# Une copie d'après à sa place, où le joueur a encore changé quelque chose : entière à la Poubelle, puis remplacée.
	_fresh()
	swapped = _open()
	swapped.settle()
	var start := _files(folder)
	last = _save(swapped, "un")
	_copy_tree(folder, older)
	_write(older.path_join("zones/zone_50_0_0.bin"), "à lui")
	DirAccess.make_dir_recursive_absolute(gone.get_base_dir())
	DirAccess.rename_absolute(folder, gone)
	before = _files(older)
	DirAccess.rename_absolute(older, folder)
	check(swapped.go_back(_list(), swapped.saves[0]) and _files(folder) == start and _files(gone) == last, "the same copy in its place: the world goes back there, the one moved away stays: " + swapped.last_error)
	var thrown := _in_trash()
	check(thrown.size() == 2 and before in thrown and last in thrown, "what was replaced is whole in the bin, and the save too (%d)" % thrown.size())
	# Un autre monde à sa place.
	_fresh()
	swapped = _open()
	_save(swapped, "un")
	DirAccess.rename_absolute(folder, data.path_join("mondes/Autre nom"))
	_write(folder.path_join("monde.json"), JSON.stringify({"id": "99", "nom": "Lac", "graine": 1}))
	before = _files(folder)
	check(not swapped.go_back(_list(), swapped.saves[0]) and _files(folder) == before and _in_trash().is_empty(), "another world in its place: refused: " + swapped.last_error)
	# Reprendre une copie de sécurité depuis la liste : là, aucune partie ne dit lequel est lequel.
	_fresh()
	var made := Copies.make(folder, item, "à la main")
	_play("après")
	_copy_tree(folder, data.path_join("mondes/Archives/Lac"))
	var now := _files(data.path_join("mondes"))
	check(not Copies.restore(_list(), item.id, made) and Copies.last_error.contains("Archives/Lac") and _files(data.path_join("mondes")) == now, "a safety copy, two folders for one world: nothing changes: " + Copies.last_error)

func _drop(saves: Saves) -> int:
	saves.look()
	return saves.drop_spoiled()

func _list() -> String:
	return data.path_join(Folders.LIST)

func _copy_tree(from: String, to: String) -> void:
	for file: String in _files(from):
		if Essais.dedans(to.path_join(file), place):
			DirAccess.make_dir_recursive_absolute(to.path_join(file).get_base_dir())
			DirAccess.copy_absolute(from.path_join(file), to.path_join(file))

# Un courant coupé peut laisser un contenu vide sous le bon nom et à la bonne taille : refait à l'ouverture ; pendant la partie, seules ses sauvegardes s'en vont.
func _spoiled() -> void:
	var saves := _open()
	saves.settle()
	var at := func(save: Dictionary, file: String) -> String: return saves.root.path_join(Saves.CONTENTS).path_join(save.fichiers[file][0])
	for file: String in ["objets.json", "zones/zone_7_0_0.bin"]:
		_write(at.call(saves.saves[0], file), " ".repeat(int(saves.saves[0].fichiers[file][1])))
	saves = _open()
	saves.settle()
	var opening := _files(folder)
	check(not saves.failed and _whole(saves), "opened again: the damaged contents are made again")
	var first := _save(saves, "un")
	_save(saves, "deux")
	check(_drop(saves) == 0 and _numbers(saves).size() == 3, "nothing damaged: nothing goes")
	# Encore pareil dans le monde : refait.
	_write(at.call(saves.saves[2], "zones/zone_7_0_0.bin"), "abîmé")
	check(_drop(saves) == 0 and _whole(saves), "the world still has it: made again")
	# Celui-là n'est plus que dans la sauvegarde du milieu.
	var middle: Dictionary = saves.saves[1]
	_write(at.call(middle, "joueur.json"), "abîmé")
	check(_drop(saves) == 1 and not middle in saves.saves and saves.saves.size() == 2 and _whole(saves), "only the damaged save leaves the list")
	check(saves.go_back(data.path_join(Folders.LIST), saves.saves[0]) and _files(folder) == opening and _in_trash().size() == 1, "the others still work: " + saves.last_error)
	# La dernière, et le monde a changé depuis : aucune, plutôt que de perdre ce qu'il est maintenant.
	saves = _open()
	first = _save(saves, "trois")
	_write(at.call(saves.saves[1], "joueur.json"), "abîmé")
	_play("quatre")
	saves.written()
	var now := _files(folder)
	check(_drop(saves) == 2 and saves.saves.is_empty() and _files(folder) == now and now != first, "the last one damaged: none is offered, the world stays")
	check(_save(saves, "cinq") == _files(folder) and not saves.failed and saves.saves.size() == 1 and _whole(saves), "and the next one is made as usual")

# Une copie qui rate rend ce qu'elle a pris, et ne commence pas quand le disque est presque plein : la place est pour le monde.
func _left_over() -> void:
	var saves := _open()
	saves.settle()
	var contents: String = saves.root.path_join(Saves.CONTENTS)
	var before := _files(contents)
	var kept := Saves.spare
	_play("un", 12)
	# Assez de place pour une partie seulement des fichiers.
	Saves.spare = DirAccess.open(contents).get_space_left() - 40 * 1048576
	_write(folder.path_join("zones/zone_99_0_0.bin"), "x".repeat(60 * 1048576))
	var start := Time.get_ticks_msec()
	saves.point(Saves.AUTO)
	saves.settle()
	check(saves.failed and _files(contents) == before and _numbers(saves) == [1] and _on_disk(saves) == [1], "almost full: given up, and nothing it had copied stays")
	check(Time.get_ticks_msec() - start < 1500, "at once: waiting would change nothing (%d ms)" % (Time.get_ticks_msec() - start))
	Saves.spare = DirAccess.open(contents).get_space_left() + 1048576 * 1024
	saves = _open()
	saves.settle()
	check(saves.failed and saves.saves.is_empty() and _files(contents) == before, "at the opening too: the ones before stay")
	Saves.spare = kept
	saves.again()
	saves.settle()
	check(not saves.failed and _whole(saves), "room again: made")
	# Le retour, raté : ce qui était préparé s'en va aussi.
	_save(saves, "deux")
	var there := _files(saves.root)
	_write(TrashBin.game_folder(), "plein")
	check(not saves.go_back(data.path_join(Folders.LIST), saves.saves[0]) and _files(saves.root) == there, "a return that fails leaves nothing behind: " + saves.last_error)
	DirAccess.remove_absolute(TrashBin.game_folder())

# Plus de place : imité par ce qui rend la même erreur au jeu, un fichier à la place du dossier où il écrit.
func _full_disk() -> void:
	# Pendant une sauvegarde de la partie : le monde, lui, est déjà enregistré.
	var saves := _open()
	saves.settle()
	var opening := _files(folder)
	var contents: String = saves.root.path_join(Saves.CONTENTS)
	DirAccess.rename_absolute(contents, contents + "-parti")
	_write(contents, "plein")
	var now := _save(saves, "un")
	check(saves.failed and _numbers(saves) == [1] and _files(folder) == now, "no room for a save of the game: the world is whole, the saves before are kept")
	DirAccess.remove_absolute(contents)
	DirAccess.rename_absolute(contents + "-parti", contents)
	saves.point(Saves.PASSING)
	saves.settle()
	check(not saves.failed and _numbers(saves) == [1, 2] and _whole(saves), "room again: made")
	var second := _save(saves, "deux")
	# Pendant le retour, en préparant à côté.
	_write(saves.root.path_join(Saves.READY), "plein")
	check(not saves.go_back(data.path_join(Folders.LIST), saves.saves[0]) and saves.last_error == Saves.NOT_BACK and _files(folder) == second and _in_trash().is_empty() and _numbers(saves) == [1, 2, 3], "no room to prepare: nothing changed: " + saves.last_error)
	DirAccess.remove_absolute(saves.root.path_join(Saves.READY))
	# La Poubelle ne peut rien recevoir.
	_write(TrashBin.game_folder(), "plein")
	check(not saves.go_back(data.path_join(Folders.LIST), saves.saves[0]) and not saves.last_error.is_empty() and _files(folder) == second and _numbers(saves) == [1, 2, 3], "no room in the bin: nothing changed: " + saves.last_error)
	DirAccess.remove_absolute(TrashBin.game_folder())
	# Le dossier du monde ne peut pas s'échanger.
	_write(Copies.home(folder).get_base_dir(), "plein")
	var done: bool = saves.go_back(data.path_join(Folders.LIST), saves.saves[0])
	check(_files(folder) == (opening if done else second), "the folders cannot be swapped: whole, as before or as after (%s): %s" % [done, saves.last_error])
	_read_list()
	check(catalog.worlds.size() == 1 and catalog.blocked.is_empty(), "and the world is in the list")

# --- Arrêté net ---

# Le deuxième programme : il revient en arrière dès le signal, et sera tué en route.
func _be_killed(home: String, id: String) -> void:
	place = home
	_set_pc()
	catalog = Tree_.new(data.path_join(Folders.LIST))
	item = catalog.find_world(id)
	folder = catalog.world_folder(id)
	var saves: Saves = Saves.of(folder, id, func() -> Dictionary: return item)
	saves.written()
	saves.saves = [saves._read_note(1), saves._read_note(2), saves._read_note(3)]
	saves._next = 4
	_write(place.path_join("pret"), "")
	_wait_for("go")
	saves.start_back(data.path_join(Folders.LIST), saves.saves[0])
	while not saves.back_ready():
		OS.delay_msec(1)
	# Tout est prêt à côté ; le reste ne fait que changer des noms.
	_write(place.path_join("noms"), "")
	_wait_for("suite")
	saves.end_back()
	_write(place.path_join("fini"), "")
	quit()

func _killed() -> void:
	var before := 0
	var after := 0
	var cut := 0
	# Mesuré une fois sans l'arrêter ; arrêté une fois pendant la préparation, puis de plus en plus tard dans les changements de nom.
	var whole := 0
	for turn in range(-1, 8):
		_fresh()
		var saves := _open()
		saves.settle()
		_play("ouverture", 30)
		saves = _open()
		saves.settle()
		# Numéros 1 à 3 dans un dossier neuf.
		Store.delete_folder(saves.root)
		saves = _open()
		saves.settle()
		var opening := _files(folder)
		var middle := _save(saves, "milieu", Saves.AUTO, 30)
		var last := _save(saves, "fin", Saves.ASKED, 30)
		var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", "res://tests/quitter_sans_test.gd", "--", GO_BACK, place, item.id])
		_wait_for("pret")
		_write(place.path_join("go"), "")
		var wait := 0
		if turn < 0:
			OS.delay_msec(60)
		else:
			_wait_for("noms")
			_write(place.path_join("suite"), "")
			var start := Time.get_ticks_msec()
			if turn == 0:
				_wait_for("fini")
				whole = Time.get_ticks_msec() - start
			else:
				wait = int(whole * (turn - 1) / 6.0)
				OS.delay_msec(wait)
		cut += int(not FileAccess.file_exists(place.path_join("fini")))
		OS.kill(pid)
		OS.delay_msec(150)
		# Le jeu suivant lit la liste : la reprise se finit ou s'annule.
		_read_list()
		var now := _files(folder)
		var trash := _in_trash()
		var ok: bool = now == opening or now == last
		before += int(now == last)
		after += int(now == opening)
		check(ok and catalog.worlds.size() == 1 and catalog.blocked.is_empty(), "%s: the world is whole, as before or as after" % ("stopped while everything is prepared beside it" if turn < 0 else ("not stopped (%d ms)" % whole if turn == 0 else "stopped after %d ms of %d" % [wait, whole])))
		check(now == last or (trash.size() == 2 and trash[0] == middle and trash[1] == last), "and what it leaves behind is either still in it, or whole in the bin (%d there)" % trash.size())
		# Ouvert de nouveau : tout repart à neuf.
		saves = _open()
		saves.settle()
		check(_numbers(saves).size() == 1 and _whole(saves) and _on_disk(saves).size() == 1, "opened again: clean")
	check(cut >= 3 and before > 0 and after > 0, "(%d stopped on the way, %d as before, %d as after)" % [cut, before, after])

func _wait_for(name: String) -> void:
	var start := Time.get_ticks_msec()
	while not FileAccess.file_exists(place.path_join(name)) and Time.get_ticks_msec() - start < 30000:
		OS.delay_msec(2)

# --- Le Web, le dossier OrbMeka ---

func _web() -> void:
	# La liste du jeu principal : pas de vrais dossiers.
	catalog = Catalog.new(place.path_join("web/worlds.json"))
	_world("Île")
	check(Saves.of(folder, item.id, func() -> Dictionary: return item) == null, "the old organisation on a PC: no saves of the game there")
	Saves.as_web = true
	var saves := _open()
	check(saves != null and saves.busy(), "on the Web: little by little")
	var turns := 0
	while saves.busy() and turns < 10000:
		saves.pump(1)
		turns += 1
	check(turns > 5 and _numbers(saves) == [1], "one bit at each frame (%d)" % turns)
	var opening := _files(folder)
	_save(saves, "un")
	# Chaque changement s'enregistre, sans être une sauvegarde.
	_play("entre deux")
	saves.written()
	catalog.set_rules(item.id, {"faim": 0.5})
	check(not TrashBin.takes(saves.data), "no bin there")
	check(saves.go_back(catalog.storage_path, saves.saves[0]) and _files(folder) == opening, "back to the opening one")
	catalog = Catalog.new(catalog.storage_path)
	check(catalog.worlds.size() == 1 and not catalog.worlds[0].has("rules") and catalog.worlds[0].name == "Île" and _numbers(saves) == [1], "its line too, and the newer one is gone for good")

# Comme sur le Web, mais sur le disque de ce PC : le vrai navigateur (tout en mémoire) ne se mesure pas ici.
func _measure_web() -> void:
	for zones: int in [70, 400]:
		_fresh()
		catalog = Catalog.new(place.path_join("web/worlds.json"))
		_world("Île")
		_play("un", zones)
		Saves.as_web = true
		var saves := _open()
		saves.settle()
		_play("deux", 3)
		saves.point(Saves.AUTO)
		var images := 0
		var longest := 0
		while saves.busy():
			var at := Time.get_ticks_usec()
			saves.pump(2000)
			longest = maxi(longest, Time.get_ticks_usec() - at)
			images += 1
		var start := Time.get_ticks_usec()
		var back: bool = saves.go_back(catalog.storage_path, saves.saves[0])
		print("MESURE : façon Web, %d zones : une sauvegarde en %d images, au plus %.1f ms dans une image ; retour %d ms" % [zones, images, longest / 1000.0, (Time.get_ticks_usec() - start) / 1000])
		check(back, "%d zones, as on the Web: back" % zones)

func _places() -> void:
	check(Saves.of("", item.id, Callable()) == null and Saves.of(folder, "../dehors", Callable()) == null, "no folder, or no real name: none")
	var saves := _open()
	saves.settle()
	# Le monde bouge pendant la partie (explorateur) : world.gd donne sa nouvelle adresse.
	DirAccess.make_dir_recursive_absolute(data.path_join("mondes/Souvenirs"))
	DirAccess.rename_absolute(folder, data.path_join("mondes/Souvenirs/Lac"))
	folder = data.path_join("mondes/Souvenirs/Lac")
	saves.folder = folder
	var opening := _files(folder)
	_save(saves, "un")
	check(saves.go_back(data.path_join(Folders.LIST), saves.saves[0]) and _files(folder) == opening, "moved during the game: back where it is now")
	# Un raccourci ou une copie posée dedans, un .tmp : pas dans la sauvegarde.
	_write(folder.path_join("zones/zone_5_0_0.bin.tmp"), "moitié")
	_write(folder.path_join("copies/2026/monde.json"), "{}")
	check(not Saves.files_of(folder).any(func(name: String) -> bool: return name.ends_with(".tmp") or name.begins_with("copies")), "neither its old copies nor a half-written file")

func _gone_worlds() -> void:
	var kept := _open()
	kept.settle()
	var id: String = item.id
	_world("Parti")
	var gone := _open()
	gone.settle()
	Saves.sweep(data, [id, item.id])
	check(DirAccess.dir_exists_absolute(kept.root) and DirAccess.dir_exists_absolute(gone.root), "both worlds are there: nothing goes")
	Saves.sweep(data, [id])
	check(DirAccess.dir_exists_absolute(kept.root) and not DirAccess.dir_exists_absolute(gone.root), "a world that left: its saves go too")
	Saves.sweep(data, [])
	check(not DirAccess.dir_exists_absolute(data.path_join(Saves.FOLDER)) and DirAccess.dir_exists_absolute(folder), "none left: neither is the folder; the worlds stay")

# Petit monde, puis gros : le temps d'une sauvegarde (dans son fil), ce que la partie attend, la place, le retour.
func _measure() -> void:
	_measure_these([70, 400])

# Seulement demandé : environ une minute.
func _measure_big() -> void:
	_measure_these([2000])

func _measure_these(sizes: Array) -> void:
	for zones: int in sizes:
		_fresh()
		var bytes := PackedByteArray()
		bytes.resize(1000)
		for index in range(zones):
			bytes.encode_s64(0, index)
			var path := folder.path_join("zones/zone_%d_%d_0.bin" % [index % 90, index / 90])
			DirAccess.make_dir_recursive_absolute(path.get_base_dir())
			var file := FileAccess.open(path, FileAccess.WRITE)
			file.store_buffer(bytes)
			file.close()
		OS.delay_msec(2100)
		var at := Time.get_ticks_usec()
		var saves := _open()
		var start := Time.get_ticks_usec() - at
		saves.settle()
		var opening := Time.get_ticks_usec() - at
		_play("un")
		at = Time.get_ticks_usec()
		saves.point(Saves.AUTO)
		var started := Time.get_ticks_usec() - at
		saves.settle()
		var next := Time.get_ticks_usec() - at
		for turn in range(4):
			_save(saves, "tour %d" % turn)
		var size := Store.folder_size(saves.root)
		at = Time.get_ticks_usec()
		var good: bool = _drop(saves) == 0
		print("MESURE : %d zones : tous les contenus relus en %.1f ms" % [zones, (Time.get_ticks_usec() - at) / 1000.0])
		check(good, "%d zones: nothing damaged" % zones)
		at = Time.get_ticks_usec()
		var same: bool = saves.go_back(data.path_join(Folders.LIST), saves.saves.back())
		var stay := Time.get_ticks_usec() - at
		at = Time.get_ticks_usec()
		var back: bool = saves.start_back(data.path_join(Folders.LIST), saves.saves[0])
		var asked := Time.get_ticks_usec() - at
		while not saves.back_ready():
			OS.delay_msec(1)
		var ready := Time.get_ticks_usec() - at
		back = saves.end_back() and back
		var gone := Time.get_ticks_usec() - at
		print("MESURE : %d zones (%s) : ouverture %d ms (partie arrêtée %.1f ms), suivante %d ms (%.1f ms), 6 sauvegardes %s, quitter sans rien enlever %d ms, 5 enlevées %d ms, dont le menu arrêté %.1f + %d ms" % [zones, Store.size_text(Store.folder_size(folder)), opening / 1000, start / 1000.0, next / 1000, started / 1000.0, Store.size_text(size), stay / 1000, gone / 1000, asked / 1000.0, (gone - ready) / 1000])
		check(same and back, "%d zones: back" % zones)
