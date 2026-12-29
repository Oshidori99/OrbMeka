extends SceneTree
# 0.0.8.57 (décisions de l'utilisateur) : l'objet choisi (molette, touches), où qu'il soit, est pris dans la main gauche,
# qui fait les gestes ; la main droite porte les deux cases « main » (2,5 kg chacune) ; plus de 2,5 kg : les deux cases,
# 5 kg au plus ; porter ralentit de 6 % par kg ; dans une partie d'avant, ce qui ne tient plus sort des mains.
const Essais = preload("res://tools/essais.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	Essais.du_test("mains")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func frames(count: int) -> void:
	for i in range(count):
		await process_frame

func shown(hand: Node3D) -> bool:
	return hand.held.get_children().any(func(child: Node) -> bool: return not child.is_queued_for_deletion())

func _fire_on_palms(player: CharacterBody3D) -> void:
	var view: Node3D = player.hand_view
	var other: Node3D = player.right_hand_view
	# La main au repos (son geste de prise la penche encore un peu).
	view.transform = Transform3D(view._rest_basis, view.rest)
	other.position = other.rest
	var to_camera: Transform3D = player.camera.global_transform.affine_inverse()
	var fire: MeshInstance3D = view.held.get_child(view.held.get_child_count() - 1)
	var place: Transform3D = to_camera * fire.global_transform
	var bottom: float = (place * fire.mesh.get_aabb()).position.y
	var palm: Vector3 = to_camera * (view.global_transform * view.PALM)
	check(place.basis.y.normalized().y > 0.99, "first person: the campfire is upright")
	check(bottom > palm.y and bottom < palm.y + 0.08, "its bottom is on the palms, not under them (%.3f, palm %.3f)" % [bottom, palm.y])
	check(absf(place.origin.x) < 0.02, "between the two hands (%.3f)" % place.origin.x)
	var rig: RefCounted = player.shadow_rig
	if rig == null:
		return
	rig.level_held()
	var item: Node3D = rig.held_node("G")
	var body: Transform3D = rig.skeleton.get_bone_global_pose(rig._ids["Main.G"]) * item.transform
	check(body.basis.y.normalized().y > 0.99 and absf(body.basis.get_scale().x - rig.LEVEL_SCALE) < 0.01, "on the body (F2): upright, smaller than on the ground")

func _run() -> void:
	# Règles seules (sans monde).
	var rules := Inventory.new()
	rules.set_mode(Inventory.SURVIVAL)
	check(Inventory.TWO_HANDS == 2500.0 and Inventory.HANDS_LIMIT == 5000.0, "2,5 kg per hand slot, 5 kg for both")
	rules.put("bar", 0, {"objet": "caillou", "pile": [{"taille": 5}]})
	rules.put("bar", 1, {"objet": "caillou", "pile": [{"taille": 5}]})
	check(Inventory.count(rules.item("bar", 0)) == 1 and Inventory.count(rules.item("bar", 1)) == 1 and rules.two_handed() < 0, "1,75 kg in each slot of the right hand")
	check(is_equal_approx(rules.carry_factor(), 1.0 - 0.06 * 3.5), "3,5 kg in the hands: 21 %% slower (%.3f)" % rules.carry_factor())
	var big := Inventory.new()
	big.set_mode(Inventory.SURVIVAL)
	big.put("bar", 0, {"objet": "caillou", "pile": [{"taille": 6}]})
	check(big.two_handed() == 0 and big.bar_slots() == [0, 2, 3, 4, 5], "a 2,75 kg stone takes both slots of the hands")
	check(big.add_to_selected({"objet": "caillou", "pile": [{"taille": 6}]}).added == 0, "a second one is refused (5 kg at most)")
	# Partie d'avant : 7 kg et 3 kg dans les mains (permis avant 0.0.8.57).
	var old := Inventory.new()
	old.set_mode(Inventory.SURVIVAL)
	old._store().bar[0] = {"objet": "tronc", "pile": [{"epaisseur": 15.0, "longueur": 0.55, "poids": 7000.0, "essence": 0}]}
	old._store().bar[1] = {"objet": "caillou", "pile": [{"taille": 4}, {"taille": 4}]}
	var spilled: Array = old.hands_overflow()
	check(spilled.size() == 1 and spilled[0].objet == "tronc" and old.item("bar", 0).is_empty() and Inventory.count(old.item("bar", 1)) == 2, "an old 7 kg log leaves the hands, the 2 kg of pebbles stay (%s)" % str(spilled.map(func(each): return each.objet)))
	var none := Inventory.new()
	none.set_mode(Inventory.SURVIVAL)
	none.put("bar", 1, {"objet": "pomme", "pile": [{"taille": 2, "couleur": 1}]})
	check(none.hands_overflow().is_empty() and Inventory.count(none.item("bar", 1)) == 1, "nothing changes when everything still fits")
	# Dans le monde.
	root.size = Vector2i(1280, 720)
	var fixture := "res://.godot/essais/tests/mains/mains.json"
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = Settings.new(fixture)
	app.catalog = Catalog.new(fixture + ".worlds")
	var made: Dictionary = app.catalog.create_world("Mains", "57")
	app.catalog.set_game_mode(made.id, Catalog.GAME_SURVIVAL)
	root.add_child(app)
	current_scene = app
	await process_frame
	app.open_world(made.id)
	await frames(5)
	var world: Node3D = app.active_world
	var inv = world.inventory
	var player: Node3D = world.player
	check(player.hand_view.left and player.hand_view.active and not player.right_hand_view.left, "the working hand is the left one")
	for index in range(Inventory.BAR_SIZE):
		inv._store().bar[index] = {}
	inv.put("bar", 0, {"objet": "caillou", "pile": [{"taille": 2, "forme": 3}]})
	inv.put("bar", 2, {"objet": "noisette", "pile": [{"diametre": 0.018}]})
	inv.select(0)
	world.apply_held()
	await frames(3)
	check(world.left_hand_item().get("objet") == "caillou" and world.right_hand_item().is_empty() and shown(player.hand_view) and not shown(player.right_hand_view), "choosing the first hand slot: the pebble goes to the left hand")
	inv.select(2)
	world.apply_held()
	# Selon le temps (pas le nombre d'images).
	var reached := 0.0
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 300:
		await process_frame
		reached = maxf(reached, player.hand_view.position.distance_to(player.hand_view.rest))
	check(world.left_hand_item().get("objet") == "noisette" and world.right_hand_item().get("objet") == "caillou" and shown(player.hand_view) and shown(player.right_hand_view), "choosing a pocket: the hazelnut in the left hand, the right hand keeps the pebble (%s / %s / %s %s)" % [world.left_hand_item().get("objet"), world.right_hand_item().get("objet"), shown(player.hand_view), shown(player.right_hand_view)])
	check(reached > 0.05 and player.hand_view.position.x < 0.0, "the left hand reaches into the pocket (%.2f m)" % reached)
	# Un objet lourd (les deux cases) : choisi, tenu à deux mains ; pas choisi, porté par la main droite.
	inv.put("bar", 0, {})
	inv.put("bar", 0, {"objet": "tronc", "pile": [{"epaisseur": 12.0, "longueur": 0.5, "poids": 4200.0, "essence": 0}]})
	inv.select(0)
	world.apply_held()
	await frames(3)
	check(inv.two_handed() == 0 and world.both_hands_held() and player.hand_view.both and player.right_hand_view.both and world.right_hand_item().is_empty(), "a 4,2 kg log chosen: held with both hands")
	check(absf(player.carry_slow - (1.0 - 0.06 * 4.2)) < 0.001, "walking 25 %% slower with 4,2 kg (%.3f)" % player.carry_slow)
	inv.select(2)
	world.apply_held()
	await frames(3)
	check(not world.both_hands_held() and world.right_hand_item().get("objet") == "tronc" and world.left_hand_item().get("objet") == "noisette" and not player.hand_view.both, "the hazelnut chosen: the right hand carries the log, the left one takes the hazelnut")
	# 0.0.9.8 (#337, demande de l'utilisateur) : le feu de camp, seulement dans les mains (jamais en poche ni dans un sac,
	# ni dans la grille du Créatif) ; on le voit à la première personne.
	var log_kept: Dictionary = inv.take("bar", 0)
	var kit := {"objet": "feu_camp", "pile": [{"brule": 120.0}]}
	var pocket := -1
	for index in Inventory.POCKETS:
		if pocket < 0 and inv.usable("bar", index) and inv.item("bar", index).is_empty():
			pocket = index
	var refused: Dictionary = inv.put("bar", pocket, kit.duplicate(true)) if pocket >= 0 else {}
	check(pocket >= 0 and not refused.is_empty() and inv.item("bar", pocket).is_empty() and inv.last_refusal == "mains" and inv.fit_count("bar", pocket, kit) == 0 and Inventory.hands_only("feu_camp"), "a campfire never goes in a pocket or a bag (#337)")
	check(inv.put("bar", 0, kit.duplicate(true)).is_empty() and inv.item("bar", 0).get("objet") == "feu_camp", "it goes in the hands")
	inv.select(2)
	world.apply_held()
	await frames(3)
	check(world.right_hand_item().get("objet") == "feu_camp" and shown(player.right_hand_view), "another item chosen: the right hand carries the campfire, seen in first person")
	inv.select(0)
	world.apply_held()
	await frames(3)
	check(world.left_hand_item().get("objet") == "feu_camp" and shown(player.hand_view), "the campfire chosen: held, seen in first person")
	# 0.0.9.13 (#343) : petit en main (il cachait la moitié de l'écran). 0.0.9.60 (signalé par l'utilisateur : on le voyait
	# sous la main) : droit, posé sur les paumes, entre les deux mains rapprochées ; en F2, droit et à la taille des bras.
	check(load("res://scripts/player/first_person_hand.gd").FIRE_IN_HAND <= 0.18, "the campfire in hand is small (18 cm, #343)")
	_fire_on_palms(player)
	inv.take("bar", 0)
	inv.put("bar", 0, log_kept)
	inv.select(2)
	world.apply_held()
	await frames(3)
	# Les gestes sont faits par la main gauche, aussi par le corps (vu de dos, ombre).
	# 0.0.8.67 : creuser est un coup (élan, impact, retour) que le corps suit au même instant ; la main droite porte le
	# tronc : le geste se fait d'une seule main.
	player.hand_view.dig()
	player._update_rigs(0.0)
	check(player.shadow_rig == null or (player.shadow_rig.strike_side == "G" and player.shadow_rig.strike_part == "creuser_main" and player.shadow_rig.strike_solo), "the body makes the gesture with its left arm")
	# Créatif : l'objet choisi aussi dans la main gauche.
	world.set_game_mode(Inventory.CREATIVE)
	inv._store().bar[3] = {"objet": "terre", "nombre": 99}
	inv.select(3)
	world.apply_held()
	await frames(3)
	check(world.left_hand_item().get("objet") == "terre" and world.right_hand_item().is_empty() and shown(player.hand_view) and not shown(player.right_hand_view), "creative: the chosen item in the left hand, the right one empty")
	inv._store().bar[1] = {}
	check(inv.fit_count("grid", 0, {"objet": "feu_camp", "pile": [{}]}) == 0 and inv.fit_count("bar", 5, {"objet": "feu_camp", "pile": [{}]}) == 0 and inv.fit_count("bar", 1, {"objet": "feu_camp", "pile": [{}]}) == 1, "creative too: the campfire only in the two hand slots (#337)")
	app.return_to_worlds()
	for path in [fixture, fixture + ".worlds"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("RESULT: %d hands checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
