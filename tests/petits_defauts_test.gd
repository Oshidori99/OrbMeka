extends "res://tests/poubelle_test.gd"
# 0.1.3.7 (#470) : les petits défauts des mondes d'une instance, chacun refait puis corrigé. Tout dans un faux dossier de données.
# Une seule partie : … --script res://tests/petits_defauts_test.gd -- _swapped ; « _many » : 400 mondes au lieu de 40.

func _initialize() -> void:
	super()
	PLACE = "petits-defauts-%d" % OS.get_process_id()

func _parts() -> Array:
	return [_versions_last, _emojis, _guard_damaged, _guard_held, _fresh_files, _swapped, _room, _windows_refuses, _many]

func _forget_old() -> void:
	super()
	for name in _names(Essais.ROOT):
		var started := FileAccess.get_modified_time(Essais.ROOT.path_join(name).path_join(STARTED))
		if name.begins_with("petits-defauts-") and started > 0 and Time.get_unix_time_from_system() - started > 3600.0:
			Essais.effacer(name)

# Comme un antivirus : ouvre chacun de ces fichiers dès qu'il paraît, et le garde un moment (ms), ou jusqu'à la fin (0).
class Antivirus:
	var thread := Thread.new()
	var stop := false
	var seen := 0

	func _init(paths: Array, ms: int) -> void:
		thread.start(_watch.bind(paths, ms))

	func _watch(paths: Array, ms: int) -> void:
		while not stop:
			for path: String in paths:
				var file := FileAccess.open(path, FileAccess.READ)
				if file == null:
					continue
				seen += 1
				var start := Time.get_ticks_msec()
				while not stop and (ms == 0 or Time.get_ticks_msec() - start < ms):
					OS.delay_msec(5)
				file.close()

	func done() -> int:
		stop = true
		thread.wait_to_finish()
		return seen

# --- 1. Refusée par la Poubelle, une instance garde ses versions du jeu ---

func _versions_last() -> void:
	_build()
	before = _state()
	var game := path.path_join("launcher/versions/0.1.3.6/OrbMeka.jeu")
	_write(game, "jeu")
	var told := []
	var lighten := func(there: String) -> void:
		told.append(there)
		DirAccess.remove_absolute(there.path_join("launcher/versions/0.1.3.6/OrbMeka.jeu"))
	if windows:
		var file := FileAccess.open(Bin.folder().get_base_dir().path_join("x"), FileAccess.WRITE)
		DirAccess.make_dir_recursive_absolute(Bin.folder())
		file = FileAccess.open(Bin.folder().path_join("%s-999999.txt" % Bin.TURN), FileAccess.WRITE)
		check(not Bin.put_instance(path, lighten) and Bin.last_error == Bin.TAKEN and told.is_empty() and FileAccess.file_exists(game), "another window uses the bin: refused, its game versions are still there")
		file.close()
		file = FileAccess.open(data.path_join("mondes/Racine/joueur.json"), FileAccess.READ)
		check(not Bin.put_instance(path, lighten) and told.is_empty() and FileAccess.file_exists(game), "one of its files is open: the same")
		file.close()
		file = FileAccess.open(game, FileAccess.READ)
		check(not Bin.put_instance(path, lighten) and told.is_empty() and FileAccess.file_exists(game), "one of its versions is running: the same")
		file.close()
		clean(_compare(_state(), before), "exactly as before")
	check(Bin.put_instance(path, lighten) and not DirAccess.dir_exists_absolute(path), "free again: in the bin")
	var item := _item("Essai")
	check(told == [Bin.place_of(item.id).path_join("Essai")] and not FileAccess.file_exists(told[0].path_join("launcher/versions/0.1.3.6/OrbMeka.jeu")), "its versions go once it is there: " + str(told))
	check(_return(item) == path, "and it comes back")
	clean(_compare(_state(), before), "exactly as before")
	# Le vrai bouton « Supprimer » (instances.gd : trash).
	_write(game, "jeu")
	if windows:
		var held := FileAccess.open(data.path_join("mondes/Racine/joueur.json"), FileAccess.READ)
		check(not Instances.trash(path) and FileAccess.file_exists(game) and Instances.is_instance(path), "« Supprimer », refused: it keeps its versions: " + Instances.last_error)
		held.close()
	check(Instances.trash(path) and not DirAccess.dir_exists_absolute(path), "« Supprimer »: in the bin: " + Instances.last_error)
	item = _item("Essai")
	check(not FileAccess.file_exists(Bin.place_of(item.id).path_join("Essai/launcher/versions/0.1.3.6/OrbMeka.jeu")) and _return(item) == path, "without its versions of the game, and it comes back")
	clean(_compare(_state(), before), "with all its worlds")

# --- 2. Un émoji vaut deux lettres pour Windows ---

func _emojis() -> void:
	var trees := "🌳".repeat(48)
	check(Folders.wide(trees) == 96 and trees.length() == 48, "48 emojis: 96 letters for Windows")
	check(Store.unique_folder_name(trees, []) == "🌳".repeat(24) and Store.unique_folder_name(trees, ["🌳".repeat(24)]) == "🌳".repeat(22) + " (2)", "the folder of a world: 48 letters at most, never half an emoji")
	check(Store.unique_folder_name("a".repeat(60), []) == "a".repeat(48) and Store.unique_folder_name("Été " + "é".repeat(50), []) == "Été " + "é".repeat(44), "without emojis, as before")
	check(Folders.free_name([], trees) == "🌳".repeat(20) and Folders.free_name([], "b".repeat(50)) == "b".repeat(40) and Folders.wide(Folders.free_home([], trees)) <= 37 and Folders.free_home([], "b".repeat(50)) == "b".repeat(37), "the other folders too")
	check(Store.valid_folder_name(trees), "a folder made before is still read")
	# Un monde à ce nom : son dossier est court, son nom entier, et ce qu'on y construit s'y retrouve.
	var tree := _tree()
	var id := _add(tree, trees)
	check(Folders.wide(tree.world_folder(id).get_file()) == 48 and tree.find_world(id).name == trees and _tree().find_world(id).name == trees, "a new world with this name")
	var copy := tree.duplicate_world(id)
	check(not copy.is_empty() and Folders.wide(tree.world_folder(copy.id).get_file()) <= 48 and _files(tree.world_folder(copy.id)) == files[id], "its copy")
	check(tree.create_folder("", "Loin") == "Loin" and tree.put(id, "Loin") and _tree().find_world(id).name == trees and _files(_tree().world_folder(id)) == files[id], "put in a folder")
	# Déjà là avec un dossier aussi long (avant) : jamais ouvert sans ses constructions ; rangé ailleurs, il garde son nom, et prend un dossier plus court.
	var other := _add(tree, "Avant")
	var long := data.path_join("mondes").path_join(trees)
	DirAccess.rename_absolute(tree.world_folder(other), long)
	_edit(long.path_join("monde.json"), func(note: Dictionary) -> void:
		note.nom = trees
		note.dossier = trees)
	tree = _tree()
	check(Folders.too_deep(long) and tree.find_world(other).is_empty() and tree.blocked.size() == 1 and tree.blocked[0].why == "deep" and tree.blocked[0].name == trees, "a folder made before, too long for Windows: shown, never opened without what was built")
	check(tree.put(other, "Loin") and tree.blocked.is_empty() and Folders.wide(tree.world_folder(other).get_file()) <= 48 and _tree().find_world(other).name == trees and _files(tree.world_folder(other)) == files[other], "moved: a shorter folder, the same name, every file")
	# Amené du jeu principal dans l'explorateur : sa fiche ne dit pas le nom de son dossier, plus court que le sien.
	var brought := data.path_join("mondes").path_join(Store.unique_folder_name(trees, []))
	DirAccess.rename_absolute(tree.world_folder(other), brought)
	_edit(brought.path_join("monde.json"), func(note: Dictionary) -> void:
		note.erase("dossier")
		note.erase("dossier_suivant"))
	check(_tree().find_world(other).name == trees, "its name does not become the one of its shorter folder")
	# Trop profond : refusé, jamais fait puis illisible.
	var deep := "d".repeat(32)
	var place_ := ""
	while Folders.wide(ProjectSettings.globalize_path(data.path_join("mondes").path_join(place_).path_join(deep))) < Folders.ROOM - 60:
		tree.create_folder(place_, deep)
		place_ = place_.path_join(deep) if not place_.is_empty() else deep
	while Folders.wide(ProjectSettings.globalize_path(data.path_join("mondes").path_join(place_))) < Folders.ROOM - 30:
		tree.create_folder(place_, "e".repeat(8))
		place_ = place_.path_join("e".repeat(8))
	tree.create_in = place_
	check(tree.create_world("🌳".repeat(20), "42").is_empty() and not tree.create_world("🌳".repeat(5), "42").is_empty() and _tree().blocked.is_empty(), "too deep with emojis: refused; a shorter name fits")
	tree.create_in = ""

# --- 3. Un dossier protégé dont dossier.json s'abîme le reste ---

func _guard_damaged() -> void:
	_build()
	var note := data.path_join("mondes/Souvenirs/dossier.json")
	for how: String in ["zeros", "half", "empty"]:
		var tree := _tree()
		check(tree.set_guard("Souvenirs", true) and tree.guarded(ids.Plage), "protected")
		_harm(note, how)
		var bytes := FileAccess.get_file_as_bytes(note)
		tree = _tree()
		check(tree.guarded(ids.Plage) and tree.guarded(ids.Voisin) and not tree.guarded(ids.Racine), "its file is %s: still protected" % how)
		check(not tree.trash_world(ids.Plage) and tree.last_error.contains("protégé") and FileAccess.get_file_as_bytes(note) == bytes, "nothing in it can be deleted, and nothing is written over it")
		check(tree.load_notice.contains("Souvenirs") and tree.load_notice.contains("protégé"), "said: " + tree.load_notice)
		tree._tell("Autre chose.")
		tree._tell("Autre chose.")
		check(tree.load_notice.contains("Souvenirs") and tree.load_notice.count("Autre chose.") == 1, "two things to say: both are said, once")
		# Un autre réglage de ce dossier : la protection reste.
		check(tree.set_old("Souvenirs", Folders.YES) and tree.guarded(ids.Plage) and _tree().guarded(ids.Plage) and Folders.names_in(note.get_base_dir(), true).any(func(name: String) -> bool: return name.begins_with("dossier.json.illisible-")), "another choice for this folder: still protected, the damaged file is kept beside")
		check(tree.set_old("Souvenirs", "") and tree.set_guard("Souvenirs", false) and not _tree().guarded(ids.Plage), "the player takes it off")
		for name: String in Folders.names_in(note.get_base_dir(), true):
			if name.begins_with("dossier.json.illisible-"):
				DirAccess.remove_absolute(note.get_base_dir().path_join(name))
	# Il ne reste qu'un .tmp abîmé (courant coupé).
	var tree := _tree()
	tree.set_guard("Souvenirs", true)
	_harm(note, "zeros")
	DirAccess.rename_absolute(note, note + ".tmp")
	check(_tree().guarded(ids.Plage) and _tree().guarded(ids.Plage), "only its damaged .tmp is left: the same")
	DirAccess.remove_absolute(note + ".tmp")
	check(not _tree().guarded(ids.Plage), "no file at all: no property")
	_write(note, "{}")
	check(not _tree().guarded(ids.Plage), "an empty but readable one: no property either")
	# Celui de mondes/ ne protège pas tout le reste.
	_harm(data.path_join("mondes/dossier.json"), "zeros")
	check(not _tree().guarded(ids.Racine) and not _tree().guarded(ids.Plage), "the one of all the worlds protects nothing")

# Un autre programme le tient sans le laisser lire.
func _guard_held() -> void:
	if not windows:
		print("    Windows seulement")
		return
	_build()
	var note := data.path_join("mondes/Souvenirs/dossier.json")
	var tree := _tree()
	tree.set_guard("Souvenirs", true)
	var bytes := FileAccess.get_file_as_bytes(note)
	var holder := _hold_alone(note)
	if holder < 0:
		check(false, "the file is held by another program")
		return
	tree = _tree()
	check(Folders.Files.busy(note) and tree.guarded(ids.Plage), "held by another program: still protected")
	check(not tree.set_old("Souvenirs", Folders.YES) and not tree.last_error.is_empty(), "nothing is written over it: said")
	OS.kill(holder)
	while Folders.Files.busy(note):
		OS.delay_msec(20)
	check(FileAccess.get_file_as_bytes(note) == bytes and _tree().guarded(ids.Plage), "free again: the same file")

# Ouvert sans partage, comme certains antivirus ; le moteur ne sait pas le faire. Le numéro du programme (lancé ici, arrêté ici), ou -1.
func _hold_alone(file: String) -> int:
	if not Essais.dedans(file, place):
		return -1
	var id := OS.create_process("powershell", ["-NoProfile", "-NonInteractive", "-Command", "$f = [IO.File]::Open('%s', 'Open', 'Read', 'None'); Start-Sleep -Seconds 40" % file.replace("'", "''")])
	for turn in range(200):
		if FileAccess.open(file, FileAccess.READ) == null:
			return id
		OS.delay_msec(50)
	if id > 0:
		OS.kill(id)
	return -1

# --- 4. Un antivirus tient un fichier tout neuf : dire ce qui est vraiment fait ---

func _fresh_files() -> void:
	if not windows:
		print("    Windows seulement")
		return
	_build()
	var root := data.path_join("mondes")
	for ms: int in [600, 0]:
		var words := "a moment" if ms > 0 else "for long"
		# Ranger.
		var tree := _tree()
		var virus := Antivirus.new([data.path_join("mondes-versions.json.tmp")], ms)
		var said := tree.put(ids.Racine, "Souvenirs")
		check(virus.done() > 0 and said and tree.last_error.is_empty() and DirAccess.dir_exists_absolute(root.path_join("Souvenirs/Racine")), "held %s, a world is put in a folder: done, and said so: %s" % [words, tree.last_error])
		check(tree.world_folder(ids.Racine) == root.path_join("Souvenirs/Racine") and _placed().Racine == "Souvenirs" and _ghosts().is_empty(), "the list agrees")
		tree = _tree()
		virus = Antivirus.new([data.path_join("worlds.json.tmp")], ms)
		said = tree.put(ids.Racine, "")
		virus.done()
		check(said == DirAccess.dir_exists_absolute(root.path_join("Racine")) and said and _placed().Racine == "", "and back: done, and said so: " + tree.last_error)
		clean(_whole(), "every file is there")
		# Renommer.
		tree = _tree()
		virus = Antivirus.new([root.path_join("Souvenirs/Été/Mer ! %s/monde.json.tmp" % words).replace("!", "_")], ms)
		said = tree.rename_world(ids.Plage, "Mer ! " + words)
		var there := DirAccess.dir_exists_absolute(root.path_join("Souvenirs/Été/Mer _ " + words))
		check(virus.done() > 0 and said == there and tree.find_world(ids.Plage).name == ("Mer ! " + words if there else "Plage"), "renamed: what is said is what is on the disk (%s, %s, %s)" % [said, there, tree.last_error])
		check(DirAccess.dir_exists_absolute(tree.world_folder(ids.Plage)) and not tree.away(ids.Plage), "the page still knows where it is")
		tree._save_worlds()
		check(_tree().find_world(ids.Plage).name == tree.find_world(ids.Plage).name, "and the next start gives it the same name: " + _tree().find_world(ids.Plage).name)
		check(tree.rename_world(ids.Plage, "Plage") and _placed().has("Plage"), "its name again")
		clean(_whole(), "every file is there")
		# Dupliquer.
		tree = _tree()
		tree.set_game_mode(ids.Plage, Catalog.GAME_SURVIVAL)
		virus = Antivirus.new([root.path_join("Souvenirs/Été/Plage (copie)/monde.json.tmp")], ms)
		var copy := tree.duplicate_world(ids.Plage)
		var seen := virus.done()
		there = DirAccess.dir_exists_absolute(root.path_join("Souvenirs/Été/Plage (copie)"))
		check(seen > 0 and copy.is_empty() != there and tree.last_error.is_empty() == there, "copied: what is said is what is on the disk (%s, %s)" % [there, tree.last_error])
		if there:
			var again := _tree()
			check(again.find_world(copy.id).get("game_mode", "") == Catalog.GAME_SURVIVAL and again.find_world(copy.id).seed == 42 and _files(again.world_folder(copy.id)) == files[ids.Plage], "the copy is whole, with its settings")
			check(again.delete_world(copy.id), "deleted")
		check(_placed().size() == 3, "three worlds, as before")

# --- 6. Deux dossiers échangés dans l'explorateur, et une fiche abîmée ---

# Les deux dossiers échangent leur nom.
func _swap(first: String, second: String) -> void:
	for each: Array in [[first, first + "-"], [second, first], [first + "-", second]]:
		if not Essais.dedans(each[0], place) or not Essais.dedans(each[1], place) or DirAccess.rename_absolute(each[0], each[1]) != OK:
			check(false, "folders to swap in the test folder")

func _seeds(folder: String) -> Dictionary:
	var result := {}
	for found: Dictionary in Folders.scan(folder).worlds:
		result[str(_read(folder.path_join("mondes").path_join(found.path).path_join("joueur.json")).get("note"))] = int(found.base.get("graine", -1))
	return result

func _swapped() -> void:
	for how: String in ["whole", "zeros", "gone"]:
		_fresh()
		# Une instance dans une version d'avant : ses trois listes disent la graine et le dossier de chaque monde.
		_version(OLD)
		var shelves := _old()
		for each: Array in [["Un", "111"], ["Deux", "222"], ["Trois", "333"]]:
			var item: Dictionary = shelves.catalogs.default.create_world(each[0], each[1])
			_play(shelves.catalogs.default.world_folder(item.id), each[0])
			ids[each[0]] = item.id
		var root := data.path_join("mondes")
		_swap(root.path_join("Un"), root.path_join("Deux"))
		if how != "whole":
			_harm(root.path_join("Un/monde.json"), how)
		var other := Instances.create("", "Arrivée", now, Instances.FRESH)
		var there := Instances.data_of(other, true)
		var batch := {}
		var said := {}
		for name: String in ["Un", "Deux", "Trois"]:
			var done := Copies.send(data.path_join("worlds.json"), ids[name], there.path_join("worlds.json"), now, batch)
			said[name] = done if not done.is_empty() else Copies.last_error
		batch.clear()
		var seeds := _seeds(there)
		check(seeds.keys().all(func(name: String) -> bool: return seeds[name] == {"Un": 111, "Deux": 222, "Trois": 333}[name]), "its file %s: never the seed of another world: %s" % [how, seeds])
		check(seeds.has("Trois") and said.Trois == "Trois", "the others are copied")
		check(said.Un.contains("autre monde"), "said: " + said.Un)
	# De vrais dossiers : la fiche abîmée n'est jamais refaite avec la ligne d'un monde qui est ailleurs.
	_fresh()
	var tree := _tree()
	for each: Array in [["Aa", "111"], ["Bb", "222"]]:
		var item := tree.create_world(each[0], each[1])
		_play(tree.world_folder(item.id), each[0])
		ids[each[0]] = item.id
	var root := data.path_join("mondes")
	_edit(root.path_join("Aa/monde.json"), func(note: Dictionary) -> void: note.erase("dossier"))
	_swap(root.path_join("Aa"), root.path_join("Bb"))
	_harm(root.path_join("Aa/monde.json"), "zeros")
	tree = _tree()
	check(_seeds(data).get("Bb") != 111 and tree.find_world(ids.Aa).seed == 111 and tree.world_folder(ids.Aa) == root.path_join("Bb"), "real folders: a damaged file is not made again with the seed of a world that is elsewhere: %s" % _seeds(data))

# --- 7. La place sur le disque n'est accusée que si elle manque ---

func _room() -> void:
	_build()
	var folder := data.path_join("mondes/Racine")
	var item := _tree().find_world(ids.Racine)
	var home := Copies.home(folder)
	var there := Instances.data_of(Instances.create("", "Arrivée", now, Instances.FRESH), true)
	var draft := "%s-%d" % [Copies.DRAFT, OS.get_process_id()]
	var copy := func() -> String:
		# Sa note a changé : elle doit être récrite.
		_edit(home.path_join(Folders.COPIES_NOTE), func(note: Dictionary) -> void: note.monde = "autre")
		Folders.forget_copies(data)
		Copies.make(folder, item)
		return Copies.last_error
	var send := func() -> String:
		Copies.send(data.path_join("worlds.json"), ids.Racine, there.path_join("worlds.json"), now)
		return Copies.last_error
	# Ce que rien ne peut remplacer, comme tenu par une autre fenêtre : [ce qui bloque, un dossier (sinon un fichier), ce qu'on fait].
	var tries := {
		"the note of its copies": [home.path_join(Folders.COPIES_NOTE + ".tmp"), true, copy],
		"a safety copy": [home.path_join(draft), false, copy],
		"a copy to another instance": [there.path_join("mondes").path_join(draft), false, send],
	}
	for what: String in tries:
		for full: bool in [false, true]:
			_block(tries[what][0], tries[what][1])
			Folders.Files.room = 0 if full else -1
			var said: String = tries[what][2].call()
			check(not said.is_empty() and said.contains("place sur le disque") == full, "%s, %s: %s" % [what, "the disk is full" if full else "there is room", said])
			Folders.Files.room = -1
			DirAccess.remove_absolute(tries[what][0])
	check(copy.call().is_empty() and send.call().is_empty(), "then both work: " + Copies.last_error)
	# Une instance qui change de version du jeu.
	_fresh()
	_version(OLD)
	var shelves := _old()
	_world(shelves, "Ancien", "versions")
	var block: String = shelves.catalogs.versions.world_folder(ids.Ancien).path_join("monde.json.tmp")
	for full: bool in [false, true]:
		_block(block, true)
		Folders.Files.room = 0 if full else -1
		check(not Layout.arrange(data, now) and Layout.last_error.contains("Ancien") and Layout.last_error.contains("place sur le disque") == full, "a new version of the game, %s: %s" % ["the disk is full" if full else "there is room", Layout.last_error])
		Folders.Files.room = -1
		DirAccess.remove_absolute(block)
	check(Layout.arrange(data, now), "then it works: " + Layout.last_error)
	clean(_whole(), "every file is there")
	check(not Folders.Files.full(data) and Folders.Files.full(data.path_join("pas/encore/fait"), 1 << 60), "the real room on this disk")

# --- 8. Windows empêche d'écrire, ou seulement d'effacer : aucune autre fenêtre n'est accusée ---

# Interdit à tous, puis permis de nouveau (comme anciens_fichiers_test.gd).
func _deny(folder: String, rights: String) -> void:
	if not Essais.dedans(folder, place) or not DirAccess.dir_exists_absolute(folder):
		check(false, "something to forbid in the test folder")
		return
	var there := folder.replace("/", "\\")
	OS.execute("icacls.exe", [there, "/remove:d", "*S-1-1-0"] if rights.is_empty() else [there, "/deny", "*S-1-1-0:(OI)(CI)(%s)" % rights])

func _windows_refuses() -> void:
	if not windows:
		return
	_build()
	var other := Instances.create("", "Arrivée", now, Instances.FRESH)
	var there := Instances.data_of(other, true).path_join("worlds.json")
	check(_throw("Plage"), "a world in the bin")
	var id: String = _item("Plage").id
	before = _state()
	# [ce qu'on fait, le dossier interdit, les fichiers laissés là par un programme arrêté]
	var launcher := path.path_join("launcher")
	var signs := [Folders.TURN_FILE, Folders.OPEN_FILE]
	var tries := {
		"back from the bin": [func() -> String: return "" if not Bin.restore(id).is_empty() else Bin.last_error, launcher, signs],
		"a new version of the game": [func() -> String: return "" if Layout.arrange(data, now) else Layout.last_error, launcher, signs],
		"a copy to another instance": [func() -> String: return "" if not Copies.send(data.path_join("worlds.json"), ids.Racine, there, now).is_empty() else Copies.last_error, other.path_join("launcher"), signs],
		"the bin itself": [func() -> String: return "" if Bin.erase(id) else Bin.last_error, Bin.folder(), [Bin.TURN]],
	}
	for what: String in tries:
		for rights: String in ["WD,AD,DE,DC", "DE,DC"]:
			for sign: String in tries[what][2]:
				var left: String = tries[what][1].path_join(sign + "-1.txt")
				_write(left, "")
				_deny(tries[what][1], rights)
				var said: String = tries[what][0].call()
				_deny(tries[what][1], "")
				check(said.contains("Windows empêche") and not said.contains("fenêtre") and not said.contains("programme"), "%s, %s, %s: %s" % [what, rights, sign, said])
				if FileAccess.file_exists(left):
					DirAccess.remove_absolute(left)
	clean(_compare(_state(), before), "nothing has moved")
	for what: String in ["a new version of the game", "a copy to another instance", "back from the bin"]:
		var said: String = tries[what][0].call()
		check(said.is_empty(), "allowed again, it works: %s %s" % [what, said])
	var left: Array = []
	for folder: String in [launcher, other.path_join("launcher"), Bin.folder()]:
		left.append_array(Array(DirAccess.get_files_at(folder)).filter(func(name: String) -> bool: return name.ends_with("-%d.txt" % OS.get_process_id())))
	check(left.is_empty(), "and nothing of ours stays there: %s" % [left])

func _block(file: String, folder: bool) -> void:
	if not Essais.dedans(file, place):
		check(false, "something to block in the test folder")
	elif folder:
		DirAccess.make_dir_recursive_absolute(file)
	else:
		_write(file, "tenu")

# --- 5. Mettre un monde à la Poubelle, dans une instance de beaucoup de mondes ---

func _many() -> void:
	var many := 400 if "_many" in OS.get_cmdline_user_args() else 40
	var tree := _tree()
	var made := tree.create_world("Monde 0", "42")
	_play(tree.world_folder(made.id), "Monde 0")
	var base := _read(tree.world_folder(made.id).path_join("monde.json"))
	for number in range(1, many):
		var inside := ["", "Souvenirs/", "Souvenirs/Été/"][number % 3] as String
		var folder := data.path_join("mondes/%sMonde %d" % [inside, number])
		_play(folder, "Monde %d" % number)
		base.merge({"id": str(1000 + number), "nom": "Monde %d" % number, "dossier": "Monde %d" % number}, true)
		_write(folder.path_join("monde.json"), JSON.stringify(base))
	tree = _tree()
	check(tree.worlds.size() == many, "%d worlds" % many)
	Copies.protect(data.path_join(Folders.LIST), "essai")
	tree = _tree()
	var times := []
	for number: int in [4, 5, 6, 7]:
		var start := Time.get_ticks_usec()
		check(tree.trash_world(str(1000 + number)), "in the bin " + tree.last_error)
		times.append((Time.get_ticks_usec() - start) / 1000)
	print("MESURE: %d mondes, un à la Poubelle (ms) : %s" % [many, times])
	check(times.min() < 600, "fast enough")
	check(_tree().worlds.size() == many - 4 and Bin.items().size() == 4, "four in the bin, the others are there")
