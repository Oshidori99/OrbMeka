extends SceneTree
# 0.1.3.7 (#477) : « Réparer » un autre dossier (repair_elsewhere.gd) et les versions (repair_versions.gd). Le dossier choisi ne change jamais, pas même une date ; les
# mondes de la nouvelle instance sont comparés fichier par fichier ; arrêté ou tué n'importe où, rien n'est à moitié fait ; une source fausse ne change rien.
# Tout dans un dossier d'essai : « là-bas », les données d'un autre PC ; « ici », celles de ce PC. Une partie seulement : … -- _killed _broken
const Essais = preload("res://tools/essais.gd")
const Elsewhere = preload("res://scripts/launcher/repair_elsewhere.gd")
const Versions = preload("res://scripts/launcher/repair_versions.gd")
const Backup = preload("res://scripts/launcher/backup.gd")
const Repair = preload("res://scripts/launcher/repair.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Shelves = preload("res://scripts/world/world_shelves.gd")
const Store = preload("res://scripts/world/world_store.gd")
const Copies = preload("res://scripts/world/world_copies.gd")
const Metadata = preload("res://scripts/world/world_metadata.gd")
const Zones = preload("res://scripts/terrain/world_zones.gd")
const Shortcuts = preload("res://scripts/launcher/world_shortcuts.gd")

var checks := 0
var failures := 0
var trial := ""
# Court : une sauvegarde et un brouillon ajoutent beaucoup de lettres.
var trial_name := "ra%d" % OS.get_process_id()
var now := Launcher.current_version()
# Des données neuves pour chaque partie.
var here := ""
# Les données de « là-bas » : le dossier OrbMeka, le bureau, et ses instances.
var far := ""
var far_old := ""
var far_tidy := ""

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _run() -> void:
	if not OS.has_feature("windows"):
		print("(réservé à Windows)\nRESULT: 0 repair elsewhere checks, 0 failures")
		quit()
		return
	var real := OS.get_environment("APPDATA")
	var real_root := Launcher.root
	trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
	Backup.calm = 0.0
	Repair.running = func() -> Dictionary: return {}
	Elsewhere.ready()
	_build()
	var parts := [_guesses, _fits, _turns, _refusals, _data, _several, _own_folders, _one_newer, _links, _players, _backup, _one_world, _broken, _wrong_sources, _stopped, _killed, _room, _held, _older]
	var wanted := OS.get_cmdline_user_args()
	for part: Callable in parts.filter(func(each: Callable) -> bool: return wanted.is_empty() or each.get_method() in wanted):
		var start := Time.get_ticks_msec()
		here = "ici%d" % parts.find(part)
		_point_at(here)
		part.call()
		Backup.at_step = Callable()
		Backup.free_space = Callable()
		Elsewhere.stopping = false
		print("  (%s : %.1f s)" % [part.get_method(), (Time.get_ticks_msec() - start) / 1000.0])
	Repair.running = Callable()
	Backup.calm = 2.0
	Instances.common = ""
	Instances.root = ""
	OS.set_environment("APPDATA", real)
	Launcher.root = real_root
	Essais.effacer(trial_name)
	check(not DirAccess.dir_exists_absolute(trial), "nothing of this test is left")
	print("RESULT: %d repair elsewhere checks, %d failures" % [checks, failures])
	quit(mini(failures, 100))

# --- Outils : rien ne s'écrit, ne s'efface ni ne se renomme hors du dossier d'essai ---

func inside(path: String) -> bool:
	if Essais.dedans(path, trial):
		return true
	push_error("FAIL: « %s » is outside the trial folder" % path)
	OS.kill(OS.get_process_id())
	return false

func put(path: String, words: String) -> void:
	if inside(path):
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(words)
		file.close()

func remove(path: String) -> void:
	if inside(path):
		DirAccess.remove_absolute(path)

# Tout un dossier, sans suivre de lien.
func copy(from: String, to: String) -> void:
	if not inside(to):
		return
	DirAccess.make_dir_recursive_absolute(to)
	for name: String in Folders.names_in(from, true):
		DirAccess.copy_absolute(from.path_join(name), to.path_join(name))
	for name: String in Folders.names_in(from):
		if not Instances._is_link(from.path_join(name)):
			copy(from.path_join(name), to.path_join(name))

# {adresse: empreinte et date} ; un dossier finit par « / », un lien par « @ ».
func seen(place: String, at := "") -> Dictionary:
	var result := {}
	var here := place.path_join(at) if not at.is_empty() else place
	for name: String in Folders.names_in(here, true):
		result[at.path_join(name)] = "%s %d" % [FileAccess.get_md5(here.path_join(name)), FileAccess.get_modified_time(here.path_join(name))]
	for name: String in Folders.names_in(here):
		if Instances._is_link(here.path_join(name)):
			result[at.path_join(name) + "@"] = ""
		else:
			result[at.path_join(name) + "/"] = str(FileAccess.get_modified_time(here.path_join(name)))
			result.merge(seen(place, at.path_join(name)))
	return result

# Ce que contient chaque monde : {nom: {fichier: empreinte, "graine", "dans": son dossier}}. Sa fiche est complétée par le jeu : seule sa graine compte.
func worlds(folder: String) -> Dictionary:
	var result := {}
	for world: Dictionary in Versions.worlds_in(folder):
		var files := {"graine": Folders.read(world.path.path_join("monde.json")).get("graine")}
		for part: String in ["", "zones", "eau"]:
			for name: String in Folders.names_in(world.path.path_join(part) if not part.is_empty() else world.path, true):
				# Un .tmp repris reste à côté : le jeu l'écrase au prochain enregistrement.
				if not name in ["monde.json", "copie.json"] and not name.ends_with(".tmp"):
					files[part.path_join(name)] = FileAccess.get_md5(world.path.path_join(part).path_join(name) if not part.is_empty() else world.path.path_join(name))
		result[world.name] = files
	return result

# Les copies de sécurité de ces mondes, où qu'elles soient rangées.
func copies(folder: String) -> int:
	var count := 0
	for name: String in seen(folder):
		count += 1 if name.ends_with("/copie.json") else 0
	return count

func _point_at(name: String) -> void:
	Instances._stay_in("")
	Instances.common = trial.path_join(name).path_join(Instances.TAIL)
	Instances.root = Instances.common.get_base_dir().path_join(Instances.FOLDER)
	Instances.chosen = ""
	Launcher.root = Instances.common.path_join("launcher")
	Launcher.home = ""
	Launcher.notes = ""
	OS.set_environment("APPDATA", trial.path_join(name).replace("/", "\\"))
	if inside(Instances.root):
		DirAccess.make_dir_recursive_absolute(Instances.root)
		DirAccess.make_dir_recursive_absolute(Launcher.root)

# Les instances d'ici, brouillons compris.
func there() -> Array:
	return Folders.names_in(Instances.root)

func bring(folder: String, name := "Retrouvé", version := "") -> Dictionary:
	return Elsewhere.bring(folder, name, version)

# Un autre programme qui ne laisse personne lire ce fichier.
func hold(path: String) -> int:
	var sign := trial.path_join("tenu.txt")
	remove(sign)
	var pid := OS.create_process("powershell.exe", ["-NoProfile", "-Command", "$held = [IO.File]::Open('%s', 'Open', 'ReadWrite', 'None'); Set-Content -LiteralPath '%s' 'oui'; Start-Sleep 60" % [path.replace("'", "''"), sign.replace("'", "''")]])
	var start := Time.get_ticks_msec()
	while not FileAccess.file_exists(sign) and Time.get_ticks_msec() - start < 20000:
		OS.delay_msec(20)
	return pid

func grow_old(place: String) -> void:
	if inside(place):
		OS.execute("powershell.exe", ["-NoProfile", "-Command", "$old = (Get-Date).AddHours(-1); Get-ChildItem -LiteralPath '%s' -Recurse -Force | ForEach-Object { $_.LastWriteTime = $old }; (Get-Item -LiteralPath '%s' -Force).LastWriteTime = $old" % [place, place]])

# --- Les données de là-bas, faites par le vrai code du jeu ---

func _build() -> void:
	_point_at("là-bas")
	far = Instances.common
	_fill(far.path_join("worlds.json"), "P")
	put(far.path_join("parametres/parametres-generaux.json"), "{\"langue\": \"fr\"}")
	# Ce qui ne doit pas venir : versions du jeu, liens, effets, cache, journaux, avertissement.
	for name: String in ["launcher/0.1.2.6/OrbMeka.exe", "cache/graines/1.bin", "logs/a.log", "shader_cache/a/b.cache", Instances.WARNING]:
		put(far.path_join(name), "rien")
	put(far.path_join("launcher/versions-jouees.json"), "[\"0.1.2.5\", \"0.1.2.6\"]")
	far_old = Instances.create("", "Vieille", "0.1.2.6", Instances.FRESH)
	_fill(Instances.index_of(far_old), "V")
	far_tidy = Instances.create("", "Dossiers", now, Instances.FRESH)
	_fill(Instances.index_of(far_tidy), "D")
	Instances._note(far_tidy, {Instances.MINE_KEY: true})
	check(worlds(far).size() == 4 and worlds(far_old).size() == 4 and worlds(far_tidy).size() == 4 and Instances._is_link(Instances._link_of(far_old)), "the other PC: 4 worlds in OrbMeka, 4 in each instance")

func _fill(index: String, letter: String) -> void:
	var catalog: RefCounted = Shelves.open(index)
	var made := {}
	for name: String in ["Un", "Deux", "Trois", "Quatre"]:
		var number := made.size() + letter.unicode_at(0) * 10
		made[name] = catalog.create_world("%s %s" % [letter, name], str(number)).id
		_fill_world(catalog.world_folder(made[name]), number)
	if catalog.get("places") is Dictionary:
		catalog.create_folder("", "En famille")
		catalog.put(made["Deux"], "En famille")
	else:
		var shelves: RefCounted = Shelves.of(catalog)
		shelves.create_folder("default", "En famille")
		shelves.put_in_folder(made["Deux"], "En famille")
		shelves.move_world(made["Trois"], "secure")
		shelves.move_world(made["Quatre"], "versions")
	var at := Copies.find(index, made["Un"])
	check(not Copies.make(at.folder, at.item, "essai").is_empty(), "%s Un has a safety copy" % letter)

func _fill_world(folder: String, number: int) -> void:
	if not inside(folder):
		return
	Store.write_json(folder.path_join("joueur.json"), {"position": [number, 2, 3], "inventaire": []})
	Store.write_json(folder.path_join("objets.json"), {"format": 1, "rochers": [], "etiquettes": [], "rochers_mines": ["r%d" % number]})
	Metadata.write_stats(folder, {"version_creation": "0.1.2.1", "version_ouverture": "0.1.2.6", "derniere_ouverture": "2026-12-20T10:00:%02d" % (number % 60), "ouvertures": number, "temps_de_jeu": number * 10.0})
	Zones.write_zone(folder.path_join("zones/zone_0_0_0.bin"), Zones.zone_data(Vector3i.ZERO, [[1, 2, 3, number]], [[0, 0, 1]]))

# --- D'où viennent-ils ? ---

func _guesses() -> void:
	var before := seen(trial)
	check(Versions.guess(far) == {"source": "0.1.2.6", "sure": true, "target": now}, "an OrbMeka folder: the version that played there last: %s" % [Versions.guess(far)])
	check(Versions.guess(far_old) == {"source": "0.1.2.6", "sure": true, "target": now}, "an instance from elsewhere: its own version, for this program")
	check(Versions.guess(Versions.worlds_in(far)[0].path).source == "0.1.2.6", "a world alone: its statistics")
	_point_at("là-bas")
	check(Versions.guess(far_old).target == "0.1.2.6" and Versions.guess(far_tidy) == {"source": now, "sure": true, "target": now}, "an instance of this PC stays in its version")
	_point_at(here)
	var lost := trial.path_join("w/Sans fiche")
	copy(far_tidy, lost)
	remove(lost.path_join("instance.json"))
	check(Versions.guess(lost) == {"source": Folders.NAMED_SINCE, "sure": false, "target": now}, "no note left: its folders say at least which one: %s" % [Versions.guess(lost)])
	check(Versions.guess(trial.path_join("rien")) == {"source": "", "sure": false, "target": now}, "nothing there: it says it does not know")
	# Un .tmp resté seul compte, mais ne reprend pas sa place.
	put(lost.path_join("instance.json.tmp"), JSON.stringify({"version": "0.1.3.4", "rangement": 1}))
	grow_old(lost)
	before = seen(trial)
	check(Versions.guess(lost).source == Folders.NAMED_SINCE and Versions.allowed(lost, now).ok and Elsewhere.examine(lost).kind == "instance" and seen(trial) == before, "looking changes nothing, not even a date")

# --- Cette version convient-elle ? ---

func _fits() -> void:
	check(Versions.allowed(far, now).ok and Versions.allowed(far, "0.1.2.6").ok and Versions.allowed(far, "0.1.3.3").ok, "the same version or a newer one: yes")
	var no := Versions.allowed(far, "0.1.2.1")
	check(not no.ok and no.worlds.size() == 4 and "0.1.2.1" in no.why, "made there, but played since in a newer one: no (« %s »)" % no.why)
	check(not Versions.allowed(far, "0.0.9").ok and not Versions.allowed(far, "9.0.0").ok and not Versions.allowed(far, "n'importe").ok, "too old, not known yet, not a version: no")
	var folder := trial.path_join("w/Protégée")
	copy(far_tidy, folder)
	Folders.set_property(folder, "En famille", {Folders.GUARD: true})
	no = Versions.allowed(folder, "0.1.3.3")
	check(not no.ok and no.worlds == ["D Deux"] and "Protégé" in no.why, "a protected world would not be seen there: no (« %s »)" % no.why)
	check(Versions.allowed(folder, "0.1.3.5").ok, "a version that knows folders: yes")
	put(Versions.worlds_in(folder)[0].path.path_join("statistiques.json"), "{abîmé")
	check(not Versions.allowed(folder, "0.1.3.5").ok and Versions.judge(Versions.worlds_in(folder), now).ok, "statistics lost: only for this program")
	put(folder.path_join("instance.json"), "{\"version\": \"%s\", \"rangement\": 9}" % now)
	check(not Versions.allowed(folder, now).ok, "arranged by a newer version: no")

# --- L'y mettre ---

func _turns() -> void:
	var before := worlds(far_old)
	var path := Instances.create("", "Essai", "0.1.2.6", Instances.FRESH)
	for name: String in ["worlds.json", "mondes-securises.json", "mondes-versions.json", "mondes-dossiers.json"]:
		DirAccess.copy_absolute(far_old.path_join(name), path.path_join(name))
	for name: String in ["mondes", "mondes-securises", "mondes-versions"]:
		copy(far_old.path_join(name), path.path_join(name))
	# Un fichier tenu : les mondes ne peuvent pas tous bouger.
	var all := worlds(path)
	var before_files := seen(path)
	var file := FileAccess.open(Versions.worlds_in(path)[-1].path.path_join("joueur.json"), FileAccess.READ)
	check(Versions.turn(path, now).is_empty() and not Versions.last_error.is_empty(), "a world that cannot move: refused (« %s »)" % Versions.last_error)
	file.close()
	check(Instances.version_of(path) == "0.1.2.6" and worlds(path) == all and seen(path) == before_files, "everything is as before")
	check(Versions.turn(path, "0.1.2.1").is_empty() and "0.1.2.1" in Versions.last_error and Instances.version_of(path) == "0.1.2.6", "an older one that would harm its worlds: refused")
	check(Versions.turn(path, now) == path and Instances.version_of(path) == now and worlds(path) == before and Instances.worlds_settled(path, now), "to this version: every world is the same, in real folders %s" % Versions.last_error)
	check(DirAccess.dir_exists_absolute(path.path_join("mondes/En famille")) and copies(path) >= 4, "each world was copied before")
	check(Versions.turn(path, "0.1.3.3").is_empty() and "V Trois" in Versions.last_error, "back to one with lists: a secured world would not be seen there, refused (« %s »)" % Versions.last_error)
	check(Versions.turn(path, "0.1.3.5") == path and worlds(path) == before and DirAccess.dir_exists_absolute(path.path_join("mondes-copies")), "back to one with real folders: yes %s" % Versions.last_error)
	check(Versions.turn("", now).is_empty() and not Versions.last_error.is_empty(), "never the OrbMeka folder")

# --- Ce qui est refusé ---

func _refusals() -> void:
	var link := trial.path_join("w/lien")
	DirAccess.make_dir_recursive_absolute(link.get_base_dir())
	Instances._link(link, far)
	var deep := trial.path_join("w/profond/OrbMeka/mondes")
	while Folders.wide(deep) <= Folders.DEEPEST:
		deep = deep.path_join("Un dossier")
	var too_long := DirAccess.make_dir_recursive_absolute(deep) == OK
	put(trial.path_join("w/profond/OrbMeka/worlds.json"), "{\"version\": 1, \"worlds\": []}")
	put(trial.path_join("w/photos/chat.png"), "miaou")
	var before := seen(trial)
	var cases := {"": Elsewhere.NOT_THERE, "C:/": Elsewhere.WHOLE_DISK, "C:": Elsewhere.WHOLE_DISK, "//pc/partage": Elsewhere.WHOLE_DISK, "res://scripts": Elsewhere.NOT_THERE, "mondes": Elsewhere.NOT_THERE,
		trial.path_join("rien"): Elsewhere.NOT_THERE, link: Elsewhere.LINKED, trial.path_join("w/photos"): Elsewhere.NOTHING, far.path_join("mondes"): Elsewhere.ABOVE}
	for folder: String in cases:
		var found := Elsewhere.examine(folder)
		check(found.kind.is_empty() and found.why == cases[folder] and bring(folder).made.is_empty() and Elsewhere.last_error == cases[folder], "« %s »: refused, « %s »" % [folder.trim_prefix(trial), found.why])
	if too_long:
		var found := Elsewhere.examine(trial.path_join("w/profond/OrbMeka"))
		check(found.kind.is_empty() and "trop longue" in found.why, "too deep inside: refused, « %s »" % found.why)
	check(bring(far, "a/b").made.is_empty() and bring(far, "").made.is_empty(), "a name Windows refuses: said (« %s »)" % Elsewhere.last_error)
	check(bring(far, "Retrouvé", "0.1.2.1").made.is_empty() and "0.1.2.1" in Elsewhere.last_error, "an older version that would harm a world: refused (« %s »)" % Elsewhere.last_error)
	check(seen(trial) == before and there().is_empty(), "nothing was written anywhere")
	remove(link)

# --- Chaque genre de dossier ---

func _data() -> void:
	var before := seen(trial.path_join("là-bas"))
	var found := Elsewhere.examine(far.replace("/", "\\") + "\\")
	check(found.kind == "data" and found.worlds == 4 and found.source == "0.1.2.6" and found.size > 0 and found.why.is_empty(), "an OrbMeka folder: %s" % [found])
	var told := []
	var result := Elsewhere.bring(far, "Retrouvé", "", func(part: float, _words: String) -> void: told.append(part))
	check(result.made == [Instances.root.path_join("Retrouvé")] and result.worlds == 4 and there() == ["Retrouvé"], "one new instance, and no draft left %s" % Elsewhere.last_error)
	if result.made.is_empty():
		return
	var path: String = result.made[0]
	check(result.left.size() == 1 and "liens" not in result.left[0] or result.left.is_empty(), "what is left: %s" % [result.left])
	check(worlds(path) == worlds(far) and Instances.version_of(path) == now and Instances.worlds_settled(path, now), "the same 4 worlds, in real folders")
	check(FileAccess.file_exists(path.path_join("mondes/En famille/P Deux/monde.json")) and copies(path) >= 4, "sub-folders and safety copies too")
	check(FileAccess.get_file_as_string(path.path_join("parametres/generaux/parametres-generaux.json")) == "{\"langue\": \"fr\"}", "its settings, where this version looks for them")
	var files := seen(path).keys()
	check(not files.any(func(name: String) -> bool: return name.contains("OrbMeka.exe") or name.begins_with("cache") or name.begins_with("logs") or name.begins_with("shader_cache") or name.contains("liens") or name == Instances.WARNING), "no game versions, links, cache nor logs")
	check(seen(trial.path_join("là-bas")) == before, "the chosen folder did not change, not even a date")
	check(told[0] == 0.0 and told[-1] == 1.0 and range(1, told.size()).all(func(at: int) -> bool: return told[at] >= told[at - 1]), "the progress only goes up")
	# Le vrai jeu les ouvre ; Réparer n'y trouve plus rien.
	var catalog: RefCounted = Shelves.open(Instances.index_of(path))
	check(catalog.worlds.size() == 4 and catalog.load_error.is_empty(), "the game reads them")
	check(Repair.look().filter(func(each: Dictionary) -> bool: return each.path == path).is_empty(), "nothing left to repair there")
	result = bring(far)
	check(result.made == [Instances.root.path_join("Retrouvé (2)")] and worlds(result.made[0]) == worlds(far), "once more: beside, never over it")
	# Le lien vers le brouillon n'est plus là.
	var links := Instances.common.path_join("launcher/liens")
	check(Folders.names_in(links).size() == 2, "only the links of the new instances: %d" % Folders.names_in(links).size())

func _several() -> void:
	var bureau := far.get_base_dir().path_join(Instances.BUREAU)
	# OrbMeka Bureau y est aussi (0.1.3.9) : lui-même, et ses journaux.
	for place: String in [Desk.PLACE, Desk.ENGINE]:
		put(far.get_base_dir().path_join(place).path_join("essai.txt"), "bureau")
	var before := seen(trial.path_join("là-bas"))
	var found := Elsewhere.examine(bureau)
	check(Elsewhere._examine(bureau, "").others.is_empty(), "OrbMeka Bureau in it is known")
	check(found.kind == "bureau" and found.worlds == 8 and found.parts.map(func(part: Dictionary) -> String: return part.name) == ["Dossiers", "Vieille"], "a bureau: %s" % [found.parts])
	var result := bring(bureau, "Ancien PC")
	check(result.made == [Instances.root.path_join("Ancien PC - Dossiers"), Instances.root.path_join("Ancien PC - Vieille")] and result.worlds == 8 and result.left.is_empty(), "one new instance for each: %s %s %s" % [result.made, Elsewhere.last_error, result.left])
	if result.made.size() != 2:
		return
	check(worlds(result.made[0]) == worlds(far_tidy) and worlds(result.made[1]) == worlds(far_old), "never mixed")
	check(result.made.all(func(path: String) -> bool: return not Folders.read(path.path_join("instance.json")).has(Instances.MINE_KEY) and Instances.version_of(path) == now), "never a second « Mon jeu »")
	var dates: Array = (result.made + [far_tidy, far_old]).map(func(path: String) -> String: return str(Folders.read(path.path_join("instance.json")).get("creation", "")))
	check(dates[0].length() == 19 and dates[0] != dates[1] and not dates[0] in dates.slice(2) and not dates[1] in dates.slice(2), "each has its own date, that is how an instance is known: %s" % [dates])
	# Copiés à la main côte à côte, avec un dossier qui n'a rien à voir.
	var hand := trial.path_join("w/main")
	copy(far, hand.path_join("OrbMeka"))
	copy(far_old, hand.path_join("OrbMeka-bureau/instances/Vieille"))
	put(hand.path_join("Photos/a.png"), "a")
	found = Elsewhere.examine(hand)
	check(found.kind == "bureau" and found.parts.size() == 2 and found.worlds == 8, "OrbMeka and its bureau copied side by side: both %s" % [found.parts])
	# Une seule instance, avec son ancien nom.
	copy(far_old, trial.path_join("w/Course - 0.1.2.6"))
	found = Elsewhere.examine(trial.path_join("w/Course - 0.1.2.6"))
	check(found.kind == "instance" and found.parts[0].name == "Course" and found.source == "0.1.2.6", "an instance alone")
	check(seen(trial.path_join("là-bas")) == before, "the chosen folder did not change")

# Le dossier « instances » choisi lui-même : le joueur y range ses instances dans des dossiers à lui.
func _own_folders() -> void:
	for name: String in Elsewhere.HOMES:
		var folder := trial.path_join("w/seul").path_join(name)
		copy(far_old, folder.path_join("Vieille"))
		copy(far_tidy, folder.path_join("Copains/Dossiers"))
		copy(far, folder.path_join("OrbMeka"))
		copy(far.path_join("mondes/P Un"), folder.path_join("Copains/Seul"))
		copy(far.path_join("mondes/P Un"), folder.path_join("Autres/Perdu"))
		var before := seen(folder)
		var found := Elsewhere.examine(folder)
		check(found.kind == "bureau" and found.worlds == 12 and found.parts.size() == 3, "« %s » alone: the instances in its folders too: %s" % [name, found.parts])
		var result := bring(folder, "S%d" % name.length())
		check(result.made.size() == 3 and [far, far_old, far_tidy].all(func(from: String) -> bool: return result.made.any(func(path: String) -> bool: return worlds(path) == worlds(from))), "all of them come: %s %s" % [result.made.size(), Elsewhere.last_error])
		check(result.left == [Elsewhere.ALONE % "Autres › Perdu", Elsewhere.ALONE % "Copains › Seul"], "a world alone is said, once: %s" % [result.left])
		check(seen(folder) == before, "« %s » did not change" % name)
	# Un autre nom : elle n'est pas prise, mais c'est dit.
	var other := trial.path_join("w/mes jeux")
	copy(far_old, other.path_join("Vieille"))
	copy(far_tidy, other.path_join("Copains/Dossiers"))
	put(other.path_join("Photos/a.png"), "a")
	var made := bring(other, "Autre")
	check(made.made.size() == 1 and made.left == [Elsewhere.NESTED % "Copains › Dossiers"], "an instance further down, in any folder: said %s" % [made.left])
	copy(far_tidy, other.path_join("instances/Dossiers"))
	made = bring(other, "Encore")
	check(made.made.size() == 1 and made.left == [Elsewhere.NESTED % "Copains › Dossiers", Elsewhere.NESTED % "Vieille"], "and beside a folder « instances » %s" % [made.left])

# Un seul monde vu par une version plus récente, dans une instance d'ici : elle garde sa version, rien ne change pour lui. Il n'empêche pas les autres de revenir.
func _one_newer() -> void:
	var folder := trial.path_join("w/plus récent/OrbMeka-bureau/instances")
	copy(far_tidy, folder.path_join("Dossiers"))
	copy(far_old, folder.path_join("Vieille"))
	var stats := folder.path_join("Dossiers/mondes/D Un/statistiques.json")
	put(stats, JSON.stringify(Folders.read(stats).merged({"version_monde": "0.1.9"}, true)))
	put(folder.path_join("Dossiers/mondes/D Un/joueur.json"), "{\"position\": [1, 2, 3], \"monture\": \"dragon\"}")
	var expected := worlds(folder.path_join("Dossiers"))
	var before := seen(folder)
	var result := bring(folder.get_base_dir(), "Tout")
	check(result.made.size() == 2 and result.made.any(func(path: String) -> bool: return worlds(path) == expected) and seen(folder) == before, "one world seen by a later version: all come back, this one as it was %s" % Elsewhere.last_error)
	# Dans une instance plus ancienne, qui changerait de version avec lui : refusé.
	stats = folder.path_join("Vieille").path_join(Versions.worlds_in(folder.path_join("Vieille"))[0].path.trim_prefix(folder.path_join("Vieille") + "/")).path_join("statistiques.json")
	put(stats, JSON.stringify(Folders.read(stats).merged({"version_monde": "0.1.9"}, true)))
	result = bring(folder.get_base_dir(), "Encore")
	check(result.made.is_empty() and "plus récente" in Elsewhere.last_error, "in an instance that would change version: refused « %s »" % Elsewhere.last_error)

# Un raccourci reconnaît son instance à sa date ; une copie a la sienne.
func _links() -> void:
	var folder := trial.path_join("w/raccourcis/instances")
	copy(far_old, folder.path_join("Vieille"))
	copy(far_tidy, folder.path_join("Dossiers"))
	put(folder.path_join("Dossiers").path_join(Shortcuts.FOLDER).path_join("Lac" + Shortcuts.ENDING), JSON.stringify({"format": 1, "monde": "x", "instance": "2026-12-01T10:00:00", "nom": "Lac"}))
	var result := bring(folder, "R")
	check(result.made.size() == 2 and result.left == ["R - Dossiers : " + Elsewhere.LINKS_STAY], "its shortcuts do not follow: said, once %s %s" % [result.left, Elsewhere.last_error])
	check(result.made.any(func(path: String) -> bool: return Shortcuts.list(path).size() == 1), "but they are still there")
	result = Elsewhere.bring_apart(folder)
	check(result.made.size() == 1 and result.left.is_empty(), "apart, it keeps its date: nothing to say %s" % [result.left])

# Plusieurs joueurs ici : une copie qui n'est à personne, ou à quelqu'un d'inconnu, est à celui qui la répare ; celle d'un autre lui reste.
func _players() -> void:
	var folder := trial.path_join("w/joueurs")
	var mine := Instances.create("", "À moi", now, Instances.FRESH)
	copy(far_tidy, folder.path_join("Sans joueur"))
	var result := bring(folder.path_join("Sans joueur"), "Seul ici")
	check(result.made.size() == 1 and not Folders.read(result.made[0].path_join("instance.json")).has(Instances.Players.KEY), "nobody else here: nothing is noted")
	var lea := Instances.add_player("Léa")
	var first: String = Instances.Players.first()
	copy(mine, folder.path_join("Au premier"))
	copy(far_tidy, folder.path_join("Inconnu"))
	var note := folder.path_join("Inconnu/instance.json")
	put(note, JSON.stringify(Folders.read(note).merged({Instances.Players.KEY: "0000beef"})))
	check(Instances.choose_player(lea), "Léa plays: %s" % Instances.last_error)
	for each: Array in [["Sans joueur", lea], ["Inconnu", lea], ["Au premier", first]]:
		result = bring(folder.path_join(each[0]), "De " + each[0])
		check(result.made.size() == 1 and Folders.read(result.made[0].path_join("instance.json")).get(Instances.Players.KEY) == each[1] and Instances.shown(result.made[0]) == (each[1] == lea), "« %s »: whose it is %s" % [each[0], Elsewhere.last_error])
	result = bring(far.path_join("mondes/P Un"), "Un monde de Léa")
	check(result.made.size() == 1 and Folders.read(result.made[0].path_join("instance.json")).get(Instances.Players.KEY) == lea, "a world alone too")
	# Par le raccourci « Réparer », sans le code de Léa : personne en particulier ne répare, elle est au premier joueur.
	check(Instances.Players.set_code(lea, "1234"), "Léa takes a code")
	Instances.Players.entered = ""
	result = bring(folder.path_join("Sans joueur"), "Réparée sans code")
	check(Instances.Players.locked() and result.made.size() == 1 and Folders.read(result.made[0].path_join("instance.json")).get(Instances.Players.KEY) == first and not Instances.shown(result.made[0]), "her code not given: to the first player %s" % Elsewhere.last_error)
	Instances.Players.entered = lea
	# Choisir un joueur ouvre son instance : la fermer, sinon elle reste tenue.
	Instances._stay_in("")

# Une vraie sauvegarde complète, avec un monde mis à part pour son adresse trop longue.
func _backup() -> void:
	_point_at("là-bas")
	var long := Instances.create("", "Course de printemps en famille", now, Instances.FRESH)
	var castle := "Le grand château de la montagne"
	copy(Versions.worlds_in(far_tidy)[0].path, long.path_join("mondes").path_join(castle))
	var base := Folders.read(long.path_join("mondes").path_join(castle).path_join("monde.json"))
	base.merge({"nom": castle, "dossier": castle}, true)
	put(long.path_join("mondes").path_join(castle).path_join("monde.json"), JSON.stringify(base))
	copy(Versions.worlds_in(far_tidy)[1].path, long.path_join("copie-des-mondes").path_join(castle).path_join("2026-12-26 14h05 - version 0.1.3.6"))
	var saved := Backup.make()
	var aside: Dictionary = Folders.read(saved.path_join(Backup.NOTE)).get("adresses_longues", {})
	var expected := [worlds(far), worlds(far_tidy), worlds(far_old), worlds(long)]
	copy(Versions.worlds_in(far_tidy)[2].path, saved.path_join(Backup.FOUND_PART).path_join("2026-12-25/mondes/Égaré"))
	var moved := trial.path_join("w/clé/Sauvegarde")
	copy(saved, moved)
	_point_at(here)
	check(not saved.is_empty() and not aside.is_empty(), "a complete backup, with long addresses aside: %s %s" % [aside, Backup.last_error])
	var before := seen(moved)
	var found := Elsewhere.examine(moved)
	check(found.kind == "backup" and found.worlds == 13 and found.parts.size() == 4, "looked at: %s %s" % [found.parts, found.why])
	var result := bring(moved, "S")
	check(result.made.size() == 4 and result.left == [Elsewhere.ASIDE % Backup.FOUND_PART], "four instances: %s %s %s" % [result.made.map(func(path: String) -> String: return path.get_file()), result.left, Elsewhere.last_error])
	for each: Dictionary in expected:
		check(result.made.any(func(path: String) -> bool: return worlds(path) == each), "%s: back, whole" % [each.keys()])
	check(seen(moved) == before, "the backup did not change")
	# Faite par la 0.1.3.8 sur un PC qui a OrbMeka Bureau : elle ne le connaît pas, et l'a pris avec le reste.
	for file: String in ["programme/OrbMeka-Bureau.exe", "programme/versions/0.2/OrbMeka-Bureau.exe", "moteur/logs/godot.log"]:
		put(moved.path_join("bureau").path_join(file), "bureau")
	found = Elsewhere.examine(moved)
	check(found.kind == "backup" and found.worlds == 13 and found.parts.size() == 4, "a backup of 0.1.3.8, with OrbMeka Bureau in it: the same: %s %s" % [found.parts, found.why])
	result = bring(moved, "S8")
	check(result.made.size() == 4 and result.left == [Elsewhere.ASIDE % Backup.FOUND_PART] and expected.all(func(each: Dictionary) -> bool: return result.made.any(func(path: String) -> bool: return worlds(path) == each)), "and it comes back whole: %s %s" % [result.left, Elsewhere.last_error])
	_point_at("là-bas")
	for path: String in [long, saved]:
		if inside(path):
			_erase(path)
	Instances._sweep()

func _erase(path: String) -> void:
	for name: String in Folders.names_in(path):
		if Instances._is_link(path.path_join(name)):
			remove(path.path_join(name))
		else:
			_erase(path.path_join(name))
	for name: String in Folders.names_in(path, true):
		remove(path.path_join(name))
	remove(path)

func _one_world() -> void:
	var from := far.path_join("mondes/P Un")
	var expected: Dictionary = worlds(far)["P Un"]
	var found := Elsewhere.examine(from)
	check(found.kind == "world" and found.worlds == 1 and found.source == "0.1.2.6", "a world alone: %s" % [found])
	var result := bring(from, "Un monde")
	check(result.made.size() == 1 and result.worlds == 1 and result.left.is_empty(), "an instance with this world %s %s" % [Elsewhere.last_error, result.left])
	check(result.made.size() == 1 and worlds(result.made[0]) == {"P Un": expected} and copies(result.made[0]) >= 1 and Folders.names_in(result.made[0].path_join("copie-des-mondes")).size() == 1, "the same, with its safety copy")
	# Une copie de sécurité choisie comme monde : il reprend son nom.
	var root := from.path_join("copies")
	var copy_of := root.path_join(Folders.names_in(root)[0])
	result = bring(copy_of, "Une copie")
	check(result.made.size() == 1 and worlds(result.made[0]) == {"P Un": expected} and Folders.names_in(result.made[0].path_join("mondes")) == ["P Un"], "a safety copy alone: the world, under its name %s %s" % [Elsewhere.last_error, result.left])

# --- Des fichiers abîmés ---

func _broken() -> void:
	var folder := trial.path_join("w/abîmé/OrbMeka")
	copy(far, folder)
	var places := {}
	for world: Dictionary in Versions.worlds_in(folder):
		places[world.name] = world.path
	put(folder.path_join("mondes-securises.json"), "{\"version\": 1, \"wor")
	put(places["P Un"].path_join("monde.json"), "")
	put(places["P Deux"].path_join("zones/zone_0_0_0.bin"), "abîmé, sans copie")
	DirAccess.rename_absolute(places["P Quatre"].path_join("joueur.json"), places["P Quatre"].path_join("joueur.json.tmp"))
	grow_old(folder)
	var before := seen(folder)
	var result := bring(folder)
	check(result.made.size() == 1 and seen(folder) == before, "damaged files: brought, the folder is untouched %s" % Elsewhere.last_error)
	if result.made.is_empty():
		return
	var there_now := worlds(result.made[0])
	var expected := worlds(far)
	check(there_now.size() == 4 and there_now.get("P Un") == expected["P Un"] and there_now.get("P Trois") == expected["P Trois"] and there_now.get("P Quatre") == expected["P Quatre"], "what could be found is back")
	var intact := "zones/zone_0_0_0.bin"
	var arrived: Array = Versions.worlds_in(result.made[0]).filter(func(world: Dictionary) -> bool: return world.name == "P Trois")
	check(FileAccess.get_modified_time(arrived[0].path.path_join(intact)) == FileAccess.get_modified_time(places["P Trois"].path_join(intact)), "a file keeps its date: the newest one is known by it")
	check(result.fixed.size() >= 2 and result.left.size() >= 1 and result.left.any(func(line: String) -> bool: return "P Deux" in line), "what could not is said: %s" % [result.left])
	print("  réparé : ", result.fixed.map(func(each: Dictionary) -> String: return each.words))

# La source n'est qu'une information : chaque trace dit autre chose, et le résultat est le même.
func _wrong_sources() -> void:
	var expected := worlds(far)
	var lies := {
		"played": func(folder: String) -> void: put(folder.path_join("launcher/versions-jouees.json"), "[\"0.0.1\"]"),
		"played broken": func(folder: String) -> void: put(folder.path_join("launcher/versions-jouees.json"), "[\"0."),
		"shape": func(folder: String) -> void: put(folder.path_join("copie-des-mondes/Rien/copies.json"), "{}"),
		"settings": func(folder: String) -> void: put(folder.path_join("parametres/video/affichage-et-qualite.json"), "{}"),
	}
	for name: String in lies:
		var folder := trial.path_join("w/faux/%s" % name)
		copy(far, folder)
		lies[name].call(folder)
		var said := Versions.guess(folder)
		var result := bring(folder, "Faux")
		check(result.made.size() == 1 and worlds(result.made[0]) == expected, "a false trace (%s, « %s »): the same worlds %s" % [name, said.source, Elsewhere.last_error])
	# La fiche elle-même ment : des listes qui se disent en vrais dossiers, et l'inverse.
	for pair: Array in [[far_old, now], [far_old, "0.0.5"], [far_old, "0.1.3.4"], [far_tidy, "0.1.2.6"], [far_tidy, "0.1.3.3"], [far_tidy, "0.1.3.4"], [far_tidy, ""]]:
		var folder := trial.path_join("w/faux/%s %s" % [pair[0].get_file(), pair[1] if not pair[1].is_empty() else "coupée"])
		copy(pair[0], folder)
		put(folder.path_join("instance.json"), JSON.stringify({"version": pair[1], "rangement": 1}) if not pair[1].is_empty() else "{")
		var said := Versions.guess(folder)
		var result := bring(folder, "Faux")
		check(result.made.size() == 1 and worlds(result.made[0]) == worlds(pair[0]) and Instances.version_of(result.made[0]) == now, "« %s » that says « %s » (guessed « %s »): the same worlds %s %s" % [pair[0].get_file(), pair[1], said.source, Elsewhere.last_error, result.left])

# --- Arrêté, tué, disque plein, fichier tenu ---

const STEPS := ["draft", "piece", "read", "file", "copied", "repaired", "turned"]

func _stopped() -> void:
	var before := seen(trial.path_join("là-bas"))
	for step: String in STEPS:
		Elsewhere.stopping = false
		Backup.at_step = func(name: String, _path: String) -> bool:
			if name == step:
				Elsewhere.stopping = true
			return false
		var result := bring(far)
		check(result.made.is_empty() and Elsewhere.last_error == Elsewhere.STOPPED and there().is_empty() and Folders.names_in(Instances.common.path_join("launcher/liens")).is_empty(), "stopped at « %s »: nothing is left (« %s »)" % [step, Elsewhere.last_error])
	Backup.at_step = Callable()
	check(bring(far).made.is_empty() and Elsewhere.examine(far).why == Elsewhere.STOPPED, "still stopped: nothing starts")
	Elsewhere.stopping = false
	check(bring(far).made.size() == 1 and seen(trial.path_join("là-bas")) == before, "then it works")

func _killed() -> void:
	var bureau := far.get_base_dir().path_join(Instances.BUREAU)
	var before := seen(trial.path_join("là-bas"))
	# « piece » : au milieu d'un fichier, toujours un arrêt (backup.gd : _copy).
	for step: String in STEPS.filter(func(each: String) -> bool: return each != "piece") + ["named"]:
		Backup.at_step = func(name: String, _path: String) -> bool: return name == step
		var result := bring(bureau, "Tué")
		var visible := there().filter(func(name: String) -> bool: return not name.begins_with("."))
		check(there().any(func(name: String) -> bool: return name.begins_with(Backup.DRAFT)), "killed at « %s »: its draft stays there" % step)
		if step == "named":
			check(visible == ["Tué - Dossiers"] and worlds(Instances.root.path_join(visible[0])) == worlds(far_tidy), "the one already shown is whole")
		else:
			check(result.made.is_empty() and visible.is_empty() and Instances.scan().is_empty(), "and no instance half made")
		Repair._forget()
		check(not Repair.look().any(func(each: Dictionary) -> bool: return Backup.DRAFT in each.path), "« Réparer » does not take the draft for a lost instance")
		Backup.at_step = Callable()
		# Récent, il reste : un autre programme y est peut-être.
		Elsewhere.clean_drafts()
		check(there().size() > visible.size(), "a recent draft stays")
		for name: String in there():
			if name.begins_with("."):
				grow_old(Instances.root.path_join(name))
		Elsewhere.clean_drafts()
		check(there() == visible, "an old one goes")
	check(seen(trial.path_join("là-bas")) == before, "the chosen folder did not change")
	# Les brouillons ne vont pas non plus dans une sauvegarde complète.
	put(Instances.root.path_join(Backup.DRAFT + "1/Un/mondes/Lac/monde.json"), "{}")
	var saved := Backup.make()
	check(not saved.is_empty() and not seen(saved).keys().any(func(name: String) -> bool: return Backup.DRAFT in name), "never in a complete backup")

func _room() -> void:
	Backup.free_space = func() -> int: return 1000
	check(bring(far).made.is_empty() and "Il manque" in Elsewhere.last_error and there().is_empty(), "not enough room: said, nothing is written (« %s »)" % Elsewhere.last_error)
	Backup.free_space = Callable()

func _held() -> void:
	var folder := trial.path_join("w/tenu/OrbMeka")
	copy(far, folder)
	var places := {}
	for world: Dictionary in Versions.worlds_in(folder):
		places[world.name] = world.path
	# Un lien vers un autre monde : ni suivi, ni touché.
	var other := trial.path_join("w/ailleurs/Autre")
	copy(places["P Un"], other)
	Instances._link(folder.path_join("mondes/Lien"), other)
	var before := seen(other)
	var pid := hold(places["P Deux"].path_join("objets.json"))
	var result := bring(folder)
	OS.kill(pid)
	OS.delay_msec(300)
	check(result.made.size() == 1 and result.worlds == 4 and result.left.any(func(line: String) -> bool: return "P Deux › objets.json" in line and "ne se lit pas" in line), "a file that cannot be read: the rest comes, and it is said: %s %s" % [result.left, Elsewhere.last_error])
	check(result.worlds == 4 and seen(other) == before and result.left.any(func(line: String) -> bool: return "mondes › Lien" in line and "raccourci" in line), "a link is said, never followed")
	remove(folder.path_join("mondes/Lien"))
	# Ouvert dans une autre fenêtre de ce PC.
	_point_at("là-bas")
	put(far_old.path_join("launcher/%s-4242.txt" % Folders.OPEN_FILE), "")
	Repair.running = func() -> Dictionary: return {4242: "orbmeka.exe"}
	check(bring(far_old).made.is_empty() and Elsewhere.last_error == Elsewhere.OPEN, "an instance of this PC open in another window: refused")
	Repair.running = func() -> Dictionary: return {}
	remove(far_old.path_join("launcher/%s-4242.txt" % Folders.OPEN_FILE))

# Vers une version plus ancienne qui sait les lire.
func _older() -> void:
	for version: String in ["0.1.2.6", "0.1.3.3", "0.1.3.5"]:
		for from: String in [far, far_old, Versions.worlds_in(far)[0].path]:
			var result := bring(from, "Vers", version)
			var expected := worlds(from)
			check(result.made.size() == 1 and Instances.version_of(result.made[0]) == version and worlds(result.made[0]) == expected and Instances.worlds_settled(result.made[0], version), "« %s » for the %s: %s %s" % [from.get_file(), version, Elsewhere.last_error, result.left])
	check(bring(far_tidy, "Vers", "0.1.3.3").made.size() == 1, "real folders to lists: %s" % Elsewhere.last_error)
