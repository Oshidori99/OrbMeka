extends RefCounted
# 0.0.8.27 (#160, demandes de l'utilisateur) : jour et nuit. Une journée dure 24 minutes : 1 seconde = 1 minute du jeu.
# Un nouveau monde commence à 6 h 30 (0.0.9.6.3 ; 8 h avant) ; le soleil se lève à 6 h 30 et se couche à 22 h (choix de
# l'utilisateur ; le premier jour d'un nouveau monde, plus tard : voir first_day_sun). Le jour, le
# soleil passe de l'est (lever) à l'ouest (coucher) et monte jusqu'à SUN_TOP degrés ; la nuit, la lune fait de même,
# moins haut, d'une lumière faible et bleutée, sans ombres (plus léger). Autour du lever et du coucher : l'aube et le
# crépuscule (TWILIGHT minutes), ciel et lumière plus chauds. La nuit est noire, seule la lune éclaire (0.0.8.80).
# Tout se calcule ici (fonctions pures, testées) ; world.gd applique la lumière, le ciel et la brume.
const DAY := 1440.0
const START := 390.0
const SUNRISE := 390.0
const SUNSET := 1320.0
const MINUTES_PER_SECOND := 1.0
const SUN_TOP := 62.0
const MOON_TOP := 38.0
# Minutes de part et d'autre du lever et du coucher où la lumière monte ou descend.
const TWILIGHT := 45.0
# Lumière de la nuit (part de celle du jour). 0.0.8.43 (demande de l'utilisateur : une nuit vraiment complète, avec la
# lune et ses phases) : nuit noire par nouvelle lune, un peu de lumière bleutée par pleine lune (NIGHT_*_FULL).
# 0.0.8.80 (#279, demande de l'utilisateur : le ciel n'est pas complètement noir la nuit ; seule la lune doit éclairer, la
# pleine lune bien) : par nouvelle lune, ni lumière directe ni presque rien autour (avant 0,02 et 0,03) ; la lune
# éclaire selon sa part éclairée à la puissance MOON_CURVE (un quartier : environ 18 % de la pleine lune, comme en vrai
# elle éclaire bien moins que la moitié) ; la pleine lune un peu plus qu'avant (0,18 au lieu de 0,12).
const NIGHT_SUN := 0.0
const NIGHT_AMBIENT := 0.004
const NIGHT_SUN_FULL := 0.18
const NIGHT_AMBIENT_FULL := 0.1
const MOON_CURVE := 2.5
# Couleurs : jour (celles d'avant 0.0.8.27), crépuscule, nuit.
# 0.0.9.13 (#348, demande de l'utilisateur : un ciel plus bleu) : avant #428de0 et #b9e2fa.
const DAY_TOP := Color("#2e78e2")
const DAY_HORIZON := Color("#a6d3f6")
const DUSK_TOP := Color("#5a6fae")
const DUSK_HORIZON := Color("#f0a46a")
# 0.0.8.80 (#279) : le ciel de nuit noir par nouvelle lune, bleu nuit seulement par pleine lune (avant toujours #04081a).
const NIGHT_TOP := Color("#000000")
const NIGHT_HORIZON := Color("#010204")
const MOON_NIGHT_TOP := Color("#050c22")
const MOON_NIGHT_HORIZON := Color("#0e1830")
const SUN_COLOR := Color("#fff1d8")
const LOW_SUN_COLOR := Color("#ffb878")
const MOON_COLOR := Color("#a8bcff")
const DAY_AMBIENT := Color("#dbe7ed")
const NIGHT_AMBIENT_COLOR := Color("#7c8fb8")

static func day_wrap(minutes: float) -> float:
	return fposmod(minutes, DAY)

# 0.0.9.6.3 (demande de l'utilisateur : que le joueur ait le temps de tout faire le premier jour) : le premier jour d'un
# nouveau monde, la nuit ne commence à tomber qu'à minuit (FIRST_DUSK) au lieu de 21 h 15 : coucher à 0 h 45, nuit
# noire vers 1 h 30, lever normal à 6 h 30 (nuit plus courte). Les jours suivants : comme d'habitude. Donne l'heure « du
# soleil » (celle à passer aux fonctions de lumière et de ciel) pour l'heure de l'horloge et le jour (day : 0 = premier).
# Sans saut : la journée est étirée jusqu'au crépuscule, le crépuscule garde sa durée, la nuit est raccourcie.
const FIRST_DUSK := 1440.0
static func first_day_sun(minutes: float, day: int) -> float:
	var at := float(day) * DAY + day_wrap(minutes)
	if day < 0 or at <= SUNRISE or at >= DAY + SUNRISE:
		return day_wrap(minutes)
	var dusk_from := SUNSET - TWILIGHT
	var dark_from := SUNSET + TWILIGHT
	var dawn_from := DAY + SUNRISE - TWILIGHT
	var dark_clock := FIRST_DUSK + 2.0 * TWILIGHT
	if at < FIRST_DUSK:
		return SUNRISE + (at - SUNRISE) * (dusk_from - SUNRISE) / (FIRST_DUSK - SUNRISE)
	if at < dark_clock:
		return at - (FIRST_DUSK - dusk_from)
	if at < dawn_from:
		return day_wrap(dark_from + (at - dark_clock) * (dawn_from - dark_from) / (dawn_from - dark_clock))
	return day_wrap(at)

static func is_day(minutes: float) -> bool:
	var t := day_wrap(minutes)
	return t >= SUNRISE and t < SUNSET

# Part du chemin du soleil (jour) ou de la lune (nuit) : 0 au lever, 1 au coucher.
static func progress(minutes: float) -> float:
	var t := day_wrap(minutes)
	if is_day(t):
		return (t - SUNRISE) / (SUNSET - SUNRISE)
	var night := DAY - (SUNSET - SUNRISE)
	return fposmod(t - SUNSET, DAY) / night

# Hauteur du soleil (degrés ; négative la nuit, sous l'horizon).
static func sun_height(minutes: float) -> float:
	var share := progress(minutes)
	if is_day(minutes):
		return sin(PI * share) * SUN_TOP
	return -sin(PI * share) * SUN_TOP

# Jour : 1 ; nuit : 0 ; entre les deux à l'aube et au crépuscule (TWILIGHT minutes avant et après).
static func daylight(minutes: float) -> float:
	var t := day_wrap(minutes)
	var after_rise := t - SUNRISE
	var before_set := SUNSET - t
	if after_rise < -DAY * 0.5:
		after_rise += DAY
	var up := smoothstep(-TWILIGHT, TWILIGHT, after_rise)
	var down := smoothstep(-TWILIGHT, TWILIGHT, before_set)
	return clampf(minf(up, down), 0.0, 1.0)

# Aube et crépuscule : 1 tout près du lever ou du coucher, 0 loin d'eux.
static func dusk(minutes: float) -> float:
	var t := day_wrap(minutes)
	var gap := minf(absf(t - SUNRISE), absf(t - SUNSET))
	return 1.0 - smoothstep(0.0, TWILIGHT * 2.0, gap)

# Rotation (degrés) de la lumière : le soleil le jour, la lune la nuit ; d'est en ouest.
static func light_rotation(minutes: float) -> Vector3:
	var share := progress(minutes)
	var top := SUN_TOP if is_day(minutes) else MOON_TOP
	var height := maxf(sin(PI * share) * top, 4.0)
	return Vector3(-height, lerpf(100.0, -100.0, share), 0.0)

# Part de la lumière directe (1 = le soleil de midi d'avant) : soleil le jour, la lune faible la nuit.
# 0.0.8.43 : moon : part de la lune éclairée (0 nouvelle lune, 1 pleine lune ; moon_light).
static func light_share(minutes: float, moon: float = 1.0) -> float:
	var day := daylight(minutes)
	var low := clampf(sun_height(minutes) / 25.0, 0.35, 1.0) if is_day(minutes) else 0.35
	return lerpf(lerpf(NIGHT_SUN, NIGHT_SUN_FULL, moon_strength(moon)), low, day)

static func ambient_share(minutes: float, moon: float = 1.0) -> float:
	return lerpf(lerpf(NIGHT_AMBIENT, NIGHT_AMBIENT_FULL, moon_strength(moon)), 1.0, daylight(minutes))

# 0.0.8.80 : ce qu'éclaire la lune (0 à 1) selon sa part éclairée : peu jusqu'aux quartiers, bien à la pleine lune.
static func moon_strength(moon: float) -> float:
	return pow(clampf(moon, 0.0, 1.0), MOON_CURVE)

static func light_color(minutes: float) -> Color:
	var day := daylight(minutes)
	var warm := SUN_COLOR.lerp(LOW_SUN_COLOR, dusk(minutes))
	return MOON_COLOR.lerp(warm, day)

static func ambient_color(minutes: float) -> Color:
	return NIGHT_AMBIENT_COLOR.lerp(DAY_AMBIENT, daylight(minutes))

static func sky_top(minutes: float, moon: float = 0.0) -> Color:
	var day := daylight(minutes)
	var night := NIGHT_TOP.lerp(MOON_NIGHT_TOP, moon_strength(moon))
	return night.lerp(DAY_TOP.lerp(DUSK_TOP, dusk(minutes) * 0.6), day)

static func sky_horizon(minutes: float, moon: float = 0.0) -> Color:
	var day := daylight(minutes)
	var twilight := dusk(minutes)
	var night := NIGHT_HORIZON.lerp(MOON_NIGHT_HORIZON, moon_strength(moon))
	# Au crépuscule, l'horizon reste coloré un peu après le coucher.
	return night.lerp(DAY_HORIZON.lerp(DUSK_HORIZON, twilight), maxf(day, twilight * 0.9))

# --- 0.0.8.43 (demande de l'utilisateur : la lune et ses phases, comme dans la vraie vie) ---
# Phase de la lune (0 nouvelle lune, 0,5 pleine lune) : selon les jours passés et la durée du cycle (jours de jeu ; en
# vrai, environ 29,5 : 28 par défaut, ou 8 pour la voir changer plus vite). Un nouveau monde commence au premier
# croissant (MOON_START).
const MOON_DAYS := 28
const MOON_START := 0.15

static func moon_phase(day_count: int, minutes: float, cycle_days: int = MOON_DAYS) -> float:
	return fposmod(MOON_START + (float(day_count) + day_wrap(minutes) / DAY) / maxf(float(cycle_days), 1.0), 1.0)

# Part éclairée de la lune (0 à 1).
static func moon_light(phase: float) -> float:
	return (1.0 - cos(TAU * phase)) * 0.5

static func moon_name(phase: float) -> String:
	var names := ["Nouvelle lune", "Premier croissant", "Premier quartier", "Lune gibbeuse croissante", "Pleine lune", "Lune gibbeuse décroissante", "Dernier quartier", "Dernier croissant"]
	return names[int(round(fposmod(phase, 1.0) * 8.0)) % 8]

static func clock_text(minutes: float) -> String:
	var t := int(floor(day_wrap(minutes)))
	return "%02d:%02d" % [t / 60, t % 60]
