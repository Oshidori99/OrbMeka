# OrbMeka 0.0.9.11 (#189 « Animaux qui modifient le monde ») : le pic, céleste, très simple et très mignon.
# Pic (assets/animals/pic.glb) : 21 cm, accroché à un tronc comme il s'y tient d'habitude : le corps debout, le ventre et
# les pattes contre l'écorce, la queue raide appuyée dessous ; dos noir, ventre crème, joues blanches, calotte rouge, grands
# yeux noirs qui brillent, bec gris tourné vers le tronc ; ailes à demi ouvertes, noires tachées de blanc.
# Le jeu le dessine en série et fait tout par la carte graphique (scripts/animals/animal_view.gd, PIC_SHADER) : la tête
# (sommets plus haut que TETE_DEPUIS) frappe le tronc par rafales ; les ailes (sommets plus loin que AILE_DEPUIS du milieu)
# se replient le long du dos quand il est posé et battent quand il vole (le jeu le penche alors en avant).
# Origine : entre les pattes, contre l'écorce. Tailles en mètres (le jeu ne les change pas).
# Orientation (axes de Godot) : le bec vers +Z (le tronc), le haut vers +Y (dans Blender : le bec vers -Y, le haut vers +Z).
# Une seule matière « Animal », couleurs des sommets (comme les autres animaux).
# Lancer, sans fenêtre :
#   & "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --factory-startup --python sources_blender\animaux\pic.py
# Variables : ORBMEKA_SANS_EXPORT=1 (ne rien écrire), ORBMEKA_APERCUS=<dossier> (aperçu pic.png).
import math, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Matrix, Vector

import ecureuil as E
from ecureuil import lineaire, Ellipsoide

# Doivent rester les mêmes que dans scripts/animals/animal_view.gd (PIC_SHADER : wing_from, wing_pivot_z, head_from).
AILE_DEPUIS = 0.034
AILE_PIVOT_Z = -0.024
TETE_DEPUIS = 0.146

PIC = {name: lineaire(c) for name, c in {
    "dos": (0.08, 0.08, 0.10), "ventre": (0.93, 0.89, 0.80), "tete": (0.09, 0.09, 0.11), "calotte": (0.86, 0.13, 0.12),
    "joue": (0.97, 0.96, 0.93), "oeil": (0.02, 0.02, 0.03), "eclat": (1.0, 1.0, 1.0), "bec": (0.48, 0.47, 0.46),
    "aile": (0.10, 0.10, 0.12), "tache": (0.96, 0.95, 0.92), "queue": (0.07, 0.07, 0.08), "patte": (0.42, 0.40, 0.40),
    "dessous": (0.88, 0.22, 0.20), "rose": (0.96, 0.62, 0.62)}.items()}


def piece(maille, centre, demi, couleur, n=3, tourne=None):
    axes =[Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))]
    if tourne is not None:
        axes = [tourne @ a for a in axes]
    E.boule(maille, Ellipsoide(centre, axes, demi), n, couleur, {})


def pic():
    m = E.Maille()
    c = PIC
    # Corps debout (dos noir) et ventre crème, côté tronc (-Y).
    piece(m, (0, 0.010, 0.094), (0.031, 0.029, 0.058), c["dos"], 4)
    piece(m, (0, -0.010, 0.090), (0.025, 0.022, 0.050), c["ventre"], 4)
    piece(m, (0, -0.016, 0.046), (0.014, 0.010, 0.012), c["dessous"], 3)
    # Tête ronde, un peu grosse (mignon), calotte rouge sur le dessus et l'arrière.
    piece(m, (0, -0.006, 0.174), (0.033, 0.031, 0.031), c["tete"], 4)
    piece(m, (0, 0.007, 0.196), (0.024, 0.022, 0.014), c["calotte"], 3)
    for s in (1, -1):
        piece(m, (s * 0.019, -0.023, 0.166), (0.012, 0.010, 0.012), c["joue"], 3)
        piece(m, (s * 0.017, -0.031, 0.180), (0.0078, 0.0055, 0.0080), c["oeil"], 2)
        piece(m, (s * 0.0195, -0.0362, 0.1835), (0.0024, 0.0012, 0.0024), c["eclat"], 2)
        piece(m, (s * 0.021, -0.025, 0.162), (0.0045, 0.0025, 0.0032), c["rose"], 2)
        # Aile à demi ouverte (fine en Y), son côté collé au corps commence à AILE_DEPUIS ; trois taches blanches.
        piece(m, (s * 0.056, 0.024, 0.112), (0.024, 0.0035, 0.042), c["aile"], 3)
        for k, (dx, dz) in enumerate(((0.050, 0.130), (0.062, 0.108), (0.054, 0.088))):
            piece(m, (s * dx, 0.0285, dz), (0.0058, 0.0012, 0.0050), c["tache"], 2)
        # Pattes agrippées à l'écorce.
        piece(m, (s * 0.013, -0.026, 0.052), (0.0055, 0.010, 0.0035), c["patte"], 2)
    # Bec court et fort, tourné vers le tronc.
    piece(m, (0, -0.047, 0.168), (0.0055, 0.014, 0.0050), c["bec"], 2)
    # Queue raide, appuyée contre l'écorce sous lui.
    piece(m, (0, -0.010, 0.020), (0.015, 0.0045, 0.040), c["queue"], 3, Matrix.Rotation(math.radians(-14), 3, "X"))
    return m


def objet(name, maille, collection):
    return E.objet(name, maille.points, maille.normales, maille.faces, maille.couleurs, E.matiere(), collection)


def executer():
    if not bpy.app.background:
        raise SystemExit("pic.py : à lancer sans fenêtre (blender --background --factory-startup --python …).")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    collection = bpy.data.collections.new("Pic")
    scene.collection.children.link(collection)
    maille = pic()
    obj = objet("Pic", maille, collection)
    data = np.empty(len(obj.data.vertices) * 3)
    obj.data.vertices.foreach_get("co", data)
    data = data.reshape(-1, 3)
    print("MODELE pic : %d triangles ; largeur %.3f, longueur %.3f, hauteur %.3f ; ailes au-delà de %.3f : %d sommets" % (
        len(maille.faces), np.ptp(data[:, 0]), np.ptp(data[:, 1]), np.ptp(data[:, 2]), AILE_DEPUIS,
        int(np.sum(np.abs(data[:, 0]) > AILE_DEPUIS))))
    # Rien du corps ne doit dépasser AILE_DEPUIS (sinon il battrait avec les ailes).
    body = [p for p in maille.points if abs(p[0]) > AILE_DEPUIS and abs(p[0]) < 0.03]
    print("VERIF corps hors des ailes : %d" % len(body))
    if E.EXPORTER:
        os.makedirs(E.OUT, exist_ok=True)
        E.exporter(os.path.join(E.OUT, "pic.glb"), [obj], False)
        E.relire(os.path.join(E.OUT, "pic.glb"))
    if E.APERCUS:
        studio = E.Studio(scene, os.path.join(E.APERCUS, "_tuiles"))
        studio.ground.location.z = -0.01
        size = 384
        sheet = np.ones((size, 3 * size, 3), dtype=np.float32)
        for index, (azimut, elevation) in enumerate(((90.0, 0.0), (330.0, 12.0), (20.0, 8.0))):
            studio.viser(data, azimut, elevation, size, size)
            sheet[:, index * size:(index + 1) * size] = studio.rendre()
        E.sauver_planche(sheet, os.path.join(E.APERCUS, "pic.png"))


if __name__ == "__main__":
    executer()
