extends RefCounted
# 0.1.2.4 (#199, #274) : panneau de commandes : ce qui se règle dans « Réglages du joueur » (rules.gd dit comment ajouter une ligne).
const Rules = preload("res://scripts/world/rules.gd")

static func pages() -> Dictionary:
	var terrain: GDScript = load("res://scripts/world/world_terrain.gd")
	var dig := [Rules.multiplier("creuser/tout", "Tous les temps pour creuser", "creuser")]
	for kind: int in terrain.DIG_SECONDS:
		var rule: Array = terrain.DIG_RULES[kind]
		dig.append(Rules.seconds("creuser/" + rule[0], rule[1], rule[2], terrain.DIG_SECONDS[kind], 120.0))
	dig.append(Rules.seconds("creuser/caillou", "Caillou", "caillou", terrain.PEBBLE_HAND_SECONDS))
	dig.append(Rules.seconds("creuser/poignee", "Prendre une poignée", "recuperer_materiaux", terrain.GATHER_SECONDS))
	var trees: GDScript = load("res://scripts/world/world_trees.gd")
	var wood := [Rules.multiplier("bois/tout", "Tous les temps pour le bois", "tronc")]
	for work in [["couper", trees.CHOP_SECONDS, 30.0], ["rejet", trees.SHOOT_SECONDS, 20.0], ["ecorce_pin", trees.PINE_BARK_SECONDS, 30.0]]:
		var rule: Array = trees.WOOD_RULES[work[0]]
		wood.append(Rules.seconds(rule[0], rule[1], rule[2], work[1], work[2]))
	var crafting: GDScript = load("res://scripts/items/crafting_rules.gd")
	var craft := [Rules.multiplier("fabriquer/tout", "Tous les temps pour fabriquer", "assembler")]
	for work: String in crafting.TIME_RULES:
		var rule: Array = crafting.TIME_RULES[work]
		craft.append(Rules.seconds("fabriquer/" + work, rule[0], rule[1], rule[2], rule[3]))
	return {
		# Au dossier lui-même : en premier dans « Tout voir » (la petite flèche, demande de l'utilisateur).
		"": {"name": "Tous les temps", "image": "reglage_generaux", "rows": [Rules.multiplier(Rules.ALL_TIMES, "Tous les temps", "reglage_generaux")]},
		"creuser": {"name": "Creuser", "image": "creuser", "rows": dig, "note": "Ces temps comptent en Survie. En Créatif, on creuse au rythme du clic."},
		"bois": {"name": "Bois", "image": "hache_pierre", "rows": wood, "note": "Ces temps comptent en Survie : couper est à mains nues, une hache va plus vite. En Créatif, le bois se casse presque tout de suite."},
		"fabriquer": {"name": "Fabriquer", "image": "assembler", "rows": craft},
	}
