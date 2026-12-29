extends SceneTree
# 0.0.8.115 (#315, demande de l'utilisateur : « fichiers bien rangés ») : aucun outil ni test n'écrit à la racine de
# user:// (les sauvegardes du joueur) ; leurs essais vont dans res://.godot/essais/ (tools/essais.gd), effacés à la fin.
# 0.1.3.11 (#506) : ni en vrac dans res://.godot/. Un test écrit dans res://.godot/essais/tests/<test>/, donné et vidé par Essais.du_test("<test>").
# Lecture du code seulement : aucun outil n'est lancé ici.
const Essais = preload("res://tools/essais.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: ", label)
	else:
		failures += 1
		push_error("FAIL: " + label)

# Les lignes de ce code qui nomment un chemin de res://.godot/ hors de essais/, ou le dossier d'un autre test, ou le leur sans le vider d'abord.
func _loose(file: String, code: String) -> Array:
	var found := []
	var own := file.trim_suffix("_test.gd") if file.ends_with("_test.gd") else ""
	var lines := code.split("\n")
	for index in lines.size():
		var line := lines[index].strip_edges()
		if line.begins_with("#"):
			continue
		for piece: String in Array(line.split("res://.godot")).slice(1):
			var inside := piece.trim_prefix("/essais")
			# Après « essais » : la fin du chemin ou un sous-dossier, jamais « essais-2 ».
			if inside == piece or not (inside.begins_with("/") or inside.begins_with("\"") or inside.begins_with("'")):
				found.append("%s:%d" % [file, index + 1])
			elif inside.begins_with("/tests/") and not own.is_empty() and (inside.trim_prefix("/tests/").get_slice("\"", 0).get_slice("/", 0) != own or not code.contains("Essais.du_test(\"%s\")" % own)):
				found.append("%s:%d" % [file, index + 1])
	return found

# Tous les fichiers de code d'un dossier, sous-dossiers compris (tools/essais_versions/…).
func _code_files(folder: String) -> Array:
	var found := []
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() in ["gd", "ps1", "py", "sh"]:
			found.append(folder.path_join(file))
	for sub in DirAccess.get_directories_at(folder):
		found.append_array(_code_files(folder.path_join(sub)))
	return found

func _initialize() -> void:
	# --- Le code : jamais la racine de user:// ---
	var bad := []
	for folder in ["res://tools", "res://tests"]:
		for file in DirAccess.get_files_at(folder):
			if not (file.ends_with(".gd") or file.ends_with(".ps1")) or file == "outils_ranges_test.gd":
				continue
			var lines := FileAccess.get_file_as_string(folder.path_join(file)).split("\n")
			for index in lines.size():
				var line := lines[index].strip_edges()
				if line.begins_with("#"):
					continue
				# Vérifier qu'on est bien dans son dossier d'essai, et s'arrêter sinon : rien n'y est écrit (raccourcis_menu_test).
				line = line.replace("if not (OS.get_user_data_dir().replace(\"\\\\\", \"/\") + \"/\").begins_with(trial + \"/\"):", "")
				# Le dossier des sauvegardes donné en entier (images, fichiers posés à sa racine).
				if line.contains("get_user_data_dir()"):
					bad.append("%s:%d" % [file, index + 1])
				# Lister le dossier du joueur, sans rien y écrire (barriere_test : le monde de test n'y laisse rien).
				line = line.replace("_files(\"user://\")", "")
				# Demander seulement où mène user://, ou le comparer : rien n'y est écrit (mon_jeu_test, poubelle_test).
				line = line.replace("ProjectSettings.globalize_path(\"user://x\").begins_with(", "").replace("ProjectSettings.globalize_path(\"user://worlds.json\").begins_with(", "").replace(".data == \"user://\"", "").replace("== \"user://worlds.json\"", "")
				# Une adresse qui doit être refusée, donnée exprès : rien n'y est écrit, et l'essai le vérifie (bureau_apart_test, sauvegarde_zip_test).
				line = line.replace("for wrong: Array in [[], [\"\"], [\"--retour\"], [trial.path_join(\"absent\")], [\"boîte à part\"], [\"user://\"]", "").replace("[\"user://\", ZipBackup.NOT_THERE]", "")
				# Un chemin user:// : seulement les fichiers du joueur lus pour vérifier leur nom (user://parametres/…).
				var at := line.find("\"user://")
				while at >= 0:
					if not line.substr(at + 1).begins_with("user://parametres/"):
						bad.append("%s:%d" % [file, index + 1])
					at = line.find("\"user://", at + 1)
	check(bad.is_empty(), "no tool or test writes at the root of user:// %s" % str(bad))
	# --- Le code : rien en vrac dans res://.godot/ ---
	var loose := []
	for folder in ["res://tools", "res://tests"]:
		for path: String in _code_files(folder):
			# Ce fichier-ci nomme exprès de mauvais chemins, plus bas ; aucune autre exception.
			if path != "res://tests/outils_ranges_test.gd":
				loose.append_array(_loose(path.get_file(), FileAccess.get_file_as_string(path)))
	check(loose.is_empty(), "no tool or test names a path of res://.godot/ outside essais/ %s" % str(loose))
	var own_path := "\"res://.godot/essais/tests/faux/a.json\""
	check(_loose("faux_test.gd", "\tvar a := \"res://.godot/faux-%d.json\" % 1") == ["faux_test.gd:1"] and _loose("faux.gd", "\n\tvar a := \"res://.godot\"") == ["faux.gd:2"] and _loose("faux.gd", "\"res://.godot/essais-2/a\"") == ["faux.gd:1"], "a loose path is seen")
	check(_loose("faux_test.gd", own_path) == ["faux_test.gd:1"] and _loose("autre_test.gd", "Essais.du_test(\"autre\")\n" + own_path) == ["autre_test.gd:2"], "a test's folder never emptied, or another test's folder, is seen too")
	check(_loose("faux_test.gd", "Essais.du_test(\"faux\")\n" + own_path).is_empty() and _loose("faux.gd", "# \"res://.godot/a\"\n\"res://.godot/essais/outil\"").is_empty(), "the right places are accepted")
	# --- Le dossier d'essai ---
	var path := Essais.dossier("outils-ranges")
	FileAccess.open(path.path_join("a.json"), FileAccess.WRITE).store_string("{}")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.path_join("monde-mondes/zones")))
	FileAccess.open(path.path_join("monde-mondes/zones/z.bin"), FileAccess.WRITE).store_8(1)
	check(path == "res://.godot/essais/outils-ranges" and FileAccess.file_exists(path.path_join("monde-mondes/zones/z.bin")), "a tool's trial folder: res://.godot/essais/<tool>/")
	var again := Essais.dossier("outils-ranges")
	check(again == path and not FileAccess.file_exists(path.path_join("a.json")), "started again: leftovers of a stopped run are wiped first")
	FileAccess.open(path.path_join("b.json"), FileAccess.WRITE).store_string("{}")
	Essais.effacer("outils-ranges")
	check(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(path)), "wiped at the end, sub-folders included")
	Essais.effacer("..")
	Essais.effacer("../essais")
	check(DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(Essais.ROOT)) and DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://.godot")), "never anything outside its own folder")
	var kept := Essais.garder("outils-ranges-garde")
	FileAccess.open(kept.path_join("avant.bin"), FileAccess.WRITE).store_8(1)
	check(FileAccess.file_exists(Essais.garder("outils-ranges-garde").path_join("avant.bin")), "fingerprints kept between runs (before / after)")
	Essais.effacer("outils-ranges-garde")
	# --- Le dossier d'un test (#506) ---
	var own := Essais.du_test("outils_ranges")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(own.path_join("monde/zones")))
	FileAccess.open(own.path_join("monde/zones/z.bin"), FileAccess.WRITE).store_8(1)
	FileAccess.open(own.path_join("a.json"), FileAccess.WRITE).store_string("{}")
	# Un voisin, à côté du dossier du test : jamais touché.
	var tests_folder := own.get_base_dir()
	var neighbour := tests_folder.path_join("outils_ranges-voisin.txt")
	FileAccess.open(neighbour, FileAccess.WRITE).store_string("voisin")
	check(own == "res://.godot/essais/tests/outils_ranges" and FileAccess.file_exists(own.path_join("monde/zones/z.bin")), "a test's folder: res://.godot/essais/tests/<test>/")
	check(Essais.du_test("outils_ranges") == own and DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(own)) and DirAccess.get_files_at(own).is_empty() and DirAccess.get_directories_at(own).is_empty(), "started again: emptied, sub-folders included, and there")
	FileAccess.open(own.path_join("a.json"), FileAccess.WRITE).store_string("{}")
	var refused := ["", " ", ".", ". ", "..", "../tests", "a/b", "/", "a\\b", "..\\essais", "C:", "outils_ranges/..", "vieux-restes"].filter(func(name: String) -> bool: return Essais.du_test(name) != "")
	check(refused.is_empty(), "dangerous names are refused %s" % str(refused))
	check(FileAccess.file_exists(neighbour) and FileAccess.file_exists(own.path_join("a.json")), "nothing outside the test's own folder is touched")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(neighbour))
	check(Essais.captures().replace("\\", "/").ends_with(".godot/essais/captures"), "captures without a folder: res://.godot/essais/captures")
	check(FileAccess.get_file_as_string("res://.gitignore").contains(".godot/"), "the trial folder is never committed")
	# --- La souris de l'utilisateur (sa demande, 29.12) : un essai ne la prend jamais ---
	var taking := RegEx.create_from_string("mouse_mode\\s*=\\s*(Input\\.)?MOUSE_MODE_(CAPTURED|CONFINED)|warp_mouse")
	var takers := _scripts("res://scripts").filter(func(file: String) -> bool: return taking.search(FileAccess.get_file_as_string(file)) != null)
	check(takers == ["res://scripts/player/mouse.gd"], "the pointer is taken in one place only: %s" % str(takers))
	check(get_script() != null and FileAccess.get_file_as_string("res://scripts/player/mouse.gd").contains("Engine.get_main_loop().get_script() == null"), "and never by a trial, launched with --script like this one")
	print("RESULT: %d tidy-tools checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _scripts(folder: String) -> Array:
	var found: Array = Array(DirAccess.get_files_at(folder)).filter(func(file: String) -> bool: return file.ends_with(".gd")).map(func(file: String) -> String: return folder.path_join(file))
	for sub: String in DirAccess.get_directories_at(folder):
		found.append_array(_scripts(folder.path_join(sub)))
	return found
