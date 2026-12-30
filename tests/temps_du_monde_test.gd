extends SceneTree
# 0.1.4 (#456) : l'heure et le jour gardés avec le monde (temps.json), dans une instance seulement. La 0.1.3.11 et la 0.1.4 l'une après l'autre plusieurs fois,
# un arrêt entre les deux fichiers, un fichier abîmé, absent ou tenu : jamais une heure perdue ni inventée. L'ancienne version est imitée par ce qu'elle fait à
# joueur.json : elle le récrit en entier, sans la marque qu'elle ne connaît pas.
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const Store = preload("res://scripts/world/world_store.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Tree_ = preload("res://scripts/world/world_tree.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Copies = preload("res://scripts/world/world_copies.gd")
const TimeFile = preload("res://scripts/world/world_time_file.gd")
# Le moins qu'un joueur.json puisse dire (world_store.gd : valid_player).
const PLAYER := {"format": 1, "position": [0, 2, 0], "regard_horizontal": 0.0, "regard_vertical": 0.0}
var place := ""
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
	for part: Callable in [_new_world, _back_and_forth, _cut, _broken, _held, _frozen, _elsewhere, _in_the_game]:
		print("--- ", part.get_method(), " (%d s)" % (Time.get_ticks_msec() / 1000))
		place = Essais.du_test("temps-du-monde")
		await part.call()
	Essais.du_test("temps-du-monde")
	print("RESULT: %d world time checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# --- Outils ---

func _write(path: String, text: String) -> void:
	if not Essais.dedans(path, place):
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

func _read(folder: String, name: String) -> Dictionary:
	return Folders.read(folder.path_join(name))

# Un monde dans une instance.
func _world(name := "Lac") -> Dictionary:
	_write(place.path_join(Folders.INSTANCE), JSON.stringify({"nom": "Essai", "version": "0.1.4", "rangement": 1}))
	var tree := Tree_.new(place.path_join(Folders.LIST))
	var item: Dictionary = tree.create_world(name, "42", Catalog.MODE_DEFAULT, false, Generation.defaults())
	return {"item": item, "folder": tree.world_folder(item.id)}

# La 0.1.4 ouvre ce monde. copied : sa copie de sécurité a été faite (app.gd).
func _open(folder: String, copied := true) -> Node3D:
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	world.generation_options = Generation.defaults()
	world.terrain_seed = 42
	world.save_folder = folder
	world.time_copied = copied
	root.add_child(world)
	world.set_process(false)
	return world

func _close(world: Node3D) -> void:
	root.remove_child(world)
	world.free()

# Ce qu'un monde lit à l'ouverture (world.gd : _read_time), sans l'ouvrir : 2 s par monde.
func _time(folder: String) -> Dictionary:
	Store.put_back(folder)
	return TimeFile.read(folder, Store.read_json(folder.path_join(Store.PLAYER_FILE), Store.valid_player).get("data", {}))

# [jour, heure] que la 0.1.4 lit ; whole : en ouvrant vraiment le monde.
func _told(folder: String, whole := false) -> Array:
	if not whole:
		var time: Dictionary = _time(folder).time
		return [int(time.get("jour", 0)), float(time.get("heure", -1.0))]
	var world := _open(folder)
	var told := [world.day_count, world.day_time]
	_close(world)
	return told

# Une partie avec la 0.1.4 : elle s'arrête à ce moment-là ; whole : dans le vrai monde, sinon ce que son enregistrement écrit.
func _play(folder: String, day: int, minutes: float, copied := true, whole := false) -> void:
	if whole:
		var world := _open(folder, copied)
		world.day_count = day
		world.day_time = minutes
		world.normal_time = world.origin_time()
		world.normal_day = world.origin_day()
		check(world.save_now(), "0.1.4: saved, day %d at %s" % [day, minutes])
		_close(world)
		return
	var player := _read(folder, Store.PLAYER_FILE)
	player.merge(PLAYER)
	player.erase(TimeFile.MARK)
	player.merge({"heure": minutes, "jour": day, "heure_normale": minutes, "jour_normal": day}, true)
	check(TimeFile.save(folder, player, copied or not TimeFile.first_time(folder)), "0.1.4: written, day %d at %s" % [day, minutes])

# Une partie avec la 0.1.3.11 : elle ne lit que joueur.json, et le récrit sans ce qu'elle ne connaît pas. Rend ce qu'elle a lu.
func _old_play(folder: String, day: int, minutes: float) -> Array:
	var player := _read(folder, Store.PLAYER_FILE)
	var told := [int(player.get("jour", 0)), float(player.get("heure", -1.0))]
	player.erase(TimeFile.MARK)
	player.merge(PLAYER)
	player.merge({"heure": minutes, "jour": day, "heure_normale": minutes, "jour_normal": day, "premier_jour_long": false, "jour_fige": false, "temps_decale": 0, "heure_figee": false}, true)
	_write(folder.path_join(Store.PLAYER_FILE), JSON.stringify(player))
	return told

# --- Les parties ---

func _new_world() -> void:
	var folder: String = _world().folder
	check(not TimeFile.first_time(folder), "a new world: nothing to copy first")
	var world := _open(folder, false)
	check(world.long_first_day and world.day_count == 0 and world.day_time == world.DayNight.START and world.time_apart, "it starts on its long first day")
	check(not FileAccess.file_exists(folder.path_join(TimeFile.FILE)), "nothing is written by reading")
	world.day_time = 700.0
	check(world.save_now(), "saved")
	_close(world)
	var time := _read(folder, TimeFile.FILE)
	var player := _read(folder, Store.PLAYER_FILE)
	check(time.heure == 700.0 and time.jour == 0.0 and time.premier_jour_long == true and int(time.format) == TimeFile.FORMAT, "temps.json holds the time of the world: %s" % [time])
	check(not ["position", "inventaire", "reperes", "brioche", "orbes_depart"].any(func(key: String) -> bool: return time.has(key)) and player.has("reperes") and player.has("brioche") and player.has("orbes_depart"), "what belongs to the player stays in joueur.json")
	check(player[TimeFile.MARK] == true and TimeFile.part_of(player) == TimeFile.part_of(time), "joueur.json keeps the same time, for an older game")
	check(_told(folder, true) == [0, 700.0], "opened again: the same time")

# La 0.1.3.11 et la 0.1.4, l'une après l'autre : toujours l'heure du dernier qui a joué.
func _back_and_forth() -> void:
	var folder: String = _world().folder
	_old_play(folder, 2, 600.0)
	check(TimeFile.first_time(folder), "a world of an older game: to be copied before its time goes apart")
	check(_told(folder) == [2, 600.0], "its time is read where it was")
	for turn in range(5):
		var day := 10 * (turn + 1)
		# Le premier tour dans le vrai monde.
		_play(folder, day, 300.5, true, turn < 1)
		check(int(_read(folder, TimeFile.FILE).jour) == day, "turn %d: temps.json follows" % turn)
		check(_told(folder) == [day, 300.5], "turn %d: read again by the 0.1.4" % turn)
		check(_old_play(folder, day + 3, 900.0 + turn) == [day, 300.5], "turn %d: the 0.1.3.11 goes on from there" % turn)
		check(int(_read(folder, TimeFile.FILE).jour) == day, "turn %d: it does not touch temps.json, now behind" % turn)
		check(_told(folder, turn < 1) == [day + 3, 900.0 + turn], "turn %d: back in the 0.1.4, the time played over there counts" % turn)
	# Ouvert et refermé sans rien changer, plusieurs fois.
	var world := _open(folder)
	check(world.save_now(), "opened and saved")
	_close(world)
	check(_told(folder) == [53, 904.0], "opened and saved without playing: nothing slips")
	# Pas de copie possible (disque plein) : tout reste comme avant.
	folder = _world("Colline").folder
	_old_play(folder, 4, 500.0)
	_play(folder, 5, 510.0, false, true)
	check(not FileAccess.file_exists(folder.path_join(TimeFile.FILE)) and not _read(folder, Store.PLAYER_FILE).has(TimeFile.MARK), "no safety copy: the time stays in joueur.json only")
	check(_told(folder) == [5, 510.0], "and it is read there")

# Arrêté entre temps.json et joueur.json, à chaque endroit.
func _cut() -> void:
	var folder: String = _world().folder
	var time := folder.path_join(TimeFile.FILE)
	var player := folder.path_join(Store.PLAYER_FILE)
	_old_play(folder, 6, 400.0)
	var old := FileAccess.get_file_as_string(player)
	_play(folder, 7, 100.0)
	var first := FileAccess.get_file_as_string(player)
	# Première fois : temps.json est écrit, joueur.json est encore celui de l'ancienne version.
	_write(player, old)
	check(_told(folder) == [6, 400.0], "cut the first time: the time saved by the older game, with its player")
	_write(player, first)
	# Ensuite : temps.json a une sauvegarde d'avance.
	_play(folder, 8, 200.0)
	_write(player, first)
	check(_told(folder) == [8, 200.0], "cut later: the last time written, never an older one")
	# Coupé pendant l'écriture : un .tmp à moitié écrit, à côté du bon.
	_play(folder, 8, 200.0)
	_write(time + ".tmp", "{\"heure\": 3")
	check(_told(folder) == [8, 200.0], "a half-written temps.json.tmp is not read")
	# Coupé pendant le remplacement : il ne reste que le .tmp, entier.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(time + ".tmp"))
	DirAccess.rename_absolute(ProjectSettings.globalize_path(time), ProjectSettings.globalize_path(time + ".tmp"))
	check(_told(folder) == [8, 200.0] and FileAccess.file_exists(time) and not FileAccess.file_exists(time + ".tmp"), "only the whole .tmp is left: it has its name again")
	# joueur.json perdu : l'heure du monde n'est pas perdue avec lui.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(player))
	check(not TimeFile.first_time(folder) and _told(folder) == [8, 200.0], "joueur.json lost: the world keeps its time")

func _broken() -> void:
	var folder: String = _world().folder
	var time := folder.path_join(TimeFile.FILE)
	for content: String in ["", "{\"heure\": 12", "[1, 2]", "{\"heure\": \"midi\", \"jour\": 3}", "{\"heure\": 1e300, \"jour\": 3}", "{\"heure\": 100, \"jour\": 3, \"jour_fige\": 7}", "{\"jour\": 3}"]:
		_play(folder, 9, 250.0)
		_write(time, content)
		var read := _time(folder)
		check(read.time.get("jour") == 9.0 and read.time.get("heure") == 250.0 and not read.has("held") and not str(read.error).is_empty(), "damaged (« %s »): the time of joueur.json, the same; it is said: %s" % [content, read.get("error")])
	_write(time, "{\"heure\": 12")
	var world := _open(folder)
	check(world.day_count == 9 and world.day_time == 250.0 and world.held_file.is_empty() and world.save_now(), "damaged: the world opens, at its time")
	_close(world)
	check(_read(folder, TimeFile.FILE).get("jour") == 9.0, "and temps.json is whole again")
	check(Array(DirAccess.get_files_at(folder)).any(func(name: String) -> bool: return name.begins_with("temps.json.") or name.begins_with("temps") and name != TimeFile.FILE), "the damaged ones are set aside, not erased: %s" % [DirAccess.get_files_at(folder)])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(time))
	check(_told(folder) == [9, 250.0], "missing: the time of joueur.json")
	# Une clé d'une version plus récente reste.
	_play(folder, 9, 250.0)
	_write(time, JSON.stringify(_read(folder, TimeFile.FILE).merged({"saison": "été"})))
	_play(folder, 10, 260.0)
	check(_read(folder, TimeFile.FILE).get("saison") == "été", "what a newer game wrote there stays")

# Un antivirus tient temps.json : le monde ne s'ouvre pas, rien n'est écrit.
func _held() -> void:
	if not OS.has_feature("windows"):
		return
	var folder: String = _world().folder
	_play(folder, 11, 270.0)
	var time := folder.path_join(TimeFile.FILE)
	var before := [FileAccess.get_file_as_string(time), FileAccess.get_file_as_string(folder.path_join(Store.PLAYER_FILE))]
	var sign := ProjectSettings.globalize_path(place.path_join("tenu.txt"))
	var pid := OS.create_process("powershell.exe", ["-NoProfile", "-Command", "$file = $null; while (-not $file) { try { $file = [IO.File]::Open('%s', 'Open', 'Read', 'None') } catch { Start-Sleep -Milliseconds 50 } }; Set-Content -LiteralPath '%s' 'oui'; Start-Sleep -Milliseconds 40000" % [ProjectSettings.globalize_path(time).replace("/", "\\"), sign.replace("/", "\\")]])
	var start := Time.get_ticks_msec()
	while not FileAccess.file_exists(sign) and Time.get_ticks_msec() - start < 20000:
		OS.delay_msec(10)
	var world := _open(folder)
	world.save_now()
	check(world.held_file == TimeFile.FILE, "held: the world does not open (%s)" % world.held_file)
	_close(world)
	OS.kill(pid)
	OS.delay_msec(300)
	check(before == [FileAccess.get_file_as_string(time), FileAccess.get_file_as_string(folder.path_join(Store.PLAYER_FILE))], "nothing was saved: both files are as they were")
	check(_told(folder) == [11, 270.0], "free again: it opens at its time")

# « Toujours le jour », heure figée, écart réglé : relus de temps.json comme avant de joueur.json.
func _frozen() -> void:
	var folder: String = _world().folder
	var world := _open(folder)
	world.day_count = 3
	world.day_time = 600.0
	check(world.set_clock(20, 15) and world.set_day(40) and world.save_now(), "the time is set by the player")
	var shift: int = world.time_shift
	var origin := [world.origin_day(), snappedf(world.origin_time(), 0.1)]
	_close(world)
	world = _open(folder)
	check(world.time_shift == shift and [world.origin_day(), snappedf(world.origin_time(), 0.1)] == origin and [world.day_count, world.day_time] == [39, 1215.0], "the gap with the first time stays")
	_close(world)
	var time := _read(folder, TimeFile.FILE)
	time.merge({"jour_fige": true, "heure_normale": 77.0, "jour_normal": 12}, true)
	_write(folder.path_join(TimeFile.FILE), JSON.stringify(time))
	world = _open(folder)
	check(world._was_frozen and world.normal_time == 77.0 and world.normal_day == 12, "always day: the normal time is kept too")
	_close(world)

# Hors d'une instance (dossier OrbMeka, Web) : aucun fichier de plus, aucune marque.
func _elsewhere() -> void:
	var catalog := Catalog.new(place.path_join(Folders.LIST))
	var item: Dictionary = catalog.create_world("Ancien", "42", Catalog.MODE_DEFAULT, false, Generation.defaults())
	var folder: String = catalog.world_folder(item.id)
	_play(folder, 12, 280.0, true, true)
	check(not FileAccess.file_exists(folder.path_join(TimeFile.FILE)) and not _read(folder, Store.PLAYER_FILE).has(TimeFile.MARK), "the old organisation: nothing changes there")
	check(_told(folder) == [12, 280.0], "the time is where it was")

# Par les menus : la copie de sécurité une fois, avant tout changement.
func _in_the_game() -> void:
	root.size = Vector2i(1280, 720)
	var made := _world("Vieux")
	var folder: String = made.folder
	_old_play(folder, 21, 333.0)
	var before := FileAccess.get_file_as_string(folder.path_join(Store.PLAYER_FILE))
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = load("res://scripts/menus/user_settings.gd").new(place.path_join("reglages.json"))
	app.catalog = Tree_.new(place.path_join(Folders.LIST))
	root.add_child(app)
	current_scene = app
	await process_frame
	app.open_world(made.item.id)
	check(is_instance_valid(app.active_world) and [app.active_world.day_count, app.active_world.day_time] == [21, 333.0], "opened from the menus, at its time")
	var copies := Copies.list(folder)
	check(copies.size() == 1 and FileAccess.get_file_as_string(Copies.path_of(folder, copies[0].name).path_join(Store.PLAYER_FILE)) == before, "copied once, as it was before")
	app.active_world.save_now()
	check(FileAccess.file_exists(folder.path_join(TimeFile.FILE)), "then its time goes apart")
	app.return_to_worlds()
	await process_frame
	app.open_world(made.item.id)
	app.return_to_worlds()
	await process_frame
	check(Copies.count(folder) == 1, "opened again: no other copy")
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "the pointer is never taken")
	app.queue_free()
	await process_frame
