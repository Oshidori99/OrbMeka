extends "res://tests/dossiers_mondes_test.gd"
# La suite de dossiers_mondes_test.gd (0.1.3.4, #441), à part pour rester courte : fichiers abîmés, copies de sécurité, reprises et déplacements coupés au milieu.

func _parts() -> Array:
	return [_damaged, _wrong_types, _lists_damaged, _notes_damaged, _copies, _copies_of_removed, _copies_same_place, _cut_restore, _cut_lost_note, _cut_moved, _cut_namesake, _cut_wrong_place, _cut_revive, _copies_inside, _copies_left, _locked, _cut_moves,
		_left_beside, _held_while_read, _held_by_another, _refused_name_opened]

# --- 0.1.3.6 : une vraie partie, dont un fichier n'est plus que son .tmp, ou est tenu par un autre programme ---

const SPOT := Vector3i(1, 2, 3)

# Le monde ouvert comme par le jeu, sans fenêtre.
func _game(tree: Tree_, id: String) -> Node3D:
	var item := tree.find_world(id)
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	world.generation_options = item.generation.duplicate(true)
	world.terrain_seed = item.seed
	world.save_folder = tree.world_folder(id)
	root.add_child(world)
	world.set_process(false)
	return world

func _close(world: Node3D) -> void:
	root.remove_child(world)
	world.free()

# Un monde où l'on a joué : tous ses fichiers sont là.
func _real_world(tree: Tree_) -> String:
	var item: Dictionary = tree.create_world("Partie", "42", Tree_.MODE_DEFAULT, false, Generation.defaults())
	var world := _game(tree, item.id)
	world.player.global_position = Vector3(12.0, 40.0, 3.0)
	world.mined_rocks["essai"] = true
	world.objects_dirty = true
	world.flowing.lake_levels["essai"] = 1.5
	world.flowing.dirty = true
	world.animals.dirty = true
	check(world.save_now(), "a real game, saved")
	_close(world)
	Zones.write_zone(tree.world_folder(item.id).path_join(Zones.zone_file(Vector3i.ZERO)), Zones.zone_data(Vector3i.ZERO, [[SPOT.x, SPOT.y, SPOT.z, 1]], [], [[4, 4, 4, 500]]))
	return item.id

# Ce que la partie ouverte a relu : la place du joueur, un rocher miné, un bloc posé, l'eau, le temps de jeu noté.
func _told(world: Node3D) -> Array:
	return [snappedf(world.player.global_position.x, 0.1), world.mined_rocks.has("essai"), world.blocks.has(SPOT), world.flowing.lake_levels.get("essai", 0.0), world.world_stats.has("version_monde") and int(world.world_stats.ouvertures) > 1]

const ALL_TOLD := [12.0, true, true, 1.5, true]

func _left_beside() -> void:
	var tree := _open()
	var id := _real_world(tree)
	var folder := tree.world_folder(id)
	var whole := _files(folder)
	check(["joueur.json", "objets.json", "statistiques.json", "animaux.bin", "eau/lacs.json", "eau/cases.json", "zones/zone_0_0_0.bin"].all(func(name: String) -> bool: return whole.has(name)), "every kind of file is there: %s" % [whole.keys()])
	for name: String in whole:
		if name != Store.BASE_FILE:
			DirAccess.rename_absolute(folder.path_join(name), folder.path_join(name + ".tmp"))
	# Une première écriture coupée : jamais prise pour bonne.
	var cut: PackedByteArray = whole["zones/zone_0_0_0.bin"]
	var file := FileAccess.open(folder.path_join("zones/zone_9_0_0.bin.tmp"), FileAccess.WRITE)
	file.store_buffer(cut.slice(0, cut.size() - 6))
	file.close()
	var beside := _files(folder)
	var twin := _files(tree.world_folder(tree.duplicate_world(id).get("id", "")))
	check(["joueur.json", "objets.json", "animaux.bin", "eau/lacs.json", "eau/cases.json", "zones/zone_0_0_0.bin"].all(func(name: String) -> bool: return twin.get(name) == whole[name]) and not twin.keys().any(func(name: String) -> bool: return name.contains("zone_9")), "only its .tmp is left: copied under its real name (%s)" % [twin.keys()])
	check(_files(folder) == beside, "the original does not move when it is copied")
	var world := _game(tree, id)
	check(_told(world) == ALL_TOLD, "opened: everything is still there: %s" % [_told(world)])
	check(world.save_now(), "and saved")
	_close(world)
	var after := _files(folder)
	check(after.get("animaux.bin") == whole["animaux.bin"] and whole.keys().all(func(name: String) -> bool: return after.has(name) and not after.has(name + ".tmp")) and after.has("zones/zone_9_0_0.bin.tmp"), "each file has its name again, the cut one is left alone")

# Un autre programme ouvre ce fichier sans le partager, pendant ce temps (en millisecondes).
func _hold(path: String, during: int, share := "None") -> int:
	var sign := ProjectSettings.globalize_path(place.path_join("tenu.txt"))
	DirAccess.remove_absolute(sign)
	var pid := OS.create_process("powershell.exe", ["-NoProfile", "-Command", "$file = [IO.File]::Open('%s', 'Open', 'Read', '%s'); Set-Content -LiteralPath '%s' 'oui'; Start-Sleep -Milliseconds %d" % [ProjectSettings.globalize_path(path).replace("/", "\\"), share, sign.replace("/", "\\"), during]])
	var start := Time.get_ticks_msec()
	while not FileAccess.file_exists(sign) and Time.get_ticks_msec() - start < 20000:
		OS.delay_msec(10)
	return pid

# OrbMeka Bureau 0.3 : les fichiers des mondes, tenus pendant la lecture de « Mes mondes » par un programme qui les laisse remplacer (un antivirus).
func _held_while_read() -> void:
	if not OS.has_feature("windows"):
		return
	var tree := _open()
	var id := _world(tree, "Tenu")
	var other := _world(tree, "Voisin")
	var lost := _world(tree, "Parti")
	Store.delete_folder(tree.world_folder(lost))
	marks.erase(lost)
	var base := tree.world_folder(id).path_join(Store.BASE_FILE)
	_edit(base, func(content: Dictionary) -> void: content.nouveau = {"b": 3})
	tree = _open()
	check(_blocked(tree, "lost").size() == 1, "a line without a folder is shown")
	var said := _text(base)
	var list := _text(index_path)
	var pid := _hold(base, 30000, "Delete")
	tree = _open()
	check(_blocked(tree, "damaged").size() == 1 and _blocked(tree, "damaged")[0].id == id and not tree.find_world(other).is_empty() and tree.load_notice.contains("« Tenu »"), "monde.json held: shown, and it is said: " + tree.load_notice)
	tree.set_rules(other, {"faim": 0.5})
	_let_go(pid)
	check(_text(base) == said and _names_beside(base).is_empty(), "it is neither set aside nor made again")
	check(_json(index_path).worlds.any(func(line: Dictionary) -> bool: return line.id == id), "its line stays in the list")
	tree = _open()
	check(tree.find_world(id).get("name") == "Tenu" and tree.blocked.size() == 1 and _json(base).get("nouveau") == {"b": 3.0}, "free again: back, with what a newer version said")
	list = _text(index_path)
	pid = _hold(index_path, 30000, "Delete")
	tree = _open()
	check(not tree.rename_world(other, "Voisine"), "the list held: nothing changes")
	_let_go(pid)
	check(_text(index_path) == list and _names_beside(index_path).is_empty(), "nor is the list")
	tree.rename_world(other, "Voisine")
	check(tree.rename_world(other, "Voisine") and _json(index_path).worlds.any(func(line: Dictionary) -> bool: return line.id == lost), "free again: written, the line without a folder is still there")
	_look(_open(), "held, then free")
	# La liste des noms, encore avec de vraies lignes : la seule à les connaître.
	var names := data.path_join(Folders.NAMES)
	_write(names, JSON.stringify({"version": 1, "worlds": [{"id": "5", "name": "Ancien"}]}))
	pid = _hold(names, 30000, "Delete")
	check(not Folders.write_names(data, ["Souvenirs/Été"]), "the list of the older versions held: not written over")
	_let_go(pid)
	check(_json(names).worlds.size() == 1 and _json(names).worlds[0] is Dictionary, "its lines are still there")
	_remove(names)
	# Un nombre d'une version plus récente garde tous ses chiffres.
	Folders.write(data.path_join("essai.json"), {"part": 0.12345678901234567})
	check(_json(data.path_join("essai.json")).part == 0.12345678901234567, "a number keeps all its digits")
	_remove(data.path_join("essai.json"))

func _names_beside(path: String) -> Array:
	return Array(DirAccess.get_files_at(path.get_base_dir())).filter(func(name: String) -> bool: return name.begins_with(path.get_file() + ".illisible"))

func _let_go(pid: int) -> void:
	OS.kill(pid)
	OS.delay_msec(300)

func _held_by_another() -> void:
	if not OS.has_feature("windows"):
		return
	var tree := _open()
	var id := _real_world(tree)
	var folder := tree.world_folder(id)
	var whole := _files(folder)
	var zone := Zones.zone_file(Vector3i.ZERO)
	for name: String in [Store.PLAYER_FILE, zone]:
		var pid := _hold(folder.path_join(name), 30000)
		var world := _game(tree, id)
		_let_go(pid)
		world.save_now()
		check(world.get("held_file") != null and name.ends_with(world.held_file) and not world.held_file.is_empty(), "%s is held by another program: said, and this world is not open" % name)
		_close(world)
		check(_files(folder) == whole, "and nothing at all is written over it, even once it is free")
	# Tenu un instant : on insiste, et le monde s'ouvre.
	_hold(folder.path_join(Store.PLAYER_FILE), 800)
	var opened := _game(tree, id)
	check(_told(opened) == ALL_TOLD, "held for a moment only: opened, everything read: %s" % [_told(opened)])
	# Pendant la partie, une zone déjà quittée, à récrire pendant qu'elle est tenue : elle attend, avec ses blocs.
	opened.unload_zone(Vector3i.ZERO)
	# Relâchée entre sa lecture et son écriture (250 ms), elle perdait ses blocs.
	for during: int in [1000, 250, 300]:
		opened.terrain_dirty[Vector3i.ZERO] = true
		_hold(folder.path_join(zone), during)
		var saved: bool = opened._save_zone(Vector3i.ZERO)
		OS.delay_msec(during + 200)
		check(saved or (opened.terrain_dirty.has(Vector3i.ZERO) and opened._save_zone(Vector3i.ZERO)), "a zone held during the game is saved, or waits for the next time (%d ms)" % during)
		check(Zones.read_zone(folder.path_join(zone)).get("data", {}).get("poses", []) == [[SPOT.x, SPOT.y, SPOT.z, 1]], "and keeps its blocks")
	_close(opened)
	# Par les menus : le joueur revient à ses mondes, c'est dit, et ni ce monde ni la liste ne changent.
	tree = _open()
	whole = _files(folder)
	var list := _text(index_path)
	var app := _menus(tree)
	var other := _hold(folder.path_join(Store.OBJECTS_FILE), 30000)
	_play_from(app, id)
	_let_go(other)
	check(app.page == "worlds" and not is_instance_valid(app.active_world) and app.loading_id.is_empty() and not app.loading_opening and app.list_message.text.contains("Un autre programme (antivirus, sauvegarde…) utilise « Partie »"), "back to the worlds, and it is said: %s, %s" % [app.page, app.list_message.text])
	check(_files(folder) == whole and _text(index_path) == list, "nothing is written, in this world or in the list")
	app.open_world(id)
	check(is_instance_valid(app.active_world) and _told(app.active_world) == ALL_TOLD, "free again: it opens, whole")
	root.remove_child(app)
	app.free()

# Les vrais menus, avec les mondes de cet essai.
func _menus(tree: Tree_) -> Node:
	var app: Node = load("res://scenes/main.tscn").instantiate()
	app.settings = load("res://scripts/menus/user_settings.gd").new(place.path_join("reglages.json"))
	app.catalog = tree
	root.add_child(app)
	current_scene = app
	app._world_asked = true
	return app

# « Jouer », jusqu'à la partie ouverte, ou au retour à la liste.
func _play_from(app: Node, id: String) -> void:
	app.open_world_loading(id)
	var start := Time.get_ticks_msec()
	while app.page == "loading" and not is_instance_valid(app.active_world) and Time.get_ticks_msec() - start < 30000:
		app._process_loading()

# Ouvert par les menus, un monde dont le dossier s'appelle encore « nul.1_ » : ce dossier prend un bon nom, le monde garde le sien, et rien ne manque.
func _refused_name_opened() -> void:
	var tree := _open()
	var id := _real_world(tree)
	_named_before(tree.world_folder(id), "nul.1", index_path)
	tree = _open()
	var app := _menus(tree)
	_play_from(app, id)
	var world: Node3D = app.active_world
	check(is_instance_valid(world) and _told(world) == [12.0, true, true, 0.0, true] and world.save_folder == tree.world_folder(id) and world.save_folder.get_file() == "_nul.1" and tree.find_world(id).name == "nul.1",
		"opened from the menus, whole, in « _nul.1 »: %s, %s, %s" % [app.page, app.list_message.text, tree.world_folder(id)])
	if is_instance_valid(world):
		world.flowing.lake_levels["essai"] = 1.5
		world.flowing.dirty = true
		check(world.save_now(), "and saved")
	root.remove_child(app)
	app.free()
	var again := _game(_open(), id)
	check(_told(again) == ALL_TOLD and _open().world_folder(id).get_file() == "_nul.1", "opened again: everything is there, the water too")
	_close(again)
