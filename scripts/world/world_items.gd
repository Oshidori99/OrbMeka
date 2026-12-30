extends "res://scripts/world/world_trees.gd"
# Le monde, partie 5 sur 8 (la première, world_base.gd, les présente) :
# objets : mains et barre, inventaire, carnet, fabrication, détecteur d'objets, ramasser, cueillir, semer, sacs.

const SIZE_NAMES := ["1/8 de bloc", "1/4 de bloc", "1/2 bloc"]
var inventory_ui: CanvasLayer

func held_text() -> String:
	var name := Inventory.item_name(inventory.held())
	if not name.is_empty():
		return name
	# 0.0.8.19 (correction de l'utilisateur) : une poche choisie, vide : « Poche vide » (avant : « Main vide »).
	if game_mode == Inventory.SURVIVAL and inventory.bar_kind(inventory.selected()) == "sac":
		return "Sac : case vide"
	return "Poche vide" if game_mode == Inventory.SURVIVAL and inventory.bar_kind(inventory.selected()) == "poche" else "Main vide"

# 0.0.7.10 (demande de l'utilisateur) : ce que montre chaque main.
# 0.0.8.57 (décisions de l'utilisateur : « il faut bien qu'on prenne dans une main ce qu'on sélectionne ») : l'objet
# choisi (molette, touches), où qu'il soit (main, poche, sac), est toujours dans la main gauche, qui fait les gestes, en
# Créatif comme en Survie. La main droite porte les deux cases « main » de la barre : elle montre celle qui n'est pas
# choisie (la plus lourde si les deux sont pleines). Un objet lourd (les deux cases) choisi : tenu à deux mains (la droite
# le soutient) ; pas choisi : la main droite le porte.
func left_hand_item() -> Dictionary:
	return inventory.held()

func right_hand_item() -> Dictionary:
	if game_mode != Inventory.SURVIVAL:
		return {}
	var heavy := inventory.two_handed()
	if heavy >= 0:
		return {} if inventory.selected() in Inventory.HANDS else inventory.item("bar", heavy)
	var shown := {}
	for index in Inventory.HANDS:
		var there: Dictionary = inventory.item("bar", index)
		if index == inventory.selected() or there.is_empty():
			continue
		if shown.is_empty() or Inventory.stack_weight(there) > Inventory.stack_weight(shown):
			shown = there
	return shown

# 0.0.8.57 : objet lourd choisi : porté à deux mains (l'objet entre elles).
func both_hands_held() -> bool:
	return game_mode == Inventory.SURVIVAL and inventory.two_handed() >= 0 and inventory.selected() in Inventory.HANDS

# 0.0.8.54 (#250) : la case choisie à la dernière mise à jour des mains. 0.0.8.59 : s'il y avait un objet, et sa place.
var _held_slot := -1
var _held_full := false
var _held_place := "main"

func apply_held() -> void:
	if is_instance_valid(player):
		player.selected_type = inventory.held_kind()
		player.show_hands(left_hand_item(), right_hand_item(), both_hands_held())
		# 0.0.8.21 (#207) : les sacs portés, sur le personnage ; 0.0.8.54 : avec ce qu'ils contiennent (vu à travers).
		var survival_mode: bool = game_mode == Inventory.SURVIVAL
		# 0.0.8.61 (#266) : passé de la Survie au Créatif, le sac de la Survie reste porté (visible).
		var contents := []
		for which in range(2):
			contents.append(inventory.shown_bag_contents(which))
		player.show_bags([not inventory.shown_bag(0).is_empty(), not inventory.shown_bag(1).is_empty()], contents)
		# 0.0.8.54 (#250) : choisir une case de poche ou du sac : la main va y prendre l'objet.
		# 0.0.8.57 : la main gauche ; une case de la main droite : elle le prend dans la main droite.
		# 0.0.8.59 (#250) : s'il tenait autre chose, le corps le range d'abord à sa place (vu de dos), puis prend le nouveau.
		var chosen := inventory.selected()
		if survival_mode and chosen != _held_slot and not inventory.held().is_empty():
			var stow := _held_place if _held_full else ""
			if inventory.bar_kind(chosen) == "poche":
				player.fetch_item("poche", stow)
			elif inventory.bar_kind(chosen) == "sac":
				player.fetch_item("sac", stow)
			elif chosen in Inventory.HANDS and inventory.two_handed() < 0 and _held_slot >= 0:
				player.fetch_item("main", stow)
		_held_slot = chosen
		_held_full = not inventory.held().is_empty()
		_held_place = inventory.bar_kind(chosen)
		# 0.0.7.8 : plus lent quand les mains portent lourd.
		player.carry_slow = inventory.carry_factor()


# carry : 0.0.8.25 (choix de l'utilisateur) : changement de mode en jouant (Paramètres) : le même inventaire passe dans
# l'autre mode (Inventory.carry_to) ; ce qui ne tient pas en Survie tombe aux pieds du joueur.
func set_game_mode(new_mode: String, carry := false) -> void:
	# 0.0.7.9 : en Survie, on ne vole pas (on retombe si on volait).
	if new_mode == Inventory.SURVIVAL and is_instance_valid(player):
		player.flying = false
		# 0.0.8 : la chute qui suit le passage en Survie (on volait peut-être très haut) ne blesse pas.
		fall_ignored = game_mode != Inventory.SURVIVAL
	var left: Array = inventory.carry_to(new_mode) if carry and new_mode != game_mode else []
	game_mode = new_mode
	inventory.set_mode(new_mode)
	if carry:
		inventory_unsaved = true
	for each in left:
		_drop_units(each[0], int(each[1]))
	if not left.is_empty():
		_notify("Survie : ce qui ne tient pas dans vos mains, vos poches et votre sac est tombé à vos pieds.")
		notice_time = 5.0

# Touches 1 à 9 et 0 : cases 1 à 10 de la barre. En Survie (0.0.7.3) : 1 et 2 les mains, 3 à 6 les poches.
func select_slot(index: int) -> void:
	if inventory.select(index):
		show_choice(held_text())
		# 0.0.8.72 : un tout petit tic quand on change de case.
		play_ui("barre", -4.0)
	else:
		_notify("En Survie : deux mains (1 et 2) et quatre poches (3 à 6).")
		play_ui("refus")

func cycle_slot(direction: int) -> void:
	# 0.0.8.62 : juste après S + E, la molette choisit la case où vont les objets récupérés (pas l'objet en main).
	if destination_time > 0.0:
		inventory.cycle_destination(direction)
		destination_time = DESTINATION_SECONDS
		show_choice("Objets récupérés : %s (molette)" % inventory.destination_name())
		play_ui("barre", -4.0)
		return
	inventory.cycle(direction)
	show_choice(held_text())
	play_ui("barre", -4.0)

func toggle_inventory() -> void:
	if inventory_open:
		close_inventory()
	else:
		open_inventory()

func open_inventory() -> void:
	if inventory_open or death_open or crafting_open or notebook_open or not is_instance_valid(inventory_ui):
		return
	if brush_open:
		close_brush_menu()
	inventory_open = true
	notebook_mark("inventaire")
	player.release_controls()
	inventory_ui.open()
	_show_aim(false)

# recapture : la souris revient au jeu (pas en se mettant en pause).
func close_inventory(recapture: bool = true) -> void:
	if not inventory_open:
		return
	inventory_open = false
	close_ground_bag()
	inventory_ui.close()
	_show_aim(true)
	if recapture:
		take_mouse()
const CarnetUI = preload("res://scripts/items/carnet_ui.gd")
const NOTEBOOK_HINT := "Pour ouvrir le Carnet de route (commandes et premiers outils), appuyez sur C (aussi dans le menu Échap)."
const NOTEBOOK_WALK := 4.0
var notebook_ui: CanvasLayer
var notebook_seen := false
var notebook_opened := false
var notebook_reminder: Label
var _walk_from := Vector3.INF

func toggle_notebook() -> void:
	if notebook_open:
		close_notebook()
	else:
		open_notebook()

func open_notebook() -> void:
	if notebook_open or death_open or not is_instance_valid(player):
		return
	if inventory_open:
		close_inventory(false)
	if crafting_open:
		close_crafting(false)
	if brush_open:
		close_brush_menu()
	_make_notebook_ui()
	notebook_ui.prewarm(false)
	notebook_open = true
	play_ui("carnet_ouvrir")
	if not notebook_opened:
		notebook_opened = true
		inventory_unsaved = true
		if is_instance_valid(notebook_reminder):
			notebook_reminder.visible = false
	_set_hud_visible(false)
	player.release_controls()
	_show_aim(false)
	# 0.1.1.1 (#272, #325) : la page des animaux : souvenirs de ce monde ; en Créatif, tous les animaux se voient.
	if animals != null:
		notebook_ui.meetings = animals.meetings
	elif _saved_meetings is Dictionary:
		notebook_ui.meetings = _saved_meetings
	notebook_ui.creative = game_mode == Inventory.CREATIVE
	notebook_ui.open()

# 0.0.8.99 (S4) : le carnet est fait derrière l'écran de chargement (_step_ui_prewarm), sinon à la première ouverture.
func _make_notebook_ui() -> void:
	if is_instance_valid(notebook_ui):
		return
	notebook_ui = CarnetUI.new()
	notebook_ui.setup(notebook, text_scale)
	notebook_ui.closed.connect(close_notebook)
	notebook_ui.sounded.connect(play_ui)
	add_child(notebook_ui)

func close_notebook(recapture: bool = true) -> void:
	if not notebook_open:
		return
	notebook_open = false
	play_ui("carnet_fermer")
	notebook_ui.close()
	_set_hud_visible(true)
	_show_aim(true)
	if recapture:
		take_mouse()

func _on_notebook_inventory() -> void:
	if game_mode != Inventory.SURVIVAL:
		return
	var fresh := notebook.check_inventory(inventory)
	if not fresh.is_empty():
		_notify("Carnet de route : « %s » ✓" % Carnet.name_of(fresh[-1]))
		inventory_unsaved = true

func _step_notebook() -> void:
	if behind_loading or not is_instance_valid(player):
		return
	if not notebook_seen:
		notebook_seen = true
		inventory_unsaved = true
	if not notebook.is_done("deplacer"):
		if _walk_from == Vector3.INF:
			_walk_from = player.global_position
		elif player.global_position.distance_to(_walk_from) > NOTEBOOK_WALK:
			notebook_mark("deplacer")

# --- 0.0.8.5 (#211, demandes de l'utilisateur) : fabrication à la main (O + F, crafting_ui.gd), créée à la première ouverture ---
const CraftingUI = preload("res://scripts/items/crafting_ui.gd")
var crafting_ui: CanvasLayer

func toggle_crafting() -> void:
	if crafting_open:
		close_crafting()
	else:
		open_crafting()

func open_crafting() -> void:
	if crafting_open or inventory_open or death_open or notebook_open or not is_instance_valid(player):
		return
	if brush_open:
		close_brush_menu()
	_prepare_crafting()
	crafting_open = true
	play_ui("inventaire_ouvrir")
	notebook_mark("fabrication")
	# L'interface du jeu (barre, vie, messages) cachée : l'écran de fabrication montre ses propres cases.
	_set_hud_visible(false)
	player.release_controls()
	_show_aim(false)
	crafting_ui.open()

func _prepare_crafting() -> void:
	if not is_instance_valid(crafting_ui):
		crafting_ui = CraftingUI.new()
		crafting_ui.setup(self, inventory, player.skin, Callable(self, "_kind_material"), text_scale)
		crafting_ui.closed.connect(close_crafting)
		# 0.0.8.76 : chaque moment d'un geste de fabrication a son son.
		crafting_ui.gesture_impact.connect(_on_craft_impact)
		# 0.0.9.9 (#335) : la dernière fabrication choisie (même dans une partie d'avant) s'ouvre d'abord.
		if not detector_action.is_empty():
			crafting_ui.action = detector_action
			crafting_ui.head = detector_head
		add_child(crafting_ui)

# 0.0.9.9 (#335) : une fabrication choisie dans O + F (un clic sur une action ou un choix) : le détecteur la juge.
func remember_crafting(action: String, head: String) -> void:
	if not ObjectDetector.ROLES.has(action):
		return
	if action != detector_action or head != detector_head:
		detector_role = ""
	detector_action = action
	detector_head = head
	_looked_wait = 0.0

# O + D : le détecteur d'objets allumé ou éteint ; sans fabrication choisie, un petit message.
func toggle_detector() -> void:
	if detector_action.is_empty():
		_notify("Choisissez d'abord une fabrication (F).")
		return
	detector_on = not detector_on
	notebook_mark("detecteur")
	show_choice(("Détecteur : %s" % detector_name()) if detector_on else "Détecteur éteint")
	play_ui("inventaire_ouvrir" if detector_on else "inventaire_fermer")
	_looked_wait = 0.0

# 0.0.9.15 (#353, demande de l'utilisateur) : le bouton « Trouver » sous un objet qui manque (O + F) : le détecteur
# cherche cet objet-là (ex. la longue branche droite de l'épieu) ; O + F se ferme pour aller le chercher.
func find_role(action: String, head: String, role: String) -> void:
	if not ObjectDetector.roles(action).has(role):
		return
	detector_action = action
	detector_head = head
	detector_role = role
	detector_on = true
	notebook_mark("detecteur")
	if crafting_open:
		close_crafting()
	show_choice("Détecteur : %s" % detector_name())
	play_ui("inventaire_ouvrir")
	_looked_wait = 0.0

# 0.0.9.19 (#361) : le texte de la recherche de la loupe (vide : pas de recherche d'un objet en cours).
var find_bar: PanelContainer
var find_label: Label

func find_hint_text() -> String:
	if not detector_on or detector_role.is_empty():
		return ""
	var wanted := str(CraftingUI.ROLE_SHORT.get(detector_role, detector_role))
	var where := ObjectDetector.find_hint(detector_role)
	return "%s%s   ·   O + D : arrêter" % [wanted, (" : " + where) if not where.is_empty() else ""]

func _update_find_bar() -> void:
	if not is_instance_valid(find_bar):
		return
	var text := find_hint_text()
	var shown := not text.is_empty() and not inventory_open and not crafting_open and not notebook_open and not death_open and not brush_open
	if find_label.text != text:
		find_label.text = text
		find_bar.reset_size()
	find_bar.visible = shown
	if is_instance_valid(animal_card):
		animal_card.visible = not inventory_open and not crafting_open and not notebook_open and not death_open and not brush_open

# Nom de ce que cherche le détecteur : la fabrication, ou l'objet cherché seul (« Épieu : longue branche »).
func detector_name() -> String:
	var name := ObjectDetector.action_name(detector_action, detector_head)
	if detector_role.is_empty():
		return name
	return "%s : %s" % [name, str(CraftingUI.ROLE_SHORT.get(detector_role, detector_role)).to_lower()]
# 0.0.8.11 (rapport Web : 104 ms à la première ouverture de l'inventaire, 196 ms pour la fabrication) : derrière l'écran de
# chargement, une fois la vue construite, l'inventaire et la fabrication (créée d'avance) sont dessinés UI_PREWARM_FRAMES
# images, presque transparents, puis cachés. -1 : pas encore ; 0 : fait.
# 0.0.9.54 (optimisation) : sur PC aussi. Avant : jamais (le monde s'y montre avec des colonnes lointaines encore à construire,
# et cette préparation attendait qu'il n'en reste aucune) : la première ouverture du carnet figeait le jeu 90 à 170 ms. Un
# écran par image.
const UI_PREWARM_FRAMES := 3
var ui_prewarm_left := -1
var ui_prewarm_step := 0

func _step_ui_prewarm() -> void:
	if ui_prewarm_left == 0:
		return
	if ui_prewarm_left < 0:
		# Une fois commencé, jusqu'au bout, même si le monde est montré entre-temps (délai dépassé) : un écran resterait sinon
		# affiché, presque transparent, par-dessus le jeu.
		if ui_prewarm_step == 0:
			if not behind_loading or not is_instance_valid(inventory_ui):
				return
			# La file va des colonnes les plus proches aux plus loin : la première dit s'il en reste des proches.
			if not terrain_queue.is_empty() and (is_compat() or _ring(terrain_queue[0]) <= NEAR_REVEAL_ZONES):
				return
		ui_prewarm_step += 1
		match ui_prewarm_step:
			1:
				inventory_ui.prewarm(true)
			2:
				_prepare_crafting()
				crafting_ui.prewarm(true)
			_:
				_make_notebook_ui()
				notebook_ui.prewarm(true)
				ui_prewarm_left = UI_PREWARM_FRAMES
		return
	ui_prewarm_left -= 1
	if ui_prewarm_left == 0:
		if not inventory_open:
			inventory_ui.prewarm(false)
		if is_instance_valid(crafting_ui) and not crafting_open:
			crafting_ui.prewarm(false)
		if is_instance_valid(notebook_ui) and not notebook_open:
			notebook_ui.prewarm(false)

func close_crafting(recapture: bool = true) -> void:
	if not crafting_open:
		return
	crafting_open = false
	play_ui("inventaire_fermer")
	crafting_ui.close()
	_set_hud_visible(true)
	_show_aim(true)
	if not crafting_ui.fallen_text.is_empty():
		_notify(crafting_ui.fallen_text + " R : ramasser.")
		notice_time = 6.0
		crafting_ui.fallen_text = ""
	apply_held()
	if recapture:
		take_mouse()

# Ce qui est fabriqué : rangé dans les mains et les poches (Survie) ou l'inventaire (Créatif) ; ce qui ne tient pas tombe
# au sol devant soi. 0.0.8.8 (demande de l'utilisateur) : en Survie, dans la première main (case 1) ; ce qu'elle tenait
# passe dans la deuxième main, sinon dans une poche, sinon au sol.
func give_crafted(value: Dictionary) -> int:
	var amount := Inventory.count(value)
	var rest := value
	if game_mode == Inventory.SURVIVAL:
		var hand: int = Inventory.HANDS[0]
		var there := inventory.item("bar", hand)
		if not there.is_empty() and not Inventory.same_kind(there, value):
			var moved := inventory.remove("bar", hand, true)
			rest = inventory._merge_into("bar", hand, value)
			var kept := inventory._merge_into("bar", Inventory.HANDS[1], moved)
			if not kept.is_empty():
				var placed := inventory.add(kept)
				_drop_units(kept, placed)
		else:
			rest = inventory._merge_into("bar", hand, value)
		inventory.changed.emit()
	var added := amount - Inventory.count(rest)
	if not rest.is_empty():
		var more := inventory.add(rest)
		added += more
		_drop_units(rest, more)
	inventory_unsaved = true
	return added

# 0.0.8.21 (#207) : un sac en filet fabriqué va directement sur l'épaule (Survie) s'il reste une place ; rend la place
# (0 : cases 7 à 10, 1 : dans l'inventaire) ou -1.
func wear_crafted_bag(value: Dictionary) -> int:
	if game_mode != Inventory.SURVIVAL:
		return -1
	var which := inventory.wear_bag(value)
	if which >= 0:
		inventory_unsaved = true
	return which

func _drop_units(value: Dictionary, skip: int) -> void:
	if not is_instance_valid(ground) or not is_instance_valid(player):
		return
	var near := clear_near(-player.global_transform.basis.z * 0.8)
	for unit in Inventory.units(value).slice(skip):
		# 0.1.4 (#515) : un animal est lâché là (avant : il disparaissait).
		if release_animal(unit, near):
			continue
		ground.drop(unit, player.camera.global_position - player.global_transform.basis.z * 0.3, near, _rest_height, 0.15)
# Feuilles d'un rameau feuillu d'avant 0.0.8.30, laissées en tas quand on le ramasse.
const OLD_TWIG_LEAVES := 4

func _create_ground_items() -> void:
	ground = GroundItems.new()
	ground.walls = terrain.walls
	# 0.0.7.5 : cailloux et éclats au sol avec la matière des cailloux du monde (même aspect une fois reposés).
	ground.stone_material = _pebble_material()
	# 0.0.8.9 : pente du sol sous chaque objet (posé à plat sur elle).
	ground.normal_at = _rest_normal
	# 0.0.8.31 : sol sous un bois couché, tout du long (terrain creusé ou posé, rochers ; pas les arbres).
	# 0.0.8.51 : mesuré depuis le bois lui-même (_wood_ground) : dans une grotte ou une galerie, il était dessiné sur le sol
	# du dessus (et la lumière d'une torche posée y était aussi).
	ground.ground_at = func(spot: Vector3) -> float: return _wood_ground(spot)
	# 0.0.8.51 : feux et torches posés qui font des ombres (réglage Ombres).
	ground.shadow_lights = int(PLACED_LIGHT_SHADOWS.get(shadow_quality, 0))
	add_child(ground)
	# 0.0.8.41 : ce que contiennent les sacs posés pleins (par numéro).
	Inventory.stored_bags = Inventory.valid_stored(objects_data.get("sacs_contenus"))
	Inventory.next_bag_id = (Inventory.stored_bags.keys().max() + 1) if not Inventory.stored_bags.is_empty() else 1
	ground.from_array(objects_data.get("objets_au_sol"), objects_data.get("tas_au_sol"))
	ground.changed.connect(func(): objects_dirty = true)
	ground.seed_taken.connect(func(id: String): picked_branches[id] = true)

func drop_pieces(id: String, pieces: int, weight: float, from: Vector3) -> void:
	if not is_instance_valid(ground) or not is_instance_valid(player):
		return
	for index in range(pieces):
		# 0.0.8.24 (l'utilisateur : « quand je casse de la pierre avec une pioche, ça ne me fait pas récupérer la pierre ») :
		# en Survie, les éclats vont dans la main choisie (sinon l'autre main, une poche…), comme une récolte ; seulement
		# ce qui ne tient pas tombe derrière le joueur (0.1.4, #515 ; avant : à côté).
		if survival():
			var piece := {"objet": id, "pile": [{"poids": weight}]}
			if inventory.add_to_selected(piece).added < 1:
				tell_full(put_behind(piece, 0, from))
			continue
		ground.drop({"objet": id, "poids": weight}, from, clear_near(_beside_player() - player.global_position), _rest_height)

# 0.0.8.50 (demande de l'utilisateur) : la pierre du terrain cassée à la pioche donne sa matière, comme la terre ou le
# sable : une poignée par sous-cellule (Pierre, Calcaire, Pierre sombre, Silex), dans la main choisie (sinon ailleurs) ;
# et une fois sur STONE_CHIP_CHANCE, un éclat en plus (pour fabriquer). Le charbon donne toujours du charbon. Mains et
# poches pleines : en tas derrière soi (0.1.4, #515 ; avant : deux éclats par poignée). Créatif : comme avant (matières illimitées).
const STONE_MATTER := {SmoothTerrain.STONE: "pierre", SmoothTerrain.DARK_STONE: "pierre_sombre", SmoothTerrain.LIMESTONE: "calcaire", SmoothTerrain.FLINT: "silex"}
const STONE_CHIP_CHANCE := 0.25

func stone_harvest(kind: int, cells: int, at: Vector3) -> void:
	if not STONE_MATTER.has(kind) or not survival():
		drop_pieces(STONE_PIECES.get(kind, "eclat_pierre"), 2 * cells, STONE_PIECE_WEIGHT, at)
		return
	var id: String = STONE_MATTER[kind]
	var handfuls := {"objet": id, "nombre": cells}
	var taken := int(inventory.add_to_selected(handfuls).added)
	tell_full(put_behind(handfuls, taken, at))
	if randf() < STONE_CHIP_CHANCE:
		drop_pieces(STONE_PIECES[kind], 1, STONE_PIECE_WEIGHT, at)
	if taken > 0:
		show_choice("%s (%s)" % [handful_text(id) + (" × %d" % taken if taken > 1 else ""), Inventory.format_weight(Inventory.unit_weight({"objet": id}) * taken)])
	inventory_unsaved = true


# 0.0.8.65 : peut-on planter une torche là où l'on vise (le terrain, pas trop penché, pas de la pierre) ?
const TORCH_PLANT_SLOPE := 0.75
func torch_plantable(hit: Dictionary) -> bool:
	if hit.is_empty() or not is_instance_valid(hit.get("collider")) or not (hit.collider.is_in_group("ground") or hit.collider.is_in_group("blocks")):
		return false
	if Vector3(hit.normal).y < TORCH_PLANT_SLOPE:
		return false
	var kind := ground_kind_under(hit.position + Vector3.UP * 0.25)
	return not kind in SmoothTerrain.ROCKS and kind != SmoothTerrain.MOTHER_ROCK
# 0.0.7.4 : poser au sol l'objet en main (clic droit), un à la fois, là où l'on vise (à portée de pose).
# 0.0.7.5 : c'est le dernier objet pris dans la case, avec toutes ses caractéristiques (forme, taille, orientation…).
func put_down_held(hit: Dictionary) -> bool:
	var value := inventory.held()
	if not Inventory.is_object(value) or not is_instance_valid(ground):
		return false
	if hit.is_empty() or not is_instance_valid(hit.get("collider")):
		_notify("Visez le sol pour y poser %s." % Inventory.item_name(value).to_lower())
		return false
	if player.camera.global_position.distance_to(hit.position) > player.place_reach + 0.01:
		_notify("Trop loin : %s m au plus." % str(snappedf(player.place_reach, 0.1)).replace(".", ","))
		return false
	var one := inventory.pop_held()
	if one.is_empty():
		return false
	# 0.0.8.65 (demande de l'utilisateur) : une torche posée sur de la terre, de l'herbe, du sable (tout sauf la pierre),
	# sur un sol pas trop penché, se plante debout ; on la reprend (R, clic court) allumée.
	if Fire.is_torch(one) and torch_plantable(hit):
		var torch: Dictionary = one.duplicate(true)
		torch.plantee = 1
		ground.drop(torch, hit.position + Vector3.UP * 0.6, hit.position, _rest_height, 0.0)
		show_choice("%s plantée" % Inventory.item_name(value))
		notebook_mark("torche")
		play_sound("poser_terre", hit.position, -4.0, GestureClock.LEAD)
		return true
	ground.drop(one, hit.position + Vector3.UP * 0.3, hit.position, _rest_height, 0.0)
	show_choice("%s posé au sol" % Inventory.item_name(value))
	# 0.0.8.76 : le son quand la main touche le sol (geste « poser »), selon l'objet.
	var made := item_sound(one)
	play_sound(str(made[0]), hit.position, float(made[1]), GestureClock.LEAD)
	return true

# 0.0.7.29 (demande de l'utilisateur) : Survie, touche Jeter (J) : l'objet en main (un seul, le dernier pris) tombe au sol
# devant soi. 0.0.7.30 (demandes de l'utilisateur) : en Créatif aussi (un objet illimité : une copie tombe, il reste en
# main) ; all (Ctrl + J, 0.0.7.31 : l'un ou l'autre Ctrl) : tout le tas.
func throw_held(all: bool = false) -> bool:
	var value := inventory.held()
	if value.is_empty() or not is_instance_valid(player):
		_notify("Rien en main à jeter.")
		return false
	if not is_instance_valid(ground):
		return false
	var thrown := value.duplicate(true) if Inventory.unlimited(value) else inventory.remove("bar", _held_index(), all)
	if thrown.is_empty():
		return false
	var near := clear_near(-player.global_transform.basis.z * 0.9)
	animals_kept = 0
	for unit in Inventory.units(thrown):
		if not release_animal(unit, near):
			ground.drop(unit, player.camera.global_position - player.global_transform.basis.z * 0.3, near, _rest_height, 0.15)
	# 0.0.9.58 : l'œuf est revenu en main : « ne peut pas vivre ici » reste affiché (avant : « jeté au sol » le remplaçait).
	if animals_kept > 0:
		return false
	show_choice("Au sol : %s" % _thrown_name(thrown))
	notebook_mark("jeter")
	return true

# 0.0.7.30 (demande de l'utilisateur) : Supprimer (D + E), Créatif seulement : l'objet en main disparaît (rien ne tombe).
# 0.0.7.31 (demande de l'utilisateur) : toujours tout le tas ; un objet illimité : la case est vidée.
func delete_held() -> bool:
	if game_mode == Inventory.SURVIVAL:
		_notify("En Survie, on ne supprime rien : J pour jeter au sol.")
		return false
	if inventory.held().is_empty():
		_notify("Rien en main à supprimer.")
		return false
	var gone := inventory.remove("bar", _held_index(), true)
	if gone.is_empty():
		return false
	show_choice("Supprimé : %s" % _thrown_name(gone))
	return true

# 0.0.7.31 (demande de l'utilisateur) : Détails (D + T) en jeu : l'inventaire s'ouvre sur les détails de l'objet en main.
func show_held_details() -> void:
	if not is_instance_valid(inventory_ui):
		return
	open_inventory()
	inventory_ui.show_held_details()

# Case de l'objet en main (objet lourd à deux mains : sa case).
func _held_index() -> int:
	var index: int = inventory.selected()
	var heavy: int = inventory.two_handed()
	return heavy if heavy >= 0 and index in Inventory.HANDS else index


# --- 0.0.8.10 (#202, demandes de l'utilisateur) : outils utiles et usure (règles : inventory.gd, TOOL_SPEEDS) ---
# L'outil en main (Survie) accélère son travail ; chaque travail fini l'use (Inventory.TOOL_WEAR_PER_SECOND coups par
# seconde de travail) ; à 0 coup, il casse : la tête et le manche tombent au sol.
func held_tool() -> Dictionary:
	if game_mode != Inventory.SURVIVAL:
		return {}
	var there := inventory.item("bar", _held_index())
	if there.is_empty() or not Inventory.is_stone_tool(there):
		return {}
	var units := Inventory.units(there)
	return units[-1] if not units.is_empty() else {}

func tool_speed(work: String) -> float:
	var tool := held_tool()
	return Inventory.tool_speed(tool, work) if not tool.is_empty() else 1.0

# Use l'outil en main après un travail de « seconds » s (seulement s'il l'a accéléré) ; rend vrai s'il casse.
func use_tool(work: String, seconds: float) -> bool:
	var tool := held_tool()
	# 0.0.8.24 (demande de l'utilisateur) : en Créatif, les outils ne s'usent pas.
	if tool.is_empty() or Inventory.tool_speed(tool, work) <= 1.0 or not survival():
		return false
	var index := _held_index()
	var there := inventory.item("bar", index).duplicate(true)
	# 0.1.2.5 (#274) : selon l'usure réglée ; rien à retirer : l'outil reste tel quel.
	var used := Inventory.worn_uses(tool.objet, maxi(1, roundi(seconds * Inventory.TOOL_WEAR_PER_SECOND)))
	if used <= 0:
		return false
	var left := Inventory.tool_left(tool) - used
	if left > 0:
		there.pile[-1].usure = left
		inventory._store().bar[index] = there
		inventory.changed.emit()
		inventory_unsaved = true
		return false
	# Cassé : la tête et le manche (une branche fendue) tombent à ses pieds.
	inventory.take_unit("bar", index)
	var head := {"objet": "tete_hache" if tool.objet == "hache_pierre" else "tete_pioche", "pierre": int(tool.get("pierre", 1)), "taille": int(tool.get("taille", 4))}
	var handle := {"objet": "branche", "fendue": 1}
	for key in ["essence", "age", "souplesse", "epaisseur", "fin", "longueur", "morte"]:
		if tool.has(key):
			handle[key] = tool[key]
	var aside := player.global_transform.basis.x * 0.4 - player.global_transform.basis.z * 0.4
	ground.drop(head, player.camera.global_position, clear_near(aside), _rest_height, 0.1)
	ground.drop(handle, player.camera.global_position, clear_near(aside + player.global_transform.basis.x * 0.3), _rest_height, 0.1)
	# 0.0.8.89 (#292) : le manche qui casse (avant : le choc de tout coup).
	play_sound("outil_casse", player.global_position, -2.0)
	_notify("%s s'est cassée : la tête et le manche sont au sol." % Inventory.ITEMS[tool.objet].nom)
	notice_time = 4.0
	inventory_unsaved = true
	return true
# « Caillou » ou « Caillou × 3 » (tout un tas).
static func _thrown_name(value: Dictionary) -> String:
	var amount := Inventory.count(value)
	return Inventory.item_name(value) + (" × %d" % amount if amount > 1 else "")

# Objets qui ne tiennent plus dans l'inventaire : posés au sol devant le joueur, jamais perdus (chacun tel qu'il est).
func drop_items(value: Dictionary) -> void:
	if not is_instance_valid(ground) or not is_instance_valid(player):
		return
	var near := clear_near(-player.global_transform.basis.z * 0.6)
	for unit in Inventory.units(value):
		if not release_animal(unit, near):
			ground.drop(unit, player.global_position + Vector3.UP, near, _rest_height)

# --- 0.0.7.5 : cueillir (demande de l'utilisateur : il faut vraiment viser la pomme ou la noisette) ---
# Les fruits des arbres proches (colonne du joueur et voisines) sont des petites sphères (trees.gd fruit_spots) ; le rayon
# de visée doit en traverser une, à portée, sans rien de solide devant (tronc, sol). Une marge de FRUIT_AIM sur leur rayon
# rend la visée moins difficile. Le fruit cueilli disparaît de cet arbre seulement (Trees.apply_picked) ; sauvegardé.
const FRUIT_AIM := 1.5
# 0.1.2.6 : la boîte des fruits de chaque modèle d'arbre : un arbre que le regard ne touche pas n'est pas fouillé fruit par fruit.
var _fruit_boxes := {}

func _fruit_box(tree: Node3D, spots: Array) -> AABB:
	var key := [tree.get_meta("kind"), tree.get_meta("size"), tree.get_meta("form")]
	if tree.has_meta("fruit_spots") or not _fruit_boxes.has(key):
		var box := AABB(spots[0][0], Vector3.ZERO)
		var largest := 0.0
		for spot: Array in spots:
			box = box.expand(spot[0])
			largest = maxf(largest, spot[1])
		box = box.grow(maxf(largest * FRUIT_AIM, 0.05) + 0.1)
		if tree.has_meta("fruit_spots"):
			return box
		_fruit_boxes[key] = box
	return _fruit_boxes[key]

func aimed_fruit(hit: Dictionary) -> Dictionary:
	if not is_instance_valid(player):
		return {}
	var origin: Vector3 = player.camera.global_position
	var direction: Vector3 = -player.camera.global_transform.basis.z
	var reach: float = player.break_reach
	# Rien de solide devant le fruit : le point visé (tronc, sol, rocher) doit être plus loin.
	if not hit.is_empty():
		reach = minf(reach, origin.distance_to(hit.position) + 0.15)
	var best := {}
	var here := _player_column()
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for tree in column_objects.get(here + Vector2i(dx, dz), []):
				if not is_instance_valid(tree) or not tree.is_in_group("trees") or not tree.has_meta("kind"):
					continue
				if tree.global_position.distance_to(origin) > reach + 12.0:
					continue
				var spots: Array = tree.get_meta("fruit_spots", Trees.fruit_spots(tree.get_meta("kind"), tree.get_meta("size"), tree.get_meta("form")))
				if spots.is_empty():
					continue
				var place: Transform3D = tree.global_transform
				var to_tree := place.affine_inverse()
				if _fruit_box(tree, spots).intersects_segment(to_tree * origin, to_tree * (origin + direction * reach)) == null:
					continue
				var picked: Array = picked_fruits.get(str(tree.get_meta("id", "")), []) + tree.get_meta("fruit_hidden", [])
				var scale: float = place.basis.get_scale().x
				for number in range(spots.size()):
					if number in picked:
						continue
					var center: Vector3 = place * spots[number][0]
					var radius: float = maxf(spots[number][1] * scale * FRUIT_AIM, 0.05)
					var offset: Vector3 = origin - center
					var along: float = offset.dot(direction)
					var gap: float = along * along - (offset.length_squared() - radius * radius)
					if gap < 0.0:
						continue
					var distance: float = -along - sqrt(gap)
					if distance < 0.0:
						distance = -along + sqrt(gap)
					if distance < 0.0 or distance > reach:
						continue
					if best.is_empty() or distance < best.distance:
						best = {"tree": tree, "number": number, "spot": spots[number], "distance": distance}
	return best

# keep faux (0.1.2.6, « Jeter ») : le fruit tombe au sol.
func _pick_fruit(fruit: Dictionary, keep := true) -> bool:
	var tree: Node3D = fruit.tree
	var spot: Array = fruit.spot
	var apple: bool = int(tree.get_meta("kind")) == Trees.APPLE
	# 0.0.7.6 : le fruit garde sa vraie taille dans l'arbre (diamètre, en mètres) : reposé, il reste le même.
	var diameter := snappedf(float(spot[1]) * 2.0 * tree.global_transform.basis.get_scale().x, 0.001)
	var value := {"objet": "pomme", "pile": [{"taille": int(spot[2]), "couleur": int(spot[3]), "diametre": diameter}]} if apple else {"objet": "noisette", "pile": [{"diametre": diameter}]}
	if keep:
		var result := inventory.add_to_selected(value)
		if result.added == 0:
			# 0.1.4 (#515) : Survie : cueilli quand même, il va derrière le joueur.
			var behind := put_behind(value, 0, tree.global_transform * (spot[0] as Vector3)) if survival() else 0
			if behind == 0:
				_notify(_refused_message(result.reason, value))
				return true
			tell_full(behind)
	elif is_instance_valid(ground):
		var from: Vector3 = tree.global_transform * (spot[0] as Vector3)
		ground.drop(Inventory.units(value)[0], from, from, _rest_height, 0.0)
	var id := str(tree.get_meta("id", ""))
	var picked: Array = picked_fruits.get(id, [])
	picked.append(int(fruit.number))
	picked_fruits[id] = picked
	objects_dirty = true
	# 0.0.7.12 : sans faire revenir les fruits des autres morceaux de l'arbre.
	Trees.apply_picked(tree, picked + tree.get_meta("fruit_hidden", []))
	var name: String = ("Pomme " + Inventory.APPLE_COLOR_NAMES[int(spot[3])]) if apple else "Noisette"
	show_choice("%s (%s)" % [name, Inventory.format_weight(Inventory.unit_weight(value))])
	# 0.0.8.76 : la main cueille, les feuilles bruissent.
	_grab_gesture({"objet": "feuilles"}, player.camera.global_position + player.camera.global_transform.basis.z * -1.5)
	return true

# R : ramasser l'objet visé (objet au sol ou petit caillou du monde), avec toutes ses caractéristiques.
# 0.0.7.5 (demande de l'utilisateur) : dans la case choisie de la barre ; barre pleine : dans une case libre de l'inventaire.
# Faux si rien n'est visé (jusqu'en 0.0.9.1, R faisait aussi courir ; depuis, Courir est sur Ctrl).
# 0.0.7.5 : aussi cueillir une pomme ou une noisette, seulement si la visée passe vraiment par elle.
# 0.0.8.15 (#238, demande de l'utilisateur) : clic de la molette sur un objet au sol (ou un caillou, un fruit). Survie :
# comme Ramasser (main, sinon l'autre main ou les poches, s'il reste de la place). Créatif : toujours dans la case choisie
# de la barre, même si on n'a pas cet objet ; ce qui y était va dans la première case libre de la grille.
func pick_aimed(hit: Dictionary) -> bool:
	if game_mode != Inventory.CREATIVE:
		return pick_up(hit)
	var chosen := inventory.selected()
	var before := inventory.take("bar", chosen)
	var took := pick_up(hit)
	if inventory.item("bar", chosen).is_empty():
		# 0.0.8.19 (signalé par l'utilisateur : la molette ne faisait rien en visant le sol) : en Créatif, aussi ce qu'on vise
		# dans le monde : la matière du sol (ou une motte sur l'herbe), une plante, un tronc d'arbre, la pierre d'un rocher.
		var copy := aimed_copy(hit)
		if copy.is_empty():
			# Rien pris (rien visé, trop loin) : la case reprend son objet.
			inventory.put("bar", chosen, before)
			return took
		inventory.put("bar", chosen, copy)
		show_choice(Inventory.item_name(copy))
	if not before.is_empty() and not Inventory.unlimited(before):
		for index in range(Inventory.GRID_SIZE):
			if inventory.usable("grid", index) and inventory.item("grid", index).is_empty():
				inventory.put("grid", index, before)
				break
	return true

func pick_up(hit: Dictionary) -> bool:
	# 0.0.9.11 (#189) : une cachette d'écureuil (au sol ou dans le tronc) : ses noisettes.
	var cache := aimed_cache(hit)
	if not cache.is_empty():
		return _take_cache(cache)
	var fruit := aimed_fruit(hit)
	if not fruit.is_empty():
		return _pick_fruit(fruit)
	# 0.0.8.23 : une branche, une tige ou un arbre couchés se visent comme pour les couper (aimed_wood : brindilles
	# comprises) ; avant, seulement par leur collision (leur pièce principale, et rien sous 6 cm d'épaisseur).
	var wood := aimed_wood(hit)
	if not wood.is_empty() and _tree_is_lying(wood.tree):
		return _pick_lying_wood({"collider": wood.tree, "position": wood.point})
	if hit.is_empty() or not is_instance_valid(hit.get("collider")):
		return false
	var collider: Node = hit.collider
	# 0.0.8.22 (demande de l'utilisateur) : une branche couchée (tombée d'un arbre) se ramasse aussi.
	if collider.is_in_group("trees"):
		return _pick_lying_wood(hit)
	if not (collider.is_in_group("ground_items") or collider.is_in_group("pebbles")):
		return false
	if player.camera.global_position.distance_to(hit.position) > player.break_reach + 0.01:
		_notify("Trop loin : %s m au plus." % str(snappedf(player.break_reach, 0.1)).replace(".", ","))
		return true
	var value := {}
	var picked_weight := 0.0
	var extra_text := ""
	if collider.is_in_group("ground_items"):
		var index: int = ground.index_of(collider)
		if index < 0:
			return false
		# 0.0.8.23 : un tas de feuilles : toutes celles qui tiennent.
		if ground.entries[index].item.get("objet", "") == "feuilles":
			# 0.0.8.65 (demande de l'utilisateur) : un morceau couché sous les feuilles (le bâton défeuillé) est pris d'abord.
			var behind := _lying_wood_behind(hit)
			if not behind.is_empty() and _pick_lying_wood(behind):
				return true
			return _pick_leaf_pile(index)
		# 0.1.4 (#515) : un tas de matière : autant de poignées qu'il en rentre, les autres restent en tas.
		if ground.heap_count(ground.entries[index].item) > 1:
			return _pick_heap(index)
		# 0.0.8.30 : un rameau feuillu d'avant (monde déjà commencé) : on prend son bâton, ses feuilles restent en un
		# petit tas là où il était.
		var twig: Dictionary = ground.entries[index].item
		var twig_spot: Vector3 = ground.entries[index].position if twig.get("objet", "") == "rameau" else Vector3.INF
		if twig_spot != Vector3.INF:
			twig = twig.duplicate(true)
			twig.objet = "tronc" if float(twig.get("epaisseur", 0.0)) >= 4.0 else "branche"
		# 0.0.8.65 : une torche plantée se reprend comme elle est (allumée ou non), plus plantée (0.0.8.84 : l'épieu aussi).
		if twig.has("plantee"):
			twig = twig.duplicate(true)
			twig.erase("plantee")
			twig.erase("penche")
		# 0.0.9.58 : un feu de camp allumé qu'on prend s'éteint (avant : en main, allumé, il ne brûlait plus : un feu éternel).
		var put_out: bool = twig.get("objet", "") == "feu_camp" and Fire.is_lit(twig)
		if put_out:
			twig = twig.duplicate(true)
			twig.allume = 0
		value = Inventory.single(twig)
		value.erase("graine")
		# 0.0.9.58 : pesé avant d'être pris : un sac plein pèse aussi ce qu'il porte.
		picked_weight = Inventory.unit_weight(value)
		var result := inventory.add_to_selected(value)
		if result.added == 0:
			_notify(_refused_message(result.reason, value))
			return true
		if put_out:
			extra_text = " · à rallumer à l'archet"
		ground.remove(index)
		if twig_spot != Vector3.INF:
			ground.drop({"objet": "feuilles", "essence": clampi(int(twig.get("essence", 0)), 0, 3), "tas": OLD_TWIG_LEAVES}, twig_spot, twig_spot, _rest_height, 0.0)
	else:
		var size: int = collider.get_meta("pebble").x
		if size > Inventory.PICKABLE_SIZE:
			_notify("Trop gros pour être ramassé : cassez-le d'abord.")
			return true
		# Le caillou du monde garde sa taille, sa forme, son orientation et les coups déjà reçus.
		var instance := {"taille": size, "forme": int(collider.get_meta("pebble").y), "rotation": deg_to_rad(float(collider.get_meta("rotation", 0.0)))}
		if int(pebble_hits.get(collider.get_meta("id"), 0)) > 0:
			instance.coups = int(pebble_hits.get(collider.get_meta("id"), 0))
		value = {"objet": PEBBLE_ITEMS[clampi(int(collider.get_meta("look", 0)), 0, 2)], "pile": [instance]}
		var result := inventory.add_to_selected(value)
		if result.added == 0:
			_notify(_refused_message(result.reason, value))
			return true
		var column: Vector2i = collider.get_meta("column")
		broken_pebbles[collider.get_meta("id")] = true
		pebble_hits.erase(collider.get_meta("id"))
		objects_dirty = true
		_show_column_pebbles(column)
		_build_pebble_bodies(column)
	show_choice("%s (%s)%s" % [Inventory.item_name(value), Inventory.format_weight(picked_weight if picked_weight > 0.0 else Inventory.unit_weight(value)), extra_text])
	notebook_mark("ramasser")
	# 0.0.8.17 (#224) : la main s'avance et attrape. 0.0.8.76 : avec le son de ce qu'elle prend.
	_grab_gesture(value, hit.get("position", player.global_position))
	return true

func _pick_heap(index: int) -> bool:
	var item: Dictionary = ground.entries[index].item
	var there: int = ground.heap_count(item)
	var value := {"objet": item.objet, "nombre": there}
	var result := inventory.add_to_selected(value)
	var took := int(result.added)
	if took < 1:
		_notify(_refused_message(result.reason, value))
		return true
	var at: Vector3 = ground.entries[index].position
	ground.set_heap(index, there - took)
	show_choice("%s × %d (%s)" % [Inventory.item_name(value), took, Inventory.format_weight(Inventory.unit_weight(value) * took)])
	notebook_mark("ramasser")
	_grab_gesture(value, at)
	return true

var harvest_key := ""
var harvest_time := 0.0
# 0.0.8.9 : R vient de ramasser un objet : pas de récolte avant de le relâcher.
var harvest_block := false

# Plante à fibres visée (cylindre autour de la plante, à portée de casse, rien de solide devant) : {} si aucune.
func aimed_plant(hit: Dictionary) -> Dictionary:
	if not is_instance_valid(player):
		return {}
	var origin: Vector3 = player.camera.global_position
	var direction: Vector3 = -player.camera.global_transform.basis.z
	var reach: float = player.break_reach
	if not hit.is_empty():
		reach = minf(reach, origin.distance_to(hit.position) + 0.15)
	var best := {}
	var here := _player_column()
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var column: Vector2i = here + Vector2i(dx, dz)
			for plant: Dictionary in plants_near(column):
				var id := Fibers.plant_id(plant)
				if cut_plants.has(id):
					continue
				var size: float = Plants.SIZES[int(plant.plante)] * float(plant.taille)
				var foot := Vector3(float(plant.x), terrain.height_at(float(plant.x), float(plant.z)) - 0.15, float(plant.z))
				# 0.0.8.4 (demande de l'utilisateur : sous certains angles, rien n'était récolté) : le regard doit passer près de
				# la tige (segment vertical du pied à AIM_HEIGHT de sa hauteur), sous n'importe quel angle, même de haut.
				var near := _ray_to_stem(origin, direction, reach, foot, size * Fibers.AIM_HEIGHT + 0.15)
				if near.is_empty() or near.gap > size * Fibers.AIM_RADIUS:
					continue
				if best.is_empty() or near.distance < best.distance:
					best = {"kind": "plante", "key": "plante/" + id, "id": id, "plant": plant, "column": column, "distance": near.distance}
	return best

# Plus courte distance entre le regard (de 0 à reach) et une tige verticale (pied, hauteur) : {gap, distance le long du
# regard}, ou {} si la tige est trop loin.
static func _ray_to_stem(origin: Vector3, direction: Vector3, reach: float, foot: Vector3, height: float) -> Dictionary:
	var w := origin - foot
	var b := direction.y
	var d := direction.dot(w)
	var e := w.y
	var denominator := 1.0 - b * b
	var t := 0.0
	var s := 0.0
	if denominator > 0.000001:
		t = (b * e - d) / denominator
	t = clampf(t, 0.0, reach)
	s = clampf(e + b * t, 0.0, height)
	# Recalcul du point du regard le plus proche du point de la tige trouvé.
	t = clampf((foot + Vector3.UP * s - origin).dot(direction), 0.0, reach)
	s = clampf(e + b * t, 0.0, height)
	var gap := (origin + direction * t).distance_to(foot + Vector3.UP * s)
	return {"gap": gap, "distance": t}

# Ce que R maintenu récolte : la plante visée, ou la liane du tilleul visé (la plus proche).
func aimed_harvest(hit: Dictionary) -> Dictionary:
	var plant := aimed_plant(hit)
	if not hit.is_empty() and is_instance_valid(hit.get("collider")):
		var tree: Node = hit.collider
		if tree.is_in_group("trees") and tree.get_meta("liane", false) == true and not tree.has_meta("falling") and not fallen_trees.has(str(tree.get_meta("id", ""))):
			var distance: float = player.camera.global_position.distance_to(hit.position)
			if distance <= player.break_reach + 0.01 and (plant.is_empty() or distance < plant.distance):
				return {"kind": "liane", "key": "liane/" + str(tree.get_meta("id", "")), "tree": tree, "distance": distance}
	if plant.is_empty():
		return aimed_grass(hit)
	return plant

# 0.0.8.63 (demande de l'utilisateur) : une plante à fibres (ortie, lin, herbes longues) ou une liane visée : le clic gauche
# maintenu, en mode « Casser / Récupérer des objets », la récolte (comme R maintenu) ; l'herbe du sol s'arrache toujours.
func aims_harvest() -> bool:
	if not is_instance_valid(player):
		return false
	var target := aimed_harvest(player.get_target())
	return not target.is_empty() and target.kind != "herbe"

# 0.0.8.8 : l'herbe du sol visée (terre herbeuse, à portée, pas encore arrachée) : {} sinon.
func aimed_grass(hit: Dictionary) -> Dictionary:
	if hit.is_empty() or not is_instance_valid(hit.get("collider")) or not is_instance_valid(player):
		return {}
	var collider: Node = hit.collider
	# 0.0.9.13 (#346, signalé par l'utilisateur : impossible de désherber au pied d'un noisetier, ses tiges cassaient) : le
	# bas d'un tronc ou d'une tige debout (sous GRASS_UNDER_TREE m), visé : l'herbe du sol juste derrière passe avant.
	if collider.is_in_group("trees"):
		hit = _ground_behind_trunk(hit)
		if hit.is_empty():
			return {}
		collider = hit.collider
	if collider.is_in_group("trees") or collider.is_in_group("ground_items") or collider.is_in_group("pebbles") or collider.is_in_group("rocks"):
		return {}
	var at: Vector3 = hit.position
	if player.camera.global_position.distance_to(at) > player.break_reach + 0.01 or hit.normal.y < 0.5:
		return {}
	# 0.0.8.9 (bug signalé par l'utilisateur : R n'arrachait rien) : le sol herbeux d'origine n'a pas de matière (-1).
	if _grass_skipped(at) or not ground_kind_under(at + Vector3.UP * 0.3) in [-1, SmoothTerrain.DIRT] or seen_kind(at + Vector3.DOWN * 0.1) in SEEN_LOOSE or water_surface(Vector2(at.x, at.z)) > at.y + 0.05:
		return {}
	var cell := Vector2i(roundi(at.x / SmoothTerrain.STEP), roundi(at.z / SmoothTerrain.STEP))
	return {"kind": "herbe", "key": "herbe/%d:%d" % [cell.x, cell.y], "point": at, "distance": player.camera.global_position.distance_to(at)}

# 0.0.9.13 (#346) : sous cette hauteur au-dessus du sol, viser une tige debout de noisetier vise l'herbe juste derrière.
const GRASS_UNDER_TREE := 0.6

# Le sol juste derrière le bas d'un tronc ou d'une tige debout visé (1,5 m au plus derrière) ; {} sinon.
func _ground_behind_trunk(hit: Dictionary) -> Dictionary:
	if not is_instance_valid(player) or player.camera == null or not is_instance_valid(terrain):
		return {}
	var tree: Node = hit.collider.get_meta("arbre", hit.collider)
	# Seulement les tiges du noisetier (un arbre se coupe au pied, comme avant).
	if not is_instance_valid(tree) or int(tree.get_meta("kind", -1)) != Trees.HAZEL or (tree is Node3D and _tree_is_lying(tree)) or tree.get_meta("liane", false) == true:
		return {}
	var at: Vector3 = hit.position
	if at.y - terrain.height_at(at.x, at.z) > GRASS_UNDER_TREE:
		return {}
	var from: Vector3 = player.camera.global_position
	var query := PhysicsRayQueryParameters3D.create(from, at + (at - from).normalized() * 1.5)
	var excluded: Array[RID] = [player.get_rid(), hit.get("rid", RID())]
	for attempt in range(6):
		query.exclude = excluded
		var found := get_world_3d().direct_space_state.intersect_ray(query)
		if found.is_empty() or not is_instance_valid(found.get("collider")):
			return {}
		if found.collider.is_in_group("ground"):
			return found
		if not (found.collider.is_in_group("trees") or found.collider.is_in_group("shoots")):
			return {}
		excluded.append(found.rid)
	return {}

# --- 0.1.2.6 (#370) : ce qu'on vise, pour le pinceau (brush.gd, resolve) ---
# Le plus proche passe d'abord : un fruit ou une cachette, une plante ou une branche (leurs visées à elles, sans collision),
# puis ce que touche le regard. player.gd ne le demande que si quelque chose a changé (update_gesture).
# aim_loose : un clic court ramasse ici quelque chose (bois au sol ou couché, fruit devant une branche).
var aim_loose := false

func aim_target(hit: Dictionary) -> String:
	aim_loose = false
	if not is_instance_valid(player) or player.camera == null:
		return ""
	# « Figer » : le clic est pour la forme, pas pour l'herbe ou la plante qu'on regarde.
	if hit.has("fige"):
		return "pierre" if terrain.is_stone(dig_center(hit)) else "terre"
	if not aimed_cache(hit).is_empty():
		return "objet"
	var wood := aimed_wood(hit)
	if not aimed_fruit(hit).is_empty():
		if wood.is_empty():
			return "objet"
		aim_loose = true
	var plant := aimed_harvest(hit)
	var kind := str(plant.get("kind", ""))
	if kind == "plante" and (wood.is_empty() or plant.distance < wood.distance):
		return kind
	if kind == "liane" and (wood.is_empty() or wood.tree == plant.tree or plant.distance < wood.distance):
		return kind
	if not wood.is_empty():
		# 0.0.9.13 (#346) : l'herbe au pied d'une tige de noisetier passe avant elle, pour un geste qui désherbe.
		if kind == "herbe" and player.gestures.resolve("herbe", player.held_kinds()).mode in [player.Brush.TAKE, player.Brush.PULL]:
			return kind
		var lying := _tree_is_lying(wood.tree)
		aim_loose = aim_loose or lying
		return "pin" if not lying and int(wood.tree.get_meta("kind", -1)) == Trees.PINE else "bois"
	if hit.is_empty() or not is_instance_valid(hit.get("collider")) or player.camera.global_position.distance_to(hit.position) > player.break_reach + 0.01:
		return ""
	var body: Node = hit.collider
	if body.is_in_group("trees") or body.is_in_group("shoots"):
		return "bois"
	if body.is_in_group("ground_items"):
		aim_loose = _ground_wood(hit) >= 0
		return "bois" if aim_loose else "objet"
	if body.is_in_group("pebbles"):
		return "caillou"
	if body.is_in_group("rocks"):
		return "rocher"
	if not body.is_in_group("ground"):
		return ""
	if kind == "herbe":
		return kind
	return "pierre" if terrain.is_stone(dig_center(hit)) else "terre"

# Clic court avec « Jeter » : un fruit tombe de l'arbre ; ce qui est déjà au sol y reste.
func drop_aimed(hit: Dictionary) -> bool:
	var fruit := aimed_fruit(hit)
	if not fruit.is_empty():
		return _pick_fruit(fruit, false)
	_notify("Ce pinceau laisse au sol : R ramasse (ou Alt + B).")
	return false

const FLAKE_TIP := "Conseil : avec un éclat tranchant en main, on récolte plus vite, surtout avec du silex (F → Tailler → Éclat tranchant)."
const FLAKE_TIP_EVERY_MS := 60000
var flake_tip_at := -FLAKE_TIP_EVERY_MS

# by_click (0.1.2.6, #370) : le clic gauche, selon le pinceau (« Jeter » : au sol ; jamais l'herbe derrière la plante) ; sinon R.
func step_harvest(delta: float, holding: bool, by_click := false) -> bool:
	if not holding:
		harvest_block = false
	if harvest_block:
		return false
	if not holding or not is_instance_valid(player):
		_harvest_stop()
		return false
	var target := aimed_harvest(player.get_target())
	if target.is_empty() or (by_click and target.kind == "herbe"):
		_harvest_stop()
		return false
	# 0.0.8.4 (demande de l'utilisateur : le lin, en touffes serrées, ne se récoltait presque jamais) : passer d'une plante à
	# une autre en visant ne remet pas le temps à zéro (seulement de plante à liane, ou en ne visant plus rien).
	if target.kind != harvest_key.get_slice("/", 0):
		harvest_key = target.key
		harvest_time = 0.0
	harvest_time += delta
	# 0.1.2.5 (#435) : temps du panneau de commandes ; une liane se récolte comme les fibres.
	var seconds := Fibers.HARVEST_SECONDS_CREATIVE if game_mode == Inventory.CREATIVE else Fibers.harvest_seconds("herbe" if target.kind == "herbe" else "fibres", held_blade_kind())
	# 0.0.8.21 (demande de l'utilisateur) : à mains nues, un petit conseil (au plus une fois par minute) : l'éclat tranchant
	# récolte plus vite.
	if target.kind != "herbe" and harvest_time <= delta and game_mode == Inventory.SURVIVAL and not holding_flake() and Time.get_ticks_msec() - flake_tip_at > FLAKE_TIP_EVERY_MS:
		flake_tip_at = Time.get_ticks_msec()
		_notify(FLAKE_TIP)
	show_ring(harvest_time / seconds)
	# 0.0.8.4 (demande de l'utilisateur) : la main droite saisit la plante (ou la liane) et tire par petits coups.
	if is_instance_valid(player.hand_view):
		player.hand_view.pull(harvest_time / seconds, harvest_time)
	_tug_sound(harvest_time - delta, harvest_time)
	if harvest_time < seconds:
		return false
	_harvest_stop()
	return harvest(target, not by_click or player.gesture.garder)

# 0.0.8.80 (#284, demande de l'utilisateur : aucun son en récoltant) : les tiges froissent à chaque petit coup de la main
# qui tire (first_person_hand.pull : sin(temps × 16), un coup toutes les 0,39 s) ; quand ça vient, un arrachement (une
# liane : plus long). Près du joueur, sans position (c'est sa main).
const TUG_RATE := 16.0
func _tug_sound(before: float, now: float) -> void:
	if is_instance_valid(sounds) and floori(maxf(before, 0.0) * TUG_RATE / TAU) != floori(now * TUG_RATE / TAU):
		sounds.play_near("tirer_tiges", -6.0)

func _pulled_sound(vine: bool = false) -> void:
	if is_instance_valid(sounds):
		sounds.play_near("arracher_liane" if vine else "arracher", -3.0)

func _harvest_stop() -> void:
	harvest_key = ""
	harvest_time = 0.0
	if is_instance_valid(player) and is_instance_valid(player.hand_view):
		player.hand_view.pull(0.0, 0.0)

func pull_grass(at: Vector3, collect: bool = false) -> bool:
	# Ramassée (mode « récupérer des objets ») : dans la case choisie ; sinon (ou si elle ne tient pas) : au sol.
	_set_grass(at, false)
	_pulled_sound()
	var picked := 0
	if collect:
		picked = int(inventory.add_to_selected({"objet": Fibers.GRASS_ITEM, "pile": [{}]}).added)
	# 0.1.4 (#515) : récupérée, mais plus de place (Survie) : derrière le joueur.
	if picked == 0 and collect and survival():
		tell_full(put_behind({"objet": Fibers.GRASS_ITEM, "pile": [{}]}, 0, at + Vector3.UP * 0.25))
	elif picked == 0 and is_instance_valid(ground):
		ground.drop({"objet": Fibers.GRASS_ITEM}, at + Vector3.UP * 0.25, at, _rest_height, 0.0)
	objects_dirty = true
	show_choice("Herbe arrachée")
	return true

# 0.0.8.9 (demande de l'utilisateur) : clic gauche maintenu sur l'herbe, modes « casser / arracher » (l'herbe arrachée
# reste au sol) et « casser / récupérer des objets » (elle est ramassée) : Fibers.GRASS_SECONDS, la main tire.
var weed_time := 0.0

func step_weed(delta: float, holding: bool) -> bool:
	if not holding or not is_instance_valid(player) or not player.left_mode in [1, 3]:
		if weed_time > 0.0 and is_instance_valid(player) and is_instance_valid(player.hand_view):
			player.hand_view.pull(0.0, 0.0)
		weed_time = 0.0
		return false
	# 0.0.8.15 (#239) : une plante visée s'arrache entière (avant l'herbe du sol).
	var hit: Dictionary = player.get_target()
	# 0.1.2.6 (#370) : seulement ce que visait le début du clic (« cible » vide : mode fixé, les deux).
	var target := aimed_plant(hit) if player.gesture.cible != "herbe" else {}
	if target.is_empty() and player.gesture.cible != "plante":
		target = aimed_grass(hit)
	if target.is_empty():
		weed_time = 0.0
		return false
	weed_time += delta
	var seconds := Fibers.HARVEST_SECONDS_CREATIVE if game_mode == Inventory.CREATIVE else Fibers.harvest_seconds(target.kind, held_blade_kind())
	show_ring(weed_time / seconds)
	if is_instance_valid(player.hand_view):
		player.hand_view.pull(weed_time / seconds, weed_time)
	_tug_sound(weed_time - delta, weed_time)
	if weed_time < seconds:
		return false
	weed_time = 0.0
	if is_instance_valid(player.hand_view):
		player.hand_view.pull(0.0, 0.0)
	if target.kind == "plante":
		return pull_plant(target, player.left_mode == 1)
	return pull_grass(target.point, player.left_mode == 1)
# 0.0.8.8 : un éclat tranchant dans une main (récolte plus rapide ; les orties piquent moins).
func holding_flake() -> bool:
	return _blade_hand() >= 0

# 0.1.2.5 (#435) : la sorte d'éclat en main (Inventory.BLADE_KINDS), "" : aucun.
func held_blade_kind() -> String:
	var hand := _blade_hand()
	return "" if hand < 0 else Inventory.blade_kind(inventory.item("bar", hand).objet)

# La main qui tient l'éclat (-1 : aucune) ; un dans chaque main : celui qui récolte le plus vite (d'origine, le silex).
func _blade_hand() -> int:
	var best := -1
	var fastest := INF
	for index in Inventory.HANDS:
		var id: String = inventory.item("bar", index).get("objet", "")
		if not Inventory.is_blade(id):
			continue
		var seconds := Fibers.harvest_seconds("fibres", Inventory.blade_kind(id))
		if seconds < fastest:
			best = index
			fastest = seconds
	return best

# 0.0.8.81 (demande de l'utilisateur : en récoltant des fibres, l'éclat ne s'usait pas) : une plante ou une liane coupée
# avec un éclat en main use cet éclat d'un usage (Survie), le plus usé de la pile d'abord ; usé : il disparaît. 0.1.2.5 : un éclat
# dans chaque main : celui qui sert (_blade_hand).
func _wear_flake() -> void:
	if game_mode != Inventory.SURVIVAL:
		return
	var hand := _blade_hand()
	var there := inventory.item("bar", hand)
	if not there.has("pile") or there.pile.is_empty():
		return
	var unit := 0
	for at in range(there.pile.size()):
		if Inventory.helper_left(Inventory.flat(there.objet, there.pile[at])) < Inventory.helper_left(Inventory.flat(there.objet, there.pile[unit])):
			unit = at
	var name := Inventory.item_name(there)
	if inventory.wear_helper("bar", hand, unit, 1).is_empty():
		_notify("%s s'est émoussé : il ne coupe plus." % name)

# keep faux (0.1.2.6, « Jeter ») : ce qui est récolté reste au sol.
func harvest(target: Dictionary, keep := true) -> bool:
	if target.kind == "herbe":
		return pull_grass(target.point)
	# 0.0.9.7 (#328) : la Ronronnelle se cueille entière (pas de fibres) : dans la main, comme arrachée.
	if target.kind == "plante" and int(target.plant.plante) == Plants.RONRONNELLE:
		return pull_plant(target, keep)
	_wear_flake()
	var value := {}
	if target.kind == "plante":
		var plant: Dictionary = target.plant
		value = {"objet": Fibers.PLANT_ITEMS[int(plant.plante)], "pile": []}
		for index in range(Fibers.fiber_count(plant)):
			value.pile.append({})
		cut_plants[target.id] = true
		# 0.0.8.15 (#239) : une plante plantée par le joueur repousse après PLANT_REGROW_SECONDS de jeu.
		if plant.has("id"):
			plant_regrow[target.id] = played_total() + PLANT_REGROW_SECONDS
		# 0.0.8.8 : une ortie pique : à mains nues, beaucoup ; coupée avec un éclat, un peu.
		if int(plant.plante) == Plants.NETTLE:
			hurt(Rules.points("points/ortie_couper", Fibers.NETTLE_CUT) if holding_flake() else Rules.points("points/ortie_arracher", Fibers.NETTLE_PULL), "ortie", _away_from_plant(plant) * NETTLE_KNOCK)
		_refresh_column_plants(target.column)
	else:
		var tree: Node3D = target.tree
		value = {"objet": Fibers.LIANE, "pile": [{}]}
		# 0.0.8.7 (demande de l'utilisateur) : on n'en prend qu'un morceau ; la liane du tronc raccourcit, et disparaît au
		# dernier (Fibers.LIANE_PARTS).
		var id := str(tree.get_meta("id", ""))
		cut_vines[id] = vines_taken(id) + 1
		_show_vine(tree)
	_pulled_sound(target.kind != "plante")
	objects_dirty = true
	var amount := Inventory.count(value)
	var added := int(inventory.add_to_selected(value).added) if keep else 0
	var rest: int = amount - added
	# 0.1.4 (#515) : ce qui ne rentre plus (Survie) : derrière le joueur.
	var behind := put_behind(value, added, player.camera.global_position - player.global_transform.basis.z * 0.3) if keep and survival() else 0
	if rest > 0 and behind == 0 and is_instance_valid(ground):
		var near := player.global_position - player.global_transform.basis.z * 0.8
		for unit in Inventory.units(value).slice(added):
			ground.drop(unit, player.camera.global_position - player.global_transform.basis.z * 0.3, near, _rest_height, 0.15)
	var name := Inventory.plural_name(value) if amount > 1 else Inventory.item_name(value).to_lower()
	show_choice("%d %s récoltée%s" % [amount, name, "s" if amount > 1 else ""] + ((" (%d derrière vous)" if behind > 0 else " (%d au sol)") % rest if rest > 0 else ""))
	tell_full(behind)
	notebook_mark("recolter")
	return true

# --- 0.0.8.15 (#239, demandes de l'utilisateur) : plantes et gazon dans l'inventaire ---
# Arracher une plante entière : clic gauche maintenu Fibers.PULL_PLANT_SECONDS (mode « Casser / Arracher » : elle tombe au sol ;
# « Casser / Récupérer des objets » : dans la main) ; l'ortie pique à mains nues. R donne toujours les fibres. Planter :
# clic droit « Poser » avec la plante en main, sur la terre ou l'herbe (pas sous l'eau) ; coupée (R), une plante plantée
# repousse après PLANT_REGROW_SECONDS de jeu. Gazon : « Récupérer des matériaux » sur l'herbe donne une motte (l'herbe
# disparaît là) ; posée (clic droit), l'herbe repousse autour, même sur un sol creusé. Tout est enregistré (objets.json).
const PLANT_REGROW_SECONDS := 600.0

func pull_plant(target: Dictionary, collect: bool) -> bool:
	var plant: Dictionary = target.plant
	var id: String = target.id
	var value := {"objet": PLANT_ITEMS[Plants.kind_of(plant.plante)], "pile": [{}]}
	if plant.has("id"):
		planted_plants = planted_plants.filter(func(other: Dictionary): return str(other.id) != id)
		plant_regrow.erase(id)
	else:
		removed_plants[id] = true
	cut_plants.erase(id)
	_pulled_sound()
	if int(plant.plante) == Plants.NETTLE:
		hurt(Rules.points("points/ortie_couper", Fibers.NETTLE_CUT) if holding_flake() else Rules.points("points/ortie_arracher", Fibers.NETTLE_PULL), "ortie", _away_from_plant(plant) * NETTLE_KNOCK)
	_replant_column(target.column)
	objects_dirty = true
	var foot := Vector3(float(plant.x), terrain.height_at(float(plant.x), float(plant.z)), float(plant.z))
	var picked := 0
	if collect:
		picked = int(inventory.add_to_selected(value).added)
	if picked == 0 and collect and survival():
		tell_full(put_behind(value, 0, foot + Vector3.UP * 0.3))
	elif picked == 0 and is_instance_valid(ground):
		ground.drop({"objet": value.objet}, foot + Vector3.UP * 0.3, foot, _rest_height, 0.0)
	show_choice("Plante arrachée : %s" % Inventory.item_name(value).to_lower())
	return true

func plant_held(hit: Dictionary) -> bool:
	if not _plant_spot(hit, "planter"):
		return false
	var one := inventory.pop_held()
	if one.is_empty():
		return false
	var at: Vector3 = hit.position
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([roundi(at.x * 100.0), roundi(at.z * 100.0), "plantee"])
	var plant := {"id": "p%d:%d" % [roundi(at.x * 100.0), roundi(at.z * 100.0)], "plante": Plants.kind_of(Inventory.ITEMS.get(one.objet, {}).get("plante", 0)), "x": at.x, "z": at.z, "taille": rng.randf_range(0.85, 1.1), "rotation": rng.randf_range(0.0, 360.0)}
	planted_plants = planted_plants.filter(func(other: Dictionary): return str(other.id) != plant.id)
	planted_plants.append(plant)
	cut_plants.erase(plant.id)
	_replant_column(plant_column(at.x, at.z))
	objects_dirty = true
	show_choice("Planté : %s" % Inventory.item_name(one).to_lower())
	notebook_mark("planter")
	return true

func lay_turf(hit: Dictionary) -> bool:
	if not _plant_spot(hit, "poser le gazon"):
		return false
	if inventory.pop_held().is_empty():
		return false
	_set_grass(hit.position, true)
	show_choice("Gazon posé : l'herbe repousse")
	notebook_mark("planter")
	return true

# Objets au sol d'une colonne proche : reposés sur le sol (terrain, rochers) s'il a bougé de plus de 2 cm sous eux.
func _rest_items_again(column: Vector2i) -> void:
	if not is_instance_valid(ground) or not is_inside_tree() or not _near_collision(Vector3i(column.x, 0, column.y)):
		return
	for index in range(ground.entries.size()):
		var entry: Dictionary = ground.entries[index]
		var at: Vector3 = entry.position
		if entry.has("hidden") or floori(at.x / SmoothTerrain.ZONE_SIZE) != column.x or floori(at.z / SmoothTerrain.ZONE_SIZE) != column.y:
			continue
		# 0.0.9.6 : ce qui flotte reste à la surface de l'eau.
		ground.rest_again(index, _float_height(at) if Meat.floats(str(entry.item.get("objet", ""))) or str(entry.item.get("objet", "")) == BALL_ITEM else _rest_height(at))

# --- 0.0.8.41 (#210, demandes de l'utilisateur) : un sac en filet posé au sol avec ses objets ; O + V (en le visant)
# l'ouvre : ses 4 cases apparaissent dans l'inventaire (« Sac au sol ») ; R le reprend (avec son contenu et son poids).
var open_bag_index := -1

func open_aimed_bag(hit: Dictionary) -> bool:
	if not is_instance_valid(ground) or hit.is_empty() or not is_instance_valid(hit.get("collider")) or not hit.collider.is_in_group("ground_items"):
		return false
	var index: int = ground.index_of(hit.collider)
	if index < 0 or not Inventory.is_bag(ground.entries[index].item):
		return false
	if player.camera.global_position.distance_to(hit.position) > player.break_reach + 0.01:
		_notify("Trop loin : %s m au plus." % str(snappedf(player.break_reach, 0.1)).replace(".", ","))
		return true
	var opened: Dictionary = inventory.open_ground_bag(ground.entries[index].item)
	ground.entries[index].item = opened
	open_bag_index = index
	objects_dirty = true
	open_inventory()
	notebook_mark("sac_sol")
	return true

# L'inventaire se ferme : le sac au sol aussi (son contenu rangé).
func close_ground_bag() -> void:
	if inventory.ground_bag.is_empty():
		return
	inventory.close_ground_bag()
	open_bag_index = -1
	objects_dirty = true
	if is_instance_valid(ground):
		ground.changed.emit()

# 0.0.8.48 (#262) : toutes les BAG_WEAR_EVERY s réelles, les sacs portés s'usent selon leur remplissage (Survie,
# Inventory.wear_bags) ; un sac à 0 casse : son contenu tombe au sol devant soi, le « Sac cassé » va dans l'inventaire
# (ou au sol s'il n'y a pas de place). Rien n'est perdu.
const BAG_WEAR_EVERY := 5.0
var _bag_wear_wait := BAG_WEAR_EVERY

func _update_bags(delta: float) -> void:
	_bag_wear_wait -= delta
	if _bag_wear_wait > 0.0:
		return
	_bag_wear_wait = BAG_WEAR_EVERY
	if not survival() or not is_instance_valid(inventory) or get_tree().paused:
		return
	for which in inventory.wear_bags(BAG_WEAR_EVERY / 60.0):
		# 0.1.4 (#515) : un animal dedans : le sac tient encore (un animal ne se pose pas au sol comme un objet, il pourrait se perdre).
		if not inventory.places_of_bag(which).any(func(place: Array) -> bool: return not Inventory.animal_of(inventory.item(place[0], place[1])).is_empty()):
			break_worn_bag(which)
	inventory_unsaved = true

func break_worn_bag(which: int) -> void:
	var result: Dictionary = inventory.break_bag(which)
	for value: Dictionary in result.contenu:
		drop_items(value)
	var broken := Inventory.single(result.sac)
	if inventory.add(broken) < 1:
		drop_items(broken)
	# 0.0.8.89 (#292) : le filet qui se déchire (avant : le choc de tout coup).
	if is_instance_valid(player):
		play_sound("sac_casse", player.global_position, -2.0)
	_notify("Le sac en filet s'est usé jusqu'au bout : c'est un « Sac cassé ». Son contenu est au sol devant vous.")
	notice_time = 5.0
	inventory_unsaved = true

# 0.0.8.45 : vise-t-on un sac en filet posé au sol (lui-même, à portée) ?
func aimed_ground_bag() -> bool:
	if not is_instance_valid(ground) or not is_instance_valid(player):
		return false
	var hit: Dictionary = player.get_target()
	if hit.is_empty() or not is_instance_valid(hit.get("collider")) or not hit.collider.is_in_group("ground_items"):
		return false
	if player.camera.global_position.distance_to(hit.position) > player.place_reach + 0.5:
		return false
	var index: int = ground.index_of(hit.collider)
	return index >= 0 and Inventory.is_bag(ground.entries[index].item)
