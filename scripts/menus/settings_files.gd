extends RefCounted
# 0.1.3.3 (demande de l'utilisateur) : où est chaque fichier de réglages. Le jeu principal garde les noms d'avant, directement dans
# parametres/ : toutes les versions du jeu les y lisent. Dans une instance (scripts/launcher/instances.gd) faite pour la 0.1.3.3 ou plus :
# un dossier par thème et des noms plus clairs ; une instance d'une version plus ancienne garde les noms d'avant, les seuls qu'elle connaît.
# Un nouveau fichier de réglages s'ajoute à PLACES, sinon il ne suit pas dans une instance (tests/reglages_ranges_test.gd le vérifie).
const Launcher = preload("res://scripts/menus/launcher.gd")
const BrushFiles = preload("res://scripts/player/brush_files.gd")
const Files = preload("res://scripts/launcher/safe_files.gd")
const People = preload("res://scripts/menus/people.gd")
const SINCE := "0.1.3.3"
const BRUSHES := "pinceaux.json"
const PLACES := {
	"parametres-generaux.json": "generaux/parametres-generaux.json",
	"video.json": "video/affichage-et-qualite.json",
	"controles.json": "controles/touches-et-souris.json",
	"personnage.json": "personnage/apparence-du-personnage.json",
	"attributs.json": "personnage/attributs-du-joueur.json",
	"menus.json": "menus/menus.json",
	"tri-des-mondes.json": "menus/tri-des-mondes.json",
	BRUSHES: "pinceaux/" + BrushFiles.TIDY,
}
# 0.1.4 (#488) : les qualités vidéo du joueur (video_qualities.gd) : ses dossiers, un fichier par qualité ; à la même place partout, une instance ou non. Une version
# d'avant ne les regarde pas.
const QUALITIES := "video/qualites"
# Ce qui dit qu'un dossier de données est une instance (Instances.NOTE).
const NOTE := "instance.json"

static func knows(version: String) -> bool:
	return not Launcher.older(version, SINCE)

# Le fichier « name » (son nom d'avant) dans ce dossier parametres, pour le jeu ouvert : dans une instance, il est toujours rangé par thème
# (une instance ne s'ouvre qu'avec un jeu de sa version). Le dossier d'une personne de plus (0.1.4.1, #460 ; people.gd) l'est toujours, même sur le Web.
static func path_in(folder: String, name: String) -> String:
	return folder.path_join(PLACES[name] if People.is_one(folder) or FileAccess.file_exists(folder.get_base_dir().path_join(NOTE)) else name)

# Dans une instance dont le rangement n'a pas pu se faire (un autre programme tenait un fichier, 0.1.3.10, #484), ce fichier est encore à côté, sous son nom d'avant :
# rangé maintenant. Faux : toujours pas ; il n'est ni absent ni vide, rien ne doit s'écrire à sa place.
static func settled(path: String) -> bool:
	for name: String in PLACES:
		if path.ends_with("/" + PLACES[name]):
			var folder := path.trim_suffix("/" + PLACES[name])
			if FileAccess.file_exists(folder.path_join(name)) and Files.found(path).is_empty():
				return _clear(_copy_one(name, folder, folder, true))
	return true

# Copie les réglages d'un dossier parametres à un autre, rangés par thème ou non. Rend les fichiers lus, ou null si l'un n'a pas pu être écrit.
static func copy(from: String, to: String, tidy: bool) -> Variant:
	var done := []
	for name: String in PLACES:
		var read: Variant = _copy_one(name, from, to, tidy)
		if read == null:
			return null
		done.append_array(read)
	return done if _copy_qualities(from.path_join(QUALITIES), to.path_join(QUALITIES)) else null

# Faux : un autre programme en tient une. Déjà là sous ce nom : elle reste comme elle est.
static func _copy_qualities(from: String, to: String) -> bool:
	var dir := DirAccess.open(from) if from != to and DirAccess.dir_exists_absolute(from) else null
	if dir == null or DirAccess.make_dir_recursive_absolute(to) != OK:
		return true
	for file in dir.get_files():
		var target := to.path_join(file)
		# Plus de 252 lettres : Windows ne la lirait pas là-bas ; elle reste ici, et les autres suivent.
		if FileAccess.file_exists(target) or file.trim_suffix(".tmp").get_extension().to_lower() != "json" or (target + Files.COPIED).to_utf16_buffer().size() / 2 > 252:
			continue
		if DirAccess.copy_absolute(from.path_join(file), target) != OK:
			if FileAccess.file_exists(target):
				DirAccess.remove_absolute(target)
			return false
	for folder in dir.get_directories():
		if not dir.is_link(folder) and not _copy_qualities(from.path_join(folder), to.path_join(folder)):
			return false
	return true

static func _copy_one(name: String, from: String, to: String, tidy: bool) -> Variant:
	var source := from.path_join(PLACES[name])
	if not FileAccess.file_exists(source):
		source = from.path_join(name)
	var target := to.path_join(PLACES[name] if tidy else name)
	if source == target or not FileAccess.file_exists(source):
		return []
	if name != BRUSHES:
		DirAccess.make_dir_recursive_absolute(target.get_base_dir())
		var there := FileAccess.file_exists(target)
		if DirAccess.copy_absolute(source, target) == OK:
			return [source]
		# Une copie coupée passerait pour le vrai fichier, qui est encore à sa place.
		if not there and FileAccess.file_exists(target) and FileAccess.file_exists(source):
			DirAccess.remove_absolute(target)
		return null
	var known := {}
	var data := BrushFiles.read(source, known)
	# Tenu par un autre programme : pas perdu, mais pas copié non plus. Le rangement attend (0.1.3.10, #484).
	if BrushFiles.held:
		return null
	# Illisible : il reste où il est.
	if data.is_empty():
		return []
	if not BrushFiles.write(target, data, {}, source):
		return null
	return known.keys().map(func(each: String) -> String: return source.get_base_dir().path_join(BrushFiles.SAVED).path_join(each)) + [source]

# Les fichiers copiés s'en vont ; null : l'un n'a pas pu l'être, tout reste.
static func _clear(done: Variant) -> bool:
	if done == null:
		return false
	for path: String in done:
		DirAccess.remove_absolute(path)
	return true

# Range ce dossier, par thème ou comme avant : tout est copié, et seulement après, les anciens fichiers s'en vont, avec leurs dossiers vides.
static func arrange(folder: String, tidy: bool) -> bool:
	if not _clear(copy(folder, folder, tidy)):
		return false
	if not tidy:
		# Seulement les dossiers vides : celui où le joueur a mis autre chose reste.
		var saved := folder.path_join(PLACES[BRUSHES]).get_base_dir().path_join(BrushFiles.SAVED)
		if DirAccess.dir_exists_absolute(saved):
			for each in DirAccess.get_directories_at(saved):
				DirAccess.remove_absolute(saved.path_join(each))
			DirAccess.remove_absolute(saved)
		for name: String in PLACES:
			DirAccess.remove_absolute(folder.path_join(PLACES[name]).get_base_dir())
	return true
