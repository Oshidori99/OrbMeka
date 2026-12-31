extends RefCounted
# « Mes mondes », trier et filtrer (0.1.4.1, #529, demande de l'utilisateur) : les règles, sans rien à l'écran (world_sort_bar.gd). Seulement l'affichage : rien n'est
# écrit chez les mondes, ni dans leurs dossiers, ni dans worlds.json.
const Qualities = preload("res://scripts/menus/video_qualities.gd")
const SettingsFiles = preload("res://scripts/menus/settings_files.gd")
const Metadata = preload("res://scripts/world/world_metadata.gd")
const FILE := "tri-des-mondes.json"
const UP := "montant"
const DOWN := "descendant"
# Les noms des critères sont ceux du fichier. short : un mot, dans son bouton ; first : le sens au départ ; UP et DOWN : ce sens, en clair, au survol.
const CRITERIA := {
	"nom": {"name": "Nom", "short": "Nom", "image": "tri_nom", "first": UP, UP: "De A à Z", DOWN: "De Z à A"},
	"partie": {"name": "Dernière partie", "short": "Partie", "image": "tri_partie", "first": DOWN, UP: "La plus ancienne d'abord", DOWN: "La plus récente d'abord"},
	"creation": {"name": "Date de création", "short": "Création", "image": "tri_creation", "first": DOWN, UP: "La plus ancienne d'abord", DOWN: "La plus récente d'abord"},
	"temps": {"name": "Temps de jeu", "short": "Temps", "image": "pinceau_duree", "first": DOWN, UP: "Le moins joué d'abord", DOWN: "Le plus joué d'abord"},
	"version": {"name": "Version de création", "short": "Version", "image": "tri_version", "first": DOWN, UP: "La plus ancienne d'abord", DOWN: "La plus récente d'abord"},
}
# Dans le filtre : version ou date pas connue. Aucune version ne s'écrit ainsi.
const UNKNOWN := "?"
const PLAYED := {"jour": "Aujourd'hui", "semaine": "7 jours", "mois": "30 jours", "ancien": "Plus ancien"}
const DAY := 86400.0
const NO_FILTER := {"nom": "", "mode": "", "version": "", "partie": ""}

# Tout ce qui est choisi : les niveaux de tri [{"par", "sens"}] (gardés d'une fois à l'autre), le filtre, et si tous les dossiers comptent (jamais gardés : au
# lancement, aucun monde n'est caché).
var state := {"tri": [], "filtre": NO_FILTER.duplicate(), "partout": false}
# Le filtre écrit simplement : pas refait pour chaque monde.
var _wanted := ""

# --- Le réglage gardé ---

static func path_of(settings: RefCounted) -> String:
	if settings.storage_path == settings.DEFAULT_PATH:
		return SettingsFiles.path_in(settings.folder(), FILE)
	return settings.storage_path.get_basename() + "-" + FILE

func read(settings: RefCounted) -> void:
	var said: Variant = settings._look(path_of(settings)).get("data")
	state.tri = levels_from(said.get("tri") if said is Dictionary else null)

# Un critère inconnu (version plus récente, fichier retouché) ou déjà pris est passé.
static func levels_from(said: Variant) -> Array:
	var levels := []
	for each: Variant in said if said is Array else []:
		if each is Dictionary and CRITERIA.has(each.get("par")) and not levels.any(func(level: Dictionary) -> bool: return level.par == each.par):
			levels.append({"par": each.par, "sens": each.sens if each.get("sens") in [UP, DOWN] else CRITERIA[each.par].first})
	return levels

func keep(settings: RefCounted) -> bool:
	return settings._write_over(path_of(settings), {"tri": state.tri}, [])

# --- Les niveaux ---

# Un critère au plus une fois : deux fois le même ne départagerait plus rien.
func free_criteria() -> Array:
	return CRITERIA.keys().filter(func(id: String) -> bool: return not state.tri.any(func(level: Dictionary) -> bool: return level.par == id))

func add_level() -> void:
	var free := free_criteria()
	if not free.is_empty():
		state.tri.append({"par": free[0], "sens": CRITERIA[free[0]].first})

func remove_level(index: int) -> void:
	state.tri.remove_at(index)

func move_level(index: int, to: int) -> void:
	state.tri.insert(to, state.tri.pop_at(index))

# Un critère déjà pris par un autre niveau : les deux échangent leur place.
func choose(index: int, id: String) -> void:
	var other: int = state.tri.find_custom(func(level: Dictionary) -> bool: return level.par == id)
	if other == index:
		return
	if other >= 0:
		var level: Dictionary = state.tri[other]
		state.tri[other] = state.tri[index]
		state.tri[index] = level
	else:
		state.tri[index] = {"par": id, "sens": CRITERIA[id].first}

func turn(index: int) -> void:
	state.tri[index].sens = UP if state.tri[index].sens == DOWN else DOWN

# --- Ce qu'on sait d'un monde ---

# {"nom", "mode" ("" : inconnu), "creation", "partie", "version" ("" : inconnue), "temps" (en secondes ; -1 : inconnu)}. base : ce que dit monde.json ou la liste ;
# rien n'est deviné. version : celle où il a été créé.
static func facts(name: String, mode: String, created: Variant, stats: Dictionary) -> Dictionary:
	var played: Variant = stats.get("temps_de_jeu")
	var version := str(stats.get("version_creation", ""))
	return {"nom": plain(name), "mode": mode, "creation": _date(created), "partie": _date(stats.get("derniere_ouverture")), "version": version if Metadata.Launcher.valid_version(version) else "",
		"temps": float(played) if (played is float or played is int) and is_finite(played) and played >= 0.0 else -1.0}

static func _date(value: Variant) -> String:
	return "" if Metadata.format_creation_date(value) == Metadata.UNKNOWN else value

# Majuscules et accents ne comptent pas (les qualités vidéo s'écrivent de la même façon).
static func plain(name: String) -> String:
	var words := name.strip_edges()
	return "" if words.is_empty() else Qualities._plain(words).to_lower()

# « 0.1.10 » après « 0.1.9 », et « 0.1.3 » avant « 0.1.3.1 ».
static func version_key(version: String) -> String:
	return ".".join(Array(version.split(".")).map(func(part: String) -> String: return part.lpad(6, "0")))

# --- Trier ---

# L'ordre des lignes (leurs numéros) ; known : ce qu'on sait de chacune (facts). Pareilles partout : elles gardent l'ordre d'avant. Une valeur inconnue va à la fin,
# dans les deux sens.
func order(known: Array) -> Array:
	var result := range(known.size())
	var keys := []
	for index in range(state.tri.size()):
		var par: String = state.tri[index].par
		var coarse: bool = index < state.tri.size() - 1
		keys.append(known.map(func(facts: Dictionary) -> Variant: return _key(facts, par, coarse)))
	if keys.is_empty():
		return result
	var levels: Array = state.tri
	result.sort_custom(func(one: int, two: int) -> bool:
		for index in range(keys.size()):
			var a: Variant = keys[index][one]
			var b: Variant = keys[index][two]
			if a == null or b == null:
				if a != b:
					return b == null
				continue
			var way: int = a.naturalnocasecmp_to(b) if levels[index].par == "nom" else int(a > b) - int(a < b)
			if way != 0:
				return way < 0 if levels[index].sens == UP else way > 0
		return one < two)
	return result

# Ce qui se compare ; null : inconnu. coarse : un autre niveau vient après. Une date vaut alors son jour, et un temps de jeu ses minutes, comme il s'affiche : à la
# seconde près, deux mondes ne seraient jamais pareils et le niveau d'après ne servirait à rien.
static func _key(facts: Dictionary, par: String, coarse: bool) -> Variant:
	match par:
		"temps":
			return null if facts.temps < 0.0 else (floorf(facts.temps / 60.0) if coarse else facts.temps)
		"version":
			return null if facts.version.is_empty() else version_key(facts.version)
		"nom":
			return facts.nom
	return null if facts[par].is_empty() else (facts[par].left(10) if coarse else facts[par])

# --- Filtrer ---

func filtering() -> bool:
	return filters() > 0

func set_filter(what: String, value: String) -> void:
	state.filtre[what] = value
	_wanted = plain(state.filtre.nom)

func clear_filter() -> void:
	state.filtre = NO_FILTER.duplicate()
	_wanted = ""

# Combien de choix du filtre servent.
func filters() -> int:
	return state.filtre.values().filter(func(value: String) -> bool: return not value.strip_edges().is_empty()).size()

# now : la date d'aujourd'hui, écrite comme dans les mondes (heure de l'ordinateur).
func suits(facts: Dictionary, now: String) -> bool:
	var wanted: Dictionary = state.filtre
	return (_wanted.is_empty() or facts.nom.contains(_wanted)) and (wanted.mode.is_empty() or facts.mode == wanted.mode) \
		and (wanted.version.is_empty() or facts.version == ("" if wanted.version == UNKNOWN else wanted.version)) \
		and (wanted.partie.is_empty() or suits_played(facts.partie, wanted.partie, now))

# 7 et 30 jours glissants : le 1er du mois, « ce mois » serait vide. Une date à venir (l'horloge a été changée) compte dans les plus récentes.
static func suits_played(played: String, wanted: String, now: String) -> bool:
	if played.is_empty() or wanted == UNKNOWN:
		return played.is_empty() and wanted == UNKNOWN
	if wanted == "jour":
		return played.left(10) == now.left(10)
	var days := float(Time.get_unix_time_from_datetime_string(now) - Time.get_unix_time_from_datetime_string(played)) / DAY
	return days > 30.0 if wanted == "ancien" else days <= (7.0 if wanted == "semaine" else 30.0)

# Les versions de création de ces mondes, la plus récente d'abord ; UNKNOWN à la fin s'il en manque une.
static func versions_in(known: Array) -> Array:
	var found := {}
	for each: Dictionary in known:
		found[each.version] = true
	var versions := found.keys().filter(func(version: String) -> bool: return not version.is_empty())
	versions.sort_custom(func(one: String, two: String) -> bool: return version_key(one) > version_key(two))
	return versions + ([UNKNOWN] if found.has("") else [])
