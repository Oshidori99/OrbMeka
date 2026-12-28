extends SceneTree
# OrbMeka Bureau 0.3 (#451) : un monde ouvert par un raccourci, quand quelque chose tourne mal en chemin. L'instance du vrai monde ouverte ailleurs, partie, son monde
# parti ou illisible, celle d'où l'on vient prise pendant ce temps, un ancien monde, un fichier tenu par un autre programme, le jeu quitté depuis là-bas. À chaque fois :
# le jeu le dit, revient, ne refait rien de vide et ne change aucun autre monde. Le chemin normal : raccourcis_menu_test.gd. Tout dans un dossier d'essai ; sous
# Windows seulement, comme les instances.
const Essais = preload("res://tools/essais.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Shortcuts = preload("res://scripts/launcher/world_shortcuts.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
var checks := 0
var failures := 0
var trial := ""
var trial_name := "rd%d" % OS.get_process_id()
# A : l'instance du vrai monde ; B : celle du raccourci.
var A := ""
var B := ""
var ids := {}

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func wait_for(done: Callable, most := 60000) -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < most:
		if done.call():
			return true
		await process_frame
	return false

func photo(place: String, below := "") -> Dictionary:
	var result := {}
	var dir := DirAccess.open(place.path_join(below))
	if dir != null:
		dir.include_hidden = true
		for name in dir.get_files():
			result[below.path_join(name)] = FileAccess.get_md5(place.path_join(below).path_join(name))
		for name in dir.get_directories():
			if not dir.is_link(name):
				result.merge(photo(place, below.path_join(name)))
	return result

func differs(before: Dictionary, after: Dictionary) -> Array:
	var result := []
	for name: String in before.keys() + after.keys():
		if before.get(name) != after.get(name) and not name in result:
			result.append(name)
	return result

func screen() -> Node:
	return root.get_node_or_null("StartScreen")

func game() -> Control:
	var at := screen()
	return at.app if at != null and at.app != null and is_instance_valid(at.app) else null

func settled(page: String) -> bool:
	return game() != null and not screen().layer.visible and game().page == page

func world_open() -> bool:
	return game() != null and is_instance_valid(game().active_world) and game().page == "playing"

func make_world(path: String, name: String, seed_: String) -> String:
	var tree = load("res://scripts/world/world_tree.gd").new(path.path_join("worlds.json"))
	var item: Dictionary = tree.create_world(name, seed_, "default", false, load("res://scripts/terrain/world_generation.gd").defaults())
	return item.get("id", "")

func kept_choice() -> String:
	return str(Folders.read(Instances.root.path_join(Instances.CHOICE)).get("choisie", ""))

func window_in(path: String) -> FileAccess:
	var place := path.path_join("launcher/ouverte-1.txt")
	assert(Essais.dedans(place, trial))
	DirAccess.make_dir_recursive_absolute(place.get_base_dir())
	FileAccess.open(place, FileAccess.WRITE).close()
	return FileAccess.open(place, FileAccess.READ)

func put(path: String, words: String) -> void:
	assert(Essais.dedans(path, trial))
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(words)
	file.close()

func edit(path: String, change: Callable) -> void:
	var note: Dictionary = Folders.read(path)
	change.call(note)
	put(path, JSON.stringify(note))

func click() -> String:
	var shortcut: Dictionary = Shortcuts.list(B)[0]
	return game().visit_world(shortcut, Shortcuts.find(shortcut))

func worlds_same(before: Array, label: String) -> void:
	var now := [photo(A.path_join("mondes")), photo(B.path_join("mondes"))]
	check(before == now, "%s : aucun fichier d'un monde n'a changé %s" % [label, differs(before[0], now[0]) + differs(before[1], now[1])])

func worlds() -> Array:
	return [photo(A.path_join("mondes")), photo(B.path_join("mondes"))]

func home_again() -> bool:
	return await wait_for(func() -> bool: return Instances.here == B and Instances.going.is_empty() and settled("worlds"))

func _run() -> void:
	root.size = Vector2i(1280, 720)
	if OS.has_feature("windows"):
		var real := OS.get_environment("APPDATA")
		trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
		OS.set_environment("APPDATA", trial.replace("/", "\\"))
		if not (OS.get_user_data_dir().replace("\\", "/") + "/").begins_with(trial + "/"):
			push_error("FAIL: not in the trial folder, nothing is written")
			quit(1)
			return
		load("res://scripts/diagnostic/crash_sign.gd").forced = false
		Desk.forced = false
		Instances.begin()
		B = Instances.here
		A = Instances.create(Instances.root, "Aventure", Launcher.current_version())
		# Le même nom des deux côtés : le mauvais des deux se verrait.
		ids = {"plage": make_world(A, "Plage", "42"), "jumeau": make_world(B, "Plage", "7")}
		check(not A.is_empty() and not B.is_empty() and not Shortcuts.make(B, A, ids.plage).is_empty(), "two instances, a shortcut from one to the other " + Shortcuts.last_error)
		root.add_child(load("res://scenes/start.tscn").instantiate())
		check(await wait_for(func() -> bool: return settled("home")), "the game opens")
		game()._world_asked = true
		await _dangers()
		screen().free()
		await process_frame
		Instances._stay_in("")
		OS.set_environment("APPDATA", real)
		Essais.effacer(trial_name)
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "verification never captures pointer")
	print("RESULT: %d shortcut danger checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _dangers() -> void:
	game().show_page("worlds")
	# A déjà ouverte ailleurs.
	var before := worlds()
	var window := window_in(A)
	var why := click()
	check(why.contains("Aventure") and why.contains("ouverte") and Instances.here == B and Instances.going.is_empty() and game() != null and game().page == "worlds", "refuse, on reste dans B : " + why)
	worlds_same(before, "refuse")
	# A s'ouvre ailleurs juste après le clic.
	window.close()
	Instances.held(A)
	check(click().is_empty(), "parti")
	window = window_in(A)
	check(await home_again(), "de retour dans B")
	check(game().list_message.text.contains("encore ouverte"), "et c'est dit : " + game().list_message.text)
	worlds_same(before, "entre-temps")
	window.close()
	Instances.held(A)
	# A disparaît entre l'affichage et le clic.
	var shortcut: Dictionary = Shortcuts.list(B)[0]
	var found: Dictionary = Shortcuts.find(shortcut)
	var away := A.get_base_dir().get_base_dir().path_join("ailleurs")
	check(DirAccess.rename_absolute(A, away) == OK, "(partie)")
	why = game().visit_world(shortcut, found)
	check(not why.is_empty() and Instances.here == B and game().page == "worlds" and not DirAccess.dir_exists_absolute(A), "refuse, rien n'est refait à sa place : " + why)
	DirAccess.rename_absolute(away, A)
	# A disparaît juste après le clic.
	check(click().is_empty(), "parti")
	check(DirAccess.rename_absolute(A, away) == OK, "(partie)")
	check(await home_again(), "de retour dans B")
	check(not DirAccess.dir_exists_absolute(A) and not game().list_message.text.is_empty(), "rien n'est refait, et c'est dit : " + game().list_message.text)
	DirAccess.rename_absolute(away, A)
	worlds_same(before, "partie puis revenue")
	# Le monde seul disparaît juste après le clic.
	check(click().is_empty(), "parti")
	DirAccess.rename_absolute(A.path_join("mondes/Plage"), A.path_join("Plage-ailleurs"))
	check(await home_again(), "de retour dans B")
	check(not DirAccess.dir_exists_absolute(A.path_join("mondes/Plage")) and game().list_message.text.contains("n'est plus"), "le monde n'est pas refait vide, et c'est dit : " + game().list_message.text)
	DirAccess.rename_absolute(A.path_join("Plage-ailleurs"), A.path_join("mondes/Plage"))
	worlds_same(before, "monde parti puis revenu")
	# Une partie en cours dans B.
	game().open_world_loading(ids.jumeau)
	check(await wait_for(world_open), "le jumeau est ouvert dans B")
	game().active_world.player.global_position = Vector3(77, 30, 5)
	why = click()
	check(not why.is_empty() and is_instance_valid(game().active_world) and Instances.here == B and Instances.going.is_empty(), "jamais par-dessus une partie : " + why)
	game().pause_game()
	game().return_to_worlds()
	check(str(Folders.read(B.path_join("mondes/Plage/joueur.json")).get("position")).contains("77"), "elle est enregistrée dans B")
	before = worlds()
	check(click().is_empty(), "puis on part, dans la même image")
	check(await wait_for(world_open), "le vrai monde est ouvert")
	check(game().active_world.terrain_seed == 42 and before[1] == photo(B.path_join("mondes")), "le bon monde, et rien n'a changé dans B")
	# B disparaît pendant ce temps.
	game().active_world.player.global_position = Vector3(55, 30, 5)
	window = window_in(B)
	game().return_to_worlds()
	check(await wait_for(func() -> bool: return settled("worlds") and Instances.going.is_empty()), "le jeu s'ouvre quand même")
	check(Instances.here == A and game().list_message.text.contains("Mon jeu") and game().list_message.text.contains("Aventure"), "dans A, et c'est dit : " + game().list_message.text)
	check(str(Folders.read(A.path_join("mondes/Plage/joueur.json")).get("position")).contains("55") and before[1] == photo(B.path_join("mondes")), "la partie est enregistrée dans A, rien dans B")
	check(kept_choice() == "Mon jeu", "la prochaine fois : B")
	window.close()
	Instances.held(B)
	Instances.going = {"back": B, "name": "", "file": ""}
	game()._pass_to(B)
	check(await wait_for(func() -> bool: return Instances.here == B and settled("worlds")), "(retour dans B)")
	# Un monde que son jeu ne sait pas lire.
	edit(A.path_join("mondes/Plage/monde.json"), func(note: Dictionary) -> void: note.generation.version = 20)
	before = worlds()
	check(click().is_empty(), "parti")
	check(await home_again(), "de retour dans B")
	check(game().list_message.text.contains("abîmé"), "c'est dit : " + game().list_message.text)
	worlds_same(before, "illisible")
	# Un ancien monde : la question, puis Annuler.
	edit(A.path_join("mondes/Plage/monde.json"), func(note: Dictionary) -> void: note.generation.version = 34)
	before = worlds()
	check(click().is_empty(), "parti")
	check(await wait_for(func() -> bool: return Instances.here == A and settled("old_world_confirm")), "la question se pose, dans A : %s, %s, %s" % [game().page, Instances.here.get_file(), game().list_message.text])
	game().old_world_cancel_button.pressed.emit()
	check(await home_again(), "Annuler : de retour dans B")
	check(before[0].values().all(func(sum: String) -> bool: return sum in photo(A.path_join("mondes")).values()) and before[1] == photo(B.path_join("mondes")), "annulé : rangé dans « Versions sécurisées » de A, comme en y entrant, sans rien changer dedans")
	# Le même, ouvert avec une copie.
	check(click().is_empty(), "parti")
	check(await wait_for(func() -> bool: return Instances.here == A and settled("old_world_confirm")), "la question")
	game()._open_old_world_copied()
	check(await wait_for(world_open), "ouvert, sa copie faite dans A : %s" % [DirAccess.get_directories_at(A.path_join("copie-des-mondes"))])
	check(DirAccess.get_directories_at(B.path_join("copie-des-mondes")).is_empty(), "aucune copie dans B")
	game().return_to_worlds()
	check(await home_again(), "de retour dans B")
	# Un fichier du monde tenu par un autre programme.
	var held_path: String = Shortcuts.find(Shortcuts.list(B)[0]).folder.path_join("joueur.json")
	check(FileAccess.file_exists(held_path), "(%s)" % held_path.trim_prefix(A))
	assert(Essais.dedans(held_path, trial))
	OS.set_environment("TENU", held_path.replace("/", "\\"))
	OS.set_environment("SIGNE", trial.path_join("tenu.txt").replace("/", "\\"))
	DirAccess.remove_absolute(trial.path_join("tenu.txt"))
	var pid := OS.create_process("powershell.exe", ["-NoProfile", "-Command", "$f=[IO.File]::Open($env:TENU,'Open','Read','None'); Set-Content $env:SIGNE oui; Start-Sleep 45; $f.Close()"])
	check(await wait_for(func() -> bool: return FileAccess.file_exists(trial.path_join("tenu.txt"))), "(tenu)")
	before = [{}, photo(B.path_join("mondes"))]
	check(click().is_empty(), "parti")
	await wait_for(func() -> bool: return Instances.here == A and settled("old_world_confirm"))
	game().open_world_loading(game().pending_old_world)
	check(await home_again(), "de retour dans B")
	check(game().list_message.text.contains("Un autre programme"), "c'est dit : " + game().list_message.text)
	OS.kill(pid)
	# Il ne rend le fichier qu'une fois vraiment arrêté.
	check(await wait_for(func() -> bool: return FileAccess.open(held_path, FileAccess.READ) != null), "(free again)")
	check(before[1] == photo(B.path_join("mondes")) and str(Folders.read(held_path).get("position")).begins_with("[5"), "rien n'a changé")
	# Quitter le jeu depuis A.
	check(click().is_empty(), "parti")
	await wait_for(func() -> bool: return Instances.here == A and settled("old_world_confirm"))
	game().open_world_loading(game().pending_old_world)
	check(await wait_for(world_open), "ouvert")
	game().active_world.player.global_position = Vector3(66, 30, 5)
	var closed := [0]
	game().leaving.close = func() -> void: closed[0] += 1
	game().leaving.begin()
	check(await wait_for(func() -> bool: return closed[0] > 0), "le jeu se ferme")
	check(str(Folders.read(held_path).get("position")).contains("66") and kept_choice() == "Mon jeu", "enregistré dans A, et la prochaine fois : B")
