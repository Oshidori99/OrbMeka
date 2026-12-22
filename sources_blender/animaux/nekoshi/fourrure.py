# La fourrure de Nekoshi (0.0.9.35, #388, choix de l'utilisateur : entre A et B, vers 80 000 triangles) : des poils courts, en
# COUCHES coques posées au-dessus de la peau. Chaque coque est la même surface, un peu plus haut et peignée vers l'arrière ;
# une petite image de brins (assets/animals/poils.png, 256 × 256, faite ici) la perce : plus la coque est haute, plus les
# brins y sont fins. Rien de calculé dans le jeu : une matière ordinaire (alpha coupé à 0,5), un seul dessin.
# - image : alpha = 0,5 + 0,5 × hauteur du brin ; couleur = petites différences d'un brin à l'autre ;
# - coque : l'alpha de ses sommets dit à partir de quelle hauteur un brin y passe ; leur couleur est plus sombre en bas.
import struct, zlib
import numpy as np
import modele as M

COUCHES = ((0.25, 0.16, 0.93), (0.50, 0.38, 0.965), (0.75, 0.60, 0.99), (1.0, 0.80, 1.0))   # hauteur, seuil, clarté
TUILE = 0.15        # côté couvert par l'image (m, dans le modèle)
BRINS = 60          # brins sur un côté de l'image
LONG = 0.0105


def image(cote=256):
    """L'image des brins (RGBA, 0 à 1), qui se répète sans raccord."""
    rng = np.random.default_rng(388)
    at = (np.stack(np.meshgrid(np.arange(BRINS), np.arange(BRINS), indexing="ij"), -1) + 0.5 + rng.uniform(-0.42, 0.42, (BRINS, BRINS, 2))) / BRINS * cote
    haut = rng.uniform(0.55, 1.0, (BRINS, BRINS))
    clair = rng.uniform(0.94, 1.0, (BRINS, BRINS))
    pas = cote / BRINS
    rayon = pas * 0.98
    H = np.zeros((cote, cote))
    C = np.full((cote, cote), 0.96)
    y, x = np.mgrid[0:cote, 0:cote] + 0.5
    ci, cj = (y / pas).astype(int), (x / pas).astype(int)
    for di in (-1, 0, 1):
        for dj in (-1, 0, 1):
            i, j = (ci + di) % BRINS, (cj + dj) % BRINS
            dy = (at[i, j, 0] - y + cote / 2) % cote - cote / 2
            dx = (at[i, j, 1] - x + cote / 2) % cote - cote / 2
            h = haut[i, j] * np.clip(1.0 - np.hypot(dx, dy) / rayon, 0.0, 1.0) ** 0.8
            mieux = h > H
            H = np.where(mieux, h, H)
            C = np.where(mieux, clair[i, j], C)
    H = H / H.max()
    return np.stack([C, C, C, 0.5 + 0.5 * H], axis=-1)


def ecrire(path, img):
    """PNG 8 bits RGBA, sans dépendance."""
    px = (np.clip(img, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8)
    raw = b"".join(b"\x00" + row.tobytes() for row in px)
    chunk = lambda tag, body: struct.pack(">I", len(body)) + tag + body + struct.pack(">I", zlib.crc32(tag + body) & 0xffffffff)
    with open(path, "wb") as handle:
        handle.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", px.shape[1], px.shape[0], 8, 6, 0, 0, 0))
                     + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def longueur(p):
    """Longueur des poils à chaque point de la peau : courts partout, plus longs aux joues, au poitrail, au ventre et au bout de
    la queue, ras sur le museau et le dessus des pattes, aucun autour des yeux, dans les oreilles et sous les pattes."""
    l = np.full(len(p), LONG)
    x = np.abs(p[:, 0])

    def pres(centre, rayons):
        return np.linalg.norm((np.stack([x, p[:, 1], p[:, 2]], 1) - np.array(centre)) / np.array(rayons), axis=1)

    def plus(ou, combien, d):
        return combien * (1.0 - M.rampe(d, 0.35, 1.0)) if ou else 0.0

    l += plus(True, 0.011, pres((0.165, -0.165, 0.310), (0.075, 0.09, 0.06)))      # joues
    l += plus(True, 0.008, pres((0.0, -0.125, 0.205), (0.09, 0.06, 0.075)))        # poitrail
    l += plus(True, 0.004, pres((0.0, 0.05, 0.075), (0.10, 0.14, 0.05)))           # ventre
    u = (p - np.array(M.QUEUE_BASE)) @ np.array(M.QUEUE_DIR) / (M.QUEUE_PAS * M.QUEUE_N)
    queue = (p[:, 1] > 0.225)
    l = np.where(queue, LONG + 0.007 * M.rampe(u, 0.15, 0.8), l)
    # Ras ou rien.
    moins = np.ones(len(p))
    moins *= M.rampe(pres((M.YEUX_X, -0.295, M.YEUX_Z), (0.052, 0.05, 0.060)), 0.92, 1.28)
    moins *= M.rampe(pres((0.0, -0.325, 0.303), (0.030, 0.05, 0.026)), 0.95, 2.6)
    moins *= 0.25 + 0.75 * M.rampe(pres((0.0, -0.29, 0.432), (0.015, 0.05, 0.015)), 0.9, 1.7)
    # Oreilles : fines, un duvet dehors, rien dedans.
    haut = M.rampe(p[:, 2], 0.50, 0.53) * (x > 0.055)
    dedans = haut * (1.0 - M.rampe(p[:, 1], -0.166, -0.150))
    moins *= 1.0 - haut * 0.55
    moins *= 1.0 - np.clip(dedans, 0.0, 1.0)
    # Pattes : de plus en plus ras vers le bas, rien dessous.
    bas = 1.0 - M.rampe(p[:, 2], 0.018, 0.10)
    moins *= 1.0 - bas * 0.72 * (p[:, 1] < 0.225)
    moins *= M.rampe(p[:, 2], 0.004, 0.012)
    return l * moins


def peigne(p, n):
    """Le sens du poil (dans la surface) : vers l'arrière et le bas ; sur la tête, depuis le nez ; le long de la queue."""
    sens = np.tile(np.array((0.0, 0.80, -0.45)), (len(p), 1))
    tete = 1.0 - M.rampe(p[:, 1] + (0.262 - p[:, 2]) * 0.6, -0.10, -0.03)
    nez = p - np.array((0.0, -0.36, 0.31))
    nez /= np.linalg.norm(nez, axis=1, keepdims=True)
    sens = M.melange(sens, nez, tete)
    bas = (1.0 - M.rampe(p[:, 2], 0.08, 0.15)) * (p[:, 1] < 0.225)
    sens = M.melange(sens, np.array((0.0, 0.1, -1.0)), bas)
    sens = np.where((p[:, 1] > 0.225)[:, None], np.array(M.QUEUE_DIR), sens)
    sens = sens - n * (sens * n).sum(1, keepdims=True)
    return sens / np.maximum(np.linalg.norm(sens, axis=1, keepdims=True), 0.15)


def coques(p, n, c, w, faces, combien=None):
    """Les coques : (points, normales, couleurs RGBA, poids, faces, uv par coin de face). faces : carrés de la peau."""
    l = longueur(p)
    sens = peigne(p, n)
    faces = np.asarray(faces)
    garde = faces[(l[faces].min(axis=1) > 0.0009)]
    # L'image est posée à plat depuis le côté le plus proche (trois directions) : chaque face a la sienne.
    fn = np.abs(n[garde].sum(axis=1))
    axe = fn.argmax(axis=1)
    plan = np.array(((1, 2), (0, 2), (0, 1)))[axe]
    uv = np.stack([np.take_along_axis(p[garde], plan[:, None, k:k + 1].repeat(4, 1), 2)[:, :, 0] for k in (0, 1)], axis=-1) / TUILE
    P, N, C, W, F, U = [], [], [], [], [], []
    total = 0
    used = np.unique(garde)
    index = -np.ones(len(p), dtype=int)
    index[used] = np.arange(len(used))
    for haut, seuil, clair in (COUCHES if combien is None else COUCHES[:combien]):
        q = p[used] + (n[used] * haut + sens[used] * 0.75 * haut ** 1.6) * l[used][:, None]
        P.append(q)
        N.append(n[used])
        # Là où le poil devient ras, les brins s'espacent puis s'arrêtent, et prennent la couleur de la peau : pas de bord net.
        plein = M.rampe(l[used], 0.0012, 0.0080)[:, None]
        passe = 0.5 / (0.5 + 0.5 * (seuil * plein + (1.0 - plein)))
        C.append(np.concatenate([np.clip(c[used] * (clair * plein + (1.0 - plein)), 0.0, 1.0), passe], axis=1))
        W.append(w[used])
        F.append(index[garde] + total)
        U.append(uv)
        total += len(used)
    return np.concatenate(P), np.concatenate(N), np.concatenate(C), np.concatenate(W), np.concatenate(F), np.concatenate(U)
