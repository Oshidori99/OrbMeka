# OrbMeka 0.0.9.6 (#326 « Premiers hostiles : rats démons et piranhas », demande de l'utilisateur) : le piranha.
# Il doit ressembler à un vrai piranha : corps haut et aplati sur les côtés, front abrupt, dos gris argenté semé de
# petites taches sombres, flancs argentés, ventre et gorge orange-rouge, mâchoire du bas proéminente avec de petites dents
# blanches triangulaires, nageoire de la queue fourchue (bord sombre), dorsale, adipeuse, anale (rouge, bord sombre),
# pectorales et pelviennes orangées, œil sombre cerclé d'argent. Tout est construit ici, à la main.
# Fichier : assets/animals/piranha.glb : **le modèle seul, sans squelette ni animation** (la nage est faite par le jeu,
# qui déforme les sommets selon leur place le long du corps) ; environ 880 triangles, couleurs de sommets (COLOR_0,
# linéaires, dégradés doux d'un sommet à l'autre), une seule matière « Animal » (comme l'écureuil, le renard et le rat
# démon : mêmes réglages d'export, ecureuil.exporter).
# Orientation (axes de Godot) : la tête vers +Z, le dos vers +Y ; origine au milieu du corps (milieu de la longueur, à
# mi-hauteur du corps à l'endroit le plus haut) ; longueur totale (du bout de la mâchoire au bout de la queue) : 1,0
# exactement (le jeu met à l'échelle). Dans Blender : la tête vers -Y, le dos vers +Z.
# Lancer, sans fenêtre :
#   & "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --factory-startup --python sources_blender\animaux\piranha.py
# Variables : ORBMEKA_GAME, ORBMEKA_SANS_EXPORT=1 (ne rien écrire), ORBMEKA_APERCUS=<dossier> (planche d'aperçu
# piranha.png : de profil, de trois quarts, de dessus, de face, de dessous). Fait pour Blender 5.2.
import math, os, random, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Vector

import ecureuil as E
from ecureuil import lineaire

COULEURS = {
    "dos": (0.34, 0.38, 0.43),
    "argent": (0.72, 0.75, 0.78),
    "argent_clair": (0.84, 0.86, 0.88),
    "ventre": (0.90, 0.36, 0.15),
    "taches": (0.17, 0.19, 0.23),
    "nageoire": (0.36, 0.38, 0.42),
    "nageoire_bord": (0.12, 0.12, 0.14),
    "caudale_clair": (0.58, 0.60, 0.63),
    "anale": (0.78, 0.26, 0.13),
    "paire": (0.92, 0.50, 0.26),
    "oeil_cercle": (0.74, 0.66, 0.48),
    "oeil": (0.06, 0.05, 0.05),
    "dents": (0.96, 0.95, 0.90),
}
C = {name: lineaire(color) for name, color in COULEURS.items()}

# Le corps (repère de construction, en m, la tête vers -Y) : dessus, dessous et demi-largeur à chaque y.
CORPS = [  # y, dessus, dessous, demi-largeur
    (-0.462, 0.000, -0.072, 0.030),
    (-0.430, 0.052, -0.100, 0.048),
    (-0.380, 0.112, -0.128, 0.062),
    (-0.320, 0.160, -0.155, 0.070),
    (-0.240, 0.196, -0.180, 0.073),
    (-0.150, 0.212, -0.196, 0.072),
    (-0.060, 0.212, -0.200, 0.068),
    (0.030, 0.195, -0.184, 0.060),
    (0.110, 0.152, -0.142, 0.049),
    (0.180, 0.100, -0.094, 0.036),
    (0.235, 0.064, -0.060, 0.026),
    (0.275, 0.052, -0.048, 0.020),
]
MUSEAU = Vector((0.0, -0.476, -0.040))
QUEUE = Vector((0.0, 0.300, 0.003))
COTES = 14


def interp(keys, x):
    keys = sorted(keys)
    if x <= keys[0][0]:
        return keys[0][1]
    if x >= keys[-1][0]:
        return keys[-1][1]
    i = max(j for j in range(len(keys) - 1) if keys[j][0] <= x)

    def slope(j):
        a, b = keys[max(j - 1, 0)], keys[min(j + 1, len(keys) - 1)]
        return (b[1] - a[1]) / (b[0] - a[0])

    (x0, v0), (x1, v1) = keys[i], keys[i + 1]
    h = x1 - x0
    t = (x - x0) / h
    m0, m1 = slope(i) * h, slope(i + 1) * h
    return (v0 * (2 * t ** 3 - 3 * t ** 2 + 1) + m0 * (t ** 3 - 2 * t ** 2 + t) + v1 * (-2 * t ** 3 + 3 * t ** 2)
            + m1 * (t ** 3 - t ** 2))


def profil(y):
    """(dessus, dessous, demi-largeur) du corps à y (lisse entre les tranches)."""
    return tuple(interp([(r[0], r[k]) for r in CORPS], y) for k in (1, 2, 3))


def surface(y, phi):
    """Point du corps à y, à l'angle phi (degrés ; 0 : côté gauche (+X), 90 : le dos)."""
    top, bottom, half = profil(y)
    middle, h = (top + bottom) * 0.5, (top - bottom) * 0.5
    a = math.radians(phi)
    return Vector((half * math.cos(a), y, middle + h * math.sin(a)))


def normale(y, phi):
    a = surface(y, phi + 1.0) - surface(y, phi - 1.0)
    b = surface(y - 0.002, phi) - surface(y + 0.002, phi)
    n = a.cross(b).normalized()
    top, bottom, _ = profil(y)
    return n if n.dot(surface(y, phi) - Vector((0.0, y, (top + bottom) * 0.5))) > 0.0 else -n


class Piece:
    """Sommets (place, normale) et triangles, avec une couleur à chaque coin (dégradés doux)."""

    def __init__(self):
        self.points, self.normales, self.faces, self.coins = [], [], [], []

    def sommet(self, p, n):
        self.points.append(Vector(p))
        self.normales.append(Vector(n).normalized())
        return len(self.points) - 1

    def face(self, a, b, c, couleurs):
        pa, pb, pc = self.points[a], self.points[b], self.points[c]
        normal = (pb - pa).cross(pc - pa)
        if normal.length < 1e-10:
            return
        ca, cb, cc = couleurs
        if normal.dot(self.normales[a] + self.normales[b] + self.normales[c]) < 0.0:
            b, c, cb, cc = c, b, cc, cb
        self.faces.append((a, b, c))
        self.coins.append((tuple(ca), tuple(cb), tuple(cc)))

    def ajouter(self, maille, miroir=False):
        """Ajoute une maille d'ecureuil.py (une couleur par triangle) ; miroir : retournée de gauche à droite."""
        base = len(self.points)
        for p, n in zip(maille.points, maille.normales):
            self.sommet((-p.x, p.y, p.z) if miroir else p, (-n.x, n.y, n.z) if miroir else n)
        for (a, b, c), color in zip(maille.faces, maille.couleurs):
            self.faces.append((base + a, base + c, base + b) if miroir else (base + a, base + b, base + c))
            self.coins.append((tuple(color),) * 3)

    def miroir_de(self, debut_sommets, debut_faces):
        """Ajoute le miroir (gauche-droite) des sommets et triangles faits depuis ces débuts."""
        base = len(self.points)
        for p, n in zip(self.points[debut_sommets:], self.normales[debut_sommets:]):
            self.sommet((-p.x, p.y, p.z), (-n.x, n.y, n.z))
        shift = base - debut_sommets
        for (a, b, c), (ca, cb, cc) in list(zip(self.faces[debut_faces:], self.coins[debut_faces:])):
            self.faces.append((a + shift, c + shift, b + shift))
            self.coins.append((ca, cc, cb))


def melange(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def lisse(s):
    s = max(0.0, min(1.0, s))
    return s * s * (3.0 - 2.0 * s)


def couleur_corps(p):
    """Couleur d'un point du corps : dos gris foncé, flancs argentés, ventre et gorge orange-rouge."""
    top, bottom, _ = profil(max(-0.462, min(0.275, p.y)))
    s = (p.z - bottom) / max(top - bottom, 1e-6)
    color = melange(C["argent"], C["dos"], lisse((s - 0.6) / 0.3))
    color = melange(color, C["argent_clair"], 0.4 * (1.0 - abs(s - 0.45) / 0.15) if abs(s - 0.45) < 0.15 else 0.0)
    # Le rouge du ventre monte un peu plus haut sur la gorge et s'arrête avant la queue.
    reach = 0.31 + 0.1 * lisse((-0.2 - p.y) / 0.2)
    red = (1.0 - lisse((s - (reach - 0.1)) / 0.12)) * (1.0 - lisse((p.y - 0.12) / 0.1))
    return melange(color, C["ventre"], red)


def corps(piece, anneaux):
    """Le corps : des anneaux ovales (plus hauts que larges) du museau au pédoncule de la queue, fermés par deux pôles."""
    ys = [MUSEAU.y + (QUEUE.y - MUSEAU.y) * (0.5 - 0.5 * math.cos(math.pi * k / (anneaux + 1))) for k in range(1, anneaux + 1)]
    ys = [max(CORPS[0][0], min(CORPS[-1][0], y)) for y in ys]
    grid = [[MUSEAU]] + [[surface(y, 360.0 * j / COTES) for j in range(COTES)] for y in ys] + [[QUEUE]]
    count = len(grid)

    def at(i, j):
        row = grid[max(0, min(count - 1, i))]
        return row[0] if len(row) == 1 else row[j % COTES]

    ids = []
    for i, row in enumerate(grid):
        if len(row) == 1:
            near = grid[1] if i == 0 else grid[-2]
            middle = sum(near, Vector()) / len(near)
            ids.append([piece.sommet(row[0], row[0] - middle)])
            continue
        made = []
        top, bottom, _ = profil(row[0].y)
        centre = Vector((0.0, row[0].y, (top + bottom) * 0.5))
        for j, p in enumerate(row):
            n = (row[(j + 1) % COTES] - row[j - 1]).cross(at(i + 1, j) - at(i - 1, j))
            if n.dot(p - centre) < 0.0:
                n = -n
            made.append(piece.sommet(p, n))
        ids.append(made)
    for i in range(count - 1):
        a, b = ids[i], ids[i + 1]
        for j in range(COTES):
            k = (j + 1) % COTES
            if len(a) == 1:
                tri = (a[0], b[j], b[k])
            elif len(b) == 1:
                tri = (b[0], a[k], a[j])
            else:
                for tri in ((a[j], a[k], b[k]), (a[j], b[k], b[j])):
                    piece.face(*tri, [couleur_corps(piece.points[v]) for v in tri])
                continue
            piece.face(*tri, [couleur_corps(piece.points[v]) for v in tri])


def nageoire(piece, base, bord, epaisseur, couleurs, rangs=(0.0, 0.5, 1.0)):
    """Une nageoire fine, des deux côtés : de la ligne `base` (dans le corps) au contour `bord` (mêmes nombres de points),
    épaisse de `epaisseur` à la base et nulle au bord ; `couleurs` : une par rang (de la base au bord). Elle est dans
    le plan x = 0 (dorsale, anale, queue)."""
    for sign in (1.0, -1.0):
        rows = []
        for f, color in zip(rangs, couleurs):
            half = epaisseur * 0.5 * (1.0 - f)
            row = []
            for b, e in zip(base, bord):
                p = Vector(b).lerp(Vector(e), f)
                row.append(piece.sommet((sign * half, p.y, p.z), (sign, 0.0, 0.0)))
            rows.append((row, color))
        for (low, c0), (high, c1) in zip(rows, rows[1:]):
            for j in range(len(low) - 1):
                piece.face(low[j], low[j + 1], high[j + 1], (c0, c0, c1))
                piece.face(low[j], high[j + 1], high[j], (c0, c1, c1))


def nageoire_paire(piece, base, bord, epaisseur, couleurs, rangs=(0.0, 0.5, 1.0)):
    """Une nageoire paire (pectorale, pelvienne), du côté gauche : comme `nageoire`, dans le plan de sa base et de ses
    rayons (sa normale tournée vers le dehors, +X) ; le miroir est fait ensuite."""
    middle = len(base) // 2
    dehors = (Vector(base[-1]) - Vector(base[0])).cross(Vector(bord[middle]) - Vector(base[middle])).normalized()
    if dehors.x < 0.0:
        dehors = -dehors
    for sign in (1.0, -1.0):
        rows = []
        for f, color in zip(rangs, couleurs):
            half = epaisseur * 0.5 * (1.0 - f)
            rows.append(([piece.sommet(Vector(b).lerp(Vector(e), f) + dehors * (sign * half), dehors * sign)
                          for b, e in zip(base, bord)], color))
        for (low, c0), (high, c1) in zip(rows, rows[1:]):
            for j in range(len(low) - 1):
                piece.face(low[j], low[j + 1], high[j + 1], (c0, c0, c1))
                piece.face(low[j], high[j + 1], high[j], (c0, c1, c1))


def contour(points, count):
    """`count` points répartis le long d'une ligne brisée lissée (Catmull-Rom)."""
    pts = [Vector(p) for p in points]
    fine = []
    for i in range(len(pts) - 1):
        for k in range(10):
            t = k / 10.0
            p0, p1, p2, p3 = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, len(pts) - 1)]
            fine.append(0.5 * (2 * p1 + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    fine.append(pts[-1])
    lengths = [0.0]
    for i in range(1, len(fine)):
        lengths.append(lengths[-1] + (fine[i] - fine[i - 1]).length)
    out = []
    for k in range(count):
        s = lengths[-1] * k / (count - 1)
        i = next(i for i in range(1, len(fine)) if lengths[i] >= s - 1e-9)
        out.append(fine[i - 1].lerp(fine[i], (s - lengths[i - 1]) / max(lengths[i] - lengths[i - 1], 1e-9)))
    return out


def dos(y, enfonce=0.008):
    return Vector((0.0, y, profil(y)[0] - enfonce))


def dessous(y, enfonce=0.008):
    return Vector((0.0, y, profil(y)[1] + enfonce))


def tache(piece, y, phi, rayon, cotes=5):
    """Une petite tache sombre posée sur le flanc gauche (un disque à `cotes` côtés)."""
    p = surface(y, phi)
    n = normale(y, phi)
    up = Vector((0.0, 0.0, 1.0))
    u = (up - n * up.dot(n)).normalized()
    v = n.cross(u)
    centre = piece.sommet(p + n * 0.0022, n)
    ring = []
    for j in range(cotes):
        a = math.tau * j / cotes
        q = p + (u * math.cos(a) * 1.15 + v * math.sin(a)) * rayon
        # Reposée sur la surface (le flanc est courbe).
        yy = q.y
        top, bottom, half = profil(yy)
        middle, h = (top + bottom) * 0.5, (top - bottom) * 0.5
        s = max(-1.0, min(1.0, (q.z - middle) / h))
        q = Vector((half * math.cos(math.asin(s)), yy, q.z)) + n * 0.0022
        ring.append(piece.sommet(q, n))
    for j in range(cotes):
        piece.face(centre, ring[j], ring[(j + 1) % cotes], (C["taches"],) * 3)


def construire():
    piece = Piece()
    corps(piece, 12)

    # Nageoire dorsale : haute, arrondie, au milieu du dos.
    n = 6
    base = [dos(y) for y in np.linspace(-0.10, 0.07, n)]
    bord = contour([dos(-0.10, 0.0), (0.0, -0.075, 0.30), (0.0, -0.02, 0.345), (0.0, 0.03, 0.31), (0.0, 0.06, 0.24), dos(0.07, 0.0)], n)
    nageoire(piece, base, bord, 0.012, (C["nageoire"], C["nageoire"], C["nageoire_bord"]))
    # Nageoire adipeuse : un petit lobe sur le dos, près de la queue.
    n = 4
    base = [dos(y, 0.006) for y in np.linspace(0.175, 0.225, n)]
    bord = contour([dos(0.175, 0.0), (0.0, 0.195, profil(0.2)[0] + 0.03), (0.0, 0.225, profil(0.225)[0] + 0.012), dos(0.228, 0.0)], n)
    nageoire(piece, base, bord, 0.008, (C["nageoire"], C["nageoire_bord"]), (0.0, 1.0))
    # Nageoire anale : longue base sous l'arrière du ventre, la pointe en avant ; rouge, bord sombre.
    n = 6
    base = [dessous(y) for y in np.linspace(0.02, 0.215, n)]
    bord = contour([dessous(0.02, 0.0), (0.0, 0.045, profil(0.045)[1] - 0.09), (0.0, 0.11, profil(0.11)[1] - 0.07),
                    (0.0, 0.19, profil(0.19)[1] - 0.045), dessous(0.215, 0.0)], n)
    nageoire(piece, base, bord, 0.012, (C["anale"], C["anale"], C["nageoire_bord"]))
    # Nageoire de la queue : fourchue, deux lobes ; foncée à la base, plus claire au milieu, bord noir.
    n = 8
    base = [Vector((0.0, 0.272, z)) for z in np.linspace(0.05, -0.046, n)]
    bord = contour([(0.0, 0.50, 0.165), (0.0, 0.465, 0.11), (0.0, 0.425, 0.045), (0.0, 0.405, 0.004), (0.0, 0.425, -0.04),
                    (0.0, 0.465, -0.105), (0.0, 0.50, -0.158)], n)
    nageoire(piece, base, bord, 0.02, (C["nageoire"], C["caudale_clair"], C["nageoire"], C["nageoire_bord"]), (0.0, 0.35, 0.75, 1.0))

    # Les pièces paires, faites à gauche puis en miroir : pectorale, pelvienne, œil, taches (pas en miroir : autres places).
    start_points, start_faces = len(piece.points), len(piece.faces)
    # Pectorale : basse sur le côté, derrière l'ouïe, couchée vers l'arrière.
    base = [surface(y, 318.0) - normale(y, 318.0) * 0.006 for y in np.linspace(-0.27, -0.235, 4)]
    bord = [Vector((0.074, -0.155, -0.165)), Vector((0.084, -0.138, -0.152)), Vector((0.084, -0.138, -0.134)), Vector((0.074, -0.168, -0.118))]
    nageoire_paire(piece, base, bord, 0.008, (C["paire"], C["paire"], melange(C["paire"], C["anale"], 0.5)))
    # Pelvienne : petite, sous le ventre, vers l'arrière.
    base = [surface(y, 285.0) - normale(y, 285.0) * 0.006 for y in np.linspace(-0.085, -0.055, 3)]
    bord = [Vector((0.03, 0.0, -0.25)), Vector((0.037, 0.022, -0.24)), Vector((0.03, 0.01, -0.222))]
    nageoire_paire(piece, base, bord, 0.008, (C["paire"], C["paire"], melange(C["paire"], C["anale"], 0.6)))
    # Œil : sombre, cerclé d'argent doré.
    eye_y, eye_phi = -0.352, 32.0
    spot = surface(eye_y, eye_phi)
    out = normale(eye_y, eye_phi)
    u = (Vector((0.0, 0.0, 1.0)) - out * out.z).normalized()
    v = out.cross(u)
    eye = E.Ellipsoide(spot - out * 0.006, [v, u, out], (0.027, 0.027, 0.013))
    part = E.Maille()
    E.boule(part, eye, 2, C["oeil_cercle"], {"Tete": 1.0})
    piece.ajouter(part)
    pupille(piece, eye, out, 0.019, 8, C["oeil"])
    piece.miroir_de(start_points, start_faces)
    # Petites taches sombres sur le haut des flancs (des deux côtés, à des places différentes).
    for sign, seed in ((1.0, 11), (-1.0, 23)):
        rng = random.Random(seed)
        spots = []
        while len(spots) < 9:
            y, phi = rng.uniform(-0.25, 0.14), rng.uniform(32.0, 62.0)
            if all(abs(y - a) > 0.045 or abs(phi - b) > 10.0 for a, b in spots):
                spots.append((y, phi))
        first_p, first_f = len(piece.points), len(piece.faces)
        for y, phi in spots:
            tache(piece, y, phi, rng.uniform(0.008, 0.012))
        if sign < 0.0:
            # Ces taches-là vont du côté droit : retournées.
            for index in range(first_p, len(piece.points)):
                p, nn = piece.points[index], piece.normales[index]
                piece.points[index] = Vector((-p.x, p.y, p.z))
                piece.normales[index] = Vector((-nn.x, nn.y, nn.z))
            for index in range(first_f, len(piece.faces)):
                a, b, c = piece.faces[index]
                piece.faces[index] = (a, c, b)

    # La mâchoire du bas, proéminente : elle dépasse devant et sous le museau ; argentée dessus, orange dessous.
    tilt = math.radians(16.0)
    along = Vector((0.0, -math.cos(tilt), math.sin(tilt)))
    up = Vector((1.0, 0.0, 0.0)).cross(along)
    jaw = E.Ellipsoide((0.0, -0.432, -0.088), [Vector((1.0, 0.0, 0.0)), along, up], (0.05, 0.072, 0.036))
    points, faces = E.boule_unite(3)
    made = []
    for d in points:
        p = jaw.point(d * 1.02)
        made.append(piece.sommet(p, jaw.normale(jaw.point(d))))
    for a, b, c in faces:
        piece.face(made[a], made[b], made[c], [melange(C["argent"], C["ventre"], lisse(0.6 - 0.9 * d.z)) for d in (points[a], points[b], points[c])])
    # Les dents : petites pyramides blanches en rang sur le bord avant de la mâchoire, pointées vers le haut, devant la
    # lèvre du haut.
    for angle in (-66.0, -44.0, -22.0, 0.0, 22.0, 44.0, 66.0):
        a = math.radians(angle)
        d = Vector((math.sin(a), math.cos(a), 0.62)).normalized()
        p = jaw.centre + jaw.axes[0] * (d.x * jaw.demi[0]) + jaw.axes[1] * (d.y * jaw.demi[1]) + jaw.axes[2] * (d.z * jaw.demi[2])
        dent(piece, p, Vector((0.0, -0.15, 1.0)), 0.0075, 0.019)
    return piece


def pupille(piece, e, direction, rayon, cotes, couleur):
    """La pupille : un disque sombre qui suit la surface de l'œil."""
    direction = direction.normalized()
    up = Vector((0.0, 0.0, 1.0))
    u = (up - direction * up.dot(direction)).normalized()
    v = direction.cross(u)
    top = e.centre + direction * e.sortie(e.centre, direction)

    def on(offset):
        d = (top + offset - e.centre).normalized()
        p = e.centre + d * e.sortie(e.centre, d)
        n = e.normale(p)
        return piece.sommet(p + n * 0.0012, n)

    pole = on(Vector())
    ring = [on((u * math.cos(a) + v * math.sin(a)) * rayon) for a in (math.tau * j / cotes for j in range(cotes))]
    for j in range(cotes):
        piece.face(pole, ring[j], ring[(j + 1) % cotes], (couleur,) * 3)


def dent(piece, base, axe, rayon, hauteur):
    """Une petite dent triangulaire (pyramide à base triangulaire), sa base enfoncée sous `base`."""
    axe = Vector(axe).normalized()
    helper = Vector((0.0, 1.0, 0.0)) if abs(axe.y) < 0.9 else Vector((1.0, 0.0, 0.0))
    u = helper.cross(axe).normalized()
    v = axe.cross(u)
    sunk = base - axe * 0.004
    corners = [sunk + (u * math.cos(a) + v * math.sin(a)) * rayon for a in (math.tau * k / 3.0 + math.pi / 2.0 for k in range(3))]
    tip = base + axe * hauteur
    color = (C["dents"],) * 3
    for k in range(3):
        a, b = corners[k], corners[(k + 1) % 3]
        out = ((a + b) * 0.5 - sunk).normalized()
        ia, ib = piece.sommet(a, out), piece.sommet(b, out)
        it = piece.sommet(tip, (out + axe * 0.3).normalized())
        piece.face(ia, ib, it, color)


# --- Tout faire ------------------------------------------------------------------------------------------------------

def objet(name, piece, mat, collection, scale, origin):
    points = [(p - origin) * scale for p in piece.points]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(p) for p in points], [], [tuple(f) for f in piece.faces])
    mesh.shade_smooth()
    mesh.normals_split_custom_set_from_vertices([tuple(n) for n in piece.normales])
    layer = mesh.color_attributes.new("Couleur", "FLOAT_COLOR", "CORNER")
    flat = []
    for poly in mesh.polygons:
        for k in range(poly.loop_total):
            flat.extend([*piece.coins[poly.index][k], 1.0])
    layer.data.foreach_set("color", flat)
    mesh.color_attributes.active_color = layer
    mesh.color_attributes.render_color_index = 0
    mesh.materials.append(mat)
    count = len(mesh.polygons)
    mesh.validate()
    if len(mesh.polygons) != count:
        raise SystemExit("piranha.py : des triangles ont été enlevés par Blender (%d → %d)" % (count, len(mesh.polygons)))
    made = bpy.data.objects.new(name, mesh)
    collection.objects.link(made)
    return made


def apercus(scene, obj, dossier):
    studio = E.Studio(scene, os.path.join(dossier, "_tuiles"))
    studio.ground.location.z = -0.35
    data = np.empty(len(obj.data.vertices) * 3)
    obj.data.vertices.foreach_get("co", data)
    points = data.reshape(-1, 3)
    size = 512
    views = ((90.0, 0.0), (55.0, 14.0), (0.0, 89.0), (0.0, 0.0), (180.0, 8.0), (-70.0, 8.0))
    sheet = np.ones((2 * size, 3 * size, 3), dtype=np.float32)
    for index, (azimut, elevation) in enumerate(views):
        studio.viser(points, azimut, elevation, size, size)
        row, column = divmod(index, 3)
        sheet[row * size:(row + 1) * size, column * size:(column + 1) * size] = studio.rendre()
    E.sauver_planche(sheet, os.path.join(dossier, "piranha.png"))
    try:
        os.rmdir(studio.temp)
    except OSError:
        pass


def executer():
    if not bpy.app.background:
        raise SystemExit("piranha.py : à lancer sans fenêtre (blender --background --factory-startup --python …).")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.name = "Piranha"
    piece = construire()
    pts = np.array([list(p) for p in piece.points])
    length = pts[:, 1].max() - pts[:, 1].min()
    deepest = max(CORPS, key=lambda r: r[1] - r[2])
    origin = Vector((0.0, (pts[:, 1].max() + pts[:, 1].min()) * 0.5, (deepest[1] + deepest[2]) * 0.5))
    scale = 1.0 / length
    collection = bpy.data.collections.new("Piranha")
    scene.collection.children.link(collection)
    obj = objet("Piranha", piece, E.matiere(), collection, scale, origin)
    data = np.empty(len(obj.data.vertices) * 3)
    obj.data.vertices.foreach_get("co", data)
    data = data.reshape(-1, 3)
    print("MODELE : %d triangles, %d sommets ; longueur %.4f (y de %.4f à %.4f), hauteur %.3f, largeur %.3f"
          % (len(piece.faces), len(piece.points), data[:, 1].max() - data[:, 1].min(), data[:, 1].min(), data[:, 1].max(),
             data[:, 2].max() - data[:, 2].min(), data[:, 0].max() - data[:, 0].min()))
    if E.EXPORTER:
        os.makedirs(E.OUT, exist_ok=True)
        path = os.path.join(E.OUT, "piranha.glb")
        E.exporter(path, [obj], False)
        E.relire(path)
    if E.APERCUS:
        apercus(scene, obj, E.APERCUS)


if __name__ == "__main__":
    executer()
