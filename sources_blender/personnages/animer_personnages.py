# OrbMeka 0.0.8.59 (lot X2, demandes de l'utilisateur ; issues « Animations des bras de son personnage », « Animations des
# jambes », « Animations : prendre et ranger un objet ») : les animations des personnages humains, préparées dans Blender
# sur le squelette des personnages (equiper_personnages.py : Bassin, Dos, Poitrine, Cou, Tete ; Epaule, Bras, AvantBras,
# Main ; Cuisse, Jambe, Pied ; .G : gauche du personnage, à +X).
# Chaque animation (« clip ») est décrite ici os par os : pour chaque instant, la rotation de chaque os par rapport à son
# parent, exprimée dans les axes du personnage (X : vers sa gauche, Y : vers son dos, Z : vers le haut) ; et pour le
# bassin, son déplacement (se baisser, rebond de la course). Les gestes de la main sont faits par le bras gauche (règle de
# 0.0.8.57 : la main gauche prend l'objet choisi) ; le jeu les retourne pour le bras droit si besoin.
# Le script peut poser le squelette d'un personnage (aperçu : poser_clip, images rendues), et écrit les clips pour le jeu
# dans scripts/character_animations.gd (données seules, lues par character_rig.gd), en axes du jeu (Godot : Y vers le
# haut) : rotation (x, y, z, w) de Blender → (x, z, -y, w) ; déplacement (x, y, z) → (x, z, -y).
# Lancer dans Blender : exec(open(r"<dossier du jeu>/sources_blender/personnages/animer_personnages.py").read())
# Variables : ORBMEKA_SANS_EXPORT=1 (ne rien écrire). Scène d'aperçu : OrbMeka_Animations.
import bpy, math, os
from mathutils import Quaternion, Vector

GAME = os.environ.get("ORBMEKA_GAME", r"C:\Users\Dev\Desktop\Godot\orb-meka")
FOLDER = os.path.join(GAME, "assets", "characters")
OUTPUT = os.path.join(GAME, "scripts", "character_animations.gd")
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


def tailler(u):
    """Tailler : la main droite tient la pierre devant la poitrine, la main gauche frappe dessus avec le percuteur."""
    v = 0.5 + 0.5 * math.cos(2.0 * math.pi * u)
    pose = {}
    bras(pose, "D", 34.0, -26.0, 88.0)
    bras(pose, "G", 30.0 + 30.0 * v, -18.0, 75.0 + 40.0 * v, 10.0 * v)
    _regarde_mains(pose)
    return pose, Vector()


def fendre(u):
    """Fendre, écorcer : la main gauche tient le bâton, la main droite pousse l'éclat par petits coups."""
    v = 0.5 + 0.5 * math.cos(2.0 * math.pi * u)
    pose = {}
    bras(pose, "G", 36.0, -16.0, 82.0)
    bras(pose, "D", 48.0 - 14.0 * v, -20.0, 70.0 + 25.0 * v, 8.0 * v)
    _regarde_mains(pose)
    return pose, Vector()


def ficeler(u):
    """Ficeler, assembler : la main gauche tient l'outil, la main droite tourne autour."""
    w = 2.0 * math.pi * u
    pose = {}
    bras(pose, "G", 34.0, -22.0, 84.0)
    bras(pose, "D", 38.0 + 10.0 * math.cos(w), -22.0 + 10.0 * math.sin(w), 80.0 + 6.0 * math.sin(w))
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
    """Nouer, monter, défaire : les deux mains tirent chacune de son côté, puis se rapprochent."""
    p = 0.5 - 0.5 * math.cos(2.0 * math.pi * u)
    pose = {}
    for cote in ("G", "D"):
        bras(pose, cote, 34.0, -24.0 + 16.0 * p, 76.0)
    _regarde_mains(pose)
    return pose, Vector()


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
    "animal_repos": (animal_repos, 4.0, True, 40),
    "animal_marche": (animal_marche, 1.0, True, 24),
}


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


def write_game_file(path=OUTPUT):
    lines = [
        "extends RefCounted",
        "# 0.0.8.59 : animations des personnages humains, préparées dans Blender par",
        "# sources_blender/personnages/animer_personnages.py (fichier écrit par ce script : ne pas le modifier à la main).",
        "# Chaque clip : « os » (les os qu'il bouge), « racine » (le bassin se déplace), « boucle », « secondes », et ses",
        "# images : pour chaque os, la rotation (x, y, z, w) par rapport à son parent, dans les axes du personnage (Godot :",
        "# X vers sa gauche, Y vers le haut, Z vers l'avant du modèle) ; puis le déplacement du bassin (x, y, z, en mètres,",
        "# pour des jambes de LEG m de la hanche à la cheville). Lu par character_rig.gd.",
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
        lines.append('\t"%s": {"os": [%s], "racine": %s, "boucle": %s, "secondes": %s, "images": [' % (
            name, ", ".join('"%s"' % b for b in bones), "true" if moving_root else "false", "true" if loop else "false", number(seconds)))
        for image in images:
            lines.append("\t\t%s," % image)
        lines.append("\t]},")
    lines.append("}")
    with open(path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write("\n".join(lines) + "\n")
    print("ANIMATIONS", len(CLIPS), "clips écrits dans", path, os.path.getsize(path), "octets")


if os.environ.get("ORBMEKA_SANS_EXPORT") != "1":
    write_game_file()
