# Fabrique OrbMeka-Bureau.exe (et OrbMeka.exe avec --jeu) sur ce PC, pour les essais (0.1.3.9, #237) ; les vrais viennent de GitHub (.github/workflows/build.yml).
#   py -3.13 tools/exporter_bureau.py [--jeu] [--numero 0.2] [--vers <dossier dans .godot/essais>]
# Dans une copie du projet (.godot/essais/export) : rien ne change ici. Le modèle d'export de Windows n'est pas sur ce PC : c'est un OrbMeka.exe déjà publié, sans son contenu.
# --numero : une fausse version du bureau, pour essayer la mise à jour. Affiche les adresses des programmes faits.
import glob, os, re, shutil, struct, subprocess, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent.parent
TRIALS = HERE / ".godot" / "essais"
BOX = TRIALS / "export"
GODOT = r"C:\Users\Dev\Desktop\Godot_v4.7.2-stable_win64.exe"
TAKEN = ["scripts", "scenes", "assets", "addons", "shaders", "docs", "project.godot", "export_presets.cfg", "icon.svg", "icon.svg.import", "icon_bureau.svg", "icon_bureau.svg.import"]


def published():
    data = Path(os.environ["APPDATA"]) / "Godot/app_userdata"
    found = glob.glob(str(data / "OrbMeka/launcher/*/OrbMeka.exe")) + glob.glob(str(data / "OrbMeka-bureau/instances/*/launcher/versions/*/OrbMeka.exe"))
    if not found:
        sys.exit("Aucun OrbMeka.exe publié sur ce PC : en télécharger un avec le launcher.")
    return max(found, key=os.path.getmtime)


# Le moteur seul : l'exe sans le contenu ajouté à sa fin. La section « pck » qui le décrit reste : vidée, l'export recopierait tout deux fois.
def template(to):
    data = Path(published()).read_bytes()
    if data[-4:] != b"GDPC":
        sys.exit("Ce programme n'a pas son contenu à la fin.")
    to.write_bytes(data[: len(data) - 12 - struct.unpack("<Q", data[-12:-4])[0]])


# Un dossier « lecture seule » de Windows garde cette marque dans la copie, et refuse alors de partir.
def clear(folder):
    def writable(action, path, _error):
        os.chmod(path, 0o700)
        action(path)
    shutil.rmtree(folder, onexc=writable)


def main():
    words = sys.argv[1:]
    given = lambda word, other: words[words.index(word) + 1] if word in words else other
    out = (TRIALS / given("--vers", "export-fait")).resolve()
    assert TRIALS in out.parents and TRIALS in BOX.parents
    BOX.mkdir(parents=True, exist_ok=True)
    engine = BOX / "modele.exe"
    if not engine.exists():
        template(engine)
    project = BOX / "projet"
    for name in TAKEN:
        old = project / name
        if old.is_dir():
            clear(old)
        source = HERE / name
        old.parent.mkdir(parents=True, exist_ok=True)
        shutil.copytree(source, old) if source.is_dir() else shutil.copy2(source, old)
    # Les images et modèles déjà préparés : sinon, plusieurs minutes.
    (project / ".godot").mkdir(exist_ok=True)
    shutil.copytree(HERE / ".godot/imported", project / ".godot/imported", dirs_exist_ok=True)
    for name in glob.glob(str(HERE / ".godot/*.cfg")) + glob.glob(str(HERE / ".godot/*.cache")) + glob.glob(str(HERE / ".godot/*.bin")):
        shutil.copy2(name, project / ".godot")
    presets = project / "export_presets.cfg"
    presets.write_text(presets.read_text(encoding="utf-8").replace('custom_template/release=""', 'custom_template/release="%s"' % engine.as_posix()), encoding="utf-8")
    if "--numero" in words:
        desk, number = project / "scripts/launcher/desk.gd", given("--numero", "")
        text, changed = re.subn(r'(?m)^const VERSION := "[0-9.]*"$', 'const VERSION := "%s"' % number, desk.read_text(encoding="utf-8"))
        assert changed == 1
        desk.write_text(text, encoding="utf-8")
    env = dict(os.environ, APPDATA=str(BOX / "appdata"), LOCALAPPDATA=str(BOX / "local"))
    for place in ("appdata", "local"):
        (BOX / place).mkdir(exist_ok=True)
    out.mkdir(parents=True, exist_ok=True)
    for preset, name in [("Bureau", "OrbMeka-Bureau.exe")] + ([("Windows Desktop", "OrbMeka.exe")] if "--jeu" in words else []):
        made = out / name
        made.unlink(missing_ok=True)
        done = subprocess.run([GODOT, "--headless", "--path", str(project), "--export-release", preset, str(made)], env=env, capture_output=True, timeout=300, creationflags=0x08000000)
        said = (done.stdout + done.stderr).decode("utf-8", "replace")
        if not made.exists():
            sys.exit("Export raté (%s) :\n%s" % (preset, said[-3000:]))
        for line in said.splitlines():
            if "ERROR" in line:
                print("  ", line[:200])
        print(made, "%.1f Mo" % (made.stat().st_size / 1e6))


main()
