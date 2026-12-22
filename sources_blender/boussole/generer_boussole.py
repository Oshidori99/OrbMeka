# OrbMeka 0.0.9.40 (#391, choix de l'utilisateur, 22.12 : aspect « bois et ambre », cercle et aiguille en laiton) :
# la boussole des animaux, faite ici dans Blender (tout original). Un boîtier de bois ficelé, un cadran de verre ambre
# cerclé de laiton, une aiguille de laiton ; au centre, une patte (boussole de tous les animaux) ou l'image d'une espèce.
# Un seul modèle pour les huit boussoles : le jeu change seulement l'image du centre (scripts/animals/animal_detector.gd).
# Résultats :
# - assets/items/boussole_animaux.glb : « Complet » (au sol), « Boitier », « Aiguille » et « Pointe » (en main : elles
#   tournent ; une petite pointe par espèce sur la boussole de tous les animaux) ;
#   vraie taille (9 cm), base à y = 0, l'aiguille vers l'avant (-Z dans le jeu) ; matières, dans l'ordre : Bois (couleurs
#   des sommets : bois, ficelle, traits), Ambre, Laiton (couleurs des sommets), Centre (image, UV) ;
# - assets/ui/animaux/patte.png : le centre de la boussole de tous les animaux ;
# - assets/ui/menus/detecteur_animaux.png et boussole_<espèce>.png : les images des huit objets ;
# - assets/ui/menus/boussole_cadran.png et boussole_aiguille.png : la boussole à l'écran, vue de face.
# Lumière, cadrage et contour : ceux des images des menus (../menus/generer_images_menus.py).
# Lancer, à la racine du jeu :
#   & "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --factory-startup --python sources_blender\boussole\generer_boussole.py
# ORBMEKA_IMAGES=nom1,nom2 : seulement ces images ; ORBMEKA_IMAGES=aucune : seulement le modèle.
import bpy, bmesh, math, os, random
import numpy as np
from mathutils import Vector, Matrix

JEU = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
os.environ["ORBMEKA_GAME"] = JEU
_menus = os.path.join(JEU, "sources_blender", "menus", "generer_images_menus.py")
_code = open(_menus, encoding="utf-8").read()
exec(compile(_code[:_code.rindex("\nrun()")], _menus, "exec"), globals())

MODELE = os.path.join(JEU, "assets", "items", "boussole_animaux.glb")
PORTRAITS = os.path.join(JEU, "assets", "ui", "animaux")
ESPECES = ["ecureuil", "pic", "renard", "sphere", "rat_demon", "piranha", "brioche"]

RAYON = 0.045
COTES = 40
CENTRE = 0.0218      # rayon de l'image du centre
CADRAN = 0.0368      # rayon du verre
POINTE = 0.0340      # bout de l'aiguille
# Coupe du boîtier (rayon, hauteur), du dessous vers le bord intérieur.
COUPE = [(0.0, 0.0), (0.030, 0.0), (0.0385, 0.0008), (0.0425, 0.0030), (0.0446, 0.0062), (0.0450, 0.0095), (0.0444, 0.0128),
         (0.0428, 0.0157), (0.0410, 0.0172), (0.0394, 0.0178), (0.0378, 0.0174), (0.0370, 0.0150)]
hexa = lambda h: lin([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])
BOIS_FONCE, BOIS, BOIS_CLAIR = hexa("4a2c16"), hexa("79502c"), hexa("9a6a3c")
FICELLE, FICELLE_OMBRE = hexa("d9c08a"), hexa("a98c55")
TRAIT = hexa("5a3208")
LAITON, LAITON_FONCE, LAITON_CLAIR = hexa("d8a94a"), hexa("5a3a10"), hexa("fff0c4")
AMBRE = hexa("ea9526")


def melange(a, b, t):
    t = min(max(t, 0.0), 1.0)
    return tuple(x + (y - x) * t for x, y in zip(a, b))


class Atelier:
    """Un modèle : ses faces, la couleur de chaque sommet, la matière et les UV de chaque face."""

    def __init__(self):
        self.bm = bmesh.new()
        self.couleurs = {}
        self.uv = self.bm.loops.layers.uv.new("UV")

    def point(self, place, couleur):
        v = self.bm.verts.new(place)
        self.couleurs[v] = couleur
        return v

    def face(self, points, matiere, uv=None, lisse=True):
        f = self.bm.faces.new(points)
        f.material_index = matiere
        f.smooth = lisse
        if uv:
            for boucle, place in zip(f.loops, uv):
                boucle[self.uv].uv = place
        return f

    def objet(self, nom):
        self.bm.normal_update()
        self.bm.verts.index_update()
        couleurs = [self.couleurs[v] for v in self.bm.verts]
        mesh = bpy.data.meshes.new(nom)
        self.bm.to_mesh(mesh)
        self.bm.free()
        couche = mesh.color_attributes.new("Couleur", "FLOAT_COLOR", "POINT")
        for i, c in enumerate(couleurs):
            couche.data[i].color = (*c, 1.0)
        mesh.color_attributes.active_color = couche
        mesh.color_attributes.render_color_index = 0
        for mat in matieres():
            mesh.materials.append(mat)
        return bpy.data.objects.new(nom, mesh)


def tour(atelier, coupe, matiere, couleur, cotes=COTES, ferme_debut=True):
    """Coupe tournée autour de l'axe ; couleur(rayon, hauteur, angle, rang)."""
    anneaux = []
    for rang, (r, z) in enumerate(coupe):
        if r < 1e-6:
            anneaux.append([atelier.point((0, 0, z), couleur(r, z, 0.0, rang))])
        else:
            anneaux.append([atelier.point((r * math.sin(a), r * math.cos(a), z), couleur(r, z, a, rang))
                            for a in [math.tau * k / cotes for k in range(cotes)]])
    for avant, apres in zip(anneaux, anneaux[1:]):
        for k in range(cotes):
            s = (k + 1) % cotes
            if len(avant) == 1:
                atelier.face((avant[0], apres[k], apres[s]), matiere)
            elif len(apres) == 1:
                atelier.face((avant[k], apres[0], avant[s]), matiere)
            else:
                atelier.face((avant[k], apres[k], apres[s], avant[s]), matiere)


def tuyau(atelier, points, rayon, matiere, couleur, cotes=5):
    """Un brin le long de points (bouts cachés, ouverts)."""
    points = [Vector(p) for p in points]
    anneaux = []
    normale = None
    for i, p in enumerate(points):
        sens = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
        if normale is None:
            normale = sens.cross(Vector((0.3, 0.2, 1.0))).normalized()
        else:
            normale = (normale - sens * normale.dot(sens)).normalized()
        autre = sens.cross(normale)
        anneaux.append([atelier.point(p + (normale * math.cos(a) + autre * math.sin(a)) * rayon, couleur(i, k))
                        for k, a in enumerate([math.tau * k / cotes for k in range(cotes)])])
    for avant, apres in zip(anneaux, anneaux[1:]):
        for k in range(cotes):
            s = (k + 1) % cotes
            atelier.face((avant[k], avant[s], apres[s], apres[k]), matiere)


def boitier(atelier):
    hasard = random.Random(391)
    veines = [hasard.uniform(0, math.tau) for _ in range(6)]

    def bois(r, z, a, rang):
        # Des cernes le long de la coupe, un peu ondulés, et quelques coups de couteau plus clairs.
        cerne = 0.5 + 0.5 * math.sin(rang * 2.3 + 0.7 * math.sin(a * 2 + veines[0]) + 0.5 * math.sin(a * 5 + veines[1]))
        coup = max(0.0, math.sin(a * 9 + veines[2] + rang * 0.6)) ** 4
        ton = melange(melange(BOIS_FONCE, BOIS, 0.35 + 0.65 * cerne), BOIS_CLAIR, 0.45 * coup)
        return melange(ton, BOIS_FONCE, 0.55 if r < 0.0375 and z > 0.01 else 0.0)

    tour(atelier, COUPE, 0, bois)
    # Le bois est taillé à la main : très légèrement irrégulier.
    for v in atelier.bm.verts:
        a = math.atan2(v.co.x, v.co.y)
        r = math.hypot(v.co.x, v.co.y)
        if r > 0.041:
            pousse = 1.0 + 0.007 * math.sin(a * 7 + 1.0 + v.co.z * 260) + 0.005 * math.sin(a * 11 + 2.0)
            v.co.x *= pousse
            v.co.y *= pousse
    # Le verre ambre : un dôme bas.
    verre = [(CADRAN, 0.0150), (0.030, 0.0159), (0.0240, 0.0164), (0.0, 0.0168)]
    tour(atelier, verre, 1, lambda r, z, a, rang: AMBRE)
    # Les traits du cadran : 4 grands, 8 moyens, 12 petits.
    for k in range(24):
        a = math.tau * k / 24
        long, large = (0.0068, 0.0011) if k % 6 == 0 else ((0.0046, 0.0007) if k % 2 == 0 else (0.0028, 0.0005))
        haut = []
        for r, x in [(0.0352, -large), (0.0352, large), (0.0352 - long, large), (0.0352 - long, -large)]:
            z = 0.0150 + (CADRAN - r) / (CADRAN - 0.030) * 0.0009 + 0.0005
            haut.append(atelier.point((x * math.cos(a) + r * math.sin(a), -x * math.sin(a) + r * math.cos(a), z), TRAIT))
        atelier.face(list(reversed(haut)), 0, lisse=False)
    # Le cercle de laiton entre le bois et le verre.
    anneau(atelier, 0.0374, 0.0170, 0.0014, 48)
    # Quatre ligatures de ficelle, trois tours chacune, par-dessus le bois.
    for coin in range(4):
        for tour_ficelle in range(3):
            a = math.tau * (coin + 0.5) / 4 + (tour_ficelle - 1) * 0.056
            chemin = []
            for r, z in [(0.0385, -0.0006), (0.0432, 0.0020), (0.0458, 0.0060), (0.0462, 0.0096), (0.0455, 0.0135),
                         (0.0434, 0.0169), (0.0406, 0.0186), (0.0384, 0.0180)]:
                biais = a + (z - 0.009) * 1.6
                chemin.append((r * math.sin(biais), r * math.cos(biais), z))
            tuyau(atelier, chemin, 0.00150, 0,
                  lambda i, k, t=tour_ficelle: melange(FICELLE, FICELLE_OMBRE, 0.75 * ((i * 2 + k + t) % 3 == 0)))
    # Le centre : une bague de laiton, et l'image posée dessus (UV : le cercle inscrit dans l'image).
    anneau(atelier, CENTRE + 0.0006, 0.0190, 0.0010, 32)
    disque = [atelier.point((CENTRE * math.sin(a), CENTRE * math.cos(a), 0.0191), (1, 1, 1))
              for a in [math.tau * k / 32 for k in range(32)]]
    atelier.face(list(reversed(disque)), 3, lisse=False,
                 uv=[(0.5 + 0.49 * v.co.x / CENTRE, 0.5 + 0.49 * v.co.y / CENTRE) for v in reversed(disque)])
    cote = [atelier.point((CENTRE * math.sin(a), CENTRE * math.cos(a), 0.0163), LAITON_FONCE)
            for a in [math.tau * k / 32 for k in range(32)]]
    haut = [atelier.point((CENTRE * math.sin(a), CENTRE * math.cos(a), 0.0191), LAITON)
            for a in [math.tau * k / 32 for k in range(32)]]
    for k in range(32):
        s = (k + 1) % 32
        atelier.face((cote[k], haut[k], haut[s], cote[s]), 2)


def anneau(atelier, rayon, hauteur, epaisseur, cotes, tranche=6):
    lignes = []
    for k in range(cotes):
        a = math.tau * k / cotes
        ligne = []
        for t in range(tranche):
            b = math.tau * t / tranche
            r = rayon + epaisseur * math.cos(b)
            ton = melange(LAITON, LAITON_CLAIR, 0.5 * max(0.0, math.sin(b)))
            ligne.append(atelier.point((r * math.sin(a), r * math.cos(a), hauteur + epaisseur * math.sin(b)), ton))
        lignes.append(ligne)
    for k in range(cotes):
        for t in range(tranche):
            s, u = (k + 1) % cotes, (t + 1) % tranche
            atelier.face((lignes[k][t], lignes[k][u], lignes[s][u], lignes[s][t]), 2)


def aiguille(atelier):
    """Une lame à arête, sous l'image du centre : claire devant, sombre derrière."""
    for sens, plat, arete in [(1, melange(LAITON, LAITON_CLAIR, 0.75), LAITON_CLAIR), (-1, LAITON_FONCE, melange(LAITON_FONCE, LAITON, 0.35))]:
        large = 0.0080
        base = 0.0185
        # Dessous, une lame sombre un peu plus grande : l'aiguille se voit bien sur le verre, même en tout petit.
        fond = [atelier.point(p, LAITON_FONCE) for p in [(-(large + 0.0014) * sens, (base - 0.001) * sens, 0.0169), ((large + 0.0014) * sens, (base - 0.001) * sens, 0.0169), (0, (POINTE + 0.0016) * sens, 0.0167)]]
        atelier.face(fond, 2, lisse=False)
        gauche = atelier.point((-large * sens, base * sens, 0.0172), plat)
        droite = atelier.point((large * sens, base * sens, 0.0172), plat)
        milieu = atelier.point((0, base * sens, 0.0189), arete)
        bout = atelier.point((0, POINTE * sens, 0.0172), plat)
        atelier.face((gauche, milieu, bout), 2, lisse=False)
        atelier.face((milieu, droite, bout), 2, lisse=False)
        atelier.face((gauche, bout, droite), 2, lisse=False)


def pointe(atelier):
    """En main, la boussole de tous les animaux : une petite lame par espèce, devant seulement, sous la grande."""
    large, base, bout_y = 0.0050, 0.0185, POINTE - 0.0015
    fond = [atelier.point(p, LAITON_FONCE) for p in [(-large - 0.0011, base - 0.001, 0.0167), (large + 0.0011, base - 0.001, 0.0167), (0, bout_y + 0.0013, 0.0165)]]
    atelier.face(fond, 2, lisse=False)
    gauche = atelier.point((-large, base, 0.0169), LAITON)
    droite = atelier.point((large, base, 0.0169), LAITON)
    milieu = atelier.point((0, base, 0.0180), LAITON_CLAIR)
    bout = atelier.point((0, bout_y, 0.0169), LAITON)
    atelier.face((gauche, milieu, bout), 2, lisse=False)
    atelier.face((milieu, droite, bout), 2, lisse=False)


_faites = {}


def matieres(image=None):
    """Bois, Ambre, Laiton, Centre (celles du rendu ; le jeu met les siennes, dans le même ordre)."""
    if not _faites:
        for nom, rugueux, metal, vernis in [("Bois", 0.8, 0.0, 0.05), ("Ambre", 0.12, 0.0, 1.0), ("Laiton", 0.28, 0.75, 0.2), ("Centre", 0.5, 0.0, 0.0)]:
            mat = bpy.data.materials.new(nom)
            arbre, bsdf = _bsdf_tree(mat)
            _set(bsdf, roughness=rugueux, metallic=metal, coat=vernis)
            if nom in ("Bois", "Laiton"):
                couleur = arbre.nodes.new("ShaderNodeVertexColor")
                couleur.layer_name = "Couleur"
                arbre.links.new(couleur.outputs["Color"], bsdf.inputs["Base Color"])
            if nom == "Ambre":
                bsdf.inputs["Base Color"].default_value = (*AMBRE, 1.0)
                bsdf.inputs["Emission Color"].default_value = (*AMBRE, 1.0)
                bsdf.inputs["Emission Strength"].default_value = 0.1
            _faites[nom] = mat
    if image is not None:
        arbre, bsdf = _bsdf_tree(_faites["Centre"])
        _set(bsdf, roughness=0.55, specular=0.2)
        dessin = arbre.nodes.new("ShaderNodeTexImage")
        dessin.image = bpy.data.images.load(image, check_existing=True)
        arbre.links.new(dessin.outputs["Color"], bsdf.inputs["Base Color"])
        arbre.links.new(dessin.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 0.35
    return [_faites[nom] for nom in ("Bois", "Ambre", "Laiton", "Centre")]


def modele(nom, *parties):
    atelier = Atelier()
    for partie in parties:
        partie(atelier)
    return atelier.objet(nom)


# --- Le centre de la boussole de tous les animaux : une patte sur un fond crème (même taille que les portraits) ---

def patte(chemin, taille=256, fin=4):
    n = taille * fin
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    x = (x + 0.5) / n * 2.0 - 1.0
    y = (y + 0.5) / n * 2.0 - 1.0
    r = np.sqrt(x * x + y * y)
    image = np.zeros((n, n, 4), dtype=np.float32)
    creme, bord, brun = np.array([1.0, 0.91, 0.70]), np.array([0.88, 0.70, 0.40]), np.array([0.40, 0.21, 0.05])
    image[..., :3] = creme + (bord - creme) * np.clip((r[..., None] - 0.45) / 0.55, 0, 1) ** 1.6
    image[..., 3] = (r <= 1.0)

    def ovale(cx, cy, rx, ry, penche):
        a = math.radians(penche)
        u = (x - cx) * math.cos(a) + (y - cy) * math.sin(a)
        v = -(x - cx) * math.sin(a) + (y - cy) * math.cos(a)
        return (u / rx) ** 2 + (v / ry) ** 2 <= 1.0

    # Un coussinet (trois ovales réunis) et quatre doigts.
    forme = ovale(0.0, 0.30, 0.33, 0.25, 0) | ovale(-0.17, 0.38, 0.20, 0.18, 20) | ovale(0.17, 0.38, 0.20, 0.18, -20)
    for cx, cy, rx, ry, penche in [(-0.50, -0.02, 0.135, 0.185, -28), (-0.19, -0.32, 0.145, 0.205, -9), (0.19, -0.32, 0.145, 0.205, 9), (0.50, -0.02, 0.135, 0.185, 28)]:
        forme |= ovale(cx, cy, rx, ry, penche)
    image[forme, :3] = brun
    petite = image.reshape(taille, fin, taille, fin, 4)
    alpha = petite[..., 3].mean(axis=(1, 3))
    couleur = (petite[..., :3] * petite[..., 3:]).mean(axis=(1, 3)) / np.maximum(alpha[..., None], 1e-4)
    # Hors du cercle : la couleur du bord (transparente), pour ne pas assombrir le tour de l'image en petit.
    couleur = np.where(alpha[..., None] > 0, couleur, bord)
    write_png(chemin, (np.clip(np.concatenate([couleur, alpha[..., None]], axis=2), 0, 1) * 255 + 0.5).astype(np.uint8))


# --- Images ---

def vers_camera(penche=0.0):
    """Tourne l'objet (axe z) vers la caméra des images ; penche (degrés) : vu un peu de dessus au lieu de tout à fait de face."""
    azimut, haut = math.radians(AZIMUTH), math.radians(ELEVATION)
    z = Vector((math.sin(azimut) * math.cos(haut), -math.cos(azimut) * math.cos(haut), math.sin(haut)))
    droite = Vector((math.cos(azimut), math.sin(azimut), 0.0))
    dessus = z.cross(droite)
    face = Matrix((droite, dessus, z)).transposed().to_4x4()
    return face @ Matrix.Rotation(math.radians(-penche), 4, "X")


def image_boussole(scene, nom, dessin):
    clear_subject(scene)
    matieres(dessin)
    objet = subject(modele("Boussole_image", boitier))
    lame = subject(modele("Aiguille_image", aiguille))
    # L'aiguille vers le haut à droite, comme dans l'idée choisie.
    objet.matrix_world = vers_camera(24.0)
    lame.matrix_world = objet.matrix_world @ Matrix.Rotation(math.radians(-40.0), 4, "Z")
    shoot(scene, nom)


def image_ecran(scene, nom, partie):
    clear_subject(scene)
    matieres(os.path.join(PORTRAITS, "patte.png"))
    objet = subject(modele(nom + "_modele", partie))
    objet.matrix_world = vers_camera()
    shoot(scene, nom)


def exporte(objets):
    for autre in bpy.context.scene.objects:
        autre.select_set(False)
    for objet in objets:
        objet.select_set(True)
    bpy.context.view_layer.objects.active = objets[0]
    bpy.ops.export_scene.gltf(filepath=MODELE, use_selection=True, use_active_scene=True, export_format="GLB", export_apply=True,
                              export_yup=True, export_materials="EXPORT", export_vertex_color="ACTIVE",
                              export_all_vertex_colors=False, export_animations=False, export_skins=False)


def tout():
    global SHADOW_ALPHA
    scene = studio()
    patte(os.path.join(PORTRAITS, "patte.png"))
    objets = [subject(modele("Complet", boitier, aiguille)), subject(modele("Boitier", boitier)), subject(modele("Aiguille", aiguille)),
              subject(modele("Pointe", pointe))]
    bpy.context.view_layer.update()
    exporte(objets)
    for objet in objets:
        print("BOUSSOLE :", objet.name, sum(len(p.vertices) - 2 for p in objet.data.polygons), "triangles")
    demandees = [n for n in os.environ.get("ORBMEKA_IMAGES", "").split(",") if n]
    faire = lambda nom: not demandees or nom in demandees
    if faire("detecteur_animaux"):
        image_boussole(scene, "detecteur_animaux", os.path.join(PORTRAITS, "patte.png"))
    for espece in ESPECES:
        if faire("boussole_" + espece):
            image_boussole(scene, "boussole_" + espece, os.path.join(PORTRAITS, espece + ".png"))
    if faire("boussole_cadran"):
        image_ecran(scene, "boussole_cadran", boitier)
    # L'aiguille tourne à l'écran : pas d'ombre portée (elle tournerait avec elle).
    if faire("boussole_aiguille"):
        SHADOW_ALPHA = 0.0
        image_ecran(scene, "boussole_aiguille", aiguille)


tout()
