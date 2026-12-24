extends RefCounted
# 0.1.1.3 (#139) : la disposition du clavier (QWERTZ, QWERTY ou AZERTY) : celle de l'ordinateur, celle choisie à la main, et
# celle dont le jeu se sert pour les touches « par lettre » et les noms affichés (controls.gd).
# - PC : le système donne la lettre de chaque touche, à tout moment.
# - Web : aucun navigateur ne donne le nom du clavier. Chaque appui donne la place de la touche et sa lettre : c'est la voie
#   qui marche partout (la lettre Z suffit, sa place est différente sur les trois). En plus, getLayoutMap() répond parfois
#   avant le premier appui ; absente, refusée ou vide, rien ne change.
# Une place porte le nom de la touche sur un QWERTY (KEY_Z : la touche marquée Y d'un QWERTZ).

const AUTO := "auto"
const OTHER := "other"
const NAMES := {"qwertz": "QWERTZ", "qwerty": "QWERTY", "azerty": "AZERTY"}
# Avant 0.1.1.3, le M d'un AZERTY (à droite du L) n'était pas trouvé : pour relire les anciens controles.json.
const OLD_AZERTY := "old_azerty"
# Ce qui change par rapport à un QWERTY : {place: lettre}.
const MOVED := {
	"qwertz": {KEY_Y: KEY_Z, KEY_Z: KEY_Y},
	"qwerty": {},
	"azerty": {KEY_Q: KEY_A, KEY_A: KEY_Q, KEY_W: KEY_Z, KEY_Z: KEY_W, KEY_SEMICOLON: KEY_M, KEY_M: KEY_COMMA, KEY_COMMA: KEY_SEMICOLON},
	OLD_AZERTY: {KEY_Q: KEY_A, KEY_A: KEY_Q, KEY_W: KEY_Z, KEY_Z: KEY_W},
}
# Places où chercher une lettre : les 26 lettres, puis les touches à leur droite.
const PLACES := [KEY_A, KEY_B, KEY_C, KEY_D, KEY_E, KEY_F, KEY_G, KEY_H, KEY_I, KEY_J, KEY_K, KEY_L, KEY_M, KEY_N, KEY_O, KEY_P, KEY_Q, KEY_R, KEY_S, KEY_T, KEY_U, KEY_V, KEY_W, KEY_X, KEY_Y, KEY_Z, KEY_SEMICOLON, KEY_APOSTROPHE, KEY_COMMA, KEY_PERIOD, KEY_SLASH, KEY_BRACKETLEFT, KEY_BRACKETRIGHT]

# Cinq places suffisent pour distinguer les dispositions de NAMES.
const PROBES := [KEY_Q, KEY_A, KEY_W, KEY_Z, KEY_Y]

# Choix du joueur (controles.json) : AUTO, ou une disposition de NAMES.
static var choice := AUTO
# Web : la disposition reconnue (« » : pas encore), gardée dans controles.json pour la prochaine fois.
static var recognised := ""
# Web : réponse de getLayoutMap() : « » (pas encore), « yes » ou « no » ; et si la disposition reconnue vient d'un appui.
static var browser_answer := ""
static var by_press := false
static var _possible: Array = NAMES.keys()
# Les tests (sans fenêtre) se mettent dans un navigateur, ou donnent le clavier de l'ordinateur.
static var on_web := OS.has_feature("web")
static var pretended := ""
static var _callback: JavaScriptObject

# Sans fenêtre et sur le Web, le système ne dit rien (0.0.5.29 : une erreur à chaque appel).
static func _system_knows() -> bool:
	return not on_web and pretended.is_empty() and DisplayServer.get_name() != "headless"

# Clavier de l'ordinateur : une disposition de NAMES, OTHER, ou « » si on ne le sait pas.
static func computer() -> String:
	if on_web:
		return recognised
	if not _system_knows():
		return pretended
	var letters := PROBES.map(func(place: int) -> int: return DisplayServer.keyboard_get_keycode_from_physical(place))
	for name: String in NAMES:
		if letters == _probe_letters(name):
			return name
	return OTHER

# Les lettres aux places de PROBES, sur cette disposition.
static func _probe_letters(name: String) -> Array:
	return PROBES.map(func(place: int) -> int: return MOVED[name].get(place, place))

# Clavier dont le jeu se sert ; « » : inconnu, le jeu fait comme sur un QWERTY.
static func used() -> String:
	return computer() if choice == AUTO else choice

# Le jeu et l'ordinateur ne voient pas le même clavier (jamais en automatique : appelé pour chaque nom de touche affiché).
static func differs() -> bool:
	return choice != AUTO and not computer() in ["", choice]

static func name_of(layout: String) -> String:
	return NAMES.get(layout, "Autre clavier" if layout == OTHER else "Inconnu")

# Nom donné par le système (« Français (Suisse) ») ; « » s'il n'en donne pas.
static func system_name() -> String:
	var index := DisplayServer.keyboard_get_current_layout() if _system_knows() else -1
	return DisplayServer.keyboard_get_layout_name(index) if index >= 0 else ""

# Ce qui est marqué sur la touche à cette place.
static func letter_at(place: int) -> int:
	if _system_knows() and not differs():
		return DisplayServer.keyboard_get_label_from_physical(place)
	return MOVED.get(used(), {}).get(place, place)

# Place de la touche qui porte cette lettre.
static func place_of(letter: int, layout: String = used()) -> int:
	if _system_knows() and layout == computer():
		for place: int in PLACES:
			if DisplayServer.keyboard_get_keycode_from_physical(place) == letter:
				return place
		return letter
	var found: Variant = MOVED.get(layout, {}).find_key(letter)
	return letter if found == null else found

# Lettre A à Z d'un appui ; 0 : autre chose (touche morte, saisie japonaise ou chinoise, Ctrl ou Alt tenu).
static func letter_of(event: InputEventKey) -> int:
	if event.unicode == 0 or event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return 0
	var letter := String.chr(event.unicode).to_upper().unicode_at(0)
	return letter if letter >= KEY_A and letter <= KEY_Z else 0

# Web : un appui élimine les dispositions impossibles. Vrai si la disposition reconnue a changé.
static func learn(event: InputEventKey) -> bool:
	if not on_web:
		return false
	var place := event.physical_keycode
	var letter := letter_of(event)
	if letter == 0 or not place in PLACES:
		return false
	var fits := func(name: String) -> bool: return MOVED[name].get(place, place) == letter
	if not recognised.is_empty() and fits.call(recognised):
		return false
	var before := recognised
	_possible = _possible.filter(fits) if before.is_empty() else []
	if _possible.is_empty():
		_possible = NAMES.keys().filter(fits)
	recognised = _possible[0] if _possible.size() == 1 else ""
	by_press = not recognised.is_empty()
	return recognised != before

const ASK := """(function () {
	function answer(text) { try { window.orbmekaClavier(text); } catch (error) {} }
	try {
		navigator.keyboard.getLayoutMap().then(function (map) {
			answer(['KeyQ', 'KeyA', 'KeyW', 'KeyZ', 'KeyY'].map(function (code) { return map.get(code) || ''; }).join(','));
		}).catch(function () { answer(''); });
	} catch (error) { answer(''); }
})()"""

# Web : demander au navigateur ; changed est appelé à sa réponse (vrai : la disposition reconnue a changé). Fonction absente
# ou refusée : la réponse est vide. again : « Actualiser », sa réponse remplace ce qu'on savait.
static func ask_browser(changed: Callable, again := false) -> void:
	if again and browser_answer == "yes":
		recognised = ""
	if not OS.has_feature("web"):
		return
	_callback = JavaScriptBridge.create_callback(func(args: Array) -> void: changed.call(browser_said(str(args[0]) if args.size() > 0 else "")))
	JavaScriptBridge.get_interface("window").orbmekaClavier = _callback
	JavaScriptBridge.eval(ASK, true)

# Réponse du navigateur : les lettres aux places Q, A, W, Z et Y (« a,q,z,w,y »). Elle ne remplace pas une disposition déjà
# reconnue : le navigateur donne le premier clavier de l'ordinateur, pas toujours celui qui sert ; un appui est plus sûr.
static func browser_said(text: String) -> bool:
	browser_answer = "no"
	for name: String in NAMES:
		if text.to_upper() == ",".join(_probe_letters(name).map(OS.get_keycode_string)):
			browser_answer = "yes"
			if recognised.is_empty():
				recognised = name
				by_press = false
				return true
	return false
