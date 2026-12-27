extends RefCounted
# 0.0.8.14 (#247, demande de l'utilisateur) : images des menus, faites dans Blender à partir des modèles du jeu
# (sources_blender/menus/generer_images_menus.py ; modèles et couleurs sortis du jeu par tools/modeles_menus.gd) :
# panneau du pinceau (Alt + B), actions de la fabrication (O + F), main et poche de l'inventaire (O + I). Toutes dans le même
# style (angle, lumière, contour) ; 192 × 192, avec mipmaps (nettes en petit comme en grand). Celles où l'on voit la main
# existent dans les trois couleurs de peau du jeu : on prend celle du personnage joué (player.gd la donne).
const FOLDER := "res://assets/ui/menus/"
const WITH_HAND := ["main", "creuser", "casser_objets", "recuperer_materiaux", "arracher", "tailler", "frapper"]
const SKINS := ["light", "brown", "dark"]

# Peau du personnage joué : les images avec la main la prennent.
static var skin := "light"
static var _cache := {}
# 0.1.2.6 (#370) : images lues d'avance sur d'autres fils (read_ahead) : le panneau du pinceau en a une cinquantaine.
static var _task := -1
static var _read := []
# 0.1.3.9 (#486) : des fils à elles, plus des tâches du moteur (la raison : game_sounds.gd, _prepare_thread) ; le Web garde les tâches.
const THREADS := 4
static var _threads: Array[Thread] = []
static var _stop := false

static func read_ahead(names: Array) -> void:
	var paths := names.map(func(name: String) -> String: return path_of(name)).filter(func(path: String) -> bool: return not _cache.has(path))
	if paths.is_empty() or reading():
		return
	# Un tableau à lui : une copie (duplicate) partagerait sa mémoire jusqu'à la première écriture, faite ici par plusieurs fils à la fois.
	_read = []
	_read.resize(paths.size())
	var read_one := func(index: int) -> void: _read[index] = load(paths[index]) if ResourceLoader.exists(paths[index]) else null
	if OS.has_feature("web") or not OS.has_feature("threads"):
		_task = WorkerThreadPool.add_group_task(read_one, paths.size())
		return
	_stop = false
	for first in range(THREADS):
		var thread := Thread.new()
		thread.start(func() -> void:
			for index in range(first, paths.size(), THREADS):
				if _stop:
					return
				read_one.call(index))
		_threads.append(thread)

# Le panneau s'en va avec la partie : chaque fil finit son image, puis s'arrête. Celles qui manquent se liront à la demande.
static func stop_reading() -> void:
	_stop = true
	for thread in _threads:
		thread.wait_to_finish()
	_threads.clear()

# Encore en train de lire ? Ensuite, texture() les a toutes sans attendre.
static func reading() -> bool:
	if _task >= 0 and WorkerThreadPool.is_group_task_completed(_task):
		WorkerThreadPool.wait_for_group_task_completion(_task)
		_task = -1
	if not _threads.is_empty() and not _threads.any(func(thread: Thread) -> bool: return thread.is_alive()):
		stop_reading()
	return _task >= 0 or not _threads.is_empty()

static func path_of(name: String, skin_id: String = "") -> String:
	if not name in WITH_HAND:
		return FOLDER + name + ".png"
	var tone := skin_id if skin_id in SKINS else (skin if skin in SKINS else "light")
	return FOLDER + "%s_%s.png" % [name, tone]

static func texture(name: String, skin_id: String = "") -> Texture2D:
	var path := path_of(name, skin_id)
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]
