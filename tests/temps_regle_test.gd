extends SceneTree
# 0.1.2.3 (#199, demande de l'utilisateur) : régler l'heure et le jour du monde. Le temps d'origine n'est jamais perdu, le
# ciel change tout de suite (même en pause), l'écart est sauvegardé, les animaux comptent leurs jours sur le temps d'origine.
# 0.1.2.4 : figer l'heure (_hold) : elle s'arrête, le temps d'origine continue ; enregistrer, rouvrir, défiger : aucun saut.
const DayNight = preload("res://scripts/nature/day_night.gd")
const CommandTime = preload("res://scripts/menus/commands/command_time.gd")
const Animals = preload("res://scripts/animals/animals.gd")
const Species = preload("res://scripts/animals/animal_species.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const Store = preload("res://scripts/world/world_store.gd")
const Rules = preload("res://scripts/world/rules.gd")
const FOLDER := "res://.godot/essais/temps_regle"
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

func frames(count: int) -> void:
	for index in range(count):
		await process_frame

func open_world(saved: Dictionary = {}) -> Node3D:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	var path := FOLDER.path_join(Store.PLAYER_FILE)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not saved.is_empty():
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(JSON.stringify(saved))
		file.close()
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	world.terrain_seed = 2114718997
	world.generation_options = Generation.defaults()
	world.load_distance = 4
	world.save_folder = FOLDER
	root.add_child(world)
	return world

func close_world(world: Node3D) -> void:
	world.queue_free()
	await frames(3)

func shown(world: Node3D) -> float:
	return world.day_count * 1440.0 + world.day_time

func normal(world: Node3D) -> float:
	return world.normal_day * 1440.0 + world.normal_time

# L'écart est toujours juste : la minute affichée moins la minute d'origine (à moins d'une minute, les secondes à part).
func whole_gap(world: Node3D) -> bool:
	return absf(shown(world) - normal(world) - world.time_shift) < 1.0

# 0.1.2.5 (#432) : « Toujours le jour » changé en pause dans Paramètres → Monde, puis le monde quitté sans reprendre la partie : le temps
# n'avance pas en pause, le monde rouvert repart quand même de l'heure normale (avec son écart), pas de midi.
func _left_in_pause() -> void:
	Rules.leave()
	for gap: int in [0, 200]:
		var world := open_world()
		await frames(5)
		paused = true
		world.long_first_day = false
		world.day_count = 4
		world.day_time = 1130.0
		world.time_shift = gap
		world.set_world_time_options("cycle", 24, 28)
		world._update_day(0.0)
		world.set_world_time_options("day", 24, 28)
		world._update_day(60.0)
		var origin := normal(world)
		world.set_world_time_options("cycle", 24, 28)
		var saved: Dictionary = JSON.parse_string(JSON.stringify(world.player_data()))
		paused = false
		await close_world(world)
		world = open_world(saved)
		paused = true
		await frames(3)
		world._update_day(0.0)
		check(absf(normal(world) - origin) < 1.0 and absf(shown(world) - origin - gap) < 1.0 and world.time_shift == gap, "always day left in pause, world closed: opened again at the original time, gap %d (%.0f, wanted %.0f)" % [gap, shown(world), origin + gap])
		# L'inverse : figé en pause, quitté, rouvert, puis défiger : l'heure d'avant.
		var before := shown(world)
		world.set_world_time_options("day", 24, 28)
		saved = JSON.parse_string(JSON.stringify(world.player_data()))
		paused = false
		await close_world(world)
		world = open_world(saved)
		paused = true
		await frames(3)
		world.set_world_time_options("day", 24, 28)
		world._update_day(0.0)
		world.set_world_time_options("cycle", 24, 28)
		world._update_day(0.0)
		check(absf(shown(world) - before) < 1.0, "always day chosen in pause, world closed: the hour before comes back, gap %d (%.0f, wanted %.0f)" % [gap, shown(world), before])
		paused = false
		await close_world(world)

func _hold() -> void:
	Rules.leave()
	var world := open_world()
	await frames(5)
	paused = true
	world.long_first_day = false
	world.day_count = 4
	world.day_time = 1130.7
	world._update_day(0.0)
	var start := normal(world)
	var animals: Node = world.animals
	Rules.enter({"temps/figee": 1.0}, true)
	world._update_day(0.4)
	var light: Array = world._lit_key
	var steady := true
	for step in range(500):
		world._update_day(7.3)
		steady = steady and world.day_time == 1130.7 and world.day_count == 4 and whole_gap(world) and absf(world.game_minutes() - normal(world)) < 0.001 and world.origin_day() == world.normal_day and animals.minutes_now() == world.game_minutes() and animals.origin_day() == world.normal_day
	check(steady and world._lit_key == light, "frozen: the hour and the day stay, the light is not computed again, the animals follow the original time")
	check(absf(normal(world) - start - 3650.4) < 0.01 and world.normal_day == 7 and world.time_changed(), "frozen: the original time goes on, past midnight (%.1f minutes)" % (normal(world) - start))
	# Régler à la main, figé.
	var origin := normal(world)
	check(world.set_clock(23, 59) and world.set_day(12) and world.day_count == 11 and int(world.day_time) == 1439 and normal(world) == origin and whole_gap(world), "frozen: the hour and the day can be set, the original time does not move")
	world._update_day(90.0)
	check(world.day_count == 11 and int(world.day_time) == 1439 and absf(normal(world) - origin - 90.0) < 0.001 and world.reset_time() and not world.time_changed() and floori(shown(world)) == floori(normal(world)), "still frozen there; « Temps d'origine »: the original minute")
	# Enregistrer, rouvrir : encore figé, puis réveillé ou endormi. 23 h 59 et 58 s : la minute ne change pas.
	world.set_clock(23, 59)
	world.set_day(12)
	world.day_time = 1439.98
	world._update_day(600.0)
	var kept := normal(world)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(world.player_data()))
	check(saved.heure_figee == true and saved.jour_fige == false, "saved as frozen")
	paused = false
	await close_world(world)
	world = open_world(saved)
	paused = true
	check(world.time_held and world.day_count == 11 and int(world.day_time) == 1439 and absf(normal(world) - kept) < 0.11 and whole_gap(world), "reopened: the same hour and day, the original time kept")
	kept = normal(world)
	world._update_day(300.0)
	check(world.day_count == 11 and int(world.day_time) == 1439 and absf(normal(world) - kept - 300.0) < 0.001, "reopened: still frozen, the original time goes on")
	# Défiger : réglages endormis (Survie sans mode développeur), puis réveillés.
	var before := world.game_minutes() as float
	Rules.wake(false)
	world._update_day(0.0)
	check(not world.time_held and world.day_count == 11 and int(world.day_time) == 1439 and absf(normal(world) - before) < 0.001 and absf(world.game_minutes() - before) < 0.001 and absf(shown(world) - normal(world) - world.time_shift) < 0.001, "asleep: it goes on from the minute shown, the original time without a jump")
	world._update_day(120.0)
	check(world.day_count == 12 and int(world.day_time) in [119, 120] and absf(normal(world) - before - 120.0) < 0.001, "both run again")
	Rules.wake(true)
	var there := shown(world)
	world._update_day(60.0)
	check(world.time_held and shown(world) == there and absf(normal(world) - before - 180.0) < 0.001, "awake: frozen again, where it is")
	# Défigé en pause, puis réglé avant que le monde avance.
	Rules.leave()
	check(world.set_clock(8, 0) and absf(normal(world) - before - 180.0) < 0.001, "unfrozen in pause, then set: the original time does not move")
	world._update_day(0.0)
	check(int(world.day_time) == 480 and absf(normal(world) - before - 180.0) < 0.001, "8 H, and it runs")
	# « Toujours le jour » passe avant : comme sans le gel.
	Rules.enter({"temps/figee": 1.0}, true)
	world._update_day(45.0)
	var gap: int = world.time_shift
	var from := normal(world)
	world.set_world_time_options("day", 24, 28)
	world._update_day(10.0)
	check(world.day_time == 720.0 and not world.hour_frozen() and not world.set_clock(3, 0) and not world.reset_time() and absf(normal(world) - from - 10.0) < 0.001 and world.time_shift == gap, "always day first: noon, nothing to set")
	check(world.player_data().jour_fige and not world.player_data().heure_figee, "always day: saved as before")
	world.set_world_time_options("cycle", 24, 28)
	world._update_day(0.0)
	var resumed := shown(world)
	check(absf(resumed - normal(world) - gap) < 0.001, "always day left: from the original time with its gap, as before")
	world._update_day(30.0)
	check(world.time_held and shown(world) == resumed and absf(normal(world) - from - 40.0) < 0.001, "and frozen there")
	# Rouvert sans le réglage (monde quitté figé, réglage éteint) : il repart.
	saved = JSON.parse_string(JSON.stringify(world.player_data()))
	paused = false
	await close_world(world)
	Rules.leave()
	world = open_world(saved)
	paused = true
	var opened := floori(shown(world))
	kept = normal(world)
	world._update_day(0.0)
	check(not world.time_held and floori(shown(world)) == opened and absf(normal(world) - kept) < 0.001 and whole_gap(world), "reopened with the setting off: it runs from there")
	paused = false
	await close_world(world)
	Rules.leave()

func _run() -> void:
	var world := open_world()
	await frames(5)
	paused = true
	# --- Valeurs, bornes, écart ---
	world.long_first_day = false
	world.day_count = 2
	world.day_time = 601.4
	world._update_day(0.0)
	check(not world.time_changed() and world.origin_day() == 2 and world.origin_time() == world.day_time and world.game_minutes() == 2 * 1440.0 + 601.4, "nothing changed: the original time is the shown one, exactly")
	var before := shown(world)
	var refused := true
	for wrong in [[-1, 0], [24, 0], [5, -1], [5, 60]]:
		refused = refused and not world.set_clock(wrong[0], wrong[1])
	for wrong in [0, -3, world.LAST_DAY + 1]:
		refused = refused and not world.set_day(wrong)
	check(refused and shown(world) == before and not world.time_changed(), "out of range: refused, nothing moves")
	check(world.set_clock(9, 7) and world.clock_label.text == "09h07, jour 3\nnormalement : 10h01, jour 3", "09 H 07: the clock at once, the original time under it (%s)" % world.clock_label.text.replace("\n", " / "))
	check(world.set_day(53) and world.day_count == 52 and world.normal_day == 2 and world.time_changed(), "day 53: the original day stays 3")
	world._update_day(30.0)
	check(absf(shown(world) - normal(world) - (50 * 1440.0 - 54.0)) < 0.001 and absf(normal(world) - before - 30.0) < 0.001, "time runs: both go on, the same gap")
	for step in range(30):
		world._update_day(60.0)
	check(absf(normal(world) - before - 1830.0) < 0.001 and absf(shown(world) - normal(world) - (50 * 1440.0 - 54.0)) < 0.001, "past midnight on both sides: still the same gap")
	# --- Tout de suite, l'arbre en pause ---
	world.set_clock(12, 0)
	var noon_light: float = world.sun_light.light_energy
	var noon_sky: Color = world.sky_material.sky_top_color
	world.set_clock(23, 59)
	check(paused and world.sun_light.light_energy < noon_light * 0.5 and world.sky_material.sky_top_color.v < noon_sky.v * 0.5 and world.moon_disc.visible and world.sky_material.shown_light.w == 0.0, "paused: night light, dark sky, moon, no sun at once")
	var full := int(round((0.5 - DayNight.MOON_START) * world.moon_days))
	world.set_day(full + 1)
	var full_phase: float = world.moon_disc.material_override.get_shader_parameter("phase")
	var full_light: float = world.sun_light.light_energy
	world.set_day(full + 1 + world.moon_days / 2)
	check(absf(full_phase - 0.5) < 0.05 and world.sun_light.light_energy < full_light * 0.3, "another day: the moon changes at once (phase %.2f)" % full_phase)
	world.set_clock(12, 0)
	check(not world.moon_disc.visible and world.sky_material.shown_light.w > 0.0 and is_equal_approx(world.sun_light.light_energy, noon_light), "back to noon: the sun at once")
	# --- Temps d'origine ---
	var kept := normal(world)
	check(world.reset_time() and not world.time_changed() and absf(shown(world) - kept) < 0.001 and absf(normal(world) - kept) < 0.001, "original time: back, still not changed")
	world.set_day(1)
	check(world.day_count == 0 and absf(normal(world) - kept) < 0.001, "day 1: the past too")
	# --- Toujours le jour ---
	var gap: int = world.time_shift
	world.set_world_time_options("day", 24, 28)
	world._update_day(10.0)
	check(world.day_time == 720.0 and not world.set_clock(3, 0) and not world.set_day(8) and not world.reset_time() and absf(normal(world) - kept - 10.0) < 0.001 and world.time_shift == gap, "always day: noon, nothing to set, the original time runs")
	var frozen_save: Dictionary = JSON.parse_string(JSON.stringify(world.player_data()))
	world.set_world_time_options("cycle", 24, 28)
	world._update_day(0.0)
	check(absf(shown(world) - normal(world) - gap) < 0.001 and absf(normal(world) - kept - 10.0) < 0.001, "time runs again: from the original time, with the gap")
	world.set_world_time_options("day", 24, 28)
	world._update_day(0.0)
	world.set_world_time_options("cycle", 24, 28)
	check(world.set_clock(8, 0) and int(world.day_time) == 480 and absf(normal(world) - kept - 10.0) < 0.001, "set in pause right after « Toujours le jour »: the original time is kept")
	# --- Animaux ---
	world.reset_time()
	var animals: Node = world.animals
	var family := Animals.Family.new()
	family.seed = 4321
	family.info = Species.SPECIES.ecureuil
	var one := Animals.Animal.new()
	animals.meetings.erase("ecureuil")
	var mood: float = animals.mood_of(one, family)
	var day_mood: float = animals.day_mood(family)
	var minutes: float = animals.minutes_now()
	var origin: int = world.normal_day
	var same := true
	for day in [51, 1, 400]:
		world.set_day(day)
		world.set_clock(2, 0)
		same = same and is_equal_approx(animals.mood_of(one, family), mood) and animals.day_mood(family) == day_mood and absf(animals.minutes_now() - minutes) < 0.001 and animals.origin_day() == origin
	check(same, "animals: 50 days forward or back, same moods, same days counted (returns, nests)")
	check(int(animals.meeting_entry("ecureuil").premier_jour) == origin, "a first meeting is noted on the original day")
	var night: bool = animals.is_night()
	world.set_clock(12, 0)
	check(night and not animals.is_night() and world.sun_time() == world.day_time, "they sleep with the sky we see")
	# --- Sauvegarde ---
	world.set_day(30)
	world.set_clock(21, 15)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(world.player_data()))
	var was_shown := shown(world)
	var was_normal := normal(world)
	paused = false
	await close_world(world)
	world = open_world(saved)
	paused = true
	check(absf(shown(world) - was_shown) < 0.11 and absf(normal(world) - was_normal) < 0.11, "reopened: the same time, the same original time")
	world._update_day(1.0)
	check(absf(shown(world) - normal(world) - (was_shown - was_normal)) < 0.001 and world.reset_time() and absf(normal(world) - was_normal - 1.0) < 0.11, "reopened: the gap goes on, and « original time » still works")
	paused = false
	await close_world(world)
	world = open_world(frozen_save)
	paused = true
	world.set_world_time_options("cycle", 24, 28)
	world._update_day(0.0)
	check(world.time_shift == gap and absf(shown(world) - normal(world) - gap) < 0.001, "saved while « Toujours le jour »: the gap comes back too")
	paused = false
	await close_world(world)
	var old := saved.duplicate(true)
	for key in ["temps_decale", "heure_normale", "jour_normal", "jour_fige"]:
		old.erase(key)
	world = open_world(old)
	paused = true
	world._update_day(0.0)
	check(not world.time_changed() and world.day_count == 29 and absf(world.day_time - 1275.0) < 1.0 and normal(world) == shown(world), "an old world opens as before, no gap")
	# --- La page ---
	var page: VBoxContainer = CommandTime.new()
	page.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(page)
	page.setup(world, 1.0)
	check(page.clock_now.text == "21 H 15" and page.fields.hour.text == "21" and page.fields.minute.text == "15" and page.day_now.text == "30" and page.fields.day.text == "30" and page.reset_button.disabled and not page.frozen_note.visible, "page: 21 H 15, day 30, nothing to reset")
	check(page.clock_origin.text == "21 H 15" and page.day_origin.text == "30" and page.clock_origin.is_visible_in_tree() and page.day_origin.is_visible_in_tree(), "page, nothing changed: the original time and day are written, the same as now")
	page.step("hour", 1)
	page.step("minute", -1)
	check(page.clock_now.text == "22 H 14" and page.fields.hour.text == "22" and int(world.day_time) == 22 * 60 + 14 and not page.reset_button.disabled, "+ and −: at once, « Temps d'origine » lit")
	check(page.clock_origin.text == "21 H 15" and page.day_origin.text == "30", "page, changed: the original time and day stay written")
	for turn in range(2):
		page.step("hour", 1)
	check(page.fields.hour.text == "00" and world.day_count == 29, "23 → 00, the same day")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	page.fields.day.gui_input.emit(wheel)
	check(world.day_count == 30 and page.fields.day.text == "31" and page.day_now.text == "31", "the wheel changes the day")
	page.fields.hour.text = "0a9"
	page.fields.hour.text_changed.emit("0a9")
	check(page.fields.hour.text == "09" and world.day_time >= 540.0 and world.day_time < 600.0, "typed digits (letters ignored): 09, at once")
	page.fields.hour.text = "37"
	page.fields.hour.text_changed.emit("37")
	check(page.fields.hour.text == "09" and world.day_time < 600.0, "37 H: refused, 09 comes back")
	page.fields.day.text = "80"
	page.fields.day.text_submitted.emit("80")
	var typed_day: int = world.day_count
	page.fields.day.text = "0"
	page.fields.day.text_submitted.emit("0")
	check(typed_day == 79 and world.day_count == 79 and page.fields.day.text == "80", "day 80 with Enter; day 0 refused")
	page.reset_button.pressed.emit()
	check(not world.time_changed() and page.reset_button.disabled and page.fields.hour.text == "21" and page.fields.day.text == "30", "« Temps d'origine »: everything back, greyed again")
	check(page.clock_origin.text == "21 H 15" and page.day_origin.text == "30" and page.clock_now.text == "21 H 15" and page.clock_origin.is_visible_in_tree(), "page, back: the original time and day still written, the same as now")
	page.change("day", 40)
	world._update_day(120.0)
	await create_timer(0.6, true).timeout
	check(page.clock_now.text == "23 H 15" and page.fields.hour.text == "23" and page.day_now.text == "40" and page.clock_origin.text == "23 H 15" and page.day_origin.text == "30", "the game goes on behind: the page follows (even with the tree paused)")
	world.set_world_time_options("day", 24, 28)
	page.refresh()
	check(page.frozen_note.visible and page.step_buttons.all(func(button: Button) -> bool: return button.disabled) and not page.fields.hour.editable, "always day: greyed, with a short sentence")
	world.set_world_time_options("cycle", 24, 28)
	world._update_day(0.0)
	Rules.enter({"temps/figee": 1.0}, true)
	page.refresh()
	check(page.frozen_note.visible and page.frozen_note.text == "Heure figée." and page.fields.hour.editable and page.step_buttons.all(func(button: Button) -> bool: return not button.disabled), "hour frozen: a short word, everything can still be set")
	Rules.leave()
	page.refresh()
	check(not page.frozen_note.visible, "no longer frozen: no word")
	page.queue_free()
	paused = false
	await close_world(world)
	await _left_in_pause()
	await _hold()
	for file in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FOLDER.path_join(file)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FOLDER))
	print("RESULT: %d set time checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
