extends SceneTree
# 0.0.8.69 (demande de l'utilisateur : les sons du jeu, premier lot) :
# - quatre bus de son (Musique, Effets, Ambiance, Animaux depuis la 0.1.2.2) et leurs volumes (0 : muet) ;
# - chaque son a ses variantes (fichiers s'ils existent, sinon fabriquées par le jeu), courtes et pas muettes ;
# - les pas selon le sol (herbe ou terre, sable, pierre, neige, gravier, aiguilles), au rythme des jambes ;
# - saut, atterrissage (plouf dans l'eau), terrain creusé, cassé ou posé selon la matière ;
# - coups de hache et de pioche au moment de l'impact (world._on_strike).
const Inventory = preload("res://scripts/items/inventory.gd")
const GameSounds = preload("res://scripts/sounds/game_sounds.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const CharacterModel = preload("res://scripts/player/character_model.gd")
const CharacterRig = preload("res://scripts/player/character_rig.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const CraftingUI = preload("res://scripts/items/crafting_ui.gd")
const Rules = preload("res://scripts/items/crafting_rules.gd")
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

func frames(count: int) -> void:
	for index in range(count):
		await process_frame

func _run() -> void:
	# --- Bus et volumes ---
	GameSounds.set_volumes(60.0, 80.0, 0.0)
	check(GameSounds.BUSES.all(func(bus: String) -> bool: return AudioServer.get_bus_index(bus) > 0), "four sound buses: music, effects, ambience, animals")
	check(absf(GameSounds.volume_of("Musique") - 60.0) < 0.5 and absf(GameSounds.volume_of("Effets") - 80.0) < 0.5 and GameSounds.volume_of("Ambiance") == 0.0 and AudioServer.is_bus_mute(AudioServer.get_bus_index("Ambiance")), "each bus has its volume; 0 mutes it")
	GameSounds.set_volumes(60.0, 80.0, 70.0)
	check(not AudioServer.is_bus_mute(AudioServer.get_bus_index("Ambiance")) and AudioServer.bus_count == 5, "set again: still four buses, none muted")
	check(["music_volume", "effects_volume", "ambience_volume"].all(func(key: String) -> bool: return Settings.GENERAL_KEYS.has(key)), "the three volumes are general settings")
	# --- Les sons ---
	var needed := ["pas_herbe", "pas_terre", "pas_sable", "pas_pierre", "pas_neige", "pas_gravier", "pas_aiguilles", "pas_eau", "saut", "atterrir", "plouf", "creuser_terre", "creuser_sable", "creuser_gravier", "creuser_neige", "casser_pierre", "poser_terre", "poser_sable", "poser_pierre", "coup_hache", "casser_bois", "coup_pioche", "frapper_pierre", "gratter_terre"]
	check(needed.all(func(sound: String) -> bool: return GameSounds.has(sound)), "every sound of this lot exists (%d)" % needed.size())
	var sound_ok := true
	var total_bytes := 0
	for sound: String in needed:
		var list: Array = GameSounds.variants(sound)
		sound_ok = sound_ok and list.size() >= (1 if GameSounds.from_files(sound) else 2)
		for stream: AudioStream in list:
			var seconds := stream.get_length()
			sound_ok = sound_ok and seconds > 0.03 and seconds < 1.5
			if stream is AudioStreamWAV:
				var wav := stream as AudioStreamWAV
				total_bytes += wav.data.size()
				var loudest := 0
				for index in range(0, wav.data.size(), 2):
					loudest = maxi(loudest, absi(wav.data.decode_s16(index)))
				sound_ok = sound_ok and loudest > 3000 and loudest <= 32767
		if not GameSounds.from_files(sound) and list.size() >= 2:
			sound_ok = sound_ok and (list[0] as AudioStreamWAV).data != (list[1] as AudioStreamWAV).data
	check(sound_ok, "each sound has several short variants, never silent, different from one another")
	check(total_bytes < 1500000, "made sounds stay light in memory (%d KB)" % (total_bytes / 1024))
	check(not GameSounds.has("oiseau") and GameSounds.variants("oiseau").is_empty(), "an unknown sound: nothing")
	# Les sons venus de fichiers (CC0, assets/sounds/CREDITS.txt) : courts, mono, légers ; les autres restent fabriqués.
	var recorded := needed.filter(func(sound: String) -> bool: return GameSounds.from_files(sound))
	var made_here := needed.filter(func(sound: String) -> bool: return not GameSounds.from_files(sound))
	var files_ok := true
	var files_bytes := 0
	var files_count := 0
	# 0.0.9.43 : rangés par thème ; un fichier dans le mauvais dossier (ou oublié dans FOLDERS) ne serait jamais joué.
	var paths := []
	var misplaced := Array(DirAccess.get_files_at(GameSounds.FOLDER))
	for folder in DirAccess.get_directories_at(GameSounds.FOLDER):
		for file in DirAccess.get_files_at(GameSounds.FOLDER + folder):
			if file.ends_with(".ogg"):
				paths.append(GameSounds.FOLDER + folder + "/" + file)
	for path: String in paths:
		var parts := path.get_file().get_basename().rsplit("_", true, 1)
		if GameSounds.path_of(parts[0] if parts[-1].is_valid_int() else path.get_file().get_basename()) + ("_" + parts[-1] if parts[-1].is_valid_int() else "") + ".ogg" != path:
			misplaced.append(path)
	check(misplaced.is_empty(), "every sound file in its folder, known by the game (%s)" % str(misplaced))
	for path: String in paths:
		var file := path.get_file()
		files_count += 1
		files_bytes += FileAccess.get_file_as_bytes(path).size()
		var stream: AudioStreamOggVorbis = load(path)
		var parts := file.get_basename().rsplit("_", true, 1)
		if parts[-1].is_valid_int():
			# Un clip (<nom>_<n>.ogg) : court, d'un son connu.
			files_ok = files_ok and stream != null and stream.get_length() > 0.04 and stream.get_length() < (8.0 if GameSounds.LONG_CALLS.has(parts[0]) else 1.6) and GameSounds.MADE.has(parts[0])
		else:
			# Une boucle (<nom>.ogg, 0.0.8.70) : quelques secondes, d'une boucle connue.
			files_ok = files_ok and stream != null and stream.get_length() >= 4.0 and stream.get_length() <= 10.0 and GameSounds.MADE_LOOPS.has(file.get_basename())
	check(recorded.size() >= 17 and ["pas_herbe", "pas_pierre", "pas_eau", "coup_hache", "coup_pioche", "creuser_terre", "casser_pierre"].all(func(sound: String) -> bool: return recorded.has(sound)) and made_here.has("saut"), "%d sounds come from recordings, %d are made by the game (%s)" % [recorded.size(), made_here.size(), ", ".join(made_here)])
	# 0.0.9.7 : 3 Mo au plus (avant 2 Mo ; + 0,5 Mo pour la nature vivante : oiseaux, chouette, rossignol, grillons).
	check(files_ok and files_count >= 80 and files_bytes < 3000000, "%d sound files (short clips and a few loops), light (%d KB in all)" % [files_count, files_bytes / 1024])
	# --- Les pas au rythme des jambes ---
	var model := CharacterModel.build("boy14", "light")
	root.add_child(model)
	var rig: RefCounted = CharacterRig.new()
	rig.setup(model)
	for step in range(60):
		rig.update(1.0 / 60.0, 0.0)
	var still: int = rig.footfalls
	for step in range(120):
		rig.update(1.0 / 60.0, 4.0)
	check(still == 0 and rig.footfalls >= 5 and rig.footfalls <= 9, "feet land while walking only (%d in 2 s at 4 m/s)" % rig.footfalls)
	model.queue_free()
	# --- Dans le jeu ---
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await frames(60)
	world.player.set_physics_process(false)
	var heard: Array = world.sounds.played
	check(world.sounds != null and world.sounds.get_child_count() >= GameSounds.VOICES, "the world has its sounds (%d voices)" % GameSounds.VOICES)
	var by_ground := {SmoothTerrain.SAND: "pas_sable", SmoothTerrain.STONE: "pas_pierre", SmoothTerrain.DARK_STONE: "pas_pierre", SmoothTerrain.SNOW: "pas_neige", SmoothTerrain.GRAVEL: "pas_gravier", SmoothTerrain.NEEDLES: "pas_aiguilles", SmoothTerrain.CLAY: "pas_terre"}
	var steps_ok := true
	for kind: int in by_ground:
		world.test_ground_kind = func() -> int: return kind
		steps_ok = steps_ok and world.step_sound() == by_ground[kind]
	world.test_ground_kind = func() -> int: return -1
	steps_ok = steps_ok and world.step_sound() in ["pas_herbe", "pas_terre"]
	check(steps_ok, "steps by ground: sand, stone, snow, gravel, needles, earth, grass")
	world.test_ground_kind = func() -> int: return SmoothTerrain.SAND
	heard.clear()
	world.player.stepped.emit(false)
	world.player.jump_started.emit()
	check(heard == ["pas_sable", "saut"], "a step and a jump are heard (%s)" % str(heard))
	heard.clear()
	world._on_landed(0.1, 0.0)
	var small: Array = heard.duplicate()
	world._on_landed(2.5, 0.0)
	world._on_landed(1.0, 1.2)
	check(small.is_empty() and heard == ["atterrir", "pas_sable", "plouf"], "landing: nothing for a small step, a thud from higher, a splash in water (%s)" % str(heard))
	world.test_ground_kind = Callable()
	# Terrain creusé, cassé, posé.
	heard.clear()
	var here: Vector3 = world.player.global_position
	world._terrain_sound(false, SmoothTerrain.STONE, here)
	world._terrain_sound(false, SmoothTerrain.SAND, here)
	world._terrain_sound(false, SmoothTerrain.GRAVEL, here)
	world._terrain_sound(false, SmoothTerrain.CLAY, here)
	world._terrain_sound(true, SmoothTerrain.SAND, here)
	world._terrain_sound(true, SmoothTerrain.STONE, here)
	world._terrain_sound(true, SmoothTerrain.CLAY, here)
	check(heard == ["casser_pierre", "creuser_sable", "creuser_gravier", "creuser_terre", "poser_sable", "poser_pierre", "poser_terre"], "digging, breaking and placing sound like their matter")
	# Coups : au moment de l'impact.
	check(world.strike_sound("coup_hache", "bois") == "coup_hache" and world.strike_sound("casser_main", "bois") == "casser_bois" and world.strike_sound("coup_pioche", "pierre") == "coup_pioche" and world.strike_sound("creuser_main", "pierre") == "frapper_pierre" and world.strike_sound("creuser_main", "terre") == "gratter_terre", "each strike has its sound (axe, hands on wood, pickaxe, hands on stone or earth)")
	heard.clear()
	var time := 0.0
	var done := false
	while not done and time < 5.0:
		time += 1.0 / 60.0
		done = world._strike_progress(time - 1.0 / 60.0, time, 2.6, true, here)[0]
	check(done and heard == ["casser_bois", "casser_bois", "casser_bois"], "breaking wood by hand, 3 strikes: 3 sounds, one per impact (%s)" % str(heard))
	heard.clear()
	time = 0.0
	done = false
	while not done and time < 5.0:
		time += 1.0 / 60.0
		done = world._strike_progress(time - 1.0 / 60.0, time, 1.5, false, here, Color.GRAY, true)[0]
	check(done and heard.size() >= 2 and heard.all(func(sound: String) -> bool: return sound == "frapper_pierre"), "hitting stone: a knock at each impact, the last one left to the breaking sound (%d)" % heard.size())
	# --- 0.0.8.70 : arbres, feu, eau ---
	var more := ["arbre_craque", "arbre_tombe", "tronc_tombe", "branche_tombe", "feuilles", "feu_allume", "feu_eteint", "feu_nourrir"]
	check(more.all(func(sound: String) -> bool: return GameSounds.has(sound) and not GameSounds.variants(sound).is_empty()), "trees and fire have their sounds (%d)" % more.size())
	var loops := ["feu_boucle", "torche_boucle", "eau_riviere", "eau_lac"]
	var loops_ok := true
	for sound: String in loops:
		var stream: AudioStream = GameSounds.loop_stream(sound)
		loops_ok = loops_ok and stream != null and stream.get_length() >= 3.0
		if stream is AudioStreamWAV:
			var wav := stream as AudioStreamWAV
			# Fabriquée : elle boucle, et sa fin rejoint son début sans saut (pas plus d'écart qu'entre deux instants voisins).
			var first := wav.data.decode_s16(0)
			var last := wav.data.decode_s16(wav.data.size() - 2)
			var usual := 0
			for index in range(0, 4000, 2):
				usual = maxi(usual, absi(wav.data.decode_s16(index + 2) - wav.data.decode_s16(index)))
			loops_ok = loops_ok and wav.loop_mode == AudioStreamWAV.LOOP_FORWARD and absi(first - last) <= usual * 2
		elif stream is AudioStreamOggVorbis:
			loops_ok = loops_ok and (stream as AudioStreamOggVorbis).loop
	check(loops_ok, "looping sounds (campfire, torch, river, lake): long enough, seamless")
	# Les feux et torches allumés proches crépitent ; plus rien d'allumé : ils se taisent.
	world.ground.lit_spots = [[here + Vector3(2.0, 0.0, 0.0), true], [here + Vector3(-3.0, 0.0, 1.0), false], [here + Vector3(200.0, 0.0, 0.0), true]]
	world._ambience_wait = 0.0
	world._update_ambience(0.1)
	check(world.sounds.loop_count("feu_boucle") == 1 and world.sounds.loop_count("torche_boucle") == 1, "a lit campfire and a lit torch nearby crackle (a far one does not)")
	world.ground.lit_spots = []
	world._ambience_wait = 0.0
	world._update_ambience(0.1)
	check(world.sounds.loop_count("feu_boucle") == 0 and world.sounds.loop_count("torche_boucle") == 0, "nothing lit: silence")
	# Un feu posé qui s'éteint : on l'entend.
	heard.clear()
	world.ground.burnt_out.append(here)
	world._burn_wait = 0.0
	world._update_fire(0.1)
	check(heard.has("feu_eteint") and world.ground.burnt_out.is_empty(), "a fire going out is heard")
	# La rivière et le lac : un endroit (ou aucun), jamais d'erreur ; la boucle suit.
	var river: Array = world.river_spot(here)
	var lake: Array = world.lake_spot(here)
	world._ambience_wait = 0.0
	world._update_ambience(0.1)
	check(river.size() <= 1 and lake.size() <= 1 and world.sounds.loop_count("eau_riviere") == river.size() and world.sounds.loop_count("eau_lac") == lake.size(), "river and lake are heard when close (river: %d, lake: %d here)" % [river.size(), lake.size()])
	# --- 0.0.8.72 : inventaire, carnet, barre d'objets (au volume des menus) ---
	var interface := ["inventaire_ouvrir", "inventaire_fermer", "objet_prendre", "objet_poser", "objet_jeter", "carnet_ouvrir", "carnet_fermer", "carnet_page", "refus", "barre"]
	check(interface.all(func(sound: String) -> bool: return GameSounds.has(sound) and not GameSounds.variants(sound).is_empty()) and not GameSounds.from_files("refus") and GameSounds.from_files("objet_prendre"), "inventory and notebook have their sounds (the refusal and the bar tick made by the game)")
	# 0.0.8.86 (l'utilisateur : sons des armes « pas si bien ») : enregistrements CC0, notés dans CREDITS.txt.
	var credits := FileAccess.get_file_as_string("res://assets/sounds/CREDITS.txt")
	check(["souffle_arme", "lancer", "epieu_plante", "epieu_pierre"].all(func(sound: String) -> bool: return GameSounds.from_files(sound) and GameSounds.variants(sound).size() >= 2 and credits.contains(sound)), "weapon sounds: CC0 recordings (swing, throw, planted, on stone), credited")
	# 0.0.8.89 (#291, #292) : se faire mal (doux, sans cri), l'ortie qui pique, un outil ou un sac qui casse.
	check(["mal", "piqure", "outil_casse", "sac_casse"].all(func(sound: String) -> bool: return GameSounds.from_files(sound) and GameSounds.variants(sound).size() >= 2 and credits.contains(sound)), "hurt, nettle, broken tool and torn bag: CC0 recordings, credited")
	world.set_game_mode(Inventory.SURVIVAL)
	heard.clear()
	world.hurt(1, "ortie")
	world.hurt(1, "chute")
	check(heard == ["piqure", "mal"], "the nettle stings, a fall thuds (%s)" % str(heard))
	world.health.value = 100
	for index in range(Inventory.BAR_SIZE):
		world.inventory._store().bar[index] = {}
	world.inventory.put("bar", 2, {"objet": "caillou", "pile": [{"taille": 2, "forme": 3}]})
	heard.clear()
	world.open_inventory()
	world.inventory_ui._slot_click(MOUSE_BUTTON_LEFT, "bar", 2)
	var taken: bool = world.inventory_ui.cursor_item.get("objet", "") == "caillou"
	world.inventory_ui._put_cursor("bar", 3)
	world.close_inventory(false)
	check(taken and heard == ["inventaire_ouvrir", "objet_prendre", "objet_poser", "inventaire_fermer"], "inventory: open, take, put down, close (%s)" % str(heard))
	heard.clear()
	world.inventory_ui.sounded.emit("refus")
	world.select_slot(3)
	world.cycle_slot(1)
	world.open_notebook()
	world.close_notebook(false)
	check(heard == ["refus", "barre", "barre", "carnet_ouvrir", "carnet_fermer"], "a refusal, the bar, the notebook (%s)" % str(heard))
	# Le volume des menus les règle ; à 0 : rien ne joue.
	GameSounds.set_ui_volume(0.0)
	world.play_ui("objet_prendre")
	var silent: bool = world.sounds._ui_voices.all(func(voice: AudioStreamPlayer) -> bool: return not voice.playing or voice.stream == null or voice.volume_db > -100.0) and GameSounds.ui_gain == 0.0
	GameSounds.set_ui_volume(60.0)
	world.play_ui("objet_prendre")
	check(silent and is_equal_approx(GameSounds.ui_gain, 0.6) and world.sounds._ui_voices.any(func(voice: AudioStreamPlayer) -> bool: return voice.stream != null), "they follow the menu volume (0: silent)")
	# --- 0.0.8.76 : les sons des gestes ---
	var gestures := ["croquer", "ranger", "tailler", "fendre", "ecorcer", "casser_coque", "serrer_lien", "ficelle", "tresser", "assembler"]
	check(gestures.all(func(sound: String) -> bool: return GameSounds.has(sound) and not GameSounds.variants(sound).is_empty()) and gestures.filter(func(sound: String) -> bool: return GameSounds.from_files(sound)).size() == 8 and not GameSounds.from_files("tailler"), "gestures have their sounds (%d, 8 recorded, knapping made by the game)" % gestures.size())
	var every_action: bool = Rules.ACTIONS.all(func(name: String) -> bool: return not CraftingUI.impact_sound(name).is_empty() and GameSounds.has(str(CraftingUI.impact_sound(name)[0])))
	check(every_action and CraftingUI.impact_sound("ecorcer", true)[0] == "casser_coque" and CraftingUI.impact_sound("ecorcer")[0] == "ecorcer" and CraftingUI.impact_sound("tailler")[0] == "tailler", "every crafting action has a sound (shelling: the shell cracks)")
	world._prepare_crafting()
	heard.clear()
	for name: String in ["tailler", "fendre", "ficeler", "tresser"]:
		world.crafting_ui.action = name
		world.crafting_ui.gesture_impact.emit(name)
	check(heard == ["tailler", "fendre", "ficelle", "tresser"] and world.sounds._near_voices.size() == GameSounds.NEAR_VOICES, "crafting: each noted moment is heard, close by (%s)" % str(heard))
	world.crafting_ui.action = ""
	heard.clear()
	world.player.gesture_impact.emit("manger", "G")
	world.player.gesture_impact.emit("prendre", "G")
	world.player.gesture_impact.emit("coup_hache", "G")
	check(heard == ["croquer", "ranger"], "a bite is heard, and the hand reaching a pocket (%s)" % str(heard))
	var by_item := {"caillou_silex": "poser_pierre", "eclat_silex": "poser_pierre", "hache_pierre": "poser_pierre", "branche": "branche_tombe", "hache_a_ficeler": "branche_tombe", "fibre_lin": "feuilles", "pomme": "poser_terre"}
	var items_ok := true
	for id: String in by_item:
		items_ok = items_ok and world.item_sound({"objet": id})[0] == by_item[id]
	check(items_ok, "putting down or picking up sounds like the object (stone, wood, fibre, fruit)")
	heard.clear()
	world._grab_gesture({"objet": "caillou"}, here)
	world.player.hand_view.place(0.0)
	world._terrain_sound(true, SmoothTerrain.CLAY, here)
	check(heard == ["poser_pierre", "poser_terre"] and world.player.hand_view.clock.active(), "picking up and placing: heard when the hand touches (%s)" % str(heard))
	# --- 0.0.8.77 : nage, sous l'eau, grottes ---
	var water := ["nage", "plonger", "emerger", "sortir_eau", "bulles", "goutte"]
	check(water.all(func(sound: String) -> bool: return GameSounds.from_files(sound) and not GameSounds.variants(sound).is_empty()) and GameSounds.has_loop("sous_eau") and GameSounds.has_loop("grotte") and GameSounds.loop_stream("grotte") is AudioStreamOggVorbis, "swimming, underwater and caves have recorded sounds")
	GameSounds.set_muffle(1.0)
	var muffled := true
	for name: String in ["Effets", "Ambiance", "Musique"]:
		var bus := AudioServer.get_bus_index(name)
		var low := false
		for index in range(AudioServer.get_bus_effect_count(bus)):
			var effect := AudioServer.get_bus_effect(bus, index)
			if effect is AudioEffectLowPassFilter and AudioServer.is_bus_effect_enabled(bus, index) and (effect as AudioEffectLowPassFilter).cutoff_hz < 1000.0:
				low = true
		muffled = muffled and low == (name != "Musique")
	GameSounds.set_muffle(0.0)
	# 0.0.8.79 : l'écho des grottes est aussi sur Effets (plus sur Master) : seul le filtre compte.
	var effects_bus := AudioServer.get_bus_index("Effets")
	var clear := not range(AudioServer.get_bus_effect_count(effects_bus)).any(func(index: int) -> bool: return AudioServer.get_bus_effect(effects_bus, index) is AudioEffectLowPassFilter and AudioServer.is_bus_effect_enabled(effects_bus, index))
	check(muffled and clear, "under water, effects and ambience are muffled (music is not); back up: clear again")
	heard.clear()
	world.player.swimming = true
	world.player.velocity = Vector3(2.0, 0.0, 0.0)
	world._was_swimming = true
	world._stroke_wait = 0.0
	world._update_water_sounds(0.1)
	world.underwater = true
	world._bubbles_wait = 0.0
	world._update_water_sounds(0.1)
	var under_ok: bool = world.sounds.bed_gain("sous_eau") > 0.0 and world._muffle > 0.0
	world.underwater = false
	world.player.swimming = false
	world.player.velocity = Vector3.ZERO
	world._update_water_sounds(0.3)
	check(heard.has("nage") and heard.has("bulles") and heard.has("sortir_eau") and under_ok and world.sounds.bed_gain("sous_eau") == 0.0, "a stroke while swimming, bubbles and a dull hum under water, dripping when leaving the water (%s)" % str(heard))
	world.sky_open = 0.0
	world._update_cave_sound(0.1)
	var in_cave: float = world.sounds.bed_gain("grotte")
	world.sky_open = 1.0
	world._update_cave_sound(0.1)
	check(in_cave > 0.0 and in_cave <= 0.3 and world.sounds.bed_gain("grotte") == 0.0, "deep in a cave: a low hum all around (%.2f), none outside" % in_cave)
	# --- 0.0.8.80 : feuillage des arbres et récolte ---
	var leafy := ["feuillage", "chute_feuillage", "tirer_tiges", "arracher", "arracher_liane"]
	check(leafy.all(func(sound: String) -> bool: return GameSounds.from_files(sound) and not GameSounds.variants(sound).is_empty()), "foliage and harvest have recorded sounds")
	heard.clear()
	world._tug_sound(0.38, 0.40)
	world._tug_sound(0.10, 0.12)
	world._pulled_sound()
	world._pulled_sound(true)
	check(heard == ["tirer_tiges", "arracher", "arracher_liane"], "harvest: stems rustle at each tug, then a pull (a vine: longer) (%s)" % str(heard))
	var Trees = load("res://scripts/nature/trees.gd")
	var tree: StaticBody3D = Trees.tree_body(0, 4)
	world.add_child(tree)
	var spot: Vector3 = world.player.global_position + Vector3(30.0, 0.0, 30.0)
	tree.global_position = spot
	world.player.set_physics_process(false)
	await frames(3)
	var crown: Dictionary = world._tree_hit(tree, spot, Vector3.FORWARD, 0.0)
	var inside: Vector3 = spot + Vector3(0.3, (float(crown.crown_from) + float(crown.length)) * 0.5, 0.0)
	check(world.foliage_at(inside) and not world.foliage_at(spot + Vector3(float(crown.crown_radius) + 3.0, float(crown.crown_from), 0.0)), "inside a tree's crown: in the foliage; beside it: not")
	heard.clear()
	world.player.global_position = inside - Vector3.UP * 0.9
	world.player.velocity = Vector3(0.0, -6.0, 0.0)
	world.in_foliage = false
	world._foliage_check = 0.0
	world._foliage_big_wait = 0.0
	world._update_foliage_sounds(0.05)
	world.player.velocity = Vector3(2.5, 0.0, 0.0)
	world._foliage_wait = 0.0
	world._update_foliage_sounds(0.05)
	check(heard == ["chute_feuillage", "feuillage"], "falling into the foliage: a big rustle; moving in it: leaves rustle (%s)" % str(heard))
	tree.queue_free()
	GameSounds.set_muffle(0.0)
	world.queue_free()
	await frames(2)
	print("RESULT: %d sounds checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
