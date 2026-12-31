extends "res://tests/raccourcis_menu_test.gd"
# 0.1.4.1 (#460) : « Mes réglages » dans le vrai jeu : le vrai écran de départ, les vrais menus, un vrai monde. Qui joue se choisit à l'accueil, et le jeu est refait avec ses
# réglages. Vidéo et qualités, son, touches, personnage, menus, pinceaux et tri de « Mes mondes » : chacun retrouve les siens, à l'octet près ; les mondes et leurs attributs ne
# bougent pas. Les fichiers eux-mêmes : mes_reglages_test.gd ; la page : mes_reglages_page_test.gd.
const People = preload("res://scripts/menus/people.gd")
const UserSettings = preload("res://scripts/menus/user_settings.gd")
const Controls = preload("res://scripts/menus/controls.gd")
const KeyboardLayout = preload("res://scripts/menus/keyboard_layout.gd")
const Qualities = preload("res://scripts/menus/video_qualities.gd")
const Brush = preload("res://scripts/player/brush.gd")
const MINE := {"character": "fox", "music_volume": "11", "master_volume": "90", "text_px": "15", "max_fps": "90", "menu_depth": "off", "mouse_sensitivity": "140", "far_extra": "9", "place_reach_survival": "7", "hide_old_worlds": "on"}
const HERS := {"character": "woman", "music_volume": "88", "master_volume": "40", "text_px": "18", "max_fps": "50", "menu_depth": "on", "mouse_sensitivity": "60", "far_extra": "12", "place_reach_survival": "9", "hide_old_worlds": "off"}
var lea := ""

func _init() -> void:
	trial_name = "mj%d" % OS.get_process_id()

# Comme sur le Web : pas d'instance, le bureau du jeu devant ; changer de personne ramène à l'accueil du jeu, et supprimer efface pour de bon.
func _check_questions() -> void:
	if not OS.has_feature("windows"):
		return
	var real := OS.get_environment("APPDATA")
	var real_root := Launcher.root
	var name := "mw%d" % OS.get_process_id()
	var here_only := ProjectSettings.globalize_path(Essais.dossier(name))
	OS.set_environment("APPDATA", here_only.replace("/", "\\"))
	Launcher.root = here_only.path_join("launcher")
	People.web = true
	root.add_child(load("res://scenes/start.tscn").instantiate())
	check(not Instances.on() and await wait_for(func() -> bool: return game() != null), "on the Web: no instance, the desk of the game first")
	screen().choose("play")
	check(await wait_for(at_home) and game().people_button.is_visible_in_tree(), "home says who plays there too")
	game().people_button.pressed.emit()
	game().people_page.ask_new()
	game().people_page.questions.name_field.text = "Tom"
	press("Ajouter")
	var tom: String = People.all("user://parametres/")[1].id
	set_values({"music_volume": "33"})
	game().people_page.tiles[tom].tile.pressed.emit()
	check(await wait_for(func() -> bool: return at_home() and game().people_button.text == "Tom") and game().settings.values.music_volume == UserSettings.default_values().music_volume, "someone else: straight back to the home of the game, with new settings")
	game().people_button.pressed.emit()
	game().people_page.ask_remove(People.all("user://parametres/")[1])
	check(game().people_page.questions.text.text.contains(People.FOR_GOOD), "removing there says first that it is for good")
	press("Supprimer")
	check(await wait_for(func() -> bool: return at_home() and game().people_button.text == People.FIRST_NAME) and is_equal_approx(game().settings.values.music_volume, 33.0) and not DirAccess.dir_exists_absolute("user://parametres/personnes/" + tom), "gone, and the first person has her settings back")
	screen().free()
	await process_frame
	People.web = OS.has_feature("web")
	Launcher.root = real_root
	OS.set_environment("APPDATA", real)
	Essais.effacer(name)

func _in_the_desk() -> void:
	pass

# Jamais un jeu resté en pause (0.1.4.1, #373 : l'arbre s'arrête pendant la barre).
func at_home() -> bool:
	return settled("home") and not game().passing and not paused

func home_of_all() -> String:
	return here.path_join("parametres")

# Les fichiers d'une personne ("" : la première) ; la liste des personnes à part.
func files_of(id: String) -> Dictionary:
	var all := photo(People.folder_of(home_of_all(), id))
	for path: String in all.keys():
		if path.begins_with(People.HOME + "/"):
			all.erase(path)
	return all

func worlds() -> Dictionary:
	var all := photo(here.path_join("mondes"))
	all["worlds.json"] = FileAccess.get_md5(here.path_join("worlds.json"))
	return all

func press(words: String) -> void:
	for button: Button in game().people_page.questions.buttons.get_children():
		if button.text == words:
			button.pressed.emit()
			return
	check(false, "a button « %s »" % words)

# D'un clic sur sa case, comme le joueur ; rend le temps qu'il a attendu.
func change_to(id: String) -> int:
	game().people_button.pressed.emit()
	var start := Time.get_ticks_msec()
	game().people_page.tiles[id].tile.pressed.emit()
	check(await wait_for(func() -> bool: return at_home() and game().settings.folder().ends_with(id if not id.is_empty() else "parametres")), "the game comes back home, with %s" % ("the first person" if id.is_empty() else "the other one"))
	return Time.get_ticks_msec() - start

func set_values(values: Dictionary) -> void:
	var texts := {}
	for name: String in UserSettings.SPECS:
		texts[name] = UserSettings.field_text(name, game().settings.values[name])
	for name: String in UserSettings.CHOICES:
		texts[name] = game().settings.values[name]
	check(game().settings.apply_texts(texts.merged(values, true)), "her settings are kept " + game().settings.last_error)

# Tout ce qui est à elle, par les mêmes fonctions que les menus.
func set_all(values: Dictionary, key: Key, quality: String, brush: String, sort: String) -> void:
	var app := game()
	set_values(values)
	app.settings.set_control("map", {"key": key})
	app.settings.set_control_option("crouch_mode", "toggle" if key == KEY_K else "hold")
	check(app.settings.set_menu_folded(["pour_" + brush]) and app.settings.last_error.is_empty(), "keys and menus too " + app.settings.last_error)
	var mine := Qualities.new(app.settings.qualities_path())
	mine.read_all()
	var made := mine.create("", quality, app.settings.quality_now())
	check(not made.is_empty() and app.settings.choose_named(made, app.settings.quality_now()), "a video quality « %s » %s" % [quality, mine.last_error])
	var hand := Brush.new()
	hand.open(app.settings.brushes_path())
	hand.add_folder("De " + brush)
	check(hand.keep_as(brush, "De " + brush) >= 0 and hand.save(), "a brush « %s »" % brush)
	var sorter: RefCounted = load("res://scripts/menus/world_sort.gd").new()
	sorter.read(app.settings)
	sorter.state.tri = [{"par": sort, "sens": sorter.CRITERIA[sort].first}]
	check(sorter.keep(app.settings), "and the order of the worlds")

# Ce que le jeu ouvert en fait : à l'écran, au son, aux touches.
func check_seen(values: Dictionary, key: Key, quality: String, brush: String, sort: String, who: String) -> void:
	var app := game()
	var wrong := values.keys().filter(func(name: String) -> bool:
		var now: Variant = app.settings.values[name]
		return str(now) != values[name] if now is String else not is_equal_approx(float(now), float(values[name])))
	check(wrong.is_empty(), "%s: her settings are there %s" % [who, wrong])
	check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(0)), float(values.master_volume) / 100.0) and Engine.max_fps == int(values.max_fps), "%s: heard, and as fast as she wants" % who)
	check(app.settings.controls.map == Controls.normalize({"key": key}) and InputMap.action_get_events("map").any(func(event: InputEvent) -> bool: return event is InputEventKey and key in [event.keycode, event.physical_keycode]), "%s: her keys answer" % who)
	check(app.settings.menu_folded == ["pour_" + brush] and str(app.settings.named.get("choisie")) == quality, "%s: her menus and her quality" % who)
	var mine := Qualities.new(app.settings.qualities_path())
	mine.read_all()
	var hand := Brush.new()
	hand.open(app.settings.brushes_path())
	check(mine.list.map(func(each: Dictionary) -> String: return each.name) == [quality] and hand.saved.map(func(each: Dictionary) -> String: return each.nom) == [brush] and str(hand.folders) == str(["De " + brush]), "%s: only her qualities and her brushes" % who)
	app.show_page("worlds")
	check(app.world_sorter.sort.state.tri.map(func(level: Dictionary) -> String: return level.par) == [sort], "%s: her worlds in her order" % who)
	app.show_page("home")

func _in_the_game() -> void:
	# Cette copie du projet peut être à une adresse longue ; la vraie limite : mes_reglages_test.gd.
	People.deepest = 400
	here = Instances.here
	ids.lac = make_world(here, "Lac", "42")
	ids.mer = make_world(here, "Mer", "43")
	root.add_child(load("res://scenes/start.tscn").instantiate())
	check(await wait_for(at_home), "the game opens")
	for part: Callable in [_check_first, _check_world, _check_new, _check_round_trip, _check_next_day, _check_refused, _check_playing, _check_delete]:
		print("--- ", part.get_method())
		await part.call()
	screen().free()
	await process_frame

func _check_first() -> void:
	var button: Button = game().people_button
	check(button.is_visible_in_tree() and button.text == People.FIRST_NAME and not DirAccess.dir_exists_absolute(home_of_all().path_join(People.HOME)), "home says who plays; nothing is written for that")
	for page: String in ["worlds", "settings", "history"]:
		game().show_page(page)
		check(not button.is_visible_in_tree(), "only there, not in « %s »" % page)
	game().show_page("home")
	set_all(MINE, KEY_K, "Nuit", "Mur", "nom")
	button.pressed.emit()
	var page: Control = game().people_page
	check(page.is_visible_in_tree() and not game().menu_root.visible and page.tiles.size() == 1 and page.tiles[""].tile.has_focus(), "a click opens « Qui joue ? », alone on the screen")
	page.left.emit()
	check(not page.is_visible_in_tree() and game().menu_root.visible and game().people_button.has_focus() and game().page == "home" and not root.disable_3d, "« Retour » : home, as before")

# Un vrai monde ouvert, avec ses attributs à lui, puis fermé.
func _check_world() -> void:
	game()._world_asked = true
	game().show_page("worlds")
	select(ids.lac)
	game().open_selected_world()
	if game().page == "old_world_confirm":
		answer("Ouvrir")
	check(await wait_for(world_open, 90000), "a world opens")
	if not world_open():
		return
	set_values({"place_reach_survival": "3"})
	game()._store_world_attributes()
	check(not game().people_button.is_visible_in_tree(), "nobody changes while playing")
	game().open_people()
	check(game().people_page == null or not game().people_page.is_visible_in_tree(), "even if asked")
	game().pause_game()
	check(not game().people_button.is_visible_in_tree(), "nor in the pause")
	game().return_to_worlds()
	check(await wait_for(func() -> bool: return settled("worlds")), "left")
	game().show_page("home")
	check(is_equal_approx(attributes_of("Lac").get("place_reach_survival", 0.0), 3.0) and is_equal_approx(game().settings.values.place_reach_survival, 7.0), "the world keeps its own reach, the first person hers")

func _check_new() -> void:
	var before := files_of("")
	var around := worlds()
	game().people_button.pressed.emit()
	var page: Control = game().people_page
	page.ask_new()
	page.questions.name_field.text = "Léa"
	press("Ajouter")
	var others := People.all(home_of_all()).filter(func(one: Dictionary) -> bool: return not one.first)
	check(others.size() == 1 and others[0].name == "Léa" and not others[0].now, "one more person, not playing yet")
	lea = others[0].id
	page.left.emit()
	check(files_of("") == before and worlds() == around, "the first person and the worlds: the same files, byte for byte")
	var waited := await change_to(lea)
	print("MESURE: %d ms, première fois" % waited)
	check(game().people_button.text == "Léa" and game().settings.folder().get_file() == lea and People.now_in(home_of_all()) == lea, "« Léa » plays")
	var values: Dictionary = game().settings.values
	var fresh: Dictionary = UserSettings.default_values()
	check(values.character == fresh.character and values.music_volume == fresh.music_volume and game().settings.controls.map != Controls.normalize({"key": KEY_K}) and game().settings.menu_folded.is_empty(), "with new settings")
	check(is_equal_approx(values.far_extra, 9.0) and is_equal_approx(values.max_fps, 90.0) and is_equal_approx(values.text_px, 15.0), "except the video, from the person who made her")
	check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(0)), fresh.master_volume / 100.0), "the volume follows at once")
	check(files_of("") == before and worlds() == around, "still the same files")

func _check_round_trip() -> void:
	var first := files_of("")
	var around := worlds()
	set_all(HERS, KEY_L, "Jour", "Trou", "creation")
	# Une qualité vient d'elle-même avec la vidéo : celle de la première personne.
	var mine := Qualities.new(game().settings.qualities_path())
	mine.read_all()
	check(mine.list.size() == 2 and mine.remove("Nuit"), "she removes the quality she was given " + mine.last_error)
	var hers := files_of(lea)
	check(files_of("") == first, "everything of hers changed: the first person's files are the same, byte for byte")
	var waits := []
	for turn in range(3):
		waits.append(await change_to(""))
		check_seen(MINE, KEY_K, "Nuit", "Mur", "nom", "first person, turn %d" % turn)
		check(files_of("") == first and files_of(lea) == hers, "back: both the same, byte for byte (%s, %s)" % [changed(first, files_of("")), changed(hers, files_of(lea))])
		waits.append(await change_to(lea))
		check_seen(HERS, KEY_L, "Jour", "Trou", "creation", "Léa, turn %d" % turn)
		check(files_of("") == first and files_of(lea) == hers, "and again (%s, %s)" % [changed(first, files_of("")), changed(hers, files_of(lea))])
	check(worlds() == around, "the worlds, their attributes, their list: the same, byte for byte")
	print("MESURE: %s ms, sans fenêtre" % [waits])

func changed(before: Dictionary, after: Dictionary) -> Array:
	return (before.keys() + after.keys()).filter(func(path: String) -> bool: return before.get(path) != after.get(path))

# Le jeu fermé, puis rouvert : la dernière revient.
func _check_next_day() -> void:
	screen().free()
	await process_frame
	root.add_child(load("res://scenes/start.tscn").instantiate())
	check(await wait_for(at_home) and game().people_button.text == "Léa" and game().settings.values.character == "woman", "the next day, « Léa » is there again")
	# Le même monde, ouvert par elle : ses attributs à lui.
	var rules := attributes_of("Lac")
	game()._world_asked = true
	game().show_page("worlds")
	select(ids.lac)
	game().open_selected_world()
	if game().page == "old_world_confirm":
		answer("Ouvrir")
	check(await wait_for(world_open, 90000), "she opens the same world")
	if world_open():
		check(game().active_world.player.character == "woman" and is_equal_approx(game().settings.values.place_reach_survival, 3.0), "her character, the reach of the world (%s, %s)" % [game().settings.values.place_reach_survival, rules])
		game().pause_game()
		game().return_to_worlds()
		await wait_for(func() -> bool: return settled("worlds"))
	check(attributes_of("Lac") == rules and not rules.is_empty(), "its attributes stay its own")
	check(is_equal_approx(UserSettings.new().values.place_reach_survival, 9.0), "and hers are still hers")
	game().show_page("home")

func attributes_of(world: String) -> Dictionary:
	return Folders.read(here.path_join("mondes").path_join(world).path_join("monde.json")).get("attributs", {})

# Un autre programme tient la liste : rien ne change, et la page le dit.
func _check_refused() -> void:
	var list := home_of_all().path_join(People.HOME).path_join(People.LIST)
	var before := FileAccess.get_md5(list)
	var held := FileAccess.open(list, FileAccess.READ)
	var app := game()
	app.people_button.pressed.emit()
	app.people_page.tiles[""].tile.pressed.emit()
	check(game() == app and not app.passing and app.people_page.is_visible_in_tree() and app.people_page.note.text == People.last_error and not People.last_error.is_empty(), "held by another program: nothing changes, and it says why: " + app.people_page.note.text)
	held.close()
	app.people_page.left.emit()
	check(FileAccess.get_md5(list) == before and app.settings.folder().get_file() == lea and game().people_button.text == "Léa", "still « Léa »")

# Deux clics de suite, et la croix pendant ce temps : un seul changement.
func _check_playing() -> void:
	var app := game()
	app.people_button.pressed.emit()
	var before := app.get_instance_id()
	var tile: Button = app.people_page.tiles[""].tile
	tile.pressed.emit()
	tile.pressed.emit()
	app.people_page.tiles[lea].tile.pressed.emit()
	check(await wait_for(func() -> bool: return at_home() and game().get_instance_id() != before), "clicked three times")
	check(game().people_button.text == People.FIRST_NAME and People.now_in(home_of_all()).is_empty() and root.find_children("StartScreen*", "", false, false).size() == 1, "one change only")
	await change_to(lea)

# Celle qui joue se supprime : la première prend sa place, puis elle va à la Poubelle. Rien d'elle ne se récrit ensuite.
func _check_delete() -> void:
	var first := files_of("")
	var hers := files_of(lea)
	var around := worlds()
	game().people_button.pressed.emit()
	game().people_page.ask_remove(People.all(home_of_all()).filter(func(one: Dictionary) -> bool: return one.now)[0])
	check(game().people_page.questions.text.text.contains(People.FIRST_NAME), "it says who comes next: " + game().people_page.questions.text.text)
	var before := game().get_instance_id()
	press("Supprimer")
	check(await wait_for(func() -> bool: return at_home() and game().get_instance_id() != before), "the game comes back")
	await wait_for(func() -> bool: return false, 2500)
	check(game().people_button.text == People.FIRST_NAME and not DirAccess.dir_exists_absolute(People.folder_of(home_of_all(), lea)) and People.all(home_of_all()).size() == 1, "the first person plays, she is gone, and nothing makes her folder again")
	check(files_of("") == first and worlds() == around, "the first person and the worlds: the same files")
	var bin: GDScript = load("res://scripts/launcher/trash_bin.gd")
	var kept := photo(bin.game_folder())
	check(not hers.is_empty() and hers.values().all(func(print_of: String) -> bool: return print_of in kept.values()), "all her files are in the bin")
	check(not game().home_news.visible, "nothing went wrong")
	game().people_button.pressed.emit()
	check(game().people_page.tiles.size() == 1, "alone again")
	game().people_page.left.emit()
