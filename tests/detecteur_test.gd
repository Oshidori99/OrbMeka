extends SceneTree
# 0.0.9.9 (#335) : le détecteur d'objets (O + D) : coche verte ou croix rouge (avec sa raison) selon la dernière
# fabrication choisie (F), infos complètes d'un bois visé, « Bon pour » des détails, touche, carnet, sauvegarde.
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const Detector = preload("res://scripts/items/object_detector.gd")
const CraftingUI = preload("res://scripts/items/crafting_ui.gd")
const Controls = preload("res://scripts/menus/controls.gd")
const Carnet = preload("res://scripts/items/carnet.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	Essais.du_test("detecteur")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _run() -> void:
	# Règles : les mêmes que l'écran de fabrication.
	check(Detector.ROLES == CraftingUI.ROLES, "same roles as the crafting screen")
	var spear := {"objet": "branche", "essence": 1, "epaisseur": 3.0, "fin": 2.2, "longueur": 1.4, "age": 2, "souplesse": 4}
	check(Detector.judge("epieu", "", spear).get("ok", false), "a long straight hazel branch: green tick for the spear")
	var short := spear.duplicate()
	short.longueur = 0.7
	var verdict := Detector.judge("epieu", "", short)
	check(not verdict.get("ok", true) and verdict.raison == "trop court : 70 cm, il faut 90 cm", "too short: red cross and its reason (%s)" % verdict.get("raison", ""))
	var bent := spear.duplicate()
	bent.tordue = 1
	check(Detector.judge("epieu", "", bent).raison.begins_with("tordu"), "bent: refused for the spear")
	var rotten := spear.duplicate()
	rotten.pourrie = 1
	check(Detector.judge("epieu", "", rotten).raison == "pourri", "rotten: refused")
	var log := {"objet": "tronc", "essence": 0, "epaisseur": 6.0, "fin": 4.5, "longueur": 0.6}
	check(Detector.judge("epieu", "", log).raison.begins_with("trop court") and Detector.judge("gourdin", "", log).ok, "a short log: not a spear, a club")
	check(Detector.judge("epieu", "", {"objet": "tronc", "essence": 1, "epaisseur": 4.4, "fin": 4.2, "longueur": 1.5}).ok, "a long straight stick of 4.4 cm: a spear (0.0.9.58)")
	check(Detector.judge("epieu", "", {"objet": "pomme"}).is_empty(), "an apple: nothing to say for the spear")
	check(Detector.judge("tailler", "hache", {"objet": "caillou_silex", "taille": 4}).ok and Detector.judge("tailler", "hache", {"objet": "caillou_silex", "taille": 2}).raison == "taille 2 : il faut 3 à 5" and Detector.judge("tailler", "eclat", {"objet": "caillou_silex", "taille": 2}).ok, "stones: knapping sizes (head 3 to 5, flake 2 to 5)")
	check(Detector.judge("tailler", "hache", {"objet": "caillou", "taille": 2}).ok, "any pebble strikes")
	check(Detector.judge("torche", "", {"objet": "fibre_lin"}).ok and not Detector.judge("torche", "", {"objet": "ficelle_lin"}).ok, "torch: fibres for the wick, not strings")
	check(not Detector.judge("assembler", "", spear).ok and Detector.judge("assembler", "", spear).raison.contains("Fendre"), "assemble: a branch must be split first")
	check(Detector.action_name("tailler", "eclat") == "Éclat" and Detector.action_name("epieu") == "Épieu" and Detector.action_name("fendre") == "Fendre", "names of the judged crafting")
	# Infos d'un bois et « Bon pour ».
	var info := Detector.wood_info(spear)
	check(info == "140 cm · 3 → 2,2 cm · souple · jeune · vert", "wood info: length, thickness, suppleness, age, state (%s)" % info)
	check(Detector.wood_info({"objet": "caillou"}).is_empty(), "no wood info for a pebble")
	var lines: Array = Inventory.detail_lines(spear)
	check(lines.has("Bon pour : épieu"), "details: what the wood is good for (%s)" % " | ".join(lines))
	var made := {"objet": "epieu", "essence": 1, "epaisseur": 3.0, "longueur": 1.4, "age": 2, "souplesse": 4}
	var weapon: Array = Inventory.detail_lines(made)
	check(weapon.has("Bois : noisetier") and weapon.any(func(line): return str(line).begins_with("Souplesse")) and weapon.any(func(line): return str(line).begins_with("Âge")), "spear details: its wood, suppleness and age (%s)" % " | ".join(weapon))
	# Touche, carnet.
	check(Controls.ACTIONS.detector.default.key == KEY_O and Controls.ACTIONS.detector.default.second.key == KEY_D and Controls.GROUPS.Inventaire.has("detector"), "O + D: the detector, in Contrôles → Inventaire")
	check(Carnet.node("detecteur").get("touches", "") == "O + D" and Carnet.node("detecteur").parent == "fabrication" and Carnet.place_of(Carnet.node("detecteur")) == Carnet.place_of(Carnet.node("fabrication")) + Vector2(1.0, 0.0), "notebook: Détecteur right after Fabrication")
	var own: Vector2 = Carnet.place_of(Carnet.node("detecteur"))
	check(Carnet.NODES.filter(func(entry): return entry.onglet in ["", Carnet.node("detecteur").onglet] and Carnet.place_of(entry) == own).size() == 1, "notebook: the Détecteur box has its own place in its tab")
	# Dans le monde : un rejet visé, la marque et sa raison ; allumé et éteint, enregistré.
	const SEED := 1864659616
	var folder := "res://.godot/essais/tests/detecteur/test-detecteur"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	world.generation_options = Generation.defaults()
	world.terrain_seed = SEED
	world.save_folder = folder
	root.add_child(world)
	world.player.set_physics_process(false)
	world.toggle_detector()
	check(not world.detector_on and world.notice.contains("(F)"), "no crafting chosen yet: a short message (%s)" % world.notice)
	world.remember_crafting("epieu", "")
	world.toggle_detector()
	check(world.detector_on and world.notebook.is_done("detecteur"), "a crafting chosen: O + D turns it on, notebook ticked")
	var forest: Dictionary = world.terrain.forests()[0]
	var forest_zone := Vector2i(floori(forest.center.x / 8.0), floori(forest.center.y / 8.0))
	var shoot_zone := Vector2i(999999, 0)
	for x in range(-30, 30):
		for z in range(-30, 30):
			if shoot_zone.x == 999999 and not world.terrain.hazel_shoots_in_zone(forest_zone + Vector2i(x, z)).is_empty():
				shoot_zone = forest_zone + Vector2i(x, z)
	var target := shoot_zone if shoot_zone.x != 999999 else forest_zone
	world.player.global_position = Vector3(target.x * 8.0 + 4.0, 40.0, target.y * 8.0 + 4.0)
	world.update_terrain_view(true, target)
	world.finish_terrain()
	world._refresh_sticks()
	while world._process_one_stick_column():
		pass
	var shoots: Array = get_nodes_in_group("shoots")
	check(not shoots.is_empty(), "shoots near the player")
	if not shoots.is_empty():
		var shoot: Node3D = shoots[0]
		var hit := {"collider": shoot, "position": shoot.global_position + Vector3.UP * 0.3}
		var eye: Vector3 = world.player.camera.global_position - world.player.global_position
		world.player.global_position = shoot.global_position + Vector3(1.0, 0.3, 0.0) - eye
		var value: Dictionary = world.looked_value(hit)
		check(value.get("rejet", 0) == 1 and value == world.shoot_item(shoot.get_meta("shoot")), "an aimed shoot: judged as the stick it would give")
		var expected := Detector.judge("epieu", "", value)
		check(not expected.is_empty(), "the detector says something about a shoot for the spear")
		# L'affichage : la marque et la raison d'une croix, les infos du bois.
		world.looked_label.text = "Rejet de noisetier"
		world.looked_info.text = Detector.wood_info(value)
		check(world.looked_mark is Detector.Mark and world.looked_box.is_ancestor_of(world.looked_mark) and world.looked_box.is_ancestor_of(world.looked_info) and world.looked_box.is_ancestor_of(world.looked_reason), "mark, info and reason next to what is aimed")
	# Une branche d'arbre debout : le bois qu'on aurait en la cassant là où l'on vise.
	var standing: Node3D = null
	for tree: Node in get_nodes_in_group("trees"):
		if tree is Node3D and tree.has_meta("kind") and not world._tree_is_lying(tree):
			standing = tree
			break
	check(standing != null, "a standing tree near the player")
	if standing != null:
		var Parts = load("res://scripts/nature/tree_parts.gd")
		var pieces: Array = Parts.skeleton(int(standing.get_meta("kind")), int(standing.get_meta("size", 3)), int(standing.get_meta("form", 0))).pieces
		var number := pieces.size() - 1
		var branch: Dictionary = world._aimed_wood_value({"tree": standing, "piece": number, "t": 0.0})
		check(branch.get("objet", "") in ["branche", "tronc"] and float(branch.get("longueur", 0.0)) > 0.0 and float(branch.get("epaisseur", 0.0)) > 0.0 and branch.has("souplesse") and branch.has("age"), "a tree branch: length, thickness, suppleness and age of the wood it would give (%s)" % Detector.wood_info(branch))
		check(world._aimed_wood_value({"tree": standing, "piece": number, "t": 0.0}) == branch, "same aim, same wood (kept)")
	# 0.0.9.15 (#353, demande de l'utilisateur) : sous chaque objet qui manque dans F, un bouton « Trouver » : le détecteur
	# cherche cet objet-là ; la ligne dit les détails de ce qu'il faut.
	var stick := {"objet": "branche", "essence": 1, "epaisseur": 3.0, "fin": 2.6, "longueur": 1.4}
	check(Detector.judge("epieu", "", stick, "hampe").get("ok", false) and Detector.judge("epieu", "", stick, "eclat").is_empty() and Detector.judge("epieu", "", {"objet": "branche", "epaisseur": 3.0, "fin": 2.6, "longueur": 0.5}, "hampe").get("raison", "").contains("trop court"), "one item searched (the spear's long branch): judged for it alone")
	for place in world.inventory.carried_places():
		world.inventory.put(place[0], place[1], {})
	world.set_game_mode("survival")
	world.open_crafting()
	world.crafting_ui.action = "epieu"
	world.crafting_ui.refresh()
	check(world.crafting_ui.find_buttons.has("hampe") and world.crafting_ui.find_buttons.has("eclat"), "F, spear, nothing in hand: a « Trouver » button under each missing item")
	var shown_lines: Array = world.crafting_ui.choice_box.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	check(shown_lines.any(func(text: String) -> bool: return text.contains("2 à 4,5 cm") and text.contains("90 cm")), "the line says what is needed (thickness, length)")
	world.crafting_ui.find_buttons.hampe.pressed.emit()
	check(world.detector_on and world.detector_action == "epieu" and world.detector_role == "hampe" and not world.crafting_open and world.detector_name().contains("longue branche"), "« Trouver » : the detector looks for the long branch, F closed (%s)" % world.detector_name())
	# 0.0.9.19 (#361, demande de l'utilisateur) : de retour en jeu, un court texte en bas tant que dure la recherche (où le
	# trouver, comment le faire) avec « O + D : arrêter » ; O + D l'arrête, le texte disparaît.
	world._update_find_bar()
	check(world.find_bar.visible and world.find_label.text.contains("O + D : arrêter") and world.find_label.text.length() > 30 and Detector.FIND_HINTS.has("hampe"), "the search text at the bottom: %s" % world.find_label.text)
	check(Detector.ROLES.values().all(func(list: Array) -> bool: return list.all(func(role) -> bool: return Detector.FIND_HINTS.has(role))), "each searched item (every crafting) has its short hint")
	world.save_now()
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("joueur.json")))
	check(saved.get("detecteur", {}).get("action", "") == "epieu" and saved.detecteur.get("allume", false) and saved.detecteur.get("role", "") == "hampe", "saved in joueur.json (with the item searched)")
	world.remember_crafting("gourdin", "")
	check(world.detector_role.is_empty(), "another crafting chosen: the detector judges all its items again")
	world.toggle_detector()
	check(not world.detector_on, "O + D again: off")
	world._update_find_bar()
	check(not world.find_bar.visible and world.find_hint_text().is_empty(), "O + D: the search text is gone")
	root.remove_child(world)
	world.free()
	_remove(ProjectSettings.globalize_path(folder))
	print("RESULT: %d detecteur checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _remove(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for name in dir.get_directories():
		_remove(path.path_join(name))
	for name in dir.get_files():
		dir.remove(name)
	DirAccess.remove_absolute(path)
