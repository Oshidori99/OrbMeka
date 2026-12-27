extends CanvasLayer
# Fermer sans rien abîmer (0.1.3.9, #237, demande de l'utilisateur) : ce qui est important (copier ou ranger des mondes, réparer…) finit d'abord, en arrière-plan. L'écran
# dit ce qui se finit ; après deux secondes la fenêtre se réduit toute seule, puis le programme s'arrête. Un échec ou une question : la fenêtre revient, et le dit.
# Rien d'important en cours : il se ferme tout de suite. L'écran qui s'en sert dit ce qui se fait (busy, wrong, asks, pulse) ; ici, on attend seulement.
const Questions = preload("res://scripts/launcher/launcher_worlds.gd")
const Files = preload("res://scripts/launcher/safe_files.gd")
const CrashSign = preload("res://scripts/diagnostic/crash_sign.gd")
# Deux signes dans OrbMeka-bureau/programme : « je finis », et « j'attends qu'il ait fini » (desk_door.gd).
const FINISHES := "finit"
const WAITS := "attend"
# Une copie de rien du tout ne se dit pas ; le temps de lire ; et au bout de combien de temps sans que rien n'avance on le croit bloqué.
const SHOW_MS := 250
const READ_MS := 2000
const STUCK_MS := 180000

# La fenêtre est revenue sans se fermer : asks a une question, ou le joueur reste.
signal came_back

# Ce qui doit finir, un verbe et sa suite (« copier tes mondes ») ; "" : rien.
var busy := func() -> String: return ""
# Ce qui a raté, en une phrase, et la question à montrer au joueur ; "" : rien.
var wrong := func() -> String: return ""
var asks := func() -> String: return ""
# Change tant que le travail avance.
var pulse := func() -> Variant: return null
# Vrai : on ferme, ne plus rien commencer.
var closing := func(_on: bool) -> void: pass
# Le nom de ce programme, et où poser son signe ("" : nulle part).
var program := "OrbMeka Bureau"
var folder := ""
var end := func() -> void: get_tree().quit()
# Les essais mettent les leurs.
var read_ms := READ_MS
var stuck_ms := STUCK_MS
# Bloqué, et le joueur le sait : attendre ses fils ne finirait jamais.
var cut := func() -> void:
	# « Fermer quand même » : le joueur l'a voulu, ce n'est pas un plantage (0.1.3.10, #313).
	CrashSign.finish()
	stop.call()
var stop := func() -> void: OS.kill(OS.get_process_id())

var on := false
var reduced := false
var stuck := false
var questions: ColorRect
var _holder: Control
var _sign: FileAccess
var _began := 0
var _shown := ""
var _free_images := 0
var _mode := Window.MODE_WINDOWED
var _muted := false
var _before := []
var _last: Variant = null
var _moved_at := 0

# Un autre programme finit encore son travail dans ce dossier.
static func working(place: String) -> bool:
	return Files.held(place, FINISHES)

# « de copier », « d'enregistrer ».
static func of(work: String) -> String:
	return ("d'" if work.left(1).to_lower() in "aeéêiouyh" else "de ") + work

func _init() -> void:
	name = "FinishFirst"
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_holder = Control.new()
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_holder)
	_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	questions = Questions.new()
	_holder.add_child(questions)
	questions.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func use_theme(made: Theme) -> void:
	_holder.theme = made

# Le joueur ferme. Vrai : ça peut se fermer tout de suite ; faux : ce programme finit d'abord, puis appelle end.
func leave() -> bool:
	if on:
		# La croix une deuxième fois : il a compris, la fenêtre s'en va tout de suite.
		if not stuck:
			_reduce()
		return false
	if busy.call().is_empty():
		return true
	on = true
	stuck = false
	reduced = false
	_free_images = 0
	_shown = ""
	_began = Time.get_ticks_msec()
	_moved_at = _began
	_last = null
	_before = [wrong.call(), asks.call()]
	if not folder.is_empty():
		_sign = Files.hold(folder, FINISHES)
	_muted = AudioServer.is_bus_mute(0)
	AudioServer.set_bus_mute(0, true)
	closing.call(true)
	return false

func _process(_delta: float) -> void:
	if not on:
		return
	var words: String = busy.call()
	var now := Time.get_ticks_msec()
	if words.is_empty():
		# Un travail peut en commencer un autre juste après.
		_free_images += 1
		if _free_images > 2:
			_finished()
		return
	_free_images = 0
	var step := [words, pulse.call()]
	if step != _last:
		_last = step
		_moved_at = now
		if stuck:
			_wait_again()
	if stuck:
		return
	if now - _moved_at >= stuck_ms:
		_ask_stuck(words)
	elif words != _shown and now - _began >= SHOW_MS:
		_shown = words
		questions.show_work("Je finis %s, puis je me ferme tout seul." % of(words), "Tu peux faire autre chose en attendant.")
	elif not reduced and now - _began >= read_ms:
		_reduce()

func _reduce() -> void:
	if not reduced:
		_mode = get_window().mode
	reduced = true
	get_window().mode = Window.MODE_MINIMIZED

func _finished() -> void:
	var why: String = wrong.call()
	var question: String = asks.call()
	if question != _before[1] and not question.is_empty():
		stay()
		came_back.emit()
	elif why != _before[0] and not why.is_empty():
		stay()
		questions.ask("Avant de fermer", why, [["Fermer %s" % program, end]], "Rester")
	else:
		on = false
		end.call()

# Il finissait, et ne se ferme plus : la fenêtre revient.
func stay() -> void:
	if not on:
		return
	on = false
	stuck = false
	closing.call(false)
	AudioServer.set_bus_mute(0, _muted)
	release()
	questions.close()
	_show_window()

func _show_window() -> void:
	if reduced:
		reduced = false
		get_window().mode = _mode if _mode != Window.MODE_MINIMIZED else Window.MODE_WINDOWED
	get_window().grab_focus()
	# Windows garde parfois devant la fenêtre où l'on est : celle-ci clignote alors dans la barre des tâches.
	get_window().request_attention()

# Le signe s'en va quand plus rien ne travaille : à la fin du programme, ou s'il reste ouvert.
func release() -> void:
	Files.release(_sign)
	_sign = null

func _ask_stuck(words: String) -> void:
	stuck = true
	_show_window()
	questions.ask("%s n'arrive pas à finir" % program, "Il essaie toujours %s, et rien n'avance. Si tu le fermes maintenant, rien n'est perdu : il reprendra à la prochaine ouverture." % of(words),
		[["Fermer quand même", cut]], "Attendre encore")
	questions.safe_button.pressed.connect(_wait_again)

func _wait_again() -> void:
	stuck = false
	_began = Time.get_ticks_msec()
	_moved_at = _began
	_shown = ""

# Pendant ce temps, rien d'autre ne se clique ni ne se tape.
func _input(event: InputEvent) -> void:
	if on and not stuck and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton):
		get_viewport().set_input_as_handled()
