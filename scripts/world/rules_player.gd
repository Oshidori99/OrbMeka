extends RefCounted
# 0.1.2.4 (#199, #274) : panneau de commandes : ce qui se règle dans « Réglages du joueur » (rules.gd dit comment ajouter une ligne).
# 0.1.2.5 (#435, demande de l'utilisateur) : pour chaque travail, « À la main », puis un dossier par outil qui sait le faire. Rien n'est
# recopié : les outils viennent de Inventory.TOOL_SPEEDS, les éclats de Inventory.BLADE_KINDS, les travaux des tables du jeu ; un de plus
# s'ajoute tout seul (tests/regles_joueur_test.gd).
const Rules = preload("res://scripts/world/rules.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const Fibers = preload("res://scripts/items/fibers.gd")
const Fire = preload("res://scripts/items/fire.gd")
const Health = preload("res://scripts/player/health.gd")
const ReturnOrb = preload("res://scripts/items/return_orb.gd")
const HAND := "À la main"
const BLADES := {"name": "Éclats", "image": "eclat_silex"}
const TOOL_NOTE := "Ces temps comptent en Survie. Un outil suit le temps à la main tant qu'il n'est pas réglé lui-même ; un bon outil va encore un peu plus vite."
const BLADE_NOTE := "Ces temps comptent en Survie. Un éclat suit le temps à la main tant qu'il n'est pas réglé lui-même."

static func pages() -> Dictionary:
	var list := {
		# Au dossier lui-même : en premier dans « Tout voir » (la petite flèche, demande de l'utilisateur).
		"": {"name": "Tous les temps", "image": "reglage_generaux", "rows": [Rules.multiplier(Rules.ALL_TIMES, "Tous les temps", "reglage_generaux")]},
	}
	list.merge(_dig(Inventory.TOOL_SPEEDS))
	list.merge(_wood(Inventory.TOOL_SPEEDS))
	list.merge(_harvest())
	list.merge(_craft())
	list.merge(_eat())
	list.merge(_fire())
	list.merge(_wear(Inventory.TOOL_SPEEDS, Inventory.HELPER_USES))
	return list

static func _dig(tools: Dictionary) -> Dictionary:
	var terrain: GDScript = load("res://scripts/world/world_terrain.gd")
	var stones: Array = terrain.SmoothTerrain.ROCKS
	var works := []
	for kind: int in terrain.DIG_SECONDS:
		works.append(terrain.DIG_RULES[kind] + [terrain.DIG_SECONDS[kind], "pierre" if kind in stones else "terre"])
	works.append(["caillou", "Caillou", "caillou", terrain.PEBBLE_HAND_SECONDS, "pierre"])
	var hand := [Rules.multiplier("creuser/tout", "Tous les temps pour creuser, outils compris", "creuser")]
	for work: Array in works:
		hand.append(Rules.seconds("creuser/" + work[0], work[1], work[2], work[3], 120.0))
	hand.append(Rules.seconds("creuser/poignee", "Prendre une poignée", "recuperer_materiaux", terrain.GATHER_SECONDS))
	var list := {
		"creuser": {"name": "Creuser", "image": "creuser"},
		"creuser/main": {"name": HAND, "image": "main", "rows": hand, "note": "Ces temps comptent en Survie. En Créatif, on creuse au rythme du clic."},
	}
	for tool: String in tools:
		var rows := []
		for work: Array in works:
			if float(tools[tool].get(work[4], 1.0)) > 1.0:
				rows.append(Rules.tool_seconds(terrain.dig_tool_key(tool, work[0]), work[1], work[2], work[3] / float(tools[tool][work[4]]), "creuser/" + work[0], work[3], 120.0))
		if not rows.is_empty():
			list["creuser/" + tool] = _tool_page(tool, rows)
	return list

static func _wood(tools: Dictionary) -> Dictionary:
	var trees: GDScript = load("res://scripts/world/world_trees.gd")
	var chop: Array = trees.WOOD_RULES.couper
	var shoot: Array = trees.WOOD_RULES.rejet
	var bark: Array = trees.WOOD_RULES.ecorce_pin
	var list := {
		"bois": {"name": "Bois", "image": "tronc"},
		"bois/main": {"name": HAND, "image": "main", "note": "Ces temps comptent en Survie. En Créatif, le bois se casse presque tout de suite.", "rows": [
			Rules.multiplier("bois/tout", "Tous les temps pour le bois, outils compris", "tronc"),
			Rules.seconds(chop[0], chop[1], "tronc", trees.CHOP_SECONDS, 30.0), Rules.seconds(shoot[0], shoot[1], shoot[2], trees.SHOOT_SECONDS, 20.0)]},
	}
	for tool: String in tools:
		var speed := float(tools[tool].get("bois", 1.0))
		if speed <= 1.0:
			continue
		var rows := [Rules.tool_seconds(trees.chop_tool_key(tool), chop[1], "tronc", trees.CHOP_SECONDS / speed, chop[0], trees.CHOP_SECONDS, 30.0)]
		var key: String = trees.bark_key(tool)
		rows.append(Rules.seconds(key, bark[1], bark[2], trees.PINE_BARK_SECONDS, 30.0) if key == bark[0] else Rules.tool_seconds(key, bark[1], bark[2], trees.PINE_BARK_SECONDS, bark[0], trees.PINE_BARK_SECONDS, 30.0))
		list["bois/" + tool] = _tool_page(tool, rows)
	var blades := []
	# Le plus long : ce que donne la hache à son plus long (sinon la page montrerait moins que le vrai temps).
	for kind: String in Inventory.BLADE_KINDS:
		blades.append(Rules.tool_seconds(trees.bark_key(kind), "%s : %s" % [Inventory.BLADE_KINDS[kind][0], bark[1].to_lower()], Inventory.BLADE_KINDS[kind][1], trees.PINE_BARK_BLADES[kind], bark[0], trees.PINE_BARK_SECONDS, 30.0 * trees.PINE_BARK_BLADES[kind] / trees.PINE_BARK_SECONDS))
	list["bois/eclats"] = BLADES.merged({"rows": blades, "note": "Ces temps comptent en Survie. Ils suivent celui de la hache tant qu'ils ne sont pas réglés eux-mêmes."})
	return list

static func _harvest() -> Dictionary:
	var hand := [Rules.multiplier("recolter/tout", "Tous les temps pour récolter, éclats compris", "arracher")]
	var blades := []
	for work: String in Fibers.HARVEST_RULES:
		var rule: Array = Fibers.HARVEST_RULES[work]
		hand.append(Rules.seconds(rule[0], rule[1], rule[2], rule[3], rule[4]))
		for kind: String in rule[5]:
			blades.append(Rules.tool_seconds("recolter/%s/%s" % [kind, work], "%s : %s" % [Inventory.BLADE_KINDS[kind][0], rule[1].to_lower()], Inventory.BLADE_KINDS[kind][1], rule[5][kind], rule[0], rule[3], rule[4]))
	return {
		"recolter": {"name": "Récolter", "image": "fibre_lin"},
		"recolter/main": {"name": HAND, "image": "main", "rows": hand, "note": "Ces temps comptent en Survie. En Créatif, tout se récolte presque tout de suite."},
		"recolter/eclats": BLADES.merged({"rows": blades, "note": BLADE_NOTE}),
	}

static func _craft() -> Dictionary:
	var crafting: GDScript = load("res://scripts/items/crafting_rules.gd")
	var rows := [Rules.multiplier("fabriquer/tout", "Tous les temps pour fabriquer", "assembler")]
	for work: String in crafting.TIME_RULES:
		var rule: Array = crafting.TIME_RULES[work]
		if rule.size() > 4:
			rows.append(Rules.tool_seconds("fabriquer/" + work, rule[0], rule[1], rule[2], "fabriquer/" + rule[4], crafting.TIME_RULES[rule[4]][2], rule[3]))
		else:
			rows.append(Rules.seconds("fabriquer/" + work, rule[0], rule[1], rule[2], rule[3]))
	return {"fabriquer": {"name": "Fabriquer", "image": "assembler", "rows": rows}}

static func _eat() -> Dictionary:
	var rows := [Rules.multiplier("manger/tout", "Tous les temps pour manger", "manger")]
	for food: String in Health.EAT_SECONDS:
		rows.append(Rules.seconds("manger/" + food, Inventory.ITEMS[food].nom, food, Health.EAT_SECONDS[food], 30.0))
	rows.append(Rules.seconds("manger/orbe", "Utiliser une orbe de retour", ReturnOrb.ID, ReturnOrb.USE_SECONDS, 30.0))
	return {"manger": {"name": "Manger", "image": "manger", "rows": rows}}

static func _fire() -> Dictionary:
	var rows := [Rules.multiplier("feu/tout", "Tous les gestes du feu", "feu")]
	for use: String in Fire.FIRE_RULES:
		var rule: Array = Fire.FIRE_RULES[use]
		rows.append(Rules.seconds(rule[0], rule[1], rule[2], rule[3], 60.0))
	var burn := []
	for thing: String in Fire.BURN_RULES:
		var rule: Array = Fire.BURN_RULES[thing]
		burn.append(Rules.number(rule[0], rule[1], rule[2], rule[3], 0.5, 240.0, 0.5, "min"))
	return {
		"feu": {"name": "Feu et torches", "image": "feu"},
		"feu/gestes": {"name": "Gestes", "image": "archet", "rows": rows, "note": "En Créatif, un feu et une torche s'allument tout de suite."},
		"feu/durees": {"name": "Durée de la flamme", "image": "torche_allumee", "rows": burn, "note": "En minutes réelles. Compte pour les torches qu'on allume et les feux qu'on fabrique ensuite. Un feu neuf ne dépasse jamais « au plus »."},
	}

static func _wear(tools: Dictionary, helpers: Dictionary) -> Dictionary:
	var rows := [_worn("usure/tout", "Toute l'usure", "assembler")]
	var seen := {}
	for id: String in tools.keys() + helpers.keys() + [Inventory.BAG_ID]:
		var key := Inventory.wear_key(id)
		if seen.has(key):
			continue
		seen[key] = true
		var kind := Inventory.blade_kind(id)
		var name: String = Inventory.ITEMS.get(id, {}).get("nom", id)
		if not kind.is_empty():
			name = {"silex": "Éclats de silex"}.get(kind, Inventory.BLADE_KINDS[kind][0])
		elif id == Inventory.BAG_ID:
			name = "Sacs"
		rows.append(_worn(key, name, id))
	return {"usure": {"name": "Usure", "image": "relier", "rows": rows, "note": "Compte en Survie. À 0 %, rien ne s'use, et la barre d'usure disparaît."}}

static func _worn(key: String, name: String, image: String) -> Dictionary:
	return Rules.multiplier(key, name, image, 0.0, 10.0)

static func _tool_page(tool: String, rows: Array) -> Dictionary:
	return {"name": Inventory.ITEMS.get(tool, {}).get("nom", tool), "image": tool, "rows": rows, "note": TOOL_NOTE}
