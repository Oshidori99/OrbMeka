extends SceneTree
# 0.1.2.4 (#274) : « Réglages du joueur » : les pages « Bois » et « Fabriquer » : les temps d'origine sont ceux du jeu, un temps changé
# compte au travail suivant, l'usure et les piqûres suivent le temps d'origine, les gestes et les textes suivent le temps réglé.
# 0.1.2.5 (#435) : un temps par outil : il suit la main tant qu'il n'est pas réglé lui-même ; un nouvel outil a sa page tout seul.
const Rules = preload("res://scripts/world/rules.gd")
const PlayerRules = preload("res://scripts/world/rules_player.gd")
const Crafting = preload("res://scripts/items/crafting_rules.gd")
const Trees = preload("res://scripts/world/world_trees.gd")
const Fire = preload("res://scripts/items/fire.gd")
const Carnet = preload("res://scripts/items/carnet.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const STEP := 1.0 / 60.0
const AXE := {"objet": "hache_pierre", "pierre": 1, "taille": 5, "lien": 1, "tours": 8, "usure": 400}
var checks := 0
var failures := 0
var world: Node3D
var heard := 0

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

func _run() -> void:
	_lists()
	_times()
	world = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await frames(10)
	world.player.set_physics_process(false)
	world.set_game_mode(Inventory.SURVIVAL)
	world.developer_mode = true
	_wood()
	_shoot()
	await _craft()
	Rules.leave()
	world.queue_free()
	await frames(2)
	print("RESULT: %d player rules checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func origin_of(key: String) -> float:
	return Rules.row_of(key).get("origin", -1.0)

func keys_of(page: Dictionary) -> Array:
	return page.get("rows", []).map(func(row: Dictionary) -> String: return row.key)

func _lists() -> void:
	var pages: Dictionary = Rules.pages("joueur")
	check(not pages.bois.has("rows") and keys_of(pages["bois/main"]) == ["bois/tout", "bois/couper", "bois/rejet"] and pages.fabriquer.rows.size() == Crafting.TIME_RULES.size() + 1, "pages Bois, by hand (2 times) and Fabriquer, each with its factor")
	check(keys_of(pages["bois/hache_pierre"]) == ["bois/hache_pierre/couper", "bois/ecorce_pin"] and keys_of(pages["bois/eclats"]) == ["bois/silex/ecorce_pin", "bois/eclat/ecorce_pin"] and not pages.has("bois/pioche_pierre"), "Bois: a page for the axe, one for the flakes, none for the pickaxe")
	check(is_equal_approx(origin_of("bois/hache_pierre/couper"), Trees.CHOP_SECONDS / 3.0) and origin_of("bois/silex/ecorce_pin") == 6.0 and origin_of("bois/eclat/ecorce_pin") == 8.0, "the axe and the flakes: the game's own times")
	# Un outil inventé : sa page se fait toute seule.
	var made_up: Dictionary = PlayerRules._wood({"hache_pierre": {"bois": 3.0}, "scie_essai": {"bois": 5.0}})
	check(made_up.has("bois/hache_pierre") and keys_of(made_up.get("bois/scie_essai", {})) == ["bois/scie_essai/couper", "bois/scie_essai/ecorce_pin"] and is_equal_approx(made_up["bois/scie_essai"].rows[0].origin, 0.5) and made_up["bois/scie_essai"].rows[1].hand == "bois/ecorce_pin", "a made-up tool gets its own page")
	check(pages["bois/main"].rows[0].key == "bois/tout" and pages.fabriquer.rows[0].key == "fabriquer/tout" and origin_of("bois/tout") == 1.0, "the factor comes first")
	check(origin_of("bois/couper") == Trees.CHOP_SECONDS and origin_of("bois/rejet") == Trees.SHOOT_SECONDS and origin_of("bois/ecorce_pin") == Trees.PINE_BARK_SECONDS, "wood: the game's own times")
	var made := {"tresser": 2.0, "rangee": 0.6, "detresser": 2.0, "fendre": 3.0, "ecorcer": 2.0, "noisette": 1.0, "pomme": 2.0, "epieu": 4.0, "gourdin": 3.0, "tour": 0.6, "relier": 3.0, "silex/tresser": 1.0, "eclat/tresser": 1.5, "navette/tour": 0.3}
	check(made.keys().all(func(work: String) -> bool: return is_equal_approx(origin_of("fabriquer/" + work), made[work]) and is_equal_approx(Crafting.craft_seconds(work), made[work])) and made.size() == Crafting.TIME_RULES.size(), "crafting: the original times have not moved")
	check(Crafting.fire_result().pile[0].brule == Fire.FIRE_START and Fire.FIRE_START == 120.0 and not (Crafting as Script).get_script_constant_map().has("FIRE_START"), "a new fire: one value only")
	check(not Carnet.NODES.any(func(entry: Dictionary) -> bool: return entry.details.contains("hache (3 s)")), "the notebook no longer writes a time that can change")

func _times() -> void:
	Rules.leave()
	check(Trees.ruled_chop(0.5) == 0.5 and Trees.ruled_chop(0.06) == 0.06 and Crafting.craft_seconds("silex/tresser") == 1.0, "nothing changed: the original times")
	Rules.enter({"bois/couper": 5.0, "fabriquer/tresser": 4.0, "fabriquer/tour": 1.2}, true)
	check(is_equal_approx(Trees.ruled_chop(0.5), 1.0) and is_equal_approx(Crafting.craft_seconds("tresser"), 4.0) and is_equal_approx(Crafting.craft_seconds("silex/tresser"), 2.0) and is_equal_approx(Crafting.craft_seconds("eclat/tresser"), 3.0) and is_equal_approx(Crafting.craft_seconds("navette/tour"), 0.6), "changed; a flake or a shuttle follows")
	Rules.put("bois/tout", 0.5)
	Rules.put("fabriquer/tout", 0.5)
	check(is_equal_approx(Trees.ruled_chop(0.5), 0.5) and is_equal_approx(Crafting.craft_seconds("tresser"), 2.0) and is_equal_approx(Crafting.craft_seconds("fendre"), 1.5), "each page's factor")
	Rules.enter({"bois/tout": 0.5}, true)
	check(is_equal_approx(Trees.ruled_chop(0.5), 0.25), "thin wood: its minimum time follows the factor too")
	Rules.enter({"bois/couper": 0.1, "bois/tout": 0.1, "fabriquer/tour": 0.1, "fabriquer/tout": 0.1}, true)
	check(Trees.ruled_chop(0.5) == 0.1 and Trees.ruled_chop(0.06) == 0.06 and Crafting.craft_seconds("navette/tour") > 0.0 and Trees.ruled_chop(0.5, AXE) > 0.0, "the shortest times: never 0")
	_axe_times()
	Rules.leave()

# La hache : elle suit la main tant qu'elle n'est pas réglée elle-même, puis sa qualité ; un bois mince garde ses proportions.
func _axe_times() -> void:
	var quality := Inventory.tool_quality(AXE)
	Rules.leave()
	check(quality > 1.0 and [0.06, 0.5, 5.0].all(func(origin: float) -> bool: return Trees.ruled_chop(origin, AXE) == origin / Inventory.tool_speed(AXE, "bois")) and Trees.ruled_chop(5.0, {"objet": "pioche_pierre"}) == 5.0, "the axe, nothing changed: as before; a pickaxe: as by hand")
	var seen := []
	for values: Dictionary in [{"creuser/terre": 2.0}, {"bois/couper": 5.0}, {"bois/hache_pierre/couper": 2.5}, {"bois/couper": 5.0, "bois/hache_pierre/couper": 2.5 / 3.0}, {"bois/hache_pierre/couper": 2.5, "bois/tout": 2.0}]:
		Rules.enter(values, true)
		seen.append([snappedf(Trees.ruled_chop(5.0), 0.01), snappedf(Trees.ruled_chop(5.0, AXE) * quality * 3.0, 0.01)])
	check(seen == [[5.0, 5.0], [10.0, 10.0], [5.0, 15.0], [10.0, 5.0], [10.0, 30.0]], "by hand, axe (× 3): another time, the hand, the axe alone, the axe at its origin, with the factor: %s" % [seen])

func give(slot: int, value: Dictionary) -> void:
	world.inventory._store().bar[slot] = value

func axe_left() -> int:
	return int(world.inventory.item("bar", Inventory.HANDS[0]).pile[0].usure)

func give_axe() -> void:
	give(Inventory.HANDS[0], {"objet": "hache_pierre", "pile": [{"pierre": 1, "taille": 5, "lien": 1, "tours": 8, "usure": 400}]})

# Une branche neuve au sol, recoupée au milieu, clic maintenu : la durée ; -1 : jamais coupée. axe_at : la hache prise en main en cours de route.
func chop(change_at := -1.0, axe_at := -1.0) -> float:
	var at: Vector3 = world.player.global_position + Vector3(1.0, 0.0, 0.0)
	var index: int = world.ground.drop({"objet": "tronc", "essence": 1, "epaisseur": 20.0, "fin": 20.0, "longueur": 1.0, "poids": 5000.0}, at, at, world._rest_height, 0.0)
	var point: Vector3 = world.ground.entries[index].position
	world.step_chop(STEP, false)
	var time := 0.0
	while time < 60.0:
		time += STEP
		if change_at > 0.0 and time >= change_at:
			Rules.put("bois/couper", 5.0)
			change_at = -1.0
		if axe_at > 0.0 and time >= axe_at:
			give_axe()
			axe_at = -1.0
		if world._step_chop_ground(STEP, index, point):
			return time
	return -1.0

func _wood() -> void:
	give_axe()
	world.inventory.select(Inventory.HANDS[0])
	Rules.enter({}, true)
	var speed: float = world.tool_speed("bois")
	var normal := chop()
	var worn := 400 - axe_left()
	check(speed > 1.0 and absf(normal - 5.0 / speed) < 0.1 and worn > 0, "a log of 20 cm with the axe: %.2f s, %d hits of wear" % [normal, worn])
	Rules.put("bois/tout", 4.0)
	var left := axe_left()
	var slow := chop()
	check(absf(slow - 4.0 * normal) < 0.2 and left - axe_left() == worn, "× 4: %.2f s, the same wear" % slow)
	Rules.put("bois/tout", 0.1)
	left = axe_left()
	var fast := chop()
	check(fast > 0.0 and fast < 0.5 and left - axe_left() == worn, "× 0,1: %.2f s, the same wear" % fast)
	Rules.enter({}, true)
	var during := chop(0.5)
	var after := chop()
	check(absf(during - normal) < 0.05 and absf(after - 2.0 * normal) < 0.15, "changed during a work: that one ends as it began (%.2f s), the next one follows (%.2f s)" % [during, after])
	# 0.1.2.5 (#435) : la hache réglée seule ; puis à son origine, la main changée ; la même usure.
	give_axe()
	Rules.enter({"bois/hache_pierre/couper": 2.5}, true)
	left = axe_left()
	var alone := chop()
	check(absf(alone - 3.0 * normal) < 0.15 and left - axe_left() == worn, "the axe set alone, × 3: %.2f s, the same wear" % alone)
	Rules.enter({"bois/couper": 5.0, "bois/hache_pierre/couper": Trees.CHOP_SECONDS / 3.0}, true)
	left = axe_left()
	var kept := chop()
	check(absf(kept - normal) < 0.05 and left - axe_left() == worn, "the axe set to its origin, the hand slower: %.2f s, the same wear" % kept)
	give(Inventory.HANDS[0], {})
	var bare := chop()
	give(Inventory.HANDS[0], {})
	Rules.enter({}, true)
	var taken := chop(-1.0, 0.5)
	check(absf(bare - 10.0) < 0.1 and absf(taken - normal) < 0.1, "by hand: %.2f s; the axe taken during the work: its own time (%.2f s)" % [bare, taken])
	Rules.leave()

func _shoot() -> void:
	for seconds: float in [2.0, 6.0]:
		Rules.enter({"bois/rejet": seconds}, true)
		var column: Vector2i = world._player_column()
		var body := StaticBody3D.new()
		body.set_meta("shoot", {"id": "essai-%d" % int(seconds), "epaisseur": 2.0, "longueur": 1.5})
		body.set_meta("column", column)
		world.add_child(body)
		body.global_position = world.player.global_position + Vector3(0.0, 0.0, 1.5)
		var time := 0.0
		while time < 20.0:
			time += STEP
			if world._step_break_shoot(STEP, body):
				break
		check(absf(time - seconds) < 0.1, "a hazel shoot: %.2f s" % time)
		body.queue_free()
	# L'écorce de pin : hache, silex, autre éclat ; tous suivent la hache tant qu'ils ne sont pas réglés eux-mêmes.
	for wanted: Array in [[{}, [3.0, 6.0, 8.0]], [{"bois/ecorce_pin": 1.5}, [1.5, 3.0, 4.0]], [{"bois/silex/ecorce_pin": 2.0}, [3.0, 2.0, 8.0]], [{"bois/ecorce_pin": 6.0, "bois/eclat/ecorce_pin": 8.0}, [6.0, 12.0, 8.0]]]:
		Rules.enter(wanted[0], true)
		var barked := []
		for held: Dictionary in [{"objet": "hache_pierre", "pile": [{"pierre": 1, "taille": 5, "usure": 400}]}, {"objet": "eclat_silex", "pile": [{}]}, {"objet": "eclat_calcaire", "pile": [{}]}]:
			give(Inventory.HANDS[0], held)
			world.gather_time = 0.0
			var time := 0.0
			while time < 20.0:
				time += STEP
				if world._step_pine_bark(STEP, {}):
					break
			barked.append(snappedf(time, 0.1))
		check(barked == wanted[1], "pine bark, axe, flint, other flake, %s: %s" % [wanted[0], barked])
	Rules.leave()

# Un travail de fabrication, clic maintenu : sa durée ; les moments entendus dans « heard ».
func hold(ui: CanvasLayer, step: Callable) -> float:
	var before: int = ui.impacts
	ui.holding = true
	ui.hold_time = 0.0
	var time := 0.0
	while time < 150.0:
		time += STEP
		if step.call(STEP):
			heard = ui.impacts - before
			return time
	return -1.0

func pick(ui: CanvasLayer, role: String, value: Dictionary) -> void:
	ui.picks[role] = {"label": "essai", "value": value, "area": "", "index": -1, "unit": -1, "creative": true}

func _craft() -> void:
	world._prepare_crafting()
	await frames(2)
	var ui: CanvasLayer = world.crafting_ui
	ui.open()
	await frames(2)
	# Les orties piquent autant, quelle que soit la durée.
	var lost := []
	for values: Dictionary in [{}, {"fabriquer/tout": 4.0}, {"fabriquer/tout": 0.1}]:
		Rules.enter(values, true)
		for slot: int in Inventory.HANDS + Inventory.POCKETS:
			give(slot, {})
		give(Inventory.POCKETS[0], {"objet": "fibre_ortie", "pile": [{}, {}, {}]})
		ui.choose_action("tresser")
		ui.pick("fibres", Crafting.choices(world.inventory, "fibres")[0])
		var life: int = world.health.value
		var wanted: float = Crafting.craft_seconds("tresser")
		check(ui.status.text.contains("(%s)" % ui._time_text(wanted)), "the sentence tells the real time: " + ui._time_text(wanted))
		var time := hold(ui, ui.step_braid)
		lost.append(life - world.health.value)
		check(absf(time - wanted) < 0.05 and heard > 0, "braiding: %.2f s, %d sounds" % [time, heard])
	check(lost[0] > 0 and lost[1] == lost[0] and lost[2] == lost[0], "nettles sting as much, faster or slower: %s" % [lost])
	# Les autres : la durée réglée, et le geste se fait (s'entend) au moins une fois, même très court.
	var stick := {"objet": "branche", "essence": 1, "epaisseur": 3.0, "fin": 2.8, "longueur": 1.2, "poids": 500.0}
	for work: Array in [["fendre", "manche", stick, "fendre"], ["ecorcer", "bois", stick, "ecorcer"], ["ecorcer", "bois", {"objet": "noisette"}, "noisette"], ["ecorcer", "bois", {"objet": "pomme", "taille": 2}, "pomme"], ["epieu", "hampe", stick, "epieu"], ["gourdin", "massue", stick, "gourdin"], ["detresser", "tresse", {"objet": "ficelle_lin", "longueur": 0.33}, "detresser"], ["relier", "outil_use", {"objet": "hache_pierre", "pierre": 1, "taille": 5, "lien": 1, "tours": 8, "usure": 10}, "relier"]]:
		var seen := []
		for values: Dictionary in [{}, {"fabriquer/tout": 2.0}, {"fabriquer/" + work[3]: 0.1}]:
			Rules.enter(values, true)
			ui.choose_action(work[0])
			ui.picks = {}
			pick(ui, work[1], work[2])
			for role: String in ui._roles():
				if not ui.picks.has(role):
					pick(ui, role, {"objet": {"casse": "caillou", "lien": "ficelle_lin"}.get(role, "eclat_silex")})
					ui.picks[role].bind = "ficelle_lin"
			var wanted: float = Crafting.craft_seconds(work[3])
			var time := hold(ui, ui.step_split if work[0] == "fendre" else ui.step_hold)
			seen.append(absf(time - wanted) < 0.05 and heard > 0)
		check(not seen.has(false), "%s: original, × 2 and 0.1 s, heard each time %s" % [work[3], seen])
	# Ficeler et nouer : un tour, une rangée ; relâcher compte avec le temps réglé.
	Rules.enter({"fabriquer/tour": 0.1, "fabriquer/rangee": 0.1}, true)
	ui.choose_action("ficeler")
	ui.picks = {}
	pick(ui, "a_ficeler", {"objet": "hache_a_ficeler", "pierre": 1, "taille": 5, "poids": 600.0})
	pick(ui, "lien", {"objet": "ficelle_lin"})
	ui.picks.lien.bind = "ficelle_lin"
	check(ui._hint().contains("toutes les 0,1 s"), "tying: the sentence tells the real time")
	var tied := hold(ui, ui.step_bind)
	check(absf(tied - 0.8) < 0.05 and heard >= 7, "8 turns: %.2f s, %d sounds" % [tied, heard])
	ui.choose_action("nouer")
	ui.picks = {}
	pick(ui, "filet", {"objet": "cordelette_lin"})
	pick(ui, "bretelle", {"objet": "cordelette_lin"})
	ui.picks.filet.cordes = "cordelette_lin"
	ui.picks.bretelle.bretelle = "cordelette_lin"
	ui.holding = true
	ui.hold_time = 0.0
	ui.step_knot(0.55)
	check(ui.status.text.contains(" 5 ") and ui.ring.progress > 0.0, "5 rows after 0.55 s: " + ui.status.text)
	ui.release_hold()
	Rules.leave()
	ui.queue_free()
