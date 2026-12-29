extends "res://tests/gardien_test.gd"
# 0.1.3.10 (#313) : « Rapport de plantage » (crash_report.gd, crash_sign.gd, crash_page.gd). Une partie arrêtée d'un coup donne un rapport, une seule fois ; une sortie
# normale, une partie encore ouverte, une ancienne version du jeu ou un PC éteint n'en donnent pas ; rien de personnel n'y est ; 10 au plus ; le gardien rouvre le bureau.
const Reports = preload("res://scripts/launcher/crash_report.gd")
const Sign = preload("res://scripts/diagnostic/crash_sign.gd")
const Backup = preload("res://scripts/launcher/repair.gd")
const CrashPage = preload("res://scripts/launcher/crash_page.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const EVENT := "<Event xmlns='x'><System><Provider Name='P'/><EventID Qualifiers='0'>%d</EventID><TimeCreated SystemTime='%s.1234567Z'/></System><EventData>%s</EventData></Event>"
# Ce que « Windows » répond : [journal, un bout de la demande, le texte].
var windows := []
var asked := []

func _name() -> String:
	return "crash report"

func _checks() -> void:
	trial_name = "pl%d" % OS.get_process_id()
	Essais.effacer(trial.get_file())
	trial = ProjectSettings.globalize_path(Essais.ROOT).path_join(trial_name)
	Essais.dossier(trial_name)
	make_pc(pc(BASE))
	Reports.ask_windows = func(journal: String, query: String) -> String:
		asked.append([journal, query])
		return "".join(windows.filter(func(each: Array) -> bool: return each[0] == journal and query.contains(each[1])).map(func(each: Array) -> String: return each[2]))
	_check_clean()
	_check_sign()
	_check_crash()
	_check_not_a_crash()
	_check_windows()
	_check_held()
	_check_names()
	_check_kept()
	_check_light()
	_check_repair()
	await _check_page()
	await _check_guard()
	Reports.ask_windows = Callable()

func now() -> int:
	return int(Time.get_unix_time_from_system())

# Le signe laissé par une partie arrêtée d'un coup il y a ago secondes.
func leave(number: int, more := {}, ago := 30, folder := launcher_of(mine())) -> String:
	var facts := {"partie": "%d-%d" % [number, now() - 1000 - number], "programme": number, "debut": now() - 1000 - ago, "version": "0.1.3.10", "carte": "Carte", "dessin": "d3d12 12_0", "memoire": 17179869184,
		"systeme": "Windows 11", "processeur": "Processeur", "leger": false, "journal": ""}
	var last := {"ouvert": "un monde en mode Survie", "monde": "Vallée", "enregistre": now() - ago - 60, "vu": now() - ago, "libre": 1073741824}
	for key: String in more:
		if facts.has(key):
			facts[key] = more[key]
		else:
			last[key] = more[key]
	var path := folder.path_join("partie-%d.txt" % number)
	put(path, JSON.stringify(facts) + "\n" + JSON.stringify(last) + "   ")
	return path

func reports() -> Array:
	return Folders.names_in(Reports.folder(), true).filter(func(file: String) -> bool: return file.ends_with(".txt"))

func fresh() -> void:
	for file: String in Folders.names_in(Reports.folder(), true):
		if inside(Reports.folder().path_join(file)):
			DirAccess.remove_absolute(Reports.folder().path_join(file))
	windows.clear()
	asked.clear()

# --- Rien de personnel ---

func _check_clean() -> void:
	var before := {}
	for key: String in ["USERPROFILE", "APPDATA", "LOCALAPPDATA", "TEMP", "TMP", "USERNAME", "COMPUTERNAME", "USERDOMAIN"]:
		before[key] = OS.get_environment(key)
	for each: Array in [["C:\\Users\\Élodie Noël", "Élodie Noël", "PC-DE-ÉLO", "LODIEN~1"], ["D:\\Profils\\ünsal", "ünsal", "ATELIER", "NSAL~1"], ["C:\\Users\\Dev", "Dev", "BOX", "DEV~1"]]:
		OS.set_environment("USERPROFILE", each[0])
		OS.set_environment("APPDATA", each[0] + "\\AppData\\Roaming")
		OS.set_environment("LOCALAPPDATA", each[0] + "\\AppData\\Local")
		OS.set_environment("TEMP", each[0].get_base_dir().replace("/", "\\") + "\\%s\\AppData\\Local\\Temp" % each[3])
		OS.set_environment("TMP", OS.get_environment("TEMP"))
		OS.set_environment("USERNAME", each[1])
		OS.set_environment("COMPUTERNAME", each[2])
		OS.set_environment("USERDOMAIN", each[2])
		var home: String = each[0]
		var slashes := home.replace("\\", "/")
		var short := "%s\\%s" % [slashes.get_base_dir().replace("/", "\\"), each[3]]
		var secret: Array = [each[1], each[2], each[3], "Mamie", "Été", "Zoé"]
		for line: String in ["Lu %s\\AppData\\x.json" % home, "Lu %s/AppData/Roaming/x.json" % slashes, "Lu %s\\APPDATA\\X.json" % home.to_upper(), "Lu %s/x.json" % slashes.to_lower(),
				"Lu %s\\AppData\\Local\\Temp\\x.json" % short, "Lu %s/x.json" % short.replace("\\", "/").to_lower(), "Lu %s" % home, "Lu %s" % short, "Lu '%s' puis \"%s\"" % [home, slashes],
				"Lu %s" % home.replace("\\", "\\\\"), "Lu file:///%s/x.json" % slashes, "Lu \\\\?\\%s\\x.json" % home, "Lu \\\\%s\\Partage\\Zoé\\x.json" % each[2], "Lu C:\\Users\\Zoé Mamie\\x.json", "Lu C:\\USERS\\zoé",
				"De %s/a.json à %s/Été/b.json" % [slashes, slashes], "Session de %s sur %s" % [each[1].to_upper(), each[2].to_lower()], "Court : %s" % each[3],
				"Lu user://mondes/Été chez Mamie/zones/zone_1_2_3.bin", "Le monde « Été chez Mamie » s'ouvre", "ÉTÉ CHEZ MAMIE", "Lu E:\\Jeux de Zoé\\Mamie"]:
			var said := Reports.clean(line, ["Été", "Été chez Mamie"])
			var found := secret.filter(func(word: String) -> bool: return RegEx.create_from_string("(*UTF)(*UCP)(?i)(?<!\\w)%s(?!\\w)" % Reports._plain(word)).search(said) != null)
			check(found.is_empty() and said.contains("…"), "%s: nothing personal: « %s »" % [each[1], said])
	for line: String in ["   at: push_error (core/variant/variant_utility.cpp:1024)", "res://scripts/world/world.gd:120 - Invalid call", "Vulkan 1.3.289 - Forward+ - Using Device #0", "https://godotengine.org", "12:30:05 x"]:
		check(Reports.clean(line, ["Été"]) == line, "what helps stays: " + line)
	check(Reports.clean("Lu C:/Jeux/x/video.json:12") == "Lu …/video.json:12" and Reports.clean("Lu user://parametres/video/video.json") == "Lu user://…/video.json", "the name of a file of the game stays")
	# Une apostrophe, des guillemets, une adresse codée ou un « É » en deux signes ne cachent pas la suite. Zoé n'est dans aucune liste : seule son adresse la trahit.
	var names := ["L'île d'Emma", "Emma Dupont", "Été chez Mamie", "Élodie"]
	for line: String in ["Lu user://mondes/L'île d'Emma/monde.json", "Lu C:/Users/x/AppData/OrbMeka-bureau/instances/L'île d'Emma/launcher/x.json", "Lu D:/Jeux d'Emma Dupont/OrbMeka/OrbMeka.exe",
			"Lu D:\\Jeux d'Emma Dupont\\L'île d'Emma\\x.json", "Lu 'D:/Jeux d'Emma Dupont/x.json'", "Lu D:/L'été de l'oncle d'Zoé/x.json", "Lu 'D:/L'été d'Zoé/x.json' puis rien", "Lu \"D:/L'été d'Zoé/x.json\"",
			"Lu D:/Jeux « Zoé »/x.json", "Lu « D:/Jeux d'Zoé/x.json »", "Lu 'D:/Jeux « Zoé »/x.json'", "Lu D:/Jeux d' Zoé/x.json", "Lu 'D:/Jeux d' Zoé/x.json'", "Lu D:/Les amis' jeux/Zoé/x.json",
			"Lu \\\\serveur\\Jeux d'Zoé\\x.json", "Lu //serveur/Jeux d'Zoé/x.json", "Lu user://mondes/L'atelier d'Zoé", "Lu C:/Users/L'amie d'Zoé/x.json", "Lu C:\\\\Users\\\\L'amie d'Zoé\\\\x.json",
			"Le monde « L'île d'Emma » s'ouvre", "Le monde « L’île d’Emma » s'ouvre", "Écrit à emma.dupont@exemple.ch, puis rien", "Écrit à <zoé+jeu@mail.exemple.ch>",
			"Lu file:///D%3A/Jeux%20d%27Emma%20Dupont/x.json", "Lu D%3A%5CJeux%5CZo%C3%A9%5Cx.json", "Lu user%3A%2F%2Fmondes%2FZo%C3%A9%2Fx.json", "Lu D%253A%252FJeux%252FZo%25C3%25A9%252Fx.json",
			"Bonjour E\u0301lodie", "Lu user://mondes/E\u0301te\u0301 chez Mamie/x.json", "Bonjour ELODIE"]:
		var said := Reports.clean(line, names)
		check(not ["emma", "dupont", "zo", "mamie", "lodie", "exemple", "oncle", "amis", "atelier", "amie", "serveur"].any(func(word: String) -> bool: return said.to_lower().contains(word)) and said.contains("…"), "nothing personal: « %s »" % said)
	var long := Reports.clean("Lu D:/%sJeux d'Zoé/x.json" % "très loin/".repeat(20000)) + Reports.clean("Lu 'D:/%sJeux d'Zoé/x.json'" % "l'été/".repeat(20000))
	check(not long.to_lower().contains("zo") and long.length() < 60, "even in a very long line: %s" % long.left(80))
	check(Reports.clean("Bonjour Élodie", ["E\u0301lodie"]) == "Bonjour …", "the name itself in two signs")
	for line: String in ["Lu 'D:/Jeux/x.json' puis « fin »", "Lu 'user://mondes/Zoé/x.json', erreur 7", "Lu user://mondes/Zoé/x.json: erreur 7"]:
		var said := Reports.clean(line)
		check(said.contains("x.json") and (said.ends_with("puis « fin »") or said.ends_with("erreur 7")), "what follows an address stays: « %s »" % said)
	for line: String in ["Chargé à 50 %", "50%25 lu", "at: _process (res://a.gd:1) // fin", "@Control@2 perdu"]:
		check(Reports.clean(line, names).trim_suffix("fin") == line.uri_decode().trim_suffix("fin") if line.contains("%25") else Reports.clean(line, names) == line, "what helps stays: " + line)
	check(Reports.clean("T a cassé « T » et 'T'", ["T"]) == "T a cassé « … » et '…'", "a name of one letter, only between quotes")
	for key: String in before:
		OS.set_environment(key, before[key])

# --- Le signe ---

func _check_sign() -> void:
	open_desk(pc(BASE))
	var place := launcher_of(mine())
	Sign.follow(place)
	check(Sign.current == null, "a test writes no sign")
	Sign.forced = true
	# Laissé par un ancien programme au même numéro.
	var old := leave(OS.get_process_id())
	Sign.follow(place)
	var file := place.path_join("partie-%d.txt" % OS.get_process_id())
	var aside := Folders.names_in(place, true).filter(func(name: String) -> bool: return name.begins_with("arret-"))
	check(old == file and aside.size() == 1 and text(place.path_join(aside[0])).contains("Vallée"), "a sign left with the same number is put aside, not lost")
	Sign.say("un monde en mode Survie", "Un très long nom de monde, avec des accents éèà, et encore plus long que ça")
	Sign.saved()
	var lines := text(file).split("\n")
	var state := Reports._object(lines[1])
	check(lines.size() == 2 and lines[1].to_utf8_buffer().size() == Sign.LINE and state.monde.length() == 60 and state.enregistre > 0 and Reports._object(lines[0]).partie == Sign.mark(), "the sign: who, and one line always as long")
	Sign.say("les menus")
	check(Reports._object(text(file).split("\n")[1]).ouvert == "les menus" and text(file).split("\n").size() == 2, "rewritten in its place")
	Reports.look(OS.get_process_id())
	check(FileAccess.file_exists(file) and reports().size() == 1, "still open: no report for it, one for the old one")
	Sign.finish()
	check(not FileAccess.file_exists(file), "ended: the sign is gone")
	Sign.follow(place)
	check(not Reports._object(text(file).split("\n")[1]).has("fini"), "back in it after an end: open again")
	# D'une instance à une autre : la suite de la partie est toujours surveillée.
	var other := trial.path_join("ailleurs/launcher")
	Sign.follow(other)
	var second := other.path_join(file.get_file())
	check(not FileAccess.file_exists(file) and not text(second).is_empty() and not Reports._object(text(second).split("\n")[1]).has("fini"), "in another instance: a new sign, not ended")
	var kept := text(second)
	root.remove_child(Sign.current)
	check(not FileAccess.file_exists(second) and Sign.current == null, "gone with the program too")
	fresh()
	put(file, kept)
	check(Reports.waiting().get("version") == str(ProjectSettings.get_setting("application/config/version")), "the game stopped there: told")
	_check_cut(place)
	Sign.forced = false
	fresh()

# « Fermer quand même », le jeu ne finit pas : voulu, donc pas un plantage. Avant ce clic, c'en est encore un.
func _check_cut(place: String) -> void:
	fresh()
	Sign.follow(place)
	var file := place.path_join("partie-%d.txt" % OS.get_process_id())
	var finish: CanvasLayer = Finish.new()
	var stopped := []
	finish.stop = func() -> void: stopped.append(FileAccess.file_exists(file))
	root.add_child(finish)
	finish._ask_stuck("enregistrer ton monde")
	check(FileAccess.file_exists(file), "« n'arrive pas à finir »: a crash now would still be told")
	finish.cut.call()
	check(stopped == [false], "« Fermer quand même »: the sign goes away first")
	finish.free()
	root.remove_child(Sign.current)

# --- Un plantage ---

func _check_crash() -> void:
	var path := mine()
	var logs := path.path_join("logs")
	var number := 4242
	var id := "%d-%d" % [number, now() - 1000 - number]
	put(logs.path_join("godot2026-12-27T10.00.00.log"), "Godot\n[OrbMeka] partie %s\n" % id + "ligne\n".repeat(100) + "Lu user://mondes/En famille/Château/monde.json\nERREUR dans « Vallée », de Partie\nfin\n")
	put(logs.path_join("godot.log"), "Godot\n[OrbMeka] partie 1-1\nune autre partie\n")
	var sign := leave(number, {"journal": logs})
	var report := Reports.waiting()
	var said: String = report.get("text", "")
	check(report.get("version") == "0.1.3.10" and report.instance == path and report.known and report.world and not report.seen and absi(report.date - now() + 30) < 5 and report.date - report.saved == 60, "a crash is waiting: " + str(report).left(200))
	check(not FileAccess.file_exists(sign) and text(report.path) == said and not said.is_empty(), "its text is the one of its file, and the sign is gone")
	check(said.contains("Version du jeu : 0.1.3.10") and said.contains("Carte graphique : Carte (d3d12 12_0)") and said.contains("Mémoire : 16,0 Go, dont 1,0 Go") and said.contains("Dernière sauvegarde : 1 min avant"), "what helps is in it")
	check(said.strip_edges().ends_with("fin") and not said.contains("une autre partie") and said.count("ligne\n") < Reports.LOG_LINES, "the last lines of the right log")
	check(["Vallée", "Château", "En famille", "Partie,", "de Partie", trial].all(func(word: String) -> bool: return not said.contains(word)), "without the names of the player: " + said.right(140))
	Reports.seen(report)
	check(Reports.waiting().is_empty() and Reports.all().size() == 1 and Reports.all()[0].seen, "seen: not shown again, still there")
	# Une sauvegarde remise en place ramène le même signe.
	leave(number, {"partie": id})
	check(Reports.waiting().is_empty() and reports().size() == 1, "the same crash is never told twice")
	# Deux plantages : un seul écran, le plus récent.
	leave(51, {}, 300)
	leave(52, {}, 100)
	report = Reports.waiting()
	check(reports().size() == 3 and absi(report.date - now() + 100) < 5, "the most recent one first")
	Reports.seen(report)
	check(Reports.waiting().is_empty(), "and the one before is seen with it")
	# Dans aucune instance.
	leave(53, {"monde": "", "ouvert": "les menus", "enregistre": 0}, 30, Reports.folder())
	report = Reports.waiting()
	check(report.get("instance") == "" and not report.known and not report.world and report.text.contains("aucun monde ouvert"), "in no instance: told too")
	fresh()

func _check_not_a_crash() -> void:
	var place := launcher_of(mine())
	leave(61, {"fini": true})
	put(place.path_join("partie-62.txt"), "")
	put(place.path_join("partie-63.txt"), "{\"partie\": \"6")
	leave(64, {}, 40 * 86400)
	put(place.path_join("partie-en-cours.json"), "{}")
	put(place.path_join("partie-préférée.txt"), "à moi")
	put(place.path_join("ouverte-65.txt"), "")
	var held := FileAccess.open(leave(66), FileAccess.READ)
	check(Reports.waiting().is_empty() and reports().is_empty(), "ended, empty, cut, too old, or still open: no report")
	check(FileAccess.file_exists(place.path_join("partie-66.txt")) and FileAccess.file_exists(place.path_join("partie-en-cours.json")) and FileAccess.file_exists(place.path_join("partie-préférée.txt")) and FileAccess.file_exists(place.path_join("ouverte-65.txt")),
		"what is open, or not a sign, stays")
	check(not [61, 62, 63, 64].any(func(number: int) -> bool: return FileAccess.file_exists(place.path_join("partie-%d.txt" % number))), "the signs that say nothing go away")
	held.close()
	for name: String in ["partie-66.txt", "partie-en-cours.json", "partie-préférée.txt", "ouverte-65.txt"]:
		DirAccess.remove_absolute(place.path_join(name))
	fresh()

func event(id: int, time: int, data := "") -> String:
	return EVENT % [id, Time.get_datetime_string_from_unix_time(time), data]

func _check_windows() -> void:
	var crash := "<Data Name='AppName'>OrbMeka.exe</Data><Data Name='ModuleName'>C:\\Users\\Zoé\\nv.dll</Data><Data Name='ExceptionCode'>c0000005</Data><Data Name='ProcessId'>0x%x</Data>"
	for each: Array in [
			["a restart asked just then", [["System", "1074", event(1074, now() - 25)]], 0, ""],
			["the PC was cut, and nothing noted since", [["System", "=41", event(41, now() - 5)]], 0, ""],
			["another program crashed", [["Application", "1000", event(1000, now() - 30, crash % 999)]], 1, ""],
			["Windows saw it crash", [["Application", "1000", event(1000, now() - 30, crash % 71)], ["System", "1074", event(1074, now() - 25)]], 1, "Dans : nv.dll\nCode : c0000005"],
			["it did not answer any more", [["Application", "1002", event(1002, now() - 30, "<Data>a</Data><Data>47</Data>")]], 1, "Le programme ne répondait plus."],
			["Windows says nothing", [], 1, ""]]:
		windows = each[1]
		leave(71)
		Reports.look()
		var all := Reports.all()
		check(all.size() == each[2] and (each[3].is_empty() or all[0].text.contains(each[3])), "%s: %d report(s)" % [each[0], each[2]])
		fresh()
	# Coupé bien après le jeu : Windows avait encore noté des choses entre les deux.
	windows = [["System", "=41", event(41, now() - 10)], ["System", "[System[TimeCreated", event(7, now() - 3000)]]
	leave(72, {}, 7200)
	check(not Reports.waiting().is_empty(), "the PC was cut long after: still a crash")
	fresh()

# Seul le programme qui vient de finir est attendu un instant : les autres parties ouvertes ne ralentissent pas l'écran.
func _check_held() -> void:
	var held := []
	for number in range(101, 107):
		held.append(FileAccess.open(leave(number), FileAccess.READ))
	var began := Time.get_ticks_msec()
	check(Reports.waiting(999).is_empty() and Time.get_ticks_msec() - began < 700, "six games open: not waited for (%d ms)" % (Time.get_ticks_msec() - began))
	var late := Thread.new()
	late.start(func() -> void:
		OS.delay_msec(200)
		held[2].close())
	var report := Reports.waiting(103)
	late.wait_to_finish()
	check(not report.is_empty() and reports().size() == 1, "the one that has just ended, still held for an instant: told")
	for file: FileAccess in held:
		file.close()
	fresh()
	for number in range(101, 107):
		DirAccess.remove_absolute(launcher_of(mine()).path_join("partie-%d.txt" % number))

func _check_kept() -> void:
	put(Reports.folder().path_join("mes notes.txt"), "à moi")
	put(Reports.folder().path_join("rapport-à-garder.txt"), "à moi")
	for number in range(80, 93):
		leave(number, {}, 5000 - number * 10)
		Reports.look()
	var all := Reports.all()
	check(all.size() == Reports.KEPT and reports().size() == Reports.KEPT + 2 and Folders.read(Reports.list_path()).rapports.size() == Reports.KEPT, "ten are kept, and only its own files go away: %d" % all.size())
	check(range(1, all.size()).all(func(at: int) -> bool: return all[at - 1].date > all[at].date), "the most recent one first")
	# Sa liste perdue : les rapports restent, et un vieux ne revient pas se montrer.
	put(Reports.list_path(), "{\"rapports\": {\"rap")
	all = Reports.all()
	check(all.size() == Reports.KEPT and all[0].version == "0.1.3.10" and all[0].date > 0, "without its list, the reports are still there")
	# Deux à la même seconde.
	fresh()
	leave(94, {"vu": now() - 9})
	leave(95, {"vu": now() - 9})
	Reports.look()
	check(reports().size() == 2, "two at the same second: two files")
	fresh()

# Les noms donnés à ses pinceaux et à leurs dossiers, rangés comme dans une instance ou comme avant ; les pseudos et les raccourcis (OrbMeka Bureau 0.3).
func _check_names() -> void:
	var place := mine().path_join("parametres/pinceaux")
	put(place.path_join("pinceau-en-cours.json"), JSON.stringify({"dossiers": [["Pour Zoé_", "Pour Zoé?"]], "ordre": ["Pour Zoé_/Tour.json"], "en_cours": {"nom": "Rempart"}}))
	put(place.path_join("pinceaux-enregistres/Pour Zoé_/Tour.json"), JSON.stringify({"forme": "x", "nom": "Tour d'Emma"}))
	put(Instances.common.path_join("parametres/pinceaux.json"), JSON.stringify({"dossiers": ["Vieux dossier"], "pinceaux": [{"forme": "x", "nom": "Vieux pinceau"}]}))
	var shortcut := mine().path_join("raccourcis/Chez Mamie.raccourci.json")
	put(shortcut, "{}")
	Instances.Players.ensure_first("Anatole")
	var names := Reports._names("")
	check(Reports.clean("joueur Anatole : /raccourcis/Chez Mamie.raccourci.json", names) == "joueur … : /raccourcis/….raccourci.json", "nor a player, nor a shortcut: " + Reports.clean("joueur Anatole : /raccourcis/Chez Mamie.raccourci.json", names))
	check(["Pour Zoé?", "Pour Zoé_", "Tour d'Emma", "Rempart", "Vieux dossier", "Vieux pinceau"].all(func(name: String) -> bool: return name in names), "the names of the brushes too")
	check(FileAccess.file_exists(place.path_join("pinceaux-enregistres/Pour Zoé_/Tour.json")), "only read")
	for file: String in [shortcut, Instances.Players.file(), place.path_join("pinceau-en-cours.json"), place.path_join("pinceaux-enregistres/Pour Zoé_/Tour.json"), Instances.common.path_join("parametres/pinceaux.json")]:
		if inside(file):
			DirAccess.remove_absolute(file)

func _check_light() -> void:
	check(Settings.LIGHT == Sign.LIGHT, "the same word on both sides")
	var words := ["--", Instances.PLAY]
	Reports.light_once = true
	check(Launcher._lightly("0.1.3.10", words) == words + ["--reglages-legers"] and not Reports.light_once, "light settings, for the next game")
	check(Launcher._lightly("0.1.3.10", words) == words, "and only this one")
	Reports.light_once = true
	check(Launcher._lightly("0.1.3.9", words) == words and not Reports.light_once, "never for a version of the game that does not know them")
	Reports.light_once = true
	check(Launcher._lightly("0.2", []) == ["--", "--reglages-legers"], "always after the « -- »")

func _check_repair() -> void:
	leave(96)
	Reports.look()
	check(Backup.CRASHES == Reports.LIST, "the same name in « Réparer »")
	leave(97)
	var crashes := func() -> Array: return Backup.look().filter(func(each: Dictionary) -> bool: return each.id.contains("crashes") or each.words.contains("partie-"))
	check(crashes.call().is_empty(), "a sign or a report is not a fault")
	var whole := text(Reports.list_path())
	put(Reports.list_path(), whole.left(whole.length() - 12))
	Backup.young = 0
	var found: Array = crashes.call()
	check(found.size() == 1 and found[0].can, "its list damaged: said")
	var fixed := Backup.fix(found)
	check(fixed.size() == 1 and fixed[0].done and crashes.call().is_empty() and Reports.all().size() == 1, "repaired, the report is still there")
	Reports.look()
	fresh()

# --- La page ---

func _check_page() -> void:
	var made: Control = CrashPage.new()
	root.add_child(made)
	made.open()
	await process_frame
	check(made.empty.is_visible_in_tree() and not made.reading.visible and made.busy_with().is_empty(), "nothing: it says so")
	leave(98, {"version": "0.1.3.10"})
	leave(99, {"version": "0.1.3.10"}, 500)
	var report := Reports.waiting()
	made.open()
	made.show_crash(report)
	check(made.crash.visible and not made.reading.visible and made.saved.text == "Dernière sauvegarde : il y a 1 min" and Reports.waiting().is_empty(), "the crash: " + made.saved.text)
	var asked_for := []
	made.relaunch.connect(func(version: String, instance: String, light: bool) -> void: asked_for.append([version, instance, light]))
	made.again_button.pressed.emit()
	made.light_button.pressed.emit()
	check(asked_for == [["0.1.3.10", mine(), false], ["0.1.3.10", mine(), true]], "played again, as usual or in light settings")
	made.report_button.pressed.emit()
	check(made.reading.visible and not made.crash.visible and made.words.text == report.text and made.rows.size() == 2, "its text at once, whole")
	check(made.back() and made.crash.visible and not made.back(), "back: to the crash, then out")
	made.open()
	check(made.reading.visible and made.words.text == text(report.path), "opened again: the last report, as in its file")
	made.rows[1].pressed.emit()
	check(made.words.text == Reports.all()[1].text, "the one before")
	made.folder_button.pressed.emit()
	check(not made.show_file(), "never the explorer during a test")
	var to := trial.path_join("copie.txt")
	made.save_to(to)
	check(text(to) == Reports.all()[1].text, "saved elsewhere, the same")
	# Windows n'a demandé que pour « notes » : « notes.txt » est un autre fichier du joueur.
	put(trial.path_join("notes.txt"), "à moi")
	made.save_to(trial.path_join("notes"))
	check(text(trial.path_join("notes.txt")) == "à moi" and text(trial.path_join("notes (2).txt")) == Reports.all()[1].text, "never over another file: " + made.status.text)
	made.save_to(trial.path_join("notes.txt"))
	check(text(trial.path_join("notes.txt")) == Reports.all()[1].text, "asked by Windows: replaced")
	report.version = "0.1.3.9"
	made.show_crash(report)
	check(not made.light_button.visible and made.again_button.visible, "no light settings for a version of the game that does not know them")
	report.known = false
	made.show_crash(report)
	check(not made.again_button.visible and made.report_button.visible, "its instance is gone: only the report")
	made.free()
	made = CrashPage.new()
	made.examples = made.example()
	root.add_child(made)
	made.open()
	check(made.reading.visible and made.rows.size() == 1 and not made.folder_button.visible, "on the Web: only an example to look at, no folder")
	made.free()
	fresh()

# --- Le gardien ---

func _check_guard() -> void:
	forget()
	for each: Array in [["plantage", true], ["normal", false]]:
		var name: String = each[0]
		var home := pc(name)
		copy_tree(trial.path_join(BASE), home)
		open_desk(home)
		# Il ne veut pas revenir au bureau après une partie.
		Options.write(Options.RETURNS, false)
		var game := start_game()
		var path := mine()
		var window := window_in(path, game)
		var sign := FileAccess.open(leave(game, {}, 1), FileAccess.READ)
		var file := launcher_of(path).path_join("partie-%d.txt" % game)
		var pid := guard(name, game)
		await wait_for(func() -> bool: return false, 2500)
		sign.close()
		if not each[1]:
			DirAccess.remove_absolute(file)
		window.close()
		await stop(game)
		check(await ended(pid), name + ": the guard ends")
		if each[1]:
			check((await opened_desks(name)).size() == 1, "a crash: the desk opens, even if the player prefers not to come back")
		else:
			check(desks(name).is_empty(), "a normal end: it does not")
		open_desk(home)
		check(Reports.waiting().is_empty() != each[1], name + ": the desk %s" % ("shows it" if each[1] else "has nothing to show"))
		forget()
