# Poses de Nekoshi : une pose = os → (déplacement, rotation, échelle) autour de la tête de l'os, par rapport au parent.
import math
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from ecureuil import T, rx, ry, rz, doux, paliers
import modele as M

UN = Vector((1.0, 1.0, 1.0))
CACHE = (0.004, 0.004, 0.004)


class Pose:
    def __init__(self):
        self.os = {}
        self.pattes = {}

    def mettre(self, name, t=(0.0, 0.0, 0.0), q=None, s=None):
        old = self.os.get(name, (Vector(), Quaternion(), UN.copy()))
        self.os[name] = (old[0] + Vector(t), (q if q is not None else Quaternion()) @ old[1], Vector(s) if s is not None else old[2])

    def pied(self, name, at, pied=None, genou=(0.0, 1.0, 0.0)):
        """La patte « AvPatte.G »… : sa cheville va à « at » (repère de Racine) ; pied : son orientation."""
        self.pattes[name] = (Vector(at), pied if pied is not None else Quaternion(), Vector(genou))

    def local(self, name):
        t, q, s = self.os.get(name, (Vector(), Quaternion(), UN))
        head = M.TETES[name]
        return T(head + t) @ q.to_matrix().to_4x4() @ Matrix.Diagonal((*s, 1.0)) @ T(-head)

    def resoudre(self):
        """Chaque patte plie ses deux articulations pour que la cheville arrive où on l'a mise."""
        if not self.pattes:
            return
        racine = self.os.pop("Racine", None)
        monde = {}
        for name in M.NOMS:
            parent = M.PARENTS[name]
            monde[name] = (monde[parent] @ self.local(name)) if parent else self.local(name)
        for patte, (but, pied, genou) in self.pattes.items():
            kind, side = patte.split("Patte.")
            haut, bas = kind + "Haut." + side, kind + "Bas." + side
            h, k, a = M.TETES[haut], M.TETES[bas], M.TETES[patte]
            parent = monde[M.PARENTS[haut]]
            rp = parent.to_3x3().normalized().to_quaternion()
            H = parent @ h
            l1, l2 = (k - h).length, (a - k).length
            to = but - H
            d = max(min(to.length, (l1 + l2) * 0.999), abs(l1 - l2) * 1.05)
            axe = to.normalized()
            pli = genou - axe * genou.dot(axe)
            pli = pli.normalized() if pli.length > 1e-5 else Vector((0, 1, 0))
            c = (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)
            K = H + axe * (l1 * c) + pli * (l1 * math.sqrt(max(1.0 - c * c, 0.0)))
            A = H + axe * d
            r1 = (rp @ (k - h)).rotation_difference(K - H) @ rp
            r2 = (r1 @ (a - k)).rotation_difference(A - K) @ r1
            self.os[haut] = (Vector(), rp.inverted() @ r1, UN)
            self.os[bas] = (Vector(), r1.inverted() @ r2, UN)
            self.os[patte] = (r2.inverted() @ (but - A), r2.inverted() @ pied, UN)
        self.pattes = {}
        if racine:
            self.os["Racine"] = racine

    def monde(self):
        self.resoudre()
        made = {}
        for name in M.NOMS:
            parent = M.PARENTS[name]
            made[name] = (made[parent] @ self.local(name)) if parent else self.local(name)
        return made


def appliquer(p, w, monde):
    mats = np.array([np.array(monde[n]) for n in M.NOMS])
    h = np.concatenate([p, np.ones((len(p), 1))], axis=1)
    out = np.zeros_like(p)
    for i in range(len(M.NOMS)):
        use = w[:, i] > 0
        if use.any():
            out[use] += (h[use] @ mats[i][:3].T) * w[use, i:i + 1]
    return out


def visage(pose, yeux="ouverts", ouverture=1.0, bouche="fermee", ouvre=1.0):
    """yeux : ouverts (ouverture 0,1 à 1,15), dort (paupières baissées), rire (fermés de plaisir) ; bouche : fermee,
    ouverte, crocs."""
    for s in ("G", "D"):
        if yeux == "ouverts" and ouverture > 0.2:
            pose.mettre("Oeil." + s, s=(max(ouverture, 1.0) ** 0.5, 1.0, ouverture))
            pose.mettre("Dort." + s, s=CACHE)
            pose.mettre("Rire." + s, s=CACHE)
        else:
            pose.mettre("Oeil." + s, s=CACHE)
            pose.mettre(("Rire." if yeux == "rire" else "Dort.") + s)
            pose.mettre(("Dort." if yeux == "rire" else "Rire.") + s, s=CACHE)
    pose.mettre("Gueule", s=(1.0, 1.0, ouvre) if bouche != "fermee" else CACHE)
    if bouche != "crocs":
        pose.mettre("Crocs", s=CACHE)


def queue(pose, base, bout, forme=1.0, cote=0.0, bout_cote=0.0, crochet=0.0, onde=0.0, phase=0.0):
    """Angles au-dessus de l'horizontale, vers l'arrière, comptés dans le monde ; cote : vers sa gauche (degrés)."""
    n = M.QUEUE_N
    avant = None
    parent = pose.monde()["Corps"].to_3x3().normalized().to_quaternion()
    for i, name in enumerate(M.QUEUE_OS):
        u = i / (n - 1)
        angle = base + (bout - base) * (1.0 - (1.0 - u) ** forme) + crochet * max(0.0, (u - 0.5) / 0.5) ** 2
        angle += onde * math.sin(phase - i * 0.75) * (0.3 + 0.7 * u)
        lacet = cote + (bout_cote - cote) * u
        monde = rz(-lacet) @ rx(angle - M.QUEUE_REPOS)
        pose.mettre(name, q=parent.inverted() @ monde)
        parent = monde


AV = {s: M.TETES["AvPatte." + s] for s in "GD"}
AR = {s: M.TETES["ArPatte." + s] for s in "GD"}


def au_sol(pose, av=(0.0, 0.0, 0.0), ar=(0.0, 0.0, 0.0)):
    for s, x in (("G", 1.0), ("D", -1.0)):
        pose.pied("AvPatte." + s, AV[s] + Vector((av[0] * x, av[1], av[2])))
        pose.pied("ArPatte." + s, AR[s] + Vector((ar[0] * x, ar[1], ar[2])))


def assis(t=0.0):
    """Assis bien droit : l'arrière posé, pattes de devant jointes, la queue ramenée sur le côté."""
    pose = Pose()
    visage(pose)
    pose.mettre("Corps", t=(0.0, 0.015, -0.092), q=rx(-40.0))
    pose.mettre("Poitrine", q=rx(-4.0))
    pose.mettre("Tete", t=(0.0, 0.0, 0.0), q=rx(42.0) @ ry(5.0))
    for s, x in (("G", 1.0), ("D", -1.0)):
        pose.pied("AvPatte." + s, (0.046 * x, -0.050, 0.040))
        pose.pied("ArPatte." + s, (0.118 * x, 0.075, 0.036), rz(14.0 * x))
    queue(pose, base=-4.0, bout=12.0, cote=15.0, bout_cote=150.0)
    return pose


def debout(t=0.0):
    pose = Pose()
    visage(pose)
    pose.mettre("Tete", q=ry(4.0))
    au_sol(pose)
    queue(pose, base=60.0, bout=95.0, crochet=-40.0)
    return pose


def content(t=0.0):
    pose = assis()
    for s in "GD":
        pose.os["Oeil." + s] = (Vector(), Quaternion(), Vector(CACHE))
        pose.os["Rire." + s] = (Vector(), Quaternion(), UN)
    return pose


def face(t=0.0):
    return assis()


def couche(t=0.0):
    """Couché, pattes de devant étendues, tête droite."""
    pose = Pose()
    visage(pose)
    pose.mettre("Corps", t=(0.0, 0.0, -0.088))
    pose.mettre("Tete", t=(0.0, -0.01, 0.0), q=ry(-6.0) @ rz(6.0))
    for s, x in (("G", 1.0), ("D", -1.0)):
        pose.pied("AvPatte." + s, (0.058 * x, -0.165, 0.038))
        pose.pied("ArPatte." + s, (0.128 * x, 0.075, 0.036), rz(16.0 * x))
    queue(pose, base=-22.0, bout=8.0, cote=30.0, bout_cote=165.0)
    return pose
