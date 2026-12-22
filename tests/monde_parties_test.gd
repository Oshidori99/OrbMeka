extends SceneTree
# 0.0.9.42 (#392) : le monde découpé en huit parties (scripts/world/), chacune appuyée sur la précédente. Les relais de
# world_base.gd (fonctions appelées par une partie d'avant) sont bien écrits dans une partie suivante : sinon, rien ne se
# passerait, sans erreur. Une fonction n'est écrite qu'une fois (relais à part).
const PARTS := ["world_base", "world_terrain", "world_rocks", "world_trees", "world_items", "world_animals", "world_survival", "world"]
const RELAYS := "# --- Relais"

var checks := 0
var failures := 0

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + message)
	else:
		print("PASS: ", message)

func functions_of(source: String) -> Array:
	var pattern := RegEx.create_from_string("(?m)^(?:static )?func (\\w+)")
	return pattern.search_all(source).map(func(found: RegExMatch) -> String: return found.get_string(1))

func _initialize() -> void:
	var sources := []
	for part: String in PARTS:
		sources.append(FileAccess.get_file_as_string("res://scripts/world/%s.gd" % part).replace("\r\n", "\n"))
	var chained := true
	for index in range(1, PARTS.size()):
		chained = chained and sources[index].begins_with("extends \"res://scripts/world/%s.gd\"" % PARTS[index - 1])
	check(chained and sources[0].begins_with("extends Node3D"), "eight parts, each one built on the previous one")
	var cut: int = sources[0].find(RELAYS)
	var relays := functions_of(sources[0].substr(cut))
	var written := {}
	var twice := []
	var last_part := {}
	for index in range(PARTS.size()):
		for name: String in functions_of(sources[index] if index > 0 else sources[0].substr(0, cut)):
			if written.has(name):
				twice.append(name)
			written[name] = true
			last_part[name] = index
	check(cut > 0 and relays.size() > 10 and twice.is_empty(), "%d functions, each written once (twice: %s)" % [written.size(), str(twice)])
	var missing := relays.filter(func(name: String) -> bool: return int(last_part.get(name, 0)) == 0)
	check(missing.is_empty(), "%d relays, all written in a later part (missing: %s)" % [relays.size(), str(missing)])
	# Les relais sont bien remplacés : la version du monde n'est jamais celle de la base.
	var world: GDScript = load("res://scripts/world/world.gd")
	check(world.can_instantiate(), "the whole world script compiles")
	print("RESULT: %d world parts checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
