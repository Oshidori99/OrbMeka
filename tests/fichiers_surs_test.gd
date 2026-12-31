extends SceneTree
# 0.1.3.6 : remplacer un fichier du joueur (scripts/launcher/safe_files.gd). Sous Windows, le moteur efface l'ancien avant de renommer le nouveau : si un autre
# programme (antivirus, sauvegarde) tient le nouveau à ce moment-là, il ne restait ni l'un ni l'autre à la bonne place.
const Essais = preload("res://tools/essais.gd")
const Files = preload("res://scripts/launcher/safe_files.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const Instances = preload("res://scripts/launcher/instances.gd")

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
	_check_links()
	Essais.effacer("fichiers-surs")
	print("RESULT: %d safe files checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)

# {adresse: contenu} : rien ne doit changer, d'un côté du lien ni de l'autre.
func all_in(place: String) -> Dictionary:
	var result := {}
	for name in DirAccess.get_files_at(place):
		result[place.path_join(name)] = Files.text_of(place.path_join(name))
	for name in DirAccess.get_directories_at(place):
		result[place.path_join(name)] = "dossier"
		if not DirAccess.open(place).is_link(name):
			result.merge(all_in(place.path_join(name)))
	return result

# 0.1.4.1 (#531) : le dossier montré dans l'explorateur est le vrai, jamais le lien du launcher par où le jeu y entre.
func _check_links() -> void:
	var base := ProjectSettings.globalize_path(folder)
	var home := base.path_join("OrbMeka-bureau/instances/Été & co - 100 %/Mon jeu")
	var inside := "parametres/video/qualites/Nuit d'été"
	Files.make_dirs(home.path_join(inside))
	write("OrbMeka-bureau/instances/Été & co - 100 %/Mon jeu/instance.json", "{}")
	write("OrbMeka-bureau/instances/Été & co - 100 %/Mon jeu/parametres/video/qualites/Vive.json", "{\"a\": 1}")
	check(Files.real_folder(home) == home and not Files.show(home) and Files.asked == home, "no link on the way: the same address")
	check(not Files.show("") and Files.asked.is_empty() and not Files.show(base.path_join("nulle part")) and Files.asked.is_empty(), "nothing is asked for a folder that is not there")
	var link := base.path_join("OrbMeka/launcher/liens/ab12cd34/Godot/app_userdata/OrbMeka")
	Files.make_dirs(link.get_base_dir())
	Instances._link(link, home)
	check(Instances._is_link(link) and FileAccess.file_exists(link.path_join("instance.json")), "(a link of the launcher)")
	var before := all_in(base)
	for part: String in ["", inside, "parametres/video/qualites", "parametres"]:
		var by_link := link if part.is_empty() else link.path_join(part)
		var real := home if part.is_empty() else home.path_join(part)
		check(not Files.show(by_link) and Files.asked == real, "by the link: the real folder « %s »: %s" % [part, Files.asked])
	# Le bouton des qualités vidéo (settings_qualities.gd), dans une instance ouverte par son lien ; il fait le dossier s'il n'y est pas encore.
	var qualities: RefCounted = load("res://scripts/menus/video_qualities.gd").new(link.path_join("parametres/video/qualites"))
	qualities.show("")
	check(Files.asked == home.path_join("parametres/video/qualites"), "the button of the video qualities: " + Files.asked)
	qualities.show("Nuit d'été")
	check(Files.asked == home.path_join(inside), "and in one of their folders")
	# Un lien derrière un autre (AppData sur un autre disque).
	var other := base.path_join("autre disque")
	Instances._link(other, base.path_join("OrbMeka"))
	check(Files.real_folder(other.path_join("launcher/liens/ab12cd34/Godot/app_userdata/OrbMeka/parametres")) == home.path_join("parametres"), "a link behind another one")
	check(Files.real_folder(other.path_join("launcher")) == base.path_join("OrbMeka/launcher"), "and the first one alone")
	DirAccess.remove_absolute(other)
	check(all_in(base) == before, "nothing written nor erased, on either side")
	# Deux liens qui tournent en rond, et un lien vers rien : l'adresse d'aujourd'hui, et le programme ne reste pas bloqué.
	var gone := base.path_join("parti")
	Files.make_dirs(gone)
	Instances._link(base.path_join("vers rien"), gone)
	DirAccess.remove_absolute(gone)
	check(Files.real_folder(base.path_join("vers rien")) == base.path_join("vers rien"), "a link that leads nowhere: today's address")
	DirAccess.remove_absolute(base.path_join("vers rien"))
	# La vraie adresse trop longue pour Windows : le lien, lui, s'ouvre encore.
	var deep := home
	while (deep + "/" + "x".repeat(30)).length() < 245:
		deep = deep.path_join("x".repeat(30))
	Files.make_dirs(deep)
	Instances._link(base.path_join("court"), deep)
	Files.make_dirs(base.path_join("court/yyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyy"))
	var far := base.path_join("court/yyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyy")
	check(DirAccess.open(far) != null and Files.real_folder(far) == far, "too long once real: today's address, which opens")
	DirAccess.remove_absolute(far)
	DirAccess.remove_absolute(base.path_join("court"))
	DirAccess.remove_absolute(link)
	check(FileAccess.file_exists(home.path_join("instance.json")), "the links go alone")
