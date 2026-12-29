extends "res://tests/bureau_ecran_test.gd"
# 0.1.3.11 (#492) : « Stockage » supprime pour de vrai (storage.gd : remove_…), dans un faux PC : versions du jeu en liens physiques (ici, partout), mondes, copies, instances,
# mondes des anciennes versions, Poubelle ; ce qui se refuse, et pourquoi : jeu ouvert, instance où l'on est, retour pas encore lu, liste illisible, rangement plus récent, lien.
# Après chaque suppression, tout le reste est comparé fichier par fichier. La question en quittant : tests/bureau_pages_test.gd.
const Storage = preload("res://scripts/launcher/storage.gd")
const Bin = preload("res://scripts/launcher/trash_bin.gd")
const Shortcuts = preload("res://scripts/launcher/world_shortcuts.gd")
const Old = preload("res://scripts/launcher/old_worlds.gd")
var home := ""
var here := ""
var other := ""

func _run() -> void:
	root.size = Vector2i(1280, 720)
	trial_name = "ss%d" % OS.get_process_id()
	trial = ProjectSettings.globalize_path(Essais.ROOT).path_join(trial_name)
	var real := OS.get_environment("APPDATA")
	Essais.dossier(trial_name)
	var usual := Start.settle
	Start.settle = func() -> String: return ""
	Old.running = func() -> Dictionary: return {4: "System"}
	if Launcher.supported():
		await _make()
		_check_versions()
		_check_links()
		_check_worlds()
		_check_copies()
		_check_old_worlds()
		_check_refused()
		await _check_since()
		_check_leftovers()
		await _check_other_player()
		_check_instances()
		_check_bin()
		await _check_page()
	forget()
	Old.running = Callable()
	Start.settle = usual
	Desk.forced = null
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	print("RESULT: %d storage removal checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func big(path: String, size: int) -> void:
	put(path, "x".repeat(size))

func link(kind: String, at: String, to: String) -> void:
	assert(Essais.dedans(at, trial) and Essais.dedans(to, trial))
	DirAccess.make_dir_recursive_absolute(at.get_base_dir())
	OS.execute("cmd.exe", ["/c", "mklink", kind, at.replace("/", "\\"), to.replace("/", "\\")])

func _make() -> void:
	home = pc("a")
	# Deux mondes d'avant, dans le dossier OrbMeka.
	OS.set_environment("APPDATA", home.replace("/", "\\"))
	put(home.path_join("Godot/app_userdata/OrbMeka/worlds.json"), JSON.stringify({"version": 1, "worlds": [
		{"id": "11", "name": "Vieux lac", "seed": "1", "folder": "Vieux lac"}, {"id": "12", "name": "Vieux bois", "seed": "2", "folder": "Vieux bois"}]}))
	for each: Array in [["11", "Vieux lac"], ["12", "Vieux bois"]]:
		put(home.path_join("Godot/app_userdata/OrbMeka/mondes/%s/monde.json" % each[1]), JSON.stringify({"format": 1, "id": each[0], "nom": each[1]}))
		big(home.path_join("Godot/app_userdata/OrbMeka/mondes/%s/zones/a.bin" % each[1]), 500)
	await open_program(home)
	screen.set_process(false)
	here = Instances.chosen
	other = Instances.create("", "Souvenirs", current, Instances.FRESH)
	var tree: RefCounted = load("res://scripts/world/world_tree.gd").new(Instances.index_of(other))
	for name: String in ["Un", "Deux", "Trois"]:
		tree.create_world(name)
	for name: String in ["Un", "Deux", "Trois"]:
		var world := world_of(other, name)
		big(world.folder.path_join("zones/a.bin"), 300)
		Copies.make(world.folder, {"id": world.id, "name": name}, "essai")
		big(world.folder.path_join("zones/a.bin"), 310)
		Copies.make(world.folder, {"id": world.id, "name": name}, "essai")
	# 0.1.3.5 : le même fichier à trois endroits ; 0.1.3.4 : seule ; 0.1.3.3 : deux vraies copies.
	big(Instances.common.path_join("launcher/0.1.3.5/OrbMeka.exe"), 9000)
	for path: String in [here, other]:
		link("/H", path.path_join("launcher/versions/0.1.3.5/OrbMeka.jeu"), Instances.common.path_join("launcher/0.1.3.5/OrbMeka.exe"))
	big(other.path_join("launcher/versions/0.1.3.4/OrbMeka.exe"), 7000)
	for path: String in [Instances.common.path_join("launcher"), here.path_join("launcher/versions")]:
		big(path.path_join("0.1.3.3/OrbMeka.exe"), 5000)

func seen() -> Dictionary:
	return Storage.new().measure()

func place_of(path: String, found := seen()) -> Dictionary:
	return found.places.filter(func(place: Dictionary) -> bool: return place.path == path)[0]

func world_of(path: String, name: String) -> Dictionary:
	var there: Array = place_of(path)["items"].worlds.filter(func(world: Dictionary) -> bool: return world.name == name)
	return {} if there.is_empty() else there[0]

func version_of(path: String, version: String) -> Dictionary:
	var there: Array = place_of(path)["items"].versions.filter(func(item: Dictionary) -> bool: return item.version == version)
	return {} if there.is_empty() else there[0]

# Ce qui a disparu ou changé depuis, sauf les notes de programmes et la Poubelle.
func lost(before: Dictionary) -> Array:
	var now := files(home)
	return before.keys().filter(func(path: String) -> bool: return now.get(path) != before[path])

func only(before: Dictionary, folders: Array) -> Array:
	return lost(before).filter(func(path: String) -> bool: return not folders.any(func(folder: String) -> bool: return (home.path_join(path) + "/").begins_with(folder + "/")))

func _check_versions() -> void:
	var item := version_of("", "0.1.3.5")
	check(item.shared and item.frees == 0 and item.all == 9000 and item.also.size() == 2 and here in item.also and other in item.also, "one file at three places: nothing freed here, all of it everywhere: " + str(item))
	item = version_of(other, "0.1.3.4")
	check(not item.shared and item.frees == 7000 and item.also.is_empty(), "only here: " + str(item))
	item = version_of("", "0.1.3.3")
	check(not item.shared and item.frees == 5000 and item.all == 10000 and item.also == [here], "two real copies: each frees its own: " + str(item))
	var before := files(home)
	check(Storage.new().remove_version([other], "0.1.3.5") == "", "removed here")
	check(only(before, [other.path_join("launcher/versions/0.1.3.5")]).is_empty() and FileAccess.get_size(Instances.common.path_join("launcher/0.1.3.5/OrbMeka.exe")) == 9000 and FileAccess.get_size(here.path_join("launcher/versions/0.1.3.5/OrbMeka.jeu")) == 9000, "whole at the other places: " + str(lost(before)))
	check(version_of(other, "0.1.3.5").is_empty() and version_of("", "0.1.3.5").also == [here], "and no longer listed")
	before = files(home)
	for version: String in ["", ".", "..", "0.1.3.5/..", "versions", "../../mondes"]:
		check(Storage.new().remove_version([here, other, ""], version) == Storage.GONE, "« %s » is no version" % version)
	check(lost(before).is_empty(), "nothing moved")
	check(Storage.new().remove_version(["", here], "0.1.3.5") == "" and version_of("", "0.1.3.5").is_empty() and version_of(here, "0.1.3.5").is_empty(), "everywhere")
	check(only(before, [Instances.common.path_join("launcher/0.1.3.5"), here.path_join("launcher/versions/0.1.3.5"), here.path_join("launcher")]).is_empty(), "and nothing else: " + str(lost(before)))
	# Un dossier de version posé en raccourci : le raccourci seul.
	var away := trial.path_join("ailleurs/0.1.2.6")
	big(away.path_join("OrbMeka.exe"), 100)
	link("/J", other.path_join("launcher/versions/0.1.2.6"), away)
	check(Storage.new().remove_version([other], "0.1.2.6") == "" and FileAccess.get_size(away.path_join("OrbMeka.exe")) == 100 and not DirAccess.dir_exists_absolute(other.path_join("launcher/versions/0.1.2.6")), "a link: only the link")
	# Un programme s'en sert : son dossier ne bouge pas, et c'est dit.
	var held := FileAccess.open(other.path_join("launcher/versions/0.1.3.4/OrbMeka.exe"), FileAccess.READ)
	var why := Storage.new().remove_version([other], "0.1.3.4")
	check(why == Storage.STILL_OPEN % ["0.1.3.4", "Souvenirs"] and FileAccess.get_size(other.path_join("launcher/versions/0.1.3.4/OrbMeka.exe")) == 7000, "still open: whole, and said: " + why)
	held = null

# Les raccourcis (#451) : « Trois » est dans « Souvenirs », montré aussi dans l'instance où l'on est.
func _check_links() -> void:
	var world := world_of(other, "Trois")
	check(not Shortcuts.make(here, other, world.id).is_empty(), "a shortcut: " + Shortcuts.last_error)
	var links: Array = place_of(here)["items"].links
	check(links.size() == 1 and links[0].name == "Trois" and links[0].where == "Souvenirs" and links[0].why.is_empty() and world_of(here, "Trois").is_empty(), "shown, without a size: " + str(links))
	check(world_of(other, "Trois").homes == Shortcuts.homes_of(Shortcuts.to(other, world.id)) and world_of(other, "Trois").homes.size() == 1 and world_of(other, "Un").homes.is_empty() and place_of(other).homes.size() == 1, "and the real world knows where it is shown")
	var before := files(home)
	var real := files(other)
	check(Storage.new().remove_link(other, links[0].file) == Storage.GONE and Storage.new().remove_link(here, world.folder) == Storage.GONE and Storage.new().remove_link(here, world.folder.path_join("monde.json")) == Storage.GONE and lost(before).is_empty(), "anything else is no shortcut")
	var game := sign_of(here.path_join("launcher"), Folders.OPEN_FILE)
	check(Storage.new().remove_link(here, links[0].file) == Storage.PLAYING % Instances.name_of(here) and FileAccess.file_exists(links[0].file), "the game is open there: refused")
	game = null
	DirAccess.remove_absolute(here.path_join("launcher/%s-1.txt" % Folders.OPEN_FILE))
	check(Storage.new().remove_link(here, links[0].file) == "" and place_of(here)["items"].links.is_empty() and files(other) == real and Bin.items().is_empty(), "only the shortcut goes, the real world is the same to the byte")
	# L'original s'en va : le raccourci reste.
	Shortcuts.make(here, other, world.id)
	world = world_of(other, "Trois")
	check(Storage.new().remove_world(other, world) == "" and Bin.items().size() == 1 and Bin.items()[0].name == "Trois", "the real one: to the Poubelle")
	links = place_of(here)["items"].links
	check(links.size() == 1 and links[0].state == Shortcuts.BINNED and world_of(other, "Trois").is_empty(), "its shortcut stays, and says it: " + str(links))
	var back := Bin.restore(Bin.items()[0].id)
	check(Bin.items().is_empty() and place_of(here)["items"].links[0].state == Shortcuts.THERE, "taken back: it leads there again: " + back + Bin.last_error)
	# La corbeille rouge d'un raccourci (#502) : l'original et tous ses raccourcis ; refusée d'un bloc si l'une de ces instances est ouverte.
	world = world_of(other, "Trois")
	links = place_of(here)["items"].links
	check(links.size() == 1 and links[0].at == other and links[0].id == world.id, "a shortcut says which world it is: " + str(links))
	var both := files(home)
	game = sign_of(here.path_join("launcher"), Folders.OPEN_FILE)
	check(Storage.new().why_not_original(other, world) == Storage.PLAYING % Instances.name_of(here) and Storage.new().remove_original(other, world) == Storage.PLAYING % Instances.name_of(here), "the game is open where the shortcut is: refused")
	game = null
	DirAccess.remove_absolute(here.path_join("launcher/%s-1.txt" % Folders.OPEN_FILE))
	check(lost(both).is_empty() and Bin.items().is_empty() and world_of(other, "Trois").id == world.id, "and nothing went")
	check(Storage.new().remove_original(other, world) == "", "the red one: done")
	check(Bin.items().size() == 1 and Bin.items()[0].name == "Trois" and world_of(other, "Trois").is_empty() and place_of(here)["items"].links.is_empty() and Shortcuts.list(here).is_empty(), "the world is in the Poubelle, its shortcut is gone")
	Bin.restore(Bin.items()[0].id)
	check(Bin.items().is_empty() and world_of(other, "Trois").id == world.id and place_of(here)["items"].links.is_empty(), "taken back whole, without its shortcut")

# À un autre joueur (#271) : compté, jamais touché.
func _check_other_player() -> void:
	var usual := FileAccess.get_file_as_string(other.path_join("instance.json"))
	var players: GDScript = load("res://scripts/launcher/players.gd")
	put(players.file(), JSON.stringify({"format": 1, "joueurs": [{"id": "a", "pseudo": "A"}, {"id": "b", "pseudo": "B"}], "choisi": "a"}))
	var card: Dictionary = JSON.parse_string(usual)
	card[players.KEY] = "b"
	put(other.path_join("instance.json"), JSON.stringify(card))
	if Instances.shown(other):
		check(false, "« Souvenirs » is another player's: " + str(players.view()))
	else:
		var before := files(home)
		var world := world_of(other, "Deux")
		# Le même programme ici et chez lui.
		big(here.path_join("launcher/versions/0.1.3.2/OrbMeka.exe"), 4000)
		link("/H", other.path_join("launcher/versions/0.1.3.2/OrbMeka.jeu"), here.path_join("launcher/versions/0.1.3.2/OrbMeka.exe"))
		var item := version_of(here, "0.1.3.2")
		check(item.others and item.also.is_empty() and item.frees == 0 and item.all == 0, "a version another player has too: not freed, not offered elsewhere: " + str(item))
		check(Storage.new().remove_version([here] + item.also, "0.1.3.2") == "" and FileAccess.get_size(other.path_join("launcher/versions/0.1.3.2/OrbMeka.jeu")) == 4000, "removed here, whole at the other player's")
		before = files(home)
		check(place_of(other).hidden and Storage.new().remove_world(other, world) == Storage.OF_ANOTHER and Storage.new().remove_version([other], "0.1.3.4") == Storage.OF_ANOTHER and Storage.new().remove_instance(other) == Storage.OF_ANOTHER and lost(before).is_empty(), "another player's: counted, never touched")
		var game := sign_of(other.path_join("launcher"), Folders.OPEN_FILE)
		var why := Storage.new().empty_cache()
		check(not why.is_empty() and not why.contains("Souvenirs"), "the game is open there: said without its name: " + why)
		game = null
		DirAccess.remove_absolute(other.path_join("launcher/%s-1.txt" % Folders.OPEN_FILE))
		await _check_hidden_page()
		await _check_player_before()
	DirAccess.remove_absolute(players.file())
	put(other.path_join("instance.json"), usual)

func _check_hidden_page() -> void:
	screen.open("storage")
	var page: Control = screen.storage_page
	await wait_for(func() -> bool: return page._worker == null and not page.found.is_empty())
	for part: String in [Storage.WORLDS, Storage.COPIES, Storage.VERSIONS, Storage.INSTANCES]:
		page.choose(part)
		var line: Dictionary = page.rows.get("%s|%s" % [part, page.OTHERS], {})
		check(line.has("line") and not line.has("bin") and not page.rows.has("%s|%s" % [part, other]), "one line for the other players, without a name nor a bin (%s): %s" % [part, page.rows.keys()])
		check(not page.lists.find_children("*", "Label", true, false).any(func(label: Label) -> bool: return label.text.contains("Souvenirs")), "the name of the instance is nowhere")
	screen.open("start")

# Compté pour un joueur : le suivant ne le voit jamais, même le temps d'un nouveau comptage.
func _check_player_before() -> void:
	var players: GDScript = load("res://scripts/launcher/players.gd")
	put(here.path_join("instance.json"), JSON.stringify(Folders.read(here.path_join("instance.json")).merged({players.KEY: "a"}, true)))
	screen.open("storage")
	var page: Control = screen.storage_page
	await wait_for(func() -> bool: return page._worker == null and not page.found.is_empty())
	page.opened["instances|" + here] = true
	page.choose(Storage.INSTANCES)
	check(page.rows.has("instances|" + here), "his instance is listed")
	page.open()
	check(page.rows.has("instances|" + here), "counted again for the same player: the list stays meanwhile")
	screen.open("start")
	players.pass_to("b")
	page.open()
	check(page.rows.is_empty() and page.found.is_empty() and page.tiles.versions.button.disabled, "another player: nothing of his while it counts: %s" % [page.rows.keys()])
	await wait_for(func() -> bool: return page._worker == null and not page.found.is_empty())
	check(not page.rows.has("instances|" + here) and page.rows.has("instances|" + other), "then hers: %s" % [page.rows.keys()])
	players.pass_to("a")
	put(here.path_join("instance.json"), JSON.stringify(Folders.read(here.path_join("instance.json")).merged({players.KEY: ""}, true)))

func _check_worlds() -> void:
	var world := world_of(other, "Un")
	check(place_of(other).why.get(Storage.WORLDS, "") == "" and world.size > 300 and place_of(other)["items"].copies.size() == 3, "worlds and their copies are listed: " + str(place_of(other).why))
	var before := files(home)
	var game := sign_of(other.path_join("launcher"), Folders.OPEN_FILE)
	check(Storage.new().why_not_world(other, world) == Storage.PLAYING % "Souvenirs" and Storage.new().remove_world(other, world) == Storage.PLAYING % "Souvenirs" and lost(before).is_empty(), "the game is open there: refused")
	game = null
	DirAccess.remove_absolute(other.path_join("launcher/%s-1.txt" % Folders.OPEN_FILE))
	put(other.path_join("launcher/retour.json"), JSON.stringify({"lignes": {world.id: {}}}))
	check(Storage.new().remove_world(other, world) == Storage.TO_READ % "Souvenirs", "what an old version did is not read yet: refused")
	put(other.path_join("launcher/retour.json"), JSON.stringify({"choix": [{"id": world.id}]}))
	check(Storage.new().remove_world(other, world) == Storage.WAITED and Storage.new().why_not_world(other, world_of(other, "Deux")) == "", "a question waits for this one only")
	DirAccess.remove_absolute(other.path_join("launcher/retour.json"))
	check(Storage.new().remove_world(other, world.merged({"inside": "Deux"}, true)) != "" and Storage.new().remove_world(other, world.merged({"id": ""}, true)) != "" and only(before, [other.path_join("launcher"), other.path_join("worlds.json")]).is_empty(), "not the one that was shown: refused " + str(only(before, [other.path_join("launcher")])))
	var arrived := []
	check(Storage.noting(func() -> String: return Storage.new().remove_world(other, world), "monde", "Un", world.size, arrived) == "", "to the Poubelle")
	check(arrived.size() == 1 and Bin.items().size() == 1 and Bin.items()[0].id == arrived[0].id and world_of(other, "Un").is_empty() and not DirAccess.dir_exists_absolute(world.folder), "noted, and gone from its place: " + str(arrived))
	check(not world_of(other, "Deux").is_empty() and not world_of(other, "Trois").is_empty() and place_of(other)["items"].copies.size() == 2, "with its copies; the others stay")
	check(seen().bin.size() == 1 and seen().bin[0].size > 300, "listed in the Poubelle, with its size")

func _check_copies() -> void:
	var found: Array = place_of(other)["items"].copies.filter(func(one: Dictionary) -> bool: return one.world == "Deux")
	check(found.size() == 1 and found[0].copies.size() == 2, "two copies")
	var folder: String = found[0].folder
	var before := files(home)
	var bins := Bin.items().size()
	for wrong: Array in [[here, folder], [other, other + "/../../x"], [other, folder + "/../Trois"]]:
		Storage.new().remove_copies(wrong[0], wrong[1], [found[0].copies[0].name])
	check(lost(before).is_empty(), "another address: nothing")
	check(Storage.new().remove_copies(other, folder, [found[0].copies[1].name]) == "" and Copies.count(folder) == 1 and Bin.items().size() == bins, "one goes, not to the Poubelle")
	check(lost(before).all(func(path: String) -> bool: return path.contains(found[0].copies[1].name) or not path.contains("mondes")), "only that one: " + str(lost(before)))
	check(Storage.new().remove_copies(other, folder, [found[0].copies[0].name]) == "" and Copies.count(folder) == 0 and not world_of(other, "Deux").is_empty() and FileAccess.get_size(folder.path_join("zones/a.bin")) == 310, "then the last; the world stays whole")
	check(Storage.new().remove_copies("", folder, []) == Storage.WITH_WORLD, "those of the old versions leave with their world")

func _check_old_worlds() -> void:
	var there: Array = place_of("")["items"].worlds
	check(there.size() == 2 and there.all(func(world: Dictionary) -> bool: return world.size > 500), "the worlds of the old versions are listed: " + str(there))
	var world := world_of("", "Vieux lac")
	var before := files(home)
	Old.running = func() -> Dictionary: return {4: "System", 77: "OrbMeka.exe"}
	Old._seen = {}
	check(Storage.new().remove_world("", world) == Old.PLAYING and lost(before).is_empty(), "an old version is open: refused")
	Old.running = func() -> Dictionary: return {4: "System"}
	Old._seen = {}
	check(Storage.new().why_not_world("", world) == "" and Storage.new().remove_world("", world) == "", "one goes: " + Bin.last_error)
	check(world_of("", "Vieux lac").is_empty() and not world_of("", "Vieux bois").is_empty() and not text(Instances.common.path_join("worlds.json")).contains("Vieux lac"), "it left its list, the other one stays")
	check(only(before, [world.folder, Instances.common.path_join("launcher")]).all(func(path: String) -> bool: return path.ends_with("worlds.json")), "nothing else moved: " + str(lost(before)))

func _check_refused() -> void:
	var world := world_of(other, "Deux")
	var before := files(home)
	Desk.forced = false
	check(Storage.new().remove_world(other, world) == Storage.ONLY_DESK and Storage.new().remove_version([other], "0.1.3.4") == Storage.ONLY_DESK and Storage.erase(["x"]) == Storage.ONLY_DESK, "never from the game")
	Desk.forced = true
	check(lost(before).is_empty(), "nothing moved")
	# Rangée par un bureau plus récent.
	var card := text(other.path_join("instance.json"))
	var data: Dictionary = JSON.parse_string(card)
	data["rangement"] = Instances.LAYOUT + 1
	put(other.path_join("instance.json"), JSON.stringify(data))
	var why: Dictionary = place_of(other).why
	check([Storage.WORLDS, Storage.COPIES, Storage.VERSIONS, Storage.INSTANCES].all(func(part: String) -> bool: return why.get(part, "").contains("plus récent")), "arranged by a newer one: said everywhere: " + str(why))
	check(Storage.new().remove_instance(other) != "" and Storage.new().remove_world(other, world) != "" and Storage.new().remove_version([other], "0.1.3.4") != "", "and refused")
	big(other.path_join("cache/graines/1.bin"), 100)
	big(here.path_join("cache/graines/1.bin"), 100)
	check(Storage.new().empty_cache() == "" and FileAccess.file_exists(other.path_join("cache/graines/1.bin")) and not FileAccess.file_exists(here.path_join("cache/graines/1.bin")), "« Vider le cache » leaves it alone, and empties the others")
	check(seen().parts.cache == 0, "and does not count what it leaves")
	put(other.path_join("instance.json"), card)
	# Tout le bureau, rangé par un plus récent.
	var laid := Instances.bureau().path_join(Instances.BUREAU_NOTE)
	var usual := text(laid)
	put(laid, JSON.stringify({Instances.BUREAU_KEY: Instances.BUREAU_LAYOUT + 1}))
	big(here.path_join("cache/graines/1.bin"), 100)
	check(Storage.new().empty_cache() == Instances.BUREAU_TOO_NEW and FileAccess.file_exists(here.path_join("cache/graines/1.bin")), "the whole desk arranged by a newer one: the cache stays")
	put(laid, usual)
	check(lost(before).is_empty(), "nothing moved")
	# Un monde illisible : montré, jamais supprimé.
	var base := text(world.folder.path_join("monde.json"))
	put(world.folder.path_join("monde.json"), "{coup")
	var damaged: Array = place_of(other)["items"].worlds.filter(func(one: Dictionary) -> bool: return one.inside == world.inside)
	check(damaged.is_empty() or not damaged[0].why.is_empty(), "a damaged world: said: " + str(damaged))
	var refused := Storage.new().remove_world(other, world)
	check(not refused.is_empty() and DirAccess.dir_exists_absolute(world.folder), "and not removed: " + refused)
	put(world.folder.path_join("monde.json"), base)

# Ce qui a changé dans le jeu depuis le comptage : la question dit vrai, et rien d'autre ne part.
func _check_since() -> void:
	var tree_script: GDScript = load("res://scripts/world/world_tree.gd")
	var tree := func() -> RefCounted: return tree_script.new(Instances.index_of(other))
	for name: String in ["Perdu", "Rouge", "Bleu", "Jeté", "Abîmé", "Double"]:
		tree.call().create_world(name)
		var made := world_of(other, name)
		big(made.folder.path_join("zones/a.bin"), 300)
		Copies.make(made.folder, {"id": made.id, "name": name}, "essai")
	# Copié dans l'explorateur : les deux mondes ont les mêmes copies.
	var double := world_of(other, "Double")
	for file: String in files(double.folder):
		put(double.folder + " - Copie/" + file, "")
		DirAccess.copy_absolute(double.folder.path_join(file), double.folder + " - Copie/" + file)
	Folders.forget_copies(other)
	screen.open("storage")
	var page: Control = screen.storage_page
	await wait_for(func() -> bool: return page._worker == null and not page.found.is_empty())
	# Ce qui a été compté ; les lambdas ci-dessous lisent le dernier.
	var counted := {"place": place_of(other, page.found)}
	var home_of := func(name: String) -> Dictionary: return counted.place["items"].copies.filter(func(one: Dictionary) -> bool: return one.world == name)[0]
	var ask := func(name: String) -> String:
		page.ask_copies(counted.place, home_of.call(name), home_of.call(name).copies)
		await wait_for(func() -> bool: return not page.busy)
		var words := words_in(page.questions) if page.questions.visible else ""
		page.questions.close()
		return words
	check(counted.place["items"].copies.filter(func(one: Dictionary) -> bool: return one.world == "Double").size() == 1 and counted.place["items"].worlds.filter(func(one: Dictionary) -> bool: return one.name == "Double").size() == 2, "a world copied by hand: its safety copies are listed once")
	var words: String = await ask.call("Bleu")
	check(words.contains("Le monde ne change pas"), "a whole world: " + words)
	var ids := {}
	for name: String in ["Perdu", "Rouge", "Bleu", "Jeté", "Abîmé"]:
		ids[name] = world_of(other, name)
	put(ids["Abîmé"].folder.path_join("monde.json"), "{coup")
	page.found = {}
	page.open()
	await wait_for(func() -> bool: return page._worker == null and not page.found.is_empty())
	counted.place = place_of(other, page.found)
	words = await ask.call("Abîmé")
	check(not words.contains("ne change pas") and words.contains("réparer"), "a damaged world: its copies may bring it back: " + words)
	# Supprimé dans le jeu, ses copies gardées.
	check(tree.call().delete_world(ids.Perdu.id, true), "deleted in the game, its copies stay")
	words = await ask.call("Perdu")
	check(not words.contains("ne change pas") and words.contains("il n'en resterait rien"), "said, even with a list counted before: " + words)
	# Deux mondes échangent leur nom, donc leur dossier.
	for each: Array in [[ids.Rouge.id, "Autre"], [ids.Bleu.id, "Rouge"], [ids.Rouge.id, "Bleu"]]:
		tree.call().rename_world(each[0], each[1])
	var before := files(home)
	var red: Dictionary = home_of.call("Rouge")
	var some: Array = red.copies.map(func(copy: Dictionary) -> String: return copy.name)
	check(Storage.new().remove_copies(other, red.folder, some, red.id) == Storage.GONE and lost(before).is_empty(), "the copies of the other world: refused, whole")
	# À la Poubelle avec ses copies, encore à l'écran.
	check(Storage.new().remove_world(other, ids["Jeté"]) == "", "one goes to the Poubelle with its copies")
	red = home_of.call("Jeté")
	check(Storage.new().remove_copies(other, red.folder, red.copies.map(func(copy: Dictionary) -> String: return copy.name), red.id) == Storage.GONE, "they are no longer there: said so")
	screen.open("start")

# Une version du jeu dont l'effacement a été coupé : comptée, jamais montrée. La suppression d'après la finit, partout, un jour plus tard au moins.
func _check_leftovers() -> void:
	var old := Instances.common.path_join("launcher/0.1.3.1" + Launcher.DRAFT_SUFFIX)
	var young := other.path_join("launcher/versions/0.1.3.0" + Launcher.DRAFT_SUFFIX)
	var his := Instances.common.path_join("launcher/à moi" + Launcher.DRAFT_SUFFIX)
	# Une vraie version, là depuis longtemps : jamais un reste.
	var whole := other.path_join("launcher/versions/0.1.2.8")
	for path: String in [old, young, his, whole]:
		big(path.path_join("OrbMeka.exe"), 6000)
	for path: String in [old, his, whole]:
		OS.execute("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", "$d = (Get-Date).AddDays(-3); (Get-Item -LiteralPath '%s').LastWriteTime = $d; (Get-Item -LiteralPath '%s').LastWriteTime = $d" % [path.path_join("OrbMeka.exe"), path]])
	big(here.path_join("launcher/versions/0.1.2.9/OrbMeka.exe"), 3000)
	check(Storage.new().remove_version([here], "0.1.2.9") == "" and not DirAccess.dir_exists_absolute(old), "what was left of another one goes too")
	check(DirAccess.dir_exists_absolute(young) and DirAccess.dir_exists_absolute(his), "never a recent one (it may be downloading), nor the player's folder")
	check(FileAccess.file_exists(whole.path_join("OrbMeka.exe")), "never a whole version, however old")
	for path: String in [young, his, whole]:
		DirAccess.remove_absolute(path.path_join("OrbMeka.exe"))
		DirAccess.remove_absolute(path)

func _check_instances() -> void:
	check(Storage.new().remove_instance(here) == Instances.INSIDE and place_of(here).why[Storage.INSTANCES] == Instances.INSIDE and DirAccess.dir_exists_absolute(here), "never the one we are in")
	var third := Instances.create("", "Vide", current, Instances.FRESH)
	var game := sign_of(third.path_join("launcher"), Folders.OPEN_FILE)
	check(Storage.new().remove_instance(third) == Storage.PLAYING % "Vide" and DirAccess.dir_exists_absolute(third), "the game is open there: refused")
	game = null
	DirAccess.remove_absolute(third.path_join("launcher/%s-1.txt" % Folders.OPEN_FILE))
	var before := files(home)
	check(Storage.new().remove_instance(third) == "" and not DirAccess.dir_exists_absolute(third), "to the Poubelle")
	check(only(before, [third]).is_empty(), "nothing else moved: " + str(only(before, [third])))
	# Son dossier « launcher » rangé ailleurs par un lien : ses versions du jeu n'y sont pas comptées, donc pas montrées non plus.
	third = Instances.create("", "Liée", current, Instances.FRESH)
	var away := trial.path_join("ailleurs/lanceur")
	big(away.path_join("versions/0.1.2.5/OrbMeka.exe"), 100)
	DirAccess.rename_absolute(third.path_join("launcher"), third.path_join("launcher-avant"))
	link("/J", third.path_join("launcher"), away)
	check(Instances._is_link(third.path_join("launcher")) and place_of(third)["items"].versions.is_empty(), "versions of the game behind a link are not offered")
	DirAccess.remove_absolute(third.path_join("launcher"))
	check(Storage.new().remove_instance(third) == "" and FileAccess.file_exists(away.path_join("versions/0.1.2.5/OrbMeka.exe")), "(only this test's link goes)")

func _check_bin() -> void:
	var items := Bin.items()
	check(items.size() >= 2 and Storage.erase(["nothing", items[0].id]) == "" and Bin.items().size() == items.size() - 1, "one leaves the Poubelle, an unknown one changes nothing")

# Sur la page : un refus dit sur sa ligne, puis la vraie suppression.
func _check_page() -> void:
	screen.open("storage")
	var page: Control = screen.storage_page
	var counted := func() -> bool: return page._worker == null and not page.found.is_empty()
	await wait_for(counted)
	page.opened["worlds|" + other] = true
	page.choose(Storage.WORLDS)
	var world := world_of(other, "Deux")
	var at := "worlds|%s|%s" % [other, world.folder]
	var game := sign_of(other.path_join("launcher"), Folders.OPEN_FILE)
	page.rows[at].bin.pressed.emit()
	await wait_for(func() -> bool: return page.rows[at].has("wrong"))
	check(page.rows[at].wrong.text == Storage.PLAYING % "Souvenirs" and not page.questions.visible, "refused: said on its line")
	game = null
	DirAccess.remove_absolute(other.path_join("launcher/%s-1.txt" % Folders.OPEN_FILE))
	page.rows[at].bin.pressed.emit()
	check(await wait_for(func() -> bool: return page.questions.visible) and words_in(page.questions).contains("Mettre « Deux » à la Poubelle ?"), "asked")
	press(page.questions, "Annuler")
	check(DirAccess.dir_exists_absolute(world.folder), "« Annuler »: nothing")
	page.opened["versions|" + other] = true
	page.choose(Storage.VERSIONS)
	page.rows["versions|%s|0.1.3.4" % other].bin.pressed.emit()
	press(page.questions, "Supprimer")
	check(page.busy_with() == "supprimer une version du jeu", "important while it lasts")
	await wait_for(counted)
	check(not page.rows.has("versions|%s|0.1.3.4" % other) and page.thrown.is_empty() and not DirAccess.dir_exists_absolute(other.path_join("launcher/versions/0.1.3.4")), "a version is gone, not to the Poubelle: " + page.status.text)
	page.choose(Storage.BIN)
	page.rows[Storage.BIN].bin.pressed.emit()
	press(page.questions, "Tout effacer")
	await wait_for(counted)
	check(Bin.items().is_empty() and page.found.bin.is_empty() and not page.rows.has(Storage.BIN), "the Poubelle is empty: " + page.status.text)
	screen.open("start")
	check(screen.page == "start", "nothing thrown: nothing asked")
