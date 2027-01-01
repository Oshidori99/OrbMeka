extends RefCounted
# Trier et filtrer une liste d'OrbMeka Bureau (0.4, #500, demande de l'utilisateur) : Instances, Stockage et Poubelle. Les règles, sans rien à l'écran (list_bar.gd).
# Seulement l'affichage : rien ne bouge sur le disque. Le tri a autant de niveaux qu'on veut, et reste d'une fois à l'autre (bureau.json) ; le filtre, jamais : à
# l'ouverture, rien n'est caché. Les mêmes façons de faire que « Mes mondes », dans le jeu (world_sort.gd).
const Versions = preload("res://scripts/menus/version_ranges.gd")
# Lu seulement quand il sert.
const OPTIONS := "res://scripts/launcher/desk_options.gd"
const KEY := "tri_des_listes"
const UP := "montant"
const DOWN := "descendant"
const DAY := 86400
const NO_LIMIT := -1
# Ce qui se filtre par un minimum et un maximum, et en quoi ils se comptent. Une date : le nombre de jours passés depuis.
const UNITS := {"partie": "jours", "creation": "jours", "date": "jours", "mondes": "mondes", "taille": "Mo"}
# first : le sens au départ ; UP et DOWN : ce sens, en clair, au survol. Une liste prend ceux qui lui servent.
const CRITERIA := {
	"nom": {"name": "Nom", "image": "tri_nom", "first": UP, UP: "De A à Z", DOWN: "De Z à A"},
	"partie": {"name": "Dernière partie", "image": "tri_partie", "first": DOWN, UP: "La plus ancienne d'abord", DOWN: "La plus récente d'abord"},
	"creation": {"name": "Création", "image": "tri_creation", "first": DOWN, UP: "La plus ancienne d'abord", DOWN: "La plus récente d'abord"},
	"date": {"name": "Date", "image": "tri_creation", "first": DOWN, UP: "La plus ancienne d'abord", DOWN: "La plus récente d'abord"},
	"version": {"name": "Version du jeu", "image": "tri_version", "first": DOWN, UP: "La plus ancienne d'abord", DOWN: "La plus récente d'abord"},
	"mondes": {"name": "Nombre de mondes", "image": "reglage_monde", "first": DOWN, UP: "Le moins de mondes d'abord", DOWN: "Le plus de mondes d'abord"},
	"taille": {"name": "Taille", "image": "launcher_stockage", "first": DOWN, UP: "Le plus petit d'abord", DOWN: "Le plus gros d'abord"},
	"genre": {"name": "Genre", "image": "launcher_dossier", "first": UP, UP: "Rangé par genre", DOWN: "Rangé par genre, à l'envers"},
}

# Le nom de la liste dans le fichier, et les critères qu'elle propose, dans cet ordre.
var id := ""
var offered := []
# [{"par", "sens"}].
var levels := []
var wanted := nothing()
var _words := ""

# nom : ce qui est écrit ; genres : ceux qui sont cochés ; bornes : {critère: [au moins, au plus]}, choisis par le joueur (NO_LIMIT : pas de limite), dans UNITS.
static func nothing() -> Dictionary:
	return {"nom": "", "versions": Versions.nothing(), "genres": [], "bornes": {}}

# --- Le tri gardé ---

# keep : faux sur le Web et dans les exemples, où rien ne se lit ni ne s'écrit.
func read(keep: bool) -> void:
	var said: Variant = load(OPTIONS).read(KEY, {}) if keep else {}
	levels = _levels_from(said.get(id) if said is Dictionary else null)

# Un critère inconnu (bureau plus récent, fichier retouché) ou déjà pris est passé.
func _levels_from(said: Variant) -> Array:
	var found := []
	for each: Variant in said if said is Array else []:
		if each is Dictionary and each.get("par") in offered and not found.any(func(level: Dictionary) -> bool: return level.par == each.par):
			found.append({"par": each.par, "sens": each.sens if each.get("sens") in [UP, DOWN] else CRITERIA[each.par].first})
	return found

func write() -> bool:
	var said: Variant = load(OPTIONS).read(KEY, {})
	var all: Dictionary = said.duplicate() if said is Dictionary else {}
	all[id] = levels
	return load(OPTIONS).write(KEY, all)

# --- Les niveaux ---

# Un critère au plus une fois : deux fois le même ne départagerait plus rien.
func free_criteria() -> Array:
	return offered.filter(func(par: String) -> bool: return not levels.any(func(level: Dictionary) -> bool: return level.par == par))

func add_level() -> void:
	var free := free_criteria()
	if not free.is_empty():
		levels.append({"par": free[0], "sens": CRITERIA[free[0]].first})

func move_level(index: int, to: int) -> void:
	levels.insert(to, levels.pop_at(index))

# Un critère déjà pris par un autre niveau : les deux échangent leur place.
func choose(index: int, par: String) -> void:
	var other: int = levels.find_custom(func(level: Dictionary) -> bool: return level.par == par)
	if other < 0:
		levels[index] = {"par": par, "sens": CRITERIA[par].first}
	elif other != index:
		var level: Dictionary = levels[other]
		levels[other] = levels[index]
		levels[index] = level

func turn(index: int) -> void:
	levels[index].sens = UP if levels[index].sens == DOWN else DOWN

# --- Trier ---

# L'ordre des lignes (leurs numéros). known : ce qu'on sait de chacune, {critère: valeur} : texte pour le nom et la version, nombre pour le reste (les dates en secondes).
# Pareilles partout : elles gardent l'ordre d'avant. Une valeur absente, vide ou négative est inconnue : à la fin, dans les deux sens.
func order(known: Array) -> Array:
	var result := range(known.size())
	if levels.is_empty():
		return result
	var keys := levels.map(func(level: Dictionary) -> Array:
		# Une date vaut son jour quand un autre niveau vient après : à la seconde près, deux lignes ne seraient jamais pareilles.
		var coarse: bool = level != levels[-1]
		return known.map(func(facts: Dictionary) -> Variant: return _key(facts.get(level.par), level.par, coarse)))
	result.sort_custom(func(one: int, two: int) -> bool:
		for index in range(keys.size()):
			var a: Variant = keys[index][one]
			var b: Variant = keys[index][two]
			if a == null or b == null:
				if (a == null) != (b == null):
					return b == null
				continue
			var way: int = a.naturalnocasecmp_to(b) if levels[index].par == "nom" else int(a > b) - int(a < b)
			if way != 0:
				return way < 0 if levels[index].sens == UP else way > 0
		return one < two)
	return result

static func _key(value: Variant, par: String, coarse: bool) -> Variant:
	match par:
		"nom":
			return null if value == null else plain(value)
		"version":
			return null if value == null or value == "" else Versions.key(value)
		"partie", "creation", "date":
			return null if value == null or value <= 0 else (_day(value) if coarse else value)
	return null if value == null or value < 0 else value

# Le numéro du jour, à l'heure de ce PC.
static func _day(date: int) -> int:
	return floori((date + int(Time.get_time_zone_from_system().bias) * 60) / float(DAY))

# Majuscules et accents ne comptent pas.
static func plain(words: String) -> String:
	return TextServerManager.get_primary_interface().strip_diacritics(words.strip_edges()).replacen("œ", "oe").replacen("æ", "ae").to_lower()

# --- Filtrer ---

func set_name_wanted(words: String) -> void:
	wanted.nom = words
	_words = plain(words)

func clear_filter() -> void:
	wanted = nothing()
	_words = ""

# at : 0, au moins ; 1, au plus.
func set_limit(par: String, at: int, value: int) -> void:
	var ends: Array = wanted.bornes.get_or_add(par, [NO_LIMIT, NO_LIMIT])
	ends[at] = value
	if ends == [NO_LIMIT, NO_LIMIT]:
		wanted.bornes.erase(par)

# Combien de choix du filtre servent.
func filters() -> int:
	return [not _words.is_empty(), Versions.chosen(wanted.versions), not wanted.genres.is_empty()].count(true) + wanted.bornes.size()

# facts : comme pour trier ; now : maintenant, en secondes.
func suits(facts: Dictionary, now: int) -> bool:
	return (_words.is_empty() or plain(facts.get("nom", "")).contains(_words)) and Versions.suits(facts.get("version", ""), wanted.versions) \
		and (wanted.genres.is_empty() or facts.get("sorte", "") in wanted.genres) \
		and wanted.bornes.keys().all(func(par: String) -> bool: return _suits_limits(par, facts.get(par), now))

# Les deux bouts comptent, dans n'importe quel sens. Une valeur inconnue ne convient jamais.
func _suits_limits(par: String, value: Variant, now: int) -> bool:
	if _key(value, par, false) == null:
		return false
	var least: int = wanted.bornes[par][0]
	var most: int = wanted.bornes[par][1]
	if least != NO_LIMIT and most != NO_LIMIT and least > most:
		least = most
		most = wanted.bornes[par][0]
	# Aujourd'hui : 0 jour, hier : 1 ; une date à venir (horloge changée) compte pour aujourd'hui. Une taille s'arrondit comme elle s'affiche.
	var count: int = maxi(0, _day(now) - _day(value)) if UNITS[par] == "jours" else (roundi(value / 1048576.0) if UNITS[par] == "Mo" else int(value))
	return count >= least and (most == NO_LIMIT or count <= most)
