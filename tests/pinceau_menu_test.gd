extends SceneTree
# 0.1.2.6 (#370) : le panneau du pinceau (Alt + B, scripts/items/brush_menu.gd), dans une vraie partie, avec de vrais clics et de
# vraies touches : l'ordre des parties, chaque case, les pinceaux gardés (nom, favori, supprimer) et leurs dossiers, les formes et
# leurs bornes, « Restant », tourner et placer (tours, regard, pieds, décalage, souris), trop grand en rouge, molette et clavier, l'onglet
# du clic droit, les textes lisibles sur la neige et la nuit, et sa place à plusieurs tailles de fenêtre et de texte.
# Les formes sont lues dans brush.gd (SIZES) : une forme de plus ou de moins ne casse pas ce test.
const Brush = preload("res://scripts/player/brush.gd")
const Tile = preload("res://scripts/items/brush_tile.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const UiTheme = preload("res://scripts/menus/ui_theme.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const FOLDER := "res://.godot/essais/pinceau-menu-test/"
const NORMAL_TEXT := 13.0 / 18.0
const BIG_TEXT := 27.0 / 18.0
var checks := 0
var failures := 0
# Parties allées jusqu'au bout : une erreur au milieu arrête une partie sans rien dire d'autre.
var parts := 0
var world: Node3D
var player: CharacterBody3D
var menu: Control
var gestures: Brush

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
	for index in count:
		await process_frame

func rect(id: String) -> Rect2:
	return menu.tiles[id].get_global_rect()

func mouse(at: Vector2, button: MouseButton, alt := false) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = button
		event.pressed = pressed
		event.alt_pressed = alt
		root.push_input(event, true)
	await frames(2)

func click(id: String) -> void:
	menu.scroll.ensure_control_visible(menu.tiles[id])
	if menu._strip.is_ancestor_of(menu.tiles[id]):
		menu._strip_scroll.ensure_control_visible(menu.tiles[id])
	await frames(1)
	await mouse(rect(id).get_center(), MOUSE_BUTTON_LEFT)

func key(code: Key, shift := false) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		event.shift_pressed = shift
		root.push_input(event, true)
	await frames(2)

func focused() -> String:
	var owner := root.gui_get_focus_owner()
	var id: Variant = menu.tiles.find_key(owner)
	return id if id != null else str(owner)

func open(text := NORMAL_TEXT, window := Vector2i(1280, 720)) -> void:
	if world.brush_open:
		world.close_brush_menu()
	root.size = window
	world.text_scale = text
	await frames(2)
	world.open_action_menu()
	menu = world.brush_menu
	await frames(4)

# Repartir d'un joueur sans pinceau à lui, en Auto.
func reset() -> void:
	gestures.saved.clear()
	gestures.folders.clear()
	gestures.current = Brush.fresh()
	gestures.set_auto()
	await frames(2)

func _run() -> void:
	world = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await frames(10)
	player = world.player
	player.set_physics_process(false)
	gestures = player.gestures
	check(gestures.path.is_empty(), "this test never writes the player's own brushes")
	check(not is_instance_valid(world.brush_menu), "nothing is built before the first opening")
	await open()
	check(menu.is_open() and world.brush_open, "Alt + B opens the panel")
	await _layout()
	await _actions()
	await _brushes()
	await _folders()
	await _shapes()
	await _rest()
	await _placing()
	await _limit()
	await _wheel()
	await _keyboard()
	await _right_click()
	await _closing()
	await _places()
	_missing_image()
	_readable()
	world.queue_free()
	await frames(3)
	await _game()
	check(parts == 16, "every part ran to its end")
	print("RESULT: %d brush panel checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _layout() -> void:
	await reset()
	var tops := [rect("auto").position.y, rect("creuser").position.y, rect(Brush.SIZES.keys()[0]).position.y]
	check(tops[0] < tops[1] and tops[1] < tops[2], "brushes first, then what to do, then the shape")
	var across := true
	var before := -1.0
	for action: String in Brush.ACTIONS:
		across = across and rect(action).position.x > before and is_equal_approx(rect(action).position.y, tops[1])
		before = rect(action).position.x
	check(rect("auto").size.x / rect("auto").size.y > 0.8 and rect("auto").size.x / rect("auto").size.y < 1.25, "the top tiles are nearly square")
	check(across, "what to do: tiles side by side, in the order of the brush")
	check(rect("recuperer").position.x > before and rect("jeter").position.x > rect("recuperer").position.x, "keep and throw come after, apart")
	check(menu.steppers.values()[0].row.get_global_rect().position.x > rect(Brush.SIZES.keys()[-1]).position.x, "the size of the shape is beside the shapes")
	check(menu.view.get_global_rect().position.x > menu.steppers.values()[0].row.get_global_rect().position.x, "the drawing is beside its numbers")
	check(menu.gauge.get_global_rect().position.x > menu.view.get_global_rect().position.x, "the limit comes last")
	check(menu.tiles.auto.button_pressed and focused() == "auto", "Auto is chosen and has the keyboard")
	check(Brush.ACTIONS.keys().all(func(action: String) -> bool: return menu.tiles[action].on and menu.tiles[action].modulate.a < 1.0), "in Auto, every tile is on Yes, slightly faded")
	check(menu.stops().all(func(tile: Control) -> bool: return not tile.tooltip_text.is_empty()), "every button explains itself on hover")
	parts += 1

func _actions() -> void:
	await reset()
	await click("frapper")
	check(not gestures.is_auto() and not gestures.has("frapper") and gestures.has("creuser"), "a tile changed in Auto makes an own brush")
	check(menu.tiles.temp_0.button_pressed and menu.tiles.temp_0.caption == "Sans frapper" and not menu.tiles.auto.button_pressed, "it shows: Auto is left for a temporary brush")
	check(not menu.tiles.frapper.on and menu.tiles.creuser.on and menu.tiles.creuser.modulate.a == 1.0, "Yes and No are drawn on each tile")
	for action: String in Brush.ACTIONS:
		var was := gestures.has(action)
		await click(action)
		check(gestures.has(action) != was and menu.tiles[action].on == gestures.has(action), "a click changes « %s »" % action)
		if gestures.has(action) == false:
			await click(action)
	gestures.toggle("casser") if gestures.has("casser") else null
	await frames(2)
	check(not menu.tiles.transformations.on and not menu.tiles.originaux.on, "without Casser, what depends on it goes off too")
	await click("originaux")
	check(menu.tiles.casser.on, "and turning it on turns Casser on")
	await click("jeter")
	check(not gestures.keeps() and menu.tiles.jeter.button_pressed and not menu.tiles.recuperer.button_pressed, "throw instead of keep")
	await click("recuperer")
	check(gestures.keeps() and menu.tiles.recuperer.button_pressed, "keep again")
	await click("jeter")
	await click("auto")
	await click("objets")
	check(Brush.ACTIONS.keys().all(func(action: String) -> bool: return gestures.has(action) == (action != "objets")) and gestures.keeps(), "from Auto again, one click changes only that tile: nothing comes back from the brush before")
	parts += 1

func _brushes() -> void:
	await reset()
	await click("frapper")
	await click("nouveau")
	check(menu.naming.is_empty() and gestures.saved.size() == 1 and gestures.saved[0].nom == "Sans frapper" and gestures.chosen == 0 and gestures.temp == -1, "one click keeps it, with a name found for it")
	await click("renommer")
	menu.name_field.text = "  Récolte  "
	await key(KEY_ENTER)
	check(menu.tiles["0"].caption == "Récolte" and menu.tiles["0"].button_pressed and menu.tiles["0"].star, "it is in the list, chosen, a favourite")
	check(menu.tiles.garder.disabled, "nothing to save again yet")
	await click("objets")
	check(gestures.is_modified() and not menu.tiles.garder.disabled, "changed: a button offers to save it again")
	await click("garder")
	check(not gestures.is_modified() and not gestures.saved[0].cases.objets and menu.tiles.garder.disabled, "saved again")
	await click("renommer")
	check(menu.name_field.text == "Récolte", "renaming starts from the name")
	await key(KEY_ESCAPE)
	check(menu.is_open() and menu.naming.is_empty() and gestures.saved[0].nom == "Récolte", "Escape gives up the name, not the panel")
	await click("renommer")
	menu.name_field.text = "Mine"
	await click("valider")
	check(gestures.saved[0].nom == "Mine" and menu.tiles["0"].caption == "Mine", "renamed")
	await click("renommer")
	menu.name_field.text = "   "
	await key(KEY_ENTER)
	check(gestures.saved[0].nom == "Mine" and menu.naming.is_empty(), "an empty name changes nothing")
	await click("favori")
	check(not gestures.saved[0].favori and not menu.tiles["0"].star, "no longer a favourite")
	await click("favori")
	for index in Brush.FAVORITES:
		await click("nouveau")
	check(gestures.saved.size() == Brush.FAVORITES + 1 and gestures.favorites().size() == Brush.FAVORITES, "favourites are full")
	await click("favori")
	check(gestures.favorites().size() == Brush.FAVORITES and not menu.said.is_empty(), "one more favourite: a short word says why not")
	await click("0")
	check(gestures.chosen == 0 and menu.tiles["0"].button_pressed, "a click chooses a brush")
	var count := gestures.saved.size()
	await click("supprimer")
	check(gestures.saved.size() == count and menu.sure == "supprimer", "deleting: the first click only asks")
	var box: Rect2 = menu._ask_box.get_global_rect()
	check(menu._ask_box.is_visible_in_tree() and menu._ask_label.text == "Encore un clic : supprimer « %s ».\n%s" % [gestures.saved[0].nom, Brush.FOR_GOOD] and Rect2(Vector2.ZERO, menu._screen.size).encloses(box) and not box.intersects(rect("supprimer")), "and says where it goes, beside the button (0.1.4, #521): %s" % box)
	gestures.set_keep(not gestures.keeps())
	await frames(2)
	check(menu.sure.is_empty() and not menu._ask_box.visible, "anything else changed: the question is forgotten")
	await click("0")
	await click("supprimer")
	await click("supprimer")
	check(not menu._ask_box.visible, "deleted: nothing more to say (%s, %s, %d of %d, temp %d)" % [menu.asked, menu.sure, gestures.saved.size(), count, gestures.temp])
	check(gestures.saved.size() == count - 1 and menu.sure.is_empty() and menu.is_open(), "the second one deletes")
	await click("0")
	await click("supprimer")
	await click("creuser")
	await create_timer(menu.SURE_SECONDS + 0.3).timeout
	check(menu.sure.is_empty() and gestures.saved.size() == count - 1, "without a second click, it forgets")
	await click("auto")
	check(gestures.is_auto() and menu.tiles.auto.button_pressed, "back to Auto")
	await click("nouveau")
	check(not gestures.is_auto() and gestures.saved.size() == count and gestures.has("frapper"), "a brush made from Auto does the same as Auto")
	while gestures.saved.size() < Brush.BRUSHES_MAX:
		gestures.keep_as("Encore")
	await frames(2)
	check(menu.tiles.nouveau.disabled, "the list is full: no more brushes")
	parts += 1

func _shapes() -> void:
	await reset()
	for shape: String in Brush.SIZES:
		await click(shape)
		check(gestures.form() == shape and menu.tiles[shape].button_pressed, "the shape « %s » is chosen" % shape)
		var bounds: Dictionary = Brush.SIZES[shape]
		check(menu.DIMENSIONS.keys().all(func(each: String) -> bool: return menu.steppers[each].row.is_visible_in_tree() == (bounds.has(each) or each in Brush.STEP_KEYS)), "only the sizes of « %s » are shown" % shape)
		check(Brush.STEP_KEYS.all(func(each: String) -> bool: return bounds.has(each) or menu.steppers[each].less.disabled and menu.steppers[each].more.disabled and menu.steppers[each].rest.disabled and menu.steppers[each].number.text == "–"), "« %s »: the step of stairs keeps its place, in grey if there is none" % shape)
		for size: String in bounds:
			gestures.set_size(size, bounds[size][0])
			await frames(1)
			var line: Dictionary = menu.steppers[size]
			check(line.less.disabled and not line.more.disabled and line.number.text == str(bounds[size][0]), "%s, %s: − stops at the smallest" % [shape, size])
			await click(size + "_plus")
			check(gestures.sizes()[size] == bounds[size][0] + 1 and line.number.text == str(bounds[size][0] + 1), "%s, %s: + adds one" % [shape, size])
			await click(size + "_moins")
			check(gestures.sizes()[size] == bounds[size][0], "%s, %s: − takes one off" % [shape, size])
			gestures.set_size(size, bounds[size][1])
			await frames(1)
			check(line.more.disabled and not line.less.disabled, "%s, %s: + stops at the biggest" % [shape, size])
	check(not Brush.SIZES.has("tunnel") and not menu.tiles.has("tunnel"), "no more tunnel: a cube, a box and two stairs")
	check(menu.steppers.hauteur.more.tooltip_text.begins_with("Hauteur du passage") and menu.steppers.marches.real.text == " marches", "stairs: the height to pass under, and a number of steps")
	gestures.set_size("marches", 1)
	gestures.set_size("hauteur", 5)
	await frames(1)
	check(menu.limit_label.text == "%d / %d" % [gestures.volume(), world.gesture_limit()] and menu.steppers.marches.real.text == " marche", "one step")
	check(menu.limit_help(20, 8, true, true).begins_with("Une marche en 3 gestes") and menu.limit_help(16, 8, true).begins_with("Une tranche en 2 gestes"), "what does not fit in one gesture says how many")
	await click("pave")
	check(menu.steppers.hauteur.more.tooltip_text.begins_with("Hauteur : "), "a box: a plain height again")
	await click("escalier_descend")
	check(menu.meters(1) == "50 cm" and menu.meters(4) == "2 m" and menu.meters(5) == "2,5 m", "sizes in real measures")
	await click("tout")
	check(gestures.takes_all(true) and menu.tiles.tout.button_pressed, "every matter")
	await click("meme_matiere")
	check(not gestures.takes_all(true) and menu.tiles.meme_matiere.button_pressed, "only the matter aimed at")
	var drawn: int = menu.view.redraws
	await frames(10)
	check(menu.view.redraws == drawn, "the drawing is not redrawn when nothing changes")
	if gestures.has("creuser"):
		await click("creuser")
	check(menu._shape_groups[0].modulate.a < 0.9, "a brush that does not dig: its shape is faded")
	parts += 1

func _folders() -> void:
	await reset()
	await click("frapper")
	gestures.keep_as("Un")
	gestures.keep_as("Deux")
	await frames(2)
	await click("nouveau_dossier")
	check(menu.naming == "nouveau_dossier" and menu.name_field.has_focus(), "a new folder asks its name")
	menu.name_field.text = "Mine"
	await key(KEY_ENTER)
	check(gestures.folders == ["Mine"] and menu.tiles.dossier_0.badge == "0" and focused() == "dossier_0", "the folder is there, empty")
	await click("ranger")
	check(menu.putting and menu.tiles.has("ranger_0") and not menu.tiles.has("ranger_dehors"), "putting a brush away shows the folders")
	await key(KEY_ESCAPE)
	check(menu.is_open() and not menu.putting and gestures.saved[1].dossier.is_empty(), "Escape gives up")
	await click("ranger")
	await click("ranger_0")
	check(gestures.saved[1].dossier == "Mine" and menu.folder == "Mine" and menu.tiles.has("1") and not menu.tiles.has("0"), "put away: its folder opens, with only its brushes")
	await click("nouveau")
	check(gestures.saved[2].dossier == "Mine" and menu.folder == "Mine", "keeping a brush puts it in the open folder")
	check(menu.tiles["2"].button_pressed and not menu.tiles.sortir.button_pressed and not ["dossier_renommer", "dossier_supprimer"].any(func(id: String) -> bool: return menu.tiles.has(id)), "in an open folder, the brush is the chosen one, and the folder has no buttons of its own")
	await click("sortir")
	check(menu.folder == "Mine" and menu.held == "Mine" and menu.tiles.sortir.button_pressed and not menu.tiles["2"].button_pressed, "a click on the open folder chooses it")
	check(not menu.tiles.renommer.disabled and not menu.tiles.supprimer.disabled and ["favori", "ranger", "garder"].all(func(id: String) -> bool: return menu.tiles[id].disabled), "the grey frame is then for the folder: its name, or away")
	await click("sortir")
	check(menu.folder.is_empty() and menu.held == "Mine" and menu.tiles.has("0") and not menu.tiles.has("1") and menu.tiles.dossier_0.badge == "2" and menu.tiles.dossier_0.button_pressed, "a click more closes it, still chosen, with how many it has")
	check(gestures.chosen == 2, "the brush in hand has not changed")
	await click("renommer")
	check(menu.naming == "dossier_renommer" and menu.name_field.text == "Mine", "closed too: its name, in its place")
	await key(KEY_ESCAPE)
	check(menu.held == "Mine" and focused() == "renommer", "given up, still chosen")
	await click("0")
	check(menu.held.is_empty() and menu.tiles["0"].button_pressed and not menu.tiles.dossier_0.button_pressed and not menu.tiles.favori.disabled, "a brush: the frame is for it again")
	await click("dossier_0")
	check(menu.folder == "Mine" and menu.held == "Mine" and focused() == "sortir" and menu.tiles.sortir.button_pressed, "one click chooses a folder and opens it")
	await click("2")
	gestures.toggle("objets")
	await frames(2)
	check(gestures.is_modified(), "a brush changed")
	await click("sortir")
	await click("supprimer")
	check(menu.sure == "dossier_supprimer" and gestures.saved.size() == 3, "the cross asks about the folder")
	await click("2")
	check(menu.sure.is_empty() and menu.held.is_empty() and gestures.is_modified() and not menu.tiles.garder.disabled, "back to the brush in hand: its changes are still there, the question is forgotten")
	await click("sortir")
	gestures.toggle("objets")
	await frames(2)
	check(menu.held.is_empty() and menu.tiles["2"].button_pressed, "changing a setting: the brush again")
	await click("ranger")
	await click("ranger_dehors")
	check(gestures.saved[2].dossier.is_empty() and menu.folder.is_empty(), "and a brush can leave it")
	await click("dossier_0")
	await click("renommer")
	menu.name_field.text = "Grotte"
	await key(KEY_ENTER)
	check(gestures.folders == ["Grotte"] and gestures.saved[1].dossier == "Grotte" and menu.folder == "Grotte" and menu.held == "Grotte" and menu.tiles.sortir.caption == "Grotte" and focused() == "sortir", "renamed, still open, its brushes with it")
	gestures.add_folder("Maison")
	await frames(2)
	await click("sortir")
	await click("renommer")
	menu.name_field.text = "Maison"
	await key(KEY_ENTER)
	check(menu.naming == "dossier_renommer" and not menu.said.is_empty() and gestures.folders == ["Grotte", "Maison"], "a name already taken: a short word, and the name stays open")
	await key(KEY_ESCAPE)
	check(menu.naming.is_empty() and menu.folder == "Grotte", "Escape keeps the old name")
	await click("supprimer")
	check(gestures.folders.size() == 2 and menu.sure == "dossier_supprimer", "deleting a folder: the first click only asks")
	await click("supprimer")
	check(gestures.folders == ["Maison"] and gestures.saved.size() == 3 and gestures.saved[1].dossier.is_empty() and menu.folder.is_empty() and menu.held.is_empty() and menu.tiles.has("1"), "deleted: its brushes stay, out of it")
	gestures.move_to(0, "Maison")
	await click("auto")
	gestures.choose(0)
	await frames(2)
	check(menu.folder == "Maison" and menu.tiles["0"].button_pressed, "a brush chosen elsewhere (Alt + wheel) opens its folder")
	while gestures.folders.size() < Brush.FOLDERS_MAX:
		gestures.add_folder("Dossier %d" % gestures.folders.size())
	await click("sortir")
	check(menu.tiles.nouveau_dossier.disabled, "no more folders than the most")
	var tall: float = menu.panel.size.y
	await reset()
	check(tall - menu.panel.size.y < 16.0, "many folders stay on one line: only a scroll bar more (%d px)" % (tall - menu.panel.size.y))
	# Aucun dossier encore : ranger en crée un, et y met le pinceau.
	gestures.toggle("frapper")
	gestures.keep_as("Seul")
	await frames(2)
	await click("ranger")
	menu.name_field.text = "Neuf"
	await key(KEY_ENTER)
	check(gestures.folders == ["Neuf"] and gestures.saved[0].dossier == "Neuf" and menu.folder == "Neuf" and not menu.putting, "no folder yet: putting away makes one")
	parts += 1

# « Restant » : ce que la limite laisse encore à une dimension, sans toucher aux autres.
func _rest() -> void:
	await reset()
	var most: int = world.gesture_limit()
	gestures.toggle("frapper")
	for shape: String in Brush.SIZES:
		gestures.set_shape(shape)
		for size: String in Brush.SIZES[shape]:
			for other: String in Brush.SIZES[shape]:
				gestures.set_size(other, Brush.SIZES[shape][other][0])
			await frames(1)
			var before := gestures.sizes().duplicate()
			var rest := gestures.rest(size, most)
			var button: Button = menu.tiles[size + "_reste"]
			check(button.tooltip_text == "Restant : %d" % rest and button.disabled == (rest == before[size]), "%s, %s: what is left (%d) is said on hover" % [shape, size, rest])
			if not button.disabled:
				await click(size + "_reste")
			before[size] = rest
			check(gestures.sizes() == before and button.disabled, "%s, %s: takes what is left, and only that" % [shape, size])
	var after: Button = menu.tiles.largeur_reste
	check(after.get_index() == menu.tiles.largeur_plus.get_index() + 1, "it comes right after +")
	parts += 1

func _placing() -> void:
	await reset()
	world.set_game_mode(Inventory.SURVIVAL)
	var settings := ["souris_zone", "tourner_gauche", "tourner_droite", "tourner_haut", "tourner_bas", "regard", "souris_sens", "souris_placer", "pieds", "decaler_cote_plus", "decaler_hauteur_plus", "decaler_avant_plus", "remettre"]
	for shape: String in [Brush.BOX, Brush.Shapes.CUBE]:
		await click(shape)
		check(gestures.is_auto() and settings.all(func(id: String) -> bool: return menu.tiles[id].is_visible_in_tree()), "%s, even in Auto: turning and placing are always in sight" % shape)
	check(rect("tourner_bas").position.x < rect("regard").position.x and rect("regard").position.x < rect("pieds").position.x and rect("pieds").position.x < rect("decaler_cote_plus").position.x and rect("decaler_avant_plus").position.x < rect("remettre").position.x, "turning, then placing, then putting back")
	check(rect("decaler_cote_plus").position.x == rect("decaler_avant_plus").position.x and rect("decaler_cote_plus").end.y <= rect("decaler_hauteur_plus").position.y and rect("decaler_hauteur_plus").end.y <= rect("decaler_avant_plus").position.y, "the three moves are one under the other, like the sizes")
	check(rect("souris_zone").position.y < rect("tourner_bas").position.y and rect("souris_zone").position.x > rect("cote_plus").position.x, "the area shown with the mouse is with the sizes")
	check(rect("souris_sens").position.x < rect("pieds").position.x and rect("souris_sens").position.x > rect("tourner_bas").position.x and menu.tiles.regard.caption == "À la vue", "the direction shown with the mouse is with the turns")
	check(rect("souris_placer").end.y <= rect("pieds").position.y and is_equal_approx(rect("souris_placer").size.x, rect("pieds").size.x) and is_equal_approx(rect("souris_placer").position.x, rect("pieds").position.x), "placed with the mouse: just above « at the feet », as wide")
	check(menu.tiles.remettre.disabled, "nothing to put back")
	await click("tourner_droite")
	check(not gestures.is_auto() and gestures.turns() == Vector2i(1, 0) and menu.tiles.has("temp_0"), "turning in Auto makes an own brush")
	await click("remettre")
	for axis: String in Brush.OFFSETS:
		var id := "decaler_" + axis
		var place := Brush.OFFSETS.find(axis)
		await click(id + "_plus")
		check(gestures.offset(true)[place] == 2 and menu.steppers[id].number.text == "+1" and menu.view._offset == gestures.offset(true), "%s: one block more, drawn too" % id)
		await click(id + "_plus")
		check(menu.steppers[id].more.disabled and gestures.offset(true)[place] == 4, "%s: two blocks at most in Survie" % id)
		for index in 4:
			await click(id + "_moins")
		check(gestures.offset(true)[place] == -4 and menu.steppers[id].less.disabled and menu.steppers[id].number.text == "−2", "%s: both ways" % id)
	check(not menu.tiles.remettre.disabled, "now there is something to put back")
	await click("remettre")
	check(gestures.offset(true) == Vector3i.ZERO and menu.tiles.remettre.disabled, "put back")
	for way: String in menu.TURNS:
		await click("tourner_" + way)
		var turned := Vector2i(posmod(menu.TURNS[way][0], 4), posmod(menu.TURNS[way][1], 4))
		check(gestures.turns() == turned and menu.view._turns == turned and not menu.tiles["tourner_" + way].button_pressed, "a quarter turn: %s" % way)
		await click("remettre")
	await click("regard")
	check(gestures.follows_look() and menu.tiles.regard.on and menu.view._looks, "it can follow the look")
	await click("regard")
	check(menu.tiles.figer.is_visible_in_tree() and not menu.tiles.figer.on, "« Figer », off at first")
	await click("inverser")
	check(gestures.is_inverted() and menu.tiles.inverser.on and menu.tiles.inverser.button_pressed and menu.view.back and not menu.tiles.remettre.disabled, "inverted: lit, and drawn the other way")
	await click("remettre")
	check(not gestures.is_inverted() and not menu.tiles.inverser.button_pressed and not menu.view.back and menu.tiles.remettre.disabled, "put back: off")
	await click("pieds")
	check(gestures.at_feet() and menu.tiles.pieds.on, "at the feet")
	check(menu.tiles.tourner_haut.disabled and menu.tiles.tourner_bas.disabled and not menu.tiles.tourner_gauche.disabled, "at the feet, it only turns flat")
	await click("auto")
	check(not menu.tiles.pieds.on and menu.tiles.remettre.disabled, "Auto: nothing is placed")
	await click("creuser")
	check(not gestures.at_feet() and gestures.offset(true) == Vector3i.ZERO and not gestures.is_moved(), "and the place of the brush before does not come back")
	await click("escalier_monte")
	check(settings.all(func(id: String) -> bool: return menu.tiles[id].is_visible_in_tree()) and ["regard", "tourner_haut", "tourner_bas"].all(func(id: String) -> bool: return menu.tiles[id].disabled) and menu.tiles.pieds.on and not menu.tiles.pieds.disabled, "stairs start at the feet, flat: these in grey, nothing moves (0.1.3.11)")
	await click("pieds")
	check(not gestures.starts_at_feet() and not menu.tiles.pieds.on and not menu.tiles.remettre.disabled, "stairs too can leave the feet")
	await click("remettre")
	check(gestures.starts_at_feet() and menu.tiles.pieds.on and menu.tiles.remettre.disabled, "and come back to them")
	check(["souris_zone", "souris_sens", "souris_placer", "tourner_gauche", "tourner_droite", "decaler_cote_plus", "decaler_hauteur_plus", "decaler_avant_plus"].all(func(id: String) -> bool: return not menu.tiles[id].disabled), "and the rest works for them too")
	await click("inverser")
	check(gestures.takes_steps() and menu.view.placing and menu.view.shape == Brush.Shapes.STAIRS_DOWN and menu.tiles.inverser.tooltip_text.contains("enlève"), "stairs inverted: the placed steps that leave, drawn from the top")
	await click("inverser")
	check(not gestures.is_moved() and not menu.view.placing, "and off again")
	await click("tourner_droite")
	await click("decaler_hauteur_plus")
	check(gestures.turns() == Vector2i(1, 0) and gestures.offset(true) == Vector3i(0, 2, 0) and menu.view._turns == Vector2i(1, 0) and menu.view._offset == Vector3i(0, 2, 0), "stairs turned and moved, drawn too")
	await click("marche_hauteur_plus")
	check(gestures.step() == Vector2i(2, 2) and menu.view.one == Vector2i(2, 2), "a higher step, drawn too")
	await click("pave")
	check(not menu.tiles.pieds.disabled and gestures.turns() == Vector2i.ZERO and gestures.offset(true) == Vector3i.ZERO and menu.tiles.remettre.disabled, "back to a box: its own place")
	await click("escalier_monte")
	await click("remettre")
	check(not gestures.is_moved() and gestures.step() == Vector2i(2, 2) and menu.tiles.remettre.disabled, "put back: the place, not the sizes")
	await click("pave")
	var on_offset: Vector2 = menu.steppers.decaler_cote.row.get_global_rect().get_center()
	await mouse(on_offset, MOUSE_BUTTON_WHEEL_UP)
	check(gestures.offset(true).x == 2, "the wheel works there too")
	world.set_game_mode(Inventory.CREATIVE)
	menu.refresh()
	gestures.set_offset("avant", 49, false)
	await frames(2)
	await click("decaler_avant_plus")
	check(gestures.offset(false).z == 100 and menu.steppers.decaler_avant.more.disabled, "fifty blocks in Créatif")
	# − et + maintenus : le nombre continue tout seul, puis s'arrête.
	var down := InputEventMouseButton.new()
	down.position = rect("decaler_avant_moins").get_center()
	down.global_position = down.position
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	root.push_input(down, true)
	await create_timer(1.0).timeout
	var up: InputEventMouseButton = down.duplicate()
	up.pressed = false
	root.push_input(up, true)
	await frames(2)
	var held := gestures.offset(false).z
	check(held < 96, "held down, − goes on by itself (%d blocks)" % (held / 2))
	await create_timer(0.3).timeout
	check(gestures.offset(false).z == held, "and stops when released")
	await click("tourner_droite")
	var turned_before := gestures.turns()
	await click("souris_sens")
	check(not menu.is_open() and not world.brush_open and player.picking, "showing the direction with the mouse goes back to the game too")
	player.cancel_corners()
	await frames(3)
	check(menu.is_open() and gestures.turns() == turned_before and menu.view._turns == turned_before, "giving up: the panel comes back with the turns of before")
	check(gestures.set_direction(Vector3i.FORWARD, Vector3i.RIGHT, Vector3i.FORWARD), "a direction shown with the mouse")
	await frames(1)
	check(menu.view._turns == gestures.turns() and menu.tiles.remettre.disabled == not gestures.is_moved(), "is drawn in the panel")
	var moved_before: Vector3i = gestures.offset(false)
	await click("souris_placer")
	check(not menu.is_open() and not world.brush_open and not player.picking and not gestures.starts_at_feet() and gestures.offset(false) == moved_before, "placing with the mouse: back in the game at once, no longer at the feet, moved as before")
	world.open_action_menu()
	await frames(3)
	await click("souris_zone")
	check(not menu.is_open() and not world.brush_open and player.picking, "choosing with the mouse goes back to the game")
	player.cancel_corners()
	await frames(3)
	check(menu.is_open(), "giving up comes back to the panel")
	gestures.set_corners(Vector3i.ZERO, Vector3i(2, 3, -4), Vector3i.FORWARD, false)
	await frames(1)
	check(menu.tiles.pave.button_pressed and menu.steppers.largeur.number.text == "3" and menu.steppers.hauteur.number.text == "4" and menu.steppers.profondeur.number.text == "5" and menu.tiles.remettre.disabled, "the box shown with the mouse is in the numbers")
	world.set_game_mode(Inventory.SURVIVAL)
	await reset()
	parts += 1

func _limit() -> void:
	await reset()
	var most: int = world.gesture_limit()
	var shape: String = Brush.SIZES.keys()[0]
	await click(shape)
	for size: String in Brush.SIZES[shape]:
		gestures.set_size(size, Brush.SIZES[shape][size][1])
	await frames(2)
	check(not menu.gauge.red and menu.gauge.used <= most, "in Auto, the gesture shrinks to the limit: never red")
	check(menu.view.dims != gestures.size() and not menu.view.ghosts.is_empty(), "what it leaves is drawn transparent")
	await click("frapper")
	check(not gestures.fits(most) and menu.gauge.red and menu.view.too_big, "too big with an own brush: limit and drawing in red")
	check(menu.limit_label.text == "%d / %d" % [gestures.volume(), most], "with both numbers")
	check(menu.limit_help(gestures.volume(), most, false).begins_with("Trop grand"), "and on hover, the click does nothing")
	for size: String in Brush.SIZES[shape]:
		gestures.set_size(size, Brush.SIZES[shape][size][0])
	await frames(2)
	check(not menu.gauge.red and not menu.view.too_big, "small again: no more red")
	parts += 1

func _wheel() -> void:
	await reset()
	var size: String = Brush.SIZES[gestures.form()].keys()[0]
	var on_number: Vector2 = menu.steppers[size].row.get_global_rect().get_center()
	var was: int = gestures.sizes()[size]
	await mouse(on_number, MOUSE_BUTTON_WHEEL_UP)
	check(gestures.sizes()[size] == was + 1, "the wheel on a number changes it")
	await mouse(on_number, MOUSE_BUTTON_WHEEL_DOWN)
	check(gestures.sizes()[size] == was, "both ways")
	menu.focus("creuser")
	await mouse(rect("creuser").get_center(), MOUSE_BUTTON_WHEEL_DOWN)
	check(focused() == "casser" and gestures.is_auto(), "elsewhere, the wheel goes to the next tile and changes nothing")
	await mouse(rect("creuser").get_center(), MOUSE_BUTTON_WHEEL_UP)
	check(focused() == "creuser", "and back")
	gestures.toggle("frapper")
	gestures.keep_as("Favori")
	await click("auto")
	await mouse(rect("creuser").get_center(), MOUSE_BUTTON_WHEEL_DOWN, true)
	check(gestures.chosen == 0 and menu.tiles["0"].button_pressed, "Alt + wheel goes through the favourites, as in the game")
	parts += 1

func _keyboard() -> void:
	await reset()
	menu.focus("creuser")
	await key(KEY_RIGHT)
	check(focused() == "casser", "the arrows move between tiles")
	await key(KEY_DOWN)
	check(rect(focused()).position.y > rect("casser").position.y, "down goes to the shape")
	await key(KEY_UP)
	check(is_equal_approx(rect(focused()).position.y, rect("casser").position.y), "up comes back")
	menu.focus("frapper")
	await key(KEY_ENTER)
	check(not gestures.has("frapper") and focused() == "frapper", "Enter changes the tile, and stays on it")
	await key(KEY_SPACE)
	check(gestures.has("frapper"), "Space too")
	check(menu.tiles.frapper.has_theme_stylebox("focus"), "the keyboard place has its outline")
	var seen := {}
	var many: int = menu.stops().size()
	for index in many:
		seen[root.gui_get_focus_owner()] = true
		await key(KEY_TAB)
	check(seen.size() == many and focused() == "frapper", "Tab goes everywhere, then round again")
	await key(KEY_TAB, true)
	check(focused() != "frapper", "Shift + Tab goes back")
	parts += 1

func _right_click() -> void:
	await reset()
	var left: float = menu.panel.size.y
	await click("clic_droit")
	check(menu.right_tab and menu.tiles.droit_0.is_visible_in_tree() and not menu.tiles.creuser.is_visible_in_tree(), "the right-click tab")
	# Le même modèle que l'onglet gauche (0.1.3.11) : pas plus haut, et ce qu'ils ont tous les deux aux mêmes places.
	check(menu.panel.size.y <= left and is_equal_approx(menu.scroll.size.y, menu._content.get_combined_minimum_size().y), "it only takes the height it needs (%d, %d)" % [menu.panel.size.y, left])
	var places_of := func(ids: Array) -> Array: return ids.map(func(id: String) -> Rect2: return rect(id))
	var common := ["cube", "pave", "escalier_monte", "escalier_descend", "largeur_plus", "souris_zone", "marche_hauteur_plus", "tourner_gauche", "souris_sens", "souris_placer", "pieds", "decaler_avant_plus", "remettre"]
	for shape: String in ["pave", "escalier_descend"]:
		var places := {}
		for right: bool in [false, true]:
			menu.show_tab(right)
			await click(shape)
			await frames(2)
			for id: String in common:
				places[id] = places.get(id, []) + [rect(id)]
		check(common.all(func(id: String) -> bool: return places[id][0].position.distance_to(places[id][1].position) < 1.0), "%s: from one tab to the other, nothing common moves" % shape)
	# D'une forme à l'autre non plus, « Aplanir » compris ; les cinq tailles d'un escalier à la suite, serrées mais faciles à cliquer.
	var steady := common.filter(func(id: String) -> bool: return id != "largeur_plus")
	var there: Array = places_of.call(steady)
	var tall: float = menu.panel.size.y
	for shape: String in Brush.SIZES:
		await click(shape)
		check(places_of.call(steady) == there and menu.panel.size.y == tall, "%s: nothing moves" % shape)
	await click("droit_1")
	check(places_of.call(steady) == there and menu.panel.size.y == tall, "Flatten: nothing moves either")
	await click("droit_0")
	menu.show_tab(false)
	await click("escalier_monte")
	var column := ["largeur_plus", "hauteur_plus", "marches_plus", "marche_hauteur_plus", "marche_longueur_plus"]
	check(range(1, 5).all(func(index: int) -> bool: return rect(column[index]).position.x == rect(column[0]).position.x and rect(column[index]).position.y >= rect(column[index - 1]).end.y and rect(column[index]).position.y - rect(column[index - 1]).end.y < 8.0) and rect("marche_hauteur_plus").size.x >= 30.0 and rect("marche_hauteur_plus").size.y >= 25.0, "stairs: five sizes in one column, a step's height and length last")
	menu.show_tab(true)
	gestures.set_auto()
	for index in 4:
		await click("droit_%d" % index)
		check(player.brush == index and menu.tiles["droit_%d" % index].button_pressed, "right click: « %s »" % menu.RIGHT[index][0])
	await click("droit_1")
	for index in 3:
		check(player.brush_size == index and menu.steppers.largeur_ronde.number.text == str([3, 5, 7][index]) and menu.steppers.largeur_ronde.real.text == [" · 1,5 m", " · 2,5 m", " · 3,5 m"][index], "Flatten: its true width, size %d" % index)
		if index < 2:
			await click("largeur_ronde_plus")
	check(menu.tiles.largeur_ronde_plus.disabled and not menu.tiles.has("taille_0"), "three of them, on one line")
	await click("clic_gauche")
	check(not menu.right_tab and menu.tiles.creuser.is_visible_in_tree(), "back to the left click")
	player.brush = 0
	player.brush_size = 0
	parts += 1

func _closing() -> void:
	await reset()
	await key(KEY_ESCAPE)
	check(not menu.is_open() and not world.brush_open and world.hud_layer.visible and world.inventory_ui.visible, "Escape closes, and the item bar comes back")
	await open()
	check(not world.hud_layer.visible and not world.inventory_ui.visible, "open: nothing of the game mixes with the tiles")
	var again := InputEventAction.new()
	again.action = "brush_next"
	again.pressed = true
	root.push_input(again, true)
	await frames(2)
	check(not menu.is_open() and not world.brush_open, "Alt + B closes too")
	await open()
	await click("quitter")
	check(not menu.is_open() and not world.brush_open, "and the red arrow")
	await open()
	await mouse(Vector2(menu.panel.size.x * 0.5, menu.panel.position.y * 0.5), MOUSE_BUTTON_LEFT)
	check(not menu.is_open() and not world.brush_open, "and a click on the world")
	await open()
	var panel: Node = menu.panel
	world.close_brush_menu()
	check(not menu.is_open() and not gestures.changed.is_connected(menu.refresh), "closed by the game: it stops listening")
	await open()
	check(menu.panel == panel, "opening again does not build it again")
	# Très vite, à une nouvelle taille du texte (le panneau est refait) : fermé avant d'être posé, puis rouvert.
	world.close_brush_menu()
	world.text_scale = 1.0
	world.open_action_menu()
	world.close_brush_menu()
	await frames(3)
	check(not menu.is_open() and not menu._layer.visible, "closed before it is shown: it stays closed")
	world.open_action_menu()
	world.close_brush_menu()
	world.open_action_menu()
	await frames(3)
	check(menu.is_open() and menu.tiles.auto.is_visible_in_tree() and gestures.changed.is_connected(menu.refresh), "and opened right again, it is there")
	panel = menu.panel
	await open(BIG_TEXT)
	check(menu.panel != panel, "a new text size does")
	parts += 1

# À chaque taille de fenêtre et de texte : rien ne dépasse, les cases ne se chevauchent pas, leur nom tient dedans.
func _places() -> void:
	gestures.saved.clear()
	gestures.current = Brush.fresh()
	gestures.toggle("frapper")
	for name: String in ["Récolte", "Nettoyer", "Vers la grotte", "Mine"]:
		gestures.keep_as(name)
	for window: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1024, 768), Vector2i(800, 600), Vector2i(2560, 1080)]:
		for text: float in [7.0 / 18.0, NORMAL_TEXT, 1.0, 20.0 / 18.0, BIG_TEXT]:
			await open(text, window)
			for tab: String in ["", ", stairs", ", right click"]:
				var right := tab == ", right click"
				gestures.set_shape(Brush.Shapes.STAIRS_UP if tab == ", stairs" else Brush.BOX)
				menu.show_tab(right)
				await frames(3)
				var where := "%d × %d, text %d%s" % [window.x, window.y, roundi(text * 18.0), tab]
				var screen: Rect2 = menu._screen.get_global_rect()
				var place: Rect2 = menu.panel.get_global_rect()
				check(screen.grow(1.0).encloses(place) and is_equal_approx(place.end.y, screen.end.y), "%s: on the screen, from the bottom (%d %%)" % [where, roundi(100.0 * place.size.y / screen.size.y)])
				var inside := true
				var apart := true
				var readable := true
				var shown: Array = menu.stops()
				for index in shown.size():
					var tile: Control = shown[index]
					# Dans la ligne du haut, qui défile de côté : seulement ce qui s'y voit.
					var box := tile.get_global_rect()
					if menu._strip.is_ancestor_of(tile):
						box = box.intersection(menu._strip_scroll.get_global_rect())
						if not box.has_area():
							continue
					inside = inside and box.position.x >= place.position.x and box.end.x <= place.end.x
					if tile is Tile and not tile.caption.is_empty():
						readable = readable and tile.size.x >= tile.custom_minimum_size.x and tile.size.y >= tile.custom_minimum_size.y
						# Le nom entier sur ses lignes : pas de dernier mot perdu.
						var font: Font = tile.get_theme_default_font()
						var tall_name := font.get_multiline_string_size(tile.caption, HORIZONTAL_ALIGNMENT_CENTER, tile.size.x - Tile.CAPTION_EDGE * 2.0, tile.font_px, -1, Tile.BREAKS).y
						if not tile.lying and tall_name > font.get_height(tile.font_px) * tile.lines + 1.0:
							readable = false
							print("cut: « %s », %s" % [tile.caption, where])
					for other in range(index + 1, shown.size()):
						apart = apart and (menu._strip.is_ancestor_of(tile) != menu._strip.is_ancestor_of(shown[other]) or not box.grow(-0.5).intersects(shown[other].get_global_rect().grow(-0.5)))
				check(inside and apart and readable, "%s: tiles apart, inside, with room for their name" % where)
				var tall: bool = menu._content.get_combined_minimum_size().y > menu.scroll.size.y + 1.0
				check(not tall or place.size.y >= screen.size.y - 1.0, "%s: it scrolls only once the screen is full" % where)
	# Deux pinceaux : la ligne du haut ne défile pas (sa barre prend 4 px, depuis toujours).
	while gestures.saved.size() > 2:
		gestures.remove(gestures.saved.size() - 1)
	gestures.remove_temps()
	await open()
	gestures.set_shape(Brush.BOX)
	menu.show_tab(false)
	await frames(3)
	check(menu.panel.size.y <= 463.0, "no higher than in 0.1.3.10 (%d px)" % menu.panel.size.y)
	check(menu.panel.size.y <= menu._screen.size.y * 0.66, "normal text, 1280 × 720, with everything in sight: about 60 %% of the height (%d %%)" % roundi(100.0 * menu.panel.size.y / menu._screen.size.y))
	await open(BIG_TEXT)
	var last: Control = menu.stops()[-1]
	last.grab_focus()
	await frames(3)
	check(menu.scroll.get_global_rect().grow(2.0).encloses(last.get_global_rect()), "very big text: the keyboard brings the last tile into view")
	world.close_brush_menu()
	parts += 1

func _missing_image() -> void:
	var tile := Tile.new("image_qui_manque", "Un nom", 48.0, 14)
	root.add_child(tile)
	check(not tile.pictured and tile.caption == "Un nom" and tile.custom_minimum_size.y > 0.0, "a missing image: the name takes its place")
	tile.free()
	parts += 1

# Le fond laisse voir le jeu : chaque texte garde son contraste (4,5) devant la neige (blanc) comme dans la nuit (noir).
func _readable() -> void:
	for mode: String in menu.SEE_THROUGH:
		var colors := UiTheme.palette(mode)
		var made := UiTheme.build(1.0, mode, true, 1.0)
		for behind: Color in [Color.WHITE, Color.BLACK]:
			var back := Color(colors.panel, menu.SEE_THROUGH[mode])
			var ground := behind.blend(back)
			var inset := ground.blend(Color(colors.inset, colors.inset.a * menu.FRAMES))
			var where := "%s, over %s" % [mode, "snow" if behind == Color.WHITE else "night"]
			for each: Array in [["numbers", colors.text_strong, inset], ["real sizes", colors.text, inset], ["words", colors.text_strong, ground]]:
				var ratio := UiTheme.contrast(each[1], each[2])
				check(ratio >= 4.5, "%s: %s stay readable (%.1f)" % [where, each[0], ratio])
			# Trop grand : le nombre en rouge a son halo.
			var red: Color = colors.error if mode == "light" else menu.RED
			var ratio_red := UiTheme.contrast(red, inset.blend(Color(colors.panel, 0.7)))
			check(ratio_red >= 3.0, "%s: too big, in red (%.1f)" % [where, ratio_red])
			for state: String in ["normal", "pressed"]:
				var box: StyleBoxFlat = made.get_stylebox(state, "Button")
				var ratio := UiTheme.contrast(made.get_color("font_pressed_color" if state == "pressed" else "font_color", "Button"), inset.blend(box.bg_color))
				check(ratio >= 4.5, "%s: names of tiles, %s (%.1f)" % [where, state, ratio])
	parts += 1

# Alt, puis B, comme au clavier.
func alt_b() -> void:
	for step: Array in [[KEY_ALT, true], [KEY_B, true], [KEY_B, false], [KEY_ALT, false]]:
		var event := InputEventKey.new()
		event.keycode = step[0]
		event.physical_keycode = step[0]
		event.pressed = step[1]
		event.alt_pressed = step[0] == KEY_B or step[1]
		root.push_input(event, true)
		await frames(2)

# Le jeu entier, avec ses menus et des réglages d'essai : Alt + B, Échap, la pause, et les pinceaux relus au retour.
func _game() -> void:
	# Vidé au début aussi : un passage arrêté en route y laissait un pinceau.
	_erase(FOLDER)
	DirAccess.make_dir_recursive_absolute(FOLDER)
	root.size = Vector2i(1280, 720)
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = Settings.new(FOLDER + "reglages.json")
	app.catalog = Catalog.new(FOLDER + "mondes.json")
	app.catalog.worlds.append({"id": "pinceau", "name": "Pinceau", "seed": 73})
	root.add_child(app)
	current_scene = app
	await frames(2)
	app.open_world("pinceau")
	world = app.active_world
	await frames(60)
	gestures = world.player.gestures
	check(gestures.path.begins_with(FOLDER), "the whole game, with trial settings: brushes saved apart")
	# En jeu, Alt + B ouvre seulement si la souris est prise (impossible sans fenêtre) : ici, les touches donnent bien l'action.
	var sent := []
	for code: Key in [KEY_ALT, KEY_B]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = true
		sent += app.key_combos.feed(event, Time.get_ticks_msec())
	app.key_combos.release_all()
	check(sent.has(["brush_next", true]), "the whole game: Alt then B asks for the panel")
	world.open_action_menu()
	menu = world.brush_menu
	await frames(6)
	check(world.brush_open and menu.is_open(), "the panel opens over the game")
	check(menu._built_for[1] == app.settings.values.theme_mode, "with the theme of the menus")
	await key(KEY_I)
	check(menu.is_open() and not world.inventory_open, "the game does not get the other keys")
	await click("frapper")
	await click("nouveau")
	await click("renommer")
	menu.name_field.text = "Baie"
	await key(KEY_B)
	check(menu.is_open() and menu.naming == "renommer", "writing a B in a name closes nothing")
	menu.name_field.text = "Baie"
	await key(KEY_ENTER)
	await key(KEY_ESCAPE)
	check(not world.brush_open and app.page == "playing" and not paused, "Escape closes it, without the pause")
	var again := Brush.new()
	again.open(gestures.path)
	check(again.saved.size() == 1 and again.title() == "Baie" and not again.has("frapper"), "the brush is on disk, and read back the same")
	world.open_action_menu()
	await frames(4)
	check(menu.is_open() and menu.tiles["0"].button_pressed, "opened again: the same brush is chosen")
	await alt_b()
	check(not world.brush_open and not menu.is_open(), "real Alt + B closes it")
	world.open_action_menu()
	await frames(4)
	for action: String in ["world_info_page", "worlds_menu", "commands", "go_home"]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = true
		root.push_input(event, true)
	await frames(3)
	check(menu.is_open() and app.page == "playing" and not paused, "no other shortcut of the game works behind it")
	world.close_brush_menu()
	app.queue_free()
	await frames(3)
	paused = false
	_erase(FOLDER)
	parts += 1

func _erase(folder: String) -> void:
	for sub in DirAccess.get_directories_at(folder):
		_erase(folder.path_join(sub))
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
