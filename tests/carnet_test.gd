extends SceneTree
# 0.0.8.16 (#208), refait en onglets en 0.1.1.1 (#272, #325, demandes de l'utilisateur) : Carnet de route (C, avant O + C ; menu
# Échap) :
# - quatre onglets : Fabrication (d'abord), Commandes, Récupérer, Animaux ; les trois premiers : un arbre depuis « Départ » :
#   la première suite d'une case à sa droite, sur la même ligne ; les autres (et « dessous ») sous elle, dans sa colonne ;
#   deux cases jamais l'une sur l'autre ; aucune ligne sur une case, ni sur une autre ligne ;
# - un clic : les détails ; coches (actions faites, objets sur soi), cases pas encore possibles plus pâles,
#   « Réinitialiser » (deux clics), rappel la première fois, enregistré par monde ; vue déplaçable et molette, « Revenir au
#   début » ;
# - 0.1.2.5 (#433) : une branche à part « Créatif et développeur », en bas de Commandes : panneau de commandes, voler, boussoles ;
# - page Animaux : en Survie, une ombre et « ? » pour une espèce jamais rencontrée ; en Créatif, toutes ; souvenirs.
const Essais = preload("res://tools/essais.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const Controls = preload("res://scripts/menus/controls.gd")
const Carnet = preload("res://scripts/items/carnet.gd")
const CarnetUI = preload("res://scripts/items/carnet_ui.gd")
const UiTheme = preload("res://scripts/menus/ui_theme.gd")
const AnimalsPage = preload("res://scripts/items/carnet_animaux.gd")
const Animals = preload("res://scripts/animals/animals.gd")
const Species = preload("res://scripts/animals/animal_species.gd")
const Card = preload("res://scripts/animals/animal_card.gd")
const TREES := ["fabrication", "commandes", "recuperer"]
# Cases d'avant les onglets (0.0.9.61) : leurs coches sont dans les joueur.json des mondes existants.
const OLD_IDS := ["deplacer", "inventaire", "actions", "fabrication", "detecteur", "manger", "jeter", "cailloux", "fibres", "branche", "recuperer", "planter", "ronronnelle", "brioche", "pelote", "balle", "cachette", "fiche_animal", "detecteur_animaux", "tresser", "eclat", "cordelette", "sac", "sac_sol", "tete", "fendre", "navette", "assembler", "hache", "pioche", "ecorce", "feu_monte", "archet", "feu", "torche", "defeuiller", "detresser", "ecorcer", "eplucher", "relier", "defaire", "epieu", "durcir", "gourdin", "lancer", "viande", "cuire"]
var checks := 0
var failures := 0

func _initialize() -> void:
	Essais.du_test("carnet")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func frames(count: int) -> void:
	for i in range(count):
		await process_frame

func place(id: String) -> Vector2:
	return Carnet.place_of(Carnet.node(id))

func tab_nodes(tab: String) -> Array:
	return Carnet.NODES.filter(func(entry): return entry.onglet == tab)

func tab_ids(tab: String) -> Array:
	return ["depart"] + tab_nodes(tab).map(func(entry): return entry.id)

func after(parent: String, tab: String) -> Array:
	return tab_nodes(tab).filter(func(entry): return entry.parent == parent).map(func(entry): return entry.id)

# Les suites qui vont sous leur case : toutes sauf la première, et la première aussi si elle est « dessous ».
func below(parent: String, tab: String) -> Array:
	var following := after(parent, tab)
	return following.filter(func(id): return id != following[0] or Carnet.node(id).get("dessous", false))

# La dernière case de la colonne qui dépend de celle-ci (elle-même si rien n'est dessous).
func bottom(id: String, tab: String) -> String:
	var under := below(id, tab)
	return id if under.is_empty() else bottom(under[-1], tab)

# Chaque case est la suite de celle d'avant dans la liste.
func chain(ids: Array) -> bool:
	for i in range(1, ids.size()):
		if Carnet.node(ids[i]).get("parent", "") != ids[i - 1]:
			return false
	return true

# Ces cases sont l'une sous l'autre, dans cet ordre.
func column(ids: Array) -> bool:
	for i in range(1, ids.size()):
		if place(ids[i]).x != place(ids[0]).x or place(ids[i]).y <= place(ids[i - 1]).y:
			return false
	return true

func on_right(id: String, of: String) -> bool:
	return place(id) == place(of) + Vector2(1, 0)

func _run() -> void:
	_data()
	_places()
	_book()
	await _in_world()
	await _screen()
	print("RESULT: %d notebook checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

# --- Données : les onglets et leurs cases. ---
func _data() -> void:
	var unique := {}
	for entry: Dictionary in Carnet.NODES:
		unique[entry.id] = true
	check(unique.size() == Carnet.NODES.size(), "every case different")
	check(Carnet.TABS.map(func(tab): return tab.id) == TREES + [Carnet.ANIMALS_TAB] and Carnet.TABS.map(func(tab): return tab.nom) == ["Fabrication", "Commandes", "Récupérer", "Animaux"], "four tabs, Fabrication first")
	check(Carnet.TABS.all(func(tab): return CarnetUI.picture(tab.image) != null), "every tab: a picture")
	check(Carnet.NODES.all(func(entry): return CarnetUI.picture(entry.image) != null and entry.nom.split(" ").size() <= 3 and not entry.touches.is_empty() and not entry.details.is_empty()), "every case: a picture, two or three words, its keys and details")
	check(Carnet.NODES.all(func(entry): return TREES.has(entry.onglet) if entry.id != "depart" else entry.onglet == "" and entry.parent == ""), "every case in one of the three trees (Départ in all of them)")
	var lost: Array = Carnet.NODES.filter(func(entry): return entry.id != "depart" and not tab_ids(entry.onglet).has(entry.parent)).map(func(entry): return entry.id)
	check(lost.is_empty(), "every case linked to another one of the same tab (%s)" % str(lost))
	# En faisant toujours ce qui est possible, on finit tout : aucune case n'attend l'impossible.
	var book := Carnet.new()
	var going := true
	while going:
		going = false
		for entry: Dictionary in Carnet.NODES:
			if not book.is_done(entry.id) and book.is_open(entry.id):
				going = book.mark(entry.id) or going
	var stuck: Array = Carnet.NODES.filter(func(entry): return not book.is_done(entry.id)).map(func(entry): return entry.id)
	check(stuck.is_empty(), "step by step, every case can be reached (%s)" % str(stuck))
	check(chain(["depart", "tresser", "eclat", "tete", "fendre", "assembler", "hache", "relier"]) and chain(["assembler", "pioche", "defaire"]) and Carnet.node("tresser").onglet == "fabrication", "Fabrication: from the string to the axe and the pickaxe, easiest first")
	check(chain(["tresser", "cordelette", "sac", "sac_sol"]) and Carnet.node("navette").parent == "fendre" and Carnet.node("navette").objets == ["navette"], "Ficelle → Cordelette → Sac en filet → Sac au sol; Navette after Fendre")
	check(chain(["eclat", "feu_monte", "archet"]) and Carnet.before(Carnet.node("feu")) == "archet" and ["torche", "cuire", "durcir"].all(func(id): return Carnet.before(Carnet.node(id)) == "feu") and Carnet.node("feu_monte").details.contains("NOURRIR LE FEU"), "fire: camp fire, bow drill, lighting it, then torch, cooking, hardening; how to feed it explained")
	check(["detresser", "pelote", "balle"].all(func(id): return Carnet.node(id).parent == "tresser" and Carnet.node(id).onglet == "fabrication"), "Détresser, Pelote and Balle after Ficelle")
	check(chain(["depart", "deplacer", "inventaire", "actions"]) and chain(["inventaire", "fabrication", "detecteur"]) and Carnet.node("deplacer").onglet == "commandes", "Commandes: moving first, then the inventory, the actions, crafting and its detector")
	# 0.1.2.5 (#433, demande de l'utilisateur) : la branche « Créatif et développeur », dans cet ordre.
	check(chain(["depart", "creatif", "panneau", "voler", "detecteur_animaux"]) and Carnet.CREATIVE_HEAD == "creatif" and after("depart", "commandes") == ["deplacer", "creatif"] and after("detecteur_animaux", "commandes").is_empty(), "Commandes, apart: Créatif et développeur, then the command panel, flying, the compasses")
	check(Carnet.before(Carnet.node("panneau")) == "depart" and Carnet.before(Carnet.node("voler")) == "creatif" and Carnet.before(Carnet.node("detecteur_animaux")) == "creatif", "the panel opens in every world; flying and the compasses only need Créatif")
	check(Carnet.node("voler").touches == "Espace deux fois" and Controls.label(Controls.default_for("fly")) == "Espace → Espace" and not Carnet.node("deplacer").details.contains("voler"), "flying: its true key, and only told there")
	var told: String = Carnet.node("creatif").details
	check(told.contains("Monde → Partie → Mode de jeu") and told.contains("Attributs → Passer ce monde en mode développeur"), "how to get Créatif and the developer mode")
	# Les temps se règlent (#435) : plus de secondes écrites pour un geste.
	var seconds := RegEx.create_from_string("[0-9] s[ :.,]")
	var timed: Array = Carnet.NODES.filter(func(entry): return not entry.id in ["lancer", "balle"] and seconds.search(entry.details) != null).map(func(entry): return entry.id)
	check(timed.is_empty() and ["fibres", "eclat", "navette"].all(func(id): return not Carnet.node(id).details.to_lower().contains("deux fois plus vite")), "no time that can change is written (%s)" % str(timed))
	check(chain(["depart", "cailloux", "fibres", "branche"]) and Carnet.node("cailloux").onglet == "recuperer" and Carnet.node("defeuiller").onglet == "recuperer", "Récupérer: pebbles, fibres, branch, easiest first")
	# Les touches écrites sont celles des réglages de départ.
	check(Controls.ACTIONS.notebook.default.key == KEY_C and not Controls.ACTIONS.notebook.default.has("second"), "C alone opens it (0.1.2.3, modifiable)")
	check(Carnet.node("inventaire").touches == "I" and Controls.ACTIONS.inventory.default.key == KEY_I and not Controls.ACTIONS.inventory.default.has("second"), "Inventaire: « I », the true key")
	check(Carnet.node("fabrication").touches == "F" and Controls.ACTIONS.crafting.default.key == KEY_F and not Controls.ACTIONS.crafting.default.has("second"), "Fabrication: « F », the true key")
	# 0.1.1.1 : toutes les commandes du carnet, avec leurs vraies touches (aucune ancienne ne peut rester).
	var stale := []
	for pair in [["deplacer", "crouch"], ["deplacer", "change_view"], ["deplacer", "map"], ["deplacer", "waypoint"], ["deplacer", "worlds_menu"], ["deplacer", "world_info_page"], ["creatif", "go_home"], ["creatif", "delete_item"], ["creatif", "world_info_page"], ["panneau", "commands"], ["voler", "crouch"], ["depart", "notebook"],
			["inventaire", "inventory"], ["inventaire", "show_details"], ["inventaire", "choose_destination"], ["inventaire", "choose_bar_container"], ["actions", "brush_next"],
			["fabrication", "crafting"], ["detecteur", "detector"], ["jeter", "throw"], ["fiche_animal", "animal_card"], ["detecteur_animaux", "compass_next"], ["sac_sol", "open_bag"], ["cailloux", "pick_up"], ["recuperer", "gather"]]:
		var keys: Dictionary = Controls.ACTIONS[pair[1]].default
		var shown := OS.get_keycode_string(keys.key)
		if keys.has("second"):
			shown += " + " + OS.get_keycode_string(keys.second.key)
		var words := RegEx.create_from_string("(^|[^\\w+] ?)%s($|[^\\w])" % shown.replace("+", "\\+"))
		if words.search("%s\n%s" % [Carnet.node(pair[0]).touches, Carnet.node(pair[0]).details]) == null:
			stale.append([pair[0], shown])
	check(stale.is_empty(), "every key written in the notebook is the true one (%s)" % str(stale))

# --- Places. ---
func _places() -> void:
	check(place("depart") == Vector2.ZERO, "Départ at (0, 0)")
	for tab: String in TREES:
		var ids := tab_ids(tab)
		# Dans une même colonne, au moins une ligne d'écart (une place peut être un nombre à virgule).
		var close := []
		for i in range(ids.size()):
			for j in range(i):
				if place(ids[i]).x == place(ids[j]).x and absf(place(ids[i]).y - place(ids[j]).y) < 0.999:
					close.append([ids[i], ids[j]])
		check(ids.size() > 1 and close.is_empty(), "%s: two cases of a column at least one line apart (%s)" % [tab, str(close)])
		var wrong := []
		var blocked := []
		var uneven := []
		for parent: String in ids:
			var under := below(parent, tab)
			for id: String in after(parent, tab):
				if not under.has(id) and not on_right(id, parent):
					wrong.append(id)
			var above := parent
			var gaps := []
			for id: String in under:
				var from := place(above)
				var at := place(id)
				if at.x != place(parent).x or at.y <= from.y:
					wrong.append(id)
				# Sa ligne verticale passe par là : aucune case entre deux.
				# (« plus_bas » : elle passe derrière, vérifié avec les lignes.)
				for other: String in ids:
					if Carnet.node(id).has("plus_bas"):
						break
					if place(other).x == at.x and place(other).y > from.y + 0.001 and place(other).y < at.y - 0.001:
						blocked.append([id, other])
				# Jusqu'à une case qui a ses propres suites : le même écart pour toutes.
				gaps.append(at.y - from.y - float(Carnet.node(id).get("plus_bas", 0)))
				if not after(id, tab).is_empty():
					if gaps.any(func(gap): return absf(gap - gaps[0]) > 0.001):
						uneven.append([id, gaps.duplicate()])
					gaps.clear()
				above = bottom(id, tab)
		check(wrong.is_empty(), "%s: the first one that follows is on the right, same line; the others below, same column, in order (%s)" % [tab, str(wrong)])
		check(blocked.is_empty(), "%s: no other case between a case and the ones below it (%s)" % [tab, str(blocked)])
		check(uneven.is_empty(), "%s: the cases above one that had to go down are evenly spread (%s)" % [tab, str(uneven)])
	check(on_right("eclat", "tresser") and column(["tresser", "cordelette", "detresser", "pelote", "balle"]) and place("cordelette") == place("tresser") + Vector2(0, 1) and on_right("sac", "cordelette") and on_right("sac_sol", "sac") and place("gourdin") == place("eclat") + Vector2(0, 2), "Tailler on the right of Ficelle; Cordelette just below it, its bags on the right; Gourdin one line lower")
	check(column(["fendre", "navette"]) and column(["assembler", "hache", "relier", "feu", "pioche", "defaire"]) and Carnet.place_of(Carnet.node("archet")).y == Carnet.place_of(Carnet.node("feu")).y, "Navette below Fendre; below Assembler: Hache, Refaire le lien, Allumer le feu (same line as Archet à feu), Pioche, Défaire un outil")
	var survival: Array = tab_ids("commandes").filter(func(id): return not id in ["creatif", "panneau", "voler", "detecteur_animaux"])
	check(place("creatif").x == 0.0 and survival.all(func(id): return place(id).y < place("creatif").y) and on_right("panneau", "creatif") and on_right("voler", "panneau") and on_right("detecteur_animaux", "voler"), "Créatif et développeur: on its own line, below every other case of Commandes")
	check(on_right("torche", "feu") and on_right("cuire", "torche") and on_right("durcir", "cuire") and Carnet.before(Carnet.node("cuire")) == "feu" and Carnet.before(Carnet.node("durcir")) == "feu", "on the right of Allumer le feu: Torche, Cuire, Durcir; the last two only need the fire")

# --- Coches (sans écran). ---
func _book() -> void:
	var book := Carnet.new()
	check(book.is_done("depart") and not book.is_open("inventaire") and book.is_open("deplacer") and book.is_open("tresser") and book.is_open("cailloux"), "Départ always done; a case is possible once the one before is done")
	check(book.mark("deplacer") and not book.mark("deplacer") and not book.mark("inconnu") and not book.mark("depart") and book.is_open("inventaire"), "a case is ticked once; unknown ids ignored")
	book.mark("assembler")
	var early := book.is_open("feu")
	book.mark("archet")
	check(not early and book.is_open("feu"), "« Allumer le feu » is possible after the bow drill, not after Assembler")
	book.from_array(["tresser", "faux"])
	check(book.to_array() == ["tresser"], "read back from joueur.json (unknown ids dropped)")
	book.from_array(OLD_IDS)
	check(OLD_IDS.all(func(id): return book.is_done(id)) and book.to_array().size() == OLD_IDS.size() + 1 and book.is_done("creatif"), "every tick of an older world is kept; its compass also ticks the head of its new branch")
	book.from_array(["fiche_animal"])
	check(not book.is_done("creatif") and not book.is_open("voler") and book.is_open("panneau"), "nothing of the branch done: its head is not either")
	book.mark("voler")
	check(book.is_done("creatif") and book.is_open("detecteur_animaux") and not book.is_done("panneau"), "flying ticks the head too, not the panel")
	book.reset()
	book.mark("panneau")
	check(not book.is_done("creatif"), "the panel alone (Survie) does not tick the head")
	book.reset()
	check(book.to_array().is_empty(), "Réinitialiser: everything unticked")

# --- En partie (Survie), puis en Créatif. ---
func _in_world() -> void:
	root.size = Vector2i(1280, 720)
	var fixture := "res://.godot/essais/tests/carnet/carnet.json"
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = Settings.new(fixture)
	app.catalog = Catalog.new(fixture + ".worlds")
	var made: Dictionary = app.catalog.create_world("Carnet", "78")
	app.catalog.set_game_mode(made.id, Catalog.GAME_SURVIVAL)
	root.add_child(app)
	current_scene = app
	await process_frame
	app.open_world(made.id)
	await frames(5)
	var world: Node3D = app.active_world
	# 0.0.8.35 : un rappel en bas, jusqu'à la première ouverture (avant : un message de 9 s).
	check(world.notebook_seen and world.notebook_reminder.visible and world.notebook_reminder.text.begins_with("C : "), "a new world: how to open it, at the bottom")
	check(is_instance_valid(app.notebook_button) and app.notebook_button.text.begins_with("Carnet de route"), "a button in the Échap menu")
	check(world.held_text() == "Main vide", "empty hand: « Main vide »")
	# (Une poche vide : la première tient l'orbe de retour du début.)
	world.inventory.select(Inventory.POCKETS.filter(func(index): return world.inventory.item("bar", index).is_empty())[0])
	check(world.held_text() == "Poche vide", "an empty pocket chosen: « Poche vide » (0.0.8.19)")
	world.inventory.select(Inventory.HANDS[0])
	world.open_notebook()
	await frames(3)
	var ui: CanvasLayer = world.notebook_ui
	check(world.notebook_open and ui.visible and ui.tiles.size() == Carnet.NODES.size(), "opened: every case has its tile")
	check(not world.notebook_reminder.visible, "opened once: the reminder is gone")
	check(ui.tab == "fabrication" and ui.tree_page.visible and not ui.animals_page.visible, "it opens on Fabrication")
	check(ui.tiles.tresser.is_visible_in_tree() and not ui.tiles.deplacer.is_visible_in_tree() and not ui.tiles.cailloux.is_visible_in_tree(), "only the cases of this tab are shown")
	ui.tiles.feu.pressed.emit()
	check(ui.detail_state.text.contains("d'abord « Archet à feu »"), "« Allumer le feu »: the bow drill first (%s)" % ui.detail_state.text)
	ui.tab_buttons.commandes.pressed.emit()
	await frames(3)
	check(ui.tab == "commandes" and ui.tiles.deplacer.is_visible_in_tree() and ui.tiles.depart.is_visible_in_tree() and not ui.tiles.tresser.is_visible_in_tree(), "a click on Commandes: its cases, Départ too")
	check(ui.tiles.inventaire.modulate.a < 0.9 and ui.tiles.deplacer.modulate.a == 1.0, "not yet possible: paler")
	ui.tiles.inventaire.pressed.emit()
	check(ui.detail_title.text == "Inventaire" and ui.detail_text.text.contains("deux mains") and ui.detail_keys.text == "I" and ui.detail_state.text.contains("d'abord") and ui.detail_image.texture != null, "a case clicked: its details (and what comes first)")
	world.open_inventory()
	check(not world.inventory_open, "the inventory does not open over it")
	world.close_notebook(false)
	check(not world.notebook_open and not ui.visible, "closed")
	world.open_inventory()
	await process_frame
	check(world.notebook.is_done("inventaire") and world.inventory_ui.message.text.contains("Carnet de route"), "inventory opened: case ticked; its short line points to the notebook")
	world.open_notebook()
	check(world.notebook_open and not world.inventory_open, "the notebook closes the inventory behind it")
	world.close_notebook(false)
	world.inventory.put("bar", Inventory.HANDS[0], {"objet": "ficelle_lin", "pile": [{}]})
	check(world.notebook.is_done("tresser") and not world.notebook.is_done("hache"), "a cord in hand: « Ficelle » ticked")
	world.open_notebook()
	ui.choose_tab("fabrication")
	await process_frame
	check(ui.marks.tresser.is_visible_in_tree() and not ui.marks.hache.visible, "ticks shown on the cases")
	check(ui.tiles.eclat.modulate.a == 1.0 and ui.tiles.tete.modulate.a < 0.9, "Ficelle done: Tailler is possible, Tête taillée not yet")
	ui.choose_tab("commandes")
	check(ui.marks.inventaire.is_visible_in_tree(), "ticks shown in the other tabs too")
	ui.reset_button.pressed.emit()
	check(world.notebook.is_done("tresser") and ui.reset_button.text != "Réinitialiser", "Réinitialiser asks first (one click: nothing yet)")
	world.close_notebook(false)
	world.open_notebook()
	ui.reset_button.pressed.emit()
	check(world.notebook.is_done("tresser"), "closed in between: it asks again")
	ui.reset_button.pressed.emit()
	check(world.notebook.to_array().is_empty() and not ui.marks.inventaire.visible and ui.reset_button.text == "Réinitialiser", "second click: everything unticked")
	ui.choose_tab("fabrication")
	check(not ui.marks.tresser.visible, "unticked in every tab")
	world.close_notebook(false)
	world.notebook_mark("manger")
	check(world.player_data().carnet == ["manger"] and world.player_data().carnet_vu == true, "saved in joueur.json")
	await _creative_branch(app, world, ui)
	await _animals_in_world(world, ui)
	app.return_to_worlds()
	await frames(3)
	app.queue_free()
	await frames(3)
	_clean(fixture.get_file().get_basename())

# 0.1.2.5 (#433) : la branche « Créatif et développeur » se coche en jouant.
func _creative_branch(app: Control, world: Node3D, ui: CanvasLayer) -> void:
	var book: Carnet = world.notebook
	world.open_notebook()
	ui.choose_tab("commandes")
	ui.tiles.creatif.pressed.emit()
	check(ui.detail_state.text == "Au choix" and not book.is_done("creatif"), "Survie: Créatif is a choice, not the next thing to do")
	world.close_notebook(false)
	world.player.update_fly(true, true)
	check(not world.player.flying and not book.is_done("voler"), "Survie: no flying, no tick")
	app.page = "playing"
	app.open_commands()
	check(is_instance_valid(app.commands_panel) and book.is_done("panneau") and not book.is_done("creatif"), "Survie: the panel opened ticks its case, not the head")
	app.leave_commands()
	await frames(2)
	book.reset()
	world.developer_mode = true
	app.open_commands()
	check(book.is_done("panneau") and book.is_done("creatif"), "developer mode: the panel ticks the head too")
	app.leave_commands()
	await frames(2)
	world.developer_mode = false
	book.reset()
	world.set_game_mode(Inventory.CREATIVE)
	world.open_notebook()
	check(book.is_done("creatif") and ui.marks.creatif.visible, "Créatif: the head is ticked when the notebook opens")
	world.close_notebook(false)
	book.reset()
	world.player.update_fly(true, true)
	check(world.player.flying and book.is_done("voler") and book.is_done("creatif"), "the first flight ticks Voler")
	world.player.update_fly(true, true)
	check(not world.player.flying and world.player_data().carnet.has("voler"), "it stays ticked once landed, and is saved")
	world.set_game_mode(Inventory.SURVIVAL)
	book.from_array(["manger"])

# La page Animaux dans le monde : les vrais compteurs.
func _animals_in_world(world: Node3D, ui: CanvasLayer) -> void:
	for i in range(600):
		if world.animals != null:
			break
		await process_frame
	check(world.animals != null, "the animals of the world are there")
	if world.animals == null:
		return
	world.animals.meetings.clear()
	world.open_notebook()
	ui.tab_buttons[Carnet.ANIMALS_TAB].pressed.emit()
	await process_frame
	var page: AnimalsPage = ui.animals_page
	check(page.is_visible_in_tree() and not ui.tree_page.visible and not ui.reset_button.visible and not ui.center_button.visible, "Animaux: its own page, without the buttons of the trees")
	check(is_same(page.meetings, world.animals.meetings) and not page.creative, "it receives the true counts of this world")
	check(Species.SPECIES.keys().all(func(species): return not page.known(species)), "Survie, nobody met yet: every animal unknown")
	world.close_notebook(false)
	# Une rencontre notée par le jeu lui-même.
	var entry: Dictionary = world.animals.meeting_entry("ecureuil")
	entry.vus = int(entry.vus) + 1
	world.open_notebook()
	await process_frame
	check(page.known("ecureuil") and page.chosen == "ecureuil" and not page.known("renard"), "a squirrel met: shown and chosen, the others still unknown")
	check(texts(page.details).contains("jour %d," % (int(world.day_count) + 1)), "its first day is today's")
	world.close_notebook(false)
	world.set_game_mode(Inventory.CREATIVE)
	world.open_notebook()
	await process_frame
	check(page.creative and Species.SPECIES.keys().all(func(species): return page.known(species)), "Créatif: every animal is shown")
	world.close_notebook(false)
	world.set_game_mode(Inventory.SURVIVAL)
	world.open_notebook()
	await process_frame
	check(not page.creative and not page.known("renard") and page.known("ecureuil"), "back to Survie: unknown again, the squirrel kept")
	world.close_notebook(false)

# --- L'écran seul, à la taille de texte par défaut. ---
func _screen() -> void:
	var sizes: Dictionary = Settings.SPECS.text_px
	var sounds := []
	var ui: CanvasLayer = CarnetUI.new()
	ui.setup(Carnet.new(), sizes.default / Settings.BASE_TEXT_PX)
	ui.sounded.connect(func(sound): sounds.append(sound))
	root.add_child(ui)
	ui.open()
	await frames(3)
	check(ui.tab == "fabrication" and ui.chosen == "depart" and sounds.is_empty(), "first opening: Fabrication, on Départ")
	for tab: String in TREES:
		ui.choose_tab(tab)
		await frames(3)
		var shown: Array = ui.tiles.keys().filter(func(id): return ui.tiles[id].is_visible_in_tree())
		var wanted := tab_ids(tab)
		shown.sort()
		wanted.sort()
		check(shown == wanted, "%s: its cases and Départ, nothing else" % tab)
		var seen := Rect2(Vector2.ZERO, ui.view.size)
		var outside: Array = shown.filter(func(id): return not seen.encloses(Rect2(ui.plan.position + ui.tiles[id].position * ui.zoom, ui.tiles[id].size * ui.zoom)))
		check(outside.is_empty(), "%s: the whole tree in the view when it opens (%s)" % [tab, str(outside)])
		_lines(ui, tab)
	# #418 : le trait vers Gourdin reste gris, même fait ; Cordelette → Sac en filet devient vert comme les autres.
	var done_book := CarnetUI.new()
	done_book.notebook = Carnet.new()
	for id in ["eclat", "gourdin", "cordelette", "sac"]:
		done_book.notebook.mark(id)
	# 0.1.2.3 (#422) : ce trait-là, presque la couleur du fond : on le devine (plus de 1), à peine (moins de 1,3) ; les autres, non.
	var back := Color(0.09, 0.075, 0.18)
	var behind := UiTheme.contrast(back.blend(CarnetUI.BEHIND_COLOR), back)
	check(behind > 1.05 and behind < 1.3 and UiTheme.contrast(back.blend(CarnetUI.LINE_COLOR), back) > 2.5, "the line to Gourdin almost has the colour of the page (%.2f), the others stay visible" % behind)
	check(ui.line_color(Carnet.node("gourdin"), "eclat") == CarnetUI.BEHIND_COLOR and done_book.line_color(Carnet.node("gourdin"), "eclat") == CarnetUI.BEHIND_COLOR, "the line to Gourdin is grey, even once done")
	check(ui.line_color(Carnet.node("sac"), "cordelette") == CarnetUI.LINE_COLOR and done_book.line_color(Carnet.node("sac"), "cordelette").is_equal_approx(Color(CarnetUI.DONE_COLOR, 0.8)), "the line Cordelette → Sac en filet is a normal one, green once done")
	done_book.free()
	check(sounds == ["carnet_page", "carnet_page"], "another tab: the sound of a page (%s)" % str(sounds))
	ui.choose_tab("recuperer")
	ui.choose_tab("inconnu")
	check(ui.tab == "recuperer" and sounds.size() == 2, "the same tab or an unknown one: nothing")
	ui.choose("fibres")
	check(ui.chosen == "fibres" and sounds.size() == 3, "another case: the sound of a page")
	ui.choose_tab("fabrication")
	check(ui.chosen == "depart" and ui.detail_title.text == "Départ", "another tab starts on Départ")
	await frames(3)
	# Molette, glisser, « Revenir au début ».
	var at_start: Vector2 = ui.plan.position
	var fitted: float = ui.zoom
	var point: Vector2 = ui.view.size * 0.5
	var under: Vector2 = (point - ui.plan.position) / ui.zoom
	ui._on_view_input(_press(point, true, MOUSE_BUTTON_WHEEL_UP))
	check(ui.zoom > fitted and ((point - ui.plan.position) / ui.zoom).distance_to(under) < 0.1, "the wheel brings closer, around the mouse")
	for i in range(40):
		ui.zoom_at(point, 1.12)
	var closest: float = ui.zoom
	for i in range(40):
		ui.zoom_at(point, 1.0 / 1.12)
	check(is_equal_approx(closest, CarnetUI.ZOOM_MAX) and is_equal_approx(ui.zoom, CarnetUI.ZOOM_MIN), "neither too close nor too far")
	var moved: Vector2 = ui.plan.position
	ui._on_view_input(_press(Vector2(100, 100), true))
	ui._on_view_input(_motion(Vector2(160, 130)))
	ui._on_view_input(_press(Vector2(160, 130), false))
	ui._on_view_input(_motion(Vector2(300, 300)))
	check(ui.plan.position.is_equal_approx(moved + Vector2(60, 30)), "dragging moves the view, until the button is released")
	# 0.0.8.36, 0.1.1.1 : « Revenir au début » : comme à l'ouverture, sur Départ.
	ui.choose("hache")
	ui.plan.position += Vector2(900, -700)
	ui.center_button.pressed.emit()
	check(ui.center_button.text == "Revenir au début" and ui.plan.position.is_equal_approx(at_start) and is_equal_approx(ui.zoom, fitted) and ui.chosen == "depart", "« Revenir au début »: the tree as when it opened, on Départ")
	await _animals_page(ui)
	ui.queue_free()
	await process_frame
	# Taille du texte (Paramètres) : le carnet tient toujours dans l'écran, et Départ se voit.
	for pixels: float in [sizes.min, sizes.default, sizes.max]:
		var sized: CanvasLayer = CarnetUI.new()
		sized.setup(Carnet.new(), pixels / Settings.BASE_TEXT_PX)
		root.add_child(sized)
		sized.open()
		await frames(4)
		var screen: Rect2 = sized.root.get_global_rect().grow(1.0)
		var parts: Array = sized.tab_buttons.values() + [sized.view, sized.detail_title, sized.reset_button, sized.center_button]
		var out: Array = parts.filter(func(part): return not screen.encloses(part.get_global_rect())).map(func(part): return "%s %s" % [part.name, part.get_global_rect()])
		check(out.is_empty(), "text of %d px: tabs, view, details and buttons inside the screen (%s)" % [int(pixels), str(out)])
		check(sized.view.get_global_rect().encloses(sized.tiles.depart.get_global_rect()), "text of %d px: Départ in the view when it opens" % int(pixels))
		# Aucun mot plus large que sa case (il serait coupé), trois lignes au plus.
		var cut: Array = sized.tiles.keys().filter(func(id): return not _name_fits(sized.tiles[id]))
		check(cut.is_empty(), "text of %d px: every name whole in its case (%s)" % [int(pixels), str(cut)])
		sized.choose_tab(Carnet.ANIMALS_TAB)
		await frames(3)
		check(screen.encloses(sized.animals_page.get_global_rect()), "text of %d px: the animals page inside the screen (%s)" % [int(pixels), str(sized.animals_page.get_global_rect())])
		sized.queue_free()
		await process_frame

func _name_fits(tile: Button) -> bool:
	var font := tile.get_theme_font("font")
	var size := tile.get_theme_font_size("font_size")
	var width := tile.size.x - tile.get_theme_stylebox("normal").get_minimum_size().x
	return Array(tile.text.split(" ")).all(func(word: String) -> bool: return font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= width) and font.get_multiline_string_size(tile.text, HORIZONTAL_ALIGNMENT_CENTER, width, size).y < font.get_height(size) * 3.5

# Les lignes (carnet_ui.gd _draw_lines), avec leur épaisseur : de bord à bord, vers la case de droite, ou depuis la case
# juste au-dessus dans la colonne pour celles du dessous.
func _lines(ui: CanvasLayer, tab: String) -> void:
	var ids := tab_ids(tab)
	var links := []
	var behind := []
	var starts := []
	for parent: String in ids:
		var above := parent
		for id: String in after(parent, tab):
			var down := below(parent, tab).has(id)
			var from: String = above if down else parent
			if down:
				above = bottom(id, tab)
			var a: Rect2 = ui.tiles[from].get_rect()
			var b: Rect2 = ui.tiles[id].get_rect()
			var line := Rect2(a.get_center().x, a.end.y, 0.0, b.position.y - a.end.y) if down else Rect2(a.end.x, a.get_center().y, b.position.x - a.end.x, 0.0)
			if line.size.x < 0.0 or line.size.y < 0.0 or Carnet.line_from(Carnet.node(id)).id != from or Carnet.is_below(Carnet.node(id)) != down:
				starts.append(id)
			if Carnet.node(id).has("plus_bas"):
				behind.append(id)
				continue
			links.append({"id": id, "from": from, "stroke": line.abs().grow(2.0 * ui.text_scale)})
	check(links.size() + behind.size() == ids.size() - 1 and starts.is_empty(), "%s: every case has its line, from the case on its left or just above (%s)" % [tab, str(starts)])
	var on_cases := []
	var crossed := []
	for i in range(links.size()):
		for id: String in ids:
			# Ses deux cases : la ligne touche leur bord, sans y entrer.
			var tile: Rect2 = ui.tiles[id].get_rect().grow(-3.0 if id in [links[i].id, links[i].from] else 0.0)
			if links[i].stroke.intersects(tile):
				on_cases.append([links[i].id, id])
		for j in range(i):
			if links[i].stroke.intersects(links[j].stroke):
				crossed.append([links[i].id, links[j].id])
	check(on_cases.is_empty(), "%s: no line over a case (%s)" % [tab, str(on_cases)])
	check(crossed.is_empty(), "%s: no line over another one (%s)" % [tab, str(crossed)])
	# Le trait de plus vers la vraie case d'avant (Archet à feu → Allumer le feu) : droit, ou trois bouts.
	var bent := []
	# Une case « plus_bas » (#418) : son trait est droit, de la case au-dessus jusqu'à elle, en morceaux entre les cases
	# (aucun dessus), et n'en croise aucun autre.
	for id: String in behind:
		var above: Rect2 = ui.tiles[Carnet.line_from(Carnet.node(id)).id].get_rect()
		var under: Rect2 = ui.tiles[id].get_rect()
		var pieces: Array = ui.pieces_behind(Carnet.node(id))
		var x := under.get_center().x
		var straight: bool = pieces.all(func(piece: PackedVector2Array) -> bool: return piece.size() == 2 and absf(piece[0].x - x) < 0.5 and absf(piece[1].x - x) < 0.5 and piece[1].y > piece[0].y)
		check(straight and pieces.size() == int(Carnet.node(id).plus_bas) + 1 and absf(above.get_center().x - x) < 0.5 and absf(pieces[0][0].y - above.end.y) < 0.5 and absf(pieces[-1][1].y - under.position.y) < 0.5, "%s: a straight line down to %s, behind the case between (%s)" % [tab, id, str(pieces)])
		for piece: PackedVector2Array in pieces:
			var stroke := Rect2(piece[0], piece[1] - piece[0]).abs().grow(2.0 * ui.text_scale)
			for other: String in ids:
				if stroke.intersects(ui.tiles[other].get_rect().grow(-3.0)):
					bent.append([id, other])
			for link: Dictionary in links:
				if stroke.intersects(link.stroke):
					bent.append([id, "line " + link.id])
	for id: String in ids:
		var entry := Carnet.node(id)
		if not Carnet.has_extra_line(entry):
			continue
		var a: Rect2 = ui.tiles[entry.apres].get_rect()
		var b: Rect2 = ui.tiles[id].get_rect()
		var turn: float = b.get_center().x - ui.SPACING.x * 0.5 * ui.text_scale
		var points := [Vector2(a.end.x, a.get_center().y), Vector2(turn, a.get_center().y), Vector2(turn, b.get_center().y), Vector2(b.position.x, b.get_center().y)]
		for index in range(3):
			var stroke := Rect2(points[index], points[index + 1] - points[index]).abs().grow(2.0 * ui.text_scale)
			for other: String in ids:
				if stroke.intersects(ui.tiles[other].get_rect().grow(-3.0 if other in [id, entry.apres] else 0.0)):
					bent.append([id, other])
			for link: Dictionary in links:
				if link.id != id and link.from != id and stroke.intersects(link.stroke):
					bent.append([id, "line " + link.id])
	check(bent.is_empty(), "%s: the lines behind a case and the extra line to the case really needed first pass over nothing (%s)" % [tab, str(bent)])
	var over := []
	for i in range(ids.size()):
		for j in range(i):
			if ui.tiles[ids[i]].get_rect().intersects(ui.tiles[ids[j]].get_rect()):
				over.append([ids[i], ids[j]])
	check(over.is_empty(), "%s: no case over another one (%s)" % [tab, str(over)])

# --- Page Animaux, avec des souvenirs connus. ---
func _animals_page(ui: CanvasLayer) -> void:
	var page: AnimalsPage = ui.animals_page
	ui.choose_tab(Carnet.ANIMALS_TAB)
	await process_frame
	check(page.is_visible_in_tree() and page.tiles.size() == Species.SPECIES.size() and page.tiles.values().all(func(tile): return tile.get_node("Portrait").texture != null), "Animaux: one card per species, with its portrait")
	check(page.MEMORIES.all(func(memory): return Animals.MEETING_COUNTS.has(memory[0]) and (memory[1] == "patte" or Card.image_of(memory[1]) != null)), "every memory is really counted by the game, with its picture")
	check(Species.SPECIES.values().all(func(info): return page.HOMES.has(info.habitat) and (not info.has("habitat_1") or page.HOMES.has(info.habitat_1)) and page.WHEN.has(info.get("active", "jour"))), "where and when every species lives: words, not internal names")
	# Survie, personne de rencontré.
	check(page.chosen == "" and page.memories == null and texts(page.details).contains("Aucun animal rencontré"), "nobody met: nothing chosen, one short line")
	check(Species.SPECIES.keys().all(func(species): return _is_shadow(page, species)), "nobody met: shadows with « ? », without their names")
	var told := []
	for species: String in Species.SPECIES:
		page.tiles[species].pressed.emit()
		if page.chosen != species or _tells(page, species) or not _pictures(page).is_empty():
			told.append(species)
	check(told.is_empty(), "an unknown one clicked: its details say nothing about it (%s)" % str(told))
	# Des souvenirs : l'écureuil (dont 2 repas d'avant la 0.1.1.1, sans savoir quoi) et le renard.
	var nut := "Donné : " + Inventory.item_name({"objet": "noisette"})
	var shelled := "Donné : " + Inventory.item_name({"objet": "noisette_decortiquee"})
	var meetings := {
		"ecureuil": {"premier_jour": 2, "premiere_heure": 605, "vus": 3, "approches": 2, "nourris": 6, "touches": 0, "caresses": 5, "combattus": 0, "battus": 0, "jeux": 3, "balles": 2, "pelote": 1,
			"repas": {"noisette": 3, "noisette_decortiquee": 1}, "confiance_min": 0.12, "confiance_max": 0.87},
		"renard": {"premier_jour": 0, "premiere_heure": 1265, "vus": 1, "approches": 0, "nourris": 0, "touches": 0, "caresses": 0, "combattus": 7, "battus": 0, "jeux": 0, "balles": 0, "pelote": 0},
	}
	ui.meetings = meetings
	ui.refresh()
	check(page.known("ecureuil") and page.known("renard") and not page.known("pic") and page.met(page.chosen), "met: known, one of them chosen")
	check(not _is_shadow(page, "ecureuil") and page.tiles.ecureuil.tooltip_text == "Écureuil" and _is_shadow(page, "pic"), "a met one in full colour with its name; the others stay shadows")
	page.tiles.ecureuil.pressed.emit()
	var said := texts(page.details)
	check(said.contains("Écureuil") and said.contains("Céleste") and said.contains("forêts à noisetiers"), "its name, its family, where it lives")
	check(said.contains("jour 3,") and said.contains("10h05"), "first met: day 3 on screen for day 2 in the save, 10h05")
	var kept := _memories(page)
	check(kept.get(nut) == 3 and kept.get(shelled) == 1 and kept.get("Autres repas donnés") == 2, "meals: each food given, the older ones apart (%s)" % str(kept))
	check(kept.get("Rencontrés") == 3 and kept.get("Caresses") == 5 and kept.get("Balles lancées (il a couru après)") == 2 and kept.get("Parties avec la pelote") == 1, "seen, strokes, balls and wool games counted")
	check(not kept.has("Coups donnés") and not kept.has("Battus"), "no blow given: nothing about blows")
	check(said.contains("la pire : 12 %") and said.contains("la meilleure : 87 %"), "the worst and the best trust")
	meetings.ecureuil.nourris = 4
	ui.refresh()
	check(page.chosen == "ecureuil" and not _memories(page).has("Autres repas donnés"), "every meal known: no « Autres repas »; the same animal stays chosen")
	page.tiles.renard.pressed.emit()
	kept = _memories(page)
	said = texts(page.details)
	check(kept.get("Coups donnés") == 7 and kept.get("Rencontrés") == 1 and not kept.has(nut) and not kept.has("Autres repas donnés") and said.contains("jour 1,") and said.contains("21h05"), "the fox: its own memories (%s)" % str(kept))
	check(not said.contains("la pire") and page.memories.get_children().all(func(chip): return (chip.modulate.a < 1.0) == chip.tooltip_text.ends_with(" : 0")), "no trust noted: no bar; what never happened is paler")
	page.tiles.pic.pressed.emit()
	check(page.chosen == "pic" and not _tells(page, "pic") and page.memories == null, "still nothing about one never met")
	# Relus de joueur.json (des nombres à virgule) : les mêmes.
	ui.meetings = JSON.parse_string(JSON.stringify(meetings))
	ui.refresh()
	page.choose("ecureuil")
	check(_memories(page).get("Caresses") == 5 and _memories(page).get(nut) == 3 and texts(page.details).contains("jour 3,"), "the same once read back from the save")
	# Créatif : tout se voit ; jamais rencontré : pas de souvenirs.
	ui.creative = true
	ui.refresh()
	var hidden := []
	for species: String in Species.SPECIES:
		page.tiles[species].pressed.emit()
		if _is_shadow(page, species) or not _tells(page, species) or _pictures(page).is_empty() or _pictures(page).any(func(picture): return picture.texture == null) or (page.memories != null) != meetings.has(species):
			hidden.append(species)
	check(hidden.is_empty(), "Créatif: every animal in full, memories only for those met (%s)" % str(hidden))
	page.choose("pic")
	ui.creative = false
	ui.refresh()
	check(page.met(page.chosen) and _is_shadow(page, "pic"), "back to Survie: the one never met is hidden and no longer chosen")
	ui.choose_tab("commandes")
	check(ui.tree_page.visible and not page.visible and ui.reset_button.visible and ui.center_button.visible, "back to a tree: its buttons are there again")

# Une ombre : portrait presque noir, « ? », et rien qui dise son nom.
func _is_shadow(page: AnimalsPage, species: String) -> bool:
	var tile: Button = page.tiles[species]
	return tile.get_node("Inconnu").visible and tile.get_node("Portrait").modulate.get_luminance() < 0.2 and not tile.tooltip_text.contains(Species.SPECIES[species].name) and tile.text.is_empty()

# Les détails disent-ils quelque chose de cette espèce : nom, famille, lieu, ce qu'elle aime, souvenirs ?
func _tells(page: AnimalsPage, species: String) -> bool:
	var info: Dictionary = Species.SPECIES[species]
	var secrets: Array = [info.name, Card.KIND_NAMES[int(info.kind)], page.HOMES[info.habitat], "Aime", "Vit", "Souvenirs", "Première rencontre"]
	secrets.append_array(info.get("likes", []).map(func(item): return Inventory.item_name({"objet": item})))
	var said := texts(page.details)
	return secrets.any(func(secret): return said.contains(secret))

func _pictures(page: AnimalsPage) -> Array:
	return page.details.find_children("*", "TextureRect", true, false)

# Tous les textes et noms au survol sous « from ».
func texts(from: Control) -> String:
	var found := []
	for control: Control in from.find_children("*", "Control", true, false):
		found.append(control.tooltip_text)
		if control is Label:
			found.append(control.text)
	return "\n".join(found)

# Souvenirs montrés : nom au survol → nombre écrit (« ×3 »).
func _memories(page: AnimalsPage) -> Dictionary:
	var found := {}
	for chip: Control in page.memories.get_children():
		var written: Label = chip.find_children("*", "Label", true, false)[0]
		found[chip.tooltip_text.substr(0, chip.tooltip_text.rfind(" : "))] = int(written.text.trim_prefix("×"))
	return found

# Fichiers d'essai de ce test : réglages, liste des mondes et leur dossier.
func _clean(prefix: String) -> void:
	var base := ProjectSettings.globalize_path("res://.godot/essais/tests/carnet")
	for file in DirAccess.get_files_at(base):
		if file.begins_with(prefix):
			DirAccess.remove_absolute(base.path_join(file))
	for folder in DirAccess.get_directories_at(base):
		if folder.begins_with(prefix):
			_erase(base.path_join(folder))

func _erase(folder: String) -> void:
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	for inside in DirAccess.get_directories_at(folder):
		_erase(folder.path_join(inside))
	DirAccess.remove_absolute(folder)

func _press(at: Vector2, down: bool, button := MOUSE_BUTTON_LEFT) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	event.position = at
	return event

func _motion(at: Vector2) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.position = at
	return event
