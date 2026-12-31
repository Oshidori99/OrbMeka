extends "res://tests/poubelle_test.gd"
# 0.1.4.1 (#460) : « Mes réglages », plusieurs personnes dans une instance (scripts/menus/people.gd). Quatre buts : les réglages d'aujourd'hui ne bougent jamais, et restent ceux de la
# première personne ; créer, renommer, choisir ou supprimer quelqu'un ne change ni un monde ni les réglages d'un autre ; coupé ou refusé, rien à moitié ; ce qui est supprimé revient
# chez la bonne personne. Devant les vrais programmes : tools/essais_versions (partie 13). Une seule partie : … --script res://tests/mes_reglages_test.gd -- _create
const People = preload("res://scripts/menus/people.gd")
const SettingsFiles = preload("res://scripts/menus/settings_files.gd")
const Brush = preload("res://scripts/player/brush.gd")
const Qualities = preload("res://scripts/menus/video_qualities.gd")
const Place = preload("res://scripts/menus/window_place.gd")
const Repair = preload("res://scripts/launcher/repair.gd")
const Crash = preload("res://scripts/launcher/crash_report.gd")
const Zip = preload("res://scripts/launcher/zip_files.gd")
const VERSION := "0.1.4.1"
var settings := ""

func _initialize() -> void:
	super()
	# Court : le dossier du projet allonge déjà tout.
	PLACE = "mr-%d" % OS.get_process_id()

func _forget_old() -> void:
	for name in _names(Essais.ROOT):
		var started := FileAccess.get_modified_time(Essais.ROOT.path_join(name).path_join(STARTED))
		if name.begins_with("mr-") and started > 0 and Time.get_unix_time_from_system() - started > 3600.0:
			Essais.effacer(name)

func _parts() -> Array:
	return [_nobody_else, _create, _names_of_people, _choose, _damaged_list, _cut, _refused, _too_deep, _not_in_the_old_folder, _remove, _back_person, _brush_of, _quality_of, _on_the_web, _window, _broken, _another_instance, _in_a_report]

# --- Outils ---

# Une instance avec un monde, et tous les réglages de quelqu'un.
func _bench() -> void:
	# Le dossier du projet allonge toutes les adresses d'ici ; la vraie limite : _too_deep.
	People.deepest = 400
	_version(VERSION)
	_add(_tree(), "Plage")
	settings = data.path_join("parametres")
	for file: String in SettingsFiles.PLACES:
		_keep_in(SettingsFiles.PLACES[file], {"de": "moi", "fichier": file})
	_keep_in("generaux/parametres-generaux.json", {"auto_secure_old": "on", "world_shelves": "on", "autosave": "off", "autosave_minutes": 12.0, "hide_old_worlds": "on", "death_items": "keep", "master_volume": 0.3})
	_keep_in("menus/menus.json", {"qualite_conseillee": true, "folded": ["video"], "sortie_son": "Casque", "fenetre": {"x": 10, "y": 60, "largeur": 900, "hauteur": 500}})
	_keep_in("personnage/attributs-du-joueur.json", {"jump_height": 2.5})
	_keep_in("video/qualites/P/N.json", {"version": 1, "nom": "Nuit", "reglages": {"view_distance": 4.0}})
	_keep_in("pinceaux/pinceaux-enregistres/Murs/Couloir.json", {"nom": "Couloir", "forme": "cube"})
	before = _everything(settings)

func _keep_in(place_in: String, words: Dictionary, id := "") -> void:
	_write(People.folder_of(settings, id).path_join(place_in), JSON.stringify(words))

func _said(place_in: String, id := "") -> Dictionary:
	return _read(People.folder_of(settings, id).path_join(place_in))

# Les fichiers de la première personne, sans ceux des autres.
func _mine() -> Dictionary:
	var result := _everything(settings)
	for file: String in result.keys():
		if file.trim_prefix("/").begins_with(People.HOME):
			result.erase(file)
	return result

func _who() -> Array:
	return People.all(settings).map(func(each: Dictionary) -> String: return each.name)

func _add_one(name: String) -> String:
	var id := People.create(settings, name)
	check(People.valid(id) and People.last_error.is_empty(), "« %s » is here: %s" % [name, People.last_error])
	return id

func _zips() -> Array:
	return _names_and_files(Instances.bureau().path_join("sauvegardes").path_join(People.COPIES))

func _names_and_files(folder: String) -> Array:
	return Array(DirAccess.get_files_at(folder)) + _names(folder) if DirAccess.dir_exists_absolute(folder) else []

# --- Les parties ---

func _nobody_else() -> void:
	_bench()
	check(People.offered(settings) and _who() == [People.FIRST_NAME] and People.all(settings)[0].now and People.folder_now(settings) == settings, "alone: the first person, in her files of always")
	check(not DirAccess.dir_exists_absolute(settings.path_join(People.HOME)) and _everything(settings) == before, "looking writes nothing")
	check(SettingsFiles.path_in(settings, "video.json") == settings.path_join("video/affichage-et-qualite.json"), "her files keep their places")

func _create() -> void:
	_bench()
	var world := _state()
	var id := _add_one("  Léa  ")
	check(_who() == [People.FIRST_NAME, "Léa"] and People.now_in(settings).is_empty(), "one more, not chosen yet: " + str(_who()))
	check(_mine() == before, "the first person's files did not change, byte for byte")
	clean(_compare(_state(), world), "neither did the worlds")
	# Ce qu'elle reçoit.
	check(_said("video/affichage-et-qualite.json", id) == _said("video/affichage-et-qualite.json") and _said("video/qualites/P/N.json", id).get("nom") == "Nuit", "she gets the video, with its qualities")
	check(_said("generaux/parametres-generaux.json", id) == {"auto_secure_old": "on", "world_shelves": "on", "autosave": "off", "autosave_minutes": 12.0}, "of the rest, only what acts on the worlds: " + str(_said("generaux/parametres-generaux.json", id)))
	check(_said("menus/menus.json", id) == {"qualite_conseillee": true} and _said("personnage/attributs-du-joueur.json", id) == {"jump_height": 2.5}, "the advice already given for this PC, and the starting attributes")
	for file: String in ["controles/touches-et-souris.json", "personnage/apparence-du-personnage.json", "pinceaux/pinceau-en-cours.json"]:
		check(not FileAccess.file_exists(People.folder_of(settings, id).path_join(file)), "brand new: " + file)
	check(not FileAccess.file_exists(People.folder_of(settings, id).path_join("pinceaux/pinceaux-enregistres/Murs/Couloir.json")), "no brush")
	# Une copie d'abord, une seule fois.
	var made := _zips()
	check(made.size() == 1 and made[0].begins_with("Essai - ") and made[0].ends_with(".zip"), "a zip of today's settings first: " + str(made))
	var zip: String = Instances.bureau().path_join("sauvegardes").path_join(People.COPIES).path_join(made[0])
	check(Zip.same(zip, ProjectSettings.globalize_path(settings), [People.HOME]).is_empty(), "the zip has them all: " + Zip.same(zip, ProjectSettings.globalize_path(settings), [People.HOME]))
	_add_one("Tom")
	check(_who() == [People.FIRST_NAME, "Léa", "Tom"] and _zips().size() == 1, "a third one, no second zip")
	# D'après celle qui est là.
	_keep_in("video/affichage-et-qualite.json", {"de": "Léa"}, id)
	check(People.choose(settings, id) and _said("video/affichage-et-qualite.json", _add_one("Zoé")).get("de") == "Léa", "the video of who is playing, not of the first person")
	check(not _names(settings.path_join(People.HOME)).any(func(name: String) -> bool: return name.begins_with(".")), "no draft left")
	check(SettingsFiles.path_in(People.folder_of(settings, id), "menus.json") == People.folder_of(settings, id).path_join("menus/menus.json"), "her files are tidied by theme")

func _names_of_people() -> void:
	_bench()
	var id := _add_one("Léa")
	for wrong: String in ["", "   ", "\n\t", "a".repeat(21), "léa", " LÉA ", People.FIRST_NAME.to_upper()]:
		check(People.create(settings, wrong).is_empty() and not People.last_error.is_empty() and _who().size() == 2, "refused: « %s », %s" % [wrong.c_escape(), People.last_error])
	for odd: String in ["CON", "..", "a/b\\c", "Élodie & Tom ?", ".caché", "🐱"]:
		_add_one(odd)
	check(_who() == [People.FIRST_NAME, "Léa", "CON", "..", "a/b\\c", "Élodie & Tom ?", ".caché", "🐱"], "any name, as written: " + str(_who()))
	check(_names(settings.path_join(People.HOME)).all(People.valid), "never the name of a folder")
	check(People.rename(settings, id, "Lea") and People.name_of(settings, id) == "Lea" and People.rename(settings, id, "LEA"), "renamed, her own name can only change its capitals")
	check(not People.rename(settings, id, "con") and People.name_of(settings, id) == "LEA", "not somebody else's: " + People.last_error)
	check(People.rename(settings, "", "Camille") and _who()[0] == "Camille" and _mine() == before, "the first one too, and her files do not change")
	check(_read(People.folder_of(settings, id).path_join(People.CARD)).has("creation"), "her card keeps the rest")

func _choose() -> void:
	_bench()
	var id := _add_one("Léa")
	check(People.choose(settings, id) and People.now_in(settings) == id and People.folder_now(settings) == settings.path_join("personnes").path_join(id), "she is the last one used")
	check(People.all(settings).filter(func(each: Dictionary) -> bool: return each.now).size() == 1, "only one is here")
	check(not People.choose(settings, "0123abcd") and People.last_error == People.NOBODY and People.now_in(settings) == id, "nobody there: nothing changes")
	check(People.choose(settings, "") and People.folder_now(settings) == settings and _mine() == before, "back to the first one")
	# Une version d'avant ne touche pas à la liste ; au retour, la même personne.
	People.choose(settings, id)
	_version("0.1.3.11")
	_keep_in("controles/touches-et-souris.json", {"de": "moi", "avant": true})
	_version(VERSION)
	check(People.now_in(settings) == id and _said("controles/touches-et-souris.json").get("avant") == true, "after an older version: still her, and the first person's changes are kept")

func _damaged_list() -> void:
	_bench()
	var id := _add_one("Léa")
	People.choose(settings, id)
	var list := settings.path_join(People.HOME).path_join(People.LIST)
	var good := FileAccess.get_file_as_string(list)
	for wrong: String in ["", "{", "[]", "5", "{\"derniere\": 5}", "{\"derniere\": \"../..\"}", "{\"derniere\": \"ffffffff\"}", "{\"derniere\": null, \"premiere\": []}"]:
		_write(list, wrong)
		check(People.folder_now(settings) == settings and _who() == [People.FIRST_NAME, "Léa"], "damaged list (%s): the first one opens, the others are still found" % wrong)
		check(People.choose(settings, id) and People.now_in(settings) == id, "and it can be chosen again")
	DirAccess.remove_absolute(list)
	check(_who().size() == 2 and People.now_in(settings).is_empty(), "no list at all: the same")
	# Coupé juste avant que le nouveau prenne sa place.
	_write(list + ".tmp", good)
	check(People.now_in(settings) == id, "cut while writing: the one beside is read")
	DirAccess.remove_absolute(list + ".tmp")
	_write(People.folder_of(settings, id).path_join(People.CARD), "{\"nom")
	check(_who() == [People.FIRST_NAME, People.NAMELESS] and People.rename(settings, id, "Léa") and _who()[1] == "Léa", "a damaged card: still there, and named again")
	# Une version plus récente.
	_write(list, JSON.stringify({"version": 2, "derniere": id, "premiere": "Moi", "plus_tard": 1}))
	var bytes := FileAccess.get_file_as_bytes(list)
	check(People.now_in(settings) == id and not People.choose(settings, "") and People.last_error == People.TOO_NEW and People.create(settings, "Tom").is_empty() and not People.rename(settings, "", "A") and not People.remove(settings, id)
		and FileAccess.get_file_as_bytes(list) == bytes, "a list of a later version: read, never rewritten")
	_write(list, JSON.stringify({"version": 1, "derniere": id, "plus_tard": {"a": 1.5}}))
	People.choose(settings, "")
	check(_read(list).get("plus_tard") == {"a": 1.5}, "what it does not know stays")

# Un brouillon, un effacement pas fini : jamais une personne ; un dossier vide non plus, ni un nom qui n'est pas un numéro.
func _cut() -> void:
	_bench()
	var home := settings.path_join(People.HOME)
	_write(home.path_join(".n-0123abcd/personne.json"), "{\"nom\": \"Coupée\"}")
	_write(home.path_join(".x-0123abcd/video/affichage-et-qualite.json"), "{}")
	_write(home.path_join("à moi/lisez.txt"), "du joueur")
	DirAccess.make_dir_recursive_absolute(home.path_join("89abcdef"))
	check(_who() == [People.FIRST_NAME], "cut half way: nobody more")
	var id := _add_one("Léa")
	var left := _names(home)
	left.sort()
	var wanted := ["89abcdef", id, "à moi"]
	wanted.sort()
	check(left == wanted and FileAccess.file_exists(home.path_join("à moi/lisez.txt")), "the next creation sweeps them, and nothing of the player's: " + str(left))

# Un fichier tenu : dit, et rien à moitié.
func _refused() -> void:
	if not windows:
		print("    Windows seulement")
		return
	_bench()
	var id := _add_one("Léa")
	var world := _everything(settings)
	# Rien ne peut s'écrire à cette place.
	var draft := settings.path_join(People.HOME).path_join(People.LIST)
	DirAccess.make_dir_recursive_absolute(draft + ".tmp")
	check(not People.choose(settings, id) and not People.last_error.is_empty() and People.now_in(settings).is_empty(), "the list cannot be written: she is not chosen: " + People.last_error)
	DirAccess.remove_absolute(draft + ".tmp")
	check(_everything(settings) == world, "and nothing changed")
	# Le zip d'avant ne se fait pas : personne n'est créé.
	_fresh()
	_bench()
	_write(Instances.bureau().path_join("sauvegardes").path_join(People.COPIES), "un fichier à la place du dossier")
	check(People.create(settings, "Tom").is_empty() and People.last_error.contains("copiés d'abord") and _everything(settings) == before, "no copy first, nobody more: " + People.last_error)

func _too_deep() -> void:
	_bench()
	var longest: int = [People._real(settings), settings].map(func(each: String) -> int: return each.path_join("personnes/0123abcd").path_join(People.LONGEST).length()).max()
	People.deepest = longest - 1
	check(People.create(settings, "Léa").is_empty() and People.last_error == People.TOO_DEEP and _everything(settings) == before and _zips().is_empty(), "one letter too many, in the real address or the link's: refused, nothing written")
	People.deepest = longest
	_add_one("Léa")
	check(People._real(settings) == path.path_join("parametres"), "and it is known: " + People._real(settings))

func _not_in_the_old_folder() -> void:
	_bench()
	var old := Instances.common.path_join("parametres")
	_write(old.path_join("video.json"), "{}")
	_write(old.path_join("personnes/0123abcd/personne.json"), "{\"nom\": \"Léa\"}")
	_write(old.path_join("personnes/personnes.json"), "{\"derniere\": \"0123abcd\"}")
	var all := _everything(Instances.common)
	check(not People.offered(old) and People.folder_now(old) == old and People.all(old).size() == 1 and People.create(old, "Tom").is_empty() and not People.choose(old, "0123abcd") and not People.remove(old, "0123abcd")
		and _everything(Instances.common) == all, "OrbMeka, the old folder: nothing is offered, read or written")

func _remove() -> void:
	_bench()
	var id := _add_one("Léa")
	_keep_in("pinceaux/pinceaux-enregistres/Toit.json", {"nom": "Toit", "forme": "cube"}, id)
	var hers := _everything(People.folder_of(settings, id))
	check(not People.remove(settings, "") and People.last_error == People.STAYS, "never the first one")
	People.choose(settings, id)
	check(not People.remove(settings, id) and People.last_error.contains("Léa") and _everything(People.folder_of(settings, id)) == hers, "never who is playing: " + People.last_error)
	People.choose(settings, "")
	check(People.question(settings).contains("reste dans la Poubelle"), "the question: " + People.question(settings).c_escape())
	var world := _state()
	check(People.remove(settings, id) and _who() == [People.FIRST_NAME] and _mine() == before, "removed: " + People.last_error)
	clean(_compare(_state(), world), "the worlds do not change")
	var item := _item("Léa")
	check(item.get("kind") == Bin.PERSON and item.from == "Essai" and not item.damaged and _everything(Bin.place_of(item.id).path_join(id)) == hers, "in the bin, byte for byte: " + str(item))
	check(_bin_names().is_empty(), "nothing where OrbMeka Bureau 0.3 looks")
	Bin.clock = 90 * DAY
	_open_again()
	Bin.clock = 95 * DAY
	_open_again()
	check(not _item("Léa").is_empty(), "the game never erases her by itself: the bureau 0.3 could not have said so")
	Desk.forced = true
	_open_again()
	Bin.clock = 97 * DAY
	_open_again()
	Desk.forced = null
	check(_item("Léa").is_empty(), "a bureau that shows her does, once said")

func _back_person() -> void:
	_bench()
	var id := _add_one("Léa")
	_keep_in("controles/touches-et-souris.json", {"de": "Léa"}, id)
	var hers := _everything(People.folder_of(settings, id))
	People.remove(settings, id)
	_version("0.1.4")
	check(_return(_item("Léa")).is_empty() and Bin.last_error.contains("0.1.4.1") and not _item("Léa").is_empty(), "a version that does not know her: refused, still there")
	_version(VERSION)
	check(_return(_item("Léa")).ends_with("/parametres/personnes/" + id) and _everything(People.folder_of(settings, id)) == hers and _who() == [People.FIRST_NAME, "Léa"], "she is back, byte for byte")
	check(_item("Léa").is_empty() and Bin.items().is_empty(), "and no longer in the bin")
	# Son nom et son numéro sont pris depuis.
	People.remove(settings, id)
	_copy_all(settings.path_join("personnes"), settings.path_join("personnes"))
	_write(People.folder_of(settings, id).path_join(People.CARD), "{\"nom\": \"Léa\"}")
	check(not _return(_item("Léa")).is_empty() and _who().size() == 3 and "Léa (2)" in _who(), "her name and number are taken: another number, « Léa (2) »: " + str(_who()))
	# Sans sa note.
	var other: String = People.all(settings).filter(func(each: Dictionary) -> bool: return each.name == "Léa (2)")[0].id
	People.remove(settings, other)
	DirAccess.remove_absolute(_note_of(_item("Léa (2)")))
	check(_item("Léa (2)").get("kind") == Bin.PERSON and _item("Léa (2)").damaged, "without its note: her card still says who she is")

func _brush_of() -> void:
	_bench()
	var id := _add_one("Léa")
	var made := {"nom": "Toit", "forme": Brush.BOX, "tailles": {Brush.BOX: {"largeur": 4, "hauteur": 2, "profondeur": 1}}}
	# Comme dans le jeu, chez Léa, puis chez la première.
	for who: String in [id, ""]:
		var gestures := Brush.new()
		gestures.open(SettingsFiles.path_in(People.folder_of(settings, who), SettingsFiles.BRUSHES))
		check(gestures._data().trim_suffix("/") == data.trim_suffix("/") and gestures._bin() != null and gestures.question() == Bin.question(Bin.BRUSH), "the bin takes the brushes of « %s »" % People.name_of(settings, who))
	check(Bin.put_brush(data, made, "", id) and _item("Toit").from == "Essai › Léa", "a brush of hers: " + str(_item("Toit").get("from")))
	var mine := _mine()
	check(not _return(_item("Toit")).is_empty() and FileAccess.file_exists(People.folder_of(settings, id).path_join("pinceaux/pinceaux-enregistres/Toit.json")) and _mine() == mine, "back to her, not to the first one")
	check(Bin.landed.person == "Léa", "and it is said")
	Bin.put_brush(data, made.merged({"nom": "Sol"}, true), "", "")
	check(_item("Sol").from == "Essai" and not _return(_item("Sol")).is_empty() and Bin.landed.person == People.FIRST_NAME and not FileAccess.file_exists(People.folder_of(settings, id).path_join("pinceaux/pinceaux-enregistres/Sol.json")), "the first one's: back to her")
	# Elle est partie depuis.
	Bin.put_brush(data, made.merged({"nom": "Tour"}, true), "", id)
	People.remove(settings, id)
	check(not _return(_item("Tour")).is_empty() and FileAccess.file_exists(settings.path_join("pinceaux/pinceaux-enregistres/Tour.json")) and Bin.landed.person.is_empty(), "she left since: to the first one, never lost")

func _quality_of() -> void:
	_bench()
	var id := _add_one("Léa")
	var file := People.folder_of(settings, id).path_join("video/qualites/P/N.json")
	var bytes := FileAccess.get_file_as_bytes(file)
	check(Bin.put_quality(data, file, {"nom": "Nuit", "dossier": "P"}) and _item("Nuit").from == "Essai › Léa › P" and not FileAccess.file_exists(file), "a quality of hers: " + str(_item("Nuit").get("from")))
	# Dans son dossier « P », ou à côté si l'adresse du projet est trop longue.
	var back := _return(_item("Nuit"))
	check(back.begins_with(path + "/parametres/personnes/%s/video/qualites/" % id) and FileAccess.get_file_as_bytes(back) == bytes and _mine() == before and Bin.landed.person == "Léa", "back to her: " + back.trim_prefix(path))

# Pas d'instance, ni de Poubelle : pareil, et supprimer est pour de bon.
func _on_the_web() -> void:
	People.web = true
	settings = place.path_join("web/parametres")
	for file: String in ["video.json", "parametres-generaux.json", "controles.json"]:
		_write(settings.path_join(file), JSON.stringify({"de": "moi", "autosave": "on"}))
	before = _everything(settings)
	var id := _add_one("Léa")
	check(_mine() == before and _said("video/affichage-et-qualite.json", id).get("de") == "moi" and _said("generaux/parametres-generaux.json", id) == {"autosave": "on"}, "her files by theme, the first one's as they were")
	check(People.choose(settings, id) and People.folder_now(settings) == People.folder_of(settings, id) and People.choose(settings, ""), "chosen, and back")
	check(People.question(settings) == People.FOR_GOOD, "for good: said")
	check(People.remove(settings, id) and _who().size() == 1 and _names(settings.path_join(People.HOME)).is_empty() and _mine() == before, "gone for good, and only her")
	People.web = false

# La fenêtre se remet à la place de la dernière personne, avant tout le reste (window_place.gd).
func _window() -> void:
	_bench()
	var id := _add_one("Léa")
	var window := Window.new()
	window.visible = false
	root.add_child(window)
	var screens := [Rect2i(0, 0, 1920, 1040)]
	var opened := func() -> Rect2i:
		window.mode = Window.MODE_WINDOWED
		window.position = Vector2i(320, 176)
		window.size = Vector2i(1280, 720)
		Place.early(window, settings, screens)
		return Rect2i(window.position, window.size)
	check(opened.call() == Rect2i(10, 60, 900, 500), "the first one's place: " + str(opened.call()))
	People.choose(settings, id)
	check(opened.call() == Rect2i(320, 176, 1280, 720), "Léa has none yet: as the engine opens it")
	_keep_in("menus/menus.json", {"fenetre": {"x": 200, "y": 300, "largeur": 1000, "hauteur": 600}}, id)
	check(opened.call() == Rect2i(200, 300, 1000, 600), "then hers: " + str(opened.call()))
	check(Place.PEOPLE_HOME == People.HOME, "the same folder's name in both scripts")
	window.free()

func _broken() -> void:
	_bench()
	Instances.here = ""
	var id := _add_one("Léa")
	_keep_in("controles/touches-et-souris.json", {"a": 1, "b": 2}, id)
	var ours := func() -> Array: return Repair.look().filter(func(each: Dictionary) -> bool: return each.path == path and each.id.contains("|settings|"))
	check(ours.call().is_empty(), "nothing to repair: " + str(ours.call().map(func(each: Dictionary) -> String: return each.words)))
	var file := People.folder_of(settings, id).path_join("controles/touches-et-souris.json")
	_write(file, "{\"a\": 1, \"b")
	var mine := _mine()
	var found: Array = ours.call()
	print("   ", found.map(func(each: Dictionary) -> String: return each.words + " → " + each.why))
	check(found.size() == 1 and found[0].words.contains("« Léa »") and found[0].words.contains("les touches"), "her damaged keys are seen, and it says whose")
	_version(Launcher.current_version())
	Repair.fix(ours.call())
	check(_read(file).get("a") == 1.0 and _mine() == mine and ours.call().is_empty(), "repaired, only hers")

# Une instance faite d'après celle-ci : les personnes suivent.
func _another_instance() -> void:
	_bench()
	var id := _add_one("Léa")
	People.choose(settings, id)
	var all := _everything(settings)
	var other := Instances.create("", "Autre", VERSION, path)
	check(not other.is_empty() and _everything(other.path_join("parametres/personnes")) == _everything(settings.path_join("personnes")), "every person follows: " + Instances.last_error)
	check(_everything(settings) == all, "the original does not change")
	check(People.now_in(other.path_join("parametres")) == id and _read(other.path_join("parametres/controles/touches-et-souris.json")).get("de") == "moi", "the same last one, and the first one's files")
	check(not DirAccess.dir_exists_absolute(Instances.create("", "Neuve", VERSION, Instances.FRESH).path_join("parametres/personnes")), "a fresh one: nobody")

# Un rapport de plantage ne dit aucun nom.
func _in_a_report() -> void:
	_bench()
	var id := _add_one("Élodie")
	_keep_in("pinceaux/pinceaux-enregistres/Chez Mamie/Toit.json", {"nom": "Toit", "forme": "cube"}, id)
	_keep_in("video/qualites/Salon/Le soir.json", {"version": 1, "nom": "Le soir", "reglages": {}}, id)
	var names: Array = Crash._names("")
	check(["Élodie", "Chez Mamie", "Salon", "Le soir"].all(func(name: String) -> bool: return name in names) and not People.FIRST_NAME in names, "all of them are hidden from a crash report: " + str(names))
