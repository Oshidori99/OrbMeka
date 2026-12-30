extends SceneTree
# 0.1.2.6 (#370) : les règles du pinceau (scripts/player/brush.gd) : le mode Auto, les cases Oui / Non (toutes leurs
# combinaisons), la limite d'un geste, les favoris et la sauvegarde.
const Brush = preload("res://scripts/player/brush.gd")
const Shapes = preload("res://scripts/terrain/gesture_shapes.gd")
const FOLDER := "res://.godot/essais/pinceau-test"
const TARGETS := ["objet", "caillou", "rocher", "plante", "liane", "pin", "bois", "herbe", "pierre", "terre"]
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

func modes(brush: Brush, held: Dictionary) -> Array:
	return TARGETS.map(func(target: String) -> int: return brush.resolve(target, held).mode)

func set_cases(brush: Brush, on: Array) -> void:
	brush.current.auto = false
	for action: String in Brush.ACTIONS:
		brush.current.cases[action] = action in on

func _run() -> void:
	_auto()
	_cases()
	_sizes()
	_rest()
	_place()
	_brushes()
	_folders()
	_files()
	print("RESULT: %d brush rules checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func _auto() -> void:
	var brush := Brush.new()
	check(brush.is_auto() and brush.shape() == Shapes.CUBE and brush.volume() == 1, "a new player has Auto, a cube of one sub-cell")
	var hand := {"survie": true}
	check(modes(brush, hand) == [Brush.TAKE, Brush.DIG, Brush.DIG, Brush.TAKE, Brush.DIG, Brush.DIG, Brush.DIG, Brush.DIG, Brush.DIG, Brush.DIG], "Auto, bare hands: %s" % str(modes(brush, hand)))
	check(brush.resolve("caillou", hand).court and brush.resolve("objet", hand).court, "Auto, bare hands: a short click picks up a pebble or an item")
	check(brush.resolve("plante", hand).entier, "Auto, bare hands: the whole plant")
	check(brush.resolve("terre", hand).frappe, "Auto: an aimed animal takes the blow")
	var blade := {"lame": true, "survie": true}
	check(modes(brush, blade) == [Brush.TAKE, Brush.DIG, Brush.DIG, Brush.TAKE, Brush.TAKE, Brush.MATTER, Brush.DIG, Brush.TAKE, Brush.DIG, Brush.DIG], "Auto, a blade in hand: %s" % str(modes(brush, blade)))
	check(not brush.resolve("plante", blade).entier, "Auto, a blade in hand: the fibres of a plant")
	var pick := {"pioche": true, "survie": true}
	check(not brush.resolve("caillou", pick).court and brush.resolve("rocher", pick).matiere, "Auto, a pick in hand: a pebble is broken, stone gives its pieces")
	check(not brush.resolve("caillou", {"survie": false}).court, "Creative: a pebble breaks at once, as before")

func _cases() -> void:
	var brush := Brush.new()
	brush.toggle("creuser")
	check(not brush.is_auto() and not brush.has("creuser") and brush.has("materiaux"), "a case switched in Auto makes a brush of one's own, the rest stays on Yes")
	brush.toggle("casser")
	check(not brush.has("materiaux") and not brush.has("transformations") and not brush.has("originaux") and brush.has("objets"), "without digging nor breaking, nothing that depends on them stays on")
	brush.toggle("materiaux")
	check(brush.has("materiaux") and brush.has("creuser") and not brush.has("casser"), "Materials switches Dig on")
	brush.toggle("originaux")
	check(brush.has("casser"), "Originals switches Break on")
	# Toutes les suites de clics possibles : 128 combinaisons au plus, toutes valables.
	var seen := {}
	var waiting := [Brush.fresh().cases]
	while not waiting.is_empty():
		var cases: Dictionary = waiting.pop_back()
		var key := str(cases)
		if seen.has(key):
			continue
		seen[key] = cases
		for action: String in Brush.ACTIONS:
			brush.current.auto = false
			brush.current.cases = cases.duplicate()
			brush.toggle(action)
			waiting.append(brush.current.cases.duplicate())
	var wrong := 0
	var strange := 0
	for cases: Dictionary in seen.values():
		for other: String in Brush.NEEDS:
			if cases[other] and not Brush.NEEDS[other].any(func(need: String) -> bool: return cases[need]):
				wrong += 1
		brush.current.auto = false
		brush.current.cases = cases
		for held in [{"survie": true}, {"lame": true, "survie": true}, {"pioche": true, "survie": true}, {"survie": false}]:
			for target: String in TARGETS:
				var made := brush.resolve(target, held)
				if made.mode in [Brush.DIG, Brush.MATTER] and target in ["terre", "pierre"] and not cases.creuser:
					strange += 1
				if made.mode == Brush.DIG and target in ["rocher", "bois", "liane"] and not cases.casser:
					strange += 1
				if made.court and not cases.objets:
					strange += 1
	check(seen.size() > 40 and wrong == 0, "every mix the cases can reach holds together (%d mixes, %d wrong)" % [seen.size(), wrong])
	check(strange == 0, "no brush does what its cases refuse (%d)" % strange)
	var hand := {"survie": true}
	set_cases(brush, [])
	check(modes(brush, hand).all(func(mode: int) -> bool: return mode == Brush.STRIKE) and not brush.resolve("terre", hand).frappe, "everything on No: nothing happens")
	set_cases(brush, ["casser", "transformations", "originaux"])
	check(brush.resolve("plante", {"lame": true, "survie": true}).entier, "the original passes before the transformation")
	set_cases(brush, ["casser", "transformations"])
	check(not brush.resolve("plante", hand).entier and brush.resolve("liane", hand).mode == Brush.TAKE, "transformations alone: the fibres, a piece of vine")
	var axe := {"hache": true, "survie": true}
	check(brush.resolve("pin", axe).mode == Brush.MATTER and Brush.new().resolve("pin", axe).mode == Brush.DIG, "an axe cuts a pine in Auto, and takes its bark with Transformations alone")
	set_cases(brush, ["casser", "transformations", "originaux"])
	check(brush.resolve("pin", axe).mode == Brush.DIG, "an axe cuts the pine first when Originals is on")
	set_cases(brush, ["casser", "originaux"])
	brush.set_keep(false)
	check(brush.resolve("plante", hand).mode == Brush.PULL and not brush.resolve("plante", hand).garder, "Throw away: the plant stays on the ground")
	set_cases(brush, ["creuser"])
	check(brush.resolve("plante", hand).mode == Brush.DIG and brush.resolve("herbe", hand).mode == Brush.DIG, "a brush that only digs digs behind plants and grass")
	set_cases(brush, ["creuser", "materiaux"])
	brush.set_keep(true)
	check(brush.resolve("terre", hand).mode == Brush.MATTER, "digging with Materials: handfuls")
	brush.set_at_feet(true)
	check(brush.resolve("terre", hand).mode == Brush.DIG and brush.resolve("terre", hand).garder, "a passage digs, and keeps its earth itself")

func _sizes() -> void:
	check([Brush.limit(true, ""), Brush.limit(true, "eclat_silex"), Brush.limit(true, "pioche_pierre"), Brush.limit(true, "hache_pierre"), Brush.limit(false, "")] == [2, 2, 8, 8, 2048], "limits: 2 by hand, 8 with a basic tool, 2048 in Creative")
	var brush := Brush.new()
	brush.set_size("largeur", 3)
	brush.set_size("hauteur", 3)
	check(brush.form() == Brush.BOX and brush.size() == Vector3i(3, 3, 1), "a box: three sizes, each on its own")
	check(brush.gesture_size(8).x * brush.gesture_size(8).y * brush.gesture_size(8).z <= 8 and brush.fits(8), "Auto: the gesture is reduced to the limit (%s)" % str(brush.gesture_size(8)))
	brush.toggle("frapper")
	check(not brush.fits(8) and brush.fits(9) and brush.gesture_size(8) == Vector3i(3, 3, 1), "a brush of one's own: too large, never reduced")
	brush.set_shape(Shapes.STAIRS_UP)
	check(brush.size() == Vector3i(2, 5, 2) and brush.fits(2), "one step is always possible, in several gestures")
	brush.set_size("marches", 2)
	check(brush.size().z == 4 and not brush.fits(8) and brush.fits(40), "two steps: 40 sub-cells")
	brush.step_size(1, 128)
	check(brush.sizes().marches == 3, "B + wheel on stairs: one step more")
	check(brush.sizes().hauteur == 5, "high enough for the player at first")
	brush.set_size("hauteur", 0)
	check(brush.sizes().hauteur == 1 and brush.size().y == 1 and brush.fits(12) and not brush.fits(11), "as low as 1 if one wants (0.1.3.11)")
	brush.set_size("hauteur", 5)
	check(brush.step() == Vector2i(1, 2), "a step of 50 cm by 1 m at first")
	brush.set_size("marche_longueur", 3)
	brush.set_size("marche_hauteur", 9)
	check(brush.step() == Vector2i(4, 3) and brush.size() == Vector3i(2, 5, 9) and brush.volume() == 90, "its height and its length: 1 to 4 (%s, %s)" % [brush.step(), brush.size()])
	brush.set_size("marche_hauteur", 0)
	brush.set_size("marche_longueur", -1)
	check(brush.step() == Vector2i(1, 1), "never under 1")
	brush.set_shape(Shapes.CUBE)
	brush.set_size("cote", 3)
	check(brush.size() == Vector3i(3, 3, 3) and not brush.fits(8) and brush.fits(27), "a cube: one size for its three sides")
	brush.step_size(1, 8)
	check(brush.size() == Vector3i(2, 2, 2), "B + wheel on a cube: its side, within the limit")
	for step in 12:
		brush.step_size(1, Brush.CREATIVE_LIMIT)
	check(brush.size() == Vector3i(12, 12, 12), "a cube of 1728 at most in Creative")
	brush.set_auto()
	brush.set_shape(Shapes.CUBE)
	brush.set_size("cote", 12)
	check(brush.gesture_size(8) == Vector3i(2, 2, 2) and brush.gesture_size(2) == Vector3i.ONE, "Auto: a reduced cube is still a cube")
	brush.toggle("frapper")
	brush.set_shape(Brush.BOX)
	brush.set_box(Vector3i.ONE)
	var reached := []
	for step in 8:
		brush.step_size(1, 8)
		reached.append(brush.volume())
	check(reached == [2, 4, 8, 8, 8, 8, 8, 8], "B + wheel: 1, 2, 4, 8, no further with a basic tool (%s)" % str(reached))
	brush.step_size(-1, 2)
	check(brush.volume() == 1, "B + wheel, back to bare hands: within its limit")
	check(brush.takes_all(false) and not brush.takes_all(true), "a box takes the aimed matter in Survival, everything in Creative")
	brush.set_at_feet(true)
	check(brush.takes_all(true), "a passage takes everything")
	brush.set_at_feet(false)
	brush.set_takes_all(true)
	check(brush.takes_all(true), "everything, if chosen")

func _rest() -> void:
	var brush := Brush.new()
	brush.set_box(Vector3i(3, 2, 1))
	check(brush.rest("profondeur", 30) == 5, "what is left: 3 x 2 for 30 gives 5")
	brush.set_rest("profondeur", 30)
	check(brush.size() == Vector3i(3, 2, 5) and brush.rest("largeur", 30) == 3 and brush.rest("hauteur", 30) == 2, "then nothing more is left for the others")
	check(brush.rest("largeur", 128) == 12 and brush.rest("profondeur", 2) == 1, "each size, whatever the limit; never under 1")
	brush.set_box(Vector3i.ONE)
	check(brush.rest("hauteur", 128) == 16, "never beyond the largest size")
	brush.set_shape(Shapes.CUBE)
	check([brush.rest("cote", 2), brush.rest("cote", 8), brush.rest("cote", 30), brush.rest("cote", 128), brush.rest("cote", 256)] == [1, 2, 3, 5, 6], "a cube: its largest side")
	brush.set_shape(Shapes.STAIRS_UP)
	check(brush.rest("marches", 128) == 6 and brush.rest("marches", 8) == 1 and brush.rest("hauteur", 8) == 5, "stairs: what is left never makes them too low")
	brush.set_size("marche_longueur", 4)
	check(brush.rest("marches", 128) == 3 and brush.rest("marche_longueur", 128) == 4 and brush.rest("marche_hauteur", 40) == 4, "with longer steps, fewer of them; digging, their height costs nothing")

func _place() -> void:
	var brush := Brush.new()
	check(brush.shape() == Shapes.CUBE and brush.offset(false) == Vector3i.ZERO and brush.turns() == Vector2i.ZERO and not brush.is_moved(), "a new brush: where one aims, not moved, not turned")
	brush.set_at_feet(true)
	check(not brush.is_auto() and brush.shape() == Shapes.TUNNEL and brush.is_passage() and brush.size() == Vector3i(2, 4, 1), "at the feet: high enough to walk through")
	check(brush.fits(2) and brush.fits(8), "one slice at the feet is always possible, in several gestures")
	brush.step_size(1, 128)
	check(brush.size() == Vector3i(2, 4, 2) and not brush.fits(8) and brush.fits(16), "B + wheel at the feet: longer")
	brush.set_size("largeur", 16)
	brush.set_size("profondeur", 1)
	check(not brush.fits(8), "a slice too big for a passage is refused")
	brush.set_shape(Shapes.STAIRS_UP)
	check(brush.shape() == Shapes.STAIRS_UP and not brush.is_moved() and not brush.at_feet(), "stairs have a place of their own")
	brush.set_offset("hauteur", 9, true)
	brush.turn(1, 1)
	check(brush.offset(false) == Vector3i(0, 4, 0) and brush.turns() == Vector2i(1, 0) and brush.is_moved(), "moved, and turned flat only")
	check(brush.set_direction(Vector3i.FORWARD, Vector3i.LEFT, Vector3i.FORWARD) and brush.turns() == Vector2i(3, 0) and not brush.set_direction(Vector3i.FORWARD, Vector3i.UP, Vector3i.FORWARD), "a way shown with the mouse: flat ones only")
	check(brush.starts_at_feet(), "stairs start at the feet at first")
	brush.reset_place()
	brush.set_at_feet(false)
	check(not brush.starts_at_feet() and not brush.at_feet() and brush.is_moved() and brush.current.pieds, "stairs, not at the feet: from what one aims at; the box keeps its own")
	var free := Brush.read(JSON.parse_string(JSON.stringify(Brush._written(brush.current))))
	check(not free.escaliers.pieds and free.pieds, "kept in the file")
	brush.set_stairs({"largeur": 2, "marches": 30, "marche": Vector2i(1, 2), "sens": Vector3i.FORWARD}, Vector3i.FORWARD)
	check(not brush.starts_at_feet() and brush.sizes().marches == 30, "shown with the mouse: still not at the feet, 30 steps")
	brush.set_size("marches", 1)
	brush.set_at_feet(true)
	check(not brush.is_moved() and not JSON.stringify(Brush._written(brush.current)).contains('"escaliers"'), "at the feet again: the file as before")
	brush.set_offset("cote", 1, false)
	brush.set_shape(Brush.BOX)
	check(brush.at_feet() and brush.offset(false) == Vector3i.ZERO and brush.turns() == Vector2i.ZERO, "the box keeps its own place")
	brush.set_shape(Shapes.STAIRS_UP)
	brush.reset_place()
	check(not brush.is_moved() and brush.current.pieds, "put back: the stairs only")
	brush.set_shape(Brush.BOX)
	brush.set_offset("hauteur", -3, false)
	brush.turn(1, 0)
	check(brush.offset(false) == Vector3i(0, -6, 0) and brush.offset(true) == Vector3i(0, -4, 0) and brush.is_moved(), "moved by blocks of 1 m: 2 at most in Survival")
	brush.set_offset("cote", 99, false)
	brush.set_offset("avant", 99, true)
	check(brush.offset(false) == Vector3i(100, -6, 4), "50 at most in Creative (%s)" % str(brush.offset(false)))
	brush.turn(0, 1)
	check(brush.turns() == Vector2i(1, 0), "at the feet: turned flat only")
	brush.set_at_feet(false)
	brush.turn(1, 1)
	check(brush.turns() == Vector2i(2, 2), "quarter turns, right and up")
	for step in 3:
		brush.turn(-1, 0)
	check(brush.turns() == Vector2i(3, 2), "turning left goes round")
	var ways := [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.UP, Vector3i.DOWN, Vector3i.FORWARD, Vector3i.BACK]
	var lost := 0
	for ahead: Vector3i in [Vector3i.FORWARD, Vector3i.RIGHT]:
		for into: Vector3i in [ahead, Vector3i.DOWN, Vector3i.UP]:
			for to: Vector3i in ways:
				if brush.set_direction(into, to, ahead):
					lost += 0 if Shapes.turned(into, ahead, brush.turns()) == to else 1
				elif into == ahead:
					lost += 1
			brush.set_direction(into, into, ahead)
			lost += 0 if brush.turns() == Vector2i.ZERO else 1
	check(lost == 0, "shown with the mouse: the shape goes that way, with as few turns as possible (%d wrong)" % lost)
	brush.set_at_feet(true)
	check(not brush.set_direction(Vector3i.FORWARD, Vector3i.UP, Vector3i.FORWARD) and brush.set_direction(Vector3i.FORWARD, Vector3i.LEFT, Vector3i.FORWARD), "at the feet: flat ways only")
	brush.set_at_feet(false)
	brush.set_follows_look(true)
	check(brush.follows_look(), "follows the look, if chosen")
	brush.set_auto()
	check(brush.offset(false) == Vector3i.ZERO and brush.turns() == Vector2i.ZERO and not brush.follows_look() and not brush.at_feet(), "Auto: always the simple gesture")
	brush.reset_place()
	check(not brush.is_moved(), "everything back to zero")
	brush.set_corners(Vector3i(3, 5, 9), Vector3i(1, 2, 9), Vector3i(0, 0, -1), false)
	check(brush.form() == Brush.BOX and not brush.is_auto() and brush.size() == Vector3i(3, 4, 1), "shown with the mouse on a wall: width, height, depth")
	brush.set_corners(Vector3i(3, 5, 9), Vector3i(1, 2, 9), Vector3i(1, 0, 0), true)
	check(brush.size() == Vector3i(1, 3, 4), "on the ground: width, ahead, then down")
	brush.set_at_feet(true)
	brush.set_offset("avant", 3, false)
	brush.turn(1, 0)
	brush.set_corners(Vector3i.ZERO, Vector3i(90, 0, 0), Vector3i(0, 0, 1), true)
	check(not brush.at_feet() and not brush.is_moved(), "shown with the mouse: from the aimed place, neither moved nor turned")
	check(brush.size() == Vector3i(16, 1, 1), "never beyond 8 m")

func _brushes() -> void:
	var brush := Brush.new()
	check(brush.keep_as("   ") == -1, "a brush needs a name")
	for name in ["Un", "Deux", "Trois", "Quatre"]:
		brush.toggle("frapper")
		brush.keep_as(name)
	check(brush.saved.size() == 4 and brush.favorites() == [0, 1, 2] and brush.chosen == 3, "four brushes, three favourites at most")
	check(not brush.set_favorite(3, true) and brush.set_favorite(0, false) and brush.set_favorite(3, true), "a fourth favourite only once another is removed")
	brush.set_auto()
	var turn := []
	for step in 5:
		turn.append(brush.step_favorite(1))
	check(turn == ["Deux", "Trois", "Quatre", "Par défaut", "Auto"], "Alt + wheel: the default one, Auto and the favourites, in a ring (%s)" % str(turn))
	brush.choose(1)
	brush.set_shape(Shapes.CUBE)
	check(brush.is_modified() and brush.saved[1].forme == Brush.BOX, "changing a setting does not touch the kept brush")
	brush.update_chosen()
	check(not brush.is_modified() and brush.saved[1].forme == Shapes.CUBE and brush.saved[1].nom == "Deux", "unless it is saved again")
	brush.remove(0)
	check(brush.chosen == 0 and brush.title() == "Deux", "removing another brush keeps the chosen one")
	brush.rename(0, "Mon tunnel")
	check(brush.title() == "Mon tunnel", "renamed")
	brush.remove(0)
	check(brush.chosen == -1 and brush.form() == Shapes.CUBE and brush.title() == "Sous-cellule" and brush.temp == 0, "removing the chosen brush keeps its settings in use")

	brush.toggle("frapper")
	brush.set_keep(false)
	brush.set_at_feet(true)
	brush.set_offset("avant", 5, false)
	brush.turn(1, 0)
	brush.set_follows_look(true)
	brush.set_auto()
	brush.toggle("objets")
	check(not brush.at_feet() and not brush.is_moved(), "leaving Auto: nor its place")
	check(brush.keeps() and brush.has("frapper") and brush.has("creuser") and not brush.has("objets"), "leaving Auto: everything on Yes but the box clicked, not the boxes of an older brush")

func _folders() -> void:
	var brush := Brush.new()
	check(brush.add_folder("Mine") and brush.add_folder("Jardin") and not brush.add_folder(" mine ") and not brush.add_folder("  "), "folders: a name, never twice the same")
	brush.toggle("frapper")
	brush.keep_as("Puits", "Mine")
	brush.keep_as("Haie", "Jardin")
	brush.keep_as("Autre", "Inconnu")
	check(brush.inside("Mine") == [0] and brush.inside("Jardin") == [1] and brush.inside("") == [2], "each brush in its folder")
	brush.choose(0)
	brush.move_to(0, "Jardin")
	check(brush.inside("Jardin") == [0, 1] and brush.inside("Mine").is_empty() and not brush.is_modified(), "moved to another folder, not modified")
	check(brush.rename_folder("Jardin", "Potager") and not brush.rename_folder("Potager", "Mine") and brush.rename_folder("Potager", "POTAGER"), "renamed, never like another")
	check(brush.inside("POTAGER") == [0, 1] and brush.folders == ["Mine", "POTAGER"], "its brushes follow")
	brush.remove_folder("POTAGER")
	check(brush.folders == ["Mine"] and brush.saved.size() == 3 and brush.inside("") == [0, 1, 2] and not brush.is_modified(), "a removed folder keeps its brushes")
	for number in 20:
		brush.add_folder("Dossier %d" % number)
	check(brush.folders.size() == Brush.FOLDERS_MAX, "twelve folders at most")

func _files() -> void:
	var file := FOLDER.path_join("parametres/pinceaux.json")
	var brush := Brush.new()
	brush.open(file)
	check(brush.is_auto() and brush.saved.is_empty(), "no file: Auto")
	brush.set_shape(Shapes.STAIRS_DOWN)
	brush.set_size("marches", 4)
	brush.toggle("objets")
	check(brush.save(), "stairs of before")
	var written := FileAccess.get_file_as_string(file)
	check(not written.is_empty() and not written.contains("marche_") and not written.contains("escaliers"), "nothing new is written as long as nothing new is used")
	brush.set_size("marche_hauteur", 3)
	brush.set_size("hauteur", 2)
	brush.set_offset("cote", 2, false)
	brush.turn(1, 0)
	brush.set_takes_all(false)
	brush.set_shape(Brush.BOX)
	brush.set_offset("avant", 12, false)
	brush.turn(1, -1)
	brush.set_follows_look(true)
	brush.add_folder("Mine")
	brush.keep_as("Cave", "Mine")
	check(brush.save(), "saved")
	var again := Brush.new()
	again.open(file)
	check(again.current == brush.current and again.saved == brush.saved and again.folders == brush.folders and again.chosen == 0 and not again.is_modified(), "read again, exactly the same")
	for text in ["{", "[]", '{"pinceaux": 3, "en_cours": [], "choisi": 99}', '{"pinceaux": [{"nom": "A", "forme": "autre", "dossier": "Perdu", "decalage": {"avant": 9999, "cote": "x"}, "tours": 4, "tailles": {"pave": {"largeur": 9999, "hauteur": "x"}}, "cases": {"creuser": false, "casser": false}}, 7], "choisi": 5, "en_cours": {"auto": "oui"}}']:
		var out := FileAccess.open(file, FileAccess.WRITE)
		out.store_string(text)
		out.close()
		again.open(file)
		check(again.is_auto() and again.chosen == -1 and again.volume() == 1, "damaged file ignored: %s" % text.left(30))
	check(again.saved.size() == 1 and again.saved[0].tailles.pave.largeur == 16 and again.saved[0].decalage.avant == 50 and again.saved[0].dossier == "" and again.saved[0].forme == Brush.BOX and not again.saved[0].cases.materiaux, "a strange brush is brought back within its limits")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file.get_base_dir()))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FOLDER))
