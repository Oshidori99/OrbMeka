extends SceneTree
# 0.0.8.67 (demandes de l'utilisateur : des gestes plus réalistes et plus lisibles, le moment exact de l'impact noté pour
# les sons, la hache à deux mains pendant le coup, l'abattage compté en coups sans changer les durées) :
# - les coups (hache, pioche, creuser, casser) notent leur armé et leur impact, les mêmes pour le corps et pour la main
#   de la première personne ; la relance part de l'impact et finit sur l'armé ;
# - un travail se compte en coups : sa durée reste la même, un petit bois en un coup, un gros en plusieurs ;
# - l'horloge d'un coup : un clic frappe aussitôt (impact annoncé une seule fois), le clic maintenu relève l'outil ;
#   un travail du monde donne les impacts à ses moments ;
# - dans le jeu : la main bouge et revient, la main droite libre vient sur le manche de la hache (pas si elle porte
#   quelque chose), le corps lève le bras, le monde compte les coups et l'anneau avance par crans.
const Inventory = preload("res://scripts/items/inventory.gd")
const Animations = preload("res://scripts/player/character_animations.gd")
const GestureClock = preload("res://scripts/player/gesture_clock.gd")
const CharacterModel = preload("res://scripts/player/character_model.gd")
const CharacterRig = preload("res://scripts/player/character_rig.gd")
# 0.0.8.74 : poser et ramasser sont des gestes du même genre (élan, la main touche, retour).
const STRIKES := ["coup_hache", "coup_pioche", "creuser_main", "casser_main", "poser", "ramasser"]
var checks := 0
var failures := 0
var hits := []

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: ", label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _initialize() -> void:
	call_deferred("_run")

func frames(count: int) -> void:
	for index in range(count):
		await process_frame

func bent(rig: RefCounted, bone_name: String) -> float:
	var bone: int = rig.skeleton.find_bone(bone_name)
	var rest: Quaternion = rig.skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
	return rest.angle_to(rig.skeleton.get_bone_pose_rotation(bone))

# Écart le plus grand (radians) entre deux poses du corps (os par os).
func pose_gap(a: Dictionary, b: Dictionary) -> float:
	var gap := 0.0
	for bone: String in a:
		gap = maxf(gap, (a[bone] as Quaternion).angle_to(b.get(bone, Quaternion.IDENTITY)))
	return gap

func give(world: Node3D, left: String, right: String = "") -> void:
	for index in range(Inventory.BAR_SIZE):
		world.inventory._store().bar[index] = {}
	if right != "":
		world.inventory._store().bar[0] = {"objet": right, "pile": [Inventory.CATALOG_MODELS[right].duplicate()]}
	if left != "":
		world.inventory._store().bar[2] = {"objet": left, "pile": [Inventory.CATALOG_MODELS[left].duplicate()]}
	world.inventory.select(2)
	world.apply_held()

# Fait avancer les deux mains du jeu à la main (temps choisi, pas celui de la machine).
func advance(world: Node3D, seconds: float, step: float = 1.0 / 120.0) -> void:
	var left := seconds
	while left > 0.00001:
		world.player.hand_view._process(minf(step, left))
		world.player.right_hand_view._process(minf(step, left))
		left -= step

func _run() -> void:
	# --- Les clips ---
	for name: String in STRIKES:
		var body: Dictionary = Animations.CLIPS.get(name, {})
		var view: Dictionary = Animations.PREMIERE.get(name, {})
		var ok: bool = not body.is_empty() and not view.is_empty() and body.has("arme") and body.get("impacts", []).size() == 1
		ok = ok and float(body.arme) > 0.1 and float(body.arme) < float(body.impacts[0]) and float(body.impacts[0]) < 0.7
		ok = ok and is_equal_approx(float(view.secondes), float(body.secondes)) and is_equal_approx(float(view.arme), float(body.arme)) and view.impacts == body.impacts
		ok = ok and (view.images as Array).size() == (body.images as Array).size()
		check(ok, "%s: armed then impact noted, the same moments for the body and for the first-person hand (impact at %.3f s)" % [name, float(body.impacts[0]) * float(body.secondes) if ok else -1.0])
		var again: String = body.get("relance", "")
		var linked := Animations.CLIPS.has(again) and Animations.PREMIERE.has(again)
		if linked:
			var strike_clip := CharacterRig.clip(name)
			var again_clip := CharacterRig.clip(again)
			var at_impact: Dictionary = CharacterRig.pose_at(strike_clip, float(body.impacts[0]))[0]
			var at_armed: Dictionary = CharacterRig.pose_at(strike_clip, float(body.arme))[0]
			linked = pose_gap(at_impact, CharacterRig.pose_at(again_clip, 0.0)[0]) < 0.02 and pose_gap(at_armed, CharacterRig.pose_at(again_clip, 1.0)[0]) < 0.02
			# La frappe va vite : en moins de 0,2 s, la pose change beaucoup entre l'armé et l'impact.
			var strike_seconds: float = (float(body.impacts[0]) - float(body.arme)) * float(body.secondes)
			linked = linked and pose_gap(at_armed, at_impact) > 0.8 and strike_seconds < 0.2 and strike_seconds < float(body.arme) * float(body.secondes)
		check(linked, "%s: its follow-up starts on the impact and ends armed; the strike itself is fast" % name)
	# --- Un travail compté en coups : la même durée qu'avant ---
	var exact := true
	for seconds: float in [1.0, 1.67, 2.5, 3.33, 5.0, 10.0, 13.33]:
		for name: String in ["coup_hache", "casser_main"]:
			var plan: Dictionary = GestureClock.plan(name, seconds)
			exact = exact and absf(float(plan.first) + (int(plan.count) - 1) * float(plan.period) - seconds) < 0.001 and float(plan.period) > 0.5 and float(plan.period) < 1.6
	check(exact, "a work counted in strikes ends when it did before (1 s to 13 s), at a natural pace")
	var axe := func(seconds: float) -> int: return int(GestureClock.plan("coup_hache", seconds).count)
	check(axe.call(0.25) == 1 and axe.call(0.83) == 1 and axe.call(1.67) == 2 and axe.call(3.33) == 4 and axe.call(13.33) >= 12, "axe: a small tree falls in one strike, 20 cm in 2, 40 cm in 4, 80 cm in %d" % axe.call(13.33))
	var small: Dictionary = GestureClock.plan("coup_hache", 0.83)
	var creative: Dictionary = GestureClock.plan("coup_hache", 0.3)
	check(absf(float(small.first) - 0.83) < 0.1 and int(creative.count) == 1 and absf(float(creative.first) - 0.3) < 0.001, "one strike: the time of before is its swing (%.2f s for 0.83 s; Creative: 0.3 s)" % float(small.first))
	check(int(GestureClock.plan("casser_main", 2.5).count) == 3 and int(GestureClock.plan("creuser_main", 0.6).count) == 2 and absf(float(GestureClock.plan("creuser_main", 10.0).first) + (int(GestureClock.plan("creuser_main", 10.0).count) - 1) * float(GestureClock.plan("creuser_main", 10.0).period) - 10.0) < 0.001, "by hand: 10 cm of wood in 3 strikes, earth in 2 scratches, stone still 10 s")
	var plan3: Dictionary = GestureClock.plan("coup_hache", 2.6)
	check(GestureClock.struck(plan3, float(plan3.first) - 0.01) == 0 and GestureClock.struck(plan3, float(plan3.first)) == 1 and GestureClock.struck(plan3, float(plan3.first) + float(plan3.period) + 0.001) == 2 and GestureClock.struck(plan3, 99.0) == int(plan3.count), "strikes counted at their moments")
	# --- L'horloge : un clic ---
	var clock := GestureClock.new()
	clock.impact.connect(func(clip: String) -> void: hits.append(clip))
	clock.strike("creuser_main")
	var waited := 0.0
	while hits.is_empty() and waited < 1.0:
		clock.tick(1.0 / 240.0)
		waited += 1.0 / 240.0
	check(hits == ["creuser_main"] and absf(waited - GestureClock.LEAD) < 0.01 and is_equal_approx(clock.u, float(Animations.CLIPS.creuser_main.impacts[0])), "a click: the impact comes %.3f s later, at the clip's impact" % waited)
	for step in range(240):
		clock.tick(1.0 / 240.0)
	check(hits.size() == 1 and not clock.active() and clock.weight == 0.0, "then the gesture comes back and stops (impact announced once)")
	hits.clear()
	clock.strike("coup_pioche", 0.3)
	for step in range(60):
		clock.tick(1.0 / 240.0)
	check(hits.size() == 1 and clock.phase in [GestureClock.RELANCE, GestureClock.TENUE] and clock.part == "coup_pioche_relance", "click held: the tool is raised again for the next strike")
	clock.strike("coup_pioche", 0.3)
	var second_wait := 0.0
	while hits.size() < 2 and second_wait < 1.0:
		clock.tick(1.0 / 240.0)
		second_wait += 1.0 / 240.0
	check(hits.size() == 2 and absf(second_wait - GestureClock.LEAD) < 0.01, "the next strike lands as fast")
	clock.release()
	for step in range(120):
		clock.tick(1.0 / 240.0)
	check(not clock.active(), "click released: back to rest")
	# --- L'horloge : un travail du monde ---
	hits.clear()
	var times := []
	var work := GestureClock.new()
	work.impact.connect(func(_clip: String) -> void: times.append(work._time))
	var time := 0.0
	while time < 2.6:
		time += 1.0 / 60.0
		work.drive("coup_hache", time, plan3.first, plan3.period)
		work.tick(1.0 / 60.0)
	var on_time := times.size() == int(plan3.count)
	for index in range(times.size()):
		on_time = on_time and absf(float(times[index]) - (float(plan3.first) + index * float(plan3.period))) < 0.02
	check(on_time and int(plan3.count) == 3, "a work of 2.6 s with the axe: 3 impacts, at their moments (%s)" % str(times))
	var phases := []
	var sample := 0.0
	while sample < float(plan3.first):
		work.drive("coup_hache", sample, plan3.first, plan3.period)
		if not work.phase in phases:
			phases.append(work.phase)
		sample += 0.01
	check(phases == [GestureClock.ENTREE, GestureClock.FRAPPE], "each strike: the swing, then the strike")
	for step in range(200):
		work.tick(1.0 / 60.0)
	check(not work.active(), "work done: the gesture comes back to rest")
	# --- Le corps ---
	var model := CharacterModel.build("boy14", "light")
	root.add_child(model)
	var rig: RefCounted = CharacterRig.new()
	rig.setup(model)
	rig.update(0.1, 0.0)
	var held := GestureClock.new()
	held.clip = "coup_hache"
	held.part = "coup_hache"
	held.u = float(Animations.CLIPS.coup_hache.arme)
	held.weight = 1.0
	rig.set_strike(held, "G", false)
	rig.update(0.016, 0.0)
	check(bent(rig, "Bras.G") > 1.5 and bent(rig, "Bras.D") > 0.8, "axe raised: both arms up (%.2f and %.2f rad)" % [bent(rig, "Bras.G"), bent(rig, "Bras.D")])
	rig.set_strike(held, "G", true)
	rig.update(0.016, 0.0)
	check(bent(rig, "Bras.G") > 1.5 and bent(rig, "Bras.D") < 0.3, "the other hand busy: the strike with one arm")
	held.weight = 0.0
	rig.set_strike(held, "G", false)
	var body_hits := []
	rig.impact.connect(func(gesture: String, side: String) -> void: body_hits.append([gesture, side]))
	rig.play("coup_hache", "G")
	for step in range(80):
		rig.update(1.0 / 60.0, 0.0)
	check(body_hits == [["coup_hache", "G"]], "a gesture played by a body announces its impact too")
	# --- 0.0.8.74 : manger (la main reste à la bouche), la tête suit le regard, le coup vise ce qu'on regarde ---
	rig.eating = true
	for step in range(60):
		rig.update(1.0 / 60.0, 0.0)
	var at_mouth := bent(rig, "AvantBras.G")
	for step in range(240):
		rig.update(1.0 / 60.0, 0.0)
	check(at_mouth > 1.5 and bent(rig, "AvantBras.G") > 1.5 and bent(rig, "AvantBras.D") < 0.5, "eating: the left hand goes to the mouth and stays there (%.2f rad, 4 s later %.2f)" % [at_mouth, bent(rig, "AvantBras.G")])
	rig.eating = false
	for step in range(60):
		rig.update(1.0 / 60.0, 0.0)
	check(bent(rig, "AvantBras.G") < 0.5, "no longer eating: the arm comes down")
	var head := func() -> float: return (rig.skeleton.get_bone_global_pose(rig.skeleton.find_bone("Tete")).basis * Vector3.UP).normalized().dot(Vector3.UP)
	var level: float = head.call()
	rig.aim_pitch = deg_to_rad(-60.0)
	rig.update(1.0 / 60.0, 0.0)
	var nodding: float = head.call()
	check(level > 0.99 and nodding < 0.9, "the head follows the look (looking down: it tilts, %.2f then %.2f)" % [level, nodding])
	var hand_height := func(pitch: float) -> float:
		rig.aim_pitch = deg_to_rad(pitch)
		rig.update(1.0 / 60.0, 0.0)
		return rig.skeleton.get_bone_global_pose(rig.skeleton.find_bone("Main.G")).origin.y
	held.clip = "coup_pioche"
	held.part = "coup_pioche"
	held.u = float(Animations.CLIPS.coup_pioche.impacts[0])
	held.weight = 1.0
	rig.set_strike(held, "G", false)
	var natural: float = hand_height.call(float(Animations.CLIPS.coup_pioche.vise))
	var no_lean: bool = is_zero_approx(rig.aim_lean())
	var high: float = hand_height.call(25.0)
	var low: float = hand_height.call(-85.0)
	check(no_lean and high > natural + 0.25 and low < natural - 0.1, "a strike aims where one looks: hands higher when looking up, lower when looking down (%.2f, %.2f, %.2f m)" % [low, natural, high])
	held.weight = 0.0
	rig.set_strike(held, "G", false)
	check(is_zero_approx(rig.aim_lean()), "no strike: the body does not lean")
	rig.aim_pitch = 0.0
	# --- 0.0.8.75 : gestes de fabrication et prendre / ranger : leur moment est noté, sans en faire des coups ---
	var noted := ["prendre_poche", "prendre_sac", "prendre_main", "manger", "tailler", "fendre", "ecorcer", "ficeler", "tresser", "nouer"]
	check(noted.all(func(name: String) -> bool: return (Animations.CLIPS[name].get("impacts", []) as Array).size() == 1 and not GestureClock.is_strike(name)), "crafting and fetching gestures note their moment (and are not strikes)")
	check(CharacterRig.CRAFT_CLIPS.ecorcer == "ecorcer" and pose_gap(CharacterRig.pose_at(CharacterRig.clip("ecorcer"), 0.25)[0], CharacterRig.pose_at(CharacterRig.clip("fendre"), 0.25)[0]) > 0.2, "peeling bark has its own gesture")
	var knap_up: Dictionary = CharacterRig.pose_at(CharacterRig.clip("tailler"), 0.55)[0]
	var knap_hit: Dictionary = CharacterRig.pose_at(CharacterRig.clip("tailler"), 0.78)[0]
	check((knap_up["Bras.D"] as Quaternion).angle_to(knap_hit["Bras.D"]) > 0.3 and (knap_up["Bras.G"] as Quaternion).angle_to(knap_hit["Bras.G"]) < 0.01, "knapping: the left hand holds the stone, the right hand strikes")
	body_hits.clear()
	rig.crafting = "tailler"
	for step in range(132):
		rig.update(1.0 / 120.0, 0.0)
	rig.crafting = ""
	check(body_hits == [["tailler", "D"], ["tailler", "D"]], "a body crafting announces each moment (%s)" % str(body_hits))
	for step in range(60):
		rig.update(1.0 / 60.0, 0.0)
	model.queue_free()
	# --- Dans le jeu ---
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await frames(60)
	world.player.set_physics_process(false)
	world.player.body_key = ""
	world.player.character = "boy14"
	world.player.sync_body()
	world.set_game_mode(Inventory.SURVIVAL)
	var hand: Node3D = world.player.hand_view
	var other: Node3D = world.player.right_hand_view
	hand.set_process(false)
	other.set_process(false)
	give(world, "hache_pierre")
	await frames(3)
	advance(world, 0.5)
	check(world.player.strike_clip(true) == "coup_hache" and world.player.strike_clip(false) == "coup_hache" and world.player.two_hands_free(), "an axe in the left hand: axe strikes, the right hand free")
	var game_hits := []
	world.player.gesture_impact.connect(func(clip: String, side: String) -> void: game_hits.append([clip, side]))
	# Un travail de 2,6 s (3 coups de hache), suivi image par image.
	var work_time := 0.0
	var notches := []
	var joined := 0.0
	var moved := 0.0
	var done := false
	var before_debris: int = world.get_children().filter(func(node: Node) -> bool: return node is CPUParticles3D).size()
	while not done and work_time < 5.0:
		work_time += 1.0 / 60.0
		var result: Array = world._strike_progress(work_time - 1.0 / 60.0, work_time, 2.6, true, world.player.global_position + Vector3(0.0, 1.0, -1.0))
		done = result[0]
		if notches.is_empty() or not is_equal_approx(float(notches[-1]), float(result[1])):
			notches.append(float(result[1]))
		advance(world, 1.0 / 60.0, 1.0 / 60.0)
		moved = maxf(moved, hand.position.distance_to(hand.rest))
		joined = maxf(joined, other.position.distance_to(other.rest))
	check(done and absf(work_time - 2.6) < 0.03 and notches.size() == 4 and is_equal_approx(float(notches[1]), 1.0 / 3.0), "in the world: the work ends on the 3rd strike after 2.6 s, the ring moves by notches (%s)" % str(notches))
	check(game_hits == [["coup_hache", "G"], ["coup_hache", "G"], ["coup_hache", "G"]], "the player announces each impact (%d)" % game_hits.size())
	var chips: Array = world.get_children().filter(func(node: Node) -> bool: return node is CPUParticles3D)
	check(chips.size() >= before_debris + 3, "chips fly at each impact (%d)" % chips.size())
	check(moved > 0.15 and joined > 0.15, "first person: the axe swings, the free right hand comes onto the handle (%.2f m, %.2f m)" % [moved, joined])
	advance(world, 1.5)
	check(hand.position.is_equal_approx(hand.rest) and other.position.is_equal_approx(other.rest) and not hand.clock.active(), "then both hands are back in place")
	# La main droite porte quelque chose : le coup d'une seule main.
	give(world, "hache_pierre", "caillou")
	await frames(3)
	advance(world, 0.5)
	check(not world.player.two_hands_free(), "a pebble in the right hand")
	hand.strike("coup_hache", 0.3)
	var stayed := true
	for step in range(30):
		advance(world, 1.0 / 60.0, 1.0 / 60.0)
		stayed = stayed and other.position.is_equal_approx(other.rest)
	check(stayed and hand.clock.active(), "the right hand keeps its pebble: it does not come onto the handle")
	hand.clock.release()
	advance(world, 1.0)
	# À mains nues : creuser (une main), casser du bois (les deux, en miroir).
	give(world, "")
	await frames(3)
	advance(world, 0.5)
	check(world.player.strike_clip(false) == "creuser_main" and world.player.strike_clip(true) == "casser_main", "bare hands: scratching the ground, breaking wood")
	world.player._break_once()
	advance(world, GestureClock.LEAD)
	check(hand.pose_value("griffe") > 0.2 and hand.position.distance_to(hand.rest) > 0.1 and other.position.is_equal_approx(other.rest), "digging by hand: the left hand claws forward, alone")
	hand.clock.release()
	advance(world, 1.0)
	hand.clock.drive("casser_main", 0.4, 0.5, 1.0)
	advance(world, 1.0 / 60.0, 1.0 / 60.0)
	advance(world, 1.0 / 60.0, 1.0 / 60.0)
	check(other.position.distance_to(other.rest) > 0.1 and absf(other.position.x + hand.position.x) < 0.02, "breaking wood by hand: both hands, mirrored")
	advance(world, 1.5)
	# La pioche de fer du Créatif suit le même coup.
	world.set_game_mode(Inventory.CREATIVE)
	world.player.selected_type = world.PICKAXE
	var pick_rest: Transform3D = world.player.pickaxe.transform
	world.player._break_once()
	advance(world, GestureClock.LEAD)
	check(world.player.strike_clip() == "coup_pioche" and world.player.pickaxe.position.distance_to(pick_rest.origin) > 0.1 and other.position.is_equal_approx(other.rest), "Creative: the iron pickaxe strikes (the right hand stays)")
	hand.clock.release()
	advance(world, 1.5)
	check(world.player.pickaxe.transform.is_equal_approx(pick_rest), "and comes back to its place")
	# 0.0.8.74 : poser et ramasser : la main part, touche (impact annoncé), revient ; le clic droit maintenu repose.
	world.set_game_mode(Inventory.SURVIVAL)
	give(world, "")
	await frames(3)
	advance(world, 0.5)
	game_hits.clear()
	hand.place(0.25)
	advance(world, GestureClock.LEAD + 1.0 / 120.0)
	check(game_hits == [["poser", "G"]] and float(hand._pose_goal.get("ouverte", 0.0)) > 0.6 and hand.position.distance_to(hand.rest) > 0.15, "placing: the open hand touches %.2f s after the click" % GestureClock.LEAD)
	advance(world, 0.25 - GestureClock.LEAD - 1.0 / 120.0)
	var raised: bool = hand.clock.part == "poser_relance" and hand.clock.phase in [GestureClock.RELANCE, GestureClock.TENUE]
	hand.place(0.25)
	advance(world, GestureClock.LEAD + 1.0 / 120.0)
	check(raised and game_hits.size() == 2, "right click held: the hand comes back up, then places again at the pace of the game (%d)" % game_hits.size())
	hand.clock.release()
	advance(world, 1.0)
	check(hand.position.is_equal_approx(hand.rest) and not hand.clock.active(), "released: the hand comes back")
	game_hits.clear()
	hand.grab()
	advance(world, GestureClock.LEAD + 1.0 / 120.0)
	var down: float = hand.position.y - hand.rest.y
	check(game_hits == [["ramasser", "G"]] and down < -0.05, "picking up: the hand goes down and touches (%.2f m)" % down)
	advance(world, 0.1)
	check(float(hand._pose_goal.get("prise", 0.0)) > 0.8, "then closes on the object")
	advance(world, 1.0)
	check(game_hits.size() == 1 and not hand.clock.active(), "one gesture, one impact")
	# 0.0.8.75 : prendre ou ranger : le moment où la main arrive à la poche est annoncé.
	game_hits.clear()
	hand.fetch("poche")
	advance(world, 0.1)
	var early := game_hits.size()
	advance(world, 0.1)
	check(early == 0 and game_hits == [["prendre", "G"]], "fetching from a pocket: announced when the hand gets there")
	advance(world, 0.5)
	# Manger : chaque bouchée est annoncée (le fruit touche la bouche).
	game_hits.clear()
	for step in range(101):
		hand.eat(step / 100.0)
	check(hand.eating and game_hits.size() >= 3 and game_hits.all(func(hit: Array) -> bool: return hit == ["manger", "G"]), "eating: each bite is announced (%d)" % game_hits.size())
	world.player.camera.rotation.x = -0.5
	world.player._update_rigs(1.0 / 60.0)
	check(world.player.shadow_rig.eating and is_equal_approx(world.player.shadow_rig.aim_pitch, -0.5), "the player's body eats too and knows where one looks")
	hand.eat(0.0)
	world.player.camera.rotation.x = 0.0
	# Le corps du joueur montre le même instant.
	world.set_game_mode(Inventory.SURVIVAL)
	give(world, "hache_pierre")
	await frames(3)
	advance(world, 0.5)
	hand.clock.drive("coup_hache", 0.3, 0.5, 1.0)
	world.player._update_rigs(1.0 / 60.0)
	check(world.player.shadow_rig.strike_part == "coup_hache" and is_equal_approx(world.player.shadow_rig.strike_u, hand.clock.u) and world.player.shadow_rig.strike_side == "G", "the player's body shows the same moment of the strike")
	world.queue_free()
	await frames(2)
	print("RESULT: %d animations checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
