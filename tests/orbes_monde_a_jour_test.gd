extends SceneTree
# 0.1.4.1 (#530) : « Mettre à jour ce monde » : le nouveau monde de Survie complète ses orbes de retour jusqu'à 2 (world_survival.gd : give_start_orbs), en comptant
# tout ce qui est ramené : mains, poches, sacs portés ou enlevés pleins, et ce qui est tombé par terre. Compté à l'ouverture, dans les fichiers, et rouvert.
# L'attente du cadeau de Nekoshi suit. L'ancien monde : identique octet par octet. Tout dans un dossier d'essai.
const Essais = preload("res://tools/essais.gd")
const Update = preload("res://scripts/world/world_update.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Shelves = preload("res://scripts/world/world_shelves.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const ReturnOrb = preload("res://scripts/items/return_orb.gd")
const ORB := {"objet": ReturnOrb.ID, "pile": [{}]}
const ORBS := {"objet": ReturnOrb.ID, "pile": [{}, {}]}
const NET := {"objet": "sac_filet", "lien": 1, "rangees": 10, "bretelle": 0, "poids": 90.0, "solidite": 61.0}
var checks := 0
var failures := 0
var trial := ""
var app: Control
var catalog: RefCounted

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func write(path: String, data: Variant) -> void:
	if not Essais.dedans(path, trial):
		check(false, "« %s » is in the trial folder" % path)
		return
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "\t"))
	file.close()

func read(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func cells(count: int, values: Dictionary) -> Array:
	var result := []
	result.resize(count)
	for index: int in values:
		result[index] = values[index]
	return result

func file_prints(folder: String) -> Dictionary:
	var result := {}
	for name in DirAccess.get_files_at(folder):
		result[name] = [FileAccess.get_md5(folder.path_join(name)), FileAccess.get_modified_time(folder.path_join(name))]
	return result

# Un ancien monde : ses fichiers comme le jeu les laisse.
func _old(name: String, mode: String, store: Dictionary, player := {}, stored := {}) -> Dictionary:
	var item: Dictionary = catalog.create_world(name, "75")
	catalog.set_game_mode(item.id, mode)
	var whole := {"grille": cells(50, {}), "barre": cells(10, {}), "main": 0}.merged(store, true)
	write(catalog.world_folder(item.id).path_join("joueur.json"), {"format": 1, "position": [1.0, 2.0, 3.0], "regard_horizontal": 0.0, "regard_vertical": 0.0, "orbes_depart": true,
		"inventaire": {"format": 4, ("survie" if mode == "survival" else "creatif"): whole}}.merged(player, true))
	write(catalog.world_folder(item.id).path_join("objets.json"), {"format": 1, "sacs_contenus": stored, "objets_au_sol": []})
	return catalog.find_world(item.id)

# Mis à jour, dans ce mode de jeu ; rend le nouveau monde.
func _update(old: Dictionary, mode: String) -> Dictionary:
	var from: String = catalog.world_folder(old.id)
	catalog.carrying = {"settings": Update.settings(old, from).merged({"game_mode": mode}, true), "write": func(to: String) -> String: return Update.write(old, from, to)}
	return catalog.create_world(old.name + " (nouveau)", "75")

func _open(id: String) -> Node:
	app.open_world_loading(id)
	app.finish_loading()
	return app.active_world

func _close() -> void:
	app.return_to_worlds()
	await process_frame

# [sur soi (mains, poches, sacs), par terre] : les orbes d'un monde ouvert.
func _here(world: Node) -> Array:
	var carried := 0
	for area: String in ["bar", "sac", "grid"]:
		for index in range(world.inventory.size_of(area)):
			if ReturnOrb.is_orb(world.inventory.item(area, index)):
				carried += maxi(Inventory.count(world.inventory.item(area, index)), 1)
	for slots: Array in Inventory.stored_bags.values():
		for value: Dictionary in slots:
			if ReturnOrb.is_orb(value):
				carried += Inventory.count(value)
	return [carried, world.ground.entries.filter(func(entry: Dictionary) -> bool: return ReturnOrb.is_orb(entry.item)).size()]

# Les orbes écrites dans un fichier du monde, où qu'elles soient.
func _written(data: Variant) -> int:
	if data is Dictionary and data.get("objet") is String and data.objet == ReturnOrb.ID:
		return data.pile.size() if data.get("pile") is Array else int(data.get("nombre", 1))
	var total := 0
	for part: Variant in data.values() if data is Dictionary else (data if data is Array else []):
		total += _written(part)
	return total

func _in_files(folder: String) -> int:
	return _written(read(folder.path_join("joueur.json"))) + _written(read(folder.path_join("objets.json")))

# old, mis à jour en « mode » : « carried » orbes sur soi et « ground » par terre à l'ouverture, dans les fichiers, et à la réouverture.
func _case(label: String, old: Dictionary, mode: String, carried: int, ground: int) -> Dictionary:
	var from: String = catalog.world_folder(old.id)
	var before := file_prints(from)
	var made := _update(old, mode)
	var folder: String = catalog.world_folder(made.id)
	var world := _open(made.id)
	var there := _here(world)
	check(there == [carried, ground], "%s: %d on you and %d on the ground (%s)" % [label, carried, ground, there])
	check(_in_files(folder) == carried + ground and read(folder.path_join("joueur.json")).get(Update.GIVEN) == true and not FileAccess.file_exists(folder.path_join(Update.CARRIED_FILE)), "%s: already in its files, not one more (%d)" % [label, _in_files(folder)])
	await _close()
	there = _here(_open(made.id))
	check(there == [carried, ground], "%s: closed and opened again: the same (%s)" % [label, there])
	await _close()
	check(_in_files(folder) == carried + ground and file_prints(from) == before, "%s: the old world is the same, byte for byte" % label)
	return made

func _run() -> void:
	root.size = Vector2i(1280, 720)
	trial = ProjectSettings.globalize_path(Essais.du_test("orbes_monde_a_jour"))
	write(trial.path_join("instance.json"), {"version": Catalog.WorldMetadata.game_version(), "rangement": 1})
	catalog = Shelves.open(trial.path_join("worlds.json"))
	app = load("res://scenes/main.tscn").instantiate()
	app.settings = Settings.new(trial.path_join("reglages.json"))
	app.catalog = catalog
	root.add_child(app)
	current_scene = app
	app._world_asked = true
	await process_frame
	await _check_counts()
	await _check_untouched()
	await _check_gift()
	check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "verification never captures pointer")
	root.remove_child(app)
	app.free()
	await process_frame
	print("RESULT: %d orbs of an updated world checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _check_counts() -> void:
	var made := await _case("none brought", _old("Aucune", "survival", {"barre": cells(10, {0: {"objet": "terre", "nombre": 1}})}), "survival", 1, 1)
	# La neuve attend près du départ, comme dans un monde ordinaire ; celle qu'on ramène est la première.
	made = await _case("one in a pocket", _old("Une", "survival", {"barre": cells(10, {2: ORB})}), "survival", 1, 1)
	var world := _open(made.id)
	var spot: Vector3 = world.spawn_position() + ReturnOrb.RESERVE_OFFSET
	var reserve: Array = world.ground.entries.filter(func(entry: Dictionary) -> bool: return ReturnOrb.is_orb(entry.item))
	check(reserve.size() == 1 and Vector2(reserve[0].position.x - spot.x, reserve[0].position.z - spot.z).length() < 0.3, "one in a pocket: the new one waits near the start")
	await _close()
	await _case("one in a hand, one in a pocket", _old("Deux", "survival", {"barre": cells(10, {0: ORB, 3: ORB})}), "survival", 2, 0)
	await _case("three", _old("Trois", "survival", {"barre": cells(10, {0: ORB, 2: ORB, 3: ORB})}), "survival", 3, 0)
	# Un sac porté, et un sac enlevé plein, en main.
	await _case("one in a worn bag, one in a full bag taken off", _old("Sacs", "survival", {"sacs": [NET, null], "barre": cells(10, {0: {"objet": "sac_filet", "pile": [{"sac_id": 1, "lien": 1, "rangees": 10, "bretelle": 0, "poids": 90.0}]}, 6: ORB})},
		{}, {"1": [ORB, {}, {}, {}]}), "survival", 2, 0)
	# Tout est plein : les deux orbes, dans une case qui n'existe plus (celle d'un sac qu'on n'a pas), tombent aux pieds.
	var full := {"objet": "caillou", "pile": [{"taille": 6, "poids": 2400.0}]}
	var pocket := {"objet": "caillou", "pile": [{"taille": 1, "poids": 240.0}]}
	await _case("two that do not fit", _old("Plein", "survival", {"barre": cells(10, {0: full, 1: full, 2: pocket, 3: pocket, 4: pocket, 5: pocket, 7: ORB, 8: ORB})}), "survival", 0, 2)
	# Ouvert en Créatif : la marque « orbes_depart » sans orbe reçue.
	await _case("an old world opened in Creative, none", _old("Créatif", "creative", {"grille": cells(50, {4: ORBS})}), "survival", 1, 1)
	await _case("an old world opened in Creative, one in the bar", _old("Créatif une", "creative", {"barre": cells(10, {2: ORB})}), "survival", 1, 1)
	# Le nouveau en Créatif : jamais d'orbe neuve, comme avant.
	await _case("the new one in Creative", _old("Vers Créatif", "survival", {"barre": cells(10, {2: ORB})}), "creative", 1, 0)

# Déjà mis à jour (0.1.4) : rien n'y change, trop d'orbes ou aucune. Un monde ordinaire : ses deux orbes, une fois.
func _check_untouched() -> void:
	for amount: int in [4, 0]:
		var before := _old("Déjà %d" % amount, "survival", {"barre": cells(10, {2: ORB, 3: ORB, 4: ORB, 5: ORB} if amount == 4 else {})}, {Update.GIVEN: true})
		var there := _here(_open(before.id))
		check(there == [amount, 0], "already updated, %d orbs: left as it is (%s)" % [amount, there])
		await _close()
		check(_in_files(catalog.world_folder(before.id)) == amount, "already updated, %d orbs: its files too" % amount)
	var ordinary: Dictionary = catalog.create_world("Ordinaire", "75")
	catalog.set_game_mode(ordinary.id, "survival")
	for turn: String in ["new", "opened again"]:
		var there := _here(_open(ordinary.id))
		check(there == [1, 1], "an ordinary Survival world, %s: two orbs, once (%s)" % [turn, there])
		await _close()

# --- Le cadeau de Nekoshi ---

func _check_gift() -> void:
	var now := Time.get_unix_time_from_system()
	var given := now - 3600.0
	var old := _old("Cadeau", "survival", {}, {"brioche": {"tapes": 2, "tapes_a": 300.0, "eclairs": 1, "eclair_a": 310.0, "cadeau_reel": given}})
	var from: String = catalog.world_folder(old.id)
	var before := file_prints(from)
	var made := _update(old, "survival")
	var folder: String = catalog.world_folder(made.id)
	check(absf(read(folder.path_join(Update.CARRIED_FILE)).get(Update.GIFT, 0.0) - given) < 0.01, "a gift one hour ago waits with the inventory, even when it is empty")
	for turn: String in ["given", "opened again"]:
		var world := _open(made.id)
		check(absf(world.gift_at - given) < 0.01 and not world.gift_ready(1.0), "%s: the wait goes on" % turn)
		check(world.celeste_taps == 0 and world.celeste_bolts == 0, "%s: the taps counted in the old world's time do not come" % turn)
		if turn != "given":
			world.gift_at -= 11.5 * 3600.0
			check(world.gift_ready(1.0), "twelve hours after the last one: ready")
			world.gift_at = given
		await _close()
	check(absf(read(folder.path_join("joueur.json")).brioche.cadeau_reel - given) < 0.01 and file_prints(from) == before, "kept in joueur.json, the old world unchanged")
	# Jamais de cadeau, ou un nombre abîmé : rien n'attend, jamais une erreur.
	for wrong: Variant in [null, {}, 5, {"cadeau_reel": 0.0}, {"cadeau_reel": "hier"}, {"cadeau_reel": INF}, {"cadeau_reel": NAN}, {"cadeau_reel": -4.0}]:
		check(Update.gift_time(wrong) <= 0.0, "no gift time in %s" % [wrong])
	var never := _old("Jamais", "survival", {"barre": cells(10, {0: ORB})}, {"brioche": {"cadeau_reel": 0.0}})
	check(not Update.read(never, catalog.world_folder(never.id)).has(Update.GIFT), "never a gift: nothing written")
	made = _update(never, "survival")
	check(_open(made.id).gift_ready(1.0), "never a gift: ready at once, as in a new world")
	await _close()
