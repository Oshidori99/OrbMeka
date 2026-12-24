extends RefCounted
# 0.1.2.4 (#199, #274) : les réglages du panneau de commandes, propres à chaque monde (« rules » dans worlds.json, « regles » dans
# monde.json) : seulement ceux qui ne sont pas d'origine. Une seule base pour « Attributs du monde » et « Réglages du joueur ».
# - La valeur d'origine reste la constante du jeu : le code lit Rules.value("degats/feu", 1.0) ou Rules.time("creuser/terre", 0.6).
# - Les listes (LISTS) disent ce qui se règle : une page, ses lignes ; command_rules.gd dessine n'importe laquelle.
# - Ils dorment dans un monde jamais passé en Créatif, sans mode développeur (choix de l'utilisateur, 24.12) : gardés, mais le jeu lit l'origine.
# Un réglage de plus : une ligne dans une liste (number, factor, switch…), et value, time, factor ou on là où sa valeur sert.
const LISTS := {"monde": "res://scripts/world/rules_world.gd", "joueur": "res://scripts/world/rules_player.gd"}
# Un temps réglé ne descend jamais plus bas (un temps de 0 empêcherait de creuser), sauf s'il est déjà plus court d'origine.
const MIN_SECONDS := 0.1
const BIG_STEP := 10.0
# Facteur de tous les temps ; « creuser/tout » : celui de tous les temps « creuser/… ».
const ALL_TIMES := "temps/tout"

# Réglages du monde ouvert (clé → nombre), et ce que le jeu lit : les mêmes, ou rien s'ils dorment.
static var stored := {}
static var active := {}
# Changés depuis le dernier enregistrement.
static var unsaved := false
static var _pages := {}
static var _rows := {}

# --- Lire (dans le jeu) ---

static func value(key: String, origin: float) -> float:
	return float(active.get(key, origin))

static func factor(key: String) -> float:
	return value(key, 1.0)

static func on(key: String) -> bool:
	return value(key, 0.0) > 0.0

# Des points de dégâts d'un coup (le facteur du danger s'applique ensuite, world_survival.gd, ruled_damage).
static func points(key: String, origin: int) -> int:
	return origin if active.is_empty() else roundi(value(key, origin))

# Un temps : sa valeur, puis le facteur de son groupe et celui de tous les temps.
static func time(key: String, origin: float) -> float:
	if active.is_empty() or is_inf(origin):
		return origin
	return maxf(value(key, origin) * factor(key.get_slice("/", 0) + "/tout") * factor(ALL_TIMES), minf(MIN_SECONDS, origin))

# 0.1.2.5 (#435) : un temps avec un outil (« creuser/pioche_pierre/terre »). Tant qu'il n'est pas réglé lui-même, il suit le temps de base
# (hand : à la main, d'ordinaire) dans la même proportion ; puis les mêmes facteurs. La qualité de l'outil s'applique ensuite, là où il sert.
static func tool_time(key: String, origin: float, hand: String, hand_origin: float) -> float:
	if active.is_empty() or is_inf(origin):
		return origin
	return maxf(_followed(active, key, origin, hand, hand_origin) * factor(key.get_slice("/", 0) + "/tout") * factor(ALL_TIMES), minf(MIN_SECONDS, origin))

static func _followed(values: Dictionary, key: String, origin: float, hand: String, hand_origin: float) -> float:
	return float(values[key]) if values.has(key) else float(values.get(hand, hand_origin)) * origin / hand_origin

# --- Une ligne du panneau ---

# Le nombre montré : celui qu'on a réglé, sinon l'origine (un outil : ce qui suit le temps à la main).
static func shown(row: Dictionary) -> float:
	if row.has("hand"):
		return clampf(_followed(stored, row.key, row.origin, row.hand, row.hand_origin), minf(row.low, row.origin), row.high)
	return float(stored.get(row.key, row.origin))

static func changed(row: Dictionary) -> bool:
	return stored.has(row.key)

# Le temps du jeu, facteurs compris.
static func real_time(row: Dictionary) -> float:
	return tool_time(row.key, row.origin, row.hand, row.hand_origin) if row.has("hand") else time(row.key, row.origin)

# Revenir à l'origine (un outil : suivre de nouveau la main).
static func forget(key: String) -> void:
	if stored.erase(key):
		unsaved = true

# --- Le monde ouvert ---

static func enter(values: Dictionary, allowed: bool) -> void:
	stored = {}
	for key: String in values:
		_keep(key, float(values[key]))
	unsaved = false
	wake(allowed)

static func leave() -> void:
	enter({}, false)

# Monde déjà passé en Créatif, ou mode développeur : les réglages comptent ; sinon ils dorment.
static func wake(allowed: bool) -> void:
	active = stored if allowed else {}

static func put(key: String, wanted: float) -> void:
	_keep(key, wanted)
	unsaved = true

# Ramenée entre ses bornes ; d'origine : plus gardée. Une clé inconnue (version plus récente du jeu) est gardée telle quelle.
static func _keep(key: String, wanted: float) -> void:
	var row := row_of(key)
	if not row.is_empty():
		wanted = clampf(wanted, row.low, row.high)
		# Un outil réglé comme à l'origine est gardé : sinon il suivrait de nouveau la main.
		if is_equal_approx(wanted, row.origin) and not row.has("hand"):
			stored.erase(key)
			return
	stored[key] = wanted

# --- Les listes ---

# Pages d'une liste : {chemin : « name », « image », et « rows » (ses lignes) ; sans « rows » : un dossier ; « note » : une phrase}.
static func pages(list: String) -> Dictionary:
	if not _pages.has(list):
		_pages[list] = load(LISTS[list]).pages()
	return _pages[list]

static func row_of(key: String) -> Dictionary:
	if _rows.is_empty():
		for list: String in LISTS:
			for page: Dictionary in pages(list).values():
				for row: Dictionary in page.get("rows", []):
					_rows[row.key] = row
	return _rows.get(key, {})

# Une ligne. step : le petit cran (−, +), le grand en vaut dix (BIG_STEP). image : un objet du jeu (Inventory.ITEMS), sinon une image des menus.
static func number(key: String, name: String, image: String, origin: float, low: float, high: float, step: float, unit: String) -> Dictionary:
	return {"key": key, "name": name, "image": image, "origin": origin, "low": low, "high": high, "step": step, "unit": unit}

# Un temps en secondes, lu avec time : la page montre aussi le résultat quand un facteur le change.
static func seconds(key: String, name: String, image: String, origin: float, high := 60.0) -> Dictionary:
	var row := number(key, name, image, origin, MIN_SECONDS, high, 0.1, "s")
	row.time = true
	return row

# 0.1.2.5 : un temps avec un outil, lu avec tool_time ; hand, hand_origin : la clé et l'origine du temps qu'il suit.
static func tool_seconds(key: String, name: String, image: String, origin: float, hand: String, hand_origin: float, high := 60.0) -> Dictionary:
	var row := seconds(key, name, image, origin, high)
	row.hand = hand
	row.hand_origin = hand_origin
	return row

# Des points de vie perdus à chaque coup ; group : son facteur (« degats/animaux »), pour écrire le vrai résultat.
static func hit(key: String, name: String, image: String, origin: int, group: String) -> Dictionary:
	var row := number(key, name, image, origin, 0.0, 100.0, 1.0, "pts")
	row.hit = group
	return row

# Un facteur, écrit en pourcentage : 1.0 = 100 %.
static func multiplier(key: String, name: String, image: String, low := 0.1, high := 4.0) -> Dictionary:
	return number(key, name, image, 1.0, low, high, 0.01, "%")

static func switch(key: String, name: String, image: String) -> Dictionary:
	var row := number(key, name, image, 0.0, 0.0, 1.0, 1.0, "")
	row.switch = true
	return row
