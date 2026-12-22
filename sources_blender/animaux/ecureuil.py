# OrbMeka 0.0.9.2 (#324 « Animaux : la base », demande de l'utilisateur) : l'écureuil du monde.
# Le personnage « Écureuil » du menu (assets/characters/squirrel.glb : 17 900 triangles, 11 matières ; jamais modifié
# ici) est trop lourd pour vivre à 16 dans le monde. Ce script en fait la version « monde » :
# - assets/animals/ecureuil.glb : une seule pièce à squelette, une seule surface, environ 2 000 triangles, sans UV ; les
#   couleurs des matières deviennent des couleurs de sommets (COLOR_0, linéaires), une seule matière « Animal ». Chaque
#   pièce du personnage est un ellipsoïde : il est mesuré puis refait en plus léger (boules à facettes régulières,
#   calottes pour ce qui est posé sur une autre pièce : yeux, joues, museau, ventre…, queue refaite en un seul tube qui
#   enveloppe ses 22 tranches). Sans le gland-orbe turquoise du personnage ; en plus : deux petits bras (cachés dans le
#   corps au repos, ils relient les mains au corps dès qu'elles s'en éloignent) et un petit gland brun (la silhouette
#   de celui du personnage, en petit : fruit ovale, cupule, petite queue), porté par un os « Gland ».
#   Os : Corps (racine), Tete, Bras.G, Bras.D, Patte.G, Patte.D, Queue1 → Queue2 → Queue3 (ceux du personnage, aux
#   mêmes places), Gland (enfant de Bras.G). G : gauche de l'animal, à +X ; le visage regarde -Y dans Blender (+Z
#   dans Godot). Origine : au sol, sous le milieu du corps ; taille du personnage gardée (0,82 m : le jeu met à l'échelle).
#   Animations (30 images/s, sur place, en boucle) : repos (4 s), guet (2 s), marche (0,5 s), saut (0,4 s), mange (2 s),
#   grimpe (0,6 s, 0.0.9.5), caresse (2 s, 0.0.9.10 : il penche la tête contre la main), rale (1,2 s, 0.0.9.10 : une
#   petite tape : il tape du pied et râle),
#   dort (4 s). Chacune pose tous les os à chaque image ; le gland ne se voit que dans « mange » : ailleurs il est caché
#   (os Gland à l'échelle 0,001).
# - assets/animals/ecureuil_loin.glb : deux pièces figées, sans squelette, environ 500 triangles chacune, pour le dessin
#   en série : « Assis » (la pose de repos) et « Court » (le milieu du bond de saut, posé au sol).
# - ..\Blender\animaux.blend (hors du dépôt) : la scène (modèle léger, squelette, animations en pistes), pour l'ouvrir.
# Lancer, sans fenêtre (le script refuse de tourner dans un Blender ouvert : il repart d'une scène vide) :
#   & "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --factory-startup --python sources_blender\animaux\ecureuil.py
# Le dossier du jeu est trouvé d'après la place du script. Variables : ORBMEKA_GAME=<dossier du jeu> (pour l'imposer),
# ORBMEKA_SANS_EXPORT=1 (ne rien écrire : ni .glb, ni .blend), ORBMEKA_APERCUS=<dossier> (rendre les planches d'aperçu :
# une par animation, loin.png, comparaison.png, et la planche d'ensemble docs/idees/animaux/ecureuil_animations.png),
# ORBMEKA_PLANCHES=mange,ensemble (seulement ces planches, parmi : repos, guet, marche, saut, mange, dort, comparaison,
# loin, ensemble), ORBMEKA_BLEND=<fichier> (autre place pour le .blend).
# Relancé, il refait exactement les mêmes fichiers (.glb et images à l'octet près ; le .blend a le même contenu).
# Fait pour Blender 5.2.
import bpy, bmesh, json, math, os, struct, warnings, zlib
import numpy as np
from mathutils import Matrix, Quaternion, Vector


def _dossier_du_jeu():
    given = os.environ.get("ORBMEKA_GAME", "")
    if given:
        return os.path.abspath(given)
    try:
        return os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    except NameError:
        raise SystemExit("ecureuil.py : dossier du jeu inconnu (lancer avec --python, ou donner ORBMEKA_GAME).")


GAME = _dossier_du_jeu()
SOURCE = os.path.join(GAME, "assets", "characters", "squirrel.glb")
OUT = os.path.join(GAME, "assets", "animals")
BLEND = os.environ.get("ORBMEKA_BLEND", os.path.join(os.path.dirname(GAME), "Blender", "animaux.blend"))
DOCS = os.path.join(GAME, "docs", "idees", "animaux")
APERCUS = os.environ.get("ORBMEKA_APERCUS", "")
PLANCHES = [n for n in os.environ.get("ORBMEKA_PLANCHES", "").split(",") if n]
EXPORTER = os.environ.get("ORBMEKA_SANS_EXPORT") != "1"
FPS = 30
# Os, parents avant enfants (ordre des calculs et des numéros d'os dans les poids).
# 0.0.9.36 (#364) : « Paupieres » (enfant de Tete) : deux paupières à la couleur du poil et le trait des yeux fermés ;
# cachées dans la tête (échelle 0,001) quand il a les yeux ouverts, à leur taille quand il les ferme (_yeux).
ORDRE = ["Corps", "Tete", "Paupieres", "Bras.G", "Gland", "Bras.D", "Patte.G", "Patte.D", "Queue1", "Queue2", "Queue3"]
# Un bras : sa longueur, du milieu de la main à son bout caché dans le corps, et ses rayons (à la main, au bout), en m
# à la taille du modèle.
BRAS = 0.25
BRAS_RAYONS = (0.021, 0.026)
# Le gland qu'il tient en mangeant : longueur du fruit avec sa cupule (m, à la taille du modèle ; la petite queue
# dépasse en plus) et couleurs. Les couleurs sont celles qu'on voit à l'écran (rouge, vert, bleu de 0 à 1, comme
# Color() dans Godot) ; elles sont converties en linéaire pour les sommets.
GLAND_LONGUEUR = 0.062
GLAND_FRUIT = (0.62, 0.42, 0.20)  # brun clair ; variante proposée par l'utilisateur : fruit vert (0,45 0,60 0,25)
GLAND_CUPULE = (0.36, 0.22, 0.11)  # brun foncé : la cupule (le chapeau) et la petite queue
# Finesse de chaque pièce. Boules : nombre de divisions (8 × n² triangles). Calottes : (côtés, couronnes, jupe : elle
# s'enfonce dans la pièce qui la porte). Queue : (côtés, anneaux). None : pièce absente.
DETAIL = {
    "proche": {"tete": 7, "corps": 5, "cuisse": 4, "pied": 2, "main": 2, "bras": 6, "ventre": (14, 3, True),
               "museau": (12, 3, True), "oreille": (8, 2, True), "oreille_dedans": (8, 1, False), "touffe": (6, 2, False),
               "oeil": (12, 2, False), "iris": (10, 1, False), "reflet": (8, 2, False), "petit_reflet": (6, 1, False),
               "joue": (10, 1, False), "nez": (8, 2, False), "bouche": True, "queue": (12, 15), "gland": 8, "levee": 1.0},
    "loin": {"tete": 3, "corps": 3, "cuisse": 2, "pied": 1, "main": 1, "bras": 4, "ventre": (8, 2, False),
             "museau": (8, 2, False), "oreille": (6, 2, False), "oreille_dedans": None, "touffe": (4, 1, False),
             "oeil": (8, 1, False), "iris": None, "reflet": (4, 1, False), "petit_reflet": None,
             "joue": None, "nez": (4, 1, False), "bouche": False, "queue": (8, 8), "gland": None, "levee": 3.0},
}


# --- Petits outils ---------------------------------------------------------------------------------------------------

def lineaire(color):
    """Couleur d'écran (rouge, vert, bleu de 0 à 1) vers la couleur linéaire de Blender et des sommets."""
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in color)


def T(v):
    return Matrix.Translation(Vector(v))


def R4(q):
    return q.to_matrix().to_4x4()


# Rotations dans les axes de l'animal (X : sa gauche, Y : son dos, Z : le haut), en degrés.
def rx(deg):
    """Penché en avant (le haut va vers l'avant)."""
    return Quaternion((1.0, 0.0, 0.0), math.radians(deg))


def ry(deg):
    """Penché vers sa gauche."""
    return Quaternion((0.0, 1.0, 0.0), math.radians(deg))


def rz(deg):
    """Tourné vers sa gauche."""
    return Quaternion((0.0, 0.0, 1.0), math.radians(deg))


def doux(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3.0 - 2.0 * t)


def paliers(t, cles, periode):
    """Valeur à l'instant t d'une suite de poses tenues : entre deux clés (instant, valeur) on passe de l'une à l'autre
    en douceur ; deux clés de même valeur : la pose est tenue. En boucle sur `periode`."""
    t = t % periode
    count = len(cles)
    for index in range(count):
        t0, v0 = cles[index]
        t1, v1 = cles[(index + 1) % count]
        if index == count - 1:
            t1 += periode
        at = t if t >= cles[0][0] else t + periode
        if t0 <= at <= t1:
            return v0 + (v1 - v0) * doux((at - t0) / max(t1 - t0, 1e-9))
    return cles[0][1]


def courbe(u, cles):
    """Valeur à l'instant u (0 à 1, en boucle) d'une courbe lisse qui passe par les clés (instant, valeur)."""
    count = len(cles)

    def cle(index):
        turn, at = divmod(index, count)
        return cles[at][0] + turn, cles[at][1]

    u = u % 1.0
    if u < cles[0][0]:
        u += 1.0
    for index in range(count):
        u0, v0 = cle(index)
        u1, v1 = cle(index + 1)
        if u0 <= u <= u1:
            ua, va = cle(index - 1)
            ub, vb = cle(index + 2)
            m0 = (v1 - va) * (1.0 / (u1 - ua))
            m1 = (vb - v0) * (1.0 / (ub - u0))
            span = u1 - u0
            x = (u - u0) / span
            return (v0 * (2 * x ** 3 - 3 * x ** 2 + 1) + m0 * (span * (x ** 3 - 2 * x ** 2 + x))
                    + v1 * (-2 * x ** 3 + 3 * x ** 2) + m1 * (span * (x ** 3 - x ** 2)))
    return cles[0][1]


# --- Ellipsoïdes : chaque pièce du personnage en est un ------------------------------------------------------------

class Ellipsoide:
    def __init__(self, centre, axes, demi):
        self.centre = Vector(centre)
        self.axes = [Vector(a).normalized() for a in axes]
        self.demi = [float(d) for d in demi]

    def local(self, p):
        d = Vector(p) - self.centre
        return Vector([d.dot(self.axes[i]) / self.demi[i] for i in range(3)])

    def niveau(self, p):
        """1 sur la surface, moins dedans, plus dehors."""
        return self.local(p).length

    def point(self, n):
        return self.centre + sum((self.axes[i] * (self.demi[i] * n[i]) for i in range(3)), Vector())

    def normale(self, p):
        l = self.local(p)
        return sum((self.axes[i] * (l[i] / self.demi[i]) for i in range(3)), Vector()).normalized()

    def miroir(self):
        return Ellipsoide((-self.centre.x, self.centre.y, self.centre.z), [(-a.x, a.y, a.z) for a in self.axes], self.demi)

    def deplace(self, matrix):
        turn = matrix.to_quaternion()
        return Ellipsoide(matrix @ self.centre, [turn @ a for a in self.axes], self.demi)

    def decale(self, offset):
        return Ellipsoide(self.centre + offset, self.axes, self.demi)

    def sortie(self, p, d):
        """Distance le long du rayon p + t·d où l'on sort de l'ellipsoïde (None : le rayon ne le touche pas)."""
        u = self.local(p)
        v = Vector([d.dot(self.axes[i]) / self.demi[i] for i in range(3)])
        a = v.dot(v)
        b = u.dot(v)
        disc = b * b - a * (u.dot(u) - 1.0)
        return None if disc <= 0.0 else (-b + math.sqrt(disc)) / a


def ajuster(points):
    """L'ellipsoïde d'une pièce : droit dans les axes du modèle s'il convient, sinon selon ses axes propres."""
    pts = np.array(points)
    low = pts.min(axis=0)
    high = pts.max(axis=0)
    half = (high - low) * 0.5
    center = (high + low) * 0.5
    norm = np.sqrt((((pts - center) / half) ** 2).sum(axis=1))
    if norm.max() - norm.min() < 0.035:
        return Ellipsoide(center, [(1, 0, 0), (0, 1, 0), (0, 0, 1)], half)
    mean = pts.mean(axis=0)
    _, vecs = np.linalg.eigh(np.cov((pts - mean).T))
    local = (pts - mean) @ vecs
    low = local.min(axis=0)
    high = local.max(axis=0)
    center = mean + vecs @ ((high + low) * 0.5)
    return Ellipsoide(center, [vecs[:, i] for i in range(3)], (high - low) * 0.5)


# --- Lecture du personnage ------------------------------------------------------------------------------------------

def lire_personnage():
    """Lit squirrel.glb : rend (objet, squelette, pièces). Chaque pièce (sommets reliés) : son ellipsoïde, sa matière,
    sa couleur, l'os qu'elle suit, son rôle."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=SOURCE)
    made = [o for o in bpy.data.objects if o not in before]
    obj = max((o for o in made if o.type == "MESH"), key=lambda o: len(o.data.vertices))
    rig = next(o for o in made if o.type == "ARMATURE")
    for other in made:
        if other not in (obj, rig):
            bpy.data.objects.remove(other, do_unlink=True)
    mesh = obj.data
    world = obj.matrix_world.copy()
    colors = []
    for mat in mesh.materials:
        bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        colors.append(tuple(bsdf.inputs["Base Color"].default_value)[:3])
    names = [mat.name.split(".")[0] for mat in mesh.materials]
    groups = [g.name for g in obj.vertex_groups]
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bm.verts.ensure_lookup_table()
    seen = set()
    pieces = []
    for v in bm.verts:
        if v.index in seen:
            continue
        stack = [v]
        seen.add(v.index)
        comp = []
        while stack:
            cur = stack.pop()
            comp.append(cur)
            for edge in cur.link_edges:
                other = edge.other_vert(cur)
                if other.index not in seen:
                    seen.add(other.index)
                    stack.append(other)
        index = comp[0].link_faces[0].material_index
        share = {}
        for c in comp:
            for g in mesh.vertices[c.index].groups:
                share[groups[g.group]] = share.get(groups[g.group], 0.0) + g.weight
        pieces.append({"e": ajuster([list(world @ c.co) for c in comp]), "matiere": names[index], "couleur": colors[index],
                       "os": max(share, key=share.get), "sommets": len(comp)})
    bm.free()
    pieces.sort(key=lambda p: (-p["sommets"], p["e"].centre.x, p["e"].centre.z))
    return obj, rig, pieces


def ranger(pieces):
    """Le rôle de chaque pièce (tête, corps, œil…), d'après sa matière, son os et sa taille. Le gland-orbe du personnage
    (fruit, cupule, petite queue) n'est gardé que pour ses mesures : le petit gland brun en reprend la silhouette. Les
    pièces en double (gauche et droite) sont rendues exactement symétriques."""
    def biggest(found):
        return max(found, key=lambda p: p["sommets"])

    kept = list(pieces)
    for p in kept:
        p["role"] = ""
        p["cote"] = "G" if p["e"].centre.x >= 0.0 else "D"
    head = [p for p in kept if p["os"] == "Tete"]
    fur = biggest([p for p in head if p["matiere"] == "Ec_Fourrure"])
    muzzle = biggest([p for p in head if p["matiere"] == "Ec_Ventre"])
    for p in kept:
        m = p["matiere"]
        if m == "Ec_Gland":
            p["role"] = "gland_fruit"
        elif m == "Ec_Chapeau":
            p["role"] = "gland_cupule" if max(p["e"].demi) > 0.05 else "gland_queue"
        elif p["os"].startswith("Queue"):
            p["role"] = "queue"
        elif m == "Ec_Touffe":
            p["role"] = "touffe"
        elif p["os"] == "Tete":
            p["role"] = {"O_Yeux": "oeil", "O_Iris": "iris", "A_Joues_#ff8fa8": "joue", "A_Nez_#3a2530": "nez", "O_Bouche": "bouche"}.get(m, "")
            if m == "O_Reflet":
                p["role"] = "reflet" if max(p["e"].demi) > 0.01 else "petit_reflet"
            elif m == "Ec_Fourrure":
                p["role"] = "tete" if p is fur else "oreille"
            elif m == "Ec_Ventre":
                p["role"] = "museau" if p is muzzle else "oreille_dedans"
        elif p["os"] == "Corps":
            p["role"] = "corps" if m == "Ec_Fourrure" else "ventre"
        elif p["os"].startswith("Patte"):
            p["role"] = "cuisse" if max(p["e"].demi) > 0.08 else "pied"
        elif p["os"].startswith("Bras"):
            p["role"] = "main"
    counts = {}
    for p in kept:
        counts[p["role"]] = counts.get(p["role"], 0) + 1
    expected = {"tete": 1, "corps": 1, "ventre": 1, "museau": 1, "nez": 1, "oreille": 2, "oreille_dedans": 2, "touffe": 2, "oeil": 2,
                "iris": 2, "joue": 2, "reflet": 2, "petit_reflet": 2, "cuisse": 2, "pied": 2, "main": 2, "bouche": 12, "queue": 22,
                "gland_fruit": 1, "gland_cupule": 1, "gland_queue": 1}
    if counts != expected:
        raise SystemExit("ecureuil.py : le personnage a changé (pièces trouvées : %s)" % sorted(counts.items()))
    # Jumelles : la pièce de droite devient le miroir exact de celle de gauche.
    for p in kept:
        if p["role"] in ("oreille", "oreille_dedans", "touffe", "oeil", "iris", "joue", "cuisse", "pied", "main") and p["cote"] == "D":
            c = p["e"].centre
            twin = min((q for q in kept if q["role"] == p["role"] and q["cote"] == "G"), key=lambda q: (q["e"].centre - Vector((-c.x, c.y, c.z))).length)
            p["e"] = twin["e"].miroir()
            p["jumelle"] = twin
    return kept


# --- Formes légères ---------------------------------------------------------------------------------------------------

class Maille:
    """Sommets (place, normale, poids par os) et triangles (une couleur chacun) du modèle léger."""

    def __init__(self):
        self.points = []
        self.normales = []
        self.poids = []
        self.faces = []
        self.couleurs = []

    def sommet(self, p, n, poids):
        self.points.append(Vector(p))
        self.normales.append(Vector(n).normalized())
        self.poids.append(dict(poids))
        return len(self.points) - 1

    def face(self, a, b, c, couleur):
        pa, pb, pc = self.points[a], self.points[b], self.points[c]
        normal = (pb - pa).cross(pc - pa)
        if normal.length < 1e-12:
            return
        if normal.dot(self.normales[a] + self.normales[b] + self.normales[c]) < 0.0:
            b, c = c, b
        self.faces.append((a, b, c))
        self.couleurs.append(tuple(couleur))

    def ajouter(self, other, miroir=False):
        """Ajoute une autre maille ; miroir : retournée de gauche à droite (les os .G deviennent .D)."""
        base = len(self.points)
        for p, n, w in zip(other.points, other.normales, other.poids):
            if miroir:
                swapped = {}
                for bone, value in w.items():
                    swapped[bone[:-1] + ("D" if bone.endswith("G") else "G") if bone[-2:] in (".G", ".D") else bone] = value
                self.sommet((-p.x, p.y, p.z), (-n.x, n.y, n.z), swapped)
            else:
                self.sommet(p, n, w)
        for (a, b, c), color in zip(other.faces, other.couleurs):
            self.faces.append((base + a, base + c, base + b) if miroir else (base + a, base + b, base + c))
            self.couleurs.append(color)


_BOULES = {}


def boule_unite(n):
    """Sphère de rayon 1 en 8 × n² triangles réguliers (un octaèdre divisé) : symétrique dans les trois sens."""
    if n in _BOULES:
        return _BOULES[n]
    points = []
    index = {}
    faces = []

    def vertex(v):
        key = (round(v.x, 6) + 0.0, round(v.y, 6) + 0.0, round(v.z, 6) + 0.0)
        if key not in index:
            index[key] = len(points)
            points.append(v)
        return index[key]

    for sx in (1.0, -1.0):
        for sy in (1.0, -1.0):
            for sz in (1.0, -1.0):
                grid = {}
                for i in range(n + 1):
                    for j in range(n + 1 - i):
                        k = n - i - j
                        grid[(i, j)] = vertex(Vector((sx * math.sin(math.pi * 0.5 * i / n), sy * math.sin(math.pi * 0.5 * j / n),
                                                      sz * math.sin(math.pi * 0.5 * k / n))).normalized())
                for i in range(n):
                    for j in range(n - i):
                        faces.append((grid[(i, j)], grid[(i + 1, j)], grid[(i, j + 1)]))
                        if i + j < n - 1:
                            faces.append((grid[(i + 1, j)], grid[(i + 1, j + 1)], grid[(i, j + 1)]))
    _BOULES[n] = (points, faces)
    return _BOULES[n]


def boule(maille, e, n, couleur, poids):
    """Un ellipsoïde entier ; un peu gonflé : ses facettes passent sous la vraie surface, il garde ainsi sa taille."""
    points, faces = boule_unite(n)
    swell = 1.0 + 0.6 * (1.0 - math.cos(math.pi / (4.0 * n)))
    made = [maille.sommet(e.point(d * swell), e.normale(e.point(d)), poids) for d in points]
    for a, b, c in faces:
        maille.face(made[a], made[b], made[c], couleur)


def calotte(maille, e, hote, cotes, couronnes, couleur, poids, jupe=0.0, levee=0.002):
    """La partie visible d'un ellipsoïde posé sur un autre (« hote » : œil sur la tête, ventre sur le corps…) : de son
    sommet (le point le plus dehors) au contour où il entre dans l'hôte, en `couronnes` rangs de faces. Le contour
    est relevé de `levee` au-dessus de l'hôte (jamais sous ses facettes) ; avec une jupe, il reste sur l'hôte et un
    rang de plus s'y enfonce de `jupe` : aucun jour, même de près."""
    out = hote.normale(e.centre)
    if max(e.demi) / min(e.demi) < 1.15:
        # Presque une sphère : son sommet est droit au-dessus de l'hôte.
        radius = sum(e.demi) / 3.0
        e3 = out
        helper = Vector((0.0, 0.0, 1.0)) if abs(e3.z) < 0.9 else Vector((1.0, 0.0, 0.0))
        e1 = helper.cross(e3).normalized()
        sizes = (radius, radius, radius)
    else:
        top = max(range(3), key=lambda i: abs(e.axes[i].dot(out)))
        e3 = e.axes[top] * (1.0 if e.axes[top].dot(out) > 0.0 else -1.0)
        first, second = sorted((i for i in range(3) if i != top), key=lambda i: -e.demi[i])
        e1 = e.axes[first].copy()
        if e1[max(range(3), key=lambda i: abs(e1[i]))] < 0.0:
            e1 = -e1
        sizes = (e.demi[first], e.demi[second], e.demi[top])
    e2 = e3.cross(e1).normalized()

    def at(lat, around):
        return e.centre + e1 * (sizes[0] * math.cos(lat) * math.cos(around)) + e2 * (sizes[1] * math.cos(lat) * math.sin(around)) + e3 * (sizes[2] * math.sin(lat))

    def depth(p):
        level = hote.niveau(p)
        return (1.0 - level) * (p - hote.centre).length / max(level, 1e-6)

    def find(around, start, wanted):
        """Latitude (en descendant depuis `start`) où la pièce est enfoncée de `wanted` dans l'hôte."""
        step = math.radians(3.0)
        lat = start
        while lat - step > math.radians(-88.0):
            if depth(at(lat - step, around)) >= wanted:
                low, high = lat - step, lat
                for _ in range(24):
                    mid = (low + high) * 0.5
                    if depth(at(mid, around)) >= wanted:
                        low = mid
                    else:
                        high = mid
                return (low + high) * 0.5
            lat -= step
        return lat

    if hote.niveau(at(math.pi * 0.5, 0.0)) < 1.0:
        raise SystemExit("ecureuil.py : une pièce est cachée dans celle qui la porte")
    pole = maille.sommet(at(math.pi * 0.5, 0.0), e3, poids)
    rings = []
    for band in range(1, couronnes + (2 if jupe > 0.0 else 1)):
        ring = []
        for side in range(cotes):
            around = math.tau * side / cotes
            edge = find(around, math.pi * 0.5, 0.0)
            if band <= couronnes:
                lat = math.pi * 0.5 - (math.pi * 0.5 - edge) * band / couronnes
                p = at(lat, around)
                normal = e.normale(p)
                if band == couronnes and jupe <= 0.0:
                    p = p + hote.normale(p) * levee
            else:
                p = at(find(around, edge, jupe), around)
                normal = e.normale(p)
            ring.append(maille.sommet(p, normal, poids))
        rings.append(ring)
    for side in range(cotes):
        maille.face(pole, rings[0][side], rings[0][(side + 1) % cotes], couleur)
    for upper, lower in zip(rings, rings[1:]):
        for side in range(cotes):
            after = (side + 1) % cotes
            maille.face(upper[side], lower[side], lower[after], couleur)
            maille.face(upper[side], lower[after], upper[after], couleur)


def chemin_queue(tranches, corps):
    """Les tranches de la queue rangées de la base (contre le corps) au bout."""
    left = list(tranches)
    current = min(left, key=lambda p: p["e"].centre.z)
    path = [current]
    left.remove(current)
    while left:
        current = min(left, key=lambda p: (p["e"].centre - path[-1]["e"].centre).length)
        path.append(current)
        left.remove(current)
    return path


def queue(maille, tranches, cotes, anneaux):
    """La queue en un seul tube : l'enveloppe de ses tranches (des boules qui se recouvrent), en anneaux le long de son
    chemin, plus serrés là où elle tourne ; un anneau pile à la limite du bout clair. Poids : chaque sommet selon sa
    place le long de la queue, entre Queue1, Queue2 et Queue3 (comme le personnage). Rend la longueur du chemin."""
    centers = [p["e"].centre for p in tranches]
    lengths = [0.0]
    for index in range(1, len(centers)):
        lengths.append(lengths[-1] + (centers[index] - centers[index - 1]).length)
    total = lengths[-1]

    def place(s):
        if s <= 0.0:
            return centers[0] + (centers[1] - centers[0]).normalized() * s
        if s >= total:
            return centers[-1] + (centers[-1] - centers[-2]).normalized() * (s - total)
        for index in range(1, len(centers)):
            if lengths[index] >= s:
                return centers[index - 1].lerp(centers[index], (s - lengths[index - 1]) / (lengths[index] - lengths[index - 1]))

    def tangent(s):
        return (place(s + 0.04) - place(s - 0.04)).normalized()

    def leave(p, d):
        """Où le rayon p + t·d sort de la réunion des tranches : (distance, tranche de sortie)."""
        reach = 0.0
        last = None
        for _ in range(64):
            best = None
            probe = p + d * (reach + 1e-5)
            for slice_ in tranches:
                if slice_["e"].niveau(probe) < 1.0:
                    out = slice_["e"].sortie(p, d)
                    if out is not None and (best is None or out > best[0]):
                        best = (out, slice_)
            if best is None or best[0] <= reach + 1e-7:
                break
            reach, last = best
        return reach, last

    # La limite du bout clair : là où la dernière tranche de fourrure et la première tranche claire se croisent.
    light = next(i for i in range(len(tranches)) if tranches[i]["matiere"] != tranches[0]["matiere"])
    gap = lengths[light] - lengths[light - 1]
    ra, rb = tranches[light - 1]["e"].demi[1], tranches[light]["e"].demi[1]
    limit = lengths[light - 1] + max(0.3 * gap, min(1.4 * gap, (gap * gap + ra * ra - rb * rb) / (2.0 * gap)))
    # Anneaux : un pour le bout rond de la base, un pour celui du bout, les autres le long du chemin (plus serrés dans
    # les tournants) : de la base à la limite du bout clair (un anneau pile dessus), puis jusqu'au bout.
    main = anneaux - 2
    tip = max(1, round((main - 1) * (total - limit) / total))
    steps = 240
    cost = [0.0]
    for index in range(steps):
        s0 = limit * index / steps
        s1 = limit * (index + 1) / steps
        turn = tangent(s0).angle(tangent(s1))
        cost.append(cost[-1] + (s1 - s0) / 0.1 + turn / math.radians(16.0))
    spots = [-tranches[0]["e"].demi[1] * math.sin(math.radians(50.0))]
    for ring in range(main - tip):
        wanted = cost[-1] * ring / (main - tip - 1)
        index = next(i for i in range(1, steps + 1) if cost[i] >= wanted - 1e-9) if ring else 0
        if ring:
            index = index - 1 + (wanted - cost[index - 1]) / max(cost[index] - cost[index - 1], 1e-9)
        spots.append(limit * min(index, steps) / steps)
    spots += [limit + (total - limit) * ring / tip for ring in range(1, tip + 1)]
    spots.append(total + tranches[-1]["e"].demi[1] * math.sin(math.radians(50.0)))
    centres = [place(s) for s in spots]
    tangents = [tangent(max(0.0, min(total, s))) for s in spots]
    side_x = Vector((1.0, 0.0, 0.0))

    def weights(s):
        share = max(0.0, min(1.0, s / total)) * 3.0 - 0.5
        low = max(0, min(2, int(math.floor(share))))
        high = min(2, low + 1)
        t = max(0.0, min(1.0, share - low))
        if high == low or t <= 0.0:
            return {"Queue%d" % (low + 1): 1.0}
        return {"Queue%d" % (low + 1): 1.0 - t, "Queue%d" % (high + 1): t}

    rings = []
    for ring, (centre, along, s) in enumerate(zip(centres, tangents, spots)):
        back = along.cross(side_x).normalized()
        made = []
        for side in range(cotes):
            angle = math.tau * side / cotes
            d = side_x * math.cos(angle) + back * math.sin(angle)
            reach, slice_ = leave(centre, d)
            normal = slice_["e"].normale(centre + d * reach)
            # Dans le creux du tournant, les anneaux voisins se croiseraient : chacun s'arrête avant le plan du voisin.
            for other, sign in ((ring - 1, 1.0), (ring + 1, -1.0)):
                if 0 <= other < len(spots):
                    slope = d.dot(tangents[other])
                    side_now = (centre + d * reach - centres[other]).dot(tangents[other]) * sign
                    if side_now < 0.006 and abs(slope) > 1e-9:
                        limit_reach = (sign * 0.006 - (centre - centres[other]).dot(tangents[other])) / slope
                        if 0.0 < limit_reach < reach:
                            reach = limit_reach
            made.append(maille.sommet(centre + d * reach, normal, weights(s)))
        rings.append(made)
    colour = [tranches[0]["couleur"] if (spots[i] + spots[i + 1]) * 0.5 < limit else tranches[-1]["couleur"] for i in range(len(spots) - 1)]
    for index, (lower, upper) in enumerate(zip(rings, rings[1:])):
        for side in range(cotes):
            after = (side + 1) % cotes
            maille.face(lower[side], lower[after], upper[after], colour[index])
            maille.face(lower[side], upper[after], upper[side], colour[index])
    for ring, direction, s, color in ((rings[0], -tangent(0.0), 0.0, tranches[0]["couleur"]), (rings[-1], tangent(total), total, tranches[-1]["couleur"])):
        reach, slice_ = leave(place(s), direction)
        pole = maille.sommet(place(s) + direction * reach, direction, weights(s))
        for side in range(cotes):
            maille.face(pole, ring[side], ring[(side + 1) % cotes], color)
    return total


def bras(maille, main, epaule, cotes, n, poids):
    """Une main (la boule du personnage) et son petit bras : un cône qui part de la main (où il est fin) vers l'épaule,
    long de BRAS. Au repos il est caché dans le corps ; quand la main s'éloigne, il la relie au corps. Rend (axe,
    points du bout caché)."""
    e = main["e"]
    boule(maille, e, n, main["couleur"], poids)
    axis = (epaule - e.centre).normalized()
    helper = Vector((1.0, 0.0, 0.0))
    u = helper.cross(axis).normalized()
    v = axis.cross(u)
    rings = []
    for along, radius in ((0.012, BRAS_RAYONS[0]), (BRAS, BRAS_RAYONS[1])):
        ring = []
        for side in range(cotes):
            angle = math.tau * (side + 0.5) / cotes
            out = u * math.cos(angle) + v * math.sin(angle)
            ring.append(maille.sommet(e.centre + axis * along + out * radius, out, poids))
        rings.append(ring)
    end = maille.sommet(e.centre + axis * (BRAS + 0.012), axis, poids)
    for side in range(cotes):
        after = (side + 1) % cotes
        maille.face(rings[0][side], rings[0][after], rings[1][after], main["couleur"])
        maille.face(rings[0][side], rings[1][after], rings[1][side], main["couleur"])
        maille.face(end, rings[1][side], rings[1][after], main["couleur"])
    return axis, [maille.points[index].copy() for index in rings[1]]


def bouche(maille, morceaux, museau, levee):
    """La bouche en « w » : un fin ruban posé sur le museau, qui suit ses douze petits morceaux."""
    points = sorted((p["e"].centre for p in morceaux), key=lambda c: c.x)
    count = len(points)
    points = [(points[i] + Vector((-points[count - 1 - i].x, points[count - 1 - i].y, points[count - 1 - i].z))) * 0.5 for i in range(count)]
    points = [points[0] + (points[0] - points[1]).normalized() * 0.004] + points + [points[-1] + (points[-1] - points[-2]).normalized() * 0.004]
    width = 2.0 * min(morceaux[0]["e"].demi)
    color = morceaux[0]["couleur"]
    pairs = []
    for index, p in enumerate(points):
        surface = museau.centre + (p - museau.centre) / museau.niveau(p)
        normal = museau.normale(surface)
        along = (points[min(index + 1, len(points) - 1)] - points[max(index - 1, 0)]).normalized()
        across = normal.cross(along).normalized()
        half = width * (0.25 if index in (0, len(points) - 1) else 0.5)
        pairs.append([maille.sommet(surface + normal * levee + across * sign * half, normal, {"Tete": 1.0}) for sign in (1.0, -1.0)])
    for a, b in zip(pairs, pairs[1:]):
        maille.face(a[0], a[1], b[1], color)
        maille.face(a[0], b[1], b[0], color)


def paupieres(maille, yeux, tete, trait, reflets=()):
    """0.0.9.36 (#364) : les yeux fermés : sur chaque œil, une paupière (l'œil un peu plus gros, à la couleur de la tête) et
    un fin trait en arc ; elle est assez bombée pour couvrir les reflets. Tout est porté par l'os « Paupieres »."""
    poids = {"Paupieres": 1.0}
    for eye in yeux:
        e = eye["e"]
        out = tete["e"].normale(e.centre)
        up = (Vector((0.0, 0.0, 1.0)) - out * out.z).normalized()
        side = up.cross(out).normalized()

        def etendue(piece, axis):
            return math.sqrt(sum((piece.demi[i] * piece.axes[i].dot(axis)) ** 2 for i in range(3)))

        wide, high = etendue(e, side), etendue(e, up)
        thick = etendue(e, out) * 1.08
        for glint in reflets:
            g = glint["e"]
            offset = g.centre - e.centre
            if offset.length > 1.5 * max(e.demi):
                continue
            away = min((offset.dot(side) / (wide * 1.12)) ** 2 + (offset.dot(up) / (high * 1.12)) ** 2, 0.6)
            thick = max(thick, (offset.dot(out) + etendue(g, out) + 0.0035) / math.sqrt(1.0 - away))
        lid = Ellipsoide(e.centre, [side, up, out], Vector((wide * 1.12, high * 1.12, thick)))
        calotte(maille, lid, tete["e"], 16, 4, tete["couleur"], poids, 0.0, 0.003)
        points = []
        for index in range(9):
            a = -1.0 + index / 4.0
            start = e.centre + side * (0.80 * wide * a) + up * (high * (-0.34 + 0.34 * a * a))
            points.append(start + out * lid.sortie(start, out))
        pairs = []
        for index, p in enumerate(points):
            normal = lid.normale(p)
            along = (points[min(index + 1, 8)] - points[max(index - 1, 0)]).normalized()
            across = normal.cross(along).normalized()
            half = 0.10 * high * (0.35 if index in (0, 8) else 1.0)
            pairs.append([maille.sommet(p + normal * 0.0018 + across * sign * half, normal, poids) for sign in (1.0, -1.0)])
        for a, b in zip(pairs, pairs[1:]):
            maille.face(a[0], a[1], b[1], trait)
            maille.face(a[0], b[1], b[0], trait)


def gland(maille, centre, cotes, fruit, cupule, tige):
    """Le gland qu'il tient en mangeant : la silhouette du gland du personnage (ses trois pièces mesurées : `fruit`
    ovale, `cupule` qui en couvre le tiers du haut, petite queue `tige` un peu penchée), en petit et en brun. Il tient
    debout, son milieu sur `centre` (la tête de l'os Gland) : un tour de `cotes` côtés pour le fruit (3 rangs) et pour
    la cupule (3 rangs), une queue à 3 côtés."""
    def tour(e):
        """(rayon, demi-hauteur, hauteur du milieu) d'une pièce ronde debout."""
        up = max(range(3), key=lambda i: abs(e.axes[i].z))
        return sum(e.demi[i] for i in range(3) if i != up) * 0.5, e.demi[up], e.centre.z

    fruit_r, fruit_h, fruit_z = tour(fruit)
    cap_r, cap_h, cap_z = tour(cupule)
    low, high = fruit_z - fruit_h, cap_z + cap_h
    scale = GLAND_LONGUEUR / (high - low)
    middle = Vector((fruit.centre.x, fruit.centre.y, (low + high) * 0.5))
    weights = {"Gland": 1.0}
    fruit_color, cap_color = lineaire(GLAND_FRUIT), lineaire(GLAND_CUPULE)

    def place(p):
        return centre + (Vector(p) - middle) * scale

    def rang(radius, half, z, lat):
        """Un rang de sommets à la latitude `lat` d'une pièce ronde (un seul sommet aux pôles)."""
        if abs(abs(lat) - math.pi * 0.5) < 1e-6:
            return [maille.sommet(place((middle.x, middle.y, z + math.copysign(half, lat))), (0.0, 0.0, math.copysign(1.0, lat)), weights)]
        row = []
        for side in range(cotes):
            angle = math.tau * side / cotes
            out = Vector((math.cos(angle), math.sin(angle), 0.0))
            normal = out * (math.cos(lat) / radius) + Vector((0.0, 0.0, math.sin(lat) / half))
            row.append(maille.sommet(place(middle + out * (radius * math.cos(lat)) + Vector((0.0, 0.0, z + half * math.sin(lat) - middle.z))), normal, weights))
        return row

    def bandes(rows, color):
        for lower, upper in zip(rows, rows[1:]):
            for side in range(cotes):
                after = (side + 1) % cotes
                if len(lower) == 1:
                    maille.face(lower[0], upper[side], upper[after], color)
                elif len(upper) == 1:
                    maille.face(upper[0], lower[side], lower[after], color)
                else:
                    maille.face(lower[side], lower[after], upper[after], color)
                    maille.face(lower[side], upper[after], upper[side], color)

    # La hauteur où la cupule sort du fruit : en dessous on voit le fruit, au-dessus la cupule.
    under, over = cap_z - cap_h, min(cap_z, fruit_z + fruit_h)
    for _ in range(40):
        z = (under + over) * 0.5
        inside = cap_r * math.sqrt(max(0.0, 1.0 - ((z - cap_z) / cap_h) ** 2)) < fruit_r * math.sqrt(max(0.0, 1.0 - ((z - fruit_z) / fruit_h) ** 2))
        under, over = (z, over) if inside else (under, z)
    edge = (under + over) * 0.5
    bandes([rang(fruit_r, fruit_h, fruit_z, math.radians(lat)) for lat in (-90.0, -45.0, 0.0)]
           + [rang(fruit_r, fruit_h, fruit_z, math.asin((edge - fruit_z) / fruit_h))], fruit_color)
    bandes([rang(cap_r, cap_h, cap_z, math.asin((edge - cap_z) / cap_h))]
           + [rang(cap_r, cap_h, cap_z, math.radians(lat)) for lat in (0.0, 50.0, 90.0)], cap_color)
    # La petite queue : elle part de l'intérieur de la cupule.
    along = max(range(3), key=lambda i: tige.demi[i])
    axis = tige.axes[along] * (1.0 if tige.axes[along].z > 0.0 else -1.0)
    thick = sorted(tige.demi)[1]
    u = Vector((0.0, 1.0, 0.0)).cross(axis).normalized()
    v = axis.cross(u)
    rows = []
    for share, radius in ((-0.3, 1.0), (0.72, 0.8)):
        row = []
        for side in range(3):
            angle = math.tau * side / 3.0
            out = u * math.cos(angle) + v * math.sin(angle)
            row.append(maille.sommet(place(tige.centre + axis * (tige.demi[along] * share) + out * (thick * radius)), out, weights))
        rows.append(row)
    tip = maille.sommet(place(tige.centre + axis * tige.demi[along]), axis, weights)
    for side in range(3):
        after = (side + 1) % 3
        maille.face(rows[0][side], rows[0][after], rows[1][after], cap_color)
        maille.face(rows[0][side], rows[1][after], rows[1][side], cap_color)
        maille.face(tip, rows[1][side], rows[1][after], cap_color)


def construire(pieces, tetes_os, niveau):
    """Le modèle léger, dans le repère du personnage : rend (maille, repères). `niveau` : « proche » ou « loin »."""
    detail = DETAIL[niveau]
    lift = detail["levee"]
    maille = Maille()
    marks = {}

    def all_(role):
        return [p for p in pieces if p["role"] == role]

    def one(role):
        return all_(role)[0]

    def nearest(role, p):
        return min(all_(role), key=lambda q: (q["e"].centre - p["e"].centre).length)

    def bone(p):
        return {"tete": "Tete", "corps": "Corps", "ventre": "Corps", "cuisse": "Patte." + p["cote"], "pied": "Patte." + p["cote"],
                "main": "Bras." + p["cote"]}.get(p["role"], "Tete")

    def twins(role, build):
        """Les pièces en double : celle de gauche est faite, celle de droite est son miroir."""
        for p in all_(role):
            if p["cote"] == "G" or "jumelle" not in p:
                part = Maille()
                build(part, p)
                maille.ajouter(part)
                if any(q.get("jumelle") is p for q in pieces):
                    maille.ajouter(part, miroir=True)

    def cap(role, host_role, levee, jupe=0.0):
        spec = detail[role]
        if spec is None:
            return
        twins(role, lambda part, p: calotte(part, p["e"], nearest(host_role, p)["e"], spec[0], spec[1], p["couleur"], {bone(p): 1.0},
                                             jupe if spec[2] else 0.0, levee * lift))

    for role in ("corps", "tete"):
        p = one(role)
        boule(maille, p["e"], detail[role], p["couleur"], {bone(p): 1.0})
    cap("ventre", "corps", 0.002, 0.012)
    for role in ("cuisse", "pied"):
        twins(role, lambda part, p: boule(part, p["e"], detail[role], p["couleur"], {bone(p): 1.0}))
    for p in all_("main"):
        if p["cote"] == "G":
            part = Maille()
            axis, end = bras(part, p, tetes_os["Bras.G"], detail["bras"], detail["main"], {"Bras.G": 1.0})
            maille.ajouter(part)
            maille.ajouter(part, miroir=True)
            marks["axe_bras.G"] = axis
            marks["axe_bras.D"] = Vector((-axis.x, axis.y, axis.z))
            marks["bout_bras.G"] = end
            marks["bout_bras.D"] = [Vector((-q.x, q.y, q.z)) for q in end]
    slices = chemin_queue(all_("queue"), one("corps"))
    marks["longueur_queue"] = queue(maille, slices, detail["queue"][0], detail["queue"][1])
    cap("museau", "tete", 0.002, 0.012)
    cap("oreille", "tete", 0.002, 0.01)
    cap("oreille_dedans", "oreille", 0.0015)
    cap("touffe", "oreille", 0.0015)
    cap("joue", "tete", 0.002)
    cap("oeil", "tete", 0.0025)
    cap("iris", "oeil", 0.0015)
    cap("reflet", "oeil", 0.0015)
    cap("petit_reflet", "oeil", 0.0015)
    cap("nez", "museau", 0.0015)
    if detail["bouche"]:
        bouche(maille, all_("bouche"), one("museau")["e"], 0.0015)
    eyes = [p["e"].centre for p in all_("oeil")]
    marks["paupieres"] = Vector((0.0, eyes[0].y, eyes[0].z))
    if detail["bouche"]:
        paupieres(maille, all_("oeil"), one("tete"), all_("bouche")[0]["couleur"], all_("reflet") + all_("petit_reflet"))
    # Le gland : entre les deux mains, juste devant elles (là où le personnage tient le sien).
    hand = next(p for p in all_("main") if p["cote"] == "G")["e"]
    marks["gland"] = Vector((0.0, hand.centre.y - hand.demi[1] - 0.012, hand.centre.z))
    if detail["gland"]:
        gland(maille, marks["gland"], detail["gland"], one("gland_fruit")["e"], one("gland_cupule")["e"], one("gland_queue")["e"])
    # Repères pour les animations.
    for role in ("corps", "ventre", "tete", "museau"):
        marks[role] = one(role)["e"].centre.copy()
    for role in ("main", "cuisse", "pied"):
        for p in all_(role):
            marks["%s.%s" % (role, p["cote"])] = p["e"].centre.copy()
    mouth = sum((p["e"].centre for p in all_("bouche")), Vector()) / len(all_("bouche"))
    marks["bouche"] = Vector((0.0, mouth.y, mouth.z))
    body = one("corps")["e"]
    marks["poitrine"] = body.centre + Vector((0.0, 0.0, body.demi[2]))
    marks["ellipsoides"] = {"corps": body, "tete": one("tete")["e"]}
    return maille, marks


# --- Le modèle (hors de Blender) : squelette au repos, sommets, repères ---------------------------------------------

class Modele:
    def __init__(self, maille, marks, squelette, offset):
        """Tout est décalé de `offset` : l'origine vient au sol, sous le milieu du corps."""
        self.parent = dict(squelette["parent"])
        self.tete = {name: head + offset for name, head in squelette["tete"].items()}
        self.repos = {name: T(offset) @ rest for name, rest in squelette["repos"].items()}
        self.r = {}
        for key, value in marks.items():
            if key == "ellipsoides":
                self.e = {name: e.decale(offset) for name, e in value.items()}
            elif isinstance(value, Vector) and not key.startswith("axe_"):
                self.r[key] = value + offset
            elif isinstance(value, list):
                self.r[key] = [point + offset for point in value]
            else:
                self.r[key] = value
        self.maille = maille
        self.points = np.array([list(p + offset) for p in maille.points])
        self.normales = np.array([list(n) for n in maille.normales])
        self.faces = list(maille.faces)
        self.couleurs = list(maille.couleurs)
        count = len(maille.points)
        self.os_index = np.zeros((count, 4), dtype=np.int64)
        self.os_poids = np.zeros((count, 4))
        for index, weights in enumerate(maille.poids):
            total = sum(weights.values())
            for slot, (bone, value) in enumerate(sorted(weights.items(), key=lambda item: -item[1])[:4]):
                self.os_index[index, slot] = ORDRE.index(bone)
                self.os_poids[index, slot] = value / total
        # Sommets de chaque os (pièces rigides) : pour poser une patte au sol.
        self.sommets_os = {name: self.points[(self.os_index[:, 0] == i) & (self.os_poids[:, 0] > 0.999)] for i, name in enumerate(ORDRE)}

    def deformer(self, monde):
        """Les sommets posés (et leurs normales) : chaque sommet suit ses os (mélange linéaire, comme Blender et Godot)."""
        mats = np.array([[list(row) for row in monde[name]] for name in ORDRE])
        homo = np.concatenate([self.points, np.ones((len(self.points), 1))], axis=1)
        points = np.zeros((len(self.points), 3))
        normals = np.zeros((len(self.points), 3))
        for slot in range(4):
            chosen = mats[self.os_index[:, slot]]
            weight = self.os_poids[:, slot][:, None]
            points += weight * np.einsum("nij,nj->ni", chosen, homo)[:, :3]
            normals += weight * np.einsum("nij,nj->ni", chosen[:, :3, :3], self.normales)
        normals /= np.maximum(np.linalg.norm(normals, axis=1)[:, None], 1e-12)
        return points, normals


class Pose:
    """Une pose : pour chaque os, le déplacement de sa pièce depuis le repos (matrice, dans le repère du modèle)."""

    def __init__(self, modele):
        self.m = modele
        self.monde = {}

    def _parent(self, name):
        parent = self.m.parent[name]
        if parent is None:
            return Matrix.Identity(4)
        if parent not in self.monde:
            self.monde[parent] = self._parent(parent)
        return self.monde[parent]

    def local(self, name, rotation=None, decalage=(0.0, 0.0, 0.0), echelle=1.0):
        """L'os tourne autour de sa tête et se décale, par rapport à son parent (axes de l'animal portés par le parent)."""
        head = self.m.tete[name]
        turn = R4(rotation) if rotation is not None else Matrix.Identity(4)
        self.monde[name] = self._parent(name) @ T(decalage) @ T(head) @ turn @ Matrix.Scale(echelle, 4) @ T(-head)

    def tourner(self, name, rotation):
        """L'os reste attaché à son parent ; sa pièce prend cette rotation dans le monde (depuis le repos)."""
        self.local(name, self._parent(name).to_quaternion().inverted() @ rotation)

    def placer(self, name, point_repos, point_monde, rotation=None, echelle=1.0):
        """La pièce de l'os est posée dans le monde : son point `point_repos` arrive à `point_monde`, tournée de `rotation`."""
        turn = R4(rotation) if rotation is not None else Matrix.Identity(4)
        self.monde[name] = T(point_monde) @ turn @ Matrix.Scale(echelle, 4) @ T(-Vector(point_repos))

    def bas(self, name):
        """Hauteur du point le plus bas de la pièce de l'os."""
        m = self.monde[name]
        row = np.array(list(m[2]))
        return float((self.m.sommets_os[name] @ row[:3]).min() + row[3])

    def au_sol(self, name, hauteur=0.0, seulement_dessous=False):
        """Monte ou descend la pièce pour que son point le plus bas soit à `hauteur` (seulement_dessous : seulement si
        elle passait dessous)."""
        low = self.bas(name)
        if seulement_dessous and low >= hauteur:
            return
        self.monde[name] = T((0.0, 0.0, hauteur - low)) @ self.monde[name]

    def finir(self):
        # 0.0.9.36 : les yeux ouverts, sauf si la pose les ferme (_yeux).
        if "Gland" in ORDRE and "Paupieres" not in self.monde:
            _yeux(self, True)
        for name in ORDRE:
            if name not in self.monde:
                self.monde[name] = self._parent(name)
        return self

    def canaux(self):
        """Pour chaque os : (déplacement, rotation, échelle) dans son repère de Blender (par rapport à son parent)."""
        made = {}
        for name in ORDRE:
            parent = self.m.parent[name]
            delta = self.monde[parent].inverted() @ self.monde[name] if parent else self.monde[name]
            rest = self.m.repos[name]
            made[name] = (rest.inverted() @ delta @ rest).decompose()
        return made


# --- Les animations ---------------------------------------------------------------------------------------------------
# Chaque fonction rend la pose à l'instant t (secondes). Tout est sur place : la racine (Corps) ne bouge que de haut en
# bas. Les pattes sont posées dans le monde (au sol, à hauteur 0), le corps passe au-dessus.

def _cacher_gland(pose):
    pose.local("Gland", echelle=0.001)


def _yeux(pose, ouverts):
    """0.0.9.36 : les yeux ouverts (paupières cachées dans la tête) ou fermés."""
    pose.local("Paupieres", echelle=0.001 if ouverts else 1.0)


def _cligne(t, *moments):
    """Vrai le temps d'un clignement (0,1 s) à chacun de ces moments (s)."""
    return any(a <= t < a + 0.1 for a in moments)


def _bras_vers(pose, cote, main, ancre=None, hauteur=None):
    """Pose une main à `main` (son milieu) ; son petit bras part vers `ancre` (un point du corps posé ; sinon le
    haut de la poitrine). hauteur : le bas de la main est mis pile à cette hauteur."""
    m = pose.m
    sign = 1.0 if cote == "G" else -1.0
    if ancre is None:
        ancre = pose.monde["Corps"] @ (m.tete["Bras." + cote] + Vector((sign * 0.004, 0.02, -0.03)))
    toward = (ancre - main).normalized()
    pose.placer("Bras." + cote, m.r["main." + cote], main, m.r["axe_bras." + cote].rotation_difference(toward))
    if hauteur is not None:
        pose.au_sol("Bras." + cote, hauteur)


def _corps_au_dessus(pose, garde):
    """Monte la racine pour que le ventre passe à `garde` du sol ; rend la hauteur ajoutée."""
    lift = garde - pose.bas("Corps")
    pose.monde["Corps"] = T((0.0, 0.0, lift)) @ pose.monde["Corps"]
    return lift


def pose_repos(t, m):
    """Assis bien droit (la pose du modèle, les mains sorties sur le ventre) : il respire, tourne la tête d'un côté
    puis de l'autre par petits coups vifs, le bout de la queue frémit."""
    pose = Pose(m)
    breath = math.sin(math.tau * t / 2.0)
    pose.local("Corps", rx(0.6 * breath))
    yaw = paliers(t, [(0.0, 0.0), (0.55, 0.0), (0.68, 24.0), (1.45, 24.0), (1.55, 31.0), (1.95, 31.0), (2.1, -22.0), (2.9, -22.0),
                      (3.0, -29.0), (3.4, -29.0), (3.55, 0.0)], 4.0)
    pitch = paliers(t, [(0.0, 0.0), (0.55, 0.0), (0.68, -4.0), (1.45, -4.0), (1.55, 2.0), (1.95, 2.0), (2.1, -3.0), (2.9, -3.0),
                        (3.0, 3.0), (3.4, 3.0), (3.55, 0.0)], 4.0)
    roll = paliers(t, [(0.0, 0.0), (0.55, 0.0), (0.68, 4.0), (1.95, 4.0), (2.1, -5.0), (3.4, -5.0), (3.55, 0.0)], 4.0)
    pose.local("Tete", rz(yaw) @ ry(roll) @ rx(pitch - 0.8 * breath), (0.0, 0.0, 0.003 * breath))
    for cote, sign in (("G", 1.0), ("D", -1.0)):
        # Les bras avancent un peu : les deux petites mains sortent du ventre, côte à côte.
        pose.local("Bras." + cote, None, (-sign * 0.011, -0.046, 0.014 + 0.002 * breath))
    _cacher_gland(pose)
    # Le bout de la queue frémit par bouffées ; le reste se balance à peine.
    burst = 0.3 + 0.7 * max(0.0, math.sin(math.tau * (t - 0.3) / 2.0)) ** 2
    pose.local("Queue2", rz(1.5 * math.sin(math.tau * t / 4.0)) @ rx(0.8 * breath))
    pose.local("Queue3", rz(3.6 * burst * math.sin(math.tau * 6.0 * t)) @ rx(1.6 * burst * math.sin(math.tau * 6.0 * t + 1.0)))
    _yeux(pose, not _cligne(t, 0.62, 2.0, 3.45))
    return pose.finir()


def pose_guet(t, m):
    """Dressé de toute sa hauteur, sur la pointe des pattes, immobile et tendu : la tête fait de petits mouvements
    secs, les mains serrées contre la poitrine, la queue raide."""
    pose = Pose(m)
    pose.local("Corps", rx(-4.0 + 0.25 * math.sin(math.tau * 2.0 * t)), (0.0, 0.0, 0.1))
    for cote, sign in (("G", 1.0), ("D", -1.0)):
        foot = m.r["pied." + cote]
        pose.placer("Patte." + cote, foot, foot + Vector((0.0, 0.035, 0.03)), rx(24.0))
        pose.au_sol("Patte." + cote)
        pose.local("Bras." + cote, None, (-sign * 0.017, -0.024, 0.1))
    yaw = paliers(t, [(0.0, 0.0), (0.25, 0.0), (0.33, 17.0), (0.8, 17.0), (0.88, -13.0), (1.3, -13.0), (1.38, 6.0), (1.7, 6.0), (1.78, 0.0)], 2.0)
    pitch = paliers(t, [(0.0, -6.0), (0.25, -6.0), (0.33, -9.0), (0.8, -9.0), (0.88, -5.0), (1.3, -5.0), (1.38, -8.0), (1.7, -8.0), (1.78, -6.0)], 2.0)
    pose.local("Tete", rz(yaw) @ rx(pitch), (0.0, 0.0, 0.022))
    _cacher_gland(pose)
    pose.local("Queue1", rx(-3.0))
    pose.local("Queue2", rx(-8.0))
    pose.local("Queue3", rx(-16.0))
    return pose.finir()


def pose_mange(t, m):
    """Assis, les deux mains à la bouche tiennent le gland : il grignote à petits coups rapides (tête et mains), la
    queue relevée en point d'interrogation dans le dos."""
    pose = Pose(m)
    pose.local("Corps", rx(4.0 + 0.5 * math.sin(math.tau * t / 2.0)))
    # Deux séries de coups de dents, une courte pause entre les deux (il tourne le gland).
    nibble = doux((t - 0.05) / 0.1) * (1.0 - doux((t - 0.8) / 0.1)) + doux((t - 1.05) / 0.1) * (1.0 - doux((t - 1.8) / 0.1))
    bite = math.sin(math.tau * 6.0 * t)
    pause = 1.0 - nibble
    pose.local("Tete", ry(2.5 * math.sin(math.tau * t / 2.0)) @ rx(10.0 - 4.0 * pause + 2.4 * nibble * bite))
    mouth = pose.monde["Tete"] @ m.r["bouche"]
    held = mouth + Vector((0.0, -0.03, -0.034 - 0.006 * pause - 0.004 * nibble * bite))
    turn = 35.0 * (doux((t - 0.85) / 0.2) - doux((t - 1.85) / 0.15))
    for cote, sign in (("G", 1.0), ("D", -1.0)):
        _bras_vers(pose, cote, held + Vector((sign * 0.044, 0.018, -0.014)))
    pose.placer("Gland", m.r["gland"], held, rx(-28.0) @ rz(turn))
    pose.local("Queue2", rz(2.0 * math.sin(math.tau * t / 2.0)) @ rx(4.0))
    pose.local("Queue3", rz(3.0 * math.sin(math.tau * t / 2.0 - 0.8)) @ rx(8.0))
    return pose.finir()


def pose_dort(t, m):
    """Roulé en boule : le corps couché en avant, la tête rentrée, la queue ramenée par-dessus lui ; il respire lentement."""
    pose = Pose(m)
    breath = 0.5 + 0.5 * math.sin(math.tau * t / 4.0 - math.pi * 0.5)
    pose.local("Corps", ry(-6.0) @ rx(80.0 - 1.2 * breath))
    _corps_au_dessus(pose, 0.0)
    body = pose.monde["Corps"]
    chest = body @ m.r["poitrine"]
    pose.placer("Tete", m.r["tete"], Vector((0.035, chest.y + 0.02, 0.19 + 0.004 * breath)), rz(14.0) @ rx(58.0))
    pose.au_sol("Tete", 0.004 * breath, seulement_dessous=True)
    for cote, sign in (("G", 1.0), ("D", -1.0)):
        _bras_vers(pose, cote, Vector((sign * 0.085, chest.y - 0.05, 0.05)), hauteur=0.0)
        thigh = m.r["cuisse." + cote]
        pose.placer("Patte." + cote, thigh, Vector((sign * 0.145, -0.1, 0.07)), rx(8.0))
        pose.au_sol("Patte." + cote)
    _cacher_gland(pose)
    _yeux(pose, False)
    pose.local("Queue1", ry(-16.0) @ rx(18.0 - 2.0 * breath))
    pose.local("Queue2", rx(14.0 - 1.0 * breath))
    pose.local("Queue3", rx(16.0))
    return pose.finir()


def pose_marche(t, m):
    """À quatre pattes, le corps penché en avant de 60°, la tête relevée : il trottine par petits bonds. Une main et la
    patte arrière de l'autre côté se posent ensemble, puis les deux autres ; le corps monte et descend un peu, la queue
    en S relevée derrière lui ondule."""
    pose = Pose(m)
    u = (t / 0.5) % 1.0
    a = math.tau * u
    pose.local("Corps", rz(2.0 * math.sin(a)) @ ry(2.5 * math.sin(a + 1.2)) @ rx(60.0 + 2.5 * math.sin(2.0 * a + 0.6)))
    bob = 0.014 * (0.5 + 0.5 * math.sin(2.0 * a + 2.2))
    pose.monde["Corps"] = T((0.0, 0.0, bob)) @ pose.monde["Corps"]
    _corps_au_dessus(pose, 0.028 + bob)
    body = pose.monde["Corps"]
    chest = body @ m.r["poitrine"]
    pose.placer("Tete", m.r["tete"], Vector((0.0, chest.y - 0.07, chest.z + 0.07 + 0.004 * math.sin(2.0 * a + 1.2))),
                rz(-1.5 * math.sin(a)) @ rx(4.0 + 2.0 * math.sin(2.0 * a + 1.0)))
    for cote, sign, phase in (("G", 1.0, 0.0), ("D", -1.0, 0.5)):
        # La main : au sol de 0 à 0,5 (elle recule sous le corps), en l'air ensuite (elle revient devant).
        v = (u + phase) % 1.0
        if v < 0.5:
            y = -0.4 + 0.13 * (v / 0.5)
            lift = 0.0
        else:
            k = (v - 0.5) / 0.5
            y = -0.27 - 0.13 * doux(k)
            lift = 0.06 * math.sin(math.pi * k)
        _bras_vers(pose, cote, Vector((sign * 0.08, y, 0.05)), hauteur=lift)
        # La patte arrière de ce côté : à l'opposé de la main (elle se pose avec la main de l'autre côté).
        v = (u + phase + 0.5) % 1.0
        if v < 0.5:
            k = v / 0.5
            y = -0.2 + 0.12 * k
            lift = 0.0
            angle = -6.0 + 18.0 * k
        else:
            k = (v - 0.5) / 0.5
            y = -0.08 - 0.12 * doux(k)
            lift = 0.045 * math.sin(math.pi * k)
            angle = 12.0 - 18.0 * doux(k)
        foot = m.r["pied." + cote]
        pose.placer("Patte." + cote, foot, Vector((foot.x + sign * 0.012, y, 0.05)), rx(angle))
        pose.au_sol("Patte." + cote, lift)
    _cacher_gland(pose)
    for index, (lean, delay) in enumerate(((-35.0, 0.0), (-35.0, 0.9), (-92.0, 1.8))):
        pose.tourner("Queue%d" % (index + 1), rz((6.0 + 2.5 * index) * math.sin(a - delay)) @ rx(lean + (3.0 + 1.5 * index) * math.sin(2.0 * a - delay + 0.5)))
    return pose.finir()


# Les quatre temps du bond (part du cycle) : rassemblé au sol, détente, sommet (allongé), réception.
SAUT = (0.0, 0.2, 0.47, 0.78)


def pose_saut(t, m):
    """Un bond de course : rassemblé au sol (pattes arrière sous le corps, dos rond), il se détend (mains tendues vers
    l'avant, pattes arrière poussées vers l'arrière, corps allongé presque à l'horizontale, queue dans le prolongement),
    s'élève de 0,25 m, puis se reçoit sur les mains et se rassemble."""
    pose = Pose(m)
    u = (t / 0.4) % 1.0

    def keys(*values):
        return courbe(u, list(zip(SAUT, values)))

    pitch = keys(46.0, 64.0, 80.0, 66.0)
    pose.local("Corps", rx(46.0))
    base = _corps_au_dessus(pose, 0.02)
    pose.local("Corps", rx(pitch), (0.0, 0.0, base + max(0.0, keys(0.0, 0.07, 0.25, 0.09))))
    body = pose.monde["Corps"]
    chest = body @ m.r["poitrine"]
    pose.placer("Tete", m.r["tete"], chest + keys(Vector((0.0, -0.045, 0.075)), Vector((0.0, -0.075, 0.085)), Vector((0.0, -0.105, 0.09)), Vector((0.0, -0.085, 0.07))),
                rx(keys(10.0, -2.0, -8.0, 4.0)))
    for cote, sign in (("G", 1.0), ("D", -1.0)):
        hand = chest + keys(Vector((sign * 0.075, -0.03, -0.4)), Vector((sign * 0.07, -0.1, -0.25)), Vector((sign * 0.065, -0.14, -0.2)), Vector((sign * 0.07, -0.11, -0.3)))
        _bras_vers(pose, cote, hand)
        pose.au_sol("Bras." + cote, 0.0, seulement_dessous=True)
        # Patte arrière : elle pend de la hanche, tournée de `angle` (0 : comme assis, le pied devant ; 140 : poussée
        # vers l'arrière) ; au sol, elle s'y pose.
        angle = keys(-8.0, 70.0, 140.0, 55.0)
        hip = body @ m.tete["Patte." + cote]
        natural = rx(angle) @ (m.r["pied." + cote] - m.tete["Patte." + cote])
        extra = keys(Vector((0.0, 0.02, -0.2)), Vector((0.0, 0.0, -0.1)), Vector((0.0, 0.0, 0.0)), Vector((0.0, 0.0, -0.06)))
        pose.placer("Patte." + cote, m.r["pied." + cote], hip + natural + extra, rx(angle))
        pose.au_sol("Patte." + cote, 0.0, seulement_dessous=True)
    _cacher_gland(pose)
    for index, values in enumerate(((-25.0, -38.0, -52.0, -40.0), (-45.0, -65.0, -88.0, -70.0), (-75.0, -105.0, -140.0, -110.0))):
        late = (u - 0.05 * index) % 1.0
        pose.tourner("Queue%d" % (index + 1), rx(courbe(late, list(zip(SAUT, values)))))
    return pose.finir()


def pose_grimpe(t, m):
    """0.0.9.5 (#150) : il grimpe à un tronc, droit devant lui (le jeu le tourne face à l'arbre et le monte) : le corps
    debout collé au tronc, les mains attrapent l'écorce plus haut l'une après l'autre, les pattes arrière poussent,
    la tête levée regarde où il va ; accroché sans bouger, le jeu ralentit l'animation."""
    pose = Pose(m)
    u = (t / 0.6) % 1.0
    a = math.tau * u
    pose.local("Corps", rx(20.0 + 3.0 * math.sin(a)), (0.0, -0.02, 0.06 + 0.02 * math.sin(a)))
    body = pose.monde["Corps"]
    chest = body @ m.r["poitrine"]
    pose.local("Tete", rx(-16.0 + 3.0 * math.sin(2.0 * a)))
    for cote, sign, phase in (("G", 1.0, 0.0), ("D", -1.0, math.pi)):
        reach = math.sin(a + phase)
        _bras_vers(pose, cote, Vector((sign * 0.08, chest.y - 0.13, chest.z + 0.1 + 0.06 * reach)))
        foot = m.r["pied." + cote]
        pose.placer("Patte." + cote, foot, Vector((foot.x + sign * 0.01, foot.y - 0.1, foot.z + 0.08 - 0.04 * reach)), rx(-30.0))
    _cacher_gland(pose)
    pose.local("Queue1", rx(-6.0))
    pose.local("Queue2", rz(3.0 * math.sin(a)) @ rx(-4.0))
    pose.local("Queue3", rz(5.0 * math.sin(a - 1.0)))
    return pose.finir()


def pose_caresse(t, m):
    """0.0.9.10 (#60) : une caresse : assis, il penche la tête contre la main (d'un côté, puis de l'autre), les mains
    serrées sur la poitrine, se dandine de plaisir ; la queue se rapproche un peu de son dos et frémit."""
    pose = Pose(m)
    lean = math.sin(math.tau * t / 2.0)
    sway = math.sin(math.tau * t / 1.0)
    pose.local("Corps", ry(5.0 * lean) @ rx(-2.0 + 1.0 * sway), (0.0, 0.0, 0.006 * abs(sway)))
    pose.local("Tete", ry(13.0 * lean) @ rz(-6.0 * lean) @ rx(5.0), (0.0, 0.0, 0.004))
    for cote, sign in (("G", 1.0), ("D", -1.0)):
        pose.local("Bras." + cote, None, (-sign * 0.02, -0.04, 0.03 + 0.004 * sway))
    _cacher_gland(pose)
    # 0.0.9.36 (#364) : il ferme les yeux de plaisir.
    _yeux(pose, False)
    quiver = math.sin(math.tau * 5.0 * t)
    pose.local("Queue1", rx(3.0))
    pose.local("Queue2", rz(3.0 * lean) @ rx(5.0 + 1.5 * quiver))
    pose.local("Queue3", rz(4.0 * quiver) @ rx(9.0))
    return pose.finir()


def pose_rale(t, m):
    """0.0.9.10 (#60) : une petite tape : il se dresse, tape du pied deux fois et râle, la tête en avant, les mains
    serrées en poings ; la queue fouette l'air par saccades."""
    pose = Pose(m)
    stamp = max(0.0, math.sin(math.tau * t / 0.4)) if t < 0.8 else 0.0
    pose.local("Corps", rx(-6.0 + 3.0 * stamp), (0.0, 0.0, 0.07))
    for cote, sign in (("G", 1.0), ("D", -1.0)):
        foot = m.r["pied." + cote]
        lift = 0.05 * stamp if cote == "D" else 0.0
        pose.placer("Patte." + cote, foot, foot + Vector((0.0, 0.03, 0.02)), rx(18.0))
        pose.au_sol("Patte." + cote, lift)
        pose.local("Bras." + cote, None, (-sign * 0.008, -0.05, 0.06))
    scold = math.sin(math.tau * 6.0 * t)
    pose.local("Tete", rx(-10.0 + 3.0 * scold), (0.0, -0.012, 0.02))
    _cacher_gland(pose)
    flick = math.sin(math.tau * 3.0 * t)
    pose.local("Queue1", rx(-4.0))
    pose.local("Queue2", rz(10.0 * flick) @ rx(-10.0))
    pose.local("Queue3", rz(16.0 * flick) @ rx(-18.0))
    return pose.finir()


def pose_joue(t, m):
    """0.0.9.34 (#380) : il joue avec la pelote ou la balle de fibres : penché vers elle, il la tapote d'une main puis de
    l'autre, fait un petit bond de joie (les mains en l'air), retombe et penche la tête ; la queue danse. Jamais fâché."""
    pose = Pose(m)
    pats = doux(t / 0.12) * (1.0 - doux((t - 0.95) / 0.12))
    jump = max(0.0, math.sin(math.pi * (t - 1.1) / 0.36)) if 1.1 < t < 1.46 else 0.0
    gather = doux((t - 0.95) / 0.12) * (1.0 - doux((t - 1.08) / 0.08)) + doux((t - 1.44) / 0.05) * (1.0 - doux((t - 1.52) / 0.12))
    tilt = doux((t - 1.6) / 0.1) * (1.0 - doux((t - 1.88) / 0.1))
    beat = math.sin(math.tau * t / 0.44)
    pose.local("Corps", rz(3.0 * pats * beat) @ rx(16.0 * pats + 7.0 * gather - 8.0 * jump + 3.0 * tilt), (0.0, 0.0, 0.13 * jump))
    if jump <= 0.0:
        _corps_au_dessus(pose, 0.0)
    pose.local("Tete", ry(5.0 * pats * beat + 15.0 * tilt) @ rx(9.0 * pats - 12.0 * jump + 4.0 * tilt))
    body = pose.monde["Corps"]
    chest = body @ m.r["poitrine"]
    for cote, sign in (("G", 1.0), ("D", -1.0)):
        foot = m.r["pied." + cote]
        rest = chest + Vector((sign * 0.05, -0.125, -0.05))
        pat = max(0.0, sign * beat)
        reach = Vector((sign * 0.04, foot.y - 0.13, 0.15 - 0.075 * pat))
        cheer = chest + Vector((sign * 0.17, -0.1, 0.0))
        hand = rest.lerp(reach, pats).lerp(cheer, min(1.0, 1.4 * jump))
        _bras_vers(pose, cote, hand)
        if jump > 0.0:
            pose.local("Patte." + cote, rx(22.0 * jump))
        else:
            pose.placer("Patte." + cote, foot, foot)
            pose.au_sol("Patte." + cote)
    _cacher_gland(pose)
    dance = math.sin(math.tau * t / 0.5)
    pose.local("Queue1", rx(-3.0 * pats + 4.0 * jump))
    pose.local("Queue2", rz(7.0 * dance) @ rx(-5.0 * jump))
    pose.local("Queue3", rz(11.0 * math.sin(math.tau * t / 0.5 - 0.9)) @ rx(-9.0 * jump))
    return pose.finir()


def pose_toilette(t, m):
    """0.0.9.37 (#371) : il fait sa toilette : assis, les deux mains descendent des joues au museau, trois fois, les yeux
    fermés ; puis il se lèche les mains, la tête penchée d'un côté."""
    pose = Pose(m)
    lick = doux((t - 1.65) / 0.15) * (1.0 - doux((t - 2.2) / 0.18))
    rub = doux(t / 0.15) * (1.0 - doux((t - 1.6) / 0.12))
    turn = (t / 0.52) % 1.0
    down = doux(turn / 0.62) * (1.0 - doux((turn - 0.68) / 0.32))
    pose.local("Corps", rx(5.0 + 2.0 * rub * down))
    pose.local("Tete", ry(-9.0 * lick) @ rz(5.0 * lick) @ rx(7.0 + 9.0 * rub * down + 5.0 * lick + 1.6 * lick * math.sin(math.tau * 5.0 * t)))
    mouth = pose.monde["Tete"] @ m.r["bouche"]
    body = pose.monde["Corps"]
    chest = body @ m.r["poitrine"]
    for cote, sign in (("G", 1.0), ("D", -1.0)):
        rest = chest + Vector((sign * 0.045, -0.12, -0.03))
        cheek = mouth + Vector((sign * 0.098, 0.015, 0.075))
        nose = mouth + Vector((sign * 0.036, -0.03, -0.012))
        hand = rest.lerp(cheek.lerp(nose, down), rub).lerp(mouth + Vector((sign * 0.03, -0.028, -0.03)), lick)
        _bras_vers(pose, cote, hand)
    _cacher_gland(pose)
    _yeux(pose, not (0.12 < t < 1.62))
    pose.local("Queue2", rz(2.0 * math.sin(math.tau * t / 2.4)) @ rx(3.0))
    pose.local("Queue3", rz(4.0 * math.sin(math.tau * t / 2.4 - 0.8)) @ rx(6.0))
    return pose.finir()


def pose_etire(t, m):
    """0.0.9.37 (#371) : il s'étire (au réveil, sorti de son trou) : les mains glissent loin devant, la poitrine descend, les
    fesses et la queue montent, les yeux fermés ; un frisson, puis il se rassied."""
    pose = Pose(m)
    e = doux(t / 0.55) * (1.0 - doux((t - 1.55) / 0.5))
    shiver = math.sin(math.tau * 9.0 * t) * doux((t - 0.9) / 0.15) * (1.0 - doux((t - 1.35) / 0.15))
    pose.local("Corps", rz(0.8 * shiver) @ rx(84.0 * e))
    _corps_au_dessus(pose, 0.012 * e)
    body = pose.monde["Corps"]
    chest = body @ m.r["poitrine"]
    natural = body @ m.r["tete"]
    pose.placer("Tete", m.r["tete"], natural.lerp(Vector((0.0, chest.y - 0.08, chest.z + 0.055)), e), rz(1.0 * shiver) @ rx(-14.0 * e))
    pose.au_sol("Tete", 0.0, seulement_dessous=True)
    for cote, sign in (("G", 1.0), ("D", -1.0)):
        rest = chest + Vector((sign * 0.05, -0.125, -0.05))
        _bras_vers(pose, cote, rest.lerp(Vector((sign * 0.095, chest.y - 0.2, 0.05)), e))
        pose.au_sol("Bras." + cote, 0.0, seulement_dessous=True)
        foot = m.r["pied." + cote]
        pose.placer("Patte." + cote, foot, Vector((foot.x + sign * 0.012 * e, foot.y + 0.1 * e, foot.z)), rx(10.0 * e))
        pose.au_sol("Patte." + cote)
    _cacher_gland(pose)
    _yeux(pose, not (0.25 < t < 1.6))
    pose.tourner("Queue1", rx(-20.0 * e))
    pose.tourner("Queue2", rx(-26.0 * e + 1.5 * shiver))
    pose.tourner("Queue3", rz(3.0 * shiver) @ rx(-46.0 * e))
    return pose.finir()


def pose_gratte(t, m):
    """0.0.9.37 (#371) : il gratte la terre pour y cacher (ou y retrouver) une noisette : penché en avant, le museau au ras du
    sol, les deux mains creusent l'une après l'autre, très vite ; il s'arrête un instant et regarde autour."""
    pose = Pose(m)
    look = doux((t - 1.35) / 0.1) * (1.0 - doux((t - 1.85) / 0.12))
    dig = 1.0 - look
    a = math.tau * t / 0.25
    pose.local("Corps", rz(1.6 * dig * math.sin(a)) @ rx(58.0 - 10.0 * look))
    _corps_au_dessus(pose, 0.02)
    body = pose.monde["Corps"]
    chest = body @ m.r["poitrine"]
    pose.placer("Tete", m.r["tete"], Vector((0.0, chest.y - 0.085, chest.z + 0.03 + 0.055 * look + 0.004 * dig * math.sin(2.0 * a))),
                rz(20.0 * look * math.sin(math.tau * (t - 1.35) / 0.5)) @ rx(26.0 * dig - 6.0 * look))
    pose.au_sol("Tete", 0.03, seulement_dessous=True)
    for cote, sign, phase in (("G", 1.0, 0.0), ("D", -1.0, 0.5)):
        v = (t / 0.25 + phase) % 1.0
        back = doux(v / 0.55) if v < 0.55 else 1.0 - doux((v - 0.55) / 0.45)
        lift = 0.05 * math.sin(math.pi * (v - 0.55) / 0.45) if v >= 0.55 else 0.0
        _bras_vers(pose, cote, Vector((sign * 0.05, chest.y - 0.17 + 0.12 * back * dig, 0.05)), hauteur=lift * dig)
        foot = m.r["pied." + cote]
        pose.placer("Patte." + cote, foot, Vector((foot.x + sign * 0.02, foot.y + 0.03, 0.05)), rx(2.0))
        pose.au_sol("Patte." + cote)
    _cacher_gland(pose)
    for index, lean in enumerate((-22.0, -24.0, -58.0)):
        pose.tourner("Queue%d" % (index + 1), rz((2.0 + 2.5 * index) * math.sin(math.tau * t / 1.0 - 0.7 * index)) @ rx(lean + 2.0 * dig * math.sin(a - index)))
    return pose.finir()


def pose_alerte(t, m):
    """0.0.9.37 (#371) : il prévient les siens : dressé, tourné vers le danger, la queue fouette par saccades vers l'avant
    (trois fois, puis une pause), tout le corps tressaute à chaque coup. Inquiet, jamais fâché."""
    pose = Pose(m)
    k = (t / 0.24) % 1.0
    flick = (doux(k / 0.3) * (1.0 - doux((k - 0.3) / 0.7))) if t < 0.72 else 0.0
    pose.local("Corps", rx(-3.0 + 3.0 * flick), (0.0, 0.0, 0.085 - 0.012 * flick))
    for cote, sign in (("G", 1.0), ("D", -1.0)):
        foot = m.r["pied." + cote]
        pose.placer("Patte." + cote, foot, foot + Vector((0.0, 0.033, 0.026)), rx(21.0))
        pose.au_sol("Patte." + cote)
        pose.local("Bras." + cote, None, (-sign * 0.016, -0.03, 0.08))
    pose.local("Tete", rx(-5.0 + 4.0 * flick), (0.0, -0.004 * flick, 0.018))
    _cacher_gland(pose)
    pose.local("Queue1", rx(-4.0 + 9.0 * flick))
    pose.local("Queue2", rz(4.0 * flick) @ rx(-10.0 + 17.0 * flick))
    pose.local("Queue3", rz(8.0 * flick) @ rx(-22.0 + 30.0 * flick))
    return pose.finir()


ANIMATIONS = [("repos", 4.0, pose_repos), ("guet", 2.0, pose_guet), ("marche", 0.5, pose_marche), ("saut", 0.4, pose_saut),
              ("mange", 2.0, pose_mange), ("dort", 4.0, pose_dort), ("grimpe", 0.6, pose_grimpe),
              ("caresse", 2.0, pose_caresse), ("rale", 1.2, pose_rale), ("joue", 2.0, pose_joue),
              ("toilette", 2.4, pose_toilette), ("etire", 2.2, pose_etire), ("gratte", 2.0, pose_gratte), ("alerte", 1.2, pose_alerte)]


def calculer_animations(m):
    """Toutes les poses : nom → liste (une par image, la dernière égale à la première) de poses."""
    made = {}
    for name, seconds, func in ANIMATIONS:
        count = int(round(seconds * FPS))
        frames = [func(index / FPS, m) for index in range(count)]
        made[name] = frames + [frames[0]]
    return made


# --- Dans Blender : squelette, pièce, matière, animations -----------------------------------------------------------

def preparer_squelette(rig, offset, gland_at, paupieres_at):
    """Le squelette du personnage (os aux mêmes places), décalé avec le modèle, plus l'os Gland (enfant de Bras.G) et l'os
    Paupieres (enfant de Tete)."""
    rig.name = "Ecureuil_squelette"
    rig.data.name = "Ecureuil_os"
    rig.data.transform(T(offset))
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    made = rig.data.edit_bones.new("Gland")
    made.head = gland_at
    made.tail = gland_at + Vector((0.0, 0.0, 0.05))
    made.align_roll(Vector((0.0, -1.0, 0.0)))
    made.parent = rig.data.edit_bones["Bras.G"]
    made.use_connect = False
    lids = rig.data.edit_bones.new("Paupieres")
    lids.head = paupieres_at
    lids.tail = paupieres_at + Vector((0.0, 0.0, 0.05))
    lids.align_roll(Vector((0.0, -1.0, 0.0)))
    lids.parent = rig.data.edit_bones["Tete"]
    lids.use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in rig.pose.bones:
        pb.rotation_mode = "QUATERNION"


def lire_squelette(rig):
    return {"parent": {b.name: (b.parent.name if b.parent else None) for b in rig.data.bones},
            "tete": {b.name: b.head_local.copy() for b in rig.data.bones},
            "repos": {b.name: b.matrix_local.copy() for b in rig.data.bones}}


def arbre(block):
    """L'arbre de nœuds d'une matière ou d'un ciel (Blender 5 : « use_nodes » est en fin de vie, sans effet gênant)."""
    with warnings.catch_warnings():
        warnings.simplefilter("ignore")
        try:
            block.use_nodes = True
        except AttributeError:
            pass
    return block.node_tree


def matiere():
    """La seule matière : « Animal », qui prend la couleur des sommets."""
    mat = bpy.data.materials.new("Animal")
    tree = arbre(mat)
    bsdf = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
    colors = tree.nodes.new("ShaderNodeVertexColor")
    colors.layer_name = "Couleur"
    tree.links.new(colors.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.7
    mat.use_backface_culling = True
    return mat


def objet(name, points, normals, faces, colors, mat, collection):
    """Une pièce de Blender : triangles lisses, normales données, couleur de chaque triangle dans ses sommets, sans UV."""
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(p) for p in points], [], [tuple(f) for f in faces])
    mesh.shade_smooth()
    mesh.normals_split_custom_set_from_vertices([tuple(n) for n in normals])
    layer = mesh.color_attributes.new("Couleur", "FLOAT_COLOR", "CORNER")
    flat = []
    for poly in mesh.polygons:
        flat.extend([*colors[poly.index], 1.0] * poly.loop_total)
    layer.data.foreach_set("color", flat)
    mesh.color_attributes.active_color = layer
    mesh.color_attributes.render_color_index = 0
    mesh.materials.append(mat)
    mesh.validate()
    made = bpy.data.objects.new(name, mesh)
    collection.objects.link(made)
    return made


def creer_actions(rig, animations):
    """Une action par animation (toutes les images, tous les os : déplacement, rotation, échelle), rangée dans sa piste."""
    rig.animation_data_create()
    made = {}
    for name, _, _ in ANIMATIONS:
        frames = animations[name]
        action = bpy.data.actions.new(name)
        slot = action.slots.new(id_type="OBJECT", name=rig.name)
        bag = action.layers.new("Couche").strips.new(type="KEYFRAME").channelbag(slot, ensure=True)
        channels = [pose.canaux() for pose in frames]
        for bone in ORDRE:
            previous = None
            turns = []
            for frame in channels:
                turn = frame[bone][1].copy()
                if previous is not None and turn.dot(previous) < 0.0:
                    turn.negate()
                turns.append(turn)
                previous = turn
            turns[-1] = turns[0].copy()
            for path, size, values in (("location", 3, [frame[bone][0] for frame in channels]), ("rotation_quaternion", 4, turns),
                                       ("scale", 3, [frame[bone][2] for frame in channels])):
                for index in range(size):
                    curve = bag.fcurves.new('pose.bones["%s"].%s' % (bone, path), index=index, group_name=bone)
                    curve.keyframe_points.add(len(frames))
                    flat = []
                    for at, value in enumerate(values):
                        flat.extend((float(at), float(value[index])))
                    curve.keyframe_points.foreach_set("co", flat)
                    for point in curve.keyframe_points:
                        point.interpolation = "LINEAR"
                    curve.update()
        track = rig.animation_data.nla_tracks.new()
        track.name = name
        track.strips.new(name, 0, action)
        made[name] = action
    return made


def jouer(rig, action):
    """Montre une animation (None : la pose de repos)."""
    data = rig.animation_data
    for track in data.nla_tracks:
        track.mute = True
    data.action = action
    if action is not None:
        data.action_slot = action.slots[0]
    else:
        for pb in rig.pose.bones:
            pb.location = (0.0, 0.0, 0.0)
            pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
            pb.scale = (1.0, 1.0, 1.0)


def verifier_poses(rig, piece, m, animations, actions):
    """Blender pose-t-il le modèle comme prévu ? Compare quelques images (sommets déformés) au calcul fait ici."""
    scene = bpy.context.scene
    worst = 0.0
    for name, _, _ in ANIMATIONS:
        jouer(rig, actions[name])
        for frame in (0, len(animations[name]) // 3, len(animations[name]) // 2):
            scene.frame_set(frame)
            evaluated = piece.evaluated_get(bpy.context.evaluated_depsgraph_get())
            mesh = evaluated.to_mesh()
            got = np.empty(len(mesh.vertices) * 3)
            mesh.vertices.foreach_get("co", got)
            evaluated.to_mesh_clear()
            expected, _ = m.deformer(animations[name][frame].monde)
            worst = max(worst, float(np.abs(got.reshape(-1, 3) - expected).max()))
    jouer(rig, None)
    for track in rig.animation_data.nla_tracks:
        track.mute = False
    scene.frame_set(0)
    print("VERIF poses : écart le plus grand entre Blender et le calcul : %.6f m" % worst)
    if worst > 1e-3:
        raise SystemExit("ecureuil.py : les poses de Blender ne suivent pas le calcul")


def mesurer(m, animations):
    """Mesures de chaque animation : point le plus bas et le plus haut, hauteur de la racine, pièces qui se détachent."""
    report = {}
    body, head = m.e["corps"], m.e["tete"]
    for name, _, _ in ANIMATIONS:
        lows, highs, roots, loose = [], [], [], 0.0
        for pose in animations[name][:-1]:
            points, _ = m.deformer(pose.monde)
            lows.append(points[:, 2].min())
            highs.append(points[:, 2].max())
            roots.append((pose.monde["Corps"] @ m.tete["Corps"]).z - m.tete["Corps"].z)
            posed_body = body.deplace(pose.monde["Corps"])
            posed_head = head.deplace(pose.monde["Tete"])
            for cote in ("G", "D"):
                for point in m.r["bout_bras." + cote]:
                    end = pose.monde["Bras." + cote] @ point
                    loose = max(loose, min(posed_body.niveau(end), posed_head.niveau(end)) - 1.0)
        report[name] = {"bas": float(min(lows)), "haut": float(max(highs)), "racine": (float(min(roots)), float(max(roots))), "bras_dehors": float(loose)}
        print("MESURE %-6s : point le plus bas %.4f à %.4f m, le plus haut %.3f m, racine %+.3f à %+.3f m, bout de bras hors du corps : %s"
              % (name, min(lows), max(lows), max(highs), min(roots), max(roots), "non" if loose <= 0.0 else "%.0f %%" % (loose * 100.0)))
    return report


# --- Export ----------------------------------------------------------------------------------------------------------

def exporter(path, objects, animated):
    for other in bpy.context.scene.objects:
        other.select_set(False)
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_apply=False,
                              export_texcoords=False, export_normals=True, export_tangents=False, export_materials="EXPORT",
                              export_vertex_color="MATERIAL", export_all_vertex_colors=False, export_skins=animated,
                              export_animations=animated, export_animation_mode="ACTIONS", export_force_sampling=True,
                              export_optimize_animation_size=False, export_optimize_animation_keep_anim_armature=True,
                              export_anim_single_armature=True, export_reset_pose_bones=True, export_morph=False,
                              export_cameras=False, export_lights=False, export_extras=False)


def relire(path):
    """Relit un .glb écrit : nœuds, surfaces, triangles, couleurs, poids, animations. Rend un résumé (et l'affiche)."""
    with open(path, "rb") as handle:
        data = handle.read()
    length = struct.unpack("<I", data[12:16])[0]
    doc = json.loads(data[20:20 + length].decode("utf-8"))
    binary = data[20 + length + 8:]

    def read(index):
        accessor = doc["accessors"][index]
        view = doc["bufferViews"][accessor["bufferView"]]
        kind = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}[accessor["componentType"]]
        width = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[accessor["type"]]
        start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        return np.frombuffer(binary, dtype=kind, count=accessor["count"] * width, offset=start).reshape(accessor["count"], width)

    summary = {"fichier": os.path.basename(path), "octets": len(data), "noeuds": [n.get("name") for n in doc["nodes"]], "pieces": [], "animations": []}
    for node in doc["nodes"]:
        if "mesh" not in node:
            continue
        mesh = doc["meshes"][node["mesh"]]
        for primitive in mesh["primitives"]:
            attributes = primitive["attributes"]
            entry = {"noeud": node["name"], "surfaces": len(mesh["primitives"]), "triangles": doc["accessors"][primitive["indices"]]["count"] // 3,
                     "sommets": doc["accessors"][attributes["POSITION"]]["count"], "attributs": sorted(attributes),
                     "matiere": doc["materials"][primitive["material"]]["name"], "bas": doc["accessors"][attributes["POSITION"]]["min"][1],
                     "haut": doc["accessors"][attributes["POSITION"]]["max"][1]}
            if "WEIGHTS_0" in attributes:
                weights = read(attributes["WEIGHTS_0"])
                entry["influences"] = int((weights > 0.0).sum(axis=1).max())
                entry["poids"] = (float(weights.sum(axis=1).min()), float(weights.sum(axis=1).max()))
            summary["pieces"].append(entry)
    for skin in doc.get("skins", []):
        summary["os"] = [doc["nodes"][j]["name"] for j in skin["joints"]]
    for animation in doc.get("animations", []):
        paths = {}
        for channel in animation["channels"]:
            paths.setdefault(doc["nodes"][channel["target"]["node"]]["name"], []).append(channel["target"]["path"])
        times = [doc["accessors"][s["input"]] for s in animation["samplers"]]
        summary["animations"].append({"nom": animation["name"], "secondes": max(a["max"][0] for a in times), "debut": min(a["min"][0] for a in times),
                                      "canaux": len(animation["channels"]), "os": len(paths),
                                      "complets": all(sorted(v) == ["rotation", "scale", "translation"] for v in paths.values())})
    print("VERIF", json.dumps(summary, ensure_ascii=False))
    return summary


# --- Aperçus ---------------------------------------------------------------------------------------------------------

def ecrire_png(path, pixels):
    """PNG 8 bits RGB depuis un tableau (hauteur, largeur, 3) de 0 à 255, sans dépendance."""
    height, width, _ = pixels.shape
    raw = b"".join(b"\x00" + pixels[y].tobytes() for y in range(height))

    def chunk(tag, body):
        return struct.pack(">I", len(body)) + tag + body + struct.pack(">I", zlib.crc32(tag + body) & 0xffffffff)

    with open(path, "wb") as handle:
        handle.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
                     + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def lire_image(path):
    """Image rendue → tableau (hauteur, largeur, 4), de 0 à 1, la première ligne en haut."""
    image = bpy.data.images.load(path, check_existing=False)
    width, height = image.size
    pixels = np.empty(width * height * 4, dtype=np.float32)
    image.pixels.foreach_get(pixels)
    bpy.data.images.remove(image)
    return pixels.reshape(height, width, 4)[::-1]


class Studio:
    """Le petit studio des aperçus : fond clair, sol, soleil, caméra sans perspective."""

    def __init__(self, scene, temp):
        self.scene = scene
        self.temp = temp
        os.makedirs(temp, exist_ok=True)
        self.collection = bpy.data.collections.new("Studio")
        scene.collection.children.link(self.collection)
        world = bpy.data.worlds.new("Ciel")
        background = next(n for n in arbre(world).nodes if n.type == "BACKGROUND")
        background.inputs[0].default_value = (0.82, 0.88, 0.95, 1.0)
        background.inputs[1].default_value = 0.9
        scene.world = world
        sun = bpy.data.lights.new("Soleil", "SUN")
        sun.energy = 3.2
        sun.angle = math.radians(10.0)
        self.sun = bpy.data.objects.new("Soleil", sun)
        self.sun.rotation_euler = Vector((0.5, 0.45, -0.74)).normalized().to_track_quat("-Z", "Y").to_euler()
        self.collection.objects.link(self.sun)
        ground = bpy.data.meshes.new("Sol")
        ground.from_pydata([(-90, -90, 0), (90, -90, 0), (90, 90, 0), (-90, 90, 0)], [], [(0, 1, 2, 3)])
        look = bpy.data.materials.new("Sol")
        bsdf = next(n for n in arbre(look).nodes if n.type == "BSDF_PRINCIPLED")
        bsdf.inputs["Base Color"].default_value = (0.5, 0.6, 0.4, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.95
        ground.materials.append(look)
        self.ground = bpy.data.objects.new("Sol", ground)
        self.collection.objects.link(self.ground)
        camera = bpy.data.cameras.new("Camera")
        camera.type = "ORTHO"
        camera.sensor_fit = "HORIZONTAL"
        camera.clip_start = 0.1
        camera.clip_end = 300.0
        self.camera = bpy.data.objects.new("Camera", camera)
        self.collection.objects.link(self.camera)
        scene.camera = self.camera
        scene.render.engine = "BLENDER_EEVEE"
        scene.eevee.taa_render_samples = 24
        scene.render.image_settings.file_format = "PNG"
        scene.render.image_settings.color_mode = "RGBA"
        scene.render.film_transparent = False
        scene.view_settings.view_transform = "Standard"
        self.count = 0

    def viser(self, points, azimut, elevation, width, height, marge=0.08):
        """Cadre ces points (tableau n × 3) : la caméra tourne de `azimut` autour de l'animal (0 : de face), monte de
        `elevation`."""
        az, el = math.radians(azimut), math.radians(elevation)
        away = Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el)))
        turn = (-away).to_track_quat("-Z", "Y")
        right = np.array(list(turn @ Vector((1.0, 0.0, 0.0))))
        up = np.array(list(turn @ Vector((0.0, 1.0, 0.0))))
        xs = points @ right
        ys = points @ up
        centre = Vector(((xs.min() + xs.max()) * 0.5 * right + (ys.min() + ys.max()) * 0.5 * up).tolist())
        self.camera.data.ortho_scale = max(xs.max() - xs.min(), (ys.max() - ys.min()) * width / height) * (1.0 + marge)
        self.camera.location = centre + away * 20.0
        self.camera.rotation_euler = turn.to_euler()
        self.scene.render.resolution_x = width
        self.scene.render.resolution_y = height
        self.scene.render.resolution_percentage = 100

    def rendre(self):
        self.count += 1
        path = os.path.join(self.temp, "tuile_%04d.png" % self.count)
        self.scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        tile = lire_image(path)[:, :, :3]
        os.remove(path)
        return tile


_ETIQUETTES = {}


def etiquette(text, height):
    """Un texte en image (masque de 0 à 1, haut de `height` pixels), écrit par Blender."""
    key = (text, height)
    if key in _ETIQUETTES:
        return _ETIQUETTES[key]
    scene = bpy.data.scenes.new("Texte")
    curve = bpy.data.curves.new("Texte", "FONT")
    curve.body = text
    curve.size = 1.0
    obj = bpy.data.objects.new("Texte", curve)
    scene.collection.objects.link(obj)
    camera = bpy.data.cameras.new("Texte")
    camera.type = "ORTHO"
    camera.sensor_fit = "HORIZONTAL"
    cam = bpy.data.objects.new("Texte_camera", camera)
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.view_layers[0].update()
    corners = [Vector(c) for c in obj.bound_box]
    low_x, high_x = min(c.x for c in corners), max(c.x for c in corners)
    # Hauteur de ligne fixe (du bas des jambages au haut des capitales) : tous les textes ont la même taille.
    low_y, high_y = -0.32, 0.92
    width = max(2, int(math.ceil((high_x - low_x + 0.2) / (high_y - low_y) * height)))
    camera.ortho_scale = (high_y - low_y) * width / height
    cam.location = ((low_x + high_x) * 0.5, (low_y + high_y) * 0.5, 5.0)
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "FLAT"
    scene.display.shading.color_type = "SINGLE"
    scene.display.shading.single_color = (0.0, 0.0, 0.0)
    scene.display.render_aa = "8"
    scene.render.film_transparent = True
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    path = os.path.join(APERCUS, "_tuiles", "texte.png")
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True, scene=scene.name)
    mask = lire_image(path)[:, :, 3].copy()
    os.remove(path)
    bpy.data.scenes.remove(scene)
    bpy.data.objects.remove(obj)
    bpy.data.objects.remove(cam)
    bpy.data.curves.remove(curve)
    bpy.data.cameras.remove(camera)
    _ETIQUETTES[key] = mask
    return mask


def ecrire(sheet, text, x, y, height, color=(0.12, 0.14, 0.18)):
    """Écrit un texte sur une planche (coin haut gauche en x, y)."""
    mask = etiquette(text, height)
    h = min(mask.shape[0], sheet.shape[0] - y)
    w = min(mask.shape[1], sheet.shape[1] - x)
    if h <= 0 or w <= 0:
        return
    alpha = mask[:h, :w, None]
    sheet[y:y + h, x:x + w] = sheet[y:y + h, x:x + w] * (1.0 - alpha) + np.array(color, dtype=np.float32) * alpha


def sauver_planche(sheet, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    ecrire_png(path, (np.clip(sheet, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8))
    print("APERCU", path, "%d × %d" % (sheet.shape[1], sheet.shape[0]), os.path.getsize(path), "octets")


# Les instants montrés de chaque animation (en parts de sa durée).
INSTANTS = {"repos": (0.0, 0.2, 0.4, 0.6, 0.78, 0.9), "guet": (0.0, 0.25, 0.45, 0.6, 0.75, 0.9), "marche": tuple(i / 8.0 for i in range(8)),
            "saut": tuple(i / 8.0 for i in range(8)), "mange": (0.0, 0.1, 0.3, 0.48, 0.7, 0.9), "dort": (0.0, 0.25, 0.5, 0.75),
            "grimpe": (0.0, 0.17, 0.33, 0.5, 0.67, 0.83), "caresse": (0.0, 0.17, 0.33, 0.5, 0.67, 0.83),
            "rale": (0.0, 0.1, 0.2, 0.35, 0.6, 0.85), "joue": (0.0, 0.11, 0.22, 0.6, 0.68, 0.87),
            "toilette": (0.0, 0.07, 0.15, 0.3, 0.5, 0.8), "etire": (0.0, 0.1, 0.25, 0.5, 0.75, 0.88),
            "gratte": (0.0, 0.03, 0.06, 0.095, 0.72, 0.85), "alerte": (0.0, 0.05, 0.08, 0.13, 0.25, 0.8)}
VUES = (("trois quarts", 38.0, 16.0), ("profil", 90.0, 5.0))
# Une rangée de gros plans en plus : animation → (repère, os qui le porte, demi-taille du cadre en m).
GROS_PLANS = {"mange": ("gland", "Gland", 0.075), "caresse": ("tete", "Tete", 0.16)}
SOL = np.array([[x, y, 0.0] for x in (-0.25, 0.25) for y in (-0.3, 0.3)])


def images_de(name, animations):
    frames = animations[name]
    return [int(round(share * (len(frames) - 1))) % (len(frames) - 1) for share in INSTANTS[name]]


def relire_personnage(offset):
    """Le personnage d'origine, posé à la place du modèle léger : pour la planche de comparaison seulement."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=SOURCE)
    made = [o for o in bpy.data.objects if o not in before]
    origine = max((o for o in made if o.type == "MESH"), key=lambda o: len(o.data.vertices))
    place = origine.matrix_world.copy()
    origine.parent = None
    origine.modifiers.clear()
    origine.matrix_world = T(offset) @ place
    for other in made:
        if other is not origine:
            bpy.data.objects.remove(other, do_unlink=True)
    return origine


def faire_apercus(scene, rig, piece, m, animations, actions, loin, infos):
    """Les planches d'aperçu, dans ORBMEKA_APERCUS ; la planche d'ensemble dans docs/idees/animaux (ou dans les aperçus
    si rien ne doit être écrit dans le jeu)."""
    def wanted(name):
        return not PLANCHES or name in PLANCHES

    studio = Studio(scene, os.path.join(APERCUS, "_tuiles"))
    for obj in loin.values():
        obj.hide_render = True
    reach = {name: np.concatenate([m.deformer(pose.monde)[0] for pose in animations[name][:-1]] + [SOL]) for name, _, _ in ANIMATIONS}
    for name, seconds, _ in ANIMATIONS:
        if not wanted(name):
            continue
        jouer(rig, actions[name])
        shown = images_de(name, animations)
        width = 1536 // len(shown)
        height = int(width * 0.92)
        close = GROS_PLANS.get(name)
        sheet = np.ones(((len(VUES) + (1 if close else 0)) * height + 26, len(shown) * width, 3), dtype=np.float32)
        for row, (_, azimut, elevation) in enumerate(VUES):
            studio.viser(reach[name], azimut, elevation, width, height)
            for column, frame in enumerate(shown):
                scene.frame_set(frame)
                sheet[26 + row * height:26 + (row + 1) * height, column * width:(column + 1) * width] = studio.rendre()
        if close:
            # Une rangée de plus, de près : ce qu'il tient (le cadre suit le repère posé).
            mark, bone, half = close
            row = len(VUES)
            for column, frame in enumerate(shown):
                centre = np.array(list(animations[name][frame].monde[bone] @ m.r[mark]))
                box = np.array([centre + np.array([x, y, z]) * half for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)])
                studio.viser(box, 25.0, 10.0, width, height, 0.0)
                scene.frame_set(frame)
                sheet[26 + row * height:26 + (row + 1) * height, column * width:(column + 1) * width] = studio.rendre()
        ecrire(sheet, "%s (%s s) : images %s sur %d ; en haut de trois quarts, %s" % (name, ("%g" % seconds).replace(".", ","),
               ", ".join(str(f) for f in shown), len(animations[name]) - 1,
               "au milieu de profil, en bas le gland de près" if close else "en bas de profil"), 8, 3, 20)
        sauver_planche(sheet, os.path.join(APERCUS, name + ".png"))
    rest = np.concatenate([m.points, SOL])
    if wanted("comparaison"):
        # Le personnage d'origine (en haut) et le modèle léger (en bas, première image de « repos ») : de face, de trois
        # quarts, de profil, le visage.
        origine = relire_personnage(infos["decalage"])
        jouer(rig, actions["repos"])
        scene.frame_set(0)
        size = 384
        sheet = np.ones((2 * size + 26, 4 * size, 3), dtype=np.float32)
        face = np.array([list(m.e["tete"].centre + Vector(c)) for c in ((-0.2, -0.2, -0.17), (0.2, -0.2, 0.2))])
        views = ((rest, 0.0, 8.0), (rest, 38.0, 16.0), (rest, 90.0, 5.0), (face, 14.0, 6.0))
        for row, (shown_obj, hidden_obj) in enumerate(((origine, piece), (piece, origine))):
            shown_obj.hide_render = False
            hidden_obj.hide_render = True
            for column, (points, azimut, elevation) in enumerate(views):
                studio.viser(points, azimut, elevation, size, size)
                sheet[26 + row * size:26 + (row + 1) * size, column * size:(column + 1) * size] = studio.rendre()
        bpy.data.objects.remove(origine, do_unlink=True)
        piece.hide_render = False
        ecrire(sheet, "en haut : le personnage (%d triangles) ; en bas : l'écureuil du monde (%d triangles)" % (infos["triangles_origine"], len(m.faces)), 8, 3, 20)
        sauver_planche(sheet, os.path.join(APERCUS, "comparaison.png"))
    jouer(rig, None)
    scene.frame_set(0)
    if wanted("loin"):
        # Les deux pièces figées : de trois quarts, de profil, et petites comme on les verra de loin.
        size = 384
        sheet = np.ones((2 * size + 26, 4 * size, 3), dtype=np.float32)
        piece.hide_render = True
        for row, (name, obj) in enumerate(loin.items()):
            for other in loin.values():
                other.hide_render = other is not obj
            data = np.empty(len(obj.data.vertices) * 3)
            obj.data.vertices.foreach_get("co", data)
            points = np.concatenate([data.reshape(-1, 3), SOL])
            for column, (azimut, elevation, marge) in enumerate(((38.0, 16.0, 0.08), (90.0, 5.0, 0.08), (150.0, 20.0, 0.08), (38.0, 30.0, 5.0))):
                studio.viser(points, azimut, elevation, size, size, marge)
                sheet[26 + row * size:26 + (row + 1) * size, column * size:(column + 1) * size] = studio.rendre()
        for other in loin.values():
            other.hide_render = True
        piece.hide_render = False
        ecrire(sheet, "pièces figées : en haut « Assis » (%d triangles), en bas « Court » (%d triangles)" % tuple(len(o.data.polygons) for o in loin.values()), 8, 3, 20)
        sauver_planche(sheet, os.path.join(APERCUS, "loin.png"))
    if wanted("ensemble"):
        # La planche d'ensemble : une rangée par animation, de trois quarts.
        columns, width, height, band = 8, 176, 160, 24
        sheet = np.ones((30 + len(ANIMATIONS) * (height + band), columns * width, 3), dtype=np.float32)
        ecrire(sheet, "Écureuil du monde : les animations (0.0.9.2, sources_blender/animaux/ecureuil.py)", 8, 5, 20)
        for row, (name, seconds, _) in enumerate(ANIMATIONS):
            jouer(rig, actions[name])
            top = 30 + row * (height + band)
            count = len(animations[name]) - 1
            ecrire(sheet, "%s : %s s, %d images, en boucle" % (name, ("%g" % seconds).replace(".", ","), count), 8, top + 3, 17)
            studio.viser(reach[name], 38.0, 16.0, width, height)
            for column in range(columns):
                scene.frame_set(int(round(column * count / columns)) % count)
                sheet[top + band:top + band + height, column * width:(column + 1) * width] = studio.rendre()
        jouer(rig, None)
        scene.frame_set(0)
        sauver_planche(sheet, os.path.join(DOCS if EXPORTER else APERCUS, "ecureuil_animations.png"))
        if EXPORTER:
            open(os.path.join(DOCS, ".gdignore"), "w").close()
    for obj in loin.values():
        obj.hide_render = False
    for track in rig.animation_data.nla_tracks:
        track.mute = False
    try:
        os.rmdir(studio.temp)
    except OSError:
        pass


# --- Tout faire ------------------------------------------------------------------------------------------------------

def preparer():
    """Construit tout dans une scène vide (rien n'est écrit) : rend la scène, le squelette, la pièce légère, le modèle
    calculé, les poses, les actions, les deux pièces figées et quelques mesures (triangles du personnage, décalage)."""
    if not bpy.app.background:
        raise SystemExit("ecureuil.py : à lancer sans fenêtre (blender --background --factory-startup --python …), pas dans un Blender ouvert.")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.name = "Ecureuil"
    scene.render.fps = FPS
    scene.frame_start = 0
    scene.frame_end = 120
    origine, rig, pieces = lire_personnage()
    pieces = ranger(pieces)
    squelette = lire_squelette(rig)
    maille, marks = construire(pieces, squelette["tete"], "proche")
    # L'origine : au sol (le point le plus bas du modèle léger), sous le milieu du corps (l'os Corps).
    offset = Vector((0.0, -squelette["tete"]["Corps"].y, -min(p.z for p in maille.points)))
    preparer_squelette(rig, offset, marks["gland"] + offset, marks["paupieres"] + offset)
    squelette = lire_squelette(rig)
    squelette["tete"] = {name: head - offset for name, head in squelette["tete"].items()}
    squelette["repos"] = {name: T(-offset) @ rest for name, rest in squelette["repos"].items()}
    m = Modele(maille, marks, squelette, offset)
    print("MODELE : %d triangles, %d sommets ; décalage du personnage (Blender) : %s ; os : %s" % (
        len(m.faces), len(m.points), tuple(round(v, 4) for v in offset), ", ".join("%s (%.3f, %.3f, %.3f)" % (n, *m.tete[n]) for n in ORDRE)))
    animations = calculer_animations(m)
    mesurer(m, animations)
    # La pièce à squelette.
    look = matiere()
    collection = bpy.data.collections.new("Ecureuil")
    scene.collection.children.link(collection)
    for other in list(rig.users_collection):
        other.objects.unlink(rig)
    collection.objects.link(rig)
    piece = objet("Ecureuil", m.points, m.normales, m.faces, m.couleurs, look, collection)
    for name in ORDRE:
        piece.vertex_groups.new(name=name)
    for index in range(len(m.points)):
        for slot in range(4):
            if m.os_poids[index, slot] > 0.0:
                piece.vertex_groups[int(m.os_index[index, slot])].add([index], float(m.os_poids[index, slot]), "REPLACE")
    piece.parent = rig
    piece.modifiers.new("Squelette", "ARMATURE").object = rig
    actions = creer_actions(rig, animations)
    verifier_poses(rig, piece, m, animations, actions)
    # Les deux pièces figées : le modèle refait plus léger, posé, sans squelette.
    far_maille, far_marks = construire(pieces, {name: head for name, head in squelette["tete"].items()}, "loin")
    far = Modele(far_maille, far_marks, squelette, offset)
    jump = animations["saut"]
    top = max(range(len(jump) - 1), key=lambda i: (jump[i].monde["Corps"] @ m.tete["Corps"]).z)
    far_collection = bpy.data.collections.new("Ecureuil_loin")
    scene.collection.children.link(far_collection)
    loin = {}
    for name, pose in (("Assis", animations["repos"][0]), ("Court", jump[top])):
        points, normals = far.deformer(pose.monde)
        points[:, 2] -= points[:, 2].min()
        loin[name] = objet(name, points, normals, far.faces, far.couleurs, look, far_collection)
    print("LOIN : %d triangles par pièce ; « Court » : image %d de saut" % (len(far.faces), top))
    stretched, _ = m.deformer(jump[top].monde)
    print("MESURE corps allongé (image %d de saut) : longueur %.3f m (du museau au bout de la queue), hauteur %.3f m ; assis : hauteur %.3f m, longueur %.3f m"
          % (top, stretched[:, 1].max() - stretched[:, 1].min(), stretched[:, 2].max() - stretched[:, 2].min(), m.points[:, 2].max(), m.points[:, 1].max() - m.points[:, 1].min()))
    # Le personnage d'origine ne sert plus : il sort de la scène (la planche de comparaison le relit).
    infos = {"triangles_origine": len(origine.data.polygons), "decalage": offset.copy()}
    bpy.data.objects.remove(origine, do_unlink=True)
    for other in list(bpy.data.collections):
        if other not in (collection, far_collection):
            bpy.data.collections.remove(other)
    bpy.data.orphans_purge(do_local_ids=True, do_linked_ids=True, do_recursive=True)
    return scene, rig, piece, m, animations, actions, loin, infos


def executer():
    scene, rig, piece, m, animations, actions, loin, infos = preparer()
    if EXPORTER:
        os.makedirs(OUT, exist_ok=True)
        exporter(os.path.join(OUT, "ecureuil.glb"), [piece, rig], True)
        exporter(os.path.join(OUT, "ecureuil_loin.glb"), list(loin.values()), False)
        relire(os.path.join(OUT, "ecureuil.glb"))
        relire(os.path.join(OUT, "ecureuil_loin.glb"))
    if EXPORTER and BLEND:
        # La scène à ouvrir : l'écureuil et ses pistes (« repos » en solo : cliquer l'étoile d'une autre piste pour la
        # voir), les deux pièces figées posées à côté. Enregistrée avant les aperçus : leur studio n'y entre pas.
        solo = rig.animation_data.nla_tracks["repos"]
        for index, obj in enumerate(loin.values()):
            obj.location.x = 1.2 * (index + 1)
        solo.is_solo = True
        scene.frame_set(0)
        bpy.context.preferences.filepaths.save_version = 0
        os.makedirs(os.path.dirname(BLEND), exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=BLEND, check_existing=False, compress=True)
        print("BLEND", BLEND, os.path.getsize(BLEND), "octets")
        solo.is_solo = False
        for obj in loin.values():
            obj.location.x = 0.0
    if APERCUS:
        faire_apercus(scene, rig, piece, m, animations, actions, loin, infos)


if __name__ == "__main__":
    executer()
