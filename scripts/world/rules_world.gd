extends RefCounted
# 0.1.2.4 (#199) : panneau de commandes : ce qui se règle dans « Attributs du monde » (rules.gd dit comment ajouter une ligne).
const Rules = preload("res://scripts/world/rules.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Health = preload("res://scripts/player/health.gd")
const Fibers = preload("res://scripts/items/fibers.gd")

static func pages() -> Dictionary:
	var list := {
		"temps/journees": {"name": "Journées", "image": "reglage_jour_nuit", "rows": [_day_length(), Rules.switch("temps/figee", "Figer l'heure", "reglage_jour_nuit")]},
		"regles": {"name": "Règles du monde", "image": "reglage_modes"},
		"regles/dangers": {"name": "Dangers", "image": "reglage_survie"},
	}
	var dangers := _dangers()
	for danger: String in dangers:
		list["regles/dangers/" + danger] = dangers[danger]
	return list

const NOTE := "Ces réglages comptent en Survie. 0 : aucun dégât. La difficulté du monde s'ajoute (→)."

# Un sous-dossier par danger (demande de l'utilisateur) : son facteur, puis les points de vie perdus à chaque coup. L'origine est lue
# dans le jeu. Le facteur : world_survival.gd (hurt, ruled_damage) ; les points : là où le coup part ; « invincible » : world_base.gd.
static func _dangers() -> Dictionary:
	var survival: GDScript = load("res://scripts/world/world_survival.gd")
	var trees: GDScript = load("res://scripts/world/world_trees.gd")
	var species: Dictionary = load("res://scripts/animals/animal_species.gd").SPECIES
	var animals := [_share("animaux", "Tous les animaux", "reglage_animaux")]
	var gentle := []
	for id: String in species:
		var info: Dictionary = species[id]
		if info.has("bite"):
			var least := int(info.bite[0]) if info.bite is Array else int(info.bite)
			var most := int(info.bite[1]) if info.bite is Array else least
			var row := Rules.hit("points/" + id, info.name, info.portrait, most, "degats/animaux")
			if least < most:
				row.origin_text = "%d à %d pts" % [least, most]
			animals.append(row)
		else:
			# Les célestes n'attaquent jamais : 0, et rien à régler.
			var row := Rules.hit("points/" + id, info.name, info.portrait, 0, "degats/animaux")
			row.high = 0.0
			row.origin_text = "0, n'attaque jamais"
			gentle.append(row)
	return {
		"invincible": {"name": "Invincible", "image": "reglage_survie", "note": NOTE, "rows": [Rules.switch("pouvoirs/invincible", "Invincible", "reglage_survie")]},
		"chute": {"name": "Chute", "image": "reglage_saut", "note": NOTE, "rows": [_share("chute", "Toutes les chutes", "reglage_saut"),
			Rules.number("points/chute_hauteur", "Hauteur sans danger", "reglage_saut", Health.FALL_SAFE, 0.0, 100.0, 0.1, "m"),
			Rules.hit("points/chute_metre", "Par mètre de plus", "reglage_saut", int(Health.FALL_PER_METER), "degats/chute")]},
		"arbre": {"name": "Arbres et branches", "image": "tronc", "note": NOTE, "rows": [_share("arbre", "Arbres et branches qui tombent", "tronc")]},
		"ortie": {"name": "Orties", "image": "plante_ortie", "note": NOTE, "rows": [_share("ortie", "Toutes les orties", "plante_ortie"),
			Rules.hit("points/ortie_marcher", "Marcher dedans, chaque demi-seconde", "plante_ortie", Fibers.NETTLE_WALK, "degats/ortie"),
			Rules.hit("points/ortie_arracher", "Arracher à la main", "plante_ortie", Fibers.NETTLE_PULL, "degats/ortie"),
			Rules.hit("points/ortie_couper", "Couper avec un éclat", "eclat_pierre", Fibers.NETTLE_CUT, "degats/ortie"),
			Rules.hit("points/ortie_tresser", "Tresser, chaque seconde", "tresser", Fibers.NETTLE_BRAID, "degats/ortie")]},
		"feu": {"name": "Feu et torches", "image": "feu", "note": NOTE, "rows": [_share("feu", "Tous les feux", "feu"),
			Rules.hit("points/feu_camp", "Feu de camp, chaque seconde", "feu", survival.FIRE_BURN, "degats/feu"),
			Rules.hit("points/torche", "Torche posée, chaque seconde", "torche_allumee", survival.TORCH_BURN, "degats/feu")]},
		"mains": {"name": "Gros bois à mains nues", "image": "main", "note": NOTE, "rows": [_share("mains", "Tout le gros bois", "main"),
			Rules.hit("points/mains", "Le plus gros bois", "tronc", trees.HAND_PAIN_MAX, "degats/mains")]},
		"animaux": {"name": "Animaux", "image": "reglage_animaux", "note": NOTE, "rows": animals + gentle},
	}

static func _share(danger: String, name: String, image: String) -> Dictionary:
	return Rules.multiplier("degats/" + danger, name, image, 0.0, 3.0)

# Le réglage du monde de Paramètres → Monde → Jour et nuit, pas une copie (« option » : sa clé dans Catalog.TIME_OPTIONS).
static func _day_length() -> Dictionary:
	var spec: Dictionary = Catalog.TIME_OPTIONS.day_length
	var row := Rules.number("temps/journee", spec.label, "reglage_jour_nuit", float(spec.default), spec.range.x, spec.range.y, 1.0, "min")
	row.option = "day_length"
	return row
