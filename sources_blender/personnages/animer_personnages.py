# OrbMeka 0.0.8.59 (lot X2, demandes de l'utilisateur ; issues « Animations des bras de son personnage », « Animations des
# jambes », « Animations : prendre et ranger un objet ») : les animations des personnages humains, préparées dans Blender
# sur le squelette des personnages (equiper_personnages.py : Bassin, Dos, Poitrine, Cou, Tete ; Epaule, Bras, AvantBras,
# Main ; Cuisse, Jambe, Pied ; .G : gauche du personnage, à +X).
# Chaque animation (« clip ») est décrite ici os par os : pour chaque instant, la rotation de chaque os par rapport à son
# parent, exprimée dans les axes du personnage (X : vers sa gauche, Y : vers son dos, Z : vers le haut) ; et pour le
# bassin, son déplacement (se baisser, rebond de la course). Les gestes de la main sont faits par le bras gauche (règle de
# 0.0.8.57 : la main gauche prend l'objet choisi) ; le jeu les retourne pour le bras droit si besoin.
# Le script peut poser le squelette d'un personnage (aperçu : poser_clip, images rendues), et écrit les clips pour le jeu
# dans scripts/player/character_animations.gd (données seules, lues par character_rig.gd), en axes du jeu (Godot : Y vers le
# haut) : rotation (x, y, z, w) de Blender → (x, z, -y, w) ; déplacement (x, y, z) → (x, z, -y).
# Lancer dans Blender : exec(open(r"<dossier du jeu>/sources_blender/personnages/animer_personnages.py").read())
# Variables : ORBMEKA_SANS_EXPORT=1 (ne rien écrire). Scène d'aperçu : OrbMeka_Animations.
# 0.0.8.67 (demande de l'utilisateur : des gestes plus réalistes et plus lisibles, avant les sons) : les coups d'outils
# (hache, pioche, creuser et casser à la main) en trois temps : l'élan (jusqu'à « arme » : l'outil levé, prêt), la frappe
# (rapide, jusqu'à l'impact) et le retour. Chaque clip note le moment exact de son impact (« impacts », part de sa
# durée) : les sons s'y caleront. Un deuxième clip « <nom>_relance » va de l'impact à l'outil relevé, pour enchaîner
# les coups sans repasser par le repos. Les mêmes gestes vus à la première personne (la main du jeu devant la caméra)
# sont écrits ici aussi (PREMIERE), avec les mêmes durées et les mêmes moments.
import math, os, sys
# 0.0.8.74 : avec Blender (aperçus) ou sans (py -I sources_blender/personnages/animer_personnages.py : écrit le fichier
# du jeu, sans aperçu) : mêmes calculs, même résultat.
try:
    import bpy
    from mathutils import Matrix, Quaternion, Vector
except ImportError:
    bpy = None
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from mathutils_secours import Matrix, Quaternion, Vector

GAME = os.environ.get("ORBMEKA_GAME", r"C:\Users\Dev\Desktop\Godot\orb-meka")
FOLDER = os.path.join(GAME, "assets", "characters")
OUTPUT = os.path.join(GAME, "scripts", "player", "character_animations.gd")
SCENE = "OrbMeka_Animations"
REFERENCE = "boy14"
FPS = 30
# Hanche → cheville du personnage de référence (boy14), en mètres : le jeu met les déplacements du bassin à l'échelle de
# chaque personnage (un enfant de 9 ans se baisse moins bas).
THIGH = 0.303
SHIN = 0.302
LEG = THIGH + SHIN
AXES = {"x": Vector((1.0, 0.0, 0.0)), "y": Vector((0.0, 1.0, 0.0)), "z": Vector((0.0, 0.0, 1.0))}


def q(axis, degrees):
    return Quaternion(AXES[axis], math.radians(degrees))


def membre(cote, avant=0.0, ecart=0.0):
    """Bras ou cuisse qui pend : « avant » degrés vers l'avant (-Y), puis « ecart » degrés vers l'extérieur."""
    sign = -1.0 if cote == "G" else 1.0
    return q("y", sign * ecart) @ q("x", -avant)


def coude(pli):
    """Avant-bras : plié vers l'avant de « pli » degrés."""
    return q("x", -pli)


def genou(pli):
    """Jambe : la jambe plie vers l'arrière de « pli » degrés."""
    return q("x", pli)


def cheville(angle):
    """Pied : pointe vers le bas (angle positif) ou vers le haut (négatif)."""
    return q("x", angle)


def buste(avant=0.0, cote_gauche=0.0, tourne=0.0):
    """Os du dos, du cou, de la tête : penché en avant, penché vers sa gauche, tourné vers sa gauche."""
    return q("z", tourne) @ q("y", cote_gauche) @ q("x", avant)


def poignet(plie=0.0):
    return q("x", -plie)


def smoothstep(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3.0 - 2.0 * t)


def descente(avant):
    """Hauteur perdue par le bassin quand la cuisse va de « avant » degrés vers l'avant et le genou plie du double (le
    pied reste sous la hanche)."""
    return THIGH * (1.0 - math.cos(math.radians(avant))) + SHIN * (1.0 - math.cos(math.radians(avant)))


def jambe(pose, cote, cuisse, pli, pied=None, ecart=0.0):
    pose["Cuisse." + cote] = membre(cote, cuisse, ecart)
    pose["Jambe." + cote] = genou(pli)
    # Pied à plat par défaut : il compense la cuisse et le genou.
    pose["Pied." + cote] = cheville(cuisse - pli if pied is None else pied)


def bras(pose, cote, avant, ecart=0.0, pli=0.0, main=0.0):
    pose["Bras." + cote] = membre(cote, avant, ecart)
    pose["AvantBras." + cote] = coude(pli)
    if main:
        pose["Main." + cote] = poignet(main)


# --- Les clips : chacun rend (pose, déplacement du bassin) pour un instant u de 0 à 1 ---

def repos(u):
    """Debout, immobile : il respire (le buste monte un peu), la tête bouge à peine, les bras se balancent à peine."""
    w = 2.0 * math.pi * u
    pose = {}
    pose["Dos"] = buste(-0.6 * math.sin(w))
    pose["Poitrine"] = buste(1.2 * math.sin(w))
    pose["Tete"] = buste(1.5 * math.sin(w + 1.0), 0.0, 2.0 * math.sin(w * 0.5))
    for cote in ("G", "D"):
        bras(pose, cote, 1.5 * math.sin(w + 0.5), 1.5 + math.sin(w), 6.0)
    return pose, Vector((0.0, 0.0, 0.002 * math.sin(w)))


def marche(u):
    """Un pas de chaque jambe (u : 0 à 1) : la jambe qui avance plie le genou, le pied se pose à plat ; les bras se
    balancent à l'opposé ; le bassin tourne un peu, le buste à l'inverse ; le corps est plus haut quand une jambe passe
    sous lui."""
    phi = 2.0 * math.pi * u
    s = math.sin(phi)
    c = math.cos(phi)
    pose = {}
    for cote, sign in (("G", 1.0), ("D", -1.0)):
        devant = sign * s
        avance = sign * c
        cuisse = 24.0 * devant
        pli = 5.0 + 40.0 * max(0.0, avance) ** 1.5 + 8.0 * max(0.0, -devant)
        pied = 0.7 * (cuisse - pli) + 12.0 * max(0.0, -devant) * max(0.0, -avance)
        jambe(pose, cote, cuisse, pli, pied, 1.5)
        bras(pose, cote, -17.0 * devant, 3.0, 12.0 + 10.0 * max(0.0, -devant))
    pose["Bassin"] = buste(2.0, 0.0, -6.0 * s)
    pose["Dos"] = buste(1.0, 0.0, 3.0 * s)
    pose["Poitrine"] = buste(0.0, 0.0, 5.0 * s)
    pose["Tete"] = buste(-1.0, 0.0, -2.0 * s)
    return pose, Vector((0.0, 0.0, 0.012 * math.cos(2.0 * phi) - 0.006))


def course(u):
    """Courir : genoux plus hauts (la jambe qui revient se plie fort), bras pliés qui battent, buste penché en avant, plus
    de rebond."""
    phi = 2.0 * math.pi * u
    s = math.sin(phi)
    c = math.cos(phi)
    pose = {}
    for cote, sign in (("G", 1.0), ("D", -1.0)):
        devant = sign * s
        avance = sign * c
        cuisse = 6.0 + 40.0 * devant
        pli = 18.0 + 85.0 * max(0.0, avance) ** 1.2 + 10.0 * max(0.0, -devant)
        pied = 0.6 * (cuisse - pli) + 18.0 * max(0.0, -devant)
        jambe(pose, cote, cuisse, pli, pied, 2.0)
        bras(pose, cote, -34.0 * devant + 6.0, 8.0, 85.0 + 12.0 * devant, 5.0)
    pose["Bassin"] = buste(4.0, 0.0, -8.0 * s)
    pose["Dos"] = buste(8.0, 0.0, 4.0 * s)
    pose["Poitrine"] = buste(3.0, 0.0, 8.0 * s)
    pose["Cou"] = buste(-6.0)
    pose["Tete"] = buste(-6.0, 0.0, -3.0 * s)
    return pose, Vector((0.0, 0.0, 0.035 * math.cos(2.0 * phi) - 0.03))


CROUCH = 60.0


def baisse(u):
    """Se baisser : les genoux plient (le pied reste à plat sous la hanche), le bassin descend, le buste se penche un
    peu en avant, les bras pendent devant les genoux."""
    pose = {}
    for cote in ("G", "D"):
        jambe(pose, cote, CROUCH, 2.0 * CROUCH, None, 6.0)
        bras(pose, cote, 20.0, 4.0, 30.0)
    pose["Dos"] = buste(16.0)
    pose["Poitrine"] = buste(6.0)
    pose["Cou"] = buste(-8.0)
    pose["Tete"] = buste(-10.0)
    return pose, Vector((0.0, 0.0, -descente(CROUCH)))


def enjambe(u):
    """Enjamber un petit obstacle (jambe gauche d'abord) : la cuisse monte haut, le genou plie, puis le pied se pose ;
    l'autre jambe plie un peu ; les bras font contrepoids."""
    c = math.sin(math.pi * u)
    pose = {}
    jambe(pose, "G", 72.0 * c, 105.0 * c ** 0.8, -18.0 * c)
    jambe(pose, "D", -8.0 * c, 16.0 * c, None)
    bras(pose, "G", -16.0 * c, 4.0, 15.0)
    bras(pose, "D", 22.0 * c, 4.0, 20.0)
    pose["Dos"] = buste(6.0 * c)
    return pose, Vector((0.0, 0.0, 0.03 * c))


def frapper(u):
    """Creuser, casser, frapper (bras gauche) : le bras monte haut derrière la tête, puis s'abat devant."""
    up = math.sin(min(u / 0.4, 1.0) * math.pi * 0.5) * (1.0 - smoothstep(0.4, 1.0, u))
    down = smoothstep(0.35, 0.65, u) * (1.0 - smoothstep(0.7, 1.0, u))
    pose = {}
    bras(pose, "G", 150.0 * up + 42.0 * down, 12.0 * up, 30.0 * up + 18.0 * down, 15.0 * down)
    pose["Poitrine"] = buste(-4.0 * up + 10.0 * down, 0.0, 10.0 * up - 6.0 * down)
    pose["Dos"] = buste(6.0 * down)
    return pose, Vector()


def poser(u):
    """Poser (bras gauche) : le bras se tend vers le sol devant, la main s'ouvre."""
    c = math.sin(math.pi * u)
    pose = {}
    bras(pose, "G", 70.0 * c, 6.0 * c, 18.0 * c, 20.0 * c)
    pose["Dos"] = buste(10.0 * c)
    pose["Poitrine"] = buste(5.0 * c, 0.0, -5.0 * c)
    return pose, Vector()


def ramasser(u):
    """Ramasser (bras gauche) : il se penche, plie un peu les genoux, la main va au sol, puis il se redresse."""
    c = math.sin(math.pi * u)
    pose = {}
    for cote in ("G", "D"):
        jambe(pose, cote, 24.0 * c, 48.0 * c, None, 3.0)
    bras(pose, "G", 62.0 * c, 4.0 * c, 8.0 * c, 10.0 * c)
    bras(pose, "D", 10.0 * c, 4.0, 10.0)
    pose["Dos"] = buste(26.0 * c)
    pose["Poitrine"] = buste(12.0 * c, 0.0, -4.0 * c)
    pose["Cou"] = buste(-8.0 * c)
    return pose, Vector((0.0, 0.0, -descente(24.0 * c)))


def manger(u):
    """Manger (bras gauche) : la main monte à la bouche, y reste, puis redescend."""
    c = smoothstep(0.0, 0.3, u) * (1.0 - smoothstep(0.72, 1.0, u))
    pose = {}
    bras(pose, "G", 32.0 * c, -22.0 * c, 128.0 * c, -20.0 * c)
    pose["Cou"] = buste(3.0 * c)
    pose["Tete"] = buste(6.0 * c)
    return pose, Vector()


def prendre_poche(u):
    """Prendre (ou ranger) dans une poche, à la hanche gauche : la main descend sur le côté, puis revient."""
    c = math.sin(math.pi * u)
    pose = {}
    bras(pose, "G", -10.0 * c, 10.0 * c, 22.0 * c, 15.0 * c)
    pose["Dos"] = buste(0.0, 4.0 * c)
    return pose, Vector()


def prendre_sac(u):
    """Prendre (ou ranger) dans le sac porté à la hanche gauche, un peu en arrière : l'épaule gauche recule."""
    c = math.sin(math.pi * u)
    pose = {}
    bras(pose, "G", -32.0 * c, 14.0 * c, 30.0 * c, 10.0 * c)
    pose["Dos"] = buste(0.0, 3.0 * c)
    pose["Poitrine"] = buste(0.0, 0.0, 12.0 * c)
    return pose, Vector()


def prendre_main(u):
    """Prendre (ou rendre) l'objet de la main droite : les deux mains se rejoignent devant soi."""
    c = math.sin(math.pi * u)
    pose = {}
    bras(pose, "G", 38.0 * c, -28.0 * c, 75.0 * c)
    bras(pose, "D", 30.0 * c, -22.0 * c, 70.0 * c)
    pose["Poitrine"] = buste(3.0 * c, 0.0, -4.0 * c)
    return pose, Vector()


def tenir(u):
    """Tenir un objet d'une main (bras gauche) : l'avant-bras levé devant."""
    pose = {}
    bras(pose, "G", 12.0, 4.0, 52.0, -8.0)
    return pose, Vector()


def tenir_deux(u):
    """Porter à deux mains : les deux avant-bras levés, les mains qui se rapprochent devant."""
    pose = {}
    for cote in ("G", "D"):
        bras(pose, cote, 22.0, -14.0, 70.0, -10.0)
    pose["Dos"] = buste(-3.0)
    return pose, Vector()


def _regarde_mains(pose):
    pose["Dos"] = buste(6.0)
    pose["Cou"] = buste(8.0)
    pose["Tete"] = buste(10.0)


def _coup_court(u):
    """Un petit coup en boucle : la main se lève en douceur, s'abat vite (le choc à 0,78), puis repart."""
    return smoothstep(0.0, 0.55, u) * (1.0 - smoothstep(0.62, 0.78, u))


def tailler(u):
    """Tailler (0.0.8.75 : ce qu'on fabrique est dans la main gauche) : la main gauche tient la pierre devant la
    poitrine, la main droite se lève puis frappe dessus avec le percuteur."""
    v = _coup_court(u)
    pose = {}
    bras(pose, "G", 34.0, -26.0, 88.0)
    bras(pose, "D", 30.0 + 34.0 * v, -18.0, 75.0 + 42.0 * v, 10.0 * v)
    _regarde_mains(pose)
    return pose, Vector()


def fendre(u):
    """Fendre : la main gauche tient le bâton, la main droite lève l'éclat puis l'enfonce d'un petit coup."""
    v = _coup_court(u)
    pose = {}
    bras(pose, "G", 36.0, -16.0, 82.0)
    bras(pose, "D", 34.0 + 16.0 * v, -20.0, 80.0 + 26.0 * v, 8.0 * v)
    _regarde_mains(pose)
    return pose, Vector()


def ecorcer(u):
    """Écorcer (0.0.8.75 : son propre geste) : la main gauche tient le bois, la main droite pose l'éclat loin devant,
    puis tire vers soi (l'écorce part, à 0,3), et se relève pour y retourner."""
    loin = smoothstep(0.0, 0.25, u) if u < 0.3 else 1.0 - smoothstep(0.3, 0.75, u)
    leve = 1.0 - smoothstep(0.2, 0.3, u) if u < 0.5 else smoothstep(0.75, 0.9, u)
    pose = {}
    bras(pose, "G", 36.0, -16.0, 82.0)
    bras(pose, "D", 30.0 + 24.0 * loin + 6.0 * leve, -22.0, 96.0 - 44.0 * loin, 6.0 * leve)
    pose["Poitrine"] = buste(2.0 * loin, 0.0, 5.0 * loin)
    _regarde_mains(pose)
    return pose, Vector()


def ficeler(u):
    """Ficeler, assembler : la main gauche tient l'outil, la main droite tourne autour."""
    w = 2.0 * math.pi * u
    pose = {}
    bras(pose, "G", 34.0, -22.0, 84.0)
    serre = smoothstep(0.8, 0.92, u) * (1.0 - smoothstep(0.92, 1.0, u))
    bras(pose, "D", 38.0 + 10.0 * math.cos(w), -22.0 + 10.0 * math.sin(w) + 8.0 * serre, 80.0 + 6.0 * math.sin(w) - 10.0 * serre)
    _regarde_mains(pose)
    return pose, Vector()


def tresser(u):
    """Tresser : les deux mains devant, l'une roule contre l'autre."""
    w = 2.0 * math.pi * u
    pose = {}
    bras(pose, "G", 32.0, -20.0, 82.0 + 8.0 * math.sin(w), 12.0 * math.sin(w))
    bras(pose, "D", 32.0, -20.0, 82.0 - 8.0 * math.sin(w), -12.0 * math.sin(w))
    _regarde_mains(pose)
    return pose, Vector()


def nouer(u):
    """Nouer, monter, défaire : les mains se rejoignent (le nœud se fait), puis tirent d'un coup chacune de son côté
    pour le serrer (à 0,7), et reviennent."""
    pres = smoothstep(0.0, 0.45, u) * (1.0 - smoothstep(0.55, 0.7, u))
    tire = smoothstep(0.55, 0.7, u) * (1.0 - smoothstep(0.75, 1.0, u))
    pose = {}
    for cote in ("G", "D"):
        bras(pose, cote, 34.0 + 4.0 * pres, -16.0 - 12.0 * pres + 14.0 * tire, 76.0 + 8.0 * pres - 10.0 * tire)
    _regarde_mains(pose)
    return pose, Vector()


# --- 0.0.8.67 : coups d'outils (hache, pioche) et coups de la main (creuser, casser) ---------------------------------
# Un coup se décrit par quatre états : « repos » (la pose d'avant), « arme » (l'outil levé, prêt à frapper), « impact »
# (l'outil touche) et « recul » (le petit rebond juste après). Entre eux : l'élan (repos → arme, en douceur), la frappe
# (arme → impact, de plus en plus vite : la vitesse est la plus grande au moment du choc), puis le retour (impact →
# recul → repos) ou la relance (impact → recul → arme) quand un autre coup suit.
# Les mains sont placées par leur but (où est le manche, où va le poignet), pas par des angles : les deux mains serrent
# vraiment le même manche. Pour cela, quelques mesures du personnage de référence.

# Têtes des os de boy14 au repos, dans les axes du personnage (m), origine au sol entre les pieds ; côté gauche (le côté
# droit : x opposé).
OS_REPOS = {
    "Bassin": Vector((0.0, 0.0, 0.687)), "Dos": Vector((0.0, 0.0, 0.821)), "Poitrine": Vector((0.0, 0.0, 1.008)),
    "Epaule": Vector((0.040, 0.0, 1.115)), "Bras": Vector((0.170, 0.0, 1.115)), "AvantBras": Vector((0.209, 0.0, 0.863)),
    "Main": Vector((0.229, -0.020, 0.745)),
}
# Repère de l'os de la main dans le jeu (colonnes : x vers la gauche du personnage, y vers le bout des doigts, z vers le
# dos de la main), et l'outil qu'elle tient (player.gd, _place_in_hand) : le bout du manche (« pied ») et sa base
# (colonnes : tranchant, manche, côté), dans les axes du personnage au repos.
MAIN_JEU = Matrix(((1.0, 0.0, 0.0), (0.0, 0.0, 1.0), (0.0, -1.0, 0.0)))
OUTIL_PIED = MAIN_JEU @ Vector((0.0, 0.05, 0.26))
OUTIL_BASE = {cote: MAIN_JEU @ (Matrix.Rotation(angle, 3, "Y") @ Matrix.Rotation(-math.pi * 0.5 - 0.14, 3, "X")) for cote, angle in (("G", -0.3), ("D", 0.3))}
# La main qui tient l'outil serre le manche à PRISE m de son pied ; l'autre main (coup à deux mains) plus bas, à AUTRE_PRISE.
PRISE = 0.275
AUTRE_PRISE = 0.10
DIRECTIONS = ("manche", "tranchant")


def os_repos(nom, cote="G"):
    place = OS_REPOS[nom].copy()
    if cote == "D":
        place.x = -place.x
    return place


def doux(t):
    return t * t * (3.0 - 2.0 * t)


def vite(t):
    """La frappe : lente au départ, la plus rapide à la fin (le choc)."""
    return t ** 2.4


def frein(t):
    return 1.0 - (1.0 - t) * (1.0 - t)


def melange(a, b, t):
    """Entre deux états (nombres et vecteurs) ; les directions (manche, tranchant) tournent de l'une à l'autre."""
    made = {}
    for key in a:
        x, y = a[key], b[key]
        if isinstance(x, Vector):
            made[key] = x.slerp(y, t, x.lerp(y, t)) if key in DIRECTIONS else x.lerp(y, t)
        else:
            made[key] = x + (y - x) * t
    return made


def epaule(pose, racine, cote):
    """Pour la pose du buste : la rotation (axes du personnage) et la place de l'articulation de l'épaule."""
    turn = pose.get("Bassin", Quaternion()).copy()
    place = os_repos("Bassin") + racine
    place = place + turn @ (os_repos("Dos") - os_repos("Bassin"))
    turn = turn @ pose.get("Dos", Quaternion())
    place = place + turn @ (os_repos("Poitrine") - os_repos("Dos"))
    turn = turn @ pose.get("Poitrine", Quaternion())
    place = place + turn @ (os_repos("Epaule", cote) - os_repos("Poitrine"))
    turn = turn @ pose.get("Epaule." + cote, Quaternion())
    place = place + turn @ (os_repos("Bras", cote) - os_repos("Epaule", cote))
    return turn, place


def bras_vers(pose, racine, cote, poignet, coude=None):
    """Plie le bras pour que le poignet arrive à « poignet » (axes du personnage) ; « coude » : vers où pointe le coude.
    Rend la rotation de l'avant-bras et la place réelle du poignet (trop loin : le bras se tend vers lui)."""
    turn, shoulder = epaule(pose, racine, cote)
    upper = os_repos("AvantBras", cote) - os_repos("Bras", cote)
    lower = os_repos("Main", cote) - os_repos("AvantBras", cote)
    first, second = upper.length, lower.length
    toward = poignet - shoulder
    distance = max(abs(first - second) + 0.005, min(toward.length, first + second - 0.002))
    aim = toward.normalized()
    along = (first * first - second * second + distance * distance) / (2.0 * distance)
    out = math.sqrt(max(first * first - along * along, 0.0))
    sign = 1.0 if cote == "G" else -1.0
    pole = Vector(coude) if coude is not None else Vector((0.6 * sign, 0.35, -0.7))
    pole = pole - aim * pole.dot(aim)
    pole = pole.normalized() if pole.length > 1e-5 else Vector((sign, 0.0, 0.0))
    elbow = shoulder + aim * along + pole * out
    wrist = shoulder + aim * distance
    # Le bras tourne d'abord vers l'avant et le dehors, puis de là vers son but : jamais de demi-tour d'un coup (un bras
    # levé tout droit est à l'opposé du bras qui pend ; le chemin le plus court hésiterait entre deux côtés). L'opposé
    # de ce départ (vers le dedans, l'arrière et le haut) est une direction que le coude ne prend jamais.
    forward = Vector((0.5 * sign, -0.7, -0.5)).normalized()
    upper_turn = forward.rotation_difference(turn.inverted() @ (elbow - shoulder)) @ upper.rotation_difference(forward)
    arm = turn @ upper_turn
    lower_turn = lower.rotation_difference(arm.inverted() @ (wrist - elbow))
    pose["Bras." + cote] = upper_turn
    pose["AvantBras." + cote] = lower_turn
    return arm @ lower_turn, wrist


def tenir_manche(pose, racine, cote, pied, manche, tranchant, ou=PRISE, coude=None):
    """La main « cote » serre le manche d'un outil : « pied » (le bout du manche), « manche » et « tranchant » (ses
    directions), « ou » : à quelle distance du pied. Rend la place réelle du pied (si c'est elle qui porte l'outil)."""
    handle = manche.normalized()
    edge = (tranchant - handle * tranchant.dot(handle)).normalized()
    base = Matrix((edge, handle, edge.cross(handle))).transposed()
    hand = (base @ OUTIL_BASE[cote].inverted()).to_quaternion()
    forearm, wrist = bras_vers(pose, racine, cote, pied + handle * (ou - PRISE) - hand @ OUTIL_PIED, coude)
    pose["Main." + cote] = forearm.inverted() @ hand
    return wrist + hand @ OUTIL_PIED - handle * (ou - PRISE)


def outil_dans(pose, racine, cote):
    """Où est l'outil tenu par la main « cote » dans cette pose : (pied, manche, tranchant)."""
    turn, shoulder = epaule(pose, racine, cote)
    arm = turn @ pose.get("Bras." + cote, Quaternion())
    elbow = shoulder + arm @ (os_repos("AvantBras", cote) - os_repos("Bras", cote))
    forearm = arm @ pose.get("AvantBras." + cote, Quaternion())
    wrist = elbow + forearm @ (os_repos("Main", cote) - os_repos("AvantBras", cote))
    hand = forearm @ pose.get("Main." + cote, Quaternion())
    base = hand.to_matrix() @ OUTIL_BASE[cote]
    return wrist + hand @ OUTIL_PIED, base.col[1].copy(), base.col[0].copy()


def poignet_dans(pose, racine, cote):
    turn, shoulder = epaule(pose, racine, cote)
    arm = turn @ pose.get("Bras." + cote, Quaternion())
    elbow = shoulder + arm @ (os_repos("AvantBras", cote) - os_repos("Bras", cote))
    forearm = arm @ pose.get("AvantBras." + cote, Quaternion())
    return elbow + forearm @ (os_repos("Main", cote) - os_repos("AvantBras", cote))


def _buste_etat(pose, e):
    """Le buste, la tête (elle regarde toujours devant) et les jambes d'un état ; rend le déplacement du bassin."""
    knees = e["genoux"]
    for cote in ("G", "D"):
        jambe(pose, cote, knees, 2.0 * knees, None, 2.0)
    pose["Bassin"] = buste(0.0, 0.0, e["bassin"])
    pose["Dos"] = buste(e["dos_a"], 0.0, e["dos_t"])
    pose["Poitrine"] = buste(e["poi_a"], 0.0, e["poi_t"])
    turned = e["bassin"] + e["dos_t"] + e["poi_t"]
    leaned = e["dos_a"] + e["poi_a"]
    pose["Cou"] = buste(-0.3 * leaned, 0.0, -0.4 * turned)
    pose["Tete"] = buste(-0.25 * leaned, 0.0, -0.4 * turned)
    return Vector((0.0, 0.0, -descente(knees)))


def _bras_libre(cote):
    free = {}
    bras(free, cote, 0.0, 1.5, 6.0)
    return free


def corps_outil(e):
    """La pose du corps pour un état d'outil : la main gauche porte l'outil, la droite vient serrer le manche plus bas
    (« autre » : 0 elle pend, 1 elle serre)."""
    pose = {}
    racine = _buste_etat(pose, e)
    pied = tenir_manche(pose, racine, "G", e["pied"], e["manche"], e["tranchant"])
    grip = dict(pose)
    # La main droite prend le manche par l'autre côté (tranchant opposé) : son poignet plie peu, et ne se retourne pas
    # d'un coup quand elle le lâche.
    tenir_manche(grip, racine, "D", pied, e["manche"], -e["tranchant"], AUTRE_PRISE)
    free = _bras_libre("D")
    for bone in ("Bras.D", "AvantBras.D", "Main.D"):
        pose[bone] = free.get(bone, Quaternion()).slerp(grip[bone], max(0.0, min(1.0, e["autre"])))
    return pose, racine


def corps_main(e):
    """La pose du corps pour un état de la main nue : le poignet gauche va à « poignet », la main plie de « main »
    degrés ; l'autre main fait le même geste en miroir (« autre » : 0 elle pend, 1 elle suit)."""
    pose = {}
    racine = _buste_etat(pose, e)
    forearm, _ = bras_vers(pose, racine, "G", e["poignet"])
    pose["Main.G"] = poignet(e["main"])
    mirror = dict(pose)
    target = e["poignet"].copy()
    target.x = -target.x
    bras_vers(mirror, racine, "D", target)
    mirror["Main.D"] = poignet(e["main"])
    free = _bras_libre("D")
    for bone in ("Bras.D", "AvantBras.D", "Main.D"):
        pose[bone] = free.get(bone, Quaternion()).slerp(mirror[bone], max(0.0, min(1.0, e["autre"])))
    return pose, racine


CORPS_DROIT = {"bassin": 0.0, "dos_a": 0.0, "dos_t": 0.0, "poi_a": 0.0, "poi_t": 0.0, "genoux": 0.0, "autre": 0.0}


def etat_outil(prise, manche, vers, **corps):
    """Un état d'outil : « prise » (là où la main gauche serre le manche), « manche » (du pied vers la tête de
    l'outil), « vers » (où va le tranchant), puis le corps (degrés) et « autre » (la main droite sur le manche)."""
    handle = Vector(manche).normalized()
    made = dict(CORPS_DROIT)
    made.update(corps)
    made["pied"] = Vector(prise) - handle * PRISE
    made["manche"] = handle
    made["tranchant"] = (Vector(vers) - handle * Vector(vers).dot(handle)).normalized()
    return made


def etat_main(poignet_vers, main=0.0, **corps):
    made = dict(CORPS_DROIT)
    made.update(corps)
    made["poignet"] = Vector(poignet_vers)
    made["main"] = main
    return made


def _repos_outil():
    """L'outil tenu au repos (la pose « tenir » : l'avant-bras gauche levé devant)."""
    pose = {}
    bras(pose, "G", 12.0, 4.0, 52.0, -8.0)
    pied, manche, tranchant = outil_dans(pose, Vector(), "G")
    made = dict(CORPS_DROIT)
    made.update({"pied": pied, "manche": manche.normalized(), "tranchant": tranchant.normalized()})
    return made


def _repos_main():
    pose = _bras_libre("G")
    made = dict(CORPS_DROIT)
    made.update({"poignet": poignet_dans(pose, Vector(), "G"), "main": 0.0})
    return made


# Coup de hache (à deux mains) : la hache monte au-dessus de l'épaule gauche, le buste se tourne et se redresse ; elle
# s'abat en biais devant soi, le buste se penche et se retourne, les genoux plient ; le tranchant mord, petit rebond.
HACHE = {
    "repos": _repos_outil(),
    "arme": etat_outil((0.19, -0.12, 1.33), (0.38, 0.45, 0.80), (-0.2, -0.8, 0.5), bassin=4.0, dos_a=-3.0, dos_t=8.0, poi_a=-3.0, poi_t=10.0, genoux=4.0, autre=1.0),
    "impact": etat_outil((0.02, -0.44, 0.98), (-0.25, -0.94, -0.20), (-0.1, -0.25, -1.0), bassin=-3.0, dos_a=13.0, dos_t=-5.0, poi_a=8.0, poi_t=-8.0, genoux=18.0, autre=1.0),
    "recul": etat_outil((0.03, -0.41, 1.00), (-0.24, -0.95, -0.08), (-0.1, -0.2, -1.0), bassin=-2.0, dos_a=11.0, dos_t=-4.0, poi_a=7.0, poi_t=-6.0, genoux=15.0, autre=1.0),
}
# Coup de pioche (à deux mains) : elle monte droit au-dessus de la tête, le dos se cambre ; elle s'abat devant soi vers
# le sol, le buste plonge, les genoux plient davantage.
PIOCHE = {
    "repos": _repos_outil(),
    "arme": etat_outil((0.06, -0.10, 1.40), (0.05, 0.55, 0.83), (0.0, -0.8, 0.6), dos_a=-5.0, poi_a=-4.0, genoux=3.0, autre=1.0),
    "impact": etat_outil((0.02, -0.40, 0.90), (-0.05, -0.80, -0.60), (0.0, -0.5, -0.85), dos_a=20.0, poi_a=10.0, genoux=18.0, autre=1.0),
    "recul": etat_outil((0.02, -0.38, 0.93), (-0.05, -0.85, -0.50), (0.0, -0.5, -0.85), dos_a=18.0, poi_a=9.0, genoux=16.0, autre=1.0),
}
# Creuser à la main : la main gauche se lève, plonge dans le sol devant soi (le buste se penche, les genoux plient),
# puis ramène vers soi en grattant.
CREUSER = {
    "repos": _repos_main(),
    "arme": etat_main((0.20, -0.22, 0.98), -25.0, dos_a=8.0, genoux=12.0),
    "impact": etat_main((0.15, -0.46, 0.64), 10.0, dos_a=26.0, poi_a=12.0, poi_t=-6.0, genoux=34.0),
    "recul": etat_main((0.17, -0.30, 0.66), 45.0, dos_a=24.0, poi_a=10.0, poi_t=-3.0, genoux=32.0),
}
# Casser du bois à la main (à deux mains) : les mains montent le saisir devant soi, puis tirent d'un coup sec vers le
# bas en pliant les genoux (le poids du corps) ; le bois craque à la fin du geste.
CASSER = {
    "repos": _repos_main(),
    "arme": etat_main((0.10, -0.33, 1.22), -15.0, dos_a=5.0, poi_a=3.0, autre=1.0),
    "impact": etat_main((0.12, -0.22, 0.93), 20.0, dos_a=-2.0, poi_a=4.0, genoux=16.0, autre=1.0),
    "recul": etat_main((0.12, -0.23, 0.97), 14.0, dos_a=0.0, poi_a=4.0, genoux=12.0, autre=1.0),
}
# 0.0.8.74 (demande de l'utilisateur : les gestes de la main, plus réalistes) : poser et ramasser, comme des coups
# (élan, impact, retour) : leur impact est le moment où la main touche (le son s'y calera).
# Poser : la main ramène l'objet vers soi, puis se tend devant et vers le bas (le buste se penche, les genoux plient),
# elle s'ouvre en touchant, puis revient.
POSER = {
    "repos": _repos_main(),
    "arme": etat_main((0.20, -0.18, 1.00), -10.0, dos_a=3.0, genoux=4.0),
    "impact": etat_main((0.14, -0.43, 0.76), 25.0, dos_a=16.0, poi_a=8.0, poi_t=-6.0, genoux=16.0),
    "recul": etat_main((0.15, -0.37, 0.82), 10.0, dos_a=13.0, poi_a=6.0, poi_t=-4.0, genoux=13.0),
}
# Ramasser : il s'accroupit en se penchant (les genoux plient beaucoup), la main ouverte descend jusqu'au sol, se ferme
# sur l'objet, puis il se redresse.
RAMASSER = {
    "repos": _repos_main(),
    "arme": etat_main((0.20, -0.26, 0.88), -15.0, dos_a=12.0, poi_a=4.0, genoux=24.0),
    "impact": etat_main((0.14, -0.46, 0.28), 20.0, dos_a=40.0, poi_a=16.0, poi_t=-8.0, genoux=64.0),
    "recul": etat_main((0.16, -0.36, 0.46), 45.0, dos_a=32.0, poi_a=12.0, poi_t=-4.0, genoux=52.0),
}
# 0.0.8.83 (demande de l'utilisateur : les premières armes) : l'estoc à l'épieu (à deux mains) : l'épieu ramené contre
# la hanche, pointe devant, le buste tourné ; puis poussé droit devant, le buste se penche, la jambe avant plie.
EPIEU = {
    "repos": _repos_outil(),
    "arme": etat_outil((0.17, 0.08, 1.02), (-0.05, -1.0, 0.08), (0.0, 0.0, 1.0), bassin=10.0, dos_t=6.0, poi_t=4.0, genoux=6.0, autre=1.0),
    "impact": etat_outil((0.07, -0.42, 1.08), (-0.02, -1.0, 0.02), (0.0, 0.0, 1.0), bassin=-6.0, dos_a=10.0, dos_t=-4.0, poi_a=4.0, genoux=14.0, autre=1.0),
    "recul": etat_outil((0.08, -0.38, 1.07), (-0.03, -1.0, 0.03), (0.0, 0.0, 1.0), bassin=-5.0, dos_a=9.0, dos_t=-3.0, poi_a=4.0, genoux=12.0, autre=1.0),
}
# Le coup de gourdin (à deux mains) : levé au-dessus de l'épaule gauche, il s'abat devant soi en biais, un peu plus haut
# que la hache (il frappe devant, pas le sol).
GOURDIN = {
    "repos": _repos_outil(),
    "arme": etat_outil((0.18, -0.08, 1.36), (0.35, 0.45, 0.82), (-0.2, -0.8, 0.5), bassin=6.0, dos_a=-3.0, dos_t=9.0, poi_a=-3.0, poi_t=10.0, genoux=4.0, autre=1.0),
    "impact": etat_outil((0.0, -0.46, 1.08), (-0.3, -0.92, -0.08), (-0.1, -0.2, -1.0), bassin=-4.0, dos_a=10.0, dos_t=-6.0, poi_a=6.0, poi_t=-8.0, genoux=12.0, autre=1.0),
    "recul": etat_outil((0.01, -0.43, 1.1), (-0.28, -0.94, 0.0), (-0.1, -0.2, -1.0), bassin=-3.0, dos_a=9.0, dos_t=-5.0, poi_a=5.0, poi_t=-6.0, genoux=10.0, autre=1.0),
}
# 0.0.8.84 : lancer l'épieu (d'une main) : il monte au-dessus de l'épaule, pointe devant, le bras recule et le buste se
# tourne ; puis le bras part vers l'avant et le haut, le buste se retourne et se penche : l'épieu part à l'impact.
LANCER = {
    "repos": _repos_outil(),
    "arme": etat_outil((0.2, 0.22, 1.52), (0.0, -1.0, 0.18), (0.0, 0.0, 1.0), bassin=14.0, dos_a=-4.0, dos_t=10.0, poi_t=8.0, genoux=6.0),
    "impact": etat_outil((0.08, -0.36, 1.48), (0.0, -1.0, 0.1), (0.0, 0.0, 1.0), bassin=-8.0, dos_a=12.0, dos_t=-8.0, poi_a=6.0, poi_t=-6.0, genoux=12.0),
    "recul": etat_outil((0.06, -0.38, 1.3), (0.0, -1.0, -0.2), (0.0, 0.0, 1.0), bassin=-8.0, dos_a=14.0, dos_t=-8.0, poi_a=6.0, poi_t=-6.0, genoux=12.0),
}

# Les coups : durée (s), nombre d'images (60 par seconde : l'armé et l'impact tombent pile sur une image), image de
# l'armé, image de l'impact, durée et images de la relance, états, corps, et ce que fait l'autre main à la première
# personne (« manche » : elle vient serrer le manche ; « miroir » : le même geste en miroir ; « » : rien).
# 0.0.8.74 : « vise » : la hauteur (degrés, depuis l'épaule ; négatif : vers le bas) où le geste touche. Le jeu penche le
# buste et les bras de la différence avec le regard : le corps vise ce qu'on casse (character_rig.gd, aim_pitch).
COUPS = {
    "coup_hache": {"vise": -28.0, "secondes": 1.0, "images": 60, "arme": 22, "impact": 30, "relance": 52, "etats": HACHE, "corps": corps_outil, "autre": "manche", "bosse": 0.08},
    "coup_pioche": {"vise": -43.0, "secondes": 0.9, "images": 54, "arme": 21, "impact": 28, "relance": 45, "etats": PIOCHE, "corps": corps_outil, "autre": "manche", "bosse": 0.16},
    "creuser_main": {"vise": -57.0, "secondes": 0.6, "images": 36, "arme": 10, "impact": 15, "relance": 21, "etats": CREUSER, "corps": corps_main, "autre": ""},
    "casser_main": {"vise": -30.0, "secondes": 1.0, "images": 60, "arme": 24, "impact": 31, "relance": 50, "etats": CASSER, "corps": corps_main, "autre": "miroir"},
    # 0.0.8.74 : gestes de la main (ils remplacent les anciens clips du même nom).
    "poser": {"vise": -54.0, "secondes": 0.5, "images": 30, "arme": 8, "impact": 13, "relance": 18, "etats": POSER, "corps": corps_main, "autre": ""},
    "ramasser": {"vise": -68.0, "secondes": 0.7, "images": 42, "arme": 13, "impact": 20, "relance": 24, "etats": RAMASSER, "corps": corps_main, "autre": ""},
    # 0.0.8.83 : les armes (épieu, gourdin) ; 0.0.8.84 : lancer l'épieu.
    "coup_epieu": {"vise": -8.0, "secondes": 0.7, "images": 42, "arme": 16, "impact": 22, "relance": 34, "etats": EPIEU, "corps": corps_outil, "autre": "manche"},
    "coup_gourdin": {"vise": -15.0, "secondes": 0.9, "images": 54, "arme": 20, "impact": 27, "relance": 46, "etats": GOURDIN, "corps": corps_outil, "autre": "manche", "bosse": 0.08},
    "lancer_epieu": {"vise": 5.0, "secondes": 0.8, "images": 48, "arme": 24, "impact": 31, "relance": 40, "etats": LANCER, "corps": corps_outil, "autre": ""},
}
# Après l'impact : part du retour (ou de la relance) passée dans le petit rebond.
REBOND = 0.16
REBOND_RELANCE = 0.14
# La relance arrive à l'armé un peu avant sa fin, puis tient la pose (le coup suivant part de là).
RELANCE_ARMEE = 0.86


def _devant(e, amount):
    """Décale l'outil (ou le poignet) vers l'avant : en montant et en revenant, les mains passent devant l'épaule (une
    ligne droite la frôlerait, le coude se plierait à fond puis se retournerait)."""
    for key in ("pied", "poignet"):
        if key in e:
            e[key] = e[key] + Vector((0.0, -amount, 0.0))
    return e


def etat_coup(etats, u, arme, impact, bosse=0.0):
    """L'état d'un coup à l'instant u (0 à 1) : élan, frappe, puis rebond et retour au repos."""
    if u <= arme:
        return _devant(melange(etats["repos"], etats["arme"], doux(u / arme)), bosse * math.sin(math.pi * u / arme))
    if u <= impact:
        return melange(etats["arme"], etats["impact"], vite((u - arme) / (impact - arme)))
    v = (u - impact) / (1.0 - impact)
    if v < REBOND:
        return melange(etats["impact"], etats["recul"], frein(v / REBOND))
    back = (v - REBOND) / (1.0 - REBOND)
    return _devant(melange(etats["recul"], etats["repos"], doux(back)), 0.5 * bosse * math.sin(math.pi * back))


def etat_relance(etats, u):
    """De l'impact à l'outil relevé (pour enchaîner les coups) : rebond, puis l'élan repart de là."""
    if u < REBOND_RELANCE:
        return melange(etats["impact"], etats["recul"], frein(u / REBOND_RELANCE))
    return melange(etats["recul"], etats["arme"], doux(min((u - REBOND_RELANCE) / (RELANCE_ARMEE - REBOND_RELANCE), 1.0)))


def _clip_coup(name):
    spec = COUPS[name]
    arme = spec["arme"] / spec["images"]
    impact = spec["impact"] / spec["images"]
    return lambda u: spec["corps"](etat_coup(spec["etats"], u, arme, impact, spec.get("bosse", 0.0)))


def _clip_relance(name):
    spec = COUPS[name]
    return lambda u: spec["corps"](etat_relance(spec["etats"], u))


# --- 0.0.9.36 (#364, demande de l'utilisateur : de vraies animations pour les gestes avec les animaux) ----------------
# « caresser », « tendre » et « agiter » sont des boucles : le jeu les mêle à la pose du corps tant que le geste dure
# (animal_gesture.gd). Pour caresser et tendre, le jeu mène ensuite la main gauche pile sur l'animal (son dos, sa gueule) :
# ici, le corps qui se baisse et suit, l'autre main, la tête, et une main posée là où l'animal est d'habitude.
def _accroupi(e, autre_main):
    """Le corps d'un geste près du sol : corps_main, puis la main droite posée sur le genou (ou là où on lui dit)."""
    pose, racine = corps_main(e)
    bras_vers(pose, racine, "D", Vector(autre_main), (-0.9, 0.3, -0.1))
    pose["Main.D"] = poignet(-28.0)
    return pose, racine


def caresser(u):
    """Accroupi devant l'animal : la main gauche va de sa tête (à droite) à sa croupe (à gauche), se lève et revient ; le
    buste accompagne la main, la tête penchée regarde l'animal."""
    glisse = doux(min(u / 0.64, 1.0)) if u < 0.64 else 1.0 - doux((u - 0.64) / 0.36)
    leve = math.sin(math.pi * max(0.0, (u - 0.64) / 0.36)) if u > 0.64 else 0.0
    suit = glisse * 2.0 - 1.0
    e = etat_main((-0.10 + 0.34 * glisse, -0.55, 0.34 + 0.07 * leve), 24.0, dos_a=31.0 + 1.5 * leve, dos_t=5.0 * suit, poi_a=13.0, poi_t=4.0 * suit, genoux=70.0)
    pose, racine = _accroupi(e, (-0.17, -0.32, 0.40))
    pose["Cou"] = buste(4.0, 4.0 * suit, -3.0 * suit)
    pose["Tete"] = buste(9.0, 6.0, 5.0 * suit)
    return pose, racine


def tendre(u):
    """Accroupi, la main gauche tendue devant, paume vers le haut (de quoi manger dedans, ou vide : « viens »), qui avance
    et recule doucement ; l'autre main sur le genou."""
    w = 2.0 * math.pi * u
    e = etat_main((0.10, -0.55 - 0.018 * math.sin(w), 0.42 + 0.010 * math.sin(w + 0.8)), -12.0, dos_a=25.0, dos_t=-5.0, poi_a=10.0, poi_t=-6.0, genoux=66.0)
    pose, racine = _accroupi(e, (-0.17, -0.30, 0.42))
    # La paume vers le haut : l'avant-bras puis la main tournent vers le dehors.
    pose["AvantBras.G"] = pose["AvantBras.G"] @ q("z", 42.0)
    pose["Main.G"] = poignet(-12.0) @ q("z", 40.0)
    pose["Cou"] = buste(4.0)
    pose["Tete"] = buste(8.0, 7.0 + 2.0 * math.sin(w))
    return pose, racine


def agiter(u):
    """La pelote au bout de son bâton : le bras levé devant, le poignet qui la balance d'un côté à l'autre, avec un petit
    sursaut en haut (la pelote saute) ; le corps se penche un peu et danse avec."""
    w = 2.0 * math.pi * u
    s = math.sin(w)
    e = etat_main((0.13 - 0.10 * s, -0.42, 0.98 + 0.05 * math.cos(2.0 * w)), 6.0 + 10.0 * math.cos(2.0 * w), dos_a=12.0, dos_t=-4.0 * s, poi_a=6.0, poi_t=-5.0 * s, genoux=22.0 + 4.0 * math.cos(2.0 * w))
    pose, racine = corps_main(e)
    pose["Main.G"] = poignet(6.0 + 10.0 * math.cos(2.0 * w)) @ q("y", 22.0 * s)
    pose["Tete"] = buste(10.0, 5.0 * s, -4.0 * s)
    return pose, racine


# Poser un animal du Créatif, le lâcher : les deux mains le tiennent devant soi, descendent tout près du sol, s'ouvrent
# (il est là : l'impact), puis reviennent.
LACHER = {
    "repos": _repos_main(),
    "arme": etat_main((0.10, -0.34, 0.96), -20.0, dos_a=6.0, poi_a=3.0, genoux=8.0, autre=1.0),
    "impact": etat_main((0.13, -0.50, 0.40), -8.0, dos_a=30.0, poi_a=13.0, genoux=52.0, autre=1.0),
    "recul": etat_main((0.22, -0.46, 0.46), 6.0, dos_a=27.0, poi_a=11.0, genoux=46.0, autre=1.0),
}
COUPS["lacher"] = {"vise": -64.0, "secondes": 0.9, "images": 54, "arme": 14, "impact": 23, "relance": 30, "etats": LACHER, "corps": corps_main, "autre": "miroir"}


# --- 0.0.8.67 : les mêmes coups vus à la première personne ------------------------------------------------------------
# La main du jeu (first_person_hand.gd) devant la caméra : pour chaque instant, son déplacement depuis sa place de repos
# (m, axes de la caméra : x vers la droite, y vers le haut, z vers soi), sa rotation (degrés : x penche vers soi, y
# tourne, z roule), ses poses (prise, griffe, ouverte, pince ; « pose » : 0 la pose de l'objet tenu, 1 celles-ci) et
# « autre » (l'autre main : 0 à sa place, 1 sur le manche ou en miroir). Décrits pour la main gauche (à gauche de
# l'écran) ; le jeu les retourne pour la droite. Mêmes états, mêmes instants que le corps.
def etat_vue(p=(0.0, 0.0, 0.0), r=(0.0, 0.0, 0.0), prise=0.0, griffe=0.0, ouverte=0.0, pince=0.0, pose=1.0, autre=0.0):
    return {"p": Vector(p), "r": Vector(r), "prise": prise, "griffe": griffe, "ouverte": ouverte, "pince": pince, "pose": pose, "autre": autre}


VUE_REPOS = etat_vue(pose=0.0)
VUES = {
    # La hache part vers l'épaule gauche (elle bascule en arrière), puis fauche vers le milieu de l'écran, tête en avant.
    "coup_hache": {
        "repos": VUE_REPOS,
        "arme": etat_vue((-0.04, 0.12, 0.05), (38.0, 10.0, 14.0), prise=1.0, autre=1.0),
        "impact": etat_vue((0.30, 0.12, -0.16), (-38.0, -6.0, -4.0), prise=1.0, autre=1.0),
        "recul": etat_vue((0.29, 0.12, -0.13), (-32.0, -6.0, -4.0), prise=1.0, autre=1.0),
    },
    # La pioche monte droit (elle bascule en arrière au-dessus de la tête), puis s'abat devant, vers le milieu.
    "coup_pioche": {
        "repos": VUE_REPOS,
        "arme": etat_vue((0.0, 0.14, 0.04), (45.0, 0.0, 6.0), prise=1.0, autre=1.0),
        "impact": etat_vue((0.28, 0.10, -0.18), (-42.0, -4.0, -2.0), prise=1.0, autre=1.0),
        "recul": etat_vue((0.27, 0.10, -0.15), (-36.0, -4.0, -2.0), prise=1.0, autre=1.0),
    },
    # La main en griffe se lève, plonge devant soi, puis gratte vers soi.
    "creuser_main": {
        "repos": VUE_REPOS,
        "arme": etat_vue((0.04, 0.08, 0.03), (20.0, 0.0, 0.0), griffe=0.7),
        "impact": etat_vue((0.22, 0.05, -0.24), (-28.0, -10.0, 0.0), griffe=1.0),
        "recul": etat_vue((0.17, -0.05, -0.10), (-50.0, -8.0, 0.0), griffe=1.0),
    },
    # Les mains montent saisir le bois devant soi, puis tirent d'un coup sec vers le bas.
    "casser_main": {
        "repos": VUE_REPOS,
        "arme": etat_vue((0.13, 0.11, -0.20), (-10.0, -8.0, 0.0), prise=1.0, autre=1.0),
        "impact": etat_vue((0.10, -0.13, 0.0), (24.0, -6.0, 0.0), prise=1.0, autre=1.0),
        "recul": etat_vue((0.10, -0.10, -0.02), (18.0, -6.0, 0.0), prise=1.0, autre=1.0),
    },
    # 0.0.8.74 : poser : la main revient un peu vers soi, se tend vers le milieu de l'écran et s'ouvre.
    "poser": {
        "repos": VUE_REPOS,
        "arme": etat_vue((0.0, 0.04, 0.06), (14.0, 0.0, 0.0), ouverte=0.2, pose=0.6),
        "impact": etat_vue((0.18, -0.01, -0.15), (-24.0, -10.0, 0.0), ouverte=0.9),
        "recul": etat_vue((0.16, 0.0, -0.12), (-18.0, -8.0, 0.0), ouverte=1.0),
    },
    # Ramasser : la main ouverte plonge vers le sol, au milieu, se ferme sur l'objet, puis le ramène.
    "ramasser": {
        "repos": VUE_REPOS,
        "arme": etat_vue((0.06, 0.02, -0.08), (-8.0, -4.0, 0.0), ouverte=0.9),
        "impact": etat_vue((0.20, -0.10, -0.17), (-40.0, -12.0, 0.0), ouverte=0.5, prise=0.5),
        "recul": etat_vue((0.17, -0.05, -0.12), (-22.0, -8.0, 0.0), prise=1.0),
    },
    # 0.0.8.83 : l'estoc : l'épieu (pointe devant) recule contre soi, puis part droit devant vers le milieu de l'écran.
    "coup_epieu": {
        "repos": VUE_REPOS,
        "arme": etat_vue((-0.02, -0.02, 0.14), (3.0, 4.0, 0.0), prise=1.0, autre=1.0),
        "impact": etat_vue((0.12, 0.05, -0.34), (-3.0, -5.0, 0.0), prise=1.0, autre=1.0),
        "recul": etat_vue((0.11, 0.05, -0.29), (-2.0, -5.0, 0.0), prise=1.0, autre=1.0),
    },
    # Le gourdin : levé vers l'épaule (il bascule en arrière), puis il s'abat devant, vers le milieu.
    "coup_gourdin": {
        "repos": VUE_REPOS,
        "arme": etat_vue((-0.04, 0.13, 0.06), (40.0, 10.0, 14.0), prise=1.0, autre=1.0),
        "impact": etat_vue((0.28, 0.14, -0.18), (-32.0, -6.0, -4.0), prise=1.0, autre=1.0),
        "recul": etat_vue((0.27, 0.14, -0.15), (-26.0, -6.0, -4.0), prise=1.0, autre=1.0),
    },
    # 0.0.8.84 : lancer : l'épieu monte et recule près de la tête, puis le bras part devant (l'épieu quitte la main).
    "lancer_epieu": {
        "repos": VUE_REPOS,
        "arme": etat_vue((0.02, 0.2, 0.16), (10.0, 4.0, 0.0), prise=1.0),
        "impact": etat_vue((0.16, 0.16, -0.32), (-10.0, -6.0, 0.0), ouverte=0.7, pose=1.0),
        "recul": etat_vue((0.15, 0.05, -0.25), (-20.0, -6.0, 0.0), ouverte=0.9),
    },
}
# 0.0.9.36 (#364) : lâcher un animal : les mains en coupe se rapprochent, descendent devant soi et s'ouvrent.
VUES["lacher"] = {
    "repos": VUE_REPOS,
    "arme": etat_vue((0.21, 0.03, -0.04), (4.0, -12.0, 0.0), prise=0.35, autre=1.0),
    "impact": etat_vue((0.20, -0.09, -0.22), (-26.0, -14.0, 0.0), ouverte=0.7, autre=1.0),
    "recul": etat_vue((0.12, -0.07, -0.20), (-20.0, 4.0, 0.0), ouverte=1.0, autre=1.0),
}
VUE_COLONNES = ("prise", "griffe", "ouverte", "pince", "pose", "autre")


def vue_agiter(u):
    """La pelote balancée devant soi, vue à la première personne (boucle, comme « agiter »)."""
    w = 2.0 * math.pi * u
    s = math.sin(w)
    return etat_vue((0.13 + 0.11 * s, 0.05 + 0.04 * math.cos(2.0 * w), -0.10), (-8.0 + 9.0 * math.cos(2.0 * w), -5.0 - 12.0 * s, -16.0 * s), prise=0.9)


# Les gestes en boucle vus à la première personne (« caresser » et « tendre » : le jeu mène la main sur l'animal).
VUES_BOUCLES = {"agiter": vue_agiter}


def images_vue(name, relance=False):
    """Les images d'un coup (ou de sa relance) à la première personne : [x, y, z, rx, ry, rz, poses…, autre]."""
    spec = COUPS[name]
    count = spec["relance"] if relance else spec["images"]
    arme = spec["arme"] / spec["images"]
    impact = spec["impact"] / spec["images"]
    made = []
    for index in range(count + 1):
        u = index / count
        e = etat_relance(VUES[name], u) if relance else etat_coup(VUES[name], u, arme, impact)
        made.append(list(e["p"]) + list(e["r"]) + [e[key] for key in VUE_COLONNES])
    return made


# --- 0.0.8.60 (lot X3, demande de l'utilisateur : les pattes et la queue des animaux) ---
# Os des animaux (equiper_personnages.py) : Corps, Tete ; Patte.G/D (cuisse et pied d'une peluche assise : la patte
# pointe vers l'avant), PatteAvant.G/D et PatteArriere.G/D (le chat, la tortue : elles descendent), Bras.G/D (les mains
# devant le ventre), Queue1 → Queue3 (la queue en chaîne). Un os absent chez un animal est simplement ignoré.

def animal_repos(u):
    """Animal immobile : il tourne et penche un peu la tête, la queue se balance doucement."""
    w = 2.0 * math.pi * u
    pose = {}
    pose["Tete"] = buste(2.5 * math.sin(w * 2.0 + 0.5), 0.0, 7.0 * math.sin(w))
    for index, delay in ((1, 0.0), (2, 0.5), (3, 1.0)):
        pose["Queue%d" % index] = q("z", 5.0 * math.sin(w - delay))
    for cote, sign in (("G", 1.0), ("D", -1.0)):
        pose["Bras." + cote] = q("x", -3.0 * math.sin(w + sign))
    return pose, Vector()


def animal_marche(u):
    """Animal qui marche : il se dandine (le corps penche d'un côté puis de l'autre), sautille à chaque pas, la tête hoche ;
    ses pattes se lèvent l'une après l'autre (en diagonale pour celles qui ont quatre pattes), ses mains se balancent, la
    queue remue."""
    phi = 2.0 * math.pi * u
    s = math.sin(phi)
    pose = {}
    pose["Corps"] = q("y", 9.0 * s) @ q("x", 4.6)
    pose["Tete"] = q("x", 6.0 * math.sin(2.0 * phi))
    for cote, sign in (("G", 1.0), ("D", -1.0)):
        devant = sign * s
        pose["Patte." + cote] = q("x", -24.0 * max(0.0, devant))
        pose["PatteAvant." + cote] = q("x", -22.0 * devant)
        pose["PatteArriere." + cote] = q("x", 22.0 * devant)
        pose["Bras." + cote] = q("x", 15.0 * devant)
    for index, delay in ((1, 0.0), (2, 0.7), (3, 1.4)):
        pose["Queue%d" % index] = q("z", (8.0 + 2.0 * index) * math.sin(2.0 * phi - delay))
    return pose, Vector((0.0, 0.0, 0.035 * abs(s)))


# Nom → (fonction, durée en secondes, boucle, nombre d'images ; None : selon la durée). « pose » : une seule image.
CLIPS = {
    "repos": (repos, 4.0, True, 40),
    "marche": (marche, 1.0, True, 24),
    "course": (course, 1.0, True, 24),
    "baisse": (baisse, 0.0, False, 1),
    "enjambe": (enjambe, 0.45, False, None),
    "frapper": (frapper, 0.45, False, None),
    "poser": (poser, 0.4, False, None),
    "ramasser": (ramasser, 0.5, False, None),
    "manger": (manger, 0.6, False, None),
    "prendre_poche": (prendre_poche, 0.38, False, None),
    "prendre_sac": (prendre_sac, 0.38, False, None),
    "prendre_main": (prendre_main, 0.38, False, None),
    "tenir": (tenir, 0.0, False, 1),
    "tenir_deux": (tenir_deux, 0.0, False, 1),
    "tailler": (tailler, 0.55, True, None),
    "fendre": (fendre, 0.6, True, None),
    "ficeler": (ficeler, 0.6, True, None),
    "tresser": (tresser, 0.5, True, None),
    "nouer": (nouer, 0.8, True, None),
    "ecorcer": (ecorcer, 0.7, True, None),
    "animal_repos": (animal_repos, 4.0, True, 40),
    "animal_marche": (animal_marche, 1.0, True, 24),
    # 0.0.9.36 (#364) : les gestes avec les animaux.
    "caresser": (caresser, 1.4, True, None),
    "tendre": (tendre, 1.8, True, 28),
    "agiter": (agiter, 1.0, True, None),
}
# 0.0.8.75 : le moment de chaque geste de la main et de fabrication (part de sa durée), écrit dans son clip (« impacts ») :
# la main arrive à la poche, au sac ou à l'autre main ; le fruit touche la bouche ; le percuteur ou l'éclat frappe ;
# l'écorce part ; le tour est serré ; les brins roulent ; le nœud est tiré. Les sons s'y caleront.
MOMENTS = {"prendre_poche": 0.5, "prendre_sac": 0.5, "prendre_main": 0.5, "manger": 0.3, "tailler": 0.78, "fendre": 0.78,
           "ecorcer": 0.3, "ficeler": 0.92, "tresser": 0.25, "nouer": 0.7}
# 0.0.8.67 : les coups (COUPS) et leur relance, à 60 images par seconde.
for _name, _spec in COUPS.items():
    CLIPS[_name] = (_clip_coup(_name), _spec["secondes"], False, _spec["images"] + 1)
    CLIPS[_name + "_relance"] = (_clip_relance(_name), _spec["relance"] / 60.0, False, _spec["relance"] + 1)


def frame_times(seconds, loop, count):
    if count is None:
        count = max(2, int(round(seconds * FPS)) + (0 if loop else 1))
    if count == 1:
        return [0.0]
    if loop:
        return [i / count for i in range(count)]
    return [i / (count - 1) for i in range(count)]


def sample(name):
    func, seconds, loop, count = CLIPS[name]
    frames = [func(u) for u in frame_times(seconds, loop, count)]
    bones = sorted({bone for pose, _ in frames for bone in pose})
    moving_root = any(root.length > 1e-5 for _, root in frames)
    return frames, bones, moving_root


# --- Aperçu dans Blender ---

def import_reference():
    scene = bpy.data.scenes.get(SCENE) or bpy.data.scenes.new(SCENE)
    bpy.context.window.scene = scene
    rig = next((o for o in scene.objects if o.type == "ARMATURE"), None)
    if rig is not None:
        return rig
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(FOLDER, REFERENCE + ".glb"))
    made = [o for o in bpy.data.objects if o not in before]
    for obj in made:
        if obj.type == "MESH" and len(obj.data.vertices) < 100:
            bpy.data.objects.remove(obj, do_unlink=True)
    return next(o for o in made if o.type == "ARMATURE")


def poser_clip(rig, name, u):
    """Pose le squelette comme le clip à l'instant u (aperçu) : rotation locale = repos⁻¹ × E × repos."""
    func = CLIPS[name][0]
    pose, root = func(u)
    for pb in rig.pose.bones:
        rest = pb.bone.matrix_local.to_quaternion()
        pb.rotation_mode = "QUATERNION"
        rotation = pose.get(pb.name, Quaternion())
        pb.rotation_quaternion = rest.inverted() @ rotation @ rest
        # Le bassin (humains) ou le corps (animaux) : l'os sans parent porte le déplacement.
        pb.location = rest.inverted() @ root if pb.parent is None else Vector()
    bpy.context.view_layer.update()


# --- Écriture pour le jeu ---

def to_godot_rotation(rotation):
    return (rotation.x, rotation.z, -rotation.y, rotation.w)


def to_godot_position(position):
    return (position.x, position.z, -position.y)


def number(value):
    text = "%.4f" % value
    return "0.0" if text in ("0.0000", "-0.0000") else text.rstrip("0").rstrip(".") if "." in text else text


def moments(name):
    """Les moments d'un coup, écrits dans son clip : « arme » (fin de l'élan : l'outil est levé), « impacts » (le choc :
    c'est là que se cale le son), en part de la durée du clip, et « relance » (le clip qui enchaîne un autre coup).
    La relance finit sur l'armé : son impact est celui du coup suivant."""
    spec = COUPS.get(name)
    if spec is None:
        # 0.0.8.75 : les autres gestes notent seulement leur moment (MOMENTS).
        return '"impacts": [%s], ' % number(MOMENTS[name]) if name in MOMENTS else ""
    return '"arme": %s, "impacts": [%s], "relance": "%s", "vise": %s, ' % (number(spec["arme"] / spec["images"]), number(spec["impact"] / spec["images"]), name + "_relance", number(spec["vise"]))


def write_game_file(path=OUTPUT):
    lines = [
        "extends RefCounted",
        "# 0.0.8.59 : animations des personnages humains, préparées dans Blender par",
        "# sources_blender/personnages/animer_personnages.py (fichier écrit par ce script : ne pas le modifier à la main).",
        "# Chaque clip : « os » (les os qu'il bouge), « racine » (le bassin se déplace), « boucle », « secondes », et ses",
        "# images : pour chaque os, la rotation (x, y, z, w) par rapport à son parent, dans les axes du personnage (Godot :",
        "# X vers sa gauche, Y vers le haut, Z vers l'avant du modèle) ; puis le déplacement du bassin (x, y, z, en mètres,",
        "# pour des jambes de LEG m de la hanche à la cheville). Lu par character_rig.gd.",
        "# 0.0.8.67 : les coups (hache, pioche, creuser, casser) notent leurs moments : « arme » (fin de l'élan : l'outil est",
        "# levé, prêt), « impacts » (le choc, là où se cale le son), en part de la durée ; « relance » : le clip qui va de",
        "# l'impact à l'outil relevé, pour enchaîner un autre coup (il finit sur l'armé).",
        "const FPS := %d" % FPS,
        "const LEG := %s" % number(LEG),
        "const CLIPS := {",
    ]
    for name in CLIPS:
        func, seconds, loop, count = CLIPS[name]
        frames, bones, moving_root = sample(name)
        images = []
        for pose, root in frames:
            values = []
            for bone in bones:
                values.extend(to_godot_rotation(pose.get(bone, Quaternion())))
            if moving_root:
                values.extend(to_godot_position(root))
            images.append("[" + ", ".join(number(v) for v in values) + "]")
        lines.append('\t"%s": {"os": [%s], "racine": %s, "boucle": %s, "secondes": %s, %s"images": [' % (
            name, ", ".join('"%s"' % b for b in bones), "true" if moving_root else "false", "true" if loop else "false", number(seconds), moments(name)))
        for image in images:
            lines.append("\t\t%s," % image)
        lines.append("\t]},")
    lines.append("}")
    lines += [
        "# 0.0.8.67 : les coups vus à la première personne (la main du jeu devant la caméra, first_person_hand.gd) : mêmes",
        "# durées, même armé et même impact que le clip du corps du même nom. Chaque image : le déplacement de la main depuis",
        "# sa place (x, y, z en mètres, axes de la caméra, main gauche), sa rotation (x, y, z en degrés), ses poses (prise,",
        "# griffe, ouverte, pince), « pose » (0 : la pose de l'objet tenu, 1 : celles-ci) et « autre » (l'autre main : 0 à sa",
        "# place, 1 sur le manche ou en miroir, selon « autre » du clip).",
        "const PREMIERE := {",
    ]
    for name, spec in COUPS.items():
        for suffix, relance in (("", False), ("_relance", True)):
            lines.append('\t"%s": {"secondes": %s, %s"autre": "%s", "images": [' % (
                name + suffix, number(CLIPS[name + suffix][1]), moments(name + suffix), spec["autre"]))
            for image in images_vue(name, relance):
                lines.append("\t\t[" + ", ".join(number(v) for v in image) + "],")
            lines.append("\t]},")
    # 0.0.9.36 : les boucles (la dernière image est égale à la première).
    for name, func in VUES_BOUCLES.items():
        count = len(frame_times(*CLIPS[name][1:]))
        lines.append('\t"%s": {"secondes": %s, "boucle": true, "autre": "", "images": [' % (name, number(CLIPS[name][1])))
        for index in range(count + 1):
            e = func(index / count)
            lines.append("\t\t[" + ", ".join(number(v) for v in list(e["p"]) + list(e["r"]) + [e[key] for key in VUE_COLONNES]) + "],")
        lines.append("\t]},")
    lines.append("}")
    with open(path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write("\n".join(lines) + "\n")
    print("ANIMATIONS", len(CLIPS), "clips écrits dans", path, os.path.getsize(path), "octets")


if os.environ.get("ORBMEKA_SANS_EXPORT") != "1":
    write_game_file()
