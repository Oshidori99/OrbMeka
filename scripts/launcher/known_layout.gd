extends RefCounted
# OrbMeka Bureau garde son numéro quand une nouvelle version du jeu sort (#495, choix de l'utilisateur, 28.12) : il s'occupe donc aussi d'instances jouées dans une
# version du jeu qu'il ne connaît pas. Ce qui décide n'est pas cette version, mais l'organisation de ses fichiers (« rangement » dans instance.json, Instances.LAYOUT) :
# - connue : il travaille. Ce qu'une version plus récente a ajouté reste tel quel (repair.gd : ahead) ;
# - inconnue, ou plus dite nulle part : rien n'est touché, et une mise à jour d'OrbMeka Bureau existe (le numéro ne monte jamais sans elle).
# La même question pour « Réparer », « Stockage » et la Poubelle. Seulement lu, et rien du jeu ici.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Instances = preload("res://scripts/launcher/instances.gd")

# Toujours à la fin d'une phrase : repair_page.gd la reconnaît, et pose un bouton qui y mène.
const UPDATE_DESK := "Mets OrbMeka Bureau à jour : dans ses paramètres, « Versions d'OrbMeka Bureau »."
const NEWER := "« %s » est rangée par un OrbMeka Bureau plus récent. " + UPDATE_DESK
const NOT_SAID := "« %s » vient d'une version du jeu plus récente (%s), et rien n'y dit plus comment ses fichiers sont rangés. " + UPDATE_DESK

# Une version du jeu plus récente que celle avec laquelle ce bureau a été fait ; "" : on ne sait pas.
static func later(version: String) -> bool:
	return Launcher.valid_version(version) and Launcher.older(Launcher.current_version(), version)

# note : sa fiche, telle qu'elle se lit ; version : celle du jeu où elle est, même devinée. Sans numéro, une instance d'une version connue est rangée comme toujours ;
# d'une version plus récente, on ne sait pas.
static func known(note: Dictionary, version: String) -> bool:
	return Instances._layout_in(note) <= Instances.LAYOUT and (not later(version) or note.get("rangement") is float or note.get("rangement") is int)

# Pourquoi ce bureau ne touche pas à cette instance ; "" : il peut. Le dossier OrbMeka ("") ne change jamais d'organisation.
static func why_not(path: String) -> String:
	if path.is_empty():
		return ""
	var note := Instances._read_note(path)
	var version := Instances.version_in(path, note)
	# Son nom relit sa fiche : seulement s'il faut le dire.
	return "" if known(note, version) else why_not_note(note, version, Instances.name_of(path))

# Pareil, pour une fiche déjà lue.
static func why_not_note(note: Dictionary, version: String, name: String) -> String:
	if known(note, version):
		return ""
	return NEWER % name if Instances._layout_in(note) > Instances.LAYOUT else NOT_SAID % [name, version]
