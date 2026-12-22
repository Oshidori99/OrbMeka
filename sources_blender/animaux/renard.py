# OrbMeka 0.0.9.5 (#330 « Renard : premier animal neutre », demande de l'utilisateur) : le renard du monde.
# Comme l'écureuil (ecureuil.py, dont ce script reprend les outils) : le personnage « Renard » du menu
# (assets/characters/fox.glb, jamais modifié ici) refait en léger, une seule pièce à squelette, couleurs de sommets.
# On peut l'attaquer (neutre) : choix de l'utilisateur (12.12), il doit être **un peu moins mignon** que le personnage :
# - sans joues roses ni foulard, sans les petits reflets des yeux ; yeux un peu plus petits (0,82) ;
# - oreilles plus hautes et plus pointues, museau plus long ;
# - pattes avant : les chaussettes sombres du personnage, reliées au corps par de vraies pattes fines (plus « animal »),
#   à la place des petites mains levées.
# Le personnage est décalé de 12 cm sur le côté dans son fichier : tout est recentré (milieu du corps sur x = 0).
# Fichiers : assets/animals/renard.glb (animations : repos 4 s, guet 2 s, marche 0,6 s, trot 0,4 s, renifle 2 s, dort 4 s,
# mord 0,6 s ; le jeu les choisit selon l'état : animal_species.gd « clips ») et assets/animals/renard_loin.glb (deux
# pièces figées pour le dessin en série : « Assis », « Court » = le trot) ; ..\Blender\renard.blend (hors du dépôt).
# Lancer, sans fenêtre :
#   & "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --factory-startup --python sources_blender\animaux\renard.py
# Variables : celles d'ecureuil.py (ORBMEKA_GAME, ORBMEKA_SANS_EXPORT, ORBMEKA_APERCUS, ORBMEKA_PLANCHES), et
# ORBMEKA_BLEND_RENARD=<fichier>. Fait pour Blender 5.2.
import math, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Vector

import ecureuil as E
from ecureuil import T, rx, ry, rz, doux, paliers

E.SOURCE = os.path.join(E.GAME, "assets", "characters", "fox.glb")
BLEND = os.environ.get("ORBMEKA_BLEND_RENARD", os.path.join(os.path.dirname(E.GAME), "Blender", "renard.blend"))
# Pattes avant (le « bras » d'ecureuil.py) : plus épaisses que les petits bras de l'écureuil.
E.BRAS = 0.27
E.BRAS_RAYONS = (0.024, 0.031)
RECENTRER = Vector((0.12, 0.0, 0.0))
OEIL = 0.82
TETE = 0.9

DETAIL = {
    "proche": {"tete": 7, "corps": 5, "cuisse": 4, "pied": 2, "main": 2, "bras": 6, "ventre": (14, 3, True),
               "museau": (12, 3, True), "oreille": (8, 3, True), "oreille_dedans": (8, 2, False), "touffe": (8, 2, True),
               "oeil": (12, 2, False), "iris": (10, 1, False), "reflet": (6, 1, False), "nez": (8, 2, False),
               "bouche": True, "queue": (12, 15), "levee": 1.0},
    "loin": {"tete": 3, "corps": 3, "cuisse": 2, "pied": 1, "main": 1, "bras": 4, "ventre": (8, 2, False),
             "museau": (8, 2, False), "oreille": (6, 2, False), "oreille_dedans": None, "touffe": (6, 1, False),
             "oeil": (8, 1, False), "iris": None, "reflet": None, "nez": (4, 1, False), "bouche": False,
             "queue": (8, 8), "levee": 3.0},
}


# --- Lecture et rôles ------------------------------------------------------------------------------------------------

def etirer(e, facteurs, pivot=None, deplacer=(0.0, 0.0, 0.0)):
    """L'ellipsoïde étiré dans les axes du modèle (facteurs x, y, z) autour de `pivot` (son centre sinon), puis déplacé."""
    f = Vector(facteurs)
    pivot = e.centre if pivot is None else Vector(pivot)
    rel = e.centre - pivot
    centre = pivot + Vector((rel.x * f.x, rel.y * f.y, rel.z * f.z)) + Vector(deplacer)
    demi = [d * sum(abs(a[i]) * f[i] for i in range(3)) / max(sum(abs(a[i]) for i in range(3)), 1e-9) for d, a in zip(e.demi, e.axes)]
    return E.Ellipsoide(centre, e.axes, demi)


def ranger(pieces):
    """Le rôle de chaque pièce du renard ; les pièces enlevées (foulard, joues, petits reflets, mains levées) ont le
    rôle « » ; puis les retouches « un peu moins mignon »."""
    def biggest(found):
        return max(found, key=lambda p: p["sommets"])

    for p in pieces:
        p["e"] = p["e"].decale(RECENTRER)
        p["role"] = ""
        p["cote"] = "G" if p["e"].centre.x >= 0.0 else "D"
    head = [p for p in pieces if p["os"] == "Tete"]
    fur = biggest([p for p in head if p["matiere"] == "Re_Fourrure"])
    cream = [p for p in head if p["matiere"] == "Re_Creme"]
    muzzle = biggest(cream)
    for p in pieces:
        m = p["matiere"]
        if p["os"].startswith("Queue"):
            p["role"] = "queue"
        elif p["os"] == "Tete":
            p["role"] = {"O_Yeux": "oeil", "O_Iris": "iris", "O_Bouche": "bouche"}.get(m, "")
            if m.startswith("A_Nez"):
                p["role"] = "nez"
            elif m == "O_Reflet":
                p["role"] = "reflet" if max(p["e"].demi) > 0.01 else ""
            elif m == "Re_Fourrure":
                p["role"] = "tete" if p is fur else "oreille"
            elif m == "Re_Creme":
                p["role"] = "museau" if p is muzzle else ("oreille_dedans" if p["e"].centre.z > 0.55 else "touffe")
        elif p["os"] == "Corps":
            p["role"] = "corps" if m == "Re_Fourrure" else "ventre"
        elif p["os"].startswith("Patte"):
            if m == "Re_Pattes":
                p["role"] = "main"
                p["os"] = "Bras." + p["cote"]
            else:
                p["role"] = "cuisse" if max(p["e"].demi) > 0.08 else "pied"
    kept = [p for p in pieces if p["role"]]
    counts = {}
    for p in kept:
        counts[p["role"]] = counts.get(p["role"], 0) + 1
    expected = {"tete": 1, "corps": 1, "ventre": 1, "museau": 1, "nez": 1, "oreille": 2, "oreille_dedans": 2, "touffe": 2,
                "oeil": 2, "iris": 2, "reflet": 2, "cuisse": 2, "pied": 2, "main": 2, "bouche": 12, "queue": 16}
    if counts != expected:
        raise SystemExit("renard.py : le personnage a changé (pièces trouvées : %s)" % sorted(counts.items()))

    def all_(role):
        return [p for p in kept if p["role"] == role]

    # Un peu moins mignon. La tête un peu plus petite par rapport au corps (tout ce qui est dessus suit).
    head_centre = all_("tete")[0]["e"].centre.copy()
    for p in kept:
        if p["os"] == "Tete":
            p["e"] = etirer(p["e"], (TETE, TETE, TETE), head_centre)
    # Yeux plus petits (iris et reflet suivent, autour du milieu de l'œil).
    for eye in all_("oeil"):
        centre = eye["e"].centre.copy()
        for p in [eye] + [q for q in all_("iris") + all_("reflet") if q["cote"] == eye["cote"]]:
            p["e"] = etirer(p["e"], (OEIL, OEIL, OEIL), centre)
    # Oreilles plus hautes et plus pointues (l'intérieur suit).
    for ear in all_("oreille"):
        centre = ear["e"].centre.copy()
        ear["e"] = etirer(ear["e"], (0.82, 0.9, 1.5), centre, (0.0, 0.0, 0.03))
        for p in [q for q in all_("oreille_dedans") if q["cote"] == ear["cote"]]:
            p["e"] = etirer(p["e"], (0.78, 1.0, 1.45), centre, (0.0, -0.008, 0.03))
    # Museau plus long : le nez et la bouche restent posés dessus, à la même hauteur au-dessus de sa surface.
    snout = all_("museau")[0]
    old = snout["e"]
    snout["e"] = etirer(old, (0.92, 1.4, 0.95), None, (0.0, -0.012, 0.0))
    for p in all_("nez") + all_("bouche"):
        d = (p["e"].centre - old.centre).normalized()
        above = (p["e"].centre - old.centre).length - old.sortie(old.centre, d)
        p["e"] = p["e"].decale(snout["e"].centre + d * (snout["e"].sortie(snout["e"].centre, d) + above) - p["e"].centre)
    # Jumelles : la pièce de droite devient le miroir exact de celle de gauche.
    for p in kept:
        if p["role"] in ("oreille", "oreille_dedans", "touffe", "oeil", "iris", "reflet", "cuisse", "pied", "main") and p["cote"] == "D":
            c = p["e"].centre
            twin = min((q for q in kept if q["role"] == p["role"] and q["cote"] == "G"), key=lambda q: (q["e"].centre - Vector((-c.x, c.y, c.z))).length)
            p["e"] = twin["e"].miroir()
            p["jumelle"] = twin
    return kept


def construire(pieces, tetes_os, niveau):
    """Le modèle léger (comme ecureuil.construire) : rend (maille, repères)."""
    detail = DETAIL[niveau]
    lift = detail["levee"]
    maille = E.Maille()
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
        for p in all_(role):
            if p["cote"] == "G" or "jumelle" not in p:
                part = E.Maille()
                build(part, p)
                maille.ajouter(part)
                if any(q.get("jumelle") is p for q in pieces):
                    maille.ajouter(part, miroir=True)

    def cap(role, host_role, levee, jupe=0.0):
        spec = detail[role]
        if spec is None:
            return
        try:
            twins(role, lambda part, p: E.calotte(part, p["e"], nearest(host_role, p)["e"], spec[0], spec[1], p["couleur"], {bone(p): 1.0},
                                                   jupe if spec[2] else 0.0, levee * lift))
        except SystemExit:
            raise SystemExit("renard.py : « %s » est caché dans « %s »" % (role, host_role))

    for role in ("corps", "tete"):
        p = one(role)
        E.boule(maille, p["e"], detail[role], p["couleur"], {bone(p): 1.0})
    cap("ventre", "corps", 0.002, 0.012)
    for role in ("cuisse", "pied"):
        twins(role, lambda part, p: E.boule(part, p["e"], detail[role], p["couleur"], {bone(p): 1.0}))
    for p in all_("main"):
        if p["cote"] == "G":
            part = E.Maille()
            axis, end = E.bras(part, p, tetes_os["Bras.G"], detail["bras"], detail["main"], {"Bras.G": 1.0})
            maille.ajouter(part)
            maille.ajouter(part, miroir=True)
            marks["axe_bras.G"] = axis
            marks["axe_bras.D"] = Vector((-axis.x, axis.y, axis.z))
            marks["bout_bras.G"] = end
            marks["bout_bras.D"] = [Vector((-q.x, q.y, q.z)) for q in end]
    slices = E.chemin_queue(all_("queue"), one("corps"))
    marks["longueur_queue"] = E.queue(maille, slices, detail["queue"][0], detail["queue"][1])
    cap("museau", "tete", 0.002, 0.012)
    cap("oreille", "tete", 0.002, 0.01)
    cap("oreille_dedans", "oreille", 0.0015)
    cap("touffe", "tete", 0.002, 0.01)
    cap("oeil", "tete", 0.0025)
    cap("iris", "oeil", 0.0015)
    cap("reflet", "oeil", 0.0015)
    cap("nez", "museau", 0.0015)
    if detail["bouche"]:
        E.bouche(maille, all_("bouche"), one("museau")["e"], 0.0015)
    hand = next(p for p in all_("main") if p["cote"] == "G")["e"]
    # L'os Gland de l'écureuil reste (même squelette), toujours caché : le renard ne tient rien.
    marks["gland"] = Vector((0.0, hand.centre.y - 0.05, hand.centre.z + 0.1))
    # 0.0.9.36 (#364) : ses paupières (il ferme les yeux quand il dort, quand on le caresse, et il cligne).
    eyes = [p["e"].centre for p in all_("oeil")]
    marks["paupieres"] = Vector((0.0, eyes[0].y, eyes[0].z))
    if detail["bouche"]:
        E.paupieres(maille, all_("oeil"), one("tete"), all_("bouche")[0]["couleur"], all_("reflet"))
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


# --- Les animations ---------------------------------------------------------------------------------------------------
# Comme l'écureuil : sur place, les pattes posées dans le monde (au sol, hauteur 0), le corps au-dessus.

def _pattes_avant(pose, avance=0.0, hauteurs=(None, None)):
    """Les pattes avant posées à leur place de repos (avancées de `avance`), le haut vers l'épaule du corps posé."""
    m = pose.m
    for cote, hauteur in zip(("G", "D"), hauteurs):
        paw = m.r["main." + cote] + Vector((0.0, -avance, 0.0))
        E._bras_vers(pose, cote, paw, hauteur=hauteur)


def _pattes_arriere_au_sol(pose):
    m = pose.m
    for cote in ("G", "D"):
        foot = m.r["pied." + cote]
        pose.placer("Patte." + cote, foot, foot)


def _queue_derriere(pose, a, monte):
    """La queue tendue derrière lui (un peu relevée de `monte`), qui ondule : au repos elle s'enroule sur le côté."""
    m = pose.m
    rest = (m.tete["Queue3"] - m.tete["Queue1"]).normalized()
    pose.tourner("Queue1", rest.rotation_difference(Vector((0.0, 1.0, monte)).normalized()) @ rz(0.0))
    pose.local("Queue2", rz(6.0 * math.sin(a - 0.9)))
    pose.local("Queue3", rz(9.0 * math.sin(a - 1.8)))


def pose_repos(t, m):
    """Assis, les pattes avant bien droites : il respire, regarde autour de lui sans hâte, la queue balaie le sol."""
    pose = E.Pose(m)
    breath = math.sin(math.tau * t / 2.0)
    pose.local("Corps", rx(0.8 * breath))
    yaw = paliers(t, [(0.0, 0.0), (0.9, 0.0), (1.15, 20.0), (1.9, 20.0), (2.15, -16.0), (3.0, -16.0), (3.25, 0.0)], 4.0)
    pitch = paliers(t, [(0.0, 0.0), (0.9, 0.0), (1.15, -4.0), (1.9, -4.0), (2.15, 3.0), (3.0, 3.0), (3.25, 0.0)], 4.0)
    pose.local("Tete", rz(yaw) @ rx(pitch - 0.8 * breath), (0.0, 0.0, 0.003 * breath))
    _pattes_avant(pose)
    _pattes_arriere_au_sol(pose)
    E._cacher_gland(pose)
    pose.local("Queue2", rz(4.0 * math.sin(math.tau * t / 4.0)))
    pose.local("Queue3", rz(7.0 * math.sin(math.tau * t / 4.0 - 0.8)))
    E._yeux(pose, not E._cligne(t, 1.05, 2.05, 3.2))
    return pose.finir()


def pose_guet(t, m):
    """Dressé, attentif : le cou tendu, la tête fait de petits mouvements secs, la queue immobile."""
    pose = E.Pose(m)
    pose.local("Corps", rx(-3.0 + 0.25 * math.sin(math.tau * 2.0 * t)), (0.0, 0.0, 0.025))
    yaw = paliers(t, [(0.0, 0.0), (0.25, 0.0), (0.33, 15.0), (0.8, 15.0), (0.88, -12.0), (1.3, -12.0), (1.38, 5.0), (1.7, 5.0), (1.78, 0.0)], 2.0)
    pitch = paliers(t, [(0.0, -7.0), (0.25, -7.0), (0.33, -10.0), (0.8, -10.0), (0.88, -6.0), (1.3, -6.0), (1.38, -9.0), (1.7, -9.0), (1.78, -7.0)], 2.0)
    pose.local("Tete", rz(yaw) @ rx(pitch), (0.0, 0.0, 0.02))
    _pattes_avant(pose)
    for cote in ("G", "D"):
        pose.local("Patte." + cote)
        pose.au_sol("Patte." + cote)
    E._cacher_gland(pose)
    pose.local("Queue2", rx(-4.0))
    pose.local("Queue3", rx(-6.0))
    return pose.finir()


def _allure(t, m, periode, pas, levee, rebond, penche):
    """La marche et le trot : à quatre pattes, le corps penché en avant, une patte avant et la patte arrière de l'autre
    côté ensemble ; la queue suit derrière en ondulant."""
    pose = E.Pose(m)
    u = (t / periode) % 1.0
    a = math.tau * u
    pose.local("Corps", rz(2.0 * math.sin(a)) @ ry(2.0 * math.sin(a + 1.2)) @ rx(penche + 2.0 * math.sin(2.0 * a + 0.6)))
    bob = rebond * (0.5 + 0.5 * math.sin(2.0 * a + 2.2))
    pose.monde["Corps"] = T((0.0, 0.0, bob)) @ pose.monde["Corps"]
    E._corps_au_dessus(pose, 0.05 + bob)
    body = pose.monde["Corps"]
    chest = body @ m.r["poitrine"]
    pose.placer("Tete", m.r["tete"], Vector((0.0, chest.y - 0.1, chest.z + 0.1 + 0.004 * math.sin(2.0 * a + 1.2))),
                rz(-1.5 * math.sin(a)) @ rx(6.0 + 2.0 * math.sin(2.0 * a + 1.0)))
    for cote, sign, phase in (("G", 1.0, 0.0), ("D", -1.0, 0.5)):
        v = (u + phase) % 1.0
        if v < 0.5:
            y = -0.42 + pas * (v / 0.5)
            lift = 0.0
        else:
            k = (v - 0.5) / 0.5
            y = -0.42 + pas - pas * doux(k)
            lift = levee * math.sin(math.pi * k)
        E._bras_vers(pose, cote, Vector((sign * 0.075, y, 0.05)), hauteur=lift)
        v = (u + phase + 0.5) % 1.0
        if v < 0.5:
            k = v / 0.5
            y = -0.17 + pas * 0.9 * k
            lift = 0.0
            angle = -6.0 + 18.0 * k
        else:
            k = (v - 0.5) / 0.5
            y = -0.17 + pas * 0.9 - pas * 0.9 * doux(k)
            lift = levee * 0.8 * math.sin(math.pi * k)
            angle = 12.0 - 18.0 * doux(k)
        foot = m.r["pied." + cote]
        pose.placer("Patte." + cote, foot, Vector((foot.x, y, 0.05)), rx(angle))
        pose.au_sol("Patte." + cote, lift)
    E._cacher_gland(pose)
    _queue_derriere(pose, a, 0.3)
    return pose.finir()


def pose_marche(t, m):
    return _allure(t, m, 0.6, 0.13, 0.05, 0.012, 62.0)


def pose_trot(t, m):
    return _allure(t, m, 0.4, 0.18, 0.08, 0.022, 66.0)


def pose_renifle(t, m):
    """Le museau au sol : il renifle par petites bouffées, avance un peu une patte, la queue basse balance."""
    pose = E.Pose(m)
    pose.local("Corps", rx(30.0 + 1.0 * math.sin(math.tau * t / 2.0)))
    E._corps_au_dessus(pose, 0.03)
    sniff = doux((t - 0.1) / 0.1) * (1.0 - doux((t - 0.75) / 0.1)) + doux((t - 1.1) / 0.1) * (1.0 - doux((t - 1.7) / 0.1))
    nod = 2.5 * sniff * math.sin(math.tau * 7.0 * t)
    yaw = paliers(t, [(0.0, -6.0), (0.85, -6.0), (1.0, 7.0), (1.85, 7.0)], 2.0)
    pose.local("Tete", rz(yaw) @ rx(30.0 + nod))
    _pattes_avant(pose, 0.07)
    _pattes_arriere_au_sol(pose)
    E._cacher_gland(pose)
    pose.local("Queue1", rx(14.0))
    pose.local("Queue2", rz(5.0 * math.sin(math.tau * t / 2.0)))
    return pose.finir()


def pose_dort(t, m):
    """Couché en boule : le corps à plat, la tête tournée vers sa queue et posée, la queue ramenée autour de lui ; il
    respire lentement."""
    pose = E.Pose(m)
    breath = 0.5 + 0.5 * math.sin(math.tau * t / 4.0 - math.pi * 0.5)
    pose.local("Corps", ry(-12.0) @ rx(74.0 - 1.5 * breath))
    E._corps_au_dessus(pose, 0.0)
    body = pose.monde["Corps"]
    chest = body @ m.r["poitrine"]
    pose.local("Tete", rz(14.0) @ ry(-8.0) @ rx(-40.0 + 1.0 * breath), (0.0, 0.0, -0.04))
    pose.au_sol("Tete", 0.0, seulement_dessous=True)
    for cote, sign in (("G", 1.0), ("D", -1.0)):
        E._bras_vers(pose, cote, Vector((sign * 0.07, chest.y - 0.1, 0.05)), hauteur=0.0)
        thigh = m.r["cuisse." + cote]
        pose.placer("Patte." + cote, thigh, Vector((sign * 0.14, -0.06, 0.08)), rx(10.0))
        pose.au_sol("Patte." + cote)
    E._cacher_gland(pose)
    E._yeux(pose, False)
    # La queue couchée derrière lui, ramenée sur le côté.
    rest = (m.tete["Queue3"] - m.tete["Queue1"]).normalized()
    pose.tourner("Queue1", rest.rotation_difference(Vector((0.5, 1.0, -0.9)).normalized()))
    pose.local("Queue2", rz(20.0))
    pose.local("Queue3", rz(20.0 + 2.0 * breath))
    return pose.finir()


def pose_mord(t, m):
    """Il se défend : il se ramasse, se détend vers l'avant, claque des mâchoires (la tête), revient."""
    pose = E.Pose(m)
    u = (t / 0.6) % 1.0
    lunge = doux(u / 0.3) * (1.0 - doux((u - 0.45) / 0.45))
    crouch = 1.0 - doux(u / 0.15) if u < 0.2 else 0.0
    pose.local("Corps", rx(-4.0 * crouch + 26.0 * lunge))
    E._corps_au_dessus(pose, 0.03 + 0.02 * lunge)
    snap = math.sin(math.pi * max(0.0, min(1.0, (u - 0.25) / 0.15)))
    pose.local("Tete", rx(-14.0 * lunge + 10.0 * snap), (0.0, -0.03 * lunge, 0.0))
    _pattes_avant(pose, 0.06 * lunge)
    _pattes_arriere_au_sol(pose)
    E._cacher_gland(pose)
    pose.local("Queue1", rx(-10.0 * lunge))
    pose.local("Queue2", rz(6.0 * math.sin(math.tau * u)))
    return pose.finir()


def pose_caresse(t, m):
    """0.0.9.36 (#364, choix de l'utilisateur) : très en confiance, il se laisse caresser : assis, les yeux fermés, il lève le
    menton, pousse la tête contre la main d'un côté puis de l'autre, le corps suit ; la queue balaie doucement le sol."""
    pose = E.Pose(m)
    a = math.tau * t / 2.4
    lean = math.sin(a)
    push = 0.5 + 0.5 * math.sin(2.0 * a - 0.6)
    pose.local("Corps", ry(4.5 * lean) @ rx(-3.0 + 2.0 * push), (0.0, 0.0, 0.006 * push))
    pose.local("Tete", ry(13.0 * lean) @ rz(-8.0 * lean) @ rx(-13.0 + 6.0 * push), (0.0, 0.0, 0.008 * push))
    _pattes_avant(pose)
    _pattes_arriere_au_sol(pose)
    E._cacher_gland(pose)
    E._yeux(pose, False)
    pose.local("Queue1", rz(4.0 * lean))
    pose.local("Queue2", rz(8.0 * math.sin(a - 0.7)))
    pose.local("Queue3", rz(12.0 * math.sin(a - 1.5)))
    return pose.finir()


def pose_joue(t, m):
    """0.0.9.34 (#380) : il joue avec la pelote ou la balle de fibres, jamais l'air fâché : l'avant baissé et l'arrière en
    l'air, la queue qui bat (l'invitation au jeu), puis un petit bond des pattes avant pour l'attraper, et la tête penchée,
    curieux."""
    pose = E.Pose(m)
    bow = 1.0 - doux((t - 1.15) / 0.12) + doux((t - 2.2) / 0.2)
    leap = max(0.0, math.sin(math.pi * (t - 1.2) / 0.4)) if 1.2 < t < 1.6 else 0.0
    tilt = doux((t - 1.65) / 0.12) * (1.0 - doux((t - 2.12) / 0.12))
    wag = math.sin(math.tau * t / 0.4)
    wiggle = bow * math.sin(math.tau * t / 0.4 + 0.8)
    pose.local("Corps", rz(4.0 * wiggle) @ rx(64.0 + 24.0 * bow - 26.0 * leap))
    E._corps_au_dessus(pose, 0.05 + 0.02 * (1.0 - bow) + 0.03 * leap)
    body = pose.monde["Corps"]
    chest = body @ m.r["poitrine"]
    pose.placer("Tete", m.r["tete"], Vector((0.0, chest.y - 0.1, chest.z + 0.1 + 0.02 * bow)),
                ry(6.0 * wiggle + 17.0 * tilt) @ rx(-6.0 * bow - 10.0 * leap + 12.0 * tilt))
    tap = tilt * max(0.0, math.sin(math.tau * (t - 1.7) / 0.24))
    for cote, sign in (("G", 1.0), ("D", -1.0)):
        lift = 0.14 * leap + (0.05 * tap if cote == "D" else 0.0)
        E._bras_vers(pose, cote, Vector((sign * (0.075 + 0.02 * bow), -0.42 - 0.07 * bow - 0.05 * leap - 0.03 * tap, 0.05)), hauteur=lift)
        foot = m.r["pied." + cote]
        pose.placer("Patte." + cote, foot, Vector((foot.x, -0.1, 0.05)), rx(4.0))
        pose.au_sol("Patte." + cote, 0.0)
    E._cacher_gland(pose)
    # La queue relevée, qui bat de gauche à droite.
    rest = (m.tete["Queue3"] - m.tete["Queue1"]).normalized()
    pose.tourner("Queue1", rest.rotation_difference(Vector((0.3 * wag, 1.0, 0.75)).normalized()))
    pose.local("Queue2", rz(12.0 * math.sin(math.tau * t / 0.4 - 0.7)))
    pose.local("Queue3", rz(14.0 * math.sin(math.tau * t / 0.4 - 1.4)))
    return pose.finir()


ANIMATIONS = [("repos", 4.0, pose_repos), ("guet", 2.0, pose_guet), ("marche", 0.6, pose_marche), ("trot", 0.4, pose_trot),
              ("renifle", 2.0, pose_renifle), ("dort", 4.0, pose_dort), ("mord", 0.6, pose_mord),
              ("joue", 2.4, pose_joue), ("caresse", 2.4, pose_caresse)]
E.ANIMATIONS = ANIMATIONS
E.INSTANTS = {"repos": (0.0, 0.3, 0.5, 0.7), "guet": (0.0, 0.25, 0.5, 0.75), "marche": tuple(i / 6.0 for i in range(6)),
              "trot": tuple(i / 6.0 for i in range(6)), "renifle": (0.0, 0.2, 0.4, 0.6), "dort": (0.0, 0.5),
              "mord": (0.0, 0.2, 0.35, 0.5, 0.7, 0.9), "joue": (0.0, 0.12, 0.3, 0.58, 0.75, 0.82), "caresse": (0.0, 0.25, 0.5, 0.75)}
E.GROS_PLANS = {"caresse": ("tete", "Tete", 0.16)}


# --- Tout faire ------------------------------------------------------------------------------------------------------

def preparer():
    if not bpy.app.background:
        raise SystemExit("renard.py : à lancer sans fenêtre (blender --background --factory-startup --python …).")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.name = "Renard"
    scene.render.fps = E.FPS
    scene.frame_start = 0
    scene.frame_end = 120
    origine, rig, pieces = E.lire_personnage()
    rig.data.transform(T(RECENTRER))
    pieces = ranger(pieces)
    squelette = E.lire_squelette(rig)
    maille, marks = construire(pieces, squelette["tete"], "proche")
    offset = Vector((0.0, -squelette["tete"]["Corps"].y, -min(p.z for p in maille.points)))
    E.preparer_squelette(rig, offset, marks["gland"] + offset, marks["paupieres"] + offset)
    rig.name = "Renard_squelette"
    rig.data.name = "Renard_os"
    squelette = E.lire_squelette(rig)
    squelette["tete"] = {name: head - offset for name, head in squelette["tete"].items()}
    squelette["repos"] = {name: T(-offset) @ rest for name, rest in squelette["repos"].items()}
    m = E.Modele(maille, marks, squelette, offset)
    print("MODELE : %d triangles, %d sommets ; décalage : %s" % (len(m.faces), len(m.points), tuple(round(v, 4) for v in offset)))
    animations = E.calculer_animations(m)
    E.mesurer(m, animations)
    look = E.matiere()
    collection = bpy.data.collections.new("Renard")
    scene.collection.children.link(collection)
    for other in list(rig.users_collection):
        other.objects.unlink(rig)
    collection.objects.link(rig)
    piece = E.objet("Renard", m.points, m.normales, m.faces, m.couleurs, look, collection)
    for name in E.ORDRE:
        piece.vertex_groups.new(name=name)
    for index in range(len(m.points)):
        for slot in range(4):
            if m.os_poids[index, slot] > 0.0:
                piece.vertex_groups[int(m.os_index[index, slot])].add([index], float(m.os_poids[index, slot]), "REPLACE")
    piece.parent = rig
    piece.modifiers.new("Squelette", "ARMATURE").object = rig
    actions = E.creer_actions(rig, animations)
    E.verifier_poses(rig, piece, m, animations, actions)
    far_maille, far_marks = construire(pieces, squelette["tete"], "loin")
    far = E.Modele(far_maille, far_marks, squelette, offset)
    trot = animations["trot"]
    top = max(range(len(trot) - 1), key=lambda i: (trot[i].monde["Corps"] @ m.tete["Corps"]).z)
    far_collection = bpy.data.collections.new("Renard_loin")
    scene.collection.children.link(far_collection)
    loin = {}
    for name, pose in (("Assis", animations["repos"][0]), ("Court", trot[top])):
        points, normals = far.deformer(pose.monde)
        points[:, 2] -= points[:, 2].min()
        loin[name] = E.objet(name, points, normals, far.faces, far.couleurs, look, far_collection)
    print("LOIN : %d triangles par pièce ; « Court » : image %d du trot ; assis : hauteur %.3f m" % (len(far.faces), top, m.points[:, 2].max()))
    infos = {"triangles_origine": len(origine.data.polygons), "decalage": offset.copy()}
    bpy.data.objects.remove(origine, do_unlink=True)
    for other in list(bpy.data.collections):
        if other not in (collection, far_collection):
            bpy.data.collections.remove(other)
    bpy.data.orphans_purge(do_local_ids=True, do_linked_ids=True, do_recursive=True)
    return scene, rig, piece, m, animations, actions, loin, infos


def executer():
    scene, rig, piece, m, animations, actions, loin, infos = preparer()
    if E.EXPORTER:
        os.makedirs(E.OUT, exist_ok=True)
        E.exporter(os.path.join(E.OUT, "renard.glb"), [piece, rig], True)
        E.exporter(os.path.join(E.OUT, "renard_loin.glb"), list(loin.values()), False)
        E.relire(os.path.join(E.OUT, "renard.glb"))
        E.relire(os.path.join(E.OUT, "renard_loin.glb"))
        if BLEND:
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
    if E.APERCUS:
        # Pas de planche « comparaison » ni « ensemble » (faites pour l'écureuil).
        E.PLANCHES = [n for n in (E.PLANCHES or [name for name, _, _ in ANIMATIONS] + ["loin"]) if n not in ("comparaison", "ensemble")]
        E.faire_apercus(scene, rig, piece, m, animations, actions, loin, infos)


if __name__ == "__main__":
    executer()
