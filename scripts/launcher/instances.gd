extends RefCounted
# Instances (0.1.3.3, #442, demande de l'utilisateur) : chacune a sa version du jeu et ses propres données (mondes, réglages). Une
# ancienne version ne voit que les mondes de son instance. Windows seulement.
# - « Anciennes versions du jeu » (avant la 0.1.3.6 : « Jeu principal ») : le dossier de données habituel (…/app_userdata/OrbMeka), jamais déplacé ; son
#   chemin ici est "". À partir de la 0.1.3.6 (#448), aucune version du jeu n'ouvre plus ses mondes, seulement les plus anciennes ;
# - « Mon jeu » (0.1.3.6, #448) : l'instance par défaut, où jouent toutes les nouvelles versions du jeu ;
# - les autres, avec elle, dans « OrbMeka-bureau/instances » (FOLDER) : de vrais dossiers et sous-dossiers, autant qu'on veut. Un dossier qui contient
#   instance.json est une instance ; sans lui, c'est un simple dossier. Son nom est celui du dossier (name_of) : on peut le
#   renommer, le déplacer ou le copier dans l'explorateur. Mondes et réglages sont directement dedans ; le jeu, lui, y entre par un lien
#   (address : le moteur cherche toujours ses données dans Godot/app_userdata/OrbMeka) ;
# - à partir de la 0.1.3.5 (#445), chacune a son launcher : ses versions du jeu (versions_of), sa bibliothèque et sa note du retour (launcher.gd : home,
#   notes). Une version déjà sur ce PC y est reprise sans rien télécharger (sources).
# Une instance dans la version ouverte : le programme passe dans ses données (APPDATA), sans se relancer. Une autre version : ce
# programme-ci n'ouvre jamais ses mondes (il les rangerait à sa façon) ; il lance l'autre avec ses données.
# - à partir de la 0.1.3.4 (#441), ses mondes sont dans de vrais dossiers (world_folders.gd) ; une version plus ancienne les cherche dans trois
#   listes : ils changent de place avec elle, avant de la lancer (arrange_worlds).
# - à partir de la 0.1.3.9 (#237), OrbMeka Bureau (desk.gd) s'en sert aussi, sans jamais entrer dans une instance (here reste vide) ni compter pour une version du jeu :
#   partout où ce programme se prendrait pour le jeu, il y a « Desk.on() ». Ce qui n'est qu'à lui : « OrbMeka Bureau », plus bas.
# Rien du jeu ici : l'écran de départ le lit avant tout le reste.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const SettingsFiles = preload("res://scripts/menus/settings_files.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const CrashSign = preload("res://scripts/diagnostic/crash_sign.gd")
const Players = preload("res://scripts/launcher/players.gd")
# Ce qui range les mondes : du jeu, donc lu seulement au moment utile.
const ARRANGER := "res://scripts/world/world_layout.gd"
const NOTE := "instance.json"
# Numéro du rangement d'une instance, gardé dans instance.json (« rangement », demande de l'utilisateur) : ce qui est où, dans son
# dossier. Le rangement change dans une version future : un numéro de plus ici, une sauvegarde avant, puis l'instance est mise à jour sur place (choix de
# l'utilisateur, 26.12 : plus de nouveau dossier à chaque fois). Une instance d'un numéro plus grand est montrée, mais une version plus ancienne n'y touche
# pas (too_new) : vrai dès la 0.1.3.3.
# 1 : instance.json (version, creation, rangement), et à côté les données du jeu (worlds.json, mondes, parametres…). La 0.1.3.5 y ajoute
# versions-du-jeu/ (launcher/versions/ à partir de la 0.1.3.6) et deux mots dans instance.json : les launchers d'avant les laissent tranquilles
# (tools/essais_versions, partie 3).
const LAYOUT := 1
# Le numéro du bureau (choix de l'utilisateur, 26.12) : à part de la version du jeu, un de plus quand une de ses applications s'ajoute ou change vraiment.
# Jusqu'à la 0.1.3.5, c'était celui du launcher (1 : la 0.1.3.3 ; 2 : la 0.1.3.5). 3 : la 0.1.3.6, « Mon jeu », la Poubelle et « Réparer ».
# Seulement dans les fichiers, jamais à l'écran (choix de l'utilisateur, 26.12, #457) : en 0.1.3.7, chaque application aura sa version affichée, à partir de 0.1. Il ne redescend jamais.
const DESK := 3
# Dans instance.json : le numéro du bureau qui l'a ouverte en dernier. La clé reste « launcher » : la 0.1.3.5 et les plus anciennes la lisent.
const LAUNCHER_KEY := "launcher"
# Dans une instance : une version du jeu par dossier.
# Chez son launcher (0.1.3.6, demande de l'utilisateur) ; OLD_VERSIONS : là où la 0.1.3.5 les met, et les cherche (_settle_versions).
const OLD_VERSIONS := "versions-du-jeu"
const VERSIONS := "launcher/versions"
# Pendant les essais de la 0.1.3.6.
const TRIED_VERSIONS := "launcher/" + OLD_VERSIONS
const ALL_VERSIONS := [VERSIONS, TRIED_VERSIONS, OLD_VERSIONS]
# Dans instance.json, la case « Autoriser les anciennes versions du jeu » (0.1.3.5, choix de l'utilisateur) : plus anciennes que Launcher.KNOWS_ITS_PLACE.
const OLD_KEY := "anciennes_versions"
const COPYING_KEY := "copie_en_cours"
# Tout ce qui est au bureau (0.1.3.6, #463, demande de l'utilisateur), dans un seul dossier à côté d'OrbMeka : ses paramètres, un dossier par application
# (ses paramètres, et ce qu'elle garde : trash_bin.gd) ; et ce qui est au joueur, à part pour qu'il le trouve : ses instances (FOLDER) et les sauvegardes
# (backup.gd ; repair.gd : ASIDE). Les paramètres du jeu restent dans ses données (parametres).
const BUREAU := "OrbMeka-bureau"
const FOLDER := BUREAU + "/instances"
const OWN_FOLDERS := {"start": "parametres", "instances": "applications/instances", "launcher": "applications/launcher", "crash": "applications/rapport-de-plantage", "trash": "applications/poubelle", "repair": "applications/reparer"}
const SAVES := "sauvegardes"
const ALL_SAVED := BUREAU + "/" + SAVES + "/completes"
# Le numéro de cette organisation, dans BUREAU_NOTE. Plus grand que le nôtre : une version plus récente range autrement, la Poubelle et ses jours ne bougent pas
# (bureau_too_new), sauf si elle a noté qu'on peut s'en servir (READABLE).
const BUREAU_LAYOUT := 1
# À côté d'un numéro d'organisation (instance.json, organisation.json, notes de la Poubelle) : la plus petite qui s'en sert sans rien abîmer. Pour les versions
# futures : le numéro monte à chaque nouvelle organisation, sans fermer la porte à celles d'avant quand elles n'y risquent rien. Lu dès la 0.1.3.6.
const READABLE := "lisible_des"
const BUREAU_NOTE := "organisation.json"
const BUREAU_KEY := "organisation"
# Son histoire (choix de l'utilisateur, 26.12) : une ligne par organisation, avec la date et la version du jeu qui l'a faite ici ; rien à chaque version du jeu.
const BUREAU_STORY := "historique"
# Ce qu'est chaque dossier, pour qui les ouvre dans l'explorateur (demande de l'utilisateur, 26.12). À compléter avec chaque nouveau dossier.
const BUREAU_README := "LISEZ-MOI.txt"
const BUREAU_README_TEXT := """LES DOSSIERS D'ORBMEKA

Pour supprimer, renommer ou déplacer un monde ou une instance, passe plutôt par OrbMeka : rien ne se perd, tout va d'abord dans sa Poubelle.


DANS CE DOSSIER, OrbMeka-bureau

instances               Tes instances, une par dossier, avec tes mondes. À NE PAS SUPPRIMER.
sauvegardes             Vide au départ.
    completes           Les anciennes sauvegardes de « Tout sauvegarder », une par dossier. Depuis la version du jeu 0.1.3.10, il fait un zip là où tu as choisi ;
                        seul « Tout sauvegarder, puis continuer » y fait encore un dossier, tant qu'aucun endroit n'est choisi.
    avant-reparation    Ce que « Réparer » a mis de côté avant de changer quelque chose, et ce que d'anciennes versions du jeu avaient mis de côté.
    avant-mes-reglages  Tes réglages, en zip, juste avant la première fois où quelqu'un d'autre a eu les siens dans une instance.
applications            Un dossier par application du bureau. Ce que tu as supprimé est dans « poubelle » ; ce qu'OrbMeka a changé de place est noté dans « reparer ».
                        Dans « poubelle », « contenu-du-jeu » : ce que tu as supprimé en jouant (pinceaux, sauvegardes de partie, qualités vidéo, réglages d'une personne).
                        Dans « launcher », sauvegardes-zip.json : où tu as choisi de ranger les zips de sauvegarde, et combien en garder.
                        Dans « rapport-de-plantage », les 10 derniers rapports, un fichier texte chacun. Rien n'est envoyé ; tu peux les supprimer.
parametres              Les paramètres du bureau. Dans bureau.json : fermer ou non OrbMeka Bureau quand le jeu s'ouvre, si son raccourci est fait, le volume de ses boutons,
                        son apparence (sombre, claire, ou comme Windows), et quelle version d'OrbMeka Bureau s'ouvre.
                        Dans joueurs.json : les pseudos des joueurs de ce PC, et à qui le tour ; un code n'y est jamais écrit tel quel. Rien n'est envoyé.
                        « code-du-premier-joueur.json » : l'efface quand le premier joueur a oublié son code. Le code est alors enlevé, rien d'autre ne change.
programme               OrbMeka Bureau lui-même, et ses autres versions. Il se retélécharge ; tes mondes n'y sont pas.
moteur                  Les journaux et les effets préparés d'OrbMeka Bureau, refaits tout seuls : rien à garder.
organisation.json       Le numéro de cette organisation des dossiers, et depuis quand.


DANS UNE INSTANCE

mondes                  Tes mondes. À NE PAS SUPPRIMER.
copie-des-mondes        Les copies de sécurité de tes mondes, un dossier par monde. Dans le jeu : Mes mondes, « Copies ».
                        Dans une instance en 0.1.3.4 ou 0.1.3.5, ce dossier s'appelle « mondes-copies ».
sauvegardes-de-partie   Les sauvegardes que le jeu fait pendant que tu joues, un dossier par monde ; refaites à chaque partie.
raccourcis              Les raccourcis vers des mondes d'autres instances, un petit fichier chacun. En supprimer un ne touche jamais au vrai monde.
parametres              Tes réglages dans cette instance. Dans « personnes » : ceux des autres personnes qui y jouent, un dossier numéroté chacune ; son nom est dedans.
launcher                Son launcher : les versions du jeu déjà jouées, et « versions », celles qui y sont installées. Elles se retéléchargent.
                        « partie-(un numéro).txt » : là pendant que tu joues. S'il reste, c'est que le jeu s'est arrêté d'un coup.
instance.json, worlds.json, mondes-versions.json    Des listes dont le jeu a besoin. À NE PAS SUPPRIMER.
cache, logs, shader_cache, vulkan                   Refaits tout seuls par le jeu : rien à garder.

Un dossier dont le nom commence par « .en-cours- » est une copie pas finie : OrbMeka l'enlève tout seul, au plus tard à la prochaine copie au même endroit.


À CÔTÉ : LE DOSSIER OrbMeka

Les mondes et les réglages des anciennes versions du jeu (avant la 0.1.3.6). Il ne change jamais de place. À NE PAS SUPPRIMER.

(texte n° 8)
"""
static var _text_number := RegEx.create_from_string("\\(texte n° (\\d+)\\)")
const BUREAU_TOO_NEW := "Une version plus récente du jeu ou d'OrbMeka Bureau range le bureau autrement : fais-le avec elle."
# Avant (0.1.3.3 à 0.1.3.5) : les instances, amenées dans FOLDER au départ (_bring), et ce que ces versions n'ont pas pu y laisser (ASIDE). Leurs paramètres,
# toujours vides, sont refaits par elles à chaque départ.
const OLD_PLACE := "OrbMeka-versions"
const OLD_FOLDER := OLD_PLACE + "/OrbMeka-instances-1"
const OLD_ASIDE := OLD_PLACE + "/OrbMeka-a-retrouver"
const OLD_SETTINGS := OLD_PLACE + "/OrbMeka-parametres"
# Pendant les essais de la 0.1.3.6.
const OLD_BUREAU := OLD_PLACE + "/OrbMeka-bureau"
const OLD_FOLDERS := ["bureau", "instances", "launcher", "rapport-de-plantage", "poubelle"]
# Dans FOLDER : l'instance choisie, ce qui a été joué dans le dossier OrbMeka, où est « Mon jeu », et la version du jeu la plus récente déjà ouverte (« vue »).
const CHOICE := "derniere-instance-ouverte.json"
# Son nom pendant les essais de la 0.1.3.3 : trop proche d'instance.json.
const OLD_CHOICE := "instances.json"
const MAIN := "Anciennes versions du jeu"
# La première version du jeu qui n'ouvre plus les mondes du dossier OrbMeka, et la plus récente qui les ouvre encore.
const MINE_SINCE := "0.1.3.6"
const LAST_OLD := "0.1.3.5"
const MINE := "Mon jeu"
# Dans son instance.json : la marque qui la suit partout, et la réponse sur les anciens mondes (old_worlds_answer).
const MINE_KEY := "par_defaut"
const OLD_WORLDS_KEY := "anciens_mondes"
const OLD_SEEN_KEY := "anciens_mondes_proposes"
const TRASH := "res://scripts/launcher/trash_bin.gd"
# Les règles de rangement (0.1.3.7, #464) : elles lisent ce fichier-ci, donc chargées seulement au moment utile.
const RULES := "res://scripts/launcher/file_rules.gd"
const BACKUP := "res://scripts/launcher/backup.gd"
# Elle aussi lit ce fichier-ci.
const KNOWN := "res://scripts/launcher/known_layout.gd"
# Où le moteur range ses données, à partir d'APPDATA : toutes les versions du jeu, même les anciennes.
const TAIL := "Godot/app_userdata/OrbMeka"
const MAX_NAME := 32
# Le moteur ne voit plus ce que contient un dossier dont l'adresse dépasse 252 lettres (mesuré, sans le réglage « chemins longs » de
# Windows) ; dans une instance, il en faut jusqu'à 118 (monde au nom le plus long, et sa copie). Son lien, lui, a toujours une adresse
# courte. MOST : au-delà, le launcher lui-même ne lirait plus les listes de ses mondes.
const MOST := 228
# Dans launcher/ : un dossier par instance ouverte, avec dedans TAIL, dont le dernier dossier est un lien vers elle.
const LINKS := "liens"
# Posé dans le dossier OrbMeka (demande de l'utilisateur), pour qui le trouve dans l'explorateur, à côté de FOLDER.
const WARNING := "NE PAS SUPPRIMER.txt"
const WARNING_TEXT := """NE PAS SUPPRIMER CE DOSSIER

C'est le dossier des anciennes versions du jeu (0.1.3.5 et avant) : leurs mondes et leurs réglages sont ici.
Le launcher y garde aussi des versions du jeu, ses liens et les effets préparés : toutes les instances s'en servent.

Son nom et sa place ne peuvent pas changer : les anciennes versions du jeu le cherchent ici.

Les nouvelles versions jouent dans « Mon jeu », à côté, dans le dossier « OrbMeka-bureau ».
"""
# Donnés au programme lancé : où sont les données communes, et l'instance où il est.
const GIVEN_COMMON := "ORBMEKA_COMMUN"
const GIVEN_INSTANCE := "ORBMEKA_INSTANCE"
# 0.1.3.9 : « 1234 0.1.3.9 », le numéro du programme qui lance le jeu, et la version lancée. Une version d'avant ne l'enlève pas, et le donnerait, périmé, à celle
# qu'elle lance elle-même : il ne compte que si la version est la bonne.
const GIVEN_LAUNCHER := "ORBMEKA_LANCEUR"
# Le programme qui a lancé celui-ci ; 0 : on ne sait pas.
static var _launcher_pid := 0

static func _read_launcher() -> void:
	var words := OS.get_environment(GIVEN_LAUNCHER).split(" ")
	OS.unset_environment(GIVEN_LAUNCHER)
	_launcher_pid = words[0].to_int() if words.size() == 2 and words[1] == Launcher.current_version() else 0
const PLAY := "--jouer"

# Le dossier de données habituel (…/app_userdata/OrbMeka) ; vide : pas d'instances (Web, autres systèmes, essais).
static var common := ""
static var root := ""
# L'instance choisie, et celle dont ce programme lit les données (user://) : la même, ou "" si elle a une autre version. Il lit alors les réglages du
# dossier OrbMeka, jamais ses mondes.
static var chosen := ""
static var here := ""
# Ce que l'écran de départ doit ouvrir une fois refait dans une autre instance.
static var after := ""
static var last_error := ""
# Windows refuse de préparer « Mon jeu » (pas de liens, dossier interdit) : le jeu s'ouvre comme avant la 0.1.3.6, dans le dossier OrbMeka.
static var alone := false
# À dire une fois : dans OrbMeka Bureau, sur la page Instances ; dans le jeu, à son accueil (0.1.3.9). Les phrases vont donc aux deux endroits.
static var news := ""

static func on() -> bool:
	return not common.is_empty()

# Au tout début, avant de lire le moindre réglage. Les essais donnent « common » et « root » eux-mêmes, ou changent Launcher.root.
static func begin() -> void:
	if on() or not Launcher.supported() or Launcher.root != "user://launcher":
		return
	if Desk.on():
		_begin_desk()
		return
	_sign_game.call_deferred()
	var data := OS.get_user_data_dir()
	var given := OS.get_environment(GIVEN_COMMON).replace("\\", "/")
	var instance := OS.get_environment(GIVEN_INSTANCE).replace("\\", "/")
	OS.unset_environment(GIVEN_COMMON)
	OS.unset_environment(GIVEN_INSTANCE)
	_read_launcher()
	var launched := not given.is_empty() and DirAccess.dir_exists_absolute(given)
	common = given if launched else data
	_find_root(instance if launched else "")
	Launcher.root = common.path_join("launcher")
	Launcher.sources = sources
	if launched and not instance.is_empty() and data_of(instance, true) == data:
		if not opens_here(instance) or not _take(instance, true):
			# Ouvert par une version du jeu d'avant les instances, qui joue encore là (son bouton « Jouer ») : ses mondes ne sont pas rangés pour ce
			# programme. Il n'y entre pas, et demande. Ou une autre fenêtre y est déjà (0.1.3.6) : il le dit, et n'ouvre pas ses mondes.
			OS.set_environment("APPDATA", home_of("").replace("/", "\\"))
			if _enter(instance) and not opens_here(instance):
				after = OWN
			return
		chosen = instance
		_note_return()
		_tidy_settings()
		_note_seen()
		return
	if launched and (data + "/").begins_with(Launcher.root.path_join(LINKS) + "/"):
		# L'instance annoncée n'est plus au bout de son lien : jamais rien créer dedans.
		OS.set_environment("APPDATA", home_of("").replace("/", "\\"))
	elif data != common:
		# Les données ne sont pas celles annoncées : on part de celles où l'on est, comme un programme ouvert tout seul.
		common = data
		_find_root()
		Launcher.root = common.path_join("launcher")
	# Ouvert tout seul (zip, itch.io, éditeur), ou lancé dans le dossier OrbMeka par une 0.1.3.5 : c'est pareil.
	if _warns():
		# Rien ne bouge avant la réponse (0.1.3.7, #464) : l'écran de départ ne montre que la question, puis revient ici (go_on).
		waiting = true
		return
	_begin_alone()

static func _begin_alone() -> void:
	_bring()
	_leave_warning()
	_make_own_folders()
	if Desk.on():
		_sweep_engine()
	_sweep()
	_clean_drafts()
	# Ceux de « Réparer un autre dossier » (0.1.3.7), laissés par un programme arrêté en route.
	load(BACKUP).clean_drafts(root)
	for path: String in _all():
		_settle_versions(path)
	_rename_choice()
	if _begin_at_home():
		return
	var kept := _read(root.path_join(CHOICE))
	var seen := str(kept.get("vue", ""))
	var last := str(kept.get("choisie", ""))
	var path := root.path_join(last)
	# Une version du jeu jamais ouverte sur ce PC commence toujours dans « Mon jeu » ; le bureau n'en est pas une.
	var first := not Desk.on() and (not Launcher.valid_version(seen) or Launcher.older(seen, Launcher.current_version()))
	# Un bureau d'avant les joueurs a pu choisir celle d'un autre (0.3, #271) : « Mon jeu » du joueur choisi.
	if last.is_empty() or first or not is_instance(path) or too_new(path) or not shown(path) or (address(path).is_empty() and not _stuck.has(_link_of(path))):
		path = make_default()
		if path.is_empty() and not (default_instance().is_empty() and mine_newer().is_empty()):
			# Elle est là, mais pas lisible maintenant, ou rangée par une version plus récente : dit, et rien ne s'ouvre à sa place.
			tell(last_error)
			after = "instances"
			return
		# Son double est ouvert ailleurs : pas une raison pour montrer d'autres mondes ; _enter le dit.
		if path.is_empty() or (address(path).is_empty() and not _stuck.has(_link_of(path))):
			_open_alone()
			return
	if _enter(path):
		if path == default_instance():
			_after_mine(path)
		_note_seen()
	_show_found()

# --- « Attention », avant de ranger autrement les dossiers du joueur (0.1.3.7, #464) ---

# Vrai : begin s'est arrêté là, la question est à l'écran (update_page.gd). Rien n'a bougé, rien n'est écrit.
static var waiting := false
# Dans CHOICE : la version du jeu la plus récente dont le joueur a déjà été prévenu.
const WARNED := "prevenu"

# Des dossiers du joueur vont changer de place, et il ne le sait pas encore. Un programme rangé dans l'ancien dossier ne les ferait pas bouger : pas de question.
static func _warns() -> bool:
	var before := Folders.still
	Folders.still = true
	var warns: bool = not in_old_place() and Launcher.older(_warned(), Launcher.current_version()) and not load(RULES).to_ask().is_empty()
	Folders.still = before
	return warns

# Cherché aux deux places : si Windows a refusé, sa note est restée là-bas, et la question ne revient pas à chaque départ.
static func _warned() -> String:
	var last := "0.0"
	for name: String in [FOLDER, OLD_FOLDER]:
		var version := str(_read(common.get_base_dir().path_join(name).path_join(CHOICE)).get(WARNED, ""))
		if Launcher.valid_version(version) and Launcher.older(last, version):
			last = version
	return last

# Il a répondu : la suite de begin, comme d'habitude. Noté seulement après : écrit avant, ce fichier ferait le nouveau dossier, et tout n'y viendrait plus d'un coup.
static func go_on() -> void:
	if not waiting:
		return
	waiting = false
	_sign_game.call_deferred()
	_begin_alone()
	note_warned(Launcher.current_version())
	# Le joueur s'attend à les trouver là-bas : pas encore, et pourquoi.
	if news.is_empty() and not load(RULES).to_ask().is_empty():
		tell("Tes instances n'ont pas encore changé de place : un autre programme s'en sert. Tout marche pareil, et elles viendront à une prochaine ouverture d'OrbMeka.")
		if after.is_empty():
			after = "instances"

# Aussi quand le launcher vient de poser la même question pour cette version : jamais deux fois.
static func note_warned(version: String) -> void:
	if on() and not waiting and Launcher.valid_version(version) and Launcher.older(_warned(), version):
		_keep({WARNED: version})

# Un double vient d'être retrouvé avec des mondes dedans (_set_aside) : la page Instances le montre, sauf si une question passe avant. « Mon jeu » n'est plus à sa
# place : dit avant la question des anciens mondes, qui revient à la prochaine ouverture.
static func _show_found() -> void:
	if (_brought and after.is_empty()) or (mine_moved() and after in ["", OLD_WORLDS]):
		after = "instances"
	_brought = false

# Où sont les instances. Ce programme est encore rangé dans l'ancien dossier, ou lancé dans une instance qui y est : Windows ne le laisserait pas bouger ;
# tout y marche pareil, et il sera amené quand un programme rangé ailleurs s'ouvrira.
static func _find_root(instance := "") -> void:
	var old := common.get_base_dir().path_join(OLD_FOLDER)
	root = old
	if not DirAccess.dir_exists_absolute(old) or not [instance, home_of_program()].any(func(path: String) -> bool: return path.begins_with(old + "/")):
		root = common.get_base_dir().path_join(FOLDER)

# L'autre des deux dossiers, s'il y a encore quelque chose : pas encore amenées, ou déjà là pendant que ce programme est dans l'ancien. "" : non.
static func other_root() -> String:
	var others := [FOLDER, OLD_FOLDER].map(func(name: String) -> String: return common.get_base_dir().path_join(name)).filter(func(path: String) -> bool:
		return path != root and not (Folders.names_in(path).is_empty() and Folders.names_in(path, true).is_empty()))
	return "" if others.is_empty() else others[0]

# Les instances d'avant la 0.1.3.6 viennent dans FOLDER (#463). Toutes d'un coup : un seul nom de dossier change, jamais rien n'est copié ni à moitié fait.
# Windows refuse tant qu'un programme se sert de l'une d'elles : elles restent là-bas pour cette fois (root), et c'est réessayé au départ suivant.
static func _bring() -> void:
	var base := common.get_base_dir()
	var old := base.path_join(OLD_FOLDER)
	if root == old or bureau_too_new():
		return
	if DirAccess.dir_exists_absolute(base.path_join(OLD_BUREAU)) and not DirAccess.dir_exists_absolute(bureau()):
		DirAccess.rename_absolute(base.path_join(OLD_BUREAU), bureau())
	if DirAccess.dir_exists_absolute(old):
		# Vide, il ne compte pas : Windows n'enlève qu'un dossier vide.
		if DirAccess.dir_exists_absolute(root) and not _is_link(root):
			DirAccess.remove_absolute(root)
		var to := root
		root = old
		var before := _all()
		var names := not_drafts(Folders.names_in(old))
		if DirAccess.dir_exists_absolute(to):
			root = to
			_bring_one_by_one(old, before)
		else:
			DirAccess.make_dir_recursive_absolute(bureau())
			if DirAccess.rename_absolute(old, to) != OK:
				return
			root = to
			for path: String in before:
				_lead_on(path, to + path.trim_prefix(old))
			# Vide, il n'y avait rien à ranger.
			if not names.is_empty():
				_tidied("instances", "", old, to)
	var aside := base.path_join(OLD_ASIDE)
	# Un lien : ce qu'il y a derrière a été rangé là par le joueur.
	for name: String in [] if _is_link(aside) else Folders.names_in(aside):
		DirAccess.make_dir_recursive_absolute(base.path_join(ASIDE))
		var kept := _free_name(base.path_join(ASIDE).path_join(name))
		if DirAccess.rename_absolute(aside.path_join(name), kept) == OK:
			_tidied("found", "", aside.path_join(name), kept)
	for path: String in [aside, old]:
		if DirAccess.dir_exists_absolute(path) and not _is_link(path):
			DirAccess.remove_absolute(path)

# Sans les brouillons d'un programme arrêté en route : « Mon jeu » en préparation, et une copie en cours (backup.gd : DRAFT).
static func not_drafts(names: Array) -> Array:
	return names.filter(func(name: String) -> bool: return not name.begins_with(DRAFT) and not name.begins_with(".en-cours-"))

# Dit dans « Réparer », même quand c'est fait tout seul au départ (0.1.3.7, demande de l'utilisateur).
static func _tidied(rule: String, place: String, from: String, to: String) -> void:
	load(RULES).note(rule, place, from, to)

# Déjà amenées une fois, puis une 0.1.3.3 à 0.1.3.5 en a fait d'autres là-bas : chacune vient à côté, sous un nom libre.
static func _bring_one_by_one(old: String, before: Array) -> void:
	var file := old.path_join(CHOICE)
	var kept := _read(file)
	if Launcher.valid_version(str(kept.get("jouee", ""))):
		_keep({"jouee": kept.jouee, "programme": kept.get("programme", "")})
	# Jamais deux « Mon jeu ».
	if not default_instance().is_empty():
		for path: String in before:
			_unmark(path)
	var left := []
	for name: String in Folders.names_in(old):
		var from := old.path_join(name)
		var to := _free_name(root.path_join(name))
		if DirAccess.rename_absolute(from, to) != OK:
			left.append("« %s »" % name)
			continue
		if not not_drafts([name]).is_empty():
			_tidied("instances", "", from, to)
		for path: String in before:
			if path == from or path.begins_with(from + "/"):
				_lead_on(path, to + path.trim_prefix(from))
	if left.is_empty():
		# L'instance ouverte en dernier là-bas, rien d'autre.
		for name: String in [CHOICE, OLD_CHOICE]:
			if FileAccess.file_exists(old.path_join(name)):
				DirAccess.remove_absolute(old.path_join(name))
	else:
		tell("Encore dans l'ancien dossier, car un autre programme s'en sert : %s. Ferme toutes les fenêtres d'OrbMeka, puis rouvre-le." % ", ".join(left))

# Le lien d'une instance qui vient de changer de place mène à la nouvelle : une 0.1.3.3 encore ouverte dedans (elle ne le dit à personne) continue d'y écrire,
# et son icône épinglée l'ouvre toujours (home_of_program), tant que son programme n'a pas bougé (_settle_versions).
static func _lead_on(from: String, to: String) -> void:
	var link := _link_of(from)
	if _is_link(link):
		DirAccess.remove_absolute(link)
		_link(link, to)
		# Déjà ouverte un jour : son lien à sa nouvelle place le dit aussi (default_instance).
		if not _is_link(_link_of(to)):
			_link(_link_of(to), to)

# Au départ : entrer dans cette instance. Faux : ouverte dans une autre fenêtre, et c'est dit. Elle reste choisie : « Jouer » y entrera dès que l'autre sera
# fermée (start_screen.gd : _come_in). Jamais d'autres mondes à la place.
static func _enter(path: String) -> bool:
	choose(path)
	if last_error.is_empty():
		if path == default_instance():
			_remark(path)
			last_error = ""
		return true
	tell(last_error)
	after = "instances"
	if is_instance(path) and not too_new(path) and not address(path).is_empty():
		chosen = path
		_note_return()
	return false

# On vient d'entrer dans « Mon jeu » : plus ancienne que ce programme, elle passe toute seule à sa version ; plus récente, c'est demandé. Sinon, les anciens
# mondes, tant que le joueur n'a pas répondu.
static func _after_mine(path: String) -> void:
	# Le bureau ne la change jamais de version tout seul : c'est au jeu. Il ne pose pas la question non plus pendant qu'on y joue.
	if not Desk.on() and not opens_here(path):
		after = OWN if Launcher.older(Launcher.current_version(), version_of(path)) else UPGRADE
	elif asks_old_worlds(path) and not busy(path, false):
		after = OLD_WORLDS

# Windows refuse de préparer « Mon jeu » : le jeu doit s'ouvrir quand même, comme avant la 0.1.3.6. Montré une seule fois ; ensuite, seulement en
# ouvrant la page Instances.
static func _open_alone() -> void:
	chosen = ""
	if Desk.on():
		# Aucun jeu à ouvrir quand même : la page Instances dit pourquoi.
		tell(last_error)
		after = "instances"
		return
	alone = true
	tell("%s\nLe jeu s'ouvre comme avant, avec les mondes du dossier OrbMeka." % last_error)
	if _read(root.path_join(CHOICE)).get("sans_instance") != true:
		after = "instances"
		_keep({"sans_instance": true})

const STILL_THERE := "Ce qui a été joué dans le dossier OrbMeka y est toujours : dans OrbMeka Bureau, page Instances, « %s »." % MAIN

# On vient d'entrer (after : ce qui va s'ouvrir). La version du jeu la plus récente ouverte sur ce PC : une plus récente encore commencera dans « Mon jeu ».
static func _note_seen() -> void:
	if Desk.on():
		return
	var kept := _read(root.path_join(CHOICE))
	var seen := str(kept.get("vue", ""))
	if not Launcher.valid_version(seen) or Launcher.older(seen, Launcher.current_version()):
		_keep({"vue": Launcher.current_version()})
	# La dernière fois, sans instance (_open_alone) : une partie continuée là-bas n'est pas ici, et c'est dit une fois. Pas si les anciens mondes vont justement
	# être proposés.
	if kept.get("sans_instance") == true and after in ["", OLD_WORLDS]:
		if after.is_empty():
			tell("La dernière fois, le jeu s'est ouvert avec les mondes du dossier OrbMeka. " + STILL_THERE)
			after = "instances"
		_keep({"sans_instance": false})

# Ce programme (les essais en donnent un autre).
static var program_path := OS.get_executable_path()

# L'instance où ce programme est rangé (…/<instance>/launcher/versions/<version>/OrbMeka.exe, ou une place d'avant) ; "" : ailleurs.
static func home_of_program(program := program_path) -> String:
	var place := program.replace("\\", "/").simplify_path().get_base_dir().get_base_dir()
	var path := place.get_base_dir()
	var name := place.get_file().to_lower()
	if not name in [VERSIONS.get_file(), OLD_VERSIONS]:
		return ""
	if path.get_file().to_lower() == VERSIONS.get_base_dir() and not is_instance(path):
		path = path.get_base_dir()
	elif name != OLD_VERSIONS:
		return ""
	if not is_instance(path):
		return ""
	# Par son lien (épinglé à la barre des tâches pendant qu'il jouait) : l'instance au bout, sinon elle s'appellerait « OrbMeka ».
	var links := common.path_join("launcher").path_join(LINKS) + "/"
	if path.to_lower().begins_with(links.to_lower()):
		var id := path.substr(links.length()).get_slice("/", 0).to_lower()
		for entry: Dictionary in scan({}, true):
			# Son lien d'avant aussi (_lead_on).
			var before: String = common.get_base_dir().path_join(OLD_FOLDER) + entry.path.trim_prefix(root)
			if not entry.folder and id in [entry.path.md5_text().left(8), before.md5_text().left(8)]:
				return entry.path
		return ""
	# Windows ne fait pas de différence entre majuscules et minuscules ; les chemins comparés ici, si.
	return root + path.substr(root.length()) if (path + "/").to_lower().begins_with((root + "/").to_lower()) else path

# Ouvert d'un double-clic depuis son instance (0.1.3.5, #445) : jamais les mondes d'une autre.
static func _begin_at_home() -> bool:
	var mine := home_of_program()
	if mine.is_empty() or Desk.on():
		return false
	if _enter(mine):
		if not opens_here(mine):
			after = OWN
		elif asks_old_worlds():
			after = OLD_WORLDS
		_note_seen()
	_show_found()
	return true

# --- OrbMeka Bureau (0.1.3.9, #237) ---

# Pourquoi il ne s'ouvre pas : une phrase pour le joueur. Rien n'a alors été écrit, et « common » reste vide (on : faux). "" : tout va bien.
static var refused := ""
# Ouvert avec les données d'une instance : ce qui devrait tenir lieu d'APPDATA (reopen). "" : rien à corriger, ou introuvable.
static var way_out := ""
# Un seul bureau à la fois : le signe qu'il tient dans Desk.PLACE. Le gardien n'appelle begin, qui le prend, qu'au moment de travailler, et le rend tout de suite après.
const DESK_SIGN := "ouvert"
static var _desk_file: FileAccess
const DESK_OPEN := "OrbMeka Bureau est déjà ouvert : regarde dans la barre des tâches."

# Son dossier de données est calculé : OS.get_user_data_dir lui donnerait « moteur ». Rien ne s'écrit avant de savoir que c'est le bon.
static func _begin_desk() -> void:
	OS.unset_environment(GIVEN_COMMON)
	OS.unset_environment(GIVEN_INSTANCE)
	OS.unset_environment(GIVEN_LAUNCHER)
	way_out = ""
	var home := (Desk.given(Desk.SANDBOX) if Desk.asked(Desk.SANDBOX) else OS.get_environment("APPDATA")).replace("\\", "/")
	common = home.path_join(TAIL)
	# Même lire remettrait un .tmp à sa place.
	Folders.still = true
	refused = _why_refused(home)
	Folders.still = false
	if refused.is_empty() and not take_desk():
		refused = DESK_OPEN if Folders.Files.can_write(_desk_place()) else Folders.Files.CLOSED % "« %s »" % BUREAU
	if not refused.is_empty():
		common = ""
		return
	DirAccess.make_dir_recursive_absolute(common)
	_find_root()
	Launcher.root = common.path_join("launcher")
	Launcher.sources = sources
	if _warns():
		waiting = true
		return
	_begin_alone()

static func _why_refused(home: String) -> String:
	if Desk.asked(Desk.SANDBOX):
		if home.is_empty():
			return "OrbMeka Bureau n'a rien ouvert : après « %s », il faut l'adresse d'un dossier." % Desk.SANDBOX
		var dir := DirAccess.open(home) if home.is_absolute_path() and not home.contains("://") and DirAccess.dir_exists_absolute(home) else null
		if dir == null:
			return "OrbMeka Bureau n'a rien ouvert : le dossier « %s » est introuvable." % home
		dir.include_hidden = true
		if (dir.get_files() + dir.get_directories()).is_empty():
			return "OrbMeka Bureau n'a rien ouvert : le dossier « %s » est vide, ou Windows ne le laisse pas lire." % home
	elif not home.is_absolute_path():
		return "OrbMeka Bureau n'a rien ouvert : Windows ne dit pas où sont tes données (APPDATA)."
	var note := common.path_join(NOTE)
	way_out = _home_around(common)
	if not way_out.is_empty() or FileAccess.file_exists(note) or FileAccess.file_exists(note + ".tmp"):
		var above := DirAccess.open(common.get_base_dir())
		if way_out.is_empty() and above != null:
			way_out = _home_around(above.read_link(common.get_file()))
		# Là-bas aussi : se relancer ne servirait à rien.
		if FileAccess.file_exists(way_out.path_join(TAIL).path_join(NOTE)):
			way_out = ""
		if way_out.is_empty():
			return "« %s » n'a rien à faire dans le dossier « %s ». Rien n'a changé : mets ce fichier ailleurs, puis rouvre OrbMeka Bureau." % [NOTE, common]
		return "OrbMeka Bureau s'est ouvert avec les données d'une instance. Rien n'a changé : ferme-le, puis ouvre-le depuis Windows."
	return "Une version plus récente d'OrbMeka Bureau range tes dossiers autrement : ouvre-la. Rien n'a changé." if bureau_too_new() else ""

# Ce qui tient lieu d'APPDATA autour d'une adresse qui passe par une instance, ou par son lien ; "" : elle n'y passe pas.
static func _home_around(path: String) -> String:
	for inside: String in [TAIL + "/launcher/" + LINKS, TAIL.get_base_dir() + "/" + FOLDER, TAIL.get_base_dir() + "/" + OLD_FOLDER]:
		# Windows ne fait pas de différence entre majuscules et minuscules.
		var at := path.to_lower().find("/%s/" % inside.to_lower())
		if at > 0:
			return path.left(at)
	return ""

static func _desk_place() -> String:
	return common.get_base_dir().path_join(Desk.PLACE)

# Un autre bureau est ouvert, ou le gardien travaille.
static func desk_open() -> bool:
	return on() and Folders.Files.held(_desk_place(), DESK_SIGN)

# Faux : un autre l'a, ou Windows ne laisse pas écrire là. Celui qui se ferme en ce moment (il vient d'ouvrir une autre version du bureau) a le temps de le rendre ; et le
# jeu, d'enlever ce dossier vide (_keep) juste avant qu'on y écrive.
static func take_desk() -> bool:
	if _desk_file != null:
		return true
	for time in range(8):
		if not desk_open():
			_desk_file = Folders.Files.hold(_desk_place(), DESK_SIGN)
			if _desk_file != null and not desk_open():
				return true
			leave_desk()
		OS.delay_msec(randi_range(10, 150))
	return false

# À la fermeture, à la fin du gardien, et avant d'ouvrir une autre version du bureau.
static func leave_desk() -> void:
	Folders.Files.release(_desk_file)
	_desk_file = null

# Ouvre OrbMeka Bureau, depuis le jeu ou depuis lui-même ; rend son numéro, ou -1. Jamais avec les données d'une instance : il prendrait « Mon jeu » pour le dossier
# OrbMeka, et ferait un deuxième « OrbMeka-bureau », caché derrière son lien (essayé). words : ses mots (desk.gd) ; engine : options du moteur (« --headless »).
static func run_desk(program: String, words: Array = [], engine: Array = []) -> int:
	if not Desk.on():
		return _run_desk(program, words, engine, home_of("")) if on() else -1
	# Son bac à sable passe au suivant.
	if Desk.asked(Desk.SANDBOX) and not Desk.SANDBOX in words:
		words = words + [Desk.SANDBOX, Desk.given(Desk.SANDBOX)]
	return _run_desk(program, words, engine, OS.get_environment("APPDATA"))

# Le relance au bon endroit (way_out), avec les mêmes mots : il n'a plus qu'à se fermer. -1 : impossible, montrer « refused ».
static func reopen(engine: Array = []) -> int:
	if way_out.is_empty():
		return -1
	var words := Array(Desk.words)
	var at := words.find(Desk.SANDBOX)
	if at >= 0:
		words[at + 1] = way_out
	return _run_desk(program_path, words, engine, OS.get_environment("APPDATA") if at >= 0 else way_out)

static func _run_desk(program: String, words: Array, engine: Array, home: String) -> int:
	if not FileAccess.file_exists(program):
		return -1
	var before := OS.get_environment("APPDATA")
	OS.unset_environment(GIVEN_COMMON)
	OS.unset_environment(GIVEN_INSTANCE)
	OS.unset_environment(GIVEN_LAUNCHER)
	OS.set_environment("APPDATA", home.replace("/", "\\"))
	var pid := OS.create_process(program, PackedStringArray(engine + ([] if words.is_empty() else ["--"] + words)))
	OS.set_environment("APPDATA", before)
	return pid

# Un bureau ouvert avec les données d'une instance : le moteur a déjà fait ses dossiers derrière le lien, avant le premier script. Eux seuls s'en vont.
static func _sweep_engine() -> void:
	if not on():
		return
	var place := common.path_join("launcher").path_join(LINKS)
	for name in DirAccess.get_directories_at(place) if DirAccess.dir_exists_absolute(place) else PackedStringArray():
		var made := place.path_join(name).path_join(TAIL.get_base_dir()).path_join(BUREAU)
		if Folders.names_in(made) == [Desk.ENGINE.get_file()] and Folders.names_in(made, true).is_empty() and not _is_link(made):
			Launcher._remove_tree(made)

# Vrai (et last_error) : on joue dans cette instance, ou dans une de ce dossier. Demandé juste avant d'y changer quelque chose : le bureau n'est dans aucune, donc
# rien d'autre ne l'arrête. Le jeu, lui, tient déjà la sienne : pour lui, rien ne change. say : faux, last_error reste comme il est.
static func busy(path: String, say := true) -> bool:
	var why := last_error
	var found: bool = Desk.on() and ([path] if is_instance(path) else _all(path)).any(func(each: String) -> bool: return held(each))
	if not say:
		last_error = why
	return found

# Ce que l'écran de départ doit ouvrir (after) : demander si l'instance passe à la version de ce programme.
const OWN := "own"
# Demander si les mondes des anciennes versions du jeu viennent dans « Mon jeu » (launcher_page.gd : ask_old_worlds).
const OLD_WORLDS := "old_worlds"
# Passer « Mon jeu » à la version de ce programme, sans rien demander (launcher_page.gd : upgrade_mine).
const UPGRADE := "upgrade"

# Le dossier des paramètres d'une application du bureau (« start » : le bureau).
static func own_settings(id: String) -> String:
	return bureau().path_join(OWN_FOLDERS[id])

static func bureau() -> String:
	return common.get_base_dir().path_join(BUREAU)

static func bureau_too_new() -> bool:
	return _layout_in(_read(bureau().path_join(BUREAU_NOTE)), BUREAU_KEY) > BUREAU_LAYOUT

static func _make_own_folders() -> void:
	if bureau_too_new():
		return
	for id: String in OWN_FOLDERS:
		DirAccess.make_dir_recursive_absolute(own_settings(id))
	# Là dès le départ, même vide (demande de l'utilisateur) : le joueur sait où elles seront.
	for path: String in [common.get_base_dir().path_join(ALL_SAVED), common.get_base_dir().path_join(ASIDE)]:
		DirAccess.make_dir_recursive_absolute(path)
	# Son numéro monte à chaque changement : une ancienne version ne remet jamais le sien.
	var there := _text_number.search(FileAccess.get_file_as_string(bureau().path_join(BUREAU_README)) if FileAccess.file_exists(bureau().path_join(BUREAU_README)) else "")
	if there == null or int(there.get_string(1)) <= int(_text_number.search(BUREAU_README_TEXT).get_string(1)):
		_leave_text(bureau().path_join(BUREAU_README), BUREAU_README_TEXT)
	_note_bureau()
	# Un dossier où il y a quelque chose reste : Windows refuse de l'enlever.
	var old := common.get_base_dir().path_join(OLD_SETTINGS)
	for path: String in OLD_FOLDERS.map(func(name: String) -> String: return old.path_join(name)) + [old, old.get_base_dir()]:
		if DirAccess.dir_exists_absolute(path) and not _is_link(path) and not _is_link(old):
			DirAccess.remove_absolute(path)

# Illisible, ou d'une version plus récente : laissé tel quel.
static func _note_bureau() -> void:
	var path := bureau().path_join(BUREAU_NOTE)
	var note := _read(path)
	if note.is_empty() and (FileAccess.file_exists(path) or FileAccess.file_exists(path + ".tmp")):
		return
	var number: Variant = note.get(BUREAU_KEY)
	if (number is float or number is int) and number > BUREAU_LAYOUT:
		return
	var kept: Variant = note.get(BUREAU_STORY)
	var story: Array = kept if kept is Array else []
	# Relus, les nombres auraient une virgule (« 1.0 »).
	for line: Variant in story:
		if line is Dictionary and line.get(BUREAU_KEY) is float:
			line[BUREAU_KEY] = int(line[BUREAU_KEY])
	var last: Variant = null if story.is_empty() else story[-1]
	if last is Dictionary and int(last.get(BUREAU_KEY, 0)) == BUREAU_LAYOUT:
		return
	story.append({"date": Time.get_datetime_string_from_system(false, true), "jeu": Launcher.current_version(), BUREAU_KEY: BUREAU_LAYOUT})
	note.merge({BUREAU_KEY: BUREAU_LAYOUT, BUREAU_STORY: story}, true)
	Folders.write(path, note)

static func _rename_choice() -> void:
	if FileAccess.file_exists(root.path_join(OLD_CHOICE)) and not FileAccess.file_exists(root.path_join(CHOICE)):
		DirAccess.rename_absolute(root.path_join(OLD_CHOICE), root.path_join(CHOICE))

static func _leave_warning() -> void:
	_leave_text(common.path_join(WARNING), WARNING_TEXT)

static func _leave_text(path: String, text: String) -> void:
	var words := text.replace("\n", "\r\n")
	if not FileAccess.file_exists(path) or FileAccess.get_file_as_string(path) != words:
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file != null:
			file.store_string(words)

# --- Lire ---

# Arrêté pendant qu'il s'écrivait : celui d'à côté, écrit en entier, reprend sa place.
static func _read(path: String) -> Dictionary:
	return Folders.read(path)

# D'abord à côté, puis à sa place : jamais un fichier à moitié écrit.
static func _write(path: String, data: Dictionary) -> bool:
	return Folders.write(path, data)

static func is_instance(path: String) -> bool:
	return not path.is_empty() and (FileAccess.file_exists(path.path_join(NOTE)) or not _read(path.path_join(NOTE)).is_empty())

# Sa fiche. Coupée (panne de courant) : ce qui s'y lit encore en entier. {} : rien, ou un autre programme la tient.
static func _read_note(path: String) -> Dictionary:
	var file := path.path_join(NOTE)
	var note := _read(file)
	if not note.is_empty():
		return note
	if not FileAccess.file_exists(file):
		file += ".tmp"
	var text := Folders.Files.text_of(file) if FileAccess.file_exists(file) else ""
	for key: String in _pieces if not text.is_empty() else {}:
		var found: RegExMatch = _pieces[key].search(text)
		if found != null:
			note[key] = JSON.parse_string(found.get_string(1))
	return note

static var _pieces := {
	"version": RegEx.create_from_string("\"version\"\\s*:\\s*(\"[0-9.]+\")"),
	"creation": RegEx.create_from_string("\"creation\"\\s*:\\s*(\"[0-9T:-]+\")"),
	"rangement": RegEx.create_from_string("\"rangement\"\\s*:\\s*([0-9.]+)\\s*[,}]"),
	READABLE: RegEx.create_from_string("\"%s\"\\s*:\\s*([0-9.]+)\\s*[,}]" % READABLE),
	LAUNCHER_KEY: RegEx.create_from_string("\"%s\"\\s*:\\s*([0-9.]+)\\s*[,}]" % LAUNCHER_KEY),
	OLD_KEY: RegEx.create_from_string("\"%s\"\\s*:\\s*(true|false)" % OLD_KEY),
	MINE_KEY: RegEx.create_from_string("\"%s\"\\s*:\\s*(true|false)" % MINE_KEY),
	OLD_WORLDS_KEY: RegEx.create_from_string("\"%s\"\\s*:\\s*(\"[a-z_]+\")" % OLD_WORLDS_KEY),
	Players.KEY: RegEx.create_from_string("\"%s\"\\s*:\\s*(\"[0-9a-f]+\")" % Players.KEY),
}

# Un fichier de fiche (ou celui d'à côté) qu'un autre programme tient : il est sans doute bon, mais ne se lit pas maintenant.
static func _held_file(file: String) -> bool:
	return [file, file + ".tmp"].any(func(each: String) -> bool: return FileAccess.file_exists(each) and Folders.Files.open_read(each) == null)

# Sa fiche, pour la récrire ; {} (last_error) : tenue par un autre programme, jamais récrite sans ce qu'elle dit. Abîmée ou effacée : ce qui s'y lit encore. Sa
# version perdue n'y est pas inventée s'il y a des mondes dedans : ils sont copiés d'abord (unsure).
static func _note_to_write(path: String) -> Dictionary:
	var note := _read_note(path)
	if _read(path.path_join(NOTE)).is_empty():
		if _held_file(path.path_join(NOTE)):
			last_error = "Un autre programme tient la fiche de « %s » : ferme-le, puis réessaie." % path.get_file()
			return {}
		# Relâchée à l'instant.
		note = _read_note(path)
	if not note.has("rangement"):
		note.rangement = LAYOUT
	if not Launcher.valid_version(str(note.get("version", ""))) and not _has_folders(path):
		note.version = version_of(path)
	return note

# Sa fiche ne dit plus dans quelle version du jeu elle est, et elle a des mondes : jamais ouverts avant d'être copiés (launcher_page.gd : change_version).
static func unsure(path: String) -> bool:
	return not path.is_empty() and not Launcher.valid_version(str(_read_note(path).get("version", ""))) and _has_folders(path)

static func layout_of(path: String) -> int:
	return _layout_in(_read_note(path))

# L'organisation qu'il faut connaître pour s'en servir.
static func _layout_in(note: Dictionary, key := "rangement") -> int:
	var layout: Variant = note.get(key, 1)
	var least: Variant = note.get(READABLE)
	var number := int(layout) if layout is float or layout is int else 1
	return mini(number, int(least)) if least is float or least is int else number

# Vrai (et last_error) : déplacée, renommée ou supprimée dans l'explorateur entre-temps. Y écrire referait un dossier vide à sa place.
static func gone(path: String) -> bool:
	if path.is_empty() or is_instance(path):
		return false
	last_error = "« %s » n'est plus à sa place : déplacée ou supprimée dans l'explorateur ?" % path.get_file()
	return true

# Vrai (et last_error) : rangée autrement par une version plus récente, ou rien ne dit plus comment (known_layout.gd, #495) ; pour toutes les pages, la même réponse.
static func too_new(path: String) -> bool:
	if not is_instance(path):
		return false
	var note := _read_note(path)
	# Presque toujours : son numéro est dit, et connu. La réponse de known_layout.gd (known), sans le charger à chaque départ.
	if (note.get("rangement") is float or note.get("rangement") is int) and _layout_in(note) <= LAYOUT:
		return false
	var why: String = load(KNOWN).why_not(path)
	if why.is_empty():
		return false
	last_error = why if Desk.on() else "« %s » a été rangée par une version plus récente du launcher : l'ouvrir avec elle." % name_of(path)
	return true

static var _with_version := RegEx.create_from_string("^(.+) - (\\d+(?:\\.\\d+){1,5})$")

# Le nom du dossier, sans la version du jeu que les launchers d'avant la 0.1.3.5 y ajoutaient.
static func name_of(path: String) -> String:
	if path.is_empty():
		return MAIN
	var found := _with_version.search(path.get_file()) if is_instance(path) else null
	return found.get_string(1) if found != null and found.get_string(2) == version_of(path) else path.get_file()

# Celle de instance.json ; illisible : celle du nom du dossier (avant la 0.1.3.5), sinon la dernière jouée ici, sinon celle de
# ce programme.
static func version_of(path: String) -> String:
	return main_version() if path.is_empty() else version_in(path, _read_note(path))

# Pareil, pour une fiche déjà lue.
static func version_in(path: String, note: Dictionary) -> String:
	var version := str(note.get("version", ""))
	if Launcher.valid_version(version):
		return version
	var found := _with_version.search(path.get_file())
	# « Course - 2.0 » : un nom choisi par le joueur, pas une version du jeu.
	if found != null and found.get_string(2).count(".") >= 2:
		return found.get_string(2)
	var played := Launcher.played(path.path_join("launcher/versions-jouees.json")).filter(Launcher.valid_version)
	var last: String = "" if played.is_empty() else played[-1]
	# « Mon jeu » suit la version la plus récente ouverte ici : celle d'avant ce programme, s'il est tout neuf.
	var seen := str(_read(root.path_join(CHOICE)).get("vue", "")) if path == _noted_mine() else ""
	if Launcher.valid_version(seen) and (last.is_empty() or Launcher.older(last, seen)):
		last = seen
	return last if not last.is_empty() else Launcher.current_version()

# Le numéro du bureau qui l'a ouverte en dernier.
static func launcher_of(path: String) -> int:
	var number: Variant = _read_note(path).get(LAUNCHER_KEY, 1) if not path.is_empty() else DESK
	return int(number) if number is float or number is int else 1

# Les deux d'un coup, pour sa ligne (launcher_instances.gd) : [rangement, bureau], instance.json lu une seule fois.
# Puis si une copie de mondes n'y est pas allée au bout.
static func numbers_of(path: String) -> Array:
	var note := _read_note(path)
	return [note.get("rangement", 1), note.get(LAUNCHER_KEY, 1)].map(func(number: Variant) -> int: return int(number) if number is float or number is int else 1) + [note.get(COPYING_KEY) is bool and note[COPYING_KEY]]

# La première fois qu'un raccourci s'ouvre : c'est une autre instance, avec ses réglages. Dit une fois à chaque joueur, noté dans celle d'où il part.
const VISIT_KEY := "raccourci_explique"

static func visit_told() -> bool:
	return _all().any(func(path: String) -> bool: return _read_note(path).get(VISIT_KEY) == true and shown(path))

static func note_visit_told() -> void:
	if not here.is_empty():
		_note(here, {VISIT_KEY: true})

# Des mondes y arrivent (launcher_page.gd : send_worlds) ; fenêtre fermée en route : sa ligne le dit, jusqu'à la prochaine copie finie.
static func note_copying(path: String, on_now: bool) -> void:
	if not path.is_empty():
		_note(path, {COPYING_KEY: on_now})

# --- Ses versions du jeu (0.1.3.5, #445) ---

# Leur dossier, par son lien : au bout d'une longue adresse, Windows ne lancerait pas le programme. "" : celui de toujours.
static func versions_of(path: String) -> String:
	if path.is_empty():
		return Launcher.root
	var data := data_of(path, true)
	return "" if data.is_empty() else data.path_join(_versions_in(path))

# Leur vrai dossier : à montrer, ou à comparer à un programme ouvert d'un double-clic.
static func versions_folder(path: String) -> String:
	return path.path_join(_versions_in(path))

# L'ancienne place : dans l'ancien dossier des instances, dont une 0.1.3.5 se sert encore ; ou si Windows n'a pas voulu les laisser bouger.
static func _versions_in(path: String) -> String:
	if in_old_place():
		return OLD_VERSIONS
	for name: String in ALL_VERSIONS:
		if DirAccess.dir_exists_absolute(path.path_join(name)):
			return name
	return VERSIONS

# Les instances sont encore dans l'ancien dossier : elles n'ont pas pu être amenées cette fois, et une 0.1.3.5 les voit.
static func in_old_place() -> bool:
	return root.ends_with("/" + OLD_FOLDER)

# Ses versions du jeu viennent chez son launcher (0.1.3.6). L'une joue encore : Windows refuse, elles restent toutes là pour cette fois. Les deux places
# existent : une 0.1.3.5 en a remis depuis ; seulement ce qui manque vient, le reste était en double.
static func _settle_versions(path: String) -> void:
	var new := path.path_join(VERSIONS)
	if in_old_place() or not ([TRIED_VERSIONS, OLD_VERSIONS].any(func(name: String) -> bool: return DirAccess.dir_exists_absolute(path.path_join(name))) \
			or not (_versions_beside(new.get_base_dir()) + _apart_in(new.get_base_dir()) + _apart_in(new)).is_empty() or not _misnamed(new).is_empty()):
		return
	var why := last_error
	# Par son lien, comme partout : au bout d'une longue adresse, le moteur ne verrait plus les fichiers.
	var data := "" if too_new(path) or busy(path) else data_of(path, true)
	last_error = why
	if data.is_empty():
		return
	# Une seule fenêtre à la fois : renommer un programme déjà renommé par l'autre l'effacerait (le moteur efface d'abord ce qui a le nouveau nom).
	var turn := Folders.Files.hold(data.path_join("launcher"), "versions")
	if turn != null and not Folders.Files.held(data.path_join("launcher"), "versions"):
		_settle_in(path, data)
	Folders.Files.release(turn)

static func _settle_in(path: String, data: String) -> void:
	var new := data.path_join(VERSIONS)
	for name: String in ALL_VERSIONS + [VERSIONS.get_base_dir()]:
		_put_back(data.path_join(name))
	var own := _versions_beside(new.get_base_dir())
	for name: String in [TRIED_VERSIONS, OLD_VERSIONS]:
		var old := data.path_join(name)
		if not DirAccess.dir_exists_absolute(old) or _is_link(old):
			continue
		if not DirAccess.dir_exists_absolute(new):
			if DirAccess.rename_absolute(old, new) != OK:
				return
			_tidied("versions", path, path.path_join(name), path.path_join(VERSIONS))
			continue
		for each in DirAccess.get_directories_at(old):
			if _settle_one(old.path_join(each), new.path_join(each)):
				_tidied("versions", path, path.path_join(name).path_join(each), path.path_join(VERSIONS).path_join(each))
		# Windows n'enlève qu'un dossier vide.
		DirAccess.remove_absolute(old)
	if _versions_in(path) != VERSIONS:
		return
	for name: String in own:
		DirAccess.make_dir_recursive_absolute(new)
		if _settle_one(new.get_base_dir().path_join(name), new.path_join(name)):
			_tidied("versions", path, path.path_join(VERSIONS.get_base_dir()).path_join(name), path.path_join(VERSIONS).path_join(name))
	var wrong := _misnamed(new)
	for program: String in wrong:
		var folder := program.get_base_dir()
		var apart := _apart(folder)
		if not apart.is_empty():
			DirAccess.rename_absolute(apart.path_join(program.get_file()), apart.path_join(wrong[program].get_file()))
			DirAccess.rename_absolute(apart, folder)

# Le dossier d'une version, écarté le temps d'y toucher ; "" : elle joue encore, rien n'a bougé. Ce nom-là n'est pas celui d'un téléchargement pas fini
# (Launcher.clean_drafts) : arrêté ici, ce que le joueur y a mis reste, et le départ suivant lui rend son nom (_put_back).
const APART := "-rangement"
static var _apart_name := RegEx.create_from_string("^(.+)%s(?: \\(\\d+\\))?$" % APART)

static func _apart(folder: String) -> String:
	var to := _free_name(folder + APART)
	return to if DirAccess.rename_absolute(folder, to) == OK else ""

static func _apart_in(place: String) -> Array:
	return Folders.names_in(place).filter(func(name: String) -> bool:
		var found := _apart_name.search(name)
		return found != null and Launcher.valid_version(found.get_string(1)))

static func _put_back(place: String) -> void:
	for name: String in _apart_in(place) if not _is_link(place) else []:
		var to := place.path_join(_apart_name.search(name).get_string(1))
		if not DirAccess.dir_exists_absolute(to):
			DirAccess.rename_absolute(place.path_join(name), to)

# Le dossier d'abord : Windows laisse renommer un programme qui joue (il ne retrouverait plus ses fichiers), mais jamais son dossier. Vrai : il a
# bougé ; en double, il s'en va, sauf ce qui n'est pas pareil des deux côtés (gardé là où il était).
static func _settle_one(from: String, to: String) -> bool:
	if not DirAccess.dir_exists_absolute(to):
		return DirAccess.rename_absolute(from, to) == OK
	if Launcher.valid_version(from.get_file()) and not Launcher._program_in(to).is_empty():
		_remove_version_in(from, to)
	return false

# Là, jamais un programme qui, d'un double-clic, ouvrirait d'autres mondes (Launcher.OPENS_AT_HOME) : {programme: son nom d'ici}. Derrière un lien, c'est
# celui de quelqu'un d'autre.
static func _misnamed(place: String) -> Dictionary:
	var result := {}
	for name in DirAccess.get_directories_at(place) if DirAccess.dir_exists_absolute(place) and not _is_link(place) else PackedStringArray():
		var program := Launcher._program_in(place.path_join(name)) if Launcher.valid_version(name) and not _is_link(place.path_join(name)) else ""
		var wanted := program.get_base_dir().path_join(Launcher.program_name(program.get_file(), name, place))
		if not program.is_empty() and program != wanted:
			result[program] = wanted
	return result

static func _versions_beside(folder: String) -> Array:
	if not DirAccess.dir_exists_absolute(folder):
		return []
	return Array(DirAccess.get_directories_at(folder)).filter(func(name: String) -> bool: return Launcher.valid_version(name) and not Launcher._program_in(folder.path_join(name)).is_empty())

# Où cette version est déjà sur ce PC : [[fichiers, le programme d'abord]…]. Le dossier OrbMeka, les instances, puis ce programme-ci (posé n'importe où :
# seulement ses fichiers à lui).
static func sources(version: String) -> Array:
	var result := []
	if not on() or not Launcher.valid_version(version):
		return result
	for place: String in _places():
		var folder := ProjectSettings.globalize_path(place.path_join(version))
		var program := Launcher._program_in(folder)
		if not program.is_empty():
			result.append([program] + Array(DirAccess.get_files_at(folder)).map(func(file: String) -> String: return folder.path_join(file)).filter(func(file: String) -> bool: return file != program))
	if version == Launcher.current_version() and OS.has_feature("template") and not Desk.on():
		var program := OS.get_executable_path()
		result.append([program] + ["LICENCES.txt", "orbmeka_demarrage.dll"].map(func(file: String) -> String: return program.get_base_dir().path_join(file)).filter(func(file: String) -> bool: return FileAccess.file_exists(file)))
	return result

static func _places() -> Array:
	var result := [Launcher.root]
	for path: String in _all():
		result.append_array(ALL_VERSIONS.map(func(name: String) -> String: return path.path_join(name)).filter(DirAccess.dir_exists_absolute))
	return result

# Toutes les instances, ou celles d'un dossier. Seulement les chemins : aucun instance.json lu.
static func _all(from := root) -> Array:
	var result := []
	var left := [from] if DirAccess.dir_exists_absolute(from) else []
	while not left.is_empty():
		var place: String = left.pop_front()
		if place != from and is_instance(place):
			result.append(place)
			continue
		for name in DirAccess.get_directories_at(place):
			if not name.begins_with("."):
				left.append(place.path_join(name))
	return result

# Toutes les versions du jeu sur ce PC, où qu'elles soient : {version: true}. Une seule lecture pour toute la liste du launcher.
static func versions_on_pc() -> Dictionary:
	var result := {}
	if on():
		for place: String in _places():
			for name in DirAccess.get_directories_at(place) if DirAccess.dir_exists_absolute(place) else PackedStringArray():
				if not result.has(name) and Launcher.valid_version(name) and not Launcher._program_in(place.path_join(name)).is_empty():
					result[name] = true
		if OS.has_feature("template") and not Desk.on():
			result[Launcher.current_version()] = true
	return result

# La case « Autoriser les anciennes versions du jeu ». Jamais cochée ni décochée : oui si elle est déjà dans une ancienne version, elle continue de marcher.
static func allows_old(path: String) -> bool:
	if path.is_empty():
		return true
	var kept: Variant = _read_note(path).get(OLD_KEY)
	return kept if kept is bool else not Launcher.knows_its_place(version_of(path))

static func allow_old(path: String, on_now: bool) -> bool:
	return _note(path, {OLD_KEY: on_now})

static func _note(path: String, values: Dictionary) -> bool:
	last_error = ""
	if gone(path) or too_new(path):
		return false
	var note := _note_to_write(path)
	if note.is_empty():
		return false
	if values.keys().all(func(key: String) -> bool: return note.get(key) == values[key]):
		return true
	note.merge(values, true)
	if _write(path.path_join(NOTE), note):
		return true
	last_error = "Impossible d'écrire dans le dossier de l'instance."
	return false

# Avec les mondes du dossier OrbMeka : la dernière version du jeu jouée là, sinon la plus récente déjà sur ce PC ; jamais une qui ne les ouvre plus (la
# 0.1.3.5 a pu en noter une).
static func main_version() -> String:
	var kept := _read(root.path_join(CHOICE)) if on() else {}
	var played := str(kept.get("jouee", ""))
	if Launcher.valid_version(played) and Launcher.older(played, MINE_SINCE):
		return played
	if not on() or alone:
		return Launcher.current_version()
	var best := ""
	for version: String in versions_on_pc():
		if Launcher.older(version, MINE_SINCE) and (best.is_empty() or Launcher.older(best, version)):
			best = version
	return best if not best.is_empty() else LAST_OLD

# « Anciennes versions du jeu » est choisi : seulement elles y jouent.
static func only_old() -> bool:
	return on() and not alone and chosen.is_empty()

# Une version vient d'être jouée dans l'instance choisie.
static func note_played(version: String) -> void:
	if on() and chosen.is_empty():
		_keep({"jouee": version, "programme": Launcher.current_version()})

# Le jeu et le bureau la relisent, puis la récrivent (0.1.3.9) : chacun son tour, sinon le dernier effacerait ce que l'autre vient d'y mettre. Au bout d'une demi-seconde,
# écrite quand même.
const KEEP_SIGN := "note"

static func _keep(values: Dictionary) -> void:
	if not root.is_empty():
		in_turn(_keep_now.bind(values))

# Aussi pour les réglages du bureau (desk_options.gd). Rend ce que rend action.
static func in_turn(action: Callable) -> Variant:
	if not on():
		return false
	var place := _desk_place()
	var turn: FileAccess
	for time in range(Folders.Files.TRIES):
		turn = Folders.Files.hold(place, KEEP_SIGN)
		if turn != null and not Folders.Files.held(place, KEEP_SIGN):
			break
		Folders.Files.release(turn)
		turn = null
		OS.delay_msec(randi_range(1, 5) * Folders.Files.PAUSE)
	var result: Variant = action.call()
	Folders.Files.release(turn)
	# Sans le bureau sur ce PC, ce dossier n'a rien d'autre. Windows n'enlève qu'un dossier vide.
	DirAccess.remove_absolute(place)
	return result

static func _keep_now(values: Dictionary) -> void:
	var file := root.path_join(CHOICE)
	var kept := _read(file)
	if kept.is_empty():
		# Tenue par un autre programme : jamais récrite sans le reste.
		if _held_file(file):
			return
		kept = _read(file)
	kept.merge(values, true)
	_write(file, kept)

# Dossier de données ; by_address : tel que le jeu le voit, par son lien ("" : last_error).
static func data_of(path: String, by_address := false) -> String:
	if path.is_empty():
		return common
	return address(path) if by_address else path

# La liste des mondes d'une instance ; "" (last_error) : on ne peut pas l'ouvrir.
static func index_of(path: String) -> String:
	if gone(path):
		return ""
	# Le bureau n'est nulle part : « here », vide, n'y veut pas dire le dossier OrbMeka.
	if path == here and not Desk.on():
		return "user://worlds.json"
	var data := data_of(path, true)
	return "" if data.is_empty() else data.path_join("worlds.json")

# Les dossiers où ranger, avec leur chemin écrit ; except : lui-même et ce qu'il contient n'en sont pas.
static func folders(except := "") -> Array:
	return scan().filter(func(entry: Dictionary) -> bool:
		return entry.folder and (except.is_empty() or not (entry.path + "/").begins_with(except + "/"))).map(func(entry: Dictionary) -> Dictionary:
			return {"path": entry.path, "name": entry.path.trim_prefix(root + "/").replace("/", " › ")})

# Tout ce qui est rangé, dans l'ordre de l'écran (dossiers d'abord, par nom) : [{"path", "name", "depth", "folder", "version", "count"}].
# closed : dossiers repliés {chemin: true} ; all : aussi celles des autres joueurs (shown).
static func scan(closed := {}, all := false) -> Array:
	var result := []
	if on() and DirAccess.dir_exists_absolute(root):
		_scan(root, 0, closed, result, {} if all else Players.view())
	return result

# view : Players.view, ou {} : tout. Rend combien d'instances sont montrées, et combien sont à d'autres joueurs.
static func _scan(place: String, depth: int, closed: Dictionary, result: Array, view := {}) -> Vector2i:
	var folders := []
	var instances := []
	for name in DirAccess.get_directories_at(place):
		if not name.begins_with("."):
			(instances if is_instance(place.path_join(name)) else folders).append(name)
	for list: Array in [folders, instances]:
		list.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	var there := instances.size()
	instances = instances.filter(func(name: String) -> bool: return _shown(place.path_join(name), view))
	var count := Vector2i(instances.size(), there - instances.size())
	for name: String in folders:
		var path := place.path_join(name)
		var entry := {"path": path, "name": name, "depth": depth, "folder": true, "version": "", "count": 0}
		var at := result.size()
		result.append(entry)
		var inside := _scan(path, depth + 1, closed, result, view)
		entry.count = inside.x
		count += inside
		# Rien que des instances d'autres joueurs : il n'est pas « vide », il ne se montre pas.
		if inside.x == 0 and inside.y > 0:
			result.resize(at)
		elif closed.has(path):
			result.resize(at + 1)
	for name: String in instances:
		var path := place.path_join(name)
		result.append({"path": path, "name": name_of(path), "depth": depth, "folder": false, "version": version_of(path), "count": 0})
	return count

# Le dossier de toutes les instances, pour l'ouvrir dans l'explorateur ; fait s'il n'y en a pas encore.
static func root_folder() -> String:
	DirAccess.make_dir_recursive_absolute(root)
	return root

# --- Choisir ---

# Dans la version de ce programme ? Alors seulement il ouvre ses mondes et ses réglages.
# "" : jamais les mondes du dossier OrbMeka, sauf si Windows ne laisse pas d'autre choix (alone). Le bureau (0.1.3.9) : jamais aucun.
static func opens_here(path := chosen) -> bool:
	return not Desk.on() and (not on() or (alone if path.is_empty() else version_of(path) == Launcher.current_version() and (path == here or not unsure(path))))

# Une instance d'une autre version : ce programme lit les réglages du dossier OrbMeka, et n'ouvre aucun monde. Vrai : il lit maintenant d'autres
# données, l'écran de départ doit être refait. Impossible (last_error) : rien ne change. passing : seulement en visite (visit).
static func choose(path: String, passing := false) -> bool:
	last_error = ""
	if gone(path) or too_new(path) or (not path.is_empty() and address(path).is_empty()):
		return false
	# Le jeu, lui, ouvre celle où il est lancé, ou rangé.
	if Desk.on() and not shown(path):
		last_error = "« %s » est à un autre joueur : change de joueur d'abord." % name_of(path)
		return false
	var next := path if opens_here(path) else ""
	var moved := next != here
	# Déjà ouverte dans une autre fenêtre : deux programmes écriraient les mêmes mondes, et le dernier effacerait ce que l'autre a fait.
	var before := here
	if moved and not _take(next):
		return false
	if moved:
		if not next.is_empty() and Folders.Files.held(data_of(next, true).path_join("launcher"), Folders.TURN_FILE):
			_stay_in(before)
			last_error = _who(next, BEING_ARRANGED)
			return false
		prepare_folders(data_of(next, true))
		OS.set_environment("APPDATA", home_of(next).replace("/", "\\"))
		_tidy_settings()
	_choose(path, passing)
	return moved

# --- En visite (OrbMeka Bureau 0.3, #451) : un raccourci ouvre son monde là où il est, avec sa propre instance, puis le jeu revient d'où il vient ---

# {} : pas en visite. "back" : l'instance d'où l'on vient ; "id" : le monde à ouvrir en arrivant, enlevé une fois demandé ; "name" : le sien ; "file" : le raccourci.
# Au retour, sans "back" : "file", la ligne à montrer, et "words", ce qu'il y a à dire. Gardé quand l'écran de départ est refait, jamais écrit : arrêté d'un coup, le jeu
# se rouvre là d'où l'on venait.
static var going := {}

# Pourquoi ce programme ne peut pas passer dans cette instance maintenant ; "" : il peut. Rien ne change.
static func why_not_visit(path: String) -> String:
	last_error = ""
	if gone(path) or too_new(path):
		return last_error
	if unsure(path):
		return "La fiche de « %s » est abîmée : « Réparer » d'abord." % name_of(path)
	if path.is_empty() or not opens_here(path):
		return "« %s » est dans la version du jeu %s : OrbMeka Bureau l'ouvre avec elle." % [name_of(path), version_of(path)]
	# Revenir d'où l'on vient, toujours : le jeu a pu être ouvert dans le dossier d'un autre joueur.
	if not shown(path) and path != str(going.get("back", "")):
		return "« %s » est à un autre joueur." % name_of(path)
	if path != here and held(path):
		return last_error
	return _who(path, BEING_ARRANGED) if Folders.Files.held(path.path_join("launcher"), Folders.TURN_FILE) else ""

# Comme choose, mais « choisie » reste celle d'où l'on vient. Faux (last_error) : rien n'a changé. À appeler une fois l'ancien jeu effacé (start_screen.gd : pass_to) :
# « user:// » mène ensuite ailleurs, et rien de lui ne doit plus s'y écrire.
static func visit(path: String) -> bool:
	last_error = why_not_visit(path)
	if last_error.is_empty():
		choose(path, true)
	return last_error.is_empty()

# Y entrer, seul. Deux programmes au même instant se voient l'un l'autre : ils ressortent, et recommencent chacun à son tour.
# launched : ouvert par un launcher.
static func _take(path: String, launched := false) -> bool:
	var before := here
	if path.is_empty():
		_stay_in(path)
		return true
	for time in range(8):
		if held(path, launched):
			return false
		_stay_in(path)
		if not held(path, launched):
			# Rien ne s'y enregistrerait : mieux vaut le savoir avant de jouer.
			if _open_file != null or _can_write(path):
				return true
			_stay_in(before)
			last_error = CLOSED % name_of(path)
			return false
		_stay_in(before)
		OS.delay_msec(randi_range(10, 150))
	return false

# Ce programme lit les données de cette instance ("" : celles du dossier OrbMeka), et y garde un fichier ouvert : aucune autre fenêtre, ni l'explorateur, ne peut la
# renommer, la déplacer ou la jeter. Sinon son lien ne mène plus nulle part, et un monde créé ensuite irait dans un faux dossier à la place du lien.
static var _open_file: FileAccess

static func _stay_in(path: String) -> void:
	Folders.Files.release(_open_file)
	_open_file = null
	here = path
	var data := "" if path.is_empty() else data_of(path, true)
	if not data.is_empty():
		_open_file = Folders.Files.hold(data.path_join("launcher"), Folders.OPEN_FILE)
	_sign_game.call_deferred()

# Le signe d'une partie en cours (0.1.3.10, #313 ; crash_sign.gd), une fois l'instance choisie pour de bon : là où est son launcher. Dans aucune instance, ou avec les
# mondes du dossier OrbMeka : chez « Rapport de plantage », jamais dans OrbMeka. Tant que le joueur n'a pas répondu (waiting), rien ne s'écrit.
static func _sign_game() -> void:
	if not on() or waiting or Desk.on() or bureau_too_new():
		return
	var place := own_settings("crash") if here.is_empty() else data_of(here, true).path_join("launcher")
	CrashSign.follow(place if place.is_absolute_path() and DirAccess.dir_exists_absolute(place) else "")

# Vrai (et last_error) : ouverte dans une autre fenêtre, même sans partie. "" : une autre fenêtre y lance le jeu en ce moment.
# launched : ce programme a été ouvert par un launcher, qui y est encore (0.1.3.4, 0.1.3.5) ou lui garde la place (reserve) : lui peut y être, personne d'autre. Sans
# son numéro (avant la 0.1.3.9), un autre peut y être, pas deux.
static func held(path: String, launched := false) -> bool:
	if not on() or (not path.is_empty() and not is_instance(path)):
		return false
	var folder := data_of(path, true).path_join("launcher")
	if not Folders.Files.held(folder, Folders.OPEN_FILE):
		return false
	var others := _others_in(folder) if launched else []
	if launched and (others.size() < 2 if _launcher_pid <= 0 else others.all(func(file: String) -> bool: return file == "%s-%d.txt" % [Folders.OPEN_FILE, _launcher_pid])):
		return false
	last_error = _who(path, OPEN_ELSEWHERE)
	return true

# Un fichier laissé par un programme arrêté, que Windows empêche d'effacer, ressemble à celui d'une fenêtre ouverte (0.1.3.7, #470) : words seulement si on peut
# écrire là ; sinon, c'est Windows.
static func _who(path: String, words: String) -> String:
	return (words if _can_write(path) else CLOSED) % name_of(path)

const CLOSED := "Windows empêche OrbMeka d'écrire dans « %s » : rien de ce que tu y joues ne s'enregistrerait. Regarde les droits de ce dossier, ou ton antivirus, puis réessaie."

# Écrire, et effacer : les deux.
static func _can_write(path: String) -> bool:
	var folder := data_of(path, true)
	if folder.is_empty():
		return false
	return Folders.Files.can_write(folder.path_join("launcher"))

# Pourquoi un fichier n'a pas pu y être écrit : jamais « place sur le disque ? » quand il en reste (0.1.3.7, #470).
static func _why_not(path: String) -> String:
	if not _can_write(path):
		return "Windows empêche d'y écrire (droits du dossier, ou antivirus)."
	var dir := DirAccess.open(path)
	if dir != null and dir.get_space_left() < 1048576:
		return "il n'y a plus de place sur le disque."
	return "un autre programme s'en sert. Ferme les autres fenêtres d'OrbMeka, puis réessaie."

# Les signes des autres programmes qui y sont.
static func _others_in(folder: String) -> Array:
	return Array(DirAccess.get_files_at(folder)).filter(func(file: String) -> bool:
		var place := folder.path_join(file)
		return Folders.Files.is_sign(file, Folders.OPEN_FILE) and file != Folders.Files._held_name(Folders.OPEN_FILE) and DirAccess.remove_absolute(place) != OK and FileAccess.file_exists(place))

# --- Un seul « Jouer » à la fois (0.1.3.6) ---

# Deux fenêtres lancent le jeu dans la même instance au même instant : la première la tient comme si elle y était, des copies d'avant jusqu'à ce que le jeu
# lancé la tienne lui-même, ou s'arrête. Une version d'avant la 0.1.3.4 ne tient rien : au bout de LAUNCH_MS, la note du retour dit seule qu'elle joue.
const LAUNCH_MS := 60000
static var _kept_file: FileAccess
static var _kept_until := 0

# Faux (last_error) : une autre fenêtre y est, ou y lance le jeu.
static func reserve() -> bool:
	let_go()
	last_error = ""
	# Un autre programme a pu ranger ses mondes autrement depuis (une question restée à l'écran, un long zip) : à regarder à nouveau avant de lancer.
	_arranged = []
	if gone(chosen):
		return false
	# Dedans, ce programme la tient déjà.
	if not on() or (chosen == here and not here.is_empty()):
		return true
	var data := data_of(chosen, true)
	if data.is_empty():
		return false
	for time in range(8):
		if held(chosen):
			return false
		_kept_file = Folders.Files.hold(data.path_join("launcher"), Folders.OPEN_FILE)
		if not held(chosen):
			_kept_until = Time.get_ticks_msec() + LAUNCH_MS
			return true
		let_go()
		OS.delay_msec(randi_range(10, 150))
	return false

static func let_go() -> void:
	Folders.Files.release(_kept_file)
	_kept_file = null

# À chaque image, tant que le jeu lancé joue : la place est à lui dès qu'il y est.
static func hand_over() -> void:
	if _kept_file != null and (Time.get_ticks_msec() > _kept_until or held(chosen)):
		let_go()

const OPEN_ELSEWHERE := "« %s » est encore ouverte dans une autre fenêtre du jeu : la fermer d'abord."

const BEING_ARRANGED := "Les mondes de « %s » sont en train d'être rangés par un autre programme : réessayer dans un instant."

# L'instance où l'on vient d'entrer, avant d'y lire le moindre réglage : rangée par thème (faite avant ce rangement, ou à la main).
static func _tidy_settings() -> void:
	if here.is_empty():
		return
	var folder := data_of(here, true).path_join("parametres")
	var untidy := SettingsFiles.PLACES.keys().filter(func(name: String) -> bool:
		return FileAccess.file_exists(folder.path_join(name)) and not FileAccess.file_exists(folder.path_join(SettingsFiles.PLACES[name])))
	if SettingsFiles.arrange(folder, true) and not untidy.is_empty():
		_tidied("settings", here, here.path_join("parametres"), here.path_join("parametres"))

# Les instances rangées qui ont cette version : [chemins].
static func with_version(version: String) -> Array:
	return scan().filter(func(entry: Dictionary) -> bool: return not entry.folder and entry.version == version).map(func(entry: Dictionary) -> String: return entry.path)

# Les trois listes de mondes d'avant la 0.1.3.4, et le dossier de chacune.
const LISTS := {"worlds.json": "mondes", "mondes-securises.json": "mondes-securises", "mondes-versions.json": "mondes-versions"}

# Combien de mondes, sans rien lire du jeu.
static func count_worlds(path: String) -> int:
	return worlds_in(path).count

# Les mondes d'une instance (0.1.3.4, #441) : {"count", "inside": ceux rangés dans un dossier, "guarded": dans un dossier protégé, "unsure"}. Ceux de ses
# dossiers et ceux de ses listes, une fois chacun (par identifiant) : rangée, à moitié rangée ou abîmée, elle n'est jamais annoncée vide.
# unsure : aucun trouvé, mais il y en a peut-être (liste illisible, dossiers trop profonds, rangement d'un launcher plus récent).
static func worlds_in(path: String) -> Dictionary:
	return worlds_at(path, data_of(path, true))

# data : son adresse courte, donnée par data_of ; ne fait que lire, aussi dans un fil.
static func worlds_at(path: String, data: String) -> Dictionary:
	var result := {"count": 0, "inside": 0, "guarded": 0, "unsure": false}
	if path.is_empty():
		# Le dossier OrbMeka : ses listes, comme toujours.
		for file: String in LISTS:
			var worlds: Variant = _read(common.path_join(file)).get("worlds")
			result.count += worlds.size() if worlds is Array else 0
			result.unsure = result.unsure or (FileAccess.file_exists(common.path_join(file)) and not worlds is Array)
		# Aucune ligne, mais un monde est là : ses listes ont disparu.
		result.unsure = result.count == 0 and (result.unsure or not unlisted([], {}, true).is_empty())
		return result
	# Par son lien : au bout d'une longue adresse, le moteur croirait ses dossiers vides.
	if data.is_empty():
		data = path
	var found := {}
	for file: String in LISTS:
		var rows: Variant = _read(data.path_join(file)).get("worlds")
		result.unsure = result.unsure or (FileAccess.file_exists(data.path_join(file)) and not rows is Array)
		# Les dossiers de ses lignes : un monde abîmé, sans identifiant lisible, n'est pas compté deux fois.
		var listed := {}
		for row: Variant in rows if rows is Array else []:
			# Un simple nom (write_names) : ce monde est compté dans son dossier.
			if row is String:
				result.unsure = true
				continue
			var id := str(row.get("id", "")) if row is Dictionary else ""
			found[id if not id.is_empty() else "%s %d" % [file, found.size()]] = true
			if row is Dictionary:
				listed[str(row.get("folder", id)).to_lower()] = true
		for each: Dictionary in _world_folders(data, LISTS[file], result):
			if not each.id.is_empty():
				found[each.id] = true
			elif not listed.has(each.path.to_lower()):
				found[LISTS[file].path_join(each.path)] = true
	result.count = found.size()
	result.unsure = result.count == 0 and (result.unsure or layout_of(path) > LAYOUT)
	return result

# Les mondes du dossier OrbMeka qui sont là sans que ses listes les donnent (liste disparue, ligne perdue, deux lignes au même identifiant) : leurs noms.
# « Réparer » les y remet. Seulement ceux dont la fiche se lit. listed : ceux que ses listes donnent (Copies.entries), jamais relus : vite, même avec 400
# mondes ; copied : {identifiant: true}, ceux de « Mon jeu » ; first : un seul suffit.
static func unlisted(listed := [], copied := {}, first := false) -> Array:
	var known := {}
	var ids := {}
	for each: Dictionary in listed:
		known[each.folder.get_base_dir().get_file().path_join(each.folder.get_file()).to_lower()] = true
		ids[each.item.id] = true
	var result := []
	for place: String in LISTS.values():
		for name: String in Folders.names_in(common.path_join(place)):
			if name.begins_with(".") or known.has(place.path_join(name).to_lower()):
				continue
			var folder := common.path_join(place).path_join(name)
			var base := _read(folder.path_join(Folders.BASE))
			var id := str(base.get("id", ""))
			if id.is_empty() or (copied.has(id) and not ids.has(id)):
				continue
			# Le même identifiant qu'un autre, et rien que sa fiche : recommencé vide à côté du vrai par une ancienne version du jeu.
			if ids.has(id) and (Folders.names_in(folder) + Folders.names_in(folder, true)).size() == 1:
				continue
			result.append(name if ids.has(id) else str(base.get("nom", name)))
			if first:
				return result
	return result

# Au moins un ? Ses listes le disent presque toujours, sans regarder ses dossiers.
static func has_worlds(path: String) -> bool:
	return LISTS.keys().any(func(file: String) -> bool:
		var rows: Variant = _read(data_of(path).path_join(file)).get("worlds")
		return rows is Array and not rows.is_empty()) or count_worlds(path) > 0

# [{"path", "id": "" s'il ne se lit pas}] ; mondes/ : tous ses dossiers ; à côté, les deux autres listes n'ont que des mondes.
static func _world_folders(data: String, root_name: String, result: Dictionary) -> Array:
	if root_name == Folders.WORLDS:
		var seen := Folders.scan(data)
		var guards := Folders.guards(seen.folders)
		for folder: Dictionary in seen.folders:
			result.unsure = result.unsure or folder.deep
		for world: Dictionary in seen.worlds:
			result.inside += 0 if world.inside.is_empty() else 1
			result.guarded += 1 if Folders.holds(guards, world.inside) else 0
		return seen.worlds.map(func(world: Dictionary) -> Dictionary: return {"path": world.path, "id": str(world.base.get("id", ""))})
	var place := data.path_join(root_name)
	if not DirAccess.dir_exists_absolute(place):
		return []
	return Array(DirAccess.get_directories_at(place)).filter(func(name: String) -> bool:
		return not name.begins_with(".") and FileAccess.file_exists(place.path_join(name).path_join(Folders.BASE))).map(func(name: String) -> Dictionary:
			return {"path": name, "id": str(_read(place.path_join(name).path_join(Folders.BASE)).get("id", ""))})

# --- Les mondes, là où une version du jeu les cherche (0.1.3.4, #441) ---

# Ses mondes vont dans de vrais dossiers : noté avant d'en mettre un (Folders.once), même si le jeu ne l'a encore jamais ouverte. Sinon une version plus
# ancienne serait lancée dessus sans les remettre dans ses listes.
static func mark(path: String) -> void:
	if not path.is_empty() and Folders.knows(version_of(path)) and not too_new(path):
		var data := data_of(path, true)
		if not data.is_empty() and not Folders.once(data):
			Folders.set_property(data, "", {})

# Ce qui vient d'être rangé, pour ne pas tout relire juste après : [chemin, version].
static var _arranged := []

# Rien à ranger avant de lancer cette version ? Le dossier OrbMeka ne change jamais.
static func worlds_settled(path: String, version: String) -> bool:
	if path.is_empty():
		return true
	var index := index_of(path)
	if index.is_empty():
		return false
	var data := index.get_base_dir()
	if Folders.knows(version):
		return not Folders.unsettled(data) and Folders.copies_ready(data, version)
	return not Folders.once(data) or load(ARRANGER).settled(data, version)

# Range les mondes de cette instance pour cette version ; long : dans un fil. Faux (last_error) : rien n'est perdu, le suivant reprend.
static func arrange_worlds(path: String, version: String) -> bool:
	last_error = ""
	_arranged = []
	if path.is_empty():
		return true
	if too_new(path):
		return false
	var index := index_of(path)
	if index.is_empty():
		return false
	var arranger: GDScript = load(ARRANGER)
	# Dans des dossiers, ou de retour dans les listes pour une ancienne version : seul le premier est noté.
	var before: Array = load(RULES).pending_in(path).filter(func(each: Dictionary) -> bool: return each.rule in ["worlds", "copies"]) if Folders.knows(version) else []
	if not arranger.arrange(index.get_base_dir(), version):
		last_error = arranger.last_error
		return false
	for each: Dictionary in before:
		_tidied(each.rule, path, each.from, each.to)
	_arranged = [path, version]
	return true

# Jamais une version sur des mondes rangés pour une autre : elle les croirait partis, ou les recommencerait vides. Normalement déjà fait, dans un fil
# (launcher_page.gd). Faux : last_error.
static func _ready_for(path: String, version: String) -> bool:
	var done := _arranged == [path, version]
	_arranged = []
	return done or worlds_settled(path, version) or arrange_worlds(path, version)

static func _choose(path: String, passing := false) -> void:
	chosen = path
	if not path.is_empty():
		_settle_versions(path)
	_note_return()
	if not path.is_empty() and launcher_of(path) < DESK and not busy(path, false):
		_note(path, {LAUNCHER_KEY: DESK})
	if not passing:
		_keep({"choisie": path.trim_prefix(root + "/")})

# Le launcher est celui de l'instance choisie : sa note du retour et sa bibliothèque, ses versions du jeu.
static func _note_return() -> void:
	Launcher.notes = "" if chosen.is_empty() else data_of(chosen, true).path_join("launcher")
	Launcher.home = "" if chosen.is_empty() else versions_of(chosen)

# Les effets préparés par la carte graphique (shader_cache) : ceux du dossier OrbMeka, partagés par un lien. Rien à refaire ni à garder en
# double, et surtout : un départ sans aucun effet préparé arrête parfois le moteur d'un coup (mesuré, instances ou pas, 0.1.2.6 comprise).
# Le moteur crée ces dossiers une seule fois, à son départ : ils doivent exister avant que ce programme ne change de données.
static func prepare_folders(data: String) -> void:
	if not on() or data.is_empty():
		return
	var shared := common.path_join("shader_cache")
	var place := data.path_join("shader_cache")
	if data != common and (not DirAccess.dir_exists_absolute(place) or DirAccess.get_directories_at(place).is_empty()):
		DirAccess.make_dir_recursive_absolute(shared)
		DirAccess.make_dir_recursive_absolute(data)
		# Seulement un dossier vide, ou un lien qui ne mène plus nulle part.
		DirAccess.remove_absolute(place)
		_link(place, shared)
	# Le bureau ne change jamais de données, et ses effets à lui ne servent pas au jeu.
	if not Desk.on():
		_make_same_folders(OS.get_user_data_dir().path_join("shader_cache"), data.path_join("shader_cache"))
	DirAccess.make_dir_recursive_absolute(data.path_join("vulkan"))

static func _make_same_folders(from: String, to: String) -> void:
	DirAccess.make_dir_recursive_absolute(to)
	if DirAccess.dir_exists_absolute(from):
		for name in DirAccess.get_directories_at(from):
			_make_same_folders(from.path_join(name), to.path_join(name))

# Ce que vaut APPDATA pour une instance.
static func home_of(path: String) -> String:
	return data_of(path, true).trim_suffix("/" + TAIL)

# Le lien par où le jeu ouvre une instance ; "" en cas d'échec. Le nom de son dossier vient du chemin : il mène toujours au même endroit.
static func address(path: String) -> String:
	var link := _link_of(path)
	if link.is_empty():
		last_error = "OrbMeka ne sait pas où sont tes données : ferme-le, puis rouvre-le."
		return ""
	if _leads(link):
		return link
	# Un autre programme qui démarre au même instant peut enlever ce dossier encore vide (_sweep) : refait.
	for time in range(3):
		DirAccess.make_dir_recursive_absolute(link.get_base_dir())
		# Reste d'une instance partie ailleurs : seul le lien est enlevé (jamais ce qu'il y a derrière).
		DirAccess.remove_absolute(link)
		if not _set_aside(link, path):
			last_error = "Une sauvegarde remise en place a laissé un double de « %s », et il est ouvert : ferme toutes les fenêtres d'OrbMeka, puis rouvre-le." % name_of(path)
			return ""
		_link(link, path)
		if _leads(link):
			return link
	last_error = "Windows n'a pas pu préparer « %s » : le disque de tes données accepte-t-il les liens ?" % name_of(path)
	return ""

# "" sans adresse de données (un bureau refusé) : une adresse vide voudrait dire le dossier du programme.
static func _link_of(path: String) -> String:
	return "" if not on() else common.path_join("launcher").path_join(LINKS).path_join(path.md5_text().left(8)).path_join(TAIL)

# Ce lien mène à une instance encore là. Sa fiche peut ne pas se lire à cet instant (un antivirus) : le dossier au bout suffit, car couper le lien empêcherait le jeu qui
# y joue d'enregistrer. Ouvert pour le savoir : d'un lien qui ne mène plus nulle part, dir_exists_absolute dit quand même qu'il est là (essayé).
static func _leads(link: String) -> bool:
	return _is_link(link) and (is_instance(link) or DirAccess.open(link) != null)

static func _is_link(path: String) -> bool:
	var dir := DirAccess.open(path.get_base_dir()) if DirAccess.dir_exists_absolute(path.get_base_dir()) else null
	return dir != null and dir.is_link(path.get_file())

# Un vrai dossier à la place d'un lien. Sans fiche : la 0.1.3.3 pouvait y créer un monde, avec deux fenêtres ouvertes. Avec : la copie entière d'une instance,
# laissée par une sauvegarde remise en place (l'explorateur copie ce qu'il y a derrière les liens) ; les versions 0.1.3.3 à 0.1.3.5 y jouaient alors, sans le
# dire. Jamais effacé : ses mondes ont quelque chose de plus que l'instance, il devient une instance à côté ; sinon, mis où le joueur peut le retrouver.
# Toujours dit sur la page Instances. path : son instance, si on la connaît. Faux : un programme s'en sert, rien n'a bougé.
const ASIDE := BUREAU + "/" + SAVES + "/avant-reparation"
const FOUND := "retrouvée"
# Ceux qui n'ont pas pu bouger, et quand : pas réessayés (ni comparés) à chaque ligne de la page.
static var _stuck := {}
static var _brought := false

static func _set_aside(link: String, path := "") -> bool:
	if not DirAccess.dir_exists_absolute(link):
		return true
	if _is_link(link) or Time.get_ticks_msec() - int(_stuck.get(link, -5000)) < 5000:
		return false
	var whole := is_instance(link)
	if whole and path.is_empty():
		path = _doubled(link)
	var more := whole and _has_more(LISTS.values().map(func(name: String) -> Array: return [link.path_join(name), "" if path.is_empty() else path.path_join(name)]) +
		[Folders.COPIES, Folders.OLD_COPIES].map(func(name: String) -> Array: return [link.path_join(name), "" if path.is_empty() else Folders.copies_root(path)]))
	var name := FOUND.capitalize() if path.is_empty() else "%s (%s)" % [name_of(path).left(MAX_NAME - FOUND.length() - 3).strip_edges(), FOUND]
	var kept := _free_name(root.path_join(name) if more else common.get_base_dir().path_join(ASIDE).path_join(Time.get_datetime_string_from_system().replace(":", "-")))
	DirAccess.make_dir_recursive_absolute(kept.get_base_dir())
	# Jamais deux « Mon jeu ».
	if (more and not _unmark(link)) or DirAccess.rename_absolute(link, kept) != OK:
		_stuck[link] = Time.get_ticks_msec()
		return false
	_stuck.erase(link)
	if more:
		_brought = true
		tell("Une sauvegarde remise en place avait laissé un double caché%s%s. Il est maintenant ici : « %s ». %s" % ["" if path.is_empty() else " de « %s »" % name_of(path),
			", trop long à comparer tout de suite" if _unsure else (", avec des mondes dedans" if path.is_empty() else ", et ses mondes ne sont pas tout à fait les mêmes"), kept.get_file(),
			"Regarde s'il faut le garder." if path.is_empty() else "Compare les deux, et garde la bonne."])
	elif whole:
		tell("Une sauvegarde remise en place avait laissé un double%s, sans rien de plus. Rien n'est effacé : il est dans « %s »." % ["" if path.is_empty() else " de « %s »" % name_of(path), kept.trim_prefix(common.get_base_dir() + "/")])
	else:
		tell("Des mondes enregistrés au mauvais endroit par une ancienne version du jeu ont été retrouvés. Rien n'est effacé : ils sont dans « %s »." % kept.trim_prefix(common.get_base_dir() + "/"))
	return true

# À dire une fois (news), après ce qui attend déjà.
static func tell(text: String) -> void:
	news = "\n".join([news, text]).strip_edges()

static func _free_name(place: String) -> String:
	var to := place
	var number := 1
	while DirAccess.dir_exists_absolute(to) or FileAccess.file_exists(to):
		number += 1
		to = "%s (%d)" % [place, number]
	return to

# L'instance dont ce dossier est le double : son lien serait là ; ou faite au même instant, renommée ou rangée ailleurs depuis. "" : aucune.
static func _doubled(link: String) -> String:
	var all := _all()
	var same := all.filter(func(path: String) -> bool: return _link_of(path) == link)
	var made := str(_read_note(link).get("creation", ""))
	if same.is_empty() and not made.is_empty():
		same = all.filter(func(path: String) -> bool: return str(_read_note(path).get("creation", "")) == made)
	return "" if same.is_empty() else same[0]

# Un fichier de plus, ou pas pareil, dans l'un de ces dossiers que dans son autre : [[dossier, l'autre ("" : aucun)]…]. Même taille et même date : le même
# (l'explorateur garde la date de ce qu'il copie). Sinon, lu des deux côtés, sur plusieurs fils (0.1.3.7, #470 : 2 100 zones figeaient l'écran 17 s), compare_ms au
# plus. Un doute compte comme quelque chose de plus : les deux sont gardés (_unsure : pas eu le temps, ou illisible).
static var compare_ms := 2500
static var _unsure := false

static func _has_more(places: Array) -> bool:
	_unsure = false
	var pairs := []
	if places.any(func(place: Array) -> bool: return DirAccess.dir_exists_absolute(place[0]) and _gather(place[0], place[1], pairs)):
		return true
	if pairs.is_empty():
		return false
	var until := Time.get_ticks_msec() + compare_ms
	# Chaque fil écrit seulement dans sa case : 0 pas regardé, 1 pareil, 2 pas pareil.
	var seen := []
	seen.resize(pairs.size())
	seen.fill(0)
	var stop := [false]
	var task := WorkerThreadPool.add_group_task(func(index: int) -> void:
		if stop[0] or Time.get_ticks_msec() > until:
			return
		var print := FileAccess.get_md5(pairs[index][0])
		var other := FileAccess.get_md5(pairs[index][1])
		if not print.is_empty() and not other.is_empty():
			seen[index] = 1 if print == other else 2
			if print != other:
				stop[0] = true
	, pairs.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(task)
	_unsure = not 2 in seen and 0 in seen
	return _unsure or 2 in seen

# Vrai : quelque chose de plus, vu sans rien ouvrir. pairs : ce qu'il reste à lire.
static func _gather(from: String, to: String, pairs: Array) -> bool:
	var dir := DirAccess.open(from)
	if dir == null:
		# Là, mais trop profond ou interdit : on ne sait pas.
		_unsure = true
		return true
	dir.include_hidden = true
	for name in dir.get_files():
		var file := from.path_join(name)
		var other := to.path_join(name)
		if to.is_empty() or not FileAccess.file_exists(other) or FileAccess.get_size(file) != FileAccess.get_size(other):
			return true
		var date := FileAccess.get_modified_time(file)
		if date == 0 or date != FileAccess.get_modified_time(other):
			pairs.append([file, other])
	return Array(dir.get_directories()).any(func(name: String) -> bool: return not dir.is_link(name) and _gather(from.path_join(name), "" if to.is_empty() else to.path_join(name), pairs))

# Le contenu même : ce qui est pareil peut être effacé (_remove_version_in). Illisible : pas pareil.
static func _same_file(file: String, other: String) -> bool:
	if not FileAccess.file_exists(other) or FileAccess.get_size(file) != FileAccess.get_size(other):
		return false
	var print := FileAccess.get_md5(file)
	return not print.is_empty() and print == FileAccess.get_md5(other)

static func _unmark(path: String) -> bool:
	if not _is_marked(path):
		return true
	var note := _note_to_write(path)
	note.erase(MINE_KEY)
	return not note.is_empty() and _write(path.path_join(NOTE), note)

# Les liens des instances parties ailleurs s'en vont, avec leurs dossiers vides ; jamais ce qu'il y a derrière un lien.
static func _sweep() -> void:
	var place := common.path_join("launcher").path_join(LINKS)
	if not on() or not DirAccess.dir_exists_absolute(place):
		return
	for name in DirAccess.get_directories_at(place):
		var path := place.path_join(name).path_join(TAIL)
		if _leads(path):
			continue
		DirAccess.remove_absolute(path)
		if DirAccess.dir_exists_absolute(path) and not (DirAccess.get_directories_at(path).is_empty() and DirAccess.get_files_at(path).is_empty()):
			_set_aside(path)
		while path != place:
			DirAccess.remove_absolute(path)
			path = path.get_base_dir()

# Une jonction de Windows, sans droits d'administrateur. Les chemins passent par des variables : un & ou un % dans un nom de dossier
# n'est jamais lu comme une commande.
static func _link(link: String, path: String) -> void:
	if not OS.has_feature("windows"):
		var dir := DirAccess.open(link.get_base_dir())
		if dir != null:
			dir.create_link(path, link)
		return
	OS.set_environment("ORBMEKA_LIEN", "\"%s\"" % link.replace("/", "\\"))
	OS.set_environment("ORBMEKA_BUT", "\"%s\"" % path.replace("/", "\\"))
	OS.execute("cmd.exe", ["/d", "/v:on", "/c", "mklink /J !ORBMEKA_LIEN! !ORBMEKA_BUT!"])
	OS.unset_environment("ORBMEKA_LIEN")
	OS.unset_environment("ORBMEKA_BUT")

# Lance une version dans l'instance choisie ; renvoie son numéro de processus, ou -1.
# engine : options du moteur, pour les essais (sans fenêtre).
static func launch(version: String, engine: Array = []) -> int:
	if not on():
		return Launcher.launch(version, engine)
	last_error = ""
	if gone(chosen):
		return -1
	if not chosen.is_empty() and Folders.Files.held(data_of(chosen, true).path_join("launcher"), Folders.TURN_FILE):
		last_error = _who(chosen, BEING_ARRANGED)
		return -1
	if not _ready_for(chosen, version):
		return -1
	var home := home_of(chosen)
	if home.is_empty():
		return -1
	if not chosen.is_empty():
		prepare_folders(data_of(chosen, true))
	var before := OS.get_environment("APPDATA")
	OS.set_environment(GIVEN_COMMON, common)
	OS.set_environment(GIVEN_INSTANCE, chosen)
	OS.set_environment(GIVEN_LAUNCHER, "%d %s" % [OS.get_process_id(), version])
	OS.set_environment("APPDATA", home.replace("/", "\\"))
	var pid := Launcher.launch(version, engine + ["--", PLAY])
	OS.set_environment("APPDATA", before)
	OS.unset_environment(GIVEN_COMMON)
	OS.unset_environment(GIVEN_INSTANCE)
	OS.unset_environment(GIVEN_LAUNCHER)
	# Une version plus récente : son panneau d'attention a déjà prévenu, et tout vient d'être sauvegardé (launcher_page.gd : _ask_backup, _zip_first).
	if pid > 0 and Launcher.older(Launcher.current_version(), version):
		note_warned(version)
	return pid

# --- Créer, renommer, ranger, supprimer ---

const RESERVED := "^(?i)(con|prn|aux|nul|com\\d|lpt\\d)(\\..*)?$"

# Un nom de dossier que Windows accepte, ou "" (last_error).
static func clean(raw: String) -> String:
	last_error = ""
	var name := raw.strip_edges()
	if name.is_empty() or name.length() > MAX_NAME:
		last_error = "Le nom a de 1 à %d lettres." % MAX_NAME
	elif not name.is_valid_filename() or name.begins_with(".") or name.ends_with(".") or RegEx.create_from_string(RESERVED).search(name) != null:
		last_error = "Ce nom ne va pas pour un dossier : pas de : / \\ ? * \" | % < >, ni de point au début ou à la fin."
	return name if last_error.is_empty() else ""

# Un dossier où il n'y a que des instances d'autres joueurs ne se montre pas non plus (_scan).
static func _hidden(path: String) -> bool:
	var view := Players.view()
	if view.is_empty() or is_instance(path) or not DirAccess.dir_exists_absolute(path):
		return not _shown(path, view)
	var inside := _scan(path, 0, {}, [], view)
	return inside.x == 0 and inside.y > 0

# Vrai si ce chemin est libre et pas trop long.
static func _free(path: String) -> bool:
	if DirAccess.dir_exists_absolute(path) or FileAccess.file_exists(path):
		last_error = ("« %s » existe déjà ici." if not _hidden(path) else "« %s » existe déjà ici, chez un autre joueur : prends un autre nom.") % path.get_file()
	elif Folders.wide(path) > MOST:
		last_error = "Trop de dossiers les uns dans les autres : raccourcir un nom."
	return last_error.is_empty()

static func create_folder(parent: String, raw: String) -> String:
	var name := clean(raw)
	var path := (root if parent.is_empty() else parent).path_join(name)
	if name.is_empty() or not _free(path):
		return ""
	if DirAccess.make_dir_recursive_absolute(path) != OK:
		last_error = "Impossible de créer ce dossier."
		return ""
	return path

# D'où copier les réglages d'une nouvelle instance (demande de l'utilisateur) : de nulle part, ils seront neufs.
const FRESH := "neufs"

# Le dossier OrbMeka, les instances (celles que ce launcher sait lire), puis des réglages neufs : [{"path", "name"}].
static func settings_sources() -> Array:
	return [{"path": "", "name": MAIN}] + scan().filter(func(entry: Dictionary) -> bool: return not entry.folder and not too_new(entry.path)).map(func(entry: Dictionary) -> Dictionary:
		return {"path": entry.path, "name": entry.name}) + [{"path": FRESH, "name": "Réglages neufs"}]

# Une nouvelle instance, avec une copie des réglages choisis (jamais les mondes : world_copies.gd copie ceux choisis).
static func create(parent: String, raw: String, version: String, settings_from := chosen) -> String:
	var name := clean(raw)
	if name.is_empty() or (settings_from != FRESH and gone(settings_from)):
		return ""
	if not Launcher.valid_version(version):
		last_error = "Numéro de version refusé."
		return ""
	# Son nom seul (0.1.3.5, choix de l'utilisateur ; avant : « nom - version ») : elle peut avoir plusieurs versions du jeu.
	var path := (root if parent.is_empty() else parent).path_join(name)
	if not _free(path):
		return ""
	if not _write(path.path_join(NOTE), {"version": version, "creation": Time.get_datetime_string_from_system(), "rangement": LAYOUT, LAUNCHER_KEY: DESK, OLD_KEY: not Launcher.knows_its_place(version)}.merged(_whose(Players.view()))):
		last_error = "Impossible de créer l'instance : " + Folders.Files.why_not(path)
		return ""
	if address(path).is_empty():
		# Rien n'a encore été mis dedans : elle s'en va, vide.
		DirAccess.remove_absolute(path.path_join(NOTE))
		DirAccess.remove_absolute(path)
		return ""
	mark(path)
	if settings_from == FRESH:
		return path
	var settings := data_of(settings_from, true).path_join("parametres")
	last_error = ""
	var to := data_of(path, true).path_join("parametres")
	DirAccess.make_dir_recursive_absolute(to)
	# Un réglage tenu un instant par un autre programme : redemandé, au lieu de manquer ici (0.1.3.10, #484). L'original, lui, ne bouge jamais.
	for time in range(Folders.Files.TRIES):
		# Toutes les personnes de « Mes réglages » suivent (0.1.4.1, #460) ; une version du jeu d'avant ne voit que la première.
		if SettingsFiles.copy(settings, to, SettingsFiles.knows(version)) != null and SettingsFiles.People.copy_all(settings, to):
			break
		OS.delay_msec(Folders.Files.PAUSE)
	return path

# Le dossier change de place ou de nom ; ce qui est choisi ou ouvert dedans suit. Renvoie le nouveau chemin, ou "".
static func _move(path: String, to: String) -> String:
	last_error = ""
	if path == to:
		return path
	# Seulement des majuscules : Windows y voit le même dossier.
	if path.to_lower() != to.to_lower() and not _free(to):
		return ""
	if not _short_enough(path, to):
		last_error = "Trop de dossiers les uns dans les autres : raccourcir un nom."
		return ""
	if busy(path):
		return ""
	var inside := not here.is_empty() and (here == path or here.begins_with(path + "/"))
	if inside:
		Folders.Files.release(_open_file)
		# Il revient avec _stay_in.
		CrashSign.finish()
	if DirAccess.rename_absolute(path, to) != OK:
		if inside:
			_stay_in(here)
		last_error = "« %s » est utilisé par un autre programme : fermer le jeu ou l'explorateur, puis réessayer." % path.get_file()
		if (home_of_program() + "/").begins_with(path + "/"):
			last_error = "OrbMeka est ouvert depuis « %s » : le fermer, puis l'ouvrir d'ailleurs pour la renommer ou la déplacer." % path.get_file()
		return ""
	var follows := func(place: String) -> String: return to + place.trim_prefix(path) if place == path or place.begins_with(path + "/") else place
	var next: String = follows.call(chosen)
	var now: String = follows.call(here)
	var mine := root.path_join(str(_read(root.path_join(CHOICE)).get("mon_jeu", "")))
	if now != here:
		if address(now).is_empty():
			DirAccess.rename_absolute(to, path)
			_stay_in(here)
			return ""
		_stay_in(now)
		OS.set_environment("APPDATA", home_of(here).replace("/", "\\"))
	if next != chosen:
		_choose(next)
	if follows.call(mine) != mine:
		_keep({"mon_jeu": follows.call(mine).trim_prefix(root + "/")})
	Players.follow(path.trim_prefix(root + "/"), to.trim_prefix(root + "/"))
	_sweep()
	return to

# Un dossier rangé plus profond emmène ses instances : aucune ne doit devenir invisible.
static func _short_enough(path: String, to: String) -> bool:
	if is_instance(path):
		return Folders.wide(to) <= MOST
	var inside := []
	_scan(path, 0, {}, inside)
	return Folders.wide(to) <= MOST and inside.all(func(entry: Dictionary) -> bool: return Folders.wide(to + entry.path.trim_prefix(path)) <= MOST)

static func rename(path: String, raw: String) -> String:
	return arrange(path, raw, path.get_base_dir())

# Vrai (et last_error) : rangée par une version plus récente, ou un dossier qui en contient une ; elle a pu noter son adresse.
static func _newer_inside(path: String) -> bool:
	var inside := []
	if not is_instance(path):
		_scan(path, 0, {}, inside)
	return too_new(path) or inside.any(func(entry: Dictionary) -> bool: return not entry.folder and too_new(entry.path))

# parent : "" pour tout en haut.
static func move_to(path: String, parent: String) -> String:
	return arrange(path, name_of(path), parent)

# Nom et place d'un coup : tout change, ou rien. Un nom qui n'a pas changé reste tel quel, même plus long que MAX_NAME (fait dans
# l'explorateur, la question n'en montre que le début).
static func arrange(path: String, raw: String, parent: String) -> String:
	last_error = ""
	if _newer_inside(path):
		return ""
	var to := root if parent.is_empty() else parent
	if path.is_empty() or to == path or to.begins_with(path + "/") or is_instance(to):
		last_error = "Impossible de ranger un dossier dans lui-même."
		return ""
	var name := path.get_file()
	if raw.strip_edges() != name_of(path) and raw.strip_edges() != name_of(path).left(MAX_NAME).strip_edges():
		name = clean(raw)
		if name.is_empty():
			return ""
	return _move(path, to.path_join(name))

# Une autre version pour cette instance ; un ancien nom de dossier perd sa version, s'il peut (instance.json dit toujours la vraie). Son chemin, ou "".
# Ses mondes (0.1.3.4) : remis dans les listes avant, pour une version qui ne connaît que ça ; dans de vrais dossiers après (arrange_worlds,
# demandé par launcher_page.gd ; sinon le jeu le fait en s'ouvrant).
static func set_version(path: String, version: String) -> String:
	last_error = ""
	if not is_instance(path) or not Launcher.valid_version(version) or too_new(path):
		return ""
	if (not Folders.knows(version) and not _ready_for(path, version)) or busy(path):
		return ""
	var name := name_of(path)
	# Ses réglages aussi, rangés comme cette version les cherche.
	var settings := data_of(path, true).path_join("parametres")
	var before := SettingsFiles.knows(version_of(path))
	if not _arrange_settings(settings, SettingsFiles.knows(version)):
		last_error = "Les réglages de cette instance n'ont pas pu être rangés : " + _why_not(path)
		return ""
	if not _write_version(path, version):
		var why := last_error
		SettingsFiles.arrange(settings, before)
		last_error = why
		return ""
	var moved := _move(path, path.get_base_dir().path_join(name))
	last_error = ""
	return moved if not moved.is_empty() else path

# Deux fenêtres qui font passer « Mon jeu » à leur version au même instant (0.1.3.7, #470) : l'une enlève un ancien fichier que l'autre allait copier. Recommencé,
# il est déjà à sa place.
static func _arrange_settings(folder: String, tidy: bool) -> bool:
	for time in range(Folders.Files.TRIES):
		if SettingsFiles.arrange(folder, tidy):
			return true
		OS.delay_msec(randi_range(1, 3) * Folders.Files.PAUSE)
	return false

# Pareil : à deux, l'un prend le brouillon de l'autre, et aucun des deux n'arrive au bout.
static func _write_version(path: String, version: String) -> bool:
	for time in range(Folders.Files.TRIES):
		if time > 0:
			OS.delay_msec(randi_range(1, 5) * Folders.Files.PAUSE)
			# L'autre fenêtre l'a fait.
			if version_of(path) == version:
				return true
		last_error = ""
		var note := _note_to_write(path)
		if note.is_empty():
			continue
		# Déjà dans une ancienne version : elle garde le droit d'y revenir.
		note[OLD_KEY] = allows_old(path)
		note.version = version
		if _write(path.path_join(NOTE), note):
			return true
	if last_error.is_empty():
		last_error = "La fiche de cette instance n'a pas pu être écrite : " + _why_not(path)
	return false

const INSIDE := "Tu es dans cette instance, tu ne peux pas la supprimer."

# Ses versions du jeu, effacées pour de bon (elles se retéléchargent) : seulement les dossiers au nom de version, et les fichiers posés directement
# dedans. Ce que le joueur aurait mis à côté va à la Poubelle avec l'instance. Faux : l'une est encore ouverte, Windows refuse d'effacer son programme.
static func _remove_versions(path: String) -> bool:
	var data := data_of(path, true)
	return not data.is_empty() and _remove_versions_in(data)

static func _remove_versions_in(data: String) -> bool:
	for place: String in ALL_VERSIONS.map(func(name: String) -> String: return data.path_join(name)).filter(DirAccess.dir_exists_absolute):
		_put_back(place)
		for name in [] if _is_link(place) else Array(DirAccess.get_directories_at(place)):
			if Launcher.valid_version(name.trim_suffix(Launcher.DRAFT_SUFFIX)) and not _remove_version_in(place.path_join(name)):
				return false
		DirAccess.remove_absolute(place)
	return true

# Encore ouverte : rien ne bouge (_apart). double : la même, ailleurs ; seulement ce qui y est aussi, et pareil, s'en va : un fichier du joueur reste.
static func _remove_version_in(folder: String, double := "") -> bool:
	if _is_link(folder):
		return DirAccess.remove_absolute(folder) == OK
	if not DirAccess.dir_exists_absolute(folder):
		return true
	var aside := _apart(folder)
	if aside.is_empty():
		return false
	var program := Launcher._program_in(aside)
	if not program.is_empty() and DirAccess.remove_absolute(program) != OK:
		DirAccess.rename_absolute(aside, folder)
		return false
	for file in DirAccess.get_files_at(aside):
		if double.is_empty() or _same_file(aside.path_join(file), double.path_join(file)):
			DirAccess.remove_absolute(aside.path_join(file))
	# Ce que le joueur y avait rangé reste, sous le même nom qu'avant.
	if DirAccess.remove_absolute(aside) != OK:
		DirAccess.rename_absolute(aside, folder)
	return true

# À la Poubelle (0.1.3.6, #444 ; avant : la corbeille de Windows), jamais effacée pour de bon ici, sauf ses versions du jeu : elles se retéléchargent. Le
# dossier OrbMeka et celle où l'on est restent. Refusée, elle garde tout (0.1.3.7, #470 ; avant, ses versions du jeu étaient déjà effacées).
static func trash(path: String) -> bool:
	last_error = ""
	if not is_instance(path) or not path.begins_with(root + "/"):
		return false
	if path == chosen:
		last_error = INSIDE
		return false
	if held(path) or too_new(path):
		return false
	if bureau_too_new():
		last_error = BUREAU_TOO_NEW
		return false
	var name := name_of(path)
	var bin: GDScript = load(TRASH) if ResourceLoader.exists(TRASH) else null
	if bin == null or not bin.put_instance(path, _lighten):
		last_error = "« %s » n'a pas pu aller à la Poubelle : %s" % [name, bin.last_error if bin != null else "elle manque dans cette version du jeu."]
	elif path == _noted_mine():
		# Une autre qui prendrait son nom n'est pas elle.
		_keep({"mon_jeu": ""})
		var view := Players.view()
		if not view.is_empty():
			Players.note_places(view.now, {"mon_jeu": ""})
	_sweep()
	return last_error.is_empty()

# Arrivée dans la Poubelle : ses versions du jeu, et le lien vers les effets du dossier OrbMeka (le lien seul ; refait s'il le faut, prepare_folders). Raté, ils y
# restent avec elle, sans gravité.
static func _lighten(there: String) -> void:
	DirAccess.remove_absolute(there.path_join("shader_cache"))
	_remove_versions_in(there)

# --- « Mon jeu », l'instance par défaut (0.1.3.6, #448) ---

# Celle notée ici, même si sa fiche est abîmée, tenue ou refaite sans sa marque ; sinon celle qui est marquée (plusieurs, dossier copié dans l'explorateur : la
# dernière jouée). "" : aucune. Jamais une deuxième « Mon jeu », vide, à côté de la vraie.
# Plusieurs joueurs (0.3, #271) : chacun a la sienne, marquée pareil ; seulement celle du joueur choisi. La note de CHOICE est toujours la sienne : le jeu et les
# bureaux 0.1 et 0.2, qui ne connaissent pas les joueurs, s'y fient.
static func default_instance() -> String:
	if not on():
		return ""
	var view := Players.view()
	var noted := _noted_his(view)
	if not noted.is_empty() and _still_mine(noted):
		return noted
	# Rangée par une version future : aucune copie faite dans l'explorateur ne prend sa place (mine_newer le dit).
	if not noted.is_empty() and layout_of(noted) > LAYOUT:
		return ""
	var all := _all().filter(_own.bind(view))
	var found := all.filter(_is_marked)
	if found.is_empty():
		# Plus rien ne la désigne : les deux fiches abîmées ensemble, ou elle a été renommée avec la sienne abîmée. Jamais une autre instance à la fiche abîmée :
		# « Mon jeu » a toujours de vrais dossiers pour ses mondes, et sa marque est écrite avant « rangement » et « version ».
		var lost := all.filter(func(path: String) -> bool:
			var note := _read_note(path)
			return _read(path.path_join(NOTE)).is_empty() and Folders.once(path) and not note.has("rangement") and not note.has("version"))
		if root.path_join(MINE) in lost:
			return root.path_join(MINE)
		# Renommée : déjà ouverte un jour, jamais sous ce nom (son lien y serait).
		lost = lost.filter(func(path: String) -> bool: return _was_opened(path) and not _is_link(_link_of(path)))
		return lost[0] if lost.size() == 1 and not noted.is_empty() else ""
	var order := {}
	for path: String in found if found.size() > 1 else []:
		order[path] = [-_last_played(path), 0 if _was_opened(path) else 1, str(_read_note(path).get("creation", "")), path]
	found.sort_custom(func(a: String, b: String) -> bool: return order[a] < order[b])
	return found[0]

# Quand ses mondes ont changé en dernier ; l'explorateur garde les dates des fichiers qu'il copie.
# Le jour où l'instance a été créée, en secondes ; 0 : inconnu (les anciennes versions du jeu, une fiche abîmée ou retouchée).
static func made_at(path: String) -> int:
	var made := "" if path.is_empty() else str(_read_note(path).get("creation", ""))
	# Écrit à l'heure de ce PC.
	return maxi(0, int(Time.get_unix_time_from_datetime_string(made)) - int(Time.get_time_zone_from_system().bias) * 60) if _whole_date.search(made) != null else 0

static var _whole_date := RegEx.create_from_string("^\\d{4}-\\d{2}-\\d{2}T\\d{2}:\\d{2}:\\d{2}$")

static func _last_played(path: String) -> int:
	var last := 0
	for place: String in LISTS.values():
		for world: Dictionary in _world_folders(path, place, {"count": 0, "inside": 0, "guarded": 0, "unsure": false}):
			for file: String in [Folders.BASE] + Folders.SIGNS:
				last = maxi(last, FileAccess.get_modified_time(path.path_join(place).path_join(world.path).path_join(file)))
	return last

# Le même dossier qu'à sa dernière ouverture, même renommé ou rangé ailleurs : dans une copie, l'explorateur remplace ce lien par un vrai dossier.
static func _was_opened(path: String) -> bool:
	return _is_link(path.path_join("shader_cache"))

const MOVED := "n'est plus à sa place"

# « Mon jeu » n'est plus là où elle était notée : dit une fois, sur la page Instances (0.1.3.6). Rien si elle a seulement été renommée ou rangée ailleurs : c'est
# bien elle qui s'ouvre. fresh : une neuve la remplace.
static func _tell_moved(noted: String, path: String, fresh: bool) -> void:
	var name := noted.get_file()
	if fresh and (is_instance(root) or Folders.once(root)):
		tell("« %s » %s : ce qu'elle contenait est posé directement dans le dossier des instances (dans OrbMeka Bureau, page Instances, bouton du haut). Une nouvelle, vide, la remplace. Pour retrouver tes mondes : fais là un nouveau dossier, et mets-y « instance.json », « launcher », « parametres », « copie-des-mondes » et tout ce qui commence par « mondes »." % [name, MOVED])
	elif fresh:
		tell("« %s » %s : déplacée ou effacée dans l'explorateur ? Une nouvelle, vide, la remplace. Tes mondes sont restés dans son dossier, là où tu l'as mis (ou dans la Poubelle d'OrbMeka, ou dans la corbeille de Windows) : remets-le dans le dossier des instances (dans OrbMeka Bureau, page Instances, bouton du haut), sous un autre nom, et il est de retour." % [name, MOVED])
	else:
		var others := _all().filter(func(each: String) -> bool: return each != path and _is_marked(each) and shown(each)).map(func(each: String) -> String: return "« %s »" % name_of(each))
		if not others.is_empty():
			tell("« %s » %s : c'est « %s », jouée en dernier, qui est ouverte. Toujours dans Instances aussi : %s." % [name, MOVED, name_of(path), ", ".join(others)])
		elif not _was_opened(path):
			tell("« %s » %s : déplacée ou effacée dans l'explorateur ? C'est sa copie, « %s », qui est ouverte. Ce que tu as joué depuis est resté dans l'autre dossier." % [name, MOVED, name_of(path)])

# Pas encore lu : la page Instances s'ouvre d'abord.
static func mine_moved() -> bool:
	return news.contains(MOVED)

static func _is_marked(path: String) -> bool:
	var note := _read_note(path)
	return note.get(MINE_KEY) == true and _layout_in(note) <= LAYOUT

# Son dossier noté est encore elle : une 0.1.3.5 a pu refaire sa fiche sans la marque, ou il n'en reste que ses données.
static func _still_mine(path: String) -> bool:
	var file := path.path_join(NOTE)
	if FileAccess.file_exists(file) or FileAccess.file_exists(file + ".tmp"):
		return _layout_in(_read_note(path)) <= LAYOUT
	return _is_away(path) or KEPT_IN.any(func(name: String) -> bool: return not (Folders.names_in(path.path_join(name)) + Folders.names_in(path.path_join(name), true)).is_empty())

const KEPT_IN := [Folders.WORLDS, Folders.COPIES, Folders.OLD_COPIES, "mondes-securises", "mondes-versions", "parametres", "launcher"]

# Un lien vers un disque qui n'est pas branché.
static func _is_away(path: String) -> bool:
	return _is_link(path) and not DirAccess.dir_exists_absolute(path)

# Sa fiche et sa note ici, remises comme il faut si elles ne le sont plus. Faux (last_error) : on ne peut pas y entrer maintenant.
static func _remark(path: String) -> bool:
	var view := Players.view()
	# Sa fiche refaite par une ancienne version ne dit plus à qui elle est.
	if not _is_marked(path) or _read(path.path_join(NOTE)).is_empty() or (not view.is_empty() and player_of(path, view).is_empty()):
		if _is_away(path):
			last_error = "« %s » est sur un disque qui n'est pas branché : branche-le, puis rouvre OrbMeka." % path.get_file()
			return false
		# On y joue : une prochaine fois.
		if busy(path, false):
			return is_instance(path)
		var note := _note_to_write(path)
		if note.is_empty():
			return is_instance(path)
		note[MINE_KEY] = true
		note.merge(_whose(view), true)
		# On ne sait plus ce qu'il avait répondu : pas redemandé, le bouton de Mes mondes reste.
		if not note.has(OLD_WORLDS_KEY) and _has_folders(path):
			note[OLD_WORLDS_KEY] = "choisis"
		if not _write(path.path_join(NOTE), note):
			last_error = "Impossible d'écrire dans le dossier de « %s »." % path.get_file()
			return is_instance(path)
	if _noted_mine() != path:
		_keep({"mon_jeu": path.trim_prefix(root + "/")})
	return true

# Celle que le launcher a notée en la faisant, là ou pas ; "" : aucune.
static func _noted_mine() -> String:
	var name := str(_read(root.path_join(CHOICE)).get("mon_jeu", ""))
	return "" if name.is_empty() else root.path_join(name)

# Pareil, seulement si elle est au joueur choisi. Un bureau qui ne connaît pas les joueurs (0.1, 0.2) a pu noter celle d'un autre, ou plus rien, et enlever la
# marque de la sienne : joueurs.json dit encore laquelle c'était.
static func _noted_his(view: Dictionary) -> String:
	var noted := _noted_mine()
	if view.is_empty() or (not noted.is_empty() and _own(noted, view)):
		return noted
	var before := root.path_join(view.mine)
	return before if not view.mine.is_empty() and player_of(before, view) == view.now else ""

# Des mondes dedans, vus de loin.
static func _has_folders(path: String) -> bool:
	return [Folders.WORLDS, "mondes-securises", "mondes-versions"].any(func(name: String) -> bool:
		return DirAccess.dir_exists_absolute(path.path_join(name)) and not DirAccess.get_directories_at(path.path_join(name)).is_empty())

const DRAFT := ".mon-jeu-"

# Elle, faite s'il le faut, avec les réglages du dossier OrbMeka ; "" (last_error) : Windows refuse. Préparée en entier sous un nom que personne ne regarde,
# puis nommée d'un coup : jamais à moitié faite, et deux programmes au même moment n'en font qu'une.
static func make_default() -> String:
	last_error = ""
	_clean_drafts()
	var view := Players.view()
	var noted := _noted_mine()
	# Pas la sienne (_noted_his) : celle de joueurs.json. Partie aussi, c'est dit si une neuve la remplace ; seulement renommée là-bas, il n'y a rien à dire.
	var sure := view.is_empty() or (not noted.is_empty() and _own(noted, view))
	if not sure:
		noted = root.path_join(view.mine) if not view.mine.is_empty() else ""
	var left := not noted.is_empty() and not is_instance(noted)
	var path := default_instance()
	var fresh := path.is_empty()
	if not fresh and not _remark(path):
		return ""
	if fresh and not mine_newer().is_empty():
		last_error = mine_newer()
		return ""
	if fresh:
		var draft := root.path_join(DRAFT + str(OS.get_process_id()))
		path = _name_draft(draft, _mine_name()) if _fill_draft(draft) else default_instance()
		_erase_draft(draft)
		_sweep()
	if path.is_empty():
		if last_error.is_empty():
			last_error = "Impossible de préparer « %s » : %s" % [MINE, Folders.Files.why_not(root)]
		return ""
	last_error = ""
	if _read(root.path_join(CHOICE)).get("mon_jeu") != path.trim_prefix(root + "/"):
		_keep({"mon_jeu": path.trim_prefix(root + "/")})
	if left and (fresh or (sure and path != noted)):
		_tell_moved(noted, path, fresh)
	return path

# Une version future l'a rangée autrement, ou tout le bureau : ce qu'il faut dire. Jamais une neuve, vide, à sa place : elle deviendrait « Mon jeu » pour toutes
# les versions. "" : non.
static func mine_newer() -> String:
	var view := Players.view()
	if _all().any(func(path: String) -> bool:
		var note := _read_note(path)
		return _own(path, view) and _layout_in(note) > LAYOUT and (note.get(MINE_KEY) == true or path == _noted_his(view))):
		return "« %s » a été rangée par une version plus récente du jeu ou d'OrbMeka Bureau : ouvre-la avec cette version. Tes mondes y sont toujours." % MINE
	return "Une version plus récente du jeu ou d'OrbMeka Bureau range tes instances autrement : ouvre-la pour retrouver tes mondes. Ils sont toujours là." if bureau_too_new() else ""

# La version du jeu d'une « Mon jeu » toute neuve : celle de ce programme. Le bureau n'en est pas une : la plus récente déjà sur ce PC, sinon celle publiée avec lui
# (« Jouer » la télécharge). Jamais une d'avant « Mon jeu ».
static func _first_version() -> String:
	var best := ""
	for version: String in versions_on_pc() if Desk.on() else {}:
		if not Launcher.older(version, MINE_SINCE) and (best.is_empty() or Launcher.older(best, version)):
			best = version
	return Launcher.current_version() if best.is_empty() else best

# Celle d'un joueur venu après le premier : le même nom, puis son pseudo, pour la reconnaître dans l'explorateur et dans les bureaux 0.1 et 0.2, qui montrent tout.
static func _mine_name() -> String:
	var view := Players.view()
	return MINE if view.is_empty() or view.first else "%s (%s)" % [MINE, view.name.validate_filename()]

static func _fill_draft(draft: String) -> bool:
	_erase_draft(draft)
	var view := Players.view()
	if Folders.wide(root.path_join(_mine_name() + " (99)")) > MOST:
		last_error = "Le dossier de tes données est rangé trop profond pour « %s »." % MINE
		return false
	if not _write(draft.path_join(NOTE), {"version": _first_version(), "creation": Time.get_datetime_string_from_system(), "rangement": LAYOUT, LAUNCHER_KEY: DESK, OLD_KEY: false, MINE_KEY: true}
			# Les mondes et les réglages du dossier OrbMeka sont ceux du premier joueur : ni proposés ni copiés chez un autre. Le bouton de Mes mondes reste.
			.merged(_whose(view)).merged({} if view.is_empty() or view.first else {OLD_WORLDS_KEY: "plus_tard"})):
		return false
	# Un disque sans liens : vu maintenant, rien n'est laissé derrière.
	if address(draft).is_empty():
		last_error = last_error.replace(draft.get_file(), MINE)
		return false
	var settings := draft.path_join("parametres")
	DirAccess.make_dir_recursive_absolute(settings)
	if not (view.is_empty() or view.first):
		return Folders.set_property(draft, "", {})
	if SettingsFiles.copy(common.path_join("parametres"), settings, true) == null:
		return false
	# Ceux d'avant la 0.0.4.22, posés directement dans le dossier OrbMeka.
	load("res://scripts/menus/user_settings.gd").copy_old_files(common, settings)
	return Folders.set_property(draft, "", {})

# « Mon jeu », ou « Mon jeu (2) » si le joueur a déjà une instance ou un dossier de ce nom.
static func _name_draft(draft: String, name := MINE) -> String:
	for number in range(1, 100):
		var to := root.path_join(name if number == 1 else "%s (%d)" % [name, number])
		for time in range(Folders.Files.TRIES):
			if DirAccess.dir_exists_absolute(to) or FileAccess.file_exists(to):
				break
			if DirAccess.rename_absolute(draft, to) == OK:
				return to
			OS.delay_msec(Folders.Files.PAUSE)
		# Un autre programme vient peut-être de faire la sienne.
		var other := default_instance()
		if not other.is_empty() or not (DirAccess.dir_exists_absolute(to) or FileAccess.file_exists(to)):
			return other
	return ""

# Ceux d'un programme arrêté en route, à chaque ouverture ; ceux d'un autre qui démarre en ce moment restent.
static func _clean_drafts() -> void:
	var dir := DirAccess.open(root) if DirAccess.dir_exists_absolute(root) else null
	for name in dir.get_directories() if dir != null else PackedStringArray():
		if not name.begins_with(DRAFT) or dir.is_link(name):
			continue
		var path := root.path_join(name)
		var last := maxi(FileAccess.get_modified_time(path), FileAccess.get_modified_time(path.path_join(NOTE)))
		if last > 0 and Time.get_unix_time_from_system() - last > 600.0:
			_erase_draft(path)

# Rien du joueur dedans : seulement une copie de ses réglages. Un monde y a été mis à la main : tout reste. D'un lien, le lien seul.
static func _erase_draft(path: String) -> void:
	var dir := DirAccess.open(path) if path.begins_with(root.path_join(DRAFT)) and DirAccess.dir_exists_absolute(path) else null
	if dir == null or Array(dir.get_directories()).any(func(name: String) -> bool:
		return (name.begins_with(Folders.WORLDS) or name == Folders.COPIES) and not DirAccess.get_directories_at(path.path_join(name)).is_empty()):
		return
	for name in dir.get_files():
		dir.remove(name)
	for name in dir.get_directories():
		if dir.is_link(name):
			dir.remove(name)
		else:
			_erase_draft(path.path_join(name))
	# Encore ouvert ici, Windows le garderait.
	dir = null
	DirAccess.remove_absolute(path)

# L'instance choisie n'existe plus (start_screen.gd : _lost) : « Mon jeu ». Comme choose : vrai, ce programme lit maintenant d'autres données.
static func choose_default() -> bool:
	var path := make_default()
	var why := last_error
	var moved := choose(path)
	if last_error.is_empty():
		last_error = why
	return moved

# Les mondes du dossier OrbMeka : « plus_tard », « choisis » (une partie) ou « copies » (tous) ; "" : pas encore répondu.
static func old_worlds_answer() -> String:
	return _answer_in(default_instance())

static func _answer_in(mine: String) -> String:
	if mine.is_empty():
		return ""
	var note := _read_note(mine)
	# Illisible : on ne sait pas, donc rien n'est redemandé.
	return "choisis" if note.is_empty() else str(note.get(OLD_WORLDS_KEY, ""))

# seen, avec « copies » : les identifiants proposés jusque-là (vide : tous ceux d'aujourd'hui).
static func answer_old_worlds(answer: String, seen := []) -> bool:
	var mine := default_instance()
	var values := {OLD_WORLDS_KEY: answer}
	if answer == "copies":
		values[OLD_SEEN_KEY] = old_ids() if seen.is_empty() else seen
	return not mine.is_empty() and _note(mine, values)

# Ce que donnent les listes du dossier OrbMeka : aucun dossier de monde n'est relu.
static func old_ids() -> Array:
	var ids := []
	for file: String in LISTS:
		var worlds: Variant = _read(common.path_join(file)).get("worlds")
		for world: Variant in worlds if worlds is Array else []:
			if world is Dictionary and not str(world.get("id", "")).is_empty():
				ids.append(str(world.id))
	return ids

static func _has_old_worlds() -> bool:
	var found := worlds_in("")
	return found.count > 0 or found.unsure

# À demander en entrant dans « Mon jeu » ?
static func asks_old_worlds(path := here) -> bool:
	return not path.is_empty() and path == default_instance() and _answer_in(path).is_empty() and _has_old_worlds()

# Reste-t-il des anciens mondes à reprendre ? (Mes mondes : le bouton « Reprendre mes anciens mondes ».) Tous copiés, il revient pour ceux créés depuis dans le
# dossier OrbMeka, avec une ancienne version du jeu ou sans instance ; pas pour un monde copié puis jeté exprès.
static func old_worlds_left() -> bool:
	if here.is_empty() or here != default_instance():
		return false
	if _answer_in(here) != "copies":
		return _has_old_worlds()
	var seen: Variant = _read_note(here).get(OLD_SEEN_KEY)
	return old_ids().any(func(id: String) -> bool: return not seen is Array or not id in seen)

# Un vrai dossier de rangement : rien d'autre que des instances et d'autres dossiers comme lui. Sinon, c'est peut-être une instance ou un monde qui a perdu sa
# fiche (0.1.3.6). Trop profond pour être lu : on ne sait pas.
static func only_instances(path: String) -> bool:
	var dir := DirAccess.open(path) if Folders.wide(path) <= Folders.DEEPEST else null
	if dir == null or Folders.names_in(path, true).any(func(name: String) -> bool: return not name.to_lower() in WINDOWS_FILES):
		return false
	return Folders.names_in(path).all(func(name: String) -> bool:
		return is_instance(path.path_join(name)) or (not dir.is_link(name) and only_instances(path.path_join(name))))

# Posés par l'explorateur.
const WINDOWS_FILES := ["desktop.ini", "thumbs.db"]

# Un simple dossier s'en va ; ce qu'il contient remonte d'un niveau. Rien n'est supprimé, et tout est vérifié avant le premier geste.
static func remove_folder(path: String) -> bool:
	last_error = ""
	if is_instance(path) or not path.begins_with(root + "/"):
		return false
	if not only_instances(path):
		last_error = "« %s » contient autre chose que des instances : rien n'a bougé. C'est peut-être une instance ou un monde abîmé : essaie « Réparer », sur le bureau." % path.get_file()
		return false
	if busy(path):
		return false
	var parent := path.get_base_dir()
	var names := Folders.names_in(path)
	for name: String in names:
		if DirAccess.dir_exists_absolute(parent.path_join(name)) or FileAccess.file_exists(parent.path_join(name)):
			last_error = "« %s » existe déjà au-dessus : le renommer d'abord." % name
			return false
	for name: String in names:
		if _move(path.path_join(name), parent.path_join(name)).is_empty():
			return false
	for name: String in Folders.names_in(path, true):
		if name.to_lower() in WINDOWS_FILES:
			DirAccess.remove_absolute(path.path_join(name))
	if DirAccess.remove_absolute(path) != OK:
		last_error = "« %s » est encore là, vide : un autre programme s'en sert. Ferme l'explorateur, puis réessaie." % path.get_file()
	return last_error.is_empty()

# --- Les joueurs (OrbMeka Bureau 0.3, #271 ; leur liste : players.gd) ---

# Cette instance est-elle à montrer au joueur choisi ? À demander partout où l'on montre, copie ou vide des instances et des mondes. Vrai aussi pour les anciennes
# versions du jeu (""), sans joueur, d'un joueur inconnu, et tant qu'il y a moins de deux joueurs. Marche aussi pour une instance dans la Poubelle : elle garde sa fiche.
static func shown(path: String) -> bool:
	return _shown(path, Players.view())

# Pour toute une liste : view (Players.view) lu une seule fois.
static func _shown(path: String, view: Dictionary) -> bool:
	return view.is_empty() or path.is_empty() or player_of(path, view) in ["", view.now]

# Le numéro de son joueur ; "" : à personne, ou à quelqu'un d'inconnu ici.
static func player_of(path: String, view: Dictionary) -> String:
	var id := str(_read_note(path).get(Players.KEY, "")) if not path.is_empty() and not view.is_empty() else ""
	return id if view.get("ids", {}).has(id) else ""

# Peut-elle être « Mon jeu » du joueur choisi ? À personne : au premier joueur, sauf si c'est bien là qu'était la sienne.
static func _own(path: String, view: Dictionary) -> bool:
	if view.is_empty():
		return true
	var id := player_of(path, view)
	return id == view.now or (id.is_empty() and (view.first or view.mine == path.trim_prefix(root + "/")))

static func _whose(view: Dictionary) -> Dictionary:
	return {} if view.is_empty() else {Players.KEY: view.now}

static func instances_of(id: String) -> Array:
	return _all().filter(func(path: String) -> bool: return str(_read_note(path).get(Players.KEY, "")) == id)

const PLAYING := "Le jeu est ouvert : ferme-le d'abord."

# Pourquoi les joueurs ne bougent pas maintenant ; "" : ils peuvent. Un travail en cours : c'est à la page de le voir (players_page.gd).
static func _why_same_players() -> String:
	if bureau_too_new():
		return BUREAU_TOO_NEW
	# Par les vrais dossiers : aucun lien n'est fait.
	if _all().any(func(path: String) -> bool: return Folders.Files.held(path.path_join("launcher"), Folders.OPEN_FILE)):
		return PLAYING
	return Players.UNREADABLE if Players.unreadable() else ""

# Un joueur de plus, pas encore choisi : son numéro, ou "" (last_error). Avant le deuxième, tout ce qui est là va au premier : noté d'abord, tant que rien n'est
# encore caché à personne ; coupé en route, il n'y a toujours qu'un joueur. Une fiche qui ne s'écrit pas : cette instance reste visible par tous, et c'est dit (tell).
static func add_player(name: String) -> String:
	last_error = _why_same_players()
	if last_error.is_empty() and Players.clean(name).is_empty():
		last_error = Players.last_error
	if not last_error.is_empty():
		return ""
	var first := Players.ensure_first()
	if first.is_empty():
		last_error = Players.last_error
		return ""
	# Aucun : la liste vient d'être prise par un autre programme (un antivirus). Croire qu'il est seul lui donnerait les instances de tous les autres.
	var many := Players.all().size()
	if many == 0:
		last_error = Players.UNREADABLE
		return ""
	var left := []
	for path: String in _all() if many == 1 else []:
		if str(_read_note(path).get(Players.KEY, "")) != first and not _note(path, {Players.KEY: first}):
			left.append("« %s »" % name_of(path))
	var id := Players.add(name)
	last_error = Players.last_error
	if not id.is_empty() and not left.is_empty():
		tell("Encore visible par tous les joueurs, car sa fiche ne s'écrit pas : %s." % ", ".join(left))
	return id

# Le code a déjà été demandé (players_page.gd). Tout, ou rien : son « Mon jeu », fait s'il le faut, devient celui que le jeu et les anciens bureaux ouvrent.
static func choose_player(id: String) -> bool:
	var view := Players.view()
	last_error = ""
	if view.get("now", "") == id:
		Players.entered = id
		return true
	last_error = _why_same_players()
	if last_error.is_empty() and not view.get("ids", {}).has(id):
		last_error = "Ce joueur n'est plus là."
	if last_error.is_empty() and _held_file(root.path_join(CHOICE)):
		last_error = Players.NOT_KEPT
	if not last_error.is_empty():
		return false
	var before := _read(root.path_join(CHOICE))
	var mine := str(before.get("mon_jeu", ""))
	var last := str(before.get("choisie", ""))
	# Un ancien bureau a pu y mettre celles d'un autre joueur.
	var left := {"mon_jeu": mine if _own(root.path_join(mine), view) else view.mine, "choisie": last if last.is_empty() or _shown(root.path_join(last), view) else ""}
	if not Players.pass_to(id, view.now, left):
		last_error = Players.last_error
		return false
	var next := Players.places(id)
	var was := chosen
	_keep({"mon_jeu": next.mon_jeu})
	# Renommée entre-temps par un bureau qui ne connaît pas les joueurs : c'est bien elle, rien à dire (_tell_moved).
	if not is_instance(root.path_join(next.mon_jeu)) and not default_instance().is_empty():
		_keep({"mon_jeu": default_instance().trim_prefix(root + "/")})
	var path := make_default()
	var to := root.path_join(next.choisie)
	if not path.is_empty():
		if next.choisie.is_empty() or not is_instance(to) or not shown(to) or too_new(to):
			to = path
		choose(to)
		if chosen != to and to != path:
			to = path
			choose(to)
	if path.is_empty() or chosen != to:
		var why := last_error
		Players.pass_to(view.now)
		chosen = was
		_note_return()
		_keep({"mon_jeu": mine, "choisie": last})
		last_error = why
		return false
	Players.entered = id
	Players.note_places(id, {"mon_jeu": path.trim_prefix(root + "/"), "choisie": to.trim_prefix(root + "/")})
	last_error = ""
	return true

# Seulement par le premier joueur, une fois entré. Ses instances vont au premier joueur, ou à la Poubelle (to_trash) ; jamais rien d'autre. L'une refuse (last_error) :
# il reste, avec celles qui sont encore à lui.
static func remove_player(id: String, to_trash: bool) -> bool:
	var view := Players.view()
	last_error = _why_same_players()
	if last_error.is_empty() and (not view.get("first", false) or view.now == id):
		last_error = "Seul le premier joueur peut supprimer un autre joueur."
	if not last_error.is_empty():
		return false
	var wrong := []
	for path: String in instances_of(id):
		# Rangée par une version plus récente : pas touchée. Sans son joueur, elle est visible par tous.
		if not (trash(path) if to_trash else too_new(path) or _give(path, view.now)):
			wrong.append(last_error)
	last_error = "\n".join(wrong)
	if wrong.is_empty() and not Players.remove(id):
		last_error = Players.last_error
	return last_error.is_empty()

# À un autre joueur. Elle n'est plus « Mon jeu » : il a déjà la sienne.
static func _give(path: String, id: String) -> bool:
	last_error = ""
	if gone(path) or busy(path):
		return false
	var note := _note_to_write(path)
	if note.is_empty():
		return false
	note[Players.KEY] = id
	note.erase(MINE_KEY)
	if _write(path.path_join(NOTE), note):
		return true
	last_error = "Impossible d'écrire dans le dossier de « %s »." % name_of(path)
	return false
