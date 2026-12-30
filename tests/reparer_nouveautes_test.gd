extends "res://tests/reparer_test.gd"
# 0.1.4 : « Réparer » (le prochain OrbMeka Bureau) devant les nouveaux fichiers du jeu : qualités vidéo (#488), temps.json (#456), sauvegardes de partie (#196), inventaire repris
# (#260), place de la fenêtre (#507), et ce que le jeu met à la Poubelle (#521). Aucun n'est dit perdu, abîmé ou en trop ; aucun n'est touché, même abîmé : le jeu s'en occupe.
# Le même essai avec le vrai OrbMeka Bureau 0.3 : tools/essais_versions (partie 11).
const Bin = preload("res://scripts/launcher/trash_bin.gd")
const QUALITY := "parametres/video/qualites/Portable/Le soir/Nuit.json"

func _parts() -> Array:
	return [_all_new, _broken_new, _lost_new, _quality_beside]

# Dans l'instance aux vrais dossiers, ce que la 0.1.4 y écrit.
func _grow() -> void:
	for name: String in ["Un", "Deux", "Trois", "Quatre"]:
		var world := _world(tidy, name)
		_write(world.path_join("temps.json"), JSON.stringify({"format": 1, "heure": 9.5, "jour": 3, "heure_normale": 9.5, "jour_normal": 3, "temps_decale": 0.0, "premier_jour_long": true, "jour_fige": false, "heure_figee": false}))
	_write(_world(tidy, "Un").path_join("inventaire-repris.json"), JSON.stringify({"format": 1, "inventaire": [{"objet": "baton", "nombre": 3}]}))
	_write(_world(tidy, "Un").path_join("objets-inconnus.json"), JSON.stringify({"format": 1, "objets": [{"objet": "aimant"}]}))
	_write(tidy.path_join(QUALITY), JSON.stringify({"version": 1, "nom": "Nuit", "reglages": {"ombres": 1}}))
	# Un nom de fichier de réglages, et un dossier vide.
	_write(tidy.path_join("parametres/video/qualites/video.json"), JSON.stringify({"version": 1, "nom": "video", "reglages": {}}))
	_make(tidy.path_join("parametres/video/qualites/Vide"))
	var menus := _settings_file(tidy, tidy, "menus.json")
	var data: Dictionary = _json(menus)
	data.fenetre = {"taille": [1280, 720], "place": [40, 60], "ecran": 0, "agrandie": false}
	_write(menus, JSON.stringify(data, "\t"))
	# Les sauvegardes de partie : une liste et des morceaux ; l'une est refaite en entier, juste avant d'aller à la Poubelle.
	var saves := tidy.path_join(Bin.SAVES).path_join(ids[tidy]["Un"])
	for number: String in ["1", "2"]:
		_write(saves.path_join(number).path_join("sauvegarde.json"), "{\"fichiers\": {\"monde.json\": \"abc\"}}")
	_write(saves.path_join("contenu/abc"), FileAccess.get_file_as_string(_world(tidy, "Un").path_join("monde.json")))
	_copy_folder(_world(tidy, "Un"), saves.path_join("2"))
	# La Poubelle, à côté de son dossier d'avant.
	var data_folder := Instances.data_of(tidy, true)
	check(Bin.put_brush(data_folder, {"forme": "pave", "nom": "Couloir"}, "Mines"), "a brush in the bin: " + Bin.last_error)
	_copy_folder(_world(tidy, "Deux"), saves.path_join("3"))
	check(Bin.put_save(data_folder, data_folder.path_join(Bin.SAVES).path_join(ids[tidy]["Un"]).path_join("3"), {"monde": "D Un", "id": ids[tidy]["Un"]}), "a save in the bin: " + Bin.last_error)

func _all_new() -> void:
	_grow()
	_look("the new files", [])

const ODD := ["temps.json", "inventaire-repris.json", "objets-inconnus.json"]

# Abîmés, coupés, ou un reste à côté : ni dits, ni touchés.
func _broken_new() -> void:
	for how: String in ["half", "zeros", "empty", "good + cut tmp", "tmp"]:
		_grow()
		var saves := tidy.path_join(Bin.SAVES).path_join(ids[tidy]["Un"])
		var files := ODD.map(func(name: String) -> String: return _world(tidy, "Un").path_join(name)) + [saves.path_join("1/sauvegarde.json"), saves.path_join("contenu/abc"), saves.path_join("2/monde.json")]
		if how != "tmp":
			files.append(tidy.path_join(QUALITY))
		for file: String in files:
			_break(file, how)
		_look("the new files, %s" % how, [])
		_reset()

func _lost_new() -> void:
	_grow()
	# Une copie de sécurité les a encore : ils ne sont pas dits perdus.
	for home: String in Folders.names_in(Folders.copies_root(tidy)):
		for copy: String in Folders.names_in(Folders.copies_root(tidy).path_join(home)):
			for name: String in ODD:
				_write(Folders.copies_root(tidy).path_join(home).path_join(copy).path_join(name), "{\"format\": 1}")
	for name: String in ODD:
		_erase(_world(tidy, "Un").path_join(name))
	_look("the new files, gone", [])

# Une qualité dont un bon enregistrement attend à côté : elle revient, exactement.
func _quality_beside() -> void:
	for how: String in ["zeros + tmp", "tmp"]:
		_grow()
		var file := tidy.path_join(QUALITY)
		var bytes := FileAccess.get_file_as_bytes(file)
		_break(file, how)
		var found := _look("a quality, %s" % how, ["settings"])
		check(found.size() == 1 and found[0].words.contains("les qualités vidéo"), "said: " + _told(found))
		check(Repair.fix(found).all(func(each: Dictionary) -> bool: return each.done) and FileAccess.get_file_as_bytes(file) == bytes, "it is back, byte for byte")
		_reset()
