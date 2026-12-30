extends "res://tests/poubelle_test.gd"
# 0.1.4 (#521, #196, #488) : ce que le jeu met lui-même à la Poubelle (trash_bin.gd : put_save, put_brush, put_quality) : une sauvegarde de partie, un pinceau gardé, une qualité
# vidéo. Trois buts : OrbMeka Bureau 0.3 n'y voit et n'y touche rien (rien de tout cela dans son dossier « contenu ») ; jamais un monde en double ; rien ne se perd en route.
# Devant le vrai programme 0.3 : tools/essais_versions (partie 11). Une seule partie : … --script res://tests/poubelle_jeu_test.gd -- _saves
const SettingsFiles = preload("res://scripts/menus/settings_files.gd")
const Brush = preload("res://scripts/player/brush.gd")
const BrushFiles = SettingsFiles.BrushFiles

func _initialize() -> void:
	super()
	PLACE = "poubelle-jeu-%d" % OS.get_process_id()

func _forget_old() -> void:
	for name in _names(Essais.ROOT):
		var started := FileAccess.get_modified_time(Essais.ROOT.path_join(name).path_join(STARTED))
		if name.begins_with("poubelle-jeu-") and started > 0 and Time.get_unix_time_from_system() - started > 3600.0:
			Essais.effacer(name)

func _parts() -> Array:
	return [_saves, _brushes, _from_the_brush, _qualities, _refused, _cut, _days_of_saves, _too_many, _by_hand_too]

# --- Outils ---

# Une sauvegarde de partie de ce monde, comme le jeu la fait : tout le monde, sans ses copies.
func _save(name: String, number: int) -> String:
	var folder := data.path_join(Bin.SAVES).path_join(ids[name]).path_join(str(number))
	_copy_all(_folder_of(name), folder)
	_write(folder.path_join("joueur.json"), "partie %d de %s" % [number, name])
	return folder

# Celles qui restent : _state les prendrait pour des mondes.
func _no_saves() -> void:
	if Essais.dedans(data.path_join(Bin.SAVES), place):
		Store.delete_folder(data.path_join(Bin.SAVES))

func _info(name: String) -> Dictionary:
	return {"monde": name, "id": ids[name], "version": now, "date": "2026-12-30T14:05:33", "taille": 1234}

func _bench() -> void:
	_build()
	before = _state()

func _brush(name: String, inside := "") -> Dictionary:
	var made := Brush.fresh()
	made.merge({"auto": false, "forme": Brush.BOX, "nom": name, "dossier": inside}, true)
	made.tailles[Brush.BOX] = {"largeur": 4, "hauteur": 2, "profondeur": 1}
	return made

# Ce que voit OrbMeka Bureau 0.3 : son dossier, jamais créé ni rempli par ces choses-là.
func _old_bin() -> Array:
	return _names(Bin.folder())

# --- Les parties ---

func _saves() -> void:
	_bench()
	var folder := _save("Plage", 3)
	var other := _save("Plage", 4)
	var bytes := _everything(folder)
	check(Bin.put_save(data, folder, _info("Plage")) and Bin.last_error.is_empty(), "a save goes in the bin: " + Bin.last_error)
	check(not DirAccess.dir_exists_absolute(folder) and DirAccess.dir_exists_absolute(other), "it left its place, the next one did not move")
	var item := _item("Plage")
	check(item.get("kind") == Bin.SAVE and item.from == "Essai" and item.version == now and item.size == 1234 and item.days_left == 60 and not item.damaged, "known: a save, from where, its size, its days: " + str(item))
	check(_everything(Bin.place_of(item.id).path_join("Plage")) == bytes, "every file, byte for byte")
	check(_old_bin().is_empty(), "nothing where OrbMeka Bureau 0.3 looks")
	var note := _read(Bin.place_of(item.id).path_join(Bin.NOTE))
	check(note.monde == ids.Plage and not note.has("id") and note.faite == "2026-12-30T14:05:33", "the note says which world, never that it is this world")
	_no_saves()
	clean(_compare(_state(), before), "the worlds, their copies and their lists did not change")
	check(Bin.summary() == "1 chose", "counted: " + Bin.summary())

func _brushes() -> void:
	_bench()
	var made := _brush("Couloir : 4 × 2 ?", "Mines")
	check(Bin.put_brush(data, Brush._written(made), "Mines"), "a brush goes in the bin: " + Bin.last_error)
	var item := _item("Couloir : 4 × 2 ?")
	check(item.get("kind") == Bin.BRUSH and item.from == "Essai › Mines" and item.days_left == 60, "known: a brush, its folder: " + str(item))
	var there := Bin.place_of(item.id).path_join("Couloir _ 4 × 2 _.json")
	var again := Brush.read(_read(there))
	again.auto = false
	again.dossier = "Mines"
	check(again == made, "everything needed to draw it and to give it back")
	check(Bin.put_brush(data, Brush._written(_brush("Couloir : 4 × 2 ?"))) and Bin.items().size() == 2, "another of the same name: beside it")
	check(_old_bin().is_empty(), "nothing where OrbMeka Bureau 0.3 looks")

# Comme le menu du pinceau (brush.gd : question, throw_away), dans une instance.
func _from_the_brush() -> void:
	_bench()
	var gestures := Brush.new()
	gestures.open(SettingsFiles.path_in(data.path_join("parametres"), SettingsFiles.BRUSHES))
	gestures.add_folder("Mines")
	for name: String in ["Couloir", "Puits"]:
		gestures.current = _brush(name)
		gestures.keep_as(name, "Mines")
	check(gestures.save() and FileAccess.file_exists(data.path_join("parametres/pinceaux/pinceaux-enregistres/Mines/Couloir.json")), "two brushes kept in an instance")
	var kept: Dictionary = gestures.saved[0].duplicate(true)
	check(gestures.question() == Bin.question(Bin.BRUSH), "the question says where it goes: " + gestures.question())
	# La Poubelle n'en veut pas : il reste, et c'est dit.
	DirAccess.make_dir_recursive_absolute(Bin.game_folder().get_base_dir())
	_write(Bin.game_folder(), "")
	check(gestures.throw_away(0) == Bin.NO_ROOM and gestures.saved.size() == 2 and gestures.saved[0] == kept, "refused: the brush is still there")
	DirAccess.remove_absolute(Bin.game_folder())
	check(gestures.throw_away(0).is_empty() and gestures.saved.size() == 1 and gestures.saved[0].nom == "Puits", "then it goes")
	var item := _item("Couloir")
	check(item.get("kind") == Bin.BRUSH and item.from == "Essai › Mines", "it is in the bin: " + str(item))
	check(gestures.save() and not FileAccess.file_exists(data.path_join("parametres/pinceaux/pinceaux-enregistres/Mines/Couloir.json")), "and its file left the game")
	var words := _read(Bin.place_of(item.id).path_join("Couloir.json"))
	var again := Brush.read(words)
	again.auto = false
	again.dossier = "Mines"
	check(again == kept, "the same brush, whole")
	# Le jeu principal, et un essai sans instance : pour de bon, dit avant.
	for alone: String in [Instances.common.path_join("parametres/pinceaux.json"), place.path_join("seul-pinceaux.json")]:
		var other := Brush.new()
		other.open(alone)
		other.current = _brush("Seul")
		other.keep_as("Seul")
		check(other.question() == Brush.FOR_GOOD and other.throw_away(0).is_empty() and other.saved.is_empty() and Bin.items().size() == 1, "no instance: deleted for good, and said: " + alone.trim_prefix(place))

func _qualities() -> void:
	_bench()
	var file := data.path_join("parametres/video/qualites/Portable/Nuit.json")
	_write(file, JSON.stringify({"version": 1, "nom": "Nuit", "reglages": {"ombres": 1}}))
	var bytes := FileAccess.get_file_as_bytes(file)
	check(Bin.put_quality(data, file, {"nom": "Nuit", "dossier": "Portable", "date": 0}) and not FileAccess.file_exists(file), "a video quality goes in the bin: " + Bin.last_error)
	var item := _item("Nuit")
	check(item.get("kind") == Bin.QUALITY and item.from == "Essai › Portable" and FileAccess.get_file_as_bytes(Bin.place_of(item.id).path_join("Nuit.json")) == bytes, "known, byte for byte: " + str(item))
	check(DirAccess.dir_exists_absolute(file.get_base_dir()), "its folder stays")

# Ce qui ne peut pas y aller reste à sa place, et c'est dit.
func _refused() -> void:
	_bench()
	var folder := _save("Racine", 1)
	var main := Instances.common
	check(not Bin.put_save(main, main.path_join(Bin.SAVES + "/1/1"), {}) and Bin.last_error == Bin.NOT_HERE, "not from the main game")
	check(not Bin.put_save(data, _folder_of("Racine"), _info("Racine")) and DirAccess.dir_exists_absolute(_folder_of("Racine")), "never a world itself")
	check(not Bin.put_brush(main, _brush("A")) and not Bin.put_quality(main, main.path_join("parametres/video/qualites/A.json"), {}), "neither a brush nor a quality of the main game")
	# La Poubelle ne s'ouvre pas : un fichier a pris son nom.
	DirAccess.make_dir_recursive_absolute(Bin.game_folder().get_base_dir())
	_write(Bin.game_folder(), "")
	check(not Bin.put_save(data, folder, _info("Racine")) and Bin.last_error == Bin.NO_ROOM and DirAccess.dir_exists_absolute(folder), "it cannot be written: the save stays: " + Bin.last_error)
	check(not Bin.put_brush(data, _brush("A")) and Bin.last_error == Bin.NO_ROOM, "the brush too")
	DirAccess.remove_absolute(Bin.game_folder())
	if windows:
		var held := FileAccess.open(folder.path_join("joueur.json"), FileAccess.READ)
		check(not Bin.put_save(data, folder, _info("Racine")) and Bin.last_error == Bin.USED % "Racine" and DirAccess.dir_exists_absolute(folder), "a file is held: the save stays")
		held.close()
		check(Bin.items().is_empty() and _names(Bin.game_folder()).is_empty(), "and nothing is left in the bin")
	check(Bin.put_save(data, folder, _info("Racine")), "then it goes")
	# Un bureau rangé autrement par une version plus récente : rien n'y va.
	_write(Instances.bureau().path_join(Instances.BUREAU_NOTE), JSON.stringify({Instances.BUREAU_KEY: 99}))
	check(not Bin.put_brush(data, _brush("A")) and Bin.last_error == Instances.BUREAU_TOO_NEW, "a desk laid out by a newer version: nothing goes in")

# Coupé n'importe où : la note d'abord, et le disque dit où est la chose.
func _cut() -> void:
	_bench()
	var folder := _save("Voisin", 2)
	check(Bin.put_save(data, folder, _info("Voisin")), "a save in the bin")
	var item := _item("Voisin")
	var place_of := Bin.place_of(item.id)
	_edit(place_of.path_join(Bin.NOTE), func(note: Dictionary) -> void: note.etat = Bin.COMING)
	Bin.tidy()
	check(_read(place_of.path_join(Bin.NOTE)).etat == Bin.THERE and _item("Voisin").kind == Bin.SAVE, "cut once it was there: it is there")
	# La note seule : la chose n'est jamais partie.
	var alone := Bin.game_folder().path_join("9")
	DirAccess.make_dir_recursive_absolute(alone)
	Folders.write(alone.path_join(Bin.NOTE), {"format": 1, "genre": Bin.SAVE, "nom": "X", "dossier": "X", "date": Bin._now(), "etat": Bin.COMING, "cle": "a"})
	DirAccess.make_dir_recursive_absolute(Bin.game_folder().path_join("10"))
	Bin.tidy()
	check(_names(Bin.game_folder()) == ["1"], "cut before: the number is given back: " + str(_names(Bin.game_folder())))

# Au bout des jours : annoncée, puis effacée un autre jour, à une autre ouverture. Un pinceau attend un OrbMeka Bureau qui le montre.
func _days_of_saves() -> void:
	_bench()
	Bin.put_save(data, _save("Plage", 1), _info("Plage"))
	Bin.put_brush(data, _brush("Couloir"))
	Bin.clock = 59 * DAY
	_open_again()
	check(Bin.items().size() == 2 and not _item("Plage").announced, "59 days: nothing")
	Bin.clock = 61 * DAY
	_open_again()
	check(_item("Plage").announced and not _item("Couloir").announced, "61 days: the save is announced, the brush waits")
	Bin.clock = 63 * DAY
	Bin.tidy()
	check(not _item("Plage").is_empty(), "never erased by the program that announced it")
	Bin.clock = 61 * DAY + DAY / 2
	_open_again()
	check(not _item("Plage").is_empty(), "the same day, another start: it is still there")
	Bin.clock = 63 * DAY
	_open_again()
	check(_item("Plage").is_empty() and _names(Bin.game_folder()) == ["2"], "another day, another start: gone, and nothing else")
	Bin.clock = 400 * DAY
	_open_again()
	_open_again()
	check(not _item("Couloir").is_empty() and not _item("Couloir").announced, "the brush waits as long as it takes")
	Desk.forced = true
	_open_again()
	check(_item("Couloir").announced, "the desk that shows it announces it")
	Bin.clock = 402 * DAY
	_open_again()
	check(_item("Couloir").is_empty(), "then erases it")
	Desk.forced = null
	clean(_compare(_state(), before), "the worlds did not change")
	# « Jamais ».
	Bin.put_save(data, _save("Plage", 1), _info("Plage"))
	Bin.set_days(0)
	Bin.clock = 4000 * DAY
	_open_again()
	_open_again()
	check(not _item("Plage").is_empty() and _item("Plage").days_left == -1, "« Jamais »: it stays")

# Beaucoup de pinceaux : le plus ancien ne part que si la question l'a nommé.
func _too_many() -> void:
	_bench()
	var words := "Il reste dans la Poubelle. La version 0.3 d'OrbMeka Bureau ne sait pas encore le montrer."
	check(Bin.question(Bin.BRUSH) == words, "the question: " + Bin.question(Bin.BRUSH))
	check(Bin.question(Bin.QUALITY) == words.replace("Il reste", "Elle reste").replace("encore le", "encore la"), Bin.question(Bin.QUALITY))
	check(Bin.question(Bin.SAVE) == "Elle reste dans la Poubelle, effacée après 60 jours. La version 0.3 d'OrbMeka Bureau ne sait pas encore la montrer.", Bin.question(Bin.SAVE))
	check(Bin.question(Bin.SAVE, 3).begins_with("Elles restent dans la Poubelle, effacées après 60 jours.") and Bin.question(Bin.SAVE, 3).ends_with("encore les montrer."), Bin.question(Bin.SAVE, 3))
	Bin.put_brush(data, _brush("Modèle"))
	var note := _read(_note_of(_item("Modèle")))
	for number in range(2, Bin.SMALL_MOST + 1):
		var folder := Bin.game_folder().path_join(str(number))
		note.merge({"nom": "Vieux %d" % number, "date": Bin._now() - number, "cle": str(number)}, true)
		Folders.write(folder.path_join(Bin.NOTE), note)
		Folders.write(folder.path_join(note.dossier), {"forme": Brush.BOX})
	check(Bin.put_brush(data, _brush("Sans question")) and Bin.items().size() == Bin.SMALL_MOST + 1, "nothing was said: nothing is erased")
	var asked := Bin.question(Bin.BRUSH)
	check(asked.ends_with(" Il y en a déjà 200 : « Vieux 200 », le plus ancien, sera effacé pour toujours."), asked)
	check(Bin.put_brush(data, _brush("Avec question")) and _item("Vieux 200").is_empty() and not _item("Avec question").is_empty() and Bin.items().size() == Bin.SMALL_MOST + 1, "only the one the question named is erased")
	check(Bin.put_brush(data, _brush("Encore")) and not _item("Vieux 199").is_empty(), "once only")
	check(Bin.question(Bin.SAVE).ends_with("encore la montrer."), "saves are not counted with them")
	Bin.set_days(0)
	check(Bin.question(Bin.SAVE).begins_with("Elle reste dans la Poubelle. "), "« Jamais »: no days said")

# Une note perdue, un genre d'une version plus récente, quelque chose glissé à côté.
func _by_hand_too() -> void:
	_bench()
	Bin.put_save(data, _save("Plage", 1), _info("Plage"))
	Bin.put_brush(data, _brush("Couloir"))
	for name: String in ["Plage", "Couloir"]:
		DirAccess.remove_absolute(_note_of(_item(name)))
	var kinds := {}
	for item: Dictionary in Bin.items():
		kinds[item.kind] = [item.name, item.damaged, item.days_left]
	check(kinds == {Bin.SAVE: ["Plage", true, -1], Bin.BRUSH: ["Couloir", true, -1]}, "without their notes: still a save, never a world, and a brush; never erased alone: " + str(kinds))
	var later := Bin.game_folder().path_join("7")
	_write(later.path_join("truc.bin"), "x")
	Folders.write(later.path_join(Bin.NOTE), {"format": 1, "genre": "musique", "nom": "Truc", "dossier": "truc.bin", "date": Bin._now() - 100 * DAY, "etat": Bin.THERE, "cle": "b"})
	Bin.clock = 500 * DAY
	_open_again()
	Bin.clock = 502 * DAY
	_open_again()
	check(FileAccess.file_exists(later.path_join("truc.bin")) and Bin.items().size() == 3, "a kind this version does not know: never erased alone")
	check(Bin.erase_all() == false and Bin.items().size() == 1, "« Tout vider » leaves it too: " + Bin.last_error)
	clean(_compare(_state(), before), "the worlds did not change")
