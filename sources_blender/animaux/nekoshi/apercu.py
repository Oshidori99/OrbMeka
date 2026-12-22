# Aperçus de Nekoshi (Blender sans fenêtre) : NEKO_OUT=<dossier>, NEKO_ANIMS=a,b (planche de 6 instants et 2 vues par
# animation, sans fourrure) ; NEKO_POIL=1 : portraits avec la fourrure, la couronne et le bâton.
import math, os, sys, time
ICI = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [ICI, os.path.dirname(ICI)]
import bpy, numpy as np
from mathutils import Vector
import ecureuil as E
import modele as M, squelette as Q, animations as A, fourrure as F, couronne as K, assemblage as G

OUT = os.environ["NEKO_OUT"]
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
t0 = time.time()
donnees = G.donnees(float(os.environ.get("NEKO_PAS", "0.0125")))
print("MODELE %.1f s" % (time.time() - t0))
pieces = G.pieces(scene, donnees, poil=os.environ.get("NEKO_POIL") == "1")
repos = {o.name: np.array([tuple(v.co) for v in o.data.vertices]) for o in pieces}
poids = {o.name: w for o, w in zip(pieces, G.poids_des_pieces(pieces, donnees))}
r = scene.render
r.engine = "BLENDER_EEVEE"
scene.view_settings.view_transform = "Standard"
w = bpy.data.worlds.new("W"); w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.42, 0.50, 0.60, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.75
scene.world = w
for energie, d, coul in ((2.6, (-0.5, -0.9, 1.1), (1, .96, .88)), (0.7, (0.9, -0.5, 0.4), (.8, .88, 1)), (1.0, (0.2, 1.0, 0.8), (1, .95, .9))):
    l = bpy.data.lights.new("S", "SUN"); l.energy = energie; l.color = coul; l.angle = 0.3
    lo = bpy.data.objects.new("S", l); scene.collection.objects.link(lo); lo.rotation_euler = Vector(d).to_track_quat("Z", "Y").to_euler()
bpy.ops.mesh.primitive_plane_add(size=6)
g = bpy.data.materials.new("G"); g.use_nodes = True
g.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.20, 0.36, 0.16, 1); g.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 1
bpy.context.object.data.materials.append(g)
cam = bpy.data.objects.new("C", bpy.data.cameras.new("C")); scene.collection.objects.link(cam); scene.camera = cam
cam.data.type = "ORTHO"

def poser(pose):
    monde = pose.monde()
    for o in pieces:
        o.data.vertices.foreach_set("co", Q.appliquer(repos[o.name], poids[o.name], monde).ravel())
        o.data.update()

def image(az, el, cible, echelle, taille):
    r.resolution_x = r.resolution_y = taille
    cam.data.ortho_scale = echelle
    a, e = math.radians(az), math.radians(el)
    d = Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))
    cam.location = Vector(cible) + d * 3; cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    r.filepath = os.path.join(OUT, "_t%d.png" % os.getpid())
    bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(r.filepath); made = np.array(im.pixels[:]).reshape(im.size[1], im.size[0], 4)[::-1, :, :3]; bpy.data.images.remove(im)
    os.remove(r.filepath)
    return made

def ecrire(nom, img):
    E.ecrire_png(os.path.join(OUT, nom), (np.clip(img, 0, 1) * 255).astype(np.uint8))

for o in pieces:
    o.hide_render = o.name == "Baton"
voulues = [n for n in os.environ.get("NEKO_ANIMS", "").split(",") if n]
for nom, duree, f in A.ANIMATIONS:
    if nom not in voulues:
        continue
    for o in pieces:
        if o.name == "Baton":
            o.hide_render = nom != "celeste"
    lignes = [[], []]
    for k in range(6):
        poser(f(duree * k / 6.0))
        for i, (az, el) in enumerate(((35, 12), (90, 4))):
            lignes[i].append(image(az, el, (0.0, 0.02, 0.27), 0.86, 230))
    ecrire("anim_%s.png" % nom, np.concatenate([np.concatenate(l, axis=1) for l in lignes], axis=0))
if os.environ.get("NEKO_POIL") == "1":
    tuiles = []
    for f, t, az, el, cible, ech in ((A.assis, 0.0, 28, 10, (0.02, 0.0, 0.33), 0.84), (A.assis, 0.0, 6, 6, (0.0, -0.1, 0.44), 0.50),
                                      (A.debout, 0.3, 90, 6, (0.0, 0.03, 0.33), 0.84), (A.debout, 0.3, 150, 26, (0.0, 0.03, 0.33), 0.84)):
        poser(f(t))
        tuiles.append(image(az, el, cible, ech, 560))
    ecrire("poil.png", np.concatenate([np.concatenate(tuiles[:2], 1), np.concatenate(tuiles[2:], 1)], 0))
print("TOTAL %.1f s" % (time.time() - t0))
