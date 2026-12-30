extends SceneTree
# OrbMeka Bureau (0.1.3.9, #237) : le deuxième programme du même projet. Il emporte tous les fichiers que ses scripts nomment, et eux seuls ; il reste un seul fichier ;
# ses noms dans la Release ne gênent pas les launchers déjà publiés.
const Files = preload("res://tools/bureau_fichiers.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
# 0.1.3.10 (#447) : ses trois sons, et aucun autre.
const Sounds = preload("res://scripts/launcher/desk_sounds.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const Header = preload("res://scripts/launcher/desk_header.gd")
var checks := 0
var failures := 0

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
	_check_files()
	_check_settings()
	_check_release()
	_check_words()
	_check_notes()
	print("RESULT: %d desk export checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _check_files() -> void:
	var wanted := Array(Files.wanted())
	var listed := Array(Files.listed())
	var missing := wanted.filter(func(path: String) -> bool: return not path in listed)
	var extra := listed.filter(func(path: String) -> bool: return not path in wanted)
	check(missing.is_empty() and extra.is_empty(), "the list is up to date (tools/bureau_fichiers.gd -- --ecrire) ; missing %s, extra %s" % [missing, extra])
	check(listed.has("res://scenes/desk.tscn") and listed.has("res://scripts/launcher/start_screen.gd") and listed.has("res://assets/ui/menus/launcher_panneau_jaune.png"), "its scenes, scripts and images")
	check(not listed.has("res://scenes/main.tscn") and not listed.any(func(path: String) -> bool: return path.contains("/player.gd") or path.ends_with(".glb") or (path.contains("/sounds/") and not path in Sounds.SOUNDS.values())), "nothing of the game")
	# Un « preload » vers un fichier absent empêche tout le script de s'ouvrir.
	var preloads := RegEx.create_from_string("preload\\(\"(res://[^\"]+)\"\\)")
	var broken := []
	for path: String in listed:
		if path.ends_with(".gd"):
			for found: RegExMatch in preloads.search_all(FileAccess.get_file_as_string(path)):
				if not found.get_string(1) in listed:
					broken.append(path.get_file() + " -> " + found.get_string(1))
	check(broken.is_empty(), "every preload is carried: " + str(broken))

func _check_settings() -> void:
	var config := ConfigFile.new()
	check(config.load(Files.PRESETS) == OK, "the presets can be read")
	var section := Files.section(config)
	check(config.get_value(section, "custom_features") == Desk.MARK and config.get_value(section, "export_filter") == "resources" and config.get_value(section, "export_path").get_file() == Desk.PROGRAM, "its preset")
	check(config.get_value("preset.0", "name") == "Windows Desktop" and config.get_value("preset.0", "custom_features") == "" and config.get_value("preset.0", "export_filter") == "all_resources", "the game's own preset has not changed")
	check(config.get_value(section + ".options", "binary_format/embed_pck") == true, "one file")
	var project := ConfigFile.new()
	check(project.load("res://project.godot") == OK, "the project can be read")
	var mark := "." + Desk.MARK
	check(project.get_value("application", "run/main_scene" + mark, "") == "res://scenes/desk.tscn" and project.get_value("application", "run/main_scene") == "res://scenes/first.tscn", "each program has its scene")
	check(project.get_value("rendering", "renderer/rendering_method" + mark, "") == "gl_compatibility", "it draws with OpenGL: no crash at the first start without the DLL")
	check(project.get_value("application", "config/use_custom_user_dir" + mark, false) == true and project.get_value("application", "config/custom_user_dir_name" + mark, "") == "Godot/app_userdata/" + Desk.ENGINE, "its own folder, never the game's")
	check(not project.has_section_key("application", "config/version" + mark), "Launcher.current_version() stays the game's")
	# Demande de l'utilisateur : deux programmes, deux icônes, pour les reconnaître dans la barre des tâches.
	var icon: String = project.get_value("application", "config/icon" + mark, "")
	check(icon != project.get_value("application", "config/icon") and icon == config.get_value(section + ".options", "application/icon") and icon in Files.listed() and ResourceLoader.exists(icon), "its own icon: " + icon)

func _check_release() -> void:
	check(FileAccess.get_file_as_string("res://addons/demarrage_windows/exporter.gd").contains("features.has(\"%s\")" % Desk.MARK), "no DLL beside it")
	var build := FileAccess.get_file_as_string("res://.github/workflows/build.yml")
	check(build.contains("--export-release \"Bureau\"") and build.contains("FILES+=(out/%s \"out/OrbMeka-Bureau-$DESK.zip\")" % Desk.PROGRAM), "built and published with each version of the game")
	# Publiée avant ses fichiers, le lien « latest » d'OrbMeka-Bureau.exe (README, notes) ne mènerait à rien pendant l'envoi.
	check(build.contains("gh release create \"$TAG\" \"${FILES[@]}\""), "the release is public only once its files are there")
	var read := RegEx.create_from_string("(?m)^const VERSION := \"([0-9.]*)\"$").search(FileAccess.get_file_as_string("res://scripts/launcher/desk.gd"))
	check(read != null and read.get_string(1) == Desk.VERSION, "build.yml finds its number")
	check(not ("OrbMeka-Bureau-%s.zip" % Desk.VERSION).ends_with("windows.zip"), "older launchers never take it for the game")
	for line: String in build.split("\n"):
		if line.contains("-windows.zip\" OrbMeka.exe"):
			check(not line.contains("Bureau"), "never in the game's zip")

func _check_words() -> void:
	check(Launcher.valid_version(Desk.VERSION) and Desk.APPS.values().all(Launcher.valid_version), "simple numbers")
	check(not Desk.on(), "the game is not the desk")
	Desk.words = PackedStringArray(["--dossier", "C:/Essai à part", "--reparer", "--gardien"])
	check(Desk.given(Desk.SANDBOX) == "C:/Essai à part" and Desk.asked(Desk.REPAIR) and Desk.given(Desk.REPAIR) == "" and Desk.given(Desk.GUARD) == "" and not Desk.asked(Desk.BACK), "the words given to it")
	Desk.words = OS.get_cmdline_user_args()
	var notes := Launcher.entries_from_history(FileAccess.get_file_as_string("res://docs/BUREAU-HISTORIQUE.txt"))
	check(notes.has(Desk.VERSION) and not notes[Desk.VERSION].is_empty(), "its version has its notes")

# 0.1.3.11 (#490) : les notes du jeu d'un côté, celles d'OrbMeka Bureau de l'autre, et chaque application a les siennes, jusqu'à sa version.
func _check_notes() -> void:
	var ids: Array = ["start"] + Desk.APPS.keys()
	check(ids.size() == Header.NAMES.size() and Header.NAMES.has_all(ids), "each application has a name")
	for id: String in ids:
		var notes: RefCounted = Header.AppNotes.new(id)
		var names: Array = notes.notes_of("")
		var numbers := names.map(func(name: String) -> String: return name.trim_prefix(Header.NAMES[id] + " "))
		var sorted := numbers.duplicate()
		sorted.sort_custom(func(a: String, b: String) -> bool: return Launcher.older(b, a))
		check(numbers == sorted and Header.version_of(id) in numbers and names.all(func(name: String) -> bool: return not notes.entry_of(name).points.is_empty()), "« %s » has its own notes, the latest first: %s" % [Header.NAMES[id], ", ".join(names)])
	var game := Launcher.entries_from_history(FileAccess.get_file_as_string(Launcher.LOCAL_HISTORY))
	var of_app := RegEx.create_from_string("^(%s) \\d+(\\.\\d+)+ " % "|".join(Header.NAMES.values()))
	for version: String in game:
		if not Launcher.older(version, "0.1.3.9"):
			var strays: Array = game[version].points.filter(func(point: String) -> bool: return of_app.search(point) != null)
			check(strays.is_empty(), "nothing of an application in the notes of the game %s %s" % [version, strays])
