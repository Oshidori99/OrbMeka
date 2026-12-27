extends RefCounted
# Launcher (0.0.4) : liste les Releases GitHub, télécharge la version choisie (zip Windows) dans
# user://launcher/<version>/, puis la lance. Windows seulement (caché dans la version Web).
# 0.0.4.18 : dépôt public : passe directement par Internet (API GitHub, sans compte ni jeton) ;
# GitHub CLI (gh), s'il est connecté, reste en secours (dépôt privé, Internet indisponible).
# Les textes des versions viennent de docs/HISTORIQUE.txt : celui du jeu ouvert, complété par celui de main sur GitHub.
const Desk = preload("res://scripts/launcher/desk.gd")
const REPO := "Oshidori99/OrbMeka"
# Dossier des versions installées (les tests en prennent un autre).
static var root := "user://launcher"
# 0.1.3.3 (#442) : la note du retour (retour.json) de l'instance choisie ; "" : dans root, comme toujours.
static var notes := ""
# 0.1.3.5 (#445) : chaque instance a ses propres versions du jeu, dans son dossier (instances.gd : versions_of) ; "" : celles du jeu principal, dans root.
static var home := ""
# À partir de cette version, le jeu reconnaît tout seul l'instance où il est rangé. Une plus ancienne, ouverte d'un double-clic, irait dans les mondes
# du jeu principal : dans une instance, son programme a une autre fin de nom, que Windows ne sait pas ouvrir ; le launcher, lui, la lance quand même.
const KNOWS_ITS_PLACE := "0.1.3.5"
# La 0.1.3.5 le reconnaît, mais seulement à l'ancienne place (instances.gd : OLD_VERSIONS) : son programme a donc aussi cette autre fin.
const OPENS_AT_HOME := "0.1.3.6"
const SEALED := "jeu"
const LOCAL_HISTORY := "res://docs/HISTORIQUE.txt"
const GH_PATHS := ["C:/Program Files/GitHub CLI/gh.exe", "gh"]
const API_RELEASES := "https://api.github.com/repos/%s/releases?per_page=100&page=%d"
const RAW_HISTORY := "https://raw.githubusercontent.com/%s/main/docs/HISTORIQUE.txt"
# La page où télécharger la dernière version (écran de départ du Web, 0.1.3.6).
const DOWNLOADS := "https://github.com/" + REPO + "/releases/latest"
const ZIP_URL := "https://github.com/%s/releases/download/v%s/OrbMeka-%s-windows.zip"
const HTTP_TIMEOUT_MS := 60000
# 0.0.4.21 (sécurité) : seulement des numéros de version simples (pas de chemin piégé), seulement des
# serveurs de GitHub, et chaque zip vérifié avec l'empreinte SHA-256 publiée par GitHub avant d'être ouvert.
const VERSION_PATTERN := "^\\d+(\\.\\d+){1,5}$"
const ALLOWED_HOSTS := ["github.com", "api.github.com", "raw.githubusercontent.com", "objects.githubusercontent.com", "release-assets.githubusercontent.com", "codeload.github.com"]

# Versions connues, de la plus récente à la plus ancienne : {"version", "name"}.
var versions: Array = []:
	set(value):
		versions = value
		var read := {}
		for item: Dictionary in value:
			read[item.version] = item.name
		published = read
# Les mêmes, par numéro : {version: nom} (une longue liste n'est plus parcourue pour chaque ligne).
var published := {}
# Empreintes des zips Windows, lues dans l'API GitHub : {version: "sha256:…"}.
var digests: Dictionary = {}
# 0.1.1.2 (#419) : tout le contenu de chaque version (entries_from_history), pour le « i » du launcher.
var entries: Dictionary = {}
var error := ""

static func supported() -> bool:
	return OS.has_feature("windows") and not OS.has_feature("web")

static func current_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))

static func notes_folder() -> String:
	return root if notes.is_empty() else notes

# Le dossier des versions du jeu de ce launcher-ci.
static func place() -> String:
	return root if home.is_empty() else home

static func knows_its_place(version: String) -> bool:
	return not older(version, KNOWS_ITS_PLACE)

static func valid_version(version: String) -> bool:
	return RegEx.create_from_string(VERSION_PATTERN).search(version) != null

# Groupe d'affichage : les trois premiers nombres (« 0.0.3 » pour 0.0.3.27).
static func group_of(version: String) -> String:
	return ".".join(version.split(".").slice(0, 3))

# « 0.0.3.27 — Titre » de l'historique → {"0.0.3.27": "Titre"}.
static func names_from_history(text: String) -> Dictionary:
	var result := {}
	var pattern := RegEx.create_from_string("^(\\d+(?:\\.\\d+)+) — (.+)$")
	for line in text.split("\n"):
		var found := pattern.search(line.strip_edges())
		if found != null:
			result[found.get_string(1)] = found.get_string(2)
	return result

# 0.1.1.2 (#419) : tout l'historique : {version: {"title": première ligne, "points": lignes « - … » sans leur tiret,
# "more": autres lignes}}. Nouveau format : un titre court, puis un point par nouveauté ; avant : tout sur la première ligne
# (les toutes premières versions : quelques lignes sous le titre). Une ligne vide finit une version.
static func entries_from_history(text: String) -> Dictionary:
	var result := {}
	var pattern := RegEx.create_from_string("^(\\d+(?:\\.\\d+)+) — (.+)$")
	var entry := {}
	for raw in text.split("\n"):
		var line := raw.strip_edges()
		var found := pattern.search(line)
		if found != null:
			entry = {"title": found.get_string(2), "points": [], "more": []}
			result[found.get_string(1)] = entry
		elif line.is_empty() or line.begins_with("==="):
			entry = {}
		elif not entry.is_empty():
			if line.begins_with("- "):
				entry.points.append(line.substr(2).strip_edges())
			else:
				entry.more.append(line)
	return result

# Titre court pour les listes : celui du nouveau format tel quel ; une ancienne longue ligne s'arrête à son premier « : »,
# et si elle n'en a pas, au dernier mot avant TITLE_MAX lettres (« … »). Le « i » montre toujours tout.
const TITLE_MAX := 110

static func short_title(title: String, has_points := false) -> String:
	if has_points:
		return title
	var short := title.get_slice(" : ", 0).strip_edges()
	if short.length() <= TITLE_MAX:
		return short
	return short.left(short.rfind(" ", TITLE_MAX)).rstrip(" ,;:(") + "…"

# Les textes de GitHub (main), complétés et corrigés par ceux du jeu ouvert : une version sur « dev » a déjà ses points.
static func merged_entries(online: String, local: String) -> Dictionary:
	var result := entries_from_history(online)
	result.merge(entries_from_history(local), true)
	return result

func _use_history(tags: Array, online: String) -> void:
	var read := merged_entries(online, FileAccess.get_file_as_string(LOCAL_HISTORY))
	var names := {}
	for version in read:
		names[version] = read[version].title
	entries = read
	versions = build_list(tags, names)

func entry_of(version: String) -> Dictionary:
	# Pas encore de liste lue (hors ligne) : au moins l'historique du jeu ouvert.
	if entries.is_empty():
		entries = entries_from_history(FileAccess.get_file_as_string(LOCAL_HISTORY))
	return entries.get(version, {})

# Le nom à montrer dans la liste (name : celui de build_list, si la version n'est pas dans l'historique).
func title_of(version: String, name := "") -> String:
	var found := entry_of(version)
	if found.is_empty() or (not name.is_empty() and name != found.title):
		return short_title(name)
	return short_title(found.title, not found.points.is_empty())

# « 0.0.9.61 » avant « 0.1.1.2 » : nombre par nombre.
static func older(a: String, b: String) -> bool:
	var left := a.split(".")
	var right := b.split(".")
	for index in range(mini(left.size(), right.size())):
		if int(left[index]) != int(right[index]):
			return int(left[index]) < int(right[index])
	return left.size() < right.size()

# Ce que montre le « i » : la version, puis (depuis NOTES_TOGETHER : une Release sur trois versions) celles faites depuis la
# Release d'avant, jamais publiées à part. De la plus récente à la plus ancienne.
const NOTES_TOGETHER := "0.1.1.2"

func notes_of(version: String) -> Array:
	if entry_of(version).is_empty():
		return []
	var result := [version]
	var released := versions.map(func(item: Dictionary) -> String: return item.version)
	if not version in released:
		return result
	var before := entries.keys().filter(func(other: String) -> bool: return older(other, version) and not older(other, NOTES_TOGETHER))
	before.sort_custom(func(a: String, b: String) -> bool: return older(b, a))
	for other: String in before:
		if other in released:
			break
		result.append(other)
	return result

# Liste des versions à partir des tags des Releases (« v0.0.3.27 ») et des noms.
static func build_list(tags: Array, names: Dictionary) -> Array:
	var result := []
	for tag in tags:
		var version := str(tag).trim_prefix("v")
		if not valid_version(version):
			continue
		result.append({"version": version, "name": names.get(version, "")})
	return result

# Dernières versions jouées (0.0.4.1), la plus récente en dernier : versions-jouees.json, à côté de la note du retour.
const PLAYED_MAX := 6

static func played_path() -> String:
	return notes_folder().path_join("versions-jouees.json")

static func played(path := played_path()) -> Array:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if not data is Array:
		return []
	return data.filter(func(item): return item is String).slice(-PLAYED_MAX)

static func note_played(version: String) -> void:
	# Tenue un instant par un autre programme (0.1.3.9 : le jeu et le bureau) : l'écrire effacerait les autres versions.
	if FileAccess.file_exists(played_path()) and FileAccess.open(played_path(), FileAccess.READ) == null:
		return
	var list := played()
	list.erase(version)
	list.append(version)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(notes_folder()))
	var file := FileAccess.open(played_path(), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(list.slice(-PLAYED_MAX)))
		file.close()

static func folder(version: String) -> String:
	return place().path_join(version) if valid_version(version) else ""

# Exécutable installé de cette version, ou "" si elle n'est pas encore téléchargée.
static func executable(version: String) -> String:
	if folder(version).is_empty():
		return ""
	var program := _program_in(folder(version))
	return "" if program.is_empty() else ProjectSettings.globalize_path(program)

static func _program_in(path: String) -> String:
	var dir := DirAccess.open(path)
	if dir == null:
		return ""
	for file in dir.get_files():
		if file.get_extension().to_lower() in ["exe", SEALED] and not file.to_lower().contains("console") and not is_desk(file):
			return path.path_join(file)
	return ""

# OrbMeka Bureau (0.1.3.9, #237) n'est jamais une version du jeu, même posé à côté d'une par le joueur : par ordre alphabétique, il passerait devant OrbMeka.exe.
# Téléchargé deux fois aussi : « OrbMeka-Bureau (1).exe ».
static func is_desk(words: String) -> bool:
	return words.to_lower().contains(Desk.PROGRAM.get_basename().to_lower())

# Le nom d'un programme là où il va (at : un dossier de versions du jeu).
static func program_name(file: String, version: String, at: String) -> String:
	return file.get_basename() + "." + (SEALED if at != root and older(version, OPENS_AT_HOME) else "exe")

static func gh() -> String:
	for path in GH_PATHS:
		if path == "gh" or FileAccess.file_exists(path):
			return path
	return ""

static func _run(arguments: Array) -> Dictionary:
	var output := []
	var code := OS.execute(gh(), PackedStringArray(arguments), output, true)
	return {"code": code, "text": "".join(output)}

# Lit les Releases et les noms (bloquant : appelé dans un fil à part) : Internet d'abord, gh sinon.
func refresh() -> bool:
	error = ""
	if refresh_online():
		return true
	var listed := _run(["release", "list", "-R", REPO, "-L", "500", "--json", "tagName", "-q", ".[].tagName"])
	if listed.code != 0:
		error = "Versions indisponibles : pas d'Internet, ou GitHub injoignable (GitHub CLI non connecté en secours)."
		return false
	# Contenu en base64 : les accents et « — » arrivent intacts, quelle que soit la console.
	var history := _run(["api", "repos/%s/contents/docs/HISTORIQUE.txt" % REPO, "-q", ".content"])
	var encoded: String = history.text.replace("\n", "").replace("\r", "").strip_edges()
	var text: String = Marshalls.base64_to_utf8(encoded) if history.code == 0 else ""
	_use_history(Array(listed.text.strip_edges().split("\n", false)), text)
	return true

# --- Télécharger une version (0.1.3.2, #273) : le zip est écrit sur le disque au fur et à mesure, tout se prépare dans
# <root>/<version>-en-cours (nom refusé par valid_version : jamais vu comme installé), renommé seulement une fois complet. ---
const DRAFT_SUFFIX := "-en-cours"
const DRAFT_AGE := 86400
# Morceaux lus ou écrits en une fois : quelques millisecondes, l'annulation est regardée entre deux.
const PIECE := 262144
const NO_ROOM := "Plus assez de place sur le disque pour la version %s."
const BAD_ZIP := "Fichier téléchargé abîmé : version %s non installée."

# Où en est install() : lu par la page pendant que le fil travaille. "" au repos, "bring" (reprise d'une version déjà sur ce PC), "download", puis
# "unpack" ; got et total en octets (zip reçu, puis fichiers décompressés), total à 0 tant qu'il est inconnu.
var step := ""
var got := 0
var total := 0
var cancelled := false

static func draft(version: String) -> String:
	return folder(version) + DRAFT_SUFFIX if valid_version(version) else ""

# Télécharge et installe la version Windows (bloquant, fil à part) : Internet d'abord, gh sinon. Vrai si elle est installée.
func install(version: String) -> bool:
	return install_with(version, _download)

# Demandé par le joueur (fil principal) : install() s'arrête en moins de 0,1 s, efface ce qu'il a commencé et renvoie faux.
func cancel() -> void:
	cancelled = true

func is_cancelled() -> bool:
	return cancelled

# fetch(version, chemin du zip) -> bool met le zip sur le disque (les tests donnent le leur, sans Internet).
func install_with(version: String, fetch: Callable) -> bool:
	error = ""
	cancelled = false
	got = 0
	total = 0
	step = "bring"
	var ok := bring(version, place())
	if not ok and not cancelled:
		got = 0
		total = 0
		step = "download"
		ok = _install(version, fetch)
	if cancelled and not ok:
		error = ""
	step = ""
	return ok

func _install(version: String, fetch: Callable) -> bool:
	if not valid_version(version):
		error = "Numéro de version refusé : " + version.left(40)
		return false
	if not executable(version).is_empty():
		return true
	var dir := ProjectSettings.globalize_path(draft(version))
	var zip_path := dir.path_join("OrbMeka-%s-windows.zip" % version)
	# Un zip impossible à effacer est encore ouvert : un autre launcher télécharge la même version, on lui laisse son dossier.
	if FileAccess.file_exists(zip_path) and DirAccess.remove_absolute(zip_path) != OK:
		error = "La version %s est déjà en cours de téléchargement dans un autre launcher." % version
		return false
	if not _clear(dir) or DirAccess.make_dir_recursive_absolute(dir) != OK:
		error = "Impossible d'écrire dans le dossier des versions."
		return false
	var ok: bool = fetch.call(version, zip_path) and _check_digest(version, zip_path) and _unpack(version, zip_path, dir) and _name_program(version, dir) and _publish(version, dir)
	if not ok:
		_clear(dir)
	return ok

func _name_program(version: String, dir: String) -> bool:
	var program := _program_in(dir)
	if program.is_empty():
		return true
	var wanted := dir.path_join(program_name(program.get_file(), version, place()))
	return program == wanted or _retry(func() -> bool: return DirAccess.rename_absolute(program, wanted) == OK, is_cancelled)

# --- Reprendre une version déjà sur ce PC (0.1.3.5, #445) : rien à télécharger, et presque aucune place prise en plus ---

# Où elle est déjà : sources(version) -> [[fichiers, le programme d'abord]…] (instances.gd : sources). Vide : seulement par Internet.
static var sources := Callable()


# Met cette version dans un dossier de versions du jeu (at) ; bloquant, fil à part. Faux : elle n'est nulle part sur ce PC, ou rien n'a pu être écrit ;
# il ne reste alors rien de commencé.
func bring(version: String, at: String) -> bool:
	if not sources.is_valid() or not valid_version(version) or at.is_empty():
		return false
	var target := ProjectSettings.globalize_path(at.path_join(version))
	if not _program_in(target).is_empty():
		return true
	var dir := target + DRAFT_SUFFIX
	for files: Array in sources.call(version):
		if cancelled or not _clear(dir) or DirAccess.make_dir_recursive_absolute(dir) != OK:
			return false
		var pairs := []
		for number in range(files.size()):
			pairs.append([files[number], dir.path_join(program_name(files[number].get_file(), version, at) if number == 0 else files[number].get_file())])
		if _same_files(pairs) or _copy_files(pairs):
			# Le reste d'un ancien téléchargement raté, sans programme, laisse sa place.
			if _clear(target) and _retry(func() -> bool: return DirAccess.rename_absolute(dir, target) == OK, is_cancelled):
				return true
		_clear(dir)
	return false

# Le même fichier à deux endroits (lien physique de Windows) : il ne prend sa place qu'une fois, et reste entier là où on ne l'efface pas. Un seul
# programme pour tous ; les chemins passent par des variables, comme pour les liens des instances. Faux : autre disque, ou autre système.
static func _same_files(pairs: Array) -> bool:
	if not OS.has_feature("windows"):
		return false
	var words := PackedStringArray()
	for number in range(pairs.size()):
		OS.set_environment("ORBMEKA_DE%d" % number, "\"%s\"" % str(pairs[number][0]).replace("/", "\\"))
		OS.set_environment("ORBMEKA_VERS%d" % number, "\"%s\"" % str(pairs[number][1]).replace("/", "\\"))
		words.append("mklink /H !ORBMEKA_VERS%d! !ORBMEKA_DE%d!" % [number, number])
	OS.execute("cmd.exe", ["/d", "/v:on", "/c", " & ".join(words)])
	for number in range(pairs.size()):
		OS.unset_environment("ORBMEKA_DE%d" % number)
		OS.unset_environment("ORBMEKA_VERS%d" % number)
	return _all_there(pairs)

static func _all_there(pairs: Array) -> bool:
	return pairs.all(func(pair: Array) -> bool: return FileAccess.file_exists(pair[1]) and FileAccess.get_size(pair[1]) == FileAccess.get_size(pair[0]))

func _copy_files(pairs: Array) -> bool:
	total = 0
	got = 0
	for pair: Array in pairs:
		total += maxi(FileAccess.get_size(pair[0]), 0)
	if pairs.is_empty() or not _has_room(str(pairs[0][1]).get_base_dir(), total):
		return false
	for pair: Array in pairs:
		# Jamais écrire dans un fichier déjà là : c'est peut-être le même que l'original.
		if FileAccess.file_exists(pair[1]) and DirAccess.remove_absolute(pair[1]) != OK:
			return false
		var from := FileAccess.open(pair[0], FileAccess.READ)
		var to := FileAccess.open(pair[1], FileAccess.WRITE)
		if from == null or to == null:
			return false
		while from.get_position() < from.get_length():
			var piece := from.get_buffer(PIECE)
			if cancelled or piece.is_empty() or not to.store_buffer(piece):
				return false
			got += piece.size()
		# Fermé avant d'être mesuré : sur un disque plein, la fin peut manquer.
		to.close()
	return _all_there(pairs)

# Le zip, de GitHub au disque : jamais entier en mémoire (85 Mo).
func _download(version: String, zip_path: String) -> bool:
	# Ouvert avant la connexion : c'est ce qui dit aux autres launchers que ce dossier sert.
	var file := FileAccess.open(zip_path, FileAccess.WRITE)
	if file == null:
		error = "Impossible d'écrire dans le dossier des versions."
		return false
	var answer := _open(ZIP_URL % [REPO, version, version], is_cancelled)
	if cancelled:
		return false
	if answer.code != 200:
		file.close()
		return _download_with_gh(version, zip_path, answer.code)
	var client: HTTPClient = answer.client
	total = maxi(client.get_response_body_length(), 0)
	if not _has_room(zip_path.get_base_dir(), total):
		error = NO_ROOM % version
		return false
	while true:
		var chunk := _next_chunk(client, is_cancelled)
		if chunk.is_empty():
			break
		if not file.store_buffer(chunk):
			error = NO_ROOM % version
			return false
		got += chunk.size()
	client.close()
	if cancelled:
		return false
	if got == 0 or (total > 0 and got != total):
		error = "Téléchargement coupé en route : la connexion s'est arrêtée."
		return false
	file.flush()
	if file.get_length() != got:
		error = NO_ROOM % version
		return false
	return true

# Secours : GitHub CLI, sans progression. Un processus à part, et non _run : il peut être arrêté si le joueur annule.
func _download_with_gh(version: String, zip_path: String, code: int) -> bool:
	var pid := OS.create_process(gh(), PackedStringArray(["release", "download", "v" + version, "-R", REPO, "-p", zip_path.get_file(), "-D", zip_path.get_base_dir(), "--clobber"]))
	while pid > 0 and OS.is_process_running(pid):
		if cancelled:
			OS.kill(pid)
			return false
		OS.delay_msec(50)
	if pid > 0 and OS.get_process_exit_code(pid) == 0:
		return true
	match code:
		0:
			error = "Téléchargement impossible : pas d'Internet, ou GitHub ne répond pas."
		404:
			error = "La version %s n'existe pas pour Windows sur GitHub." % version
		_:
			error = "GitHub refuse le téléchargement pour le moment (code %d)." % code
	return false

# 0.0.4.21 : zip vérifié avec l'empreinte publiée par GitHub ; différent : effacé, jamais ouvert.
func _check_digest(version: String, zip_path: String) -> bool:
	if digests.has(version) and not digest_matches(zip_path, digests[version], is_cancelled):
		error = "Fichier téléchargé abîmé ou modifié (empreinte différente) : version %s non installée." % version
		return false
	return not cancelled

# Contenu à plat : seul le nom du fichier compte (le zip contient l'exe et ses fichiers).
func _unpack(version: String, zip_path: String, dir: String) -> bool:
	got = 0
	total = 0
	step = "unpack"
	var zip := FileAccess.open(zip_path, FileAccess.READ)
	var files := _zip_files(zip) if zip != null else []
	if files.is_empty():
		error = BAD_ZIP % version
		return false
	for item: Dictionary in files:
		total += item.size
	if not _has_room(dir, total):
		error = NO_ROOM % version
		return false
	for item: Dictionary in files:
		var out := FileAccess.open(dir.path_join(item.name), FileAccess.WRITE) if item.name != zip_path.get_file() else null
		if out == null:
			error = "Impossible d'écrire dans le dossier des versions."
			return false
		var problem := _unpack_file(zip, item, out)
		if cancelled:
			return false
		if not problem.is_empty():
			error = problem % version
			return false
	zip.close()
	return _retry(func() -> bool: return DirAccess.remove_absolute(zip_path) == OK, is_cancelled)

# Un fichier du zip, morceau par morceau : ZIPReader rend chaque fichier entier (plus de 100 Mo en mémoire, sans pouvoir annuler).
# Renvoie "" ou le texte de l'erreur. Les données d'un zip sont celles d'un gzip sans son début ni sa fin : on les ajoute,
# et Godot vérifie alors aussi la somme de contrôle.
func _unpack_file(zip: FileAccess, item: Dictionary, out: FileAccess) -> String:
	zip.seek(item.offset)
	if zip.get_32() != 0x04034b50:
		return BAD_ZIP
	zip.seek(item.offset + 26)
	var name_size := zip.get_16()
	var extra_size := zip.get_16()
	zip.seek(item.offset + 30 + name_size + extra_size)
	var gzip: StreamPeerGZIP = null
	var pending := PackedByteArray()
	if item.packed_as == 8:
		gzip = StreamPeerGZIP.new()
		gzip.start_decompression(false, PIECE * 4)
		pending = PackedByteArray([0x1f, 0x8b, 8, 0, 0, 0, 0, 0, 0, 255])
	var left: int = item.packed
	var written := 0
	while left > 0 or not pending.is_empty():
		if cancelled:
			return ""
		if pending.is_empty():
			pending = zip.get_buffer(mini(left, PIECE))
			if pending.is_empty():
				return BAD_ZIP
			left -= pending.size()
			if left == 0 and gzip != null:
				var end := pending.size()
				pending.resize(end + 8)
				pending.encode_u32(end, item.crc)
				pending.encode_u32(end + 4, item.size)
		var data := pending
		if gzip == null:
			pending = PackedByteArray()
		else:
			var sent := gzip.put_partial_data(pending)
			data = gzip.get_partial_data(gzip.get_available_bytes())[1]
			if sent[0] != OK or (sent[1] == 0 and data.is_empty()):
				return BAD_ZIP
			pending = pending.slice(sent[1])
		written += data.size()
		if written > item.size:
			return BAD_ZIP
		if not data.is_empty() and not out.store_buffer(data):
			return NO_ROOM
		got += data.size()
	out.flush()
	if out.get_length() != written:
		return NO_ROOM
	return "" if written == item.size else BAD_ZIP

# Liste des fichiers d'un zip, lue à sa fin : {"name", "offset", "packed", "size", "packed_as", "crc"} ; [] si quelque chose cloche.
static func _zip_files(zip: FileAccess) -> Array:
	var length := zip.get_length()
	var tail_size := mini(length, 65557)
	zip.seek(length - tail_size)
	var tail := zip.get_buffer(tail_size)
	var end := tail_size - 22
	while end >= 0 and tail.decode_u32(end) != 0x06054b50:
		end -= 1
	if end < 0:
		return []
	var list_size := tail.decode_u32(end + 12)
	var list_start := tail.decode_u32(end + 16)
	if list_start + list_size > length:
		return []
	zip.seek(list_start)
	var list := zip.get_buffer(list_size)
	var result := []
	var at := 0
	for index in range(tail.decode_u16(end + 10)):
		if at + 46 > list.size() or list.decode_u32(at) != 0x02014b50:
			return []
		var name_end := at + 46 + list.decode_u16(at + 28)
		if name_end > list.size():
			return []
		var path := list.slice(at + 46, name_end).get_string_from_utf8()
		var item := {"name": path.get_file(), "offset": list.decode_u32(at + 42), "packed": list.decode_u32(at + 20), "size": list.decode_u32(at + 24), "packed_as": list.decode_u16(at + 10), "crc": list.decode_u32(at + 16)}
		var locked := list.decode_u16(at + 8) & 1 == 1
		at = name_end + list.decode_u16(at + 30) + list.decode_u16(at + 32)
		if path.ends_with("/") or path.ends_with("\\"):
			continue
		# Mot de passe, autre compression, taille impossible ou nom piégé : tout est refusé.
		if locked or not item.packed_as in [0, 8] or item.offset + item.packed > length or not item.name.is_valid_filename():
			return []
		result.append(item)
	return result

# Dernière étape : le dossier complet prend son vrai nom, d'un coup.
func _publish(version: String, dir: String) -> bool:
	if _program_in(dir).is_empty():
		error = "Aucun programme trouvé dans la version " + version
		return false
	# Un autre launcher a fini avant : la sienne reste.
	if not executable(version).is_empty():
		_clear(dir)
		return true
	# Un dossier sans programme : le reste d'un ancien téléchargement raté.
	var target := ProjectSettings.globalize_path(folder(version))
	if cancelled:
		return false
	if not _clear(target) or not _retry(func() -> bool: return DirAccess.rename_absolute(dir, target) == OK, is_cancelled):
		error = "Impossible de finir l'installation : le dossier de la version %s est utilisé par un autre programme." % version
		return false
	if cancelled:
		_clear(target)
		return false
	return true

# Efface les téléchargements abandonnés (launcher fermé en route) de plus d'un jour ; un plus récent sert peut-être en ce moment
# à un autre launcher.
static func clean_drafts(age := DRAFT_AGE) -> void:
	if not DirAccess.dir_exists_absolute(place()):
		return
	for name in DirAccess.get_directories_at(place()):
		if not name.ends_with(DRAFT_SUFFIX) or not valid_version(name.trim_suffix(DRAFT_SUFFIX)):
			continue
		var dir := ProjectSettings.globalize_path(place().path_join(name))
		var latest := FileAccess.get_modified_time(dir)
		for file in DirAccess.get_files_at(dir):
			latest = maxi(latest, FileAccess.get_modified_time(dir.path_join(file)))
		if Time.get_unix_time_from_system() - latest > age:
			_remove_tree(dir)

# Un antivirus garde souvent un fichier tout neuf ouvert un instant : on réessaie, 3 s au plus.
static func _retry(action: Callable, stop := Callable()) -> bool:
	for attempt in range(30):
		if action.call():
			return true
		if stop.is_valid() and stop.call():
			return false
		OS.delay_msec(100)
	return false

static func _clear(path: String) -> bool:
	return _retry(func() -> bool: return not DirAccess.dir_exists_absolute(path) or _remove_tree(path))

# Place libre inconnue (0) : on essaie, l'écriture dira le reste.
static func _has_room(path: String, needed: int) -> bool:
	var dir := DirAccess.open(path)
	var free := dir.get_space_left() if dir != null else 0
	return free <= 0 or free > needed

# Lance une version installée ; renvoie son numéro de processus (-1 en cas d'échec).
static func launch(version: String, arguments: Array = []) -> int:
	var path := executable(version)
	if path.is_empty():
		return -1
	return OS.create_process(path, PackedStringArray(_lightly(version, arguments)))

# 0.1.3.10 (#313) : « Relancer en réglages légers », après un plantage : une seule fois. Avant cette version, le jeu ne connaît pas ce mot.
static func _lightly(version: String, arguments: Array) -> Array:
	var reports: GDScript = load("res://scripts/launcher/crash_report.gd")
	var light: bool = reports.light_once and not older(version, reports.SINCE)
	reports.light_once = false
	if not light:
		return arguments
	return arguments + ([] if "--" in arguments else ["--"]) + [reports.Sign.LIGHT]

# 0.0.4.18 : versions et noms par Internet (dépôt public) ; faux si GitHub ne répond pas (privé, hors ligne).
func refresh_online() -> bool:
	var tags := []
	for page in range(1, 6):
		var answer := http_get(API_RELEASES % [REPO, page])
		if answer.code != 200:
			return false
		var page_text: String = answer.body.get_string_from_utf8()
		var page_tags := tags_from_api(page_text)
		tags.append_array(page_tags)
		digests.merge(digests_from_api(page_text), true)
		if page_tags.size() < 100:
			break
	if tags.is_empty():
		return false
	var history := http_get(RAW_HISTORY % REPO)
	_use_history(tags, history.body.get_string_from_utf8() if history.code == 200 else "")
	return true

# 0.0.4.21 : empreintes des zips Windows dans la réponse de l'API : {version: "sha256:…"}.
static func digests_from_api(text: String) -> Dictionary:
	var result := {}
	var data: Variant = JSON.parse_string(text)
	if not data is Array:
		return result
	for release in data:
		if not (release is Dictionary and release.get("tag_name") is String and release.get("assets") is Array):
			continue
		var version: String = release.tag_name.trim_prefix("v")
		for asset in release.assets:
			if asset is Dictionary and str(asset.get("name", "")).ends_with("-windows.zip") and str(asset.get("digest", "")).begins_with("sha256:"):
				result[version] = asset.digest
	return result

# Le fichier a-t-il cette empreinte (« sha256:… ») ? 0.1.3.2 (#273) : lu par morceaux, stop() -> bool peut l'arrêter (faux).
static func digest_matches(path: String, digest: String, stop := Callable()) -> bool:
	var file := FileAccess.open(path, FileAccess.READ) if digest.begins_with("sha256:") else null
	if file == null:
		return false
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	while file.get_position() < file.get_length():
		if stop.is_valid() and stop.call():
			return false
		var piece := file.get_buffer(PIECE)
		if piece.is_empty():
			return false
		hashing.update(piece)
	return hashing.finish().hex_encode() == digest.trim_prefix("sha256:").to_lower()

# Tags des Releases dans la réponse de l'API GitHub (liste JSON), dans le même ordre (récente d'abord).
static func tags_from_api(text: String) -> Array:
	var data: Variant = JSON.parse_string(text)
	if not data is Array:
		return []
	var tags := []
	for release in data:
		if release is Dictionary and release.get("tag_name") is String and not release.get("draft", false):
			tags.append(release.tag_name)
	return tags

# https://hôte/chemin → ["hôte", "/chemin"] ; [] si l'adresse n'est pas en https.
static func split_url(url: String) -> Array:
	if not url.begins_with("https://"):
		return []
	var rest := url.trim_prefix("https://")
	var slash := rest.find("/")
	return [rest, "/"] if slash == -1 else [rest.left(slash), rest.substr(slash)]

# Requête GET bloquante (dans le fil du launcher), en https seulement, redirections suivies (les zips
# des Releases passent par un autre serveur de GitHub). Renvoie {"code", "body"} ; code 0 si échec.
static func http_get(url: String, redirects := 5) -> Dictionary:
	var answer := _open(url, Callable(), redirects)
	var body := PackedByteArray()
	if answer.code != 0:
		while true:
			var chunk := _next_chunk(answer.client, Callable())
			if chunk.is_empty():
				break
			body.append_array(chunk)
		answer.client.close()
	return {"code": answer.code, "body": body}

# 0.1.3.2 (#273) : la réponse sans son contenu, à lire ensuite avec _next_chunk : {"code", "client"} ; code 0 si échec.
# stop() -> bool, s'il est donné, arrête tout de suite. HTTP_TIMEOUT_MS : temps sans réponse, par serveur.
static func _open(url: String, stop: Callable, redirects := 5) -> Dictionary:
	var failed := {"code": 0, "client": null}
	var parts := split_url(url)
	# 0.0.4.21 : seulement les serveurs de GitHub, même après une redirection.
	if parts.is_empty() or not parts[0] in ALLOWED_HOSTS:
		return failed
	var client := HTTPClient.new()
	if client.connect_to_host(parts[0], 443, TLSOptions.client()) != OK:
		return failed
	if not _wait_while(client, [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING], stop) or client.get_status() != HTTPClient.STATUS_CONNECTED:
		return failed
	client.request(HTTPClient.METHOD_GET, parts[1], ["User-Agent: OrbMeka-Launcher", "Accept: */*"])
	if not _wait_while(client, [HTTPClient.STATUS_REQUESTING], stop) or not client.has_response():
		return failed
	var code := client.get_response_code()
	if code in [301, 302, 303, 307, 308] and redirects > 0:
		var headers := client.get_response_headers_as_dictionary()
		client.close()
		return _open(str(headers.get("Location", headers.get("location", ""))), stop, redirects - 1)
	return {"code": code, "client": client}

# Attend que le serveur passe à la suite ; faux après HTTP_TIMEOUT_MS, ou si stop() le demande.
static func _wait_while(client: HTTPClient, states: Array, stop: Callable) -> bool:
	var start := Time.get_ticks_msec()
	while client.get_status() in states:
		if Time.get_ticks_msec() - start > HTTP_TIMEOUT_MS or (stop.is_valid() and stop.call()):
			return false
		client.poll()
		OS.delay_msec(10)
	return true

# Morceau suivant du contenu ; vide à la fin, si la connexion est coupée, ou après HTTP_TIMEOUT_MS sans rien recevoir (une
# connexion lente a donc tout son temps ; avant : 5 min en tout).
static func _next_chunk(client: HTTPClient, stop: Callable) -> PackedByteArray:
	var start := Time.get_ticks_msec()
	while client.get_status() == HTTPClient.STATUS_BODY and Time.get_ticks_msec() - start <= HTTP_TIMEOUT_MS and not (stop.is_valid() and stop.call()):
		client.poll()
		if client.get_status() != HTTPClient.STATUS_BODY:
			break
		var chunk := client.read_response_body_chunk()
		if not chunk.is_empty():
			return chunk
		OS.delay_msec(5)
	return PackedByteArray()

# --- Place dans AppData (0.0.4.21) : chaque version installée pèse environ 100 Mo. ---

# Versions installées (dossiers de place() au nom de version valide).
static func installed() -> Array:
	var result := []
	if not DirAccess.dir_exists_absolute(place()):
		return result
	for name in DirAccess.get_directories_at(place()):
		if valid_version(name):
			result.append(name)
	return result

# Supprime une version installée (son dossier et ce qu'il contient).
static func remove_version(version: String) -> bool:
	if folder(version).is_empty() or not DirAccess.dir_exists_absolute(folder(version)):
		return false
	var path := ProjectSettings.globalize_path(folder(version))
	if _is_link(path):
		return _remove_tree(path)
	var aside := _aside(path)
	return not aside.is_empty() and _remove_tree(aside)

# Avant d'effacer une version : son dossier prend le nom d'un téléchargement pas fini (_clean_abandoned l'enlève un jour, si tout s'arrête là). "" : elle joue
# encore, rien n'a bougé. Windows laisse renommer un programme ouvert, et même l'effacer s'il a un autre lien physique, mais jamais bouger son dossier.
static func _aside(path: String) -> String:
	if path.ends_with(DRAFT_SUFFIX):
		return path
	var to := path + DRAFT_SUFFIX
	if DirAccess.dir_exists_absolute(to) and not _remove_tree(to):
		return ""
	return to if DirAccess.rename_absolute(path, to) == OK else ""

# Un raccourci de dossier posé par le joueur : lui seul s'en va, jamais ce qu'il montre.
static func _is_link(path: String) -> bool:
	var above := DirAccess.open(path.get_base_dir())
	return above != null and above.is_link(path.get_file())

static func _remove_tree(path: String) -> bool:
	# Une adresse vide veut dire le dossier courant : jamais.
	if not path.is_absolute_path():
		return false
	if _is_link(path):
		return DirAccess.remove_absolute(path) == OK
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	for sub in DirAccess.get_directories_at(path):
		_remove_tree(path.path_join(sub))
	return DirAccess.remove_absolute(path) == OK

# 0.1.3.1 (#251) : place prise par une version installée, en octets. Plus rien n'est effacé tout seul (avant : tout ce qui
# n'était pas dans les 6 dernières jouées) : le joueur supprime lui-même.
static func installed_size(version: String) -> int:
	var dir := folder(version)
	var total := 0
	for file in DirAccess.get_files_at(dir) if not dir.is_empty() else PackedStringArray():
		total += maxi(FileAccess.get_size(dir.path_join(file)), 0)
	return total

# Nom de chaque série dans l'historique (« === Thème « Animaux » (0.0.9) === ») : {"0.0.9": "Animaux"}.
static func series_from_history(text: String) -> Dictionary:
	var result := {}
	for found in RegEx.create_from_string("(?m)^=== Thème « (.+) » \\((\\d+\\.\\d+\\.\\d+)(?!\\.?\\d)").search_all(text):
		result.get_or_add(found.get_string(2), found.get_string(1).get_slice(" — ", found.get_string(1).get_slice_count(" — ") - 1))
	return result
