# OrbMeka 0.0.9.6 (#326 « Premiers hostiles : rats démons et piranhas », demande de l'utilisateur) : le rat démon.
# Pas de personnage source : toutes les pièces sont construites ici, à la main, avec les outils d'ecureuil.py (même
# maillage léger, mêmes poses, même export que l'écureuil et le renard : une seule pièce à squelette, couleurs de
# sommets, une seule matière « Animal », origine au sol sous le milieu du corps, le museau vers -Y dans Blender, donc
# vers +Z dans Godot).
# Choix de l'utilisateur (12.12) : une vraie forme de rat (corps allongé en poire, museau pointu, oreilles rondes, longue
# queue fine, pattes courtes), mais pas réaliste : pelage lisse et stylisé, **entièrement violet** ; ventre, gorge et
# dedans des oreilles lavande ; petites pattes violet rosé ; deux petites cornes arrondies violet très sombre (c'est un
# « démon ») ; yeux jaune ambré, sans reflet. Pas de joues roses (on peut l'attaquer : pas trop mignon), rien
# d'effrayant (deux petites incisives blanches discrètes, pas de crocs).
# Os (13) : Corps (racine : arrière du corps), Poitrine (avant du corps), Tete, Machoire (la mâchoire du bas, pour mordre),
# Paupieres (cachées, à l'échelle 0,001, sauf pour cligner et dormir), PatteAvant.G/D, PatteArriere.G/D, Queue1 à Queue4.
# G : gauche de l'animal, à +X.
# Fichiers : assets/animals/rat_demon.glb (animations, 30 images/s, sur place, en boucle : repos 4 s, guet 2 s,
# marche 0,6 s, course 0,4 s, mange 2 s, dort 4 s, mord 0,5 s) et assets/animals/rat_demon_loin.glb (deux pièces figées
# pour le dessin en série : « Assis » = la première image de repos, « Court » = le haut du galop) ;
# ..\Blender\rat_demon.blend (hors du dépôt).
# Mesures (modèle, au repos, première image de « repos ») : hauteur (haut de la boîte : les oreilles) 0,225 ; longueur du
# nez au bout de l'arrière-train (sans la queue) 0,545 ; queue 0,50 ; longueur totale 1,0 ; dressé (guet) : 0,41.
# Le jeu met à l'échelle (hauteur = haut de la boîte du modèle).
# Lancer, sans fenêtre :
#   & "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --factory-startup --python sources_blender\animaux\rat_demon.py
# Variables : celles d'ecureuil.py (ORBMEKA_GAME, ORBMEKA_SANS_EXPORT, ORBMEKA_APERCUS, ORBMEKA_PLANCHES), et
# ORBMEKA_BLEND_RAT=<fichier>. Fait pour Blender 5.2.
import math, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Quaternion, Vector

import ecureuil as E
from ecureuil import T, rx, ry, rz, doux, paliers, courbe, lineaire

BLEND = os.environ.get("ORBMEKA_BLEND_RAT", os.path.join(os.path.dirname(E.GAME), "Blender", "rat_demon.blend"))

# Os, parents avant enfants.
ORDRE = ["Corps", "Poitrine", "Tete", "Machoire", "Paupieres", "PatteAvant.G", "PatteAvant.D", "PatteArriere.G",
         "PatteArriere.D", "Queue1", "Queue2", "Queue3", "Queue4"]
E.ORDRE = ORDRE
PARENTS = {"Corps": None, "Poitrine": "Corps", "Tete": "Poitrine", "Machoire": "Tete", "Paupieres": "Tete",
           "PatteAvant.G": "Poitrine", "PatteAvant.D": "Poitrine", "PatteArriere.G": "Corps", "PatteArriere.D": "Corps",
           "Queue1": "Corps", "Queue2": "Queue1", "Queue3": "Queue2", "Queue4": "Queue3"}

# Couleurs d'écran (0 à 1), converties en linéaire pour les sommets.
COULEURS = {
    "pelage": (0.47, 0.30, 0.66),
    "ventre": (0.79, 0.70, 0.91),
    "oreille_dedans": (0.84, 0.68, 0.88),
    "pattes": (0.80, 0.56, 0.77),
    "nez": (0.56, 0.32, 0.58),
    "cornes": (0.19, 0.10, 0.26),
    "oeil": (0.97, 0.70, 0.13),
    "pupille": (0.14, 0.06, 0.12),
    "dents": (0.97, 0.95, 0.90),
    "queue_bout": (0.68, 0.47, 0.74),
    "paupiere_trait": (0.24, 0.12, 0.31),
    "gueule": (0.34, 0.12, 0.24),
}
C = {name: lineaire(color) for name, color in COULEURS.items()}

# Finesse : lissés (côtés, anneaux), boules (divisions), calottes (côtés, couronnes) ; None : pièce absente.
DETAIL = {
    "proche": {"corps": (14, 14), "tete": (14, 12), "queue": (8, 18), "oreille": 3, "oreille_dedans": (10, 2), "oeil": 3,
               "pupille": (10, 2), "paupiere": 2, "corne": (6, 4), "nez": 2, "dent": 2, "gueule": 2, "machoire": 2, "epaule": 2,
               "bras": 6, "patte": 2, "cuisse": 3, "jambe": 6, "pied": 2},
    "loin": {"corps": (8, 8), "tete": (8, 7), "queue": (5, 8), "oreille": 2, "oreille_dedans": None, "oeil": 1,
             "pupille": None, "paupiere": None, "corne": (4, 2), "nez": 1, "dent": None, "gueule": None, "machoire": 1, "epaule": None,
             "bras": 5, "patte": 1, "cuisse": 2, "jambe": 5, "pied": 1},
}

# --- Les formes (repère de construction : X gauche de l'animal, Y vers l'arrière, Z vers le haut ; sol vers z = 0) ---

# Corps : une poire couchée, de l'arrière-train (y = +0,225) au cou (y = -0,165, caché dans la tête).
CORPS_Y = (0.225, -0.165)
CORPS_LARGEUR = [(0.225, 0.088), (0.10, 0.092), (0.0, 0.082), (-0.10, 0.066), (-0.165, 0.058)]
CORPS_DESSUS = [(0.225, 0.084), (0.08, 0.088), (-0.05, 0.073), (-0.165, 0.062)]
CORPS_DESSOUS = [(0.225, 0.074), (0.08, 0.075), (-0.05, 0.061), (-0.165, 0.052)]
CORPS_MILIEU = [(0.225, 0.105), (0.08, 0.110), (-0.05, 0.105), (-0.165, 0.110)]
CORPS_ROND = 0.6
# Tête : de l'arrière du crâne (y = -0,085, dans le corps) au bout du museau pointu (y = -0,315).
TETE_Y = (-0.085, -0.315)
TETE_LARGEUR = [(-0.085, 0.062), (-0.145, 0.062), (-0.19, 0.055), (-0.235, 0.042), (-0.275, 0.030), (-0.315, 0.021)]
TETE_DESSUS = [(-0.085, 0.058), (-0.145, 0.058), (-0.19, 0.049), (-0.235, 0.036), (-0.275, 0.026), (-0.315, 0.019)]
TETE_DESSOUS = [(-0.085, 0.050), (-0.145, 0.048), (-0.19, 0.039), (-0.235, 0.028), (-0.275, 0.020), (-0.315, 0.016)]
TETE_MILIEU = [(-0.085, 0.130), (-0.145, 0.130), (-0.21, 0.118), (-0.275, 0.105), (-0.315, 0.099)]
TETE_ROND = 0.5
# Queue : son chemin au repos (elle sort du bas de l'arrière-train et se couche au sol), ses rayons, ses os.
QUEUE_CHEMIN = [(0.0, 0.19, 0.088), (0.0, 0.235, 0.075), (0.0, 0.29, 0.046), (0.0, 0.35, 0.026), (0.0, 0.43, 0.017),
                (0.0, 0.54, 0.014), (0.0, 0.675, 0.012)]
QUEUE_RAYONS = [(0.0, 0.0165), (0.06, 0.0145), (0.48, 0.004)]
QUEUE_OS = [0.0, 0.10, 0.215, 0.335]
NEZ_BAS = 0.009

# Têtes des os (repère de construction) et sens de chaque os (pour Blender seulement).
TETES = {
    "Corps": Vector((0.0, 0.0, 0.105)), "Poitrine": Vector((0.0, -0.045, 0.105)), "Tete": Vector((0.0, -0.125, 0.12)),
    "Machoire": Vector((0.0, -0.205, 0.09)), "Paupieres": Vector((0.0, -0.19, 0.12)),
    "PatteAvant.G": Vector((0.040, -0.085, 0.085)), "PatteArriere.G": Vector((0.058, 0.11, 0.095)),
}
for _name in ("PatteAvant", "PatteArriere"):
    _h = TETES[_name + ".G"]
    TETES[_name + ".D"] = Vector((-_h.x, _h.y, _h.z))
SENS = {"Corps": (0.0, -0.04, 0.0), "Poitrine": (0.0, -0.04, 0.0), "Tete": (0.0, -0.05, 0.0), "Machoire": (0.0, -0.04, 0.0),
        "Paupieres": (0.0, 0.0, 0.02), "PatteAvant.G": (0.0, 0.0, -0.04), "PatteAvant.D": (0.0, 0.0, -0.04),
        "PatteArriere.G": (0.0, 0.0, -0.04), "PatteArriere.D": (0.0, 0.0, -0.04)}


def interp(keys, x):
    """Valeur lisse à x d'une courbe qui passe par les clés (x, valeur), x décroissants ou croissants."""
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


def section(y_span, largeur, dessus, dessous, milieu, rond, theta):
    """Une tranche d'un lissé allongé le long de Y : (centre, demi-largeur, demi-hauteur dessus, dessous) ; theta de 0
    (premier bout) à pi (second bout) : les tranches se resserrent aux deux bouts, arrondis."""
    y0 = (y_span[0] + y_span[1]) * 0.5
    half = (y_span[0] - y_span[1]) * 0.5
    y = y0 + half * math.cos(theta)
    env = max(0.0, math.sin(theta)) ** rond
    return (Vector((0.0, y, interp(milieu, y))), interp(largeur, y) * env, interp(dessus, y) * env, interp(dessous, y) * env)


def surface(y_span, largeur, dessus, dessous, milieu, rond, y, phi):
    """Point du lissé à la hauteur y, à l'angle phi (0 : côté gauche, 90 : dessus)."""
    y0 = (y_span[0] + y_span[1]) * 0.5
    half = (y_span[0] - y_span[1]) * 0.5
    theta = math.acos(max(-1.0, min(1.0, (y - y0) / half)))
    c, w, up, down = section(y_span, largeur, dessus, dessous, milieu, rond, theta)
    s = math.sin(math.radians(phi))
    return c + Vector((w * math.cos(math.radians(phi)), 0.0, (up if s >= 0.0 else down) * s))


def surface_tete(y, phi):
    return surface(TETE_Y, TETE_LARGEUR, TETE_DESSUS, TETE_DESSOUS, TETE_MILIEU, TETE_ROND, y, phi)


def normale_tete(y, phi):
    d = 0.002
    a = surface_tete(y, phi + 1.0) - surface_tete(y, phi - 1.0)
    b = surface_tete(y - d, phi) - surface_tete(y + d, phi)
    n = a.cross(b).normalized()
    out = surface_tete(y, phi) - Vector((0.0, y, interp(TETE_MILIEU, y)))
    return n if n.dot(out) > 0.0 else -n


def lisse(maille, sections, cotes, couleur, poids):
    """Surface lisse fermée : des anneaux (centre, axe x, axe z, demi x, demi z dessus, demi z dessous) ; un anneau de
    taille nulle est un pôle. couleur(i, phi, milieu) : couleur de la bande entre les anneaux i et i + 1 ; poids(point)."""
    grille = []
    for c, ax, az, dx, up, down in sections:
        c = Vector(c)
        if dx <= 1e-9:
            grille.append([c])
            continue
        ring = []
        for j in range(cotes):
            phi = math.tau * j / cotes
            s = math.sin(phi)
            ring.append(c + ax * (dx * math.cos(phi)) + az * ((up if s >= 0.0 else down) * s))
        grille.append(ring)
    count = len(grille)

    def at(i, j):
        row = grille[max(0, min(count - 1, i))]
        return row[0] if len(row) == 1 else row[j % cotes]

    ids = []
    for i, row in enumerate(grille):
        if len(row) == 1:
            near = grille[1] if i == 0 else grille[-2]
            middle = sum(near, Vector()) / len(near)
            ids.append([maille.sommet(row[0], (row[0] - middle).normalized(), poids(row[0]))])
            continue
        centre = Vector(sections[i][0])
        made = []
        for j, p in enumerate(row):
            along = at(i + 1, j) - at(i - 1, j)
            around = row[(j + 1) % cotes] - row[j - 1]
            n = around.cross(along)
            if n.dot(p - centre) < 0.0:
                n = -n
            made.append(maille.sommet(p, n, poids(p)))
        ids.append(made)
    for i in range(count - 1):
        a, b = ids[i], ids[i + 1]
        for j in range(cotes):
            k = (j + 1) % cotes
            phi = math.degrees(math.tau * (j + 0.5) / cotes)
            if len(a) == 1:
                mid = (maille.points[a[0]] + maille.points[b[j]] + maille.points[b[k]]) / 3.0
                maille.face(a[0], b[j], b[k], couleur(i, phi, mid))
            elif len(b) == 1:
                mid = (maille.points[b[0]] + maille.points[a[j]] + maille.points[a[k]]) / 3.0
                maille.face(b[0], a[k], a[j], couleur(i, phi, mid))
            else:
                mid = (maille.points[a[j]] + maille.points[a[k]] + maille.points[b[j]] + maille.points[b[k]]) / 4.0
                color = couleur(i, phi, mid)
                maille.face(a[j], a[k], b[k], color)
                maille.face(a[j], b[k], b[j], color)


def lisse_y(maille, y_span, largeur, dessus, dessous, milieu, rond, cotes, anneaux, couleur, poids):
    """Un lissé allongé le long de Y (corps, tête)."""
    sections = []
    for i in range(anneaux):
        c, w, up, down = section(y_span, largeur, dessus, dessous, milieu, rond, math.pi * i / (anneaux - 1))
        sections.append((c, Vector((1.0, 0.0, 0.0)), Vector((0.0, 0.0, 1.0)), w, up, down))
    lisse(maille, sections, cotes, couleur, poids)


def lisse_chemin(maille, points, rayons, cotes, couleur, poids, bout_rond=True):
    """Un tube rond le long d'un chemin (queue, cornes, pattes) : rayons(part de 0 à 1) ; bouts fermés."""
    points = [Vector(p) for p in points]
    count = len(points)
    sections = []
    previous = None
    for i, p in enumerate(points):
        along = (points[min(i + 1, count - 1)] - points[max(i - 1, 0)]).normalized()
        if previous is None:
            helper = Vector((1.0, 0.0, 0.0)) if abs(along.x) < 0.9 else Vector((0.0, 0.0, 1.0))
            ax = (helper - along * helper.dot(along)).normalized()
        else:
            ax = (previous - along * previous.dot(along)).normalized()
        previous = ax
        az = along.cross(ax).normalized()
        r = rayons(i / (count - 1))
        sections.append((p, ax, az, r, r, r))
    start = points[0] - (points[1] - points[0]).normalized() * sections[0][3] * 0.6
    end = points[-1] + (points[-1] - points[-2]).normalized() * sections[-1][3] * (0.9 if bout_rond else 0.3)
    sections = [(start, None, None, 0.0, 0.0, 0.0)] + sections + [(end, None, None, 0.0, 0.0, 0.0)]
    lisse(maille, sections, cotes, couleur, poids)


def boule_coloree(maille, e, n, couleur, poids):
    """Comme ecureuil.boule, avec une couleur par triangle : couleur(point du milieu dans le repère de l'ellipsoïde)."""
    points, faces = E.boule_unite(n)
    swell = 1.0 + 0.6 * (1.0 - math.cos(math.pi / (4.0 * n)))
    made = [maille.sommet(e.point(d * swell), e.normale(e.point(d)), poids) for d in points]
    for a, b, c in faces:
        maille.face(made[a], made[b], made[c], couleur((points[a] + points[b] + points[c]) / 3.0))


def pastille(maille, e, direction, demi_u, demi_v, cotes, anneaux, couleur, poids, levee):
    """Une tache posée sur un ellipsoïde (la pupille sur l'œil) : un petit disque ovale, centré là où `direction` sort
    de l'ellipsoïde, qui en suit la surface (relevé de `levee`)."""
    direction = Vector(direction).normalized()
    u, v, _ = repere(direction)
    top = e.centre + direction * e.sortie(e.centre, direction)

    def on(offset):
        d = (top + offset - e.centre).normalized()
        p = e.centre + d * e.sortie(e.centre, d)
        n = e.normale(p)
        return maille.sommet(p + n * levee, n, poids)

    pole = on(Vector())
    rings = []
    for k in range(1, anneaux + 1):
        f = k / anneaux
        rings.append([on((u * (demi_u * math.cos(a)) + v * (demi_v * math.sin(a))) * f)
                      for a in (math.tau * j / cotes for j in range(cotes))])
    for j in range(cotes):
        maille.face(pole, rings[0][j], rings[0][(j + 1) % cotes], couleur)
    for low, high in zip(rings, rings[1:]):
        for j in range(cotes):
            k = (j + 1) % cotes
            maille.face(low[j], high[j], high[k], couleur)
            maille.face(low[j], high[k], low[k], couleur)


def repere(n, up=Vector((0.0, 0.0, 1.0))):
    """Trois axes (u, v, n) : n donné, v le plus près possible de `up`."""
    n = Vector(n).normalized()
    v = (up - n * up.dot(n)).normalized()
    return v.cross(n).normalized(), v, n


# --- Le modèle ----------------------------------------------------------------------------------------------------

def chemin_queue():
    """La queue au repos : points le long de son chemin (lissé), longueurs, et la place à une longueur donnée."""
    pts = [Vector(p) for p in QUEUE_CHEMIN]
    fine = []
    for i in range(len(pts) - 1):
        for k in range(8):
            t = k / 8.0
            # Catmull-Rom entre les points du chemin.
            p0, p1, p2, p3 = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, len(pts) - 1)]
            fine.append(0.5 * (2 * p1 + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    fine.append(pts[-1])
    lengths = [0.0]
    for i in range(1, len(fine)):
        lengths.append(lengths[-1] + (fine[i] - fine[i - 1]).length)

    def place(s):
        s = max(0.0, min(lengths[-1], s))
        for i in range(1, len(fine)):
            if lengths[i] >= s:
                return fine[i - 1].lerp(fine[i], (s - lengths[i - 1]) / max(lengths[i] - lengths[i - 1], 1e-9))
        return fine[-1]

    return place, lengths[-1]


def rayon_queue(s):
    return interp(QUEUE_RAYONS, s)


def poids_queue(s):
    """Chaque anneau de la queue suit ses os, mélangés autour de chaque jointure."""
    zone = 0.035
    for index in range(1, len(QUEUE_OS)):
        joint = QUEUE_OS[index]
        if s < joint - zone:
            return {"Queue%d" % index: 1.0}
        if s <= joint + zone:
            t = doux((s - (joint - zone)) / (2.0 * zone))
            return {"Queue%d" % index: 1.0 - t, "Queue%d" % (index + 1): t} if t > 0.0 else {"Queue%d" % index: 1.0}
    return {"Queue%d" % len(QUEUE_OS): 1.0}


def construire(niveau):
    """Le rat dans son repère de construction : rend (maille, repères)."""
    d = DETAIL[niveau]
    maille = E.Maille()
    marks = {}

    # Le corps : arrière (Corps), avant (Poitrine), le cou un peu avec la tête.
    def poids_corps(p):
        front = doux((0.03 - p.y) / 0.09)
        head = doux((-0.11 - p.y) / 0.045) * 0.6
        weights = {"Corps": (1.0 - front), "Poitrine": front * (1.0 - head), "Tete": front * head}
        return {k: v for k, v in weights.items() if v > 1e-4}

    def couleur_corps(i, phi, mid):
        belly = 205.0 < phi < 335.0 and mid.y < 0.15
        return C["ventre"] if belly else C["pelage"]

    lisse_y(maille, CORPS_Y, CORPS_LARGEUR, CORPS_DESSUS, CORPS_DESSOUS, CORPS_MILIEU, CORPS_ROND, d["corps"][0], d["corps"][1],
            couleur_corps, poids_corps)

    # La tête : museau pointu ; la gorge lavande.
    def couleur_tete(i, phi, mid):
        throat = 215.0 < phi < 325.0 and mid.y > -0.215
        return C["ventre"] if throat else C["pelage"]

    lisse_y(maille, TETE_Y, TETE_LARGEUR, TETE_DESSUS, TETE_DESSOUS, TETE_MILIEU, TETE_ROND, d["tete"][0], d["tete"][1],
            couleur_tete, lambda p: {"Tete": 1.0})

    # Le nez, au bout du museau.
    tip = TETE_Y[1]
    nose = E.Ellipsoide((0.0, tip + 0.004, interp(TETE_MILIEU, tip) + 0.0025), [(1, 0, 0), (0, 1, 0), (0, 0, 1)], (0.0115, 0.0085, NEZ_BAS))
    E.boule(maille, nose, d["nez"], C["nez"], {"Tete": 1.0})
    marks["nez"] = nose.centre.copy()

    # La mâchoire du bas, sous le museau (lavande, comme la gorge) : à moitié sortie du dessous de la tête.
    a, b = surface_tete(-0.205, 270.0), surface_tete(-0.29, 270.0)
    along = (b - a).normalized()
    middle = surface_tete(-0.249, 270.0)
    jaw = E.Ellipsoide((0.0, middle.y, middle.z + 0.001), [(1, 0, 0), along, Vector((1, 0, 0)).cross(along)], (0.02, 0.047, 0.0105))
    E.boule(maille, jaw, d["machoire"], C["ventre"], {"Machoire": 1.0})
    if d["gueule"]:
        # Le dedans de la gueule, sombre : caché par la mâchoire fermée, il se voit quand elle s'ouvre.
        mouth = E.Ellipsoide((0.0, middle.y - 0.002, middle.z + 0.0035), jaw.axes, (0.0155, 0.038, 0.0065))
        E.boule(maille, mouth, d["gueule"], C["gueule"], {"Tete": 1.0})

    # Deux petites incisives, sous le bout du museau.
    if d["dent"]:
        part = E.Maille()
        under = surface_tete(tip + 0.013, 270.0)
        tooth = E.Ellipsoide((0.0042, under.y, under.z - 0.002), [(1, 0, 0), (0, 1, 0), (0, 0, 1)], (0.0034, 0.0024, 0.0062))
        E.boule(part, tooth, d["dent"], C["dents"], {"Tete": 1.0})
        maille.ajouter(part)
        maille.ajouter(part, miroir=True)

    # Les pièces paires : faites à gauche, puis leur miroir.
    part = E.Maille()
    # Oreille ronde, fine, tournée vers l'avant et le côté ; le dedans lavande.
    ear_n = Vector((0.55, -1.0, 0.22)).normalized()
    u, v, n = repere(ear_n)
    ear = E.Ellipsoide((0.044, -0.118, 0.187), [u, v, n], (0.036, 0.038, 0.0085))
    E.boule(part, ear, d["oreille"], C["pelage"], {"Tete": 1.0})
    if d["oreille_dedans"]:
        inner = E.Ellipsoide(ear.centre + n * 0.0045 + v * 0.0045, [u, v, n], (0.026, 0.027, 0.0068))
        E.calotte(part, inner, ear, d["oreille_dedans"][0], d["oreille_dedans"][1], C["oreille_dedans"], {"Tete": 1.0}, 0.0, 0.0008)
    # Œil ambré, posé sur le côté de la tête, la pupille un peu tournée vers l'avant.
    eye_y, eye_phi = -0.192, 32.0
    spot = surface_tete(eye_y, eye_phi)
    out = normale_tete(eye_y, eye_phi)
    out = (out + Vector((0.0, -0.25, 0.05))).normalized()
    u, v, n = repere(out)
    eye = E.Ellipsoide(spot - n * 0.0045, [u, v, n], (0.0145, 0.0135, 0.0105))
    E.boule(part, eye, d["oeil"], C["oeil"], {"Tete": 1.0})
    if d["pupille"]:
        look = (n + Vector((0.0, -0.22, 0.0))).normalized()
        pastille(part, eye, look, 0.0052, 0.0072, d["pupille"][0], d["pupille"][1], C["pupille"], {"Tete": 1.0}, 0.0006)
    if d["paupiere"]:
        # Paupière : couvre l'œil (os Paupieres, caché à l'échelle 0,001 quand l'œil est ouvert) ; un trait sombre.
        lid = E.Ellipsoide(eye.centre + n * 0.0008, [u, v, n], (0.0168, 0.0155, 0.0125))

        def couleur_paupiere(local):
            return C["paupiere_trait"] if (-0.32 < local.y < 0.02 and local.z > 0.5) else C["pelage"]

        boule_coloree(part, lid, d["paupiere"], couleur_paupiere, {"Paupieres": 1.0})
    # Petite corne arrondie, un peu penchée vers l'arrière et le côté.
    if d["corne"]:
        base = surface_tete(-0.152, 68.0)
        axis = Vector((0.3, 0.3, 1.0)).normalized()
        back = Vector((0.0, 1.0, 0.0))
        pts = []
        for k in range(d["corne"][1] + 1):
            t = k / d["corne"][1]
            bend = (axis + back * (0.35 * t * t)).normalized()
            pts.append(base + axis * (-0.01) + bend * (0.036 * t))
        lisse_chemin(part, pts, lambda t: 0.012 * (1.0 - 0.5 * t ** 1.5), d["corne"][0], lambda i, phi, mid: C["cornes"],
                     lambda p: {"Tete": 1.0})
    # Patte avant : l'épaule (cachée en partie dans le corps), l'avant-bras, la petite main violet rosé.
    if d["epaule"]:
        E.boule(part, E.Ellipsoide((0.041, -0.083, 0.074), [(1, 0, 0), (0, 1, 0), (0, 0, 1)], (0.019, 0.025, 0.03)), d["epaule"],
                C["pelage"], {"PatteAvant.G": 1.0})
    lisse_chemin(part, [(0.042, -0.086, 0.066), (0.0435, -0.096, 0.042), (0.0445, -0.104, 0.018)],
                 lambda t: 0.0125 - 0.004 * t, d["bras"], lambda i, phi, mid: C["pelage"] if mid.z > 0.03 else C["pattes"],
                 lambda p: {"PatteAvant.G": 1.0})
    hand = E.Ellipsoide((0.045, -0.1125, 0.0095), [(1, 0, 0), (0, 1, 0), (0, 0, 1)], (0.0125, 0.018, 0.0088))
    E.boule(part, hand, d["patte"], C["pattes"], {"PatteAvant.G": 1.0})
    # Patte arrière : la cuisse (bosse sur le côté de l'arrière-train), la jambe, le long pied violet rosé.
    tilt = math.radians(-22.0)
    thigh = E.Ellipsoide((0.062, 0.114, 0.083), [(1, 0, 0), (0, math.cos(tilt), math.sin(tilt)), (0, -math.sin(tilt), math.cos(tilt))],
                         (0.031, 0.056, 0.048))
    E.boule(part, thigh, d["cuisse"], C["pelage"], {"PatteArriere.G": 1.0})
    lisse_chemin(part, [(0.064, 0.133, 0.058), (0.0645, 0.143, 0.036), (0.065, 0.150, 0.017)], lambda t: 0.0115 - 0.003 * t,
                 d["jambe"], lambda i, phi, mid: C["pelage"] if mid.z > 0.03 else C["pattes"], lambda p: {"PatteArriere.G": 1.0})
    foot = E.Ellipsoide((0.064, 0.119, 0.0088), [(1, 0, 0), (0, 1, 0), (0, 0, 1)], (0.0135, 0.038, 0.0088))
    E.boule(part, foot, d["pied"], C["pattes"], {"PatteArriere.G": 1.0})
    maille.ajouter(part)
    maille.ajouter(part, miroir=True)
    for side, sign in (("G", 1.0), ("D", -1.0)):
        marks["avant." + side] = Vector((sign * hand.centre.x, hand.centre.y, hand.centre.z))
        marks["arriere." + side] = Vector((sign * foot.centre.x, foot.centre.y, foot.centre.z))

    # La queue : un long tube fin, du violet du corps au violet rosé du bout.
    place, total = chemin_queue()
    sides, rings = d["queue"]
    spots = [total * (k / (rings - 1)) ** 0.85 for k in range(rings)]
    pts = [place(s) for s in spots]

    def couleur_queue(i, phi, mid):
        t = max(0.0, min(1.0, (spots[max(0, min(len(spots) - 1, i - 1))] / total - 0.15) / 0.85))
        return tuple(a + (b - a) * t for a, b in zip(C["pelage"], C["queue_bout"]))

    def poids_point(p):
        best = min(range(len(pts)), key=lambda k: (pts[k] - p).length)
        return poids_queue(spots[best])

    lisse_chemin(maille, pts, lambda t: rayon_queue(spots[min(len(spots) - 1, int(round(t * (len(spots) - 1))))]), sides,
                 couleur_queue, poids_point)
    marks["bout_queue"] = place(total)
    marks["os_queue"] = [place(s) for s in QUEUE_OS]
    marks["longueur_queue"] = total
    return maille, marks


# --- Les animations ---------------------------------------------------------------------------------------------------
# Sur place, comme l'écureuil et le renard : les pattes posées dans le monde (sol à z = 0), le corps au-dessus.

def yeux(pose, ferme=0.0):
    """Paupières : 0 ouvertes (cachées dans la tête), 1 fermées."""
    pose.local("Paupieres", echelle=max(0.001, ferme))


def patte(pose, nom, repere_nom, cible, part=1.0, par="tete", hauteur=None, tolerance=0.012):
    """Pose une patte (pièce rigide) : tournée vers `cible` (le milieu de la main ou du pied, dans le monde), de `part`
    de l'angle (0 : droite comme au repos, 1 : alignée de l'épaule à la cible). par « tete » : la patte reste attachée
    au corps ; par « bout » : la main va pile sur la cible. hauteur : le bas de la main posé à cette hauteur (s'il n'en
    est pas à plus de `tolerance` au-dessus ; toujours remonté s'il passe sous le sol)."""
    m = pose.m
    parent = pose.monde[m.parent[nom]]
    head = m.tete[nom]
    shoulder = parent @ head
    rest = m.r[repere_nom] - head
    full = rest.rotation_difference(Vector(cible) - shoulder)
    turn = Quaternion().slerp(full, part)
    if par == "tete":
        pose.placer(nom, head, shoulder, turn)
    else:
        pose.placer(nom, m.r[repere_nom], Vector(cible), turn)
    if hauteur is not None:
        low = pose.bas(nom)
        if low < hauteur or low - hauteur < tolerance:
            pose.au_sol(nom, hauteur)


def foulee(v, appui, y_avant, y_arriere, levee):
    """Un pas : de 0 à `appui` la patte est au sol et recule de y_avant à y_arriere ; ensuite elle revient en l'air.
    Rend (y, hauteur au-dessus du sol, au sol ?)."""
    v %= 1.0
    if v < appui:
        return y_avant + (y_arriere - y_avant) * (v / appui), 0.0, True
    k = (v - appui) / (1.0 - appui)
    return y_arriere + (y_avant - y_arriere) * doux(k), levee * math.sin(math.pi * k), False


def lacet_de(matrix):
    back = matrix.to_quaternion() @ Vector((0.0, 1.0, 0.0))
    return math.degrees(math.atan2(back.x, back.y))


def queue(pose, lacets, hauteurs=None, relatif=True):
    """La queue derrière lui : chaque os tourné (dans le monde) de son lacet (degrés, 0 : droit derrière, + : vers sa
    gauche), sa pente choisie pour que le bout de l'os arrive à sa hauteur (par défaut : posé au sol)."""
    m = pose.m
    base = lacet_de(pose.monde["Corps"]) if relatif else 0.0
    names = ["Queue1", "Queue2", "Queue3", "Queue4"]
    joints = m.r["os_queue"] + [m.r["bout_queue"]]
    for index, name in enumerate(names):
        parent = pose.monde[m.parent[name]]
        head = parent @ m.tete[name]
        rest = joints[index + 1] - joints[index]
        length = rest.length
        s_end = QUEUE_OS[index + 1] if index + 1 < len(QUEUE_OS) else 0.48
        wanted = hauteurs[index] if hauteurs else rayon_queue(s_end) + 0.006
        slope = math.asin(max(-0.95, min(0.99, (head.z - wanted) / length)))
        yaw = math.radians(base + lacets[index])
        direction = Vector((math.sin(yaw) * math.cos(slope), math.cos(yaw) * math.cos(slope), -math.sin(slope)))
        pose.tourner(name, rest.normalized().rotation_difference(direction))


def pose_repos(t, m):
    """Debout sur ses quatre pattes : il respire, tourne la tête par petits coups, renifle par bouffées (le museau
    frémit), cligne une fois des yeux ; la queue traîne au sol et balaie doucement."""
    pose = E.Pose(m)
    breath = math.sin(math.tau * t / 2.0)
    pose.local("Corps", rx(0.6 * breath), (0.0, 0.0, 0.0015 * breath))
    pose.local("Poitrine", rx(-0.5 * breath))
    yaw = paliers(t, [(0.0, 0.0), (0.7, 0.0), (0.85, 18.0), (1.7, 18.0), (1.85, -14.0), (2.8, -14.0), (2.95, 0.0)], 4.0)
    pitch = paliers(t, [(0.0, 0.0), (0.7, 0.0), (0.85, -5.0), (1.7, -5.0), (1.85, 4.0), (2.8, 4.0), (2.95, 0.0)], 4.0)
    sniff = doux((t - 0.15) / 0.1) * (1.0 - doux((t - 0.6) / 0.1)) + doux((t - 3.1) / 0.1) * (1.0 - doux((t - 3.8) / 0.1))
    pose.local("Tete", rz(yaw) @ rx(pitch + 1.6 * sniff * math.sin(math.tau * 8.0 * t)))
    pose.local("Machoire")
    blink = 1.0 if 2.3 <= t < 2.4 else 0.0
    yeux(pose, blink)
    for side in ("G", "D"):
        patte(pose, "PatteAvant." + side, "avant." + side, m.r["avant." + side], hauteur=0.0)
        patte(pose, "PatteArriere." + side, "arriere." + side, m.r["arriere." + side], hauteur=0.0)
    a = math.tau * t / 4.0
    queue(pose, [4.0 * math.sin(a), 9.0 * math.sin(a - 0.7), 16.0 * math.sin(a - 1.4), 24.0 * math.sin(a - 2.1)])
    return pose.finir()


def pose_guet(t, m):
    """Dressé sur ses pattes arrière, les mains repliées contre la poitrine : il regarde autour de lui par petits
    mouvements secs, le nez frémit ; la queue reste au sol."""
    pose = E.Pose(m)
    sway = math.sin(math.tau * t / 2.0)
    pose.local("Corps", rx(-46.0 + 0.6 * sway))
    E._corps_au_dessus(pose, 0.004)
    pose.local("Poitrine", rx(-18.0 - 0.6 * sway))
    yaw = paliers(t, [(0.0, 0.0), (0.22, 0.0), (0.3, 22.0), (0.75, 22.0), (0.83, -18.0), (1.3, -18.0), (1.38, 8.0), (1.7, 8.0), (1.78, 0.0)], 2.0)
    pitch = paliers(t, [(0.0, 0.0), (0.22, 0.0), (0.3, -4.0), (0.75, -4.0), (0.83, 2.0), (1.3, 2.0), (1.38, -2.0), (1.7, -2.0), (1.78, 0.0)], 2.0)
    pose.local("Tete", rz(yaw) @ rx(56.0 + pitch + 1.8 * math.sin(math.tau * 9.0 * t)))
    pose.local("Machoire")
    yeux(pose)
    for side, sign in (("G", 1.0), ("D", -1.0)):
        pose.local("PatteAvant." + side, rx(48.0) @ rz(sign * 8.0), (-sign * 0.006, -0.006, 0.0))
        hip = pose.monde["Corps"] @ m.tete["PatteArriere." + side]
        foot = m.r["arriere." + side]
        patte(pose, "PatteArriere." + side, "arriere." + side, Vector((foot.x, hip.y - 0.03, foot.z)), part=0.0, par="bout", hauteur=0.0)
    queue(pose, [6.0, 12.0, 18.0, 26.0])
    return pose.finir()


def _pas(t, m, periode, pas, levee, rebond):
    """La marche : à quatre pattes, une patte avant et la patte arrière de l'autre côté ensemble ; le corps ondule un
    peu de gauche à droite, la tête suit, la queue balaie derrière."""
    pose = E.Pose(m)
    u = (t / periode) % 1.0
    a = math.tau * u
    bob = rebond * (0.5 + 0.5 * math.sin(2.0 * a + 2.0))
    pose.local("Corps", rz(3.0 * math.sin(a)) @ ry(1.5 * math.sin(a + 1.2)) @ rx(1.0 * math.sin(2.0 * a)), (0.0, 0.0, bob))
    pose.local("Poitrine", rz(-4.0 * math.sin(a)))
    pose.local("Tete", rz(2.5 * math.sin(a - 0.6)) @ rx(5.0 + 1.5 * math.sin(2.0 * a + 1.0)))
    pose.local("Machoire")
    yeux(pose)
    for side, sign, phase in (("G", 1.0, 0.0), ("D", -1.0, 0.5)):
        front = m.r["avant." + side]
        y, lift, down = foulee(u + phase, 0.6, front.y - pas * 0.5, front.y + pas * 0.5, levee)
        patte(pose, "PatteAvant." + side, "avant." + side, Vector((front.x, y, front.z + lift)), hauteur=lift)
        back = m.r["arriere." + side]
        y, lift, down = foulee(u + phase + 0.5, 0.6, back.y - pas * 0.5, back.y + pas * 0.5, levee * 0.9)
        patte(pose, "PatteArriere." + side, "arriere." + side, Vector((back.x, y, back.z + lift)), part=0.45, par="bout", hauteur=lift)
    queue(pose, [6.0 * math.sin(a), 11.0 * math.sin(a - 0.9), 16.0 * math.sin(a - 1.8), 22.0 * math.sin(a - 2.7)])
    return pose.finir()


def pose_marche(t, m):
    return _pas(t, m, 0.6, 0.07, 0.026, 0.004)


def pose_course(t, m):
    """Le galop : les pattes arrière poussent ensemble, il s'allonge en l'air, se reçoit sur les mains, puis se
    ramasse (le dos s'arrondit, les pattes arrière reviennent sous lui) ; la queue file derrière, un peu relevée."""
    pose = E.Pose(m)
    u = (t / 0.4) % 1.0
    # 0 à 0,25 : les pattes arrière poussent ; 0,25 à 0,5 : en l'air, allongé ; 0,5 à 0,75 : sur les mains, il se
    # ramasse ; 0,75 à 1 : les pattes arrière se reposent sous lui, devant.
    lift = courbe(u, [(0.0, 0.008), (0.2, 0.03), (0.38, 0.062), (0.58, 0.02), (0.8, 0.002)])
    pitch = courbe(u, [(0.0, 3.0), (0.2, -10.0), (0.4, -4.0), (0.6, 9.0), (0.8, 7.0)])
    pose.local("Corps", rx(pitch), (0.0, 0.0, lift))
    pose.local("Poitrine", rx(courbe(u, [(0.05, 8.0), (0.35, -16.0), (0.6, -3.0), (0.85, 18.0)])))
    pose.local("Tete", rx(courbe(u, [(0.05, 1.0), (0.35, 12.0), (0.6, 1.0), (0.85, -9.0)])))
    pose.local("Machoire")
    yeux(pose)
    for side, sign, lead in (("G", 1.0, 0.0), ("D", -1.0, 0.06)):
        front = m.r["avant." + side]
        y, h, down = foulee(u - 0.5 + lead, 0.3, front.y - 0.11, front.y + 0.06, 0.035)
        patte(pose, "PatteAvant." + side, "avant." + side, Vector((front.x, y, front.z + h)), hauteur=0.0 if down else None)
        if not down:
            pose.au_sol("PatteAvant." + side, 0.0, seulement_dessous=True)
        back = m.r["arriere." + side]
        y, h, down = foulee(u - 0.86 + lead, 0.3, back.y - 0.12, back.y + 0.1, 0.035)
        patte(pose, "PatteArriere." + side, "arriere." + side, Vector((back.x, y, back.z + h)), part=0.85, hauteur=0.0 if down else None)
        if not down:
            pose.au_sol("PatteArriere." + side, 0.0, seulement_dessous=True)
    wave = math.tau * u
    queue(pose, [3.0 * math.sin(wave), 5.0 * math.sin(wave - 1.0), 7.0 * math.sin(wave - 2.0), 9.0 * math.sin(wave - 3.0)],
          [0.05 + lift * 0.6, 0.045 + 0.012 * math.sin(wave - 1.5), 0.04 + 0.016 * math.sin(wave - 2.5), 0.035 + 0.02 * math.sin(wave - 3.5)])
    return pose.finir()


def pose_mange(t, m):
    """Le museau au sol : il grignote par petits coups (la mâchoire et la tête), un peu penché en avant, les mains
    écartées devant lui ; la queue balaie lentement."""
    pose = E.Pose(m)
    pose.local("Corps", rx(5.0 + 0.4 * math.sin(math.tau * t / 2.0)))
    pose.local("Poitrine", rx(10.0))
    yaw = paliers(t, [(0.0, -5.0), (0.9, -5.0), (1.05, 6.0), (1.9, 6.0)], 2.0)
    nibble = doux((t - 0.08) / 0.08) * (1.0 - doux((t - 0.8) / 0.08)) + doux((t - 1.1) / 0.08) * (1.0 - doux((t - 1.85) / 0.08))
    bite = 0.5 + 0.5 * math.sin(math.tau * 6.0 * t)
    # La tête penchée juste assez pour que le bas du museau (et de la mâchoire) frôle le sol.
    low, high = -10.0, 80.0
    for _ in range(28):
        mid = (low + high) * 0.5
        pose.local("Tete", rz(yaw) @ rx(mid))
        pose.local("Machoire")
        if min(pose.bas("Tete"), pose.bas("Machoire")) > 0.006:
            low = mid
        else:
            high = mid
    pose.local("Tete", rz(yaw) @ rx(low - 2.5 * nibble * bite))
    pose.local("Machoire", rx(10.0 * nibble * bite))
    pose.au_sol("Machoire", 0.002, seulement_dessous=True)
    yeux(pose)
    for side, sign in (("G", 1.0), ("D", -1.0)):
        front = m.r["avant." + side]
        patte(pose, "PatteAvant." + side, "avant." + side, Vector((front.x + sign * 0.01, front.y - 0.03, front.z)), hauteur=0.0)
        back = m.r["arriere." + side]
        patte(pose, "PatteArriere." + side, "arriere." + side, back, part=0.3, par="bout", hauteur=0.0)
    a = math.tau * t / 2.0
    queue(pose, [5.0 * math.sin(a), 10.0 * math.sin(a - 0.8), 15.0 * math.sin(a - 1.6), 20.0 * math.sin(a - 2.4)])
    return pose.finir()


# Le rat qui dort : Poitrine et Tete tournées vers sa gauche (lacets), la tête penchée sur le côté et un peu baissée ;
# puis les lacets des quatre os de la queue (par rapport à l'arrière-train), enroulée jusque devant le nez.
CURL = [55.0, 85.0, -20.0, 20.0, 95.0, 150.0, 200.0, 235.0]


def pose_dort(t, m):
    """Roulé en boule, couché : le dos rond, la tête rentrée vers le ventre et tournée sur le côté, posée au sol, les
    yeux fermés, la queue enroulée autour de lui jusque devant son nez ; il respire lentement."""
    pose = E.Pose(m)
    breath = 0.5 + 0.5 * math.sin(math.tau * t / 4.0 - math.pi * 0.5)
    pose.local("Corps", rz(-28.0) @ ry(6.0) @ rx(-4.0 - 1.2 * breath))
    E._corps_au_dessus(pose, -0.014 + 0.002 * breath)
    pose.local("Poitrine", rz(CURL[0]) @ rx(12.0 + 1.0 * breath))
    pose.local("Tete", rz(CURL[1]) @ ry(CURL[2]) @ rx(CURL[3]))
    pose.au_sol("Tete", 0.003, seulement_dessous=True)
    pose.local("Machoire")
    pose.au_sol("Machoire", 0.002, seulement_dessous=True)
    yeux(pose, 1.0)
    for side, sign in (("G", 1.0), ("D", -1.0)):
        pose.local("PatteAvant." + side, rx(-35.0))
        pose.local("PatteArriere." + side, rx(-12.0))
        pose.au_sol("PatteAvant." + side, 0.0, seulement_dessous=True)
        pose.au_sol("PatteArriere." + side, 0.0, seulement_dessous=True)
    queue(pose, [CURL[4], CURL[5], CURL[6], CURL[7] + 2.0 * breath])
    return pose.finir()


def pose_mord(t, m):
    """Il mord : il se ramasse, détend l'avant du corps et la tête d'un petit bond en avant, la gueule s'ouvre et se
    referme d'un coup sec, puis il revient."""
    pose = E.Pose(m)
    u = (t / 0.5) % 1.0
    crouch = doux(u / 0.2) * (1.0 - doux((u - 0.25) / 0.1))
    lunge = doux((u - 0.22) / 0.16) * (1.0 - doux((u - 0.55) / 0.35))
    pose.local("Corps", rx(3.0 * crouch - 4.0 * lunge), (0.0, 0.0, -0.006 * crouch + 0.012 * lunge))
    pose.local("Poitrine", rx(8.0 * crouch - 10.0 * lunge), (0.0, -0.03 * lunge, 0.0))
    open_ = math.sin(math.pi * max(0.0, min(1.0, (u - 0.26) / 0.18)))
    pose.local("Tete", rx(6.0 * crouch - 6.0 * lunge + 6.0 * open_), (0.0, -0.022 * lunge, 0.0))
    pose.local("Machoire", rx(34.0 * open_))
    yeux(pose)
    hop = math.sin(math.pi * max(0.0, min(1.0, (u - 0.24) / 0.22)))
    for side, sign in (("G", 1.0), ("D", -1.0)):
        front = m.r["avant." + side]
        forward = 0.035 * doux((u - 0.24) / 0.22) * (1.0 - doux((u - 0.6) / 0.35))
        patte(pose, "PatteAvant." + side, "avant." + side, Vector((front.x, front.y - forward, front.z + 0.022 * hop)), hauteur=0.022 * hop)
        back = m.r["arriere." + side]
        patte(pose, "PatteArriere." + side, "arriere." + side, back, part=0.4, par="bout", hauteur=0.0)
    queue(pose, [4.0 * math.sin(math.tau * u), 8.0 * math.sin(math.tau * u - 0.8), 14.0 * math.sin(math.tau * u - 1.6), 20.0 * math.sin(math.tau * u - 2.4)])
    return pose.finir()


ANIMATIONS = [("repos", 4.0, pose_repos), ("guet", 2.0, pose_guet), ("marche", 0.6, pose_marche), ("course", 0.4, pose_course),
              ("mange", 2.0, pose_mange), ("dort", 4.0, pose_dort), ("mord", 0.5, pose_mord)]
E.ANIMATIONS = ANIMATIONS
E.INSTANTS = {"repos": (0.0, 0.2, 0.4, 0.58, 0.7, 0.9), "guet": (0.0, 0.25, 0.5, 0.75), "marche": tuple(i / 6.0 for i in range(6)),
              "course": tuple(i / 6.0 for i in range(6)), "mange": (0.0, 0.2, 0.4, 0.6), "dort": (0.0, 0.5),
              "mord": (0.0, 0.2, 0.35, 0.5, 0.7, 0.9)}
E.GROS_PLANS = {}


def mesurer(m, animations):
    for name, _, _ in ANIMATIONS:
        lows, highs = [], []
        for pose in animations[name][:-1]:
            points, _ = m.deformer(pose.monde)
            lows.append(points[:, 2].min())
            highs.append(points[:, 2].max())
        print("MESURE %-7s : point le plus bas %.4f à %.4f, le plus haut %.3f" % (name, min(lows), max(lows), max(highs)))


# --- Tout faire ------------------------------------------------------------------------------------------------------

def creer_squelette(collection, tetes, offset):
    data = bpy.data.armatures.new("RatDemon_os")
    rig = bpy.data.objects.new("RatDemon_squelette", data)
    collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    made = {}
    for name in ORDRE:
        bone = data.edit_bones.new(name)
        bone.head = tetes[name] + offset
        bone.tail = tetes[name] + offset + Vector(SENS[name])
        bone.roll = 0.0
        if PARENTS[name]:
            bone.parent = made[PARENTS[name]]
            bone.use_connect = False
        made[name] = bone
    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in rig.pose.bones:
        pb.rotation_mode = "QUATERNION"
    return rig


def preparer():
    if not bpy.app.background:
        raise SystemExit("rat_demon.py : à lancer sans fenêtre (blender --background --factory-startup --python …).")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.name = "RatDemon"
    scene.render.fps = E.FPS
    scene.frame_start = 0
    scene.frame_end = 120
    maille, marks = construire("proche")
    offset = Vector((0.0, 0.0, -min(p.z for p in maille.points)))
    tetes = dict(TETES)
    for index, s in enumerate(QUEUE_OS):
        tetes["Queue%d" % (index + 1)] = marks["os_queue"][index]
    for index in range(4):
        end = marks["os_queue"][index + 1] if index < 3 else marks["bout_queue"]
        SENS["Queue%d" % (index + 1)] = tuple((end - marks["os_queue"][index]) * 0.9)
    collection = bpy.data.collections.new("RatDemon")
    scene.collection.children.link(collection)
    rig = creer_squelette(collection, tetes, offset)
    squelette = E.lire_squelette(rig)
    squelette["tete"] = {name: head - offset for name, head in squelette["tete"].items()}
    squelette["repos"] = {name: T(-offset) @ rest for name, rest in squelette["repos"].items()}
    m = E.Modele(maille, marks, squelette, offset)
    print("MODELE : %d triangles, %d sommets, %d os ; décalage : %s" % (len(m.faces), len(m.points), len(ORDRE), tuple(round(v, 4) for v in offset)))
    print("MESURE repos : hauteur %.3f ; longueur sans la queue %.3f (du nez %.3f à l'arrière-train %.3f) ; queue %.3f ; longueur totale %.3f"
          % (m.points[:, 2].max(), CORPS_Y[0] - m.points[:, 1].min(), m.points[:, 1].min(), CORPS_Y[0], marks["longueur_queue"],
             m.points[:, 1].max() - m.points[:, 1].min()))
    animations = E.calculer_animations(m)
    mesurer(m, animations)
    look = E.matiere()
    piece = E.objet("RatDemon", m.points, m.normales, m.faces, m.couleurs, look, collection)
    for name in ORDRE:
        piece.vertex_groups.new(name=name)
    for index in range(len(m.points)):
        for slot in range(4):
            if m.os_poids[index, slot] > 0.0:
                piece.vertex_groups[int(m.os_index[index, slot])].add([index], float(m.os_poids[index, slot]), "REPLACE")
    piece.parent = rig
    piece.modifiers.new("Squelette", "ARMATURE").object = rig
    actions = E.creer_actions(rig, animations)
    E.verifier_poses(rig, piece, m, animations, actions)
    far_maille, far_marks = construire("loin")
    far = E.Modele(far_maille, far_marks, squelette, offset)
    run = animations["course"]
    top = max(range(len(run) - 1), key=lambda i: (run[i].monde["Corps"] @ m.tete["Corps"]).z)
    far_collection = bpy.data.collections.new("RatDemon_loin")
    scene.collection.children.link(far_collection)
    loin = {}
    for name, pose in (("Assis", animations["repos"][0]), ("Court", run[top])):
        points, normals = far.deformer(pose.monde)
        points[:, 2] -= points[:, 2].min()
        loin[name] = E.objet(name, points, normals, far.faces, far.couleurs, look, far_collection)
    print("LOIN : %d triangles par pièce ; « Court » : image %d de la course" % (len(far.faces), top))
    infos = {"triangles_origine": 0, "decalage": offset.copy()}
    bpy.data.orphans_purge(do_local_ids=True, do_linked_ids=True, do_recursive=True)
    return scene, rig, piece, m, animations, actions, loin, infos


def executer():
    scene, rig, piece, m, animations, actions, loin, infos = preparer()
    if E.EXPORTER:
        os.makedirs(E.OUT, exist_ok=True)
        E.exporter(os.path.join(E.OUT, "rat_demon.glb"), [piece, rig], True)
        E.exporter(os.path.join(E.OUT, "rat_demon_loin.glb"), list(loin.values()), False)
        E.relire(os.path.join(E.OUT, "rat_demon.glb"))
        E.relire(os.path.join(E.OUT, "rat_demon_loin.glb"))
        if BLEND:
            solo = rig.animation_data.nla_tracks["repos"]
            for index, obj in enumerate(loin.values()):
                obj.location.x = 0.6 * (index + 1)
            solo.is_solo = True
            scene.frame_set(0)
            bpy.context.preferences.filepaths.save_version = 0
            os.makedirs(os.path.dirname(BLEND), exist_ok=True)
            bpy.ops.wm.save_as_mainfile(filepath=BLEND, check_existing=False, compress=True)
            print("BLEND", BLEND, os.path.getsize(BLEND), "octets")
            solo.is_solo = False
            for obj in loin.values():
                obj.location.x = 0.0
    if E.APERCUS:
        # Pas de planche « comparaison » (pas de personnage source) ni « ensemble » (faite pour l'écureuil).
        E.PLANCHES = [n for n in (E.PLANCHES or [name for name, _, _ in ANIMATIONS] + ["loin"]) if n not in ("comparaison", "ensemble")]
        E.faire_apercus(scene, rig, piece, m, animations, actions, loin, infos)


if __name__ == "__main__":
    executer()
