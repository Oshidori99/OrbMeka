# Le corps de Nekoshi (0.0.9.35, #388) : ses os, ses formes, ses couleurs, les pièces du visage. Style « blanc » : la piste 1
# choisie par l'utilisateur (docs/idees/animaux/nekoshi-3-pistes.png ; « creme » et « rond » : les deux autres).
import math
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from formes import ell, cone, Peau, Maille

OS = [
    ("Racine", (0.0, 0.0, 0.0), None),
    ("Corps", (0.0, 0.10, 0.175), "Racine"),
    ("Ventre", (0.0, 0.05, 0.175), "Corps"),
    ("Poitrine", (0.0, -0.02, 0.188), "Corps"),
    ("Tete", (0.0, -0.085, 0.262), "Poitrine"),
    ("Bouche", (0.0, -0.33, 0.300), "Tete"),
    ("Gueule", (0.0, -0.325, 0.290), "Tete"),
    ("Crocs", (0.0, -0.325, 0.298), "Tete"),
]
YEUX_X, YEUX_Z = 0.088, 0.340
for _s, _x in (("G", 1.0), ("D", -1.0)):
    OS += [("Oreille." + _s, (0.098 * _x, -0.145, 0.482), "Tete"),
           ("Oeil." + _s, (YEUX_X * _x, -0.29, YEUX_Z), "Tete"),
           ("Reflets." + _s, (YEUX_X * _x, -0.29, YEUX_Z), "Oeil." + _s),
           ("Dort." + _s, (YEUX_X * _x, -0.29, YEUX_Z), "Tete"),
           ("Rire." + _s, (YEUX_X * _x, -0.29, YEUX_Z), "Tete"),
           ("AvHaut." + _s, (0.064 * _x, -0.050, 0.165), "Poitrine"),
           ("AvBas." + _s, (0.066 * _x, -0.040, 0.098), "AvHaut." + _s),
           ("AvPatte." + _s, (0.068 * _x, -0.066, 0.038), "AvBas." + _s),
           ("ArHaut." + _s, (0.086 * _x, 0.105, 0.155), "Corps"),
           ("ArBas." + _s, (0.096 * _x, 0.150, 0.088), "ArHaut." + _s),
           ("ArPatte." + _s, (0.098 * _x, 0.136, 0.036), "ArBas." + _s)]
QUEUE_N = 7
QUEUE_OS = ["Queue%d" % (i + 1) for i in range(QUEUE_N)]
QUEUE_BASE = Vector((0.0, 0.192, 0.212))
QUEUE_REPOS = 25.0
QUEUE_PAS = 0.046
QUEUE_DIR = Vector((0.0, math.cos(math.radians(QUEUE_REPOS)), math.sin(math.radians(QUEUE_REPOS))))
QUEUE_POINTS = [QUEUE_BASE + QUEUE_DIR * (QUEUE_PAS * i) for i in range(QUEUE_N + 1)]
QUEUE_RAYONS = [0.030, 0.036, 0.044, 0.051, 0.055, 0.053, 0.044, 0.016]
for _i, _n in enumerate(QUEUE_OS):
    OS.append((_n, tuple(QUEUE_POINTS[_i]), QUEUE_OS[_i - 1] if _i else "Corps"))
NOMS = [n for n, _, _ in OS]
TETES = {n: Vector(h) for n, h, _ in OS}
PARENTS = {n: p for n, _, p in OS}

STYLES = {
    # blanc : pelage ; ombre : dessous ; joues : volume des joues ; touffes : longueur des touffes.
    "blanc": {"poil": (0.985, 0.975, 0.965), "ombre": (0.90, 0.88, 0.93), "touffes": 1.0},
    "creme": {"poil": (0.995, 0.945, 0.865), "ombre": (0.93, 0.85, 0.79), "touffes": 1.35},
    "rond": {"poil": (0.988, 0.965, 0.930), "ombre": (0.91, 0.86, 0.86), "touffes": 0.35, "joues": 1.04, "yeux": 1.13},
}
BRUN = (0.70, 0.47, 0.30)
BRUN_F = (0.60, 0.38, 0.23)
GRIS = (0.62, 0.62, 0.68)
GRIS_F = (0.52, 0.52, 0.59)
ROSE = (0.98, 0.66, 0.68)
ROSE_F = (0.93, 0.52, 0.56)
TRAIT = (0.30, 0.19, 0.17)


def formes(style):
    f = []
    k = 0.014
    g = STYLES[style].get("joues", 1.0)
    # Tête : grosse, ronde, joues pleines, petit museau court.
    f += [(ell((0, -0.160, 0.376), (0.184, 0.162, 0.158)), "Tete", k),
          (ell((0, -0.205, 0.330), (0.152 * g, 0.108, 0.084)), "Tete", k)]
    for x in (1, -1):
        o = "Oreille." + ("G" if x > 0 else "D")
        f += [(ell((0.098 * x * g, -0.200, 0.318), (0.088 * g, 0.092, 0.071 * g)), "Tete", k),
              (ell((0.018 * x, -0.303, 0.302), (0.027, 0.022, 0.019)), "Tete", 0.008),
              # Une touffe douce au bas de chaque joue.
              (cone((0.140 * x * g, -0.178, 0.322), ((0.140 + 0.052 * STYLES[style]["touffes"]) * x * g, -0.160, 0.306), 0.048, 0.011, 0.75), "Tete", 0.016),
              # Oreilles : petites, larges, bout rond ; une fine touffe au bout.
              (cone((0.096 * x, -0.142, 0.492), (0.127 * x, -0.150, 0.574), 0.062, 0.017, 0.55), o, 0.011),
              (cone((0.127 * x, -0.150, 0.576), (0.135 * x, -0.149, 0.604), 0.014, 0.006, 0.8), o, 0.010)]
    f += [(ell((0, -0.288, 0.287), (0.028, 0.024, 0.018)), "Tete", 0.010)]
    # Corps : petit et rond.
    f += [(ell((0, -0.032, 0.186), (0.100, 0.098, 0.100)), "Poitrine", k),
          (ell((0, 0.045, 0.174), (0.113, 0.106, 0.101)), "Ventre", k),
          (ell((0, 0.110, 0.180), (0.112, 0.100, 0.102)), "Corps", k)]
    for s, x in (("G", 1), ("D", -1)):
        h, c, p = (np.array(TETES["%s.%s" % (n, s)]) for n in ("AvHaut", "AvBas", "AvPatte"))
        f += [(cone(h, c, 0.044, 0.039), "AvHaut." + s, k),
              (cone(c, p, 0.038, 0.036), "AvBas." + s, k),
              (ell((p[0], p[1] - 0.010, 0.032), (0.046, 0.048, 0.031)), "AvPatte." + s, 0.010)]
        for dx, dy, r in ((-0.0275, -0.047, 0.0180), (0.0, -0.057, 0.0200), (0.0275, -0.047, 0.0180)):
            f.append((ell((p[0] + dx, p[1] + dy, 0.0245), (r * 0.92, r * 1.05, r * 1.15)), "AvPatte." + s, 0.0022))
        h, c, p = (np.array(TETES["%s.%s" % (n, s)]) for n in ("ArHaut", "ArBas", "ArPatte"))
        f += [(ell((0.082 * x, 0.112, 0.138), (0.058, 0.080, 0.078)), "ArHaut." + s, k),
              (cone(c, p, 0.037, 0.035), "ArBas." + s, k),
              (ell((p[0], p[1] - 0.026, 0.031), (0.045, 0.060, 0.030)), "ArPatte." + s, 0.010)]
        for dx, dy, r in ((-0.0265, -0.073, 0.0175), (0.0, -0.083, 0.0195), (0.0265, -0.073, 0.0175)):
            f.append((ell((p[0] + dx, p[1] + dy, 0.0240), (r * 0.92, r * 1.05, r * 1.15)), "ArPatte." + s, 0.0022))
    for i, name in enumerate(QUEUE_OS):
        f.append((cone(QUEUE_POINTS[i], QUEUE_POINTS[i + 1], QUEUE_RAYONS[i], QUEUE_RAYONS[i + 1]), name, 0.010))
    return f


def melange(a, b, t):
    return np.asarray(a) * (1.0 - t)[:, None] + np.asarray(b) * t[:, None]


def rampe(x, a, b):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def teintes(p, n, style):
    """Couleur (d'écran) de chaque point de la peau : blanc, dessous un peu plus sombre, une tache brune et une grise sur
    le dos, bout de la queue et bout des oreilles gris."""
    s = STYLES[style]
    c = np.tile(np.array(s["poil"]), (len(p), 1))
    dessous = rampe(-n[:, 2], 0.15, 0.95) * rampe(0.34 - p[:, 2], 0.0, 0.10) * 0.75
    c = melange(c, s["ombre"], dessous)
    flou = 0.006 * np.sin(p[:, 0] * 97 + p[:, 1] * 53) + 0.005 * np.sin(p[:, 1] * 121 - p[:, 0] * 61 + p[:, 2] * 40)
    dos = rampe(p[:, 1], -0.09, -0.05)
    for centre, rayons, clair, fonce in (((0.064, 0.012, 0.250), (0.070, 0.066, 0.070), BRUN, BRUN_F),
                                         ((-0.055, 0.128, 0.255), (0.076, 0.070, 0.075), GRIS, GRIS_F)):
        q = (p - np.array(centre)) / np.array(rayons)
        r = np.linalg.norm(q, axis=1) + flou / 0.07
        t = 1.0 - rampe(r, 0.90, 1.08)
        teinte = melange(np.tile(np.array(fonce), (len(p), 1)), clair, rampe(r, 0.0, 0.8))
        c = melange(c, teinte, t * dos)
    u = (p - np.array(QUEUE_BASE)) @ np.array(QUEUE_DIR) / (QUEUE_PAS * QUEUE_N)
    loin = np.linalg.norm(p - np.array(QUEUE_BASE) - np.outer(u * QUEUE_PAS * QUEUE_N, np.array(QUEUE_DIR)), axis=1)
    sur_queue = (loin < 0.075) & (p[:, 1] > 0.20)
    c = melange(c, GRIS, rampe(u + flou * 3.0, 0.60, 0.68) * sur_queue)
    c = melange(c, GRIS, rampe(p[:, 2], 0.566, 0.586))
    # Joues roses : aussi dans le pelage (la fourrure cache la pastille).
    q = np.stack([np.abs(p[:, 0]) - 0.134, p[:, 1] + 0.265, p[:, 2] - 0.284], 1) / np.array((0.027, 0.05, 0.0165))
    c = melange(c, (1.0, 0.70, 0.68), (1.0 - rampe(np.linalg.norm(q, axis=1), 0.45, 1.05)) * 0.85)
    return c


def etoile(a, r0=0.017, r1=0.0078):
    k = (a / math.tau * 5.0 - 1.25) % 1.0
    t = abs(k * 2.0 - 1.0)
    # Bords droits entre une pointe et un creux.
    p0, p1 = r0, r1
    th = math.pi / 5.0
    ang = (1.0 - t) * th
    r = p0 * p1 * math.sin(th) / (p0 * math.sin(ang) + p1 * math.sin(th - ang)) if True else 0
    return r * math.cos(a), r * math.sin(a)


def construire(style="blanc", pas=0.0095):
    peau = Peau(formes(style))
    points, faces = peau.mailler((-0.235, -0.36, -0.012), (0.235, 0.62, 0.66), pas)
    n = peau.normale(points)
    m = Maille(NOMS)
    m.ajouter(points, n, teintes(points, n, style), peau.poids(points, NOMS, 0.016), faces)
    corps = len(points)
    poil = np.array(STYLES[style]["poil"])
    gy = STYLES[style].get("yeux", 1.0)
    fin = [0.0, 0.25, 0.5, 0.60, 0.66, 0.84, 0.93, 1.0]
    for s, x in (("G", 1), ("D", -1)):
        # L'œil : grand, ambre, presque rond, un peu tourné vers le côté.
        centre = (YEUX_X * x, -0.30, YEUX_Z)
        sens = (-0.34 * x, 1.0, -0.02)
        haut = (0.06 * x, 0.0, 1.0)

        def contour(a):
            return 0.0400 * gy * math.cos(a), 0.0480 * gy * math.sin(a) * (1.0 if math.sin(a) > 0 else 0.94)

        def iris(u, v, r):
            if r > 0.90:
                return np.array((0.16, 0.085, 0.07))
            if (u / 0.74) ** 2 + ((v - 0.10) / 0.76) ** 2 < 1.0:
                return np.array((0.055, 0.035, 0.045))
            t = min(max((0.75 - v) / 1.5, 0.0), 1.0)
            return np.array((0.72, 0.36, 0.06)) * (1 - t) + np.array((1.0, 0.76, 0.26)) * t

        m.pastille(peau, centre, sens, haut, contour, [0, .3, .6, .72, .76, .80, .84, .915, .925, 1.0], 36, iris, "Oeil." + s, 0.0012, 0.0070)
        for dx, dy, r, k in ((-0.0115 * 1.0, 0.0195, 0.0142, 16), (0.0130, -0.0150, 0.0078, 12), (0.0165, 0.0080, 0.0038, 8)):
            c2 = Vector(centre) + Vector(sens).normalized().cross(Vector(haut)).normalized() * dx + Vector((0, 0, dy))
            m.pastille(peau, tuple(c2), sens, haut, lambda a, r=r: (r * math.cos(a), r * 1.1 * math.sin(a)), [0, .6, 1.0], k,
                       (1.0, 1.0, 1.0), "Reflets." + s, 0.0088, 0.0012)
        arc = [(0.034 * math.cos(math.pi * (1.0 + i / 12.0)), 0.019 * math.sin(math.pi * (1.0 + i / 12.0)) - 0.004) for i in range(13)]
        m.trait(peau, centre, sens, haut, arc, 0.0034, TRAIT, "Dort." + s, 0.0012)
        m.trait(peau, centre, sens, haut, [(px, -py - 0.010) for px, py in arc], 0.0036, TRAIT, "Rire." + s, 0.0012)
        # Joues roses, sous les yeux.
        m.pastille(peau, (0.128 * x, -0.27, 0.284), (-0.62 * x, 1.0, 0.05), (0, 0, 1), lambda a: (0.025 * math.cos(a), 0.0145 * math.sin(a)),
                   [0, .5, .8, 1.0], 18, lambda u, v, r: np.array((1.0, 0.70, 0.68)) * (1 - r ** 3 * 0.75) + poil * r ** 3 * 0.75, "Tete", 0.0009)
        # Dedans des oreilles.
        def feuille(a):
            r = 1.0
            return 0.030 * math.cos(a) * r * (1.0 - 0.38 * max(math.sin(a), 0.0)), 0.036 * math.sin(a) * (1.0 if math.sin(a) > 0 else 0.45)
        m.pastille(peau, (0.1150 * x, -0.17, 0.537), (0.0, 1.0, 0.0), (0.30 * x, 0.0, 1.0), feuille, [0, .5, .85, 1.0], 20,
                   lambda u, v, r: np.array((0.985, 0.76, 0.76)) * (1 - r * 0.25) + np.array((0.95, 0.62, 0.66)) * r * 0.25, "Oreille." + s, 0.0012)
        # Moustaches.
        for dz, ouvre in ((0.006, 0.16), (-0.006, -0.10)):
            a = np.array((0.047 * x, -0.312, 0.300 + dz))
            pts = [a + np.array((x * 0.085 * t, 0.045 * t * t + 0.012 * t, ouvre * 0.085 * t - 0.010 * t * t)) for t in np.linspace(0.0, 1.0, 6)]
            m.tube(pts, 0.0011, (0.80, 0.78, 0.80), "Tete", 3, "fin")
        # Coussinets, dessous : un grand et trois petits (jamais visibles du dessus).
        for os_, dy0 in (("AvPatte." + s, -0.012), ("ArPatte." + s, -0.030)):
            pos = TETES[os_]
            m.pastille(peau, (pos.x, pos.y + dy0 + 0.004, -0.01), (0, 0, 1), (0, -1, 0),
                       lambda a: (0.0200 * math.cos(a) * (1.0 + 0.10 * math.cos(2 * a)), 0.0165 * math.sin(a) + 0.003 * math.cos(3 * a + math.pi / 2)),
                       [0, .6, 1.0], 16, ROSE, os_, 0.0010, 0.0016, recul=0.03)
            for dx, dy in ((-0.024, -0.036), (0.0, -0.043), (0.024, -0.036)):
                m.pastille(peau, (pos.x + dx, pos.y + dy0 + dy, -0.01), (0, 0, 1), (0, -1, 0), lambda a: (0.0078 * math.cos(a), 0.0092 * math.sin(a)),
                           [0, 1.0], 9, ROSE, os_, 0.0010, 0.0012, recul=0.03)
    # Nez : petit triangle arrondi ; bouche en « ω ».
    def nez(a):
        r = 0.0098 / max(math.cos(((a + math.pi / 2) % (math.tau / 3)) - math.pi / 3), 0.62)
        return r * 0.95 * math.cos(a), -r * 0.62 * math.sin(a + math.pi)
    m.pastille(peau, (0, -0.33, 0.3165), (0, 1, 0), (0, 0, 1), nez, [0, .6, 1.0], 18, lambda u, v, r: np.array((0.96, 0.55, 0.58)), "Tete", 0.0008, 0.0045)
    for x in (1, -1):
        arc = [(x * (0.0125 - 0.0125 * math.cos(math.pi * i / 9.0)), -0.0098 * math.sin(math.pi * i / 9.0)) for i in range(10)]
        m.trait(peau, (0, -0.33, 0.2985), (0, 1, 0), (0, 0, 1), arc, 0.0022, TRAIT, "Bouche", 0.0006)
    m.trait(peau, (0, -0.33, 0.2985), (0, 1, 0), (0, 0, 1), [(0, 0.011), (0, 0.006), (0, 0.0)], 0.0018, TRAIT, "Bouche", 0.0006, pointu=False)
    # Bouche ouverte (jouer, bâiller) : ronde, langue rose ; crocs (feuler). Cachées d'habitude (os réduits).
    def ouverte(a):
        return 0.0165 * math.cos(a), 0.0175 * math.sin(a) * (1.0 if math.sin(a) < 0 else 0.45)
    m.pastille(peau, (0, -0.33, 0.2965), (0, 1, 0.1), (0, 0, 1), ouverte, [0, .4, .7, 1.0], 20,
               lambda u, v, r: np.array((0.95, 0.50, 0.54)) if v < -0.25 and r < 0.9 else np.array((0.42, 0.13, 0.15)), "Gueule", 0.0016, 0.0005)
    for x in (1, -1):
        m.tube([np.array((0.0095 * x, -0.3275, 0.2985)), np.array((0.0095 * x, -0.3305, 0.291)), np.array((0.009 * x, -0.329, 0.283))], 0.0030,
               (0.99, 0.98, 0.95), "Crocs", 6, "fin")
    # Petite étoile d'or au front.
    m.pastille(peau, (0, -0.30, 0.432), (0, 1.0, -0.55), (0, 0, 1), etoile, [0, .5, .84, 1.0], 40,
               lambda u, v, r: np.array((1.0, 0.86, 0.42)) * (1 - 0.0) if r < 0.9 else np.array((0.93, 0.66, 0.20)), "Tete", 0.0045, 0.0035)
    return m, corps
