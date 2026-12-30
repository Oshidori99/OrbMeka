extends "res://scripts/launcher/finish_first.gd"
# Quitter le jeu sur Windows (0.1.3.9, #237, demande de l'utilisateur) : « Quitter le jeu » (accueil), la croix rouge des menus, celle
# du plein écran (leave_cross.gd) et celle de Windows. Comme OrbMeka Bureau
# (finish_first.gd : dire ce qui se finit, couper le son, réduire la fenêtre, finir, s'arrêter ; elle revient si quelque chose rate), avec en plus :
# - le monde ouvert, enregistré d'abord ; s'il ne peut pas l'être, le jeu ne se ferme pas sans le dire ;
# - ensuite seulement, OrbMeka Bureau s'ouvre, si le réglage le dit (game_door.gd : goes_back).
const GameDoor = preload("res://scripts/launcher/game_door.gd")
# Un disque lent : l'enregistrement est fait par petits bouts, pour que la fenêtre réponde encore.
const SLICE_MS := 25
# Un fichier tenu un instant par un antivirus : réessayer avant de le dire.
const TRIES := 3
const TRY_MS := 500
const SAVING := "enregistrer ton monde"
const GOING_BACK := "remettre ton monde comme avant"
const STOPPING := "arrêter le téléchargement"
const NOT_SAVED := "Ton monde n'est pas enregistré"
const NO_ROOM := "Regarde s'il reste de la place sur le disque."
const LOST := "Si tu fermes quand même, ce que tu as fait depuis le dernier enregistrement est perdu."

var app: Control
# Les essais mettent la leur.
var close := func() -> void: get_tree().quit()
# Lancé depuis Godot (F5), pour essayer le jeu : le fermer n'ouvre jamais OrbMeka Bureau (demande de l'utilisateur, 30.12). Jamais vrai dans un
# jeu exporté. Les essais, lancés par Godot eux aussi, le mettent à faux.
var from_godot := OS.has_feature("editor")
var _saved := false
var _failed := false
var _settled := false
# Les zones déjà essayées.
var _tried := {}
var _tries := 0
var _again_at := 0
var _calls := 0
# Le jeu est arrêté derrière, le temps de finir.
var _held := false
var _was_paused := false

func _init() -> void:
	super()
	name = "Leaving"
	# Au-dessus de tout, l'écran de départ compris.
	layer = 100
	program = "OrbMeka"
	busy = _work
	wrong = func() -> String: return _launcher().wrong if _launcher() != null and not _launcher().wrong.is_empty() else app.pause_saves.went_wrong
	asks = _question
	pulse = func() -> Variant: return [_tried.size(), _tries, _launcher().status.text if _launcher() != null else "", app.pause_saves.working.back_progress() if app.pause_saves.working != null else 0.0]
	closing = _hold_game
	end = _finish
	came_back.connect(_back_to_game)
	questions.visibility_changed.connect(func() -> void:
		if not questions.visible and not on:
			_back_to_game())

func _world() -> Node:
	return app.active_world if is_instance_valid(app.active_world) else null

# La page du launcher, quand une question sur ses mondes l'a fait ouvrir ; null : elle n'a jamais servi.
func _launcher() -> Control:
	return app.start_screen.launcher_page if is_instance_valid(app.start_screen) else null

func _question() -> String:
	return _launcher().worlds.title.text if app.under_start and _launcher() != null and _launcher().worlds.visible else ""

# lose : le joueur sait que son monde n'est pas enregistré, et ferme quand même.
func begin(lose := false) -> void:
	if on:
		leave()
		return
	var world := _world()
	_saved = world == null or lose
	_failed = false
	_settled = false
	_tried = {}
	_tries = 0
	_again_at = 0
	_calls = 0
	app.desk_offer.stop()
	# D'une page des menus : quittée comme avec « Retour » (les réglages s'appliquent).
	if world == null and not app.under_start and app.page in app.DESK_PAGES and app.page != "home" and app.Instances.going.is_empty():
		app.show_page("home")
	use_theme(app.menu_root.theme)
	questions.theme = app.desk_offer.bars()
	questions.attach_sound = app._sounds().attach
	if leave():
		_finish()
	elif not _saved:
		# Dit tout de suite : un disque lent peut figer la fenêtre dès le premier fichier.
		_began -= SHOW_MS

# Ce qui se finit encore, en mots pour le joueur ; "" : plus rien. Le monde s'enregistre ici, un petit bout à chaque image, une fois le message à l'écran.
func _work() -> String:
	_calls += 1
	# 0.1.4 (#196) : « Un instant… » (Quitter sans sauvegarder) : le monde finit de revenir en arrière, comme demandé, puis le jeu se ferme.
	if app.pause_saves.working != null:
		return GOING_BACK
	if not _saved and _calls > 4:
		_save_some()
	if _failed:
		return ""
	if not _saved:
		return SAVING
	if _launcher() != null and not _launcher().busy_with().is_empty():
		return _launcher().busy_with()
	return STOPPING if app.desk_offer.busy() else ""

# --- Enregistrer le monde ---

# Ses zones changées d'abord, puis save_now fait tout le reste, et dit si tout y est.
func _save_some() -> void:
	var world := _world()
	if world == null:
		_saved = true
		return
	if Time.get_ticks_msec() < _again_at:
		return
	if not world.save_folder.is_empty() and world.held_file.is_empty() and is_instance_valid(world.player) and world._follow_folder():
		if not _settled:
			# Comme save_now : ce qui tombe encore est posé d'abord ; ses zones comptent aussi.
			_settled = true
			# 0.1.4 (#196) : une sauvegarde de la partie qui se copie encore ne fait pas attendre ; elles sont refaites à la prochaine ouverture.
			if world.get("saves") is RefCounted:
				world.saves.abandon()
			world.settle_all()
			if world.animals != null:
				world.animals.finish_defeated()
		var until := Time.get_ticks_msec() + SLICE_MS
		for zone: Vector3i in world.terrain_dirty.keys() + world.dirty_zones.keys():
			if _tried.has(zone) or not (world.terrain_dirty.has(zone) or world.loaded_zones.has(zone)):
				continue
			if Time.get_ticks_msec() >= until:
				return
			_tried[zone] = true
			world._save_zone(zone)
	var rules: bool = app.store_rules()
	if world.save_now() and rules:
		_saved = true
		return
	_tries += 1
	_tried = {}
	_again_at = Time.get_ticks_msec() + TRY_MS
	if _tries >= TRIES:
		fail()

# Pas enregistré : la fenêtre revient, et le joueur choisit.
func fail() -> void:
	_failed = true
	stay()
	var why: String = _world().save_error
	questions.ask(NOT_SAVED, "\n".join([NO_ROOM if why.is_empty() else why, LOST]),
		[["Réessayer", begin], ["Fermer quand même", begin.bind(true)]], "Revenir au jeu")
	app._listen(false)

# --- Le jeu derrière ---

func _hold_game(hold: bool) -> void:
	if _launcher() != null:
		_launcher().closing = hold
	if not hold:
		return
	_held = true
	app._send_combos(app.key_combos.release_all())
	app._listen(false)
	get_viewport().gui_release_focus()
	if _world() != null and app.page == "playing":
		_world().close_inventory(false)
		_world().close_crafting(false)
		_world().player.release_controls()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_was_paused = get_tree().paused
	get_tree().paused = true

# Il ne se ferme plus : dans une partie, sur le menu Pause. Sans la photo de pause_game : ce message y serait.
func _back_to_game() -> void:
	app._listen(not app.under_start)
	if not _held:
		return
	_held = false
	get_tree().paused = _was_paused
	if _world() == null or app.under_start or not app.page in ["playing", "commands"] or _world().death_open:
		return
	_world().menu_open = true
	app.live_backdrop = true
	get_tree().paused = not app.pause_continues()
	app._refresh_pause_choice()
	app.show_page("pause")

func _finish() -> void:
	# Une seule fois : la croix peut encore être cliquée avant la dernière image.
	on = true
	set_process(false)
	app.stop_saves()
	# Le joueur ferme, et tout est enregistré : la suite n'est jamais un plantage pour lui (0.1.3.10, #313).
	CrashSign.finish()
	if not from_godot and GameDoor.goes_back():
		GameDoor.open_desk()
	close.call()
