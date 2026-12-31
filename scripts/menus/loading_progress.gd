extends RefCounted
# La barre de chargement d'un monde (0.1.4.1, #408, demande de l'utilisateur) : 1, 2, 3… jusqu'à 100, à peu près à la même vitesse, sans jamais reculer. Chaque étape y a
# une part proche de son temps ; la barre montre le temps passé sur le temps total prévu, corrigé à chaque image par ce qui reste vraiment et par la vitesse de ce PC.
# Elle n'attend jamais rien : le monde est prêt, elle est à 100 et on entre.

# Dans l'ordre où elles se font. GROUND : le sol des zones ; ARRIVAL : ce qui est là d'un coup (animaux, lumière) ; DETAILS : arbres, herbe, plantes, inventaire, shaders.
enum {PLAN, SEED, ANIMALS, WORLD, GROUND, ARRIVAL, DETAILS}
# Temps mesurés sur un PC (ms) ; seuls leurs rapports comptent. SEED : seulement un monde neuf, ou la première ouverture après une mise à jour qui change la graine.
const COSTS := {PLAN: 190.0, SEED: 1800.0, ANIMALS: 190.0, WORLD: 90.0, GROUND: 190.0, ARRIVAL: 50.0, DETAILS: 100.0}
# Web (et vieux PC) : toute la vue avant d'entrer (289 zones), et les shaders.
const COSTS_WHOLE := {PLAN: 190.0, SEED: 1800.0, ANIMALS: 190.0, WORLD: 200.0, GROUND: 2600.0, ARRIVAL: 60.0, DETAILS: 1100.0}
# Après une image qui a duré longtemps, elle rattrape son retard en plusieurs images : au plus CATCH_UP fois sa vitesse normale, ou CATCH_PART de ce qui manque.
const CATCH_UP := 1.3
const CATCH_PART := 0.3
const IMAGE_MS := 50.0
# La vitesse de ce PC compte peu à peu : au début, celle de la dernière ouverture, lue sur la graine seulement (la première fois, le reste prépare aussi des shaders).
const TRUST_MS := 150.0
static var pace := 1.0

var costs: Dictionary
var shown := 0.0
var _whole := false
var _began := 0
var _last := 0
var _stage := -1
var _stage_at := 0
# Durée de chaque étape (ms).
var spent: Dictionary = {}
# Temps passé à attendre la copie des sauvegardes de partie (ms) : il ne dit rien de la vitesse du PC.
var _waited := 0.0
# Quand cette copie a commencé à avancer.
var _copy_at := 0

func _init(known_plan: bool, whole: bool, now := Time.get_ticks_msec()) -> void:
	_whole = whole
	costs = (COSTS_WHOLE if whole else COSTS).duplicate()
	if known_plan:
		costs[SEED] = 0.0
	else:
		costs[PLAN] = 0.0
	_began = now
	_last = now
	_copy_at = now

# Ce qui reste (ms) à la copie, d'après sa part faite et le temps depuis qu'elle avance vraiment : sur le Web, elle attend la fin de la graine.
func copy_left(part: float, now := Time.get_ticks_msec()) -> float:
	if part <= 0.0:
		_copy_at = now
	return (now - _copy_at) * (1.0 - part) / part if part > 0.02 else 0.0

# Étape en cours et sa part faite (0 à 1 ; -1 : personne ne sait, compté au temps). copying : ce qui reste (ms) à la copie des sauvegardes de partie, qui se fait
# en même temps que la graine et qui doit finir avant l'étape WORLD. Rend ce que la barre montre.
func at(stage: int, share: float, copying := 0.0, now := Time.get_ticks_msec()) -> float:
	var passed := float(now - _last)
	_last = now
	if stage != _stage:
		_stage = stage
		_stage_at = now
	# Le plan gardé était abîmé : la graine se prépare quand même.
	if stage == SEED and share < 1.0 and costs[SEED] == 0.0:
		costs[SEED] = (COSTS_WHOLE if _whole else COSTS)[SEED]
	if stage == WORLD and copying > 0.0:
		_waited += passed
	else:
		spent[stage] = float(spent.get(stage, 0.0)) + passed
	if share < 0.0:
		share = minf((now - _stage_at) / maxf(costs[stage] * pace, 1.0), 0.95)
	var done := 0.0
	var before := 0.0
	var after := 0.0
	for each: int in costs:
		var part := 1.0 if each < stage else (clampf(share, 0.0, 1.0) if each == stage else 0.0)
		done += costs[each] * part
		if each < WORLD:
			before += costs[each] * (1.0 - part)
		else:
			after += costs[each] * (1.0 - part)
	var elapsed := float(now - _began)
	var speed := (elapsed - _waited + TRUST_MS * pace) / (done + TRUST_MS)
	var left := maxf(before * speed, copying) + after * speed
	if left <= 0.0:
		shown = 100.0
		return shown
	var total := maxf(elapsed + left, 1.0)
	var lived := minf(passed, IMAGE_MS)
	var step := 100.0 / total * lived * CATCH_UP
	var goal := 100.0 * elapsed / total
	# En avance (une copie qu'elle ne connaissait pas encore) : au lieu d'attendre, elle répartit ce qui lui manque sur le temps qui reste.
	if goal < shown:
		goal = shown + (100.0 - shown) * lived / maxf(left, lived)
	shown = maxf(shown, minf(minf(goal, shown + maxf(step, (goal - shown) * CATCH_PART)), 99.0))
	return shown

# Le monde est prêt.
func finish(now := Time.get_ticks_msec()) -> float:
	spent[_stage] = float(spent.get(_stage, 0.0)) + float(now - _last)
	var took := 0.0
	var expected := 0.0
	for each: int in [PLAN, SEED, ANIMALS]:
		took += float(spent.get(each, 0.0))
		expected += costs[each]
	pace = clampf(took / maxf(expected, 1.0), 0.3, 12.0)
	shown = 100.0
	return shown
