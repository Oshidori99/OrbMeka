extends SceneTree
# 0.0.8.115 (#315, demande de l'utilisateur : « fichiers bien rangés ») : aucun outil ni test n'écrit à la racine de
# user:// (les sauvegardes du joueur) ; leurs essais vont dans res://.godot/essais/ (tools/essais.gd), effacés à la fin.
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
	check(Essais.captures().replace("\\", "/").ends_with(".godot/essais/captures"), "captures without a folder: res://.godot/essais/captures")
	check(FileAccess.get_file_as_string("res://.gitignore").contains(".godot/"), "the trial folder is never committed")
	print("RESULT: %d tidy-tools checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
