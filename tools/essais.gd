extends RefCounted
# 0.0.8.115 (#315, demande de l'utilisateur : « fichiers bien rangés ») : un seul dossier pour tous les fichiers d'essai
# des outils de tools/ : res://.godot/essais/ (cache de Godot, ignoré par Git, jamais dans les sauvegardes du joueur).
# Avant : réglages, index et mondes d'essai à la racine de user://, jamais effacés (114 restes le 10.12).
# - dossier(nom) : res://.godot/essais/<nom>/, vidé d'abord (restes d'un outil arrêté sur une erreur), puis créé ;
# - effacer(nom) : l'efface à la fin de l'outil (tools/mesurer.ps1 efface aussi celui de mesure_tout une fois Godot fermé) ;
# - garder(nom) : res://.godot/essais/<nom>/ sans le vider (empreintes « avant » et « après » à comparer) ;
# - du_test(nom) : res://.godot/essais/tests/<nom>/, vidé à chaque lancement : tout ce qu'un test écrit (0.1.3.11, #506) ;
# - captures() : dossier des images d'un outil de capture lancé sans dossier (gardées : on veut les regarder).
const ROOT := "res://.godot/essais"

static func dossier(nom: String) -> String:
	effacer(nom)
	var path := ROOT.path_join(nom)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	return path

static func effacer(nom: String) -> void:
	if not _allowed(nom):
		return
	_remove_folder(ROOT.path_join(nom))

static func garder(nom: String) -> String:
	var path := ROOT.path_join(nom)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	return path

# nom : celui du test, sans « _test ». Vidé d'abord, jamais à la fin : ce qu'un test raté a laissé se regarde, et le lancement suivant l'enlève.
static func du_test(nom: String) -> String:
	# vieux-restes : les restes d'anciens tests, gardés.
	if not _allowed(nom) or nom.to_lower() == "vieux-restes":
		return ""
	var path := ROOT.path_join("tests").path_join(nom)
	_remove_folder(path)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	return path

# Un nom de dossier simple. « . » et « . » suivi d'espaces veulent dire le dossier d'au-dessus : tout y serait effacé.
static func _allowed(nom: String) -> bool:
	return not nom.strip_edges().is_empty() and not nom.strip_edges().begins_with(".") and not nom.contains("..") and not nom.contains("/") and not nom.contains("\\") and not nom.contains(":")

static func captures() -> String:
	return ProjectSettings.globalize_path(garder("captures"))

# 0.1.3.6 : vrai si cette adresse est bien à l'intérieur de ce dossier d'essai (lui-même sous res://.godot/essais/). À demander avant tout ce qui écrit, vide,
# efface, copie ou renomme : une adresse vide veut dire le dossier courant, donc la racine du projet (le 26.12, un essai y a effacé onze fichiers).
static func dedans(path: String, base: String) -> bool:
	var root := _whole(base)
	return not path.is_empty() and not base.is_empty() and root.begins_with(_whole(ROOT) + "/") and _whole(path).begins_with(root + "/")

static func _whole(path: String) -> String:
	return ProjectSettings.globalize_path(path).replace("\\", "/").simplify_path().trim_suffix("/")

# Efface un dossier et son contenu, seulement sous res://.godot/essais/ (jamais ailleurs).
static func _remove_folder(path: String) -> void:
	if not path.begins_with(ROOT + "/"):
		return
	var dir := DirAccess.open(path)
	if dir == null:
		return
	# Sous Linux, un nom en « . » est caché : il resterait, et le dossier avec lui.
	dir.include_hidden = true
	for name in dir.get_files():
		dir.remove(name)
	for name in dir.get_directories():
		# Un dossier vide ou un lien (0.1.3.3) part tout de suite : jamais ce qu'il y a derrière un lien.
		if dir.remove(name) != OK and not dir.is_link(name):
			_remove_folder(path.path_join(name))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
