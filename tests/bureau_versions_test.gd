extends SceneTree
# Les versions d'OrbMeka Bureau (0.1.3.9, #237) : les trouver dans toutes les Releases, les télécharger sans rien casser, se ranger à la place fixe, ouvrir la version
# choisie et toujours pouvoir revenir à la plus récente ; puis la page. Sans Internet : les réponses et les zips sont donnés ici. Faux programmes, faux dossiers ; pour
# l'ouverture, une copie de Godot joue le rôle d'OrbMeka-Bureau.exe (Windows).
const Versions = preload("res://scripts/launcher/desk_versions.gd")
const Page = preload("res://scripts/launcher/desk_versions_page.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Files = preload("res://scripts/launcher/safe_files.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
const VersionNotes = preload("res://scripts/launcher/launcher_notes.gd")
const Essais = preload("res://tools/essais.gd")
const NOTES := "TITRE\n\n0.10 — Dixième\n- Launcher 0.4 : plus rapide.\n\n0.2 — Deuxième\n- Launcher 0.2 : une nouveauté.\n- Poubelle 0.2 : une autre.\n\n0.1 — Texte de GitHub\n- Vieux.\n"

var checks := 0
var failures := 0
var trial := ""
var trial_name := ""
var home := ""
var windows := OS.has_feature("windows")
var asked := []

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func write(path: String, data: PackedByteArray) -> void:
	assert(Essais.dedans(path, trial))
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(data)
	file.close()

func erase(path: String) -> void:
	assert(Essais.dedans(path, trial))
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)

# Un faux programme : son numéro, et assez d'octets pour plusieurs morceaux.
func program_of(version: String) -> PackedByteArray:
	var random := RandomNumberGenerator.new()
	random.seed = version.hash()
	var data := version.to_utf8_buffer()
	data.resize(800000)
	for at in range(16, data.size() / 2, 4):
		data.encode_u32(at, random.randi())
	return data

func bytes(path: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()

func files_in(path: String) -> Array:
	if not DirAccess.dir_exists_absolute(path):
		return []
	var names := Array(DirAccess.get_files_at(path))
	# Sur ce PC, un programme effacé se voit encore 1 ou 2 ms sous un autre nom, « ORBMEKA-BUREAU.EXE.ANCIEN-1.tmp », que rien n'écrit ici. S'il reste, c'est un échec.
	var since := Time.get_ticks_msec()
	while names.any(func(file: String) -> bool: return file.ends_with(".tmp") and file.contains(".ANCIEN-")) and Time.get_ticks_msec() - since < 1000:
		OS.delay_msec(10)
		names = Array(DirAccess.get_files_at(path))
	return names

func folders_in(path: String) -> Array:
	return Array(DirAccess.get_directories_at(path)) if DirAccess.dir_exists_absolute(path) else []

# Tout recommence avec un OrbMeka-bureau vide.
func fresh() -> void:
	assert(Essais.dedans(Versions.folder(), trial))
	Launcher._clear(Versions.folder())
	erase(own_settings())
	Versions._missed = {}
	Versions._lost = ""
	Versions.program_path = OS.get_executable_path()
	# Toujours la 0.1, avec ses vraies notes : la 0.2, la 0.10… sont ici de fausses versions.
	Versions.mine = "0.1"
	var notes := FileAccess.get_file_as_string(Versions.HISTORY)
	Versions.own_notes = trial.path_join("notes-du-bureau.txt")
	write(Versions.own_notes, notes.substr(notes.find("\n0.1 — ") + 1).to_utf8_buffer())
	Versions.news = ""
	Files.room = -1
	Desk.words = PackedStringArray()

func own_settings() -> String:
	return home.get_base_dir().path_join("parametres/bureau.json")

# Le réglage « Version à l'ouverture d'OrbMeka Bureau » ; un autre à côté, jamais touché.
func setting(value: Variant) -> void:
	write(own_settings(), JSON.stringify({"autre": 3, Versions.OPENING: value}).to_utf8_buffer())

# La porte, comme à un nouveau départ : ce qui est ouvert, et ce qui est dit.
func door() -> String:
	Versions._missed = {}
	Versions._lost = ""
	var other: String = Versions.door()
	Versions.news = Versions._phrase(Versions.mine if other.is_empty() else other)
	return other

# Ce programme est cette version, rangée là.
func be(version: String, path: String) -> void:
	if not FileAccess.file_exists(path):
		write(path, program_of(version))
	Versions.program_path = path
	Versions.mine = version

func put(version: String) -> void:
	write(home.path_join("versions/%s/OrbMeka-Bureau.exe" % version), program_of(version))

func release(tag: String, assets: Array) -> Dictionary:
	return {"tag_name": tag, "draft": false, "assets": assets.map(func(asset: Array) -> Dictionary:
		return {"name": asset[0], "size": asset[1], "digest": asset[2], "browser_download_url": "https://github.com/Oshidori99/OrbMeka/releases/download/%s/%s" % [tag, asset[0]]})}

func answer(value: Variant, code := 200) -> Dictionary:
	return {"code": code, "body": (value if value is String else JSON.stringify(value)).to_utf8_buffer()}

# GitHub : ces pages, puis les notes.
func github(versions: RefCounted, pages: Array, notes := NOTES, notes_code := 200) -> void:
	asked = []
	versions.ask = func(url: String) -> Dictionary:
		asked.append(url)
		if url.contains("raw.githubusercontent"):
			return answer(notes, notes_code)
		var page := int(url.get_slice("&page=", 1))
		return answer(pages[page - 1] if page <= pages.size() else [])

func _run() -> void:
	trial_name = "bureau-versions-test-%d" % OS.get_process_id()
	trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
	var real := OS.get_environment("APPDATA")
	OS.set_environment("APPDATA", trial.path_join("Roaming").replace("/", "\\") if windows else trial.path_join("Roaming"))
	Instances.common = trial.path_join("Roaming").path_join(Instances.TAIL)
	home = Versions.folder()
	check(home == trial.path_join("Roaming/Godot/app_userdata/OrbMeka-bureau/programme") and Versions.place() == home.path_join("OrbMeka-Bureau.exe"), "its folder is beside OrbMeka")
	Desk.forced = true
	_check_places()
	_check_refresh()
	_check_install()
	_check_refused()
	_check_receive()
	_check_choice()
	_check_settle()
	_check_settle_troubles()
	_check_damaged()
	_check_whole_trip()
	_check_before_begin()
	if windows:
		await _check_opening()
	await _check_page()
	await _check_page_moves()
	await _check_setting()
	fresh()
	Desk.words = OS.get_cmdline_user_args()
	Desk.forced = null
	Instances.common = ""
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	check(not DirAccess.dir_exists_absolute(trial), "nothing left behind by the test")
	print("RESULT: %d desk version checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _check_places() -> void:
	fresh()
	check(Versions.installed().is_empty() and Versions.newest() == "" and Versions.placed() == "" and Versions.chosen() == "", "a new PC: nothing")
	for version: String in ["0.9", "0.10", "0.2"]:
		put(version)
	DirAccess.make_dir_recursive_absolute(home.path_join("versions/0.3"))
	write(home.path_join("versions/0.4-en-cours/OrbMeka-Bureau.exe"), PackedByteArray([1]))
	write(home.path_join("versions/autre/OrbMeka-Bureau.exe"), PackedByteArray([1]))
	check(Versions.installed() == ["0.10", "0.9", "0.2"] and Versions.newest() == "0.10", "number by number, without drafts, empty or unknown folders (%s)" % str(Versions.installed()))
	check(Versions.program("0.9") == home.path_join("versions/0.9/OrbMeka-Bureau.exe") and Versions.program("0.3") == "" and Versions.program("../0.9") == "" and Versions.program("") == "", "the program of a version, never a tricky number")
	check(Versions.open("0.3") == -1 and Versions.open("../x") == -1, "a version which is not here does not open")
	check(Versions.size_of("0.9") == 800000 and Versions.size_of("0.3") == 0, "its size")
	be("0.2", home.path_join("versions/0.2/OrbMeka-Bureau.exe"))
	check(Versions.can_remove("0.9") and not Versions.can_remove("0.2") and not Versions.can_remove("0.10") and not Versions.can_remove("0.3"), "never the open one nor the newest")
	Versions.choose("0.9")
	check(not Versions.remove("0.10") and Versions.remove("0.9") and Versions.installed() == ["0.10", "0.2"] and Versions.chosen() == "" and not DirAccess.dir_exists_absolute(home.path_join("versions/0.9-en-cours")), "removed for good, and no longer chosen")

func _check_refresh() -> void:
	fresh()
	DirAccess.make_dir_recursive_absolute(home)
	var game := []
	for number in range(100):
		game.append(release("v0.0.%d" % number, [["OrbMeka-0.0.%d-windows.zip" % number, 9, "sha256:x"]]))
	var first := game.duplicate()
	first[3] = release("v0.1.4.1", [["OrbMeka-0.1.4.1-windows.zip", 9, "sha256:x"], ["OrbMeka-Bureau.exe", 9, "sha256:x"], ["OrbMeka-Bureau-0.2.zip", 42000000, "sha256:new"]])
	first[4] = release("v0.1.4", [["OrbMeka-Bureau-0.2.zip", 41000000, "sha256:old"]])
	first[5] = release("v0.1.5", [["OrbMeka-Bureau-0.7.zip", 1, "sha256:x"]])
	first[5].draft = true
	first[6] = {"tag_name": "v9", "assets": [{"name": "OrbMeka-Bureau-0.8.zip", "size": 5, "digest": "sha256:x", "browser_download_url": "https://exemple.test/OrbMeka-Bureau-0.8.zip"}, "autre", {"name": 3}]}
	first[7] = "autre"
	first[8] = release("v0.1.6", [["OrbMeka-Bureau-0.9-windows.zip", 1, "sha256:x"], ["OrbMeka-Bureau-..zip", 1, "sha256:x"], ["XOrbMeka-Bureau-0.6.zip", 1, "sha256:x"]])
	var last := [release("bureau-v0.10", [["OrbMeka-Bureau-0.10.zip", 43000000, "sha256:ten"]]), release("n'importe quoi", [["OrbMeka-Bureau-0.1.zip", 40000000, "sha256:one"]])]
	var versions := Versions.new()
	check(versions.versions.map(func(each: Dictionary) -> String: return each.version) == ["0.1"], "never any Internet yet: at least the open one")
	github(versions, [first, game, game, game, game, game, last])
	check(versions.refresh() and Versions.last_error == "", "read from GitHub")
	check(asked.size() == 8 and asked[-1].contains("BUREAU-HISTORIQUE.txt"), "every page, further than five, and the notes: one request each (%d)" % asked.size())
	check(versions.versions.map(func(each: Dictionary) -> String: return each.version) == ["0.10", "0.2", "0.1"], "whatever the tag, 0.10 after 0.9: %s" % str(versions.versions))
	check(versions.versions[1].size == 42000000 and versions._published["0.2"].digest == "sha256:new" and not versions.versions[1].on_pc and versions.latest() == "0.10", "published twice: the latest Release counts")
	check(versions.entry_of("0.2").points == ["Launcher 0.2 : une nouveauté.", "Poubelle 0.2 : une autre."] and versions.title_of("0.10") == "Dixième" and versions.entry_of("5.5") == {}, "notes of the desk and of its applications")
	var own := Launcher.entries_from_history(FileAccess.get_file_as_string(Versions.own_notes))
	check(own.has("0.1") and versions.entry_of("0.1") == own["0.1"] and not own["0.1"].points.is_empty(), "this program's own notes come first")
	check(versions.notes_of("0.2") == ["0.2"] and versions.notes_of("5.5") == [], "the notes window can read them")
	github(versions, [last])
	check(versions.refresh() and asked.is_empty(), "asked again at once: the answer is kept, GitHub is left alone")
	check(versions.refresh(true) and asked.size() == 2, "unless wanted")
	github(versions, [first, last])
	versions.refresh(true)
	# Sans Internet, plus tard, dans un autre départ.
	var later := Versions.new()
	check(later.versions == versions.versions and later.entry_of("0.10").title == "Dixième", "without Internet: the list and the notes of last time")
	later._read_at = 0.0
	later.ask = func(_url: String) -> Dictionary: return answer("", 0)
	check(not later.refresh() and Versions.last_error == Versions.NO_INTERNET and later.versions.size() == 3, "no Internet: said, nothing lost")
	later.ask = func(_url: String) -> Dictionary: return answer("{\"message\": \"API rate limit\"}", 403)
	check(not later.refresh() and Versions.last_error == Versions.TOO_MANY and later.versions.size() == 3, "asked too often: said")
	later.ask = func(url: String) -> Dictionary: return answer(first if url.ends_with("page=1") else "coupé en rou")
	check(not later.refresh() and later.versions.size() == 3, "a page cut on the way: the old list stays whole")
	github(later, [first, last], "", 404)
	check(later.refresh(true) and later.entry_of("0.10").title == "Dixième", "notes not found: the ones of last time")
	# Abîmé, ou retouché à la main.
	for text: String in ["{", "{\"versions\": 3, \"notes\": 5, \"lu\": \"x\"}", "{\"versions\": {\"../x\": {\"url\": \"a\"}, \"0.5\": 4, \"0.6\": {\"url\": \"https://exemple.test/a.zip\"}}}"]:
		write(home.path_join("versions-publiees.json"), text.to_utf8_buffer())
		check(Versions.new().versions.size() == 1, "a damaged file: ignored")
	# Le jeu, sans bureau sur ce PC : regarder ne crée rien.
	fresh()
	Desk.forced = false
	var in_game := Versions.new()
	check(in_game.versions.is_empty(), "in the game, it is not one of them")
	github(in_game, [last])
	check(in_game.refresh() and in_game.latest() == "0.10" and not DirAccess.dir_exists_absolute(home), "looking creates no folder")
	Desk.forced = true

func make_zip(name: String, files: Dictionary) -> String:
	var path := trial.path_join("zips").path_join(name)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var zip := ZIPPacker.new()
	zip.open(path)
	for file: String in files:
		zip.start_file(file)
		zip.write_file(files[file])
		zip.close_file()
	zip.close()
	return path

# Un bureau où cette version est publiée, avec ce zip.
func offering(version: String, zip: String, digest := "") -> RefCounted:
	var versions := Versions.new()
	versions._published = {version: {"url": Versions.FROM + "v1/x.zip", "size": maxi(FileAccess.get_size(zip), 0), "digest": digest if not digest.is_empty() else "sha256:" + FileAccess.get_sha256(zip)}}
	versions.fetch = func(_version: String, to: String) -> bool: return DirAccess.copy_absolute(zip, to) == OK
	return versions

func _check_install() -> void:
	fresh()
	var zip := make_zip("bon.zip", {"OrbMeka-Bureau.exe": program_of("0.2"), "LICENCES.txt": "Licences".to_utf8_buffer()})
	var versions := offering("0.2", zip)
	check(versions.install("0.2") and Versions.last_error == "" and versions.step == "", "installed (%s)" % Versions.last_error)
	check(bytes(Versions.program("0.2")) == program_of("0.2") and files_in(home.path_join("versions/0.2")) == ["LICENCES.txt", "OrbMeka-Bureau.exe"] and folders_in(home.path_join("versions")) == ["0.2"], "every byte, and neither zip nor draft left")
	check(versions.got == versions.total and versions.total == 800008, "its progress (%d of %d)" % [versions.got, versions.total])
	check(not FileAccess.file_exists(Versions.place()) and Versions.chosen() == "", "downloading changes neither the fixed place nor the choice")
	versions.renew()
	check(versions.versions[0].version == "0.2" and versions.versions[0].on_pc, "seen on this PC")
	var again := [false]
	versions.fetch = func(_version: String, _to: String) -> bool:
		again[0] = true
		return false
	check(versions.install("0.2") and not again[0], "already there: nothing downloaded")
	# Le reste d'un essai raté, sans programme.
	fresh()
	write(home.path_join("versions/0.2/reste.txt"), PackedByteArray([1]))
	write(home.path_join("versions/0.2-en-cours/vieux.zip"), PackedByteArray([1]))
	check(offering("0.2", zip).install("0.2") and files_in(home.path_join("versions/0.2")) == ["LICENCES.txt", "OrbMeka-Bureau.exe"], "what an older failure left goes away")

# Rien d'installé, rien de resté, une phrase.
func refused(ok: bool, words: String) -> bool:
	var good := not ok and Versions.last_error.contains(words) and not words.is_empty() and folders_in(home.path_join("versions")).is_empty()
	if not good:
		print("  « %s » ; %s" % [Versions.last_error, folders_in(home.path_join("versions"))])
	return good

func _check_refused() -> void:
	fresh()
	var good := {"OrbMeka-Bureau.exe": program_of("0.2")}
	var zip := make_zip("bon.zip", good)
	check(refused(offering("0.2", zip, "sha256:" + "0".repeat(64)).install("0.2"), "empreinte différente"), "wrong digest: never opened")
	check(refused(offering("0.2", zip, "md5:abc").install("0.2"), "empreinte"), "no digest: not even downloaded")
	check(refused(offering("0.2", zip).install("0.3"), "pas sur GitHub") and refused(offering("0.2", zip).install("../0.2"), "pas sur GitHub"), "a version nobody published")
	write(trial.path_join("zips/coupe.zip"), bytes(zip).slice(0, bytes(zip).size() / 2))
	check(refused(offering("0.2", trial.path_join("zips/coupe.zip")).install("0.2"), "abîmé"), "half a zip, even with its digest")
	var damaged := bytes(zip)
	for at in range(64):
		damaged[damaged.size() / 3 + at] = damaged[damaged.size() / 3 + at] ^ 0x5a
	write(trial.path_join("zips/abime.zip"), damaged)
	check(refused(offering("0.2", trial.path_join("zips/abime.zip")).install("0.2"), "abîmé"), "damaged inside")
	for each: Array in [["dehors.zip", {"../dehors.exe": PackedByteArray([1])}], ["absolu.zip", {"C:/dehors.exe": PackedByteArray([1])}], ["reserve.zip", {"nul": PackedByteArray([1])}], ["dossier.zip", {"dossier/autre.exe": PackedByteArray([1])}], ["double.zip", {"orbmeka-bureau.EXE": PackedByteArray([1])}]]:
		check(refused(offering("0.2", make_zip(each[0], good.merged(each[1]))).install("0.2"), "abîmé"), "a tricky zip: " + each[0])
	check(refused(offering("0.2", make_zip("sans.zip", {"OrbMeka.exe": program_of("0.2")})).install("0.2"), "abîmé"), "the game instead of the desk")
	check(not FileAccess.file_exists(home.path_join("dehors.exe")) and not FileAccess.file_exists(home.path_join("versions/dehors.exe")), "nothing written outside")
	Files.room = 1000000
	check(refused(offering("0.2", zip).install("0.2"), "Plus assez de place"), "no room to open it")
	Files.room = -1
	var stopped := offering("0.2", zip)
	stopped.fetch = func(_version: String, to: String) -> bool:
		write(to, PackedByteArray([1, 2]))
		stopped.cancel()
		return false
	check(not stopped.install("0.2") and Versions.last_error == "" and stopped.cancelled and folders_in(home.path_join("versions")).is_empty(), "stopped while downloading: nothing left, nothing to say")
	var late := offering("0.2", zip)
	late.fetch = func(_version: String, to: String) -> bool:
		DirAccess.copy_absolute(zip, to)
		late.cancel()
		return true
	check(not late.install("0.2") and Versions.last_error == "" and folders_in(home.path_join("versions")).is_empty(), "stopped just after: nothing left")
	# Ces deux-là se retiennent eux-mêmes.
	stopped.fetch = Callable()
	late.fetch = Callable()
	var failed := offering("0.2", zip)
	failed.fetch = func(_version: String, _to: String) -> bool:
		Versions.last_error = Versions.CUT
		return false
	check(refused(failed.install("0.2"), "coupé en route"), "cut on the way")
	check(offering("0.2", zip).install("0.2") and Versions.last_error == "", "then the next try works")
	if windows:
		fresh()
		var draft := home.path_join("versions/0.2-en-cours")
		DirAccess.make_dir_recursive_absolute(draft)
		var other := FileAccess.open(draft.path_join("telechargement-1.txt"), FileAccess.WRITE)
		check(not offering("0.2", zip).install("0.2") and Versions.last_error.contains("se télécharge déjà") and DirAccess.dir_exists_absolute(draft), "another window is downloading it: said, and left alone")
		be("0.2", trial.path_join("Telechargements/OrbMeka-Bureau.exe"))
		Versions.settle()
		check(DirAccess.dir_exists_absolute(draft), "nor swept away by the desk")
		other.close()

# Du réseau au disque, avec un faux réseau.
func _check_receive() -> void:
	fresh()
	var to := trial.path_join("recu.zip")
	var versions := offering("0.2", make_zip("bon.zip", {"a": PackedByteArray([1])}))
	var pieces := []
	var next := func() -> PackedByteArray: return PackedByteArray() if pieces.is_empty() else pieces.pop_front()
	var full := func() -> void:
		versions.got = 0
		pieces.clear()
		for number in range(5):
			pieces.append(program_of(str(number)).slice(0, 1000))
	full.call()
	check(versions._receive("0.2", to, 5000, next) and FileAccess.get_size(to) == 5000 and versions.got == 5000 and versions.total == 5000, "every piece")
	full.call()
	check(not versions._receive("0.2", to, 6000, next) and Versions.last_error == Versions.CUT, "the connection stops before the end")
	pieces.clear()
	versions.got = 0
	check(not versions._receive("0.2", to, 0, next) and Versions.last_error == Versions.CUT, "nothing at all")
	full.call()
	Files.room = 4000
	check(not versions._receive("0.2", to, 5000, next) and Versions.last_error.contains("Plus assez de place") and pieces.size() == 5, "no room: not even begun")
	Files.room = -1
	check(not versions._receive("0.2", trial.path_join("absent/recu.zip"), 5000, next) and Versions.last_error.contains("Impossible d'écrire"), "a folder that cannot be written")

func _check_choice() -> void:
	fresh()
	for version: String in ["0.1", "0.2", "0.10"]:
		put(version)
	be("0.10", Versions.place())
	check(Versions.placed() == "0.10" and Versions.choose("0.1") and Versions.chosen() == "0.1" and files_in(home) == ["OrbMeka-Bureau.exe", "choix.json"], "an older one is chosen")
	# Au retour d'une partie, elle revient ; les autres programmes s'ouvrent eux-mêmes.
	for word: String in [Desk.BACK, Versions.AFTER_GAME]:
		Desk.words = PackedStringArray([word])
		be("0.10", Versions.place())
		check(door() == "0.1" and Versions.chosen() == "0.1", "after a game, the fixed place opens it: " + word)
		be("0.1", home.path_join("versions/0.1/OrbMeka-Bureau.exe"))
		check(door() == "" and Versions.chosen() == "0.1", "and itself opens nothing else: " + word)
	Desk.words = PackedStringArray()
	# Un départ normal : la plus récente, d'où qu'on vienne, et l'ancien choix est oublié.
	for each: Array in [["0.10", Versions.place(), ""], ["0.1", "versions/0.1/OrbMeka-Bureau.exe", "0.10"], ["0.2", "versions/0.2/OrbMeka-Bureau.exe", "0.10"], ["0.2", "../../../../Telechargements/ancien.exe", "0.10"], ["0.10", "../../../../Telechargements/pareil.exe", ""], ["0.11", "../../../../Telechargements/neuf.exe", ""]]:
		Versions.choose("0.1")
		be(each[0], each[1] if each[1] == Versions.place() else home.path_join(each[1]).simplify_path())
		check(door() == each[2] and Versions.news == "" and (Versions.chosen() == "" or each[0] == "0.11"), "a usual start of %s, %s: the newest" % each.slice(0, 2))
	Versions.choose("0.1")
	be("0.2", home.path_join("versions/0.2/OrbMeka-Bureau.exe"))
	Desk.words = PackedStringArray([Desk.REPAIR])
	check(door() == "0.10" and Versions.chosen() == "", "« Réparer » too")
	Versions.choose("0.1")
	be("0.10", Versions.place())
	Desk.words = PackedStringArray([Desk.GUARD, "12"])
	check(door() == "" and Versions.chosen() == "0.1", "never for the guard")
	Desk.words = PackedStringArray()
	if windows:
		var other := FileAccess.open(home.path_join("ouvert-1.txt"), FileAccess.WRITE)
		check(door() == "" and Versions.chosen() == "0.1", "a desk is already open: nothing more is opened, nothing is forgotten")
		other.close()
	_check_last()
	check(Versions.choose("0.10") and not FileAccess.file_exists(home.path_join("choix.json")), "the fixed place's own version: nothing to note, the next ones will come")
	# Effacée à la main dans l'explorateur.
	setting(Versions.OPEN_LAST)
	Versions.choose("0.2")
	Launcher._clear(home.path_join("versions/0.2"))
	check(door() == "" and Versions.chosen() == "" and Versions.news == Versions.GONE % "0.2", "the last one was deleted by hand: the newest opens, and says so")
	for text: String in ["{", "[1]", "{\"version\": 3}", "{\"version\": \"../../x\"}", ""]:
		write(home.path_join("choix.json"), text.to_utf8_buffer())
		check(door() == "" and Versions.chosen() == "", "a damaged choice: the newest")
	# Un .tmp resté seul compte comme lui (world_folders.gd : read) : effacé avec lui.
	erase(home.path_join("choix.json"))
	write(home.path_join("choix.json.tmp"), "{\"version\": \"0.1\"}".to_utf8_buffer())
	check(Versions.choose("") and Versions.chosen() == "" and files_in(home) == ["OrbMeka-Bureau.exe"], "back to the newest: nothing left to bring the choice back")
	_check_failed()

# « La dernière utilisée ».
func _check_last() -> void:
	for value: Variant in [null, 3, "autre", Versions.OPEN_NEWEST]:
		setting(value)
		check(not Versions.opens_last(), "the setting is %s: the newest" % str(value))
	write(own_settings(), "{abîmé".to_utf8_buffer())
	check(not Versions.opens_last() and bytes(own_settings()).get_string_from_utf8() == "{abîmé", "a damaged file: the newest, and it stays as it is")
	setting(Versions.OPEN_LAST)
	Versions.choose("0.1")
	for each: Array in [["0.10", Versions.place(), "0.1"], ["0.1", home.path_join("versions/0.1/OrbMeka-Bureau.exe"), ""], ["0.2", home.path_join("versions/0.2/OrbMeka-Bureau.exe"), "0.1"], ["0.2", trial.path_join("Telechargements/ancien.exe"), "0.1"], ["0.10", trial.path_join("Telechargements/pareil.exe"), "0.1"], ["0.11", trial.path_join("Telechargements/neuf.exe"), ""]]:
		for word: String in ["", Desk.REPAIR]:
			Desk.words = PackedStringArray([] if word.is_empty() else [word])
			be(each[0], each[1])
			check(door() == each[2] and Versions.chosen() == "0.1", "the last one used, from %s, %s %s" % [each[0], each[1].trim_prefix(trial), word])
	Desk.words = PackedStringArray([Desk.NEWEST])
	be("0.10", Versions.place())
	check(door() == "" and Versions.chosen() == "", "%s: forgets the choice" % Desk.NEWEST)
	Desk.words = PackedStringArray()
	be("0.2", trial.path_join("Telechargements/ancien.exe"))
	check(door() == "0.10", "the last one used is the newest again")
	# Retéléchargée parce que celle d'ici est abîmée : elle doit pouvoir la réparer.
	Versions.choose("0.1")
	be("0.10", trial.path_join("Telechargements/pareil.exe"))
	var good := program_of("0.10")
	write(home.path_join("versions/0.10/OrbMeka-Bureau.exe"), good.slice(0, 300000))
	check(door() == "" and Versions.chosen() == "0.1", "the same number, but damaged here: the good one opens and repairs it")
	write(home.path_join("versions/0.10/OrbMeka-Bureau.exe"), good)
	be("0.10", Versions.place())

# Une version qui ne s'est pas ouverte (essai.json).
func _check_failed() -> void:
	fresh()
	for version: String in ["0.1", "0.2", "0.9", "0.10"]:
		put(version)
	write(Versions.place(), program_of("0.2"))
	write(home.path_join("place.json"), "{\"version\": \"0.2\"}".to_utf8_buffer())
	var note := home.path_join("essai.json")
	var now := Time.get_unix_time_from_system()
	be("0.2", Versions.place())
	check(door() == "0.10", "downloaded only: opened at the next start")
	# Écrit par la 0.2, ou arrêtée juste après son signe.
	write(note, "{\"version\": \"0.10\"}".to_utf8_buffer())
	check(door() == "0.9" and Versions.news == Versions.STAYED % ["0.10", "0.9"], "it did not hold: the next newest, and it is said (%s)" % Versions.news)
	check(door() == "0.9" and Versions.news == "", "said once; not tried again")
	be("0.1", trial.path_join("Telechargements/vieux.exe"))
	check(door() == "", "a file from elsewhere opens itself")
	be("0.2", Versions.place())
	Versions._note_tries("", {"0.10": now - 90000.0, "0.9": now})
	check(door() == "0.10", "tried again the day after")
	Versions._note_tries("", {"0.10": now + 90000.0})
	check(door() == "0.10", "a clock put back never keeps it away")
	Versions._note_tries("0.9", {"0.10": now, "0.9": now})
	check(door() == "" and Versions.news == Versions.STAYED % ["0.9", "0.2"], "none of the newer ones opens: this one does (%s)" % Versions.news)
	check(Versions.can_remove("0.10") and not Versions.can_remove("0.2") and Versions.remove("0.10") and not Versions._failed("0.10") and Versions._failed("0.9"), "the newest does not open: it can go, to be downloaded again")
	Versions.program_path = home.path_join("versions/0.9/OrbMeka-Bureau.exe")
	Versions.mine = "0.9"
	Versions.settle()
	check(not FileAccess.file_exists(note) and Versions.placed() == "0.9", "open for good: forgotten")
	for text: String in ["{", "{\"version\": 5, \"ratees\": [1]}", "{\"ratees\": {\"../x\": 1, \"0.9\": \"x\"}}"]:
		write(note, text.to_utf8_buffer())
		be("0.2", home.path_join("versions/0.2/OrbMeka-Bureau.exe"))
		check(door() == "0.9", "a damaged note: ignored")
	# Rangé par une version plus récente : rien ne s'ouvre à la place, Instances.begin le dit.
	var layout := Instances.bureau().path_join(Instances.BUREAU_NOTE)
	write(layout, JSON.stringify({Instances.BUREAU_KEY: Instances.BUREAU_LAYOUT + 1}).to_utf8_buffer())
	Versions.choose("0.1")
	check(door() == "" and Versions.chosen() == "0.1" and Versions.newer() == "0.9", "folders arranged by a newer desk: it is said, as before")
	erase(layout)
	# Aucun dossier encore.
	fresh()
	be("0.1", trial.path_join("Telechargements/vieux.exe"))
	check(door() == "" and Versions.news == "" and not DirAccess.dir_exists_absolute(home), "no folder yet: it opens, and creates nothing at the door")

func _check_settle() -> void:
	fresh()
	check(Versions.settle() == "" and not DirAccess.dir_exists_absolute(home), "Godot itself is never copied")
	# Premier départ, depuis Téléchargements.
	var given := trial.path_join("Telechargements/OrbMeka-Bureau (1).exe")
	be("0.1", given)
	check(Versions.settle() == "" and bytes(Versions.place()) == program_of("0.1") and bytes(Versions.program("0.1")) == program_of("0.1") and Versions.placed() == "0.1" and FileAccess.file_exists(given), "the first start: copied to its two places, the download stays")
	check(files_in(home) == ["OrbMeka-Bureau.exe", "place.json"] and folders_in(home.path_join("versions")) == ["0.1"], "nothing else (%s)" % str(files_in(home)))
	# La 0.2, téléchargée puis ouverte.
	put("0.2")
	be("0.2", home.path_join("versions/0.2/OrbMeka-Bureau.exe"))
	check(Versions.placed() == "0.1" and Versions.newest() == "0.2" and Versions.settle() == "" and bytes(Versions.place()) == program_of("0.2") and Versions.placed() == "0.2", "a newer one takes the fixed place once open")
	check(files_in(home) == ["OrbMeka-Bureau.exe", "place.json"], "the old one and the copy are gone")
	# Retour en 0.1.
	Versions.choose("0.1")
	be("0.1", home.path_join("versions/0.1/OrbMeka-Bureau.exe"))
	check(Versions.settle() == "" and bytes(Versions.place()) == program_of("0.2") and Versions.placed() == "0.2" and Versions.chosen() == "0.1", "an older one never takes it, and stays chosen")
	# Une 0.10 ouverte exprès depuis Téléchargements, alors que la 0.1 est choisie.
	be("0.10", trial.path_join("Telechargements/OrbMeka-Bureau.exe"))
	check(Versions.settle() == "" and Versions.placed() == "0.10" and Versions.chosen() == "" and Versions.installed() == ["0.10", "0.2", "0.1"], "0.10 is newer than 0.2, and the next start opens it")
	# De la place fixe, sans copie à elle : gardée pour y revenir plus tard.
	fresh()
	be("0.1", Versions.place())
	check(Versions.settle() == "" and bytes(Versions.program("0.1")) == program_of("0.1") and Versions.placed() == "0.1", "from the fixed place: keeps a copy of itself")
	write(home.path_join("place.json"), "{\"version\": \"0.9\"}".to_utf8_buffer())
	check(Versions.settle() == "" and bytes(home.path_join("place.json")).get_string_from_utf8().contains("0.1"), "a wrong note is put right")

func _check_settle_troubles() -> void:
	# Les restes d'un départ arrêté en route.
	fresh()
	be("0.1", Versions.place())
	for file: String in ["OrbMeka-Bureau.exe.tmp", "OrbMeka-Bureau.exe.ancien-1", "versions/0.3-en-cours/a.zip", "versions/notes-en-cours/a.txt", "mon-fichier.txt"]:
		write(home.path_join(file), PackedByteArray([1]))
	Versions.settle()
	check(files_in(home) == ["OrbMeka-Bureau.exe", "mon-fichier.txt", "place.json"] and folders_in(home.path_join("versions")) == ["0.1", "notes-en-cours"], "leftovers go away, never what is not ours")
	# On ne sait plus quelle version est à la place fixe.
	put("0.2")
	erase(home.path_join("place.json"))
	be("0.1", home.path_join("versions/0.1/OrbMeka-Bureau.exe"))
	write(Versions.place(), program_of("0.2"))
	check(Versions.settle() == "" and bytes(Versions.place()) == program_of("0.2"), "unknown, and a newer one is on this PC: left alone")
	be("0.2", home.path_join("versions/0.2/OrbMeka-Bureau.exe"))
	check(Versions.settle() == "" and Versions.placed() == "0.2", "the newest one puts it right")
	# Plus de place sur le disque.
	put("0.3")
	be("0.3", home.path_join("versions/0.3/OrbMeka-Bureau.exe"))
	Files.room = 1000
	check(Versions.settle().contains("Plus assez de place") and bytes(Versions.place()) == program_of("0.2") and not FileAccess.file_exists(Versions.place() + ".tmp"), "no room: said, the old one is whole")
	check(Versions.chosen() == "0.3", "and the old one will open this one next time")
	Files.room = -1
	if windows:
		# Un autre programme tient la place fixe.
		var held := FileAccess.open(Versions.place(), FileAccess.READ)
		var why := Versions.settle()
		check(why.contains("un autre programme se sert") and files_in(home) == ["OrbMeka-Bureau.exe", "choix.json", "mon-fichier.txt", "place.json"] and Versions.chosen() == "0.3", "held by another program: nothing moved")
		held.close()
		be("0.2", Versions.place())
		check(bytes(Versions.place()) == program_of("0.2") and Versions.door() == "0.3", "its door leads to the new one")
		be("0.3", home.path_join("versions/0.3/OrbMeka-Bureau.exe"))
	check(Versions.settle() == "" and Versions.placed() == "0.3" and Versions.chosen() == "", "done at the next start")
	# Rangé autrement par une version plus récente.
	var note := Instances.bureau().path_join(Instances.BUREAU_NOTE)
	write(note, JSON.stringify({Instances.BUREAU_KEY: Instances.BUREAU_LAYOUT + 1}).to_utf8_buffer())
	be("0.4", trial.path_join("Telechargements/OrbMeka-Bureau 4.exe"))
	check(Versions.settle() == "" and Versions.placed() == "0.3" and Versions.program("0.4") == "", "folders arranged by a newer desk: nothing written")
	erase(note)

# Le même numéro, mais abîmé sur ce PC : le fichier que le joueur vient de retélécharger et d'ouvrir le répare.
func _check_damaged() -> void:
	var given := trial.path_join("Telechargements/OrbMeka-Bureau neuf.exe")
	var good := program_of("0.1")
	var bad := good.duplicate()
	bad[500000] = bad[500000] ^ 0xff
	for each: Array in [["one byte", bad], ["cut", good.slice(0, 300000)], ["empty", PackedByteArray()]]:
		fresh()
		put("0.0.9")
		write(Versions.place(), each[1])
		write(home.path_join("versions/0.1/OrbMeka-Bureau.exe"), each[1])
		write(home.path_join("place.json"), "{\"version\": \"0.1\"}".to_utf8_buffer())
		Versions.choose("0.0.9")
		be("0.1", given)
		var said := Versions.settle()
		var right := [bytes(Versions.place()) == good, bytes(Versions.program("0.1")) == good]
		var left := [files_in(home), folders_in(home.path_join("versions"))]
		check(said == "" and right == [true, true] and left == [["OrbMeka-Bureau.exe", "choix.json", "place.json"], ["0.0.9", "0.1"]], "damaged (%s): both are right again (« %s », %s, %s)" % [each[0], said, right, left])
		check(Versions.chosen() == "0.0.9", "and the version he chose stays chosen")
	Files.room = 1000
	write(Versions.place(), bad)
	check(Versions.settle().contains("Plus assez de place") and bytes(Versions.place()) == bad and Versions.chosen() == "0.0.9", "no room: said, nothing moved")
	Files.room = -1
	if windows:
		# Les mêmes : rien n'est réécrit, même tenus par un autre programme.
		write(Versions.place(), good)
		var held := [Versions.place(), Versions.program("0.1")].map(func(path: String) -> FileAccess: return FileAccess.open(path, FileAccess.READ))
		check(Versions.settle() == "" and files_in(home) == ["OrbMeka-Bureau.exe", "choix.json", "place.json"], "the same ones: left alone")
		held.clear()
	# Windows refuse de lancer celui de la place fixe : l'autre copie.
	var ran := []
	Versions.launch = func(path: String, words: Array) -> int:
		ran.append([path, words])
		return -1 if path == Versions.place() else 7
	Versions.choose("")
	check(Versions.open("", ["--retour"]) == 7 and ran == [[Versions.place(), ["--retour"]], [Versions.program("0.1"), ["--retour"]]], "the fixed place does not start: the copy does, with the same words")
	ran.clear()
	Desk.forced = false
	var door: GDScript = load("res://scripts/launcher/game_door.gd")
	check(door.open_desk() and ran.size() == 2, "from the game too (%s)" % door.last_error)
	door._opened = -1
	Desk.forced = true
	Versions.launch = func(_path: String, _words: Array) -> int: return -1
	check(Versions.open("") == -1 and Versions.open("0.0.9") == -1, "nothing starts: said")
	Versions.launch = Versions.run

# Le voyage que l'utilisateur fera : 0.1, 0.2, retour en 0.1, 0.2, puis 0.10, sans Internet après les téléchargements.
func _check_whole_trip() -> void:
	fresh()
	be("0.1", trial.path_join("Telechargements/OrbMeka-Bureau 1.exe"))
	Versions.settle()
	for version: String in ["0.2", "0.10"]:
		offering(version, make_zip(version + ".zip", {"OrbMeka-Bureau.exe": program_of(version)})).install(version)
	be("0.1", Versions.place())
	check(door() == "0.10" and Versions.newest() == "0.10", "downloaded only: the next start opens it")
	Desk.words = PackedStringArray([Versions.AFTER_GAME])
	check(door() == "", "but not after a game")
	Desk.words = PackedStringArray()
	be("0.2", Versions.program("0.2"))
	Versions.settle()
	be("0.2", Versions.place())
	check(bytes(Versions.place()) == program_of("0.2"), "0.2 is at the fixed place")
	Versions.choose("0.1")
	setting(Versions.OPEN_LAST)
	check(door() == "0.1", "back in 0.1")
	be("0.1", Versions.program("0.1"))
	Versions.settle()
	check(Versions.newest() == "0.10" and Versions.placed() == "0.2", "from 0.1, the way back is known")
	Versions.choose("")
	be("0.2", Versions.place())
	check(door() == "0.10", "then the newest, without Internet")
	be("0.10", Versions.program("0.10"))
	Versions.settle()
	check(Versions.placed() == "0.10" and Versions.installed() == ["0.10", "0.2", "0.1"], "then 0.10")

# Avant Instances.begin : les mêmes dossiers, d'après APPDATA ou --dossier.
func _check_before_begin() -> void:
	fresh()
	var common := Instances.common
	Instances.common = ""
	check(Versions.folder() == home, "found before anything is read (%s)" % Versions.folder())
	Versions.Folders.still = true
	check(not Versions.opens_last() and not Versions.arranged_newer() and Versions.Folders.still, "a look that is going on elsewhere stays a look")
	Versions.Folders.still = false
	be("0.2", home.path_join("OrbMeka-Bureau.exe"))
	put("0.1")
	setting(Versions.OPEN_LAST)
	Versions.choose("0.1")
	check(Versions.door() == "0.1", "the door and the setting too")
	Desk.words = PackedStringArray([Desk.SANDBOX, trial.path_join("Boite")])
	check(Versions.folder() == trial.path_join("Boite/Godot/app_userdata/OrbMeka-bureau/programme") and Versions.door() == "", "the sandbox has its own")
	for given: Array in [[Desk.SANDBOX], [Desk.SANDBOX, "ici"], [Desk.SANDBOX, Desk.REPAIR]]:
		Desk.words = PackedStringArray(given)
		check(Versions.folder() == "" and Versions.place() == "" and Versions.door() == "" and not Versions.choose("0.1") and Versions.installed().is_empty(), "a sandbox without address: never the real folders")
	Desk.words = PackedStringArray()
	var mine := OS.get_environment("APPDATA")
	OS.set_environment("APPDATA", common.path_join("launcher/liens/abcd1234"))
	check(Versions.folder() == "" and Versions.settle() == "", "opened with the data of an instance: nothing is read nor written")
	OS.set_environment("APPDATA", mine)
	Instances.common = common

# Le rôle du programme ouvert : il note ce qu'on lui a donné, puis fait ce que dit le fichier « role ».
const ACTOR := """extends SceneTree
const Files = preload("res://scripts/launcher/safe_files.gd")
var held: FileAccess

func _initialize() -> void:
	var home := OS.get_environment("APPDATA").replace("\\\\", "/").path_join("Godot/app_userdata/OrbMeka-bureau/programme")
	var role := FileAccess.get_file_as_string(home.path_join("role"))
	var file := FileAccess.open(home.path_join("dit.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"words": OS.get_cmdline_user_args(), "commun": OS.get_environment("ORBMEKA_COMMUN"), "instance": OS.get_environment("ORBMEKA_INSTANCE"), "program": OS.get_executable_path(), "passe": OS.get_environment("ORBMEKA_PASSE"), "tenue": Files.held(home, "passe")}))
	file.close()
	if role == "ouvert":
		held = Files.hold(home, "ouvert")
	await create_timer({"ouvert": 1.5, "muet": 0.0, "fige": 30.0}[role]).timeout
	Files.release(held)
	quit()
"""

func said() -> Dictionary:
	var words: Variant = JSON.parse_string(bytes(home.path_join("dit.json")).get_string_from_utf8())
	return words if words is Dictionary else {}

func act(role: String) -> void:
	write(home.path_join("role"), role.to_utf8_buffer())
	erase(home.path_join("dit.json"))

func _check_opening() -> void:
	fresh()
	write(trial.path_join("acteur.gd"), ACTOR.to_utf8_buffer())
	var stand_in := home.path_join("versions/0.1/OrbMeka-Bureau.exe")
	DirAccess.make_dir_recursive_absolute(stand_in.get_base_dir())
	DirAccess.copy_absolute(OS.get_executable_path(), stand_in)
	Versions.engine = ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", trial.path_join("acteur.gd")]
	be("0.2", Versions.place())
	setting(Versions.OPEN_LAST)
	Versions.choose("0.1")
	act("ouvert")
	OS.set_environment(Instances.GIVEN_COMMON, "x")
	OS.set_environment(Instances.GIVEN_INSTANCE, "y")
	Desk.words = PackedStringArray([Desk.REPAIR])
	var started := Time.get_ticks_msec()
	check(await Versions.go_through(self), "the door: the chosen version is open")
	print("  %d ms" % (Time.get_ticks_msec() - started))
	var heard := said()
	check(heard.get("words") == [Desk.REPAIR] and heard.get("commun") == "" and heard.get("instance") == "" and str(heard.get("program", "")).replace("\\", "/") == stand_in, "with the same words, without those of an instance: %s" % str(heard))
	check(Versions.chosen() == "0.1" and Versions.news == "" and FileAccess.file_exists(home.path_join("essai.json")), "still chosen")
	check(heard.get("passe") == str(OS.get_process_id()) and heard.get("tenue") == true, "it is told who holds the door for it, and it is held: %s" % str(heard))
	check(not OS.has_environment(Desk.PASSED) and not Files.held(home, Versions.PASSES) and not files_in(home).any(func(file: String) -> bool: return file.begins_with("passe-")), "then nothing of it is left")
	OS.unset_environment(Instances.GIVEN_COMMON)
	OS.unset_environment(Instances.GIVEN_INSTANCE)
	while Files.held(home, Instances.DESK_SIGN):
		await create_timer(0.05).timeout
	await create_timer(0.3).timeout
	# L'acteur ne s'est jamais rangé (settle) : comme une version qui plante juste après son signe.
	check(door() == "" and Versions.chosen() == "" and Versions.news == Versions.DID_NOT_OPEN % "0.1", "it stopped right after its sign: never opened twice, the newest comes back")
	Versions.choose("0.1")
	write(home.path_join("essai.json"), "{\"version\": \"0.1\"}".to_utf8_buffer())
	Versions._clear_try("0.1")
	check(not FileAccess.file_exists(home.path_join("essai.json")) and door() == "0.1", "really open once: opened again next time")
	# Elle s'arrête sans avoir donné signe de vie.
	act("muet")
	Desk.words = PackedStringArray()
	started = Time.get_ticks_msec()
	check(not await Versions.go_through(self) and Versions.chosen() == "" and Versions.news.contains("0.1 ne s'est pas ouvert"), "it stops at once: the newest opens, and says so")
	check(Versions._failed("0.1") and Versions.door() == "", "and it is known")
	check(Time.get_ticks_msec() - started < 15000, "without waiting for nothing (%d ms)" % (Time.get_ticks_msec() - started))
	# Le gardien prend la place à cet instant : elle s'arrête, mais n'y est pour rien.
	Versions._note_tries("", {})
	Versions._missed = {}
	Versions.choose("0.1")
	var guard := []
	Versions.launch = func(_path: String, _words: Array) -> int:
		guard.append(FileAccess.open(home.path_join(Instances.DESK_SIGN + "-1.txt"), FileAccess.WRITE))
		return OS.create_process("cmd", ["/c", "exit"])
	check(not await Versions.go_through(self) and Versions.chosen() == "0.1" and not Versions._tries().has("0.1"), "the guard held the place: not the fault of that version")
	Versions.launch = Versions.run
	guard[0].close()
	erase(home.path_join(Instances.DESK_SIGN + "-1.txt"))
	check(door() == "0.1", "and it opens next time")
	# Elle tourne, mais ne vient pas.
	Versions.choose("0.1")
	act("fige")
	var usual := Versions.wait_ms
	check(usual >= 90000, "an antivirus reads a new program for a long time: it is waited for")
	Versions.wait_ms = 4000
	var pid := Versions.open("0.1")
	var here := Versions.arrived(pid, Time.get_ticks_msec())
	check(pid > 0 and here == 0, "not there yet")
	started = Time.get_ticks_msec()
	while Versions.arrived(pid, started) == 0:
		await create_timer(0.05).timeout
	await create_timer(0.3).timeout
	check(Time.get_ticks_msec() - started >= 4000 and not OS.is_process_running(pid) and Versions.arrived(pid, started) == -1, "stuck: stopped, never two desks")
	Versions.wait_ms = usual
	Versions.engine = []

# Sa ligne, dans les paramètres d'OrbMeka Bureau.
func _check_setting() -> void:
	fresh()
	root.size = Vector2i(1280, 720)
	var page: Control = load("res://scripts/launcher/desk_options.gd").new()
	page.online = false
	root.add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Le titre de l'écran est au-dessus (start_screen.gd).
	page.offset_top = 66
	page.use_theme(LauncherTheme.build(1.0, "dark"), "dark")
	page.open()
	check(page.opening_buttons[Versions.OPEN_NEWEST].button_pressed and page.opening_note.text == page.OPENING_NOTES[Versions.OPEN_NEWEST], "« La plus récente » at first")
	for index in range(4):
		await process_frame
	check(page.scroll.get_v_scroll_bar().max_value <= page.scroll.get_v_scroll_bar().page, "every line and « Versions » fit in 1280 × 720 (%s of %s)" % [page.scroll.get_v_scroll_bar().max_value, page.scroll.get_v_scroll_bar().page])
	write(own_settings(), JSON.stringify({"autre": 3}).to_utf8_buffer())
	page.opening_buttons[Versions.OPEN_LAST].pressed.emit()
	var kept: Dictionary = JSON.parse_string(bytes(own_settings()).get_string_from_utf8())
	check(Versions.opens_last() and kept == {"autre": 3.0, Versions.OPENING: Versions.OPEN_LAST} and page.opening_note.text == page.OPENING_NOTES[Versions.OPEN_LAST] and page.opening_buttons[Versions.OPEN_LAST].button_pressed, "« La dernière utilisée »: kept at once, the rest stays")
	page.choose(page.CLOSES, false)
	check(Versions.opens_last(), "another setting never changes it")
	page.opening_buttons[Versions.OPEN_NEWEST].pressed.emit()
	check(not Versions.opens_last() and page.opening_buttons[Versions.OPEN_NEWEST].button_pressed and not page.opening_buttons[Versions.OPEN_LAST].button_pressed, "and back")
	page.free()

# Une page avec ces versions-là ; la 0.2 est publiée, la 0.1 ouverte.
func page_for(versions: RefCounted) -> Control:
	var page := Page.new()
	page.versions = versions
	page.online = false
	root.add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.use_theme(LauncherTheme.build(1.0, "dark"), "dark")
	page.open()
	return page

func wait_for(done: Callable) -> bool:
	for index in range(1500):
		if done.call():
			return true
		await process_frame
	return false

func _check_page() -> void:
	fresh()
	root.size = Vector2i(1280, 720)
	be("0.1", trial.path_join("Telechargements/OrbMeka-Bureau 1.exe"))
	Versions.settle()
	var zip := make_zip("0.2.zip", {"OrbMeka-Bureau.exe": program_of("0.2")})
	var versions := offering("0.2", zip)
	versions._read_notes(NOTES)
	var page := page_for(versions)
	check(page.rows.keys() == ["0.2", "0.1"] and page.picked == "0.2" and page.rows["0.2"].button_pressed, "the newest first, and looked at first")
	check(page.notes.get_parsed_text().contains("Launcher 0.2 : une nouveauté.") and page.notes.get_index() < page.download_button.get_parent().get_index(), "its notes, before any button")
	check(page.download_button.visible and page.download_button.text.contains("Ko)") and not page.open_button.visible and not page.job_box.visible and not page.newest_button.visible, "to download, with its size")
	page.focus_first()
	check(page.rows["0.2"].has_focus(), "the keyboard starts on it")
	page.rows["0.1"].pressed.emit()
	check(page.picked == "0.1" and page.state.text.contains("ouverte") and not page.download_button.visible and not page.open_button.visible and not page.remove_button.visible, "the open one: nothing to click")
	page.pick("0.2")
	check(page.rows["0.2"].button_pressed and not page.rows["0.1"].button_pressed, "only one row is lit")
	# Télécharger, avec un réseau qui attend.
	var gate := [false]
	var copy: Callable = versions.fetch
	versions.fetch = func(version: String, to: String) -> bool:
		versions.total = 1000
		versions.got = 400
		while not gate[0] and not versions.cancelled:
			OS.delay_msec(2)
		return not versions.cancelled and copy.call(version, to)
	page.download_button.pressed.emit()
	check(page.busy() and page.stop_button.has_focus() and not page.download_button.visible, "downloading: only « Annuler »")
	check(await wait_for(func() -> bool: return page.job_text.text.contains("40 %") and page.job_bar.value == 400.0), "the bar moves (%s)" % page.job_text.text)
	page.pick("0.1")
	page.pick("0.2")
	check(page.busy() and page.job_box.visible, "the notes can still be read")
	page.stop_button.pressed.emit()
	check(await wait_for(func() -> bool: return not page.busy()) and page.job.is_empty() and page.download_button.visible and page.status.text.contains("annulé") and Versions.installed() == ["0.1"], "stopped: as before")
	gate[0] = true
	versions._published["0.2"].digest = "sha256:" + "0".repeat(64)
	page.download_button.pressed.emit()
	check(await wait_for(func() -> bool: return not page.busy()) and page.job_text.text.contains("empreinte") and page.download_button.text.begins_with("Réessayer") and not page.job_bar.visible, "refused: said, and can be tried again")
	versions._published["0.2"].digest = "sha256:" + FileAccess.get_sha256(zip)
	page.download_button.pressed.emit()
	check(await wait_for(func() -> bool: return not page.busy()) and page.open_button.visible and page.open_button.has_focus() and page.status.text.contains("0.2 est prêt") and not page.job_box.visible, "ready: « Ouvrir cette version » (%s)" % page.status.text)
	check(page.newest_button.visible, "and the way to the newest")
	# Rien ne dépasse, dans une petite fenêtre avec un grand texte.
	for each: Array in [[Vector2i(1280, 720), 1.0], [Vector2i(1280, 720), 1.6], [Vector2i(800, 450), 1.0]]:
		root.size = each[0]
		page.use_theme(LauncherTheme.build(each[1], "light"), "light")
		for index in range(4):
			await process_frame
		var view := Rect2(Vector2.ZERO, root.get_visible_rect().size).grow(1.0)
		var out := [page.open_button, page.newest_button, page.notes, page.heading, page.status, page.rows["0.2"]].filter(func(node: Control) -> bool: return not view.encloses(node.get_global_rect()))
		check(out.is_empty(), "everything fits in %s, text × %.1f (%s)" % [each[0], each[1], str(out.map(func(node: Control) -> Rect2: return node.get_global_rect()))])
	root.size = Vector2i(1280, 720)
	page.free()
	versions.fetch = Callable()
	# Sans notes, ni taille.
	var bare := Versions.new()
	bare._published = {"0.7": {"url": Versions.FROM, "size": 0, "digest": ""}}
	bare.entries = {}
	page = page_for(bare)
	check(page.picked == "0.7" and page.notes.get_parsed_text() == Page.NO_NOTES, "no notes: said")
	page.free()
	# Sans Internet.
	var offline := Versions.new()
	offline.ask = func(_url: String) -> Dictionary: return answer("", 0)
	page = page_for(offline)
	page.look(true)
	check(page.status.text == Page.LOOKING and await wait_for(func() -> bool: return not page.busy()) and page.status.text.contains("Pas d'Internet") and page.rows.has("0.2"), "no Internet: what is on this PC (%s)" % page.status.text)
	page.free()
	# La fenêtre des notes du launcher sait aussi les montrer.
	var window := VersionNotes.new()
	root.add_child(window)
	check(window.open(offline, "0.1") and window.title.text.begins_with("0.1 — "), "the notes window of the launcher shows them")
	window.free()

func _check_page_moves() -> void:
	fresh()
	for version: String in ["0.1", "0.2", "0.10"]:
		put(version)
	write(Versions.place(), program_of("0.2"))
	Versions._note_place("0.2")
	be("0.1", home.path_join("versions/0.1/OrbMeka-Bureau.exe"))
	Versions.choose("0.1")
	var page := page_for(Versions.new())
	var opened := []
	var works := {"0.10": false, "0.2": true}
	var held := []
	var turn := "passe-%d.txt" % OS.get_process_id()
	var works_or_not := func(version: String) -> bool:
		opened.append([version, Versions.chosen(), Instances._desk_file == null, page.cover.visible])
		held.append(files_in(home).has(turn))
		if not works[version]:
			Versions._missed[version] = true
		return works[version]
	page.switch = works_or_not
	var left := []
	page.moved.connect(func(version: String) -> void: left.append(version))
	page.why_stay = func() -> String: return "Des mondes se copient."
	page.open_button.pressed.emit()
	check(opened.is_empty() and page.status.text == "Des mondes se copient." and not page.leaving, "not while worlds are being copied")
	page.why_stay = Callable()
	check(Instances.take_desk(), "this desk holds its sign")
	page.pick("0.10")
	check(not page.remove_button.visible, "the newest stays")
	await page.open_version("0.10")
	check(page.remove_button.visible, "it does not open: it can go at once, to be downloaded again")
	check(opened == [["0.10", "0.10", true, true]] and left.is_empty() and Versions.chosen() == "0.1" and Instances._desk_file != null and not page.leaving and not page.cover.visible and page.status.text.contains("0.10 ne s'est pas ouvert"), "a version that does not open: this one stays, as before (%s)" % str(opened))
	opened.clear()
	check(held == [true] and not files_in(home).has(turn), "the door is held before this desk gives its sign back, until it has it again")
	# Pendant que l'autre ne s'ouvrait pas, un deuxième clic a pris sa place : jamais deux bureaux.
	if windows:
		var second := []
		page.switch = func(_version: String) -> bool:
			second.append(FileAccess.open(home.path_join("ouvert-1.txt"), FileAccess.WRITE))
			return false
		await page.open_version("0.10")
		check(left.size() == 1 and page.leaving and Instances._desk_file == null and Versions.chosen() == "0.1" and not files_in(home).has(turn), "another desk is there now: this one closes")
		second[0].close()
		erase(home.path_join("ouvert-1.txt"))
		left.clear()
		page.leaving = false
		page.cover.visible = false
		Instances.take_desk()
		page.switch = works_or_not
	opened.clear()
	check(page.newest_button.visible and page.newest_button.text == Page.BACK, "always a way back")
	page.newest_button.pressed.emit()
	await process_frame
	check(opened.map(func(each: Array) -> String: return each[0]) == ["0.10", "0.2"] and left == ["0.2"] and Versions.chosen() == "" and Instances._desk_file == null and page.back(), "the newest does not open: the one that already worked does (%s)" % str(opened))
	Instances.leave_desk()
	page.free()
	Versions._missed = {}
	# Supprimer.
	Versions.choose("0.1")
	put("0.0.5")
	page = page_for(Versions.new())
	page.pick("0.0.5")
	check(page.remove_button.visible and page.remove_button.tooltip_text.contains("Ko"), "an old one can go")
	check(page.state.text.ends_with(Page.THIS_TIME), "an older one: for this time (%s)" % page.state.text)
	setting(Versions.OPEN_LAST)
	page.pick("0.0.5")
	check(page.state.text.ends_with(Page.STAYS), "or for good, as he set it")
	page.pick("0.10")
	check(not page.state.text.contains(Page.STAYS), "never said of the newest")
	page.pick("0.0.5")
	page.remove_button.pressed.emit()
	check(not page.rows.has("0.0.5") and Versions.installed() == ["0.10", "0.2", "0.1"] and page.status.text.contains("supprimé"), "gone from this PC")
	page.pick("0.10")
	check(not page.remove_button.visible, "never the newest")
	page.free()
