extends RefCounted
# « Réparer » (0.1.3.6, #450, choix de l'utilisateur) : des règles fixes, sans IA : une panne connue, une réparation précise, toujours la même. La page est
# dans repair_page.gd ; chaque panne est faite exprès dans tests/reparer_test.gd.
# - look : regarde tout sans rien changer, pas même la date d'un fichier. D'où ses propres lectures (_peek) : Folders.read remet un .tmp à sa place,
#   Files.held efface, et le catalogue du jeu répare en s'ouvrant.
# - fix : seulement après un clic. Chaque endroit est réservé, regardé une nouvelle fois, copié (kept), réparé, puis regardé encore. Une étape ne se fait que si
#   tout ce qu'elle peut changer (_state_of) a sa copie, et n'a pas bougé depuis.
# Une réparation, c'est un fichier écrit à côté puis mis à sa place (_put) : coupée n'importe où, rien n'est pire qu'avant, et la suivante reprend. Rien n'est
# effacé, aucun fichier ne change de nom : ce qui ne se lisait plus est dans les copies. Seul ce que son nom cache, ou ce qui est mal placé, en change (_name),
# d'un coup. Dans le doute, c'est seulement dit ("can" : faux).
# Ce que le jeu répare déjà lui-même en ouvrant une instance n'est pas refait ici.
# Une version du jeu plus récente que ce bureau (0.1.3.11, #495 : "ahead") : regardée et réparée aussi, si l'organisation de ses fichiers est connue (known_layout.gd),
# mais jamais sur une supposition. Abîmé veut dire coupé ou vide (_judge), pas « écrit autrement » ; un fichier ne revient que de son .tmp ou d'une copie de la même
# version du jeu ; un nom, un dossier ou une valeur inconnus ne sont ni touchés, ni dits abîmés ; ce que cette version finit elle-même en s'ouvrant lui est laissé.
# 0.1.3.7 (#464, #481) : trois sortes ("kind") : abîmé ; pas abîmé, mais mal placé ; à mettre à jour (encore à la place d'une ancienne version, file_rules.gd).
# Une seule ligne peut se réparer : needed dit ce qui doit l'être avec elle. notes : ce qui est bon à savoir, sans être une panne.
const Instances = preload("res://scripts/launcher/instances.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const SettingsFiles = preload("res://scripts/menus/settings_files.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Files = preload("res://scripts/launcher/safe_files.gd")
const Rules = preload("res://scripts/launcher/file_rules.gd")
const Known = preload("res://scripts/launcher/known_layout.gd")
# Le jeu lui-même : seulement au moment utile (tests/ecran_depart_test.gd).
const CATALOG := "res://scripts/world/world_catalog.gd"
const TREE := "res://scripts/world/world_tree.gd"
const CONTROLS := "res://scripts/menus/controls.gd"

# Un fichier : bon, absent, tenu par un autre programme (ce n'est pas une panne), ou abîmé.
const WELL := "well"
const GONE := "gone"
const HELD := "held"
const BAD := "bad"
# Entier, mais écrit d'une façon que ce bureau ne connaît pas, par une version du jeu plus récente : ni abîmé, ni touché (_judge).
const NEW := "new"
const FINE := [WELL, HELD, NEW]
# À la place de l'empreinte d'un fichier qui ne s'ouvre pas (_state_of).
const TAKEN := "?"
# Ce que Réparer écrit à côté d'un fichier avant de le mettre à sa place ; resté là, il compte comme un .tmp, et n'est pas plus long (adresses de Windows).
const DRAFT := ".rep"
const README := "A LIRE.txt"
const SUB_FOLDERS := "mondes-dossiers.json"
const LIBRARY := "bibliotheque.json"
const PLAYED := "versions-jouees.json"
# Les notes du retour (launcher_page.gd), dans launcher/.
const NOTES := ["retour.json", "retour-en-cours.json", "partie-en-cours.json"]
# Les restes d'une reprise de copie arrêtée en route (world_copies.gd : READY, BEFORE, TRASH).
const CUT := [".neuf", ".avant", ".vieux"]
const MARK := "GCPF"
# La dernière version du jeu avant les vrais dossiers de mondes (Folders.SINCE).
const LAST_LISTS := "0.1.3.3"
const STATS := "statistiques.json"
# Pas dedans (0.1.4) : temps.json (abîmé, le jeu le refait lui-même d'après joueur.json ; celui d'une copie dirait une autre heure), inventaire-repris.json et
# objets-inconnus.json. Comme tout nom inconnu : ni touchés, ni dits perdus ou abîmés.
const WORLD_FILES := {"joueur.json": "le joueur", "objets.json": "les objets", STATS: "les statistiques", "animaux.bin": "les animaux",
	"zones/modifications.json": "le terrain", "eau/lacs.json": "l'eau", "eau/cases.json": "l'eau"}
# Le jeu ne les efface jamais ; une zone, elle, s'en va quand elle redevient comme au début.
const NEVER_ERASED := ["joueur.json", "objets.json"]
# Les qualités vidéo du joueur (0.1.4, #488), un fichier chacune : seulement remises depuis ce qui a été écrit à côté. Sans cela, le jeu les met lui-même de côté.
const QUALITIES := "video/qualites"
const SETTINGS := {"parametres-generaux.json": "les paramètres généraux", "video.json": "l'image", "controles.json": "les touches", "personnage.json": "ton personnage",
	"attributs.json": "les attributs", "menus.json": "les menus", "tri-des-mondes.json": "le tri des mondes", "pinceaux.json": "les pinceaux", QUALITIES: "les qualités vidéo"}
# Dans cet ordre : un dossier que son nom cache, instance.json, une reprise de copie, les mondes, leurs dossiers, les listes, les réglages, ce qui est mal
# placé, et en dernier le rangement et les mises à jour, qui déplacent tout ce qui précède.
enum {NAMES, FIRST, RESTORE, WORLDS, FOLDERS, LISTS, REST, MOVES, ARRANGE, UPDATES}
# "kind" : abîmé (ce qui n'est pas dans KINDS), mal placé, à mettre à jour.
const BROKEN := "broken"
const MISPLACED := "misplaced"
const UPDATE := "update"
const KINDS := {"misplaced": MISPLACED, "inside": MISPLACED, "loose": MISPLACED, "low": MISPLACED, "update": UPDATE}
# Le dossier OrbMeka-bureau, dans un numéro de problème : aucun dossier de Windows ne peut s'appeler ainsi.
const BUREAU_ID := ":bureau"
# De quoi parle chaque règle (file_rules.gd : RULES).
const THINGS := {"instances": "tes instances", "found": "ce qui avait été mis de côté", "versions": "ses versions du jeu", "copies": "les copies de ses mondes", "worlds": "ses mondes",
	"settings": "ses réglages"}
const MARGIN := 30 * 1048576
# Le même nom que dans crash_report.gd (LIST).
const CRASHES := "rapports.json"
const ROUNDS := 4

const BUSY := "Elle est ouverte dans une autre fenêtre, ou quelqu'un y joue."
const OTHER := "Une autre fenêtre d'OrbMeka est ouverte."
const CLOSE_IT := "Ferme-la, puis regarde encore."
const NO_ROOM := "Pas assez de place sur le disque : il faut %s de plus."
const NOT_KEPT := "La copie d'avant n'a pas pu être faite : rien n'a été changé."
const USED := "Un autre programme tient ses fichiers : ferme l'explorateur, puis réessaie."
const STOPPED := "Arrêté avant la fin : recommence."
const NOT_DONE := "Ça n'a pas marché : ferme les autres fenêtres du jeu, puis réessaie."
const CHANGED := "Quelque chose a changé entre-temps : regarde encore."
const ON_PURPOSE := "Rien n'est touché : tu l'as peut-être mis là exprès. Sinon, déplace-le dans « %s »."
# Rangée par plus récent que ce bureau (#495) : lui seul se met à jour, « Réparer » n'est plus dans le jeu depuis la 0.1.3.9.
const UPDATE_DESK := Known.UPDATE_DESK
const LATER := "Rien n'est touché : sa version du jeu est plus récente que cet OrbMeka Bureau."
const UNSEEN := "Rien n'est touché : un de ses dossiers est un raccourci de Windows, ou son adresse est trop longue."

# Vrai : la page se ferme ; s'arrêter dès que possible, entre deux fichiers.
static var stopping := false
# Le dossier des copies faites par la dernière réparation ; "" : aucune.
static var kept := ""
# Pour les essais : l'âge d'un .tmp avant d'y croire (s), la place libre, les programmes ouverts ({numéro: nom}), un arrêt avant une écriture.
static var young := 5.0
static var free_space := Callable()
static var running := Callable()
# Quand un programme a démarré : started.call(numéro) → secondes, 0 si Windows ne le dit pas.
static var started := Callable()
static var stop_before := Callable()
# Ce qui se passe, à mesure (#479 : la page le montre en direct) : live.call(quoi, {"id", "kind", "where", "words", "why", "can"}), depuis le fil. Quoi : « place » (elle
# commence à regarder celle-là), « found », « now » (ce qu'elle répare), « done » (fini ; ce que fix rend à la fin est seul sûr).
static var live := Callable()

static var _catalog: GDScript
static var _controls: GDScript
static var _drafts := []
static var _programs: Variant = null
static var _starts := {}

# À appeler avant de lancer look ou fix dans un fil : ce qui vient du jeu se charge ici.
static func ready() -> void:
	if _catalog == null:
		# Celui-ci d'abord : il emmène les deux autres, au lieu de les charger l'un après l'autre (0,1 s de moins à la première ouverture de la page).
		var tree: GDScript = load(TREE)
		_catalog = load(CATALOG)
		_controls = load(CONTROLS)
		# Les noms des brouillons du jeu ; ceux qui finissent par un tiret ont une suite (_is_draft). « .en-cours- » sert aussi à « Tout sauvegarder ».
		var bin: GDScript = load(Instances.TRASH)
		_drafts = CUT + [DRAFT, _catalog.Copies.BACK, _catalog.Copies.DRAFT, _catalog.Copies.DRAFT + "-", tree.GOING, Instances.DRAFT, bin.COPIES, bin.ERASING, ".profond-"]

# --- Regarder ---

# Tout ce qui ne va pas : [{"id", "kind", "where": l'instance, "path": son dossier, "words": ce qui ne va pas, "why": ce qui sera fait (ou ce que le joueur peut
# faire), "can"}], et ce dont fix a besoin. progress(part de 0 à 1, ce qui se regarde).
static func look(progress := Callable()) -> Array:
	ready()
	_forget()
	var found := []
	if not _at_home():
		return found
	var places := _places(found)
	var state := {"done": 0, "all": 0}
	for place: Dictionary in places:
		_open_up(place, found)
		state.all += place.worlds.size() + 1
	var told := [0]
	var tell := func(words: String) -> void:
		if not words.is_empty():
			_step(words, state, progress)
		while told[0] < found.size():
			_say("found", found[told[0]])
			told[0] += 1
	for place: Dictionary in places:
		if stopping:
			return []
		_say("place", {"id": _short_id(place), "where": place.name})
		_look_at(place, found, tell)
		tell.call("")
	_look_bureau(_place(Instances.bureau()), found)
	tell.call("")
	_forget()
	return found

# Faux : sans instances (Web). Une adresse vide serait, pour le moteur, le dossier d'où il est lancé.
static func _at_home() -> bool:
	return Instances.common.is_absolute_path() and Instances.root.is_absolute_path()

# Rien n'est gardé d'un regard à l'autre.
static func _forget() -> void:
	_programs = null
	_starts = {}

# Ce que lisent instances.gd et file_rules.gd, sans qu'un .tmp soit remis à sa place (Folders.read).
static func _still(work: Callable) -> Variant:
	var before := Folders.still
	Folders.still = true
	var result: Variant = work.call()
	Folders.still = before
	return result

static func _say(what: String, each: Dictionary) -> void:
	if live.is_valid():
		live.call(what, {"id": each.id, "kind": each.get("kind", BROKEN), "where": each.where, "words": each.get("words", ""), "why": each.get("why", ""), "can": each.get("can", false)})

static func _step(words: String, state: Dictionary, progress: Callable) -> void:
	state.done += 1
	if progress.is_valid():
		progress.call(minf(float(state.done) / state.all, 1.0), words)

static func _problem(place: Dictionary, kind: String, about: String, words: String, why: String, phase := REST, steps := []) -> Dictionary:
	for step: Dictionary in steps:
		step.before = _state_of(place, step)
	var sure := steps.all(func(step: Dictionary) -> bool: return step.before != null)
	return {"id": "%s|%s|%s" % [_short_id(place), kind, about], "kind": KINDS.get(kind, BROKEN), "where": place.name, "words": words, "why": why if sure else UNSEEN,
		"can": sure and not steps.is_empty(), "path": place.path, "phase": phase, "steps": steps}

static func _short_id(place: Dictionary) -> String:
	return BUREAU_ID if place.bureau else place.path.trim_prefix(Instances.root + "/")

# Le dossier OrbMeka, puis chaque instance, même celle qui a perdu son instance.json.
static func _places(out: Array) -> Array:
	var result := [_place("")]
	var left := [Instances.root]
	while not left.is_empty():
		var folder: String = left.pop_front()
		var inside := _folders_in(folder)
		var noted := folder != Instances.root and _has(folder.path_join(Instances.NOTE))
		var alike := not noted and _like_an_instance(folder)
		if not noted and (not alike or folder == Instances.root or _holds_instance(folder)):
			# Un simple dossier où traînent des fichiers d'instance : avec un instance.json, il cacherait toutes celles qu'il contient.
			if alike:
				out.append(_problem(_place(folder), "loose", "", "Des fichiers d'instance traînent dans un simple dossier.", "S'il y a des mondes, mets-les dans le dossier « mondes » d'une instance : ici, le launcher ne les voit pas."))
			left.append_array(inside.map(func(name: String) -> String: return folder.path_join(name)))
			for name: String in _folders_in(folder, true):
				if _holds(folder.path_join(name), _is_one):
					result.append(_place(folder.path_join(name)))
			continue
		result.append(_place(folder))
	return result

static func _holds_instance(folder: String) -> bool:
	return _folders_in(folder).any(func(name: String) -> bool: return _has(folder.path_join(name).path_join(Instances.NOTE)) or _holds_instance(folder.path_join(name)))

static func _place(path: String) -> Dictionary:
	return {"path": path, "data": _data(path), "name": Instances.MAIN if path.is_empty() else path.get_file(), "main": path.is_empty(), "bureau": path == Instances.bureau(), "version": Instances.LAST_OLD,
		"sure": false, "guessed": false, "real": false, "once": false, "skip": false, "ahead": false, "worlds": [], "folders": [], "homes": {}, "lines": {}, "noted": [], "back": {}, "copied": {}, "going": []}

# Par son lien s'il existe déjà : son adresse est courte, le moteur y voit tout.
static func _data(path: String) -> String:
	if path.is_empty():
		return Instances.common
	var link := Instances.common.path_join("launcher").path_join(Instances.LINKS).path_join(path.md5_text().left(8)).path_join(Instances.TAIL)
	return link if _is_link(link) and _has(link.path_join(Instances.NOTE)) else path

# Un raccourci de Windows, même vers un disque débranché.
static func _is_link(folder: String) -> bool:
	var above := DirAccess.open(folder.get_base_dir()) if DirAccess.dir_exists_absolute(folder.get_base_dir()) else null
	return above != null and above.is_link(folder.get_file())

# Le fichier, ou au moins ce qui a été écrit à côté.
static func _has(path: String) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".tmp") or FileAccess.file_exists(path + DRAFT)

# Le nom d'un fichier, d'après celui de n'importe lequel de ses restes. Files.COPIED : peut-être coupé, il ne sert jamais à réparer.
static func _bare_name(name: String) -> String:
	return name.trim_suffix(Files.COPIED).trim_suffix(DRAFT).trim_suffix(".tmp")

# Ce que seule une instance contient. Un simple dossier du joueur peut s'appeler « mondes » ou « parametres » : ce sont les fichiers qui comptent.
static func _like_an_instance(folder: String) -> bool:
	if (Instances.LISTS.keys() + [SUB_FOLDERS, Folders.PLAN]).any(func(name: String) -> bool: return _has(folder.path_join(name))):
		return true
	if ([PLAYED, LIBRARY] + NOTES).any(func(name: String) -> bool: return _has(folder.path_join("launcher").path_join(name))):
		return true
	var settings := folder.path_join("parametres")
	if SettingsFiles.PLACES.keys().any(func(name: String) -> bool: return _has(settings.path_join(name)) or _has(settings.path_join(SettingsFiles.PLACES[name]))):
		return true
	var worlds := Folders.worlds_root(folder)
	return _has(worlds.path_join(Folders.NOTE)) or _folders_in(worlds).any(func(name: String) -> bool: return _has(worlds.path_join(name).path_join(Folders.BASE)))

# Une instance, même sans sa fiche ; pas un simple dossier, où rien ne s'écrit.
static func _is_one(folder: String) -> bool:
	return _has(folder.path_join(Instances.NOTE)) or _like_an_instance(folder)

# --- Cachés par leur nom ---

# Le jeu ne regarde pas un dossier dont le nom commence par un point : ce sont ses brouillons. Un monde ou une instance renommé ainsi dans l'explorateur a l'air
# perdu : il reprend un nom sans point, libre. Rien de ce qu'il contient ne change.
static func _is_hidden(folder: String) -> bool:
	return folder.get_file().begins_with(".")

static func _is_draft(name: String) -> bool:
	return name in _drafts or _drafts.any(func(start: String) -> bool: return start.ends_with("-") and name.begins_with(start))

# Ce dossier, ou un de ceux qu'il contient, même cachés.
static func _holds(folder: String, test: Callable) -> bool:
	return test.call(folder) or (_folders_in(folder) + _folders_in(folder, true)).any(func(name: String) -> bool: return _holds(folder.path_join(name), test))

# Dans une liste, le jeu ne voit que les mondes posés directement dans son dossier.
static func _look_hidden(place: Dictionary, out: Array) -> void:
	var tidy: Array = [Folders.worlds_root(place.data)] + place.folders.map(func(each: Dictionary) -> String: return each.folder) if place.real or place.once else []
	var listed: Array = Instances.LISTS.values().map(func(name: String) -> String: return place.data.path_join(name)).filter(func(root: String) -> bool: return not root in tidy)
	for root: String in tidy + listed:
		for name: String in _folders_in(root, true):
			if _holds(root.path_join(name), _is_world) if root in tidy else _is_world(root.path_join(name)):
				_say_hidden(place, root.path_join(name), "un monde", out)

static func _say_hidden(place: Dictionary, folder: String, what: String, out: Array) -> void:
	var itself: bool = folder == place.path
	var notes := _notes_in(folder) if itself else {}
	var about := "" if itself else folder.trim_prefix(place.data + "/")
	var words := "Le dossier « %s » contient %s, mais le jeu ne le voit pas : son nom commence par un point." % [folder.get_file(), what]
	if notes.values().any(func(note: Dictionary) -> bool: return not Known.known(note, str(note.get("version", "")))):
		out.append(_problem(place, "hidden", about, words, "Rien n'est touché : elle est rangée par un OrbMeka Bureau plus récent. " + UPDATE_DESK))
		return
	# Peut-être un brouillon de cette version-là, que ce bureau ne connaît pas (_is_draft).
	if place.ahead and not itself:
		out.append(_problem(place, "hidden", about, words, LATER + " S'il te manque, enlève ce point dans l'explorateur."))
		return
	var marked := notes.keys().filter(func(each: String) -> bool: return notes[each].get(Instances.MINE_KEY) == true)
	var to := _seen_name(folder, not itself and not place.real)
	out.append(_problem(place, "hidden", about, words, "Il s'appellera « %s ». Rien de ce qu'il contient ne change.%s" % [to.get_file(),
		"" if marked.is_empty() else " S'il y a déjà une autre « %s », elle revient comme une instance ordinaire." % Instances.MINE], NAMES, [{"do": "name", "folder": folder, "to": to, "marked": marked}]))

# Les fiches des instances d'un dossier, lui compris : {leur dossier: leur fiche}.
static func _notes_in(folder: String, result := {}) -> Dictionary:
	var file := folder.path_join(Instances.NOTE)
	if _has(file):
		var found := _peek(file)
		result[folder] = found.data if found.state == WELL else _beside(file).get("data", _salvaged(found, 1))
	elif not _like_an_instance(folder):
		for name: String in _folders_in(folder) + _folders_in(folder, true):
			_notes_in(folder.path_join(name), result)
	return result

# Son adresse avec le même nom, sans ses points du début, s'il est libre et accepté ; sinon « Souvenirs (2) ». listed : une liste refuse certaines lettres.
static func _seen_name(folder: String, listed: bool) -> String:
	var parent := folder.get_base_dir()
	var name := folder.get_file().lstrip(". ")
	var taken := (Folders.names_in(parent) + Folders.names_in(parent, true)).map(func(each: String) -> String: return each.to_lower())
	var clean: String = _catalog.Store.clean_folder_name(name)
	if name.to_lower() in taken or name.length() != clean.length() or (listed and name != clean):
		name = _catalog.Store.unique_folder_name(name, taken)
	return parent.path_join(name)

# Sa note, qui l'utilise, et ses mondes. "skip" : pas touchée, et c'est dit.
static func _open_up(place: Dictionary, out: Array) -> void:
	# Cachée, elle retrouve d'abord son nom ; un simple dossier qui vient de le retrouver n'a rien d'autre à regarder.
	place.skip = not place.main and (_is_hidden(place.path) or not _is_one(place.path))
	if place.skip:
		if _is_hidden(place.path):
			_say_hidden(place, place.path, "une instance", out)
		return
	place.skip = not place.main and not _read_note(place, out)
	if not place.skip and _in_use(place):
		place.skip = true
		out.append(_problem(place, "open", "", OTHER if place.main else BUSY, CLOSE_IT))
	if not place.skip:
		_find_worlds(place)

# instance.json. Faux : à ne pas regarder plus loin.
static func _read_note(place: Dictionary, out: Array) -> bool:
	var path: String = place.path.path_join(Instances.NOTE)
	var found := _peek(path)
	if found.state == HELD:
		_say_held(place, out)
		return false
	var beside := {} if found.state == WELL else _beside(path)
	var note: Dictionary = found.data if found.state == WELL else beside.get("data", {})
	if note.is_empty():
		note = _salvaged(found, 1)
		# Et ce que le launcher y lit encore, même après la cassure : sa version, son joueur. Sauf qu'elle serait lisible ici : dans le doute, elle n'est pas récrite.
		var pieces: Dictionary = _still(Instances._read_note.bind(place.path))
		pieces.erase(Instances.READABLE)
		note.merge(pieces)
		# Coupée avant la fin, elle peut encore dire qu'elle est rangée autrement : jamais récrite.
		var layout := RegEx.create_from_string("\"rangement\"\\s*:\\s*(\\d+)").search(found.get("text", ""))
		if layout != null:
			note.rangement = int(layout.get_string(1))
	if Instances._layout_in(note) > Instances.LAYOUT:
		out.append(_problem(place, "newer", "", "Elle est rangée par un OrbMeka Bureau plus récent.", "Elle n'est pas touchée. " + UPDATE_DESK))
		return false
	place.version = str(note.version) if Launcher.valid_version(str(note.get("version", ""))) else _guess(place)
	place.name = _name_of(place)
	place.ahead = Known.later(place.version)
	# Son numéro s'est perdu avec sa fiche : peut-être un plus grand.
	if not Known.known(note, place.version):
		out.append(_problem(place, "newer", "", "Elle est dans une version du jeu plus récente (%s), et sa fiche ne dit plus comment ses fichiers sont rangés." % place.version, "Elle n'est pas touchée. " + UPDATE_DESK))
		return false
	# Sa version est écrite, là où le launcher la lit aussi : on sait alors où est la place de chaque chose (_look_updates, _look_stray_settings).
	place.sure = found.state != BAD and place.version == str(note.get("version", ""))
	# Absente, avec son .tmp : le launcher la reprend lui-même.
	if found.state == BAD or (found.state == GONE and beside.is_empty()):
		note.rangement = maxi(Instances.LAYOUT, _number(note.get("rangement")))
		# Plus rien ne la dit, et il y a des mondes : pas inventée, le launcher les copie alors avant de les ouvrir (Instances.unsure).
		var unknown: bool = place.guessed and Instances._has_folders(place.path)
		if unknown:
			note.erase("version")
		else:
			note.version = place.version
		# « Mon jeu » se reconnaît à cette marque : sans elle, le jeu en ferait une deuxième.
		if place.path == _mine(_choice()):
			note[Instances.MINE_KEY] = true
			# Comme le launcher (Instances._remark) : ce que le joueur avait répondu sur ses anciens mondes n'est pas redemandé.
			if Instances._has_folders(place.path):
				note.merge({Instances.OLD_WORLDS_KEY: "choisis"})
		out.append(_problem(place, "note", "", "Le launcher ne la reconnaît plus." if found.state == GONE else "Sa fiche est abîmée.",
			"Elle revient, dans la version du jeu %s." % place.version if not unknown else "Elle revient. Sa version du jeu n'est plus connue : ses mondes seront copiés avant de s'ouvrir.", FIRST, [_text_step(path, note)]))
	return true

# La note du launcher à côté des instances : la dernière ouverte, et « Mon jeu ».
static func _choice() -> Dictionary:
	return _peek(Instances.root.path_join(Instances.CHOICE)).get("data", {})

static func _mine(choice: Dictionary) -> String:
	return Instances.root.path_join(str(choice.get("mon_jeu", "")))

static func _number(value: Variant) -> int:
	return int(value) if value is float or value is int else 0

static func _name_of(place: Dictionary) -> String:
	var name: String = place.path.get_file()
	return name.trim_suffix(" - " + place.version) if name.length() > (" - " + place.version).length() else name

# La version perdue d'une instance : la plus récente qu'on y voie encore. Une version plus récente lit toujours les mondes d'une ancienne, jamais l'inverse. Mais
# préparée pour une version d'avant les vrais dossiers (« pret »), elle y est revenue exprès : elle y reste.
static func _guess(place: Dictionary) -> String:
	var back: bool = _peek(place.data.path_join(Folders.PLAN)).get("data", {}).has("pret")
	var fits := func(version: String) -> bool: return Launcher.valid_version(version) and not (back and Folders.knows(version))
	var played: Array = _peek(place.data.path_join("launcher").path_join(PLAYED), _is_array).get("data", []).map(func(version: Variant) -> String: return str(version))
	if back and played.any(fits):
		return played.filter(fits)[-1]
	var seen := played.slice(-1)
	var named := RegEx.create_from_string(" - (\\d+(?:\\.\\d+){2,5})$").search(place.path.get_file())
	if named != null:
		seen.append(named.get_string(1))
	_find_worlds(place)
	for world: Dictionary in place.worlds:
		seen.append(_catalog.WorldMetadata.world_version(_peek(world.folder.path_join(STATS)).get("data", {})))
	# « Mon jeu » suit la version la plus récente ouverte ici (Instances.version_of).
	if place.path == _mine(_choice()):
		seen.append(str(_choice().get("vue", "")))
	seen = seen.filter(fits)
	if seen.is_empty():
		for name: String in Instances.ALL_VERSIONS:
			seen.append_array(_folders_in(place.path.path_join(name)).filter(fits))
	seen.sort_custom(func(a: String, b: String) -> bool: return Launcher.older(a, b))
	place.guessed = seen.is_empty()
	# Des mondes dans de vrais dossiers : au moins celle-là.
	if (seen.is_empty() or Launcher.older(seen[-1], Folders.SINCE)) and fits.call(Folders.SINCE) and (_has_note(Folders.worlds_root(place.data)) or \
			place.folders.any(func(each: Dictionary) -> bool: return _has_note(each.folder)) or place.worlds.any(func(world: Dictionary) -> bool: return world.path.contains("/"))):
		seen = [Folders.SINCE]
	return seen[-1] if not seen.is_empty() else (LAST_LISTS if back else Launcher.current_version())

static func _has_note(folder: String) -> bool:
	return _has(folder.path_join(Folders.NOTE))

# --- Qui l'utilise en ce moment ? (sans rien toucher : Files.held efface les notes des programmes fermés) ---

static func _in_use(place: Dictionary) -> bool:
	if _programs_in(place.data).any(_lives):
		return true
	if not place.main:
		return false
	# Une ancienne version du jeu ne laisse aucune note dans le dossier OrbMeka : un autre OrbMeka ouvert, qui n'est dans aucune instance, y est peut-être.
	var known := [OS.get_process_id()]
	for other: Dictionary in _places([]):
		known.append_array(_programs_in(other.data).filter(_lives).map(func(program: Dictionary) -> int: return program.id))
	var open := _open_programs()
	return open.keys().any(func(id: int) -> bool: return open[id].contains("orbmeka") and not Launcher.is_desk(open[id]) and not id in known)

# Les programmes qui disent y être : [{"id": leur numéro, "since": quand ils l'ont écrit}].
static func _programs_in(data: String) -> Array:
	var result := []
	var folder := data.path_join("launcher")
	for name: String in Folders.names_in(folder, true):
		for kind: String in [Folders.OPEN_FILE, Folders.TURN_FILE]:
			if Files.is_sign(name, kind):
				result.append({"id": int(name.trim_prefix(kind + "-").trim_suffix(".txt")), "since": FileAccess.get_modified_time(folder.path_join(name))})
	for name: String in NOTES:
		var id := _number(_peek(folder.path_join(name)).get("data", {}).get("programme"))
		if id > 0:
			result.append({"id": id, "since": FileAccess.get_modified_time(folder.path_join(name))})
	return result

# Planté, un programme laisse sa note, et Windows redonne son numéro à un autre (#470) : celui qui a démarré après l'avoir écrite n'est pas lui.
static func _lives(program: Dictionary) -> bool:
	if program.id == OS.get_process_id():
		return false
	var name: String = _open_programs().get(program.id, "")
	# OrbMeka Bureau (0.1.3.9) n'est pas le jeu : il ne joue nulle part.
	return (name.contains("orbmeka") or name.contains("godot")) and not Launcher.is_desk(name) and _start_of(program.id) <= program.since + 2.0

# 0 : Windows ne le dit pas ; dans le doute, c'est lui.
static func _start_of(id: int) -> float:
	if not _starts.has(id):
		_starts[id] = 0.0
		if started.is_valid():
			_starts[id] = float(started.call(id))
		elif not running.is_valid() and OS.has_feature("windows"):
			var output := []
			OS.execute("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", "([DateTimeOffset](Get-Process -Id %d).StartTime).ToUnixTimeSeconds()" % id], output)
			_starts[id] = "".join(output).strip_edges().to_float()
	return _starts[id]

static func _open_programs() -> Dictionary:
	if _programs == null:
		_programs = running.call() if running.is_valid() else {}
		if not running.is_valid() and OS.has_feature("windows"):
			var output := []
			OS.execute("tasklist", ["/FO", "CSV", "/NH"], output)
			for line in "".join(output).split("\n"):
				var parts := line.strip_edges().trim_prefix("\"").split("\",\"")
				if parts.size() > 1:
					_programs[int(parts[1])] = parts[0].to_lower()
	return _programs

static func _say_held(place: Dictionary, out: Array) -> void:
	if not out.any(func(each: Dictionary) -> bool: return each.path == place.path and each.id.ends_with("|held|")):
		out.append(_problem(place, "held", "", "Un autre programme tient des fichiers.", "Ferme-le, puis regarde encore."))

# --- Lire sans rien changer ---

# {"state", "data": ce qui se lit, "text", "cut": _judge}. check : ce qu'il faut y trouver ; sans lui, un objet JSON.
static func _peek(path: String, check := Callable()) -> Dictionary:
	if not FileAccess.file_exists(path):
		# Son .tmp vient d'être écrit : un autre programme est en train de le mettre à sa place.
		return {"state": HELD if [".tmp", DRAFT].any(func(end: String) -> bool: return FileAccess.file_exists(path + end) and _fresh(path + end)) else GONE}
	if _bare_name(path).ends_with(".bin"):
		return _peek_packed(path)
	var file := Files.open_read(path)
	if file == null:
		return {"state": HELD}
	var bytes := file.get_buffer(file.get_length())
	file.close()
	var result := {"state": BAD, "text": _text(bytes), "cut": _is_empty(bytes)}
	var parser := JSON.new()
	if result.text.strip_edges().is_empty():
		return result
	if parser.parse(result.text) != OK:
		result.cut = result.text.strip_edges().left(1) in ["{", "["]
	elif check.call(parser.data) if check.is_valid() else parser.data is Dictionary:
		result.data = parser.data
		result.state = WELL
	return result

# "cut" (d'un fichier BAD) : c'est sûr, il est coupé, vide ou plein de zéros. Sinon, il est peut-être seulement écrit autrement : d'une version du jeu plus récente que ce
# bureau (ahead), il ne compte pas comme abîmé.
static func _judge(found: Dictionary, ahead: bool) -> Dictionary:
	if ahead and _is_other(found):
		found.state = NEW
	return found

# Entier, mais écrit autrement que ce que ce bureau connaît.
static func _is_other(found: Dictionary) -> bool:
	return found.state == BAD and not found.cut

static func _is_empty(bytes: PackedByteArray) -> bool:
	return bytes.count(0) == bytes.size()

# Une date dans le futur (horloge mal réglée) ne compte pas : le fichier resterait « en train de s'écrire » pour toujours.
static func _fresh(path: String) -> bool:
	return absf(Time.get_unix_time_from_system() - FileAccess.get_modified_time(path)) <= young

# Les zones et les animaux : compressés, la même marque au début et à la fin (un fichier plein de zéros tromperait safe_files.gd : ends_well).
static func _peek_packed(path: String) -> Dictionary:
	var file := Files.open_read(path)
	if file == null:
		return {"state": HELD}
	var mark := MARK.to_ascii_buffer()
	var marked := file.get_buffer(4) == mark
	var whole := marked and file.get_length() >= 12
	if whole:
		file.seek_end(-4)
		whole = file.get_buffer(4) == mark
	file.seek(0)
	# Commencé, jamais fini ; ou rien.
	var cut := not whole and (marked or _is_empty(file.get_buffer(file.get_length())))
	file.close()
	if whole:
		file = Files.open_read(path, true)
		if file == null and not FileAccess.get_open_error() in [ERR_FILE_UNRECOGNIZED, ERR_FILE_CORRUPT]:
			return {"state": HELD}
		whole = file != null and file.get_var() is Dictionary
		if file != null:
			file.close()
	return {"state": WELL if whole else BAD, "cut": cut}

static func _is_array(data: Variant) -> bool:
	return data is Array

static func _is_base(data: Variant) -> bool:
	return data is Dictionary and data.get("id") is String and data.get("nom") is String and _is_seed(data.get("graine"))

static func _is_seed(value: Variant) -> bool:
	return (value is float or value is int) and float(value) == floorf(value) and value >= 0 and value <= 4294967295

static func _is_list(data: Variant) -> bool:
	return data is Dictionary and data.get("worlds") is Array and (data.get("version") is float or data.get("version") is int)

# Jusqu'au premier zéro, sans une lettre accentuée coupée au milieu.
static func _text(bytes: PackedByteArray) -> String:
	var zero := bytes.find(0)
	if zero != -1:
		bytes = bytes.slice(0, zero)
	var last := bytes.size() - 1
	var following := 0
	while last >= 0 and following < 3 and (bytes[last] & 0xC0) == 0x80:
		last -= 1
		following += 1
	if last >= 0 and bytes[last] >= 0xC0 and following < (1 if bytes[last] < 0xE0 else (2 if bytes[last] < 0xF0 else 3)):
		bytes = bytes.slice(0, last)
	return bytes.get_string_from_utf8()

# Le même fichier écrit en entier juste à côté, mais jamais mis à sa place (programme tué, courant coupé) : {"path", "data"} ; {} : aucun.
static func _beside(path: String, check := Callable()) -> Dictionary:
	var best := {}
	var newest := 0
	for end: String in [".tmp", DRAFT]:
		if not FileAccess.file_exists(path + end) or _fresh(path + end) or FileAccess.get_modified_time(path + end) < newest:
			continue
		var found := _peek(path + end, check)
		if found.state == WELL:
			best = {"path": path + end, "data": found.get("data", {})}
			newest = FileAccess.get_modified_time(path + end)
	return best

# Ce qui se lit encore d'un JSON coupé ou abîmé : {"data": null si rien, "closed": lu jusqu'au bout}. depth : jusqu'où garder un objet ou une liste à moitié là
# (1 : seulement le fichier lui-même ; 2 : aussi une liste de mondes). Plus bas, une valeur est entière ou absente : une génération à moitié lue ferait un
# autre terrain. Un nombre ne compte que si l'on voit ce qui le suit (« 1234 » de 123456).
static func _salvage(text: String, depth: int) -> Dictionary:
	var cuts := []
	var open := ""
	var quoted := false
	var line := 0
	var at := 0
	while at < text.length():
		var letter := text.unicode_at(at)
		if letter == 10:
			line += 1
		elif quoted:
			if letter == 92:
				at += 1
			elif letter == 34:
				quoted = false
		elif letter == 34:
			quoted = true
		elif letter == 123 or letter == 91:
			open = ("}" if letter == 123 else "]") + open
			if open.length() <= depth:
				cuts.append([at + 1, open, line])
		elif letter == 125 or letter == 93:
			if open.is_empty() or open.unicode_at(0) != letter:
				break
			open = open.substr(1)
			if open.length() <= depth:
				cuts.append([at + 1, open, line])
			if open.is_empty():
				break
		elif letter == 44 and not open.is_empty() and open.length() <= depth:
			cuts.append([at, open, line])
		at += 1
	# Abîmé au milieu, pas seulement coupé : ce qu'il y a avant l'erreur.
	for time in range(40):
		if cuts.is_empty():
			break
		var cut: Array = cuts.pop_back()
		var parser := JSON.new()
		if parser.parse(text.left(cut[0]) + cut[1]) == OK:
			return {"data": parser.data, "closed": cut[1].is_empty()}
		while not cuts.is_empty() and cuts[-1][2] > parser.get_error_line():
			cuts.pop_back()
	return {"data": null, "closed": false}

static func _salvaged(found: Dictionary, depth: int) -> Dictionary:
	var data: Variant = _salvage(found.get("text", ""), depth).data
	return data if data is Dictionary else {}

# --- Ses mondes ---

# Les dossiers d'un dossier, par nom, sans les liens ni les noms de passage (« . »). hidden : seulement ceux que leur nom cache, sauf les brouillons du jeu.
static func _folders_in(folder: String, hidden := false) -> Array:
	var dir := DirAccess.open(folder) if DirAccess.dir_exists_absolute(folder) else null
	if dir == null:
		return []
	dir.include_hidden = true
	var names := Array(dir.get_directories()).filter(func(name: String) -> bool: return name.begins_with(".") == hidden and not dir.is_link(name) and not (hidden and _is_draft(name)))
	names.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	return names

# "worlds" : [{"folder", "name", "path": son adresse dans le dossier des mondes, "list": sa liste (worlds.json…), "" dans de vrais dossiers, "real": monde.json y
# dit tout, "bare": il ne reste que ses copies, "deep", "mixed": mêlé au terrain d'un autre, "cut": sa reprise va se finir, "base": monde.json, une fois réparé,
# "own": _know, "ahead", "version": _know, "line", "id", "rival": _know_line}] ; "folders" : les simples dossiers de mondes/.
static func _find_worlds(place: Dictionary) -> void:
	place.worlds = []
	place.folders = []
	var root := Folders.worlds_root(place.data)
	place.real = not place.main and Folders.knows(place.version)
	place.once = not place.main and _has(root.path_join(Folders.NOTE))
	if place.real or place.once:
		_walk(place, root, "")
	for file: String in Instances.LISTS:
		if file == Folders.LIST and (place.real or place.once):
			continue
		var from: String = place.data.path_join(Instances.LISTS[file])
		for name: String in _folders_in(from):
			if _is_world(from.path_join(name)) or _is_left(from.path_join(name)):
				_add_world(place, from.path_join(name), name, file)

static func _add_world(place: Dictionary, folder: String, path: String, list: String, mixed := false) -> void:
	place.worlds.append({"folder": folder, "name": path.get_file(), "path": path, "list": list, "real": list.is_empty(), "bare": not _is_world(folder), "deep": Folders.too_deep(folder), "mixed": mixed, "cut": false,
		"base": {}, "own": "", "id": "", "line": {}, "rival": "", "guessed": false, "ahead": place.ahead, "unsure": false, "version": ""})

# Pour reconnaître le même monde d'un regard à l'autre.
static func _about(world: Dictionary) -> String:
	return world.path if world.list.is_empty() else world.list + "/" + world.name

static func _is_world(folder: String) -> bool:
	return _has(folder.path_join(Folders.BASE)) or Folders._looks_like_world(folder)

# Dans une liste, le dossier d'un monde qui n'a plus aucun de ses fichiers : vide, ou seulement ses copies de sécurité.
static func _is_left(folder: String) -> bool:
	return DirAccess.dir_exists_absolute(folder.path_join(Folders.COPIES_INSIDE)) or (Folders.names_in(folder) + Folders.names_in(folder, true)).is_empty()

# Comme Folders._scan, qui, lui, remet les .tmp à leur place.
static func _walk(place: Dictionary, root: String, path: String, within := false, parts := false) -> void:
	var here := root.path_join(path) if not path.is_empty() else root
	for name: String in _folders_in(here):
		var folder := here.path_join(name)
		var inner := path.path_join(name) if not path.is_empty() else name
		if within and here.get_file().to_lower() == Folders.COPIES_INSIDE and Folders.is_copy(folder):
			continue
		if parts and _is_part(folder):
			continue
		# Un monde supprimé, dont les copies restent.
		if not within and not path.is_empty() and name.to_lower() == Folders.COPIES_INSIDE and Folders._are_copies(folder):
			continue
		# Une partie de ce monde qui n'existe pas encore ici (un deuxième terrain, par exemple).
		if within and place.ahead and not _has(folder.path_join(Folders.BASE)):
			continue
		if _is_world(folder) or (not place.real and path.is_empty() and _is_left(folder)):
			# Dans une version d'avant, un monde posé directement dans mondes/ est dans sa liste ; les autres, elle ne les voit pas.
			_add_world(place, folder, inner, Folders.LIST if not place.real and path.is_empty() else "", parts and Folders.mixed(folder))
			_walk(place, root, inner, true, true)
			continue
		if not within:
			place.folders.append({"path": inner, "folder": folder})
		if not Folders.too_deep(folder, Folders.DEEPEST):
			_walk(place, root, inner, within)

# « zones », « eau » ou « copies », juste sous un monde.
static func _is_part(folder: String) -> bool:
	var name := folder.get_file().to_lower()
	if not name in Folders.PARTS or _has(folder.path_join(Folders.BASE)):
		return false
	return name != Folders.COPIES_INSIDE or Folders.names_in(folder).is_empty() or Folders._are_copies(folder)

# --- Un endroit ---

static func _look_at(place: Dictionary, out: Array, step: Callable) -> void:
	step.call(place.name)
	if place.skip:
		return
	_look_hidden(place, out)
	_read_homes(place)
	var noted := {}
	for name: String in NOTES:
		var lines: Variant = _peek(place.data.path_join("launcher").path_join(name)).get("data", {}).get("lignes")
		if lines is Dictionary:
			noted.merge(lines)
	# Les mondes tels qu'ils étaient avant de jouer dans une autre version ; [] : aucune partie n'attend d'être relue. Elle ne dit pas dans quel dossier ils étaient :
	# seul leur numéro compte.
	place.noted = noted.values().filter(func(line: Variant) -> bool: return line is Dictionary)
	for file: String in Instances.LISTS:
		place.lines[file] = _read_list(place, file)
	for world: Dictionary in place.worlds:
		_know(place, world)
	for world: Dictionary in place.worlds:
		_know_line(place, world)
	if not place.main:
		_look_astray(place, out)
	var cut := _look_restores(place, out)
	for world: Dictionary in place.worlds:
		if stopping:
			return
		step.call(world.name)
		world.cut = cut.has(world.folder)
		if world.cut:
			continue
		if world.bare:
			_look_empty(place, world, out)
			continue
		if world.deep:
			out.append(_problem(place, "deep", _about(world), "Le monde « %s » est rangé trop profond." % world.name,
				"Ouvre cette instance une fois, puis regarde encore." if place.data == place.path else "Raccourcis le nom d'un dossier : Windows ne voit plus tous ses fichiers."))
			continue
		if world.mixed:
			out.append(_problem(place, "mixed", _about(world), "Un monde est mêlé au terrain du monde « %s »." % world.path.get_base_dir().get_file(), "Rien n'est touché : les séparer prendrait des fichiers à l'un des deux."))
			continue
		world.base = _look_base(place, world, out)
		_look_files(place, world, out)
	if place.real or place.once:
		_look_notes(place, out)
	if place.real:
		_look_lost(place, cut, out)
	else:
		_look_lists(place, out)
		_look_sub_folders(place, out)
	_look_settings(place, out)
	_look_launcher(place, out)
	_look_plan(place, out)
	_look_updates(place, out)

# Dans de vrais dossiers, la liste ne nomme que les mondes posés directement dans mondes/ ; plus bas, seules ses copies disent qu'un dossier vide était un monde
# (supprimé dans le jeu, il n'aurait plus de dossier). cut : ceux qui reviennent d'une reprise arrêtée.
static func _look_lost(place: Dictionary, cut: Dictionary, out: Array) -> void:
	var root := Folders.worlds_root(place.data)
	var ids: Array = place.worlds.map(func(world: Dictionary) -> String: return world.own)
	var folders: Array = (place.worlds.map(func(world: Dictionary) -> String: return world.folder) + cut.keys()).map(func(folder: String) -> String: return folder.to_lower())
	var lost: Array = [] if place.lines[Folders.LIST].newer else place.lines[Folders.LIST].lines.filter(func(line: Variant) -> bool:
		return line is Dictionary and line.get("folder") is String and not str(line.get("id", "")) in ids and not root.path_join(line.folder).to_lower() in folders)
	# Mal placés, ils vont revenir (_look_astray).
	ids += place.back.keys()
	for home: Dictionary in place.homes.values():
		var folder := root.path_join(home.place)
		var emptied: bool = home.place.contains("/") and DirAccess.dir_exists_absolute(folder) and _is_left(folder)
		if home.id.is_empty() or home.id in ids or folder.to_lower() in folders or not (emptied or lost.any(func(line: Dictionary) -> bool: return line.get("id") == home.id)):
			continue
		var copy := _good_copy(_copies_in([home.root], home.id), Folders.BASE, _is_base)
		if not copy.is_empty():
			lost = lost.filter(func(line: Dictionary) -> bool: return line.get("id") != home.id)
			ids.append(home.id)
			# Le jeu le montre parmi les mondes supprimés (Copies.removed_from).
			out.append(_problem(place, "empty", home.root.get_file(), "Le monde « %s » n'a plus aucun de ses fichiers." % str(_peek(copy.path_join(Folders.BASE)).get("data", {}).get("nom", home.root.get_file())),
				"Sa copie %s est là : reprends-la dans Mes mondes, avec les mondes supprimés." % _date_of(copy)))
	_say_lost(place, lost, out)

static func _say_lost(place: Dictionary, lines: Array, out: Array) -> void:
	lines = lines.filter(func(line: Dictionary) -> bool: return not place.back.has(str(line.get("id", ""))))
	if not lines.is_empty():
		var names: Array = lines.map(func(line: Dictionary) -> String: return str(line.get("name", "?")))
		out.append(_problem(place, "lost", "", ("Le dossier du monde %s n'est plus là, ou il est vide." if names.size() == 1 else "Les dossiers des mondes %s ne sont plus là, ou ils sont vides.") % _names(names),
			"S'il a été déplacé, remets-le à sa place." if names.size() == 1 else "S'ils ont été déplacés, remets-les à leur place."))

# --- Les copies de sécurité ---

# Où sont les copies de chaque monde, dans de vrais dossiers : {leur dossier: {"root": lui, "id", "place": adresse du monde ("" : plus rien ne la dit, ou elle sort
# de mondes/)}}. Les deux noms de copie-des-mondes/ : une ancienne version a pu refaire le sien à côté (#470).
static func _read_homes(place: Dictionary) -> void:
	place.homes = {}
	for home: String in _copies_roots(place).reduce(func(all: Array, root: String) -> Array: return all + _folders_in(root).map(func(name: String) -> String: return root.path_join(name)), []):
		var path := home.path_join(Folders.COPIES_NOTE)
		var note: Dictionary = _peek(path).get("data", _beside(path).get("data", {}))
		if not note.get("id") is String:
			note = {}
			for copy: String in _folders_in(home):
				note.id = _id_of(home.path_join(copy))
				if not note.id.is_empty():
					break
		var noted := str(note.get("dossier", ""))
		place.homes[home] = {"root": home, "id": str(note.get("id", "")), "place": noted if Folders._is_place(noted) else ""}

# Celui de cette version d'abord ; jamais derrière un raccourci de Windows.
static func _copies_roots(place: Dictionary) -> Array:
	var name := Folders.copies_name(place.version)
	return [name, Folders.OLD_COPIES if name == Folders.COPIES else Folders.COPIES].map(func(each: String) -> String: return place.data.path_join(each)).filter(func(root: String) -> bool:
		return DirAccess.dir_exists_absolute(root) and not _is_link(root))

# De quel monde est cette copie ; "" : elle ne le dit pas.
static func _id_of(copy: String) -> String:
	var line: Variant = _peek(copy.path_join(Folders.COPY_NOTE)).get("data", {}).get("monde")
	return str(line.id) if line is Dictionary and line.get("id") is String else str(_peek(copy.path_join(Folders.BASE)).get("data", {}).get("id", ""))

# Les copies d'un monde, la plus récente d'abord. Chacune dit elle-même qu'elle est à lui : à la même adresse, un monde supprimé du même nom a pu laisser les
# siennes. Copié dans l'explorateur, le même numéro est à deux mondes : celles d'à côté sont à celui dont la note donne l'adresse.
static func _copies_of(place: Dictionary, world: Dictionary) -> Array:
	if world.unsure:
		return []
	var roots := [world.folder.path_join(Folders.COPIES_INSIDE)]
	var alone: bool = place.worlds.filter(func(other: Dictionary) -> bool: return other.id == world.id).size() < 2
	for home: Dictionary in place.homes.values():
		if home.id == world.id and (alone or home.place.to_lower() == world.path.to_lower()):
			roots.append(home.root)
	var copies := _copies_in(roots, world.id)
	# Un seul fichier d'une copie faite dans une autre version du jeu mélangerait deux façons de l'écrire. Entière, le jeu sait la reprendre.
	return copies if not world.ahead else copies.filter(func(copy: String) -> bool: return not world.version.is_empty() and _version_in(copy) == world.version)

# La version du jeu la plus récente qui a ouvert ce monde, ou ce monde quand cette copie a été faite ; "" : ça ne se lit plus.
static func _version_in(folder: String) -> String:
	var path := folder.path_join(STATS)
	return _version_of(path, _peek(path))

static func _version_of(path: String, found: Dictionary) -> String:
	return _catalog.WorldMetadata.world_version(found.data if found.state == WELL else _beside(path).get("data", _salvaged(found, 1)))

static func _copies_in(roots: Array, id: String) -> Array:
	var result := []
	for root: String in roots if not id.is_empty() else []:
		for name: String in _folders_in(root):
			if Folders.is_copy(root.path_join(name)) and _id_of(root.path_join(name)) == id:
				result.append(root.path_join(name))
	result.sort_custom(func(a: String, b: String) -> bool: return a.get_file().naturalnocasecmp_to(b.get_file()) > 0)
	return result

# La plus récente de ses copies où ce fichier se lit ; "" : aucune.
static func _good_copy(copies: Array, name: String, check := Callable()) -> String:
	for copy: String in copies:
		if _peek(copy.path_join(name), check).state == WELL:
			return copy
	return ""

# Ce qui a été écrit à côté est-il au moins aussi récent que cette copie ? Un reste d'il y a longtemps ferait revenir le monde en arrière.
static func _is_latest(beside: Dictionary, copy: String, name: String) -> bool:
	return not beside.is_empty() and (copy.is_empty() or FileAccess.get_modified_time(beside.path) >= FileAccess.get_modified_time(copy.path_join(name)))

# « du 26/12 à 14h30 », d'après le nom de la copie.
static func _date_of(copy: String) -> String:
	var name := copy.get_file()
	return "du %s/%s à %s" % [name.substr(8, 2), name.substr(5, 2), name.substr(11, 5)] if name.length() > 16 and name[4] == "-" and name[13] == "h" else "de sécurité"

# Une reprise arrêtée en route : le jeu la finit en ouvrant le monde, mais ce programme n'ouvre plus le dossier OrbMeka. Rien d'autre n'est regardé avant dans
# ce monde : il n'a peut-être plus aucun de ses fichiers.
static func _look_restores(place: Dictionary, out: Array) -> Dictionary:
	var result := {}
	var roots := {}
	for world: Dictionary in place.worlds:
		roots[world.folder.path_join(Folders.COPIES_INSIDE)] = world.folder
	for home: Dictionary in place.homes.values() if place.real or place.once else []:
		roots[home.root] = null
	for root: String in roots:
		var stopped := 0
		for name: String in CUT.slice(0, 2):
			if DirAccess.dir_exists_absolute(root.path_join(name)):
				stopped = maxi(stopped, FileAccess.get_modified_time(root.path_join(name)))
		if stopped == 0:
			continue
		var folder: String = roots[root] if roots[root] != null else _folder_of(place, place.homes[root], stopped)
		var about := root.trim_prefix(place.data + "/")
		var words := "La reprise d'une copie du monde « %s » s'est arrêtée en route." % (root if folder.is_empty() else folder).get_file()
		if folder.is_empty():
			out.append(_problem(place, "restore", about, words, "Rien n'est touché : on ne sait plus où il était. " +
				("Reprends plutôt une de ses copies dans Mes mondes." if place.real else "Ce qui lui manque est dans « %s »." % about)))
		elif _played_since(folder, stopped):
			out.append(_problem(place, "restore", about, words, "Rien n'est touché : il a été joué depuis. Ce qui restait à reprendre est dans « %s »." % about))
		else:
			result[folder] = true
			if place.ahead or Known.later(_version_in(folder)) or Known.later(_version_in(_waiting(root))):
				out.append(_problem(place, "restore", about, words, LATER + " Ouvre-le dans le jeu : il la finira."))
				continue
			out.append(_problem(place, "restore", about, words, "Elle est finie." if DirAccess.dir_exists_absolute(root.path_join(CUT[0])) else "Le monde revient comme avant.", RESTORE, [{"do": "recover", "folder": folder, "root": root}]))
	return result

# Le dossier du monde de ces copies, comme le jeu (Copies._where) ; "" : pas sûr. Mises ailleurs, les deux moitiés du monde resteraient séparées.
static func _folder_of(place: Dictionary, home: Dictionary, stopped: int) -> String:
	if home.id.is_empty():
		return ""
	var told := _told_place(place, home)
	# Sa fiche est encore chez lui. Un double fait dans l'explorateur dit le même numéro, mais il a déjà tout.
	var his: Array = place.worlds.filter(func(world: Dictionary) -> bool: return world.own == home.id).map(func(world: Dictionary) -> String: return world.folder)
	var halves := his.filter(_lacks.bind(home.root))
	if halves.is_empty():
		halves = his.filter(_played_since.bind(stopped))
	if not halves.is_empty():
		return halves[0] if halves.size() == 1 else (told if told in halves else "")
	# Sa fiche attend avec ses copies : à son adresse, un dossier vide, ou qui ne dit plus qui il est.
	var nameless: Array = place.worlds.filter(func(world: Dictionary) -> bool: return world.own.is_empty() and not world.bare).map(func(world: Dictionary) -> String: return world.folder)
	if told in nameless or (DirAccess.dir_exists_absolute(told) and _is_left(told)):
		return told if _lacks(told, home.root) or _played_since(told, stopped) else ""
	var base: Dictionary = _peek(_waiting(home.root).path_join(Folders.BASE), _is_base).get("data", {})
	if base.get("id") != home.id:
		return ""
	# Un monde supprimé qui revenait : son dossier n'est pas encore fait, il n'y avait rien à mettre de côté. Sinon, le joueur l'a déplacé ou effacé. Un dossier où il
	# n'y a que de l'eau ne ressemble pas à un monde, mais c'est peut-être déjà le sien, renommé.
	var parts: bool = DirAccess.dir_exists_absolute(home.root.path_join(CUT[1])) or place.folders.any(func(each: Dictionary) -> bool: return DirAccess.dir_exists_absolute(each.folder.path_join("eau")))
	if nameless.is_empty() and not parts and not told.is_empty() and not DirAccess.dir_exists_absolute(told):
		return told
	# Rangé ailleurs dans l'explorateur, ou la note de ses copies est perdue : la fiche qui attend dit le nom de son dossier. Un seul de ce nom, où il manque
	# justement tout ce qui attend : c'est le sien. Un dossier vide de ce nom l'est peut-être aussi.
	var wanted := str(base.get(_catalog.Store.PLACE, ""))
	var found := nameless.filter(func(folder: String) -> bool: return folder.get_file() == wanted and _lacks(folder, home.root))
	return found[0] if found.size() == 1 and not place.folders.any(func(each: Dictionary) -> bool: return each.folder.get_file() == wanted and _is_left(each.folder)) else ""

# Son adresse, d'après la note de ses copies ; sinon sa ligne : revenue à une version d'avant les vrais dossiers, l'instance a encore l'ancienne dans la note.
static func _told_place(place: Dictionary, home: Dictionary) -> String:
	if place.real:
		return "" if home.place.is_empty() else Folders.worlds_root(place.data).path_join(home.place)
	var found := []
	for file: String in place.lines:
		for line: Variant in place.lines[file].lines:
			if line is Dictionary and line.get("id") == home.id and _catalog.Store.valid_folder_name(str(line.get("folder", ""))):
				found.append(place.data.path_join(Instances.LISTS[file]).path_join(line.folder))
	return found[0] if found.size() == 1 else ""

# Ce qui attend encore de revenir dans le monde.
static func _waiting(root: String) -> String:
	return root.path_join(CUT[0] if DirAccess.dir_exists_absolute(root.path_join(CUT[0])) else CUT[1])

# Rien de ce qui attend n'est dans ce dossier : c'est l'autre moitié. Le jeu déplace chaque fichier d'un coup, jamais de double.
static func _lacks(folder: String, root: String) -> bool:
	var names := Folders.names_in(_waiting(root)) + Folders.names_in(_waiting(root), true)
	return not (Folders.names_in(folder) + Folders.names_in(folder, true)).any(func(name: String) -> bool: return name in names)

# Joué par une version qui ne connaît pas ces dossiers (avant la 0.1.3.2) : finir la reprise effacerait ce qui a été fait depuis.
static func _played_since(folder: String, stopped: int) -> bool:
	var files := {}
	for name: String in Folders.names_in(folder) + Folders.names_in(folder, true):
		if name != Folders.COPIES_INSIDE:
			_files_under(folder.path_join(name), files)
	return files.keys().any(func(file: String) -> bool: return FileAccess.get_modified_time(file) > stopped + 60)

# Toujours dans sa liste, mais il ne reste que ses copies : le jeu le recommencerait vide, puis les copies de ce monde vide chasseraient les bonnes. Sans sa
# ligne, tout va bien : il a été supprimé, et ses copies gardées. Ses fichiers sont dans un autre dossier : sa ligne les y suit (_find_folders).
static func _look_empty(place: Dictionary, world: Dictionary, out: Array) -> void:
	var line := _line_of(place, world)
	if line.is_empty() or _is_elsewhere(place, line) or place.back.has(str(line.get("id", ""))):
		return
	var words := "Le monde « %s » n'a plus aucun de ses fichiers." % world.name
	for name: String in Folders.names_in(world.folder):
		var inner := {}
		if name.to_lower() != Folders.COPIES_INSIDE and (not _files_under(world.folder.path_join(name), inner) or not inner.is_empty()):
			out.append(_problem(place, "empty", _about(world), words, "Ils sont peut-être dans son dossier « %s » : remets-les à leur place." % name))
			return
	# Son numéro est aussi dans un double fait dans l'explorateur : ses copies à lui, dans son dossier, disent encore qui il est.
	var copies := _copies_of(place, world) if not world.id.is_empty() else _copies_in([world.folder.path_join(Folders.COPIES_INSIDE)], str(line.get("id", "")))
	for copy: String in copies:
		var base: Dictionary = _peek(copy.path_join(Folders.BASE), _is_base).get("data", {})
		if not base.is_empty() and _catalog.Store.same_json(base.graine, line.get("seed", base.graine)):
			out.append(_problem(place, "empty", _about(world), words, "Il revient de sa copie %s." % _date_of(copy), RESTORE,
				[{"do": "back", "folder": world.folder, "copy": copy, "item": {"id": str(line.get("id", base.id)), "name": str(line.get("name", base.nom))}}]))
			return
	out.append(_problem(place, "empty", _about(world), words, "Aucune copie de sécurité ne se lit : s'ils ont été déplacés, remets-les à leur place."))

# Un autre dossier d'ici dit être le monde de cette ligne, et n'a pas sa ligne à lui.
static func _is_elsewhere(place: Dictionary, line: Dictionary) -> bool:
	return place.worlds.any(func(world: Dictionary) -> bool: return not world.own.is_empty() and world.own == line.get("id") and world.line.get("id", world.own) == world.own)

# --- monde.json ---

# "own" : le numéro que dit encore le dossier de ce monde ; "ahead" : lui, ou son instance, est à une version du jeu plus récente que ce bureau ; "unsure" : il l'est
# peut-être, ses statistiques sont là mais ne le disent plus. Rien n'y est alors touché (_look_files le dit).
static func _know(place: Dictionary, world: Dictionary) -> void:
	var path: String = world.folder.path_join(Folders.BASE)
	var stats: String = world.folder.path_join(STATS)
	var read := _peek(stats)
	world.version = _version_of(stats, read)
	world.found = _peek(path, _is_base)
	if read.state == HELD or (read.state == BAD and _beside(stats).is_empty()):
		if place.ahead:
			# Coupées, elles ne disent que ce qu'elles gardent : seule une copie faite dans la version de l'instance est sûrement de la même que lui.
			if world.version.is_empty() or Launcher.older(world.version, place.version):
				world.version = place.version
		elif not place.main and not Known.later(world.version):
			world.unsure = read.state == HELD or not read.cut or _is_other(world.found) or _names_of(world.folder).any(func(name: String) -> bool: return _is_other(_peek(world.folder.path_join(name))))
	world.ahead = place.ahead or world.unsure or Known.later(world.version)
	world.found = _judge(world.found, world.ahead)
	world.beside = {} if world.found.state in FINE else _beside(path, _is_base)
	world.read = world.found.data if world.found.state == WELL else _salvaged(world.found, 1)
	for said: Dictionary in [world.read, world.beside.get("data", {})]:
		if world.own.is_empty() and said.get("id") is String:
			world.own = said.id

# "line" : sa ligne ; "id" : son numéro d'après elle ou son dossier, "" : on ne sait pas qui il est ; "rival" : le dossier à qui la ligne de ce nom est déjà.
static func _know_line(place: Dictionary, world: Dictionary) -> void:
	world.line = _line_of(place, world)
	if world.own.is_empty() and not world.line.is_empty():
		world.rival = _owner(place, world, world.line)
		if not world.rival.is_empty():
			world.line = {}
	if world.line.is_empty() and world.own.is_empty():
		world.line = _lost_line(place, world)
	world.id = world.own if not world.own.is_empty() else str(world.line.get("id", ""))

# Un autre dossier d'ici dit déjà le numéro de cette ligne : renommé dans l'explorateur, c'est lui, et ce monde-ci a peut-être pris sa place. Une graine fausse est
# pire qu'un monde bloqué. Son nom, ou "". Pas son double vide, qu'une ancienne version a recommencé sous le même nom dans une autre liste.
static func _owner(place: Dictionary, world: Dictionary, line: Dictionary) -> String:
	var id := str(line.get("id", ""))
	for other: Dictionary in place.worlds if not id.is_empty() else []:
		if other.own == id and other.folder != world.folder and not (other.name.to_lower() == world.name.to_lower() and _only_base(other)):
			return other.name
	return ""

# Son dossier a changé de nom, et sa fiche s'est coupée avant son numéro : sa ligne est la seule de la liste qui n'ait plus de dossier et qui dise le même terrain.
# Ses copies, dans son dossier, ont leur mot à dire ; sans elles ("guessed"), c'est peut-être un autre monde de la même graine. Sans son terrain non plus, rien.
static func _lost_line(place: Dictionary, world: Dictionary) -> Dictionary:
	if world.list.is_empty():
		return {}
	var inside: String = world.folder.path_join(Folders.COPIES_INSIDE)
	var said := _folders_in(inside).map(func(name: String) -> String: return _id_of(inside.path_join(name)))
	if said.is_empty() and not (world.read.has("graine") and world.read.has("generation")):
		return {}
	var found: Array = place.lines[world.list].lines.filter(func(line: Variant) -> bool:
		if not line is Dictionary or not line.get("folder") is String or (not said.is_empty() and not line.get("id") in said) or not _owner(place, world, line).is_empty():
			return false
		var folder: String = world.folder.get_base_dir().path_join(line.folder)
		return not DirAccess.dir_exists_absolute(folder) and not _is_link(folder) and not _merged(world, _base_of(world, line), world.read).is_empty())
	world.guessed = found.size() == 1 and said.is_empty()
	return found[0] if found.size() == 1 else {}

# Ce que dit monde.json, une fois réparé ; {} : on ne le sait plus.
static func _look_base(place: Dictionary, world: Dictionary, out: Array) -> Dictionary:
	var path: String = world.folder.path_join(Folders.BASE)
	var found: Dictionary = world.found
	if found.state == WELL:
		# Dans de vrais dossiers, le jeu le montre alors illisible (world_tree.gd) ; dans une liste, c'est sa ligne qui compte.
		var item: Dictionary = _catalog.Store.item_of(found.data)
		if place.real and not world.ahead and _catalog._entry(item).is_empty() and not _is_future(item):
			out.append(_problem(place, "odd", _about(world), "La fiche du monde « %s » dit quelque chose que le jeu ne connaît pas." % world.name, "Rien n'est touché" +
				(" : s'il ne s'ouvre pas, reprends une de ses copies dans Mes mondes." if not _good_copy(_copies_of(place, world), Folders.BASE, _is_base).is_empty() else ".")))
		return found.data
	if found.state == HELD:
		_say_held(place, out)
		return {}
	if found.state == NEW or world.unsure:
		return {}
	var words := "Le monde « %s » a perdu sa fiche." % world.name if found.state == GONE else "La fiche du monde « %s » est abîmée." % world.name
	var beside: Dictionary = world.beside
	# Dans de vrais dossiers, le jeu la reprend déjà (Folders.read) ; mais jamais le brouillon de Réparer.
	if found.state == GONE and place.real and not beside.is_empty() and not beside.path.ends_with(DRAFT):
		return beside.data
	var copies := _copies_of(place, world)
	if _is_latest(beside, _good_copy(copies, Folders.BASE, _is_base), Folders.BASE):
		out.append(_problem(place, "base", _about(world), words, "Elle revient, telle qu'elle a été enregistrée en dernier.", WORLDS, [_file_step(path, beside.path)]))
		return beside.data
	var read: Dictionary = world.read
	if world.ahead:
		return _look_later_base(place, world, copies, words, out)
	var line: Dictionary = world.line
	# D'où elle peut revenir, dans l'ordre : [ce qui y est, comment le dire].
	var sources := [[_base_of(world, line), "Elle est refaite d'après la liste des mondes." if not world.guessed else "Elle est refaite d'après la seule ligne de la liste qui lui ressemble : vérifie son nom."]]
	for copy: String in copies:
		var noted: Variant = _peek(copy.path_join(Folders.COPY_NOTE)).get("data", {}).get("monde")
		for source: Dictionary in [_base_of(world, noted) if noted is Dictionary else {}, _peek(copy.path_join(Folders.BASE), _is_base).get("data", {})]:
			sources.append([source, "Elle est refaite d'après sa copie %s." % _date_of(copy)])
	sources.append([beside.get("data", {}), "Elle revient de son dernier enregistrement qui se lit encore."])
	if _is_seed(read.get("graine")):
		# Coupée après la graine : seuls son nom et ses choix sont perdus. Jamais passé en Créatif : il est donc en Survie.
		var survival: bool = read.get("creatif_utilise") is bool and not read.creatif_utilise
		sources.append([_catalog.Store.base_data({"id": str(read.get("id", "")), "name": world.name, "seed": int(read.graine), "generation": read.get("generation", {}), "game_mode": "survival" if survival else "creative"}),
			"Son terrain est le même ; son nom et ses réglages sont à vérifier."])
	for source: Array in sources:
		var made := _merged(world, source[0], read)
		if made.is_empty():
			continue
		var taken := _ids_of(place)
		if not _catalog.Store.valid_id(str(made.get("id", ""))) or (not read.has("id") and taken.has(made.id) and line.get("id") != made.id):
			made.id = _free_id(taken)
		out.append(_problem(place, "base", _about(world), words, source[1], WORLDS, [_text_step(path, made)]))
		return made
	words = "Le monde « %s » ne dit plus quel est son terrain." % world.name
	if not world.rival.is_empty():
		out.append(_problem(place, "seed", _about(world), words, "Rien n'est touché : ce que la liste en dit est peut-être à « %s ». Si tu as renommé, déplacé ou copié l'un des deux dans l'explorateur, remets-le comme avant, puis regarde encore." % world.rival))
		return {}
	# Des copies ont son adresse, mais ne sont peut-être pas à lui : le joueur le voit à leurs dates (app_folders.gd : ses copies s'ouvrent même illisible).
	var maybe: bool = place.real and world.id.is_empty() and place.homes.values().any(func(home: Dictionary) -> bool:
		return home.place.to_lower() == world.path.to_lower() and _folders_in(home.root).any(func(name: String) -> bool: return Folders.is_copy(home.root.path_join(name))))
	out.append(_problem(place, "seed", _about(world), words, "Rien n'est perdu, tout est encore dans son dossier. " +
		("Regarde ses copies de sécurité dans Mes mondes : si l'une est bien à lui, reprends-la." if maybe else "Mais sans sa graine, le jeu ne sait plus le refaire.")))
	return {}

# D'une version du jeu plus récente : seulement d'une copie entière de la même version, avec ce qui se lit encore. La liste, ou la graine seule, oublierait ce que cette
# version a ajouté, et le terrain ne serait peut-être plus le même. Son numéro ne change jamais.
static func _look_later_base(place: Dictionary, world: Dictionary, copies: Array, words: String, out: Array) -> Dictionary:
	for copy: String in copies:
		var made := _merged(world, _peek(copy.path_join(Folders.BASE), _is_base).get("data", {}), world.read)
		if not made.is_empty() and made.get("id") == world.id:
			out.append(_problem(place, "base", _about(world), words, "Elle est refaite d'après sa copie %s." % _date_of(copy), WORLDS, [_text_step(world.folder.path_join(Folders.BASE), made)]))
			return made
	out.append(_problem(place, "seed", _about(world), words, LATER + " Si le jeu ne le montre plus, reprends une de ses copies dans Mes mondes."))
	return {}

# La ligne de la liste pour ce dossier ; {} : aucune.
static func _line_of(place: Dictionary, world: Dictionary) -> Dictionary:
	if world.path.contains("/"):
		return {}
	for line: Variant in place.lines[world.list if not world.list.is_empty() else Folders.LIST].lines:
		if line is Dictionary and str(line.get("folder", line.get("id", ""))).to_lower() == world.name.to_lower():
			return line
	return {}

# Une ligne de liste → ce que monde.json en dit.
static func _base_of(world: Dictionary, line: Dictionary) -> Dictionary:
	var entry: Dictionary = _catalog._entry(line)
	if entry.is_empty():
		# D'une version plus récente du jeu : telle quelle.
		var raw := {"format": 1, "terrain": "blocs"}
		for key: String in _catalog.Store.BASE_KEYS:
			if line.has(_catalog.Store.BASE_KEYS[key]):
				raw[key] = line[_catalog.Store.BASE_KEYS[key]]
		return raw
	entry.folder = world.name
	return _catalog.Store.full_base(entry) if world.real else _catalog.Store.base_data(entry)

# source : le monde tel qu'il était ; read : ce qui se lit encore de sa fiche, plus récent. {} : pas le même monde, ou son terrain n'est pas connu.
static func _merged(world: Dictionary, source: Dictionary, read: Dictionary) -> Dictionary:
	var store: GDScript = _catalog.Store
	if not _is_seed(source.get("graine")) or (read.has("graine") and not store.same_json(read.graine, source.graine)):
		return {}
	if world.ahead and read.has("format") and not store.same_json(read.format, source.get("format")):
		return {}
	var id := str(source.get("id", ""))
	if read.get("id") is String and not id.is_empty() and id != read.id:
		return {}
	# La graine et la génération viennent toujours du même endroit.
	if read.has("generation") and not store.same_json(read.generation, source.get("generation", {})):
		return {}
	var made := source.duplicate(true)
	made.merge(read, true)
	made.erase(store.NEXT)
	if not made.get("nom") is String or made.nom.strip_edges().is_empty() or (world.real and not read.has("nom") and store.clean_folder_name(made.nom) != world.name):
		made.nom = world.name
	if world.real:
		made[store.PLACE] = world.name
	return made

# Les identifiants déjà pris ici.
static func _ids_of(place: Dictionary) -> Dictionary:
	var taken := {}
	for file: String in place.lines:
		for line: Variant in place.lines[file].lines:
			if line is Dictionary:
				taken[str(line.get("id", ""))] = true
	for world: Dictionary in place.worlds:
		taken[str((world.base if not world.base.is_empty() else _peek(world.folder.path_join(Folders.BASE)).get("data", {})).get("id", ""))] = true
	return taken

static func _free_id(taken: Dictionary) -> String:
	var id := str(randi())
	while taken.has(id):
		id = str(randi())
	taken[id] = true
	return id

# --- Les autres fichiers d'un monde ---

# Leurs noms, même quand il n'en reste que ce qui a été écrit à côté.
static func _names_of(folder: String) -> Array:
	var names := {}
	for name: String in WORLD_FILES:
		names[name] = true
	for name: String in Folders.names_in(folder.path_join("zones"), true):
		if _bare_name(name).begins_with("zone_") and _bare_name(name).ends_with(".bin"):
			names["zones/" + _bare_name(name)] = true
	return names.keys()

static func _look_files(place: Dictionary, world: Dictionary, out: Array) -> void:
	if world.unsure:
		# Tenues, ou lâchées depuis : à regarder encore.
		if _peek(world.folder.path_join(STATS)).state != BAD:
			_say_held(place, out)
		else:
			out.append(_problem(place, "broken", _about(world), "Les statistiques du monde « %s » ne se lisent plus." % world.name,
				"Rien n'est touché dans ce monde : sans elles, il vient peut-être d'une version du jeu plus récente que cet OrbMeka Bureau. Tu peux reprendre une de ses copies dans Mes mondes."))
		return
	var steps := []
	var back := {}
	var lost := {}
	var missing := {}
	var dates := {}
	var copies: Variant = null
	for name: String in _names_of(world.folder):
		if stopping:
			return
		var path: String = world.folder.path_join(name)
		var found := _judge(_peek(path), world.ahead)
		if found.state == HELD:
			_say_held(place, out)
		if found.state in FINE:
			continue
		var part: String = WORLD_FILES.get(name, "le terrain")
		var beside := _beside(path)
		var nothing: bool = found.state == GONE and beside.is_empty()
		if nothing and not name in NEVER_ERASED:
			continue
		# Un .tmp resté seul : le jeu lui rend son nom en ouvrant le monde. Jamais celui de Réparer.
		if world.ahead and found.state == GONE and not nothing and not beside.path.ends_with(DRAFT):
			continue
		if copies == null:
			copies = _copies_of(place, world)
		if nothing:
			if _was_there(world, copies, name):
				missing[part] = true
			continue
		var copy := _good_copy(copies, name)
		var stats := _salvaged(found, 1) if name == STATS else {}
		if _is_latest(beside, copy, name):
			steps.append(_file_step(path, beside.path))
		elif not stats.is_empty() and (not world.ahead or copy.is_empty()):
			steps.append(_text_step(path, _dated(place, stats)))
		elif not copy.is_empty():
			steps.append(_file_step(path, copy.path_join(name)) if name != STATS else _text_step(path, _dated(place, _peek(copy.path_join(name)).data.merged(stats, true))))
			dates[_date_of(copy)] = true
		else:
			lost[part] = true
			continue
		back[part] = true
	if not steps.is_empty():
		out.append(_problem(place, "files", _about(world), "Des fichiers du monde « %s » sont abîmés : %s." % [world.name, ", ".join(back.keys())],
			"Ils reviennent de leur dernier enregistrement qui se lit encore." if dates.is_empty() else "Ils reviennent de sa copie %s." % " et ".join(dates.keys()), WORLDS, steps))
	if not missing.is_empty():
		# La remettre mélangerait deux moments du monde : au joueur de choisir.
		out.append(_problem(place, "missing", _about(world), "Des fichiers du monde « %s » ne sont plus là : %s." % [world.name, ", ".join(missing.keys())],
			"Rien n'est touché. Sa copie %s les a encore : tu peux la reprendre dans Mes mondes, et le monde revient alors à ce moment-là." % _date_of(copies[0])))
	if not lost.is_empty():
		out.append(_problem(place, "broken", _about(world), "Une partie du monde « %s » ne se lit plus : %s." % [world.name, ", ".join(lost.keys())],
			LATER + " Une de ses copies, dans Mes mondes, l'a peut-être encore." if world.ahead else ("Aucune copie ne l'a encore." if not world.id.is_empty() else "Il ne dit plus qui il est, ses copies sont peut-être celles d'un autre.") + " Le jeu la mettra de côté et repartira de zéro, seulement pour elle."))

# La dernière copie l'a, et le monde a été joué au moins aussi longtemps qu'elle. Repris d'une copie d'avant sa première partie, il ne l'a simplement pas encore.
static func _was_there(world: Dictionary, copies: Array, name: String) -> bool:
	if copies.is_empty() or not _has(copies[0].path_join(name)):
		return false
	var times := [world.folder, copies[0]].map(func(folder: String) -> Variant: return _peek(folder.path_join(STATS)).get("data", {}).get("temps_de_jeu"))
	return times.all(func(time: Variant) -> bool: return time is float or time is int) and times[0] >= times[1]

# Ces statistiques, avec la version la plus récente que ce monde a pu voir : la copie faite avant de le jouer dans une ancienne en dépend (Copies.at_risk).
static func _dated(place: Dictionary, stats: Dictionary) -> Dictionary:
	var seen: String = _catalog.WorldMetadata.world_version(stats)
	return stats.merged({"version_monde": seen if Launcher.valid_version(seen) and Launcher.older(place.version, seen) else place.version}, true)

# --- Les dossiers d'une instance : dossier.json ---

static func _look_notes(place: Dictionary, out: Array) -> void:
	for folder: Dictionary in [{"path": "", "folder": Folders.worlds_root(place.data)}] + place.folders:
		var path: String = folder.folder.path_join(Folders.NOTE)
		var top: bool = folder.path.is_empty()
		var found := _judge(_peek(path), place.ahead)
		if found.state == HELD:
			_say_held(place, out)
		if found.state in FINE:
			continue
		var beside := _beside(path)
		if found.state == GONE:
			# Sans lui, un dossier n'a simplement aucune propriété, et Folders.read reprend un .tmp. Celui de mondes/ compte plus : il dit aux autres versions que
			# les mondes sont dans de vrais dossiers.
			var arranged: bool = top and not Folders.unsettled(place.data) and place.worlds.any(func(world: Dictionary) -> bool: return world.path.contains("/"))
			if beside.is_empty() and not arranged or not beside.is_empty() and place.real and not top and not beside.path.ends_with(DRAFT):
				continue
		var words := "La fiche du dossier des mondes %s." % ("n'est plus là" if found.state == GONE else "est abîmée")
		if not top:
			# Tant qu'elle ne se lit pas, le jeu ne laisse supprimer aucun de ses mondes (#470).
			words = "Le dossier « %s » a perdu ses propriétés." % folder.path if found.state == GONE else "La fiche du dossier « %s » est abîmée : en attendant, ses mondes restent protégés." % folder.path
		if not beside.is_empty():
			out.append(_problem(place, "folder", folder.path, words, "Elle revient." if top else "Elles reviennent.", FOLDERS, [_file_step(path, beside.path)]))
			continue
		# Ses mondes restent là, et protégés ; refaite ici, elle pourrait dire autre chose à cette version.
		if place.ahead:
			out.append(_problem(place, "folder", folder.path, words, LATER))
			continue
		var read := _salvage(found.get("text", ""), 1)
		var note: Dictionary = read.data if read.data is Dictionary else {}
		var why := "Elle est refaite." if top else "Ce qui se lit encore est gardé."
		# Lue seulement en partie, elle ne dit pas si ses mondes étaient protégés : ils le sont, par prudence.
		if not top and not read.closed and not note.has(Folders.GUARD) and not note.has(Folders.OLD):
			note[Folders.GUARD] = true
			why = "Par prudence, ses mondes sont protégés : tu peux enlever la protection dans Mes mondes."
		note.merge({"format": 1})
		out.append(_problem(place, "folder", folder.path, words, why, FOLDERS, [_text_step(path, note)]))

# --- Les listes de mondes (le dossier OrbMeka, et les instances d'avant la 0.1.3.4) ---

# {"state", "lines", "newer": écrite par une version plus récente, "again": à récrire en entier}. Dans de vrais dossiers, le jeu la refait lui-même.
static func _read_list(place: Dictionary, file: String) -> Dictionary:
	var path: String = place.data.path_join(file)
	var found := _peek(path, _is_list)
	var result := {"state": found.state, "lines": [], "newer": false, "again": false}
	if found.state == WELL:
		result.newer = int(found.data.version) != 1
		result.lines = found.data.worlds
	elif found.state != HELD and not place.real:
		var beside := _beside(path, _is_list)
		var read: Dictionary = beside.data if not beside.is_empty() else _salvaged(found, 2)
		result.again = found.state == BAD or not beside.is_empty()
		if read.get("worlds") is Array:
			result.lines = read.worlds
	return result

static func _look_lists(place: Dictionary, out: Array) -> void:
	var lists: Dictionary = place.lines
	if lists.values().any(func(list: Dictionary) -> bool: return list.state == HELD):
		_say_held(place, out)
		return
	if lists.values().any(func(list: Dictionary) -> bool: return list.newer):
		out.append(_problem(place, "newer", "", "Sa liste des mondes vient d'une version du jeu plus récente.", "Elle n'est pas touchée."))
		return
	# "here" : les mondes de chaque liste, par dossier ; "claimed" : les dossiers qui ont leur ligne ; "told" : ce qui change ("goes" : les listes où vont ses lignes en
	# trop) ; "names", "ids" : déjà pris ; "other" : les numéros dont le dossier contient un autre monde ; "lost", "twice", "waiting" : à dire.
	var at := {"here": {}, "claimed": {}, "told": {}, "names": {}, "ids": {}, "other": {}, "lost": [], "twice": [], "waiting": false}
	for file: String in lists:
		at.here[file] = {}
		at.claimed[file] = {}
		at.told[file] = {"added": [], "words": [], "why": [], "steps": [], "goes": []}
		lists[file].lines = lists[file].lines.duplicate(true)
		for line: Variant in lists[file].lines:
			if line is Dictionary:
				at.names[str(line.get("name", "")).strip_edges().to_lower()] = true
				at.ids[str(line.get("id", ""))] = true
	for world: Dictionary in place.worlds:
		if not world.list.is_empty():
			at.here[world.list][world.name.to_lower()] = world
	for file: String in lists:
		_check_lines(place, file, at, out)
	for file: String in lists:
		_find_folders(place, file, at, out)
	# D'abord les vrais, ensuite ceux qui n'ont que leur fiche : peut-être recommencés vides par une ancienne version du jeu.
	for empty: bool in [false, true]:
		for file: String in lists:
			_add_missing(place, file, at, out, empty)
	for file: String in lists:
		_say_list(place, file, at.told[file], out)
	_say_lost(place, at.lost, out)
	if not at.twice.is_empty():
		out.append(_problem(place, "twice", "", "Dans une liste, un autre monde a le même dossier que %s." % _names(at.twice), "Ne supprime ni l'un ni l'autre : le dossier partirait."))
	if at.waiting:
		out.append(_problem(place, "waiting", "", "Une partie jouée dans une autre version attend d'être relue.", "Ouvre son launcher, puis regarde encore."))

# Une ligne que le jeu cache (il lui manque quelque chose, ou une autre a le même nom ou le même identifiant) alors que son monde est là : elle revient.
static func _check_lines(place: Dictionary, file: String, at: Dictionary, out: Array) -> void:
	var lines: Array = place.lines[file].lines
	var claimed: Dictionary = at.claimed[file]
	var told: Dictionary = at.told[file]
	var ids := {}
	var names := {}
	var count := {}
	for line: Variant in lines:
		if line is Dictionary:
			count[line.get("id")] = count.get(line.get("id"), 0) + 1
	for index in range(lines.size()):
		if not lines[index] is Dictionary:
			continue
		var line: Dictionary = lines[index]
		var folder := str(line.get("folder", line.get("id", ""))).to_lower()
		var world: Dictionary = at.here[file].get(folder, {})
		var entry: Dictionary = _catalog._entry(line)
		if not claimed.has(folder) and not world.is_empty() and world.base.is_empty() and not world.rival.is_empty():
			# Déjà dit (_look_base) : ni cette ligne, ni le dossier à qui elle est peut-être ne sont touchés.
			claimed[folder] = true
			at.other[str(line.get("id", ""))] = true
			ids[line.get("id")] = true
			continue
		if not claimed.has(folder) and not world.is_empty() and not world.base.is_empty() and _is_seed(line.get("seed")) and not _catalog.Store.same_json(world.base.graine, line.seed):
			# Le jeu l'ouvrirait avec la graine de la ligne, et enregistrerait dedans. Cachée, car incomplète, elle le reste.
			claimed[folder] = true
			var name := str(line.get("name", world.name))
			if world.base.get("id") == line.get("id"):
				out.append(_problem(place, "other", _about(world), "Le monde « %s » a deux terrains : un dans la liste, un autre dans son dossier." % name, "Rien n'est touché : on ne sait pas lequel est le bon."))
			else:
				out.append(_problem(place, "other", _about(world), "Le dossier du monde « %s » contient un autre monde." % name, "Rien n'est touché : remets le bon dossier à sa place, puis regarde encore."))
			at.other[str(line.get("id", ""))] = true
			ids[line.get("id")] = true
			continue
		if entry.is_empty():
			var whole := {} if _is_future(line) or claimed.has(folder) else _completed(line, world)
			if whole.is_empty():
				claimed[folder] = true
				continue
			lines[index] = whole
			line = whole
			entry = _catalog._entry(whole)
			told.words.append("Le monde « %s » est caché : sa ligne est incomplète." % entry.name)
			told.why.append("Il revient.")
		if claimed.has(folder):
			if not world.is_empty():
				at.twice.append(entry.name)
			continue
		if not world.is_empty():
			claimed[folder] = true
			var same_name := names.has(entry.name.to_lower())
			if same_name:
				line.name = _catalog.Copies._free_name(entry.name, at.names.keys())
				at.names[line.name.to_lower()] = true
				told.words.append("Le monde « %s » est caché : un autre a le même nom." % entry.name)
				told.why.append("Il revient, sous le nom « %s »." % line.name)
			# Le même numéro à deux lignes : celle dont la fiche en dit un autre, libre, le reprend.
			var own := str(world.base.get("id", ""))
			var takes_back: bool = count.get(entry.id, 0) > 1 and own != entry.id and _catalog.Store.valid_id(own) and not at.ids.has(own)
			if takes_back or ids.has(entry.id):
				line.id = own if takes_back else _new_id(world, at.ids, told)
				at.ids[line.id] = true
				if not same_name:
					told.words.append("Le monde « %s » est caché : un autre a le même numéro." % entry.name)
					told.why.append("Il revient.")
		ids[line.id] = true
		names[str(line.name).strip_edges().to_lower()] = true

# Un numéro tout neuf, aussi dans sa fiche : sinon ses copies de sécurité se mélangeraient avec celles de l'autre.
static func _new_id(world: Dictionary, taken: Dictionary, told: Dictionary) -> String:
	var id := _free_id(taken)
	if not world.base.is_empty():
		world.base = world.base.merged({"id": id}, true)
		told.steps.append(_text_step(world.folder.path_join(Folders.BASE), world.base))
	return id

# La ligne, avec ce qui lui manque pris dans monde.json ; {} : impossible.
static func _completed(line: Dictionary, world: Dictionary) -> Dictionary:
	if world.is_empty() or world.base.is_empty():
		return {}
	var fresh: Dictionary = _catalog.Store.item_of(world.base)
	fresh.folder = world.name
	for whole: Dictionary in [line.merged(fresh), fresh.merged(line), fresh]:
		if not _catalog._entry(whole).is_empty():
			return whole
	return {}

# Un monde fait par une version plus récente du jeu : gardé tel quel, elle saura le lire.
static func _is_future(line: Dictionary) -> bool:
	return line.get("id") is String and line.get("name") is String and line.get("generation") is Dictionary and _number(line.generation.get("version")) > _catalog.Generation.VERSION

# Des lignes dont le dossier n'est plus là où elles le disent : renommé dans l'explorateur, ou passé dans une autre liste (déplacement arrêté en route).
static func _find_folders(place: Dictionary, file: String, at: Dictionary, out: Array) -> void:
	var lines: Array = place.lines[file].lines
	var there := func(line: Dictionary) -> bool:
		var world: Dictionary = at.here[file].get(line.folder.to_lower(), {})
		# Derrière un raccourci de Windows, il n'est pas regardé ici, mais le jeu l'ouvre.
		if world.is_empty():
			return _is_world(place.data.path_join(Instances.LISTS[file]).path_join(line.folder))
		return not (world.bare and _is_elsewhere(place, line))
	for line: Variant in lines.duplicate():
		if not line is Dictionary or not line.get("folder") is String or not line.get("id") is String or there.call(line):
			continue
		# Sa place, dans une liste : le même identifiant, un dossier que personne d'autre ne nomme (ou, ailleurs, déjà nommé par sa nouvelle ligne). Pas pour un
		# raccourci de Windows : ce disque sera rebranché.
		var found := {}
		var away := _is_link(place.data.path_join(Instances.LISTS[file]).path_join(line.folder))
		for other: String in [file] + at.here.keys():
			for world: Dictionary in at.here[other].values() if found.is_empty() and not away else []:
				if str(world.base.get("id", "")) == line.id and (not at.claimed[other].has(world.name.to_lower()) or (other != file and _line_of(place, world).get("id") == line.id)):
					found = world
		if found.is_empty() or not _catalog.Store.valid_folder_name(found.name):
			# Cachée derrière une autre qui a son dossier : rien à en dire.
			if not lines.any(func(other: Variant) -> bool: return other is Dictionary and other.get("folder") is String and (other.get("id") == line.id or other.get("name") == line.get("name")) and there.call(other)):
				var low := _low_in(place.data.path_join(Instances.LISTS[file]).path_join(line.folder), line)
				if low.is_empty():
					at.lost.append(line)
				else:
					out.append(_problem(place, "low", file + "/" + line.folder, "Le monde « %s » est rangé un dossier trop bas." % line.get("name", ""), "Dans l'explorateur, remonte d'un cran tout ce qu'il y a dans « %s », puis regarde encore." % low))
			continue
		var claimed: Dictionary = at.claimed[found.list]
		var told: Dictionary = at.told[found.list]
		if found.list == file:
			at.claimed[file].erase(line.folder.to_lower())
			claimed[found.name.to_lower()] = true
			line.folder = found.name
			told.words.append("Le dossier du monde « %s » a changé de nom." % line.get("name", ""))
			told.why.append("La liste le retrouve.")
			continue
		if not claimed.has(found.name.to_lower()):
			claimed[found.name.to_lower()] = true
			var moved: Dictionary = line.duplicate(true)
			moved.folder = found.name
			place.lines[found.list].lines.append(moved)
			told.added.append(str(line.get("name", "")))
		# Dans le dossier OrbMeka, rien ne s'en va, même une ligne en trop.
		if place.main:
			out.append(_problem(place, "moved", line.id, "Le monde « %s » est noté dans deux listes." % line.get("name", ""), "Dans une ancienne version du jeu, ouvre celui de « %s » : l'autre est vide." % _list_name(found.list)))
		else:
			lines.erase(line)
			at.told[file].goes.append(found.list)
			at.told[file].words.append("Le monde « %s » est noté dans deux listes." % line.get("name", ""))
			at.told[file].why.append("Il ne reste que dans celle où est son dossier.")

# « Beau/Beau » : son dossier ne contient qu'un autre dossier, où est le monde (un zip ouvert au mauvais endroit) ; "" : non.
static func _low_in(folder: String, line: Dictionary) -> String:
	for name: String in _folders_in(folder):
		var inner := folder.path_join(name)
		if _is_world(inner) and (name.to_lower() == line.folder.to_lower() or str(_peek(inner.path_join(Folders.BASE)).get("data", {}).get("id", line.id)) == line.id):
			return line.folder.path_join(name)
	return ""

static func _only_base(world: Dictionary) -> bool:
	return Folders.names_in(world.folder).is_empty() and Folders.names_in(world.folder, true).all(func(name: String) -> bool: return _bare_name(name) == Folders.BASE)

# Des mondes qui sont là, sans leur ligne.
static func _add_missing(place: Dictionary, file: String, at: Dictionary, out: Array, empty: bool) -> void:
	for world: Dictionary in at.here[file].values():
		if at.claimed[file].has(world.name.to_lower()) or world.bare or world.cut or world.deep or world.base.is_empty() or _only_base(world) != empty:
			continue
		var id := str(world.base.get("id", ""))
		# Sa ligne attend qu'il revienne à sa place : il garde son numéro.
		if (empty and at.ids.has(id)) or at.other.has(id):
			continue
		# Une partie jouée ailleurs n'est pas encore relue : son launcher remettra lui-même les siens (Copies.after_return).
		if not place.noted.is_empty() and place.lines[file].state == WELL:
			at.waiting = true
			continue
		if _catalog.Store.clean_folder_name(world.name) != world.name or (Launcher.older(place.version, _catalog.Copies.NAMED_FOLDERS) and world.name != id):
			out.append(_problem(place, "name", _about(world), "Le monde « %s » n'est dans aucune liste : le jeu refuse le nom de son dossier." % world.name,
				"Renomme ce dossier dans l'explorateur (lettres, chiffres, espaces), puis regarde encore."))
			continue
		var line: Dictionary = _catalog.Store.item_of(world.base)
		for noted: Dictionary in place.noted:
			if noted.get("id") == id and str(noted.get("folder", id)).to_lower() == world.name.to_lower():
				line = noted.duplicate(true)
		line.folder = world.name
		var name := str(line.get("name", "")).strip_edges()
		if name.is_empty() or name.length() > _catalog.MAX_NAME_LENGTH or (at.names.has(name.to_lower()) and not at.names.has(world.name.to_lower())):
			name = world.name
		line.name = _catalog.Copies._free_name(name, at.names.keys())
		if at.ids.has(id) or not _catalog.Store.valid_id(id):
			line.id = _new_id(world, at.ids, at.told[file])
		if _catalog._entry(line).is_empty() and not _is_future(line):
			out.append(_problem(place, "odd", _about(world), "Le monde « %s » n'est dans aucune liste, et sa fiche n'est pas complète." % world.name, "Il n'est pas touché."))
			continue
		at.ids[line.id] = true
		at.names[line.name.to_lower()] = true
		at.claimed[file][world.name.to_lower()] = true
		place.lines[file].lines.append(line)
		at.told[file].added.append(line.name)

static func _list_name(file: String) -> String:
	return _catalog.Copies.LIST_NAMES[{"worlds.json": "default", "mondes-securises.json": "secure", "mondes-versions.json": "versions"}[file]]

static func _say_list(place: Dictionary, file: String, told: Dictionary, out: Array) -> void:
	var list: Dictionary = place.lines[file]
	if not list.again and told.added.is_empty() and told.words.is_empty():
		return
	var words := []
	var why := []
	if list.again or list.state == GONE:
		var count: int = list.lines.filter(func(line: Variant) -> bool: return line is Dictionary and not _catalog._entry(line).is_empty()).size()
		words.append("La liste %s %s." % ["des mondes" if file == Folders.LIST else "« %s »" % _list_name(file), "n'est plus là" if list.state == GONE else "est abîmée"])
		why.append("Elle est refaite." if count == 0 else ("Elle est refaite, avec son monde." if count == 1 else "Elle est refaite, avec ses %d mondes." % count))
	elif not told.added.is_empty():
		words.append(("Le monde %s n'est plus dans la liste." if told.added.size() == 1 else "Les mondes %s ne sont plus dans la liste.") % _names(told.added))
		why.append("Il y revient." if told.added.size() == 1 else "Ils y reviennent.")
	var path: String = place.data.path_join(file)
	out.append(_problem(place, "list", file, "\n".join(words + told.words), "\n".join(why + told.why), LISTS,
		told.steps + [{"do": "put", "to": path, "text": _catalog._list_text(_catalog.Copies._whole(list.lines))}]))
	out[-1].goes = told.goes

# Les sous-dossiers des trois listes. Si plus rien ne s'y lit, ils sont perdus, pas les mondes.
static func _look_sub_folders(place: Dictionary, out: Array) -> void:
	var path: String = place.data.path_join(SUB_FOLDERS)
	var found := _peek(path)
	var beside := {} if found.state in [WELL, HELD] else _beside(path)
	if found.state in [WELL, HELD] or (found.state == GONE and beside.is_empty()):
		return
	var read := _salvaged(found, 3)
	var folders: Dictionary = read.folders if read.get("folders") is Dictionary else {}
	for list: String in _catalog.Copies.LIST_NAMES:
		if not folders.get(list) is Array:
			folders[list] = []
	read.folders = folders
	read.merge({"version": 1, "placed": {}, "exceptions": []})
	out.append(_problem(place, "subfolders", "", "Les sous-dossiers des mondes sont abîmés.", "Ils reviennent." if not beside.is_empty() else "Ceux qui se lisent encore reviennent. Les mondes, eux, sont tous là.", LISTS,
		[_file_step(path, beside.path) if not beside.is_empty() else _text_step(path, read)]))

# --- Réglages, launcher, rangement ---

static func _look_settings(place: Dictionary, out: Array) -> void:
	var folder: String = place.data.path_join("parametres")
	_look_settings_of(place, folder, "", "", out)
	if not place.main:
		# Les autres personnes de « Mes réglages » (0.1.4.1, #460) : chacune les siens, toujours rangés par thème.
		for person: Dictionary in SettingsFiles.People.all(folder):
			if not person.first:
				_look_settings_of(place, SettingsFiles.People.folder_of(folder, person.id), person.id, " de « %s »" % person.name, out)

# who : le numéro d'une autre personne, of : ce qu'on dit d'elle ; "" : la première.
static func _look_settings_of(place: Dictionary, folder: String, who: String, of: String, out: Array) -> void:
	var files := {}
	for name: String in SettingsFiles.PLACES:
		if who.is_empty():
			files[folder.path_join(name)] = name
		if not place.main:
			files[folder.path_join(SettingsFiles.PLACES[name])] = name
	var saved := folder.path_join(SettingsFiles.PLACES[SettingsFiles.BRUSHES]).get_base_dir().path_join(SettingsFiles.BrushFiles.SAVED)
	for sub: String in [""] + _folders_in(saved):
		var brushes := saved.path_join(sub) if not sub.is_empty() else saved
		for name: String in Folders.names_in(brushes, true):
			if _bare_name(name).to_lower().ends_with(".json"):
				files[brushes.path_join(_bare_name(name))] = SettingsFiles.BRUSHES
	if not place.main:
		_find_qualities(folder.path_join(QUALITIES), files)
	var steps := []
	var names := {}
	var left := {}
	var all_back := true
	for path: String in files:
		var found := _judge(_peek(path), place.ahead)
		if found.state in FINE:
			continue
		var beside := _beside(path)
		# Sans la fin d'un réglage, son numéro de format peut manquer : cette version-là le convertirait de travers. Et un .tmp resté seul, elle le reprend elle-même.
		if place.ahead and (beside.is_empty() or (found.state == GONE and not beside.path.ends_with(DRAFT))):
			if found.state != GONE:
				left[SETTINGS[files[path]]] = true
			continue
		if not beside.is_empty():
			steps.append(_file_step(path, beside.path))
		elif found.state == GONE or files[path] == QUALITIES:
			continue
		else:
			all_back = false
			var read := _salvaged(found, 2 if files[path] == SettingsFiles.BRUSHES else 1)
			# Sans ce numéro, le jeu croirait ces touches d'avant la 0.0.9.7 et en changerait.
			if files[path] == "controles.json" and not read.is_empty():
				read.merge({_controls.FILE_VERSION_KEY: _controls.FILE_VERSION})
			steps.append(_text_step(path, read))
		names[SETTINGS[files[path]]] = true
	if not steps.is_empty():
		out.append(_problem(place, "settings", who, "Des réglages%s sont abîmés : %s." % [of, ", ".join(names.keys())],
			"Ils reviennent, tels qu'ils ont été enregistrés en dernier." if all_back else "Ce qui se lit encore est gardé ; le reste redevient comme au début.", REST, steps))
	if not left.is_empty():
		out.append(_problem(place, "settings", who + "later", "Des réglages%s sont abîmés : %s." % [of, ", ".join(left.keys())], LATER + " À refaire dans le jeu."))

static func _find_qualities(folder: String, files: Dictionary) -> void:
	if stopping or _is_link(folder) or Folders.wide(folder) > Folders.DEEPEST:
		return
	for name: String in Folders.names_in(folder, true):
		if _bare_name(name).to_lower().ends_with(".json"):
			files[folder.path_join(_bare_name(name))] = QUALITIES
	for sub: String in _folders_in(folder):
		_find_qualities(folder.path_join(sub), files)

static func _look_launcher(place: Dictionary, out: Array) -> void:
	var folder: String = place.data.path_join("launcher")
	var steps := []
	var library := folder.path_join(LIBRARY)
	var found := _judge(_peek(library), place.ahead)
	var beside := {} if found.state in FINE else _beside(library)
	# D'une version plus récente, un morceau perdrait ce qu'elle y a ajouté : comme pour les réglages, seulement dit.
	var left: bool = place.ahead and found.state == BAD and beside.is_empty()
	if not left and (found.state == BAD or not beside.is_empty()):
		steps.append(_file_step(library, beside.path) if not beside.is_empty() else _text_step(library, _salvaged(found, 2)))
	var played := folder.path_join(PLAYED)
	found = _judge(_peek(played, _is_array), place.ahead)
	if found.state == BAD and place.ahead:
		left = true
	elif found.state == BAD:
		var read: Variant = _salvage(found.text, 1).data
		steps.append({"do": "put", "to": played, "text": JSON.stringify(read if read is Array else [])})
	if not steps.is_empty():
		out.append(_problem(place, "launcher", "", "La bibliothèque de son launcher est abîmée.", "Ce qui se lit encore est gardé ; ses versions du jeu restent toutes là.", REST, steps))
	if left:
		out.append(_problem(place, "launcher", "later", "La bibliothèque de son launcher est abîmée.", LATER + " Ses versions du jeu restent toutes là."))
	for name: String in NOTES:
		var path := folder.path_join(name)
		beside = {} if FileAccess.file_exists(path) else _beside(path)
		# Plus vieille que la dernière partie, elle ne dit plus rien d'utile.
		if not beside.is_empty() and (not FileAccess.file_exists(played) or FileAccess.get_modified_time(played) - FileAccess.get_modified_time(beside.path) < 60):
			out.append(_problem(place, "return", name, "Une partie jouée dans une autre version attend d'être relue.", "Son launcher la relira en s'ouvrant.", REST, [_file_step(path, beside.path)]))

# Le rangement des mondes d'une instance, arrêté en route. Prête pour une version plus ancienne (« pret »), ou pas encore commencé : tout est normal.
static func _look_plan(place: Dictionary, out: Array) -> void:
	var path: String = place.data.path_join(Folders.PLAN)
	var found := _peek(path)
	if place.main or found.state in [GONE, HELD]:
		return
	var data: Dictionary = found.get("data", {})
	# Cette version-là le finit en s'ouvrant, à sa façon.
	if place.ahead:
		if not data.has("pret"):
			out.append(_problem(place, "arrange", "", "Le rangement de ses mondes s'est arrêté en route.", LATER + " Ouvre-la : le jeu le finira."))
		return
	if found.state == BAD:
		var beside := _beside(path)
		data = beside.data if not beside.is_empty() else _salvaged(found, 2)
		out.append(_problem(place, "plan", "", "La note du rangement de ses mondes est abîmée.", "Elle revient." if not beside.is_empty() else "Ce qui se lit encore est gardé.", FOLDERS,
			[_file_step(path, beside.path) if not beside.is_empty() else _text_step(path, data)]))
	if not data.has("pret"):
		out.append(_problem(place, "arrange", "", "Le rangement de ses mondes s'est arrêté en route.", "Il est fini.", ARRANGE, [{"do": "arrange", "version": place.version}]))

# --- Mal placé, ou encore à l'ancienne place (0.1.3.7, #464) ---

# Ce que d'anciennes versions ont laissé à leur place d'avant : une ligne par règle (file_rules.gd). Rien si sa version n'est que devinée : elle ne dirait pas où est
# la bonne place ; ni si elle est plus récente que ce bureau : elle range elle-même en s'ouvrant, et ses règles sont peut-être autres.
static func _look_updates(place: Dictionary, out: Array) -> void:
	if place.main or place.ahead or not place.sure or Instances.in_old_place() or _still(Instances.bureau_too_new):
		return
	var rules := _by_rule(Rules.pending_in(place.path))
	# Déjà dit : son rangement s'est arrêté en route (_look_plan). Ou rien n'est resté là-bas : seule la liste des noms est abîmée, et le jeu la refait.
	if out.any(func(each: Dictionary) -> bool: return each.path == place.path and each.id.get_slice("|", 1) == "arrange") or not _has_old_worlds(place):
		rules.erase("worlds")
	_say_updates(place, rules, out)

static func _has_old_worlds(place: Dictionary) -> bool:
	return ["mondes-securises.json", SUB_FOLDERS, Folders.PLAN].any(func(name: String) -> bool: return FileAccess.file_exists(place.data.path_join(name))) or \
		["mondes-securises", "mondes-versions"].any(func(name: String) -> bool: return not Folders.names_in(place.data.path_join(name)).is_empty()) or \
		place.lines[Folders.NAMES].lines.any(func(line: Variant) -> bool: return line is Dictionary)

static func _by_rule(items: Array) -> Dictionary:
	var rules := {}
	for item: Dictionary in items:
		rules.get_or_add(item.rule, []).append(item)
	return rules

static func _say_updates(place: Dictionary, rules: Dictionary, out: Array) -> void:
	for rule: String in rules:
		var items: Array = rules[rule]
		var words := "Encore à la place d'avant : %s." % THINGS.get(rule, "des fichiers")
		if place.bureau and Instances.in_old_place():
			out.append(_problem(place, "update", rule, words, "Ce programme est rangé avec elles : ouvre OrbMeka Bureau depuis un autre dossier, il le fera tout seul."))
		else:
			out.append(_problem(place, "update", rule, words, items[0].words, UPDATES, [{"do": "update", "rule": rule, "items": items}]))

# OrbMeka-bureau : les règles de tout le bureau, et ce qui traîne à sa racine.
static func _look_bureau(place: Dictionary, out: Array) -> void:
	if _still(Instances.bureau_too_new):
		return
	var base: String = place.path.get_base_dir()
	if [Instances.OLD_FOLDER, Instances.OLD_ASIDE].any(func(name: String) -> bool: return DirAccess.dir_exists_absolute(base.path_join(name))):
		_say_updates(place, _by_rule(Rules.pending_here()), out)
	_look_crashes(place, out)
	_look_astray(place, out)

# La liste de « Rapport de plantage » (0.1.3.10, #313) : les rapports, de simples textes, sont là sans elle. Le signe d'une partie (crash_sign.gd), dans « launcher »,
# n'est jamais une panne : l'application le lit, puis l'enlève.
static func _look_crashes(place: Dictionary, out: Array) -> void:
	var path: String = place.path.path_join(Instances.OWN_FOLDERS.crash).path_join(CRASHES)
	var found := _peek(path)
	var beside := {} if found.state in [WELL, HELD] else _beside(path)
	if found.state == BAD or not beside.is_empty():
		out.append(_problem(place, "crashes", "", "La liste des rapports de plantage est abîmée.", "Elle revient ; les rapports restent tous là.", REST,
			[_file_step(path, beside.path) if not beside.is_empty() else _text_step(path, _salvaged(found, 2))]))

# Reconnu à ses signes, et posé là où ni le jeu ni le launcher ne le cherchent : dans une instance (à côté de ses dossiers, dans launcher/ ou parametres/) ou à la
# racine d'OrbMeka-bureau, à un ou deux niveaux. Jamais dans un monde, une sauvegarde, la Poubelle, ni derrière un raccourci de Windows. Le dossier OrbMeka, lui, n'est
# pas regardé : rien n'y bouge.
static func _look_astray(place: Dictionary, out: Array) -> void:
	for sub: String in [""] if place.bureau else ["", "launcher", "parametres"]:
		var here: String = place.data.path_join(sub) if not sub.is_empty() else place.data
		if not sub.is_empty() and _is_link(here):
			continue
		for name: String in _folders_in(here):
			if _is_known(place, sub, here, name):
				continue
			var folder := here.path_join(name)
			if not _what_is(folder).is_empty():
				_say_astray(place, folder, true, out)
				continue
			# Un dossier de plus autour : un zip mal ouvert s'il n'y a rien d'autre dedans, sinon c'est peut-être un choix du joueur.
			var inside := _folders_in(folder)
			var alone := inside.size() == 1 and Folders.names_in(folder, true).is_empty()
			for inner: String in inside:
				if not _what_is(folder.path_join(inner)).is_empty():
					_say_astray(place, folder.path_join(inner), alone, out)
	if place.sure and not place.ahead:
		_look_stray_settings(place, out)

# Les dossiers qui ont leur place là, et ceux dont une règle s'occupe (file_rules.gd).
static func _is_known(place: Dictionary, sub: String, here: String, name: String) -> bool:
	var known := []
	if place.bureau:
		# Ceux d'OrbMeka Bureau aussi (0.1.3.9) : lui-même, ses autres versions, et ses journaux.
		known = Instances.OWN_FOLDERS.values().map(func(path: String) -> String: return path.get_slice("/", 0)) + [Instances.SAVES, Instances.FOLDER.get_file(), Desk.PLACE.get_file(), Desk.ENGINE.get_file()]
	elif sub.is_empty():
		known = Instances.LISTS.values() + [Folders.COPIES, Folders.OLD_COPIES, "launcher", "parametres", "logs", "cache", "shader_cache", "vulkan", Instances.OLD_VERSIONS, load(Instances.TRASH).SAVES]
	elif sub == "launcher":
		known = [Instances.VERSIONS.get_file(), Instances.OLD_VERSIONS, Instances.LINKS] + Instances._apart_in(here) + Instances._versions_beside(here)
	else:
		known = SettingsFiles.PLACES.values().map(func(path: String) -> String: return path.get_base_dir()) + [SettingsFiles.People.HOME]
	return name.to_lower() in known.map(func(each: String) -> String: return each.to_lower())

# « instance », « world », « copies » (celles d'un monde), « version » (du jeu), ou "" : rien de sûr.
static func _what_is(folder: String) -> String:
	if _has(folder.path_join(Instances.NOTE)):
		return "instance"
	# Une copie de sécurité a aussi un monde.json : ce n'est pas un monde.
	if Folders.is_copy(folder):
		return ""
	if _is_world(folder):
		return "world"
	if _peek(folder.path_join(Folders.COPIES_NOTE)).get("data", {}).get("id") is String:
		return "copies"
	return "version" if Launcher.valid_version(folder.get_file()) and Launcher._program_in(folder).get_file().to_lower().contains("orbmeka") else ""

static func _say_astray(place: Dictionary, folder: String, sure: bool, out: Array) -> void:
	var what := _what_is(folder)
	if place.ahead:
		# Une version plus récente range peut-être là, exprès, quelque chose qui y ressemble. Un monde du joueur s'y est peut-être perdu : il est seulement montré.
		if what in ["world", "instance"]:
			_only_say(place, folder, ("Un monde est dans « %s »." if what == "world" else "Une autre instance est dans « %s ».") % _in_place(place, folder),
				LATER + (" S'il n'est pas dans Mes mondes, mets-le dans « %s »." % Folders.WORLDS if what == "world" else " Si elle est à toi, sors-la dans l'explorateur."), out)
		return
	match what:
		"instance":
			_say_stray_instance(place, folder, sure, out)
		"world":
			_say_stray_world(place, folder, sure, out)
		"copies":
			_say_stray_copies(place, folder, sure, out)
		"version":
			var version := folder.get_file()
			var home := Instances._versions_in(place.path)
			var to: String = place.data.path_join(home).path_join(version)
			var words := "La version %s du jeu n'est pas à sa place : « %s »." % [version, _in_place(place, folder)]
			if Folders.names_in(folder, true).any(Launcher.is_desk):
				# Posé là par le joueur : il n'ira jamais avec les versions du jeu.
				_only_say(place, folder, words, "Rien n'est touché : %s est dedans. Sors-le de là, puis regarde encore." % Desk.PROGRAM, out)
			elif place.bureau:
				_only_say(place, folder, words, "Rien n'est touché : mets-la dans « %s », dans l'instance de ton choix." % Instances.VERSIONS, out)
			elif not _is_free(place, to):
				_only_say(place, folder, words, "Rien n'est touché : elle est déjà dans « %s »." % home, out)
			elif not sure:
				_only_say(place, folder, words, ON_PURPOSE % home, out)
			else:
				_put_right(place, folder, to, "version", "", words, "Elle va avec les autres, dans « %s »." % home, out)

# Personne n'y est, et rien d'autre n'y va.
static func _is_free(place: Dictionary, to: String) -> bool:
	return not _is_there(to) and not to.to_lower() in place.going

static func _in_place(place: Dictionary, path: String) -> String:
	return path.trim_prefix(place.data + "/")

static func _only_say(place: Dictionary, path: String, words: String, why: String, out: Array) -> void:
	out.append(_problem(place, "misplaced", _in_place(place, path), words, why))

# what : ce que c'est ; mark : le fichier qui l'a fait reconnaître (copié avant), "" : aucun.
static func _put_right(place: Dictionary, from: String, to: String, what: String, mark: String, words: String, why: String, out: Array) -> void:
	place.going.append(to.to_lower())
	out.append(_problem(place, "misplaced", _in_place(place, from), words, why, MOVES, [{"do": "move", "folder": from, "to": to, "what": what, "sign": mark, "marked": []}]))

# Dans une autre instance, ou à la racine du bureau : le launcher ne la voit pas.
static func _say_stray_instance(place: Dictionary, folder: String, sure: bool, out: Array) -> void:
	var about := _in_place(place, folder)
	# Son vrai dossier : celui d'un lien ne sert qu'à ouvrir l'instance.
	var from: String = place.path.path_join(about)
	var words := "Une autre instance est dedans : « %s ». Le launcher ne la voit pas." % about if not place.bureau else "L'instance « %s » n'est pas avec les autres : le launcher ne la voit pas." % about
	var why := ""
	var note := _peek(from.path_join(Instances.NOTE))
	var home: String = Instances.root if place.bureau else place.path.get_base_dir()
	if note.state != WELL or not Launcher.valid_version(str(note.data.get("version", ""))):
		why = "Rien n'est touché : sa fiche ne se lit pas. Sors-la dans l'explorateur, puis regarde encore."
	elif not Known.known(note.data, note.data.version):
		why = "Rien n'est touché : elle est rangée par un OrbMeka Bureau plus récent. " + UPDATE_DESK
	elif _programs_in(from).any(_lives):
		why = BUSY + " " + CLOSE_IT
	elif Instances.in_old_place():
		why = "Rien n'est touché : sors-la dans l'explorateur."
	elif not sure:
		why = ON_PURPOSE % home.trim_prefix(Instances.common.get_base_dir() + "/")
	if not why.is_empty():
		out.append(_problem(place, "inside", about, words, why))
		return
	var to := home.path_join(from.get_file())
	var number := 1
	while not _is_free(place, to):
		number += 1
		to = home.path_join("%s (%d)" % [from.get_file(), number])
	place.going.append(to.to_lower())
	var marked := [from] if note.data.get(Instances.MINE_KEY) == true else []
	why = "Elle vient avec les autres, sous le nom « %s »." % to.get_file()
	if not marked.is_empty():
		why += " S'il y a déjà une autre « %s », elle revient comme une instance ordinaire." % Instances.MINE
	out.append(_problem(place, "inside", about, words, why, MOVES, [{"do": "move", "folder": from, "to": to, "what": "instance", "sign": from.path_join(Instances.NOTE), "marked": marked}]))

static func _say_stray_world(place: Dictionary, folder: String, sure: bool, out: Array) -> void:
	var file := folder.path_join(Folders.BASE)
	var base: Dictionary = _peek(file, _is_base).get("data", {})
	var words := "Le monde « %s » n'est pas à sa place, le jeu ne le voit pas : « %s »." % [base.get("nom", folder.get_file()), _in_place(place, folder)]
	if place.bureau:
		_only_say(place, folder, words, "Rien n'est touché : mets-le dans « %s », dans l'instance de ton choix." % Folders.WORLDS, out)
	elif base.is_empty():
		_only_say(place, folder, words, "Rien n'est touché : sa fiche ne se lit pas. Mets-le dans « %s », puis regarde encore." % Folders.WORLDS, out)
	elif place.back.has(base.id) or place.worlds.any(func(world: Dictionary) -> bool: return world.own == base.id):
		# Lequel est le bon ? Le jeu donnerait ses copies de sécurité à l'un des deux, au hasard.
		_only_say(place, folder, words, "Rien n'est touché : le même monde est aussi à sa place. C'est peut-être une copie que tu as faite.", out)
	elif not sure:
		_only_say(place, folder, words, ON_PURPOSE % Folders.WORLDS, out)
	else:
		var to := _place_of_world(place, folder, base.id)
		_put_right(place, folder, to, "world", file, words, "Il vient dans « %s »." % _in_place(place, to).get_base_dir() + (" Ce qu'il contient ne change pas." if to.get_file() == folder.get_file() else " Son dossier s'appellera « %s »." % to.get_file()), out)
		if out[-1].can:
			place.back[base.id] = true

# Là où il était, si ses copies ou sa liste le disent encore et que c'est libre ; sinon dans mondes/, sous un nom libre. Dans une liste, sa ligne suit au tour
# d'après (_add_missing).
static func _place_of_world(place: Dictionary, folder: String, id: String) -> String:
	var root := Folders.worlds_root(place.data)
	var before := []
	if place.real:
		before = place.homes.values().filter(func(home: Dictionary) -> bool: return home.id == id and not home.place.is_empty()).map(func(home: Dictionary) -> String: return root.path_join(home.place))
	for file: String in [Folders.LIST] if place.real else place.lines.keys():
		for line: Variant in place.lines[file].lines:
			if line is Dictionary and line.get("id") == id and _catalog.Store.valid_folder_name(str(line.get("folder", ""))):
				before.append(place.data.path_join(Instances.LISTS[file]).path_join(line.folder))
	for to: String in before:
		if _is_free(place, to) and DirAccess.dir_exists_absolute(to.get_base_dir()):
			return to
	var name := folder.get_file()
	# Avant la 0.0.5.20, un monde n'est reconnu que si son dossier porte son numéro.
	if not place.real and Launcher.older(place.version, _catalog.Copies.NAMED_FOLDERS):
		name = id
	var taken := Folders.taken_in(root) + _names_going(place, root)
	if place.real and not name.to_lower() in taken.map(func(each: String) -> String: return each.to_lower()):
		return root.path_join(name)
	return root.path_join(_catalog.Store.unique_folder_name(name, taken))

static func _names_going(place: Dictionary, root: String) -> Array:
	return place.going.filter(func(to: String) -> bool: return to.get_base_dir() == root.to_lower()).map(func(to: String) -> String: return to.get_file())

# Le dossier des copies d'un monde (copies.json).
static func _say_stray_copies(place: Dictionary, folder: String, sure: bool, out: Array) -> void:
	var file := folder.path_join(Folders.COPIES_NOTE)
	var note: Dictionary = _peek(file).data
	var words := "Les copies du monde « %s » ne sont pas à leur place : « %s »." % [note.get("monde", folder.get_file()), _in_place(place, folder)]
	var roots := _copies_roots(place)
	var root: String = roots[0] if not roots.is_empty() else place.data.path_join(Folders.copies_name(place.version))
	if place.bureau or not (place.real or place.once):
		_only_say(place, folder, words, "Rien n'est touché : chaque dossier dedans est une copie entière du monde.", out)
	elif place.copied.has(note.id) or place.homes.values().any(func(home: Dictionary) -> bool: return home.id == note.id):
		_only_say(place, folder, words, "Rien n'est touché : ce monde a déjà des copies dans « %s ». Mets celles-ci avec elles." % root.get_file(), out)
	elif not sure:
		_only_say(place, folder, words, ON_PURPOSE % root.get_file(), out)
	else:
		place.copied[note.id] = true
		_put_right(place, folder, root.path_join(Folders.free_home(Folders.names_in(root) + _names_going(place, root), folder.get_file())), "copies", file, words, "Elles vont dans « %s »." % root.get_file(), out)

# Un fichier de réglages : sous un des noms que le jeu leur donne, là où il ne le lit pas. À la racine, avec son ancien nom, il le reprend lui-même s'il lui manque
# (user_settings.gd : copy_old_files) ; dans parametres/, à la place d'une autre version, c'est une règle (file_rules.gd) ou un changement de version.
static func _look_stray_settings(place: Dictionary, out: Array) -> void:
	var settings: String = place.data.path_join("parametres")
	var by_theme := SettingsFiles.knows(place.version)
	var places := [place.data, place.data.path_join("launcher"), settings] + _folders_in(settings).map(func(name: String) -> String: return settings.path_join(name))
	for name: String in SettingsFiles.PLACES:
		var tidy: String = SettingsFiles.PLACES[name]
		for file: String in [name] if name == tidy.get_file() else [name, tidy.get_file()]:
			# Les pinceaux ne s'écrivent pas pareil des deux façons : avec leur ancien nom, la règle les change ensuite.
			var right := settings.path_join(tidy if by_theme and (name != SettingsFiles.BRUSHES or file != name) else name)
			for folder: String in places:
				var from := folder.path_join(file)
				if from in [right, settings.path_join(name), settings.path_join(tidy)] or not FileAccess.file_exists(from) or (file == name and folder == place.data and name != SettingsFiles.BRUSHES):
					continue
				var words := "Un fichier de réglages n'est pas à sa place : « %s » (%s)." % [_in_place(place, from), SETTINGS[name]]
				if _has(right) or _has(settings.path_join(tidy if by_theme else name)) or not _is_free(place, right):
					_only_say(place, from, words, "Rien n'est touché : le jeu lit déjà l'autre, qui est à sa place.", out)
				elif _peek(from).state != WELL or (name == SettingsFiles.BRUSHES and file != name and not by_theme):
					_only_say(place, from, words, "Rien n'est touché : le jeu ne saurait pas le lire.", out)
				else:
					_put_right(place, from, right, "settings", from, words, "Il va dans « %s »." % _in_place(place, right).get_base_dir(), out)

# --- Les phrases ---

static func _names(names: Array) -> String:
	var shown: Array = names.slice(0, 3 if names.size() > 4 else 4).map(func(name: String) -> String: return "« %s »" % name)
	if names.size() > 4:
		return "%s et %d autres" % [", ".join(shown), names.size() - 3]
	return shown[0] if shown.size() == 1 else "%s et %s" % [", ".join(shown.slice(0, -1)), shown[-1]]

static func _size_text(bytes: int) -> String:
	return "%d Mo" % ceili(bytes / 1048576.0) if bytes < 1073741824 else ("%.1f Go" % (bytes / 1073741824.0)).replace(".", ",")

# --- Réparer ---

static func _text_step(path: String, data: Dictionary) -> Dictionary:
	return {"do": "put", "to": path, "text": JSON.stringify(_catalog.Copies._whole(data), "\t", true, true)}

static func _file_step(path: String, from: String) -> Dictionary:
	return {"do": "put", "to": path, "from": from}

# Répare ce que look a trouvé (can), ou seulement une partie : une ligne, un endroit ("path")… et ce que needed y ajoute. Rend [{"id", "kind", "path", "where",
# "words", "why", "done", "there": son dossier maintenant}] ; "why" : ce qui a été fait, ou pourquoi ça ne l'est pas. Les copies : kept.
static func fix(found: Array, progress := Callable()) -> Array:
	ready()
	_forget()
	kept = ""
	var result := []
	var places := {}
	for each: Dictionary in found if _at_home() else []:
		if each.can:
			if not places.has(each.path):
				places[each.path] = []
			places[each.path].append(each)
	# Les anciennes instances changent d'adresse en venant : le bureau en dernier.
	var bureau := Instances.bureau()
	if places.has(bureau):
		var its: Array = places[bureau]
		places.erase(bureau)
		places[bureau] = its
	var state := {"done": 0, "all": places.size() * 3, "number": 0, "places": []}
	for path: String in places:
		state.number += 1
		result.append_array(_fix_place(path, places[path], state, _step.bind(state, progress)))
	_forget()
	return result

# Ce qui était demandé, puis ce que la réparation elle-même a découvert (une instance retrouvée a peut-être une liste abîmée). Une panne vue au premier regard
# sans être demandée (passed) reste telle quelle.
static func _fix_place(path: String, wanted: Array, state: Dictionary, step: Callable) -> Array:
	step.call(wanted[0].where)
	var all := {}
	for each: Dictionary in wanted:
		all[each.id] = each
	var wrong := ""
	# Déjà essayées, ou vues au premier regard sans être demandées : ce qui n'allait pas. "did" : toutes leurs étapes ont réussi.
	var passed := {}
	var did := {}
	for turn in range(ROUNDS):
		var hold := {}
		wrong = _take(path, hold)
		if not wrong.is_empty():
			break
		var place := _place(path)
		var todo := []
		for each: Dictionary in _look_again(place):
			if each.can and passed.get(each.id) != each.words:
				passed[each.id] = each.words
				if turn > 0 or all.has(each.id):
					todo.append(each)
					all[each.id] = each
					did.erase(each.id)
		# Un monde qui retrouve son nom change tout le reste (sa ligne, ses copies) : lui d'abord, le reste au tour d'après.
		var names := todo.filter(func(each: Dictionary) -> bool: return each.phase == NAMES)
		if not names.is_empty():
			for each: Dictionary in todo:
				if each.phase != NAMES:
					passed.erase(each.id)
			todo = names
		if not todo.is_empty() and not stopping:
			var saved := {}
			wrong = _keep(place, todo, state, saved)
			# Une ligne arrive dans sa liste avant de partir de l'autre : arrêté entre les deux, le monde est encore dans une liste.
			todo.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.phase < b.phase or (a.phase == b.phase and a.get("goes", []).is_empty() and not b.get("goes", []).is_empty()))
			for each: Dictionary in todo:
				if wrong.is_empty() and not stopping:
					_say("now", each)
				for one: Dictionary in each.steps:
					if wrong.is_empty():
						wrong = STOPPED if stopping else _run(place, one, hold, saved)
						# Elle-même a retrouvé son nom : la suite se regarde là.
						if wrong.is_empty() and one.do == "name" and one.folder == path:
							path = one.to
				if wrong.is_empty():
					did[each.id] = true
					_say("done", each)
		_give_back(hold)
		step.call(wanted[0].where)
		if todo.is_empty() or stopping or not wrong.is_empty():
			break
	if stopping:
		wrong = STOPPED
	# « Réparé » : tout a été fait, et ça ne se voit plus. Une panne qui a disparu toute seule, derrière un fichier tenu par exemple, ne compte pas.
	var left := {}
	for each: Dictionary in _look_again(_place(path)):
		left[each.id] = true
		if wrong.is_empty() and each.id.get_slice("|", 1) in ["held", "open", "newer"]:
			wrong = each.words + " " + each.why
	return all.values().map(func(each: Dictionary) -> Dictionary:
		var done: bool = did.has(each.id) and not left.has(each.id)
		var why: String = wrong if not wrong.is_empty() else (NOT_DONE if left.has(each.id) else CHANGED)
		return {"id": each.id, "kind": each.kind, "path": each.path, "there": path, "where": each.where, "words": each.words, "why": each.why if done else why, "done": done})

# Ce qu'il faut réparer avec ces lignes de found (wanted) pour ne jamais faire une moitié : d'autres lignes de found, dans son ordre ; [] : rien de plus.
static func needed(found: Array, wanted: Array) -> Array:
	var asked := {}
	for each: Dictionary in wanted:
		asked[each.id] = true
	var more := {}
	var left := wanted.duplicate()
	while not left.is_empty():
		var one: Dictionary = left.pop_back()
		for other: Dictionary in found:
			if other.can and other.path == one.path and not asked.has(other.id) and _needs(one, other):
				asked[other.id] = true
				more[other.id] = true
				left.append(other)
	return found.filter(func(each: Dictionary) -> bool: return more.has(each.id))

static func _needs(one: Dictionary, other: Dictionary) -> bool:
	var kind: String = other.id.get_slice("|", 1)
	# Sa fiche dit dans quelle version elle est : tout le reste en dépend.
	if kind == "note":
		return true
	match one.id.get_slice("|", 1):
		"list":
			# Un monde y revient d'après sa fiche, et là où il est. Une ligne n'en part que si l'autre liste la reçoit.
			return (kind in OF_WORLDS and _list_of(other) == _list_of(one)) or (kind == "list" and _list_of(other) in one.get("goes", []))
		"arrange", "update":
			if one.id.ends_with("|settings"):
				return kind == "settings"
			# Tous les mondes changent de place : chacun doit être lisible, et là.
			return one.id.get_slice("|", 2) in ["", "worlds", "copies"] and (kind in OF_WORLDS + ["list", "subfolders", "folder", "plan", "arrange"] or (kind == "update" and other.id.get_slice("|", 2) in ["worlds", "copies"]))
	return one.id.get_slice("|", 1) in OF_WORLDS and kind == "list" and not _list_of(one).is_empty() and _list_of(other) == _list_of(one)

const OF_WORLDS := ["hidden", "misplaced", "restore", "empty", "base"]

# La liste de mondes dont parle ce problème (worlds.json…) ; "" : aucune, ou de vrais dossiers.
static func _list_of(each: Dictionary) -> String:
	var about: String = each.id.get_slice("|", 2)
	for step: Dictionary in each.steps:
		if step.do == "move":
			about = step.to.trim_prefix(_data(each.path) + "/")
	for file: String in Instances.LISTS:
		if about == file or about.begins_with(file + "/") or about.begins_with(Instances.LISTS[file] + "/"):
			return file
	return ""

# Bon à savoir, sans être une panne : [{"where", "words"}]. Ce que le jeu a rangé tout seul (file_rules.gd : tidied), le plus récent d'abord ; et ce qui a l'air mal
# rangé dans le dossier OrbMeka, mais ne l'est pas.
static func notes() -> Array:
	var result := []
	if not _at_home():
		return result
	if not Instances._versions_beside(Instances.common.path_join("launcher")).is_empty():
		result.append({"where": Instances.MAIN, "words": "Ses versions du jeu sont directement dans « launcher » : c'est normal ici, les anciennes versions les y cherchent."})
	var groups := {}
	for line: Dictionary in _still(Rules.tidied):
		groups.get_or_add("%s|%s|%s" % [line.get("ou", ""), line.regle, str(line.get("date", "")).left(16)], []).append(line)
	for lines: Array in groups.values():
		var place := str(lines[0].get("ou", ""))
		var ways := ["de", "vers"].map(func(key: String) -> String: return _together(lines.map(func(line: Dictionary) -> String: return _from_place(str(line.get(key, "")), place))))
		var date := str(lines[0].get("date", ""))
		var said: String = "Le %s/%s/%s à %sh%s" % [date.substr(8, 2), date.substr(5, 2), date.left(4), date.substr(11, 2), date.substr(14, 2)] if date.length() >= 16 else "Un jour"
		result.append({"where": Instances.BUREAU if place.is_empty() else place,
			"words": "%s, OrbMeka a rangé %s%s." % [said, THINGS.get(lines[0].regle, "des fichiers"), ", dans « %s »" % ways[0] if ways[0] == ways[1] else " : de « %s » à « %s »" % ways]})
	return result

# « OrbMeka-bureau/instances/Test/parametres/video.json » → « parametres/video.json », pour l'instance Test.
static func _from_place(path: String, place: String) -> String:
	var at := path.find("/" + place + "/") if not place.is_empty() else -1
	return path.substr(at + place.length() + 2) if at >= 0 else path

# Le dossier qui les contient toutes ; une seule : elle-même.
static func _together(paths: Array) -> String:
	var result: String = paths[0]
	while not paths.all(func(path: String) -> bool: return path == result or path.begins_with(result + "/")) and result.contains("/"):
		result = result.get_base_dir()
	return result

static func _look_again(place: Dictionary) -> Array:
	var out := []
	_forget()
	if place.bureau:
		_look_bureau(place, out)
		return out
	_open_up(place, out)
	if not place.skip:
		_look_at(place, out, func(_words: String) -> void: pass)
	return out

# Personne d'autre n'y touche pendant la réparation (world_layout.gd : _alone), pas même un autre « Réparer » dans le dossier OrbMeka. hold.file : à rendre.
static func _take(path: String, hold: Dictionary) -> String:
	_forget()
	# Seulement des changements de nom : Windows les refuse à ce qu'un programme utilise.
	if path == Instances.bureau():
		return ""
	if not path.is_empty() and not DirAccess.dir_exists_absolute(path):
		return "Son dossier n'est plus là."
	# Caché, ou un simple dossier : rien ne s'y écrit. Ouvert ailleurs, Windows refuse de le renommer.
	if not path.is_empty() and (_is_hidden(path) or not _is_one(path)):
		return ""
	# Rangée autrement depuis le regard, ou sa fiche est tenue : pas même un dossier n'y est créé.
	var out := []
	if not path.is_empty() and not _read_note(_place(path), out):
		return out[0].words + " " + out[0].why
	var folder := _data(path).path_join("launcher")
	hold.file = Files.hold(folder, Folders.TURN_FILE)
	if hold.file == null:
		return "Impossible d'écrire dans son dossier."
	if Files.held(folder, Folders.TURN_FILE) or Files.held(folder, Folders.OPEN_FILE) or _in_use(_place(path)):
		_give_back(hold)
		return (OTHER if path.is_empty() else BUSY) + " " + CLOSE_IT
	return ""

static func _give_back(hold: Dictionary) -> void:
	if hold.get("file") != null:
		Files.release(hold.file)
	hold.erase("file")

# Tout ce qu'une étape peut changer, tel que c'est maintenant : {adresse: empreinte, "" : absent, TAKEN : tenu}. null : tout n'est pas visible d'ici, elle ne se
# fait pas.
static func _state_of(place: Dictionary, step: Dictionary) -> Variant:
	var files := {}
	match step.do:
		"name":
			# Son nom seul ; et, dans sa fiche, la marque d'une deuxième « Mon jeu ».
			if _is_link(step.folder) or Folders.too_deep(step.to, Folders.DEEPEST):
				return null
			for folder: String in step.marked:
				for end: String in ["", ".tmp"]:
					files[folder.path_join(Instances.NOTE) + end] = true
		"move":
			# Un seul changement de nom, qui ne change rien de ce qu'il y a dedans : seulement ce qui l'a fait reconnaître, et la marque.
			if _is_link(step.folder) or not _fits(step):
				return null
			if not step.sign.is_empty():
				files[step.sign] = true
			for folder: String in step.marked:
				files[folder.path_join(Instances.NOTE) + ".tmp"] = true
		"update":
			match step.rule:
				"settings":
					# Par le lien de l'instance, comme les autres étapes : le même fichier sous deux adresses aurait l'air d'avoir changé.
					for item: Dictionary in step.items:
						for file: String in [item.from, item.to]:
							files[place.data + file.trim_prefix(place.path)] = true
				"copies", "worlds":
					return _state_of(place, {"do": "arrange"})
				# Des dossiers entiers changent de nom ; les versions du jeu se retéléchargent.
				"instances", "found", "versions":
					pass
				_:
					return null
		"put":
			# Le .tmp aussi : le jeu écrira par-dessus à son prochain enregistrement.
			for end: String in ["", ".tmp", DRAFT]:
				files[step.to + end] = true
		"recover", "back":
			var root: String = step.root if step.has("root") else step.copy.get_base_dir()
			if _is_link(step.folder):
				return null
			files[root.path_join(Folders.COPIES_NOTE)] = true
			var parts: Array = (CUT + [_catalog.Copies.BACK]).map(func(name: String) -> String: return root.path_join(name))
			for name: String in Folders.names_in(step.folder) + Folders.names_in(step.folder, true):
				if name != Folders.COPIES_INSIDE:
					parts.append(step.folder.path_join(name))
			if not parts.all(_files_under.bind(files)):
				return null
		"arrange":
			# Le rangement copie lui-même chaque monde avant de le déplacer (Copies.protect).
			for name: String in Instances.LISTS.keys() + [SUB_FOLDERS, Folders.PLAN]:
				files[place.data.path_join(name)] = true
				files[place.data.path_join(name) + ".tmp"] = true
			for folder: String in [Folders.worlds_root(place.data)] + place.folders.map(func(each: Dictionary) -> String: return each.folder):
				files[folder.path_join(Folders.NOTE)] = true
			for home: Dictionary in place.homes.values():
				files[home.root.path_join(Folders.COPIES_NOTE)] = true
		_:
			return null
	for file: String in files:
		files[file] = _print_of(file)
	return files

static func _print_of(file: String) -> String:
	if not FileAccess.file_exists(file):
		return ""
	return TAKEN if Files.open_read(file) == null else FileAccess.get_md5(file)

# Tous les fichiers sous cette adresse. Faux : on ne les voit pas tous (raccourci de Windows, adresse trop longue).
static func _files_under(path: String, files: Dictionary) -> bool:
	if FileAccess.file_exists(path):
		files[path] = true
		return true
	if not DirAccess.dir_exists_absolute(path):
		return true
	var dir := DirAccess.open(path)
	if dir == null or Folders.too_deep(path, Folders.DEEPEST):
		return false
	var names := Folders.names_in(path) + Folders.names_in(path, true)
	return names.all(func(name: String) -> bool: return not dir.is_link(name) and _files_under(path.path_join(name), files))

# Une étape, seulement si rien n'a bougé depuis le regard : tout ce qu'elle change a alors sa copie (saved).
static func _run(place: Dictionary, step: Dictionary, hold: Dictionary, saved: Dictionary) -> String:
	if stop_before.is_valid() and stop_before.call(step):
		return STOPPED
	var now: Variant = _state_of(place, step)
	if now == null or (step.before.keys() + now.keys()).any(func(file: String) -> bool: return now.get(file, "") != saved.get(file, "")):
		return CHANGED
	if _is_played(place, step):
		return (OTHER if place.main else BUSY) + " " + CLOSE_IT
	var wrong := _do(place, step, hold)
	# La suivante part de là.
	for file: String in step.before.keys() + now.keys():
		saved[file] = ""
	var after: Variant = _state_of(place, step)
	if after != null:
		saved.merge(after, true)
	return wrong

# Le jeu vient peut-être de s'ouvrir là : demandé juste avant chaque changement (0.1.3.9 : OrbMeka Bureau n'est dans aucune instance, rien d'autre ne l'arrête). Une
# instance mal placée se regarde elle-même.
static func _is_played(place: Dictionary, step: Dictionary) -> bool:
	var data: String = _data(step.folder) if step.do == "move" and step.what == "instance" else ("" if place.bureau else place.data)
	return not data.is_empty() and Files.held(data.path_join("launcher"), Folders.OPEN_FILE)

static func _do(place: Dictionary, step: Dictionary, hold: Dictionary) -> String:
	match step.do:
		"name":
			return _name(step)
		"move":
			Files.make_dirs(step.to.get_base_dir())
			var wrong := _name(step)
			Folders.forget_copies(place.data)
			# Son programme prend le nom qu'il a là-bas : d'un double-clic, il n'ouvre jamais d'autres mondes.
			if wrong.is_empty() and step.what == "version":
				Instances._settle_versions(place.path)
			return wrong
		"update":
			# Le rangement des mondes réserve l'instance lui-même.
			if step.rule in ["copies", "worlds"]:
				_give_back(hold)
				Folders.forget_copies(place.data)
			for item: Dictionary in step.items:
				if not Rules.move(item):
					return Rules.last_error
			return ""
		"put":
			return _put(step)
		"recover":
			Folders.forget_copies(place.data)
			var done: bool = _catalog.Copies.recover(step.folder, step.root)
			Folders.forget_copies(place.data)
			return "" if done else USED
		"back":
			# Le jeu la prépare à côté, puis la met en place : arrêtée en route, elle se finit (« recover »).
			return "" if _catalog.Copies._put_back(step.folder, step.copy.get_file(), step.item, step.copy) else USED
		"arrange":
			# Elle réserve l'instance elle-même.
			_give_back(hold)
			return "" if Instances.arrange_worlds(place.path, step.version) else Instances.last_error
	return NOT_KEPT

# Un dossier retrouve d'un coup un nom que le jeu voit, ou rien ne change. Jamais deux « Mon jeu » (trash_bin.gd) : s'il y en a une autre, celle-ci perd sa marque.
static func _name(step: Dictionary) -> String:
	if _is_there(step.to) or not _is_there(step.folder):
		return CHANGED
	var notes := {}
	if not step.marked.is_empty() and not Instances.default_instance().is_empty():
		for folder: String in step.marked.filter(Instances._is_marked):
			var file: String = folder.path_join(Instances.NOTE)
			notes[folder] = Files.text_of(file) if _peek(file).state == WELL else ""
	var done: bool = notes.keys().all(Instances._unmark) and DirAccess.rename_absolute(step.folder, step.to) == OK
	if not done:
		# Une fiche abîmée, elle, reste refaite.
		for folder: String in notes:
			if not notes[folder].is_empty():
				_put({"to": folder.path_join(Instances.NOTE), "text": notes[folder]})
	return "" if done else USED

static func _is_there(path: String) -> bool:
	return DirAccess.dir_exists_absolute(path) or FileAccess.file_exists(path)

# Tout ce qu'il contient se voit d'ici, et se verra encore là-bas. Une instance, elle, s'ouvre par son lien : seule sa propre adresse compte.
static func _fits(step: Dictionary) -> bool:
	if step.what == "instance":
		return Folders.wide(step.to) <= Instances.MOST
	var files := {}
	var more := Folders.wide(step.to) - Folders.wide(step.folder)
	return _files_under(step.folder, files) and files.keys().all(func(file: String) -> bool: return Folders.wide(file) + more <= Folders.DEEPEST)

# D'abord à côté, relu, puis à sa place.
static func _put(step: Dictionary) -> String:
	var draft: String = step.to + DRAFT
	# Un monde parti ailleurs ne revient pas ici, vide.
	if not DirAccess.dir_exists_absolute(step.to.get_base_dir()):
		return CHANGED
	var wrong := ""
	if step.has("from"):
		if step.from != draft and (DirAccess.copy_absolute(step.from, draft) != OK or FileAccess.get_md5(draft) != FileAccess.get_md5(step.from)):
			wrong = USED
	else:
		var file := FileAccess.open(draft, FileAccess.WRITE)
		if file == null:
			return USED
		file.store_string(step.text)
		file.flush()
		file.close()
		if FileAccess.get_file_as_bytes(draft) != step.text.to_utf8_buffer():
			wrong = NO_ROOM % _size_text(MARGIN)
	if not wrong.is_empty():
		DirAccess.remove_absolute(draft)
		return wrong
	var done := Files.replace(draft, step.to)
	# Un brouillon resté là passerait, plus tard, pour le dernier enregistrement. Seul à avoir encore ce fichier, il reste.
	if FileAccess.file_exists(draft) and FileAccess.file_exists(step.to) and (done or step.get("from") != draft):
		DirAccess.remove_absolute(draft)
	return "" if done else USED

# --- Une copie de tout, avant ---

# Chaque fichier qu'une étape peut changer, dans Instances.ASIDE/<date>/<numéro de l'endroit>/, à la même adresse que chez lui. saved : tels qu'ils étaient
# au regard. Un seul sans copie exacte, et rien n'est réparé.
static func _keep(place: Dictionary, todo: Array, state: Dictionary, saved: Dictionary) -> String:
	var size := MARGIN
	for each: Dictionary in todo:
		for step: Dictionary in each.steps:
			if not step.get("before") is Dictionary:
				return NOT_KEPT
			saved.merge(step.before)
			if step.has("text"):
				size += step.text.length() * 2
			elif step.has("from"):
				size += maxi(FileAccess.get_size(step.from), 0)
			elif step.do == "back":
				size += _catalog.Store.folder_size(step.copy)
			elif step.do == "arrange" or step.get("rule") == "worlds":
				for name: String in Instances.LISTS.values():
					size += _catalog.Store.folder_size(place.data.path_join(name))
	var files := saved.keys().filter(func(file: String) -> bool: return not saved[file].is_empty())
	for file: String in files:
		if saved[file] == TAKEN:
			return USED
		if _inside(place, file).is_empty():
			return NOT_KEPT
		size += maxi(FileAccess.get_size(file), 0)
	var home := Instances.common.get_base_dir().path_join(Instances.ASIDE)
	DirAccess.make_dir_recursive_absolute(home)
	var space := _space(home)
	if space > 0 and space < size:
		return NO_ROOM % _size_text(size - space)
	if files.is_empty():
		return ""
	if kept.is_empty():
		kept = _new_folder(home)
		if kept.is_empty():
			return NOT_KEPT
	var line := "%d : %s (%s)" % [state.number, todo[0].where, (Instances.common if place.main else place.path).replace("/", "\\")]
	if not line in state.places:
		state.places.append(line)
	for file: String in files:
		if stopping:
			return STOPPED
		var inside := _inside(place, file)
		var to := kept.path_join(str(state.number)).path_join(inside)
		# Trop loin pour Windows : à part, et son adresse est dans le texte.
		if Folders.wide(to) + 5 > Folders.DEEPEST:
			to = kept.path_join(str(state.number)).path_join("adresses-longues").path_join(inside.md5_text().left(8) + "-" + file.get_file())
			state.places.append("    %s : %s" % [to.get_file(), inside.replace("/", "\\")])
		if not _keep_file(file, to, saved[file]):
			return CHANGED if _print_of(file) != saved[file] else NOT_KEPT
	_write_readme(state.places)
	return ""

# Son adresse dans cet endroit : instance.json vient par le vrai chemin, le reste par le lien. "" : il n'y est pas, personne n'y touche.
static func _inside(place: Dictionary, file: String) -> String:
	for root: String in [place.data, place.path]:
		var inside := file.trim_prefix(root + "/")
		if not root.is_empty() and inside != file and inside.simplify_path() == inside and not inside.begins_with(".."):
			return inside
	return ""

# Un dossier tout neuf : un autre programme peut en faire un à la même minute.
static func _new_folder(home: String) -> String:
	var date := Time.get_datetime_string_from_system()
	var wanted := home.path_join("%s %sh%s" % [date.left(10), date.substr(11, 2), date.substr(14, 2)])
	for number in range(1, 100):
		var free := wanted if number == 1 else "%s (%d)" % [wanted, number]
		if DirAccess.make_dir_absolute(free) == OK:
			return free
	return ""

static func _space(folder: String) -> int:
	if free_space.is_valid():
		return free_space.call()
	var dir := DirAccess.open(folder)
	return dir.get_space_left() if dir != null else 0

# Relue avant d'y croire (wanted : son empreinte). Déjà copié au tour d'avant : le premier est le bon, celui-ci va à côté.
static func _keep_file(file: String, to: String, wanted: String) -> bool:
	var target := to
	var number := 2
	while FileAccess.file_exists(target):
		if FileAccess.get_md5(target) == wanted:
			return true
		target = "%s (%d)" % [to, number]
		number += 1
	Files.make_dirs(target.get_base_dir())
	return DirAccess.copy_absolute(file, target) == OK and FileAccess.get_md5(target) == wanted

static func _write_readme(places: Array) -> void:
	var file := FileAccess.open(kept.path_join(README), FileAccess.WRITE)
	if file != null:
		file.store_string("\r\n".join(["Ce dossier a été fait par « Réparer », dans OrbMeka Bureau.", "Il garde chaque fichier tel qu'il était juste avant d'être réparé : rien n'a été effacé.", "",
			"Un numéro par endroit :"] + places + ["", "Si tout va bien dans le jeu, ce dossier peut être supprimé.", ""]))
		file.close()
