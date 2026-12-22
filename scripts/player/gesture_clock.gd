extends RefCounted
# 0.0.8.67 (demandes de l'utilisateur : des coups plus réalistes et plus lisibles, avec un vrai élan, et le moment exact
# de l'impact noté pour y caler les sons plus tard) : l'horloge d'un coup (hache, pioche, creuser et casser à la main).
# Les coups viennent de Blender (sources_blender/personnages/animer_personnages.py → character_animations.gd) : chaque
# clip note « arme » (fin de l'élan : l'outil est levé, prêt), « impacts » (le choc) et « relance » (le clip qui va de
# l'impact à l'outil relevé, pour enchaîner). L'horloge dit, à chaque image, quel clip montrer (part) et à quel instant
# (u, de 0 à 1) : la main de la première personne (first_person_hand.gd) et le corps (character_rig.gd) montrent le même
# instant du même coup. Elle envoie « impact » au moment exact du choc.
# Deux façons de la faire tourner :
# - strike : un coup déclenché par un clic (creuser et casser au rythme du clic). Ce que fait le clic est immédiat :
#   l'outil part déjà levé et frappe LEAD s plus tard. Si le clic reste maintenu (interval : le temps jusqu'au coup
#   suivant), l'outil se relève pendant ce temps et attend, prêt ; clic relâché (release) : il revient au repos.
# - drive : un travail qui dure (abattre, couper, creuser en Survie), compté en coups (plan) : le monde donne son temps
#   à chaque image, les coups tombent pile aux moments prévus (le premier après son élan, les suivants toutes les
#   « period » secondes). La durée du travail reste celle d'avant : c'est le rythme des coups qui s'y adapte (un peu plus
#   lent ou plus rapide), et la frappe elle-même garde sa vraie vitesse.
signal impact(clip: String)

const Animations = preload("res://scripts/player/character_animations.gd")
enum {IDLE, ENTREE, FRAPPE, RETOUR, RELANCE, TENUE, FONDU, BOUCLE}
# Coup déclenché par un clic : l'impact arrive après ce temps (s).
const LEAD := 0.07
# Fondu quand le geste saute d'un instant à un autre (s), et quand il est abandonné (retour à la pose normale).
const CUT := 0.06
const FADE := 0.15
const WEIGHT_IN := 0.05
# Le monde ne donne plus son temps : le travail est fini (ou lâché) après ce délai (s).
const DRIVE_LEFT := 0.1
# Un travail compté en coups : son rythme s'adapte à sa durée, entre ces deux limites (1 : le rythme du clip).
const MIN_SCALE := 0.55
const MAX_SCALE := 1.6
# Part du retour passée dans le petit rebond après l'impact (animer_personnages.py, REBOND).
const REBOUND := 0.16

# Ce qu'il faut montrer : « part » (le clip du coup ou sa relance) à l'instant u, avec le poids weight (0 : la pose
# normale, 1 : le coup) ; pendant un fondu (blend < 1) : depuis from_part à l'instant from_u.
var clip := ""
var phase := IDLE
var part := ""
var u := 0.0
var weight := 0.0
var from_part := ""
var from_u := 0.0
var blend := 1.0
var _rate := 0.0
var _repeat := 0.0
var _hold := 0.0
var _time := 0.0
var _first := 0.0
var _period := 1.0
var _drive_left := 0.0
var _fresh := false
var _struck := 0

static var _specs := {}

# Les moments d'un coup : durée (s), armé et impact (parts de la durée), relance (clip et durée), frappe (durée, s).
static func spec(name: String) -> Dictionary:
	if _specs.has(name):
		return _specs[name]
	var data: Dictionary = Animations.CLIPS.get(name, {})
	# 0.0.8.75 : un coup a un armé ; les autres gestes ne notent que leur moment (« impacts » seul).
	if data.is_empty() or not data.has("arme") or not data.has("impacts") or (data.impacts as Array).is_empty():
		return {}
	var seconds := float(data.secondes)
	var armed := float(data.arme)
	var hit := float(data.impacts[0])
	var again: String = data.get("relance", "")
	var made := {"seconds": seconds, "arme": armed, "impact": hit, "relance": again, "relance_seconds": float(Animations.CLIPS[again].secondes) if Animations.CLIPS.has(again) else seconds, "strike": (hit - armed) * seconds}
	_specs[name] = made
	return made

static func is_strike(name: String) -> bool:
	return not spec(name).is_empty()

# Un travail de « seconds » secondes fait en coups : leur nombre (count), le moment du premier impact (first, s) et le
# temps entre deux impacts (period, s). Le dernier impact tombe à la fin du travail (à « seconds », sauf quand un seul
# coup devrait être bien plus lent ou plus rapide que nature).
static func plan(name: String, seconds: float) -> Dictionary:
	var made := spec(name)
	if made.is_empty():
		return {"count": 1, "first": maxf(seconds, 0.0), "period": 1.0}
	var first: float = made.impact * made.seconds
	var period: float = made.relance_seconds + made.strike
	var count := maxi(1, roundi((seconds - first) / period) + 1)
	var scale := clampf(seconds / (first + (count - 1) * period), MIN_SCALE, MAX_SCALE)
	return {"count": count, "first": first * scale, "period": period * scale}

# Coups déjà portés au temps « time » d'un travail (plan).
static func struck(made: Dictionary, time: float) -> int:
	if time < float(made.first) - 0.00001:
		return 0
	return mini(int(floor((time - float(made.first)) / float(made.period) + 0.00001)) + 1, int(made.count))

func active() -> bool:
	return phase != IDLE

func driven() -> bool:
	return _drive_left > 0.0

func _cut() -> void:
	if weight > 0.0 and part != "":
		from_part = part
		from_u = u
		blend = 0.0
	else:
		blend = 1.0

func _stop() -> void:
	phase = IDLE
	clip = ""
	part = ""
	weight = 0.0
	blend = 1.0
	_repeat = 0.0

# Un coup déclenché par un clic ; interval : le temps jusqu'au coup suivant si le clic reste maintenu (0 : un seul coup).
func strike(name: String, interval: float = 0.0) -> void:
	var made := spec(name)
	if made.is_empty() or driven():
		return
	_cut()
	clip = name
	part = name
	phase = FRAPPE
	u = made.arme
	_rate = (float(made.impact) - float(made.arme)) / LEAD
	_repeat = maxf(interval, 0.0)

# 0.0.9.36 (#364) : un geste sans coup, en boucle (la pelote qu'on agite) pendant « seconds » s (relancé : prolongé).
func loop(name: String, seconds: float) -> void:
	if driven() or not bool(Animations.CLIPS.get(name, {}).get("boucle", false)):
		return
	if phase != BOUCLE or clip != name:
		_cut()
		clip = name
		part = name
		u = 0.0
	phase = BOUCLE
	_rate = 1.0 / float(Animations.CLIPS[name].secondes)
	_hold = seconds

# Le clic est relâché : pas de coup suivant.
func release() -> void:
	_repeat = 0.0
	if phase == RELANCE or phase == TENUE:
		phase = FONDU

# Un travail compté en coups (plan) : le monde donne son temps à chaque image.
func drive(name: String, time: float, first: float, period: float) -> void:
	var made := spec(name)
	if made.is_empty():
		return
	var restarted := clip != name or not driven() or time < _time - 0.05
	if restarted:
		_cut()
	clip = name
	_first = maxf(first, 0.001)
	_period = maxf(period, 0.001)
	if restarted:
		_struck = _struck_at(time)
	_time = time
	_fresh = true
	_drive_left = DRIVE_LEFT
	_repeat = 0.0
	_follow()

# 0.0.8.84 : le monde arrête de mener le geste tout de suite (l'élan du lancer, relâché) : un coup peut suivre.
func let_go() -> void:
	_drive_left = 0.0

func _struck_at(time: float) -> int:
	return 0 if time < _first - 0.00001 else int(floor((time - _first) / _period + 0.00001)) + 1

# Où en est le coup au temps du travail : élan puis frappe (premier coup), relance puis frappe (les suivants).
func _follow() -> void:
	var made := spec(clip)
	var strike_seconds := minf(float(made.strike), minf(_first, _period) * 0.5)
	var done := _struck_at(_time)
	if done > _struck:
		impact.emit(clip)
	_struck = done
	if done == 0:
		var swing := _first - strike_seconds
		part = clip
		if _time < swing:
			phase = ENTREE
			u = float(made.arme) * _time / maxf(swing, 0.001)
		else:
			phase = FRAPPE
			u = lerpf(made.arme, made.impact, (_time - swing) / strike_seconds)
		return
	var into := maxf(_time - _first - (done - 1) * _period, 0.0)
	var lift := _period - strike_seconds
	if into < lift:
		phase = RELANCE
		part = made.relance
		u = into / lift
		_hold = into
	else:
		phase = FRAPPE
		part = clip
		u = lerpf(made.arme, made.impact, (into - lift) / strike_seconds)

# Le monde ne donne plus son temps : juste après un impact (travail fini), le geste revient au repos par son retour ;
# sinon (clic relâché pendant l'élan) il est abandonné.
func _end_drive() -> void:
	_drive_left = 0.0
	var made := spec(clip)
	if made.is_empty():
		_stop()
		return
	if phase == RELANCE and _hold < 0.3:
		_cut()
		phase = RETOUR
		part = clip
		u = float(made.impact) + (1.0 - float(made.impact)) * REBOUND
		_rate = 1.0 / float(made.seconds)
	else:
		phase = FONDU

func tick(delta: float) -> void:
	if blend < 1.0:
		blend = minf(1.0, blend + delta / CUT)
	if _drive_left > 0.0:
		_drive_left -= delta
		if _fresh:
			_fresh = false
		else:
			_time += delta
		if _drive_left <= 0.0:
			_end_drive()
		else:
			_follow()
			weight = move_toward(weight, 1.0, delta / WEIGHT_IN)
		return
	if phase == IDLE:
		return
	if phase == BOUCLE or (phase == FONDU and spec(clip).is_empty() and Animations.CLIPS.has(clip)):
		u = fposmod(u + _rate * delta, 1.0)
		_hold -= delta
		weight = move_toward(weight, 1.0 if _hold > 0.0 else 0.0, delta / FADE)
		if _hold <= 0.0 and weight <= 0.0:
			_stop()
		return
	var made := spec(clip)
	if made.is_empty():
		_stop()
		return
	match phase:
		FRAPPE:
			weight = move_toward(weight, 1.0, delta / WEIGHT_IN)
			u += _rate * delta
			if u >= float(made.impact):
				u = made.impact
				weight = 1.0
				impact.emit(clip)
				if _repeat > 0.0 and made.relance != "":
					# Le clic est maintenu : l'outil se relève, prêt un peu avant le coup suivant.
					phase = RELANCE
					part = made.relance
					u = 0.0
					_rate = 1.0 / clampf(_repeat - LEAD - 0.03, 0.1, float(made.relance_seconds))
					_hold = _repeat + 0.3
				else:
					phase = RETOUR
					_rate = 1.0 / float(made.seconds)
		RETOUR:
			u += _rate * delta
			if u >= 1.0:
				_stop()
		RELANCE:
			u = minf(u + _rate * delta, 1.0)
			_hold -= delta
			if _hold <= 0.0:
				phase = FONDU
			elif u >= 1.0:
				phase = TENUE
		TENUE:
			_hold -= delta
			if _hold <= 0.0:
				phase = FONDU
		FONDU:
			weight = move_toward(weight, 0.0, delta / FADE)
			if weight <= 0.0:
				_stop()
		_:
			# Élan resté sans suite (le monde ne pilote plus) : abandonné.
			phase = FONDU
