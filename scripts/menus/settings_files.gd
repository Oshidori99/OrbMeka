extends RefCounted
# 0.1.3.3 (demande de l'utilisateur) : où est chaque fichier de réglages. Le jeu principal garde les noms d'avant, directement dans
# parametres/ : toutes les versions du jeu les y lisent. Dans une instance (scripts/launcher/instances.gd) faite pour la 0.1.3.3 ou plus :
# un dossier par thème et des noms plus clairs ; une instance d'une version plus ancienne garde les noms d'avant, les seuls qu'elle connaît.
# Un nouveau fichier de réglages s'ajoute à PLACES, sinon il ne suit pas dans une instance (tests/reglages_ranges_test.gd le vérifie).
const Launcher = preload("res://scripts/menus/launcher.gd")
const BrushFiles = preload("res://scripts/player/brush_files.gd")
const SINCE := "0.1.3.3"
const BRUSHES := "pinceaux.json"
const PLACES := {
	"parametres-generaux.json": "generaux/parametres-generaux.json",
	"video.json": "video/affichage-et-qualite.json",
	"controles.json": "controles/touches-et-souris.json",
	"personnage.json": "personnage/apparence-du-personnage.json",
	"attributs.json": "personnage/attributs-du-joueur.json",
	"menus.json": "menus/menus.json",
	BRUSHES: "pinceaux/" + BrushFiles.TIDY,
}
# Ce qui dit qu'un dossier de données est une instance (Instances.NOTE).
const NOTE := "instance.json"

static func knows(version: String) -> bool:
	return not Launcher.older(version, SINCE)

# Le fichier « name » (son nom d'avant) dans ce dossier parametres, pour le jeu ouvert : dans une instance, il est toujours rangé par thème
# (une instance ne s'ouvre qu'avec un jeu de sa version).
static func path_in(folder: String, name: String) -> String:
	return folder.path_join(PLACES[name] if FileAccess.file_exists(folder.get_base_dir().path_join(NOTE)) else name)

# Copie les réglages d'un dossier parametres à un autre, rangés par thème ou non. Rend les fichiers lus, ou null si l'un n'a pas pu être écrit.
static func copy(from: String, to: String, tidy: bool) -> Variant:
	var done := []
	for name: String in PLACES:
		var source := from.path_join(PLACES[name])
		if not FileAccess.file_exists(source):
			source = from.path_join(name)
		var target := to.path_join(PLACES[name] if tidy else name)
		if source == target or not FileAccess.file_exists(source):
			continue
		if name == BRUSHES:
			var known := {}
			var data := BrushFiles.read(source, known)
			# Illisible : il reste où il est.
			if data.is_empty():
				continue
			if not BrushFiles.write(target, data, {}):
				return null
			done.append_array(known.keys().map(func(each: String) -> String: return source.get_base_dir().path_join(BrushFiles.SAVED).path_join(each)))
		else:
			DirAccess.make_dir_recursive_absolute(target.get_base_dir())
			if DirAccess.copy_absolute(source, target) != OK:
				return null
		done.append(source)
	return done

# Range ce dossier, par thème ou comme avant : tout est copié, et seulement après, les anciens fichiers s'en vont, avec leurs dossiers vides.
static func arrange(folder: String, tidy: bool) -> bool:
	var done: Variant = copy(folder, folder, tidy)
	if done == null:
		return false
	for path: String in done:
		DirAccess.remove_absolute(path)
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
