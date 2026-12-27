extends RefCounted
# 0.1.2.6 (#370, demande de l'utilisateur) : le pinceau (Alt + B) : ce que fait le clic gauche. Seulement des règles et leur
# sauvegarde, aucun nœud : le menu (scripts/items/brush_menu.gd) les montre et les change, le joueur et le monde les lisent.
# - Auto (par défaut) : le geste évident selon ce qu'on vise et ce qu'on tient (resolve) ;
# - des cases Oui / Non (ACTIONS) : une case allume celle dont elle a besoin, et l'éteindre éteint celles qui en dépendent
#   (toggle) : jamais de mélange impossible ;
# - une forme et ses dimensions, avec une limite de sous-cellules par geste (limit) : cube (un seul côté), pavé (trois), escaliers ;
# - la place d'un cube ou d'un pavé : où l'on vise ou au niveau des pieds (at_feet), décalée (offset), tournée (turns) ;
# - les pinceaux du joueur, avec un nom, rangés dans ses dossiers, et ses favoris (Alt + molette). Pour tous ses mondes ; leurs fichiers : brush_files.gd.
const Shapes = preload("res://scripts/terrain/gesture_shapes.gd")
const Files = preload("res://scripts/player/brush_files.gd")
const SettingsFiles = preload("res://scripts/menus/settings_files.gd")

signal changed
# Relus trop tard, la liste était déjà pleine : les noms de ceux qui n'y entrent pas (0.1.3.10, #484).
signal left_out(names: Array)

# Les gestes du clic gauche, ceux d'avant le pinceau (player.left_mode) : creuser ou casser, ramasser ou récolter, prendre une
# poignée, arracher sans prendre, frapper seulement (aussi : ce pinceau ne fait rien ici).
const DIG := 0
const TAKE := 1
const MATTER := 2
const PULL := 3
const STRIKE := 4

# Les cases, dans l'ordre du menu : nom, et ce que la case fait (au survol).
const ACTIONS := {
	"creuser": ["Creuser", "Le sol : terre, sable, pierre…"],
	"casser": ["Casser / Arracher", "Rochers, cailloux, bois, plantes et herbe"],
	"materiaux": ["Matériaux", "Prendre la terre, le sable ou la pierre"],
	"objets": ["Objets", "Ramasser ce qui est posé au sol, d'un clic court"],
	"transformations": ["Transformations", "Fibres d'une plante, morceau de liane, écorce de pin"],
	"originaux": ["Originaux", "La plante entière (passe avant ses fibres)"],
	"frapper": ["Frapper", "Un coup sur l'animal visé"],
}
# Case → celles dont une au moins doit être sur Oui.
const NEEDS := {"materiaux": ["creuser", "casser"], "transformations": ["casser"], "originaux": ["casser"]}

# Sous-cellules prises d'un seul geste (choix de l'utilisateur, 24.12) : à la main, avec un outil de base, en Créatif.
const HAND_LIMIT := 2
const TOOL_LIMITS := {"pioche_pierre": 8, "hache_pierre": 8}
const CREATIVE_LIMIT := 128
# Le pavé : trois dimensions libres (choix de l'utilisateur, 24.12 : un tunnel n'est qu'un pavé au niveau des pieds).
const BOX := "pave"
# Dimensions de chaque forme, en sous-cellules de 50 cm : [la plus petite, la plus grande, celle du départ]. Un escalier a la
# place du joueur (1,80 m) : 2,5 m de haut (« Hauteur du passage »), sinon la tête touche en montant ; « marches » : leur nombre,
# chacune de 50 cm de haut et Shapes.TREAD sous-cellules de profond (choix de l'utilisateur, 24.12 ; avant : sa longueur).
const SIZES := {
	Shapes.CUBE: {"cote": [1, 16, 1]},
	BOX: {"largeur": [1, 16, 1], "hauteur": [1, 16, 1], "profondeur": [1, 16, 1]},
	Shapes.STAIRS_UP: {"largeur": [2, 6, 2], "hauteur": [5, 8, 5], "marches": [1, 8, 1]},
	Shapes.STAIRS_DOWN: {"largeur": [2, 6, 2], "hauteur": [5, 8, 5], "marches": [1, 8, 1]},
}
# Un passage à la place du joueur : 1 m de large, 2 m de haut. Une tranche plus grosse que PASSAGE_SLICE ne se fait jamais en plusieurs gestes.
const WALKABLE := Vector2i(2, 4)
const PASSAGE_SLICE := 48
# Décalage de la forme, en blocs de 1 m, dans chaque sens (choix de l'utilisateur, 24.12) : [Survie, Créatif].
const OFFSETS := ["cote", "hauteur", "avant"]
const OFFSET_LIMITS := [2, 50]
# B + molette : les tailles du pavé, de la plus petite à la plus grande.
const CUBE_STEPS := [Vector3i(1, 1, 1), Vector3i(2, 1, 1), Vector3i(2, 2, 1), Vector3i(2, 2, 2), Vector3i(3, 3, 3), Vector3i(4, 4, 4), Vector3i(5, 5, 5)]
const FAVORITES := 3
const BRUSHES_MAX := Files.MOST
const FOLDERS_MAX := Files.FOLDERS_MOST
const NAME_MAX := 24
const FILE_VERSION := Files.VERSION

# Le pinceau utilisé, et ceux que le joueur a gardés ; chosen : sa place dans « saved » (-1 : Auto, ou réglé sans le garder).
var current: Dictionary = fresh()
var saved: Array = []
var folders: Array[String] = []
var chosen := -1
var path := ""
var _known := {}
# Un autre programme tenait un de ses fichiers : tout est relu avant d'écrire (0.1.3.10, #484).
var unread := false

# Un pinceau neuf : Auto, une sous-cellule. « tout » (forme → toutes les matières) : absent, le choix d'origine (takes_all).
static func fresh() -> Dictionary:
	var made := {"nom": "", "auto": true, "favori": false, "garder": true, "forme": BOX, "tailles": {}, "tout": {}, "cases": {},
		"dossier": "", "pieds": false, "regard": false, "decalage": {}, "tours": {"lacet": 0, "tangage": 0}}
	for axis: String in OFFSETS:
		made.decalage[axis] = 0
	for action: String in ACTIONS:
		made.cases[action] = true
	for shape: String in SIZES:
		made.tailles[shape] = {}
		for key: String in SIZES[shape]:
			made.tailles[shape][key] = SIZES[shape][key][2]
	return made

# --- Quoi faire ---

func is_auto() -> bool:
	return current.auto

func has(action: String) -> bool:
	return current.auto or current.cases[action]

# Une case bascule ; en Auto, on part d'un pinceau à soi, tout sur Oui.
func toggle(action: String) -> void:
	_own()
	var cases: Dictionary = current.cases
	cases[action] = not cases[action]
	if cases[action]:
		if NEEDS.has(action) and not NEEDS[action].any(func(need: String) -> bool: return cases[need]):
			cases[NEEDS[action][0]] = true
	else:
		for other: String in NEEDS:
			if not NEEDS[other].any(func(need: String) -> bool: return cases[need]):
				cases[other] = false
	changed.emit()

# Récupérer (dans les mains et les poches), ou Jeter : la même chose reste au sol.
func set_keep(keep: bool) -> void:
	_own()
	current.garder = keep
	changed.emit()

func keeps() -> bool:
	return current.auto or current.garder

func _own() -> void:
	if current.auto:
		current.auto = false
		current.nom = ""
		current.dossier = ""
		chosen = -1
		# En Auto, tout se montre sur Oui et rien n'est déplacé : les cases et la place d'un pinceau d'avant ne reviennent pas.
		_clear_place()
		current.pieds = false
		current.garder = true
		for action: String in ACTIONS:
			current.cases[action] = true

func set_auto() -> void:
	current.auto = true
	chosen = -1
	changed.emit()

# Le geste pour ce qu'on vise : target : « objet » (au sol, fruit, cachette), « caillou », « rocher », « plante », « liane »,
# « pin » (debout), « bois », « herbe », « pierre » (le sol), « terre » (toute matière meuble).
# held : {"lame": un éclat en main, "hache", "pioche": un outil qui casse la pierre, "survie": bool}.
# Rend : mode (DIG…STRIKE), court (un clic court ramasse), entier (la plante entière, pas ses fibres), matiere (la pierre
# cassée donne ses morceaux), garder (dans les mains, sinon au sol), frappe (un animal visé reçoit le coup).
func resolve(target: String, held: Dictionary) -> Dictionary:
	var blade: bool = held.get("lame", false)
	var pick: bool = held.get("pioche", false)
	var survival: bool = held.get("survie", true)
	var made := {"mode": STRIKE, "court": false, "entier": true, "matiere": has("materiaux"), "garder": keeps(), "frappe": has("frapper")}
	# Un pinceau qui n'arrache pas creuse derrière la plante ; dans l'herbe, presque partout, creuser passe avant.
	if target == "plante" and not has("casser") or target == "herbe" and has("creuser") and not (current.auto and blade):
		target = "terre"
	match target:
		"objet":
			if has("objets"):
				made.mode = TAKE
				made.court = true
		"caillou":
			made.court = has("objets") and not pick and survival
			made.mode = DIG if has("casser") else (TAKE if made.court else STRIKE)
		"rocher", "bois":
			if has("casser"):
				made.mode = DIG
		"plante":
			made.entier = not blade if current.auto else current.cases.originaux or not current.cases.transformations
			var wanted: bool = has("originaux") or has("transformations")
			made.mode = TAKE if wanted and (made.garder or not made.entier) else PULL
		"liane", "pin":
			made.entier = false
			# Une hache coupe le pin ; son écorce, seulement si on ne veut que des transformations (R + I : toujours l'écorce).
			var tool := blade
			if not current.auto:
				tool = blade or target == "liane" or held.get("hache", false) and not current.cases.originaux
			if has("transformations") and tool:
				made.mode = TAKE if target == "liane" else MATTER
			elif has("casser"):
				made.mode = DIG
		"herbe":
			if has("casser"):
				made.mode = TAKE if made.garder and (has("originaux") or has("transformations") or has("objets")) else PULL
		"pierre":
			if has("creuser"):
				made.mode = DIG
		"terre":
			if has("creuser"):
				# Auto : la terre est rejetée derrière soi, comme avant ; un passage la garde lui-même (world_terrain.gd).
				made.mode = MATTER if not current.auto and current.cases.materiaux and made.garder and survival and not is_passage() else DIG
	return made

# --- La forme ---

# La forme choisie (la case du menu) : cube, pavé ou escalier.
func form() -> String:
	return current.forme

# Son calcul (gesture_shapes.gd) : un cube ou un pavé au niveau des pieds se creuse comme un passage plat.
func shape() -> String:
	if not is_solid():
		return current.forme
	return Shapes.TUNNEL if at_feet() else Shapes.CUBE

func is_solid() -> bool:
	return current.forme in [Shapes.CUBE, BOX]

func is_passage() -> bool:
	return Shapes.is_passage(shape())

func set_shape(shape_id: String) -> void:
	current.forme = shape_id
	changed.emit()

# --- Sa place : seulement un cube ou un pavé, et jamais en Auto (toujours le geste simple) ---

func at_feet() -> bool:
	return current.pieds and is_solid() and not current.auto

# Au niveau des pieds : assez grand pour passer, du premier coup.
func set_at_feet(feet: bool) -> void:
	_own()
	current.pieds = feet
	if feet and current.forme == BOX:
		var there := sizes()
		there.largeur = maxi(there.largeur, WALKABLE.x)
		there.hauteur = maxi(there.hauteur, WALKABLE.y)
	elif feet and current.forme == Shapes.CUBE:
		sizes().cote = maxi(sizes().cote, WALKABLE.y)
	changed.emit()

static func offset_limit(survival: bool) -> int:
	return OFFSET_LIMITS[0 if survival else 1]

func set_offset(axis: String, blocks: int, survival: bool) -> void:
	_own()
	current.decalage[axis] = clampi(blocks, -offset_limit(survival), offset_limit(survival))
	changed.emit()

# En sous-cellules : x vers la droite, y vers le haut, z vers l'avant ; un pinceau fait en Créatif reste dans la limite de la Survie.
func offset(survival: bool) -> Vector3i:
	if current.auto or not is_solid():
		return Vector3i.ZERO
	var most := offset_limit(survival)
	return Vector3i(clampi(current.decalage.cote, -most, most), clampi(current.decalage.hauteur, -most, most), clampi(current.decalage.avant, -most, most)) * 2

# Vers où la forme s'enfonce : droit dans la surface visée, ou vers là où l'on regarde (haut et bas compris).
func follows_look() -> bool:
	return current.regard and is_solid() and not current.auto

func set_follows_look(follows: bool) -> void:
	_own()
	current.regard = follows
	changed.emit()

# Un quart de tour de plus : right 1 vers la droite, -1 vers la gauche ; up 1 vers le haut, -1 vers le bas.
func turn(right: int, up: int) -> void:
	_own()
	current.tours.lacet = posmod(current.tours.lacet + right, 4)
	current.tours.tangage = posmod(current.tours.tangage + up, 4)
	changed.emit()

# Quarts de tour (x : vers la droite, y : vers le haut), de 0 à 3. Au niveau des pieds, à plat seulement.
func turns() -> Vector2i:
	if current.auto or not is_solid():
		return Vector2i.ZERO
	return Vector2i(current.tours.lacet, 0 if current.pieds else current.tours.tangage)

# Le sens montré avec la souris (0.1.2.6, demande de l'utilisateur) : la forme, qui partirait vers « into », part vers « to »
# (deux axes de la grille ; ahead : le regard à plat). Le moins de quarts de tour possible ; aux pieds, à plat seulement.
# Rend faux, sans rien changer, si ce sens est impossible.
func set_direction(into: Vector3i, to: Vector3i, ahead: Vector3i) -> bool:
	var best := Vector2i(-1, -1)
	for up: int in ([0] if at_feet() else [0, 1, 3, 2]):
		for right: int in [0, 1, 3, 2]:
			var tried := Vector2i(right, up)
			if Shapes.turned(into, ahead, tried) == to and (best.x < 0 or _quarters(tried) < _quarters(best)):
				best = tried
	if best.x < 0:
		return false
	_own()
	current.tours = {"lacet": best.x, "tangage": best.y}
	changed.emit()
	return true

static func _quarters(turned: Vector2i) -> int:
	return mini(turned.x, 4 - turned.x) + mini(turned.y, 4 - turned.y)

func is_moved() -> bool:
	return at_feet() or current.regard or current.tours.lacet != 0 or current.tours.tangage != 0 or OFFSETS.any(func(axis: String) -> bool: return current.decalage[axis] != 0)

# « Remettre » : décalage, regard, tours et « Aux pieds » remis à zéro.
func reset_place() -> void:
	current.pieds = false
	_clear_place()
	changed.emit()

func _clear_place() -> void:
	current.regard = false
	current.tours = {"lacet": 0, "tangage": 0}
	for axis: String in OFFSETS:
		current.decalage[axis] = 0

func sizes() -> Dictionary:
	return current.tailles[current.forme]

func set_size(key: String, value: int) -> void:
	var bounds: Array = SIZES[current.forme][key]
	sizes()[key] = clampi(value, bounds[0], bounds[1])
	changed.emit()

func set_box(size: Vector3i) -> void:
	current.tailles[BOX] = {"largeur": clampi(size.x, 1, 16), "hauteur": clampi(size.y, 1, 16), "profondeur": clampi(size.z, 1, 16)}

# La taille montrée avec la souris : un pavé d'un coin à l'autre (sous-cellules). ahead : le sens du regard, à plat ; flat : le
# premier coin est sur un sol ou un plafond (la hauteur du pavé va alors vers l'avant, comme dans gesture_shapes.gd). Il part de
# ce qu'on vise : ni aux pieds, ni décalé, ni tourné.
func set_corners(from: Vector3i, to: Vector3i, ahead: Vector3i, flat: bool) -> void:
	_own()
	_clear_place()
	current.pieds = false
	current.forme = BOX
	var span := (to - from).abs() + Vector3i.ONE
	var wide := span.z if ahead.x != 0 else span.x
	var deep := span.x if ahead.x != 0 else span.z
	set_box(Vector3i(wide, deep, span.y) if flat else Vector3i(wide, span.y, deep))
	changed.emit()

func _length_key() -> String:
	return "profondeur" if current.forme == BOX else "marches"

# B + molette : la taille suivante, jusqu'à la limite : le côté du cube, les paliers du pavé, la longueur d'un passage.
func step_size(direction: int, most: int) -> void:
	if current.forme == Shapes.CUBE:
		set_size("cote", clampi(sizes().cote + direction, 1, rest("cote", most)))
		return
	if is_passage():
		set_size(_length_key(), clampi(sizes()[_length_key()] + direction, 1, longest(most)))
		return
	var steps := CUBE_STEPS.filter(func(step: Vector3i) -> bool: return step.x * step.y * step.z <= most)
	var now := volume()
	var place := 0
	for index in steps.size():
		if steps[index].x * steps[index].y * steps[index].z <= now:
			place = index
	set_box(steps[clampi(place + direction, 0, steps.size() - 1)])
	changed.emit()

func longest(most: int) -> int:
	return rest(_length_key(), most)

# « Restant » (0.1.2.6, demande de l'utilisateur) : la plus grande valeur de cette dimension, les autres gardées, sans dépasser la
# limite : 3 × 2 pour 30 sous-cellules, il reste 5. Toujours dans les bornes de la forme.
func rest(key: String, most: int) -> int:
	var bounds: Array = SIZES[current.forme][key]
	if current.forme == Shapes.CUBE:
		var side: int = bounds[1]
		while side > bounds[0] and side * side * side > most:
			side -= 1
		return side
	var others := 1 if is_solid() else Shapes.TREAD
	for other: String in SIZES[current.forme]:
		if other != key:
			others *= int(sizes()[other])
	return clampi(floori(most / float(others)), bounds[0], bounds[1])

func set_rest(key: String, most: int) -> void:
	set_size(key, rest(key, most))

# Les trois dimensions pour gesture_shapes.gd : largeur, hauteur, puis profondeur (d'un escalier : toutes ses marches).
func size() -> Vector3i:
	var there := sizes()
	if current.forme == Shapes.CUBE:
		return Vector3i.ONE * int(there.cote)
	return Vector3i(there.largeur, there.hauteur, there.profondeur if current.forme == BOX else there.marches * Shapes.TREAD)

func volume() -> int:
	var there := size()
	return there.x * there.y * there.z

static func limit(survival: bool, tool: String) -> int:
	return int(TOOL_LIMITS.get(tool, HAND_LIMIT)) if survival else CREATIVE_LIMIT

# Trop grand (en rouge, le clic ne fait rien) ? Une seule tranche aux pieds, ou une seule marche, passe toujours, en plusieurs
# gestes s'il le faut.
func fits(most: int) -> bool:
	var there := size()
	return volume() <= most or current.auto or is_passage() and there.z <= (1 if is_solid() else Shapes.TREAD) and there.x * there.y <= PASSAGE_SLICE

# Les dimensions du geste ; en Auto, réduites à la limite de ce qu'on tient (la plus grande dimension d'abord).
func gesture_size(most: int) -> Vector3i:
	var there := size()
	if current.auto and is_passage():
		there.z = mini(there.z, longest(most) * Shapes.TREAD)
	elif current.auto and current.forme == Shapes.CUBE:
		while there.x > 1 and there.x * there.x * there.x > most:
			there -= Vector3i.ONE
	elif current.auto:
		while there.x * there.y * there.z > most:
			var largest := 2 if there.z >= there.x and there.z >= there.y else (1 if there.y >= there.x else 0)
			there[largest] -= 1
	return there

# Seulement la matière visée, ou tout : d'origine, la matière visée pour un cube ou un pavé en Survie, tout sinon.
func takes_all(survival: bool) -> bool:
	return current.tout.get(current.forme, is_passage() or not survival)

func set_takes_all(all: bool) -> void:
	current.tout[current.forme] = all
	changed.emit()

# --- Les pinceaux du joueur ---

# Garde le pinceau réglé sous ce nom, dans ce dossier (« » : aucun) ; rend sa place, ou -1 (liste pleine, nom vide).
func keep_as(name: String, folder := "") -> int:
	name = clean_name(name)
	if name.is_empty() or saved.size() >= BRUSHES_MAX:
		return -1
	var made := current.duplicate(true)
	made.nom = name
	made.dossier = folder if folder in folders else ""
	made.favori = favorites().size() < FAVORITES
	saved.append(made)
	choose(saved.size() - 1)
	return chosen

# Le pinceau choisi reprend les réglages d'aujourd'hui.
func update_chosen() -> void:
	if chosen < 0:
		return
	saved[chosen] = _as_kept()
	changed.emit()

# Les réglages d'aujourd'hui, avec le nom, le dossier et le favori du pinceau choisi.
func _as_kept() -> Dictionary:
	var made := current.duplicate(true)
	for key: String in ["nom", "dossier", "favori"]:
		made[key] = saved[chosen][key]
	return made

func is_modified() -> bool:
	return chosen >= 0 and _as_kept() != saved[chosen]

func choose(index: int) -> void:
	if index < 0:
		set_auto()
		return
	current = saved[index].duplicate(true)
	chosen = index
	changed.emit()

func rename(index: int, name: String) -> void:
	name = clean_name(name)
	if not name.is_empty():
		saved[index].nom = name
		if chosen == index:
			current.nom = name
		changed.emit()

func remove(index: int) -> void:
	saved.remove_at(index)
	if chosen == index:
		chosen = -1
		current.nom = ""
		current.dossier = ""
	elif chosen > index:
		chosen -= 1
	changed.emit()

# --- Ses dossiers (0.1.2.6, demande de l'utilisateur) : un seul niveau, des noms tous différents ---

# Les pinceaux d'un dossier (« » : ceux qui ne sont dans aucun), par leur place dans « saved ».
func inside(folder: String) -> Array:
	return range(saved.size()).filter(func(index: int) -> bool: return saved[index].dossier == folder)

# Rend faux si le nom est vide, déjà pris, ou s'il y a trop de dossiers.
func add_folder(name: String) -> bool:
	name = clean_name(name)
	if folders.size() >= FOLDERS_MAX or not _free_folder(name):
		return false
	folders.append(name)
	changed.emit()
	return true

func rename_folder(folder: String, name: String) -> bool:
	name = clean_name(name)
	if name == folder or not folder in folders or not _free_folder(name, folder):
		return false
	folders[folders.find(folder)] = name
	_replace_folder(folder, name)
	changed.emit()
	return true

# Le dossier disparaît, ses pinceaux restent (dans aucun dossier).
func remove_folder(folder: String) -> void:
	folders.erase(folder)
	_replace_folder(folder, "")
	changed.emit()

func move_to(index: int, folder: String) -> void:
	saved[index].dossier = folder if folder in folders else ""
	if chosen == index:
		current.dossier = saved[index].dossier
	changed.emit()

func _free_folder(name: String, except := "") -> bool:
	return not name.is_empty() and not folders.any(func(each: String) -> bool: return each != except and each.to_lower() == name.to_lower())

func _replace_folder(folder: String, name: String) -> void:
	for each: Dictionary in saved + [current]:
		if each.dossier == folder:
			each.dossier = name

# Rend faux si les favoris sont déjà au complet.
func set_favorite(index: int, favorite: bool) -> bool:
	if favorite and not saved[index].favori and favorites().size() >= FAVORITES:
		return false
	saved[index].favori = favorite
	changed.emit()
	return true

func favorites() -> Array:
	return range(saved.size()).filter(func(index: int) -> bool: return saved[index].favori)

# Alt + molette : Auto, puis les favoris, en rond ; rend le nom du pinceau choisi.
func step_favorite(direction: int) -> String:
	var round := [-1] + favorites()
	var place := round.find(-1 if current.auto else chosen)
	choose(round[wrapi(place + direction, 0, round.size()) if place >= 0 else 0])
	return title()

func title() -> String:
	if current.auto:
		return "Auto"
	return current.nom if not current.nom.is_empty() else "Pinceau sans nom"

static func clean_name(name: String) -> String:
	return name.strip_escapes().strip_edges().left(NAME_MAX).strip_edges()

# --- La sauvegarde ---

# Lit les pinceaux du joueur ; fichier absent ou abîmé : Auto, et rien n'est perdu ailleurs.
func open(file_path: String) -> void:
	path = file_path
	_fill(_read_files())
	changed.emit()

func _read_files() -> Dictionary:
	unread = not SettingsFiles.settled(path)
	var data := {} if unread else Files.read(path, _known, SIZES.keys())
	unread = unread or Files.held
	return data

# Tenus à l'ouverture, ils sont relus ; ce que le joueur a fait depuis vient après. Vrai : plus rien ne manque.
func catch_up() -> bool:
	if not unread:
		return true
	var data := _read_files()
	if unread:
		return false
	var mine := {"current": current, "saved": saved, "folders": folders, "chosen": chosen}
	_fill(data)
	for name: String in mine.folders:
		if folders.size() < FOLDERS_MAX and _free_folder(name):
			folders.append(name)
	var before := saved.size()
	var extra: Array = mine.saved.slice(maxi(BRUSHES_MAX - before, 0))
	for each: Dictionary in mine.saved.slice(0, maxi(BRUSHES_MAX - before, 0)):
		each.dossier = _same_folder(each.dossier)
		each.favori = each.favori and favorites().size() < FAVORITES
		saved.append(each)
	# La liste est pleine : le pinceau en trop n'y entre pas, il reste en main.
	if not extra.is_empty() and mine.chosen < mine.saved.size() - extra.size():
		mine.current = extra.back()
		mine.chosen = -1
	# Auto, sans rien changer : celui du fichier.
	if mine.current != fresh():
		current = mine.current
		current.dossier = _same_folder(current.dossier)
		chosen = before + mine.chosen if mine.chosen >= 0 and before + mine.chosen < saved.size() else -1
		if chosen >= 0:
			current.favori = saved[chosen].favori
	changed.emit()
	if not extra.is_empty():
		left_out.emit(extra.map(func(each: Dictionary) -> String: return each.nom))
	return true

# « GROTTE » fait pendant que « Grotte » n'était pas lu : le même.
func _same_folder(name: String) -> String:
	for each in folders:
		if each.to_lower() == name.to_lower():
			return each
	return ""

func _fill(data: Dictionary) -> void:
	current = fresh()
	saved = []
	folders = []
	chosen = -1
	if not data.is_empty():
		if data.get("dossiers") is Array:
			for each in data.dossiers.slice(0, FOLDERS_MAX):
				if each is String and _free_folder(clean_name(each)):
					folders.append(clean_name(each))
		if data.get("pinceaux") is Array:
			for each in data.pinceaux.slice(0, BRUSHES_MAX):
				if each is Dictionary and not clean_name(str(each.get("nom", ""))).is_empty():
					var made := read(each)
					made.auto = false
					made.dossier = made.dossier if made.dossier in folders else ""
					made.favori = made.favori and favorites().size() < FAVORITES
					saved.append(made)
		if data.get("en_cours") is Dictionary:
			current = read(data.en_cours)
			current.dossier = ""
		var place: Variant = data.get("choisi")
		if (place is float or place is int) and int(place) >= 0 and int(place) < saved.size() and not current.auto:
			chosen = int(place)
			current.nom = saved[chosen].nom
			current.dossier = saved[chosen].dossier

func save() -> bool:
	if path.is_empty():
		return true
	return catch_up() and Files.write(path, {"version": FILE_VERSION, "choisi": chosen, "en_cours": current, "dossiers": folders, "pinceaux": saved}, _known)

# Un pinceau lu dans un fichier : seulement des valeurs connues, dans leurs bornes, et des cases qui vont ensemble.
static func read(data: Dictionary) -> Dictionary:
	var made := fresh()
	made.nom = clean_name(str(data.get("nom", "")))
	made.dossier = clean_name(str(data.get("dossier", "")))
	for key: String in ["auto", "favori", "garder", "pieds", "regard"]:
		if data.get(key) is bool:
			made[key] = data[key]
	if data.get("forme") in SIZES.keys():
		made.forme = data.forme
	for group: Array in [["decalage", -OFFSET_LIMITS[1], OFFSET_LIMITS[1]], ["tours", 0, 3]]:
		if data.get(group[0]) is Dictionary:
			for key: String in made[group[0]]:
				var number: Variant = data[group[0]].get(key)
				if number is float or number is int:
					made[group[0]][key] = clampi(int(number), group[1], group[2])
	if data.get("cases") is Dictionary:
		for action: String in ACTIONS:
			if data.cases.get(action) is bool:
				made.cases[action] = data.cases[action]
		for other: String in NEEDS:
			if not NEEDS[other].any(func(need: String) -> bool: return made.cases[need]):
				made.cases[other] = false
	for shape_id: String in SIZES:
		if data.get("tout") is Dictionary and data.tout.get(shape_id) is bool:
			made.tout[shape_id] = data.tout[shape_id]
		var there: Variant = data.tailles.get(shape_id) if data.get("tailles") is Dictionary else null
		if not there is Dictionary:
			continue
		for key: String in SIZES[shape_id]:
			if there.get(key) is float or there.get(key) is int:
				made.tailles[shape_id][key] = clampi(int(there[key]), SIZES[shape_id][key][0], SIZES[shape_id][key][1])
	_keep_unknown(made, data)
	return made

# 0.1.3.6 : ce qu'une version plus récente a ajouté à un pinceau y reste, sans servir ici. « tout » : une forme connue sans valeur juste reste absente.
static func _keep_unknown(made: Dictionary, data: Dictionary) -> void:
	for key: String in data:
		if made.get(key) is Dictionary and data[key] is Dictionary:
			_keep_unknown(made[key], data[key])
		elif not made.has(key) and not key in SIZES:
			made[key] = data[key]
