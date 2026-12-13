# OrbMeka 0.0.9.7 (#249 « Nature vivante », demande de l'utilisateur) : l'oiseau d'ambiance et la chouette, très simples.
# Oiseau (assets/animals/oiseau.glb) : un petit passereau de 14 cm (corps rond, tête, bec court, queue, deux ailes à
# demi ouvertes) ; le jeu le dessine en série et fait tout par la carte graphique (shaders/oiseau.gdshader) : les ailes
# (sommets plus loin que AILE_DEPUIS du milieu) se replient le long du corps quand il est posé et battent quand il vole ;
# la couleur de chaque oiseau (moineau, merle, mésange…) multiplie celle du modèle.
# Chouette (assets/animals/chouette.glb) : 34 cm, posée sur une branche la nuit (disque facial clair, grands yeux sombres,
# plumage brun) ; la tête (sommets plus haut que TETE_DEPUIS) tourne doucement, par la carte graphique.
# Origine : entre les pattes, au sol (là où l'oiseau se pose). Tailles en mètres (le jeu ne les change pas).
# Orientation (axes de Godot) : la tête vers +Z, le dos vers +Y (dans Blender : la tête vers -Y, le haut vers +Z).
# Une seule matière « Animal », couleurs des sommets (comme l'écureuil, le renard, le rat démon et le piranha).
# Lancer, sans fenêtre :
#   & "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --factory-startup --python sources_blender\animaux\oiseaux.py
# Variables : ORBMEKA_SANS_EXPORT=1 (ne rien écrire), ORBMEKA_APERCUS=<dossier> (aperçus oiseau.png et chouette.png).
import math, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import numpy as np
from mathutils import Vector, Matrix

import ecureuil as E
from ecureuil import lineaire, Ellipsoide

# Doivent rester les mêmes que dans shaders/oiseau.gdshader et shaders/chouette.gdshader.
AILE_DEPUIS = 0.021
TETE_DEPUIS = 0.212

OISEAU = {name: lineaire(c) for name, c in {
    "dos": (0.47, 0.36, 0.25), "ventre": (0.86, 0.80, 0.68), "aile": (0.36, 0.27, 0.19), "bout_aile": (0.22, 0.17, 0.13),
    "tete": (0.42, 0.33, 0.24), "joue": (0.80, 0.76, 0.66), "bec": (0.80, 0.56, 0.20), "oeil": (0.04, 0.04, 0.05),
    "queue": (0.30, 0.23, 0.17), "patte": (0.45, 0.33, 0.25)}.items()}
CHOUETTE = {name: lineaire(c) for name, c in {
    "plumes": (0.45, 0.31, 0.19), "ventre": (0.70, 0.56, 0.39), "disque": (0.80, 0.69, 0.52), "bord": (0.34, 0.22, 0.13),
    "oeil": (0.05, 0.04, 0.04), "eclat": (0.85, 0.85, 0.80), "bec": (0.76, 0.70, 0.52), "aile": (0.38, 0.26, 0.16),
    "griffe": (0.30, 0.28, 0.25)}.items()}


def piece(maille, centre, demi, couleur, n=3, tourne=None):
    axes = [Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))]
    if tourne is not None:
        axes = [tourne @ a for a in axes]
    E.boule(maille, Ellipsoide(centre, axes, demi), n, couleur, {})


def oiseau():
    m = E.Maille()
    c = OISEAU
    piece(m, (0, 0.0, 0.050), (0.021, 0.040, 0.024), c["dos"], 4)
    piece(m, (0, -0.004, 0.040), (0.019, 0.034, 0.019), c["ventre"], 4)
    piece(m, (0, -0.040, 0.072), (0.017, 0.018, 0.017), c["tete"], 4)
    for s in (1, -1):
        piece(m, (s * 0.0105, -0.046, 0.068), (0.0075, 0.009, 0.008), c["joue"], 2)
        piece(m, (s * 0.0145, -0.050, 0.076), (0.0032, 0.0032, 0.0032), c["oeil"], 2)
        # Aile à demi ouverte, presque à plat ; son côté collé au corps commence à AILE_DEPUIS.
        piece(m, (s * 0.050, 0.006, 0.058), (0.030, 0.026, 0.0035), c["aile"], 3)
        piece(m, (s * 0.074, 0.014, 0.057), (0.012, 0.016, 0.003), c["bout_aile"], 2)
        piece(m, (s * 0.007, -0.004, 0.012), (0.0018, 0.0018, 0.012), c["patte"], 2)
    piece(m, (0, -0.064, 0.069), (0.0045, 0.010, 0.0042), c["bec"], 2, Matrix.Rotation(math.radians(8), 3, "X"))
    piece(m, (0, 0.056, 0.056), (0.011, 0.030, 0.003), c["queue"], 3, Matrix.Rotation(math.radians(-12), 3, "X"))
    return m


def chouette():
    m = E.Maille()
    c = CHOUETTE
    piece(m, (0, 0.006, 0.125), (0.070, 0.064, 0.118), c["plumes"], 4)
    piece(m, (0, -0.022, 0.110), (0.054, 0.046, 0.090), c["ventre"], 4)
    piece(m, (0, 0.0, 0.262), (0.070, 0.064, 0.064), c["plumes"], 4)
    piece(m, (0, -0.038, 0.260), (0.057, 0.033, 0.051), c["disque"], 4)
    for s in (1, -1):
        piece(m, (s * 0.024, -0.064, 0.268), (0.017, 0.008, 0.017), c["bord"], 3)
        piece(m, (s * 0.024, -0.069, 0.268), (0.013, 0.006, 0.013), c["oeil"], 3)
        piece(m, (s * 0.020, -0.074, 0.274), (0.003, 0.002, 0.003), c["eclat"], 2)
        piece(m, (s * 0.064, 0.012, 0.135), (0.016, 0.055, 0.090), c["aile"], 3, Matrix.Rotation(math.radians(s * -6), 3, "Y"))
        piece(m, (s * 0.020, -0.034, 0.006), (0.010, 0.016, 0.007), c["griffe"], 2)
    piece(m, (0, -0.073, 0.240), (0.007, 0.010, 0.012), c["bec"], 2)
    piece(m, (0, 0.058, 0.050), (0.026, 0.014, 0.045), c["aile"], 3, Matrix.Rotation(math.radians(20), 3, "X"))
    return m


def objet(name, maille, collection):
    return E.objet(name, maille.points, maille.normales, maille.faces, maille.couleurs, E.matiere(), collection)


def executer():
    if not bpy.app.background:
        raise SystemExit("oiseaux.py : à lancer sans fenêtre (blender --background --factory-startup --python …).")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    collection = bpy.data.collections.new("Oiseaux")
    scene.collection.children.link(collection)
    for name, build in (("oiseau", oiseau), ("chouette", chouette)):
        maille = build()
        obj = objet(name.capitalize(), maille, collection)
        data = np.empty(len(obj.data.vertices) * 3)
        obj.data.vertices.foreach_get("co", data)
        data = data.reshape(-1, 3)
        print("MODELE %s : %d triangles ; largeur %.3f, longueur %.3f, hauteur %.3f" % (name, len(maille.faces),
              np.ptp(data[:, 0]), np.ptp(data[:, 1]), np.ptp(data[:, 2])))
        if E.EXPORTER:
            os.makedirs(E.OUT, exist_ok=True)
            for other in collection.objects:
                other.hide_set(other != obj)
            E.exporter(os.path.join(E.OUT, name + ".glb"), [obj], False)
            E.relire(os.path.join(E.OUT, name + ".glb"))
        if E.APERCUS:
            studio = E.Studio(scene, os.path.join(E.APERCUS, "_tuiles"))
            studio.ground.location.z = -0.01
            size = 384
            sheet = np.ones((size, 3 * size, 3), dtype=np.float32)
            for index, (azimut, elevation) in enumerate(((90.0, 0.0), (40.0, 18.0), (0.0, 89.0))):
                for other in collection.objects:
                    other.hide_render = other != obj
                studio.viser(data, azimut, elevation, size, size)
                sheet[:, index * size:(index + 1) * size] = studio.rendre()
            E.sauver_planche(sheet, os.path.join(E.APERCUS, name + ".png"))


if __name__ == "__main__":
    executer()
