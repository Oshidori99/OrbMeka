extends SceneTree
# 0.0.8.5 (#211, #213, demandes de l'utilisateur) : fabrication à la main, F. Tresser : 3 fibres du même type, clic
# gauche maintenu 3 s : 1 ficelle de 33 cm de ce type. Tailler : un caillou percuteur, un silex ou un calcaire de taille 3,
# 4 ou 5 ; 5, 6 ou 8 coups ; tête de hache ou de pioche (pierre et taille gardées) et un éclat tranchant ; le percuteur
# reste. Fendre, Assembler, Ficeler : grisées (« bientôt »). Créatif : aussi, avec le catalogue.
const Essais = preload("res://tools/essais.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const Rules = preload("res://scripts/items/crafting_rules.gd")
const Controls = preload("res://scripts/menus/controls.gd")
const StoneHeads = preload("res://scripts/items/stone_heads.gd")
const ItemIcons = preload("res://scripts/items/item_icons.gd")
const ToolModels = preload("res://scripts/items/tool_models.gd")
const Fibers = preload("res://scripts/items/fibers.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	Essais.du_test("crafting")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

static func pile(id: String, instances: Array) -> Dictionary:
	return {"objet": id, "pile": instances}

static func survival() -> Inventory:
	var made := Inventory.new()
	made.mode = Inventory.SURVIVAL
	made.set_mode(Inventory.SURVIVAL)
	return made

func _run() -> void:
	check(Controls.ACTIONS.crafting.default == {"key": KEY_F} and Controls.GROUPS.Inventaire.has("crafting"), "F: Fabrication, in Contrôles → Inventaire")
	check(Rules.READY == Rules.ACTIONS and Rules.ACTIONS.size() == 17, "0.0.8.6: the actions are ready (0.0.8.21 : six, with Nouer ; 0.0.8.40 : ten ; 0.0.8.44 : thirteen ; 0.0.8.83 : fifteen, with the spear and the club ; 0.0.9.10 : sixteen, with the fibre ball)")
	# 0.0.8.25 : une branche fine et courte fendue devient une navette ; avec elle, on ficelle deux fois plus vite.
	var thin := {"objet": "branche", "essence": 1, "epaisseur": 1.8, "fin": 1.5, "longueur": 0.3}
	var handle := {"objet": "branche", "essence": 1, "epaisseur": 3.5, "fin": 3.0, "longueur": 0.6}
	var shuttle: Dictionary = Rules.split_result(thin)
	check(Rules.fits_more("manche", thin) and shuttle.objet == "navette" and Inventory.item_name(shuttle) == "Navette de noisetier" and Rules.split_result(handle).objet == "branche", "a thin short branch split: a navette (Navette de noisetier); a handle stays a split branch")
	# 0.0.8.26 : une bûche fine (bâton de noisetier de 4,5 cm, 60 cm) se fend aussi : une branche fendue.
	var thin_log := {"objet": "tronc", "essence": 1, "epaisseur": 4.5, "fin": 4.0, "longueur": 0.6}
	check(Rules.fits_more("manche", thin_log) and Rules.split_result(thin_log).objet == "branche" and int(Rules.split_result(thin_log).pile[0].fendue) == 1, "0.0.8.26: a thin log (4.5 cm) is a handle too: split, a split branch")
	# 0.0.8.26 : les aides se choisissent dans toute la barre (une poche), même les mains prises ; pas la grille.
	var aids := Inventory.new()
	aids.set_mode(Inventory.SURVIVAL)
	aids.put("bar", Inventory.HANDS[0], {"objet": "hache_a_ficeler", "pile": [{"pierre": 1, "taille": 5, "poids": 600.0}]})
	aids.put("bar", Inventory.POCKETS[1], {"objet": "navette", "pile": [{"essence": 1, "epaisseur": 1.8, "longueur": 0.3}]})
	check(Rules.aid_choices(aids, "navette").size() == 1 and Rules.aid_choices(aids, "navette")[0].index == Inventory.POCKETS[1], "a navette in a pocket is offered for tying")
	var creative_aids := Inventory.new()
	creative_aids.set_mode(Inventory.CREATIVE)
	creative_aids.put("grid", 0, {"objet": "navette", "pile": [{"essence": 1}]})
	check(Rules.aid_choices(creative_aids, "navette").all(func(choice): return choice.area != "grid"), "never from the inventory grid")
	# 0.0.8.26 : onglets du Créatif ; une pile du catalogue reste à 99 quand on s'en sert.
	var tabs := {}
	for category in Inventory.CATEGORIES:
		tabs[category.id] = category.objets
	# 0.0.8.37 : la navette dans Outils, l'orbe dans Équipement, ficelles et cordelettes dans « Objets transformés ».
	check(tabs.equipment.slice(0, 2) == ["sac_filet", "orbe_retour"] and tabs.equipment.has("torche") and tabs.tools.has("eclat_silex") and tabs.tools.has("navette") and tabs.made.has("ficelle_lin") and tabs.made.has("cordelette_lin") and not tabs.plants.has("ficelle_lin"), "creative tabs: Équipement (bag, orb), flakes and shuttle in Outils, strings in Objets transformés")
	creative_aids.put("bar", 0, Inventory.real_stack(Inventory.catalog_item("terre")))
	creative_aids.select(0)
	check(creative_aids.use_held(1) and Inventory.count(creative_aids.item("bar", 0)) == 99, "creative: a real pile of 99, still 99 after use")
	check(is_equal_approx(Rules.turn_seconds(true), Rules.TURN_SECONDS * 0.5) and is_equal_approx(Rules.turn_seconds(false), Rules.TURN_SECONDS), "tying with a navette: twice as fast")
	check(Rules.KNAP_HITS == {3: 13, 4: 15, 5: 20} and Rules.FLAKE_HITS == 8 and Rules.BRAID_FIBERS == 3 and Rules.BRAID_SECONDS == 2.0, "0.0.8.8: 13, 15 or 20 hits (8 for a sharp flake); 3 fibres in 2 s (0.0.8.66)")
	check(is_equal_approx(Inventory.instance_volume("fibre_lin", {}), 0.01), "a fibre: 10 ml")
	# Tresser : fibres prises dans les mains et les poches.
	var inv := survival()
	inv.put("bar", 0, pile("fibre_lin", [{}, {}]))
	inv.put("bar", 2, pile("fibre_lin", [{}, {}]))
	inv.put("bar", 3, pile("fibre_ortie", [{}, {}]))
	var fibres := Rules.choices(inv, "fibres")
	check(fibres.size() == 1 and fibres[0].fibres == "fibre_lin", "only a type with 3 fibres or more is proposed (lin: 4, ortie: 2)")
	check(Rules.take_fibres(inv, fibres[0]) and Inventory.count(inv.item("bar", 0)) + Inventory.count(inv.item("bar", 2)) == 1, "3 fibres taken from hands and pockets")
	var cord := Rules.cord_for("fibre_lin")
	check(cord.objet == "ficelle_lin" and is_equal_approx(cord.pile[0].longueur, 0.33) and Inventory.item_name(Inventory.flat(cord.objet, cord.pile[0])) == "Ficelle de lin", "1 Ficelle de lin, 33 cm")
	# Tailler.
	inv = survival()
	inv.put("bar", 0, pile("caillou", [{"taille": 3}]))
	inv.put("bar", 1, pile("caillou_silex", [{"taille": 4}]))
	inv.put("bar", 2, pile("caillou_calcaire", [{"taille": 2}]))
	check(Rules.choices(inv, "percuteur").size() == 3, "any pebble can be the hammer")
	var stones := Rules.choices(inv, "pierre")
	check(stones.size() == 1 and stones[0].value.objet == "caillou_silex", "only flint or limestone of size 3 to 5 can be knapped")
	check(Rules.hits_for(stones[0].value) == 15, "size 4: 15 hits")
	var results := Rules.knap_results({"objet": "caillou_silex", "taille": 4}, "pioche")
	var made_head: Dictionary = Inventory.flat(results[0].objet, results[0].pile[0])
	check(made_head.objet == "tete_pioche" and made_head.pierre == 1 and made_head.taille == 4 and Inventory.item_name(made_head) == "Tête de pioche en silex" and results[1].objet == "eclat_silex", "a flint pickaxe head (size kept) and a flint flake")
	check(Inventory.detail_lines(made_head).has("Taille : moyenne") and Inventory.valid_item(results[0]), "head details: its size")
	check(StoneHeads.mesh("hache", 0.0) != StoneHeads.mesh("hache", 1.0) and ItemIcons.for_value(results[0]) != null and ItemIcons.texture("ficelle_lin") != null, "the stone changes shape; icons")
	check(Inventory.CATEGORIES.filter(func(c): return c.id == "tools")[0].objets.has("tete_hache"), "Créatif: heads in the Outils tab")
	# En partie.
	root.size = Vector2i(1280, 720)
	var fixture := "res://.godot/essais/tests/crafting/crafting.json"
	var settings := Settings.new(fixture)
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = settings
	app.catalog = Catalog.new(fixture + ".worlds")
	var made: Dictionary = app.catalog.create_world("Fabrication", "79")
	app.catalog.set_game_mode(made.id, Catalog.GAME_SURVIVAL)
	root.add_child(app)
	current_scene = app
	await process_frame
	app.open_world(made.id)
	for i in range(600):
		if app.page == "playing":
			break
		await process_frame
	var world: Node3D = app.active_world
	for index in Inventory.HANDS + Inventory.POCKETS:
		world.inventory.put("bar", index, {})
	world.inventory.put("bar", 0, pile("fibre_ortie", [{}, {}, {}, {}]))
	world.inventory.put("bar", 2, pile("caillou", [{"taille": 3}]))
	# 0.0.8.7 : cailloux plus lourds (625 g) : le silex dans la main droite (les poches : 1 kg).
	world.inventory.put("bar", 1, pile("caillou_silex", [{"taille": 3}]))
	world.toggle_crafting()
	await process_frame
	await process_frame
	var ui: CanvasLayer = world.crafting_ui
	check(world.crafting_open and ui.visible and root.disable_3d and not world.hud_layer.visible and not world.inventory_ui.visible, "F: the crafting screen opens, the world frozen behind, the game HUD hidden")
	check(ui.slots.filter(func(s): return s.visible).size() == 6 and ui.slots[0].item.get("objet") == "fibre_ortie", "the usual slots (hands and pockets) shown under the scene")
	world.open_inventory()
	check(not world.inventory_open, "no inventory while crafting")
	ui.choose_action("tresser")
	ui.pick("fibres", Rules.choices(world.inventory, "fibres")[0])
	check(is_instance_valid(ui.strands) and ui.hands[0].held.get_child_count() == 0, "0.0.8.6: the three strands stretched between the hands (not in the palms)")
	ui.holding = true
	ui.step_braid(1.5)
	check(ui.ring.progress > 0.4 and ui.hands[1].position != ui.hands[1].rest, "braiding: the right hand rolls, the strands twist")
	ui.release_hold()
	check(Inventory.count(world.inventory.item("bar", 0)) == 4, "released before 3 s: nothing made")
	ui.holding = true
	for i in range(31):
		ui.step_braid(0.1)
	var cords := Rules.places(world.inventory).filter(func(p): return world.inventory.item(p[0], p[1]).get("objet") == "ficelle_ortie")
	check(cords.size() == 1 and Inventory.count(world.inventory.item("bar", 0)) == 1, "held 3 s: a nettle string, 3 fibres used")
	ui.choose_action("tailler")
	ui.pick("percuteur", Rules.choices(world.inventory, "percuteur").filter(func(c): return c.value.objet == "caillou")[0])
	ui.pick("pierre", Rules.choices(world.inventory, "pierre")[0])
	ui.choose_head("hache")
	ui.strike()
	check(ui.hits == 1 and is_instance_valid(ui.shaped), "first hit: the stone starts to take shape")
	for i in range(12):
		ui.strike()
	var heads := Rules.places(world.inventory).filter(func(p): return world.inventory.item(p[0], p[1]).get("objet") == "tete_hache")
	var flakes := Rules.places(world.inventory).filter(func(p): return world.inventory.item(p[0], p[1]).get("objet") == "eclat_silex")
	var hammers := Rules.places(world.inventory).filter(func(p): return world.inventory.item(p[0], p[1]).get("objet") == "caillou")
	var flints := Rules.places(world.inventory).filter(func(p): return world.inventory.item(p[0], p[1]).get("objet") == "caillou_silex")
	check(heads.size() == 1 and flakes.size() == 1 and hammers.size() == 1 and flints.is_empty(), "13 hits (size 3): an axe head and a flake; the flint is used, the hammer stays")
	# 0.0.8.6 : Fendre, Assembler, Ficeler (Survie).
	for index in Inventory.HANDS + Inventory.POCKETS:
		world.inventory.put("bar", index, {})
	world.inventory.put("bar", 0, pile("branche", [{"essence": 1, "age": 3, "souplesse": 3, "epaisseur": 3.0, "longueur": 0.6, "poids": 300.0}]))
	world.inventory.put("bar", 1, pile("eclat_silex", [{"poids": 40.0}]))
	world.inventory.put("bar", 2, pile("ficelle_lin", [{"longueur": 0.33}, {"longueur": 0.33}, {"longueur": 0.33}, {"longueur": 0.33}]))
	world.inventory.put("bar", 3, pile("tete_hache", [{"pierre": 1, "taille": 4, "poids": 200.0}]))
	ui.choose_action("fendre")
	ui.pick("manche", Rules.more_choices(world.inventory, "manche")[0])
	ui.pick("eclat", Rules.more_choices(world.inventory, "eclat")[0])
	ui.holding = true
	for i in range(41):
		ui.step_split(0.1)
	var split_stick: Dictionary = Inventory.flat("branche", world.inventory.item("bar", 0).pile[0]) if not world.inventory.item("bar", 0).is_empty() else {}
	var split_places := Rules.places(world.inventory).filter(func(p): return world.inventory.item(p[0], p[1]).get("objet") == "branche" and int(world.inventory.item(p[0], p[1]).pile[0].get("fendue", 0)) == 1)
	check(split_places.size() == 1 and Rules.places(world.inventory).any(func(p): return world.inventory.item(p[0], p[1]).get("objet") == "eclat_silex"), "Fendre, 4 s: a split branch; the flake stays")
	ui.choose_action("assembler")
	ui.pick("fendu", Rules.more_choices(world.inventory, "fendu")[0])
	ui.pick("tete", Rules.more_choices(world.inventory, "tete")[0])
	check(ui.assemble(), "Assembler: one click")
	var unbound := Rules.places(world.inventory).filter(func(p): return world.inventory.item(p[0], p[1]).get("objet") == "hache_a_ficeler")
	check(unbound.size() == 1 and not Rules.places(world.inventory).any(func(p): return world.inventory.item(p[0], p[1]).get("objet") == "tete_hache"), "an axe to bind (head and split branch used)")
	ui.choose_action("ficeler")
	ui.pick("a_ficeler", Rules.more_choices(world.inventory, "a_ficeler")[0])
	ui.pick("lien", Rules.more_choices(world.inventory, "lien")[0])
	ui.holding = true
	for i in range(13):
		ui.step_bind(0.1)
	check(not ui.release_hold() and Rules.places(world.inventory).any(func(p): return world.inventory.item(p[0], p[1]).get("objet") == "hache_a_ficeler"), "released after 2 turns: not enough (4 at least)")
	ui.holding = true
	for i in range(32):
		ui.step_bind(0.1)
	check(ui.release_hold(), "released after 5 turns: bound")
	var axes := Rules.places(world.inventory).filter(func(p): return world.inventory.item(p[0], p[1]).get("objet") == "hache_pierre")
	check(axes.size() == 1, "a stone axe")
	var axe: Dictionary = Inventory.flat("hache_pierre", world.inventory.item(axes[0][0], axes[0][1]).pile[0])
	check(axe.lien == 1 and axe.tours == 5 and axe.pierre == 1 and axe.taille == 4 and axe.essence == 1, "it keeps how it was made: flint head size 4, hazel handle, flax string, 5 turns")
	check(Inventory.count(world.inventory.item("bar", 2)) == 1, "3 strings used")
	var lines := Inventory.detail_lines(axe)
	check(lines[0] == "Hache en pierre" and lines.has("Lien : ficelle de lin, 5 tours") and lines.has("Tête : silex, moyenne") and lines.any(func(l): return l.begins_with("Manche : noisetier")), "details (#145): " + " | ".join(lines))
	check(ToolModels.mesh(axe).get_surface_count() == 3 and ItemIcons.for_value({"objet": "hache_pierre", "pile": [axe]}) != null, "model (handle, head, string) and icon")
	# Pas de bois pourri ; une liane suffit.
	check(not Rules.fits_more("manche", {"objet": "branche", "epaisseur": 3.0, "longueur": 0.6, "pourrie": 1}) and Rules.fits_more("manche", {"objet": "branche", "epaisseur": 3.0, "longueur": 0.6, "morte": 1}) and not Rules.fits_more("manche", {"objet": "branche", "epaisseur": 8.0, "longueur": 0.6}), "handle: rotten wood refused, dead wood accepted, too thick refused")
	var tied := Rules.bind_result({"objet": "pioche_a_ficeler", "pierre": 0, "taille": 3, "poids": 400.0}, "liane", 4)
	check(tied.objet == "pioche_pierre" and tied.pile[0].lien == 3 and tied.pile[0].poids == 700.0, "a liane instead of 3 strings")
	check(is_equal_approx(Inventory.instance_volume("liane", {}), 0.4) and Inventory.instance_weight("liane", {}) == 300.0 and Fibers.coil_mesh().get_surface_count() == 2, "0.0.8.6: a real liane (300 g, 0.4 L, stem and leaves)")
	# 0.0.8.8 : objets choisis dans les cases des mains ; éclat tranchant (8 coups, la pierre perd une taille) ; ce qui est
	# fabriqué va dans la première main ; « Vous avez … » ; actions en images.
	check(ui.action_buttons.tresser is Button and ui.action_buttons.tresser.text == "" and ui.action_buttons.tresser.tooltip_text == "Tresser", "actions shown as pictures (name on hover)")
	for index in Inventory.HANDS + Inventory.POCKETS:
		world.inventory.put("bar", index, {})
	world.inventory.put("bar", 2, pile("caillou", [{"taille": 2}]))
	world.inventory.put("bar", 3, pile("caillou_silex", [{"taille": 3}]))
	ui.choose_action("tailler")
	ui.choose_head("eclat")
	ui.pick("percuteur", Rules.choices(world.inventory, "percuteur").filter(func(c): return c.value.objet == "caillou")[0])
	ui.pick("pierre", Rules.choices(world.inventory, "pierre_eclat")[0])
	# 0.0.8.75 (demande de l'utilisateur : ce qu'on fabrique est dans la main gauche) : la pierre à gauche, le percuteur à droite.
	check(world.inventory.item("bar", 0).get("objet") == "caillou_silex" and world.inventory.item("bar", 1).get("objet") == "caillou" and world.inventory.item("bar", 2).is_empty() and world.inventory.item("bar", 3).is_empty(), "the chosen stone and hammer go into the hand slots (1: left, the stone; 2: right, the hammer)")
	var beats: int = ui.impacts
	ui.strike()
	var hit_start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - hit_start < 400 and ui.impacts == beats:
		await process_frame
	check(ui.impacts == beats + 1 and ui.hands[1].position.y > ui.hands[1].rest.y + 0.02, "0.0.8.75: a strike: the right hand hits the stone of the left hand (moment announced), then stays raised")
	ui.hits = 0
	ui.refresh()
	check(ui.status.text.contains("encore 8 coups") and ui.status.text.contains("Vous n'en avez pas encore"), "hits left shown, and how many we have: " + ui.status.text)
	for i in range(8):
		ui.strike()
	check(world.inventory.item("bar", 0).get("objet") == "eclat_silex", "8 hits: a sharp flake, in the first hand")
	# 0.0.8.75 : les gestes maintenus annoncent leurs moments ; ce qu'on vient de fabriquer se voit dans la main gauche.
	check(ui.beat(0.2, 0.31, 0.3) and not ui.beat(0.31, 0.9, 0.3) and ui.beat(0.9, 1.31, 0.3), "a looping gesture passes its moment once per turn")
	ui.choose_action("ficeler")
	ui.made_shown = {"objet": "eclat_silex", "taille": 2}
	ui._show_hands()
	await process_frame
	check(ui.hands[0].held.get_child_count() == 1 and ui.hands[1].held.get_child_count() == 0, "what was just made is shown in the left hand")
	ui.choose_action("tailler")
	check(ui.made_shown.is_empty(), "another action: the left hand is free again")
	var smaller := Rules.places(world.inventory).filter(func(p): return world.inventory.item(p[0], p[1]).get("objet") == "caillou_silex")
	check(smaller.size() == 1 and int(world.inventory.item(smaller[0][0], smaller[0][1]).pile[0].taille) == 2, "the flint is one size smaller and stays")
	check(Rules.places(world.inventory).any(func(p): return world.inventory.item(p[0], p[1]).get("objet") == "caillou"), "the hammer moved out of the first hand, still carried")
	check(ui.status.text.contains("Vous avez 1 éclat de silex"), "how many we have now: " + ui.status.text)
	app._cancel_page()
	check(not world.crafting_open and not ui.visible and not root.disable_3d and app.page == "playing" and world.hud_layer.visible, "Échap closes the crafting screen, back to the game (HUD shown again)")
	# 0.0.8.39 (demande de l'utilisateur) : Échap ferme aussi la grande carte (retour au jeu, sans pause).
	world.open_map()
	app._cancel_page()
	check(not world.map_open and app.page == "playing", "Échap closes the big map, back to the game (no pause)")
	# Créatif : le catalogue, rien n'est pris.
	world.set_game_mode(Inventory.CREATIVE)
	world.toggle_crafting()
	await process_frame
	await process_frame
	var creative: Array = Rules.choices(world.inventory, "fibres").filter(func(c): return c.get("creative", false))
	check(creative.size() == 6, "Créatif: every fibre type from the catalogue (0.0.8.21 : and every string, for cords)")
	ui.choose_action("tresser")
	ui.pick("fibres", creative[1])
	ui.holding = true
	for i in range(31):
		ui.step_braid(0.1)
	check(Rules.places(world.inventory).any(func(p): return world.inventory.item(p[0], p[1]).get("objet") == "ficelle_lin"), "Créatif: a flax string made")
	# --- 0.0.8.40 (#255 à #258) : Détresser, Défaire un outil, Refaire le lien, Écorcer (Créatif : le catalogue). ---
	world.set_game_mode(Inventory.CREATIVE)
	if not world.crafting_open:
		world.toggle_crafting()
	await process_frame
	check(Rules.ACTIONS.size() == 17 and ui.action_buttons.has("detresser") and ui.action_buttons.has("ecorcer"), "17 actions in F, among them Détresser, Écorcer, the spear, the club (0.0.9.10 : the pelote; 0.0.9.34 : the fibre ball)")
	# 0.0.8.86 (demande de l'utilisateur) : 11 boutons ; épieu et gourdin sont des choix de Tailler, torche et archet de
	# Assembler (Monter un feu reste à part), chacun avec son image sous son nom.
	check(ui.action_buttons.size() == 11 and not ui.action_buttons.has("epieu") and not ui.action_buttons.has("torche") and not ui.action_buttons.has("archet") and ui.action_buttons.has("feu"), "11 action buttons: spear and club under Tailler, torch and bow drill under Assembler, the fire apart")
	ui.choose_action("tailler")
	check(ui.group_buttons.keys() == ["eclat", "hache", "pioche", "epieu", "gourdin"] and ui.group_buttons.values().all(func(b): return b.icon != null and b.vertical_icon_alignment == VERTICAL_ALIGNMENT_BOTTOM), "Tailler: flake, axe head, pickaxe head, spear, club, each with its picture under its name")
	ui.group_buttons.epieu.pressed.emit()
	check(ui.action == "epieu" and ui.action_buttons.tailler.button_pressed and ui.group_buttons.epieu.button_pressed and ui.action_name.text == "Tailler", "choosing Épieu: the spear work, Tailler stays lit")
	ui.group_buttons.pioche.pressed.emit()
	check(ui.action == "tailler" and ui.head == "pioche" and ui.group_buttons.pioche.button_pressed, "back to a stone shape: the pickaxe head")
	ui.choose_action("assembler")
	check(ui.group_buttons.keys() == ["outil", "torche", "archet", "pelote"] and ui.group_buttons.outil.button_pressed, "Assembler: axe or pickaxe, torch, bow drill, fibre ball (0.0.9.10)")
	ui.group_buttons.torche.pressed.emit()
	check(ui.action == "torche" and ui.action_buttons.assembler.button_pressed and ui.group_buttons.torche.button_pressed, "choosing Torche: the torch work, Assembler stays lit")
	# 0.1.1.1 (demande de l'utilisateur) : la balle de fibres avec la ficelle.
	ui.choose_action("tresser")
	check(ui.group_buttons.keys() == ["ficelle", "balle_fibres"] and ui.group_buttons.ficelle.button_pressed and ui.group_buttons.ficelle.icon != null, "Tresser: string, fibre ball")
	ui.group_buttons.balle_fibres.pressed.emit()
	check(ui.action == "balle_fibres" and ui.action_buttons.tresser.button_pressed and ui.action_name.text == "Tresser", "choosing Balle: Tresser stays lit")
	ui.choose_action("feu")
	check(ui.group_buttons.is_empty(), "Monter un feu: no choices row")
	# Détresser une cordelette de lin : 3 ficelles de lin.
	ui.choose_action("detresser")
	var to_untwist: Array = Rules.more_choices(world.inventory, "tresse").filter(func(c): return c.value.objet == "cordelette_lin")
	ui.pick("tresse", to_untwist[0])
	var before_untwist: int = Rules.owned(world.inventory, "ficelle_lin")
	ui.holding = true
	for i in range(25):
		ui.step_hold(0.1)
	check(Rules.owned(world.inventory, "ficelle_lin") == before_untwist + 3, "Détresser a cord: its 3 strings back")
	check(Rules.untwist_result({"objet": "ficelle_ortie"}).objet == "fibre_ortie" and Inventory.count(Rules.untwist_result({"objet": "ficelle_ortie"})) == 3, "a string gives its 3 fibres")
	# Défaire une hache : tête, manche fendu, une ficelle usée ; les poids se tiennent.
	var stone_axe := {"objet": "hache_pierre", "pierre": 1, "taille": 5, "essence": 1, "age": 3, "souplesse": 3, "epaisseur": 3.5, "longueur": 0.6, "lien": 1, "tours": 6, "poids": 900.0}
	var undone := Rules.undo_results(stone_axe)
	check(undone.size() == 3 and undone[0].objet == "tete_hache" and undone[0].pile[0].taille == 5 and undone[1].objet == "branche" and undone[1].pile[0].fendue == 1 and undone[2].objet == "ficelle_lin", "Défaire an axe: head, split handle, a worn string")
	check(absf(float(undone[0].pile[0].poids) + float(undone[1].pile[0].poids) + Rules._tie_weight(stone_axe) - 900.0) <= 1.0, "the parts weigh as much as the tool")
	check(Rules.undo_results({"objet": "pioche_a_ficeler", "pierre": 0, "taille": 3, "epaisseur": 3.0, "longueur": 0.5, "poids": 500.0}).size() == 2, "an unbound tool: head and handle only")
	ui.choose_action("defaire")
	ui.pick("outil_fait", Rules.more_choices(world.inventory, "outil_fait")[0])
	var heads_before: int = Rules.owned(world.inventory, "tete_hache") + Rules.owned(world.inventory, "tete_pioche")
	ui._scene_input(_click())
	check(Rules.owned(world.inventory, "tete_hache") + Rules.owned(world.inventory, "tete_pioche") == heads_before + 1, "Défaire in F: one click, the head comes back")
	# Refaire le lien : l'outil usé retrouve des coups.
	var worn := stone_axe.duplicate()
	worn.usure = 10
	var relinked: Dictionary = Inventory.flat("hache_pierre", Rules.relink_result(worn, "ficelle_herbe").pile[0])
	check(relinked.lien == 2 and Inventory.tool_left(relinked) == mini(Inventory.tool_durability(relinked), 10 + roundi(Inventory.tool_durability(relinked) * Rules.RELINK_SHARE)), "Refaire le lien: a new string, the tool gets many hits back (%d of %d)" % [Inventory.tool_left(relinked), Inventory.tool_durability(relinked)])
	# 0.1.1.1 : une seule fois par outil ; défait puis remonté, il garde son usure et son lien déjà refait ; enregistré.
	check(Rules.fits_more("outil_use", worn) and relinked.relie == 1 and not Rules.fits_more("outil_use", relinked) and Rules.wood_refusal("outil_use", worn).is_empty() and not Rules.wood_refusal("outil_use", relinked).is_empty(), "Refaire le lien: only once per tool")
	relinked.usure = roundi(Inventory.tool_durability(relinked) * 0.3)
	var taken_apart := Rules.undo_results(relinked)
	var old_head: Dictionary = Inventory.flat("tete_hache", Inventory._read(taken_apart[0]).pile[0])
	check(absi(int(old_head.reste) - 30) <= 1 and old_head.relie == 1 and Inventory.wear_lines(old_head).size() == 2, "Défaire: the head keeps its wear and its string already redone, shown, saved")
	var remade: Dictionary = Inventory.flat("hache_a_ficeler", Rules.assemble_result(Inventory.flat("branche", taken_apart[1].pile[0]), old_head).pile[0])
	check(Rules.undo_results(remade)[0].pile[0].reste == old_head.reste, "taken apart before being bound: still worn")
	remade = Inventory.flat("hache_pierre", Inventory._read(Rules.bind_result(remade, "ficelle_lin", 8)).pile[0])
	check(absf(float(Inventory.tool_left(remade)) / Inventory.tool_durability(remade) - 0.3) < 0.03 and not remade.has("reste") and not Rules.fits_more("outil_use", remade), "put together again: not a new tool, and its string cannot be redone")
	check(not Rules.undo_results(stone_axe)[0].pile[0].has("reste"), "a new tool taken apart: a new head")
	# Écorcer : écorcé, plus léger, dans ses détails ; enregistré.
	var barked: Dictionary = Inventory.flat("branche", Rules.bark_result({"objet": "branche", "epaisseur": 3.0, "longueur": 0.6, "poids": 300.0}).pile[0])
	check(barked.ecorce == 1 and barked.poids == 276.0 and Inventory.wood_details(barked).contains("écorcé") and Inventory._read(Inventory.single(barked)).get("pile", [{}])[0].get("ecorce", 0) == 1, "Écorcer: barked, lighter, shown, saved")
	check(not Rules.fits_more("bois", barked), "barked wood is not offered again")
	world.toggle_crafting()
	await process_frame
	await process_frame
	check(not world.crafting_open, "F again: closed")
	app.return_to_worlds()
	root.remove_child(app)
	app.queue_free()
	await process_frame
	for menu in Settings.FILES:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(settings.file_path(menu)))
	print("RESULT: %d crafting checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _click() -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	return event
