extends SceneTree
# OrbMeka Bureau 0.3 (#271) : « Joueurs » : la liste et les codes, à qui sont les instances, « Mon jeu » de chacun, changer de joueur, en supprimer un, ce que voient le
# jeu ouvert directement et un bureau qui ne connaît pas les joueurs, et la page. Cas dangereux : liste abîmée ou tenue, fiche refaite, partie ouverte, coupure au
# milieu. Tout dans un dossier d'essai ; aucun programme n'est lancé. Windows, sauf la page sans joueurs.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Players = preload("res://scripts/launcher/players.gd")
const PlayersPage = preload("res://scripts/launcher/players_page.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
const Reports = preload("res://scripts/launcher/crash_report.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Essais = preload("res://tools/essais.gd")
const CODE := "zébulon7"
const HERS := "1234"
var checks := 0
var failures := 0
var trial := ""
var trial_name := "jo%d" % OS.get_process_id()
var usual_root := Launcher.root
var current := Launcher.current_version()
var home := ""

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func put(path: String, words: String) -> void:
	if not Essais.dedans(path, trial):
		push_error("ARRET : pas dans le dossier d'essai : " + path)
		quit(3)
		return
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(words)
	file.close()

func text(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "(absent)"

func note_of(path: String) -> Dictionary:
	return Folders.read(path.path_join(Instances.NOTE))

func kept() -> Dictionary:
	return Folders.read(Instances.root.path_join(Instances.CHOICE))

func seen() -> Array:
	return Instances.scan().filter(func(entry: Dictionary) -> bool: return not entry.folder).map(func(entry: Dictionary) -> String: return entry.name)

# {fichier: empreinte} de tous les mondes et réglages, sans passer par un lien : ce qui ne doit jamais bouger en changeant de joueur.
func worlds_of(place: String, inside := "") -> Dictionary:
	var result := {}
	var dir := DirAccess.open(place.path_join(inside))
	if dir != null:
		for name in dir.get_files():
			if (inside + "/").contains("/mondes/") or (inside + "/").contains("/parametres/"):
				result[inside.path_join(name)] = FileAccess.get_md5(place.path_join(inside).path_join(name))
		for name in dir.get_directories():
			if not dir.is_link(name):
				result.merge(worlds_of(place, inside.path_join(name)))
	return result

func world(path: String, name: String) -> void:
	put(path.path_join("mondes").path_join(name).path_join("monde.json"), JSON.stringify({"id": name.md5_text().left(8), "nom": name}))

func window_in(path: String) -> FileAccess:
	var file := path.path_join("launcher/%s-1.txt" % Folders.OPEN_FILE)
	put(file, "")
	return FileAccess.open(file, FileAccess.READ)

# Ouvert sans partage, comme certains antivirus ; le moteur ne sait pas le faire. Le numéro du programme (lancé ici, arrêté ici), ou -1.
func hold_alone(file: String) -> int:
	if not Essais.dedans(file, trial):
		return -1
	var pid := OS.create_process("powershell", ["-NoProfile", "-NonInteractive", "-Command", "$f = [IO.File]::Open('%s', 'Open', 'Read', 'None'); Start-Sleep -Seconds 60" % file.replace("'", "''")])
	for time in range(300):
		if FileAccess.open(file, FileAccess.READ) == null:
			return pid
		OS.delay_msec(50)
	if pid > 0:
		OS.kill(pid)
	return -1

func let_go(pid: int, file: String) -> void:
	if pid > 0:
		OS.kill(pid)
	for time in range(200):
		if FileAccess.open(file, FileAccess.READ) != null:
			return
		OS.delay_msec(20)

func forget() -> void:
	Instances._stay_in("")
	Instances.let_go()
	Instances.leave_desk()
	Instances.common = ""
	Instances.root = ""
	Instances.chosen = ""
	Instances.after = ""
	Instances.news = ""
	Instances.refused = ""
	Instances._stuck = {}
	Instances._brought = false
	Instances.last_error = ""
	Instances.alone = false
	Instances.waiting = false
	Instances.going = {}
	Players.entered = ""
	Players.last_error = ""
	Launcher.root = usual_root
	Launcher.home = ""
	Launcher.notes = ""
	Launcher.sources = Callable()

func open_program(desk := true) -> void:
	forget()
	Desk.forced = desk
	Desk.words = PackedStringArray()
	OS.set_environment("APPDATA", home.replace("/", "\\"))
	Instances.begin()

func pc(name: String) -> void:
	home = trial.path_join(name)
	DirAccess.make_dir_recursive_absolute(home)
	open_program()

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var real := OS.get_environment("APPDATA")
	trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
	if Launcher.supported():
		_check_alone()
		_check_second()
		_check_codes()
		_check_code_held()
		_check_switch()
		_check_game_alone()
		_check_old_desk()
		_check_lost()
		_check_refused()
		_check_cut()
		_check_crashes()
		_check_folders()
		_check_removed()
		_check_list_cut()
		_check_list_taken()
		_check_visit()
		_check_old_mine()
		await _check_page()
	else:
		print("(instances: Windows only)")
	forget()
	Desk.forced = null
	Desk.words = OS.get_cmdline_user_args()
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	print("RESULT: %d players checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# --- Un seul joueur : rien ne change ---

func _check_alone() -> void:
	pc("seul")
	check(Players.all().is_empty() and Players.view().is_empty() and not Players.locked() and not FileAccess.file_exists(Players.file()), "nobody listed: nothing is written")
	var path := Instances.create("", "Course", current, Instances.FRESH)
	check(not note_of(path).has(Players.KEY) and Instances.shown(path) and Instances.shown(""), "an instance belongs to nobody, and is shown")
	check(Players.ensure_first("Zoé").length() == 8 and Players.all().size() == 1 and Players.all()[0].name == "Zoé" and Players.view().is_empty(), "one player, with a name: still everything for everyone")
	check(Players.set_code(Players.first(), CODE) and not Players.locked(), "alone, a code is never asked")
	put(path.path_join(Instances.NOTE), text(path.path_join(Instances.NOTE)).replace("{", "{\"joueur\": \"abcd0123\",", ))
	check(Instances.shown(path) and seen().has("Course"), "of an unknown player: shown")

# --- Le deuxième : tout ce qui est là va au premier ---

var first := ""
var lea := ""

func _check_second() -> void:
	pc("deux")
	world(Instances.chosen, "Vallée")
	Instances.create("", "Course", current, Instances.FRESH)
	DirAccess.make_dir_recursive_absolute(Instances.root.path_join("En famille"))
	Instances.create(Instances.root.path_join("En famille"), "Lac", "0.1.3.5", Instances.FRESH)
	var newer := Instances.root.path_join("Future")
	put(newer.path_join(Instances.NOTE), "{\"rangement\": 7, \"version\": \"0.2.0.1\"}")
	var before := text(newer.path_join(Instances.NOTE))
	var worlds := worlds_of(Instances.root)
	check(Instances.add_player("   ").is_empty() and not Instances.last_error.is_empty() and Instances.add_player("x".repeat(21)).is_empty(), "a name of 1 to 20 letters")
	lea = Instances.add_player(" Léa ")
	first = Players.first()
	check(lea.length() == 8 and first != lea and Players.all().map(func(each: Dictionary) -> String: return each.name) == [Players.FIRST_NAME, "Léa"], "a second player: " + Instances.last_error)
	check(Players.view().now == first and Players.view().first, "the first is still the one here")
	for name: String in ["Mon jeu", "Course", "En famille/Lac"]:
		check(note_of(Instances.root.path_join(name)).get(Players.KEY) == first, "« %s » is the first player's" % name)
	check(text(newer.path_join(Instances.NOTE)) == before and Instances.shown(newer) and Instances.news.contains("Future"), "one from a newer version is never rewritten: shown to all, and it is said")
	Instances.news = ""
	# Une version du jeu plus récente que le bureau ne ferme rien : seul le rangement compte (choix de l'utilisateur, 28.12).
	var ahead := Instances.create("", "Demain", "9.9.9.9", Instances.FRESH)
	check(note_of(ahead).get(Players.KEY) == first and not Instances.too_new(ahead) and not Instances.choose(ahead) and Instances.chosen == ahead and Instances.last_error.is_empty(), "a newer version of the game: his, shown and chosen like the others")
	Instances.choose(Instances.root.path_join("Mon jeu"))
	DirAccess.rename_absolute(ahead, trial.path_join("demain"))
	check(seen().size() == 4 and worlds_of(Instances.root) == worlds, "the first player sees them all; no world has moved")
	check(Instances.add_player("LÉA").is_empty() and Players.all().size() == 2, "the same name twice: no")
	check(note_of(Instances.create("", "À moi", current, Instances.FRESH)).get(Players.KEY) == first, "a new instance is the chosen player's")

func _check_codes() -> void:
	check(Players.set_code(first, "abc") == false and not Players.has_code(first), "a code has at least 4 letters")
	check(Players.set_code(first, CODE) and Players.set_code(lea, HERS), "both have a code")
	var written := text(Players.file()) + text(Players._code_file())
	check(not written.contains(CODE) and not written.contains(HERS) and not written.contains(HERS.sha256_text()) and not written.contains(CODE.sha256_text()), "never written as it is, nor as a bare print")
	var other: Array = Players._data().joueurs
	check(not other[0].has("code") and FileAccess.file_exists(Players._code_file()), "the first player's is in its own file")
	var start := Time.get_ticks_msec()
	check(Players.opens(first, CODE) and not Players.opens(first, HERS) and not Players.opens(first, ""), "the first player's door: only his code")
	print("three tries: %d ms" % (Time.get_ticks_msec() - start))
	check(Players.opens(lea, HERS) and Players.opens(lea, CODE) and not Players.opens(lea, "12345"), "hers: her code, or the first player's")
	check(Players.set_code(lea, "") and not Players.has_code(lea) and Players.opens(lea, ""), "taken away: her door is open")
	# Collé depuis un gestionnaire de mots de passe : long, tous les signes, jamais coupé.
	var long := ("É ß€🦊\\\"'<>{}%s ;& " + "aZ9#").repeat(8).left(127) + "!"
	check(long.length() == 128 and Players.set_code(lea, long + "\r\n") and Players.opens(lea, long) and Players.opens(lea, "  " + long + "\n") and not Players.opens(lea, long.left(127)) and not Players.opens(lea, long.left(32)), "128 signs of all kinds, with a line break pasted after")
	check(not text(Players.file()).contains(long.left(20)) and not Players.set_code(lea, long + "x") and Players.last_error.contains("129") and Players.opens(lea, long), "one more: refused with a sentence, the one before stays")
	# Ramenés d'une page Web ou d'un fichier, ils ne se voient pas : insécable, de largeur nulle, marque du début.
	for space: String in ["\u00a0", "\u200b", "\ufeff", " \u200b\u00a0 \r\n"]:
		check(Players.set_code(lea, space + "ab cd" + space) and Players.opens(lea, "ab cd") and Players.opens(lea, "ab cd" + space), "an unseen space at the edge (%x): the same code" % space.strip_edges().unicode_at(0))
	check(Players.set_code(lea, "ab\u00a0cd") and not Players.opens(lea, "abcd") and not Players.set_code(lea, "\u00a0\u200b12"), "inside, it counts; at the edge, not as a letter")
	check(Players.set_code(lea, HERS), "and back")
	open_program()
	check(Players.locked(), "the desk opens again: the code of the last player is asked")
	DirAccess.remove_absolute(Players._code_file())
	check(not Players.locked() and not Players.has_code(first) and Players.has_code(lea), "forgotten: his file erased in the explorer, his code is gone, nobody else's")
	put(Players._code_file(), "{\"empreinte\": \"ab")
	check(not Players.locked(), "a damaged one locks nobody in")
	put(Players._code_file(), "{\"empreinte\": \"ab\", \"sel\": \"cd\", \"tours\": 1e15}")
	check(not Players.locked(), "nor one that would take forever")
	check(Players.set_code(first, CODE) and Players.has_code(first), "a new one replaces it")

# Son code ne peut pas changer maintenant : un autre programme tient le fichier.
func _check_code_held() -> void:
	var held := hold_alone(Players._code_file())
	check(held > 0 and not Players.set_code(first, "nouveau7") and Players.last_error == Players.NOT_KEPT, "his code held by another program: not changed, and said")
	let_go(held, Players._code_file())
	check(Players.opens(first, CODE) and not Players.opens(first, "nouveau7"), "the one before stays")
	DirAccess.remove_absolute(Players._code_file())
	check(not Players.has_code(first), "then forgotten, its file erased: the refused one does not come back")
	check(Players.set_code(first, CODE), "(his code again)")

# --- Changer de joueur ---

func _check_switch() -> void:
	var mine := Instances.root.path_join("Mon jeu")
	var course := Instances.root.path_join("Course")
	Players.entered = first
	Instances.choose(course)
	var worlds := worlds_of(Instances.root)
	check(Instances.choose_player(lea) and Players.view().now == lea and Players.entered == lea, "Léa is here: " + Instances.last_error)
	var hers := Instances.root.path_join("Mon jeu (Léa)")
	check(Instances.chosen == hers and Instances.default_instance() == hers and kept().mon_jeu == "Mon jeu (Léa)" and kept().choisie == "Mon jeu (Léa)", "in her own « Mon jeu », where the game and the older desks look")
	check(note_of(hers).get(Players.KEY) == lea and note_of(hers).get(Instances.MINE_KEY) == true and note_of(hers).get(Instances.OLD_WORLDS_KEY) == "plus_tard", "made for her; the old worlds are not offered")
	check(Folders.names_in(hers.path_join("parametres"), true).is_empty() and Folders.once(hers), "with new settings, and real folders")
	check(seen() == ["Future", "Mon jeu (Léa)"], "she sees hers, and what is nobody's: " + str(seen()))
	check(not Instances.shown(mine) and Instances.shown(hers) and Instances.shown(""), "shown says the same")
	check(note_of(mine).get(Instances.MINE_KEY) == true, "the first player's « Mon jeu » keeps its mark")
	check(not Instances.choose(course) and Instances.chosen == hers and Instances.last_error.contains("autre joueur"), "the desk does not go into another's")
	check(Instances.create("", "Course", current).is_empty() and Instances.last_error.contains("autre joueur"), "a name already taken by another: said")
	check(not Folders.names_in(Instances.root).any(func(name: String) -> bool: return name.begins_with(".")), "no draft left")
	var now := Instances.rename(hers, "Chez Léa")
	check(kept().mon_jeu == "Chez Léa" and Instances.default_instance() == now, "renamed: still hers")
	check(Instances.choose_player(first) and Instances.chosen == course and Instances.default_instance() == mine and kept().mon_jeu == "Mon jeu", "back to the first: where he was, with his « Mon jeu »")
	check(not seen().has("Chez Léa") and seen().has("Course"), "and his instances")
	check(Instances.rename(course, "Rallye").ends_with("Rallye") and Instances.choose_player(lea) and Instances.chosen == now, "back to her: her own again, no second one")
	check(Instances.choose_player(first) and Instances.chosen.ends_with("Rallye"), "his renamed instance is found")
	worlds.erase("")
	var after := worlds_of(Instances.root)
	check(worlds.keys().all(func(file: String) -> bool: return after.get(file.replace("Course/", "Rallye/")) == worlds[file]), "no world and no setting has changed")

# Le jeu ouvert directement : « Mon jeu » du dernier joueur choisi.
func _check_game_alone() -> void:
	Instances.choose_player(lea)
	var hers := Instances.chosen
	open_program(false)
	check(Instances.here == hers and Instances.after.is_empty() and Instances.default_instance() == hers, "OrbMeka.exe opened alone: her « Mon jeu », nothing asked: " + Instances.after)
	open_program()
	check(Instances.chosen == hers and Players.view().now == lea, "the desk again: the last player")

# --- Un bureau 0.1 ou 0.2, ou un jeu d'avant : il ne connaît pas les joueurs ---

func _check_old_desk() -> void:
	var hers := Instances.chosen
	var mine := Instances.root.path_join("Mon jeu")
	# Il montre tout, et peut choisir l'instance d'un autre.
	Instances._keep({"choisie": "Mon jeu"})
	open_program()
	check(Instances.chosen == hers and Players.view().now == lea, "it chose another's instance: here, hers opens")
	# Il a pris un autre « Mon jeu » comme le sien.
	Instances._keep({"mon_jeu": "Mon jeu", "choisie": "Mon jeu"})
	open_program()
	check(Instances.chosen == hers and kept().mon_jeu == "Chez Léa", "it noted another's « Mon jeu »: put right, no new one")
	check(Instances.choose_player(first) and Instances.default_instance() == mine, "and the first player's is still his")
	# Sa fiche refaite sans son joueur (0.1.3.5, fiche abîmée).
	var note := note_of(mine)
	note.erase(Players.KEY)
	note.erase(Instances.MINE_KEY)
	Folders.write(mine.path_join(Instances.NOTE), note)
	open_program()
	check(Instances.make_default() == mine and note_of(mine).get(Players.KEY) == first and note_of(mine).get(Instances.MINE_KEY) == true, "its note made again without its player: his again")
	put(hers.path_join(Instances.NOTE), text(hers.path_join(Instances.NOTE)).left(-20))
	check(Instances.player_of(hers, Players.view()) == lea, "a note cut short still tells whose it is")
	check(Instances.choose_player(lea) and Instances.chosen == hers and note_of(hers).get(Players.KEY) == lea, "and it is written again")
	# Il renomme celle d'un autre joueur : pas une fausse alerte en revenant à lui.
	DirAccess.rename_absolute(mine, Instances.root.path_join("Autre nom"))
	Instances.news = ""
	check(Instances.choose_player(first) and Instances.default_instance().ends_with("/Autre nom") and Instances.news.is_empty(), "renamed by an older desk: found again, and nothing alarming is said: " + Instances.news)
	Instances.rename(Instances.root.path_join("Autre nom"), "Mon jeu")
	Instances.choose_player(lea)

# --- La liste perdue ou abîmée ---

func _check_lost() -> void:
	var good := text(Players.file())
	var all := Instances._all().size()
	put(Players.file(), good.left(60))
	check(Players.unreadable() and seen().size() == all and not Players.locked(), "a damaged list: everything is shown, nothing is asked")
	var bad := text(Players.file())
	check(Instances.add_player("Tom").is_empty() and not Instances.choose_player(first) and not Players.rename(lea, "Tom") and not Players.set_code(lea, "5678") and text(Players.file()) == bad, "and it is never replaced: " + Instances.last_error)
	# Sans passer par Instances, qui refuse déjà : la liste se garde elle-même.
	check(Players.add("Tom").is_empty() and Players.last_error == Players.UNREADABLE and Players.ensure_first("Tom").is_empty() and text(Players.file()) == bad, "nor by the list itself, asked directly: " + Players.last_error)
	open_program()
	check(Instances.is_instance(Instances.chosen) and Instances._all().size() == all and text(Players.file()) == bad, "the desk opens as before, with no new instance")
	DirAccess.remove_absolute(Players.file())
	check(seen().size() == all and Players.all().is_empty(), "erased: everything is shown")
	var again := Instances.add_player("Tom")
	check(not again.is_empty() and seen().size() == all and Players.first() != first, "a new list: all that is there goes to the new first player")
	put(Players.file(), good.replace("\"format\": 1", "\"format\": 9"))
	check(Players.all().size() == 2 and not Players.rename(lea, "Tom") and Players.last_error == Instances.BUREAU_TOO_NEW, "written by a newer version: read, never written")
	put(Players.file(), good)
	for path: String in Instances._all():
		var note := note_of(path)
		if note.get(Players.KEY) != null:
			note[Players.KEY] = lea if path.ends_with("Chez Léa") else first
			Folders.write(path.path_join(Instances.NOTE), note)
	open_program()

# --- Une partie ouverte, un fichier tenu ---

func _check_refused() -> void:
	Instances.choose_player(first)
	var mine := Instances.root.path_join("Mon jeu")
	var chosen := Instances.chosen
	var lists := text(Players.file())
	var window := window_in(mine)
	check(not Instances.choose_player(lea) and Instances.last_error == Instances.PLAYING and Instances.add_player("Tom").is_empty() and not Instances.remove_player(lea, false), "someone is playing: the players do not move")
	check(text(Players.file()) == lists and Instances.chosen == chosen, "nothing has changed")
	window.close()
	check(not Instances.choose_player("inconnu") and Players.view().now == first, "an unknown player: no")
	# Son « Mon jeu » ne peut pas se faire : tout revient.
	Players.pass_to(first)
	var tom := Instances.add_player("Tom")
	var choice := kept()
	Instances.root = Instances.root + "/" + "x".repeat(200)
	var long := Instances.root
	check(not Instances.choose_player(tom) and Players.view().now == first and not Instances.last_error.is_empty(), "her « Mon jeu » cannot be made: the first player is still here: " + Instances.last_error)
	Instances.root = long.get_base_dir()
	check(kept() == choice and Instances.chosen == chosen, "and what the game reads is as before")
	check(Instances.remove_player(tom, false) and not Players.known(tom), "Tom had nothing: gone")

# --- Coupé au milieu ---

func _check_cut() -> void:
	# Changement de joueur : noté dans la liste, pas encore dans la note que lit le jeu.
	Instances.choose_player(first)
	var hers := Instances.root.path_join("Chez Léa")
	Players.pass_to(lea)
	check(kept().mon_jeu == "Mon jeu", "cut in the middle of a change")
	open_program()
	check(Instances.chosen == hers and kept().mon_jeu == "Chez Léa" and Instances.after.is_empty(), "the next start finishes it")
	Instances.choose_player(first)
	# Le deuxième joueur en train d'être ajouté.
	pc("coupé")
	var course := Instances.create("", "Course", current, Instances.FRESH)
	Players.ensure_first()
	Instances._note(course, {Players.KEY: Players.first()})
	open_program()
	check(seen().size() == 2 and Players.view().is_empty(), "cut before the second player is in the list: one player, everything shown")
	check(not Instances.add_player("Léa").is_empty() and Instances.instances_of(Players.first()).size() == 2, "done again: both are the first player's")

# La nouvelle liste écrite à côté, l'ancienne enlevée : coupé juste avant de la mettre à sa place.
func _check_list_cut() -> void:
	pc("liste coupée")
	lea = Instances.add_player("Léa")
	Players.set_code(lea, HERS)
	Instances.choose_player(lea)
	var file := Players.file()
	DirAccess.rename_absolute(file, file + ".tmp")
	open_program()
	check(Players.all().size() == 2 and Players.locked() and seen() == ["Mon jeu (Léa)"], "cut before the new list is in its place: the same players, her code is asked: " + str(seen()))
	check(note_of(Instances.create("", "Course", current, Instances.FRESH)).get(Players.KEY) == lea, "and what she makes is hers")
	var words := text(file if FileAccess.file_exists(file) else file + ".tmp")
	DirAccess.remove_absolute(file)
	put(file + ".tmp", words.left(60))
	check(Players.all().is_empty() and seen().size() == 3 and not Instances.add_player("Tom").is_empty() and Players.all().size() == 2, "only half a list: everything is shown, and a new one can be made")

# Un autre programme prend la liste juste après qu'add_player y a lu le premier joueur. L'arrêt est mis là dans une copie d'instances.gd gardée en mémoire : jamais
# dans le code du jeu.
func _check_list_taken() -> void:
	pc("liste prise")
	lea = Instances.add_player("Léa")
	Instances.choose_player(lea)
	Instances.create("", "Course", current, Instances.FRESH)
	var whose := func() -> Array: return Instances._all().map(func(path: String) -> String: return note_of(path).get(Players.KEY, ""))
	var before: Array = whose.call()
	var line := "\tvar first := Players.ensure_first()\n"
	var words := FileAccess.get_file_as_string("res://scripts/launcher/instances.gd")
	var stopped := GDScript.new()
	stopped.source_code = words.replace(line, line + "\tEngine.get_meta(\"arret\").call()\n")
	check(words.count(line) == 1 and stopped.reload() == OK, "(a stop, in this test only)")
	stopped.common = Instances.common
	stopped.root = Instances.root
	var held := [-1]
	Engine.set_meta("arret", func() -> void: held[0] = hold_alone(Players.file()))
	var tom: String = stopped.add_player("Tom")
	let_go(held[0], Players.file())
	Engine.remove_meta("arret")
	check(held[0] > 0 and whose.call() == before and before.count(lea) == 2, "the list taken while a player is added: nobody's instance changes hands: %s → %s" % [before, whose.call()])
	check(tom.is_empty() and stopped.last_error == Players.UNREADABLE and Players.all().size() == 2, "nobody is added, and it is said: " + stopped.last_error)
	check(not Instances.add_player("Tom").is_empty() and whose.call() == before, "free again: added, and each one keeps his")

# Le jeu ouvert directement dans le dossier de Léa, pendant que le premier joueur est choisi : un raccourci l'emmène ailleurs, puis il revient.
func _check_visit() -> void:
	pc("visite")
	lea = Instances.add_player("Léa")
	Instances.choose_player(lea)
	var hers := Instances.chosen
	Instances.choose_player(Players.first())
	var shared := Instances.create("", "À tous", current, Instances.FRESH)
	var note := note_of(shared)
	note.erase(Players.KEY)
	Folders.write(shared.path_join(Instances.NOTE), note)
	var usual := Instances.program_path
	Instances.program_path = hers.path_join("launcher/versions/%s/OrbMeka.exe" % current)
	put(Instances.program_path, "")
	open_program(false)
	check(Instances.here == hers and not Instances.shown(hers), "OrbMeka.exe opened in her folder, the first player chosen: her instance")
	Instances.going = {"back": hers, "id": "x", "name": "Lac", "file": ""}
	check(Instances.visit(shared) and Instances.here == shared, "a shortcut goes to another: " + Instances.last_error)
	check(Instances.visit(hers) and Instances.here == hers, "and comes back where it was: " + Instances.last_error)
	Instances.visit(shared)
	Instances.going = {}
	check(not Instances.visit(hers) and Instances.last_error.contains("autre joueur") and Instances.here == shared, "not coming back: another's stays closed")
	Instances.program_path = usual

# Ouvert avec un bureau 0.1 ou 0.2 pendant que Léa est choisie : il a noté comme « Mon jeu » celle d'un autre, et enlevé la marque de la sienne, jetée puis reprise là-bas.
func _check_old_mine() -> void:
	pc("ancien bureau")
	lea = Instances.add_player("Léa")
	first = Players.first()
	Instances.choose_player(lea)
	var hers := Instances.chosen
	var mine := Instances.root.path_join("Mon jeu")
	world(hers, "Forêt")
	var all := func() -> Array: return Instances._all().map(func(path: String) -> String: return path.get_file())
	var unmark := func(path: String) -> void:
		var note := note_of(path)
		note.erase(Instances.MINE_KEY)
		Folders.write(path.path_join(Instances.NOTE), note)
	unmark.call(hers)
	Instances._keep({"mon_jeu": "Mon jeu", "choisie": "Mon jeu"})
	open_program()
	check(Instances.chosen == hers and note_of(hers).get(Instances.MINE_KEY) == true and kept().mon_jeu == "Mon jeu (Léa)" and all.call().size() == 2 and Instances.news.is_empty(), "her « Mon jeu » without its mark: hers again, never an empty one beside it: %s %s" % [all.call(), Instances.news])
	# Jetée et reprise là-bas sans le rouvrir : plus rien n'est noté.
	unmark.call(hers)
	Instances._keep({"mon_jeu": "", "choisie": "Mon jeu"})
	open_program()
	check(Instances.chosen == hers and note_of(hers).get(Instances.MINE_KEY) == true and all.call().size() == 2 and Instances.news.is_empty(), "nothing noted any more: hers again: %s %s" % [all.call(), Instances.news])
	Instances.choose_player(first)
	unmark.call(mine)
	Instances._keep({"mon_jeu": "Mon jeu (Léa)", "choisie": "Mon jeu (Léa)"})
	open_program()
	check(Instances.chosen == mine and note_of(mine).get(Instances.MINE_KEY) == true and all.call().size() == 2, "the first player's, the same: " + str(all.call()))
	# Renommée là-bas ; une autre, faite là-bas, sans joueur, a pris son nom : la marque dit laquelle est la sienne.
	Instances.choose_player(lea)
	var renamed := Instances.root.path_join("Forêts")
	DirAccess.rename_absolute(hers, renamed)
	put(hers.path_join(Instances.NOTE), JSON.stringify({"version": current, "rangement": 1, "creation": "2026-01-01T00:00:00"}))
	Instances._keep({"mon_jeu": "Mon jeu", "choisie": "Mon jeu"})
	open_program()
	check(Instances.chosen == renamed and all.call().size() == 3 and Instances.news.is_empty(), "renamed there, and its name taken: still the one that is hers: %s %s" % [Instances.chosen.get_file(), Instances.news])
	# À ce nom, il y a maintenant celle d'un autre.
	DirAccess.rename_absolute(hers, trial.path_join("neuve"))
	Instances.choose_player(first)
	Instances.choose_player(lea)
	unmark.call(renamed)
	Instances._note(renamed, {Players.KEY: first})
	Instances._keep({"mon_jeu": "Mon jeu", "choisie": "Mon jeu"})
	open_program()
	hers = Instances.chosen
	check(hers != renamed and hers != mine and note_of(hers).get(Players.KEY) == lea, "another's at this place: never opened, she has her own: " + hers.get_file())
	# Rangée par une version plus récente.
	Instances.choose_player(first)
	Instances.choose_player(lea)
	unmark.call(hers)
	Instances._note(hers, {"rangement": 9})
	Instances._keep({"mon_jeu": "Mon jeu", "choisie": "Mon jeu"})
	var before: Array = all.call()
	var words := text(hers.path_join(Instances.NOTE))
	open_program()
	check(Instances.default_instance().is_empty() and Instances.chosen != hers and all.call() == before and text(hers.path_join(Instances.NOTE)) == words and Instances.news.contains("plus récente"), "arranged by a newer version: said, not touched, and no empty one: " + Instances.news)
	# Jetée là-bas, jamais reprise.
	DirAccess.rename_absolute(hers, trial.path_join("jetée"))
	open_program()
	check(Instances.chosen != mine and all.call().size() == before.size() and Instances.news.contains(Instances.MOVED), "gone: a new one, and it is said: " + Instances.news.left(60))
	# Jetée ici, par elle : une autre à elle, faite ensuite à ce nom, reste une instance ordinaire.
	hers = Instances.chosen
	var other := Instances.create("", "Autre", current, Instances.FRESH)
	Instances.choose(other)
	var gone := Instances.trash(hers)
	DirAccess.rename_absolute(other, hers)
	Instances.news = ""
	open_program()
	check(gone and Instances.chosen != hers and note_of(hers).get(Players.KEY) == lea and not note_of(hers).has(Instances.MINE_KEY), "thrown here, and its name taken: not taken for hers: %s %s" % [Instances.chosen.get_file(), Instances.last_error])

# Le rapport de plantage : ceux des autres ne se montrent pas, mais tous sont écrits, et tous les noms y sont cachés.
func _check_crashes() -> void:
	var one := Players.first()
	var two: String = Players.all()[1].id
	Instances.choose_player(two)
	var hers := Instances.chosen
	Instances.choose_player(one)
	var his := Instances.chosen
	Reports.ask_windows = func(_journal: String, _query: String) -> String: return ""
	var time := int(Time.get_unix_time_from_system())
	for each: Array in [[hers, 71, 90], [his, 72, 40]]:
		put(Instances.data_of(each[0], true).path_join("launcher/partie-%d.txt" % each[1]), JSON.stringify({"partie": "p%d" % each[1], "programme": each[1], "debut": time - 900, "version": current})
			+ "\n" + JSON.stringify({"ouvert": "les menus", "vu": time - each[2]}))
	var found := Reports.waiting()
	check(found.get("instance") == his and Reports.all().size() == 1 and Reports._reports().size() == 2, "both crashes are written, only his is shown")
	Reports.seen(found)
	check(Reports._names("").has(Instances.name_of(hers)), "her names are still hidden in his reports")
	Instances.choose_player(two)
	found = Reports.waiting()
	check(found.get("instance") == hers and not found.seen and Reports.all().size() == 1, "hers waits for her, still new")
	Reports.ask_windows = Callable()
	Instances.choose_player(one)

func _check_folders() -> void:
	var id: String = Players.all()[1].id
	var both := Instances.create_folder("", "À deux")
	var his := Instances.create_folder("", "À lui")
	Instances.create(both, "Un", current, Instances.FRESH)
	Instances.create(his, "Deux", current, Instances.FRESH)
	var empty := Instances.create_folder("", "Vide")
	Instances.choose_player(id)
	Instances.create(both, "Trois", current, Instances.FRESH)
	var rows := {}
	for entry: Dictionary in Instances.scan():
		rows[entry.name] = entry
	check(rows.has("À deux") and rows["À deux"].count == 1 and rows.has("Trois") and not rows.has("Un"), "a shared folder: only hers inside")
	check(not rows.has("À lui") and not rows.has("Deux") and rows.has("Vide"), "a folder with only another's: not shown, never « empty »")
	check(not Instances.folders().any(func(each: Dictionary) -> bool: return each.path == his) and Instances.scan({}, true).size() > Instances.scan().size(), "nor offered as a place")
	check(Instances.scan({both: true}).any(func(entry: Dictionary) -> bool: return entry.path == both), "closed, it is still there")
	Instances.arrange(empty, "Vide", both)
	check(DirAccess.dir_exists_absolute(both.path_join("Vide")), "folders still move")
	check(Instances.create_folder("", "À lui").is_empty() and Instances.last_error.contains("autre joueur"), "the name of a folder that is not shown: said why: " + Instances.last_error)
	check(Instances.create_folder("", "À deux").is_empty() and not Instances.last_error.contains("autre joueur"), "one that is: as usual: " + Instances.last_error)
	put(Instances.root.path_join("Notes"), "")
	check(Instances.create_folder("", "Notes").is_empty() and not Instances.last_error.contains("autre joueur"), "a file with this name too: " + Instances.last_error)
	Instances.choose_player(Players.first())

# --- Supprimer un joueur ---

func _check_removed() -> void:
	var one := Players.first()
	var two: String = Players.all()[1].id
	var hers := Instances.root.path_join("Mon jeu (Léa)")
	world(hers, "Forêt")
	var before := FileAccess.get_md5(hers.path_join("mondes/Forêt/monde.json"))
	check(not Instances.remove_player(one, false) and not Players.remove(one) and Players.known(one), "the first player stays as long as there are others")
	Instances.choose_player(two)
	check(not Instances.remove_player(two, true) and Players.known(two), "only the first player removes one")
	Instances.choose_player(one)
	var held := FileAccess.open(hers.path_join(Instances.NOTE), FileAccess.READ)
	var gone := Instances.remove_player(two, true)
	held.close()
	check(gone or (Players.known(two) and not Instances.last_error.is_empty()), "a file held: all of it, or she stays with what is left")
	if gone:
		return
	check(Instances.remove_player(two, false) and not Players.known(two), "given to the first player: " + Instances.last_error)
	check(note_of(hers).get(Players.KEY) == one and not note_of(hers).has(Instances.MINE_KEY) and FileAccess.get_md5(hers.path_join("mondes/Forêt/monde.json")) == before, "hers are his now, worlds untouched; not a second « Mon jeu »")
	check(Players.view().is_empty() and Players.all().size() == 1 and seen().size() == Instances._all().size() and Instances.default_instance().ends_with("/Mon jeu"), "one player left: as before")
	# À la Poubelle.
	var tom := Instances.add_player("Tom")
	Instances.choose_player(tom)
	world(Instances.chosen, "Île")
	var his := Instances.chosen
	Instances.choose_player(one)
	check(Instances.remove_player(tom, true) and not DirAccess.dir_exists_absolute(his) and not Players.known(tom), "to the Trash: " + Instances.last_error)
	var bin: GDScript = load(Instances.TRASH)
	var there: Array = bin.items()
	check(there.any(func(item: Dictionary) -> bool: return item.name == "Mon jeu (Tom)"), "it waits there: " + str(there.map(func(item: Dictionary) -> String: return item.name)))

# --- La page ---

func labels(node: Node) -> String:
	return "\n".join(node.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text))

func press(page: Control, words: String) -> bool:
	for button: Button in page.questions.find_children("*", "Button", true, false):
		if not button.is_queued_for_deletion() and (button.accessibility_name if button.text.is_empty() else button.text).begins_with(words):
			button.pressed.emit()
			return true
	return false

func answer(page: Control, words: String, button: String) -> void:
	page.questions.name_field.text = words
	press(page, button)

func _check_page() -> void:
	pc("page")
	var page: Control = PlayersPage.new()
	root.add_child(page)
	page.use_theme(LauncherTheme.build(1.0, "dark"), "dark")
	page.size = Vector2(1280, 654)
	var times := [0]
	page.entered.connect(func() -> void: times[0] += 1)
	page.open()
	await process_frame
	check(page.tiles.size() == 1 and page.tiles[""].has("rename") and not page.tiles[""].has("code") and page.add_button != null, "alone: one tile, its name, and « + »")
	page.ask_new()
	answer(page, "Léa", "Ajouter")
	check(Players.all().size() == 2 and page.tiles.size() == 2 and not page.questions.visible, "a second player from the page")
	var one := Players.first()
	var two: String = Players.all()[1].id
	check(page.tiles[two].has("remove") and page.tiles[two].has("rename") and not page.tiles[two].has("code") and not page.tiles[one].has("remove") and page.tiles[one].has("code"), "what the first player can do")
	page.ask_rename(Players.all()[0])
	answer(page, "Zoé", "Enregistrer")
	check(Players.all()[0].name == "Zoé" and labels(page).contains("Zoé"), "renamed")
	page.ask_code(Players.all()[0])
	check(page.questions.text.text.contains("pas dans Windows") and page.questions.text.text.contains("mot de passe"), "it says what a code does not do")
	answer(page, "zz", "Enregistrer")
	check(page.questions.visible and not Players.has_code(one), "too short: the question stays")
	answer(page, CODE, "Enregistrer")
	check(Players.has_code(one) and not Players.locked() and page.questions.name_field.text != CODE or not page.questions.visible, "a code, and he stays in")
	# La case d'un code : rien n'y est coupé, et on peut y coller. Le vrai presse-papiers est à l'utilisateur : jamais touché ici.
	page.ask_code(Players.all()[0])
	var field: LineEdit = page.questions.name_field
	check(field.max_length == 0 and field.shortcut_keys_enabled and field.context_menu_enabled and page.questions.text.text.contains(PlayersPage.PASTE), "a code can be pasted, and it says so")
	check(field.get_menu().item_count == 1 and field.get_menu().get_item_id(0) == LineEdit.MENU_PASTE and field.get_menu().get_item_text(0) == "Coller", "right click: paste, in French")
	check(InputMap.action_get_events("ui_paste").map(func(event: InputEvent) -> String: return event.as_text()) == ["Ctrl+V", "Shift+Insert"], "and its two shortcuts")
	answer(page, "x".repeat(200), "Enregistrer")
	check(page.questions.visible and page.questions.message.text.contains("200") and field.text.length() == 200 and Players.opens(one, CODE), "200 signs: refused, nothing cut: " + page.questions.message.text)
	page.questions.close()
	check(field.text.is_empty(), "closed: no code stays in it")
	page.go_to(two)
	check(times[0] == 1 and Players.view().now == two and not page.questions.visible, "Léa has no code: straight in")
	check(not page.tiles[one].has("rename") and not page.tiles[one].has("code") and not page.tiles[one].has("remove"), "she changes nothing of his")
	page.go_to(one)
	check(page.questions.visible and page.questions.name_field.secret and times[0] == 1, "his code is asked, hidden")
	answer(page, "faux", "Entrer")
	check(page.questions.visible and Players.view().now == two and page.questions.name_field.text.is_empty(), "a wrong one: nothing moves, nothing stays written")
	# Entrée valide, et un retour à la ligne collé avec le code ne gêne pas.
	page.questions.name_field.text = "faux\n"
	page.focus_first()
	check(page.questions.name_field.has_focus(), "the cursor is in the code")
	for down: bool in [true, false]:
		var enter := InputEventKey.new()
		enter.keycode = KEY_ENTER
		enter.pressed = down
		root.push_input(enter)
	check(page.questions.message.text == "Ce n'est pas ce code." and page.questions.name_field.text.is_empty(), "Enter answers")
	press(page, "Code oublié")
	check(page.questions.text.text.contains(Players.FIRST_CODE), "forgotten: the way out is said")
	page.questions.close()
	page.go_to(one)
	answer(page, CODE + "\r\n", "Entrer")
	check(Players.view().now == one and times[0] == 2 and page.questions.name_field.text.is_empty(), "the right one: in, and the code is not kept in the question")
	# Le premier joueur sans code, un autre avec : un conseil, et de quoi le suivre.
	check(not page.code_button.visible, "the first player has a code: no advice")
	Players.set_code(one, "")
	page.open()
	check(not page.code_button.visible, "nobody has one: no advice")
	Players.set_code(two, HERS)
	page.open()
	check(page.code_button.visible and page.code_button.text == "Mettre un code" and page.note.text.contains("n'a pas de code"), "hers is useless without his: said")
	Players.entered = two
	Instances.choose_player(two)
	page.open()
	times[0] = 0
	page.code_button.pressed.emit()
	check(times[0] == 1 and page.then_code and Players.view().now == one and not page.questions.visible, "from hers: he comes in first, the screen follows")
	page.open()
	check(page.questions.visible and page.questions.title.text == "Ton nouveau code" and not page.then_code, "then the page asks him for one")
	answer(page, CODE, "Enregistrer")
	check(Players.has_code(one) and not page.code_button.visible and not page.note.text.contains("n'a pas de code"), "done: the advice is gone")
	Players.set_code(two, "")
	times[0] = 2
	Players.entered = ""
	page.open()
	check(page.add_button == null and page.tiles[one].size() == 1 and page.tiles[two].size() == 1, "the desk just opened: only the door")
	page.go_to(one)
	answer(page, CODE, "Entrer")
	check(times[0] == 3 and not Players.locked(), "opened by his code")
	page.why_wait = func() -> String: return "Un instant."
	page.go_to(two)
	check(times[0] == 3 and page.note.text == "Un instant.", "something is being done: it waits")
	page.why_wait = func() -> String: return ""
	page.ask_remove(Players.all()[1])
	check(press(page, "La donner à « Zoé »") and Players.all().size() == 1 and Instances._all().size() == 2, "removed, her instance given: " + page.note.text)
	root.remove_child(page)
	page.free()
