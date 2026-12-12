extends Node3D
# 0.0.9.2 (#324 animaux : la base) : dessin des animaux (rendu « B » du plan, docs/idees/0.0.9-animaux.md).
#
# Les plus proches du joueur (16 sur PC, 12 sur le Web) ont un vrai modèle animé : squelette et animations faits dans
# Blender (assets/animals/<espèce>.glb : repos, guet, marche, saut, mange, dort), joués par un AnimationPlayer. Tous les
# autres, jusqu'à DRAW_DISTANCE, sont dessinés en série (un seul appel de dessin par pose) avec deux modèles figés bien
# plus légers (assets/animals/<espèce>_loin.glb : « Assis » et « Court ») : à cette distance un écureuil de 35 cm fait
# quelques pixels, on ne voit que sa silhouette et son déplacement.
#
# Coût : 16 squelettes de 10 os et 16 × ~2 000 triangles au plus ; le reste : 2 appels de dessin. Les modèles animés
# sont créés à la demande et réutilisés (jamais détruits en jeu). Le choix des 16 se refait 4 fois par seconde, avec un
# avantage à ceux qui sont déjà animés (pas de va-et-vient). Rien n'est lu dans la carte graphique.
const Species = preload("res://scripts/animal_species.gd")

const MAX_ANIMATED := 16
const MAX_ANIMATED_WEB := 12
# 0.0.9.3 : « Animation des animaux » (Paramètres → Vidéo) : Peu, Équilibré (le défaut), Beaucoup.
const ANIMATED_CHOICES := {"few": 8, "balanced": 16, "many": 24}
const ANIMATED_CHOICES_WEB := {"few": 6, "balanced": 12, "many": 16}

static func animated_for(choice: String, web: bool) -> int:
	var table: Dictionary = ANIMATED_CHOICES_WEB if web else ANIMATED_CHOICES
	return int(table.get(choice, table.balanced))
const DRAW_DISTANCE := 70.0
const DRAW_DISTANCE_WEB := 40.0
const PICK_EVERY := 0.25
const BLEND := 0.18
const SERIES_ROOM := 64
# Longueur d'un bond (m) et hauteur de son arc, pour les animaux dessinés en série (les autres : l'animation).
const HOP_LENGTH := 1.0
const HOP_HEIGHT := 0.22

var animals: Node3D
var max_animated := MAX_ANIMATED
var draw_distance := DRAW_DISTANCE
# Modèles animés : un par place, {"animal", "family", "species", "node", "player", "clip", "rate", "models"}.
var slots: Array = []
var models: Dictionary = {}
var series: Dictionary = {}
var far_drawn: Array = []
var _wait := 0.0
var _material: StandardMaterial3D

func setup(manager: Node3D, web: bool) -> void:
	name = "DessinAnimaux"
	animals = manager
	max_animated = MAX_ANIMATED_WEB if web else MAX_ANIMATED
	draw_distance = DRAW_DISTANCE_WEB if web else DRAW_DISTANCE
	slots.clear()
	for index in range(max_animated):
		slots.append({"animal": null, "family": null, "species": "", "node": null, "player": null, "clip": "", "rate": 1.0, "models": {}})

# Une seule matière pour tous les animaux : la couleur vient des sommets (peinte dans Blender).
func material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.roughness = 0.85
		_material.metallic_specular = 0.25
	return _material

# Modèles d'une espèce, lus une fois : la scène animée, sa hauteur au repos, et les deux modèles figés.
func model(species: String) -> Dictionary:
	if models.has(species):
		return models[species]
	var info: Dictionary = Species.SPECIES[species]
	var entry := {"scene": null, "top": 1.0, "mesh": null, "poses": {}}
	if ResourceLoader.exists(str(info.model)):
		var scene: PackedScene = load(str(info.model))
		var probe: Node = scene.instantiate()
		var found := probe.find_children("*", "MeshInstance3D", true, false)
		if not found.is_empty():
			var first: MeshInstance3D = found[0]
			var box: AABB = _to_root(first, probe) * first.mesh.get_aabb()
			entry.scene = scene
			entry.mesh = first.mesh
			entry.top = maxf(box.position.y + box.size.y, 0.01)
		# Les animations tournent en boucle (la ressource est partagée par toutes les copies).
		var player: AnimationPlayer = probe.find_child("AnimationPlayer", true, false)
		if player != null:
			for clip: String in player.get_animation_list():
				player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		probe.free()
	else:
		push_error("Modèle d'animal introuvable : %s" % str(info.model))
	if ResourceLoader.exists(str(info.far_model)):
		var far_scene: PackedScene = load(str(info.far_model))
		var far_probe: Node = far_scene.instantiate()
		for pose: String in ["Assis", "Court"]:
			var node := far_probe.find_child(pose, true, false)
			var holder: MeshInstance3D = node if node is MeshInstance3D else null
			if holder == null and node != null:
				var inner := node.find_children("*", "MeshInstance3D", true, false)
				holder = inner[0] if not inner.is_empty() else null
			if holder != null and holder.mesh != null:
				entry.poses[pose] = {"mesh": holder.mesh, "offset": _to_root(holder, far_probe)}
		far_probe.free()
	else:
		push_error("Modèle lointain d'animal introuvable : %s" % str(info.far_model))
	models[species] = entry
	return entry

static func _to_root(node: Node3D, root: Node) -> Transform3D:
	var result := Transform3D.IDENTITY
	var at: Node = node
	while at != null and at != root:
		if at is Node3D:
			result = (at as Node3D).transform * result
		at = at.get_parent()
	return result

func _series_for(species: String) -> Dictionary:
	if series.has(species):
		return series[species]
	var entry := {}
	var poses: Dictionary = model(species).poses
	for pose: String in poses:
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = poses[pose].mesh
		multi.instance_count = SERIES_ROOM
		multi.visible_instance_count = 0
		var instance := MultiMeshInstance3D.new()
		instance.name = "%s_%s" % [species, pose]
		instance.multimesh = multi
		instance.material_override = material()
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)
		entry[pose] = {"multi": multi, "node": instance, "offset": poses[pose].offset, "used": 0}
	series[species] = entry
	return entry

# Modèle animé de cette place pour cette espèce (créé la première fois, puis gardé).
func _slot_model(slot: Dictionary, species: String) -> bool:
	if slot.species == species and slot.node != null:
		return true
	if slot.node != null:
		_rest_slot(slot)
	if not slot.models.has(species):
		var entry := model(species)
		if entry.scene == null:
			return false
		var node: Node3D = (entry.scene as PackedScene).instantiate()
		node.name = "Animal_%s" % species
		for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			part.material_override = material()
		add_child(node)
		slot.models[species] = {"node": node, "player": node.find_child("AnimationPlayer", true, false)}
	slot.species = species
	slot.node = slot.models[species].node
	slot.player = slot.models[species].player
	slot.clip = ""
	slot.rate = 1.0
	return true

func _rest_slot(slot: Dictionary) -> void:
	if slot.node != null:
		slot.node.visible = false
		slot.node.process_mode = Node.PROCESS_MODE_DISABLED
	if slot.animal != null:
		slot.animal.slot = -1
	slot.animal = null
	slot.family = null
	slot.node = null
	slot.player = null
	slot.species = ""

# 0.0.9.3 : un animal retiré du monde (Créatif) : sa place se libère tout de suite.
func release(animal) -> void:
	if animal.slot >= 0 and animal.slot < slots.size():
		_rest_slot(slots[animal.slot])
	animal.slot = -1
	for index in range(far_drawn.size() - 1, -1, -1):
		if far_drawn[index][0] == animal:
			far_drawn.remove_at(index)

# 0.0.9.3 (Paramètres → Vidéo, « Animation des animaux ») : nombre d'animaux animés au plus. Les places en trop sont
# libérées (leurs modèles gardés, cachés) ; il en faut plus : ajoutées.
func set_max_animated(count: int) -> void:
	count = maxi(count, 0)
	if count == max_animated and slots.size() == count:
		return
	while slots.size() > count:
		var slot: Dictionary = slots.pop_back()
		_rest_slot(slot)
		for kept: Dictionary in slot.models.values():
			(kept.node as Node).queue_free()
	while slots.size() < count:
		slots.append({"animal": null, "family": null, "species": "", "node": null, "player": null, "clip": "", "rate": 1.0, "models": {}})
	max_animated = count
	_wait = 0.0

func animated_count() -> int:
	var total := 0
	for slot: Dictionary in slots:
		if slot.animal != null:
			total += 1
	return total

func series_count() -> int:
	return far_drawn.size()

func update(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = PICK_EVERY
		_choose()
	_place_animated()
	_place_series()

func _eye() -> Vector3:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	return camera.global_position if camera != null else animals.observer

# Qui est dessiné, et comment : les max_animated plus proches avec leur squelette, les autres en série.
func _choose() -> void:
	var eye := _eye()
	var limit := draw_distance * draw_distance
	var candidates: Array = []
	for family in animals.near:
		for animal in family.members:
			var distance: float = eye.distance_squared_to(animal.position)
			if distance <= limit:
				# Déjà animé : gardé tant qu'un autre n'est pas nettement plus près.
				candidates.append([distance * (0.7 if animal.slot >= 0 else 1.0), animal, family])
	candidates.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var wanted := {}
	for index in range(mini(max_animated, candidates.size())):
		wanted[candidates[index][1]] = candidates[index][2]
	for slot: Dictionary in slots:
		if slot.animal != null and not wanted.has(slot.animal):
			_rest_slot(slot)
	far_drawn.clear()
	for entry: Array in candidates:
		var animal = entry[1]
		if not wanted.has(animal):
			far_drawn.append([animal, entry[2]])
			continue
		if animal.slot >= 0:
			continue
		for index in range(slots.size()):
			var slot: Dictionary = slots[index]
			if slot.animal == null and _slot_model(slot, entry[2].species):
				slot.animal = animal
				slot.family = entry[2]
				animal.slot = index
				slot.node.process_mode = Node.PROCESS_MODE_INHERIT
				slot.node.visible = true
				break
		if animal.slot < 0:
			far_drawn.append([animal, entry[2]])

func _place_animated() -> void:
	for slot: Dictionary in slots:
		var animal = slot.animal
		if animal == null:
			continue
		var family = slot.family
		var info: Dictionary = family.info
		var size: float = float(info.height) * animal.size / float(models[slot.species].top)
		var node: Node3D = slot.node
		node.transform = Transform3D(Basis(Vector3.UP, animal.heading).scaled(Vector3(size, size, size)), animal.position)
		var player: AnimationPlayer = slot.player
		if player == null:
			continue
		var state: int = animal.state
		var clip: String = Species.STATE_CLIPS[state]
		var rate := 1.0
		if state == Species.WALK:
			rate = animal.speed / float(info.walk)
		elif state == Species.BOUND:
			rate = animal.speed / float(info.run)
		elif animal.airborne:
			clip = Species.STATE_CLIPS[Species.BOUND]
		if clip != slot.clip:
			slot.clip = clip
			if player.has_animation(clip):
				player.play(clip, BLEND)
		if not is_equal_approx(rate, slot.rate):
			slot.rate = rate
			player.speed_scale = rate

func _place_series() -> void:
	for species: String in series:
		for pose: String in series[species]:
			series[species][pose].used = 0
	if far_drawn.is_empty() and series.is_empty():
		return
	for entry: Array in far_drawn:
		var animal = entry[0]
		var family = entry[1]
		var poses := _series_for(family.species)
		var moving: bool = animal.state == Species.WALK or animal.state == Species.BOUND or animal.airborne
		var pose := "Court" if moving else "Assis"
		if not poses.has(pose):
			continue
		var target: Dictionary = poses[pose]
		if int(target.used) >= SERIES_ROOM:
			continue
		var info: Dictionary = family.info
		var size: float = float(info.height) * animal.size / float(models[family.species].top)
		var at: Vector3 = animal.position
		if animal.state == Species.BOUND:
			at.y += absf(sin(animal.hop / HOP_LENGTH * PI)) * HOP_HEIGHT * float(info.height) / 0.35
		var placed := Transform3D(Basis(Vector3.UP, animal.heading).scaled(Vector3(size, size, size)), at) * (target.offset as Transform3D)
		(target.multi as MultiMesh).set_instance_transform(int(target.used), placed)
		target.used = int(target.used) + 1
	var eye: Vector3 = animals.observer
	var box := AABB(eye - Vector3(draw_distance + 8.0, 80.0, draw_distance + 8.0), Vector3(draw_distance + 8.0, 80.0, draw_distance + 8.0) * 2.0)
	for species: String in series:
		for pose: String in series[species]:
			var target: Dictionary = series[species][pose]
			(target.multi as MultiMesh).visible_instance_count = int(target.used)
			(target.node as MultiMeshInstance3D).custom_aabb = box

# Préchauffage des shaders (world.gd, rendu Compatibility) : une copie de chaque sorte de modèle d'animal.
func warm_copies() -> Array:
	var copies: Array = []
	for species: String in Species.SPECIES:
		var entry := model(species)
		if entry.mesh != null:
			var animated := MeshInstance3D.new()
			animated.mesh = entry.mesh
			animated.material_override = material()
			copies.append(animated)
		for pose: String in entry.poses:
			var multi := MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.mesh = entry.poses[pose].mesh
			multi.instance_count = 1
			var lying := MultiMeshInstance3D.new()
			lying.multimesh = multi
			lying.material_override = material()
			copies.append(lying)
	return copies
