extends SceneTree
# 0.0.7.2 : inventaire (5 × 10 et barre de 10), objet en main, Créatif (catégories, tout ouvert) et Survie
# (seulement les 4 cases de droite de la barre), touche O + I, Échap, sauvegarde dans joueur.json.
const Essais = preload("res://tools/essais.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Store = preload("res://scripts/world/world_store.gd")
const Controls = preload("res://scripts/menus/controls.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const ItemIcons = preload("res://scripts/items/item_icons.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	Essais.du_test("inventory")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func action(app: Control, name: String) -> void:
	var event := InputEventAction.new()
	event.action = name
	event.pressed = true
	app._menu_shortcut(event)

func key(world: Node, code: int) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	world.player._unhandled_input(event)

func _run() -> void:
	_data_checks()
	root.size = Vector2i(1280, 720)
	var fixture := "res://.godot/essais/tests/inventory/inventory.json"
	var settings := Settings.new(fixture)
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = settings
	app.catalog = Catalog.new(fixture + ".worlds")
	var item: Dictionary = app.catalog.create_world("Sac", "7")
	root.add_child(app)
	current_scene = app
	await process_frame
	# Contrôles : O + I, nouvelle partie Inventaire avec la molette.
	check(Controls.GROUPS.has("Inventaire") and Controls.GROUPS.Inventaire == ["inventory", "crafting", "detector", "animal_card", "compass_next", "notebook", "map", "waypoint", "open_bag", "block_previous", "block_next", "pick_up", "choose_destination", "choose_bar_container", "pick_aimed", "gather", "throw", "delete_item", "show_details"] and not "block_next" in Controls.GROUPS.Blocs, "Contrôles: Inventaire part with O + I, O + F (0.0.8.5), the wheel and its click (0.0.8.15), O + M (0.0.8.28), M + R (0.0.8.35), O + V (0.0.8.41)")
	check(Controls.label(Controls.default_for("inventory")) == "I" and Controls.label(Controls.default_for("brush_next")) == "Alt + B" and Controls.ACTIONS.inventory.label == "Inventaire", "Inventaire: I alone ; actions: Alt + B (0.1.1.1, #369)")
	check(not Controls.overlaps(Controls.defaults(), "gather").has("Inventaire") and Controls.conflicts(Controls.defaults()).all(func(found: Dictionary) -> bool: return not found.actions.has("inventory")), "R + I is not a conflict with I")
	app.open_world(item.id)
	await process_frame
	var world: Node3D = app.active_world
	var ui: CanvasLayer = world.inventory_ui
	check(world.find_child("SelectedBlock", true, false) == null and world.find_child("HotBar", true, false) != null, "no selected block text at the top left; hot bar shown")
	check(ui.hud_slots.size() == 10 and ui.hud_bar.visible and not ui.is_open(), "bar of 10 slots at the bottom, inventory closed")
	check(world.player.selected_type == -1 and world.held_text() == "Main vide", "new world: empty hand")
	check(not world.place_target({}, world.player.selected_type) and world.notice.contains("Rien à poser"), "nothing in hand: nothing is placed")
	# 0.1.1.1 (#369) : R tenu puis I : une poignée, l'inventaire reste fermé ; I seul (vraies touches) : ouvert, puis fermé.
	var type := func(code: int, down: bool) -> void:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event)
	type.call(KEY_R, true)
	type.call(KEY_I, true)
	check(not ui.is_open() and app.key_combos.active.has("gather"), "R held, then I: a handful, the inventory stays closed")
	type.call(KEY_I, false)
	type.call(KEY_R, false)
	type.call(KEY_I, true)
	type.call(KEY_I, false)
	check(ui.is_open(), "I alone opens the inventory")
	type.call(KEY_I, true)
	type.call(KEY_I, false)
	check(not ui.is_open(), "I again closes it")
	type.call(KEY_F, true)
	type.call(KEY_F, false)
	check(world.crafting_open, "F alone opens the crafting screen")
	type.call(KEY_F, true)
	type.call(KEY_F, false)
	check(not world.crafting_open, "F again closes it")
	# Ouvrir avec I.
	action(app, "inventory")
	check(ui.is_open() and world.inventory_open and not ui.hud_bar.visible and app.page == "playing", "O + I opens the inventory, game not paused")
	check(ui.grid_slots.size() == 50 and ui.bar_slots.size() == 10 and ui.panel.get_parent() == ui.screen, "grid of 5 × 10 and the bar of 10")
	var panel_style: StyleBoxFlat = ui.panel.get_theme_stylebox("panel")
	check(panel_style.bg_color.a < 1.0 and panel_style.bg_color.a > 0.5, "panel slightly transparent")
	var tab_names: Array = ui.tab_buttons.map(func(tab): return tab.tooltip_text)
	check(ui.creative_box.visible and tab_names == ["Matériaux naturels", "Cailloux", "Nourriture", "Outils", "Bois", "Plantes", "Objets transformés", "Équipement", "Animaux"] and ui.tab_buttons.all(func(tab): return tab.text == "" and tab.icon != null), "creative: picture tabs (0.0.8.4 : Plantes ; 0.0.8.26 : Équipement ; 0.0.8.37 : Objets transformés ; 0.0.9.3 : Animaux ; 0.0.9.6 : Fruits devient Nourriture); 0.0.9.14 : no Inventaire tab, the grid is always there")
	check(ui.tab_buttons.size() == ui.ANIMALS_TAB + 1, "Animaux is the last tab (0.0.9.14)")
	var natural: Array = ui.catalog_slots.filter(func(slot): return slot.visible).map(func(slot): return slot.item.objet)
	check(natural == ["sable", "terre", "argile", "boue", "gravier", "pierre", "calcaire", "pierre_sombre", "silex"], "natural materials listed (gravier 0.0.7.3)")
	check(ui.catalog.visible and ui.grid_box.visible and ui.survival_area.visible and ui.grid_box.get_index() < ui.survival_area.get_index() and not ui.survival_throw.visible and ui.creative_throw.visible and not ui.weight_boxes.Mains.visible, "creative (0.0.9.14, #356): the items of the tab, the 5 × 10 grid just above the hands and pockets rows (as in Survival), no weights")
	ui.show_category(1)
	check(ui.catalog_slots.filter(func(slot): return slot.visible).map(func(slot): return slot.item) == [{"objet": "caillou", "taille": 4}, {"objet": "caillou_calcaire", "taille": 4}, {"objet": "caillou_silex", "taille": 4}, {"objet": "charbon", "poids": 150.0}], "Cailloux: stone, limestone, flint, size 4, and coal (0.0.9.58)")
	ui.show_category(2)
	check(ui.catalog_slots.filter(func(slot): return slot.visible).map(func(slot): return slot.item) == [{"objet": "pomme", "taille": 2, "couleur": 1}, {"objet": "noisette"}, {"objet": "pomme_epluchee"}, {"objet": "noisette_decortiquee"}, {"objet": "epluchures_pomme"}, {"objet": "coquilles_noisette"}, {"objet": "viande_rat_demon"}, {"objet": "viande_rat_demon_cuite"}, {"objet": "filet_piranha"}, {"objet": "filet_piranha_cuit"}], "Food: a red apple of size 2, a hazelnut, peeled and shelled, peelings and shells (0.0.9.6 : meats raw and cooked)")
	# 0.0.7.18 : Bois : pour chaque espèce, un tronc et une branche séparés, 1 m, toujours les mêmes.
	ui.show_category(4)
	var wood: Array = ui.catalog_slots.filter(func(slot): return slot.visible).map(func(slot): return slot.item)
	check(wood.size() == 8 and wood.map(func(item): return item.objet) == ["tronc", "branche", "tronc", "branche", "tronc", "branche", "tronc", "branche"] and wood.map(func(item): return int(item.essence)) == [0, 0, 1, 1, 2, 2, 3, 3], "Bois: a trunk and a branch for each tree")
	check(wood.all(func(item): return float(item.longueur) == 1.0 and float(item.epaisseur) == (20.0 if item.objet == "tronc" else 4.0)) and Inventory.catalog_item("tronc:2") == Inventory.catalog_item("tronc:2"), "trunks 20 cm, branches 4 cm, 1 m long, always the same")
	check(Inventory.item_name(wood[2]) == "Tronc de noisetier" and Inventory.item_name(wood[7]) == "Branche de tilleul" and ItemIcons.tab("wood", 34) != null, "named after their tree, with a tab picture")
	# 0.0.8.15 : l'onglet Plantes montre ses objets (avant : la grille, par erreur), la grille est le dernier onglet.
	ui.show_category(5)
	check(ui.catalog.visible and ui.catalog_slots.filter(func(slot): return slot.visible).map(func(slot): return slot.item.objet).has("fibre_lin"), "Plantes tab: its items")
	# 0.0.8.88 (#298, demande de l'utilisateur) : les 5 lignes bien moins espacées (avant 51 px de vide sous une case).
	var row_slot: Control = ui.grid_slots[0]
	var empty_under: float = row_slot.custom_minimum_size.y - row_slot.side + ui.grid_box.get_theme_constant("v_separation")
	var gap_before: float = 3.0 * (row_slot.font_px + 3.0) + 2.0 + ui.GAP
	# 0.0.9.14 (#356) : la grille toujours là : cases un peu plus petites, le nom au survol, presque collées.
	check(empty_under <= gap_before / 2.5 and not row_slot.with_text and row_slot.side < ui.catalog_slots[0].side, "Créatif grid: rows close together (%.0f px between two rows, before %.0f), smaller slots, the name when hovering" % [empty_under, gap_before])
	ui.show_category(0)
	check(ui.grid_slots.all(func(slot): return not slot.locked) and world.inventory.bar_slots() == [0, 1, 2, 3, 4, 5] and not world.inventory.usable("bar", 6) and world.inventory.usable("grid", 49), "creative (0.0.9.14, #356): hands and pockets like Survival (no bag: no slot 7 to 10), the grid usable")
	# Prendre dans une catégorie, poser dans la barre.
	ui._on_catalog(MOUSE_BUTTON_LEFT, 1)
	check(ui.cursor.visible and ui.cursor_item.objet == "terre", "click on a category item takes it")
	ui._on_slot(MOUSE_BUTTON_LEFT, "bar", 0)
	check(world.inventory.item("bar", 0).objet == "terre" and ui.cursor_item.is_empty(), "click on a bar slot puts it there")
	ui._on_catalog(MOUSE_BUTTON_LEFT, 5)
	ui._on_slot(MOUSE_BUTTON_LEFT, "grid", 12)
	check(world.inventory.item("grid", 12).objet == "pierre", "and in the grid")
	ui.show_category(3)
	ui._on_catalog(MOUSE_BUTTON_RIGHT, Inventory.CATEGORIES[3].objets.find("pioche_pierre"))
	check(world.inventory.item("bar", 1).objet == "pioche_pierre", "right click on Outils: the stone pickaxe in the first free slot (0.0.8.24: no more basic pickaxe)")
	# 0.0.8.24 (demandes de l'utilisateur) : en Créatif, un objet du catalogue compte 99 (et le reste) ; un outil, un seul.
	check(Inventory.shown_count(world.inventory.item("bar", 0)) == 99 and Inventory.shown_count(world.inventory.item("bar", 1)) == 1 and not Inventory.CATEGORIES[3].objets.has("pioche"), "creative: 99 of a catalog item, one tool, no basic pickaxe in Outils")
	# 0.0.9.13 (#338, demande de l'utilisateur) : en Créatif, chaque clic sur un sac (objet pris un par un) en ajoute un à
	# ceux qu'on tient ; les sacs neufs s'empilent ; un sac qui a servi (usé) prend sa propre case.
	ui.show_category(7)
	var bag_at: int = Inventory.CATEGORIES[7].objets.find("sac_filet")
	ui._on_catalog(MOUSE_BUTTON_LEFT, bag_at)
	ui._on_catalog(MOUSE_BUTTON_LEFT, bag_at)
	ui._on_catalog(MOUSE_BUTTON_LEFT, bag_at)
	check(Inventory.CATEGORIES[7].id == "equipment" and ui.cursor_item.get("objet") == "sac_filet" and Inventory.count(ui.cursor_item) == 3, "creative: each click on a bag adds one (3 clicks: 3 bags held) (#338)")
	ui._on_slot(MOUSE_BUTTON_LEFT, "grid", 30)
	ui._on_catalog(MOUSE_BUTTON_LEFT, bag_at)
	ui._on_slot(MOUSE_BUTTON_LEFT, "grid", 30)
	check(Inventory.count(world.inventory.item("grid", 30)) == 4 and ui.cursor_item.is_empty(), "new bags stack in one slot (4)")
	var used_bag := {"objet": "sac_filet", "pile": [{"lien": 1, "rangees": 10, "bretelle": 0, "poids": 90.0, "solidite": 60.0}]}
	check(not Inventory.same_kind(world.inventory.item("grid", 30), used_bag) and world.inventory.put("grid", 30, used_bag).get("objet") == "sac_filet", "a used bag does not stack with new ones")
	var used_axe := {"objet": "hache_pierre", "pile": [{"pierre": 1, "taille": 5, "usure": 10}]}
	var new_axe := {"objet": "hache_pierre", "pile": [{"pierre": 1, "taille": 5}]}
	check(Inventory.same_kind(new_axe, new_axe) and not Inventory.same_kind(new_axe, used_axe), "tools: new ones stack, a worn one apart (#338)")
	# 0.0.9.13 (signalé par l'utilisateur : un clic pour prendre ne prenait pas, parfois) : poser puis recliquer vite sur la
	# même case (double clic) reprend l'objet.
	ui.cursor_item = {"objet": "terre", "nombre": 5}
	ui.cursor_catalog = false
	ui.cursor_from = []
	ui._on_slot_click(MOUSE_BUTTON_LEFT, "grid", 31)
	var put_ok: bool = world.inventory.item("grid", 31).get("objet", "") == "terre" and ui.cursor_item.is_empty()
	ui._on_double("grid", 31)
	check(put_ok and ui.cursor_item.get("objet", "") == "terre" and world.inventory.item("grid", 31).is_empty(), "put then a quick second click on the same slot: it is taken again")
	ui._on_slot(MOUSE_BUTTON_LEFT, "grid", 31)
	world.inventory.take("grid", 31)
	world.inventory.take("grid", 30)
	ui.show_category(3)
	# 0.0.8.85 (signalé par l'utilisateur) : clic droit sur une branche du catalogue : une de plus (pas 99 à chaque fois).
	var wood_tab := -1
	for tab in range(Inventory.CATEGORIES.size()):
		if Inventory.CATEGORIES[tab].id == "wood":
			wood_tab = tab
	ui.show_category(wood_tab)
	var twig_at: int = Inventory.CATEGORIES[wood_tab].objets.find("branche:1")
	var twigs_before := 0
	for i in range(Inventory.BAR_SIZE):
		if world.inventory.item("bar", i).get("objet", "") == "branche":
			twigs_before += Inventory.count(world.inventory.item("bar", i))
	ui._on_catalog(MOUSE_BUTTON_RIGHT, twig_at)
	ui._on_catalog(MOUSE_BUTTON_RIGHT, twig_at)
	var twigs := 0
	for place: Array in world.inventory._places():
		if world.inventory.item(place[0], place[1]).get("objet", "") == "branche":
			twigs += Inventory.count(world.inventory.item(place[0], place[1]))
	check(twigs == twigs_before + 2, "creative: right click on a catalog branch adds one each time (%d)" % twigs)
	for place: Array in world.inventory._places():
		if world.inventory.item(place[0], place[1]).get("objet", "") == "branche":
			world.inventory._store()[place[0]][place[1]] = {}
	world.inventory.changed.emit()
	# Déplacer d'une case à l'autre, échanger, vider.
	ui._on_slot(MOUSE_BUTTON_LEFT, "grid", 12)
	ui._on_slot(MOUSE_BUTTON_LEFT, "bar", 1)
	check(world.inventory.item("bar", 1).objet == "pierre" and ui.cursor_item.objet == "pioche_pierre", "swap: stone in the bar, pickaxe held")
	ui._on_slot(MOUSE_BUTTON_LEFT, "bar", 2)
	ui._on_slot(MOUSE_BUTTON_RIGHT, "grid", 12)
	check(world.inventory.item("bar", 2).objet == "pioche_pierre" and world.inventory.item("grid", 12).is_empty(), "pickaxe placed, right click empties")
	# Échap ferme (sans pause).
	app._cancel_page()
	check(not ui.is_open() and not world.inventory_open and app.page == "playing" and ui.hud_bar.visible, "Escape closes the inventory, still playing")
	# Objet en main : touches 1 à 0 et molette.
	check(world.player.selected_type == 2, "slot 1 (terre) in hand")
	key(world, KEY_2)
	check(world.inventory.selected() == 1 and world.player.selected_type == 1 and world.notice == "Pierre", "key 2: stone in hand")
	key(world, KEY_3)
	check(world.inventory.held().get("objet") == "pioche_pierre", "key 3: pickaxe in hand")
	key(world, KEY_6)
	check(world.inventory.selected() == 5 and world.player.selected_type == -1, "key 6: sixth slot (the last pocket: no bag worn in creative, 0.0.9.14), empty hand")
	world.player.cycle_block(1)
	check(world.inventory.selected() == 0, "wheel wraps to the first slot")
	check(ui.hud_slots[0].chosen and ui.hud_slots[0].item.objet == "terre", "bar shows the chosen slot and its item")
	# 0.0.7.6 : main à la première personne, qui tient l'objet choisi ; gravier enfin posable ; caillou de taille 6 ramassable.
	check(world.player.hand_view != null and world.player.hand_view.held.get_child_count() >= 1 and world.player.hand_view.visible, "the first-person hand holds the chosen item")
	check(world.PLACEABLE.has(world.SmoothTerrain.GRAVEL) and Inventory.PICKABLE_SIZE == 6 and Inventory.PEBBLE_WEIGHTS[5] == 2750.0 and Inventory.HANDS_LIMIT == 5000.0 and Inventory.TWO_HANDS == 2500.0, "gravel can be placed; size 6 pebbles (2,75 kg since 0.0.8.7) fit in the hands (2,5 kg per slot, 5 kg for both since 0.0.8.57)")
	check(world.PLACEABLE.has(world.SmoothTerrain.STONE) and world.PLACEABLE.has(world.SmoothTerrain.FLINT), "stone kinds can be placed")
	# Créatif : un morceau de pierre (pioche) se ramasse aussi. 0.0.7.5 : dans la case choisie, avec ses caractéristiques.
	world.drop_pieces("eclat_calcaire", 1, 125.0, world.player.global_position + Vector3.UP)
	check(world.ground.entries.size() == 1, "creative: stone pieces fall too")
	var piece: Dictionary = world.ground.entries[0].item.duplicate()
	check(piece.has("forme") and piece.has("rotation") and piece.poids == 125.0, "a piece on the ground has its own shape and turn")
	world.inventory.select(3)
	world.pick_up({"collider": world.ground.bodies[0], "position": world.ground.entries[0].position})
	check(world.ground.entries.is_empty() and world.inventory.item("bar", 3) == {"objet": "eclat_calcaire", "pile": [Inventory.traits(piece)]}, "picked up into the chosen slot, with all its characteristics")
	world.inventory.take("bar", 3)
	# 0.0.8.82 (avant : refusé) : case en main prise par autre chose : automatiquement dans une place libre.
	world.inventory.select(0)
	world.drop_pieces("eclat_calcaire", 1, 125.0, world.player.global_position + Vector3.UP)
	world.pick_up({"collider": world.ground.bodies[0], "position": world.ground.entries[0].position})
	var free_at := -1
	for index in range(Inventory.BAR_SIZE):
		if world.inventory.item("bar", index).get("objet", "") == "eclat_calcaire":
			free_at = index
	check(world.ground.entries.is_empty() and free_at > 0 and world.inventory.item("bar", 0).objet == "terre", "chosen slot taken by another item: the piece goes to a free slot (%d)" % free_at)
	world.inventory.take("bar", free_at)
	# Barre pleine : dans une case libre de l'inventaire.
	for index in range(10):
		if world.inventory.item("bar", index).is_empty():
			world.inventory.put("bar", index, {"objet": "sable"})
	world.drop_pieces("eclat_pierre", 1, 125.0, world.player.global_position + Vector3.UP)
	world.pick_up({"collider": world.ground.bodies[0], "position": world.ground.entries[0].position})
	check(world.ground.entries.is_empty() and world.inventory.item("grid", 0).objet == "eclat_pierre", "full bar: into a free slot of the inventory")
	world.inventory.take("grid", 0)
	for index in range(3, 10):
		world.inventory.take("bar", index)
	# Cueillir (0.0.7.5) : seulement en visant vraiment une pomme.
	var Trees = world.Trees
	var tree: Node3D = Trees.tree_body(Trees.APPLE, 3)
	tree.set_meta("id", "pommier-essai")
	world.add_child(tree)
	tree.global_position = world.player.global_position + Vector3(2.0, 0.0, 0.0)
	var column: Vector2i = world._player_column()
	world.column_objects[column] = world.column_objects.get(column, []) + [tree]
	var eye: Vector3 = world.player.camera.global_position
	var nearest: Vector3 = Vector3.ZERO
	for spot in Trees.fruit_spots(Trees.APPLE, 3):
		var at: Vector3 = tree.global_transform * spot[0]
		if nearest == Vector3.ZERO or eye.distance_to(at) < eye.distance_to(nearest):
			nearest = at
	var saved_turn: Vector3 = world.player.camera.rotation
	world.player.camera.look_at(nearest + Vector3(0.0, 0.0, 0.001))
	check(Trees.fruit_spots(Trees.APPLE, 3).size() > 10 and not world.aimed_fruit({}).is_empty(), "aiming right at an apple finds it")
	world.inventory.select(3)
	check(world.pick_up({}) and world.inventory.item("bar", 3).objet == "pomme" and world.picked_fruits.get("pommier-essai", []).size() == 1 and tree.get_node_or_null("Modele/Fruits") != null, "R picks the apple; it disappears from this tree only")
	var apple_traits: Dictionary = world.inventory.item("bar", 3).pile[0]
	check(apple_traits.taille in [1, 2, 3] and apple_traits.couleur in [0, 1, 2, 3, 4] and float(apple_traits.get("diametre", 0.0)) > 0.04, "the apple keeps its size, colour and true diameter from the tree")
	world.player.camera.look_at(nearest + Vector3(0.0, 3.0, 0.0))
	world.player.camera.look_at(eye + Vector3(0.0, 5.0, 0.3))
	check(world.aimed_fruit({}).is_empty(), "looking at the sky: no fruit")
	world.player.camera.rotation = saved_turn
	world.column_objects[column].erase(tree)
	tree.queue_free()
	world.picked_fruits.erase("pommier-essai")
	world.inventory.take("bar", 3)
	world.inventory.select(0)
	# Survie (0.0.7.3) : deux mains (cases 1 et 2) et quatre poches (cases 3 à 6), rien de grisé, pas de grille.
	# 0.0.8.25 : changer de mode garde le même inventaire (sac_test) : vidé d'abord, pour la suite de l'essai ; un seul
	# caillou, qui doit suivre en Survie.
	for index in range(Inventory.BAR_SIZE):
		world.inventory.put("bar", index, {})
	for index in range(Inventory.GRID_SIZE):
		world.inventory.put("grid", index, {})
	world.inventory.put("grid", 0, {"objet": "caillou", "pile": [{"taille": 2}]})
	app.pause_game()
	app.pause_settings_button.pressed.emit()
	app.game_mode_buttons[Catalog.GAME_SURVIVAL].pressed.emit()
	app.settings_back_button.pressed.emit()
	app.resume_game()
	await process_frame
	check(world.inventory.mode == Inventory.SURVIVAL and world.inventory.item("bar", 0).get("objet", "") == "caillou", "survival: the same inventory, the pebble came along (in the left hand)")
	world.inventory.take("bar", 0)
	await process_frame
	check(world.inventory.mode == Inventory.SURVIVAL and world.inventory.selected() == 0 and world.player.selected_type == -1, "survival: left hand chosen, empty")
	var shown: Array = range(10).filter(func(index): return ui.hud_slots[index].visible)
	check(world.inventory.bar_slots() == [0, 1, 2, 3, 4, 5] and shown == [0, 1, 2, 3, 4, 5] and ui.hud_gap.visible, "survival bar: 2 hands, a gap, 4 pockets")
	check(ui.weights_label.visible and ui.hud_carried.mains[1].text == "0,000 g / 5,000 kg · 0,00 L / 3,0 L" and ui.hud_carried.poches[1].text == "0,000 g / 1,000 kg · 0,00 L / 0,50 L" and ui.hud_carried.mains[0].share == 0.0, "hands and pockets at the bottom right: a picture, a bar, weight and volume (0.0.7.19)")
	action(app, "inventory")
	check(ui.is_open() and not ui.creative_box.visible and not ui.grid_box.visible and ui.survival_box.visible and ui.hands_weight.text == "0,000 g / 5,000 kg · 0,00 L / 3,0 L" and ui.pockets_weight.text == "0,000 g / 1,000 kg · 0,00 L / 0,50 L" and ui.panel_bars.Mains.size() == 2, "survival screen: a row for the hands, a row for the pockets, no grid")
	check(ui.bar_slots.size() == 10 and ui.survival_box.is_ancestor_of(ui.bar_slots[0]) and ui.survival_box.is_ancestor_of(ui.bar_slots[5]), "survival slots are in the hands and pockets rows")
	check(ui.equipment_slots.size() == 8 and ui.equipment_slots.all(func(slot): return (slot.locked or slot in ui.bag_equipment) and slot.item.is_empty() and slot.picture != null) and ui.bag_equipment.size() == 2 and ui.survival_area.is_ancestor_of(ui.equipment_slots[0]), "equipment to come at the right: 2 bags, 2 baskets, 2 travois, 2 carts, greyed (0.0.7.7 ; 0.0.8.21 : the 2 bag places work)")
	action(app, "inventory")
	check(not ui.is_open(), "O + I closes it again")
	key(world, KEY_7)
	check(world.inventory.selected() == 0 and world.notice.contains("Survie"), "key 7: no such slot in survival")
	key(world, KEY_6)
	check(world.inventory.selected() == 5, "key 6: last pocket")
	world.player.cycle_block(1)
	check(world.inventory.selected() == 0, "wheel goes round hands and pockets")
	# Morceaux de pierre cassée : 0.0.8.24 (l'utilisateur : la pioche ne faisait pas récupérer la pierre) : en Survie, ils
	# vont en main tout de suite : la main choisie (gauche), puis l'autre main libre (droite), puis les poches.
	world.drop_pieces("eclat_pierre", 2, 125.0, world.player.global_position + Vector3.UP)
	check(world.ground.entries.is_empty() and world.inventory.item("bar", 0).objet == "eclat_pierre" and Inventory.count(world.inventory.item("bar", 0)) == 2 and Inventory.stack_weight(world.inventory.item("bar", 0)) == 250.0, "broken stone: its pieces go straight into the chosen slot (left hand), together")
	world.drop_pieces("charbon", 1, 125.0, world.player.global_position + Vector3.UP)
	check(world.inventory.item("bar", 1).get("objet") == "charbon" and world.ground.entries.is_empty(), "chosen hand busy: the coal goes to the other (right) hand (0.0.7.10)")
	# 0.0.8.50 (demande de l'utilisateur) : la pierre du terrain cassée à la pioche donne sa matière (une poignée).
	var kept_hands: Array = [world.inventory.item("bar", 0).duplicate(true), world.inventory.item("bar", 1).duplicate(true)]
	world.inventory.put("bar", 0, {})
	world.inventory.put("bar", 1, {})
	world.stone_harvest(preload("res://scripts/terrain/smooth_terrain.gd").LIMESTONE, 1, world.player.global_position + Vector3.UP)
	check(world.inventory.item("bar", 0).get("objet") == "calcaire" and Inventory.count(world.inventory.item("bar", 0)) == 1, "limestone broken with a pickaxe: a handful of limestone in hand (0.0.8.50)")
	for index in range(world.ground.entries.size() - 1, -1, -1):
		world.ground.remove(index)
	world.inventory.put("bar", 0, {})
	world.inventory.put("bar", 0, kept_hands[0])
	world.inventory.put("bar", 1, kept_hands[1])
	check(ui.hud_slots[0].title == "" and ui.hud_slots[0].note == "250,0 g" and ui.hud_slots[1].note == "125,0 g" and ui.hud_slots[2].title == "" and ui.hud_slots[2].note == "", "0.0.8.3: only the weight under each slot (name shown above when taken in hand), nothing under an empty one")
	check(world.inventory.add({"objet": "terre", "nombre": 6}) == 2 and ui.hud_carried.poches[1].text.begins_with("650,0 g / 1,000 kg") and is_equal_approx(ui.panel_bars.Poches[0].share, 0.65) and is_equal_approx(ui.panel_bars.Poches[1].share, 1.0), "pockets: 1 kg in all since 0.0.8.7 (two handfuls of earth of 325 g fill the 0,5 L)")
	# Reposer un objet tenu (clic droit) : il retourne au sol là où l'on vise.
	world.inventory.select(1)
	world.player.brush = 0
	var spot: Vector3 = world.player.global_position - world.player.global_transform.basis.z * 1.5
	check(world.place_target({"collider": world.ground, "position": spot}, world.player.selected_type) and world.inventory.item("bar", 1).is_empty() and world.ground.entries.size() == 1 and Vector2(world.ground.entries[0].position.x - spot.x, world.ground.entries[0].position.z - spot.z).length() < 0.01, "right click puts the held piece down where aimed")
	check(world.ground.entries[0].item.get("objet") == "charbon" and is_equal_approx(float(world.ground.entries[0].item.get("poids", 0.0)), 125.0) and world.ground.entries[0].item.has("forme"), "put back as it was (its weight), with a shape of its own")
	world.pick_up({"collider": world.ground.bodies[0], "position": world.ground.entries[0].position})
	world.inventory.select(0)
	world.drop_items({"objet": "terre", "nombre": 1})
	check(world.ground.entries.size() == 1 and world.ground.entries[0].item == {"objet": "terre"}, "what no longer fits is put on the ground")
	# Récupérer une poignée (R + I) : visée vers le sol, plus long que creuser ; puis poser l'utilise.
	for index in range(6):
		world.inventory.take("bar", index)
	world.player.camera.rotation.x = -1.35
	# 0.0.8.101 : sur l'Action GitHub (plus lente), la collision du sol pouvait ne pas être prête après 40 images : on attend
	# qu'elle le soit (20 s au plus).
	var aimed: Dictionary = {}
	for index in range(1200):
		await physics_frame
		aimed = world.player.get_target()
		if index >= 40 and not aimed.is_empty() and aimed.collider.is_in_group("ground"):
			break
		# 0.0.9.9 (échec sur l'Action GitHub de la 0.0.9.8) : quelque chose devant les pieds (caillou, bâton, plante, l'objet
		# posé juste avant) : un pas de côté.
		if index >= 40 and index % 60 == 0 and not aimed.is_empty() and not aimed.collider.is_in_group("ground"):
			world.player.global_position += world.player.global_transform.basis.x * 1.5
	check(not aimed.is_empty() and aimed.collider.is_in_group("ground"), "player aims at the ground (%s)" % ("nothing" if aimed.is_empty() else str(aimed.collider.name) + " " + str(aimed.collider.get_groups())))
	check(not world.step_gather(0.6, true), "not yet after 0,6 s")
	var gathered: bool = world.step_gather(0.6, true)
	var aim_point: Vector3i = world.SmoothTerrain.point_of(aimed.position - aimed.normal * 0.3)
	check(gathered, "a handful after 1 s or more (" + world.notice + ", sorte " + str(world.terrain.materials.get(aim_point, world.terrain.natural_kind(aim_point))) + ")")
	var handful: Dictionary = world.inventory.item("bar", 0)
	# 0.0.8.15 (#239) : sur l'herbe, d'abord une motte de gazon (l'herbe disparaît) ; ensuite la terre dessous.
	if handful.get("objet") == "gazon":
		check(true, "on grass: a turf first")
		world.inventory.take("bar", 0)
		world.step_gather(0.1, false)
		world.step_gather(0.6, true)
		world.step_gather(0.6, true)
		handful = world.inventory.item("bar", 0)
	check(world.GATHER_ITEMS.values().has(handful.get("objet")) and handful.nombre == 1, "handful in the left hand: " + str(handful))
	world.step_gather(0.1, false)
	world.inventory.select(0)
	world.player.brush = 0
	world.player.brush_size = 0
	await physics_frame
	check(world.place_target(world.player.get_target(), world.player.selected_type) and world.inventory.item("bar", 0).is_empty(), "placing uses the handful")
	check(not world.place_target(world.player.get_target(), world.player.selected_type), "nothing left to place")
	# Creuser en Survie : la matière est rejetée derrière soi (jamais dans le trou).
	for index in range(10):
		await physics_frame
	var before: Dictionary = world.terrain.changes.duplicate()
	var dig_hit: Dictionary = world.player.get_target()
	# 0.0.7.27 (#217) : en Survie, on creuse en maintenant le clic, selon la matière (terre 0,6 s par sous-cellule).
	check(not world.break_target(dig_hit) and world.terrain.changes == before, "survival: a click alone does not dig")
	var dig_held := 0.0
	var dug_now := false
	while not dug_now and dig_held < 5.0:
		dug_now = world.step_dig(1.0 / 60.0, true, dig_hit)
		dig_held += 1.0 / 60.0
	check(dug_now and dig_held >= 0.25 and dig_held <= 1.1, "survival: holding digs by hand (%.2f s)" % dig_held)
	var thrown := []
	for point in world.terrain.changes:
		if not before.has(point) and world.terrain.changes[point] > 0.0:
			thrown.append(point)
	var behind: Vector3 = world.player.global_transform.basis.z
	check(thrown.size() >= 1 and thrown.all(func(point): return (Vector3(point) * 0.5 - world.player.global_position).dot(behind) > -0.2 or absf((Vector3(point) * 0.5 - world.player.global_position).dot(world.player.global_transform.basis.x)) > 0.8), "dug earth thrown behind (or beside)")
	check(thrown.all(func(point): return Vector2(point.x * 0.5 - dig_hit.position.x, point.z * 0.5 - dig_hit.position.z).length() > 0.5), "never back into the hole")
	world.player.camera.rotation.x = 0.0
	app.set_world_game_mode(Catalog.GAME_CREATIVE)
	# 0.0.8.25 : le même inventaire revient en Créatif (ce qu'on portait en Survie) ; puis, pour la suite de l'essai, la
	# barre d'avant (terre, pioche en pierre).
	check(world.inventory.mode == Inventory.CREATIVE and range(Inventory.BAR_SIZE).all(func(index): return Inventory.count(world.inventory.item("bar", index)) == 0 or not Inventory.unlimited(world.inventory.item("bar", index))), "back to creative: the same inventory (what was carried in survival)")
	for index in range(Inventory.BAR_SIZE):
		world.inventory.put("bar", index, {})
	world.inventory.put("bar", 0, {"objet": "terre"})
	world.inventory.put("bar", 2, {"objet": "pioche_pierre"})
	world.inventory.select(0)
	await process_frame
	check(world.player.selected_type == 2, "earth in hand again")
	# Pause avec l'inventaire ouvert : fermé.
	action(app, "inventory")
	app.pause_game()
	check(not world.inventory_open and app.page == "pause", "pausing closes the inventory")
	app.resume_game()
	await process_frame
	# Sauvegarde et relecture.
	world.save_now()
	var saved := Store.read_json(app.catalog.world_folder(item.id).path_join(Store.PLAYER_FILE), Store.valid_player)
	var bag: Dictionary = saved.get("data", {}).get("inventaire", {})
	# 0.0.9.38 : « illimitée » avant, une vraie pile de 99 depuis l'ouverture de l'inventaire (Inventory.make_real).
	var saved_earth: Dictionary = bag.get("creatif", {}).get("barre", [{}])[0]
	check(saved_earth.get("objet", "") == "terre" and int(saved_earth.get("nombre", 0)) == 99 and bag.has("survie"), "inventory saved in joueur.json (%s)" % str(saved_earth))
	var objects := Store.read_json(app.catalog.world_folder(item.id).path_join(Store.OBJECTS_FILE), func(_data): return true)
	check(objects.get("data", {}).get("objets_au_sol", []).size() == 1, "objects on the ground saved in objets.json")
	app.return_to_worlds()
	app.open_world(item.id)
	await process_frame
	world = app.active_world
	check(world.inventory.item("bar", 2).objet == "pioche_pierre" and world.inventory.selected() == 0 and world.player.selected_type == 2, "inventory read again with the world")
	app.return_to_worlds()
	root.remove_child(app)
	app.queue_free()
	await process_frame
	for menu in Settings.FILES:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(settings.file_path(menu)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fixture + ".worlds"))
	print("RESULT: %d inventory checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# Données seules : ancien monde, objets inconnus, aller-retour.
func _data_checks() -> void:
	var bag := Inventory.new()
	bag.from_dict(null)
	check(bag.item("bar", 0).is_empty() and bag.held_kind() == -1 and bag.mode == Inventory.CREATIVE, "old world without inventory: empty, no error")
	bag.from_dict({"format": 1, "creatif": {"barre": [{"objet": "sable"}, {"objet": "inconnu"}, 5], "grille": [null, {"objet": "silex"}], "main": 40}})
	check(bag.item("bar", 0).objet == "sable" and bag.item("bar", 1).is_empty() and bag.item("grid", 1).objet == "silex" and bag.selected() == 0, "unknown items and bad values ignored")
	var copy := Inventory.new()
	copy.from_dict(JSON.parse_string(JSON.stringify(bag.to_dict())))
	check(copy.item("bar", 0).objet == "sable" and copy.item("grid", 1).objet == "silex", "save round trip through JSON")
	bag.set_mode(Inventory.SURVIVAL)
	check(bag.put("bar", 0, {"objet": "terre"}) == {"objet": "terre"} and bag.item("bar", 0).is_empty() and bag.put("bar", 7, {"objet": "terre", "nombre": 1}) == {"objet": "terre", "nombre": 1}, "survival: no unlimited items, no slot 8")
	# Poids et piles (0.0.7.3).
	# 0.0.7.4 : 1 kg pour les deux mains ensemble, 500 g pour les quatre poches ensemble (0.0.8.7 : 1 kg).
	# 0.0.7.19 : une poignée = 0,25 L : 3 L à deux mains = 12 poignées (3,9 kg) ; la 13e va dans les poches (0,5 L, 1 kg depuis 0.0.8.7).
	check(bag.add({"objet": "terre", "nombre": 13}) == 13 and Inventory.count(bag.item("bar", 0)) == 12 and bag.item("bar", 1).is_empty() and Inventory.count(bag.item("bar", 2)) == 1 and bag.two_handed() == 0, "3 L in both hands (0.0.7.19): 12 handfuls of earth carried with both hands, the right hand stays empty, 1 in the pockets")
	check(bag.add({"objet": "caillou", "pile": [{"taille": 4}]}) == 0, "a 1 kg pebble no longer fits anywhere")
	check(bag.add({"objet": "caillou", "pile": [{"taille": 1, "forme": 2}, {"taille": 1, "forme": 5}]}) == 2 and bag.item("bar", 1).is_empty() and Inventory.count(bag.item("bar", 3)) == 2 and bag.hands_weight() == 3900.0 and bag.pockets_weight() == 575.0 and bag.two_handed() == 0, "two 125 g pebbles: not in the busy right hand, both in a pocket (%s / %s / %d g)" % [bag.item("bar", 3), bag.item("bar", 4), bag.pockets_weight()])
	check(Inventory.same_kind({"objet": "caillou", "pile": [{"taille": 1}]}, {"objet": "caillou", "pile": [{"taille": 2}]}) and not Inventory.same_kind({"objet": "caillou", "pile": [{"taille": 1}]}, {"objet": "caillou_silex", "pile": [{"taille": 1}]}), "pebbles of different sizes share a slot, not different kinds (0.0.7.5)")
	check(bag.put("bar", 4, {"objet": "silex", "nombre": 1}) == {"objet": "silex", "nombre": 1}, "a 650 g stone does not fit in the 425 g left in the pockets")
	bag.select(0)
	check(bag.use_held(3) and Inventory.count(bag.held()) == 9 and bag.held_kind() == 2, "placing uses handfuls")
	# 0.0.8.21 : le sac en filet : son image faite dans Blender (plus grande, avec mipmaps) ; 0.0.8.83 : les armes aussi ; 0.0.9.6 : les viandes ; 0.0.9.8 : torches et archet (#339).
	var icons := Inventory.ITEMS.keys().all(func(id): return ItemIcons.texture(id) != null and (ItemIcons.texture(id).get_width() == ItemIcons.SIZE or Inventory.ITEMS[id].get("forme", "") in ["sac", "animal", "viande", "pelote", "balle", "boussole"] or Inventory.ITEMS[id].get("arme", false) or id in ["torche", "torche_forte", "archet"]))
	check(icons and ItemIcons.hand() != null and ItemIcons.pocket() != null and ItemIcons.natural_tab(34) != null and ItemIcons.texture("sable") == ItemIcons.texture("sable"), "an icon for every item, hand and pocket pictures, made once")
	var weights := [[0.0, "0,000 g"], [0.5, "500,0 mg"], [1.0, "1,000 g"], [12.5, "12,50 g"], [150.0, "150,0 g"], [999.96, "1,000 kg"], [1000.0, "1,000 kg"], [12345.0, "12,35 kg"], [999999.0, "1,000 Mg"], [2500000.0, "2,500 Mg"]]
	check(weights.all(func(pair): return Inventory.format_weight(pair[0]) == pair[1]), "weights always with 4 digits: " + str(weights.map(func(pair): return Inventory.format_weight(pair[0]))))
	var saved_bag := Inventory.new()
	saved_bag.mode = Inventory.SURVIVAL
	saved_bag.from_dict(JSON.parse_string(JSON.stringify(bag.to_dict())))
	check(saved_bag.item("bar", 3) == {"objet": "caillou", "pile": [{"taille": 1, "forme": 2}, {"taille": 1, "forme": 5}]} and saved_bag.item("bar", 0) == {"objet": "terre", "nombre": 9}, "each object saved with its own characteristics")
	# 0.0.7.5 : le dernier pris est le premier reposé ; chacun garde sa taille.
	var mixed := Inventory.new()
	mixed.mode = Inventory.SURVIVAL
	mixed.set_mode(Inventory.SURVIVAL)
	check(mixed.add_to_selected({"objet": "caillou_silex", "pile": [{"taille": 4, "forme": 3, "rotation": 1.25}]}).added == 1 and mixed.add_to_selected({"objet": "caillou_silex", "pile": [{"taille": 1, "forme": 6}]}).added == 1, "a big then a small flint nodule in the same hand")
	check(Inventory.stack_weight(mixed.held()) == 1125.0 and mixed.pop_held() == {"objet": "caillou_silex", "taille": 1, "forme": 6} and mixed.pop_held() == {"objet": "caillou_silex", "taille": 4, "forme": 3, "rotation": 1.25} and mixed.held().is_empty(), "put down: the small one first, then the big one, each unchanged")
	# 0.0.7.19 : à deux mains au-delà de 4 kg ; 8 kg au plus. 0.0.8.7 : 1,75 kg + 2,75 kg (4,5 kg : à deux mains).
	# 0.0.8.57 : à deux cases au-delà de 2,5 kg, 5 kg au plus : une autre pierre de 2,75 kg (7,25 kg) est refusée.
	check(mixed.add_to_selected({"objet": "caillou", "pile": [{"taille": 5}]}).added == 1 and mixed.add_to_selected({"objet": "caillou", "pile": [{"taille": 6}]}).added == 1, "4,5 kg of stones: carried with both hands")
	var too_much: Dictionary = mixed.add_to_selected({"objet": "caillou", "pile": [{"taille": 6}, {"taille": 6}]})
	check(too_much.added == 0 and too_much.reason == "lourd", "5 kg in the hands at most: one more big stone is refused (too heavy)")
	mixed.select(1)
	check(mixed.two_handed() == 0 and absf(mixed.carry_factor() - 0.73) < 0.001, "carried with both hands: walking is slower (6 %% per kg: 27 %% for 4,5 kg)")
	# 0.0.8.82 : la main prise : le sable va dans une poche (automatique), jamais dans l'autre main.
	check(mixed.add_to_selected({"objet": "sable", "nombre": 1}).added == 1 and mixed.item("bar", 1).is_empty() and mixed.item("bar", 2).get("objet") == "sable", "carried with both hands: the other hand takes nothing, the sand goes to a pocket")
	mixed.remove("bar", 2, true)
	var light := Inventory.new()
	light.set_mode(Inventory.SURVIVAL)
	check(is_equal_approx(light.carry_factor(), 1.0) and light.add_to_selected({"objet": "caillou", "pile": [{"taille": 4}]}).added == 1 and is_equal_approx(light.carry_factor(), 0.94), "empty hands: normal speed; 1 kg in the hands: 6 %% slower")
	# 0.0.7.19 : nombre au plus par main (noisettes : 8, 16 à deux mains ; 0.0.8.3 : 5 et 10), volume (le bois compte par sa longueur).
	var nuts := Inventory.new()
	nuts.mode = Inventory.SURVIVAL
	nuts.set_mode(Inventory.SURVIVAL)
	var many := {"objet": "noisette", "pile": []}
	for index in range(20):
		many.pile.append({"diametre": 0.018})
	var nut_result: Dictionary = nuts.add_to_selected(many)
	check(Inventory.hand_count("noisette") == 5 and Inventory.count(nuts.item("bar", 0)) == 10 and nuts.two_handed() == 0, "hazelnuts: 5 in a hand, 10 with both hands (%d)" % Inventory.count(nuts.item("bar", 0)))
	var wood_bag := Inventory.new()
	wood_bag.mode = Inventory.SURVIVAL
	wood_bag.set_mode(Inventory.SURVIVAL)
	var wood_rng := RandomNumberGenerator.new()
	wood_rng.seed = 19
	var long_stick := Inventory.wood_piece("branche", 1, 4.0, 3.5, wood_rng)
	var refused: Dictionary = wood_bag.add_to_selected(Inventory.single(long_stick))
	check(refused.added == 0 and refused.reason == "encombrant" and absf(Inventory.instance_volume("branche", long_stick) - 3.5) < 0.01, "a 3.5 m stick is too cumbersome (wood counts 1 L per metre)")
	var log_piece := Inventory.wood_piece("tronc", 0, 15.0, 0.6, wood_rng)
	# 0.0.8.57 : plus de 5 kg : trop lourd, il faut le couper ; une bûche de 12 cm × 50 cm se porte à deux mains.
	var heavy_log: Dictionary = wood_bag.add_to_selected(Inventory.single(log_piece))
	check(heavy_log.added == 0 and heavy_log.reason == "lourd" and float(log_piece.poids) > 7000.0, "a log of 15 cm × 60 cm (%s) is too heavy: it must be cut" % Inventory.format_weight(float(log_piece.poids)))
	var short_log := Inventory.wood_piece("tronc", 0, 12.0, 0.5, wood_rng)
	check(wood_bag.add_to_selected(Inventory.single(short_log)).added == 1 and wood_bag.two_handed() == 0 and float(short_log.poids) > 2500.0 and float(short_log.poids) <= 5000.0, "a log of 12 cm × 50 cm (%s) is carried with both hands" % Inventory.format_weight(float(short_log.poids)))
	check(Inventory.plural_name({"objet": "noisette"}) == "noisettes" and Inventory.plural_name({"objet": "caillou"}) == "cailloux" and Inventory.format_volume(0.25) == "0,25 L" and Inventory.format_volume(3.0) == "3,0 L", "plural names and volumes written the French way")
	check(not (1 in mixed.bar_slots()) and mixed.bar_slots().size() == 5 and mixed.selected() == 0 and mixed.held().get("objet") == "caillou", "both hands in one slot: one slot less in the bar, choosing the other hand chooses it (0.0.7.10)")
	mixed.select(0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var stick := Inventory.wood_piece("branche", 1, 3.0, 0.8, rng)
	check(stick.taille == 2 and stick.age >= 1 and stick.age <= 5 and stick.souplesse >= 1 and stick.souplesse <= 5 and stick.poids > 100.0 and stick.poids < 600.0 and Inventory.valid_item(Inventory.single(stick)), "a branch: thickness, length, essence, age, suppleness, weight (0.0.7.8)")
	mixed.select(2)
	check(mixed.add_to_selected({"objet": "sable", "nombre": 1}).added == 1 and mixed.item("bar", 2).objet == "sable", "into the chosen pocket")
	mixed.select(3)
	mixed.put("bar", 3, {"objet": "noisette", "pile": [{}]})
	var elsewhere: Dictionary = mixed.add_to_selected({"objet": "sable", "nombre": 1})
	# 0.0.8.82 : la case en main prise : on essaie ailleurs ; ici les poches sont pleines (0,5 L) : la vraie raison est dite.
	check(elsewhere.added == 0 and elsewhere.reason == "encombrant" and mixed.item("bar", 3).objet == "noisette", "0.0.8.82: chosen slot taken, tried elsewhere: the pockets are full (too cumbersome), said so (%s)" % elsewhere.reason)
	# Anciennes sauvegardes (0.0.7.3, 0.0.7.4) : cailloux et éclats avec « nombre » deviennent des piles.
	var old := Inventory.new()
	old.from_dict({"format": 2, "survie": {"barre": [{"objet": "caillou", "nombre": 2, "taille": 3}, {"objet": "eclat_pierre", "nombre": 1, "poids": 125.0}], "main": 0}})
	old.set_mode(Inventory.SURVIVAL)
	check(old.item("bar", 0) == {"objet": "caillou", "pile": [{"taille": 3}, {"taille": 3}]} and old.item("bar", 1) == {"objet": "eclat_pierre", "pile": [{"poids": 125.0}]}, "old saves read as piles")
	check(ItemIcons.for_value({"objet": "pomme", "pile": [{"taille": 2, "couleur": 0}]}) != ItemIcons.for_value({"objet": "pomme", "pile": [{"taille": 2, "couleur": 1}]}) and ItemIcons.tab("inventory", 34) != null and ItemIcons.tab("fruits", 34) != null, "apple icon follows its colour; tab pictures")
