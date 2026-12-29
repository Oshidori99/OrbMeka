# Fabrique le vrai programme du jeu (OrbMeka.exe et sa DLL) pour la partie 10 du banc (raccourcis.py), sans rien changer au dépôt.
#   py -3.13 tools/essais_versions/fabriquer_jeu.py                     la 0.1.3.11, depuis les fichiers du dossier tels qu'ils sont là (à refaire sur le code final)
#   py -3.13 tools/essais_versions/fabriquer_jeu.py --de HEAD           la même, depuis le dernier commit : quand quelqu'un écrit dans scripts/ en ce moment
#   py -3.13 tools/essais_versions/fabriquer_jeu.py 0.1.3.10 --de v0.1.3.10     une version déjà publiée, refaite depuis son tag
# Le numéro demandé est écrit dans la copie seulement. Résultat : .godot/essais/lot-0-1-3-11/jeu/programmes/<version>/ ; fabrique.txt dit d'où il vient.
# Le modèle d'export de Windows n'est pas sur ce PC : le moteur d'un OrbMeka.exe déjà publié, sans son contenu, le même que tools/exporter_bureau.py.
import argparse, os, re, shutil, subprocess, sys, time
from pathlib import Path

DEPOT = Path(__file__).resolve().parents[2]
ESSAIS = DEPOT / ".godot" / "essais"
JEU = ESSAIS / "lot-0-1-3-11" / "jeu"
PROGRAMMES = JEU / "programmes"
MOTEUR = ESSAIS / "export" / "modele.exe"
GODOT = r"C:\Users\Dev\Desktop\Godot_v4.7.2-stable_win64.exe"
PRIS = ["scripts", "scenes", "assets", "addons", "shaders", "docs", "project.godot", "export_presets.cfg", "icon.svg", "icon.svg.import", "icon_bureau.svg", "icon_bureau.svg.import"]


def vider(dossier):
    """Seulement un dossier à nous ; un dossier « lecture seule » aussi."""
    assert JEU in Path(dossier).resolve().parents

    def force(faire, chemin, _erreur):
        os.chmod(chemin, 0o700)
        faire(chemin)
    if Path(dossier).exists():
        shutil.rmtree(dossier, onexc=force)


def main():
    lu = argparse.ArgumentParser()
    lu.add_argument("version", nargs="?", default="0.1.3.11")
    lu.add_argument("--de", default="ici", help="« ici » : les fichiers du dossier ; sinon un commit ou un tag")
    choix = lu.parse_args()
    assert re.fullmatch(r"\d+(\.\d+)+", choix.version)
    if not MOTEUR.exists():
        sys.exit("Pas de modèle d'export : lancer une fois py -3.13 tools/exporter_bureau.py")
    projet = JEU / "projet"
    vider(projet)
    projet.mkdir(parents=True)
    git = lambda *mots: subprocess.run(["git", "-C", str(DEPOT), *mots], capture_output=True, check=True).stdout
    if choix.de == "ici":
        vient = "le dossier du projet, le %s, après %s" % (time.strftime("%d.%m.%Y à %H:%M"), git("rev-parse", "HEAD").decode().strip())
        for nom in PRIS:
            (shutil.copytree if (DEPOT / nom).is_dir() else shutil.copy2)(DEPOT / nom, projet / nom)
    else:
        vient = "%s (%s)" % (choix.de, git("rev-parse", choix.de + "^{commit}").decode().strip())
        la = set(git("ls-tree", "--name-only", choix.de).decode().split("\n"))
        git("archive", "--format=zip", "-o", str(JEU / "code.zip"), choix.de, *[n for n in PRIS if n in la])
        shutil.unpack_archive(JEU / "code.zip", projet)
        (JEU / "code.zip").unlink()
    # Les images et modèles déjà préparés ; ce qui a changé depuis est refait par « --import ».
    shutil.copytree(DEPOT / ".godot" / "imported", projet / ".godot" / "imported")
    reglages = projet / "project.godot"
    texte, combien = re.subn(r'(?m)^config/version="[^"]*"', 'config/version="%s"' % choix.version, reglages.read_text(encoding="utf-8"))
    assert combien == 1
    reglages.write_text(texte, encoding="utf-8", newline="\n")
    presets = projet / "export_presets.cfg"
    presets.write_text(presets.read_text(encoding="utf-8").replace('custom_template/release=""', 'custom_template/release="%s"' % MOTEUR.as_posix()), encoding="utf-8", newline="\n")
    env = dict(os.environ, APPDATA=str(JEU / "appdata"), LOCALAPPDATA=str(JEU / "local"))
    for place in ("appdata", "local"):
        (JEU / place).mkdir(exist_ok=True)
    sortie = PROGRAMMES / choix.version
    vider(sortie)
    sortie.mkdir(parents=True)
    dit = ""
    for mots in (["--import"], ["--export-release", "Windows Desktop", str(sortie / "OrbMeka.exe")]):
        fait = subprocess.run([GODOT, "--headless", "--path", str(projet), *mots], env=env, capture_output=True, timeout=900, creationflags=0x08000000)
        dit += (fait.stdout + fait.stderr).decode("utf-8", "replace")
    (JEU / f"export-{choix.version}.log").write_text(dit, encoding="utf-8")
    if not (sortie / "OrbMeka.exe").exists() or not (sortie / "orbmeka_demarrage.dll").exists():
        sys.exit("Export raté :\n" + dit[-3000:])
    for ligne in dict.fromkeys(l[:200] for l in dit.splitlines() if "ERROR" in l):
        print("  ", ligne)
    (sortie / "fabrique.txt").write_text(f"{choix.version}, depuis {vient}\n", encoding="utf-8")
    print(f"{sortie / 'OrbMeka.exe'} : {(sortie / 'OrbMeka.exe').stat().st_size / 1e6:.1f} Mo, depuis {vient}")


if __name__ == "__main__":
    main()
