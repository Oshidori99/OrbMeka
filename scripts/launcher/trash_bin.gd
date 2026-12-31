extends RefCounted
# La Poubelle du bureau (0.1.3.6, #444, demande de l'utilisateur) : les instances supprimées, et les mondes supprimés d'une instance. Elle remplace la
# corbeille de Windows. Jamais un monde du Web, jamais une version du jeu (elle se retélécharge). Un monde des « Anciennes versions du jeu » (dossier OrbMeka) :
# seulement par put_old_world (0.1.3.11, #492).
# - OrbMeka-bureau/applications/poubelle/ : FOLDER/<numéro>/, et ses jours (SETTINGS). À côté des instances, donc sur le même disque : jeter et
#   remettre ne font que changer un nom. Dans un numéro : la chose sous son nom, sa note (NOTE), et les copies de sécurité d'un monde (COPIES).
# - La note : {"genre", "nom", "dossier": son nom ici, "date": jetée quand (heure universelle, en secondes), "cle": pour ne jamais prendre une chose pour
#   une autre arrivée depuis sous le même numéro, "vient_de": l'instance (la sienne, ou celle du monde) à partir de Instances.root, "creation": celle de
#   l'instance, "version", "dans": le dossier du monde dans mondes/, "id", "ligne": tout ce que le jeu savait du monde, "copies": le nom de leur dossier
#   dans copie-des-mondes/, "etat", "vers": où elle repart, "taille", "annonce": quand son effacement a été annoncé, "annonce_sue": pareil,
#   écrit seulement par un programme qui connaît les joueurs}.
# - Un monde des « Anciennes versions du jeu » : sa note dit aussi « ancien », et ce qu'il faut pour le remettre dans sa liste (old_worlds.gd : look). Son "format" est 2 et il
#   est un dossier plus bas (OLD_HOME) : un OrbMeka Bureau d'avant la 0.3 ne le remettrait pas à sa place. Il y voit donc un dossier inconnu, à ce nom, qu'il ne sait ni
#   remettre ni effacer, même au bout des jours : seulement ouvrir dans l'explorateur.
# - Plusieurs joueurs (0.3, #271 ; players.gd) : chacun ne voit, ne reprend et n'efface que ce qui est à lui, ou à tous (_is_mine) ; des autres, seulement combien
#   (others). La note garde le numéro du joueur, « joueur » ("" : à tous) : son instance peut disparaître. Au bout des jours, tout s'efface, qui que
#   soit le joueur choisi, mais seulement une fois annoncé à celui à qui c'est (tidy).
# - Ce que le jeu y met (0.1.4, #521, #196, #488 ; 0.1.4.1, #460 ; put_save, put_brush, put_quality, put_person) : dans un dossier à part, GAME_FOLDER/<numéro>/, avec une note pareille. OrbMeka Bureau
#   0.3 ne regarde que FOLDER : il ne le montre pas, n'y touche pas. Jamais dans FOLDER : même un dossier plus bas (OLD_HOME), il y prendrait une sauvegarde de partie
#   pour un monde, et la remettrait en double. Ici, le nom d'une telle chose commence par GAME.
# Sécurité des mondes :
# - la note est écrite AVANT que la chose ne bouge ; coupé n'importe où, le disque dit où elle est, et tidy finit ou revient en arrière ;
# - rien ne s'efface tout seul le jour où c'est annoncé, ni sans une note qui se lit (_verdict) ;
# - effacer : d'abord un autre nom (ERASING), donc jamais une chose à moitié effacée dans la liste ; jamais à travers un lien, jamais ailleurs qu'ici.
# Rien du jeu ici : l'écran de départ s'en sert ; ce qui touche aux listes de mondes (world_copies.gd) n'est lu qu'au moment utile.
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Files = preload("res://scripts/launcher/safe_files.gd")
const Players = preload("res://scripts/launcher/players.gd")
const WORLD_COPIES := "res://scripts/world/world_copies.gd"
const KNOWN := "res://scripts/launcher/known_layout.gd"
# Lu seulement quand il sert : la Poubelle est chargée avant la première image.
const OLD := "res://scripts/launcher/old_worlds.gd"
const SETTINGS_FILES := "res://scripts/menus/settings_files.gd"
const PEOPLE := "res://scripts/menus/people.gd"
const FOLDER := "contenu"
const NOTE := ".poubelle.json"
const COPIES := ".copies"
const ERASING := ".efface-"
# Ce que montre un OrbMeka Bureau plus ancien.
const OLD_HOME := "OrbMeka Bureau 0.3 ou plus"
const OLD_FORMAT := 2
# Tenu par le programme qui touche à la Poubelle (safe_files.gd : hold).
const TURN := "occupee"
const INSTANCE := "instance"
const WORLD := "monde"
# Ce que le jeu y met, à part (GAME_FOLDER) : une sauvegarde de partie, un pinceau gardé, une qualité vidéo, une personne de « Mes réglages » (people.gd).
const GAME_FOLDER := "contenu-du-jeu"
const GAME := "jeu/"
const SAVE := "sauvegarde"
const BRUSH := "pinceau"
const QUALITY := "qualite"
const PERSON := "personne"
const GAME_KINDS := [SAVE, BRUSH, QUALITY, PERSON]
# Où sont les sauvegardes de partie, dans un dossier de données : <identifiant du monde>/<numéro>/.
const SAVES := "sauvegardes-de-partie"
const COMING := "en route"
const THERE := "là"
const LEAVING := "repart"
# Le réglage du joueur (Instances.own_settings) ; 0 : jamais.
const SETTINGS := "poubelle.json"
const DAYS_KEY := "jours"
const DAYS := 60
const DAY := 86400
# La Poubelle n'existait pas avant le 25.12.2026 : une date plus ancienne vient d'une horloge fausse.
const BORN := 1798156800
# Posés par Windows dans un dossier : ils n'empêchent rien.
const WINDOWS_FILES := ["desktop.ini", "thumbs.db"]

const GONE := "Ce n'est plus dans la Poubelle."
const TAKEN := "La Poubelle est utilisée par une autre fenêtre : réessayer dans un instant."
const NO_ROOM := "Impossible d'écrire dans la Poubelle : disque plein, antivirus ou droits du dossier. Rien n'a bougé."
const USED := "« %s » est utilisé par un autre programme : fermer le jeu et l'explorateur, puis réessayer."
const UNKNOWN := "Le jeu ne reconnaît pas ce dossier : le reprendre dans l'explorateur."
const OTHERS := "Autre chose est rangé avec : « %s ». L'enlever d'abord dans l'explorateur."
const LINKED := "Le dossier de la Poubelle est un lien vers un autre endroit : rien n'y est mis ni effacé."
const LATER := "« %s » est revenu. Le reste suivra au prochain départ d'OrbMeka (disque plein, ou fichier utilisé)."

static var last_error := ""
# Après restore : l'instance d'où vient ce monde n'est plus là, la page demande où le mettre.
static var needs_place := false
# Après restore : {"path": là où c'est revenu, "instance", "name"} ; un monde : aussi "inside", son dossier dans mondes/, et "only_copies" : lui n'était plus là.
static var landed := {}
# OrbMeka se ferme : un long effacement s'arrête là, le prochain départ le finit.
static var stopping := false
# Essais : secondes ajoutées à l'horloge.
static var clock := 0
# Un seul fil à la fois.
static var _turn := Mutex.new()
# Annoncé par ce programme-ci : il ne l'efface pas lui-même, même ouvert plusieurs jours.
static var _announced := {}

const NOT_YOURS := "C'est à un autre joueur : change de joueur d'abord."

static func on() -> bool:
	return Instances.on() and not Instances.root.is_empty()

# Ce dossier de données est une instance : ce que le joueur y supprime peut venir ici. Faux (Web, « Anciennes versions du jeu ») : supprimé pour de bon (0.1.4).
static func takes(data: String) -> bool:
	return on() and not _instance_at(data).is_empty()

static func folder() -> String:
	return Instances.own_settings("trash").path_join(FOLDER)

static func game_folder() -> String:
	return Instances.own_settings("trash").path_join(GAME_FOLDER)

# Le dossier d'une chose, d'après son nom ici ; ce nom sans GAME.
static func _place_of(name: String) -> String:
	return game_folder().path_join(_bare(name)) if name.begins_with(GAME) else folder().path_join(name)

static func _bare(name: String) -> String:
	return name.trim_prefix(GAME)

static func _now() -> int:
	return int(Time.get_unix_time_from_system()) + clock

static func _said(wrong: String) -> bool:
	last_error = wrong
	return wrong.is_empty()

# Un seul programme, et un seul fil, touche à la Poubelle : 1 s d'essais environ. action renvoie ce qui ne va pas, ou "".
static func _alone(action: Callable) -> String:
	if _is_link(folder()):
		return LINKED
	if Instances.bureau_too_new():
		return Instances.BUREAU_TOO_NEW
	_turn.lock()
	var wrong := TAKEN
	for time in range(20):
		var mine := Files.hold(folder(), TURN)
		var free := not Files.held(folder(), TURN)
		if free:
			wrong = action.call()
		Files.release(mine)
		if free:
			break
		OS.delay_msec(randi_range(20, 80))
	if wrong == TAKEN and not Files.can_write(folder()):
		wrong = Files.CLOSED % "la Poubelle"
	_turn.unlock()
	return wrong

# --- Mettre à la Poubelle ---

# Une instance entière. arrived(sa nouvelle adresse) : ce qui s'efface pour de bon (ses versions du jeu ; instances.gd : trash), seulement une fois qu'elle est ici ;
# refusée, elle garde tout (0.1.3.7, #470 : elle perdait ses versions du jeu, alors qu'elle ne bougeait pas).
static func put_instance(path: String, arrived := Callable()) -> bool:
	if not on() or not path.begins_with(Instances.root + "/") or not Instances.is_instance(path):
		return _said("Ce n'est pas une instance.")
	if path in [Instances.here, Instances.chosen]:
		return _said(Instances.INSIDE)
	if Instances.too_new(path) or Instances.held(path):
		return _said(Instances.last_error)
	var note := {"genre": INSTANCE, "nom": Instances.name_of(path), "vient_de": path.trim_prefix(Instances.root + "/"), "creation": _born(path), "version": Instances.version_of(path)}.merged(_whose(path))
	return _said(_alone(_put.bind(note, path, "", arrived)))

# Un monde d'une instance. data : le dossier de données de l'instance, folder : celui du monde, copies : celui de ses copies de sécurité ("" : elles
# restent), item : sa ligne, déjà sortie de la liste. Faux : il est toujours, ou de nouveau, à sa place.
static func put_world(data: String, folder_of_world: String, copies: String, item: Dictionary) -> bool:
	var path := _instance_at(data) if on() else ""
	if path.is_empty() or not folder_of_world.begins_with(Folders.worlds_root(data) + "/"):
		return _said("Ce monde n'est pas dans une instance : il ne peut pas aller à la Poubelle.")
	var metadata: GDScript = load(WORLD_COPIES).WorldMetadata
	var note := {"genre": WORLD, "nom": str(item.get("name", folder_of_world.get_file())), "vient_de": path.trim_prefix(Instances.root + "/"), "creation": _born(path),
		"version": metadata.world_version(metadata.read_stats(folder_of_world)), "dans": Folders.parent_of(Folders.inside(data, folder_of_world)), "id": str(item.get("id", "")),
		"copies": copies.get_file(),
		# En un seul texte : ses nombres ne changent pas quand la note est récrite.
		"ligne": JSON.stringify(item, "", true, true)}.merged(_whose(path))
	var kept := ProjectSettings.globalize_path(copies) if not copies.is_empty() and DirAccess.dir_exists_absolute(copies) else ""
	# Le bureau n'est dans aucune instance (0.1.3.9) : quelqu'un joue peut-être dans celle-ci. Regardé en dernier.
	return _said(_alone(func() -> String:
		return Instances.last_error if Instances.busy(path) else _put(note, ProjectSettings.globalize_path(folder_of_world), kept)))

# Un monde des « Anciennes versions du jeu » (old_worlds.gd : list, remove), le jeu fermé. Faux : il est toujours, ou de nouveau, à sa place et dans sa liste.
static func put_old_world(world: Dictionary) -> bool:
	if not on():
		return _said(load(OLD).GONE)
	return _said(_alone(func() -> String: return load(OLD).alone(_put_old.bind(world))))

static func _put_old(world: Dictionary) -> String:
	var seen: Dictionary = load(OLD).look(world)
	if not seen.wrong.is_empty():
		return seen.wrong
	var place := _new_place()
	if place.is_empty():
		return NO_ROOM
	var note: Dictionary = seen.note
	note.merge({"format": OLD_FORMAT, "ancien": true, "genre": WORLD, "cle": "%08x" % randi(), "date": _now(), "etat": COMING})
	var home := place.path_join(OLD_HOME)
	var thing := home.path_join(note.dossier)
	if Folders.too_deep(thing, Folders.DEEPEST):
		_drop(place)
		return DEEP
	if not Folders.write(place.path_join(NOTE), note) or DirAccess.make_dir_absolute(home) != OK:
		_drop(place)
		return NO_ROOM
	# Sa ligne d'abord : dans sa liste sans son dossier, une ancienne version le referait vide.
	if not load(OLD).write_list(seen.index, seen.after):
		_back_home(place, note, load(OLD).home_of(note))
		return NO_ROOM
	# Un jeu ouvert à cet instant a encore l'ancienne liste en mémoire ; à partir d'ici, il lit la nouvelle.
	var wrong: String = load(OLD).open_by()
	if wrong.is_empty():
		wrong = load(OLD).still_there(note.id)
	if wrong.is_empty() and not _move(seen.folder, thing):
		wrong = USED % note.nom
	if not wrong.is_empty():
		_back_home(place, note, load(OLD).home_of(note))
		return wrong
	note.etat = THERE
	_write(place, note)
	return ""

# Il n'est pas parti, ou il est de retour : sa ligne revient. Impossible maintenant, ou un jeu ouvert pourrait encore la récrire sans lui : la note reste, tidy finira.
static func _back_home(place: String, note: Dictionary, to: Dictionary, sure := false) -> bool:
	if not load(OLD).bring_line(note, to, sure):
		return false
	for time in range(5):
		# Relue une fois le jeu fermé : ouvert puis refermé juste avant, il a pu la récrire sans lui.
		if not load(OLD).open_by().is_empty() or not load(OLD).bring_line(note, to, sure):
			return false
		if not load(OLD).added:
			_drop(place)
			return true
	return false

# --- Ce que le jeu y met (0.1.4) ---

const NOT_HERE := "Ce n'est pas dans une instance : impossible de le mettre à la Poubelle."
# Un pinceau ou une qualité (quelques Ko) : le jeu ne les efface pas à leur jour (_waits) ; au-delà de tant, le plus ancien s'en va, et la question d'avant le nomme (question).
const SMALL := [BRUSH, QUALITY]
# Une personne non plus ; et elle ne s'en va jamais pour faire de la place.
const WAITING := [BRUSH, QUALITY, PERSON]
const SMALL_MOST := 200
static var _told := ""

# À montrer dans la question, avant de mettre count choses de ce genre à la Poubelle : les mêmes mots partout.
static func question(kind: String, count := 1) -> String:
	var many := count > 1
	var he := kind == BRUSH
	var words := ("Ils restent" if he else "Elles restent") if many else ("Il reste" if he else "Elle reste")
	words += " dans la Poubelle"
	if kind == SAVE and days() > 0:
		words += ", effacée%s après %s" % ["s" if many else "", "1 jour" if days() == 1 else "%d jours" % days()]
	words += ". La version 0.3 d'OrbMeka Bureau ne sait pas encore %s montrer." % ("les" if many else ("le" if he else "la"))
	var last := _oldest_small() if kind in SMALL else {}
	_told = "" if last.is_empty() else _id_of(last)
	return words if last.is_empty() else words + " Il y en a déjà %d : « %s », le plus ancien, sera effacé pour toujours." % [SMALL_MOST, _name_of(last)]

# Le plus ancien pinceau, ou la plus ancienne qualité, s'il y en a déjà SMALL_MOST ; sinon {}.
static func _oldest_small() -> Dictionary:
	if not on() or _names_at(game_folder()).size() < SMALL_MOST:
		return {}
	var small := _names().filter(func(name: String) -> bool: return name.begins_with(GAME)).map(_look).filter(func(found: Dictionary) -> bool: return found.sure and found.kind in SMALL and _shown(found))
	if small.size() < SMALL_MOST:
		return {}
	return small.reduce(func(first: Dictionary, each: Dictionary) -> Dictionary: return each if _number(each.note.date) < _number(first.note.date) else first)

# Une chose de plus y est arrivée : celle que la question a nommée s'en va, elle seule.
static func _make_room(done: bool) -> bool:
	var id := _told
	_told = ""
	if done and not id.is_empty():
		_erase(id)
		last_error = ""
	return done

# Une sauvegarde de partie que le joueur supprime (#196). data : le dossier de données de l'instance ; save_folder : le sien, dans SAVES ; info : {"monde": son nom, "id",
# "version", "date", "taille"}. Faux (last_error) : elle est toujours à sa place. Dans la note, « monde » et pas « id » : elle n'est pas ce monde (world_shortcuts.gd).
static func put_save(data: String, save_folder: String, info: Dictionary) -> bool:
	var path := _instance_at(data) if on() else ""
	if path.is_empty() or not save_folder.begins_with(data.path_join(SAVES) + "/") or not DirAccess.dir_exists_absolute(save_folder):
		return _said(NOT_HERE)
	var name := str(info.get("monde", ""))
	var note := {"genre": SAVE, "nom": name if not name.is_empty() else "Sauvegarde", "monde": str(info.get("id", "")), "version": str(info.get("version", "")), "faite": info.get("date", ""),
		"dossier": load(WORLD_COPIES).Store.unique_folder_name(name.left(24), [])}
	if _number(info.get("taille")) > 0:
		note.taille = _number(info.taille)
	return _said(_alone(_put.bind(_from_game(note, path), ProjectSettings.globalize_path(save_folder), "", Callable(), game_folder())))

# Une qualité vidéo du joueur (#488). file : son fichier, qui s'en va ; info : {"nom", "dossier": ses sous-dossiers, « A/B » ou "", "date"}.
static func put_quality(data: String, file: String, info: Dictionary) -> bool:
	var path := _instance_at(data) if on() else ""
	if path.is_empty() or not file.begins_with(data.path_join("parametres") + "/") or not FileAccess.file_exists(file):
		return _said(NOT_HERE)
	var note := {"genre": QUALITY, "nom": str(info.get("nom", file.get_file().get_basename())), "dans": str(info.get("dossier", ""))}
	var people := data.path_join("parametres").path_join(load(PEOPLE).HOME) + "/"
	if file.begins_with(people):
		note.merge(_person(data, file.trim_prefix(people).get_slice("/", 0)))
	return _make_room(_said(_alone(_put.bind(_from_game(note, path), ProjectSettings.globalize_path(file), "", Callable(), game_folder()))))

# Un pinceau gardé (#521), tel qu'il s'écrit dans son fichier (brush.gd : _written) : tout ce qu'il faut pour refaire son image. inside : son dossier dans le jeu. Seulement
# copié : c'est à la liste du jeu de l'enlever ensuite. Coupé entre les deux, il est aux deux endroits, jamais nulle part. person : à qui il est (people.gd) ; "" : la première.
static func put_brush(data: String, brush: Dictionary, inside := "", person := "") -> bool:
	var path := _instance_at(data) if on() else ""
	if path.is_empty():
		return _said(NOT_HERE)
	var name := str(brush.get("nom", ""))
	var kept := brush.duplicate(true)
	kept.erase("dossier")
	var note := {"genre": BRUSH, "nom": name, "dans": inside, "dossier": load(SETTINGS_FILES).BrushFiles.safe(name) + ".json", "forme": str(brush.get("forme", ""))}.merged(_person(data, person))
	if brush.get("tailles") is Dictionary and brush.tailles.get(note.forme) is Dictionary:
		note.mesures = brush.tailles[note.forme].duplicate()
	return _make_room(_said(_alone(_put_text.bind(_from_game(note, path), kept))))

# Une personne de « Mes réglages » (#460), jamais la première : son dossier entier. info : {"nom"}. Faux (last_error) : elle est toujours là.
static func put_person(data: String, place: String, info: Dictionary) -> bool:
	var path := _instance_at(data) if on() else ""
	if path.is_empty() or not load(PEOPLE).is_one(place) or not place.begins_with(data.path_join("parametres") + "/") or not DirAccess.dir_exists_absolute(place):
		return _said(NOT_HERE)
	var note := {"genre": PERSON, "nom": str(info.get("nom", place.get_file()))}
	return _said(_alone(_put.bind(_from_game(note, path), ProjectSettings.globalize_path(place), "", Callable(), game_folder())))

# À qui est cette chose : son numéro, pour la lui rendre, et son nom, pour la liste. {} : à la première personne.
static func _person(data: String, id: String) -> Dictionary:
	return {} if id.is_empty() else {"personne": id, "chez": load(PEOPLE).name_of(data.path_join("parametres"), id)}

static func _from_game(note: Dictionary, path: String) -> Dictionary:
	return note.merged({"vient_de": path.trim_prefix(Instances.root + "/"), "creation": _born(path)}).merged(_whose(path))

static func _put_text(note: Dictionary, words: Dictionary) -> String:
	var place := _new_place(game_folder())
	if place.is_empty():
		return NO_ROOM
	note.merge({"format": 1, "cle": "%08x" % randi(), "date": _now(), "etat": COMING})
	if not Folders.write(place.path_join(NOTE), note) or not Folders.write(place.path_join(note.dossier), words):
		DirAccess.remove_absolute(place.path_join(note.dossier) + ".tmp")
		_drop(place)
		return NO_ROOM
	note.etat = THERE
	_write(place, note)
	return ""

static func _put(note: Dictionary, from: String, copies: String, arrived := Callable(), home := folder()) -> String:
	var place := _new_place(home)
	if place.is_empty():
		return NO_ROOM
	note.merge({"format": 1, "cle": "%08x" % randi(), "date": _now(), "etat": COMING, "dossier": from.get_file()})
	if not Folders.write(place.path_join(NOTE), note):
		_drop(place)
		return NO_ROOM
	var thing := place.path_join(note.dossier)
	if not _move(from, thing):
		_drop(place)
		return USED % note.nom
	if not copies.is_empty() and not _move(copies, place.path_join(COPIES)):
		if _move(thing, from):
			_drop(place)
			return USED % note.nom
		# Il ne peut pas revenir non plus : il est entier ici, et ses copies le suivront (_follow).
		return ""
	note.etat = THERE
	Folders.write(place.path_join(NOTE), note)
	if arrived.is_valid():
		arrived.call(thing)
	return ""

# Un numéro libre : créer le dossier dit aussi s'il l'est, même avec deux programmes.
static func _new_place(home := folder()) -> String:
	DirAccess.make_dir_recursive_absolute(home)
	if _is_link(home):
		return ""
	for number in range(1, 100000):
		var place := home.path_join(str(number))
		if DirAccess.make_dir_absolute(place) == OK:
			return place
		if not DirAccess.dir_exists_absolute(place) and not FileAccess.file_exists(place):
			return ""
	return ""

# Jamais par-dessus quelque chose : le moteur effacerait d'abord un fichier de ce nom.
static func _move(from: String, to: String) -> bool:
	if DirAccess.dir_exists_absolute(to) or FileAccess.file_exists(to):
		return false
	for turn in range(Files.TRIES):
		if DirAccess.rename_absolute(from, to) == OK:
			return true
		OS.delay_msec(Files.PAUSE)
	return false

# La note et son dossier vide. Autre chose dedans : il reste, et se voit dans la liste.
static func _drop(place: String) -> void:
	var home := place.path_join(OLD_HOME)
	if DirAccess.dir_exists_absolute(home) and not _is_link(home):
		for name: String in Folders.names_in(home, true):
			if name.to_lower() in WINDOWS_FILES:
				DirAccess.remove_absolute(home.path_join(name))
		# Resté là, la note aussi : sans elle, ce serait un dossier inconnu.
		if DirAccess.remove_absolute(home) != OK:
			return
	for name: String in Folders.names_in(place, true):
		if name in [NOTE, NOTE + ".tmp", NOTE + Files.COPIED] or name.to_lower() in WINDOWS_FILES:
			DirAccess.remove_absolute(place.path_join(name))
	DirAccess.remove_absolute(place)

static func _born(path: String) -> String:
	return str(Folders.read(path.path_join(Instances.NOTE)).get("creation", ""))

# L'instance de ce dossier de données : son vrai dossier, ou son lien (user:// quand le jeu y est entré). "" : aucune, c'est le jeu principal.
static func _instance_at(data: String) -> String:
	var place := ProjectSettings.globalize_path(data).replace("\\", "/").simplify_path().trim_suffix("/")
	if place.begins_with(Instances.root + "/"):
		return place if Instances.is_instance(place) else ""
	var links := Instances.common.path_join("launcher").path_join(Instances.LINKS) + "/"
	if not place.to_lower().begins_with(links.to_lower()):
		return ""
	var id := place.substr(links.length()).get_slice("/", 0).to_lower()
	# Presque toujours celle où l'on est : les autres ne sont cherchées que sinon.
	if not Instances.here.is_empty() and Instances.here.md5_text().left(8) == id:
		return Instances.here
	for path: String in Instances._all():
		if path.md5_text().left(8) == id:
			return path
	return ""

# Les instances qui sont là : {chemin: sa date de création}.
static func _living() -> Dictionary:
	var result := {}
	for path: String in Instances._all():
		result[path] = _born(path)
	return result

# Pareil pour celles qui sont dans la Poubelle.
static func _binned(there: Array) -> Dictionary:
	var result := {}
	for found: Dictionary in there:
		if found.kind == INSTANCE and not found.thing.is_empty() and _shown(found):
			result[found.thing] = _born(found.thing)
	return result

# L'instance d'où vient un monde, même renommée ou déplacée depuis : sa date de création la reconnaît. Une autre, recréée sous le même nom, n'est pas elle.
static func _find_instance(note: Dictionary, living: Dictionary) -> String:
	var path := Instances.root.path_join(str(note.get("vient_de", "")))
	var born := str(note.get("creation", ""))
	if living.has(path) and living[path] == born:
		return path
	var same := living.keys().filter(func(each: String) -> bool: return not born.is_empty() and living[each] == born)
	return same[0] if same.size() == 1 else ""

# --- Lire ---

# Un lien de Windows, ou un endroit qu'on ne peut pas regarder : jamais suivi, jamais effacé au travers.
static func _is_link(path: String) -> bool:
	if not DirAccess.dir_exists_absolute(path):
		return false
	var dir := DirAccess.open(path.get_base_dir())
	return dir == null or dir.is_link(path.get_file())

static func _names() -> Array:
	return _names_at(folder()) + _names_at(game_folder()).map(func(name: String) -> String: return GAME + name) if on() else []

static func _names_at(home: String) -> Array:
	var dir := DirAccess.open(home) if DirAccess.dir_exists_absolute(home) and not _is_link(home) else null
	if dir == null:
		return []
	dir.include_hidden = true
	return Array(dir.get_directories()).filter(func(name: String) -> bool: return not dir.is_link(name))

static func _number(value: Variant) -> int:
	return int(value) if value is float or value is int else 0

# « format » plus grand : écrite par une version future, elle ne s'efface jamais toute seule ici.
static func _valid(note: Dictionary, kinds := [INSTANCE, WORLD]) -> bool:
	if Instances._layout_in(note, "format") > (OLD_FORMAT if _is_old(note) else 1):
		return false
	return note.get("genre") in kinds and note.get("nom") is String and note.get("dossier") is String and not note.dossier.is_empty() \
		and note.dossier == note.dossier.get_file() and not note.dossier.begins_with(".") and (note.get("date") is float or note.get("date") is int)

# Un monde des « Anciennes versions du jeu », avec tout ce qu'il faut pour le remettre.
static func _is_old(note: Dictionary) -> bool:
	return note.get("ancien") is bool and note.ancien and note.get("genre") == WORLD and note.get("liste") in ["default", "secure", "versions"] \
		and ["id", "ligne", "etat"].all(func(key: String) -> bool: return note.get(key) is String)

static func _kind_of(path: String) -> String:
	return INSTANCE if Instances.is_instance(path) else (WORLD if Folders.is_world(path) else "")

# Ce qu'il y a sous ce nom : {"name", "place", "note", "sure": sa note se lit, "thing": le dossier de la chose ("" : parti), "kind", "copies"}. Note abîmée ou
# effacée à la main, ou dossier glissé là dans l'explorateur : ce qu'il contient dit encore ce que c'est.
static func _look(name: String) -> Dictionary:
	if name.begins_with(GAME):
		return _look_game(name)
	var place := folder().path_join(name)
	var note := Folders.read(place.path_join(NOTE))
	var result := {"name": name, "place": place, "note": note, "sure": _valid(note), "thing": "", "kind": "", "copies": DirAccess.dir_exists_absolute(place.path_join(COPIES))}
	if result.sure:
		result.kind = note.genre
		var home := place.path_join(OLD_HOME) if _is_old(note) else place
		if DirAccess.dir_exists_absolute(home.path_join(note.dossier)):
			result.thing = home.path_join(note.dossier)
		elif _is_old(note):
			_look_renamed(result, home)
		return result
	result.kind = _kind_of(place)
	var inside := Folders.names_in(place).filter(func(each: String) -> bool: return not each.begins_with(".") and not (each == OLD_HOME and Folders.names_in(place.path_join(each)).is_empty()))
	if inside == [OLD_HOME] and Folders.names_in(place.path_join(OLD_HOME)).size() == 1:
		inside = [OLD_HOME.path_join(Folders.names_in(place.path_join(OLD_HOME))[0])]
	if not result.kind.is_empty():
		result.thing = place
	elif inside.size() == 1:
		result.thing = place.path_join(inside[0])
		result.kind = _kind_of(result.thing)
	return result

# Renommé là dans l'explorateur : son identifiant le reconnaît. Autre chose à sa place : montré comme inconnu, jamais oublié ni effacé.
static func _look_renamed(result: Dictionary, home: String) -> void:
	var there := Folders.names_in(home)
	var his := there.filter(func(name: String) -> bool: return str(Folders.read(home.path_join(name).path_join(Folders.BASE)).get("id", "")) == result.note.id)
	if his.size() == 1:
		result.thing = home.path_join(his[0])
	elif not there.is_empty():
		result.thing = home
		result.kind = ""

# Pareil pour ce que le jeu y a mis ; "thing" : un dossier (une sauvegarde), ou un fichier. Jamais un monde, même sans sa note.
static func _look_game(name: String) -> Dictionary:
	var place := _place_of(name)
	var note := Folders.read(place.path_join(NOTE))
	var result := {"name": name, "place": place, "note": note, "sure": _valid(note, GAME_KINDS), "thing": "", "kind": "", "copies": false}
	var inside := (Folders.names_in(place) + Folders.names_in(place, true)).filter(func(each: String) -> bool: return not each.begins_with(".") and not each.to_lower() in WINDOWS_FILES)
	if result.sure:
		result.kind = note.genre
		if note.dossier in inside:
			result.thing = place.path_join(note.dossier)
			return result
	if inside.size() == 1:
		# Renommé là dans l'explorateur, ou sans note : ce qu'il contient le dit.
		result.thing = place.path_join(inside[0])
		var kind := _kind_in_game(result.thing)
		result.kind = kind if not result.sure or kind == note.genre else ""
	elif not inside.is_empty():
		result.thing = place
		result.kind = ""
	return result

static func _kind_in_game(path: String) -> String:
	if DirAccess.dir_exists_absolute(path):
		return SAVE if Folders.is_world(path) else (PERSON if FileAccess.file_exists(path.path_join(load(PEOPLE).CARD)) else "")
	var words := Folders.read(path) if path.get_extension().to_lower() == "json" else {}
	return BRUSH if words.get("forme") is String else (QUALITY if words.get("reglages") is Dictionary else "")

# Un effacement commencé n'est plus dans la liste ; un dossier vidé à la main non plus.
static func _shown(found: Dictionary) -> bool:
	if _bare(found.name).begins_with(ERASING) and not found.note.is_empty():
		return false
	return not found.thing.is_empty() or found.copies or not (found.sure or (Folders.names_in(found.place) + Folders.names_in(found.place, true)).is_empty())

static func _id_of(found: Dictionary) -> String:
	return "%s@%s" % [found.name, found.note.get("cle", "")]

# {} : ce n'est plus là, ou c'est une autre chose sous le même numéro.
static func _open(id: String) -> Dictionary:
	var cut := id.rfind("@")
	var name := id.left(cut)
	if cut <= 0 or _bare(name) != _bare(name).get_file() or not name in _names():
		return {}
	var found := _look(name)
	return found if _id_of(found) == id and _shown(found) else {}

# --- Les joueurs ---

# À noter en jetant ; {} : moins de deux joueurs ; "" : d'une instance que tous voient.
static func _whose(path: String) -> Dictionary:
	var view: Dictionary = Players.view()
	return {} if view.is_empty() else {Players.KEY: Instances.player_of(path, view)}

# Au joueur choisi, ou à tous : un monde des « Anciennes versions du jeu », une instance que tous voyaient, un joueur supprimé depuis. Une instance garde sa fiche : c'est elle
# qui compte. Un monde dont la note ne dit aucun joueur d'ici : celui de son instance. Rien ne le dit (jeté avant qu'il y ait deux joueurs, ou par un ancien bureau ; note
# abîmée) : au premier joueur, comme tout ce qui était là avant le deuxième (instances.gd : add_player) ; un autre ne doit pas pouvoir l'effacer.
static func _is_mine(found: Dictionary, view: Dictionary) -> bool:
	if view.is_empty() or (found.sure and _is_old(found.note)):
		return true
	var id: Variant = Instances._read_note(found.thing).get(Players.KEY) if found.kind == INSTANCE and not found.thing.is_empty() else null
	if id == null and found.sure:
		id = found.note.get(Players.KEY)
	if found.sure and found.kind != INSTANCE and not view.ids.has(id):
		# Une seule fois pour toute une liste.
		if not view.has("living"):
			view.living = _living()
		var home := _find_instance(found.note, view.living)
		if home.is_empty():
			# Son instance est peut-être ici aussi, jetée après lui.
			if not view.has("binned"):
				view.binned = _binned(view.there if view.has("there") else _names().map(_look))
			home = _find_instance(found.note, view.binned)
		if not view.has("whose"):
			view.whose = {}
		if not view.whose.has(home):
			view.whose[home] = Instances.player_of(home, view)
		if not view.whose[home].is_empty():
			id = view.whose[home]
	return view.first if id == null else not view.ids.has(id) or id == view.now

# Tout ce qu'elle contient, lu une seule fois pour toute une page : {"there", "view": les joueurs, où _is_mine garde ce qu'il a déjà cherché}.
static func looked() -> Dictionary:
	var there := _names().map(_look)
	var view: Dictionary = Players.view()
	return {"there": there, "view": view if view.is_empty() else view.merged({"there": there})}

# Combien de choses sont à d'autres joueurs.
static func others(seen := looked()) -> int:
	return 0 if seen.view.is_empty() else seen.there.filter(func(found: Dictionary) -> bool: return _shown(found) and not _is_mine(found, seen.view)).size()

static func others_text(count: int) -> String:
	return "Autres joueurs : 1 élément" if count == 1 else "Autres joueurs : %d éléments" % count

static func _not_yours(id: String) -> bool:
	var found := _open(id)
	return not found.is_empty() and not _is_mine(found, Players.view())

# Seulement ce que le joueur choisi peut voir ; all : tout. La plus récente d'abord. "kind" : INSTANCE, WORLD, ou "" (pas reconnu) ; "size" : -1 tant qu'elle n'est pas comptée (measure) ; "date" : 0 si on ne la
# connaît pas ; "days_left" : -1 si jamais ; "announced" : elle s'effacera à une prochaine ouverture ; "damaged" : sa note ne se lit plus.
static func items(all := false, seen := looked()) -> Array:
	var result := []
	var living := _living() if on() else {}
	var kept := days()
	var view: Dictionary = {} if all else seen.view
	for found: Dictionary in seen.there:
		var name: String = found.name
		if not _shown(found) or not _is_mine(found, view):
			continue
		var note: Dictionary = found.note
		var date: int = maxi(0, _number(note.date)) if found.sure else 0
		var left := -1
		if kept > 0 and date > 0 and _bare(name).is_valid_int():
			left = clampi(ceili((date + kept * DAY - _now()) / float(DAY)), 0, kept)
		result.append({"id": _id_of(found), "kind": found.kind, "name": _name_of(found), "date": date, "size": _number(note.get("taille", -1)) if found.sure else -1, "from": _from(found, living, view),
			"version": str(note.get("version", "")), "days_left": left, "announced": left == 0 and note.has("annonce"), "damaged": not found.sure, "old": found.sure and _is_old(note)}.merged({"shape": str(note.get("forme", "")), "sizes": note.get("mesures", {})} if found.kind == BRUSH else {"made": _saved_text(note)} if found.kind == SAVE else {}))
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.date > b.date if a.date != b.date else b.id.naturalnocasecmp_to(a.id) < 0)
	return result

static func _name_of(found: Dictionary) -> String:
	if found.sure:
		return found.note.nom
	if found.kind == INSTANCE:
		return Instances.name_of(found.thing)
	var card: String = found.thing.path_join(Folders.BASE) if found.kind in [WORLD, SAVE] else (found.thing.path_join(load(PEOPLE).CARD) if found.kind == PERSON else found.thing)
	var name: Variant = Folders.read(card).get("nom") if not found.kind.is_empty() else null
	return name if name is String and not name.is_empty() else (found.name if found.thing.is_empty() else found.thing.get_file())

# « Mes débuts › Été » pour un monde ; le dossier où elle était rangée pour une instance.
static func _from(found: Dictionary, living: Dictionary, view := {}) -> String:
	if not found.sure:
		return ""
	var path := str(found.note.get("vient_de", ""))
	if found.kind == INSTANCE:
		return Folders.parent_of(path).replace("/", " › ")
	if _is_old(found.note):
		var under := str(found.note.get("sous_dossier", ""))
		return Instances.MAIN + ("" if under.is_empty() else " › " + under)
	var now := _find_instance(found.note, living)
	# Le sien, mais son instance est à un autre maintenant.
	if not now.is_empty() and not Instances._shown(now, view):
		return "Autre joueur"
	var inside := str(found.note.get("dans", ""))
	var whose := str(found.note.get("chez", ""))
	return (path.get_file() if now.is_empty() else Instances.name_of(now)) + ("" if whose.is_empty() else " › " + whose) + ("" if inside.is_empty() else " › " + inside.replace("/", " › "))

# Son dossier, pour l'ouvrir dans l'explorateur ; "" : plus là.
static func place_of(id: String) -> String:
	return _open(id).get("place", "")

# La petite ligne du bureau. C'est là que se voit l'annonce, sans même ouvrir la Poubelle.
static func summary() -> String:
	var view: Dictionary = Players.view()
	var there := _names().map(_look).filter(_shown)
	var all := there.filter(_is_mine.bind(view))
	if all.is_empty():
		return "Vide" if there.is_empty() else others_text(there.size())
	var soon := all.filter(func(found: Dictionary) -> bool: return found.note.has("annonce")).size()
	return ("1 chose" if all.size() == 1 else "%d choses" % all.size()) + ("" if soon == 0 else (" · 1 bientôt effacée" if soon == 1 else " · %d bientôt effacées" % soon))

# --- La place utilisée ---

# Windows ne déplace pas un dossier que ce programme est en train de lire : compter s'arrête dès que quelque chose va bouger (restore, erase).
static var _moves := 0

static func stop_measuring() -> void:
	_moves += 1

# Compte une chose et le note ; long : dans un fil. Arrêté en route : 0, rien n'est noté.
static func measure(id: String) -> int:
	var found := _open(id)
	if found.is_empty():
		return 0
	var turn := _moves
	var size := _size(found.place, turn)
	if stopping or turn != _moves:
		return 0
	if found.sure:
		_alone(func() -> String:
			var now := _open(id)
			if not now.is_empty() and now.sure:
				_write(now.place, now.note.merged({"taille": size}, true))
			return "")
	return size

static func used() -> int:
	var total := 0
	for item: Dictionary in items():
		total += item.size if item.size >= 0 else measure(item.id)
	return total

static func _size(path: String, turn: int) -> int:
	var dir := DirAccess.open(path) if turn == _moves and not stopping else null
	if dir == null:
		return 0
	dir.include_hidden = true
	var total := 0
	for name in dir.get_directories():
		if not dir.is_link(name):
			total += _size(path.path_join(name), turn)
	for name in dir.get_files():
		total += maxi(FileAccess.get_size(path.path_join(name)), 0)
	return total

# Jamais un dossier refait pour une chose partie entre-temps.
static func _write(place: String, note: Dictionary) -> bool:
	return DirAccess.dir_exists_absolute(place) and Folders.write(place.path_join(NOTE), note)

# --- Combien de jours ---

static func _settings() -> String:
	return Instances.own_settings("trash").path_join(SETTINGS)

# 0 : jamais. Un réglage abîmé vaut « Jamais » : le joueur l'avait peut-être choisi.
static func days() -> int:
	if not on() or not (FileAccess.file_exists(_settings()) or FileAccess.file_exists(_settings() + ".tmp")):
		return DAYS
	var kept := _number(Folders.read(_settings()).get(DAYS_KEY))
	return kept if kept > 0 and kept < 100000 else 0

# Moins de jours n'efface rien tout de suite : c'est d'abord annoncé (_verdict).
static func set_days(number: int) -> bool:
	if on() and Instances.bureau_too_new():
		return _said(Instances.BUREAU_TOO_NEW)
	if not on() or not Folders.write(_settings(), Folders.read(_settings()).merged({DAYS_KEY: maxi(0, number)}, true)):
		return _said("Impossible d'enregistrer ce réglage : " + (Files.why_not(folder()) if on() else ""))
	return _said("")

# --- Remettre ---

# À sa place ; to_instance : où mettre un monde dont l'instance n'est plus là. Renvoie là où c'est revenu, ou "" : last_error, ou needs_place.
static func restore(id: String, to_instance := "") -> String:
	needs_place = false
	landed = {}
	stop_measuring()
	last_error = GONE if not on() else NOT_YOURS if _not_yours(id) else _alone(_restore.bind(id, to_instance))
	return landed.get("path", "")

static func _restore(id: String, to_instance: String) -> String:
	var found := _open(id)
	if found.is_empty():
		return GONE
	if found.kind.is_empty():
		return UNKNOWN
	if found.sure and _is_old(found.note):
		return load(OLD).alone(_restore_old.bind(found))
	return _restore_instance(found) if found.kind == INSTANCE else _restore_inside(found, to_instance)

# Un monde des « Anciennes versions du jeu » : son dossier d'abord, sa ligne ensuite.
static func _restore_old(found: Dictionary) -> String:
	if found.thing.is_empty():
		return GONE
	var note: Dictionary = found.note
	var where: Dictionary = load(OLD).landing(note)
	if not where.wrong.is_empty():
		return where.wrong
	note.etat = LEAVING
	note.vers = where.to
	if not _write(found.place, note):
		return NO_ROOM
	var target: String = load(OLD).target(where.to)
	Files.make_dirs(target.get_base_dir())
	if not load(OLD).name_base(found.thing, where.to):
		_stay_old(found, note)
		return NO_ROOM
	if not _move(found.thing, target):
		_stay_old(found, note)
		return USED % note.nom
	landed = {"path": target, "instance": "", "name": where.to.nom, "inside": "", "only_copies": false}
	return "" if _back_home(found.place, note, where.to) else LATER % where.to.nom

# Il ne part plus.
static func _stay_old(found: Dictionary, note: Dictionary) -> void:
	load(OLD).name_base(found.thing, load(OLD).home_of(note))
	note.erase("vers")
	note.etat = THERE
	_write(found.place, note)

# Dans son dossier s'il existe encore, sinon tout en haut. Rien à noter : coupé après le déplacement, il ne reste ici que la note (_settle).
static func _restore_instance(found: Dictionary) -> String:
	if found.thing.is_empty():
		return GONE
	var from: String = str(found.note.get("vient_de", "")) if found.sure else found.thing.get_file()
	var target := ""
	for parent: String in [_folder_for(Folders.parent_of(from)), Instances.root]:
		var there: Array = Folders.names_in(parent)
		var taken: Array = there + Folders.names_in(parent, true) + there.map(func(name: String) -> String: return Instances.name_of(parent.path_join(name)))
		var name: String = from.get_file()
		if name.is_empty() or name.begins_with(".") or _has(taken, name) or _has(taken, Instances.name_of(found.thing)):
			name = Folders.free_name(taken, Instances.name_of(found.thing))
		if Folders.wide(parent.path_join(name)) <= Instances.MOST:
			target = parent.path_join(name)
			break
	if target.is_empty():
		return "Son nom est trop long : le raccourcir dans l'explorateur."
	DirAccess.make_dir_recursive_absolute(target.get_base_dir())
	# Jamais deux « Mon jeu » : si une autre a été faite depuis, celle-ci revient comme une instance ordinaire.
	var note := Instances._read_note(found.thing)
	var second := Instances._is_marked(found.thing) and not Instances.default_instance().is_empty()
	if second and not Instances._unmark(found.thing):
		return NO_ROOM
	if not _move(found.thing, target):
		if second:
			Folders.write(found.thing.path_join(Instances.NOTE), note)
		return USED % _name_of(found)
	landed = {"path": target, "instance": target, "name": Instances.name_of(target)}
	if found.thing != found.place:
		_drop(found.place)
	# Son lien, par où le jeu y entre. Impossible : elle est quand même à sa place, et c'est dit en l'ouvrant.
	Instances.address(target)
	return ""

# Le dossier d'instances de cette adresse, s'il est toujours là ; sinon tout en haut. Jamais dans une autre instance, ni hors de Instances.root.
static func _folder_for(address: String) -> String:
	var path := Instances.root
	for name in address.split("/", false):
		path = path.path_join(name)
		if name.begins_with(".") or not DirAccess.dir_exists_absolute(path) or Instances.is_instance(path):
			return Instances.root
	return path

# Pareil pour un dossier de mondes/ ; "" : directement dans mondes/. Un lien n'est jamais lu par le jeu : le monde ne s'y verrait pas.
static func _inside_for(data: String, address: String) -> String:
	var path := Folders.worlds_root(data)
	for name in address.split("/", false):
		path = path.path_join(name)
		if name.begins_with(".") or not DirAccess.dir_exists_absolute(path) or _is_link(path) or Folders.is_world(path):
			return ""
	return address

static func _has(names: Array, wanted: String) -> bool:
	return names.any(func(name: String) -> bool: return name.to_lower() == wanted.to_lower())

# Un monde, ou ce que le jeu a mis ici : dans son instance, ou celle que le joueur choisit.
static func _restore_inside(found: Dictionary, to_instance: String) -> String:
	if found.kind in GAME_KINDS and found.thing.is_empty():
		return GONE
	var note: Dictionary = found.note if found.sure else _guess(found)
	var path := to_instance if not to_instance.is_empty() else _find_instance(note, _living())
	# La sienne est dans la Poubelle : une autre de la même date en est une copie, faite dans l'explorateur.
	if to_instance.is_empty() and not path.is_empty() and path != Instances.root.path_join(str(note.get("vient_de", ""))) and str(note.get("creation", "")) in _binned(_names().map(_look)).values():
		path = ""
	if path.is_empty():
		needs_place = true
		return ""
	var bring: Callable = {SAVE: _bring_save, BRUSH: _bring_brush, QUALITY: _bring_quality, PERSON: _bring_person}.get(found.kind, _bring)
	return _in_instance(path, func(data: String) -> String: return bring.call(found, note, path, data))

# Seul dans cette instance pendant action(son dossier de données) : ni ouverte ailleurs, ni en train de jouer, ni en train d'être rangée.
static func _in_instance(path: String, action: Callable) -> String:
	if Instances.gone(path) or Instances.too_new(path):
		return Instances.last_error
	var data := Instances.data_of(path, true)
	if data.is_empty():
		return Instances.last_error
	var place := data.path_join("launcher")
	var mine := Files.hold(place, Folders.TURN_FILE)
	var wrong := ""
	# Impossible à poser : jamais sans lui, deux programmes s'y croiraient seuls.
	if mine == null or Files.held(place, Folders.TURN_FILE):
		wrong = Instances._who(path, Instances.BEING_ARRANGED)
	elif Files.held(place, Folders.OPEN_FILE) or _playing(place):
		wrong = Instances._who(path, Instances.OPEN_ELSEWHERE)
	else:
		wrong = action.call(data)
	Files.release(mine)
	return wrong

# Une version du jeu lancée là par un launcher joue encore (launcher_page.gd : la note du retour, sous l'un de ses noms).
static func _playing(place: String) -> bool:
	for name: String in ["partie-en-cours.json", "retour-en-cours.json", "retour.json"]:
		var program := _number(Folders.read(place.path_join(name)).get("programme"))
		if program > 0 and program != OS.get_process_id() and load(WORLD_COPIES).still_open(place.path_join(name)):
			return true
	return false

# Ce que dit un monde dont la note est perdue. Sans date : jamais effacé tout seul.
static func _guess(found: Dictionary) -> Dictionary:
	var base := Folders.read(found.thing.path_join(Folders.BASE))
	return {"format": 1, "cle": "%08x" % randi(), "genre": found.kind, "nom": _name_of(found), "dossier": found.thing.get_file(), "date": 0, "etat": THERE, "id": str(base.get("id", ""))}

# --- Remettre ce que le jeu y a mis (0.1.4) : posé d'abord, enlevé d'ici ensuite. Coupé entre les deux, il est aux deux endroits, jamais nulle part. ---

# La première version du jeu qui sait s'en servir.
const SINCE := {BRUSH: "0.1.2.6", QUALITY: "0.1.4", PERSON: "0.1.4.1"}
const TOO_OLD := "« %s » est en version %s du jeu, qui ne sait pas s'en servir : il faut la %s ou plus."
const FULL := "Il y a déjà %d pinceaux dans « %s » : en supprimer un dans le jeu, puis réessayer."
const UNREADABLE := "Les pinceaux de « %s » ne se lisent pas : les réparer d'abord (Réparer)."

static func _why_old(kind: String, path: String) -> String:
	var version := Instances.version_of(path)
	return TOO_OLD % [Instances.name_of(path), version, SINCE[kind]] if Instances.Launcher.older(version, SINCE[kind]) else ""

# Les réglages où rendre un pinceau ou une qualité : ceux de la personne à qui c'était ; partie depuis, ou dans une autre instance : ceux de la première, toujours là.
static func _settings_for(note: Dictionary, data: String) -> String:
	var People: GDScript = load(PEOPLE)
	var settings := data.path_join("parametres")
	var id := str(note.get("personne", ""))
	return People.folder_of(settings, id) if People.there(settings, id) else settings

# Son nom, à dire ; "" : il n'y a qu'une personne dans cette instance.
static func _whose_name(folder_of_settings: String) -> String:
	var People: GDScript = load(PEOPLE)
	var settings: String = People.settings_of(folder_of_settings)
	return People.name_of(settings, People.who(folder_of_settings)) if People.all(settings).size() > 1 else ""

static func _is_back(found: Dictionary, path: String, data: String, name: String, inside: String, where: String) -> String:
	landed = {"path": path + where.trim_prefix(data.trim_suffix("/")), "instance": path, "name": name, "inside": inside, "only_copies": false}
	var going := {}
	if _start_erase(_id_of(found), going).is_empty():
		_finish_erase(going.path)
	return ""

# Une sauvegarde de partie : jamais comme un monde (il serait en double), ni parmi celles du jeu, qui les remplace à chaque partie. Elle devient une copie de sécurité de son
# monde ; s'il n'est plus là, celle d'un monde supprimé, que le jeu propose de reprendre.
static func _bring_save(found: Dictionary, note: Dictionary, path: String, data: String) -> String:
	var Copies: GDScript = load(WORLD_COPIES)
	var base := Folders.read(found.thing.path_join(Folders.BASE))
	if not _tells(base):
		return "La fiche de cette sauvegarde ne se lit plus : la reprendre dans l'explorateur."
	if not Folders.on(data):
		return TOO_OLD % [Instances.name_of(path), Instances.version_of(path), "0.1.3.4"]
	Folders.forget_copies(data)
	var id := str(note.get("monde", base.id))
	var there: Array = Folders.scan(data).worlds.filter(func(each: Dictionary) -> bool: return str(each.base.get("id", "")) == id)
	var home: String = Folders.worlds_root(data).path_join(there[0].path) if not there.is_empty() else ""
	if home.is_empty():
		var kept := Folders.known_copies(data)
		var name: String = kept.ids.get(id, "")
		if name.is_empty():
			name = Folders.free_home(kept.names, Files.allowed(note.nom))
			if not Folders.write_copies_note(data, name, id, note.nom, name):
				return NO_ROOM
		home = Folders.copies_root(data).path_join(name)
	var item: Dictionary = Copies.Store.item_of(base)
	item.merge({"id": id, "name": there[0].base.get("nom", note.nom) if not there.is_empty() else note.nom}, true)
	# Ce que le jeu y note pour lui : ce n'est pas un fichier du monde.
	if not _remove(found.thing.path_join(SAVE_NOTE), true):
		return USED % note.nom
	var made: String = Copies._make(found.thing, home, item, (SAVED_IN_GAME + " " + _saved_text(note)).strip_edges(), str(note.get("version", "")))
	Folders.forget_copies(data)
	if made.is_empty():
		return Copies.last_error
	return _is_back(found, path, data, note.nom, "", Copies.home(home).path_join(made))

const SAVED_IN_GAME := "sauvegarde de partie"
const SAVE_NOTE := "sauvegarde.json"

# « du 30/12/2026 à 14h05 » : quand le jeu l'a faite.
static func _saved_text(note: Dictionary) -> String:
	var date := str(note.get("faite", ""))
	return "" if date.length() < 16 else "du %s/%s/%s à %sh%s" % [date.substr(8, 2), date.substr(5, 2), date.left(4), date.substr(11, 2), date.substr(14, 2)]

# Un pinceau : à la fin de la liste du jeu, dans son dossier (refait s'il n'y est plus et s'il reste de la place).
static func _bring_brush(found: Dictionary, note: Dictionary, path: String, data: String) -> String:
	var old := _why_old(BRUSH, path)
	if not old.is_empty():
		return old
	var SettingsFiles: GDScript = load(SETTINGS_FILES)
	var BrushFiles: GDScript = SettingsFiles.BrushFiles
	var place := _settings_for(note, data)
	var file: String = place.path_join(SettingsFiles.PLACES[SettingsFiles.BRUSHES] if load(PEOPLE).is_one(place) or SettingsFiles.knows(Instances.version_of(path)) else SettingsFiles.BRUSHES)
	var brush := Folders.read(found.thing)
	if not brush.get("forme") is String:
		return "Ce pinceau ne se lit plus : le reprendre dans l'explorateur."
	var known := {}
	var was_there := FileAccess.file_exists(file)
	var there: Dictionary = BrushFiles.read(file, known) if SettingsFiles.settled(file) else {}
	if BrushFiles.held or not SettingsFiles.settled(file):
		return USED % "Pinceaux"
	if there.is_empty() and was_there:
		return UNREADABLE % Instances.name_of(path)
	there = {"version": 1, "choisi": -1, "en_cours": {}, "dossiers": [], "pinceaux": []}.merged(load(WORLD_COPIES)._whole(there), true)
	if not there.pinceaux is Array or not there.dossiers is Array:
		return UNREADABLE % Instances.name_of(path)
	if there.pinceaux.size() >= BrushFiles.MOST:
		return FULL % [BrushFiles.MOST, Instances.name_of(path)]
	var name := _free_short(note.nom, there.pinceaux.map(func(each: Variant) -> String: return str(each.get("nom", "")) if each is Dictionary else ""))
	var inside := str(note.get("dans", ""))
	var same: Array = there.dossiers.filter(func(each: Variant) -> bool: return str(each).to_lower() == inside.to_lower())
	if not same.is_empty():
		inside = str(same[0])
	elif not inside.is_empty() and there.dossiers.size() < BrushFiles.FOLDERS_MOST:
		there.dossiers.append(inside)
	else:
		inside = ""
	brush = load(WORLD_COPIES)._whole(brush)
	brush.merge({"nom": name, "dossier": inside}, true)
	there.pinceaux.append(brush)
	if not BrushFiles.write(file, there, known):
		return NO_ROOM
	var wrong := _is_back(found, path, data, name, inside, file)
	landed.person = _whose_name(place)
	return wrong

# « Couloir (2) », sans dépasser ce que le jeu garde d'un nom (brush.gd : NAME_MAX).
static func _free_short(name: String, taken: Array, most := 24) -> String:
	var made := name
	var number := 2
	while _has(taken, made):
		var end := " (%d)" % number
		made = name.left(most - end.length()).rstrip(" ") + end
		number += 1
	return made

# Une qualité vidéo : son fichier, tel quel, dans son sous-dossier. Son nom pris : « Nuit (2) », dit aussi dans le fichier.
static func _bring_quality(found: Dictionary, note: Dictionary, path: String, data: String) -> String:
	var old := _why_old(QUALITY, path)
	if not old.is_empty():
		return old
	var place := _settings_for(note, data)
	var root: String = place.path_join(load(SETTINGS_FILES).QUALITIES)
	var inside := str(note.get("dans", ""))
	if not inside.is_empty() and (not Folders._is_place(inside) or Array(inside.split("/")).any(func(part: String) -> bool: return part.begins_with(".")) or Folders.too_deep(root.path_join(inside).path_join(note.dossier))):
		inside = ""
	var home := root.path_join(inside) if not inside.is_empty() else root
	Files.make_dirs(home)
	if _is_link(home):
		return NO_ROOM
	var taken: Array = Folders.names_in(home, true).map(func(each: String) -> String: return each.get_basename())
	var first: String = note.dossier.get_basename()
	var file := Folders.free_name(taken, first)
	var name: String = note.nom if file == first else note.nom + file.trim_prefix(Files.short(first, 40).rstrip(" ."))
	var target := home.path_join(file + ".json")
	var words := Folders.read(found.thing)
	if name != note.nom and not words.is_empty():
		if not Folders.write(target, load(WORLD_COPIES)._whole(words.merged({"nom": name}, true))):
			return NO_ROOM
	elif DirAccess.copy_absolute(found.thing, target) != OK:
		DirAccess.remove_absolute(target)
		return NO_ROOM
	var wrong := _is_back(found, path, data, name, inside, target)
	landed.person = _whose_name(place)
	return wrong

# Une personne : son dossier revient d'un coup, sous son numéro (un autre s'il est pris). Coupé juste après, il ne reste ici que la note (_settle).
static func _bring_person(found: Dictionary, note: Dictionary, path: String, data: String) -> String:
	var old := _why_old(PERSON, path)
	if not old.is_empty():
		return old
	var People: GDScript = load(PEOPLE)
	var settings := data.path_join("parametres")
	if People.too_new(settings):
		return People.TOO_NEW
	var id: String = found.thing.get_file()
	while not People.valid(id) or DirAccess.dir_exists_absolute(People.folder_of(settings, id)):
		id = OS.get_entropy(4).hex_encode()
	if not People._short(settings, id):
		return People.TOO_DEEP
	var name := _free_short(note.nom, People.all(settings).map(func(each: Dictionary) -> String: return each.name), People.MAX_NAME)
	var target: String = People.folder_of(settings, id)
	Files.make_dirs(target.get_base_dir())
	if not _move(found.thing, target):
		return USED % note.nom
	var card := Folders.read(target.path_join(People.CARD))
	if card.get("nom") != name:
		Folders.write(target.path_join(People.CARD), card.merged({"nom": name}, true))
	landed = {"path": path + target.trim_prefix(data.trim_suffix("/")), "instance": path, "name": name, "inside": "", "only_copies": false}
	_drop(found.place)
	return ""

const DEEP := "Trop de dossiers les uns dans les autres : raccourcir un nom."

static func _bring(found: Dictionary, note: Dictionary, path: String, data: String) -> String:
	var Copies: GDScript = load(WORLD_COPIES)
	var index := data.path_join(Folders.LIST)
	# De vrais dossiers, ou une instance revenue à une version du jeu d'avant : ses listes.
	var real := Folders.on(data)
	var later := _is_later(note, path)
	if not real and not Copies.lists_readable(index):
		return "Une liste des mondes de « %s » est illisible. Rien n'a bougé." % Instances.name_of(path)
	if not found.thing.is_empty():
		var wrong := _remake(found.thing, note, str(note.get("id", "")), note.nom, later)
		if not wrong.is_empty():
			return wrong
	var base := Folders.read(found.thing.path_join(Folders.BASE)) if not found.thing.is_empty() else {}
	var whole: bool = base.get("id") is String and base.get("nom") is String
	var worlds: Array = Folders.scan(data).worlds
	var listed: Array = [] if real else Copies.entries(index, true).map(func(each: Dictionary) -> Dictionary: return each.item)
	var ids: Array = worlds.map(func(each: Dictionary) -> String: return str(each.base.get("id", ""))) + listed.map(func(item: Dictionary) -> String: return item.id) + Folders.names_in(Folders.worlds_root(data))
	var id := str(note.get("id", ""))
	if whole:
		# D'une forme nouvelle (#495), il reste, s'il ne peut mener nulle part ailleurs : ni « .. », ni « / », ni nom réservé de Windows, ni trop long. Dans des listes, un
		# ancien jeu ne montrerait pas ce monde.
		var fits: bool = Copies.Store.valid_id(id) or (later and real and id == base.id and Copies.Store.clean_folder_name(id) == id)
		# Ses copies reviennent avec lui : jamais mêlées à d'autres, restées là sous le même identifiant.
		while not fits or id in ids or (found.copies and not _copies_home(data, id).is_empty()):
			id = str(randi())
			fits = true
	var to := {}
	for inside: String in ([_inside_for(data, str(note.get("dans", ""))), ""] if real else [""]):
		var home := Folders.worlds_root(data).path_join(inside) if not inside.is_empty() else Folders.worlds_root(data)
		var names: Array = (worlds.filter(func(each: Dictionary) -> bool: return each.inside == inside).map(func(each: Dictionary) -> String: return str(each.base.get("nom", "")).to_lower()) if real
			else listed.map(func(item: Dictionary) -> String: return item.name.to_lower()))
		var name: String = Copies._free_name(note.nom, names) if whole else note.nom
		var taken := Folders.taken_in(home) + Folders.names_in(home, true)
		var wanted: String = note.dossier
		if name != note.nom or _has(taken, wanted) or not (real or Copies.Store.clean_folder_name(wanted) == wanted):
			wanted = Copies.Store.unique_folder_name(name, taken)
		if Instances.Launcher.older(Instances.version_of(path), Copies.NAMED_FOLDERS):
			wanted = id
		if not Folders.too_deep(home.path_join(wanted)):
			to = {"vient_de": path.trim_prefix(Instances.root + "/"), "creation": _born(path), "dans": inside, "dossier": wanted, "id": id, "nom": name, "entier": whole}
			break
	if to.is_empty():
		return DEEP
	var place: String = found.place
	var thing: String = found.thing
	if not thing.is_empty() and thing.get_base_dir().get_file() == OLD_HOME:
		# Sa note est perdue : il va dans une instance, comme tout autre monde.
		thing = place.path_join(note.dossier)
		if not _move(found.thing, thing):
			return USED % note.nom
	elif thing == place:
		# Glissé là dans l'explorateur, sans dossier à lui : il en prend un, pour ne pas emporter sa note.
		place = _new_place()
		thing = place.path_join(note.dossier) if not place.is_empty() else ""
		if place.is_empty() or not _write(place, note) or not _move(found.place, thing):
			if not place.is_empty():
				_drop(place)
			return USED % note.nom
	note.etat = LEAVING
	note.vers = to
	if not _write(place, note):
		return NO_ROOM
	if not thing.is_empty():
		if real:
			# Noté avant d'y mettre un monde (instances.gd : mark).
			Instances.mark(path)
		var target := _target(data, to)
		Files.make_dirs(target.get_base_dir())
		if whole and not _name_base(thing, id, to.nom, to.dossier):
			_stay_here(place, note)
			return NO_ROOM
		if not _move(thing, target):
			_stay_here(place, note)
			return USED % note.nom
	landed = {"path": _target(path, to), "instance": path, "name": to.nom, "inside": to.dans, "only_copies": thing.is_empty()}
	var done := _arrive(place, note, data)
	Folders.forget_copies(data)
	return "" if done else LATER % to.nom

static func _target(data: String, to: Dictionary) -> String:
	var home := Folders.worlds_root(data)
	return (home if str(to.get("dans", "")).is_empty() else home.path_join(str(to.dans))).path_join(str(to.get("dossier", "")))

# monde.json dit son nom, son identifiant et son dossier : récrit seulement si l'un change. Illisible : laissé tel quel.
static func _name_base(folder_of_world: String, id: String, name: String, place: String) -> bool:
	var Copies: GDScript = load(WORLD_COPIES)
	var file := folder_of_world.path_join(Folders.BASE)
	var base := Folders.read(file)
	if base.is_empty() or (base.get("id") == id and base.get("nom") == name and base.get(Copies.Store.PLACE) == place):
		return true
	base.merge({"id": id, "nom": name, Copies.Store.PLACE: place}, true)
	base.erase(Copies.Store.NEXT)
	return Copies.Store.write_json(file, Copies._whole(base), true)

# Elle dit quel monde c'est, et sa graine.
static func _tells(base: Dictionary) -> bool:
	return base.get("id") is String and base.get("nom") is String and (base.get("graine") is float or base.get("graine") is int)

# Ce monde vient peut-être d'une version du jeu plus récente que ce bureau (#495) : sa note le dit, ou l'instance où il va (elle a pu écrire sa fiche sans jamais l'ouvrir).
static func _is_later(note: Dictionary, path: String) -> bool:
	return load(KNOWN).later(str(note.get("version", ""))) or (not path.is_empty() and load(KNOWN).later(Instances.version_of(path)))

# monde.json ne se lit plus (abîmé ici, ou courant coupé au retour) : refait d'après la ligne de la note, la dernière à savoir sa graine ; l'abîmé reste à
# côté. "" : il se lit, ou la note n'en sait pas plus. Sinon, ce qui ne va pas : rien n'a changé, et la note doit rester.
# later (_is_later) : écrit autrement n'est pas abîmé ; tant qu'il se lit, il reste tel quel.
static func _remake(folder_of_world: String, note: Dictionary, id: String, name: String, later: bool) -> String:
	var file := folder_of_world.path_join(Folders.BASE)
	# Tenu par un autre programme, il n'est pas abîmé.
	if Files.busy(file):
		return USED % note.nom
	var line := JSON.new()
	var said := Folders.read(file)
	if _tells(said) or (later and not said.is_empty()) or line.parse(str(note.get("ligne", ""))) != OK or not line.data is Dictionary or not line.data.has("seed"):
		return ""
	var kept := Files.set_aside(file) if FileAccess.file_exists(file) else ""
	if FileAccess.file_exists(file):
		return USED % note.nom
	if load(WORLD_COPIES).write_whole(folder_of_world, line.data.merged({"id": id, "name": name, "folder": folder_of_world.get_file()}, true)):
		return ""
	if not kept.is_empty():
		_move(folder_of_world.path_join(kept), file)
	return NO_ROOM

# Il ne part plus : tout redevient comme avant.
static func _stay_here(place: String, note: Dictionary) -> void:
	if not str(note.get("id", "")).is_empty():
		_name_base(place.path_join(note.dossier), note.id, note.nom, note.dossier)
	note.erase("vers")
	note.etat = THERE
	_write(place, note)

static func _copies_home(data: String, id: String) -> String:
	var root := Folders.copies_root(data)
	for name: String in Folders.names_in(root):
		if str(Folders.read(root.path_join(name).path_join(Folders.COPIES_NOTE)).get("id", "")) == id:
			return name
	return ""

# Le monde est arrivé : ses copies, puis sa ligne (jamais avant lui : une ancienne version recrée vide un monde listé sans dossier). Faux : la note reste,
# tidy finira.
static func _arrive(place: String, note: Dictionary, data: String) -> bool:
	var Copies: GDScript = load(WORLD_COPIES)
	var to: Dictionary = note.vers
	var id := str(to.get("id", ""))
	var target := _target(data, to)
	var base := Folders.read(target.path_join(Folders.BASE))
	# Le courant a pu être coupé juste après son retour : sa fiche neuve est alors pleine de zéros. Un autre dossier dit déjà ce numéro : ce n'est pas lui.
	if not _tells(base) and DirAccess.dir_exists_absolute(target) and not Folders.scan(data).worlds.any(func(each: Dictionary) -> bool: return str(each.base.get("id", "")) == id):
		if not _remake(target, note, id, str(to.get("nom", "")), _is_later(note, _instance_at(data))).is_empty():
			return false
		base = Folders.read(target.path_join(Folders.BASE))
	var whole: bool = base.get("id") is String
	var there: bool = DirAccess.dir_exists_absolute(target) and (base.id == id if whole else to.get("entier") == false)
	var real := Folders.on(data)
	var copies := place.path_join(COPIES)
	if DirAccess.dir_exists_absolute(copies):
		if there and Folders.copies_data(target).is_empty():
			# Une version du jeu qui les cherche dans le dossier du monde.
			if not Copies._gather(copies, target.path_join(Copies.FOLDER)):
				return false
			DirAccess.remove_absolute(copies.path_join(Folders.COPIES_NOTE))
			DirAccess.remove_absolute(copies)
		if DirAccess.dir_exists_absolute(copies):
			var root := Folders.copies_root(data)
			var known := Folders.read(copies.path_join(Folders.COPIES_NOTE))
			known.merge({"id": id, "monde": str(to.nom), "dossier": Folders.inside(data, target)}, true)
			DirAccess.make_dir_recursive_absolute(root)
			if not Folders.write(copies.path_join(Folders.COPIES_NOTE), known) or not _move(copies, root.path_join(Folders.free_home(Folders.names_in(root), str(to.nom)))):
				return false
	if there and str(to.get("dans", "")).is_empty() and not _add_line(data, note, base, target):
		return false
	if real:
		Folders.refresh_names(data)
		# Un ancien monde gardé exprès dans mondes/ le reste, sous son nouvel identifiant.
		var stays: Variant = Folders.property(data, "").get(Folders.STAY)
		if there and id != str(note.get("id", "")) and stays is Array and note.get("id") in stays:
			Folders.set_property(data, "", {Folders.STAY: stays + [id]})
	_drop(place)
	return true

static func _add_line(data: String, note: Dictionary, base: Dictionary, target: String) -> bool:
	var Copies: GDScript = load(WORLD_COPIES)
	var index := data.path_join(Folders.LIST)
	var saved := Folders.read(index)
	if not saved.get("worlds") is Array:
		# Une liste illisible n'est jamais remplacée ; dans de vrais dossiers, le jeu la refait lui-même.
		if FileAccess.file_exists(index):
			return Folders.on(data)
		saved = {"version": 1, "worlds": []}
	var id := str(note.vers.id)
	if saved.worlds.any(func(row: Variant) -> bool: return row is Dictionary and str(row.get("id", "")) == id):
		return true
	# Sa graine y a peut-être un autre nom (_remake : later) : la ligne de la note, elle, la dit.
	var line: Variant = Copies.Store.item_of(base) if base.has("graine") else JSON.parse_string(str(note.get("ligne", "")))
	if not line is Dictionary or not line.has("seed"):
		return true
	line.merge({"id": id, "name": str(note.vers.nom), "folder": target.get_file()}, true)
	if line.folder == id:
		line.erase("folder")
	saved.worlds.append(line)
	return Copies._write_index(index, saved)

# --- Effacer pour toujours ---

static func erase(id: String) -> bool:
	return _said(NOT_YOURS) if on() and _not_yours(id) else _erase(id)

# On sait déjà que c'est à ce joueur : le redemander à chaque fois relirait toute la Poubelle.
static func _erase(id: String) -> bool:
	var going := {}
	stop_measuring()
	if not _said(GONE if not on() else _alone(_start_erase.bind(id, going))):
		return false
	_finish_erase(going.path)
	return true

# Tout ce que le jeu reconnaît, et que ce joueur voit. only : seulement ces numéros-là, ceux que la question a comptés ; le jeu a pu en jeter d'autres depuis.
# Faux : quelque chose reste (last_error).
static func erase_all(only: Variant = null) -> bool:
	var wrong := ""
	for item: Dictionary in items().filter(func(each: Dictionary) -> bool: return only == null or each.id in only):
		if item.kind.is_empty():
			wrong = UNKNOWN
		elif not _erase(item.id):
			wrong = last_error
	return _said(wrong)

# Un autre nom d'abord : la liste ne le montre plus, et Windows refuse si un seul de ses fichiers est tenu. Rien n'est alors effacé.
# alone : tout seul, au bout des jours ; regardé une dernière fois.
static func _start_erase(id: String, going: Dictionary, alone := false) -> String:
	var found := _open(id)
	if found.is_empty() or (alone and _verdict(found, days(), _now()) != ERASE):
		return GONE
	# Autre chose à la place du monde de cette note (_look_renamed).
	if found.sure and found.kind.is_empty():
		return UNKNOWN
	var others := _others(found)
	if not others.is_empty():
		return OTHERS % others[0]
	var path: String = found.place.get_base_dir().path_join("%s%s-%08x" % [ERASING, _bare(found.name), randi()])
	if not _move(found.place, path):
		return USED % _name_of(found)
	if not found.sure:
		# Une note qui se lit : le prochain départ peut finir (tidy).
		_write(path, {"etat": ERASING})
	going.path = path
	return ""

# Ce que le joueur a glissé à côté dans l'explorateur : jamais effacé avec.
static func _others(found: Dictionary) -> Array:
	if found.thing == found.place:
		return []
	var home: String = found.thing.get_base_dir()
	var low := home.get_file() == OLD_HOME
	var mine: Array = [COPIES, NOTE, NOTE + ".tmp", NOTE + Files.COPIED, OLD_HOME if low else found.thing.get_file()]
	var beside := (Folders.names_in(home) + Folders.names_in(home, true)).filter(func(name: String) -> bool: return name != found.thing.get_file()) if low else []
	return ((Folders.names_in(found.place) + Folders.names_in(found.place, true)).filter(func(name: String) -> bool: return not name in mine) + beside).filter(func(name: String) -> bool: return not name.to_lower() in WINDOWS_FILES)

# La note en dernier : coupé avant, le prochain départ finit. Faux : il reste quelque chose.
static func _finish_erase(path: String) -> bool:
	var dir := DirAccess.open(path) if _within(path) and not _is_link(path) else null
	if dir == null:
		return false
	dir.include_hidden = true
	for name in dir.get_directories():
		if dir.is_link(name):
			_remove(path.path_join(name))
		else:
			_delete(path.path_join(name), path)
	for name in dir.get_files():
		if name != NOTE:
			_remove(path.path_join(name))
	return Folders.names_in(path).is_empty() and Folders.names_in(path, true).size() <= 1 and _remove(path.path_join(NOTE), true) and _remove(path)

static func _within(path: String) -> bool:
	return on() and path == path.simplify_path() and [folder(), game_folder()].any(func(home: String) -> bool: return path.begins_with(home + "/" + ERASING))

# Ce dossier et tout ce qu'il contient ; un lien : lui seul, jamais ce qu'il montre. short : un dossier à l'adresse courte, où remonte ce qui est trop
# profond (au-delà de 252 lettres, le moteur croit un dossier vide).
static func _delete(path: String, short: String) -> void:
	if stopping or not _within(path):
		return
	if Folders.wide(path) > Folders.DEEPEST:
		var up := short.path_join(".profond-%d-%08x" % [Time.get_ticks_usec(), randi()])
		if path.get_base_dir() == short or DirAccess.rename_absolute(path, up) != OK:
			return
		path = up
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.include_hidden = true
	for name in dir.get_directories():
		if dir.is_link(name):
			_remove(path.path_join(name))
		else:
			_delete(path.path_join(name), short)
	for name in dir.get_files():
		_remove(path.path_join(name))
	_remove(path)

# Un fichier, un lien ou un dossier vide. missing : déjà parti, c'est bon aussi.
static func _remove(path: String, missing := false) -> bool:
	if DirAccess.remove_absolute(path) == OK or (missing and not FileAccess.file_exists(path)):
		return true
	# En lecture seule, Windows refuse.
	FileAccess.set_read_only_attribute(path, false)
	return DirAccess.remove_absolute(path) == OK

# --- Au calme : finir ce qui a été coupé, annoncer, effacer ce qui est échu ---

const ANNOUNCE := "annoncer"
const FORGET := "oublier"
const REDATE := "redater"
const ERASE := "effacer"

# Ce qu'il faut faire d'une chose, ou "". Une horloge fausse n'efface jamais rien d'un coup :
# - avant la naissance de la Poubelle, l'horloge est fausse : rien ;
# - une date impossible (avant cette naissance, ou dans le futur) repart d'aujourd'hui ;
# - échue, elle est d'abord annoncée ; elle s'efface à une autre ouverture, un jour plus tard au moins ; une annonce dans le futur repart de zéro.
static func _verdict(found: Dictionary, kept: int, now: int) -> String:
	var note: Dictionary = found.note
	if not found.sure or found.kind.is_empty() or not _bare(found.name).is_valid_int() or note.get("etat") != THERE or _number(note.date) <= 0 or now < BORN:
		return ""
	var date := _number(note.date)
	if date < BORN or date > now + DAY:
		return REDATE
	if kept <= 0 or now - date < kept * DAY:
		return FORGET if note.has("annonce") else ""
	var said := _number(note.get("annonce"))
	if said < date or said > now:
		return ANNOUNCE
	return ERASE if now - said >= DAY and not _announced.has(note.get("cle")) and _others(found).is_empty() else ""

# Long : dans un fil. Personne n'attend sa réponse : last_error ne change pas.
static func tidy() -> void:
	if _names().is_empty():
		return
	var started := []
	var due := []
	var view: Dictionary = Players.view()
	_alone(func() -> String:
		for name: String in _names():
			if _bare(name).begins_with(ERASING):
				if Folders.read(_place_of(name).path_join(NOTE)).is_empty():
					# Coupé juste avant la fin : seulement s'il est vide.
					DirAccess.remove_absolute(_place_of(name))
				else:
					started.append(_place_of(name))
				continue
			_settle(name)
			var found := _look(name)
			var verdict := _verdict(found, days(), _now())
			if verdict in [ANNOUNCE, ERASE] and _waits(found):
				verdict = ""
			# Annoncé par un ancien programme, qui ne connaît pas les joueurs : celui à qui c'est ne l'a peut-être pas vu.
			if verdict == ERASE and not view.is_empty() and found.note.get("annonce_sue") != found.note.annonce:
				verdict = ANNOUNCE
			if verdict == ERASE:
				due.append(_id_of(found))
			# Un autre joueur ne verrait pas l'annonce : elle attend celui à qui c'est, sinon ça partirait sans qu'il l'ait su.
			elif not verdict.is_empty() and (verdict != ANNOUNCE or _is_mine(found, view)):
				_apply(found, verdict)
		return "")
	for path: String in started:
		_finish_erase(path)
	for id: String in due:
		var going := {}
		if not stopping and _alone(_start_erase.bind(id, going, true)).is_empty():
			_finish_erase(going.path)
	for item: Dictionary in items(true):
		if item.size < 0 and not stopping:
			measure(item.id)

# Un pinceau, une qualité ou une personne : un OrbMeka Bureau qui ne les montre pas ne peut pas annoncer qu'ils partent. Le jeu les laisse donc à celui qui les montre (0.1.4).
static func _waits(found: Dictionary) -> bool:
	return found.kind in WAITING and not Instances.Desk.on()

static func _apply(found: Dictionary, verdict: String) -> void:
	var note: Dictionary = found.note
	note.erase("annonce")
	note.erase("annonce_sue")
	if verdict == ANNOUNCE:
		note.annonce = _now()
		note.annonce_sue = note.annonce
		_announced[note.get("cle")] = true
	elif verdict == REDATE:
		note.date = _now()
	_write(found.place, note)

# Coupé en route (programme tué, courant) : le disque dit où est la chose.
static func _settle(name: String) -> void:
	var found := _look(name)
	var note: Dictionary = found.note
	if not found.sure:
		# Un numéro pris, coupé avant sa note, ou en l'écrivant : seulement s'il n'y a rien d'autre.
		if _bare(name).is_valid_int():
			if Folders.names_in(found.place).is_empty() and Folders.names_in(found.place, true) == [NOTE + ".tmp"]:
				DirAccess.remove_absolute(found.place.path_join(NOTE + ".tmp"))
			DirAccess.remove_absolute(found.place)
	elif _is_old(note):
		_settle_old(found)
	elif note.get("etat") == LEAVING and not found.thing.is_empty():
		_stay_here(found.place, note)
	elif note.get("etat") == LEAVING:
		# Le monde est revenu ; ses copies ou sa ligne, pas encore. Son instance repartie entre-temps : la note attend.
		var path := _find_instance(note.vers, _living()) if note.get("vers") is Dictionary else ""
		if not path.is_empty():
			_in_instance(path, func(data: String) -> String: return "" if _arrive(found.place, note, data) else GONE)
	elif found.thing.is_empty() and not found.copies:
		# Jamais arrivée, déjà revenue, ou reprise dans l'explorateur.
		_drop(found.place)
	elif note.get("etat") != THERE and _follow(found):
		note.etat = THERE
		_write(found.place, note)

# Un monde des « Anciennes versions du jeu » : ici, il y reste ; à sa place, sa ligne y revient. Repris dans l'explorateur : pareil, s'il est bien à sa place.
static func _settle_old(found: Dictionary) -> void:
	var note: Dictionary = found.note
	if found.thing.is_empty() or found.kind.is_empty():
		var going: bool = note.etat == LEAVING and note.get("vers") is Dictionary and note.vers.has_all(["liste", "dossier", "id", "nom"])
		load(OLD).alone(func() -> String: return "" if _back_home(found.place, note, note.vers if going else load(OLD).home_of(note), note.etat == THERE) else GONE)
	elif note.etat == LEAVING:
		_stay_old(found, note)
	elif note.etat != THERE:
		note.etat = THERE
		_write(found.place, note)

# Le monde est ici, ses copies encore dans son instance : elles le suivent, sauf s'il y est revenu. Faux : pas maintenant.
static func _follow(found: Dictionary) -> bool:
	var note: Dictionary = found.note
	var home := str(note.get("copies", ""))
	var path := _find_instance(note, _living())
	if home.is_empty() or home != home.get_file() or found.copies or path.is_empty():
		return true
	return _in_instance(path, func(data: String) -> String:
		var from := Folders.copies_root(data).path_join(home)
		if str(Folders.read(from.path_join(Folders.COPIES_NOTE)).get("id", "")) != str(note.get("id", "")) or Folders.scan(data).worlds.any(func(each: Dictionary) -> bool: return str(each.base.get("id", "")) == note.id):
			return ""
		return "" if _move(from, found.place.path_join(COPIES)) else GONE).is_empty()
