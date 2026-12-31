extends Node
# La porte d'OrbMeka Bureau (0.1.3.9, #237) : sa toute première scène. Elle ne charge rien d'avance, pour que le gardien reste léger. Dans l'ordre : le gardien ; un bureau
# qui finit encore son travail, attendu ; une autre version en train de s'ouvrir, attendue ; la version la plus récente de ce PC, ouverte à la place de celle-ci sans rien
# demander (0.1.3.11, #496 ; ou la dernière utilisée, selon le réglage) ; puis seulement ses dossiers, et l'écran.
const Desk = preload("res://scripts/launcher/desk.gd")
const START := "res://scenes/start.tscn"
const GUARD := "res://scripts/launcher/desk_guard.gd"
const VERSIONS := "res://scripts/launcher/desk_versions.gd"
const INSTANCES := "res://scripts/launcher/instances.gd"
const FINISH := "res://scripts/launcher/finish_first.gd"
# Son signe : FinishFirst.FINISHES. D'ici, sans charger ce fichier-là à chaque ouverture pour rien (0,04 s, mesuré).
const FINISHES := "finit"
const THEME := "res://scripts/launcher/launcher_theme.gd"
const LOOK := "res://scripts/menus/look.gd"
const SETTINGS := "res://scripts/menus/user_settings.gd"
const QUESTIONS := "res://scripts/launcher/launcher_worlds.gd"
# Ce qui dure moins ne se dit pas : l'écran clignoterait.
const SAY_MS := 400
const LOOK_S := 0.2
# Une version qui laisse sa place à une autre : dit au bout d'une seconde.
const TURN_MS := 1000

# Les essais mettent les leurs.
var end := func() -> void: get_tree().quit()
var reopen := func() -> int: return load(INSTANCES).reopen()
var open_address := func(address: String) -> Error: return OS.shell_open(address)
# L'écran de départ, une fois ouvert.
var screen: Node
var questions: ColorRect
var _back: ColorRect
var _waits: FileAccess

func _ready() -> void:
	name = "DeskDoor"
	# Pour ce programme-ci seulement : ceux qu'il ouvrira ne doivent pas s'en servir.
	var passer := OS.get_environment(Desk.PASSED)
	OS.unset_environment(Desk.PASSED)
	if Desk.asked(Desk.GUARD):
		await load(GUARD).run(get_tree())
		end.call()
		return
	if not await _wait_for_other():
		return
	var versions: GDScript = load(VERSIONS)
	var let_in: bool = versions.let_in(passer)
	if not let_in and not await _wait_for_turn(versions):
		return
	# Changer de version peut prendre quelques secondes : dit, si ça dure.
	get_tree().create_timer(SAY_MS / 1000.0).timeout.connect(func() -> void:
		if is_instance_valid(self) and screen == null and questions == null:
			_show_work("OrbMeka Bureau s'ouvre…", ""))
	# Ouvert par une autre version : c'est celle que le joueur veut, même si la porte n'est plus tenue.
	if await versions.go_through(get_tree(), passer.is_valid_int()):
		versions.leave_turn()
		end.call()
		return
	var instances: GDScript = load(INSTANCES)
	instances.begin()
	versions.leave_turn()
	if not instances.refused.is_empty():
		# Celui qui l'a lancé attend de savoir : il reprend sa place, et le dit.
		if reopen.call() > 0 or let_in:
			end.call()
		else:
			_refuse(instances.refused)
		return
	# Le code déjà donné avant une partie, ou dans la version d'avant (#503). Oublié aussitôt : ni le jeu, ni ce qui s'ouvre plus tard ne l'a.
	instances.Players.entered = OS.get_environment(Desk.ENTERED)
	OS.unset_environment(Desk.ENTERED)
	_open()

# Fermé il y a un instant, il finit de copier ou de ranger (finish_first.gd) : celui-ci attend, puis s'ouvre tout seul. Faux : le joueur a préféré fermer.
func _wait_for_other() -> bool:
	var versions: GDScript = load(VERSIONS)
	var folder: String = versions.folder()
	if folder.is_empty() or not versions.Files.held(folder, FINISHES):
		return true
	var finish: GDScript = load(FINISH)
	# Le gardien, lui, n'ouvre alors pas un deuxième bureau.
	_waits = finish.Files.hold(folder, finish.WAITS)
	var done := await _wait_while(func() -> bool: return finish.working(folder), "OrbMeka Bureau finit son travail", "Tu l'as fermé pendant qu'il s'occupait de tes dossiers. Il s'ouvre tout seul juste après.")
	finish.Files.release(_waits)
	_waits = null
	return done

# Une autre version est en train de s'ouvrir, ou de laisser sa place (desk_versions.gd : take_turn). Ensuite, celui-ci voit qu'un bureau est là, ou s'ouvre.
func _wait_for_turn(versions: GDScript) -> bool:
	if versions.take_turn():
		return true
	# Un signe que Windows empêche d'effacer n'est à personne : begin le dit. Et jamais plus que le temps donné à une version pour s'ouvrir.
	var until: int = Time.get_ticks_msec() + (versions.wait_ms + 5000 if versions.Files.can_write(versions.folder()) else 0)
	var done := await _wait_while(func() -> bool: return not versions.take_turn() and Time.get_ticks_msec() < until, "OrbMeka Bureau s'ouvre…", "Tu l'as déjà ouvert il y a un instant : il arrive.", TURN_MS)
	if not done:
		versions.leave_turn()
	return done

# Attend, et dit pourquoi si ça dure. Faux : le joueur a préféré fermer.
func _wait_while(busy: Callable, words: String, more: String, quiet_ms := 0) -> bool:
	var start := Time.get_ticks_msec()
	var gave_up := [false]
	while busy.call() and not gave_up[0]:
		if questions == null and Time.get_ticks_msec() - start >= quiet_ms:
			_show_work(words, more, func() -> void: gave_up[0] = true)
			questions.safe_button.text = "Fermer"
		await get_tree().create_timer(randf_range(LOOK_S / 2.0, LOOK_S)).timeout
	if gave_up[0]:
		end.call()
		return false
	_forget_questions()
	return true

func _forget_questions() -> void:
	if questions != null:
		questions.queue_free()
		questions = null

func _open() -> void:
	screen = load(START).instantiate()
	(func() -> void:
		get_parent().add_child(screen)
		if get_tree().current_scene == self:
			get_tree().current_scene = screen
		queue_free()).call_deferred()

# Pourquoi il ne s'ouvre pas : une phrase, et « Fermer ». Rien n'a été écrit. Des dossiers rangés par une version plus récente : le moyen de l'avoir aussi.
func _refuse(why: String) -> void:
	var versions: GDScript = load(VERSIONS)
	if not versions.arranged_newer():
		_say_no(why, [])
		return
	var newer: String = versions.newer()
	if newer.is_empty():
		_offer_download(why)
	else:
		_say_no(why, [["Ouvrir " + versions.NAME % newer, _open_newer.bind(newer)]])

func _open_newer(version: String) -> void:
	var versions: GDScript = load(VERSIONS)
	var named: String = versions.NAME % version
	_show_work(named + " s'ouvre…", "")
	# Un ancien choix mènerait à une version qui ne sait pas lire ces dossiers non plus.
	if await versions.pass_on(version, Array(Desk.words) + [Desk.NEWEST], get_tree()):
		end.call()
	else:
		_offer_download(named + " ne s'est pas ouvert. Rien n'a changé.")

func _offer_download(why: String) -> void:
	var page: String = load(VERSIONS).Launcher.DOWNLOADS
	_say_no(why, [["Télécharger le plus récent", func() -> void:
		open_address.call(page)
		# Il reste là : rien ne dit si la page s'est ouverte.
		_offer_download("Télécharge OrbMeka-Bureau.exe, puis ouvre-le.\nLa page ne s'ouvre pas ? " + page)]])

func _say_no(why: String, answers: Array) -> void:
	_build()
	questions.ask("OrbMeka Bureau ne s'ouvre pas ici" if not why == load(INSTANCES).DESK_OPEN else "OrbMeka Bureau est déjà là", why, answers, "Fermer")
	questions.safe_button.pressed.connect(func() -> void: end.call())
	if not answers.is_empty():
		_lead()

# Le premier bouton est celui qu'on attend : en vert, et le clavier commence dessus. Échap reste sur le dernier.
func _lead() -> void:
	var first: Button = questions.buttons.get_child(0)
	first.theme_type_variation = "OrbLaunch"
	first.grab_focus()

func _show_work(words: String, more: String, stop := Callable()) -> void:
	_build()
	questions.show_work(words, more, stop)

func _build() -> void:
	if questions != null:
		return
	var look: GDScript = load(THEME)
	if _back == null:
		var layer := CanvasLayer.new()
		add_child(layer)
		_back = ColorRect.new()
		var wanted := _wanted_look()
		_back.color = look.palette(wanted[0]).screen
		_back.theme = look.build(wanted[1], wanted[0], wanted[2])
		layer.add_child(_back)
		_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	questions = load(QUESTIONS).new()
	_back.add_child(questions)
	questions.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

# [thème, taille du texte, des boutons], comme l'écran juste après (start_screen.gd : _follow_look) : le choix du bureau (#485), et les tailles de l'instance où est le
# joueur. Seulement lu.
func _wanted_look() -> Array:
	var instances: GDScript = load(INSTANCES)
	var settings: GDScript = load(SETTINGS)
	var versions: GDScript = load(VERSIONS)
	var root: String = versions.data().path_join(instances.FOLDER)
	var before: bool = instances.Folders.still
	instances.Folders.still = true
	var last := str(instances.Folders.read(root.path_join(instances.CHOICE)).get("choisie", ""))
	# Celles de la dernière personne utilisée dans cette instance (0.1.4.1, #460).
	var home: String = settings.SettingsFiles.People.folder_now(root.path_join(last).path_join(settings.FOLDER)) if not last.is_empty() else ""
	var found: Dictionary = instances.Folders.read(home.path_join(settings.SettingsFiles.PLACES["video.json"])) if not last.is_empty() else {}
	var own: Dictionary = instances.Folders.read(versions.data().path_join(instances.BUREAU).path_join(instances.OWN_FOLDERS.start).path_join(versions.SETTINGS))
	instances.Folders.still = before
	var size := func(key: String, usual: float) -> float:
		return clampf(found[key], settings.SPECS[key].min, settings.SPECS[key].max) / usual if found.get(key) is float else 1.0
	return [load(LOOK).resolve(load(LOOK).of_desk(own)), size.call("text_px", settings.BASE_TEXT_PX), size.call("element_scale", 100.0)]

func _exit_tree() -> void:
	if _waits != null:
		load(FINISH).Files.release(_waits)
