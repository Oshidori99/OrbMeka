extends SceneTree
# 0.1.3.2 (#273) : le téléchargement du launcher, sans Internet : le zip est donné par le test (install_with), tout le reste est le
# vrai chemin : empreinte, décompression, dossier « -en-cours », nom définitif. Rien ne doit rester après un échec ou une annulation.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Essais = preload("res://tools/essais.gd")
const VERSION := "9.9.9.1"
var checks := 0
var failures := 0
var trial := ""
var launcher := Launcher.new()
# Le programme d'essai : 6 Mo, moitié répété, moitié au hasard (plusieurs morceaux, bien et mal compressés).
var program := PackedByteArray()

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
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(data)
	file.close()

func make_zip(name: String, files: Dictionary, level := ZIPPacker.COMPRESSION_DEFAULT) -> String:
	var path := trial.path_join(name)
	var zip := ZIPPacker.new()
	zip.open(path)
	zip.compression_level = level
	for file: String in files:
		zip.start_file(file)
		zip.write_file(files[file])
		zip.close_file()
	zip.close()
	return path

# Installe ce zip comme s'il venait d'être téléchargé.
func install(source: String, digest := "") -> bool:
	launcher.digests = {} if digest.is_empty() else {VERSION: digest}
	return launcher.install_with(VERSION, func(_version: String, zip_path: String) -> bool:
		return DirAccess.copy_absolute(ProjectSettings.globalize_path(source), zip_path) == OK)

func left() -> Array:
	return Array(DirAccess.get_directories_at(Launcher.root)) if DirAccess.dir_exists_absolute(Launcher.root) else []

func installed_bytes(name := "OrbMeka.exe") -> PackedByteArray:
	return FileAccess.get_file_as_bytes(Launcher.folder(VERSION).path_join(name))

# Échec attendu : un texte court, rien sur le disque, plus rien en cours.
func refused(ok: bool, words: String) -> bool:
	return not ok and launcher.error.contains(words) and launcher.error.length() < 120 and left().is_empty() and launcher.step.is_empty() and not launcher.cancelled

func _run() -> void:
	trial = Essais.dossier("telechargement-test")
	Launcher.root = trial.path_join("launcher")
	var random := RandomNumberGenerator.new()
	random.seed = 7
	program.resize(6 * 1048576)
	for at in range(0, program.size() / 2, 4):
		program.encode_u32(at, random.randi())
	var licences := "Licences".to_utf8_buffer()
	var good := make_zip("bon.zip", {"OrbMeka.exe": program, "dossier/LICENCES.txt": licences})
	var digest := "sha256:" + FileAccess.get_sha256(good)
	_check_install(good, digest, licences)
	_check_refused(good)
	_check_cancel(good)
	_check_folders(good)
	_check_drafts()
	launcher = null
	Essais.effacer("telechargement-test")
	check(not DirAccess.dir_exists_absolute(trial), "nothing left behind by the test")
	print("RESULT: %d download checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _check_install(good: String, digest: String, licences: PackedByteArray) -> void:
	check(launcher.step.is_empty() and launcher.got == 0 and launcher.total == 0 and not launcher.cancelled, "at rest before anything")
	check(install(good, digest) and launcher.error.is_empty() and launcher.step.is_empty(), "a good zip is installed (%s)" % launcher.error)
	check(installed_bytes() == program and installed_bytes("LICENCES.txt") == licences, "every file unpacked exactly, folders of the zip flattened")
	check(left() == [VERSION] and Array(DirAccess.get_files_at(Launcher.folder(VERSION))) == ["LICENCES.txt", "OrbMeka.exe"], "neither zip nor draft folder left (%s)" % str(left()))
	check(launcher.got == program.size() + licences.size() and launcher.total == launcher.got, "progress counts every unpacked byte")
	# Déjà là : ni téléchargé, ni touché.
	var asked := [false]
	write(Launcher.folder(VERSION).path_join("OrbMeka.exe"), PackedByteArray([1, 2, 3]))
	check(launcher.install_with(VERSION, func(_version: String, _path: String) -> bool:
		asked[0] = true
		return false) and not asked[0] and installed_bytes().size() == 3, "already installed: true at once, never overwritten")
	Launcher.remove_version(VERSION)
	check(install(make_zip("brut.zip", {"OrbMeka.exe": program}, ZIPPacker.COMPRESSION_NONE)) and installed_bytes() == program, "a zip without compression works too, and without a known digest")
	Launcher.remove_version(VERSION)

func _check_refused(good: String) -> void:
	check(refused(install(good, "sha256:" + "0".repeat(64)), "empreinte différente"), "wrong digest: refused, never unpacked, nothing left")
	var bytes := FileAccess.get_file_as_bytes(good)
	write(trial.path_join("coupe.zip"), bytes.slice(0, bytes.size() / 2))
	check(refused(install(trial.path_join("coupe.zip")), "abîmé"), "half a zip: refused")
	write(trial.path_join("vide.zip"), PackedByteArray())
	check(refused(install(trial.path_join("vide.zip")), "abîmé"), "an empty file: refused")
	for at: int in [bytes.size() / 4, 1000]:
		var damaged := bytes.duplicate()
		for index in range(64):
			damaged[at + index] = damaged[at + index] ^ 0x5a
		write(trial.path_join("abime.zip"), damaged)
		check(refused(install(trial.path_join("abime.zip")), "abîmé"), "damaged bytes inside the program, without a digest: refused all the same (%d)" % at)
	check(refused(install(make_zip("sans.zip", {"LISEZMOI.txt": PackedByteArray([1]), "OrbMeka_console.exe": PackedByteArray([1])})), "Aucun programme"), "no program in the zip: refused")
	check(refused(install(make_zip("piege.zip", {"OrbMeka.exe": program, "a:b.exe": PackedByteArray([1])})), "abîmé"), "a tricky file name: refused")
	check(refused(launcher.install_with(VERSION, func(_version: String, _path: String) -> bool:
		launcher.error = "Téléchargement coupé en route"
		return false), "coupé en route"), "download failed: its reason kept, nothing left")
	check(install(good) and launcher.error.is_empty(), "after a failure, the next try works and the old error is gone")
	Launcher.remove_version(VERSION)

func _check_cancel(good: String) -> void:
	# Pendant le téléchargement.
	check(not launcher.install_with(VERSION, func(_version: String, zip_path: String) -> bool:
		write(zip_path, PackedByteArray([1, 2, 3]))
		launcher.cancel()
		launcher.error = "Coupé"
		return false) and launcher.cancelled and launcher.error.is_empty() and launcher.step.is_empty() and left().is_empty(), "cancelled while downloading: no error text, nothing left")
	# Pendant la décompression, depuis le fil principal, comme la page.
	var thread := Thread.new()
	launcher.digests = {}
	thread.start(install.bind(good))
	var start := Time.get_ticks_msec()
	while thread.is_alive() and not (launcher.step == "unpack" and launcher.got > 0) and Time.get_ticks_msec() - start < 20000:
		OS.delay_usec(50)
	var seen := launcher.step
	launcher.cancel()
	var ok: bool = thread.wait_to_finish()
	check(seen == "unpack" and not ok and launcher.cancelled and launcher.error.is_empty() and left().is_empty(), "cancelled while unpacking, from the main thread: nothing left (step « %s », %s)" % [seen, str(left())])
	check(install(good) and not launcher.cancelled, "installed again after a cancel")
	Launcher.remove_version(VERSION)

func _check_folders(good: String) -> void:
	# Ancien téléchargement raté : un dossier de version sans programme.
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Launcher.folder(VERSION)))
	check(install(good) and installed_bytes() == program, "an empty version folder is replaced")
	Launcher.remove_version(VERSION)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Launcher.folder(VERSION)))
	write(Launcher.folder(VERSION).path_join("OrbMeka-9.9.9.1-windows.zip"), PackedByteArray([1]))
	check(install(good) and Array(DirAccess.get_files_at(Launcher.folder(VERSION))) == ["LICENCES.txt", "OrbMeka.exe"], "a folder holding only an old zip is replaced")
	Launcher.remove_version(VERSION)
	# Reste d'un launcher fermé en route.
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Launcher.draft(VERSION)))
	write(Launcher.draft(VERSION).path_join("vieux.dll"), PackedByteArray([1]))
	check(not Launcher.valid_version(VERSION + Launcher.DRAFT_SUFFIX) and Launcher.installed().is_empty(), "a draft folder is never seen as installed")
	check(install(good) and not FileAccess.file_exists(Launcher.folder(VERSION).path_join("vieux.dll")) and left() == [VERSION], "an old draft of the same version starts again from zero")
	Launcher.remove_version(VERSION)
	# Le même téléchargement dans un autre launcher : son zip est ouvert (Windows refuse alors de l'effacer).
	if OS.has_feature("windows"):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Launcher.draft(VERSION)))
		var other := FileAccess.open(Launcher.draft(VERSION).path_join("OrbMeka-9.9.9.1-windows.zip"), FileAccess.WRITE)
		check(not install(good) and launcher.error.contains("autre launcher") and left() == [VERSION + Launcher.DRAFT_SUFFIX], "already downloading in another launcher: said, its folder left alone")
		other.close()
		Launcher._clear(Launcher.draft(VERSION))

func _check_drafts() -> void:
	for name: String in ["9.9.9.2" + Launcher.DRAFT_SUFFIX, "9.9.9.3", "autre" + Launcher.DRAFT_SUFFIX]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Launcher.root.path_join(name)))
		write(Launcher.root.path_join(name).path_join("a.zip"), PackedByteArray([1]))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Launcher.root.path_join("9.9.9.4" + Launcher.DRAFT_SUFFIX)))
	Launcher.clean_drafts()
	check(left().size() == 4, "recent drafts are kept, even an empty one: another launcher may be using them")
	# Les dates des fichiers ne se changent pas depuis Godot : c'est l'âge demandé qui change.
	Launcher.clean_drafts(-10)
	check(left().size() == 2 and "9.9.9.3" in left() and "autre" + Launcher.DRAFT_SUFFIX in left(), "old drafts are removed, never a version nor an unknown folder (%s)" % str(left()))
