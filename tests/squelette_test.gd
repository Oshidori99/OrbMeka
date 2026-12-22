extends SceneTree
# 0.0.8.54 (lot C1, #224, #225, #230, demandes de l'utilisateur) : squelette des personnages humains et leurs gestes
# (character_rig.gd ; squelettes faits par sources_blender/personnages/equiper_personnages.py) :
# - les 4 personnages humains ont leurs 19 os ; les animaux (0.0.8.56) : corps et tête, ils se dandinent en marchant ;
# - objet tenu : l'avant-bras se lève ; geste « frapper » : le bras monte haut ; en marchant, les jambes se balancent ;
# - le joueur : le corps entier (vu de dos ou de face) tient l'objet choisi, ombre seule à la première personne.
const CharacterModel = preload("res://scripts/player/character_model.gd")
const CharacterRig = preload("res://scripts/player/character_rig.gd")
const Animations = preload("res://scripts/player/character_animations.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const BONES := ["Bassin", "Dos", "Poitrine", "Cou", "Tete", "Epaule.G", "Bras.G", "AvantBras.G", "Main.G", "Epaule.D", "Bras.D", "AvantBras.D", "Main.D", "Cuisse.G", "Jambe.G", "Pied.G", "Cuisse.D", "Jambe.D", "Pied.D"]
var checks := 0
var failures := 0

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

# Angle (radians) entre la pose d'un os et sa pose de repos.
func bent(rig: RefCounted, bone_name: String) -> float:
	var bone: int = rig.skeleton.find_bone(bone_name)
	var rest: Quaternion = rig.skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
	return rest.angle_to(rig.skeleton.get_bone_pose_rotation(bone))

func _run() -> void:
	# 0.0.8.87 : l'Homme et la Femme aussi (faits dans Blender, avec leur squelette).
	for id in ["boy9", "girl9", "boy14", "girl14", "man", "woman"]:
		var model := CharacterModel.build(id, "light")
		root.add_child(model)
		var rig: RefCounted = CharacterRig.new()
		var ready: bool = rig.setup(model)
		check(ready and BONES.all(func(name: String) -> bool: return rig.has_bone(name)), "%s: a skeleton with its 19 bones" % id)
		# 0.0.8.87 (signalé par l'utilisateur : avec l'Homme, l'arme en main ne se voyait pas : pas de squelette, l'objet
		# était jeté) : chaque humain tient vraiment ce qu'on lui donne, dans chaque main.
		for tag in ["G", "D"]:
			var probe := Node3D.new()
			rig.hold(tag, probe)
			check(is_instance_valid(probe) and rig.held_node(tag) == probe and probe.is_inside_tree(), "%s: an object given to hand %s is held in it" % [id, tag])
		model.queue_free()
	# 0.0.8.56 (lot C2) : les animaux : un corps et une tête (la tortue : son corps seulement) ; en marchant, il se
	# dandine et sautille, la tête hoche.
	for id in ["fox", "rabbit", "squirrel", "cat", "turtle"]:
		var beast := CharacterModel.build(id, "")
		root.add_child(beast)
		var beast_rig: RefCounted = CharacterRig.new()
		var has_rig: bool = beast_rig.setup(beast)
		check(has_rig and beast_rig.animal and beast_rig.has_bone("Corps") and beast_rig.has_bone("Tete"), "%s: an animal skeleton (body, head)" % id)
		# 0.0.8.60 (lot X3) : leurs pattes (une par côté, ou quatre) et leur queue (en chaîne pour les longues).
		var paw: String = "Patte.G" if beast_rig.has_bone("Patte.G") else "PatteAvant.G"
		var chain: bool = id in ["fox", "squirrel", "cat"]
		check(beast_rig.has_bone(paw) and beast_rig.has_bone(paw.replace(".G", ".D")) and beast_rig.has_bone("Queue1") and (not chain or beast_rig.has_bone("Queue3")) and (id == "turtle" or beast_rig.has_bone("Bras.G")), "%s: paws, %s" % [id, "a tail in three bones, hands" if chain else ("a tail" if id == "turtle" else "a tail, hands")])
		var sways := []
		var paws := []
		var tails := []
		for step in range(30):
			beast_rig.update(0.05, 3.0)
			sways.append(bent(beast_rig, "Corps"))
			paws.append(bent(beast_rig, paw))
			tails.append(bent(beast_rig, "Queue1"))
		check(sways.max() > 0.08 and paws.max() > 0.25 and tails.max() > 0.08, "%s walking: it waddles (%.2f rad), a paw steps (%.2f rad), the tail wags (%.2f rad)" % [id, sways.max(), paws.max(), tails.max()])
		beast.queue_free()
	var boy := CharacterModel.build("boy14", "light")
	root.add_child(boy)
	var rig: RefCounted = CharacterRig.new()
	rig.setup(boy)
	rig.update(0.1, 0.0)
	var resting: float = bent(rig, "AvantBras.D")
	var item := Node3D.new()
	rig.hold("D", item)
	for step in range(10):
		rig.update(0.05, 0.0)
	check(rig.held_node("D") == item and bent(rig, "AvantBras.D") > resting + 0.5, "holding something: it is in the right hand, the forearm raised (%.2f rad)" % bent(rig, "AvantBras.D"))
	var holding_arm: float = bent(rig, "Bras.D")
	# 0.0.8.67 : le coup de hache (élan, impact, retour) : à la fin de l'élan, le bras est levé haut.
	rig.play("coup_hache")
	rig.update(0.37, 0.0)
	check(bent(rig, "Bras.D") > holding_arm + 1.0, "« coup_hache » gesture: the arm goes up high (%.2f rad)" % bent(rig, "Bras.D"))
	for step in range(20):
		rig.update(0.05, 0.0)
	check(absf(bent(rig, "Bras.D") - holding_arm) < 0.05, "the gesture ends: back to holding")
	var legs := []
	for step in range(30):
		rig.update(0.05, 4.0)
		legs.append(bent(rig, "Cuisse.G"))
	check(legs.max() > 0.3 and legs.min() < 0.15, "walking: the legs swing (%.2f to %.2f rad)" % [legs.min(), legs.max()])
	boy.queue_free()
	# 0.0.8.59 (lot X2) : animations préparées dans Blender (character_animations.gd).
	check(Animations.CLIPS.size() >= 19 and ["marche", "course", "baisse", "enjambe", "frapper", "prendre_sac", "tailler"].all(func(name: String) -> bool: return Animations.CLIPS.has(name)), "%d animations made in Blender" % Animations.CLIPS.size())
	var fresh := CharacterModel.build("boy14", "light")
	root.add_child(fresh)
	var anim: RefCounted = CharacterRig.new()
	anim.setup(fresh)
	anim.crouching = true
	for step in range(20):
		anim.update(0.05, 0.0)
	check(anim.root_offset.y < -0.25 and bent(anim, "Jambe.G") > 1.6, "crouching: the hips go down (%.2f m), the knees bend (%.2f rad)" % [anim.root_offset.y, bent(anim, "Jambe.G")])
	anim.crouching = false
	for step in range(20):
		anim.update(0.05, 0.0)
	check(absf(anim.root_offset.y) < 0.01, "standing up again")
	var walk_knee := 0.0
	for step in range(40):
		anim.update(0.05, 4.0)
		walk_knee = maxf(walk_knee, bent(anim, "Jambe.G"))
	anim.running = true
	var run_knee := 0.0
	for step in range(40):
		anim.update(0.05, 8.0)
		run_knee = maxf(run_knee, bent(anim, "Jambe.G"))
	check(run_knee > walk_knee + 0.4, "running: the knees bend more than walking (%.2f against %.2f rad)" % [run_knee, walk_knee])
	anim.running = false
	for step in range(30):
		anim.update(0.05, 0.0)
	anim.play_step("G")
	var lifted := 0.0
	for step in range(10):
		anim.update(0.05, 0.0)
		lifted = maxf(lifted, bent(anim, "Cuisse.G"))
	check(lifted > 1.0, "stepping over: the thigh goes up (%.2f rad)" % lifted)
	anim.crafting = "tailler"
	var striking := []
	for step in range(30):
		anim.update(0.05, 0.0)
		striking.append(bent(anim, "AvantBras.G"))
	check(bent(anim, "AvantBras.D") > 1.2 and striking.max() - striking.min() > 0.3, "crafting (cutting): the right hand holds the stone up, the left one strikes (%.2f to %.2f rad)" % [striking.min(), striking.max()])
	anim.crafting = ""
	for step in range(30):
		anim.update(0.05, 0.0)
	anim.play("fetch:poche", "G")
	anim.play_after("fetch:sac", "G")
	var seen_gestures := []
	for step in range(24):
		if not anim.gesture in seen_gestures:
			seen_gestures.append(anim.gesture)
		anim.update(0.05, 0.0)
	check(seen_gestures.slice(0, 2) == ["fetch:poche", "fetch:sac"], "stowing then taking: two gestures in a row (%s)" % str(seen_gestures))
	anim.play("dig", "G")
	# 0.0.8.67 : creuser à la main (au moment de l'impact : le bras gauche tendu devant, vers le sol).
	anim.update(0.25, 0.0)
	check(bent(anim, "Bras.G") > 0.5 and bent(anim, "Bras.D") < 0.3, "a gesture of the left hand: the left arm reaches out, not the right one (%.2f, %.2f rad)" % [bent(anim, "Bras.G"), bent(anim, "Bras.D")])
	fresh.queue_free()
	var legs_model := CharacterModel.build("boy14", "light", true)
	root.add_child(legs_model)
	var legs_rig: RefCounted = CharacterRig.new()
	legs_rig.setup(legs_model)
	legs_rig.legs_only = true
	var legs_swing := 0.0
	for step in range(30):
		legs_rig.update(0.05, 4.0)
		legs_swing = maxf(legs_swing, bent(legs_rig, "Cuisse.G"))
	check(legs_swing > 0.3 and bent(legs_rig, "Bras.G") < 0.01 and bent(legs_rig, "Poitrine") < 0.01, "first-person body: the legs walk, nothing else moves")
	legs_model.queue_free()
	# Le joueur : l'objet choisi dans la main du corps entier.
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await frames(60)
	world.player.set_physics_process(false)
	world.player.body_key = ""
	world.player.character = "boy14"
	world.player.sync_body()
	check(world.player.shadow_rig != null and world.player.body_rig != null, "the player's body and its whole copy have their skeletons")
	world.inventory.set_mode(Inventory.CREATIVE)
	world.inventory._store().bar[0] = {"objet": "hache_pierre", "pile": [Inventory.CATALOG_MODELS.hache_pierre.duplicate()]}
	world.inventory.select(0)
	world.inventory.changed.emit()
	await frames(3)
	# 0.0.8.57 : l'objet choisi est dans la main gauche.
	var held: Node3D = world.player.shadow_rig.held_node("G")
	world.player.set_view("back")
	var seen: MeshInstance3D = world.player.shadow_rig.held_node("G")
	check(held != null and seen != null and seen.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and world.player.shadow_rig.held_node("D") == null, "seen from behind: the axe is in the character's left hand")
	world.player.set_view("first")
	var first: MeshInstance3D = world.player.shadow_rig.held_node("G")
	check(first != null and first.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and world.player.body_rig.held_node("G") == null, "first person: only its shadow (the game's hand holds it)")
	world.player.hand_view.dig()
	# 0.0.8.67 : un coup : le corps montre le même instant que la main.
	world.player._update_rigs(0.0)
	check(world.player.shadow_rig.strike_part == "creuser_main" and world.player.shadow_rig.strike_side == "G", "the hand's gesture is played by the body too")
	world.queue_free()
	await frames(2)
	print("RESULT: %d skeleton checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
