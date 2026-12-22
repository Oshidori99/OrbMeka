# Formes de Nekoshi : une seule peau continue (corps, tête, pattes, queue), faite d'une surface calculée (union douce de
# boules et de cônes ronds) ; chaque sommet connaît les formes qui le portent, donc ses os et leurs poids. Les yeux, le
# nez, les coussinets… sont des pastilles posées sur cette surface.
import math
import numpy as np
from mathutils import Matrix, Vector


def ell(centre, rayons, rot=None):
    return ("ell", np.array(centre, float), np.array(rayons, float), None if rot is None else np.array(rot.to_matrix(), float))


def cone(a, b, ra, rb, plat=1.0):
    """Cône rond de a (rayon ra) à b (rayon rb) ; plat < 1 : aplati d'avant en arrière (les oreilles)."""
    return ("cone", np.array(a, float), np.array(b, float), float(ra), float(rb), float(plat))


def distance(forme, p):
    if forme[0] == "ell":
        _, c, r, rot = forme
        q = p - c
        if rot is not None:
            q = q @ rot
        k0 = np.linalg.norm(q / r, axis=1)
        k1 = np.linalg.norm(q / (r * r), axis=1)
        return np.where(k0 < 1e-6, -r.min(), k0 * (k0 - 1.0) / np.maximum(k1, 1e-9))
    _, a, b, ra, rb, plat = forme
    q = p.copy()
    ba = b - a
    if plat != 1.0:
        s = np.array([1.0, 1.0 / plat, 1.0])
        q = a + (q - a) * s
    t = np.clip(((q - a) @ ba) / (ba @ ba), 0.0, 1.0)
    d = np.linalg.norm(q - a - t[:, None] * ba, axis=1) - (ra + (rb - ra) * t)
    return d * (plat if plat < 1.0 else 1.0)


class Peau:
    """formes : [(forme, os, douceur)] ; douceur : largeur du raccord avec les autres (m)."""

    def __init__(self, formes):
        self.formes = formes

    def toutes(self, p):
        return np.stack([distance(f, p) for f, _, _ in self.formes], axis=1)

    def valeur(self, p):
        d = self.toutes(p)
        k = np.array([s for _, _, s in self.formes])
        low = d.min(axis=1, keepdims=True)
        # Union douce : chaque forme avec sa douceur, comptée depuis la plus proche.
        proche = np.exp(-(d - low) / 0.006)
        k = (proche * k).sum(axis=1) / proche.sum(axis=1)
        return low[:, 0] - k * np.log(np.exp(-(d - low) / k[:, None]).sum(axis=1))

    def normale(self, p, h=1e-4):
        g = np.stack([self.valeur(p + e) - self.valeur(p - e) for e in np.eye(3) * h], axis=1)
        return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)

    def poser(self, p, tours=6):
        """Ramène des points proches exactement sur la surface."""
        p = p.copy()
        for _ in range(tours):
            p -= self.normale(p) * self.valeur(p)[:, None]
        return p

    def lancer(self, depart, sens, loin=0.6):
        """Le long de « sens », le premier point de la surface depuis « depart » (dehors)."""
        p = np.array(depart, float).reshape(-1, 3).copy()
        s = np.array(sens, float) / np.linalg.norm(sens)
        fait = np.zeros(len(p))
        for _ in range(120):
            d = self.valeur(p)
            pas = np.clip(d * 0.8, -0.02, 0.03)
            pas = np.where(fait < loin, pas, 0.0)
            p += s * pas[:, None]
            fait += pas
        return p

    def poids(self, p, noms, largeur):
        d = self.toutes(p)
        w = np.zeros((len(p), len(noms)))
        low = d.min(axis=1, keepdims=True)
        e = np.exp(-(d - low) / largeur)
        for i, (_, os_, _) in enumerate(self.formes):
            w[:, noms.index(os_)] = np.maximum(w[:, noms.index(os_)], e[:, i])
        # Quatre os au plus par sommet ; la coupe est retranchée (pas de saut d'un sommet au suivant : pas de grains).
        order = np.sort(w, axis=1)[:, ::-1]
        w = np.maximum(w - np.maximum(order[:, 4:5], 0.02), 0.0)
        return w / w.sum(axis=1, keepdims=True)

    def mailler(self, low, high, pas):
        """Surface en carrés réguliers (un sommet par case traversée), sommets ramenés sur la surface."""
        low, high = np.array(low, float), np.array(high, float)
        n = np.ceil((high - low) / pas).astype(int) + 1
        axes = [low[i] + pas * np.arange(n[i]) for i in range(3)]
        # D'abord une grille 4 fois plus large ; la fine seulement près de la surface (bien plus rapide).
        gros = [np.arange(0, n[i] + 4, 4) for i in range(3)]
        large = np.stack(np.meshgrid(*[low[i] + pas * gros[i] for i in range(3)], indexing="ij"), axis=-1).reshape(-1, 3)
        loin = np.concatenate([self.valeur(part) for part in np.array_split(large, max(len(large) // 20000, 1))]).reshape([len(g) for g in gros])
        values = np.repeat(np.repeat(np.repeat(loin, 4, 0), 4, 1), 4, 2)[2:, 2:, 2:][:n[0], :n[1], :n[2]].copy()
        near = np.argwhere(np.abs(values) < pas * 6.0)
        values[tuple(near.T)] = np.concatenate([self.valeur(part) for part in np.array_split(low + near * pas, max(len(near) // 20000, 1))])
        inside = values < 0.0
        corner = [inside[dx:n[0] - 1 + dx, dy:n[1] - 1 + dy, dz:n[2] - 1 + dz] for dx in (0, 1) for dy in (0, 1) for dz in (0, 1)]
        count = sum(c.astype(int) for c in corner)
        cells = np.argwhere((count > 0) & (count < 8))
        number = -np.ones(n - 1, dtype=int)
        number[tuple(cells.T)] = np.arange(len(cells))
        total = np.zeros((len(cells), 3))
        hits = np.zeros(len(cells))
        corners = [(dx, dy, dz) for dx in (0, 1) for dy in (0, 1) for dz in (0, 1)]
        for a in corners:
            for axis in range(3):
                if a[axis] == 1:
                    continue
                b = list(a)
                b[axis] = 1
                va = values[tuple((cells + a).T)]
                vb = values[tuple((cells + b).T)]
                cross = (va < 0) != (vb < 0)
                t = np.where(cross, va / np.where(cross, va - vb, 1.0), 0.0)
                at = cells + np.array(a, float)
                at[:, axis] += t
                total[cross] += at[cross]
                hits[cross] += 1
        points = low + total / hits[:, None] * pas
        faces = []
        for axis in range(3):
            u, v = (axis + 1) % 3, (axis + 2) % 3
            sl_a = [slice(None)] * 3
            sl_b = [slice(None)] * 3
            sl_a[axis] = slice(0, n[axis] - 1)
            sl_b[axis] = slice(1, n[axis])
            a, b = inside[tuple(sl_a)], inside[tuple(sl_b)]
            for edge in np.argwhere(a != b):
                if edge[u] == 0 or edge[v] == 0 or edge[u] >= n[u] - 1 or edge[v] >= n[v] - 1:
                    continue
                c = []
                for du, dv in ((-1, -1), (0, -1), (0, 0), (-1, 0)):
                    cell = edge.copy()
                    cell[u] += du
                    cell[v] += dv
                    c.append(number[tuple(cell)])
                faces.append(c if a[tuple(edge)] else c[::-1])
        points = self.poser(points)
        # Carrés plus réguliers : chaque sommet vers le milieu de ses voisins, puis de nouveau sur la surface.
        faces = np.array(faces)
        pairs = np.concatenate([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 3]], faces[:, [3, 0]]])
        for _ in range(3):
            somme = np.zeros_like(points)
            nombre = np.zeros(len(points))
            for i, j in ((0, 1), (1, 0)):
                np.add.at(somme, pairs[:, i], points[pairs[:, j]])
                np.add.at(nombre, pairs[:, i], 1)
            points = self.poser(points * 0.5 + somme / nombre[:, None] * 0.5, 3)
        # Dernier lissage, sans reposer : pas de grains aux raccords.
        for force in (0.35, -0.36, 0.35, -0.36):
            somme = np.zeros_like(points)
            for i, j in ((0, 1), (1, 0)):
                np.add.at(somme, pairs[:, i], points[pairs[:, j]])
            points = points + (somme / nombre[:, None] - points) * force
        return points, faces


class Maille:
    """Sommets, faces, couleurs (par sommet, d'écran) et poids, morceau par morceau."""

    def __init__(self, noms):
        self.noms = noms
        self.p, self.n, self.c, self.w, self.f = [], [], [], [], []
        self.total = 0

    def ajouter(self, points, normales, couleurs, poids, faces):
        points = np.asarray(points, float)
        if isinstance(poids, str):
            w = np.zeros((len(points), len(self.noms)))
            w[:, self.noms.index(poids)] = 1.0
            poids = w
        couleurs = np.asarray(couleurs, float)
        if couleurs.ndim == 1:
            couleurs = np.tile(couleurs, (len(points), 1))
        self.p.append(points)
        self.n.append(np.asarray(normales, float))
        self.c.append(couleurs)
        self.w.append(poids)
        self.f.extend([tuple(int(i) + self.total for i in face) for face in faces])
        self.total += len(points)

    def pastille(self, peau, centre, sens, haut, contour, anneaux, cotes, couleur, os_, leve=0.0015, bombe=0.0, recul=0.12):
        """Une pastille posée sur la peau, vue le long de « sens » (du dehors vers la peau). contour(angle) → (x, y) en
        mètres à l'écran de cette vue ; couleur(u, v, r) → couleur ; bombe : hauteur du milieu."""
        sens = Vector(sens).normalized()
        haut = Vector(haut)
        cote = sens.cross(haut).normalized()
        haut = cote.cross(sens).normalized()
        plan = [(0.0, 0.0, 0.0, 0.0, 0.0)]
        for r in anneaux[1:]:
            for k in range(cotes):
                a = math.tau * k / cotes
                x, y = contour(a)
                plan.append((x * r, y * r, math.cos(a) * r, math.sin(a) * r, r))
        plan = np.array(plan)
        base = np.array(Vector(centre) - sens * recul)
        depart = base + plan[:, :1] * np.array(cote) + plan[:, 1:2] * np.array(haut)
        p = peau.lancer(depart, np.array(sens))
        n = peau.normale(p)
        levee = leve + bombe * np.sqrt(np.maximum(1.0 - plan[:, 4] ** 2, 0.0))
        p = p + n * levee[:, None]
        faces = []
        for k in range(cotes):
            faces.append((0, 1 + (k + 1) % cotes, 1 + k))
        for ring in range(len(anneaux) - 2):
            a, b = 1 + ring * cotes, 1 + (ring + 1) * cotes
            for k in range(cotes):
                j = (k + 1) % cotes
                faces.append((a + k, a + j, b + j, b + k))
        couleurs = [couleur(u, v, r) if callable(couleur) else couleur for _, _, u, v, r in plan]
        # Normales du dôme lui-même, un peu écartées par la bombe.
        if bombe > 0.0:
            n = n + (np.outer(plan[:, 2], np.array(cote)) + np.outer(plan[:, 3], np.array(haut))) * 0.55
            n /= np.linalg.norm(n, axis=1, keepdims=True)
        # Sens des faces : vers le dehors.
        a, b, c = p[faces[0][0]], p[faces[0][1]], p[faces[0][2]]
        if np.cross(b - a, c - a) @ np.array(-sens) < 0:
            faces = [f[::-1] for f in faces]
        w = os_ if isinstance(os_, str) else peau.poids(p, self.noms, os_)
        self.ajouter(p, n, couleurs, w, faces)
        return p

    def trait(self, peau, centre, sens, haut, points, rayon, couleur, os_, leve=0.001, cotes=5, recul=0.12, pointu=True):
        """Un trait en relief (bouche, paupière fermée) : points (x, y) à l'écran de cette vue, posés sur la peau."""
        sens = Vector(sens).normalized()
        haut = Vector(haut)
        cote = sens.cross(haut).normalized()
        haut = cote.cross(sens).normalized()
        base = np.array(Vector(centre) - sens * recul)
        pts = np.array(points, float)
        depart = base + pts[:, :1] * np.array(cote) + pts[:, 1:2] * np.array(haut)
        p = peau.lancer(depart, np.array(sens))
        n = peau.normale(p)
        self.tube(p + n * leve, rayon, couleur, os_, cotes, pointu)

    def tube(self, p, rayon, couleur, os_, cotes=5, pointu=True):
        p = np.asarray(p, float)
        count = len(p)
        ring_p, ring_n = [], []
        for i in range(count):
            along = Vector(p[min(i + 1, count - 1)] - p[max(i - 1, 0)]).normalized()
            side = along.cross(Vector((0.13, 0.31, 0.94))).normalized()
            up = side.cross(along).normalized()
            t = i / (count - 1)
            r = rayon * (math.sin(math.pi * min(max(t * 0.92 + 0.04, 0.0), 1.0)) ** 0.5 if pointu is True else (1.0 - 0.9 * t if pointu == "fin" else 1.0))
            for k in range(cotes):
                a = math.tau * k / cotes
                d = side * math.cos(a) + up * math.sin(a)
                ring_n.append(tuple(d))
                ring_p.append(tuple(Vector(p[i]) + d * r))
        faces = []
        for i in range(count - 1):
            for k in range(cotes):
                j = (k + 1) % cotes
                faces.append((i * cotes + k, i * cotes + j, (i + 1) * cotes + j, (i + 1) * cotes + k))
        faces.append(tuple(range(cotes))[::-1])
        faces.append(tuple((count - 1) * cotes + k for k in range(cotes)))
        P = np.array(ring_p)
        a, b, c = P[faces[0][0]], P[faces[0][1]], P[faces[0][2]]
        if np.cross(b - a, c - a) @ (a - p[0]) < 0:
            faces = [f[::-1] for f in faces]
        self.ajouter(P, ring_n, couleur, os_, faces)

    def tout(self):
        return np.concatenate(self.p), np.concatenate(self.n), np.concatenate(self.c), np.concatenate(self.w), self.f
