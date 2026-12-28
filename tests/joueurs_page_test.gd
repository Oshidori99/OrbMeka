extends "res://tests/joueurs_test.gd"
# OrbMeka Bureau 0.3 (#271) : la page « Joueurs » elle-même : ce qui reste en vue avec beaucoup de joueurs, les noms quand Windows change d'apparence (#485), et un
# code donné pendant que le launcher travaille.

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var real := OS.get_environment("APPDATA")
	trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
	if Launcher.supported():
		pc("page")
		var page: Control = PlayersPage.new()
		root.add_child(page)
		page.use_theme(LauncherTheme.build(1.0, "dark"), "dark")
		# La place que lui laisse l'écran du bureau, sous le titre.
		page.size = Vector2(1280, 654)
		await _check_room(page)
		_check_colors(page)
		_check_work(page)
		root.remove_child(page)
		page.free()
	else:
		print("(instances: Windows only)")
	forget()
	Desk.forced = null
	Desk.words = OS.get_cmdline_user_args()
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	print("RESULT: %d players page checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func settle() -> void:
	for index in range(4):
		await process_frame

func _check_room(page: Control) -> void:
	page.open()
	await settle()
	var tile: Rect2 = page.tiles[""].tile.get_global_rect()
	check(absf(tile.position.y + page.note.get_global_rect().end.y - page.size.y) < 4.0, "alone: the tile and its words in the middle of the page")
	Players.ensure_first("Zoé")
	var ids := []
	for each: String in ["Léa", "Papa", "Maman", "Mamie", "Papi", "Cousin", "Cousine"]:
		ids.append(Instances.add_player(each))
	Players.set_code(ids[0], HERS)
	for scale: float in [1.0, 2.0]:
		page.use_theme(LauncherTheme.build(scale, "dark"), "dark")
		page.open()
		await settle()
		var inside := page.get_global_rect()
		check(page.code_button.is_visible_in_tree() and inside.encloses(page.note.get_global_rect()) and inside.encloses(page.code_button.get_global_rect()), "eight players (text × %d): the advice and its button stay in view" % scale)
		check(page.scroll.get_v_scroll_bar().max_value > page.scroll.size.y and page.scroll.size.y > PlayersPage.TILE.y, "only the tiles scroll, a whole one is seen (%d)" % page.scroll.size.y)
		page.add_button.grab_focus()
		await settle()
		check(page.scroll.get_global_rect().encloses(page.add_button.get_global_rect()), "the keyboard reaches the last one")
	page.use_theme(LauncherTheme.build(1.0, "dark"), "dark")

func _check_colors(page: Control) -> void:
	var colors := func() -> Array:
		return page.find_children("*", "Label", true, false).filter(func(label: Label) -> bool: return not label.is_queued_for_deletion()).map(func(label: Label) -> Color: return label.get_theme_color("font_color"))
	page.fill("Un mot à lire.")
	var dark: Array = colors.call()
	page.use_theme(LauncherTheme.build(1.0, "light"), "light")
	var turned: Array = colors.call()
	check(page.note.text == "Un mot à lire.", "Windows turns light: what is said stays")
	page.fill()
	check(turned == colors.call() and turned != dark and turned.size() == 10, "and every name follows")

func _check_work(page: Control) -> void:
	var lea: String = Players.all()[1].id
	var dad: String = Players.all()[2].id
	# Le premier joueur entrerait chez elle sans son code : c'est un autre qui essaie.
	page._enter(dad)
	var times := [0]
	page.entered.connect(func() -> void: times[0] += 1)
	page.go_to(lea)
	check(page.questions.visible and page.questions.name_field.secret, "her code is asked")
	page.why_wait = func() -> String: return "Un instant."
	answer(page, HERS, "Entrer")
	check(times[0] == 0 and Players.view().now == dad and page.questions.visible and page.questions.message.text.contains("Un instant."), "the launcher works for him meanwhile: she waits, and it is said")
	page.why_wait = func() -> String: return ""
	answer(page, HERS, "Entrer")
	check(times[0] == 1 and Players.view().now == lea and not page.questions.visible, "then she comes in")
	# Rouvert, le bureau relit ses mondes à elle pendant qu'elle écrit son code : rien ne change de joueur, elle n'attend pas.
	Players.entered = ""
	page.open()
	page.go_to(lea)
	page.why_wait = func() -> String: return "Un instant."
	answer(page, HERS, "Entrer")
	check(times[0] == 2 and not Players.locked(), "the same player never waits for the launcher")
	page.why_wait = func() -> String: return ""
	_check_leader(page, lea)

# Le premier joueur, déjà entré, va chez les autres sans leur code et sans l'enlever ; personne d'autre, et pas avant d'avoir donné le sien.
func _check_leader(page: Control, lea: String) -> void:
	var first := Players.first()
	var dad: String = Players.all()[2].id
	for his: String in ["", "0000"]:
		var words := " (%s)" % ("no code" if his.is_empty() else "with a code")
		check(Players.set_code(first, his) and Players.has_code(lea), "the first player" + words)
		page._enter(dad)
		page.go_to(lea)
		check(page.questions.visible and Players.view().now == dad and not Players.leads(), "from anyone else, her code is asked" + words)
		page.questions.close()
		page.go_to(first)
		check(page.questions.visible == not his.is_empty() and Players.view().now == (first if his.is_empty() else dad), "his own code, if he has one" + words)
		page.questions.close()
		page._enter(first)
		page.go_to(lea)
		check(not page.questions.visible and Players.view().now == lea and Players.has_code(lea), "he is in: straight into hers, and her code is still there" + words)
		page._enter(first)
		Players.entered = ""
		page.open()
		check(Players.leads() == his.is_empty(), "the desk opened again: is he in?" + words)
		page.go_to(lea)
		check(page.questions.visible == not his.is_empty(), "the desk opened again, his code not given yet: hers is asked" + words)
		page.questions.close()
	Players.set_code(first, "")
	Players.entered = first
