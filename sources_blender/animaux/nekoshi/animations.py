# Les animations de Nekoshi (0.0.9.35, #388) : chaque fonction rend une Pose à l'instant t (s). Les pattes sont posées par
# leur cheville (squelette.py pied : deux articulations calculées), la queue par ses angles comptés dans le monde.
import math
from mathutils import Quaternion, Vector
from ecureuil import rx, ry, rz, doux, paliers
from squelette import Pose, visage, queue, AV, AR, CACHE, UN
from couronne import BATON_PRISE

TOUR = math.tau


def pattes(pose, av=(0.0, 0.0, 0.0), ar=(0.0, 0.0, 0.0), pied_av=None, pied_ar=None, genou_ar=(0.0, 1.0, 0.0)):
    """Les quatre pattes au sol ; av, ar : déplacements (vers le dehors, l'arrière, le haut)."""
    for s, x in (("G", 1.0), ("D", -1.0)):
        pose.pied("AvPatte." + s, AV[s] + Vector((av[0] * x, av[1], av[2])), pied_av)
        pose.pied("ArPatte." + s, AR[s] + Vector((ar[0] * x, ar[1], ar[2])), pied_ar, genou_ar)


def respire(pose, t, periode, force=1.0):
    b = math.sin(t / periode * TOUR) * force
    pose.mettre("Ventre", s=(1.0 + 0.014 * b, 1.0, 1.0 + 0.012 * b))
    pose.mettre("Poitrine", t=(0.0, 0.0, 0.0012 * b))


def oreilles(pose, arriere=0.0, dehors=0.0):
    """arriere : couchées vers l'arrière ; dehors : écartées (degrés)."""
    pose.mettre("Oreille.G", q=ry(dehors) @ rx(-arriere))
    pose.mettre("Oreille.D", q=ry(-dehors) @ rx(-arriere))


def cligne(t, quand, periode):
    return paliers(t, [(0.0, 1.0), (quand, 1.0), (quand + 0.08, 0.0), (quand + 0.17, 0.0), (quand + 0.28, 1.0)], periode)


def coup(t, debut, duree):
    """0 → 1 → 0 pendant duree s à partir de debut."""
    return math.sin((t - debut) / duree * math.pi) if debut <= t < debut + duree else 0.0


# --- Au repos -----------------------------------------------------------------------------------------------------------

def couche(t):
    """Couché, pattes de devant étendues : il respire, une oreille frémit, il cligne, le bout de la queue bat."""
    pose = Pose()
    visage(pose, ouverture=0.92 * cligne(t, 4.3, 6.0))
    pose.mettre("Corps", t=(0.0, 0.0, -0.088))
    respire(pose, t, 3.0)
    pose.mettre("Tete", t=(0.0, -0.01, 0.0), q=rz(6.0 * math.sin(t / 6.0 * TOUR)) @ ry(-5.0 + 3.0 * math.sin(t / 3.0 * TOUR)) @ rx(2.0))
    oreille = paliers(t, [(0.0, 0.0), (2.1, 0.0), (2.18, 1.0), (2.3, 0.0), (2.38, 0.7), (2.5, 0.0)], 6.0)
    oreilles(pose, 3.0, 2.0)
    pose.mettre("Oreille.G", q=ry(12.0 * oreille) @ rx(-14.0 * oreille))
    for s, x in (("G", 1.0), ("D", -1.0)):
        pose.pied("AvPatte." + s, (0.058 * x, -0.165, 0.038))
        pose.pied("ArPatte." + s, (0.128 * x, 0.075, 0.036), rz(16.0 * x))
    bat = paliers(t, [(0.0, 0.0), (0.8, 0.0), (1.1, 1.0), (1.5, 0.0), (3.4, 0.0), (3.7, 1.0), (4.1, 0.0)], 6.0)
    queue(pose, base=-22.0, bout=8.0 + 26.0 * bat, forme=0.6, cote=30.0, bout_cote=165.0 - 25.0 * bat)
    return pose


def _assis(pose, penche=0.0):
    """L'arrière posé, l'avant droit, pattes de devant jointes."""
    pose.mettre("Corps", t=(0.0, 0.015, -0.092), q=ry(penche) @ rx(-40.0))
    pose.mettre("Poitrine", q=rx(-4.0))
    for s, x in (("G", 1.0), ("D", -1.0)):
        pose.pied("AvPatte." + s, (0.046 * x, -0.050, 0.040))
        pose.pied("ArPatte." + s, (0.118 * x, 0.075, 0.036), rz(14.0 * x))


def assis(t):
    """Assis aux aguets : il regarde autour de lui, penche la tête, cligne ; la queue ramenée sur le côté."""
    pose = Pose()
    visage(pose, ouverture=cligne(t, 2.8, 4.0))
    _assis(pose)
    respire(pose, t, 2.0)
    vers = paliers(t, [(0.0, 0.0), (0.4, 0.0), (0.8, 24.0), (1.8, 24.0), (2.3, -20.0), (3.2, -20.0), (3.7, 0.0)], 4.0)
    penche = paliers(t, [(0.0, 5.0), (1.0, 5.0), (1.3, 14.0), (1.7, 14.0), (2.1, -4.0), (3.2, -4.0), (3.7, 5.0)], 4.0)
    pose.mettre("Tete", q=rx(42.0) @ rz(vers) @ ry(penche))
    oreilles(pose, -4.0, -3.0)
    queue(pose, base=-4.0, bout=12.0 + 10.0 * math.sin(t / 2.0 * TOUR), cote=15.0, bout_cote=150.0 + 8.0 * math.sin(t / 2.0 * TOUR + 0.8))
    return pose


def debout(t):
    """Debout : il respire, regarde un peu, la queue dressée qui ondule."""
    pose = Pose()
    visage(pose, ouverture=cligne(t, 2.6, 4.0))
    respire(pose, t, 2.0)
    pose.mettre("Corps", t=(0.0, 0.0, -0.002 + 0.002 * math.sin(t / 2.0 * TOUR)))
    pose.mettre("Tete", q=rz(9.0 * math.sin(t / 4.0 * TOUR)) @ ry(4.0 * math.sin(t / 4.0 * TOUR + 1.0)))
    pattes(pose)
    queue(pose, base=60.0, bout=95.0, crochet=-40.0, onde=5.0, phase=t / 2.0 * TOUR, cote=6.0 * math.sin(t / 4.0 * TOUR))
    return pose


# --- Se déplacer --------------------------------------------------------------------------------------------------------

def pas(u, longueur, levee, appui):
    """Une patte au cours d'un pas (u : 0 à 1) : (arrière, hauteur, bascule du pied). En appui, elle recule sous le corps."""
    u %= 1.0
    if u < appui:
        return (-0.5 + u / appui) * longueur, 0.0, 0.0
    v = (u - appui) / (1.0 - appui)
    return (0.5 - doux(v)) * longueur, math.sin(v * math.pi) * levee, 34.0 * math.sin(v * math.pi) * (1.0 - v)


def marche(t):
    """Il marche, une patte après l'autre (arrière, avant du même côté), les épaules et la tête qui dodelinent."""
    P = 0.6
    u = t / P
    pose = Pose()
    visage(pose)
    pose.mettre("Corps", t=(0.004 * math.sin(u * TOUR), 0.0, -0.006 + 0.004 * math.cos(2 * u * TOUR)), q=ry(3.0 * math.sin(u * TOUR)) @ rz(2.5 * math.cos(u * TOUR)))
    pose.mettre("Poitrine", q=rz(-4.0 * math.cos(u * TOUR)))
    pose.mettre("Tete", t=(0.0, 0.0, 0.004 * math.cos(2 * u * TOUR + 0.7)), q=ry(-4.0 * math.sin(u * TOUR)) @ rx(2.0 * math.cos(2 * u * TOUR)))
    for name, home, phase in (("ArPatte.G", AR["G"], 0.0), ("AvPatte.G", AV["G"], 0.75), ("ArPatte.D", AR["D"], 0.5), ("AvPatte.D", AV["D"], 0.25)):
        y, z, bascule = pas(u + phase, 0.125, 0.034, 0.62)
        x = -0.010 if name.endswith("G") else 0.010
        pose.pied(name, home + Vector((x, y, z)), rx(bascule))
    oreilles(pose, -3.0)
    queue(pose, base=58.0, bout=92.0, crochet=-30.0, onde=5.0, phase=u * TOUR, cote=9.0 * math.sin(u * TOUR), bout_cote=-6.0 * math.sin(u * TOUR))
    return pose


def trot(t):
    """Il court en petits bonds de chaton : l'arrière pousse, il s'étire en l'air, l'avant se pose, le dos se ramasse."""
    P = 0.45
    u = (t / P) % 1.0
    pose = Pose()
    visage(pose)
    # etire : 1 en l'air pattes tendues (u = 0,30), -1 ramassé (u = 0,80).
    etire = math.cos((u - 0.30) * TOUR)
    haut = max(math.sin((u - 0.05) / 0.62 * math.pi), 0.0) if 0.05 < u < 0.67 else 0.0
    tangage = 11.0 * math.cos((u - 0.02) * TOUR)
    pose.mettre("Racine", t=(0.0, 0.0, 0.058 * haut))
    pose.mettre("Corps", t=(0.0, 0.0, -0.010 - 0.010 * (1.0 - haut)), q=rx(-tangage))
    pose.mettre("Poitrine", q=rx(4.0 - 8.0 * etire), t=(0.0, -0.012 * etire, 0.0))
    pose.mettre("Tete", q=rx(tangage * 0.75 - 3.0 * etire))
    for s, x, retard in (("G", 1.0, 0.0), ("D", -1.0, 0.05)):
        # Avant : loin devant en l'air, puis sous le corps ; arrière : l'inverse.
        a = math.cos((u - retard - 0.36) * TOUR)
        b = math.cos((u - retard - 0.24) * TOUR)
        lave = 0.030 * max(math.sin((u - retard - 0.92) * TOUR), 0.0)
        lbar = 0.030 * max(math.sin((u - retard - 0.45) * TOUR), 0.0)
        pose.pied("AvPatte." + s, AV[s] + Vector((-0.006 * x, -0.020 - 0.085 * a, lave)), rx(-22.0 * a if a > 0 else -10.0 * a))
        pose.pied("ArPatte." + s, AR[s] + Vector((0.004 * x, -0.030 + 0.100 * b, lbar)), rx(48.0 * max(b, 0.0)))
    oreilles(pose, 16.0 + 8.0 * etire)
    queue(pose, base=26.0 + 10.0 * etire, bout=58.0, onde=9.0, phase=u * TOUR)
    return pose


# --- Manger, dormir -----------------------------------------------------------------------------------------------------

def mange(t):
    """Il mange : l'avant baissé, la tête près du sol, petits coups de mâchoire, yeux mi-clos ; il relève un peu la tête."""
    pose = Pose()
    bas = paliers(t, [(0.0, 1.0), (1.5, 1.0), (1.8, 0.45), (2.15, 0.45), (2.45, 1.0)], 2.5)
    mache = math.sin(t * 4.0 * TOUR)
    visage(pose, ouverture=0.55 + 0.35 * (1.0 - bas))
    respire(pose, t, 2.5)
    pose.mettre("Corps", t=(0.0, 0.0, -0.020), q=rx(9.0))
    pose.mettre("Poitrine", t=(0.0, -0.006, -0.020), q=rx(9.0))
    pose.mettre("Tete", t=(0.0, -0.010, -0.022 * bas), q=rx(11.0 * bas - 10.0 + 2.2 * mache))
    pose.mettre("Bouche", s=(1.0, 1.0, 1.0 + 0.45 * mache))
    pattes(pose, av=(0.016, -0.012, 0.0))
    oreilles(pose, 4.0, 5.0 + 3.0 * mache)
    queue(pose, base=30.0, bout=70.0, crochet=-20.0, onde=7.0, phase=t / 2.5 * TOUR, cote=8.0 * math.sin(t / 2.5 * TOUR))
    return pose


def dort(t):
    """Il dort en rond : la tête posée sur ses pattes, un peu penchée, la queue autour de lui, longue respiration."""
    pose = Pose()
    b = math.sin(t / 5.0 * 2.0 * TOUR)
    visage(pose, "dort")
    pose.mettre("Corps", t=(0.0, 0.0, -0.092 + 0.0015 * b), q=rz(-10.0))
    pose.mettre("Ventre", s=(1.0 + 0.022 * b, 1.0, 1.0 + 0.024 * b))
    pose.mettre("Poitrine", t=(0.0, 0.0, -0.010), q=rz(-10.0) @ rx(4.0))
    pose.mettre("Tete", t=(0.0, -0.014, -0.066 + 0.0015 * b), q=rz(-12.0) @ ry(12.0) @ rx(3.0))
    oreilles(pose, 9.0, 10.0)
    for s, x in (("G", 1.0), ("D", -1.0)):
        pose.pied("AvPatte." + s, (0.060 * x - 0.030, -0.150, 0.036), rz(-12.0))
        pose.pied("ArPatte." + s, (0.112 * x + 0.004, 0.045 - 0.012 * x, 0.038), rz(8.0 * x - 10.0), (0.5 * x, 1.0, 0.4))
    queue(pose, base=-26.0, bout=2.0, forme=0.5, cote=-48.0, bout_cote=-196.0)
    return pose


# --- Avec le joueur -----------------------------------------------------------------------------------------------------

def frotte(t):
    """Il se frotte contre le joueur : la joue, puis l'épaule, d'un côté puis de l'autre, yeux fermés, queue en point
    d'interrogation."""
    P = 2.0
    side = math.sin(t / P * TOUR)
    suit = math.sin(t / P * TOUR - 0.7)
    pose = Pose()
    visage(pose, "rire")
    pose.mettre("Corps", t=(0.022 * suit, 0.0, 0.0), q=ry(5.0 * suit) @ rz(-7.0 * suit))
    pose.mettre("Poitrine", t=(0.010 * side, 0.0, 0.0), q=rz(-7.0 * side) @ ry(4.0 * side))
    pose.mettre("Tete", t=(0.008 * side, -0.008, 0.004), q=ry(20.0 * side) @ rz(-13.0 * side) @ rx(-5.0))
    pattes(pose, av=(0.0, -0.004, 0.0))
    oreilles(pose, 10.0, 8.0)
    queue(pose, base=78.0, bout=96.0, crochet=-75.0, cote=-14.0 * suit, bout_cote=16.0 * side, onde=3.0, phase=t / P * TOUR)
    return pose


def sursaut(t):
    """Une tape : un petit bond sur place, grands yeux, oreilles en arrière, queue gonflée."""
    u = (t / 0.8) % 1.0
    saut = math.sin(u / 0.5 * math.pi) if u < 0.5 else 0.0
    tasse = coup(u, 0.5, 0.25)
    pose = Pose()
    visage(pose, ouverture=1.13)
    pose.mettre("Racine", t=(0.0, 0.03 * saut, 0.085 * saut))
    pose.mettre("Corps", t=(0.0, 0.004, -0.026 * tasse), q=rx(-7.0 * saut))
    pose.mettre("Tete", t=(0.0, 0.006, 0.0), q=rx(-3.0 + 6.0 * saut))
    pattes(pose, av=(0.018 + 0.016 * saut, -0.030 * saut, 0.0), ar=(0.014, 0.026 * saut, 0.0), pied_av=rx(-24.0 * saut), pied_ar=rx(24.0 * saut))
    oreilles(pose, 30.0, 14.0)
    queue(pose, base=62.0, bout=92.0, onde=3.0, phase=u * 2.0 * TOUR)
    pose.mettre("Queue1", s=(1.28, 1.0, 1.28))
    return pose


def feule(t):
    """Trop de tapes : le dos rond, sur la pointe des pattes, oreilles plaquées, petits crocs, il tremble. Fâché, pas
    effrayant."""
    pose = Pose()
    tremble = math.sin(t * 14.0 * TOUR) * 0.0022
    pousse = 0.5 + 0.5 * math.sin(t / 1.5 * TOUR)
    visage(pose, ouverture=0.60, bouche="crocs", ouvre=0.85 + 0.25 * pousse)
    pose.mettre("Racine", t=(tremble, 0.0, 0.0))
    pose.mettre("Corps", t=(0.0, 0.010, 0.030), q=rx(10.0))
    pose.mettre("Ventre", t=(0.0, 0.0, 0.026), s=(1.0, 1.0, 1.06 + 0.02 * pousse))
    pose.mettre("Poitrine", t=(0.0, 0.004, -0.004), q=rx(6.0))
    pose.mettre("Tete", t=(0.0, -0.006, -0.030), q=rx(-14.0 + 4.0 * pousse))
    pattes(pose, av=(0.006, 0.014, 0.0), ar=(0.004, -0.022, 0.012), pied_ar=rx(18.0))
    oreilles(pose, 26.0, 36.0)
    queue(pose, base=80.0, bout=100.0, crochet=30.0, onde=2.0, phase=t / 0.5 * TOUR)
    pose.mettre("Queue1", s=(1.35, 1.0, 1.35))
    return pose


def caresse_1(t):
    """Caressé, il se dandine : assis, il pousse sa tête contre la main, d'un côté puis de l'autre, et pétrit le sol."""
    P = 1.6
    side = math.sin(t / P * TOUR)
    pose = Pose()
    visage(pose, "rire")
    _assis(pose, 5.0 * side)
    respire(pose, t, 0.8, 0.8)
    pose.mettre("Tete", t=(0.006 * side, -0.004, 0.006 * abs(side)), q=rx(36.0) @ ry(15.0 * side) @ rz(8.0 * side))
    oreilles(pose, 9.0, 9.0)
    for s, x in (("G", 1.0), ("D", -1.0)):
        petrit = max(math.sin(t / P * TOUR * 2.0 + (0.0 if x > 0 else math.pi)), 0.0)
        pose.pied("AvPatte." + s, (0.048 * x, -0.052 - 0.010 * petrit, 0.040 + 0.026 * petrit), rx(22.0 * petrit))
    queue(pose, base=6.0, bout=34.0, cote=20.0, bout_cote=128.0 + 24.0 * side, onde=5.0, phase=t / P * TOUR)
    return pose


def caresse_2(t):
    """Caressé, il s'étire de tout son long : pattes de devant loin devant, l'arrière en l'air, un grand bâillement."""
    loin = paliers(t, [(0.0, 0.0), (0.2, 0.0), (0.85, 1.0), (1.95, 1.0), (2.55, 0.0)], 3.0)
    baille = paliers(t, [(0.0, 0.0), (0.95, 0.0), (1.2, 1.0), (1.65, 1.0), (1.9, 0.0)], 3.0)
    pose = Pose()
    visage(pose, "rire", bouche="ouverte" if baille > 0.05 else "fermee", ouvre=max(baille, 0.05) * 1.25)
    pose.mettre("Corps", t=(0.0, 0.020 * loin, -0.016 * loin), q=rx(17.0 * loin))
    pose.mettre("Poitrine", t=(0.0, -0.014 * loin, -0.022 * loin), q=rx(3.0 * loin))
    pose.mettre("Tete", t=(0.0, -0.012 * loin, 0.0), q=rx(-26.0 * loin - 8.0 * baille))
    pattes(pose, av=(0.004 * loin, -0.115 * loin, 0.0), ar=(0.006 * loin, 0.014 * loin, 0.0))
    oreilles(pose, 6.0 + 16.0 * baille, 6.0 + 8.0 * baille)
    queue(pose, base=62.0 + 12.0 * loin, bout=94.0, crochet=-45.0, onde=4.0, phase=t / 1.5 * TOUR)
    return pose


def _roule(pose, angle, t, force):
    """Couché sur le côté (angle : 0 à 100), le ventre offert, posé sur le sol ; la poitrine et la tête se redressent (la
    couronne ne touche pas le sol)."""
    a = math.radians(angle)
    pose.mettre("Racine", q=ry(angle))
    # Le corps (rayon 0,11 environ, au repos son centre à 0,18) reste posé sur le sol.
    centre = Vector((0.0, 0.0, 0.180))
    tourne = ry(angle).to_matrix() @ centre
    pose.mettre("Racine", t=(-tourne.x * 0.72, 0.0, 0.112 + 0.068 * math.cos(a) - tourne.z + 0.012 * math.sin(a) ** 2))
    pose.mettre("Poitrine", q=ry(-24.0 * force), t=(-0.010 * force, 0.0, 0.0))
    pose.mettre("Tete", q=ry(-34.0 * force), t=(-0.038 * force, 0.0, 0.0))


def caresse_3(t):
    """Caressé, il se laisse tomber sur le côté : le ventre offert, pattes repliées qui pédalent, puis il se redresse."""
    roule = paliers(t, [(0.0, 0.0), (0.2, 0.0), (0.85, 1.0), (2.25, 1.0), (2.85, 0.0)], 3.0)
    pose = Pose()
    visage(pose, "rire")
    balance = math.sin(t / 0.75 * TOUR) * roule
    _roule(pose, 98.0 * roule + 5.0 * balance, t, roule)
    pose.mettre("Corps", t=(0.0, 0.0, -0.060 * (1.0 - roule)))
    pose.mettre("Tete", t=(0.0, -0.006, 0.0), q=rx(8.0 * roule) @ rz(7.0 * balance))
    for s, x, phase in (("G", 1.0, 0.0), ("D", -1.0, 0.45)):
        k = math.sin(t / 0.75 * TOUR + phase * TOUR) * roule
        haut = 0.060 * (1.0 - roule)
        pose.pied("AvPatte." + s, AV[s] + Vector((-0.006 * x * roule, (-0.045 + 0.016 * k) * roule - 0.06 * (1.0 - roule), (0.052 + 0.010 * k) * roule)), rx(48.0 * roule))
        pose.pied("ArPatte." + s, AR[s] + Vector((0.016 * x, (-0.022 - 0.018 * k) * roule - 0.03 * (1.0 - roule), (0.040 - 0.008 * k) * roule)), rx(-30.0 * roule))
    oreilles(pose, 6.0, 12.0)
    queue(pose, base=-20.0 + 18.0 * roule, bout=8.0, forme=0.7, cote=20.0 * (1.0 - roule), bout_cote=70.0 * (1.0 - roule) + 26.0 * balance)
    return pose


def joue(t):
    """Il joue, tout content : tapi, l'arrière qui frétille ; il bondit, les deux pattes sur la balle ; il la tapote d'une
    patte, de l'autre ; il roule sur le côté en la serrant, se relève, la queue bien droite."""
    P = 3.2
    tapi = paliers(t, [(0.0, 0.6), (0.15, 1.0), (0.62, 1.0), (0.74, 0.0), (2.95, 0.0), (3.2, 0.6)], P)
    vol = coup(t, 0.68, 0.30)
    pris = paliers(t, [(0.0, 0.0), (0.70, 0.0), (0.92, 1.0), (1.05, 0.55), (1.72, 0.55), (1.80, 0.0)], P)
    roule = paliers(t, [(0.0, 0.0), (1.70, 0.0), (2.05, 1.0), (2.55, 1.0), (2.92, 0.0)], P)
    fretille = math.sin(t * 6.0 * TOUR) * (1.0 if t < 0.64 else 0.0) * tapi
    fier = coup(t, 2.72, 0.48)
    pose = Pose()
    if roule > 0.3:
        visage(pose, "rire", bouche="ouverte", ouvre=0.8)
    else:
        visage(pose, ouverture=1.10, bouche="ouverte" if 0.72 < t < 1.7 else "fermee", ouvre=0.75)
    serre = math.sin(t / 0.30 * TOUR) * roule
    _roule(pose, 96.0 * roule + 5.0 * serre, t, roule)
    pose.mettre("Racine", t=(0.0, -0.045 * paliers(t, [(0.0, 0.0), (0.68, 0.0), (0.98, 1.0), (2.6, 1.0), (3.1, 0.0)], P), 0.075 * vol))
    pose.mettre("Corps", t=(0.007 * fretille, 0.0, -0.018 * tapi - 0.012 * pris), q=rz(5.0 * fretille) @ rx(13.0 * tapi + 7.0 * pris - 10.0 * vol))
    pose.mettre("Poitrine", t=(0.0, -0.006 * tapi, -0.030 * tapi - 0.012 * pris), q=rx(3.0 * tapi))
    pose.mettre("Tete", t=(0.0, -0.004, 0.0), q=rx(-13.0 * tapi - 2.0 * pris + 10.0 * roule) @ ry(9.0 * math.sin(t / 0.64 * TOUR) * (1.0 if 1.0 < t < 1.7 else 0.0)))
    for s, x, quand in (("G", 1.0, 1.34), ("D", -1.0, 1.04)):
        tape = coup(t, quand, 0.30)
        av = Vector((-0.020 * x * pris, -0.070 * tapi - 0.075 * pris - 0.050 * vol, 0.040 * vol + 0.040 * pris * (1.0 - vol)))
        av += Vector((-0.010 * x, -0.030, 0.060)) * tape
        av += Vector((-0.022 * x, -0.060 + 0.010 * serre, 0.050)) * roule
        pose.pied("AvPatte." + s, AV[s] + av, rx(-26.0 * pris - 30.0 * tape + 60.0 * roule))
        pose.pied("ArPatte." + s, AR[s] + Vector((0.012 * x * tapi, 0.050 * vol + (-0.055 - 0.020 * serre) * roule, 0.012 * vol + 0.040 * roule)), rx(34.0 * vol - 30.0 * roule))
    oreilles(pose, -5.0 * (1.0 - roule), -3.0 + 14.0 * roule)
    haut = 1.0 - roule
    queue(pose, base=(38.0 * tapi + 74.0 * (1.0 - tapi)) * haut, bout=(72.0 * tapi + 98.0 * (1.0 - tapi)) * haut, crochet=-45.0 * haut,
          onde=9.0 + 4.0 * fier, phase=t / 0.64 * TOUR, cote=12.0 * fretille)
    return pose


def celeste(t):
    """Nekoshi céleste : assis bien droit, solennel, le bâton dans la patte droite : il le lève, frappe le sol d'un coup sec
    (à 1,25 s : le jeu fait l'aura et l'éclair), et le tient droit."""
    leve = paliers(t, [(0.0, 0.0), (0.5, 0.0), (1.0, 1.0), (1.15, 1.0), (1.25, 0.0), (1.6, 0.0)], 2.5)
    choc = coup(t, 1.25, 0.22)
    pose = Pose()
    visage(pose, ouverture=0.86)
    pose.mettre("Corps", t=(0.0, 0.015, -0.090 - 0.004 * choc), q=rx(-46.0 - 4.0 * leve))
    pose.mettre("Poitrine", q=rx(-5.0))
    respire(pose, t, 2.5)
    pose.mettre("Tete", t=(0.0, 0.0, 0.004 * leve), q=rx(50.0 - 2.0 * leve + 5.0 * choc))
    oreilles(pose, -3.0, -3.0)
    pose.pied("AvPatte.G", (0.046, -0.052, 0.040))
    pose.pied("AvPatte.D", (-0.112, -0.104 - 0.012 * leve, BATON_PRISE + 0.085 * leve))
    for s, x in (("G", 1.0), ("D", -1.0)):
        pose.pied("ArPatte." + s, (0.118 * x, 0.075, 0.036), rz(14.0 * x))
    queue(pose, base=30.0, bout=88.0, crochet=-30.0, cote=22.0, bout_cote=8.0, onde=4.0, phase=t / 2.5 * TOUR)
    return pose


ANIMATIONS = [("couche", 6.0, couche), ("assis", 4.0, assis), ("debout", 4.0, debout), ("marche", 0.6, marche), ("trot", 0.45, trot),
              ("mange", 2.5, mange), ("dort", 5.0, dort), ("frotte", 2.0, frotte), ("sursaut", 0.8, sursaut), ("feule", 1.5, feule),
              ("caresse_1", 1.6, caresse_1), ("caresse_2", 3.0, caresse_2), ("caresse_3", 3.0, caresse_3), ("joue", 3.2, joue),
              ("celeste", 2.5, celeste)]
