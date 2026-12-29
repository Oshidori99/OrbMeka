extends RefCounted
# OrbMeka Bureau (0.1.3.9, #237, demande de l'utilisateur) : Instances, Launcher, Poubelle, « Réparer »… dans un programme à part du jeu, OrbMeka-Bureau.exe.
# Le même projet donne les deux programmes (export_presets.cfg : « Bureau », avec sa marque « bureau » ; project.godot : les réglages « .bureau »).
# Ici : « suis-je le bureau ? », ses numéros de version, ses dossiers, et les mots qu'on lui donne en l'ouvrant. Ne charge rien d'autre : le gardien s'en sert.
const MARK := "bureau"
# Sa version à lui, à part de celle du jeu (choix de l'utilisateur, 26.12) : elle monte quand le bureau change ; celle d'une application, quand cette application change.
# Chaque changement a sa note dans docs/BUREAU-HISTORIQUE.txt. Jamais une version majeure (1.0) sans qu'il l'ait demandée.
const VERSION := "0.3"
const APPS := {"instances": "0.3", "launcher": "0.3", "trash": "0.3", "repair": "0.3", "crash": "0.3", "storage": "0.1", "players": "0.1", "mods": "0.1"}
# Ce nom ne change plus : les raccourcis et la mise à jour le cherchent.
const PROGRAM := "OrbMeka-Bureau.exe"
# À côté du dossier OrbMeka : le programme et ses versions ; ce que le moteur écrit pour lui (user:// : journaux, effets préparés).
const PLACE := "OrbMeka-bureau/programme"
const ENGINE := "OrbMeka-bureau/moteur"
# Les mots donnés au programme, après « -- ». Ils ne changent plus : une version plus récente les donne à la 0.1, et l'inverse.
# Bac à sable : ce dossier joue le rôle d'APPDATA. Absent, illisible ou vide : s'arrêter en le disant, jamais revenir aux vrais dossiers.
const SANDBOX := "--dossier"
# Sans fenêtre : attendre la fin de ce programme-là (son numéro), puis finir le travail.
const GUARD := "--gardien"
const REPAIR := "--reparer"
# Le launcher a une question à poser, après une partie.
const BACK := "--retour"
# Ne pas ouvrir la version choisie, plus ancienne, et l'oublier.
const NEWEST := "--plus-recente"
# Pas un mot : posé juste le temps d'ouvrir une autre version, le numéro du programme qui lui tient la porte (desk_versions.gd : take_turn).
const PASSED := "ORBMEKA_PASSE"
# Pas un mot non plus : le joueur dont le code vient d'être donné, passé à celui qui rouvre le bureau à sa place (#503). Jamais écrit sur le disque.
const ENTERED := "ORBMEKA_JOUEUR"
# Dans l'éditeur seulement : essayer le bureau sans l'exporter (scenes/desk.tscn).
const TRY := "--bureau"

# Les essais : vrai, ou faux, sans l'export.
static var forced: Variant = null
# Les mots donnés ; les essais mettent les leurs.
static var words := OS.get_cmdline_user_args()

static func on() -> bool:
	return bool(forced) if forced != null else OS.has_feature(MARK) or (OS.has_feature("editor") and TRY in words)

static func asked(word: String) -> bool:
	return word in words

# Ce qui suit ce mot ; "" : rien, ou un autre mot.
static func given(word: String) -> String:
	var at := words.find(word)
	if at < 0 or at + 1 >= words.size() or words[at + 1].begins_with("--"):
		return ""
	return words[at + 1]
