extends RefCounted
# 0.0.8.115 (#315, demande de l'utilisateur : « fichiers bien rangés ») : un seul dossier pour tous les fichiers d'essai
# des outils de tools/ : res://.godot/essais/ (cache de Godot, ignoré par Git, jamais dans les sauvegardes du joueur).
# Avant : réglages, index et mondes d'essai à la racine de user://, jamais effacés (114 restes le 10.12).
# - dossier(nom) : res://.godot/essais/<nom>/, vidé d'abord (restes d'un outil arrêté sur une erreur), puis créé ;
# - effacer(nom) : l'efface à la fin de l'outil (tools/mesurer.ps1 efface aussi celui de mesure_tout une fois Godot fermé) ;
# - garder(nom) : res://.godot/essais/<nom>/ sans le vider (empreintes « avant » et « après » à comparer) ;
# - captures() : dossier des images d'un outil de capture lancé sans dossier (gardées : on veut les regarder).
const ROOT := "res://.godot/essais"

static func dossier(nom: String) -> String:
	effacer(nom)
	var path := ROOT.path_join(nom)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	return path

static func effacer(nom: String) -> void:
	if nom.is_empty() or nom.contains("..") or nom.contains("/") or nom.contains("\\"):
		return
	_remove_folder(ROOT.path_join(nom))

static func garder(nom: String) -> String:
	var path := ROOT.path_join(nom)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	return path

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
