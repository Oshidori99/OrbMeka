extends SceneTree
# 0.0.9.58 : corrections trouvées en faisant jouer un robot (docs/idees/test-du-jeu-0.0.9.57.md) :
# - la hache ne s'use plus et aucun coup n'est donné là où la coupe est refusée (arbre et bois au sol) ;
# - « Mains prises » au lieu de « Trop encombrant » quand l'objet tiendrait dans une main vide ;
# - un bâton de 4 à 4,5 cm (un « tronc » pour le jeu) fait aussi un épieu ;
# - quitté en plein vol (Créatif), on y revient ; jamais en Survie ;
# - l'arbre tombe toujours vers le joueur : des éclats et des feuilles montrent son départ, sans message ;
# - textes vrais (dégâts, orbe, mailles, générations) ; objets qui manquaient au Créatif ; herbe, feuilles et sac cassé au feu.
const Trees = preload("res://scripts/nature/trees.gd")
const TreeParts = preload("res://scripts/nature/tree_parts.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const Rules = preload("res://scripts/items/crafting_rules.gd")
const Carnet = preload("res://scripts/items/carnet.gd")
const ItemIcons = preload("res://scripts/items/item_icons.gd")
const GroundItems = preload("res://scripts/items/ground_items.gd")
const Fire = preload("res://scripts/items/fire.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const News = preload("res://scripts/menus/version_news.gd")
var checks := 0
var failures := 0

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
		await physics_frame

func lines_of(value: Dictionary) -> String:
	return "\n".join(Inventory.detail_lines(value))

func _run() -> void:
	# --- Règles et textes ---
	var log := {"objet": "tronc", "essence": 1, "epaisseur": 4.4, "fin": 4.2, "longueur": 1.5}
	check(Rules.fits_more("hampe", log) and Rules.wood_refusal("hampe", log).is_empty(), "a 4.4 cm stick (« tronc ») makes a spear")
	var thick := log.merged({"epaisseur": 6.0, "fin": 5.5}, true)
	check(not Rules.fits_more("hampe", thick) and Rules.wood_refusal("hampe", thick).contains("trop épaisse"), "too thick: says so")
	var texts := "\n".join(Carnet.NODES.map(func(entry): return entry.details))
	check(not texts.contains("pas encore de dégâts") and texts.contains("ORBE DE RETOUR") and texts.contains("O + M") and texts.contains("F4") and not texts.contains("génération"), "the notebook: true damage, the orb, the map, the view")
	check(int(News.GENERATIONS[0][0]) == Generation.VERSION and range(News.GENERATIONS.size() - 1).all(func(at): return int(News.GENERATIONS[at][0]) == int(News.GENERATIONS[at + 1][0]) + 1), "every world generation is listed in the news")
	check(lines_of({"objet": "epieu"}).contains("Dégâts : 10") and lines_of({"objet": "epieu", "durci": 1}).contains("Dégâts : 15"), "a weapon says its damage")
	check(lines_of({"objet": "pomme", "taille": 2, "couleur": 1}).contains("+15 de vie") and lines_of({"objet": "noisette"}).contains("−2 de vie"), "food says the life it gives")
	for id in ["charbon", "eclat_calcaire", "eclat_pierre_sombre", "hache_a_ficeler", "pioche_a_ficeler", "herbe_arrachee", "feuilles"]:
		var value := Inventory.catalog_item(id)
		check(Inventory.CATEGORIES.filter(func(tab): return tab.objets.has(id)).size() == 1 and ItemIcons.texture(id) != null and Inventory.instance_weight(id, value) > 0.0, "%s: in the Creative catalog, with a picture and a weight" % id)
	for id in Fire.FUEL:
		check(Inventory.fuel_minutes(Inventory.catalog_item(id) if not id in ["branche", "tronc"] else {"objet": id, "poids": 500.0}) > 0.0, "%s feeds the fire" % id)

	# Trop d'objets au sol : les débris partent d'abord, ce que le joueur a fait en dernier.
	var ground := GroundItems.new()
	var here := func(_spot: Vector3) -> float: return 0.0
	for entry in [{"objet": "sac_filet", "lien": 1, "rangees": 10}, {"objet": "pomme", "taille": 2}, {"objet": "eclat_pierre", "poids": 40.0}, {"objet": "epieu"}]:
		ground.drop(entry, Vector3.ZERO, Vector3.ZERO, here, 0.0)
	var gone := []
	while not ground.entries.is_empty():
		var at: int = ground._first_to_go()
		gone.append(ground.entries[at].item.objet)
		ground.entries.remove_at(at)
	check(gone == ["eclat_pierre", "pomme", "sac_filet", "epieu"], "too many things on the ground: stone chips go first, a bag and a spear last (%s)" % [gone])
	ground.free()

	# --- En jeu ---
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await frames(10)
	var player: CharacterBody3D = world.player
	player.set_physics_process(false)
	# Vol gardé (Créatif seulement).
	world.set_game_mode(Inventory.CREATIVE)
	player.flying = true
	var saved: Dictionary = JSON.parse_string(JSON.stringify(world.player_data()))
	player.flying = false
	world._apply_saved_player(saved)
	check(saved.vole and player.flying, "left while flying: still flying when reopened")
	player.flying = false
	world._apply_saved_player(saved.merged({"vole": false}, true))
	check(not player.flying, "left on the ground: on the ground")
	world.set_game_mode(Inventory.SURVIVAL)
	world._apply_saved_player(saved)
	check(not player.flying, "never flying in Survival")
	# Mains prises.
	for index in Inventory.HANDS:
		world.inventory.put("bar", index, Inventory.single({"objet": "tete_hache", "pierre": 1, "taille": 5, "poids": 420.0}))
	var big := {"objet": "branche", "essence": 1, "epaisseur": 3.0, "fin": 2.5, "longueur": 1.2, "poids": 500.0}
	var refused: Dictionary = world.inventory.add_to_selected(Inventory.single(big))
	check(refused.added == 0 and refused.reason == "prises" and world._refused_message("prises", big).begins_with("Mains prises"), "both hands taken: « Mains prises » (%s)" % refused.reason)
	# Lourd pour une poche, mais pas pour une main (la tête de hache tombée) : pareil.
	var head: Dictionary = world.inventory.add_to_selected(Inventory.single({"objet": "tete_pioche", "pierre": 1, "taille": 5, "poids": 1050.0}))
	check(head.added == 0 and head.reason == "prises", "too heavy for a pocket, fine for a hand: « Mains prises » too (%s)" % head.reason)
	world.inventory.put("bar", Inventory.HANDS[1], {})
	check(int(world.inventory.add_to_selected(Inventory.single(big)).added) == 1, "a hand free: it is picked up")
	# Un œuf de piranha jeté hors de l'eau : gardé, et c'est ce qui est écrit.
	world.inventory.put("bar", Inventory.HANDS[0], Inventory.single({"objet": "animal_piranha"}))
	world.inventory.select(Inventory.HANDS[0])
	check(not world.throw_held() and world.inventory.held().get("objet", "") == "animal_piranha" and world.notice.contains("ne peut pas vivre ici"), "a piranha egg thrown on dry ground: kept, and said so (%s)" % world.notice)
	# Un feu allumé qu'on ramasse s'éteint, sa réserve gardée.
	for index in Inventory.HANDS:
		world.inventory.put("bar", index, {})
	var near: Vector3 = player.global_position + Vector3(0.8, 0.0, 0.0)
	var fire_at: int = world.ground.drop({"objet": "feu_camp", "allume": 1, "brule": 99.0, "poids": 3000.0}, near, near, world._rest_height, 0.0)
	await frames(3)
	var bodies: Array = get_nodes_in_group("ground_items").filter(func(body): return world.ground.index_of(body) == fire_at)
	check(bodies.size() == 1 and world.pick_up({"collider": bodies[0], "position": player.camera.global_position}), "R on a lit fire")
	var taken: Dictionary = Inventory.units(world.inventory.item("bar", Inventory.HANDS[0]))[0] if not world.inventory.item("bar", Inventory.HANDS[0]).is_empty() else {}
	check(taken.get("objet", "") == "feu_camp" and not Fire.is_lit(taken) and float(taken.brule) == 99.0 and world.notice.contains("rallumer"), "picked up: put out, its wood kept (%s)" % world.notice)
	# Un sac plein (5 kg et son propre poids) se porte à deux mains ; un caillou de 5,02 kg, non.
	var empty_hands := Inventory.new()
	empty_hands.set_mode(Inventory.SURVIVAL)
	check(empty_hands._hand_holds(Inventory.HANDS[0], Inventory.BAG_ID, 5072.0, 5.1, 1).is_empty() and empty_hands._hand_holds(Inventory.HANDS[0], "tronc", 5072.0, 1.0, 1) == "lourd", "a full net bag is carried, not a log of the same weight")
	# Coupe refusée : la hache ne s'use pas.
	var axe := {"objet": "hache_pierre", "pierre": 1, "taille": 5, "essence": 1, "age": 3, "souplesse": 3, "epaisseur": 3.5, "longueur": 0.6, "lien": 1, "tours": 8, "poids": 700.0}
	for index in Inventory.HANDS:
		world.inventory.put("bar", index, {})
	world.inventory.put("bar", Inventory.HANDS[0], Inventory.single(axe))
	world.inventory.select(Inventory.HANDS[0])
	var feet: Vector3 = player.global_position
	var tree: Node3D = Trees.tree_body(Trees.LINDEN, 2)
	tree.set_meta("id", "tilleul-essai")
	var column: Vector2i = world._player_column()
	tree.set_meta("column", column)
	world._rocks_parent().add_child(tree)
	tree.global_position = Vector3(feet.x + 1.6, world.terrain.height_at(feet.x + 1.6, feet.z) - 0.05, feet.z)
	world.column_objects[column] = world.column_objects.get(column, []) + [tree]
	await frames(5)
	player.camera.look_at(tree.global_position + Vector3.UP * 1.0)
	await frames(2)
	var aim: Dictionary = world.aimed_wood(player.get_target())
	check(not aim.is_empty() and not world._cut_refused(aim.tree, aim.piece, aim.t), "a whole trunk: it can be cut")
	world.tree_cuts["tilleul-essai"] = {"coupes": [[aim.piece, float(aim.t) + 0.02]], "morceaux": {}, "v": 2}
	var left: int = Inventory.tool_left(Inventory.units(world.inventory.held())[-1])
	for step in range(40):
		world.step_chop(0.1, true)
	check(world._cut_refused(aim.tree, aim.piece, aim.t) and Inventory.tool_left(Inventory.units(world.inventory.held())[-1]) == left and world.notice.begins_with("Trop près"), "too close to a cut: said at once, the axe keeps its %d uses" % left)
	world.tree_cuts.erase("tilleul-essai")
	check(world._split_refused({"longueur": 1.0}, 0.02) and not world._split_refused({"longueur": 1.0}, 0.5), "wood on the ground: refused only near its end")
	# L'arbre part : vers le joueur, des éclats et des feuilles, pas de message.
	world.notice = ""
	world.fell_tree(tree)
	var way: Array = world.fallen_trees["tilleul-essai"].direction
	check(Vector2(way[0], way[1]).dot(Vector2(feet.x - tree.global_position.x, feet.z - tree.global_position.z).normalized()) > 0.99, "the tree still falls toward the player")
	check(world.get_children().any(func(node): return node is CPUParticles3D and node.name.begins_with("Feuilles")) and world.notice.is_empty(), "leaves come off as it goes, no message")
	await frames(2)
	world.queue_free()
	await frames(2)
	print("%d/%d checks passed" % [checks - failures, checks])
	quit(1 if failures > 0 else 0)
