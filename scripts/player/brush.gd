extends RefCounted
# 0.1.2.6 (#370, demande de l'utilisateur) : le pinceau (Alt + B) : ce que fait le clic gauche. Seulement des règles et leur
# sauvegarde, aucun nœud : le menu (scripts/items/brush_menu.gd) les montre et les change, le joueur et le monde les lisent.
# - Auto (par défaut) : le geste évident selon ce qu'on vise et ce qu'on tient (resolve) ;
# - des cases Oui / Non (ACTIONS) : une case allume celle dont elle a besoin, et l'éteindre éteint celles qui en dépendent
#   (toggle) : jamais de mélange impossible ;
# - « Par défaut » (0.1.3.11, demande de l'utilisateur) : toujours une sous-cellule, aux deux clics ; seules les actions se changent (is_fixed) ;
# - « Survie » (0.1.3.11, demande de l'utilisateur) : un interrupteur à part des pinceaux : en Créatif, les limites de la Survie (world_terrain.gd, tight) ;
# - les temporaires (0.1.3.11, demande de l'utilisateur) : tout pinceau réglé sans être gardé, avec un nom trouvé tout seul ; jamais écrits,
#   ils partent en quittant le monde, ou après « minutes » sans servir (temps du jeu, spend) ; « Garder » en fait un pinceau du joueur ;
# - une forme et ses dimensions, avec une limite de sous-cellules par geste (limit) : cube (un seul côté), pavé (trois), escaliers ;
# - la place d'un cube ou d'un pavé : où l'on vise ou au niveau des pieds (at_feet), décalée (offset), tournée (turns) ; un escalier
#   part des pieds, vers le regard, ou de ce qu'on vise (starts_at_feet) : décalé et tourné à plat, à part du cube et du pavé (« escaliers »,
#   0.1.3.11, #504) ;
# - les pinceaux du joueur, avec un nom, rangés dans ses dossiers, et ses favoris (Alt + molette). Pour tous ses mondes ; leurs fichiers : brush_files.gd.
# 0.1.3.11 (#439) : le clic droit (right) : la forme qu'on pose, sa taille et sa place, à part de celles du clic gauche, avec les mêmes
# fonctions. Un pinceau gardé contient les deux clics (clé « droit ») ; sans elle (pinceaux d'avant), le clic droit a ses trois tailles d'origine.
# Il a aussi « Même matière » ou « Matières différentes » (mixes, #504) : avec ou sans forme choisie.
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
const CREATIVE_LIMIT := 2048
# Le pavé : trois dimensions libres (choix de l'utilisateur, 24.12 : un tunnel n'est qu'un pavé au niveau des pieds).
const BOX := "pave"
# Dimensions de chaque forme, en sous-cellules de 50 cm : [la plus petite, la plus grande, celle du départ]. Un escalier a la
# place du joueur (1,80 m) : 2,5 m de haut (« Hauteur du passage »), sinon la tête touche en montant ; plus bas : permis, à lui de voir
# (0.1.3.11). « marches » : leur nombre ; la hauteur et la longueur de chacune : 50 cm et 1 m au départ.
const STAIRS := {"largeur": [2, Shapes.WIDEST, 2], "hauteur": [1, 8, 5], "marches": [1, Shapes.STEPS_MOST, 1],
	"marche_hauteur": [1, Shapes.ONE_MOST, Shapes.ONE.x], "marche_longueur": [1, Shapes.ONE_MOST, Shapes.ONE.y]}
const SIZES := {
	Shapes.CUBE: {"cote": [1, 16, 1]},
	BOX: {"largeur": [1, 16, 1], "hauteur": [1, 16, 1], "profondeur": [1, 16, 1]},
	Shapes.STAIRS_UP: STAIRS,
	Shapes.STAIRS_DOWN: STAIRS,
}
# Au départ, elles ne s'écrivent pas : le fichier d'un pinceau d'avant reste le même.
const STEP_KEYS := ["marche_hauteur", "marche_longueur"]
# Un passage à la place du joueur : 1 m de large, 2 m de haut. Une tranche plus grosse que PASSAGE_SLICE ne se fait jamais en plusieurs gestes.
const WALKABLE := Vector2i(2, 4)
const PASSAGE_SLICE := 48
# Décalage de la forme, en blocs de 1 m, dans chaque sens (choix de l'utilisateur, 24.12) : [Survie, Créatif].
const OFFSETS := ["cote", "hauteur", "avant"]
const OFFSET_LIMITS := [2, 50]
# B + molette : les tailles du pavé, de la plus petite à la plus grande.
const CUBE_STEPS := [Vector3i(1, 1, 1), Vector3i(2, 1, 1), Vector3i(2, 2, 1), Vector3i(2, 2, 2), Vector3i(3, 3, 3), Vector3i(4, 4, 4), Vector3i(5, 5, 5), Vector3i(6, 6, 6),
	Vector3i(8, 8, 8), Vector3i(10, 10, 10), Vector3i(12, 12, 12)]
const FAVORITES := 3
const BRUSHES_MAX := Files.MOST
const FOLDERS_MAX := Files.FOLDERS_MOST
const NAME_MAX := 24
const FILE_VERSION := Files.VERSION
# À donner à choose, à côté des places dans « saved » et de -1 (Auto) : « Par défaut », et les temporaires (temp_id).
const SINGLE := -2
const FIRST_TEMP := -3
const TEMPS_MAX := 20
# Combien de minutes un temporaire reste sans servir ; 0 : « Jamais », jusqu'à ce qu'on quitte le monde.
const MINUTES := [0, 5, 12, 30, 60]
# Les cases, dans un nom trouvé tout seul : « Sans frapper ».
const SHORT := {"creuser": "creuser", "casser": "casser", "materiaux": "matériaux", "objets": "objets", "transformations": "transformations", "originaux": "originaux", "frapper": "frapper"}

# Clic droit sans forme choisie : ses trois tailles d'avant (player.brush_size), en largeur, hauteur, profondeur.
const SIMPLE := [Vector3i(1, 1, 1), Vector3i(2, 1, 1), Vector3i(2, 1, 2)]

# Le pinceau utilisé, et ceux que le joueur a gardés ; chosen : sa place dans « saved » (-1 : Auto, ou réglé sans le garder).
var current: Dictionary = fresh():
	set(value):
		current = value
		if right != null:
			right.current = value.droit
# Le clic droit : un pinceau comme celui-ci, réduit à sa forme et à sa place, dont « current » est notre « droit ». Vide : c'est lui.
var right: RefCounted
# Du clic droit : la taille d'origine choisie (une place dans SIMPLE).
var simple := 0
var saved: Array = []
var folders: Array[String] = []
var chosen := -1
var path := ""
# « Par défaut », et le pinceau d'avant, gardé tel quel tant qu'on est dans « Par défaut » : {"brush", "chosen"}.
var _single: Dictionary = fresh_single()
var _aside := {}
# Les temporaires : {"brush", "idle" : secondes sans servir, "right" : son dernier réglage de forme est au clic droit, "base" et "name" :
# son nom, sans et avec son numéro ; "named" : écrit par le joueur, il ne suit plus les réglages} ; temp : celui en main (-1 : aucun). Tenus à jour à chaque changement (_follow).
var temps: Array = []
var temp := -1
var minutes := 0
# Auto comme on l'a laissé : il retrouve sa forme, pas celle du pinceau qu'on quitte.
var _auto: Dictionary = fresh()
var _on_right := false
# Les formes d'avant ce changement, en mots ; vide : un autre pinceau vient d'être pris.
var _shapes := []
# « Survie » allumé.
var as_survival := false
# La forme copiée (copy_shape), jusqu'à la fermeture du jeu.
static var copied := {}
var _known := {}
# Un autre programme tenait un de ses fichiers : tout est relu avant d'écrire (0.1.3.10, #484).
var unread := false

func _init(for_right := false) -> void:
	if for_right:
		current = fresh_right()
		return
	right = get_script().new(true)
	right.current = current.droit
	right.changed.connect(_right_changed)
	changed.connect(_follow)

# En Auto à gauche, une forme réglée à droite est un temporaire.
func _right_changed() -> void:
	if current.auto:
		current.nom = ""
		current.dossier = ""
	changed.emit()

# Un pinceau neuf : Auto, une sous-cellule. « tout » (forme → toutes les matières) : absent, le choix d'origine (takes_all).
static func fresh() -> Dictionary:
	var made := fresh_side()
	made.merge({"nom": "", "favori": false, "garder": true, "tout": {}, "cases": {}, "dossier": "", "droit": fresh_right()})
	for action: String in ACTIONS:
		made.cases[action] = true
	return made

# Ce que chaque clic a pour lui : sa forme et sa place.
static func fresh_side() -> Dictionary:
	var made := {"auto": true, "forme": BOX, "tailles": {}, "pieds": false, "regard": false, "decalage": {}, "tours": {"lacet": 0, "tangage": 0}, "inverse": false, "escaliers": fresh_place()}
	for axis: String in OFFSETS:
		made.decalage[axis] = 0
	for shape: String in SIZES:
		made.tailles[shape] = {}
		for key: String in SIZES[shape]:
			made.tailles[shape][key] = SIZES[shape][key][2]
	return made

# La place des escaliers, à part : celle d'un cube ne les a jamais déplacés.
static func fresh_place() -> Dictionary:
	return {"decalage": {"cote": 0, "hauteur": 0, "avant": 0}, "tours": {"lacet": 0, "tangage": 0}, "inverse": false, "pieds": true}

# « matieres » : vrai : « Matières différentes ».
static func fresh_right() -> Dictionary:
	var made := fresh_side()
	made.matieres = false
	return made

# « Par défaut » : une sous-cellule à chaque clic ; « fixe » : ni la forme, ni les tailles, ni la place ne se changent.
static func fresh_single() -> Dictionary:
	var made := fresh()
	made.fixe = true
	made.droit.fixe = true
	made.droit.auto = false
	return made

func is_fixed() -> bool:
	return current.has("fixe")

# Déjà dedans : ses actions reviennent toutes.
func _enter_single() -> void:
	if is_fixed():
		current = fresh_single()
		return
	_follow()
	_aside = {"brush": current if temp < 0 else _auto.duplicate(true), "chosen": chosen}
	_leave_temp()
	current = _single
	chosen = -1

func _leave_single() -> void:
	if not is_fixed():
		return
	_single = current
	current = _aside.brush
	chosen = _aside.chosen
	_aside = {}

func set_as_survival(on: bool) -> void:
	as_survival = on
	changed.emit()

# --- Quoi faire ---

func is_auto() -> bool:
	return current.auto

# Les deux clics comme au premier jour : la case « Auto ».
func is_plain() -> bool:
	return not is_fixed() and _is_untouched(current)

static func _is_untouched(brush: Dictionary) -> bool:
	return brush.auto and brush.droit.auto and not brush.droit.get("matieres", false)

# --- Les temporaires (0.1.3.11, demande de l'utilisateur) ---

static func temp_id(index: int) -> int:
	return FIRST_TEMP - index

# Après chaque changement : un pinceau réglé sans être gardé entre dans la liste ; redevenu Auto, il en sort.
func _follow() -> void:
	if is_fixed():
		return
	var shapes := [shape_name(), right.shape_name()]
	if not _shapes.is_empty() and shapes != _shapes:
		_on_right = shapes[1] != _shapes[1]
	_shapes = shapes
	if is_plain():
		_leave_temp()
		_auto = current.duplicate(true)
	elif chosen < 0:
		if temp < 0:
			if temps.size() >= TEMPS_MAX:
				temps.remove_at(_oldest())
			temps.append({"idle": 0.0, "base": "", "name": ""})
			temp = temps.size() - 1
		var there: Dictionary = temps[temp]
		there.brush = current
		there.right = _on_right
		# « Liste pleine » (catch_up) : son nom reste à lui.
		var base: String = current.nom if not current.nom.is_empty() else _own_name()
		if base != there.base and not there.has("named"):
			there.base = base
			there.name = _free_name(base)

func _leave_temp() -> void:
	if temp < 0:
		return
	if _is_untouched(current):
		temps.remove_at(temp)
	else:
		temps[temp].brush = current
		temps[temp].idle = 0.0
	temp = -1

func _oldest() -> int:
	var most := 0
	for index in temps.size():
		if temps[index].idle > temps[most].idle:
			most = index
	return most

# « Temporaire » : une copie de ce qu'on a en main, à changer sans toucher à l'autre. Rend faux si la liste est pleine.
func add_temp() -> bool:
	if temps.size() >= TEMPS_MAX:
		return false
	var made := _unlocked()
	made.merge({"nom": "", "dossier": "", "favori": false}, true)
	_leave_single()
	_leave_temp()
	current = made
	_own()
	chosen = -1
	_shapes = []
	changed.emit()
	return true

func rename_temp(index: int, name: String) -> void:
	name = clean_name(name)
	if not name.is_empty() and name != temps[index].name:
		temps[index].name = ""
		temps[index].name = _free_name(name)
		temps[index].named = true
		changed.emit()

func remove_temp(index: int) -> void:
	if index == temp:
		temp = -1
		current = _auto.duplicate(true)
		_shapes = []
	elif index < temp:
		temp -= 1
	temps.remove_at(index)
	changed.emit()

# « Tout supprimer » ; un temporaire en main : on revient à Auto.
func remove_temps() -> void:
	if temp >= 0:
		remove_temp(temp)
	temps.clear()
	changed.emit()

func set_minutes(wanted: int) -> void:
	minutes = wanted
	for each: Dictionary in temps:
		each.idle = 0.0
	changed.emit()

# Le temps passe (player.gd, jamais en pause) : ceux qui ne servent plus s'en vont, jamais celui en main.
func spend(seconds: float) -> void:
	var gone := false
	for index in range(temps.size() - 1, -1, -1):
		if index == temp:
			continue
		temps[index].idle += seconds
		if minutes > 0 and temps[index].idle >= minutes * 60.0:
			temps.remove_at(index)
			gone = true
			if index < temp:
				temp -= 1
	if gone:
		changed.emit()

# --- Un nom trouvé tout seul, d'après les réglages (0.1.3.11, demande de l'utilisateur) ---

# La forme de ce clic, en mots ; vide : une seule sous-cellule, ou le clic droit sans forme choisie.
func shape_name() -> String:
	if _is_simple() or is_solid() and volume() == 1:
		return ""
	var there := sizes()
	match form():
		Shapes.CUBE:
			return "Cube %d" % there.cote
		BOX:
			return "Pavé %d × %d × %d" % [there.largeur, there.hauteur, there.profondeur]
	return "%s %d marche%s" % ["Escalier" if form() == Shapes.STAIRS_UP else "Descente", there.marches, "s" if there.marches > 1 else ""]

# La forme réglée en dernier, sinon l'autre ; sans forme : ce que ce pinceau ne fait pas.
func _own_name() -> String:
	var sides := [right, self] if _on_right else [self, right]
	for side: RefCounted in sides:
		if not side.shape_name().is_empty():
			return side.shape_name()
	var off := ACTIONS.keys().filter(func(action: String) -> bool: return not has(action) and (not NEEDS.has(action) or NEEDS[action].any(has)))
	if not off.is_empty():
		var made: String = "Sans " + SHORT[off[0]]
		var both: String = made + " ni " + SHORT[off[1]] if off.size() == 2 else made
		return (both if both.length() <= NAME_MAX else made) if off.size() <= 2 else made + "…"
	if not keeps():
		return "Jeter"
	return "Matières différentes" if right.mixes() else "Sous-cellule"

# « Cube 3 (2) » : jamais deux fois le même nom.
func _free_name(base: String) -> String:
	var taken := saved.map(func(each: Dictionary) -> String: return each.nom.to_lower())
	for index in temps.size():
		if index != temp:
			taken.append(temps[index].name.to_lower())
	var name := base
	var number := 1
	while name.to_lower() in taken:
		number += 1
		var end := " (%d)" % number
		name = base.left(NAME_MAX - end.length()) + end
	return name

# --- Ce qu'il fait ---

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
	if current.auto and right == null:
		# Clic droit : la forme part de la taille d'origine qu'on avait.
		current.tailles[BOX] = _box_sizes(SIMPLE[simple])
		current.forme = BOX
		current.auto = false
	elif current.auto:
		current.auto = false
		current.nom = ""
		current.dossier = ""
		chosen = -1
		# En Auto, tout se montre sur Oui et rien n'est déplacé : les cases et la place d'un pinceau d'avant ne reviennent pas.
		_clear_place()
		current.escaliers = fresh_place()
		current.pieds = false
		current.garder = true
		for action: String in ACTIONS:
			current.cases[action] = true

# « Auto » : les deux clics comme au premier jour, avec la forme qu'il avait. Le « droit » du pinceau est refait sur place : right.current reste le même.
func set_auto() -> void:
	_leave_single()
	_leave_temp()
	if not _is_untouched(current):
		current = _auto.duplicate(true)
	chosen = -1
	_shapes = []
	current.droit.clear()
	current.droit.merge(fresh_right())
	changed.emit()

# Du clic droit : la case choisie épuisée, la pose continue avec les suivantes de la barre (world.place_stock).
func mixes() -> bool:
	return current.get("matieres", false)

func set_mixes(mixed: bool) -> void:
	current.matieres = mixed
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
	return BOX if _is_simple() else current.forme

# Le clic droit, sans forme choisie.
func _is_simple() -> bool:
	return right == null and current.auto

# Le clic droit n'a pas d'Auto réduit à la limite : y toucher en fait une forme à soi.
func _own_right() -> void:
	if right == null:
		_own()

# Son calcul (gesture_shapes.gd) : un cube ou un pavé au niveau des pieds se creuse comme un passage plat.
func shape() -> String:
	if not is_solid():
		return current.forme
	return Shapes.TUNNEL if at_feet() and right != null else Shapes.CUBE

# 0.1.3.11 (#504, demande de l'utilisateur) : « Inverser » échange le départ et l'arrivée. Un escalier arrive aux pieds au lieu d'en partir :
# devant soi, c'est l'autre escalier (run). Au clic gauche, il enlève les marches posées, sans avoir à les reconnaître (placed_steps.gd,
# forced) : le secours si la visée se trompe. Un cube ou un pavé vient vers soi au lieu de s'éloigner.
func is_inverted() -> bool:
	return not current.auto and _place().inverse

func set_inverted(on: bool) -> void:
	if is_fixed():
		return
	_own()
	_place().inverse = on
	changed.emit()

func run() -> String:
	return {Shapes.STAIRS_UP: Shapes.STAIRS_DOWN, Shapes.STAIRS_DOWN: Shapes.STAIRS_UP}.get(shape(), shape()) if is_inverted() else shape()

func takes_steps() -> bool:
	return right != null and is_inverted() and not is_solid()

func comes_back() -> bool:
	return is_inverted() and is_solid()

func is_solid() -> bool:
	return form() in [Shapes.CUBE, BOX]

func is_passage() -> bool:
	return Shapes.is_passage(shape())

func set_shape(shape_id: String) -> void:
	if is_fixed():
		return
	_own_right()
	current.forme = shape_id
	changed.emit()

# --- Sa place : jamais en Auto (toujours le geste simple) ---

# Son décalage et ses quarts de tour : ceux des escaliers sont à part.
func _place() -> Dictionary:
	return current if is_solid() else current.escaliers

func at_feet() -> bool:
	return current.pieds and is_solid() and not current.auto

# Un escalier aussi : au départ, il part des pieds et continue d'un clic à l'autre ; sinon, de ce qu'on vise (0.1.3.11, demande de l'utilisateur).
func starts_at_feet() -> bool:
	return at_feet() if is_solid() else current.auto or current.escaliers.pieds

# Au niveau des pieds : assez grand pour passer, du premier coup (en posant, rien à agrandir).
func set_at_feet(feet: bool) -> void:
	if is_fixed():
		return
	_own()
	_place().pieds = feet
	if right == null or not is_solid():
		pass
	elif feet and current.forme == BOX:
		var there := sizes()
		there.largeur = maxi(there.largeur, WALKABLE.x)
		there.hauteur = maxi(there.hauteur, WALKABLE.y)
	elif feet and current.forme == Shapes.CUBE:
		sizes().cote = maxi(sizes().cote, WALKABLE.y)
	changed.emit()

static func offset_limit(survival: bool) -> int:
	return OFFSET_LIMITS[0 if survival else 1]

func set_offset(axis: String, blocks: int, survival: bool) -> void:
	if is_fixed():
		return
	_own()
	_place().decalage[axis] = clampi(blocks, -offset_limit(survival), offset_limit(survival))
	changed.emit()

# En sous-cellules : x vers la droite, y vers le haut, z vers l'avant ; un pinceau fait en Créatif reste dans la limite de la Survie.
func offset(survival: bool) -> Vector3i:
	if current.auto:
		return Vector3i.ZERO
	var most := offset_limit(survival)
	var moved: Dictionary = _place().decalage
	return Vector3i(clampi(moved.cote, -most, most), clampi(moved.hauteur, -most, most), clampi(moved.avant, -most, most)) * 2

# Vers où la forme s'enfonce : droit dans la surface visée, ou vers là où l'on regarde (haut et bas compris).
func follows_look() -> bool:
	return current.regard and is_solid() and not current.auto

func set_follows_look(follows: bool) -> void:
	if is_fixed():
		return
	_own()
	current.regard = follows
	changed.emit()

# Un quart de tour de plus : side 1 vers la droite, -1 vers la gauche ; up 1 vers le haut, -1 vers le bas.
func turn(side: int, up: int) -> void:
	if is_fixed():
		return
	_own()
	var there: Dictionary = _place().tours
	there.lacet = posmod(there.lacet + side, 4)
	there.tangage = posmod(there.tangage + up, 4)
	changed.emit()

# Seulement à plat : au niveau des pieds, et un escalier.
func is_flat() -> bool:
	return at_feet() or not is_solid()

# Quarts de tour (x : vers la droite, y : vers le haut), de 0 à 3.
func turns() -> Vector2i:
	if current.auto:
		return Vector2i.ZERO
	return Vector2i(_place().tours.lacet, 0 if is_flat() else current.tours.tangage)

# Le sens montré avec la souris (0.1.2.6, demande de l'utilisateur) : la forme, qui partirait vers « into », part vers « to »
# (deux axes de la grille ; ahead : le regard à plat). Le moins de quarts de tour possible ; is_flat : à plat seulement.
# Rend faux, sans rien changer, si ce sens est impossible.
func set_direction(into: Vector3i, to: Vector3i, ahead: Vector3i) -> bool:
	if is_fixed():
		return false
	var best := Vector2i(-1, -1)
	for up: int in ([0] if is_flat() else [0, 1, 3, 2]):
		for right: int in [0, 1, 3, 2]:
			var tried := Vector2i(right, up)
			if Shapes.turned(into, ahead, tried) == to and (best.x < 0 or _quarters(tried) < _quarters(best)):
				best = tried
	if best.x < 0:
		return false
	_own()
	_place().tours = {"lacet": best.x, "tangage": best.y}
	changed.emit()
	return true

static func _quarters(turned: Vector2i) -> int:
	return mini(turned.x, 4 - turned.x) + mini(turned.y, 4 - turned.y)

func is_moved() -> bool:
	var there := _place()
	return starts_at_feet() != (not is_solid()) or follows_look() or there.inverse or there.tours.lacet != 0 or there.tours.tangage != 0 or OFFSETS.any(func(axis: String) -> bool: return there.decalage[axis] != 0)

# « Remettre » : décalage, regard, tours, « Inverser » et « Aux pieds » remis à zéro ; d'un escalier : les siens.
func reset_place() -> void:
	if is_fixed():
		return
	if is_solid():
		current.pieds = false
		_clear_place()
	else:
		current.escaliers = fresh_place()
	changed.emit()

func _clear_place() -> void:
	current.regard = false
	current.inverse = false
	current.tours = {"lacet": 0, "tangage": 0}
	for axis: String in OFFSETS:
		current.decalage[axis] = 0

func sizes() -> Dictionary:
	return _box_sizes(SIMPLE[simple]) if _is_simple() else current.tailles[current.forme]

# Les dimensions réglables de la forme : posé, un escalier est plein, il n'a pas de hauteur de passage.
func dimensions() -> Array:
	return SIZES[form()].keys().filter(func(key: String) -> bool: return right != null or is_solid() or key != "hauteur")

func set_size(key: String, value: int) -> void:
	if is_fixed():
		return
	_own_right()
	var bounds: Array = SIZES[current.forme][key]
	sizes()[key] = clampi(value, bounds[0], bounds[1])
	changed.emit()

func set_box(size: Vector3i) -> void:
	if is_fixed():
		return
	current.tailles[BOX] = _box_sizes(size)

static func _box_sizes(size: Vector3i) -> Dictionary:
	return {"largeur": clampi(size.x, 1, 16), "hauteur": clampi(size.y, 1, 16), "profondeur": clampi(size.z, 1, 16)}

# La taille montrée avec la souris : un pavé d'un coin à l'autre (sous-cellules). ahead : le sens du regard, à plat ; flat : le
# premier coin est sur un sol ou un plafond (la hauteur du pavé va alors vers l'avant, comme dans gesture_shapes.gd). Il part de
# ce qu'on vise : ni aux pieds, ni décalé, ni tourné. En posant, la hauteur est toujours vers le haut : flat est faux.
func set_corners(from: Vector3i, to: Vector3i, ahead: Vector3i, flat: bool) -> void:
	if is_fixed():
		return
	_own()
	_clear_place()
	current.pieds = false
	current.forme = BOX
	var span := (to - from).abs() + Vector3i.ONE
	var wide := span.z if ahead.x != 0 else span.x
	var deep := span.x if ahead.x != 0 else span.z
	set_box(Vector3i(wide, deep, span.y) if flat else Vector3i(wide, span.y, deep))
	changed.emit()

# Un escalier montré avec la souris (gesture_shapes.gd, steps_between) : ses tailles et son sens ; il n'est plus décalé, mais reste inversé, et aux pieds ou non.
func set_stairs(made: Dictionary, ahead: Vector3i) -> void:
	if is_fixed():
		return
	_own_right()
	var there := sizes()
	there.largeur = made.largeur
	there.marches = made.marches
	there.marche_hauteur = made.marche.x
	there.marche_longueur = made.marche.y
	var before: Dictionary = current.escaliers
	current.escaliers = fresh_place()
	for key: String in ["inverse", "pieds"]:
		current.escaliers[key] = before[key]
	if not set_direction(ahead, made.sens, ahead):
		changed.emit()

# La hauteur et la longueur d'une marche.
func step() -> Vector2i:
	return Shapes.ONE if is_solid() else Vector2i(sizes().marche_hauteur, sizes().marche_longueur)

func _length_key() -> String:
	return "profondeur" if current.forme == BOX else "marches"

# B + molette : la taille suivante, jusqu'à la limite : le côté du cube, les paliers du pavé, la longueur d'un passage.
func step_size(direction: int, most: int) -> void:
	if is_fixed():
		return
	_own_right()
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
	var bounds: Array = SIZES[form()][key]
	# Un passage où l'on tient debout : « Restant » ne propose jamais moins (une marche se fait en plusieurs gestes).
	var least: int = bounds[0] if is_solid() or key != "hauteur" else bounds[2]
	var tried := sizes().duplicate()
	for value in range(bounds[1], least, -1):
		tried[key] = value
		if _volume_of(tried) <= most:
			return value
	return least

func set_rest(key: String, most: int) -> void:
	set_size(key, rest(key, most))

# Les trois dimensions pour gesture_shapes.gd : largeur, hauteur, puis profondeur (d'un escalier : toutes ses marches).
func size() -> Vector3i:
	var there := sizes()
	if current.forme == Shapes.CUBE:
		return Vector3i.ONE * int(there.cote)
	return Vector3i(there.largeur, there.hauteur, there.profondeur if current.forme == BOX else there.marches * there.marche_longueur)

func volume() -> int:
	return _volume_of(sizes())

func _volume_of(there: Dictionary) -> int:
	if form() == Shapes.CUBE:
		return int(there.cote) ** 3
	if form() == BOX:
		return there.largeur * there.hauteur * there.profondeur
	# Un escalier posé (ou enlevé, « Inverser ») est plein : une marche, puis deux l'une sur l'autre, puis trois…
	return there.largeur * there.marche_longueur * (there.marches * there.hauteur if right != null and not takes_steps() else there.marche_hauteur * there.marches * (there.marches + 1) / 2)

static func limit(survival: bool, tool: String) -> int:
	return int(TOOL_LIMITS.get(tool, HAND_LIMIT)) if survival else CREATIVE_LIMIT

# Trop grand (en rouge, le clic ne fait rien) ? Une seule tranche aux pieds, ou une seule marche, passe toujours, en plusieurs
# gestes s'il le faut.
func fits(most: int) -> bool:
	var there := size()
	if right == null:
		return current.auto or volume() <= most or not is_solid() and sizes().marches == 1
	return volume() <= most or current.auto or is_passage() and there.z <= (1 if is_solid() else step().y) and there.x * there.y <= PASSAGE_SLICE

# Les dimensions du geste ; en Auto, réduites à la limite de ce qu'on tient (la plus grande dimension d'abord).
func gesture_size(most: int) -> Vector3i:
	var there := size()
	if right == null:
		return there
	if current.auto and is_passage():
		there.z = mini(there.z, longest(most) * step().y)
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

# --- Copier et coller (0.1.3.11, #504, demande de l'utilisateur) : d'un clic à l'autre, d'un pinceau à l'autre ---

# La forme montrée, ses tailles et sa place ; ni les actions, ni la matière, ni le nom. La hauteur du passage d'un escalier posé ne se voit pas : pas copiée.
func copy_shape() -> void:
	var there := _place() if not current.auto else (fresh_side() if is_solid() else fresh_place())
	copied = {"forme": form(), "tailles": {}, "pieds": starts_at_feet(), "inverse": is_inverted(), "regard": follows_look(),
		"decalage": there.decalage.duplicate(), "tours": there.tours.duplicate()}
	for key: String in dimensions():
		copied.tailles[key] = sizes()[key]

func paste_shape() -> bool:
	if copied.is_empty() or is_fixed():
		return false
	# Auto reste Auto si la forme copiée n'est pas déplacée : il n'a pas de place à lui.
	if copied.pieds != (not copied.forme in [Shapes.CUBE, BOX]) or copied.inverse or copied.regard or (copied.decalage.values() + copied.tours.values()).any(func(each: int) -> bool: return each != 0):
		_own()
	else:
		_own_right()
	current.forme = copied.forme
	current.tailles[copied.forme].merge(copied.tailles, true)
	var there := _place()
	for key: String in ["pieds", "inverse"]:
		there[key] = copied[key]
	for key: String in ["decalage", "tours"]:
		there[key] = copied[key].duplicate()
	if is_solid():
		current.regard = copied.regard
	changed.emit()
	return true

# --- Les pinceaux du joueur ---

# « Garder », en un clic : le nom est trouvé tout seul ; un temporaire devient un pinceau du joueur. Depuis Auto : un pinceau à soi, qui fait la même chose.
func keep(folder := "") -> int:
	if saved.size() >= BRUSHES_MAX:
		return -1
	if not is_fixed():
		_own()
	return keep_as(temps[temp].name if temp >= 0 else _free_name(_own_name()), folder)

# Une copie du pinceau en main ; de « Par défaut » : un pinceau comme les autres.
func _unlocked() -> Dictionary:
	var made := current.duplicate(true)
	if is_fixed():
		made.auto = false
		made.erase("fixe")
		made.droit.erase("fixe")
	return made

# Garde le pinceau réglé sous ce nom, dans ce dossier (« » : aucun) ; rend sa place, ou -1 (liste pleine, nom vide).
func keep_as(name: String, folder := "") -> int:
	name = clean_name(name)
	if name.is_empty() or saved.size() >= BRUSHES_MAX:
		return -1
	var made := _unlocked()
	made.nom = name
	made.dossier = folder if folder in folders else ""
	made.favori = favorites().size() < FAVORITES
	saved.append(made)
	if temp >= 0:
		temps.remove_at(temp)
		temp = -1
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

# De « Par défaut », le pinceau gardé qu'on avait revient comme on l'a laissé, même changé ; un temporaire, toujours.
func choose(index: int) -> void:
	if index == SINGLE:
		_enter_single()
		changed.emit()
		return
	var back := is_fixed()
	_leave_single()
	_shapes = []
	_on_right = false
	if back and index >= 0 and index == chosen:
		changed.emit()
		return
	if index == -1:
		set_auto()
		return
	_leave_temp()
	if index < 0:
		temp = FIRST_TEMP - index
		current = temps[temp].brush
		_on_right = temps[temp].right
		chosen = -1
	else:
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

# 0.1.4 (#521) : un pinceau gardé qu'on supprime va dans la Poubelle de son instance (trash_bin.gd). Sans instance (Web, « Anciennes versions du jeu ») : null, et il
# est supprimé pour de bon ; le menu le dit avant (question).
const BIN := "res://scripts/launcher/trash_bin.gd"
const FOR_GOOD := "Supprimé pour de bon."

# Le dossier de réglages d'où vient ce pinceau : celui de la première personne, ou d'une autre (people.gd). "" : il n'est pas rangé par thème, donc pas dans une instance.
func _settings() -> String:
	var end := "/" + SettingsFiles.PLACES[SettingsFiles.BRUSHES]
	return path.trim_suffix(end) if path.ends_with(end) else ""

func _data() -> String:
	return SettingsFiles.People.settings_of(_settings()).trim_suffix("parametres")

func _bin() -> GDScript:
	if _settings().is_empty() or OS.has_feature("web"):
		return null
	var bin: GDScript = load(BIN)
	return bin if bin.takes(_data()) else null

func question() -> String:
	var bin := _bin()
	return bin.question(bin.BRUSH) if bin != null else FOR_GOOD

# "" : supprimé ; sinon pourquoi la Poubelle n'en a pas voulu, et il reste dans la liste.
func throw_away(index: int) -> String:
	var bin := _bin()
	if bin != null and not bin.put_brush(_data(), _written(saved[index]), saved[index].dossier, SettingsFiles.People.who(_settings())):
		return bin.last_error
	remove(index)
	return ""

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
	for each: Dictionary in saved + [_aside.brush if is_fixed() else current]:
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

# Alt + molette : « Par défaut », Auto, les favoris, puis les temporaires, en rond ; rend le nom du pinceau choisi.
func step_favorite(direction: int) -> String:
	var round := [SINGLE, -1] + favorites() + range(temps.size()).map(temp_id)
	var place := 0 if is_fixed() else round.find(temp_id(temp) if temp >= 0 else chosen)
	choose(round[wrapi(place + direction, 0, round.size()) if place >= 0 else 1])
	return title()

func title() -> String:
	if is_fixed():
		return "Par défaut"
	if is_plain():
		return "Auto"
	return temps[temp].name if temp >= 0 else current.nom

static func clean_name(name: String) -> String:
	return name.strip_escapes().strip_edges().left(NAME_MAX).strip_edges()

# --- La sauvegarde ---

# Lit les pinceaux du joueur ; fichier absent ou abîmé : Auto, et rien n'est perdu ailleurs.
func open(file_path: String) -> void:
	path = file_path
	temps = []
	temp = -1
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
	var fixed := is_fixed()
	_leave_single()
	var mine := {"current": current, "saved": saved, "folders": folders, "chosen": chosen, "single": _single, "survival": as_survival, "auto": _auto, "minutes": minutes}
	var untouched := current == fresh()
	var held: Dictionary = temps[temp] if temp >= 0 else {}
	_leave_temp()
	_fill(data)
	fixed = fixed or untouched and is_fixed()
	_leave_single()
	if mine.single != fresh_single():
		_single = mine.single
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
		if not held.is_empty():
			temp = temps.find(held)
	if mine.auto != fresh():
		_auto = mine.auto
	if mine.minutes != 0:
		minutes = mine.minutes
	_shapes = []
	if fixed:
		_enter_single()
	as_survival = as_survival or mine.survival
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
	_single = fresh_single()
	_aside = {}
	as_survival = false
	minutes = 0
	_auto = fresh()
	_shapes = []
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
			var there: Dictionary = data.en_cours.duplicate()
			there.erase(SINGLE_KEY)
			as_survival = there.get(SURVIVAL_KEY) is bool and there[SURVIVAL_KEY]
			there.erase(SURVIVAL_KEY)
			if there.get(MINUTES_KEY) is float or there.get(MINUTES_KEY) is int:
				minutes = int(there[MINUTES_KEY]) if int(there[MINUTES_KEY]) in MINUTES else 0
			there.erase(MINUTES_KEY)
			current = read(there)
			current.dossier = ""
			if _is_untouched(current):
				_auto = current.duplicate(true)
		var place: Variant = data.get("choisi")
		if (place is float or place is int) and int(place) >= 0 and int(place) < saved.size() and not current.auto:
			chosen = int(place)
			current.nom = saved[chosen].nom
			current.dossier = saved[chosen].dossier
		if data.get("en_cours") is Dictionary and data.en_cours.get(SINGLE_KEY) is Dictionary:
			_read_single(data.en_cours[SINGLE_KEY])

# « Par défaut » s'écrit dans le pinceau du moment : une version d'avant le garde sans s'en servir, et retrouve le pinceau qu'on avait.
const SINGLE_KEY := "defaut"
# De même, l'interrupteur « Survie », écrit seulement allumé.
const SURVIVAL_KEY := "survie"
# De même, la durée des temporaires, sauf « Jamais ».
const MINUTES_KEY := "temporaires"

func _read_single(data: Dictionary) -> void:
	var there := read({"auto": data.get("auto"), "garder": data.get("garder"), "cases": data.get("cases"), "droit": {"matieres": data.get("matieres")}})
	for key: String in ["auto", "garder", "cases"]:
		_single[key] = there[key]
	_single.droit.matieres = there.droit.matieres
	if data.get("choisi") is bool and data.choisi:
		_enter_single()

# Le pinceau du moment (sans « Par défaut », celui d'avant ; un temporaire ne s'écrit pas : Auto, sauf « liste pleine », qui a un nom) ; jamais ouvert, « Par défaut » ne s'écrit pas : le fichier reste le même.
func _current_written() -> Dictionary:
	var made := _written(_aside.brush if is_fixed() else (_auto if temp >= 0 and current.nom.is_empty() else current))
	var there := current if is_fixed() else _single
	if is_fixed() or there != fresh_single():
		made[SINGLE_KEY] = {"choisi": is_fixed(), "auto": there.auto, "garder": there.garder, "cases": there.cases, "matieres": there.droit.matieres}
	if as_survival:
		made[SURVIVAL_KEY] = true
	if minutes != 0:
		made[MINUTES_KEY] = minutes
	return made

func save() -> bool:
	if path.is_empty():
		return true
	return catch_up() and Files.write(path, {"version": FILE_VERSION, "choisi": _aside.chosen if is_fixed() else chosen, "en_cours": _current_written(), "dossiers": folders, "pinceaux": saved.map(_written)}, _known)

# Un clic droit jamais réglé ne s'écrit pas : les fichiers d'avant restent les mêmes.
static func _written(brush: Dictionary) -> Dictionary:
	var made := _side_written(brush)
	if brush.droit == fresh_right():
		made.erase("droit")
	else:
		made.droit = _side_written(brush.droit)
	return made

# Sans ce qui est comme au départ et qu'un pinceau d'avant n'avait pas : la marche, la place des escaliers, « Inverser ».
static func _side_written(side: Dictionary) -> Dictionary:
	var made := side.duplicate()
	if made.escaliers == fresh_place():
		made.erase("escaliers")
	if not made.inverse:
		made.erase("inverse")
	made.tailles = side.tailles.duplicate(true)
	for shape_id: String in [Shapes.STAIRS_UP, Shapes.STAIRS_DOWN]:
		for key: String in STEP_KEYS:
			if made.tailles[shape_id][key] == STAIRS[key][2]:
				made.tailles[shape_id].erase(key)
	return made

# Un pinceau lu dans un fichier : seulement des valeurs connues, dans leurs bornes, et des cases qui vont ensemble.
static func read(data: Dictionary) -> Dictionary:
	var made := fresh()
	made.nom = clean_name(str(data.get("nom", "")))
	made.dossier = clean_name(str(data.get("dossier", "")))
	for key: String in ["favori", "garder"]:
		if data.get(key) is bool:
			made[key] = data[key]
	_read_side(made, data)
	if data.get("droit") is Dictionary:
		_read_side(made.droit, data.droit)
		if data.droit.get("matieres") is bool:
			made.droit.matieres = data.droit.matieres
	if data.get("cases") is Dictionary:
		for action: String in ACTIONS:
			if data.cases.get(action) is bool:
				made.cases[action] = data.cases[action]
		for other: String in NEEDS:
			if not NEEDS[other].any(func(need: String) -> bool: return made.cases[need]):
				made.cases[other] = false
	if data.get("tout") is Dictionary:
		for shape_id: String in SIZES:
			if data.tout.get(shape_id) is bool:
				made.tout[shape_id] = data.tout[shape_id]
	_keep_unknown(made, data)
	return made

# La forme et la place d'un clic.
static func _read_side(made: Dictionary, data: Dictionary) -> void:
	for key: String in ["auto", "pieds", "regard"]:
		if data.get(key) is bool:
			made[key] = data[key]
	if data.get("forme") in SIZES.keys():
		made.forme = data.forme
	_read_place(made, data)
	if data.get("escaliers") is Dictionary:
		_read_place(made.escaliers, data.escaliers)
		made.escaliers.tours.tangage = 0
		if data.escaliers.get("pieds") is bool:
			made.escaliers.pieds = data.escaliers.pieds
	for shape_id: String in SIZES:
		var there: Variant = data.tailles.get(shape_id) if data.get("tailles") is Dictionary else null
		if not there is Dictionary:
			continue
		for key: String in SIZES[shape_id]:
			if there.get(key) is float or there.get(key) is int:
				made.tailles[shape_id][key] = clampi(int(there[key]), SIZES[shape_id][key][0], SIZES[shape_id][key][1])

static func _read_place(made: Dictionary, data: Dictionary) -> void:
	if data.get("inverse") is bool:
		made.inverse = data.inverse
	for group: Array in [["decalage", -OFFSET_LIMITS[1], OFFSET_LIMITS[1]], ["tours", 0, 3]]:
		if data.get(group[0]) is Dictionary:
			for key: String in made[group[0]]:
				var number: Variant = data[group[0]].get(key)
				if number is float or number is int:
					made[group[0]][key] = clampi(int(number), group[1], group[2])

# 0.1.3.6 : ce qu'une version plus récente a ajouté à un pinceau y reste, sans servir ici. « tout » : une forme connue sans valeur juste reste absente.
static func _keep_unknown(made: Dictionary, data: Dictionary) -> void:
	for key: String in data:
		if made.get(key) is Dictionary and data[key] is Dictionary:
			_keep_unknown(made[key], data[key])
		elif not made.has(key) and not key in SIZES:
			made[key] = data[key]
