extends RefCounted
# 0.0.8.54 (lot C1, #224, #225, #230, demandes de l'utilisateur) : les bras (et les jambes) des personnages qui bougent,
# et l'objet tenu dans leurs mains, vus de dos, de face, dans leur ombre et dans la vitrine de l'accueil.
# Squelette des modèles humains (sources_blender/personnages/equiper_personnages.py) : Bassin, Dos, Poitrine, Cou, Tete ;
# Epaule, Bras, AvantBras, Main ; Cuisse, Jambe, Pied (.G : gauche du personnage, .D : droite).
# 0.0.8.59 (lot X2, demandes de l'utilisateur) : les humains jouent de vraies animations, préparées dans Blender
# (sources_blender/personnages/animer_personnages.py → character_animations.gd) : pour chaque os, sa rotation par rapport
# à son parent dans les axes du personnage (E) ; sa pose = rotation de repos × (repos global⁻¹ × E × repos global). Les
# animations sont mêlées par couches, chaque image :
# - debout : respirer (repos) ; marcher, courir (selon la vitesse ; « running ») ; se baisser (« crouching », les jambes
#   gardent un peu de la marche) ; enjamber (play_step) ;
# - objet tenu : l'avant-bras levé (« tenir », ou « tenir_deux » pour un objet porté à deux mains) ;
# - fabrication (O + F, « crafting ») : le geste de l'action, en boucle ;
# - gestes de la main du jeu (même côté) : frapper, poser, ramasser, manger, prendre dans une poche, le sac ou l'autre
#   main (et ranger avant de prendre : queue).
# Le déplacement du bassin (se baisser, rebonds) est mis à l'échelle de la longueur des jambes du personnage.
# « legs_only » : seulement les jambes et le bassin (corps vu à la première personne : il n'a ni bras ni tête).
# Animaux (0.0.8.56) : se dandinent par code (update_animal).
const Animations = preload("res://scripts/player/character_animations.gd")
const ARM_BONES := ["Epaule", "Bras", "AvantBras", "Main"]
const LEG_BONES := ["Cuisse", "Jambe", "Pied"]
# Gestes de la main du jeu (first_person_hand.gd) → clips. « fetch:<place> » : prendre (ou ranger) dans une poche, le
# sac, l'autre main.
const GESTURE_CLIPS := {"dig": "creuser_main", "place": "poser", "grab": "ramasser", "eat": "manger", "fetch": "prendre_poche", "fetch:poche": "prendre_poche", "fetch:sac": "prendre_sac", "fetch:main": "prendre_main"}
# Fabrication (crafting_ui.gd, action choisie) → geste en boucle.
const CRAFT_CLIPS := {"tailler": "tailler", "fendre": "fendre", "ecorcer": "ecorcer", "assembler": "ficeler", "ficeler": "ficeler", "relier": "ficeler", "torche": "ficeler", "tresser": "tresser", "detresser": "tresser", "nouer": "nouer", "defaire": "nouer", "archet": "nouer", "pelote": "nouer", "balle_fibres": "nouer", "feu": "nouer", "epieu": "ecorcer", "gourdin": "ecorcer"}
# Un cycle de marche (deux pas) par 1 / WALK_STEPS seconde à pleine vitesse ; au-delà de RUN_AUTO_SPEED (m/s), on court
# (vitrine de l'accueil : sans touche Courir).
const WALK_STEPS := 1.9
const RUN_AUTO_SPEED := 6.5
# Se baisser : les jambes gardent cette part de la marche.
const CROUCH_WALK := 0.45

var skeleton: Skeleton3D
var _ids := {}
var _rest := {}
var _global_rest := {}
var _hands := {}
var holding := {"G": false, "D": false}
var both_hands := false
var gesture := ""
var gesture_time := 0.0
var gesture_side := "D"
var running := false
var crouching := false
var legs_only := false
var crafting := ""
# Déplacement actuel du bassin (repère du squelette, m) : le corps de la première personne en tient compte.
var root_offset := Vector3.ZERO
var _phase := 0.0
var _walk := 0.0
var _run := 0.0
var _crouch := 0.0
var _idle := 0.0
var _hold_weight := {"G": 0.0, "D": 0.0}
var _both_weight := 0.0
var _craft := 0.0
var _craft_clip := ""
var _craft_time := 0.0
var _gesture_clip := ""
var _queue: Array = []
var _step_time := -1.0
var _step_side := "G"
var _leg_scale := 1.0
var _root_bone := ""
var _root_rest := Vector3.ZERO
# 0.0.8.67 (demandes de l'utilisateur) : les coups (hache, pioche, creuser et casser à la main), avec leur élan, leur
# impact et leur retour. Le joueur donne à chaque image l'instant du coup en cours (set_strike, depuis l'horloge de sa
# main : gesture_clock.gd) : le corps montre le même instant que la main de la première personne. « strike_solo » :
# l'autre main porte quelque chose, le coup se fait d'une seule main (l'autre bras garde sa pose).
# Un geste joué par play (les autres personnages, plus tard) envoie « impact » au moment exact de son choc.
signal impact(gesture: String, side: String)
const ARM_NAMES := ["Epaule", "Bras", "AvantBras", "Main"]
var strike_part := ""
var strike_u := 0.0
var strike_from := ""
var strike_from_u := 0.0
var strike_blend := 1.0
var strike_weight := 0.0
var strike_side := "G"
var strike_solo := false
# 0.0.8.69 : nombre de pas posés depuis le début (un de plus à chaque pied qui touche le sol).
var footfalls := 0
# 0.0.8.74 : le regard (hauteur, en radians ; positif : vers le haut). La tête le suit, et pendant un coup le buste et
# les bras se penchent de la différence avec la hauteur où le geste touche (« vise » du clip) : le corps vise ce
# qu'on casse, au sol comme en hauteur.
var aim_pitch := 0.0
const AIM_HEAD := {"Cou": 0.25, "Tete": 0.35}
const AIM_BODY := {"Dos": 0.2, "Poitrine": 0.15}
const AIM_ARM := 0.5
const AIM_DOWN := deg_to_rad(40.0)
const AIM_UP := deg_to_rad(55.0)
# Manger : tant que « eating » est vrai, la main (eat_side) reste à la bouche et la tête mâche (le clip « manger », tenu).
var eating := false
var eat_side := "G"
var _eat := 0.0
var _eat_time := 0.0

# Penche un os (rotation dans les axes du personnage, X vers sa gauche : positif = vers le bas).
static func _pitch(pose: Dictionary, bone: String, angle: float) -> void:
	pose[bone] = Quaternion(Vector3.RIGHT, angle) * (pose.get(bone, Quaternion.IDENTITY) as Quaternion)

# De combien le coup en cours doit se pencher (radians, positif : vers le haut) pour toucher là où on regarde.
func aim_lean() -> float:
	var data: Dictionary = Animations.CLIPS.get(strike_part.trim_suffix("_relance"), {})
	if not data.has("vise"):
		return 0.0
	return clampf(aim_pitch - deg_to_rad(float(data.vise)), -AIM_DOWN, AIM_UP) * strike_weight

func set_strike(clock: RefCounted, side: String, solo: bool) -> void:
	strike_part = clock.part
	strike_u = clock.u
	strike_from = clock.from_part
	strike_from_u = clock.from_u
	strike_blend = clock.blend
	strike_weight = clock.weight
	strike_side = side
	strike_solo = solo

# La pose du coup en cours ([{os: rotation}, déplacement du bassin]) ; à une main : sans l'autre bras.
func _strike_pose() -> Array:
	var now := pose_at(clip(strike_part, strike_side), strike_u)
	var moved: Dictionary = now[0]
	var moved_root: Vector3 = now[1]
	if strike_blend < 1.0 and strike_from != "":
		var before := pose_at(clip(strike_from, strike_side), strike_from_u)
		var t := smoothstep(0.0, 1.0, strike_blend)
		var mixed := {}
		for bone: String in moved:
			mixed[bone] = (before[0].get(bone, Quaternion.IDENTITY) as Quaternion).slerp(moved[bone], t)
		for bone: String in before[0]:
			if not mixed.has(bone):
				mixed[bone] = (before[0][bone] as Quaternion).slerp(Quaternion.IDENTITY, t)
		moved = mixed
		moved_root = (before[1] as Vector3).lerp(moved_root, t)
	if strike_solo:
		var other := ".D" if strike_side == "G" else ".G"
		for part: String in ARM_NAMES:
			moved.erase(part + other)
	return [moved, moved_root]

static func find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for child in node.get_children():
		var found := find_skeleton(child)
		if found != null:
			return found
	return null

# --- 0.0.9.36 (#364) : un geste avec un animal (animal_gesture.gd) : le corps s'accroupit (clip « caresser » ou
# « tendre »), puis le bras gauche va vraiment au point touché (monde) : épaule et coude pliés pour que la paume y soit. ---
var reach_clip := ""
var reach_u := 0.0
var reach_weight := 0.0
# 1 : un petit animal, on se baisse vers lui ; 0 : un grand (le renard), on tourne l'épaule, la tête reste à côté de la sienne.
var reach_low := 1.0
var reach_point := Vector3.ZERO
var reach_fingers := Vector3.FORWARD
var reach_normal := Vector3.UP
# Du poignet à la paume (m, bras d'un adulte : avant-bras de 25 cm), le long de la main et vers sa paume.
const PALM_ALONG := 0.075
const PALM_DEPTH := 0.022
const ELBOW_OUT := Vector3(0.55, -0.65, -0.5)

func reach(clip_name: String, at: float, weight: float, point: Vector3, fingers: Vector3, normal: Vector3, tall := 0.35) -> void:
	reach_low = clampf(remap(tall, 0.42, 0.6, 1.0, 0.0), 0.0, 1.0)
	reach_clip = clip_name
	reach_u = at
	reach_weight = weight
	reach_point = point
	reach_fingers = fingers
	reach_normal = normal

func _turn_bone(bone: int, rotation: Quaternion) -> void:
	var parent := skeleton.get_bone_parent(bone)
	var above := skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
	skeleton.set_bone_pose_rotation(bone, above.inverse() * rotation)

func _swing_bone(bone: int, from: Vector3, to: Vector3) -> void:
	if from.length() < 0.001 or to.length() < 0.001:
		return
	var now := skeleton.get_bone_global_pose(bone).basis.get_rotation_quaternion()
	_turn_bone(bone, Quaternion(from.normalized(), to.normalized()) * now)

# Où doit aller le poignet gauche (repère du squelette) pour que la paume touche le point.
func _reach_wrist(size: float) -> Vector3:
	var into := skeleton.global_transform.affine_inverse()
	var y := (into.basis * reach_fingers).normalized()
	var z := (into.basis * reach_normal).normalized()
	z = (z - y * z.dot(y)).normalized()
	return into * reach_point - y * PALM_ALONG * size + z * PALM_DEPTH * size

# [de l'épaule au poignet voulu, longueur du bras, taille du bras] ; [] : pas de bras.
func _reach_span() -> Array:
	if not _ids.has("Bras.G") or not _ids.has("AvantBras.G") or not _ids.has("Main.G") or not skeleton.is_inside_tree():
		return []
	var shoulder := skeleton.get_bone_global_pose(_ids["Bras.G"]).origin
	var elbow := skeleton.get_bone_global_pose(_ids["AvantBras.G"]).origin
	var b := elbow.distance_to(skeleton.get_bone_global_pose(_ids["Main.G"]).origin)
	return [_reach_wrist(b / 0.25) - shoulder, (shoulder.distance_to(elbow) + b) * 0.97]

# Un petit personnage a les bras courts : il se penche davantage (LEAN_MORE au plus), puis avance un peu vers l'animal.
const LEAN_MORE := deg_to_rad(46.0)
const LEAN_SPAN := 0.3
const STEP_MORE := 0.5
const TWIST_MORE := deg_to_rad(42.0)

func _reach_body(pose: Dictionary, root: Vector3) -> void:
	var span := _reach_span()
	if span.is_empty():
		return
	var missing := (span[0] as Vector3).length() - float(span[1])
	if missing <= 0.0:
		return
	var lean := LEAN_MORE * minf(missing / LEAN_SPAN, 1.0) * reach_weight * lerpf(0.15, 1.0, reach_low)
	var twist := TWIST_MORE * minf(missing / 0.15, 1.0) * reach_weight * lerpf(1.0, 0.45, reach_low) * -signf(skeleton.get_bone_global_pose(_ids["Bras.G"]).origin.x)
	for share: Array in [["Dos", 0.5], ["Poitrine", 0.5], ["Cou", -0.4], ["Tete", -0.4]]:
		pose[share[0]] = Quaternion(Vector3.UP, twist * float(share[1])) * (pose.get(share[0], Quaternion.IDENTITY) as Quaternion)
	_pitch(pose, "Dos", lean * 0.6)
	_pitch(pose, "Poitrine", lean * 0.4)
	_pitch(pose, "Cou", -lean * 0.35)
	_apply(pose, root)
	span = _reach_span()
	var gap: Vector3 = span[0]
	var room := float(span[1]) * float(span[1]) - gap.x * gap.x - gap.y * gap.y
	var ahead := gap.z - (sqrt(room) if room > 0.0 else 0.0)
	if ahead > 0.0:
		root.z += minf(ahead, STEP_MORE * lerpf(0.45, 1.0, reach_low)) / _leg_scale * reach_weight
		_apply(pose, root)

func _reach_arm(weight: float) -> void:
	if not _ids.has("Bras.G") or not _ids.has("AvantBras.G") or not _ids.has("Main.G") or not skeleton.is_inside_tree():
		return
	var upper: int = _ids["Bras.G"]
	var fore: int = _ids["AvantBras.G"]
	var hand: int = _ids["Main.G"]
	var into := skeleton.global_transform.affine_inverse()
	var shoulder := skeleton.get_bone_global_pose(upper).origin
	var elbow := skeleton.get_bone_global_pose(fore).origin
	var hand_pose := skeleton.get_bone_global_pose(hand)
	var a := shoulder.distance_to(elbow)
	var b := elbow.distance_to(hand_pose.origin)
	if a < 0.01 or b < 0.01:
		return
	var size := b / 0.25
	var y := (into.basis * reach_fingers).normalized()
	var z := (into.basis * reach_normal).normalized()
	z = (z - y * z.dot(y)).normalized()
	var wanted := Basis(y.cross(z), y, z).get_rotation_quaternion()
	var wrist := hand_pose.origin.lerp(_reach_wrist(size), weight)
	var line := wrist - shoulder
	var gap := clampf(line.length(), absf(a - b) + 0.01, (a + b) * 0.995)
	var along := line.normalized()
	wrist = shoulder + along * gap
	var side := (elbow - shoulder).normalized().lerp(ELBOW_OUT.normalized(), weight)
	side = side - along * side.dot(along)
	side = side.normalized() if side.length() > 0.01 else Vector3.DOWN
	var reach_a := (a * a - b * b + gap * gap) / (2.0 * gap)
	var bent := shoulder + along * reach_a + side * sqrt(maxf(a * a - reach_a * reach_a, 0.0))
	_swing_bone(upper, elbow - shoulder, bent - shoulder)
	var moved := skeleton.get_bone_global_pose(hand).origin
	var joint := skeleton.get_bone_global_pose(fore).origin
	_swing_bone(fore, moved - joint, wrist - joint)
	_turn_bone(hand, hand_pose.basis.get_rotation_quaternion().slerp(wanted, weight))

# Prépare le squelette d'un modèle (rend faux s'il n'en a pas : modèle simple, animal sans squelette).
func setup(model: Node) -> bool:
	skeleton = find_skeleton(model)
	if skeleton == null:
		return false
	for bone in range(skeleton.get_bone_count()):
		var bone_name := skeleton.get_bone_name(bone)
		_ids[bone_name] = bone
		_rest[bone_name] = skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
		_global_rest[bone_name] = skeleton.get_bone_global_rest(bone).basis.get_rotation_quaternion()
	for tag in ["G", "D"]:
		if _ids.has("Main." + tag):
			var hand := BoneAttachment3D.new()
			hand.name = "Main" + tag
			hand.bone_name = "Main." + tag
			skeleton.add_child(hand)
			_hands[tag] = hand
	# 0.0.8.56 (lot C2) : un animal (os Corps, Tete) : il se dandine en marchant (update_animal).
	# 0.0.8.60 : les animaux ont maintenant des « Bras » (leurs mains) : un animal, c'est un corps sans bassin.
	animal = _ids.has("Corps") and not _ids.has("Bassin")
	player = _own_player(model) if animal else null
	if player != null:
		_update_own(0.0)
	# L'os qui porte le déplacement : le bassin (humains), le corps (animaux).
	_root_bone = "Bassin" if _ids.has("Bassin") else ("Corps" if _ids.has("Corps") else "")
	if not _root_bone.is_empty():
		_root_rest = skeleton.get_bone_rest(_ids[_root_bone]).origin
	# Longueur des jambes (hanche → cheville) : les déplacements du bassin des animations y sont mis à l'échelle.
	if _ids.has("Cuisse.G") and _ids.has("Pied.G"):
		var hip := skeleton.get_bone_global_rest(_ids["Cuisse.G"]).origin
		var ankle := skeleton.get_bone_global_rest(_ids["Pied.G"]).origin
		_leg_scale = clampf(hip.distance_to(ankle) / Animations.LEG, 0.3, 3.0)
	return animal or (_ids.has("Bras.G") and _ids.has("Bras.D"))

var animal := false
# 0.0.9.35 (#388) : un personnage qui a ses propres animations (Nekoshi : le modèle du monde) : elles remplacent le
# dandinement ; à l'arrêt debout, couché s'il se baisse ; il marche, puis court en petits bonds.
var player: AnimationPlayer
const OWN_CLIPS := ["debout", "couche", "marche", "trot"]
const OWN_TROT_FROM := 2.2
const OWN_WALK := 0.9
const OWN_TROT := 3.6
var _own_clip := ""

func _own_player(model: Node) -> AnimationPlayer:
	var found: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	if found == null or not OWN_CLIPS.all(func(clip_name: String) -> bool: return found.has_animation(clip_name)):
		return null
	for clip_name: String in OWN_CLIPS:
		found.get_animation(clip_name).loop_mode = Animation.LOOP_LINEAR
	return found

func _update_own(speed: float) -> void:
	var wanted := "couche" if crouching else "debout"
	var rate := 1.0
	if speed > OWN_TROT_FROM:
		wanted = "trot"
		rate = clampf(speed / OWN_TROT, 0.8, 1.7)
	elif speed > 0.1:
		wanted = "marche"
		rate = clampf(speed / OWN_WALK, 0.6, 1.8)
	# 0.0.9.36 (#364) : Nekoshi caresse un ami : il se frotte à lui.
	elif reach_weight > 0.3 and player.has_animation("frotte"):
		wanted = "frotte"
		player.get_animation("frotte").loop_mode = Animation.LOOP_LINEAR
	if wanted != _own_clip:
		_own_clip = wanted
		player.play(wanted, 0.18)
	player.speed_scale = rate

# Animal (0.0.8.56 ; 0.0.8.60, lot X3 : animations de Blender, comme les humains) : à l'arrêt, il tourne la tête et la
# queue se balance ; en marchant, il se dandine, sautille, hoche la tête, ses pattes se lèvent l'une après l'autre (en
# diagonale à quatre pattes), ses mains se balancent et la queue remue (ses os en chaîne : les tranches restent jointes).
func update_animal(delta: float, speed: float) -> void:
	if player != null:
		_walk = move_toward(_walk, clampf(speed / 3.0, 0.0, 1.0), delta * 4.0)
		_update_own(speed)
		return
	_walk = move_toward(_walk, clampf(speed / 3.0, 0.0, 1.0), delta * 4.0)
	_phase = fmod(_phase + delta * TAU * 2.2 * maxf(_walk, 0.0001), TAU)
	_idle = fmod(_idle + delta, 4.0)
	var pose := {}
	var root := Vector3.ZERO
	_mix(pose, pose_at(clip("animal_repos"), _idle / 4.0)[0], 1.0)
	if _walk > 0.001:
		var walk := pose_at(clip("animal_marche"), _phase / TAU)
		_mix(pose, walk[0], _walk)
		root += walk[1] * _walk
	# 0.0.9.36 (#364) : il se penche et tend la patte vers l'animal.
	if reach_weight > 0.001:
		_pitch(pose, "Corps", 0.22 * reach_weight)
		_pitch(pose, "Bras.G", (-1.15 + 0.2 * sin(reach_u * TAU)) * reach_weight)
	_apply(pose, root)

func has_bone(bone_name: String) -> bool:
	return _ids.has(bone_name)

# L'objet montré dans une main (tag « G » ou « D ») : remplace le précédent ; null : main vide.
func hold(tag: String, item: Node3D) -> void:
	holding[tag] = item != null
	var hand: BoneAttachment3D = _hands.get(tag)
	if hand == null:
		if item != null:
			item.free()
		return
	for child in hand.get_children():
		child.queue_free()
	if item != null:
		hand.add_child(item)

func held_node(tag: String) -> Node3D:
	var hand: BoneAttachment3D = _hands.get(tag)
	if hand == null or hand.get_child_count() == 0:
		return null
	return hand.get_child(hand.get_child_count() - 1)

# 0.0.9.60 (le feu de camp porté était grand comme le corps et debout comme un bouclier) : un objet « droit » (meta) reste à
# plat quel que soit le geste, à LEVEL_SCALE, posé sur la main, ou entre les deux (objet porté à deux mains).
const LEVEL_SCALE := 0.45
const LEVEL_PALM := Vector3(0.0, 0.06, -0.03)
const LEVEL_LIFT := 0.02

func level_held() -> void:
	if skeleton == null:
		return
	for tag: String in _hands:
		var item := held_node(tag)
		if item == null or item.is_queued_for_deletion() or not item.has_meta("droit"):
			continue
		var hand := skeleton.get_bone_global_pose(_ids["Main." + tag])
		var spot := hand * LEVEL_PALM
		var other := "D" if tag == "G" else "G"
		if both_hands and _ids.has("Main." + other):
			spot = (spot + skeleton.get_bone_global_pose(_ids["Main." + other]) * LEVEL_PALM) * 0.5
		item.transform = hand.affine_inverse() * Transform3D(Basis.from_scale(Vector3.ONE * LEVEL_SCALE), spot + Vector3.UP * LEVEL_LIFT)

# Un geste de la main (GESTURE_CLIPS, ou un nom de clip) avec le bras « side » ; remplace celui en cours (et la queue).
func play(name: String, side: String = "D") -> void:
	var clip: String = GESTURE_CLIPS.get(name, name)
	if not Animations.CLIPS.has(clip):
		return
	gesture = name
	gesture_side = side
	gesture_time = 0.0
	_gesture_clip = clip
	_queue.clear()

# Un geste à jouer après celui en cours (prendre après avoir rangé).
func play_after(name: String, side: String = "D") -> void:
	if gesture == "":
		play(name, side)
	else:
		_queue.append([name, side])

# Enjamber un petit obstacle : la jambe « side » d'abord.
func play_step(side: String = "G") -> void:
	_step_time = 0.0
	_step_side = side

# --- Animations (character_animations.gd), lues une fois et gardées ; « :D » : retournées pour le côté droit ---
static var _clips := {}

static func _mirror_name(bone: String) -> String:
	if bone.ends_with(".G"):
		return bone.trim_suffix(".G") + ".D"
	if bone.ends_with(".D"):
		return bone.trim_suffix(".D") + ".G"
	return bone

static func clip(name: String, side: String = "G") -> Dictionary:
	var key := name + ":" + side
	if _clips.has(key):
		return _clips[key]
	var data: Dictionary = Animations.CLIPS.get(name, {})
	if data.is_empty():
		return {}
	var mirror := side == "D"
	var bones: Array = data.os
	var names: Array = bones.map(func(bone: String) -> String: return _mirror_name(bone) if mirror else bone)
	var frames: Array = []
	for image: Array in data.images:
		var rotations: Array = []
		for index in range(bones.size()):
			var at := index * 4
			var rotation := Quaternion(float(image[at]), float(image[at + 1]), float(image[at + 2]), float(image[at + 3])).normalized()
			# Retourné gauche ↔ droite (miroir du plan du milieu du corps, X).
			rotations.append(Quaternion(rotation.x, -rotation.y, -rotation.z, rotation.w) if mirror else rotation)
		var root := Vector3.ZERO
		if data.racine:
			var at := bones.size() * 4
			root = Vector3(float(image[at]), float(image[at + 1]), float(image[at + 2]))
			if mirror:
				root.x = -root.x
		frames.append([rotations, root])
	var made := {"bones": names, "frames": frames, "loop": data.boucle, "seconds": maxf(float(data.secondes), 0.001), "impacts": data.get("impacts", [])}
	_clips[key] = made
	return made

# Pose d'un clip à l'instant u (0 à 1 ; en boucle : continue) : [{os: rotation}, déplacement du bassin].
static func pose_at(made: Dictionary, u: float) -> Array:
	var frames: Array = made.frames
	var count := frames.size()
	var pose := {}
	if count == 0:
		return [pose, Vector3.ZERO]
	var first := 0
	var second := 0
	var t := 0.0
	if count > 1:
		var at := fposmod(u, 1.0) * count if made.loop else clampf(u, 0.0, 1.0) * (count - 1)
		first = mini(int(floor(at)), count - 1)
		second = (first + 1) % count if made.loop else mini(first + 1, count - 1)
		t = at - first
	var a: Array = frames[first][0]
	var b: Array = frames[second][0]
	var bones: Array = made.bones
	for index in range(bones.size()):
		pose[bones[index]] = (a[index] as Quaternion).slerp(b[index], t)
	return [pose, (frames[first][1] as Vector3).lerp(frames[second][1], t)]

static func _is_leg(bone: String) -> bool:
	return bone == "Bassin" or bone.begins_with("Cuisse") or bone.begins_with("Jambe") or bone.begins_with("Pied")

# Mêle une pose dans une autre (poids 0 à 1), seulement les jambes (et le bassin) et / ou le haut du corps.
static func _mix(into: Dictionary, add: Dictionary, weight: float, legs: bool = true, upper: bool = true) -> void:
	if weight <= 0.0:
		return
	for bone: String in add:
		var leg := _is_leg(bone)
		if (leg and not legs) or (not leg and not upper):
			continue
		into[bone] = (into.get(bone, Quaternion.IDENTITY) as Quaternion).slerp(add[bone], minf(weight, 1.0))

# Entrée et sortie en douceur d'un geste (ses images commencent et finissent au repos ; il remplace la pose du moment).
static func _envelope(u: float) -> float:
	return smoothstep(0.0, 0.18, u) * (1.0 - smoothstep(0.82, 1.0, u))

# Une image : speed : vitesse de marche (m/s, 0 à l'arrêt) ; gestures : objets tenus, gestes et fabrication (sinon :
# debout, marche, course, se baisser et enjamber seulement, par exemple pour la vitrine).
# 0.0.9.20 (#327, P2) : rien ne bouge que la respiration (ni marche, ni pas, ni coup, ni geste, ni repas, ni fabrication) :
# player.gd ne le met à jour qu'une fois sur deux (le temps passé est gardé : même mouvement, 30 fois par seconde).
func quiet() -> bool:
	return _walk <= 0.0 and reach_weight <= 0.0 and _step_time < 0.0 and gesture == "" and strike_weight <= 0.001 and _eat <= 0.0 and _craft <= 0.0 and crafting == "" and (_crouch <= 0.0 or _crouch >= 1.0)

func update(delta: float, speed: float, gestures: bool = true) -> void:
	if skeleton == null:
		return
	if animal:
		update_animal(delta, speed)
		return
	var upper := not legs_only
	_walk = move_toward(_walk, clampf(speed / 4.0, 0.0, 1.0), delta * 4.0)
	var phase_before := _phase
	_phase = fmod(_phase + delta * TAU * WALK_STEPS * maxf(_walk, 0.0001) * (0.6 + 0.4 * clampf(speed / 4.0, 0.0, 2.0)), TAU)
	# 0.0.8.69 : un pied se pose à chaque demi-tour de la marche (le son des pas s'y cale : player.gd, signal stepped).
	if _walk > 0.15 and floori(phase_before / PI) != floori(_phase / PI):
		footfalls += 1
	_run = move_toward(_run, 1.0 if (running or speed > RUN_AUTO_SPEED) and speed > 0.5 else 0.0, delta * 4.0)
	_crouch = move_toward(_crouch, 1.0 if crouching else 0.0, delta * 6.0)
	_idle = fmod(_idle + delta, 4.0)
	var pose := {}
	var root := Vector3.ZERO
	# Debout : respirer, puis marcher ou courir.
	var breathe := pose_at(clip("repos"), _idle / 4.0)
	_mix(pose, breathe[0], 1.0, true, upper)
	root += breathe[1] * (1.0 - _walk)
	if _walk > 0.001:
		var u := _phase / TAU
		var walk := pose_at(clip("marche"), u)
		var moving: Dictionary = walk[0]
		var moving_root: Vector3 = walk[1]
		if _run > 0.001:
			var run := pose_at(clip("course"), u)
			_mix(moving, run[0], _run)
			moving_root = moving_root.lerp(run[1], _run)
		_mix(pose, moving, _walk, true, upper)
		root += moving_root * _walk
	# Se baisser : les jambes pliées gardent un peu de la marche ; le buste et les bras prennent la pose.
	if _crouch > 0.001:
		var bent := pose_at(clip("baisse"), 0.0)
		for bone: String in bent[0]:
			var leg := _is_leg(bone)
			if not leg and not upper:
				continue
			var now: Quaternion = pose.get(bone, Quaternion.IDENTITY)
			var target: Quaternion = (bent[0][bone] as Quaternion) * Quaternion.IDENTITY.slerp(now, CROUCH_WALK) if leg else bent[0][bone]
			pose[bone] = now.slerp(target, _crouch)
		root += bent[1] * _crouch
	# Enjamber.
	if _step_time >= 0.0:
		var step_clip := clip("enjambe", _step_side)
		_step_time += delta
		var u := _step_time / float(step_clip.seconds)
		if u >= 1.0:
			_step_time = -1.0
		else:
			var lift := pose_at(step_clip, u)
			_mix(pose, lift[0], _envelope(u) if _walk > 0.1 else 1.0, true, upper)
			root += lift[1]
	if gestures and upper:
		# Objets tenus : l'avant-bras levé (à deux mains : les deux).
		for tag in ["G", "D"]:
			var want := 1.0 if holding[tag] or (both_hands and holding["G"] != holding["D"]) else 0.0
			_hold_weight[tag] = move_toward(_hold_weight[tag], want, delta * 6.0)
		_both_weight = move_toward(_both_weight, 1.0 if both_hands else 0.0, delta * 6.0)
		for tag in ["G", "D"]:
			if _hold_weight[tag] > 0.001:
				_mix(pose, pose_at(clip("tenir", tag), 0.0)[0], _hold_weight[tag] * (1.0 - _both_weight), false, true)
		if _both_weight > 0.001:
			_mix(pose, pose_at(clip("tenir_deux"), 0.0)[0], _both_weight, false, true)
		# Fabrication (O + F) : le geste de l'action, en boucle.
		var wanted: String = CRAFT_CLIPS.get(crafting, "")
		if wanted != "":
			if wanted != _craft_clip:
				_craft_time = 0.0
			_craft_clip = wanted
		_craft = move_toward(_craft, 1.0 if wanted != "" else 0.0, delta * 5.0)
		if _craft > 0.001 and _craft_clip != "":
			_craft_time += delta
			var craft := clip(_craft_clip)
			# 0.0.8.75 : le moment du geste de fabrication (le percuteur touche, le tour est serré…), à chaque tour.
			for moment: float in craft.impacts:
				if floori((_craft_time - delta) / float(craft.seconds) - moment) != floori(_craft_time / float(craft.seconds) - moment):
					impact.emit(crafting if crafting != "" else _craft_clip, "D")
			_mix(pose, pose_at(craft, _craft_time / float(craft.seconds))[0], _craft, false, true)
	# 0.0.8.67 : le coup en cours (le même instant que la main de la première personne). En marchant, les jambes
	# continuent de marcher (le coup ne prend que le haut du corps).
	if gestures and upper and strike_weight > 0.001 and strike_part != "" and Animations.CLIPS.has(strike_part):
		var struck := _strike_pose()
		# 0.0.8.74 : le coup vise ce qu'on regarde (le buste et les bras du coup se penchent) ; plus on vise haut, moins
		# les jambes se plient (on ne s'accroupit pas pour cueillir un fruit dans un arbre).
		var lean := aim_lean()
		var legs := strike_weight * (1.0 - _walk) * (1.0 - clampf(lean / AIM_UP, 0.0, 1.0))
		_mix(pose, struck[0], strike_weight, false, true)
		_mix(pose, struck[0], legs, true, false)
		root += (struck[1] as Vector3) * legs
		if absf(lean) > 0.001:
			for bone: String in AIM_BODY:
				_pitch(pose, bone, -lean * float(AIM_BODY[bone]))
			for tag in ["G", "D"]:
				if (struck[0] as Dictionary).has("Bras." + tag):
					_pitch(pose, "Bras." + tag, -lean * AIM_ARM)
	# 0.0.8.74 : manger : la main reste à la bouche tant qu'on mange (elle monte et redescend en douceur), la tête mâche.
	if gestures and upper:
		_eat = move_toward(_eat, 1.0 if eating else 0.0, delta * 4.0)
		if _eat > 0.001:
			_eat_time += delta
			_mix(pose, pose_at(clip("manger", eat_side), 0.5)[0], smoothstep(0.0, 1.0, _eat), false, true)
			_pitch(pose, "Tete", sin(_eat_time * 9.0) * 0.05 * _eat)
		else:
			_eat_time = 0.0
		# La tête suit le regard (pas plus loin que le cou ne le permet).
		var look := clampf(aim_pitch, -1.05, 1.05)
		for bone: String in AIM_HEAD:
			_pitch(pose, bone, -look * float(AIM_HEAD[bone]))
	# Geste de la main (puis le suivant de la queue).
	if gesture != "":
		gesture_time += delta
		var made := clip(_gesture_clip, gesture_side)
		var u := gesture_time / float(made.seconds)
		# 0.0.8.67 : le moment exact du choc de ce geste (pour le son).
		for moment: float in made.impacts:
			if (gesture_time - delta) / float(made.seconds) < moment and u >= moment:
				impact.emit(gesture, gesture_side)
		if u >= 1.0:
			gesture = ""
			if not _queue.is_empty():
				var next: Array = _queue.pop_front()
				var rest_queue := _queue.duplicate()
				play(next[0], next[1])
				_queue = rest_queue
		elif gestures and upper:
			var moved := pose_at(made, u)
			_mix(pose, moved[0], _envelope(u), true, true)
			root += moved[1] * _envelope(u)
	# 0.0.9.36 (#364) : un geste avec un animal : le corps s'accroupit devant lui, la main sur lui.
	if reach_weight > 0.001 and Animations.CLIPS.has(reach_clip):
		var held_pose := pose_at(clip(reach_clip), reach_u)
		var bent := reach_weight * lerpf(0.55, 1.0, reach_low)
		_mix(pose, held_pose[0], bent, true, upper)
		root = root.lerp(held_pose[1], bent)
		_apply(pose, root)
		if upper:
			_reach_body(pose, root)
			_reach_arm(reach_weight)
		return
	_apply(pose, root)

func _apply(pose: Dictionary, root: Vector3) -> void:
	for bone_name: String in _ids:
		var rotation: Quaternion = pose.get(bone_name, Quaternion.IDENTITY)
		var rest_global: Quaternion = _global_rest[bone_name]
		skeleton.set_bone_pose_rotation(_ids[bone_name], _rest[bone_name] * (rest_global.inverse() * rotation * rest_global))
	root_offset = root * _leg_scale
	if not _root_bone.is_empty():
		skeleton.set_bone_pose_position(_ids[_root_bone], _root_rest + root_offset)
