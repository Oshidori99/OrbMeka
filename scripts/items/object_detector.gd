extends RefCounted
# 0.0.9.9 (#335, demande de l'utilisateur) : le détecteur d'objets. O + D l'allume ou l'éteint ; il juge ce qu'on vise
# selon la dernière fabrication choisie dans O + F (retenue après la fermeture, et dans joueur.json « detecteur ») :
# une petite coche verte (ça convient) ou une croix rouge avec une raison courte (« trop court : 70 cm, il faut 90 cm »),
# juste à côté du nom de ce qu'on vise (world.gd, _update_looked). Il juge un bâton au sol, un rejet debout, une branche
# d'arbre (le bois qu'on aurait en la cassant), et aussi les cailloux et les fibres quand la fabrication en demande.
# Les règles sont celles de la fabrication (crafting_rules.gd : rôles, tailles, tordue, pourrie…) : rien d'inventé.
# Aussi : la ligne d'infos d'un bois visé (longueur, épaisseur, souplesse, âge, état) et « Bon pour » des détails (D + T).
const Rules = preload("res://scripts/items/crafting_rules.gd")
const Inventory = preload("res://scripts/items/inventory.gd")

# Rôles de chaque fabrication (les mêmes que l'écran O + F, crafting_ui.gd ROLES).
const ROLES := {"tresser": ["fibres"], "tailler": ["pierre", "percuteur"], "fendre": ["manche", "eclat"], "assembler": ["fendu", "tete"], "ficeler": ["a_ficeler", "lien"], "nouer": ["filet", "bretelle"], "detresser": ["tresse"], "defaire": ["outil_fait"], "relier": ["outil_use", "lien"], "ecorcer": ["bois", "eclat"], "torche": ["baton_torche", "meche"], "archet": ["arc", "corde_arc"], "feu": ["pierres", "bois_feu", "amadou"], "epieu": ["hampe", "eclat"], "gourdin": ["massue", "eclat"], "pelote": ["baton_pelote", "boule_pelote", "fil_pelote"], "balle_fibres": ["boule_balle", "fil_balle"]}
const WOOD_IDS := ["branche", "tronc"]
const STONE_ROLES := ["pierre", "percuteur", "pierres", "casse"]
const FIBRE_ROLES := ["fibres", "meche", "amadou", "boule_pelote", "fil_pelote", "boule_balle", "fil_balle"]
# Ce que dit « Bon pour » (détails) : rôle de bois → nom court de la fabrication.
const USES := [["hampe", "épieu"], ["massue", "gourdin"], ["manche", "manche d'outil"], ["baton_torche", "torche"], ["arc", "archet"]]

# 0.0.9.19 (#361, demande de l'utilisateur) : la loupe « Trouver » (O + F) : où trouver l'objet cherché, ou comment le faire,
# en une ligne, montrée en bas de l'écran tant que la recherche dure (world.gd, find_hint). Les mêmes faits que le carnet.
const FIND_HINTS := {
	"fibres": "R maintenu sur une ortie, du lin ou des herbes longues",
	"pierre": "Un silex ou un calcaire (taille 3 à 5) au sol : R",
	"percuteur": "Un caillou au sol : R",
	"casse": "Un caillou au sol : R",
	"pierres": "4 cailloux au sol : R",
	"manche": "Branche de 2 à 5 cm : au sol, ou sur un arbre (clic gauche maintenu)",
	"eclat": "O + F → Tailler : un caillou et un silex ou un calcaire",
	"fendu": "O + F → Fendre : une branche et un éclat",
	"tete": "O + F → Tailler : une tête de hache ou de pioche",
	"a_ficeler": "O + F → Assembler : la tête dans la branche fendue",
	"lien": "3 ficelles (O + F → Tresser) ou une liane (R sur un tilleul à liane)",
	"filet": "3 cordelettes : O + F → Tresser 3 ficelles",
	"bretelle": "Une cordelette, ou une liane (R sur un tilleul à liane)",
	"tresse": "Une ficelle ou une cordelette à défaire",
	"outil_fait": "Une hache ou une pioche faite",
	"outil_use": "Une hache ou une pioche usée",
	"bois": "Un bâton, une bûche ou un fruit à éplucher",
	"baton_torche": "Bâton de 2 à 5 cm, 30 cm à 1,2 m : au sol ou sur un arbre",
	"meche": "3 fibres du même type : R maintenu sur une plante",
	"arc": "Branche souple de 1 à 3 cm : sur un arbre (clic gauche maintenu)",
	"corde_arc": "Une cordelette : O + F → Tresser 3 ficelles",
	"bois_feu": "Un bâton ou une bûche : au sol, ou R sur une branche couchée",
	"amadou": "3 fibres ou un morceau d'écorce",
	"hampe": "Un rejet droit au pied d'un noisetier (clic gauche maintenu)",
	"massue": "Branche épaisse de 4 à 10 cm : sur un arbre, ou une petite bûche",
	"baton_pelote": "Bâton fin de 1 à 3 cm : au sol ou sur un arbre",
	"boule_pelote": "3 fibres du même type : R maintenu sur une plante",
	"fil_pelote": "Une ficelle : O + F → Tresser 3 fibres",
	"boule_balle": "5 fibres du même type : R maintenu sur une plante",
	"fil_balle": "Une ficelle : O + F → Tresser 3 fibres",
}

static func find_hint(role: String) -> String:
	return str(FIND_HINTS.get(role, ""))

# Nom de la fabrication jugée (« Épieu », « Tête de hache »…).
static func action_name(action: String, head: String = "") -> String:
	if action == "tailler" and Rules.CHOICE_NAMES.has(head):
		return Rules.CHOICE_NAMES[head]
	if Rules.CHOICE_NAMES.has(action):
		return Rules.CHOICE_NAMES[action]
	return Rules.ACTION_NAMES.get(action, action)

static func roles(action: String) -> Array:
	return ROLES.get(action, [])

# Un objet (à plat) convient-il à ce rôle ?
static func fits(role: String, value: Dictionary, head: String = "") -> bool:
	var id: String = value.get("objet", "")
	match role:
		"pierre":
			return Rules._fits("pierre_eclat" if head == "eclat" else "pierre", value)
		"percuteur":
			return Rules._fits("percuteur", value)
		"fibres":
			return Rules.CORDS.has(id)
		"meche", "boule_pelote", "boule_balle":
			return id.begins_with("fibre_")
		"amadou":
			return id.begins_with("fibre_") or id in ["ecorce", "ecorce_pin"]
		"pierres":
			return id in Rules.PEBBLE_IDS
		"filet", "bretelle":
			return Rules.BAG_CORDS.has(id) or (role == "bretelle" and id == "liane")
		"lien":
			return Rules.BINDS.has(id)
	return Rules.fits_more(role, value)

# Jugement : {} si le détecteur n'a rien à dire sur cet objet ; sinon {"ok": vrai ou faux, "raison": texte court}.
# 0.0.9.15 (#353) : « only » : un seul objet de la fabrication cherché (bouton « Trouver » de O + F) ; vide : tous.
static func judge(action: String, head: String, value: Dictionary, only: String = "") -> Dictionary:
	if value.is_empty() or not ROLES.has(action):
		return {}
	var id: String = value.get("objet", "")
	var list := roles(action)
	# Tailler : n'importe quel caillou frappe ; un silex ou un calcaire se juge comme la pierre à tailler.
	if not only.is_empty() and list.has(only):
		list = [only]
	elif action == "tailler" and Rules.KNAP_STONES.has(id):
		list = ["pierre"]
	for role in list:
		if fits(role, value, head):
			return {"ok": true, "raison": ""}
	# Ne convient pas : seulement pour ce que la fabrication pourrait prendre (du bois si elle en demande, des cailloux,
	# des fibres) ; le reste (une pomme pour un épieu) : rien.
	if id in WOOD_IDS:
		for role in list:
			if Rules.WOOD_ROLES.has(role):
				return {"ok": false, "raison": wood_reason(role, value)}
		if "fendu" in list:
			return {"ok": false, "raison": "pas fendu : d'abord O + F → Fendre"}
		if list.any(func(role): return role in ["bois_feu", "bois"]):
			return {"ok": false, "raison": _state_reason(value, "déjà écorcé" if "bois" in list else "ne convient pas")}
		# 0.0.9.15 (#353) : un seul objet cherché, qui n'est pas du bois (l'éclat de l'épieu) : rien à dire sur un bois.
		if not only.is_empty():
			return {}
		return {"ok": false, "raison": "pas de bois pour %s" % action_name(action, head).to_lower()}
	if id in Rules.PEBBLE_IDS and list.any(func(role): return role in STONE_ROLES):
		return {"ok": false, "raison": stone_reason(head, value)}
	if (id.begins_with("fibre_") or id.begins_with("ficelle_")) and list.any(func(role): return role in FIBRE_ROLES):
		return {"ok": false, "raison": "il faut des fibres" if "meche" in list else "ne convient pas"}
	return {}

static func _state_reason(value: Dictionary, otherwise: String) -> String:
	if int(value.get("pourrie", 0)) == 1:
		return "pourri"
	if int(value.get("fendue", 0)) == 1:
		return "déjà fendu"
	if int(value.get("brulee", 0)) == 1:
		return "brûlé"
	return otherwise

static func _number(x: float) -> String:
	return str(snappedf(x, 0.1)).trim_suffix(".0").replace(".", ",")

# Raison courte d'un bois refusé pour un rôle (mêmes règles que Rules.wood_refusal).
static func wood_reason(role: String, value: Dictionary) -> String:
	var sizes: Array = Rules.WOOD_ROLES.get(role, [Vector2.ZERO, Vector2.ZERO])
	var thickness: Vector2 = sizes[0]
	var lengths: Vector2 = sizes[1]
	var state := _state_reason(value, "")
	if not state.is_empty():
		return state
	if role == "hampe" and int(value.get("tordue", 0)) == 1:
		return "tordu : il faut une branche droite"
	if role == "hampe" and value.get("objet", "") != "branche":
		return "une bûche : il faut une branche (moins de 4 cm)"
	var thick := Rules.mean_thickness(value)
	var centimetres := roundi(float(value.get("longueur", 0.0)) * 100.0)
	if centimetres < roundi(lengths.x * 100.0):
		return "trop court : %d cm, il faut %d cm" % [centimetres, roundi(lengths.x * 100.0)]
	if centimetres > roundi(lengths.y * 100.0):
		return "trop long : %d cm, %d cm au plus" % [centimetres, roundi(lengths.y * 100.0)]
	if thick < thickness.x - 0.001:
		return "trop fin : %s cm, il faut %s cm" % [_number(thick), _number(thickness.x)]
	if thick > thickness.y + 0.001:
		return "trop épais : %s cm, %s cm au plus" % [_number(thick), _number(thickness.y)]
	return "ne convient pas"

static func stone_reason(head: String, value: Dictionary) -> String:
	var id: String = value.get("objet", "")
	if not Rules.KNAP_STONES.has(id):
		return "il faut un silex ou un calcaire"
	var sizes: Array = Rules.FLAKE_SIZES if head == "eclat" else Rules.KNAP_SIZES
	return "taille %d : il faut %d à %d" % [int(value.get("taille", 0)), int(sizes[0]), int(sizes[-1])]

# Ligne d'infos d'un bois visé : « 120 cm · 3,1 → 1,8 cm · souple · jeune · vert ». « » si ce n'est pas du bois.
static func wood_info(value: Dictionary) -> String:
	if not value.get("objet", "") in WOOD_IDS:
		return ""
	var parts := []
	if value.has("longueur"):
		parts.append("%d cm" % roundi(float(value.longueur) * 100.0))
	if value.has("epaisseur"):
		var thick := float(value.epaisseur)
		parts.append("%s cm" % _number(thick) if not value.has("fin") else "%s → %s cm" % [_number(thick), _number(float(value.fin))])
	if value.has("souplesse"):
		parts.append(Inventory.SUPPLE_NAMES[clampi(int(value.souplesse), 1, 5) - 1])
	if value.has("age"):
		parts.append(Inventory.AGE_NAMES[clampi(int(value.age), 1, 5) - 1])
	var state := "pourri" if int(value.get("pourrie", 0)) == 1 else ("mort" if int(value.get("morte", 0)) == 1 else "vert")
	if int(value.get("tordue", 0)) == 1:
		state += ", tordu"
	if int(value.get("fendue", 0)) == 1:
		state += ", fendu"
	parts.append(state)
	return " · ".join(parts)

# « Bon pour : épieu, torche » (détails D + T d'un bois) ; « » s'il ne sert à aucune de ces fabrications.
static func uses_line(value: Dictionary) -> String:
	if not value.get("objet", "") in WOOD_IDS:
		return ""
	var good := []
	for each: Array in USES:
		if each[0] == "manche":
			if int(value.get("fendue", 0)) == 0 and Rules.good_handle(value):
				good.append(each[1])
			elif int(value.get("fendue", 0)) == 0 and Rules.good_shuttle(value):
				good.append("navette")
		elif Rules.fits_more(each[0], value):
			good.append(each[1])
	if good.is_empty():
		return "Bon pour : feu, écorce" if Rules.fits_more("bois_feu", value) else ""
	return "Bon pour : " + ", ".join(good)

# --- La petite marque, dessinée dans le jeu (aucune image à charger) ---
class Mark extends Control:
	var ok := true

	func set_ok(value: bool) -> void:
		if value != ok:
			ok = value
			queue_redraw()

	func _draw() -> void:
		var side := minf(size.x, size.y)
		var origin := (size - Vector2(side, side)) * 0.5
		var width := maxf(side * 0.16, 2.0)
		var shadow := Color(0.0, 0.0, 0.0, 0.7)
		var points: Array
		if ok:
			points = [[Vector2(0.16, 0.55), Vector2(0.42, 0.8), Vector2(0.86, 0.22)]]
		else:
			points = [[Vector2(0.2, 0.2), Vector2(0.8, 0.8)], [Vector2(0.8, 0.2), Vector2(0.2, 0.8)]]
		for line: Array in points:
			var drawn := PackedVector2Array()
			for point: Vector2 in line:
				drawn.append(origin + point * side)
			draw_polyline(drawn, shadow, width + 2.0, true)
			draw_polyline(drawn, Color(0.35, 0.95, 0.4) if ok else Color(1.0, 0.32, 0.28), width, true)
