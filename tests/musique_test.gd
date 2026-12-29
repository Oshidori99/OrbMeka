extends SceneTree
# 0.0.8.71 (demande de l'utilisateur : la musique du jeu) :
# - quatre morceaux (accueil, jour, nuit, grotte), légers (4 Mo au plus en tout), sur le bus « Musique » ;
# - à l'accueil : en boucle ; en partie : un morceau, puis un silence d'une à deux minutes, puis il reprend ;
# - quand le moment change, le morceau s'éteint en douceur et celui du moment arrive peu après ;
# - le moment de la partie : grotte (peu de ciel visible), sinon jour ou nuit, seulement s'il dure ;
# - les menus demandent « accueil », la partie demande son moment ; de retour aux menus : « accueil ».
# 0.0.8.112 (#318) : le jour, la musique du lieu (eau, pinède, feuillus) ; priorité grotte > nuit > eau > forêt > jour ;
# entre deux lieux du jour, pas de coupure (le morceau va au bout, le silence aussi) ; lieu sans morceau : le jour.
const Essais = preload("res://tools/essais.gd")
const GameMusic = preload("res://scripts/sounds/game_music.gd")
const GameSounds = preload("res://scripts/sounds/game_sounds.gd")
const DayNight = preload("res://scripts/nature/day_night.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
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
	Essais.du_test("musique")
	call_deferred("_run")

func frames(count: int) -> void:
	for index in range(count):
		await process_frame

# Fait avancer le lecteur à la main (temps choisi, pas celui de la machine).
func advance(music: Node, seconds: float, step: float = 0.1) -> void:
	var left := seconds
	while left > 0.0001:
		music._process(minf(step, left))
		left -= step

func _run() -> void:
	# --- Les fichiers ---
	var bytes := 0
	var files_ok := true
	var lengths := {}
	for track: String in GameMusic.TRACKS:
		files_ok = files_ok and GameMusic.has(track)
		if GameMusic.has(track):
			bytes += FileAccess.get_file_as_bytes(GameMusic.FOLDER + track + ".ogg").size()
			var stream: AudioStreamOggVorbis = load(GameMusic.FOLDER + track + ".ogg")
			lengths[track] = stream.get_length()
			files_ok = files_ok and stream.get_length() > 40.0 and stream.get_length() < 200.0
	check(files_ok and GameMusic.TRACKS == ["accueil", "jour", "nuit", "grotte"], "four pieces of music: home, day, night, cave (%s s)" % str(lengths.values().map(func(value: float) -> int: return roundi(value))))
	# 0.0.8.73 : plus de limite de 4 Mo (choix de l'utilisateur : ce n'était qu'une estimation) ; on évite seulement le gaspillage.
	check(bytes > 1000000 and bytes <= 4000000, "the four first pieces stay light: %.1f MB" % (bytes / 1000000.0))
	var day: Array = GameMusic.pieces("jour")
	check(day == ["jour", "jour_2"] and GameMusic.pieces("nuit") == ["nuit", "nuit_2"] and GameMusic.pieces("grotte") == ["grotte", "grotte_2"] and GameMusic.pieces("combat").is_empty(), "the day, the night and the cave have two pieces (0.0.9.5 : grotte_2)")
	var turner: Node = GameMusic.new()
	var order := [turner._next_piece("jour"), turner._next_piece("jour"), turner._next_piece("jour"), turner._next_piece("nuit")]
	turner.free()
	check(order == ["jour", "jour_2", "jour", "nuit"], "the pieces of a moment take turns (%s)" % str(order))
	check(not GameMusic.has("combat"), "an unknown piece: none")
	# --- Le lecteur ---
	var holder := Node.new()
	root.add_child(holder)
	var music: Node = GameMusic.of(holder)
	music.set_process(false)
	check(music.get_parent() == holder and GameMusic.of(holder) == music and music.get_child_count() == 2 and music.get_child(0).bus == "Musique" and AudioServer.get_bus_index("Musique") > 0, "one player for all, on the music bus")
	music.ask("accueil", true)
	advance(music, 0.2)
	check(music.playing == "accueil" and music.started == ["accueil"] and (music._streams.accueil as AudioStreamOggVorbis).loop, "home: starts at once, looping")
	advance(music, 3.0)
	check(is_equal_approx(float(music._players[music._active].get_meta("gain")), 1.0), "it fades in")
	# En partie : le morceau de l'accueil s'éteint, celui du jour arrive peu après.
	music.ask("jour")
	advance(music, 1.0)
	var fading: float = music._players[music._active].get_meta("gain")
	check(music.playing == "accueil" and fading < 1.0 and fading > 0.3, "entering the game: the home music fades out (%.2f)" % fading)
	advance(music, GameMusic.FADE_OUT + GameMusic.CHANGE_WAIT + 0.5)
	check(music.playing == "jour" and music.started == ["accueil", "jour"] and not (music._streams.jour as AudioStreamOggVorbis).loop, "then the day music comes, played once")
	# Le morceau fini : un silence d'une à deux minutes, puis il reprend.
	music._players[music._active].stop()
	advance(music, 0.2)
	check(music.playing == "" and music._pause >= GameMusic.PAUSE.x - 0.2 and music._pause <= GameMusic.PAUSE.y, "the piece over: a silence of 1 to 2 minutes (%d s)" % roundi(music._pause))
	advance(music, 30.0, 1.0)
	check(music.playing == "", "still silent after 30 s")
	advance(music, GameMusic.PAUSE.y, 1.0)
	check(music.playing == "jour" and music.started == ["accueil", "jour", "jour"], "then it plays again")
	# Le moment change pendant un morceau : fondu, puis le nouveau.
	music.ask("nuit")
	advance(music, GameMusic.FADE_OUT + GameMusic.CHANGE_WAIT + 0.5)
	check(music.playing == "nuit", "night falls: the day music fades out, the night music comes")
	# Pendant un silence : le nouveau moment arrive bientôt.
	music._players[music._active].stop()
	advance(music, 0.2)
	music.ask("grotte")
	check(music._pause <= GameMusic.FIRST_WAIT, "a new moment during a silence: its music comes soon")
	advance(music, GameMusic.FIRST_WAIT + 0.5)
	check(music.playing == "grotte", "the cave music")
	# 0.0.8.112 : un lieu sans morceau joue le jour ; entre deux lieux du jour, pas de coupure.
	music.ask("jour")
	advance(music, GameMusic.FADE_OUT + GameMusic.CHANGE_WAIT + 0.5)
	var places_ok := true
	for place: String in ["pinede", "feuillus", "eau"]:
		if not GameMusic.has(place):
			music.ask(place)
			places_ok = places_ok and music.wanted == "jour"
	check(music.playing == "jour" and places_ok, "a place without its piece: the day music")
	check(GameMusic.gentle("jour", "pinede") and GameMusic.gentle("eau", "feuillus") and not GameMusic.gentle("jour", "nuit") and not GameMusic.gentle("pinede", "grotte"), "day places change gently, night and cave do not")
	var playing_gain: float = music._players[music._active].get_meta("gain")
	music.wanted = "eau"
	advance(music, GameMusic.FADE_OUT + GameMusic.CHANGE_WAIT + 2.0)
	check(music.playing == "jour" and music._players[music._active].playing and float(music._players[music._active].get_meta("gain")) >= playing_gain, "another day place: the piece goes on, no cut at the edge of a forest")
	music._players[music._active].stop()
	advance(music, 0.2)
	check(music.playing == "" and music._pause >= GameMusic.PAUSE.x - 0.5, "then the usual silence")
	music.ask("jour")
	check(music._pause >= GameMusic.PAUSE.x - 0.5, "a new day place during the silence: the silence goes on (%d s)" % roundi(music._pause))
	music.ask("nuit")
	check(music._pause <= GameMusic.FIRST_WAIT, "but night falling: its music comes soon")
	music.ask("")
	advance(music, GameMusic.FADE_OUT + 0.5)
	check(music.playing == "" and not music._players[0].playing and not music._players[1].playing, "no music asked: silence")
	holder.queue_free()
	# --- Dans la partie : le moment ---
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await frames(30)
	world.set_process(false)
	world.sky_open = 1.0
	world.day_time = DayNight.SUNRISE + 200.0
	var by_day: String = world.music_moment()
	world.day_time = DayNight.SUNSET + 200.0
	var by_night: String = world.music_moment()
	world.sky_open = 0.1
	check(by_day == "jour" and by_night == "nuit" and world.music_moment() == "grotte", "the moment: day, night, or cave when little sky is seen")
	# 0.0.8.112 : le lieu, et la priorité grotte > nuit > lieu.
	# Un monde généré (graine des tests de forêts), le temps de ces vérifications.
	var kept_terrain = world.terrain
	var terrain = world.SmoothTerrain.new()
	terrain.setup(1755064997, [[Vector2(0.5, 0.5), 9.0]], load("res://scripts/terrain/world_generation.gd").defaults())
	world.terrain = terrain
	var pine := Vector2.INF
	var broad := Vector2.INF
	for forest: Dictionary in terrain.forests():
		var spot: Vector2 = forest.center
		var river: Dictionary = terrain.river_near(spot)
		if not world.lake_spot(Vector3(spot.x, 0.0, spot.y)).is_empty() or (not river.is_empty() and float(river.distance) < 40.0):
			continue
		if int(forest.kind) == world.SmoothTerrain.FOREST_PINE and pine == Vector2.INF:
			pine = spot
		elif int(forest.kind) != world.SmoothTerrain.FOREST_PINE and broad == Vector2.INF:
			broad = spot
	var wet := Vector2.INF
	for river: Dictionary in terrain.rivers():
		wet = river.points[river.points.size() / 2]
		break
	var dry := Vector2.INF
	for step in range(400):
		var spot := Vector2(step * 13.0 - 2600.0, step * 7.0 - 1400.0).clamp(Vector2(-350, -350), Vector2(350, 350))
		if world.music_place_at(spot) == "jour":
			dry = spot
			break
	check(pine != Vector2.INF and world.music_place_at(pine) == "pinede", "in a pine forest: the pine forest music")
	check(broad != Vector2.INF and world.music_place_at(broad) == "feuillus", "in a broadleaf forest: the broadleaf music")
	check(wet != Vector2.INF and world.music_place_at(wet) == "eau", "by a river: the water music")
	check(dry != Vector2.INF, "elsewhere: the day music")
	world.terrain = kept_terrain
	world.music_place = "pinede"
	world.sky_open = 1.0
	world.day_time = DayNight.SUNRISE + 200.0
	var place_day: String = world.music_moment()
	world.day_time = DayNight.SUNSET + 200.0
	var place_night: String = world.music_moment()
	world.sky_open = 0.1
	check(place_day == "pinede" and place_night == "nuit" and world.music_moment() == "grotte", "priority: cave, then night, then the place")
	world.music_place = "jour"
	world._update_music(world.MUSIC_STABLE + 0.1)
	var world_music: Node = world.music
	world_music.set_process(false)
	check(world_music != null and world_music.wanted == "grotte" and not world_music.looping, "the game asks for the music of the moment")
	world.sky_open = 1.0
	world._update_music(1.0)
	check(world_music.wanted == "grotte", "a short change (passing in the open) does not change the music")
	world._update_music(GameMusic.FADE_OUT + world.MUSIC_STABLE)
	check(world_music.wanted == "nuit", "a lasting change does")
	world.queue_free()
	await frames(2)
	# --- Les menus : la musique de l'accueil ---
	root.size = Vector2i(1280, 720)
	var fixture := "res://.godot/essais/tests/musique/musique.json"
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = Settings.new(fixture)
	app.catalog = Catalog.new(fixture + ".worlds")
	root.add_child(app)
	current_scene = app
	await frames(3)
	var app_music: Node = GameMusic.of(app)
	check(app_music.get_parent() == app and app_music.wanted == "accueil" and app_music.looping, "the menus ask for the home music, looping")
	app.settings.values.music_volume = 0.0
	app.apply_appearance()
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Musique")), "music volume at 0: muted")
	app.settings.values.music_volume = 60.0
	app.apply_appearance()
	root.remove_child(app)
	app.queue_free()
	await frames(2)
	for path in [fixture, fixture + ".worlds"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("RESULT: %d music checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
