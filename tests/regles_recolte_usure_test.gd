extends SceneTree
# 0.1.2.5 (#274, #435) : « Réglages du joueur », les pages « Récolter » et « Usure » : temps d'origine à la main et avec chaque éclat (le silex,
# le meilleur : 1 s ; les autres : 1,5 s), un temps réglé dure ce temps ; usure de 0 à 1000 %, à 0 % ni usure, ni barre, ni ligne.
const Rules = preload("res://scripts/world/rules.gd")
const RulesPlayer = preload("res://scripts/world/rules_player.gd")
const Fibers = preload("res://scripts/items/fibers.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const STEP := 1.0 / 60.0
const AXE := {"pierre": 1, "taille": 5, "essence": 1, "souplesse": 3, "lien": 1, "tours": 8}
var checks := 0
var failures := 0
var world: Node3D

# Le vrai monde ; seulement la visée est choisie, et la récolte finie est notée au lieu de toucher au terrain.
class Field extends "res://scripts/world/world.gd":
	var aimed := {}
	var done := ""
	func aimed_harvest(_hit: Dictionary) -> Dictionary:
		return aimed
	func aimed_plant(_hit: Dictionary) -> Dictionary:
		return aimed if aimed.kind == "plante" else {}
	func aimed_grass(_hit: Dictionary) -> Dictionary:
		return aimed if aimed.kind == "herbe" else {}
	func harvest(target: Dictionary, _keep := true) -> bool:
		done = target.kind
		return true
	func pull_plant(_target: Dictionary, _collect: bool) -> bool:
		done = "plante entière"
		return true
	func pull_grass(_at: Vector3, _collect: bool = false) -> bool:
		done = "herbe"
		return true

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
	world = load("res://scenes/world.tscn").instantiate()
	world.set_script(Field)
	root.add_child(world)
	await frames(10)
	world.player.set_physics_process(false)
	world.set_physics_process(false)
	world.set_process(false)
	world.set_game_mode(Inventory.SURVIVAL)
	_harvest()
	_two_flakes()
	_uses()
	_tools()
	_helpers()
	_bags()
	_shown()
	_pages()
	Rules.leave()
	world.queue_free()
	await frames(2)
	print("RESULT: %d harvest and wear rules checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func hands(left: String, right := "") -> void:
	for index in range(2):
		var id: String = [left, right][index]
		world.inventory.put("bar", index, {})
		if not id.is_empty():
			world.inventory.put("bar", index, {"objet": id, "pile": [{"poids": 40.0}]})

# Le temps réel d'un geste : le bouton maintenu, image après image.
func took(kind: String, weed := false) -> float:
	world.aimed = {"kind": kind, "key": kind + "/essai", "point": Vector3.ZERO}
	world.done = ""
	world.player.left_mode = 3
	world.step_harvest(STEP, false)
	world.step_weed(STEP, false)
	for frame in range(1, 3000):
		if weed:
			world.step_weed(STEP, true)
		else:
			world.step_harvest(STEP, true)
		if not world.done.is_empty():
			return frame * STEP
	return INF

func lasts(kind: String, seconds: float, label: String, weed := false) -> void:
	var real := took(kind, weed)
	check(absf(real - seconds) <= STEP * 1.5, "%s: %.2f s (%.2f)" % [label, seconds, real])

func _harvest() -> void:
	Rules.leave()
	hands("")
	lasts("plante", 2.0, "fibres by hand")
	lasts("liane", 2.0, "a liane by hand")
	lasts("herbe", 0.35, "grass (R)")
	lasts("herbe", 0.35, "grass (left click)", true)
	lasts("plante", 1.2, "a whole plant", true)
	hands("eclat_silex")
	lasts("plante", 1.0, "silex flake")
	lasts("herbe", 0.35, "grass: a flake changes nothing")
	for id in ["eclat_calcaire", "eclat_pierre", "eclat_pierre_sombre"]:
		hands("", id)
		lasts("plante", 1.5, id)
	lasts("liane", 1.5, "a liane with another flake")
	Rules.enter({"recolter/fibres": 4.0}, true)
	lasts("plante", 3.0, "4 s by hand: another flake follows")
	hands("eclat_silex")
	lasts("plante", 2.0, "4 s by hand: silex follows")
	hands("")
	lasts("plante", 4.0, "4 s by hand")
	Rules.enter({"recolter/silex/fibres": 3.0}, true)
	lasts("plante", 2.0, "silex set alone: the hand keeps its time")
	hands("eclat_silex")
	lasts("plante", 3.0, "silex set alone")
	hands("eclat_pierre")
	lasts("plante", 1.5, "silex set alone: the other flakes keep theirs")
	Rules.enter({"recolter/tout": 2.0}, true)
	lasts("plante", 3.0, "all harvesting × 2: a flake")
	lasts("herbe", 0.7, "all harvesting × 2: grass")
	hands("")
	lasts("plante", 4.0, "all harvesting × 2: by hand")
	Rules.enter({"recolter/herbe": 3.0, "recolter/plante": 5.0}, true)
	lasts("herbe", 3.0, "grass set to 3 s (R)")
	lasts("herbe", 3.0, "grass set to 3 s (left click)", true)
	lasts("plante", 5.0, "a whole plant set to 5 s", true)
	lasts("plante", 2.0, "fibres have not moved")
	Rules.enter({"recolter/fibres": 9.0, "recolter/herbe": 3.0}, false)
	lasts("plante", 2.0, "sleeping settings: fibres")
	lasts("herbe", 0.35, "sleeping settings: grass")
	Rules.enter({"recolter/fibres": 9.0, "recolter/herbe": 3.0, "recolter/plante": 5.0}, true)
	world.set_game_mode(Inventory.CREATIVE)
	Rules.wake(true)
	lasts("plante", 0.3, "Créatif: unchanged")
	lasts("herbe", 0.3, "Créatif: grass unchanged")
	lasts("plante", 0.3, "Créatif: a whole plant unchanged", true)
	world.set_game_mode(Inventory.SURVIVAL)
	Rules.leave()

func _two_flakes() -> void:
	hands("")
	check(not world.holding_flake() and world.held_blade_kind() == "", "no flake in hand")
	hands("eclat_calcaire", "eclat_silex")
	check(world.holding_flake() and world.held_blade_kind() == "silex", "a flake in each hand: silex counts")
	lasts("plante", 1.0, "a flake in each hand")
	world._wear_flake()
	check(not world.inventory.item("bar", 0).pile[0].has("usure") and int(world.inventory.item("bar", 1).pile[0].usure) == 39, "and silex is the one that wears")
	Rules.enter({"recolter/eclat/fibres": 0.5}, true)
	check(world.held_blade_kind() == "eclat", "the other one set faster: it counts")
	Rules.leave()

func _uses() -> void:
	Rules.leave()
	check(Inventory.worn_uses("epieu", 1) == 1 and Inventory.worn_uses("epieu", 7) == 7, "100 %: as before")
	Rules.enter({"usure/epieu": 0.5}, true)
	var spent := 0
	for turn in range(10):
		spent += Inventory.worn_uses("epieu", 1)
	check(spent == 5, "50 %%: ten uses count for five (%d)" % spent)
	Rules.enter({"usure/epieu": 0.1}, true)
	spent = 0
	for turn in range(100):
		spent += Inventory.worn_uses("epieu", 1)
	check(spent == 10, "10 %%: a hundred uses count for ten (%d)" % spent)
	Rules.enter({"usure/epieu": 2.0, "usure/tout": 1.5}, true)
	check(Inventory.worn_uses("epieu", 1) == 3 and Inventory.worn_uses("navette", 2) == 3, "its own factor and « Toute l'usure » multiply")
	Rules.enter({"usure/tout": 0.0}, true)
	check(Inventory.worn_uses("epieu", 50) == 0 and Inventory.worn_uses("hache_pierre", 50) == 0, "0 % everywhere: nothing wears")
	Rules.enter({"usure/tout": 0.0, "usure/epieu": 5.0}, false)
	check(Inventory.worn_uses("epieu", 1) == 1, "sleeping settings: normal wear")
	Rules.leave()

func axe_left() -> int:
	return Inventory.tool_left(Inventory.units(world.inventory.item("bar", 0))[0])

func _tools() -> void:
	hands("")
	world.inventory.select(0)
	world.inventory.put("bar", 0, {"objet": "hache_pierre", "pile": [AXE.merged({"usure": 100})]})
	world.use_tool("bois", 5.0)
	check(axe_left() == 90, "axe, 100 %: 5 s of work, 10 hits")
	Rules.enter({"usure/hache_pierre": 2.0}, true)
	world.use_tool("bois", 5.0)
	check(axe_left() == 70, "axe, 200 %: 20 hits")
	Rules.enter({"usure/hache_pierre": 0.5}, true)
	world.use_tool("bois", 0.1)
	world.use_tool("bois", 0.1)
	check(axe_left() == 69, "axe, 50 %: two hits count for one")
	Rules.enter({"usure/hache_pierre": 0.0}, true)
	check(not world.use_tool("bois", 500.0) and axe_left() == 69, "axe, 0 %: nothing wears, nothing breaks")
	Rules.enter({"usure/hache_pierre": 0.0}, false)
	world.use_tool("bois", 5.0)
	check(axe_left() == 59, "axe, sleeping settings: normal wear")
	Rules.leave()

func _helpers() -> void:
	hands("eclat_silex", "eclat_pierre")
	Rules.enter({"usure/silex": 0.0, "usure/eclat": 2.0}, true)
	var kept: Dictionary = world.inventory.wear_helper("bar", 0, 0, 100)
	check(kept.get("objet") == "eclat_silex" and not world.inventory.item("bar", 0).pile[0].has("usure"), "silex, 0 %: neither worn nor broken, still new")
	world.inventory.wear_helper("bar", 1, 0, 1)
	check(int(world.inventory.item("bar", 1).pile[0].usure) == 10, "another flake, 200 %: two uses")
	check(world.inventory.wear_helper("bar", 1, 0, 5).is_empty() and world.inventory.item("bar", 1).is_empty(), "another flake, 200 %: gone after 6 uses instead of 12")
	Rules.enter({"usure/silex": 0.5}, true)
	world.inventory.wear_helper("bar", 0, 0, 1)
	world.inventory.wear_helper("bar", 0, 0, 1)
	check(int(world.inventory.item("bar", 0).pile[0].usure) == 39, "silex, 50 %: two uses count for one")
	Rules.leave()
	world.inventory.wear_helper("bar", 0, 0, 1)
	check(int(world.inventory.item("bar", 0).pile[0].usure) == 38, "silex, 100 %: one use")
	Rules.enter({"usure/tout": 0.0}, true)
	check(not Inventory.same_kind({"objet": "epieu", "pile": [{"usure": 12}]}, {"objet": "epieu", "pile": [{}]}) and not Inventory.same_kind({"objet": "archet", "pile": [{"usure": 3}]}, {"objet": "archet", "pile": [{}]}), "0 %: a used spear or bow still keeps its own slot")
	Rules.leave()

func bag_after(factor: float) -> float:
	Rules.enter({"usure/sacs": factor}, true)
	var worn := Inventory.new()
	worn.set_mode(Inventory.SURVIVAL)
	worn.wear_bag({"objet": "sac_filet", "pile": [{"lien": 1, "rangees": 10, "bretelle": 0}]}, 0)
	worn.put("bar", 6, {"objet": "caillou", "pile": [{"taille": 4}]})
	check(worn.wear_bags(10.0).is_empty(), "bag, %d %%: not broken after 10 minutes" % roundi(factor * 100.0))
	return Inventory.bag_solidity(worn.bag(0))

func _bags() -> void:
	check(is_equal_approx(bag_after(1.0), 90.0) and is_equal_approx(bag_after(2.0), 80.0) and is_equal_approx(bag_after(0.5), 95.0) and is_equal_approx(bag_after(0.0), 100.0), "bags: 10 % in 10 minutes, twice, half, nothing")
	Rules.leave()

func has_line(value: Dictionary, start: String) -> bool:
	return Inventory.detail_lines(value).any(func(line): return str(line).begins_with(start))

func _shown() -> void:
	var axe := {"objet": "hache_pierre", "pile": [AXE.merged({"usure": 30})]}
	var flat_axe := Inventory.flat("hache_pierre", axe.pile[0])
	var flake := {"objet": "eclat_silex", "pile": [{}, {"usure": 10}]}
	var flat_flake := Inventory.flat("eclat_silex", flake.pile[1])
	var bag := {"objet": "sac_filet", "lien": 1, "rangees": 10, "solidite": 70.0}
	Rules.leave()
	check(is_equal_approx(Inventory.wear_share(axe), 30.0 / Inventory.tool_durability(flat_axe)) and is_equal_approx(Inventory.wear_share(flake), 0.25) and is_equal_approx(Inventory.wear_share(bag), 0.7), "the three wear bars, as before")
	check(Inventory.wear_share({"objet": "eclat_silex", "pile": [{}]}) < 0.0 and Inventory.wear_share({"objet": "sac_filet"}) < 0.0 and Inventory.wear_share({"objet": "pomme", "pile": [{}]}) < 0.0 and Inventory.wear_share({}) < 0.0, "no bar for a new flake, a new bag, an apple, an empty slot")
	check(has_line(flat_axe, "Usure") and has_line(flat_flake, "Usure") and has_line(bag, "Solidité"), "their lines in the details")
	Rules.enter({"usure/hache_pierre": 0.0}, true)
	check(Inventory.wear_share(axe) < 0.0 and not has_line(flat_axe, "Usure") and Inventory.wear_share(flake) > 0.0 and has_line(flat_flake, "Usure"), "axe at 0 %: neither bar nor line; the flake keeps its own")
	check(not Inventory.tool_report(flat_axe).resume.contains("coups"), "axe at 0 %: its card no longer counts hits")
	Rules.enter({"usure/tout": 0.0}, true)
	check(Inventory.wear_share(axe) < 0.0 and Inventory.wear_share(flake) < 0.0 and Inventory.wear_share(bag) < 0.0, "« Toute l'usure » at 0 %: no bar at all")
	check(not has_line(flat_axe, "Usure") and not has_line(flat_flake, "Usure") and not has_line(bag, "Solidité") and has_line(bag, "Porte"), "« Toute l'usure » at 0 %: no line either")
	Rules.enter({"usure/tout": 0.3}, true)
	check(is_equal_approx(Inventory.wear_share(flake), 0.25) and is_equal_approx(Inventory.wear_share(bag), 0.7), "wear back: the bar is where it was")
	Rules.enter({"usure/tout": 0.0}, false)
	check(Inventory.wear_share(axe) > 0.0, "sleeping settings: the bar stays")
	Rules.leave()
	Inventory.current_mode = Inventory.CREATIVE
	check(Inventory.wear_share(axe) < 0.0, "Créatif: no bar")
	Inventory.current_mode = Inventory.SURVIVAL

func _pages() -> void:
	var keys: Array = RulesPlayer._wear({"scie_pierre": {"bois": 2.0}}, {"eclat_obsidienne": 5}).usure.rows.map(func(row: Dictionary) -> String: return row.key)
	check(keys == ["usure/tout", "usure/scie_pierre", "usure/eclat", "usure/sacs"], "a new tool gets its line by itself (%s)" % str(keys))
	var everything: Array = Inventory.TOOL_SPEEDS.keys() + Inventory.HELPER_USES.keys() + [Inventory.BAG_ID]
	check(everything.all(func(id: String) -> bool: return not Rules.row_of(Inventory.wear_key(id)).is_empty()), "everything that wears has its line")
	for work: String in Fibers.HARVEST_RULES:
		for blade: String in [""] + Inventory.BLADE_KINDS.keys():
			var key: String = "recolter/%s/%s" % [blade, work] if Fibers.HARVEST_RULES[work][5].has(blade) else Fibers.HARVEST_RULES[work][0]
			check(is_equal_approx(Rules.row_of(key).get("origin", -1.0), Fibers.harvest_seconds(work, blade)), "the page shows the game's time: %s" % key)
