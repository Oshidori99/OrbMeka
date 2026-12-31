extends SceneTree
# 0.1.4.1 (#528) : Paramètres, Attributs, Entités.
# - « Ils viennent vers toi » (nourriture en main, balle, pelote) et « Ils t'attaquent » : à 100 %, chaque espèce garde exactement sa distance d'avant (écrite ici
#   en mètres) ; à 25 et 300 %, sa part ; un hostile voit toujours de moins loin qu'il n'abandonne ; en Paix et en Céleste, personne n'attaque.
# - « Toucher » : frapper, caresser, nourrir jusque-là, jamais à travers un mur ; un animal visé plus loin : « Trop loin », et rien ne se creuse ni ne se pose
#   derrière lui, clic maintenu compris.
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const TestTerrain = preload("res://scripts/terrain/test_terrain.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const Species = preload("res://scripts/animals/animal_species.gd")
const Animals = preload("res://scripts/animals/animals.gd")
const Pelote = preload("res://scripts/animals/pelote.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const Brush = preload("res://scripts/player/brush.gd")
const FOOD := {"ecureuil": ["noisette", 8.0], "renard": ["pomme", 14.4], "sphere": ["noisette", 6.08], "brioche": ["ronronnelle", 7.0]}
const BALL := {"ecureuil": 12.0, "renard": 18.0, "brioche": 16.0}
# Debout, accroupi, l'animal endormi.
const RAT := [8.0, 5.0, 3.0]
const PIRANHA := 9.0
const SPOT := Vector2(4.0, 4.0)
var checks := 0
var failures := 0
var parts := 0
var world: Node3D
var player: CharacterBody3D
var animals: Node3D
var placed := {}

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
	for index in count:
		await process_frame
		await physics_frame

func open(options: Dictionary, land: int, name: String) -> void:
	world = load("res://scenes/world.tscn").instantiate()
	world.terrain_seed = land
	world.generation_options = options
	world.load_distance = 5
	world.save_folder = Essais.du_test("entites").path_join(name)
	root.add_child(world)
	await frames(10)
	player = world.player
	player.set_physics_process(false)
	animals = world.animals
	animals.set_process(false)

func _run() -> void:
	# Un monde tout plat, sans rien : seulement les animaux posés ici.
	var flat := Generation.defaults()
	for key: String in flat:
		if key != "version":
			flat[key] = 0
	await open(flat, 78, "plat")
	for species: String in ["ecureuil", "renard", "sphere", "brioche", "rat_demon"]:
		for old in animals.families.duplicate():
			if old.species == species:
				animals.families.erase(old)
				animals.by_species.get(species, []).erase(old)
		check(animals.place_animal(species, ground(SPOT)), species + ": placed")
		var family = animals.families[-1]
		placed[species] = [family.members[0], family]
	_food()
	_ball()
	_pelote()
	_sight()
	_peace()
	await _touch()
	await _touch_far()
	await _right_click()
	await _held_click()
	world.queue_free()
	await frames(3)
	await open(TestTerrain.options(), TestTerrain.SEED, "essai")
	_piranha()
	world.queue_free()
	await frames(3)
	check(parts == 10, "every part ran to its end (%d)" % parts)
	print("RESULT: %d entity checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

func ground(at: Vector2) -> Vector3:
	return Vector3(at.x, world.terrain.height_at(at.x, at.y), at.y)

# Les réglages d'Entités, comme app.gd les donne.
func share(values := {}) -> void:
	world.set_animal_options(values)

# L'animal au calme, en confiance, à « metres » du joueur.
func put(species: String, metres: float, state := Species.WATCH) -> Array:
	var animal = placed[species][0]
	animal.position = ground(SPOT)
	animal.state = state
	animal.time_left = 5.0
	animal.airborne = false
	animal.leaping = false
	animal.fleeing = false
	animal.charging = false
	animal.angry = 0.0
	animal.grudge = 0.0
	animal.trust = 1.0
	animal.met = true
	animal.toy = Animals.TOY_NONE
	animal.called = -1.0
	animal.petted_at = -1000.0
	animal.health = 15.0
	animals._biters.clear()
	animals.observer = ground(SPOT + Vector2(metres, 0.0))
	animals.picks = 0
	return placed[species]

func comes(species: String) -> bool:
	var animal = placed[species][0]
	return animal.state in [Species.WALK, Species.BOUND] and animal.target.distance_to(Vector2(animals.observer.x, animals.observer.z)) < 1.0

# Vrai juste avant « edge » mètres, faux juste après.
func reaches(edge: float, seen: Callable) -> bool:
	return seen.call(edge - 0.02) and not seen.call(edge + 0.02)

func _food() -> void:
	animals.observer_vulnerable = false
	for percent: float in [100.0, 25.0, 300.0]:
		share({"animal_come": percent})
		for species: String in FOOD:
			animals.observer_holds = FOOD[species][0]
			var edge: float = FOOD[species][1] * percent / 100.0
			var seen := func(metres: float) -> bool:
				var pair := put(species, metres)
				animals._think(pair[0], pair[1], false)
				return comes(species)
			check(reaches(edge, seen), "%s, %d %%: it comes to its food in hand from %.2f m" % [species, percent, edge])
			animals.observer_holds = ""
			check(not seen.call(minf(edge, 3.0) - 0.1), "%s, %d %%: empty-handed, it does not" % [species, percent])
	# La nourriture par terre : comme avant, même à 300 %.
	animals.observer_holds = "noisette"
	var squirrel := put("ecureuil", 20.0)
	animals._think(squirrel[0], squirrel[1], false)
	check(squirrel[0].accepted, "300 %: beyond where it stays calm, it still dares to come")
	animals.observer_holds = ""
	put("ecureuil", 20.0)
	animals._think(squirrel[0], squirrel[1], false)
	check(not squirrel[0].accepted, "with nothing in hand: calm from where it was before")
	share()
	parts += 1

func _ball() -> void:
	for percent: float in [100.0, 25.0, 300.0]:
		share({"animal_come": percent})
		for species: String in BALL:
			var edge: float = BALL[species] * percent / 100.0
			var pair := put(species, 30.0)
			animals._ball_done.clear()
			var seen := func(metres: float) -> bool:
				animals.ball_at = pair[0].position + Vector3(metres, 0.0, 0.0)
				return animals._wants_ball(pair[0], pair[1])
			check(reaches(edge, seen), "%s, %d %%: it wants the ball from %.1f m" % [species, percent, edge])
			animals.ball_until = animals.clock + 50.0
			var follows := func(metres: float) -> bool:
				put(species, 30.0)
				pair[0].toy = Animals.TOY_CHASE
				animals.ball_at = pair[0].position + Vector3(metres, 0.0, 0.0)
				animals._ball_chase(pair[0], pair[1])
				return pair[0].toy == Animals.TOY_CHASE
			check(reaches(edge + 10.0, follows), "%s, %d %%: it gives up 10 m further" % [species, percent])
	put("ecureuil", 30.0)
	animals.ball_at = Vector3.INF
	animals._ball_done.clear()
	share()
	parts += 1

func _pelote() -> void:
	world.set_game_mode(Inventory.CREATIVE)
	hold("pelote")
	Pelote.ball_speed = 2.0
	var waved := func(metres: float) -> int:
		var pair := put("brioche", metres)
		for other: String in placed:
			if other != "brioche":
				placed[other][0].position = ground(SPOT + Vector2(-40.0, 0.0))
		Pelote.ball_at = pair[0].position + Vector3(metres, 0.0, 0.0)
		world._pelote_wait = 0.0
		world._update_pelote(0.0)
		return pair[0].state
	share()
	check(waved.call(2.9) == Species.PLAY and waved.call(3.1) == Species.WATCH, "pelote, 100 %: Nekoshi plays from 3 m, not further")
	share({"animal_come": 300.0})
	check(waved.call(2.9) == Species.PLAY, "300 %: he still plays within 3 m")
	var state: int = waved.call(8.9)
	check(state in [Species.WALK, Species.BOUND] and comes("brioche"), "300 %%: from 8.9 m he comes first (%d)" % state)
	check(waved.call(9.1) == Species.WATCH, "300 %: not from more than 9 m")
	share({"animal_come": 25.0})
	check(waved.call(0.7) == Species.PLAY and waved.call(0.8) == Species.WATCH, "25 %: from 75 cm")
	Pelote.ball_at = Vector3.INF
	Pelote.ball_speed = 0.0
	hold("")
	share()
	parts += 1

func _sight() -> void:
	animals.observer_vulnerable = true
	for percent: float in [100.0, 25.0, 300.0]:
		share({"animal_attack": percent})
		for way in 3:
			animals.observer_quiet = way == 1
			var edge: float = RAT[way] * percent / 100.0
			var seen := func(metres: float) -> bool:
				var pair := put("rat_demon", metres, Species.SLEEP if way == 2 else Species.WATCH)
				animals._think(pair[0], pair[1], true)
				return pair[0].angry > 0.0
			check(reaches(edge, seen), "demon rat, %d %%, %s: it sees us from %.2f m" % [percent, ["standing", "crouching", "asleep"][way], edge])
	animals.observer_quiet = false
	# À 300 %, vu de tout au bout : il ne se calme pas aussitôt.
	var rat := put("rat_demon", 23.9)
	animals._think(rat[0], rat[1], true)
	animals.observer += Vector3(1.0, 0.0, 0.0)
	animals._think(rat[0], rat[1], true)
	check(rat[0].angry > 0.0 and animals.sight_of(rat[0], rat[1]) < float(rat[1].info.chase), "300 %: seen from the very end, it keeps chasing")
	share()
	parts += 1

func _peace() -> void:
	world.set_game_mode(Inventory.SURVIVAL)
	share({"animal_attack": 300.0})
	var angry := {}
	for level: String in ["moyen", "paix", "celeste"]:
		world.set_world_difficulty(level)
		var rat := put("rat_demon", 3.0)
		player.global_position = animals.observer
		animals._read_observer()
		animals._think(rat[0], rat[1], true)
		angry[level] = rat[0].angry > 0.0
	check(angry == {"moyen": true, "paix": false, "celeste": false}, "300 %%: nobody attacks in Peace nor in Celestial (%s)" % angry)
	world.set_world_difficulty("moyen")
	put("rat_demon", 3.0)
	share()
	parts += 1

# --- « Toucher » ---

func hold(item: String) -> void:
	for index in Inventory.BAR_SIZE:
		world.inventory._store().bar[index] = {}
	world.inventory._store().bar[Inventory.HANDS[0]] = {"objet": item, "pile": [{}]} if not item.is_empty() else {}
	world.inventory.select(Inventory.HANDS[0])
	world.apply_held()

func reach(metres: float) -> void:
	player.break_reach = metres
	player.place_reach = metres

# Le regard à « metres » de cet animal, un peu au-dessus de lui, le sol juste derrière ; les autres sont loin.
func face(species: String, metres: float) -> Array:
	var pair := put(species, metres)
	for other: String in placed:
		if other != species:
			placed[other][0].position = ground(SPOT + Vector2(-60.0, 0.0))
	var info: Dictionary = pair[1].info
	var body: Vector3 = pair[0].position + Vector3.UP * float(info.height) * pair[0].size * 0.5
	pair[0].heading = PI / 2.0
	player.global_position = ground(SPOT + Vector2(metres, 0.0))
	player.camera.global_position = body + Vector3(1.0, 0.35, 0.0).normalized() * metres
	player.camera.look_at(body)
	player.camera.force_update_transform()
	player.global_position = Vector3(player.camera.global_position.x, player.global_position.y, player.camera.global_position.z)
	player.camera.global_position = body + Vector3(1.0, 0.35, 0.0).normalized() * metres
	animals.observer = player.global_position
	animals._level_wait = 0.0
	animals._update_levels()
	return pair

# Un clic gauche : [touché, sol creusé, « Trop loin » dit].
func strike(species: String, metres: float) -> Array:
	var pair := face(species, metres)
	await physics_frame
	face(species, metres)
	world.notice = ""
	player._weapon_ready_at = 0.0
	player._gesture_key = []
	player.update_gesture(true)
	var before: int = world.terrain_edits
	var health: float = pair[0].health
	player._break_once()
	var hit: Dictionary = world.touched_animal(player.get_target())
	world._strike_aimed_animal(hit)
	return [pair[0].health < health, world.terrain_edits != before, world.notice.begins_with("Trop loin")]

func _touch() -> void:
	world.set_game_mode(Inventory.CREATIVE)
	hold("")
	reach(20.0)
	share()
	player.gestures.set_auto()
	check(world.animal_touch == 5.0, "5 m at first")
	var near: Array = await strike("rat_demon", 4.8)
	check(near == [true, false, false], "a rat 4.8 m away: hit, nothing dug (%s)" % [near])
	var far: Array = await strike("rat_demon", 5.4)
	check(far == [false, false, true] and world.notice == "Trop loin : 5,0 m au plus.", "5.4 m away: too far, said, and the ground behind it stays (%s, « %s »)" % [far, world.notice])
	far = await strike("rat_demon", 15.0)
	check(far == [false, false, true], "15 m away: the same (%s)" % [far])
	check(str(world.aimed_animal(player.get_target()).get("name", "")) != "", "its name is still shown")
	# Un pinceau sans « Frapper » : le geste passe à côté des animaux, comme avant.
	player.gestures.current = Brush.fresh()
	player.gestures.current.auto = false
	for action: String in Brush.ACTIONS:
		player.gestures.current.cases[action] = action != "frapper"
	player.gestures.changed.emit()
	var gentle: Array = await strike("rat_demon", 9.0)
	check(gentle[1] and not gentle[2], "a brush that does not strike digs behind it, as before (%s)" % [gentle])
	player.gestures.set_auto()
	share({"animal_touch": 1.0})
	far = await strike("rat_demon", 3.0)
	check(far == [false, false, true] and world.notice == "Trop loin : 1,0 m au plus.", "set to 1 m: 3 m is too far (%s)" % [far])
	near = await strike("rat_demon", 0.9)
	check(near == [true, false, false], "0.9 m away: hit (%s)" % [near])
	# Mains prises par une arme : le coup part, et on dit que c'est trop loin.
	hold("gourdin")
	far = await strike("rat_demon", 3.0)
	check(far == [false, false, true] and player._weapon_ready_at > 0.0, "with a club: a swing in the air, and why (%s)" % [far])
	hold("")
	share()
	# Un céleste : jamais mal, à toutes les distances.
	share({"animal_touch": 20.0})
	var squirrel := face("ecureuil", 12.0)
	await physics_frame
	face("ecureuil", 12.0)
	var health: float = squirrel[0].health
	var seen: Dictionary = world.touched_animal(player.get_target())
	check(not seen.is_empty() and world.hit_animal(seen.animal, seen.family, 15, player.global_position) == "tape" and squirrel[0].health == health and squirrel[0].dying <= 0.0, "a squirrel 12 m away: only a tap, never hurt")
	share()
	parts += 1

# « Toucher » plus grand que la distance de modification : l'animal seul se touche, pas le sol, et jamais à travers un mur.
func _touch_far() -> void:
	world.set_game_mode(Inventory.SURVIVAL)
	reach(5.0)
	share({"animal_touch": 20.0})
	var hit: Array = await strike("rat_demon", 15.0)
	check(hit == [true, false, false], "Survival, 20 m to touch, 5 m to dig: a rat 15 m away is hit (%s)" % [hit])
	var middle := ground(SPOT + Vector2(6.0, 0.0))
	var cells := {}
	for z in range(-6, 7):
		for y in range(0, 14):
			for x in range(0, 3):
				cells[SmoothTerrain.point_of(middle) + Vector3i(x, y, z)] = [SmoothTerrain.ADDED, SmoothTerrain.STONE]
	world._apply_terrain(cells)
	await frames(40)
	hit = await strike("rat_demon", 15.0)
	var solid: float = world.terrain.density(SmoothTerrain.point_of(middle) + Vector3i(1, 4, 0))
	check(solid > 0.0 and not hit[0] and world.aimed_animal(player.get_target()).is_empty(), "a wall in between: neither hit nor named (%s, %s)" % [solid, hit])
	for cell: Vector3i in cells:
		cells[cell] = [SmoothTerrain.DUG, -1]
	world._apply_terrain(cells)
	await frames(40)
	share()
	reach(20.0)
	world.set_game_mode(Inventory.CREATIVE)
	parts += 1

func _right_click() -> void:
	reach(20.0)
	for metres: float in [4.5, 8.0]:
		for item: String in ["noisette", ""]:
			hold(item)
			var pair := face("ecureuil", metres)
			await physics_frame
			face("ecureuil", metres)
			world.notice = ""
			var lying: int = world.ground.entries.size()
			var taken: bool = world.eat_press()
			var what := "feeding" if not item.is_empty() else "stroking"
			if metres < 5.0:
				check(taken and world.animal_gesture.active() and world.animal_gesture.animal == pair[0], "%s, %.1f m: the hand reaches out" % [what, metres])
				world.animal_gesture.phase = 0
			else:
				check(taken and not world.animal_gesture.active() and world.notice == "Trop loin : 5,0 m au plus." and world.ground.entries.size() == lying, "%s, %.1f m: too far, nothing placed behind it" % [what, metres])
	# Ce qu'il n'aime pas se pose derrière lui, comme avant.
	hold("caillou")
	face("ecureuil", 8.0)
	world.notice = ""
	check(not world.feed_aimed_animal() and world.notice.is_empty(), "something it does not like: placed as before")
	share({"animal_touch": 20.0})
	hold("noisette")
	var far := face("ecureuil", 15.0)
	await physics_frame
	far = face("ecureuil", 15.0)
	check(world.eat_press() and world.animal_gesture.active() and world.animal_gesture.animal == far[0], "20 m to touch: the hand reaches out from 15 m")
	world.animal_gesture.phase = 0
	hold("")
	share()
	parts += 1

# Survie : le clic maintenu creuse au fil du temps ; un animal trop loin l'arrête, et il reprend quand il est parti.
func _held_click() -> void:
	world.set_game_mode(Inventory.SURVIVAL)
	reach(20.0)
	hold("")
	face("rat_demon", 8.0)
	await physics_frame
	face("rat_demon", 8.0)
	player.actions.set_break_pressed(true, true)
	var before: int = world.terrain_edits
	player.begin_breaking()
	for step in 150:
		face("rat_demon", 8.0)
		player.step_work(0.1, true, true)
	check(world.terrain_edits == before and world.notice.begins_with("Trop loin"), "Survival, click held 15 s on a rat too far: nothing dug behind it")
	placed.rat_demon[0].position = ground(SPOT + Vector2(-60.0, 0.0))
	player._break_once()
	var spent := 0.0
	while spent < 60.0 and world.terrain_edits == before:
		player.step_work(0.1, true, true)
		spent += 0.1
	check(world.terrain_edits != before, "gone: the same click digs again (%.1f s)" % spent)
	player.actions.stop_breaking()
	player.step_work(0.1, true, false)
	parts += 1

func _piranha() -> void:
	var fish = animals.by_species.get("piranha", [null])[0]
	check(fish != null and not fish.members.is_empty(), "piranhas in the test pond")
	animals.observer = Vector3(fish.home.x, animals._surface(fish.home.x, fish.home.y) - 0.6, fish.home.y)
	animals.observer_active = true
	animals.observer_vulnerable = true
	for percent: float in [100.0, 25.0, 300.0]:
		share({"animal_attack": percent})
		var edge := PIRANHA * percent / 100.0
		var seen := func(metres: float) -> bool:
			for each in fish.members:
				each.angry = 0.0
				each.state = Species.REST
			animals._biters.clear()
			var one = fish.members[0]
			one.position = animals.observer + Vector3(metres, 0.7, 0.0)
			animals._fish_think(one, fish)
			return one.angry > 0.0
		check(reaches(edge, seen), "piranha, %d %%: it sees a swimmer from %.2f m" % [percent, edge])
	animals.observer_vulnerable = false
	var quiet = fish.members[0]
	quiet.angry = 0.0
	quiet.position = animals.observer + Vector3(1.0, 0.7, 0.0)
	animals._fish_think(quiet, fish)
	check(quiet.angry <= 0.0, "Peace, Celestial or Creative: it does not attack")
	share()
	parts += 1
