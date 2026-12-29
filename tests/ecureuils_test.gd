extends SceneTree
# 0.0.9.37 (#371) : la vie des écureuils (scripts/animals/squirrel_life.gd).
# - La nuit : ils montent à leur trou (nid ou loge), en tournant autour du tronc, y entrent, y dorment (plus dessinés).
# - Le matin : la tête sort, puis ils redescendent la tête en bas et s'étirent.
# - En fuite : dans leur trou s'il est tout près ; ils ressortent quand on s'éloigne.
# - Une noisette dans la gueule, rentrée dans le trou ou enterrée ; se poursuivre ; prévenir les siens.
# - L'arbre coupé : ils tombent à côté, au sol ; rien de tout cela n'est enregistré.
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const Species = preload("res://scripts/animals/animal_species.gd")
const Animals = preload("res://scripts/animals/animals.gd")
const Life = preload("res://scripts/animals/squirrel_life.gd")
const Store = preload("res://scripts/world/world_store.gd")
const DayNight = preload("res://scripts/nature/day_night.gd")
const WorldScene = preload("res://scenes/world.tscn")
const FOLDER := "res://.godot/essais/tests/ecureuils/ecureuils-test-monde"
const SEED := 2114718997
const DT := 1.0 / 30.0
var checks := 0
var failures := 0
var w: Node3D
var family
var one

func _initialize() -> void:
	Essais.du_test("ecureuils")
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

func go_to(spot: Vector2) -> void:
	w.player.global_position = Vector3(spot.x, w.terrain.height_at(spot.x, spot.y) + 0.05, spot.y)
	await frames(30)
	w.finish_terrain()
	await frames(6)

func flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)

# Avance de « seconds » s, ou jusqu'à « until » ; rend le temps passé. Les autres de la famille ne bougent pas.
func run(seconds: float, until := Callable(), alone := true) -> float:
	var passed := 0.0
	while passed < seconds:
		if alone:
			for other in family.members:
				if other != one and not other.state == Species.CLIMB:
					other.think = 1.0
					other.time_left = 9.0
		w.animals.update(DT)
		passed += DT
		if until.is_valid() and until.call():
			break
	return passed

# Au calme, à cet endroit.
func put(animal, at: Vector2, state := Species.REST) -> void:
	w.animals.squirrels.forget(animal)
	animal.tree = null
	animal.airborne = false
	animal.leaping = false
	animal.fleeing = false
	animal.startled = false
	animal.detour = false
	animal.toy = 0
	animal.tries = 0
	animal.hemmed = 0
	animal.position = Vector3(at.x, w.animals._floor(at.x, at.y), at.y)
	w.animals._idle(animal, state, 0.0)
	animal.think = 0.0

func hour(minutes: float) -> void:
	w.day_time = minutes
	w.animals.day_time = minutes

# Le joueur : loin, ou à « distance » m de là, de ce côté.
func watcher(at: Vector2) -> void:
	w.player.global_position = Vector3(at.x, w.terrain.height_at(at.x, at.y) + 0.05, at.y)
	w.player.velocity = Vector3.ZERO

func _run() -> void:
	# --- A. Ses gestes. ---
	var info: Dictionary = Species.SPECIES.ecureuil
	var model: Node = load(str(info.model)).instantiate()
	var player: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	var all := true
	for state in [Species.GROOM, Species.STRETCH, Species.DIG, Species.FLAG]:
		all = all and player.has_animation(Species.clip_of(info, state))
	check(all and is_equal_approx(player.get_animation("etire").length, Life.STRETCH_TIME) and is_equal_approx(player.get_animation("toilette").length, Life.GROOM_TIME), "four new animations: grooming, stretching, digging, tail flicking")
	model.free()

	# --- B. Une famille et son trou. ---
	Store.delete_folder(FOLDER)
	w = WorldScene.instantiate()
	w.terrain_seed = SEED
	w.generation_options = Generation.defaults()
	w.save_folder = FOLDER
	w.load_distance = 4
	root.add_child(w)
	await frames(5)
	w.player.set_physics_process(false)
	w.set_process(false)
	var manager = w.animals
	# Toujours le même tirage (un autre : -- <nombre>).
	var given := OS.get_cmdline_user_args()
	manager.rng.seed = int(given[0]) if given.size() > 0 else 7
	hour(720.0)
	var home := {}
	for candidate in manager.by_species.ecureuil:
		manager._born(candidate)
		candidate.work_from = manager.minutes_now() - 12.0 * DayNight.DAY
		home = manager.squirrel_home(candidate)
		if home.is_empty():
			continue
		candidate.work_from = manager.minutes_now() - 12.0 * DayNight.DAY
		home = manager.squirrel_home(candidate)
		var foot := flat(home.tree.foot)
		var open := 0
		for turn in range(8):
			if manager._path_ok(home.tree.foot + Vector3(0.0, 0.05, 0.0), foot + Vector2.from_angle(TAU * turn / 8.0) * 5.0, candidate.info):
				open += 1
		if open >= 6 and candidate.members.size() >= 3:
			family = candidate
			break
	check(family != null, "a squirrel family with its home ready (%s)" % (str(home.get("kind", "")) if family != null else "-"))
	if family == null:
		quit(1)
		return
	var foot := flat(home.tree.foot)
	await go_to(foot + Vector2(14.0, 0.0))
	watcher(foot + Vector2(40.0, 0.0))
	run(0.2)
	one = family.members[0]
	for other in family.members:
		if other != one:
			put(other, family.home + Vector2(-2.0, 0.0))
	print("INFO home %s height %.2f radius %.2f from foot %.1f" % [home.kind, home.at.y - home.tree.foot.y, home.tree.radius, foot.distance_to(family.home)])

	# --- C. La nuit : il y monte. ---
	watcher(foot + Vector2(15.0, 0.0))
	hour(60.0)
	check(manager.is_night(), "it is night")
	put(one, foot + Vector2.from_angle(float(home.angle) + 2.4) * 4.0)
	var started: float = run(8.0, func() -> bool: return one.den == Life.MONTE)
	check(one.den == Life.MONTE and one.state == Species.CLIMB, "at night it goes to its tree and climbs (%.1f s)" % started)
	var highest: float = one.position.y
	var jump := 0.0
	var before: Vector3 = one.position
	var up := true
	var climbing: float = 0.0
	while climbing < 12.0 and one.den != Life.DEDANS:
		run(DT)
		climbing += DT
		up = up and one.position.y >= highest - 0.01
		highest = maxf(highest, one.position.y)
		jump = maxf(jump, before.distance_to(one.position))
		before = one.position
	var facing: float = absf(angle_difference((flat(one.position) - foot).angle(), float(home.angle)))
	check(one.den == Life.DEDANS and up and jump < 0.3 and absf(one.position.y - home.at.y) < 0.35, "it climbs to the height of its home without a jump (%.1f s, %.2f m at most in one step)" % [climbing, jump])
	check(facing < 0.05 and one.den_size < 0.9, "on the side of the hole, and gets small to go in")
	check(one.state == Species.SLEEP and manager.inside(one, family), "it sleeps inside: not drawn, not aimed at")
	run(60.0)
	check(one.den == Life.DEDANS and one.state == Species.SLEEP, "all night long")

	# --- D. Le matin. ---
	hour(720.0)
	var out: float = run(60.0, func() -> bool: return one.den == Life.GUETTE)
	run(1.0)
	check(one.den == Life.GUETTE and not manager.inside(one, family) and one.position.y > home.tree.foot.y + 0.4, "in the morning its head comes out (%.0f s)" % out)
	run(10.0, func() -> bool: return one.den == Life.DESCEND)
	run(0.3)
	check(one.den == Life.DESCEND and one.flip > 0.99 and is_equal_approx(one.den_size, 1.0), "then it comes down, head first")
	run(12.0, func() -> bool: return one.den == Life.RIEN)
	run(2.0, func() -> bool: return one.state == Species.STRETCH)
	check(one.den == Life.RIEN and one.state == Species.STRETCH and absf(one.position.y - manager._floor(one.position.x, one.position.z)) < 0.05, "on the ground it stretches")
	run(0.5)
	check(one.flip == 0.0, "back on its feet")

	# --- E. En fuite. ---
	var away := Vector2.from_angle(float(home.angle))
	put(one, foot + away * 3.0)
	one.trust = 0.0
	watcher(foot + away * 5.5)
	run(0.3)
	check(one.den in [Life.VA, Life.MONTE] and one.den_why == "fuite", "we come close: it runs to its home")
	run(8.0, func() -> bool: return one.den == Life.DEDANS)
	check(one.den == Life.DEDANS and one.state == Species.CLIMB and manager.inside(one, family), "hidden in its home")
	watcher(foot + away * 2.0)
	run(20.0)
	check(one.den in [Life.DEDANS, Life.GUETTE], "it stays there while we wait below")
	watcher(foot + away * 40.0)
	run(40.0, func() -> bool: return one.den == Life.RIEN)
	run(2.0, func() -> bool: return one.state == Species.WATCH)
	check(one.den == Life.RIEN and one.state == Species.WATCH, "we leave: it comes down again")

	# --- F. Une noisette. ---
	var cries := []
	manager.voiced.connect(func(_animal, _family, sound: String) -> void: cries.append(sound))
	put(one, foot + away * 3.0)
	one.nut = Life.DETERRE
	run(3.0, func() -> bool: return one.carry)
	check(one.carry and one.nut in [Life.PORTE, Life.ENTERRE] and cries.has("noisette"), "a hazelnut dug up: in its mouth")
	put(one, foot + away * 3.0)
	one.nut = Life.PORTE
	one.carry = true
	run(10.0, func() -> bool: return one.den == Life.DEDANS)
	check(one.den == Life.DEDANS and not one.carry and one.nut == Life.AUCUNE, "it brings it into its home")
	put(one, family.home)
	one.carry = true
	manager.squirrels._bury(one, family)
	run(20.0, func() -> bool: return one.nut == Life.AUCUNE)
	check(one.nut == Life.AUCUNE and not one.carry and cries.has("gratte"), "or buries it further away")

	# --- G. Se poursuivre. ---
	var two = family.members[1]
	put(one, family.home)
	put(two, family.home + Vector2(1.5, 0.0))
	two.time_left = 5.0
	check(manager.squirrels.start_chase(one, family) and one.chase_left > 0 and two.chaser, "two of them chase each other")
	var far := 0.0
	var moved := 0.0
	var last: Vector3 = two.position
	var chase := 0.0
	# Une alerte de la famille peut couper leur jeu : il suffit de l'avoir vu.
	var played := false
	while chase < 30.0 and (one.chase_left > 0 or two.chase_left > 0):
		for other in family.members:
			if other != one and other != two:
				other.think = 1.0
				other.time_left = 9.0
		manager.update(DT)
		chase += DT
		far = maxf(far, one.position.distance_to(two.position))
		moved += last.distance_to(two.position)
		last = two.position
		played = played or one.state == Species.PLAY
	check(chase < 30.0 and moved > 3.0 and far < 9.0, "the second one follows (%.1f m run, never more than %.1f m behind, %.1f s)" % [moved, far, chase])
	check(played and cries.has("joue"), "then they play")
	# Tombé dans un trou en pleine poursuite : il arrête de poursuivre (il doit d'abord en ressortir).
	put(one, family.home)
	put(two, family.home + Vector2(1.5, 0.0))
	manager.squirrels.start_chase(one, family)
	two.startled = true
	var forgets: bool = not manager.squirrels.follow(two, family) and two.chase_left == 0
	two.chase_left = 3
	two.chaser = false
	two.nut = Life.DETERRE
	forgets = forgets and not manager.squirrels.carry_on(two, family) and two.chase_left == 0 and two.nut == Life.AUCUNE
	two.startled = false
	check(forgets, "fallen into a hole: it stops playing to get out first")

	# --- H. Prévenir les siens. ---
	for index in range(family.members.size()):
		put(family.members[index], family.home + Vector2(0.8 * index, 0.0), Species.WATCH)
		family.members[index].time_left = 5.0
		family.members[index].trust = 0.0
	family.warned_at = -1000.0
	cries.clear()
	watcher(family.home + Vector2(9.5, 0.0))
	var seen := false
	for index in range(40):
		# Le joueur avance vers eux (2 m/s).
		w.player.global_position.x -= 2.0 * DT
		manager.update(DT)
		for other in family.members:
			seen = seen or other.state == Species.FLAG
	check(seen and cries.count("alerte") == 1, "we approach: one of them warns the others, its tail flicking (%d)" % cries.count("alerte"))
	# Accroupi : aucune alerte.
	for other in family.members:
		put(other, family.home + Vector2(0.8 * other.rank, 0.0), Species.WATCH)
		other.time_left = 5.0
	family.warned_at = -1000.0
	cries.clear()
	w.player.crouching = true
	watcher(family.home + Vector2(9.5, 0.0))
	for index in range(40):
		w.player.global_position.x -= 2.0 * DT
		manager.update(DT)
	w.player.crouching = false
	check(not cries.has("alerte"), "crouching, we do not alarm them")

	# --- I. Rien d'enregistré ; une journée entière. ---
	put(one, foot + away * 2.0)
	var plain: int = manager._encode(family).size()
	manager.picks = 0
	manager.squirrels.go(one, family, "curieux")
	run(10.0, func() -> bool: return one.den == Life.DEDANS)
	one.carry = true
	check(one.den == Life.DEDANS and manager._encode(family).size() == plain, "nothing of all this in the save")
	for other in family.members:
		put(other, family.home + Vector2(0.5 * other.rank, 0.0))
	watcher(foot + away * 30.0)
	var seen_states := {}
	var stuck := 0.0
	var longest := 0.0
	var lost := false
	for index in range(9000):
		manager.update(DT)
		for other in family.members:
			seen_states[other.state] = true
			lost = lost or not other.position.is_finite() or (other.den == Life.RIEN and other.state != Species.CLIMB and not other.airborne and not other.leaping and other.position.y > manager._floor(other.position.x, other.position.z) + 1.0)
		stuck = stuck + DT if one.den != Life.RIEN else 0.0
		longest = maxf(longest, stuck)
	check(not lost and longest < 60.0, "five minutes of life: nobody left in the air or stuck in the tree (%.0f s at most)" % longest)
	check(seen_states.has(Species.GROOM) and seen_states.has(Species.DIG) and seen_states.has(Species.PLAY) and seen_states.has(Species.CLIMB), "grooming, digging, chasing and climbing all seen (%s)" % str(seen_states.keys()))

	# --- J. L'arbre coupé : il en tombe. ---
	watcher(foot + away * 40.0)
	put(one, foot + away * 2.0)
	manager.picks = 0
	manager.squirrels.go(one, family, "curieux")
	run(10.0, func() -> bool: return one.den == Life.DEDANS)
	var was_in: bool = one.den == Life.DEDANS
	manager.gone_trees[str(home.tree.id)] = true
	run(3.0)
	check(was_in and one.den == Life.RIEN and not one.airborne and absf(one.position.y - manager._floor(one.position.x, one.position.z)) < 0.05, "its tree is cut: it lands beside it")
	manager.gone_trees.clear()

	root.remove_child(w)
	w.free()
	Store.delete_folder(FOLDER)
	print("RESULT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
