extends RefCounted
# 0.1.1.3 (#287, #288) : le test guidé du clavier et son rapport, sans affichage : app_keyboard.gd les montre dans « Détecter
# les problèmes » et dans « Tester le clavier et monde de test ». Rien n'est envoyé, rien n'est gardé.
const Controls = preload("res://scripts/menus/controls.gd")
const KeyboardLayout = Controls.KeyboardLayout

# Une touche à la fois, puis trois ensemble (certains claviers en perdent une).
const ACTIONS := ["move_forward", "move_left", "move_back", "move_right", "jump", "crouch", "sprint"]
const TOGETHER := ["move_forward", "sprint", "jump"]
# Touche tenue depuis plus longtemps que ça à la fin du test, sans être demandée : bloquée.
const STUCK_MS := 3000
const MAX_CONFLICTS := 3

var bindings: Dictionary:
	set(value):
		bindings = value
		_added = null
# Conflits ajoutés par le joueur, cherchés une fois par jeu de touches (environ 0,1 s ; le rapport, lui, suit chaque appui).
var _added: Variant = null
# Étapes : {"actions": [une ou trois], "state": "" (à faire), "ok", "failed" ou "skipped", "got": noms reçus à la place,
# "most": touches reçues ensemble au mieux} ; sans action : « Appuyez sur la lettre Z » (Web, clavier inconnu).
var steps: Array = []
var current := 0
# Touches tenues : {code unique: heure de l'appui}.
var held := {}
var received := false
# Verr. Maj et Verr. Num : Godot ne les donne pas ; un appui les montre (« » : pas encore su, « on », « off »).
var caps := ""
var num := ""

func _init(controls: Dictionary) -> void:
	bindings = controls
	if KeyboardLayout.on_web and KeyboardLayout.computer().is_empty():
		_add_step([])
	for action: String in ACTIONS:
		if not _keys([action]).is_empty():
			_add_step([action])
	# Ctrl + W ferme l'onglet du navigateur : jamais demandé sur le Web.
	var together := _keys(TOGETHER)
	if TOGETHER.all(func(action: String) -> bool: return not _keys([action]).is_empty()) and not (KeyboardLayout.on_web and {"key": KEY_CTRL} in together):
		_add_step(TOGETHER)

func _add_step(actions: Array) -> void:
	steps.append({"actions": actions, "state": "", "got": [], "most": []})

func running() -> bool:
	return current < steps.size()

# Touches à tenir pour une étape : la première façon de faire chaque action (sa première étape, « Espace → Espace » : Espace).
func _keys(actions: Array) -> Array:
	var result := []
	for action: String in actions:
		var ways: Array = Controls.options(bindings.get(action, {})).filter(func(combo: Dictionary) -> bool: return Controls.complete(combo))
		if not ways.is_empty():
			result.append_array(ways[0].steps[0].filter(func(part: Dictionary) -> bool: return not part in result))
	return result

# Touches demandées maintenant (« la lettre Z » : aucune, sa place n'est pas connue).
func wanted() -> Array:
	return _keys(steps[current].actions) if running() else []

func _labels(parts: Array) -> String:
	return " + ".join(parts.map(func(part: Dictionary) -> String: return Controls.part_label(part)))

func _names(actions: Array) -> String:
	return " + ".join(actions.map(func(action: String) -> String: return Controls.ACTIONS[action].label))

func prompt() -> String:
	if not running():
		return ""
	var actions: Array = steps[current].actions
	if actions.is_empty():
		return "Appuyez sur la lettre Z"
	return "%s : %s %s" % [_names(actions), "tenez ensemble" if wanted().size() > 1 else "appuyez sur", _labels(wanted())]

# Un appui ou un relâchement (touche ou bouton de souris).
func feed(event: InputEvent, now_ms: int) -> void:
	var part := Controls.from_event(event)
	if part.is_empty():
		return
	var id := Controls.part_id(part)
	if not event.is_pressed():
		held.erase(id)
		return
	if event is InputEventKey:
		received = true
		_see_locks(event)
	var fresh := not held.has(id)
	if fresh:
		held[id] = now_ms
	if not running() or not fresh:
		return
	var step: Dictionary = steps[current]
	if step.actions.is_empty():
		if event is InputEventKey and KeyboardLayout.letter_of(event) == KEY_Z:
			_finish("ok")
		return
	var keys := wanted()
	var together := keys.filter(func(key: Dictionary) -> bool: return held.has(Controls.part_id(key)))
	if together.size() > step.most.size():
		step.most = together
	if together.size() == keys.size() or (step.actions.size() == 1 and _other_way(step.actions[0])):
		_finish("ok")
	elif event is InputEventKey and not part in keys:
		step.got.append(Controls.part_label(part))

# L'action par une autre de ses touches (une autre option, ou la flèche toujours active).
func _other_way(action: String) -> bool:
	return Controls.ACTIONS[action].fixed.any(func(code: int) -> bool: return held.has(Controls.part_id({"key": code}))) or Controls.options(bindings[action]).any(func(combo: Dictionary) -> bool: return Controls.complete(combo) and combo.steps[0].all(func(key: Dictionary) -> bool: return held.has(Controls.part_id(key))))

func _see_locks(event: InputEventKey) -> void:
	var letter := String.chr(event.unicode) if event.unicode > 0 else ""
	if KeyboardLayout.letter_of(event) != 0 and not event.shift_pressed:
		caps = "on" if letter == letter.to_upper() else "off"
	if event.physical_keycode >= KEY_KP_0 and event.physical_keycode <= KEY_KP_9 and not event.shift_pressed:
		num = "on" if letter.is_valid_int() else "off"

func _finish(state: String) -> void:
	steps[current].state = state
	current += 1

# « Ça ne marche pas » : l'étape est notée, on passe à la suivante.
func fail_step() -> void:
	if running():
		_finish("failed")

# « Passer » : le reste n'est pas testé.
func skip_rest() -> void:
	while running():
		_finish("skipped")

# La fenêtre n'a plus le clavier : les touches tenues ne seront pas relâchées ici.
func release_all() -> void:
	held.clear()

# --- Rapport ---

# Lignes du rapport : {"level": "ok" (vert), "warn" (orange), "bad" (rouge) ou "none" (pas vérifié), "text"}.
# misplaced : touches restées à la place d'un autre clavier (user_settings.gd).
func report(misplaced: Dictionary, now_ms: int) -> Array:
	var lines := []
	var add := func(level: String, text: String) -> void: lines.append({"level": level, "text": text})
	var tried := steps.filter(func(step: Dictionary) -> bool: return step.state in ["ok", "failed"])
	if not received and not tried.is_empty():
		add.call("bad", "Le jeu ne reçoit aucune touche : cliquez dans le jeu, puis recommencez.")
	_report_layout(add, misplaced)
	_report_keys(add, tried)
	for id: String in held:
		var last_keys: Array = _keys(steps[-1].actions) if not steps.is_empty() else []
		if id.begins_with("key:") and now_ms - held[id] > STUCK_MS and not last_keys.any(func(key: Dictionary) -> bool: return Controls.part_id(key) == id):
			add.call("bad", "La touche %s reste appuyée toute seule : elle est peut-être bloquée." % Controls.part_label({"key": int(id.trim_prefix("key:"))}))
	var conflicts := _added_conflicts()
	for conflict: Dictionary in conflicts.slice(0, MAX_CONFLICTS):
		add.call("warn", conflict.text + ". Changez l'une des deux dans Contrôles.")
	if conflicts.size() > MAX_CONFLICTS:
		add.call("warn", "Encore %d touches en conflit : Contrôles → Toutes les touches → Conflits." % (conflicts.size() - MAX_CONFLICTS))
	elif conflicts.is_empty():
		add.call("ok", "Vos touches n'ajoutent aucun conflit.")
	if KeyboardLayout.on_web:
		_report_browser(add)
	add.call({"on": "warn", "off": "ok"}.get(caps, "none"), {"on": "Verr. Maj est allumé : le jeu marche, mais vos textes seront en majuscules.", "off": "Verr. Maj est éteint."}.get(caps, "Verr. Maj : appuyez sur une lettre pour le savoir."))
	add.call({"on": "ok", "off": "warn"}.get(num, "none"), {"on": "Verr. Num est allumé.", "off": "Verr. Num est éteint : le pavé numérique n'écrit pas de chiffres."}.get(num, "Verr. Num : appuyez sur un chiffre du pavé numérique pour le savoir."))
	return lines

# Les touches par défaut ont déjà quelques conflits voulus (S + E et Reculer) : seulement ceux que le joueur a ajoutés.
func _added_conflicts() -> Array:
	if _added == null:
		_added = []
		var defaults := Controls.defaults()
		if bindings != defaults:
			var usual := Controls.conflicts(defaults)
			_added = Controls.conflicts(bindings).filter(func(conflict: Dictionary) -> bool: return not conflict in usual)
	return _added

func _report_layout(add: Callable, misplaced: Dictionary) -> void:
	var game := KeyboardLayout.used()
	if KeyboardLayout.differs():
		add.call("bad", "Le jeu et l'ordinateur ne voient pas le même clavier (%s et %s) : les noms de touches affichés peuvent être faux. Changez-le dans Problème clavier." % [KeyboardLayout.name_of(game), KeyboardLayout.name_of(KeyboardLayout.computer())])
	elif game.is_empty():
		add.call("warn", ("Votre navigateur ne dit pas quel clavier vous utilisez" if KeyboardLayout.on_web else "Clavier de l'ordinateur inconnu") + " : choisissez-le dans Problème clavier.")
	elif KeyboardLayout.computer().is_empty():
		add.call("ok", "Clavier : %s, choisi à la main." % KeyboardLayout.name_of(game))
	else:
		add.call("ok", "Clavier : %s, le même pour le jeu et l'ordinateur." % KeyboardLayout.name_of(game))
	if not misplaced.is_empty():
		add.call("warn", misplaced_text(misplaced))

static func misplaced_text(misplaced: Dictionary) -> String:
	return "À la place d'un autre clavier : %s. « Adapter mes touches » les remet ; celles que vous avez choisies ne bougent pas." % ", ".join(misplaced.keys().map(func(action: String) -> String: return Controls.ACTIONS[action].label))

func _report_keys(add: Callable, tried: Array) -> void:
	for action: String in ACTIONS:
		if _keys([action]).is_empty():
			add.call("warn", "%s n'a aucune touche : choisissez-en une dans Contrôles." % Controls.ACTIONS[action].label)
	var good := []
	var untried := []
	for step: Dictionary in steps:
		if step.actions.is_empty():
			continue
		var name := _names(step.actions)
		var keys := _keys(step.actions)
		if step.state == "ok":
			good.append(name)
		elif step.state != "failed":
			untried.append(name)
		elif step.actions.size() > 1:
			add.call("warn", "%s ensemble : le clavier n'en laisse passer que %d sur %d. Essayez une autre touche pour Courir." % [name, step.most.size(), keys.size()])
		elif step.got.is_empty():
			add.call("bad", "%s (%s) : aucune touche reçue. Essayez une autre touche dans Contrôles." % [name, _labels(keys)])
		else:
			add.call("bad", "%s (%s) : le jeu a reçu %s à la place. Vérifiez votre clavier dans Problème clavier." % [name, _labels(keys), step.got[-1]])
	if not good.is_empty():
		add.call("ok", "Ces touches répondent : %s." % ", ".join(good))
	if not untried.is_empty():
		add.call("none", "Pas testé : %s." % ", ".join(untried))

# Web : les touches que le navigateur garde pour lui.
func _report_browser(add: Callable) -> void:
	var taken := []
	for action: String in Controls.ACTIONS:
		var parts := []
		for combo: Dictionary in Controls.options(bindings.get(action, {})):
			parts.append_array(Controls.combo_parts(combo))
		if {"key": KEY_CTRL} in parts or {"key": KEY_F11} in parts:
			taken.append(Controls.ACTIONS[action].label)
	if taken.is_empty():
		add.call("ok", "Le navigateur garde Échap, F11 et Ctrl + W : aucune de vos touches ne s'en sert.")
	else:
		add.call("bad", "Ctrl + W ferme l'onglet et F11 change le plein écran : choisissez une autre touche pour %s." % ", ".join(taken))

# Rapport à copier : le joueur choisit lui-même à qui l'envoyer.
func report_text(lines: Array) -> String:
	var marks := {"ok": "[OK]", "warn": "[ATTENTION]", "bad": "[PROBLÈME]", "none": "[PAS VÉRIFIÉ]"}
	var system := KeyboardLayout.system_name()
	var result := ["OrbMeka %s : rapport du clavier" % ProjectSettings.get_setting("application/config/version", ""),
		"Système : %s" % ("navigateur" if KeyboardLayout.on_web else OS.get_name()),
		"Clavier de l'ordinateur : %s%s" % [KeyboardLayout.name_of(KeyboardLayout.computer()), " (%s)" % system if not system.is_empty() else ""],
		"Clavier du jeu : %s (%s)" % [KeyboardLayout.name_of(KeyboardLayout.used()), "automatique" if KeyboardLayout.choice == KeyboardLayout.AUTO else "choisi à la main"]]
	for line: Dictionary in lines:
		result.append("%s %s" % [marks[line.level], line.text])
	return "\n".join(result)
