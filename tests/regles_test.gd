extends SceneTree
# 0.1.2.4 (#199, #274, #431) : les réglages du panneau de commandes : une seule base (rules.gd), gardés par monde et seulement s'ils
# changent, endormis en Survie, dessinés par une page générale (command_rules.gd), copiés vers un autre monde ; et « Dupliquer » qui n'oublie rien.
const Settings = preload("res://scripts/menus/user_settings.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Store = preload("res://scripts/world/world_store.gd")
const Rules = preload("res://scripts/world/rules.gd")
const CommandRules = preload("res://scripts/menus/commands/command_rules.gd")
const CommandPanel = preload("res://scripts/menus/commands/command_panel.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const Essais = preload("res://tools/essais.gd")
var checks := 0
var failures := 0
var folder := ""
var app: Control
var world: Node3D

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func frames(count: int) -> void:
	for index in range(count):
		await process_frame

func _run() -> void:
	root.size = Vector2i(1280, 720)
	folder = Essais.dossier("regles-test")
	_lists()
	_reading()
	_duplicate()
	app = load("res://scenes/main.tscn").instantiate()
	app.settings = Settings.new(folder.path_join("essai.json"))
	app.catalog = Catalog.new(folder.path_join("mondes.json"))
	root.add_child(app)
	current_scene = app
	await process_frame
	await _in_game()
	root.remove_child(app)
	app.queue_free()
	await frames(2)
	Essais.effacer("regles-test")
	print("RESULT: %d rules checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# Chaque ligne de chaque liste : une clé unique, des bornes justes, une image, un texte d'origine.
func _lists() -> void:
	var keys := []
	var good := true
	for list: String in Rules.LISTS:
		for path: String in Rules.pages(list):
			var page: Dictionary = Rules.pages(list)[path]
			good = good and not str(page.name).is_empty() and CommandPanel.picture(page.image) != null
			for row: Dictionary in page.get("rows", []):
				keys.append(row.key)
				var fine: bool = row.low <= row.origin and row.origin <= row.high and (row.low < row.high or row.origin_text.contains("jamais")) and row.step > 0.0 and CommandPanel.picture(row.image) != null and not str(row.name).is_empty()
				if not fine:
					print("  ", row)
				good = good and fine
	check(good and keys.size() > 10, "%d settings: bounds around the original value, a name and a picture" % keys.size())
	check(keys.all(func(key: String) -> bool: return keys.count(key) == 1), "each key once")

func _reading() -> void:
	Rules.leave()
	check(Rules.time("creuser/terre", 0.6) == 0.6 and Rules.factor("creuser/tout") == 1.0 and not Rules.on("rien"), "nothing changed: the game's own values")
	Rules.enter({"creuser/terre": 2.0, "creuser/sable": 9999.0, "creuser/pierre": 10.0, "plus/tard": 3.0}, true)
	check(Rules.stored == {"creuser/terre": 2.0, "creuser/sable": 120.0, "plus/tard": 3.0}, "read: within bounds, the original value not kept, an unknown key kept")
	check(Rules.time("creuser/terre", 0.6) == 2.0, "a time changed")
	Rules.put("creuser/tout", 0.5)
	Rules.put(Rules.ALL_TIMES, 0.5)
	check(is_equal_approx(Rules.time("creuser/terre", 0.6), 0.5) and is_equal_approx(Rules.time("creuser/neige", 0.3), 0.1) and Rules.time("creuser/rien", 0.05) == 0.05 and is_inf(Rules.time("creuser/x", INF)), "its factor and the one for all times; never under 0.1 s; the Roche-mère never")
	Rules.wake(false)
	check(Rules.time("creuser/terre", 0.6) == 0.6 and Rules.stored.size() == 5, "asleep: the original values, the settings kept")
	Rules.wake(true)
	Rules.put("creuser/terre", 0.6)
	check(not Rules.stored.has("creuser/terre") and is_equal_approx(Rules.time("creuser/terre", 0.6), 0.15), "back to the original value: no longer kept")
	Rules.leave()
	check(Rules.stored.is_empty() and Rules.active.is_empty(), "world left: nothing remains")

func files_of(path: String, base := "") -> Dictionary:
	var result := {}
	for name in DirAccess.get_files_at(path):
		result[base + name] = FileAccess.get_file_as_bytes(path.path_join(name))
	for name in DirAccess.get_directories_at(path):
		result.merge(files_of(path.path_join(name), base + name + "/"))
	return result

# #431 : chaque réglage changé, chaque fichier présent.
func _duplicate() -> void:
	var catalog := Catalog.new(folder.path_join("copie.json"))
	var made: Dictionary = catalog.create_world("Origine", "42")
	catalog.enable_developer_mode(made.id)
	catalog.set_game_mode(made.id, Catalog.GAME_SURVIVAL)
	catalog.set_death_items(made.id, Catalog.DEATH_KEEP)
	for choice in [["day_cycle", "day"], ["day_length", "60"], ["moon_cycle", "8"], ["catch_up", "no"], ["difficulty", "difficile"]]:
		check(catalog.set_time_option(made.id, choice[0], choice[1]), "set: %s" % choice[0])
	catalog.set_attributes(made.id, {"walk_forward": 7.0})
	catalog.set_rules(made.id, {"creuser/terre": 2.0})
	var from: String = catalog.world_folder(made.id)
	for name in [Store.PLAYER_FILE, Store.OBJECTS_FILE, "animaux.bin", "zones/zone_0_0_0.bin", "eau/lacs.json", "eau/cases.json", "plus_tard/nouveau.bin"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(from.path_join(name).get_base_dir()))
		var file := FileAccess.open(from.path_join(name), FileAccess.WRITE)
		file.store_string("contenu de " + name)
		file.close()
	var before := files_of(from)
	var original: Dictionary = catalog.find_world(made.id)
	var copy: Dictionary = catalog.duplicate_world(made.id)
	var again := Catalog.new(folder.path_join("copie.json"))
	var read: Dictionary = again.find_world(copy.id)
	var same := true
	for key: String in original:
		if key in Catalog.OWN_KEYS:
			same = same and copy[key] != original[key] or key == "created"
		else:
			same = same and read.get(key) == original[key]
	check(same and read.game_mode == Catalog.GAME_SURVIVAL and read.day_length == "60" and read.rules == {"creuser/terre": 2.0}, "the copy keeps every setting, read again from the disk")
	var copied := files_of(again.world_folder(copy.id))
	var whole := copied.keys().size() == before.keys().size()
	for name: String in before:
		if not name in Catalog.OWN_FILES:
			whole = whole and copied.get(name) == before[name]
	check(whole and copied.size() == 9, "the copy keeps every file: %s" % [copied.keys()])
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(again.world_folder(copy.id).path_join(Store.BASE_FILE)))
	check(base.id == copy.id and base.nom == "Origine (copie)" and base.regles == {"creuser/terre": 2.0} and base.mode_de_jeu == "survival" and base.duree_jour == "60", "its own monde.json, with the settings")
	check(files_of(from) == before and catalog.find_world(made.id) == original, "the original world is untouched")
	check(catalog.duplicate_world(made.id).name == "Origine (copie 2)", "a second copy")
	check(not catalog.set_time_option(made.id, "day_length", "5") and not catalog.set_time_option(made.id, "day_length", "121") and not catalog.set_time_option(made.id, "day_length", "6.5") and not catalog.set_time_option(made.id, "moon_cycle", "9"), "wrong lengths of day refused")
	catalog.set_rules(made.id, {})
	check(not catalog.find_world(made.id).has("rules") and not JSON.parse_string(FileAccess.get_file_as_string(from.path_join(Store.BASE_FILE))).has("regles"), "nothing changed any more: nothing written")

func panel() -> Control:
	return app.commands_panel

# 0.1.2.4 (demande de l'utilisateur) : la petite flèche à droite d'un dossier : tous ses réglages sur une page.
func _see_all() -> void:
	panel().open_folder("joueur")
	check(panel().all_arrows.keys() == ["monde", "joueur", "joueur/creuser", "joueur/bois", "joueur/recolter", "joueur/feu"] and not panel().tabs.has("joueur/tout"), "an arrow for the folders with settings, not for Ouvrir nor a page alone; no « Tous les temps » folder")
	panel().open_folder("monde")
	check(panel().all_arrows.keys() == ["monde", "monde/temps", "monde/regles", "joueur"], "sub-folders too")
	panel().all_arrows.joueur.pressed.emit()
	await frames(2)
	var page: Control = panel().rules_page
	check(panel().showing_all and panel().folder == "joueur" and page.rows[0].key == Rules.ALL_TIMES and page.rows.size() == Rules.pages("joueur").values().reduce(func(sum: int, each: Dictionary) -> int: return sum + each.get("rows", []).size(), 0), "the arrow of Réglages du joueur: every setting, all times first")
	check(panel().crumbs.values().back().text == "Tout voir" and panel().all_arrows.joueur.button_pressed, "the path says it, the arrow is lit")
	page.fields[Rules.ALL_TIMES].text = "200 %"
	page._commit(Rules.row_of(Rules.ALL_TIMES))
	check(page.results["bois/couper"].text == "→ 5 s" and page.results["creuser/terre"].text == "→ 1,2 s", "a factor shows in every part at once")
	page.reset_all.pressed.emit()
	check(Rules.stored.is_empty() and page.results["bois/couper"].text == "", "« Tout d'origine »: every part")
	check(panel().back() and panel().folder == "joueur" and not panel().showing_all and panel().back() and panel().folder == "", "back: the folder, then up")
	panel().open_folder("monde")
	panel().all_arrows["monde/temps"].pressed.emit()
	await frames(2)
	check(is_instance_valid(panel().sources.monde.time_page) and panel().sources.monde.time_page.is_visible_in_tree() and panel().rules_page.fields.has("temps/journee") and not panel().rules_page.fields.has("degats/chute"), "Temps: the clock and the days, nothing else")
	# La liste de gauche : les deux derniers niveaux, et un bouton pour remonter.
	panel().open_folder("monde/temps/journees")
	check(panel().tabs.keys() == ["monde/temps", "monde/temps/heure", "monde/temps/journees", "monde/regles", "monde/copier"] and panel().column_back.text == "← Attributs du monde", "third level: only the last two in the list")
	check(not (panel().tabs["monde/temps"].get_parent_control().get_parent_control().get_parent_control() as Node).is_ancestor_of(panel().column_back) and panel().column_back.is_visible_in_tree(), "its button is outside the list: it never scrolls away")
	panel().column_back.pressed.emit()
	check(panel().tabs.keys() == ["monde", "monde/temps", "monde/regles", "monde/copier", "joueur", "ouvrir"] and panel().column_back == null and panel().folder == "monde/temps/journees" and is_instance_valid(panel().rules_page), "its button: the two levels before; the page stays")
	panel().open_folder("joueur/fabriquer")
	check(panel().tabs.has("monde") and panel().column_back == null, "two levels: no button")
	check(not panel().open_folder("ouvrir", true) and not panel().open_folder("joueur/fabriquer", true), "nothing to show at once: refused")

# 0.1.2.5 (#435) : un outil suit le temps à la main tant qu'il n'est pas réglé lui-même ; ↻ : il la suit de nouveau.
func _tools() -> void:
	panel().open_folder("joueur/creuser", true)
	var page: Control = panel().rules_page
	var hand: Dictionary = Rules.row_of("creuser/terre")
	var pick: Dictionary = Rules.row_of("creuser/pioche_pierre/terre")
	page.change(hand, 1.2)
	check(page.fields[pick.key].text == "0,6 s" and page.resets[pick.key].disabled and not Rules.stored.has(pick.key), "the hand twice slower: the pickaxe follows, not set itself")
	page.change(pick, 0.3)
	check(page.fields[pick.key].text == "0,3 s" and not page.resets[pick.key].disabled and Rules.stored.has(pick.key), "the pickaxe set to its original time: kept, it no longer follows")
	page.change(hand, 2.0)
	page.change(Rules.row_of("creuser/tout"), 0.5)
	check(page.fields[pick.key].text == "0,3 s" and page.results[pick.key].text == "→ 0,15 s" and page.results[hand.key].text == "→ 1 s", "the factor of the folder: hand and tools")
	page.resets[pick.key].pressed.emit()
	check(page.fields[pick.key].text == "1 s" and not Rules.stored.has(pick.key), "↻: it follows the hand again")
	Rules.enter({"creuser/terre": 1.2, "creuser/pioche_pierre/terre": 0.3}, true)
	check(Rules.stored.size() == 2 and is_equal_approx(Rules.tool_time(pick.key, 0.3, hand.key, 0.6), 0.3), "read again: the tool stays set")
	Rules.wake(false)
	check(Rules.tool_time(pick.key, 0.3, hand.key, 0.6) == 0.3 and Rules.time(hand.key, 0.6) == 0.6, "asleep: the original times")
	Rules.wake(true)
	page.refresh()
	page.reset_all.pressed.emit()
	check(Rules.stored.is_empty(), "« Tout d'origine »: tools too")

func _in_game() -> void:
	var made: Dictionary = app.catalog.create_world("Réglé", "73")
	var other: Dictionary = app.catalog.create_world("Autre", "5")
	app.catalog.set_game_mode(made.id, Catalog.GAME_CREATIVE)
	app.open_world(made.id)
	world = app.active_world
	await frames(20)
	app.open_commands()
	var every := true
	for id: String in panel().folders:
		every = every and panel().open_folder(id)
		await frames(1)
	check(every, "every page opens")
	await _see_all()
	_tools()
	panel().open_folder("joueur/creuser/main")
	var page: Control = panel().rules_page
	var row: Dictionary = Rules.row_of("creuser/terre")
	check(page.fields["creuser/terre"].text == "0,6 s" and page.resets["creuser/terre"].disabled and page.find_children("*", "Label", true, false).any(func(label: Label) -> bool: return label.text == "D'origine : 0,6 s"), "the original value is written, even when nothing is changed")
	page.steps["creuser/terre"][2].pressed.emit()
	check(page.fields["creuser/terre"].text == "0,7 s" and is_equal_approx(world.dig_seconds(SmoothTerrain.DIRT), 0.7) and is_equal_approx(world.dig_origin(SmoothTerrain.DIRT), 0.6) and not page.resets["creuser/terre"].disabled, "+: 0.7 s at once in the game; the wear still follows the original time")
	page.fields["creuser/terre"].text = "1,5"
	page._commit(row)
	page.fields["creuser/tout"].text = "50"
	page._commit(Rules.row_of("creuser/tout"))
	check(page.results["creuser/terre"].text == "→ 0,75 s" and is_equal_approx(world.dig_seconds(SmoothTerrain.DIRT), 0.75), "typed; the factor shows the real time: " + page.results["creuser/terre"].text)
	page.fields["creuser/terre"].text = "abc"
	page._commit(row)
	check(page.fields["creuser/terre"].text == "1,5 s", "not a number: the value before")
	page.fields["creuser/terre"].text = "0"
	page._commit(row)
	check(page.fields["creuser/terre"].text == "0,1 s", "0: the shortest time")
	var before: float = Rules.value("creuser/tout", 1.0)
	page.steps["creuser/tout"][3].pressed.emit()
	page.steps["creuser/tout"][1].pressed.emit()
	page.steps["creuser/terre"][3].pressed.emit()
	check(page.fields["creuser/tout"].text == "59 %" and page.fields["creuser/terre"].text == "1,1 s" and page.steps["creuser/tout"].map(func(button: Button) -> String: return button.text) == ["−10 %", "−1 %", "+1 %", "+10 %"] and page.steps["creuser/terre"].map(func(button: Button) -> String: return button.text) == ["−1", "−0,1", "+0,1", "+1"], "two steps on each side: %s, %s" % [page.fields["creuser/tout"].text, page.fields["creuser/terre"].text])
	page.change(Rules.row_of("creuser/tout"), before)
	page.resets["creuser/terre"].pressed.emit()
	check(page.fields["creuser/terre"].text == "0,6 s" and not Rules.stored.has("creuser/terre"), "↻: the original value")
	check(not app.catalog.find_world(made.id).has("rules"), "not written at each click")
	await create_timer(app.SPEED_SAVE_DELAY + 0.3, true).timeout
	check(app.catalog.find_world(made.id).get("rules") == {"creuser/tout": 0.5}, "saved a little later, only what is changed")
	# La durée d'une journée : le même réglage que dans Paramètres → Monde.
	panel().open_folder("monde/temps/journees")
	page = panel().rules_page
	page.fields["temps/journee"].text = "60"
	page._commit(Rules.row_of("temps/journee"))
	check(world.day_minutes == 60 and app.catalog.find_world(made.id).day_length == "60" and page.fields["temps/journee"].text == "60 min", "length of a day: 60 minutes, the world's own setting")
	# Copier vers un autre monde.
	panel().open_folder("monde/copier")
	var copying: Control = panel().sources.monde.copy_page
	check(copying.world_buttons.keys() == [other.id] and not copying.confirm_button.visible and copying.title.text.contains("2 réglages"), "the other worlds only: " + copying.title.text)
	copying.world_buttons[other.id].pressed.emit()
	check(copying.confirm_button.visible and not app.catalog.find_world(other.id).has("rules"), "first the world, then a confirmation")
	copying.confirm_button.pressed.emit()
	var target: Dictionary = app.catalog.find_world(other.id)
	check(target.get("rules") == {"creuser/tout": 0.5} and target.day_length == "60" and not target.has("game_mode"), "copied, and only the settings of the panel")
	# Survie : ils dorment ; mode développeur : ils reviennent.
	world.creative_used = false
	world.set_game_mode(Catalog.GAME_SURVIVAL)
	check(is_equal_approx(world.dig_seconds(SmoothTerrain.DIRT), 0.6) and Rules.stored.size() == 1, "Survie: asleep, not lost")
	world.developer_mode = true
	check(is_equal_approx(world.dig_seconds(SmoothTerrain.DIRT), 0.3), "developer mode: awake")
	world.developer_mode = false
	world.set_game_mode(Catalog.GAME_CREATIVE)
	check(is_equal_approx(world.dig_seconds(SmoothTerrain.DIRT), 0.3), "Créatif: awake")
	app.leave_commands()
	Rules.put("creuser/tout", 2.0)
	app.return_to_worlds()
	check(app.catalog.find_world(made.id).rules == {"creuser/tout": 2.0} and Rules.stored.is_empty(), "leaving saves, and leaves nothing behind")
	app.open_world(made.id)
	await frames(5)
	check(is_equal_approx(app.active_world.dig_seconds(SmoothTerrain.DIRT), 1.2), "opened again: still there")
	app.return_to_worlds()
	app.open_world(other.id)
	await frames(2)
	check(is_equal_approx(app.active_world.dig_seconds(SmoothTerrain.DIRT), 0.3) or app.active_world.game_mode != Catalog.GAME_CREATIVE, "each world its own settings")
	app.return_to_worlds()
