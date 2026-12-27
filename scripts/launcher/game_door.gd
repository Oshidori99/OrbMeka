extends RefCounted
# Du jeu à OrbMeka Bureau (0.1.3.9, #237, demande de l'utilisateur) : sur Windows, ce sont deux programmes. Ici : où est le bureau sur ce PC, l'ouvrir, le proposer une
# seule fois, y revenir en quittant le jeu. Sans écran : la proposition et le téléchargement sont dans scripts/menus/desk_offer.gd.
const Desk = preload("res://scripts/launcher/desk.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const Versions = preload("res://scripts/launcher/desk_versions.gd")
# Lu seulement quand il faut : c'est aussi une page du bureau.
const OPTIONS := "res://scripts/launcher/desk_options.gd"
# « Revenir à OrbMeka Bureau quand je quitte le jeu », dans les réglages du bureau : un seul pour tout le PC.
const RETURNS := "revenir_apres_le_jeu"
# Dans Desk.PLACE : le jeu a proposé le bureau sur ce PC.
const OFFERED := "propose.json"
const NOT_OPENED := "OrbMeka Bureau ne s'ouvre pas. Réessaie, ou ouvre-le depuis Windows."

static var last_error := ""
# Celui que ce programme vient d'ouvrir : il met quelques secondes à poser son signe.
static var _opened := -1
static var _offered := false

# Le jeu, et le bureau est un programme à part. Faux : dans le bureau, sur le Web, sur un autre système (rien n'y change).
static func on() -> bool:
	return Instances.on() and not Desk.on()

# OrbMeka-Bureau.exe sur ce PC ; "" : absent.
static func desk() -> String:
	if not Instances.on():
		return ""
	return Versions.place() if FileAccess.file_exists(Versions.place()) else Versions.program(Versions.newest())

static func desk_open() -> bool:
	# PASSES : il change de version, et revient dans un instant.
	return Instances.desk_open() or Folders.Files.held(Versions.folder(), Versions.PASSES) or (_opened > 0 and OS.is_process_running(_opened))

# words : ses mots (desk.gd). Faux (last_error) : absent, déjà ouvert, ou Windows refuse. Toujours par Instances.run_desk : jamais avec les données d'une instance.
static func open_desk(words := []) -> bool:
	last_error = ""
	if desk_open():
		last_error = Instances.DESK_OPEN
		return false
	_opened = Versions.open("", words)
	if _opened <= 0:
		last_error = NOT_OPENED
	return _opened > 0

# --- Le proposer, une seule fois par PC ---

static func offers() -> bool:
	return on() and not _offered and can_install() and desk().is_empty() and not FileAccess.file_exists(_offer_note())

# Faux : une version plus récente du bureau range ses dossiers autrement ; ne rien y écrire.
static func can_install() -> bool:
	return not Instances.bureau_too_new()

# Noté dès qu'elle est à l'écran : fermer le jeu sans répondre compte comme « Plus tard ».
static func note_offer(answer := "plus tard") -> void:
	_offered = true
	if on() and can_install():
		Folders.write(_offer_note(), {"reponse": answer})

static func _offer_note() -> String:
	return Versions.folder().path_join(OFFERED)

# --- En quittant le jeu ---

static func returns_wanted() -> bool:
	return bool(load(OPTIONS).read(RETURNS, true))

static func want_return(on_now: bool) -> bool:
	return load(OPTIONS).write(RETURNS, on_now)

# Ouvrir le bureau en quittant ? Lancé par un launcher : c'est à lui (ou à son gardien) de revenir, sinon deux bureaux s'ouvriraient. Absent : le jeu se ferme.
static func goes_back() -> bool:
	return on() and not Desk.asked(Instances.PLAY) and not desk_open() and not desk().is_empty() and returns_wanted()
