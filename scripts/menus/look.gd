extends RefCounted
# #485 (demande de l'utilisateur) : l'apparence « Automatique », sombre ou claire comme Windows. Le jeu et OrbMeka Bureau s'en servent tous les deux :
# rien du jeu n'est chargé ici.
const AUTO := "auto"
# Sans réponse du moteur (sans fenêtre, certains navigateurs) : l'apparence d'aujourd'hui.
const UNKNOWN := "default"
# Dans le fichier des réglages, à côté de « theme_mode » (stored et read).
const KEY := "theme_auto"
# Dans ceux d'OrbMeka Bureau (bureau.json), qui a son choix à lui (desk_options.gd). Lu ici : son écran en a besoin avant sa première image, et cette page-là est
# longue à charger (0,06 s, mesuré).
const DESK_KEY := "apparence"
const DESK_MODES := ["dark", "light", AUTO]

# Tests et captures : la réponse de Windows (« dark », « light », ou UNKNOWN : il ne le dit pas) ; "" : la vraie.
static var _pretended := ""
static var _watchers: Array[Callable] = []
static var _watching := false
static var _last := ""

# « auto » devient ce que dit Windows ; toute autre valeur revient telle quelle.
static func resolve(mode: String) -> String:
	if mode != AUTO:
		return mode
	if not _pretended.is_empty():
		return _pretended
	if not DisplayServer.is_dark_mode_supported():
		return UNKNOWN
	return "dark" if DisplayServer.is_dark_mode() else "light"

# Le choix d'OrbMeka Bureau, dans ses réglages. Absent, ou écrit autrement à la main dans le fichier : celui du départ.
static func of_desk(kept: Dictionary) -> String:
	return kept[DESK_KEY] if kept.get(DESK_KEY) is String and kept[DESK_KEY] in DESK_MODES else AUTO

# action, sans argument, est appelée chaque fois que Windows passe de sombre à clair ou l'inverse. Le moteur ne garde qu'une seule adresse à prévenir :
# la nôtre, qui prévient tous les écrans abonnés. Un écran effacé quitte la liste tout seul.
static func watch(action: Callable) -> void:
	_watchers = _watchers.filter(func(each: Callable) -> bool: return each.is_valid())
	if not action in _watchers:
		_watchers.append(action)
	if _watching:
		return
	_watching = true
	_last = resolve(AUTO)
	DisplayServer.set_system_theme_change_callback(_told)

# Windows prévient plusieurs fois de suite, et au milieu de ses propres messages : l'écran suit juste après, une seule fois.
static func _told() -> void:
	_tell.call_deferred()

static func _tell() -> void:
	var now := resolve(AUTO)
	if now == _last:
		return
	_last = now
	for each: Callable in _watchers.duplicate():
		if each.is_valid():
			each.call()

static func pretend(answer: String) -> void:
	_pretended = answer
	_tell()

# --- Dans le fichier des réglages ---
# Une version du jeu d'avant ne connaît pas « auto » : elle dirait que des réglages sont invalides, puis l'effacerait. « theme_mode » garde donc une
# valeur qu'elle connaît, celle de Windows à ce moment-là, et « theme_auto » la répète. Les deux différentes : le joueur a choisi un autre thème dans une
# de ces versions, et c'est son choix qui compte.
static func stored(mode: String) -> Dictionary:
	var shown := resolve(mode)
	return {"theme_mode": shown, KEY: shown} if mode == AUTO else {"theme_mode": shown}

# Ce que dit un fichier : « auto », ou son thème ; usual : quand il n'en dit rien.
static func read(found: Dictionary, usual: String) -> String:
	if not found.has("theme_mode"):
		return usual
	return AUTO if str(found.get(KEY, "")) == str(found.theme_mode) else str(found.theme_mode)
