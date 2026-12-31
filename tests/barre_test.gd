extends SceneTree
# 0.1.4.1 (#408) : la barre de chargement avance de 0 à 100 à peu près à la même vitesse : jamais en arrière, sans grand saut, 100 à la fin. D'abord son calcul, avec un
# temps simulé (PC rapide ou lent, monde neuf ou rouvert, plan abîmé, grosse copie des sauvegardes, Web), puis une vraie ouverture.
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const SmoothTerrain = preload("res://scripts/terrain/smooth_terrain.gd")
const Bar = preload("res://scripts/menus/loading_progress.gd")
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

# Une ouverture simulée : times : la vraie durée de chaque étape (ms) ; image : la durée d'une image ; blocks : les étapes faites d'un seul coup, sans image.
# saves : la durée d'une copie commencée avec la graine ; late : celle d'une copie qui n'avance qu'après elle, comme sur le Web.
func _simulate(times: Dictionary, image: int, known: bool, whole := false, blocks: Array = [], saves := 0.0, late := 0.0) -> Dictionary:
	var now := 1000
	var bar := Bar.new(known, whole, now)
	var values := []
	var moments := []
	var began := now
	var gained := 0.0
	for stage: int in times:
		var length: float = times[stage]
		if stage == Bar.WORLD and late > 0.0:
			var from: float = values[-1]
			var copy_began := now
			while now - copy_began < late:
				now += image
				values.append(bar.at(stage, 0.0, bar.copy_left(minf((now - copy_began) / late, 1.0), now), now))
				moments.append(now - began)
			gained = values[-1] - from
		while stage == Bar.WORLD and now - began < saves:
			now += image
			values.append(bar.at(stage, 0.0, saves - (now - began), now))
			moments.append(now - began)
		var start := now
		if length <= 0.0:
			continue
		if stage in blocks:
			now += int(length)
			values.append(bar.at(stage, 1.0, 0.0, now))
			moments.append(now - began)
			continue
		while now - start < length:
			now += image
			var share := minf((now - start) / length, 1.0)
			var copying := maxf(saves - (now - began), 0.0) if late <= 0.0 else bar.copy_left(0.0, now)
			values.append(bar.at(stage, -1.0 if stage == Bar.PLAN else share, copying if stage < Bar.WORLD else 0.0, now))
			moments.append(now - began)
	values.append(bar.finish(now))
	moments.append(now - began)
	var jump := 0.0
	var back := 0
	var off := 0.0
	var before := 0.0
	for index in range(values.size()):
		jump = maxf(jump, values[index] - before)
		if values[index] < before:
			back += 1
		before = values[index]
		off = maxf(off, absf(values[index] - 100.0 * moments[index] / maxf(moments[-1], 1)))
	return {"saut": jump, "recul": back, "ecart": off, "fin": before, "total": moments[-1], "copie": gained}

func _run() -> void:
	var good := {Bar.PLAN: 120.0, Bar.SEED: 0.0, Bar.ANIMALS: 130.0, Bar.WORLD: 90.0, Bar.GROUND: 230.0, Bar.ARRIVAL: 60.0, Bar.DETAILS: 130.0}
	var fresh := good.duplicate()
	fresh[Bar.PLAN] = 0.0
	fresh[Bar.SEED] = 1700.0
	var web := {Bar.PLAN: 120.0, Bar.SEED: 0.0, Bar.ANIMALS: 130.0, Bar.WORLD: 200.0, Bar.GROUND: 2600.0, Bar.ARRIVAL: 60.0, Bar.DETAILS: 1100.0}
	# Les temps mesurés avec une fenêtre (tools/mesure_ouverture.gd, étapes_ms).
	var seen_times := {Bar.PLAN: 190.0, Bar.SEED: 0.0, Bar.ANIMALS: 190.0, Bar.WORLD: 90.0, Bar.GROUND: 190.0, Bar.ARRIVAL: 50.0, Bar.DETAILS: 100.0}
	var once := [Bar.WORLD, Bar.ARRIVAL]
	# nom, durées, image (ms), plan gardé, toute la vue, lenteur du PC ; au plus : le saut, l'écart avec une vitesse constante (points).
	for trial: Array in [
			["a known world, as expected", good, 16, true, false, 1.0, 12.0, 25.0],
			["a known world, as measured", seen_times, 33, true, false, 1.0, 12.0, 25.0],
			["a new world, as expected", fresh, 16, false, false, 1.0, 6.0, 15.0],
			["a known world on a PC 6 times slower", good, 40, true, false, 6.0, 16.0, 45.0],
			["a new world on a PC 6 times slower", fresh, 40, false, false, 6.0, 8.0, 40.0],
			["a new world on a PC twice as fast", fresh, 16, false, false, 0.5, 12.0, 30.0],
			["the whole view (Web)", web, 60, true, true, 1.5, 10.0, 25.0]]:
		Bar.pace = 1.0
		var times: Dictionary = trial[1].duplicate()
		for stage: int in times:
			times[stage] *= trial[5]
		var seen := _simulate(times, trial[2], trial[3], trial[4], once)
		check(seen.recul == 0 and seen.fin == 100.0 and seen.saut <= trial[6] and seen.ecart <= trial[7], "%s: never backwards, 100 at the end, at most %.1f points at once, %.0f points from a constant speed (%d ms)" % [trial[0], seen.saut, seen.ecart, seen.total])
	# Le même PC lent, une deuxième fois : sa vitesse est connue.
	Bar.pace = 6.0
	var slow := good.duplicate()
	for stage: int in slow:
		slow[stage] *= 6.0
	var again := _simulate(slow, 40, true, false, once)
	check(again.recul == 0 and again.saut <= 12.0 and again.ecart <= 15.0, "a slow PC, the next time: %.1f points at once, %.0f from a constant speed" % [again.saut, again.ecart])
	# Le plan gardé est abîmé : la graine se prépare quand même.
	Bar.pace = 1.0
	var broken := fresh.duplicate()
	broken[Bar.PLAN] = 120.0
	var spoiled := _simulate(broken, 16, true, false, once)
	check(spoiled.recul == 0 and spoiled.fin == 100.0 and spoiled.saut <= 8.0, "a spoiled plan: the bar slows down but never goes back (%.1f points at once)" % spoiled.saut)
	# La première ouverture d'un gros monde : 4 s de copie des sauvegardes de partie.
	Bar.pace = 1.0
	var big := _simulate(good, 16, true, false, once, 4000.0)
	check(big.recul == 0 and big.fin == 100.0 and big.saut <= 6.0 and big.ecart <= 15.0, "4 s of copies before a big world: %.1f points at once, %.0f from a constant speed" % [big.saut, big.ecart])

	# La même sur le Web, un appareil lent : 10 s de graine, et la copie de 4 s seulement ensuite. La barre avance pendant qu'elle se fait.
	Bar.pace = 1.0
	var lazy := fresh.duplicate()
	for stage: int in lazy:
		lazy[stage] *= 10000.0 / fresh[Bar.SEED]
	var later := _simulate(lazy, 40, false, false, once, 0.0, 4000.0)
	check(later.recul == 0 and later.fin == 100.0 and later.saut <= 8.0 and later.copie >= 6.0, "4 s of copies only after a 10 s seed: %.1f points meanwhile, %.1f at once" % [later.copie, later.saut])

	# --- Une vraie ouverture, neuve puis rouverte ---
	Bar.pace = 1.0
	var fixture := Essais.du_test("barre").path_join("essai.json")
	SmoothTerrain.plan_folder = Essais.dossier("barre_plan") + "/"
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = load("res://scripts/menus/user_settings.gd").new(fixture)
	app.catalog = load("res://scripts/world/world_catalog.gd").new(fixture + ".worlds")
	root.add_child(app)
	await process_frame
	var item: Dictionary = app.catalog.create_world("Barre", "1864659616", "default", false, Generation.defaults())
	for round: String in ["a new world", "the same world again"]:
		app.open_world_loading(item.id)
		var back := 0
		var before := 0.0
		var jump := 0.0
		var frames := 0
		var first := -1.0
		while not (is_instance_valid(app.active_world) and app.page == "playing") and frames < 6000:
			await process_frame
			frames += 1
			var value: float = app.loading_bar.value
			if first < 0.0:
				first = value
			if value < before:
				back += 1
			jump = maxf(jump, value - before)
			before = value
		# Sans fenêtre et avec d'autres programmes : les images longues y comptent plus ; le saut se mesure avec fenêtre (tools/mesure_ouverture.gd).
		check(back == 0 and before == 100.0 and first < 25.0 and jump < 35.0, "%s, really opened: never backwards, from %.0f to %.0f, at most %.1f points at once (%d images)" % [round, first, before, jump, frames])
		app.active_world.terrain.write_plan(true)
		app.return_to_worlds()
		await process_frame
	app.queue_free()
	await process_frame
	Essais.effacer("barre_plan")
	Essais.du_test("barre")
	print("RESULT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
