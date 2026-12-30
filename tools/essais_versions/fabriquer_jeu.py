# Fabrique le vrai programme du jeu (OrbMeka.exe et sa DLL) pour la partie 10 du banc (raccourcis.py), sans rien changer au dépôt.
#   py -3.13 tools/essais_versions/fabriquer_jeu.py                     la version du dépôt, depuis les fichiers du dossier tels qu'ils sont là (à refaire sur le code final)
#   py -3.13 tools/essais_versions/fabriquer_jeu.py --de HEAD           la même, depuis le dernier commit : quand quelqu'un écrit dans scripts/ en ce moment
#   py -3.13 tools/essais_versions/fabriquer_jeu.py --de HEAD --avec <dossier>     avec, en plus, ces fichiers-là (rangés comme dans le projet), pas encore enregistrés
#   py -3.13 tools/essais_versions/fabriquer_jeu.py 0.1.3.10 --de v0.1.3.10     une version déjà publiée, refaite depuis son tag
#   py -3.13 tools/essais_versions/fabriquer_jeu.py 0.1.3.11 --publie <dossier du zip sorti>     une version publiée, telle quelle
# Le numéro demandé est écrit dans la copie seulement. Résultat : .godot/essais/jeux-fabriques/programmes/<version>/ ; fabrique.txt dit d'où il vient.
# JEUX_FABRIQUES (variable de Windows) : un autre dossier de .godot/essais/ que jeux-fabriques.
# Le modèle d'export de Windows n'est pas sur ce PC : le moteur d'un OrbMeka.exe déjà publié (--moteur, une fois), sans son contenu, comme tools/exporter_bureau.py.
import argparse, os, re, shutil, struct, subprocess, sys, time
from pathlib import Path

DEPOT = Path(__file__).resolve().parents[2]
ESSAIS = DEPOT / ".godot" / "essais"
JEU = Path(os.environ.get("JEUX_FABRIQUES") or ESSAIS / "jeux-fabriques").resolve()
assert ESSAIS in JEU.parents
PROGRAMMES = JEU / "programmes"
MOTEUR = JEU / "modele.exe"
NUMERO = re.search(r'config/version="([^"]+)"', (DEPOT / "project.godot").read_text(encoding="utf-8")).group(1)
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


def moteur(publie):
    """Le moteur seul : l'exe publié, sans le contenu ajouté à sa fin."""
    lu = Path(publie).read_bytes()
    assert lu[-4:] == b"GDPC", "ce programme n'a pas son contenu à la fin"
    MOTEUR.parent.mkdir(parents=True, exist_ok=True)
    MOTEUR.write_bytes(lu[:len(lu) - 12 - struct.unpack("<Q", lu[-12:-4])[0]])


def main():
    lu = argparse.ArgumentParser()
    lu.add_argument("version", nargs="?", default=NUMERO)
    lu.add_argument("--de", default="ici", help="« ici » : les fichiers du dossier ; sinon un commit ou un tag")
    lu.add_argument("--avec", default="", help="un dossier : ses fichiers remplacent ceux de la copie")
    lu.add_argument("--publie", default="", help="le dossier d'un zip publié : pris tel quel")
    lu.add_argument("--moteur", default="", help="un OrbMeka.exe publié, d'où vient le modèle d'export")
    choix = lu.parse_args()
    assert re.fullmatch(r"\d+(\.\d+)+", choix.version)
    if choix.publie:
        sortie = PROGRAMMES / choix.version
        vider(sortie)
        sortie.mkdir(parents=True)
        for nom in ("OrbMeka.exe", "orbmeka_demarrage.dll", "LICENCES.txt"):
            shutil.copyfile(Path(choix.publie) / nom, sortie / nom)
        (sortie / "fabrique.txt").write_text(f"{choix.version}, publiée : {choix.publie}\n", encoding="utf-8")
        return print(sortie / "OrbMeka.exe")
    if choix.moteur:
        moteur(choix.moteur)
    if not MOTEUR.exists():
        sys.exit("Pas de modèle d'export : --moteur <un OrbMeka.exe publié>, une fois")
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
    if choix.avec:
        shutil.copytree(choix.avec, projet, dirs_exist_ok=True)
        vient += ", avec " + ", ".join(sorted(f.relative_to(choix.avec).as_posix() for f in Path(choix.avec).rglob("*") if f.is_file()))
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
