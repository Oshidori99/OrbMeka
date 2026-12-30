extends Node
# Partie 10 du banc (raccourcis.py, 0.1.3.11, #451, #497) : fait agir un VRAI programme, OrbMeka.exe ou OrbMeka-Bureau.exe, de l'intérieur. Ils refusent « --script » et
# « --main-pack », mais lisent un fichier override.cfg posé à côté d'eux : il ajoute ce script à leur départ, et rien d'autre ne change (même programme, mêmes scripts).
# Il appuie sur leurs vrais boutons, sur leur vrai écran, dessiné sur un bureau de Windows que personne ne voit (bureaux.py : BureauAPart).
# ESSAI_PILOTE (variable de Windows, donnée aussi à ce qu'ils ouvrent) : le dossier des demandes. <numéro du programme>.vu : il est là ; <numéro>-<n>.demande : quoi
# faire ; <numéro>-<n>.reponse : ce qui s'est passé, avec l'état de l'écran.
# Sécurité : des données hors de .godot/essais/v/, et le programme s'arrête aussitôt. La souris n'est jamais gardée.
const TRIALS := "/.godot/essais/v/"
const LONGEST_MS := 90000
var place := OS.get_environment("ESSAI_PILOTE").replace("\\", "/")
var pid := OS.get_process_id()
var number := 1
var busy := false
var kill_when := ""
var start_here := ""
# Ce que disait la question avant d'être acceptée (« jeter »).
var said := ""

func _init() -> void:
	name = "Pilote"
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not (OS.get_user_data_dir().replace("\\", "/") + "/").contains(TRIALS) or not (place + "/").contains(TRIALS):
		OS.kill(pid)

func _ready() -> void:
	_write("%d.vu" % pid, {"numero": pid, "programme": OS.get_executable_path(), "version": ProjectSettings.get_setting("application/config/version"), "bureau": OS.has_feature("bureau"),
		"mots": OS.get_cmdline_user_args(), "gardien": "--gardien" in OS.get_cmdline_user_args()})

func _process(_delta: float) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _kill_now():
		return
	var asked := place.path_join("%d-%d.demande" % [pid, number])
	if busy or not FileAccess.file_exists(asked):
		return
	# Un fichier tenu un instant par un autre programme se lit vide, sans erreur : relu à l'image suivante, jamais pris pour une demande faite.
	var read := JSON.new()
	if read.parse(FileAccess.get_file_as_string(asked)) != OK or not read.data is Dictionary:
		return
	busy = true
	var action: Dictionary = read.data
	var answer := place.path_join("%d-%d.reponse" % [pid, number])
	number += 1
	var why: String = await _do(action)
	_write(answer.get_file(), {"ok": why.is_empty(), "erreur": why, "etat": state()})
	busy = false

func _write(file: String, data: Dictionary) -> void:
	var path := place.path_join(file)
	var out := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	out.store_string(JSON.stringify(data))
	out.close()
	DirAccess.rename_absolute(path + ".tmp", path)

# --- Regarder ---

func instances() -> GDScript:
	return load("res://scripts/launcher/instances.gd")

func screen() -> Node:
	return get_tree().root.get_node_or_null("StartScreen")

func app() -> Control:
	var at := screen()
	return at.app if at != null and at.app != null and is_instance_valid(at.app) and not at.app.is_queued_for_deletion() else null

func settled() -> bool:
	return app() != null and not screen().layer.visible

func world_open() -> bool:
	return settled() and is_instance_valid(app().active_world) and app().page == "playing"

# Le jeu est revenu, ou resté, dans les menus : ni passage, ni chargement, ni visite.
func at_rest() -> bool:
	return settled() and not is_instance_valid(app().active_world) and app().loading_id.is_empty() and app().page != "loading" and (not "going" in instances() or instances().going.is_empty())

# Ce qui est écrit à l'écran sous ce nœud.
func words(inside: Node) -> Array:
	return inside.find_children("*", "", true, false).filter(func(node: Node) -> bool: return (node is Label or node is RichTextLabel or node is Button) and node.is_visible_in_tree() and not node.text.is_empty()).map(func(node: Node) -> String: return node.text)

func question() -> Control:
	var at := screen()
	if at == null:
		return null
	for each: Variant in [at.get("phrase"), at.launcher_page.get("worlds") if at.launcher_page != null else null, at.instances_page.get("questions") if at.get("instances_page") != null else null]:
		if each is Control and each.is_visible_in_tree():
			return each
	return null

func state() -> Dictionary:
	var result := {"numero": pid, "version": ProjectSettings.get_setting("application/config/version"), "donnees": OS.get_user_data_dir().replace("\\", "/")}
	var at := screen()
	if at == null:
		return result
	var here := instances()
	result.merge({"ici": here.here, "choisie": here.chosen, "ecran": at.page, "en_visite": here.going if "going" in here else {}, "dit_avant": said, "question": words(question()) if question() != null else []})
	if OS.has_feature("bureau"):
		if at.instances_page != null:
			result.merge({"dit": at.instances_page.status.text, "instances": at.instances_page.rows.keys()})
		return result
	if app() == null:
		return result
	var game := app()
	var window := get_tree().root
	result.merge({"mots": OS.get_cmdline_user_args(), "leger": game.settings.is_light() if game.settings.has_method("is_light") else null, "fenetre": [window.position.x, window.position.y, window.size.x, window.size.y, window.mode]})
	result.merge({"page": game.page, "personnage": game.settings.values.get("character", ""), "message": game.list_message.text, "sous_la_liste": game.world_line.text})
	if game.page == "copies_question":
		result.question = [game.question_message.text] + words(game.question_choices)
	elif game.page == "old_world_confirm":
		result.question = [game.old_world_message.text]
	if game.page == "worlds":
		result.lignes = range(game.world_list.item_count).map(func(index: int) -> Dictionary:
			var mark: Dictionary = game.world_marks[index] if index < game.world_marks.size() else {}
			return {"nom": game.world_names[index] if index < game.world_names.size() else game.world_list.get_item_text(index), "entree": str(game.world_list.get_item_metadata(index)), "a_droite": mark.get("text", ""), "instance": mark.get("place", ""), "choisie": game.world_list.is_selected(index)})
	if is_instance_valid(game.active_world):
		var world: Node = game.active_world
		result.monde = {"nom": world.world_name, "graine": world.terrain_seed, "dossier": world.save_folder, "ou": [world.player.global_position.x, world.player.global_position.y, world.player.global_position.z], "personnage": world.player.character,
			"creuses": world.terrain.changes.size(), "jour": world.day_count, "heure": world.day_time, "attend": world.terrain.get("waiting_count"), "tombe": world.terrain.unstable.size(), "sable": sand(world),
			"mode": world.game_mode, "inventaire": world.inventory.to_dict(), "au_sol": world.ground.to_array() if is_instance_valid(world.ground) else []}
	return result

# Le sable ajouté par le joueur : combien de grains, le plus bas et le plus haut.
func sand(world: Node) -> Array:
	var kind: int = load("res://scripts/terrain/smooth_terrain.gd").SAND
	var rows: Array = world.terrain.changes.keys().filter(func(point: Vector3i) -> bool: return world.terrain.materials.get(point, -1) == kind and world.terrain.solid(point)).map(func(point: Vector3i) -> int: return point.y)
	return [rows.size(), rows.min(), rows.max()] if not rows.is_empty() else [0, 0, 0]

# --- Agir ---

func wait_for(done: Callable, most := LONGEST_MS) -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < most:
		if done.call():
			return true
		await get_tree().process_frame
	return false

func frames(count: int) -> void:
	for index in range(count):
		await get_tree().process_frame

func press(inside: Node, start: String) -> bool:
	for button: Button in inside.find_children("*", "Button", true, false):
		if not button.is_visible_in_tree() or button.disabled or button.is_queued_for_deletion():
			continue
		var said := [button.text, button.accessibility_name] + button.find_children("*", "", true, false).filter(func(node: Node) -> bool: return node is Label or node is RichTextLabel).map(func(node: Node) -> String: return node.text)
		if said.any(func(each: String) -> bool: return each.begins_with(start)):
			if button.toggle_mode:
				button.button_pressed = true
			button.pressed.emit()
			return true
	return false

# La ligne de ce nom : un raccourci si link, sinon un vrai monde.
func pick(called: String, link: bool) -> String:
	var game := app()
	if game == null:
		return "pas de menus"
	if game.page != "worlds":
		game.show_page("worlds")
		await frames(2)
	# Un monde rangé dans un dossier (« Versions sécurisées ») : la page y va.
	for each: Dictionary in game._tree().worlds if not link and game.has_method("_tree") and game.get("real_folders") else []:
		if each.name == called:
			game._show_worlds(each.id, "", true)
			await frames(3)
	for index in range(game.world_list.item_count):
		var entry := str(game.world_list.get_item_metadata(index))
		var tip: String = game.world_list.get_item_tooltip(index)
		if entry.begins_with("raccourci:") == link and (tip.get_slice("\n", 0) == called or game.world_list.get_item_text(index).begins_with(called)):
			game.world_list.select(index)
			game._update_world_actions()
			await frames(1)
			return ""
	return "pas de ligne « %s » : %s" % [called, range(game.world_list.item_count).map(func(index: int) -> String: return game.world_list.get_item_text(index))]

func click(button: Button) -> String:
	if button.disabled or not button.is_visible_in_tree():
		return "le bouton « %s » est éteint" % button.text
	button.pressed.emit()
	await frames(2)
	return ""

func _do(action: Dictionary) -> String:
	match str(action.faire):
		"etat":
			pass
		"pret":
			# Le jeu est à son accueil, ou le bureau à son écran, et plus rien ne travaille.
			if not await wait_for(func() -> bool: return question() != null or (at_rest() if not OS.has_feature("bureau") else screen() != null and screen().launcher_page != null and _calm())):
				return "pas prêt"
			await frames(5)
			# Une nouveauté du jeu, dite une seule fois : elle n'est pas l'objet de ces essais.
			if app() != null and "_world_asked" in app():
				app()._world_asked = true
		"mondes":
			app().show_page("worlds")
			await frames(3)
		"attendre_monde":
			# oui : ce que répond le joueur si le jeu demande avant d'ouvrir (un monde d'une version plus récente) ; la question est dans « dit_avant ».
			if action.has("oui"):
				await wait_for(func() -> bool: return world_open() or app() != null and app().page == "copies_question")
				if app() != null and app().page == "copies_question":
					said = app().question_message.text
					if not press(app().question_choices, action.oui):
						return "pas de bouton « %s » : %s" % [action.oui, words(app().question_choices)]
			if not await wait_for(world_open):
				return "aucun monde ouvert : %s" % [state()]
			await frames(20)
		"attendre_repos":
			if not await wait_for(at_rest):
				return "le jeu n'est pas revenu"
			await frames(5)
		"creer":
			app().show_page("create")
			app().name_field.text = action.nom
			app().seed_field.text = str(int(action.graine))
			if action.has("mode"):
				app().set_create_game_mode(action.mode)
			app().create_named_world()
			if not await wait_for(world_open):
				get_tree().root.get_texture().get_image().save_png(place.path_join("rate.png"))
				return "monde pas ouvert : %s, %s" % [state(), words(app())]
			await frames(20)
		"choisir_raccourci":
			return await pick(action.nom, true)
		"ouvrir", "ouvrir_raccourci":
			var link: bool = action.faire == "ouvrir_raccourci"
			var wrong := await pick(action.nom, link)
			start_here = instances().here
			if wrong.is_empty():
				wrong = await click(app().open_button)
			return wrong
		"double_clic":
			# Sur un raccourci, même quand « Ouvrir » est éteint.
			var wrong := await pick(action.nom, true)
			if not wrong.is_empty():
				return wrong
			start_here = instances().here
			app().world_list.item_activated.emit(app().world_list.get_selected_items()[0])
			await frames(5)
		"repondre":
			await frames(2)
			var where: Node = question() if question() != null else (app().question_choices if app() != null and app().page == "copies_question" else screen().root if app() == null else app())
			if not press(where, action.mots):
				return "pas de bouton « %s » : %s" % [action.mots, words(where)]
			await frames(3)
			if OS.has_feature("bureau"):
				await wait_for(func() -> bool: return screen() != null and _calm())
		"changer":
			# Le joueur se déplace et creuse : sa position, et une zone de terrain.
			var world: Node = app().active_world
			var step: float = load("res://scripts/terrain/smooth_terrain.gd").STEP
			var at := Vector3(action.x, 0, action.z)
			world._apply_terrain({Vector3i(roundi(at.x / step), roundi(world.terrain.height_at(at.x, at.z) / step), roundi(at.z / step)): [load("res://scripts/terrain/smooth_terrain.gd").DUG, -1]})
			world.player.global_position = Vector3(at.x + 2.0, world.terrain.height_at(at.x + 2.0, at.z) + 1.0, at.z)
			await frames(10)
		"heure":
			# Comme le joueur la règle ; jour : 0, le premier.
			var world: Node = app().active_world
			if not world.set_day(int(action.jour) + 1) or not world.set_clock(int(action.h), int(action.m)):
				return "l'heure ne se règle pas"
			await frames(5)
		"distance":
			# 0.1.4 (#156) : en zones de 8 m.
			app().active_world.set_terrain_distance(int(action.zones))
			await frames(3)
		"aller":
			var world: Node = app().active_world
			world.player.global_position = Vector3(action.x, world.terrain.height_at(action.x, action.z) + 1.0, action.z)
			await frames(int(action.get("images", 60)))
		"sable":
			# Un bloc de sable en l'air, à 4 m du sol.
			var world: Node = app().active_world
			var smooth := load("res://scripts/terrain/smooth_terrain.gd")
			var low := Vector3i(roundi(action.x / smooth.STEP), roundi(world.terrain.height_at(action.x, action.z) / smooth.STEP) + 8, roundi(action.z / smooth.STEP))
			var block := {}
			for index in range(6 * 3 * 5):
				block[low + Vector3i(index % 6, (index / 6) % 3, index / 18)] = [smooth.ADDED, smooth.SAND]
			world._apply_terrain(block)
			await frames(int(action.get("images", 120)))
		"donner":
			# Dans l'inventaire du joueur, comme s'il les ramassait.
			for each: Dictionary in action.objets:
				var given: Dictionary = {"objet": each.objet, "pile": each.pile.map(func(one: Dictionary) -> Dictionary: return one.duplicate())} if each.has("pile") else {"objet": each.objet, "nombre": int(each.nombre)}
				if app().active_world.inventory.add(given) != load("res://scripts/items/inventory.gd").count(given):
					return "« %s » n'entre pas" % each.objet
			await frames(3)
		"tas":
			# 0.1.4 (#515) : ce qui ne rentre plus dans l'inventaire, derrière le joueur.
			if app().active_world.put_behind({"objet": action.objet, "nombre": int(action.nombre)}, 0, app().active_world.player.global_position + Vector3.UP) != int(action.nombre):
				return "pas tout au sol"
			await frames(60)
		"ramasser":
			# Autant de fois R en visant cet objet au sol.
			var world: Node = app().active_world
			for time in int(action.fois):
				var index := -1
				for at in world.ground.entries.size():
					if world.ground.entries[at].item.objet == action.objet:
						index = at
						break
				if index < 0:
					return "plus de « %s » au sol" % action.objet
				if not world.pick_up({"collider": world.ground.bodies[index], "position": world.ground.entries[index].position}):
					return "« %s » ne se ramasse pas" % action.objet
				await frames(2)
		"mettre_a_jour":
			# 0.1.4 (#260) : « Mettre à jour ce monde », puis « Créer ». couper : tué juste après la création, avant la première ouverture.
			var wrong := await pick(action.nom, false)
			if not wrong.is_empty():
				return wrong
			wrong = await click(app().update_button)
			if not wrong.is_empty() or app().page != "create":
				return wrong if not wrong.is_empty() else "pas la page de création : %s" % app().list_message.text
			said = app().name_field.text
			app().create_named_world()
			if action.get("couper", false):
				OS.kill(pid)
			if not await wait_for(world_open):
				return "monde pas ouvert : %s" % [state()]
			await frames(20)
		"sable_pose":
			if not await wait_for(func() -> bool: return world_open() and app().active_world.terrain.unstable.is_empty(), 20000):
				return "le sable tombe encore"
			await frames(5)
		"quitter_monde":
			# 0.1.4 (#196) : F1 mène toujours à « Mes mondes » ; bouton : « Sauvegarder et quitter », du menu Échap, qui mène à l'accueil.
			var choices: Variant = app().get("pause_saves")
			if choices != null and not action.get("bouton", false):
				app().return_to_worlds()
				await frames(3)
				return ""
			app().pause_game()
			await frames(3)
			return await click(app().pause_leave_button if choices == null else choices.save_leave_button)
		"renommer":
			var wrong := await pick(action.nom, false)
			if not wrong.is_empty():
				return wrong
			app().request_rename()
			app().rename_field.text = action.vers
			app().confirm_rename()
			await frames(3)
			return app().rename_error.text if app().page != "worlds" else ""
		"jeter":
			var wrong := await pick(action.nom, false)
			if not wrong.is_empty():
				return wrong
			app().request_delete()
			said = app().delete_message.text
			await frames(2)
			wrong = await click(app().delete_confirm_button)
			return wrong if app().page == "worlds" else app().delete_message.text
		"reglages":
			# Paramètres → Vidéo → Qualité. choix : [[réglage, option]…] ; faire : une qualité du joueur, avec les réglages du moment ; prendre : la choisir (0.1.4, #488).
			app().show_page("settings")
			app().show_settings_section("video")
			app().show_settings_page("Qualité")
			await frames(3)
			for each: Array in action.get("choix", []):
				app()._choose(each[0], each[1])
				await frames(2)
			if action.has("creer"):
				app().quality_folder = ""
				if not str(action.dossier).is_empty():
					app().qualities.make_folder("", action.dossier)
					app().qualities.read_all()
					app()._enter_quality_folder(action.dossier)
				app()._ask_quality("nouvelle")
				app().quality_field.text = action.creer
				app().commit_quality_name()
			if action.has("prendre"):
				app().take_quality(action.prendre)
			await frames(3)
			var now: Dictionary = app().settings.values
			said = JSON.stringify({"message": app().settings_message.text, "choisie": app().settings.named_shown() if "named" in app().settings else null, "modifiee": app().quality_modified() if app().has_method("quality_modified") else null,
				"perso": app().settings.custom_quality, "qualite": now.quality, "reglages": app().settings._quality_part(now)})
			app().show_page("worlds")
			await frames(3)
		"dupliquer":
			var wrong := await pick(action.nom, false)
			if not wrong.is_empty():
				return wrong
			app().duplicate_selected_world()
			await frames(10)
			await wait_for(at_rest)
			said = app().list_message.text
		"remettre":
			# Dans la Poubelle du bureau.
			screen().open("trash")
			var bin: Control = screen().trash_page
			await frames(5)
			await wait_for(func() -> bool: return not bin.busy and not bin._measuring)
			var found: Array = bin.rows.values().filter(func(row: Dictionary) -> bool: return row.item.name == action.nom)
			if found.size() != 1:
				return "%d fois « %s » dans la Poubelle" % [found.size(), action.nom]
			bin.restore(found[0].item.id)
			await frames(5)
			await wait_for(func() -> bool: return not bin.busy)
			await frames(5)
			said = bin.status.text if bin.get("status") != null else ""
			return str(bin.wrong) if bin.get("wrong") else ""
		"enlever_raccourci":
			var wrong := await pick(action.nom, true)
			if not wrong.is_empty():
				return wrong
			app().request_delete()
			await frames(2)
			return "" if press(app().question_choices, "Enlever") else "pas de question"
		"tuer_quand":
			start_here = instances().here
			kill_when = action.quoi
			if not get_tree().process_frame.is_connected(_kill_now):
				get_tree().process_frame.connect(_kill_now)
		"quitter":
			app().quit_game()
		"apparence":
			app().settings.values.theme_mode = action.mode
			app().apply_appearance()
			await frames(3)
		"capture":
			await frames(10)
			get_tree().root.get_texture().get_image().save_png(place.path_join(action.fichier))
		# --- Le bureau ---
		"instance_creer":
			screen().open("instances")
			await wait_for(_calm)
			var asked: Control = screen().instances_page.questions
			screen().instances_page.launcher_page.ask_new_instance(action.version, "instances", asked)
			asked.name_field.text = action.nom
			if not press(asked, "Créer"):
				return "pas de « Créer » : %s" % [words(asked)]
			await wait_for(_calm)
		"raccourci":
			# « Copier des mondes » de l'instance « vers », onglet « Apporter », le monde coché, puis « Raccourci ».
			screen().open("instances")
			await wait_for(_calm)
			var page: Control = screen().instances_page
			page.rows[action.vers].worlds.pressed.emit()
			await frames(2)
			press(page.questions, "Apporter des mondes")
			await frames(2)
			press(page.questions, "%s · " % instances().name_of(action.de))
			await frames(2)
			for each: Array in page.questions._shown:
				each[0].button_pressed = each[1].name == action.monde
			if not press(page.questions, "Raccourci"):
				return "pas de « Raccourci » : %s" % [words(page.questions)]
			await wait_for(_calm)
			return "" if page.status.text.contains("1 raccourci") else page.status.text
		"jouer_version":
			# La fusée de sa ligne, puis le triangle vert de cette version : l'instance y passe, et le jeu s'ouvre. Il y a peut-être des questions avant.
			screen().open("instances")
			await wait_for(_calm)
			screen().instances_page.rows[action.instance].launcher.pressed.emit()
			await wait_for(func() -> bool: return screen() != null and screen().page == "launcher" and _calm())
			await frames(3)
			if instances().chosen != action.instance:
				return "le launcher est celui de « %s »" % instances().chosen
			screen().launcher_page.play_version(action.version)
			await frames(5)
		"jouer":
			screen().open("instances")
			await wait_for(_calm)
			screen().instances_page.rows[action.instance].play.pressed.emit()
			await frames(30)
		"reprendre":
			# De la Poubelle, à sa place : le bouton de sa ligne.
			screen().open("trash")
			var bin: Control = screen().trash_page
			await wait_for(func() -> bool: return not bin.rows.is_empty() and not bin.busy)
			for id: String in bin.rows:
				if bin.rows[id].item.name == action.nom:
					bin.rows[id].restore.pressed.emit()
					await wait_for(func() -> bool: return not bin.busy)
					await frames(5)
					return "" if bin.wrong.is_empty() else bin.wrong
			return "pas dans la Poubelle : %s" % [bin.rows.values().map(func(row: Dictionary) -> String: return row.item.name)]
		_:
			return "inconnu : %s" % action.faire
	return ""

func _calm() -> bool:
	var page: Control = screen().launcher_page
	var list: Control = screen().instances_page
	return page != null and page.thread == null and not page.moving and (list == null or list._counter == null or not list._counter.is_alive())

# --- S'arrêter d'un coup, au moment voulu : comme une coupure ---

# Aussi au tout début d'une image (process_frame) : le jeu d'une instance peut s'effacer, et l'autre arriver, entre deux _process.
func _kill_now() -> bool:
	if kill_when.is_empty() or not _is_time():
		return false
	_write("%d.tue" % pid, {"quand": kill_when, "ici": instances().here})
	OS.kill(pid)
	return true

func _is_time() -> bool:
	var here: String = instances().here
	var at := screen()
	var gone: bool = "going" in instances() and not instances().going.is_empty()
	var leaving: bool = gone and instances().going.has("id")
	match kill_when:
		"aller : le jeu de B s'efface":
			return leaving and here == start_here and at != null and at.app == null
		"aller : juste entré dans A":
			return leaving and here != start_here
		"aller : le monde se charge":
			return gone and app() != null and not app().loading_id.is_empty()
		"aller : le monde vient de s'ouvrir":
			return gone and app() != null and is_instance_valid(app().active_world)
		"pendant la visite":
			return world_open()
		"retour : le jeu de A s'efface":
			return gone and not leaving and here == start_here and at != null and at.app == null
		"retour : juste revenu dans B":
			return here != start_here and at != null and at.app == null
	return false
