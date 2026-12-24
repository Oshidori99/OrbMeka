extends SceneTree
# 0.1.2.2 (#290) : Paramètres → Son : volume général et un volume par type, chacun coupé puis remis au même volume d'un clic ;
# un exemple, une fois, en lâchant une barre ; étouffé sous l'eau et écho des grottes, à garder ou non ; anciens fichiers relus.
const Settings = preload("res://scripts/menus/user_settings.gd")
const GameSounds = preload("res://scripts/sounds/game_sounds.gd")
const GameMusic = preload("res://scripts/sounds/game_music.gd")
const Essais = preload("res://tools/essais.gd")
const TYPES := ["master", "music", "ambience", "effects", "animals", "character", "menu"]
const TYPE_BUSES := {"music": "Musique", "ambience": "Ambiance", "effects": "Effets", "animals": "Animaux"}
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

func master() -> float:
	return db_to_linear(AudioServer.get_bus_volume_db(0)) * 100.0

func near(value: float, wanted: float) -> bool:
	return absf(value - wanted) < 0.6

func mouse(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	event.global_position = at
	root.push_input(event)

func has_effect(bus_name: String, kind: Variant) -> bool:
	var bus := AudioServer.get_bus_index(bus_name)
	return range(AudioServer.get_bus_effect_count(bus)).any(func(index: int) -> bool: return is_instance_of(AudioServer.get_bus_effect(bus, index), kind) and AudioServer.is_bus_effect_enabled(bus, index))

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var fixture := Essais.dossier("sound-menu").path_join("essai.json")
	# --- Fichier d'une version d'avant ---
	var blank := Settings.new(fixture)
	check(TYPES.all(func(type: String) -> bool: return blank.values[type + "_on"] == "on") and blank.values.master_volume == 100.0 and blank.values.animals_volume == blank.values.effects_volume, "new player: nothing cut, general volume at 100 %, animals like the actions")
	var file := FileAccess.open(blank.file_path("general"), FileAccess.WRITE)
	file.store_string('{"music_volume": 35.0, "effects_volume": 20.0, "ambience_volume": 45.0, "menu_volume": 10.0, "character_volume": 55.0}')
	file.close()
	var settings := Settings.new(fixture)
	check(settings.load_notice.is_empty() and settings.values.music_volume == 35.0 and settings.values.effects_volume == 20.0 and settings.values.ambience_volume == 45.0 and settings.values.menu_volume == 10.0 and settings.values.character_volume == 55.0, "file of an earlier version: read without a warning, every volume kept")
	check(settings.values.animals_volume == 20.0 and settings.values.master_volume == 100.0, "its animals sound as before (they followed the actions)")
	# --- La page ---
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = settings
	app.catalog = load("res://scripts/world/world_catalog.gd").new(fixture + ".worlds")
	app._world_asked = true
	root.add_child(app)
	current_scene = app
	await process_frame
	app.show_page("settings")
	# 0.1.2.3 (#429) : un dossier à part, avec trois sous-menus ; le premier s'ouvre tout de suite.
	app.settings_tabs.sound.pressed.emit()
	await process_frame
	check(app.settings_tabs.sound.text == "Son" and app.settings_tabs.sound.icon == app.MenuImages.texture("reglage_son") and app.settings_tabs.sound.icon != null and app.settings_column_title.text == "Son", "Son: a folder of its own, with its picture")
	check(app.settings_pages.sound.keys() == ["Volumes", "Appareil", "Sous l'eau et en grotte"] and app.settings_page == "Volumes" and app.settings_pages.sound.values().all(func(entry: Dictionary) -> bool: return entry.tab.icon != null), "its sub-menus: volumes, device, under water and in caves, each with a picture")
	check(not app.settings_pages.general.has("Son") and not app.settings_sections.general.is_ancestor_of(app.setting_sliders.master_volume), "nothing left in Paramètres généraux")
	check(app.sound_pages(true, false).keys() == ["Volumes"] and app.sound_pages(true, true).keys() == ["Volumes", "Sous l'eau et en grotte"], "Web: no sub-menu for what the browser does not have")
	check(near(GameSounds.volume_of("Musique"), 35.0) and near(GameSounds.volume_of("Effets"), 20.0) and near(GameSounds.volume_of("Ambiance"), 45.0) and near(GameSounds.volume_of("Animaux"), 20.0) and near(master(), 100.0), "the volumes of the earlier version are heard the same")
	var category: Dictionary = app.SOUND_PAGES.Volumes[1].Volumes
	check(category.keys == TYPES.map(func(type: String) -> String: return type + "_volume"), "general volume first, then one bar per type")
	check(TYPES.all(func(type: String) -> bool: return app.sound_buttons[type].is_visible_in_tree() and app.sound_buttons[type].icon != null and app.sound_buttons[type].text.is_empty() and app.sound_buttons[type].get_index() == app.setting_sliders[type + "_volume"].get_index() - 1), "a loudspeaker (picture only) just before each bar")
	app.show_settings_page("Appareil")
	check(app.sound_output_list.is_visible_in_tree() and app.sound_output_list.item_count > 0 and not app.sound_buttons.master.is_visible_in_tree(), "the device has its own page, its list already filled")
	app.show_settings_page("Sous l'eau et en grotte")
	check(app.choice_switches.water_muffle.is_visible_in_tree() and app.choice_switches.cave_echo.is_visible_in_tree(), "two switches: under water, in caves")
	app.show_settings_page("Volumes")
	await process_frame
	# --- Chaque type sur son bus ---
	var values := {"master_volume": 90.0, "music_volume": 11.0, "ambience_volume": 22.0, "effects_volume": 33.0, "animals_volume": 44.0, "character_volume": 50.0, "menu_volume": 66.0}
	for key in values:
		app.setting_sliders[key].value = values[key]
	check(values.keys().all(func(key: String) -> bool: return settings.values[key] == values[key]), "each bar saves its own type")
	check(TYPE_BUSES.keys().all(func(type: String) -> bool: return near(GameSounds.volume_of(TYPE_BUSES[type]), values[type + "_volume"])) and near(master(), 90.0), "each type on its bus, the general volume on the main one")
	check(near(app.menu_sounds.volume, 66.0) and near(GameSounds.ui_gain * 100.0, 66.0), "menus: buttons, inventory and notebook")
	check(near(app.character_voices.volume, 45.0) and near(db_to_linear(app.character_voices.animal_player.volume_db) * 100.0, 50.0), "characters: the computer voice counts the general volume, the animal calls get it from the main bus")
	check(app.menu_sounds.examples.is_empty(), "nothing is played while the bars move")
	# --- Couper, remettre ---
	for type: String in TYPE_BUSES:
		app.sound_buttons[type].button_pressed = false
		app.sound_buttons[type].pressed.emit()
		var cut: bool = GameSounds.volume_of(TYPE_BUSES[type]) == 0.0 and settings.values[type + "_volume"] == values[type + "_volume"] and TYPE_BUSES.keys().all(func(other: String) -> bool: return other == type or GameSounds.volume_of(TYPE_BUSES[other]) > 0.0)
		check(cut and app.sound_buttons[type].tooltip_text.ends_with("remettre"), "%s: cut alone, its volume kept" % type)
		var reread := Settings.new(fixture)
		check(reread.values[type + "_on"] == "off" and reread.values[type + "_volume"] == values[type + "_volume"], "%s: still cut after a restart, volume remembered" % type)
		app.sound_buttons[type].button_pressed = true
		app.sound_buttons[type].pressed.emit()
		check(near(GameSounds.volume_of(TYPE_BUSES[type]), values[type + "_volume"]) and app.setting_sliders[type + "_volume"].value == values[type + "_volume"], "%s: back at the very same volume" % type)
	app._choose("menu_on", "off")
	app._choose("character_on", "off")
	check(app.menu_sounds.volume == 0.0 and GameSounds.ui_gain == 0.0 and app.character_voices.volume == 0.0, "menus and characters cut")
	app._choose("menu_on", "on")
	app._choose("character_on", "on")
	check(near(app.menu_sounds.volume, 66.0) and near(app.character_voices.volume, 45.0), "menus and characters back")
	app._choose("master_on", "off")
	check(master() < 0.02 and app.character_voices.volume == 0.0 and near(GameSounds.volume_of("Musique"), 11.0), "general cut: everything silent, the other volumes untouched")
	app._choose("master_on", "on")
	check(near(master(), 90.0), "general back")
	# --- Exemples ---
	var sounds: Node = app.menu_sounds
	GameMusic.of(app).playing = ""
	for type: String in ["master", "music", "ambience", "effects", "animals"]:
		sounds.examples.clear()
		var slider: HSlider = app.setting_sliders[type + "_volume"]
		slider.drag_started.emit()
		for step in range(8):
			slider.value = 40.0 + step
		var during: int = sounds.examples.size()
		slider.drag_ended.emit(true)
		check(during == 0 and sounds.examples == [TYPE_BUSES.get(type, "Master")] and sounds._example.stream != null and sounds._example.playing, "%s: one example, on its bus, when the bar is let go" % type)
	# Le vrai geste, à la souris : appuyer sur la barre, glisser, lâcher.
	sounds.examples.clear()
	var bar: Rect2 = app.setting_sliders.animals_volume.get_global_rect()
	mouse(bar.get_center(), true)
	for step in range(6):
		var move := InputEventMouseMotion.new()
		move.position = bar.get_center() + Vector2(4.0 * step, 0.0)
		move.global_position = move.position
		move.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(move)
	var sliding: bool = sounds.examples.is_empty() and settings.values.animals_volume > 50.0
	mouse(bar.get_center() + Vector2(20.0, 0.0), false)
	check(sliding and sounds.examples == ["Animaux"], "with the mouse: press, slide, let go: one example (%s, %s %%)" % [sounds.examples, settings.values.animals_volume])
	sounds.played.clear()
	app.setting_sliders.menu_volume.drag_ended.emit(true)
	check(sounds.played == ["click"], "menus: the click itself")
	app.character_voices.last = {}
	app.setting_sliders.character_volume.drag_ended.emit(true)
	check(app.character_voices.last.get("character") == settings.values.character, "characters: the chosen one speaks")
	sounds.examples.clear()
	GameMusic.of(app).playing = "accueil"
	app.setting_sliders.music_volume.drag_ended.emit(true)
	check(sounds.examples.is_empty(), "music already playing: it is its own example")
	app._choose("animals_on", "off")
	app.setting_sliders.animals_volume.drag_ended.emit(true)
	app.setting_sliders.effects_volume.value = 0.0
	app.setting_sliders.effects_volume.drag_ended.emit(true)
	app._choose("master_on", "off")
	app.setting_sliders.ambience_volume.drag_ended.emit(true)
	check(sounds.examples.is_empty(), "cut, at 0, or everything cut: no example")
	# --- ↻ ---
	app.setting_resets.animals_volume.pressed.emit()
	check(settings.values.animals_on == "on" and settings.values.animals_volume == 80.0 and settings.values.master_on == "off", "↻ of a line: its volume and its sound back, not the others")
	app._choose("music_on", "off")
	app.category_resets.Volumes.pressed.emit()
	check(TYPES.all(func(type: String) -> bool: return settings.values[type + "_on"] == "on" and settings.values[type + "_volume"] == Settings.default_of(type + "_volume")), "↻ of the category: everything back")
	# --- Sous l'eau, en grotte ---
	GameSounds.set_muffle(1.0)
	check(["Effets", "Ambiance", "Animaux"].all(func(bus: String) -> bool: return has_effect(bus, AudioEffectLowPassFilter)) and not has_effect("Musique", AudioEffectLowPassFilter), "under water: muffled, animals too")
	app._choose("water_muffle", "off")
	check(not has_effect("Effets", AudioEffectLowPassFilter) and not has_effect("Animaux", AudioEffectLowPassFilter), "switched off under water: clear at once")
	app._choose("water_muffle", "on")
	check(has_effect("Effets", AudioEffectLowPassFilter), "switched on again: muffled at once")
	GameSounds.set_muffle(0.0)
	# Comme la partie (world_survival.gd) : sa réverbération sur « Effets » et « Ambiance ».
	var game := GameSounds.new()
	root.add_child(game)
	var echo := AudioEffectReverb.new()
	for bus_name: String in ["Effets", "Ambiance"]:
		AudioServer.add_bus_effect(AudioServer.get_bus_index(bus_name), echo)
	await process_frame
	await process_frame
	check(["Effets", "Ambiance", "Animaux"].all(func(bus: String) -> bool: return has_effect(bus, AudioEffectReverb)), "caves: the echo of the game, on the animals too")
	app._choose("cave_echo", "off")
	check(["Effets", "Ambiance", "Animaux"].all(func(bus: String) -> bool: return not has_effect(bus, AudioEffectReverb)), "switched off: no echo")
	app._choose("cave_echo", "on")
	check(has_effect("Effets", AudioEffectReverb) and has_effect("Animaux", AudioEffectReverb), "switched on again: echo")
	# --- Les sons des animaux vont sur leur bus ---
	game.play("ecureuil_content", Vector3.ZERO)
	game.play("renard_glapit", Vector3.ZERO)
	game.play("pas_herbe", Vector3.ZERO)
	game.play("oiseau_chant", Vector3.ZERO, 0.0, 0.0, "Ambiance")
	check(game._voices.slice(0, 4).map(func(voice: AudioStreamPlayer3D) -> String: return voice.bus) == ["Animaux", "Animaux", "Effets", "Ambiance"], "animals on their bus, steps with the actions, birds with nature")
	game.set_loop("brioche_ronron", [Vector3.ZERO])
	game.set_loop("feu_boucle", [Vector3.ZERO])
	check(game._loops.brioche_ronron[0].bus == "Animaux" and game._loops.feu_boucle[0].bus == "Ambiance", "Nekoshi's purr with the animals, the fire with the ambience")
	check(GameSounds.MADE_ANIMALS.all(func(sound: String) -> bool: return GameSounds.MADE.has(sound)), "every listed animal sound exists")
	game.free()
	check(not has_effect("Animaux", AudioEffectReverb), "leaving the game takes the echo off the animals")
	for bus_name: String in ["Effets", "Ambiance"]:
		var bus := AudioServer.get_bus_index(bus_name)
		for index in range(AudioServer.get_bus_effect_count(bus) - 1, -1, -1):
			if AudioServer.get_bus_effect(bus, index) == echo:
				AudioServer.remove_bus_effect(bus, index)
	# --- Bouger la barre d'un son coupé le remet ---
	app._choose("animals_on", "off")
	app.setting_sliders.animals_volume.drag_started.emit()
	check(settings.values.animals_on == "on" and app.sound_buttons.animals.button_pressed, "dragging the bar of a cut sound puts it back")
	# --- L'appareil qui joue le son ---
	app._fill_sound_outputs(PackedStringArray(["Default", "Casque", "Écran"]))
	var list: OptionButton = app.sound_output_list
	check(list.item_count == 3 and list.selected == 0 and list.get_item_text(1) == "Casque", "sound output: the computer's own first, then each device")
	app.choose_sound_output("Casque")
	check(Settings.new(fixture).sound_output == "Casque" and AudioServer.output_device == "Default", "chosen device kept after a restart; unplugged: the computer's own plays")
	app._fill_sound_outputs(PackedStringArray(["Default"]))
	check(list.get_item_text(list.selected) == "Casque (débranché)", "an unplugged device is shown as such")
	app.reset_category("Volumes")
	check(settings.sound_output == "Casque", "↻ of the volumes leaves the device alone")
	app.category_resets.Appareil.pressed.emit()
	check(settings.sound_output.is_empty() and Settings.new(fixture).sound_output.is_empty() and list.selected == 0, "↻ gives the sound back to the computer's own device")
	root.remove_child(app)
	app.queue_free()
	await process_frame
	# --- Web (0.1.2.3, #429) : les volumes seuls, sans sous-menus ; tout le reste marche pareil ---
	var web := GDScript.new()
	web.source_code = "extends \"res://scripts/menus/app.gd\"\nfunc _build_sound_section(parent: Node, _list := {}) -> void:\n\tsuper(parent, sound_pages(true, false))\n"
	web.reload()
	app = load("res://scenes/main.tscn").instantiate()
	app.set_script(web)
	app.settings = Settings.new(fixture)
	app.catalog = load("res://scripts/world/world_catalog.gd").new(fixture + ".worlds")
	app._world_asked = true
	root.add_child(app)
	current_scene = app
	await process_frame
	app.show_page("settings")
	app.settings_tabs.sound.pressed.emit()
	await process_frame
	check(app.settings_main.visible and not app.settings_pages.has("sound") and app.sound_buttons.master.is_visible_in_tree() and app.sound_output_list == null and not app.choice_switches.has("water_muffle"), "Web: Son opens directly on the volumes, no empty sub-menu")
	app.setting_sliders.music_volume.value = 12.0
	check(app.settings.values.music_volume == 12.0 and Settings.new(fixture).values.music_volume == 12.0 and Settings.new(fixture).values.water_muffle == "on", "Web: volumes saved, the hidden switches keep their value")
	root.remove_child(app)
	app.queue_free()
	await process_frame
	Essais.effacer("sound-menu")
	print("RESULT: %d sound menu checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
