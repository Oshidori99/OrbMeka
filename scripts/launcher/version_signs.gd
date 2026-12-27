extends RefCounted
# Le panneau d'attention à droite d'une version du jeu, dans le launcher (0.1.3.6, demande de l'utilisateur) : les versions qui rangent les fichiers du
# joueur autrement. Jaune : de nouveaux dossiers, à côté des siens. Orange : ses fichiers sont rangés autrement. Rouge : le plus risqué ; aussi une
# version trop ancienne pour les mondes d'ici (launcher_page.gd : sign_of).
# Comment choisir : orange dès que des fichiers ou des dossiers du joueur bougent ou changent de nom (la 0.1.3.6) ; rouge seulement si un monde peut perdre
# quelque chose, ou si revenir en arrière est impossible.
# À partir de la 0.1.3.6, c'est un point de l'historique qui le dit : « <quoi> (panneau orange) : <explication> ». Le launcher lit celui de GitHub : il prévient donc
# aussi pour une version du jeu plus récente que lui.
const PATTERN := "\\(panneau (jaune|orange|rouge)\\) : (.+)"
const LEVELS := ["jaune", "orange", "rouge"]
const IMAGES := "launcher_panneau_"
# Dans la série 0.1.3, jusqu'au lot 9, elles en ont toutes un (choix de l'utilisateur, 26.12), même si leur historique ne dit rien. À partir de la 0.1.3.10, seulement
# si l'historique le dit (son choix, 27.12, #487) : rien n'y change de place, et un panneau partout ne se regarde plus.
const SERIES := "0.1.3."
const LAST_LOT := 9
const IN_WORKS := "Dans cette série, la façon de ranger tes fichiers change encore."
const BEFORE := {
	"0.1.3.1": ["jaune", "Le launcher a un nouveau fichier, pour tes versions jouées et enregistrées."],
	"0.1.3.2": ["jaune", "Chaque monde a un nouveau dossier « copies », pour ses copies de sécurité."],
	"0.1.3.3": ["jaune", "Les instances arrivent, dans un nouveau dossier à côté du tien : « OrbMeka-versions »."],
	"0.1.3.4": ["orange", "Dans une instance, tes mondes sont rangés dans de vrais dossiers."],
	"0.1.3.5": ["orange", "Le dossier de chaque instance change de nom et reçoit ses propres versions du jeu."],
}

# Une version du jeu peut demander un launcher assez récent (0.1.3.7, #462) : un point de son historique le dit, « <quoi> (launcher 0.1.4.2 ou plus) : <explication> ».
# Le launcher est celui de la version du jeu ouverte. Ceux d'avant la 0.1.3.7 ne lisent pas cette règle : ils ne refuseront jamais.
const NEEDS := "\\(launcher (\\d+(?:\\.\\d+){1,5}) ou plus\\)"

# La plus petite qui sait la lancer ; "" : elle ne demande rien, ou on ne sait pas (sans Internet) : rien n'est bloqué.
static func needs(points: Array, older: Callable) -> String:
	var pattern := RegEx.create_from_string(NEEDS)
	var result := ""
	for point: Variant in points:
		var found := pattern.search(str(point))
		if found != null and (result.is_empty() or older.call(result, found.get_string(1))):
			result = found.get_string(1)
	return result

# {"level", "words"} ; vide : rien de spécial. points : ceux de cette version dans l'historique.
static func of(version: String, points: Array) -> Dictionary:
	if BEFORE.has(version):
		return {"level": BEFORE[version][0], "words": BEFORE[version][1]}
	var pattern := RegEx.create_from_string(PATTERN)
	var result := {}
	for point: Variant in points:
		var found := pattern.search(str(point))
		if found != null and (result.is_empty() or LEVELS.find(found.get_string(1)) > LEVELS.find(result.level)):
			var words := found.get_string(2).strip_edges()
			result = {"level": found.get_string(1), "words": words.left(1).to_upper() + words.substr(1)}
	if result.is_empty() and version.begins_with(SERIES) and version.get_slice(".", 3).to_int() <= LAST_LOT:
		return {"level": "jaune", "words": IN_WORKS}
	return result
