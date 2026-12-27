extends RefCounted
# Mettre à jour les anciens fichiers (0.1.3.7, #464, demande de l'utilisateur) : une liste de règles, sans IA. « Ce qui vient des versions X à Y était ici, sa
# place est maintenant là. » Une règle de plus ici à chaque changement d'organisation, avec son essai (tests/anciens_fichiers_test.gd).
# - pending : ce qui est encore à une ancienne place. Ne fait que lire, sans même préparer un lien : « Réparer » s'en sert (repair.gd : look).
# - move : le met à sa place, par le code qui le fait déjà au départ (instances.gd : _bring, _settle_versions ; world_layout.gd) : jamais deux façons de ranger.
# - tidied : ce qui a été rangé, et où (NOTE), pour le dire dans « Réparer » même quand le jeu l'a fait tout seul.
# Rien n'est écrasé ni effacé : un fichier du joueur présent aux deux endroits est gardé deux fois. Le dossier OrbMeka ne bouge jamais : les anciennes versions du
# jeu y retrouvent tout. Une vieille version n'est jamais bloquée ; elle ne comprendra jamais un rangement inventé après elle.
# Rien du jeu ici : l'écran de départ le lit.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const SettingsFiles = preload("res://scripts/menus/settings_files.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")

# Dans l'ordre où elles se font. first, last : les versions du jeu qui rangeaient ainsi. asks : des dossiers du joueur changent de place, on le prévient avant
# (« Attention », update_page.gd). words : pour « Réparer » et la question.
const RULES := {
	"instances": {"first": "0.1.3.3", "last": "0.1.3.5", "asks": true, "words": "Tes instances viennent dans le dossier « OrbMeka-bureau »."},
	"found": {"first": "0.1.3.3", "last": "0.1.3.5", "asks": true, "words": "Ce qui avait été mis de côté vient dans « OrbMeka-bureau/sauvegardes »."},
	"versions": {"first": "0.1.3.5", "last": "0.1.3.5", "asks": false, "words": "Ses versions du jeu vont dans « launcher/versions »."},
	"copies": {"first": "0.1.3.4", "last": "0.1.3.5", "asks": false, "words": "Les copies de ses mondes vont dans « copie-des-mondes »."},
	"worlds": {"first": "0.0.5.20", "last": "0.1.3.3", "asks": false, "words": "Ses mondes vont dans de vrais dossiers, dans « mondes »."},
	"settings": {"first": "0.0.4.22", "last": "0.1.3.2", "asks": false, "words": "Ses réglages vont dans un dossier par thème."},
}
# Ce qui a été rangé, le plus récent en dernier. Dans le dossier de « Réparer » (Instances.OWN_FOLDERS).
const NOTE := "rangements.json"
const KEY := "rangements"
const MOST := 100
# Tenu pendant qu'on la récrit, avec ceux du bureau (instances.gd : _keep).
const SIGN := "rangements"

static var last_error := ""

# --- Regarder ---

# [{"rule", "place": l'instance (adresse ; "" : tout le bureau), "from", "to": adresses, "words", "asks"}], dans l'ordre des règles.
static func pending() -> Array:
	var before := Folders.still
	Folders.still = true
	var result := _pending()
	Folders.still = before
	return result

# one_by_one : regarder aussi dans chaque instance.
static func _pending(one_by_one := true) -> Array:
	var result := []
	if not Instances.on() or not Instances.common.is_absolute_path() or Instances.bureau_too_new():
		return result
	var base := Instances.common.get_base_dir()
	var old := base.path_join(Instances.OLD_FOLDER)
	# Les notes seules (la dernière instance ouverte) ne comptent pas : c'est un ancien launcher qui les refait. Ni un brouillon, vide du joueur.
	if not Instances.not_drafts(Folders.names_in(old)).is_empty():
		result.append(_item("instances", "", old, base.path_join(Instances.FOLDER)))
	var aside := base.path_join(Instances.OLD_ASIDE)
	if not Instances._is_link(aside) and not Folders.names_in(aside).is_empty():
		result.append(_item("found", "", aside, base.path_join(Instances.ASIDE)))
	if not one_by_one or Instances.in_old_place():
		return result
	for path: String in Instances._all():
		result.append_array(_pending_in(path))
	return result

# Une seule instance. Trop profonde pour être lue ici, ou rangée par une version plus récente : rien.
static func pending_in(path: String) -> Array:
	var before := Folders.still
	Folders.still = true
	var result := _pending_in(path)
	Folders.still = before
	return result

static func _pending_in(path: String) -> Array:
	var result := []
	if path.is_empty() or Folders.wide(path) > Instances.MOST or Instances.layout_of(path) > Instances.LAYOUT:
		return result
	var version := Instances.version_of(path)
	for name: String in [Instances.TRIED_VERSIONS, Instances.OLD_VERSIONS]:
		if _versions_left(path.path_join(name), path.path_join(Instances.VERSIONS)):
			result.append(_item("versions", path, path.path_join(name), path.path_join(Instances.VERSIONS)))
	for name: String in Instances._versions_beside(path.path_join(Instances.VERSIONS.get_base_dir())):
		result.append(_item("versions", path, path.path_join(Instances.VERSIONS.get_base_dir()).path_join(name), path.path_join(Instances.VERSIONS).path_join(name)))
	if Folders.copies_name(version) == Folders.COPIES and not Folders.copies_too_long(path, Instances._link_of(path)):
		var copies := Folders.misnamed_copies(path, version)
		if not copies.is_empty():
			result.append(_item("copies", path, copies, path.path_join(Folders.COPIES)))
	if Folders.knows(version) and Folders.unsettled(path):
		result.append(_item("worlds", path, path, Folders.worlds_root(path)))
	if SettingsFiles.knows(version):
		var settings := path.path_join("parametres")
		for name: String in SettingsFiles.PLACES:
			var wanted := SettingsFiles.path_in(settings, name)
			# Déjà là-bas aussi : les deux sont gardés, celui de là-bas est lu, et il n'y a plus rien à faire.
			if FileAccess.file_exists(settings.path_join(name)) and not FileAccess.file_exists(wanted):
				result.append(_item("settings", path, settings.path_join(name), wanted))
	return result

# Des versions du jeu encore à amener, ou en double (retirées là-bas). Un dossier du joueur qui a le même nom des deux côtés reste où il est.
static func _versions_left(old: String, new: String) -> bool:
	if not DirAccess.dir_exists_absolute(old) or Instances._is_link(old):
		return false
	return not DirAccess.dir_exists_absolute(new) or Folders.names_in(old).any(func(name: String) -> bool:
		return not DirAccess.dir_exists_absolute(new.path_join(name)) or (Launcher.valid_version(name) and not Launcher._program_in(old.path_join(name)).is_empty()))

# Tout ce qui est à une ancienne place, ou seulement les règles de tout le bureau : sans relire chaque instance.
static func pending_here() -> Array:
	var before := Folders.still
	Folders.still = true
	var result := _pending(false)
	Folders.still = before
	return result

# Ce dont le joueur doit être prévenu avant que quoi que ce soit ne bouge : regardé à chaque départ, donc seulement le bureau (aucune règle d'une instance ne
# demande : anciens_fichiers_test.gd le vérifie).
static func to_ask() -> Array:
	return pending_here().filter(func(each: Dictionary) -> bool: return each.asks)

static func _item(rule: String, place: String, from: String, to: String) -> Dictionary:
	return {"rule": rule, "place": place, "from": from, "to": to, "words": RULES[rule].words, "asks": RULES[rule].asks}

# --- Ranger ---

# Met à sa place ce que pending a trouvé ; long (des mondes) : dans un fil. Faux (last_error) : rien n'est perdu, tout est resté là-bas ou ici.
static func move(item: Dictionary) -> bool:
	last_error = ""
	Instances.last_error = ""
	match item.rule:
		"instances", "found":
			Instances._bring()
		"versions":
			Instances._settle_versions(item.place)
		"copies", "worlds":
			Instances.arrange_worlds(item.place, Instances.version_of(item.place))
		"settings":
			if SettingsFiles.arrange(item.place.path_join("parametres"), true):
				note("settings", item.place, item.from, item.to)
	var left := pending() if item.place.is_empty() else pending_in(item.place)
	if not left.any(func(each: Dictionary) -> bool: return each.rule == item.rule and each.from == item.from):
		return true
	last_error = Instances.last_error if not Instances.last_error.is_empty() else "Un autre programme s'en sert : ferme toutes les fenêtres d'OrbMeka et l'explorateur, puis réessaie."
	return false

# --- Ce qui a été rangé ---

# Noté juste après, là où c'est fait (instances.gd : _tidied). from et to : à partir du dossier qui contient OrbMeka et OrbMeka-bureau.
static func note(rule: String, place: String, from: String, to: String) -> void:
	# Dans un brouillon (« Un autre dossier ») : il aura un autre nom, ou s'en ira.
	if not Instances.on() or Instances.bureau_too_new() or place.trim_prefix(Instances.root + "/").begins_with("."):
		return
	# Le jeu et le bureau la relisent, puis la récrivent (0.1.3.9) : chacun son tour, comme Instances._keep. Au bout d'une demi-seconde, écrite quand même.
	var home := Instances._desk_place()
	var turn: FileAccess
	for time in range(Folders.Files.TRIES):
		turn = Folders.Files.hold(home, SIGN)
		if turn != null and not Folders.Files.held(home, SIGN):
			break
		Folders.Files.release(turn)
		turn = null
		OS.delay_msec(randi_range(1, 5) * Folders.Files.PAUSE)
	_note_now(rule, place, from, to)
	Folders.Files.release(turn)
	# Sans le bureau sur ce PC, ce dossier n'a rien d'autre. Windows n'enlève qu'un dossier vide.
	DirAccess.remove_absolute(home)

static func _note_now(rule: String, place: String, from: String, to: String) -> void:
	var path := Instances.own_settings("repair").path_join(NOTE)
	var kept := Folders.read(path)
	# Tenue : laissée telle quelle, ce n'est qu'une information. Abîmée : gardée à côté, sinon plus rien ne serait jamais noté.
	if kept.is_empty() and FileAccess.file_exists(path) and (Folders.Files.busy(path) or Folders.Files.set_aside(path).is_empty()):
		return
	var lines: Array = kept[KEY] if kept.get(KEY) is Array else []
	var base := Instances.common.get_base_dir() + "/"
	lines.append({"date": Time.get_datetime_string_from_system(false, true), "jeu": Launcher.current_version(), "regle": rule, "ou": "" if place.is_empty() else Instances.name_of(place),
		"de": from.trim_prefix(base), "vers": to.trim_prefix(base)})
	kept[KEY] = lines.slice(-MOST)
	Folders.write(path, kept)

# [{"date", "jeu", "regle", "ou": le nom de l'instance ("" : le bureau), "de", "vers"}], le plus récent d'abord.
static func tidied() -> Array:
	if not Instances.on():
		return []
	var kept: Variant = Folders.read(Instances.own_settings("repair").path_join(NOTE)).get(KEY)
	var lines: Array = kept.filter(func(line: Variant) -> bool: return line is Dictionary and RULES.has(line.get("regle"))) if kept is Array else []
	lines.reverse()
	return lines
