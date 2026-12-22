extends RefCounted
# 0.0.9.37 (#371, demande de l'utilisateur) : la vie des écureuils (animals.gd l'appelle).
# - Leur trou : la loge d'un pic ou leur nid de feuilles (animals.gd, squirrel_home). Ils y montent pour de vrai, en
#   tournant autour du tronc jusqu'au bon côté et à la bonne hauteur, y entrent (ils rapetissent, le tronc ou les feuilles
#   les cachent : aucun arbre creusé), y dorment, sortent la tête, ressortent et redescendent la tête en bas. La nuit, en
#   fuite, avec une noisette, ou par curiosité.
# - Leurs noisettes : ils en déterrent une, la portent dans la gueule (dessinée seulement : rien de compté, rien
#   d'enregistré) et la rentrent dans leur trou, ou l'enterrent plus loin.
# - D'autres gestes : toilette du museau, s'étirer (au réveil), se poursuivre à deux, la queue qui fouette pour prévenir les
#   siens que quelqu'un approche.
# Rien n'est enregistré : une partie rouverte les retrouve au sol (la nuit, ils remontent).
const Species = preload("res://scripts/animals/animal_species.gd")

# Où il en est avec son trou (animal.den) : il y va, monte, entre, est dedans, sort la tête, sort, redescend.
enum {RIEN, VA, MONTE, ENTRE, DEDANS, GUETTE, SORT, DESCEND}
# Sa noisette (animal.nut) : il la déterre, la porte, va l'enterrer.
enum {AUCUNE, DETERRE, PORTE, ENTERRE}

const CLIMB_CALM := 1.5
const CLIMB_SCARED := 2.5
# Autour du tronc (rad/s) ; de l'écorce à lui (m) ; retournement la tête en bas (s).
const SPIRAL := 2.0
const BARK := 0.08
const FLIP_TIME := 0.4
const HOP_TIME := 0.18
const ENTER_TIME := 0.75
const PEEK_TIME := 0.45
# Sa taille dans le trou ; à quelle profondeur il disparaît (m, depuis l'écorce) ; la tête sortie.
const SMALL := 0.72
const DEEP := 0.24
const PEEK_OUT := -0.012
# Penché dehors (part de « flip ») : la tête passe devant le trou, les pattes et la queue restent dans l'arbre.
const PEEK_LEAN := 0.33
# En fuite : son trou s'il n'est pas plus loin que ça (m).
const FLEE_REACH := 11.0
# Il prévient les siens : au plus une fois toutes les tant de secondes, le joueur entre la distance de fuite et tant de fois elle.
const WARN_EVERY := 25.0
const WARN_REACH := 1.6
const WARN_TIME := 2.4
const DIG_TIME := 2.0
const GROOM_TIME := 2.4
const STRETCH_TIME := 2.2
const CHASE_REACH := 8.0
const CHASE_KEEP := 14.0

var animals: Node

# --- Son trou ---

func _ready_home(family) -> Dictionary:
	if family.placed or not bool(family.info.get("nest", false)):
		return {}
	var home: Dictionary = animals.squirrel_home(family)
	return home if not home.is_empty() and float(home.progress) >= 1.0 else {}

static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)

# Il part vers son trou (« why » : dort, fuite, noisette, curieux) ; faux : pas de trou prêt, ou pas de chemin.
func go(animal, family, why: String) -> bool:
	if animal.airborne or animal.leaping or animal.den >= MONTE:
		return false
	var home := _ready_home(family)
	if home.is_empty() or animals._tree_gone(str(home.tree.id)):
		return false
	var foot := _flat(home.tree.foot)
	var here := _flat(animal.position)
	var side := here - foot
	side = side.normalized() if side.length() > 0.05 else Vector2.from_angle(float(home.angle))
	var to := foot + side * (float(home.tree.radius) + 0.3)
	if here.distance_to(foot) > float(home.tree.radius) + animals.CLIMB_REACH:
		# En fuite : tout de suite (rare), sans attendre son tour.
		if why != "fuite":
			if animals.picks >= animals.PICKS_PER_FRAME:
				return false
			animals.picks += 1
		if not animals._path_ok(animal.position, to, family.info):
			return false
	var speed: float = float(family.info.flee) if why == "fuite" else float(family.info.run)
	animal.tree = null
	animals._go(animal, to, Species.BOUND, speed, Species.WATCH, 0.2)
	animal.fleeing = why == "fuite"
	animal.den = VA
	animal.den_why = why
	animal.den_home = home
	return true

# En fuite : son trou, s'il est assez près et pas du côté du joueur.
func flee_home(animal, family, away: Vector2) -> bool:
	var home := _ready_home(family)
	if home.is_empty():
		return false
	var foot := _flat(home.tree.foot)
	var here := _flat(animal.position)
	var me := Vector2(animals.observer.x, animals.observer.z)
	var distance := here.distance_to(foot)
	if distance > FLEE_REACH or foot.distance_to(me) < 1.5 or ((foot - here).dot(-away) > 0.0 and foot.distance_to(me) < distance):
		return false
	return go(animal, family, "fuite")

# Assez près du tronc pour s'y accrocher.
func at_trunk(animal, at: Vector2) -> bool:
	return animal.den == VA and at.distance_to(_flat(animal.den_home.tree.foot)) < float(animal.den_home.tree.radius) + animals.CLIMB_REACH

func start_climb(animal) -> void:
	var foot := _flat(animal.den_home.tree.foot)
	var side := _flat(animal.position) - foot
	animal.den = MONTE
	animal.den_angle = side.angle() if side.length() > 0.02 else float(animal.den_home.angle)
	animal.den_size = 1.0
	animal.flip = 0.0
	animal.den_t = 0.0
	animal.den_from = animal.position
	animal.state = Species.CLIMB
	animal.climb_phase = 1
	animal.speed = 0.0
	animal.fleeing = false
	animal.time_left = 40.0
	animal.heading = animals._facing(animal.den_angle)

# Contre le tronc, à « out » m de l'écorce, face à lui.
func _cling(animal, angle: float, out: float) -> void:
	var at: Vector3 = animals._tree_point(animal.den_home.tree, angle, 0.0, out)
	animal.position.x = at.x
	animal.position.z = at.z
	animal.heading = animals._facing(angle)

# La hauteur où il s'arrête, le corps devant le trou (sous le nid).
func _top(animal) -> float:
	return float(animal.den_home.at.y) - (0.17 if animal.den_home.kind == "loge" else 0.2)

# Un pas de temps, accroché ou dedans (« t » : l'avancement de ce qu'il fait).
func step(animal, family, delta: float) -> void:
	var home: Dictionary = animal.den_home
	var angle := float(home.angle)
	match animal.den:
		MONTE:
			var speed := CLIMB_SCARED if animal.den_why == "fuite" else CLIMB_CALM
			var top := _top(animal)
			animal.position.y = minf(animal.position.y + speed * delta, top)
			animal.hop += speed * delta
			animal.flip = move_toward(animal.flip, 0.0, delta / FLIP_TIME)
			animal.den_angle = rotate_toward(animal.den_angle, angle, SPIRAL * delta)
			_cling(animal, animal.den_angle, BARK)
			# D'abord un petit bond contre l'écorce.
			if animal.den_t < 1.0:
				animal.den_t = minf(animal.den_t + delta / HOP_TIME, 1.0)
				animal.position.x = lerpf(animal.den_from.x, animal.position.x, animal.den_t)
				animal.position.z = lerpf(animal.den_from.z, animal.position.z, animal.den_t)
			if animal.position.y >= top - 0.001 and absf(angle_difference(animal.den_angle, angle)) < 0.03:
				animal.den = ENTRE
				animal.den_t = 0.0
		ENTRE:
			animal.den_t = minf(animal.den_t + delta / ENTER_TIME, 1.0)
			var e := smoothstep(0.0, 1.0, animal.den_t)
			var room := _room(animal)
			_cling(animal, angle, lerpf(BARK, room.x, e))
			animal.position.y = lerpf(_top(animal), room.y, e)
			animal.den_size = lerpf(1.0, SMALL, e)
			animal.hop += CLIMB_CALM * delta
			if animal.den_t >= 1.0:
				_inside(animal, family)
		DEDANS:
			animal.den_wait -= delta
		GUETTE:
			animal.den_wait -= delta
			animal.den_t = move_toward(animal.den_t, 0.0 if animal.den_hide else 1.0, delta / (PEEK_TIME * (0.4 if animal.den_hide else 1.0)))
			_peek_pose(animal)
			if animal.den_hide and animal.den_t <= 0.0:
				animal.den = DEDANS
				animal.den_wait = animals.rng.randf_range(4.0, 8.0)
		SORT:
			# La tête la première, puis il bascule, le long du tronc, la tête en bas.
			animal.den_t = minf(animal.den_t + delta / ENTER_TIME, 1.0)
			var e := smoothstep(0.0, 1.0, animal.den_t)
			var from := _peek_spot(animal, 1.0)
			_cling(animal, angle, lerpf(from.x, BARK, e))
			animal.heading += PI
			animal.position.y = lerpf(from.y, _top(animal), e)
			animal.den_size = lerpf(SMALL, 1.0, e)
			animal.flip = lerpf(PEEK_LEAN, 1.0, e)
			if animal.den_t >= 1.0:
				animal.den = DESCEND
				animal.heading -= PI
				animal.flip = 1.0
				animal.climb_phase = -1
		DESCEND:
			animal.position.y -= CLIMB_CALM * delta
			animal.hop += CLIMB_CALM * delta
			animal.flip = move_toward(animal.flip, 1.0, delta / FLIP_TIME)
			var ground: float = animals._floor(animal.position.x, animal.position.z)
			if animal.position.y <= ground:
				animal.position.y = ground
				_landed(animal, family)

# Sa place dedans : [distance de l'écorce, hauteur] : dans le tronc derrière la loge, ou au milieu du nid.
func _room(animal) -> Vector2:
	var y := float(animal.den_home.at.y)
	return Vector2(-DEEP, y - 0.11) if animal.den_home.kind == "loge" else Vector2(0.1, y - 0.126)

# La tête sortie : [distance de l'écorce, hauteur].
func _peek_spot(animal, t: float) -> Vector2:
	var at: Vector3 = animal.den_home.at
	if animal.den_home.kind == "loge":
		return Vector2(lerpf(-DEEP, PEEK_OUT, t), at.y - 0.17)
	# Au nid : sous le bord, là où les feuilles de l'arbre ne le cachent pas.
	return Vector2(lerpf(0.1, 0.24, t), at.y - lerpf(0.126, 0.25, t))

func _peek_pose(animal) -> void:
	var spot := _peek_spot(animal, smoothstep(0.0, 1.0, animal.den_t))
	_cling(animal, float(animal.den_home.angle), spot.x)
	animal.heading += PI
	animal.position.y = spot.y
	animal.den_size = SMALL
	animal.flip = PEEK_LEAN

# Entré : la noisette est rentrée ; la nuit, il s'endort.
func _inside(animal, family) -> void:
	animal.den = DEDANS
	animal.flip = 0.0
	animal.den_size = SMALL
	animal.den_t = 0.0
	animal.climb_phase = 0
	if animal.carry:
		animals.voiced.emit(animal, family, "noisette")
	animal.carry = false
	animal.nut = AUCUNE
	if animal.den_why == "dort" or animals._sleeps(animal, family, animals.is_night()):
		_sleep(animal)
	else:
		animal.den_wait = animals.rng.randf_range(4.0, 8.0) if animal.den_why == "fuite" else animals.rng.randf_range(1.5, 3.5)

func _sleep(animal) -> void:
	animal.den_why = "dort"
	animal.state = Species.SLEEP
	animal.time_left = animals.rng.randf_range(20.0, 40.0)

func _peek(animal, seconds: float) -> void:
	animal.state = Species.CLIMB
	animal.climb_phase = 0
	animal.den = GUETTE
	animal.den_t = 0.0
	animal.den_hide = false
	animal.den_wait = seconds

func _landed(animal, family) -> void:
	animal.den = RIEN
	animal.climb_phase = 0
	animal.den_size = 1.0
	# La tête en bas, le ventre au tronc : le même geste, vu de l'autre côté (il se redresse en s'éloignant).
	animal.heading += PI
	# D'un bond il s'écarte du tronc (sa queue n'y entre pas), puis s'étire s'il vient de dormir.
	var then: int = Species.STRETCH if animal.den_why == "dort" else Species.WATCH
	var time: float = STRETCH_TIME if then == Species.STRETCH else animals.rng.randf_range(0.6, 1.4)
	var out: Vector3 = animals._tree_point(animal.den_home.tree, float(animal.den_home.angle), 0.0, 0.65)
	if animals._path_ok(animal.position, _flat(out), family.info):
		animals._go(animal, _flat(out), Species.BOUND, float(family.info.walk) * 1.6, then, time)
	else:
		animals._idle(animal, then, time)

# Il n'est plus dans son trou (l'arbre est tombé, on l'a dérangé) : au sol, ou il retombe à côté du tronc.
func let_go(animal, fall := true) -> void:
	var was: int = animal.den
	animal.den = RIEN
	animal.den_size = 1.0
	animal.climb_phase = 0
	if was < MONTE:
		return
	animal.flip = 0.0
	if fall and not animal.den_home.is_empty():
		_cling(animal, animal.den_angle if was == MONTE else float(animal.den_home.angle), 0.4)
		animal.heading += PI
		animals._idle(animal, Species.WATCH, 0.5)
		animal.airborne = true
		animal.fall = 1.2
		animal.fell_from = animal.position.y
		animal.startled = true

# Tout oublier (déplacé d'un coup, loin du joueur).
func forget(animal) -> void:
	animal.den = RIEN
	animal.den_size = 1.0
	animal.flip = 0.0
	animal.nut = AUCUNE
	animal.carry = false
	animal.chase_left = 0

# Il réfléchit dans son arbre ; vrai : rien d'autre à penser.
func think(animal, family, distance: float, night: bool) -> bool:
	if animal.den < MONTE:
		# Endormi au pied de son arbre (posé là de loin, ou arrivé par un autre chemin) : il est dans son trou.
		if animal.state == Species.SLEEP and not animal.airborne and animals.inside(animal, family):
			var home := _ready_home(family)
			if not home.is_empty():
				animal.den_home = home
				animal.den = DEDANS
				animal.den_why = "dort"
				var room := _room(animal)
				_cling(animal, float(home.angle), room.x)
				animal.position.y = room.y
				return true
		return false
	if animals._tree_gone(str(animal.den_home.tree.id)):
		let_go(animal)
		return true
	var asleep: bool = animal.den == DEDANS and animal.state == Species.SLEEP
	if animal.state != Species.CLIMB and not asleep:
		# Une petite tape sur la tête qui dépasse : il rentre.
		if animal.state == Species.STARTLE and animal.den == GUETTE:
			animal.state = Species.CLIMB
			animal.den_hide = true
			return true
		let_go(animal)
		return false
	var accepted: bool = animals.accepts(animal, family)
	animal.accepted = accepted and distance < float(family.info.calm_at)
	var close: float = float(family.info.flee_crouched) if animals.observer_quiet else float(family.info.flee_at)
	var scared: bool = animals.observer_active and not accepted and distance < close
	match animal.den:
		DEDANS:
			if asleep:
				if animal.time_left <= 0.0:
					if animals._sleeps(animal, family, night):
						animal.time_left = animals.rng.randf_range(20.0, 40.0)
					else:
						_peek(animal, animals.rng.randf_range(2.5, 6.0))
			elif animal.den_wait <= 0.0:
				if animals._sleeps(animal, family, night):
					_sleep(animal)
				elif scared:
					animal.den_wait = animals.rng.randf_range(2.0, 4.0)
				else:
					_peek(animal, animals.rng.randf_range(2.0, 5.0))
		GUETTE:
			if scared and distance < close * 0.7:
				animal.den_hide = true
			elif animals._sleeps(animal, family, night) and animal.den_wait <= 0.0:
				animal.den_hide = true
			elif animal.den_wait <= 0.0 and not animal.den_hide:
				if scared:
					animal.den_wait = 1.5
				else:
					animal.den = SORT
					animal.den_t = 0.0
		DESCEND:
			# On s'approche : il remonte.
			if scared and animal.position.y - animals._floor(animal.position.x, animal.position.z) > 0.4:
				animal.den = MONTE
				animal.den_why = "fuite"
				animal.den_angle = float(animal.den_home.angle)
				animal.den_t = 1.0
				animal.climb_phase = 1
	return true

# --- Sa journée ---

# Ce qu'il avait commencé (une noisette, une poursuite) ; faux : rien en cours.
func carry_on(animal, family) -> bool:
	# Tombé de haut (un trou creusé sous lui) : d'abord en ressortir ; il garde sa noisette, le jeu est fini.
	if animal.startled:
		animal.chase_left = 0
		animal.nut = PORTE if animal.carry else AUCUNE
		return false
	if animal.chase_left > 0 and not animal.chaser:
		return _lead(animal, family)
	match animal.nut:
		DETERRE:
			# Trouvée : dans la gueule.
			animal.carry = true
			animals.voiced.emit(animal, family, "noisette")
			animal.nut = PORTE
			if animals.rng.randf() < 0.65 and go(animal, family, "noisette"):
				return true
			return _bury(animal, family)
		PORTE:
			return go(animal, family, "noisette") or _bury(animal, family)
		ENTERRE:
			if animal.state == Species.DIG:
				animal.nut = AUCUNE
				animal.carry = false
				animals._idle(animal, Species.WATCH, animals.rng.randf_range(0.8, 1.6))
			else:
				_dig(animal, family)
			return true
	return false

func _dig(animal, family) -> void:
	animals._idle(animal, Species.DIG, DIG_TIME)
	animals.voiced.emit(animal, family, "gratte")

# Quelques bonds autour de lui, sans sortir du territoire : trop près du bord, vers les siens.
func _roam(animal, family, low: float, high: float) -> bool:
	var here := _flat(animal.position)
	if here.distance_to(family.home) + high > family.radius:
		return animals._pick(animal, family, family.home, 0.0, family.radius * 0.6, true)
	return animals._pick(animal, family, here, low, high, true)

func _bury(animal, family) -> bool:
	animal.nut = ENTERRE
	if not _roam(animal, family, 2.5, 6.0):
		_dig(animal, family)
	return true

# De temps en temps, de jour : un de ses autres gestes ; faux : sa vie ordinaire.
func fancy(animal, family) -> bool:
	var rng: RandomNumberGenerator = animals.rng
	var roll := rng.randf()
	if roll < 0.13:
		animals._idle(animal, Species.GROOM, GROOM_TIME * rng.randi_range(1, 2))
	elif roll < 0.16:
		animals._idle(animal, Species.STRETCH, STRETCH_TIME)
	elif roll < 0.26:
		animal.nut = DETERRE
		_dig(animal, family)
	elif roll < 0.34:
		return start_chase(animal, family)
	elif roll < 0.38:
		return go(animal, family, "curieux")
	else:
		return false
	return true

# --- Se poursuivre ---

func start_chase(animal, family) -> bool:
	var best: RefCounted = null
	var best_gap := CHASE_REACH
	for other: RefCounted in family.members:
		if other == animal or other.den != RIEN or other.nut != AUCUNE or other.chase_left > 0 or other.toy > 0 or other.called > animals.clock or other.airborne or other.leaping or other.dying > 0.0:
			continue
		if not other.state in [Species.REST, Species.WATCH, Species.EAT, Species.GROOM]:
			continue
		var gap: float = _flat(other.position).distance_to(_flat(animal.position))
		if gap < best_gap:
			best_gap = gap
			best = other
	if best == null:
		return false
	var legs: int = animals.rng.randi_range(4, 7)
	animal.chase_left = legs
	animal.chaser = false
	animal.chase_rank = best.rank
	best.chase_left = legs
	best.chaser = true
	best.chase_rank = animal.rank
	return _lead(animal, family)

func _partner(animal, family) -> RefCounted:
	for other: RefCounted in family.members:
		if other.rank == animal.chase_rank and other != animal:
			return other
	return null

func _end_chase(animal, family) -> void:
	animal.chase_left = 0
	var other := _partner(animal, family)
	if other != null:
		animal.heading = atan2(other.position.x - animal.position.x, other.position.z - animal.position.z)
	animals._idle(animal, Species.PLAY, 2.0)
	if not animal.chaser:
		animals.voiced.emit(animal, family, "joue")

# Celui qui file : quelques bonds d'un côté, puis de l'autre.
func _lead(animal, family) -> bool:
	animal.chase_left -= 1
	var other := _partner(animal, family)
	if animal.chase_left <= 0 or other == null or other.chase_left <= 0:
		_end_chase(animal, family)
		return true
	if _roam(animal, family, 2.0, 4.5):
		animal.speed *= 1.2
		animal.then = Species.WATCH
		animal.then_time = animals.rng.randf_range(0.05, 0.4)
	else:
		animals._idle(animal, Species.WATCH, 0.3)
	return true

# Celui qui poursuit : droit vers l'autre ; vrai : rien d'autre à penser.
func follow(animal, family) -> bool:
	if animal.chase_left <= 0 or not animal.chaser:
		return false
	if animal.startled:
		animal.chase_left = 0
		return false
	# De la nourriture posée par terre : c'est plus intéressant.
	var moving: bool = animal.state == Species.WALK or animal.state == Species.BOUND
	if not animals.ground_food.is_empty() and (not moving or animal.food.is_finite()):
		var going: bool = animal.food.is_finite()
		if going or animals._go_to_food(animal, family):
			animal.chase_left = 0
			return not going
	var other := _partner(animal, family)
	if other == null or other.chase_left <= 0 or other.den != RIEN:
		_end_chase(animal, family)
		return true
	var here := _flat(animal.position)
	var there := _flat(other.position)
	var gap := here.distance_to(there)
	if gap > CHASE_KEEP:
		_end_chase(animal, family)
		return true
	if moving and animal.close and not animal.inside and animals._obstacle_ahead(animal, family):
		animals._idle(animal, Species.WATCH, 0.25)
		return true
	if gap < 0.7 or (moving and animal.target.distance_to(there) < 0.6):
		return true
	if not moving and animal.time_left > 0.0 and animal.state == Species.WATCH and animal.time_left < 0.3:
		return true
	var to := there - (there - here).normalized() * 0.45
	if animals.picks < animals.PICKS_PER_FRAME:
		animals.picks += 1
		if animals._path_ok(animal.position, to, family.info):
			animals._go(animal, to, Species.BOUND, float(family.info.run) * 1.15, Species.WATCH, 0.2)
		else:
			# Pas de chemin : il s'en lasse vite.
			animal.chase_left -= 1
	return true

# --- Prévenir les siens ---

# Le joueur approche, pas encore trop près : l'un d'eux se dresse, sa queue fouette ; les autres regardent.
func warn(animal, family, distance: float, limit: float) -> bool:
	# Accroupi, on ne les alerte pas.
	if animals.observer_quiet or limit <= 0.0 or distance > limit * WARN_REACH or animals.observer_speed < 0.4 or animals.clock - family.warned_at < WARN_EVERY:
		return false
	if animal.young or animal.airborne or animal.leaping or not animal.state in [Species.REST, Species.WATCH, Species.EAT, Species.GROOM, Species.DIG]:
		return false
	family.warned_at = animals.clock
	animal.nut = AUCUNE if not animal.carry else PORTE
	animals._idle(animal, Species.FLAG, WARN_TIME)
	animal.heading = atan2(animals.observer.x - animal.position.x, animals.observer.z - animal.position.z)
	animals.voiced.emit(animal, family, "alerte")
	animals._alert_family(animal, family)
	return true
