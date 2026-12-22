extends RefCounted
# 0.0.9.36 (#364, demande de l'utilisateur : de vraies animations pour les gestes avec les animaux) : le geste en cours
# avec un animal. world.gd le lance (clic droit) et le fait avancer à chaque image.
# - « caresse » : la main se tend, bas, l'animal vient s'y mettre de profil (animals.gd, call_over), la main se pose sur
#   sa tête et suit vraiment son dos (les os de son squelette animé, animal_view.gd), puis revient en se levant. La vue
#   se baisse un peu, doucement, et le corps s'accroupit (clip « caresser »). S'il ne veut pas (le renard peu en
#   confiance, Nekoshi fâché) : on voit la main essayer, il part pendant le geste.
# - « tendre » : la nourriture tenue dans la paume, tendue devant ; il vient la prendre dans la main (clip « tendre »).
# L'effet (confiance, cadeau, repas) tombe quand la main le touche : world.gd le donne (« effect » : vrai s'il accepte).
# La main de la première personne (first_person_hand.gd, reach) et le bras du corps vu de dos (character_rig.gd, reach)
# vont au même point du monde. Rien n'est enregistré.
const Species = preload("res://scripts/animals/animal_species.gd")
enum {RIEN, VIENS, TOUCHE, REFUSE, FIN}

# Il est déjà tout près : il se tourne seulement ; sinon il vient à SPOT m du joueur (COME_TIME s au plus).
const NEAR := 1.05
const SPOT := 0.78
# Vu de dos : plus près, pour que le bras du corps (plus court) l'atteigne vraiment.
const CLOSER := 0.17
const COME_TIME := 4.0
# La main se tend (s), revient (s) ; un refus : l'animal part après REFUSE_AT s, la main reste un instant, déçue.
const REACH_TIME := 0.38
const BACK_TIME := 0.34
const REFUSE_AT := 0.45
const REFUSE_HOLD := 0.4
# Un va-et-vient de la main (le même que le clip « caresser ») : la part où elle touche, la hauteur du retour (m).
const STROKE := 1.4
const STROKE_DOWN := 0.64
const STROKE_LIFT := 0.075
const OFFER := 1.8
# La main reste sous sa gueule pendant ses premières bouchées (s).
const OFFER_HOLD := 1.3
# Au plus loin de l'épaule (m) ; on arrête si on marche, ou si on regarde ailleurs.
const ARM := 0.98
const STOP_SPEED := 0.8
const LOOK_AWAY := deg_to_rad(70.0)
# La vue baisse jusqu'à cette hauteur au-dessus du dos de l'animal (m), de DROP_MAX au plus.
const EYES_ABOVE := 0.68
const DROP_MAX := 0.6
const SHOULDER := Vector3(-0.19, -0.24, 0.02)

var world: Node
var kind := ""
var phase := RIEN
var animal: RefCounted
var family: RefCounted
var item := ""
var effect := Callable()
var time := 0.0
# Ce que voient la main et le corps : le poids (0 à 1), l'instant du va-et-vient, où va la main (monde), la normale de ce
# qu'elle touche (vers le dehors de l'animal) et la direction de ses doigts.
var weight := 0.0
var u := 0.0
var point := Vector3.INF
var normal := Vector3.UP
var fingers := Vector3.FORWARD
var touched := false
var strokes := 0
var _ahead := Vector3.FORWARD
var _touch_at := 0.0
var _placed := false
var _struck := false

func active() -> bool:
	return phase != RIEN

# Le geste garde l'animal près de nous (il ne décide plus d'autre chose) : pas un refus.
func holds(who: RefCounted) -> bool:
	return who == animal and (phase == VIENS or phase == TOUCHE)

# Commence (ou prolonge) un geste ; will : il va accepter (animals.gd, pet_ok / feed_ok).
func start(kind_name: String, who: RefCounted, group: RefCounted, will: bool, done: Callable, given := "") -> void:
	if phase != RIEN and phase != FIN and who == animal and kind_name == kind:
		return
	kind = kind_name
	animal = who
	family = group
	item = given
	effect = done
	time = 0.0
	touched = false
	_struck = false
	strokes = 0
	var me: Vector3 = world.player.global_position
	var gap: Vector3 = animal.position - me
	gap.y = 0.0
	_ahead = gap.normalized() if gap.length() > 0.15 else _look()
	if weight <= 0.0:
		u = 0.0
		_placed = false
	if not will:
		phase = REFUSE
		return
	phase = VIENS
	if gap.length() > (_near() if kind == "caresse" else 0.0):
		world.animals.call_over(animal, family, _spot(), COME_TIME)

# D'aussi près, il se tourne seulement.
func _near() -> float:
	return NEAR - (0.0 if world.player.view == "first" else CLOSER * 1.6)

# Où il vient se mettre (x, z).
func _spot() -> Vector2:
	var far := SPOT - (0.0 if world.player.view == "first" else CLOSER)
	if kind == "tendre":
		far = 0.60 + float(family.info.height) * animal.size * 0.72
	var at: Vector3 = world.player.global_position + _ahead * far
	return Vector2(at.x, at.z)

# La caresse a déjà son effet (un coup en difficulté Céleste) : la main, qui frappait, se pose sur lui s'il est tout près.
func already(who: RefCounted, group: RefCounted) -> void:
	if Vector2(who.position.x, who.position.z).distance_to(Vector2(world.player.global_position.x, world.player.global_position.z)) > _near():
		return
	start("caresse", who, group, true, func() -> bool: return true)
	touched = true
	_struck = true

# Les tests, et un joueur pressé : l'effet maintenant.
func settle() -> void:
	if phase != RIEN and phase != FIN and not touched:
		_do_effect()

func stop() -> void:
	if phase != RIEN:
		phase = FIN

func _do_effect() -> void:
	touched = true
	_touch_at = time
	var went: bool = effect.call() if effect.is_valid() else false
	if not went and phase != REFUSE:
		phase = REFUSE
		time = REFUSE_AT

func _look() -> Vector3:
	var forward: Vector3 = -world.player.global_transform.basis.z
	forward.y = 0.0
	return forward.normalized() if forward.length() > 0.01 else Vector3.FORWARD

func _right() -> Vector3:
	var forward := _look()
	return Vector3(-forward.z, 0.0, forward.x)

func shoulder() -> Vector3:
	var turn: Basis = Basis(Vector3.UP, world.player.global_rotation.y)
	return world.player.camera.global_position + turn * SHOULDER

func update(delta: float) -> void:
	if phase == RIEN:
		return
	var player: Node3D = world.player
	if not is_instance_valid(player) or player.camera == null or world.death_open:
		_clear()
		return
	time += delta
	if phase != FIN:
		var gap: Vector3 = animal.position - player.camera.global_position
		var away := gap.normalized().angle_to(-player.camera.global_transform.basis.z) > LOOK_AWAY and Vector2(gap.x, gap.z).length() > 0.5
		var walking := Vector2(player.velocity.x, player.velocity.z).length() > STOP_SPEED
		var busy: bool = kind == "caresse" and not _struck and is_instance_valid(player.hand_view) and player.hand_view.clock.active()
		if away or walking or busy or player.swimming or animal.dying > 0.0 or animal.away > 0.0:
			phase = FIN
	match phase:
		VIENS:
			_come()
		TOUCHE:
			_touch(delta)
		REFUSE:
			# Il regarde la main arriver, puis il part (s'il ne partait pas déjà).
			if not touched and time < REFUSE_AT and not animal.state in [Species.WALK, Species.BOUND, Species.CLIMB]:
				animal.called = world.animals.clock + 0.1
			if not touched and time >= REFUSE_AT:
				_do_effect()
			if time > REFUSE_AT + REFUSE_HOLD:
				phase = FIN
	var goal := 0.0 if phase == FIN else 1.0
	weight = move_toward(weight, goal, delta / (BACK_TIME if phase == FIN else REACH_TIME))
	if phase == FIN and weight <= 0.0:
		_clear()
		return
	_aim(delta)
	_send(delta)

# Il arrive : la main l'attend, tendue ; il est là (ou il ne vient plus) : elle le touche.
func _come() -> void:
	animal.called = world.animals.clock + 0.5
	var moving: bool = animal.state == Species.WALK or animal.state == Species.BOUND
	var me := Vector2(world.player.global_position.x, world.player.global_position.z)
	var gap := Vector2(animal.position.x, animal.position.z).distance_to(me)
	if moving and time < COME_TIME:
		return
	if weight < 0.6:
		return
	# Il n'a pas pu venir (un rocher, une pente) : trop loin pour le toucher.
	if gap > NEAR + 0.55:
		if not touched:
			world.show_choice("Approchez-vous de %s." % str(family.info.name))
		phase = FIN
		return
	phase = TOUCHE
	_touch_at = time

func _touch(delta: float) -> void:
	animal.called = world.animals.clock + 0.5
	# Il se tourne en douceur : de profil pour une caresse, la gueule vers la main pour manger.
	if animal.state != Species.WALK and animal.state != Species.BOUND:
		animal.heading = lerp_angle(animal.heading, _heading(), 1.0 - exp(-8.0 * delta))
	if not touched:
		var turned := absf(angle_difference(animal.heading, _heading())) < 0.35
		if (weight >= 1.0 and turned and time - _touch_at > 0.12) or time - _touch_at > 0.9:
			_do_effect()
			u = 0.0
		return
	if kind == "caresse":
		var before := u
		u = fmod(u + delta / STROKE, 1.0)
		if u < before:
			strokes += 1
		# Jusqu'à la fin de sa caresse, et du va-et-vient en cours.
		if animal.state != Species.CARESS and (u > STROKE_DOWN or animal.state in [Species.HISS, Species.STARTLE, Species.WALK, Species.BOUND]):
			phase = FIN
	elif time - _touch_at > OFFER_HOLD or animal.state != Species.EAT:
		phase = FIN

# Le cap voulu : de profil, la tête vers la droite de l'écran et un peu tournée vers nous (« pet_turn », degrés).
func _heading() -> float:
	var facing := -_ahead
	if kind == "caresse":
		var turn := deg_to_rad(float(family.info.get("pet_turn", 30.0)))
		facing = Vector3(-_ahead.z, 0.0, _ahead.x) * cos(turn) - _ahead * sin(turn)
	return atan2(facing.x, facing.z)

# Où va la main en ce moment, et comment elle se tourne ; suivi en douceur.
func _aim(delta: float) -> void:
	var want := Vector3.ZERO
	var out := Vector3.UP
	var toward := _look()
	var me: Vector3 = world.player.global_position
	var tall: float = float(family.info.height) * animal.size
	if kind == "tendre":
		# La paume vers le haut, sous sa gueule.
		out = Vector3.DOWN
		u = fmod(u + delta / OFFER, 1.0)
		want = me + _look() * 0.62 + _right() * -0.03 + Vector3.UP * (tall * 0.62 + 0.02 + sin(u * TAU) * 0.01)
		if phase == TOUCHE:
			var mouth: Vector3 = world.animals.view.mouth_of(animal, family) if world.animals.view != null else animal.position + Vector3.UP * tall * 0.5
			mouth.y = maxf(mouth.y, animal.position.y + 0.09)
			want = mouth + Vector3.DOWN * 0.045 - _look() * 0.035
		toward = (want - shoulder()).normalized() + _look() * 0.45
	elif phase == VIENS or (phase == REFUSE and touched):
		want = me + _look() * 0.62 + _right() * -0.06 + Vector3.UP * (tall * 0.75 + 0.12 + sin(time * 4.0) * 0.012)
		toward = (_look() + Vector3.UP * 0.1).normalized()
		if phase == REFUSE:
			want = point
	elif phase == FIN and _placed:
		want = point
		out = normal
		toward = fingers
	else:
		var along := smoothstep(0.0, 1.0, minf(u / STROKE_DOWN, 1.0)) if u < STROKE_DOWN else 1.0 - smoothstep(0.0, 1.0, (u - STROKE_DOWN) / (1.0 - STROKE_DOWN))
		if not touched:
			along = 0.0
		var lift := sin(PI * maxf(0.0, (u - STROKE_DOWN) / (1.0 - STROKE_DOWN))) * STROKE_LIFT if touched else 0.0
		var spine := _spine(along)
		out = spine[1]
		want = (spine[0] as Vector3) + out * lift
		# Les doigts prolongent le bras, un peu tournés vers sa tête.
		toward = (want - shoulder()).normalized() + _look() * 0.35 + (spine[2] as Vector3) * 0.3
	toward = (toward - out * toward.dot(out)).normalized()
	# Le bras n'est pas plus long que ça.
	var from := shoulder()
	var arm := want - from
	if arm.length() > ARM:
		want = from + arm.normalized() * ARM
	if not _placed:
		_placed = true
		point = want
		normal = out
		fingers = toward
		return
	var follow := 1.0 - exp(-(24.0 if phase == TOUCHE and touched else 13.0) * delta)
	point = point.lerp(want, follow)
	normal = normal.lerp(out, follow).normalized() if normal.dot(out) > -0.95 else out
	fingers = fingers.lerp(toward, follow)
	fingers = (fingers - normal * fingers.dot(normal)).normalized()

# Le dos à la part « along » (0 : la tête, 1 : la croupe) : [point touché, normale, direction de la croupe vers la tête].
func _spine(along: float) -> Array:
	var path: Array = world.animals.view.back_of(animal, family) if world.animals.view != null else []
	var tall: float = float(family.info.height) * animal.size
	if path.size() < 2:
		var forward := Vector3(sin(animal.heading), 0.0, cos(animal.heading))
		path = [[animal.position + Vector3.UP * tall * 0.75 + forward * tall * 0.2, tall * 0.2, Vector3.UP], [animal.position + Vector3.UP * tall * 0.45 - forward * tall * 0.3, tall * 0.2, Vector3.UP]]
	var at := _on_path(path, along)
	var before := _on_path(path, maxf(along - 0.12, 0.0))
	var after := _on_path(path, minf(along + 0.12, 1.0))
	var tangent: Vector3 = ((before[0] as Vector3) - (after[0] as Vector3)).normalized()
	var to_us: Vector3 = (shoulder() - (at[0] as Vector3)).normalized()
	var out := (at[2] as Vector3) + to_us * 0.45
	out = out - tangent * out.dot(tangent)
	out = out.normalized() if out.length() > 0.05 else Vector3.UP
	return [(at[0] as Vector3) + out * float(at[1]), out, tangent]

static func _on_path(path: Array, along: float) -> Array:
	var place := clampf(along, 0.0, 1.0) * (path.size() - 1)
	var first := mini(int(place), path.size() - 2)
	var t := place - first
	return [(path[first][0] as Vector3).lerp(path[first + 1][0], t), lerpf(float(path[first][1]), float(path[first + 1][1]), t), (path[first][2] as Vector3).lerp(path[first + 1][2], t)]

# La main, le corps et la vue du joueur.
func _send(delta: float) -> void:
	var player: Node3D = world.player
	var eased := smoothstep(0.0, 1.0, weight)
	if is_instance_valid(player.hand_view):
		player.hand_view.reach(eased, point, fingers, -normal, 0.5 if kind == "caresse" else -1.0, shoulder())
	for rig: RefCounted in [player.shadow_rig, player.body_rig]:
		if rig != null:
			rig.reach("caresser" if kind == "caresse" else "tendre", u if touched or kind == "tendre" else 0.0, eased, point, fingers, normal, float(family.info.height) * animal.size)
	var back: float = animal.position.y + float(family.info.height) * animal.size * 0.7
	var eyes: float = player.global_position.y + player.eye_height
	player.gesture_drop = clampf(eyes - (back + EYES_ABOVE), 0.0, DROP_MAX) * eased if not player.flying else 0.0
	player.gesture_lean = 0.2 * eased
	if phase == VIENS or phase == TOUCHE:
		player.eyes_follow(animal.position + Vector3.UP * float(family.info.height) * animal.size * 0.55, delta)

func _clear() -> void:
	phase = RIEN
	weight = 0.0
	_placed = false
	if animal != null:
		animal.called = 0.0
	animal = null
	family = null
	effect = Callable()
	var player: Node3D = world.player
	if not is_instance_valid(player):
		return
	if is_instance_valid(player.hand_view):
		player.hand_view.reach(0.0, Vector3.ZERO, Vector3.FORWARD, Vector3.UP, -1.0, Vector3.ZERO)
	for rig: RefCounted in [player.shadow_rig, player.body_rig]:
		if rig != null:
			rig.reach("", 0.0, 0.0, Vector3.ZERO, Vector3.FORWARD, Vector3.UP)
	player.gesture_drop = 0.0
	player.gesture_lean = 0.0
