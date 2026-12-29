extends SceneTree
# 0.0.9.10 (#60 Brioche, 2e partie ; #329 pelote de fibres).
# - Caresses de tous les célestes (clic droit, main vide) : Brioche se dandine, s'étire ou se roule (une autre à chaque
#   fois), l'écureuil penche la tête ; leurs animations (Blender).
# - Petite tape (clic gauche) sur un céleste : il râle, jamais blessé ; la 3e (la 4e si Brioche a bien confiance) fait
#   venir Brioche céleste (couronne, bâton, aura, éclair) ; éclair : 70 points la première fois, fatal ensuite, rien en
#   Créatif ; Brioche part un moment ; compte oublié après une journée de jeu ; gardé dans joueur.json.
# - Cadeau de Brioche (très grande confiance, une fois par journée de jeu) : une sorte d'objet, jusqu'à 50, 3 au sol au plus.
# - Pelote de fibres : objet partout (Créatif, carnet, icône, détails, fabrication, en main, au sol) ; agitée devant
#   Brioche, il joue, sa confiance monte (une fois par minute).
const Essais = preload("res://tools/essais.gd")
const Generation = preload("res://scripts/terrain/world_generation.gd")
const Species = preload("res://scripts/animals/animal_species.gd")
const Animals = preload("res://scripts/animals/animals.gd")
const Store = preload("res://scripts/world/world_store.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const Rules = preload("res://scripts/items/crafting_rules.gd")
const Carnet = preload("res://scripts/items/carnet.gd")
const ItemIcons = preload("res://scripts/items/item_icons.gd")
const GameSounds = preload("res://scripts/sounds/game_sounds.gd")
const GroundItems = preload("res://scripts/items/ground_items.gd")
const ObjectDetector = preload("res://scripts/items/object_detector.gd")
const Pelote = preload("res://scripts/animals/pelote.gd")
const GiftUI = preload("res://scripts/animals/gift_ui.gd")
const BriocheCeleste = preload("res://scripts/animals/brioche_celeste.gd")
const Health = preload("res://scripts/player/health.gd")
const WorldScene = preload("res://scenes/world.tscn")
const FOLDER := "res://.godot/essais/tests/brioche_celeste/brioche-celeste-test-monde"
const SEED := 2114718997
const DT := 1.0 / 30.0
var checks := 0
var failures := 0
var w: Node3D

func _initialize() -> void:
	Essais.du_test("brioche_celeste")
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
		await physics_frame

func go_to(spot: Vector2) -> void:
	w.player.global_position = Vector3(spot.x, w.terrain.height_at(spot.x, spot.y) + 0.05, spot.y)
	await frames(30)
	w.finish_terrain()
	await frames(6)

func run(seconds: float) -> void:
	for index in range(roundi(seconds / DT)):
		w.animals.update(DT)

func calm(animal, trust: float) -> void:
	animal.trust = trust
	animal.grudge = 0.0
	animal.hits = 0
	animal.away = 0.0
	animal.state = Species.WATCH
	animal.time_left = 0.0

func _run() -> void:
	# --- A. Les espèces et leurs modèles. ---
	var squirrel_info: Dictionary = Species.SPECIES.ecureuil
	var cat_info: Dictionary = Species.SPECIES.brioche
	check(bool(squirrel_info.get("pet", false)) and Species.clip_of(squirrel_info, Species.CARESS) == "caresse" and Species.clip_of(squirrel_info, Species.STARTLE) == "rale", "the squirrel can be caressed (caresse) and grumbles when tapped (rale)")
	var variants := [Species.clip_of(cat_info, Species.CARESS, 0), Species.clip_of(cat_info, Species.CARESS, 1), Species.clip_of(cat_info, Species.CARESS, 2)]
	check(variants == ["caresse_1", "caresse_2", "caresse_3"] and Species.clip_of(cat_info, Species.PLAY) == "joue" and bool(cat_info.get("purrs", false)), "Brioche: three caresses (waddles, stretches, rolls over) and play")
	check(not Array(cat_info.hidden).has("Couronne") and Array(cat_info.get("gold", [])).has("Couronne") and Array(cat_info.hidden).has("Baton"), "0.0.9.13: his golden crown is always worn; his staff hidden (only Brioche céleste holds it)")
	var cat_model: Node = load(str(cat_info.model)).instantiate()
	var cat_anim: AnimationPlayer = cat_model.find_child("AnimationPlayer", true, false)
	var cat_clips_ok := cat_anim != null
	for clip in ["caresse_1", "caresse_2", "caresse_3", "joue", "celeste"]:
		cat_clips_ok = cat_clips_ok and cat_anim.has_animation(clip) and cat_anim.get_animation(clip).length >= 1.0
	check(cat_clips_ok and cat_model.find_child("Baton", true, false) is MeshInstance3D and cat_model.find_child("Couronne", true, false) is MeshInstance3D, "Brioche's model: caresses, play, céleste animations ; crown and staff")
	cat_model.free()
	var squirrel_model: Node = load(str(squirrel_info.model)).instantiate()
	var squirrel_anim: AnimationPlayer = squirrel_model.find_child("AnimationPlayer", true, false)
	check(squirrel_anim != null and squirrel_anim.has_animation("caresse") and squirrel_anim.has_animation("rale"), "the squirrel's model: caress and grumble animations")
	squirrel_model.free()

	# --- B. Dans le monde : caresses. ---
	Store.delete_folder(FOLDER)
	w = WorldScene.instantiate()
	w.terrain_seed = SEED
	w.generation_options = Generation.defaults()
	w.save_folder = FOLDER
	w.load_distance = 4
	root.add_child(w)
	await frames(5)
	w.player.set_physics_process(false)
	var manager = w.animals
	var home: Vector2 = w.terrain.brioche_home()
	await go_to(home + Vector2(1.5, 0.0))
	run(1.0)
	var family = manager.by_species.brioche[0]
	var cat = family.members[0]
	cat.position = Vector3(home.x, w.terrain.height_at(home.x, home.y), home.y)
	calm(cat, 0.6)
	var cries := []
	manager.voiced.connect(func(_animal, _family, sound: String) -> void: cries.append(sound))
	var seen_variants := {}
	var caress_ok := true
	var last := -1
	for turn in range(4):
		calm(cat, 0.95)
		caress_ok = caress_ok and manager.pet(cat, family) and cat.state == Species.CARESS and cat.variant != last
		last = cat.variant
		seen_variants[cat.variant] = true
	check(caress_ok and seen_variants.size() >= 2 and cries.count("caresse") == 4, "Brioche: each caress a different one from the last (%d kinds seen), with its sound" % seen_variants.size())
	check(manager.purr_spots().size() == 1, "he purrs while caressed")
	run(3.5)
	check(cat.state != Species.CARESS, "the caress ends after a few seconds")
	var squirrel_at := Vector3(home.x + 3.0, w.terrain.height_at(home.x + 3.0, home.y + 2.0), home.y + 2.0)
	check(manager.place_animal("ecureuil", squirrel_at), "Créatif: a squirrel placed near Brioche")
	var squirrel_family = manager.families.filter(func(other) -> bool: return other.placed and other.species == "ecureuil")[0]
	var squirrel = squirrel_family.members[0]
	calm(squirrel, 0.9)
	check(manager.pet(squirrel, squirrel_family) and squirrel.state == Species.CARESS and cries.back() == "caresse", "the squirrel too can be caressed")

	# --- C. Petites tapes et Brioche céleste. ---
	calm(squirrel, 0.5)
	w.celeste_taps = 0
	w.celeste_tap_at = -100000.0
	var trust_before: float = squirrel.trust
	var tap: String = w.hit_animal(squirrel, squirrel_family, 15, w.player.global_position)
	check(tap == "tape" and squirrel.state == Species.STARTLE and squirrel.trust < trust_before and squirrel.dying <= 0.0 and squirrel.angry <= 0.0 and cries.back() == "rale", "a tap on the squirrel: it grumbles (stamps its foot), a little less trust, never hurt")
	check(w.celeste_taps == 1 and not is_instance_valid(w.celeste_node), "one tap counted, no Brioche céleste yet")
	calm(squirrel, 0.5)
	w.hit_animal(squirrel, squirrel_family, 15, w.player.global_position)
	calm(cat, 0.2)
	w.hit_animal(squirrel, squirrel_family, 15, w.player.global_position)
	check(is_instance_valid(w.celeste_node) and w.celeste_taps == 0, "the third tap of the day: Brioche céleste appears")
	check(cat.away > BriocheCeleste.END and cat.trust < 0.2, "the real Brioche goes away with him for a while, his trust drops")
	var cat_parts: Array = w.celeste_node.find_children("*", "MeshInstance3D", true, false)
	check(cat_parts.any(func(part) -> bool: return str(part.name) == "Baton" and part.visible) and cat_parts.any(func(part) -> bool: return str(part.name) == "Couronne" and part.visible), "Brioche céleste wears his crown and holds his staff")
	var struck := [false]
	var ended := [false]
	w.celeste_node.struck.connect(func() -> void: struck[0] = true)
	w.celeste_node.finished.connect(func() -> void: ended[0] = true)
	var health_before: int = w.health.value
	var scene_node = w.celeste_node
	for step in range(roundi((BriocheCeleste.END + 0.3) / DT)):
		if is_instance_valid(scene_node) and not scene_node.is_queued_for_deletion():
			scene_node._process(DT)
	check(struck[0] and ended[0], "he strikes the ground, the lightning falls, he leaves")
	check(w.health.value == health_before and w.celeste_bolts == 1, "Créatif: the lightning does no harm")
	await frames(2)
	# Survie : 70 points, puis fatal (dans la même journée de jeu).
	w.set_game_mode(Inventory.SURVIVAL)
	w.health.value = Health.MAX
	w.celeste_bolts = 0
	w._on_celeste_struck()
	check(w.health.value == Health.MAX - w.CELESTE_DAMAGE and w.last_hurt_cause == "brioche_celeste", "Survival: the first lightning of the day takes %d points" % w.CELESTE_DAMAGE)
	w.health.value = Health.MAX
	w._on_celeste_struck()
	check(w.health.dead() and w.death_open and w.death_message("brioche_celeste").contains("Nekoshi céleste"), "the next one is fatal (a gentle death message)")
	# Le lendemain : tout est oublié.
	w.day_count += 2
	check(w.game_minutes() - w.celeste_bolt_at > w.CELESTE_FORGET, "a game day later, the taps and the lightnings are forgotten")
	# Brioche a bien confiance : une tape de plus avant Brioche céleste.
	w.death_open = false
	w.health.value = Health.MAX
	w.set_game_mode(Inventory.CREATIVE)
	calm(cat, 0.9)
	w.celeste_taps = 0
	for turn in range(3):
		calm(squirrel, 0.5)
		cat.trust = 0.9
		w.hit_animal(squirrel, squirrel_family, 15, w.player.global_position)
	check(not is_instance_valid(w.celeste_node) and w.celeste_taps == 3, "Brioche trusts us a lot: the third tap is not enough")
	calm(squirrel, 0.5)
	cat.trust = 0.9
	w.hit_animal(squirrel, squirrel_family, 15, w.player.global_position)
	check(is_instance_valid(w.celeste_node), "... the fourth one is")
	w.celeste_node.free()
	# Sauvegarde : joueur.json « brioche ».
	w.celeste_taps = 2
	w.gift_at = 123.0
	var saved: Dictionary = w.player_data().get("brioche", {})
	w.celeste_taps = 0
	w.gift_at = 0.0
	w.brioche_load(saved)
	check(w.celeste_taps == 2 and is_equal_approx(w.gift_at, 123.0), "saved in joueur.json (taps, lightnings, last gift)")

	# --- D. Cadeau de Brioche. ---
	w.gift_at = 0.0
	check(not w.gift_ready(0.5) and w.gift_ready(0.8), "a gift only when Brioche trusts us a lot")
	var offered := GiftUI.offered()
	check(offered.size() > 40 and offered.has("pelote") and offered.has("caillou") and offered.all(func(id) -> bool: return ItemIcons.for_value(Inventory.catalog_item(id)) != null), "the gift picker: every item of the game, each with its picture")
	w.set_game_mode(Inventory.SURVIVAL)
	var got: int = w.receive_gift("caillou")
	check(got > 0 and got <= w.GIFT_MAX and not w.gift_ready(0.9), "the gift: up to 50 pebbles (%d received, what fits plus 3 on the ground at most), then not again right away" % got)
	# 0.0.9.34 (choix de l'utilisateur) : toutes les 12 heures réelles, plus une fois par journée de jeu.
	w.day_count += 2
	check(not w.gift_ready(0.9) and is_equal_approx(w.GIFT_EVERY, 43200.0), "two game days later: still no new gift (12 real hours)")
	w.gift_at -= 43201.0
	check(w.gift_ready(0.9), "12 real hours later, a new gift is possible")
	w.gift_at = Time.get_unix_time_from_system() + 90000.0
	check(w.gift_ready(0.9), "the PC clock set back: never blocked for good")
	w.gift_at -= 200000.0
	w.open_gift()
	check(w.gift_open and is_instance_valid(w.gift_ui) and w.gift_ui.tiles.size() == offered.size(), "the picker opens with all the pictures")
	# 0.0.9.14 (#357, demande de l'utilisateur) : après l'objet, combien (1 à 50, 50 au départ) ; − et + ; ✔ le donne.
	w.set_game_mode(Inventory.CREATIVE)
	var ui_gift: CanvasLayer = w.gift_ui
	ui_gift.choose("noisette")
	check(ui_gift.amount_box.visible and not ui_gift.choice_scroll.visible and ui_gift.amount == 50 and ui_gift.amount_label.text == "50" and ui_gift.more_button.disabled and ui_gift.chosen_picture.texture != null, "an item chosen: how many, 50 at first, its picture, the number under it (#357)")
	ui_gift.more_button.pressed.emit()
	ui_gift.less_button.pressed.emit()
	ui_gift.less_button.pressed.emit()
	ui_gift.set_amount(0)
	check(ui_gift.amount == 1 and ui_gift.less_button.disabled and ui_gift.slider.value == 1.0, "− and +: from 1 to 50, never less than 1")
	ui_gift.set_amount(7)
	var nuts_before := 0
	for place: Array in w.inventory._places():
		if w.inventory.item(place[0], place[1]).get("objet", "") == "noisette":
			nuts_before += Inventory.count(w.inventory.item(place[0], place[1]))
	w.gift_at = 0.0
	ui_gift.confirm()
	var nuts_after := 0
	for place: Array in w.inventory._places():
		if w.inventory.item(place[0], place[1]).get("objet", "") == "noisette":
			nuts_after += Inventory.count(w.inventory.item(place[0], place[1]))
	check(not w.gift_open and nuts_after - nuts_before == 7, "✔: exactly the number chosen is given (7 hazelnuts: %d)" % (nuts_after - nuts_before))
	w.open_gift()
	check(ui_gift.choice_scroll.visible and not ui_gift.amount_box.visible, "opened again: back to the pictures")
	w.close_gift()
	check(not w.gift_open, "Échap or ✕: closed, the gift stays ready")
	w.set_game_mode(Inventory.CREATIVE)

	# --- E. Pelote de fibres. ---
	calm(cat, 0.7)
	cat.played_at = -1000.0
	var plays_before := int(manager.meeting_entry("brioche").get("jeux", 0))
	check(manager.play(cat, family, cat.position + Vector3(0.5, 0.2, 0.0)) and cat.state == Species.PLAY and is_equal_approx(cat.trust, 0.7 + Animals.PLAY_TRUST) and int(manager.meeting_entry("brioche").get("jeux", 0)) == plays_before + 1 and cries.back() == "joue", "the ball waved in front of Brioche: he plays, his trust grows")
	check(manager.play(cat, family, cat.position) and is_equal_approx(cat.trust, 0.7 + Animals.PLAY_TRUST), "playing on: no more trust within a minute")
	calm(cat, 0.1)
	cat.grudge = Animals.GRUDGE_MAX
	check(not manager.play(cat, family, cat.position), "no mood to play: he goes away")
	check(Inventory.ITEMS.has("pelote") and Inventory.CATEGORIES.any(func(tab) -> bool: return tab.id == "equipment" and tab.objets.has("pelote")), "Créatif: the fibre ball in the Equipment tab")
	check(ItemIcons.texture("pelote") != null and Carnet.NODES.any(func(node) -> bool: return node.id == "pelote" and node.parent == "tresser" and node.onglet == "fabrication"), "its picture (Blender) and its case in the carnet, under Ficelle")
	check(Inventory.detail_lines(Inventory.catalog_item("pelote")).any(func(line) -> bool: return str(line).contains("Nekoshi")), "its details say what it is for")
	check(Rules.group_of("pelote") == "assembler" and ObjectDetector.ROLES.pelote == ["baton_pelote", "boule_pelote", "fil_pelote"], "crafting: F → Assembler → Pelote de fibres (stick, 3 fibres, string)")
	var stick := {"objet": "branche", "essence": 1, "epaisseur": 2.0, "fin": 1.8, "longueur": 0.6}
	check(Rules.fits_more("baton_pelote", stick) and not Rules.fits_more("baton_pelote", {"objet": "branche", "epaisseur": 6.0, "fin": 5.0, "longueur": 0.6}) and Rules.fits_more("fil_pelote", {"objet": "ficelle_lin"}), "a thin stick and a string fit, a thick branch does not")
	var made: Dictionary = Rules.pelote_result(stick, "fibre_lin", {"objet": "ficelle_lin"})
	check(made.objet == "pelote" and Inventory.count(made) == 1 and Inventory.unit_weight(made) > 0.0, "the fibre ball made (%s g)" % str(Inventory.unit_weight(made)))
	check(GroundItems.size_of({"objet": "pelote"}) > 0.0 and Pelote.ground_mesh().get_surface_count() == 1, "on the ground: its model (stick, string, ball)")
	var hand = w.player.hand_view
	hand.show_item({"objet": "pelote", "pile": [{}]})
	await frames(3)
	var dangling: Array = hand.find_children("PeloteQuiPend", "", true, false)
	check(dangling.size() == 1 and Pelote.ball_at != Vector3.INF, "in hand: the ball hangs from the stick on its string")
	hand.show_item({})
	await frames(2)
	check(Pelote.ball_at == Vector3.INF, "put away: nothing hangs any more")
	# 0.0.9.23 (#380) : la pelote en main, un clic droit ne la pose jamais (même sans Brioche devant) : un petit mot.
	w.inventory.put("bar", w.inventory.selected(), {"objet": "pelote", "nombre": 1})
	w.notice = ""
	var kept: bool = w.feed_aimed_animal() and str(w.inventory.held().get("objet", "")) == "pelote"
	check(kept and (w.notice.contains("Agitez") or w.notice.contains("envie")), "#380: right click with the fibre ball: never put down (%s)" % w.notice)

	# --- F. Sons. ---
	var sounds_ok := true
	for sound in ["celeste_couronne", "celeste_baton", "celeste_aura", "celeste_eclair", "celeste_depart"]:
		sounds_ok = sounds_ok and GameSounds.has(sound)
	for sound in w.SOUND_FALLBACKS:
		sounds_ok = sounds_ok and GameSounds.has(str(w.SOUND_FALLBACKS[sound]))
	check(sounds_ok, "sounds: Brioche céleste (made by the game), caresses and play (recordings awaited: a close sound meanwhile)")

	root.remove_child(w)
	w.free()
	Store.delete_folder(FOLDER)
	print("RESULT: %d brioche céleste checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
