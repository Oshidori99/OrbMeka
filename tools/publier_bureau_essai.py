# Essai de tools/publier_bureau.py, sans Internet : un faux GitHub en mémoire, coupé à chaque étape, puis relancé (0.1.3.11).
#   py -3.13 tools/publier_bureau_essai.py
# Rien n'est envoyé, rien n'est écrit dans le projet : un dossier temporaire de Windows, effacé à la fin.
import contextlib, hashlib, io, json, shutil, sys, tempfile, zipfile
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import publier_bureau as tool

tool.WAIT = 0
checks, failures = 0, 0


def check(ok, label):
    global checks, failures
    checks += 1
    failures += not ok
    print(("PASS: " if ok else "FAIL: ") + label)


class Cut(Exception):
    pass


# Les mêmes demandes que gh, et seulement elles ; ce que GitHub refuse est refusé (un nom déjà pris, un fichier absent).
class Hub:
    def __init__(self):
        self.releases, self.next, self.writes, self.cut, self.after, self.seen = [], 1, 0, None, False, []

    def add(self, tag, files):
        self.releases.insert(0, {"tag_name": tag, "draft": False, "assets": []})
        for name, data in files.items():
            self.put(tag, name, data)

    def of(self, tag):
        return next(each for each in self.releases if each["tag_name"] == tag)

    def put(self, tag, name, data):
        assert all(each["name"] != name for each in self.of(tag)["assets"]), "nom déjà pris : " + name
        self.of(tag)["assets"].append({"id": self.next, "name": name, "state": "uploaded", "size": len(data), "digest": "sha256:" + hashlib.sha256(data).hexdigest(), "data": data})
        self.next += 1

    def files(self, tag):
        return {each["name"]: each["data"] for each in self.of(tag)["assets"] if each["state"] == "uploaded"}

    # Coupé avant que GitHub l'ait fait, ou juste après.
    def write(self, action):
        self.writes += 1
        if self.cut == self.writes and not self.after:
            raise Cut()
        action()
        self.seen.append({each["tag_name"]: self.files(each["tag_name"]) for each in self.releases})
        if self.cut == self.writes:
            raise Cut()

    def gh(self, *words):
        shown = lambda each: json.dumps({"tag_name": each["tag_name"], "assets": [{k: v for k, v in one.items() if k != "data"} for one in each["assets"]]})
        if words[:2] == ("api", "--paginate"):
            return "\n".join(shown(each) for each in self.releases if not each["draft"])
        if words[0] == "api" and words[1] == "-X":
            number = int(words[3].rsplit("/", 1)[1])
            home, one = next((each, one) for each in self.releases for one in each["assets"] if one["id"] == number)
            if words[2] == "DELETE":
                self.write(lambda: home["assets"].remove(one))
            else:
                name = words[5].removeprefix("name=")
                assert all(each["name"] != name for each in home["assets"]), "nom déjà pris : " + name
                self.write(lambda: one.update(name=name))
            return ""
        if words[0] == "api":
            tail = words[1].split("/releases/")[1]
            # « Latest » : la plus récente version du jeu, comme build.yml la marque.
            return shown(self.releases[0] if tail == "latest" else self.of(tail.removeprefix("tags/")))
        if words[:2] == ("release", "download"):
            tag, name, folder = words[2], words[words.index("-p") + 1], words[words.index("-D") + 1]
            assert not (Path(folder) / name).exists()
            (Path(folder) / name).write_bytes(self.files(tag)[name])
            return ""
        assert words[:2] == ("release", "upload"), words
        path = Path(words[3])
        # Un envoi coupé en route laisse un nom sans fichier.
        if self.cut == self.writes + 1 and not self.after:
            self.of(words[2])["assets"].append({"id": self.next, "name": path.name, "state": "starter", "size": 0, "digest": None, "data": b""})
            self.next += 1
        self.write(lambda: self.put(words[2], path.name, path.read_bytes()))
        return ""


def packed(program, extra=()):
    out = io.BytesIO()
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as pack:
        pack.writestr(tool.PROGRAM, program)
        pack.writestr("LICENCES.txt", b"licences")
        for name in extra:
            pack.writestr(name, b"x")
    return out.getvalue()


ZIPS = {number: packed(b"bureau " + number.encode() * 1000) for number in ("0.1", "0.2", "0.3", "0.4")}
PROGRAMS = {number: b"bureau " + number.encode() * 1000 for number in ZIPS}


def game(number, desk):
    return {"OrbMeka-%s-windows.zip" % number: b"jeu", "OrbMeka-%s-web.zip" % number: b"web", tool.PROGRAM: PROGRAMS[desk], tool.ZIP % desk: ZIPS[desk]}


# GitHub tel qu'il est le 28.12.2026.
def today():
    hub = Hub()
    hub.add("v0.1.3.8", {"OrbMeka-0.1.3.8-windows.zip": b"jeu"})
    hub.add("v0.1.3.9", game("0.1.3.9", "0.1"))
    hub.add("v0.1.3.10", game("0.1.3.10", "0.2"))
    tool.gh = hub.gh
    return hub


def refused(action):
    try:
        with contextlib.redirect_stdout(io.StringIO()):
            action()
    except SystemExit as end:
        return str(end.code)
    return ""


# Comme bureau.yml : reprendre ou fabriquer, puis poser. made : ce que l'export donne cette fois.
def alone(number, folder, made=None):
    shutil.rmtree(folder, ignore_errors=True)
    with contextlib.redirect_stdout(io.StringIO()):
        if not tool.take(number, folder):
            folder.mkdir(parents=True, exist_ok=True)
            (folder / (tool.ZIP % number)).write_bytes(made or ZIPS[number])
        tool.put(number, folder)


# Comme build.yml.
def with_game(hub, version, number, folder, made=None):
    shutil.rmtree(folder, ignore_errors=True)
    tag = "v" + version
    with contextlib.redirect_stdout(io.StringIO()):
        if not tool.take(number, folder, tag):
            folder.mkdir(parents=True, exist_ok=True)
            (folder / (tool.ZIP % number)).write_bytes(made or ZIPS[number])
            tool.unpack(number, folder)
        if any(each["tag_name"] == tag for each in hub.releases):
            tool.put(number, folder, tag)
        else:
            files = game(version, number)
            files[tool.PROGRAM], files[tool.ZIP % number] = (folder / tool.PROGRAM).read_bytes(), (folder / (tool.ZIP % number)).read_bytes()
            hub.add(tag, files)


def main(place):
    out = place / "out"
    hub = today()
    before = {tag: hub.files(tag) for tag in ("v0.1.3.8", "v0.1.3.9", "v0.1.3.10")}
    alone("0.3", out)
    wanted = before["v0.1.3.10"] | {tool.PROGRAM: PROGRAMS["0.3"], tool.ZIP % "0.3": ZIPS["0.3"]}
    check(hub.files("v0.1.3.10") == wanted, "le 0.3 tout seul : son zip en plus, l'exe remplacé, rien d'autre")
    check(all(hub.files(tag) == before[tag] for tag in ("v0.1.3.8", "v0.1.3.9")) and len(hub.releases) == 3, "les autres Releases pareilles, aucune de plus")
    steps = hub.writes
    alone("0.3", out, packed(b"un autre 0.3"))
    check(hub.files("v0.1.3.10") == wanted and hub.writes == steps, "relancé : rien ne change, et le 0.3 n'est pas refait")
    check(all(tool.PROGRAM in seen["v0.1.3.10"] or tool.BEFORE in seen["v0.1.3.10"] for seen in hub.seen), "à tout moment, l'exe d'avant ou le nouveau est là en entier")
    check(sum(tool.PROGRAM not in seen["v0.1.3.10"] for seen in hub.seen) == 1, "le lien ne manque qu'entre deux demandes")

    # Coupé à chaque étape, avant ou après que GitHub l'ait faite, et même deux fois ; le deuxième export ne donne pas les mêmes octets.
    wrong = []
    for after in (False, True):
        for cut in range(1, steps + 1):
            for again in range(0, steps + 1):
                hub = today()
                hub.cut, hub.after = cut, after
                for more in ([again] if again else []) + [None]:
                    try:
                        alone("0.3", out)
                    except Cut:
                        pass
                    hub.writes, hub.cut = 0, more
                other = packed(b"refait " * 500)
                alone("0.3", out, other)
                files = hub.files("v0.1.3.10")
                made = files.get(tool.ZIP % "0.3")
                right = {ZIPS["0.3"]: PROGRAMS["0.3"], other: b"refait " * 500}.get(made)
                if right is None or files != wanted | {tool.ZIP % "0.3": made, tool.PROGRAM: right} or any(one["state"] != "uploaded" for one in hub.of("v0.1.3.10")["assets"]):
                    wrong.append((after, cut, again, sorted(files)))
    check(steps >= 5 and not wrong, "coupé à chacune des %d étapes, deux fois, puis relancé : tout est là, le zip et l'exe vont ensemble %s" % (steps, wrong[:3] or ""))

    hub = today()
    alone("0.3", out)
    with_game(hub, "0.1.3.11", "0.3", out, packed(b"un autre 0.3"))
    check(hub.files("v0.1.3.11")[tool.ZIP % "0.3"] == ZIPS["0.3"] and hub.files("v0.1.3.11")[tool.PROGRAM] == PROGRAMS["0.3"], "la version du jeu d'après, même bureau : le même fichier, repris")
    kept = hub.files("v0.1.3.10")
    with_game(hub, "0.1.3.10", "0.2", out)
    check(hub.files("v0.1.3.10") == kept, "la 0.1.3.10 refaite par build.yml : son 0.2 est gardé, et l'exe reste le 0.3")
    alone("0.4", out)
    check(hub.files("v0.1.3.11")[tool.PROGRAM] == PROGRAMS["0.4"] and tool.ZIP % "0.3" in hub.files("v0.1.3.11"), "le 0.4 tout seul : dans la plus récente version du jeu")
    kept = hub.files("v0.1.3.11")
    alone("0.3", out)
    check(hub.files("v0.1.3.11") == kept and hub.files("v0.1.3.10")[tool.PROGRAM] == PROGRAMS["0.3"], "le 0.3 relancé après le 0.4 : rien ne redescend")
    # Une très ancienne Release sans bureau à elle.
    with_game(hub, "0.1.3.9", "0.1", out)
    check(hub.files("v0.1.3.9") == before["v0.1.3.9"], "la 0.1.3.9 refaite : pareille")

    # Le vieux build.yml relancé (« Re-run » d'une ancienne Action) remet le 0.2 : relancer « Bureau » répare.
    hub = today()
    alone("0.3", out)
    for one in hub.of("v0.1.3.10")["assets"]:
        if one["name"] == tool.PROGRAM:
            one.update(data=PROGRAMS["0.2"], digest="sha256:" + hashlib.sha256(PROGRAMS["0.2"]).hexdigest())
    alone("0.3", out)
    check(hub.files("v0.1.3.10") == wanted, "un exe redescendu au 0.2 : relancer le bureau le remet au 0.3")

    hub = today()
    alone("0.3", out)
    kept = {each["tag_name"]: hub.files(each["tag_name"]) for each in hub.releases}
    check("monter" in refused(lambda: tool.take("0.2.5", out)), "un numéro plus petit que le dernier publié : refusé")
    check("viendrait avec" in refused(lambda: tool.take("0.2", out, "v0.1.3.11")), "une nouvelle version du jeu avec un ancien bureau : refusée")
    (out / (tool.ZIP % "0.3")).write_bytes(packed(b"un autre 0.3"))
    check("autre contenu" in refused(lambda: tool.put("0.3", out)), "le même numéro avec un autre contenu : refusé")
    (out / (tool.ZIP % "0.4")).write_bytes(packed(b"x", ["autre.dll"]))
    check("ce qu'il faut" in refused(lambda: tool.put("0.4", out)), "un zip avec autre chose dedans : refusé")
    check({each["tag_name"]: hub.files(each["tag_name"]) for each in hub.releases} == kept, "refusé : rien n'a changé")
    hub.add("bureau-0.5", {tool.PROGRAM: b"x"})
    (out / (tool.ZIP % "0.4")).write_bytes(ZIPS["0.4"])
    check("pas une version du jeu" in refused(lambda: tool.put("0.4", out)), "« Latest » n'est pas le jeu : refusé")

    # Un mauvais 0.3 : retiré, même coupé à chaque étape.
    wrong = []
    for after in (False, True):
        for cut in range(1, 8):
            hub = today()
            alone("0.3", out)
            hub.writes, hub.cut, hub.after = 0, cut, after
            with contextlib.redirect_stdout(io.StringIO()):
                try:
                    tool.withdraw("0.3", out)
                except Cut:
                    hub.cut = None
                    tool.withdraw("0.3", out)
            if hub.files("v0.1.3.10") != before["v0.1.3.10"] | {tool.WITHDRAWN % "0.3": ZIPS["0.3"]}:
                wrong.append((after, cut, sorted(hub.files("v0.1.3.10"))))
    check(not wrong, "le 0.3 retiré, coupé n'importe où : le 0.2 revient, et le fichier du 0.3 reste %s" % (wrong[:2] or ""))
    hub.cut = None
    check("monter" in refused(lambda: tool.take("0.3", out)), "un numéro retiré ne sert plus jamais")
    alone("0.4", out)
    check(hub.files("v0.1.3.10")[tool.PROGRAM] == PROGRAMS["0.4"], "le suivant se publie normalement")
    with_game(hub, "0.1.3.11", "0.4", out)
    with contextlib.redirect_stdout(io.StringIO()):
        tool.withdraw("0.4", out)
    check(all(hub.files(tag)[tool.PROGRAM] == PROGRAMS["0.2"] for tag in ("v0.1.3.11",)) and tool.newest(tool.releases()) == "0.2", "retiré de toutes les Releases ; « Latest » redonne le 0.2")
    check("rien n'est changé" in refused(lambda: tool.withdraw("0.9", out)), "un numéro jamais publié : rien à retirer")

    # Le tag, le code et les notes.
    project = place / "projet"
    (project / "scripts/launcher").mkdir(parents=True)
    (project / "docs").mkdir()
    (project / "scripts/launcher/desk.gd").write_text('extends RefCounted\nconst VERSION := "0.3"\n', encoding="utf-8")
    (project / "docs/BUREAU-HISTORIQUE.txt").write_text("TITRE\n\n0.3 — Titre\n- Un point.\n\n0.2 — Avant\n- Un autre.\n", encoding="utf-8")
    check(tool.number_of("bureau-0.3", project) == "0.3", "le tag, desk.gd et les notes ensemble")
    check(all(refused(lambda tag=tag: tool.number_of(tag, project)) for tag in ("bureau-0.2", "bureau-0.4", "bureau-3", "v0.3", "bureau-0.3;ls", "bureau-0.3 ", "bureau-0.3\n", "bureau-../x")), "un autre tag : refusé")
    (project / "docs/BUREAU-HISTORIQUE.txt").write_text("0.3 — Titre\n\n0.2 — Avant\n- Un autre.\n", encoding="utf-8")
    check("notes" in refused(lambda: tool.number_of("bureau-0.3", project)), "sans notes : refusé")


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    with tempfile.TemporaryDirectory() as box:
        main(Path(box))
    print("RESULT: %d checks, %d failures" % (checks, failures))
    sys.exit(failures > 0)
