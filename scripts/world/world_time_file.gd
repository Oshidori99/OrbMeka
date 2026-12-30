extends RefCounted
# L'heure et le jour d'un monde, à part du joueur (0.1.4, #456, prépare le multijoueur) : temps.json, dans le dossier du monde.
# Seulement dans une instance à vrais dossiers (world.gd : save_id) ; ailleurs (Web, dossier OrbMeka), l'heure reste dans joueur.json, comme avant.
# joueur.json garde quand même ces 8 réglages : une version du jeu plus ancienne ne lit qu'eux. Quelle heure compte :
# - joueur.json SANS la marque « temps_du_monde » : une version plus ancienne l'a écrit en dernier (elle ne connaît pas la marque, donc ne la garde pas) : la sienne ;
# - AVEC la marque : temps.json, toujours écrit juste avant joueur.json ; absent ou abîmé : celle de joueur.json, la même au dernier enregistrement ;
# - pas de joueur.json (perdu, mis de côté) : temps.json s'il est là.
const Store = preload("res://scripts/world/world_store.gd")
const FILE := "temps.json"
const MARK := "temps_du_monde"
const FORMAT := 1
const NUMBERS := ["heure", "jour", "heure_normale", "jour_normal", "temps_decale"]
const SWITCHES := ["premier_jour_long", "jour_fige", "heure_figee"]
# Aucun jour, ni aucun écart en minutes, ne va jusque-là : au-delà, le fichier est abîmé.
const MOST := 1.0e9

static func valid(data: Dictionary) -> bool:
	if not data.has("heure") or not data.has("jour"):
		return false
	for key: String in NUMBERS:
		if data.has(key) and not ((data[key] is float or data[key] is int) and is_finite(float(data[key])) and absf(float(data[key])) < MOST):
			return false
	return SWITCHES.all(func(key: String) -> bool: return not data.has(key) or data[key] is bool)

# Seulement l'heure et le jour, dans ce que dit un joueur.json.
static func part_of(data: Dictionary) -> Dictionary:
	var result := {}
	for key: String in NUMBERS + SWITCHES:
		if data.has(key):
			result[key] = data[key]
	return result

# {"time": ce qui compte ({} : nouveau monde), "error": à dire au joueur, "held": un autre programme tient le fichier}. player : joueur.json, ou {}.
static func read(folder: String, player: Dictionary) -> Dictionary:
	if not player.is_empty() and not Store.is_true(player.get(MARK)):
		return {"time": part_of(player)}
	var saved := Store.read_json(folder.path_join(FILE), valid)
	if saved.has("held"):
		return {"time": {}, "held": true}
	if saved.has("data"):
		return {"time": part_of(saved.data)}
	return {"time": part_of(player), "error": saved.get("error", "")}

# Ce monde n'a encore jamais eu son heure à part : une copie de sécurité d'abord (app.gd). Un nouveau monde n'a rien à perdre.
static func first_time(folder: String) -> bool:
	if not Store.Files.found(folder.path_join(FILE)).is_empty():
		return false
	var file := Store.Files.found(folder.path_join(Store.PLAYER_FILE))
	if file.is_empty():
		return false
	var parser := JSON.new()
	return not (parser.parse(Store.Files.text_of(file)) == OK and parser.data is Dictionary and Store.is_true(parser.data.get(MARK)))

# temps.json d'abord, joueur.json ensuite, avec la même heure ; sans la marque (temps.json n'a pas pu s'écrire), c'est la sienne qui compte : arrêté entre les
# deux, aucune heure n'est perdue. apart : faux tant que ce monde n'a pas sa copie de sécurité.
static func save(folder: String, player: Dictionary, apart: bool) -> bool:
	if apart:
		var path := folder.path_join(FILE)
		# Ce qu'une version plus récente y a écrit reste.
		var parser := JSON.new()
		var before: Dictionary = parser.data if FileAccess.file_exists(path) and parser.parse(Store.Files.text_of(path)) == OK and parser.data is Dictionary else {}
		if Store.write_json(path, {"format": FORMAT}.merged(part_of(player)).merged(before)):
			player[MARK] = true
	return Store.write_json(folder.path_join(Store.PLAYER_FILE), player)
