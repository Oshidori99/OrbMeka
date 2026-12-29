extends RefCounted
# Le gardien d'OrbMeka Bureau (0.1.3.9, #237) : pendant une partie, le bureau peut être fermé. Le même programme, sans fenêtre (« --gardien <numéro du jeu> »), attend
# alors qu'elle finisse, puis fait ce que fait le launcher au retour (launcher_page.gd : read_return) : les mondes à leur place, la note relue. Il rouvre le bureau s'il
# y a une question, un échec, un plantage (0.1.3.10), ou si le joueur le veut (« Revenir à OrbMeka Bureau quand je quitte le jeu »), puis il s'arrête, toujours.
# Tant qu'on joue, il ne charge rien et n'écrit rien : c'est un moteur vide qui regarde un fichier par seconde. Coupé n'importe quand, rien n'est perdu : la note
# reste, et le prochain bureau, ou le prochain jeu, la lit.
const Desk = preload("res://scripts/launcher/desk.gd")
const Files = preload("res://scripts/launcher/safe_files.gd")
# Lus une fois la partie finie seulement.
const INSTANCES := "res://scripts/launcher/instances.gd"
const PAGE := "res://scripts/launcher/launcher_page.gd"
const COPIES := "res://scripts/world/world_copies.gd"
const OPTIONS := "res://scripts/launcher/desk_options.gd"
const VERSIONS := "res://scripts/launcher/desk_versions.gd"
const CRASHES := "res://scripts/launcher/crash_report.gd"
# Les mêmes noms que là-bas, écrits ici pour ne pas les charger (tests/gardien_test.gd les compare).
const DATA := "Godot/app_userdata/OrbMeka"
const LINKS := "launcher/liens"
const OPEN_FILE := "ouverte"
const DESK_SIGN := "ouvert"
const FINISHES := "finit"
const WAITS := "attend"
const NOTES := ["partie-en-cours.json", "retour-en-cours.json", "retour.json"]
# Après « --retour » : la partie était dans le dossier OrbMeka, que le bureau ne choisit jamais tout seul en s'ouvrant (lead).
const OLD_GAMES := "anciennes"
# Sans signe (une version du jeu d'avant la 0.1.3.4), il faut demander à Windows si elle joue encore : de plus en plus rarement, en secondes.
const RARELY := 30
# Toutes les tant de secondes : un signe que Windows empêche d'effacer n'est pas une partie sans fin.
const CHECK := 600
# Le bureau qui vient de le lancer a ce temps pour se fermer ; et celui qui finit encore un travail, celui-ci.
const CLOSING_S := 5
const FINISHING_S := 600
# Un programme tout neuf, qu'un antivirus lit encore, a celui-ci pour s'ouvrir.
const OPENING_S := 60

# Ce qui se lance ; les essais donnent le leur. engine : avant « -- », rien pour le programme exporté ; dans l'éditeur (Desk.TRY), le projet et la scène du bureau.
static var program := OS.get_executable_path()
static var engine: Array = ["--path", ProjectSettings.globalize_path("res://"), "res://scenes/desk.tscn"] if OS.has_feature("editor") else []
# La date de ce programme quand il commence à garder.
static var _made := 0

# Depuis le bureau, juste avant qu'il se ferme. pid : le jeu qu'il a lancé. Rend le numéro du gardien, ou -1 : le bureau doit alors rester ouvert.
static func start(pid: int) -> int:
	return _open([Desk.GUARD, str(pid)], ["--headless"])

static func _open(words: Array, more := []) -> int:
	return load(INSTANCES).run_desk(program, words + ([Desk.TRY] if Desk.asked(Desk.TRY) else []), more + engine)

# À attendre (desk_door.gd) ; le programme s'arrête ensuite.
static func run(tree: SceneTree) -> void:
	var common := _common()
	var pid := Desk.given(Desk.GUARD).to_int()
	var place := "" if common.is_empty() or pid <= 0 else _place_of(common, pid)
	# Déjà fini et relu par un autre, ou un numéro qui ne dit rien : rien à garder.
	if place.is_empty():
		return
	# Une image par seconde : il dort presque tout le temps.
	Engine.max_fps = 1
	_made = FileAccess.get_modified_time(program)
	pid = await _over(tree, place, pid)
	if pid <= 0 or not (_replaced() or await _desk_gone(tree, common)):
		return
	if _replaced():
		await _pass_on(tree, pid)
	else:
		_finish(common, place, pid)

# Une version plus récente d'OrbMeka Bureau, ouverte pendant la partie, a pris sa place (desk_versions.gd : _take_place) : il ne peut plus lire ses propres scripts.
static func _replaced() -> bool:
	var now := FileAccess.get_modified_time(program)
	return now > 0 and _made > 0 and now != _made

# Elle garde à sa place, avec les mêmes mots. Rien d'autre ne se charge plus ici, pas même Instances.run_desk.
static func _pass_on(tree: SceneTree, pid: int) -> void:
	var words := Array(Desk.words)
	words[words.find(Desk.GUARD) + 1] = str(pid)
	for time in range(OPENING_S):
		if OS.create_process(program, PackedStringArray(["--headless"] + engine + ["--"] + words)) > 0:
			return
		await _rest(tree, 1)

# Le même calcul que le bureau (Instances._begin_desk). "" : on ne sait pas où regarder.
static func _common() -> String:
	var home := (Desk.given(Desk.SANDBOX) if Desk.asked(Desk.SANDBOX) else OS.get_environment("APPDATA")).replace("\\", "/")
	return home.path_join(DATA) if home.is_absolute_path() and DirAccess.dir_exists_absolute(home) else ""

# Le dossier « launcher » où ce programme joue : celui du dossier OrbMeka, ou d'une instance, par son lien. "" : nulle part.
static func _place_of(common: String, pid: int) -> String:
	var places := [common.path_join("launcher")]
	var links := common.path_join(LINKS)
	for name in DirAccess.get_directories_at(links) if DirAccess.dir_exists_absolute(links) else PackedStringArray():
		places.append(links.path_join(name).path_join(DATA).path_join("launcher"))
	for place: String in places:
		if pid in _noted(place) or FileAccess.file_exists(place.path_join(_sign(pid))):
			return place
	return ""

static func _sign(pid: int) -> String:
	return "%s-%d.txt" % [OPEN_FILE, pid]

# Vrai : ce programme tient son signe. Windows ne laisse pas effacer un fichier ouvert ; celui d'un programme arrêté s'en va.
static func _holds(place: String, pid: int) -> bool:
	var path := place.path_join(_sign(pid))
	return FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK and FileAccess.file_exists(path)

# Les programmes que les notes du retour disent en train de jouer là.
static func _noted(place: String) -> Array:
	var result := []
	for name: String in NOTES:
		var note: Variant = JSON.parse_string(Files.text_of(place.path_join(name))) if FileAccess.file_exists(place.path_join(name)) else null
		if note is Dictionary and int(note.get("programme", 0)) > 0:
			result.append(int(note.programme))
	return result

static func _rest(tree: SceneTree, seconds: int) -> void:
	for time in range(seconds):
		await tree.process_frame

# Attend la fin de la partie, ou que ce programme soit remplacé (_replaced). Rend le programme qui vient de finir : à lui de faire la suite ; 0 : une autre fenêtre du jeu
# est là, et la fait elle-même, ou plus rien n'est sûr.
static func _over(tree: SceneTree, place: String, pid: int) -> int:
	var seen := false
	var sure := false
	var pause := 1
	var turns := 0
	while true:
		if _replaced():
			return pid
		if _holds(place, pid):
			seen = true
			sure = false
			pause = 1
			turns += 1
			if turns % CHECK == 0 and not (Files.can_write(place) and _plays(place)):
				return 0
			await _rest(tree, 1)
			continue
		# Le launcher d'une ancienne version du jeu peut en ouvrir une autre avant de se fermer : c'est elle qui compte alors.
		var others := _noted(place).filter(func(each: int) -> bool: return each != pid)
		if not others.is_empty() and _holds(place, others[0]):
			pid = others[0]
			continue
		if Files.held(place, OPEN_FILE):
			return 0
		if _plays(place):
			sure = false
			await _rest(tree, pause)
			pause = mini(pause * 2, RARELY)
		elif seen or sure:
			return pid
		else:
			# Aucun signe : une seule réponse de Windows ne suffit pas pour toucher à ses mondes.
			sure = true
			await _rest(tree, 2)
	return 0

# Demandé à Windows : l'un des programmes notés tourne encore (bien plus lourd que le signe).
static func _plays(place: String) -> bool:
	var copies: GDScript = load(COPIES)
	return NOTES.any(func(name: String) -> bool: return FileAccess.file_exists(place.path_join(name)) and copies.still_open(place.path_join(name)))

static func _programs(common: String) -> String:
	return common.get_base_dir().path_join(Desk.PLACE)

# Faux : un bureau est ouvert, et fait le travail lui-même. Celui qui se ferme, ou qui finit quelque chose fenêtre réduite, ne le fera plus : il est attendu.
static func _desk_gone(tree: SceneTree, common: String) -> bool:
	var stays := 0
	for second in range(FINISHING_S):
		if not Files.held(_programs(common), DESK_SIGN):
			return true
		# Deux fois de suite : un bureau qui a fini lâche ce signe-là juste avant l'autre.
		stays = 0 if second < CLOSING_S or Files.held(_programs(common), FINISHES) else stays + 1
		if stays > 1:
			return false
		await _rest(tree, 1)
	return false

# Le travail du retour, puis le bureau s'il le faut.
static func _finish(common: String, place: String, pid: int) -> void:
	# D'abord ce signe : un bureau qui s'ouvre maintenant attend, au lieu de dire qu'un autre est ouvert.
	var sign := Files.hold(_programs(common), FINISHES)
	var instances: GDScript = load(INSTANCES)
	instances.begin()
	# Ouvert à l'instant par le joueur, il s'en charge ; ou ses dossiers sont d'une version plus récente : ne rien toucher.
	if not instances.on():
		Files.release(sign)
		return
	var opens := true
	var words := []
	# « Attention », avant de ranger autrement ses dossiers : c'est au joueur de répondre, dans le bureau. La note attend.
	if not instances.waiting:
		var path := ""
		for each: String in instances._all():
			if instances._link_of(each).path_join("launcher") == place:
				path = each
		var seen := _read(instances, path) if not path.is_empty() or place == common.path_join("launcher") else {"open": false, "stay": false}
		# On joue de nouveau là : celui qui a lancé cette partie s'occupe de la suite.
		opens = not seen.open
		if seen.stay and path.is_empty():
			words = [Desk.BACK, OLD_GAMES]
		elif seen.stay:
			words = [Desk.BACK]
			# Le bureau s'ouvre sur l'instance où est la question.
			instances.choose(path)
	# Le jeu s'est arrêté d'un coup (0.1.3.10, #313) : le bureau s'ouvre même si le joueur préfère ne pas y revenir, et montre son rapport.
	var crashed: bool = not load(CRASHES).waiting(pid).is_empty()
	opens = opens and (crashed or not words.is_empty() or bool(load(OPTIONS).read(load(OPTIONS).RETURNS, true)))
	instances.leave_desk()
	# Un bureau attend déjà, ou vient de s'ouvrir : jamais deux.
	opens = opens and not Files.held(_programs(common), WAITS) and not instances.desk_open()
	Files.release(sign)
	if opens:
		if bool(load(OPTIONS).read(load(OPTIONS).ASKS, false)):
			OS.unset_environment(Desk.ENTERED)
		# La version d'où l'on a joué revient, même si une plus récente est là (desk_versions.gd : door).
		_open(words if not words.is_empty() else [load(VERSIONS).AFTER_GAME])

# Dans l'instance où l'on a joué, sans la choisir : {"open": on y joue de nouveau, "stay": une question pour le joueur, ou un échec à lui dire}.
static func _read(instances: GDScript, path: String) -> Dictionary:
	var copies: GDScript = load(COPIES)
	instances.chosen = path
	instances._note_return()
	var index: String = instances.index_of(path)
	if index.is_empty():
		return {"open": false, "stay": true}
	var result: Dictionary = load(PAGE).read_return(index, func(note: String) -> bool: return copies.still_open(note))
	var asks: bool = copies.pending().any(func(choice: Dictionary) -> bool: return not copies.find(index, choice.id).is_empty())
	return {"open": result.open, "stay": not result.open and (asks or not result.wrong.is_empty())}

# Dans le bureau ouvert avec « --retour » (start_screen.gd), juste après Instances.begin : la question est chez les anciennes versions du jeu.
static func lead() -> void:
	if Desk.given(Desk.BACK) == OLD_GAMES:
		load(INSTANCES).choose("")
