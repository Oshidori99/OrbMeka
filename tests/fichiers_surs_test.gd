extends SceneTree
# 0.1.3.6 : remplacer un fichier du joueur (scripts/launcher/safe_files.gd). Sous Windows, le moteur efface l'ancien avant de renommer le nouveau : si un autre
# programme (antivirus, sauvegarde) tient le nouveau à ce moment-là, il ne restait ni l'un ni l'autre à la bonne place.
const Essais = preload("res://tools/essais.gd")
const Files = preload("res://scripts/launcher/safe_files.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")

var checks := 0
var failures := 0
var folder := ""

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func write(name: String, text: String) -> String:
	var path := folder.path_join(name)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	return path

func _run() -> void:
	folder = Essais.dossier("fichiers-surs")
	var path := write("liste.json", "avant")
	var draft := write("liste.json.tmp", "après")
	check(Files.replace(draft, path) and Files.text_of(path) == "après" and not FileAccess.file_exists(draft), "replaced")
	# Le nouveau est tenu, tout le temps.
	draft = write("liste.json.tmp", "encore après")
	var other := FileAccess.open(draft, FileAccess.READ)
	check(Files.replace(draft, path) and Files.text_of(path) == "encore après", "the new one is held by another program: it is there all the same")
	other = null
	check(FileAccess.file_exists(path), "and it stays")
	# Rien à la place, et le nouveau tenu.
	draft = write("neuf.json.tmp", "neuf")
	other = FileAccess.open(draft, FileAccess.READ)
	check(Files.replace(draft, folder.path_join("neuf.json")) and Files.text_of(folder.path_join("neuf.json")) == "neuf", "a file which was not there yet: the same")
	other = null
	# L'ancien est tenu : Windows refuse de l'effacer, il reste entier ; ailleurs, il est remplacé.
	draft = write("liste.json.tmp", "refusé")
	other = FileAccess.open(path, FileAccess.READ)
	var done := Files.replace(draft, path)
	other = null
	check(Files.text_of(path) == ("refusé" if done else "encore après") and (done or FileAccess.file_exists(draft)), "the old one is held: never lost")
	check(not Files.replace(folder.path_join("rien.tmp"), path) and FileAccess.file_exists(path), "nothing to put there: the old one stays")
	# Les réglages passent par là aussi.
	var settings := Settings.new(folder.path_join("reglages.json"))
	settings.values.text_px = 21.0
	settings.save_values()
	check(is_equal_approx(Settings.new(folder.path_join("reglages.json")).values.text_px, 21.0), "settings are written and read again")
	check(not Array(DirAccess.get_files_at(folder)).any(func(name: String) -> bool: return name.ends_with(".2.tmp")), "nothing left beside")
	# Le nouveau est tenu par un programme qui ne laisse même pas le lire : l'ancien ne s'en va pas.
	if OS.has_feature("windows"):
		path = write("tenue.json", "avant")
		draft = write("tenue.json.tmp", "après")
		var sign := ProjectSettings.globalize_path(folder.path_join("tenu.txt"))
		var pid := OS.create_process("powershell.exe", ["-NoProfile", "-Command", "$file = [IO.File]::Open('%s', 'Open', 'ReadWrite', 'None'); Set-Content -LiteralPath '%s' 'oui'; Start-Sleep 30" % [ProjectSettings.globalize_path(draft).replace("/", "\\"), sign.replace("/", "\\")]])
		var start := Time.get_ticks_msec()
		while not FileAccess.file_exists(sign) and Time.get_ticks_msec() - start < 20000:
			OS.delay_msec(20)
		check(not Files.replace(draft, path) and Files.text_of(path) == "avant", "the new one cannot even be read: the old one stays")
		OS.kill(pid)
		OS.delay_msec(300)
		check(Files.replace(draft, path) and Files.text_of(path) == "après", "free again: replaced")
	# Arrêté au milieu d'un remplacement : le .tmp resté seul, entier, compte comme son fichier ; coupé, ou à côté du vrai, jamais.
	path = folder.path_join("seul.json")
	draft = write("seul.json.tmp", "{\"a\": 1}")
	check(Files.found(path) == draft and not FileAccess.file_exists(path), "only its .tmp is left: found there, and nothing moves")
	var alone := Files.open_own(path)
	check(alone.get("file") != null and alone.file.get_as_text() == "{\"a\": 1}" and FileAccess.file_exists(path) and not FileAccess.file_exists(draft), "read: it has its name again")
	alone = {}
	write("seul.json.tmp", "{\"a\": 2}")
	check(Files.found(path) == path and Files.put_back(path) and Files.text_of(path) == "{\"a\": 1}", "the real file is there: its .tmp does not count")
	for text: String in ["{\"a\": ", "", "[1]"]:
		draft = write("coupe.json.tmp", text)
		check(Files.found(folder.path_join("coupe.json")).is_empty() and Files.open_own(folder.path_join("coupe.json")).has("missing") and Files.text_of(draft) == text, "« %s » is not a whole file: left as it is" % text)
	# Un dossier que le moteur refuse de faire (« nul.1 »), et ce qu'il y a dedans.
	for name: String in ["Simple/zones", "nul.1/zones", "Aux/eau", "a/COM0/Con.b/c"]:
		path = folder.path_join("dossiers").path_join(name)
		check(Files.make_dirs(path) and DirAccess.dir_exists_absolute(path) and Files.make_dirs(path) and FileAccess.open(path.path_join("x.txt"), FileAccess.WRITE) != null, "made, twice the same: « %s »" % name)
	check(Array(DirAccess.get_directories_at(folder.path_join("dossiers"))) == ["Aux", "Simple", "a", "nul.1"], "and nothing else")
	check(not Files.make_dirs("") and not Files.make_dirs("dossiers") and not DirAccess.dir_exists_absolute("res://dossiers"), "never without a whole address")
	check(["nul", "Aux.b", "lpt0", "COM9.x.y"].all(Files.refused) and not ["nul1", "_nul.1", "Aux b", "a.nul", "com10", "console", ""].any(Files.refused), "the names that the engine refuses")
	# Aucune fenêtre de l'explorateur pendant un essai ; et tout le jeu passe par là.
	check(Files.trying() and not Files.show(folder) and not Files.show(""), "no folder opens on the screen during a trial")
	var left := PackedStringArray()
	for place: String in ["res://scripts/launcher", "res://scripts/menus", "res://scripts/menus/settings"]:
		for name in DirAccess.get_files_at(place):
			if name.ends_with(".gd") and name != "safe_files.gd":
				for line in Files.text_of(place.path_join(name)).split("\n"):
					if line.contains("shell_open(") and not line.contains("shell_open(address)"):
						left.append(name)
	check(left.is_empty(), "every « Ouvrir le dossier » button goes through Files.show: " + ", ".join(left))
	Essais.effacer("fichiers-surs")
	print("RESULT: %d safe files checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
