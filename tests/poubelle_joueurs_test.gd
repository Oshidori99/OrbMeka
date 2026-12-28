extends "res://tests/poubelle_test.gd"
# 0.1.3.11 (#271) : la Poubelle avec plusieurs joueurs (scripts/launcher/trash_bin.gd : _is_mine). Chacun ne voit, ne reprend et n'efface que ce qui est à lui ou à tous ;
# un seul joueur : rien ne change, rien n'est écrit de plus. Les joueurs eux-mêmes : joueurs_test.gd.
const Players = preload("res://scripts/launcher/players.gd")
var first := ""
var lea := ""
# L'instance de Léa, et ses mondes.
var hers := ""

func _run() -> void:
	var wanted := OS.get_cmdline_user_args()
	var real_root: String = Launcher.root
	if wanted.is_empty() or "_players_page" in wanted:
		_fresh()
		print("--- _players_page")
		await _players_page()
	Launcher.root = real_root
	await super()

func _parts() -> Array:
	return [_only_one, _each_his_own, _whole_instances, _before_players, _nobody_s, _given_away, _player_gone, _days_for_all, _said_by_older, _instance_gone, _both_thrown]

func _fresh() -> void:
	super()
	Players.entered = ""
	Desk.forced = true

func _build() -> void:
	super()
	first = ""
	lea = Instances.add_player("Léa")
	first = Players.first()
	check(not lea.is_empty() and Instances.player_of(path, Players.view()) == first, "two players: what was there belongs to the first one " + Instances.last_error)
	_as(lea)
	hers = Instances.create("", "Chez Léa", now, Instances.FRESH)
	# Faite dans la même seconde que l'autre : sa date la reconnaît.
	_edit(hers.path_join(Instances.NOTE), func(note: Dictionary) -> void: note.creation = "2026-01-01T00:00:00")
	_add(_tree(hers), "Jardin")
	_add(_tree(hers), "Étang")
	_as(first)

func _as(id: String) -> void:
	check(Players.pass_to(id), "a player's turn " + Players.last_error)

func _names_seen() -> Array:
	var result := Bin.items().map(func(item: Dictionary) -> String: return item.name)
	result.sort()
	return result

func _toss(folder: String, name: String) -> void:
	check(_tree(folder).trash_world(ids[name]), "« %s » goes in the bin: %s" % [name, Bin.last_error])

func _kept_note(name: String) -> Dictionary:
	for item: Dictionary in Bin.items(true):
		if item.name == name:
			return _read(_note_of(item))
	return {}

func _forget_player(name: String) -> void:
	for item: Dictionary in Bin.items(true):
		if item.name == name:
			_edit(_note_of(item), func(note: Dictionary) -> void: note.erase(Players.KEY))

# --- Les parties ---

func _only_one() -> void:
	super._build()
	_toss(path, "Plage")
	var other := Instances.create("", "Autre", now, Instances.FRESH)
	check(Bin.put_instance(other), "an instance too")
	check(not _kept_note("Plage").has(Players.KEY) and not _kept_note("Autre").has(Players.KEY) and not FileAccess.file_exists(Players.file()), "one player: nothing more is written")
	check(_names_seen() == ["Autre", "Plage"] and Bin.others() == 0 and Bin.summary() == "2 choses" and _item("Plage").from == "Essai › Souvenirs › Été", "nothing changes")
	check(Bin.erase_all() and _bin_names().is_empty(), "emptied whole")

func _each_his_own() -> void:
	_build()
	_toss(path, "Plage")
	_as(lea)
	check(Bin.items().is_empty() and Bin.others() == 1 and Bin.summary() == "Autres joueurs : 1 élément", "she only sees that there is something: " + Bin.summary())
	_toss(hers, "Jardin")
	_toss(hers, "Étang")
	check(_kept_note("Plage").get(Players.KEY) == first and _kept_note("Jardin").get(Players.KEY) == lea, "each one is noted with its player")
	check(_names_seen() == ["Jardin", "Étang"] and Bin.others() == 1 and Bin.summary() == "2 choses", "hers, and how many others")
	var his: String = Bin.items(true).filter(func(item: Dictionary) -> bool: return item.name == "Plage")[0].id
	check(Bin.restore(his).is_empty() and Bin.last_error == Bin.NOT_YOURS and not Bin.erase(his) and Bin.last_error == Bin.NOT_YOURS, "another player's thing: neither taken back nor erased, said")
	check(Bin.erase_all() and Bin.items().is_empty() and Bin.others() == 1, "« Tout vider » only erases what is shown")
	_as(first)
	check(_names_seen() == ["Plage"] and Bin.others() == 0 and not _return(_item("Plage")).is_empty() and _placed().has("Plage"), "his is still there, and comes back")

func _whole_instances() -> void:
	_build()
	check(Bin.put_instance(hers), "her instance is thrown away: " + Bin.last_error)
	check(_names_seen().is_empty() and Bin.others() == 1 and _kept_note("Chez Léa").get(Players.KEY) == lea, "only she sees it")
	# Jetée par un bureau 0.1 ou 0.2 : pas de joueur dans la note, mais toujours dans sa propre fiche.
	_forget_player("Chez Léa")
	check(Bin.items().is_empty() and Bin.others() == 1, "thrown by an older desk: its own file still says whose it is")
	_as(lea)
	check(_names_seen() == ["Chez Léa"] and _return(_item("Chez Léa")) == hers and Instances.shown(hers), "she takes it back, still hers")

# Jeté quand il n'y avait qu'une personne, avant que Léa arrive : c'est au premier joueur. Elle ne peut ni le voir, ni le vider, que son instance soit encore là ou non.
func _before_players() -> void:
	super._build()
	_toss(path, "Plage")
	var other := Instances.create("", "Autre", now, Instances.FRESH)
	_edit(other.path_join(Instances.NOTE), func(note: Dictionary) -> void: note.creation = "2026-01-02T00:00:00")
	_add(_tree(other), "Loin")
	_toss(other, "Loin")
	check(Bin.put_instance(other), "a world, then its whole instance: " + Bin.last_error)
	lea = Instances.add_player("Léa")
	first = Players.first()
	check(_names_seen() == ["Autre", "Loin", "Plage"] and Bin.others() == 0, "a second player comes: the first one still sees all of it")
	_as(lea)
	check(Bin.items().is_empty() and Bin.others() == 3 and Bin.summary() == "Autres joueurs : 3 éléments", "she only sees how many: %s" % [_names_seen()])
	check(Bin.erase_all() and Bin.others() == 3, "« Tout vider » takes none of it")
	for item: Dictionary in Bin.items(true):
		check(not Bin.erase(item.id) and Bin.last_error == Bin.NOT_YOURS and Bin.restore(item.id).is_empty() and Bin.last_error == Bin.NOT_YOURS, "« %s »: neither erased nor taken back by her" % item.name)
	_as(first)
	check(_return(_item("Plage")).begins_with(path + "/") and _return(_item("Autre")) == other and _return(_item("Loin")).begins_with(other + "/"), "he takes everything back, each at its place")

# À tous : une instance sans joueur, et les « Anciennes versions du jeu ».
func _nobody_s() -> void:
	_build()
	_edit(path.path_join(Instances.NOTE), func(note: Dictionary) -> void: note.erase(Players.KEY))
	_toss(path, "Plage")
	check(_kept_note("Plage").get(Players.KEY) == "" and _names_seen() == ["Plage"], "from an instance everybody sees: noted so, shown to the first one")
	_as(lea)
	check(_names_seen() == ["Plage"] and Bin.others() == 0 and _item("Plage").from == "Essai › Souvenirs › Été", "and to her, with where it comes from: " + _item("Plage").from)
	check(_return(_item("Plage")).begins_with(path + "/") and _placed().has("Plage"), "it goes back where it was")
	_edit(path.path_join(Instances.NOTE), func(note: Dictionary) -> void: note[Players.KEY] = first)
	# Une note abîmée ne dit plus à qui : seul le premier joueur le voit, et c'est dit aux autres.
	_as(first)
	_toss(path, "Racine")
	for item: Dictionary in Bin.items(true):
		_write(_note_of(item), "{cassé")
	check(_names_seen() == ["Racine"], "a damaged note: the first one always sees it")
	_as(lea)
	check(Bin.items().is_empty() and Bin.others() == 1 and Bin.erase_all() and Bin.others() == 1, "she only sees that there is something, and cannot empty it")
	# La liste des joueurs illisible : tout est visible.
	_as(first)
	_toss(path, "Voisin")
	_as(lea)
	check(Bin.others() == 2, "another one of his")
	var kept := FileAccess.get_file_as_string(Players.file())
	_write(Players.file(), "{cassé")
	check(Bin.items().size() == 2 and Bin.others() == 0, "no list of players: everything is shown")
	_write(Players.file(), kept)

# Léa est supprimée, son instance donnée au premier joueur : ce qu'elle en avait jeté est à lui, pas à tous.
func _given_away() -> void:
	_build()
	_as(lea)
	_toss(hers, "Jardin")
	_as(first)
	var third := Instances.add_player("Tom")
	check(Instances.remove_player(lea, false), "she is removed, her instance goes to the first one: " + Instances.last_error)
	check(_names_seen() == ["Jardin"] and _item("Jardin").from == "Chez Léa", "so does what she had thrown from it: %s" % [_names_seen()])
	_as(third)
	check(Bin.items().is_empty() and Bin.others() == 1, "the third one does not see it")
	_as(first)
	check(_return(_item("Jardin")).begins_with(hers + "/"), "it goes back in that instance")

func _player_gone() -> void:
	_build()
	_as(lea)
	_toss(hers, "Jardin")
	_as(first)
	check(_names_seen().is_empty() and Bin.others() == 1, "hers")
	var third := Instances.add_player("Tom")
	check(Instances.remove_player(lea, true), "she is removed, her instance goes in the bin: " + Instances.last_error)
	check(_names_seen() == ["Chez Léa", "Jardin"] and Bin.others() == 0, "a player who is gone: shown to everybody")
	_as(third)
	check(_names_seen() == ["Chez Léa", "Jardin"], "to the others too")
	check(_return(_item("Chez Léa")) == hers and Instances.shown(hers), "taken back: seen by this player")
	_as(first)
	check(Instances.shown(hers) and _return(_item("Jardin")).begins_with(hers + "/"), "and by the first one; the world goes back in it")

# Au bout des jours, pour tous, qui que soit le joueur choisi ; mais chacun a d'abord vu l'annonce de ce qui est à lui.
func _days_for_all() -> void:
	_build()
	_toss(path, "Plage")
	_as(lea)
	_toss(hers, "Jardin")
	Bin.tidy()
	check(Bin.items(true).all(func(item: Dictionary) -> bool: return item.size > 0), "everybody's is counted")
	Bin.clock = 61 * DAY
	_open_again()
	check(_item("Jardin").announced and not _kept_note("Plage").has("annonce") and Bin.summary() == "1 chose · 1 bientôt effacée", "hers is announced to her; his waits for him")
	Bin.clock += DAY + 60
	_open_again()
	Bin.clock += 30 * DAY
	_open_again()
	check(Bin.items().is_empty() and Bin.others() == 1, "hers is erased; his never without a word, even a month later")
	_as(first)
	_open_again()
	check(_item("Plage").announced and Bin.summary() == "1 chose · 1 bientôt effacée", "he comes back: announced")
	_as(lea)
	Bin.clock += DAY + 60
	_open_again()
	check(_bin_names().is_empty(), "then erased another day, whoever is there")

# Annoncé par un ancien bureau, ou un ancien jeu, qui ne connaît pas les joueurs : celui à qui c'est ne l'a peut-être pas vu.
func _said_by_older() -> void:
	_build()
	_toss(path, "Plage")
	_as(lea)
	Bin.clock = 61 * DAY
	for item: Dictionary in Bin.items(true):
		_edit(_note_of(item), func(note: Dictionary) -> void: note.annonce = Bin._now())
	Bin.clock += 2 * DAY
	_open_again()
	check(Bin.others() == 1, "announced by an older program: not erased while another player is there")
	_as(first)
	_open_again()
	check(_item("Plage").get("announced") == true, "he comes back: announced to him")
	Bin.clock += DAY + 60
	_as(lea)
	_open_again()
	check(_bin_names().is_empty(), "then erased another day")

# Un ancien bureau a jeté son monde, puis toute son instance : rien ne le dit plus que l'instance, ici elle aussi.
func _both_thrown() -> void:
	_build()
	_as(lea)
	_toss(hers, "Jardin")
	check(Bin.put_instance(hers), "her world, then her whole instance: " + Bin.last_error)
	_forget_player("Jardin")
	check(_names_seen() == ["Chez Léa", "Jardin"] and Bin.others() == 0, "she sees both: %s" % [_names_seen()])
	_as(first)
	check(_names_seen().is_empty() and Bin.others() == 2, "the first player sees neither: %s" % [_names_seen()])

func _instance_gone() -> void:
	_build()
	_as(lea)
	_toss(hers, "Jardin")
	_as(first)
	Store.delete_folder(hers)
	check(not DirAccess.dir_exists_absolute(hers) and _names_seen().is_empty() and Bin.others() == 1, "her instance is gone: her world is still hers")
	_as(lea)
	check(_names_seen() == ["Jardin"] and Bin.restore(_item("Jardin").id).is_empty() and Bin.needs_place, "and she chooses where to put it")

# --- La page ---

func _players_page() -> void:
	root.size = Vector2i(1280, 720)
	_build()
	_toss(path, "Plage")
	_toss(path, "Racine")
	_as(lea)
	var page: Control = load("res://scripts/launcher/trash_page.gd").new()
	root.add_child(page)
	page.open()
	check(page.rows.is_empty() and page.status.text == "Autres joueurs : 2 éléments", "nothing of hers: one line for the others: " + page.status.text)
	_toss(hers, "Jardin")
	page.open()
	check(page.rows.size() == 1 and page.status.text.ends_with("Autres joueurs : 2 éléments") and not page.status.text.contains("Premier"), "hers, then that line, without a name")
	page.ask_empty()
	check(page.questions.text.text.begins_with("1 monde."), "« Tout vider » counts only what is shown: " + page.questions.text.text)
	page.questions.close()
	page._erase_all(page.rows.keys())
	await _done(page)
	check(page.rows.is_empty() and Bin.others() == 2, "and erases only that")
	# Jeté par un bureau 0.1 ou 0.2, qui ne connaît pas les joueurs : son instance dit à qui il est.
	_forget_player("Plage")
	page.open()
	check(page.rows.is_empty() and page.status.text.ends_with("Autres joueurs : 2 éléments"), "thrown by an older desk: still not hers: " + page.status.text)
	page.free()
