extends SceneTree
# OrbMeka Bureau publié tout seul, sans nouvelle version du jeu (0.1.3.11) : .github/workflows/bureau.yml met ses fichiers dans la Release « Latest » du jeu. Ici : ce que
# les bureaux et le launcher y lisent, même pendant l'envoi, et ce que les trois Actions doivent garder pareil. L'envoi lui-même : tools/publier_bureau_essai.py.
const Versions = preload("res://scripts/launcher/desk_versions.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const Launcher = preload("res://scripts/menus/launcher.gd")
const WORKFLOWS := "res://.github/workflows/%s.yml"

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
	_check_readers()
	_check_workflows()
	print("RESULT: %d desk alone checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func release(tag: String, names: Array) -> Dictionary:
	return {"tag_name": tag, "draft": false, "assets": names.map(func(name: String) -> Dictionary:
		return {"name": name, "size": 9, "digest": "sha256:%s/%s" % [tag, name], "browser_download_url": "https://github.com/%s/releases/download/%s/%s" % [Launcher.REPO, tag, name]})}

func _check_readers() -> void:
	var game := ["OrbMeka-0.1.3.10-web.zip", "OrbMeka-0.1.3.10-windows.zip", "OrbMeka-Bureau-0.2.zip"]
	var older := release("v0.1.3.9", ["OrbMeka-0.1.3.9-windows.zip", "OrbMeka-Bureau-0.1.zip", Desk.PROGRAM])
	# Pendant l'envoi : le lien du README ne mène à rien une seconde, mais les bureaux et les launchers, eux, ont tout.
	for added: Array in [["OrbMeka-Bureau-0.3.zip", Desk.PROGRAM], ["OrbMeka-Bureau-0.3.zip", "OrbMeka-Bureau-ancien.exe", "OrbMeka-Bureau-en-cours.exe"]]:
		var answer := [release("v0.1.3.10", game + added), older]
		var found := {}
		Versions.read_releases(answer, found)
		check(found.keys().size() == 3 and found.has_all(["0.1", "0.2", "0.3"]) and found["0.3"].url.ends_with("/v0.1.3.10/OrbMeka-Bureau-0.3.zip") and found["0.2"].digest.ends_with("OrbMeka-Bureau-0.2.zip"), "two desks in the same Release: each its own zip %s" % str(added))
		var text := JSON.stringify(answer)
		var list := Launcher.build_list(Launcher.tags_from_api(text), {}).map(func(item: Dictionary) -> String: return item.version)
		check(list == ["0.1.3.10", "0.1.3.9"] and Launcher.digests_from_api(text)["0.1.3.10"].ends_with("OrbMeka-0.1.3.10-windows.zip"), "the launcher sees the same versions of the game, with their own zips")
	# Le nouveau numéro, publié avant ses notes, ou l'inverse : rien ne casse.
	check(Launcher.build_list(["bureau-0.3", "v0.1.3.10"], {}).size() == 1, "a tag of the desk is never a version of the game")

func text_of(name: String) -> String:
	return FileAccess.get_file_as_string(WORKFLOWS % name).replace("\r", "")

func lines_with(text: String, words: Array) -> Array:
	return Array(text.split("\n")).map(func(line: String) -> String: return line.strip_edges()).filter(func(line: String) -> bool: return words.any(func(word: String) -> bool: return line.begins_with(word)))

func _check_workflows() -> void:
	var alone := text_of("bureau")
	var build := text_of("build")
	check(alone.contains("tags: [\"bureau-*\"]") and build.contains("tags: [\"v*\"]") and not alone.contains("branches:"), "each tag starts only its own Action")
	var same := ["GODOT_VERSION:", "GODOT_SHA512:", "TEMPLATES_SHA512:", "key: godot-", "uses: actions/checkout@", "uses: actions/cache@"]
	var wanted := {}
	for name: String in ["build", "dev", "bureau"]:
		for line: String in lines_with(text_of(name), same):
			wanted[line] = true
	check(wanted.size() == same.size(), "the same Godot, checked the same way, in the three Actions: %d lines" % wanted.size())
	check(not alone.contains("secrets.") and not alone.to_lower().contains("butler") and lines_with(alone, ["contents:", "actions:", "packages:", "id-token:"]) == ["contents: write"], "no secret, and only what a Release needs")
	# Une valeur du tag écrite dans une commande par GitHub deviendrait du code.
	for name: String in ["build", "bureau"]:
		var inside := false
		var bad := []
		for line: String in text_of(name).split("\n"):
			if line.strip_edges().begins_with("run:"):
				inside = true
			elif line.strip_edges().begins_with("- name:"):
				inside = false
			if inside and line.contains("${{"):
				bad.append(line)
		check(bad.is_empty(), "%s: nothing of GitHub written straight into a command %s" % [name, bad])
	var numbered := alone.find("publier_bureau.py numero")
	var taken := alone.find("publier_bureau.py prendre")
	var exported := alone.find("--export-release \"Bureau\"")
	var put := alone.find("publier_bureau.py poser")
	check(numbered > 0 and numbered < taken and taken < exported and exported < put and put < alone.find("publier_bureau.py lien"), "number, already published, export, Release, then the link")
	check(not alone.contains("--clobber") and not alone.contains("release create") and not alone.contains("Windows Desktop"), "never a Release of its own, never the game")
	check(build.find("publier_bureau.py prendre") in range(1, build.find("--export-release \"Bureau\"")) and build.contains("--clobber \"${FILES[@]:0:2}\""), "with the game: a desk already published is taken as it is, never replaced")
	check(FileAccess.file_exists("res://tools/publier_bureau.py"), "their tool is there")
