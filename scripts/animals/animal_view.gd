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
#
# 0.0.9.5 : les sphères (#59) sont faites ici, par le code : une boule lumineuse cerclée d'un anneau doré (comme l'orbe de
# l'accueil), toutes dessinées en série (un seul appel par surface), leur couleur et leur éclat dans les données de
# chaque instance (frappée : un éclat ; battue : elle grossit un peu en s'éteignant). Elles roulent (animals.gd, spin).
# Les terriers des renards (#330) : un petit monticule de terre et son trou sombre, dessinés en série devant les
# familles proches (le terrain ne change pas). Un animal battu (mort douce) se couche, rapetisse et s'enfonce un peu.
#
# 0.0.9.6 (#326) : coup reçu (demande de l'utilisateur : qu'on le voie) : l'animal frappé passe en priorité parmi les
# animés et s'éclaire de rouge un instant (une seconde matière, échangée le temps de l'éclat : rien par image) ; les
# sphères et les piranhas : par leurs données d'instance. Les piranhas (assets/animals/piranha.glb, un modèle sans
# squelette) sont tous dessinés en série, hors de la limite des animés : leur queue ondule dans la carte graphique
# (FISH_SHADER), plus vite quand ils nagent vite ; battus, ils se retournent et remontent doucement. Le galop et le trot
# ne sont jamais joués plus vite que RATE_MAX (un renard en fuite ne s'agite plus).
const Species = preload("res://scripts/animals/animal_species.gd")
const RATE_MAX := 1.25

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
# Modèles lus, par espèce ; 0.0.9.51 : gardés d'un monde à l'autre (relus à chaque ouverture avant).
static var models: Dictionary = {}
var series: Dictionary = {}
var far_drawn: Array = []
# 0.0.9.5 : sphères et terriers dessinés en ce moment ([animal, famille] ; familles).
var sphere_drawn: Array = []
var dens_drawn: Array = []
var _spheres: MultiMeshInstance3D
var _dens: MultiMeshInstance3D
var _wait := 0.0
static var _hit_material: StandardMaterial3D
# 0.0.9.6 : piranhas dessinés ([animal, famille]).
var fish_drawn: Array = []
var _fish: MultiMeshInstance3D
const FISH_ROOM := 160
const SPHERE_ROOM := 96
const DEN_ROOM := 24
const DEFEAT_TIME := 1.6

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
	return AnimalFur.skin()

# 0.0.9.13 : or brillant (couronne de Nekoshi) ; 0.0.9.35 : partagé avec le personnage (animal_fur.gd), comme la fourrure.
const AnimalFur = preload("res://scripts/animals/animal_fur.gd")
func gold_material() -> StandardMaterial3D:
	return AnimalFur.gold()

# 0.0.9.6 : la même, éclairée de rouge : l'animal qui vient d'être frappé.
static func hit_material() -> StandardMaterial3D:
	if _hit_material == null:
		_hit_material = AnimalFur.skin().duplicate()
		_hit_material.albedo_color = Color(1.0, 0.72, 0.72)
		_hit_material.emission_enabled = true
		_hit_material.emission = Color(1.0, 0.28, 0.22)
		_hit_material.emission_energy_multiplier = 0.9
	return _hit_material

# --- 0.0.9.51 (optimisation) : prêts d'avance ---
# Ce qu'une sorte d'animal demande la première fois (fichier lu, matière, dessin en série, modèles animés) était créé à
# l'image où elle apparaissait : jusqu'à 26 à 41 ms d'un coup, en marchant. Maintenant les fichiers se lisent en arrière-plan
# dès l'ouverture du monde (read_ahead), et le reste se prépare une chose par image (warm_next) : derrière l'écran de
# chargement, puis aux images calmes. Mêmes modèles, mêmes places : seulement plus tôt. Pas en rendu Compatibility (Web :
# warm_copies s'en charge), ni sans fenêtre (les essais appellent warm_next eux-mêmes).
static var _asked: Dictionary = {}

static func _paths(species: String) -> Array:
	var info: Dictionary = Species.SPECIES[species]
	return ["model", "far_model", "fish_model", "bird_model"].map(func(key: String) -> String: return str(info.get(key, ""))).filter(func(path: String) -> bool: return not path.is_empty())

static func _ready_ahead() -> bool:
	return RenderingServer.get_current_rendering_method() != "gl_compatibility" and DisplayServer.get_name() != "headless"

# versions : les espèces de ce monde (monde.json, « animaux »).
static func read_ahead(versions: Dictionary) -> void:
	if not _ready_ahead():
		return
	for species: String in versions:
		if not Species.SPECIES.has(species) or models.has(species):
			continue
		for path: String in _paths(species):
			if not _asked.has(path) and not ResourceLoader.has_cached(path) and ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path) == OK:
				_asked[path] = true

static func _read(path: String) -> PackedScene:
	return ResourceLoader.load_threaded_get(path) if _asked.erase(path) else load(path)

# Ses fichiers sont-ils encore en train d'être lus ? (les demander maintenant ferait attendre).
static func _still_read(species: String) -> bool:
	return _paths(species).any(func(path: String) -> bool: return _asked.has(path) and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS)

# null : liste pas encore faite.
var _to_warm = null
var _short_at := 0

# Prépare la prochaine chose ; faux : tout est prêt.
func warm_next() -> bool:
	if _to_warm == null:
		_to_warm = []
		if not _ready_ahead():
			return false
		prepare_all()
	if not _to_warm.is_empty():
		var next: Array = _to_warm[0]
		if _still_read(next[1]):
			return true
		_to_warm.pop_front()
		_warm(next[0], next[1])
		return true
	return _ready_ahead() and _warm_missing()

# Tout ce que les animaux de ce monde demanderont : une ligne par chose, dans l'ordre.
func prepare_all() -> void:
	_to_warm = []
	for species: String in animals.by_species:
		if (animals.by_species[species] as Array).is_empty():
			continue
		var info: Dictionary = Species.SPECIES[species]
		match str(info.get("drawn", "")):
			"":
				_to_warm.append_array([["modele", species], ["serie", species], ["place", species]])
			var kind:
				_to_warm.append_array([["maillage", species], [kind, species]])
		if bool(info.get("den", false)):
			_to_warm.append(["terrier", species])
		for work: String in ["loge", "nest", "caches"]:
			if bool(info.get(work, false)):
				_to_warm.append([{"loge": "loge", "nest": "nid", "caches": "cachette"}[work], species])
		if bool(info.get("caches", false)):
			_to_warm.append(["noisette", species])

func _warm(what: String, species: String) -> void:
	match what:
		"modele":
			model(species)
		"serie":
			_series_for(species)
		"place":
			_warm_slot(species)
		"maillage":
			match str(Species.SPECIES[species].drawn):
				"sphere":
					sphere_mesh()
				"fish":
					fish_mesh()
					fish_material()
				"pic":
					pic_mesh()
					pic_material()
		"sphere":
			_sphere_node()
		"fish":
			_fish_node()
		"pic":
			_pic_node()
		"terrier":
			_den_node()
		"noisette":
			_nut_node()
		_:
			_work_node(what)

# Un modèle animé de plus pour cette espèce, caché, dans une place qui n'en a pas encore ; faux : elles en ont toutes.
func _warm_slot(species: String) -> bool:
	var best: Dictionary = {}
	for slot: Dictionary in slots:
		if not slot.models.has(species) and (best.is_empty() or (slot.animal == null and best.animal != null) or ((slot.animal == null) == (best.animal == null) and slot.models.size() < best.models.size())):
			best = slot
	if best.is_empty() or not _make_model(best, species):
		return false
	var made: Node3D = best.models[species].node
	made.visible = false
	made.process_mode = Node.PROCESS_MODE_DISABLED
	return true

# Une famille arrive (elle vit de près avant d'être dessinée) : ses modèles animés, un par image, avant qu'on la voie.
# Avant : une bande de rats créait les siens dans la même image (0,5 à 2 ms chacun).
func _warm_missing() -> bool:
	if Time.get_ticks_msec() < _short_at:
		return false
	var wanted := {}
	for family in animals.near:
		if not family.info.has("drawn"):
			wanted[family.species] = int(wanted.get(family.species, 0)) + family.members.size()
	for species: String in wanted:
		var made := 0
		for slot: Dictionary in slots:
			if slot.models.has(species):
				made += 1
		if made < mini(int(wanted[species]), slots.size()) and _warm_slot(species):
			return true
	_short_at = Time.get_ticks_msec() + 500
	return false

# Modèles d'une espèce, lus une fois : la scène animée, sa hauteur au repos, et les deux modèles figés.
static func model(species: String) -> Dictionary:
	if models.has(species):
		return models[species]
	var info: Dictionary = Species.SPECIES[species]
	var entry := {"scene": null, "top": 1.0, "mesh": null, "poses": {}}
	if ResourceLoader.exists(str(info.model)):
		var scene := _read(str(info.model))
		var probe: Node = scene.instantiate()
		# 0.0.9.8 (#60) : les pièces cachées (la couronne de Brioche, pour Brioche céleste) ne comptent pas.
		var hidden: Array = info.get("hidden", [])
		var golden: Array = info.get("gold", []) + info.get("extra", []) + info.get("fur", [])
		var found := probe.find_children("*", "MeshInstance3D", true, false).filter(func(part: Node) -> bool: return not hidden.has(str(part.name)) and not golden.has(str(part.name)))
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
		var far_scene := _read(str(info.far_model))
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
		instance.material_override = AnimalFur.under_fur() if Species.SPECIES[species].has("fur") else material()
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
	if not slot.models.has(species) and not _make_model(slot, species):
		return false
	slot.species = species
	slot.node = slot.models[species].node
	slot.player = slot.models[species].player
	slot.clip = ""
	# 0.0.9.51 : la vitesse où ce modèle s'est arrêté (repris après une course ou une grimpe, il la gardait au repos).
	slot.rate = slot.player.speed_scale if slot.player != null else 1.0
	return true

# Le modèle animé d'une espèce pour cette place, avec ses matières ; faux : pas de modèle.
func _make_model(slot: Dictionary, species: String) -> bool:
	var entry := model(species)
	if entry.scene == null:
		return false
	var node: Node3D = (entry.scene as PackedScene).instantiate()
	node.name = "Animal_%s" % species
	var parts: Array = node.find_children("*", "MeshInstance3D", true, false)
	# 0.0.9.8 (#60) : pièces cachées (la couronne de Brioche) : pas dessinées.
	var hidden: Array = Species.SPECIES[species].get("hidden", [])
	for part: MeshInstance3D in parts.duplicate():
		if hidden.has(str(part.name)):
			part.visible = false
			parts.erase(part)
	# 0.0.9.13 (demande de l'utilisateur) : pièces en or (la couronne de Brioche) : brillantes, toujours dorées.
	var golden: Array = Species.SPECIES[species].get("gold", [])
	for part: MeshInstance3D in parts.duplicate():
		if golden.has(str(part.name)):
			part.material_override = gold_material()
			parts.erase(part)
	# 0.0.9.35 (#388) : sa fourrure (« fur »), de près seulement.
	var furry: Array = Species.SPECIES[species].get("fur", [])
	for part: MeshInstance3D in parts.duplicate():
		if furry.has(str(part.name)):
			AnimalFur.dress(part, AnimalFur.reach())
			parts.erase(part)
	var look: Material = AnimalFur.under_fur() if not furry.is_empty() else material()
	for part: MeshInstance3D in parts:
		part.material_override = look
	add_child(node)
	slot.models[species] = {"node": node, "player": node.find_child("AnimationPlayer", true, false), "parts": parts, "lit": false, "look": look}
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
	for index in range(sphere_drawn.size() - 1, -1, -1):
		if sphere_drawn[index][0] == animal:
			sphere_drawn.remove_at(index)
	for index in range(fish_drawn.size() - 1, -1, -1):
		if fish_drawn[index][0] == animal:
			fish_drawn.remove_at(index)
	for index in range(pic_drawn.size() - 1, -1, -1):
		if pic_drawn[index][0] == animal:
			pic_drawn.remove_at(index)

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
	return far_drawn.size() + sphere_drawn.size() + fish_drawn.size() + pic_drawn.size()

func update(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = PICK_EVERY
		_choose()
		_choose_works(_eye(), draw_distance * draw_distance)
		_place_works()
	_place_animated()
	_place_nuts()
	_place_series()
	_place_spheres()
	_place_dens()
	_place_fish()
	_place_pics()

func _eye() -> Vector3:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	return camera.global_position if camera != null else animals.observer

# Qui est dessiné, et comment : les max_animated plus proches avec leur squelette, les autres en série.
func _choose() -> void:
	var eye := _eye()
	var limit := draw_distance * draw_distance
	var candidates: Array = []
	sphere_drawn.clear()
	fish_drawn.clear()
	dens_drawn.clear()
	pic_drawn.clear()
	for family in animals.near:
		if bool(family.info.get("den", false)) and dens_drawn.size() < DEN_ROOM and eye.distance_squared_to(Vector3(family.home.x, eye.y, family.home.y)) <= limit:
			dens_drawn.append(family)
		var drawn := str(family.info.get("drawn", ""))
		for animal in family.members:
			var distance: float = eye.distance_squared_to(animal.position)
			if drawn == "sphere":
				if distance <= limit and sphere_drawn.size() < SPHERE_ROOM:
					sphere_drawn.append([animal, family])
				continue
			if drawn == "fish":
				if distance <= limit and fish_drawn.size() < FISH_ROOM:
					fish_drawn.append([animal, family])
				continue
			# 0.0.9.11 (#189) : les pics, en série ; dans sa loge ou son nid (endormi) : pas dessiné.
			if animals.inside(animal, family):
				continue
			if drawn == "pic":
				if distance <= limit and pic_drawn.size() < PIC_ROOM:
					pic_drawn.append([animal, family])
				continue
			# 0.0.9.10 (#60) : Brioche parti en Brioche céleste (le temps de l'éclair) : pas dessiné ici.
			if animal.away > 0.0:
				continue
			if distance <= limit:
				# Déjà animé : gardé tant qu'un autre n'est pas nettement plus près. 0.0.9.6 : celui qu'on vient de frapper
				# passe devant (on voit son éclat et son recul).
				candidates.append([distance * (0.7 if animal.slot >= 0 else 1.0) * (0.05 if animal.flash > 0.0 else 1.0), animal, family])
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
		var index := _free_slot(entry[2].species)
		if index >= 0 and _slot_model(slots[index], entry[2].species):
			var slot: Dictionary = slots[index]
			slot.animal = animal
			slot.family = entry[2]
			animal.slot = index
			slot.node.process_mode = Node.PROCESS_MODE_INHERIT
			slot.node.visible = true
		else:
			far_drawn.append([animal, entry[2]])

# 0.0.9.51 (optimisation) : une place libre pour cette espèce : d'abord une qui a déjà son modèle. Avant, la première venue :
# 39 modèles animés créés pour 16 places en marchant (0,5 à 2 ms chacun, à l'image où l'animal approche).
func _free_slot(species: String) -> int:
	var first := -1
	for index in range(slots.size()):
		var slot: Dictionary = slots[index]
		if slot.animal != null:
			continue
		if slot.models.has(species):
			return index
		if first < 0:
			first = index
	return first

func _place_animated() -> void:
	for slot: Dictionary in slots:
		var animal = slot.animal
		if animal == null:
			continue
		var family = slot.family
		var info: Dictionary = family.info
		var size: float = float(info.height) * animal.size / float(models[slot.species].top)
		var at: Vector3 = animal.position
		# 0.0.9.5 : mort douce : il se couche, rapetisse et s'enfonce un peu.
		if animal.dying > 0.0:
			var left := clampf(animal.dying / DEFEAT_TIME, 0.0, 1.0)
			size *= lerpf(0.55, 1.0, left)
			at.y -= (1.0 - left) * 0.06
		# 0.0.9.36 (#364) : tout juste posé (Créatif) : il grandit d'un petit bond.
		if animal.appear > 0.0:
			var grown: float = 1.0 - animal.appear / animals.APPEAR
			size *= clampf(0.15 + 0.85 * grown + sin(grown * PI) * 0.18, 0.05, 1.2)
		var node: Node3D = slot.node
		node.visible = animal.away <= 0.0
		# 0.0.9.37 (#371) : dans son trou, il se fait petit ; la tête en bas : retourné sur le tronc (autour de son ventre),
		# ou basculé en avant (il sort de son trou, il se pose au sol).
		size *= animal.den_size
		var turned := Basis(Vector3.UP, animal.heading)
		if animal.flip > 0.0:
			var middle: float = float(info.height) * animal.size * animal.den_size * 0.5
			var over: float = PI * smoothstep(0.0, 1.0, animal.flip)
			turned = turned * (Basis(Vector3.BACK, over) if animal.state == Species.CLIMB and animal.den != SquirrelLife.SORT and animal.den != SquirrelLife.GUETTE else Basis(Vector3.RIGHT, over))
			at += Vector3.UP * middle - turned * (Vector3.UP * middle)
		node.transform = Transform3D(turned.scaled(Vector3(size, size, size)), at)
		# 0.0.9.6 : frappé : éclairé de rouge le temps de l'éclat.
		var kept: Dictionary = slot.models[slot.species]
		var lit: bool = animal.flash > 0.0
		if lit != bool(kept.get("lit", false)):
			kept.lit = lit
			for part: MeshInstance3D in kept.get("parts", []):
				part.material_override = hit_material() if lit else kept.look
		var player: AnimationPlayer = slot.player
		if player == null:
			continue
		var state: int = animal.state
		var clip: String = Species.clip_of(info, state, animal.variant)
		var rate := 1.0
		if state == Species.WALK:
			rate = minf(animal.speed / float(info.walk), RATE_MAX * 1.6)
		elif state == Species.BOUND:
			rate = minf(animal.speed / float(info.get("gait", info.run)), RATE_MAX)
		elif state == Species.CLIMB:
			# Accroché au tronc sans bouger : la pose de la grimpe, presque figée.
			rate = 1.0 if animal.climb_phase != 0 else 0.12
			if animal.den == SquirrelLife.GUETTE:
				clip = Species.clip_of(info, Species.WATCH)
				rate = 1.0
		elif animal.airborne:
			clip = Species.clip_of(info, Species.BOUND)
		if animal.dying > 0.0:
			clip = Species.clip_of(info, Species.SLEEP)
		if clip != slot.clip:
			slot.clip = clip
			if player.has_animation(clip):
				player.play(clip, BLEND)
			elif player.has_animation(Species.clip_of(info, Species.REST)):
				player.play(Species.clip_of(info, Species.REST), BLEND)
		if not is_equal_approx(rate, slot.rate):
			slot.rate = rate
			player.speed_scale = rate

# 0.0.9.34 (#380) : où est sa gueule en ce moment (« mouth » de l'espèce : os et point du modèle au repos), pour dessiner
# ce qu'il porte. Pas animé (dessiné en série, ou pas dessiné) : à peu près, devant lui à mi-hauteur.
func mouth_of(animal, family) -> Vector3:
	var info: Dictionary = family.info
	var tall: float = float(info.height) * animal.size
	var ahead := Vector3(sin(animal.heading), 0.0, cos(animal.heading))
	if info.has("mouth"):
		var found := on_bone(animal, str(info.mouth[0]), info.mouth[1])
		if found.is_finite():
			return found
	return animal.position + ahead * tall * 0.6 + Vector3.UP * tall * 0.45

# 0.0.9.36 (#364) : un point du modèle au repos, porté par un os, là où il est en ce moment (monde) ; INF : pas animé.
func on_bone(animal, bone_name: String, point: Vector3) -> Vector3:
	if animal.slot < 0 or animal.slot >= slots.size() or slots[animal.slot].animal != animal:
		return Vector3.INF
	var slot: Dictionary = slots[animal.slot]
	var kept: Dictionary = slot.models[slot.species]
	if not kept.has("skeleton"):
		var found: Array = (kept.node as Node).find_children("*", "Skeleton3D", true, false)
		kept.skeleton = found[0] if not found.is_empty() else null
		kept.bones = {}
	if kept.skeleton == null:
		return Vector3.INF
	var bones: Skeleton3D = kept.skeleton
	if not kept.bones.has(bone_name):
		kept.bones[bone_name] = bones.find_bone(bone_name)
	var bone: int = kept.bones[bone_name]
	if bone < 0:
		return Vector3.INF
	return bones.global_transform * (bones.get_bone_global_pose(bone) * (bones.get_bone_global_rest(bone).affine_inverse() * point))

# Le chemin de la main qui le caresse (« back » de l'espèce) : [[centre (monde), rayon (m), côté touché (monde)], …], de la
# tête à la croupe ; côté : vers le haut, sinon celui de l'os (4e valeur : le dos d'un renard assis) ; [] : pas animé.
func back_of(animal, family) -> Array:
	var info: Dictionary = family.info
	var path := []
	if not info.has("back") or animal.slot < 0:
		return path
	var size: float = float(info.height) * animal.size / float(model(family.species).top)
	for stop: Array in info.back:
		var at := on_bone(animal, str(stop[0]), stop[1])
		if not at.is_finite():
			return []
		var side := Vector3.UP
		if stop.size() > 3:
			side = (on_bone(animal, str(stop[0]), (stop[1] as Vector3) + (stop[3] as Vector3)) - at).normalized()
		path.append([at, float(stop[2]) * size, side])
	return path

# 0.0.9.37 (#371) : la noisette qu'un écureuil porte dans la gueule (dessinée seulement), en série ; quand il l'enterre, elle
# disparaît sous la terre à la moitié de son geste.
const SquirrelLife = preload("res://scripts/animals/squirrel_life.gd")
const NUT_ROOM := 6
var _nuts: MultiMeshInstance3D
var nuts_drawn := 0

func _nut_node() -> MultiMeshInstance3D:
	if _nuts == null:
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = work_mesh("noisette", material())
		multi.instance_count = NUT_ROOM
		multi.visible_instance_count = 0
		_nuts = MultiMeshInstance3D.new()
		_nuts.name = "Noisettes portées"
		_nuts.multimesh = multi
		_nuts.custom_aabb = AABB(Vector3(-4096.0, -512.0, -4096.0), Vector3(8192.0, 1024.0, 8192.0))
		add_child(_nuts)
	return _nuts

func _place_nuts() -> void:
	nuts_drawn = 0
	for slot: Dictionary in slots:
		var animal = slot.animal
		if animal == null or not animal.carry or nuts_drawn >= NUT_ROOM or (animal.state == Species.DIG and animal.time_left < SquirrelLife.DIG_TIME * 0.5):
			continue
		_nut_node().multimesh.set_instance_transform(nuts_drawn, Transform3D(Basis(Vector3.UP, animal.heading).scaled(Vector3.ONE * animal.den_size * animal.size), mouth_of(animal, slot.family) - Vector3.UP * 0.012 * animal.size))
		nuts_drawn += 1
	if _nuts != null:
		_nuts.multimesh.visible_instance_count = nuts_drawn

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
		# 0.0.9.5 : le renard trotte (pas de bonds) ; l'écureuil bondit.
		if animal.state == Species.BOUND and not info.get("clips", {}).has("saut"):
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

# --- 0.0.9.5 (#59) : les sphères ---
# Boule de diamètre 1 (couleur des sommets : blanc, prend la teinte de la sphère) et son anneau doré (noir : la teinte de
# l'anneau), en deux surfaces ; la matière lit la teinte et l'éclat de chaque sphère (données de l'instance).
static var _sphere_mesh: ArrayMesh
static var _sphere_material: ShaderMaterial
const SPHERE_SHADER := """
shader_type spatial;
render_mode cull_back;
varying vec4 tint;
void vertex() {
	tint = INSTANCE_CUSTOM;
}
void fragment() {
	vec3 ring = vec3(0.96, 0.78, 0.36);
	vec3 base = mix(ring, tint.rgb, COLOR.r);
	ALBEDO = base * 0.6;
	ROUGHNESS = 0.14;
	METALLIC = 0.15;
	SPECULAR = 0.8;
	RIM = 0.45;
	RIM_TINT = 0.3;
	EMISSION = base * 0.55 * tint.a;
}
"""

static func _painted(arrays: Array, color: Color) -> Array:
	var colors := PackedColorArray()
	colors.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	colors.fill(color)
	arrays[Mesh.ARRAY_COLOR] = colors
	return arrays

static func sphere_mesh() -> ArrayMesh:
	if _sphere_mesh != null:
		return _sphere_mesh
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 18
	ball.rings = 9
	var ring := TorusMesh.new()
	ring.inner_radius = 0.49
	ring.outer_radius = 0.55
	ring.rings = 18
	ring.ring_segments = 5
	_sphere_mesh = ArrayMesh.new()
	_sphere_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _painted(ball.get_mesh_arrays(), Color.WHITE))
	_sphere_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _painted(ring.get_mesh_arrays(), Color.BLACK))
	for surface in range(_sphere_mesh.get_surface_count()):
		_sphere_mesh.surface_set_material(surface, sphere_material())
	return _sphere_mesh

static func sphere_material() -> ShaderMaterial:
	if _sphere_material == null:
		var shader := Shader.new()
		shader.code = SPHERE_SHADER
		_sphere_material = ShaderMaterial.new()
		_sphere_material.shader = shader
	return _sphere_material

func _sphere_node() -> MultiMeshInstance3D:
	if _spheres == null:
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_custom_data = true
		multi.mesh = sphere_mesh()
		multi.instance_count = SPHERE_ROOM
		multi.visible_instance_count = 0
		_spheres = MultiMeshInstance3D.new()
		_spheres.name = "Spheres"
		_spheres.multimesh = multi
		add_child(_spheres)
	return _spheres

func _place_spheres() -> void:
	if sphere_drawn.is_empty() and _spheres == null:
		return
	var multi := _sphere_node().multimesh
	var used := 0
	for entry: Array in sphere_drawn:
		var animal = entry[0]
		var family = entry[1]
		var size: float = float(family.info.height) * animal.size
		var glow: float = 1.0 + 4.0 * float(animal.flash)
		if animal.dying > 0.0:
			# Battue : elle s'illumine, grossit un peu, puis s'éteint (les petites lueurs : world.gd).
			var left := clampf(animal.dying / DEFEAT_TIME, 0.0, 1.0)
			glow = 1.0 + 3.0 * (1.0 - left)
			size *= lerpf(1.25, 1.0, left)
		var tint: Color = Species.sphere_color(family.seed, animal.rank)
		var place := Transform3D((animal.spin as Basis).scaled(Vector3(size, size, size)), animal.position + Vector3.UP * size * 0.5)
		multi.set_instance_transform(used, place)
		multi.set_instance_custom_data(used, Color(tint.r, tint.g, tint.b, glow))
		used += 1
	multi.visible_instance_count = used
	var eye: Vector3 = animals.observer
	_spheres.custom_aabb = AABB(eye - Vector3(draw_distance + 8.0, 80.0, draw_distance + 8.0), Vector3(draw_distance + 8.0, 80.0, draw_distance + 8.0) * 2.0)

# --- 0.0.9.5 (#330) : les terriers des renards ---
# Un petit monticule de terre (demi-boule aplatie) et, sur son devant, le trou : un disque sombre penché. Couleurs des
# sommets, la matière commune des animaux.
static var _den_mesh: ArrayMesh

static func den_mesh(look: Material) -> ArrayMesh:
	if _den_mesh != null:
		return _den_mesh
	var mound := SphereMesh.new()
	mound.radius = 0.5
	mound.height = 0.5
	mound.is_hemisphere = true
	mound.radial_segments = 14
	mound.rings = 4
	var hole := SphereMesh.new()
	hole.radius = 0.5
	hole.height = 1.0
	hole.radial_segments = 12
	hole.rings = 4
	var earth := _painted(mound.get_mesh_arrays(), Color(0.33, 0.23, 0.14))
	var dark := _painted(hole.get_mesh_arrays(), Color(0.04, 0.03, 0.025))
	# Monticule : 1 m sur 0,8 m, 0,25 m de haut. Trou : 0,36 m sur 0,26 m, sur le devant (+Z), penché vers l'avant.
	var mound_form := Transform3D(Basis.from_scale(Vector3(1.0, 0.5, 0.8)), Vector3.ZERO)
	var hole_form := Transform3D(Basis(Vector3.RIGHT, -0.95) * Basis.from_scale(Vector3(0.36, 0.26, 0.05)), Vector3(0.0, 0.09, 0.33))
	_den_mesh = ArrayMesh.new()
	for pair: Array in [[earth, mound_form], [dark, hole_form]]:
		var arrays: Array = pair[0]
		var form: Transform3D = pair[1]
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for index in range(points.size()):
			points[index] = form * points[index]
			normals[index] = (form.basis.inverse().transposed() * normals[index]).normalized()
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TANGENT] = null
		_den_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_den_mesh.surface_set_material(_den_mesh.get_surface_count() - 1, look)
	return _den_mesh

func _den_node() -> MultiMeshInstance3D:
	if _dens == null:
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = den_mesh(material())
		multi.instance_count = DEN_ROOM
		multi.visible_instance_count = 0
		_dens = MultiMeshInstance3D.new()
		_dens.name = "Terriers"
		_dens.multimesh = multi
		add_child(_dens)
	return _dens

func _place_dens() -> void:
	if dens_drawn.is_empty() and _dens == null:
		return
	_den_node()
	var used := 0
	for family in dens_drawn:
		var facing: float = animals.den_facing(family)
		var front := Vector2.from_angle(facing)
		var ground: float = animals._floor(family.home.x, family.home.y)
		_dens.multimesh.set_instance_transform(used, Transform3D(Basis(Vector3.UP, atan2(front.x, front.y)), Vector3(family.home.x, ground - 0.05, family.home.y)))
		used += 1
	_dens.multimesh.visible_instance_count = used
	var eye: Vector3 = animals.observer
	_dens.custom_aabb = AABB(eye - Vector3(draw_distance + 8.0, 80.0, draw_distance + 8.0), Vector3(draw_distance + 8.0, 80.0, draw_distance + 8.0) * 2.0)

# --- 0.0.9.6 (#326) : les piranhas ---
# Modèle fait dans Blender (piranha.glb : tête vers +Z, longueur 1, origine au milieu du corps, couleurs des sommets).
# Données d'instance : r : phase du battement de la queue, g : force (plus forte en nageant vite), b : éclat d'un coup.
const FISH_SHADER := """
shader_type spatial;
render_mode cull_disabled;
varying float flash;
void vertex() {
	flash = INSTANCE_CUSTOM.b;
	float back = clamp(0.3 - VERTEX.z, 0.0, 1.0);
	VERTEX.x += sin(INSTANCE_CUSTOM.r - VERTEX.z * 7.0) * back * back * 0.2 * INSTANCE_CUSTOM.g;
}
void fragment() {
	ALBEDO = mix(COLOR.rgb, vec3(1.0, 0.78, 0.74), flash * 0.6);
	ROUGHNESS = 0.42;
	SPECULAR = 0.6;
	EMISSION = vec3(1.0, 0.28, 0.22) * flash * 0.8;
}
"""
static var _fish_mesh: Mesh
static var _fish_material: ShaderMaterial
static var _fish_loaded := false

static func fish_mesh() -> Mesh:
	if _fish_loaded:
		return _fish_mesh
	_fish_loaded = true
	var path := str(Species.SPECIES.piranha.get("fish_model", ""))
	if not ResourceLoader.exists(path):
		push_error("Modèle du piranha introuvable : %s" % path)
		return null
	var probe: Node = _read(path).instantiate()
	var found := probe.find_children("*", "MeshInstance3D", true, false)
	if not found.is_empty():
		var part: MeshInstance3D = found[0]
		_fish_mesh = part.mesh
	probe.free()
	return _fish_mesh

static func fish_material() -> ShaderMaterial:
	if _fish_material == null:
		var shader := Shader.new()
		shader.code = FISH_SHADER
		_fish_material = ShaderMaterial.new()
		_fish_material.shader = shader
	return _fish_material

func _fish_node() -> MultiMeshInstance3D:
	if _fish == null:
		var mesh := fish_mesh()
		if mesh == null:
			return null
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_custom_data = true
		multi.mesh = mesh
		multi.instance_count = FISH_ROOM
		multi.visible_instance_count = 0
		_fish = MultiMeshInstance3D.new()
		_fish.name = "Piranhas"
		_fish.multimesh = multi
		_fish.material_override = fish_material()
		_fish.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_fish)
	return _fish

func _place_fish() -> void:
	if (fish_drawn.is_empty() and _fish == null) or _fish_node() == null:
		return
	var multi := _fish.multimesh
	var used := 0
	for entry: Array in fish_drawn:
		var animal = entry[0]
		var family = entry[1]
		var size: float = float(family.info.get("length", 0.3)) * animal.size
		var basis := Basis(Vector3.UP, animal.heading) * Basis(Vector3.RIGHT, animal.pitch)
		var at: Vector3 = animal.position
		var strength: float = clampf(0.35 + animal.speed * 0.4, 0.35, 1.4)
		if animal.dying > 0.0:
			# Battu : il se retourne sur le dos et remonte doucement.
			var gone := 1.0 - clampf(animal.dying / DEFEAT_TIME, 0.0, 1.0)
			basis = basis * Basis(Vector3.BACK, PI * minf(gone * 1.6, 1.0))
			at.y += gone * 0.25
			strength = 0.1
		multi.set_instance_transform(used, Transform3D(basis.scaled(Vector3(size, size, size)), at))
		multi.set_instance_custom_data(used, Color(fposmod(animal.hop * 6.0, TAU), strength, clampf(animal.flash / 0.32, 0.0, 1.0), 0.0))
		used += 1
	multi.visible_instance_count = used
	var eye: Vector3 = animals.observer
	_fish.custom_aabb = AABB(eye - Vector3(draw_distance + 8.0, 80.0, draw_distance + 8.0), Vector3(draw_distance + 8.0, 80.0, draw_distance + 8.0) * 2.0)

# Préchauffage des shaders (world.gd, rendu Compatibility) : une copie de chaque sorte de modèle d'animal.
func warm_copies() -> Array:
	var copies: Array = []
	# 0.0.9.6 : le piranha, sa nage et l'éclat rouge des animaux frappés.
	if fish_mesh() != null:
		var school := MultiMesh.new()
		school.transform_format = MultiMesh.TRANSFORM_3D
		school.use_custom_data = true
		school.mesh = fish_mesh()
		school.instance_count = 1
		var swimming := MultiMeshInstance3D.new()
		swimming.multimesh = school
		swimming.material_override = fish_material()
		copies.append(swimming)
	var ball := MultiMesh.new()
	ball.transform_format = MultiMesh.TRANSFORM_3D
	ball.use_custom_data = true
	ball.mesh = sphere_mesh()
	ball.instance_count = 1
	var rolling := MultiMeshInstance3D.new()
	rolling.multimesh = ball
	copies.append(rolling)
	# 0.0.9.11 (#189) : le pic (sa matière), les loges, nids et cachettes.
	if pic_mesh() != null:
		var pecking := MultiMesh.new()
		pecking.transform_format = MultiMesh.TRANSFORM_3D
		pecking.use_custom_data = true
		pecking.mesh = pic_mesh()
		pecking.instance_count = 1
		var perched := MultiMeshInstance3D.new()
		perched.multimesh = pecking
		perched.material_override = pic_material()
		copies.append(perched)
	for kind: String in works_drawn:
		var shown := MeshInstance3D.new()
		shown.mesh = work_mesh(kind, material())
		copies.append(shown)
	for species: String in Species.SPECIES:
		if not Species.SPECIES[species].has("model"):
			continue
		var entry := model(species)
		if entry.mesh != null:
			var animated := MeshInstance3D.new()
			animated.mesh = entry.mesh
			animated.material_override = material()
			copies.append(animated)
			var struck := MeshInstance3D.new()
			struck.mesh = entry.mesh
			struck.material_override = hit_material()
			copies.append(struck)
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

# --- 0.0.9.11 (#189) : les pics, et ce que font les animaux au monde ---
# Les pics (assets/animals/pic.glb, sans squelette, fait par sources_blender/animaux/pic.py) : tous dessinés en série, hors
# de la limite des animés. Dans la carte graphique (PIC_SHADER) : la tête (sommets plus haut que head_from) frappe le
# tronc par rafales ; les ailes (plus loin que wing_from du milieu) se replient sur le dos quand il est posé et battent
# quand il vole (penché en avant). Données d'instance : r : vol (0 ou 1), g : décalage du rythme, b : il frappe, a : éclat.
const PIC_SHADER := """
shader_type spatial;
render_mode cull_back;
uniform float wing_from = 0.034;
uniform float head_from = 0.146;
varying float flash;
void vertex() {
	flash = INSTANCE_CUSTOM.a;
	float flying = INSTANCE_CUSTOM.r;
	float phase = INSTANCE_CUSTOM.g * 6.2831853;
	if (VERTEX.y > head_from) {
		float burst = step(0.35, sin(TIME * 1.7 + phase));
		float angle = INSTANCE_CUSTOM.b * burst * max(sin(TIME * 30.0 + phase), 0.0) * 0.45;
		float c = cos(angle);
		float s = sin(angle);
		vec2 neck = vec2(VERTEX.y - head_from, VERTEX.z);
		VERTEX.y = head_from + neck.x * c - neck.y * s;
		VERTEX.z = neck.x * s + neck.y * c;
	} else if (abs(VERTEX.x) > wing_from) {
		float side = sign(VERTEX.x);
		float reach = abs(VERTEX.x) - wing_from;
		float beat = 0.95 * sin(TIME * 26.0 + phase);
		float c = cos(beat);
		float s = sin(beat);
		float folded = wing_from * 0.85 + reach * 0.18;
		float open = wing_from + reach * c;
		VERTEX.x = side * mix(folded, open, flying);
		VERTEX.z = mix(VERTEX.z - 0.012, VERTEX.z - reach * s, flying);
	}
}
void fragment() {
	ALBEDO = mix(COLOR.rgb, vec3(1.0, 0.78, 0.74), flash * 0.6);
	ROUGHNESS = 0.7;
	EMISSION = vec3(1.0, 0.28, 0.22) * flash * 0.8;
}
"""
const PIC_ROOM := 64
const PIC_FLY_TILT := 1.15
static var _pic_mesh: Mesh
static var _pic_material: ShaderMaterial
static var _pic_loaded := false
var pic_drawn: Array = []
var _pics: MultiMeshInstance3D

static func pic_mesh() -> Mesh:
	if _pic_loaded:
		return _pic_mesh
	_pic_loaded = true
	var path := str(Species.SPECIES.pic.get("bird_model", ""))
	if not ResourceLoader.exists(path):
		push_error("Modèle du pic introuvable : %s" % path)
		return null
	var probe: Node = _read(path).instantiate()
	var found := probe.find_children("*", "MeshInstance3D", true, false)
	if not found.is_empty():
		_pic_mesh = (found[0] as MeshInstance3D).mesh
	probe.free()
	return _pic_mesh

static func pic_material() -> ShaderMaterial:
	if _pic_material == null:
		var shader := Shader.new()
		shader.code = PIC_SHADER
		_pic_material = ShaderMaterial.new()
		_pic_material.shader = shader
	return _pic_material

func _pic_node() -> MultiMeshInstance3D:
	if _pics == null:
		var mesh := pic_mesh()
		if mesh == null:
			return null
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_custom_data = true
		multi.mesh = mesh
		multi.instance_count = PIC_ROOM
		multi.visible_instance_count = 0
		_pics = MultiMeshInstance3D.new()
		_pics.name = "Pics"
		_pics.multimesh = multi
		_pics.material_override = pic_material()
		add_child(_pics)
	return _pics

func _place_pics() -> void:
	if (pic_drawn.is_empty() and _pics == null) or _pic_node() == null:
		return
	var multi := _pics.multimesh
	var used := 0
	for entry: Array in pic_drawn:
		var animal = entry[0]
		var family = entry[1]
		if used >= PIC_ROOM:
			break
		var size: float = animal.size
		var flying: bool = animal.state == Species.FLY
		var basis := Basis(Vector3.UP, animal.heading)
		if flying:
			basis = basis * Basis(Vector3.RIGHT, PIC_FLY_TILT)
		multi.set_instance_transform(used, Transform3D(basis.scaled(Vector3(size, size, size)), animal.position))
		var phase := float(posmod(int(family.seed) + animal.rank * 37, 100)) / 100.0
		multi.set_instance_custom_data(used, Color(1.0 if flying else 0.0, phase, 1.0 if animal.state == Species.PECK else 0.0, clampf(animal.flash / 0.32, 0.0, 1.0)))
		used += 1
	multi.visible_instance_count = used
	var eye: Vector3 = animals.observer
	_pics.custom_aabb = AABB(eye - Vector3(draw_distance + 8.0, 80.0, draw_distance + 8.0), Vector3(draw_distance + 8.0, 80.0, draw_distance + 8.0) * 2.0)

# Loges (trou sombre ovale cerclé de bois clair, sur l'écorce, face à +Z), nids d'écureuils (boule de feuilles et de
# brindilles) et cachettes (petit monticule de terre remuée, deux noisettes qui dépassent) : trois modèles faits ici, en
# série, replacés 4 fois par seconde (ils ne bougent pas). Une loge ou un nid grandit avec le travail (progress).
const WORKS_ROOM := 48
static var _work_meshes: Dictionary = {}
var _works: Dictionary = {}
var works_drawn: Dictionary = {"loge": [], "nid": [], "cachette": []}

static func _compose(parts: Array, look: Material) -> ArrayMesh:
	var made := ArrayMesh.new()
	for part: Array in parts:
		var arrays: Array = _painted((part[0] as PrimitiveMesh).get_mesh_arrays(), part[1])
		var form: Transform3D = part[2]
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for index in range(points.size()):
			points[index] = form * points[index]
			normals[index] = (form.basis.inverse().transposed() * normals[index]).normalized()
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TANGENT] = null
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		made.surface_set_material(made.get_surface_count() - 1, look)
	return made

static func _ball(segments: int, rings: int) -> SphereMesh:
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = segments
	ball.rings = rings
	return ball

static func work_mesh(kind: String, look: Material) -> ArrayMesh:
	if _work_meshes.has(kind):
		return _work_meshes[kind]
	var parts: Array = []
	match kind:
		"loge":
			parts = [[_ball(12, 4), Color(0.56, 0.44, 0.31), Transform3D(Basis.from_scale(Vector3(0.15, 0.19, 0.03)), Vector3.ZERO)],
				[_ball(12, 4), Color(0.035, 0.025, 0.02), Transform3D(Basis.from_scale(Vector3(0.105, 0.145, 0.034)), Vector3(0.0, 0.0, 0.006))]]
		"nid":
			parts = [[_ball(10, 6), Color(0.40, 0.31, 0.19), Transform3D(Basis.from_scale(Vector3(0.38, 0.28, 0.34)), Vector3.ZERO)],
				[_ball(8, 5), Color(0.33, 0.38, 0.18), Transform3D(Basis.from_scale(Vector3(0.28, 0.2, 0.26)), Vector3(0.06, 0.08, 0.03))],
				[_ball(8, 5), Color(0.47, 0.36, 0.2), Transform3D(Basis.from_scale(Vector3(0.22, 0.16, 0.22)), Vector3(-0.08, 0.06, -0.06))]]
			for index in range(4):
				var twig := CylinderMesh.new()
				twig.top_radius = 0.008
				twig.bottom_radius = 0.008
				twig.height = 0.42
				twig.radial_segments = 4
				twig.rings = 1
				var turn := Basis(Vector3.UP, index * 1.3) * Basis(Vector3.RIGHT, 1.2 + index * 0.15)
				parts.append([twig, Color(0.30, 0.22, 0.14), Transform3D(turn, Vector3(0.0, 0.02 * index, 0.0))])
		"noisette":
			parts = [[_ball(8, 5), Color(0.36, 0.18, 0.06), Transform3D(Basis.from_scale(Vector3(0.032, 0.030, 0.034)), Vector3.ZERO)],
				[_ball(8, 4), Color(0.55, 0.40, 0.22), Transform3D(Basis.from_scale(Vector3(0.025, 0.024, 0.014)), Vector3(0.0, 0.0, -0.011))]]
		"cachette":
			var mound := SphereMesh.new()
			mound.radius = 0.5
			mound.height = 0.5
			mound.is_hemisphere = true
			mound.radial_segments = 10
			mound.rings = 3
			parts = [[mound, Color(0.27, 0.18, 0.11), Transform3D(Basis.from_scale(Vector3(0.3, 0.12, 0.24)), Vector3.ZERO)],
				[_ball(6, 4), Color(0.55, 0.36, 0.17), Transform3D(Basis.from_scale(Vector3(0.032, 0.028, 0.032)), Vector3(0.04, 0.045, 0.02))],
				[_ball(6, 4), Color(0.50, 0.33, 0.15), Transform3D(Basis.from_scale(Vector3(0.03, 0.026, 0.03)), Vector3(-0.05, 0.035, -0.03))]]
	var made := _compose(parts, look)
	_work_meshes[kind] = made
	return made

# Ce que les familles proches ont fait (choisi 4 fois par seconde, avec les animaux).
func _choose_works(eye: Vector3, limit: float) -> void:
	for kind: String in works_drawn:
		works_drawn[kind].clear()
	for family in animals.near:
		# 0.0.9.45 (#395) : un animal posé avec un œuf a aussi son nid ; partagé : dessiné une seule fois.
		if eye.distance_squared_to(Vector3(family.home.x, eye.y, family.home.y)) > limit or animals.home_owner(family) != family:
			continue
		var info: Dictionary = family.info
		if bool(info.get("loge", false)):
			var loge: Dictionary = animals.pic_loge(family)
			if animals.home_ready(loge):
				# 0.0.9.45 : plus grand dès le début (0,3 et 0,35 avant) : il y dort déjà.
				var grown := lerpf(0.6, 1.0, float(loge.progress))
				works_drawn.loge.append(Transform3D(Basis(Vector3.UP, animals._facing(float(loge.angle)) + PI).scaled(Vector3(grown, grown, 1.0)), loge.at))
		if bool(info.get("nest", false)):
			var den: Dictionary = animals.squirrel_home(family)
			if animals.home_ready(den) and den.kind == "nid":
				var grown := lerpf(0.65, 1.0, float(den.progress))
				works_drawn.nid.append(Transform3D(Basis(Vector3.UP, float(den.angle)).scaled(Vector3(grown, grown, grown)), den.at))
		if bool(info.get("caches", false)):
			for cache: Dictionary in animals.squirrel_caches(family):
				if not cache.trunk:
					works_drawn.cachette.append(Transform3D(Basis(Vector3.UP, float(cache.index) * 2.1), (cache.at as Vector3) - Vector3.UP * 0.02))

func _work_node(kind: String) -> MultiMeshInstance3D:
	if not _works.has(kind):
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = work_mesh(kind, material())
		multi.instance_count = WORKS_ROOM
		multi.visible_instance_count = 0
		var node := MultiMeshInstance3D.new()
		node.name = {"loge": "Loges", "nid": "Nids", "cachette": "Cachettes"}[kind]
		node.multimesh = multi
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if kind != "nid" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(node)
		_works[kind] = node
	return _works[kind]

func _place_works() -> void:
	var eye: Vector3 = animals.observer
	var box := AABB(eye - Vector3(draw_distance + 8.0, 80.0, draw_distance + 8.0), Vector3(draw_distance + 8.0, 80.0, draw_distance + 8.0) * 2.0)
	for kind: String in works_drawn:
		var list: Array = works_drawn[kind]
		if list.is_empty() and not _works.has(kind):
			continue
		var node := _work_node(kind)
		var used := 0
		for placed: Transform3D in list:
			if used >= WORKS_ROOM:
				break
			node.multimesh.set_instance_transform(used, placed)
			used += 1
		node.multimesh.visible_instance_count = used
		node.custom_aabb = box
