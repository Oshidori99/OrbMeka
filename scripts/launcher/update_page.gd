extends Control
# « Attention », avant de ranger autrement les dossiers du joueur (0.1.3.7, #464, demande de l'utilisateur) : au premier départ d'une version du jeu qui les change de
# place, ouverte sans launcher (lui, il a déjà prévenu et tout sauvegardé : launcher_page.gd, _ask_backup et _zip_first). instances.gd (begin) s'est arrêté avant de toucher à quoi que ce
# soit ; tant que le joueur n'a pas répondu, rien ne bouge et rien ne s'écrit, sauf la sauvegarde s'il la demande.
# Ce qui va bouger : file_rules.gd (to_ask). La sauvegarde : backup.gd, dans un fil. Cette page ne range rien elle-même : start_screen.gd rappelle Instances.go_on.
# Rien du jeu ici : l'écran de départ s'en sert.
const Instances = preload("res://scripts/launcher/instances.gd")
const Rules = preload("res://scripts/launcher/file_rules.gd")
const Questions = preload("res://scripts/launcher/launcher_worlds.gd")
const LauncherPage = preload("res://scripts/launcher/launcher_page.gd")
const BACKUP := "res://scripts/launcher/backup.gd"
const TITLE := "⚠ Cette version du jeu range tes dossiers autrement"
const OLD_ONES := "À savoir : une version du jeu 0.1.3.3 à 0.1.3.5 ouverte toute seule, sans ce launcher, ne montrera plus tes instances."
const SAFE := "Rien n'est effacé, et tes mondes ne changent pas. Le plus sûr : sauvegarder d'abord tous tes dossiers (mondes, instances, réglages)."
const WORKING := "Sauvegarde de tous tes dossiers"

# Il a répondu : ranger, puis ouvrir le bureau comme d'habitude.
signal answered
# « Plus tard » : OrbMeka se ferme, et la question reviendra.
signal later

var questions: ColorRect
# Les essais mettent la leur : les mêmes fonctions que backup.gd.
var backup: GDScript
var _size := ""
var _thread: Thread
var _then := Callable()
# Fermé pendant la sauvegarde : plus rien à montrer.
var _leaving := false
# Le joueur a fermé la fenêtre (0.1.3.9) : la sauvegarde se finit (busy_with), puis le programme s'arrête sans rien ranger ; la question reviendra.
var closing := false
var wrong := ""
var _saving := false
# Ce que le fil a fait, lu sur l'écran : [octets faits, en tout].
var _step := [0, 0]
var _shown := [-1, -1]

func _init() -> void:
	name = "UpdatePage"
	questions = Questions.new()
	add_child(questions)
	questions.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func open() -> void:
	if backup == null:
		backup = load(BACKUP)
	questions.show_work("Un instant…", "")
	_work(func() -> Variant: return backup.size(), func(size: Variant) -> void:
		_size = LauncherPage.size_text(size)
		ask())

# words : ce qui vient de se passer.
func ask(words := "") -> void:
	_ask(TITLE, "\n".join(_moves() + [SAFE]), "Tout sauvegarder, puis continuer", words)

func _ask(title: String, more: String, saving: String, words := "") -> void:
	questions.ask_big(title, more, [
		["launcher_tout_sauvegarder", saving, _size, back_up],
		["launcher_jouer", "Continuer sans sauvegarder", "", _answer],
		["launcher_plus_tard", "Plus tard", "Ferme OrbMeka : rien ne change", func() -> void: later.emit()]], words)

# Une ligne par règle, même si plusieurs dossiers bougent.
static func _moves() -> Array:
	var moves := Rules.to_ask()
	var lines := []
	for each: Dictionary in moves:
		if not each.words in lines:
			lines.append(each.words)
	if moves.any(func(each: Dictionary) -> bool: return each.rule == "instances"):
		lines.append(OLD_ONES)
	return lines

func _answer() -> void:
	questions.show_work("Un instant…", "")
	# Une image d'abord : ranger peut prendre un moment.
	await get_tree().process_frame
	answered.emit()

func back_up() -> void:
	if working():
		return
	# Ici, pas dans le fil : « Arrêter » peut être cliqué avant qu'il commence.
	backup.stopping = false
	_step = [0, 0]
	_saving = true
	wrong = ""
	questions.show_work(WORKING, "Tes mondes, tes instances et tes réglages sont copiés à part ; les originaux ne bougent pas.", func() -> void: backup.stopping = true)
	var step := _step
	_work(func() -> Variant:
		var path: String = backup.make(func(done: int, all: int) -> void:
			step[0] = done
			step[1] = all)
		return [path, backup.last_error]
	, func(made: Variant) -> void:
		_saving = false
		if not made[0].is_empty() and closing:
			ask("Tout est sauvegardé.")
		elif not made[0].is_empty() and backup.stopping:
			ask("La sauvegarde venait de finir : elle est gardée.")
		elif not made[0].is_empty():
			_answer()
		elif backup.stopping:
			ask("Sauvegarde arrêtée. Rien n'a changé.")
		else:
			wrong = "Rien n'a été sauvegardé : " + made[1]
			_ask("Rien n'a été sauvegardé", made[1] + "\nTes dossiers n'ont pas bougé.", "Réessayer"))

func working() -> bool:
	return _thread != null

# Pour « Je finis de … » ; "" : rien d'important. Un échec se voit dans la question qui suit.
func busy_with() -> String:
	return "sauvegarder tous tes dossiers" if _saving else ""

func _work(work: Callable, then: Callable) -> void:
	_then = then
	_thread = Thread.new()
	_thread.start(work)

func _process(_delta: float) -> void:
	if _thread == null:
		return
	if _step[1] > 0 and _step != _shown:
		_shown = _step.duplicate()
		questions.work_step("%s sur %s" % [LauncherPage.size_text(_step[0]), LauncherPage.size_text(_step[1])], _step[0], _step[1])
	if not _thread.is_alive():
		var made: Variant = _thread.wait_to_finish()
		_thread = null
		if not _leaving:
			_then.call(made)

# Fermé (la croix de Windows) : la sauvegarde s'arrête au fichier suivant et enlève son brouillon ; rien d'autre n'a bougé.
func stop() -> void:
	_leaving = true
	if _thread != null:
		backup.stopping = true
		_thread.wait_to_finish()
		_thread = null

func _exit_tree() -> void:
	stop()
