extends "res://scripts/world/world_items.gd"
# Le monde, partie 6 sur 8 (la première, world_base.gd, les présente) :
# animaux : œufs du Créatif, frapper, nourrir, caresser, cadeaux, Nekoshi, boussoles, balle de fibres.

# 0.0.9.21 (#327) : familles d'animaux tirées pendant l'écran de chargement (app.gd), avec cette graine ; sinon tirées ici.
var prepared_families: Dictionary = {}

# 0.0.9.19 (#354, demande de l'utilisateur) : O + A : la fiche de l'animal visé (jusqu'à 25 m, pas à travers le sol ni les
# arbres) ; encore O + A : fermée. Elle se ferme seule quand l'animal part (animal_card.gd).
const ANIMAL_CARD_REACH := 25.0

func aimed_animal_far() -> Dictionary:
	if animals == null or not is_instance_valid(player) or player.camera == null:
		return {}
	var from: Vector3 = player.camera.global_position
	var direction: Vector3 = -player.camera.global_transform.basis.z
	var reach := ANIMAL_CARD_REACH
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * reach)
	query.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		reach = from.distance_to(hit.position) + 0.3
	return animals.animal_on_ray(from, direction, reach)

func toggle_animal_card() -> void:
	if is_instance_valid(animal_card):
		close_animal_card()
		return
	var found := aimed_animal_far()
	if found.is_empty():
		_notify("Visez un animal pour voir sa fiche (O + A).")
		return
	animal_card = AnimalCard.new()
	animal_card.setup(animals, found.animal, found.family, text_scale)
	hud_layer.add_child(animal_card)
	notebook_mark("fiche_animal")
	play_ui("inventaire_ouvrir")

func close_animal_card() -> void:
	if is_instance_valid(animal_card):
		animal_card.queue_free()
		play_ui("inventaire_fermer")
	animal_card = null

# 0.0.9.16 (#352) : un animal (objet) jeté ou qui ne tient plus : il est lâché là, vivant (jamais posé comme un objet).
# Vrai : c'était un animal. S'il ne peut pas vivre là (Brioche qui vit déjà ailleurs, un piranha hors de l'eau…) : il
# revient dans l'inventaire (rien ne se perd).
func release_animal(unit: Dictionary, near: Vector3) -> bool:
	var species := Inventory.animal_of(unit)
	if species.is_empty():
		return false
	if animals != null:
		var at := near
		if is_instance_valid(terrain):
			at.y = terrain.height_at(at.x, at.z)
		if animals.place_animal(species, at):
			play_sound("objet_poser", at)
			return true
	animals_kept += 1
	if inventory.add({"objet": unit.objet, "pile": [{}]}) > 0:
		_notify("%s ne peut pas vivre ici : gardé dans l'inventaire." % Inventory.item_name(unit))
	return true

# --- 0.0.9.2 (#324 animaux : la base, #159 monde vivant) : les animaux (scripts/animals/animals.gd) ---
# Familles tirées de la graine pour tout le monde (scripts/animals/animal_species.gd), simulées autour du joueur (proche :
# chaque image ; lointaine : une fois par seconde ; loin : rien, rattrapé au retour), dessinées par
# scripts/animals/animal_view.gd, enregistrées dans animaux.bin.
# animal_versions : version d'apparition de chaque espèce dans ce monde (monde.json, donnée par app.gd) ; une espèce
# absente (monde d'avant elle) prend la version actuelle.
const Animals = preload("res://scripts/animals/animals.gd")
const NatureLife = preload("res://scripts/nature/nature_life.gd")
var nature: Node3D
var animal_versions: Dictionary = {}
# Réglage du monde « Rattraper le temps » (#159 ; création du monde et Paramètres → Monde) : au retour dans un endroit
# quitté, ce qui vit a continué sa vie (vrai, par défaut) ou est retrouvé tel quel.
var catch_up_time := true

func set_world_catch_up(on: bool) -> void:
	catch_up_time = on
	if animals != null:
		animals.catch_up = on

# --- 0.0.9.12 (#333, décisions de l'utilisateur du 12.12) : difficulté du monde ---
# Réglage du monde (création du monde et Paramètres → Monde ; Moyen par défaut ; monde.json « difficulte »).
# Facile / Moyen / Difficile : tous les dégâts reçus ×0,5 / ×1 / ×1,5 (hurt : chute, arbre, ortie, animaux…) ; animaux
# qui mordent en même temps 2 / 3 / 4 ; éclair de Brioche céleste 50 puis la mort / 70 puis la mort / la mort tout de suite.
# Paix : personne n'attaque le joueur (on peut toujours attaquer). Céleste : comme Paix, et un coup sur un céleste devient
# une caresse ; les célestes acceptent toujours le joueur (cadeaux de Brioche : toujours, toutes les 12 heures réelles).
# Paix : dégâts ×0,5 (comme Facile) ; Céleste : aucun dégât (choix de l'utilisateur, 0.0.9.60 ; avant ×0,5 aussi). Dans les
# deux, l'éclair de Brioche céleste tombe à côté.
# En Créatif : rien ne change (aucun dégât).
const DIFFICULTIES := ["celeste", "paix", "facile", "moyen", "difficile"]
const DIFFICULTY_DAMAGE := {"celeste": 0.0, "paix": 0.5, "facile": 0.5, "moyen": 1.0, "difficile": 1.5}
const DIFFICULTY_BITERS := {"facile": 2, "moyen": 3, "difficile": 4}
const DIFFICULTY_BOLT := {"facile": 50, "moyen": 70}
var difficulty := "moyen"

func set_world_difficulty(level: String) -> void:
	difficulty = level if level in DIFFICULTIES else "moyen"
	_apply_difficulty()

func _apply_difficulty() -> void:
	if animals == null:
		return
	animals.peaceful = difficulty == "paix" or difficulty == "celeste"
	animals.celestial_mode = difficulty == "celeste"
	animals.max_biters = int(DIFFICULTY_BITERS.get(difficulty, Animals.MAX_BITERS))

# Les dégâts reçus selon la difficulté (au moins 1 point ; aucun en Céleste).
func scaled_damage(points: int) -> int:
	var share := float(DIFFICULTY_DAMAGE.get(difficulty, 1.0))
	if points <= 0 or share <= 0.0:
		return mini(points, 0)
	return maxi(roundi(points * share), 1)

func _create_animals() -> void:
	animal_versions = AnimalSpecies.complete(animal_versions)
	if not relief or terrain == null or generation_options.is_empty():
		return
	animals = Animals.new()
	animals.setup(self, terrain, terrain_seed, animal_versions, is_compat(), true, prepared_families)
	prepared_families = {}
	animals.ate.connect(_on_animal_ate)
	animals.attacked.connect(_on_animal_attacked)
	animals.defeated.connect(_on_animal_defeated)
	animals.roused.connect(_on_animal_roused)
	animals.voiced.connect(_on_animal_voiced)
	animal_gesture.world = self
	animals.ball_take = animal_takes_ball
	animals.ball_drop = animal_drops_ball
	animals.ball_brought.connect(_on_ball_brought)
	animals.catch_up = catch_up_time
	_apply_difficulty()
	add_child(animals)
	var problem: String = animals.load_from(save_folder)
	if not problem.is_empty():
		_notify(problem)
	animals.meetings_from(_saved_meetings)
	if not animal_options.is_empty():
		set_animal_options(animal_options)

func _update_animals(delta: float) -> void:
	if animals != null:
		animals.update(delta)
	_update_detector(delta)
	# 0.0.9.7 (#249) : oiseaux, chouette et grillons d'ambiance (scripts/nature/nature_life.gd), seulement autour du joueur.
	if nature == null and relief and terrain != null and is_inside_tree():
		nature = NatureLife.new()
		nature.setup(self, is_compat())
		add_child(nature)
	if nature != null and not behind_loading:
		nature.update(delta)
	# 0.0.9.4 (demande de l'utilisateur) : l'animal du Créatif est un objet de la barre : celui qu'on tient (pas en Survie).
	# 0.0.9.16 (#352) : aussi en Survie (de vrais objets, qui s'usent un par un).
	animal_brush = Inventory.animal_of(inventory.held())

# --- 0.0.9.4 (demande de l'utilisateur) : un animal qui mange, près du joueur : il grignote (deux fois) ; ce qu'on lui a
# donné : en plus, un petit cri content. Pas plus d'un grignotement tous les EAT_SOUND_EVERY s (une famille entière à table).
const EAT_SOUND_REACH := 9.0
const EAT_SOUND_EVERY := 0.5
var _eat_sound_at := -10.0

func _on_animal_ate(animal, family, given: bool) -> void:
	if not is_instance_valid(player) or animal.position.distance_to(player.global_position) > EAT_SOUND_REACH:
		return
	# 0.0.9.14 (#358) : Brioche grignote tout le temps qu'il mange (_update_ambience), pas une fois de plus ici.
	if family.species == "brioche" and not given:
		return
	var now := Time.get_ticks_msec() / 1000.0
	var at: Vector3 = animal.position + Vector3.UP * 0.12
	# 0.0.9.5 : chacun son son : l'écureuil grignote, le renard renifle puis croque la pomme qu'on lui donne, la sphère
	# tinte de contentement.
	var sounds_of: Dictionary = ANIMAL_SOUNDS.get(family.species, ANIMAL_SOUNDS.ecureuil)
	if given and not str(sounds_of.content).is_empty():
		play_sound(str(sounds_of.content), at, -6.0)
	if now - _eat_sound_at < EAT_SOUND_EVERY:
		return
	_eat_sound_at = now
	var eat := str(sounds_of.mange_donne if given else sounds_of.mange)
	if eat.is_empty():
		return
	play_sound(eat, at, -8.0, 0.25 if given else 0.0)
	play_sound(eat, at, -10.0, 1.4)

# 0.0.9.5 : sons des animaux (game_sounds.gd ; fabriqués par le jeu s'il n'y a pas d'enregistrement).
const ANIMAL_SOUNDS := {
	# 0.0.9.10 (#60, 2e partie) : « caresse » (il penche la tête contre la main), « rale » (une petite tape : il tape du pied).
	"ecureuil": {"content": "ecureuil_content", "mange": "grignoter", "mange_donne": "grignoter", "coup": "coup_animal", "cri": "", "riposte": "", "caresse": "ecureuil_caresse", "rale": "ecureuil_rale", "joue": "ecureuil_content", "noisette": "grignoter", "alerte": "ecureuil_rale", "gratte": "feuilles"},
	"renard": {"content": "renard_content", "mange": "renifler", "mange_donne": "croquer", "coup": "coup_animal", "cri": "renard_glapit", "riposte": "morsure", "joue": "renard_content", "rapporte": "renard_content", "caresse": "renard_content"},
	"sphere": {"content": "sphere_content", "mange": "", "mange_donne": "croquer", "coup": "sphere_choc", "cri": "", "riposte": "sphere_choc"},
	# 0.0.9.6 (#326) : « voit » : le cri d'un hostile qui a vu le joueur ; « battu » : à la fin de sa mort douce.
	"rat_demon": {"content": "", "mange": "renifler", "mange_donne": "croquer", "coup": "coup_animal", "cri": "rat_couine", "riposte": "morsure", "voit": "rat_cri", "battu": "rat_couine"},
	"piranha": {"content": "", "mange": "", "mange_donne": "", "coup": "coup_animal", "cri": "", "riposte": "piranha_morsure", "voit": "", "battu": "piranha_battu"},
	# 0.0.9.8 (#60) : Brioche : un miaou content (Ronronnelle donnée, caresse) ou surpris (un coup), ses grognements (deux
	# coups), son ronron en boucle quand il se frotte (_update_ambience). Enregistrements CC0 (assets/sounds/CREDITS.txt).
	# 0.0.9.10 (#60, 2e partie) : une caresse : son petit « mrrp » (il se dandine), un bâillement (il s'étire) ou un miaou
	# doux (il se roule) : BRIOCHE_CARESSES, selon la caresse ; « joue » : la pelote.
	# 0.0.9.11 (#189) : le pic : son tambour (une rafale de coups sur l'écorce), son petit cri s'il est tapé.
	"pic": {"content": "", "mange": "", "mange_donne": "", "coup": "", "cri": "", "riposte": "", "rale": "pic_cri", "tambour": "pic_tambour"},
	"brioche": {"content": "brioche_miaou", "mange": "grignoter", "mange_donne": "grignoter", "coup": "", "cri": "", "riposte": "", "sursaut": "brioche_miaou", "feule": "brioche_feule", "caresse": "brioche_mrrp", "joue": "brioche_joue", "rapporte": "brioche_mrrp"},
}

# --- 0.0.9.5 : combat ---
# Coup du joueur sur l'animal visé : mains 5, gourdin et épieu 10, épieu durci au feu 15 (lancé : pareil). Un céleste ne
# se frappe pas : rien ne se passe (Brioche céleste viendra en 0.0.9.8). Le coup part au moment de l'impact du geste.
const BRIOCHE_CARESSES := ["brioche_mrrp", "brioche_baille", "brioche_miaou_doux"]
const DAMAGE_HANDS := 5
const DAMAGE_WEAPON := Inventory.DAMAGE_WEAPON
const DAMAGE_HARD_SPEAR := Inventory.DAMAGE_HARD_SPEAR

static func strike_damage(item: Dictionary) -> int:
	match str(item.get("objet", "")):
		"epieu":
			return DAMAGE_HARD_SPEAR if int(item.get("durci", 0)) == 1 else DAMAGE_WEAPON
		"gourdin":
			return DAMAGE_WEAPON
	return DAMAGE_HANDS

# 0.1.4.1 (#528) : « Toucher » (Paramètres, Attributs, Entités) : jusqu'où on frappe, caresse et nourrit.
var animal_touch: float = PlayerScript.REACH

# Un animal est-il visé, à portée de coup (le clic gauche le frappe au lieu de creuser) ?
func animal_in_reach() -> bool:
	return animals != null and is_instance_valid(player) and not touched_animal(player.get_target()).is_empty()

# 0.1.4.1 (#528) : l'animal visé plus loin que « Toucher », là où le geste (casser ; for_right : poser) irait derrière lui ; {} sinon.
func animal_too_far(for_right := false) -> Dictionary:
	if animals == null or not is_instance_valid(player):
		return {}
	var reach: float = player.place_reach if for_right else player.break_reach
	if reach <= animal_touch:
		return {}
	var seen := _animal_ahead(player.get_target(), reach)
	return seen if not seen.is_empty() and seen.distance > animal_touch else {}

func say_animal_too_far() -> void:
	_notify("Trop loin : %s m au plus." % str(snappedf(animal_touch, 0.1)).replace(".", ","))

# Le coup part : à l'impact (delay s plus tard), il touche avec ce qu'on tient à ce moment-là. 0.0.9.46 (#397) : l'animal
# visé au clic, s'il est encore devant et à portée, même s'il a bougé ; sinon, celui qu'on vise à l'impact.
func strike_animal_later(delay: float) -> void:
	if animals == null or not is_instance_valid(player):
		return
	var aimed := touched_animal(player.get_target())
	if delay <= 0.0:
		_strike_aimed_animal(aimed)
	else:
		get_tree().create_timer(delay).timeout.connect(_strike_aimed_animal.bind(aimed))

# Encore touchable : vivant, à portée (son corps compris), à moins de 60° du regard, et rien de solide devant lui.
const STRIKE_CONE := 0.5
const STRIKE_MARGIN := 0.4

func still_in_reach(aimed: Dictionary) -> bool:
	if aimed.is_empty() or player.camera == null or aimed.animal.dying > 0.0 or not aimed.family.members.has(aimed.animal) or animals.inside(aimed.animal, aimed.family):
		return false
	var from: Vector3 = player.camera.global_position
	var body: Vector3 = aimed.animal.position + (Vector3.ZERO if AnimalSpecies.swims(aimed.family.info) else Vector3.UP * float(aimed.family.info.height) * aimed.animal.size * 0.5)
	var distance := from.distance_to(body)
	if distance > animal_touch + STRIKE_MARGIN:
		return false
	if distance > 0.05 and (body - from).dot(-player.camera.global_transform.basis.z) < STRIKE_CONE * distance:
		return false
	var query := PhysicsRayQueryParameters3D.create(from, body)
	query.exclude = [player.get_rid()]
	var wall := get_world_3d().direct_space_state.intersect_ray(query)
	return wall.is_empty() or from.distance_to(wall.position) > distance - STRIKE_MARGIN

func _strike_aimed_animal(aimed: Dictionary = {}) -> void:
	if animals == null or not is_instance_valid(player) or death_open:
		return
	var seen := aimed if still_in_reach(aimed) else touched_animal(player.get_target())
	if seen.is_empty():
		return
	hit_animal(seen.animal, seen.family, strike_damage(inventory.held()), player.global_position)

# Les dégâts arrivent sur l'animal : un son (rien pour un céleste : on ne le frappe pas), son nom et ce qu'il lui reste.
func hit_animal(animal, family, damage: int, from: Vector3) -> String:
	# 0.0.9.12 (#333) : Céleste : un coup sur un céleste devient une caresse.
	if difficulty == "celeste" and int(family.info.kind) == AnimalSpecies.CELESTIAL:
		if caress_animal(animal, family):
			animal_gesture.already(animal, family)
		return "caresse"
	var result: String = animals.strike(animal, family, damage, from)
	if result.is_empty() or result == "celeste":
		return result
	# 0.0.9.10 (#60, 2e partie) : une petite tape sur un céleste : il n'a jamais mal, il râle (son : signal « voiced ») ;
	# trop de tapes : Brioche céleste (celestial_tap).
	if result == "tape":
		# 0.0.9.11 (#189) : le pic s'envole sur un arbre plus loin.
		show_choice("Le pic s'envole plus loin : il n'aime pas ça !" if bool(family.info.get("perches", false)) else "%s râle : il n'aime pas ça !" % str(family.info.name))
		celestial_tap()
		return result
	# 0.0.9.8 (#60) : Brioche n'est jamais blessé (son cri vient du signal « voiced »).
	if result == "sursaut" or result == "feule":
		show_choice("Nekoshi sursaute !" if result == "sursaut" else "Nekoshi feule : laissez-le tranquille !")
		celestial_tap()
		return result
	var at: Vector3 = animal.position + Vector3.UP * float(family.info.height) * 0.5
	var sounds_of: Dictionary = ANIMAL_SOUNDS.get(family.species, ANIMAL_SOUNDS.ecureuil)
	play_sound(str(sounds_of.coup), at, -3.0)
	if not str(sounds_of.cri).is_empty():
		play_sound(str(sounds_of.cri), at, -5.0, 0.08)
	if result == "abattu":
		show_choice("%s battue" % str(family.info.name) if family.species == "sphere" else "%s battu" % str(family.info.name))
	elif result == "fuit":
		show_choice("%s, à bout de forces, s'enfuit à son terrier" % str(family.info.name))
	else:
		show_choice("%s : %d / %d" % [str(family.info.name), ceili(animal.health), int(family.info.health)])
	return result

# 0.1.2.4 (demande de l'utilisateur) : les dégâts d'un coup de cette espèce, réglés dans le panneau de commandes. Un coup au hasard
# (rat démon : 1 à 2) garde sa part du plus fort.
func animal_points(species: String, damage: int) -> int:
	var key := "points/" + species
	if not Rules.active.has(key) or damage <= 0:
		return damage
	var most := roundi(Rules.active[key])
	return maxi(roundi(float(damage) / Rules.row_of(key).origin * most), 1) if most > 0 else 0

# Un animal fâché nous touche (la sphère nous roule dessus) : en Survie seulement (world.hurt), un petit recul.
func _on_animal_attacked(animal, family, damage: int, push: Vector3) -> void:
	if not is_instance_valid(player):
		return
	var flat := Vector3(push.x, 0.0, push.z)
	# 0.0.9.7 (signalé : les rats poussent trop) : recul propre à l'espèce (« push », 70 cm sinon).
	var lost := hurt(animal_points(family.species, damage), family.species, flat.normalized() * float(family.info.get("push", 0.7)) if flat.length() > 0.001 else Vector3.ZERO)
	var riposte := str(ANIMAL_SOUNDS.get(family.species, ANIMAL_SOUNDS.ecureuil).riposte)
	if lost > 0 and not riposte.is_empty():
		play_sound(riposte, animal.position + Vector3.UP * 0.3, -2.0)

# Fin de la mort douce : de petites lueurs de sa couleur (la sphère s'éteint), un doux son.
# 0.0.9.6 (#326) : un hostile laisse sa viande (« meat ») là où il était ; le filet du piranha remonte et flotte.
func _on_animal_defeated(animal, family) -> void:
	var swims := AnimalSpecies.swims(family.info)
	var size: float = float(family.info.get("length", family.info.height)) * animal.size if swims else float(family.info.height) * animal.size
	var at: Vector3 = animal.position + (Vector3.ZERO if swims else Vector3.UP * size * 0.5)
	var tint: Color = AnimalSpecies.sphere_color(family.seed, animal.rank) if family.species == "sphere" else Color(0.95, 0.93, 0.85)
	_glimmers(at, tint, size)
	var battu := str(ANIMAL_SOUNDS.get(family.species, {}).get("battu", ""))
	play_sound(battu if not battu.is_empty() else ("sphere_eclate" if family.species == "sphere" else "objet_prendre"), at, -4.0)
	var meat := str(family.info.get("meat", ""))
	if not meat.is_empty() and is_instance_valid(ground):
		var piece := {"objet": meat}
		if Meat.floats(meat):
			ground.drop(piece, at, Vector3(at.x, at.y, at.z), _float_height, 0.05)
		else:
			ground.drop(piece, at, Vector3(at.x, at.y, at.z), _rest_height, 0.1)
		objects_dirty = true

# 0.0.9.8 (#60) : Brioche crie : surpris (un coup), il grogne (deux coups, puis tant qu'on reste tout près).
func _on_animal_voiced(animal, family, sound: String) -> void:
	var cry := str(ANIMAL_SOUNDS.get(family.species, {}).get(sound, ""))
	# 0.0.9.10 : Brioche : un son par caresse (se dandine, s'étire, se roule).
	if sound == "caresse" and family.species == "brioche":
		cry = BRIOCHE_CARESSES[posmod(int(animal.variant), BRIOCHE_CARESSES.size())]
	if not cry.is_empty():
		play_sound(cry, animal.position + Vector3.UP * float(family.info.height) * 0.6, -2.0 if sound == "feule" else (-7.0 if sound == "caresse" or sound == "tambour" else (-13.0 if sound == "gratte" else -5.0)))

# 0.0.9.6 : un hostile a vu le joueur : son cri (une fois par groupe).
func _on_animal_roused(animal, family) -> void:
	var cry := str(ANIMAL_SOUNDS.get(family.species, {}).get("voit", ""))
	if not cry.is_empty():
		play_sound(cry, animal.position + Vector3.UP * float(family.info.height) * 0.6, -3.0)

func _glimmers(at: Vector3, tint: Color, size: float) -> void:
	var motes := CPUParticles3D.new()
	motes.name = "Lueurs"
	motes.one_shot = true
	motes.amount = 24
	motes.lifetime = 1.4
	motes.explosiveness = 0.9
	motes.direction = Vector3.UP
	motes.spread = 180.0
	motes.initial_velocity_min = 0.3
	motes.initial_velocity_max = 1.1
	motes.gravity = Vector3(0.0, 0.35, 0.0)
	motes.damping_min = 0.6
	motes.damping_max = 1.2
	motes.scale_amount_min = 0.03
	motes.scale_amount_max = 0.07
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	motes.emission_sphere_radius = size * 0.4
	var fade := Gradient.new()
	fade.set_color(0, Color(tint, 1.0))
	fade.set_color(1, Color(tint, 0.0))
	motes.color_ramp = fade
	var dot := SphereMesh.new()
	dot.radius = 0.5
	dot.height = 1.0
	dot.radial_segments = 6
	dot.rings = 3
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.vertex_color_use_as_albedo = true
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.emission_enabled = true
	look.emission = tint
	dot.material = look
	motes.mesh = dot
	add_child(motes)
	motes.global_position = at
	motes.emitting = true
	get_tree().create_timer(2.0).timeout.connect(motes.queue_free)

# L'épieu lancé file de « from » à « to » : touche-t-il un animal ? Le coup part (mêmes dégâts qu'en main) et l'épieu
# tombe là ; rend l'endroit (INF : rien touché). Un céleste : l'épieu le frôle (rien ne se passe, il continue).
func spear_hits_animal(from: Vector3, to: Vector3, spear: Dictionary) -> Vector3:
	if animals == null:
		return Vector3.INF
	var seen: Dictionary = animals.animal_on_segment(from, to)
	if seen.is_empty() or not Animals.can_be_struck(seen.family):
		return Vector3.INF
	hit_animal(seen.animal, seen.family, strike_damage(spear), from)
	return from + (to - from).normalized() * float(seen.distance)

# --- 0.0.9.3 (#324 suite) : réglages, caractère, Créatif ---
const AnimalView = preload("res://scripts/animals/animal_view.gd")
# Paramètres → Vidéo (app.gd, app_settings.gd) : simulation proche et lointaine, apparition, animation des animaux.
var animal_options: Dictionary = {}
# Créatif : espèce de l'animal tenu en main (clic droit : le poser ; clic gauche sur un animal : le retirer).
var animal_brush := ""

# Réglages Vidéo des animaux. Les débuts des barres et la distance d'apparition : seulement en mode développeur (sinon
# 0 et les défauts : au-dessus de 0, les animaux tout près se figeraient).
func set_animal_options(values: Dictionary) -> void:
	animal_options = values.duplicate()
	animal_touch = float(values.get("animal_touch", PlayerScript.REACH))
	if animals == null:
		return
	animals.come_share = float(values.get("animal_come", 100.0)) / 100.0
	animals.attack_share = float(values.get("animal_attack", 100.0)) / 100.0
	var web := is_compat()
	var near_max := roundi(float(values.get("animals_near", Animals.NEAR_ZONES_WEB if web else Animals.NEAR_ZONES)))
	var far_max := roundi(float(values.get("animals_far", Animals.FAR_EXTRA_WEB if web else Animals.FAR_EXTRA)))
	var near_min := roundi(float(values.get("animals_near_min", 0.0))) if developer_mode else 0
	var far_min := roundi(float(values.get("animals_far_min", 0.0))) if developer_mode else 0
	var spawn_min: int = Animals.SPAWN_FROM
	var spawn_max: int = Animals.SPAWN_TO_WEB if web else Animals.SPAWN_TO
	if developer_mode:
		spawn_min = roundi(float(values.get("animals_spawn_min", spawn_min)))
		spawn_max = roundi(float(values.get("animals_spawn_max", spawn_max)))
	animals.set_ranges(near_min, near_max, far_min, far_max, spawn_min, spawn_max)
	if animals.view != null:
		animals.view.set_max_animated(AnimalView.animated_for(str(values.get("animal_animation", "balanced")), web))

static func animal_portrait(species: String) -> Texture2D:
	var path := str(AnimalSpecies.SPECIES.get(species, {}).get("portrait", ""))
	return load(path) if not path.is_empty() and ResourceLoader.exists(path) else null

# 0.0.9.4 (demande de l'utilisateur : l'animal n'allait pas dans la case et la noisette restait en main) : un portrait
# choisi dans l'onglet Animaux (Créatif) met l'animal dans la case de la main ; ce qu'elle tenait part dans une case libre
# (sinon : refusé). L'inventaire se ferme : on vise le sol. "" : la main ne garde pas d'animal.
func choose_animal_brush(species: String) -> void:
	var slot: int = inventory.selected()
	var held: Dictionary = inventory.held()
	if species.is_empty():
		if not Inventory.animal_of(held).is_empty():
			inventory.remove("bar", slot, true)
		animal_brush = ""
		return
	var value := Inventory.animal_item(species)
	if survival() or value.is_empty():
		play_ui("refus")
		return
	if not held.is_empty() and Inventory.animal_of(held).is_empty():
		var free := _free_slot(slot)
		if free.is_empty():
			play_ui("refus")
			_notify("Plus de case libre pour ce que vous tenez.")
			return
		inventory.remove("bar", slot, true)
		inventory.put(free[0], free[1], held)
	elif not held.is_empty() and not Inventory.same_kind(held, value):
		inventory.remove("bar", slot, true)
	# 0.0.9.16 (#352, demande de l'utilisateur) : le même animal déjà en main : un de plus (1, 2, 3…).
	inventory.put("bar", slot, value)
	animal_brush = species
	close_inventory()
	_notify("%s : clic droit sur le sol pour le poser, clic gauche dessus pour le retirer." % str(AnimalSpecies.SPECIES[species].name))

# Une case vide de la barre (sauf « skip »), sinon de la grille : [zone, index] ; [] s'il n'y en a pas.
func _free_slot(skip: int) -> Array:
	for area: String in ["bar", "grid"]:
		var total: int = Inventory.BAR_SIZE if area == "bar" else Inventory.COLUMNS * Inventory.ROWS
		for index in range(total):
			if (area != "bar" or index != skip) and inventory.usable(area, index) and inventory.item(area, index).is_empty():
				return [area, index]
	return []
# 0.0.9.13 : proposition d'aller chez un animal unique (Brioche) : {"species", "at", "until"} ; {} sinon.
const UNIQUE_OFFER_MS := 6000
var unique_offer := {}

# Emmène le joueur près de « at » (à ARRIVAL m, sur une place libre, le regard vers lui), le monde construit autour aussitôt.
# 0.0.9.39 (#394, signalé par l'utilisateur) : avant, à 2 m : Nekoshi fuyait aussitôt (il fuit à 3 m) et sa première
# rencontre, comptée à moins de 10 m, était gâchée. À 12 m, on a le temps de s'accroupir ou de prendre la Ronronnelle.
const ARRIVAL := 12.0
const ARRIVAL_TURNS := 24
const ARRIVAL_SLOPE := 0.6
const ARRIVAL_ROOM := 1.6

func go_near(at: Vector3) -> void:
	if not is_instance_valid(player):
		return
	player.actions.cancel()
	var spot := arrival_near(at)
	player.position = spot
	var toward := at + Vector3.UP * 0.2 - (spot + Vector3.UP * float(player.eye_height))
	player.rotation.y = atan2(-toward.x, -toward.z)
	player.camera.rotation.x = clampf(atan2(toward.y, Vector2(toward.x, toward.z).length()), deg_to_rad(-89.0), deg_to_rad(89.0))
	player.velocity = Vector3.ZERO
	player.airborne = false
	_build_around_now()

# Où arriver près de « at » : jamais à moins d'ARRIVAL m ; hors de l'eau, des trous, des rochers, des arbres, des blocs et
# des pentes raides ; de préférence à sa hauteur, d'où on le voit. Calculé sans collisions : rien n'est encore construit là-bas.
func arrival_near(at: Vector3) -> Vector3:
	var best := Vector3.INF
	var lowest := INF
	for further: float in [0.0, 1.5, 3.0, 5.0]:
		for turn in range(ARRIVAL_TURNS):
			var flat := Vector2(at.x, at.z) + Vector2.from_angle(TAU * turn / ARRIVAL_TURNS) * (ARRIVAL + further)
			if not _arrival_free(flat):
				continue
			var spot := Vector3(flat.x, _arrival_ground(flat), flat.y)
			var cost := absf(spot.y - at.y) + (0.0 if _arrival_sees(spot, at) else 6.0)
			if cost < lowest:
				lowest = cost
				best = spot
		if lowest < 3.0:
			break
	if not best.is_finite():
		var aside := Vector2(at.x + ARRIVAL, at.z)
		best = Vector3(aside.x, maxf(_arrival_ground(aside), water_surface(aside)), aside.y)
	return best + Vector3.UP * 0.1

# Le sol réel (creusé ou posé compris).
func _arrival_ground(flat: Vector2) -> float:
	return animals._floor(flat.x, flat.y) if animals != null else terrain.height_at(flat.x, flat.y)

func _arrival_free(flat: Vector2) -> bool:
	var limit: float = terrain.half_zones * SmoothTerrain.ZONE_SIZE - 4.0
	if absf(flat.x) > limit or absf(flat.y) > limit:
		return false
	var floor_at := _arrival_ground(flat)
	if water_surface(flat) > floor_at - 0.05:
		return false
	if terrain.cave_open(Vector2i(roundi(flat.x / SmoothTerrain.STEP), roundi(flat.y / SmoothTerrain.STEP))) or terrain.in_crevasse(flat) or terrain._under_rock(flat, 0.6):
		return false
	for side: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		if absf(_arrival_ground(flat + side * 0.75) - floor_at) > ARRIVAL_SLOPE * 0.75:
			return false
	if not _trees_beside(flat, flat, ARRIVAL_ROOM).is_empty():
		return false
	for x in range(floori(flat.x - 0.35), floori(flat.x + 0.35) + 1):
		for z in range(floori(flat.y - 0.35), floori(flat.y + 0.35) + 1):
			for y in range(floori(floor_at), floori(floor_at + 1.9) + 1):
				if blocks.has(Vector3i(x, y, z)):
					return false
	return true

# Le voit-on de là ? Ni le relief, ni un tronc entre les yeux et lui.
func _arrival_sees(spot: Vector3, at: Vector3) -> bool:
	var eye := spot + Vector3.UP * float(player.eye_height)
	var target := at + Vector3.UP * 0.3
	for step in range(1, 12):
		var point := eye.lerp(target, step / 12.0)
		if _arrival_ground(Vector2(point.x, point.z)) > point.y:
			return false
	return _trees_beside(Vector2(spot.x, spot.z), Vector2(at.x, at.z), 0.6).is_empty()

# Arbres de la graine à moins de « reach » m du trait de « from » à « to ».
func _trees_beside(from: Vector2, to: Vector2, reach: float) -> Array:
	var found := []
	var low := from.min(to) - Vector2.ONE * reach
	var high := from.max(to) + Vector2.ONE * reach
	for zone_x in range(floori(low.x / SmoothTerrain.ZONE_SIZE), floori(high.x / SmoothTerrain.ZONE_SIZE) + 1):
		for zone_z in range(floori(low.y / SmoothTerrain.ZONE_SIZE), floori(high.y / SmoothTerrain.ZONE_SIZE) + 1):
			for tree: Dictionary in terrain.trees_seen(Vector2i(zone_x, zone_z)):
				var foot := Vector2(float(tree.x), float(tree.z))
				if Geometry2D.get_closest_point_to_segment(foot, from, to).distance_to(foot) < reach:
					found.append(tree)
	return found

# Clic droit avec un portrait choisi : l'animal apparaît là où l'on vise (au sol, à portée de pose).
# 0.0.9.16 (#352, demande de l'utilisateur) : en Survie aussi ; chaque animal posé en enlève un de la pile. Brioche (un
# seul par monde) en Survie : son objet dit où il vit et propose d'y aller (clic droit encore, 6 s) ; il est utilisé dès
# qu'on a vu où il vit (choix de l'utilisateur, 13.12).
func place_animal_brush(hit: Dictionary) -> bool:
	if take_unique_offer():
		return true
	if animal_brush.is_empty() or animals == null:
		return false
	var unique := bool(AnimalSpecies.SPECIES.get(animal_brush, {}).get("unique", false))
	if survival() and unique:
		var where: Vector3 = animals.unique_at(animal_brush)
		if not where.is_finite():
			play_ui("refus")
			_notify("%s ne vit pas dans ce monde." % str(AnimalSpecies.SPECIES[animal_brush].name))
			return true
		_offer_unique(animal_brush, where)
		inventory.use_held(1)
		return true
	if hit.is_empty() or not hit.get("position") is Vector3 or player.camera.global_position.distance_to(hit.position) > player.place_reach + 0.01:
		play_ui("refus")
		return true
	var normal: Vector3 = hit.get("normal", Vector3.UP)
	if normal.y < 0.5 or not animals.place_animal(animal_brush, hit.position):
		play_ui("refus")
		# 0.0.9.8 (#60) : Brioche vit déjà dans ce monde : il reste chez lui (on dit où).
		var home: Vector3 = animals.unique_at(animal_brush) if unique else Vector3.INF
		if home.is_finite():
			_offer_unique(animal_brush, home)
		# 0.1.1.3 (#289) : monde de test : les animaux restent à 8 m du bout du sol (animals.gd).
		elif is_test_world() and maxf(absf(hit.position.x), absf(hit.position.z)) > terrain.half_zones * SmoothTerrain.ZONE_SIZE - 8.0:
			_notify("Trop près du mur invisible : posez-le plus loin du bord.")
		return true
	play_sound("objet_poser", hit.position)
	# 0.0.9.36 (#364) : les deux mains le posent et s'ouvrent.
	if is_instance_valid(player.hand_view):
		player.hand_view.strike("lacher")
	if survival():
		inventory.use_held(1)
	return true

# 0.0.9.13 (demande de l'utilisateur) : on propose d'aller chez un animal unique : clic droit encore (UNIQUE_OFFER_MS) :
# oui ; sinon, rien ne change.
func _offer_unique(species: String, home: Vector3) -> void:
	unique_offer = {"species": species, "at": home, "until": Time.get_ticks_msec() + UNIQUE_OFFER_MS}
	_notify("%s vit dans ce monde, près de %d, %d. Y aller ? Clic droit encore (6 s) : oui ; sinon, rien ne change." % [str(AnimalSpecies.SPECIES[species].name), roundi(home.x), roundi(home.z)])
	notice_time = 6.0

# La proposition acceptée (clic droit encore à temps, quoi qu'on tienne : en Survie, l'objet de Brioche est déjà utilisé) :
# on y va. Faux : pas de proposition en cours.
func take_unique_offer() -> bool:
	if unique_offer.is_empty() or Time.get_ticks_msec() >= int(unique_offer.until):
		unique_offer = {}
		return false
	var there: Vector3 = unique_offer.at
	var species := str(unique_offer.species)
	unique_offer = {}
	# 0.0.9.39 (#394) : là où il est maintenant (il a pu bouger depuis la proposition).
	var now: Vector3 = animals.wake_unique(species) if animals != null else Vector3.INF
	go_near(now if now.is_finite() else there)
	_notify("%s est devant vous, à une douzaine de mètres : approchez doucement, accroupi." % str(AnimalSpecies.SPECIES[species].name))
	return true

# Clic gauche avec un portrait choisi : l'animal visé disparaît (vrai : le clic ne casse rien d'autre).
func animal_brush_break() -> bool:
	if animal_brush.is_empty() or animals == null:
		return false
	var seen := aimed_animal(player.get_target())
	if seen.is_empty():
		return true
	# 0.0.9.8 (#60) : le Brioche du monde ne s'en va pas.
	if Animals.from_seed(seen.family):
		play_ui("refus")
		show_choice("Nekoshi est chez lui : il reste.")
		return true
	var at: Vector3 = seen.animal.position
	animals.remove_animal(seen.animal, seen.family)
	play_sound("objet_prendre", at)
	_puff(at + Vector3.UP * 0.15)
	return true

# Petit nuage de poussière claire là où un animal vient de disparaître (Créatif).
func _puff(at: Vector3) -> void:
	var puff := CPUParticles3D.new()
	puff.name = "Nuage"
	puff.one_shot = true
	puff.amount = 14
	puff.lifetime = 0.5
	puff.explosiveness = 0.95
	puff.direction = Vector3.UP
	puff.spread = 180.0
	puff.initial_velocity_min = 0.4
	puff.initial_velocity_max = 1.0
	puff.gravity = Vector3(0.0, -0.5, 0.0)
	puff.scale_amount_min = 0.04
	puff.scale_amount_max = 0.08
	var dot := SphereMesh.new()
	dot.radius = 0.5
	dot.height = 1.0
	dot.radial_segments = 6
	dot.rings = 3
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.albedo_color = Color(0.95, 0.93, 0.85, 0.8)
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dot.material = look
	puff.mesh = dot
	add_child(puff)
	puff.global_position = at
	puff.emitting = true
	get_tree().create_timer(1.0).timeout.connect(puff.queue_free)

# 0.0.9.29 (#377), refait en 0.0.9.40 (#391) : les boussoles des animaux (scripts/animals/animal_detector.gd) : la boussole en haut
# de l'écran (animal_compass.gd) tant qu'on en tient une ; la recherche REFRESH fois par seconde, l'aiguille suit le regard
# à chaque image, à l'écran et en main. detector_species : l'animal choisi ("" : tous).
const AnimalCompass = preload("res://scripts/animals/animal_compass.gd")
var detector_hud: Control
var detector_species := ""
var detector_ranked: Array = []
var _detector_wait := 0.0

func _update_detector(delta: float) -> void:
	var on := animals != null and is_instance_valid(player) and player.camera != null and is_instance_valid(hud_layer) and AnimalDetector.is_detector(inventory.held())
	if not on:
		if is_instance_valid(detector_hud):
			detector_hud.visible = false
		_detector_wait = 0.0
		return
	if not is_instance_valid(detector_hud):
		detector_hud = AnimalCompass.new()
		detector_hud.moved.connect(func(step: int) -> void: compass_next(step))
		hud_layer.add_child(detector_hud)
	if not detector_hud.visible or detector_hud.text_scale != text_scale:
		detector_hud.resize_to(text_scale)
	detector_hud.visible = true
	_detector_wait -= delta
	if _detector_wait <= 0.0:
		_detector_wait = AnimalDetector.REFRESH
		detector_ranked = AnimalDetector.ranking(animals, player.global_position)
		if detector_hud.list.visible:
			detector_hud.list.show_choices(detector_ranked, detector_species)
	var own := AnimalDetector.species_of(inventory.held())
	if not own.is_empty() and detector_hud.list.visible:
		detector_hud.close_list()
	var wanted := own if not own.is_empty() else detector_species
	# Boussole d'une espèce : elle seule ; de tous les animaux : toutes, en même temps.
	var toward := {}
	for entry: Array in detector_ranked:
		if own.is_empty() or str(entry[1]) == own:
			toward[str(entry[1])] = detector_angle(entry[2])
	detector_hud.show_animals(detector_ranked, wanted, not own.is_empty(), toward, delta)
	detector_hud.position = Vector2(roundf((detector_hud.get_viewport_rect().size.x - detector_hud.size.x) * 0.5), roundf(14.0 + detector_hud.margin()))
	if is_instance_valid(player.hand_view):
		player.hand_view.turn_needles(detector_hud.angles, wanted)

# Direction d'un endroit par rapport au regard : 0 devant, positif à droite (radians).
func detector_angle(place: Vector3) -> float:
	var forward: Vector3 = -player.camera.global_basis.z
	forward.y = 0.0
	var toward: Vector3 = place - player.global_position
	toward.y = 0.0
	if forward.length_squared() < 0.0001 or toward.length_squared() < 0.0001:
		return 0.0
	forward = forward.normalized()
	var right := Vector3(-forward.z, 0.0, forward.x)
	return atan2(toward.dot(right), toward.dot(forward))

# 0.0.9.40 (#391, demande de l'utilisateur) : Tab, la boussole des animaux en main : l'animal suivant de la liste, pris en
# compte aussitôt (la liste se montre un moment) ; step -1 : celui d'avant (molette, liste ouverte). choose : la liste
# seulement ouverte (clic droit) : la molette y choisit, un clic la ferme. Vrai si une boussole est en main.
func compass_next(step: int = 1, choose: bool = false) -> bool:
	if animals == null or not is_instance_valid(player) or not AnimalDetector.is_detector(inventory.held()):
		return false
	# 0.1.2.5 (#433) : sa case du carnet (en Créatif, avoir la boussole sur soi ne la cochait pas).
	notebook_mark("detecteur_animaux")
	var own := AnimalDetector.species_of(inventory.held())
	if not own.is_empty():
		# Une boussole d'une seule espèce : rien à choisir.
		show_choice("%s : elle ne montre que lui." % Inventory.item_name(inventory.held()))
		play_ui("refus")
		return true
	detector_ranked = AnimalDetector.ranking(animals, player.global_position)
	if detector_ranked.is_empty():
		show_choice("Aucun animal dans ce monde.")
		play_ui("refus")
		return true
	_update_detector(0.0)
	if step != 0:
		detector_species = AnimalDetector.next_choice(detector_ranked, detector_species, step)
		inventory_unsaved = true
		play_ui("barre", -4.0)
	detector_hud.show_list(detector_ranked, detector_species, choose or detector_hud.choosing)
	_update_detector(0.0)
	return true


# Clic droit sur un animal avec ce qu'il aime en main : on le lui tend ; il le prend (et le mange) ou s'en va.
func feed_aimed_animal() -> bool:
	if animals == null or not is_instance_valid(player):
		return false
	# 0.0.9.29 (#377), 0.0.9.40 (#391) : une boussole des animaux en main (jamais posée au clic droit : J) : la liste des
	# animaux s'ouvre (molette ou Tab ; un clic ou Échap la ferme).
	if AnimalDetector.is_detector(inventory.held()):
		compass_next(0, true)
		return true
	var held := str(inventory.held().get("objet", ""))
	var seen := touched_animal(player.get_target())
	# 0.0.9.8 (#60) : main vide, sur Brioche : une caresse (il se frotte et ronronne, ou il s'éloigne).
	# 0.0.9.10 (#60, 2e partie) : tous les célestes (l'écureuil aussi) ; le son vient du signal « voiced ». Brioche, très
	# en confiance : un cadeau, toutes les 12 heures réelles au plus (_try_gift).
	if not seen.is_empty() and held.is_empty() and bool(seen.family.info.get("pet", false)):
		start_caress(seen.animal, seen.family)
		return true
	# 0.0.9.10 (#329) : la pelote en main, clic droit sur Brioche : il joue (ou s'en va s'il n'en a pas envie).
	# 0.0.9.23 (#380, choix de l'utilisateur) : la pelote en main, un clic droit ne la pose jamais (poser : J) ; Brioche
	# est visé plus largement (il est petit) : devant soi, à portée de pelote ; sinon un petit mot.
	if held == "pelote":
		var player_cat := seen if not seen.is_empty() and seen.family.info.has("plays") else pelote_animal_near()
		if player_cat.is_empty():
			show_choice("Agitez la pelote devant Nekoshi, un écureuil ou un renard (J : la poser par terre).")
			play_ui("refus")
			return true
		# 0.0.9.36 (#364) : le bras agite la pelote devant lui, tant qu'on continue.
		if is_instance_valid(player.hand_view):
			player.hand_view.clock.loop("agiter", PELOTE_WAVE)
		# 0.1.4.1 (#528) : vu de plus loin : il vient d'abord devant nous.
		if player_cat.animal.position.distance_to(player.camera.global_position) > PlayerScript.REACH and animals.lure(player_cat.animal, player_cat.family):
			return true
		if not animals.play(player_cat.animal, player_cat.family, player_cat.animal.position + Vector3.UP * 0.2):
			show_choice("%s n'a pas envie de jouer pour l'instant." % str(player_cat.family.info.name))
		return true
	# 0.0.9.23 (#381, demande de l'utilisateur) : il mange encore ce qu'on vient de lui donner : rien de plus pour l'instant
	# (et ce qu'on tient n'est pas posé non plus).
	if not seen.is_empty() and Animals.likes(seen.family, held) and animals.still_eating(seen.animal):
		show_choice("%s mange encore." % str(seen.family.info.name))
		play_ui("refus")
		return true
	if seen.is_empty() and PLANT_ITEMS.has(held):
		# 0.0.9.20 (#362, signalé par l'utilisateur : « il fuit et ça fait que la planter ») : une plante qu'aime un animal
		# visible tout près (Brioche et la Ronronnelle), mais hors de portée : elle ne se plante pas, un mot à la place.
		var shy := liking_animal_near(held)
		if not shy.is_empty():
			show_choice("%s a peur : accroupi, doucement, ou J pour la poser par terre." % str(shy.family.info.name))
			play_ui("refus")
			return true
	# 0.1.4.1 (#528) : celui qu'on voulait nourrir ou caresser est trop loin : rien ne se pose derrière lui.
	if seen.is_empty():
		var far := animal_too_far(true)
		if not far.is_empty() and (Animals.likes(far.family, held) or held.is_empty() and bool(far.family.info.get("pet", false))):
			say_animal_too_far()
			return true
	if seen.is_empty() or not Animals.likes(seen.family, held):
		return false
	# 0.0.9.36 (#364) : la main se tend, la nourriture dans la paume : il vient la prendre dedans (give_food), ou s'en va.
	var guest: RefCounted = seen.animal
	var group: RefCounted = seen.family
	animal_gesture.start("tendre", guest, group, animals.feed_ok(guest, group, held), give_food.bind(guest, group, held), held)
	return true

# Il prend ce qu'on lui tend (si on le tient toujours).
func give_food(animal, family, item: String) -> bool:
	if str(inventory.held().get("objet", "")) != item or not animals.feed(animal, family, item):
		return false
	inventory.pop_held()
	inventory_unsaved = true
	# 0.0.9.4 : le grignotement et le petit cri viennent du signal « ate » (_on_animal_ate).
	return true

# 0.0.9.36 (#364, demande de l'utilisateur : de vraies animations) : le geste en cours avec un animal (caresser, tendre à
# manger) : scripts/animals/animal_gesture.gd. La caresse a son effet quand la main le touche.
const AnimalGesture = preload("res://scripts/animals/animal_gesture.gd")
const PELOTE_WAVE := 1.6
var animal_gesture := AnimalGesture.new()

func start_caress(animal, family) -> void:
	# Un clic de plus pendant la caresse : une autre à la suite.
	if animal_gesture.active() and animal_gesture.animal == animal and animal_gesture.kind == "caresse":
		if animal_gesture.phase == AnimalGesture.TOUCHE and animal_gesture.touched and animal.state == AnimalSpecies.CARESS and animal.time_left < 1.2:
			caress_animal(animal, family)
			return
		if animal_gesture.phase != AnimalGesture.FIN:
			return
	animal_gesture.start("caresse", animal, family, animals.pet_ok(animal, family), caress_animal.bind(animal, family))

# 0.0.9.23 (#380) : un animal qui joue à la pelote (Brioche), devant soi (cône de 35° de chaque côté) et à portée de
# pelote (Animals.PLAY_REACH ; #528 : selon « Ils viennent vers toi ») ; {"animal", "family"} ou {} : il est petit, le viser tout juste n'est pas nécessaire.
func pelote_animal_near() -> Dictionary:
	if animals == null or not is_instance_valid(player) or player.camera == null:
		return {}
	var eye: Vector3 = player.camera.global_position
	var ahead: Vector3 = -player.camera.global_transform.basis.z
	var best := {}
	var best_gap := INF
	for family in animals.near:
		if not family.info.has("plays"):
			continue
		for animal in family.members:
			var offset: Vector3 = animal.position + Vector3.UP * 0.2 - eye
			var gap := offset.length()
			if gap < Animals.PLAY_REACH * animals.come_share + 0.5 and gap < best_gap and offset.normalized().dot(ahead) > 0.82 and float(animal.dying) <= 0.0 and animal.away <= 0.0 and not animals.inside(animal, family):
				best = {"animal": animal, "family": family}
				best_gap = gap
	return best

# 0.0.9.20 (#362) : un animal qui aime « item », visible devant soi (dans un cône de 60° de chaque côté) et à moins de
# LIKING_NEAR m ; {"animal", "family"} ou {}.
const LIKING_NEAR := 8.0
func liking_animal_near(item: String) -> Dictionary:
	if animals == null or not is_instance_valid(player) or player.camera == null:
		return {}
	var eye: Vector3 = player.camera.global_position
	var ahead: Vector3 = -player.camera.global_transform.basis.z
	for family in animals.near:
		if not Animals.likes(family, item):
			continue
		for animal in family.members:
			var offset: Vector3 = animal.position + Vector3.UP * 0.2 - eye
			if offset.length() < LIKING_NEAR and offset.normalized().dot(ahead) > 0.5 and float(animal.dying) <= 0.0 and not animals.inside(animal, family):
				return {"animal": animal, "family": family}
	return {}

# Une caresse (clic droit main vide ; 0.0.9.12, Céleste : aussi un coup) : il l'accepte ou non ; Brioche : la case du
# carnet et peut-être un cadeau. Un céleste qui ne se caresse pas (le pic, trop haut) : rien.
func caress_animal(animal, family) -> bool:
	if not bool(family.info.get("pet", false)):
		return false
	if animals.pet(animal, family, not animal_gesture.holds(animal)):
		if family.species == "brioche":
			notebook_mark("brioche")
			_try_gift(animal)
		return true
	show_choice("%s ne veut pas de caresse pour l'instant." % str(family.info.name))
	return false

# --- 0.0.9.10 (#60, 2e partie, décisions de l'utilisateur du 11 au 13.12) : petites tapes, Brioche céleste, cadeaux ---
# Une petite tape (clic gauche) sur un céleste (l'écureuil, Brioche) : il n'a jamais mal, mais à la 3e tape d'une journée
# de jeu (la 4e si Brioche a bien confiance en nous), Brioche céleste arrive (brioche_celeste.gd) : couronne, bâton,
# éclair. Le premier éclair d'une journée de jeu enlève CELESTE_DAMAGE points de vie, les suivants sont fatals ; en
# Créatif : rien. Brioche (le vrai) part avec lui un moment et nous fait un peu moins confiance. Le compte des tapes et
# des éclairs s'oublie après une journée de jeu (CELESTE_FORGET) ; gardé dans joueur.json « brioche ».
const BriocheCeleste = preload("res://scripts/animals/brioche_celeste.gd")
const GiftUI = preload("res://scripts/animals/gift_ui.gd")
const Pelote = preload("res://scripts/animals/pelote.gd")
const CELESTE_TAPS := 3
const CELESTE_TAPS_TRUSTED := 4
const CELESTE_TRUSTED := 0.7
const CELESTE_FORGET := 1440.0
const CELESTE_DAMAGE := 70
const CELESTE_AWAY := 20.0
const CELESTE_TRUST_LOST := 0.15
const CELESTE_DISTANCE := 1.8
var celeste_taps := 0
var celeste_tap_at := -100000.0
var celeste_bolts := 0
var celeste_bolt_at := -100000.0
var celeste_node: Node3D

# Le temps de jeu en minutes depuis le début du monde (jours passés et heure du jour). 0.1.2.3 (#199) : le temps d'origine,
# que régler l'heure ou le jour ne change pas (tapes, éclairs, nids et loges).
func game_minutes() -> float:
	# 0.1.2.4 (#199) : heure figée : le temps d'origine continue.
	if time_held:
		return float(normal_day) * DayNight.DAY + normal_time
	return float(day_count) * DayNight.DAY + day_time - time_shift

func celestial_tap() -> void:
	var now := game_minutes()
	if now - celeste_tap_at > CELESTE_FORGET:
		celeste_taps = 0
	celeste_tap_at = now
	celeste_taps += 1
	inventory_unsaved = true
	var needed := CELESTE_TAPS_TRUSTED if animals != null and animals.brioche_trust() >= CELESTE_TRUSTED else CELESTE_TAPS
	if celeste_taps >= needed and not is_instance_valid(celeste_node):
		celeste_taps = 0
		summon_celeste()

# Brioche céleste apparaît devant le joueur, tourné vers lui.
func summon_celeste() -> void:
	if not is_instance_valid(player) or is_instance_valid(celeste_node):
		return
	var forward := -player.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized() if forward.length() > 0.01 else Vector3.FORWARD
	var spot: Vector3 = player.global_position + forward * CELESTE_DISTANCE
	spot.y = _rest_height(spot)
	celeste_node = BriocheCeleste.new()
	add_child(celeste_node)
	celeste_node.start(self, spot, player.global_position, player)
	celeste_node.struck.connect(_on_celeste_struck)
	if animals != null:
		animals.brioche_leaves(BriocheCeleste.END + CELESTE_AWAY, CELESTE_TRUST_LOST)
	show_choice("Nekoshi céleste !")

func _on_celeste_struck() -> void:
	var now := game_minutes()
	if now - celeste_bolt_at > CELESTE_FORGET:
		celeste_bolts = 0
	celeste_bolt_at = now
	celeste_bolts += 1
	inventory_unsaved = true
	if not survival():
		show_choice("L'éclair de Nekoshi céleste : on ne tape pas les célestes (rien en Créatif).")
		return
	# 0.0.9.12 (#333) : Facile 50, Moyen 70 (CELESTE_DAMAGE), puis la mort ; Difficile : la mort tout de suite ; Paix : à côté.
	if difficulty == "paix" or difficulty == "celeste":
		show_choice("L'éclair de Nekoshi céleste tombe à côté de vous : c'est la paix, mais ne tapez plus les célestes !")
		return
	if invincible():
		show_choice("L'éclair de Nekoshi céleste : on ne tape pas les célestes (vous êtes invincible).")
		return
	var first := int(DIFFICULTY_BOLT.get(difficulty, 0)) if difficulty != "moyen" else CELESTE_DAMAGE
	hurt(first if celeste_bolts == 1 and first > 0 else Health.MAX * 2, "brioche_celeste", Vector3.ZERO, true)
	if not death_open:
		show_choice("L'éclair de Nekoshi céleste ! La prochaine fois, il sera fatal.")

# Cadeau de Brioche : une caresse, s'il a très confiance (GIFT_TRUST), toutes les 12 heures réelles au plus, donc deux par
# vrai jour (0.0.9.34, choix de l'utilisateur ; avant : une fois par journée de jeu de 24 min) : on choisit une sorte
# d'objet (gift_ui.gd), on en reçoit jusqu'à GIFT_MAX (ce qui tient dans l'inventaire, GIFT_GROUND de plus au sol au
# pire). Fermé sans choisir : il reste prêt.
const GIFT_TRUST := 0.75
const GIFT_EVERY := 12.0 * 3600.0
const GIFT_MAX := 50
const GIFT_GROUND := 3
# Heure réelle du dernier cadeau (secondes, horloge du PC ; 0 : jamais).
var gift_at := 0.0
var gift_open := false
var gift_ui: CanvasLayer

func gift_ready(trust: float) -> bool:
	# 0.0.9.12 (#333) : Céleste : la confiance de Brioche est toujours au plus haut.
	if difficulty == "celeste":
		trust = 1.0
	# absf : l'horloge du PC reculée ne bloque pas les cadeaux pour toujours.
	return trust >= GIFT_TRUST and absf(Time.get_unix_time_from_system() - gift_at) >= GIFT_EVERY

func _try_gift(animal) -> void:
	if gift_ready(float(animal.trust)) and not death_open:
		get_tree().create_timer(1.2).timeout.connect(_gift_when_free)

# 0.0.9.36 (#364) : le cadeau attend la fin de la caresse (la main revenue). 0.1.1.2 (#415) : et que le menu soit fermé.
func _gift_when_free() -> void:
	if menu_open or animal_gesture.active():
		get_tree().create_timer(0.25).timeout.connect(_gift_when_free)
	else:
		open_gift()

func open_gift() -> void:
	if gift_open or death_open or not is_instance_valid(player):
		return
	if inventory_open:
		close_inventory(false)
	if crafting_open:
		close_crafting(false)
	if notebook_open:
		close_notebook(false)
	if brush_open:
		close_brush_menu()
	if not is_instance_valid(gift_ui):
		gift_ui = GiftUI.new()
		gift_ui.setup(text_scale)
		add_child(gift_ui)
		gift_ui.picked.connect(func(id: String, amount: int) -> void:
			receive_gift(id, amount)
			close_gift())
		gift_ui.closed.connect(close_gift)
	gift_open = true
	if player.has_method("release_controls"):
		player.release_controls()
	_show_aim(false)
	gift_ui.open()
	play_sound("brioche_mrrp", player.global_position, -8.0)

func close_gift() -> void:
	if not gift_open:
		return
	gift_open = false
	if is_instance_valid(gift_ui):
		gift_ui.close()
	_show_aim(true)
	take_mouse()

# Le cadeau choisi : « amount » (0.0.9.14, #357 : choisi de 1 à GIFT_MAX ; avant : toujours GIFT_MAX), rangés où ils
# tiennent ; GIFT_GROUND de plus au sol au plus. Rend le nombre reçu.
func receive_gift(id: String, amount: int = GIFT_MAX) -> int:
	amount = clampi(amount, 1, GIFT_MAX)
	var model := Inventory.catalog_item(id)
	if not Inventory.ITEMS.has(str(model.get("objet", ""))):
		return 0
	var value := {"objet": model.objet}
	if Inventory.is_object(model):
		var pile := []
		for unit in range(amount):
			pile.append(Inventory.traits(model))
		value.pile = pile
	else:
		value.nombre = amount
	var added := inventory.add(value)
	var dropped := 0
	if is_instance_valid(ground) and is_instance_valid(player):
		var near := player.global_position - player.global_transform.basis.z * 0.8
		for unit in Inventory.units(value).slice(added, added + GIFT_GROUND):
			ground.drop(unit, player.camera.global_position - player.global_transform.basis.z * 0.3, near, _rest_height, 0.15)
			dropped += 1
		objects_dirty = objects_dirty or dropped > 0
	gift_at = Time.get_unix_time_from_system()
	inventory_unsaved = true
	inventory.changed.emit()
	if is_instance_valid(player):
		_glimmers(player.global_position + Vector3.UP * 1.0, Color(1.0, 0.82, 0.38), 0.8)
	show_choice("Cadeau de Nekoshi : %d × %s%s" % [added + dropped, Inventory.item_name(model), " (%d au sol)" % dropped if dropped > 0 else ""])
	return added + dropped

# Sauvegarde (joueur.json « brioche ») : tapes, éclairs, dernier cadeau (« cadeau_reel » : heure réelle, 0.0.9.34 ; avant :
# « cadeau_a », en minutes de jeu, plus lu).
func brioche_save() -> Dictionary:
	return {"tapes": celeste_taps, "tapes_a": celeste_tap_at, "eclairs": celeste_bolts, "eclair_a": celeste_bolt_at, "cadeau_reel": gift_at}

func brioche_load(saved: Variant) -> void:
	if not saved is Dictionary:
		return
	celeste_taps = int(saved.get("tapes", 0))
	celeste_tap_at = float(saved.get("tapes_a", -100000.0))
	celeste_bolts = int(saved.get("eclairs", 0))
	celeste_bolt_at = float(saved.get("eclair_a", -100000.0))
	gift_at = float(saved.get("cadeau_reel", 0.0))

# --- 0.0.9.10 (#329) : la pelote agitée devant Brioche ---
# La pelote en main (pelote.gd Dangle dit où elle est et à quelle vitesse elle bouge) : agitée (PELOTE_SPEED) à moins de
# PLAY_REACH de Brioche, il joue (animals.gd play). Vérifié toutes les PELOTE_EVERY s (léger).
const PELOTE_SPEED := 0.9
const PELOTE_EVERY := 0.3
var _pelote_wait := 0.0

func _update_pelote(delta: float) -> void:
	_pelote_wait -= delta
	if _pelote_wait > 0.0:
		return
	_pelote_wait = PELOTE_EVERY
	if animals == null or Pelote.ball_at == Vector3.INF or Pelote.ball_speed < PELOTE_SPEED or str(inventory.held().get("objet", "")) != "pelote":
		return
	# 0.0.9.34 (#380) : le plus proche de ceux qui jouent (Nekoshi, un écureuil, un renard).
	var found: Array = animals.player_near(Pelote.ball_at, Animals.PLAY_REACH * animals.come_share)
	if found.is_empty():
		return
	# 0.1.4.1 (#528) : « Ils viennent vers toi » au-dessus de 100 % : il vient d'abord assez près.
	if found[0].position.distance_to(Pelote.ball_at) > Animals.PLAY_REACH:
		animals.lure(found[0], found[1])
		return
	animals.play(found[0], found[1], Pelote.ball_at)

# --- 0.0.9.34 (#380, choix de l'utilisateur) : la balle de fibres lancée ---
# En main (mode Poser), clic droit : elle part ; maintenu, l'anneau se remplit et elle va plus loin (au plus fort en
# BALL_FULL s). Elle vole, rebondit, roule (thrown_ball.gd), puis redevient un objet posé (R : la ramasser). Les animaux qui
# jouent courent après (animals.gd, « La balle de fibres ») : la dernière lancée est « en jeu » ; celle qu'un animal tient
# est dessinée dans sa gueule ou entre ses pattes. Une balle en l'air ou tenue est toujours enregistrée, posée là où elle est.
const ThrownBall = preload("res://scripts/animals/thrown_ball.gd")
const BALL_SPEED_MIN := 3.5
const BALL_SPEED_MAX := 15.0
# Un peu vers le haut : lancée droit devant, elle fait un arc.
const BALL_LIFT := 0.22
const BALL_CHECK := 0.3
var flying_balls: Array = []
# La balle qu'un animal tient : {"value", "animal", "family", "node", "offset"} ; {} : aucune.
var carried_ball := {}
# La balle en l'air avec laquelle les animaux jouent (la dernière lancée).
var _ball_in_play: Node3D
var _ball_check := 0.0

func holds_ball() -> bool:
	return str(inventory.held().get("objet", "")) == BALL_ITEM

func throw_ball(power: float) -> bool:
	if not is_instance_valid(player) or not is_instance_valid(ground):
		return false
	var ball := inventory.pop_held()
	if ball.get("objet", "") != BALL_ITEM:
		return false
	inventory_unsaved = true
	var basis: Basis = player.camera.global_basis
	var forward := -basis.z
	var eye: Vector3 = player.camera.global_position
	var start := eye + forward * 0.45 + basis.x * 0.16 - basis.y * 0.06
	# Un mur tout contre soi : elle part de l'œil, pas de l'autre côté.
	var query := PhysicsRayQueryParameters3D.create(eye, start + forward * ThrownBall.RADIUS)
	query.exclude = [player.get_rid()]
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		start = eye
	var way := (forward + Vector3.UP * BALL_LIFT).normalized()
	var flight := _launch_ball(ball, start, way * lerpf(BALL_SPEED_MIN, BALL_SPEED_MAX, power) + player.velocity * 0.5)
	if animals != null:
		animals.ball_thrown(flight.at)
	_ball_in_play = flight
	if is_instance_valid(player.hand_view):
		player.hand_view.clock.let_go()
		player.hand_view.strike("lancer_epieu", 0.0)
	play_sound("lancer", start, -10.0 + 5.0 * power)
	notebook_mark("balle")
	return true

func _launch_ball(value: Dictionary, from: Vector3, speed: Vector3) -> Node3D:
	var flight: Node3D = ThrownBall.new()
	flight.name = "BalleLancee"
	add_child(flight)
	flight.water_at = water_surface
	flight.floor_of = ball_floor
	flight.walls = terrain.walls
	flight.launch(value, from, speed, [player.get_rid()] if is_instance_valid(player) else [])
	flight.landed.connect(_ball_landed)
	flight.bounced.connect(_ball_bounced)
	flying_balls.append(flight)
	objects_dirty = true
	return flight

func _ball_bounced(at: Vector3, strength: float) -> void:
	if strength > 0.6:
		play_sound("feuilles", at, clampf(-22.0 + strength * 3.0, -20.0, -8.0))

# La hauteur du sol là où il n'a pas (encore) de collision ; -INF : il en a une.
func ball_floor(spot: Vector2) -> float:
	# 0.1.2.2 (#427) : les 50 cm du bord d'une zone sont dessinés par sa voisine : si elle n'a pas encore de collision, le sol
	# manque là (la balle y tombait).
	var low := Vector2i(floori((spot.x - SmoothTerrain.STEP) / SmoothTerrain.ZONE_SIZE), floori((spot.y - SmoothTerrain.STEP) / SmoothTerrain.ZONE_SIZE))
	var high := Vector2i(floori((spot.x + SmoothTerrain.STEP) / SmoothTerrain.ZONE_SIZE), floori((spot.y + SmoothTerrain.STEP) / SmoothTerrain.ZONE_SIZE))
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			var zones: Dictionary = column_zones.get(Vector2i(x, z), {})
			if zones.is_empty() or zones.keys().any(func(zone: Vector3i) -> bool: return pending_collisions.has(zone)):
				return terrain.floor_at(spot.x, spot.y)
	return -INF

func _ball_landed(flight: Node3D, value: Dictionary, at: Vector3, floating: bool) -> void:
	flying_balls.erase(flight)
	if not is_instance_valid(ground):
		return
	if floating or flight.rolling:
		ground.add_at(value, at)
	else:
		# Encore en l'air au bout du temps : posée au sol dessous.
		at = ground.entries[ground.drop(value, at, at, _float_height, 0.0)].position
	objects_dirty = true
	if flight == _ball_in_play:
		_ball_in_play = null
		if animals != null and animals.ball_at != Vector3.INF:
			animals.ball_at = at
			animals.ball_moving = false

# La balle posée la plus proche de « at » (à moins de 40 cm) : son rang dans les objets au sol, ou -1.
func _ball_lying_at(at: Vector3) -> int:
	var best := -1
	var best_gap := 0.4
	for index in range(ground.entries.size()):
		if str(ground.entries[index].item.get("objet", "")) == BALL_ITEM:
			var gap: float = (ground.entries[index].position as Vector3).distance_to(at)
			if gap < best_gap:
				best = index
				best_gap = gap
	return best

# Un animal attrape la balle : au sol, ou encore en train de rouler ; faux si elle n'est plus là.
func animal_takes_ball(animal, family) -> bool:
	if not is_instance_valid(ground) or not carried_ball.is_empty():
		return false
	var value := {}
	var at: Vector3 = animals.ball_at
	if is_instance_valid(_ball_in_play) and not _ball_in_play.done:
		value = _ball_in_play.value
		_ball_in_play.done = true
		flying_balls.erase(_ball_in_play)
		_ball_in_play.queue_free()
		_ball_in_play = null
	else:
		var index := _ball_lying_at(at)
		if index < 0:
			return false
		value = (ground.entries[index].item as Dictionary).duplicate(true)
		ground.remove(index)
	var node := MeshInstance3D.new()
	node.name = "BalleTenue"
	node.mesh = Pelote.toy_mesh()
	node.material_override = Pelote.material()
	add_child(node)
	node.global_position = at
	carried_ball = {"value": value, "animal": animal, "family": family, "node": node, "offset": at - animal.position}
	objects_dirty = true
	return true

# Il la lâche (push nul : posée devant lui) ou la pousse d'un coup de patte.
func animal_drops_ball(_animal, _family, at: Vector3, push: Vector3) -> void:
	if carried_ball.is_empty():
		return
	var value: Dictionary = carried_ball.value
	if is_instance_valid(carried_ball.node):
		at = at.lerp(carried_ball.node.global_position, 0.5) if push == Vector3.ZERO else at
		carried_ball.node.queue_free()
	carried_ball = {}
	if push == Vector3.ZERO:
		var index: int = ground.drop(value, at, at, _float_height, 0.0) if is_instance_valid(ground) else -1
		if index >= 0 and animals != null and animals.ball_at != Vector3.INF:
			animals.ball_at = ground.entries[index].position
		objects_dirty = true
		return
	_ball_in_play = _launch_ball(value, at, push)

func _on_ball_brought(_animal, family) -> void:
	show_choice("%s vous rapporte la balle !" % str(family.info.name))

# À chaque image : la balle tenue suit l'animal ; celle qui vole dit aux animaux où elle est ; posée, y est-elle encore ?
func _update_ball(delta: float) -> void:
	if animals == null:
		return
	if not carried_ball.is_empty() and is_instance_valid(carried_ball.node):
		var animal = carried_ball.animal
		var want: Vector3
		if animal.state == AnimalSpecies.PLAY:
			want = animals.paws_of(animal, carried_ball.family) + Vector3.UP * ThrownBall.RADIUS
		elif animals.view != null:
			want = animals.view.mouth_of(animal, carried_ball.family)
		else:
			want = animals.paws_of(animal, carried_ball.family) + Vector3.UP * 0.15
		var offset: Vector3 = (carried_ball.offset as Vector3).lerp(want - animal.position, minf(delta * 12.0, 1.0))
		carried_ball.offset = offset
		carried_ball.node.global_position = animal.position + offset
		return
	if animals.ball_at == Vector3.INF:
		return
	if is_instance_valid(_ball_in_play) and not _ball_in_play.done:
		animals.ball_at = _ball_in_play.at
		animals.ball_moving = true
		return
	_ball_check -= delta
	if _ball_check <= 0.0:
		_ball_check = BALL_CHECK
		if is_instance_valid(ground) and _ball_lying_at(animals.ball_at) < 0:
			animals.ball_lost()

# Les balles en l'air ou tenues par un animal, enregistrées comme si elles étaient posées là (objets.json).
func balls_to_array() -> Array:
	var kept := []
	for flight: Node3D in flying_balls:
		if is_instance_valid(flight) and not flight.done:
			kept.append([flight.value, flight.at])
	if not carried_ball.is_empty():
		kept.append([carried_ball.value, carried_ball.animal.position + Vector3.UP * ThrownBall.RADIUS])
	return kept.map(func(entry: Array) -> Dictionary: return {"objet": Inventory._saved(entry[0]), "position": [entry[1].x, entry[1].y, entry[1].z]})

# --- 0.0.9.11 (#189) : les cachettes des écureuils ---
# Une cachette visée (au sol : un petit monticule de terre remuée ; dans le tronc : la loge où ils vivent), à portée de
# main ; {} sinon. R (ou la molette) : ses noisettes ; ce qui ne tient pas dans les mains et les poches tombe au sol.
func aimed_cache(hit: Dictionary) -> Dictionary:
	if animals == null or not is_instance_valid(player) or player.camera == null:
		return {}
	var from: Vector3 = player.camera.global_position
	var reach: float = player.break_reach
	if not hit.is_empty() and hit.get("position") is Vector3:
		reach = minf(reach, from.distance_to(hit.position) + 0.25)
	return animals.cache_on_ray(from, -player.camera.global_transform.basis.z, reach)

func _take_cache(cache: Dictionary) -> bool:
	var nuts := int(cache.nuts)
	var pile: Array = []
	for unit in range(nuts):
		pile.append(Inventory.traits({"objet": "noisette"}))
	var value := {"objet": "noisette", "pile": pile}
	var result := inventory.add_to_selected(value)
	var added := int(result.added)
	var dropped := 0
	if added < nuts and is_instance_valid(ground):
		var at: Vector3 = (cache.at as Vector3) + Vector3.UP * 0.15
		for unit in Inventory.units(value).slice(added):
			ground.drop(unit, at, at + Vector3(randf_range(-0.2, 0.2), 0.0, randf_range(-0.2, 0.2)), _rest_height, 0.1)
			dropped += 1
		objects_dirty = objects_dirty or dropped > 0
	animals.take_cache(cache)
	inventory_unsaved = true
	inventory.changed.emit()
	notebook_mark("cachette")
	show_choice("Cachette d'écureuil : %d noisettes%s" % [nuts, " (%d au sol)" % dropped if dropped > 0 else ""])
	_grab_gesture({"objet": "feuilles"}, cache.at)
	return true

# Animal visé (son nom s'affiche) : devant ce que touche le regard, à portée de main ; {} sinon. 0.1.4.1 (#528) : aussi plus loin que « Toucher ».
func aimed_animal(hit: Dictionary) -> Dictionary:
	return _animal_ahead(hit, maxf(player.break_reach, animal_touch)) if is_instance_valid(player) else {}

# 0.1.4.1 (#528) : celui qu'on peut frapper, caresser ou nourrir (« Toucher »).
func touched_animal(hit: Dictionary) -> Dictionary:
	return _animal_ahead(hit, animal_touch)

# hit : ce que touche le regard, jusqu'à la portée du joueur ; plus loin, il faut regarder encore (jamais à travers le sol ou un arbre).
func _animal_ahead(hit: Dictionary, reach: float) -> Dictionary:
	if animals == null or not is_instance_valid(player) or player.camera == null:
		return {}
	if hit.is_empty() and reach > maxf(player.break_reach, player.place_reach):
		hit = player.get_target(reach)
	var from: Vector3 = player.camera.global_position
	if not hit.is_empty() and hit.get("position") is Vector3:
		reach = minf(reach, from.distance_to(hit.position))
	return animals.animal_on_ray(from, -player.camera.global_transform.basis.z, reach)

func animals_text() -> String:
	return animals.info_text() if animals != null else "Animaux : aucun dans ce monde."
