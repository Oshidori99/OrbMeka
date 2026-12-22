extends SceneTree
# 0.0.8.64 (demandes de l'utilisateur) : S + H : le 2e sac dans la barre du bas à la place des poches (les règles
# suivent : poids, mailles, ce qu'on porte, la case d'une main ou d'une poche) ; la vraie raison quand la case choisie
# pour les objets récupérés refuse (les fibres passent entre les mailles du sac) ; la fabrication : épaisseur moyenne
# d'une branche, raison d'un refus, objet de même sorte qui ne bouge plus.
const Inventory = preload("res://scripts/items/inventory.gd")
const Rules = preload("res://scripts/items/crafting_rules.gd")
const Controls = preload("res://scripts/menus/controls.gd")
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

func bags() -> Inventory:
	var inv := Inventory.new()
	inv.set_mode(Inventory.SURVIVAL)
	inv.wear_bag({"objet": "sac_filet", "lien": 1, "rangees": 10, "bretelle": 0, "poids": 90.0})
	inv.wear_bag({"objet": "sac_filet", "lien": 0, "rangees": 8, "bretelle": 1, "poids": 90.0})
	return inv

func _run() -> void:
	check(Controls.ACTIONS.choose_bar_container.default.key == KEY_S and Controls.ACTIONS.choose_bar_container.default.second.key == KEY_H, "S + H: the 2nd bag in the bottom bar")
	var inv := bags()
	inv.put("bar", Inventory.POCKETS[0], {"objet": "noisette", "pile": [{"diametre": 0.02}]})
	inv.put("sac", 0, {"objet": "pomme", "pile": [{"taille": 2, "couleur": 1}]})
	check(inv.swap_bag2_bar() and inv.bag2_in_bar() and inv.item("bar", Inventory.POCKETS[0]).get("objet") == "pomme" and inv.item("sac", 0).get("objet") == "noisette", "S + H: the 2nd bag goes to cases 3 to 6, the pockets to its row")
	check(inv.bar_kind(Inventory.POCKETS[0]) == "sac" and inv.is_pocket("sac", 0) and inv.bag_of("bar", Inventory.POCKETS[0]) == 1 and inv.pockets_weight() > 0.0, "the rules follow: cases 3 to 6 are the bag's, its row the pockets'")
	check(inv.fit_count("bar", Inventory.POCKETS[1], {"objet": "fibre_lin", "pile": [{}]}) == 0 and inv.last_refusal == "mailles" and inv.fit_count("sac", 1, {"objet": "fibre_lin", "pile": [{}]}) == 1, "fibres: refused by the bag (now in the bar), taken by the pockets (now in its row)")
	check(inv.carried_places().size() == 2 + 4 + 4 + 4 and inv.carried_places().slice(2, 6) == [["sac", 0], ["sac", 1], ["sac", 2], ["sac", 3]], "what one carries: hands, pockets (wherever they are), then the bags")
	var saved := Inventory.new()
	saved.from_dict(inv.to_dict())
	saved.set_mode(Inventory.SURVIVAL)
	check(saved.bag2_in_bar() and saved.item("bar", Inventory.POCKETS[0]).get("objet") == "pomme", "kept when the world is saved")
	check(inv.swap_bag2_bar() and not inv.bag2_in_bar() and inv.item("bar", Inventory.POCKETS[0]).get("objet") == "noisette", "S + H again: the pockets come back")
	inv.swap_bag2_bar()
	inv.remove("bar", Inventory.POCKETS[0], true)
	var taken: Dictionary = inv.take_off_bag(1)
	check(Inventory.is_bag(taken) and not inv.bag2_in_bar() and inv.item("bar", Inventory.POCKETS[0]).get("objet") == "noisette", "taking off the 2nd bag: the pockets come back to the bar first")
	# La case choisie pour les objets récupérés : la vraie raison.
	var target := bags()
	target.set_destination("bar", Inventory.BAG[0])
	target.put("bar", target.selected(), {"objet": "pomme", "pile": [{}]})
	target.add_to_selected({"objet": "fibre_lin", "pile": [{}, {}]})
	check(target.destination_missed and target.destination_refusal_text().contains("mailles"), "a bag case chosen for fibres: « %s »" % target.destination_refusal_text())
	# Fabrication.
	var hazel := {"objet": "branche", "essence": 1, "epaisseur": 3.3, "fin": 0.9, "longueur": 0.396, "poids": 105.0}
	check(is_equal_approx(Rules.mean_thickness(hazel), 2.1) and Rules.fits_more("arc", hazel), "a hazel branch of 3,3 to 0,9 cm, 40 cm shown: good for the fire bow (2,1 cm on average)")
	var long_stick := {"objet": "branche", "essence": 1, "epaisseur": 2.5, "fin": 1.0, "longueur": 1.6, "poids": 300.0}
	check(Rules.wood_refusal("arc", long_stick).contains("trop longue") and Rules.wood_refusal("arc", hazel) == "", "a refused branch says why (%s)" % Rules.wood_refusal("arc", long_stick))
	print("RESULT: %d bar and bags checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
