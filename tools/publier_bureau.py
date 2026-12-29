# OrbMeka Bureau sur GitHub : lancé par .github/workflows/bureau.yml (le bureau tout seul, tag « bureau-0.3 ») et par build.yml (avec une version du jeu).
#   python3 tools/publier_bureau.py numero bureau-0.3 <projet>             le numéro du tag, celui de desk.gd et les notes vont ensemble
#   python3 tools/publier_bureau.py prendre 0.3 <dossier> [--pour vX.Y.Z]  déjà publié : ses fichiers, à l'octet près, dans ce dossier ; sinon rien, et il faut le fabriquer
#   python3 tools/publier_bureau.py poser 0.3 <dossier> [--dans vX.Y.Z]    les deux fichiers du dossier, dans la Release « Latest » (ou celle-là)
#   python3 tools/publier_bureau.py lien 0.3 <dossier>                     le lien du README donne bien ce programme
#   py -3.13 tools/publier_bureau.py retirer 0.3 <dossier>                 sur ce PC, si le 0.3 est mauvais : plus aucun bureau ne le propose, et le lien redonne celui d'avant
# Pas de Release à lui : les launchers des versions du jeu 0.0.4 à 0.0.4.20 prennent le tag de n'importe quelle Release pour une version du jeu, et leur bouton « Jouer »
# chercherait « bureau-0.3 ». Dans la Release « Latest » du jeu, les bureaux trouvent leur zip, et les liens « latest » donnent toujours le jeu et le bureau.
# - Un numéro, un seul fichier : un zip publié n'est jamais remplacé ni refait. Les bureaux comparent son empreinte, et deux programmes du même numéro.
# - OrbMeka-Bureau.exe est celui du plus récent zip de sa Release. Le nouveau est envoyé en entier sous un autre nom, puis deux changements de nom.
# - Arrêté n'importe où, il se relance : chaque étape regarde d'abord ce qui est déjà fait.
# Le jeton est lu par gh, dans GH_TOKEN ; jamais ici.
import hashlib, json, os, re, shutil, subprocess, sys, tempfile, time, urllib.request, zipfile
from pathlib import Path

PROGRAM = "OrbMeka-Bureau.exe"
NEXT = "OrbMeka-Bureau-en-cours.exe"
BEFORE = "OrbMeka-Bureau-ancien.exe"
ZIP = "OrbMeka-Bureau-%s.zip"
# Les bureaux ne lisent pas ce nom-là ; le fichier, lui, reste.
WITHDRAWN = "OrbMeka-Bureau-%s-retire.zip"
NUMBER = r"[0-9]+(?:\.[0-9]+){1,5}"
REPO = os.environ.get("GITHUB_REPOSITORY", "Oshidori99/OrbMeka")
# Les essais (tools/publier_bureau_essai.py) mettent les leurs.
WAIT = 3.0


def stop(why):
    sys.exit("::error::" + why)


def gh(*words):
    done = subprocess.run(["gh", *words], capture_output=True)
    if done.returncode != 0:
        stop("gh %s : %s" % (" ".join(words[:3]), done.stderr.decode("utf-8", "replace").strip()[-600:]))
    return done.stdout.decode("utf-8")


def order(number):
    return [int(part) for part in number.split(".")]


def print_of(path):
    with open(path, "rb") as file:
        return "sha256:" + hashlib.file_digest(file, "sha256").hexdigest()


# --- Ce qui est publié ---

# Toutes les Releases publiées : [{"tag_name", "assets": [{"id", "name", "state", "size", "digest"}]}].
def releases():
    text = gh("api", "--paginate", "repos/%s/releases?per_page=100" % REPO, "--jq",
              ".[] | select(.draft | not) | {tag_name, assets: [.assets[] | {id, name, state, size, digest}]}")
    return [json.loads(line) for line in text.splitlines() if line.strip()]


def release(tag):
    path = "tags/" + tag if tag else "latest"
    return json.loads(gh("api", "repos/%s/releases/%s" % (REPO, path), "--jq", "{tag_name, assets: [.assets[] | {id, name, state, size, digest}]}"))


# Un envoi coupé laisse un nom sans fichier : il ne compte pas.
def asset(of, name):
    return next((each for each in of["assets"] if each["name"] == name and each["state"] == "uploaded"), None)


def numbers(of):
    found = (re.fullmatch(r"OrbMeka-Bureau-(%s)\.zip" % NUMBER, each["name"]) for each in of["assets"] if each["state"] == "uploaded")
    return [name.group(1) for name in found if name]


def newest(all_releases):
    return max((number for each in all_releases for number in numbers(each)), key=order, default="")


# --- Les étapes ---

def number_of(tag, project):
    name = re.fullmatch(r"bureau-(%s)" % NUMBER, tag)
    if not name:
        stop("Ce tag ne dit pas une version d'OrbMeka Bureau : il s'écrit « bureau-0.3 ».")
    number = name.group(1)
    code = re.findall(r'(?m)^const VERSION := "([0-9.]*)"\r?$', (Path(project) / "scripts/launcher/desk.gd").read_text(encoding="utf-8"))
    if code != [number]:
        stop("Le tag dit %s, et scripts/launcher/desk.gd dit %s." % (number, code))
    notes = (Path(project) / "docs/BUREAU-HISTORIQUE.txt").read_text(encoding="utf-8")
    if not re.search(r"(?m)^%s — .+\r?\n- " % re.escape(number), notes):
        stop("docs/BUREAU-HISTORIQUE.txt n'a pas les notes de la %s." % number)
    return number


# Déjà publié : le même fichier, jamais refait. game : la version du jeu qu'on publie avec lui ("" : le bureau tout seul).
def take(number, folder, game=""):
    everything = releases()
    if any(asset(each, WITHDRAWN % number) for each in everything):
        stop("OrbMeka Bureau %s a été retiré, et des joueurs l'ont peut-être : son numéro doit monter." % number)
    found = next((each for each in everything if asset(each, ZIP % number)), None)
    if found is None:
        last = newest(everything)
        # Refaire une très ancienne version du jeu reste permis : son bureau l'est aussi.
        old_game = any(each["tag_name"] == game for each in everything)
        if last and order(number) < order(last) and not old_game:
            stop("OrbMeka Bureau %s n'est pas publié, et le %s l'est déjà : son numéro doit monter (desk.gd)." % (number, last))
        print("OrbMeka Bureau %s : pas encore publié, à fabriquer." % number)
        return False
    newer = newest(everything)
    known = [order(each["tag_name"][1:]) for each in everything if re.fullmatch("v" + NUMBER, each["tag_name"])]
    # Une nouvelle version du jeu devient « Latest » : son OrbMeka-Bureau.exe est celui que tout le monde télécharge.
    if game and order(number) < order(newer) and order(game[1:]) > max(known, default=[]):
        stop("Le jeu %s viendrait avec OrbMeka Bureau %s, et le %s est déjà publié." % (game, number, newer))
    wanted = asset(found, ZIP % number)
    folder = Path(folder)
    folder.mkdir(parents=True, exist_ok=True)
    path = folder / (ZIP % number)
    path.unlink(missing_ok=True)
    gh("release", "download", found["tag_name"], "-R", REPO, "-p", ZIP % number, "-D", str(folder))
    if print_of(path) != wanted["digest"]:
        stop("%s : pas l'empreinte donnée par GitHub." % path.name)
    unpack(number, folder)
    print("OrbMeka Bureau %s : déjà publié dans %s, repris tel quel." % (number, found["tag_name"]))
    return True


# Le programme du zip, à côté de lui : les deux sont toujours le même.
def unpack(number, folder):
    with zipfile.ZipFile(folder / (ZIP % number)) as pack:
        if PROGRAM not in pack.namelist() or not set(pack.namelist()) <= {PROGRAM, "LICENCES.txt"} or pack.testzip():
            stop("%s ne contient pas ce qu'il faut : %s" % (ZIP % number, pack.namelist()))
        with pack.open(PROGRAM) as inside, open(folder / PROGRAM, "wb") as out:
            shutil.copyfileobj(inside, out)


def remove(each):
    gh("api", "-X", "DELETE", "repos/%s/releases/assets/%d" % (REPO, each["id"]))


def rename(each, name):
    gh("api", "-X", "PATCH", "repos/%s/releases/assets/%d" % (REPO, each["id"]), "-f", "name=" + name)


# Envoyé sous ce nom, puis relu : GitHub a bien reçu ce fichier-là.
def send(tag, path, name):
    for left in release(tag)["assets"]:
        if left["name"] == name:
            remove(left)
    with tempfile.TemporaryDirectory() as aside:
        copy = Path(aside) / name
        shutil.copyfile(path, copy)
        gh("release", "upload", tag, str(copy), "-R", REPO)
    for _ in range(10):
        made = asset(release(tag), name)
        if made and made["digest"]:
            if made["digest"] != print_of(path):
                stop("%s : GitHub n'a pas reçu le bon fichier. Relancer l'Action." % name)
            return
        time.sleep(WAIT)
    stop("%s : envoyé, mais GitHub ne le montre pas. Relancer l'Action." % name)


def put(number, folder, tag=""):
    folder = Path(folder)
    unpack(number, folder)
    to = release(tag)
    alone, tag = not tag, to["tag_name"]
    if not re.fullmatch("v" + NUMBER, tag) or not asset(to, "OrbMeka-%s-windows.zip" % tag[1:]):
        stop("La Release « Latest » (%s) n'est pas une version du jeu : rien n'est changé." % tag)
    here = asset(to, ZIP % number)
    known = here or next((found for found in (asset(each, ZIP % number) for each in releases()) if found), None)
    if known and known["digest"] != print_of(folder / (ZIP % number)):
        stop("OrbMeka Bureau %s est déjà publié, avec un autre contenu : son numéro doit monter." % number)
    # Le zip d'abord : les bureaux ont besoin de lui seul. Publié ailleurs, il n'a pas à revenir ici, sauf avec sa version du jeu.
    if not here and not (alone and known):
        send(tag, folder / (ZIP % number), ZIP % number)
        print("%s : ajouté à %s." % (ZIP % number, tag))
    to = release(tag)
    if any(order(each) > order(number) for each in numbers(to)):
        print("%s a déjà un OrbMeka Bureau plus récent : %s reste le sien." % (tag, PROGRAM))
    else:
        put_program(tag, folder / PROGRAM)
    clean(tag)


def put_program(tag, path):
    wanted = print_of(path)
    now = asset(release(tag), PROGRAM)
    if now and now["digest"] == wanted:
        print("%s : déjà le bon." % PROGRAM)
        return
    ready = asset(release(tag), NEXT)
    if not ready or ready["digest"] != wanted:
        send(tag, path, NEXT)
        ready = asset(release(tag), NEXT)
    # Le lien du README ne mène à rien entre ces deux demandes : une seconde environ.
    if now:
        # Resté d'un essai coupé juste après : son nom est pris.
        for left in release(tag)["assets"]:
            if left["name"] == BEFORE:
                remove(left)
        rename(now, BEFORE)
    rename(ready, PROGRAM)
    print("%s : remplacé dans %s." % (PROGRAM, tag))


# Seulement une fois le bon en place : avant, ce sont eux qui servent à reprendre.
def clean(tag):
    to = release(tag)
    if asset(to, PROGRAM):
        for each in to["assets"]:
            if each["name"] in (NEXT, BEFORE):
                remove(each)


# Un bureau déjà installé chez un joueur y reste : il change de version lui-même, ou reçoit la suivante.
def withdraw(number, folder):
    everything = releases()
    left = [each for each in everything if asset(each, ZIP % number)]
    before = max((each for one in everything for each in numbers(one) if each != number), key=order, default="")
    if not before or not (left or any(asset(each, WITHDRAWN % number) for each in everything)):
        stop("OrbMeka Bureau %s n'est pas publié, ou il n'y en a pas d'autre : rien n'est changé." % number)
    for each in left:
        rename(asset(each, ZIP % number), WITHDRAWN % number)
    print("OrbMeka Bureau %s : retiré." % number)
    take(before, folder)
    put(before, folder)


def link(number, folder):
    address = "https://github.com/%s/releases/latest/download/%s" % (REPO, PROGRAM)
    wanted = print_of(Path(folder) / PROGRAM)
    got = ""
    for _ in range(5):
        try:
            with urllib.request.urlopen(address, timeout=60) as answer:
                got = "sha256:" + hashlib.file_digest(answer, "sha256").hexdigest()
        except OSError as error:
            got = str(error)
        if got == wanted:
            print("Le lien du README donne OrbMeka Bureau %s." % number)
            return
        time.sleep(WAIT * 5)
    stop("%s ne donne pas OrbMeka Bureau %s (%s). Relancer l'Action." % (address, number, got))


def main(words):
    options = {}
    for word in ("--pour", "--dans"):
        if word in words:
            at = words.index(word)
            options[word] = words[at + 1]
            del words[at:at + 2]
            if not re.fullmatch("v" + NUMBER, options[word]):
                stop("Pas un tag du jeu : " + options[word])
    if len(words) != 3 or words[0] not in ("numero", "prendre", "poser", "retirer", "lien"):
        sys.exit("Voir le début de tools/publier_bureau.py.")
    what, first, folder = words
    if what == "numero":
        print(number_of(first, folder))
        return
    if not re.fullmatch(NUMBER, first):
        stop("Pas un numéro : " + first)
    if what == "prendre":
        take(first, folder, options.get("--pour", ""))
    elif what == "poser":
        put(first, folder, options.get("--dans", ""))
    elif what == "retirer":
        withdraw(first, folder)
    else:
        link(first, folder)


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    sys.stderr.reconfigure(encoding="utf-8")
    main(sys.argv[1:])
