extends SceneTree
# 0.0.8.27 (#160, demandes de l'utilisateur) : jour et nuit : 24 minutes par jour (1 s = 1 min), nouveau monde à 8 h,
# lever à 6 h 30, coucher à 22 h ; la nuit sombre mais pas noire ; l'heure affichée et sauvegardée.
const Settings = preload("res://scripts/menus/user_settings.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const DayNight = preload("res://scripts/nature/day_night.gd")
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

func _run() -> void:
	# Règles.
	check(DayNight.START == 390.0 and DayNight.clock_text(DayNight.START) == "06:30" and DayNight.clock_text(1439.6) == "23:59", "a new world starts at 06:30 (0.0.9.6.3); the clock shows hours and minutes")
	# 0.0.9.6.3 : premier jour d'un nouveau monde : la nuit ne tombe qu'à minuit (coucher 0 h 45), lever normal ; ensuite comme d'habitude.
	var first := func(clock: float, day: int) -> float: return DayNight.first_day_sun(clock, day)
	check(is_equal_approx(first.call(390.0, 0), 390.0) and DayNight.daylight(first.call(1290.0, 0)) > 0.99 and DayNight.daylight(first.call(1439.0, 0)) > 0.99, "first day: still full daylight at 21:30 and 23:59")
	check(absf(DayNight.sun_height(first.call(45.0, 1))) < 0.5 and DayNight.daylight(first.call(15.0, 1)) < 0.99 and DayNight.daylight(first.call(120.0, 1)) < 0.01, "first night: dusk from midnight, sunset at 00:45, dark at 02:00")
	check(is_equal_approx(first.call(390.0, 1), 390.0) and is_equal_approx(first.call(1290.0, 1), 1290.0) and is_equal_approx(first.call(1290.0, 5), 1290.0), "day 2 and after: normal (dusk at 21:15)")
	var jumps := 0.0
	for step in range(390, 1830, 5):
		var gap := absf(DayNight.sun_height(first.call(float(step + 5), (step + 5) / 1440)) - DayNight.sun_height(first.call(float(step), step / 1440)))
		jumps = maxf(jumps, gap)
	check(jumps < 4.0, "first day: the sun and moon move without a jump (%.2f° at most in 5 min)" % jumps)
	check(absf(DayNight.sun_height(390.0)) < 0.5 and absf(DayNight.sun_height(1320.0)) < 0.5, "the sun rises at 06:30 and sets at 22:00")
	check(DayNight.sun_height(855.0) > 60.0 and DayNight.sun_height(120.0) < -30.0, "high at mid-day (14:15), far below at night")
	check(is_equal_approx(DayNight.daylight(720.0), 1.0) and is_equal_approx(DayNight.daylight(0.0), 0.0) and DayNight.daylight(390.0) > 0.3 and DayNight.daylight(390.0) < 0.7, "daylight: full by day, none at night, half at sunrise")
	# 0.0.8.43 : la nuit est complète ; seulement un peu de lumière par pleine lune.
	check(DayNight.light_share(0.0) < 0.2 and DayNight.ambient_share(0.0) < 0.15, "the night is dark (full moon: some light)")
	var east: Vector3 = DayNight.light_rotation(400.0)
	var west: Vector3 = DayNight.light_rotation(1310.0)
	check(east.y > 80.0 and west.y < -80.0 and east.x < 0.0 and west.x < 0.0, "the sun goes from east to west, always above (the moon too)")
	check(DayNight.sky_horizon(1320.0).r > DayNight.sky_horizon(720.0).r and DayNight.sky_top(0.0).v < 0.25, "warm horizon at sunset, dark sky at night")
	# En partie.
	var world: Node3D = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	await frames(10)
	check(absf(world.day_time - 390.0) < 1.0 and world.long_first_day and world.clock_label.text == "06h30, jour 1
normalement : 06h30, jour 1", "a new world: « 06h30, jour 1 » shown at the top right (long first day)")
	var start: float = world.day_time
	world._update_day(60.0)
	check(absf(world.day_time - start - 60.0) < 0.01 and world.clock_label.text == "07h30, jour 1
normalement : 07h30, jour 1", "60 seconds = one hour")
	world.day_time = 0.0
	world._update_day(0.0)
	world.apply_day_sky()
	check(world.sun_light.light_energy < world.sun_base_energy * 0.25 and not world.sun_light.shadow_enabled and world.environment.ambient_light_energy < world.ambient_base_energy * 0.4, "midnight: weak moonlight, no shadows, dim ambient light")
	check(world.sky_material.sky_top_color.v < 0.25 and world.environment.fog_light_color.v < 0.4, "midnight: dark sky and haze")
	world.day_time = 720.0
	world._update_day(0.0)
	world.apply_day_sky()
	check(world.sun_light.light_energy > world.sun_base_energy * 0.9 and world.sun_light.shadow_enabled == (world.shadow_quality != "off"), "noon: full sun, shadows back")
	check(is_equal_approx(float(world.player_data().heure), 720.0) and world.player_data().premier_jour_long == true, "the time is saved with the player (and the long first day)")
	# --- 0.0.8.43 (demandes de l'utilisateur) : nuit complète, lune et ses phases, sombre sous terre, réglages. ---
	check(DayNight.moon_light(0.0) < 0.01 and DayNight.moon_light(0.5) > 0.99 and DayNight.moon_name(0.5) == "Pleine lune" and DayNight.moon_name(0.0) == "Nouvelle lune", "moon phases: new moon dark, full moon lit")
	check(is_equal_approx(DayNight.moon_phase(28, 0.0, 28), DayNight.moon_phase(0, 0.0, 28)) and is_equal_approx(DayNight.moon_phase(8, 0.0, 8), DayNight.moon_phase(0, 0.0, 8)) and not is_equal_approx(DayNight.moon_phase(14, 0.0, 28), DayNight.moon_phase(0, 0.0, 28)), "a full cycle every 28 days (or 8)")
	check(DayNight.light_share(0.0, 0.0) < 0.03 and DayNight.ambient_share(0.0, 0.0) < 0.04 and DayNight.ambient_share(0.0, 1.0) > DayNight.ambient_share(0.0, 0.0) * 3.0, "a new-moon night is black; a full moon gives some light")
	# 0.0.8.80 (#279) : seule la lune éclaire ; nouvelle lune : ciel noir ; un quartier éclaire bien moins que la pleine lune.
	check(DayNight.light_share(0.0, 0.0) == 0.0 and DayNight.ambient_share(0.0, 0.0) < 0.01 and DayNight.sky_top(0.0, 0.0).v < 0.01 and DayNight.sky_horizon(0.0, 0.0).v < 0.02, "new moon: no direct light, black sky")
	check(DayNight.light_share(0.0, 0.5) < DayNight.light_share(0.0, 1.0) * 0.25 and DayNight.light_share(0.0, 1.0) >= 0.15 and DayNight.sky_top(0.0, 1.0).v > DayNight.sky_top(0.0, 0.0).v, "a quarter moon gives little light, the full moon lights well (and blues the sky)")
	var days_before: int = world.day_count
	world.day_time = 1439.0
	world._update_day(2.0)
	check(world.day_count == days_before + 1 and world.player_data().jour == world.day_count, "midnight passed: one more day (saved, for the moon)")
	world.set_world_time_options("cycle", 48, 8)
	check(is_equal_approx(world.minutes_per_second(), 0.5) and world.moon_days == 8, "world settings: a 48-minute day, full moon every 8 days")
	world.set_world_time_options("day", 24, 28)
	world.day_time = 100.0
	world._update_day(1.0)
	check(is_equal_approx(world.day_time, 720.0), "« Toujours le jour »: always noon")
	# 0.0.8.85 (demande de l'utilisateur) : figé, l'heure normale continue (montrée en dessous) ; le temps repart à elle.
	world.normal_time = 1000.0
	world.normal_day = world.day_count + 2
	world._update_day(45.0)
	check(is_equal_approx(world.day_time, 720.0) and absf(world.normal_time - 1045.0) < 0.01, "frozen day: the normal time keeps running")
	check(world.clock_label.text == "12h00, jour %d\nnormalement : 17h25, jour %d" % [world.day_count + 1, world.day_count + 3], "frozen day: « normalement : 17h25, jour N » under the clock (%s)" % world.clock_label.text.replace("\n", " / "))
	check(world.coordinates_label == null or world.coordinates_label.offset_top >= world.clock_label.offset_bottom - 0.5, "frozen day: the coordinates go under the two lines")
	var saved: Dictionary = world.player_data()
	check(bool(saved.jour_fige) and absf(float(saved.heure_normale) - 1045.0) < 0.1 and int(saved.jour_normal) == world.normal_day, "frozen day: the normal time and day are saved")
	var normal_day: int = world.normal_day
	world.set_world_time_options("cycle", 24, 28)
	world._update_day(0.0)
	check(absf(world.day_time - 1045.0) < 0.01 and world.day_count == normal_day, "time runs again: it goes on from the normal time and day")
	# 0.0.8.88 (#297, demande de l'utilisateur) : la ligne « normalement » reste, même quand le temps tourne.
	check(world.clock_label.text == "17h25, jour %d\nnormalement : 17h25, jour %d" % [normal_day + 1, normal_day + 1], "time running: « normalement » still shown, the same time (%s)" % world.clock_label.text.replace("\n", " / "))
	# Sous terre : le ciel caché, la lumière tombe ; le réglage de luminosité la garde.
	world.day_time = 720.0
	world.sky_open = 0.0
	world._sky_target = 0.0
	world.night_light = 0.0
	world.apply_day_light()
	var cave: Vector2 = world.light_factors()
	check(cave.x < 0.01 and cave.y < 0.03, "deep underground at noon: almost black without a torch (%.3f, %.3f)" % [cave.x, cave.y])
	# 0.0.8.110 (demande de l'utilisateur) : un peu sombre à l'entrée d'un trou, plus sombre en profondeur (baisse douce).
	var shares := []
	for open in [1.0, 0.25, 0.1, 0.05, 0.0]:
		world.sky_open = open
		shares.append(world.light_factors().y / DayNight.ambient_share(720.0, world.moon_lit()))
	world.sky_open = 0.0
	check(shares[1] > 0.5 and shares[1] < 0.75, "a quarter of the sky seen (shallow hole): about 60 %% of the light (%.2f)" % shares[1])
	check(shares[3] > 0.25 and shares[3] < 0.45, "a glimpse of the entrance (deeper in a tunnel): about a third (%.2f)" % shares[3])
	check(shares[0] > shares[1] and shares[1] > shares[2] and shares[2] > shares[3] and shares[3] > shares[4] and shares[4] < 0.03, "the deeper, the darker (%s)" % str(shares))
	check(world.SKY_DIRECTIONS.size() + world.SKY_LOW_DIRECTIONS.size() == 21 and world.SKY_LOW_DIRECTIONS.all(func(d): return d.y < 0.2), "21 sky rays, 8 almost level (they see a tunnel's entrance)")
	# 0.0.8.111 (demande de l'utilisateur) : « Ombre sous terre » : 4 niveaux.
	world.set_shadows("medium")
	var shade_keep: String = world.underground_shade
	world.set_underground_shade("simple")
	world.sky_open = 0.25
	var simple_share: float = world.light_factors().y / DayNight.ambient_share(720.0, world.moon_lit())
	check(world.shade_level() == 0 and simple_share < 0.3 and world.sun_light.shadow_caster_mask & world.TERRAIN_SHADOW_LAYER == 0 and is_zero_approx(world.sun_light.light_angular_distance), "Simple: steep darkness as before 0.0.8.110 (a quarter of the sky: %.2f), no ground shadow from the sun" % simple_share)
	world.set_underground_shade("soft")
	var soft_direct: float = world.light_factors().x
	check(world.shade_level() == 1 and world.light_factors().y / DayNight.ambient_share(720.0, world.moon_lit()) > 0.5 and world.sun_light.shadow_caster_mask & world.TERRAIN_SHADOW_LAYER == 0, "Douce: soft darkness, no ground shadow from the sun")
	world.set_underground_shade("terrain")
	check(world.shade_level() == 2 and world.sun_light.shadow_caster_mask & world.TERRAIN_SHADOW_LAYER != 0 and is_zero_approx(world.sun_light.light_angular_distance) and world.light_factors().x > soft_direct, "Ombres du terrain: the ground shades the sun, which stays brighter where it gets in")
	world.set_underground_shade("soft_shadows")
	check(world.shade_level() == 3 and world.sun_light.shadow_caster_mask & world.TERRAIN_SHADOW_LAYER != 0 and world.sun_light.light_angular_distance > 0.1, "Ombres douces: soft shadow edges too")
	world.set_shadows("off")
	check(world.shade_level() == 1 and world.sun_light.shadow_caster_mask & world.TERRAIN_SHADOW_LAYER == 0 and is_zero_approx(world.sun_light.light_angular_distance), "no shadows at all (« Aucune »): Douce at most")
	world.set_shadows("very_far")
	check(world.shade_level() == 3 and is_equal_approx(world.sun_light.directional_shadow_max_distance, 96.0), "shadows « Très loin »: 96 m, the level comes back")
	world.set_underground_shade("n'importe quoi")
	check(world.underground_shade == "terrain", "an unknown level: « Ombres du terrain »")
	world.set_shadows("medium")
	world.set_underground_shade(shade_keep)
	world.sky_open = 0.0
	world.set_light_options({"night_light": "100"})
	check(world.light_factors().y >= 0.999 and world.environment.ambient_light_energy >= world.ambient_base_energy * 0.99, "Luminosité 100 %: we always see well, even underground")
	world.set_light_options({"night_light": "0"})
	var outside: float = world.sky_visible_share(world.player.camera.global_position)
	check(outside > 0.7, "outside: most of the sky is visible (%.2f)" % outside)
	var deep: Vector3 = world.player.camera.global_position + Vector3(0.0, -9.0, 0.0)
	var timed := Time.get_ticks_usec()
	var buried: float = world.sky_visible_share(deep)
	var open_ms := 0.0
	for rep in range(10):
		var t0 := Time.get_ticks_usec()
		world.sky_visible_share(world.player.camera.global_position)
		open_ms = maxf(open_ms, (Time.get_ticks_usec() - t0) / 1000.0)
	check(open_ms < 3.0 or OS.get_environment("GITHUB_ACTIONS") == "true", "sky check stays light: %.2f ms at most outside (judged on the PC only)" % open_ms)
	check(buried < 0.2, "9 m under the ground: the sky is hidden (%.2f)" % buried)
	world.sky_open = 1.0
	check(Settings.CHOICES.has("night_light") and Settings.CHOICES.night_light.default == "0" and Catalog.TIME_OPTIONS.has("moon_cycle") and Catalog.TIME_OPTIONS.day_length.default == "24", "settings: Vidéo → Lumière, and the world's day and night (Paramètres → Monde)")
	# La lune : un disque, la nuit seulement, selon sa phase.
	world.day_time = 30.0
	world._update_day(0.0)
	check(is_instance_valid(world.moon_disc) and world.moon_disc.visible and world.sun_light.sky_mode == DirectionalLight3D.SKY_MODE_LIGHT_ONLY, "at night the moon disc is shown (phase %s)" % DayNight.moon_name(DayNight.moon_phase(world.day_count, world.day_time, world.moon_days)))
	world.day_time = 720.0
	world._update_day(0.0)
	check(not world.moon_disc.visible, "not by day")
	# 0.0.9.13 (#348) : le jour, un disque du soleil rond et net dans le ciel (lumière du ciel seulement), quel que soit le
	# réglage des ombres ; un halo serré ; la nuit, pas de soleil.
	world._update_moon()
	var sky: ShaderMaterial = world.sky_material
	check(sky.shown_light.w > 1.0 and sky.shown_toward.w >= tan(deg_to_rad(1.0)) and world.sun_light.sky_mode == DirectionalLight3D.SKY_MODE_LIGHT_ONLY and sky.shader.code.contains("uniform float sun_angle_max = 0.99026805"), "by day: a round sun disc in the sky, tight halo (#348)")
	check(Vector3(sky.shown_toward.x, sky.shown_toward.y, sky.shown_toward.z).is_equal_approx(world.sun_light.global_basis.z) and sky.shown_light.z > Color(0.0, 0.0, 0.85).srgb_to_linear().b, "the disc follows the sun, white at noon")
	# 0.0.9.50 (optimisation) : les reflets du ciel (4 ms par image sur un PC bon marché) ne sont plus refaits à chaque image :
	# chaque fois que le soleil a avancé de 0,3 degré, jamais quand le jour est figé, tout de suite au lever et au coucher.
	var no_sky_light := true
	for light in world.find_children("*", "DirectionalLight3D", true, false):
		no_sky_light = no_sky_light and light.sky_mode == DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	check(no_sky_light and not sky.shader.code.contains("LIGHT0"), "no light is read by the sky: a moving sun does not redo its reflections")
	check(not sky.shader.code.contains("disable_fog"), "under water, the sky still takes the color of the water (fog on the sky)")
	var made := 0
	for hour in [420.0, 720.0]:
		world.day_cycle = "cycle"
		world._was_frozen = false
		world.day_time = hour
		world._sky_wait = 0.0
		world._update_day(0.0)
		made = sky.refreshes
		var steps := 0
		var worst := 0.0
		for index in range(180):
			var was: Vector4 = sky.shown_toward
			world._update_day(1.0 / 30.0)
			steps += 1 if sky.shown_toward != was else 0
			var reflected: Vector4 = sky.get_shader_parameter("reflected_sun")
			worst = maxf(worst, rad_to_deg(Vector3(reflected.x, reflected.y, reflected.z).angle_to(world.sun_light.global_basis.z)))
		var redone: int = sky.refreshes - made
		check(steps >= 178 and redone >= 1 and redone <= (6 if hour == 420.0 else 3), "6 seconds from %d h: the sun moves %d times, its reflections are redone %d times" % [int(hour) / 60, steps, redone])
		check(worst < 0.18, "the reflected sun stays close to the real one (%.2f degrees at most)" % worst)
	world.day_cycle = "day"
	world._update_day(0.0)
	world._sky_wait = 0.0
	world._update_day(0.0)
	made = sky.refreshes
	for index in range(200):
		world._update_day(1.0 / 30.0)
	check(sky.refreshes == made, "always day: nothing moves, the reflections are never redone")
	world.day_cycle = "cycle"
	world.normal_time = DayNight.SUNRISE - 0.01
	world.long_first_day = false
	world._update_day(0.0)
	world._sky_wait = world.SKY_EVERY
	made = sky.refreshes
	var dark: bool = sky.shown_light.w == 0.0
	world._update_day(0.05)
	world._update_day(0.0)
	check(dark and sky.shown_light.w > 0.0 and sky.refreshes > made, "sunrise: the sun and its reflections appear at once")
	check(DayNight.DAY_TOP.b > DayNight.DAY_TOP.r * 3.0, "a bluer day sky (#348)")
	world.day_time = 0.0
	world._update_day(0.0)
	world._update_moon()
	check(sky.shown_light.w == 0.0 and (sky.get_shader_parameter("reflected_light") as Vector4).w == 0.0, "no sun disc at night")
	world.queue_free()
	await frames(2)
	print("RESULT: %d day and night checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
