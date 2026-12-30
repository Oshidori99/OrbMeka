extends SceneTree
# 0.1.2.5 (#435) : creuser avec un outil : sans réglage, les temps d'avant ; l'outil suit le temps à la main tant qu'il n'est pas réglé
# lui-même ; sol, rocher, caillou et « Récupérer » ; l'usure suit toujours le temps d'origine ; un nouvel outil a sa page tout seul.
const Rules = preload("res://scripts/world/rules.gd")
const RulesPlayer = preload("res://scripts/world/rules_player.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const PICK := "pioche_pierre"
const STEP := 0.01
# 0.1.4 (#516) : les temps d'avant (0.1.3.11), à la main, par sous-cellule : la pierre prend maintenant 20 % de moins, le reste rien de changé.
const BEFORE := {
	SmoothTerrain.SNOW: 0.3, SmoothTerrain.SAND: 0.4, SmoothTerrain.NEEDLES: 0.4, SmoothTerrain.MUD: 0.5, SmoothTerrain.DIRT: 0.6, SmoothTerrain.GRAVEL: 0.8, SmoothTerrain.CLAY: 1.0,
	SmoothTerrain.LIMESTONE: 7.5, SmoothTerrain.STONE: 10.0, SmoothTerrain.COAL: 10.0, SmoothTerrain.DARK_STONE: 15.0, SmoothTerrain.FLINT: 15.0,
}
var checks := 0
var failures := 0
var world: Node3D
var quality := 1.0
var spots := 0
# Coups perdus par l'outil au dernier travail.
var worn := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func near(got: float, expected: float) -> bool:
	return absf(got - expected) < 0.03

func frames(count: int) -> void:
	for index in range(count):
		await process_frame
		await physics_frame

func _run() -> void:
	_pages()
	world = load("res://scenes/world.tscn").instantiate()
	world.generation_options = load("res://scripts/terrain/world_generation.gd").defaults()
	world.terrain_seed = 42
	world.load_distance = 4
	root.add_child(world)
	world.finish_terrain()
	await frames(5)
	world.player.set_physics_process(false)
	world.player.selected_type = -1
	world.player.left_mode = 0
	world.player.brush_size = 0
	world.set_game_mode(Inventory.SURVIVAL)
	quality = Inventory.tool_quality(Inventory.single(Inventory.catalog_item(PICK)).pile[0])
	_less_for_stone()
	_origin()
	_followed()
	_objects()
	_gather()
	Rules.leave()
	world.queue_free()
	await frames(2)
	print("RESULT: %d digging rules checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# Les pages se font depuis le tableau des outils, avec seulement les matières que chacun accélère.
func _pages() -> void:
	var list: Dictionary = RulesPlayer._dig({PICK: Inventory.TOOL_SPEEDS[PICK], "pelle_essai": {"terre": 3.0}})
	check(list.has("creuser/" + PICK) and list.has("creuser/pelle_essai"), "a page for each tool, an invented one included")
	var rows: Array = list["creuser/pelle_essai"].rows
	var keys := rows.map(func(row: Dictionary) -> String: return row.key)
	check(keys.size() == 7 and "creuser/pelle_essai/terre" in keys and "creuser/pelle_essai/argile" in keys and not "creuser/pelle_essai/pierre" in keys and not "creuser/pelle_essai/caillou" in keys, "the shovel: the 7 soft materials, no stone: " + str(keys))
	var dirt: Dictionary = rows[keys.find("creuser/pelle_essai/terre")]
	check(is_equal_approx(dirt.origin, 0.2) and dirt.hand == "creuser/terre", "the shovel digs dirt 3 times faster (0.6 → 0.2 s)")
	check(list["creuser/" + PICK].rows.size() == 13, "the pickaxe: 12 materials and the pebble")
	check(not RulesPlayer._dig({"hache_pierre": {"bois": 3.0}}).has("creuser/hache_pierre"), "a tool that does not dig: no page")

func hold(id: String) -> void:
	for index in range(Inventory.BAR_SIZE):
		world.inventory._store().bar[index] = {}
	if not id.is_empty():
		world.inventory._store().bar[Inventory.HANDS[0]] = Inventory.single(Inventory.catalog_item(id))
	world.inventory.select(Inventory.HANDS[0])

# Une sous-cellule neuve de cette matière, à chaque fois plus loin, visée du dessus.
func ground_hit(kind: int) -> Dictionary:
	spots += 1
	var at := Vector3(-12.0 + 2.0 * (spots % 12), 0.0, 6.0 + 2.0 * (spots / 12))
	at.y = world.terrain.height_at(at.x, at.z)
	var hit := {"collider": world.terrain_pieces[SmoothTerrain.point_zone(SmoothTerrain.point_of(at - Vector3.UP * 0.3))], "position": at, "normal": Vector3.UP}
	var center: Vector3i = world.dig_center(hit)
	for index in 9:
		world.terrain.materials[center + Vector3i(index % 3 - 1, 0, index / 3 - 1)] = kind
	return hit

# Clic maintenu jusqu'au bout du travail (step_dig) : sa durée ; -1 : rien ne casse.
func work(tool: String, hit: Dictionary) -> float:
	hold(tool)
	world.player.global_position = hit.position + Vector3(1.0, 0.0, 0.0)
	world.step_dig(STEP, false)
	var before := Inventory.tool_left(world.held_tool()) if not tool.is_empty() else 0
	var held := 0.0
	while held < 40.0:
		held += STEP
		if world.step_dig(STEP, true, hit):
			worn = before - Inventory.tool_left(world.held_tool()) if not tool.is_empty() else 0
			return held
	return -1.0

func dig(tool: String, kind: int) -> float:
	return work(tool, ground_hit(kind))

# 0.1.4 (#516) : avant et après, par matière et par taille de geste ; l'usure ne bouge pas.
func _less_for_stone() -> void:
	Rules.leave()
	check(BEFORE.size() == world.DIG_SECONDS.size(), "every material is compared with the times of 0.1.3.11")
	for kind: int in BEFORE:
		var stone: bool = kind in SmoothTerrain.ROCKS
		var share := 0.8 if stone else 1.0
		var tool_speed := 4.0 if stone else 2.0
		var fine := is_equal_approx(world.dig_wear(kind), BEFORE[kind])
		var last := 0.0
		for cells in range(1, 257):
			var before: float = BEFORE[kind] * cells * world.gesture_factor(cells)
			var now: float = world.dig_seconds(kind) * cells * world.gesture_factor(cells)
			fine = fine and is_equal_approx(now, before * share) and is_equal_approx(world.dig_seconds(kind, PICK) * tool_speed, world.dig_seconds(kind)) and now >= last - 0.0001
			last = now
		check(fine, "%s: %.2f s before, %.2f s now for 1 sub-cell; %.1f and %.1f s for 8; every size up to 256, never shorter than a smaller one; same wear" % [world.DIG_RULES[kind][1], BEFORE[kind], world.dig_seconds(kind),
			BEFORE[kind] * 8 * world.gesture_factor(8), world.dig_seconds(kind) * 8 * world.gesture_factor(8)])
	# Un monde qui a réglé ses temps les garde ; les facteurs suivent.
	Rules.enter({"creuser/pierre": 20.0, "creuser/pioche_pierre/calcaire": 2.0}, true)
	check(is_equal_approx(world.dig_seconds(SmoothTerrain.STONE), 20.0) and is_equal_approx(world.dig_seconds(SmoothTerrain.STONE, PICK), 5.0) and is_equal_approx(world.dig_seconds(SmoothTerrain.LIMESTONE, PICK), 2.0), "a world with its own times keeps them: 20 s by hand, 5 s with the pickaxe as before, 2 s for limestone")
	Rules.enter({"creuser/tout": 0.5}, true)
	check(is_equal_approx(world.dig_seconds(SmoothTerrain.STONE), 4.0) and is_equal_approx(world.dig_seconds(SmoothTerrain.DIRT), 0.3), "a world at half of all the digging times: still half")
	Rules.leave()

func _origin() -> void:
	Rules.leave()
	var hand := dig("", SmoothTerrain.STONE)
	var pick := dig(PICK, SmoothTerrain.STONE)
	check(near(hand, 8.0) and near(pick, 8.0 / 4.0 / quality), "no setting, stone: %.2f s by hand, %.2f s with the pickaxe (quality %.2f)" % [hand, pick, quality])
	hand = dig("", SmoothTerrain.CLAY)
	pick = dig(PICK, SmoothTerrain.CLAY)
	check(near(hand, 1.0) and near(pick, 1.0 / 2.0 / quality), "no setting, clay: %.2f s by hand, %.2f s with the pickaxe" % [hand, pick])
	check(near(dig("hache_pierre", SmoothTerrain.CLAY), 1.0), "an axe does not help to dig")
	var same := true
	for kind: int in world.DIG_SECONDS:
		var base := 4.0 if kind in SmoothTerrain.ROCKS else 2.0
		same = same and world.dig_seconds(kind) == world.DIG_SECONDS[kind] and world.dig_seconds(kind, PICK) == world.DIG_SECONDS[kind] / base
	check(same and is_inf(world.dig_seconds(SmoothTerrain.MOTHER_ROCK, PICK)), "every material: its original time; Roche-mère never")

func _followed() -> void:
	dig(PICK, SmoothTerrain.STONE)
	var origin_wear := worn
	check(origin_wear == roundi(10.0 / 4.0 / quality * Inventory.TOOL_WEAR_PER_SECOND), "wear without settings: %d" % origin_wear)
	Rules.enter({"creuser/pierre": 5.0}, true)
	var hand := dig("", SmoothTerrain.STONE)
	var pick := dig(PICK, SmoothTerrain.STONE)
	check(near(hand, 5.0) and near(pick, 5.0 / 4.0 / quality), "hand set to 5 s: the pickaxe follows (%.2f s, %.2f s)" % [hand, pick])
	check(worn == origin_wear, "hand set: same wear (%d)" % worn)
	Rules.enter({"creuser/pioche_pierre/pierre": 4.0}, true)
	hand = dig("", SmoothTerrain.STONE)
	pick = dig(PICK, SmoothTerrain.STONE)
	check(near(hand, 8.0) and near(pick, 4.0 / quality), "pickaxe set to 4 s: the hand does not move (%.2f s, %.2f s)" % [hand, pick])
	check(worn == origin_wear, "pickaxe set: same wear (%d)" % worn)
	Rules.enter({"creuser/pierre": 5.0, "creuser/pioche_pierre/pierre": 2.5}, true)
	pick = dig(PICK, SmoothTerrain.STONE)
	check(near(pick, 2.5 / quality) and worn == origin_wear, "pickaxe set to its original time, hand changed: it holds (%.2f s)" % pick)
	Rules.enter({"creuser/tout": 2.0}, true)
	hand = dig("", SmoothTerrain.CLAY)
	pick = dig(PICK, SmoothTerrain.STONE)
	check(near(hand, 2.0) and near(pick, 4.0 / quality) and worn == origin_wear, "all digging times × 2: hand and pickaxe (%.2f s, %.2f s), same wear" % [hand, pick])
	# Un demi-bloc : quatre sous-cellules (× 0,8), pleines, une pioche en main (0.1.2.6 : à la main, deux au plus).
	Rules.enter({"creuser/pioche_pierre/argile": 1.0}, true)
	world.player.brush_size = 2
	var hit := ground_hit(SmoothTerrain.CLAY)
	hold(PICK)
	for point: Vector3i in world.gesture_cells(hit):
		world.terrain.set_density(point, 0.5, SmoothTerrain.CLAY)
	var by_hand: Dictionary = world.dig_plan(hit)
	var by_pick: Dictionary = world.dig_plan(hit, PICK)
	check(is_equal_approx(by_hand.seconds, by_hand.wear) and is_equal_approx(by_pick.seconds, by_hand.seconds) and by_pick.wear == by_hand.wear and by_hand.cells == 4, "half a block: the pickaxe set to the hand's time gives the same plan (%.2f s)" % by_pick.seconds)
	world.player.brush_size = 0
	# Réglages endormis (Survie sans mode développeur) : l'origine.
	Rules.enter({"creuser/pioche_pierre/pierre": 9.0}, false)
	check(near(dig(PICK, SmoothTerrain.STONE), 2.0 / quality), "sleeping settings: the original time")
	Rules.leave()

func object_hit(group: String) -> Dictionary:
	for body: Node in get_nodes_in_group(group):
		if is_instance_valid(body) and not body.is_queued_for_deletion() and world.is_ancestor_of(body):
			return {"collider": body, "position": body.global_position, "normal": Vector3.UP}
	return {}

func _objects() -> void:
	for group: String in ["pebbles", "rocks"]:
		var hit := object_hit(group)
		check(not hit.is_empty(), "set up: one of the " + group)
		if hit.is_empty():
			continue
		var rule := "caillou"
		if group == "rocks":
			rule = "calcaire" if int(hit.collider.get_meta("look", 0)) == 1 else "pierre"
		var origin: float = {"caillou": 4.0, "calcaire": 6.0, "pierre": 8.0}[rule]
		Rules.leave()
		var plan: Dictionary = world.hand_plan(hit)
		check(plan.seconds == origin and world.hand_plan(hit, PICK).seconds == origin / 4.0 and is_equal_approx(plan.wear, origin * 1.25), "%s: %.1f s by hand, 4 times faster with the pickaxe" % [rule, origin])
		Rules.enter({"creuser/" + rule: origin * 2.0}, true)
		check(is_equal_approx(world.hand_plan(hit).seconds, origin * 2.0) and is_equal_approx(world.hand_plan(hit, PICK).seconds, origin / 2.0), rule + ": hand × 2, the pickaxe follows")
		Rules.enter({"creuser/pioche_pierre/" + rule: 3.0}, true)
		var by_pick: Dictionary = world.hand_plan(hit, PICK)
		check(is_equal_approx(world.hand_plan(hit).seconds, origin) and is_equal_approx(by_pick.seconds, 3.0) and by_pick.wear == plan.wear, rule + ": pickaxe alone set to 3 s, same wear")
		var took := work(PICK, hit)
		check(near(took, 3.0 / quality) and worn == roundi(origin * 1.25 / 4.0 / quality * Inventory.TOOL_WEAR_PER_SECOND), "%s: really broken in %.2f s, original wear (%d)" % [rule, took, worn])
	Rules.leave()

# « Récupérer » avec la pioche passe par le même travail ; la poignée reste à la main.
func _gather() -> void:
	Rules.enter({"creuser/pioche_pierre/pierre": 1.5, "creuser/poignee": 9.0}, true)
	var hit := ground_hit(SmoothTerrain.STONE)
	hold(PICK)
	world.player.global_position = hit.position + Vector3(1.0, 0.0, 0.0)
	world.player.left_mode = 2
	world.step_dig(STEP, false)
	var held := 0.0
	var done := false
	while not done and held < 20.0:
		held += STEP
		done = world.step_dig(STEP, true, hit, true)
	world.player.left_mode = 0
	check(done and near(held, 1.5 / quality), "Récupérer with the pickaxe: its own time (%.2f s), not the handful's" % held)
