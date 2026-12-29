extends SceneTree
# 0.0.8.9 (bugs et demandes de l'utilisateur) : visée exacte (zones des objets au sol à leur vraie taille : avant, une
# boule d'un mètre autour des fibres, lianes, ficelles et outils prenait la place des objets voisins) ; objets couchés sur
# les pentes ; R et clic gauche (« casser / arracher » : au sol ; « casser / récupérer des objets » : ramassée)
# arrachent l'herbe (sol herbeux d'origine reconnu) ; effet de dégât selon sa force (#242) ; ficelage en croix sur la
# tête ; outil tenu le manche dressé.
const Essais = preload("res://tools/essais.gd")
const Settings = preload("res://scripts/menus/user_settings.gd")
const Catalog = preload("res://scripts/world/world_catalog.gd")
const Inventory = preload("res://scripts/items/inventory.gd")
const ToolModels = preload("res://scripts/items/tool_models.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	Essais.du_test("fixes_089")
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var fixture := "res://.godot/essais/tests/fixes_089/fixes-089.json"
	var settings := Settings.new(fixture)
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.settings = settings
	app.catalog = Catalog.new(fixture + ".worlds")
	var made: Dictionary = app.catalog.create_world("Corrections", "78")
	app.catalog.set_game_mode(made.id, Catalog.GAME_SURVIVAL)
	root.add_child(app)
	current_scene = app
	await process_frame
	app.open_world(made.id)
	for i in range(600):
		if app.page == "playing":
			break
		await process_frame
	var world: Node3D = app.active_world
	# Zones de visée à la vraie taille.
	var spot: Vector3 = world.player.global_position + Vector3(2.0, 0.0, 0.0)
	world.ground.drop({"objet": "fibre_lin"}, spot + Vector3.UP, spot, world._rest_height, 0.0)
	world.ground.drop({"objet": "hache_pierre", "longueur": 0.6, "epaisseur": 3.0, "pierre": 1, "taille": 4, "lien": 1, "tours": 4}, spot + Vector3(0, 1, 1), spot + Vector3(0, 0, 1), world._rest_height, 0.0)
	var fibre_body: StaticBody3D = world.ground.bodies[-2]
	var tool_body: StaticBody3D = world.ground.bodies[-1]
	var fibre_shape: Shape3D = (fibre_body.get_child(0) as CollisionShape3D).shape
	var tool_shape: Shape3D = (tool_body.get_child(0) as CollisionShape3D).shape
	check(fibre_shape is BoxShape3D and fibre_shape.size.x < 0.3 and fibre_shape.size.y < 0.1, "a fibre: an aim box of its size (no more 1 m ball)")
	check(tool_shape is BoxShape3D and is_equal_approx(tool_shape.size.z, 0.6) and tool_shape.size.x < 0.2, "a tool: an aim box along its handle")
	# Sur une pente.
	var slope := Vector3.ZERO
	for x in range(-60, 60, 3):
		for z in range(-60, 60, 3):
			if slope == Vector3.ZERO:
				var n: Vector3 = world._rest_normal(Vector3(x, world.terrain.height_at(x, z), z))
				if n.y < 0.9 and n.y > 0.5:
					slope = Vector3(x, world.terrain.height_at(x, z), z)
	check(slope != Vector3.ZERO, "a slope found")
	world.ground.drop({"objet": "caillou", "taille": 2}, slope + Vector3.UP, slope, world._rest_height, 0.0)
	var placed: Transform3D = world.ground.place_of(world.ground.entries[-1], Basis())
	check(placed.basis.y.normalized().y < 0.95, "on a slope, a dropped object lies along the ground (tilted %.2f)" % placed.basis.y.normalized().y)
	# Herbe : sol herbeux d'origine reconnu ; clic gauche « casser / arracher » : au sol ; « récupérer » : ramassée.
	var grass := Vector3.ZERO
	for r in range(4, 70, 2):
		for a in range(0, 360, 20):
			var p := Vector3(cos(deg_to_rad(a)) * r, 0.0, sin(deg_to_rad(a)) * r)
			p.y = world.terrain.height_at(p.x, p.z)
			if grass == Vector3.ZERO and not world._grass_skipped(p) and world.ground_kind_under(p + Vector3.UP * 0.3) in [-1, 2]:
				grass = p
	check(grass != Vector3.ZERO, "grassy ground found")
	var hit := {"collider": world, "position": grass, "normal": Vector3.UP}
	world.player.global_position = grass + Vector3(1.2, 0.05, 0.0)
	check(world.aimed_grass(hit).get("kind") == "herbe", "the original grassy ground can be pulled (0.0.8.9 fix)")
	var before: int = world.ground.entries.size()
	world.player.left_mode = 3
	world.pull_grass(grass, world.player.left_mode == 1)
	check(world.ground.entries.size() == before + 1 and world.ground.entries[-1].item.objet == "herbe_arrachee", "Casser / Arracher: the pulled grass stays on the ground")
	for index in Inventory.HANDS + Inventory.POCKETS:
		world.inventory.put("bar", index, {})
	world.inventory.select(0)
	var other := grass + Vector3(1.5, 0.0, 1.5)
	other.y = world.terrain.height_at(other.x, other.z)
	world.player.left_mode = 1
	before = world.ground.entries.size()
	world.pull_grass(other, world.player.left_mode == 1)
	check(world.ground.entries.size() == before and world.inventory.item("bar", 0).get("objet") == "herbe_arrachee", "Casser / Récupérer des objets: the pulled grass is picked up")
	world.player.left_mode = 0
	# Effet de dégât selon sa force (#242).
	world.health.value = 100
	world.hurt(1)
	var small: float = world.hurt_power
	world.hurt_time = 0.0
	world.hurt(40)
	check(small < 0.3 and world.hurt_power >= 1.0, "a small hurt: a light effect (%.2f) ; a big one: the full effect" % small)
	# Ficelage en croix ; outil tenu le manche dressé.
	var axe := {"objet": "hache_pierre", "pierre": 1, "taille": 4, "essence": 1, "epaisseur": 3.0, "longueur": 0.6, "lien": 1, "tours": 6}
	var mesh := ToolModels.mesh(axe)
	check(mesh.get_surface_count() == 3 and mesh.surface_get_arrays(2)[Mesh.ARRAY_VERTEX].size() > 200, "binding: turns under the head and bands crossing over it")
	# 0.0.8.68 (demande de l'utilisateur : le lien refait) : le manche dépasse de la pierre, le lien la serre dessous et
	# dessus et en fait le tour, et chaque tour ajoute de la corde.
	var spans := []
	for surface in range(3):
		var low := INF
		var high := -INF
		var wide := 0.0
		for point: Vector3 in mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			low = minf(low, point.y)
			high = maxf(high, point.y)
			wide = maxf(wide, absf(point.z))
		spans.append([low, high, wide])
	var stone_at_handle: float = 0.6 - ToolModels.STUB
	check(is_equal_approx(spans[0][1], 0.6) and spans[1][0] > 0.3 and stone_at_handle < spans[0][1] - 0.03, "the handle sticks out above the stone (%.1f cm)" % (ToolModels.STUB * 100.0))
	check(spans[0][2] > spans[1][2], "the two halves of the split handle pass on each side of the stone")
	check(spans[2][0] < spans[1][0] and spans[2][1] > stone_at_handle + 0.003 and spans[2][1] < 0.6 and spans[2][2] > spans[1][2], "the binding holds the stone: turns under it and above it, cords around it")
	var cord_points := func(turns: int) -> int:
		var retied := axe.duplicate()
		retied.tours = turns
		return ToolModels.mesh(retied).surface_get_arrays(2)[Mesh.ARRAY_VERTEX].size()
	check(cord_points.call(1) < cord_points.call(3) and cord_points.call(3) < cord_points.call(4) and cord_points.call(4) < cord_points.call(8), "each turn adds cord (under the stone, above it, then the crossed cords)")
	var bare := axe.duplicate()
	bare.erase("lien")
	bare.objet = "hache_a_ficeler"
	var pick := axe.duplicate()
	pick.objet = "pioche_pierre"
	pick.lien = 3
	check(ToolModels.mesh(bare).get_surface_count() == 2 and ToolModels.mesh(pick).get_surface_count() == 3, "not bound yet: no cord ; a pickaxe bound with a vine: bound the same way")
	world.inventory.put("bar", 1, Inventory.single(axe))
	world.inventory.select(1)
	await process_frame
	var held: Node3D = world.player.hand_view.held.get_child(0) if world.player.hand_view.held.get_child_count() > 0 else null
	check(held != null and (world.player.hand_view.basis * held.basis * Vector3.UP).normalized().y > 0.4, "the stone axe held with its handle up, not crooked")
	app.return_to_worlds()
	root.remove_child(app)
	app.queue_free()
	await process_frame
	for menu in Settings.FILES:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(settings.file_path(menu)))
	print("RESULT: %d fixes checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
