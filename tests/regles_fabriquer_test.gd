extends SceneTree
# 0.1.2.5 (#435, #274) : fabriquer avec un outil : tresser à la main, au silex, avec un autre éclat, ficeler avec ou sans navette. L'outil
# suit la main tant qu'il n'est pas réglé lui-même ; les phrases donnent le vrai temps ; les orties piquent selon le temps d'origine.
const Rules = preload("res://scripts/world/rules.gd")
const Crafting = preload("res://scripts/items/crafting_rules.gd")
const Fire = preload("res://scripts/items/fire.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const STEP := 1.0 / 60.0
const FLAKES := {"": "", "silex": "eclat_silex", "eclat": "eclat_calcaire"}
var checks := 0
var failures := 0
var world: Node3D
var ui: CanvasLayer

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
	_times()
	_order()
	world = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await frames(10)
	world.player.set_physics_process(false)
	world.set_game_mode(Inventory.SURVIVAL)
	world._prepare_crafting()
	await frames(2)
	ui = world.crafting_ui
	ui.open()
	await frames(2)
	_braid()
	_sentences()
	_tie()
	_wear()
	_fire()
	Rules.leave()
	ui.queue_free()
	world.queue_free()
	await frames(2)
	print("RESULT: %d crafting with a tool checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# Tresser (main, silex, autre éclat), un tour (main, navette).
func times() -> Array:
	return [Crafting.braid_seconds(), Crafting.braid_seconds("silex"), Crafting.braid_seconds("eclat"), Crafting.turn_seconds(false), Crafting.turn_seconds(true)]

func same(wanted: Array) -> bool:
	var found := times()
	return range(wanted.size()).all(func(index: int) -> bool: return is_equal_approx(found[index], wanted[index]))

# Les réglages essayés, et les cinq temps attendus.
const CASES := {
	"original": [{}, [2.0, 1.0, 1.5, 0.6, 0.3]],
	"the hand set: the tools follow": [{"fabriquer/tresser": 4.0, "fabriquer/tour": 1.2}, [4.0, 2.0, 3.0, 1.2, 0.6]],
	"a tool set alone": [{"fabriquer/silex/tresser": 0.4, "fabriquer/navette/tour": 0.5}, [2.0, 0.4, 1.5, 0.6, 0.5]],
	"a tool set to its original time, the hand changed": [{"fabriquer/tresser": 4.0, "fabriquer/eclat/tresser": 1.5, "fabriquer/tour": 1.2, "fabriquer/navette/tour": 0.3}, [4.0, 2.0, 1.5, 1.2, 0.3]],
	"the factor of crafting": [{"fabriquer/tout": 2.0, "fabriquer/silex/tresser": 0.5}, [4.0, 1.0, 3.0, 1.2, 0.6]],
}

func _times() -> void:
	for label: String in CASES:
		Rules.enter(CASES[label][0], true)
		check(same(CASES[label][1]), "%s: %s" % [label, times()])
	Rules.enter(CASES["a tool set alone"][0], false)
	check(same(CASES.original[1]), "asleep settings: the original times")
	Rules.leave()

func _order() -> void:
	var inventory := Inventory.new()
	inventory.set_mode(Inventory.SURVIVAL)
	inventory.put("bar", Inventory.HANDS[0], {"objet": "eclat_calcaire", "pile": [{}]})
	inventory.put("bar", Inventory.HANDS[1], {"objet": "eclat_pierre", "pile": [{}]})
	inventory.put("bar", Inventory.POCKETS[0], {"objet": "eclat_silex", "pile": [{}]})
	var ids: Array = Crafting.aid_choices(inventory, "eclat").map(func(choice: Dictionary) -> String: return choice.value.objet)
	check(ids == ["eclat_silex", "eclat_calcaire", "eclat_pierre"], "flint is offered first: %s" % [ids])

func give(slot: int, value: Dictionary) -> void:
	world.inventory._store().bar[slot] = value

# Mains et poches vides, puis 3 fibres et l'éclat voulu, choisi comme dans le menu.
func ready_to_braid(fibre: String, flake: String) -> void:
	for slot: int in Inventory.HANDS + Inventory.POCKETS:
		give(slot, {})
	give(Inventory.POCKETS[0], {"objet": fibre, "pile": [{}, {}, {}]})
	ui.picks = {}
	ui.choose_action("tresser")
	if not flake.is_empty():
		give(Inventory.POCKETS[1], {"objet": flake, "pile": [{}]})
	ui.pick("fibres", Crafting.choices(world.inventory, "fibres")[0])
	if not flake.is_empty():
		ui._toggle_optional("eclat_aide", Crafting.aid_choices(world.inventory, "eclat")[0])

# Clic maintenu jusqu'au bout : sa durée.
func hold(step: Callable) -> float:
	ui.holding = true
	ui.hold_time = 0.0
	var time := 0.0
	while time < 60.0:
		time += STEP
		if step.call(STEP):
			return time
	return -1.0

func _braid() -> void:
	var stings := {}
	for label: String in CASES:
		Rules.enter(CASES[label][0], true)
		var index := 0
		for kind: String in FLAKES:
			ready_to_braid("fibre_ortie", FLAKES[kind])
			world.health.value = 100
			var wanted: float = CASES[label][1][index]
			var told: bool = ui.status.text.contains("(%s)" % ui._time_text(wanted))
			var time := hold(ui.step_braid)
			check(told and absf(time - wanted) < 0.05, "%s, braiding « %s »: %.2f s, told" % [label, kind, time])
			stings.get_or_add(kind, []).append(100 - int(world.health.value))
			index += 1
	for kind: String in stings:
		var all: Array = stings[kind]
		check(all[0] > 0 and all.all(func(lost: int) -> bool: return lost == all[0]), "nettles, « %s »: the same stings whatever the settings %s" % [kind, all])
	Rules.leave()

func _sentences() -> void:
	Rules.leave()
	ready_to_braid("fibre_lin", "")
	check(ui.status.text.contains("silex 1 s, autre éclat 1,5 s") and ui._optional_title("eclat_aide").contains("silex 1 s, autre éclat 1,5 s ; à la main : 2 s"), "without a flake: what each one brings: " + ui.status.text)
	Rules.enter({"fabriquer/tresser": 4.0, "fabriquer/silex/tresser": 0.4}, true)
	check(ui._hint().contains("silex 0,4 s, autre éclat 3 s") and ui._optional_title("eclat_aide").contains("à la main : 4 s"), "the same, with settings: " + ui._hint())
	ready_to_braid("fibre_lin", "eclat_silex")
	check(ui.status.text.contains("(0,4 s)") and ui.status.text.contains("à la main : 4 s"), "a flint flake chosen: " + ui.status.text)
	Rules.leave()

func ready_to_tie(shuttle: bool) -> void:
	ui.choose_action("ficeler")
	ui.picks = {}
	for role: Array in [["a_ficeler", {"objet": "hache_a_ficeler", "pierre": 1, "taille": 5, "poids": 600.0}], ["lien", {"objet": "ficelle_lin"}], ["navette_aide", {"objet": "navette", "essence": 1}]]:
		if role[0] != "navette_aide" or shuttle:
			ui.picks[role[0]] = {"label": "essai", "value": role[1], "area": "", "index": -1, "unit": -1, "creative": true}
	ui.picks.lien.bind = "ficelle_lin"

func _tie() -> void:
	for label: String in CASES:
		Rules.enter(CASES[label][0], true)
		for shuttle: bool in [false, true]:
			var turn: float = CASES[label][1][4 if shuttle else 3]
			ready_to_tie(shuttle)
			var told: bool = ui._hint().contains("toutes les %s" % ui._time_text(turn))
			var time := hold(ui.step_bind)
			check(told and absf(time - turn * Crafting.TURNS_MAX) < 0.05, "%s, tying, shuttle %s: %.2f s, told" % [label, shuttle, time])
			# Relâcher : les tours déjà faits, au temps réglé.
			ready_to_tie(shuttle)
			ui.holding = true
			ui.hold_time = 0.0
			ui.step_bind(turn * (Crafting.TURNS_MIN + 1.5))
			var done: bool = ui.release_hold()
			check(done and ui.status.text.contains("(%d tours)" % (Crafting.TURNS_MIN + 1)), "released: " + ui.status.text)
	Rules.enter({"fabriquer/navette/tour": 0.5}, true)
	ready_to_tie(false)
	check(ui._hint().contains("navette (facultatif) : 0,5 s") and ui._optional_title("navette_aide").contains("un tour en 0,5 s ; à la main : 0,6 s"), "the shuttle's real time: " + ui._hint())
	Rules.leave()

# Un usage par ficelle, quel que soit le temps ; usure à 0 % : l'éclat reste choisi, comme neuf.
func _wear() -> void:
	var full: int = Inventory.HELPER_USES.eclat_calcaire
	for case: Array in [[{}, full - 1], [{"fabriquer/tout": 4.0}, full - 1], [{"usure/tout": 0.0}, full]]:
		Rules.enter(case[0], true)
		ready_to_braid("fibre_lin", "eclat_calcaire")
		hold(ui.step_braid)
		var left := Inventory.helper_left(Inventory.flat("eclat_calcaire", world.inventory.item("bar", Inventory.POCKETS[1]).pile[0]))
		check(ui.picks.has("eclat_aide") and Crafting.still_there(world.inventory, ui.picks.eclat_aide) and left == case[1], "%s: the flake stays chosen, %d uses left" % [case[0], left])
	Rules.leave()

func _fire() -> void:
	Rules.leave()
	check(ui._fire_text("allumer") == "3,5 s" and ui._fire_text("durcir") == "5 s", "fire: the original times are told")
	check(Crafting.fire_result().pile[0].brule == 120.0 and ui._burn_text(Fire.start_minutes()) == "2 h" and ui._optional_title("resine_aide").contains("5 h au lieu de 10 h"), "a new fire: 2 h; torches: 10 h and 5 h")
	Rules.enter({"feu/allumer": 7.0, "feu/tout": 0.5, "feu/duree_feu": 5.0, "feu/duree_torche": 2.5}, true)
	check(ui._fire_text("allumer") == "3,5 s" and ui._fire_text("durcir") == "2,5 s", "fire: the set times are told, with the factor")
	check(Crafting.fire_result().pile[0].brule == 300.0 and ui._burn_text(Fire.start_minutes()) == "5 h" and ui._burn_text(Fire.torch_minutes("torche")) == "2 h 30", "set: a new fire burns 5 h, a torch 2 h 30")
	Rules.leave()
