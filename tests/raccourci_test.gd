extends SceneTree
# 0.1.3.9 (#476) : le raccourci « Réparer OrbMeka » (shortcut.gd), relu et ouvert par le vrai Windows, dans tous les alphabets ; posé, refait, enlevé ; jamais à la place d'un
# fichier qui n'est pas à nous ; tout ce qui peut manquer est dit. Puis son bouton et son conseil dans « Réparer » (repair_page.gd), et celui d'OrbMeka Bureau, dans ses
# paramètres (desk_options.gd).
# Rien sur le vrai bureau de Windows, ni dans le vrai menu Démarrer : de faux dossiers (ShortcutFile.places), dans un dossier d'essai.
const Launcher = preload("res://scripts/menus/launcher.gd")
const Desk = preload("res://scripts/launcher/desk.gd")
const DeskOptions = preload("res://scripts/launcher/desk_options.gd")
const Instances = preload("res://scripts/launcher/instances.gd")
const Folders = preload("res://scripts/launcher/world_folders.gd")
const ShortcutFile = preload("res://scripts/launcher/shortcut.gd")
const Page = preload("res://scripts/launcher/repair_page.gd")
const LauncherTheme = preload("res://scripts/launcher/launcher_theme.gd")
const Essais = preload("res://tools/essais.gd")
const NAMES := ["simple", "été à Noël", "Игра Мир", "日本 😀", "avec des espaces, et (1) & 100 %", "le bureau, sans un mot"]
# Ce que Windows comprend de chaque raccourci : adresse|mots|description|dossier de travail. Le premier est ensuite récrit par Windows ; tous sont ouverts, sans fenêtre.
const READER := """param([string]$dir)
Add-Type -TypeDefinition @"
using System; using System.Text; using System.Runtime.InteropServices; using System.Runtime.InteropServices.ComTypes;
[ComImport, Guid("00021401-0000-0000-C000-000000000046")] public class ShellLink {}
[ComImport, InterfaceType(ComInterfaceType.InterfaceIsIUnknown), Guid("000214F9-0000-0000-C000-000000000046")]
public interface IShellLinkW {
 void GetPath([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder f, int c, IntPtr fd, uint flags);
 void GetIDList(out IntPtr p); void SetIDList(IntPtr p);
 void GetDescription([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder f, int c); void SetDescription([MarshalAs(UnmanagedType.LPWStr)] string s);
 void GetWorkingDirectory([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder f, int c); void SetWorkingDirectory([MarshalAs(UnmanagedType.LPWStr)] string s);
 void GetArguments([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder f, int c); void SetArguments([MarshalAs(UnmanagedType.LPWStr)] string s);
}
public static class R {
 public static string Read(string p) {
  var l = (IShellLinkW)new ShellLink(); ((IPersistFile)l).Load(p, 0);
  var a = new StringBuilder(1024); var o = new StringBuilder();
  l.GetPath(a, 1024, IntPtr.Zero, 0); o.Append(a).Append("|"); l.GetArguments(a, 1024); o.Append(a).Append("|");
  l.GetDescription(a, 1024); o.Append(a).Append("|"); l.GetWorkingDirectory(a, 1024); return o.Append(a).ToString(); }
 public static void Save(string p, string to) { var l = new ShellLink(); ((IPersistFile)l).Load(p, 0); ((IPersistFile)l).Save(to, false); }
}
"@
$links = Get-ChildItem -LiteralPath $dir -Filter *.lnk | Sort-Object Name
$told = $links | ForEach-Object { [R]::Read($_.FullName) }
[R]::Save($links[0].FullName, "$dir\\windows.lnk")
$links | ForEach-Object { Start-Process -FilePath $_.FullName -WindowStyle Hidden }
[IO.File]::WriteAllLines("$dir\\lu.txt", [string[]]$told)
"""

var checks := 0
var failures := 0
var trial := ""
var trial_name := "rc%d" % OS.get_process_id()
var desktop := ""
var start := ""
var page: Control

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func put(path: String, words: String) -> void:
	assert(Essais.dedans(path, trial))
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(words)
	file.close()

func erase(path: String) -> void:
	assert(Essais.dedans(path, trial))
	DirAccess.remove_absolute(path)

func in_desktop() -> String:
	return desktop.path_join(ShortcutFile.NAME + ".lnk")

func in_start() -> String:
	return start.path_join(ShortcutFile.NAME + ".lnk")

# Un PC neuf : OrbMeka Bureau à sa place, un bureau de Windows et un menu Démarrer vides.
func pc(name: String, program := true) -> void:
	var home := trial.path_join(name)
	Instances.common = home.path_join(Instances.TAIL)
	Instances.root = Instances.common.get_base_dir().path_join(Instances.FOLDER)
	Launcher.root = Instances.common.path_join("launcher")
	Desk.forced = true
	Desk.words = PackedStringArray()
	desktop = home.path_join("Bureau de Zoé")
	start = home.path_join("Démarrer")
	for path: String in [Instances.root, desktop, start]:
		DirAccess.make_dir_recursive_absolute(path)
	ShortcutFile.places = {"desktop": desktop, "start": start}
	if program:
		put(ShortcutFile.target(), "programme")

func _run() -> void:
	if not Launcher.supported():
		print("(réservé à Windows)\nRESULT: 0 raccourci checks, 0 failures")
		quit()
		return
	var real := OS.get_environment("APPDATA")
	var real_root := Launcher.root
	trial = ProjectSettings.globalize_path(Essais.dossier(trial_name))
	OS.set_environment("APPDATA", trial.replace("/", "\\"))
	await _windows()
	_made()
	_refused()
	_nothing_real()
	await _on_the_page()
	await _in_the_options()
	await _in_the_game()
	ShortcutFile.places = {}
	Desk.forced = null
	Desk.words = OS.get_cmdline_user_args()
	Instances.common = ""
	Instances.root = ""
	Launcher.root = real_root
	OS.set_environment("APPDATA", real)
	Essais.effacer(trial_name)
	check(not DirAccess.dir_exists_absolute(trial), "nothing of this test is left")
	print("RESULT: %d raccourci checks, %d failures" % [checks, failures])
	quit(mini(failures, 100))

# --- Le vrai Windows ---

# Le dernier est celui d'OrbMeka Bureau.
func kind_of(index: int) -> String:
	return ShortcutFile.DESK if index == NAMES.size() - 1 else ShortcutFile.REPAIR

func _windows() -> void:
	var place := trial.path_join("w")
	for index in range(NAMES.size()):
		# Un petit script à la place du programme : il écrit ce qu'on lui donne.
		var program := place.path_join(NAMES[index]).path_join("OrbMeka-Bureau.cmd")
		put(program, "@echo [%*]> \"%~dp0mots.txt\"\r\n")
		var file := FileAccess.open(place.path_join("%d.lnk" % index), FileAccess.WRITE)
		file.store_buffer(ShortcutFile.link(program, kind_of(index)))
		file.close()
	put(place.path_join("lire.ps1"), "\ufeff" + READER)
	var said := []
	var code := OS.execute("powershell.exe", ["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File", place.path_join("lire.ps1").replace("/", "\\"), place.replace("/", "\\")], said, true)
	var read := FileAccess.get_file_as_string(place.path_join("lu.txt")).split("\r\n", false)
	check(code == 0 and read.size() == NAMES.size(), "Windows reads every shortcut: %d %s" % [code, "".join(said).left(400)])
	for index in range(mini(read.size(), NAMES.size())):
		var folder := place.path_join(NAMES[index]).replace("/", "\\")
		check(read[index] == "|".join([folder + "\\OrbMeka-Bureau.cmd", ShortcutFile.KINDS[kind_of(index)].words, ShortcutFile.KINDS[kind_of(index)].about, folder]), "« %s »: %s" % [NAMES[index], read[index]])
	var until := Time.get_ticks_msec() + 15000
	var told := func(name: String) -> String: return FileAccess.get_file_as_string(place.path_join(name).path_join("mots.txt")).strip_edges() if FileAccess.file_exists(place.path_join(name).path_join("mots.txt")) else ""
	while Time.get_ticks_msec() < until and NAMES.any(func(name: String) -> bool: return told.call(name).is_empty()):
		await create_timer(0.1).timeout
	var words := NAMES.map(told)
	check(range(NAMES.size()).all(func(index: int) -> bool: return words[index] == "[%s]" % ShortcutFile.KINDS[kind_of(index)].words), "opened for real, each one starts its program with the right words: %s" % [words])
	check(ShortcutFile.is_ours(place.path_join("0.lnk")) and ShortcutFile.is_ours(place.path_join("windows.lnk")), "ours, and still ours once Windows wrote it again itself")

# --- Posé, refait, enlevé ---

func _made() -> void:
	pc("pose")
	check(ShortcutFile.made().is_empty() and ShortcutFile.make() == "" and ShortcutFile.made() == ["desktop", "start"], "made in both places")
	var wanted := ShortcutFile.link(ShortcutFile.target())
	check(FileAccess.get_file_as_bytes(in_desktop()) == wanted and FileAccess.get_file_as_bytes(in_start()) == wanted and ShortcutFile.target() == Instances.common.get_base_dir().path_join("OrbMeka-bureau/programme/OrbMeka-Bureau.exe"), "to the program at its fixed place")
	check(Folders.names_in(desktop, true).size() == 1 and Folders.names_in(start, true).size() == 1, "no draft is left")
	put(in_desktop(), "vieux " + ShortcutFile.MARK)
	check(not ShortcutFile.is_ours(in_desktop()), "a text that only looks like it is not ours")
	var file := FileAccess.open(in_desktop(), FileAccess.WRITE)
	file.store_buffer(ShortcutFile.link("C:/Ailleurs/OrbMeka-Bureau.exe"))
	file.close()
	erase(in_start())
	check(ShortcutFile.made() == ["desktop"] and ShortcutFile.make() == "" and FileAccess.get_file_as_bytes(in_desktop()) == wanted and FileAccess.get_file_as_bytes(in_start()) == wanted, "an old one of ours is made again, the missing one too")
	check(ShortcutFile.remove() == "" and ShortcutFile.made().is_empty() and Folders.names_in(desktop, true).is_empty() and Folders.names_in(start, true).is_empty(), "removed from both")
	check(ShortcutFile.remove() == "", "nothing left to remove: nothing to say")

# --- Ce qui peut manquer ---

func _refused() -> void:
	pc("refus")
	var here: String = ShortcutFile.PLACES.desktop
	# Un fichier du même nom, au joueur.
	put(in_desktop(), "à moi")
	check(ShortcutFile.make() == ShortcutFile.TAKEN % here and FileAccess.get_file_as_string(in_desktop()) == "à moi" and ShortcutFile.made() == ["start"], "a file of the player has this name: kept, said, and the other place is done")
	check(ShortcutFile.remove() == "" and FileAccess.get_file_as_string(in_desktop()) == "à moi" and not FileAccess.file_exists(in_start()), "removing takes only ours")
	erase(in_desktop())
	put(in_desktop().path_join("photo.txt"), "à moi")
	check(ShortcutFile.make() == ShortcutFile.TAKEN % here and FileAccess.get_file_as_string(in_desktop().path_join("photo.txt")) == "à moi", "a folder too")
	erase(in_desktop().path_join("photo.txt"))
	erase(in_desktop())
	# Tenu par un autre programme.
	check(ShortcutFile.make() == "", "free again: made")
	var held := FileAccess.open(in_desktop(), FileAccess.READ)
	var before := held.get_length()
	check(ShortcutFile.make() == ShortcutFile.REFUSED % here and ShortcutFile.remove() == ShortcutFile.REFUSED % here and ShortcutFile.made() == ["desktop"], "held by another program: said, for each action")
	held.close()
	check(FileAccess.get_size(in_desktop()) == before and Folders.names_in(desktop, true).size() == 1, "still whole, and no draft is left")
	check(ShortcutFile.remove() == "", "and removed once free")
	# Windows ne dit pas où.
	ShortcutFile.places = {"desktop": desktop, "start": trial.path_join("refus/absent")}
	check(ShortcutFile.make() == ShortcutFile.NOWHERE % ShortcutFile.PLACES.start and ShortcutFile.made() == ["desktop"], "no Start menu found: said, the desktop is done")
	ShortcutFile.places = {"desktop": "", "start": ""}
	check(ShortcutFile.make().split("\n").size() == 2 and ShortcutFile.made().is_empty(), "neither of them: both said")
	# Pas encore à sa place : rien, et surtout pas vers Téléchargements.
	pc("pas prêt", false)
	check(ShortcutFile.make() == ShortcutFile.NOT_READY and Folders.names_in(desktop, true).is_empty() and Folders.names_in(start, true).is_empty(), "the program is not at its place yet: said, nothing is written")
	Desk.forced = false
	check(ShortcutFile.make() == ShortcutFile.NOT_HERE and ShortcutFile.remove() == ShortcutFile.NOT_HERE and ShortcutFile.made().is_empty(), "never from the game")
	Desk.forced = true

func _nothing_real() -> void:
	pc("vrai")
	ShortcutFile.places = {}
	check(ShortcutFile._file("desktop").is_empty() and ShortcutFile._file("start").is_empty() and ShortcutFile.made().is_empty() and ShortcutFile.make().split("\n").size() == 2, "a test without its own places has none: never the real ones")
	Desk.words = PackedStringArray([Desk.SANDBOX, trial])
	check(ShortcutFile.make() == ShortcutFile.SANDBOX and ShortcutFile.remove() == ShortcutFile.SANDBOX and ShortcutFile.made().is_empty(), "in a trial folder: refused, and said")

# --- « Réparer » ---

func open_page() -> void:
	if page != null:
		page.free()
	page = Page.new()
	root.add_child(page)
	page.use_theme(LauncherTheme.build(1.0, "dark"), "dark")
	page.open()

func _on_the_page() -> void:
	pc("page")
	check(DeskOptions.write("revenir_apres_le_jeu", false), "another setting of the desk is there")
	var answer := func() -> String: return str(DeskOptions.read(Page.SHORTCUT_KEY, ""))
	open_page()
	await process_frame
	check(page.shortcut_button.visible and page.shortcut_box.visible and page.shortcut_words.text == Page.SHORTCUT_WORDS and page.shortcut_keep.text == "Créer" and page.shortcut_drop.text == "Non merci", "the advice is there the first time")
	check(ShortcutFile.made().is_empty() and answer.call() == "", "nothing is made without a click")
	page.shortcut_keep.pressed.emit()
	check(ShortcutFile.made().size() == 2 and answer.call() == "fait" and page.shortcut_words.text == "C'est fait : il est sur le bureau de Windows et dans le menu Démarrer." and page.shortcut_keep.text == "Refaire" and page.shortcut_drop.text == "Enlever", "« Créer »: " + page.shortcut_words.text)
	open_page()
	check(not page.shortcut_box.visible, "done: no more advice")
	page.shortcut_button.pressed.emit()
	check(page.shortcut_box.visible and page.shortcut_words.text == "Il est sur le bureau de Windows et dans le menu Démarrer.", "the button says where it is")
	erase(in_start())
	page.shortcut_keep.pressed.emit()
	check(ShortcutFile.made().size() == 2, "« Refaire » puts back the missing one")
	page.shortcut_drop.pressed.emit()
	check(ShortcutFile.made().is_empty() and answer.call() == "non" and page.shortcut_words.text == "Il est enlevé." and page.shortcut_keep.text == "Créer", "« Enlever »")
	open_page()
	check(not page.shortcut_box.visible, "removed: no more advice")
	page.shortcut_button.pressed.emit()
	page.shortcut_drop.pressed.emit()
	check(not page.shortcut_box.visible and answer.call() == "non", "« Non merci » closes it")
	# Ce qui manque est dit, le reste est fait.
	put(in_desktop(), "à moi")
	page.shortcut_button.pressed.emit()
	page.shortcut_keep.pressed.emit()
	check(page.shortcut_words.text == "C'est fait : il est dans le menu Démarrer.\n" + ShortcutFile.TAKEN % ShortcutFile.PLACES.desktop and answer.call() == "fait", "half done: " + page.shortcut_words.text)
	pc("page 2", false)
	open_page()
	page.shortcut_keep.pressed.emit()
	check(page.shortcut_box.visible and page.shortcut_words.text == ShortcutFile.NOT_READY and page.shortcut_keep.text == "Créer" and answer.call() == "", "refused: said, and the advice will come back")
	page.shortcut_drop.pressed.emit()
	open_page()
	check(not page.shortcut_box.visible and answer.call() == "non", "« Non merci »: never again by itself")
	pc("page")
	check(DeskOptions.read("revenir_apres_le_jeu", true) == false, "the other setting is still there")
	page.free()
	page = null

# Dans les paramètres d'OrbMeka Bureau : le sien, à côté de celui de « Réparer », jamais mélangés.
func _in_the_options() -> void:
	pc("options")
	var desk := func(folder: String) -> String: return folder.path_join("OrbMeka Bureau.lnk")
	check(ShortcutFile.make() == "", "« Réparer » has its own")
	var options := DeskOptions.new()
	root.add_child(options)
	options.use_theme(LauncherTheme.build(1.0, "dark"), "dark")
	options.open()
	await process_frame
	var row: Dictionary = options.rows[DeskOptions.SHORTCUT]
	check(row.no.button_pressed and ShortcutFile.made(ShortcutFile.DESK).is_empty(), "nothing is made without a click")
	row.yes.set_pressed(true)
	row.yes.pressed.emit()
	check(row.yes.button_pressed and row.note.text == "Il est sur le bureau de Windows et dans le menu Démarrer." and ShortcutFile.made(ShortcutFile.DESK).size() == 2, "« Oui »: made in both places")
	check(FileAccess.get_file_as_bytes(desk.call(desktop)) == ShortcutFile.link(ShortcutFile.target(), ShortcutFile.DESK) and FileAccess.file_exists(desk.call(start)), "it opens the desk, at its place")
	check(not Folders.read(DeskOptions._file()).has(DeskOptions.SHORTCUT), "Windows has it: nothing is noted")
	erase(desk.call(desktop))
	options.open()
	check(row.yes.button_pressed and row.note.text == "Il est dans le menu Démarrer.", "one was thrown away: it says where the other is")
	row.yes.pressed.emit()
	check(FileAccess.file_exists(desk.call(desktop)), "« Oui » again puts it back")
	row.no.set_pressed(true)
	row.no.pressed.emit()
	check(row.no.button_pressed and not FileAccess.file_exists(desk.call(desktop)) and not FileAccess.file_exists(desk.call(start)) and ShortcutFile.made().size() == 2, "« Non »: removed, the one of « Réparer » stays")
	put(desk.call(desktop), "à moi")
	put(desk.call(start), "à moi")
	row.yes.set_pressed(true)
	row.yes.pressed.emit()
	check(row.no.button_pressed and row.note.text.contains("un fichier du même nom") and FileAccess.get_file_as_string(desk.call(desktop)) == "à moi", "two files of the player: kept, said, and still « Non »")
	options.free()

func _in_the_game() -> void:
	pc("jeu")
	Desk.forced = false
	open_page()
	await process_frame
	check(page.shortcut_button == null and page.shortcut_box == null and page.folder_buttons[0].visible, "in the game: no shortcut")
	page.free()
	page = null
