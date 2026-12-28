extends RefCounted
# « Joueurs » (OrbMeka Bureau 0.3, #271, demande de l'utilisateur) : plusieurs personnes sur le même PC, chacune voit seulement ses instances, donc ses mondes et
# ses réglages. Ici, seulement la liste des joueurs et leurs codes ; le reste (à qui est une instance, « Mon jeu » de chacun, changer de joueur) : instances.gd.
# - joueurs.json, dans les paramètres du bureau : un pseudo, un numéro tiré au hasard, qui est le premier, l'empreinte de son code, et où il en était. Rien d'autre
#   sur personne, et rien n'est envoyé sur Internet ;
# - dans instance.json, seulement le numéro du joueur (KEY) : aucun dossier ne bouge. Sans joueur, ou d'un joueur inconnu ici : visible par tous ;
# - moins de deux joueurs, ou une liste illisible : tout est visible, rien n'est demandé. Un code oublié ou un fichier abîmé ne cache jamais un monde pour de bon.
# Un code ferme la porte dans OrbMeka, pas dans Windows : il n'est gardé nulle part tel quel, et n'est jamais écrit dans un journal ni dans un message.
# Lu aussi par le jeu (OrbMeka.exe ouvert directement prend « Mon jeu » du dernier joueur choisi). Rien du jeu n'est chargé ici.
const Folders = preload("res://scripts/launcher/world_folders.gd")
const INSTANCES := "res://scripts/launcher/instances.gd"
const FILE := "joueurs.json"
# Dans instance.json.
const KEY := "joueur"
# Celui du premier joueur est à part : s'il l'oublie, il efface ce fichier dans l'explorateur, et son code est enlevé (dit à l'écran, players_page.gd).
const FIRST_CODE := "code-du-premier-joueur.json"
const FIRST_NAME := "Premier joueur"
# Le numéro de cette liste. Plus grand : une version plus récente l'a écrite autrement ; lue, jamais récrite.
const FORMAT := 1
const FORMAT_KEY := "format"
const MAX_NAME := 20
# Tous les signes ; assez long pour un code tiré au hasard par un gestionnaire de mots de passe.
const CODE_LETTERS := [4, 128]
# Combien de fois l'empreinte est refaite : essayer tous les codes un par un prend alors du temps.
const TURNS := 100000

const UNREADABLE := "La liste des joueurs ne se lit pas : elle est abîmée, ou un autre programme s'en sert. Elle n'est pas remplacée, et toutes les instances restent visibles."
const NOT_KEPT := "Ce choix n'a pas pu être enregistré. Réessaie."

static var last_error := ""
# Le joueur entré depuis que ce programme est ouvert, avec son code s'il en a un.
static var entered := ""

static func file() -> String:
	return folder().path_join(FILE)

static func folder() -> String:
	return load(INSTANCES).own_settings("start")

# --- Lire ---

# Écrit à la main, ou à moitié perdu : ce qui ne va pas est laissé de côté ici, et reste dans le fichier.
static func _list(data: Dictionary) -> Array:
	var kept: Variant = data.get("joueurs")
	return (kept if kept is Array else []).filter(func(each: Variant) -> bool:
		return each is Dictionary and each.get("id") is String and not each.id.is_empty() and each.get("pseudo") is String)

# Coupé juste avant de mettre le nouveau à sa place, il ne reste que son .tmp : Folders.read le reprend. Sinon, plus de joueurs, et plus aucun code demandé.
static func _data() -> Dictionary:
	return Folders.read(file()) if load(INSTANCES).on() else {}

static func _first_in(list: Array) -> String:
	for each: Dictionary in list:
		if each.get("premier") == true:
			return each.id
	return "" if list.is_empty() else list[0].id

static func _now_in(data: Dictionary) -> String:
	var list := _list(data)
	var now := str(data.get("dernier", ""))
	return now if list.any(func(each: Dictionary) -> bool: return each.id == now) else _first_in(list)

# Le premier d'abord : [{"id", "name", "first", "now", "code": en a un}]. [] : jamais servi, ou illisible (unreadable).
static func all() -> Array:
	var data := _data()
	var list := _list(data)
	var first := _first_in(list)
	var now := _now_in(data)
	var result := list.map(func(each: Dictionary) -> Dictionary:
		return {"id": each.id, "name": each.pseudo, "first": each.id == first, "now": each.id == now, "code": _has_code(each, each.id == first)})
	return result.filter(func(each: Dictionary) -> bool: return each.first) + result.filter(func(each: Dictionary) -> bool: return not each.first)

static func unreadable() -> bool:
	return load(INSTANCES).on() and FileAccess.file_exists(file()) and Folders.unsure(file())

# Ce qu'il faut pour savoir à qui est une instance, lu une seule fois pour toute une liste ; {} : moins de deux joueurs, tout est à tout le monde.
# {"now": le joueur choisi, "name", "first": c'est le premier, "mine": où était son « Mon jeu », "ids": {numéro: pseudo}}.
static func view() -> Dictionary:
	var data := _data()
	var list := _list(data)
	if list.size() < 2:
		return {}
	var result := {"now": _now_in(data), "ids": {}}
	result.first = result.now == _first_in(list)
	for each: Dictionary in list:
		result.ids[each.id] = each.pseudo
		if each.id == result.now:
			result.name = each.pseudo
			result.mine = str(each.get("mon_jeu", ""))
	return result

static func known(id: String) -> bool:
	return _list(_data()).any(func(each: Dictionary) -> bool: return each.id == id)

static func first() -> String:
	return _first_in(_list(_data()))

# Où en était ce joueur, à partir du dossier des instances : {"mon_jeu", "choisie"}.
static func places(id: String) -> Dictionary:
	for each: Dictionary in _list(_data()):
		if each.id == id:
			return {"mon_jeu": str(each.get("mon_jeu", "")), "choisie": str(each.get("choisie", ""))}
	return {"mon_jeu": "", "choisie": ""}

# --- Écrire ---

# Le jeu et le bureau peuvent écrire en même temps : chacun son tour (Instances.in_turn), en relisant d'abord. action(les données) : vrai, elles s'écrivent.
static func _change(action: Callable) -> bool:
	last_error = ""
	var instances: GDScript = load(INSTANCES)
	if not instances.on():
		last_error = NOT_KEPT
	elif instances.bureau_too_new():
		last_error = instances.BUREAU_TOO_NEW
	elif not instances.in_turn(_change_now.bind(action)) and last_error.is_empty():
		last_error = NOT_KEPT
	return last_error.is_empty()

static func _change_now(action: Callable) -> bool:
	# Illisible maintenant : l'écrire effacerait les autres joueurs.
	if FileAccess.file_exists(file()) and Folders.unsure(file()):
		last_error = UNREADABLE
		return false
	var data := Folders.read(file())
	var number: Variant = data.get(FORMAT_KEY, FORMAT)
	if (number is float or number is int) and number > FORMAT:
		last_error = load(INSTANCES).BUREAU_TOO_NEW
		return false
	if not data.get("joueurs") is Array:
		data.joueurs = []
	if not action.call(data):
		return false
	data[FORMAT_KEY] = FORMAT
	return Folders.write(file(), data)

static func _one(data: Dictionary, id: String) -> Dictionary:
	for each: Dictionary in _list(data):
		if each.id == id:
			return each
	last_error = "Ce joueur n'est plus là."
	return {}

# Un pseudo qui va, ou "" (last_error). id : le sien peut rester.
static func clean(raw: String, id := "") -> String:
	last_error = ""
	var name := raw.strip_edges().strip_escapes()
	if name.is_empty() or name.length() > MAX_NAME:
		last_error = "Le pseudo a de 1 à %d lettres." % MAX_NAME
	elif _list(_data()).any(func(each: Dictionary) -> bool: return each.id != id and each.pseudo.to_lower() == name.to_lower()):
		last_error = "« %s » est déjà pris." % name
	return name if last_error.is_empty() else ""

# Celui qui est là avant tous les autres ; son numéro, ou "" (last_error). name : "" : FIRST_NAME, à changer quand on veut.
static func ensure_first(name := "") -> String:
	var done := [first()]
	if done[0].is_empty():
		_change(func(data: Dictionary) -> bool:
			# Une autre fenêtre vient de le faire.
			done[0] = _first_in(_list(data))
			if not done[0].is_empty():
				return true
			done[0] = _new_id(data)
			data.joueurs.append({"id": done[0], "pseudo": name if not name.is_empty() else FIRST_NAME, "premier": true})
			data.dernier = done[0]
			return true)
	return done[0] if last_error.is_empty() else ""

static func _new_id(data: Dictionary) -> String:
	while true:
		var id := OS.get_entropy(4).hex_encode()
		if not _list(data).any(func(each: Dictionary) -> bool: return each.id == id):
			return id
	return ""

# Un joueur de plus, pas encore choisi : son numéro, ou "" (last_error). Par Instances.add_player, qui s'occupe d'abord des instances déjà là.
static func add(raw: String) -> String:
	var name := clean(raw)
	if name.is_empty():
		return ""
	var made := [""]
	_change(func(data: Dictionary) -> bool:
		made[0] = _new_id(data)
		data.joueurs.append({"id": made[0], "pseudo": name})
		return true)
	return made[0] if last_error.is_empty() else ""

static func rename(id: String, raw: String) -> bool:
	var name := clean(raw, id)
	return not name.is_empty() and _change(func(data: Dictionary) -> bool:
		var one := _one(data, id)
		one.pseudo = name
		return one.has("id"))

# Seulement lui, dans la liste : ses instances d'abord (Instances.remove_player). Jamais le premier tant qu'il y en a d'autres.
static func remove(id: String) -> bool:
	return _change(func(data: Dictionary) -> bool:
		if id == _first_in(_list(data)):
			last_error = "Le premier joueur reste tant qu'il y en a d'autres."
			return false
		data.joueurs = data.joueurs.filter(func(each: Variant) -> bool: return not (each is Dictionary and each.get("id") == id))
		if data.get("dernier") == id:
			data.dernier = _first_in(_list(data))
		return true)

# Il devient le joueur choisi. from, left : celui d'avant, et où il en était, noté du même coup ({} : rien à noter).
static func pass_to(id: String, from := "", left := {}) -> bool:
	return _change(func(data: Dictionary) -> bool:
		if _one(data, id).is_empty():
			return false
		data.dernier = id
		for each: Dictionary in _list(data):
			if each.id == from:
				each.merge(left, true)
		return true)

static func note_places(id: String, now: Dictionary) -> bool:
	return _change(func(data: Dictionary) -> bool:
		var one := _one(data, id)
		one.merge(now, true)
		return one.has("id"))

# Une instance ou un dossier a changé de nom ou de place (adresses à partir du dossier des instances) : ce qui est noté pour chacun suit.
static func follow(from: String, to: String) -> void:
	var moved := func(place: String) -> String: return to + place.trim_prefix(from) if (place + "/").begins_with(from + "/") else place
	var changes := func(each: Dictionary) -> bool: return ["mon_jeu", "choisie"].any(func(key: String) -> bool: return moved.call(str(each.get(key, ""))) != str(each.get(key, "")))
	if not from.is_empty() and _list(_data()).any(changes):
		_change(func(data: Dictionary) -> bool:
			for each: Dictionary in _list(data).filter(changes):
				for key: String in ["mon_jeu", "choisie"]:
					each[key] = moved.call(str(each.get(key, "")))
			return true)

# --- Les codes ---

static func _code_file() -> String:
	return folder().path_join(FIRST_CODE)

static func _is_code(kept: Variant) -> bool:
	return kept is Dictionary and kept.get("empreinte") is String and kept.get("sel") is String and (kept.get("tours") is float or kept.get("tours") is int) \
		and kept.tours >= 1 and kept.tours <= TURNS * 10

# Illisible ou incomplet, il n'y en a pas : un fichier abîmé n'enferme personne.
static func _code_of(one: Dictionary, is_first: bool) -> Dictionary:
	var kept: Variant = Folders.read(_code_file()) if is_first else one.get("code")
	return kept if _is_code(kept) else {}

static func _has_code(one: Dictionary, is_first: bool) -> bool:
	return not _code_of(one, is_first).is_empty()

static func has_code(id: String) -> bool:
	var list := _list(_data())
	return list.any(func(each: Dictionary) -> bool: return each.id == id and _has_code(each, id == _first_in(list)))

static func _print_of(code: String, salt: String, turns: int) -> String:
	var salted := salt.to_utf8_buffer()
	var bytes := salted + code.to_utf8_buffer()
	for turn in range(turns):
		var sum := HashingContext.new()
		sum.start(HashingContext.HASH_SHA256)
		sum.update(bytes)
		bytes = sum.finish() + salted
	return bytes.slice(0, 32).hex_encode()

# Pareil quand il est choisi et quand il est donné : ni retour à la ligne ramené par un collage, ni espace au bord, même ceux qui ne se voient pas (insécable,
# de largeur nulle, marque du début d'un fichier).
const SPACES := " \u00a0\u200b\ufeff"

static func _tidy_code(raw: String) -> String:
	return raw.strip_escapes().lstrip(SPACES).rstrip(SPACES)

static func _fits(code: String, kept: Dictionary) -> bool:
	return not kept.is_empty() and _print_of(_tidy_code(code), kept.sel, int(kept.tours)) == kept.empreinte

# Le sien, ou celui du premier joueur, qui peut entrer partout. Sans code, la porte est ouverte.
static func opens(id: String, code: String) -> bool:
	if not has_code(id):
		return known(id)
	var list := _list(_data())
	var first_one := _first_in(list)
	return list.any(func(each: Dictionary) -> bool: return each.id in [id, first_one] and _fits(code, _code_of(each, each.id == first_one)))

# Le premier joueur, déjà entré : il va chez les autres sans leur code, et sans l'enlever (demande de l'utilisateur, 28.12).
static func leads() -> bool:
	return view().get("first", false) and not locked()

# "" : enlevé.
static func set_code(id: String, raw: String) -> bool:
	last_error = ""
	var code := _tidy_code(raw)
	if not code.is_empty() and (code.length() < CODE_LETTERS[0] or code.length() > CODE_LETTERS[1]):
		last_error = ("Ce code est trop long : %d signes, %d au plus." % [code.length(), CODE_LETTERS[1]]) if code.length() > CODE_LETTERS[1] else "Un code a au moins %d signes." % CODE_LETTERS[0]
		return false
	var kept := {}
	if not code.is_empty():
		var salt := OS.get_entropy(16).hex_encode()
		kept = {"empreinte": _print_of(code, salt, TURNS), "sel": salt, "tours": TURNS}
	if id != first():
		return _change(func(data: Dictionary) -> bool:
			var one := _one(data, id)
			one.erase("code")
			if not kept.is_empty():
				one.code = kept
			return one.has("id"))
	# Même tour, même refus si le bureau est d'une version plus récente ; la liste, elle, ne change pas.
	return _change(func(_data_now: Dictionary) -> bool:
		if not kept.is_empty():
			if Folders.write(_code_file(), kept):
				return true
			# Refusé, l'ancien est toujours là : le nouveau ne doit pas revenir le jour où ce fichier est effacé (« code oublié »).
			if FileAccess.file_exists(_code_file()):
				DirAccess.remove_absolute(_code_file() + ".tmp")
			return false
		for path: String in [_code_file() + ".tmp", _code_file()]:
			if FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK:
				return false
		return true)

# Vrai : ce programme vient de s'ouvrir, et le joueur choisi a un code qui n'a pas encore été donné. Rien d'autre ne se montre avant.
static func locked() -> bool:
	var seen := view()
	return not seen.is_empty() and seen.now != entered and has_code(seen.now)
