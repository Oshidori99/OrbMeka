extends "res://scripts/world/world_animals.gd"
# Le monde, partie 7 sur 8 (la première, world_base.gd, les présente) :
# survie : vie, mort, manger, feux et torches, lancer une arme, sons et musique du monde.

func _strike_progress(before: float, now: float, seconds: float, wood: bool, at: Vector3, chips: Color = CHIP_WOOD, stone: bool = false) -> Array:
	var can_swing: bool = is_instance_valid(player) and player.has_method("strike_clip")
	var clip: String = player.strike_clip(wood) if can_swing else ("casser_main" if wood else "creuser_main")
	var plan: Dictionary = GestureClock.plan(clip, seconds)
	var had: int = GestureClock.struck(plan, before)
	var done: int = GestureClock.struck(plan, now)
	if can_swing:
		player.swing(clip, now, plan.first, plan.period)
	if done > had:
		_on_strike(clip, at, chips, done >= int(plan.count), "bois" if wood else ("pierre" if stone else "terre"))
	return [done >= int(plan.count), float(done) / float(plan.count)]

# Un coup vient de toucher (clip : le coup ; at : le point visé ; last : le dernier, le travail est fait ; matter : ce
# qu'il touche : bois, pierre ou terre) : des éclats, et le son du coup (0.0.8.69), au moment exact de l'impact.
func _on_strike(clip: String, at: Vector3, chips: Color, last: bool, matter: String = "bois") -> void:
	_debris(at, chips, 6)
	# Le dernier coup dans le sol : c'est le son du terrain qui cède qu'on entend (sculpt).
	if matter != "bois" and last:
		return
	play_sound(strike_sound(clip, matter), at)

# Le son d'un coup selon l'outil (clip) et ce qu'il touche.
static func strike_sound(clip: String, matter: String) -> String:
	match matter:
		"bois":
			return "casser_bois" if clip == "casser_main" else "coup_hache"
		"pierre":
			return "coup_pioche" if clip == "coup_pioche" else "frapper_pierre"
	return "coup_pioche" if clip == "coup_pioche" else "gratter_terre"

# --- 0.0.8.77 (demande de l'utilisateur) : les sons de la nage et sous l'eau ---
# Une brasse à chaque mouvement de nage (plus souvent en nageant vite) ; sortir de l'eau : elle ruisselle. Sous l'eau :
# les effets et l'ambiance sont étouffés (la musique non), un grondement sourd tout autour, des bulles de temps en temps.
const STROKE_EVERY := 0.95
const STROKE_EVERY_FAST := 0.65
const UNDERWATER_BED_GAIN := 0.45
const BUBBLES_WAIT := Vector2(2.0, 5.0)
var _stroke_wait := 0.3
var _bubbles_wait := 1.5
var _was_swimming := false
var _out_wait := 0.0
var _muffle := 0.0

# --- 0.0.8.80 (#282, demande de l'utilisateur : on n'entend jamais les feuilles des arbres) ---
# Dans le feuillage d'un arbre debout (sa couronne : du haut du tronc à la cime, rayon un peu réduit) : en bougeant, les
# feuilles froissent (plus souvent et plus fort en allant vite) ; y tomber ou y sauter : un grand froissement. La couronne
# est cherchée toutes les FOLIAGE_CHECK s autour du joueur (une sphère, seulement les arbres : léger).
const FOLIAGE_CHECK := 0.2
const FOLIAGE_REACH := 9.0
const FOLIAGE_EVERY := 0.55
const FOLIAGE_FALL_SPEED := 3.0
var in_foliage := false
var _foliage_check := 0.0
var _foliage_wait := 0.0
var _foliage_big_wait := 0.0

# Vrai si « at » (le milieu du corps) est dans la couronne d'un arbre debout.
func foliage_at(at: Vector3) -> bool:
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if space == null:
		return false
	var query := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = FOLIAGE_REACH
	query.shape = ball
	query.transform = Transform3D(Basis.IDENTITY, at)
	query.collide_with_areas = false
	for found: Dictionary in space.intersect_shape(query, 64):
		var tree := found.collider as Node3D
		if tree == null or not tree.is_in_group("trees") or not tree.has_meta("kind") or tree.has_meta("falling") or _tree_is_lying(tree):
			continue
		var crown := _tree_hit(tree, tree.global_position, Vector3.FORWARD, 0.0)
		var height: float = at.y - tree.global_position.y
		var flat := Vector2(at.x - tree.global_position.x, at.z - tree.global_position.z).length()
		if height > float(crown.crown_from) - 0.3 and height < float(crown.length) + 0.3 and flat < float(crown.crown_radius) * 0.8:
			return true
	return false

func _update_foliage_sounds(delta: float) -> void:
	if not is_instance_valid(sounds) or not is_instance_valid(player) or behind_loading:
		return
	_foliage_check -= delta
	_foliage_wait -= delta
	_foliage_big_wait -= delta
	if _foliage_check <= 0.0:
		_foliage_check = FOLIAGE_CHECK
		var was := in_foliage
		in_foliage = foliage_at(player.global_position + Vector3.UP * 0.9)
		# Y entrer en tombant ou en sautant : un grand froissement.
		if in_foliage and not was and absf(player.velocity.y) > FOLIAGE_FALL_SPEED and _foliage_big_wait <= 0.0:
			_foliage_big_wait = 1.0
			_foliage_wait = FOLIAGE_EVERY
			sounds.play_near("chute_feuillage", -2.0)
	if not in_foliage:
		return
	var speed := player.velocity.length()
	if speed > 0.6 and _foliage_wait <= 0.0:
		_foliage_wait = clampf(FOLIAGE_EVERY * 3.0 / maxf(speed, 1.0), 0.25, FOLIAGE_EVERY)
		sounds.play_near("feuillage", clampf(-12.0 + speed * 1.5, -12.0, -3.0))

func _update_water_sounds(delta: float) -> void:
	if not is_instance_valid(sounds) or not is_instance_valid(player):
		return
	var muffle := move_toward(_muffle, 1.0 if underwater else 0.0, delta * 4.0)
	if muffle != _muffle:
		_muffle = muffle
		GameSounds.set_muffle(muffle)
	sounds.set_bed("sous_eau", UNDERWATER_BED_GAIN if underwater else 0.0)
	var swimming: bool = player.swimming
	if swimming and Vector2(player.velocity.x, player.velocity.z).length() > 0.6:
		_stroke_wait -= delta
		if _stroke_wait <= 0.0:
			_stroke_wait = STROKE_EVERY_FAST if player.running else STROKE_EVERY
			play_sound("nage", player.global_position + Vector3.UP * 1.2, -7.0 if underwater else -3.0)
	else:
		_stroke_wait = minf(_stroke_wait, 0.25)
	if underwater:
		_bubbles_wait -= delta
		if _bubbles_wait <= 0.0:
			_bubbles_wait = randf_range(BUBBLES_WAIT.x, BUBBLES_WAIT.y)
			play_sound("bulles", player.camera.global_position + Vector3.UP * 0.2, -10.0)
	# Sortir de l'eau (à pied ou d'un bond) : elle ruisselle.
	# Une fois toutes les 2 s au plus (au bord, on peut passer plusieurs fois de nager à marcher).
	_out_wait = maxf(_out_wait - delta, 0.0)
	if _was_swimming and not swimming and not underwater and _out_wait <= 0.0 and player.water_depth() < player.SWIM_DEPTH:
		_out_wait = 2.0
		play_sound("sortir_eau", player.global_position + Vector3.UP * 0.8, -6.0)
	_was_swimming = swimming

# --- 0.0.8.76 (demande de l'utilisateur) : les sons des gestes, au moment noté de chaque geste ---
# Fabrication : le percuteur touche, l'éclat s'enfonce, un tour est serré… (crafting_ui.gd gesture_impact), entendu
# tout près (dans ses mains).
func _on_craft_impact(action: String) -> void:
	var made: Array = CraftingUI.impact_sound(action, is_instance_valid(crafting_ui) and crafting_ui.cracking())
	if not made.is_empty() and is_instance_valid(sounds):
		sounds.play_near(str(made[0]), float(made[1]))

# La main (vue à la première personne) : une bouchée (manger), la main arrive à la poche ou au sac (prendre, ranger).
func _on_hand_impact(clip: String, _side: String) -> void:
	if not is_instance_valid(sounds):
		return
	match clip:
		"manger":
			sounds.play_near("croquer", -2.0)
		"prendre":
			sounds.play_near("ranger", -4.0)

# Le sol pour l'oreille : herbe, terre, sable, pierre, neige, gravier, aiguilles (kind : la matière ; at : l'endroit).
func ground_sound(kind: int, at: Vector3) -> String:
	match kind:
		SmoothTerrain.SAND:
			return "sable"
		SmoothTerrain.SNOW:
			return "neige"
		SmoothTerrain.GRAVEL:
			return "gravier"
		SmoothTerrain.NEEDLES:
			return "aiguilles"
		SmoothTerrain.STONE, SmoothTerrain.DARK_STONE, SmoothTerrain.MOTHER_ROCK, SmoothTerrain.LIMESTONE, SmoothTerrain.COAL, SmoothTerrain.FLINT:
			return "pierre"
		SmoothTerrain.CLAY, SmoothTerrain.MUD:
			return "terre"
	return "terre" if _grass_skipped(at) else "herbe"

# Le son d'un pas là où est le joueur : dans l'eau, sur un rocher, sinon selon le sol.
func step_sound() -> String:
	if player.water_depth() > 0.05:
		return "pas_eau"
	for index in range(player.get_slide_collision_count()):
		var under: Object = player.get_slide_collision(index).get_collider()
		if under is Node and ((under as Node).is_in_group("rocks") or (under as Node).is_in_group("pebbles")):
			return "pas_pierre"
	return "pas_" + ground_sound(ground_kind_under(player.global_position + Vector3.UP * 0.3), player.global_position)

func _on_step(running_now: bool) -> void:
	play_sound(step_sound(), player.global_position, -5.0 if running_now else -9.0)

func _on_jump() -> void:
	play_sound("saut", player.global_position, -8.0)

# --- 0.0.8.71 (demande de l'utilisateur) : la musique de la partie (game_music.gd) ---
# Le moment : « grotte » quand on est enfermé sous terre (peu de ciel visible), sinon « jour » ou « nuit ». Il doit durer
# quelques secondes avant de compter (passer sous un surplomb ne change pas la musique). Un morceau, puis un silence.
const GameMusic = preload("res://scripts/sounds/game_music.gd")
const MUSIC_STABLE := 5.0
const MUSIC_CAVE_BELOW := 0.3
var music: Node
var _music_moment := ""
var _music_since := 0.0

# 0.0.8.112 (#318, choix de l'utilisateur) : le jour, la musique du lieu : près de l'eau (rivière ou lac), dans une pinède,
# dans une forêt de feuillus (vergers compris), sinon le jour. Priorité : grotte > nuit > eau > forêt > jour (la nuit en
# forêt, on entend la nuit). Le lieu est revu toutes les 2 s (quelques lectures par zone, léger aussi sur le Web) et doit
# durer MUSIC_STABLE comme les autres moments ; un lieu sans morceau joue le jour (game_music.gd).
const MUSIC_PLACE_EVERY := 2.0
const MUSIC_RIVER_NEAR := 16.0
var music_place := "jour"
var _music_place_wait := 0.0

func music_moment() -> String:
	if sky_open < MUSIC_CAVE_BELOW:
		return "grotte"
	if not DayNight.is_day(sun_time()):
		return "nuit"
	return music_place

# Le lieu à cet endroit (pour la musique) : « eau », « pinede », « feuillus » ou « jour ».
func music_place_at(at: Vector2) -> String:
	if terrain == null:
		return "jour"
	var river: Dictionary = terrain.river_near(at)
	if not river.is_empty() and float(river.distance) <= float(river.width) + MUSIC_RIVER_NEAR:
		return "eau"
	if not lake_spot(Vector3(at.x, 0.0, at.y)).is_empty():
		return "eau"
	var forest: Dictionary = terrain.forest_at(at)
	if not forest.is_empty():
		return "pinede" if int(forest.forest.kind) == SmoothTerrain.FOREST_PINE else "feuillus"
	return "jour"

func _update_music(delta: float) -> void:
	_music_place_wait -= delta
	if _music_place_wait <= 0.0 and is_instance_valid(player):
		_music_place_wait = MUSIC_PLACE_EVERY
		music_place = music_place_at(Vector2(player.global_position.x, player.global_position.z))
	var moment := music_moment()
	if moment != _music_moment:
		_music_moment = moment
		_music_since = 0.0
	_music_since += delta
	if not is_instance_valid(music):
		music = GameMusic.of(self)
		music.ask(moment)
	elif _music_since >= MUSIC_STABLE:
		music.ask(moment)

# --- 0.0.8.70 (demande de l'utilisateur) : sons en boucle autour du joueur (bus « Ambiance ») ---
# Les feux de camp et les torches allumés les plus proches crépitent (aussi la torche portée), la rivière la plus
# proche coule, le lac le plus proche clapote. Revu deux fois par seconde ; chaque boucle monte et s'éteint en douceur
# (game_sounds.gd, set_loop).
const AMBIENCE_EVERY := 0.5
const FIRE_HEAR := 30.0
const RIVER_HEAR := 28.0
const LAKE_RINGS := [0.0, 4.0, 9.0, 16.0]
var _ambience_wait := 0.0

func _update_ambience(delta: float) -> void:
	_ambience_wait -= delta
	if _ambience_wait > 0.0 or not is_instance_valid(sounds) or not is_instance_valid(player):
		return
	_ambience_wait = AMBIENCE_EVERY
	var ear: Vector3 = player.camera.global_position
	var fires := []
	var torches := []
	if is_instance_valid(hand_light) and hand_light.visible:
		torches.append(ear + Vector3.DOWN * 0.3)
	if is_instance_valid(ground):
		var spots: Array = ground.lit_spots.duplicate()
		spots.sort_custom(func(a: Array, b: Array) -> bool: return ear.distance_squared_to(a[0]) < ear.distance_squared_to(b[0]))
		for spot: Array in spots:
			if ear.distance_to(spot[0]) > FIRE_HEAR:
				continue
			if spot[1]:
				fires.append((spot[0] as Vector3) + Vector3.UP * 0.3)
			else:
				torches.append((spot[0] as Vector3) + Vector3.UP * 0.5)
	sounds.set_loop("feu_boucle", fires.slice(0, GameSounds.LOOP_VOICES), -3.0, FIRE_HEAR)
	sounds.set_loop("torche_boucle", torches.slice(0, 2), -14.0, 14.0)
	sounds.set_loop("eau_riviere", river_spot(ear), -5.0, RIVER_HEAR + 4.0)
	sounds.set_loop("eau_lac", lake_spot(ear), -10.0, 24.0)
	# 0.0.9.8 (#60) : Brioche ronronne quand il se frotte (un son doux, entendu de près). 0.0.9.14 (#358, demande de
	# l'utilisateur) : aussi en mangeant et au repos près de nous en grande confiance ; plus fort, entendu à 10 m.
	sounds.set_loop("brioche_ronron", animals.purr_spots() if animals != null else [], PURR_DB, PURR_HEAR)
	# 0.0.9.14 (#358) : Brioche qui mange près de nous : il grignote à l'arrivée, puis toutes les BRIOCHE_NIBBLE_EVERY s.
	# 0.0.9.23 (#371, l'utilisateur : « on ne les entend pas manger ») : tous les animaux qui ont un son « mange »
	# grignotent ainsi par petites rafales tant qu'ils mangent (NIBBLE_MOST à la fois au plus, les plus proches).
	_update_nibbles(ear)

const PURR_DB := -1.0
const PURR_HEAR := 10.0
const BRIOCHE_NIBBLE_EVERY := 1.5
const BRIOCHE_NIBBLE_DB := -3.0
const NIBBLE_MOST := 2
const NIBBLE_DB := -8.0
# Pour chaque animal qui mange (son id) : secondes avant sa prochaine rafale.
var _nibble_wait := {}

func _update_nibbles(ear: Vector3) -> void:
	var eating: Array = animals.eating_near(ear, EAT_SOUND_REACH, NIBBLE_MOST) if animals != null else []
	var still := {}
	for pair: Array in eating:
		var animal = pair[0]
		var family = pair[1]
		var sound := str(ANIMAL_SOUNDS.get(family.species, {}).get("mange", ""))
		if sound.is_empty():
			continue
		var key: int = animal.get_instance_id()
		var brioche: bool = family.species == "brioche"
		# Le premier grignotement vient du signal « ate » (_on_animal_ate), sauf pour Brioche.
		var wait: float = float(_nibble_wait.get(key, 0.0 if brioche else BRIOCHE_NIBBLE_EVERY)) - AMBIENCE_EVERY
		if wait <= 0.0:
			wait = BRIOCHE_NIBBLE_EVERY * randf_range(0.8, 1.3)
			var at: Vector3 = animal.position + Vector3.UP * 0.12
			var db: float = BRIOCHE_NIBBLE_DB if brioche else NIBBLE_DB
			play_sound(sound, at, db)
			play_sound(sound, at, db - 2.0, randf_range(0.45, 0.7))
		still[key] = wait
	_nibble_wait = still

# Là où coule la rivière la plus proche de l'oreille ([] : aucune à portée).
func river_spot(ear: Vector3) -> Array:
	if terrain == null:
		return []
	var at := Vector2(ear.x, ear.z)
	var river: Dictionary = terrain.river_near(at)
	if river.is_empty() or float(river.distance) > RIVER_HEAR:
		return []
	# Vers où elle est : la direction où elle se rapproche le plus.
	var toward := Vector2.ZERO
	var best := float(river.distance)
	var reach := clampf(float(river.distance), 1.0, 6.0)
	for step in range(8):
		var way := Vector2.from_angle(TAU * step / 8.0)
		var there: Dictionary = terrain.river_near(at + way * reach)
		if not there.is_empty() and float(there.distance) < best:
			best = float(there.distance)
			toward = way
	var spot := at + toward * float(river.distance)
	var level := water_surface(spot)
	return [Vector3(spot.x, level if level > -1000.0 else ear.y - 1.5, spot.y)]

# Là où est l'eau du lac la plus proche de l'oreille ([] : aucun lac tout près).
func lake_spot(ear: Vector3) -> Array:
	if terrain == null:
		return []
	var at := Vector2(ear.x, ear.z)
	for ring: float in LAKE_RINGS:
		for step in range(1 if ring == 0.0 else 8):
			var spot := at + Vector2.from_angle(TAU * step / 8.0) * ring
			if not terrain.lake_at(spot).is_empty():
				var level: float = terrain.water_level_at(spot)
				return [Vector3(spot.x, level if level > -1000.0 else ear.y - 1.5, spot.y)]
	return []

# Le terrain creusé, cassé (add false) ou posé (add true) : son selon la matière. Un coup déclenché par un clic :
# entendu au moment où l'outil touche (un instant après le clic).
func _terrain_sound(add: bool, kind: int, at: Vector3) -> void:
	var matter := ground_sound(kind, at)
	var sound := ""
	if add:
		sound = "poser_sable" if matter in ["sable", "neige"] else ("poser_pierre" if matter in ["pierre", "gravier"] else "poser_terre")
	elif matter == "pierre":
		sound = "casser_pierre"
	else:
		sound = "creuser_" + (matter if matter in ["sable", "gravier", "neige"] else "terre")
	var delay := 0.0
	if is_instance_valid(player) and is_instance_valid(player.hand_view):
		var clock: RefCounted = player.hand_view.clock
		if clock.phase == GestureClock.FRAPPE and not clock.driven():
			delay = GestureClock.LEAD
	play_sound(sound, at, 0.0, delay)
const HealthBar = preload("res://scripts/player/health_bar.gd")
const UiTheme = preload("res://scripts/menus/ui_theme.gd")
const HURT_SECONDS := 0.5
const SHAKE := 0.05
var eat_chain := false
const EAT_TAP := 0.25
const HURT_SHADER := "shader_type canvas_item;
uniform float strength = 0.0;
void fragment() {
	vec2 d = (UV - 0.5) * vec2(1.0, 0.8);
	float edge = smoothstep(0.3, 0.75, length(d) * 1.4);
	COLOR = vec4(0.7, 0.0, 0.0, edge * strength * 0.65);
}"
var health_bar: Control
var hurt_veil: ColorRect
var hurt_time := 0.0
# 0.0.8.9 (#242, demande de l'utilisateur) : force de l'effet selon les points perdus : une piqûre, à peine ; une grosse
# chute ou un arbre, un rouge marqué, plus long, et une vraie secousse de la vue (HURT_FULL points : effet entier).
var hurt_power := 1.0
const HURT_FULL := 30.0
var eat_time := -1.0

func _create_health_hud(layer: CanvasLayer) -> void:
	hurt_veil = ColorRect.new()
	hurt_veil.name = "HurtVeil"
	hurt_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hurt_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var look := ShaderMaterial.new()
	look.shader = Shader.new()
	look.shader.code = HURT_SHADER
	hurt_veil.material = look
	hurt_veil.visible = false
	layer.add_child(hurt_veil)
	health_bar = HealthBar.new()
	health_bar.text_scale = text_scale
	layer.add_child(health_bar)
	health_bar.value = health.value
	health_bar.visible = survival()

func _on_landed(height: float, water: float) -> void:
	# 0.0.8.69 : le son : un plouf dans l'eau, sinon un choc sourd, plus fort de plus haut (rien pour une petite marche).
	if water > 0.3:
		play_sound("plouf", player.global_position, clampf(-10.0 + height * 2.0, -10.0, 0.0))
	elif height > 0.3:
		play_sound("atterrir", player.global_position, clampf(-12.0 + height * 3.0, -12.0, 0.0))
		play_sound(step_sound(), player.global_position, -6.0)
	if fall_ignored:
		fall_ignored = false
		return
	# Dans l'eau (assez profonde pour ralentir la marche) : rien.
	if water > PlayerScript.WADE_DEPTH:
		return
	hurt(Health.fall_damage(height, ground_kind_under(player.position) == SmoothTerrain.SAND, Rules.value("points/chute_hauteur", Health.FALL_SAFE), Rules.value("points/chute_metre", Health.FALL_PER_METER)), "chute")
const KNOCK_DROP := 0.8

# --- 0.1.2.4 (#199) : les dangers réglés dans le panneau de commandes (« degats/<danger> », × 0 à × 3) ---
# Un danger par cause de hurt ; une espèce : « animaux ». Le facteur s'applique après la difficulté.
const DANGERS := ["chute", "arbre", "ortie", "feu", "mains"]
# Par danger, ce que l'arrondi a pris en trop, rendu au coup suivant : à × 0,25, les orties (1 point à la fois) piquent tout de
# suite, puis une fois sur quatre ; jamais gratuit, sauf à × 0.
var _hurt_ahead := {}

func ruled_damage(points: int, cause: String) -> int:
	if Rules.active.is_empty() or points <= 0:
		return points
	var danger := cause if cause in DANGERS else ("animaux" if AnimalSpecies.SPECIES.has(cause) else "")
	var share := Rules.factor("degats/" + danger)
	if share <= 0.0:
		return 0
	if is_equal_approx(share, 1.0):
		return points
	var wanted := points * share - float(_hurt_ahead.get(danger, 0.0))
	var given := maxi(ceili(wanted - 0.001), 0)
	_hurt_ahead[danger] = given - wanted
	return given

func hurt(points: int, cause: String = "", push: Vector3 = Vector3.ZERO, exact := false) -> int:
	if not survival() or points <= 0 or invincible():
		return 0
	# 0.0.9.12 (#333) : selon la difficulté du monde (« exact » : déjà décidé, l'éclair de Brioche céleste).
	if not exact:
		points = ruled_damage(scaled_damage(points), cause)
		if points <= 0:
			return 0
	var lost := health.damage(points)
	if lost > 0:
		last_hurt_cause = cause
	if lost > 0 and is_instance_valid(player):
		play_sound("piqure" if cause == "ortie" else "mal", player.global_position, -4.0 if cause == "ortie" else -2.0)
		var distance := safe_knock(player.global_position, push)
		if distance > 0.0:
			player.knock_back(push, distance)
	if lost > 0:
		hurt_power = maxf(clampf(lost / HURT_FULL, 0.15, 1.0), hurt_power if hurt_time > 0.0 else 0.0)
		hurt_time = HURT_SECONDS * (0.6 + 0.8 * hurt_power)
		inventory_unsaved = true
		if is_instance_valid(health_bar):
			health_bar.hurt()
	if health.dead() and not death_open:
		_out_of_strength()
	return lost

# La longueur du recul « push » depuis « from » : raccourcie avant un vide (une marche de plus de KNOCK_DROP) ou une pente
# qui monte de plus de 0,5 m (le terrain arrête aussi le joueur, move_and_slide).
func safe_knock(from: Vector3, push: Vector3) -> float:
	var flat := Vector3(push.x, 0.0, push.z)
	if flat.length() < 0.001 or not is_instance_valid(terrain):
		return 0.0
	var direction := flat.normalized()
	var ground := terrain.height_at(from.x, from.z)
	var safe := 0.0
	var step := 0.1
	while safe + step <= flat.length() + 0.001:
		var at := from + direction * (safe + step)
		var height := terrain.height_at(at.x, at.z)
		if height < ground - KNOCK_DROP or height > ground + 0.5:
			break
		safe += step
	return safe

# --- 0.0.8.1 (#205, demandes de l'utilisateur) : mort et réapparition ---
# Vie à 0 : petit écran « À bout de forces… » (rien de gore), la souris libérée, puis « Revenir au départ » : point de
# départ, vie pleine. Objets portés (mains et poches) : selon le réglage du monde, ils tombent sur place, éparpillés
# autour (au sol comme des objets jetés, enregistrés dans objets.json, sans limite de temps) ou on les garde.
var death_items := "drop"
var death_layer: CanvasLayer
var death_note: Label
var death_cause: Label
var death_button: Button
var death_home_button: Button

# 0.0.9.5 : la phrase sous « À bout de forces… », selon le dernier mal reçu (world.hurt « cause » ; un animal : son
# espèce). Rien de gore.
const DEATH_MESSAGES := {
	"chute": "Une chute de trop haut.",
	"arbre": "Un arbre vous est tombé dessus.",
	"ortie": "Trop d'orties.",
	"feu": "Resté trop longtemps dans le feu.",
	# 0.0.9.30 (#390) : gros bois cassé à mains nues.
	"mains": "Trop de gros bois cassé à mains nues.",
	"sphere": "Une sphère vous a roulé dessus.",
	# 0.0.9.6 (#326) : les hostiles.
	"rat_demon": "Les rats démons étaient trop nombreux.",
	"piranha": "Les piranhas de ce lac ont eu raison de vous.",
	# 0.0.9.10 (#60) : on ne tape pas les célestes.
	"brioche_celeste": "L'éclair de Nekoshi céleste : on ne tape pas les célestes.",
}

static func death_message(cause: String) -> String:
	if DEATH_MESSAGES.has(cause):
		return str(DEATH_MESSAGES[cause])
	if AnimalSpecies.SPECIES.has(cause):
		return "Mordu par %s." % ("un " + str(AnimalSpecies.SPECIES[cause].name).to_lower())
	return ""
const DEATH_SPREAD := Vector2(0.2, 1.2)

func _out_of_strength() -> void:
	death_open = true
	hurt_time = 0.0
	player.actions.cancel()
	close_inventory(false)
	close_crafting(false)
	if brush_open:
		close_brush_menu()
	eat_time = -1.0
	var dropped := 0
	if death_items != "keep":
		dropped = drop_all_items(player.global_position)
	inventory_unsaved = true
	player.release_controls()
	_show_death_screen(dropped)

# Tout ce qu'on porte tombe autour de « at », un par un ; rend le nombre d'objets tombés.
func drop_all_items(at: Vector3) -> int:
	if not is_instance_valid(ground):
		return 0
	var count := 0
	# 0.0.8.21 (#207) : aussi ce que contiennent les sacs, puis les sacs eux-mêmes.
	var dropped := []
	for place in inventory.carried_places():
		dropped.append_array(Inventory.units(inventory.remove(place[0], place[1], true)))
	for which in [1, 0]:
		var worn := inventory.take_off_bag(which)
		if not worn.is_empty():
			dropped.append(worn)
	if not dropped.is_empty():
		for unit in dropped:
			var angle := randf() * TAU
			var reach := randf_range(DEATH_SPREAD.x, DEATH_SPREAD.y)
			var near := at + Vector3(cos(angle) * reach, 0.0, sin(angle) * reach)
			ground.drop(unit, at + Vector3.UP * 1.0, near, _rest_height, 0.1)
			count += 1
	return count

func _show_death_screen(dropped: int) -> void:
	if not is_instance_valid(death_layer):
		death_layer = CanvasLayer.new()
		death_layer.name = "DeathScreen"
		death_layer.layer = 5
		add_child(death_layer)
		var veil := ColorRect.new()
		veil.color = Color(0.05, 0.04, 0.08, 0.72)
		veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		death_layer.add_child(veil)
		var box := VBoxContainer.new()
		box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		box.grow_horizontal = Control.GROW_DIRECTION_BOTH
		box.grow_vertical = Control.GROW_DIRECTION_BOTH
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", roundi(14 * text_scale))
		death_layer.add_child(box)
		var title := Label.new()
		title.text = "À bout de forces…"
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", roundi(34 * text_scale))
		title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.82))
		box.add_child(title)
		# 0.0.9.5 : ce qui l'a mis à bout de forces.
		death_cause = Label.new()
		death_cause.name = "Cause"
		death_cause.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		death_cause.add_theme_font_size_override("font_size", roundi(19 * text_scale))
		death_cause.add_theme_color_override("font_color", Color(1.0, 0.93, 0.88))
		box.add_child(death_cause)
		death_note = Label.new()
		death_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		death_note.add_theme_font_size_override("font_size", roundi(17 * text_scale))
		box.add_child(death_note)
		death_button = Button.new()
		death_button.text = "Revenir au départ"
		# 0.1.2.3 (#375) : bien visible, comme les autres boutons de la partie.
		death_button.theme = UiTheme.game_theme()
		death_button.add_theme_font_size_override("font_size", roundi(20 * text_scale))
		death_button.custom_minimum_size = Vector2(260, 46) * text_scale
		death_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		death_button.pressed.connect(respawn)
		box.add_child(death_button)
		# 0.1.1.2 (demande de l'utilisateur) : ou s'arrêter là. Enregistré comme déjà réapparu, au départ, vie pleine (player_data).
		death_home_button = Button.new()
		death_home_button.text = "Revenir à l'accueil"
		death_home_button.add_theme_font_size_override("font_size", roundi(16 * text_scale))
		death_home_button.custom_minimum_size = Vector2(200, 38) * text_scale
		death_home_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		# Un fond clair : sur l'écran sombre, on voit que c'est un bouton.
		for state in ["normal", "hover", "pressed"]:
			var fill := StyleBoxFlat.new()
			fill.bg_color = Color(1.0, 1.0, 1.0, 0.26 if state == "hover" else 0.14)
			fill.set_corner_radius_all(4)
			death_home_button.add_theme_stylebox_override(state, fill)
		death_home_button.pressed.connect(func() -> void: death_left.emit())
		box.add_child(death_home_button)
	death_cause.text = death_message(last_hurt_cause)
	death_cause.visible = not death_cause.text.is_empty()
	if death_items == "keep":
		death_note.text = "Vous gardez vos objets."
	elif dropped > 0:
		death_note.text = "Vos objets sont restés là où vous êtes tombé : allez les rechercher."
	else:
		death_note.text = "Vous ne portiez rien."
	death_layer.visible = true
	death_button.grab_focus()

# Réapparition au point de départ (plus tard : au lit), vie pleine.
func respawn() -> void:
	if not death_open:
		return
	death_open = false
	if is_instance_valid(death_layer):
		death_layer.visible = false
	health.reset()
	_go_to_start()
	inventory_unsaved = true
	take_mouse()


# 0.0.8.8 (demande de l'utilisateur) : marcher dans des orties pique, tant qu'on y reste (Survie) : NETTLE_WALK point toutes
# les NETTLE_TICK s, avec l'effet de dégât.
var nettle_time := 0.0

func _step_nettles(delta: float) -> void:
	nettle_time += delta
	if nettle_time < Fibers.NETTLE_TICK:
		return
	nettle_time = 0.0
	if in_nettles():
		if hurt(Rules.points("points/ortie_marcher", Fibers.NETTLE_WALK), "ortie", _away_from_plant(nettle_here) * NETTLE_KNOCK) > 0 and notice_time <= 0.0:
			_notify("Les orties piquent !")

# 0.0.9.59 (demande de l'utilisateur) : debout dans un feu de camp allumé, il brûle (Survie) : FIRE_BURN points tout de suite,
# puis chaque FIRE_BURN_TICK s tant qu'on y reste, plus ou moins selon la difficulté, avec un petit recul comme les orties.
const FIRE_BURN := 3
const FIRE_BURN_TICK := 1.0
const FIRE_BURN_RADIUS := 0.55
# 0.0.9.61 (signalé par l'utilisateur) : la flamme d'une torche allumée posée brûle aussi, moins fort et seulement tout près
# (une torche éteinte ou tenue en main : rien).
const TORCH_BURN := 1
const TORCH_BURN_RADIUS := 0.35
const TORCH_BURN_HEIGHT := 1.2
var fire_burn_wait := 0.0

func _step_campfire(delta: float) -> void:
	fire_burn_wait = maxf(fire_burn_wait - delta, 0.0)
	if fire_burn_wait > 0.0 or not is_instance_valid(ground) or not is_instance_valid(player) or player.flying or player.swimming:
		return
	var feet: Vector3 = player.global_position
	for spot: Vector3 in ground.campfires:
		var away := Vector3(feet.x - spot.x, 0.0, feet.z - spot.z)
		if away.length() > FIRE_BURN_RADIUS or feet.y < spot.y - 0.4 or feet.y > spot.y + 0.9:
			continue
		_burn_player(Rules.points("points/feu_camp", FIRE_BURN), away, spot + Vector3.UP * 0.3, "Le feu brûle !")
		return
	for tip: Vector3 in ground.torch_flames:
		var away := Vector3(feet.x - tip.x, 0.0, feet.z - tip.z)
		if away.length() <= TORCH_BURN_RADIUS and tip.y > feet.y - 0.3 and tip.y < feet.y + TORCH_BURN_HEIGHT:
			_burn_player(Rules.points("points/torche", TORCH_BURN), away, tip, "La torche brûle !")
			return

func _burn_player(points: int, away: Vector3, flame: Vector3, message: String) -> void:
	fire_burn_wait = FIRE_BURN_TICK
	if away.length() < 0.05:
		away = player.global_transform.basis.z
	if hurt(points, "feu", away.normalized() * NETTLE_KNOCK) > 0:
		play_sound("feu_nourrir", flame, -4.0)
		if notice_time <= 0.0:
			_notify(message)

# 0.0.8.11 (rapport Web) : plantes de la graine d'une colonne, gardées (avant : refaites pour 9 colonnes toutes les 0,5 s
# dans les orties, et à chaque image en visant une plante). En lecture seule ; au plus PLANT_CACHE_MAX colonnes gardées.
const PLANT_CACHE_MAX := 64

func plants_near(column: Vector2i) -> Array:
	if not _plant_cache.has(column):
		if _plant_cache.size() >= PLANT_CACHE_MAX:
			_plant_cache.clear()
		_plant_cache[column] = column_plants(column)
	return _plant_cache[column]

# 0.0.8.89 (#291) : l'ortie où l'on marche (pour le recul) ; à plat, du pied de la plante vers le joueur (devant soi si on est
# juste dessus).
var nettle_here := {}
func _away_from_plant(plant: Dictionary) -> Vector3:
	if plant.is_empty() or not is_instance_valid(player):
		return Vector3.ZERO
	var away := Vector3(player.global_position.x - float(plant.x), 0.0, player.global_position.z - float(plant.z))
	if away.length() < 0.05:
		away = player.global_transform.basis.z
	return Vector3(away.x, 0.0, away.z).normalized()

func in_nettles() -> bool:
	if not is_instance_valid(player) or player.flying or player.swimming:
		return false
	var feet: Vector3 = player.global_position
	var here := _player_column()
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for plant: Dictionary in plants_near(here + Vector2i(dx, dz)):
				if int(plant.plante) != Plants.NETTLE or cut_plants.has(Fibers.plant_id(plant)):
					continue
				var size: float = Plants.SIZES[Plants.NETTLE] * float(plant.taille)
				if Vector2(feet.x - float(plant.x), feet.z - float(plant.z)).length() > size * 0.35:
					continue
				if feet.y < terrain.height_at(float(plant.x), float(plant.z)) + size * 0.8:
					nettle_here = plant
					return true
	return false
func _update_health(delta: float) -> void:
	var on := survival()
	if on:
		health.step(delta)
		if not death_open:
			_step_nettles(delta)
			_step_campfire(delta)
	if is_instance_valid(health_bar):
		health_bar.visible = on
		health_bar.value = health.value
	if hurt_time <= 0.0 and not is_instance_valid(hurt_veil):
		return
	hurt_time = maxf(0.0, hurt_time - delta) if on else 0.0
	var k := clampf(hurt_time / HURT_SECONDS, 0.0, 1.0) * hurt_power
	if is_instance_valid(hurt_veil):
		hurt_veil.visible = k > 0.0
		(hurt_veil.material as ShaderMaterial).set_shader_parameter("strength", k)
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if is_instance_valid(camera):
		camera.h_offset = randf_range(-1.0, 1.0) * SHAKE * 2.0 * k * k
		camera.v_offset = randf_range(-1.0, 1.0) * SHAKE * 2.0 * k * k

# Manger (#204) : seulement en Survie, un fruit en main, pinceau « Poser ».
func can_eat() -> bool:
	return hold_use() == "manger"

# 0.0.8.2 : ce que fait le clic droit maintenu avec l'objet en main (Survie, pinceau « Poser ») : « manger » un fruit,
# « orbe » : utiliser l'orbe de retour (#231) ; « » : rien (le clic droit pose comme avant).
func hold_use() -> String:
	# 0.0.8.44 : un feu de camp visé (allumer, allumer une torche, nourrir) ; Survie et Créatif.
	var fire := fire_use()
	if not fire.is_empty():
		return fire
	# 0.0.8.84 : l'épieu en main (mode Poser) : clic droit maintenu puis relâché : il est lancé (Survie et Créatif).
	if throw_ready():
		return "lancer"
	if not survival():
		return ""
	var held := inventory.held()
	# 0.0.8.3 (demandes de l'utilisateur) : un fruit se mange dans tous les modes du clic droit ; le mode « Manger » sert
	# à ne rien poser par erreur. 0.0.8.7 (#243) : hors du mode « Manger », viser une surface (à portée) pose l'objet, à
	# répétition en maintenant ; viser le vide (le ciel, rien à portée) mange. L'orbe : en mode Poser.
	if Health.edible(held):
		if player.brush == EAT_BRUSH or not aiming_surface():
			return "manger"
		return ""
	if player.brush != 0:
		return ""
	if ReturnOrb.is_orb(held):
		return "orbe"
	return ""

# 0.0.8.7 (#243) : vise-t-on une surface où poser, à portée de pose ?
func aiming_surface() -> bool:
	if not is_instance_valid(player):
		return false
	var hit: Dictionary = player.get_target()
	if hit.is_empty() or not is_instance_valid(hit.get("collider")):
		return false
	return player.camera.global_position.distance_to(hit.position) <= player.place_reach + 0.01

# Clic droit appuyé : rend vrai s'il commence à manger ou à utiliser l'orbe (la pose attend le relâchement).
# Clic droit « Manger » : toujours vrai (il ne pose jamais rien).
func eat_press() -> bool:
	# 0.0.8.45 (signalé par l'utilisateur : du bois posé sur le feu ne le nourrissait pas, il fallait maintenir le clic) :
	# un clic droit sur le feu avec du bois ou du charbon le nourrit tout de suite ; sur un sac posé au sol (lui-même) :
	# il s'ouvre, comme O + V.
	if fire_use() == "nourrir":
		do_fire_use("nourrir")
		eat_time = -1.0
		return true
	if is_instance_valid(player) and aimed_ground_bag():
		open_aimed_bag(player.get_target())
		eat_time = -1.0
		return true
	# 0.0.9.3 (#324) : Créatif, un portrait d'animal choisi : il est posé là où l'on vise ; un animal visé avec ce qu'il
	# aime en main : on le lui tend (Survie et Créatif).
	if is_instance_valid(player) and (not animal_brush.is_empty() or (not unique_offer.is_empty() and Time.get_ticks_msec() < int(unique_offer.until))):
		place_animal_brush(player.get_target())
		eat_time = -1.0
		return true
	if feed_aimed_animal():
		eat_time = -1.0
		return true
	eat_chain = false
	_press_use = hold_use()
	if _press_use == "cuire_eteint":
		_notify("Allumez d'abord le feu pour cuire.")
		play_ui("refus")
		eat_time = -1.0
		return true
	if _press_use.is_empty():
		if is_instance_valid(player) and player.brush == EAT_BRUSH:
			_notify("Rien à manger en main." if survival() else "On mange seulement en Survie.")
			return true
		return false
	eat_time = 0.0
	return true

# Clic droit relâché : un clic court pose l'objet (comme avant 0.0.8), sauf avec le clic droit « Manger » ou après avoir
# déjà mangé en restant appuyé.
func eat_release(hit: Dictionary) -> void:
	if eat_time < 0.0:
		return
	var quick: bool = eat_time < EAT_TAP and not eat_chain and player.brush != EAT_BRUSH
	var charged := eat_time
	eat_time = -1.0
	eat_chain = false
	# 0.0.8.84 : l'épieu chargé (clic droit maintenu) part au relâchement ; un clic court le pose, comme avant.
	# 0.0.9.34 (#380) : la balle de fibres part toujours : un clic court, tout près ; maintenu, plus loin (jamais posée : J).
	if _press_use == "lancer" and throw_ready():
		if holds_ball():
			throw_ball(throw_power(charged))
			return
		if not quick:
			throw_spear(throw_power(charged))
			return
	if quick:
		# Clic court : l'action du mode (Poser : l'objet est posé ; Aplanir, Lisser : le geste).
		if player.brush == 0:
			put_down_held(hit)
		else:
			place_target(hit, player.selected_type)

# Actions du feu au clic droit maintenu (leur durée : fire_seconds) ; jamais « manger ».
const FIRE_HOLD_USES := ["allumer", "allumer_torche", "nourrir", "durcir", "cuire"]
func step_eat(delta: float, holding: bool) -> bool:
	# 0.0.8.17 (#224) : la main revient quand on ne mange plus.
	if eat_time < 0.0 or not holding:
		if is_instance_valid(player) and is_instance_valid(player.hand_view):
			player.hand_view.eat(0.0)
	if eat_time < 0.0:
		return false
	var use := hold_use()
	if not holding or use.is_empty():
		eat_time = -1.0
		return false
	eat_time += delta
	if eat_time < EAT_TAP and not eat_chain:
		return false
	# 0.0.8.84 : l'élan : le bras recule l'épieu (plus on tient, plus il ira loin) ; il part au relâchement (eat_release).
	if use == "lancer":
		if _press_use != "lancer":
			return false
		var power := throw_power(eat_time)
		show_ring(power)
		player.swing("lancer_epieu", power * THROW_FULL, THROW_FULL + 0.2, 1.0)
		return false
	if use == "manger" and health.full():
		_notify("Vie pleine : pas besoin de manger.")
		return false
	# 0.0.8.3 : chaque fruit sa durée (noisette plus rapide).
	# 0.0.9.13 (#350, signalé par l'utilisateur : la viande crue était mangée au lieu de cuire) : « cuire » aussi.
	if use in FIRE_HOLD_USES:
		var needed := fire_seconds(use)
		show_ring(eat_time / needed if needed > 0.0 else 1.0)
		if eat_time < needed:
			return false
		eat_time = -1.0
		return do_fire_use(use)
	var seconds := ReturnOrb.use_seconds() if use == "orbe" else Health.eat_seconds(inventory.held())
	show_ring(eat_time / seconds)
	# 0.0.8.17 (#224) : le fruit monte vers la bouche.
	if use == "manger" and is_instance_valid(player.hand_view):
		player.hand_view.eat(eat_time / seconds)
	if eat_time < seconds:
		return false
	if use == "orbe":
		use_orb()
		eat_time = -1.0
		return true
	# 0.0.8.65 : une noisette avec sa coque fait mal : on ne croque pas la suivante sans relâcher.
	if eat_held() < 0:
		eat_time = -1.0
		return true
	# 0.0.8.3 (demande de l'utilisateur) : en restant appuyé, on mange le suivant (relâcher pour s'arrêter).
	eat_time = 0.0
	eat_chain = true
	return true

# 0.0.8.2 (#231) : l'orbe en main ramène au point de départ, puis disparaît.
func use_orb() -> bool:
	if not ReturnOrb.is_orb(inventory.held()):
		return false
	inventory.pop_held()
	_go_to_start()
	inventory_unsaved = true
	_notify("Orbe de retour : vous voici au point de départ.")
	return true

# 0.0.8.2 (#231, demande de l'utilisateur) : en Survie, une fois par monde : une orbe de retour dans une poche (au sol à
# ses pieds si les poches sont pleines) et une deuxième posée au sol près du point de départ, en réserve. Aussi pour les
# mondes de Survie d'avant 0.0.8.2, à leur première ouverture ; un monde ouvert en Créatif n'en reçoit jamais (pas au
# changement de mode). Retenu dans joueur.json (« orbes_depart »).
# 0.1.4.1 (#530, choix de l'utilisateur) : completing : un monde mis à jour reçoit son inventaire à cet instant : seulement ce qui manque pour en avoir START_ORBS
# avec celles qu'il ramène (avant : toujours deux de plus). La marque de l'ancien monde ne dit rien : ouvert en Créatif, il la porte sans avoir reçu d'orbe.
const START_ORBS := 2
var start_orbs_given := false

func give_start_orbs(completing := false) -> int:
	if start_orbs_given:
		return 0
	start_orbs_given = true
	if not survival() or not is_instance_valid(ground):
		return 0
	var missing := START_ORBS - (_orbs_here() if completing else 0)
	if missing <= 0:
		return 0
	var orb := {"objet": ReturnOrb.ID}
	# Une seule manque : la première est celle qu'on ramène, la neuve attend en réserve.
	if missing > 1:
		var placed := false
		for index in Inventory.POCKETS:
			if inventory.item("bar", index).is_empty() and inventory.usable("bar", index):
				inventory.put("bar", index, Inventory.single(orb))
				placed = not inventory.item("bar", index).is_empty()
				if placed:
					break
		if not placed:
			ground.drop(orb, player.global_position + Vector3.UP, player.global_position, _rest_height, 0.2)
	var reserve := spawn_position() + ReturnOrb.RESERVE_OFFSET
	ground.drop(orb, reserve + Vector3.UP * 0.5, reserve, _rest_height, 0.0)
	inventory_unsaved = true
	objects_dirty = true
	return missing

# Les orbes de retour qu'on a ici : mains, poches, sacs (portés, ou enlevés pleins) et par terre.
func _orbs_here() -> int:
	var total: int = ground.entries.filter(func(entry: Dictionary) -> bool: return ReturnOrb.is_orb(entry.item)).size()
	var cells: Array = Inventory.stored_bags.values().reduce(func(all: Array, slots: Array) -> Array: return all + slots, [])
	for area: String in ["bar", "sac"]:
		cells.append_array(range(inventory.size_of(area)).map(func(index: int) -> Dictionary: return inventory.item(area, index)))
	for value: Dictionary in cells:
		if ReturnOrb.is_orb(value):
			total += Inventory.count(value)
	return total

# Mange le fruit en main ; rend les points regagnés.
func eat_held() -> int:
	if not Health.edible(inventory.held()):
		return 0
	var eaten := inventory.pop_held()
	var points := Health.food_points(eaten)
	var old: bool = eaten.get("objet") in ["pomme", "pomme_epluchee"] and int(eaten.get("couleur", 1)) == Health.BROWN
	var what: String = ("Vieille pomme" + (" épluchée" if eaten.get("objet") == "pomme_epluchee" else "")) if old else str(Inventory.ITEMS.get(eaten.get("objet", ""), {}).get("nom", "Fruit"))
	# 0.0.8.65 : une noisette avec sa coque fait perdre de la vie (à décortiquer avec un caillou : O + F, Écorcer / Éplucher).
	if points < 0:
		# 0.0.9.60 : aucun dégât en Céleste ; 0.1.2.4 : ni invincible.
		var lost := health.damage(-points) if difficulty != "celeste" and not invincible() else 0
		_notify("%s croquée avec sa coque%s. Décortiquez-la avec un caillou (F)." % [what, " : -%d de vie" % lost if lost > 0 else ""])
		inventory_unsaved = true
		notebook_mark("manger")
		return -lost
	var gained := health.heal(points)
	# 0.0.9.6 : « Filet de piranha mangé » (masculin), « Viande de rat démon mangée ».
	_notify("%s %s : +%d de vie." % [what, "mangé" if str(eaten.get("objet", "")).begins_with("filet") else "mangée", gained])
	inventory_unsaved = true
	notebook_mark("manger")
	return gained
# Morts du joueur : sa cause (dernier mal reçu), écrite sous « À bout de forces… ».
var last_hurt_cause := ""
const BALL_FULL := 6.0


# 0.0.8.65 (demande de l'utilisateur) : sons des grottes, faits ici (aucun fichier externe) : plus on est enfermé (moins
# de ciel visible), plus les sons ont d'écho (réverbération sur le bus principal, retirée en quittant la partie) ; dans
# une grotte, des gouttes d'eau tombent de temps en temps autour du joueur.
const CAVE_ECHO_WET := 0.32
const CAVE_DRIP_BELOW := 0.35
const CAVE_DRIP_WAIT := Vector2(1.8, 6.0)
const CAVE_BED_GAIN := 0.22
static var _drip_stream: AudioStreamWAV
var _cave_reverb: AudioEffectReverb
const CAVE_ECHO_BUSES := ["Effets", "Ambiance"]
var _drip_wait := 3.0

func _update_cave_sound(delta: float) -> void:
	if not is_instance_valid(player):
		return
	var enclosed := clampf(1.0 - sky_open, 0.0, 1.0)
	if _cave_reverb == null:
		_cave_reverb = AudioEffectReverb.new()
		_cave_reverb.room_size = 0.75
		_cave_reverb.damping = 0.35
		_cave_reverb.predelay_msec = 60.0
		_cave_reverb.dry = 1.0
		# 0.0.8.79 (demande de l'utilisateur) : l'écho seulement sur les sons du jeu (bus Effets et Ambiance), plus sur le
		# bus principal : les menus (pause…), les voix des personnages et la musique ne résonnent plus.
		GameSounds.setup_buses()
		for bus_name: String in CAVE_ECHO_BUSES:
			AudioServer.add_bus_effect(AudioServer.get_bus_index(bus_name), _cave_reverb)
	_cave_reverb.wet = CAVE_ECHO_WET * enclosed
	_cave_reverb.room_size = lerpf(0.45, 0.85, enclosed)
	# 0.0.8.77 (demande de l'utilisateur) : un souffle sourd de grotte, tout autour, qui monte plus on est enfermé ; très
	# bas, sous la musique « grotte » (on l'entend surtout quand elle se tait).
	if is_instance_valid(sounds):
		sounds.set_bed("grotte", CAVE_BED_GAIN * smoothstep(1.0 - CAVE_DRIP_BELOW, 1.0, enclosed))
	if sky_open >= CAVE_DRIP_BELOW:
		return
	_drip_wait -= delta
	if _drip_wait > 0.0:
		return
	_drip_wait = randf_range(CAVE_DRIP_WAIT.x, CAVE_DRIP_WAIT.y)
	_drip_sound(player.global_position + Vector3(randf_range(-5.0, 5.0), randf_range(0.5, 3.0), randf_range(-5.0, 5.0)))

func _drip_sound(at: Vector3) -> void:
	# 0.0.8.77 : de vraies gouttes enregistrées (game_sounds.gd « goutte »), sur le bus Ambiance.
	if is_instance_valid(sounds):
		sounds.play("goutte", at, randf_range(-14.0, -7.0), 0.0, "Ambiance")
		return
	if _drip_stream == null:
		var rate := 22050
		var data := PackedByteArray()
		var length := int(rate * 0.22)
		data.resize(length * 2)
		var phase := 0.0
		for index in range(length):
			var t := float(index) / rate
			# Une note qui monte vite (la goutte qui touche l'eau), puis s'éteint.
			var pitch := 900.0 + 1400.0 * (1.0 - exp(-t * 60.0))
			phase += TAU * pitch / rate
			var sample := sin(phase) * exp(-t * 26.0) * minf(1.0, t * 800.0)
			data.encode_s16(index * 2, int(clampf(sample, -1.0, 1.0) * 22000.0))
		_drip_stream = AudioStreamWAV.new()
		_drip_stream.format = AudioStreamWAV.FORMAT_16_BITS
		_drip_stream.mix_rate = rate
		_drip_stream.data = data
	var drip := AudioStreamPlayer3D.new()
	drip.stream = _drip_stream
	drip.pitch_scale = randf_range(0.8, 1.25)
	drip.volume_db = randf_range(-16.0, -9.0)
	drip.bus = "Ambiance"
	add_child(drip)
	drip.global_position = at
	drip.finished.connect(drip.queue_free)
	drip.play()
var _burn_wait := 0.0
const BURN_EVERY := 1.0

# Le feu de camp visé (numéro de l'objet au sol) ; -1 si aucun.
func aimed_fire() -> int:
	if not is_instance_valid(player) or not is_instance_valid(ground):
		return -1
	var hit: Dictionary = player.get_target()
	if hit.is_empty() or not is_instance_valid(hit.get("collider")) or not hit.collider.is_in_group("ground_items"):
		return -1
	if player.camera.global_position.distance_to(hit.position) > player.place_reach + 0.5:
		return -1
	var index: int = ground.index_of(hit.collider)
	return index if index >= 0 and Fire.is_fire(ground.entries[index].item) else -1

func fire_use() -> String:
	var index := aimed_fire()
	if index < 0:
		return ""
	return fire_use_for(ground.entries[index].item)

# 0.0.9.6 : ce que fait la main sur ce feu (tests : sans viser).
func fire_use_for(fire: Dictionary) -> String:
	var held := inventory.held()
	var id: String = held.get("objet", "")
	if id == "archet":
		return "allumer" if not Fire.is_lit(fire) else ""
	if Fire.is_torch(held):
		var unit: Dictionary = Inventory.units(held)[-1] if not Inventory.units(held).is_empty() else held
		return "allumer_torche" if Fire.is_lit(fire) and not Fire.is_lit(unit) else ""
	if Fire.FUEL.has(id):
		return "nourrir"
	# 0.0.8.83 (demande de l'utilisateur) : un épieu pas encore durci, au-dessus d'un feu allumé.
	if id == "epieu" and Fire.is_lit(fire) and int((Inventory.units(held)[-1] if not Inventory.units(held).is_empty() else held).get("durci", 0)) != 1:
		return "durcir"
	# 0.0.9.6 (#326) : une viande crue au-dessus d'un feu allumé : elle cuit (un morceau à la fois).
	if not Meat.cooked_of(id).is_empty() and Fire.is_lit(fire):
		return "cuire"
	# 0.0.9.13 (#350) : feu éteint : on ne mange pas la viande, on dit d'allumer le feu.
	if not Meat.cooked_of(id).is_empty():
		return "cuire_eteint"
	return ""

func fire_seconds(use: String) -> float:
	# 0.0.8.79 (demande de l'utilisateur) : en Créatif, un feu (ou une torche au feu) s'allume tout de suite.
	if game_mode == Inventory.CREATIVE and use in ["allumer", "allumer_torche"]:
		return 0.0
	# 0.1.2.5 (#274) : réglable par monde.
	var rule: Array = Fire.FIRE_RULES.get(use, Fire.FIRE_RULES.nourrir)
	return Rules.time(rule[0], rule[3])

# Fait l'action du feu (au bout du clic maintenu).
func do_fire_use(use: String) -> bool:
	return do_fire_use_at(use, aimed_fire())

# 0.0.9.6 : l'action du feu sur ce feu-là (tests : sans viser).
func do_fire_use_at(use: String, index: int) -> bool:
	if index < 0:
		return false
	var fire: Dictionary = ground.entries[index].item.duplicate(true)
	match use:
		"allumer":
			if float(fire.get("brule", 0.0)) <= 0.0:
				_notify("Le feu n'a plus rien à brûler : ajoutez du bois ou du charbon (clic droit maintenu).")
				return false
			fire.allume = 1
			# 0.0.9.13 (#344) : il a servi (éteint plus tard : « Feu de camp éteint »).
			fire.servi = 1
			ground.set_item(index, fire)
			play_sound("feu_allume", ground.entries[index].position + Vector3.UP * 0.3)
			notebook_mark("feu")
			_notify("Le feu prend ! Il brûle encore %s." % Inventory.burn_text(float(fire.brule)))
			# 0.0.9.13 (#344) : l'archet s'use à chaque feu allumé (Survie), sa barre d'usure le montre.
			var bow := inventory.held()
			if survival() and bow.get("objet", "") == "archet" and bow.has("pile"):
				if inventory.wear_helper("bar", inventory.selected(), bow.pile.size() - 1, 1).is_empty():
					_notify("Le feu prend ! L'archet à feu s'est usé jusqu'au bout : il casse.")
		"allumer_torche":
			var held := inventory.held()
			var torch: Dictionary = Inventory.flat(held.objet, held.pile[-1]) if held.has("pile") else held.duplicate(true)
			torch.allume = 1
			# 0.0.9.13 (#344) : une torche éteinte qui avait déjà brûlé repart avec ce qu'il lui restait.
			var rest := float(torch.get("brule", 0.0)) if int(torch.get("servi", 0)) == 1 else 0.0
			torch.servi = 1
			torch.brule = rest if rest > 0.0 else Fire.torch_minutes(torch.objet)
			inventory.pop_held()
			# 0.1.4 (#515) : plus de place (d'autres torches dans cette main, le reste plein) : au sol, jamais perdue.
			if int(inventory.add_to_selected(Inventory.single(torch)).added) < 1:
				drop_items(Inventory.single(torch))
			play_sound("feu_allume", ground.entries[index].position + Vector3.UP * 0.6, -6.0)
			notebook_mark("torche")
			_notify("%s allumée : %s de lumière." % [Inventory.ITEMS[torch.objet].nom, Inventory.burn_text(float(torch.brule))])
		"durcir":
			var spear := inventory.held()
			if spear.get("objet", "") != "epieu":
				return false
			var hard: Dictionary = Inventory.flat(spear.objet, spear.pile[-1]) if spear.has("pile") else spear.duplicate(true)
			hard.durci = 1
			# Déjà usé : il garde la même part de ses usages (deux fois plus d'usages en tout).
			if hard.has("usure"):
				hard.usure = int(hard.usure) * Inventory.EPIEU_HARD
			inventory.pop_held()
			if int(inventory.add_to_selected(Inventory.single(hard)).added) < 1:
				drop_items(Inventory.single(hard))
			play_sound("feu_nourrir", ground.entries[index].position + Vector3.UP * 0.5, -4.0)
			notebook_mark("durcir")
			_notify("Pointe durcie au feu : l'épieu durera deux fois plus.")
		# 0.0.9.6 (#326) : un morceau de viande cuit (le reste de la main attend son tour) ; cuit, il va à côté (case libre,
		# sinon au sol devant le joueur).
		"cuire":
			var raw := inventory.held()
			var cooked := Meat.cooked_of(str(raw.get("objet", "")))
			if cooked.is_empty():
				return false
			inventory.pop_held()
			var piece := {"objet": cooked}
			if int(inventory.add_to_selected(Inventory.single(piece)).get("added", 0)) <= 0:
				drop_items(Inventory.single(piece))
			play_sound("griller", ground.entries[index].position + Vector3.UP * 0.5, -4.0)
			notebook_mark("cuire")
			_notify("%s : %d de vie en la mangeant (crue : %d)." % [Inventory.ITEMS[cooked].nom, Health.FOOD.get(cooked, 0), Health.FOOD.get(str(raw.get("objet", "")), 0)])
		"nourrir":
			var food := inventory.held()
			var added: float = Inventory.fuel_minutes(Inventory.units(food)[-1] if not Inventory.units(food).is_empty() else food)
			if added <= 0.0:
				return false
			var most := Fire.max_minutes()
			if float(fire.get("brule", 0.0)) >= most:
				_notify("Le feu a déjà de quoi brûler longtemps.")
				return false
			inventory.pop_held()
			fire.brule = minf(float(fire.get("brule", 0.0)) + added, most)
			ground.set_item(index, fire)
			play_sound("feu_nourrir", ground.entries[index].position + Vector3.UP * 0.3)
			_notify("Feu nourri (+%s) : il brûlera encore %s." % [Inventory.burn_text(added), Inventory.burn_text(float(fire.brule))])
	inventory_unsaved = true
	objects_dirty = true
	return true

# --- 0.0.8.84 (demande de l'utilisateur) : lancer l'épieu ---
# Clic droit maintenu (l'épieu en main, mode Poser) : l'élan, plus fort en tenant plus longtemps (THROW_FULL) ; relâché,
# l'épieu part (thrown_spear.gd), tombe avec la gravité et se plante dans la terre, le sable, l'herbe ou un tronc debout ;
# sur la pierre, un rocher ou s'il arrive trop à plat, il tombe. On le reprend avec R. Chaque lancer l'use d'un usage
# (Survie) ; usé, sa pointe casse : il reste une branche. Enregistré (objets.json : plantee 1 au sol, 2 dans un tronc).
const ThrownSpear = preload("res://scripts/items/thrown_spear.gd")
const THROW_FULL := 1.0
const THROW_SPEED_MIN := 8.0
const THROW_SPEED_MAX := 22.0
# En dessous de cette vitesse, ou trop à plat (cosinus entre sa course et la surface), il ne se plante pas.
const STICK_SPEED := 6.0
const STICK_ANGLE := 0.3
var _press_use := ""
var _stuck_wait := 0.0
var flying_spears: Array = []

func throw_ready() -> bool:
	return is_instance_valid(player) and player.brush == 0 and inventory.held().get("objet", "") in ["epieu", BALL_ITEM]

# Force du lancer (0 à 1) selon le temps du clic droit maintenu.
func throw_power(held_time: float) -> float:
	return clampf((held_time - EAT_TAP) / (BALL_FULL if holds_ball() else THROW_FULL), 0.0, 1.0)

func throw_spear(power: float) -> bool:
	if not is_instance_valid(player):
		return false
	var spear := inventory.pop_held()
	if spear.get("objet", "") != "epieu":
		return false
	if survival():
		# 0.1.2.5 (#274) : réglable par monde ; 0 : il ne s'use pas.
		var worn := Inventory.worn_uses("epieu", 1)
		if worn > 0:
			spear.usure = Inventory.helper_left(spear) - worn
	inventory_unsaved = true
	var basis: Basis = player.camera.global_basis
	var forward := -basis.z
	var start: Vector3 = player.camera.global_position + forward * 0.45 + basis.x * 0.12 - basis.y * 0.04
	var speed := lerpf(THROW_SPEED_MIN, THROW_SPEED_MAX, power)
	var flight: Node3D = ThrownSpear.new()
	flight.name = "EpieuLance"
	add_child(flight)
	flight.walls = terrain.walls
	flight.launch(spear, inside_walls(start), forward * speed + player.velocity * 0.5, [player.get_rid()])
	# 0.0.9.5 : il peut toucher un animal en chemin.
	flight.animal_check = spear_hits_animal
	flight.landed.connect(spear_landed)
	flying_spears.append(flight)
	if is_instance_valid(player.hand_view):
		player.hand_view.clock.let_go()
		player.hand_view.strike("lancer_epieu", 0.0)
	play_sound("lancer", start, -4.0 + 4.0 * power)
	notebook_mark("lancer")
	return true

# L'épieu arrive (hit : ce qu'il touche ; vide : perdu dans le vide, posé là où il est). dir : sa course (unitaire).
func spear_landed(flight: Node3D, value: Dictionary, hit: Dictionary, dir: Vector3, speed: float) -> void:
	flying_spears.erase(flight)
	if not is_instance_valid(ground):
		return
	var spear := value.duplicate(true)
	var worn := survival() and Inventory.helper_left(spear) <= 0
	if worn:
		# La pointe casse : il reste une branche (un peu plus courte).
		spear = {"objet": "branche", "essence": int(spear.get("essence", 1)), "epaisseur": float(spear.get("epaisseur", 3.0)), "fin": float(spear.get("fin", 2.4)), "longueur": float(spear.get("longueur", 1.6)) * 0.9, "poids": float(spear.get("poids", 600.0)) * 0.9, "age": int(spear.get("age", 3)), "souplesse": int(spear.get("souplesse", 3))}
	var point: Vector3 = hit.get("position", flight.global_position)
	var collider: Object = hit.get("collider")
	var stuck := 0
	if not worn and is_instance_valid(collider) and speed >= STICK_SPEED and dir.dot(-Vector3(hit.get("normal", Vector3.UP))) >= STICK_ANGLE:
		if collider.is_in_group("trees") and not _tree_is_lying(collider):
			stuck = 2
		elif collider.is_in_group("ground") or collider.is_in_group("blocks"):
			var kind := ground_kind_under(point + Vector3.UP * 0.25)
			if not kind in SmoothTerrain.ROCKS and kind != SmoothTerrain.MOTHER_ROCK:
				stuck = 1
	var length := float(spear.get("longueur", 1.6))
	if stuck > 0:
		var tip := point + dir * GroundItems.PLANT_DEPTH
		spear.plantee = stuck
		spear.penche = acos(clampf(dir.y, -1.0, 1.0))
		spear.rotation = atan2(dir.x, dir.z)
		ground.add_at(spear, tip - dir * length * 0.5)
		play_sound("epieu_plante", point, -2.0)
	else:
		# Il tombe, couché dans le sens de sa course.
		spear.rotation = atan2(dir.x, dir.z)
		var stone: bool = is_instance_valid(collider) and (collider.is_in_group("rocks") or collider.is_in_group("pebbles") or ((collider.is_in_group("ground") or collider.is_in_group("blocks")) and (ground_kind_under(point + Vector3.UP * 0.25) in SmoothTerrain.ROCKS or ground_kind_under(point + Vector3.UP * 0.25) == SmoothTerrain.MOTHER_ROCK)))
		ground.drop(spear, point + Vector3.UP * 0.1, point - Vector3(dir.x, 0.0, dir.z).normalized() * length * 0.3, _rest_height, 0.05)
		play_sound("epieu_pierre" if stone else "poser_terre", point, -2.0 if stone else -6.0)
	if worn:
		_notify("L'épieu s'est usé : sa pointe a cassé, il reste une branche.")
	objects_dirty = true

# Un épieu planté dans un tronc tombe si l'arbre n'est plus là (coupé, tombé) ; vérifié chaque seconde.
func _step_stuck_spears(delta: float) -> void:
	_stuck_wait -= delta
	if _stuck_wait > 0.0 or not is_instance_valid(ground):
		return
	_stuck_wait = 1.0
	var space := get_world_3d().direct_space_state
	for index in range(ground.entries.size() - 1, -1, -1):
		var entry: Dictionary = ground.entries[index]
		if int(entry.item.get("plantee", 0)) != 2:
			continue
		var penche := float(entry.item.get("penche", PI * 0.5))
		var turn := float(entry.item.get("rotation", 0.0))
		var dir := Vector3(sin(penche) * sin(turn), cos(penche), sin(penche) * cos(turn))
		var tip: Vector3 = entry.position + dir * float(entry.item.get("longueur", 1.6)) * 0.5
		var query := PhysicsRayQueryParameters3D.create(tip - dir * 0.3, tip + dir * 0.05)
		query.exclude = [ground.bodies[index].get_rid()] if index < ground.bodies.size() and is_instance_valid(ground.bodies[index]) else []
		var hit := space.intersect_ray(query)
		if not hit.is_empty() and is_instance_valid(hit.get("collider")) and hit.collider.is_in_group("trees") and not _tree_is_lying(hit.collider):
			continue
		ground.remove(index, false)
		var spear: Dictionary = entry.item.duplicate(true)
		spear.erase("plantee")
		spear.erase("penche")
		ground.drop(spear, entry.position, entry.position, _rest_height, 0.1)
		objects_dirty = true

# 0.0.8.83 (demande de l'utilisateur) : un coup d'épieu ou de gourdin dans le vide : le souffle de l'arme au moment du
# coup (player.gd _break_once). Pas encore de dégâts : les entités viendront plus tard.
func weapon_swing(clip: String, delay: float) -> void:
	if not is_instance_valid(player):
		return
	var at: Vector3 = player.camera.global_position - player.camera.global_basis.z * 0.8
	play_sound("souffle_arme", at, -2.0 if clip == "coup_gourdin" else -5.0, delay)

# Chaque seconde : les torches et les feux allumés brûlent (dans l'inventaire et au sol) ; une torche finie devient un
# bâton brûlé, un feu sans rien à brûler s'éteint. La lumière de la torche tenue en main.
func _update_fire(delta: float) -> void:
	_burn_wait -= delta
	if _burn_wait <= 0.0:
		_burn_wait = BURN_EVERY
		# 0.0.8.45 (demande de l'utilisateur) : torches et feux comptent en temps réel (d'origine, une torche : 10 minutes, forte : 5),
		# quelle que soit la durée de la journée (Paramètres → Monde).
		var minutes := BURN_EVERY * DayNight.MINUTES_PER_SECOND
		var changed := false
		for area in ["bar", "grid", "sac"]:
			for index in range(inventory.size_of(area)):
				var value := inventory.item(area, index)
				if value.is_empty() or not value.has("pile") or not Fire.is_torch(value):
					continue
				var unit: Dictionary = Inventory.flat(value.objet, value.pile[0])
				if not Fire.is_lit(unit):
					continue
				# 0.0.9.13 (#344) : une torche allumée rangée (poche, sac, grille) s'éteint : « Torche éteinte », elle garde
				# ce qu'il lui reste à brûler et se rallume au feu.
				if area != "bar" or (survival() and not index in Inventory.HANDS):
					unit.allume = 0
					unit.servi = 1
					inventory._store()[area][index] = Inventory.single(unit)
					changed = true
					_notify("%s rangée : elle s'éteint (elle se rallume à un feu)." % Inventory.ITEMS[unit.objet].nom)
					if is_instance_valid(player):
						play_sound("feu_eteint", player.global_position + Vector3.UP * 1.2, -8.0)
					continue
				var burnt := Fire.burn(unit, minutes)
				inventory._store()[area][index] = Inventory.single(burnt)
				changed = true
				# 0.0.8.70 : la torche portée vient de s'éteindre.
				if not Fire.is_lit(burnt) and is_instance_valid(player):
					play_sound("feu_eteint", player.global_position + Vector3.UP * 1.2, -4.0)
		if changed:
			inventory.changed.emit()
			inventory_unsaved = true
		if is_instance_valid(ground) and ground.burn_all(minutes):
			objects_dirty = true
		# 0.0.9.59 : les rats démons gardent leurs distances avec les feux, et contournent les torches posées.
		if is_instance_valid(ground) and animals != null:
			animals.fires = ground.campfires
			animals.torches = ground.placed_torches
		# 0.0.8.70 : un feu ou une torche posée vient de s'éteindre.
		if is_instance_valid(ground):
			for spot: Vector3 in ground.burnt_out:
				play_sound("feu_eteint", spot + Vector3.UP * 0.3)
			ground.burnt_out.clear()
		# 0.0.8.51 : les feux les plus proches font des ombres (le joueur bouge) ; pas en plein jour dehors.
		_apply_light_shadows()
	_update_hand_light()
	_update_ambience(delta)

func _update_hand_light() -> void:
	if not is_instance_valid(player):
		return
	# 0.0.8.65 (signalé par l'utilisateur) : une torche allumée éclaire dans l'une ou l'autre main, choisie ou non.
	var held := {}
	var lit := false
	for each in [inventory.held(), inventory.item("bar", Inventory.HANDS[0]), inventory.item("bar", Inventory.HANDS[1])]:
		if Fire.is_torch(each) and each.has("pile") and Fire.is_lit(Inventory.flat(each.objet, each.pile[-1])):
			held = each
			lit = true
			break
	if not lit:
		if is_instance_valid(hand_light):
			hand_light.visible = false
		return
	if not is_instance_valid(hand_light):
		hand_light = Fire.make_light(held)
		hand_light.distance_fade_enabled = false
		player.camera.add_child(hand_light)
		# Au-dessus et devant la main : la lumière éclaire le chemin sans éblouir les mains.
		hand_light.position = HAND_LIGHT_SPOT
	Fire.set_shadow(hand_light, hand_light_shadow, true)
	if hand_light_shadow:
		hand_light.position = _hand_light_spot()
	var spec := Fire.light_spec(held)
	hand_light.omni_range = spec.x
	# Une flamme vacille un peu.
	hand_light.light_energy = spec.y * (0.92 + 0.08 * sin(Time.get_ticks_msec() * 0.013))
	hand_light.visible = true

# Place de la lumière de la torche (repère de la caméra) : HAND_LIGHT_SPOT, ou juste devant ce qui est plus près.
func _hand_light_spot() -> Vector3:
	var eye: Vector3 = player.camera.global_position
	var wanted: Vector3 = player.camera.global_transform * HAND_LIGHT_SPOT
	var query := PhysicsRayQueryParameters3D.create(eye, wanted)
	query.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return HAND_LIGHT_SPOT
	var share := clampf((eye.distance_to(hit.position) - 0.2) / maxf(eye.distance_to(wanted), 0.01), 0.1, 1.0)
	return HAND_LIGHT_SPOT * share
