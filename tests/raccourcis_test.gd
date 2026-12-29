extends SceneTree
# OrbMeka Bureau 0.3 (#451) : les raccourcis de mondes (scripts/launcher/world_shortcuts.gd) : lire, écrire, retrouver le vrai monde (renommé, rangé, son instance
# déplacée, dans la Poubelle, en double, introuvable), dire qui y mène, supprimer. Le plus important : quoi qu'il arrive, aucun fichier d'un vrai monde ne change, et
# aucun monde n'apparaît. Cas dangereux : écriture coupée, fichier tenu, fiche abîmée, .tmp d'un autre programme, lien de Windows, version plus récente.
# Tout dans un dossier d'essai ; aucun programme n'est lancé. Windows seulement, comme les instances.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Shortcuts = preload("res://scripts/launcher/world_shortcuts.gd")
const Bin = preload("res://scripts/launcher/trash_bin.gd")
const Backup = preload("res://scripts/launcher/backup.gd")
const Repair = preload("res://scripts/launcher/repair.gd")
const Tree_ = preload("res://scripts/world/world_tree.gd")
const Essais = preload("res://tools/essais.gd")
var checks := 0
var failures := 0
var trial := ""
var trial_name := "ra%d" % OS.get_process_id()
var usual_root := Launcher.root
var now := Launcher.current_version()
# Là où est le vrai monde, et là où l'on fait des raccourcis.
var there := ""
var home := ""
var turn := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func inside(path: String) -> bool:
	if Essais.dedans(path, trial):
		return true
	push_error("ARRET : pas dans le dossier d'essai : " + path)
	quit(3)
	return false

func put(path: String, words: String) -> void:
	if not inside(path):
		return
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(words)
	file.close()

func move(from: String, to: String) -> void:
	if inside(from) and inside(to):
		DirAccess.make_dir_recursive_absolute(to.get_base_dir())
		check(DirAccess.rename_absolute(from, to) == OK, "(moved in the explorer: %s)" % to.get_file())

func copy(from: String, to: String) -> void:
	if not inside(to):
		return
	DirAccess.make_dir_recursive_absolute(to)
	for name: String in Folders.names_in(from, true):
		DirAccess.copy_absolute(from.path_join(name), to.path_join(name))
	for name: String in Folders.names_in(from):
		copy(from.path_join(name), to.path_join(name))

func edit(path: String, change: Callable) -> void:
	var note := Folders.read(path)
	change.call(note)
	put(path, JSON.stringify(note))

# {fichier: empreinte}, sans passer par un lien.
func photo(place: String, below := "") -> Dictionary:
	var result := {}
	var dir := DirAccess.open(place.path_join(below))
	if dir != null:
		dir.include_hidden = true
		for name in dir.get_files():
			result[below.path_join(name)] = FileAccess.get_md5(place.path_join(below).path_join(name))
		for name in dir.get_directories():
			if not dir.is_link(name):
				result.merge(photo(place, below.path_join(name)))
	return result

func base(name: String) -> Dictionary:
	return {"id": str(name.hash()), "nom": name, "graine": 42}

# Un monde déjà joué : « Souvenirs/Plage ».
func world(path: String, place: String) -> String:
	var folder := path.path_join(Folders.WORLDS).path_join(place)
	put(folder.path_join(Folders.BASE), JSON.stringify(base(place.get_file())))
	put(folder.path_join("joueur.json"), JSON.stringify({"position": [turn, 2, 3]}))
	put(folder.path_join("zones/zone_0_0_0.bin"), "terrain de %s %d" % [place, turn])
	return str(place.get_file().hash())

func forget() -> void:
	Instances._stay_in("")
	Instances.let_go()
	Instances.common = ""
	Instances.root = ""
	Instances.chosen = ""
	Instances.last_error = ""
	Instances._stuck = {}
	Instances.Players.entered = ""
	Launcher.root = usual_root
	Launcher.home = ""
	Launcher.notes = ""
	Folders.during = ""
	Folders.still = false
	Repair.running = Callable()
	Shortcuts.last_error = ""

# Deux instances sur un PC neuf : « Aventure », avec deux mondes, et « Famille », avec le sien.
func fresh() -> void:
	forget()
	# Aucun programme ouvert, pour « Réparer » : un vrai OrbMeka.exe (d'un autre essai, ou du joueur) qui s'ouvre ou se ferme entre deux de ses regards faisait un faux
	# échec. Rendu dans forget : gardée jusqu'à la fermeture, cette fonction fait tomber Godot.
	Repair.running = func() -> Dictionary: return {}
	turn += 1
	var place := trial.path_join(str(turn))
	Instances.common = place.path_join("Godot/app_userdata/OrbMeka")
	Instances.root = Instances.common.get_base_dir().path_join(Instances.FOLDER)
	Launcher.root = Instances.common.path_join("launcher")
	DirAccess.make_dir_recursive_absolute(Launcher.root)
	there = made("Aventure")
	home = made("Famille")
	world(there, "Souvenirs/Plage")
	world(there, "Forêt")
	world(home, "Maison")

# Deux instances faites à la même seconde auraient la même date de création : ici, chacune la sienne.
func made(name: String, version := now) -> String:
	var path := Instances.create("", name, version, Instances.FRESH)
	check(not path.is_empty(), "(instance made: %s) %s" % [name, Instances.last_error])
	edit(path.path_join(Instances.NOTE), func(note: Dictionary) -> void: note.creation = "2026-12-%02dT10:00:%02d" % [turn, Instances._all().size()])
	return path

func id_of(name: String) -> String:
	return str(name.hash())

func shortcut(name := "Plage", place := "") -> Dictionary:
	var file := Shortcuts.make(home, there, id_of(name), place)
	check(not file.is_empty(), "(shortcut made: %s) %s" % [name, Shortcuts.last_error])
	return at(file)

func at(file: String) -> Dictionary:
	for each: Dictionary in Shortcuts.list(home):
		if each.file == file:
			return each
	return {}

func state(file: String) -> String:
	return Shortcuts.find(at(file)).state

# Ouvert sans partage, comme certains antivirus ; le moteur ne sait pas le faire. Le numéro du programme (lancé ici, arrêté ici), ou -1.
# Il recommence tant qu'il ne l'a pas : la boucle d'ici ouvre aussi le fichier pour regarder, et au même instant Windows le lui refusait (1 passage sur 20).
func hold_alone(file: String) -> int:
	if not inside(file):
		return -1
	var pid := OS.create_process("powershell", ["-NoProfile", "-NonInteractive", "-Command", "while (-not $f) { try { $f = [IO.File]::Open('%s', 'Open', 'Read', 'None') } catch { Start-Sleep -Milliseconds 7 } }; Start-Sleep -Seconds 60" % file.replace("'", "''")])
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

func _run() -> void:
	trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
	if Launcher.supported():
		Desk.forced = true
		for part: Callable in [_check_made, _check_invisible, _check_follows, _check_copy, _check_bin, _check_twins, _check_copy_left, _check_lost, _check_damaged, _check_versions, _check_players, _check_refused, _check_unreadable,
				_check_cut, _check_leads, _check_places, _check_removed, _check_links, _check_names]:
			fresh()
			part.call()
	else:
		print("(instances: Windows only)")
	forget()
	Desk.forced = null
	Essais.effacer(trial_name)
	print("RESULT: %d shortcut checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# --- Faire, lire ---

func _check_made() -> void:
	var before := photo(there)
	check(Shortcuts.list(home).is_empty() and not DirAccess.dir_exists_absolute(Shortcuts.folder(home)), "nothing before the first one, not even the folder")
	var one := shortcut("Plage", "Vacances")
	check(one.name == "Plage" and one.instance_name == "Aventure" and one.from == "Aventure" and one.place == "Souvenirs/Plage" and one.inside == "Vacances" and one.state.is_empty(), "everything is kept")
	check(one.file == home.path_join("raccourcis/Plage.raccourci.json") and one.id == id_of("Plage"), "a readable name, in its own folder")
	var found := Shortcuts.find(one)
	check(found.state == Shortcuts.THERE and found.instance == there and found.folder == there.path_join("mondes/Souvenirs/Plage") and found.version == now, "the real world is found")
	check(Shortcuts.make(home, there, id_of("Plage")) == one.file and Shortcuts.list(home).size() == 1, "the same one twice: only one file")
	shortcut("Forêt")
	check(Shortcuts.list(home).map(func(each: Dictionary) -> String: return each.name) == ["Forêt", "Plage"], "several, by name")
	var third := made("Essais")
	check(not Shortcuts.make(third, there, id_of("Plage")).is_empty(), "the same world from another instance")
	check(photo(there) == before, "the instance of the real world has not changed at all")

# Ni le jeu, ni « Réparer », ni la liste des mondes n'y voient autre chose qu'avant ; « Tout sauvegarder » l'emmène.
func _check_invisible() -> void:
	# Deux fois : la première note des choses de plus dans la liste.
	for time in range(2):
		Tree_.new(home.path_join(Folders.LIST))
	var seen := Folders.scan(home)
	var count := Instances.count_worlds(home)
	var list := Folders.read(home.path_join(Folders.LIST))
	var wrong := Repair.look().map(func(each: Dictionary) -> String: return each.id)
	shortcut()
	shortcut("Forêt")
	check(Folders.scan(home) == seen and Instances.count_worlds(home) == count and count == 1, "not a world: neither listed nor counted")
	var tree := Tree_.new(home.path_join(Folders.LIST))
	check(tree.worlds.map(func(item: Dictionary) -> String: return item.name) == ["Maison"] and tree.blocked.is_empty() and tree.load_notice.is_empty(), "the game's list is the same")
	check(Folders.read(home.path_join(Folders.LIST)) == list and not DirAccess.dir_exists_absolute(home.path_join("mondes/Plage")), "nothing in worlds.json, no empty world made")
	var after := Repair.look().map(func(each: Dictionary) -> String: return each.id)
	check(after == wrong, "« Réparer » finds nothing more: %s, before: %s" % [after, wrong])
	var saved := Backup._nothing(false)
	Backup._look_in(home, "Famille", Backup.DATA, saved)
	check(saved.files.has("Famille/raccourcis/Plage.raccourci.json") and saved.wrong.is_empty(), "« Tout sauvegarder » takes it")

# --- Le vrai monde a changé de nom ou de place ---

func _check_follows() -> void:
	var one := shortcut()
	var tree := Tree_.new(there.path_join(Folders.LIST))
	tree.create_folder("", "Été")
	check(tree.rename_world(one.id, "Grande plage") and tree.put(one.id, "Été"), "(renamed and moved in the game) " + tree.last_error)
	var before := photo(there)
	var found := Shortcuts.find(one)
	check(found.state == Shortcuts.THERE and found.name == "Grande plage" and found.place.begins_with("Été/"), "renamed and put away by the game: found")
	check(one.name == "Plage", "the file still says the old name")
	Shortcuts.refresh(one, found)
	one = at(one.file)
	check(one.name == "Grande plage" and one.place == found.place and one.file.ends_with("/Plage.raccourci.json"), "brought up to date, same file")
	var bytes := FileAccess.get_modified_time(one.file)
	Shortcuts.refresh(one, Shortcuts.find(one))
	check(FileAccess.get_modified_time(one.file) == bytes, "nothing to say: nothing written")
	check(photo(there) == before, "nothing changed over there")
	Instances.create_folder("", "Rangées")
	there = Instances.arrange(there, "Grande aventure", Instances.root.path_join("Rangées"))
	found = Shortcuts.find(one)
	check(found.state == Shortcuts.THERE and found.instance == there and found.instance_name == "Grande aventure", "its instance renamed and moved: found")
	move(there, Instances.root.path_join("Ailleurs"))
	there = Instances.root.path_join("Ailleurs")
	found = Shortcuts.find(one)
	check(found.state == Shortcuts.THERE and found.instance == there, "moved again, in the explorer: found")
	Shortcuts.refresh(one, found)
	check(at(one.file).from == "Ailleurs" and at(one.file).instance_name == "Ailleurs", "its new address is kept")
	home = Instances.arrange(home, "Chez nous", "")
	check(Shortcuts.list(home).size() == 1 and Shortcuts.find(Shortcuts.list(home)[0]).state == Shortcuts.THERE, "the instance of the shortcut renamed: it follows")

# --- Une copie garde l'identifiant ---

func _check_copy() -> void:
	var third := made("Essais")
	copy(there.path_join("mondes/Souvenirs/Plage"), third.path_join("mondes/Plage"))
	var one := shortcut()
	check(Shortcuts.find(one).instance == there, "a copy with the same number elsewhere: still the right one")
	var tree := Tree_.new(there.path_join(Folders.LIST))
	check(tree.delete_world(one.id), "(deleted for good)")
	var before := [photo(there), photo(third)]
	var found := Shortcuts.find(one)
	check(found.state == Shortcuts.GONE and not found.whole and found.folder.is_empty() and found.instance_name == "Aventure", "gone: the copy never takes its place silently")
	check(found.choices.size() == 1 and found.choices[0].instance == third and found.choices[0].name == "Plage", "the copy is only offered")
	check([photo(there), photo(third)] == before, "nothing made again, nowhere")
	check(Shortcuts.aim(one, third, one.id) and Shortcuts.find(at(one.file)).instance == third, "chosen by the player: it leads there")
	copy(there.path_join("mondes/Forêt"), there.path_join("mondes/Double/Forêt"))
	var two := Shortcuts.find(shortcut("Forêt"))
	check(two.state == Shortcuts.THERE and two.instance == there, "twice in the same instance: the game over there decides")

# --- La Poubelle ---

func _check_bin() -> void:
	var one := shortcut()
	var tree := Tree_.new(Instances.data_of(there, true).path_join(Folders.LIST))
	check(tree.trash_world(one.id), "(world thrown away) " + tree.last_error)
	var found := Shortcuts.find(one)
	check(found.state == Shortcuts.BINNED and not found.whole and found.instance == there, "in the bin: said")
	check(not DirAccess.dir_exists_absolute(there.path_join("mondes/Souvenirs/Plage")), "and not made again")
	var id: String = Bin.items()[0].id
	check(not Bin.restore(id).is_empty() and state(one.file) == Shortcuts.THERE, "back from the bin: it opens again")
	check(Instances.trash(there), "(instance thrown away) " + Instances.last_error)
	found = Shortcuts.find(one)
	check(found.state == Shortcuts.BINNED and found.whole and found.instance.is_empty(), "the whole instance in the bin: said")
	check(not DirAccess.dir_exists_absolute(there), "no folder made at its old place")
	check(not Bin.restore(Bin.items()[0].id).is_empty() and state(one.file) == Shortcuts.THERE, "back: it opens again")
	check(Instances.trash(home) and Shortcuts.to(there).is_empty(), "the instance of the shortcut in the bin: it counts no more")
	check(photo(there).has("mondes/Souvenirs/Plage/joueur.json"), "and the real world is still there")

# --- Une instance copiée dans l'explorateur ---

func _check_twins() -> void:
	var one := shortcut()
	var twin := Instances.root.path_join("Aventure - Copie")
	copy(there, twin)
	check(Shortcuts.find(one).instance == there, "copied in the explorer: the one at its place")
	move(there, Instances.root.path_join("Aventure 2"))
	there = Instances.root.path_join("Aventure 2")
	var found := Shortcuts.find(one)
	check(found.state == Shortcuts.TWINS and found.folder.is_empty() and found.choices.size() == 2, "then renamed: both are offered, none is taken")
	check(Shortcuts.aim(one, there, one.id) and Shortcuts.find(at(one.file)).instance == there, "chosen: it is that one from now on")
	DirAccess.remove_absolute(there.path_join("mondes/Souvenirs/Plage/monde.json"))
	DirAccess.remove_absolute(there.path_join("mondes/Souvenirs/Plage/joueur.json"))
	move(there.path_join("mondes/Souvenirs/Plage"), trial.path_join("parti%d" % turn))
	check(state(one.file) == Shortcuts.TWINS, "its world gone, still in the twin: asked, never taken")

# L'originale à la Poubelle, il ne reste que la copie : proposée, jamais prise à sa place.
func _check_copy_left() -> void:
	var one := shortcut()
	var twin := Instances.root.path_join("Aventure - Copie")
	copy(there, twin)
	check(Instances.trash(there), "(the first one thrown away) " + Instances.last_error)
	var found := Shortcuts.find(one)
	check(found.state == Shortcuts.BINNED and found.whole and found.folder.is_empty() and found.choices.map(func(each: Dictionary) -> String: return each.instance) == [twin], "in the bin: said, its copy is only offered: " + found.state)
	Shortcuts.refresh(one, found)
	check(at(one.file).from == "Aventure" and Shortcuts.to(twin).is_empty(), "the shortcut has not changed, and does not lead to the copy")
	check(not Bin.restore(Bin.items()[0].id).is_empty() and Shortcuts.find(at(one.file)).instance == there, "back from the bin: the real one opens again")
	check(Instances.trash(there) and Shortcuts.aim(one, twin, one.id) and Shortcuts.find(at(one.file)).instance == twin, "thrown away again, the copy chosen by the player: it leads there")

# --- Introuvable ---

func _check_lost() -> void:
	var one := shortcut()
	move(there, trial.path_join("ailleurs%d" % turn))
	var found := Shortcuts.find(one)
	check(found.state == Shortcuts.GONE and found.whole and found.instance_name == "Aventure" and found.choices.is_empty(), "instance gone: said, with its name")
	check(not DirAccess.dir_exists_absolute(there), "no folder made at its place")
	there = made("Aventure")
	world(there, "Souvenirs/Plage")
	found = Shortcuts.find(one)
	check(found.state == Shortcuts.GONE and found.choices.size() == 1, "another one made under the same name is not it, even with this world")
	check(one.name == at(one.file).name and FileAccess.file_exists(one.file), "the shortcut stays: nothing is deleted by itself")

# --- Abîmé, tenu ---

func _check_damaged() -> void:
	var one := shortcut()
	var note := there.path_join(Instances.NOTE)
	var kept := FileAccess.get_file_as_string(note)
	put(note, JSON.stringify({"version": now, "rangement": 1}))
	check(Shortcuts.find(one).state == Shortcuts.THERE, "its note made again without its date: its address and the world still tell it")
	Shortcuts.refresh(one, Shortcuts.find(one))
	check(at(one.file).born == one.born, "the lost date is not forgotten")
	check(Shortcuts.make(made("Essais"), there, one.id).is_empty() and Shortcuts.last_error.contains("Réparer"), "no new shortcut to it before it is repaired")
	put(note, "{\"rangement\": 1")
	check(state(one.file) == Shortcuts.DAMAGED, "version lost: never opened as it is")
	put(note, kept)
	# Tenue par un autre programme (un antivirus) : rien n'est « introuvable », même si elle vient de changer de place.
	var pid := hold_alone(note)
	check(pid > 0, "(held)")
	check(state(one.file) == Shortcuts.LATER, "its note held by another program: try again")
	edit(one.file, func(data: Dictionary) -> void: data.vient_de = "Avant")
	check(state(one.file) == Shortcuts.LATER, "moved, and held: try again, never « gone »")
	let_go(pid, note)
	check(state(one.file) == Shortcuts.THERE, "released: found")
	var file := there.path_join("mondes/Souvenirs/Plage/monde.json")
	var whole := FileAccess.get_file_as_string(file)
	put(file, whole.left(12))
	var before := photo(there)
	var found := Shortcuts.find(one)
	check(found.state == Shortcuts.DAMAGED and found.trouble == "damaged" and found.name == "Plage", "monde.json cut: said, not « gone »")
	check(photo(there) == before, "and left as it is")
	# Écrit à l'instant, puis coupé, par le jeu de là-bas : à lui de le remettre à sa place.
	put(file + ".tmp", whole)
	DirAccess.remove_absolute(file)
	before = photo(there)
	OS.delay_msec(10)
	check(state(one.file) == Shortcuts.THERE and photo(there) == before and not Folders.still, "a .tmp over there is read, and not moved")

# --- Les versions ---

func _check_versions() -> void:
	var one := shortcut()
	var note := there.path_join(Instances.NOTE)
	for version: String in ["0.1.3.4", "0.1.3.9", "9.0"]:
		edit(note, func(data: Dictionary) -> void: data.version = version)
		var found := Shortcuts.find(one)
		check(found.state == Shortcuts.THERE and found.version == version, "in %s: found, and its version is told (its own program opens it)" % version)
	edit(note, func(data: Dictionary) -> void: data.version = "0.1.3.3")
	check(state(one.file) == Shortcuts.OLD, "back to 0.1.3.3, which does not say when it is open: not from here")
	check(Shortcuts.make(made("Essais"), there, one.id).is_empty() and Shortcuts.last_error.contains("0.1.3.3"), "and no new shortcut to it")
	edit(note, func(data: Dictionary) -> void:
		data.version = "9.0"
		data.rangement = Instances.LAYOUT + 1)
	check(state(one.file) == Shortcuts.NEWER, "put away by a newer version: not opened")

# --- Les joueurs ---

func _check_players() -> void:
	var one := shortcut()
	var second: String = Instances.add_player("Zoé")
	check(not second.is_empty(), "(a second player) " + Instances.last_error)
	edit(there.path_join(Instances.NOTE), func(note: Dictionary) -> void: note[Instances.Players.KEY] = second)
	check(not Instances.shown(there) and Instances.shown(home), "(the real world is now someone else's)")
	var found := Shortcuts.find(one)
	check(found.state == Shortcuts.HIDDEN and found.instance.is_empty() and found.folder.is_empty() and found.instance_name.is_empty(), "someone else's: not opened, and nothing told")
	check(Shortcuts.make(home, there, id_of("Forêt")).is_empty(), "no shortcut to someone else's world")
	var leading := Shortcuts.to(there)
	check(leading.size() == 1 and leading[0].shown and Shortcuts.homes_of(leading) == ["« Famille »"], "but it still counts before deleting it")
	edit(home.path_join(Instances.NOTE), func(note: Dictionary) -> void: note[Instances.Players.KEY] = second)
	check(Shortcuts.homes_of(Shortcuts.to(there)) == ["chez un autre joueur"], "someone else's shortcut: said without a name")

# --- Refusés ---

func _check_refused() -> void:
	var before := photo(trial)
	check(Shortcuts.make(home, "", id_of("Plage")).is_empty() and Shortcuts.last_error.contains("copie"), "never to the old versions' worlds")
	check(Shortcuts.make(home, Instances.common, id_of("Plage")).is_empty(), "nor by their address")
	check(Shortcuts.make(home, home, id_of("Maison")).is_empty(), "not to its own world")
	check(Shortcuts.make(home, there, "123").is_empty() and Shortcuts.make(home, there, "").is_empty(), "not to a world that is not there")
	check(Shortcuts.make(home, Instances.root.path_join("Rien"), id_of("Plage")).is_empty(), "nor an instance that is not there")
	check(Shortcuts.make("", there, id_of("Plage")).is_empty() and Shortcuts.make(Instances.common, there, id_of("Plage")).is_empty(), "never written outside an instance")
	put(there.path_join("mondes/Forêt/monde.json"), "{")
	check(Shortcuts.make(home, there, id_of("Forêt")).is_empty(), "nor to a damaged world")
	put(there.path_join("mondes/Forêt/monde.json"), JSON.stringify(base("Forêt")))
	check(photo(trial) == before, "and nothing was written")

# --- Un raccourci illisible, tenu, ou d'une version plus récente ---

func _check_unreadable() -> void:
	var one := shortcut()
	put(one.file, "{\"format\": 1, \"mon")
	var hurt := at(one.file)
	check(hurt.state == Shortcuts.UNREADABLE and hurt.name == "Plage" and Shortcuts.find(hurt).state == Shortcuts.UNREADABLE, "damaged: still shown, by its file name")
	check(not Shortcuts.put(hurt, "Ailleurs") and FileAccess.get_file_as_string(one.file) == "{\"format\": 1, \"mon", "never rewritten")
	for words: String in ["[]", "", "{\"format\": 1, \"monde\": 5, \"instance\": []}", "{\"monde\": \"\", \"instance\": \"x\"}"]:
		put(one.file, words)
		check(at(one.file).state == Shortcuts.UNREADABLE, "anything inside: " + words)
	check(Shortcuts.remove(at(one.file)) and Shortcuts.list(home).is_empty(), "it can be deleted")
	one = shortcut()
	edit(one.file, func(note: Dictionary) -> void:
		note.format = Shortcuts.FORMAT + 1
		note.autrement = {"a": 1})
	var words := FileAccess.get_file_as_string(one.file)
	var newer := at(one.file)
	check(newer.state == Shortcuts.NEWER and Shortcuts.find(newer).state == Shortcuts.NEWER and Shortcuts.find(newer).folder.is_empty(), "a newer version's: shown, not followed")
	check(not Shortcuts.remove(newer) and not Shortcuts.put(newer, "x") and not Shortcuts.aim(newer, there, id_of("Forêt")) and FileAccess.get_file_as_string(one.file) == words, "nor changed, nor deleted")
	edit(one.file, func(note: Dictionary) -> void: note.format = 1)
	check(Shortcuts.put(at(one.file), "Été") and Folders.read(one.file).get("autrement") == {"a": 1.0}, "what it says more is kept")
	put(Shortcuts.folder(home).path_join("notes.txt"), "à moi")
	check(Shortcuts.list(home).size() == 1, "another file in this folder is not a shortcut")
	one = at(one.file)
	words = FileAccess.get_file_as_string(one.file)
	var pid := hold_alone(one.file)
	check(pid > 0 and at(one.file).state == Shortcuts.UNREADABLE and not Shortcuts.remove(one) and Shortcuts.last_error.contains("autre programme"), "held by another program: neither read nor deleted, and said")
	check(not Shortcuts.put(one, "Autre"), "nor rewritten")
	let_go(pid, one.file)
	check(FileAccess.get_file_as_string(one.file) == words and state(one.file) == Shortcuts.THERE, "released: the same as before")

# --- Coupé au milieu ---

func _check_cut() -> void:
	var one := shortcut()
	var words := FileAccess.get_file_as_string(one.file)
	# Arrêté entre l'ancien fichier enlevé et le nouveau mis à sa place.
	DirAccess.rename_absolute(one.file, one.file + ".tmp")
	check(Shortcuts.list(home).size() == 1 and state(one.file) == Shortcuts.THERE, "only its .tmp: it still opens")
	check(Shortcuts.make(home, there, one.id) == one.file and Shortcuts.list(home).size() == 1, "and is not made twice")
	put(one.file, words)
	put(one.file + ".tmp", words.left(20))
	check(Shortcuts.list(home).size() == 1 and state(one.file) == Shortcuts.THERE, "half a .tmp beside it: ignored")
	DirAccess.remove_absolute(one.file)
	check(at(one.file).state == Shortcuts.UNREADABLE, "only half a .tmp: shown as damaged")
	check(Shortcuts.remove(at(one.file)) and Folders.names_in(home).find(Shortcuts.FOLDER) < 0, "deleted with its .tmp, and the empty folder too")
	# Un fichier à la place du dossier : rien n'y est écrit, et c'est dit.
	put(Shortcuts.folder(home), "à moi")
	check(Shortcuts.make(home, there, id_of("Plage")).is_empty() and not Shortcuts.last_error.is_empty() and FileAccess.get_file_as_string(Shortcuts.folder(home)) == "à moi", "cannot be written: said, nothing lost")

# --- Qui y mène ? ---

func _check_leads() -> void:
	var third := made("Essais")
	shortcut()
	shortcut("Forêt")
	Shortcuts.make(third, there, id_of("Plage"))
	Shortcuts.make(there, home, id_of("Maison"))
	var cache := {}
	check(Shortcuts.homes_of(Shortcuts.to(there, id_of("Plage"), cache)) == ["« Essais »", "« Famille »"], "who leads to this world")
	check(Shortcuts.homes_of(Shortcuts.to(there, id_of("Forêt"), cache)) == ["« Famille »"] and Shortcuts.to(there, id_of("Rien"), cache).is_empty(), "to that one, and to none")
	check(Shortcuts.to(there, "", cache).size() == 3 and Shortcuts.to(home, "", cache).size() == 1 and Shortcuts.to(third, "", cache).is_empty(), "to a whole instance")

# --- Rangés dans « Mes mondes » ---

func _check_places() -> void:
	var one := shortcut("Plage", "Été")
	var two := shortcut("Forêt", "Été/Loin")
	Shortcuts.follow(home, "Été", "Vacances/Été")
	check(at(one.file).inside == "Vacances/Été" and at(two.file).inside == "Vacances/Été/Loin", "a renamed folder: they follow")
	Shortcuts.follow(home, "Vacances/Ét", "Rien")
	check(at(one.file).inside == "Vacances/Été", "not one whose name only starts the same")
	check(Shortcuts.put(at(one.file), "") and at(one.file).inside.is_empty() and state(one.file) == Shortcuts.THERE, "put directly in « Mes mondes »")
	check(not DirAccess.dir_exists_absolute(home.path_join("mondes/Été")), "no folder is made for them")

# --- Supprimer un raccourci : jamais le monde ---

func _check_removed() -> void:
	var one := shortcut()
	var two := shortcut("Forêt")
	var before := [photo(there), photo(home.path_join("mondes"))]
	check(Shortcuts.remove(one) and Shortcuts.list(home).map(func(each: Dictionary) -> String: return each.name) == ["Forêt"], "only that one goes")
	check([photo(there), photo(home.path_join("mondes"))] == before, "no world changed")
	for wrong: String in [there.path_join("mondes/Souvenirs/Plage/monde.json"), home.path_join("mondes/x.raccourci.json"), trial.path_join("raccourcis/x.raccourci.json"), home.path_join("raccourcis/instance.json"), ""]:
		if not wrong.is_empty() and not FileAccess.file_exists(wrong):
			put(wrong, "à garder")
		check(not Shortcuts.remove({"file": wrong, "state": "", "name": "x", "id": "x"}) and (wrong.is_empty() or FileAccess.file_exists(wrong)), "never another file: " + wrong.trim_prefix(trial))
	DirAccess.remove_absolute(home.path_join("raccourcis/instance.json"))
	DirAccess.remove_absolute(home.path_join("mondes/x.raccourci.json"))
	check(Shortcuts.remove(two) and not DirAccess.dir_exists_absolute(Shortcuts.folder(home)), "the last one takes the empty folder with it")
	check(Shortcuts.remove(two), "already gone: nothing to do")

# --- Un lien de Windows à la place du dossier ---

func _check_links() -> void:
	var one := shortcut()
	var behind := trial.path_join("derriere%d" % turn)
	move(Shortcuts.folder(home), behind)
	if inside(Shortcuts.folder(home)):
		Instances._link(Shortcuts.folder(home), behind)
	check(Instances._is_link(Shortcuts.folder(home)), "(a link in its place)")
	check(Shortcuts.list(home).is_empty() and not Shortcuts.remove(one) and Shortcuts.make(home, there, id_of("Forêt")).is_empty(), "never followed: nothing read, written or deleted through it")
	check(Folders.names_in(behind, true) == ["Plage.raccourci.json"], "what is behind it stays")
	DirAccess.remove_absolute(Shortcuts.folder(home))
	# Une adresse écrite à la main ne sort pas de mondes/ ; un monde derrière un lien n'est pas dans l'instance.
	one = shortcut()
	world(trial, "Dehors")
	for place: String in ["../../../../../../mondes/Dehors", "..", "C:/Windows", "a//b", "Souvenirs/../Forêt", "lien/Dehors"]:
		if place.begins_with("lien"):
			Instances._link(there.path_join("mondes/lien"), trial.path_join("mondes"))
			check(DirAccess.dir_exists_absolute(there.path_join("mondes").path_join(place)), "(a world behind a link)")
		edit(one.file, func(note: Dictionary) -> void:
			note.monde = id_of("Dehors")
			note.place = place)
		check(state(one.file) == Shortcuts.GONE, "never outside its instance: " + place)
	DirAccess.remove_absolute(there.path_join("mondes/lien"))
	check(FileAccess.file_exists(trial.path_join("mondes/Dehors/monde.json")), "(only the link goes)")

# --- Des noms difficiles ---

func _check_names() -> void:
	var number := 0
	for name: String in ["nul.1", "CON", "a:b/c", "…", " ", "😀".repeat(40), "Été d'or", "PLAGE", "plage"]:
		number += 1
		var folder := there.path_join("mondes/n%d" % number)
		put(folder.path_join(Folders.BASE), JSON.stringify({"id": str(number), "nom": name, "graine": 1}))
		var file := Shortcuts.make(home, there, str(number))
		check(not file.is_empty() and FileAccess.file_exists(file) and at(file).name == name and state(file) == Shortcuts.THERE, "« %s » → %s %s" % [name.left(12), file.get_file(), Shortcuts.last_error])
	check(Shortcuts.list(home).size() == number, "one file each")
