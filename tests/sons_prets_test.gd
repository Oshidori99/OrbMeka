extends SceneTree
# 0.0.8.96 (#307, S6) : les sons fabriqués par le jeu sont prêts d'avance (fil de calcul, ou une variante par image
# sans fils) ; mêmes sons au point près que fabriqués à la demande ; le premier son ne fait plus attendre.
# Aussi : « Images par seconde au plus » va jusqu'à « ∞ » (sans limite).
const GameSounds = preload("res://scripts/sounds/game_sounds.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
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
	call_deferred("_run")

func _data_of(stream: AudioStream) -> PackedByteArray:
	return (stream as AudioStreamWAV).data if stream is AudioStreamWAV else PackedByteArray()

func _run() -> void:
	var list := GameSounds.to_prepare()
	check(list.size() >= 10, "au moins 10 sons fabriqués à préparer (%d)" % list.size())
	check(list.has("creuser_sable"), "creuser_sable en fait partie")
	# Les mêmes sons fabriqués à la demande (référence d'avant 0.0.8.96).
	var reference := {}
	for name: String in list:
		if name.begins_with("@"):
			var sound := name.substr(1)
			reference[name] = [_data_of(GameSounds.make_loop(GameSounds.MADE_LOOPS[sound], hash(sound)))]
		else:
			var made := []
			for index in range(GameSounds.VARIANTS):
				made.append(_data_of(GameSounds.make(GameSounds.MADE[name], hash(name) + index * 7919)))
			reference[name] = made
	var started := Time.get_ticks_usec()
	GameSounds.prepare()
	var call_ms := (Time.get_ticks_usec() - started) / 1000.0
	check(call_ms < 5.0, "lancer la préparation ne fait pas attendre (%.2f ms)" % call_ms)
	# 0.1.3.9 (#486) : jamais une tâche du moteur : load() y laisse d'autres tâches, qui font planter le moteur quand le jeu se ferme.
	check(GameSounds._prepare_task < 0 and GameSounds._prepare_thread != null, "les sons ont leur propre fil")
	GameSounds.wait_prepared()
	check(GameSounds.prepared_done(), "tout est prêt")
	# Premier son joué : déjà prêt, et identique au point près.
	started = Time.get_ticks_usec()
	var sand := GameSounds.variants("creuser_sable")
	var first_ms := (Time.get_ticks_usec() - started) / 1000.0
	check(first_ms < 2.0, "premier « creuser_sable » sans attente (%.2f ms)" % first_ms)
	var same := 0
	for name: String in list:
		var got := []
		if name.begins_with("@"):
			got = [_data_of(GameSounds.loop_stream(name.substr(1)))]
		else:
			for stream: AudioStream in GameSounds.variants(name):
				got.append(_data_of(stream))
		if got == reference[name]:
			same += 1
		else:
			check(false, "même son au point près : " + name)
	check(same == list.size(), "%d sons sur %d identiques au point près" % [same, list.size()])
	check(GameSounds.to_prepare().is_empty(), "plus rien à préparer")
	# 0.0.9.54 (optimisation) : les sons en fichiers aussi, dans l'ordre de leurs numéros, et leurs boucles.
	var files_ok := true
	var slowest_file := 0.0
	var names := []
	for folder: String in GameSounds.FOLDERS:
		for sound: String in GameSounds.FOLDERS[folder]:
			var expected := []
			while ResourceLoader.exists("%s_%d.ogg" % [GameSounds.path_of(sound), expected.size() + 1]):
				expected.append("%s_%d.ogg" % [GameSounds.path_of(sound), expected.size() + 1])
			var looped := ResourceLoader.exists(GameSounds.path_of(sound) + ".ogg")
			files_ok = files_ok and (expected.is_empty() or GameSounds._prepared_files.has(sound)) and (not looped or GameSounds._prepared_loops.has(sound))
			var asked := Time.get_ticks_usec()
			if not expected.is_empty():
				names.append(sound)
				files_ok = files_ok and GameSounds.variants(sound).map(func(stream: AudioStream) -> String: return stream.resource_path) == expected
			if looped:
				var loop: AudioStream = GameSounds.loop_stream(sound)
				files_ok = files_ok and loop.resource_path == GameSounds.path_of(sound) + ".ogg" and (loop as AudioStreamOggVorbis).loop
			slowest_file = maxf(slowest_file, (Time.get_ticks_usec() - asked) / 1000.0)
	check(files_ok and names.size() > 40, "les sons en fichiers sont lus d'avance, mêmes variantes, même ordre (%d sons, au plus %.2f ms)" % [names.size(), slowest_file])
	# Sans fils de calcul : une variante par image, mêmes sons.
	GameSounds._streams.clear()
	GameSounds._loop_streams.clear()
	GameSounds._prepared.clear()
	GameSounds._prepared_loops.clear()
	for name: String in list:
		if name.begins_with("@"):
			GameSounds._prepare_queue.append(name)
		else:
			for index in range(GameSounds.VARIANTS):
				GameSounds._prepare_queue.append("%s|%d" % [name, index])
	var slowest := 0.0
	var steps := 0
	while not GameSounds._prepare_queue.is_empty():
		started = Time.get_ticks_usec()
		GameSounds.prepare_step()
		slowest = maxf(slowest, (Time.get_ticks_usec() - started) / 1000.0)
		steps += 1
	check(steps > list.size(), "une variante par image (%d images)" % steps)
	print("INFO: image la plus longue sans fils : %.1f ms" % slowest)
	var same_web := 0
	for name: String in list:
		var got := []
		if name.begins_with("@"):
			got = [_data_of(GameSounds.loop_stream(name.substr(1)))]
		else:
			for stream: AudioStream in GameSounds.variants(name):
				got.append(_data_of(stream))
		if got == reference[name]:
			same_web += 1
	check(same_web == list.size(), "sans fils : %d sons sur %d identiques" % [same_web, list.size()])
	# Images par seconde : « ∞ » au bout de la réglette.
	check(Settings.field_text("max_fps", 250.0) == "∞", "250 s'affiche « ∞ »")
	check(Settings.field_text("max_fps", 240.0) != "∞", "240 reste un nombre")
	check(Settings.engine_max_fps(250.0) == 0 and Settings.engine_max_fps(60.0) == 60, "∞ = sans limite pour le moteur")
	check(Settings.field_number_text("max_fps", "∞").to_float() == 250.0 and Settings.field_number_text("max_fps", "Sans limite").to_float() == 250.0, "« ∞ » et « sans limite » relus")
	# Arrêtés en route, les sons et les images du pinceau n'ont plus aucun fil ; ce qui manque se lit à la demande.
	GameSounds._prepared_files.clear()
	GameSounds.prepare()
	GameSounds.stop_preparing()
	check(GameSounds._prepare_thread == null and GameSounds.prepared_done(), "arrêtés : plus rien ne tourne")
	var MenuImages = load("res://scripts/menus/menu_images.gd")
	var images: Array = load("res://scripts/items/brush_menu.gd").IMAGES
	MenuImages.read_ahead(images)
	check(MenuImages._task < 0 and MenuImages.reading(), "les images du pinceau ont leurs propres fils")
	MenuImages.stop_reading()
	check(not MenuImages.reading() and images.all(func(name: String) -> bool: return MenuImages.texture(name) != null), "arrêtées en route : chacune se lit quand même")
	MenuImages._cache.clear()
	MenuImages.read_ahead(images)
	while MenuImages.reading():
		await process_frame
	check(not MenuImages._read.has(null) and MenuImages._read.size() == images.size(), "jusqu'au bout : les %d images sont là" % images.size())
	print("RESULT: %d sons_prets checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
