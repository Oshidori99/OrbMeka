extends SceneTree
# 0.0.7.21 : Paramètres → Vidéo → Qualité d'affichage : Performance, Équilibré (défaut sur PC), Beauté (l'affichage d'avant),
# Personnalisé dès qu'un réglage ne correspond plus ; ombres et anticrénelage appliqués au jeu.
const Settings = preload("res://scripts/menus/user_settings.gd")
const Essais = preload("res://tools/essais.gd")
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
	var fixture := Essais.du_test("quality").path_join("reglages.json")
	var settings := Settings.new(fixture)
	check(settings.values.quality == "balanced" and settings.values.grass_density == "reduced" and settings.values.shadows == "medium" and settings.values.antialiasing == "light" and settings.values.view_distance == 8.0 and settings.values.grass_zones == 4.0, "PC defaults: Équilibré (reduced grass, medium shadows, same distances)")
	var web := {}
	for key in Settings.SPECS:
		web[key] = Settings.default_of(key, true)
	for key in Settings.CHOICES:
		web[key] = Settings.choice_default(key, true)
	check(web.quality == "performance" and Settings.matching_preset(web, true) == "performance" and web.view_distance == 5.0, "Web defaults: Performance with the short Web distances")
	check(Settings.PRESETS.beauty.grass_density == "medium" and Settings.PRESETS.beauty.shadows == "far" and Settings.PRESETS.beauty.view_distance == 16.0 and Settings.PRESETS.beauty.far_extra == 24.0, "Beauté: the look of before (medium grass, shadows to 64 m), 16 zones and +24 since 0.0.7.22")
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = settings
	app.catalog = load("res://scripts/world/world_catalog.gd").new(fixture + ".worlds")
	root.add_child(app)
	current_scene = app
	await process_frame
	app.show_page("settings")
	app.show_settings_section("video")
	await process_frame
	var keys: Array = app.VIDEO_PAGES["Qualité"][1]["Qualité"].keys + app.VIDEO_PAGES["Herbe et ombres"][1]["Herbe et ombres"].keys
	check(keys[0] == "quality" and keys.has("shadows") and keys.has("antialiasing") and app.choice_buttons.quality.size() == 6, "quality first in Vidéo → Qualité, six buttons (Ultra rapide since 0.0.8.111), then shadows and antialiasing")
	app._choose("quality", "performance")
	check(settings.values.quality == "performance" and settings.values.grass_density == "low" and settings.values.shadows == "near" and settings.values.antialiasing == "off" and settings.values.view_distance == 6.0 and app.setting_fields.view_distance.text == Settings.number_text(6.0) and app.choice_buttons.shadows.near.button_pressed, "Performance sets every quality setting, shown at once")
	check(app.get_viewport().msaa_3d == Viewport.MSAA_DISABLED, "Performance turns antialiasing off")
	# 0.0.8.97 (#308, G4) : Performance : rendu 3D à 75 %, agrandi net.
	check(settings.values.resolution_3d == 75.0 and is_equal_approx(app.get_viewport().scaling_3d_scale, 0.75) and app.get_viewport().scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR, "Performance: 3D at 75 %, sharp (FSR)")
	app._choose("quality", "beauty")
	check(settings.values.quality == "beauty" and settings.values.grass_density == "medium" and settings.values.shadows == "far" and settings.values.view_distance == 16.0 and settings.values.far_extra == 24.0 and app.get_viewport().msaa_3d == Viewport.MSAA_2X, "Beauté sets the look of before")
	app._choose("shadows", "near")
	check(settings.values.quality == "custom" and app.choice_buttons.quality.custom.button_pressed and settings.values.shadows == "near", "changing one setting by hand: Personnalisé")
	app._choose("shadows", "far")
	check(settings.values.quality == "beauty", "back to the preset values: Beauté again")
	# Distance lointaine en plus de la distance d'affichage (« +16 »), demande de l'utilisateur.
	app._choose("quality", "balanced")
	check(app.setting_fields.far_extra.text == "+16" and app.setting_sliders.far_extra.value == 16.0, "far distance shown as what it adds: +16")
	app.setting_fields.far_extra.text = "+20"
	app.apply_user_settings()
	check(settings.values.far_extra == 20.0 and app.setting_fields.far_extra.text == "+20" and settings.values.quality == "custom", "typing +20 works (Personnalisé)")
	app._choose("quality", "balanced")
	var reread := Settings.new(fixture)
	check(reread.values.quality == "balanced" and reread.values.grass_density == "reduced" and reread.values.shadows == "medium", "quality saved and read back")
	# Ancien fichier (avant 0.0.7.21) : herbe moyenne, sans ombres ni qualité : ombres moyennes par défaut, donc ni Beauté
	# ni Équilibré : Personnalisé.
	var old_file := FileAccess.open(reread.file_path("video"), FileAccess.WRITE)
	old_file.store_string(JSON.stringify({"grass_density": "medium", "view_distance": 16.0, "far_distance": 32.0}))
	old_file.close()
	var old_values: Dictionary = Settings.new(fixture).values
	check(old_values.quality == "custom" and old_values.far_extra == 16.0 and old_values.view_distance == 16.0, "an old file: far distance 32 with view 16 reads as +16 ; Personnalisé")
	# Ombres dans le jeu.
	app.settings.apply_texts(app.settings.values.merged({"shadows": "near", "quality": "custom"}, true))
	app.open_world(app.catalog.create_world("Qualité", "8").id)
	await process_frame
	check(app.active_world.shadow_quality == "near" and is_equal_approx(app.active_world.sun_light.directional_shadow_max_distance, 32.0) and app.active_world.sun_light.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL, "near shadows: 32 m, one level")
	app.active_world.set_shadows("far")
	check(is_equal_approx(app.active_world.sun_light.directional_shadow_max_distance, 64.0) and app.active_world.sun_light.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "far shadows: 64 m, two levels (as before)")
	# 0.0.7.23 : Performance sur le Web : sans ombres, herbe très basse ; « Aucune » coupe les ombres du soleil.
	var web_performance: Dictionary = Settings.preset_values("performance", true)
	check(web_performance.shadows == "off" and web_performance.grass_density == "minimal" and Settings.preset_values("performance", false).shadows == "near", "Performance on the Web: no shadows, very low grass (PC: near shadows)")
	app.active_world.set_shadows("off")
	check(not app.active_world.sun_light.shadow_enabled and app.active_world.shadow_quality == "off", "shadows « Aucune »: the sun casts none")
	app.active_world.set_shadows("medium")
	check(app.active_world.sun_light.shadow_enabled, "shadows back on")
	# 0.0.7.24 : ancienne Performance du Web reprise en nouvelle ; sol simplifié et herbe appliqués tout de suite en jeu.
	var old_web := Settings.OLD_WEB_PERFORMANCE.duplicate()
	check(Settings.upgrade_web(old_web, true) and old_web.shadows == "off" and old_web.grass_density == "minimal" and Settings.matching_preset(old_web, true) == "performance", "old Web Performance settings become the new Performance")
	var custom_web := Settings.OLD_WEB_PERFORMANCE.duplicate()
	custom_web.shadows = "far"
	check(not Settings.upgrade_web(custom_web, true) and not Settings.upgrade_web(Settings.OLD_WEB_PERFORMANCE.duplicate(), false), "changed by the player, or on PC: kept as is")
	app.active_world.set_simple_ground(true)
	check(app.active_world.block_material.get_shader_parameter("simple_look") == true, "simple ground applied at once in game")
	app.active_world.set_simple_ground(false)
	check(app.active_world.block_material.get_shader_parameter("simple_look") == false, "and back")
	var tiles: int = app.active_world.lawn_tiles.size()
	app.active_world.set_grass_density("minimal")
	check(app.active_world.grass_density == "minimal" and app.active_world.lawn_tiles.size() == tiles, "grass density applied at once (lawn rebuilt)")
	# 0.0.7.24 : sur le Web, Équilibré et Beauté moins loin, résolution 3D 75 % (Performance 60 %) ; appliquée tout de suite.
	var web_balanced: Dictionary = Settings.preset_values("balanced", true)
	var web_beauty: Dictionary = Settings.preset_values("beauty", true)
	check(web_balanced.view_distance == 6.0 and web_balanced.far_extra == 10.0 and web_beauty.view_distance == 8.0 and web_beauty.far_extra == 16.0 and web_beauty.resolution_3d == 100.0 and web_performance.resolution_3d == 100.0 and Settings.preset_values("beauty", false).view_distance == 16.0, "Web: Équilibré 6/+10, Beauté 8/+16, 3D resolution 100 % (0.0.7.25); PC unchanged")
	# 0.0.7.25 : préréglages Web de 0.0.7.24 (60 ou 75 %) repris à 100 %.
	var old_24: Dictionary = Settings.preset_values("balanced", true)
	old_24.resolution_3d = 75.0
	check(Settings.upgrade_web(old_24, true) and old_24.resolution_3d == 100.0 and Settings.matching_preset(old_24, true) == "balanced", "0.0.7.24 Web presets (75 %) back to 100 %")
	app.settings.apply_texts(app.settings.values.merged({"resolution_3d": "60"}, true))
	app.apply_appearance()
	check(is_equal_approx(app.get_viewport().scaling_3d_scale, 0.6), "3D resolution applied (60 %)")
	app.settings.apply_texts(app.settings.values.merged({"resolution_3d": "100"}, true))
	app.apply_appearance()
	# 0.0.8.97 (#308, G3) : 4 niveaux d'anticrénelage ; Équilibré : Léger (FXAA).
	var view := app.get_viewport()
	app._choose("quality", "balanced")
	check(view.screen_space_aa == Viewport.SCREEN_SPACE_AA_FXAA and view.msaa_3d == Viewport.MSAA_DISABLED and view.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR and is_equal_approx(view.scaling_3d_scale, 1.0), "Équilibré: light antialiasing (FXAA), 3D at 100 %")
	app._choose("antialiasing", "strong")
	check(view.msaa_3d == Viewport.MSAA_4X and view.screen_space_aa == Viewport.SCREEN_SPACE_AA_DISABLED and settings.values.quality == "custom", "Fort: MSAA 4×, Personnalisé")
	app._choose("antialiasing", "on")
	check(view.msaa_3d == Viewport.MSAA_2X and view.screen_space_aa == Viewport.SCREEN_SPACE_AA_DISABLED, "Moyen: MSAA 2× (the old « Oui »)")
	app._choose("antialiasing", "off")
	check(view.msaa_3d == Viewport.MSAA_DISABLED and view.screen_space_aa == Viewport.SCREEN_SPACE_AA_DISABLED, "Non: none")
	# 0.0.8.98 (#308) : Magnifique, au-dessus de Beauté, jamais allégée, même sur le Web.
	app._choose("quality", "magnificent")
	check(settings.values.quality == "magnificent" and settings.values.view_distance == 24.0 and settings.values.far_extra == 40.0 and settings.values.grass_density == "high" and settings.values.shadow_size == "8192" and view.msaa_3d == Viewport.MSAA_4X and is_equal_approx(view.scaling_3d_scale, 1.0), "Magnifique: 24 zones, +40, high grass, 8192 shadows, MSAA 4×")
	check(Settings.preset_values("magnificent", true) == Settings.PRESETS.magnificent, "Magnifique is never lightened, not even on the Web")
	check(Settings.PRESETS.magnificent.view_distance > Settings.PRESETS.beauty.view_distance and Settings.PRESETS.magnificent.far_extra > Settings.PRESETS.beauty.far_extra, "Magnifique goes further than Beauté")
	# Fichiers d'avant 0.0.8.97 : Équilibré (anticrénelage « Oui ») et Performance (100 %) passent aux nouveaux.
	for name in ["balanced", "performance"]:
		var before: Dictionary = Settings.preset_values(name, false)
		before.merge(Settings.OLD_PRESETS_0897[name], true)
		before.erase("resolution_mode")
		before.erase("quality")
		var file := FileAccess.open(reread.file_path("video"), FileAccess.WRITE)
		file.store_string(JSON.stringify(before))
		file.close()
		var upgraded: Dictionary = Settings.new(fixture).values
		check(upgraded.quality == name and Settings.preset_values(name, false).keys().all(func(key): return upgraded[key] == Settings.preset_values(name, false)[key]), "an old %s file becomes the new %s" % [name, name])
	var custom_file := FileAccess.open(reread.file_path("video"), FileAccess.WRITE)
	custom_file.store_string(JSON.stringify({"antialiasing": "on", "shadows": "far", "grass_density": "low"}))
	custom_file.close()
	check(Settings.new(fixture).values.antialiasing == "on", "an old custom file keeps its antialiasing (Moyen)")
	# 0.0.8.111 (demandes de l'utilisateur) : Ultra rapide, sous Performance ; « Ombre sous terre » réglée par la qualité.
	app._choose("quality", "ultra")
	check(settings.values.quality == "ultra" and settings.values.shadows == "off" and settings.values.grass_density == "minimal" and settings.values.view_distance == 5.0 and settings.values.far_extra == 7.0 and settings.values.resolution_3d == 65.0 and settings.values.underground_shade == "simple" and is_equal_approx(view.scaling_3d_scale, 0.65) and view.msaa_3d == Viewport.MSAA_DISABLED, "Ultra rapide: no shadows, very low grass, 5 zones, 3D at 65 %, simple underground shade")
	check(Settings.CHOICES.quality.options.keys()[0] == "ultra" and Settings.CHOICES.quality.options.ultra == "Ultra rapide", "Ultra rapide is the first quality offered")
	check(Settings.PRESETS.ultra.underground_shade == "simple" and Settings.PRESETS.performance.underground_shade == "soft" and Settings.PRESETS.balanced.underground_shade == "terrain" and Settings.PRESETS.magnificent.underground_shade == "soft_shadows" and Settings.PRESETS.magnificent.shadows == "very_far", "underground shade by quality: Simple, Douce, Ombres du terrain, then soft shadows (Magnifique: shadows « Très loin »)")
	check(app.VIDEO_PAGES["Herbe et ombres"][1]["Herbe et ombres"].keys.has("underground_shade") and app.choice_buttons.underground_shade.size() == 4 and Settings.CHOICES.shadows.options.has("very_far"), "« Ombre sous terre » in Vidéo → Herbe et ombres: four levels")
	app._choose("quality", "balanced")
	app._choose("underground_shade", "soft")
	check(settings.values.quality == "custom" and settings.values.underground_shade == "soft", "underground shade changed by hand: Personnalisé")
	app._choose("quality", "balanced")
	check(settings.values.underground_shade == "terrain", "Équilibré again: « Ombres du terrain »")
	check(Settings.preset_values("ultra", true).underground_shade == "simple" and ["performance", "balanced", "beauty"].all(func(name): return Settings.preset_values(name, true).underground_shade == "soft"), "on the Web: Douce at most")
	check(["ultra", "performance", "balanced", "beauty", "magnificent"].all(func(name): return Settings.matching_preset(Settings.preset_values(name, true), true) == name and Settings.matching_preset(Settings.preset_values(name, false), false) == name), "each quality is recognised, on PC and on the Web (Ultra rapide is not mistaken for Performance)")
	# Fichiers d'avant 0.0.8.111 (sans « Ombre sous terre » ; Magnifique avec les ombres « Loin ») : même qualité, pas Personnalisé.
	for name in ["performance", "balanced", "beauty", "magnificent"]:
		var former: Dictionary = Settings.preset_values(name, false)
		former.erase("underground_shade")
		if name == "magnificent":
			former.shadows = "far"
		var shade_file := FileAccess.open(reread.file_path("video"), FileAccess.WRITE)
		shade_file.store_string(JSON.stringify(former))
		shade_file.close()
		var reread_now: Dictionary = Settings.new(fixture).values
		check(reread_now.quality == name and reread_now.underground_shade == Settings.PRESETS[name].underground_shade and reread_now.shadows == Settings.PRESETS[name].shadows, "a 0.0.8.110 %s file stays %s (underground shade: %s)" % [name, name, reread_now.underground_shade])
	var shade_custom := FileAccess.open(reread.file_path("video"), FileAccess.WRITE)
	shade_custom.store_string(JSON.stringify({"antialiasing": "on", "shadows": "far", "grass_density": "low"}))
	shade_custom.close()
	check(Settings.new(fixture).values.underground_shade == "terrain" and Settings.new(fixture).values.quality == "custom", "an old custom file: « Ombres du terrain » by default, still Personnalisé")
	print("RESULT: %d quality checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
