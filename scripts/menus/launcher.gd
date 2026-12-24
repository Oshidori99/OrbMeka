extends RefCounted
# Launcher (0.0.4) : liste les Releases GitHub, télécharge la version choisie (zip Windows) dans
# user://launcher/<version>/, puis la lance. Windows seulement (caché dans la version Web).
# 0.0.4.18 : dépôt public : passe directement par Internet (API GitHub, sans compte ni jeton) ;
# GitHub CLI (gh), s'il est connecté, reste en secours (dépôt privé, Internet indisponible).
# Les textes des versions viennent de docs/HISTORIQUE.txt : celui du jeu ouvert, complété par celui de main sur GitHub.
const REPO := "Oshidori99/OrbMeka"
# Dossier des versions installées (les tests en prennent un autre).
static var root := "user://launcher"
const LOCAL_HISTORY := "res://docs/HISTORIQUE.txt"
const GH_PATHS := ["C:/Program Files/GitHub CLI/gh.exe", "gh"]
const API_RELEASES := "https://api.github.com/repos/%s/releases?per_page=100&page=%d"
const RAW_HISTORY := "https://raw.githubusercontent.com/%s/main/docs/HISTORIQUE.txt"
const ZIP_URL := "https://github.com/%s/releases/download/v%s/OrbMeka-%s-windows.zip"
const HTTP_TIMEOUT_MS := 60000
# 0.0.4.21 (sécurité) : seulement des numéros de version simples (pas de chemin piégé), seulement des
# serveurs de GitHub, et chaque zip vérifié avec l'empreinte SHA-256 publiée par GitHub avant d'être ouvert.
const VERSION_PATTERN := "^\\d+(\\.\\d+){1,5}$"
const ALLOWED_HOSTS := ["github.com", "api.github.com", "raw.githubusercontent.com", "objects.githubusercontent.com", "release-assets.githubusercontent.com", "codeload.github.com"]

# Versions connues, de la plus récente à la plus ancienne : {"version", "name"}.
var versions: Array = []
# Empreintes des zips Windows, lues dans l'API GitHub : {version: "sha256:…"}.
var digests: Dictionary = {}
# 0.1.1.2 (#419) : tout le contenu de chaque version (entries_from_history), pour le « i » du launcher.
var entries: Dictionary = {}
var error := ""

static func supported() -> bool:
	return OS.has_feature("windows") and not OS.has_feature("web")

static func current_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))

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

# Dernières versions jouées (0.0.4.1), la plus récente en dernier : <root>/versions-jouees.json.
const PLAYED_MAX := 6

static func played_path() -> String:
	return root.path_join("versions-jouees.json")

static func played() -> Array:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(played_path())) if FileAccess.file_exists(played_path()) else null
	if not data is Array:
		return []
	return data.filter(func(item): return item is String).slice(-PLAYED_MAX)

static func note_played(version: String) -> void:
	var list := played()
	list.erase(version)
	list.append(version)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(root))
	var file := FileAccess.open(played_path(), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(list.slice(-PLAYED_MAX)))
		file.close()

static func folder(version: String) -> String:
	return root.path_join(version) if valid_version(version) else ""

# Exécutable installé de cette version, ou "" si elle n'est pas encore téléchargée.
static func executable(version: String) -> String:
	if folder(version).is_empty():
		return ""
	var dir := DirAccess.open(folder(version))
	if dir == null:
		return ""
	for file in dir.get_files():
		if file.get_extension().to_lower() == "exe" and not file.to_lower().contains("console"):
			return ProjectSettings.globalize_path(folder(version).path_join(file))
	return ""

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

# Télécharge et décompresse le zip Windows d'une version (bloquant, fil à part) : Internet d'abord, gh sinon.
func install(version: String) -> bool:
	error = ""
	if not valid_version(version):
		error = "Numéro de version refusé : " + version.left(40)
		return false
	var dir := ProjectSettings.globalize_path(folder(version))
	DirAccess.make_dir_recursive_absolute(dir)
	var download := http_get(ZIP_URL % [REPO, version, version])
	if download.code == 200 and download.body.size() > 0:
		var zip_file := FileAccess.open(dir.path_join("OrbMeka-%s-windows.zip" % version), FileAccess.WRITE)
		if zip_file != null:
			zip_file.store_buffer(download.body)
			zip_file.close()
	else:
		var result := _run(["release", "download", "v" + version, "-R", REPO, "-p", "*windows.zip", "-D", dir, "--clobber"])
		if result.code != 0:
			error = "Téléchargement impossible (Internet, puis GitHub CLI) : " + result.text.strip_edges().left(200)
			return false
	for file in DirAccess.get_files_at(dir):
		if file.get_extension().to_lower() == "zip":
			# 0.0.4.21 : zip vérifié avec l'empreinte publiée par GitHub ; différent : effacé, jamais ouvert.
			if digests.has(version) and not digest_matches(dir.path_join(file), digests[version]):
				DirAccess.remove_absolute(dir.path_join(file))
				error = "Fichier téléchargé abîmé ou modifié (empreinte différente) : version %s non installée." % version
				return false
			if not _unzip(dir.path_join(file), dir):
				error = "Archive illisible : " + file
				return false
			DirAccess.remove_absolute(dir.path_join(file))
	if executable(version).is_empty():
		error = "Aucun programme trouvé dans la version " + version
		return false
	return true

static func _unzip(zip_path: String, destination: String) -> bool:
	var zip := ZIPReader.new()
	if zip.open(zip_path) != OK:
		return false
	for entry in zip.get_files():
		if entry.ends_with("/"):
			continue
		# Contenu à plat : seul le nom du fichier compte (le zip contient l'exe et ses fichiers).
		var target := destination.path_join(entry.get_file())
		var file := FileAccess.open(target, FileAccess.WRITE)
		if file == null:
			zip.close()
			return false
		file.store_buffer(zip.read_file(entry))
		file.close()
	zip.close()
	return true

# Lance une version installée ; renvoie son numéro de processus (-1 en cas d'échec).
static func launch(version: String) -> int:
	var path := executable(version)
	if path.is_empty():
		return -1
	return OS.create_process(path, PackedStringArray([]))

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

# Le fichier a-t-il cette empreinte (« sha256:… ») ?
static func digest_matches(path: String, digest: String) -> bool:
	return digest.begins_with("sha256:") and FileAccess.get_sha256(path) == digest.trim_prefix("sha256:").to_lower()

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
	var parts := split_url(url)
	# 0.0.4.21 : seulement les serveurs de GitHub, même après une redirection.
	if parts.is_empty() or not parts[0] in ALLOWED_HOSTS:
		return {"code": 0, "body": PackedByteArray()}
	var client := HTTPClient.new()
	if client.connect_to_host(parts[0], 443, TLSOptions.client()) != OK:
		return {"code": 0, "body": PackedByteArray()}
	var start := Time.get_ticks_msec()
	while client.get_status() in [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING]:
		client.poll()
		OS.delay_msec(10)
		if Time.get_ticks_msec() - start > HTTP_TIMEOUT_MS:
			return {"code": 0, "body": PackedByteArray()}
	if client.get_status() != HTTPClient.STATUS_CONNECTED:
		return {"code": 0, "body": PackedByteArray()}
	client.request(HTTPClient.METHOD_GET, parts[1], ["User-Agent: OrbMeka-Launcher", "Accept: */*"])
	while client.get_status() == HTTPClient.STATUS_REQUESTING:
		client.poll()
		OS.delay_msec(10)
	if not client.has_response():
		return {"code": 0, "body": PackedByteArray()}
	var code := client.get_response_code()
	var headers := client.get_response_headers_as_dictionary()
	if code in [301, 302, 303, 307, 308] and redirects > 0:
		var location: String = str(headers.get("Location", headers.get("location", "")))
		client.close()
		return http_get(location, redirects - 1)
	var body := PackedByteArray()
	while client.get_status() == HTTPClient.STATUS_BODY:
		client.poll()
		var chunk := client.read_response_body_chunk()
		if chunk.is_empty():
			OS.delay_msec(5)
		else:
			body.append_array(chunk)
		if Time.get_ticks_msec() - start > HTTP_TIMEOUT_MS * 5:
			break
	client.close()
	return {"code": code, "body": body}

# --- Place dans AppData (0.0.4.21) : chaque version installée pèse environ 100 Mo. ---

# Versions installées (dossiers de <root> au nom de version valide).
static func installed() -> Array:
	var result := []
	if not DirAccess.dir_exists_absolute(root):
		return result
	for name in DirAccess.get_directories_at(root):
		if valid_version(name):
			result.append(name)
	return result

# Supprime une version installée (son dossier et ce qu'il contient).
static func remove_version(version: String) -> bool:
	if folder(version).is_empty() or not DirAccess.dir_exists_absolute(folder(version)):
		return false
	return _remove_tree(ProjectSettings.globalize_path(folder(version)))

static func _remove_tree(path: String) -> bool:
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	for sub in DirAccess.get_directories_at(path):
		_remove_tree(path.path_join(sub))
	return DirAccess.remove_absolute(path) == OK

# 0.1.3.1 (#251) : place prise par une version installée, en octets. Plus rien n'est effacé tout seul (avant : tout ce qui
# n'était pas dans les 6 dernières jouées) : le joueur supprime lui-même.
static func installed_size(version: String) -> int:
	var total := 0
	for file in DirAccess.get_files_at(folder(version)) if not folder(version).is_empty() else PackedStringArray():
		var opened := FileAccess.open(folder(version).path_join(file), FileAccess.READ)
		if opened != null:
			total += opened.get_length()
	return total

# Nom de chaque série dans l'historique (« === Thème « Animaux » (0.0.9) === ») : {"0.0.9": "Animaux"}.
static func series_from_history(text: String) -> Dictionary:
	var result := {}
	for found in RegEx.create_from_string("(?m)^=== Thème « (.+) » \\((\\d+\\.\\d+\\.\\d+)(?!\\.?\\d)").search_all(text):
		result.get_or_add(found.get_string(2), found.get_string(1).get_slice(" — ", found.get_string(1).get_slice_count(" — ") - 1))
	return result
