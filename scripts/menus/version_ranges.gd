extends RefCounted
# Choisir des versions du jeu (OrbMeka Bureau 0.4, #500, demande de l'utilisateur) : plusieurs à la fois, seules ou « de telle version à telle version », autant qu'on veut.
# Seulement les règles, sans rien à l'écran ; écrites pour servir aussi à « Mes mondes », dans le jeu (#538).
# Un choix : {"seules": [versions], "plages": [[une, autre], ...]}. Les deux bouts d'une plage comptent, dans n'importe quel sens. Rien de choisi : tout convient.
# Une version pas connue : à cocher à part, jamais dans une plage.
const UNKNOWN := "?"

static func nothing() -> Dictionary:
	return {"seules": [], "plages": []}

static func chosen(wanted: Dictionary) -> bool:
	return not wanted.seules.is_empty() or not wanted.plages.is_empty()

# « 0.1.10 » après « 0.1.9 », et « 0.1.3 » avant « 0.1.3.1 ».
static func key(version: String) -> String:
	return ".".join(Array(version.split(".")).map(func(part: String) -> String: return part.lpad(6, "0")))

# version : "" si elle n'est pas connue.
static func suits(version: String, wanted: Dictionary) -> bool:
	if not chosen(wanted):
		return true
	if version.is_empty():
		return UNKNOWN in wanted.seules
	if version in wanted.seules:
		return true
	var mine := key(version)
	return wanted.plages.any(func(ends: Array) -> bool:
		var one := key(ends[0])
		var other := key(ends[1])
		return mine >= _first(one, other) and mine <= _last(one, other))

static func _first(one: String, other: String) -> String:
	return one if one < other else other

static func _last(one: String, other: String) -> String:
	return other if one < other else one

# Sans doublon, la plus récente d'abord ; UNKNOWN à la fin s'il en manque une.
static func sorted(versions: Array) -> Array:
	var found := {}
	for version: String in versions:
		found[version] = true
	var unsure := found.erase("") or found.has(UNKNOWN)
	found.erase(UNKNOWN)
	var result := found.keys()
	result.sort_custom(func(one: String, two: String) -> bool: return key(one) > key(two))
	return result + ([UNKNOWN] if unsure else [])

static func text(version: String) -> String:
	return "Inconnue" if version == UNKNOWN else version
