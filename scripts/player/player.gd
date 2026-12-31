extends CharacterBody3D

# 0.0.4.15 : une vitesse a changé (↑ ↓, ⌫) ; 0.0.9.31 : l'application met à jour les barres d'Attributs (speed_values).
signal speeds_changed
# 0.0.8 (#171) : posé au sol après une chute ; hauteur (m) depuis le plus haut point en l'air, hauteur d'eau à l'arrivée.
signal landed(height: float, water: float)
# 0.0.8.67 : le moment exact de l'impact d'un coup (hache, pioche, creuser, casser…) : « clip » (son nom dans
# character_animations.gd), « side » (la main : G ou D). Les sons s'y caleront.
signal gesture_impact(clip: String, side: String)
# 0.0.8.69 : un pied se pose (pour le son des pas ; running : en courant), et le moment où l'on saute.
signal stepped(running_now: bool)
signal jump_started

const ActionTiming = preload("res://scripts/player/action_timing.gd")
const Mouse = preload("res://scripts/player/mouse.gd")

const SPEED := 5.5
const JUMP_SPEED := 8.4
const JUMP_GRAVITY := 14.0
const SENSITIVITY := 0.0025
# Sensibilité réglée (Paramètres généraux → Souris), 100 % = SENSITIVITY.
var sensitivity := SENSITIVITY
const REACH := 5.0
# Portées réglables (Attributs → Blocs, 0.0.3.13) ; REACH reste la portée par défaut.
var break_reach := REACH
var place_reach := REACH

var actions := ActionTiming.new()
var camera: Camera3D
# Local to the character: quicker flight while retaining the jump height.
var gravity: float = JUMP_GRAVITY
var jump_height := JUMP_SPEED * JUMP_SPEED / (2.0 * JUMP_GRAVITY)
var jump_speed := JUMP_SPEED
var rise_gravity := JUMP_GRAVITY
# Vitesses de marche réglables (Paramètres → Attributs → Marche).
var walk_forward := SPEED
var walk_side := SPEED
var walk_back := SPEED
# Se baisser (0.0.3.15) : touche de Contrôles maintenue ; vitesses et gravité dans Attributs.
const CROUCH_SPEED := 1.5
const CROUCH_GRAVITY := 28.0
const EYE_HEIGHT := 1.62
const CROUCH_DROP := 0.32
# 0.0.9.25 (#367, choix de l'utilisateur) : baissé, Maj + Y + ↓ descend encore les yeux (jusqu'à CROUCH_EXTRA_MAX de
# plus, CROUCH_EXTRA_SPEED m/s), Maj + Y + ↑ les remonte : pour bien voir Brioche de près. Oublié en se relevant.
const CROUCH_EXTRA_MAX := 0.75
const CROUCH_EXTRA_SPEED := 0.8
var crouch_extra := 0.0
# Hauteur des yeux réglable (Attributs → Vue, 0.0.3.17) ; baissé : un peu plus bas.
var eye_height := EYE_HEIGHT
var crouching := false
var crouch_toggle := false
var crouch_latched := false
# Personnage choisi (Paramètres → Personnage, 0.0.3.16) ; corps visible en regardant en bas (0.0.3.26).
var character := "boy14"
var skin := "light"
const CharacterPreview = preload("res://scripts/player/character_preview.gd")
const CharacterModel = preload("res://scripts/player/character_model.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const FirstPersonHand = preload("res://scripts/player/first_person_hand.gd")
const MenuImages = preload("res://scripts/menus/menu_images.gd")
# Part de la hauteur d'un humain gardée sous le cou ; recul du corps derrière la caméra (m).
# 0.0.8.51 : couche de la copie du corps pour l'ombre (vue par le soleil, pas par la torche tenue).
const BODY_SHADOW_LAYER := 1 << 18
const BODY_NECK := 0.52
const BODY_BACK := 0.3
const BODY_SHADER := "shader_type spatial;
render_mode cull_disabled;
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, hint_default_white;
uniform float roughness = 0.8;
uniform vec3 emission = vec3(0.0);
uniform mat4 to_body;
uniform float neck = 100.0;
varying float body_y;
void vertex() {
	body_y = (to_body * vec4(VERTEX, 1.0)).y;
}
void fragment() {
	if (body_y > neck) {
		discard;
	}
	ALBEDO = albedo.rgb * texture(albedo_texture, UV).rgb;
	ROUGHNESS = roughness;
	EMISSION = emission;
}"
# 0.0.8.58 : corps de la première personne (sans tête ni bras, pièces fermées : cull_back) : sa couleur × son ombrage doux
# (couleurs des sommets, calculées dans Blender : corps_premiere_personne.py).
const BODY_1P_SHADER := "shader_type spatial;
render_mode cull_back;
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, hint_default_white;
uniform float roughness = 0.8;
uniform vec3 emission = vec3(0.0);
void fragment() {
	ALBEDO = albedo.rgb * texture(albedo_texture, UV).rgb * COLOR.rgb;
	ROUGHNESS = roughness;
	EMISSION = emission;
}"
var body: Node3D
var body_shadow: Node3D
var body_key := ""
var body_shader: Shader
var body_1p_shader: Shader
var crouch_forward := CROUCH_SPEED
var crouch_side := CROUCH_SPEED
var crouch_back := CROUCH_SPEED
var crouch_gravity := CROUCH_GRAVITY
# Courir (0.0.3.24) : touche de Contrôles (mode dans Contrôles, 0.0.3.25) ; vitesses dans Attributs → Courir.
const RUN_SPEED := 8.5
var running := false
# Mode pour courir (0.0.3.25) : "hold" (Maintenir), "latch" (Maintenir conditionnel), "toggle" (Basculer).
var run_mode := "hold"
var run_latched := false
var run_forward := RUN_SPEED
var run_side := RUN_SPEED
var run_back := RUN_SPEED
# Plus vite / Moins vite (0.0.4.3, ↑ ↓) : rapidité du changement, en part de la valeur par défaut par seconde.
# 0.0.9.31 (#384) : plus de multiplicateurs à part (speed_scale, walk_scale… et leurs limites speed_min / speed_max) :
# les touches changent les barres d'Attributs elles-mêmes (SPEED_TARGETS, update_speed).
var speed_up_rate := 0.4
var speed_down_rate := 0.4
var break_base := 0.3
var place_base := 0.3
# Touches qui font d'un clic un réglage de vitesse (Controls.click_modifiers, donné par l'application) ;
# 0.0.4.7 : déplacements bloqués pendant un réglage (Controls.blocked_moves, ex. A avec ↑).
const Controls = preload("res://scripts/menus/controls.gd")
var click_modifiers: Array = Controls.click_modifiers(Controls.defaults())
var move_blocks: Dictionary = Controls.blocked_moves(Controls.defaults())
# 0.0.5.10 : touches qui, tenues, font de la molette un réglage (taille du geste) : pas de changement de matière.
var wheel_modifiers: Array = Controls.wheel_modifiers(Controls.defaults())
# Voler (0.0.4.5) : touche Voler (Espace deux fois) pour commencer ou arrêter ; sans gravité, Sauter monte,
# Se baisser descend. Vitesses dans Attributs → Voler ; ↑ ↓ les changent aussi.
const FLY_SPEED := 10.0
const FLY_VERTICAL := 7.0
# Plafond du vol (m au-dessus du sol plat).
const FLY_CEILING := 60.0
# 0.1.1.3 (#289) : moitié moins haut dans le monde de test (world.gd).
var fly_ceiling := FLY_CEILING
var flying := false
# 0.0.8.89 (#291, demande de l'utilisateur) : recul quand on a mal : la distance qui reste (m) et sa direction (à plat).
const KNOCK_SPEED := 2.0
var knock_left := 0.0
var knock_dir := Vector3.ZERO

func knock_back(direction: Vector3, distance: float) -> void:
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.length() < 0.001 or distance <= 0.0 or flying or swimming:
		return
	knock_dir = flat.normalized()
	knock_left = distance
var fly_forward := FLY_SPEED
var fly_side := FLY_SPEED
var fly_back := FLY_SPEED
# Voler vite (0.0.4.8) : touche Courir en vol ; ↑ + Ctrl (0.0.9.1 : avant R) change aussi ses barres.
const FLY_RUN_SPEED := 15.0
var fly_run_forward := FLY_RUN_SPEED
var fly_run_side := FLY_RUN_SPEED
var fly_run_back := FLY_RUN_SPEED
# Vues (0.0.4.9, #85 ; F2 depuis 0.0.9.61, #416, avant F4) : F2 passe de la première personne à la vue de derrière, puis de devant.
# La caméra des yeux (camera) vise toujours ; view_camera, rattachée aux yeux, montre les deux autres
# vues à VIEW_DISTANCE, rapprochée si un bloc est entre les deux. Corps entier visible hors première personne.
const VIEWS := ["first", "back", "front"]
const VIEW_NAMES := {"first": "Première personne", "back": "Vue de derrière", "front": "Vue de devant"}
const VIEW_DISTANCE := 4.0
var view := "first"
var view_camera: Camera3D
var fly_up := FLY_VERTICAL
var fly_down := FLY_VERTICAL
var input_ready_frame := -1
# 0.0.7.2 : valeur de l'objet en main (case choisie de la barre d'objets, world.apply_held) : matière à poser,
# world.PICKAXE, ou -1 (main vide).
var selected_type := -1:
	set(value):
		selected_type = value
		if is_instance_valid(world):
			_update_pickaxe()
var world: Node3D
# 0.0.5.9 : pinceau du clic droit (0 poser, 1 aplanir, 2 lisser ; B + T) et taille du geste
# (0 : 1/8, 1 : 1/4, 2 : 1/2 bloc ; B + molette). Un texte en bas les rappelle au changement seulement.
var brush := 0
# 0.1.2.6 (#370) : ce que fait le clic gauche : le pinceau du joueur (brush.gd, Alt + B), et son geste du moment (« cible » : ce
# qu'on vise, world.aim_target) : refait hors clic (update_gesture), figé du début du clic au relâchement.
const Brush = preload("res://scripts/player/brush.gd")
var gestures := Brush.new()
var gesture: Dictionary = fixed_gesture(Brush.DIG)
# La taille du clic droit ; l'écrire règle aussi le pavé du clic gauche, sauf depuis le panneau (il règle chacun à part).
var brush_size := 0:
	set(value):
		brush_size = value
		gestures.right.simple = clampi(value, 0, 2)
		if not (is_instance_valid(world) and world.get("brush_open") == true):
			gestures.set_box(Brush.CUBE_STEPS[clampi(value, 0, 2)])
# Le mode du geste (Brush.DIG à Brush.STRIKE). L'écrire le fixe, comme avant le pinceau (essais) ; -1 : de nouveau le pinceau.
var left_mode: int:
	get:
		return gesture.mode
	set(value):
		_fixed_mode = value
		if value >= 0:
			gesture = fixed_gesture(value)
		else:
			update_gesture(true)
var _fixed_mode := -1

# Ce que faisait chaque mode d'avant le pinceau, dans les mots de brush.gd (resolve).
static func fixed_gesture(mode: int) -> Dictionary:
	return {"mode": mode, "court": mode == Brush.TAKE, "entier": mode != Brush.TAKE, "matiere": true, "garder": mode != Brush.PULL, "frappe": mode != Brush.PULL, "cible": ""}

const QUICK_CLICK := 0.25
const TEMPS_EVERY := 5.0
var _break_pressed_at := 0
var wait_jump_release := false

func _ready() -> void:
	world = get_parent()
	# 0.1.2.6 (#370) : un réglage du pinceau change : le geste est refait à la prochaine image, et sera enregistré.
	gestures.changed.connect(func() -> void:
		_gesture_key = []
		_brushes_unsaved = true
		if not _zone.is_empty() and _brush_settings() != _zone_settings:
			if frozen.is_empty():
				forget_corners()
			else:
				_refreeze())
	# 0.1.3.11 : les pinceaux temporaires s'en vont après un moment sans servir ; en pause, le temps ne passe pas.
	var spending := Timer.new()
	spending.wait_time = TEMPS_EVERY
	spending.autostart = true
	spending.timeout.connect(func() -> void: gestures.spend(TEMPS_EVERY))
	add_child(spending)
	gestures.left_out.connect(func(names: Array) -> void:
		world._notify("Liste des pinceaux pleine : « %s » %s." % [" », « ".join(names), "n'y entre pas, il reste en main" if names.size() == 1 else "n'y entrent pas, un seul reste en main"]))
	# 0.0.7.6 (demande de l'utilisateur) : petites pentes plus faciles à monter (avant : 45°, défaut de Godot),
	# sans tout grimper ; un peu d'accroche au sol pour ne pas décoller dans les descentes.
	floor_max_angle = deg_to_rad(MAX_SLOPE_DEGREES)
	floor_snap_length = 0.25
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.8
	var collision := CollisionShape3D.new()
	collision.shape = capsule
	collision.position.y = 0.9
	add_child(collision)
	camera = Camera3D.new()
	camera.position.y = EYE_HEIGHT
	camera.fov = DEFAULT_FOV
	camera.rotation.x = -0.12
	camera.current = true
	add_child(camera)
	view_camera = Camera3D.new()
	view_camera.name = "ViewCamera"
	camera.add_child(view_camera)
	_make_pickaxe()
	# 0.0.7.6 : main à la première personne, qui tient l'objet choisi (first_person_hand.gd). 0.0.7.10 : l'autre main, la
	# même en miroir. 0.0.8.57 (décision de l'utilisateur) : c'est la main gauche (hand_view) qui prend l'objet choisi et
	# fait les gestes ; la main droite (right_hand_view) porte ce qui est dans les cases « main ».
	hand_view = FirstPersonHand.new()
	camera.add_child(hand_view)
	hand_view.setup(skin, Callable(world, "_kind_material") if world.has_method("_kind_material") else Callable(), true)
	hand_view.active = true
	right_hand_view = FirstPersonHand.new()
	camera.add_child(right_hand_view)
	right_hand_view.setup(skin, Callable(world, "_kind_material") if world.has_method("_kind_material") else Callable())
	# 0.0.8.54 : leurs gestes, le corps les fait aussi (vu de dos, de face, son ombre).
	hand_view.gestured.connect(func(name: String) -> void: _body_gesture(name, "G"))
	right_hand_view.gestured.connect(func(name: String) -> void: _body_gesture(name, "D"))
	# 0.0.8.67 : les coups : la main droite aide la gauche quand elle est libre (coup à deux mains), la pioche de fer du
	# Créatif suit le même mouvement, et le moment de l'impact est annoncé (gesture_impact).
	right_hand_view.leader = hand_view
	hand_view.extra = pickaxe
	hand_view.extra_rest = pickaxe.transform
	hand_view.impact.connect(func(clip: String) -> void: gesture_impact.emit(clip, "G"))
	set_fov(camera.fov)
	# Capture only after the player explicitly clicks in the game.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _input(event: InputEvent) -> void:
	# Release must be observed even if a Control consumes the event.
	# Casser / Poser : touche ou bouton choisi dans Paramètres → Contrôles (0.0.3.12).
	if event.is_action_released("place_block"):
		# 0.0.8.74 : plus de pose suivante : la main revient.
		if is_instance_valid(hand_view):
			hand_view.clock.release()
		actions.stop_placing()
		# 0.0.8 (#204) : un fruit en main, clic court : posé ; maintenu : mangé (world.step_eat).
		if is_instance_valid(world) and world.has_method("eat_release") and not under_menu():
			world.eat_release(get_target())
	if event.is_action_released(CORNER_CANCEL if picking_right else CORNER_DRAG):
		release_corner()
	if event.is_action_released("break_block"):
		actions.stop_breaking()
		# 0.0.8.67 : pas de coup suivant : l'outil relevé revient au repos.
		if is_instance_valid(hand_view):
			hand_view.clock.release()
		# 0.0.7.17 : « Casser / Récupérer des objets » : un clic court ramasse l'objet visé (comme R).
		# 0.1.2.6 (#370) : selon le pinceau (« court ») : aussi un caillou ou un bois au sol, que le clic maintenu casse.
		if _break_pressed_at > 0 and Time.get_ticks_msec() - _break_pressed_at < QUICK_CLICK * 1000.0 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not under_menu():
			quick_click()
		_break_pressed_at = 0

func quick_click() -> bool:
	if not gesture.court or not is_instance_valid(world) or not world.has_method("pick_up"):
		return false
	_gesture_key = []
	return world.pick_up(get_target()) if gesture.garder else world.drop_aimed(get_target())

func _unhandled_input(event: InputEvent) -> void:
	if Engine.get_process_frames() <= input_ready_frame:
		return
	# 0.1.1.2 (#415) : sous un menu, même si la partie continue : ni touche, ni molette, ni clic (qui reprendrait la souris).
	if under_menu():
		return
	# 0.0.7.2 : inventaire ouvert : ses clics et Échap sont à lui (la souris ne revient pas au jeu).
	if is_instance_valid(world) and (world.get("inventory_open") == true or world.get("death_open") == true or world.get("crafting_open") == true or world.get("notebook_open") == true or world.get("gift_open") == true):
		return
	# 0.1.2.6 (#370) : panneau du pinceau ouvert : ni clic, ni molette ; Alt + B le ferme.
	if is_instance_valid(world) and world.get("brush_open") == true:
		if event.is_action_pressed("brush_next"):
			world.close_brush_menu()
			get_viewport().set_input_as_handled()
		return
	# Changer de vue en combinaison (0.0.5.10, touche modifiable) : arrive comme une action.
	if event is InputEventAction and event.is_action_pressed("change_view"):
		cycle_view()
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			release_controls()
		# 0.0.7.2 : touches 1 à 9 et 0 : cases 1 à 10 de la barre d'objets (avant : 1 à 5, une matière ou la pioche).
		elif slot_key(event) >= 0:
			world.select_slot(slot_key(event))
		elif event.is_action_pressed("change_view", false, true):
			cycle_view()
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# 0.0.4.17 : mouvement réel de la souris (screen_relative), pas agrandi selon la taille de
		# l'affichage : dans un navigateur (affichage plus petit que 1280 px), la vue tournait trop vite.
		turn_view(event.screen_relative * (WEB_MOUSE_FACTOR if OS.has_feature("web") else 1.0))
	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			actions.cancel()
			if event.button_index == MOUSE_BUTTON_LEFT:
				Mouse.take()
			return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	# 0.1.2.6 (#370) : on choisit une zone : ni geste, ni objet ; on marche et on regarde.
	if picking:
		corner_input(event)
		return
	# 0.0.7.3 : Ramasser (R par défaut) : l'objet visé (au sol, ou un petit caillou), main gauche puis droite.
	if event.is_action_pressed("pick_up") and is_instance_valid(world) and world.has_method("pick_up"):
		# 0.0.8.9 : un objet ramassé : R, encore tenu, ne récolte ni n'arrache rien derrière lui.
		if world.pick_up(get_target()):
			world.set("harvest_block", true)
	# 0.0.8.15 (#238) : clic de la molette : l'objet visé dans la main (Créatif : dans la case choisie).
	if event.is_action_pressed("pick_aimed") and is_instance_valid(world) and world.has_method("pick_aimed"):
		world.pick_aimed(get_target())
	# 0.0.7.29 : Jeter (J par défaut) : l'objet en main tombe au sol devant soi. 0.0.7.30 : aussi en Créatif ; Ctrl + J :
	# tout le tas ; Supprimer (D + E, Créatif) : rien ne tombe (0.0.7.31 : tout le tas).
	if event.is_action_pressed("throw") and is_instance_valid(world) and world.has_method("throw_held"):
		# 0.0.9.1 (#332) : Courir est sur Ctrl : en pleine course, Ctrl + J ne jette qu'un objet (pas tout le tas).
		world.throw_held(Controls.throw_all(event) and not running_now())
	# 0.0.8.35 (#252) : M + R : un point de repère là où l'on est.
	# 0.0.8.41 : O + V : ouvrir le sac posé au sol qu'on vise.
	if event.is_action_pressed("open_bag") and is_instance_valid(world) and world.has_method("open_aimed_bag"):
		if not world.open_aimed_bag(get_target()):
			world._notify("Visez un sac en filet posé au sol pour l'ouvrir (O + V).")
	# 0.0.9.9 (#335) : O + D : le détecteur d'objets allumé ou éteint.
	if event.is_action_pressed("detector") and is_instance_valid(world) and world.has_method("toggle_detector"):
		world.toggle_detector()
	# 0.0.9.19 (#354) : O + A : la fiche de l'animal visé.
	if event.is_action_pressed("animal_card") and is_instance_valid(world) and world.has_method("toggle_animal_card"):
		world.toggle_animal_card()
	# 0.0.9.40 (#391) : Tab : la boussole des animaux en main montre l'animal suivant (Alt + Tab change de fenêtre : rien).
	if event.is_action_pressed("compass_next") and not Input.is_key_pressed(KEY_ALT) and is_instance_valid(world) and world.has_method("compass_next"):
		world.compass_next()
	if event.is_action_pressed("waypoint") and is_instance_valid(world) and world.has_method("add_waypoint_here"):
		world.add_waypoint_here()
	# 0.0.8.62 (demande de l'utilisateur) : S + E puis la molette : la case où vont les objets récupérés.
	if event.is_action_pressed("choose_destination") and is_instance_valid(world) and world.has_method("begin_destination"):
		world.begin_destination()
	if event.is_action_pressed("delete_item") and is_instance_valid(world) and world.has_method("delete_held"):
		world.delete_held()
	# 0.0.7.31 (demande de l'utilisateur) : Détails (D + T) en jeu : l'inventaire s'ouvre sur les détails de l'objet en main.
	if event.is_action_pressed("show_details") and is_instance_valid(world) and world.has_method("show_held_details"):
		world.show_held_details()
	# Casser, poser, changer de bloc : touches ou boutons de Paramètres → Contrôles.
	# Un clic avec ↑, ↓ ou ⌫ (0.0.4.6) règle la casse ou la pose : il ne casse ni ne pose.
	if event.is_action_pressed("break_block"):
		if not click_modified():
			_break_pressed_at = Time.get_ticks_msec()
			begin_breaking()
	elif event.is_action_pressed("place_block"):
		if not click_modified():
			begin_placement()
	elif event.is_action_pressed("brush_next"):
		# 0.0.7.17 : ouvre le menu des actions ; 0.1.2.6 (#370) : le panneau du pinceau (Alt + B).
		if is_instance_valid(world) and world.has_method("open_action_menu"):
			world.open_action_menu()
		else:
			cycle_brush()
	elif event.is_action_pressed("size_up") or event.is_action_pressed("size_down"):
		cycle_size(1 if event.is_action_pressed("size_up") else -1)
	# 0.1.2.6 (#370) : Alt + molette : Auto, puis les pinceaux favoris, en rond, sans ouvrir le panneau.
	elif event.is_action_pressed("brush_favorite_next") or event.is_action_pressed("brush_favorite_previous"):
		cycle_favorite(1 if event.is_action_pressed("brush_favorite_next") else -1)
	elif (event.is_action_pressed("block_previous") or event.is_action_pressed("block_next")) and wheel_modifiers.any(func(code): return Input.is_physical_key_pressed(code)):
		pass # molette tenue avec B (taille du geste) ou Alt (pinceaux favoris) : la case ne change pas
	elif event.is_action_pressed("block_previous"):
		cycle_block(-1)
	elif event.is_action_pressed("block_next"):
		cycle_block(1)

# 0.0.4.19 : dans un navigateur, les déplacements de la souris arrivent bien plus grands (verrouillage du
# pointeur, écrans à haute densité) : la vue tournait encore trop vite. Réduits pour le Web seulement.
const WEB_MOUSE_FACTOR := 0.4

# 0.0.9.36 (#364, demande de l'utilisateur) : un geste avec un animal (animal_gesture.gd) : la vue se baisse un peu
# (gesture_drop, m) et s'avance (gesture_lean) ; elle suit doucement l'animal, sauf si la souris bouge.
const EYES_DEAD := deg_to_rad(5.0)
const EYES_MOUSE_WAIT := 600
var gesture_drop := 0.0
var gesture_lean := 0.0
var _mouse_at := -100000

func eyes_follow(at: Vector3, delta: float) -> void:
	if Time.get_ticks_msec() - _mouse_at < EYES_MOUSE_WAIT:
		return
	var gap := at - camera.global_position
	var flat := Vector2(gap.x, gap.z).length()
	if flat < 0.12:
		return
	var turn := angle_difference(rotation.y, atan2(-gap.x, -gap.z))
	var lift := clampf(atan2(gap.y, flat), deg_to_rad(-62.0), deg_to_rad(20.0)) - camera.rotation.x
	var share := 1.0 - exp(-4.5 * delta)
	rotate_y(signf(turn) * maxf(absf(turn) - EYES_DEAD, 0.0) * share)
	camera.rotation.x += signf(lift) * maxf(absf(lift) - EYES_DEAD, 0.0) * share

# Rotation de la vue par un déplacement de souris (en pixels de l'écran).
func turn_view(motion: Vector2) -> void:
	_mouse_at = Time.get_ticks_msec()
	rotate_y(-motion.x * sensitivity)
	camera.rotation.x = clampf(camera.rotation.x - motion.y * sensitivity, deg_to_rad(-89.0), deg_to_rad(89.0))

# Case de la barre pour une touche chiffre (1 → 0, …, 9 → 8, 0 → 9) ; -1 pour une autre touche.
static func slot_key(event: InputEventKey) -> int:
	for code in [event.physical_keycode, event.keycode]:
		if code >= KEY_1 and code <= KEY_9:
			return code - KEY_1
		if code == KEY_0:
			return 9
	return -1

# 0.0.7.2 : molette (Case précédente / suivante) : case ouverte suivante de la barre d'objets.
func cycle_block(direction: int) -> void:
	world.cycle_slot(direction)

# Pioche tenue en main, en vue à la première personne, quand elle est choisie.
var pickaxe: Node3D
# 0.0.8.57 : dans la main gauche (en miroir).
const PICKAXE_REST := Vector3(-0.35, -0.45, -0.02)
const PICKAXE_PLACE := Vector3(-0.34, -0.32, -0.6)
# 0.0.8.7 (demande de l'utilisateur) : champ de vision par défaut 60° (avant 75° : tout paraissait plus petit et plus
# loin qu'en vrai). Les mains et la pioche se placent selon lui (set_fov).
const DEFAULT_FOV := 60.0

func _make_pickaxe() -> void:
	pickaxe = Node3D.new()
	pickaxe.name = "Pickaxe"
	pickaxe.position = PICKAXE_PLACE
	pickaxe.rotation = PICKAXE_REST
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#7a5230")
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("#8d9196")
	iron.metallic = 0.6
	iron.roughness = 0.45
	# Manche, douille, puis deux bras de fer qui s'affinent et descendent en pointe de chaque côté.
	var parts := [[Vector3(0.035, 0.55, 0.035), Vector3.ZERO, 0.0, wood], [Vector3(0.07, 0.07, 0.065), Vector3(0, 0.27, 0), 0.0, iron]]
	for side in [-1.0, 1.0]:
		parts.append([Vector3(0.14, 0.05, 0.05), Vector3(side * 0.1, 0.262, 0), side * -0.2, iron])
		parts.append([Vector3(0.1, 0.034, 0.034), Vector3(side * 0.205, 0.228, 0), side * -0.45, iron])
		parts.append([Vector3(0.05, 0.018, 0.018), Vector3(side * 0.262, 0.193, 0), side * -0.7, iron])
	for part in parts:
		var mesh := BoxMesh.new()
		mesh.size = part[0]
		mesh.material = part[3]
		var piece := MeshInstance3D.new()
		piece.mesh = mesh
		piece.position = part[1]
		piece.rotation.z = part[2]
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pickaxe.add_child(piece)
	camera.add_child(pickaxe)
	_update_pickaxe()

# 0.0.8.57 : hand_view : la main gauche (objet choisi, gestes) ; right_hand_view : la main droite.
var hand_view: Node3D
var right_hand_view: Node3D
var _left_item := {}
const PICKAXE_KIND := 3

# 0.0.7.6 : objet montré dans la main qui le prend (world.apply_held).
func show_held(value: Dictionary) -> void:
	if is_instance_valid(hand_view):
		hand_view.show_item(value)
		hand_view.visible = view == "first" and value.get("objet", "") != "pioche"
	if is_instance_valid(right_hand_view):
		right_hand_view.visible = view == "first"

# 0.0.8.21 (#207) : sacs en filet portés : le premier pend à la hanche droite (bretelle sur l'épaule gauche), le
# deuxième à la hanche gauche (0.0.8.57 : l'inverse). Modèle : net_bag.gd (Blender). Ils suivent le corps (vue F2, autres vues).
const NetBag = preload("res://scripts/items/net_bag.gd")
var bag_views: Array = []
# 0.0.8.87 : taille du corps (m) pour laquelle le sac porté est montré à sa vraie taille (les 14 ans).
const BAG_BODY := 1.65

# contents (0.0.8.54, lot C1) : ce que contient chaque sac (ses cases) : on le voit à travers les mailles.
func show_bags(worn: Array, contents: Array = []) -> void:
	while bag_views.size() < 2:
		var made := MeshInstance3D.new()
		made.name = "Sac%d" % (bag_views.size() + 1)
		made.mesh = NetBag.mesh(true)
		made.visible = false
		add_child(made)
		bag_views.append(made)
	var height := 1.4
	# 0.0.8.58 : mesuré sur le corps entier (celui de la première personne n'a pas de tête).
	var whole_body: Node3D = body_shadow if is_instance_valid(body_shadow) else body
	if is_instance_valid(whole_body):
		height = maxf(_body_bounds(whole_body).size.y * whole_body.scale.y, 0.6)
	for which in range(2):
		var shown: bool = which < worn.size() and bool(worn[which])
		var view_node: MeshInstance3D = bag_views[which]
		view_node.visible = shown
		if shown:
			# 0.0.8.57 : le premier sac à la hanche gauche (la main gauche y prend les objets), le deuxième à droite.
			var side := -1.0 if which == 0 else 1.0
			view_node.position = Vector3(side * height * 0.15, height * 0.42, BODY_BACK + 0.02 + body_shift)
			view_node.rotation = Vector3(0.0, PI + side * 0.25, side * 0.08)
			# 0.0.8.87 : le sac (plus grand) suit la taille du personnage : à sa vraie taille pour les 14 ans (BAG_BODY),
			# plus petit pour les 9 ans (il ne traîne pas au sol), un peu plus grand pour les adultes.
			view_node.scale = Vector3.ONE * clampf(height / BAG_BODY, 0.8, 1.1)
		_fill_bag(view_node, contents[which] if shown and which < contents.size() else [])

# 0.0.8.54 (lot C1, demande de l'utilisateur) : les objets dans le sac, vus à travers les mailles : une petite copie de
# chacun (un par case, 4 au plus : léger), à sa vraie taille (un bois long dépasse un peu, raccourci à BAG_STICK m),
# dans le fond du sac. Refait seulement quand le contenu change.
# 0.0.8.87 (demande de l'utilisateur : « faire les sacs plus grands, pour bien voir tout dedans ») : sac 1,4 fois plus
# grand (42 cm de haut porté, generer_sac.py) : places, bois et outils à la même échelle.
const BAG_SPOTS := [Vector3(-0.055, -0.34, 0.015), Vector3(0.065, -0.31, -0.015), Vector3(0.0, -0.22, 0.035), Vector3(0.015, -0.28, -0.05)]
const BAG_STICK := 0.5
# 0.0.8.85 : bas du manche d'un outil rangé dans le sac (repère du sac).
const BAG_TOOL_BOTTOM := -0.39
# 0.0.8.87 (demande de l'utilisateur) : un outil rangé est montré plus petit (75 %) : sa tête dépasse du sac sans gêner.
const BAG_TOOL_SCALE := 0.75
# Le haut d'un outil rangé dépasse de l'ourlet du sac d'au moins 15 cm (sa tête se voit).
const BAG_TOOL_OUT := 0.15

func _fill_bag(view_node: MeshInstance3D, items: Array) -> void:
	var key := str(items)
	if str(view_node.get_meta("contenu", "")) == key:
		return
	view_node.set_meta("contenu", key)
	for child in view_node.get_children():
		child.queue_free()
	var ground: Node = world.ground if is_instance_valid(world) and "ground" in world and is_instance_valid(world.ground) else null
	if ground == null:
		return
	var placed := 0
	for value: Dictionary in items:
		if value.is_empty() or placed >= BAG_SPOTS.size():
			continue
		var shown: Dictionary = value
		if Inventory.ITEMS.get(value.get("objet", ""), {}).get("forme", "") == "bois" and value.has("pile"):
			shown = value.duplicate(true)
			shown.pile[-1].longueur = minf(float(shown.pile[-1].get("longueur", 0.5)), BAG_STICK)
		var item: MeshInstance3D = ground.held_model(shown)
		if item == null:
			continue
		item.position = BAG_SPOTS[placed]
		# 0.0.8.85 (signalé par l'utilisateur : la pioche rangée dans le sac se voyait devant soi, au genou) : un outil
		# était tenu manche en bas sous le sac ; il est debout dans le sac, le manche au fond, la tête qui dépasse en haut.
		# 0.0.8.87 (signalé par l'utilisateur : la pioche dépassait encore du sac, jusqu'au sol) : le modèle d'un outil a
		# son manche le long de +y (tool_models.gd) ; la 0.0.8.85 le couchait le long de z (vers l'arrière). Debout : le
		# modèle tel quel, à peine penché, à BAG_TOOL_SCALE.
		# Un outil court (manche de 60 cm) est remonté : sa tête dépasse toujours d'au moins BAG_TOOL_OUT.
		if Inventory.ITEMS.get(value.get("objet", ""), {}).get("forme", "") in ["outil_brut", "outil_pierre"]:
			item.basis = Basis(Vector3.FORWARD, 0.15 * (placed - 1.5)).scaled(Vector3.ONE * BAG_TOOL_SCALE)
			var handle := float((value.pile[-1] if value.has("pile") and not value.pile.is_empty() else value).get("longueur", 0.8))
			item.position.y = maxf(BAG_TOOL_BOTTOM, BAG_TOOL_OUT - handle * BAG_TOOL_SCALE)
		else:
			item.rotate_object_local(Vector3.FORWARD, 0.6 * (placed - 1.5))
		item.layers = BODY_SHADOW_LAYER
		view_node.add_child(item)
		placed += 1

# 0.0.8.54 (lot C1, #250) : prendre un objet dans une poche ou dans le sac : la main y va et le ramène (à la première
# personne et de dos).
# 0.0.8.59 : stow : où ranger d'abord l'objet qu'elle tenait (« poche », « sac », « main ») ; vide : rien à ranger.
func fetch_item(place: String, stow: String = "") -> void:
	_fetch_place = place
	_stow_place = stow
	if is_instance_valid(hand_view):
		hand_view.fetch(place)

# 0.0.7.10 : ce que tient chaque main (main gauche à gauche de l'écran, main droite à droite). 0.0.8.57 : left_value :
# l'objet choisi (main gauche) ; right_value : ce que porte la main droite.
func show_hands(left_value: Dictionary, right_value: Dictionary, both_hands: bool = false) -> void:
	_left_item = left_value
	_right_item = right_value
	_both_items = both_hands
	# 0.0.9.60 : les deux mains plus près l'une de l'autre sous un feu de camp.
	var spread := FirstPersonHand.FIRE_APART if both_hands and left_value.get("objet", "") == "feu_camp" else 1.0
	if is_instance_valid(right_hand_view):
		right_hand_view.show_item(right_value)
		right_hand_view.set_both(both_hands, spread)
		# 0.0.8.67 : libre, elle aide la main gauche pendant un coup (hache et pioche à deux mains).
		right_hand_view.free_hand = two_hands_free()
	if is_instance_valid(hand_view):
		hand_view.set_both(both_hands, spread)
	show_held(left_value)
	_refresh_body_items()

func _update_pickaxe() -> void:
	if is_instance_valid(pickaxe) and is_instance_valid(world):
		pickaxe.visible = selected_type == world.PICKAXE and view == "first"
	if is_instance_valid(hand_view):
		hand_view.visible = view == "first" and selected_type != PICKAXE_KIND
		# 0.0.8.67 : la pioche de fer du Créatif n'est pas tenue par le modèle de la main : la main droite ne vient pas dessus.
		hand_view.other_allowed = selected_type != PICKAXE_KIND
	if is_instance_valid(right_hand_view):
		right_hand_view.visible = view == "first"

# --- 0.0.8.67 (demandes de l'utilisateur) : les coups ---
# Le coup selon ce que tient la main gauche : une pioche (de fer en Créatif, ou en pierre) frappe en coup de pioche, une
# hache en coup de hache, quoi qu'on vise ; à mains nues (ou avec autre chose en main) : casser le bois (wood) ou
# creuser. Chaque coup a son élan, sa frappe, son impact et son retour (gesture_clock.gd, character_animations.gd).
func strike_clip(wood: bool = false) -> String:
	if is_instance_valid(world) and selected_type == world.PICKAXE:
		return "coup_pioche"
	match str(_left_item.get("objet", "")):
		"pioche_pierre":
			return "coup_pioche"
		"hache_pierre":
			return "coup_hache"
		# 0.0.8.83 : les armes : l'estoc à l'épieu, le coup de gourdin.
		"epieu":
			return "coup_epieu"
		"gourdin":
			return "coup_gourdin"
	return "casser_main" if wood else "creuser_main"

# 0.0.8.83 : une arme dans la main gauche (épieu, gourdin) : le clic gauche frappe dans le vide, il ne creuse ni ne
# casse rien (pas encore de dégâts).
func armed() -> bool:
	return Inventory.is_weapon(str(_left_item.get("objet", "")))

# Hache et pioche à deux mains, seulement pendant le coup (choix de l'utilisateur) et si la main droite ne porte rien.
func two_hands_free() -> bool:
	return _right_item.is_empty() and not _both_items

# Un travail compté en coups (abattre, couper, creuser en Survie) : le monde donne son temps à chaque image (time, s),
# le moment du premier impact (first) et le temps entre deux impacts (period) : gesture_clock.gd, plan.
func swing(clip: String, time: float, first: float, period: float) -> void:
	if is_instance_valid(hand_view):
		hand_view.clock.drive(clip, time, first, period)

# --- 0.1.2.6 (#370) : le geste du moment ---
# La visée (world.aim_target) n'est refaite que si le regard, le point visé, le terrain ou l'objet en main a changé, et au
# plus tard toutes les GESTURE_REFRESH images (un arbre qui tombe, une plante qui repousse) ; hors clic, le regard qui bouge : une
# image sur GESTURE_EVERY (elle coûte 0,5 ms en forêt), et toujours au début du clic.
const GESTURE_REFRESH := 20
const GESTURE_EVERY := 5
var _gesture_key := []
var _gesture_age := 0
# Clic maintenu, mais on ne vise plus rien de la même sorte (la plante est arrachée, le regard a glissé) : rien ne se fait.
var _strayed := false

# held : le clic est maintenu : le geste reste celui du début du clic, une autre cible de la même sorte prend la suite.
func update_gesture(forced := false, held := false) -> void:
	if _fixed_mode >= 0 or not is_instance_valid(world) or not world.has_method("aim_target") or not is_inside_tree():
		return
	var hit := gesture_target()
	var key := [camera.global_transform, hit.get("position"), hit.get("collider_id"), world.terrain_edits, world.inventory.held().get("objet"), world.game_mode, held]
	_gesture_age += 1
	var same_click: bool = not _gesture_key.is_empty() and _gesture_key[-1] == held
	if not forced and same_click and _gesture_age < (GESTURE_REFRESH if key == _gesture_key else 1 if held else GESTURE_EVERY):
		return
	_gesture_key = key
	_gesture_age = 0
	var made := gesture_on(world.aim_target(hit))
	_strayed = held and not gesture.cible.is_empty() and gesture_sort(made) != gesture_sort(gesture)
	if _strayed:
		return
	var begins: bool = held and gesture.cible.is_empty() and not made.cible.is_empty()
	gesture = made
	if begins:
		_say_refusal()

# Le geste du pinceau sur cette cible (« » : rien de visé, la main creuse dans le vide comme avant).
func gesture_on(target: String) -> Dictionary:
	var made := gestures.resolve(target, held_kinds(target))
	made.cible = target
	if target.is_empty() and not _only_strikes():
		made.mode = Brush.DIG
	# Un bois au sol ou couché, un fruit devant une branche : comme un caillou, un clic court le ramasse.
	if target in ["bois", "pin"] and world.aim_loose and gestures.has("objets"):
		made.court = true
	return made

# Ce qu'on tient, pour brush.gd (resolve). En Créatif, pas d'écorce à prendre (step_gather) : le pin se coupe.
func held_kinds(target := "") -> Dictionary:
	var id := str(world.inventory.held().get("objet", ""))
	var survival: bool = world.game_mode == Inventory.SURVIVAL
	var cuts := survival or target != "pin"
	return {"lame": cuts and Inventory.is_blade(id), "hache": cuts and world.wood_tool_speed(id) > 1.0,
		"pioche": selected_type == world.PICKAXE or world.tool_speed("pierre") > 1.0, "survie": survival}

# Un pinceau qui ne fait que frapper : des coups, même dans le vide (avant : le mode « Frapper »).
func _only_strikes() -> bool:
	return gestures.has("frapper") and not (gestures.has("creuser") or gestures.has("casser") or gestures.has("objets"))

# Deux gestes de la même sorte se suivent sans relâcher le clic : le sol (terre, puis pierre), la roche, le bois ; sinon, la même cible.
static func gesture_sort(value: Dictionary) -> String:
	if value.mode in [Brush.DIG, Brush.MATTER] and value.cible in ["terre", "pierre", "herbe", "plante"]:
		return "sol"
	if value.mode == Brush.DIG and value.cible in ["bois", "pin", "liane"]:
		return "bois"
	if value.mode == Brush.DIG and value.cible in ["rocher", "caillou"]:
		return "roche"
	return "%s/%d" % [value.cible, value.mode]

# Les cases du pinceau ne prévoient rien ici : on dit pourquoi, une fois par clic.
const REFUSALS := {"objet": "ne ramasse pas", "terre": "ne creuse pas", "pierre": "ne creuse pas", "herbe": "n'arrache pas l'herbe", "plante": "n'arrache pas", "liane": "n'arrache pas"}

func _refused() -> bool:
	return _fixed_mode < 0 and gesture.mode == Brush.STRIKE and not gesture.cible.is_empty() and not _only_strikes()

func _say_refusal() -> void:
	if _refused() and not (gesture.frappe and (armed() or world.animal_in_reach())):
		world._notify("Ce pinceau %s : Alt + B." % REFUSALS.get(gesture.cible, "ne casse pas"))

func cycle_favorite(direction: int) -> void:
	world.show_choice("Pinceau : %s" % gestures.step_favorite(direction))

func cycle_brush() -> void:
	brush = wrapi(brush + 1, 0, world.BRUSH_NAMES.size())
	world.show_choice("Clic droit : %s" % world.BRUSH_NAMES[brush])

func cycle_size(direction: int) -> void:
	if gestures.is_fixed():
		world.show_choice("Par défaut : toujours une sous-cellule")
		return
	# 0.1.2.6 (#370) : la forme du clic gauche, jusqu'à la limite de l'outil en main, et la taille du clic droit. On montre celle
	# qui se voit : la pose avec une matière en main, sinon le geste du clic gauche.
	# 0.1.3.11 (#439) : une forme choisie pour le clic droit : chaque clic a sa taille ; la matière en main dit laquelle change.
	if brush == 0 and selected_type in world.PLACEABLE and not gestures.right.is_auto():
		gestures.right.step_size(direction, world.place_limit())
		world.show_choice("Taille de la pose : %s" % gesture_size_text(gestures.right))
		return
	var kept: Dictionary = gestures.current.tailles[Brush.BOX]
	brush_size = clampi(brush_size + direction, 0, world.SIZE_NAMES.size() - 1)
	gestures.current.tailles[Brush.BOX] = kept
	gestures.step_size(direction, world.gesture_limit() if world.has_method("gesture_limit") else Brush.CREATIVE_LIMIT)
	if brush == 0 and selected_type in world.PLACEABLE:
		world.show_choice("Taille de la pose : %s" % world.SIZE_NAMES[brush_size])
	else:
		world.show_choice("Taille du geste : %s" % gesture_size_text(gestures))

# « 2 × 2 × 1 (4) » : largeur, hauteur, profondeur, sous-cellules ; « Pavé aux pieds : 2 × 4 × 1 (8) » ; un escalier : ses marches.
const FORM_NAMES := {Brush.Shapes.CUBE: "Cube aux pieds", Brush.BOX: "Pavé aux pieds", Brush.Shapes.STAIRS_UP: "Escalier montant", Brush.Shapes.STAIRS_DOWN: "Escalier descendant"}

func gesture_size_text(shaped: Brush) -> String:
	var size := shaped.size()
	if not shaped.is_solid():
		var steps: int = shaped.sizes().marches
		return "%s : %d marche%s" % [FORM_NAMES[shaped.form()], steps, "s" if steps > 1 else ""]
	var text := "%d × %d × %d (%d)" % [size.x, size.y, size.z, shaped.volume()]
	return "%s : %s" % [FORM_NAMES[shaped.form()], text] if shaped.at_feet() else text

# --- 0.1.2.6 (#370, choix de l'utilisateur) : choisir la taille et l'endroit avec la souris ---
# Un bouton du panneau (brush_menu.gd, _by_mouse) : on revient au jeu ; maintenir le clic gauche, glisser, relâcher : le panneau
# revient. Clic droit, Échap ou Alt + B : annuler, le pinceau d'avant revient. Rien n'est creusé ni posé pendant ce temps. Deux gestes :
# - ZONE : d'un coin au coin opposé : un pavé ; un escalier (0.1.3.11, #504) : d'un bout à l'autre, son sens, sa largeur, ses marches et,
#   d'après la pente, la hauteur et la longueur de chacune (gesture_shapes.gd, steps_between). Sans glisser : seulement l'endroit ;
# - DIRECTION : glisser vers là où la forme doit partir ; sans glisser : droit dans la surface.
# La forme se voit à sa vraie place et à sa vraie taille ; en rouge, elle n'a pas la place (_pick_blocked). Après ZONE, elle attend là le premier geste de ce clic (world_terrain.gd la
# lit, corner_cells, et l'oublie une fois faite, forget_corners) ; oubliée aussi si un réglage change ; de trop loin, elle ne sert pas.
# 0.1.3.11 (#439) : pour le clic droit (picking_right), c'est lui qu'on maintient, dans le vide devant la surface ; le gauche annule.
const ZONE := "zone"
const DIRECTION := "sens"
const CORNER_DRAG := "break_block"
const CORNER_CANCEL := "place_block"
const CORNER_TEXT := "Maintenir et glisser d'un coin à l'autre"
const STAIRS_TEXT := "Maintenir et glisser d'un bout à l'autre de l'escalier"
const DIRECTION_TEXT := "Maintenir et glisser vers le sens voulu"
const RIGHT_TEXT := "Clic droit : "
# Un glissement plus court (m) ne tourne rien : la main qui tremble.
const DIRECTION_LEAST := 0.25
const CORNERS_MOST: int = Brush.SIZES[Brush.BOX].largeur[1]
const ZONE_FAR := 10.0
var picking := false
var picking_right := false
# Le premier coin (vide : clic pas encore enfoncé), et la dernière sous-cellule visée à portée (en glissant, viser le vide la garde).
var _corner_first: Array[Vector3i] = []
var _corner_aimed: Array[Vector3i] = []
var _corner_hit := {}
var _zone: Array[Vector3i] = []
# La zone attend le premier geste de ce clic-là, pas de l'autre.
var _zone_right := false
var _zone_settings := {}
# Sa boîte ; et un passage ou un escalier : dans l'ordre de ses marches, en plusieurs gestes s'il le faut.
var _zone_box: Array[Vector3i] = [Vector3i.ZERO, Vector3i.ZERO]
var _zone_ordered := false
# Des marches posées, à enlever (placed_steps.gd) : dans leur ordre, sans les tranches d'un passage.
var _zone_placed := false
# Le geste choisi, le pinceau d'avant [current, chosen], le glissement, et la forme montrée.
var _pick := ZONE
var _pick_before := []
var _pick_drag := Vector3.ZERO
var _pick_key := []
var _pick_cells: Array[Vector3i] = []
var _pick_placed := false
var _pick_blocked := false
# Un de plus à chaque forme montrée : le contour se refait (world.gd, _aim_key).
var corner_version := 0

func start_corners(pick := ZONE, for_right := false) -> void:
	stop_gestures()
	picking_right = for_right
	forget_corners()
	_corner_first = []
	_pick = pick
	_pick_before = [gestures.current.duplicate(true), gestures.chosen]
	picking = true
	step_corners()

# Le clic qu'on règle.
func _picked() -> Brush:
	return gestures.right if picking_right else gestures

# Le geste montre la forme elle-même, pas un pavé d'un coin à l'autre.
func _picks_shape() -> bool:
	return _pick != ZONE or not _picked().is_solid()

# Fini ; undo : le pinceau d'avant revient (le geste l'a déjà changé).
func _stop_picking(undo := true) -> void:
	if undo and picking:
		_undo_pick()
	picking = false
	_show_pick([])

func _undo_pick() -> void:
	if gestures.current != _pick_before[0]:
		gestures.current = _pick_before[0].duplicate(true)
		gestures.chosen = _pick_before[1]
		gestures.changed.emit()

# À chaque image : ce qu'on vise, et la phrase à l'écran. Un autre écran s'ouvre : on arrête là.
func step_corners() -> void:
	if under_menu() or ["brush_open", "inventory_open", "crafting_open", "notebook_open", "map_open", "gift_open", "death_open"].any(func(screen: String) -> bool: return world.get(screen) == true):
		_stop_picking()
		return
	var hit := get_target()
	var dragging := not _corner_first.is_empty()
	if not hit.is_empty() and camera.global_position.distance_to(hit.position) <= break_reach + 0.01:
		_corner_aimed = [world.place_center(hit) if picking_right else world.dig_center(hit)]
		if not dragging:
			_corner_hit = hit
	elif not dragging:
		_corner_aimed = []
	var stairs := _pick == ZONE and _picks_shape()
	if _pick == DIRECTION:
		_step_direction(dragging)
	elif stairs:
		_step_stairs(dragging)
	var more := ""
	if _corner_aimed.is_empty():
		more = " (visez plus près)"
	elif _pick_blocked:
		more = " : pas la place ici"
	elif dragging and _pick == ZONE:
		var most: int = world.place_limit() if picking_right else world.gesture_limit()
		more = " : %d / %d" % [corner_cells(picking_right).size(), most] if not stairs else " : %d marches, %d / %d" % [_picked().sizes().marches, _pick_cells.size() if _pick_placed else _picked().volume(), most]
	world._notify((RIGHT_TEXT if picking_right else "") + {ZONE: STAIRS_TEXT if stairs else CORNER_TEXT, DIRECTION: DIRECTION_TEXT}[_pick] + more)

# Le sens montré, et la vraie forme au premier point ; refaits seulement si quelque chose a changé.
func _step_direction(dragging: bool) -> void:
	if _corner_aimed.is_empty():
		_show_pick([])
		return
	var look: Vector3 = world._look()
	var ahead := Brush.Shapes.heading(look)
	var into := _into(_corner_hit.normal)
	if picking_right:
		_step_right_direction(dragging, look, ahead, into)
		return
	var to := _dragged(into) if dragging else Vector3i.ZERO
	var center: Vector3i = _corner_first[0] if dragging else _corner_aimed[0]
	var key := [center, into, to, ahead, _into(-look), world.SmoothTerrain.point_of(global_position)]
	if key == _pick_key:
		return
	if dragging:
		# D'où elle partirait sans rotation ; un sens impossible (à plat seulement : vers le haut ou le bas) : le dernier est gardé.
		var straight := ahead if gestures.is_flat() else (_into(-look) if gestures.follows_look() else into)
		gestures.set_direction(-straight if gestures.comes_back() else straight, to, ahead)
	_show_shape(center, key)

func _step_right_direction(dragging: bool, look: Vector3, ahead: Vector3i, into: Vector3i) -> void:
	var shaped: Brush = gestures.right
	var way := Brush.Shapes.growth(_corner_hit.normal, look, shaped.follows_look() and not shaped.at_feet(), shaped.comes_back()) if shaped.is_solid() else ahead
	var to := _dragged(into) if dragging else way
	var center: Vector3i = _corner_first[0] if dragging else _corner_aimed[0]
	var key := [center, way, to, ahead, world._player_cells()]
	if key == _pick_key:
		return
	if dragging:
		# Sans glisser : de nouveau comme sans rotation.
		shaped.set_direction(way, way if to == into else to, ahead)
	_show_shape(center, key)

# La forme du pinceau, à partir de cette sous-cellule (sans celle qu'on montrait déjà : corner_cells).
func _show_shape(center: Vector3i, key: Array) -> void:
	_show_pick([])
	var cells: Array = world.placed_cells(center, _corner_hit.normal) if picking_right else world._shape_cells(center, _corner_hit.normal, gestures.gesture_size(world.gesture_limit()))
	var blocked := _is_blocked(cells)
	_show_pick(world.wished_cells(center, _corner_hit.normal, picking_right) if blocked else cells, key, not picking_right and gestures.takes_steps(), blocked)

# Rien à creuser, ou rien à remplir.
func _is_blocked(cells: Array) -> bool:
	return not cells.any(func(cell: Vector3i) -> bool: return (world.terrain.density(cell) > 0.0) != picking_right)

func pick_blocked() -> bool:
	return picking and _pick_blocked

func _show_pick(cells: Array, key := [], placed := false, blocked := false) -> void:
	_pick_blocked = blocked
	_pick_key = key
	_pick_placed = placed
	_pick_cells.assign(cells)
	corner_version += 1

# D'un bout à l'autre de l'escalier : refait seulement si un bout change, toujours à partir du pinceau d'avant.
func _step_stairs(dragging: bool) -> void:
	if _corner_aimed.is_empty():
		_show_pick([])
		return
	var ahead := Brush.Shapes.heading(world._look())
	var from: Vector3i = _corner_first[0] if dragging else _corner_aimed[0]
	var key := [from, _corner_aimed[0], ahead, world.terrain_edits]
	if key == _pick_key:
		return
	_undo_pick()
	var shaped := _picked()
	# Inversé, au clic gauche : des marches posées, sans les reconnaître ; du bout le plus bas au plus haut.
	var takes := shaped.takes_steps()
	var made := Brush.Shapes.steps_between(Brush.Shapes.STAIRS_UP if takes else shaped.run(), from, _corner_aimed[0], [shaped.sizes().largeur, shaped.sizes().marches, shaped.step(), Brush.Shapes.turned(ahead, ahead, shaped.turns())], picking_right, Brush.STAIRS.largeur)
	# Clic gauche, sur des marches posées : ce sont elles qu'on montre, pour les enlever ; le pinceau prend leurs tailles.
	var there: Dictionary = {} if picking_right else world.shown_steps(from, _corner_aimed[0], made)
	var placed: bool = takes or not there.get("cells", []).is_empty()
	if from != _corner_aimed[0]:
		if takes and shaped.run() == Brush.Shapes.STAIRS_DOWN:
			made.sens = -made.sens
		elif placed and not takes:
			made.merge({"marches": there.marches, "marche": there.marche, "largeur": maxi(there.largeur, Brush.STAIRS.largeur[0])}, true)
		shaped.set_stairs(made, ahead)
	var cells: Array = there.cells if placed else Brush.Shapes.steps_cells(shaped.run(), world.terrain, made, shaped.sizes().hauteur, picking_right)
	var blocked := _is_blocked(cells)
	if blocked:
		cells = Brush.Shapes.steps_cells(shaped.run(), world.terrain, made, shaped.sizes().hauteur, picking_right or takes, true)
	_show_pick(cells, key, placed, blocked)

# Vers où on a glissé depuis le premier point, comme sur une feuille posée sur la surface : viser le vide marche aussi.
func _dragged(into: Vector3i) -> Vector3i:
	_follow_drag()
	return into if _pick_drag.length() < DIRECTION_LEAST else _into(-_pick_drag)

func _follow_drag() -> void:
	var there: Variant = Plane(Vector3(_into(_corner_hit.normal)), _corner_hit.position).intersects_ray(camera.global_position, -camera.global_transform.basis.z)
	if there != null:
		_pick_drag = there - _corner_hit.position

# Droit dans une surface, le long de la grille (comme gesture_shapes.gd, cube).
static func _into(normal: Vector3) -> Vector3i:
	var axis := normal.abs().max_axis_index()
	var into := Vector3i.ZERO
	into[axis] = -1 if normal[axis] >= 0.0 else 1
	return into

func corner_input(event: InputEvent) -> void:
	if event.is_action_pressed("brush_next") or event.is_action_pressed(CORNER_DRAG if picking_right else CORNER_CANCEL):
		cancel_corners()
	elif event.is_action_pressed(CORNER_CANCEL if picking_right else CORNER_DRAG):
		press_corner()

func press_corner() -> void:
	step_corners()
	if picking:
		_corner_first = _corner_aimed.duplicate()
		_pick_drag = Vector3.ZERO

func release_corner() -> void:
	if not picking or _corner_first.is_empty():
		return
	step_corners()
	if not picking:
		return
	if _picks_shape():
		var shape := _pick_cells.duplicate()
		var ordered := not _picked().is_solid() or not picking_right and gestures.is_passage()
		var placed := _pick_placed
		var blocked := _pick_blocked
		_stop_picking(false)
		if _pick != DIRECTION and not blocked and (ordered or shape.size() <= (world.place_limit() if picking_right else world.gesture_limit())):
			_keep_zone(shape, ordered, placed)
		world.open_action_menu(picking_right)
		return
	var cells := corner_cells(picking_right).duplicate()
	picking = false
	if cells.size() > 1 and picking_right:
		gestures.right.set_corners(cells[0], cells[-1], Brush.Shapes.heading(-global_transform.basis.z), false)
	elif cells.size() > 1:
		gestures.set_corners(cells[0], cells[-1], Brush.Shapes.heading(-global_transform.basis.z), _corner_hit.normal.abs().max_axis_index() == Vector3.AXIS_Y)
	else:
		# Un passage part toujours des pieds : rien à placer.
		cells.clear()
		if picking_right:
			if not world.place_too_big():
				cells = world.placed_cells(_corner_first[0], _corner_hit.normal)
				cells.sort()
		elif not gestures.is_passage():
			cells.assign(world.gesture_cells(_corner_hit))
			cells.sort()
	_keep_zone(cells, false)
	world.open_action_menu(picking_right)

# Un escalier commencé, sans « Aux pieds » : la suite reste là (world_terrain.gd).
func hold_shape(cells: Array, for_right: bool, placed := false) -> void:
	picking_right = for_right
	var kept: Array[Vector3i] = []
	kept.assign(cells)
	_keep_zone(kept, true, placed)

# --- 0.1.3.11 (demande de l'utilisateur) : « Figer » (Alt + B) : la surbrillance reste où elle est, quoi qu'on regarde ; un autre appui la
# libère, ou le clic, une fois la forme finie. Une seule à la fois. Une zone (_zone) que rien d'autre n'oublie : un réglage qui change la
# refait au même endroit (world_terrain.gd, frozen_shape) ; de loin, elle se voit encore, et il faut revenir à portée pour cliquer.
# frozen : ce qu'on visait et d'où (world_terrain.gd, frozen_from) ; « bloque » : pas la place, en rouge.
var frozen := {}

func is_frozen(for_right: bool) -> bool:
	return not frozen.is_empty() and frozen.droit == for_right

# Faux : rien de visé à portée.
func freeze(for_right: bool) -> bool:
	var there: Dictionary = world.frozen_from(get_target(), for_right)
	if there.is_empty():
		return false
	# Une zone déjà choisie à la souris reste comme elle est.
	var kept := corner_cells(for_right).duplicate()
	if kept.is_empty():
		forget_corners()
		frozen = there
		_refreeze()
	else:
		frozen = there
		corner_version += 1
	return true

func _refreeze() -> void:
	var there := frozen
	forget_corners()
	var made: Dictionary = world.frozen_shape(there)
	picking_right = there.droit
	there.bloque = made.bloque
	there.taille = brush_size
	var kept: Array[Vector3i] = []
	kept.assign(made.cells)
	_keep_zone(kept, not _picked().is_solid() or not there.droit and gestures.is_passage(), made.placed)
	if not kept.is_empty():
		frozen = there

# À chaque image : la taille du clic droit sans forme a changé, ou il ne pose plus.
func step_frozen() -> void:
	if is_frozen(true) and brush != 0:
		forget_corners()
	elif not frozen.is_empty() and frozen.taille != brush_size:
		_refreeze()

# La forme figée est faite : elle se libère, et le clic encore tenu n'en commence pas une autre ailleurs.
func forget_done() -> void:
	if not frozen.is_empty():
		actions.cancel()
	forget_corners()

# Ce que vise ce clic : la forme figée, d'où qu'on regarde ; un arbre, un objet, un rocher visé garde son geste à lui.
func gesture_target(for_right := false) -> Dictionary:
	var hit := get_target()
	if not is_frozen(for_right) or for_right and not selected_type in world.PLACEABLE or not hit.is_empty() and is_instance_valid(hit.get("collider")) and not hit.collider.is_in_group("ground") and not for_right:
		return hit
	return world.frozen_hit()

# Des yeux à ce qu'on vise ; à une forme figée : à son point le plus proche.
func distance_to(hit: Dictionary) -> float:
	return _zone_distance() if hit.has("fige") and not _zone.is_empty() else camera.global_position.distance_to(hit.position)

# Ce qui attend le premier geste. Un pavé se range d'un coin à l'autre ; ordered : ses marches gardent leur ordre.
func _keep_zone(cells: Array[Vector3i], ordered: bool, placed := false) -> void:
	_zone = cells
	_zone_ordered = ordered
	_zone_placed = placed
	_zone_right = picking_right
	_zone_settings = _brush_settings()
	corner_version += 1
	if cells.is_empty():
		return
	if not ordered:
		cells.sort()
	_zone_box = [cells[0], cells[0]]
	for cell in cells:
		_zone_box = [_zone_box[0].min(cell), _zone_box[1].max(cell)]

func cancel_corners() -> void:
	_stop_picking()
	world.open_action_menu(picking_right)

func forget_corners() -> void:
	_zone = []
	frozen = {}

# Les sous-cellules à montrer, sans les changer (la première : le coin le plus bas, la dernière : le plus haut) : pendant le choix,
# du premier coin à ce qu'on vise, ou la forme qui tourne ; ensuite la zone choisie, tant qu'elle est à portée. Vide sinon.
# for_right : celles du clic droit ; vides si le choix est pour l'autre clic.
func corner_cells(for_right := false) -> Array[Vector3i]:
	if for_right != (picking_right if picking else _zone_right):
		return []
	if picking and _picks_shape():
		return _pick_cells
	if picking:
		var from := _corner_first if not _corner_first.is_empty() else _corner_aimed
		return _cells_between(from[0], _corner_aimed[0]) if not from.is_empty() else from
	if _zone.is_empty() or not frozen.is_empty() or _zone_distance() <= break_reach:
		return _zone
	var none: Array[Vector3i] = []
	return none

# Celles d'un passage ou d'un escalier, dans l'ordre de ses marches.
func corners_ordered(for_right := false) -> bool:
	if corner_cells(for_right).is_empty():
		return false
	if not picking:
		return _zone_ordered
	return _picks_shape() and (not _picked().is_solid() or not for_right and gestures.is_passage())

# Des marches posées, montrées pour les enlever (clic gauche).
func corners_placed() -> bool:
	return corners_ordered() and (_pick_placed if picking else _zone_placed)

# Toutes les sous-cellules d'un coin à l'autre, CORNERS_MOST par côté au plus ; refaites seulement si un coin change (4096 au plus).
var _between := []
var _between_cells: Array[Vector3i] = []

func _cells_between(from: Vector3i, to: Vector3i) -> Array[Vector3i]:
	to = to.clamp(from - Vector3i.ONE * (CORNERS_MOST - 1), from + Vector3i.ONE * (CORNERS_MOST - 1))
	if _between != [from, to]:
		_between = [from, to]
		_between_cells = []
		var low := from.min(to)
		var high := from.max(to)
		for x in range(low.x, high.x + 1):
			for y in range(low.y, high.y + 1):
				for z in range(low.z, high.z + 1):
					_between_cells.append(Vector3i(x, y, z))
	return _between_cells

# Des yeux au point le plus proche de la zone (m).
func _zone_distance() -> float:
	var half := Vector3.ONE * 0.5
	var step: float = world.SmoothTerrain.STEP
	var eyes := camera.global_position / step
	return eyes.distance_to(eyes.clamp(Vector3(_zone_box[0]) - half, Vector3(_zone_box[1]) + half)) * step

# Les réglages du pinceau, sans son nom, son dossier ni son favori : le garder ne change pas la zone choisie.
func _brush_settings() -> Dictionary:
	var there := gestures.current.duplicate(true)
	for key: String in ["nom", "dossier", "favori"]:
		there.erase(key)
	return there

# 0.0.5.8 : un clic = un geste sur le terrain lisse. 0.0.5.14 : clic maintenu = le geste se répète
# (creuser, poser, aplanir ou lisser), au rythme de Attributs → Blocs (et ↑ ↓ + clic).
func begin_breaking() -> bool:
	actions.cancel()
	actions.set_break_pressed(true, true)
	update_gesture(true)
	if _refused():
		_say_refusal()
	return _break_once()

func step_breaking(delta: float, active: bool, button_held: bool) -> bool:
	if not actions.tick_break(delta, active, button_held):
		return false
	return _break_once()

# 0.1.4.1 (#528) : le clic vise un animal : rien ne se creuse ni ne se coupe derrière lui (step_work), le temps du coup suivant.
var _on_animal := false

func _break_once() -> bool:
	_on_animal = false
	# 0.0.8.67 : le coup de ce qu'on tient (pioche, hache, main nue) ; clic maintenu : l'outil se relève entre deux coups.
	# Pendant un travail compté en coups (abattre, creuser en Survie), c'est le monde qui donne le rythme (swing).
	# 0.0.8.83 : une arme : un coup entier à la fois (clic maintenu : un autre dès que le bras est revenu), un souffle
	# dans l'air ; rien n'est touché (pas encore de dégâts).
	# 0.0.9.3 (#324) : Créatif, un portrait d'animal choisi : le clic gauche retire l'animal visé, et rien d'autre.
	# 0.0.9.47 (demande de l'utilisateur) : en mode « Frapper » (5e case), le clic ne fait que frapper, quoi qu'on tienne et quoi
	# qu'on vise : rien ne se creuse, ne se casse, ne se coupe ni ne s'arrache.
	# 0.1.2.6 (#370) : un pinceau qui ne fait que frapper ; un autre qui ne prévoit rien ici ne fait rien (_refused).
	var striking := left_mode == STRIKE_MODE and (_fixed_mode >= 0 or _only_strikes())
	if not striking and is_instance_valid(world) and world.has_method("animal_brush_break") and world.animal_brush_break():
		return false
	# 0.0.9.5 (combat) : un animal visé à portée : le coup est pour lui (à mains nues aussi), au moment de l'impact du
	# geste ; il ne creuse ni ne casse rien d'autre.
	# 0.0.9.20 (#363, demande de l'utilisateur) : en mode « Casser / Arracher » (B + T, 4e case), jamais un coup sur un animal,
	# ni à mains nues ni avec une arme : le clic fait l'action du mode sur le sol visé (le rayon passe à travers l'animal).
	# 0.1.2.6 (#370) : c'est la case « Frapper » du pinceau.
	var gentle: bool = not gesture.frappe
	var at_animal: bool = not gentle and is_instance_valid(world) and world.has_method("animal_in_reach") and world.animal_in_reach()
	# 0.1.4.1 (#528) : visé plus loin que « Toucher » : on le dit, et rien ne se creuse derrière lui non plus.
	var too_far: bool = not gentle and not at_animal and is_instance_valid(world) and world.has_method("animal_too_far") and not world.animal_too_far().is_empty()
	_on_animal = at_animal or too_far
	if _on_animal:
		# Un coup sur l'animal : le clic court ne ramasse pas ce qui est derrière lui.
		_break_pressed_at = 0
	if too_far:
		world.say_animal_too_far()
		if not armed() and not striking:
			return false
	if (armed() and not gentle) or at_animal or striking:
		var now := Time.get_ticks_msec() / 1000.0
		if now < _weapon_ready_at:
			return false
		var clip := strike_clip(true) if not armed() else strike_clip()
		var seconds := float(Animations.PREMIERE.get(clip, {}).get("secondes", 0.7))
		_weapon_ready_at = now + seconds * WEAPON_REPEAT
		if is_instance_valid(hand_view):
			hand_view.strike(clip, 0.0)
		var impact := seconds * float(Animations.PREMIERE.get(clip, {}).get("impacts", [0.5])[0])
		if (armed() or striking) and is_instance_valid(world) and world.has_method("weapon_swing"):
			world.weapon_swing(clip, impact)
		if is_instance_valid(world) and world.has_method("strike_animal_later"):
			world.strike_animal_later(impact)
		return false
	# 0.1.2.6 (#370) : ramasser ou arracher : la main prend (step_weed, step_harvest), elle ne donne pas de coup.
	if _fixed_mode < 0 and (_strayed or not left_mode in [Brush.DIG, Brush.MATTER]):
		if gesture.cible == "objet" and gesture.court and _break_pressed_at > 0 and Time.get_ticks_msec() - _break_pressed_at >= QUICK_CLICK * 1000.0:
			world._notify("Un objet se ramasse d'un clic court (ou R).")
		return false
	if is_instance_valid(hand_view):
		hand_view.strike(strike_clip(), actions.break_interval)
	_gesture_key = []
	return world.break_target(gesture_target())

# 0.0.9.20 (#363) : arracher sans prendre, jamais un coup sur un animal ; 0.0.9.47 : frapper seulement (brush.gd).
const GENTLE_MODE := Brush.PULL
const STRIKE_MODE := Brush.STRIKE
const Animations = preload("res://scripts/player/character_animations.gd")
# Un coup d'arme suivant part quand le précédent est presque fini (part de sa durée).
const WEAPON_REPEAT := 0.92
var _weapon_ready_at := 0.0

func begin_placement() -> bool:
	actions.cancel()
	if is_instance_valid(world) and world.has_method("eat_press") and world.eat_press():
		return false
	actions.set_place_pressed(true, true)
	if is_instance_valid(hand_view):
		hand_view.place(actions.place_interval)
	return world.place_target(gesture_target(true), selected_type)

func step_placement(delta: float, active: bool, button_held: bool) -> bool:
	if not actions.tick_place(delta, active, button_held):
		return false
	if is_instance_valid(hand_view):
		hand_view.place(actions.place_interval)
	return world.place_target(gesture_target(true), selected_type)

# 0.1.1.2 (#415) : une page du menu couvre la partie (world_base.gd menu_open).
func under_menu() -> bool:
	return is_instance_valid(world) and world.get("menu_open") == true

# Le menu s'ouvre et la partie continue : plus de coup ni de pose, l'outil levé revient au repos.
func stop_gestures() -> void:
	actions.cancel()
	_break_pressed_at = 0
	if is_instance_valid(hand_view):
		hand_view.clock.release()

func release_controls() -> void:
	actions.cancel()
	update_run(false, false, false, false, false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func apply_settings(values: Dictionary) -> void:
	jump_height = values.jump_height
	jump_speed = values.jump_speed
	rise_gravity = jump_speed * jump_speed / (2.0 * jump_height)
	gravity = values.fall_gravity
	place_base = values.place_ms / 1000.0
	break_base = values.break_ms / 1000.0
	walk_forward = values.walk_forward
	walk_side = values.walk_side
	walk_back = values.walk_back
	crouch_forward = float(values.get("crouch_forward", CROUCH_SPEED))
	crouch_side = float(values.get("crouch_side", CROUCH_SPEED))
	crouch_back = float(values.get("crouch_back", CROUCH_SPEED))
	crouch_gravity = float(values.get("crouch_gravity", CROUCH_GRAVITY))
	run_forward = float(values.get("run_forward", RUN_SPEED))
	run_side = float(values.get("run_side", RUN_SPEED))
	run_back = float(values.get("run_back", RUN_SPEED))
	fly_forward = float(values.get("fly_forward", FLY_SPEED))
	fly_side = float(values.get("fly_side", FLY_SPEED))
	fly_back = float(values.get("fly_back", FLY_SPEED))
	fly_run_forward = float(values.get("fly_run_forward", FLY_RUN_SPEED))
	fly_run_side = float(values.get("fly_run_side", FLY_RUN_SPEED))
	fly_run_back = float(values.get("fly_run_back", FLY_RUN_SPEED))
	fly_up = float(values.get("fly_up", FLY_VERTICAL))
	fly_down = float(values.get("fly_down", FLY_VERTICAL))
	speed_up_rate = float(values.get("speed_up_rate", 40.0)) / 100.0
	speed_down_rate = float(values.get("speed_down_rate", 40.0)) / 100.0
	_apply_intervals()
	character = str(values.get("character", "boy14"))
	skin = str(values.get("skin", "light"))
	# 0.0.8.14 (#247) : les images des menus où l'on voit la main prennent la couleur de peau du personnage.
	MenuImages.skin = skin
	if is_instance_valid(world) and world.get("inventory_ui") != null and is_instance_valid(world.inventory_ui):
		world.inventory_ui.refresh()
	sync_body()
	_sync_body_view()
	_refresh_body_items()
	eye_height = float(values.get("eye_height", EYE_HEIGHT))
	camera.position.y = eye_height
	break_reach = float(values.get("break_reach", REACH))
	place_reach = float(values.get("place_reach", REACH))
	sensitivity = SENSITIVITY * float(values.get("mouse_sensitivity", 100.0)) / 100.0
	# Champ de vision réglé (Vidéo → Distances), valable dans tous les mondes.
	set_fov(float(values.get("fov", DEFAULT_FOV)))
	view_camera.fov = camera.fov
	actions.cancel()

func resume_controls() -> void:
	release_controls()
	input_ready_frame = Engine.get_process_frames()
	# Space can activate the Resume button; that press must not also jump.
	wait_jump_release = Input.is_action_pressed("jump")
	# 0.1.1.2 (#415) : mort derrière le menu : la souris reste libre pour « Revenir au départ ».
	if not (is_instance_valid(world) and world.get("death_open") == true):
		Mouse.take()

# 0.1.2.6 (#370) : les pinceaux sont enregistrés en quittant le monde ou la fenêtre (et en fermant le panneau).
var _brushes_unsaved := false

func save_brushes() -> void:
	if _brushes_unsaved:
		_brushes_unsaved = not gestures.save()

func _exit_tree() -> void:
	_stop_picking()
	save_brushes()

func _notification(what: int) -> void:
	if lost_keyboard(what, OS.has_feature("web")):
		# 0.1.2.6 (#370) : en glissant (une zone, un sens) : le relâchement n'arriverait jamais.
		if picking and not _corner_first.is_empty():
			cancel_corners()
		save_brushes()
	if what == NOTIFICATION_PAUSED:
		_stop_picking()
	if what == NOTIFICATION_PAUSED or lost_keyboard(what, OS.has_feature("web")):
		release_controls()

# 0.1.1.3 : sur le Web, seule la fenêtre dit que le clavier est perdu (sinon une touche tenue faisait encore avancer).
static func lost_keyboard(what: int, web: bool) -> bool:
	return what == NOTIFICATION_APPLICATION_FOCUS_OUT or (web and what == NOTIFICATION_WM_WINDOW_FOCUS_OUT)

func _physics_process(delta: float) -> void:
	if not Input.is_action_pressed("jump"):
		wait_jump_release = false
	var direction := Vector2.ZERO
	var jump_requested := false
	var active := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not under_menu()
	if active:
		direction = (Vector2(move_strength("move_right") - move_strength("move_left"), move_strength("move_back") - move_strength("move_forward"))).limit_length(1.0)
		jump_requested = Input.is_action_just_pressed("jump") and not wait_jump_release
	update_fly(active, Input.is_action_just_pressed("fly"))
	# 0.0.6.8 : dans l'eau profonde, on nage (pas en vol).
	var depth := water_depth()
	if leaping and (velocity.y <= 0.0 or is_on_floor()):
		leaping = false
	swimming = not flying and not leaping and depth > SWIM_DEPTH
	wade = WADE_FACTOR if not flying and depth > WADE_DEPTH else 1.0
	# En vol, Se baisser sert à descendre ; en nageant, à plonger : on ne se baisse pas.
	if flying or swimming:
		crouching = false
		airborne = false
	else:
		update_crouch(active, Input.is_action_pressed("crouch"), Input.is_action_just_pressed("crouch"))
		var lower := active and Input.is_action_pressed("crouch_lower")
		var higher := active and Input.is_action_pressed("crouch_higher")
		if lower or higher:
			crouching = true
		update_crouch_extra(lower, higher, delta)
	# En vol, Espace monte : ce n'est pas un saut qui arrête la course (Maintenir conditionnel).
	# 0.0.7.3 : R + I maintenus (Récupérer une poignée) : la touche Courir ne fait pas courir pendant ce temps (même touche avant 0.0.9.1).
	# 0.1.2.6 (#370) : pendant le choix d'une zone, on bouge, mais aucun geste.
	if picking:
		step_corners()
	elif not _zone.is_empty() and frozen.is_empty() and _zone_distance() > ZONE_FAR:
		forget_corners()
	var working := active and not picking
	var breaking_held := working and Input.is_action_pressed("break_block") and not click_modified()
	var gathering := step_work(delta, working, breaking_held)
	update_run(active, Input.is_action_pressed("sprint") and not gathering, Input.is_action_just_pressed("sprint") and not gathering, direction != Vector2.ZERO, jump_requested and not flying)
	# 0.0.8 (#204) : manger, clic droit maintenu avec un fruit en main (Survie).
	if is_instance_valid(world) and world.has_method("step_eat"):
		world.step_eat(delta, working and Input.is_action_pressed("place_block") and not click_modified())
	var changes := {}
	var resets := []
	for target in ["walk", "run", "break", "place"]:
		var faster := Input.is_action_pressed(target + "_up")
		if faster != Input.is_action_pressed(target + "_down"):
			changes[target] = 1.0 if faster else -1.0
		if Input.is_action_pressed(target + "_reset"):
			resets.append(target)
	if Input.is_action_pressed("move_reset"):
		resets.append("speed")
	update_speed(delta, active, Input.is_action_pressed("speed_up"), Input.is_action_pressed("speed_down"), Input.is_action_pressed("speed_reset_all"), changes, resets)
	var modified := click_modified()
	step_breaking(delta, working, Input.is_action_pressed("break_block") and not modified)
	step_placement(delta, working, Input.is_action_pressed("place_block") and not modified)
	if flying:
		var vertical := 0.0
		if active:
			vertical = float(Input.is_action_pressed("jump") and not wait_jump_release) - float(Input.is_action_pressed("crouch"))
		step_flight(delta, direction, vertical)
	elif swimming:
		var stroke := 0.0
		if active:
			stroke = float(Input.is_action_pressed("jump") and not wait_jump_release) - float(Input.is_action_pressed("crouch"))
		step_swim(delta, direction, stroke, depth, jump_requested)
	else:
		step_movement(delta, direction, jump_requested)
	update_view()
	_update_rigs(delta)

# 0.1.2.6 (#370) : le travail du clic gauche maintenu (et de R, de R + I) pendant cette image, selon le geste du pinceau ; rend
# vrai si l'on récupère une poignée (on ne court pas).
func step_work(delta: float, active: bool, breaking_held: bool) -> bool:
	# 0.1.2.6 (#370) : le geste du pinceau, refait hors clic, suivi pendant le clic ; aussi derrière le panneau, qui le change.
	if active or (is_instance_valid(world) and world.get("brush_open") == true):
		update_gesture(false, breaking_held)
	# 0.0.8.83 : une arme en main : le clic gauche frappe seulement (rien ne se creuse, ne se coupe ni ne s'arrache) ; 0.1.2.6 : un
	# pinceau sans « Frapper » travaille quand même, à mains nues.
	var working_held: bool = breaking_held and not (armed() and gesture.frappe) and not _strayed and not _on_animal
	# Mode fixé (essais) : tout est permis, comme avant le pinceau ; sinon, seulement le geste de la cible.
	var fixed := _fixed_mode >= 0
	var sort := gesture_sort(gesture)
	# 0.0.7.17 : « Récupérer des matériaux » : le clic gauche maintenu prend une poignée (comme R + I).
	var gathering := active and (Input.is_action_pressed("gather") or (left_mode == Brush.MATTER and working_held))
	# 0.0.8.63 : clic gauche maintenu sur une plante à fibres ou une liane : ses fibres, un morceau (sinon, la plante entière : step_weed).
	var harvesting_by_click: bool = left_mode == Brush.TAKE and working_held and not gesture.entier and (gesture.cible in ["plante", "liane"] if not fixed else is_instance_valid(world) and world.has_method("aims_harvest") and world.aims_harvest())
	var done := false
	if is_instance_valid(world) and world.has_method("step_gather"):
		done = world.step_gather(delta, gathering)
	# 0.0.7.8 : clic gauche maintenu sur un arbre : l'abattre, puis le couper (anneau de chargement).
	if is_instance_valid(world) and world.has_method("step_chop"):
		# 0.0.8.63 : « Casser / Récupérer des objets » sur une plante à fibres ou une liane : on récolte, on ne coupe pas.
		done = world.step_chop(delta, working_held and (not left_mode in [Brush.MATTER, STRIKE_MODE] and not harvesting_by_click if fixed else sort == "bois")) or done
	# 0.0.7.27 (#217) : Survie : creuser en maintenant, durée selon la matière.
	if is_instance_valid(world) and world.has_method("step_dig"):
		done = world.step_dig(delta, working_held and (fixed or sort in ["sol", "roche"])) or done
	# 0.0.8.9 : clic gauche maintenu sur l'herbe (modes « arracher », « récupérer des objets ») : l'arracher.
	if is_instance_valid(world) and world.has_method("step_weed"):
		done = world.step_weed(delta, working_held and not harvesting_by_click and (fixed or gesture.cible in ["plante", "herbe"])) or done
	# 0.0.8.4 (#213) : R maintenu (pas R + I) sur une plante à fibres ou une liane : la récolter. 0.0.8.63 (demande de
	# l'utilisateur) : aussi le clic gauche maintenu, en mode « Casser / Récupérer des objets ».
	if is_instance_valid(world) and world.has_method("step_harvest"):
		done = world.step_harvest(delta, active and ((Input.is_action_pressed("pick_up") and not gathering) or harvesting_by_click), harvesting_by_click) or done
	# Un travail fini (plante arrachée, branche coupée) : la cible n'est plus la même, sans que le regard ait bougé.
	if done:
		_gesture_key = []
	return gathering

# --- 0.0.8.54 (lot C1, #224, #225, #230, demandes de l'utilisateur) : le corps bouge ---
# Bras et jambes du personnage (vu de dos ou de face, et son ombre) : repos, marche, objet tenu et gestes (les mêmes que
# la main à la première personne) ; l'objet choisi visible dans sa main (character_rig.gd). Vu à la première personne,
# le corps (regard vers le bas) marche seulement : ses bras ne gênent pas les mains du jeu.
const CharacterRig = preload("res://scripts/player/character_rig.gd")
var body_rig: RefCounted
var shadow_rig: RefCounted
var _right_item := {}
var _both_items := false

# Le corps entier (body_shadow) : montré de dos et de face, ombre seule à la première personne ; c'est lui qui fait les
# gestes et tient les objets. Le corps coupé au cou (body, première personne) marche seulement.
func _update_rigs(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length() if not flying else 0.0
	# 0.0.9.20 (#327, P2) : à l'arrêt et au calme (seule la respiration bouge) : une mise à jour sur deux, avec le temps des
	# deux pas (le même mouvement, deux fois moins de calcul pour les deux squelettes).
	_rig_wait += delta
	if speed < 0.05 and not _rig_skipped and (body_rig == null or body_rig.quiet()) and (shadow_rig == null or shadow_rig.quiet()) and not (is_instance_valid(hand_view) and (hand_view.eating or hand_view.clock.active())):
		_rig_skipped = true
		return
	_rig_skipped = false
	delta = _rig_wait
	_rig_wait = 0.0
	# 0.0.8.59 (lot X2) : courir, se baisser (aussi les jambes du corps de la première personne) ; la fabrication (O + F)
	# ouverte : le geste de son action.
	for rig: RefCounted in [body_rig, shadow_rig]:
		if rig != null:
			rig.running = running and not flying
			rig.crouching = crouching and not flying
	if shadow_rig != null:
		var crafting_open: bool = is_instance_valid(world) and "crafting_open" in world and world.crafting_open and is_instance_valid(world.crafting_ui)
		shadow_rig.crafting = world.crafting_ui.action if crafting_open else ""
	if body_rig != null:
		body_rig.update(delta, speed, false)
	if shadow_rig != null:
		# 0.0.8.67 : le corps montre le même instant du coup que la main de la première personne.
		if is_instance_valid(hand_view):
			shadow_rig.set_strike(hand_view.clock, "G", not two_hands_free())
			# 0.0.8.74 : le corps vise ce qu'on regarde pendant un coup, et garde la main à la bouche tant qu'on mange.
			shadow_rig.aim_pitch = camera.rotation.x
			shadow_rig.eating = hand_view.eating
		shadow_rig.update(delta, speed, true)
		shadow_rig.level_held()
	# 0.0.8.69 : un pied vient de se poser (au rythme des jambes) : le son du pas, si on marche au sol.
	var feet: RefCounted = shadow_rig if shadow_rig != null else body_rig
	if feet != null and feet.footfalls != _footfalls:
		_footfalls = feet.footfalls
		if is_on_floor() and not flying and not swimming and speed > 0.5:
			stepped.emit(running)
	# 0.0.8.58 : la place du corps suit la hauteur des yeux (se baisser, réglage) et le champ de vision.
	_place_first_person_body()

var _rig_wait := 0.0
var _rig_skipped := false

# 0.0.8.59 : enjamber : une jambe puis l'autre, d'une fois à la suivante.
var _step_side := "D"
var _footfalls := 0

func _play_step() -> void:
	_step_side = "G" if _step_side == "D" else "D"
	for rig: RefCounted in [body_rig, shadow_rig]:
		if rig != null:
			rig.play_step(_step_side)

# 0.0.8.59 : prendre un objet (main gauche) : dans une poche, le sac ou la main droite ; s'il en tenait un autre, le corps
# le range d'abord à sa place (_stow_place), puis prend le nouveau.
var _fetch_place := "poche"
var _stow_place := ""

func _body_gesture(name: String, tag: String) -> void:
	if shadow_rig == null:
		return
	if name == "fetch":
		if not _stow_place.is_empty():
			shadow_rig.play("fetch:" + _stow_place, tag)
			shadow_rig.play_after("fetch:" + _fetch_place, tag)
		else:
			shadow_rig.play("fetch:" + _fetch_place, tag)
		_stow_place = ""
		return
	shadow_rig.play(name, tag)

func _refresh_body_items() -> void:
	if shadow_rig == null:
		return
	var ground: Node = world.ground if is_instance_valid(world) and "ground" in world and is_instance_valid(world.ground) else null
	shadow_rig.both_hands = _both_items
	for side in [["D", _right_item], ["G", _left_item]]:
		var item: MeshInstance3D = ground.held_model(side[1]) if ground != null else null
		if item != null:
			item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if view != "first" else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			item.layers = BODY_SHADOW_LAYER
			# À la première personne, seulement son ombre : pas de flamme qui flotte là où est la main du corps.
			for child in item.get_children():
				child.visible = view != "first"
			_place_in_hand(item, side[1], side[0])
			# 0.0.9.60 : un feu de camp reste droit, posé sur les mains (character_rig.gd, level_held).
			if side[1].get("objet", "") == "feu_camp":
				item.set_meta("droit", true)
		shadow_rig.hold(side[0], item)
	shadow_rig.level_held()

# Un objet dans la main (repère de l'os de la main : y vers le bout des doigts, z vers le dos de la main ; avant-bras
# levé devant, -z monte) : un bois ou un outil debout dans le poing (le manche tenu un peu au-dessus de son bout), les
# autres dans la paume.
# 0.0.8.85 : l'avant du corps dans le repère de la main tenant un objet (mesuré, pose de repos) ; inclinaison des armes
# vers l'extérieur du corps (radians).
const HAND_FORWARD := Vector3(0.0, 0.8211, -0.5707)
const WEAPON_OUT := 0.45

func _place_in_hand(item: MeshInstance3D, value: Dictionary, tag: String = "D") -> void:
	var spec: Dictionary = Inventory.ITEMS.get(value.get("objet", ""), {})
	var form: String = spec.get("forme", "")
	# Le manche le long de -z (vers le haut quand l'avant-bras est levé devant, un peu penché vers l'avant), un peu écarté
	# du corps (pas devant le visage).
	var stand_up := Basis(Vector3.UP, 0.3 if tag == "D" else -0.3) * Basis(Vector3.RIGHT, -PI * 0.5 - 0.14)
	# 0.0.8.85 (signalé par l'utilisateur : en vue de dos, on ne voyait pas les armes en main) : l'épieu et le gourdin,
	# droits devant le corps, étaient cachés par lui : penchés vers l'extérieur (WEAPON_OUT), on les voit à côté du corps ;
	# l'épieu tenu au tiers (sa pointe bien au-dessus de la tête), le gourdin par sa poignée.
	if spec.get("arme", false):
		var long_w := float((value.pile[-1] if value.has("pile") else value).get("longueur", 1.0))
		var grip := 0.35 if value.get("objet", "") == "epieu" else 0.12
		var out := Basis(HAND_FORWARD.normalized(), -WEAPON_OUT if tag == "G" else WEAPON_OUT) * stand_up
		item.transform = Transform3D(out * item.transform.basis, Vector3(0.0, 0.05, 0.0) + out * Vector3.UP * (0.5 - grip) * long_w)
	elif form == "bois":
		var length := float((value.pile[-1] if value.has("pile") else value).get("longueur", 0.6))
		item.transform = Transform3D(stand_up * item.transform.basis, Vector3(0.0, 0.05, -length * 0.3))
	elif form in ["outil_brut", "outil_pierre"]:
		item.transform = Transform3D(stand_up * Basis(Vector3.RIGHT, -PI * 0.5) * item.transform.basis, Vector3(0.0, 0.05, 0.26))
	else:
		item.transform.origin = Vector3(0.0, 0.06, -0.03)

# 0.0.6.8 : nager. Eau plus haute que SWIM_DEPTH au-dessus des pieds (lacs, eau libre) : on nage. Sans rien toucher,
# près de la surface on remonte et on flotte (bien sous l'eau, on reste entre deux eaux depuis 0.0.8.79), les yeux juste hors de l'eau (pieds à FLOAT_DEPTH sous la surface). Sauter maintenu : monter ;
# Se baisser maintenu : plonger ; avancer en regardant vers le bas plonge aussi, vers le haut fait remonter. Courir : nager vite.
# Sauter à la surface contre une rive ou sur le fond : on sort de l'eau d'un bond. Dans l'eau peu profonde (WADE_DEPTH),
# on marche moins vite ; une rivière emporte doucement vers l'aval.
const SWIM_DEPTH := 1.1
const FLOAT_DEPTH := 1.35
const WADE_DEPTH := 0.45
const WADE_FACTOR := 0.7
const SWIM_SPEED := 2.6
const SWIM_RUN_SPEED := 4.2
const SWIM_UP := 2.5
const SWIM_DOWN := 2.5
const SWIM_FLOAT_UP := 1.0
# 0.0.8.79 (demande de l'utilisateur) : nager entre deux eaux. La tête bien sous l'eau (pieds plus bas que
# FLOAT_DEPTH + SUBMERGED_HOLD), on reste à sa profondeur sans rien toucher ; seule la tête près de la surface
# remonte et flotte. Le regard ne fait monter ou descendre qu'au-delà de SWIM_LOOK_PITCH (35°, avant 20°).
const SUBMERGED_HOLD := 0.6
const SWIM_LOOK_PITCH := 0.6
const WATER_DRAG := 10.0
const LEAP_FACTOR := 0.8
var swimming := false
var leaping := false
var wade := 1.0

# Hauteur d'eau au-dessus des pieds (m), 0 hors de l'eau.
func water_depth() -> float:
	if not is_instance_valid(world) or not world.has_method("water_surface"):
		return 0.0
	return maxf(0.0, world.water_surface(Vector2(position.x, position.z)) - position.y)

func step_swim(delta: float, direction: Vector2, stroke: float, depth: float, jump_requested := false) -> void:
	var step := direction.limit_length(1.0)
	# 0.0.9.31 (#384) : la nage suit la barre Avancer (en courant ou non), en part de son défaut.
	var speed := SWIM_RUN_SPEED * run_forward / RUN_SPEED if running else SWIM_SPEED * walk_forward / UserSettings.default_of("walk_forward")
	var movement := global_transform.basis * Vector3(step.x * speed, 0.0, step.y * speed)
	camera.position.y = move_toward(camera.position.y, eye_height, 4.0 * delta)
	# Avancer en regardant vers le bas (plus de 20°) : plonger ; vers le haut, sous l'eau : remonter.
	var pitch := camera.rotation.x
	var look := 0.0
	if step.y < 0.0 and (pitch < -SWIM_LOOK_PITCH or (pitch > SWIM_LOOK_PITCH and depth > FLOAT_DEPTH + 0.2)):
		look = sin(pitch) * -step.y * speed
		movement *= cos(pitch)
	var target_y := clampf((depth - FLOAT_DEPTH) * 3.0, -2.0, SWIM_FLOAT_UP)
	if depth > FLOAT_DEPTH + SUBMERGED_HOLD:
		target_y = 0.0
	if stroke > 0.0:
		target_y = minf(SWIM_UP, (depth - FLOAT_DEPTH + 0.25) * 4.0)
	elif stroke < 0.0:
		target_y = -SWIM_DOWN
	elif look != 0.0:
		target_y = minf(look, (depth - FLOAT_DEPTH) * 3.0) if look > 0.0 else look
	velocity.y = move_toward(velocity.y, target_y, WATER_DRAG * delta)
	var current: Vector2 = world.water_current(Vector2(position.x, position.z)) if world.has_method("water_current") else Vector2.ZERO
	var flat := Vector2(velocity.x, velocity.z).move_toward(Vector2(movement.x, movement.z) + current, WATER_DRAG * 1.5 * delta)
	velocity.x = flat.x
	velocity.z = flat.y
	# Sortir de l'eau : un bond depuis la surface, contre la rive ou depuis le fond.
	if jump_requested and depth < FLOAT_DEPTH + 0.3 and (is_on_wall() or is_on_floor()):
		velocity.y = jump_speed * LEAP_FACTOR
		leaping = true
	_stay_on_loaded_ground(delta)
	move_and_slide()
	if is_on_floor() and velocity.y < 0.0:
		velocity.y = 0.0
	position.x = clampf(position.x, -world.build_limit - 1.0, world.build_limit + 1.0)
	position.z = clampf(position.z, -world.build_limit - 1.0, world.build_limit + 1.0)

# Vues (0.0.4.9) : F2, dans l'ordre de VIEWS.
func cycle_view() -> void:
	set_view(VIEWS[(VIEWS.find(view) + 1) % VIEWS.size()])

func set_view(name: String) -> void:
	view = name if name in VIEWS else "first"
	view_camera.fov = camera.fov
	if view == "first":
		camera.current = true
	else:
		view_camera.current = true
	_sync_body_view()
	# 0.0.8.54 : l'objet tenu se voit (de dos, de face) ou seulement dans l'ombre (première personne).
	_refresh_body_items()
	_update_pickaxe()
	update_view()

# Place la caméra de vue derrière (+Z des yeux) ou devant (-Z, tournée vers le joueur),
# plus près si un bloc la cacherait.
func update_view() -> void:
	if view == "first" or not is_inside_tree():
		return
	var side := 1.0 if view == "back" else -1.0
	view_camera.rotation = Vector3(0.0, 0.0 if view == "back" else PI, 0.0)
	var origin := camera.global_position
	var wanted := camera.global_transform * Vector3(0.0, 0.0, side * VIEW_DISTANCE)
	var query := PhysicsRayQueryParameters3D.create(origin, wanted)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var distance := VIEW_DISTANCE
	if not hit.is_empty():
		distance = maxf(0.3, origin.distance_to(hit.position) - 0.2)
	view_camera.position = Vector3(0.0, 0.0, side * distance)
	# 0.0.9.36 (#364) : un geste avec un animal, vu de dos : la vue passe un peu sur le côté gauche (la main, l'animal
	# devant nous), en douceur.
	if view == "back" and gesture_lean > 0.0:
		var aside := gesture_lean * 5.0
		var turned := deg_to_rad(-38.0) * aside
		var pivot := Vector3(0.0, -0.25, -0.35) * aside
		view_camera.position = pivot + Basis(Vector3.UP, turned) * Vector3(0.0, 0.0, distance * lerpf(1.0, 0.72, aside))
		view_camera.rotation = Vector3(0.0, turned, 0.0)

# Hors première personne : le corps entier (la copie pour l'ombre est montrée), sans la tête coupée.
func _sync_body_view() -> void:
	if not is_instance_valid(body) or not is_instance_valid(body_shadow):
		return
	var whole := view != "first"
	body.visible = not whole
	for node in body_shadow.find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if whole else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_place_first_person_body()

# Corps en première personne (0.0.3.26) : le modèle du personnage, aux pieds du joueur, tourné avec lui.
# La caméra garde la hauteur des yeux réglée, même pour un petit personnage ou un animal.
# Humain : la tête, juste sous la caméra, cacherait la vue vers le bas ; elle est coupée au cou
# pour l'œil, mais une copie entière garde l'ombre au sol (ombre seule).
func sync_body() -> void:
	var key := character + ":" + skin
	if key == body_key or not CharacterPreview.CHARACTERS.has(character):
		return
	body_key = key
	if is_instance_valid(hand_view):
		hand_view.set_skin(skin)
	if is_instance_valid(right_hand_view):
		right_hand_view.set_skin(skin)
	for old in [body, body_shadow]:
		if is_instance_valid(old):
			remove_child(old)
			old.queue_free()
	# 0.0.8.58 : humain : le corps fait pour la première personne (sans tête ni bras), s'il existe.
	var first_person: bool = CharacterPreview.is_human(character) and CharacterPreview.first_person_scene(character) != null
	body = _place_body(CharacterModel.build(character, skin, first_person), "Body")
	# 0.0.8.56 : un animal (pas de copie pour l'ombre) bouge aussi : son squelette, tout de suite.
	body_rig = CharacterRig.new()
	if not body_rig.setup(body):
		body_rig = null
	elif first_person:
		# 0.0.8.59 : le corps de la première personne n'a ni bras ni tête : ses jambes et son bassin seulement.
		body_rig.legs_only = true
	shadow_rig = null
	body_shadow = null
	body_top = 0.0
	body_shift = 0.0
	if not CharacterPreview.is_human(character):
		return
	var bounds := _body_bounds(body)
	var neck := bounds.position.y + bounds.size.y * BODY_NECK
	for node in body.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var to_body := _to_body(mesh_instance, body)
		var whole: Material = mesh_instance.material_override
		mesh_instance.material_override = null
		for surface in range(mesh_instance.mesh.get_surface_count()):
			var base: Material = mesh_instance.get_surface_override_material(surface)
			if base == null:
				base = whole if whole else mesh_instance.mesh.surface_get_material(surface)
			mesh_instance.set_surface_override_material(surface, _first_person_material(base) if first_person else _cut_material(base, to_body, neck))
	body_shadow = _place_body(CharacterModel.build(character, skin), "BodyShadow")
	for node in body_shadow.find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		# 0.0.8.51 : sa propre couche : la torche tenue (devant lui) ne fait pas d'ombre de son corps (Fire.no_shadow_layers).
		(node as GeometryInstance3D).layers = BODY_SHADOW_LAYER
	# 0.0.8.58 : le corps de la première personne exactement à la place du corps entier (même squelette, mêmes mesures :
	# le haut de ses épaules et sa profondeur servent à le placer, _first_person_shift).
	body_base = body_shadow.position
	body.position = body_base
	if first_person:
		body_top = (bounds.end.y - bounds.position.y) * body.scale.y
		body_half_depth = bounds.size.z * 0.5 * body.scale.z
	# 0.0.8.54 : leurs squelettes (bras, jambes), et les objets tenus.
	shadow_rig = CharacterRig.new()
	if not shadow_rig.setup(body_shadow):
		shadow_rig = null
	_place_first_person_body()
	_refresh_body_items()

# Tourné vers l'avant du joueur (-Z), semelles posées au sol, centré un peu en arrière de la caméra.
func _place_body(model: Node3D, node_name: String) -> Node3D:
	model.name = node_name
	model.rotation.y = PI
	add_child(model)
	var bounds := _body_bounds(model)
	var center := bounds.get_center() * model.scale
	model.position = Vector3(center.x, -bounds.position.y * model.scale.y, center.z + BODY_BACK)
	return model

# Boîte du modèle dans son propre repère (sans sa position ni sa rotation).
func _body_bounds(model: Node3D) -> AABB:
	var bounds := AABB()
	var first := true
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = _to_body(node, model) * (node as MeshInstance3D).get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	return bounds

func _to_body(node: Node3D, model: Node3D) -> Transform3D:
	var placed := Transform3D()
	var step: Node = node
	while step != model:
		placed = (step as Node3D).transform * placed
		step = step.get_parent()
	return placed

func _cut_material(base: Material, to_body: Transform3D, neck: float) -> ShaderMaterial:
	if body_shader == null:
		body_shader = Shader.new()
		body_shader.code = BODY_SHADER
	var material := ShaderMaterial.new()
	material.shader = body_shader
	material.set_shader_parameter("to_body", Projection(to_body))
	material.set_shader_parameter("neck", neck)
	_copy_standard(base, material)
	return material

# 0.0.8.58 : matière du corps de la première personne : la couleur du modèle × son ombrage (couleurs des sommets).
func _first_person_material(base: Material) -> ShaderMaterial:
	if body_1p_shader == null:
		body_1p_shader = Shader.new()
		body_1p_shader.code = BODY_1P_SHADER
	var material := ShaderMaterial.new()
	material.shader = body_1p_shader
	_copy_standard(base, material)
	return material

# 0.0.8.58 : à la première personne, le corps et sa copie pour l'ombre (sinon elle ferait de l'ombre sur lui) reculent
# juste assez pour que, la tête baissée au plus (89°), le haut des épaules reste sous le bas de la vue : on voit le ventre,
# les jambes et les pieds, jamais le dessus du tee-shirt. Selon la hauteur des yeux (réglable, plus basse baissé), le
# champ de vision et la taille du personnage. Les sacs portés suivent.
const BODY_1P_MARGIN := 0.04
var body_base := Vector3.ZERO
var body_top := 0.0
var body_half_depth := 0.12
var body_shift := 0.0

func _first_person_shift() -> float:
	if view != "first" or body_top <= 0.0:
		return 0.0
	var reach := tan(deg_to_rad(camera.fov * 0.5 - 1.0))
	# 0.0.8.59 : baissé, le corps descend aussi (son bassin : character_rig.root_offset).
	var top: float = body_top + (float(body_rig.root_offset.y) if body_rig != null else 0.0)
	var back: float = (camera.position.y - top) * reach + body_half_depth + BODY_1P_MARGIN
	return maxf(back - BODY_BACK, 0.0)

func _place_first_person_body() -> void:
	if not is_instance_valid(body_shadow):
		return
	var shift := _first_person_shift()
	if absf(shift - body_shift) < 0.0005 and body_shadow.position.is_equal_approx(body_base + Vector3(0.0, 0.0, shift)):
		return
	body_shift = shift
	for node in [body, body_shadow]:
		if is_instance_valid(node):
			node.position = body_base + Vector3(0.0, 0.0, shift)
	for view_node: Node3D in bag_views:
		view_node.position.z = BODY_BACK + 0.02 + shift
	# Les objets tenus par le corps entier (son ombre) suivent d'eux-mêmes (ils sont dans ses mains).

func _copy_standard(base: Material, material: ShaderMaterial) -> void:
	if base is StandardMaterial3D:
		var standard := base as StandardMaterial3D
		material.set_shader_parameter("albedo", standard.albedo_color)
		material.set_shader_parameter("roughness", standard.roughness)
		if standard.albedo_texture:
			material.set_shader_parameter("albedo_texture", standard.albedo_texture)
		if standard.emission_enabled:
			material.set_shader_parameter("emission", standard.emission * standard.emission_energy_multiplier)

# Se baisser (0.0.3.18) : Maintenir = tant que la touche est enfoncée ;
# Basculer = chaque appui change l'état, gardé même touche relâchée.
# 0.0.9.25 (#367) : descendre ou remonter encore, baissé (rien debout : oublié en se relevant).
func update_crouch_extra(lower: bool, higher: bool, delta: float) -> void:
	if not crouching:
		crouch_extra = 0.0
		return
	var room := maxf(0.0, minf(CROUCH_EXTRA_MAX, eye_height - CROUCH_DROP - 0.2))
	crouch_extra = clampf(crouch_extra + (float(lower) - float(higher)) * CROUCH_EXTRA_SPEED * delta, 0.0, room)

func update_crouch(active: bool, held: bool, just_pressed: bool) -> void:
	if not active:
		crouching = crouch_latched if crouch_toggle else false
		return
	if crouch_toggle:
		if just_pressed:
			crouch_latched = not crouch_latched
		crouching = crouch_latched
	else:
		crouch_latched = false
		crouching = held

# 0.0.9.1 (#332) : en train de courir pour de vrai (touche Courir active et le joueur avance), pas seulement la touche tenue.
func running_now() -> bool:
	return running and Vector2(velocity.x, velocity.z).length() > 0.5

# Courir (0.0.3.25) : Maintenir = tant que la touche est enfoncée ; Basculer = chaque appui
# change l'état ; Maintenir conditionnel = un appui lance la course, arrêtée dès qu'on
# s'arrête (touche relâchée), saute, se baisse ou perd le jeu (pause, menu, focus) ;
# il faut alors réappuyer, même si la touche est restée enfoncée.
func update_run(active: bool, held: bool, just_pressed: bool, moving: bool, jumped: bool) -> void:
	if not active:
		if run_mode != "toggle":
			run_latched = false
		running = run_latched
		return
	match run_mode:
		"toggle":
			if just_pressed:
				run_latched = not run_latched
			running = run_latched
		"latch":
			if just_pressed:
				run_latched = true
			# Touche encore enfoncée à l'arrêt : la course démarre au premier pas.
			if jumped or crouching or (not moving and not held):
				run_latched = false
			running = run_latched
		_:
			run_latched = false
			running = held

# Plus vite / Moins vite (0.0.4.3), maintenus : la vitesse change peu à peu, en marchant comme
# en courant, baissé ou en vol, même à l'arrêt ; les deux ensemble s'annulent. Rien en pause ou souris libre.
# 0.0.4.6 : changes = {cible: +1 ou -1} pour ↑ ↓ + une touche (la flèche seule ne compte alors pas) ;
# resets = cibles remises par défaut (⌫ + touche) ; reset_all (⌫ deux fois) : tout par défaut.
# 0.0.9.31 (#384, demande de l'utilisateur : « vraiment lié aux paramètres d'attribut ») : les touches changent les barres
# de Paramètres → Attributs elles-mêmes, une seule valeur : la barre bouge en direct (speeds_changed → l'application) et
# s'enregistre avec le monde. Chaque barre s'arrête net au bord du rouge (monde par défaut) ou au bout de la barre (mode
# développeur) ; une barre sans partie réglable (voler, hors mode développeur) ne bouge pas. ↑ ↓ + A (ou seules) :
# tout le déplacement ; + W : marche et marche baissée ; + Ctrl : course et vol rapide ; + clic : intervalles de casse
# et de pose (Blocs, réglables seulement en mode développeur ; plus vite = plus court).
const UserSettings = preload("res://scripts/menus/user_settings.gd")
const WALK_KEYS := ["walk_forward", "walk_side", "walk_back"]
const RUN_KEYS := ["run_forward", "run_side", "run_back"]
const CROUCH_KEYS := ["crouch_forward", "crouch_side", "crouch_back"]
const FLY_KEYS := ["fly_forward", "fly_side", "fly_back"]
const FLY_RUN_KEYS := ["fly_run_forward", "fly_run_side", "fly_run_back"]
const FLY_VERTICAL_KEYS := ["fly_up", "fly_down"]
const SPEED_TARGETS := {
	"speed": ["walk_forward", "walk_side", "walk_back", "run_forward", "run_side", "run_back", "crouch_forward", "crouch_side", "crouch_back", "fly_forward", "fly_side", "fly_back", "fly_run_forward", "fly_run_side", "fly_run_back", "fly_up", "fly_down"],
	"walk": ["walk_forward", "walk_side", "walk_back", "crouch_forward", "crouch_side", "crouch_back"],
	"run": ["run_forward", "run_side", "run_back", "fly_run_forward", "fly_run_side", "fly_run_back"],
	"break": ["break_ms"],
	"place": ["place_ms"],
}
# Intervalles : plus vite = plus court.
const INTERVAL_KEYS := ["break_ms", "place_ms"]

func update_speed(delta: float, active: bool, up: bool, down: bool, reset_all: bool = false, changes: Dictionary = {}, resets: Array = []) -> void:
	if not active:
		return
	var before := speed_values()
	if reset_all:
		resets = SPEED_TARGETS.keys()
		changes = {}
	elif changes.is_empty() and up != down:
		changes = {"speed": 1.0 if up else -1.0}
	for target in resets:
		for key in SPEED_TARGETS[target]:
			set_speed_value(key, UserSettings.clamp_attribute(key, UserSettings.default_of(key), developer()))
	for target in changes:
		var rate := speed_up_rate if changes[target] > 0.0 else speed_down_rate
		for key in SPEED_TARGETS[target]:
			var current := speed_value(key)
			var allowed := UserSettings.allowed_range(key, developer())
			var sign: float = -changes[target] if key in INTERVAL_KEYS else changes[target]
			var wanted: float = current + sign * UserSettings.default_of(key) * rate * delta
			# Arrêt net au bord ; une valeur déjà au-delà (tapée à la main) ne s'en éloigne pas.
			set_speed_value(key, clampf(wanted, minf(allowed.x, current), maxf(allowed.y, current)))
	if speed_values() != before:
		_apply_intervals()
		speeds_changed.emit()

# Valeur d'une barre que changent les touches (intervalles en ms, comme dans Attributs).
func speed_value(key: String) -> float:
	match key:
		"break_ms":
			return break_base * 1000.0
		"place_ms":
			return place_base * 1000.0
	return float(get(key))

func set_speed_value(key: String, value: float) -> void:
	match key:
		"break_ms":
			break_base = value / 1000.0
		"place_ms":
			place_base = value / 1000.0
		_:
			set(key, value)

# Toutes les barres que changent les touches, avec leur valeur (lues par l'application après speeds_changed).
func speed_values() -> Dictionary:
	var result := {}
	for target in SPEED_TARGETS:
		for key in SPEED_TARGETS[target]:
			result[key] = speed_value(key)
	return result

func developer() -> bool:
	return is_instance_valid(world) and world.get("developer_mode") == true

# Intervalles de casse et de pose (Attributs → Blocs).
func _apply_intervals() -> void:
	actions.break_interval = break_base
	actions.place_interval = place_base

func click_modified() -> bool:
	return click_modifiers.any(func(code): return Input.is_physical_key_pressed(code))

# Force d'une touche de déplacement, 0 si elle sert à un réglage de vitesse (↑ + A : pas à gauche).
func move_strength(action: String) -> float:
	if move_blocks.get(action, []).any(func(code): return Input.is_physical_key_pressed(code)):
		return 0.0
	return Input.get_action_strength(action)

# Voler (0.0.4.5) : chaque appui sur la touche Voler commence ou arrête le vol (rien en pause).
# 0.0.7.6 : Contrôles → Arrêter de voler au sol (Exception, par défaut) : en volant, descendre jusqu'à toucher le sol
# arrête le vol (seulement après avoir quitté le sol, pour pouvoir décoller).
var fly_stop_on_ground := true
var fly_airborne := false

func update_fly(active: bool, just_pressed: bool) -> void:
	# 0.0.7.9 (demande de l'utilisateur) : pas de vol en Survie.
	if is_instance_valid(world) and world.get("game_mode") == "survival":
		flying = false
		return
	if active and just_pressed:
		flying = not flying
		fly_airborne = false
		velocity.y = 0.0
		# 0.1.2.5 (#433) : sa case du carnet de route.
		if flying and is_instance_valid(world) and world.has_method("notebook_mark"):
			world.notebook_mark("voler")

# Un pas de vol : sans gravité ; vertical > 0 monte, < 0 descend. ↑ ↓ changent aussi les barres Voler.
func step_flight(delta: float, direction: Vector2, vertical: float) -> void:
	var step := direction.limit_length(1.0)
	var side := fly_run_side if running else fly_side
	var forward := fly_run_forward if running else fly_forward
	var back := fly_run_back if running else fly_back
	var local := Vector3(step.x * side, 0.0, step.y * (forward if step.y < 0.0 else back))
	camera.position.y = move_toward(camera.position.y, eye_height, 4.0 * delta)
	var movement := global_transform.basis * local
	velocity = Vector3(movement.x, (fly_up if vertical > 0.0 else fly_down) * vertical, movement.z)
	_stay_on_loaded_ground(delta)
	move_and_slide()
	if fly_stop_on_ground:
		if not is_on_floor():
			fly_airborne = true
		elif fly_airborne and vertical < 0.0:
			flying = false
			fly_airborne = false
	velocity.y = 0.0
	position.x = clampf(position.x, -world.build_limit - 1.0, world.build_limit + 1.0)
	position.z = clampf(position.z, -world.build_limit - 1.0, world.build_limit + 1.0)
	position.y = minf(position.y, fly_ceiling)

# 0.0.5.31 : boue et argile un peu glissantes, surtout en descente ; l'argile moins que la boue.
# [vitesse du glissement vers le bas d'une pente, réaction aux pas : plus c'est grand, moins ça glisse]
const SLIP := {5: [4.0, 10.0], 4: [1.8, 16.0]}
const MAX_SLOPE_DEGREES := 52.0
# 0.0.7.8 : vitesse selon ce que portent les mains (inventory.gd carry_factor : 1 à 0,6), à pied et à la nage.
var carry_slow := 1.0
const SLIP_FLAT := 0.12

# Déplacement voulu sur ce sol. Sur plat : presque normal, juste un petit retard ; en pente : on est tiré vers le bas.
static func slip_motion(kind: int, normal: Vector3, wanted: Vector2, current: Vector2, delta: float) -> Vector2:
	if not SLIP.has(kind):
		return wanted
	var downhill := Vector2(normal.x, normal.z)
	var steep := downhill.length()
	var target := wanted
	if steep > SLIP_FLAT:
		target += downhill * SLIP[kind][0]
	return current.lerp(target, clampf(SLIP[kind][1] * delta, 0.0, 1.0))

# 0.0.7.7 (demande de l'utilisateur) : vitesse en montée selon la pente (1 : plat ou descente ; SLOPE_SLOWEST au plus
# raide qu'on puisse monter). Seule la part du pas qui va vers le haut de la pente compte.
const SLOPE_EASY_DEGREES := 12.0
const SLOPE_SLOWEST := 0.5

static func slope_factor(normal: Vector3, move: Vector2) -> float:
	if move.length() < 0.001 or normal.y >= 0.999:
		return 1.0
	var angle := rad_to_deg(acos(clampf(normal.y, -1.0, 1.0)))
	var steep := clampf((angle - SLOPE_EASY_DEGREES) / (MAX_SLOPE_DEGREES - SLOPE_EASY_DEGREES), 0.0, 1.0)
	var downhill := Vector2(normal.x, normal.z).normalized()
	var uphill := clampf(-move.normalized().dot(downhill), 0.0, 1.0)
	return lerpf(1.0, SLOPE_SLOWEST, steep * uphill)

# 0.0.7.7 (demande de l'utilisateur) : enjamber. Un obstacle bas devant soi (caillou, marche du terrain), jusqu'à
# STEP_HEIGHT, se passe en avançant, sans sauter : le corps monte d'un coup sur l'obstacle, la vue suit en douceur.
# Seulement au sol et s'il y a la place au-dessus et un appui de l'autre côté.
const STEP_HEIGHT := 0.45
# 0.0.8.105 : distances des appuis essayés après le bord (m), du plus près au plus loin.
const STEP_REACHES := [0.12, 0.22, 0.32, 0.45]

func step_over(motion: Vector3) -> bool:
	var blocked := KinematicCollision3D.new()
	if not is_on_floor() or motion.length() < 0.0005 or not test_move(global_transform, motion, blocked):
		return false
	# Seulement contre un bord presque vertical (une pente se monte en marchant, elle ne s'enjambe pas).
	if blocked.get_normal().y > cos(floor_max_angle):
		return false
	var up := Vector3(0.0, STEP_HEIGHT, 0.0)
	if test_move(global_transform, up):
		return false
	var raised := global_transform.translated(up)
	# Un peu plus loin que le pas : le pied doit passer par-dessus le bord.
	# 0.0.8.105 (bug signalé par l'utilisateur : deux sous-cellules de sable l'une sur l'autre, 41 cm, ne s'enjambaient
	# pas) : une bosse étroite a le dessus arrondi ; le seul appui essayé (12 cm après le bord) tombait sur son côté, trop
	# penché. On essaie des appuis de plus en plus loin et on garde le premier où l'on tient debout (même hauteur au plus).
	var rise := 0.0
	for reach in STEP_REACHES:
		var ahead_motion := motion.normalized() * maxf(motion.length(), reach)
		if test_move(raised, ahead_motion):
			return false
		var ahead := raised.translated(ahead_motion)
		var landing := KinematicCollision3D.new()
		if not test_move(ahead, -up - Vector3(0.0, 0.05, 0.0), landing):
			continue
		if landing.get_normal().y < cos(floor_max_angle):
			continue
		rise = (ahead.origin + landing.get_travel()).y - global_position.y
		break
	if rise <= 0.02:
		return false
	global_position.y += rise + 0.01
	camera.position.y = maxf(camera.position.y - rise, 0.2)
	# 0.0.8.59 (lot X2) : le corps lève la jambe.
	_play_step()
	return true

# The same movement step is used by gameplay and windowless physics tests.

# 0.0.7.22 (demande de l'utilisateur) : sol pas encore construit devant (PC lent, vol rapide) : on s'arrête au bord
# (LOADED_MARGIN avant), en glissant le long si un seul côté manque ; sous les pieds : on attend sur place, sans tomber.
# Au-delà d'un court moment, « Chargement du terrain… ». Le monde construit cette colonne en premier (ground_ready).
const LOADED_MARGIN := 0.6
const LOADED_NOTICE_AFTER := 0.3
var ground_wait := 0.0
# Sol pas construit sous les pieds : immobile, la chute ne prend pas de vitesse pendant l'attente.
var held_here := false

func _stay_on_loaded_ground(delta: float) -> void:
	if not is_instance_valid(world) or not world.has_method("ground_ready"):
		return
	var blocked := false
	held_here = false
	if not world.ground_ready(global_position):
		velocity = Vector3.ZERO
		held_here = true
		blocked = true
	else:
		for axis in [Vector3(velocity.x, 0.0, 0.0), Vector3(0.0, 0.0, velocity.z)]:
			if axis.length() < 0.001:
				continue
			if not world.ground_ready(global_position + axis * delta + axis.normalized() * LOADED_MARGIN):
				blocked = true
				if axis.x != 0.0:
					velocity.x = 0.0
				else:
					velocity.z = 0.0
	ground_wait = ground_wait + delta if blocked else 0.0
	if ground_wait > LOADED_NOTICE_AFTER and world.has_method("_notify"):
		world._notify("Chargement du terrain…")
func step_movement(delta: float, direction: Vector2, jump_requested: bool) -> void:
	if actions.tick_jump(delta, is_on_floor(), jump_requested):
		velocity.y = jump_speed
		jump_started.emit()
	# Integrate both sides of the apex independently, including a mid-step apex.
	var remaining := delta
	var vertical_distance := 0.0
	var end_speed := velocity.y
	if end_speed > 0.0:
		var up_time := minf(remaining, end_speed / rise_gravity)
		vertical_distance = end_speed * up_time - 0.5 * rise_gravity * up_time * up_time
		end_speed -= rise_gravity * up_time
		remaining -= up_time
	# Baissé : plus lourd, la chute est tirée par la gravité « baissé ».
	var fall_gravity := crouch_gravity if crouching else gravity
	if remaining > 0.0:
		vertical_distance += end_speed * remaining - 0.5 * fall_gravity * remaining * remaining
		end_speed -= fall_gravity * remaining
	velocity.y = vertical_distance / delta if delta > 0.0 else 0.0
	# direction.y < 0 : avancer ; > 0 : reculer ; direction.x : de côté.
	var step := direction.limit_length(1.0)
	# Baissé l'emporte sur courir.
	# 0.0.9.31 (#384) : ↑ ↓ changent ces barres elles-mêmes (update_speed) : plus de multiplicateur ici.
	var side := crouch_side if crouching else (run_side if running else walk_side)
	var forward := crouch_forward if crouching else (run_forward if running else walk_forward)
	var back := crouch_back if crouching else (run_back if running else walk_back)
	# 0.0.6.8 : dans l'eau peu profonde, on avance moins vite.
	var local := Vector3(step.x * side, 0.0, step.y * (forward if step.y < 0.0 else back)) * wade * carry_slow
	# Caméra un peu plus basse quand on est baissé.
	var eye := maxf(0.2, eye_height - CROUCH_DROP - crouch_extra) if crouching else eye_height
	eye = minf(eye, maxf(eye_height - gesture_drop, 0.4))
	camera.position.y = move_toward(camera.position.y, eye, 4.0 * delta)
	camera.position.z = move_toward(camera.position.z, -gesture_lean if view == "first" else 0.0, delta)
	var movement := global_transform.basis * local
	# 0.0.7.7 : en montée sur une pente raide, on marche moins vite (jusqu'à moitié moins près de la pente maximale).
	if is_on_floor():
		var slowed := slope_factor(get_floor_normal(), Vector2(movement.x, movement.z))
		movement.x *= slowed
		movement.z *= slowed
	if is_on_floor() and is_instance_valid(world) and world.has_method("ground_kind_under"):
		var slip := slip_motion(world.ground_kind_under(position), get_floor_normal(), Vector2(movement.x, movement.z), Vector2(velocity.x, velocity.z), delta)
		movement.x = slip.x
		movement.z = slip.y
	# Rivière : le courant pousse aussi quand on y marche.
	if wade < 1.0 and is_instance_valid(world) and world.has_method("water_current"):
		var current: Vector2 = world.water_current(Vector2(position.x, position.z)) * 0.6
		movement.x += current.x
		movement.z += current.y
	# 0.0.8.89 (#291) : un petit recul quand on a mal (world.hurt), en KNOCK_SECONDS.
	if knock_left > 0.0:
		var pushed := minf(knock_left, KNOCK_SPEED * delta)
		knock_left -= pushed
		movement.x += knock_dir.x * pushed / maxf(delta, 0.0001)
		movement.z += knock_dir.z * pushed / maxf(delta, 0.0001)
	velocity.x = movement.x
	velocity.z = movement.z
	_stay_on_loaded_ground(delta)
	step_over(Vector3(velocity.x, 0.0, velocity.z) * delta)
	move_and_slide()
	velocity.y = 0.0 if is_on_floor() or is_on_ceiling() or held_here else end_speed
	track_fall()
	position.x = clampf(position.x, -world.build_limit - 1.0, world.build_limit + 1.0)
	position.z = clampf(position.z, -world.build_limit - 1.0, world.build_limit + 1.0)
	# 0.0.5.37 : retour au départ seulement sous le monde (les grottes descendent jusqu'à la Roche-mère).
	if position.y < world.terrain.mother_rock_top * world.SmoothTerrain.STEP - 3.0:
		actions.cancel()
		position = world.spawn_position()
		velocity = Vector3.ZERO
		airborne = false

# 0.0.8 (#171) : hauteur de chute. En l'air, on garde le plus haut point atteint ; posé au sol, la chute est la différence.
# Le vol et la nage remettent à zéro (on ne se blesse pas en arrivant de là), le sol pas encore construit aussi.
var airborne := false
var fall_top := 0.0

func track_fall() -> void:
	if held_here:
		airborne = false
		return
	if is_on_floor():
		if airborne:
			airborne = false
			landed.emit(fall_top - position.y, water_depth())
		return
	if not airborne:
		airborne = true
		fall_top = position.y
	else:
		fall_top = maxf(fall_top, position.y)

func get_target(least := 0.0) -> Dictionary:
	var origin := camera.global_position
	# Rayon jusqu'à la plus grande portée ; chaque action vérifie ensuite la sienne. least : au moins jusque-là (un animal, plus loin : world_animals.gd).
	var query := PhysicsRayQueryParameters3D.create(origin, origin - camera.global_transform.basis.z * maxf(least, maxf(break_reach, place_reach)))
	query.exclude = [get_rid()]
	# 0.1.4 (#129) : jamais à travers un sol visible (world_terrain.gd, seen_target).
	if is_instance_valid(world) and world.has_method("seen_target"):
		return world.seen_target(query)
	return get_world_3d().direct_space_state.intersect_ray(query)

func overlaps_cell(cell: Vector3i) -> bool:
	var body_box := AABB(global_position + Vector3(-0.33, 0.01, -0.33), Vector3(0.66, 1.78, 0.66))
	return body_box.intersects(AABB(Vector3(cell), Vector3.ONE))

func set_fov(fov: float) -> void:
	camera.fov = fov
	if is_instance_valid(view_camera):
		view_camera.fov = fov
	var scale := FirstPersonHand.scale_for_fov(fov)
	for hand in [hand_view, right_hand_view]:
		if is_instance_valid(hand):
			hand.set_view_scale(scale)
	if is_instance_valid(pickaxe):
		pickaxe.position = Vector3(PICKAXE_PLACE.x * scale, PICKAXE_PLACE.y * scale, PICKAXE_PLACE.z)
		pickaxe.rotation = PICKAXE_REST
		if is_instance_valid(hand_view):
			hand_view.extra_rest = pickaxe.transform
